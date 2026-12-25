extends Node3D
# The bottomless grave. You throw a small iron casket. Where it lands it springs open and hangs there, and there's nothing in it:
# no bottom, no light. Everybody around is dragged in, one after another, with whatever lies about, and you feel it pull at you
# too. Then it shuts, and what it couldn't keep comes out at once.

const Arena := preload("res://game/arena.gd")
const Vents := preload("res://game/vents.gd")
const OPENS := 0.6 # seconds
const HOLDS := 4.6
const LASTS := HOLDS
const SHUTS := 0.45
const PULL := 11.0 # metres
const YOU := 7.0 # and you
const EATS := 1.5
const BANG := {reach = 5.5, damage = 150}
const BITS := 140
const PAYS := 40 # for each it swallowed
const HIGH := 1.7

var arena: Node3D
var velocity := Vector3.ZERO
var theirs := false # a friend threw it: you only see it
var look: Node3D # the casket, while it flies
var t := -1.0 # seconds since it opened
var flown := 0.0
var core := Node3D.new()
var rings: Array[MultiMeshInstance3D] = [] # two, in different colours
var dust := [] # what circles in it: [how far out, where around, how fast, how high]
var glow := OmniLight3D.new()
var eaten := 0
var next_crate := 0.0
var next_bite := 0.0
var spent := false
var left := HOLDS # seconds it stays open, for the display

# No light comes back from it.
static var black: StandardMaterial3D
static func nothing() -> StandardMaterial3D:
	if not black:
		black = Arena.plain()
		black.albedo_color = Color.BLACK
		black.metallic_specular = 0.0
	return black

static func model() -> Node3D:
	var root := Node3D.new()
	var paint := Arena.Dressing.new({}, 0)
	for b: Array in [[Vector3(0.22, 0.12, 0.34), Vector3.ZERO, "2a2430"], [Vector3(0.24, 0.035, 0.36), Vector3(0, 0.065, 0), "3c3446"], [Vector3(0.05, 0.02, 0.2), Vector3(0, 0.09, 0), "a88642"], [Vector3(0.12, 0.02, 0.05), Vector3(0, 0.09, -0.04), "a88642"], [Vector3(0.25, 0.03, 0.04), Vector3(0, 0, 0.1), "a88642"], [Vector3(0.25, 0.03, 0.04), Vector3(0, 0, -0.1), "a88642"]]:
		root.add_child(Arena.mesh_box(b[0], paint.paint(b[2], 0.6), b[1]))
	for side: float in [-1.0, 1.0]: # something shines out of the crack
		root.add_child(Arena.mesh_box(Vector3(0.012, 0.02, 0.3), Arena.glow(Color("b06bff"), 3), Vector3(side * 0.118, 0.042, 0)))
	return root

func _ready() -> void:
	add_to_group("drones")
	look = model()
	add_child(look)
	for turn: Vector3 in [Vector3.ZERO, Vector3(0.8, 0.6, 0.2), Vector3(0.3, 1.4, 0.9)]: # a ball of blocks, blacker than anything
		var part := Arena.mesh_box(Vector3.ONE, nothing())
		part.rotation = turn
		core.add_child(part)
	core.hide()
	add_child(core)
	for color: String in ["ff8a2a", "9a40ff"]:
		var ring := MultiMeshInstance3D.new()
		ring.multimesh = MultiMesh.new()
		ring.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		ring.multimesh.mesh = Arena.box_mesh(Vector3.ONE)
		ring.multimesh.instance_count = BITS / 2
		ring.material_override = Arena.glow(Color(color), 2.2)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.hide()
		rings.append(ring)
		add_child(ring)
	for i in BITS:
		dust.append([randf(), randf() * TAU, randf_range(0.7, 1.4), randfn(0, 0.25)])
	glow.light_color = Color("a050ff")
	glow.omni_range = 13
	glow.light_energy = 0
	add_child(glow)
	if theirs:
		open()

func _physics_process(delta: float) -> void:
	if t < 0:
		fly(delta)
		return
	t += delta
	left = clampf(OPENS + HOLDS - t, 0, HOLDS)
	if t < OPENS:
		return
	if t < OPENS + HOLDS:
		if not theirs:
			drag(delta)
		tug(delta)
	elif not spent:
		spent = true
		arena.play("lock", position, 0.5, 6)
	elif t > OPENS + HOLDS + SHUTS:
		give_back()

func fly(delta: float) -> void:
	flown += delta
	velocity.y -= 16 * delta
	look.rotation += Vector3(7, 3, 0) * delta
	var to := position + velocity * delta
	var hit: Dictionary = arena.ray(position, to, Arena.SOLID | Arena.ENEMY | Arena.ROOF)
	if hit and hit.normal.y < 0.5 and not hit.collider.has_method("hurt") and flown < 2: # off the wall
		position = hit.position + hit.normal * 0.12
		velocity = velocity.bounce(hit.normal) * 0.35
		arena.play("clack", position, 0.8, 2)
	elif hit or flown > 3:
		position = (hit.position if hit else position) + Vector3.UP * 0.1
		var above: Dictionary = arena.ray(position, position + Vector3.UP * HIGH, Arena.SOLID | Arena.ROOF)
		position.y += HIGH if not above else maxf(above.position.y - position.y - 0.8, 0.4)
		if not theirs and arena.coop:
			arena.coop.net.tell("pit", [position])
		open()
	else:
		position = to

func open() -> void:
	t = 0.0
	rotation = Vector3.ZERO
	look.hide()
	core.show()
	for ring in rings:
		ring.show()
	arena.play("wonder", position, 0.5, 5)
	arena.play("beam", position, 0.4, 10)
	arena.player.shake = maxf(arena.player.shake, 0.6)
	if arena.shell and not theirs:
		arena.shell.shock(position, 4.5)
		arena.shell.open_roof(position, 1.5)

# How far it reaches by now: first those next to it, then everybody.
func reach() -> float:
	return lerpf(3.0, PULL, smoothstep(0, HOLDS * 0.55, t - OPENS))

func drag(delta: float) -> void:
	next_bite -= delta
	var bites := next_bite <= 0
	if bites:
		next_bite = 0.4
	for e in arena.near(position + Vector3.DOWN * 1.2, reach()):
		if e == arena.player.leech:
			continue
		if e.boss or e.slams: # too much of it for the hole, but it loses some
			if bites:
				e.hurt(int(90 * sqrt(arena.Enemy.toughness(arena.wave))))
				if e.health > 0 and not e.boss:
					e.stagger((position - e.position) * Vector3(1, 0, 1), 5)
			continue
		var from: Vector3 = e.parts[0].position if e.parts else e.position + Vector3.UP
		if from.distance_to(position) < EATS or e.kind in ["leech", "crow"]:
			if from.distance_to(position) < EATS * 1.6:
				swallow(e)
			elif e.kind in ["leech", "crow"]:
				e.position = e.position.move_toward(position, delta * 11)
			continue
		if not e.parts:
			e.grab(position)
			arena.play("scream", from, e.throat * 1.2, -2)
		e.held = 0.7
		e.held_at = position
		e.orbit = e.orbit.limit_length(clampf(from.distance_to(position) * 0.4, 0.1, 2.0))
	for b in arena.get_tree().get_nodes_in_group("bodies"):
		if b.rising > 0 or b.is_queued_for_deletion():
			continue
		for part: RigidBody3D in b.parts:
			var off: Vector3 = position - part.position
			if off.length() < reach():
				part.freeze = false
				part.sleeping = false
				part.linear_velocity = part.linear_velocity.lerp(off.normalized() * 11 + off.cross(Vector3.UP).normalized() * 5, 0.09)
		if b.parts and b.parts[0].position.distance_to(position) < EATS:
			gulp(b.parts[0].position)
			b.queue_free()
	for g: RigidBody3D in arena.get_tree().get_nodes_in_group("gibs"):
		var off: Vector3 = position - g.position
		if off.length() < EATS * 0.7:
			g.remove_from_group("gibs")
			g.queue_free()
		elif off.length() < reach():
			g.sleeping = false
			g.linear_velocity = g.linear_velocity.lerp(off.normalized() * 13 + off.cross(Vector3.UP).normalized() * 7, 0.12)
	next_crate -= delta
	if next_crate <= 0:
		next_crate = 0.35
		var here: Vector2i = arena.cell_of(position)
		for x in range(-2, 3):
			for y in range(-2, 3):
				if arena.map.get(here + Vector2i(x, y)) == "c":
					arena.smash(here + Vector2i(x, y), Vector3(-x, 1.5, -y).normalized())
					return

func swallow(e: Node3D) -> void:
	eaten += 1
	gulp(e.position + Vector3.UP)
	e.sliced = true # nothing of it is left to burst
	arena.slay(e) # also one that's still coming out of its host, or it would count as alive for ever
	if is_instance_valid(e):
		e.queue_free()

func gulp(at: Vector3) -> void:
	arena.spray(at, (position - at).normalized(), 1.6)
	arena.play("chunk", position, randf_range(0.6, 0.8), 6)
	arena.play("crack", position, 0.6, 3)

# It pulls at you, too: you can get away, but not standing still.
func tug(delta: float) -> void:
	var me = arena.player
	var off: Vector3 = position - me.position - Vector3.UP
	var far := off.length()
	if far > YOU or me.suit or me.down:
		return
	var much := 1 - far / YOU
	me.velocity += (off * Vector3(1, 0, 1)).normalized() * much * 30 * delta
	me.neck.speed += Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * much * 0.5
	me.shake = maxf(me.shake, much * 0.6)
	if far < 1.7 and me.safe <= 0:
		me.hurt(18, position)

# What it couldn't keep: a push that throws everybody, and one square lump of all it ate.
func give_back() -> void:
	arena.by_itself(arena.show_blast.bind(position, 3.2, "")) # everybody has their own
	arena.play("nuke", position, 1.7, -6)
	if not theirs:
		arena.blast(position, BANG.reach, int(BANG.damage * arena.Enemy.toughness(arena.wave)), false)
		if eaten:
			arena.earn(eaten * PAYS)
			arena.hud.announce("SWALLOWED %d\n+%d" % [eaten, eaten * PAYS])
	if eaten or theirs:
		var size := Vector3.ONE * clampf(0.4 + eaten * 0.06, 0.4, 1.1)
		var lump := Arena.mesh_box(size, Arena.matte(Color("6a0c0c")))
		for k in 7:
			lump.add_child(Arena.mesh_box(size * randf_range(0.2, 0.45), Arena.matte(Color(["8a1a14", "c9bd9a", "4a5a3a", "3a0606"][k % 4])), size * Vector3(randf_range(-0.42, 0.42), randf_range(-0.42, 0.42), randf_range(-0.42, 0.42))))
		arena.gib_body(lump, Transform3D(Basis(), position), AABB(-size / 2, size), Vector3(randfn(0, 1), 5, randfn(0, 1)), Arena.matte(Color("6a0c0c")))
	queue_free()

func swept(_way: Vector3) -> void:
	pass

func _process(delta: float) -> void:
	if t < 0:
		return
	var open_by := smoothstep(0, OPENS, t) * (1 + 0.25 * sin(clampf(t / OPENS, 0, 1) * PI))
	var rest := OPENS + HOLDS - t
	var size := (1.5 + eaten * 0.05) * open_by * (1.0 if rest > 0 else maxf(1 + rest / SHUTS * 1.02, 0.03)) * (1 + 0.04 * sin(t * 31))
	core.scale = Vector3.ONE * size
	core.rotation += Vector3(1.3, 2.1, 0.7) * delta
	glow.light_energy = 5 * open_by * float(rest > 0) * (0.8 + 0.2 * sin(t * 23))
	for i in BITS:
		var d: Array = dust[i]
		d[0] -= delta * d[2] * (0.35 + 0.5 * (1 - d[0]))
		if d[0] <= 0 and rest > 0.4:
			d[0] = 1.0
		var far: float = (0.55 + d[0] * 2.0) * size
		d[1] += delta * d[2] * 6.0 / (0.35 + d[0])
		var flat: Vector3 = Vector3(cos(d[1]), 0, sin(d[1])).rotated(Vector3.RIGHT, 0.45) * far + Vector3.UP * d[3] * d[0]
		var big: float = (0.06 + 0.08 * d[0]) * open_by * float(d[0] > 0)
		rings[i % 2].multimesh.set_instance_transform(i / 2, Transform3D(Basis(Vector3.UP, -d[1]).scaled_local(Vector3(big * 0.6, big * 0.6, big * (2.2 + 3 * (1 - d[0])))), flat))
