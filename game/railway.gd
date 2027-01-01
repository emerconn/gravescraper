extends "res://game/job.gd"
# THE TRAIN IS HUNGRY, the objective of the floor with the night train (train.gd): the train has to run over a crowd. Beside the tracks stand a signal with a lever, which calls the next train at
# once, and a horn: as long as the horn blows, every enemy runs onto the rails. The horn has air for a few seconds only, so the player blows the horn when the train is close.
# A board at the signal counts. After the last one the horn sticks, a whole crowd comes, and the last train comes burning.

const MANY := 12
const AIR := 7.0 # seconds that a full tank blows
const FILLS := 9.0 # and seconds until the tank is full again
const HEARD := 60.0 # metres
const EARLY := 10.6 # seconds from the lever to the train: the red lamps and the bell begin at once
const RESTS := 4.0 # seconds after a train until the lever moves again
const UNASKED := [22.0, 34.0] # and until a train comes that nobody called. Elsewhere that takes 3 to 15 seconds, and the lever hardly ever had a turn
const CROWD := 9 # who comes for the last train
const ALONG := Vector3(5, 0, 0) # how far apart the enemies stand on the rails

var side := 1.0 # where the landing is, seen from the tracks: 1 or -1 along z
var signal_at := Vector3.ZERO
var horn_at := Vector3.ZERO
var post: Node3D
var horn: Node3D
var lever: Node3D
var arm: Node3D
var lights: Array[MeshInstance3D] = [] # of the signal: red, green
var board: Label3D
var chain: Node3D
var needle: Node3D
var lantern: Node3D
var lamp: OmniLight3D
var eaten := 0
var had := 0 # of train.taken
var air := 1.0
var blows := 0.0 # seconds that the horn still blows
var rested := 0.0
var pulled := 0.0 # how far the lever is down, 0-1
var took := 0 # in the last pass
var last := "" # of the last train: "", "comes", "through"
var wrote := ""

func builds(plan: Dictionary, taken: Dictionary, b: Arena.Mason.Site) -> void:
	more = 6
	longest = 30.0
	var rails := Floors.tracks(number)
	side = 1.0 if number & 1 else -1.0
	var row := rails.end.y if side > 0 else rails.position.y - 1
	var free := plan.keys().filter(func(at: Vector2i) -> bool: return at.y == row and plan[at] == "." and at not in taken and not Floors.kept_clear(at, number) and plan.get(at + Vector2i(0, int(side)), " ") == "." and plan.get(at + Vector2i.LEFT, " ") == "." and plan.get(at + Vector2i.RIGHT, " ") == ".")
	if free.size() < 2:
		free = plan.keys().filter(func(at: Vector2i) -> bool: return at.y == row and plan[at] == "." and at not in taken)
	var xs := plan.keys().filter(func(at: Vector2i) -> bool: return plan[at] == "T").map(func(at: Vector2i) -> int: return at.x)
	var from: int = xs.min()
	var to: int = xs.max()
	var by := func(share_: float) -> Callable: return func(a: Vector2i, c: Vector2i) -> bool: return absf(a.x - lerpf(from, to, share_)) < absf(c.x - lerpf(from, to, share_))
	free.sort_custom(by.call(0.36))
	var first: Vector2i = free[0]
	free = free.filter(func(at: Vector2i) -> bool: return absi(at.x - first.x) > 2)
	free.sort_custom(by.call(0.58))
	var second: Vector2i = free[0] if free else first + Vector2i(2, 0)
	for at: Vector2i in [first, second]:
		taken[at] = Vector2i.ZERO
		solid.append(at)
	signal_at = arena.cell_center(first.x, first.y) - Vector3(0, 0, side * 0.35)
	horn_at = arena.cell_center(second.x, second.y) - Vector3(0, 0, side * 0.35)
	puts_signal()
	if b.tired(): await b.go
	puts_horn()

func stands(here: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = here
	root.rotation.y = 0.0 if side > 0 else PI # the front is away from the tracks
	add_child(root)
	return root

# An old signal with an arm, a lever as long as an arm in an iron frame, and the board.
func puts_signal() -> void:
	post = stands(signal_at)
	var d := Arena.Dressing.new({}, rng.randi())
	var iron := d.paint("2b2f33", 0.5, "steel")
	var white := d.paint("b8b4a6", 0.1, "worn")
	var red := d.paint("9a2018", 0.2, "worn")
	d.add(Vector3(0.5, 0.16, 0.5), Vector3(-0.5, 0.08, -0.2), d.paint("55524a"))
	for k in 7: # the mast, white and black
		d.add(Vector3(0.14, 0.62, 0.14), Vector3(-0.5, 0.45 + k * 0.62, -0.2), white if k % 2 else iron)
	d.add(Vector3(0.3, 0.06, 0.3), Vector3(-0.5, 4.56, -0.2), iron)
	d.add(Vector3(0.1, 0.24, 0.1), Vector3(-0.5, 4.7, -0.2), iron)
	d.add(Vector3(0.34, 0.66, 0.2), Vector3(-0.5, 3.5, -0.04), iron)
	for k in 9: # a ladder up the mast
		d.add(Vector3(0.3, 0.03, 0.03), Vector3(-0.5, 0.7 + k * 0.32, -0.36), iron)
	d.add(Vector3(1.5, 0.66, 0.1), Vector3(0.28, 2.3, -0.2), iron) # the board on two arms
	d.add(Vector3(1.56, 0.05, 0.16), Vector3(0.28, 2.65, -0.18), iron)
	d.add(Vector3(1.38, 0.52, 0.02), Vector3(0.28, 2.3, -0.145), d.paint("07080a", 0.3, "worn"))
	d.add(Vector3(0.07, 2.1, 0.07), Vector3(0.9, 1.05, -0.2), iron)
	for x: float in [0.12, 0.44]: # the frame of the lever
		d.add(Vector3(0.05, 0.5, 0.56), Vector3(x, 0.25, 0.16), red)
	d.add(Vector3(0.4, 0.06, 0.7), Vector3(0.28, 0.03, 0.16), iron)
	d.add(Vector3(0.05, 0.05, 1.0), Vector3(0.28, 0.1, -0.5), iron) # the rod to the rails
	Arena.batch(post, d.boxes)
	lever = Node3D.new()
	lever.position = Vector3(0.28, 0.26, 0.16)
	post.add_child(lever)
	var l := Arena.Dressing.new({}, 1)
	l.add(Vector3(0.05, 1.0, 0.07), Vector3(0, 0.5, 0), l.paint("8d9297", 0.8, "steel"))
	l.add(Vector3(0.08, 0.26, 0.09), Vector3(0, 1.08, 0), l.paint("b02418", 0.3, "worn"))
	l.add(Vector3(0.03, 0.3, 0.03), Vector3(0, 0.92, 0.075), l.paint("8d9297", 0.8, "steel"))
	Arena.batch(lever, l.boxes)
	arm = Node3D.new()
	arm.position = Vector3(-0.5, 4.2, -0.08)
	post.add_child(arm)
	var a := Arena.Dressing.new({}, 1)
	a.add(Vector3(1.3, 0.24, 0.05), Vector3(-0.7, 0, 0), a.paint("b02418", 0.2, "worn"))
	a.add(Vector3(0.16, 0.245, 0.055), Vector3(-1.1, 0, 0), a.paint("d8d2c0", 0.1, "worn"))
	a.add(Vector3(0.2, 0.2, 0.1), Vector3(0, 0, 0), a.paint("2b2f33", 0.5, "steel"))
	Arena.batch(arm, a.boxes)
	for k in 2:
		lights.append(Arena.mesh_box(Vector3(0.2, 0.2, 0.06), dim(k), Vector3(-0.5, 3.66 - k * 0.3, 0.07)))
		post.add_child(lights[k])
	board = Label3D.new()
	board.font_size = 44
	board.outline_size = 0
	board.pixel_size = 0.0036
	board.line_spacing = 2
	board.double_sided = false
	board.modulate = Color("ffb84a")
	board.position = Vector3(0.28, 2.3, -0.13)
	post.add_child(board)
	Arena.hard(post, [[Vector3(-0.5, 2.2, -0.2), Vector3(0.24, 4.4, 0.24)], [Vector3(0.28, 0.3, 0.16), Vector3(0.44, 0.6, 0.66)], [Vector3(0.28, 2.3, -0.2), Vector3(1.5, 0.66, 0.12)]])

static func dim(which: int) -> Material:
	return Arena.glow(Color(["3a0a08", "08300f"][which]), 0.4)

# A tank of air with two trumpets along the tracks, a chain to pull, and a red lantern on an arm.
func puts_horn() -> void:
	horn = stands(horn_at)
	var d := Arena.Dressing.new({}, rng.randi())
	var iron := d.paint("2b2f33", 0.5, "steel")
	var red := d.paint("8e2016", 0.3, "worn")
	var brass := d.paint("c0902f", 0.9, "gunmetal")
	d.add(Vector3(0.7, 0.1, 0.7), Vector3(0, 0.05, 0), iron)
	for turn: float in [0.0, PI / 4]: # the tank
		d.add(Vector3(0.44, 1.0, 0.44), Vector3(0, 0.66, 0), red, Vector3(0, turn, 0))
		d.add(Vector3(0.36, 0.14, 0.36), Vector3(0, 1.2, 0), red, Vector3(0, turn, 0))
	for y: float in [0.3, 1.0]:
		for turn: float in [0.0, PI / 4]:
			d.add(Vector3(0.47, 0.05, 0.47), Vector3(0, y, 0), iron, Vector3(0, turn, 0))
	d.add(Vector3(0.08, 1.2, 0.08), Vector3(0, 1.85, 0), iron)
	for way: float in [-1, 1]: # two trumpets, wider and wider
		for k in 6:
			var wide := 0.07 + 0.045 * k + 0.02 * k * k * 0.5
			d.add(Vector3(0.14, wide, wide), Vector3(way * (0.16 + k * 0.13), 2.42, 0), brass)
		d.add(Vector3(0.03, 0.34, 0.34), Vector3(way * 0.9, 2.42, 0), d.paint("0c0a06"))
	d.add(Vector3(0.05, 0.05, 0.62), Vector3(0, 2.7, 0.3), iron) # the arm with the lantern
	d.add(Vector3(0.06, 0.5, 0.06), Vector3(0, 2.55, 0), iron)
	d.add(Vector3(0.3, 0.3, 0.06), Vector3(0, 1.52, 0.1), d.paint("c8c4b4", 0.1, "worn")) # how much air there is
	d.add(Vector3(0.09, 0.05, 0.02), Vector3(-0.08, 1.44, 0.135), red)
	d.add(Vector3(0.34, 0.34, 0.03), Vector3(0, 1.52, 0.08), iron)
	Arena.batch(horn, d.boxes)
	needle = Node3D.new()
	needle.position = Vector3(0, 1.47, 0.14)
	needle.add_child(Arena.mesh_box(Vector3(0.016, 0.15, 0.012), Arena.matte(Color("101010")), Vector3(0, 0.06, 0)))
	horn.add_child(needle)
	chain = Node3D.new()
	chain.position = Vector3(0.2, 2.3, 0.16)
	var links := Arena.Dressing.new({}, 1)
	for k in 9:
		links.add(Vector3(0.035, 0.08, 0.018) if k % 2 else Vector3(0.018, 0.08, 0.035), Vector3(0, -0.05 - k * 0.07, 0), links.paint("8d9297", 0.8, "steel"))
	links.add(Vector3(0.05, 0.05, 0.2), Vector3(0, -0.7, 0), links.paint("5a3a20"))
	Arena.batch(chain, links.boxes)
	horn.add_child(chain)
	lantern = Node3D.new()
	lantern.position = Vector3(0, 2.68, 0.56)
	var case := Arena.Dressing.new({}, 1)
	case.add(Vector3(0.03, 0.16, 0.03), Vector3(0, -0.08, 0), iron)
	case.add(Vector3(0.22, 0.05, 0.22), Vector3(0, -0.18, 0), iron)
	case.add(Vector3(0.22, 0.05, 0.22), Vector3(0, -0.44, 0), iron)
	Arena.batch(lantern, case.boxes)
	lantern.add_child(Arena.mesh_box(Vector3(0.15, 0.2, 0.15), Arena.glow(Color("ff3a18"), 4.0), Vector3(0, -0.31, 0)))
	Arena.shadeless(lantern)
	horn.add_child(lantern)
	lamp = Arena.lamp_of(Color("ff4020"), 7.0, 1.6, Vector3(0, 2.3, 0.7))
	lamp.add_to_group("bare")
	horn.add_child(lamp)
	Arena.hard(horn, [[Vector3(0, 0.65, 0), Vector3(0.5, 1.3, 0.5)], [Vector3(0, 2.0, 0), Vector3(0.2, 1.4, 0.2)], [Vector3(0, 2.42, 0), Vector3(1.8, 0.3, 0.3)]])

# --- What the player does ---

func line() -> String:
	return "FEED THE NIGHT TRAIN  %d OF %d" % [mini(eaten, MANY), MANY]

func share() -> float:
	return clampf(float(eaten) / MANY, 0, 1)

func on_way() -> bool:
	return arena.train != null and arena.train.t < INF

func can_call() -> bool:
	return arena.train != null and not on_way() and rested <= 0

func at_horn() -> bool:
	return is_at(to_global(horn_at), 1.9, 0.4)

func prompt() -> String:
	if can_call() and is_at(to_global(signal_at), 1.9, 0.4):
		return "[F] CALL THE NIGHT TRAIN"
	return "[F] BLOW THE HORN" if at_horn() and (air > 0.12 or using and air > 0) else ""

func use() -> void:
	if not at_horn():
		using = false
		acts(["pulls"])

func does(v: Array) -> void:
	if v == ["pulls"] and can_call():
		arena.train.comes(1 if randf() < 0.5 else -1, -EARLY)
	elif v == ["blows"] and air > 0:
		blows = 0.35

func next_place() -> Variant:
	if can_call():
		return [to_global(signal_at) + Vector3.UP * 2.9, "SIGNAL", 2.5]
	if on_way() and arena.train.t < 0 and air > 0.3:
		return [to_global(horn_at) + Vector3.UP * 2.9, "HORN", 2.5]
	return null

# --- Every step ---

func runs(delta: float) -> void:
	if holds_on() and at_horn() and Engine.get_physics_frames() % 6 == 0:
		acts(["blows"])
	if rested == RESTS and leads() and arena.train and not on_way(): # the train has just gone
		arena.train.rests = randf_range(UNASKED[0], UNASKED[1])
	rested = RESTS if on_way() else rested - delta
	air = clampf(air - delta / AIR if blows > 0 else air + delta / FILLS, 0, 1)
	moves(delta)
	if not arena.train:
		return
	counts()
	if leads() and eaten >= MANY and arena.train.t > arena.train.gone() * 0.8: # the train goes through the whole crowd first
		finish()

# Each enemy that the train meets with the front.
func counts() -> void:
	var now: int = arena.train.taken
	if now > had:
		if leads():
			eaten += now - had
		took += now - had
		arena.play("turn_page", post.global_position + Vector3.UP * 2, 0.8, 6)
		arena.play("ding", post.global_position + Vector3.UP * 2, 1.2, -2)
	had = now
	if took and not on_way():
		if took > 1 and not done:
			arena.hud.announce("%d ENEMIES UNDER THE TRAIN" % took)
		took = 0

func moves(delta: float) -> void:
	blows -= delta
	var train: Node3D = arena.train
	var comes: bool = on_way() and train.t < train.gone()
	# The lever goes down with a jerk, and the arm of the signal follows through the wire
	var was := pulled
	pulled = move_toward(pulled, float(comes), delta * (3.2 if comes else 0.7))
	lever.rotation.x = lerpf(-0.45, 0.6, smoothstep(0, 1, pulled))
	arm.rotation.z = lerpf(0.0, 0.85, smoothstep(0.3, 1.0, pulled)) + 0.1 * sin(pulled * 20) * (1 - pulled) * pulled
	if was == 0 and pulled > 0:
		arena.play("brake_seats", post.global_position + Vector3.UP, 0.9, 3)
		arena.play("rail_gate", post.global_position + Vector3.UP * 3, 1.3)
	for k in 2:
		var on := (pulled > 0.6) == (k == 1)
		lights[k].material_override = Arena.glow(Color(["ff2010", "30ff70"][k]), 7.0) if on else dim(k)
	writes()
	# The horn
	needle.rotation.z = lerpf(1.1, -1.1, air)
	chain.position.y = move_toward(chain.position.y, 2.12 if blows > 0 else 2.3, delta * 2)
	var swings := 0.5 if blows > 0 else 0.1
	lantern.rotation = Vector3(sin(clock * 2.1) * 0.06, 0, sin(clock * (7.0 if blows > 0 else 1.7)) * swings * 0.5)
	lamp.light_energy = 1.6 if blows <= 0 else 3.0 + 1.5 * sin(clock * 19)
	if blows > 0:
		blares()

func blares() -> void:
	if Engine.get_physics_frames() % 30 == 0:
		lures(Vector3(to_global(horn_at).x, global_position.y, train_z()), HEARD, 1.5, ALONG)
	if Engine.get_physics_frames() % 54 == 0 or not arena.get_tree().get_nodes_in_group("playing_yard_horn"):
		arena.play("yard_horn", to_global(horn_at) + Vector3.UP * 2.4, 0.72, 6)
	if Engine.get_physics_frames() % 5 == 0:
		arena.only_here(func() -> void:
			for way: float in [-1, 1]:
				var steam = arena.burst(to_global(horn_at) + Vector3(way, 2.42, 0), Color("b8b4ac"), 3, 0.08)
				steam.smoke = true
				steam.direction = Vector3(way, 0.15, 0)
				steam.spread = 16
				steam.fastest = 4.5
				steam.damping = 2.5
				steam.gravity = 0.3
				steam.life = 0.7)
	arena.player.rattle(0.22 * clampf(1.3 - to_global(horn_at).distance_to(arena.player.position) / 7, 0, 1))

func train_z() -> float:
	return arena.train.global_position.z if arena.train else to_global(horn_at).z - side * 2

func writes() -> void:
	var left := maxi(MANY - eaten, 0)
	var secs := ceili(-arena.train.t) if on_way() and arena.train.t < 0 else -1
	var text := "TRAIN IS FULL\nNO SERVICE" if last == "through" or old else "LAST TRAIN\n00:%02d" % secs if last and secs >= 0 else "LAST TRAIN" if last else "%d MISSING\nTRAIN IN 00:%02d" % [left, secs] if secs >= 0 else "%d MISSING\nSTAND BACK" % left if on_way() else "%d MISSING\nNO TRAIN CALLED" % left
	if text != wrote:
		wrote = text
		board.text = text

# --- The end: the last train ---

func ends() -> void:
	eaten = MANY
	arena.hud.announce("THE LAST TRAIN TAKES EVERY PASSENGER")
	arena.play("blowoff", to_global(horn_at) + Vector3.UP * 2, 0.9, 5)
	arena.player.rattle(0.8)
	if leads():
		brings(CROWD)

func after(delta: float) -> void:
	moves(delta)
	counts()
	if not arena.train or last == "through":
		return
	blows = 0.5 # the horn sticks
	var train: Node3D = arena.train
	if not last:
		if leads() and since > 1 and (not on_way() or train.t > train.gone() + 2.5):
			if on_way():
				train.ends()
			train.comes(-train.way, -11.5)
			tells("show", [])
			last = "comes"
		return
	if train.t > -1.5 and train.t < train.gone() + 0.5:
		burns(train)
	elif train.t > train.gone() + 0.5 or not on_way():
		last = "through"
		since = 0.0
		longest = 3.0
		arena.hud.announce("THE NIGHT TRAIN IS FULL")

func hears(_v: Array) -> void:
	last = last if last else "comes"

# Fire along the whole train, and sparks at the wheels.
func burns(train: Node3D) -> void:
	arena.only_here(func() -> void:
		for k in 3:
			var back := randf() * minf(arena.train.Look.LONG, maxf((train.t + 1.5) * train.FAST, 1))
			var x: float = train.nose() - train.way * back
			if x < train.from - 20 or x > train.to + 20:
				continue
			var fire = arena.burst(Vector3(x, global_position.y + randf_range(1.5, 3.7), train.global_position.z + randf_range(-1.5, 1.5)), Color("ff8a30"), 26, 0.16)
			fire.direction = Vector3(-train.way * 0.3, 1, 0)
			fire.spread = 35
			fire.slowest = 1.5
			fire.fastest = 6
			fire.gravity = 2.0
			fire.burns = true
			fire.shine = 4
			fire.life = 0.9)
	if Engine.get_physics_frames() % 10 == 0:
		arena.play("inferno", train.global_position + Vector3(clampf(train.nose(), train.from, train.to), 2, 0), 1.1, 2)
	arena.bits.flare(Vector3(clampf(train.nose() - train.way * 3, train.from, train.to), global_position.y + 2.5, train.global_position.z), Color("ff8030"), 5.0, 0.2, 0.15)
	arena.player.rattle(0.5)

func shown() -> bool:
	return last == "through" and since > 2.0

# --- Friends ---

func about() -> Array:
	return [eaten, air, blows > 0]

func catch_up(v: Array) -> void:
	if arena.Coop.fits(v, [TYPE_INT, TYPE_FLOAT, TYPE_BOOL]):
		eaten = clampi(v[0], 0, 99)
		air = clampf(v[1], 0, 1)
		blows = 0.5 if v[2] and air > 0 else blows

func is_over() -> void:
	last = "through"
	eaten = MANY
	board.text = "TRAIN IS FULL\nNO SERVICE"
	lamp.hide()
