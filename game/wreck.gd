extends RefCounted
# What bosses do to the roof: cracks, pits, and pieces torn out of the parapet and the floor. All of it belongs to the floor it's on
# and goes with it. Nobody can fall where something is missing, because the invisible fence stays, but what you throw can.
# With friends it's done on each machine for itself (deed in enemy.gd). `list` is for whoever comes later.

const Arena := preload("res://game/arena.gd")

# Everything done to this floor so far: [what, where, how much]
static func list(arena: Node3D) -> Array:
	if not arena.level.has_meta("wrecks"):
		arena.level.set_meta("wrecks", [])
	return arena.level.get_meta("wrecks")

static func again(arena: Node3D, all: Array) -> void:
	for w: Variant in all.slice(0, 60):
		if w is Array and w.size() == 3 and w[0] is String and w[1] is Vector3 and w[2] is float and w[1].is_finite() and w[2] < 20:
			match w[0]:
				"gap": gap(arena, w[1], w[2], false)
				"pit": pit(arena, w[1], w[2])

static func rubble_look(arena: Node3D) -> Color:
	return Color(arena.Floors.theme(arena.tower_seed, maxi(arena.wave, 1)).stone)

# Thin black lines that all go through one place.
static func cracks(arena: Node3D, at: Vector3, reach: float, many := 9) -> void:
	for i in many:
		var a := i * PI / many + randf_range(-0.15, 0.15)
		var off := Vector3(cos(a), 0, sin(a)) * randf_range(-0.2, 0.2) * reach
		arena.splat(at + off, Vector3.UP, reach * randf_range(0.7, 1.5), Color("0b0a09"), 0.03)

# A hole somebody came up through. The floor can't be seen through there, but black among the broken slabs looks like it.
static func pit(arena: Node3D, at: Vector3, wide: float) -> void:
	list(arena).append(["pit", at, wide])
	var root := Node3D.new()
	root.position = at - arena.level.position
	arena.level.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([snappedf(at.x, 0.5), snappedf(at.z, 0.5)])
	var stone := rubble_look(arena)
	var all := []
	for k in 7: # an uneven black patch
		var a := k * TAU / 7
		all.append([Transform3D(Basis(Vector3.UP, a), Vector3(cos(a), 0, sin(a)) * wide * 0.16 + Vector3.UP * (0.02 + k * 0.002)), Vector3(wide * rng.randf_range(0.6, 0.8), 0.03, wide * rng.randf_range(0.5, 0.7)), arena.pit])
	var many := int(9 + wide * 5)
	for k in many: # slabs that were pushed up and lean outwards
		var a := (k + rng.randf_range(-0.25, 0.25)) * TAU / many
		var out := Vector3(cos(a), 0, sin(a))
		var size := Vector3(rng.randf_range(0.3, 0.75), rng.randf_range(0.12, 0.22), rng.randf_range(0.4, 0.8)) * lerpf(0.6, 1.0, minf(wide / 3, 1))
		var lean := Basis(out.cross(Vector3.UP), -rng.randf_range(0.25, 0.95)) * Basis(Vector3.UP, atan2(out.x, out.z))
		all.append([Transform3D(lean, out * wide * rng.randf_range(0.46, 0.56) + Vector3.UP * size.z * 0.22), size, Arena.matte((stone * rng.randf_range(0.55, 1.05)).clamp())])
		if k % 3 == 0: # what held it together
			var bent := lean * Basis(Vector3.RIGHT, rng.randf_range(0.4, 1.3))
			all.append([Transform3D(bent, out * wide * 0.44 + Vector3.UP * 0.3), Vector3(0.03, rng.randf_range(0.5, 1.1), 0.03), Arena.matte(Color("5a3a28"))])
		all.append([Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * 3), out * wide * rng.randf_range(0.6, 0.95) + Vector3.UP * 0.05), Vector3.ONE * rng.randf_range(0.08, 0.22), Arena.matte((stone * rng.randf_range(0.5, 1.0)).clamp())])
	Arena.batch(root, all)

# Tears a piece out of the parapet near here. Returns whether there was one.
static func gap(arena: Node3D, at: Vector3, wide: float, flies := true) -> bool:
	var solid: Node3D = arena.level.get_node_or_null("solid%d" % Arena.WORLD)
	if not solid:
		return false
	var here: Vector3 = at - arena.level.position
	for shape: CollisionShape3D in solid.get_children():
		var size: Vector3 = shape.shape.size
		if shape.disabled or absf(size.y - Arena.PARAPET_H - Arena.SLAB_H) > 0.01 or minf(size.x, size.z) > Arena.PARAPET_W + 0.01:
			continue
		var axis := 0 if size.x > size.z else 2
		var off: Vector3 = here - shape.position
		if absf(off[2 - axis]) > 1.2 or absf(off[axis]) > size[axis] / 2 + 0.5:
			continue
		list(arena).append(["gap", at, wide])
		var look: Material
		for m in arena.level.get_children():
			if m is MeshInstance3D and m.position.is_equal_approx(shape.position) and m.mesh is BoxMesh and m.mesh.size.is_equal_approx(size):
				look = m.material_override
				m.queue_free()
				break
		shape.disabled = true
		var ends := [-size[axis] / 2, clampf(off[axis] - wide / 2, -size[axis] / 2, size[axis] / 2), clampf(off[axis] + wide / 2, -size[axis] / 2, size[axis] / 2), size[axis] / 2]
		for k: int in [0, 2]: # what's left of it on both sides
			var long: float = ends[k + 1] - ends[k]
			if long < 0.2:
				continue
			var part := size
			part[axis] = long
			var middle := shape.position
			middle[axis] += (ends[k] + ends[k + 1]) / 2
			arena.box(arena.level, middle, part, look)
		var stone := rubble_look(arena)
		var teeth := []
		var from := Vector3(shape.position.x, 0, shape.position.z)
		var n := int((ends[2] - ends[1]) / 0.28)
		for k in n: # and of the piece itself
			var u := (k + 0.5) / n
			if wide > 4 and absf(u * 2 - 1) < 0.75: # wide enough to look down through
				continue
			var high := maxf(0.62 * absf(u * 2 - 1) - 0.12, 0.02) + randf() * 0.12
			var spot := from
			spot[axis] += lerpf(ends[1], ends[2], u)
			spot.y = high / 2
			var lump := Vector3(0.3, high, 0.3)
			lump[2 - axis] = Arena.PARAPET_W * randf_range(0.7, 0.98)
			teeth.append([Transform3D(Basis(Vector3.UP, randf_range(-0.1, 0.1)), spot), lump, Arena.matte((stone * randf_range(0.6, 1.0)).clamp())])
		Arena.batch(arena.level, teeth)
		var out := Vector3.ZERO
		out[2 - axis] = signf(shape.position[2 - axis] - arena.city.middle[2 - axis])
		var broken: Vector3 = shape.position
		broken[axis] += (ends[1] + ends[2]) / 2
		clear_away(arena, broken, (ends[2] - ends[1]) / 2 + 0.3, axis)
		if flies:
			for k in 5:
				var lump := Vector3(randf_range(0.3, 0.8), randf_range(0.25, 0.6), randf_range(0.3, 0.6))
				var spot: Vector3 = broken + arena.level.position + Vector3.UP * randf_range(0, 0.7)
				spot[axis] += randf_range(-0.4, 0.4) * wide
				var paint := Arena.matte((stone * [0.6, 0.75, 0.9][k % 3]).clamp())
				arena.gib_body(Arena.mesh_box(lump, paint), Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf())), spot), AABB(-lump / 2, lump), out * randf_range(3, 9) + Vector3.UP * randf_range(1, 5), paint)
			dust(arena, broken + arena.level.position + Vector3.UP * 0.5, 1.6)
		return true
	return false

# A lamp or whatever else stood on it goes too.
static func clear_away(arena: Node3D, at: Vector3, reach: float, axis: int) -> void:
	for n in arena.level.get_children():
		if n is OmniLight3D or n is MeshInstance3D and n.mesh is BoxMesh and maxf(n.mesh.size.x, n.mesh.size.z) < 0.7 and n.position.y > Arena.PARAPET_H - 0.1:
			var off: Vector3 = n.position - at
			if absf(off[axis]) < reach and absf(off[2 - axis]) < 1.1 and off.y < 3:
				n.queue_free()

static func dust(arena: Node3D, at: Vector3, much: float) -> void:
	var stone := rubble_look(arena)
	for k in 3:
		var d = arena.burst(at, [stone.lightened(0.15), stone.darkened(0.2), stone.darkened(0.45)][k], int(22 * much), [0.3, 0.2, 0.09][k] * minf(much, 1.5))
		d.direction = Vector3.UP
		d.spread = 80
		d.slowest = 1.0
		d.fastest = [4.5, 7.0, 10.0][k] * sqrt(much)
		d.damping = [6.0, 6.0, 1.0][k]
		d.gravity = [0.3, -1.0, -12.0][k]
		d.life = [1.5, 1.2, 1.1][k]
		d.smallest = 0.35
		d.shrinks = k < 2
