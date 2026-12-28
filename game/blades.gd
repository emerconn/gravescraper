extends RefCounted
# Blades: whatever cuts an enemy along a plane. The dead fall into halves, the living lose what lies over the cut or get a deep wound, and a chain between two
# arrows takes the halves along. gore.gd cuts the blocks (`Gore.cut`).
# Every function takes the enemy. Call the enemy's own function where enemy.gd has one of the same name (wounds.gd says why).

const Arena := preload("res://game/arena.gd")
const Enemy := preload("res://game/enemy.gd")
const Gore := preload("res://game/gore.gd")
const Innards := preload("res://game/innards.gd")
const Ragdoll := preload("res://game/ragdoll.gd")
const Wounds := preload("res://game/wounds.gd")

# Cuts the whole body along a plane: chest, head and whatever limbs are in the way. For the dead, who can be cut again.
static func slice(e: Enemy, plane: Plane, way: Vector3) -> void:
	if e.arena.coop and not e.arena.quiet:
		e.arena.coop.sliced(e, plane, way)
	if e.parts:
		Ragdoll.gather(e)
	e.sliced = true
	if plane.normal.y < 0:
		plane = -plane
	var halves := {} # upper: lower
	for k in e.pieces.size():
		var torso := e.pieces[k]
		if torso.root != Vector3.ZERO or torso.has("gone"):
			continue
		var under := Gore.cut(torso, -plane)
		if not under:
			continue
		var joint := Node3D.new()
		e.body.add_child(joint)
		joint.global_transform = torso.node.global_transform
		var m := MeshInstance3D.new()
		m.mesh = torso.mesh.mesh # both halves look whole until the meshes of the halves are ready
		m.material_override = e.skin
		joint.add_child(m)
		m.global_transform = torso.mesh.global_transform
		under.merge({mesh = m, node = joint, home = e.body}, true)
		torso.mass /= 2
		under.mass = torso.mass
		var n := e.pieces.size()
		halves[k] = n
		e.pieces.append(under)
		for piece in e.pieces: # each half keeps the pieces that hang from the half
			if piece.get("on", -1) == k and not plane.is_point_over(piece.mesh.global_transform * piece.hinge):
				piece.on = n
		if torso.has("on"): # hips: each half goes with the matching half of the chest, or the lower half just drops
			var over: bool = plane.is_point_over(torso.mesh.global_transform * torso.hinge)
			if torso.on in halves or halves.values().has(torso.on):
				var chest: int = torso.on if torso.on in halves else halves.find_key(torso.on)
				torso.on = chest
				under.on = halves[chest]
			else:
				(under if over else torso).erase("on")
		Wounds.redraw(e, k)
		Wounds.redraw(e, n)
		bleed_from_cut(e, torso)
		bleed_from_cut(e, under)
	for i in range(1, e.own):
		var piece := e.pieces[i]
		if piece.has("gone") or not e.is_limb(i) and i != 1:
			continue
		var hinge_over := plane.is_point_over(piece.mesh.global_transform * piece.hinge)
		var on := e.pieces[piece.on]
		if plane.is_point_over(on.mesh.global_transform * Gore.bounds(on).get_center()) != hinge_over: # cut right at the joint
			e.sever(i, way * 3 + Vector3.UP * randf_range(2, 4.5))
		else:
			cut_limb(e, i, -plane if hinge_over else plane, way)
	e.limp(not e.shattered)
	for b in e.parts:
		if plane.is_point_over(b.position):
			b.linear_velocity += plane.normal * 1.6 + way * 2.5 + Vector3.UP * 1.2
		else:
			b.linear_velocity -= plane.normal * 1.2
	e.pours_out(e.pieces[0].mesh.global_position, (way + Vector3.UP * 0.3).normalized(), 2.5)
	e.arena.play("rip", e.position)
	e.arena.play("crack", e.position)
	Arena.Sfx.halves_fall(e, halves)

# Takes off what's over the plane. Returns whether there was anything.
static func cut_limb(e: Enemy, i: int, plane: Plane, way: Vector3) -> bool:
	if e.pieces[i].has("gone"):
		return false
	var off := Gore.cut(e.pieces[i], plane)
	if not off:
		return false
	var with := Wounds.hanging_from(e, i).filter(func(j: int) -> bool: return plane.is_point_over(e.pieces[j].mesh.global_transform * e.pieces[j].hinge))
	var goes := plane.normal * 1.5 + way * randf_range(2, 4) + Vector3.UP * randf_range(1.5, 3.5)
	var fell = e.arena.add_gib(off, off.cells, goes, with.map(func(j: int) -> Dictionary: return e.pieces[j]))
	e.arena.Graft.comes_off(fell, e, i, [off] + with.map(func(j: int) -> Dictionary: return e.pieces[j]), goes)
	e.arena.rest.keep(fell, e, i, [off] + with.map(func(j: int) -> Dictionary: return e.pieces[j]))
	for j: int in with:
		e.vanish(e.pieces[j])
	Wounds.redraw(e, i)
	bleed_from_cut(e, e.pieces[i])
	Innards.cut_through(e, e.pieces[i], fell)
	return true

# A chain between two arrows goes through the zombie. off: where, from the zombie's position. normal and way: the cut, and where the chain goes on to.
# The parts that the chain cuts off go along with the chain.
static func halve(e: Enemy, off: Vector3, normal: Vector3, way: Vector3, hurts: int, fast: float) -> void:
	if normal.y < 0:
		normal = -normal
	if e.health > 0:
		var level := normal.y > 0.7
		var at_legs := off.y < 0.72 * e.size
		if level and e.clings_on(hurts, 0.5 if at_legs else 0.12, not at_legs, way):
			return
		e.sliced = true
		e.dragged = true # so the zombie stays standing until the cut, because going limp twice takes too long
		e.hurt(hurts)
		e.dragged = false
		if e.health > 0: # too strong for that
			e.sliced = false
			e.gash(Plane(normal, e.position + off), way)
			e.stagger(way, 16)
			e.jolt = (e.jolt + Vector3(0.6, randf_range(-0.6, 0.6), randf_range(-0.4, 0.4))).limit_length(0.9)
			return
		if e.dying > 0 and level and off.y > (Enemy.HEAD_Y + 0.08) * e.size: # only the head, and the rest hasn't noticed yet
			if cut_limb(e, 1, Plane(normal, e.position + off), way * 2):
				e.death = "headless"
				e.dying = Enemy.DEATHS.headless * randf_range(0.5, 1.2)
				return
	elif e.burst or e.pieces.size() > e.own + 4 or not e.is_in_group("bodies"):
		return
	if e.rising <= 0 and not e.shattered:
		e.arena.later.push_front([e.get_instance_id(), "part_ways", [off, normal, way, fast]])

static func part_ways(e: Enemy, off: Vector3, normal: Vector3, way: Vector3, fast: float) -> void:
	if e.burst or not e.is_in_group("bodies"):
		return
	var plane := Plane(normal, e.position + off)
	e.slice(plane, way)
	if not e.parts or fast < 12:
		return
	way.y = 0
	e.toss = way.normalized() * minf(fast * 0.55, 24) * randf_range(0.8, 1.1)
	e.toss_time = randf_range(0.25, 0.4)
	e.dragged = true
	for b in e.parts:
		b.linear_velocity += e.toss * (0.9 if plane.is_point_over(b.position) else 0.25)

static func bleed_from_cut(e: Enemy, piece: Dictionary) -> void:
	var plane: Plane = piece.cuts[-1]
	e.arena.stains.bleed(piece.mesh, plane.project(Gore.bounds(piece).get_center()), plane.normal, 1.5)

# A slash the zombie survives: deep wounds along the blade, and perhaps an arm or a leg.
static func gash(e: Enemy, plane: Plane, way: Vector3) -> void:
	var from: Vector3 = e.arena.player.camera.global_position
	for k: float in [-0.25, 0.0, 0.25]:
		var hit := e.struck(from, (plane.project(e.pieces[0].mesh.global_position) + way * k * e.size - from).normalized())
		if hit:
			e.wound(hit.piece, hit.on_piece, 90)
	for i: int in [2, 3, 4, 5, 7, 8, 9, 10]:
		var root: Vector3 = e.pieces[i].mesh.global_transform * e.pieces[i].hinge
		var was_lost := e.is_lost(i)
		if randf() < 0.3 and (not e.boss or e.is_arm(i) and randf() < 0.3) and cut_limb(e, i, -plane if plane.is_point_over(root) else plane, way):
			e.arena.play("rip", e.position)
			if e.is_lost(i) and not was_lost:
				e.lose(i)
