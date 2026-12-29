// The meeting point: two games that want to play together tell each other here where each game is, and then open the way between the two routers from inside
// (game/meet.gd). No word of the fight ever goes through here.
// The host keeps one line open (/host/<room>), and a guest comes for a few seconds (/guest/<room>). The room is a number that only players with the code can
// work out. What the two write is sealed with the code, so the meeting point can't read a letter, and passes each letter on: from a guest to the host with the guest's
// number in front, and from the host to the guest whose number stands in front. Nothing is stored here. Cloudflare logs each request (wrangler.jsonc).
// While nobody writes, the room sleeps and costs nothing, also with the host's line open.
import {DurableObject} from 'cloudflare:workers';

const PATH = /^\/(host|guest)\/([0-9a-f]{32})$/;
const LETTER = 1024; // bytes in a letter at most
const LETTERS = 60; // from one line in a minute
const GUESTS = 8; // at once: when one more comes, the guest who has been here longest goes
const NOBODY = new Uint8Array(1); // the answer to a guest without a host, who then hangs up. When the room hangs up first, Cloudflare counts the visit as an error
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
		return env.ROOMS.get(env.ROOMS.idFromName(room)).fetch(new Request('http://room/' + who, {headers: {Upgrade: 'websocket'}})); // without the address
	},
};

export class Room extends DurableObject {
	fetch(request) {
		const [there, here] = Object.values(new WebSocketPair()), now = Date.now();
		if (request.url.endsWith('/host')) {
			for (const old of this.ctx.getWebSockets()) this.ends(old, REPLACED); // the host's line broke, and the host is back
			this.enters(here, 'host', {id: 0, came: now, from: now, letters: 0});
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
		this.lines('guest').find(g => g.id === bytes[0])?.line.send(bytes.slice(1));
	}

	webSocketClose(line, code) {
		this.ends(line, code === 1005 || code === 1006 ? 1000 : code);
	}

	webSocketError(line) {
		this.ends(line, 1011);
	}
}
