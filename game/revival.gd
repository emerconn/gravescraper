extends RefCounted
# Putting a body back together, for the necromancer. The body's parts let go of one another and rise in a spiral, with the body's own loose
# limbs and any scraps lying near, and then slam into place one after the other: hips first, the head last. Each leaves green
# stitches. If the ritual breaks off, whatever isn't done falls down in pieces.

const Arena := preload("res://game/arena.gd")
const Bodies := preload("res://game/bodies.gd")
const Gore := preload("res://game/gore.gd")
const COLOR := Color("18ff4a")
const ORDER := [6, 0, 2, 4, 7, 9, 3, 5, 8, 10, 1] # which piece goes on when
const SPIRAL := 0.3 # when all parts are up there, as a share of the whole ritual
const LAST := 0.94 # when the head goes on
const FLIGHT := 0.17 # how long each part takes from the spiral to the part's place
const FLOAT := 0.5 # metres off the floor

var e: Node3D # the body
var arena: Node3D
var base := Vector3.ZERO # where the body's feet will be
var facing := 0.0
var from := {} # piece: where the piece was lying
var on := {} # pieces that are in place
var clock := 0.0
var whirl: Node
var mark: MeshInstance3D # the circle under the body
var lumps: Array[MeshInstance3D] = [] # what the body's new head is made from
var head_lost := false

func _init(body: Node3D, at_base: Variant = null, turned := 0.0) -> void:
	e = body
	arena = e.arena
	var at: Vector3 = e.parts[0].position
	var under: Dictionary = arena.ray(at, at + Vector3.DOWN * 4, Arena.SOLID)
	base = under.position if under else at + Vector3.DOWN * 0.3
	var to: Vector3 = arena.player.position - base
	facing = atan2(-to.x, -to.z)
	if at_base != null: # the body lies somewhere else on every machine, but gets up in one place
		base = at_base
		facing = turned
	whirl = arena.play("spiral", base + Vector3.UP, 0.82)
	for joint in e.joints:
		joint.queue_free()
	e.joints.clear()
	for i in e.pieces.size():
		if e.pieces[i].has("part"):
			from[i] = e.pieces[i].part.global_transform
			e.pieces[i].part.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			e.pieces[i].part.freeze = true
			e.pieces[i].erase("link")
	head_lost = e.pieces[1].has("gone") and not limbs().has(1)
	mark = Bodies.prop("circlenecromancer", [])
	mark.position = base + Vector3.UP * 0.05
	arena.game.add_child(mark)
	if head_lost: # there's nothing left of the head, so the head comes back from scraps
		for k in 9:
			var lump := Arena.mesh_box(Vector3.ONE * randf_range(0.07, 0.14), Arena.matte([Color("7a9462"), Color("a81616"), Color("d8cdb0")][k % 3]))
			lump.position = base + Vector3(randfn(0, 0.8), 0.05, randfn(0, 0.8))
			arena.game.add_child(lump)
			lumps.append(lump)

# The body's limbs that lie about: piece: what the limb is now.
func limbs() -> Dictionary:
	var found := {}
	for g: Node in e.own_limbs():
		found[g.get_meta("pieces")[0]] = g
	return found

# Where the joint of each piece belongs when the body stands.
func slot(i: int) -> Transform3D:
	var piece: Dictionary = e.pieces[i]
	var home: Transform3D = slot(piece.on) if piece.has("on") else Transform3D(Basis(Vector3.UP, facing).scaled(Vector3.ONE * e.size), base + Vector3.UP * FLOAT)
	return home * Transform3D(Basis.IDENTITY, piece.at)

func step(t: float, delta: float) -> void:
	clock += delta
	e.left = maxf(e.left, 3)
	mark.scale = Vector3.ONE * 0.62 * smoothstep(0, 0.15, t)
	mark.rotation.y -= delta * (1.5 + t * 5)
	var loose := limbs()
	for n in ORDER.size():
		var i: int = ORDER[n]
		var piece: Dictionary = e.pieces[i]
		var what: RigidBody3D = piece.get("part") if piece.has("part") else loose.get(i)
		var to: Transform3D
		if piece.has("part"):
			to = slot(i) * piece.node.transform.affine_inverse()
		elif what: # a limb that had been torn off: the limb's mesh sits inside the loose body
			if i not in from:
				from[i] = what.global_transform
				what.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
				what.freeze = true
				what.collision_layer = 0
			to = slot(i) * piece.mesh.transform * what.get_child(1).transform.affine_inverse()
		elif i == 1 and head_lost:
			to = slot(1) * piece.mesh.transform
		else:
			continue
		var when := lerpf(SPIRAL + FLIGHT, LAST, n / 10.0)
		var here := spiral(n, t)
		if t < when - FLIGHT:
			here = from.get(i, here).interpolate_with(here, smoothstep(0, SPIRAL * 0.9, t - n * 0.006))
		else: # slowly at first, and then very fast
			var u := pow(clampf((t - when + FLIGHT) / FLIGHT, 0, 1), 3)
			here = here.interpolate_with(Transform3D(to.basis.orthonormalized(), to.origin), u)
			if u >= 1:
				var kick := maxf(1 - (t - when) * 22, 0) # the parts that are there already feel the blow
				here = Transform3D(to.basis.orthonormalized(), to.origin + Vector3(randfn(0, 0.02), randfn(0, 0.02), randfn(0, 0.02)) * kick)
				if i not in on:
					on[i] = true
					snap(i, n)
		if what:
			what.global_transform = here
		else:
			for k in lumps.size():
				var spot := here * (Vector3(k % 3 - 1, k / 3 - 1, sin(k * 2.0)) * 0.11 * lerpf(2.6, 1.0, smoothstep(when - FLIGHT, when, t)))
				lumps[k].position = lumps[k].position.lerp(spot, 0.25)
				lumps[k].rotation += Vector3(0.1, 0.13, 0.07)
				lumps[k].visible = 1 not in on
	scraps(t)
	if randf() < 0.5: # the body's blood goes back up
		var b = arena.burst(base + Vector3(randfn(0, 0.5), 0.05, randfn(0, 0.5)), Arena.BLOOD if randf() < 0.7 else COLOR, 5, 0.045)
		b.shine = 0.0 if b.color == Arena.BLOOD else 2.0
		b.direction = Vector3.UP
		b.spread = 12
		b.slowest = 0.6
		b.fastest = 2.2
		b.gravity = 1.5
		b.life = 0.9

# Up and round, each part at a different height.
func spiral(n: int, t: float) -> Transform3D:
	var a := n * 2.4 + clock * (2.2 + t * 4.5)
	var wide := lerpf(1.25, 0.75, t) + sin(clock * 2 + n) * 0.1
	var at := base + Vector3(cos(a) * wide, FLOAT + 0.25 + n * 0.17 + sin(clock * 3.1 + n * 1.7) * 0.12, sin(a) * wide)
	return Transform3D(Basis.from_euler(Vector3(clock * 1.7 + n, clock * 2.3 + n * 2, clock * 1.3)), at)

func snap(i: int, n: int) -> void:
	var piece: Dictionary = e.pieces[i]
	var at: Vector3 = slot(i).origin
	var b = arena.burst(at, COLOR, 16, 0.04)
	b.fastest = 4.5
	b.life = 0.4
	arena.spray(at, Vector3.UP, 0.3)
	arena.play("skull" if i == 1 else "join_bone", at, 0.84 if i in [0, 1, 6] else 1.08)
	arena.player.shake = maxf(arena.player.shake, 0.3 * clampf(1.3 - at.distance_to(arena.player.position) / 9, 0, 1))
	if not piece.has("on"):
		return
	arena.play("stitch", at, 0.95 + n * 0.018)
	# Stitches round the joint. The stitches stay.
	var width: float = minf(piece.size.x, piece.size.z) * 0.5 + 0.012
	for k in 5:
		var a := k * TAU / 5
		var stitch := Arena.mesh_box(Vector3(0.018, 0.1, 0.018), Arena.glow(COLOR, 0.9), piece.hinge * 0.92 + Vector3(cos(a), 0, sin(a)) * width)
		stitch.rotation = Vector3(0, -a, 0.5 if k % 2 else -0.5)
		stitch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.mesh.add_child(stitch)

# Bits of anybody that lie near are sucked in and used up.
func scraps(t: float) -> void:
	if t < SPIRAL * 0.5:
		return
	for g: RigidBody3D in arena.get_tree().get_nodes_in_group("gibs"):
		if g.has_meta("of") or g.freeze or not g.has_meta("flesh"):
			continue
		var to := base + Vector3.UP * (FLOAT + 0.9) - g.position
		if to.length() > 4.5:
			continue
		if to.length() < 0.55:
			arena.burst(g.position, COLOR, 6, 0.035)
			g.remove_from_group("gibs")
			g.queue_free()
			continue
		g.sleeping = false
		g.linear_velocity = g.linear_velocity.lerp((to.normalized() + to.cross(Vector3.UP).normalized() * 0.9) * 6.5, 0.12)

func clean() -> void:
	arena.hush(whirl)
	mark.queue_free()
	for lump in lumps:
		lump.queue_free()
	lumps.clear()

# Broken off: down all the parts come.
func drop() -> void:
	clean()
	if not is_instance_valid(e) or not e.is_inside_tree(): # the whole game is going, or that floor
		return
	for b: Variant in e.parts + limbs().values():
		if not is_instance_valid(b):
			continue
		b.freeze = false
		b.sleeping = false
		b.linear_velocity = Vector3(randfn(0, 1.5), randf_range(-1, 2), randfn(0, 1.5))
		b.angular_velocity = Vector3(randfn(0, 6), randfn(0, 6), randfn(0, 6))
		if b.is_in_group("gibs"):
			b.collision_layer = Arena.DEAD

# The zombie's eyes light up, and the zombie lands on both feet.
func finish() -> void:
	clean()
	e.rise_again()
	var ring = arena.burst(base + Vector3.UP * 0.3, COLOR, 48, 0.05)
	ring.direction = Vector3.UP
	ring.spread = 100
	ring.slowest = 4
	ring.fastest = 9
	ring.damping = 9
	ring.gravity = -1
	arena.play("restart_lung", base)
