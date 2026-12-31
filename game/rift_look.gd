extends RefCounted
# What the player sees of THE CRACK (rift.gd), as boxes: the line that runs across the floor, the broken edges, the storeys below that lie open on both sides of the gap, the pipes and
# cables across, and the slabs that jam in the gap in the end.

const Arena := preload("res://game/arena.gd")
const Paint := preload("res://game/paint.gd")
const STOREYS := 8
const NEIGHBOURS := 8 # people who look up from the storeys below
const DEEP := 4.0 # metres from the gap to the back wall of a room
const WALLS := ["6f6a5c", "5c6a68", "7a6450", "6a5a62", "64705c"] # wallpaper, one for each flat
const LAMPS := ["ffb060", "ffd890", "a8d0ff", "ff8a40"] # and the light in the flats, one for each wallpaper

static var lit := {}

# Walls and floor of a flat with a lamp on: the walls glow a little, because a lamp for each flat would be far too many.
static func glowing(which: int, much: float) -> Material:
	if [which, much] not in lit:
		var m: Paint = Paint.thing("plaster", Color(WALLS[which]))
		m.emission = Color(LAMPS[which % 4])
		m.emission_energy_multiplier = much
		lit[[which, much]] = m
	return lit[[which, much]]

static func stone(dark := 1.0) -> Material:
	return Arena.matte(Color("5a564e") * dark)

# A box, from the edge of one side: how far beyond the edge, where along z, and how high.
static func put(all: Array, r, side: float, out: float, z: float, y: float, size: Vector3, mat: Material, turn := Vector3.ZERO) -> void:
	all.append([Transform3D(Basis.from_euler(turn), Vector3((r.x0 if side < 0 else r.x1) + side * out, y, z)), size, mat])

# Everything below the floor, hidden until the strip falls. of: the map of the floor.
static func storeys(r, of: Dictionary, dice: RandomNumberGenerator, b) -> void:
	var all := []
	var ends := [] # where the floor goes on beside the strip, for each side
	for side: float in [-1, 1]:
		var x: int = r.strip.position.x - 1 if side < 0 else r.strip.end.x
		var rows: Array = r.cells.map(func(c: Vector2i) -> int: return c.y).filter(func(y: int) -> bool: return of.get(Vector2i(x, y), " ") != " ")
		ends.append([rows.min() * Arena.CELL, (rows.max() + 1) * Arena.CELL])
		edge(all, r, side, 0.0, dice)
	for k in range(1, STOREYS + 1):
		for i in 2:
			if b.tired(): await b.go
			storey(all, r, -1.0 if i == 0 else 1.0, k, ends[i], dice)
	Arena.batch(r.below, all)
	var hangs := []
	for z: float in r.pipes:
		pipe(hangs, r, z)
	for m: Vector2 in r.mats:
		mat(hangs, r, m.x, m.y, dice)
	for k in 9:
		cable(hangs, r, dice.randf_range(r.from_z + 1, r.to_z - 1), -0.35 - 6.0 * (k % 4) - dice.randf_range(0, 0.6), dice)
	Arena.batch(r.below, hangs)
	for k in 12: # lamps where the player looks first, near the edge, so that the broken concrete is lit from below
		var side := -1.0 if k % 2 else 1.0
		var at := Vector3((r.x0 if side < 0 else r.x1) + side * 0.9, -2.4 - 6.0 * (k / 6), lerpf(r.from_z, r.to_z, (k % 6 / 2 + dice.randf_range(0.2, 0.8)) / 3))
		r.below.add_child(Arena.lamp_of(Color(LAMPS[k % 4]), 4.5, 9.0, at))

# One of the people of the storeys below, who stands at the open edge and looks up. Made while the floor cracks, because a body has to be in the world at once.
static func neighbour(r, k: int) -> void:
	var dice := Arena.seeded(hash([r.arena.tower_seed, r.number, "neighbour", k]))
	var side := -1.0 if k % 2 else 1.0
	var one: Node3D = r.arena.make_puppet("walker" if k % 3 else "runner", r.below)
	one.position = Vector3((r.x0 if side < 0 else r.x1) + side * dice.randf_range(0.5, 1.3), -Arena.FLOOR_H * (1 + k / 5), lerpf(r.from_z + 2, r.to_z - 2, (k + dice.randf()) / NEIGHBOURS))
	one.rotation.y = atan2(side, dice.randf_range(-0.6, 0.6))

# Broken concrete along an edge at that height, with bent steel.
static func edge(all: Array, r, side: float, y: float, dice: RandomNumberGenerator) -> void:
	var z: float = r.from_z
	while z < r.to_z:
		var long := dice.randf_range(0.25, 0.8)
		var turn := Vector3(dice.randf_range(-0.12, 0.12), dice.randf_range(-0.3, 0.3), dice.randf_range(-0.15, 0.15))
		var climbed: bool = r.mats.any(func(m: Vector2) -> bool: return m.x == side and absf(m.y - z - long / 2) < 1.0 + long / 2) # room for an enemy who climbs up there
		put(all, r, side, dice.randf_range(-0.24, 0.05) + 0.3 * float(climbed), z + long / 2, y - dice.randf_range(0.17, 0.32), Vector3(dice.randf_range(0.25, 0.6), dice.randf_range(0.2, 0.42), long), stone(dice.randf_range(0.6, 1.1)), turn)
		if dice.randf() < 0.5 and not climbed:
			var reach := dice.randf_range(0.5, 1.2)
			put(all, r, side, -reach / 2 + 0.1, z + 0.1, y - dice.randf_range(0.15, 0.38), Vector3(reach, 0.035, 0.035), Arena.matte(Color("6a4630")), Vector3(0, dice.randf_range(-0.3, 0.3), dice.randf_range(-0.5, 0.2)))
		z += long * 0.85

# One storey on one side: slab, back wall, walls between the flats, and what was in the flats.
static func storey(all: Array, r, side: float, k: int, along: Array, dice: RandomNumberGenerator) -> void:
	var top := -Arena.FLOOR_H * k # the floor of that storey
	var long: float = along[1] - along[0]
	var middle: float = (along[0] + along[1]) / 2
	put(all, r, side, DEEP / 2 + 0.1, middle, top - 0.25, Vector3(DEEP, 0.5, long), stone(0.8))
	put(all, r, side, DEEP / 2 + 0.1, middle, top + Arena.FLOOR_H - 0.56, Vector3(DEEP, 0.12, long), Arena.matte(Color("7a756a")))
	if k < 5:
		edge(all, r, side, top, dice)
	var z: float = along[0]
	while z < along[1] - 1.5:
		var wide := minf(dice.randf_range(4.0, 7.0), along[1] - z)
		var which := dice.randi() % WALLS.size()
		var on := dice.randf() < 0.72
		var paper: Material = glowing(which, 0.62) if on else Arena.matte(Color(WALLS[which]).darkened(0.3))
		if on:
			put(all, r, side, DEEP / 2 + 0.1, z + wide / 2, top + 0.01, Vector3(DEEP - 0.3, 0.03, wide - 0.4), glowing(which, 0.34))
		put(all, r, side, DEEP, z + wide / 2, top + 2.7, Vector3(0.14, 5.4, wide), paper)
		put(all, r, side, DEEP / 2 + 0.2, z + 0.08, top + 2.7, Vector3(DEEP - 0.4, 5.4, 0.16), paper)
		if k < 7:
			flat(all, r, side, z + wide / 2, top, LAMPS[which % 4] if on else "", dice)
		z += wide

# A lamp, and what belongs in a bedroom, an office, a bathroom or a kitchen. z: the middle of the room. lamp: the colour of the light, or nothing.
static func flat(all: Array, r, side: float, z: float, top: float, lamp: String, dice: RandomNumberGenerator) -> void:
	if lamp:
		put(all, r, side, 1.7, z, top + 4.5, Vector3(0.05, 1.8, 0.05), Arena.matte(Color("1c1a18")))
		put(all, r, side, 1.7, z, top + 3.55, Vector3(0.42, 0.24, 0.42), Arena.glow(Color(lamp), 2.4))
	var wood := Arena.matte(Color(["5a4028", "6a4c30", "4a3626"][dice.randi() % 3]))
	match dice.randi() % 5:
		0: # a bed that hangs half out over the gap
			put(all, r, side, 0.55, z, top + 0.3, Vector3(2.0, 0.36, 1.3), wood, Vector3(0, 0, -0.12 * side))
			put(all, r, side, 0.55, z, top + 0.55, Vector3(1.9, 0.2, 1.2), Arena.matte(Color("b8b0a0")), Vector3(0, 0, -0.12 * side))
		1: # desks
			for j in 2:
				var out := 1.2 + j * 1.4
				var there := z + (j - 0.5) * 0.8
				put(all, r, side, out, there, top + 0.74, Vector3(0.8, 0.07, 1.5), wood)
				put(all, r, side, out, there, top + 0.36, Vector3(0.6, 0.7, 1.3), Arena.matte(Color("3b414b")))
				put(all, r, side, out + 0.1, there, top + 1.0, Vector3(0.07, 0.42, 0.62), Arena.glow(Color("4a88c0"), 1.1) if j else Arena.matte(Color("16181c")))
		2: # a bathroom
			put(all, r, side, 0.9, z - 0.4, top + 0.32, Vector3(1.7, 0.6, 0.8), Arena.matte(Color("c4ccc8")))
			put(all, r, side, DEEP - 0.3, z + 0.8, top + 0.9, Vector3(0.4, 0.2, 0.6), Arena.matte(Color("c4ccc8")))
			put(all, r, side, DEEP - 0.12, z + 0.8, top + 1.8, Vector3(0.06, 0.8, 0.6), Arena.matte(Color("8fa4a8")))
		3: # shelves, and one that has fallen
			put(all, r, side, DEEP - 0.35, z, top + 1.1, Vector3(0.4, 2.2, 1.8), wood)
			for j in 5:
				put(all, r, side, DEEP - 0.55, z - 0.7 + j * 0.34, top + 0.6 + j % 3 * 0.55, Vector3(0.24, 0.3, 0.2), Arena.matte(Color(["7a3a2a", "3a5a6a", "8a7a4a"][j % 3])))
			put(all, r, side, 0.8, z, top + 0.22, Vector3(1.9, 0.36, 0.9), wood, Vector3(0, 0.4, 0))
		4: # a table, and a chair on each side
			put(all, r, side, 1.6, z, top + 0.72, Vector3(1.2, 0.07, 1.2), wood)
			put(all, r, side, 1.6, z, top + 0.35, Vector3(0.12, 0.7, 0.12), wood)
			for j: float in [-1, 1]:
				put(all, r, side, 1.6, z + j, top + 0.42, Vector3(0.45, 0.06, 0.45), wood)
				put(all, r, side, 1.6, z + j * 1.2, top + 0.72, Vector3(0.45, 0.66, 0.06), wood)
				put(all, r, side, 1.6, z + j, top + 0.2, Vector3(0.1, 0.4, 0.1), wood)

# The steel mesh out of the concrete, torn free and bent, down past two storeys. Enemies climb up on the mesh.
static func mat(all: Array, r, side: float, z: float, dice: RandomNumberGenerator) -> void:
	const BARS := 5
	const LONG := 1.5
	var rust: Material = Arena.matte(Color("5e3c28"))
	var bends := range(10).map(func(k: int) -> float: return -0.2 - dice.randf_range(0, 0.1) * float(k > 0)) # how far out into the gap at each height
	for b in BARS:
		var at := z + (b - (BARS - 1) / 2.0) * 0.34
		var from := Vector3(0.25, -0.1, at)
		for k in bends.size():
			var to := Vector3(bends[k], -0.32 - k * LONG, at + dice.randf_range(-0.04, 0.04))
			if k == bends.size() - 1 and dice.randf() < 0.6: # torn off at different heights
				break
			var way := Vector3((to.x - from.x) * side, to.y - from.y, to.z - from.z)
			put(all, r, side, (from.x + to.x) / 2, (from.z + to.z) / 2, (from.y + to.y) / 2, Vector3(0.045, 0.045, way.length() + 0.03), rust, Basis.looking_at(way, Vector3.BACK if absf(way.normalized().y) > 0.9 else Vector3.UP).get_euler())
			from = to
	for k in 24:
		var y := -0.5 - k * 0.52
		put(all, r, side, bends[mini(roundi((-y - 0.32) / LONG), bends.size() - 1)] - 0.03, z + dice.randf_range(-0.05, 0.05), y, Vector3(0.035, 0.035, 1.62), rust, Vector3(dice.randf_range(-0.04, 0.04), 0, 0))

# --- Across the gap ---

# A pipe that lay in the floor. Whatever crawls gets across on the pipe.
static func pipe(all: Array, r, z: float) -> void:
	var middle: float = (r.x0 + r.x1) / 2
	for k in 2: # round out of two boxes
		all.append([Transform3D(Basis(Vector3.RIGHT, k * PI / 4), Vector3(middle, -0.2, z)), Vector3(r.WIDE + 0.8, 0.26, 0.26), Arena.Paint.thing("steel", Color("6a6258"), 0.4, 0.6)])
	for x: float in [r.x0 + 0.5, middle, r.x1 - 0.5]:
		all.append([Transform3D(Basis(), Vector3(x, -0.2, z)), Vector3(0.12, 0.38, 0.38), Arena.matte(Color("4a3c30"))])

# A cable that sags from one half to the other.
static func cable(all: Array, r, z: float, y: float, dice: RandomNumberGenerator) -> void:
	const PARTS := 9
	var sags := dice.randf_range(0.5, 1.3)
	var ends := dice.randf_range(-1.2, 1.2)
	var there := func(u: float) -> Vector3: return Vector3(lerpf(r.x0 - 0.2, r.x1 + 0.2, u), y - sags * (1 - (2 * u - 1) ** 2), z + ends * u)
	for k in PARTS:
		var from: Vector3 = there.call(float(k) / PARTS)
		var to: Vector3 = there.call((k + 1.0) / PARTS)
		all.append([Transform3D(Basis.looking_at(to - from), (from + to) / 2), Vector3(0.045, 0.045, from.distance_to(to) + 0.03), Arena.matte(Color("141414"))])

# --- The crack ---

# A crooked line from one end of the strip to the other, and splinters to both sides. Shown from the start on, piece by piece. Once black, and once narrow and bright: the light of the storeys below.
static func line(r, dice: RandomNumberGenerator, wide := 1.0, look: Material = Arena.matte(Color("050403"))) -> MultiMeshInstance3D:
	var all := []
	var middle: float = (r.x0 + r.x1) / 2
	var at := Vector3(middle + dice.randf_range(-0.6, 0.6), 0.012, r.from_z)
	while at.z < r.to_z:
		var to := Vector3(clampf(at.x + dice.randf_range(-0.8, 0.8), middle - 1.3, middle + 1.3), 0.012, minf(at.z + dice.randf_range(0.35, 0.8), r.to_z))
		all.append([at, to, 0.16])
		if dice.randf() < 0.6:
			all.append([to, to + Vector3(dice.randf_range(0.5, 1.9) * (1 if dice.randf() < 0.5 else -1), 0, dice.randf_range(-0.5, 0.7)), 0.07])
		at = to
	var copies := Arena.many_of(Arena.box_mesh(Vector3.ONE), all.size(), "", 0)
	for i in all.size():
		var way: Vector3 = all[i][1] - all[i][0]
		copies.set_instance_transform(i, Transform3D(Basis.looking_at(way).scaled_local(Vector3(all[i][2] * wide, 0.012 + 0.012 * float(wide < 1), way.length() + 0.05)), (all[i][0] + all[i][1]) / 2))
	return Arena.drawn(copies, look)

# Slabs that have slid into the gap and hold there, a little higher and lower than the floor.
static func jam(r, dice: RandomNumberGenerator) -> Array:
	var all := []
	for c: Vector2i in r.cells:
		var middle := Vector3((c.x + 0.5) * Arena.CELL, 0, (c.y + 0.5) * Arena.CELL)
		for k in 3:
			var size := Vector3(dice.randf_range(0.9, 1.9), dice.randf_range(0.3, 0.5), dice.randf_range(0.9, 2.0))
			var turn := Basis.from_euler(Vector3(dice.randf_range(-0.07, 0.07), dice.randf() * TAU, dice.randf_range(-0.07, 0.07)))
			all.append([Transform3D(turn, middle + Vector3(dice.randf_range(-0.5, 0.5), -size.y / 2 + dice.randf_range(-0.05, 0.03), dice.randf_range(-0.5, 0.5))), size, stone(dice.randf_range(0.7, 1.15))])
		all.append([Transform3D(Basis(), middle + Vector3.DOWN * 0.3), Vector3(Arena.CELL, 0.36, Arena.CELL), stone(0.6)])
	return all
