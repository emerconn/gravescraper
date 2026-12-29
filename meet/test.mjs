// Tests of the meeting point: node meet/test.mjs, after npm ci in this folder. The real Worker runs on this computer (wrangler dev). With MEET=wss://... the tests ask the
// meeting point on the internet, without the tests that would use up the minute.
import {spawn} from 'node:child_process';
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
const status = path => fetch(at.replace('ws', 'http') + path).then(r => r.status);

async function tests() {
	// The limit counts homes. Nobody can send another address than the real one, so the test asks the function
	const {home} = await import('data:text/javascript,' + encodeURIComponent(readFileSync(import.meta.dirname + '/worker.js', 'utf8').replace(/^import .*/m, 'class DurableObject {}')));
	check(home('2001:db8:7:9::1') === home('2001:db8:7:9:a:b:c:d') && home('2001:db8:7:9::1') !== home('2001:db8:7:8::1') && home('192.0.2.7') === '192.0.2.7', 'all IPv6 addresses of one home count as one');
	const here = room(), lonely = await line('guest', here);
	check(await lonely.is(l => l.over === 4004), 'a guest without a host hears that nobody is there');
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
	check(await late.is(l => l.over === 4004), 'when the host has left, nobody is there');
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
		check(many.some(l => l.over && l.over !== 4004), 'nobody may open lines without end');
	}
	for (const l of lines) l.ws.close();
	check(await other.is(() => lines.every(l => l.over)), 'every line ends with a goodbye');
}

if (!online) {
	run = spawn('npx', ['wrangler', 'dev', '--ip', '127.0.0.1', '--port', PORT, '--inspector-port', 0, '--show-interactive-dev-session=false', '--persist-to', `/tmp/meet-${PORT}`], {cwd: import.meta.dirname, stdio: ['ignore', 'pipe', 'pipe'], detached: true, env: {...process.env, CI: '1', WRANGLER_HIDE_BANNER: 'true'}});
	let said = '';
	for (const from of [run.stdout, run.stderr]) from.on('data', text => { said += text; });
	const ready = () => new Promise(done => { const s = connect(PORT, '127.0.0.1', () => { s.destroy(); done(true); }).on('error', () => done(false)); });
	for (const end = Date.now() + 60000; Date.now() < end && !await ready();) await pause(200);
	if (!await ready()) { console.log('FAIL the meeting point never started\n' + said); wrong++; }
}
try { if (!wrong) await tests(); } finally { if (run && run.exitCode === null) process.kill(-run.pid); }
console.log(wrong ? 'FAILED' : 'ALL PASSED');
process.exit(wrong ? 1 : 0);
