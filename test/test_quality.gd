extends "res://test/test_fps.gd"
# How quality.gd finds out what a computer can do, on computers that are made up. The real one is in the browser: `quality` in test_web.mjs.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_quality.gd -- quality

const Quality := preload("res://game/quality.gd")

# A computer with a screen, a chip and a main thread. All in ms, for a picture with everything on.
class Computer:
	var judge := Quality.Judge.new()
	var screen: float # from one picture to the next
	var chip: float
	var thread: float
	var spares := 0.0 # and the browser takes no more than one in so many ms, to save power
	var stubborn := false # what the main thread has to do is always the same
	var time := 0.0 # seconds
	var free := 0.0 # when the chip has done all the given work
	var start := 0.0
	var went: Array = [] # every change: [when, share, most, level]
	var took: Array[float] = [] # how long the latest frames were
	var n := 0
	var rng := RandomNumberGenerator.new()

	func _init(a: float, b: float, c: float) -> void:
		screen = a
		chip = b
		thread = c
		judge.beat = a
		rng.seed = 5

	func run(secs: float) -> Computer:
		var till := start + secs * 1000
		while start < till:
			var level := judge.level()
			var draws: float = chip * (0.2 + 0.8 * pow(judge.share, 2)) * [0.7, 0.8, 0.9, 1.0][level] * rng.randf_range(0.92, 1.08)
			var works: float = thread * ([0.7, 0.8, 0.9, 1.0][level] if not stubborn else 1.0) * (1.3 if n % 2 else 0.7)
			free = maxf(free, start + works * 0.5) + draws
			var done: float = start + works
			var next := ceilf(maxf(done, free - draws) / screen + 0.001) * screen # one picture may wait for the chip
			if spares:
				next = maxf(next, start + spares)
			if n % 8 == 0:
				judge.chips.append(maxf(minf(free - 1, next) if works > screen * 0.9 else free - 1, done) - start)
			frame(next - start, works)
		return self

	func frame(long: float, works: float) -> void:
		n += 1
		start += long
		took.append(long)
		if took.size() > 240:
			took.pop_front()
		if judge.feed(long, works):
			went.append([snappedf(start / 1000, 0.1), judge.share, judge.most, judge.level()])

	func fps() -> int:
		return roundi(1000 / took.reduce(func(a: float, b: float) -> float: return a + b) * took.size())

func _initialize() -> void:
	made_up()
	await in_game()
	await finish()

func made_up() -> void:
	var strong := Computer.new(1000.0 / 120, 5, 4).run(600)
	check(strong.went.is_empty() and strong.judge.level() == 3 and strong.fps() == 120, "a strong one draws everything (%s)" % [strong.went])
	for many: float in [60.0, 75.0, 120.0, 144.0]:
		var slow := Computer.new(1000 / many, 1000 / many * 0.8, 4).run(600)
		check(slow.went.is_empty() and slow.fps() >= many - 1, "a screen with %d pictures a second and just enough of everything: nothing is taken away (%s)" % [many, slow.went])
	for c: Array in [[60.0, 20.0, 3, 57], [60.0, 28.0, 2, 55], [60.0, 55.0, 1, 54], [120.0, 12.0, 3, 95], [120.0, 18.0, 2, 90], [120.0, 40.0, 1, 70]]: # what the chip needs, the least that has to be left, and how smooth the game has to be
		var weak := Computer.new(1000.0 / c[0], c[1], 4).run(20)
		var there: Array = weak.went[-1] if weak.went else []
		check(there and there[0] < 14 and weak.judge.level() >= c[2] and weak.fps() >= c[3], "%d pictures a second and a chip that needs %d ms: level %d at %d FPS, after %.1f s (%s)" % [c[0], c[1], weak.judge.level(), weak.fps(), there[0] if there else -1.0, weak.went])
		check(weak.judge.most == 3 and weak.judge.why == "chip", "and the chip is to blame")
		var was := weak.went.size()
		weak.run(280)
		check(weak.went.size() == was, "and the quality stays like that (%s)" % [weak.went.slice(was)])
	var hopeless := Computer.new(1000.0 / 60, 300, 20).run(60)
	check(hopeless.judge.level() == 0 and hopeless.judge.share >= Quality.LEAST and hopeless.went.size() < 9, "a computer that never gets there draws as little as possible, and no less (%s)" % [hopeless.went])
	# The main thread
	var idle := Computer.new(1000.0 / 60, 5, 20).run(120)
	check(Quality.EASES or idle.went.is_empty(), "a slow processor loses nothing as long as the loss wouldn't help the processor (%s)" % [idle.went])
	var lame := Computer.new(1000.0 / 60, 5, 20)
	lame.judge.eases = true
	lame.run(40)
	check(lame.judge.most < 3 and lame.judge.share == 1.0 and lame.judge.why == "processor", "a slow processor beside a good chip has less to do, and stays sharp (%s)" % [lame.went])
	var stubborn := Computer.new(1000.0 / 60, 5, 20)
	stubborn.stubborn = true
	stubborn.judge.eases = true
	stubborn.run(120)
	check(stubborn.judge.level() == 3 and stubborn.went.size() == 4, "and if easing is no use, the computer gets everything back (%s)" % [stubborn.went])
	# Saving power, which looks the same to a judge that only counts frames
	for c: Array in [[120.0, 30.0], [60.0, 30.0], [120.0, 60.0], [60.0, 20.0]]:
		var tired := Computer.new(1000 / c[0], 5, 5)
		tired.run(20)
		tired.spares = 1000 / c[1]
		tired.chip *= 1.6 # the chip and the thread get slower then, too
		tired.thread *= 1.4
		tired.run(300)
		check(tired.went.is_empty() and tired.fps() <= c[1] + 1, "a steady %d FPS on a screen with %d is a computer saving power, and nothing is taken away (%s)" % [c[1], c[0], tired.went])
		tired.spares = 0.0
		tired.chip = 5
		tired.thread = 5
		tired.run(60)
		check(tired.went.is_empty() and tired.fps() >= c[0] - 1, "and the computer is back to %d without help (%d, %s)" % [c[0], tired.fps(), tired.went])
	# What isn't the game at all
	var other := Computer.new(1000.0 / 60, 5, 5).run(20)
	for k in 40: # one long frame every now and then
		other.frame([120.0, 60.0, 240.0, 90.0][k % 4], 40)
		other.run(1.4)
	check(other.went.is_empty(), "single long frames change nothing (%s)" % [other.went])
	for k in 5:
		other.frame(4000.0 + k * 900000, 6)
		other.run(3)
	check(other.went.is_empty(), "nor a tab that was away (%s)" % [other.went])
	for k in 30: # what the arena says after a KABOOM, in the menu and while loading
		other.chip = 90
		other.judge.rest(3)
		other.run(2)
	check(other.went.is_empty(), "nor what the judge is told not to look at (%s)" % [other.went])
	# Next time
	var remembered := Computer.new(1000.0 / 60, 28, 4).run(400)
	var again := Computer.new(1000.0 / 60, 28, 4)
	again.judge.share = remembered.judge.proven()[0]
	again.judge.most = remembered.judge.proven()[1]
	again.run(3)
	check(again.fps() >= 57, "the next visit begins with what this computer managed (%d FPS)" % again.fps())
	again.run(3600)
	check(again.went.size() <= 12, "in an hour the judge tries for more a few times, no more (%s)" % [again.went.map(func(w: Array) -> Array: return w.slice(0, 2))])
	check(absf(again.judge.proven()[0] - remembered.judge.proven()[0]) < 0.12, "and ends up at the same share as before")
	var better := Computer.new(1000.0 / 60, 5, 4) # something else was going on last time
	better.judge.share = 0.42
	better.judge.most = 1
	better.run(300)
	check(better.judge.level() == 3 and better.judge.share == 1.0, "one that had a bad day has everything back after a few minutes (%s)" % [better.went.map(func(w: Array) -> Array: return [w[0], w[3]])])
	var disturbed := Computer.new(1000.0 / 120, 5, 4).run(10) # and one that had something else to do for a minute
	disturbed.chip = 40
	disturbed.run(60)
	check(disturbed.judge.level() < 2, "a chip busy with something else has less to do for the game (%s)" % [disturbed.went])
	disturbed.chip = 5
	disturbed.run(540)
	check(disturbed.judge.level() == 3 and disturbed.judge.share == 1.0, "and gets everything back within ten minutes (%s)" % [disturbed.went.map(func(w: Array) -> Array: return w.slice(0, 2))])
	# The judge doesn't know how fast the screen is
	var blind := Computer.new(1000.0 / 120, 5, 4)
	blind.judge.beat = 0
	blind.run(60)
	check(blind.went.is_empty() and absf(blind.judge.beat - 1000.0 / 120) < 0.5, "the judge finds out alone how often the screen draws")
	for c: Array in [["ANGLE (Intel, Intel(R) UHD Graphics 620 (0x00003EA0) Direct3D11 vs_5_0 ps_5_0, D3D11)", 1], ["ANGLE (Google, Vulkan 1.3.0 (SwiftShader Device (LLVM 10.0.0)))", 0], ["ANGLE (Apple, ANGLE Metal Renderer: Apple M4 Max, Unspecified Version)", 3], ["", 3], ["ANGLE (NVIDIA, NVIDIA GeForce RTX 3060)", 3], ["ANGLE (Intel, Intel(R) Iris(R) Xe Graphics)", 3]]:
		var j := Quality.Judge.new()
		j.share = Quality.first_guess(c[0])
		check(j.level() == c[1], "the first time, %s begins at %d" % [c[0].left(60), c[1]])

func in_game() -> void:
	var arena := await new_game(true)
	var q: Node = arena.quality
	check(Quality.level == 3 and Quality.sharp == 1.0 and q.auto(), "a new game begins with everything")
	root.size = Vector2i(1920, 1080)
	var heard := [0]
	q.changed.connect(func() -> void: heard[0] += 1)
	for k in 4:
		arena.hud.console.run("quality %d" % k)
		await frames(3)
		check(Quality.level == k and is_equal_approx(root.scaling_3d_scale, Quality.SHARES[k]), "level %d draws %d lines" % [k, roundi(root.size.y * root.scaling_3d_scale)])
	check(heard[0] >= 4, "and every listener is told")
	for k: int in [0, 1]:
		arena.hud.console.run("quality %d" % k)
		var e: Node3D = arena.make_enemy("walker")
		arena.game.add_child(e)
		var throws := e.find_children("*", "GeometryInstance3D", true, false).filter(func(part: GeometryInstance3D) -> bool: return part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		check(throws.is_empty() == (k == 0), "at level %d %d parts of a walker throw a shadow" % [k, throws.size()])
		check(arena.moonlight.shadow_enabled and arena.moonlight.directional_shadow_max_distance > 40, "and the moon stays out of every room")
		arena.game.remove_child(e)
		e.free()
	var said := []
	arena.hud.console.run("quality")
	for k in 6:
		said.append(q.says())
		q.choose()
	check(said.size() == 6 and said[0] == "QUALITY: AUTO" and said[5] == said[0] and said.slice(0, 5).all(func(s: String) -> bool: return said.slice(0, 5).count(s) == 1), "the menu goes round all the qualities (%s)" % [said])
	arena.hud.console.run("quality")
	arena.free()
