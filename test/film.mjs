// Stages a moment of the game and photographs it, on the real graphics chip. The project itself isn't touched.
//   node test/film.mjs scene.gd        writes reference/film.png, all shots on one page. KEEP=1 also keeps each by itself, full size
// scene.gd is the inside of a function that runs in a copy of arena.gd, unpaused, with no zombies coming. In it:
//   await shot("name")                 takes a picture with everything frozen
//   await measure("what", 4.0)         prints the frame rate and more over 4 seconds. "late": how many frames took over 8.3 ms, too
//                                      long for a 120 Hz screen. "step": how long the ones with a physics step take, half of them at 120
// SIZE=1728x1080x2 node test/film.mjs scene.gd is a MacBook's screen. Always measure like that.
// The sound runs, though nobody hears it: without it no sound would ever be over, they'd pile up, and the game would look slower and slower.
// WATCH=1 also says what the graphics chip was kept busy with, and which shaders weren't ready (gl_watch.js).
//   await mouse(0.5, 0.8)              moves the mouse to the middle and most of the way down, for menus. mouse(0.5, 0.8, true) clicks there
//   var e = put("walker", 0.0, 4.0)    a zombie standing 0 m to the right and 4 m ahead of the player
import {spawn, spawnSync} from 'node:child_process';
import {cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join, resolve} from 'node:path';

const CHROME = process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const root = join(import.meta.dirname, '..'), work = mkdtempSync(join(tmpdir(), 'film-')), PORT = 7000 + process.pid % 900;
const [wide, high, sharp] = (process.env.SIZE ?? '1280x720x1').split('x');
const sleep = ms => new Promise(r => setTimeout(r, ms));
for (const f of ['game', 'web', 'project.godot', 'export_presets.cfg', 'Dockerfile', 'build.sh']) cpSync(join(root, f), join(work, f), {recursive: true});
rmSync(join(root, 'reference/film.png'), {force: true}); // or a failed run shows the last one
const arena = join(work, 'game/arena.gd');
const scene = readFileSync(resolve(process.argv[2]), 'utf8').trimEnd().split('\n').map(l => '\t' + l).join('\n');
writeFileSync(arena, readFileSync(arena, 'utf8')
	.replace('var need_mouse := true', 'var need_mouse := false')
	.replace('\tfor line in from_address("cmd")', '\tfilm()\n\tfor line in from_address("cmd")') + `
func shot(what: String) -> void:
	get_tree().paused = true
	set_process(false)
	await get_tree().process_frame
	print("SHOT " + what)
	await get_tree().create_timer(0.35).timeout
	set_process(true)
	get_tree().paused = false

func mouse(x: float, y: float, down := false) -> void:
	print("MOUSE %f %f %d" % [x, y, int(down)])
	await get_tree().create_timer(0.3).timeout

func measure(what: String, secs: float) -> void:
	var t := 0.0
	var all: Array[float] = []
	var steps: Array[float] = []
	var physics := 0.0
	while t < secs:
		var before := Time.get_ticks_usec()
		var step := Engine.get_physics_frames()
		await get_tree().process_frame
		var d := (Time.get_ticks_usec() - before) / 1e6
		t += d
		all.append(d)
		if Engine.get_physics_frames() != step:
			steps.append(d)
			physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	all.sort()
	steps.sort()
	var middle: float = steps[steps.size() / 2] if steps else 0.0
	print("FILM %s: %d FPS, %.1f%% late, step %.1f ms, 99%% under %.1f ms, slowest frame %d ms, %d draw calls, %d nodes, scripts and physics %.1f ms" % [what, all.size() / t, 100.0 * all.filter(func(d: float) -> bool: return d > 0.0083).size() / all.size(), middle * 1000,
		all[int(all.size() * 0.99)] * 1000, all[-1] * 1000, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), physics / maxi(steps.size(), 1) * 1000])

func put(kind: String, right: float, ahead: float) -> Enemy:
	spawn_enemy(kind)
	var e: Enemy = get_tree().get_nodes_in_group("enemies")[-1]
	e.position = player.position + player.basis * Vector3(right, 0, -ahead)
	e.rising = 0.0
	e.ground = player.position.y
	e.speed = 0.0
	e.attack = 999.0
	return e

func film() -> void:
	seed(3)
	player.god = true
	await get_tree().create_timer(1.5).timeout
	timer = 1e9
	alive = 1000
	player.position = cell_center(9, 14)
	player.rotation.y = 0
${scene}
	print("FILM done")
`);
let built;
for (let i = 0; i < 4 && !existsSync(join(work, 'build/index.pck')); i++) { // Docker kills it when too much else is running
	if (i) await sleep(5000);
	built = spawnSync('./build.sh', {cwd: work, encoding: 'utf8'});
}
const wrong = (built.stdout + built.stderr).match(/SCRIPT ERROR.*\n.*/g);
const children = [], shots = [];
for (const s of ['SIGTERM', 'SIGINT', 'SIGHUP']) process.on(s, () => { children.forEach(c => c.kill()); process.exit(1); }); // or the browser goes on without us
async function run() {
	if (wrong) throw Error(wrong.join('\n'));
	if (!existsSync(join(work, 'build/index.pck'))) throw Error('no build: ' + (built.stdout + built.stderr).slice(-400));
	children.push(spawn('npx', ['-y', 'wrangler@4.177.0', 'dev', '-c', join(work, 'web/wrangler.jsonc'), '--port', PORT, '--inspector-port', '0'], {stdio: 'ignore'}));
	const url = `http://localhost:${PORT}/gravescraper/?seed=1`, profile = join(work, 'profile');
	while (!await fetch(url).then(r => r.ok, () => false)) await sleep(200);
	children.push(spawn(CHROME, ['--headless=new', '--mute-audio', '--autoplay-policy=no-user-gesture-required', '--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--disable-gpu-vsync', '--disable-frame-rate-limit',
		'--remote-debugging-port=0', `--user-data-dir=${profile}`, '--no-first-run', `--window-size=${wide},${high}`, `--force-device-scale-factor=${sharp}`, 'about:blank'], {stdio: 'ignore'}));
	const file = join(profile, 'DevToolsActivePort');
	while (!existsSync(file)) await sleep(100);
	await sleep(300);
	const port = readFileSync(file, 'utf8').split('\n')[0];
	let tab;
	while (!(tab = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === 'page'))) await sleep(100);
	const ws = new WebSocket(tab.webSocketDebuggerUrl);
	await new Promise(r => ws.onopen = r);
	let id = 1;
	const waiting = {};
	await new Promise((done, fail) => {
		setTimeout(() => fail(Error('took over 11 minutes')), 660000);
		ws.onmessage = m => {
			const d = JSON.parse(m.data);
			waiting[d.id]?.(d.result);
			if (d.method === 'Runtime.exceptionThrown') fail(Error('the game crashed. Run the scene in the debug engine to see why (AGENTS.md). ' + (d.params.exceptionDetails.exception?.description ?? d.params.exceptionDetails.text) + ' ' + (d.params.exceptionDetails.exception?.preview?.properties ?? []).filter(p => ['message', 'filename', 'lineno'].includes(p.name)).map(p => p.value).join(' ')));
			if (d.method !== 'Runtime.consoleAPICalled') return;
			const text = d.params.args.map(a => a.value).join(' ').trim();
			if (text === 'FILM done') setTimeout(done, 500);
			else if (text.startsWith('MOUSE ')) {
				const [x, y, down] = text.slice(6).split(' ').map(Number);
				for (const type of down ? ['mouseMoved', 'mousePressed', 'mouseReleased'] : ['mouseMoved'])
					ws.send(JSON.stringify({id: ++id, method: 'Input.dispatchMouseEvent', params: {type, x: x * wide, y: y * high, button: type === 'mouseMoved' ? 'none' : 'left', buttons: type === 'mousePressed' ? 1 : 0, clickCount: 1}}));
			} else if (/^FILM|ERROR/.test(text)) console.log(text.replace(/^FILM /, ''));
			else if (text.startsWith('SHOT ')) {
				waiting[++id] = r => shots.push([text.slice(5), r.data]);
				ws.send(JSON.stringify({id, method: 'Page.captureScreenshot'}));
			}
		};
		for (const [method, params] of [['Runtime.enable'], ['Page.enable'],
			['Page.addScriptToEvaluateOnNewDocument', {source: readFileSync(join(import.meta.dirname, 'pretend_mouse.js'), 'utf8') + (process.env.WATCH ? readFileSync(join(import.meta.dirname, 'gl_watch.js'), 'utf8') : '')}], ['Page.navigate', {url}]])
			ws.send(JSON.stringify({id: ++id, method, params}));
	});
}
let failed = false;
try {
	await run();
} catch (e) {
	failed = true;
	console.log('FAILED:', e.message);
}
children.forEach(c => c.kill());
if (shots.length) {
	const across = shots.length > 4 ? 3 : Math.min(2, shots.length), column = Math.floor(1900 / across);
	writeFileSync(join(work, 'page.html'), `<body style="margin:0;background:#000;color:#fff;font:14px sans-serif;display:grid;grid-template-columns:repeat(${across},${column}px)">` +
		shots.map(([n, d]) => `<div>${n}<br><img style="width:${column}px" src="data:image/png;base64,${d}"></div>`).join(''));
	mkdirSync(join(root, 'reference'), {recursive: true});
	writeFileSync(join(root, 'reference/.gdignore'), '');
	if (process.env.KEEP) shots.forEach(([, d], i) => writeFileSync(join(root, `reference/film${i + 1}.png`), Buffer.from(d, 'base64')));
	spawnSync(CHROME, ['--headless=new', `--user-data-dir=${join(work, 'page')}`, `--window-size=1900,${Math.ceil(shots.length / across) * Math.ceil(column * 0.5 + 22) + 90}`, `--screenshot=${join(root, 'reference/film.png')}`, 'file://' + join(work, 'page.html')]);
	console.log(`${shots.length} shots in reference/film.png`);
}
await sleep(500);
rmSync(work, {recursive: true, force: true, maxRetries: 5, retryDelay: 200});
process.exit(failed ? 1 : 0);
