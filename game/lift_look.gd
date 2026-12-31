extends RefCounted
# What the lift (lift.gd) is made of. Everything is measured from the middle of the deck: x along the tower's wall, y up, z away from the tower. The deck reaches 5 metres to each side and 4 to
# the front and to the wall, and the wall of the tower stands 1.3 metres behind the deck.

const Arena := preload("res://game/arena.gd")
const Train := preload("res://game/train_look.gd")
const Paint := preload("res://game/paint.gd")
const X := 5.0
const Z := 4.0
const TALL := 4.4
const POSTS: Array[Vector3] = [Vector3(-4.85, 0, 3.85), Vector3(4.85, 0, 3.85), Vector3(-4.85, 0, -3.85), Vector3(4.85, 0, -3.85)]
const SECTION := 1.5 # metres from one rung of a mast to the next
const LONG := 45.0 # metres of mast above and below the deck
const PLATE := 2.0 # how long the plate is before lift.gd stretches the plate
const WEIGHT_RUNS := Vector3(-7.4, 0, 0.5)
const WINDOW := Vector2(1.5, 1.9)
const APART := 2.4 # from one window to the next
const HALF := 11.0 # half as wide as a storey

static var steel: Paint = Train.steel
static var rust: Paint = Train.rust
static var black: Paint = Train.black
static var yellow: Paint = Paint.thing("steel", Color("a87c1e"), 0.2, 0.7)

static func at(where: Vector3, size: Vector3, mat: Material, turned := Basis()) -> Array:
	return [Transform3D(turned, where), size, mat]

# Two masts of angle steel that the lift climbs, one at each end of the wall side. The rungs repeat, so lift.gd only ever moves the masts by one section.
static func masts(turned: Basis) -> Node3D:
	var root := Node3D.new()
	root.basis = turned
	var all := []
	for side: float in [-1, 1]:
		var c := Vector3(side * 5.75, 0, -4.65)
		for x: float in [-0.35, 0.35]:
			for z: float in [-0.3, 0.3]:
				all.append(at(c + Vector3(x, 0, z), Vector3(0.09, LONG * 2, 0.09), rust))
		all.append(at(c + Vector3(-side * 0.35, 0, 0), Vector3(0.05, LONG * 2, 0.16), black)) # the rack
		for k in int(LONG * 2 / SECTION):
			var y := (k + 0.5) * SECTION - LONG
			for z: float in [-0.3, 0.3]:
				all.append(at(c + Vector3(0, y, z), Vector3(0.7, 0.06, 0.05), steel))
				all.append(at(c + Vector3(0, y + SECTION / 2, z), Vector3(1.6, 0.045, 0.04), rust, Basis(Vector3.BACK, 1.12 * (1 if k % 2 else -1))))
			for x: float in [-0.35, 0.35]:
				all.append(at(c + Vector3(x, y, 0), Vector3(0.05, 0.06, 0.6), steel))
	for z: float in [-4.65, 0.5]: # the head of the frame, with the wheels that the cables run over
		all.append(at(Vector3(-0.8, LONG + 0.2, z), Vector3(14.6, 0.4, 0.4), rust))
	for x: float in [-7.6, -5.75, -0.6, 0.6, 5.75]:
		all.append(at(Vector3(x, LONG + 0.25, -2.0), Vector3(0.3, 0.36, 5.8), steel))
	for x: float in [-7.4, -0.5, 0.5]:
		for k in 2:
			all.append(at(Vector3(x, LONG + 0.5, 0.2), Vector3(0.2, 1.0, 1.0), black, Basis(Vector3.RIGHT, k * PI / 4)))
	Arena.batch(root, all)
	Arena.shadeless(root)
	return root

# Cables one metre long, which lift.gd stretches up to the head of the frame.
static func ropes(aside: Array) -> Node3D:
	var root := Node3D.new()
	root.name = "ropes"
	for x: float in aside:
		root.add_child(Arena.mesh_box(Vector3(0.06, 1, 0.06), black, Vector3(x, 0.5, 0)))
	Arena.shadeless(root)
	return root

# What moves with the player: girders under the deck, railings on three sides, four posts with a frame, the cables, and under the deck a chain with a hook.
static func cage() -> Array:
	var all := []
	for z: float in [-3.6, 0.0, 3.6]:
		all.append(at(Vector3(0, -0.72, z), Vector3(X * 2 + 0.4, 0.44, 0.24), rust))
	for x: float in [-4.6, 0.0, 4.6]:
		all.append(at(Vector3(x, -0.95, 0), Vector3(0.24, 0.3, Z * 2 + 0.4), steel))
	for k in 20: # stripes round the edge
		var x := (k - 9.5) * 0.53
		all.append(at(Vector3(x, -0.25, Z + 0.16), Vector3(0.53, 0.5, 0.3), yellow if k % 2 else black))
	for side: float in [-1, 1]:
		for k in 16:
			all.append(at(Vector3(side * (X + 0.16), -0.25, (k - 7.5) * 0.53), Vector3(0.3, 0.5, 0.53), yellow if k % 2 else black))
		for y: float in [0.62, 1.08]:
			all.append(at(Vector3(side * (X + 0.13), y, 0), Vector3(0.06, 0.06, Z * 2), steel))
		for k in 5:
			all.append(at(Vector3(side * (X + 0.13), 0.68, (k - 2) * 1.9), Vector3(0.07, 0.86, 0.07), steel))
		all.append(at(Vector3(side * (X + 0.13), 0.14, 0), Vector3(0.1, 0.28, Z * 2 + 0.4), yellow))
		for y: float in [0.62, 1.08]: # beside the way in
			all.append(at(Vector3(side * 4.0, y, -Z - 0.13), Vector3(2.0, 0.06, 0.06), steel))
		all.append(at(Vector3(side * 4.0, 0.14, -Z - 0.13), Vector3(2.0, 0.28, 0.1), yellow))
		all.append(at(Vector3(side * 5.3, 0.2, -4.5), Vector3(0.6, 1.0, 0.7), black)) # the shoes that hold the masts
		all.append(at(Vector3(side * 5.3, 3.9, -4.5), Vector3(0.6, 0.7, 0.7), black))
	for y: float in [0.62, 1.08]:
		all.append(at(Vector3(0, y, Z + 0.13), Vector3(X * 2, 0.06, 0.06), steel))
	for k in 6:
		all.append(at(Vector3((k - 2.5) * 1.9, 0.68, Z + 0.13), Vector3(0.07, 0.86, 0.07), steel))
	all.append(at(Vector3(0, 0.14, Z + 0.13), Vector3(X * 2 + 0.4, 0.28, 0.1), yellow))
	for post in POSTS:
		all.append(at(post + Vector3.UP * TALL / 2, Vector3(0.2, TALL, 0.2), rust))
		all.append(at(post + Vector3.UP * 0.12, Vector3(0.4, 0.24, 0.4), black))
	for z: float in [-3.85, 3.85]:
		all.append(at(Vector3(0, TALL, z), Vector3(X * 2 + 0.1, 0.26, 0.22), rust))
	for x: float in [-4.85, -1.2, 1.2, 4.85]:
		all.append(at(Vector3(x, TALL + 0.05, 0), Vector3(0.22, 0.26, Z * 2 - 0.1), steel))
	all.append(at(Vector3(0, TALL + 0.35, 0), Vector3(2.7, 0.4, 0.5), black))
	all.append(at(Vector3(0, TALL - 0.3, 0), Vector3(0.05, 0.5, 0.05), black))
	all.append(at(Vector3(0, TALL - 0.62, 0), Vector3(0.7, 0.12, 0.7), black))
	all.append(at(Vector3(0, TALL - 0.72, 0), Vector3(0.44, 0.1, 0.44), Arena.glow(Color("ffd890"), 5)))
	for k in 12: # the chain, and the hook that has saved some
		all.append(at(Vector3(2.4, -1.2 - k * 0.24, 2.6), Vector3(0.05, 0.26, 0.11) if k % 2 else Vector3(0.11, 0.26, 0.05), rust))
	all.append(at(Vector3(2.4, -4.2, 2.6), Vector3(0.12, 0.5, 0.12), black))
	all.append(at(Vector3(2.55, -4.45, 2.6), Vector3(0.42, 0.12, 0.12), black))
	all.append(at(Vector3(2.74, -4.3, 2.6), Vector3(0.1, 0.3, 0.12), black))
	return all

# The motor in a corner of the deck, with the lever, and a row of ten lamps that says how much stands on the deck: green, then yellow, then red.
class Gear extends Node3D:
	var lamps: Array[MeshInstance3D] = []
	var wheel := Node3D.new()
	var handle := Node3D.new()
	var lit := -1
	var steel: Material
	var black: Material

	func _init(all: Array, steel_: Material, black_: Material) -> void:
		steel = steel_
		black = black_
		name = "gear"
		position = Vector3(3.95, 0, 3.1)
		Arena.batch(self, all)
		for k in 10:
			var lamp := Arena.mesh_box(Vector3(0.12, 0.2, 0.05), black, Vector3((k - 4.5) * 0.165, 1.95, 0.35))
			lamps.append(lamp)
			add_child(lamp)
		wheel.position = Vector3(-0.72, 0.6, 0)
		for k in 3:
			var spoke := Arena.mesh_box(Vector3(0.08, 0.86, 0.14), steel)
			spoke.rotation.x = k * PI / 3
			wheel.add_child(spoke)
		add_child(wheel)
		handle.position = Vector3(-0.62, 1.3, -0.42)
		handle.add_child(Arena.mesh_box(Vector3(0.06, 0.6, 0.06), steel, Vector3(0, 0.3, 0)))
		handle.add_child(Arena.mesh_box(Vector3(0.13, 0.13, 0.13), Arena.glow(Color("ff3a1c"), 2.5), Vector3(0, 0.62, 0)))
		handle.rotation.x = 0.6
		add_child(handle)
		Arena.shadeless(wheel)

	# load: 0 while the lift waits. pace: 0-1.
	func shows(delta: float, load: float, full: float, pace: float) -> void:
		wheel.rotation.x += pace * delta * 14
		handle.rotation.x = lerpf(handle.rotation.x, 0.6 if load <= 0 else -0.7, 1 - exp(-delta * 6))
		var now := clampi(ceili((load - 1) / (full - 1) * 10) if load > 0 else 0, 1 if load > 0 else 0, 10)
		if now == lit:
			return
		lit = now
		for k in lamps.size():
			lamps[k].material_override = Arena.glow(Color("38ff6a") if k < 4 else Color("ffc030") if k < 7 else Color("ff2a18"), 5) if k < now else black

static func motor() -> Gear:
	var all := [at(Vector3(0, 0.55, 0), Vector3(1.3, 0.9, 0.8), rust), at(Vector3(0, 0.08, 0), Vector3(1.5, 0.16, 1.0), black), at(Vector3(0.35, 1.1, 0), Vector3(0.5, 0.3, 0.6), black),
		at(Vector3(0, 1.32, 0), Vector3(0.16, 0.5, 0.16), black), at(Vector3(-0.62, 1.0, -0.42), Vector3(0.12, 0.7, 0.1), steel), at(Vector3(0, 1.95, 0.42), Vector3(1.8, 0.4, 0.1), black),
		at(Vector3(-0.8, 1.0, 0.42), Vector3(0.08, 2.0, 0.08), steel), at(Vector3(0.8, 1.0, 0.42), Vector3(0.08, 2.0, 0.08), steel)]
	for k in 5: # fins
		all.append(at(Vector3((k - 2) * 0.22 - 0.1, 0.55, -0.43), Vector3(0.05, 0.7, 0.08), steel))
	return Gear.new(all, steel, black)

# From the deck to the floor, 2 metres long before lift.gd stretches the plate.
static func plate() -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(0, 0, -Z)
	var all := [at(Vector3(0, -0.04, -PLATE / 2), Vector3(5.9, 0.07, PLATE), steel)]
	for side: float in [-1, 1]:
		all.append(at(Vector3(side * 2.95, 0.03, -PLATE / 2), Vector3(0.12, 0.14, PLATE), yellow))
	for k in 7:
		all.append(at(Vector3((k - 3) * 0.85, 0.005, -PLATE / 2), Vector3(0.06, 0.03, PLATE * 0.96), black))
	Arena.batch(root, all)
	Arena.shadeless(root)
	return root

static func counterweight() -> Node3D:
	var root := Node3D.new()
	var all := [at(Vector3(0, 1.5, 0), Vector3(1.6, 3.0, 2.4), black), at(Vector3(0, 3.2, 0), Vector3(0.4, 0.4, 1.0), rust)]
	for k in 4:
		all.append(at(Vector3(0, 0.4 + k * 0.74, 0), Vector3(1.66, 0.2, 2.46), yellow))
	Arena.batch(root, all)
	Arena.shadeless(root)
	var rope := ropes([0.0])
	rope.position.y = 3.3
	root.add_child(rope)
	return root

# The railing that closes the floor at the top once the lift is gone.
static func barrier() -> Node3D:
	var root := Node3D.new()
	var all := [at(Vector3(0, 0.14, 0), Vector3(6, 0.28, 0.2), yellow)]
	for y: float in [0.62, 1.08]:
		all.append(at(Vector3(0, y, 0), Vector3(6, 0.07, 0.07), steel))
	for k in 5:
		all.append(at(Vector3((k - 2) * 1.45, 0.68, 0), Vector3(0.09, 0.86, 0.09), steel))
	Arena.batch(root, all)
	return root

# The stairs up, which break as soon as the stairs are there (lift.gd): the flight still climbs over half way, gets narrower where pieces are gone, and ends in the air with bent bars out of the torn
# end. The upper half comes down (`stood`, `fell`) and lies crooked behind that. The three children are `flight`, `upper` and `rubble`. Measured on the floor: the well is 4 metres wide around x 30, and the flight went from z 10 up to z 22.
const LUMPS := [[Vector3(30, 0.35, 11.2), Vector3(4, 0.7, 2.4)], [Vector3(30, 1.1, 13.4), Vector3(4, 2.2, 2.0)], [Vector3(29.4, 2.9, 15.7), Vector3(2.8, 1.3, 2.8)], [Vector3(29.9, 0.6, 19.4), Vector3(3.8, 1.2, 4.6)]] # what stops a bullet: middle and size
const WIDTHS := [4.0, 3.7, 4.0, 4.0, 3.6, 4.0, 3.8, 3.3, 3.5, 2.6, 2.9, 1.7] # of the steps that still stand
static func stairs(arena: Node3D) -> Node3D:
	var rng := Arena.seeded(14)
	var root := Node3D.new()
	var stone: Material = arena.stone
	var torn: Material = Arena.matte(Color("3c3f3a"))
	var all := []
	var run := 12.0 / Arena.STEPS
	var rise := Arena.FLOOR_H / Arena.STEPS
	for i in WIDTHS.size():
		var wide: float = WIDTHS[i]
		var c := Vector3(28 + wide / 2, (i + 0.5) * rise, 10 + (i + 0.5) * run)
		var thick := minf(c.y - Arena.STEP_H, 0.75) # the first steps lie on the floor, and further up the flight hangs free
		all.append(at(c - Vector3.UP * Arena.STEP_H / 2, Vector3(wide, Arena.STEP_H, run), stone))
		if thick > 0:
			all.append(at(c - Vector3.UP * (Arena.STEP_H + thick / 2), Vector3(wide - 0.2, thick, run), torn))
		all.append(at(c + Vector3(0, -0.01, -run / 2), Vector3(wide + 0.01, 0.05, 0.06), arena.amber if i not in [1, 4, 8, 10] else black))
		for k in 3 if wide < 4 else 1: # crumbled at the side where a piece is gone
			all.append(at(Vector3(28 + wide + rng.randf_range(-0.1, 0.2), c.y - rng.randf_range(0.1, 0.5), c.z + rng.randf_range(-0.3, 0.3)), Vector3.ONE * rng.randf_range(0.15, 0.36), [stone, torn][k % 2], Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * 1.4)))
	for x: float in [28.5, 31.0]: # what holds the flight up
		all.append(at(Vector3(x, 0.95, 14.2), Vector3(0.5, 1.9, 0.5), torn, Basis(Vector3.RIGHT, 0.04)))
	for k in 9: # bars out of the torn end, up to where the flight went on
		var bends := Basis(Vector3.RIGHT, rng.randf_range(0.6, 1.3)) * Basis(Vector3.BACK, rng.randf_range(-0.6, 0.6))
		var from := Vector3(28.2 + k * 0.3, 3.2 - maxf(k - 4, 0) * 0.16, 17.1 - maxf(k - 4, 0) * 0.32)
		all.append(at(from + bends.y * 0.5, Vector3(0.05, rng.randf_range(0.9, 1.7), 0.05), rust, bends))
	var upper := [[Transform3D(Basis(), Vector3(0, -0.22, 0)), Vector3(3.5, 0.4, 4.6), torn]]
	for i in 7:
		var gone := i in [1, 4]
		upper.append([Transform3D(Basis(Vector3.RIGHT, 0.46), Vector3(-0.7 if gone else 0.0, 0.08, (i - 3) * run)), Vector3(3.5 if not gone else 2.0, 0.13, run * 0.92), stone])
		if not gone:
			upper.append([Transform3D(Basis(Vector3.RIGHT, 0.46), Vector3(0, 0.15, (i - 3) * run - 0.24)), Vector3(3.51, 0.04, 0.05), arena.amber if i == 2 else black])
	for k in 6:
		upper.append([Transform3D(Basis(Vector3.RIGHT, 1.35 + k * 0.1), Vector3(-1.4 + k * 0.55, -0.15, -2.6)), Vector3(0.05, 0.9, 0.05), rust])
	var rubble := []
	for k in 30: # rubble under the torn end and around the fallen half
		var size := rng.randf_range(0.12, 0.55)
		var where := Vector2(rng.randf_range(28.3, 31.7), rng.randf_range(15.6, 18.0)) if k < 14 else Vector2([28.1, 31.9][k % 2] + rng.randf_range(-0.2, 0.2), rng.randf_range(12.0, 21.8))
		rubble.append(at(Vector3(where.x, size * 0.3, where.y), Vector3(size, size * 0.8, size * rng.randf_range(0.7, 1.3)), [stone, torn][k % 2], Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5)))))
	for part: Array in [["flight", all], ["upper", upper], ["rubble", rubble]]:
		var node := Node3D.new()
		node.name = part[0]
		root.add_child(node)
		Arena.batch(node, part[1])
	root.get_node("upper").transform = fell()
	return root

# Where the upper half is before the stairs break, and where the upper half lies then.
static func stood() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -0.4636), Vector3(30, 4.75, 19.6))

static func fell() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.16) * Basis(Vector3.BACK, 0.2) * Basis(Vector3.RIGHT, 0.2), Vector3(29.9, 0.72, 19.6))

# One storey of the tower: a wall with windows and lit rooms behind the windows. y: 0 is the storey's floor, z: 0 the front of the wall. Behind the five windows before the deck lift.gd puts real
# enemies, two deep. Returns {node, windows: [{at, x, pane, kinds, looks}]}.
static func storey(arena: Node3D, k: int, seed: int) -> Dictionary:
	var rng := Arena.seeded(seed)
	var root := Node3D.new()
	var look: Dictionary = Arena.Floors.shuffled(Arena.Floors.THEMES.duplicate(), "%d storeys" % arena.tower_seed)[k]
	var stone: Paint = Paint.wall("brick" if k % 2 else "rock", Color(look.stone).lightened(0.04 * (k % 3)), 0.0, {still = 0.0})
	var trim: Material = Arena.matte(Color(look.stone).darkened(0.35))
	var wood: Material = Arena.matte(Color("4a3626"))
	var tall := Arena.FLOOR_H
	var sill := 0.8
	var all := [at(Vector3(0, -0.25, -6), Vector3(HALF * 2, 0.5, 11.9), trim), at(Vector3(0, tall - 0.55, -6), Vector3(HALF * 2, 0.1, 11.8), trim), at(Vector3(0, tall - 0.2, 0.1), Vector3(HALF * 2 + 0.4, 0.34, 0.5), trim),
		at(Vector3(0, sill / 2 - 0.1, -0.15), Vector3(HALF * 2, sill + 0.2, 0.3), stone), at(Vector3(0, (sill + WINDOW.y + tall) / 2, -0.15), Vector3(HALF * 2, tall - sill - WINDOW.y, 0.3), stone)]
	for side: float in [-1, 1]:
		all.append(at(Vector3(side * (HALF - 0.15), tall / 2, -6), Vector3(0.3, tall, 11.9), stone))
	var windows: Array[Dictionary] = []
	var glass: Material = Arena.Dressing.new({}, 0).glass("a8d8c0", 0.13)
	var many := 9
	for i in many:
		var x := (i - (many - 1) / 2.0) * APART
		var opens := absf(x) < 5.0
		all.append(at(Vector3(x, sill - 0.05, 0.12), Vector3(WINDOW.x + 0.3, 0.14, 0.4), trim))
		all.append(at(Vector3(x, sill + WINDOW.y + 0.06, 0.08), Vector3(WINDOW.x + 0.3, 0.16, 0.3), trim))
		var wide := APART - WINDOW.x
		all.append(at(Vector3(x + APART / 2, sill + WINDOW.y / 2, -0.15), Vector3(wide, WINDOW.y, 0.3), stone))
		if i == 0:
			all.append(at(Vector3(x - APART / 2, sill + WINDOW.y / 2, -0.15), Vector3(wide, WINDOW.y, 0.3), stone))
		if not opens: # boards
			for b in 3:
				all.append(at(Vector3(x, sill + 0.35 + b * 0.6, 0.02), Vector3(WINDOW.x + 0.2, 0.4, 0.06), arena.planks, Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12))))
			all.append(at(Vector3(x, sill + WINDOW.y / 2, -0.2), Vector3(WINDOW.x, WINDOW.y, 0.04), black))
			continue
		var pane := Node3D.new() # with a wooden cross, and all of that flies when an enemy jumps
		pane.position = Vector3(x, sill + WINDOW.y / 2, -0.1)
		pane.add_child(Arena.mesh_box(Vector3(WINDOW.x, WINDOW.y, 0.03), glass))
		pane.add_child(Arena.mesh_box(Vector3(0.07, WINDOW.y, 0.06), trim))
		pane.add_child(Arena.mesh_box(Vector3(WINDOW.x, 0.07, 0.06), trim, Vector3(0, 0.3, 0)))
		Arena.shadeless(pane)
		root.add_child(pane)
		windows.append({at = Vector3(x, sill + WINDOW.y / 2, 0), x = x, pane = pane, kinds = range(2).map(func(_n: int) -> String: return "runner" if rng.randf() < 0.3 else "spitter" if rng.randf() < 0.14 else "walker"),
			looks = range(2).map(func(_n: int) -> int: return rng.randi() % Arena.Bodies.LOOKS), hits = rng.randf() * 9})
	var paper: Material = Arena.Rift.Look.glowing(k % 5, 0.55) # the rooms: papered walls with a lamp on, as in the open storeys of the crack
	all.append(at(Vector3(0, 2.7, -4.6), Vector3(12.2, 5.4, 0.14), paper))
	all.append(at(Vector3(0, 0.02, -2.4), Vector3(12.0, 0.04, 4.3), Arena.Rift.Look.glowing(k % 5, 0.3)))
	for x: float in [-6.1, -2.4, 2.4, 6.1]:
		all.append(at(Vector3(x, 2.7, -2.5), Vector3(0.16, 5.4, 4.2), paper))
	for x: float in [-4.2, 0.0, 4.2]: # a lamp on a cord, and what stands along the back wall
		all.append(at(Vector3(x, 4.7, -2.6), Vector3(0.05, 1.5, 0.05), black))
		all.append(at(Vector3(x, 3.85, -2.6), Vector3(0.46, 0.24, 0.46), Arena.glow(Color("ffc880"), 2.6)))
		var stands := x + rng.randf_range(-0.6, 0.6)
		all.append(at(Vector3(stands, 1.0, -4.25), Vector3(1.3, 2.0, 0.5), wood))
		for b in 4:
			all.append(at(Vector3(stands - 0.45 + b * 0.3, 1.35 + b % 2 * 0.45, -3.98), Vector3(0.2, 0.3, 0.1), Arena.matte(Color(["7a3a2a", "3a5a6a", "8a7a4a"][(b + k) % 3]))))
		all.append(at(Vector3(stands + 1.25, 2.3, -4.5), Vector3(0.6, 0.8, 0.06), black)) # a picture on the wall
	for x: float in [-9.0, -3.0, 3.0, 9.0] if k == 1 else []: # over the open floor the first storey stands on legs
		for z: float in [-1.0, -11.0]:
			all.append(at(Vector3(x, -3.2, z), Vector3(0.6, 5.6, 0.6), rust))
	Arena.batch(root, all)
	Arena.shadeless(root)
	for x: float in [-3.4, 3.4]: # on the enemies' faces
		var lamp := Arena.lamp_of(Color("ffb870"), 6.5, 2.2, Vector3(x, 3.3, -1.7))
		lamp.add_to_group("bare")
		root.add_child(lamp)
	return {node = root, windows = windows}
