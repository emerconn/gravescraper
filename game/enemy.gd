extends CharacterBody3D
# Zombies. Walkers and runners come for you; spitters keep their distance and spit slow acid you can dodge.

const Arena := preload("res://game/arena.gd")
const Orb := preload("res://game/orb.gd")
const KINDS := {
	walker = {health = 80, speed = 2.8, points = 100, skin = "6f8a58", shirt = "3a3f52"},
	runner = {health = 40, speed = 5.2, points = 120, skin = "8c8468", shirt = "5e2020"},
	spitter = {health = 60, speed = 2.6, points = 150, skin = "86a83c", shirt = "4a4a2a"},
}
const HEAD_Y := 1.25
const MELEE_RANGE := 1.9
const SHOOT_RANGE := 16.0
const RISE := 1.2 # seconds to climb out of the grave
const DEPTH := 2.0
const LOST := 20.0 # seconds without seeing the player before it tries another grave

var arena: Node3D
var kind := "walker"
var health := 0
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
	health = stats.health
	speed = stats.speed + minf(arena.wave * 0.12, 1.8)
	ground = position.y
	position.y -= DEPTH
	collision_layer = Arena.ENEMY
	collision_mask = Arena.WORLD | Arena.FENCE
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.45
	shape.shape.height = 1.8
	shape.position.y = 0.9
	add_child(shape)

	skin = Arena.matte(Color(stats.skin))
	skin.emission_enabled = true
	skin.emission = Color("ff5040")
	skin.emission_energy_multiplier = 0
	var shirt := Arena.matte(Color(stats.shirt))
	var trousers := Arena.matte(Color("1f1e1c"))
	add_child(body)
	body.add_child(Arena.mesh_box(Vector3(0.62, 0.65, 0.34), shirt, Vector3(0, 0.92, 0)))
	body.add_child(Arena.mesh_box(Vector3(0.22, 0.25, 0.36), arena.blood, Vector3(0.12, 0.85, 0)))
	var head := Arena.mesh_box(Vector3(0.4, 0.42, 0.4), skin, Vector3(0, 1.48, -0.05))
	head.rotation.z = randf_range(-0.35, 0.35)
	body.add_child(head)
	var eyes := Arena.glow(Color("ffd23a"), 3)
	head.add_child(Arena.mesh_box(Vector3(0.24, 0.09, 0.03), arena.blood, Vector3(0, -0.12, -0.2)))
	for side: float in [-1.0, 1.0]:
		head.add_child(Arena.mesh_box(Vector3(0.09, 0.07, 0.03), eyes, Vector3(side * 0.1, 0.05, -0.2)))
		limb(Vector3(side * 0.17, 0.62, 0), Vector3(0.22, 0.62, 0.24), trousers, Vector3(0, -0.31, 0))
		limb(Vector3(side * 0.4, 1.15, 0), Vector3(0.16, 0.16, 0.72), skin, Vector3(0, 0, -0.34))

func limb(joint: Vector3, size: Vector3, mat: Material, offset: Vector3) -> void:
	var pivot := Node3D.new()
	pivot.position = joint
	pivot.add_child(Arena.mesh_box(size, mat, offset))
	body.add_child(pivot)
	limbs.append(pivot)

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
	return at.y - global_position.y > HEAD_Y

func _physics_process(delta: float) -> void:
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
		position.y = ground - DEPTH * maxf(rising, 0) / RISE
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
		position = arena.pick_grave() + Vector3.DOWN * DEPTH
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
	var want := dir * speed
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
	elif kind != "spitter" and sees and dist < MELEE_RANGE and absf(to.y) < 2 and attack <= 0:
		attack = 0.8
		arena.player.hurt(12, position)

func spit() -> void:
	var orb := Orb.new()
	orb.arena = arena
	orb.position = position + Vector3.UP * 1.4
	orb.velocity = (arena.player.position + Vector3.UP * 1.2 - orb.position).normalized() * 13
	arena.game.add_child(orb)
	arena.play("orb", orb.position)

func hurt(damage: int) -> void:
	if health <= 0:
		return
	health -= damage
	arena.burst(position + Vector3.UP * 1.2, Color("7a0c0c"), 6)
	if health > 0:
		skin.emission_energy_multiplier = 1.5
		create_tween().tween_property(skin, "emission_energy_multiplier", 0.0, 0.15)
		return
	arena.burst(position + Vector3.UP, Color("7a0c0c"), 30)
	arena.play("kill", position)
	remove_from_group("enemies")
	collision_layer = 0
	set_physics_process(false)
	var fall := create_tween()
	fall.tween_property(body, "rotation:x", PI / 2, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.tween_property(body, "position:y", -0.6, 0.8).set_delay(0.6)
	fall.tween_callback(queue_free)
	arena.enemy_died(KINDS[kind].points)
