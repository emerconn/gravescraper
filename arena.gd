extends Node3D
# Builds the level, runs the waves, and owns pausing, effects and sound.

const Player := preload("res://player.gd")
const Enemy := preload("res://enemy.gd")
const Hud := preload("res://hud.gd")
const Sfx := preload("res://sfx.gd")

# '#' wall  'c' crate (jumpable cover)  'P' player  'S' enemy spawn  'H' health pickup
const MAP := [
	"########################",
	"#S.........##.........S#",
	"#..........##..........#",
	"#...cc............cc...#",
	"#...c...###..###...c...#",
	"#.......#......#.......#",
	"#..cc......H.......cc..#",
	"#..........##..........#",
	"#..........##..........#",
	"#..cc..............cc..#",
	"#.......#......#.......#",
	"#...c...###..###...c...#",
	"#...cc............cc...#",
	"#..........P...........#",
	"#..........##..........#",
	"#S....H....##....H....S#",
	"########################",
]
const CELL := 2.0
const WALL_H := 4.0
const CRATE_H := 1.2
const HEAL := 35

# Physics layers
const WORLD := 1
const PLAYER := 2
const ENEMY := 4

static var best := 0

var game := Node3D.new() # everything that stops when paused
var player: Player
var hud: Hud
var grid := AStarGrid2D.new()
var spawns: Array[Vector3] = []
var pickups: Array[Node3D] = []
var sounds := Sfx.make_all()
var wave := 0
var score := 0
var to_spawn := 0
var alive := 0
var timer := 2.0 # until the next spawn or wave
var over := false
var over_time := 0.0
var need_mouse := true # the test turns this off

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	game.process_mode = PROCESS_MODE_PAUSABLE
	add_child(game)
	build_lighting()
	player = Player.new()
	player.arena = self
	build_level()
	game.add_child(player)
	hud = Hud.new()
	add_child(hud)

# --- Level ---

func cell_center(x: int, y: int) -> Vector3:
	return Vector3((x + 0.5) * CELL, 0, (y + 0.5) * CELL)

func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int(p.x / CELL), 0, MAP[0].length() - 1), clampi(int(p.z / CELL), 0, MAP.size() - 1))

func build_level() -> void:
	var w: int = MAP[0].length()
	var h := MAP.size()
	grid.region = Rect2i(0, 0, w, h)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var size := Vector3(w * CELL, 1, h * CELL)
	box(Vector3(size.x / 2, -0.5, size.z / 2), size, grid_material(Color("1b2233"), Color("2f6f9f")))
	var wall := grid_material(Color("252a44"), Color("6a4fd0"))
	var crate := grid_material(Color("5a3d1e"), Color("ff9a3c"))
	for y in h:
		var x := 0
		while x < w:
			var c: String = MAP[y][x]
			var at := cell_center(x, y)
			match c:
				"#":
					# One box per horizontal run of wall.
					var end := x
					while end < w and MAP[y][end] == "#":
						grid.set_point_solid(Vector2i(end, y))
						end += 1
					box(Vector3((x + end) * CELL / 2, WALL_H / 2, at.z), Vector3((end - x) * CELL, WALL_H, CELL), wall)
					x = end
					continue
				"c":
					grid.set_point_solid(Vector2i(x, y))
					box(at + Vector3.UP * CRATE_H / 2, Vector3(CELL, CRATE_H, CELL), crate)
				"P": player.position = at
				"S": spawns.append(at)
				"H": add_pickup(at)
			x += 1

func box(at: Vector3, size: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.collision_layer = WORLD
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.add_child(mesh_box(size, mat))
	game.add_child(body)

static func mesh_box(size: Vector3, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = size
	m.material_override = mat
	m.position = at
	return m

static func glow(color: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

func grid_material(base: Color, line: Color) -> StandardMaterial3D:
	var img := Image.create(128, 128, true, Image.FORMAT_RGB8)
	img.fill(base)
	for i in 128:
		for j in 3:
			img.set_pixel(i, j, line)
			img.set_pixel(j, i, line)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / CELL
	m.roughness = 0.7
	return m

func build_lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0b1024")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8fa3e0")
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color("141a3a")
	env.fog_density = 0.012
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_color = Color("cdd8ff")
	sun.shadow_enabled = true
	add_child(sun)

func add_pickup(at: Vector3) -> void:
	var p := Node3D.new()
	p.position = at + Vector3.UP * 0.8
	var mat := glow(Color("35ff7a"), 1.5)
	p.add_child(mesh_box(Vector3(0.6, 0.2, 0.2), mat))
	p.add_child(mesh_box(Vector3(0.2, 0.6, 0.2), mat))
	game.add_child(p)
	pickups.append(p)

# --- Game loop ---

# Unhandled, so clicks on the menu's slider don't start the game.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if over and over_time > 1.0:
			get_tree().reload_current_scene()
		elif need_mouse and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			# Browsers only allow this from inside a click.
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(delta: float) -> void:
	# Esc makes the browser let go of the mouse, which pauses the game.
	if Input.is_action_just_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var paused := need_mouse and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	get_tree().paused = paused
	hud.refresh(self, paused)
	if over:
		over_time += delta

func _physics_process(delta: float) -> void:
	if get_tree().paused or over:
		return
	for p in pickups:
		p.rotate_y(delta * 2)
		if p.visible and player.health < player.MAX_HEALTH and p.position.distance_to(player.position + Vector3.UP * 0.8) < 1.3:
			p.visible = false
			player.health = mini(player.health + HEAL, player.MAX_HEALTH)
			play("heal")
	timer -= delta
	if timer > 0:
		return
	if to_spawn > 0:
		spawn_enemy()
		to_spawn -= 1
		timer = 0.7
	elif alive == 0:
		start_wave()

func start_wave() -> void:
	wave += 1
	to_spawn = 3 + wave * 2
	timer = 1.5
	for p in pickups:
		p.visible = true
	hud.announce("WAVE %d" % wave)
	play("wave")

func spawn_enemy() -> void:
	var far := spawns.filter(func(s: Vector3) -> bool: return s.distance_to(player.position) > 12)
	var e := Enemy.new()
	e.arena = self
	e.shooter = wave > 1 and randf() < 0.35
	e.position = far.pick_random() + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
	game.add_child(e)
	alive += 1

func enemy_died(points: int) -> void:
	alive -= 1
	score += points
	best = maxi(best, score)
	if alive == 0 and to_spawn == 0:
		timer = 3.0
		hud.announce("WAVE CLEARED")

func game_over() -> void:
	over = true
	play("die")

func path(from: Vector3, to: Vector3) -> Array[Vector2i]:
	return grid.get_id_path(cell_of(from), cell_of(to), true)

func ray(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask))

# --- Effects ---

func play(sound: String, at = null) -> void:
	var out: Node = AudioStreamPlayer.new() if at == null else AudioStreamPlayer3D.new()
	out.stream = sounds[sound]
	game.add_child(out)
	if at != null:
		out.position = at
		out.unit_size = 12
	out.finished.connect(out.queue_free)
	out.play()

func burst(at: Vector3, color: Color, amount: int) -> void:
	var p := CPUParticles3D.new()
	p.mesh = BoxMesh.new()
	p.mesh.size = Vector3.ONE * 0.045
	p.mesh.material = glow(color)
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.6
	p.spread = 180
	p.initial_velocity_min = 2
	p.initial_velocity_max = 6
	p.position = at
	game.add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true

func tracer(from: Vector3, to: Vector3) -> void:
	if from.distance_to(to) < 0.5:
		return
	var m := mesh_box(Vector3(0.02, 0.02, from.distance_to(to)), glow(Color("ffe08a"), 3))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(m)
	m.look_at_from_position((from + to) / 2, to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	m.create_tween().tween_callback(m.queue_free).set_delay(0.05)
