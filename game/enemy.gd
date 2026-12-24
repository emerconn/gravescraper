extends CharacterBody3D
# Zombies. Walkers and runners come for you; spitters keep their distance and spit slow acid you can dodge.
# Grabbed, thrown and dead ones go limp: their body parts become a ragdoll until they get back up.
# Bosses are big, charge at you, and shrug off anything that would throw or freeze them.

const Arena := preload("res://game/arena.gd")
const Orb := preload("res://game/orb.gd")
const KINDS := {
	walker = {health = 80, speed = 2.8, points = 100, skin = "6f8a58", shirt = "3a3f52"},
	runner = {health = 40, speed = 5.2, points = 120, skin = "8c8468", shirt = "5e2020"},
	spitter = {health = 60, speed = 2.6, points = 150, skin = "86a83c", shirt = "4a4a2a"},
	boss = {health = 1200, speed = 2.2, points = 1500, skin = "7a4a4a", shirt = "1a1418"},
}
const HEAD_Y := 1.25
const MELEE_RANGE := 1.9
const SHOOT_RANGE := 16.0
const RISE := 1.2 # seconds to climb out of the grave
const DEPTH := 2.0
const BOSS_SIZE := 1.6
const CHARGE_EVERY := 6.0
const FREEZE_TIME := 5.0
const HELD_TIME := 4.0
const TOSS_TIME := 0.5 # a throw keeps pushing this long, so it gets over the edge
const GET_UP := 0.4
const BODY_TIME := 6.0 # how long the dead lie around
const FALL := 6.0 # this far below the floor counts as thrown off the roof
const LOST := 20.0 # seconds without seeing the player before it tries another grave

var arena: Node3D
var kind := "walker"
var health := 0
var max_health := 0
var size := 1.0
var damage := 12
var charge := CHARGE_EVERY
var slow := 0.0 # seconds left of each of these
var pinned := 0.0
var frozen := 0.0
var held := 0.0
var held_at := Vector3.ZERO
var push := Vector3.ZERO # which way it's pinned
var cold := 0.0 # freezes at 1
var shatter := 0
var shattered := false # breaks into loose pieces
var thrown := false
var toss := Vector3.ZERO # sideways speed of a throw
var toss_time := 0.0
var impact := 0 # damage when it hits something
var kick := Vector3.ZERO # which way an explosion throws the body
var getting_up := 0.0
var resting := 0.0
var speed_before := Vector3.ZERO
var left := BODY_TIME
# Ragdoll
var hull := CollisionShape3D.new() # used while walking
var pieces: Array[Dictionary] = [] # what the parts are made from, torso first
var parts: Array[RigidBody3D] = [] # empty unless it's limp
var joints: Array[Joint3D] = []
var spin := Vector3.ZERO # while held; everyone's is different
var orbit := Vector3.ZERO
var orbit_axis := Vector3.UP
var orbit_speed := 0.0
var speed := 0.0
var skin: StandardMaterial3D
var body := Node3D.new() # sways and falls over; the collision shape doesn't
var limbs: Array[Node3D] = [] # left leg, left arm, right leg, right arm
var route: Array[Vector2i] = []
var think := randf() * 0.2
var attack := 1.0
var strafe: float = [-1.0, 1.0].pick_random()
var sees := false
var rising := RISE
var unseen := 0.0
var ground := 0.0
var stride := randf() * TAU
var groan := randf_range(0, 6)

func _ready() -> void:
	add_to_group("enemies")
	var stats: Dictionary = KINDS[kind]
	max_health = int(stats.health * toughness(arena.wave))
	health = max_health
	damage = mini(12 + arena.wave / 2, 25)
	if kind == "boss":
		size = BOSS_SIZE
		damage = 35
	body.scale = Vector3.ONE * size
	speed = stats.speed + minf(arena.wave * 0.12, 1.8)
	ground = position.y
	position.y -= DEPTH * size
	collision_layer = Arena.ENEMY
	collision_mask = Arena.WORLD | Arena.FENCE
	hull.shape = CapsuleShape3D.new()
	hull.shape.radius = 0.45
	hull.shape.height = 1.8 * size
	hull.position.y = 0.9 * size
	add_child(hull)

	skin = Arena.matte(Color(stats.skin))
	skin.emission_enabled = true
	skin.emission = Color("ff5040")
	skin.emission_energy_multiplier = 0
	var shirt := Arena.matte(Color(stats.shirt))
	var trousers := Arena.matte(Color("1f1e1c"))
	add_child(body)
	var torso := Arena.mesh_box(Vector3(0.62, 0.65, 0.34), shirt, Vector3(0, 0.92, 0))
	torso.add_child(Arena.mesh_box(Vector3(0.22, 0.25, 0.36), arena.blood, Vector3(0.12, -0.07, 0)))
	body.add_child(torso)
	pieces.append({node = torso, size = Vector3(0.62, 0.65, 0.34), offset = Vector3.ZERO, mass = 30.0})
	var head := Arena.mesh_box(Vector3(0.4, 0.42, 0.4), skin, Vector3(0, 1.48, -0.05))
	head.rotation.z = randf_range(-0.35, 0.35)
	body.add_child(head)
	pieces.append({node = head, size = Vector3(0.4, 0.42, 0.4), offset = Vector3.ZERO, joint = Vector3(0, -0.22, 0), bend = 0.6, mass = 5.0})
	var eyes := Arena.glow(Color("ffd23a"), 3)
	head.add_child(Arena.mesh_box(Vector3(0.24, 0.09, 0.03), arena.blood, Vector3(0, -0.12, -0.2)))
	for side: float in [-1.0, 1.0]:
		head.add_child(Arena.mesh_box(Vector3(0.09, 0.07, 0.03), eyes, Vector3(side * 0.1, 0.05, -0.2)))
		limb(Vector3(side * 0.17, 0.62, 0), Vector3(0.22, 0.62, 0.24), trousers, Vector3(0, -0.31, 0))
		limb(Vector3(side * 0.4, 1.15, 0), Vector3(0.16, 0.16, 0.72), skin, Vector3(0, 0, -0.34))

# How much more health zombies have on each floor.
static func toughness(floor_number: int) -> float:
	return (1 + 0.18 * (mini(floor_number, 10) - 1)) * pow(1.1, maxi(floor_number - 10, 0))

func limb(joint: Vector3, dimensions: Vector3, mat: Material, offset: Vector3) -> void:
	var pivot := Node3D.new()
	pivot.position = joint
	pivot.add_child(Arena.mesh_box(dimensions, mat, offset))
	body.add_child(pivot)
	limbs.append(pivot)
	pieces.append({node = pivot, size = dimensions, offset = offset, joint = Vector3.ZERO, bend = 1.3, mass = 6.0})

func shamble(moved: float) -> void:
	stride += moved * 3
	var swing := sin(stride)
	limbs[0].rotation.x = swing * 0.6
	limbs[2].rotation.x = -swing * 0.6
	limbs[1].rotation.x = 0.1 + swing * 0.2
	limbs[3].rotation.x = 0.1 - swing * 0.2
	body.rotation.z = swing * 0.09
	body.rotation.x = -0.12 # leans towards you

func is_head(at: Vector3) -> bool:
	return at.y - global_position.y > HEAD_Y * size

func _physics_process(delta: float) -> void:
	if position.y < ground - FALL and rising <= 0:
		if health > 0:
			arena.hud.announce("OFF THE ROOF +50")
			arena.earn(50)
			die()
		queue_free()
		return
	if parts:
		tumble(delta)
		return
	if getting_up > 0:
		getting_up -= delta
		return
	if frozen > 0:
		frozen -= delta
		if frozen <= 0:
			tint()
		elif position.distance_to(arena.player.position) < 1.5:
			hurt(1) # walk into them to break them
		return
	slow -= delta
	if pinned > 0:
		pinned -= delta
		velocity = push * 15
		move_and_slide()
		return
	var target: Vector3 = arena.player.position
	var to := target - position
	var flat := Vector3(to.x, 0, to.z)
	var dist := flat.length()
	if dist > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 10 * delta)
	groan -= delta
	if groan <= 0:
		groan = randf_range(5, 12)
		arena.play("groan", position)
	if rising > 0:
		rising -= delta
		position.y = ground - DEPTH * size * maxf(rising, 0) / RISE
		shamble(delta * 4)
		return

	think -= delta
	if think <= 0:
		think = 0.25
		route = arena.path(position, target)
		sees = arena.ray(position + Vector3.UP * 1.5, target + Vector3.UP * 1.4, Arena.WORLD).is_empty()
		if randf() < 0.1:
			strafe = -strafe

	# One stuck zombie would keep the next floor from ever appearing.
	unseen = 0.0 if sees else unseen + delta
	if unseen > LOST and not arena.over:
		unseen = 0
		rising = RISE
		velocity = Vector3.ZERO
		position = arena.pick_grave() + Vector3.DOWN * DEPTH * size
		return

	var dir := Vector3.ZERO
	var holding := kind == "spitter" and sees and dist < SHOOT_RANGE
	if arena.over:
		pass
	elif holding:
		dir = flat.normalized().cross(Vector3.UP) * strafe
		if dist < 6:
			dir -= flat.normalized()
	elif dist > MELEE_RANGE * 0.7 or not sees:
		dir = flat
		if route.size() > 2:
			dir = arena.cell_center(route[1].x, route[1].y) - position
			if Vector2(dir.x, dir.z).length() < 0.5:
				route.remove_at(0)
	dir.y = 0
	dir = dir.normalized()
	# Keep enemies from stacking on top of each other.
	for other in get_tree().get_nodes_in_group("enemies"):
		var away: Vector3 = position - other.position
		away.y = 0
		if other != self and away.length() < 1.2:
			dir += away.normalized() * (1.2 - away.length())
	var pace := speed * (0.4 if slow > 0 else 1.0)
	if kind == "boss":
		pace *= rush(delta, dist)
	var want := dir * pace
	velocity.x = move_toward(velocity.x, want.x, 30 * delta)
	velocity.z = move_toward(velocity.z, want.z, 30 * delta)
	velocity.y -= 18 * delta
	move_and_slide()
	shamble(Vector2(velocity.x, velocity.z).length() * delta)
	if is_on_wall() and holding:
		strafe = -strafe

	if arena.over:
		return
	attack -= delta
	if holding:
		if attack <= 0:
			attack = randf_range(1.4, 2.2)
			spit()
	elif kind != "spitter" and sees and dist < MELEE_RANGE * size and absf(to.y) < 2 and attack <= 0:
		attack = 0.8
		arena.player.hurt(damage, position)

func spit() -> void:
	var orb := Orb.new()
	orb.arena = arena
	orb.position = position + Vector3.UP * 1.4
	orb.velocity = (arena.player.position + Vector3.UP * 1.2 - orb.position).normalized() * 13
	arena.game.add_child(orb)
	arena.play("orb", orb.position)

# Bosses stop, glow, then run at you.
func rush(delta: float, dist: float) -> float:
	var before := charge
	charge -= delta
	if charge > 2.1:
		return 1.0
	if before > 2.1:
		if not sees or dist < 5:
			charge = 2.5
			return 1.0
		arena.play("roar", position)
		skin.emission_energy_multiplier = 2
	if charge > 1.4:
		return 0.0
	if charge <= 0:
		charge = CHARGE_EVERY
		skin.emission_energy_multiplier = 0
	return 4.0

func hurt(amount: int, head := false) -> void:
	if health <= 0:
		return
	if arena.insta > 0:
		amount = amount * 3 if kind == "boss" else health
	if frozen > 0:
		frozen = 0
		tint()
		arena.play("shatter", position)
		arena.burst(position + Vector3.UP, Color("a8f0ff"), 40)
		shattered = true
		amount = maxi(amount, max_health / 8 if kind == "boss" else health)
		health -= amount
		arena.blast(position + Vector3.UP, 3, shatter, false)
	else:
		health -= amount
	arena.burst(position + Vector3.UP * 1.2, Color("7a0c0c"), 6)
	if health <= 0:
		if head:
			arena.earn(50)
		die()
	elif cold < 1:
		skin.emission_energy_multiplier = 1.5
		create_tween().tween_property(skin, "emission_energy_multiplier", 0.0, 0.15)

func die() -> void:
	health = 0
	arena.burst(position + Vector3.UP, Color("7a0c0c"), 30)
	arena.play("kill", position)
	remove_from_group("enemies")
	collision_layer = 0
	held = 0
	add_to_group("bodies")
	if rising > 0: # still in the ground
		set_physics_process(false)
		var sink := create_tween()
		sink.tween_property(self, "position:y", position.y - DEPTH, 0.6)
		sink.tween_callback(queue_free)
	else:
		limp(not shattered)
		for b in parts:
			b.collision_layer &= ~Arena.ENEMY # shots go through the dead
		if not kick:
			kick = (position - arena.player.position).normalized() * 3.5 + Vector3.UP * 1.5
		shove(kick)
	arena.enemy_died(self)

# --- What special guns do to it ---

func tint() -> void:
	cold = 0.0
	skin.emission = Color("ff5040")
	skin.emission_energy_multiplier = 0

# Out of the ground right away, so it can be moved.
func unearth() -> void:
	if rising > 0:
		rising = 0
		position.y = ground

# Lets go of its muscles: every body part becomes a physical object.
func limp(joined := true) -> void:
	if parts:
		return
	hull.disabled = true
	getting_up = 0
	pinned = 0
	for piece in pieces:
		var node: Node3D = piece.node
		piece.rest = node.transform
		var b := RigidBody3D.new()
		b.top_level = true
		b.mass = piece.mass
		b.continuous_cd = true # or fast ones go through walls
		b.angular_damp = 0.6
		b.collision_layer = Arena.ENEMY
		b.collision_mask = Arena.WORLD
		if parts.is_empty(): # only torsos bump into each other, which is enough and much cheaper
			b.collision_layer |= Arena.BODY
			b.collision_mask |= Arena.BODY
		b.set_meta("zombie", self)
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = piece.size * size
		b.add_child(shape)
		add_child(b)
		b.global_transform = Transform3D(node.global_basis.orthonormalized(), node.global_transform * piece.offset)
		b.linear_velocity = velocity
		b.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2))
		if joined and parts:
			join(b, node.global_transform * piece.joint, piece.bend)
		node.reparent(b)
		parts.append(b)

func join(b: RigidBody3D, at: Vector3, bend: float) -> void:
	var j := ConeTwistJoint3D.new()
	j.top_level = true
	j.swing_span = bend
	j.twist_span = 0.4
	add_child(j)
	# The joint's x axis runs down the limb.
	var along := (b.global_position - at).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	j.global_transform = Transform3D(Basis(along, side, along.cross(side)), at)
	j.node_a = j.get_path_to(parts[0])
	j.node_b = j.get_path_to(b)
	joints.append(j)

func shove(speed_now: Vector3) -> void:
	for b in parts:
		b.linear_velocity = speed_now * randf_range(0.85, 1.15)
		b.sleeping = false

func random_direction() -> Vector3:
	return Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()

func launch(dir: Vector3, power: float) -> void:
	if kind == "boss" or health <= 0 and rising > 0:
		return
	unearth()
	limp()
	held = 0
	thrown = health > 0
	resting = 0
	dir.y = 0
	toss = dir.normalized() * power
	toss_time = TOSS_TIME if power > 0 else 0.0
	shove(toss + Vector3.UP * minf(power * 0.6, 9))
	parts[0].angular_velocity = random_direction() * randf_range(2, 9)

func grab(at: Vector3) -> void:
	if kind == "boss":
		slow = HELD_TIME
		return
	unearth()
	limp()
	held = HELD_TIME
	thrown = true
	resting = 0
	held_at = at
	spin = random_direction() * randf_range(1.5, 8)
	orbit = random_direction() * randf_range(0.3, 1.5)
	orbit_axis = random_direction()
	orbit_speed = randf_range(0.6, 3) * [-1, 1].pick_random()
	shove(Vector3.UP * randf_range(2, 5)) # not all at once

func tumble(delta: float) -> void:
	var torso := parts[0]
	position = torso.position + Vector3.DOWN * 0.9 * size
	if health <= 0:
		left -= delta
		if left <= 0:
			rot_away()
	if held > 0:
		held -= delta
		orbit = orbit.rotated(orbit_axis, orbit_speed * delta)
		var pull := ((held_at + orbit - torso.position) * 5).limit_length(16)
		torso.linear_velocity = torso.linear_velocity.lerp(pull, 1 - exp(-6 * delta))
		torso.angular_velocity = torso.angular_velocity.lerp(spin, 1 - exp(-3 * delta))
		return
	if toss_time > 0:
		toss_time -= delta
		torso.linear_velocity = Vector3(toss.x, torso.linear_velocity.y, toss.z)
		speed_before = toss
		return
	var stopped := (speed_before - torso.linear_velocity).length() > 7
	speed_before = torso.linear_velocity
	if health <= 0:
		return
	resting = resting + delta if torso.linear_velocity.length() < 1.2 else 0.0
	if impact and (stopped or resting > 0.2):
		var landed := impact
		impact = 0
		hurt(landed)
		return
	if resting < 0.35:
		return
	# Landed on the edge: over it goes.
	var out := position - position.clamp(Vector3(2, -INF, 2), Vector3((Arena.COLS - 1) * Arena.CELL, INF, (Arena.ROWS - 1) * Arena.CELL))
	if out:
		shove(out.normalized() * 4 + Vector3.UP * 3)
		resting = 0
		return
	stand()

# Its body parts swing back into place while it gets to its feet.
func stand() -> void:
	var floor_hit: Dictionary = arena.ray(parts[0].position, parts[0].position + Vector3.DOWN * 3, Arena.WORLD)
	if not floor_hit:
		return
	position = floor_hit.position
	velocity = Vector3.ZERO
	body.rotation = Vector3.ZERO
	var rise := create_tween().set_parallel()
	for i in pieces.size():
		pieces[i].node.reparent(body)
		rise.tween_property(pieces[i].node, "transform", pieces[i].rest, GET_UP)
		parts[i].queue_free()
	for j in joints:
		j.queue_free()
	parts.clear()
	joints.clear()
	hull.disabled = false
	thrown = false
	getting_up = GET_UP
	think = 0

# The dead sink into the floor.
func rot_away() -> void:
	remove_from_group("bodies")
	set_physics_process(false)
	var sink := create_tween().set_parallel()
	for b in parts:
		b.freeze = true
		sink.tween_property(b, "position:y", b.position.y - 0.8, 1.0)
	sink.chain().tween_callback(queue_free)

func nail(dir: Vector3, fuse: float, power: int) -> void:
	slow = 2.5
	dir.y = 0
	push = dir.normalized()
	if health > 0 and rising <= 0 and not parts and kind != "boss" and arena.ray(position + Vector3.UP * 0.9, position + Vector3.UP * 0.9 + push * 3, Arena.WORLD):
		pinned = 2.0
	if fuse:
		create_tween().tween_callback(func() -> void: arena.blast(position + Vector3.UP, fuse, power)).set_delay(1.0)

func chill(amount: float, hit: int, power: int) -> void:
	if frozen > 0 or health <= 0:
		return
	hurt(hit)
	if health <= 0:
		return
	shatter = power
	slow = 1.0
	cold += amount * (0.15 if kind == "boss" else 1.0)
	skin.emission = Color("7adfff")
	skin.emission_energy_multiplier = minf(cold, 1)
	if cold >= 1 and rising <= 0 and not parts:
		frozen = FREEZE_TIME
		arena.play("freeze", position)
