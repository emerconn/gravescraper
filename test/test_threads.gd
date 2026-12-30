extends "res://test/test_fps.gd"
# What other threads work out while the player plays (`later` in gore.gd). The other suites do all of that work on one thread, because the suites count frames.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_threads.gd -- threads

const Gore := preload("res://game/gore.gd")
const Sfx := preload("res://game/sfx.gd")

func _initialize() -> void:
	if "quits" in OS.get_cmdline_user_args():
		await quits()
		return
	await in_line()
	await written_so()
	together()
	await crowd()
	await gets_out()
	await finish()

# The player quits while work of low priority still waits in line, as shaders do that the graphics chip needs for the first time. Godot 4.8 then freezes for good (#126038),
# and so did the game. A separate game quits, because a test can't quit and go on.
func gets_out() -> void:
	while Sfx.started and (Sfx.all.is_empty() or Sfx.pending > 0): # the test still makes sounds, and on a full machine leaves too little to the game that quits
		await process_frame
	var game := OS.create_process(OS.get_executable_path(), ["--headless", "--script", "res://test/test_threads.gd", "--", "quits"])
	var from := Time.get_ticks_msec()
	while OS.is_process_running(game) and Time.get_ticks_msec() - from < 60000:
		await process_frame
	check(not OS.is_process_running(game), "the player can always quit, whatever still waits on other threads (%.1f s)" % ((Time.get_ticks_msec() - from) / 1000.0))
	if OS.is_process_running(game):
		OS.kill(game)

func quits() -> void:
	deaf()
	var a := await new_game(true)
	for i in 64:
		WorkerThreadPool.add_task(OS.delay_msec.bind(20 + i * 2))
	a.quit()

# What `later` is given is done one job after another, and `alone` waits for the thread that is at work.
func in_line() -> void:
	var busy := [0]
	var twice := [0]
	var came := []
	var work := func(k: int) -> int:
		busy[0] += 1
		OS.delay_usec(50)
		if busy[0] != 1:
			twice[0] += 1
		busy[0] -= 1
		return k
	var here := 0
	for k in 300:
		Gore.later(work.bind(k), func(n: int) -> void: came.append(n))
		if k % 7 == 0:
			here += int(Gore.alone(work.bind(k)) == k)
		if k % 50 == 0:
			Gore.deliver(100)
	var from := Time.get_ticks_msec()
	while came.size() < 300 and Time.get_ticks_msec() - from < 20000:
		await process_frame
		Gore.deliver(1000)
	check(twice[0] == 0 and here == 43, "nobody else works on anything meanwhile (%d times)" % twice[0])
	check(came == range(300), "and all the work arrives, in the same order (%d)" % came.size())
	for k in 20:
		Gore.later(work.bind(k), func(n: int) -> void: came.append(n))
	Gore.catch_up()
	check(came.size() == 320 and not Gore.jobs, "what's needed at once is there at once")
	for k in 200:
		Gore.later(work.bind(k), func(n: int) -> void: came.append(n))
	Gore.finish()
	check(came.size() == 320 and not Gore.jobs and not Gore.in_lane, "and what nobody wants any more is dropped")

# What the jobs of `Gore.later` run on the other thread while the main thread may run the same: the jobs wait for each other, but the main thread calls the functions here without `alone`.
# A function that a new job shares with the rest of the game belongs here.
const BOTH := [["armory.gd", ["fit", "glove", "grips", "hand_of", "links"]], ["bodies.gd", ["at", "meat", "shape"]], ["boxes.gd", ["seeded"]], ["extras.gd", ["alter", "beside", "in_one_hand"]], ["film.gd", ["bright", "even"]], ["fits.gd", ["alter"]],
	["giants.gd", ["lump"]], ["gore.gd", ["around", "arrays", "cell_at", "extent", "loose", "measure", "snapshot"]], ["guns.gd", ["make", "sights_of"]], ["horde.gd", ["side_of"]], ["innards.gd", ["toned"]],
	["tint.gd", ["bone", "dim", "flesh", "guess", "lump", "wet"]], ["tunnel.gd", ["quantised"]]]

# What several threads run at once (the top of gore.gd says why): no operator may meet anything out of a Dictionary or an Array before
# the value has a type, and no whole numbers may be divided. This test reads the scripts, so the test finds what a crash would only find now and then.
func written_so() -> void:
	for all: Array in [["gore.gd", ["work_off", "alone"]], ["sfx.gd", ["render", "render_takes", "make_band"]], ["foley.gd", ["machine"]],
			["floors.gd", ["kept_clear", "fill", "shuffled"]], ["door.gd", ["ask"]]] + BOTH: # floors.gd draws on another thread too, and the listed functions are used here meanwhile. door.gd waits seconds for the router
		var bad: Array = await undecided(all[0], all[1])
		check(bad.is_empty(), "%s: Godot knows how to work out every line that threads share %s" % [all[0], bad])
	var own := []
	for file in DirAccess.get_files_at("res://game"):
		if file.ends_with(".gd") and file not in ["gore.gd", "floors.gd", "sfx.gd", "door.gd"] and RegEx.create_from_string("WorkerThreadPool\\.add_|\\bThread\\.new").search(FileAccess.get_file_as_string("res://game/" + file)):
			own.append(file)
	check(own.is_empty(), "everybody else goes through `Gore.later` %s" % [own])

# Lines in the given functions, and in what the functions call in the same script, that Godot has to look something up for when the lines first run.
func undecided(file: String, from: Array) -> Array:
	var head := ["extends RefCounted"]
	var body := {} # function: the function's lines
	var numbers := {}
	var name := ""
	var line_number := 0
	for line in FileAccess.get_file_as_string("res://game/" + file).split("\n"):
		line_number += 1
		if line and line[0] not in "\t#})]":
			name = line.trim_prefix("static ").trim_prefix("func ").get_slice("(", 0) if line.contains("func ") and not line.contains(":= func") else ""
		if name:
			body.get_or_add(name, []).append(line)
			numbers.get_or_add(name, []).append(line_number)
		elif not line.begins_with("extends"):
			head.append(line)
	var used := from.map(func(n: Variant) -> String: return str(n))
	var i := 0
	while i < used.size():
		for called in RegEx.create_from_string("(?<![.\\w])(\\w+)(?=\\(|\\.bind)").search_all("\n".join(body[used[i]].slice(1))):
			if called.get_string() in body and called.get_string() not in used:
				used.append(called.get_string())
		i += 1
	var bad := []
	const OUT := "((\\.\\w+\\b(?!\\())|(\\[[^\\[\\]]*\\])|(\\.(get|max|min|front|back|reduce|pick_random|pop_\\w+|call|callv)\\([^()]*\\)))+" # something taken out of a container
	for n: String in used:
		var text := "\n".join(body[n])
		var loose := [] # what holds things of any kind here
		for v in RegEx.create_from_string("(\\w+)(: (Dictionary|Array|Variant)\\b(?!\\[)| := (\\[|\\{)|(?<=var \\w{1}) = )").search_all(text):
			loose.append(v.get_string(1))
		for v in RegEx.create_from_string("(?:var|for) (\\w+) (?:=|in) ").search_all(text): # no type at all
			if loose.any(func(l: String) -> bool: return RegEx.create_from_string("(?:var|for) " + v.get_string(1) + " (?:=|in) " + l + "\\b").search(text) != null):
				loose.append(v.get_string(1))
		for k in body[n].size():
			var line: String = RegEx.create_from_string("\"[^\"]*\"").sub(body[n][k].get_slice("#", 0), "\"\"", true)
			line = RegEx.create_from_string("\\bfor [^=]*? in ").sub(line, "for ") # that one is always safe
			var found := RegEx.create_from_string("[^\"\\s]\\s*%").search(line) != null
			for l: String in loose:
				found = found or RegEx.create_from_string("\\b" + l + OUT + "\\s*([-+*/<>]|==|!=|in\\b)|([-+*/<>]|==|!=|[-+*/]=|\\bin|\\bnot|\\breturn -|= -)\\s*" + l + OUT + "(?!\\w*\\()").search(line) != null
			if found:
				bad.append("%d: %s" % [numbers[n][k], line.strip_edges()])
	# Godot finds the divisions.
	var alone := GDScript.new()
	var code := "\n".join(used.map(func(n: String) -> String: return "\n".join(body[n])))
	head = head.filter(func(l: String) -> bool: return not l.begins_with("static var ") or RegEx.create_from_string("\\b" + l.get_slice(" ", 2).trim_suffix(":") + "\\b").search(code) != null)
	for n: String in body: # what's only handed over by name
		if n not in used and RegEx.create_from_string("\\b" + n + "\\b").search(code):
			head.append("static func %s() -> void: pass" % n)
	alone.source_code = "\n".join(head) + "\n" + code
	ProjectSettings.set_setting("debug/gdscript/warnings/integer_division", 2)
	await process_frame # the engine hears of the setting later
	if alone.reload() != OK:
		bad.append("whole numbers are divided, see above")
	ProjectSettings.set_setting("debug/gdscript/warnings/integer_division", 1)
	await process_frame
	return bad

# Lines that several threads run for the first time at once: each round has a copy of the script that has never run. Where Godot has to
# look up how to add or compare something, this ends in a crash within some seconds.
func together() -> void:
	var piece := {size = Vector3(0.4, 0.42, 0.4), dims = Vector3i(5, 6, 5), solid = PackedByteArray(), paint = PackedColorArray(), root = Vector3.ZERO, cuts = [Plane(Vector3(1, 2, 0.5).normalized(), 0.04)]}
	piece.solid.resize(150)
	piece.solid.fill(1)
	piece.paint.resize(150)
	var holed: PackedByteArray = piece.solid.duplicate()
	for i in [30, 31, 62, 63, 64, 99]:
		holed[i] = 0
	var text := FileAccess.get_file_as_string("res://game/gore.gd")
	var from := Time.get_ticks_msec()
	var rounds := 0
	var ends := {}
	while Time.get_ticks_msec() - from < 8000:
		var fresh := GDScript.new()
		fresh.source_code = text
		fresh.reload()
		var shots := []
		for k in 8:
			var one := piece.duplicate()
			if k % 4 == 1:
				one.brain = true
			elif k % 4 == 2:
				one.root = Vector3.UP
			elif k % 4 == 3:
				one.stuff = 3
			shots.append(fresh.snapshot(one, holed))
		var made := range(8)
		var ready := range(8).map(func(_k: int) -> bool: return false)
		var id := WorkerThreadPool.add_group_task(func(k: int) -> void:
			ready[k] = true
			var t := Time.get_ticks_usec()
			while false in ready and Time.get_ticks_usec() - t < 500: # all threads at once
				pass
			made[k] = fresh.shatter(shots[k], 3) if k > 5 else [[fresh.arrays(shots[k])]], 8, 8, true)
		WorkerThreadPool.wait_for_group_task_completion(id)
		ends[made.slice(0, 6).map(func(all: Array) -> int: return all[0][0][Mesh.ARRAY_VERTEX].size())] = true
		rounds += 1
	check(rounds > 10 and ends.size() == 1, "eight threads at once make the same meshes, %d times over" % rounds)

# A crowd is shot, cut, blown apart and gone while other threads still work on the crowd.
func crowd() -> void:
	var a: Node3D = load("res://game/arena.tscn").instantiate()
	a.need_mouse = false
	a.tower_seed = 1
	strip(a)
	Gore.at_once = false
	root.add_child(a)
	await frames(5)
	a.timer = INF
	a.player.god = true
	clear(a)
	var from := Time.get_ticks_msec()
	var died := 0
	while Time.get_ticks_msec() - from < 15000:
		for k in 3:
			var e = dummy(a, a.player.position + Vector3(randf_range(-7, 7), 0.1, randf_range(-9, -2)))
			e.health = 100
		await physics_frame
		for e in get_nodes_in_group("enemies"):
			for i: int in [randi() % 11, randi() % 11]:
				e.hit_from = a.player.position
				e.wound(i, Vector3(randf(), randf(), randf()) * 0.2 - Vector3.ONE * 0.1, randi_range(20, 200))
			match randi() % 5:
				0: e.blow_apart(1)
				1: e.launch(Vector3(randf(), 1, randf()), 12)
				2:
					var middle: Vector3 = e.pieces[0].mesh.global_position
					e.slice(Plane(Vector3(randfn(0, 1), 1, randfn(0, 1)).normalized(), middle)) if e.has_method("slice") and e.health <= 0 else e.hurt(500)
				3:
					e.free()
					died += 1
		await physics_frame
		for e in get_nodes_in_group("bodies"):
			if randf() < 0.3:
				e.free()
				died += 1
	check(died > 20, "%d zombies come apart while other threads still work on the bodies" % died)
	Gore.catch_up()
	a.free()
