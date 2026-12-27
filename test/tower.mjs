// A player is the tower: the game in one browser and the phone's page in another, in a real room, photographed from both sides:
// reference/tower.png, one row for each moment. The phone's browser reads the code off a picture of the game, as a phone would.
//   ./build.sh && node test/tower.mjs [floor, 2 if you don't say]      KEEP=1 also keeps each picture as a separate file: reference/tower1a.png is the game
import {spawn, spawnSync} from 'node:child_process';
import {existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {answers, freePort} from './port.mjs';

const CHROME = process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const root = join(import.meta.dirname, '..'), work = mkdtempSync(join(tmpdir(), 'tower-')), PORT = await freePort();
const WIDE = 1280, HIGH = 720, PHONE = [390, 844], FLOOR = process.argv[2] ?? '2';
const sleep = ms => new Promise(r => setTimeout(r, ms));
const children = [], rows = [];
for (const s of ['SIGTERM', 'SIGINT', 'SIGHUP']) process.on(s, () => { children.forEach(c => c.kill()); process.exit(1); }); // or the browsers go on without us
let failed = false;
const check = (ok, what) => { console.log(ok ? 'PASS tower:' : 'FAIL tower:', what); failed ||= !ok; };

async function browser(name, phone) {
	const profile = join(work, name);
	children.push(spawn(CHROME, ['--headless=new', '--mute-audio', '--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--enable-experimental-web-platform-features', '--remote-debugging-port=0',
		`--user-data-dir=${profile}`, '--no-first-run', `--window-size=${phone ? PHONE : [WIDE, HIGH]}`, 'about:blank'], {stdio: 'ignore'}));
	const file = join(profile, 'DevToolsActivePort');
	while (!existsSync(file)) await sleep(100);
	await sleep(300);
	const port = readFileSync(file, 'utf8').split('\n')[0];
	let tab;
	while (!(tab = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === 'page'))) await sleep(100);
	const ws = new WebSocket(tab.webSocketDebuggerUrl);
	await new Promise(r => ws.onopen = r);
	const waiting = {}, said = [];
	let id = 0;
	ws.onmessage = m => {
		const d = JSON.parse(m.data);
		if (d.id) waiting[d.id]?.(d.result);
		else if (d.method === 'Runtime.exceptionThrown') { check(false, name + ' crashed: ' + (d.params.exceptionDetails.exception?.description ?? d.params.exceptionDetails.text)); }
		else if (d.method === 'Runtime.consoleAPICalled') { const text = d.params.args.map(a => a.value).join(' '); said.push(text); if (/ERROR|rror:/.test(text)) console.log(name, text.slice(0, 300)); }
	};
	const cmd = (method, params = {}) => new Promise(r => { waiting[++id] = r; ws.send(JSON.stringify({id, method, params})); });
	const b = {
		cmd, said,
		js: async expression => (await cmd('Runtime.evaluate', {expression, awaitPromise: true, returnByValue: true}))?.result?.value,
		picture: async () => (await cmd('Page.captureScreenshot'))?.data,
		mouse: async (type, x, y, down) => { await cmd('Input.dispatchMouseEvent', {type, x, y, button: down === undefined ? 'none' : 'left', buttons: down ? 1 : 0, clickCount: 1}); await sleep(80); },
		click: async (x, y) => { await b.mouse('mouseMoved', x, y); await sleep(700); await b.mouse('mousePressed', x, y, true); await b.mouse('mouseReleased', x, y, false); }, // the view of the grave follows the mouse first
		finger: async (type, x, y) => cmd('Input.dispatchTouchEvent', {type, touchPoints: type === 'touchEnd' ? [] : [{x, y}]}),
		tap: async (x, y) => { await b.finger('touchStart', x, y); await sleep(60); await b.finger('touchEnd'); },
		drag: async (from, to, ms = 350) => { await b.finger('touchStart', ...from); for (let k = 1; k <= 12; k++) { await sleep(ms / 12); await b.finger('touchMove', from[0] + (to[0] - from[0]) * k / 12, from[1] + (to[1] - from[1]) * k / 12); } await b.finger('touchEnd'); },
		console: async line => { // the game's own, typed into
			const press = async (key, code, text) => { for (const type of ['keyDown', 'keyUp']) { await cmd('Input.dispatchKeyEvent', {type, key, code, text: type === 'keyDown' ? text : undefined, windowsVirtualKeyCode: key === 'Enter' ? 13 : key.toUpperCase().charCodeAt(0)}); await sleep(40); } };
			await press('`', 'Backquote', '`');
			for (const c of line) await press(c, c === ' ' ? 'Space' : /\d/.test(c) ? 'Digit' + c : 'Key' + c.toUpperCase(), c);
			await press('Enter', 'Enter', '\r');
			await press('`', 'Backquote', '`');
		},
	};
	await cmd('Runtime.enable');
	await cmd('Page.enable');
	if (!phone) await cmd('Page.addScriptToEvaluateOnNewDocument', {source: readFileSync(join(root, 'test/pretend_mouse.js'), 'utf8')});
	await cmd('Emulation.setDeviceMetricsOverride', phone ? {width: PHONE[0], height: PHONE[1], deviceScaleFactor: 2, mobile: true} : {width: WIDE, height: HIGH, deviceScaleFactor: 1, mobile: false});
	if (phone) await cmd('Emulation.setTouchEmulationEnabled', {enabled: true, maxTouchPoints: 1});
	return b;
}

async function until(what, fn, ms = 15000) {
	for (const end = Date.now() + ms; Date.now() < end; await sleep(80)) { const v = await fn(); if (v) { check(true, what); return v; } }
	check(false, 'timed out: ' + what);
}

try {
	children.push(spawn('npx', ['-y', 'wrangler@4.177.0', 'dev', '-c', join(root, 'web/wrangler.jsonc'), '--port', PORT, '--inspector-port', '0'], {stdio: 'ignore'}));
	const url = `http://localhost:${PORT}/gravescraper/`;
	await answers(url);
	const [game, phone] = await Promise.all([browser('game'), browser('phone', true)]);
	const both = async what => rows.push([what, ...await Promise.all([game.picture(), phone.picture()])]);
	await phone.cmd('Page.navigate', {url: url + 'tower'});
	await until('the page without a code says so', () => phone.js("trouble === 'nocode'"));
	await game.cmd('Page.navigate', {url: url + '?seed=1&cmd=god'});
	await until('the game loads', () => game.js("location.host && document.readyState === 'complete' && !document.getElementById('status')"), 60000);
	await sleep(1500);
	await game.click(955, 485); // INVITE THE TOWER, on the right wall of your grave
	await sleep(3300);
	const stone = await game.picture();
	const link = await phone.js(`(async () => { const i = new Image(); i.src = 'data:image/png;base64,${stone}'; await i.decode(); return (await new BarcodeDetector({formats: ['qr_code']}).detect(i))[0]?.rawValue; })()`);
	check(new RegExp(`^http://localhost:${PORT}/gravescraper/tower#[a-z0-9]{10}$`).test(link), 'a phone can read the code on the stone: ' + link);
	if (!link) { rows.push(['the stone', stone, stone]); throw Error('no code'); }
	await phone.cmd('Page.navigate', {url: 'about:blank'});
	await phone.cmd('Page.navigate', {url: link});
	await until('the phone that scans the code gets the floor', () => phone.js("typeof plan !== 'undefined' && plan && plan.rows.length > 5 && !trouble"));
	rows.push(['scanned', stone, await phone.picture()]);
	await sleep(1200);
	await both('the phone page knows, and you know what you are');
	const other = await phone.js(`new Promise(r => { const l = new WebSocket(location.href.replace('http', 'ws').replace(/tower#(.*)/, 'tower/$1') + '?as=hand&me=somebodyelse'); l.onclose = e => r(e.reason); l.onmessage = () => r('let in'); })`);
	check(other === 'taken', 'nobody else gets in meanwhile (' + other + ')');
	const thief = await phone.js(`new Promise(r => { const l = new WebSocket(location.href.replace('http', 'ws').replace(/tower#(.*)/, 'tower/$1') + '?as=game&me=somebodyelse'); l.onclose = e => r(e.reason); l.onmessage = () => r('let in'); })`);
	check(thief === 'nobody', 'and nobody with the code can pretend to be the game (' + thief + ')');
	await phone.tap(195, 700);
	await until('the tower game begins with a touch', () => phone.js('started'));
	await sleep(700);
	await phone.tap(195, 400);
	await sleep(250);
	await both('earth falls into the grave');
	await game.click(640, 200);
	await sleep(2600);
	await game.console('floor ' + FLOOR);
	await until('the phone sees the new floor', () => phone.js('plan.floor === ' + FLOOR));
	await sleep(3500);
	await both('the floor from above');
	// Everything a finger does. `spot`, `lamps`, `doors` and the rest are the page's own.
	const at = (what) => phone.js(`(() => { const found = ${what}; return found && [found.sx, found.sy, found.i]; })()`);
	const full = () => until('the hand of the tower fills', () => phone.js('state.blood > 3.05'), 20000);
	const near = "sort((a, b) => Math.hypot(a.x - people[0].x, a.z - people[0].z) - Math.hypot(b.x - people[0].x, b.z - people[0].z))";
	await full();
	const lamp = await at(`lamps().filter(l => !l.dark).${near}[0]`);
	if (lamp) { // on a floor with a power cut there's none
		await phone.tap(lamp[0], lamp[1]);
		await until('a lamp goes out', () => phone.js(`lampsHeld >> ${lamp[2]} & 1`), 5000);
		await both('a lamp');
	}
	await full();
	const you = await phone.js('spot(people[0].x, people[0].z)'), ahead = await phone.js('(() => { const w = people[0].way, [a, b] = plan.turned ? [Math.cos(w), Math.sin(w)] : [Math.sin(w), -Math.cos(w)]; return [a * s, b * s]; })()');
	const from = [you[0] + ahead[0] * 4.4 + 18, you[1] + ahead[1] * 4.4 + 10], slaps = await phone.js(`from_edge(under(${from}), under(${you}))`); // you may be looking at an edge
	for (let tries = 0; tries < 3 && !slaps; tries++) { // a zombie may walk into the player's shots
		await full();
		await phone.drag(from, [you[0] + ahead[0] * 2.1, you[1] + ahead[1] * 2.1], 500);
		await sleep(700);
		if (!tries) await both('the floor heaves where the tower scratched');
		if (await phone.js('plan.rig')) break; // on a rig there's steam, and no hand
		for (let k = 0; k < 6 && !await phone.js('blind > now'); k++) { const x = 640 + [0, 45, 90, -45, 60, 20][k]; await game.mouse('mouseMoved', x, 360); await sleep(60); await game.mouse('mousePressed', x, 360, true); await game.mouse('mouseReleased', x, 360, false); }
		await game.mouse('mouseMoved', 640, 360);
		await sleep(300);
		const hit = await phone.js('blind > now');
		if (hit || tries === 2) check(hit, 'shoot the hand of the tower, and the tower goes blind');
		if (!hit) continue;
		await sleep(200);
		await both('shot');
		break;
	}
	await sleep(3200);
	await full();
	const before = await phone.js('enemies.size');
	await phone.drag(from, [you[0] + ahead[0] * 2.4, you[1] + ahead[1] * 2.4], 500);
	await sleep(1350);
	await both('a zombie climbs out');
	await sleep(700);
	await both('and here the zombies come');
	if (!slaps && !await phone.js('plan.rig')) await until('there is one more zombie', () => phone.js(`enemies.size > ${before}`), 4000);
	await full();
	await phone.finger('touchStart', you[0] + ahead[0] * 2.2, you[1] + ahead[1] * 2.2);
	await sleep(620);
	await both('pressing');
	await sleep(400);
	await phone.finger('touchEnd');
	await sleep(1500);
	await until('the tower brought something down', () => phone.js("done.has('roof')"), 4000);
	await both('the roof, or lightning');
	const id = await phone.js('plan.id'); // the same floor once more, before anybody has got to you
	await game.console('floor ' + FLOOR);
	await until('the phone sees that the floor starts again', () => phone.js('plan.id !== ' + id));
	await sleep(2500);
	// In the open there are no doors, but an edge
	if (await phone.js('!plan.inside && !plan.rig')) {
		await full();
		const edge = await phone.js('(() => { const e = an_edge(); return e && [e.sx, e.sy, ...e.in]; })()');
		if (edge) {
			const [x, y, u, v] = edge, straight = [x + u * 110, y + v * 110];
			await phone.finger('touchStart', x, y);
			for (let k = 1; k < 9; k++) { await sleep(50); await phone.finger('touchMove', x + (straight[0] - x) * k / 8, y + (straight[1] - y) * k / 8); }
			await both('pulling a hand over the edge');
			await phone.finger('touchEnd');
			await until('the hand comes', () => phone.js("cracks.some(c => c.deed === 'slap')"), 4000);
			await sleep(900);
			await both('the hand stands over the edge');
			await sleep(700);
			await both('and comes down');
			await sleep(3500);
		}
	}
	const door = await at(`doors().filter(d => d.state !== 3).map(d => ({...d, turn: Math.atan2(Math.sin(Math.atan2(people[0].x - d.x, people[0].z - d.z) + people[0].way), Math.cos(Math.atan2(people[0].x - d.x, people[0].z - d.z) + people[0].way))})).filter(d => Math.abs(d.turn) < 1.2).${near}[0]`); // a door the player can turn to: a mouse can't go further than the browser window
	if (door) { // the player walks up to the door, pushes the door open and goes back to the old place
		const turn = await phone.js(`(() => { const d = doors()[${door[2]}], a = Math.atan2(people[0].x - d.x, people[0].z - d.z) + people[0].way; return Math.atan2(Math.sin(a), Math.cos(a)); })()`);
		await game.mouse('mouseMoved', 640, 360);
		for (let k = 1; k <= 8; k++) await game.mouse('mouseMoved', 640 - turn / .0022 * k / 8, 360);
		const walk = (key, type) => game.cmd('Input.dispatchKeyEvent', {type, code: 'Key' + key, key: key.toLowerCase(), windowsVirtualKeyCode: key.charCodeAt(0)});
		await walk('W', 'keyDown');
		const began = Date.now();
		await until('you push a door open', () => phone.js(`[1, 2, 3].includes(doorState[${door[2]}])`), 4000);
		await walk('W', 'keyUp');
		await walk('S', 'keyDown');
		await sleep((Date.now() - began) * 1.1);
		await walk('S', 'keyUp');
		await full();
		[door[0], door[1]] = await phone.js(`(() => { const d = doors()[${door[2]}]; return [d.sx, d.sy]; })()`);
		await phone.drag([door[0], door[1]], [door[0] + 22, door[1] + 14], 120);
		await sleep(700);
		await both('the hand of the tower comes down over a door');
		await until('and slams the door', () => phone.js(`doorState[${door[2]}] === 4`), 4000);
		await both('the door');
	}
	await until('a zombie is out of the ground', () => phone.js("[...enemies.values()].some(e => !e.rising)"), 20000);
	await full();
	const one = await phone.js("(() => { const c = crowd().filter(c => !c.e.rising)[0]; return [c.sx, c.sy, c.id]; })()");
	await phone.finger('touchStart', one[0], one[1]);
	for (let k = 0; k < 8; k++) { await sleep(180); await phone.finger('touchMove', one[0] + k * 7, one[1] - k * 5); }
	await until('one hangs on strings', () => phone.js(`enemies.get(${one[2]})?.held`), 4000);
	await both('a zombie on strings');
	await phone.finger('touchEnd');
	// While the players shop
	await sleep(1500);
	await game.console('clear');
	await until('the players shop, and the tower gets the floor overhead', () => phone.js(`state.next && plan.floor === ${+FLOOR + 1}`), 8000);
	await sleep(2500);
	await phone.tap(150, 330);
	await sleep(700);
	await both('steps overhead');
	const trap = await phone.js("(() => { for (let k = 0; k < 900; k++) { const u = Math.random() * plan.gw, v = Math.random() * plan.gh, [x, y] = on(u, v); if (y > 160 && y < 560 && x > 60 && x < 330 && floor_at([u, v]) === '.' && floor_at([u, v + 2]) === '.' && floor_at([u, v + 1]) === '.' && !at_edge([u, v]) && !at_edge([u, v + 2]) && !near([...doors(), ...lamps()], x, y, 27)) return [x, y, on(u, v + 2)[1]]; } })()");
	if (trap) {
		await phone.drag([trap[0], trap[1]], [trap[0], trap[2]], 350);
		await until('the tower sets a trap in the floor', () => phone.js('!!trap && !!state.trap'), 4000);
		await sleep(700);
		await both('a trap on the next floor');
	}
	// The tower had the players
	await game.console('floor ' + FLOOR);
	await sleep(2500);
	await game.console('god');
	await game.console('spawn runner 9');
	await until('the tower ate the players', () => phone.js('!!state.over'), 90000);
	await sleep(700);
	await both('the tower ate the players');
	await sleep(4200);
	await both('how the players died');
	await game.click(640, 200);
	await sleep(3500);
	// Thrown out
	await game.cmd('Input.dispatchKeyEvent', {type: 'keyDown', code: 'Escape', key: 'Escape', windowsVirtualKeyCode: 27});
	await game.js('document.exitPointerLock()');
	await sleep(1500);
	await both('in the menu');
	await game.click(955, 485);
	await until('the tower can be thrown out', () => phone.js("trouble === 'out'"), 6000);
	await sleep(500);
	await both('thrown out');
} catch (e) {
	failed = true;
	console.log('FAILED:', e.message);
}
children.forEach(c => c.kill());
if (rows.length) {
	mkdirSync(join(root, 'reference'), {recursive: true});
	if (process.env.KEEP) rows.forEach(([, a, b], i) => { writeFileSync(join(root, `reference/tower${i + 1}a.png`), Buffer.from(a, 'base64')); writeFileSync(join(root, `reference/tower${i + 1}b.png`), Buffer.from(b, 'base64')); });
	const across = 2, many = Math.ceil(rows.length / across);
	writeFileSync(join(work, 'page.html'), `<body style="margin:0;background:#000;color:#fff;font:14px sans-serif;display:grid;grid-template-columns:repeat(${across},950px)">` +
		rows.map(([n, a, b]) => `<div>${n}<br><img style="height:400px" src="data:image/png;base64,${a}"> <img style="height:400px" src="data:image/png;base64,${b}"></div>`).join(''));
	spawnSync(CHROME, ['--headless=new', `--user-data-dir=${join(work, 'page')}`, `--window-size=1900,${many * 424 + 90}`, `--screenshot=${join(root, 'reference/tower.png')}`, 'file://' + join(work, 'page.html')]);
	console.log(`${rows.length} moments in reference/tower.png`);
}
await sleep(500);
rmSync(work, {recursive: true, force: true, maxRetries: 5, retryDelay: 200});
process.exit(failed ? 1 : 0);
