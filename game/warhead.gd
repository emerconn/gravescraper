extends RigidBody3D
# The warhead a zombie carries on the back (carrier.gd), once the warhead isn't there any more: the warhead crashes down, rolls, and lies there
# blinking until a player hits the warhead. One shot lights the motor: the warhead screams away over the roofs, with any carrier still chained to the warhead,
# and the KABOOM comes from where the warhead went. The player can kick, roll, or throw the warhead with the gravity gun. Over the edge the warhead goes off in the street,
# and the fire comes up past the player's parapet. If the player climbs on without the warhead, the warhead goes off in the empty floor under the player.
# A warhead that the carrier has begun to beat on the floor is `split`: the warhead leaks, and is still good for only a dirty bang where the warhead lies. A warhead that
# fell off a burning carrier has a `fuse`.
# Every machine has a separate copy of the warhead. The player who touched the warhead last tells the friends where the warhead goes, and the player who sets the warhead off says so.

const Arena := preload("res://game/arena.gd")
const Giants := preload("res://game/giants.gd")
const Dart := preload("res://game/dart.gd")
const SIZE := Vector3(0.62, 1.32, 0.62)
const DIMS := Vector3i(11, 24, 11)
const NOSE := Vector3(0, 0.66, 0)
const TAIL := Vector3(0, -0.6, 0)
const RED := Color("ff1a08")
const LEAKS := Color("ffb52a")
const FLIES := 0.75 # seconds from the hit until you're blinded
const FALLS := 1.7 # and from the edge down to the street
const FLUNG := 34.0 # how fast the gravity gun throws the warhead
const HARD := 13.0 # losing so much speed at once, in m/s, sets the warhead off
const TOUGH := 100 # an explosion that hurts less than this doesn't

var arena: Node3D
var id := 0
var mood := "lies" # held, thrown, up, down
var t := 0.0
var way := Vector3.FORWARD # up: where the warhead goes, across the floor. down: which way is out
var tow: Node3D # the carrier who is still chained to the warhead
var speed_was := Vector3.ZERO
var touched := 0.0 # seconds in which this machine says where the warhead goes
var next_word := 0.0
var knocks := 0.0
var rested := 0.0
var beacon: Node3D
var goes := {} # what a friend says: at, speed
var apart := 0.0 # seconds the warhead has been somewhere else than what the friend says
var split := false
var rider := -1 # who sits on the warhead (rodeo.gd): the number of the player
var fuse := 0.0 # seconds until the warhead goes off without a shot, if the carrier was on fire
# What the gravity gun wants to know about whatever the gravity gun holds
var held := 0.0
var held_at := Vector3.ZERO
var parts: Array = []
var goals := []
var solid := true

# --- What the warhead looks like ---

# A piece like the pieces of a body (gore.gd), because on the carrier's back the warhead is a piece of the body. The nose is up.
static func piece() -> Dictionary:
	return Giants.sculpt("warhead", SIZE, DIMS, paint, {stuff = 3, root = Vector3.UP})

static func paint(p: Vector3, c: Vector3i, rng: RandomNumberGenerator) -> Variant:
	var r := Vector2(p.x, p.z).length()
	var most := 1.0
	if p.y > 0.42:
		most = sqrt(maxf(1 - pow((p.y - 0.42) / 0.6, 2), 0))
	elif p.y < -0.4:
		most = lerpf(1.0, 0.42, clampf((-0.4 - p.y) / 0.36, 0, 1))
	var fin := p.y < -0.5 and (absf(p.x) < 0.12 or absf(p.z) < 0.12) and r < 0.99
	var ring := p.y < -0.8 and maxf(absf(p.x), absf(p.z)) > 0.8 and p.y > -0.97
	if r > most and not fin and not ring:
		return null
	if ring:
		return Color("1b1916") if (c.x + c.z) % 4 < 2 else Color("c8940f")
	if fin and r > most:
		return Color("232019") if p.y < -0.72 else Color("b98a10")
	var turn := atan2(p.z, p.x) / TAU
	if p.y < -0.93: # the motor
		return Color("0d0b0a") if r < 0.28 else Color("4b4a48")
	if c.y > 20: # the warhead's nose, and a mouth full of teeth right round the nose
		return Color("71777a") if c.y > 22 else Color("7d1712")
	if c.y in [18, 19, 20]:
		var tooth := absf(fposmod(turn * 9, 1.0) - 0.5) * 2
		return Color("e6dfc8") if tooth < [0.86, 0.55, 0.2][c.y - 18] else Color("16110e")
	if c.y in [17, 7]:
		return Color("2a2620") if int(turn * 40 + 40) % 2 else Color("8d9296") # a band with rivets
	if c.y > 9 and c.y < 15: # stripes
		return Color("191612") if fposmod(turn * 6 + c.y * 0.16, 1.0) < 0.5 else Color("e2ab12")
	if rng.randf() < 0.07:
		return Color("6b4a24") if rng.randf() < 0.6 else Color("8f8d86")
	return Color("d39c10") if p.y > -0.4 else Color("a87d12")

# The warhead's lamp, which the player sees from far off: the further away, the bigger the flash.
static func lamp() -> Node3D:
	if Dart.made.is_empty():
		Dart.make()
	var root := Node3D.new()
	root.name = "lamp"
	var bulb := Arena.mesh_box(Vector3(0.13, 0.1, 0.13), Arena.glow(RED, 5), NOSE + Vector3.UP * 0.02)
	bulb.name = "bulb"
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bulb)
	var cage := Node3D.new()
	for k in 4:
		var a := k * PI / 2 + PI / 4
		cage.add_child(Arena.mesh_box(Vector3(0.025, 0.14, 0.025), Arena.matte(Color("2c2a28")), NOSE + Vector3(cos(a) * 0.1, 0.02, sin(a) * 0.1)))
	cage.add_child(Arena.mesh_box(Vector3(0.17, 0.025, 0.17), Arena.matte(Color("2c2a28")), NOSE + Vector3.UP * 0.09))
	Arena.merge(cage)
	root.add_child(cage)
	var star := MeshInstance3D.new()
	star.name = "star"
	star.mesh = Dart.made.red
	star.position = NOSE + Vector3.UP * 0.1
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	star.hide()
	root.add_child(star)
	var light := OmniLight3D.new()
	light.name = "light"
	light.light_color = RED
	light.omni_range = 6.5
	light.light_energy = 0
	light.position = NOSE + Vector3.UP * 0.35
	root.add_child(light)
	return root

# What the player sees once the warhead's shell has split: a jagged crack round the middle, and a glow in the crack.
static func cracks() -> Node3D:
	var root := Node3D.new()
	root.name = "cracks"
	var rng := Arena.seeded(5)
	for k in 3:
		var a := k * TAU / 3 + 0.4
		var y := -0.42
		while y < 0.4:
			var tall := rng.randf_range(0.07, 0.15)
			var b := Arena.mesh_box(Vector3(0.03 + 0.03 * rng.randf(), tall, 0.05), Arena.glow(LEAKS, 4.5), Vector3(cos(a) * 0.3, y + tall / 2, sin(a) * 0.3))
			b.rotation = Vector3(0, -a + PI / 2, rng.randf_range(-0.5, 0.5))
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(b)
			a += rng.randf_range(-0.3, 0.3)
			y += tall * 0.8
	var light := Arena.lamp_of(LEAKS, 3.4, 2.2, Vector3(0.0, 0, 0.5))
	root.add_child(light)
	return root

# And what comes out of there, in jets.
static func leak(arena: Node3D, at: Transform3D, delta: float) -> void:
	if randf() > delta * 34:
		return
	var a := randi() % 3 * TAU / 3 + 0.4
	var out := at.basis * Vector3(cos(a), 0, sin(a))
	var from := at * (Vector3(cos(a), 0, sin(a)) * 0.32 + Vector3.UP * randf_range(-0.35, 0.35))
	var steam = arena.burst(from, Color("c9b76a").darkened(randf() * 0.3), 9, 0.055)
	steam.direction = out
	steam.spread = 9
	steam.slowest = 2.5
	steam.fastest = 6.5
	steam.damping = 5
	steam.gravity = 0.5
	steam.life = 0.6
	steam.shrinks = true
	if randf() < 0.4:
		var sparks = arena.burst(from, LEAKS, 4, 0.03)
		sparks.direction = out
		sparks.spread = 30
		sparks.fastest = 5

# How brightly the lamp burns now, 0 to 1.
static func shine(on: Node3D, much: float) -> void:
	var bulb: MeshInstance3D = on.get_node("bulb")
	bulb.material_override = Arena.glow(RED, 5) if much > 0.3 else Arena.matte(Color("3a0a06"))
	on.get_node("light").light_energy = much * 3.4
	var star: Node3D = on.get_node("star")
	star.visible = much > 0.5
	var camera := on.get_viewport().get_camera_3d()
	if star.visible and camera:
		star.global_basis = camera.global_basis.orthonormalized().scaled(Vector3.ONE * clampf(star.global_position.distance_to(camera.global_position) * 0.1, 0.35, 2.6))

static func model() -> Node3D:
	var root := Node3D.new()
	var m := MeshInstance3D.new()
	m.name = "shell"
	m.mesh = piece().mesh
	m.material_override = Arena.coat
	root.add_child(m)
	root.add_child(lamp())
	return root

# --- Lying there ---

func _init() -> void:
	physics_interpolation_mode = Arena.GLIDES

func _ready() -> void:
	set_process(false)
	add_to_group("warheads")
	set_meta("warhead", true)
	top_level = true
	mass = 60
	collision_layer = Arena.DEAD # shots find the warhead, and the warhead is in nobody's way
	collision_mask = Arena.SOLID
	continuous_cd = true
	angular_damp = 2.0
	linear_damp = 0.25
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.18
	physics_material_override.friction = 0.9
	var shape := CollisionShape3D.new()
	shape.shape = CylinderShape3D.new()
	shape.shape.radius = SIZE.x / 2
	shape.shape.height = SIZE.y
	add_child(shape)
	var look := model()
	add_child(look)
	beacon = look.get_node("lamp")
	if split:
		look.add_child(cracks())
	t = randf() * 0.5

func flat_from(at: Vector3) -> Vector3:
	var off := (global_position - at) * Vector3(1, 0, 1)
	return off.normalized() if off.length() > 0.4 else -arena.player.basis.z

func _physics_process(delta: float) -> void:
	t += delta
	touched -= delta
	knocks -= delta
	match mood:
		"up":
			fly(delta)
			return
		"down":
			fall()
			return
		"ridden": # the rider moves the warhead, or `_process`
			return
	var every := 1.1 if fuse <= 0 else 0.12
	shine(beacon, float(fposmod(t, every) < maxf(every * 0.15, 0.06)))
	if fuse > 0 and fposmod(t, every) < delta and position.distance_to(arena.player.position) < 16:
		arena.play("fuse_burn", beacon.global_position, randf_range(0.94, 1.12))
	if split:
		arena.only_here(leak.bind(arena, global_transform, delta))
		hiss(arena, position, t, delta)
	if fuse > 0:
		fuse -= delta
		if fuse <= 0 and mine():
			fuse = 1.0 # if there's a KABOOM on the way already
			shot()
			if mood == "up" or is_queued_for_deletion():
				return
	if arena.city.kaboom.sweeping() and arena.city.kaboom.due(position) <= 0: # there's a bigger one already
		arena.carriers.gone(self)
		mood = "down"
		t = -99.0
		collision_mask = 0
		linear_velocity = -arena.city.kaboom.way * 26 + Vector3.UP * 13
		angular_velocity = Vector3(randfn(0, 6), randfn(0, 6), randfn(0, 6))
		return
	if position.y < arena.floor_y(maxi(arena.wave, 1)) - Arena.Enemy.FALL and not (arena.rig and arena.rig.holds(position)):
		if mine():
			arena.carriers.tell(["over", id, global_transform, linear_velocity])
			over_the_edge()
		return
	if held > 0:
		held -= delta
		linear_velocity = linear_velocity.lerp(((held_at + Vector3(sin(t * 1.7), sin(t * 2.3) * 0.5, cos(t * 1.3)) * 0.8 - position) * 5).limit_length(14), 1 - exp(-6 * delta))
		angular_velocity = angular_velocity.lerp(Vector3(1.6, 2.2, 0.7), 0.1)
		mood = "held" if held > 0 else "lies"
	elif goals:
		steer()
		if mood in ["up", "over"]:
			return
	var lost := (speed_was - linear_velocity).length()
	speed_was = linear_velocity
	if mood == "thrown" and lost > HARD and mine():
		set_off(flat_from(arena.player.position))
		if mood in ["up", "over"]:
			return
	# A roll can still be audible when the shell hits a wall or lands hard.
	if lost > 5 and knocks > 0 and mood != "held":
		impact_sound(lost)
	if lost > 2.2 and knocks <= 0 and mood != "held":
		knocks = 0.16
		lands(lost)
	elif is_rolling() and knocks <= 0:
		knocks = randf_range(0.3, 0.42)
		if absf(linear_velocity.y) < 0.7:
			arena.play("shell_roll", position, randf_range(0.85, 1.05), -4)
	follow(delta)

# Overlap short jets. A casing can change hands, break or fall between any two jets.
static func hiss(room: Node3D, at: Vector3, clock: float, delta: float) -> void:
	if fposmod(clock, 0.227) < delta and room.player.position.distance_squared_to(at) < 64:
		room.play("casing_hiss", at, randf_range(0.96, 1.04))

func is_rolling() -> bool:
	return linear_velocity.length() > 0.8 and angular_velocity.length() > 1.2 and mood == "lies"

func impact_sound(hard: float) -> void:
	var level := linear_to_db(clampf(hard / 9, 0.25, 1.2)) - 1
	arena.play("shell_falls" if hard > 5 else "shell_knock", position, 0.93 if hard > 5 else 1.08, level)

# The warhead weighs as much as the player does, and the roof knows.
func lands(hard: float) -> void:
	var much := clampf(hard / 9, 0.25, 1.2)
	impact_sound(hard)
	arena.only_here(func() -> void:
		var dust = arena.burst(position + Vector3.DOWN * 0.25, Color("6f675b"), int(12 * much) + 3, 0.16 * much + 0.04)
		dust.direction = Vector3.UP
		dust.spread = 75
		dust.fastest = 4 * much
		dust.damping = 4
		dust.life = 0.8
		dust.shrinks = true
		var sparks = arena.burst(position + Vector3.DOWN * 0.25, Color("ffc060"), int(14 * much), 0.04)
		sparks.fastest = 6 * much)
	arena.player.rattle(much * 0.9 * clampf(1.2 - position.distance_to(arena.player.position) / 9, 0, 1))

# --- What the player does to the warhead ---

# Whether this machine says where the warhead is.
func mine() -> bool:
	return not arena.coop or touched > 0 or not goes and arena.coop.leads()

# The player has a hand or a boot on the warhead, or a friend's machine asked for the push.
func shove(speed: Vector3, spin := Vector3.ZERO) -> void:
	touched = 4.0
	sleeping = false
	linear_velocity = speed
	angular_velocity = spin if spin else Vector3.UP.cross(speed) * 2.2
	speed_was = linear_velocity

func grab(at: Vector3) -> void:
	held = Arena.Enemy.HELD_TIME
	held_at = at
	touched = Arena.Enemy.HELD_TIME + 4
	mood = "held"
	sleeping = false
	arena.play("shell_lift", position)

func throw_to(points: Array, _power: int, stops := true, eye: Variant = null) -> void:
	held = 0
	touched = 5.0
	mood = "thrown"
	solid = stops
	goals = arena.ways.way_past(position, points, stops, eye) if eye != null else points.duplicate()
	if not stops:
		collision_mask = 0 # nothing holds the warhead back on the way out
	angular_velocity = Vector3(randfn(0, 7), randfn(0, 3), randfn(0, 7))
	steer()

func steer() -> void:
	if goals and position.distance_to(goals[0]) < 1.0:
		goals.pop_front()
		if not goals:
			if solid and mine():
				set_off(flat_from(arena.player.position))
			return
	if goals:
		linear_velocity = position.direction_to(goals[0]) * FLUNG
		speed_was = linear_velocity

# A shot, a blade, a bang: anything that hits the warhead hard.
func shot(_at := Vector3.ZERO, _dir := Vector3.ZERO, _force := 0.0) -> void:
	if mood in ["lies", "held", "thrown"]:
		set_off(flat_from(arena.player.position))

func over_the_edge() -> void:
	arena.carriers.gone(self)
	mood = "down"
	t = 0.0
	way = flat_from(arena.player.position)
	var from_middle: Vector3 = (position - arena.cell_center(arena.area.get_center().x, arena.area.get_center().y)) * Vector3(1, 0, 1)
	if from_middle.normalized().dot(way) < 0.2: # you may be hanging out there yourself
		way = from_middle.normalized()
	collision_mask = 0
	collision_layer = 0
	arena.sounds.passing("shell_whistle", self, position)

# --- Going off ---

# where: across the floor, away from the player who set the warhead off. The KABOOM will come from there.
func set_off(where: Vector3) -> void:
	if split:
		arena.carriers.tell(["crack", position, id])
		arena.carriers.crack(position + Vector3.UP * 0.15, true)
		arena.carriers.gone(self)
		mood = "over"
		queue_free()
		return
	if arena.carriers.busy(self):
		return
	arena.carriers.tell(["up", id, global_transform, where])
	goes_up(where)

func goes_up(where: Vector3) -> void:
	arena.carriers.gone(self)
	mood = "up"
	t = 0.0
	way = where
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	collision_layer = 0
	collision_mask = 0
	shine(beacon, 1.0)
	arena.play("motor_split", position)
	arena.sounds.passing("warhead_motor", self, position)
	arena.player.rattle(1.2 * clampf(1.4 - position.distance_to(arena.player.position) / 16, 0.3, 1))
	arena.only_here(func() -> void:
		var out = arena.burst(global_position, Color("ff8a20"), 60, 0.4)
		out.shine = 3
		out.fastest = 13
		out.damping = 9
		out.gravity = 0
		out.life = 0.5
		out.shrinks = true
		var smoke = arena.burst(global_position, Color("bdb6aa"), 34, 0.7)
		smoke.fastest = 9
		smoke.damping = 7
		smoke.gravity = 0.4
		smoke.life = 1.6
		smoke.shrinks = true)
	var glow := OmniLight3D.new()
	glow.name = "fire"
	glow.light_color = Color("ff9a3a")
	glow.light_energy = 7
	glow.omni_range = 15
	glow.position = TAIL
	add_child(glow)

# The warhead's motor burns. Up at first, or the warhead would stay in the walls, and then out over the city.
func fly(delta: float) -> void:
	var u := clampf(t / FLIES, 0, 1)
	var steep := lerpf(1.2, 0.5, smoothstep(0.1, 0.8, u)) if not arena.next else 0.13
	var ahead := way * cos(steep) + Vector3.UP * sin(steep)
	var fast := 3 + 185 * t
	var was := global_position
	var nose := global_basis.y.normalized()
	nose = nose.slerp(ahead, 1 - exp(-delta * 24)) if nose.dot(ahead) > -0.98 else (nose + global_basis.x * 0.3).normalized()
	var x := nose.cross(way.cross(Vector3.UP)).normalized()
	global_transform = Transform3D(Basis(x, nose, x.cross(nose)), was + ahead * fast * delta)
	if arena.shell and was.y < arena.shell.top() and global_position.y >= arena.shell.top():
		arena.only_here(arena.shell.open_roof.bind(global_position, 1.3, Vector3.UP + way))
	drag(ahead * fast)
	arena.only_here(exhaust.bind(was))
	if t >= FLIES:
		var where := way
		queue_free()
		arena.carriers.flash(where)

# The carrier who is chained to the warhead comes along.
func drag(speed: Vector3) -> void:
	if not is_instance_valid(tow) or not tow.parts or not tow.died or Engine.get_physics_frames() - tow.died > 90:
		return
	var chest: RigidBody3D = tow.parts[0]
	for b: RigidBody3D in tow.parts:
		b.collision_mask = 0
		b.sleeping = false
		b.linear_velocity = speed * 0.9 + ((global_transform * Vector3(0, -0.5, 0) - chest.global_position) * 9).limit_length(40)

func exhaust(was: Vector3) -> void:
	var tail := global_transform * TAIL
	var back := -global_basis.y.normalized()
	for k in 2:
		var at := tail.lerp(was + back * 0.6, k * 0.5)
		var fire = arena.burst(at, [Color("ffd070"), Color("ff7a18")][k], 12, [0.24, 0.42][k])
		fire.shine = [5.0, 2.6][k]
		fire.direction = back
		fire.spread = [10, 24][k]
		fire.slowest = 8
		fire.fastest = 24
		fire.damping = 14
		fire.gravity = 0
		fire.life = [0.16, 0.34][k]
		fire.shrinks = true
	var smoke = arena.burst(tail + back * 0.8, Color("cfc8bb").darkened(randf() * 0.35), 7, 0.62)
	smoke.direction = back
	smoke.spread = 40
	smoke.fastest = 5
	smoke.damping = 4
	smoke.gravity = 0.25
	smoke.life = 1.9
	smoke.shrinks = true

# Down between the towers, still blinking.
func fall() -> void:
	shine(beacon, float(fposmod(t, 0.3) < 0.15))
	if t > FALLS and t > 0:
		var at := global_position
		queue_free()
		if arena.carriers.busy(self) and not split:
			return
		plume(arena, [Vector3(at.x, arena.floor_y(maxi(arena.wave, 1)), at.z)], way, 1.3 if not split else 0.6)
		if not split:
			arena.carriers.flash(way)
	elif position.y < arena.floor_y(maxi(arena.wave, 1)) - 90:
		queue_free()

# --- What comes up past the edge ---

# Fire and smoke, from the given places up. out: which way is away from the roof, or zero for all round.
static func plume(in_arena: Node3D, from: Array, out: Vector3, secs: float) -> void:
	var p := Plume.new()
	p.arena = in_arena
	p.from = from
	p.out = out
	p.secs = secs
	in_arena.game.add_child(p)

class Plume extends Node3D:
	var arena: Node3D
	var from: Array = []
	var out := Vector3.ZERO
	var secs := 1.0
	var t := 0.0
	var light := OmniLight3D.new()

	func _ready() -> void:
		var middle := Vector3.ZERO
		for at: Vector3 in from:
			middle += at / from.size()
		light.light_color = Color("ff8a30")
		light.omni_range = 26
		light.position = middle + out * 2 + Vector3.DOWN * 3
		add_child(light)
		arena.play("floor_column" if out == Vector3.ZERO else "street_column", middle)
		arena.play("plume_bass", null, 0.85 if out == Vector3.ZERO else 1.0, 0 if out == Vector3.ZERO else 3)
		arena.player.rattle(1.7)
		arena.player.body.speed += Vector3(0, 1.4, 0)
		arena.player.neck.speed += Vector3(1.6, randfn(0, 0.8), randfn(0, 1.2))
		for g: RigidBody3D in arena.get_tree().get_nodes_in_group("gibs"):
			if not g.freeze:
				g.sleeping = false
				g.apply_central_impulse(Vector3(randfn(0, 1), randf_range(2, 4.5), randfn(0, 1)) * g.mass)

	func _physics_process(delta: float) -> void:
		t += delta
		var u := t / secs
		light.light_energy = 14 * (1 - u) * smoothstep(0, 0.08, t)
		if u >= 1:
			queue_free()
			return
		arena.only_here(feed.bind(u))

	func feed(u: float) -> void:
		for n in 3 if out else 6:
			var k: int = n % 3
			var at: Vector3 = from.pick_random()
			var aside := out.cross(Vector3.UP) * randfn(0, 3.2) if out else Vector3.ZERO
			at += aside + out * randf_range(0.8, 3.0) + Vector3.DOWN * randf_range(2.0, 5.0)
			var fire = arena.burst(at, [Color("ff5a10"), Color("ff9a28"), Color("ffcf6a")][k], 9, [1.25, 0.9, 0.6][k])
			fire.shine = [2.2, 3.0, 4.2][k]
			fire.direction = (Vector3.UP + out * 0.12).normalized()
			fire.spread = 11
			fire.slowest = 13
			fire.fastest = 31 * (1.1 - u * 0.5)
			fire.damping = 11
			fire.gravity = 0
			fire.life = 0.95
			fire.smallest = 0.4
			fire.shrinks = true
		if Engine.get_physics_frames() % 2:
			var at: Vector3 = from.pick_random() + out * 1.6 + Vector3.DOWN * 2
			if out:
				at += out.cross(Vector3.UP) * randfn(0, 3.5)
			var smoke = arena.burst(at, Color("2b2522"), 7, 1.6)
			smoke.direction = Vector3.UP
			smoke.spread = 16
			smoke.slowest = 7
			smoke.fastest = 17
			smoke.damping = 4
			smoke.gravity = 0.8
			smoke.life = 2.4
			smoke.shrinks = true

# --- With a rider (rodeo.gd) ---

func ridden_by(who: int) -> void:
	rider = who
	mood = "ridden"
	fuse = 0.0
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	collision_layer = 0
	collision_mask = 0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 50 # after the friends' bodies
	set_process(true)

# The rider is off again.
func lies_again(at: Vector3, speed: Vector3) -> void:
	rider = -1
	set_process(false)
	mood = "lies"
	collision_layer = Arena.DEAD
	collision_mask = Arena.SOLID
	freeze = false
	physics_interpolation_mode = Arena.GLIDES
	global_position = at
	reset_physics_interpolation()
	shove(speed)

# On a friend's machine the warhead is under the rider's body, however late the messages come, and with every frame, like the body: in steps the warhead was up to
# 2.5 metres away from the rider.
func _process(delta: float) -> void:
	if mood != "ridden" or not arena.coop or rider == arena.coop.net.me:
		return
	var m: Node3D = arena.coop.mates.get(rider)
	if not m:
		over_the_edge()
		return
	shine(beacon, float(fposmod(t, 0.36) < 0.16))
	global_position = m.global_position
	if goes: # which way the nose points
		global_basis = Basis(global_basis.get_rotation_quaternion().slerp(goes.at.basis.get_rotation_quaternion(), 1 - exp(-delta * 17)))

# --- For friends ---

func follow(delta: float) -> void:
	if not arena.coop:
		return
	next_word -= delta
	if touched > 0:
		goes = {}
		if linear_velocity.length() > 0.15: # this machine says so until the warhead lies still
			touched = maxf(touched, 1.0)
		if next_word <= 0 and (linear_velocity.length() > 0.15 or held > 0 or rested < 0.5):
			next_word = 0.1
			rested = rested + 0.1 if linear_velocity.length() < 0.15 else 0.0
			arena.carriers.tell(["goes", id, global_transform, linear_velocity])
	elif goes:
		sleeping = false
		var off: Vector3 = goes.at.origin - position
		apart = apart + delta if off.length() > 0.4 else 0.0
		if off.length() > 4 or apart > 1.0: # something keeps the warhead from getting there
			position = goes.at.origin
		linear_velocity = linear_velocity.lerp(goes.speed + off.limit_length(3) * 6, 0.5)
		if goes.speed.length() < 0.2 and off.length() < 0.05:
			goes = {}
