extends CharacterBody3D

const Arena := preload("res://game/arena.gd")
const SPEED := 7.5
const ACCEL := 60.0
const AIR_ACCEL := 15.0
const JUMP := 7.5
const GRAVITY := 18.0
const SENSITIVITY := 0.0022
const MAX_HEALTH := 100
const MAG := 30
const FIRE_DELAY := 0.11
const RELOAD := 1.1
const DAMAGE := 20
const HEADSHOT := 2.5
const GUN_POS := Vector3(0.2, -0.17, -0.42)
const HURT_DELAY := 0.35 # so a crowd can't kill you instantly

const KEYS := {forward = KEY_W, back = KEY_S, left = KEY_A, right = KEY_D, jump = KEY_SPACE, reload = KEY_R}

var arena: Node3D
var health := MAX_HEALTH
var ammo := MAG
var cooldown := 0.0
var reloading := 0.0
var recoil := 0.0
var safe := 0.0
var bob := 0.0
var camera := Camera3D.new()
var gun := Node3D.new()
var flash := OmniLight3D.new()
var flash_mesh: MeshInstance3D

func _init() -> void:
	for a in KEYS:
		var e := InputEventKey.new()
		e.physical_keycode = KEYS[a]
		bind(a, e)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	bind("shoot", click)

func bind(action: String, event: InputEvent) -> void:
	if not InputMap.has_action(action): # already there after a restart
		InputMap.add_action(action)
		InputMap.action_add_event(action, event)

func _ready() -> void:
	collision_layer = Arena.PLAYER
	collision_mask = Arena.WORLD | Arena.FENCE
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.4
	shape.shape.height = 1.8
	shape.position.y = 0.9
	add_child(shape)
	camera.position.y = 1.6
	camera.fov = 80
	camera.near = 0.03
	add_child(camera)

	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("3a4258")
	metal.metallic = 0.3
	metal.roughness = 0.4
	gun.position = GUN_POS
	gun.scale = Vector3.ONE * 0.65
	gun.add_child(Arena.mesh_box(Vector3(0.07, 0.1, 0.4), metal))
	gun.add_child(Arena.mesh_box(Vector3(0.035, 0.035, 0.25), metal, Vector3(0, 0.02, -0.3)))
	gun.add_child(Arena.mesh_box(Vector3(0.05, 0.16, 0.07), metal, Vector3(0, -0.12, 0.1)))
	gun.add_child(Arena.mesh_box(Vector3(0.075, 0.015, 0.3), Arena.glow(Color("38d6ff")), Vector3(0, 0.03, 0)))
	flash_mesh = Arena.mesh_box(Vector3(0.09, 0.09, 0.09), Arena.glow(Color("ffd070"), 6), Vector3(0, 0.02, -0.46))
	gun.add_child(flash_mesh)
	flash.light_color = Color("ffc060")
	flash.omni_range = 7
	flash.position = flash_mesh.position
	gun.add_child(flash)
	for part in gun.get_children():
		if part is MeshInstance3D:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(gun)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not arena.over:
		var turn: Vector2 = event.screen_relative * SENSITIVITY * arena.hud.sensitivity.value
		rotate_y(-turn.x)
		camera.rotation.x = clampf(camera.rotation.x - turn.y, -1.5, 1.5)

func _physics_process(delta: float) -> void:
	safe -= delta
	var move := Vector2.ZERO
	if not arena.over:
		move = Input.get_vector("left", "right", "forward", "back")
		if Input.is_action_pressed("jump") and is_on_floor():
			velocity.y = JUMP
		update_gun(delta)
	var want := basis * Vector3(move.x, 0, move.y) * SPEED
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(want, (ACCEL if is_on_floor() else AIR_ACCEL) * delta)
	velocity = Vector3(flat.x, velocity.y - GRAVITY * delta, flat.z)
	move_and_slide()

	# Gun kick, walking sway and the reload dip.
	recoil = move_toward(recoil, 0, delta * 8)
	if is_on_floor():
		bob += flat.length() * delta * 1.4
	var dip := sin(clampf(reloading / RELOAD, 0, 1) * PI)
	gun.position = GUN_POS + Vector3(sin(bob) * 0.008, absf(cos(bob)) * 0.008 - dip * 0.15, recoil * 0.05)
	gun.rotation.x = recoil * 0.06 - dip * 0.7
	flash.visible = cooldown > FIRE_DELAY - 0.04
	flash_mesh.visible = flash.visible

func update_gun(delta: float) -> void:
	cooldown -= delta
	if reloading > 0:
		reloading -= delta
		if reloading <= 0:
			ammo = MAG
		return
	if ammo < MAG and (Input.is_action_just_pressed("reload") or ammo == 0):
		reloading = RELOAD
		arena.play("reload")
	elif Input.is_action_pressed("shoot") and cooldown <= 0:
		shoot()

func shoot() -> void:
	cooldown = FIRE_DELAY
	ammo -= 1
	recoil = 1.0
	arena.play("shoot")
	var from := camera.global_position
	var to := from - camera.global_basis.z * 100
	var hit: Dictionary = arena.ray(from, to, Arena.WORLD | Arena.ENEMY)
	if hit:
		to = hit.position
		if hit.collider.has_method("hurt"):
			var head: bool = hit.collider.is_head(hit.position)
			hit.collider.hurt(int(DAMAGE * (HEADSHOT if head else 1.0)))
			arena.hud.hit_marker(head)
			arena.play("headshot" if head else "hit")
		else:
			arena.burst(to, Color("ffc060"), 5)
	arena.tracer(flash_mesh.global_position, to)

func hurt(damage: int, from: Vector3) -> void:
	if arena.over or safe > 0:
		return
	safe = HURT_DELAY
	health = maxi(health - damage, 0)
	var side := to_local(from)
	arena.hud.hurt_flash(atan2(side.x, -side.z))
	arena.play("hurt")
	if health == 0:
		arena.game_over()
		create_tween().tween_property(camera, "position:y", 0.3, 0.5)
