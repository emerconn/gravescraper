// Stages a moment of the game and photographs the moment, on the real graphics chip. The project isn't touched.
//   node test/film.mjs scene.gd        writes reference/film.png, all shots on one page. KEEP=1 also keeps each shot as a separate file, full size
// scene.gd is the inside of a function that runs in a copy of arena.gd, unpaused, with no zombies coming. In scene.gd:
//   await shot("name")                 takes a picture with everything frozen
//   await measure("what", 4.0)         prints the frame rate and more over 4 seconds. "late": how many frames took over 8.3 ms, too
//                                      long for a 120 Hz screen. "step": how long the frames with a physics step take, half of all frames at 120.
//                                      "busy": over 100% other programs were waiting for a core as well, and the numbers say more about the other programs
//   await mouse(0.5, 0.8)              moves the mouse to the middle and most of the way down, for menus. mouse(0.5, 0.8, true) clicks there
//   var e = put("walker", 0.0, 4.0)    a zombie standing 0 m to the right and 4 m ahead of the player
// SIZE=1728x1080x2 node test/film.mjs scene.gd is a MacBook's screen. Always measure like that.
// The sound runs, though nobody hears the sound: without sound output no sound would ever be over, sounds would pile up, and the game would look slower and slower.
// WATCH=1 also says what the graphics chip was kept busy with, and which shaders weren't ready (gl_watch.js).
// OUT=folder also keeps each picture as a separate file in there, full size and called what the picture's name begins with ("3 a fight" is 3.png), and all
// that was printed in numbers.txt.
// BUILD=folder only builds, the scene and all, in that folder, and WORK=folder films what was built there. So two versions can be built first
// and then measured in turns, minutes apart. AT=61f86e4 takes the game from commit 61f86e4, and everything here from now.
// SOFT=1 is for a quick look while another agent measures: only the `still` pictures, which hardly use the graphics chip, so there's no need
// to wait for the chip. SOFT=1 once drew the pictures on the processor, with no processor time left for the user, who was playing (SOFT=cpu still draws on the processor).
// A scene that asks for `still`, or has a `moment`, runs twice: for pictures that come out the same every time, and for numbers
// that are true (moments.gd). There:
//   still                              true the first time. Then every frame is a sixtieth of a second, however long the frame takes, nothing is done on
//                                      other threads, only the pictures are drawn, and measure does nothing. The second time shot does nothing
//   if moment(7):                      a separate part of the scene. While `still` each moment has a separate browser, three at once, so a moment never
//                                      depends on what came before the moment. ONLY=2,7 takes only moments 2 and 7. The second time only moments that say
//                                      moment(7, true) are there, all in one browser
//   await again(7)                     from here on the dice, the clock and the count of steps are the same in every run
// RUNS=0 leaves the second time out, so there are only pictures, and RUNS=3 measures three times and gives the middle, the least and the most.
// PICTURES=0 only measures.
import {spawn, spawnSync} from 'node:child_process';
import {cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs';
import {cpus, loadavg, tmpdir} from 'node:os';
import {join, resolve} from 'node:path';
import {answers, freePort} from './port.mjs';

const CHROME = process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const root = join(import.meta.dirname, '..'), mine = mkdtempSync(join(tmpdir(), 'film-')), work = resolve(process.env.BUILD ?? process.env.WORK ?? mine), PORT = await freePort();
const [wide, high, sharp] = (process.env.SIZE ?? '1280x720x1').split('x');
const began = Date.now(), sleep = ms => new Promise(r => setTimeout(r, ms));
if (process.env.BUILD) rmSync(work, {recursive: true, force: true});
const parts = ['game', 'web', 'project.godot', 'export_presets.cfg', 'Dockerfile', 'build.sh'];
if (process.env.WORK); // the build is all there
else if (process.env.AT) {
	mkdirSync(work, {recursive: true});
	const tar = spawnSync('git', ['archive', process.env.AT, ...parts], {cwd: root, maxBuffer: 1e9});
	if (tar.status || spawnSync('tar', ['-x', '-C', work], {input: tar.stdout}).status) throw Error('no such version: ' + tar.stderr);
} else for (const f of parts) cpSync(join(root, f), join(work, f), {recursive: true});
rmSync(join(root, 'reference/film.png'), {force: true}); // or a failed run shows the last one
const change = (file, how) => process.env.WORK || writeFileSync(join(work, file), how(readFileSync(join(work, file), 'utf8')));
change('game/gore.gd', s => s.replace('\trng.randomize()', '\tif at_once:\n\t\trng.seed = randi()\n\telse:\n\t\trng.randomize()'));
const scene = readFileSync(resolve(process.argv[2]), 'utf8').trimEnd().split('\n').map(l => '\t' + l).join('\n');
const twice = /^[^#\n]*\b(still\b|moment\()/m.test(scene), only = (process.env.ONLY ?? '').split(',').filter(Boolean);
const moments = [...scene.matchAll(/^\s*if moment\((\d+)/gm)].map(m => m[1]).filter(n => !only.length || only.includes(n));
const RUNS = process.env.SOFT ? 0 : +(process.env.RUNS ?? 1), said = [];
const say = text => { said.push(text); console.log(text); };
change('game/arena.gd', s => s
	.replace('var need_mouse := true', 'var need_mouse := false')
	.replace('var tower_seed := 0', 'var rolled := roll()\nvar tower_seed := 0')
	.replace('\tSfx.start()\n', '\tif still: # the threads that make the sounds would throw the same dice\n\t\tSfx.setup_buses()\n\telse:\n\t\tSfx.start()\n')
	.replace('\tfor line in from_address("cmd")', '\tfilm()\n\tfor line in from_address("cmd")') + `
var still := from_address("still") != ""
var pictures := 0
var clock := 0.0 # what a shader reads as TIME
var dice := 0
var steps_since := 0

static func roll() -> bool: # before the first stone is painted
	seed(3)
	return true

# Whether this part of the scene is wanted on this page.
func moment(n: int, measured := false) -> bool:
	var only := from_address("only")
	return (only == "" or str(n) in only.split(",")) and (still or measured or not ${twice})

func shot(what: String) -> void:
	if ${twice} and not still:
		return
	var step := Engine.get_physics_frames() % 120
	get_tree().paused = true
	set_process(false)
	Engine.time_scale = 1e-6 # or the rain goes on, and whatever else a shader moves
	RenderingServer.render_loop_enabled = true
	for i in 4 if still else 2: # what hasn't been drawn all the while catches up: the display is a separate picture
		await get_tree().process_frame
	print("SHOT " + what)
	pictures += 1
	while int(JavaScriptBridge.eval("window.filmed || 0", true)) < pictures:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = not still
	while still and Engine.get_physics_frames() % 120 != step: # taking a picture takes longer one time than another
		await get_tree().process_frame
	Engine.time_scale = 1.0
	set_process(true)
	get_tree().paused = false

# Whatever a scene has done before, from here on the scene goes the same way: shaders go by the seconds that have been drawn, so the shaders are put
# forward to a separate minute for each n (the minutes have to go up), in one frame and with everything else standing still.
func again(n: int) -> void:
	if still:
		get_tree().paused = true
		set_process(false)
		while Engine.get_physics_frames() % 120:
			await get_tree().physics_frame
		await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		Engine.time_scale = (n * 60.0 - clock) * 60 - 1
		await get_tree().process_frame
		Engine.time_scale = 1.0
		await get_tree().process_frame
		RenderingServer.render_loop_enabled = false
		clock = n * 60.0
		JavaScriptBridge.eval("forward(%f)" % (clock * 1000 - Time.get_ticks_usec() / 1000.0), true)
		dice = n
		steps_since = 0
		if not get_tree().physics_frame.is_connected(throw):
			get_tree().physics_frame.connect(throw)
			get_tree().process_frame.connect(throw.bind(1))
		set_process(true)
		get_tree().paused = false
	seed(n)

# Every step has separate dice, so a version that throws the dice once more than another version is back in line a step later, and a time.
func throw(drawn := 0) -> void:
	if get_tree().paused:
		return
	if not drawn:
		steps_since += 1
		JavaScriptBridge.eval("forward(1000 / 60)", true)
	seed(hash(Vector3i(dice, steps_since, drawn)))

func mouse(x: float, y: float, down := false) -> void:
	print("MOUSE %f %f %d" % [x, y, int(down)])
	await get_tree().create_timer(0.3).timeout

func measure(what: String, secs: float) -> void:
	if still:
		return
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
	print("FILM %s: %d FPS, %.1f%% late, step %.1f ms, 99%% under %.1f ms, slowest frame %.1f ms, %d draw calls, %d nodes, scripts and physics %.1f ms" % [what, all.size() / t, 100.0 * all.filter(func(d: float) -> bool: return d > 0.0083).size() / all.size(), middle * 1000,
		all[int(all.size() * 0.99)] * 1000, all[-1] * 1000, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), physics / maxi(steps.size(), 1) * 1000])

func put(kind: String, right: float, ahead: float) -> Enemy:
	var e: Enemy
	if kind in Enemy.BOSSES:
		spawn_enemy(kind)
		e = get_tree().get_nodes_in_group("enemies")[-1]
	else: # spawn_enemy would send one zombie in four over the edge or in by a window, and not to the wanted place
		e = make_enemy(kind)
		game.add_child(e)
		alive += 1
	e.position = player.position + player.basis * Vector3(right, 0, -ahead)
	e.rising = 0.0
	e.ground = player.position.y
	e.speed = 0.0
	e.attack = 999.0
	return e

func film() -> void:
	seed(3)
	Gore.at_once = still
	RenderingServer.render_loop_enabled = not still # only the pictures are drawn, so what a shader reads as TIME stays 0 until \`again\`
	player.god = true
	while not loaded:
		await get_tree().process_frame
	JavaScriptBridge.eval("document.getElementById('status')?.style.setProperty('display', 'none')", true) # the status only fades away
	await get_tree().create_timer(1.5).timeout
	timer = 1e9
	alive = 1000
	player.position = cell_center(9, 14)
	player.rotation.y = 0
${scene}
	print("FILM done")
`);
// What the game takes for the time while `still` is on: a sixtieth of a second a frame. The time creeps on a little, or code that waits for the time would never be done.
const STEADY = `if (location.search.includes('still')) {
	let now = performance.now(), last = 0, told = false;
	performance.now = () => now += 1e-5;
	window.forward = by => { // from the first time on the game says how late the time is, once a step (\`again\`)
		now += by;
		told = true;
	};
	const ask = window.requestAnimationFrame;
	window.requestAnimationFrame = f => ask.call(window, at => {
		if (at !== last && !told) now += 1000 / 60;
		last = at;
		f(now);
	});
}`;
let built;
for (let i = 0; i < 4 && !existsSync(join(work, 'build/index.pck')); i++) { // Docker kills the build when too much else is running
	if (i) await sleep(5000);
	built = spawnSync('./build.sh', {cwd: work, encoding: 'utf8'});
}
if (built && existsSync(join(work, 'build/index.html'))) change('build/index.html', s => s.replace('"args":[]', '"args":location.search.includes("still")?["--fixed-fps","60"]:[]'));
const wrong = built && (built.stdout + built.stderr).match(/SCRIPT ERROR.*\n.*/g);
const children = [], shots = [];
for (const s of ['SIGTERM', 'SIGINT', 'SIGHUP']) process.on(s, () => { children.forEach(c => c.kill()); process.exit(1); }); // or the browser goes on without us
async function run() {
	if (wrong) throw Error(wrong.join('\n'));
	if (!existsSync(join(work, 'build/index.pck'))) throw Error('no build: ' + (built.stdout + built.stderr).slice(-400));
	if (process.env.BUILD) return;
	children.push(spawn('npx', ['-y', 'wrangler@4.177.0', 'dev', '-c', join(work, 'web/wrangler.jsonc'), '--port', PORT, '--inspector-port', '0'], {stdio: 'ignore'}));
	const url = `http://localhost:${PORT}/gravescraper/?seed=1&quality=${process.env.QUALITY ?? 3}`; // or the quality would step down when the chip is busy with something else (quality.gd)
	await answers(url);
	if (!twice) return play(url);
	if (process.env.PICTURES !== '0') {
		const left = moments.length ? [...moments] : [only];
		await Promise.all([1, 2, 3].map(async () => {
			while (left.length) await play(`${url}&still=1&only=${left.shift()}`);
		}));
		shots.sort(([a], [b]) => a.localeCompare(b, 'en', {numeric: true}));
	}
	const all = [];
	for (let i = 0; i < RUNS; i++) all.push(await play(`${url}&only=${only}`));
	for (const line of all[0] ?? []) { // the middle of each number, and the least and the most
		const what = line.split(/: \d/)[0], same = all.flatMap(run => run.filter(l => l.split(/: \d/)[0] === what));
		const numbers = same.map(l => l.slice(what.length).match(/\d+(\.\d+)?/g).map(Number));
		let i = 0;
		if (same.length > 1) say('MIDDLE ' + what + line.slice(what.length).replace(/\d+(\.\d+)?/g, n => {
			const values = numbers.map(k => k[i]).sort((a, b) => a - b);
			i++;
			return n === '99' ? n : `${its[its.length >> 1]} (${its[0]}-${its.at(-1)})`;
		}));
	}
}
// One page, in a separate browser (of several pages in one browser, only one page goes on at a time), from the start to the end of the scene. Gives back
// what was measured.
let pages = 0;
async function play(url) {
	const profile = join(mine, 'profile' + pages++), file = join(profile, 'DevToolsActivePort');
	const chrome = spawn(CHROME, ['--headless=new', '--mute-audio', '--autoplay-policy=no-user-gesture-required', ...(process.env.SOFT === 'cpu' ? ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] : ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist']), '--disable-gpu-vsync', '--disable-frame-rate-limit',
		'--remote-debugging-port=0', `--user-data-dir=${profile}`, '--no-first-run', `--window-size=${wide},${high}`, `--force-device-scale-factor=${sharp}`, 'about:blank'], {stdio: 'ignore'});
	children.push(chrome);
	while (!existsSync(file)) await sleep(100);
	await sleep(300);
	const port = readFileSync(file, 'utf8').split('\n')[0];
	let tab;
	while (!(tab = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === 'page'))) await sleep(100);
	const ws = new WebSocket(tab.webSocketDebuggerUrl), measured = [];
	await new Promise(r => ws.onopen = r);
	let id = 1;
	const waiting = {};
	const send = (method, params = {}) => ws.send(JSON.stringify({id: ++id, method, params}));
	await new Promise((done, fail) => {
		setTimeout(() => fail(Error('took over 11 minutes')), 660000).unref();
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
					send('Input.dispatchMouseEvent', {type, x: x * wide, y: y * high, button: type === 'mouseMoved' ? 'none' : 'left', buttons: type === 'mousePressed' ? 1 : 0, clickCount: 1});
			} else if (/^FILM|ERROR/.test(text)) {
				const line = text.replace(/^FILM /, '') + (/ FPS,/.test(text) ? `, computer ${Math.round(100 * loadavg()[0] / cpus().length)}% busy` : '');
				if (/^FILM/.test(text)) measured.push(line);
				say(line);
			} else if (text.startsWith('SHOT ')) {
				waiting[id + 1] = r => {
					if (!r) return; // the browser is about to close
					shots.push([text.slice(5), r.data]);
					send('Runtime.evaluate', {expression: 'window.filmed = (window.filmed ?? 0) + 1'});
				};
				send('Page.captureScreenshot');
			}
		};
		send('Runtime.enable');
		send('Page.enable');
		send('Page.addScriptToEvaluateOnNewDocument', {source: readFileSync(join(import.meta.dirname, 'pretend_mouse.js'), 'utf8') + (process.env.WATCH ? readFileSync(join(import.meta.dirname, 'gl_watch.js'), 'utf8') : '') + STEADY});
		send('Page.navigate', {url});
	});
	ws.close();
	chrome.kill();
	return measured;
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
	writeFileSync(join(mine, 'page.html'), `<body style="margin:0;background:#000;color:#fff;font:14px sans-serif;display:grid;grid-template-columns:repeat(${across},${column}px)">` +
		shots.map(([n, d]) => `<div>${n}<br><img style="width:${column}px" src="data:image/png;base64,${d}"></div>`).join(''));
	mkdirSync(join(root, 'reference'), {recursive: true});
	writeFileSync(join(root, 'reference/.gdignore'), '');
	if (process.env.KEEP) shots.forEach(([, d], i) => writeFileSync(join(root, `reference/film${i + 1}.png`), Buffer.from(d, 'base64')));
	spawnSync(CHROME, ['--headless=new', `--user-data-dir=${join(mine, 'page')}`, `--window-size=1900,${Math.ceil(shots.length / across) * Math.ceil(column * 0.5 + 22) + 90}`, `--screenshot=${join(root, 'reference/film.png')}`, 'file://' + join(mine, 'page.html')]);
	console.log(`${shots.length} shots in reference/film.png`);
}
if (process.env.OUT && !process.env.BUILD) {
	mkdirSync(process.env.OUT, {recursive: true});
	for (const [what, d] of shots) writeFileSync(join(process.env.OUT, what.split(' ')[0] + '.png'), Buffer.from(d, 'base64'));
	const names = join(process.env.OUT, 'names.json'), was = existsSync(names) ? JSON.parse(readFileSync(names, 'utf8')) : {}; // others may be from before
	writeFileSync(names, JSON.stringify({...was, ...Object.fromEntries(shots.map(([what]) => [what.split(' ')[0], what]))}));
	if (said.length) writeFileSync(join(process.env.OUT, 'numbers.txt'), said.join('\n') + '\n');
}
if (!process.env.BUILD) console.log(`took ${Math.round((Date.now() - began) / 1000)} s`);
await sleep(500);
rmSync(mine, {recursive: true, force: true, maxRetries: 5, retryDelay: 200});
process.exit(failed ? 1 : 0);
