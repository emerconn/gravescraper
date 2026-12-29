extends RefCounted
# What the slab over the fight is made of (slab.gd), box by box. All of this is measured from the middle of the slab, and 0 is the top of the slab: the ground of the next floor.

const Arena := preload("res://game/arena.gd")
const Crane := preload("res://game/crane_look.gd")
const Gunship := preload("res://game/gunship.gd")
const PLATE := 0.5 # how thick the slab is, and then the girders come
const DEEP := 1.7 # from the ground of the next floor down to the lowest edge of the girders
const BAY := 3 # cells from one big girder to the next
const BIG := 1.75 # times as big as the links of the crane's chains
const OUT := 1.7 # metres from the corner of the slab to the chain
const LOCK := 2.9 # how far under the top of the slab the middle of a padlock hangs, so the player sees the padlock under the girders
const HOT := Color("ff7414") # like the chains of the crane that the player may break
const PALE := Color("dfe9ff") # the light in the hole
const DARK := "33302c"
const RUST := "5a3423"
const STEEL := "4a4f54"

# The cells the slab covers: the concrete of the next floor, and steel plates over everything else of the player's floor and in every gap of the next one. So everybody outside the light is crushed.
static func covers(plan: Dictionary, below_: Dictionary, hole: Rect2i) -> Dictionary:
	var all := {}
	for at: Vector2i in plan:
		if plan[at] != " " and not hole.has_point(at):
			all[at] = "."
	for at: Vector2i in below_:
		if below_[at] != " " and not hole.has_point(at) and at not in all:
			all[at] = "o"
	return all

# Which part of the map the slab reaches over.
static func reach(cells: Dictionary) -> Rect2i:
	var all := Rect2i(cells.keys()[0], Vector2i.ONE)
	for at: Vector2i in cells:
		all = all.merge(Rect2i(at, Vector2i.ONE))
	return all

# The corner of the slab that reaches out furthest that way, in metres.
static func corner(cells: Dictionary, way: Vector2i) -> Vector2:
	var best := Vector2i.ZERO
	var most := -INF
	for at: Vector2i in cells:
		var far := float(at.x * way.x + at.y * way.y)
		if far > most:
			most = far
			best = at
	return (Vector2(best) + (Vector2(way) + Vector2.ONE) / 2) * Arena.CELL

# The concrete, seen from below: big fields, each a little darker or lighter than the next.
static func plate(cells: Dictionary, middle: Vector3) -> Array:
	var all := []
	for r: Rect2i in Arena.pieces(cells, ".", 3):
		var size := Vector2(r.size) * Arena.CELL
		var at := (Vector2(r.position) + Vector2(r.size) / 2) * Arena.CELL
		Crane.box(all, Vector3(at.x, -PLATE / 2 - 0.02, at.y) - middle, Vector3(size.x - 0.04, PLATE - 0.04, size.y - 0.04), Crane.paint(["57534b", "4d4a44", "5f5a51"][absi(hash(r.position)) % 3]))
	return all

# An I-shaped girder from one point to another, hanging under the slab: a web, the lower edge, and ribs.
static func girder(all: Array, from: Vector3, to: Vector3, high: float, wide: float, color: String) -> void:
	var way := to - from
	var long := way.length()
	if long < 0.5:
		return
	var turn := Basis.looking_at(way)
	var middle := (from + to) / 2
	var paint := Crane.paint(color, 0.25)
	all.append([Transform3D(turn, middle + Vector3.DOWN * (PLATE + high / 2 - 0.02)), Vector3(wide * 0.3, high - 0.04, long), paint])
	all.append([Transform3D(turn, middle + Vector3.DOWN * (PLATE + high - 0.07)), Vector3(wide, 0.14, long - 0.02), paint])
	for i in int(long / 2.6):
		all.append([Transform3D(turn, from + way.normalized() * (i + 0.5) * 2.6 + Vector3.DOWN * (PLATE + high / 2 - 0.02)), Vector3(wide * 0.86, high - 0.12, 0.09), paint])

# All stretches of covered cells in one row or column, as [from, to] in metres. line: which row, along: true for a row that runs along x.
static func stretches(cells: Dictionary, line: int, along: bool, area: Rect2i) -> Array:
	var all := []
	var began := INF
	var from := area.position.x if along else area.position.y
	var to := area.end.x if along else area.end.y
	for i in range(from, to + 1):
		var there: bool = cells.has(Vector2i(i, line) if along else Vector2i(line, i))
		if there and began == INF:
			began = i * Arena.CELL
		elif not there and began != INF:
			all.append([began, i * Arena.CELL])
			began = INF
	return all

# Everything under the concrete: girders both ways, a heavy frame around the hole, plates under the gaps, pipes, hooks and loose ends.
static func below(cells: Dictionary, area: Rect2i, middle: Vector3, dice: int) -> Array:
	var all := []
	var rng := RandomNumberGenerator.new()
	rng.seed = dice
	var high := DEEP - PLATE
	for z in range(area.position.y, area.end.y):
		var big := posmod(z, BAY) == 1
		for s: Array in stretches(cells, z, true, area) if big or posmod(z, BAY) == 2 else []:
			var y := (z + 0.5) * Arena.CELL
			girder(all, Vector3(s[0] + 0.06, 0, y) - middle, Vector3(s[1] - 0.06, 0, y) - middle, high if big else high * 0.45, 0.62 if big else 0.3, DARK if big else RUST)
	for x in range(area.position.x, area.end.x):
		if posmod(x, BAY) != 1:
			continue
		for s: Array in stretches(cells, x, false, area):
			var y := (x + 0.5) * Arena.CELL
			girder(all, Vector3(y, 0, s[0] + 0.06) - middle, Vector3(y, 0, s[1] - 0.06) - middle, high * 0.82, 0.5, STEEL)
	for at: Vector2i in cells:
		if cells[at] == "o":
			Crane.box(all, Vector3((at.x + 0.5) * Arena.CELL, -0.9, (at.y + 0.5) * Arena.CELL) - middle, Vector3(Arena.CELL, 0.1, Arena.CELL), Crane.paint(STEEL, 0.3))
		elif rng.randf() < 0.13: # what still hangs out of the concrete
			var from := Vector3((at.x + rng.randf()) * Arena.CELL, -PLATE, (at.y + rng.randf()) * Arena.CELL) - middle
			Crane.box(all, from + Vector3.DOWN * 0.45, Vector3(0.05, rng.randf_range(0.7, 1.5), 0.05), Crane.paint(RUST, 0.3), Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)))
	for k in 3: # pipes from one side to the other
		var z := area.position.y + 2 + (area.size.y - 4) * (k + 0.5) / 3.0
		for s: Array in stretches(cells, int(z), true, area):
			Crane.box(all, Vector3((s[0] + s[1]) / 2, -PLATE - 0.42, z * Arena.CELL) - middle, Vector3(s[1] - s[0] - 0.3, 0.24, 0.24), Crane.paint(["7a4a2a", "5d6a5a", "6a6a60"][k], 0.4))
	return all

# The frame around the hole, striped in yellow and black, so the player finds the hole from below at once. The light sits on the inside of the frame.
static func rim(hole: Rect2, middle: Vector3) -> Array:
	var all := []
	var wide := 0.5
	var high := DEEP - PLATE
	for side in 4:
		var x: bool = side % 2 == 0 # runs along x
		var long := hole.size.x + wide * 2 if x else hole.size.y
		var out := hole.get_center() + Vector2(0, (hole.size.y + wide) / 2 * (1 if side == 0 else -1)) if x else hole.get_center() + Vector2((hole.size.x + wide) / 2 * (1 if side == 1 else -1), 0)
		var at := Vector3(out.x, -PLATE - high / 2, out.y) - middle
		Crane.box(all, at, Vector3(long, high - 0.02, wide) if x else Vector3(wide, high - 0.02, long), Crane.paint(DARK, 0.3))
		var n := int(long / 0.5)
		for i in n:
			var along := (i + 0.5) * long / n - long / 2
			var stripe := Vector3(along, -high / 2, 0) if x else Vector3(0, -high / 2, along)
			Crane.box(all, at + stripe, Vector3(long / n * 0.98, 0.07, wide + 0.06) if x else Vector3(wide + 0.06, 0.07, long / n * 0.98), Crane.paint("d8a81c" if i % 2 else "16181a", 0.1))
		var way := (Vector3(hole.get_center().x, 0, hole.get_center().y) - Vector3(out.x, 0, out.y)).normalized()
		for i in int(long / 2.4):
			var along := (i + 0.5) * long / int(long / 2.4) - long / 2
			Crane.box(all, at + way * (wide / 2 + 0.03) + (Vector3(along, 0.25, 0) if x else Vector3(0, 0.25, along)), Vector3(1.2, 0.12, 0.07) if x else Vector3(0.07, 0.12, 1.2), Arena.glow(PALE, 2.6))
	return all

# The shape of the hole, white on black, for the lamp over the slab. size: which part of the picture the hole takes.
static func picture(size: Vector2) -> ImageTexture:
	var image := Image.create_empty(512, 512, false, Image.FORMAT_RGBA8)
	image.fill(Color.BLACK)
	var dots := Vector2i((size * 512).round())
	image.fill_rect(Rect2i(Vector2i.ONE * 256 - dots / 2, dots), Color.WHITE)
	return ImageTexture.create_from_image(image)

# What the light in the hole looks like in the air: the sides of a box one metre high, brighter further up, and rays inside the box.
static func shaft(hole: Vector2) -> MeshInstance3D:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var corners := [Vector3(-hole.x, 0, -hole.y) / 2, Vector3(hole.x, 0, -hole.y) / 2, Vector3(hole.x, 0, hole.y) / 2, Vector3(-hole.x, 0, hole.y) / 2]
	var sheets := range(4).map(func(side: int) -> Array: return [corners[side], corners[(side + 1) % 4], 0.1, 0.0]) # from, to, how bright, and how far down
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 16:
		var from := Vector3(rng.randf_range(-0.46, 0.46) * hole.x, 0, rng.randf_range(-0.46, 0.46) * hole.y)
		sheets.append([from, from + Vector3(rng.randf_range(0.15, 0.9), 0, 0).rotated(Vector3.UP, rng.randf() * TAU), rng.randf_range(0.08, 0.24), rng.randf_range(0.0, 0.45)])
	for sheet: Array in sheets:
		for k in 5: # in steps, like everything
			for corner: Array in [[0, k], [1, k], [1, k + 1], [0, k], [1, k + 1], [0, k + 1]]:
				var up: float = corner[1] / 5.0
				points.append(sheet[corner[0]] + Vector3.UP * lerpf(sheet[3], 1.0, up))
				colors.append(Color(1, 1, 1, sheet[2] * up ** 1.6)) # nothing down here, or the player would stand in a blue fog
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	var m := MeshInstance3D.new()
	m.mesh = ArrayMesh.new()
	m.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.material_override = Gunship.light_look()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

# A work light under a girder: a box in a cage.
static func lamp(at: Vector3) -> Array:
	var all := []
	Crane.box(all, at + Vector3.DOWN * (DEEP + 0.08), Vector3(0.7, 0.16, 0.7), Crane.paint("24262a", 0.4))
	Crane.box(all, at + Vector3.DOWN * (DEEP + 0.2), Vector3(0.5, 0.14, 0.5), Arena.glow(Color("ffb35a"), 3.4))
	return all

# The arm that sticks out of a corner of the slab, with a hole for the chain at the end. out: which way.
static func bracket(at: Vector3, out: Vector3) -> Array:
	var all := []
	var turn := Basis.looking_at(out)
	var yellow := Crane.paint("b8891a", 0.3)
	all.append([Transform3D(turn, at - out * 1.4 + Vector3.DOWN * 1.05), Vector3(0.75, 0.8, OUT * 2 + 2.6), yellow])
	all.append([Transform3D(turn, at + Vector3.DOWN * 1.05), Vector3(1.15, 0.95, 1.15), Crane.paint("24262a", 0.5)])
	for k: float in [-1.0, 1.0]:
		all.append([Transform3D(turn, at - out * 2.4 + Vector3.DOWN * (1.05 + k * 0.46)), Vector3(1.0, 0.1, 3.0), Crane.paint("24262a", 0.4)])
	return all

const LOCKS := 1.6 # times as big as `lock` makes a padlock, or nobody finds the padlock against the city
# A padlock as big as a person, hot orange like the chain. 0 is the middle of the lock.
static func lock() -> Array:
	var all := []
	var hot := Arena.glow(HOT, 2.0)
	var dark := Crane.paint("1c1a18", 0.4)
	Crane.box(all, Vector3(0, -0.18, 0), Vector3(1.24, 1.0, 0.5), hot)
	Crane.box(all, Vector3(0, -0.18, 0), Vector3(1.34, 0.2, 0.58), Crane.paint("c8ccc4", 0.8))
	Crane.box(all, Vector3(0, -0.66, 0), Vector3(1.34, 0.12, 0.58), Crane.paint("c8ccc4", 0.8))
	for z: float in [-0.27, 0.27]:
		Crane.box(all, Vector3(0, -0.36, z), Vector3(0.2, 0.3, 0.06), dark)
		Crane.box(all, Vector3(0, -0.18, z + signf(z) * 0.03), Vector3(0.3, 0.26, 0.06), dark)
	for x: float in [-0.36, 0.36]:
		Crane.box(all, Vector3(x, 0.58, 0), Vector3(0.2, 0.62, 0.22), Crane.paint("c8ccc4", 0.8))
	Crane.box(all, Vector3(0, 0.9, 0), Vector3(0.92, 0.2, 0.22), Crane.paint("c8ccc4", 0.8))
	return all

# A chain that runs up from 0, as copies of one link.
static func chain(long: float) -> MultiMeshInstance3D:
	var step := Crane.LINK * BIG
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true # like every other block, or the engine would compile one more shader
	copies.mesh = Crane.link_mesh(true)
	copies.instance_count = int(long / step)
	for i in copies.instance_count:
		copies.set_instance_transform(i, Transform3D(Basis(Vector3.UP, 0.4 + PI / 2 * (i % 2)) * Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3.ONE * BIG), Vector3.UP * (i + 0.5) * step))
		copies.set_instance_color(i, Color.WHITE)
	var out := MultiMeshInstance3D.new()
	out.multimesh = copies
	out.material_override = Arena.glow(HOT, 0.9)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out
