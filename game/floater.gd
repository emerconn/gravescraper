extends "res://game/enemy.gd"
# The bloated: so full of gas that the body floats. The bloated climbs out of the grave thin, swells up and drifts after the player, over walls and
# gaps. Shoot the belly and the bloated bursts, raining acid on everyone below, the player too (downpour.gd). Above the player the bloated bursts without a shot.
# Every hole lets out a jet of gas that pushes the bloated away, so the player can steer the bloated over the other enemies first.
# A deadly headshot doesn't burst the bloated: the bloated lets go of all the gas at once and whizzes off like a balloon.
# A bloated that has lost the gas and was raised again walks, like any other zombie.

const Downpour := preload("res://game/downpour.gd")
const LOW := 2.0 # how high the feet hang above the floor
const HIGH := Arena.WALL_H + 0.4 # and over a wall
const FILL := 1.7 # seconds to swell up
const FUSE := {near = 1.3, time = 1.8} # this close to right above the player the bloated begins to burst, and how long bursting takes
const LEAK := 1.6 # seconds of whizzing about
const MIDDLE := 1.48 # of the belly, above the feet
const GAS := Color("a9c84a")

static var boils: Mesh

var air := 0.0 # how full the bloated is, 0-1
var fuse := 0.0 # seconds since the bloated began to burst
var pressure: Node
var empty := false # for good
var leaking := false
var in_head := false # where the last hit was
var burst_open := false
var blisters := MeshInstance3D.new()
var drift := Vector3.ZERO # where hits push the bloated
var holes: Array[Array] = [] # [where in the belly, seconds of gas left]
var lean := Vector3.ZERO # of the whole body
var rolling := 0.0
var high := LOW
var out_by := Vector3.INF # the way out from under a walkway (rig.gd)
var was := Vector3.ZERO
var tossed := false # by the player, so the bloated bursts on whatever the body meets
var wait_drip := 0.0
var gurgle := randf_range(1, 3)

func _ready() -> void:
	size = 1.15
	super()
	carry = 3
	lame = -1
	skin.emission = Color("4fc80a") # the light in the belly shines through
	if not boils:
		boils = make_boils()
	blisters.mesh = boils
	blisters.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pieces[0].mesh.add_child(blisters)
	round_hull()
	swell()

func round_hull() -> void:
	hull.shape.radius = 0.8 * size
	hull.shape.height = 2.5 * size
	hull.rotation.x = 0
	hull.position.y = 1.25 * size

# Floating: neither in the grave, nor limp, nor stuck to a wall.
func floats() -> bool:
	return not empty and rising <= 0 and not parts and getting_up <= 0 and dying <= 0

func _physics_process(delta: float) -> void:
	if clutch and floats():
		clutch.step(delta)
		return
	if volts and floats() and volts.step(delta):
		return
	if not floats() or pinned > 0 or frozen > 0:
		if not leaking and (rising > 0 or parts or empty):
			air = move_toward(air, 0.0, delta * 2)
			fuse = 0
		if frozen > 0 and floats(): # ice doesn't float
			velocity = Vector3(0, velocity.y - 18 * delta, 0)
			var falling := velocity.y
			move_and_slide()
			if is_on_floor() and falling < -5:
				hurt(1)
				return
		super(delta)
		if is_queued_for_deletion():
			return
		if parts.is_empty():
			swell()
		return
	collision_mask = Arena.AIR # over the gaps
	slow -= delta
	reeling = 0
	stride += delta * (1.5 + fuse * 5)
	flinch = move_toward(flinch, 0, 0.07)
	jolt = jolt.lerp(Vector3.ZERO, 0.06)
	if air == 0:
		arena.play("inflate", belly())
	air = move_toward(air, 1, delta / FILL)
	vent(delta)
	var to: Vector3 = (arena.player.position - position) * Vector3(1, 0, 1)
	look_around(to)
	if unseen > LOST and not arena.over: # as in enemy.gd
		air = 0
		goes_under(arena.ways.way_back())
		return
	if fuse > 0 or to.length() < FUSE.near and air >= 1 and not arena.over and position.y > arena.player.position.y + 1:
		squeeze(delta)
		if burst_open:
			return
	var pace := speed * (1 + frenzy * 0.55) * (0.4 if slow > 0 or fuse > 0 else 1.0) * float(air > 0.6 and not arena.over)
	var want := (to if out_by == Vector3.INF else (out_by - position) * Vector3(1, 0, 1)).limit_length(1) * pace
	velocity.x = move_toward(velocity.x, want.x + drift.x, 14 * delta)
	velocity.z = move_toward(velocity.z, want.z + drift.z, 14 * delta)
	var under: float = maxf(ground, arena.player.position.y) if arena.rig else ground # you may be up on a walkway
	var goal := under + high * smoothstep(0.45, 1, air) + sin(stride * 0.9) * 0.14
	velocity.y = move_toward(velocity.y, clampf((goal - position.y) * 1.6, -1.6, 2.2) + drift.y, 9 * delta)
	drift *= exp(-1.5 * delta)
	rolling *= exp(-1.2 * delta)
	if to.length() > 0.5:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.6 * delta)
	rotation.y += rolling * delta
	move_and_slide()
	swell()
	hang()
	drip(delta)
	if tossed and (get_slide_collision_count() or drift.length() < 5 or arena.near(position + Vector3.DOWN * 0.6, 1.9).size() > 1):
		hurt(health * 100 + 1)

# On the player's arm, by a leg (throat.gd). The bloated strains upwards and turns, and fills up until the belly bursts.
func balloon(delta: float, _floor_y: float) -> void:
	stride += delta * (1.5 + fuse * 5)
	flinch = move_toward(flinch, 0, 0.07)
	jolt = jolt.lerp(Vector3.ZERO, 0.06)
	air = 1.0
	drift = Vector3.ZERO
	vent(delta)
	swell()
	hang()
	drip(delta)
	squeeze(delta * clutch.FUSE)

func shows() -> Array:
	return [roundi(air * 255), clampi(roundi(fuse / FUSE.time * 255), 0, 255)]

func show_as(a: int, b: int, delta: float) -> void:
	air = a / 255.0
	fuse = b / 255.0 * FUSE.time
	stride += delta * (1.5 + fuse * 5)
	swell()
	if floats():
		vent(delta)
		drip(delta)

# Higher when there's a wall below or just ahead.
func look_around(to: Vector3) -> void:
	think -= get_physics_process_delta_time()
	if think > 0:
		return
	think = 0.25
	sees = arena.ray(belly(), arena.player.camera.global_position, Arena.WORLD).is_empty()
	unseen = 0.0 if sees or position.distance_to(was) > 0.1 else unseen + 0.25 # the bloated can't be stuck while moving
	was = position
	high = LOW
	var way := to.normalized()
	for off: Vector3 in [Vector3.ZERO, way * 1.2, way * 2.6, way.cross(Vector3.UP) * 0.9, way.cross(Vector3.UP) * -0.9]:
		var at := position + off
		if arena.map.get(Vector2i(floori(at.x / Arena.CELL), floori(at.z / Arena.CELL)), ".") == "#":
			high = HIGH
	if not arena.rig:
		return
	var below: bool = position.y < ground + arena.rig.HIGH - 1
	if not below or unseen > 2 or out_by != Vector3.INF and Vector2(out_by.x - position.x, out_by.z - position.z).length() < 0.3:
		out_by = Vector3.INF
	if below and arena.rig.covers(belly()): # the bloated is too big to get about below the walkways
		var up: Array[Vector3] = arena.rig.way_up(belly(), true)
		if up:
			out_by = up[0]
	hull.shape.height = (2.5 if out_by == Vector3.INF else 2.2) * size # the bloated ducks, or the body would be stuck between the floor and the steel
	if out_by != Vector3.INF: # all of the body, not only the middle
		high = 0.05
		return
	for off: Vector3 in [Vector3.ZERO, way * 1.4, way * 2.8, way.cross(Vector3.UP) * 1.1, way.cross(Vector3.UP) * -1.1]:
		if arena.rig.covers(Vector3(position.x + off.x, ground + 1, position.z + off.z)): # over the walkway's railing, and the bloated hangs there above the player
			high = maxf(high, ground + arena.rig.HIGH + arena.rig.RAIL + 0.15 - maxf(ground, arena.player.position.y))

func belly() -> Vector3:
	return position + Vector3.UP * MIDDLE * size

# Right over the player: the bloated draws in all the gas, brighter and faster, and then there's no holding the gas.
func squeeze(delta: float) -> void:
	var before := fuse
	fuse += delta
	# The blisters flash at each peak of sin(fuse * fuse * 6) squared.
	if before == 0 or roundi(before * before * 6 / PI) != roundi(fuse * fuse * 6 / PI):
		arena.hush(pressure)
		pressure = arena.play("pressure", belly(), 0.7 + fuse * 0.39, fuse * 2 - 2)
	if fuse >= FUSE.time:
		hurt(health * 100 + 1)

# --- Holes ---

func wound(i: int, at: Vector3, power: int) -> void:
	super(i, at, power)
	if i > 0 or health <= 0 or air < 0.3 or not floats():
		return
	var out: Vector3 = (pieces[0].mesh.global_basis * at).normalized()
	holes.append([at, 1.2])
	if holes.size() > 5:
		holes.pop_front()
	drift -= out * clampf(power * 0.03, 0.5, 3.5)
	rolling += clampf(at.x * power * 0.04, -4, 4)
	arena.play("leak", belly(), randf_range(0.92, 1.14))

func vent(delta: float) -> void:
	for h in holes.duplicate():
		h[1] -= delta
		if h[1] <= 0:
			holes.erase(h)
			continue
		var from: Transform3D = pieces[0].mesh.global_transform
		var out: Vector3 = (from.basis * h[0]).normalized()
		drift -= out * 2.4 * h[1] * delta
		if randf() < 0.6:
			puff(from * h[0], out, 7, 0.6 + h[1] * 0.6)

func puff(at: Vector3, way: Vector3, amount: int, power: float) -> void:
	var b = arena.burst(at, GAS.darkened(randf() * 0.4), amount, 0.16)
	b.direction = way
	b.spread = 13
	b.slowest = 2.5 * power
	b.fastest = 7 * power
	b.damping = 7
	b.gravity = 1.2
	b.life = 0.7
	b.shine = 0.4
	b.smallest = 0.3
	b.shrinks = true

# --- How the bloated dies ---

func hurt(amount: int, head := false) -> void:
	if burst_open:
		return
	in_head = head
	super(amount, head)

func die() -> void:
	leaking = in_head and floats() and air > 0.5 and not shattered
	if empty or shattered or rising > 0 or leaking:
		arena.hush(pressure)
		super()
		empty = true
		if dying > 0 and leaking:
			dying = LEAK
			drift = (away() + Vector3.UP * 0.6).normalized()
			arena.play("deflate", belly())
		else:
			leaking = false
		return
	go_off()

func lingers() -> bool:
	return leaking or super()

func blow_up() -> void:
	if not leaking:
		super()

# Whizzes about, letting out the last breath.
func last_moments(delta: float) -> void:
	if not leaking:
		super(delta)
		return
	dying -= delta
	air = clampf(dying / LEAK, 0, 1)
	drift = (drift + random_direction() * 9 * delta).normalized()
	drift.y = maxf(drift.y, -0.2) if air > 0.4 else drift.y
	velocity = velocity.lerp(drift * (4 + 9 * air), 0.16)
	move_and_slide()
	if get_slide_collision_count():
		drift = drift.bounce(get_slide_collision(0).get_normal())
		velocity = velocity.bounce(get_slide_collision(0).get_normal())
		arena.play("belly_slap", belly(), 1.18 - 0.37 * air)
	rotation.y += spun * 11 * delta
	lean = lean.lerp(Vector3(sin(dying * 9), 0, cos(dying * 7)) * 0.9, 0.2)
	swell()
	hang()
	puff(belly(), -drift, 6, 1.1)
	if randf() < 0.3:
		arena.spray(belly(), -drift, 0.4)
	if dying <= 0:
		limp()
		shove(velocity)

func limp(joined := true) -> void:
	leaking = false
	super(joined)
	body.transform = Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO) # the body was leaning
	lean = Vector3.ZERO

# A KABOOM: the gas in the belly catches fire all at once. No acid: acid would be the player's own fault for picking up a power-up.
func swept(way: Vector3) -> void:
	if health <= 0 or not floats():
		super(way)
		return
	kick = way * 12 + Vector3.UP * 4
	arena.explode(belly(), 2.6)
	arena.only_here(go_off.bind(true))

# The skin gives way: rags of skin everywhere, everything that hung from the skin, and a shower of acid.
func go_off(burnt := false) -> void:
	arena.hush(pressure)
	if clutch:
		clutch.let_go(false)
	burst_open = true
	burst = true
	health = 0
	remove_from_group("enemies")
	collision_layer = 0
	var at: Vector3 = pieces[0].mesh.global_position
	for i: int in [3, 5, 2, 4, 1, HIPS]:
		if not pieces[i].has("gone"):
			var out: Vector3 = (pieces[i].mesh.global_position - at).normalized()
			sever(i, kick * 0.8 + out * randf_range(4, 8) + random_direction() * 2 + Vector3.UP * randf_range(2, 5))
	Wounds.shatter_piece(self, pieces[0], 9)
	for piece in pieces:
		vanish(piece)
	for dir: Vector3 in [Vector3.UP, Vector3.DOWN, away(), -away()]:
		arena.spray(at, dir, 2.5)
	if burnt:
		queue_free()
		arena.enemy_died(self)
		return
	var cloud = arena.burst(at, GAS.darkened(0.45), 40, 0.6)
	cloud.slowest = 2
	cloud.fastest = 7
	cloud.damping = 6
	cloud.gravity = 0.8
	cloud.life = 1.5
	cloud.shine = 0.1
	cloud.smallest = 0.4
	cloud.shrinks = true
	var acid = arena.burst(at, Orb.ACID, 70, 0.1)
	acid.shine = 1.0
	acid.slowest = 2
	acid.fastest = 9
	acid.life = 1.0
	arena.play("bladder", at)
	arena.player.edge.blast(at, 3.4, true)
	arena.player.shake = maxf(arena.player.shake, 1.3 * clampf(1.3 - at.distance_to(arena.player.position) / 12, 0, 1))
	var rain := Downpour.new()
	rain.arena = arena
	rain.position = at
	rain.ours = not arena.quiet
	arena.game.add_child(rain)
	queue_free()
	arena.enemy_died(self)

# --- What the bloated shrugs off ---

func lose(i: int) -> void:
	super(i)
	if i > 1 and not empty: # the bloated doesn't need legs
		toppling = 0
		crawling = false
		if parts.is_empty():
			round_hull()

func clings_on(amount: int, chance := CLING, waist := false, way := Vector3.ZERO) -> bool:
	return empty and super(amount, chance, waist, way)

func launch(dir: Vector3, power: float) -> void:
	if not floats() or power >= 25:
		super(dir, power)
		return
	dir.y = 0
	drift += dir.normalized() * power * 0.75

func stagger(way: Vector3, power: float) -> void:
	if not floats():
		super(way, power)
		return
	way.y = 0
	drift += way.normalized() * power * 0.7
	jolt += Vector3(0.2, randf_range(-0.4, 0.4), 0)

func blow_apart(chance: float) -> void:
	if not burst_open:
		super(chance)

func slice(plane: Plane, way: Vector3) -> void:
	if not burst_open:
		super(plane, way)

func rise_again() -> void:
	super()
	set_hull()

# --- How the bloated looks and moves ---

# The belly, the arms and the neck, as full as the bloated is now.
func swell() -> void:
	var full := lerpf(0.52, 1, smoothstep(0, 1, air)) * (1 + sin(stride * 1.3) * 0.022 + sin(fuse * fuse * 9) * 0.05 * minf(fuse, 1) + 0.2 * fuse / FUSE.time)
	var chest: Vector3 = Bodies.shape(kind, "chest")[0]
	pieces[0].mesh.scale = Vector3(full, lerpf(0.8, 1, air) * (1 + (full - 1) * 0.5 if full > 1 else 1.0), full)
	for k in 2:
		var arm := pieces[3 + k * 2]
		if not arm.has("part"):
			arm.node.position.x = (k * 2 - 1) * (chest.x / 2 * full * 0.88 + 0.05)
			arm.node.position.y = arm.at.y - 0.2 * air
	if not pieces[1].has("part"):
		pieces[1].node.position = Vector3(0, chest.y * lerpf(0.8, 0.93, air), lerpf(-0.03, -0.24, air)) # the head sinks into the chest
	blisters.scale = Vector3.ONE * (1 + 0.14 * fuse / FUSE.time)
	if cold <= 0 and frozen <= 0:
		var glow := 0.03 + 0.02 * sin(stride * 1.3) + 0.2 * flinch + 0.42 * pow(sin(fuse * fuse * 6), 2) # faster and faster
		skin.emission_energy_multiplier = glow * smoothstep(0, 1, air)

# Dangling, everything trailing behind the drifting body. The head lolls and looks for the player.
func hang() -> void:
	var here := basis.inverse() * velocity
	var to := Vector3(clampf(here.z * 0.07, -0.5, 0.5), 0, clampf(-here.x * 0.07, -0.5, 0.5))
	lean = lean.lerp(to + Vector3(sin(stride * 0.5) * 0.06, 0, sin(stride * 0.37) * 0.08), 0.05)
	var turned := Basis.from_euler(lean)
	var pivot := Vector3.UP * MIDDLE * size
	body.transform = Transform3D(turned.scaled(Vector3.ONE * size), pivot - turned * pivot)
	var loose := smoothstep(0.4, 1, air)
	var tight := clampf(fuse * 2, 0, 1) # the limbs stick out as the bloated is about to burst
	turn(HIPS, 0.1 * loose - lean.x * 0.4, 0, -lean.z * 0.4, 0.08)
	turn(0, -0.08 + sin(stride * 0.6) * 0.05 + jolt.x, jolt.y, jolt.z, 0.1)
	var you: Vector3 = (pieces[1].node.get_parent() as Node3D).global_basis.inverse() * (arena.player.camera.global_position - pieces[1].node.global_position)
	turn(1, clampf(atan2(you.y, Vector2(you.x, you.z).length()), -0.9, 0.5) + sin(stride * 23) * 0.12 * tight, clampf(atan2(-you.x, -you.z), -0.9, 0.9), tilt * 0.6 + sin(stride * 0.8) * 0.12, 0.08)
	for k in 2:
		var side := 1.0 if k else -1.0
		var t := stride + k * 2.1
		var shiver := sin(stride * 31 + k * 2) * 0.1 * tight
		turn(3 + k * 2, 0.25 * loose + sin(t * 0.8) * 0.16 - here.z * 0.05, 0, side * (lerpf(0.4, 0.85, loose) + sin(t * 0.6) * 0.12 + tight * 0.6 + shiver), 0.08)
		turn(8 + k * 2, 0.55 + sin(t * 0.9 + 1) * 0.25 - tight * 0.5, 0, 0, 0.08)
		turn(2 + k * 2, (0.12 + sin(t * 0.7) * 0.2 - here.z * 0.16) * loose + tight * 0.4, 0, side * (0.1 + sin(t * 0.5) * 0.06 + tight * 0.4) + shiver, 0.07)
		turn(7 + k * 2, -(0.35 + sin(t * 0.7 + 0.8) * 0.25) * loose + tight * 0.3, 0, 0, 0.07)

# The bloated runs over: drops on the floor below tell the player where the bloated hangs without looking up.
func drip(delta: float) -> void:
	gurgle -= delta
	if gurgle <= 0:
		gurgle = randf_range(3, 6)
		arena.play("bubble", belly(), 0.85)
	wait_drip -= delta * (1 + fuse * 3)
	if wait_drip > 0 or air < 0.7:
		return
	wait_drip = randf_range(0.12, 0.35)
	var from: Vector3 = belly() + Vector3(randfn(0, 0.22), -0.7, randfn(0, 0.22))
	var b = arena.burst(from, Orb.ACID, 2, 0.05)
	b.direction = Vector3.DOWN
	b.spread = 10
	b.slowest = 0.2
	b.fastest = 1.2
	b.life = 0.9
	if randf() < 0.35:
		var under: Dictionary = arena.ray(from, from + Vector3.DOWN * 8, Arena.WORLD)
		if under:
			arena.splat(under.position, under.normal, randf_range(0.12, 0.3), Color("6f9c20"))

# Blisters full of light, and what the player sees glowing inside once the belly has a hole.
static func make_boils() -> Mesh:
	var root := Node3D.new()
	var lit := Arena.glow(Orb.ACID, 0.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 13:
		var a := k * 2.4
		var y := lerpf(-0.85, 0.55, k / 12.0)
		var out := Vector3(cos(a) * sqrt(1 - y * y), y, sin(a) * sqrt(1 - y * y))
		var boil := Arena.mesh_box(Vector3.ONE * rng.randf_range(0.08, 0.2), lit, out * Vector3(0.81, 0.7, 0.75) * 0.95)
		boil.rotation = Vector3(rng.randf(), rng.randf(), rng.randf())
		root.add_child(boil)
	root.add_child(Arena.mesh_box(Vector3(0.9, 0.75, 0.85), Arena.glow(Color("7fbf20"), 0.7)))
	var mesh := Arena.merge(root).mesh
	root.free()
	return mesh
