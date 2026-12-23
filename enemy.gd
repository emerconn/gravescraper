extends CharacterBody3D
# Chasers run in and hit you. Shooters keep their distance and fire slow orbs you can dodge.

const Arena := preload("res://arena.gd")
const Orb := preload("res://orb.gd")
const HEAD_Y := 1.25
const MELEE_RANGE := 1.9
const SHOOT_RANGE := 16.0

var arena: Node3D
var shooter := false
var health := 60
var speed := 5.0
var color := Color("ff3b4e")
var mat: StandardMaterial3D
var route: Array[Vector2i] = []
var think := 0.0
var attack := 1.0
var strafe := 1.0
var sees := false

func _ready() -> void:
	if shooter:
		health = 40
		speed = 3.0
		color = Color("c04bff")
	speed += minf(arena.wave * 0.15, 1.8)
	collision_layer = Arena.ENEMY
	collision_mask = Arena.WORLD
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.45
	shape.shape.height = 1.8
	shape.position.y = 0.9
	add_child(shape)

	mat = Arena.glow(color, 0.5)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("15161f")
	add_child(Arena.mesh_box(Vector3(0.75, 0.7, 0.45), mat, Vector3(0, 0.85, 0)))
	add_child(Arena.mesh_box(Vector3(0.45, 0.42, 0.42), mat, Vector3(0, 1.5, 0)))
	add_child(Arena.mesh_box(Vector3(0.36, 0.1, 0.05), Arena.glow(Color.WHITE, 3), Vector3(0, 1.54, -0.22)))
	for side: float in [-1.0, 1.0]:
		add_child(Arena.mesh_box(Vector3(0.22, 0.5, 0.25), dark, Vector3(side * 0.2, 0.25, 0)))
		add_child(Arena.mesh_box(Vector3(0.16, 0.16, 0.7), dark, Vector3(side * 0.47, 1.0, -0.25)))
	think = randf() * 0.2
	strafe = [-1.0, 1.0].pick_random()

func is_head(at: Vector3) -> bool:
	return at.y - global_position.y > HEAD_Y

func _physics_process(delta: float) -> void:
	var target: Vector3 = arena.player.position
	var to := target - position
	var flat := Vector3(to.x, 0, to.z)
	var dist := flat.length()
	think -= delta
	if think <= 0:
		think = 0.25
		route = arena.path(position, target)
		sees = arena.ray(position + Vector3.UP * 1.5, target + Vector3.UP * 1.4, Arena.WORLD).is_empty()
		if randf() < 0.1:
			strafe = -strafe

	var dir := Vector3.ZERO
	var holding := shooter and sees and dist < SHOOT_RANGE
	if arena.over:
		pass
	elif holding:
		dir = flat.normalized().cross(Vector3.UP) * strafe
		if dist < 6:
			dir -= flat.normalized()
	elif dist > MELEE_RANGE * 0.7:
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
	if is_on_wall() and holding:
		strafe = -strafe
	if dist > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 10 * delta)

	if arena.over:
		return
	attack -= delta
	if holding:
		if attack <= 0:
			attack = randf_range(1.4, 2.2)
			fire()
	elif not shooter and sees and dist < MELEE_RANGE and absf(to.y) < 2 and attack <= 0:
		attack = 0.8
		arena.player.hurt(12, position)

func fire() -> void:
	var orb := Orb.new()
	orb.arena = arena
	orb.position = position + Vector3.UP * 1.2
	orb.velocity = (arena.player.position + Vector3.UP * 1.2 - orb.position).normalized() * 13
	arena.game.add_child(orb)
	arena.play("orb", orb.position)

func _enter_tree() -> void:
	add_to_group("enemies")

func hurt(damage: int) -> void:
	if health <= 0:
		return
	health -= damage
	if health <= 0:
		arena.burst(position + Vector3.UP, color, 30)
		arena.play("kill", position)
		arena.enemy_died(150 if shooter else 100)
		queue_free()
		return
	mat.emission_energy_multiplier = 4
	create_tween().tween_property(mat, "emission_energy_multiplier", 0.5, 0.15)
