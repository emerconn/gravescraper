extends Node3D
# What lives in the walls of THE BOWELS (the user, 2026-12-31: "should feel disgusting and real"): eyes that stare at the player, follow the player and blink, boils that swell up when the player
# comes near and burst, feelers that reach out for the player, and slime that hangs from ceiling and teeth, gets longer and tears. bowels_look.gd says where in the walls (`lives` in dressing.gd).
# Only for show, on each machine alone, so every friend is stared at. Only what is near the player moves, nothing here throws a shadow, and everything goes with the piece of wall under the thing.

const Arena := preload("res://game/arena.gd")
const Look := preload("res://game/bowels_look.gd")
const Giants := preload("res://game/giants.gd")
const NEAR := 15.0 # metres in which something moves
const SEEN := 11.0 # and in which something is drawn
const EYE := {deep = -0.115, wide = 0.62, high = 0.34, hops = [0.07, 0.3], blinks = [1.6, 6.5], shuts = 0.07, opens = 0.17} # how far the middle of the ball lies in the wall, how far the eye turns in radians, seconds from one little jump of the eye to the next, and from one blink to the next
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
	m.visibility_range_end = SEEN # feelers and slime
	return m

# at: on the face of the wall. way: out of the wall. big: how big.
func grows(kind: String, cell: Vector2i, at: Vector3, way: Vector3, big: float) -> void:
	var root := Node3D.new()
	root.transform = Transform3D(Basis(Vector3.UP.cross(way), Vector3.UP, way) * Basis.from_scale(Vector3.ONE * big), at - way * (0.07 if kind != "eye" else 0.02)) # the flesh of the wall lies 7 cm behind the edge of the cell
	add_child(root)
	var one := {kind = kind, root = root, cell = cell, spot = at - way * 0.1, big = big, salt = randf() * 99}
	match kind:
		"eye":
			one.ball = Node3D.new()
			one.ball.position = Vector3(0, 0, EYE.deep)
			one.ball.add_child(sculpted("ball", Vector3(0, 0, 0.09), true))
			one.pupil = sculpted("pupil", Vector3(0, 0, 0.2705), true)
			one.ball.add_child(one.pupil)
			one.lids = []
			for up: bool in [true, false]: # each lid turns around the middle of the ball, as a real lid does
				var lid := Node3D.new()
				lid.position = Vector3(0, 0, EYE.deep)
				lid.add_child(sculpted("lid above" if up else "lid below", Vector3(0, 0.105 if up else -0.15, 0.17), false))
				one.lids.append(lid)
			for part: Node3D in [one.ball] + one.lids + [sculpted("socket %d" % (hash(Vector3i(at * 9)) % 3), Vector3(0, 0, 0.05), false), sculpted("glint", Vector3(0.05, 0.07, 0.155), true)]:
				root.add_child(part)
			one.merge({at = Vector2.ZERO, aims = Vector2.ZERO, hop = 0.0, blink = randf_range(0.3, 4.0), since = 9.0, twice = false, squeeze = 0.0, shut = 0.3, dot = 1.0})
			looks(one)
		"boil":
			one.skin = sculpted("boil skin", Vector3(0, 0, 0.11), false)
			one.hole = sculpted("boil hole", Vector3(0, 0, 0.03), false)
			one.hole.hide()
			root.add_child(one.skin)
			root.add_child(one.hole)
			one.merge({swell = 0.0, burst = -1.0})
		"lump":
			root.add_child(sculpted("lump %d" % (hash(Vector3i(at * 7)) % 5), Vector3(0, 0, 0.13), false))
			root.rotate_object_local(Vector3.BACK, hash(Vector3i(at * 5)) % 4 * PI / 2)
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
		var goal := Vector2(atan2(to.x, maxf(to.z, 0.2)), atan2(to.y, maxf(to.z, 0.2)))
		goal = Vector2(clampf(goal.x, -EYE.wide, EYE.wide), clampf(goal.y, -EYE.high, EYE.high))
		if o.hop <= 0 and goal.distance_to(o.aims) > 0.03: # an eye never glides: the eye jumps, and holds still
			o.hop = randf_range(EYE.hops[0], EYE.hops[1])
			o.aims = goal + Vector2(randfn(0, 0.012), randfn(0, 0.012))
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
		var shut: float = lerpf(0.3, 0.02, wide)
		var u: float = o.since
		shut = maxf(shut, smoothstep(0, EYE.shuts, u) if u < EYE.shuts else 1 - smoothstep(EYE.shuts, EYE.shuts + EYE.opens, u))
		o.shut = move_toward(o.shut, 1.0 if o.squeeze > 0 else shut, delta * 16)
		o.dot = lerpf(o.dot, 0.5 if arena.player.flash_time > 0 else lerpf(0.75, 1.35, wide), 1 - exp(-delta * (18 if arena.player.flash_time > 0 else 2.5)))
	elif (flesh.dead - flesh.CRAMPS) * flesh.FADES > o.root.position.distance_to(flesh.middle): # the last breath has gone by
		if absf(o.shut - 0.45) < 0.002:
			return
		o.at = (o.at as Vector2).lerp(Vector2(0.15, EYE.high), 1 - exp(-delta * 1.5))
		o.shut = lerpf(o.shut, 0.45, 1 - exp(-delta * 2))
		o.dot = lerpf(o.dot, 1.8, 1 - exp(-delta))
	else: # the cramp
		o.at = Vector2(sin(clock * 31 + o.salt), cos(clock * 27 + o.salt)) * EYE.high * 0.7
		o.shut = 0.0
	looks(o)

func looks(o: Dictionary) -> void:
	o.ball.rotation = Vector3(-o.at.y, o.at.x, 0)
	o.pupil.scale = Vector3(o.dot, o.dot, 1)
	var shut := clampf(o.shut, 0, 1)
	o.lids[0].rotation.x = -lerpf(0.86, 0.0, shut) - o.at.y * 0.45 * (1 - shut) # the upper lid goes along when the eye looks up or down
	o.lids[1].rotation.x = lerpf(0.34, 0.0, shut)

# --- What an eye is made of: blocks of 12 to 20 mm ---

static var parts := {} # name: the mesh, or who waits for the mesh

# The first eyes had lids of six big boards ("look like shit. More detailed, smaller blocks", the user, 2026-12-31). Now the ball is a real ball that turns behind an almond-shaped opening in wrinkled
# skin, and the lids are thin shells around the ball. Made once, on the other thread. glossy: wet and smooth, like glass. Otherwise skin.
static func sculpted(name: String, at: Vector3, glossy: bool) -> MeshInstance3D:
	var m := drawn(null)
	m.position = at
	m.material_override = Arena.Dressing.Stained.shard_paint() if glossy else Arena.flesh
	m.visibility_range_end = 9.0 if name in ["pupil", "glint", "lid above", "lid below"] else 13.0 if name.begins_with("boil") else 18.0
	if parts.get(name) is Mesh:
		m.mesh = parts[name]
	elif name in parts:
		parts[name].append(m)
	else:
		parts[name] = [m]
		Arena.Gore.later(blocks.bind(name, glossy), func(made: Array) -> void:
			var mesh: Mesh = Arena.Gore.mesh_of(made)
			for one: Variant in parts[name]:
				if is_instance_valid(one):
					one.mesh = mesh
			parts[name] = mesh)
	return m

static func blocks(name: String, glossy: bool) -> Array:
	var how: Array = {"ball": [Vector3(0.54, 0.54, 0.36), Vector3i(44, 44, 30), ball_block], "pupil": [Vector3(0.11, 0.11, 0.008), Vector3i(20, 20, 1), pupil_block], "glint": [Vector3(0.026, 0.03, 0.012), Vector3i(2, 2, 1), glint_block],
		"lid above": [Vector3(0.64, 0.42, 0.34), Vector3i(46, 30, 25), lid_block.bind(1.0)], "lid below": [Vector3(0.64, 0.3, 0.34), Vector3i(46, 22, 25), lid_block.bind(-1.0)],
		"boil skin": [Vector3(0.36, 0.36, 0.28), Vector3i(24, 24, 18), boil_block], "boil hole": [Vector3(0.4, 0.4, 0.1), Vector3i(26, 26, 6), crater_block]}.get(name, [Vector3(1.1, 0.86, 0.25), Vector3i(55, 43, 13), socket_block.bind(name.hash() % 97)] if name.begins_with("socket") else [Vector3(1.0, 1.0, 0.34), Vector3i(32, 32, 11), lump_block.bind(name.hash() % 97)])
	var made: Array = Giants.work_out("eye " + name, how[0], how[1], func(p: Vector3, _c: Vector3i, rng: RandomNumberGenerator) -> Variant: return how[2].call(p * how[0] / 2, rng), {stuff = 3 if glossy else 0}).arrays
	if glossy: # how metallic, and how rough. Less than 0 glows
		var colours: PackedColorArray = made[Mesh.ARRAY_COLOR]
		var ways := PackedVector2Array()
		for c: Color in colours:
			ways.append(Vector2(-0.3 if c.r > c.b * 2.4 and c.g > 0.2 or name == "glint" else 0.0, 0.05))
		var none := PackedVector2Array()
		none.resize(colours.size())
		made[Mesh.ARRAY_TEX_UV] = ways
		made[Mesh.ARRAY_TEX_UV2] = none
	return made

const R := 0.27 # metres from the middle of the ball to the outside
const IRIS := 0.43 # radians from the middle of the iris to the edge

# at: in metres, from the middle of the part.
static func ball_block(at: Vector3, rng: RandomNumberGenerator) -> Variant:
	var p := at + Vector3(0, 0, 0.09)
	if p.length() > R or p.length() < R - 0.05:
		return null
	var off := Vector2(p.x, p.y).length() / R
	var wide := asin(minf(off, 1)) if p.z > 0 else PI / 2
	var turn := atan2(p.y, p.x)
	if wide < IRIS: # threads from the pupil out, and a dark ring around
		var threads := 0.5 + 0.5 * sin(turn * 23 + sin(turn * 7) * 2.0)
		var out := wide / IRIS
		return Color("1c0f08") if out > 0.88 else Color("c8922c").lerp(Color("6e3d12"), threads * 0.75 + 0.25 * smoothstep(0.5, 0.9, out)).lerp(Color("e8c866"), 0.6 * smoothstep(0.62, 0.4, out))
	var white := Color("e9dfca").lerp(Color("c98f7c"), smoothstep(0.55, 1.25, wide))
	for k in 9: # veins, thin near the iris and thick at the corners
		var way := k * TAU / 9 + 0.3 * sin(k * 5.1)
		var bends := way + 0.22 * sin(wide * 9 + k * 2.3) + 0.1 * sin(wide * 23 + k)
		var near := absf(angle_difference(turn, bends)) * off
		if wide > 0.55 + 0.12 * sin(k * 3.7) and near < 0.02 + 0.016 * wide:
			return Color("9a2018").lerp(white, 0.25 * rng.randf())
	return white

static func pupil_block(at: Vector3, _rng: RandomNumberGenerator) -> Variant:
	return Color("050303") if Vector2(at.x, at.y).length() < 0.05 else null

static func glint_block(_at: Vector3, _rng: RandomNumberGenerator) -> Variant:
	return Color("fff6e4")

# A thin shell around the ball, as the lid lies when the eye is shut. up: 1 above, -1 below.
static func lid_block(at: Vector3, rng: RandomNumberGenerator, up: float) -> Variant:
	var p := at + Vector3(0, 0.105 if up > 0 else -0.15, 0.17)
	var far := p.length()
	var line := -0.052 + 0.3 * p.x * p.x # where the lids meet
	var over := (p.y - line) * up # how far from the edge of the lid
	if p.z < 0.0 or over < 0:
		return null
	var hair := over < 0.016 and posmod(floori(p.x / 0.0139), 3) == 0 and absf(p.x) < 0.24
	if hair and far > R + 0.03 and far < R + 0.03 + (0.05 if up > 0 else 0.03) * (0.6 + 0.4 * rng.randf()): # lashes
		return Color("160b0a")
	if far < R + 0.006 or far > R + 0.032 + 0.008 * sin(over * 95 + p.x * 9):
		return null
	if over < 0.018: # the wet edge
		return Color("b4564e")
	var fold := sin(over * 95 + p.x * 9 + 0.8 * sin(p.x * 21))
	var skin := Color("a87a70").lerp(Color("7d4c50"), smoothstep(0.05, 0.2, over))
	return Color("5c3438") if fold < -0.72 else skin.lerp(Color("6a4a6a"), 0.5) if absf(sin(p.x * 17 + over * 31)) < 0.09 else skin

# The skin around: thick at the opening, in folds around the eye, and lower and lower until the wall.
static func socket_block(at: Vector3, rng: RandomNumberGenerator, salt: int) -> Variant:
	var high := at.z + 0.05 # out of the wall
	var open := 0.172 * sqrt(maxf(1 - pow(absf(at.x) / 0.315, 2.4), 0)) # almond-shaped
	var beyond := maxf(absf(at.x) - 0.315, 0)
	var d := Vector2(beyond, absf(at.y) - open).length() if beyond > 0 else absf(at.y) - open
	if d < 0: # wet flesh behind the ball, in the corners
		return Color("673835") if high < 0.03 + 0.05 * smoothstep(0.19, 0.3, absf(at.x)) else null
	var turn := atan2(at.y * 1.3, at.x)
	var border := 0.215 + 0.03 * sin(turn * 5 + salt) + 0.02 * sin(turn * 11 + salt * 2.0) - 0.1 * float(beyond > 0) * smoothstep(0.0, 0.2, beyond)
	if d > border:
		return null
	var folds := sin(d * 82 + 0.9 * sin(turn * 3 + salt) + 0.5 * sin(turn * 8))
	var thick := 0.035 + 0.115 * exp(-d * 6.5) + 0.011 * folds * smoothstep(0.01, 0.06, d) + (0.02 * exp(-pow((d - 0.1) / 0.03, 2)) if at.y > 0 else 0.028 * exp(-pow((d - 0.07) / 0.035, 2))) # a brow above, and a bag below
	if high > thick * smoothstep(border, border - 0.07, d):
		return null
	if d < 0.022:
		return Color("b0544c")
	var skin := Color("a07068").lerp(Color("8a5a58"), 0.5 + 0.5 * sin(at.x * 13 + salt) * sin(at.y * 15)).lerp(Color("6b4358"), 0.55 * smoothstep(0.0, -0.1, at.y) * smoothstep(0.16, 0.05, d))
	if folds < -0.78:
		return Color("4e2c30")
	return skin.lerp(Color("c8938a"), 0.3) if rng.randf() < 0.05 else skin

# A swelling of the wall: folds like a brain or a gut, with a dark seam between two folds, a vein over the folds, and lower and lower until the wall. Big boxes looked like torn cardboard.
static func lump_block(at: Vector3, rng: RandomNumberGenerator, salt: int) -> Variant:
	var turn := atan2(at.y, at.x)
	var far := Vector2(at.x, at.y).length() / (0.4 + 0.06 * sin(turn * 3 + salt) + 0.035 * sin(turn * 7 + salt * 1.7))
	if far > 1:
		return null
	var bends := Vector2(at.x + 0.05 * sin(at.y * 17 + salt), at.y + 0.06 * sin(at.x * 15 + salt * 2.0)) * 22
	var folds := sin(bends.x + 1.9 * sin(bends.y * 0.55 + salt)) * 0.6 + sin(bends.y * 1.15 + 1.7 * sin(bends.x * 0.6)) * 0.4
	var high := sqrt(1 - far * far) * (0.2 + 0.055 * folds) + 0.012
	if at.z + 0.13 > high:
		return null
	if folds < -0.45:
		return Color("4a2226")
	if absf(sin(at.x * 9 + salt) * 0.16 + 0.05 * sin(at.y * 21) - at.y * 0.8) < 0.012:
		return Color("5a3c62")
	var skin := Color("8f5a56").lerp(Color("b17c70"), smoothstep(-0.1, 0.8, folds)).lerp(Color("7a4450"), 0.5 * smoothstep(0.5, 1.0, far))
	return skin if rng.randf() > 0.06 else Color("7a2a26")

# Thin, tight skin with yellow under the skin, and a white head.
static func boil_block(at: Vector3, _rng: RandomNumberGenerator) -> Variant:
	var p := Vector3(at.x, at.y, at.z + 0.11)
	var turn := atan2(p.y, p.x)
	var dome := Vector3(p.x / 0.17, p.y / 0.17, p.z / 0.21).length()
	if p.z < -0.02 or dome > 1 + 0.04 * sin(turn * 5) * sin(turn * 3 + 1):
		return null
	var off := Vector2(p.x, p.y).length()
	if off < 0.035 and p.z > 0.15:
		return Color("efe6bc")
	var skin := Color("c4ad62").lerp(Color("a5635a"), smoothstep(0.04, 0.14, off))
	return Color("8e2a24") if absf(sin(turn * 4 + p.z * 22)) < 0.14 and off > 0.06 else skin

static func crater_block(at: Vector3, rng: RandomNumberGenerator) -> Variant:
	var turn := atan2(at.y, at.x)
	var off := Vector2(at.x, at.y).length() / (0.16 + 0.022 * sin(turn * 5) + 0.014 * sin(turn * 9 + 2))
	if off > 1 or at.z + 0.03 > 0.008 + 0.06 * exp(-pow((off - 0.72) / 0.16, 2)):
		return null
	return Color("3a0e10") if off < 0.55 else Color("c2aa5e") if rng.randf() < 0.22 else Color("8c4a44")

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
