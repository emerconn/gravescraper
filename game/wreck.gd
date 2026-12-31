extends RefCounted
# What bosses do to the roof: cracks, pits, and pieces torn out of the parapet and the floor. All the damage belongs to the damaged floor
# and goes with the floor. Nobody can fall where something is missing, because the invisible fence stays, but what the player throws can.
# With friends each machine does the damage alone (deed in enemy.gd). `list` is for a friend who comes later.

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
				"worm": arena.Worm.Tunnel.mouth(arena, w[1])
				"arch": arena.Worm.Tunnel.arch(arena, w[1], w[2])
				"hole":
					var lump := hole(arena, w[1])
					if lump:
						lump.queue_free()

# What's put back where something was torn out. The patch has a separate physics body: whatever is added to the body of the whole floor
# makes physics put all of that together again, which took 4 ms.
static func patches(arena: Node3D) -> Node3D:
	var root: Node3D = arena.level.get_node_or_null("patches")
	if not root:
		root = Node3D.new()
		root.name = "patches"
		arena.level.add_child(root)
	return root

# All the solid shapes of this floor, and everything the player sees of the shapes.
static func shapes(arena: Node3D) -> Array:
	var all := []
	for root: Node3D in [arena.level, patches(arena)]:
		var solid: Node3D = root.get_node_or_null("solid%d" % Arena.WORLD)
		if solid:
			all.append_array(solid.get_children())
	return all

static func boxes(arena: Node3D) -> Array:
	return arena.level.get_children() + patches(arena).get_children()

static func rubble_look(arena: Node3D) -> Color:
	return Color(arena.Floors.theme(arena.tower_seed, maxi(arena.wave, 1)).stone)

# Whether this cell can be torn out: nobody and nothing on the cell or next to the cell, and never where players and enemies have to get past.
static func can_tear(arena: Node3D, c: Vector2i) -> bool:
	if arena.Floors.kept_clear(c, arena.wave) or not range(9).all(func(k: int) -> bool: return arena.map.get(c + Vector2i(k % 3 - 1, k / 3 - 1), " ") == "."):
		return false
	var at: Vector3 = arena.cell_center(c.x, c.y) + arena.level.position
	return arena.player.position.distance_to(at) > 3.0 and (not arena.coop or arena.coop.mates.values().all(func(m: Node3D) -> bool: return m.global_position.distance_to(at) > 3.0)) \
		and arena.get_tree().get_nodes_in_group("shops").all(func(s: Node3D) -> bool: return s.global_position.distance_to(at) > 3.0)

# Takes a cell out of the slab, and lays the rest of the slab anew around the cell. Returns what the floor there is made of, or null if there is no slab.
static func cut(arena: Node3D, c: Vector2i) -> Material:
	var middle: Vector3 = arena.cell_center(c.x, c.y)
	for shape: CollisionShape3D in shapes(arena):
		var size: Vector3 = shape.shape.size
		var off := (middle - shape.position).abs()
		if shape.disabled or absf(size.y - Arena.SLAB_H) > 0.01 or absf(shape.position.y + Arena.SLAB_H / 2) > 0.01 or off.x > size.x / 2 or off.z > size.z / 2:
			continue
		var look: Material
		for m in boxes(arena):
			if m is MeshInstance3D and m.position.is_equal_approx(shape.position) and m.mesh is BoxMesh and m.mesh.size.is_equal_approx(size):
				look = m.material_override
				m.queue_free()
				break
		if not look:
			return null
		shape.disabled = true
		var whole := Rect2(shape.position.x - size.x / 2, shape.position.z - size.z / 2, size.x, size.z)
		var out := Rect2(middle.x - Arena.CELL / 2, middle.z - Arena.CELL / 2, Arena.CELL, Arena.CELL)
		for r: Rect2 in [Rect2(whole.position, Vector2(out.position.x - whole.position.x, whole.size.y)), Rect2(out.end.x, whole.position.y, whole.end.x - out.end.x, whole.size.y),
				Rect2(out.position.x, whole.position.y, out.size.x, out.position.y - whole.position.y), Rect2(out.position.x, out.end.y, out.size.x, whole.end.y - out.end.y)]:
			if r.size.x > 0.01 and r.size.y > 0.01:
				arena.builder.slab(patches(arena), r, look)
		arena.map[c] = " "
		arena.grid.set_point_solid(c)
		return look
	return null

# Tears a cell out of the floor, and returns the lump. What's left is a hole the player can see down, and throw enemies into.
static func hole(arena: Node3D, at: Vector3) -> Node3D:
	var c: Vector2i = arena.cell_of(at)
	var look: Material = cut(arena, c) if arena.map.get(c) == "." else null
	if look:
		var middle: Vector3 = arena.cell_center(c.x, c.y)
		list(arena).append(["hole", at, 1.0])
		var high: float = Arena.FLOOR_H if not arena.rig or Vector3i(c.x, 1, c.y) not in arena.rig.rig.decks else arena.Rig.HIGH - 0.4 # never through a walkway, or an invisible wall stands up there (the user)
		arena.box(patches(arena), middle + Vector3.UP * high / 2, Vector3(Arena.CELL, high, Arena.CELL), null, Arena.FENCE)
		var stone := rubble_look(arena)
		var all := [[Transform3D(Basis(), middle + Vector3.DOWN * (Arena.SLAB_H - 0.03)), Vector3(Arena.CELL, 0.02, Arena.CELL), arena.pit]]
		var rng := Arena.seeded(hash(c))
		for k in 26: # the hole's broken edge, and what held the floor together
			var side := k % 4
			var along := rng.randf_range(-0.95, 0.95)
			var edge := Vector3(along, 0, 0.97).rotated(Vector3.UP, side * PI / 2)
			if k % 4 == 3:
				all.append([Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf(), rng.randf_range(-0.6, 0.6))), middle + edge * 0.9 + Vector3.DOWN * rng.randf_range(0.0, 0.2)), Vector3(0.03, 0.03, rng.randf_range(0.5, 1.0)), Arena.matte(Color("5a3a28"))])
			else:
				var lump := Vector3(rng.randf_range(0.15, 0.45), rng.randf_range(0.1, 0.32), rng.randf_range(0.15, 0.4))
				all.append([Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))), middle + edge + Vector3.DOWN * rng.randf_range(-0.05, 0.25)), lump, Arena.matte((stone * rng.randf_range(0.5, 1.0)).clamp())])
		Arena.batch(arena.level, all)
		dust(arena, middle + arena.level.position, 1.3)
		var lump := Node3D.new()
		for k in 6:
			var part := Arena.mesh_box(Vector3(randf_range(0.6, 1.2), randf_range(0.35, 0.5), randf_range(0.6, 1.2)), look if k < 3 else Arena.matte((stone * randf_range(0.5, 0.9)).clamp()), Vector3(randfn(0, 0.35), randfn(0, 0.1), randfn(0, 0.35)))
			part.rotation = Vector3(randfn(0, 0.2), randf() * TAU, randfn(0, 0.2))
			lump.add_child(part)
		lump.position = middle + arena.level.position
		arena.game.add_child(lump)
		if arena.level.has_meta("dressed"):
			arena.clings.floor_goes(c)
		return lump
	return null

# Thin black lines that all go through one place.
static func cracks(arena: Node3D, at: Vector3, reach: float, many := 9, told := false) -> void: # told: only this machine knows, so friends are told
	for i in many:
		var a := i * PI / many + randf_range(-0.15, 0.15)
		var off := Vector3(cos(a), 0, sin(a)) * randf_range(-0.2, 0.2) * reach
		(arena.mark if told else arena.splat).call(at + off, Vector3.UP, reach * randf_range(0.7, 1.5), Color("0b0a09"), 0.03)

# A hole an enemy came up through. The floor can't be seen through there, but black among the broken slabs looks like a hole.
static func pit(arena: Node3D, at: Vector3, wide: float) -> void:
	list(arena).append(["pit", at, wide])
	var root := Node3D.new()
	root.position = at - arena.level.position
	arena.level.add_child(root)
	var rng := Arena.seeded(hash([snappedf(at.x, 0.5), snappedf(at.z, 0.5)]))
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
		if k % 3 == 0: # what held the floor together
			var bent := lean * Basis(Vector3.RIGHT, rng.randf_range(0.4, 1.3))
			all.append([Transform3D(bent, out * wide * 0.44 + Vector3.UP * 0.3), Vector3(0.03, rng.randf_range(0.5, 1.1), 0.03), Arena.matte(Color("5a3a28"))])
		all.append([Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * 3), out * wide * rng.randf_range(0.6, 0.95) + Vector3.UP * 0.05), Vector3.ONE * rng.randf_range(0.08, 0.22), Arena.matte((stone * rng.randf_range(0.5, 1.0)).clamp())])
	Arena.batch(root, all)

# A way through the invisible fence, so wide. at: on this floor, where the floor ends. across: along the edge.
static func opens_fence(arena: Node3D, at: Vector3, across: Vector3, wide: float) -> void:
	var axis := 0 if absf(across.x) > 0.5 else 2
	for root: Node3D in [arena.level, patches(arena)]:
		var fence: Node = root.get_node_or_null("solid%d" % Arena.FENCE)
		for shape: CollisionShape3D in fence.get_children() if fence else []:
			var size: Vector3 = shape.shape.size
			var off: Vector3 = at - shape.position
			if shape.disabled or absf(off[2 - axis]) > 0.7 or absf(off[axis]) > size[axis] / 2 or size[axis] < wide - 0.1:
				continue
			shape.disabled = true
			for side: int in [-1, 1]:
				var ends := [off[axis] + side * wide / 2, side * size[axis] / 2]
				if absf(ends[1] - ends[0]) > 0.05 and (ends[1] - ends[0]) * side > 0:
					var part := size
					part[axis] = absf(ends[1] - ends[0])
					var middle := shape.position
					middle[axis] += (ends[0] + ends[1]) / 2
					arena.box(patches(arena), middle, part, null, Arena.FENCE)
			break

# Tears a piece out of the parapet near here. Returns whether there was one.
static func gap(arena: Node3D, at: Vector3, wide: float, flies := true) -> bool:
	var here: Vector3 = at - arena.level.position
	for shape: CollisionShape3D in shapes(arena):
		var size: Vector3 = shape.shape.size
		if shape.disabled or absf(size.y - Arena.PARAPET_H - Arena.SLAB_H) > 0.01 or minf(size.x, size.z) > Arena.PARAPET_W + 0.01:
			continue
		var axis := 0 if size.x > size.z else 2
		var off: Vector3 = here - shape.position
		if absf(off[2 - axis]) > 1.2 or absf(off[axis]) > size[axis] / 2 + 0.5:
			continue
		list(arena).append(["gap", at, wide])
		var look: Material
		for m in boxes(arena):
			if m is MeshInstance3D and m.position.is_equal_approx(shape.position) and m.mesh is BoxMesh and m.mesh.size.is_equal_approx(size):
				look = m.material_override
				m.queue_free()
				break
		shape.disabled = true
		var ends := [-size[axis] / 2, clampf(off[axis] - wide / 2, -size[axis] / 2, size[axis] / 2), clampf(off[axis] + wide / 2, -size[axis] / 2, size[axis] / 2), size[axis] / 2]
		for k: int in [0, 2]: # what's left of the parapet on both sides
			var long: float = ends[k + 1] - ends[k]
			if long < 0.2:
				continue
			var part := size
			part[axis] = long
			var middle := shape.position
			middle[axis] += (ends[k] + ends[k + 1]) / 2
			arena.box(patches(arena), middle, part, look)
		var stone := rubble_look(arena)
		var teeth := []
		var from := Vector3(shape.position.x, 0, shape.position.z)
		var n := int((ends[2] - ends[1]) / 0.28)
		var out := Vector3.ZERO
		out[2 - axis] = signf(shape.position[2 - axis] - arena.city.middle[2 - axis])
		for k in n: # and of the piece: the broken ends of the wall, down to the foot of the wall, and between the ends small rubble on the floor. Stones over nothing hung before
			# the face of a player at the edge (the user)
			var u := (k + 0.5) / n
			var aside := absf(u * 2 - 1)
			if wide > 4 and aside < 0.75: # wide enough to look down through
				continue
			var ends_here := aside > 0.6
			var high := maxf(0.75 * (aside - 0.6) / 0.4, 0.04) + randf() * 0.12 if ends_here else randf_range(0.05, 0.2)
			var spot := from
			spot[axis] += lerpf(ends[1], ends[2], u)
			var lump := Vector3(0.3, high, 0.3)
			if ends_here:
				lump.y += Arena.SLAB_H
				lump[2 - axis] = Arena.PARAPET_W * randf_range(0.7, 0.98)
				arena.level.set_meta("stubs", arena.level.get_meta("stubs", []) + [spot])
			else:
				spot -= out * (Arena.PARAPET_W / 2 + randf_range(0.15, 0.4))
				lump = Vector3(randf_range(0.12, 0.3), high, randf_range(0.12, 0.3))
			spot.y = high - lump.y / 2
			teeth.append([Transform3D(Basis(Vector3.UP, randf_range(-0.1, 0.1) if ends_here else randf() * TAU), spot), lump, Arena.matte((stone * randf_range(0.6, 1.0)).clamp())])
		Arena.batch(arena.level, teeth)
		for u in range(floori(ends[1] * 2), ceili(ends[2] * 2) + 1) if flies else []: # the window over that piece stood on the piece
			var spot := shape.position
			spot[axis] += clampf(u / 2.0, ends[1] + 0.1, ends[2] - 0.1)
			if arena.holes.kind(arena.holes.cell_at(spot)) == "W":
				arena.holes.falls(arena.holes.cell_at(spot), out)
		var broken: Vector3 = shape.position
		broken[axis] += (ends[1] + ends[2]) / 2
		clear_away(arena, broken, (ends[2] - ends[1]) / 2 + 0.3, axis)
		var reach := Vector3.ONE * 1.0
		reach[axis] = (ends[2] - ends[1]) / 2 + 0.1
		reach.y = 2.4
		arena.clots.soon()
		if arena.level.has_meta("dressed"):
			arena.clings.unties(AABB(broken - reach, reach * 2), out if flies else Vector3.ZERO)
		else: # torn out before the player came: what hangs there comes off as soon as the floor is dressed (mason.gd)
			arena.level.set_meta("bare", arena.level.get_meta("bare", []) + [AABB(broken - reach, reach * 2)])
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

# A lamp or whatever else stood on the parapet goes too.
static func clear_away(arena: Node3D, at: Vector3, reach: float, axis: int) -> void:
	for n in boxes(arena):
		if n is OmniLight3D or n is MeshInstance3D and n.mesh is BoxMesh and maxf(n.mesh.size.x, n.mesh.size.z) < 0.7 and n.position.y > Arena.PARAPET_H - 0.1:
			var off: Vector3 = n.position - at
			if absf(off[axis]) < reach and absf(off[2 - axis]) < 1.1 and off.y < 3:
				n.queue_free()
				if n is OmniLight3D: # and no tide puts that lamp out any more
					arena.rush.lamps = arena.rush.lamps.filter(func(l: Dictionary) -> bool: return not is_same(l.get("light"), n))
					arena.rush.held.erase(n)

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
