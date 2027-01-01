extends Node3D
# The kamikaze drone: a flying wedge with a propeller at the back, thrown like a paper plane. The drone dips, climbs far up into the sky, until
# the drone is only flashing lights and a whine, turns around and looks for the thickest crowd. Then the drone tips over and howls, louder and higher all the
# way down, and a red ring on the floor shows where. The drone can only turn so fast, so the drone always comes round in an arc.
# The drone's bang hurts more the higher the player is, like the zombies.

const Arena := preload("res://game/arena.gd")
const Trail := preload("res://game/trail.gd")
const Nails := preload("res://game/nails.gd")
const LASTS := 25.0 # seconds the drone waits up there for an enemy to come
const GLIDES := 0.5 # seconds before the engine pulls
const HIGH := 135.0 # higher than the tower. The drone overshoots, and more than 160 m can't be told to friends (`put_place` in mate.gd)
const OUT := 20.0 # how far from the player the drone flies before the drone turns around
const CLIMBS := 95.0 # metres a second
const TIPS := 0.95 # seconds the drone hangs there, nose down, and begins to howl
const FALLS := {pull = 200.0, most = 210.0} # how quickly the drone gets faster after that, and how fast at most
const REACH := 10.0
const DAMAGE := 1100 # on floor 1. Every enemy near the bang is gone
const SURE := 6.5 # nearer than this nobody lives
const BREAKS := 6.0 # and no crate stays whole
const CROWD := 4.5 # how close together enemies have to be to count as one crowd
const WIDER := 1.35 # times as wide a bang with MORE POWDER of the dead tree
const HEADS := [-1, 1] # HYDRA: the drones that come off the drone up there, to the left and to the right
const GROWS := 2.4 # the drone is as long as a car. In the player's hand the drone is small

static var made := {}

var arena: Node3D
var velocity := Vector3.ZERO
var mood := "glide" # climb, circle, dive
var since := 0.0 # in that mood
var left := LASTS
var look: Node3D
var goal := Vector3.ZERO # what the drone is over, or falling on
var out := Vector3.FORWARD
var foe: Node3D # the middle of the crowd
var mark: Node3D
var bank := 0.0
var ribbon: Trail3D
var wide := WIDER if Nails.has("powder") else 1.0
var hatched := false # one of the heads of the HYDRA

func _init() -> void:
	physics_interpolation_mode = Arena.GLIDES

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
	if arena.rig and position.y + minf(velocity.y * delta, 0) < floor_here() + 4: # nothing flies through a walkway
		var hit: Dictionary = arena.ray(position, position + velocity * delta, Arena.GRATE | Arena.RAILS)
		if hit and mark: # enemies under the walkway get the bang all the same
			goal = hit.position
			boom()
			return
		velocity = arena.rig.glances(position, velocity, delta)
	position += velocity * delta
	# The drone's nose points where the drone is going, and the drone leans into the turns.
	if velocity.length() > 0.5:
		var ahead := velocity.normalized()
		var was := -basis.z
		bank = lerpf(bank, clampf(was.cross(ahead).y * -14, -1.1, 1.1), 0.15)
		var up := Vector3.UP if absf(ahead.y) < 0.97 else basis.y if absf(basis.y.dot(ahead)) < 0.95 else basis.z
		basis = basis.slerp(Basis.looking_at(ahead, up) * Basis(Vector3.BACK, -bank), 0.35).orthonormalized()
	blink(look, delta, mood == "dive")
	if mood != "glide":
		if not ribbon:
			ribbon = burning(self)
			arena.game.add_child(ribbon)
		widens(ribbon, position.distance_to(arena.player.position), mood == "dive")
	noise()

# A line of fire behind the drone, because the drone is far away and small. The further away, the wider, and widest on the way down.
static func burning(drone: Node3D) -> Trail3D:
	return Trail.behind(drone, Vector3(0, 0, 1.1), "fire", {across = 5.0, along = 1.6, lasts = 0.6})

static func widens(line: Trail3D, far: float, dives: bool) -> void:
	line.width = maxf(far * (0.014 if not dives else 0.035), 0.4)
	line.lifetime = 0.6 if not dives else 0.35

# A growl that gets smaller as the drone climbs. On the way down the drone howls, and the player hears nothing else.
func noise() -> void:
	var comes := clampf((since - TIPS * 0.2) / (TIPS + 1.0), 0, 1) if mood == "dive" and mark else 0.0
	if mood != "glide":
		flyby(arena, self, velocity, since if mood == "dive" and mark else -1, goal)
	if mood == "dive" and mark:
		arena.player.rattle(0.55 * comes ** 3)

# Leave a hole in the wind at the top. The first note bends as the nose
# tips over. The rest of the climb in pitch follows distance to the mark.
static func flyby(where: Node3D, drone: Node3D, speed: Vector3, tipped: float, target: Vector3, gain := 0.0) -> void:
	var high := smoothstep(22, HIGH * 0.87, drone.global_position.y - where.player.position.y)
	var pitch := 0.71 + minf(speed.length() * 0.009, 0.84)
	where.sounds.engine(drone, "prop", pitch * (1 - 0.21 * high), gain - (22.0 if tipped >= 0 else 17.0 * high))
	if tipped < 0:
		return
	var tip := smoothstep(0, TIPS + 0.19, tipped)
	var closing := clampf(1 - drone.global_position.distance_to(target) / HIGH, 0, 1)
	var shudder := 0.037 * sin(tipped * 23 + sin(tipped * 31)) + 0.016 * sin(tipped * 61)
	var scream := 0.48 + 0.64 * tip + 0.85 * closing + shudder
	where.sounds.engine(drone, "siren", scream, gain - 4 + 6 * tip + 2 * closing)
	where.sounds.engine(drone, "dive_air", 0.78 + 0.43 * tip - 0.27 * closing, gain - 12 + 10 * tip + 10 * closing)

# Turns towards a direction, but only so fast.
func steer(to: Vector3, fast: float, speed: float, delta: float, pulls := 1.6) -> void:
	var way := velocity.normalized()
	var axis := way.cross(to)
	var angle := way.angle_to(to)
	if axis.length() < 0.001:
		axis = Vector3.UP
	way = way.rotated(axis.normalized(), minf(angle, fast * delta))
	velocity = way * lerpf(velocity.length(), speed, 1 - exp(-delta * pulls))

# Down a bit, before the drone catches the air.
func glide(delta: float) -> void:
	velocity.y -= 7.0 * delta
	var ground: float = arena.player.position.y + 1.3
	if position.y < ground:
		velocity.y = maxf(velocity.y, 1.5)
	if since > GLIDES and not (arena.rig and arena.rig.covers(position) and since < GLIDES * 4): # first out from under the walkway
		arena.play_for_all("ignition", position)
		turn_to("climb")

func climb(delta: float) -> void:
	if arena.rig and position.y < floor_here() + 5: # straight up between the walkways
		steer(Vector3.UP, 9.0, 13, delta, 6.0)
		puff(0.5)
		return
	var top: Vector3 = arena.city.middle * Vector3(1, 0, 1) + out * OUT + Vector3.UP * (floor_here() + HIGH + 6)
	steer((top - position).normalized(), 2.0, CLIMBS, delta, 2.4)
	puff(0.5)
	if position.y > floor_here() + HIGH:
		turn_to("circle")

# Round and round, until there's an enemy down there.
func circle(delta: float) -> void:
	left -= delta * float(not arena.is_cleared()) # you can take your time between two floors
	var ahead := velocity * Vector3(1, 0, 1)
	var home: Vector3 = arena.city.middle * Vector3(1, 0, 1) + Vector3.UP * (floor_here() + HIGH) - position
	steer((ahead.normalized().rotated(Vector3.UP, 0.5) + home / 30).normalized(), 2.6, 24, delta, 4.0) # tight enough to stay clear of the towers
	if since < 0.35:
		return
	foe = thickest()
	if foe:
		if Nails.has("hydra") and not hatched:
			splits()
		goal = foe.position
		show_mark()
		arena.play_for_all("lock_on", position)
		turn_to("dive")
	elif left <= 0 or arena.over: # no enemy came: off the roof with the drone
		foe = null
		goal = position + out * 60 + Vector3.DOWN * 160
		turn_to("dive")

func dive(delta: float) -> void:
	if is_instance_valid(foe) and foe.health > 0:
		goal = goal.lerp(foe.position + foe.velocity * 0.3, 1 - exp(-delta * 5))
	var to := goal + Vector3.UP * 0.7 - position
	if since < TIPS or velocity.normalized().angle_to(to) > 0.6 and since < TIPS * 2: # over the top, slowly
		steer(to.normalized(), 3.6, 11, delta, 3.0)
	else:
		velocity = velocity.normalized().slerp(to.normalized(), 1 - exp(-delta * 14)) * minf(velocity.length() + FALLS.pull * delta, FALLS.most)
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
	return thickest_of(arena, get_tree().get_nodes_in_group("drones").filter(func(d: Node) -> bool: return d != self and "hatched" in d and is_instance_valid(d.mark)).map(func(d: Node) -> Vector3: return d.goal))

# The drone bursts into three, and the two others go for other crowds, one after the other.
func splits() -> void:
	hatched = true
	arena.play_for_all("deploy", position, 0.8)
	for color: String in ["ffd890", "ff7a2a"]:
		var b = arena.burst(position, Color(color), 40, 0.5)
		b.fastest = 22
		b.life = 0.7
		b.shine = 3.0
	for way: int in HEADS:
		var head: Node3D = get_script().new()
		head.arena = arena
		head.hatched = true
		head.position = position + basis.x * way * 1.5
		head.velocity = velocity.rotated(Vector3.UP, -way * 1.1)
		arena.game.add_child(head)
		head.name = "kamikaze"
		head.mood = "circle"
		head.since = -0.3 if way < 0 else -0.75
		head.look.scale = look.scale
		arena.player.kit.flying.append(head)

# The enemy with the most other enemies around. A boss counts for many.
static func thickest_of(where: Node3D, taken := []) -> Node3D:
	var best: Node3D
	var most := 0.0
	var all := where.get_tree().get_nodes_in_group("enemies").filter(func(e: Node3D) -> bool: return e.health > 0 and e.rising <= 0 and e.kind != "crow" and not where.player.holds.keeps(e))
	for e: Node3D in all:
		var worth := 0.0
		for other: Node3D in all:
			if other.position.distance_to(e.position) < CROWD:
				worth += 6.0 if other.boss else 2.5 if other.slams else 1.0
		worth -= 0.6 * float(e.position.distance_to(where.player.position) < 4) # rather not on your head
		if taken.any(func(at: Vector3) -> bool: return at.distance_to(e.position) < REACH * 0.7): # where another head of the HYDRA comes down
			worth *= 0.2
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
		for e: Node3D in arena.near(at + Vector3.DOWN * 0.9, REACH * wide): # most enemies are thrown out of the bang whole. All in shreds at once takes too long
			if randf() < 0.7 and not e.boss:
				e.sliced = true
				e.burst = true
		arena.blast(at, REACH * wide, much, true, "detonate")
		for e: Node3D in arena.near(at + Vector3.DOWN * 0.9, SURE * wide): # nobody this near crawls away
			arena.later.append([e.get_instance_id(), "hurt", [much]])
		var here: Vector2i = arena.cell_of(at)
		for c: Vector2i in arena.map.keys().filter(func(c: Vector2i) -> bool: return arena.map[c] == "c" and Vector2(c - here).length() * Arena.CELL < BREAKS * wide):
			arena.later.append([arena.get_instance_id(), "smash", [c, (arena.cell_center(c.x, c.y) - at * Vector3(1, 0, 1)).normalized()]])
		arena.only_here(blaze.bind(arena, at, wide))
		if arena.coop:
			arena.coop.net.tell("detonates", [at, wide])
	queue_free()

# What the player sees, hears and feels of the bang, wherever the player stands and no matter which player threw the drone.
static func blaze(in_arena: Node3D, at: Vector3, wide := 1.0) -> void:
	var p = in_arena.player
	var far: float = at.distance_to(p.position)
	var near := clampf(1.5 - far / 26, 0, 1)
	var away: Vector3 = ((p.position - at) * Vector3(1, 0, 1)).normalized()
	p.rattle(2.0 * near)
	p.velocity += away * 5.0 * clampf(1.4 - far / 14, 0, 1)
	p.body.speed += p.basis.inverse() * away * 3.4 * near + Vector3.DOWN * 1.6 * near
	p.neck.speed += Vector3(randf_range(-3, 1.5), randf_range(-1.5, 1.5), randf_range(-3, 3)) * near
	p.arms.speed += p.basis.inverse() * away * 2.0 * near + Vector3.UP * 1.5 * near
	in_arena.faint = maxf(in_arena.faint, 0.55 * clampf(1.5 - far / 16, 0, 1)) # your ears close up for a moment
	in_arena.play("shrapnel", at)
	in_arena.play("concussion", at, 0.91 + 0.14 * near, 2 * near)
	burn(in_arena, at, wide)
	for i in 14:
		in_arena.splat(at + Vector3(randfn(0, 2.4) * wide, -0.68, randfn(0, 2.4) * wide), Vector3.UP, randf_range(1.6, 3.6) * wide, in_arena.SOOT, 1)

# A ball of fire that rolls up out of the roof, with smoke after the fire. The fire is fed bit by bit, because all bursts share one mesh,
# and the blood of a whole crowd would push out a fire that is there all at once.
static func burn(in_arena: Node3D, at: Vector3, wide := 1.0) -> void:
	var ring = in_arena.burst(at + Vector3.DOWN * 0.3, Color("ff8a28"), 60, 1.1) # over the floor
	ring.direction = Vector3.UP
	ring.spread = 84
	ring.slowest = 14 * wide
	ring.fastest = 27 * wide
	ring.damping = 18
	ring.gravity = 0.0
	ring.life = 0.85
	ring.shine = 3.0
	ring.shrinks = true
	var dust = in_arena.burst(at + Vector3.DOWN * 0.4, Color("6a6154"), 90, 0.42) # and the wind of the bang, further out
	dust.direction = Vector3.UP
	dust.spread = 87
	dust.slowest = 18 * wide
	dust.fastest = 34 * wide
	dust.damping = 17
	dust.gravity = 0.3
	dust.life = 1.5
	dust.shrinks = true
	var light := Arena.lamp_of(Color("ff8a38"), 40, 26 * in_arena.hud.Settings.flashes(), at + Vector3.UP * 2.5)
	light.add_to_group("flashes")
	in_arena.game.add_child(light)
	var dim := light.create_tween()
	dim.tween_property(light, "light_energy", 7.0 * in_arena.hud.Settings.flashes(), 0.35)
	dim.tween_property(light, "light_energy", 0.0, 2.2)
	dim.tween_callback(light.queue_free)
	var done := [0]
	var feed := light.create_tween().set_loops(32)
	feed.tween_callback(func() -> void:
		var u: float = done[0] / 32.0
		done[0] += 1
		in_arena.apart = true # everybody has this fire
		for i in 2 if done[0] < 7 else 0: # what's left of the drone, and of the roof, still burning
			var size := Vector3(randf_range(0.6, 1), randf_range(0.4, 1), randf_range(0.6, 1.4)) * randf_range(0.12, 0.36)
			var look := Arena.glow(Color("ff8a2a"), 2.2) if done[0] % 3 else Arena.matte(Color("2c2826"))
			in_arena.gib_body(Arena.mesh_box(size, look), Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), at + Vector3.UP * 0.4), AABB(-size / 2, size),
				Vector3(randfn(0, 1), randf_range(0.5, 1.7), randfn(0, 1)).normalized() * randf_range(7, 17), look)
		if u < 0.75:
			for k in 2:
				var fire = in_arena.burst(at + Vector3(randfn(0, 1.1), u * 12, randfn(0, 1.1)) * wide, [Color("ff5a10"), Color("ffb038")][k], int(lerpf(26, 11, u)), lerpf(2.3, 1.5, u) * (1.0 - k * 0.3) * wide)
				fire.direction = Vector3.UP
				fire.spread = 75
				fire.slowest = 1.5
				fire.fastest = lerpf(12, 5.0, u)
				fire.damping = 5
				fire.gravity = 3.0
				fire.life = 0.55
				fire.shine = [2.0, 3.5][k]
				fire.shrinks = true
		if u > 0.15:
			var smoke = in_arena.burst(at + Vector3(randfn(0, 1.0), 1.0 + u * 10, randfn(0, 1.0)), Color("2c2826").lightened(randf() * 0.08), 10, 2.3)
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
			bits.fastest = 24
			bits.life = 2.6
			bits.shine = 0.0 if done[0] % 4 == 1 else 3.0
			bits.gravity = -13
		in_arena.apart = false).set_delay(0.07)

func swept(_way: Vector3) -> void:
	if mood != "glide": # the drone is over the wave
		return
	arena.explode(position, 3.5)
	queue_free()

func _exit_tree() -> void:
	Arena.rid(mark)

# --- What the drone looks like ---

static func turn_prop(root: Node3D, by: float) -> void:
	root.get_node("prop").rotation.z += by

# The drone's lights: red at the front, and white at the wing tips, one after the other, two flashes each. As big as the lights have to be, so the player
# always sees where the drone is. On the way down the lights go mad.
static func blink(root: Node3D, delta: float, mad := false) -> void:
	var t: float = root.get_meta("blinks", 0.0) + delta
	root.set_meta("blinks", t)
	var camera := root.get_viewport().get_camera_3d()
	if not camera:
		return
	var far := root.global_position.distance_to(camera.global_position)
	for i in 3:
		var star: Node3D = root.get_node("star%d" % i)
		var u := fposmod(t * (1.1 if not mad else 5.0) + i * 0.5, 1.0)
		star.visible = u < 0.16 or u > 0.26 and u < 0.42 if i < 2 else u < 0.6 or mad
		if star.visible: # facing you
			star.global_basis = camera.global_basis.orthonormalized().scaled_local(Vector3.ONE * maxf(far * (0.11 if not mad else 0.17), 0.6))

# The drone's nose is -z.
static func model() -> Node3D:
	if made.is_empty():
		make()
	var root := Node3D.new()
	for name: String in ["wing", "prop", "eye"]:
		var m := MeshInstance3D.new()
		m.name = name
		m.mesh = made[name]
		root.add_child(m)
	for i in 3:
		var star := MeshInstance3D.new()
		star.name = "star%d" % i
		star.mesh = made.white if i < 2 else made.red
		star.position = Vector3(0.41 * (i * 2 - 1), 0.03, 0.17) if i < 2 else Vector3(0, 0, -0.44)
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star.hide()
		root.add_child(star)
	root.get_node("prop").position = Vector3(0, 0, 0.35)
	root.get_node("prop").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

static func make() -> void:
	var skin := [Arena.matte(Color("a9ac9c")), Arena.matte(Color("9a9d8e")), Arena.matte(Color("b5b7a8"))]
	var dark := Arena.matte(Color("2a2c2b"))
	var red := Arena.matte(Color("a3221b"))
	var steel := Arena.matte(Color("7d8584"))
	var rng := Arena.seeded(4)
	var wing := Node3D.new()
	const B := 0.05
	for row in 12: # a triangle, a step wider each time
		var z := -0.28 + row * B
		var half := 0.045 + row * 0.03
		for side: float in [-1, 1]:
			wing.add_child(Arena.mesh_box(Vector3(half, 0.022, B), skin[rng.randi() % 3], Vector3(side * half / 2, 0, z)))
			wing.add_child(Arena.mesh_box(Vector3(0.03, 0.026, B), dark, Vector3(side * (half + 0.012), 0, z)))
	for row in 13: # the body, with the bang in the nose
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
	var eye := Node3D.new() # what the player sees of the drone when the drone is far up
	eye.add_child(Arena.mesh_box(Vector3(0.05, 0.03, 0.05), Arena.glow(Color("ff3a1c"), 6), Vector3(0, -0.045, -0.2)))
	for side: float in [-1, 1]:
		eye.add_child(Arena.mesh_box(Vector3(0.03, 0.03, 0.03), Arena.glow(Color("ffd890"), 5), Vector3(side * 0.41, 0, 0.17)))
	made.eye = Arena.merge(eye).mesh
	eye.free()
	for name: String in ["white", "red"]: # a flash, with rays
		var star := Node3D.new()
		var lit := Arena.glow(Color("fff2d8"), 7) if name == "white" else Arena.glow(Color("ff1206"), 2.6)
		star.add_child(Arena.mesh_box(Vector3.ONE * 0.13, lit))
		for r: Array in [[0.0, 0.95], [PI / 2, 0.95], [PI / 4, 0.42], [-PI / 4, 0.42]]:
			var ray := Arena.mesh_box(Vector3(r[1], 0.028, 0.028), lit)
			ray.rotation.z = r[0]
			star.add_child(ray)
		made[name] = Arena.merge(star).mesh
		star.free()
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
