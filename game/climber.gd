extends "res://game/enemy.gd"
# The Climber (issue #4): too big for the roof. The climber hangs on the outside of the tower, and mostly the player sees the climber's hands and head over
# the edge. The climber slaps the roof flat, sweeps the roof clean, takes the player between two fingers and holds the player up to the teeth, tears lumps out of
# the parapet and throws the lumps, and lifts zombies up by the handful.
# Whatever a hand does, the hand can be hurt, and once the hand has had enough the hand lets go: then the whole climber dangles from the other hand for a
# while. Get the other hand too and the climber falls. The first two times the climber catches hold further down, which costs the climber a third of the health, and
# climbs back up with what the city left in the climber's body: an antenna in the head, which draws lightning below half of the health (antenna.gd), and then
# girders in the chest. The third time the climber falls to the street. The climber's head hurts too, and ends in the same way.
# The climber is far too big for enemy.gd: the climber's parts hang on nothing but `place`, which works all parts out from where the body, the head
# and the two hands are. Friends are told only the same places (tell_pose). `position` is where the part is that the player would aim at.

const Wreck := Boss.Wreck
const Giants := Bodies.Giants
const Mate := preload("res://game/mate.gd")
const Antenna := preload("res://game/antenna.gd")
const S := Giants.SCALE
const CHEST := 0 # the climber's pieces. Other scripts expect the chest at 0 and the head at 1
const HEAD := 1
const JAW := 2
const PALM := 3 # and 4: left and right, as the climber sees the hands
const FORE := 5
const UPPER := 7
const LEGS := 9 # hips, thighs, shins
const DIGITS := 14 # for each hand five of two pieces, the thumb last
const ANTENNA := 34 # a piece without blocks: what a shot at the antenna hits
const LONG := [4.6, 5.0] # metres: upper arm, forearm
const HANG := {out = 3.4, down = -2.2, over = -1.2, up = 2.1} # where the climber's chest is from the edge, hanging and leaning in as far as the climber gets
const GRIP := 3.5 # how far each hand is from the climber's middle
const REACH := 12.0 # as far in as a hand gets
const HOLDS := 0.09 # share of the climber's health a hand takes before the hand lets go
const DANGLES := 6.0 # seconds you have for the other one
const RESTS := [1.1, 0.8, 0.45]
const COMES := {steps = [0.4, 1.3, 2.0, 2.5, 2.9, 3.25], first = 3.5, second = 4.7, head = 5.4, roars = 7.0, over = 8.0}
const SLAP := {follows = [1.0, 0.85, 0.62], falls = 0.13, whips = 0.32, lies = [1.35, 1.1, 0.7], high = 7.0, wide = 2.3, hurts = 32}
const SWEEP := {drags = 0.75, fast = 11.0, far = 8.0, hurts = 24, high = 0.8}
const GRAB := {follows = 1.15, snaps = 0.16, wide = 1.8, holds = 2.7, bites = 42, free = 0.02}
const TOSS := {tears = 0.7, whips = 1.4, swings = 0.44, lets_go = 1.63, over = 2.7, hurts = 24}
const FEED := {down = 0.7, up = 1.5, opens = 2.1, over = 2.7}
const STORM := {marks = 0.65, strikes = 0.65 + Antenna.WARNS, over = 2.7, often = 0.5} # seconds, and how often the climber wants lightning
const REELS := 2.6 # seconds after the antenna has come off
const PATIENCE := 9.0 # seconds before the climber goes round to another side
const ACROSS := 25.0 # metres to the next tower, about
const CATCHES := 42.0 # metres the climber falls before the climber catches hold

# Where a hand is, where the hand is going, which way the hand is turned, and how far the fingers are bent. Every part has weight, so nothing gets
# there at once.
class Hand:
	var at := Vector3.ZERO
	var speed := Vector3.ZERO
	var to := Vector3.ZERO
	var turn := Quaternion()
	var to_turn := Quaternion()
	var curl := 0.6
	var to_curl := 0.6
	var stiff := 24.0
	var worn := 0.0 # how much damage the hand has taken since the hand took hold, as a share of the climber's health
	var on := true # holds on to the edge

	func step(delta: float) -> void:
		for i in 2:
			speed += ((to - at) * stiff - speed * 1.75 * sqrt(stiff)) * delta / 2
			at += speed * delta / 2
		turn = turn.slerp(to_turn, 1 - exp(-delta * sqrt(stiff) * 1.6))
		curl = lerpf(curl, to_curl, 1 - exp(-delta * sqrt(stiff) * 1.4))

var hands: Array[Hand] = [Hand.new(), Hand.new()]
var trunk_at := Vector3.ZERO # the middle of the climber's chest
var trunk_speed := Vector3.ZERO
var trunk_to := Vector3.ZERO
var trunk_turn := Quaternion()
var head_at := Vector3.ZERO
var head_speed := Vector3.ZERO
var head_to := Vector3.ZERO
var head_turn := Quaternion()
var jaw := 0.0 # how far the climber's mouth is open, 0-1
var to_jaw := 0.0
var perches: Array = [] # [on the edge of the floor, which way is out]
var perch: Array = []
var act := "comes" # hangs, slap, sweep, grab, toss, feed, storm, reels, leaves, travels, rises, dangles, falls, dies
var t := 0.0
var rest := 1.0
var here_for := 0.0
var far_off := 0.0 # seconds the player has been out of the climber's reach
var k_now := 0 # the hand that does something
var again := 0 # slaps still to come
var goal := Vector3.ZERO
var from := Vector3.ZERO # where a blow or a throw begins
var sweep_way := 1.0
var has_you := false
var had := 0
var handful: Array[Node3D] = []
var rubble: Node3D
var shade: MeshInstance3D # where a hand will come down
var falling := Vector3.ZERO
var touched_part := -1 # what this shot hit
var shapes: Array = [] # what shots meet first: [body, piece, where the body's middle is]
var neck: MeshInstance3D
var gone_eye := -1
var antenna: Antenna
var rears := 0.0 # how far the head is thrown back, 0-1
var last_act := "" # so that no lightning follows lightning
var clock_of := randf() * 9

func _ready() -> void:
	add_to_group("enemies")
	boss = true
	giant = true
	own = 0
	points = GIANTS[kind].points
	chief = Boss.new(self)
	max_health = Boss.health(maxi(arena.wave, 1))
	if arena.coop:
		max_health = arena.coop.more(max_health)
	health = max_health
	size = 1.0
	ground = position.y
	throat = 0.45
	collision_layer = 0
	collision_mask = 0
	skin = Arena.flesh.duplicate()
	skin.emission = Color("ff5040")
	skin.emission_energy_multiplier = 0
	body.top_level = true
	add_child(body)
	hull.shape = SphereShape3D.new() # nothing runs into the hull, but a chain asks how thick an enemy is
	hull.shape.radius = 1.3
	hull.position.y = 1.1
	hull.disabled = true
	add_child(hull)
	build()
	perches = find_perches()
	rising = 1.0
	perch = nearest_perch(arena.player.position + arena.player.basis.z * -8)
	hide_below()
	place()
	aim_spot()

# --- What the climber is made of ---

func build() -> void:
	pieces.resize(ANTENNA + 1)
	piece(CHEST, "chest", Vector3.ZERO)
	piece(HEAD, "head", Vector3.ZERO)
	piece(JAW, "jaw", Vector3(0, -0.12, -0.36))
	piece(LEGS, "hips", Vector3(0, -0.25, 0))
	for k in 2:
		piece(PALM + k, "palm", Vector3.ZERO)
		piece(FORE + k, "fore%d" % k, Vector3(0, 0, -0.65))
		piece(UPPER + k, "upper%d" % k, Vector3(0, 0, -0.6))
		piece(LEGS + 1 + k, "thigh%d" % k, Vector3(0, 0, -0.6))
		piece(LEGS + 3 + k, "shin%d" % k, Vector3(0, 0, -0.65))
		for n in 5:
			piece(DIGITS + k * 10 + n * 2, "finger", Vector3(0, 0, -0.21))
			piece(DIGITS + k * 10 + n * 2 + 1, "tip", Vector3(0, 0, -0.2))
	for i: int in [HEAD, JAW]:
		Scars.plan(kind, part_name(i), pieces[i].dims)
	var shine := Arena.glow(Color("ffa628"), 3.5)
	for side: float in [-1, 1]: # small, and far back in there
		eyes.append(detail(pieces[HEAD].mesh, Vector3(0.075, 0.06, 0.05), shine, Vector3(side * 0.17, 0.05, -0.285)))
	antenna = Antenna.new(self)
	pieces[HEAD].mesh.add_child(antenna)
	pieces[ANTENNA] = {gone = true, left = 0.0, node = antenna, mesh = antenna.look, size = Antenna.BOX, dims = Vector3i.ONE} # gone for all who look for flesh
	neck = Arena.shown(Giants.titan("upper0").mesh, skin)
	body.add_child(neck)
	for s: Array in [[CHEST, Vector3(1.55, 1.3, 0.95), Vector3.ZERO], [HEAD, Vector3(1.0, 1.25, 1.05), Vector3(0, -0.15, 0)], [PALM, Vector3(1.0, 0.7, 1.6), Vector3(0, -0.15, -0.38)], [PALM + 1, Vector3(1.0, 0.7, 1.6), Vector3(0, -0.15, -0.38)],
			[FORE, Vector3(0.45, 0.45, 1.3), Vector3(0, 0, -0.65)], [FORE + 1, Vector3(0.45, 0.45, 1.3), Vector3(0, 0, -0.65)], [UPPER, Vector3(0.48, 0.48, 1.2), Vector3(0, 0, -0.6)], [UPPER + 1, Vector3(0.48, 0.48, 1.2), Vector3(0, 0, -0.6)]]:
		var b := AnimatableBody3D.new()
		b.sync_to_physics = false
		b.top_level = true
		b.collision_layer = Arena.ENEMY
		b.collision_mask = 0
		b.set_meta("zombie", self)
		b.set_meta("outline", true)
		b.add_child(Arena.box_shape(s[1] * S))
		add_child(b)
		shapes.append([b, s[0], s[2]])

# The piece's node is where the piece turns, and offset is from there to the piece's middle.
func piece(i: int, name: String, offset: Vector3) -> void:
	var made: Dictionary = Giants.titan(name).duplicate()
	var joint := Node3D.new()
	body.add_child(joint)
	var m := Arena.shown(made.mesh, skin, offset)
	joint.add_child(m)
	made.merge({node = joint, mesh = m, home = body, at = Vector3.ZERO, hinge = Vector3.ZERO, mass = 10.0, bend = 0.5}, true)
	pieces[i] = made

# A place on the outside where the climber can hang: a straight piece of the edge with nothing further out.
func find_perches() -> Array:
	var all := []
	for wide: int in [2, 1, 0]:
		for way in arena.Floors.WAYS:
			var along := Vector2i(absi(way.y), absi(way.x))
			for at: Vector2i in arena.map:
				if range(-wide, wide + 1).all(func(n: int) -> bool:
						var c: Vector2i = at + along * n
						return arena.map.get(c, " ") != " " and range(1, 9).all(func(k: int) -> bool: return arena.map.get(c + way * k, " ") == " ")):
					var out := Vector3(way.x, 0, way.y)
					all.append([arena.cell_center(at.x, at.y) + out * Arena.CELL / 2 + Vector3.UP * ground, out])
		if all:
			return all
	return [[Vector3(position.x, ground, position.z), Vector3.BACK]]

func nearest_perch(to: Vector3, but: Array = []) -> Array:
	var best: Array = perches[0]
	var least := INF
	for p: Array in perches:
		var far: float = p[0].distance_to(to) + (40.0 if but and p[1] == but[1] and p[0].distance_to(but[0]) < 14 else 0.0)
		if far < least:
			least = far
			best = p
	return best

func out() -> Vector3:
	return perch[1]

# To the climber's right, as the climber looks over the edge.
func right() -> Vector3:
	return (-out()).cross(Vector3.UP)

# A place on the roof: how far in, how far to the climber's right, how high.
func spot(deep: float, aside: float, high: float) -> Vector3:
	return perch[0] - out() * deep + right() * aside + Vector3.UP * high

func deep_of(at: Vector3) -> float:
	return (at - perch[0]).dot(-out())

func aside_of(at: Vector3) -> float:
	return (at - perch[0]).dot(right())

func can_reach(at: Vector3) -> bool:
	return deep_of(at) < REACH and deep_of(at) > -1 and absf(aside_of(at)) < 10

# --- Where every part of the climber is ---

static func palm_turn(fingers: Vector3, face: Vector3) -> Quaternion:
	var z := -fingers.normalized()
	var y := (-face - z * (-face).dot(z)).normalized()
	return Basis(y.cross(z), y, z).orthonormalized().get_rotation_quaternion()

func move_hand(k: int, to: Vector3, fingers: Vector3, face: Vector3, curl: float, stiff := 24.0) -> void:
	hands[k].to = to
	hands[k].to_turn = palm_turn(fingers, face)
	hands[k].to_curl = curl
	hands[k].stiff = stiff

# Over the parapet, fingers down the inside.
func hold_on(k: int, stiff := 24.0) -> void:
	var side := k * 2 - 1.0
	move_hand(k, spot(-0.45, side * GRIP, Arena.PARAPET_H + 0.35), -out(), Vector3.DOWN, 0.75, stiff)
	hands[k].on = true

func side_of(k: int) -> float:
	return k * 2 - 1.0

# lean: 0 hanging from the edge, 1 with the climber's chest on the roof.
func hold_body(lean: float, aside := 0.0) -> void:
	trunk_to = spot(-lerpf(HANG.out, HANG.over, lean), aside, lerpf(HANG.down, HANG.up, lean) + sin(clock_of * 1.3) * 0.18)
	head_to = trunk_to - out() * lerpf(2.3, 2.9, lean) + Vector3.UP * lerpf(5.3, 3.1, lean)

# The body goes with the arm, and the head a little more.
func goes_along(by: Vector3) -> void:
	trunk_to += by
	head_to += by * 1.2

func move_all(delta: float) -> void:
	clock_of += delta
	for h in hands:
		h.step(delta)
	for i in 2:
		trunk_speed += ((trunk_to - trunk_at) * 14 - trunk_speed * 6.2) * delta / 2
		trunk_at += trunk_speed * delta / 2
		head_speed += ((head_to - head_at) * 24 - head_speed * 7.8) * delta / 2
		head_at += head_speed * delta / 2
	var up := (head_at - trunk_at).normalized()
	var ahead := -out()
	var sway := trunk_speed.dot(right()) * 0.03
	var want := Basis.looking_at((ahead - up * ahead.dot(up)).normalized(), (up + Vector3.UP * 1.2 + right() * sway).normalized())
	trunk_turn = trunk_turn.slerp(want.get_rotation_quaternion(), 1 - exp(-delta * 5))
	var eye: Vector3 = arena.player.camera.global_position if not arena.over else spot(8, 0, 1)
	var look := (eye - head_at).normalized()
	var turned := clampf(ahead.signed_angle_to(Vector3(look.x, 0, look.z).normalized(), Vector3.UP), -1.0, 1.0)
	var down := clampf(asin(clampf(look.y, -1, 1)), -0.8, 0.5)
	var b := Basis.looking_at(ahead) * Basis(Vector3.UP, turned) * Basis(Vector3.RIGHT, down + to_jaw * 0.18 + rears * 0.45) * Basis(Vector3.BACK, sin(clock_of * 0.8) * 0.08 + head_speed.dot(right()) * -0.03)
	head_turn = head_turn.slerp(b.get_rotation_quaternion(), 1 - exp(-delta * 4.5))
	jaw = lerpf(jaw, to_jaw + 0.06 * sin(clock_of * 1.7), 1 - exp(-delta * 7))
	place()

func put(i: int, turn_of: Basis, at: Vector3) -> void:
	pieces[i].node.transform = Transform3D(turn_of.scaled(Vector3.ONE * S), at)

# A part that goes from one place to another, stretched by a little if the part is too short.
func span(node: Node3D, from: Vector3, to: Vector3, up: Vector3, long: float) -> void:
	var z := (from - to).normalized()
	var x := up.cross(z)
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	node.transform = Transform3D(Basis(x * S, z.cross(x) * S, z * from.distance_to(to) / long), from)

func place() -> void:
	var chest := Basis(trunk_turn)
	put(CHEST, chest, trunk_at)
	var skull := Basis(head_turn)
	put(HEAD, skull, head_at)
	put(JAW, skull * Basis(Vector3.RIGHT, -0.12 - jaw * 0.75) * Basis(Vector3.BACK, 0.32 if chief.phase > 1 else 0.1 if chief.phase > 0 else 0.0), head_at + skull * Vector3(0, -0.26, 0.24) * S)
	span(neck, trunk_at + chest * Vector3(0, 0.42, -0.1) * S, head_at + skull * Vector3(0, -0.25, 0.2) * S, chest.z, 1.2)
	for k in 2:
		var side := side_of(k)
		var h := hands[k]
		var palm := Basis(h.turn)
		put(PALM + k, palm, h.at)
		var wrist := h.at + palm.z * 0.3 * S
		var shoulder := trunk_at + chest * Vector3(side * 0.72, 0.36, 0) * S
		var way := wrist - shoulder
		var far := clampf(way.length(), 0.6, LONG[0] + LONG[1] - 0.05)
		way = way.normalized()
		var hint := chest.x * side * 1.0 + Vector3.UP * 0.55 + chest.z * 0.5
		hint = (hint - way * hint.dot(way)).normalized()
		var c := clampf((LONG[0] * LONG[0] + far * far - LONG[1] * LONG[1]) / (2 * LONG[0] * far), -1, 1)
		var elbow: Vector3 = shoulder + (way * c + hint * sqrt(1 - c * c)) * LONG[0]
		span(pieces[UPPER + k].node, shoulder, elbow, hint, 1.2)
		span(pieces[FORE + k].node, elbow, wrist, hint, 1.3)
		for n in 5:
			var i := DIGITS + k * 10 + n * 2
			var thumb := n == 4
			var bent := h.curl * (0.95 if not thumb else 0.6) + 0.06 * sin(clock_of * 2.1 + n * 1.3 + k)
			var spread := (1.5 - n) * 0.2 * (1.5 - h.curl) if not thumb else side * 0.75
			var root_at := Vector3((n - 1.5) * 0.165, 0.0, -0.27 + 0.035 * absf(n - 1.4)) if not thumb else Vector3(-side * 0.29, -0.03, 0.1)
			if thumb:
				spread = side * 0.8
			var first := palm * Basis(Vector3.UP, spread) * Basis(Vector3.RIGHT, -bent)
			var from := h.at + palm * root_at * S
			put(i, first, from)
			put(i + 1, first * Basis(Vector3.RIGHT, -bent * 0.95 - 0.15), from - first.z * 0.42 * S)
	var hips := trunk_at + chest * Vector3(0, -0.78, 0.05) * S
	put(LEGS, chest, hips)
	for k in 2: # the climber's feet find something to stand on
		var side := side_of(k)
		var kick := sin(clock_of * (1.1 if falling == Vector3.ZERO else 9.0) + k * 2.6) * (0.12 if falling == Vector3.ZERO else 0.7)
		var thigh := chest * Basis(Vector3.RIGHT, -PI / 2 + 0.75 + kick) * Basis(Vector3.UP, -side * 0.3)
		var from := hips + chest * Vector3(side * 0.34, -0.45, 0) * S
		put(LEGS + 1 + k, thigh, from)
		put(LEGS + 3 + k, chest * Basis(Vector3.RIGHT, -PI / 2 - 0.35 + kick * 0.6), from - thigh.z * 1.18 * S)
	for s: Array in shapes:
		var on: Node3D = pieces[s[1]].node
		s[0].global_transform = Transform3D(on.transform.basis.orthonormalized(), on.transform * s[2])
	antenna.follows()

# --- What friends are told ---

func tell_pose(to: PackedByteArray, at: int) -> void:
	var low := Vector3.UP * ground
	Mate.put_place(to, at, trunk_at - low)
	Mate.put_turn(to, at + 6, trunk_turn)
	Mate.put_place(to, at + 12, head_at - low)
	Mate.put_turn(to, at + 18, head_turn)
	to[at + 24] = clampi(roundi(jaw * 200), 0, 255)
	to[at + 25] = int(falling != Vector3.ZERO) | antenna.stage << 1 | mini(antenna.rounds, 31) << 3
	for k in 2:
		var i := at + 26 + k * 13
		Mate.put_place(to, i, hands[k].at - low)
		Mate.put_turn(to, i + 6, hands[k].turn)
		to[i + 12] = clampi(roundi(hands[k].curl * 120), 0, 255)

func pose_of(from: PackedByteArray, at: int) -> Array:
	var low := Vector3.UP * ground
	var all := [Mate.place(from, at) + low, Mate.turn_of(from, at + 6), Mate.place(from, at + 12) + low, Mate.turn_of(from, at + 18), from[at + 24] / 200.0, from[at + 25] & 1]
	for k in 2:
		var i := at + 26 + k * 13
		all.append_array([Mate.place(from, i) + low, Mate.turn_of(from, i + 6), from[i + 12] / 120.0])
	return all + [from[at + 25] >> 1 & 3, from[at + 25] >> 3]

func pose_now() -> Array:
	return [trunk_at, trunk_turn, head_at, head_turn, jaw, 0, hands[0].at, hands[0].turn, hands[0].curl, hands[1].at, hands[1].turn, hands[1].curl, antenna.stage, antenna.rounds]

func show_pose(a: Array, b: Array, much: float) -> void:
	var delta := get_process_delta_time()
	chief.step(delta)
	clock_of += delta
	if a[0].distance_to(b[0]) > 12:
		a = b
	trunk_at = a[0].lerp(b[0], much)
	trunk_turn = a[1].slerp(b[1], much)
	head_at = a[2].lerp(b[2], much)
	head_turn = a[3].slerp(b[3], much)
	jaw = lerpf(a[4], b[4], much)
	falling = Vector3.DOWN if b[5] else Vector3.ZERO
	antenna.set_stage(b[12]) # for a friend who comes later,
	antenna.rounds = maxi(antenna.rounds, b[13]) # and may have to move the Climber from then on
	for k in 2:
		hands[k].at = a[6 + k * 3].lerp(b[6 + k * 3], much)
		hands[k].turn = a[7 + k * 3].slerp(b[7 + k * 3], much)
		hands[k].curl = lerpf(a[8 + k * 3], b[8 + k * 3], much)
	flinch = 0
	place()
	keep_clear()

func calm() -> bool:
	return act == "hangs" and health > 0

func disturbed() -> bool:
	return false

# A friend's machine is only told where the climber's body is, and the stones, the antenna and the dead climber have to fall the right way there, too.
func knows_perch() -> void:
	if not lives_here():
		perch = nearest_perch(trunk_at)

func taken_over() -> void:
	perch = nearest_perch(trunk_at)
	for k in 2:
		hands[k].to = hands[k].at
		hands[k].speed = Vector3.ZERO
	begin("hangs")
	rest = 1.0

# --- What you aim at ---

# The climber's part that is nearest to the player and over the edge.
func aim_spot() -> void:
	var best := head_at
	var least := INF if head_at.y < ground + 0.6 else head_at.distance_to(arena.player.position) + 2
	for h in hands:
		if h.at.y > ground - 0.2 and h.at.distance_to(arena.player.position) < least and deep_of(h.at) > -1.5:
			least = h.at.distance_to(arena.player.position)
			best = h.at
	position = best + Vector3.DOWN * 1.1

func middle() -> Vector3:
	return position + Vector3.UP * 1.1

func parts_there() -> Array:
	return [[PALM, hands[0].at], [PALM + 1, hands[1].at], [HEAD, head_at]]

func nearest_part(to: Vector3) -> Array:
	var all := parts_there()
	if antenna.works():
		all.append([ANTENNA, antenna.global_position + antenna.global_basis.y * 0.5])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[1].distance_squared_to(to) < b[1].distance_squared_to(to))
	return all[0]

func nearest_to(from: Vector3) -> Vector3:
	var at: Vector3 = nearest_part(from + Vector3.UP)[1]
	return at + (from + Vector3.UP - at).limit_length(1.5) + Vector3.DOWN

# --- Every step ---

func begin(what: String, from := 0.0) -> void:
	if antenna.loaded and lives_here(): # whatever has come between, the lightning is over
		does("fizzles", antenna.tip())
	act = what
	t = from
	rears = 0.0
	drop_shade()

func now(before: float, when: float) -> bool:
	return before < when and t >= when

func _physics_process(delta: float) -> void:
	chief.step(delta)
	if frozen > 0: # the climber stops, and any part the player hits breaks out of the ice
		frozen -= delta
		if frozen <= 0:
			tint()
		if antenna.loaded:
			begin("hangs")
		return
	slow = maxf(slow - delta, 0)
	var pace := delta * (0.6 if slow > 0 else 1.0)
	var before := t
	t += pace
	here_for += delta
	sees = true
	rising = 1.0 if act in ["travels", "falls", "dies"] or act == "comes" and t < COMES.head else 0.0
	match act:
		"comes": comes(before)
		"hangs": hangs(pace)
		"slap": slap(before)
		"sweep": sweep(before, pace)
		"grab": grab_you(before)
		"toss": toss_lumps(before)
		"feed": feed(before)
		"storm": storm(before)
		"reels": reels(before)
		"leaves": leaves(before)
		"travels": travels(before)
		"rises": rises(before)
		"dangles": dangles(before)
		"falls", "dies": fall_down(before, delta)
	if act not in ["falls", "dies"]:
		move_all(pace)
	keep_clear()
	aim_spot()
	groan -= delta
	if groan <= 0 and act == "hangs":
		groan = randf_range(4, 8)
		arena.play("abyss", head_at, 0.79, -2)

# You can't stand where a hand is.
func keep_clear() -> void:
	var me = arena.player
	if has_you or me.dragged:
		return
	for h in hands:
		var off: Vector3 = me.position + Vector3.UP * 0.9 - h.at
		if absf(off.y) < 1.2 and Vector2(off.x, off.z).length() < 1.35:
			var away := Vector3(off.x, 0, off.z).normalized()
			me.velocity += away * 1.6

# --- How the climber comes ---

func hide_below() -> void:
	trunk_at = spot(-6, 0, -17)
	trunk_to = trunk_at
	head_at = trunk_at + Vector3.UP * 4
	head_to = head_at
	trunk_turn = Basis.looking_at(-out()).get_rotation_quaternion()
	head_turn = trunk_turn
	for k in 2:
		var h := hands[k]
		h.at = spot(-3, side_of(k) * GRIP, -11)
		h.to = h.at
		h.speed = Vector3.ZERO
		h.to_turn = palm_turn(-out(), Vector3.DOWN)
		h.turn = h.to_turn
		h.to_curl = 0.5
		h.on = false
		h.worn = 0

# Something heavy comes up the outside of the building. The player hears where, and the steps are getting faster.
func comes(before: float) -> void:
	for i in COMES.steps.size():
		if now(before, COMES.steps[i]):
			does("step", spot(-1.5, (i % 2 * 2 - 1) * 3.0, -14 + i * 2.2), out(), i / 5.0)
	for n in 2: # over the edge, and the hand feels for a hold
		var k := 1 - n
		var when: float = [COMES.first, COMES.second][n]
		if t > when - 0.7 and t < when:
			move_hand(k, spot(-0.7, side_of(k) * GRIP, 4.2), -out(), Vector3.DOWN, 0.1, 60)
		elif t >= when:
			hold_on(k, 90 if t < when + 0.3 else 30)
		if now(before, when + 0.12):
			does("holds", spot(0, side_of(k) * GRIP, Arena.PARAPET_H), out(), 1.0)
	hold_body(0.0)
	if t < COMES.head:
		trunk_to += Vector3.DOWN * lerpf(11, 5.5, smoothstep(COMES.first, COMES.head, t))
		head_to = trunk_to + Vector3.UP * 4 - out()
	elif t < COMES.roars: # slowly, first only the climber's eyes
		var u := smoothstep(COMES.head, COMES.roars, t)
		trunk_to += Vector3.DOWN * lerpf(4.3, 0, u)
		head_to += Vector3.DOWN * lerpf(3.6, 0, u)
	to_jaw = 1.0 if t > COMES.roars and t < COMES.roars + 0.8 else 0.0
	if now(before, COMES.roars):
		does("howls", head_at, -out(), 1.0)
	if t >= COMES.over:
		begin("hangs")
		here_for = 0
		rest = 0.5

# --- Hanging there ---

func hangs(delta: float) -> void:
	var me: Vector3 = arena.player.position
	hold_body(0.0 if chief.phase < 2 else 0.35, clampf(aside_of(me) * 0.12, -1.2, 1.2))
	for k in 2:
		hold_on(k)
	to_jaw = 0.0
	rest -= delta
	far_off = far_off + delta if not can_reach(me) else 0.0
	if rest > 0 or arena.over:
		return
	if arena.player.fall.spared(): # the climber lets the player get up
		rest = 0.3
		return
	if here_for > PATIENCE or far_off > 2.5 and randf() < 0.6:
		begin("leaves")
		return
	k_now = int(aside_of(me) > 0) if randf() < 0.8 else randi() % 2
	var what := "storm" if wants_storm() else choose(me)
	last_act = what
	again = chief.phase if what == "slap" else 0
	begin(what)

# The first time as soon as the climber is down to half, so the player learns what the antenna is for. From anywhere on the edge, and wherever the player is.
func wants_storm() -> bool:
	return antenna.works() and health < max_health * Antenna.BELOW and last_act != "storm" and head_at.distance_to(arena.player.position) < Antenna.FAR and not chief.helpless() and (antenna.rounds == 0 or last_act == "asked" or randf() < STORM.often)

# For the console: with the antenna in the head already, and lightning next.
func draws_lightning() -> void:
	if act == "comes":
		hide_below()
		begin("rises")
	health = mini(health, int(max_health * Antenna.BELOW) - 1)
	chief.age = 0.0 # without the fall
	rest = 0.0
	last_act = "asked"
	if act == "hangs":
		begin("storm")

func choose(me: Vector3) -> String:
	if not can_reach(me):
		return "toss" if randf() < 0.7 or arena.alive > 9 else "feed"
	var all := ["slap", "slap", "grab"] if not walled(me) else ["toss"]
	if arena.alive < 7:
		all.append("feed")
	if chief.phase > 0:
		all.append_array(["sweep", "toss"])
	if chief.phase > 1:
		all.append("sweep")
	return all.pick_random()

# Next to a wall the climber's hand can't get at the player from above.
func walled(at: Vector3) -> bool:
	return range(8).any(func(n: int) -> bool:
		var by := at + Vector3.FORWARD.rotated(Vector3.UP, n * TAU / 8) * 1.2
		return arena.map.get(Arena.cell_at(by), " ") == "#")

func done() -> void:
	begin("hangs")
	rest = RESTS[chief.phase] * randf_range(0.8, 1.2)
	hands[k_now].on = true

func lean_for(deep: float) -> float:
	return clampf((deep - 3.5) / 8.0, 0, 1)

func other() -> int:
	return 1 - k_now

# On a curve from one place to another.
static func arc(a: Vector3, over: Vector3, b: Vector3, u: float) -> Vector3:
	return a.lerp(over, u).lerp(over.lerp(b, u), u)

# Up and back over the shoulder, and down with the whole weight of arm and body. The roof gets dark under the hand.
func slap(before: float) -> void:
	var me = arena.player
	var follows: float = SLAP.follows[chief.phase]
	var lies: float = SLAP.lies[chief.phase]
	hold_on(other())
	hands[k_now].on = false
	if t < follows - 0.2:
		goal = me.position + me.velocity * Vector3(1, 0, 1) * 0.2
		goal = spot(clampf(deep_of(goal), 1.5, REACH), clampf(aside_of(goal), -9, 9), 0)
		if walled(goal): # the hand stops on top of the wall
			goal += Vector3.UP * Arena.WALL_H
	hold_body(lean_for(deep_of(goal)), aside_of(goal) * 0.35)
	if now(before, 0.15):
		show_shade(goal, follows - 0.15)
	if is_instance_valid(shade):
		shade.position = Vector3(goal.x, ground + 0.04, goal.z)
	var lands: float = follows + SLAP.falls
	var side := side_of(k_now)
	var top := goal + Vector3.UP * SLAP.high + out() * 3.2 + right() * side * 1.4 # up, and back over the climber's shoulder
	if t < lands - SLAP.whips: # the fingers come off the edge last, then the hand hangs up there and trembles, and the body goes back with the arm
		var up := smoothstep(0, 0.4, t)
		move_hand(k_now, hands[k_now].at.lerp(top, 0.35 + 0.65 * up) + Vector3(randfn(0, 0.05), randfn(0, 0.05), 0) * up, (Vector3.UP + out() * 0.35).lerp(-out() + Vector3.UP * 0.2, 1 - up), (-out() + Vector3.DOWN * 0.3).lerp(Vector3.DOWN, 1 - up), lerpf(0.5, -0.12, up), 42)
		goes_along((out() * 1.1 + right() * side * 0.7 + Vector3.UP * 0.5) * up)
		rears = 0.5 * up
		to_jaw = 0.7 * smoothstep(0.5, 1.0, t / (lands - SLAP.whips))
		return
	if t < lands: # body first, then the arm, and the wrist last: slow at first, and all of the speed at the end
		var u := clampf((t - lands + SLAP.whips) / SLAP.whips, 0, 1)
		var h := hands[k_now]
		if now(before, lands - SLAP.whips):
			from = h.at
			trunk_speed += -out() * 7 + Vector3.DOWN * 5
			head_speed += -out() * 6 + Vector3.DOWN * 4
			arena.play_for_all("arm_wind", h.at)
		var was := h.at
		var s := pow(u, 2.3)
		h.at = arc(from, from.lerp(goal, 0.4) + Vector3.UP * 2.4 - out() * 1.8, goal + Vector3.UP * 0.42, s)
		h.speed = (h.at - was) / maxf(t - before, 0.001)
		var flat := smoothstep(0.45, 1.0, u)
		move_hand(k_now, h.at, (Vector3.UP + out() * 0.35).lerp(-out(), flat), (-out() + Vector3.DOWN * 0.3).lerp(Vector3.DOWN, flat), lerpf(-0.12, -0.2, u), 900)
		goes_along(-out() * 1.6 * u + Vector3.DOWN * 0.8 * u)
		rears = 0.5 * (1 - u)
		return
	if now(before, lands):
		drop_shade()
		hands[k_now].at = goal + Vector3.UP * 0.42
		hands[k_now].speed = Vector3.UP * 7 # the hand is heavy, and jumps all the same
		hands[k_now].turn = palm_turn(-out(), Vector3.DOWN)
		trunk_speed += Vector3.UP * 5 + out() * 2
		head_speed += Vector3.DOWN * 9
		does("slaps", goal, -out(), 9.0 if chief.phase > 0 else 0.0)
	rears = 0.0
	to_jaw = 0.0
	var lain := t - lands
	var claws := smoothstep(0.25, 0.5, lain / lies) # the fingers dig in,
	var drags := smoothstep(0.55, 1.0, lain / lies) # and the hand goes back over the stone
	move_hand(k_now, goal + Vector3.UP * (0.4 + 0.12 * claws) + out() * 1.3 * drags, -out(), Vector3.DOWN, lerpf(-0.2, 0.42, claws), 85)
	if now(before, lands + lies * 0.55):
		arena.play_for_all("finger_drag", hands[k_now].at, 1.1 / lies)
	if drags > 0 and drags < 1 and randf() < 0.35:
		grit(hands[k_now].at - out() * 1.2, out())
	if t > lands + lies:
		if again > 0 and can_reach(me.position) and not arena.over:
			again -= 1
			k_now = other() if randf() < 0.7 else k_now
			begin("slap")
		else:
			done()

# Down on one side of you, and then everything on the roof goes to the other.
func sweep(before: float, delta: float) -> void:
	var me: Vector3 = arena.player.position
	var h := hands[k_now]
	hold_on(other())
	h.on = false
	if before <= 0.0 or t < delta * 1.5:
		sweep_way = -side_of(k_now)
		goal = spot(clampf(deep_of(me), 3.0, 10.5), clampf(aside_of(me), -4, 4) - sweep_way * SWEEP.far, 0.5)
	hold_body(lean_for(deep_of(goal)), aside_of(goal) * 0.3)
	var way := right() * sweep_way
	if t < 0.45:
		move_hand(k_now, goal + Vector3.UP * 3.5 * (1 - smoothstep(0.25, 0.45, t)), -out(), Vector3.DOWN + way * 0.5, 0.2, 90)
	elif t < SWEEP.drags + 0.35:
		move_hand(k_now, goal + Vector3(randfn(0, 0.05), 0, randfn(0, 0.05)), -out(), Vector3.DOWN + way * 0.5, 0.35, 60)
		if now(before, 0.45):
			does("holds", goal, way, 1.4)
		if randf() < 0.3:
			grit(h.at, way)
	else:
		goal += way * SWEEP.fast * minf((t - SWEEP.drags - 0.35) * 4, 1) * delta * (1.0 + 0.12 * chief.phase)
		h.at = h.at.lerp(goal, 0.5)
		move_hand(k_now, goal, -out(), Vector3.DOWN + way * 0.5, 0.45, 400)
		grit(h.at, way)
		if int(before * 12) != int(t * 12):
			does("sweeps", h.at, way)
		var cell := Vector2i(floori((h.at.x + way.x) / Arena.CELL), floori((h.at.z + way.z) / Arena.CELL))
		if arena.map.get(cell, " ") == "#": # that hurt
			does("holds", h.at, way, 1.6)
			done()
			rest = 1.6
			return
		if absf(aside_of(goal)) > 9 and signf(aside_of(goal)) == sweep_way or arena.map.get(cell, " ") == " ":
			done()

func grit(at: Vector3, way: Vector3) -> void:
	var dust = arena.burst(at + way * 0.8 - Vector3.UP * 0.3 + out() * randf_range(-1.5, 1.5), Wreck.rubble_look(arena), 9, 0.16)
	dust.direction = way + Vector3.UP * 0.7
	dust.spread = 30
	dust.fastest = 8
	dust.life = 0.7

# The hand is open over the player, and shut. Then the climber has a look at the player, and the climber's mouth opens.
func grab_you(before: float) -> void:
	var me = arena.player
	hold_on(other())
	hands[k_now].on = false
	if not has_you:
		if t < GRAB.follows - 0.18:
			goal = spot(clampf(deep_of(me.position), 1.5, REACH - 0.5), clampf(aside_of(me.position), -9, 9), 0)
		hold_body(lean_for(deep_of(goal)), aside_of(goal) * 0.35)
		if t < GRAB.follows:
			move_hand(k_now, goal + Vector3.UP * lerpf(5.0, 3.3, smoothstep(0, GRAB.follows, t)), -out(), Vector3.DOWN, -0.25 + 0.1 * sin(t * 14), 45)
			return
		if t < GRAB.follows + GRAB.snaps:
			move_hand(k_now, goal + Vector3.UP * 1.25, -out(), Vector3.DOWN, 0.5, 700)
			return
		if now(before, GRAB.follows + GRAB.snaps):
			does("holds", goal, out(), 0.8)
			arena.play("handhold", goal)
			var got: bool = (me.position - goal).length() < GRAB.wide and me.dodged > me.DODGE.safe and not me.down and me.safe <= 0 and not arena.over
			if got and me.suit: # too big a mouthful, but the climber tries
				me.hurt(GRAB.bites, goal)
			elif got and me.holds.take("fist", self):
				has_you = true
				had = health
				me.shake = 1.6
				arena.play("jaw", null, 0.74)
		move_hand(k_now, goal + Vector3.UP * 1.0, -out(), Vector3.DOWN, 1.3, 120)
		if not has_you and t > GRAB.follows + 1.0:
			done()
		return
	var held_for: float = t - GRAB.follows - GRAB.snaps
	hold_body(0.45, 0)
	var up := spot(5.6, 0, 3.9) + Vector3(sin(t * 3) * 0.1, sin(t * 2.3) * 0.15, 0)
	move_hand(k_now, up, right() * -side_of(k_now), out(), 1.25, 22)
	head_to = spot(0.8, 0, 5.0) + Vector3.UP * sin(t * 2) * 0.1
	to_jaw = smoothstep(0.9, GRAB.holds, held_for)
	var palm: Vector3 = hands[k_now].at + Basis(hands[k_now].turn) * Vector3(0, -0.22, -0.2) * S
	me.dragged = ((palm + Vector3.DOWN * 0.9 - me.position) * 9).limit_length(16)
	if me.dragged.length() < 0.05:
		me.dragged = Vector3.UP * 0.05
	me.rattle(0.3 + 0.4 * to_jaw)
	if health < had - max_health * GRAB.free or me.down or arena.over or me.leech or me.suit:
		let_go()
		does("howls", head_at, -out(), 0.4)
		trunk_speed += out() * 5
		done()
		rest = 1.4
	elif held_for > GRAB.holds:
		let_go()
		head_speed += -out() * 14
		arena.play("jaw", null, 1.05, 2)
		me.hurt(GRAB.bites, head_at)
		me.velocity = -out() * 9 + Vector3.UP * 2
		done()

func let_go() -> void:
	has_you = false
	to_jaw = 0
	arena.player.holds.end("fist")

# A length of the parapet, torn off, broken in the climber's fist, and thrown.
func toss_lumps(before: float) -> void:
	var me = arena.player
	hold_on(other())
	hands[k_now].on = false
	var side := side_of(k_now)
	var wall := spot(-0.4, side * 6.2, 1.2)
	var h := hands[k_now]
	hold_body(0.25, side * 0.8)
	if now(before, 0.26):
		arena.play_for_all("wall_tug", wall)
	if now(before, TOSS.tears - 0.18):
		arena.play_for_all("wall_tug", wall, 0.79, 2)
	if t < TOSS.tears: # the fist shuts, and the whole body pulls, twice, until the stone gives
		var pull := pow(maxf(sin((t - 0.26) / (TOSS.tears - 0.26) * TAU), 0), 0.6) if t > 0.26 else 0.0
		move_hand(k_now, wall + (Vector3.UP * 0.35 + out() * 0.55) * pull, -out(), Vector3.DOWN, 0.2 + 0.7 * smoothstep(0.1, 0.26, t), 120)
		goes_along((out() * 0.9 - right() * side * 1.2 + Vector3.UP * 0.4) * pull)
		rears = 0.35 * pull
		if pull > 0.8 and randf() < 0.5:
			grit(wall, Vector3.UP)
	elif t < TOSS.whips: # low and far out with the lump, then up behind the shoulder, and the body turns away
		var u := smoothstep(0, 1, (t - TOSS.tears) / (TOSS.whips - TOSS.tears))
		var to := arc(wall + Vector3.UP * 1.5, spot(-5.2, side * 7.4, 1.0), spot(-2.6, side * 4.6, 8.2), u)
		move_hand(k_now, to, (Vector3.UP * 0.4 + out()).lerp(Vector3.UP + out() * 0.7, u), (Vector3.UP).lerp(-out() + Vector3.UP * 0.5, u), 0.8, 75)
		goes_along((out() * 1.3 + right() * side * 1.3 + Vector3.DOWN * 0.3) * u)
		rears = 0.45 * u
		to_jaw = 0.8 * u
	elif t < TOSS.whips + TOSS.swings: # body first, then the arm: over the head, down, and across
		var u := (t - TOSS.whips) / TOSS.swings
		if now(before, TOSS.whips):
			from = h.at
			trunk_speed += -out() * 8 - right() * side * 3
			head_speed += -out() * 7 + Vector3.DOWN * 3
		var was := h.at
		h.at = arc(from, spot(3.6, side * 3.4, 9.4), spot(5.6, side * -0.6, 1.4), pow(u, 1.5))
		h.speed = (h.at - was) / maxf(t - before, 0.001)
		move_hand(k_now, h.at, (Vector3.UP + out() * 0.7).lerp(-out() + Vector3.DOWN * 0.5, smoothstep(0.2, 0.9, u)), (-out() + Vector3.UP * 0.5).lerp(Vector3.DOWN, smoothstep(0.2, 0.9, u)), lerpf(0.8, -0.15, smoothstep(0.35, 0.55, u)), 900)
		goes_along((-out() * 1.8 - right() * side * 1.4 + Vector3.DOWN * 0.6) * u)
		rears = 0.0
	else: # the arm swings through, and the climber hangs there for a moment and gets the breath back
		move_hand(k_now, spot(2.2, side * -0.4, 1.0 + 0.12 * sin(t * 5)), -out() + Vector3.DOWN * 0.4, Vector3.DOWN, 0.35, 26)
		goes_along((-out() * 0.8 - right() * side * 0.8) * (1 - smoothstep(TOSS.over - 0.5, TOSS.over, t)))
		to_jaw = 0.25
	if now(before, TOSS.tears):
		does("tears", wall, right() * side, k_now)
		h.speed += Vector3.UP * 16 + out() * 12 # the stone comes loose all at once
		trunk_speed += out() * 6
	if now(before, TOSS.lets_go):
		var to: Vector3 = me.position + (me.velocity * Vector3(1, 0, 1) * 0.6).limit_length(4)
		does("throws", hands[k_now].at, Vector3(to.x, ground, to.z), 3.0 + chief.phase)
	if t > TOSS.over:
		done()

# Zombies that hang on the wall down there.
func feed(before: float) -> void:
	hold_on(other())
	hands[k_now].on = false
	var side := side_of(k_now)
	hold_body(0.15, -side * 0.5)
	if t < FEED.down:
		move_hand(k_now, spot(-2.6, side * 4.5, -7), Vector3.DOWN, -out(), 0.9, 45)
	elif t < FEED.opens:
		move_hand(k_now, spot(5.5 if t > FEED.up else 0.5, side * 3.5, 6.0), -out(), Vector3.UP if t < FEED.up else Vector3.UP * 0.4 - out(), 0.75, 26)
	else:
		move_hand(k_now, spot(6.5, side * 3.5, 4.8), -out(), Vector3.DOWN, 0.0, 40)
	if now(before, FEED.down):
		for i in 2 + chief.phase:
			var e: Node3D = arena.make_enemy(["walker", "runner", "walker", "spitter"][i])
			e.position = hands[k_now].at
			arena.game.add_child(e)
			arena.alive += 1
			e.unearth()
			if arena.coop:
				arena.coop.born(e, arena.coop.net.me, -1)
			e.grab(e.position)
			for b in e.parts: # nothing on the way up may hold the zombies back
				b.collision_mask = 0
			handful.append(e)
		arena.play_for_all("scream", hands[k_now].at, 0.9, 4)
	var palm := Transform3D(Basis(hands[k_now].turn), hands[k_now].at)
	for i in handful.size():
		var one: Variant = handful[i] # the enemy may be gone by now, and a typed name doesn't take what is gone
		if not is_instance_valid(one) or one.health <= 0 or not one.parts:
			continue
		var e: Node3D = one
		if t < FEED.opens:
			var at := palm * (Vector3((i % 2 - 0.5) * 1.1, -0.9, -0.6 - i * 0.5))
			e.held = 0.5
			e.held_at = at
			e.orbit = Vector3.ZERO
			e.parts[0].linear_velocity = ((at - e.parts[0].position) * 14).limit_length(24)
	if now(before, FEED.opens):
		var all := handful.duplicate()
		drop_handful()
		for e: Variant in all:
			if is_instance_valid(e) and e.parts:
				e.shove(-out() * randf_range(1, 5) + right() * randfn(0, 2))
	if t > FEED.over:
		done()

# Up on both hands, the head thrown back, and the antenna fills with current. Then the marks light up, and a second later the lightning comes down on all of
# the marks (antenna.gd).
func storm(before: float) -> void:
	for k in 2:
		hold_on(k)
	var u := smoothstep(0, STORM.marks, t) if t < STORM.strikes else 0.0
	hold_body(0.12 * u, clampf(aside_of(arena.player.position) * 0.12, -1.2, 1.2))
	trunk_to += Vector3.UP * 1.0 * u
	head_to += Vector3.UP * 1.3 * u + out() * 0.9 * u
	trunk_to += Vector3(randfn(0, 0.05), randfn(0, 0.05), randfn(0, 0.05)) * u
	rears = u
	to_jaw = 0.35 + 0.65 * u
	if now(before, 0.02):
		does("loads", antenna.tip(), Vector3.ZERO, STORM.strikes)
		arena.play_for_all("abyss", head_at, 1.15, 3)
	if now(before, STORM.marks):
		var all: Array = antenna.plan(Antenna.MARKS[chief.phase]) if not chief.helpless() else []
		if not all:
			done()
			return
		for at: Vector3 in all:
			does("marks", at)
	if now(before, STORM.strikes):
		does("strikes", antenna.tip())
		head_speed += -out() * 13 + Vector3.DOWN * 5
	if t > STORM.over:
		done()

# The antenna has just been torn out of the skull. The climber holds on, and feels every shot.
func reels(_before: float) -> void:
	for k in 2:
		hold_on(k)
	var fades := exp(-t * 0.8)
	hold_body(0.1, sin(t * 5) * 1.6 * fades)
	head_to += right() * sin(t * 7) * 1.8 * fades + Vector3.UP * sin(t * 11) * 0.5 * fades
	to_jaw = 0.6 + 0.4 * sin(t * 13)
	if t > REELS:
		chief.open = 1.0
		done()

func drop_handful() -> void:
	for e: Variant in handful:
		if is_instance_valid(e) and e.parts:
			e.held = 0
			e.ground = ground # until now `ground` was how far down the zombie came from
			for b in e.parts:
				b.collision_mask = Arena.WORLD
	handful.clear()

# --- Round the tower ---

func leaves(before: float) -> void:
	if t < 0.5:
		hold_body(0.0)
		trunk_to += Vector3.DOWN * 3
		head_to += Vector3.DOWN * 4
		return
	for k in 2:
		hands[k].on = false
		if t > 0.5 + k * 0.25:
			move_hand(k, spot(-3, side_of(k) * GRIP, -11), -out(), Vector3.DOWN, 0.5, 40)
	trunk_to = spot(-6, 0, -15)
	head_to = trunk_to + Vector3.UP * 4
	if now(before, 0.55):
		does("step", spot(-1.5, 0, -4), out(), 0.6)
	if t > 1.3:
		travel()

# Out of sight. The player hears the climber go round, and dust falls from the edge where the climber is.
func travel() -> void:
	var from: Array = perch
	perch = nearest_perch(arena.player.position, from)
	goal = from[0]
	begin("travels")
	hide_below()

func travels(before: float) -> void:
	var far: float = goal.distance_to(perch[0])
	var time := clampf(far / 16, 1.2, 2.6)
	var u := clampf(t / time, 0, 1)
	hide_below()
	if int(before * 3.4) != int(t * 3.4):
		does("step", goal.lerp(perch[0], u) + Vector3.UP * lerpf(-12, -6, u), out(), u)
	if t > time:
		begin("rises")

func rises(before: float) -> void:
	for n in 2:
		var k := n if aside_of(arena.player.position) < 0 else 1 - n
		var when := 0.75 + n * 0.5
		if t < when:
			move_hand(k, spot(-0.7, side_of(k) * GRIP, 3.6 if t > when - 0.5 else -4.0), -out(), Vector3.DOWN, 0.1, 60)
		else:
			hold_on(k, 90 if t < when + 0.3 else 30)
		if now(before, when + 0.1):
			does("holds", spot(0, side_of(k) * GRIP, Arena.PARAPET_H), out(), 1.0)
	hold_body(0.0)
	trunk_to += Vector3.DOWN * lerpf(8, 0, smoothstep(0.6, 1.9, t))
	head_to += Vector3.DOWN * lerpf(9, 0, smoothstep(1.0, 2.0, t))
	if t > 2.2:
		begin("hangs")
		here_for = 0
		far_off = 0
		rest = 0.3

# --- Letting go ---

# k: the hand that has had enough.
func lets_go(k: int) -> void:
	if act in ["falls", "dies", "comes", "travels", "rises"]:
		return
	let_go()
	drop_handful()
	does("slips", hands[k].at, out(), k)
	if act == "dangles" or not hands[1 - k].on and hands[1 - k].worn > HOLDS * 0.8:
		fell_in = chief.phase
		begin("falls")
		return
	k_now = k
	hands[k].on = false
	begin("dangles")
	chief.open = 1.35
	hands[1 - k].worn = maxf(hands[1 - k].worn, HOLDS * 0.35) # that one alone doesn't hold as long

# By one hand, with the whole street underneath.
func dangles(before: float) -> void:
	var k := other()
	hold_on(k)
	hands[k].to += Vector3(randfn(0, 0.03), randfn(0, 0.03), randfn(0, 0.03))
	var swing := sin(t * 2.4) * 2.2 * exp(-t * 0.25)
	trunk_to = spot(-3.6, side_of(k) * 2.3 + swing, -5.2)
	head_to = spot(-1.6, side_of(k) * 1.8 + swing * 0.7, 0.9)
	to_jaw = 0.5 + 0.4 * sin(t * 5)
	if t < DANGLES - 0.6:
		move_hand(k_now, trunk_at + right() * side_of(k_now) * 5 + Vector3.DOWN * (4 - 2 * sin(t * 3.1)) + out() * 1.5, (Vector3.DOWN + right() * side_of(k_now) * 0.6).normalized(), -out(), 0.3, 12)
	else:
		hold_on(k_now, 60)
	if int(before * 1.6) != int(t * 1.6):
		does("step", hands[k].at, out(), 0.2)
	if t > DANGLES: # up again
		does("holds", spot(0, side_of(k_now) * GRIP, Arena.PARAPET_H), out(), 1.3)
		hands[k_now].worn = 0
		hands[k].worn = maxf(hands[k].worn - HOLDS * 0.5, 0)
		chief.open = 1.0
		done()

func fall_down(before: float, delta: float) -> void:
	if before <= delta * 1.5 and falling == Vector3.ZERO:
		falling = out() * (5.0 if act == "falls" else 11.0) + Vector3.UP * 1.0
		chief.open = 1.0
		let_go()
		drop_handful()
		drop_shade()
		does("lets_go", head_at, out(), float(act == "dies"))
	falling += Vector3.DOWN * 13 * delta
	falling.x *= 1 - 0.15 * delta
	falling.z *= 1 - 0.15 * delta
	trunk_at += falling * delta
	if act == "dies" and -deep_of(trunk_at) > ACROSS and falling.dot(out()) > 0: # against the tower on the other side of the street
		falling -= out() * falling.dot(out()) * 1.25
		does("crashes", trunk_at + out() * 3, -out())
	var spins := Quaternion(right(), -0.75 * delta * minf(t, 1.5))
	trunk_turn = spins * trunk_turn
	var chest := Basis(trunk_turn)
	head_at = head_at.lerp(trunk_at + chest * Vector3(0, 4.0, -1.2), 1 - exp(-delta * 7))
	head_turn = head_turn.slerp((chest * Basis(Vector3.RIGHT, 0.5 + sin(t * 5) * 0.2)).get_rotation_quaternion(), 1 - exp(-delta * 5))
	jaw = lerpf(jaw, 1.0, 0.1)
	clock_of += delta
	for k in 2: # grabbing at nothing
		var h := hands[k]
		var to := trunk_at + chest * Vector3(side_of(k) * (5 + sin(t * 7 + k) * 1.5), 5 + sin(t * 9 + k * 2) * 2.5, -2.5)
		h.at = h.at.lerp(to, 1 - exp(-delta * 6)) + falling * delta * 0.5
		h.turn = h.turn.slerp((chest * Basis(Vector3.RIGHT, 1.0 + sin(t * 8 + k))).get_rotation_quaternion(), 0.1)
		h.curl = lerpf(h.curl, 0.3 + 0.4 * sin(t * 11 + k), 0.2)
	place()
	if act == "dies":
		if t > 1.6 and is_in_group("bowing") and trunk_at.y < ground - 45:
			remove_from_group("bowing")
		if trunk_at.y < arena.city.STREET + 3:
			lands_down_there()
		return
	if trunk_at.y < ground - CATCHES:
		does("crashes", trunk_at, out())
		falling = Vector3.ZERO
		var next: int = max_health * (2 - fell_in) / 3
		if next <= 0: # there's nothing left to catch the climber
			hurt(Boss.FINAL)
			return
		if health > next: # the fall costs the climber this much health
			health = next
			chief.step(0)
		travel()
		t = -1.8 # the climber takes a moment

var fell_in := 0 # the phase the climber was in when the climber began to fall

func lands_down_there() -> void:
	arena.play("street", null, 0.85)
	arena.player.rattle(0.9)
	for k in 6: # the player can see the dust from up there
		var dust = arena.burst(trunk_at + Vector3(randfn(0, 6), 2, randfn(0, 6)), Color("6a5a48"), 40, 2.4)
		dust.direction = Vector3.UP
		dust.spread = 75
		dust.fastest = 26
		dust.damping = 9
		dust.gravity = -1.0
		dust.life = 3.2
		dust.shrinks = true
	queue_free()

# --- The climber's phases ---

func changes(phase: int, fresh: bool) -> void:
	for n in 2: # fingers the climber has left somewhere
		lose_finger((phase + n) % 2, [1, 3, 0, 2][(phase * 2 + n) % 4], fresh)
	if phase == 1:
		antenna.grows()
	else:
		pieces[CHEST].mesh.add_child(Bodies.prop("girders", Giants.girders()))
	if gone_eye < 0:
		gone_eye = 1
		eyes[1].hide()
	Wounds.maims(self, HEAD, phase, fresh, 7)
	Wounds.maims(self, JAW, phase, fresh, 2)
	Gore.carve(pieces[CHEST], Vector3(0.4, 0.1, -0.4) if phase == 1 else Vector3(-0.45, -0.1, -0.4), 0.3)
	pieces[CHEST].erase("torn")
	Wounds.redraw(self, CHEST)
	for e in eyes:
		e.material_override = Arena.glow(Color("ff7a2a") if phase == 1 else Color("ff2412"), 4)
	if fresh or not lives_here():
		return
	if act not in ["falls", "dies", "travels"]: # the climber was hurt too badly to hold on, and has paid for the fall already
		fell_in = phase - 1
		begin("falls")

func lose_finger(k: int, n: int, quietly := false) -> void:
	for i: int in [DIGITS + k * 10 + n * 2, DIGITS + k * 10 + n * 2 + 1]:
		var p := pieces[i]
		if p.has("gone"):
			continue
		if not quietly:
			var m := MeshInstance3D.new()
			m.mesh = p.mesh.mesh
			arena.gib_body(m, p.mesh.global_transform, m.mesh.get_aabb(), -out() * randf_range(1, 4) + Vector3.UP * randf_range(2, 5))
			arena.spray(p.mesh.global_position, Vector3.UP - out() * 0.5, 2.6)
		p.gone = true
		p.left = 0.0
		p.mesh.hide()

# --- What the player does to the climber ---

func hand_of_part(i: int) -> int:
	if i in [PALM, FORE]:
		return 0
	if i in [PALM + 1, FORE + 1]:
		return 1
	return (i - DIGITS) / 10 if i >= DIGITS and i < ANTENNA else -1

func is_arm(i: int) -> bool:
	return hand_of_part(i) >= 0

func is_head(_at: Vector3) -> bool:
	return false

func part_name(i: int) -> String:
	return {CHEST: "chest", HEAD: "head", JAW: "jaw"}.get(i, "limb")

func knock(i: int, _at: Vector3, power: int) -> void: # the climber's head goes with the shot
	if i in [HEAD, JAW]:
		head_speed = (head_speed + away() * clampf(power / 45.0, 0.3, 2.5)).limit_length(5)

func wound(i: int, at: Vector3, power: int) -> void:
	touched_part = i
	if i == ANTENNA:
		show_wound(i, at, power, Vector3.INF)
		if arena.coop and not arena.quiet:
			arena.coop.wounded(self, i, at, power)
	if pieces[i].has("gone"):
		return
	if i >= DIGITS and pieces[i].get("left", 1.0) < 0.45 and health > 0:
		does("finger", pieces[i].mesh.global_position, Vector3.ZERO, i)
		return
	super(i, at, power)

func hurt(amount: int, head := false) -> void:
	var before := health
	var part := touched_part if touched_part >= 0 else nearest_part(middle())[0] as int
	touched_part = -1
	if act in ["travels", "falls"] and amount < Boss.FINAL and not chief.sure:
		amount = maxi(amount / 4, 1)
	if part == ANTENNA and antenna.works() and amount < Boss.FINAL and not chief.sure:
		amount = antenna.takes(amount)
	super(amount, head)
	var k := hand_of_part(part)
	if k >= 0 and health > 0 and lives_here():
		wear_out(k, float(before - health) / max_health * (1.0 if part != FORE + k else 0.5))
	elif k >= 0 and health > 0 and arena.coop: # the machine that moves the climber has to know which hand was hit
		arena.coop.net.tell("deed", [tag, "worn", Vector3.ZERO, Vector3.ZERO, k + clampf(float(before - health) / max_health, 0, 0.9)])

func wear_out(k: int, much: float) -> void:
	var h := hands[k]
	h.worn += much
	var limit := HOLDS * (0.65 if act == "dangles" else 1.0)
	if h.worn >= limit and act not in ["falls", "dies", "comes", "travels", "rises"]:
		if act == "dangles" and k == k_now: # that one hangs there already
			return
		h.worn = 0
		lets_go(k)

func blasted(at: Vector3, amount: int) -> void:
	if health <= 0:
		return
	var near := nearest_part(at)
	wound(near[0], pieces[near[0]].mesh.global_transform.affine_inverse() * at, amount)
	hurt(amount)

func gash(plane: Plane, _way: Vector3) -> void:
	var near := nearest_part(plane.project(arena.player.camera.global_position - arena.player.camera.global_basis.z * 2))
	touched_part = near[0]
	var k := hand_of_part(near[0])
	if k >= 0: # through a finger, and the hand feels the cut
		if lives_here():
			wear_out(k, 0.02)
		for n in 5:
			var i := DIGITS + k * 10 + n * 2
			if not pieces[i].has("gone") and randf() < 0.35:
				does("finger", pieces[i].mesh.global_position, Vector3.ZERO, i)
				return
	wound(near[0], pieces[near[0]].mesh.to_local(plane.project(near[1])), 120)

# With the butt of a gun: whatever part of the climber is right there.
func bash(from: Vector3) -> void:
	var near := nearest_part(from + Vector3.UP)
	wound(near[0], pieces[near[0]].mesh.to_local(near[1] + (from + Vector3.UP - near[1]).limit_length(1.2)), 45)

func halve(_off: Vector3, _normal: Vector3, way: Vector3, hurts: int, _fast: float) -> void:
	gash(Plane(Vector3.UP, position), way)
	hurt(hurts)

func grab(_at: Vector3) -> void: # the gravity gun pulls at the climber's fingers
	slow = HELD_TIME
	for k in 2:
		if lives_here():
			wear_out(k, HOLDS * 0.12)

func swept(_way: Vector3) -> void:
	arena.city.kaboom.kindle(self, 5.0)
	chief.sure = true
	hurt(max_health / 3)
	chief.sure = false

func nail(_dir: Vector3, fuse: float, power: int) -> void:
	slow = 1.5
	if fuse:
		create_tween().tween_callback(func() -> void: arena.blast(middle(), fuse, power)).set_delay(1.0)

func show_wound(i: int, at: Vector3, power: int, from: Vector3) -> void:
	if i == ANTENNA:
		antenna.rings(antenna.global_transform * at)
		return
	if i >= pieces.size() or pieces[i].has("gone"):
		return
	hit_from = from
	if is_tough(i):
		scar(i, at, power)
		if lives_here():
			knock(i, at, power)
	else:
		Gore.carve(pieces[i], at, clampf(0.14 + power * 0.0011, 0.15, 0.3) * 0.6)
	pieces[i].erase("torn")
	arena.spray(pieces[i].mesh.global_transform * at, away(), clampf(0.25 + power * 0.008, 0.3, 1.5))
	Wounds.redraw(self, i)
	hit_from = null

func struck(from: Vector3, dir: Vector3) -> Dictionary:
	var found := super(from, dir)
	var at: Variant = antenna.meets(from, dir)
	if at != null and (not found or from.distance_to(antenna.global_transform * at) < from.distance_to(found.position)):
		return {piece = ANTENNA, on_piece = at, position = antenna.global_transform * at}
	return found

func die() -> void:
	if act == "dies":
		return
	knows_perch()
	health = 0
	let_go()
	drop_handful()
	drop_shade()
	remove_from_group("enemies")
	add_to_group("bowing")
	died = Engine.get_physics_frames()
	for s: Array in shapes:
		s[0].collision_layer = 0
	antenna.solid.collision_layer = 0
	position = spot(3.5, 0, 0) # the climber's drops lie on the roof
	arena.play("falls", head_at)
	Wounds.maims(self, HEAD, 3, false, 9)
	if not pieces[JAW].has("gone"): # that stays on the roof
		arena.add_gib(pieces[JAW], null, -out() * 7 + Vector3.UP * 5)
		pieces[JAW].gone = true
		pieces[JAW].left = 0.0
		pieces[JAW].mesh.hide()
	begin("dies")
	set_physics_process(true)
	arena.enemy_died(self)

func launch(_dir: Vector3, _power: float) -> void: pass
func stagger(_way: Vector3, _power: float) -> void: pass
func limp(_joined := true) -> void: pass
func shove(_speed_now: Vector3) -> void: pass
func slice(_plane: Plane, _way: Vector3) -> void: pass
func maul(_hit: Dictionary, _s: Dictionary, _dir: Vector3, _force: float) -> void: pass
func sever(_i: int, _speed_now: Vector3) -> void: pass
func lose(_i: int) -> void: pass
func blow_apart(_chance: float) -> void: pass
func usual_eyes() -> void: pass

func _exit_tree() -> void:
	let_go()
	drop_shade()

# The antenna is off (antenna.gd).
func tears_out() -> void:
	if health <= 0 or act in ["falls", "dies", "dangles"]:
		return
	if has_you:
		let_go()
	drop_handful()
	begin("reels")
	chief.open = 1.35
	does("howls", head_at, -out(), 0.5)

# --- What every player sees and feels of the climber ---

func show_shade(at: Vector3, takes: float) -> void:
	does("shades", at, Vector3.ZERO, takes)

func drop_shade() -> void:
	Arena.rid(shade)
	shade = null

func deed(what: String, at: Vector3, way: Vector3, much: float) -> void:
	var me = arena.player
	knows_perch()
	match what:
		"worn": # a friend has hurt one of the climber's hands
			if lives_here() and int(much) == 2:
				antenna.wears(much - 2)
			elif lives_here():
				wear_out(clampi(int(much), 0, 1), much - int(much))
		"loads", "marks", "strikes", "fizzles", "bends", "snaps":
			antenna.deed(what, at, much)
			if what == "snaps" and lives_here() and health > 0 and act in ["hangs", "slap", "sweep", "toss", "feed", "storm", "grab"]:
				tears_out.call_deferred()
		"step": # on the wall down there
			chief.quake(at, 0.45 + much * 0.5)
			arena.play("below", at, 0.83 + much * 0.1, much * 3)
			var over := Vector3(at.x, ground + 0.2, at.z)
			for k in 3: # dust off the edge
				var dust = arena.burst(over + way.cross(Vector3.UP) * randfn(0, 2.0) + Vector3.UP, Wreck.rubble_look(arena), 8, 0.12)
				dust.direction = Vector3.DOWN - way * 0.3
				dust.spread = 45
				dust.fastest = 2.5
				dust.life = 0.9
			if much > 0.5:
				chief.dim_lamps(0.1)
		"holds":
			chief.quake(at, 0.8 + much * 0.5)
			arena.play("handhold", at, 0.78, 2 * much)
			Wreck.dust(arena, at, 1.1 * much)
			Wreck.cracks(arena, Vector3(at.x, ground + 0.01, at.z) - way * 1.2, 1.8, 6)
		"howls":
			arena.play("abyss", at, 0.84, much * 2)
			chief.quake(at, 1.5 + much)
			chief.dim_lamps(0.7 * much)
			if much > 0.8:
				arena.hud.announce(Boss.NAMES[kind], true)
			me.velocity += way * 6 * much
			for k in 5: # the climber's breath, and what the breath carries
				var wind = arena.burst(at + way * 2 + Vector3.DOWN, Color(["5a5a48", "3a3a30", "6a1a14"][k % 3]), 26, 0.2)
				wind.direction = way + Vector3.DOWN * 0.15
				wind.spread = 24
				wind.slowest = 8
				wind.fastest = 22
				wind.damping = 9
				wind.gravity = -1
				wind.life = 1.3
				wind.shrinks = true
			for e in arena.near(at, 11):
				if not e.boss and (not arena.coop or arena.coop.mine(e)):
					e.stagger(way, 9)
		"shades":
			drop_shade()
			shade = Arena.shown(Arena.box_mesh(Vector3(1, 0.02, 1)), arena.pit)
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shade.position = at + Vector3.UP * 0.04
			shade.rotation.y = atan2(perch[1].x, perch[1].z)
			shade.scale = Vector3(0.5, 1, 0.7)
			arena.game.add_child(shade)
			shade.create_tween().tween_property(shade, "scale", Vector3(2.6, 1, 4.2), much)
			arena.play("shade", at + Vector3.UP * 5)
		"slaps":
			drop_shade()
			chief.quake(at, 2.0)
			arena.play("palm_stone", at)
			Wreck.dust(arena, at + Vector3.UP * 0.1, 2.2)
			Wreck.cracks(arena, at + Vector3.UP * 0.01, 4.0, 13)
			if much > 0:
				chief.ring(at, much, 16)
			for c in 9:
				var cell: Vector2i = arena.cell_of(at) + Vector2i(c % 3 - 1, c / 3 - 1)
				if arena.map.get(cell) == "c" and arena.cell_center(cell.x, cell.y).distance_to(at * Vector3(1, 0, 1)) < 2.4:
					arena.smash(cell, way)
			var off: Vector3 = me.position - at
			if off.length() < SLAP.wide and off.y < 2.0:
				chief.strikes(SLAP.hurts, at, (off * Vector3(1, 0, 1)).normalized() * 9 + Vector3.UP * 4, true)
			for e in arena.near(at, SLAP.wide + 0.4):
				if not e.boss and (not arena.coop or arena.coop.mine(e)): # flat
					arena.hurl(e, e.position - at, 9, Boss.FINAL if e.position.distance_to(at) < 1.6 else 150)
		"sweeps":
			chief.quake(at, 0.6)
			arena.play("sweep_hand", at)
			var off: Vector3 = me.position - at
			if absf(off.dot(way)) < 1.7 and absf(off.dot(way.cross(Vector3.UP))) < 3.0 and off.y < SWEEP.high - 0.5 and me.safe <= 0:
				if chief.strikes(SWEEP.hurts, at - way * 2, way * 12 + Vector3.UP * 4.5, true):
					arena.play("hand_slam")
			for e in arena.near(at, 2.6):
				if not e.boss and not e.thrown and (not arena.coop or arena.coop.mine(e)):
					arena.hurl(e, way + Vector3.UP * 0.1, 15)
			for c in 9:
				var cell: Vector2i = arena.cell_of(at) + Vector2i(c % 3 - 1, c / 3 - 1)
				if arena.map.get(cell) == "c" and arena.cell_center(cell.x, cell.y).distance_to(at * Vector3(1, 0, 1)) < 2.0:
					arena.smash(cell, way)
		"tears":
			Wreck.gap(arena, at, 3.0)
			arena.play("uproot", at, 0.79, 2)
			arena.play("girder", at, 0.8, 6)
			chief.quake(at, 1.3)
			var k := int(much)
			rubble = Node3D.new()
			for n in 6:
				rubble.add_child(Arena.mesh_box(Vector3(randf_range(0.16, 0.34), randf_range(0.14, 0.26), randf_range(0.2, 0.5)), Arena.matte((Wreck.rubble_look(arena) * randf_range(0.6, 1.0)).clamp()), Vector3(randfn(0, 0.14), -0.24, -0.15 + randfn(0, 0.14))))
			pieces[PALM + k].mesh.add_child(rubble)
		"throws":
			Arena.rid(rubble)
			arena.play("quarry", at, 0.78, 2)
			var from := (at - way) * Vector3(1, 0, 1)
			var aside := from.normalized().cross(Vector3.UP)
			for n in int(much):
				var to := way + aside * (n - (int(much) - 1) / 2.0) * 4.2 + from.normalized() * randf_range(-1, 1) * float(n > 0)
				if arena.is_roof(to):
					chief.boulder(at + aside * n * 0.4, Vector3(to.x, ground, to.z), TOSS.hurts, 1.15, 1.05 + n * 0.12)
		"slips":
			arena.play("slips", head_at, 0.72)
			chief.quake(at, 1.4)
			Wreck.dust(arena, at, 1.2)
			var k := int(much)
			for n: int in [0, 1, 2, 3]:
				if not pieces[DIGITS + k * 10 + n * 2].has("gone"):
					lose_finger(k, n)
					break
			for n in 4:
				arena.spray(hands[k].at, (Vector3.UP - way + Vector3(randfn(0, 0.6), 0, randfn(0, 0.6))).normalized(), 3.0)
		"finger":
			var i := int(much)
			if i >= DIGITS and i < pieces.size():
				lose_finger((i - DIGITS) / 10, (i - DIGITS) % 10 / 2)
				arena.play("finger", at)
		"lets_go":
			arena.play("falls", at, 0.84)
			chief.quake(at, 1.6)
			for k in 2:
				Wreck.gap(arena, perch[0] + right() * side_of(k) * GRIP, 2.2)
			if much > 0: # wide enough to watch the climber go
				Wreck.gap(arena, perch[0], 4.4)
		"crashes": # into something, further down
			arena.play("street", perch[0] - Vector3.UP * 8)
			arena.play("debris", null, 0.7, 2)
			chief.quake(perch[0], 1.5)
			chief.dim_lamps(0.5)
			for k in 4:
				var glass = arena.burst(at + Vector3(randfn(0, 4), randfn(0, 3), randfn(0, 4)), Color("9ab8c4") if k % 2 else Color("6a5a48"), 40, 0.7)
				glass.direction = way
				glass.spread = 80
				glass.fastest = 18
				glass.life = 2.4
		_:
			super(what, at, way, much)
