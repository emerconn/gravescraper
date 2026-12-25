extends Node3D
# The kamikaze drone: a flying wedge with a propeller at the back, thrown like a paper plane. It dips, climbs until it's only a
# light and a whine, turns around, looks for the thickest crowd and comes down on it. A red ring on the floor shows where. It
# flies by turning only so fast, so it always comes round in an arc. Its bang hurts more the higher you are, like the zombies.

const Arena := preload("res://game/arena.gd")
const LASTS := 25.0 # seconds it waits up there for somebody to come
const GLIDES := 0.5 # seconds before the engine pulls
const HIGH := 36.0
const OUT := 26.0 # how far from you it flies before it turns around
const REACH := 7.5
const DAMAGE := 700 # on floor 1. Every one near it is gone
const SURE := 5.0 # nearer than this nobody lives
const CROWD := 4.5 # how close together they have to be to count as one
const GROWS := 2.4 # it's as long as a car. In your hand it isn't

static var made := {}

var arena: Node3D
var velocity := Vector3.ZERO
var mood := "glide" # climb, circle, dive
var since := 0.0 # in it
var left := LASTS
var look: Node3D
var goal := Vector3.ZERO # what it's over, or falling on
var out := Vector3.FORWARD
var foe: Node3D # the middle of the crowd
var mark: Node3D
var hum := 0.0
var bank := 0.0

func _ready() -> void:
	add_to_group("drones")
	look = model()
	add_child(look)
	out = (velocity * Vector3(1, 0, 1)).normalized()

func turn_to(what: String) -> void:
	mood = what
	since = 0

func _physics_process(delta: float) -> void:
	since += delta
	look.scale = look.scale.lerp(Vector3.ONE * (GROWS if mood != "glide" else 1.0), 1 - exp(-delta * 2))
	turn_prop(look, delta * 55)
	call(mood, delta)
	if is_queued_for_deletion():
		return
	position += velocity * delta
	# Its nose is where it's going, and it leans into its turns.
	if velocity.length() > 0.5:
		var ahead := velocity.normalized()
		var was := -basis.z
		bank = lerpf(bank, clampf(was.cross(ahead).y * -14, -1.1, 1.1), 0.15)
		var up := Vector3.UP if absf(ahead.y) < 0.97 else basis.y if absf(basis.y.dot(ahead)) < 0.95 else basis.z
		basis = basis.slerp(Basis.looking_at(ahead, up) * Basis(Vector3.BACK, -bank), 0.35).orthonormalized()
	hum -= delta
	if hum <= 0:
		hum = 0.4
		arena.play_for_all("spin", position, 0.75 if mood != "dive" else 1.3 + since * 0.8, 0 if mood != "dive" else 6)

# Turns towards a direction, but only so fast.
func steer(to: Vector3, fast: float, speed: float, delta: float) -> void:
	var way := velocity.normalized()
	var axis := way.cross(to)
	var angle := way.angle_to(to)
	if axis.length() < 0.001:
		axis = Vector3.UP
	way = way.rotated(axis.normalized(), minf(angle, fast * delta))
	velocity = way * lerpf(velocity.length(), speed, 1 - exp(-delta * 1.6))

# Down a bit, before it catches the air.
func glide(delta: float) -> void:
	velocity.y -= 7.0 * delta
	var ground: float = arena.player.position.y + 1.3
	if position.y < ground:
		velocity.y = maxf(velocity.y, 1.5)
	if since > GLIDES:
		arena.play("hurl", position, 0.8, 0)
		turn_to("climb")

func climb(delta: float) -> void:
	var top: Vector3 = arena.city.middle * Vector3(1, 0, 1) + out * OUT + Vector3.UP * (floor_here() + HIGH + 6)
	steer((top - position).normalized(), 1.7, 27, delta)
	puff(0.5)
	if position.y > floor_here() + HIGH:
		turn_to("circle")

# Round and round, until there's somebody down there.
func circle(delta: float) -> void:
	left -= delta * float(not arena.next) # you can take your time between two floors
	var ahead := velocity * Vector3(1, 0, 1)
	var home: Vector3 = arena.city.middle * Vector3(1, 0, 1) + Vector3.UP * (floor_here() + HIGH) - position
	steer((ahead.normalized().rotated(Vector3.UP, 0.5) + home / 40).normalized(), 1.5, 22, delta)
	if since < 0.35:
		return
	foe = thickest()
	if foe:
		goal = foe.position
		show_mark()
		arena.play("awaken", arena.player.position, 1.5, -3)
		turn_to("dive")
	elif left <= 0 or arena.over: # nobody came: off the roof with it
		foe = null
		goal = position + out * 60 + Vector3.DOWN * 160
		turn_to("dive")

func dive(delta: float) -> void:
	if is_instance_valid(foe) and foe.health > 0:
		goal = goal.lerp(foe.position + foe.velocity * 0.3, 1 - exp(-delta * 5))
	var to := goal + Vector3.UP * 0.7 - position
	var near := velocity.normalized().angle_to(to) < 0.5
	steer(to.normalized(), 3.4 if not near else 7.0, 24 if not near else 70, delta)
	puff(1.0)
	if mark:
		mark.position = goal + Vector3.UP * 0.05
		mark.rotation.y += delta * (1 + since * 3)
		mark.scale = Vector3.ONE * (1 + 0.06 * sin(since * 26))
	if to.length() < 2.2 + velocity.length() * delta or since > 6 or mark and position.y < goal.y + 0.8:
		boom()

func floor_here() -> float:
	return arena.floor_y(maxi(arena.wave, 1))

func thickest() -> Node3D:
	return thickest_of(arena)

# Whoever has the most others around them. A boss counts for many.
static func thickest_of(where: Node3D) -> Node3D:
	var best: Node3D
	var most := 0.0
	var all := where.get_tree().get_nodes_in_group("enemies").filter(func(e: Node3D) -> bool: return e.health > 0 and e.rising <= 0 and e.kind != "crow" and e != where.player.leech)
	for e: Node3D in all:
		var worth := 0.0
		for other: Node3D in all:
			if other.position.distance_to(e.position) < CROWD:
				worth += 6.0 if other.boss else 2.5 if other.slams else 1.0
		worth -= 0.6 * float(e.position.distance_to(where.player.position) < 4) # rather not on your head
		if worth > most:
			most = worth
			best = e
	return best

func show_mark() -> void:
	mark = Node3D.new()
	var m := MeshInstance3D.new()
	m.mesh = made.mark
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.add_child(m)
	mark.position = goal
	arena.game.add_child(mark)

func puff(much: float) -> void:
	if Engine.get_physics_frames() % 3 == 0:
		var smoke = arena.burst(position + basis.z * 1.1, Color("55504a"), 2, 0.16 * much + 0.08)
		smoke.life = 0.9
		smoke.fastest = 0.6
		smoke.gravity = 0.4

func boom() -> void:
	var at := position if not mark else goal + Vector3.UP * 0.7
	if mark:
		mark.queue_free()
		var much: int = int(DAMAGE * arena.Enemy.toughness(arena.wave))
		for e: Node3D in arena.near(at + Vector3.DOWN * 0.9, REACH): # most of them are thrown out of it whole. All in shreds at once takes too long
			if randf() < 0.7 and not e.boss:
				e.sliced = true
				e.burst = true
		arena.blast(at, REACH, much)
		for e: Node3D in arena.near(at + Vector3.DOWN * 0.9, SURE): # nobody this near crawls away
			arena.later.append([e.get_instance_id(), "hurt", [much]])
		blaze(arena, at)
		if arena.coop:
			arena.coop.net.tell("blaze", [at])
		for i in 9:
			arena.splat(at * Vector3(1, 0, 1) + Vector3(randfn(0, 1.6), goal.y, randfn(0, 1.6)), Vector3.UP, randf_range(1.0, 2.2), Color("0b0a09"))
		var p = arena.player
		var near := clampf(1.4 - at.distance_to(p.position) / 22, 0, 1)
		p.shake = maxf(p.shake, 1.7 * near)
		p.body.speed += p.basis.inverse() * ((p.position - at) * Vector3(1, 0, 1)).normalized() * 2.2 * near + Vector3.DOWN * near
		p.neck.speed += Vector3(randf_range(-2, 1), randf_range(-1, 1), randf_range(-2, 2)) * near
		arena.play_for_all("nuke", at, 1.5, -6)
		arena.play_for_all("debris", at, 1.0, 2)
	queue_free()

# A ball of fire that rolls up out of the roof, with smoke after it. It's fed bit by bit, because all bursts share one mesh,
# and the blood of a whole crowd would push out one that's there all at once.
static func blaze(in_arena: Node3D, at: Vector3) -> void:
	var ring = in_arena.burst(at + Vector3.DOWN * 0.3, Color("ff8a28"), 46, 0.8) # over the floor
	ring.direction = Vector3.UP
	ring.spread = 84
	ring.slowest = 9
	ring.fastest = 17
	ring.damping = 15
	ring.gravity = 0.0
	ring.life = 0.7
	ring.shine = 3.0
	ring.shrinks = true
	var light := OmniLight3D.new()
	light.position = at + Vector3.UP * 2.5
	light.light_color = Color("ff8a38")
	light.light_energy = 14
	light.omni_range = 26
	light.add_to_group("flashes")
	in_arena.game.add_child(light)
	var dim := light.create_tween()
	dim.tween_property(light, "light_energy", 5.0, 0.35)
	dim.tween_property(light, "light_energy", 0.0, 1.5)
	dim.tween_callback(light.queue_free)
	var done := [0]
	var feed := light.create_tween().set_loops(24)
	feed.tween_callback(func() -> void:
		var u: float = done[0] / 24.0
		done[0] += 1
		if u < 0.75:
			for k in 2:
				var fire = in_arena.burst(at + Vector3(randfn(0, 0.7), u * 7.5, randfn(0, 0.7)), [Color("ff5a10"), Color("ffb038")][k], int(lerpf(24, 9, u)), lerpf(1.5, 0.9, u) * (1.0 - k * 0.3))
				fire.direction = Vector3.UP
				fire.spread = 75
				fire.slowest = 1.5
				fire.fastest = lerpf(7.5, 3.0, u)
				fire.damping = 5
				fire.gravity = 3.0
				fire.life = 0.55
				fire.shine = [2.0, 3.5][k]
				fire.shrinks = true
		if u > 0.15:
			var smoke = in_arena.burst(at + Vector3(randfn(0, 0.6), 1.0 + u * 5.5, randfn(0, 0.6)), Color("2c2826").lightened(randf() * 0.08), 9, 1.5)
			smoke.direction = Vector3.UP
			smoke.spread = 45
			smoke.slowest = 1.0
			smoke.fastest = 4.0
			smoke.damping = 1.6
			smoke.gravity = 0.7
			smoke.life = 2.6
			smoke.smallest = 0.5
			smoke.shrinks = true
		if done[0] % 6 == 1: # stones and burning bits, that come down again
			var bits = in_arena.burst(at, Color("4c4842") if done[0] % 4 == 1 else Color("ff9a30"), 24, 0.14)
			bits.direction = Vector3.UP
			bits.spread = 48
			bits.slowest = 5
			bits.fastest = 17
			bits.life = 2.2
			bits.shine = 0.0 if done[0] % 4 == 1 else 3.0
			bits.gravity = -13).set_delay(0.07)

func swept(_way: Vector3) -> void:
	if mood != "glide": # it's over the wave
		return
	arena.explode(position, 3.5)
	queue_free()

func _exit_tree() -> void:
	if is_instance_valid(mark):
		mark.queue_free()

# --- What it looks like ---

static func turn_prop(root: Node3D, by: float) -> void:
	root.get_node("prop").rotation.z += by

# Its nose is -z.
static func model() -> Node3D:
	if made.is_empty():
		make()
	var root := Node3D.new()
	for name: String in ["wing", "prop", "eye"]:
		var m := MeshInstance3D.new()
		m.name = name
		m.mesh = made[name]
		root.add_child(m)
	root.get_node("prop").position = Vector3(0, 0, 0.35)
	root.get_node("prop").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

static func make() -> void:
	var skin := [Arena.matte(Color("a9ac9c")), Arena.matte(Color("9a9d8e")), Arena.matte(Color("b5b7a8"))]
	var dark := Arena.matte(Color("2a2c2b"))
	var red := Arena.matte(Color("a3221b"))
	var steel := Arena.matte(Color("7d8584"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var wing := Node3D.new()
	const B := 0.05
	for row in 12: # a triangle, a step wider each time
		var z := -0.28 + row * B
		var half := 0.045 + row * 0.03
		for side: float in [-1, 1]:
			wing.add_child(Arena.mesh_box(Vector3(half, 0.022, B), skin[rng.randi() % 3], Vector3(side * half / 2, 0, z)))
			wing.add_child(Arena.mesh_box(Vector3(0.03, 0.026, B), dark, Vector3(side * (half + 0.012), 0, z)))
	for row in 13: # the body, with the bang in its nose
		var z := -0.4 + row * 0.055
		var fat := 0.052 if row < 1 else 0.075 if row < 2 else 0.095 if row < 11 else 0.075
		wing.add_child(Arena.mesh_box(Vector3(fat, fat * 0.85, 0.055), red if row in [2, 3] else dark if row < 1 or row > 11 else skin[rng.randi() % 3], Vector3(0, 0.012, z)))
	for side: float in [-1, 1]: # fins at the tips, up and down
		wing.add_child(Arena.mesh_box(Vector3(0.016, 0.15, 0.12), skin[1], Vector3(side * 0.4, 0, 0.25)))
		wing.add_child(Arena.mesh_box(Vector3(0.02, 0.05, 0.13), red, Vector3(side * 0.4, 0.06, 0.25)))
	wing.add_child(Arena.mesh_box(Vector3(0.05, 0.05, 0.04), steel, Vector3(0, 0.012, 0.33)))
	made.wing = Arena.merge(wing).mesh
	wing.free()
	var prop := Node3D.new()
	prop.add_child(Arena.mesh_box(Vector3(0.3, 0.026, 0.008), dark, Vector3(0, 0.012, 0)))
	prop.add_child(Arena.mesh_box(Vector3(0.026, 0.3, 0.008), dark, Vector3(0, 0.012, 0.003)))
	prop.add_child(Arena.mesh_box(Vector3(0.035, 0.035, 0.03), steel, Vector3(0, 0.012, 0.008)))
	made.prop = Arena.merge(prop).mesh
	prop.free()
	var eye := Node3D.new() # what you see of it when it's far up
	eye.add_child(Arena.mesh_box(Vector3(0.05, 0.03, 0.05), Arena.glow(Color("ff3a1c"), 6), Vector3(0, -0.045, -0.2)))
	for side: float in [-1, 1]:
		eye.add_child(Arena.mesh_box(Vector3(0.03, 0.03, 0.03), Arena.glow(Color("ffd890"), 5), Vector3(side * 0.41, 0, 0.17)))
	made.eye = Arena.merge(eye).mesh
	eye.free()
	var mark := Node3D.new()
	var glow := Arena.glow(Color("ff2a1c"), 3)
	for i in 40:
		if i % 5 == 4:
			continue
		var a := i * TAU / 40
		var piece := Arena.mesh_box(Vector3(0.62, 0.03, 0.14), glow, Vector3(sin(a), 0, cos(a)) * REACH * 0.72)
		piece.rotation.y = a
		mark.add_child(piece)
	for i in 4:
		var a := i * PI / 2
		var piece := Arena.mesh_box(Vector3(0.14, 0.03, 1.3), glow, Vector3(sin(a), 0, cos(a)) * 1.4)
		piece.rotation.y = a
		mark.add_child(piece)
	made.mark = Arena.merge(mark).mesh
	mark.free()
