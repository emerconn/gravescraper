extends Node3D
# What lives in the walls of THE BOWELS (the user, 2026-12-31: "should feel disgusting and real"): eyes that stare at the player, follow the player and blink, boils that swell up when the player
# comes near and burst, feelers that reach out for the player, and slime that hangs from ceiling and teeth, gets longer and tears. bowels_look.gd says where in the walls (`lives` in dressing.gd).
# Only for show, on each machine alone, so every friend is stared at. Only what is near the player moves, nothing here throws a shadow, and everything goes with the piece of wall under the thing.

const Arena := preload("res://game/arena.gd")
const Look := preload("res://game/bowels_look.gd")
const NEAR := 15.0 # metres in which something moves
const SEEN := 26.0 # and in which something is drawn
const EYE := {wide = 0.15, high = 0.075, hops = [0.07, 0.3], blinks = [1.6, 6.5], shuts = 0.07, opens = 0.17} # how far the iris goes, seconds from one little jump of the eye to the next, and from one blink to the next
const BOIL := {near = 3.4, swells = 1.3, again = 24.0} # metres from the player, seconds until the boil bursts, and until the boil is back
const PARTS := 5 # joints of a feeler
const SLIME := {many = 7, grows = [2.5, 6.0], long = [0.35, 1.5]}

var arena: Node3D
var flesh: Node3D # bowels.gd
var all := [] # {kind, root, cell, spot, and what each kind needs}
var close := [] # the things near the player
var clock := 0.0
var asks := 0
var due := 0.0
var steps := 0 # of the player

static var shapes := {}
static var wet: StandardMaterial3D

func setup(from: Node3D, on: Node3D, lives: Array, b: Arena.Mason.Site) -> void:
	arena = from
	flesh = on
	name = "life"
	for l: Array in lives:
		if b.tired(): await b.go
		grows(l[0], l[1], l[2], l[3], l[4])
	for m: Dictionary in flesh.mouths.values(): # slime between the teeth
		for k in 3:
			slime(m.parts[1], Vector3((k - 1) * 0.55 + randf_range(-0.15, 0.15), -0.3, 0.24 * (k % 2 * 2 - 1)), 0.9, m)

static func slick() -> StandardMaterial3D:
	if not wet:
		wet = StandardMaterial3D.new()
		wet.albedo_color = Color(0.86, 0.8, 0.62, 0.55)
		wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wet.roughness = 0.06
		wet.metallic_specular = 0.9
	return wet

# Boxes as one mesh: [size, where, colour or material, turn].
static func shape(what: String, boxes: Array) -> MeshInstance3D:
	if what not in shapes:
		var root := Node3D.new()
		for b: Array in boxes:
			var part := Arena.mesh_box(b[0], b[2] if b[2] is Material else Look.meat(b[2]), b[1])
			if b.size() > 3:
				part.rotation = b[3]
			root.add_child(part)
		shapes[what] = Arena.merge(root).mesh
		root.free()
	return drawn(shapes[what])

static func drawn(mesh: Mesh) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = SEEN
	return m

# at: on the face of the wall. way: out of the wall. big: how big.
func grows(kind: String, cell: Vector2i, at: Vector3, way: Vector3, big: float) -> void:
	var root := Node3D.new()
	root.transform = Transform3D(Basis(Vector3.UP.cross(way), Vector3.UP, way) * Basis.from_scale(Vector3.ONE * big), at)
	add_child(root)
	var one := {kind = kind, root = root, cell = cell, spot = at - way * 0.1, big = big, salt = randf() * 99}
	match kind:
		"eye":
			one.iris = shape("iris", [[Vector3(0.27, 0.29, 0.03), Vector3(0, 0, 0.118), Arena.matte(Color("4a2a0c"))], [Vector3(0.22, 0.24, 0.036), Vector3(0, 0, 0.12), Arena.glow(Color("a87a1c"), 0.35)],
				[Vector3(0.15, 0.16, 0.041), Vector3(0, 0, 0.12), Arena.glow(Color("c89a34"), 0.45)]])
			one.pupil = shape("pupil", [[Vector3(0.075, 0.2, 0.05), Vector3(0, 0, 0.12), Arena.matte(Color("050303"))]])
			one.glint = shape("glint", [[Vector3(0.024, 0.024, 0.056), Vector3(0.045, 0.06, 0.12), Arena.glow(Color("fff4dc"), 0.8)]])
			one.lids = []
			for up: float in [1, -1]: # from the edge of the eye to the middle, a metre tall, and made smaller
				one.lids.append(shape("lid%d" % up, [[Vector3(0.56, 1, 0.05), Vector3(0, -0.5 * up, 0.151), "93665f"], [Vector3(0.46, 1, 0.056), Vector3(0, -0.5 * up, 0.152), "9c716b"]]))
				one.lids.append(shape("lash", [[Vector3(0.44, 0.014, 0.06), Vector3(0, 0, 0.152), Arena.matte(Color("2e1211"))]]))
			for part: Node3D in [one.iris, one.pupil, one.glint] + one.lids:
				root.add_child(part)
			one.merge({at = Vector2.ZERO, aims = Vector2.ZERO, hop = 0.0, blink = randf_range(0.3, 4.0), since = 9.0, twice = false, squeeze = 0.0, shut = 0.3, dot = 1.0})
			looks(one)
		"boil":
			one.skin = shape("boil", [[Vector3(0.3, 0.3, 0.22), Vector3(0, 0, 0.05), "b0907a", Vector3(0, 0, 0.3)], [Vector3(0.25, 0.25, 0.28), Vector3(0, 0, 0.06), "a8886a", Vector3(0, 0, 0.9)], [Vector3(0.16, 0.16, 0.33), Vector3(0, 0, 0.06), "c8b47a", Vector3(0, 0, 0.5)],
				[Vector3(0.07, 0.07, 0.36), Vector3(0, 0, 0.06), "e0d6a4"]])
			one.hole = shape("crater", [[Vector3(0.32, 0.32, 0.07), Vector3(0, 0, 0.03), "6a3c3a", Vector3(0, 0, 0.3)], [Vector3(0.18, 0.18, 0.09), Vector3(0, 0, 0.03), Arena.matte(Color("2c0d0c")), Vector3(0, 0, 0.8)]])
			one.hole.hide()
			root.add_child(one.skin)
			root.add_child(one.hole)
			one.merge({swell = 0.0, burst = -1.0})
		"feelers":
			one.stalks = []
			for k in 8:
				var foot := Vector3(cos(k * 2.4), sin(k * 2.4), 0) * 0.07 * sqrt(float(k))
				var joints := []
				var on: Node3D = root
				for n in PARTS:
					var joint := Node3D.new()
					joint.position = foot if n == 0 else Vector3(0, 0, 0.074)
					on.add_child(joint)
					var thin := 0.036 - 0.005 * n
					joint.add_child(shape("feeler%d" % n, [[Vector3(thin, thin, 0.084), Vector3(0, 0, 0.037), ["7a4c4c", "8f5a54", "a0665c", "b27a6c", "d0a294"][n]]] + ([[Vector3(0.03, 0.03, 0.03), Vector3(0, 0, 0.08), "e0b8a4"]] if n == PARTS - 1 else [])))
					joints.append(joint)
					on = joint
				one.stalks.append([joints, randf() * TAU, randf_range(0.8, 1.7)])
			root.add_child(shape("root", [[Vector3(0.5, 0.46, 0.09), Vector3(0, 0, 0.02), "7a4c4c", Vector3(0, 0, 0.4)], [Vector3(0.36, 0.4, 0.13), Vector3(0, 0, 0.02), "83595c", Vector3(0, 0, 1.1)]]))
			one.reach = 0.0
		"slime":
			slime(root, Vector3.ZERO, 1.0, {})
			root.basis = Basis.IDENTITY
			return
	all.append(one)

# A string of slime, from the teeth of a mouth or from the ceiling. m: the mouth.
func slime(on: Node3D, at: Vector3, big: float, m: Dictionary) -> void:
	var string := shape("string", [[Vector3(0.013, 1, 0.013), Vector3(0, -0.5, 0), slick()]])
	var drop := shape("drop", [[Vector3(0.035, 0.05, 0.035), Vector3.ZERO, slick()]])
	string.position = at
	string.scale = Vector3(1, 0.02, 1)
	on.add_child(string)
	add_child(drop)
	drop.hide()
	all.append({kind = "slime", root = string, drop = drop, fall = 0.0, t = randf() * 5, lasts = randf_range(SLIME.grows[0], SLIME.grows[1]), long = big * randf_range(SLIME.long[0], SLIME.long[1]), cell = Vector2i.MAX, spot = Vector3.ZERO, mouth = m, salt = randf() * 99})

# --- Every frame ---

func _process(delta: float) -> void:
	if not flesh.is_here() or arena.over:
		return
	clock += delta
	due -= delta
	var eyes: Vector3 = arena.player.camera.global_position
	if due <= 0:
		due = 0.25
		close = all.filter(func(o: Dictionary) -> bool: return is_instance_valid(o.root) and o.root.global_position.distance_to(eyes) < NEAR)
	for o: Dictionary in close:
		if not is_instance_valid(o.root):
			continue
		match o.kind:
			"eye": stares(o, eyes, delta)
			"boil": swells(o, eyes, delta)
			"feelers": reaches(o, eyes, delta)
			"slime": drips(o, delta)

func _physics_process(_delta: float) -> void:
	if not flesh.is_here() or all.is_empty() or arena.over:
		return
	asks = (asks + 1) % all.size() # is the wall under that thing still there?
	var o: Dictionary = all[asks]
	if o.kind != "slime" and (arena.map.get(o.cell) != "#" or arena.holes.is_gone(o.cell, flesh.to_global(o.spot))):
		goes(o)
	var me: CharacterBody3D = arena.player # every step sinks in a little, and sticks
	var step := int(me.bob / PI)
	if step != steps and me.is_on_floor() and me.pace > 0.2 and alive():
		arena.play("wall_pulp", me.position, randf_range(1.35, 1.7), -17 + 5 * float(me.sprinting))
		var bits = arena.burst(me.position + Vector3(0, 0.03, 0) + me.basis.x * (0.14 if step % 2 else -0.14), Color("8a3a34"), 4, 0.03)
		bits.direction = Vector3.UP
		bits.spread = 70
		bits.slowest = 0.6
		bits.fastest = 1.8
		bits.life = 0.5
		bits.shine = 0
	steps = step

func alive() -> bool:
	return flesh.dead < 0

func goes(o: Dictionary) -> void:
	all.erase(o)
	close.erase(o)
	if is_instance_valid(o.root):
		if o.kind == "eye":
			bursts(o.root.global_position + o.root.global_basis.z * 0.1, o.root.global_basis.z, Color("d8cfb6"), 14)
		o.root.queue_free()

func bursts(at: Vector3, way: Vector3, color: Color, many: int) -> void:
	arena.only_here(func() -> void:
		var bits = arena.burst(at, color, many, 0.028)
		bits.direction = way.normalized() + Vector3.UP * 0.3
		bits.spread = 50
		bits.slowest = 0.8
		bits.fastest = 4.6
		bits.life = 1.3
		bits.smallest = 0.3
		bits.shine = 0)

# A shot met the flesh there: eyes nearby squeeze shut, and a boil bursts.
func flinches(at: Vector3) -> void:
	for o: Dictionary in close.duplicate():
		if not is_instance_valid(o.root):
			continue
		var far: float = o.root.global_position.distance_to(at)
		if o.kind == "eye" and far < 1.5:
			o.squeeze = randf_range(0.7, 1.3)
		elif o.kind == "boil" and far < 0.45 * o.big + 0.1 and o.burst < 0:
			pops(o)

# --- Eyes ---

func stares(o: Dictionary, eyes: Vector3, delta: float) -> void:
	var to: Vector3 = o.root.global_transform.affine_inverse() * eyes # as the eye sees the player
	if alive():
		o.hop -= delta
		var goal := Vector2(to.x, to.y) / maxf(to.z, 0.35) * 0.19
		goal = Vector2(clampf(goal.x, -EYE.wide, EYE.wide), clampf(goal.y, -EYE.high, EYE.high))
		if o.hop <= 0 and goal.distance_to(o.aims) > 0.008: # an eye never glides: the eye jumps, and holds still
			o.hop = randf_range(EYE.hops[0], EYE.hops[1])
			o.aims = goal + Vector2(randfn(0, 0.003), randfn(0, 0.003))
		o.at = (o.at as Vector2).lerp(o.aims, 1 - exp(-delta * 34))
		o.blink -= delta
		o.since += delta
		o.squeeze -= delta
		if o.blink <= 0:
			o.since = 0.0
			o.twice = not o.twice and randf() < 0.25
			o.blink = 0.3 if o.twice else randf_range(EYE.blinks[0], EYE.blinks[1])
		if arena.player.flash_time > 0 and to.length() < 9 and randf() < 0.3: # the flash of the gun is too bright
			o.since = minf(o.since, EYE.shuts)
		var wide := smoothstep(4.0, 1.4, to.length()) # the nearer the player, the wider
		var shut: float = lerpf(0.26, 0.04, wide) - o.at.y * 1.2
		var u: float = o.since
		shut = maxf(shut, smoothstep(0, EYE.shuts, u) if u < EYE.shuts else 1 - smoothstep(EYE.shuts, EYE.shuts + EYE.opens, u))
		o.shut = move_toward(o.shut, 1.0 if o.squeeze > 0 else shut, delta * 16)
		o.dot = lerpf(o.dot, 0.5 if arena.player.flash_time > 0 else lerpf(0.8, 1.7, wide), 1 - exp(-delta * (18 if arena.player.flash_time > 0 else 2.5)))
	elif (flesh.dead - flesh.CRAMPS) * flesh.FADES > o.root.position.distance_to(flesh.middle): # the last breath has gone by
		if absf(o.shut - 0.45) < 0.002:
			return
		o.at = (o.at as Vector2).lerp(Vector2(0.03, EYE.high), 1 - exp(-delta * 1.5))
		o.shut = lerpf(o.shut, 0.45, 1 - exp(-delta * 2))
		o.dot = lerpf(o.dot, 2.3, 1 - exp(-delta))
	else: # the cramp
		o.at = Vector2(sin(clock * 31 + o.salt), cos(clock * 27 + o.salt)) * EYE.high
		o.shut = 0.0
	looks(o)

func looks(o: Dictionary) -> void:
	var off := Vector3(o.at.x, o.at.y, 0)
	for part: Node3D in [o.iris, o.pupil]:
		part.position = off + Vector3(0, 0, 0.014)
		part.rotation = Vector3(-o.at.y * 0.5, o.at.x * 0.5, 0)
	o.pupil.scale.x = o.dot
	o.glint.position = off * 0.7 + Vector3(0, 0, 0.014) # the lamp in the eye stays where the lamp is
	var above: float = lerpf(0.02, 0.275, clampf(o.shut, 0, 1))
	var below: float = lerpf(0.02, 0.155, clampf(o.shut, 0, 1))
	o.lids[0].position.y = 0.215
	o.lids[0].scale.y = above
	o.lids[1].position.y = 0.215 - above
	o.lids[2].position.y = -0.215
	o.lids[2].scale.y = below
	o.lids[3].position.y = -0.215 + below

# --- Boils ---

func swells(o: Dictionary, eyes: Vector3, delta: float) -> void:
	if o.burst >= 0:
		o.burst += delta
		if o.burst > BOIL.again and alive() and o.root.global_position.distance_to(eyes) > 7:
			o.burst = -1.0
			o.swell = 0.0
			o.skin.show()
			o.hole.hide()
		return
	var far: float = o.root.global_position.distance_to(eyes)
	o.swell = clampf(o.swell + delta * (1 / BOIL.swells if far < BOIL.near and alive() else -0.6), 0, 1)
	if o.swell >= 1:
		pops(o)
		return
	var beat := exp(-flesh.clock * 6.0) if alive() else 0.0
	o.skin.scale = Vector3.ONE * (0.72 + 0.1 * beat + 0.62 * o.swell ** 2 + 0.05 * sin(clock * 40 + o.salt) * o.swell ** 3)

func pops(o: Dictionary) -> void:
	o.burst = 0.0
	o.skin.hide()
	o.hole.show()
	var at: Vector3 = o.root.global_position
	var way: Vector3 = o.root.global_basis.z.normalized()
	bursts(at + way * 0.2, way, Color("c8b860"), 46)
	bursts(at + way * 0.15, way + Vector3.DOWN * 0.3, Color("8a2a20"), 24)
	arena.only_here(func() -> void:
		var breath = arena.burst(at + way * 0.25, Color("8a8a5a"), 3, 0.12) # and the smell
		breath.smoke = true
		breath.direction = way
		breath.fastest = 0.8
		breath.slowest = 0.2
		breath.gravity = 0.3
		breath.life = 1.6)
	arena.play("gut_chews", at, randf_range(1.5, 1.9), -6)
	if at.distance_to(arena.player.camera.global_position) < 2.0:
		arena.player.neck.speed += Vector3(0.9, randf_range(-0.6, 0.6), 0)

# --- Feelers ---

func reaches(o: Dictionary, eyes: Vector3, delta: float) -> void:
	var to: Vector3 = o.root.global_transform.affine_inverse() * (eyes + Vector3.DOWN * 0.35)
	var far := to.length() * float(o.big)
	o.reach = lerpf(o.reach, smoothstep(4.2, 1.3, far) if alive() else 0.0, 1 - exp(-delta * 2.2))
	var goal := Vector2(atan2(to.x, maxf(to.z, 0.1)), -atan2(to.y, maxf(Vector2(to.x, to.z).length(), 0.1)))
	var long := 1.0 + 0.5 * float(o.reach) - 0.9 * smoothstep(1.0, 0.45, far) # never into the player's eyes
	for s: Array in o.stalks:
		var t: float = clock * s[2] + s[1]
		for n in PARTS:
			var idle := Vector2(sin(t + n * 0.8), cos(t * 0.83 + n * 0.7) + 0.5) * (0.24 if alive() else 0.0)
			if not alive():
				idle = Vector2(0, 0.45) # limp
			var eager := goal / 4.0 + Vector2(sin(t * 5.1 + n), cos(t * 4.3 + n)) * 0.14
			var bend := idle.lerp(eager, o.reach)
			s[0][n].rotation = Vector3(bend.y, bend.x, 0)
			s[0][n].scale = Vector3(1, 1, long if n == 0 else 1.0)

# --- Slime ---

func drips(o: Dictionary, delta: float) -> void:
	if o.drop.visible:
		o.fall += 9.8 * delta
		o.drop.position.y -= o.fall * delta
		if o.drop.position.y < 0.03:
			o.drop.hide()
			bursts(to_global(o.drop.position), Vector3.UP, Color("b8ae86"), 4)
			arena.play("wall_pulp", to_global(o.drop.position), randf_range(1.8, 2.2), -20)
	o.t += delta
	var u: float = o.t / o.lasts
	var moves: bool = o.mouth and o.mouth.state != "gapes" # the jaws pull the slime long
	if u < 1:
		o.root.scale = Vector3(1.5 - 0.9 * u, maxf(o.long * u * u * (1.5 if moves else 1.0), 0.02), 1.5 - 0.9 * u)
		o.root.rotation = Vector3(0.05 * sin(clock * 1.1 + o.salt), 0, 0.05 * cos(clock * 0.9 + o.salt))
	elif u < 1.1: # torn: what is left snaps back
		if not o.drop.visible and o.root.scale.y > 0.1:
			o.drop.position = to_local(o.root.global_position) + Vector3.DOWN * o.long
			o.fall = 0.0
			o.drop.show()
			o.root.scale.y = 0.06
	elif alive():
		o.t = 0.0
		o.lasts = randf_range(SLIME.grows[0], SLIME.grows[1])
