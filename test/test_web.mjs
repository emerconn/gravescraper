// Smoke test: plays with the menu of the real web build in headless Chrome.
// Usage: node test/test_web.mjs   (CHROME=/path/to/chrome if Chrome isn't in the usual macOS place)
import {spawn} from 'node:child_process';
import {existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {freePort} from './port.mjs';

const CHROME = process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const PORT = await freePort();
const root = import.meta.dirname;
const profile = mkdtempSync(join(tmpdir(), 'godot-web-'));
const children = [];
for (const s of ['SIGTERM', 'SIGINT', 'SIGHUP']) process.on(s, () => { children.forEach(c => c.kill()); process.exit(1); }); // or the browser goes on without us
const sleep = ms => new Promise(r => setTimeout(r, ms));

async function until(what, fn, ms = 30000) {
	for (const end = Date.now() + ms; Date.now() < end; await sleep(100)) {
		const v = await fn();
		if (v) {
			console.log('PASS web:', what);
			return v;
		}
	}
	throw Error('timed out: ' + what);
}

async function run() {
	children.push(spawn('npx', ['-y', 'wrangler@4.177.0', 'dev', '-c', join(root, '../web/wrangler.jsonc'), '--port', PORT, '--inspector-port', '0'], {stdio: 'ignore'}));
	const url = `http://localhost:${PORT}/gravescraper/`;
	await until('server is up', () => fetch(url).then(r => r.ok, () => false));
	children.push(spawn(CHROME, ['--headless=new', '--mute-audio', '--remote-debugging-port=0', `--user-data-dir=${profile}`,
		'--no-first-run', '--enable-unsafe-swiftshader', '--window-size=1152,648', 'about:blank'], {stdio: 'ignore'}));
	const portFile = join(profile, 'DevToolsActivePort');
	const port = await until('Chrome is up', () => existsSync(portFile) && readFileSync(portFile, 'utf8').split('\n')[0]);
	const tab = await until('tab is open', async () => (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === 'page'));

	const ws = new WebSocket(tab.webSocketDebuggerUrl);
	await new Promise(r => ws.onopen = r);
	const waiting = {}, errors = [], logs = [];
	let id = 0;
	ws.onmessage = m => {
		const d = JSON.parse(m.data);
		if (d.id) waiting[d.id](d.result);
		else if (d.method === 'Runtime.exceptionThrown') errors.push(d.params.exceptionDetails.text);
		else if (d.method === 'Runtime.consoleAPICalled' && d.params.type === 'log') logs.push(d.params.args.map(a => a.value).join(' ').trim());
		else if (d.method === 'Runtime.consoleAPICalled' && d.params.type === 'error') errors.push(d.params.args.map(a => a.value).join(' '));
	};
	const cmd = (method, params = {}) => new Promise(r => {
		waiting[++id] = r;
		ws.send(JSON.stringify({id, method, params}));
	});
	const js = async expression => (await cmd('Runtime.evaluate', {expression, awaitPromise: true, returnByValue: true}))?.result?.value; // nothing if the page was just navigating
	const mouse = async (type, x, y, down) => {
		await cmd('Input.dispatchMouseEvent', {type, x, y, button: down === undefined ? 'none' : 'left', buttons: down ? 1 : 0, clickCount: 1});
		await sleep(80); // let Godot see each step in a separate frame
	};
	const locked = () => js('!!document.pointerLockElement');

	await cmd('Runtime.enable');
	await cmd('Page.enable'); // or the script below never runs
	await cmd('Page.addScriptToEvaluateOnNewDocument', {source: readFileSync(join(root, 'pretend_mouse.js'), 'utf8')});
	// Bluetooth headphones on a call: the sound card runs at half the usual rate. `heard` is what comes out.
	await cmd('Page.addScriptToEvaluateOnNewDocument', {source: `
		AudioContext = class extends AudioContext { constructor(o) { super({sampleRate: 24000, ...o}); } };
		const connect = AudioNode.prototype.connect;
		AudioNode.prototype.connect = function (to, ...rest) {
			if (to === this.context.destination) connect.call(this, window.heard = this.context.createAnalyser());
			return connect.call(this, to, ...rest);
		};`});
	await cmd('Page.navigate', {url});
	await cmd('Emulation.setDeviceMetricsOverride', {width: 1152, height: 648, deviceScaleFactor: 1, mobile: false});
	await until('game loads', () => js("location.port && document.readyState === 'complete' && !document.getElementById('status')"));
	await js('new Promise(r => { let n = 30; const f = () => n-- ? requestAnimationFrame(f) : r(); f(); })');

	if (!/^.+\|[1-9]/.test(await js('window.pace?.what'))) throw Error('the game cannot see how long the frames take: ' + await js('window.pace?.what'));
	console.log('PASS web: the game finds out what this computer can do'); // quality.gd

	// Pull the eye on the left wall of the player's grave all the way back. The view follows the mouse, so try a little higher and lower.
	for (let y = 330; y <= 390; y += 20) {
		await mouse('mouseMoved', 240, y);
		await sleep(700);
		await mouse('mousePressed', 240, y, true);
		for (let x = 200; x >= 40; x -= 40) await mouse('mouseMoved', x, y, true);
		await mouse('mouseReleased', 40, y, false);
	}
	// Godot keeps user:// in IndexedDB, where the saved word survives a page reload.
	const saved = word => js(`new Promise(done => {
		const open = indexedDB.open('/userfs');
		open.onerror = () => done(false);
		open.onsuccess = () => {
			const db = open.result;
			if (!db.objectStoreNames.contains('FILE_DATA')) { db.close(); return done(false); }
			const all = db.transaction('FILE_DATA').objectStore('FILE_DATA').getAll();
			all.onerror = () => { db.close(); done(false); };
			all.onsuccess = () => {
				db.close();
				done(all.result.some(f => f.contents && new TextDecoder().decode(f.contents).includes('${word}')));
			};
		};
	})`);
	await until('sensitivity is saved in the browser', () => saved('sensitivity=0.1'));
	const press_wall = async (y, times = 1) => { // on your right
		await mouse('mouseMoved', 872, y);
		await sleep(850);
		for (; times; times--) {
			await mouse('mousePressed', 872, y, true);
			await mouse('mouseReleased', 872, y, false);
		}
		if (await locked()) throw Error('pressing something on the wall started the game');
	};
	await press_wall(484);
	await until('headphones selected', () => saved('headphones=true'));
	await press_wall(556);
	await until('the quality can be fixed', () => saved('quality=3'));
	await press_wall(556, 4);
	await until('and be automatic again', () => saved('quality=-1'));
	if (await locked()) throw Error('using the slider started the game');
	console.log('PASS web: using the slider does not start the game');

	// Two people in the real room, one person comes back, and what one person sends reaches the other.
	const met = await js(`new Promise(done => {
		const dial = me => new WebSocket(new URL('room/testroom1?build=1&me=' + me, location.href).href.replace('http', 'ws'));
		const a = dial('a'), said = [];
		a.binaryType = 'arraybuffer';
		a.onopen = () => dial('b').onopen = () => { const b = dial('b'); b.onopen = () => b.send(new Uint8Array([255, 1, 42])); };
		a.onmessage = m => {
			said.push(typeof m.data === 'string' ? Object.keys(JSON.parse(m.data))[0] : [...new Uint8Array(m.data)].join());
			if (typeof m.data !== 'string') { a.close(); done(said.join(' ')); }
		};
		setTimeout(() => done('nothing after ' + said.join(' ')), 4000);
	})`);
	if (met !== 'you came left came 1,1,42') throw Error('players do not meet in a room: ' + met);
	console.log('PASS web: players meet in a room');

	// A game and the phone of the friend who is the game's tower, in the room for the two (web/tower.js): nobody else gets in, and a code is no proof of being the game.
	const haunted = await js(`(async () => {
		const secret = 'a secret nobody knows', letters = 'abcdefghjkmnpqrstuvwxyz23456789', said = [];
		const code = [...new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(secret))).slice(0, 10)].map(b => letters[b % letters.length]).join('');
		const dial = (as, me, to = code) => new Promise(done => {
			const line = new WebSocket(new URL('tower/' + to + '?as=' + as + '&me=' + encodeURIComponent(me), location.href).href.replace('http', 'ws'));
			line.binaryType = 'arraybuffer';
			line.heard = [];
			line.onmessage = m => { line.heard.push(typeof m.data === 'string' ? m.data : [...new Uint8Array(m.data)].join()); done(line); };
			line.onclose = e => done(e.reason);
			setTimeout(() => done('nothing'), 4000);
		});
		said.push(await dial('hand', 'an early phone'), await dial('game', 'another game'));
		const game = await dial('game', secret), hand = await dial('hand', 'the phone');
		said.push(await dial('hand', 'another phone'));
		hand.send(new Uint8Array([2, 9, 9]));
		game.send(new Uint8Array([1, 5]));
		await new Promise(r => setTimeout(r, 400));
		said.push(game.heard.join(' '), hand.heard.join(' '));
		const again = await dial('hand', 'the phone'); // the phone's line broke, and nobody has noticed
		said.push(again.heard[0]);
		again.send(new Uint8Array(200)); // too long
		await new Promise(r => setTimeout(r, 300));
		said.push(again.readyState > 1 ? 'thrown out' : 'still there');
		game.close();
		return said.join(' | ');
	})()`);
	const should = 'nobody | nobody | taken | {"you":"game","hand":false} {"hand":true} 2,9,9 | {"you":"hand","hand":true} 1,5 | {"you":"hand","hand":true} | thrown out';
	if (haunted !== should) throw Error('the room of the tower:\n' + haunted + '\n' + should);
	console.log('PASS web: only a phone that has the code can be the tower, one at a time');

	// Does the browser get to act on a key, or does Godot swallow the key?
	const reaches = keys => js(`document.getElementById('canvas').dispatchEvent(
		new KeyboardEvent('keydown', {key: 'r', code: 'KeyR', bubbles: true, cancelable: true, ...${JSON.stringify(keys)}}))`);
	if (await reaches({})) throw Error('Godot is not getting plain keys');
	for (const keys of [{metaKey: true}, {metaKey: true, shiftKey: true}, {ctrlKey: true}])
		if (!await reaches(keys)) throw Error('Godot swallows the reload shortcut ' + JSON.stringify(keys));
	console.log('PASS web: reload shortcuts work while paused');

	await mouse('mouseMoved', 576, 200);
	await mouse('mousePressed', 576, 200, true);
	await mouse('mouseReleased', 576, 200, false);
	await until('clicking elsewhere starts the game', locked);
	// The console, typed into like a person would.
	const press = async (key, code, text) => {
		await cmd('Input.dispatchKeyEvent', {type: 'keyDown', key, code, text, windowsVirtualKeyCode: key.length === 1 ? key.toUpperCase().charCodeAt(0) : key === 'Escape' ? 27 : 13});
		await sleep(60);
		await cmd('Input.dispatchKeyEvent', {type: 'keyUp', key, code});
		await sleep(60);
	};
	await sleep(4000); // the sounds are still being made, on every core, next to four other suites
	await press('`', 'Backquote', '`');
	for (const c of 'echo hi') await press(c, c === ' ' ? 'Space' : 'Key' + c.toUpperCase(), c);
	await press('Enter', 'Enter', '\r');
	await until('the console takes typed commands', () => logs.includes('hi'));
	await press('`', 'Backquote', '`');
	const sound = await js(`new Promise(done => {
		const wave = new Float32Array(heard.fftSize);
		let loudest = 0, n = 30;
		const listen = () => {
			heard.getFloatTimeDomainData(wave);
			for (const v of wave) loudest = Math.max(loudest, Math.abs(v)); // stays NaN once the sound was NaN
			n-- ? setTimeout(listen, 100) : done(heard.context.state + ' ' + heard.context.sampleRate + ' ' + loudest);
		};
		listen();
	})`);
	if (!sound.startsWith('running 48000 ') || !(+sound.split(' ')[2] > 0.003)) throw Error('no sound with headphones on a call: ' + sound);
	console.log('PASS web: you hear the game with headphones on a call');
	// Esc pauses (the browser lets go of the mouse), and Esc again resumes; the next key takes the mouse back.
	await js('document.exitPointerLock()');
	await sleep(300);
	const esc = () => press('Escape', 'Escape');
	await esc();
	if (await locked()) throw Error('Esc alone took the mouse');
	await press('w', 'KeyW', 'w');
	await until('Esc resumes the game', locked);
	await js('document.exitPointerLock()');
	await sleep(300);
	await press('w', 'KeyW', 'w');
	await sleep(200);
	if (await locked()) throw Error('a key other than Esc resumed the game');
	await cmd('Page.reload', {ignoreCache: true});
	await sleep(300);
	await until('a hard refresh starts the game too', () => js("crossOriginIsolated && document.readyState === 'complete' && !document.getElementById('status')"));
	if (process.env.SHOT) writeFileSync(process.env.SHOT, Buffer.from((await cmd('Page.captureScreenshot')).data, 'base64'));
	await sleep(500);
	await press_wall(484);
	await until('headphones survived reload and switched back to speakers', () => saved('headphones=false'));
	if (errors.length) throw Error('browser errors:\n' + errors.join('\n'));
}

let failed = false;
try {
	await run();
} catch (e) {
	failed = true;
	console.log('FAIL web:', e.message);
}
await Promise.all(children.map(c => c.exitCode !== null || new Promise(r => { c.on('exit', r); c.on('error', r); c.kill(); })));
rmSync(profile, {recursive: true, force: true, maxRetries: 5, retryDelay: 200});
process.exit(failed ? 1 : 0);
