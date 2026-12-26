// Two browsers play the build together, in a real room, and both are photographed: reference/duo.png, one row for each moment.
//   node test/duo.mjs [console commands for both, like "god;give smg"]      SITE=https://emerconn.com/gravescraper/ plays what's live
import {spawn, spawnSync} from 'node:child_process';
import {existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';

const CHROME = process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const root = join(import.meta.dirname, '..'), work = mkdtempSync(join(tmpdir(), 'duo-')), PORT = 7900 + process.pid % 900;
const sleep = ms => new Promise(r => setTimeout(r, ms));
const children = [], rows = [];
for (const s of ['SIGTERM', 'SIGINT', 'SIGHUP']) process.on(s, () => { children.forEach(c => c.kill()); process.exit(1); }); // or the browsers go on without us

async function browser(name) {
	const profile = join(work, name);
	children.push(spawn(CHROME, ['--headless=new', '--mute-audio', '--autoplay-policy=no-user-gesture-required', '--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--remote-debugging-port=0',
		`--user-data-dir=${profile}`, '--no-first-run', '--window-size=1152,700', 'about:blank'], {stdio: 'ignore'}));
	const file = join(profile, 'DevToolsActivePort');
	while (!existsSync(file)) await sleep(100);
	await sleep(300);
	const port = readFileSync(file, 'utf8').split('\n')[0];
	let tab;
	while (!(tab = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === 'page'))) await sleep(100);
	const ws = new WebSocket(tab.webSocketDebuggerUrl);
	await new Promise(r => ws.onopen = r);
	const waiting = {};
	let id = 0;
	ws.onmessage = m => {
		const d = JSON.parse(m.data);
		if (d.id) waiting[d.id]?.(d.result);
		else if (d.method === 'Runtime.exceptionThrown') console.log(name, 'CRASHED', d.params.exceptionDetails.exception?.description ?? d.params.exceptionDetails.text);
		else if (d.method === 'Runtime.consoleAPICalled' && /ERROR|error|FILM/.test(d.params.args.map(a => a.value).join(' '))) console.log(name, d.params.args.map(a => a.value).join(' ').slice(0, 300));
	};
	const cmd = (method, params = {}) => new Promise(r => { waiting[++id] = r; ws.send(JSON.stringify({id, method, params})); });
	const b = {
		cmd,
		js: async expression => (await cmd('Runtime.evaluate', {expression, awaitPromise: true, returnByValue: true}))?.result?.value,
		mouse: async (type, x, y, down) => {
			await cmd('Input.dispatchMouseEvent', {type, x, y, button: down === undefined ? 'none' : 'left', buttons: down ? 1 : 0, clickCount: 1});
			await sleep(80);
		},
		click: async (x, y) => { await b.mouse('mouseMoved', x, y); await b.mouse('mousePressed', x, y, true); await b.mouse('mouseReleased', x, y, false); },
		key: async (code, ms) => {
			const what = {code, key: code.replace(/^Key|^Digit/, '').toLowerCase(), windowsVirtualKeyCode: code.replace(/^Key|^Digit/, '').charCodeAt(0)};
			await cmd('Input.dispatchKeyEvent', {type: 'keyDown', ...what}); await sleep(ms); await cmd('Input.dispatchKeyEvent', {type: 'keyUp', ...what});
		},
		open: async url => {
			await cmd('Page.navigate', {url});
			while (!await b.js("location.host && document.readyState === 'complete' && !document.getElementById('status')")) await sleep(100);
			await sleep(1500);
		},
	};
	await cmd('Runtime.enable');
	await cmd('Page.enable');
	await cmd('Page.addScriptToEvaluateOnNewDocument', {source: readFileSync(join(root, 'test/pretend_mouse.js'), 'utf8')});
	await cmd('Emulation.setDeviceMetricsOverride', {width: 1152, height: 648, deviceScaleFactor: 1, mobile: false});
	return b;
}

let failed = false;
try {
	if (!process.env.SITE) children.push(spawn('npx', ['-y', 'wrangler@4.177.0', 'dev', '-c', join(root, 'web/wrangler.jsonc'), '--port', PORT, '--inspector-port', '0'], {stdio: 'ignore'}));
	const url = process.env.SITE ?? `http://localhost:${PORT}/gravescraper/`, asks = process.argv[2] ? '&cmd=' + encodeURIComponent(process.argv[2]) : '';
	while (!await fetch(url).then(r => r.ok, () => false)) await sleep(200);
	const [a, b] = await Promise.all([browser('ONE'), browser('TWO')]);
	const both = async what => rows.push([what, ...await Promise.all([a, b].map(async p => (await p.cmd('Page.captureScreenshot')).data))]);
	await a.open(url + '?seed=1' + asks);
	await a.mouse('mouseMoved', 850, 392); // PLAY WITH FRIENDS, on the right wall of your grave. The view follows the mouse
	await sleep(800);
	await a.click(850, 392);
	await sleep(700);
	const link = await a.js('location.href');
	console.log('the link:', link);
	if (!/\?room=[a-z0-9]{10}&seed=1$/.test(link)) throw Error('no link');
	await b.open(link + asks);
	await both('in the menu');
	await Promise.all([a.click(576, 200), b.click(576, 200)]);
	await a.key('KeyW', 700);
	await sleep(300);
	for (let k = 0; k < 8; k++) await a.mouse('mouseMoved', 576 + k * 178, 200); // turns around
	await both('the one behind and the one in front');
	await sleep(4500);
	await both('the first zombies');
	await a.key('Digit3', 80); // what's in the pocket, if anything
	await sleep(1500);
	for (let k = 0; k < 6; k++) { await a.click(700, 200); await sleep(250); }
	await both('one shoots');
	await sleep(6000);
	await both('later');
	await a.cmd('Input.dispatchKeyEvent', {type: 'keyDown', code: 'Escape', key: 'Escape', windowsVirtualKeyCode: 27});
	await a.js('document.exitPointerLock()');
	await sleep(800);
	await both('one is in the menu');
	await a.click(576, 200);
	const other = (await a.cmd('Target.createTarget', {url: 'about:blank'})).targetId; // like someone who goes off to send the link
	await sleep(4500);
	console.log('hidden:', await a.js('document.hidden'));
	await both('one looks at another tab');
	await a.cmd('Target.closeTarget', {targetId: other});
	await a.cmd('Page.navigate', {url: 'about:blank'});
	await sleep(4000);
	await both('and gone');
} catch (e) {
	failed = true;
	console.log('FAILED:', e.message);
}
children.forEach(c => c.kill());
if (rows.length) {
	writeFileSync(join(work, 'page.html'), '<body style="margin:0;background:#000;color:#fff;font:14px sans-serif;display:grid;grid-template-columns:950px 950px">' +
		rows.map(([n, ...two]) => two.map(d => `<div>${n}<br><img style="width:950px" src="data:image/png;base64,${d}"></div>`).join('')).join(''));
	mkdirSync(join(root, 'reference'), {recursive: true});
	spawnSync(CHROME, ['--headless=new', `--user-data-dir=${join(work, 'page')}`, `--window-size=1900,${rows.length * 556 + 90}`, `--screenshot=${join(root, 'reference/duo.png')}`, 'file://' + join(work, 'page.html')]);
	console.log(`${rows.length} moments in reference/duo.png`);
}
await sleep(500);
rmSync(work, {recursive: true, force: true, maxRetries: 5, retryDelay: 200});
process.exit(failed ? 1 : 0);
