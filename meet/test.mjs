// Tests of the meeting point: node meet/test.mjs, after npm ci in this folder. The real Worker runs on this computer (wrangler dev). With MEET=wss://... the tests ask the
// meeting point on the internet, without the tests that would use up the minute. With RELAY=1 as well a real sign-in for the relay has to come, which nobody prints.
import {spawn} from 'node:child_process';
import {createServer} from 'node:http';
import {connect} from 'node:net';
import {readFileSync} from 'node:fs';

const PORT = 20000 + process.pid % 10000;
const online = process.env.MEET, at = online ?? `ws://127.0.0.1:${PORT}`;
const pause = ms => new Promise(r => setTimeout(r, ms));
let run, wrong = 0;
const lines = [];
const check = (ok, what) => { console.log(`${ok ? 'PASS' : 'FAIL'} ${what}`); wrong += !ok; };
const room = () => [...crypto.getRandomValues(new Uint8Array(16))].map(b => b.toString(16).padStart(2, '0')).join('');

// A line to the meeting point, with everything that came in, and why the line ended.
async function line(who, where) {
	const ws = new WebSocket(`${at}/${who}/${where}`), l = {ws, got: [], over: 0};
	ws.binaryType = 'arraybuffer';
	ws.onmessage = m => l.got.push(Buffer.from(m.data).toString());
	ws.onclose = e => { l.over = e.code; };
	await new Promise(done => { ws.addEventListener('open', done); ws.addEventListener('close', done); ws.addEventListener('error', done); });
	if (ws.readyState === WebSocket.OPEN) ws.send(new Uint8Array(2)); // hello, as the game does
	l.is = async (what, ms = 3000) => { for (const end = Date.now() + ms; Date.now() < end && !what(l);) await pause(10); return what(l); };
	lines.push(l);
	l.says = (id, text) => ws.send(Buffer.concat([Buffer.from(id === null ? [] : [id]), Buffer.from(text)]));
	return l;
}
// The pretended Cloudflare: hands out sign-ins for the relay, and says how much the relay has sent.
const cloud = {asked: [], used: 0, broken: false};
const api = createServer(async (q, a) => {
	let body = ''; for await (const part of q) body += part;
	cloud.asked.push({where: q.url, key: q.headers.authorization, says: JSON.parse(body)});
	if (cloud.broken) return a.writeHead(500).end();
	const n = cloud.asked.length, says = q.url === '/graphql' ? {data: {viewer: {accounts: [{callsTurnUsageAdaptiveGroups: [{sum: {egressBytes: cloud.used * 1e9}}]}]}}, errors: null}
		: {iceServers: [{urls: ['stun:stun.test:3478']}, {urls: ['turn:relay.test:3478?transport=tcp', 'turn:relay.test:3479?transport=udp', 'turn:relay.test:443?transport=udp'], username: 'user' + n, credential: 'word' + n}]};
	a.writeHead(201, {'Content-Type': 'application/json'}).end(JSON.stringify(says));
});
const status = path => fetch(at.replace('ws', 'http') + path).then(r => r.status);

async function tests() {
	// The limit counts homes. Nobody can send another address than the real one, so the test asks the function
	const {home, Purse} = await import('data:text/javascript,' + encodeURIComponent(readFileSync(import.meta.dirname + '/worker.js', 'utf8').replace(/^import .*/m, 'class DurableObject { constructor(ctx, env) { Object.assign(this, {ctx, env}); } }')));
	check(home('2001:db8:7:9::1') === home('2001:db8:7:9:a:b:c:d') && home('2001:db8:7:9::1') !== home('2001:db8:7:8::1') && home('192.0.2.7') === '192.0.2.7', 'all IPv6 addresses of one home count as one');
	const here = room(), lonely = await line('guest', here);
	check(await lonely.is(l => l.got[0] === '\0'), 'a guest without a host hears that nobody is there');
	const host = await line('host', here), first = await line('guest', here), second = await line('guest', here);
	first.says(null, 'hello');
	check(await host.is(l => l.got[0] === '\x01hello'), 'the host gets the letter of the first guest, with the number of the guest');
	second.says(null, 'me too');
	check(await host.is(l => l.got[1] === '\x02me too'), 'and the letter of the second guest');
	host.says(2, 'come in');
	check(await second.is(l => l.got[0] === 'come in') && !first.got.length, 'the answer reaches only the guest with that number');
	host.says(77, 'anybody?');
	await pause(200);
	check(!first.got.length && second.got.length === 1 && !host.over, 'a letter to nobody is lost');
	const other = await line('host', room());
	first.says(null, 'again');
	check(await host.is(l => l.got.length === 3) && !other.got.length, 'another room hears nothing');
	second.ws.send('text');
	check(await second.is(l => l.over === 4002), 'text ends the line');
	first.says(null, 'x'.repeat(1025));
	check(await first.is(l => l.over === 4002) && !host.over, 'a letter that is too long ends the line of the writer only');
	const back = await line('host', here), third = await line('guest', here);
	host.says(1, 'the old host'); // on Cloudflare the old line only hears of the end with the next letter
	check(await host.is(l => l.over === 4000), 'a host who comes back takes the place of the old line');
	third.says(null, 'you there?');
	check(await back.is(l => l.got[0] === '\x01you there?') && !third.got.length, 'and gets the letters, and the old host reaches nobody');
	if (!online) for (let i = 0; i < 61; i++) third.says(null, 'spam');
	check(online || await third.is(l => l.over === 4029) && back.got.length <= 60, 'a guest who writes without end is out');
	back.ws.close();
	await pause(online ? 2000 : 200);
	const late = await line('guest', here);
	check(await late.is(l => l.got[0] === '\0'), 'when the host has left, nobody is there');
	// The relay
	const place = room(), strict = await line('host', place), friend = await line('guest', place), nothing = '\0\x01';
	strict.says(0, '\x01\x01');
	check(await strict.is(l => l.got[0] === nothing), 'no relay for two games that have not tried each other');
	friend.says(null, 'where are you?');
	await strict.is(l => l.got.length === 2);
	strict.says(1, 'here');
	await friend.is(l => l.got.length === 1);
	strict.says(0, '\x01\x01');
	check(await strict.is(l => l.got[2] === nothing), 'nor for two games that have only just begun');
	await pause(2700);
	strict.says(0, '\x01\x01');
	const real = !online || process.env.RELAY;
	check(await strict.is(l => l.got.length === 4, 8000) && (real ? /^\0\x01[0-9a-f]{16}\n900\n[\w.-]+\n\d+\n[^\n]+\n[^\n]+$/.test(strict.got[3]) : strict.got[3] === nothing), real ? 'after a real try the host gets a sign-in for the relay' : 'without a key there is no relay');
	if (!online) {
		const [name, , at, port, user] = strict.got[3].slice(2).split('\n'), asked = cloud.asked.at(-1);
		check(at === 'relay.test' && port === '3479' && asked.where === '/v1/turn/keys/the-server/credentials/generate-ice-servers' && asked.key === 'Bearer the-token' && asked.says.ttl === 900, 'with the first address over UDP, for a quarter of an hour');
		check(!friend.got.some(m => m.includes(user)), 'the guest never sees the sign-in');
		strict.says(0, '\0' + name);
		check(await strict.is(l => l.got.length === 5) && strict.got[4].startsWith('\0\0' + name + '\n900\n') && !strict.got[4].includes(user), 'and the next sign-in for the same relay');
		strict.says(0, '\0' + '0123456789abcdef');
		check(await strict.is(l => l.got.length === 6) && strict.got[5] === '\0\0', 'but none for a relay that nobody knows');
		strict.says(0, '\x09\x01');
		check(await strict.is(l => l.got.length === 7) && strict.got[6] === '\0\x09', 'nor for a guest who is not there');
		cloud.broken = true;
		strict.says(0, '\x01\x01');
		check(await strict.is(l => l.got.length === 8) && strict.got[7] === nothing, 'when Cloudflare gives no sign-in, there is no relay');
		cloud.broken = false;
		await purse(Purse);
	}
	check(await status('/') === 404 && await status('/host/' + here) === 404 && await status('/host/../../etc') === 404, 'a web browser gets nothing');
	if (!online) {
		const full = room(), h = await line('host', full), guests = [];
		for (let i = 0; i < 9; i++) { // every guest writes at once, as the game does: a line on which nobody has written yet only hears much later that the line is over (wrangler dev, 2026-12-28)
			guests.push(await line('guest', full));
			guests[i].says(null, 'hi ' + i);
		}
		check(await guests[0].is(l => l.over === 4029) && guests.slice(1).every(g => !g.over), 'of nine guests at once the first has to go');
		check(await h.is(l => l.got.includes('\x01hi 8')), 'and the last guest gets the free number');
		const many = await Promise.all(Array.from({length: 40}, () => line('guest', room())));
		check(many.some(l => l.over), 'nobody may open lines without end');
	}
	for (const l of lines) l.ws.close();
	check(await other.is(() => lines.every(l => l.over)), 'every line ends with a goodbye');
}

// How much the relay may send, asked without a room, with a pretended note and a clock that the test moves.
async function purse(Purse) {
	const notes = {}, real = Date.now; let clock = Date.UTC(2027, 0, 20), writes = 0;
	Date.now = () => clock;
	const open = more => new Purse({blockConcurrencyWhile: f => f(), storage: {get: async k => structuredClone(notes[k]), put: async (k, v) => { notes[k] = structuredClone(v); writes++; }}}, {CLOUDFLARE_TURN_SERVER_ID: 'a', CLOUDFLARE_TURN_SERVER_API_TOKEN: 'b', TEST_API: `http://127.0.0.1:${PORT + 1}`, ...more});
	const p = open({}), minutes = n => { clock += n * 60000; };
	const eight = []; for (let i = 0; i < 9; i++) eight.push(await p.signs('one home', 'r' + i, false));
	check(eight.slice(0, 8).every(Boolean) && !eight[8], 'one home gets eight relays at once, and no ninth');
	check(await p.signs('another home', 'x', false) && writes === 9, 'another home still gets one, and each sign-in writes one note');
	minutes(16);
	check(!await p.signs('one home', 'r0', true) && await p.signs('one home', 'r9', false), 'a relay whose sign-in is over gets no next one, and the home may have relays again');
	let turns = 0; while (await p.signs('one home', 'r9', true)) { turns++; minutes(12); }
	check(turns === 47, `one relay lasts for ten hours at most (${turns})`);
	let more = 0; for (minutes(20); await p.signs('home ' + more, 's' + more, false); more++) minutes(2);
	check(notes.book.given.length === 80, `without the statistics the purse is empty after 80 sign-ins, because each may have cost 11.25 GB (${notes.book.given.length})`);
	check(!JSON.stringify(notes.book.given.slice(0, -10)).includes('home'), 'the note forgets the homes when the sign-ins are over');
	minutes(60 * 24 * 32);
	check(await p.signs('home', 'later', false) && notes.book.given.length === 1, 'and a month later the purse is full again');
	const q = open({CLOUDFLARE_TURN_ANALYTICS_API_TOKEN: 'c', CLOUDFLARE_TURN_ACCOUNT_ID: 'd'});
	cloud.used = 100; let many = 0;
	for (let i = 0; i < 300; i++, minutes(7)) many += !!await q.signs('h' + i, 'q' + i, false);
	check(many === 300, 'with the statistics the real number counts, and 300 sign-ins in a row are fine');
	cloud.used = 895; minutes(20);
	check(!await q.signs('h', 'last', false), 'until the relay has really sent too much');
	const asked = cloud.asked.findLast(x => x.where === '/graphql');
	check(asked.key === 'Bearer c' && asked.says.variables.a === 'd' && asked.says.variables.to > asked.says.variables.from, 'the statistics are asked with the key that may only read');
	cloud.used = 100; minutes(20); await q.signs('h', 'fine', false); cloud.broken = true; minutes(20);
	check(!await q.signs('h', 'broken', false), 'nothing breaks when Cloudflare says nothing');
	cloud.broken = false;
	Date.now = real;
}

if (!online) {
	await new Promise(done => api.listen(PORT + 1, '127.0.0.1', done));
	run = spawn('npx', ['wrangler', 'dev', '--var', 'CLOUDFLARE_TURN_SERVER_ID:the-server', '--var', 'CLOUDFLARE_TURN_SERVER_API_TOKEN:the-token', '--var', `TEST_API:http://127.0.0.1:${PORT + 1}`, '--ip', '127.0.0.1', '--port', PORT, '--inspector-port', 0, '--show-interactive-dev-session=false', '--persist-to', `/tmp/meet-${PORT}`], {cwd: import.meta.dirname, stdio: ['ignore', 'pipe', 'pipe'], detached: true, env: {...process.env, CI: '1', WRANGLER_HIDE_BANNER: 'true'}});
	let said = '';
	for (const from of [run.stdout, run.stderr]) from.on('data', text => { said += text; });
	const ready = () => new Promise(done => { const s = connect(PORT, '127.0.0.1', () => { s.destroy(); done(true); }).on('error', () => done(false)); });
	for (const end = Date.now() + 60000; Date.now() < end && !await ready();) await pause(200);
	if (!await ready()) { console.log('FAIL the meeting point never started\n' + said); wrong++; }
}
try { if (!wrong) await tests(); } finally { if (run && run.exitCode === null) process.kill(-run.pid); }
console.log(wrong ? 'FAILED' : 'ALL PASSED');
process.exit(wrong ? 1 : 0);
