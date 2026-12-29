extends Node3D
# The gutted inside of the tower that the player falls through (freefall.gd): broken storeys, burning rooms, windows with zombies at home, cables. Nothing here
# falls. The player stays where the player is, and the tower goes up past the player: a stack of storeys, each one a few batches of boxes, and whatever storey
# has gone up out of sight comes in again at the bottom. At the end a roof comes up from far below instead of the next storey.
# Nothing here is solid: freefall.gd knows where the walls are.

const Arena := preload("res://game/arena.gd")
const Facade := preload("res://game/facade.gd")
const HALF := Vector2(13.0, 11.0) # metres from the middle to the walls
const PITCH := 6.0 # metres from storey to storey
const STACK := 18 # storeys
const BELOW := 66.0 # metres below the player where a storey comes in
const LID := 40.0 # metres over the player where the way out of the hole gets small
const BAY := 3.25
const LIGHTS := 8
const ROOMS := 4
const FIRE := Color("ff6a1c")
const STREAKS := 70 # dust and embers in one belt
const BELTS := 3

var arena: Node3D
var middle := Vector3.ZERO # where the broken floor was
var rng := RandomNumberGenerator.new()
var rings: Array[Node3D] = []
var lamps: Array[OmniLight3D] = []
var hot: Array = [] # for each storey: where a room burns
var belts: Array[Node3D] = []
var lid: Array[MeshInstance3D] = []
var roofed := false # the floor that broke was inside, so no sky shows through the hole
var abyss: MeshInstance3D
var roof := Node3D.new()
var boxes := []
var builder: Facade # the facade furnishes the rooms
var to_build := 0
var went := 0.0 # metres the tower has gone up
var ends := INF # and will have in the end
var turn := Basis() # the side that is being built: along, up, out into the shaft
var from := Vector3.ZERO

func _init(of: Node3D, at: Vector3, dice: int) -> void:
	arena = of
	middle = at
	rng.seed = dice
	position = at
	builder = Facade.new(arena, Vector3.ZERO, Vector3.ZERO, Vector3.BACK, Vector3.RIGHT, false, 0)
	builder.rng.seed = dice
	for i in STACK:
		var ring := Node3D.new()
		rings.append(ring)
		hot.append([])
		add_child(ring)
	for i in LIGHTS:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("ff8a3c")
		lamp.omni_range = 19.0
		lamp.omni_attenuation = 0.8
		lamp.light_specular = 0.2
		lamp.light_energy = 0.0
		lamp.add_to_group("bare") # throws no shadows (arena.gd): each lamp is past the player in a second
		add_child(lamp)
		lamps.append(lamp)
	add_child(roof)
	roof.hide()

func _exit_tree() -> void:
	if is_instance_valid(builder):
		builder.free()

# One wall of one storey at a time, so no frame is late. True once all is there.
func builds() -> bool:
	if to_build < STACK * 4:
		build(to_build / 4, to_build % 4)
		to_build += 1
	elif to_build == STACK * 4:
		close_up()
		to_build += 1
	return to_build > STACK * 4

# at: metres along the wall, up from the middle of the storey, out into the shaft.
func put(at: Vector3, size: Vector3, mat: Material, tilt := Basis()) -> void:
	boxes.append([Transform3D(turn * tilt, from + turn * at), size, mat])

func side_of(side: int) -> float: # how long the wall is
	return HALF.x * 2 if side < 2 else HALF.y * 2

func build(i: int, side: int) -> void:
	if side == 0:
		boxes = []
	turn = Basis(Vector3.UP, [0.0, PI, PI / 2, -PI / 2][side])
	from = -(turn.z * (HALF.y if side < 2 else HALF.x))
	var long := side_of(side)
	var bays := floori(long / BAY)
	var wide := long / bays
	var concrete := Arena.matte(Color("54504a"))
	var grey := Arena.matte(Color("6b665e"))
	var iron := Arena.matte(Color("5a3826"))
	for k in bays + 1: # a pillar between two bays
		put(Vector3(-long / 2 + k * wide, 0, -0.05), Vector3(0.46, PITCH, 0.7), concrete)
	for k in bays:
		var s := -long / 2 + (k + 0.5) * wide
		var deep := rng.randf_range(0.3, 1.5) if rng.randf() < 0.75 else rng.randf_range(1.8, 3.2) # what is left of the storey's floor
		var low := -PITCH / 2 + 0.25
		put(Vector3(s, low, deep / 2 - 0.2), Vector3(wide, 0.5, deep + 0.4), grey if k % 2 else concrete)
		for n in 3: # the broken edge
			put(Vector3(s + rng.randf_range(-0.45, 0.45) * wide, low + rng.randf_range(-0.1, 0.1), deep + 0.05), Vector3(rng.randf_range(0.3, 0.9), rng.randf_range(0.2, 0.42), rng.randf_range(0.3, 0.8)), concrete, Basis(Vector3.UP, rng.randf_range(-0.6, 0.6)))
		for n in rng.randi_range(1, 3): # bent steel sticks out
			put(Vector3(s + rng.randf_range(-1.4, 1.4), low, deep + 0.6), Vector3(0.05, 0.05, rng.randf_range(0.8, 1.7)), iron, Basis(Vector3.RIGHT, rng.randf_range(-0.7, 0.9)) * Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)))
		bay(i, s, wide, low + 0.25)
		if rng.randf() < 0.3: # a cable, a pipe or a torn length of duct hangs down
			var hangs := rng.randf_range(2.0, 5.5)
			put(Vector3(s + rng.randf_range(-1, 1), low - hangs / 2, deep * 0.8 + 0.3), Vector3(0.06, hangs, 0.06), Arena.matte(Color("17130f")), Basis(Vector3.BACK, rng.randf_range(-0.14, 0.14)))
	if side < 2: # a girder right across a corner
		if rng.randf() < 0.45:
			put(Vector3((long / 2 - 1.6) * (1 if rng.randf() < 0.5 else -1), rng.randf_range(-1, 1.5), 1.6), Vector3(5.4, 0.42, 0.42), iron, Basis(Vector3.UP, 0.78 * (1 if rng.randf() < 0.5 else -1)))
	if side == 3: # all four walls in one go, because every batch is drawn once for each kind of thing
		Arena.batch(rings[i], boxes)
		Arena.shadeless(rings[i])

# What is behind the broken wall between two pillars. foot: how high the storey's floor is.
func bay(i: int, s: float, wide: float, foot: float) -> void:
	var what := rng.randf()
	var high := PITCH - 0.5
	var y := foot + high / 2
	var stone := Arena.matte(Color(["6a4434", "57483c", "4f4a44"][rng.randi() % 3]))
	if what < 0.2: # still whole
		put(Vector3(s, y, -0.12), Vector3(wide, high, 0.3), stone)
		if rng.randf() < 0.5:
			put(Vector3(s + rng.randf_range(-0.8, 0.8), y, 0.08), Vector3(0.18, high, 0.18), Arena.matte(Color("6e3b20"))) # a pipe
		return
	if what < 0.42: # a window with a room that isn't broken yet, and zombies at home
		var opening := Facade.OPEN
		var up := foot + 1.2 + opening.y / 2
		var aside := (wide - opening.x) / 2
		for k: float in [-1.0, 1.0]:
			put(Vector3(s + k * (opening.x + aside) / 2, y, -0.06), Vector3(aside, high, 0.3), stone)
		put(Vector3(s, foot + 0.6, -0.06), Vector3(opening.x, 1.2, 0.3), stone)
		put(Vector3(s, up + opening.y / 2 + (foot + high - up - opening.y / 2) / 2, -0.06), Vector3(opening.x, foot + high - up - opening.y / 2, 0.3), stone)
		builder.turn = turn
		builder.boxes = []
		builder.rng.seed = 7 + rng.randi() % ROOMS # few different rooms: each colour that glows is one more thing to draw, and each room is there for a blink
		builder.furnish(from + turn * Vector3(s, up, -0.15))
		boxes.append_array(builder.boxes)
		return
	var burns := what < 0.84 # or a room without a wall: on fire, or black
	var deep := rng.randf_range(2.6, 4.0)
	var paper := Color(["a83c10", "c25a18"][rng.randi() % 2]) if burns else Color("1f1c1a")
	var back := Arena.glow(paper, 0.75) if burns else Arena.matte(paper)
	var sides := Arena.glow(paper.darkened(0.45), 0.4) if burns else Arena.matte(paper.darkened(0.3))
	put(Vector3(s, y, -deep), Vector3(wide, high, 0.1), back)
	for k: float in [-1.0, 1.0]:
		put(Vector3(s + k * (wide / 2 - 0.12), y, -deep / 2 - 0.2), Vector3(0.12, high, deep - 0.3), sides)
	put(Vector3(s, foot + high - 0.06, -deep / 2 - 0.2), Vector3(wide, 0.1, deep - 0.3), sides)
	put(Vector3(s, foot + 0.03, -deep / 2 - 0.2), Vector3(wide, 0.06, deep - 0.3), sides)
	for k in 2: # what is left of the wall at the bottom and at the sides
		put(Vector3(s + (k - 0.5) * wide * 0.66, foot + 0.3, -0.05), Vector3(wide * rng.randf_range(0.25, 0.45), rng.randf_range(0.4, 1.7), 0.3), stone)
	var dark := Arena.matte(Color("0d0908"))
	put(Vector3(s + rng.randf_range(-0.8, 0.8), foot + 0.4, -deep * 0.6), Vector3(rng.randf_range(0.6, 1.6), 0.8, 0.6), dark, Basis(Vector3.UP, rng.randf_range(-0.6, 0.6)))
	if burns:
		hot[i].append(from + turn * Vector3(s, y - 0.6, 0.9))
		for n in rng.randi_range(4, 7): # flames, white at the bottom
			var tall := rng.randf_range(0.5, 2.4)
			var at := Vector3(s + rng.randf_range(-0.42, 0.42) * wide, foot + tall / 2, -rng.randf_range(0.3, deep - 0.3))
			put(at, Vector3(tall * 0.32, tall, tall * 0.32), Arena.glow(Color("ff5a10"), 2.6), Basis(Vector3.UP, rng.randf() * 3))
			put(at + Vector3(0, -tall * 0.22, 0.05), Vector3(tall * 0.2, tall * 0.55, tall * 0.4), Arena.glow(Color("ffd070"), 4.0), Basis(Vector3.UP, rng.randf() * 3))
		if rng.randf() < 0.55: # a zombie stands in the fire and watches the player go by
			figure(Vector3(s + rng.randf_range(-0.7, 0.7), foot, -0.55), true)
	elif rng.randf() < 0.6:
		figure(Vector3(s + rng.randf_range(-0.7, 0.7), foot, -0.5), false)

# A zombie at the edge of a broken storey, with both arms out to the player. black: before a fire.
func figure(feet: Vector3, black: bool) -> void:
	var cloth := Arena.matte(Color("0e0a08" if black else "39403a"))
	var skin := Arena.matte(Color("1c120c" if black else "8a8a6a"))
	put(feet + Vector3(0, 0.45, 0), Vector3(0.36, 0.9, 0.22), cloth)
	put(feet + Vector3(0, 1.16, 0.06), Vector3(0.46, 0.62, 0.26), cloth, Basis(Vector3.RIGHT, 0.2))
	put(feet + Vector3(0, 1.62, 0.16), Vector3(0.25, 0.27, 0.25), skin)
	for k: float in [-1.0, 1.0]:
		put(feet + Vector3(k * 0.27, 1.32, 0.42), Vector3(0.12, 0.12, 0.72), skin, Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.1)))
		put(feet + Vector3(k * 0.06, 1.66, 0.29), Vector3(0.05, 0.035, 0.02), Arena.glow(Color("ffd890"), 4.0))

# What isn't a storey: dust and embers that race past, the dark at the bottom, the way out at the top, and the roof at the end.
func close_up() -> void:
	turn = Basis()
	from = Vector3.ZERO
	for i in BELTS:
		var belt := Node3D.new()
		boxes = []
		for k in STREAKS:
			var at := Vector3(rng.randf_range(-1, 1) * HALF.x, rng.randf_range(-15, 15), rng.randf_range(-1, 1) * HALF.y)
			if k % 3:
				put(at, Vector3(0.018, rng.randf_range(0.5, 1.6), 0.018), Arena.glow(Color("8d8577"), 0.12))
			else:
				put(at, Vector3(0.045, rng.randf_range(0.1, 0.5), 0.045), Arena.glow(FIRE, 3.5))
		Arena.batch(belt, boxes)
		add_child(belt)
		belts.append(belt)
	var black := Arena.glow(Color.BLACK, 0.0)
	for k in 2: # the fires far below light everything from underneath, and the night comes in from above
		var far := OmniLight3D.new()
		far.light_color = Color(["ff7a34", "7f9cc8"][k])
		far.light_energy = [5.0, 1.6][k]
		far.omni_range = [46.0, 44.0][k]
		far.omni_attenuation = 0.7
		far.light_specular = 0.1
		far.add_to_group("bare")
		add_child(far)
		far.position = Vector3(0, [-24.0, 24.0][k], 0)
	abyss = Arena.mesh_box(Vector3(HALF.x * 2 + 9, 0.1, HALF.y * 2 + 9), Arena.glow(Color("3a1608"), 0.8), Vector3(0, -BELOW + 1, 0))
	add_child(abyss)
	for i in 4:
		var flap := Arena.mesh_box(Vector3.ONE, black)
		flap.hide()
		add_child(flap)
		lid.append(flap)
	roofs()

# The roof of what the player falls into: gravel, skylights with light under the glass, vents, a tank, and red lamps at the corners.
func roofs() -> void:
	boxes = []
	var gravel := Arena.matte(Color("3f3d39"))
	for x in 7:
		for z in 6:
			put(Vector3((x - 3) * HALF.x * 2 / 7, -0.25, (z - 2.5) * HALF.y * 2 / 6), Vector3(HALF.x * 2 / 7, 0.5, HALF.y * 2 / 6), gravel if (x + z) % 2 else Arena.matte(Color("4a4741")))
	for k in 9: # tar over old leaks
		put(Vector3(rng.randf_range(-0.8, 0.8) * HALF.x, 0.01, rng.randf_range(-0.8, 0.8) * HALF.y), Vector3(rng.randf_range(1, 4), 0.03, rng.randf_range(0.4, 2)), Arena.matte(Color("191816")), Basis(Vector3.UP, rng.randf() * 3))
	for x: float in [-0.55, 0.0, 0.55]:
		for z: float in [-0.5, 0.5]:
			var at := Vector3(x * HALF.x, 0.2, z * HALF.y)
			put(at, Vector3(3.4, 0.5, 2.4), Arena.matte(Color("2c2a27")))
			put(at + Vector3(0, 0.26, 0), Vector3(3.0, 0.08, 2.0), Arena.glow(Color("ffb050"), 3.0))
			for k in 3:
				put(at + Vector3((k - 1) * 1.0, 0.32, 0), Vector3(0.1, 0.08, 2.1), Arena.matte(Color("2c2a27")))
	for k in 6:
		put(Vector3(rng.randf_range(-0.85, 0.85) * HALF.x, 0.5, [-0.05, 0.9, -0.9][k % 3] * HALF.y), Vector3(1.2, 1.0, 1.2), Arena.matte(Color("6c7073")))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			put(Vector3(x * (HALF.x - 0.8), 1.2, z * (HALF.y - 0.8)), Vector3(0.14, 2.4, 0.14), Arena.matte(Color("2c2a27")))
			put(Vector3(x * (HALF.x - 0.8), 2.5, z * (HALF.y - 0.8)), Vector3(0.8, 0.8, 0.8), Arena.glow(Color("ff2010"), 9.0))
	Arena.batch(roof, boxes)
	boxes = []

# up: metres the tower has gone up by now. left: metres until the roof is under the player's boots.
func shows(up: float, left: float) -> void:
	went = up
	var ground := -left
	var span := STACK * PITCH
	for i in STACK:
		var y := -PITCH / 2 - 0.4 - i * PITCH + up # the first storey begins right under the broken floor
		if y > span - BELOW:
			y = fposmod(y + BELOW, span) - BELOW
		rings[i].position.y = y
		rings[i].visible = y > ground - PITCH * 0.3 and y > -BELOW - PITCH
	for i in BELTS:
		belts[i].position.y = fposmod(up * 0.8 + i * 30.0, 90.0) - 45.0
	abyss.visible = ground < -BELOW
	roof.visible = ground >= -BELOW - 10
	roof.position.y = ground
	var top := up - 0.6 # how far up the hole is that everything fell through
	for i in 4:
		lid[i].visible = top > LID or roofed
		if lid[i].visible: # stays there and gets smaller, as if further and further away
			var open := HALF * LID / top if not roofed else Vector2.ZERO
			var high := minf(top + 4.6, LID)
			var long: float = HALF.x - open.x if i < 2 else HALF.y - open.y
			var way := 1.0 if i % 2 else -1.0
			lid[i].position = Vector3(way * (open.x + long / 2), high, 0) if i < 2 else Vector3(0, high, way * (open.y + long / 2))
			lid[i].scale = Vector3(long, 0.1, HALF.y * 2) if i < 2 else Vector3(HALF.x * 2, 0.1, long)
	light_up()

# The lamps are in the burning rooms nearest to the player, so the player goes through light and dark.
func light_up() -> void:
	var near := []
	for i in STACK:
		var y := rings[i].position.y
		if absf(y + 2) < 20 and rings[i].visible:
			for at: Vector3 in hot[i]:
				near.append([absf(y + at.y + 1), at + Vector3.UP * y])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in LIGHTS:
		lamps[i].visible = i < near.size()
		if i < near.size():
			lamps[i].position = near[i][1]
			lamps[i].light_energy = 7.0 * (1 - smoothstep(10.0, 19.0, near[i][0]))
