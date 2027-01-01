extends Node3D
# The Apache. The player throws a flare, and for a moment there's only the Apache's sound. Then the Apache comes up from below the edge of the roof, right
# in front of the player, and goes round the tower with the nose to the roof: a minigun under the chin that draws lines through the crowd, and
# rockets for wherever most enemies are. After that the Apache turns away and is gone between the towers.
# The Apache is heavy: the Apache has to lean before going anywhere, and the other way to stop, and swings out wide after firing rockets. Several
# Apaches spread out around the tower, each at a different height, and never come near another Apache (the user saw two fly through each other).
# The Apache goes round the rim of the roof, well out from the rim, but
# never so far from the player that the player couldn't see the Apache.

const Arena := preload("res://game/arena.gd")
const Beam := preload("res://game/beam.gd")
const Fire := preload("res://game/fire.gd")
const Dart := preload("res://game/dart.gd")
const Quad := preload("res://game/quad.gd")
const Trail := preload("res://game/trail.gd")
const Flare := preload("res://game/flare.gd")
const Nails := preload("res://game/nails.gd")
const LASTS := 24.0 # seconds the Apache fights
const WAITS := 25.0 # and hangs around when there's nobody to shoot. Neither runs while the stairs are open: nobody should have to hurry (the user)
const COMES := 1.3 # seconds after the flare
const RISES := 3.4
const DEEP := 34.0 # how far down the Apache starts
const HIGH := 13.0 # clear of the walls, and the player looks up at the Apache
const NEAR := 24.0 # no closer to the player than this. At 16 the Apache hung in the player's face, and the user hated that
const SEEN := 32.0 # and no further, unless the next floor is in the way
const OUT := 10.0 # from the edge of the roof. The rotor needs six
const FURTHEST := 46.0 # from the middle, or the Apache hits the neighbours
const SPEED := 7.5
const APART := 1.7 # radians around the tower that two Apaches want in between
const CLEAR := 20.0 # and metres, whatever else the Apaches want
const LEVEL := 4.0 # how much higher the next one flies
const SHOT := 34
const RATE := 0.055
const BURST := 1.35
const REST := [0.6, 1.3]
const ROCKET := 160
const DOOR := {shot = 24, rate = 0.085, burst = 1.1, rest = 0.5, at = Vector3(1.05, -0.3, 1.75)} # the DOOR GUNNER of the dead tree, and where the gunner sits
const EVERY := 4.2 # seconds between rockets
const RIMS := 48
const BIG := 1.3 # as big as the real one

static var made := {}

var arena: Node3D
var velocity := Vector3.ZERO
var mood := "called" # rise, hunt, leave, fall
var since := 0.0
var left := LASTS
var idle := 0.0
var look: Node3D
var gun: Node3D
var fire: MultiMeshInstance3D # what comes out of the gun
var cone: MeshInstance3D
var aimed := Vector3.ZERO # where the light is on the way to
var spot := OmniLight3D.new()
var flare: RigidBody3D
var foe: Node3D
var gunner: Node3D # a dead soldier behind a second gun (DOOR GUNNER)
var prey: Node3D # the enemy the gunner shoots at
var door_wait := 1.0
var door_shots := 0
var think := 0.0
var around := 0.0 # where on the way round the Apache is
var side: float = [-1.0, 1.0].pick_random()
var heading := 0.0
var rim := PackedFloat32Array()
var rim_of := -1
var firing := 0.0
var rest := 1.0
var wait := 0.0
var shots := 0
var salvo := 0
var next_rocket := 2.5
var next_one := 0.0
var goal: Node3D
var wash := 0.0
var spin_out := 0.0
var lean := Vector3.ZERO # which way the rotor pulls the Apache, which takes a moment to change
var yaw := 0.0
var level := 0 # how many Apaches were there before
var veer := 0.0 # seconds left of swinging out after a salvo

func _init() -> void:
	physics_interpolation_mode = Arena.GLIDES

func _ready() -> void:
	add_to_group("drones")
	var stick := Node3D.new()
	stick.transform = transform
	arena.game.add_child(stick)
	stick.add_child(flare_model())
	flare = arena.toss(stick.get_child(0), velocity, "flare_can")
	Flare.lit(flare, arena, "red")
	if arena.coop:
		arena.coop.net.tell("falls", ["flare", 0, velocity])
	stick.queue_free()
	look = model()
	look.scale = Vector3.ONE * BIG
	add_child(look)
	gun = look.get_node("gun")
	fire = Fire.at_end(gun, "minigun", Vector3(0, -0.1, -1.7), 2.2)
	cone = look.get_node("cone")
	if Nails.has("gunner"):
		gunner = dead_gunner()
		look.add_child(gunner)
	spot.light_color = Color("d8ecff")
	spot.light_energy = 3.5
	spot.omni_range = 7
	spot.top_level = true
	add_child(spot)
	hide()
	spot.hide()
	var ahead: Vector3 = -arena.player.basis.z
	around = atan2(ahead.x, ahead.z)
	var mine := get_tree().get_nodes_in_group("drones").filter(func(d: Node) -> bool: return d != self and "level" in d and d.mood != "fall")
	var angles: Array = mine.map(func(d: Node) -> float: return d.around) + others().map(func(at: Vector3) -> float: return atan2(at.x - middle().x, at.z - middle().z))
	for tries in 6: # not where another one is, or is about to come up
		if angles.any(func(a: float) -> bool: return absf(angle_difference(around, a)) < 1.0):
			around += 1.05
	var heights := mine.map(func(d: Node) -> int: return d.level)
	if mine: # all the same way round
		side = mine[0].side
	while level in heights:
		level += 1
	velocity = Vector3.ZERO

func turn_to(what: String) -> void:
	mood = what
	since = 0

func _physics_process(delta: float) -> void:
	since += delta
	if mood == "called":
		if since >= 0.45 and since - delta < 0.45:
			arena.play("air_draw", arena.player.position.lerp(place(), 0.23))
		if since > COMES:
			position = place(6.0) + Vector3.DOWN * DEEP
			heading = atan2(position.x - middle().x, position.z - middle().z)
			basis = Basis(Vector3.UP, heading)
			show()
			cone.show()
			reset_physics_interpolation()
			turn_to("rise")
		else:
			chopping(0.25 * since)
		return
	look.get_node("rotor").rotation.y += delta * 27
	look.get_node("tail").rotation.x += delta * 44
	call(mood, delta)
	position = arena.lean.drift(position) + velocity * delta # the Apache stays level with the city, whatever the player's floor does
	chopping(1.0)

# Where all the other Apaches are, also friends' Apaches.
func others() -> Array[Vector3]:
	var all: Array[Vector3] = []
	for d in get_tree().get_nodes_in_group("drones"):
		if d != self and "level" in d and d.mood not in ["called", "fall"]:
			all.append(d.position)
	if arena.coop:
		for m in arena.coop.mates.values():
			for d: Array in m.drones.values():
				if d[1] == "apache":
					all.append(d[0].global_position)
	return all

func middle() -> Vector3:
	return arena.city.middle * Vector3(1, 0, 1)

func ground() -> float:
	return arena.floor_y(maxi(arena.wave, 1))

# What the rotor does to everything that hangs on the roof (flutter.gd): from where, and how strongly. While the Apache is on the way up the rotor draws all
# the air of the roof towards the place where the Apache will come up, and once the Apache is there the wind presses everything away.
func wind() -> Array:
	if mood == "called":
		return [place(), -smoothstep(0.45, 0.6, since)]
	return [position, lifts(position.y - ground())]

# high: metres over the roof. -1 below the roof, 1 above.
static func lifts(high: float) -> float:
	return lerpf(-1.0, 1.0, smoothstep(-3.0, 4.0, high))

# How far the roof goes in each direction. Worked out once for each floor.
func measure() -> void:
	rim_of = arena.wave
	rim.resize(RIMS)
	var mid := middle()
	var ends: Array[Vector3] = []
	for at: Vector2i in arena.map:
		if arena.map[at] != " " and (arena.map.get(at + Vector2i.LEFT, " ") == " " or arena.map.get(at + Vector2i.RIGHT, " ") == " " or arena.map.get(at + Vector2i.UP, " ") == " " or arena.map.get(at + Vector2i.DOWN, " ") == " "):
			ends.append(arena.cell_center(at.x, at.y) - mid)
	for i in RIMS:
		var dir := Vector3(sin(i * TAU / RIMS), 0, cos(i * TAU / RIMS))
		var most := 7.0
		for end in ends:
			most = maxf(most, end.dot(dir))
		rim[i] = most + 1.0

# The Apache's place beside the roof, this much further out.
func place(more := 0.0) -> Vector3:
	if rim_of != arena.wave:
		measure()
	var at := fposmod(around / TAU, 1.0) * RIMS
	var far := lerpf(rim[int(at) % RIMS], rim[(int(at) + 1) % RIMS], fmod(at, 1))
	var out := Vector3(sin(around), 0, cos(around))
	var me: Vector3 = arena.player.position * Vector3(1, 0, 1)
	var you := me - middle()
	var clear := out.dot(you) + sqrt(maxf(NEAR * NEAR - you.length_squared() + out.dot(you) ** 2, 0)) # NEAR metres from you, out that way
	var to := middle() + out * minf(maxf(far + OUT, clear) + more, FURTHEST)
	if not arena.is_cleared():
		to = me + (to - me).limit_length(SEEN + more)
	return to + Vector3.UP * (ground() + HIGH + level * LEVEL + sin(since * 0.31) * 1.4)

# Leans the way the Apache is pushed, and turns the nose there. nose: down by this much.
func fly(want: Vector3, facing: Vector3, strong: float, delta: float, nose := 0.12) -> void:
	var push := ((want - position) * 0.8 - velocity * 1.35).limit_length(strong)
	push += Vector3(sin(since * 1.1), sin(since * 1.7) * 0.7, sin(since * 0.9 + 2)) * 0.7 # the wind between the towers
	if strong > 0:
		for at in others(): # before anything else
			var gap := position - at
			if gap.length() < CLEAR:
				push = push * smoothstep(6, CLEAR, gap.length()) + (gap * Vector3(1, 0.4, 1)).normalized() * (CLEAR - gap.length()) * 0.9
	lean = lean.lerp(push.limit_length(7.5), 1 - exp(-delta * 2.8))
	velocity += lean * delta
	var to := facing - position
	yaw += (angle_difference(heading, atan2(-to.x, -to.z)) * 4.5 - yaw * 3.0) * delta # the tail swings past, and back
	heading += yaw * delta
	var up: Vector3 = (arena.lean.down * -9.8 + lean * Vector3(1, 0.3, 1) - velocity * Vector3(1, 0, 1) * 0.12).normalized()
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, heading)
	var x := ahead.cross(up).normalized()
	basis = basis.slerp(Basis(x, up, x.cross(up)) * Basis(Vector3.RIGHT, -nose), 1 - exp(-delta * 4)).orthonormalized()

# Up past the edge, looking at you.
func rise(delta: float) -> void:
	var u := clampf(since / RISES, 0, 1)
	var want := place(4.0 * (1 - u))
	want.y -= DEEP * pow(1 - u, 2.2)
	velocity = velocity.lerp((want - position) * 5, 1 - exp(-delta * 6))
	fly(position, arena.player.position, 0.0, delta, -0.12 + u * 0.24)
	light_up(arena.player.position)
	if u >= 1:
		turn_to("hunt")

func hunt(delta: float) -> void:
	var fighting: bool = arena.alive > 0 and not arena.is_cleared()
	if fighting:
		left -= delta
		idle = 0
	else:
		salvo = 0
		idle += delta * float(not arena.is_cleared())
	if left <= 0 or idle > WAITS or arena.over:
		turn_to("leave")
		return
	think -= delta
	if think <= 0:
		think = 0.12
		var next := pick()
		if not is_instance_valid(foe) or foe.health <= 0 or firing <= 0:
			foe = next
		elif next and next.kind == "leech" and foe.kind != "leech": # the Apache has two seconds until the parasite is on the player's face: the Apache breaks off, and is on the parasite at once
			foe = next
			firing = BURST
	var good: bool = is_instance_valid(foe) and foe.health > 0
	var you: Vector3 = (arena.player.position - middle()) * Vector3(1, 0, 1)
	if you.length() > 4 and (place() - arena.player.position).length() > SEEN - 1: # back to the player's side of the roof, or the shots would have to cross the roof
		side = signf(angle_difference(around, atan2(you.x, you.z)))
	var before := around
	around += side * delta * SPEED / 38 * (0.25 if salvo > 0 else 2.6 if veer > 0 else 1.0 + 0.4 * sin(since * 0.4))
	for at in others(): # the further from each other the better, or both would shoot from the same side
		var ahead := angle_difference(atan2(at.x - middle().x, at.z - middle().z), around)
		if absf(ahead) < APART:
			around += (signf(ahead) if ahead else 1.0) * (APART - absf(ahead)) * delta * 0.22
	around = before + clampf(around - before, -delta * SPEED / 16, delta * SPEED / 16) # no faster than the Apache can follow
	veer -= delta
	fly(place(6.0 * smoothstep(0, 1.2, veer)) + Vector3.UP * 3 * smoothstep(0, 1.2, veer), foe.position if good else middle(), 7.0, delta)
	light_up(foe.position if good else middle() + Vector3(sin(since * 0.7) * 9, ground(), cos(since * 0.5) * 9))
	shoot(delta, good)
	rockets(delta)
	if gunner:
		guns_from_the_door(delta)
	blow(delta)

# The parasite, or the enemy nearest to the player, if the enemy can be seen from out there.
func pick(besides: Node3D = null) -> Node3D:
	var best: Node3D
	var least := INF
	for e: Node3D in get_tree().get_nodes_in_group("enemies"):
		if e == besides or e.health <= 0 or e.rising > 0 or arena.player.holds.keeps(e):
			continue
		var far: float = e.position.distance_to(arena.player.position) + (randf() * 4 if e != foe else 0.0)
		if e.kind == "leech": # before any other enemy: the parasite is the fastest, and hard to hit for the player
			far -= 30
		if far < least and arena.ray(gun.global_position, Quad.chest(e), Arena.WORLD).is_empty():
			least = far
			best = e
	return best

# A burst starts on the floor before the enemy, and is drawn through the enemy and on.
func shoot(delta: float, good: bool) -> void:
	wait -= delta
	if firing <= 0:
		rest -= delta * (4.0 if good and foe.kind == "leech" else 1.0)
		if rest <= 0 and good:
			firing = BURST
			rest = randf_range(REST[0], REST[1])
	var at: Vector3 = Quad.chest(foe) + foe.velocity * 0.1 if good else middle() + Vector3.UP * (ground() + 0.9) # the gun turns a little late
	if not good: # the enemy died in the middle of a burst
		firing = 0
	if firing > 0:
		firing -= delta
		var along := ((at - gun.global_position) * Vector3(1, 0, 1)).normalized()
		var u := 1 - firing / BURST
		var small: bool = foe.kind in ["leech", "crow"] # the gun has to stay on a parasite or crow, or not one shot in twenty hits
		at += (along * lerpf(-5.5, 3.5, u) + Vector3.DOWN * clampf(at.y - foe.position.y, 0, 0.9) * absf(u - 0.6) * 1.4) * (0.3 if small else 1.0)
	var to := (at - gun.global_position).normalized()
	gun.global_basis = gun.global_basis.orthonormalized().slerp(Basis.looking_at(to, Vector3.UP), 1 - exp(-delta * 10)).scaled_local(Vector3.ONE * BIG)
	if firing <= 0 or wait > 0 or (-gun.global_basis.z.normalized()).angle_to(to) > 0.2:
		return
	wait = RATE
	shots += 1
	var p = arena.player
	var from: Vector3 = gun.global_transform * Vector3(0, -0.1, -1.7)
	var dir := (to + Vector3(randfn(0, 0.012), randfn(0, 0.012), randfn(0, 0.012))).normalized()
	var hurts := int(SHOT * sqrt(arena.Enemy.toughness(arena.wave)))
	var shot: Dictionary = p.shots.trace(dir, 1, from, 110.0, arena.rush.deaf())
	p.shots.maul(shot.dead, {damage = hurts}, dir)
	for hit: Dictionary in shot.hits:
		p.shots.deal(hit, {damage = hurts}, dir, hurts)
	arena.tracer(from, shot.end, Color("ffb050"), 0.07, 0.05)
	if shot.wall:
		arena.hits_wall(shot, 60, dir, false, 2.0)
		var dirt = arena.burst(shot.end, Color("6a665e"), 9, 0.1)
		dirt.direction = shot.normal
		dirt.spread = 35
		dirt.slowest = 2
		dirt.fastest = 7
		if shots % 3 == 0:
			arena.play("barrage", shot.end)
			arena.burst(shot.end, Color("ffc060"), 6, 0.04)
	fire.go()
	Fire.smokes(arena, "minigun", 0, Color.WHITE, from, dir)
	arena.brass.out("cannon", gun.global_position, gun.global_basis.x.normalized(), velocity * 0.3)
	if shots % 2:
		arena.play_for_all("cannon", position)
	velocity -= dir * 0.05

# The gunner leans out of the door that faces the roof, and shoots at another enemy than the big gun does.
func guns_from_the_door(delta: float) -> void:
	door_wait -= delta
	if not is_instance_valid(prey) or prey.health <= 0 or door_wait <= 0 and door_shots == 0:
		prey = pick(foe)
	if not is_instance_valid(prey):
		gunner.rotation = gunner.rotation.lerp(Vector3.ZERO, 0.1)
		return
	var at: Vector3 = Quad.chest(prey) + prey.velocity * 0.1
	var out := signf((look.global_basis.inverse() * (at - look.global_position)).x)
	gunner.position = gunner.position.lerp(DOOR.at * Vector3(out if out else 1.0, 1, 1), 1 - exp(-delta * 5)) # from one door to the other
	var barrel: Node3D = gunner.get_node("barrel")
	var to := (at - barrel.global_position).normalized()
	gunner.global_basis = gunner.global_basis.orthonormalized().slerp(Basis.looking_at(to, Vector3.UP), 1 - exp(-delta * 9)).scaled_local(Vector3.ONE * BIG * 1.3)
	if door_wait > 0 or (-gunner.global_basis.z.normalized()).angle_to(to) > 0.15:
		return
	door_shots += 1
	door_wait = DOOR.rate
	if door_shots * DOOR.rate > DOOR.burst:
		door_shots = 0
		door_wait = DOOR.rest * randf_range(0.7, 1.6)
	var dir := (to + Vector3(randfn(0, 0.014), randfn(0, 0.014), randfn(0, 0.014))).normalized()
	var hurts := int(DOOR.shot * sqrt(arena.Enemy.toughness(arena.wave)))
	var from := barrel.global_position - gunner.global_basis.z.normalized() * 1.1
	var shot: Dictionary = arena.player.shots.trace(dir, 0, from, 110.0, arena.rush.deaf())
	for hit: Dictionary in shot.hits:
		arena.player.shots.deal(hit, {damage = hurts}, dir, hurts)
	arena.tracer(from, shot.end, Color("8dff70"), 0.06, 0.06) # green, so the player can tell the two guns apart
	if shot.wall:
		arena.hits_wall(shot, 30, dir, false, 1.4)
	Fire.smokes(arena, "minigun", 0, Color.WHITE, from, dir)
	if door_shots % 2:
		arena.play_for_all("burst_fire", position, 0.8)

# Bones in a flying helmet, with both hands on a gun as long as the bones are tall.
static func dead_gunner() -> Node3D:
	var root := Node3D.new()
	var bone := Arena.matte(Color("d8cdb0"))
	var olive := Arena.matte(Color("4f5a3c"))
	var dark := Arena.matte(Color("23262a"))
	for p: Array in [[Vector3(0.34, 0.34, 0.34), olive, Vector3(0, 0.78, 0.5)], [Vector3(0.24, 0.16, 0.08), bone, Vector3(0, 0.66, 0.31)], [Vector3(0.28, 0.09, 0.04), Arena.glow(Color("ffb040"), 2.5), Vector3(0, 0.76, 0.32)], [Vector3(0.42, 0.5, 0.24), olive, Vector3(0, 0.3, 0.55)],
			[Vector3(0.08, 0.08, 0.55), bone, Vector3(0.2, 0.28, 0.25)], [Vector3(0.08, 0.08, 0.55), bone, Vector3(-0.2, 0.28, 0.25)], [Vector3(0.16, 0.5, 0.16), olive, Vector3(0.14, -0.1, 0.3)], [Vector3(0.16, 0.5, 0.16), olive, Vector3(-0.14, -0.1, 0.3)],
			[Vector3(0.18, 0.2, 0.5), dark, Vector3(0, 0.2, -0.1)], [Vector3(0.22, 0.2, 0.2), Arena.matte(Color("c9a227")), Vector3(0.18, 0.12, -0.05)], [Vector3(0.62, 0.07, 1.0), dark, Vector3(0, -0.38, 0.35)]]: # and a step to sit on
		root.add_child(Arena.mesh_box(p[0], p[1], p[2]))
	var barrel := Arena.mesh_box(Vector3(0.09, 0.09, 1.1), dark, Vector3(0, 0.22, -0.8))
	barrel.name = "barrel"
	root.add_child(barrel)
	for m: MeshInstance3D in root.get_children():
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.position = DOOR.at
	root.scale = Vector3.ONE * 1.3 # the player sees the gunner from 24 metres away
	return root

# Two or four at a time, one after the other from each side, to where most enemies are. Never at the player's feet.
func rockets(delta: float) -> void:
	next_rocket -= delta
	if next_rocket <= 0 and salvo <= 0:
		goal = Dart.thickest_of(arena)
		if goal and goal.position.distance_to(arena.player.position) > 5.5 and arena.ray(position, goal.position + Vector3.UP * 1.5, Arena.WORLD).is_empty():
			salvo = (2 if randf() < 0.6 else 4) * (2 if Nails.has("pods") else 1)
			next_rocket = EVERY * randf_range(0.8, 1.2)
		else:
			next_rocket = 0.8
	next_one -= delta
	if salvo > 0 and next_one <= 0:
		salvo -= 1
		next_one = 0.17 if not Nails.has("pods") else 0.11
		if salvo == 0:
			veer = 2.8
		var r := Rocket.new()
		r.arena = arena
		r.add_child(rocket())
		r.to = (goal.position if is_instance_valid(goal) else middle() + Vector3.UP * ground()) + Vector3(randfn(0, 0.9), 0.3, randfn(0, 0.9))
		arena.game.add_child(r)
		burns(r, arena)
		r.position = look.global_transform * Vector3(1.7 * (1 if salvo % 2 else -1), -0.55, -1.2)
		r.way = (-basis.z + Vector3.DOWN * 0.1).normalized()
		r.basis = Basis.looking_at(r.way)
		velocity += basis.z * 0.5
		arena.play_for_all("launch", r.position)
		arena.sounds.passing("exhaust", r, r.position)

# What the rotor does to the dust on the roof.
func blow(delta: float) -> void:
	wash -= delta
	if wash > 0:
		return
	wash = 0.09
	var in_way := (middle() - position) * Vector3(1, 0, 1)
	in_way = in_way.normalized()
	var at := position + in_way * (OUT + randf_range(-1, 7)) + in_way.cross(Vector3.UP) * randf_range(-7, 7)
	var hit: Dictionary = arena.ray(at, at + Vector3.DOWN * (HIGH + 4), Arena.WORLD)
	if hit:
		var dust = arena.burst(hit.position + Vector3.UP * 0.1, Color("6e675b"), 6, 0.1)
		dust.direction = in_way + Vector3.UP * 0.25
		dust.spread = 22
		dust.slowest = 4
		dust.fastest = 10
		dust.damping = 5
		dust.gravity = 0.5
		dust.life = 0.9
		dust.smallest = 0.3

# The Apache's searchlight on there. The light in the air stops at walls without any help (beam.gd).
func light_up(at: Vector3) -> void:
	var from := cone.global_position
	aimed = aimed.lerp(at, 0.12) if aimed.distance_to(at) < 30 else at
	var to := aimed + Vector3.UP * 0.2 - from
	if to.length() < 0.5:
		return
	cone.global_basis = Basis.looking_at(to.normalized(), Vector3.UP).scaled(look.scale)
	var wall: Dictionary = arena.ray(from, from + to * 0.97, Arena.WORLD)
	spot.position = aimed + Vector3.UP * 1.6 if not wall else wall.position - to.normalized() * 0.9
	if not spot.visible:
		spot.show()
		spot.reset_physics_interpolation()
	spot.omni_range = 7.0 if not wall else 3.5 # or the light would light up what's behind the wall

# Away along a street, faster and faster.
func leave(delta: float) -> void:
	spot.light_energy = move_toward(spot.light_energy, 0, delta * 5)
	cone.visible = false
	var mid := middle()
	var off := position - mid
	var x := 38.0 * (signf(off.x) if off.x else 1.0)
	var z := signf(off.z) if off.z else 1.0
	var want := Vector3(mid.x + x, ground() + HIGH + 9, mid.z + z * 46)
	if absf(off.z) > 34 and absf(off.x - x) < 14:
		want = Vector3(mid.x + x, ground() + HIGH + 26, mid.z + z * 420)
	var push := ((want - position).normalized() * 42 - velocity) * 0.8
	velocity += push.limit_length(13) * delta
	var up := (Vector3.UP * 9.8 + push.limit_length(13) * 0.8).normalized()
	heading = lerp_angle(heading, atan2(-velocity.x, -velocity.z), 1 - exp(-delta * 1.6))
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, heading)
	var side_way := ahead.cross(up).normalized()
	basis = basis.slerp(Basis(side_way, up, side_way.cross(up)), 1 - exp(-delta * 3)).orthonormalized()
	if off.length() > 320 or since > 20:
		queue_free()

# The wave of a KABOOM gets the Apache: round and round, down into the street.
func swept(way: Vector3) -> void:
	if mood in ["fall", "called"]:
		return
	velocity += way * 16 + Vector3.UP * 5
	cone.hide()
	spot.hide()
	arena.play_for_all("tailspin", position)
	turn_to("fall")

func fall(delta: float) -> void:
	velocity.y -= 7.0 * delta
	spin_out = minf(spin_out + delta * 5, 9)
	rotate_object_local(Vector3.UP, spin_out * delta)
	rotate_object_local(Vector3.BACK, 0.5 * delta)
	if Engine.get_physics_frames() % 2 == 0:
		var smoke = arena.burst(position, Color("2a2624"), 4, 0.9)
		smoke.life = 1.8
		smoke.gravity = 1.0
		var fire = arena.burst(position, Color("ff7a20"), 4, 0.6)
		fire.life = 0.5
		fire.shine = 2.5
	if position.y < ground() - 75:
		arena.explode(position, 9)
		queue_free()

func chopping(loud: float) -> void:
	var at: Vector3 = position if mood != "called" else arena.player.position - arena.player.basis.z * 30 + Vector3.DOWN * 20
	var speed := 1.0 - spin_out * 0.028
	arena.sounds.engine(self, "rotor", speed, linear_to_db(clampf(loud, 0.05, 1)), at)

# Fire behind a rocket, and smoke that is still there when the rocket has gone off. Also for a friend's rocket.
static func burns(r: Node3D, in_arena: Node3D) -> void:
	in_arena.game.add_child(Trail.behind(r, Vector3(0, 0, 0.6), "fire", {lasts = 0.16, wide = 0.7}))
	in_arena.game.add_child(Trail.behind(r, Vector3(0, 0, 0.9), "smoke", {wide = 1.1}))

static func rocket() -> Node3D:
	if made.is_empty():
		make()
	var root := Node3D.new()
	var m := MeshInstance3D.new()
	m.mesh = made.rocket
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)
	return root

class Rocket extends Node3D:
	var arena: Node3D
	var way := Vector3.FORWARD
	var to := Vector3.ZERO
	var fast := 14.0
	var since := 0.0
	func _init() -> void:
		physics_interpolation_mode = Arena.GLIDES

	func _ready() -> void:
		add_to_group("rockets") # friends hear about everything in here (`snap_drones` in mate.gd)
	func _physics_process(delta: float) -> void:
		since += delta
		fast = minf(fast + 95 * delta, 62)
		var there := to - position
		way = way.slerp(there.normalized(), minf(delta * 9, 1)).normalized()
		look_at_from_position(position, position + way, Vector3.UP)
		var smoke = arena.burst(position - way * 0.6, Color("b8b0a6").darkened(randf() * 0.3), 3, 0.2)
		smoke.life = 1.1
		smoke.fastest = 0.7
		smoke.gravity = 0.3
		smoke.shrinks = true
		var next := way * fast * delta
		var hit: Dictionary = arena.ray(position, position + next, Arena.SOLID)
		if hit or there.length() < next.length() + 0.6 or since > 4:
			var at: Vector3 = hit.position if hit else to
			arena.rush.deafened(arena.blast.bind(at + Vector3.UP * 0.4, 4.0, int(ROCKET * arena.Enemy.toughness(arena.wave)), true, "rocket"))
			queue_free()
			return
		arena.burst_through(position, position + next)
		arena.pierce(position, position + next)
		position += next

# --- What the Apache looks like ---

static func model() -> Node3D:
	if made.is_empty():
		make()
	var root := Node3D.new()
	for part: Array in [["hull", Vector3.ZERO], ["rotor", Vector3(0, 2.1, -0.1)], ["tail", Vector3(0.24, 1.75, 7.45)], ["gun", Vector3(0, -1.0, -2.75)]]:
		var m := MeshInstance3D.new()
		m.name = part[0]
		m.mesh = made[part[0]]
		m.position = part[1]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m)
	var light := Beam.new(60.0, 0.15, 2.8, Color("cfe2ff"), 0.8)
	light.name = "cone"
	light.position = Vector3(0, -1.0, -1.2)
	light.hide() # until the beam is up there
	root.add_child(light)
	return root

static func flare_model() -> MeshInstance3D:
	if made.is_empty():
		make()
	var m := MeshInstance3D.new()
	m.mesh = made.flare
	return m

static func make() -> void:
	var olive := [Arena.matte(Color("6c7358")), Arena.matte(Color("636a50")), Arena.matte(Color("757c60"))]
	var dark := Arena.matte(Color("2b2f2a"))
	var steel := Arena.matte(Color("8a9290"))
	var glass := Arena.matte(Color("16242b"))
	var shine := Arena.matte(Color("4a6a78"))
	var red := Arena.matte(Color("8e1a16"))
	var bone := Arena.matte(Color("ded5bd"))
	var rng := Arena.seeded(64)
	var hull := Node3D.new()
	var put := func(size: Vector3, at: Vector3, what: Variant = olive, turn := Vector3.ZERO) -> void:
		var m := Arena.mesh_box(size, what[rng.randi() % what.size()] if what is Array else what, at)
		m.rotation = turn
		hull.add_child(m)
	var both := func(size: Vector3, at: Vector3, what: Variant = olive, turn := Vector3.ZERO) -> void:
		for s: float in [-1, 1]:
			put.call(size, at * Vector3(s, 1, 1), what, turn * Vector3(1, s, s))
	# The body, in slabs of different sizes so the body looks riveted together.
	for i in 9:
		var z := -2.4 + i * 0.62
		var high := 1.35 + 0.3 * sin(clampf(i / 8.0, 0, 1) * PI)
		put.call(Vector3(1.22 + 0.12 * (i % 2), high, 0.6), Vector3(0, -0.05, z))
	put.call(Vector3(1.05, 0.5, 5.0), Vector3(0, -0.85, 0.1), olive)
	put.call(Vector3(1.0, 0.95, 0.8), Vector3(0, -0.2, -2.95))
	put.call(Vector3(0.8, 0.75, 0.7), Vector3(0, -0.25, -3.6))
	put.call(Vector3(0.62, 0.5, 0.45), Vector3(0, -0.22, -4.1), dark) # the Apache's sensors
	both.call(Vector3(0.2, 0.2, 0.08), Vector3(0.16, -0.2, -4.34), Arena.glow(Color("ff5a2a"), 2.5))
	# A mouth on the Apache's nose.
	both.call(Vector3(0.03, 0.34, 1.35), Vector3(0.52, -0.42, -3.05), red)
	for i in 6:
		both.call(Vector3(0.05, 0.15, 0.1), Vector3(0.53, -0.3 - 0.02 * (i % 2), -3.6 + i * 0.21), bone)
		both.call(Vector3(0.05, 0.13, 0.1), Vector3(0.53, -0.55, -3.5 + i * 0.21), bone)
	both.call(Vector3(0.05, 0.16, 0.2), Vector3(0.53, 0.02, -3.0), bone)
	both.call(Vector3(0.06, 0.09, 0.1), Vector3(0.53, 0.0, -3.04), dark)
	# Two seats behind each other under glass.
	put.call(Vector3(0.92, 0.55, 1.35), Vector3(0, 0.75, -2.25), glass)
	put.call(Vector3(0.96, 0.62, 1.2), Vector3(0, 1.1, -0.95), glass)
	put.call(Vector3(0.7, 0.35, 0.5), Vector3(0, 0.5, -3.05), glass, Vector3(0.45, 0, 0))
	for z: float in [-2.92, -2.2, -1.58, -0.95, -0.36]:
		put.call(Vector3(1.0, 0.6, 0.07), Vector3(0, 0.78 if z < -1.4 else 1.12, z), olive)
	both.call(Vector3(0.05, 0.12, 1.1), Vector3(0.48, 0.85, -2.25), shine)
	both.call(Vector3(0.05, 0.12, 0.95), Vector3(0.5, 1.22, -0.95), shine)
	put.call(Vector3(1.02, 0.07, 1.3), Vector3(0, 1.43, -0.95))
	put.call(Vector3(0.95, 0.06, 1.3), Vector3(0, 1.03, -2.25))
	# Engines, and what the rotor sits on.
	both.call(Vector3(0.78, 0.78, 2.2), Vector3(0.98, 0.72, 0.85))
	both.call(Vector3(0.6, 0.6, 0.12), Vector3(0.98, 0.72, -0.28), dark)
	both.call(Vector3(0.56, 0.56, 0.6), Vector3(1.05, 0.8, 2.15), dark)
	both.call(Vector3(0.36, 0.36, 0.05), Vector3(1.05, 0.8, 2.47), Arena.glow(Color("ff5a18"), 1.6))
	put.call(Vector3(0.9, 0.7, 2.3), Vector3(0, 1.0, 0.75))
	put.call(Vector3(0.4, 0.75, 0.4), Vector3(0, 1.65, -0.1), dark)
	# The tail, thinner and thinner.
	for i in 8:
		var u := i / 7.0
		put.call(Vector3(lerpf(0.95, 0.42, u), lerpf(1.0, 0.5, u), 0.66), Vector3(0, lerpf(0.15, 0.42, u), 2.95 + i * 0.62))
	put.call(Vector3(0.2, 1.75, 0.85), Vector3(0, 1.3, 7.45), olive, Vector3(-0.28, 0, 0))
	put.call(Vector3(2.5, 0.1, 0.62), Vector3(0, 0.35, 7.7))
	put.call(Vector3(0.12, 0.6, 0.14), Vector3(0, -0.05, 7.2), dark)
	put.call(Vector3(0.14, 0.32, 0.32), Vector3(0, -0.45, 7.25), dark)
	# Wings with rockets and missiles below.
	both.call(Vector3(2.0, 0.16, 1.0), Vector3(1.6, -0.12, -0.1))
	both.call(Vector3(0.52, 0.52, 1.5), Vector3(1.65, -0.55, -0.2), olive)
	for x in 3:
		for y in 3:
			both.call(Vector3(0.1, 0.1, 0.03), Vector3(1.5 + x * 0.15, -0.7 + y * 0.15, -0.96), dark)
	for x in 2:
		for y in 2:
			both.call(Vector3(0.17, 0.17, 1.25), Vector3(2.32 + x * 0.24, -0.62 + y * 0.24, -0.15), dark)
			both.call(Vector3(0.13, 0.13, 0.16), Vector3(2.32 + x * 0.24, -0.62 + y * 0.24, -0.84), bone)
	# Legs and wheels
	both.call(Vector3(0.12, 0.85, 0.14), Vector3(0.85, -1.2, -1.5), dark, Vector3(0, 0, 0.35))
	both.call(Vector3(0.2, 0.5, 0.5), Vector3(1.02, -1.62, -1.5), dark)
	# Lights: red on the Apache's left, green on the right, white at the back.
	put.call(Vector3(0.12, 0.12, 0.2), Vector3(-2.66, -0.1, -0.1), Arena.glow(Color("ff2a1c"), 5))
	put.call(Vector3(0.12, 0.12, 0.2), Vector3(2.66, -0.1, -0.1), Arena.glow(Color("30ff6a"), 5))
	put.call(Vector3(0.14, 0.14, 0.14), Vector3(0, 2.2, 7.75), Arena.glow(Color("fff2d8"), 5))
	put.call(Vector3(0.3, 0.16, 0.3), Vector3(0, -1.12, -1.2), Arena.glow(Color("d8ecff"), 5))
	made.hull = Arena.merge(hull).mesh
	hull.free()
	var rotor := Node3D.new()
	for i in 4:
		var blade := Arena.mesh_box(Vector3(0.38, 0.06, 5.2), Arena.matte(Color("4b504a")), Vector3.ZERO)
		blade.transform = Transform3D(Basis(Vector3.UP, i * PI / 2) * Basis(Vector3.BACK, 0.06), Basis(Vector3.UP, i * PI / 2) * Vector3(0, 0, -3.0))
		rotor.add_child(blade)
		var end := Arena.mesh_box(Vector3(0.35, 0.055, 0.3), Arena.matte(Color("c9a227")), Vector3.ZERO)
		end.transform = Transform3D(Basis(Vector3.UP, i * PI / 2), Basis(Vector3.UP, i * PI / 2) * Vector3(0, 0, -5.4))
		rotor.add_child(end)
	rotor.add_child(Arena.mesh_box(Vector3(0.6, 0.26, 0.6), steel, Vector3.ZERO))
	rotor.add_child(Arena.mesh_box(Vector3(0.45, 0.4, 0.45), dark, Vector3(0, 0.3, 0))) # the ball on top
	made.rotor = Arena.merge(rotor).mesh
	rotor.free()
	var tail := Node3D.new()
	tail.add_child(Arena.mesh_box(Vector3(0.04, 2.1, 0.17), dark))
	tail.add_child(Arena.mesh_box(Vector3(0.04, 0.17, 2.1), dark))
	tail.add_child(Arena.mesh_box(Vector3(0.12, 0.2, 0.2), steel))
	made.tail = Arena.merge(tail).mesh
	tail.free()
	var gun := Node3D.new()
	for b: Array in [[Vector3(0.5, 0.42, 0.55), dark, Vector3(0, 0.05, 0.05)], [Vector3(0.2, 0.2, 0.9), steel, Vector3(0, -0.1, -0.5)], [Vector3(0.11, 0.11, 0.8), dark, Vector3(0, -0.1, -1.25)], [Vector3(0.17, 0.17, 0.16), steel, Vector3(0, -0.1, -1.6)], [Vector3(0.3, 0.2, 0.3), olive[0], Vector3(0.3, 0.02, 0.0)]]:
		gun.add_child(Arena.mesh_box(b[0], b[1], b[2]))
	made.gun = Arena.merge(gun).mesh
	gun.free()
	var rocket := Node3D.new()
	for b: Array in [[Vector3(0.11, 0.11, 0.8), dark, Vector3.ZERO], [Vector3(0.08, 0.08, 0.16), red, Vector3(0, 0, -0.46)], [Vector3(0.24, 0.02, 0.14), steel, Vector3(0, 0, 0.36)], [Vector3(0.02, 0.24, 0.14), steel, Vector3(0, 0, 0.36)], [Vector3(0.14, 0.14, 0.4), Arena.glow(Color("ffb040"), 6), Vector3(0, 0, 0.6)]]:
		rocket.add_child(Arena.mesh_box(b[0], b[1], b[2]))
	made.rocket = Arena.merge(rocket).mesh
	rocket.free()
	var stick := Node3D.new()
	for b: Array in [[Vector3(0.04, 0.04, 0.26), Arena.matte(Color("a3221b")), Vector3(0, 0, 0.03)], [Vector3(0.042, 0.042, 0.03), bone, Vector3(0, 0, 0.06)], [Vector3(0.046, 0.046, 0.05), dark, Vector3(0, 0, 0.17)], [Vector3(0.032, 0.032, 0.05), Arena.glow(Color("ff4a30"), 6), Vector3(0, 0, -0.12)]]:
		stick.add_child(Arena.mesh_box(b[0], b[1], b[2]))
	made.flare = Arena.merge(stick).mesh
	stick.free()

# What a searchlight looks like in the air, also the searchlight of the helicopter that a run begins with (copter.gd).
static func light_look() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color("cfe6ff")
	return m
