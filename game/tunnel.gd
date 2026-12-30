extends RefCounted
# The tunnels that the worm leaves: a round hole through the slab with a tube of torn stone and slime underneath (`mouth`), and the way down the tube for the player
# (gullet.gd). A mouth is written down like a boss's damage (Wreck.list), so friends who come later and remembered floors have the mouth too, and `mouths` of the floor
# (metadata) says where each one is: the middle, on the corner between four cells.

const Arena := preload("res://game/arena.gd")
const Wreck := preload("res://game/wreck.gd")
const WIDE := 1.72 # metres from the middle to the wall of the tube
const DEEP := 13.0 # metres that the tube goes down, until the tube is black
const HIGH := 2.7 # metres that the way into a column is high
const ROW := 0.42
const SLIDES := 1.5 # seconds
const FAST := 8.5 # metres a second
const SLIME := ["6e2a2e", "7d3a38", "54191e", "8a4a44"]
const EARTH := ["2c211a", "38291f", "241b17", "443229"]

static func mouths(arena: Node3D) -> Array:
	return arena.level.get_meta("mouths", []) if is_instance_valid(arena.level) else []

# The tower under the floor, without the tunnels. plan: rectangles in metres.
static func around(arena: Node3D, y: float, plan: Array) -> Array:
	for middle: Vector3 in mouths(arena) if is_instance_valid(arena.level) and absf(arena.level.position.y - y) < 0.1 else []:
		var out := Rect2(middle.x - 2.45, middle.z - 2.45, 4.9, 4.9)
		var left := []
		for r: Rect2 in plan:
			var hole := r.intersection(out)
			if not hole.has_area():
				left.append(r)
				continue
			for part: Rect2 in [Rect2(r.position, Vector2(hole.position.x - r.position.x, r.size.y)), Rect2(hole.end.x, r.position.y, r.end.x - hole.end.x, r.size.y),
					Rect2(hole.position.x, r.position.y, hole.size.x, hole.position.y - r.position.y), Rect2(hole.position.x, hole.end.y, hole.size.x, r.end.y - hole.end.y)]:
				if part.size.x > 0.01 and part.size.y > 0.01:
					left.append(part)
		plan = left
	return plan

# The four cells around a corner.
static func cells(at: Vector3) -> Array[Vector2i]:
	var c := Vector2i(roundi(at.x / Arena.CELL), roundi(at.z / Arena.CELL))
	return [c - Vector2i.ONE, c - Vector2i(1, 0), c - Vector2i(0, 1), c]

const AROUND: Array[Vector2i] = [Vector2i(-2, -2), Vector2i(-1, -2), Vector2i(0, -2), Vector2i(1, -2), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-2, 1), Vector2i(-2, 0), Vector2i(-2, -1)] # the cells around a hole, one after the other

# Whether the worm may come through there: four cells of open floor that nobody needs.
static func may_open(arena: Node3D, c: Vector2i) -> bool:
	return cells(Vector3(c.x, 0, c.y) * Arena.CELL).all(func(at: Vector2i) -> bool:
		return arena.map.get(at, " ") == "." and not arena.grid.is_point_solid(at) and at not in arena.dear and not arena.Floors.kept_clear(at, arena.wave)) and goes_round(arena.map, c)

# Whether everybody still gets from every side of the hole to every other side, close by. So a hole never cuts a floor in two: not in a passage that is two cells wide.
static func goes_round(map: Dictionary, c: Vector2i) -> bool:
	var gaps := 0
	for k in AROUND.size():
		var what: String = map.get(c + AROUND[k], " ")
		if what == " ":
			return false
		gaps += int(what in ".SD" and map.get(c + AROUND[k - 1], " ") not in ".SD")
	return gaps < 2

# Whether the edge there is the rim of a tunnel. out: towards the hole.
static func is_rim(arena: Node3D, at: Vector3, out: Vector3) -> bool:
	return mouths(arena).any(func(m: Vector3) -> bool: return ((at + out * 2.0 - m) * Vector3(1, 0, 1)).length() < 2.2)

# Where enemies climb out of the tunnels, as ways in for a tide (gather in rush.gd).
static func rims(arena: Node3D) -> Array:
	var all := []
	for m: Vector3 in mouths(arena):
		for k in 8:
			var way: Vector2i = arena.Floors.WAYS[k >> 1]
			var out := -Vector3(way.x, 0, way.y)
			var here := m - out * 3.0 + out.cross(Vector3.UP) * (1.0 if k & 1 else -1.0)
			if arena.map.get(arena.cell_of(here), " ") == ".":
				all.append({how = "edge", at = here + out * 0.35 + Vector3.UP * arena.floor_y(arena.wave), out = out})
	return all

# The middle of the tube, so far down: the tube winds a little.
static func bend(down: float) -> Vector3:
	return Vector3(sin(down * 0.55) * 0.5, 0, sin(down * 0.4 + 1.0) * 0.5 - 0.42) * smoothstep(0.6, 3.0, down)

# Whether the arena's floor is the floor that the player is on, and not the floor overhead (up_there in arena.gd) or a floor that is still being built (memory.gd).
static func is_here(arena: Node3D) -> bool:
	return arena.level.is_inside_tree() and arena.upper.get("level") != arena.level

# What is solid around a tube. door: which way a tube is open at the bottom, or INF.
static func solid(on: Node3D, deep: float, door := INF) -> void:
	var tube := []
	for k in 8:
		var a := k * TAU / 8
		var long := deep if door == INF or absf(angle_difference(a, door)) > 0.6 else deep - HIGH
		tube.append([Vector3(sin(a), 0, cos(a)) * (WIDE + 0.45) + Vector3.DOWN * (long / 2 + Arena.SLAB_H), Vector3(1.7, long, 0.6), a])
	Arena.hard(on, tube)

# The player has come to a floor with holes: now the tubes are under the holes, too.
static func deepens(arena: Node3D) -> void:
	for middle: Vector3 in mouths(arena):
		if not arena.level.has_node(tube_of(middle)):
			for root: Node in arena.level.get_children():
				if root is Node3D and root.name.begins_with("mouth") and root.position.is_equal_approx(middle):
					solid(root, DEEP)
			digs(arena, middle, true)

# The worm came from further down: the floor that a tunnel leads to has a hole as well, some steps away.
static func goes_on(arena: Node3D, here: Vector3) -> void:
	if mouths(arena) or arena.wave < 2:
		return
	var best := Vector2i.MAX
	var least := 26.0
	for at: Vector2i in arena.map:
		var far := (Vector3(at.x, 0, at.y) * Arena.CELL).distance_to(here * Vector3(1, 0, 1))
		if far > 6 and far < least and may_open(arena, at):
			least = far
			best = at
	if best != Vector2i.MAX:
		mouth(arena, Vector3(best.x, 0, best.y) * Arena.CELL)

# --- The way up ---

# The worm has gone up through the ceiling once: a column of rubble and slime from the floor to the next floor, open on one side, and a hole up there. Belongs to this floor.
static func column(arena: Node3D, middle: Vector3, door: float) -> Node3D:
	arena.up_there("worm", "opens", [middle])
	var root := Node3D.new()
	root.position = middle + Vector3.UP * Arena.FLOOR_H
	arena.level.add_child(root)
	hangs(root, "stones", Vector3.ZERO, Arena.Gore.alone(walls.bind(Wreck.rubble_look(arena), hash(Vector2i(middle.x, middle.z)), Arena.FLOOR_H, door)))
	solid(root, Arena.FLOOR_H - Arena.SLAB_H, door)
	if arena.shell: # or the ceiling would close the column
		arena.quiet = true # every machine does the same
		arena.shell.open_roof(middle + Vector3.UP * (arena.level.position.y + Arena.WALL_H), 0.8)
		arena.quiet = false
	var glow := OmniLight3D.new() # so that the player sees the way in
	glow.light_color = Color("ff6a48")
	glow.light_energy = 1.7
	glow.omni_range = 4.4
	glow.position = Vector3(sin(door), 0, cos(door)) * 0.3 + Vector3.DOWN * (Arena.FLOOR_H - 2.2)
	root.add_child(glow)
	for c: Vector2i in cells(middle):
		arena.in_the_way(arena.cell_center(c.x, c.y))
	return root

# Which way the column is open: where the floor before the column is free, and towards the stairs if possible. INF if nobody could get in.
static func door_of(arena: Node3D, middle: Vector3) -> float:
	var best := INF
	var most := -INF
	for way: Vector2i in arena.Floors.WAYS:
		var out := Vector3(way.x, 0, way.y)
		var free := true
		for k: int in [-1, 1]:
			for far: float in [3.0, 5.0]:
				var c: Vector2i = arena.cell_of(middle + out * far + out.cross(Vector3.UP) * k)
				free = free and arena.map.get(c, " ") == "." and not arena.grid.is_point_solid(c)
		var good := out.dot((arena.stairs_foot() - middle).normalized())
		if free and good > most:
			most = good
			best = atan2(out.x, out.z)
	return best

# Whether there is room for that on both floors.
static func may_climb(arena: Node3D, c: Vector2i) -> bool:
	if not may_open(arena, c) or door_of(arena, Vector3(c.x, 0, c.y) * Arena.CELL) == INF:
		return false
	var up: Dictionary = arena.upper.map
	return goes_round(up, c) and cells(Vector3(c.x, 0, c.y) * Arena.CELL).all(func(at: Vector2i) -> bool: return up.get(at, " ") == "." and not arena.Floors.kept_clear(at, arena.wave + 1))

# Opens the hole. at: the corner between the four cells. Nothing happens where the hole already is.
static func mouth(arena: Node3D, at: Vector3) -> void:
	var middle := Vector3(roundf(at.x / Arena.CELL), 0, roundf(at.z / Arena.CELL)) * Arena.CELL
	var all := mouths(arena)
	if middle in all:
		return
	var look: Material
	for c: Vector2i in cells(middle):
		if arena.map.get(c) != ".":
			continue
		var found := Wreck.cut(arena, c)
		look = found if found else look
	if not look:
		return
	Wreck.list(arena).append(["worm", middle, 1.0])
	arena.level.set_meta("mouths", all + [middle])
	var root := Node3D.new()
	root.name = "mouth%d" % all.size()
	root.position = middle
	arena.level.add_child(root)
	for k in 4: # the hole is round: the corners and the sides of the four cells stay
		var turn := Vector2(1, 1).rotated(k * PI / 2).round()
		arena.builder.slab(root, Rect2(turn * 1.6 - Vector2.ONE * 0.4, Vector2.ONE * 0.8), look)
		var side := Vector2(1, 0).rotated(k * PI / 2).round()
		arena.builder.slab(root, Rect2(side * 1.86 - (Vector2(0.14, 1.2) if side.x else Vector2(1.2, 0.14)), Vector2(0.28, 2.4) if side.x else Vector2(2.4, 0.28)), look)
	var fence := StaticBody3D.new() # everybody but the player walks around the hole
	fence.collision_layer = Arena.FENCE
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(3.0, Arena.FLOOR_H, 3.0)
	shape.position.y = Arena.FLOOR_H / 2
	fence.add_child(shape)
	fence.add_to_group("worm_fences")
	root.add_child(fence)
	if not arena.collapse and not arena.player.suit:
		arena.player.add_collision_exception_with(fence)
	var stone := Wreck.rubble_look(arena)
	var dice := hash(Vector2i(middle.x, middle.z))
	hangs(root, "rim", Vector3.ZERO, Arena.Gore.alone(rim.bind(stone, dice)))
	if not is_here(arena): # the floor over the player: the tube would hang down into the player's floor, so the tube waits (`deepens`)
		return
	if not arena.level.has_node(tube_of(middle)):
		hangs(arena.level, tube_of(middle), middle, Arena.Gore.alone(walls.bind(stone, dice)))
	solid(root, DEEP)
	arena.later.append([arena.city.get_instance_id(), "stands_up", []]) # in the next step, because the hole is work enough for this step
	if arena.level.has_meta("dressed"):
		for c: Vector2i in cells(middle):
			arena.clings.floor_goes(c)

# The rim of the hole: torn slab with bent steel. Boxes with colours, not materials, because `walls` runs on another thread. `hangs` puts the materials in.
static func rim(stone: Color, dice: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = dice
	var all := []
	for k in 34: # the rim: broken slab that leans outwards, wet from the worm
		var a := (k + rng.randf_range(-0.4, 0.4)) * TAU / 34
		var out := Vector3(cos(a), 0, sin(a))
		var size := Vector3(rng.randf_range(0.2, 0.55), rng.randf_range(0.1, 0.26), rng.randf_range(0.25, 0.6))
		var lean := Basis(out.cross(Vector3.UP), -rng.randf_range(-0.2, 0.8)) * Basis(Vector3.UP, atan2(out.x, out.z))
		all.append([Transform3D(lean, out * rng.randf_range(1.75, 2.15) + Vector3.UP * rng.randf_range(-0.12, 0.1)), size, quantised(stone * rng.randf_range(0.5, 1.0)) if k % 3 else Color(SLIME[k % 4])])
		if k % 4 == 0:
			all.append([Transform3D(lean * Basis(Vector3.RIGHT, rng.randf_range(0.6, 1.5)), out * 1.7 + Vector3.DOWN * 0.15), Vector3(0.03, rng.randf_range(0.4, 0.9), 0.03), Color("5a3a28")])
	return all

# And the tube underneath: earth and slime, darker and darker.
static func walls(stone: Color, dice: int, deep := DEEP, door := INF) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = dice
	var all := []
	var rows := int(deep / ROW)
	for row in rows:
		var down := row * ROW + 0.25
		var dark := lerpf(0.95, 0.12, sqrt(down / DEEP)) if door == INF else 0.9
		var ridge := 0.13 * float(row % 3 == 0) # where the rings of the worm pressed into the wall
		for k in 16:
			var a := (k + 0.5 * (row & 1) + rng.randf_range(-0.2, 0.2)) * TAU / 16
			var out := Vector3(cos(a), 0, sin(a))
			if down > deep - HIGH + 0.25 * sin(k * 5.0) and absf(angle_difference(atan2(out.x, out.z), door if door != INF else 0.0)) < 0.62 and door != INF:
				continue
			var color := Color(EARTH[rng.randi() % 4]) if down > 0.5 else stone * 0.7
			if rng.randf() < (0.34 if door == INF else 0.62) or ridge:
				color = Color(SLIME[rng.randi() % 4])
			var size := Vector3(rng.randf_range(0.72, 0.95), ROW * rng.randf_range(1.0, 1.35), rng.randf_range(0.3, 0.55))
			all.append([Transform3D(Basis(Vector3.UP, atan2(out.x, out.z) + rng.randf_range(-0.12, 0.12)), bend(down) + out * (WIDE + 0.14 - ridge) + Vector3.DOWN * (down + rng.randf_range(-0.06, 0.06))), size,
				quantised(color * dark)])
			if door != INF and rng.randf() < 0.22: # a column is chewed rubble, and lumps stick out all over
				all.append([Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * 3), bend(down) + out * (WIDE + rng.randf_range(0.3, 0.5)) + Vector3.DOWN * down), Vector3(rng.randf_range(0.2, 0.6), rng.randf_range(0.15, 0.4), rng.randf_range(0.2, 0.5)), quantised(stone * rng.randf_range(0.5, 0.9)) if rng.randf() < 0.6 else Color(SLIME[rng.randi() % 4])])
		if row % 5 == 2 and door == INF: # a rib or a bent bar that sticks out of the wall
			var a := rng.randf() * TAU
			var out := Vector3(cos(a), 0, sin(a))
			all.append([Transform3D(Basis(out.cross(Vector3.UP), rng.randf_range(-0.5, 0.5)) * Basis(Vector3.UP, atan2(out.x, out.z)), bend(down) + out * 1.45 + Vector3.DOWN * down), Vector3(0.09, 0.09, 0.7), quantised(Color("b9a878") * dark)])
	if door == INF:
		all.append([Transform3D(Basis(), bend(DEEP) + Vector3.DOWN * DEEP), Vector3(4.2, 0.1, 4.2), Color("040203")])
	return all

# Few colours, because each colour is a separate material until `batch` puts the colours together.
static func quantised(c: Color) -> Color:
	return Color(snappedf(c.r, 0.02), snappedf(c.g, 0.02), snappedf(c.b, 0.02)).clamp()

# --- Under the floor, before the hole opens ---

# The tube is there a while before the worm comes, still hidden by the slab, so that the moment of the hole costs nothing. The boxes are worked out on another thread.
static func digs(arena: Node3D, at: Vector3, late := false) -> void: # late: the hole is there already
	var middle := Vector3(roundf(at.x / Arena.CELL), 0, roundf(at.z / Arena.CELL)) * Arena.CELL
	if middle in mouths(arena) and not late or arena.level.has_node(tube_of(middle)):
		return
	var id: int = arena.level.get_instance_id()
	Arena.Gore.later(walls.bind(Wreck.rubble_look(arena), hash(Vector2i(middle.x, middle.z))), func(all: Array) -> void:
		var level: Node3D = instance_from_id(id)
		if level and not level.has_node(tube_of(middle)):
			hangs(level, tube_of(middle), middle, all))

static func tube_of(middle: Vector3) -> String:
	return "tube %d %d" % [middle.x, middle.z]

# Boxes with colours, drawn together.
static func hangs(on: Node3D, called: String, at: Vector3, all: Array) -> void:
	var root := Node3D.new()
	root.name = called
	root.position = at
	on.add_child(root)
	for b: Array in all:
		b[2] = Arena.matte(b[2])
	Arena.batch(root, all)

# --- Through a wall ---

# What the worm leaves on the edge of the hole in a wall: slime, and rubble on the floor on both sides. The hole is a hole in the real wall (`pierces` in holes.gd).
static func arch(arena: Node3D, at: Vector3, angle: float) -> void:
	Wreck.list(arena).append(["arch", at, angle])
	var root := Node3D.new()
	root.position = at * Vector3(1, 0, 1)
	root.rotation.y = angle
	arena.level.add_child(root)
	hangs(root, "slime", Vector3.ZERO, Arena.Gore.alone(arched.bind(Wreck.rubble_look(arena), hash([snappedf(at.x, 0.5), snappedf(at.z, 0.5)]))))

static func arched(stone: Color, dice: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = dice
	var all := []
	for k in 46: # rubble along both sides
		var side := 1.0 if k & 1 else -1.0
		var size := Vector3(rng.randf_range(0.12, 0.42), rng.randf_range(0.1, 0.3), rng.randf_range(0.12, 0.42))
		all.append([Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))), Vector3(side * (1.75 - absf(rng.randfn(0, 0.22))), size.y * 0.35, rng.randfn(0, 0.75))), size,
			quantised(stone * rng.randf_range(0.5, 1.0)) if rng.randf() < 0.7 else Color(SLIME[rng.randi() % 4])])
	for k in 26: # a trail of slime on the floor
		all.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(rng.randf_range(-1.3, 1.3), 0.012 + k * 0.0006, rng.randfn(0, 1.1))), Vector3(rng.randf_range(0.3, 0.9), 0.02, rng.randf_range(0.3, 0.9)), Color(SLIME[rng.randi() % 4]).darkened(0.25)])
	return all
