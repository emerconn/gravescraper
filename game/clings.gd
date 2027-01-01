extends RefCounted
# Whatever is on a wall, a crate, a ceiling or a piece of the floor goes with the wall, the crate, the ceiling or the floor, and comes down where the player can see:
# rags, tape, chains, lamps, the light of what glowed there, arrows, bodies (issues 63 and 64). And blood, soot and holes land on what the player sees, and never on the
# invisible front of a solid box (`shown`; issue 60). holes.gd and breaks.gd say what breaks. Each friend's game works all of this out alone.

const Arena := preload("res://game/arena.gd")
const Shell := preload("res://game/shell.gd")
const WIDE := 0.3 # metres both ways: what is smaller takes no blood, and the blood lands behind
const HEAPS := 30 # that lie there at most, of what hung on walls
const OVER := 1 # the key of a cell's ceiling
const UNDER := -1 # and of whatever lies on the cell's floor

var arena: Node3D
var roof_due := false # a wall fell or a piece of ceiling came down, so other pieces may hang from nothing
var falling: Array[Vector2i] = [] # pieces of ceiling that nothing holds
var skins := {} # cell: what the player sees of the wall or the crate there, [[into the box, half the size, out of the box], ...]

func _init(from: Node3D) -> void:
	arena = from

# The player is on another floor.
func moves_in() -> void:
	skins.clear()
	falling.clear()
	roof_due = false

# A piece of ceiling that no wall, no door and no window holds any more comes down, a panel in every other step.
func step() -> void:
	if not arena.shell or arena.city.kaboom.sweeping():
		return
	if roof_due and falling.is_empty() and Engine.get_physics_frames() % 15 == 0:
		roof_due = false
		falling = unheld()
	if falling and Engine.get_physics_frames() % 2 == 0:
		arena.shell.drop(falling.pop_back(), Vector3.DOWN)

func unheld() -> Array[Vector2i]:
	var covered: Dictionary = arena.shell.covered
	var held := {}
	var next: Array[Vector2i] = []
	var frames: Dictionary = arena.holes.frames()
	var windows := {} # beside a window
	for cell: Vector2i in frames:
		if arena.holes.kind(cell) == "W":
			for way in Arena.Floors.WAYS:
				windows[cell + way] = true
	for cell: Vector2i in covered:
		if arena.map.get(cell, " ") in ["#", "D"] or cell in windows:
			held[cell] = true
			next.append(cell)
	while next:
		var at: Vector2i = next.pop_back()
		for way: Vector2i in Arena.Floors.WAYS:
			if at + way in covered and at + way not in held:
				held[at + way] = true
				next.append(at + way)
	var out: Array[Vector2i] = []
	for cell: Vector2i in covered:
		if cell not in held:
			out.append(cell)
	return out

# --- What the player sees ---

# The boxes of a wall or a crate that are big enough to be a surface.
func skin(cell: Vector2i) -> Array:
	if cell not in skins:
		skins[cell] = []
		for b: Array in arena.holes.boxes_of(cell):
			var size: Vector3 = b[1]
			if size.x + size.y + size.z - size[size.max_axis_index()] - size[size.min_axis_index()] >= WIDE:
				skins[cell].append([b[0].affine_inverse(), size / 2, b[0]])
	return skins[cell]

# Which wall, crate or frame that is, or nowhere.
func cell_of(at: Vector3) -> Vector2i:
	var here: Vector3 = at - arena.level.global_position
	var cell := Arena.cell_at(here)
	var kind: String = arena.holes.kind(cell)
	var from: float = {"D": Shell.DOOR.y, "W": Shell.SILL, "": INF}.get(kind, -0.05) # under a lintel is the leaf of the door, and under a window the parapet
	if kind == "W" and here.y <= from and here.y > -0.05 and arena.holes.boxes_of(cell).any(func(b: Array) -> bool: return AABB(b[0].origin - b[1] / 2, b[1]).grow(0.05).has_point(here)): # but the post in a corner stands on the floor
		return cell
	return cell if here.y > from and here.y < Arena.WALL_H + 0.05 else Vector2i.MAX

# Like arena.ray, but where the player sees something: a pew is some planks and a lot of air, though solid from end to end, and a wall has holes.
func shown(from: Vector3, to: Vector3) -> Dictionary:
	if arena.upstairs(to): # the next floor, from the stairs
		return arena.up_there("clings", "shown", [from, to])
	var hit: Dictionary = arena.ray(from, to, Arena.WORLD | Arena.ROOF)
	for tries in 3:
		if not hit:
			return hit
		var way := (to - from).normalized()
		var begins: Vector3 = hit.position - way * minf(0.25, from.distance_to(hit.position)) # some of the boxes stand out of what is solid
		if hit.collider.has_meta("steps"): # a smooth ramp, and the player sees steps
			return on_boxes(steps(hit.collider), begins, to + way * 0.3)
		var cell := cell_of(hit.position - hit.normal * 0.02)
		if cell == Vector2i.MAX:
			return hit
		if not arena.level.has_meta("dressed"): # nobody knows yet what the wall will look like, but the wall can break all the same
			hit.cell = cell
			return hit
		var seen := on_skin(cell, begins, to)
		if seen:
			return seen
		var out := begins # behind the wall or the crate
		while cell_of(out) == cell or out == begins:
			out += way * 0.25
			if (to - out).dot(way) <= 0:
				return {}
		hit = arena.ray(out, to, Arena.WORLD | Arena.ROOF)
	return {} # through three gaps, and not to the invisible front of what comes next

# A bullet that ends at the front of a crate, and most of a pew is air: where the player sees the bullet hit.
func surface(at: Vector3, way: Vector3) -> Vector3:
	if arena.upstairs(at):
		return arena.up_there("clings", "surface", [at, way])
	if arena.map.get(cell_near(at + way * 0.02)) != "c" or not arena.level.has_meta("dressed"):
		return at
	var seen := shown(at - way * 0.05, at + way * 2.2)
	return seen.position if seen else at

# The steps of the stairs, on the floor of the stairs.
func steps(ramp: Node3D) -> Array:
	return ramp.get_meta("steps").filter(is_instance_valid).map(func(m: MeshInstance3D) -> Array: return [m.transform.affine_inverse(), m.mesh.size / 2, m.transform])

func on_skin(cell: Vector2i, from: Vector3, to: Vector3) -> Dictionary:
	var out := on_boxes(skin(cell), from, to)
	if not out:
		return out
	out.cell = cell
	return in_hole(cell, out.position, to) if arena.holes.is_gone(cell, out.position - out.normal * 0.02) else out

func on_boxes(boxes: Array, from: Vector3, to: Vector3) -> Dictionary:
	var up: Vector3 = arena.level.global_position
	var best := INF
	var out := {}
	for s: Array in boxes:
		var a: Vector3 = s[0] * (from - up)
		var at: Variant = AABB(-s[1], s[1] * 2).intersects_segment(a, s[0] * (to - up))
		if at == null or a.distance_squared_to(at) >= best:
			continue
		best = a.distance_squared_to(at)
		var side: Vector3 = at / s[1]
		var axis := side.abs().max_axis_index()
		var normal := Vector3.ZERO
		normal[axis] = signf(side[axis])
		out = {position = up + s[2] * at, normal = (s[2].basis * normal).normalized()}
	return out

# From the edge of a hole on, block by block, until a block stands there.
func in_hole(cell: Vector2i, from: Vector3, to: Vector3) -> Dictionary:
	var up: Vector3 = arena.level.global_position
	var step := (to - from).normalized() * 0.06
	var at := from + step
	for k in 60:
		if cell_of(at) != cell or (to - at).dot(step) < 0:
			break
		if not arena.holes.is_gone(cell, at) and skin(cell).any(func(s: Array) -> bool: return AABB(-s[1], s[1] * 2).has_point(s[0] * (at - up))):
			var size: float = arena.holes.SIZE
			var before := ((at - step - up) / size).floor()
			var to_block := ((at - up) / size).floor() - before
			for axis in 3:
				if to_block[axis]:
					var normal := Vector3.ZERO
					normal[axis] = -signf(step[axis])
					at[axis] = up[axis] + (before[axis] + float(step[axis] > 0)) * size
					return {position = at, normal = normal, cell = cell}
			return {position = at, normal = -step.normalized(), cell = cell}
		at += step
	return {}

# --- What is noted down when a floor is dressed ---

# Something that isn't one of the wall's boxes. key: the cell, and OVER for the ceiling, UNDER for the floor or 0 for the wall. at: where, for the nearest block of the wall.
static func note(root: Node3D, key: Vector3i, at: Vector3, light: Light3D, parts := []) -> void:
	if not root.has_meta("clings"):
		root.set_meta("clings", {})
	root.get_meta("clings").get_or_add(key, []).append([at, light, parts])

# --- What lets go ---

# A wall or a crate has lost blocks. all: nothing is left. way: which way everything goes, or nothing when all of that happened long ago.
func lets_go(cell: Vector2i, way: Vector3, all := true) -> void:
	if all:
		skins.erase(cell)
		roof_due = roof_due or arena.map.get(cell) != "c"
	var gone := func(at: Vector3) -> bool: return all or arena.holes.is_gone(cell, at + arena.level.global_position)
	for m: MultiMeshInstance3D in hung():
		unhook(m, cell, func(b: Array) -> bool: return b[3].a < 0 and gone.call(b[1].origin), way) # less than 0: against a wall, and not on a walkway over the wall
	goes_out(Vector3i(cell.x, 0, cell.y), way, gone)
	if arena.shell:
		arena.shell.teeth_go(cell, gone, way)
	if not all:
		arena.stains.strips(cell)
	if way:
		loosens(cell, way, gone)

func hung(on: Node3D = arena.level) -> Array:
	return arena.get_tree().get_nodes_in_group("hangs").filter(func(m: Node) -> bool: return on.is_ancestor_of(m))

# What hung there comes down in one piece: the rows swing out, fall and lie on the floor (`going` in flutter.gd).
func unhook(m: MultiMeshInstance3D, cell: Vector2i, loose: Callable, way: Vector3) -> void:
	var stays := []
	var falls := []
	for b: Array in m.get_meta("on").get(cell, []):
		if loose.call(b):
			falls.append(b.slice(1))
			m.multimesh.set_instance_transform(b[0], Transform3D(Basis.from_scale(Vector3.ZERO), b[1].origin))
		else:
			stays.append(b)
	if falls:
		m.get_meta("on")[cell] = stays
		if way:
			arena.flutter.falls(falls)

# Whatever is tied to something else than a wall, a parapet for example. here: where, on the floor.
func unties(here: AABB, way: Vector3, on: Node3D = arena.level) -> void:
	for m: MultiMeshInstance3D in hung(on):
		for cell: Vector2i in m.get_meta("on"):
			unhook(m, cell, func(b: Array) -> bool: return here.has_point(b[1].origin), way)

# The lamps there, and the light of whatever glowed there.
func goes_out(key: Vector3i, way := Vector3.ZERO, gone := Callable()) -> void:
	var all: Array = arena.level.get_meta("clings", {}).get(key, [])
	for l: Array in all.duplicate():
		if gone and not gone.call(l[0]):
			continue
		all.erase(l)
		var light: Light3D = l[1] if is_instance_valid(l[1]) and not l[1].is_queued_for_deletion() else null # lightning may have smashed the lamp
		if light:
			arena.rush.lamps = arena.rush.lamps.filter(func(o: Dictionary) -> bool: return not is_same(o.get("light"), light))
			arena.rush.held.erase(light)
		if l[2] and way:
			lamp_falls(light, l[2].filter(func(m: Variant) -> bool: return is_instance_valid(m)), way)
			continue
		if light:
			light.queue_free()
		for m: Variant in l[2]:
			Arena.rid(m)

# The lamp comes off the wall, lights the room from below for a moment, and bursts.
func lamp_falls(light: Light3D, parts: Array, way: Vector3) -> void:
	for m: MeshInstance3D in parts:
		var size: Vector3 = m.mesh.size
		var piece: RigidBody3D = arena.gib_body(Arena.mesh_box(size, m.material_override), Transform3D(Basis(), m.global_position), AABB(-size / 2, size), way * randf_range(0.6, 1.6) + Vector3.UP * randf_range(0.2, 1.2), m.material_override)
		piece.get_child(-1).name = "look"
		if m == parts[-1] and light:
			light.set_meta("piece", piece)
		m.queue_free()
	if not light:
		return
	arena.play("lamp_yanked", light.global_position)
	var secs := sqrt(maxf(light.position.y, 0.5) / 4.9)
	var down := light.create_tween()
	down.tween_property(light, "position:y", 0.4, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	down.tween_callback(func() -> void:
		var at := light.global_position
		arena.play("lamp_bursts", at)
		arena.only_here(func() -> void:
			for k in 2:
				var sparks: Variant = arena.burst(at, [Color("ffd890"), light.light_color][k], [46, 20][k], [0.035, 0.07][k])
				sparks.shine = 5.0 - k * 2
				sparks.fastest = 7.0
				sparks.life = 0.9))
	for k in 3: # the lamp struggles
		down.tween_property(light, "light_energy", 0.0, 0.05)
		down.tween_property(light, "light_energy", light.light_energy * (0.9 - k * 0.25), 0.07)
	down.tween_callback(func() -> void:
		var piece: Variant = light.get_meta("piece")
		if is_instance_valid(piece):
			piece.get_node("look").material_override = arena.slate
		light.queue_free())

# What sticks in the wall, lies on the wall or is nailed to the wall.
func loosens(cell: Vector2i, way: Vector3, gone: Callable) -> void:
	var up: Vector3 = arena.level.global_position
	for arrow: Node3D in arena.get_tree().get_nodes_in_group("arrows"):
		var tip := arrow.global_position - arrow.global_basis.z * 0.12
		if arrow.is_queued_for_deletion() or cell_near(tip) != cell or not gone.call(tip - up):
			continue
		var who: Variant = arrow.stuck_in
		if not who:
			arena.breaks.drops(arrow, up.y)
		elif is_instance_valid(who) and who.stake: # nailed there alive
			who.limp()
		elif is_instance_valid(who) and who.pieces and who.pieces[0].get("part") and who.pieces[0].part.freeze:
			who.pieces[0].part.freeze = false
			who.pieces[0].part.apply_central_impulse((way + Vector3.UP) * who.pieces[0].part.mass)
	var middle: Vector3 = arena.cell_center(cell.x, cell.y) + up
	for b: Variant in arena.get_tree().get_nodes_in_group("gibs") + arena.get_tree().get_nodes_in_group("bodies").reduce(func(all: Array, e: Node) -> Array: return all + e.parts, []):
		if is_instance_valid(b) and b.sleeping and absf(b.position.x - middle.x) < 1.6 and absf(b.position.z - middle.z) < 1.6: # whatever lies still doesn't notice that something is gone
			b.sleeping = false

func cell_near(at: Vector3) -> Vector2i:
	return Arena.cell_at(at)

# Whatever lies or stands on the floor there breaks: a dead tree, bones, a light in the floor. way: which way the pieces fly.
func tramples(cell: Vector2i, way: Vector3) -> void:
	goes_out(Vector3i(cell.x, UNDER, cell.y))
	var litter: Dictionary = arena.level.get_meta("litter", {})
	if cell in litter:
		arena.breaks.crumble(litter[cell], arena.cell_center(cell.x, cell.y), way, arena.level.global_position.y)
		litter.erase(cell)

# A piece of the floor has been torn out.
func floor_goes(cell: Vector2i) -> void:
	tramples(cell, Vector3.ZERO)
	var middle: Vector3 = arena.cell_center(cell.x, cell.y)
	for m: MultiMeshInstance3D in arena.get_tree().get_nodes_in_group("heaps"): # rags and chains that lie there from a wall
		var box: AABB = m.custom_aabb
		if arena.level.is_ancestor_of(m) and cell_near(box.get_center()) == cell:
			m.remove_from_group("heaps")
			var down := m.create_tween()
			down.tween_property(m, "position:y", m.position.y - 40, 2.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			down.tween_callback(m.queue_free)
	arena.breaks.let_fall(AABB(middle + arena.level.global_position - Vector3(1, Arena.SLAB_H, 1), Vector3(2, Arena.SLAB_H + 0.3, 2)), Vector3.ZERO, true, arena.level.global_position.y - Arena.FLOOR_H)
