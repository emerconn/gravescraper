// The meeting point: two games that want to play together tell each other here where each game is, and then open the way between the two routers from inside
// (game/meet.gd). No word of the fight ever goes through here.
// The host keeps one line open (/host/<room>), and a guest comes for a few seconds (/guest/<room>). The room is a number that only players with the code can
// work out. What the two write is sealed with the code, so the meeting point can't read a letter, and passes each letter on: from a guest to the host with the guest's
// number in front, and from the host to the guest whose number stands in front. Nothing is stored here. Cloudflare logs each request (wrangler.jsonc).
// While nobody writes, the room sleeps and costs nothing, also with the host's line open.
// When two strict routers let no way open, the host asks for a relay (game/relay.gd), and the meeting point hands out a sign-in that lasts for minutes. The key for the relay never leaves
// this Worker. One place for all rooms (Purse) keeps count, so that the relay never sends more than Cloudflare gives away.
import {DurableObject} from 'cloudflare:workers';

const PATH = /^\/(host|guest)\/([0-9a-f]{32})$/;
const LETTER = 1024; // bytes in a letter at most
const LETTERS = 60; // from one line in a minute
const GUESTS = 8; // at once: when one more comes, the guest who has been here longest goes
const NOBODY = new Uint8Array(1); // the answer to a guest without a host, who then hangs up. When the room hangs up first, Cloudflare counts the visit as an error
const LIMIT = 900; // GB that the relay may send in 31 days, for all players together. Cloudflare gives 1,000 a month away, and then every GB costs money
const LIVES = 900; // seconds that a sign-in for the relay lasts. The host asks for the next sign-in in time
const WORST = 100 / 8000 * LIVES; // GB that one sign-in can cost at most: Cloudflare lets a game send about 100 megabits a second
const TRIED = 2500; // milliseconds that the two games have to try each other first,
const TRIES = 2; // how often a guest gets a relay on one line,
const AT_HOME = 8; // how many relays one home may have at once,
const TURNS = 48; // and how many sign-ins one relay gets: ten hours
const DAYS = 31;
const NONSENSE = 4002, TOO_MUCH = 4029, REPLACED = 4000; // why a line ends

// The home behind an address: with IPv6 one home has more addresses than anybody can count.
export function home(address) {
	return address.includes(':') ? address.split('::')[0].split(':').slice(0, 4).join(':') : address;
}

export default {
	async fetch(request, env) {
		const [, who, room] = new URL(request.url).pathname.match(PATH) ?? [];
		if (!room || request.headers.get('Upgrade')?.toLowerCase() !== 'websocket') return new Response(null, {status: 404});
		if (!(await env.PACE.limit({key: home(request.headers.get('CF-Connecting-IP') ?? 'nobody')})).success) return new Response(null, {status: 429});
		return env.ROOMS.get(env.ROOMS.idFromName(room)).fetch(new Request('http://room/' + who, {headers: {Upgrade: 'websocket', Home: who === 'host' ? await nameless(request, env) : ''}})); // without the address
	},
};

// A name for the home of a host, only good for counting: nobody without the key finds the address again. Empty when there is no relay.
async function nameless(request, env) {
	if (!env.CLOUDFLARE_TURN_SERVER_API_TOKEN) return '';
	const text = home(request.headers.get('CF-Connecting-IP') ?? 'nobody') + env.CLOUDFLARE_TURN_SERVER_API_TOKEN;
	return hex(new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text))).slice(0, 8));
}
// Never the whole message: an address in there would be in the logs.
function why(e) {
	return /^error \d+$/.test(e.message) ? e.message : e.name;
}
function hex(bytes) {
	return [...bytes].map(b => b.toString(16).padStart(2, '0')).join('');
}

export class Room extends DurableObject {
	fetch(request) {
		const [there, here] = Object.values(new WebSocketPair()), now = Date.now();
		if (request.url.endsWith('/host')) {
			for (const old of this.ctx.getWebSockets()) this.ends(old, REPLACED); // the host's line broke, and the host is back
			this.enters(here, 'host', {id: 0, came: now, from: now, letters: 0, home: request.headers.get('Home')});
		} else {
			const all = this.lines('guest').sort((a, b) => a.came - b.came);
			for (const {line} of all.splice(0, Math.max(all.length + 1 - GUESTS, 0))) this.ends(line, TOO_MUCH);
			let id = 1;
			while (all.some(a => a.id === id)) id++;
			this.enters(here, 'guest', {id, came: now, from: now, letters: 0});
		}
		return new Response(null, {status: 101, webSocket: there});
	}

	enters(line, who, me) {
		this.ctx.acceptWebSocket(line, [who]);
		line.serializeAttachment(me);
	}

	// On Cloudflare a line that was closed from here still says for a while that the line is open, so the room remembers.
	ends(line, code) {
		line.serializeAttachment({...line.deserializeAttachment(), gone: code});
		line.close(code);
	}

	lines(who) {
		return this.ctx.getWebSockets(who).map(line => ({line, ...line.deserializeAttachment()})).filter(l => !l.gone && l.line.readyState === WebSocket.OPEN);
	}

	host() {
		return this.lines('host')[0]?.line;
	}

	webSocketMessage(from, letter) {
		const me = from.deserializeAttachment(), now = Date.now();
		if (me.gone) return from.close(me.gone);
		if (now - me.from > 60000) Object.assign(me, {from: now, letters: 0});
		from.serializeAttachment({...me, letters: ++me.letters});
		if (me.letters > LETTERS) return this.ends(from, TOO_MUCH);
		if (typeof letter === 'string' || letter.byteLength < 2 || letter.byteLength > LETTER) return this.ends(from, NONSENSE);
		if (me.id && !this.host()) return from.send(NOBODY);
		if (letter.byteLength === 2) return; // hello: each game writes that at once, because Cloudflare counts a line on which the game never wrote as an error, too
		const bytes = new Uint8Array(letter);
		if (me.id) return this.host().send(new Uint8Array([me.id, ...bytes]));
		if (!bytes[0]) return this.relays(from, me.home, bytes);
		const {line, ...guest} = this.lines('guest').find(g => g.id === bytes[0]) ?? {};
		if (!line) return;
		line.serializeAttachment({...guest, answered: guest.answered ?? now});
		line.send(bytes.slice(1));
	}

	// The host asks with 0, the number of a guest and anything, when no other way to that guest has opened. Or with 0, 0 and the name of a relay, for the next sign-in.
	// The answer begins with the same two numbers, and nothing comes after the numbers when there is no relay.
	async relays(host, home, bytes) {
		const id = bytes[1], name = id ? hex(crypto.getRandomValues(new Uint8Array(8))) : new TextDecoder().decode(bytes.slice(2));
		const {line, ...guest} = this.lines('guest').find(g => g.id === id) ?? {}, {env} = this;
		let says = null;
		if (env.CLOUDFLARE_TURN_SERVER_ID && env.CLOUDFLARE_TURN_SERVER_API_TOKEN && (!id || line && Date.now() - guest.answered > TRIED && (guest.relays ?? 0) < TRIES)) {
			if (line) line.serializeAttachment({...guest, relays: (guest.relays ?? 0) + 1});
			says = await env.PURSE.get(env.PURSE.idFromName('one')).signs(home, name, !id);
		}
		host.send(new Uint8Array([0, id, ...new TextEncoder().encode(says ?? '')]));
	}

	webSocketClose(line, code) {
		this.ends(line, code === 1005 || code === 1006 ? 1000 : code);
	}

	webSocketError(line) {
		this.ends(line, 1011);
	}
}

// Counts what the relay may still send, for all rooms. Nobody but Cloudflare knows how much a game has really sent, so each sign-in counts as if the game had sent as much as possible.
// With the key CLOUDFLARE_TURN_ANALYTICS_API_TOKEN, which may only read the account's statistics, the real number takes the place of all sign-ins from before, and the limit is hundreds of times wider.
// One small note is written for each sign-in, and nothing else: far below the 100,000 a day that the free plan has.
export class Purse extends DurableObject {
	// One after the other, or two rooms could both take what is left.
	signs(home, name, again) {
		return this.ctx.blockConcurrencyWhile(() => this.gives(home, name, again).catch(e => (console.error('no sign-in for the relay: ' + why(e)), null)));
	}

	// again: the next sign-in for a relay that is in use.
	async gives(home, name, again) {
		const now = Date.now(), book = await this.ctx.storage.get('book') ?? {used: 0, at: 0, given: []};
		if (this.env.CLOUDFLARE_TURN_ANALYTICS_API_TOKEN && now - book.at > 300000) {
			const used = await this.asks_use(now).catch(e => console.error('nobody says how much the relay has sent: ' + why(e)));
			if (used >= 0) Object.assign(book, {used, at: now, given: book.given.filter(g => g.until > now - 120000)}); // the statistics are half a minute late
		}
		book.given = book.given.filter(g => g.until > now - DAYS * 86400000);
		const runs = book.given.filter(g => g.until > now), old = runs.findLast(g => g.name === name);
		if (again ? !old || old.turns >= TURNS : runs.filter(g => g.home === home).length >= AT_HOME) return null;
		if (book.used + (book.given.length + 1) * WORST > LIMIT) return null;
		const sign = await this.asks_sign();
		book.given = [...book.given.map(g => g.until > now ? g : {until: g.until}), {name, home, until: now + LIVES * 1000, turns: (old?.turns ?? 0) + 1}]; // the home only as long as the sign-in lasts
		await this.ctx.storage.put('book', book);
		return [name, LIVES, ...sign].join('\n');
	}

	// [the name of the relay, the port, the user, the password]
	async asks_sign() {
		const {CLOUDFLARE_TURN_SERVER_ID: id, CLOUDFLARE_TURN_SERVER_API_TOKEN: key, TEST_API: test} = this.env;
		const all = await this.asks(`${test ?? 'https://rtc.live.cloudflare.com'}/v1/turn/keys/${id}/credentials/generate-ice-servers`, key, {ttl: LIVES});
		const {urls, username, credential} = all.iceServers.find(s => s.username), [, name, port] = urls.map(u => u.match(/^turn:([\w.-]+):(\d+)\?transport=udp$/)).find(Boolean);
		return [name, port, username, credential];
	}

	// GB that Cloudflare counts for the last 31 days.
	async asks_use(now) {
		const {CLOUDFLARE_TURN_ANALYTICS_API_TOKEN: key, CLOUDFLARE_TURN_ACCOUNT_ID: account, TEST_API: test} = this.env, day = ms => new Date(ms).toISOString().slice(0, 10);
		const all = await this.asks(test ? test + '/graphql' : 'https://api.cloudflare.com/client/v4/graphql', key, {
			query: 'query($a: string!, $from: Date!, $to: Date!) {viewer {accounts(filter: {accountTag: $a}) {callsTurnUsageAdaptiveGroups(limit: 1, filter: {date_geq: $from, date_leq: $to}) {sum {egressBytes}}}}}',
			variables: {a: account, from: day(now - (DAYS - 1) * 86400000), to: day(now)},
		});
		if (all.errors?.length) throw Error('error 0');
		return (all.data.viewer.accounts[0].callsTurnUsageAdaptiveGroups[0]?.sum.egressBytes ?? 0) / 1e9;
	}

	async asks(where, key, what) {
		const answer = await fetch(where, {method: 'POST', headers: {Authorization: `Bearer ${key}`, 'Content-Type': 'application/json'}, body: JSON.stringify(what), signal: AbortSignal.timeout(5000)});
		if (!answer.ok) throw Error('error ' + answer.status);
		return answer.json();
	}
}
