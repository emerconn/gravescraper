// Opens the game like a visitor and says when each step of loading is over, in ms since the page was asked for.
//   ./build.sh && node test/load.mjs        SIZE=1728x1080x2 is the default
// UNTIL="sounds ready" node test/load.mjs   waits for the last sound variant too.
// Anything the game prints that starts with "LOAD" is shown as a step too, so put those where you want to look, and take them out again.
import {spawn} from 'node:child_process';
import {existsSync, mkdtempSync, readFileSync, rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';

const CHROME = process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const root = join(import.meta.dirname, '..'), work = mkdtempSync(join(tmpdir(), 'load-')), PORT = 8100 + process.pid % 800;
const [wide, high, sharp] = (process.env.SIZE ?? '1728x1080x2').split('x');
const sleep = ms => new Promise(r => setTimeout(r, ms));
const children = [spawn('npx', ['-y', 'wrangler@4.177.0', 'dev', '-c', join(root, 'web/wrangler.jsonc'), '--port', PORT, '--inspector-port', '0'], {stdio: 'ignore'})];
for (const s of ['SIGTERM', 'SIGINT', 'SIGHUP']) process.on(s, () => { children.forEach(c => c.kill()); process.exit(1); }); // or the browser goes on without us
const url = process.env.URL ?? `http://localhost:${PORT}/gravescraper/?seed=1&load_sounds`;
while (!await fetch(url).then(r => r.ok, () => false)) await sleep(200);
children.push(spawn(CHROME, ['--headless=new', '--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--mute-audio', '--autoplay-policy=no-user-gesture-required', '--remote-debugging-port=0', `--user-data-dir=${join(work, 'profile')}`,
	'--no-first-run', `--window-size=${wide},${high}`, `--force-device-scale-factor=${sharp}`, 'about:blank'], {stdio: 'ignore'}));
const file = join(work, 'profile/DevToolsActivePort');
while (!existsSync(file)) await sleep(100);
await sleep(500);
const port = readFileSync(file, 'utf8').split('\n')[0];
const tab = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === 'page');
const ws = new WebSocket(tab.webSocketDebuggerUrl);
await new Promise(r => ws.onopen = r);
let id = 0, start = 0;
const waiting = {}, names = {};
const send = (method, params = {}) => new Promise(r => { waiting[++id] = r; ws.send(JSON.stringify({id, method, params})); });
const say = what => console.log(String(Date.now() - start).padStart(6), what);
let done;
const finished = new Promise(r => done = r);
ws.onmessage = m => {
	const d = JSON.parse(m.data);
	waiting[d.id]?.(d.result);
	if (d.method === 'Network.requestWillBeSent') names[d.params.requestId] = d.params.request.url.split('/').pop().split('?')[0];
	if (d.method === 'Network.loadingFinished' && d.params.encodedDataLength > 20000) say(`downloaded ${names[d.params.requestId]}, ${(d.params.encodedDataLength / 1e6).toFixed(1)} MB`);
	if (d.method !== 'Runtime.consoleAPICalled') return;
	const text = d.params.args.map(a => a.value).join(' ').trim();
	if (text.startsWith('LOAD ')) say(text.slice(5));
	if (text === 'LOAD ' + (process.env.UNTIL ?? 'the loading screen is gone')) setTimeout(done, 300);
};
for (const m of ['Runtime.enable', 'Page.enable', 'Network.enable']) await send(m);
await send('Page.addScriptToEvaluateOnNewDocument', {source: readFileSync(join(import.meta.dirname, 'pretend_mouse.js'), 'utf8') + `;
	(() => { const seen = setInterval(() => { if (document.getElementById('status') === null && document.body && document.querySelector('canvas')) { clearInterval(seen); console.log('LOAD the loading screen is gone'); } }, 10);
	const P = WebGL2RenderingContext.prototype, link = P.linkProgram, ask = P.getProgramParameter; let n = 0, ms = 0; P.linkProgram = function(p) { n++; return link.call(this, p); };
	P.getProgramParameter = function(p, w) { const t = performance.now(), r = ask.call(this, p, w); ms += performance.now() - t; return r; }; window.shaders = () => n + ' shaders, ' + Math.round(ms) + ' ms waiting for them'; })();`});
start = Date.now();
await send('Page.navigate', {url});
await Promise.race([finished, sleep(40000)]);
say((await send('Runtime.evaluate', {expression: 'shaders()'})).result.value);
children.forEach(c => c.kill());
await sleep(300);
rmSync(work, {recursive: true, force: true, maxRetries: 5, retryDelay: 200});
process.exit(0);
