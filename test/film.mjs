// Stages a moment of the game and photographs the moment, in the real Mac app on the real graphics chip, or without a window. The project isn't touched.
//   node test/film.mjs scene.gd        writes reference/film.png, all shots on one page. OUT=folder also keeps each picture as a separate file in there,
//                                      full size and called what the picture's name begins with ("3 a fight" is 3.png), and all that was printed in numbers.txt
// scene.gd is the inside of a function that runs in a copy of arena.gd, unpaused, with no zombies coming. In scene.gd:
//   await shot("name")                 takes a picture with everything frozen
//   await row("name", 8, looks)       takes 8 frames in a row while everything but the player's eyes stands still. looks.call(i) says how far the eyes have turned in frame i,
//                                      sideways and up (a Vector2 in radians). Prints how much the picture flickers, once the turning is taken out
//   await measure("what", 4.0)         prints the frame rate and more over 4 seconds. "late": how many frames took over 8.3 ms, too
//                                      long for a 120 Hz screen. "step": how long the frames with a physics step take, half of all frames at 120.
//                                      "scripts and physics": the longest step of each second, not a usual step.
//                                      "draw": how long the main thread needs to draw one frame. "chip": how long
//                                      the graphics chip draws one frame. "busy": over 100% other programs were waiting for a core as well,
//                                      and the numbers say more about the other programs
//   await mouse(0.5, 0.8)              moves the mouse to the middle and most of the way down, for menus. mouse(0.5, 0.8, true) clicks there
//   var e = put("walker", 0.0, 4.0)    a zombie standing 0 m to the right and 4 m ahead of the player
// SIZE=1728x1080x2 node test/film.mjs scene.gd is a MacBook's screen. Always measure like that.
// The app opens a window. When there is a file called no-windows in the shared .git folder, the user is at the computer, and no window may open. Then the
// processor draws the pictures in Docker: the same pictures, about a minute for each moment and two moments at once, but no frame rates. NO_WINDOW=1 does the same without the file.
// WINDOW=1 opens the window all the same: only for pictures for the stores, which the user always wants taken like that (2026-12-27), or when the user has said so.
// The sound runs, though nobody hears the sound: without a sound output no sound would ever be over, sounds would pile up, and the game would look slower and slower.
// BUILD=folder only builds, the scene and all, in that folder (somewhere in ~/neldevsrc, no app starts elsewhere), and WORK=folder films what was built there.
// So two versions can be built first and then measured in turns, minutes apart. AT=61f86e4 takes the game from commit 61f86e4, and everything here from now.
// A scene that asks for `still`, or has a `moment`, runs twice: for pictures that come out the same every time, and for numbers
// that are true (moments.gd). There:
//   still                              true the first time. Then every frame is a sixtieth of a second, however long the frame takes, nothing is done on
//                                      other threads, only the pictures are drawn, and measure does nothing. The second time shot does nothing
//   if moment(7):                      a separate part of the scene. While `still` each moment has a separate app, three at once, so a moment never
//                                      depends on what came before the moment. ONLY=2,7 takes only moments 2 and 7. The second time only moments that say
//                                      moment(7, true) are there, all in one app
//   await again(7)                     from here on the dice, the clock and the count of steps are the same in every run
// RUNS=0 leaves the second time out, so there are only pictures, and RUNS=3 measures three times and gives the middle, the least and the most.
// VSYNC=1 lets the app keep the screen's rhythm, as a player plays: then only a frame over 16.7 ms counts as late, because a frame with a physics step takes 10 ms, the next one 6, and the screen still gets all 120. Without the rhythm long and short frames take turns, and many
// more look late than a player would ever notice.
// PASSES=1 also says what the chip did in each measurement, pass by pass (the engine's --gpu-profile): shadows, solid things, reflections, fog, glow ...
// REAL=1 changes nothing about the game: the scene begins in the menu, as for a player, and enemies come. mouse(0.5, 0.45, true) on CLIMB OUT starts the game.
// SEED=861501 is another tower than tower 1.
// TRY=19,24 node test/film.mjs test/tries.gd takes a picture of the things to try with the numbers 19 and 24 (game/trials.gd), as the player meets each thing.
// PICTURES=0 only measures. Only one agent measures at a time, in all worktrees together, and nobody takes pictures meanwhile (`turn`).
import {spawn, spawnSync} from 'node:child_process';
import {cpSync, existsSync, mkdirSync, readFileSync, readdirSync, renameSync, rmSync, statSync, writeFileSync} from 'node:fs';
import {cpus, loadavg} from 'node:os';
import {join, resolve} from 'node:path';
import {sheet} from './sheet.mjs';

const root = join(import.meta.dirname, '..'), builds = join(root, 'build'), mine = join(builds, 'film-' + process.pid), work = resolve(process.env.BUILD ?? process.env.WORK ?? mine);
const [wide, high, sharp = 1] = (process.env.SIZE ?? '1280x720x1').split('x').map(Number);
const began = Date.now(), sleep = ms => new Promise(r => setTimeout(r, ms));
const lives = pid => { try { return process.kill(+pid, 0); } catch { return false; } };
const shared = resolve(root, spawnSync('git', ['rev-parse', '--git-common-dir'], {cwd: root, encoding: 'utf8'}).stdout.trim()); // the same for all worktrees
const hidden = !process.env.BUILD && !process.env.WINDOW && (!!process.env.NO_WINDOW || existsSync(join(shared, 'no-windows')));
if (hidden && process.env.PICTURES === '0') throw Error('the user is at the computer: no windows, and so no frame rates');
mkdirSync(mine, {recursive: true});
for (const old of readdirSync(builds)) if (old.startsWith('film-') && !lives(old.slice(5))) rmSync(join(builds, old), {recursive: true, force: true}); // of runs that were cut off
writeFileSync(join(builds, '.gdignore'), '');
if (process.env.BUILD) rmSync(work, {recursive: true, force: true});
if (!process.env.WORK) {
	mkdirSync(work, {recursive: true});
	if (process.env.AT) {
		const tar = spawnSync('git', ['archive', process.env.AT, 'game', 'project.godot'], {cwd: root, maxBuffer: 1e9});
		if (tar.status || spawnSync('tar', ['-x', '-C', work], {input: tar.stdout}).status) throw Error('no such version: ' + tar.stderr);
	}
	for (const f of ['export_presets.cfg', 'Dockerfile', 'scripts/build.sh', ...process.env.AT ? [] : ['game', 'project.godot']]) cpSync(join(root, f), join(work, f), {recursive: true});
	for (const f of ['game/icon.png', 'game/tower.html']) if (!existsSync(join(work, f))) cpSync(join(root, f), join(work, f)); // which older versions don't have
}
rmSync(join(root, 'reference/film.png'), {force: true}); // or a failed run shows the last one
const change = (file, how) => process.env.WORK || writeFileSync(join(work, file), how(readFileSync(join(work, file), 'utf8')));
if (!process.env.ADAPTS && existsSync(join(work, 'game/lines.gd'))) change('game/lines.gd', s => s.replace('fixed := false', 'fixed := true')); // or two versions would not draw the same number of dots
if (process.env.ADAPTS && existsSync(join(work, 'game/lines.gd'))) change('game/lines.gd', s => s.replace('arena.get_window().has_focus() and ', '')); // the app here never has the focus
const scene = readFileSync(resolve(process.argv[2]), 'utf8').trimEnd().split('\n').map(l => '\t' + l).join('\n');
const twice = /^[^#\n]*\b(still\b|moment\()/m.test(scene), only = (process.env.ONLY ?? '').split(',').filter(Boolean);
const moments = [...scene.matchAll(/^\s*if moment\((\d+)/gm)].map(m => m[1]).filter(n => !only.length || only.includes(n));
const RUNS = hidden ? 0 : +(process.env.RUNS ?? 1), said = [];
const say = text => { said.push(text); console.log(text); };
change('project.godot', s => s.replace('[application]\n', '[application]\n\nrun/flush_stdout_on_print=true').replace('window/size/mode=3', 'window/size/borderless=true'));
// What the game takes for the time while `still` is on: a sixtieth of a second a frame. The time creeps on a little, or code that waits for the time would never be done.
if (!process.env.WORK) {
	for (const f of readdirSync(join(work, 'game')).filter(f => f.endsWith('.gd'))) change('game/' + f, s => s.replace(/\bTime\.get_ticks_/g, 'Steady.get_ticks_').replace(/Input\.mouse_mode = .*/, 'pass').replaceAll('DisplayServer.clipboard_', 'Steady.clipboard_')); // the real mouse and the real clipboard are the user's
	writeFileSync(join(work, 'game/steady.gd'), `class_name Steady
static var now := -1 # in millionths of a second, or the real time

static func get_ticks_usec() -> int:
	if now < 0:
		return Time.get_ticks_usec()
	now += 1
	return now

static func get_ticks_msec() -> int:
	return get_ticks_usec() / 1000

static var copied := ""

static func clipboard_set(what: String) -> void:
	copied = what

static func clipboard_get() -> String:
	return copied
`);
}
if (process.env.REAL) change('game/settings.gd', s => s.replace('if not arena.need_mouse:', 'if true:')); // the window stays as the window is
change('game/gore.gd', s => s.replace('\trng.randomize()', '\tif at_once:\n\t\trng.seed = randi()\n\telse:\n\t\trng.randomize()'));
change('game/arena.gd', s => s
	.replace('var need_mouse := true', process.env.REAL ? '$&' : 'var need_mouse := false')
	.replace('var tower_seed := 0', 'var rolled := roll()\nvar tower_seed := 0')
	.replace('\tSfx.start()\n', '\tif still: # the threads that make the sounds would throw the same dice\n\t\tSfx.setup_buses()\n\telse:\n\t\tSfx.start()\n')
	.replace(/\tfor line in \w+\("cmd"\)/, '\tfilm()\n$&') + `
var still := told("still") != ""
var clock := 0.0 # what a shader reads as TIME
var dice := 0
var steps_since := 0

static func told(key: String) -> String:
	for said in OS.get_cmdline_user_args():
		if said.begins_with("--%s=" % key):
			return said.get_slice("=", 1)
	return ""

static func roll() -> bool: # before the first stone is painted
	seed(3)
	if "--still=1" in OS.get_cmdline_user_args():
		Steady.now = 0
	return true

# Whether this part of the scene is wanted in this app.
func moment(n: int, measured := false) -> bool:
	var only := told("only")
	return (only == "" or str(n) in only.split(",")) and (still or measured or not ${twice})

# Drawn by hand, not by the engine: a window that nobody can see is never drawn.
func shot(what: String) -> void:
	if ${twice} and not still:
		return
	freezes(true)
	draws_up()
	get_tree().paused = true
	set_process(false)
	Engine.time_scale = 1e-6
	for i in 4: # what hasn't been drawn all the while catches up: the display is a separate picture
		await get_tree().process_frame
		RenderingServer.force_draw(false, 1e-8)
	for i in ${hidden ? 20 : 60}: # the engine smooths fog over many frames
		RenderingServer.force_draw(false, 1e-8)
	var picture := get_viewport().get_texture().get_image()
	if picture.get_format() > Image.FORMAT_RGBA8:
		picture.linear_to_srgb()
		picture.convert(Image.FORMAT_RGB8)
	var file := told("out") + "/" + what.get_slice(" ", 0).validate_filename() + ".png"
	picture.save_png(file)
	print("SHOT %s|%d|%d|%s" % [file, picture.get_width(), picture.get_height(), what])
	Engine.time_scale = 1.0
	set_process(true)
	get_tree().paused = false
	freezes(false)

# As soon as the game stands still, an arrow is drawn where the arrow really is, a step further on (notes/glide.md). The ribbon behind the arrow comes along.
func draws_up() -> void:
	for t: Variant in find_children("*", "Trail3D", true, false):
		if t.emitting and not t.holder and is_instance_valid(t.of) and t.of.is_inside_tree():
			t.global_position = t.of.global_transform * t.at
	RenderingServer.frame_pre_draw.emit()

# The rain goes on in a pause, and the graphics chip starts all drops anew in a frame of no length. So the rain stands still for a picture, after the rain has fallen for a while.
func freezes(on: bool) -> void:
	var rain: Variant = city.get("rain") # older versions have none
	if not rain:
		return
	if on and still and rain.visible: # nothing has been drawn yet, so no drop has moved
		for i in 90:
			RenderingServer.force_draw(false, 1.0 / 60)
		clock += 1.5
	rain.speed_scale = float(not on)

# Frames in a row, and how much the picture flickers: how far each spot is from the middle of the same spot in the frame before and the frame after, in 255 steps of grey.
# The eyes only turn, so every spot of a frame can be found in the frames beside.
func row(what: String, frames: int, looks: Callable) -> float:
	if ${twice} and not still:
		return 0.0
	freezes(true)
	draws_up()
	get_tree().paused = true
	set_process(false)
	Engine.time_scale = 1e-6
	var eye: Camera3D = get_viewport().get_camera_3d()
	var was := eye.global_basis
	var hidden_: Array = [player.gun, hud].filter(func(n: Node) -> bool: return n.visible)
	for n: Node in hidden_:
		n.hide()
	var taken: Array[PackedByteArray] = []
	var turned: Array[Basis] = []
	var pictures: Array[Image] = []
	var size := Vector2i.ZERO
	for i in frames + 30: # 30 for the fog to settle
		var turn: Vector2 = looks.call(maxi(i - 30, 0))
		eye.global_basis = Basis(Vector3.UP, turn.x) * was * Basis(Vector3.RIGHT, turn.y)
		eye.force_update_transform()
		await get_tree().process_frame
		RenderingServer.force_draw(false, 1e-8)
		if i < 30:
			continue
		var picture := get_viewport().get_texture().get_image()
		if picture.get_format() > Image.FORMAT_RGBA8:
			picture.linear_to_srgb()
		picture.convert(Image.FORMAT_RGB8)
		pictures.append(picture)
		var small: Image = picture.duplicate()
		small.shrink_x2()
		small.convert(Image.FORMAT_L8)
		size = small.get_size()
		taken.append(small.get_data())
		turned.append(eye.global_basis)
	var high := tan(deg_to_rad(eye.fov) / 2)
	var half := Vector2(high * size.x / size.y, high)
	var all := 0.0
	var many := 0
	var seen_ := 0
	var worst := 0.0
	var where := Image.create_empty(size.x / 3 + 1, size.y / 3 + 1, false, Image.FORMAT_L8) # the brighter, the more the spot jumps
	for i in range(1, frames - 1):
		var here := 0.0
		for y in range(size.y / 8, size.y * 7 / 8, 3):
			for x in range(size.x / 8, size.x * 7 / 8, 3):
				var way := turned[i] * Vector3((2.0 * (x + 0.5) / size.x - 1) * half.x, (1 - 2.0 * (y + 0.5) / size.y) * half.y, -1)
				var off := float(taken[i][y * size.x + x])
				for j: int in [i - 1, i + 1]:
					var to := way * turned[j]
					var px := (to.x / -to.z / half.x + 1) / 2 * size.x - 0.5
					var py := (1 - to.y / -to.z / half.y) / 2 * size.y - 0.5
					var ix := int(px)
					var iy := int(py)
					var k := iy * size.x + ix
					off -= 0.5 * lerpf(lerpf(taken[j][k], taken[j][k + 1], px - ix), lerpf(taken[j][k + size.x], taken[j][k + size.x + 1], px - ix), py - iy)
				here += absf(off)
				many += 1
				seen_ += int(absf(off) > 12)
				if absf(off) * 8 > where.get_pixel(x / 3, y / 3).r8:
					where.set_pixel(x / 3, y / 3, Color.from_rgba8(mini(int(absf(off) * 8), 255), 0, 0))
		all += here
		worst = maxf(worst, here)
	for k in range(maxi(frames / 2 - 2, 0), mini(frames / 2 + 2, frames)): # the middle
		var file := told("out") + "/" + what.get_slice(" ", 0).validate_filename() + "-%d.png" % k
		pictures[k].save_png(file)
		print("SHOT %s|%d|%d|%s frame %d" % [file, pictures[k].get_width(), pictures[k].get_height(), what.get_slice(" ", 0) + "-%d " % k + what.get_slice(" ", 1), k])
	var map := told("out") + "/" + what.get_slice(" ", 0).validate_filename() + "-where.png"
	where.resize(pictures[0].get_width(), pictures[0].get_height(), Image.INTERPOLATE_NEAREST)
	where.convert(Image.FORMAT_RGB8)
	where.save_png(map)
	print("SHOT %s|%d|%d|%s-where %s, where" % [map, where.get_width(), where.get_height(), what.get_slice(" ", 0), what.get_slice(" ", 1)])
	print("FILM %s: flicker %.2f, worst frame %.2f, %.2f%% of the spots jump" % [what, all / many, worst * (frames - 2) / many, 100.0 * seen_ / many])
	for n: Node in hidden_:
		n.show()
	eye.global_basis = was
	Engine.time_scale = 1.0
	set_process(true)
	get_tree().paused = false
	freezes(false)
	return all / many

# Whatever a scene has done before, from here on the scene goes the same way: the shaders' clock is put forward to a separate minute for each n
# (the minutes have to go up), with everything else standing still.
func again(n: int) -> void:
	if still:
		get_tree().paused = true
		set_process(false)
		while Engine.get_physics_frames() % 120:
			await get_tree().physics_frame
		await get_tree().process_frame
		RenderingServer.force_draw(false, n * 60.0 - clock)
		clock = n * 60.0
		Steady.now = n * 60_000_000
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
		Steady.now = int((dice * 60 + steps_since / 60.0) * 1e6)
	seed(hash(Vector3i(dice, steps_since, drawn)))

func mouse(x: float, y: float, down := false) -> void:
	for kind in ["moves", "down", "up"] if down else ["moves"]:
		var e: InputEventMouse = InputEventMouseMotion.new() if kind == "moves" else InputEventMouseButton.new()
		e.position = Vector2(get_window().size) * Vector2(x, y)
		e.global_position = e.position
		if kind != "moves":
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = kind == "down"
		Input.parse_input_event(e)
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout

func measure(what: String, secs: float) -> void:
	if still:
		return
	var t := 0.0
	var all: Array[float] = []
	var steps: Array[float] = []
	var physics := 0.0
	var chip := 0.0
	var draws := 0.0
	var view := get_viewport().get_viewport_rid()
	var made := func() -> int: return Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS)
	var shaders: int = made.call()
	RenderingServer.viewport_set_measure_render_time(view, true)
	print("PASSES from here")
	RenderingServer.render_loop_enabled = told("vsync") != "" # drawn by hand and never shown: when a notification lies over the window, macOS holds every window at 120 frames a second
	var d := 0.0
	var by_hand := 0
	while t < secs:
		var before := Time.get_ticks_usec()
		var step := Engine.get_physics_frames()
		var drawn := Engine.get_frames_drawn()
		await get_tree().process_frame
		if Engine.get_frames_drawn() == drawn: # the engine draws nothing for a window that nobody can see
			by_hand += 1
			RenderingServer.force_draw(false, d)
		d = (Time.get_ticks_usec() - before) / 1e6
		t += d
		all.append(d)
		chip += RenderingServer.viewport_get_measured_render_time_gpu(view)
		draws += RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.get_frame_setup_time_cpu()
		if Engine.get_physics_frames() != step:
			steps.append(d)
			physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	RenderingServer.render_loop_enabled = true
	all.sort()
	steps.sort()
	var middle: float = steps[steps.size() / 2] if steps else 0.0
	print("FILM %s: %d FPS, %.1f%% late, step %.1f ms, 99%% under %.1f ms, slowest frame %.1f ms, draw %.1f ms, chip %.1f ms, %d draw calls, %d nodes, scripts and physics %.1f ms, %d shaders made, %d%% drawn by hand" % [what, all.size() / t, 100.0 * all.filter(func(x: float) -> bool: return x > (0.0083 if told("vsync") == "" else 0.0167)).size() / all.size(), middle * 1000,
		all[int(all.size() * 0.99)] * 1000, all[-1] * 1000, draws / all.size(), chip / all.size(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), physics / maxi(steps.size(), 1) * 1000, made.call() - shaders, 100 * by_hand / all.size()])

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
	if still: # only the pictures are drawn, so what a shader reads as TIME stays 0 until \`again\`
		RenderingServer.render_loop_enabled = false
		get_tree().process_frame.connect(func() -> void: Steady.now += 16667)
		var pulls := GDScript.new() # ribbons (trail.gd) move on with every picture that is drawn, and here hardly any picture is
		pulls.source_code = "extends Node\\nfunc _process(_delta: float) -> void:\\n\\tRenderingServer.frame_pre_draw.emit()"
		pulls.reload()
		var puller: Node = pulls.new()
		puller.process_priority = 200
		add_child(puller)
	OS.low_processor_usage_mode_sleep_usec = 1 # or the engine waits after each frame while nobody can see the window
	var tries: bool = ${!existsSync(join(work, 'game/trials.gd')) ? 'false' : readFileSync(join(work, 'game/trials.gd'), 'utf8').includes('func goes()') ? 'Trials.goes()' : 'Trials.now >= 0'} # the commands of a thing to try set everything up
	player.god = not tries and not need_mouse
	hud.version.hide() # or no two versions would take the same picture
	while not loaded:
		await get_tree().process_frame
	print("LOADED %d" % Time.get_ticks_msec())
	await get_tree().create_timer(1.5).timeout
	if not tries and not need_mouse:
		timer = 1e9
		alive = 1000
		player.position = cell_center(9, 14)
		player.rotation.y = 0
${scene}
	print("FILM done")
`);
const app = join(work, 'build/Gravescraper.app/Contents/MacOS/Gravescraper');
let built;
if (hidden) {
	for (const [name, file] of [['godot-arm', 'Dockerfile'], ['godot-drawn', 'test/drawn.Dockerfile']]) spawnSync('docker', ['build', '-q', '--provenance=false', '-t', name, '-'], {input: readFileSync(join(root, file))});
} else for (let i = 0; i < 4 && !existsSync(app); i++) { // Docker kills the build when too much else is running
	if (i) await sleep(5000);
	built = spawnSync('scripts/build.sh', {cwd: work, encoding: 'utf8', env: {...process.env, FOR: 'Mac'}});
}
const wrong = built && (built.stdout + built.stderr).match(/SCRIPT ERROR.*\n.*/g);
const children = [], shots = [], lock = join(shared, 'measuring'), draws = join(shared, 'drawing-' + process.pid);
const free = () => { rmSync(draws, {force: true}); rmSync(join(shared, 'waiting-' + process.pid), {force: true}); if (existsSync(lock) && +readFileSync(lock, 'utf8') === process.pid) rmSync(lock); };
for (const s of ['SIGTERM', 'SIGINT', 'SIGHUP']) process.on(s, () => { end(); free(); process.exit(1); }); // or the app goes on without us
// Waits until nobody measures, and for measuring also until nobody takes pictures. Up to four agents take pictures at the same time.
// First come, first served (`ticket`): with twelve agents one measurement followed the other, and pictures waited for half an hour (2026-12-30).
async function turn(measures) {
	const ticket = join(shared, 'waiting-' + process.pid);
	writeFileSync(ticket, '');
	const came = statSync(ticket).mtimeMs;
	const others = kind => readdirSync(shared).filter(f => f.startsWith(kind) && lives(f.slice(kind.length)) && +f.slice(kind.length) !== process.pid);
	const earlier = () => others('waiting-').some(f => { try { return statSync(join(shared, f)).mtimeMs < came; } catch { return false; } });
	try {
		for (;; await sleep(500)) {
			if (existsSync(lock) && !lives(readFileSync(lock, 'utf8'))) rmSync(lock, {force: true});
			if (!measures) {
				if (existsSync(lock) || others('drawing-').length >= 4) continue;
				writeFileSync(draws, '');
				if (!existsSync(lock)) return;
				rmSync(draws); // a measurement came at the same moment
				continue;
			}
			if (earlier()) continue;
			try { writeFileSync(lock, String(process.pid), {flag: 'wx'}); } catch { continue; }
			while (others('drawing-').length) await sleep(500);
			return;
		}
	} finally { rmSync(ticket, {force: true}); }
}
async function run() {
	if (wrong) throw Error(wrong.join('\n'));
	if (!hidden && !existsSync(app)) throw Error('no build: ' + (built.stdout + built.stderr).slice(-400));
	if (process.env.BUILD) return;
	if (!twice || process.env.PICTURES !== '0') {
		await turn(!twice && /^[^#\n]*\bmeasure\(/m.test(scene)); // a scene without a measurement disturbs nobody
		const left = !twice ? [null] : moments.length ? [...moments] : [only];
		await Promise.all((hidden ? [1, 2] : [1, 2, 3]).map(async () => {
			while (left.length) {
				const n = left.shift();
				await play(n === null && !hidden ? [] : ['--fixed-fps', '60'], n === null ? hidden ? ['--still=1'] : [] : ['--still=1', '--only=' + n]);
			}
		}));
		shots.sort((a, b) => a.text.localeCompare(b.text, 'en', {numeric: true}));
		free();
	}
	if (!twice || !RUNS) return;
	await turn(true);
	const all = [];
	for (let i = 0; i < RUNS; i++) all.push(await play([], ['--only=' + only]));
	for (const line of all[0]) { // the middle of each number, and the least and the most
		const what = line.split(/: \d/)[0], same = all.flatMap(run => run.filter(l => l.split(/: \d/)[0] === what));
		const numbers = same.map(l => l.slice(what.length).match(/\d+(\.\d+)?/g).map(Number));
		let i = 0;
		if (same.length > 1) say('MIDDLE ' + what + line.slice(what.length).replace(/\d+(\.\d+)?/g, n => {
			const values = numbers.map(k => k[i]).sort((a, b) => a - b);
			i++;
			return n === '99' ? n : `${values[values.length >> 1]} (${values[0]}-${values.at(-1)})`;
		}));
	}
}
// One app, with a separate folder for everything the app remembers, from the start to the end of the scene. Gives back what was measured.
// Preparing the shaders takes half a minute the first time, so all runs start with a copy of what an earlier run has prepared.
let apps = 0;
const own = readFileSync(join(work, 'project.godot'), 'utf8').includes('use_custom_user_dir=true'); // versions up to 0.3.0 kept everything in the engine's folder (AT)
const USER = `Library/Application Support/${own ? '' : 'Godot/app_userdata/'}Gravescraper`, LINUX = '/root/.local/share' + (own ? '' : '/godot/app_userdata'), prepared = join(shared, 'film-shaders');
async function play(engine, game) {
	while (hidden && spawnSync('docker', ['ps', '-q', '--filter', 'name=^film-'], {encoding: 'utf8'}).stdout.trim().split('\n').filter(Boolean).length >= (process.env.DRAWS ?? 2)) await sleep(1000 + Math.random() * 2000); // two pictures at once, for all agents together
	const home = join(mine, 'home' + apps++), measured = [], from = Date.now();
	mkdirSync(join(home, USER), {recursive: true});
	if (existsSync(prepared)) cpSync(prepared, join(home, USER), {recursive: true});
	const size = `${wide * sharp}x${high * sharp}`, words = ['--audio-driver', 'Dummy', ...process.env.VSYNC ? [] : ['--disable-vsync'], '--resolution', size, '--position', '0,0', ...process.env.PASSES ? ['--gpu-profile'] : [], ...engine, '--', '--seed=' + (process.env.SEED ?? 1), '--out=' + (hidden ? '/out' : mine), ...process.env.VSYNC ? ['--vsync=1'] : [], ...process.env.TRY ? ['--try=' + process.env.TRY] : [], ...game];
	const child = hidden ? drawn(size, words) : spawn(app, words, {env: {...process.env, HOME: home}, stdio: ['ignore', 'pipe', 'pipe']});
	children.push(child);
	let last = '', seconds = 0;
	const passes = new Map(); // what the engine says about the chip, once a second
	await new Promise((done, fail) => {
		let limit = setTimeout(() => fail(Error('took too long to load')), hidden ? 1500000 : 300000).unref(); // the processor draws, and beside the user's game the processor has little time
		child.on('exit', (code, signal) => fail(Error(`the game crashed (${signal ?? code}). Run the scene in the debug engine to see why (AGENTS.md).\n${last.slice(-1500)}`)));
		let rest = '';
		const hears = data => {
			last += data;
			const lines = (rest + data).split('\n');
			rest = lines.pop();
			for (const text of lines) {
				if (text === 'FILM done') done();
				else if (text.startsWith('LOADED ')) {
					clearTimeout(limit);
					limit = setTimeout(() => fail(Error('took over 11 minutes')), 660000).unref();
					if (hidden) keeps(child.box); // now and not at the end, or a film that is cut off prepares everything again the next time
					if (process.env.LOAD) say(`loaded in ${(Date.now() - from) / 1000} s`);
				}
				else if (/^FILM|ERROR/.test(text)) {
					const line = text.replace(/^FILM /, '') + (/ FPS,/.test(text) ? `, computer ${Math.round(100 * loadavg()[0] / cpus().length)}% busy` : '');
					if (/^FILM/.test(text)) measured.push(line);
					say(line);
					if (/ FPS,/.test(text) && seconds) say('   ' + [...passes].map(([name, ms]) => [name, ms / seconds]).sort((a, b) => b[1] - a[1]).filter(p => p[1] >= 0.02).map(([name, ms]) => `${name} ${ms.toFixed(2)}`).join(' · '));
				} else if (text === 'PASSES from here') passes.clear(), seconds = 0;
				else if (text.startsWith('GPU PROFILE')) seconds++;
				else if (/^\t-.*: [\d.]+ms$/.test(text)) {
					const [, name, ms] = text.match(/^\t-(.*): ([\d.]+)ms$/);
					passes.set(name, (passes.get(name) ?? 0) + +ms);
				} else if (text.startsWith('SHOT ')) {
					const [said, w, h, what] = text.slice(5).split('|'), file = said.replace(/^\/out\//, mine + '/');
					if (Math.abs(+w - wide * sharp) > 2 || Math.abs(+h - high * sharp) > 2) say(`ERROR: the picture is ${w}x${h}`);
					shots.push({file, text: what});
				}
			}
		};
		child.stdout.setEncoding('utf8').on('data', hears);
		child.stderr.setEncoding('utf8').on('data', data => {
			last += data;
			for (const l of data.split('\n')) if (/ERROR/.test(l)) say(l);
			if (/Parse Error|Compile Error/.test(data)) fail(Error('a mistake in the scene: the game never starts\n' + data.slice(0, 600))); // or everybody waits behind an app that does nothing
		});
	});
	if (hidden) keeps(child.box);
	child.kill('SIGKILL');
	if (hidden) spawnSync('docker', ['rm', '-f', child.box]); // or the box draws on, and nobody else gets a turn
	if (!hidden && !existsSync(prepared)) {
		for (const f of readdirSync(join(home, USER))) if (!/shader|pipeline|vulkan|metal/i.test(f)) rmSync(join(home, USER, f), {recursive: true});
		try { renameSync(join(home, USER), prepared); } catch {} // another run was faster
	}
	return measured;
}
const keeps = box => spawnSync('docker', ['exec', box, 'sh', '-c', `cd ${LINUX} && for f in $(find Gravescraper -name "*.cache"); do [ -e /kept/godot/$f ] || { mkdir -p /kept/godot/\${f%/*}; cp $f /kept/godot/$f.$$; mv /kept/godot/$f.$$ /kept/godot/$f; }; done`]);
// The game drawn by the processor, in a container without a screen. What the shaders became is kept for all worktrees, so only the first run takes minutes.
const boxes = [];
function drawn(size, words) {
	const box = `film-${process.pid}-${boxes.length}`, kept = join(shared, 'film-drawn');
	mkdirSync(kept, {recursive: true});
	boxes.push(box);
	return Object.assign(spawn('docker', ['run', '--rm', '--init', '--name', box, '--cpus', process.env.CORES ?? '5', '--cpu-shares', '256', '-v', `${work}:/work:ro`, '-v', `${kept}:/kept`, '-v', `${mine}:/out`, '-e', 'MESA_SHADER_CACHE_DIR=/kept', '--entrypoint', 'sh', 'godot-drawn', '-c',
		`mkdir -p /tmp/g /kept/godot ${LINUX} && cp -r /kept/godot/. ${LINUX}; cp -r /work/game /work/project.godot /tmp/g && cd /tmp/g && godot --headless --import > /dev/null 2>&1; screen=$1; shift; exec xvfb-run -a -s "-screen 0 \${screen}x24" godot --rendering-driver vulkan "$@"`, 'sh', size, ...words], {stdio: ['ignore', 'pipe', 'pipe']}), {box});
}
const end = () => { children.forEach(c => c.kill('SIGKILL')); if (boxes.length) spawnSync('docker', ['rm', '-f', ...boxes]); };
let failed = false;
try {
	await run();
} catch (e) {
	failed = true;
	console.log('FAILED:', e.message);
}
end();
free();
if (shots.length) {
	mkdirSync(join(root, 'reference'), {recursive: true});
	writeFileSync(join(root, 'reference/.gdignore'), '');
	const across = shots.length > 4 ? 3 : Math.min(2, shots.length);
	sheet(join(root, 'reference/film.png'), Math.floor(1900 / across), across, shots);
	console.log(`${shots.length} shots in reference/film.png`);
}
if (process.env.OUT && !process.env.BUILD) {
	const out = resolve(process.env.OUT), names = join(out, 'names.json');
	mkdirSync(out, {recursive: true});
	for (const s of shots) cpSync(s.file, join(out, s.text.split(' ')[0] + '.png'));
	const was = existsSync(names) ? JSON.parse(readFileSync(names, 'utf8')) : {}; // others may be from before
	writeFileSync(names, JSON.stringify({...was, ...Object.fromEntries(shots.map(s => [s.text.split(' ')[0], s.text]))}));
	if (said.length) writeFileSync(join(out, 'numbers.txt'), said.join('\n') + '\n');
}
if (!process.env.BUILD) console.log(`took ${Math.round((Date.now() - began) / 1000)} s`);
rmSync(mine, {recursive: true, force: true, maxRetries: 5, retryDelay: 200});
process.exit(failed ? 1 : 0);
