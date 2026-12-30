extends "res://game/enemy.gd"
# The wheel, the boss that flies (issue #5): a ring of people who hold on to each other, with an eye as big as a car in the middle
# and four wings made of arms. The wheel circles the tower between the skyscrapers, and the wheel's lids only open when the wheel is about to attack:
# then the eye can be hurt.
# The wheel comes flat and spinning across the roof, and there's a dark lane where the wheel will come. A wall stops the wheel, and hurts the wheel. Or the wheel hangs
# there and looks at the player, and what the wheel looks at burns: keep moving, or get something between the player and the wheel.
# At two thirds the wheel comes down on edge and rolls after the player, until the wheel topples like a coin and lies there with an open eye. Then the wheel
# tears lumps out of the floor on the way up, and the lumps are gone from the roof for good.
# At one third the ring breaks. The wheel is a snake now that winds through the air, and closes round the player: jump over the snake or
# dodge through before the coil is shut. When the wheel dies all the ring's people let go, and the sky rains people.
# Shoot a wing to pieces and the wheel can't stay up either. Like the climber the wheel is far too big for enemy.gd (`giant`): `place` works out
# where every part of the wheel is from a few numbers, and friends are told only the numbers.

const Wreck := Boss.Wreck
const Giants := Bodies.Giants
const Mate := preload("res://game/mate.gd")
const S := Giants.WHEEL
const KNOTS := 12 # people in the ring: pieces 0 and 2 to 12
const EYE := 1
const WING := 13 # to 16: what a shot at a wing hits
const LID := 17 # upper and lower
const ROUND := 4.8 # metres from the wheel's middle to the ring
const SPACE := TAU * ROUND / KNOTS
const ARM_LONG := 0.8 * S * 0.95 # from a shoulder to a grip
const FINGERS := 5 # rows of arms in a wing, and how many hold on to each other in each
const CHAIN := 3
const RINGERS := 24 # arms on the ring
const HOLDERS := 8 # and arms that hold the eye
const WINGS := 0.075 # share of the wheel's health a wing takes
const KNOT_TAKES := 0.05 # and one of the people
const COMES := {passes = 3.2, rises = 5.4, opens = 6.7, over = 7.8}
const OUT := 10.0 # metres outside of the roof
const CRUISES := 13.0
const RESTS := [2.6, 2.0, 1.2]
const DIVE := {warns = 1.35, sure = 1.0, fast = 25.0, high = 1.7, hurts = 32, most = 3.2}
const GAZE := {opens = 0.9, lasts = 4.6, fast = 4.1, hurts = 7, every = 0.22, wide = 1.1, flinches = 0.03}
const ROLL := {hangs = 1.0, falls = 0.32, lasts = 5.0, fast = 9.0, turn = 0.85, hurts = 34}
const COIN := 2.2 # seconds the wheel wobbles before the wheel lies flat
const LIES := [3.6, 3.4, 3.0]
const RISES := 2.4
const COIL := {gathers = 1.6, wide = 7.0, shuts = 2.6, hurts = 36}

var at := Vector3.ZERO # the wheel's middle, or the eye once the wheel is a snake
var going := Vector3.ZERO
var turn_now := Quaternion() # the ring lies across the z axis of this turn
var turn_to := Quaternion()
var rolled := 0.0
var rolling := 0.9 # radians a second
var form := 0.0 # 0 a ring, 1 a snake
var lids := 0.0 # how far open
var to_lids := 0.0
var bulge := 0.0 # when the wheel lies there, the eye rises out of the ring, where the player can get at the eye
var beat := 0.0 # of the wheel's wings
var beats := 5.0
var act := "comes" # circles, warns, dives, gazes, rains, falls, rolls, coin, lies, lifts, breaks, winds, coils, dies
var t := 0.0
var rest := 1.5
var bearing := 0.0 # where on the round the wheel is
var round_way := 1.0
var way := Vector3.FORWARD
var goal := Vector3.ZERO
var lane := Vector3.FORWARD # that the wheel is going to take across the roof, and a place the lane goes through
var lane_at := Vector3.ZERO
var looks_at := Vector3.ZERO # what burns
var seeks := Vector3.ZERO # and where the wheel wants to look, whatever is in between
var burns := false
var singe := 0.0
var had := 0
var wing_left := [1.0, 1.0, 1.0, 1.0]
var knot_left: Array[float] = []
var trail: Array[Vector3] = [] # where the snake's head has been
var dropped := 0
var stones: Array[Node3D] = [] # that the wheel has torn out
var touched_part := -1
var shapes: Array = []
var arms: Array[MultiMeshInstance3D] = []
var heads: Array[MultiMeshInstance3D] = []
var ray: MeshInstance3D
var lamp := OmniLight3D.new()
var shade: MeshInstance3D
var middle_of := Vector3.ZERO # of the roof
var reach_of := Vector2.ONE # half of how far the roof goes
var ending := -1.0
var seed_of := randf() * 9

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
	throat = 0.6
	collision_layer = 0
	collision_mask = 0
	hull.shape = SphereShape3D.new()
	hull.shape.radius = 1.2
	hull.position.y = 1.1
	hull.disabled = true
	add_child(hull)
	skin = Arena.flesh.duplicate()
	skin.emission = Color("ff5040")
	skin.emission_energy_multiplier = 0
	skin.albedo_color = Color(1.45, 1.4, 1.3) # nothing lights the wheel out there but the moon
	body.top_level = true
	add_child(body)
	build()
	middle_of = arena.cell_center(arena.area.get_center().x, arena.area.get_center().y) + Vector3.UP * ground
	reach_of = Vector2(arena.area.size) * Arena.CELL / 2
	rising = 1.0
	bearing = arena.player.rotation.y + PI * 0.9
	at = middle_of + Vector3(0, 12, -70).rotated(Vector3.UP, bearing)
	place()
	aim_spot()

func build() -> void:
	pieces.resize(LID + 2)
	for n in KNOTS:
		piece(knot(n), Giants.knot(n % 3))
		knot_left.append(1.0)
	piece(EYE, Giants.eyeball())
	for k in 2:
		piece(LID + k, Giants.lid(k == 0))
		pieces[LID + k].mesh.position.y = Giants.LID[0].y / 2 * (1 - k * 2)
	for i: int in [EYE, LID]:
		Scars.plan(kind, part_name(i), pieces[i].dims)
	var web := {size = Vector3(1.9, 1.5, 0.35), dims = Vector3i(19, 15, 4), solid = PackedByteArray(), paint = PackedColorArray(), root = Vector3.ZERO, stuff = 0}
	web.solid.resize(19 * 15 * 4)
	web.solid.fill(1)
	web.paint.resize(web.solid.size())
	web.full = web.solid.size()
	web.mesh = null
	for w in 4: # you see arms, but this is what a shot meets
		piece(WING + w, web)
	eyes.append(detail(pieces[EYE].mesh, Vector3(0.085, 0.6, 0.05), Arena.glow(Color("ff5a10"), 4), Vector3(0, 0, -0.537)))
	for look in 2:
		arms.append(copies(Giants.limb_mesh(false, look), (4 * FINGERS * CHAIN + RINGERS + HOLDERS) / 2))
		heads.append(copies(Giants.lit_head(look), KNOTS))
		heads[-1].material_override = null
	ray = Arena.mesh_box(Vector3(1, 1, 1), Arena.glow(Color("ff7a28"), 5))
	ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ray.hide()
	body.add_child(ray)
	lamp.light_color = Color("ff6a20")
	lamp.omni_range = 26
	lamp.light_energy = 0
	body.add_child(lamp)
	for s: Array in range(KNOTS).map(func(n: int) -> Array: return [knot(n), Vector3(0.7, 0.7, 0.95), Vector3.ZERO]) + [[EYE, Vector3(1.25, 1.25, 1.25), Vector3.ZERO]] + range(4).map(func(w: int) -> Array: return [WING + w, Vector3(1.9, 1.5, 0.4), Vector3.ZERO]):
		var b := AnimatableBody3D.new()
		b.sync_to_physics = false
		b.top_level = true
		b.collision_layer = Arena.ENEMY
		b.collision_mask = 0
		b.set_meta("zombie", self)
		b.set_meta("outline", true)
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = s[1] * S
		b.add_child(shape)
		add_child(b)
		shapes.append([b, s[0]])

# The piece each of the people in the ring is.
static func knot(n: int) -> int:
	return n if n == 0 else n + 1

static func knot_of(i: int) -> int:
	return -1 if i == EYE or i > KNOTS else i if i == 0 else i - 1

func piece(i: int, made: Dictionary) -> void:
	made = made.duplicate()
	var joint := Node3D.new()
	body.add_child(joint)
	var m := MeshInstance3D.new()
	m.mesh = made.mesh
	m.material_override = skin
	m.position = Vector3.ONE * 0.0008 * i # no two knots in one plane, or both flicker
	joint.add_child(m)
	made.merge({node = joint, mesh = m, home = body, at = Vector3.ZERO, hinge = Vector3.ZERO, mass = 10.0, bend = 0.5}, true)
	pieces[i] = made

func copies(mesh: Mesh, many: int) -> MultiMeshInstance3D:
	var m := MultiMeshInstance3D.new()
	m.multimesh = MultiMesh.new()
	m.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	m.multimesh.mesh = mesh
	m.multimesh.instance_count = many
	m.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)) # or the game waits for the graphics chip (notes/glide.md)
	m.material_override = skin
	body.add_child(m)
	return m

# --- Where every part of the wheel is ---

const NOWHERE := Transform3D(Basis.IDENTITY, Vector3(0, -1e4, 0)) # for what shots meet, when the wing is gone: neither physics nor a shot (Gore.meet) can do anything with a part without a size, and both say so again and again

func is_there(n: int) -> bool:
	return not pieces[knot(n)].has("gone")

func ring_basis() -> Basis:
	return Basis(turn_now)

# A point of the snake: this far behind the snake's head.
func behind(far: float) -> Vector3:
	if trail.size() < 2:
		return at - way * far
	var from := at
	for p in trail:
		var step := from.distance_to(p)
		if far <= step:
			return from.move_toward(p, far)
		far -= step
		from = p
	return from + (from - trail[-2]).normalized() * far if from != trail[-2] else from

func place() -> void:
	var b := ring_basis()
	var snake := smoothstep(0, 1, form)
	var knots: Array[Transform3D] = []
	for n in KNOTS:
		var a := rolled + n * TAU / KNOTS
		var out := b * Vector3(cos(a), sin(a), 0)
		var along := b * Vector3(-sin(a), cos(a), 0)
		var here := Transform3D(Basis.looking_at(along, out), at + out * ROUND)
		if snake > 0:
			var far := 3.4 + n * SPACE
			var p := behind(far)
			var q := behind(far - 0.8)
			var line := (q - p).normalized() if q.distance_to(p) > 0.01 else way
			var there := Transform3D(Basis.looking_at(line, Vector3.UP if absf(line.y) < 0.95 else Vector3.RIGHT), p + Vector3.UP * sin(beat * 0.7 - n * 0.6) * 0.25)
			here = Transform3D(Basis(here.basis.get_rotation_quaternion().slerp(there.basis.get_rotation_quaternion(), snake)), here.origin.lerp(there.origin, snake))
		knots.append(here)
		pieces[knot(n)].node.transform = Transform3D(here.basis.scaled(Vector3.ONE * S), here.origin)
	# The eye looks at you wherever the ring goes.
	var eye_basis := look_basis()
	var eye_at := at + Vector3.UP * 1.7 * smoothstep(0, 1, bulge)
	pieces[EYE].node.transform = Transform3D(eye_basis.scaled(Vector3.ONE * S), eye_at)
	for k in 2:
		var up := k == 0
		pieces[LID + k].node.transform = Transform3D((eye_basis * Basis(Vector3.RIGHT, (1.25 if up else -1.15) * lids)).scaled(Vector3.ONE * S), eye_at)
	if eyes:
		eyes[0].visible = lids > 0.05
	place_arms(b, knots, snake)
	for s: Array in shapes:
		var on: Transform3D = pieces[s[1]].node.transform
		s[0].global_transform = Transform3D(on.basis.orthonormalized(), on.origin)
	lamp.position = eye_at - eye_basis.z * 2.3
	lamp.light_energy = 1.2 + lids * (3.0 if not burns else 5.0)
	ray.visible = burns
	if burns:
		var from := at - eye_basis.z * 1.4
		var to := looks_at
		var z := (from - to).normalized()
		var x := z.cross(Vector3.UP).normalized()
		var thick := 0.34 + 0.08 * sin(t * 47)
		ray.transform = Transform3D(Basis(x * thick, x.cross(z) * -thick, z * from.distance_to(to)), (from + to) / 2)

func look_basis() -> Basis:
	var eye: Vector3 = looks_at if burns else eyes_of_prey()
	var to := (eye - at)
	if to.length() < 0.1:
		to = way
	to = to.normalized()
	if form > 0.5 or act in ["dives"]:
		to = to.slerp(way, 0.25) if to.dot(way) > -0.9 else to
	return Basis.looking_at(to.normalized(), Vector3.UP if absf(to.y) < 0.97 else Vector3.RIGHT)

# from, which way, how long, and which way the arm's palm looks.
func arm(from: Vector3, to: Vector3, face: Vector3, long := 1.0) -> Transform3D:
	var y := -to
	var x := y.cross(face)
	x = x.normalized() if x.length() > 0.01 else y.cross(Vector3.RIGHT).normalized()
	return Transform3D(Basis(x * S, y * S * long, x.cross(y) * S), from + to * 0.4 * S * long)

func place_arms(b: Basis, knots: Array[Transform3D], snake: float) -> void:
	var hidden := Transform3D(Basis.from_scale(Vector3.ZERO), at) # an arm that is gone. In the middle of the wheel, or the box round all arms would reach far across the roof, and lamps there would draw all shadows anew
	var count := [0, 0]
	var put := func(k: int, where: Transform3D) -> void:
		var which: int = k % 2
		if count[which] < arms[which].multimesh.instance_count:
			arms[which].multimesh.set_instance_transform(count[which], where)
			count[which] += 1
	var k := 0
	# The wings: rows of arms, each holding on to the one before.
	var flap := sin(beat)
	for w in 4:
		var side := 1.0 if w % 2 else -1.0
		var high := 1.0 if w < 2 else -1.0
		var root: Vector3
		var out: Vector3
		var up: Vector3
		var back: Vector3
		if snake < 0.5:
			root = at + b * Vector3(side * 1.4, high * 1.1, 1.3)
			out = b.x * side
			up = b.y * high
			back = b.z
		else: # behind the snake's head, and further down
			var on := knots[0 if w < 2 else 5]
			root = on.origin
			out = on.basis.x * side
			up = on.basis.y
			back = on.basis.z
		var lift := flap * 0.75 * (1.0 if high > 0 or snake > 0.5 else -0.8) + 0.25
		var middle := root
		for f in FINGERS:
			var share := (f + 0.5) / FINGERS
			var gone: bool = share > wing_left[w] # the last rows go first
			var fan := lerpf(0.75, -0.55, float(f) / (FINGERS - 1))
			var way_out := (out * cos(fan) + up * sin(fan) + back * (0.25 + lift * 0.5)).normalized()
			var from := root
			for c in CHAIN:
				var late := sin(beat - 0.55 * (c + 1) - f * 0.12) # the tips are always a little behind
				var bent := (way_out + back * late * 0.55 * (c + 0.6) + up * lift * 0.35 * c * (1 if snake < 0.5 else 2)).normalized()
				if gone:
					put.call(k, hidden)
				else:
					put.call(k, arm(from, bent, back))
				from += bent * ARM_LONG
				k += 1
			middle += (from - root) / FINGERS
		var span := middle - root
		pieces[WING + w].node.transform = Transform3D(Basis((out * S), (up * S), (back * S)), root + span * 0.5) if wing_left[w] > 0 else NOWHERE
	for n in RINGERS: # the ring's arms reach for whatever comes near
		var on := knots[n / 2]
		var there := is_there(n / 2)
		var side := 1.0 if n % 2 else -1.0
		var reach_for := (on.basis.y * (0.8 + 0.4 * sin(beat * 0.8 + n)) + on.basis.x * side * (0.8 + 0.3 * sin(beat * 1.1 + n * 2.0)) + on.basis.z * 0.5 * sin(beat * 0.9 + n * 1.7)).normalized()
		put.call(k, arm(on.origin + on.basis.x * side * 0.5, reach_for, on.basis.z) if there else hidden)
		k += 1
	for n in HOLDERS:
		var on := knots[n * KNOTS / HOLDERS]
		if snake > 0.3 or not is_there(n * KNOTS / HOLDERS):
			put.call(k, hidden)
		else:
			var to := at - on.origin
			put.call(k, arm(on.origin, to.normalized(), b.z, (to.length() - 1.4) / ARM_LONG))
		k += 1
	for look in 2:
		for n in KNOTS:
			var on := knots[n]
			if not is_there(n):
				heads[look].multimesh.set_instance_transform(n, hidden)
				continue
			var side := 1.0 if (n + look) % 2 else -1.0
			var turned := on.basis * Basis(Vector3.UP, side * (1.1 + 0.4 * sin(beat * 0.5 + n + look * 3))) * Basis(Vector3.RIGHT, 0.4 * sin(beat * 0.6 + n * 2.0))
			heads[look].multimesh.set_instance_transform(n, Transform3D(turned.scaled(Vector3.ONE * 2.1), on.origin + on.basis.y * (0.8 if look else -0.1) + on.basis.x * side * 0.75 + on.basis.z * (0.6 if look else -0.6)))

# --- What friends are told ---

func tell_pose(to: PackedByteArray, i: int) -> void:
	Mate.put_place(to, i, at - Vector3.UP * ground)
	Mate.put_turn(to, i + 6, turn_now)
	to.encode_u16(i + 12, int(fposmod(rolled, TAU) / TAU * 65535))
	to[i + 14] = clampi(roundi(form * 255), 0, 255)
	to[i + 15] = clampi(roundi(lids * 200), 0, 255)
	to[i + 16] = int(burns) | (WHAT.find(act) + 1) << 1
	for w in 4:
		to[i + 17 + w] = roundi(wing_left[w] * 255)
	Mate.put_place(to, i + 21, looks_at - Vector3.UP * ground)
	var gone := 0
	for n in KNOTS:
		gone |= int(not is_there(n)) << n
	to.encode_u16(i + 27, gone)
	to[i + 29] = clampi(roundi(beats * 10), 0, 255)

const WHAT := ["circles", "warns", "dives", "gazes", "rolls", "coin", "lies", "winds", "coils"]

func pose_of(b: PackedByteArray, i: int) -> Array:
	return [Mate.place(b, i) + Vector3.UP * ground, Mate.turn_of(b, i + 6), b.decode_u16(i + 12) / 65535.0 * TAU, b[i + 14] / 255.0, b[i + 15] / 200.0, b[i + 16],
		range(4).map(func(w: int) -> float: return b[i + 17 + w] / 255.0), Mate.place(b, i + 21) + Vector3.UP * ground, b.decode_u16(i + 27), b[i + 29] / 10.0]

func pose_now() -> Array:
	return [at, turn_now, fposmod(rolled, TAU), form, lids, 0, wing_left.duplicate(), looks_at, 0, beats]

func show_pose(a: Array, b: Array, much: float) -> void:
	var delta := get_process_delta_time()
	chief.step(delta)
	t += delta
	var was := at
	at = a[0].lerp(b[0], much) if a[0].distance_to(b[0]) < 15 else b[0]
	turn_now = a[1].slerp(b[1], much)
	rolled = lerp_angle(a[2], b[2], much)
	form = lerpf(a[3], b[3], much)
	lids = lerpf(a[4], b[4], much)
	burns = b[5] & 1
	var what: int = (b[5] >> 1) - 1
	act = WHAT[what] if what in range(WHAT.size()) else "circles"
	for w in 4:
		wing_left[w] = b[6][w]
	looks_at = a[7].lerp(b[7], much)
	for n in KNOTS:
		if b[8] >> n & 1 and is_there(n):
			lose_knot(n)
	beats = b[9]
	beat += beats * delta
	bulge = move_toward(bulge, float(act == "lies"), delta * 2.5)
	if at.distance_to(was) > 0.01:
		way = (at - was).normalized()
	leave_trail()
	place()

func calm() -> bool:
	return act in ["circles", "winds"] and health > 0

func disturbed() -> bool:
	return false

func taken_over() -> void:
	going = way * 8
	begin("winds" if chief.phase > 1 else "circles")
	rest = 1.0

# --- Being found ---

func aim_spot() -> void:
	position = middle() + Vector3.DOWN * 1.1

func middle() -> Vector3:
	return pieces[EYE].node.position

func nearest_part(to: Vector3) -> Array:
	var best := [EYE, middle()]
	var least := maxf(middle().distance_to(to) - 1.5, 0)
	for i in range(0, WING + 4):
		if i == EYE or pieces[i].has("gone") or i >= WING and wing_left[i - WING] <= 0:
			continue
		var p: Vector3 = pieces[i].node.position
		var far := p.distance_to(to) - (1.2 if i < WING else 2.2)
		if far < least:
			least = far
			best = [i, p]
	return best

func nearest_to(from: Vector3) -> Vector3:
	var p: Vector3 = nearest_part(from + Vector3.UP)[1]
	return p + (from + Vector3.UP - p).limit_length(1.5) + Vector3.DOWN

# --- Every step ---

func begin(what: String, from := 0.0) -> void:
	act = what
	t = from
	burns = false
	to_lids = 0.0
	drop_shade()

func now(before: float, when: float) -> bool:
	return before < when and t >= when

func _physics_process(delta: float) -> void:
	if ending >= 0:
		let_go_of_each_other(delta)
		return
	chief.step(delta)
	if frozen > 0:
		frozen -= delta
		if frozen <= 0:
			tint()
		at.y = maxf(at.y - 5 * delta, ground + 2.0) # ice doesn't fly
		place()
		aim_spot()
		return
	slow = maxf(slow - delta, 0)
	var pace := delta * (0.6 if slow > 0 else 1.0)
	var before := t
	t += pace
	sees = true
	rising = 1.0 if act == "comes" and t < COMES.rises else 0.0
	call(act, before, pace)
	if ending >= 0 or is_queued_for_deletion():
		return
	turn_now = turn_now.slerp(turn_to, 1 - exp(-pace * (6.0 if act != "coin" else 25.0))).normalized()
	rolled = fposmod(rolled + rolling * pace, TAU)
	beat += beats * pace
	lids = move_toward(lids, to_lids, pace * 4)
	bulge = move_toward(bulge, float(act == "lies"), pace * 2.5)
	leave_trail()
	place()
	aim_spot()
	groan -= delta
	if groan <= 0:
		groan = randf_range(2.5, 5)
		arena.play_for_all("choir", at, randf_range(0.73, 0.86), -3)

func leave_trail() -> void:
	if trail.is_empty() or trail[0].distance_to(at) > 0.35:
		trail.push_front(at)
		if trail.size() > 90:
			trail.pop_back()

# Towards a place, with all of the wheel's weight.
func steer(to: Vector3, fast: float, hard: float, delta: float) -> void:
	var want := (to - at) * 1.6
	going = going.move_toward(want.limit_length(fast), hard * delta)
	at += going * delta
	if going.length() > 0.5:
		way = going.normalized()

# Upright, with the wheel's eye to there, leaning the way the wheel goes.
func faces(to: Vector3, lean := 0.0) -> void:
	var ahead := (to - at) * Vector3(1, 0, 1)
	if ahead.length() < 0.1:
		return
	var b := Basis.looking_at(ahead.normalized())
	turn_to = (b * Basis(Vector3.BACK, clampf(-going.dot(b.x) * 0.03, -0.5, 0.5)) * Basis(Vector3.RIGHT, lean)).get_rotation_quaternion()

func you() -> Vector3:
	return arena.player.position

# On the wheel's round, outside of the roof.
func round_at(a: float, high: float) -> Vector3:
	return middle_of + Vector3(sin(a) * minf(reach_of.x + OUT, 36), high, cos(a) * minf(reach_of.y + OUT, 36))

# --- How the wheel comes ---

# First only a voice, and a shape that goes past behind the towers. Then the wheel comes up over the edge right in front of the player, and opens
# the eye.
func comes(before: float, delta: float) -> void:
	beats = 4.0
	if before <= 0:
		does("sings", at, Vector3.ZERO, 0.45)
	if t < COMES.passes:
		var u := t / COMES.passes
		at = middle_of + Vector3(lerpf(-58, 58, u), 19 - 9 * u, -43).rotated(Vector3.UP, bearing)
		going = Vector3(45, -2, 0).rotated(Vector3.UP, bearing)
		turn_to = Basis.looking_at(going.normalized()).get_rotation_quaternion()
		turn_now = turn_to
		return
	var ahead: Vector3 = -arena.player.basis.z if before < COMES.passes else way
	if now(before, COMES.passes):
		way = ahead
		does("sings", at, Vector3.ZERO, 0.6)
		var from := you()
		var far := 0.0
		while far < 45 and arena.is_roof(from + way * far):
			far += 1.0
		goal = from + way * (far + 8.0)
		at = goal + Vector3.DOWN * 26
	if t < COMES.rises:
		at = goal + Vector3.UP * lerpf(-26, -9, smoothstep(COMES.passes, COMES.rises, t))
	else:
		at = at.lerp(goal + Vector3.UP * 7.5, 1 - exp(-delta * 2.2))
		beats = 7.0
	going = Vector3.ZERO
	faces(you(), 0.0)
	turn_now = turn_to if t < COMES.rises else turn_now
	if now(before, COMES.rises - 0.6):
		does("gust", goal, -ahead, 1.0)
	if t > COMES.opens:
		to_lids = 1.0
		looks_at = you()
	if now(before, COMES.opens + 0.2):
		does("screams", at, -way, 1.0)
	if t > COMES.over:
		begin("circles")
		bearing = atan2(at.x - middle_of.x, at.z - middle_of.z)
		rest = 1.6

# --- In the air ---

func circles(_before: float, delta: float) -> void:
	bearing += round_way * CRUISES / 33.0 * delta
	beats = 5.0
	rolling = 0.9
	steer(round_at(bearing + round_way * 0.3, 8.0 + sin(t * 0.7) * 2.5), CRUISES * 1.4, 24, delta)
	faces(you() if fposmod(t, 6.0) > 2.0 else at + going)
	if chief.phase > 1:
		begin("breaks")
		return
	rest -= delta
	if rest > 0 or arena.over:
		return
	if arena.player.fall.spared():
		rest = 0.4
		return
	if randf() < 0.3:
		round_way = -round_way
	if wing_left.count(0.0) >= 2: # the wheel can hardly stay up
		begin("falls")
		return
	var roll := randf()
	if chief.phase > 0 and roll < 0.45:
		begin("falls")
	elif roll < 0.7:
		begin("warns")
	elif roll < 0.88 or arena.alive > 9:
		begin("gazes")
	else:
		begin("rains")

func rested() -> void:
	begin("circles")
	bearing = atan2(at.x - middle_of.x, at.z - middle_of.z)
	rest = RESTS[chief.phase] * randf_range(0.7, 1.3)
	chief.open = 1.0

# The wheel stops, opens the eye, and turns flat. The lane the wheel is going to take gets dark.
func warns(before: float, delta: float) -> void:
	if before <= delta:
		var off := (at - middle_of) * Vector3(1, 0, 1)
		goal = middle_of + off.normalized() * (minf(reach_of.length() * 0.78, 30) + 5) + Vector3.UP * 7
		does("draws", at)
	to_lids = 1.0
	beats = 9.0
	rolling = lerpf(1.0, 14.0, smoothstep(0.2, DIVE.warns, t))
	steer(goal, 18, 40, delta)
	if t < DIVE.sure:
		lane_at = you() + arena.player.velocity * Vector3(1, 0, 1) * 0.35
		lane = ((lane_at - at) * Vector3(1, 0, 1)).normalized()
	var flat := Basis(lane.cross(Vector3.UP), lane, Vector3.DOWN)
	turn_to = flat.orthonormalized().get_rotation_quaternion() if t > 0.45 else turn_to
	if t <= 0.45:
		faces(you())
	if now(before, 0.5):
		does("lane", lane_at, lane, DIVE.warns - 0.5)
	if now(before, DIVE.sure):
		does("lane", lane_at, lane, DIVE.warns - DIVE.sure)
	if t > DIVE.warns:
		begin("dives")
		to_lids = 1.0
		way = lane
		goal = lane_at
		does("screams", at, way, 0.5)

func dives(before: float, delta: float) -> void:
	to_lids = 1.0
	rolling = 14.0
	beats = 3.0
	var fast: float = DIVE.fast * (1 + 0.08 * chief.phase) * minf(0.3 + t * 3, 1)
	var over_roof: bool = arena.is_roof(at + way * 2.5) or arena.is_roof(at)
	var line := goal + way * (at - goal).dot(way) # the wheel comes in along the lane
	at += way * fast * delta
	at.x = lerpf(at.x, line.x, 1 - exp(-delta * 8))
	at.z = lerpf(at.z, line.z, 1 - exp(-delta * 8))
	at.y = lerpf(at.y, ground + (DIVE.high if over_roof or t < 1.0 else 6.0), 1 - exp(-delta * 7))
	going = way * fast
	turn_to = Basis(way.cross(Vector3.UP), way, Vector3.UP * -1.0).orthonormalized().get_rotation_quaternion()
	if over_roof and int(before * 20) != int(t * 20):
		does("cuts", at, way)
	var tip := at + way * (ROUND + 0.4)
	for aside: float in [0.0, -3.0, 3.0]:
		var p := tip + way.cross(Vector3.UP) * aside
		if at.y < ground + 3.0 and arena.map.get(Vector2i(floori(p.x / Arena.CELL), floori(p.z / Arena.CELL)), " ") == "#": # a wall, and the wall is harder
			does("crashes", p, -way, 1.0)
			going = -way * 4
			begin("coin", 0.8)
			chief.open = 1.4
			return
	if t > DIVE.most or t > 0.8 and not over_roof and (at - middle_of).dot(way) > 0:
		going = way * 16 + Vector3.UP * 6
		rested()

# What the wheel looks at burns. The wheel can't look through anything.
func gazes(before: float, delta: float) -> void:
	if before <= delta:
		var off := (at - you()) * Vector3(1, 0, 1)
		goal = you() + off.normalized() * clampf(off.length(), 16, 25) + Vector3.UP * 9
		does("draws", at)
		had = health
		looks_at = you() + off.normalized() * 6
		seeks = looks_at
	to_lids = 1.0
	beats = 8.0
	rolling = 2.5
	steer(goal + Vector3(sin(t * 1.3), sin(t * 2.1) * 0.7, cos(t * 1.1)) * 1.2, 14, 26, delta)
	faces(looks_at)
	if t < GAZE.opens:
		return
	burns = true
	var to := (you() - seeks) * Vector3(1, 0, 1)
	seeks += to.limit_length(GAZE.fast * (1 + 0.15 * chief.phase) * delta)
	seeks.y = ground + 0.1
	var from := at + (seeks - at).normalized() * 1.4
	var hit: Dictionary = arena.ray(from, seeks, Arena.WORLD)
	looks_at = hit.position if hit else seeks
	singe -= delta
	if singe <= 0:
		singe = GAZE.every
		does("burns", looks_at, hit.normal if hit else Vector3.UP)
	if health < had - max_health * GAZE.flinches: # the eye shuts, and the whole wheel reels
		burns = false
		does("screams", at, Vector3.UP, 0.3)
		begin("coin", 0.0 if arena.is_roof(at) else 9.0)
		return
	if t > GAZE.opens + GAZE.lasts or arena.over:
		rested()

# Some of the ring's people let go over the roof.
func rains(before: float, delta: float) -> void:
	if before <= delta:
		way = ((you() - at) * Vector3(1, 0, 1)).normalized()
		dropped = 0
	beats = 7.0
	steer(you() + way * 30 + Vector3.UP * 8, 15, 30, delta)
	at.y = lerpf(at.y, ground + 9.5, 1 - exp(-delta * 3))
	faces(at + way)
	var inside: bool = arena.is_roof(at) and arena.map.get(arena.cell_of(at)) in ".SHPc"
	if inside and dropped < 3 + chief.phase and int(before * 5) != int(t * 5):
		dropped += 1
		var e: Node3D = arena.make_enemy(["walker", "runner", "walker", "host"].pick_random())
		e.position = Vector3(at.x, ground, at.z)
		arena.game.add_child(e)
		arena.alive += 1
		e.unearth()
		if arena.coop:
			arena.coop.born(e, arena.coop.net.me, -1)
		e.limp()
		e.thrown = true
		for b: RigidBody3D in e.parts:
			b.position += Vector3.UP * (at.y - ground - 4)
		e.shove(going * 0.4 + Vector3.UP * 2)
		does("sheds", at)
	if t > 4 or t > 1.0 and not arena.is_roof(at) and (at - middle_of).dot(way) > 0:
		rested()

# --- On the roof ---

# The wheel hangs over the roof on edge for a moment, and drops.
func falls(before: float, delta: float) -> void:
	if before <= delta:
		var from := (at - you()) * Vector3(1, 0, 1)
		goal = open_near(you() + from.normalized() * 11)
		does("draws", at)
		does("shadow", goal, Vector3.ZERO, ROLL.hangs + ROLL.falls)
	way = ((you() - goal) * Vector3(1, 0, 1)).normalized()
	var upright := Basis(way, Vector3.UP, way.cross(Vector3.UP))
	turn_to = upright.orthonormalized().get_rotation_quaternion()
	if t < ROLL.hangs:
		beats = 10.0
		rolling = lerpf(1, 9, t / ROLL.hangs)
		steer(goal + Vector3.UP * 14, 40, 80, delta)
		return
	var u := clampf((t - ROLL.hangs) / ROLL.falls, 0, 1)
	at = Vector3(goal.x, ground + lerpf(14, ROUND + 0.75, u * u), goal.z)
	if u >= 1:
		does("lands", goal, way, 12.0)
		begin("rolls")
		going = way * 4

# A wheel. The wheel can't turn on the spot, and bounces off walls.
func rolls(before: float, delta: float) -> void:
	to_lids = 0.35
	beats = 12.0
	var to := (you() - at) * Vector3(1, 0, 1)
	if to.dot(way) > 0.5:
		way = way.slerp(to.normalized(), clampf(ROLL.turn * (1.3 if chief.phase > 1 else 1.0) * delta / maxf(way.angle_to(to), 0.001), 0, 1)).normalized()
	var fast := move_toward(going.length(), ROLL.fast * (1 + 0.12 * chief.phase), 9 * delta)
	going = way * fast
	at += going * delta
	at.y = ground + ROUND + 0.75 + absf(sin(rolled * KNOTS / 2.0)) * 0.12
	var lean := clampf(way.cross(to.normalized()).y, -1, 1) * 0.35
	turn_to = (Basis(way, Vector3.UP, way.cross(Vector3.UP)).orthonormalized() * Basis(Vector3.RIGHT, -lean)).get_rotation_quaternion()
	rolling = -fast / ROUND
	if int(before * 9) != int(t * 9):
		does("grinds", at, way)
	var p := at + way * (ROUND * 0.8)
	var cell := Vector2i(floori(p.x / Arena.CELL), floori(p.z / Arena.CELL))
	var there: String = arena.map.get(cell, " ")
	if there == "#" or there == " ":
		does("crashes", Vector3(p.x, ground + 1, p.z), -way, 0.6)
		way = way_back(cell)
		going = way * fast * 0.6
		at += way * 0.6
	if t > ROLL.lasts or arena.over:
		going = way * 3
		begin("coin")

# Off whatever the wheel has run into.
func way_back(cell: Vector2i) -> Vector3:
	var flat := Vector2i(floori(at.x / Arena.CELL), floori(at.z / Arena.CELL))
	var bounced := way
	if cell.x != flat.x:
		bounced.x = -bounced.x
	if cell.y != flat.y:
		bounced.z = -bounced.z
	return bounced.normalized() if bounced != way else -way

# The wheel has lost balance. Round and round, lower and lower, faster and faster, like a coin on a table.
func coin(before: float, delta: float) -> void:
	if t >= 9.0: # the wheel isn't over the roof: only shaken
		steer(at + Vector3.DOWN * 3, 6, 20, delta)
		beats = 14.0
		if t > 10.2:
			rested()
		return
	var u := clampf(t / COIN, 0, 1)
	going = going.move_toward(Vector3.ZERO, 5 * delta)
	at += going * Vector3(1, 0, 1) * delta
	if not arena.is_roof(at):
		at -= going * Vector3(1, 0, 1) * delta * 2
		going = Vector3.ZERO
	var tilt := lerpf(1.35, 0.04, u * u * (3 - 2 * u))
	var round_by := t * t * 6.5 + t * 3
	at.y = lerpf(at.y, ground + sin(tilt) * ROUND + 0.9, 1 - exp(-delta * 12))
	turn_to = (Basis(Vector3.UP, round_by) * Basis(Vector3.RIGHT, -PI / 2 + tilt)).get_rotation_quaternion()
	rolling = 1.5
	beats = 6.0
	to_lids = u
	if int(before * lerpf(3, 11, u)) != int(t * lerpf(3, 11, u)):
		does("clatters", Vector3(at.x, ground, at.z), Vector3.ZERO, u)
	if u >= 1:
		does("drops", Vector3(at.x, ground, at.z))
		begin("lies")

func lies(_before: float, delta: float) -> void:
	chief.open = 1.6
	to_lids = 1.0
	rolling = 0.15
	beats = 1.6
	at.y = lerpf(at.y, ground + 1.8, 1 - exp(-delta * 10))
	turn_to = Basis(Vector3.RIGHT, -PI / 2 + 0.03 * sin(t * 3)).get_rotation_quaternion()
	if t > LIES[chief.phase]:
		begin("lifts")

# Up again, with whatever the wheel was holding on to.
func lifts(before: float, delta: float) -> void:
	chief.open = 1.0
	beats = 13.0
	rolling = 1.5
	if now(before, 0.5):
		tear_floor()
	if t < 0.5:
		return
	at.y = lerpf(at.y, ground + 11, 1 - exp(-delta * 1.4))
	going = Vector3.UP * 4
	faces(you())
	if int(before * 7) != int(t * 7):
		does("gust", Vector3(at.x, ground, at.z), Vector3.ZERO, 0.5)
	for i in stones.size():
		if is_instance_valid(stones[i]):
			var a := t * 2.6 + i * TAU / maxi(stones.size(), 1)
			stones[i].position = stones[i].position.lerp(at + Vector3(cos(a), 0.15 * sin(a * 2), sin(a)) * 6.8, 1 - exp(-delta * 5))
	if now(before, RISES - 0.2):
		var all := stones.duplicate()
		for i in all.size():
			var to: Vector3 = you() + (arena.player.velocity * Vector3(1, 0, 1) * 0.5).limit_length(3) + Vector3(randfn(0, 1.8), 0, randfn(0, 1.8)) * float(i > 0)
			if is_instance_valid(all[i]):
				does("hurls", all[i].position, Vector3(to.x, ground, to.z), 0.95 + i * 0.22)
	if t > RISES:
		stones.clear()
		if chief.phase > 1:
			begin("breaks" if form < 0.5 else "winds")
			rest = 1.0
		else:
			rested()

# Lumps of the floor around the wheel. Where the lumps were there's nothing left.
func tear_floor() -> void:
	var all: Array = []
	var here: Vector2i = arena.cell_of(at)
	for c: Vector2i in arena.map:
		if Vector2(c - here).length() < 3.2 and Wreck.can_tear(arena, c):
			all.append(c)
	all.shuffle()
	var taken: Array[Vector2i] = []
	for c: Vector2i in all:
		if taken.size() < 2 + chief.phase and taken.all(func(o: Vector2i) -> bool: return absi(o.x - c.x) > 1 or absi(o.y - c.y) > 1):
			taken.append(c)
	stones.clear()
	for c in taken:
		does("tears", arena.cell_center(c.x, c.y) + Vector3.UP * ground)

func open_near(to: Vector3) -> Vector3:
	var best := middle_of
	var least := INF
	for c: Vector2i in arena.map:
		if arena.map[c] in ".SHP" and range(9).all(func(k: int) -> bool: return arena.map.get(c + Vector2i(k % 3 - 1, k / 3 - 1), " ") in ".SHPc"):
			var m: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * ground
			if m.distance_squared_to(to) < least:
				least = m.distance_squared_to(to)
				best = m
	return best

# --- A snake ---

# The ring opens, and what was round is long.
func breaks(before: float, delta: float) -> void:
	if before <= delta:
		does("screams", at, Vector3.UP, 1.0)
		does("snaps", at)
	beats = 15.0
	rolling = 5.0 * (1 - form)
	form = minf(form + delta / 1.5, 1)
	to_lids = 1.0
	bearing += round_way * delta * 0.6
	steer(round_at(bearing, 9), 14, 30, delta)
	faces(at + going)
	if form >= 1:
		begin("winds")
		rest = 0.6

# In curves over the roof and round the roof, low enough to catch the player with whatever hangs down.
func winds(before: float, delta: float) -> void:
	to_lids = 0.8
	beats = 9.0
	form = move_toward(form, 1, delta)
	bearing += round_way * delta * 0.55
	var wide := 0.5 + 0.5 * sin(bearing * 1.7 + seed_of)
	var to := middle_of.lerp(round_at(bearing, 0), wide)
	to.y = ground + lerpf(2.8, 9.0, wide) + sin(t * 2.2) * 0.8
	if wide < 0.45: # past you, close enough to touch
		to = to.lerp(you() + Vector3.UP * 2.6, 0.6)
	steer(at + (to - at).limit_length(9), 15, 34, delta)
	faces(at + going)
	if int(before * 5) != int(t * 5):
		does("brushes", at, way)
	rest -= delta
	if rest > 0 or arena.over or arena.player.fall.spared():
		return
	var roll := randf()
	if roll < 0.55 and arena.is_roof(you()) and has_room(you()):
		begin("coils")
	elif roll < 0.8:
		begin("gazes")
	else:
		begin("falls")
		form = 1.0

# No walls around there.
func has_room(where: Vector3) -> bool:
	for n in 16:
		for far: float in [2.5, 5.0]:
			var p := where + Vector3.FORWARD.rotated(Vector3.UP, n * TAU / 16) * far
			if arena.map.get(Vector2i(floori(p.x / Arena.CELL), floori(p.z / Arena.CELL)), " ") == "#":
				return false
	return true

# All the way round the player, and then the coil shuts. Jump over the snake, or dodge through.
func coils(before: float, delta: float) -> void:
	to_lids = 1.0
	beats = 8.0
	if before <= delta:
		goal = you()
		does("draws", at)
		bearing = atan2(at.x - goal.x, at.z - goal.z)
	var wide: float = COIL.wide
	if t < COIL.gathers:
		goal = goal.lerp(you(), 1 - exp(-delta * 4))
		wide = lerpf(11, COIL.wide, t / COIL.gathers)
	else:
		wide = lerpf(COIL.wide, 1.6, clampf((t - COIL.gathers) / COIL.shuts, 0, 1))
	if now(before, COIL.gathers):
		does("screams", at, Vector3.UP, 0.5)
	bearing += round_way * delta * 15.0 / maxf(wide, 2.6)
	var next := goal + Vector3(sin(bearing) * wide, 1.3, cos(bearing) * wide)
	going = (next - at) / delta
	at = at.move_toward(next, 24 * delta)
	way = going.normalized() if going.length() > 1 else way
	going = going.limit_length(16)
	faces(at + way)
	if t > COIL.gathers and int(before * 12) != int(t * 12):
		does("closes", goal, Vector3.ZERO, wide)
	if t > COIL.gathers + COIL.shuts:
		going = Vector3.UP * 12 + way * 6
		begin("winds")
		rest = RESTS[2] * randf_range(1.0, 1.6)

# --- The wheel's phases ---

func changes(phase: int, fresh: bool) -> void:
	var red := Color("ff3a0c") if phase == 1 else Color("ff1a08")
	eyes[0].material_override = Arena.glow(red, 5)
	lamp.light_color = red
	for n in 2:
		var gone: int = [2, 7, 5, 10][phase * 2 - 2 + n]
		if is_there(gone):
			lose_knot(gone, fresh)
	Wounds.maims(self, EYE, phase, fresh, 6)
	Wounds.maims(self, LID, phase, fresh, 3)
	if phase > 1:
		for w in 4: # what's left of the wings holds on to what's left of the ring
			wing_left[w] = 0.8 if w < 2 else 0.6
		if fresh:
			form = 1.0
	if fresh or not lives_here():
		return
	does("screams", at, Vector3.UP, 1.0)
	chief.open = 1.0
	if act in ["dives", "gazes", "rains", "warns", "circles", "winds", "coils"]:
		begin("circles")
		rest = 1.2 if phase < 2 else 0.0
	elif act in ["rolls", "coin", "lies"]:
		begin("lifts")

func lose_knot(n: int, quietly := false) -> void:
	var i := knot(n)
	var p := pieces[i]
	if p.has("gone"):
		return
	if not quietly:
		var m := MeshInstance3D.new()
		m.mesh = p.mesh.mesh
		arena.gib_body(m, p.mesh.global_transform, m.mesh.get_aabb(), going * 0.4 + Vector3(randfn(0, 3), randf_range(2, 6), randfn(0, 3)))
		for k in 3:
			fling_limb(p.node.position, k)
		arena.spray(p.node.position, Vector3.UP, 3.0)
		arena.play("rip", p.node.position, 0.7, 6)
	p.gone = true
	p.left = 0.0
	p.mesh.hide()
	for s: Array in shapes:
		if s[1] == i:
			s[0].collision_layer = 0

func fling_limb(from: Vector3, k: int) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Giants.limb_mesh(k % 3 == 2, k % 2) if k % 4 != 3 else Bodies.model("walker", k % 2, "head").mesh
	arena.gib_body(m, Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled(Vector3.ONE * 1.4), from), m.mesh.get_aabb(), going * 0.3 + Vector3(randfn(0, 4), randf_range(1, 6), randfn(0, 4)))

# --- What the player does to the wheel ---

func is_arm(_i: int) -> bool:
	return true

func is_tough(i: int) -> bool: # nobody else in there is one of a kind
	return health > 0 and (i == EYE or i >= LID)

func part_name(i: int) -> String:
	return "eye" if i == EYE else "lid" if i == LID else "limb"

func is_head(_at: Vector3) -> bool:
	return false

func knock(i: int, _at: Vector3, _power: int) -> void: # the eye squints, but never so far that the eye is safe
	if i == EYE and lids > 0.6:
		lids = maxf(lids - 0.12, 0.6)

# A wing is hardly more than arms, so what a shot meets there has no separate blocks.
func struck(from: Vector3, dir: Vector3) -> Dictionary:
	return super(from, dir)

func wound(i: int, on: Vector3, power: int) -> void:
	touched_part = i
	if pieces[i].has("gone"):
		return
	if i >= WING and i < LID:
		var where: Vector3 = pieces[i].mesh.global_transform * on
		arena.spray(where, away(), clampf(power * 0.01, 0.4, 1.6))
		if randf() < 0.2:
			fling_limb(where, randi() % 3)
		return
	super(i, on, power)

func hurt(amount: int, head := false) -> void:
	var part := touched_part if touched_part >= 0 else EYE
	touched_part = -1
	var before := health
	if amount < Boss.FINAL and not chief.sure:
		if part == EYE or part >= LID:
			if lids < 0.4: # on the wheel's lids
				amount = maxi(amount / (6 if head else 3), 1)
		elif part < WING:
			amount = maxi(amount * 3 / 4, 1)
	super(amount, head)
	var share := float(before - health) / max_health
	if health <= 0 or share <= 0:
		return
	if part >= WING and part < LID or part < WING and part != EYE:
		if lives_here():
			wear_out(part, share)
		elif arena.coop:
			arena.coop.net.tell("deed", [tag, "worn", Vector3.ZERO, Vector3.ZERO, part + clampf(share, 0, 0.9)])

func wear_out(part: int, share: float) -> void:
	if part >= WING:
		var w := part - WING
		if wing_left[w] <= 0:
			return
		wing_left[w] = maxf(wing_left[w] - share / WINGS, 0)
		if wing_left[w] <= 0:
			wing_left[w] = 0.0
			does("wing", pieces[part].node.position, Vector3.ZERO, w)
			if act in ["circles", "warns", "gazes", "rains", "dives"] and form < 0.5: # the wheel comes down with the wing
				goal = open_near(at)
				begin("plunges")
		return
	var n := knot_of(part)
	if n < 0 or not is_there(n):
		return
	knot_left[n] -= share / KNOT_TAKES
	if knot_left[n] <= 0 and range(KNOTS).filter(is_there).size() > 6:
		does("knot", pieces[part].node.position, Vector3.ZERO, n)

# With a wing gone, the wheel goes round and round and down.
func plunges(before: float, delta: float) -> void:
	beats = 16.0
	rolling = 6.0
	to_lids = 0.6
	if before <= delta:
		does("screams", at, Vector3.UP, 0.7)
	var to := goal + Vector3(sin(t * 5), 0, cos(t * 5)) * 3 * maxf(1 - t, 0) + Vector3.UP * ROUND
	steer(to, 22, 60, delta)
	turn_to = (Basis(Vector3.UP, t * 5) * Basis(Vector3.RIGHT, -0.9)).get_rotation_quaternion()
	if at.distance_to(goal + Vector3.UP * ROUND) < 1.6 or t > 3:
		if arena.is_roof(at):
			does("lands", goal, way, 9.0)
			going = Vector3.ZERO
			begin("coin", 0.7)
		else:
			rested()

func blasted(from: Vector3, amount: int) -> void:
	if health <= 0:
		return
	var near := nearest_part(from)
	touched_part = near[0]
	if near[0] == EYE:
		wound(EYE, pieces[EYE].mesh.to_local(from).limit_length(0.5), amount)
	elif near[0] < WING:
		Gore.carve(pieces[near[0]], pieces[near[0]].mesh.to_local(from).limit_length(0.4), 0.2)
		pieces[near[0]].erase("torn")
		Wounds.redraw(self, near[0])
	hurt(amount)

func gash(plane: Plane, _way: Vector3) -> void:
	bash(plane.project(arena.player.position))

func bash(from: Vector3) -> void:
	var near := nearest_part(from + Vector3.UP)
	wound(near[0], pieces[near[0]].mesh.to_local(near[1] + (from + Vector3.UP - near[1]).limit_length(0.8)), 45)

func halve(_off: Vector3, _normal: Vector3, _way: Vector3, hurts: int, _fast: float) -> void:
	touched_part = nearest_part(at if act in ["lies", "coin"] else arena.player.position)[0]
	hurt(hurts)

func grab(_at: Vector3) -> void: # the gravity gun pulls at the wheel's wings
	slow = HELD_TIME
	if act in ["circles", "gazes", "rains"] and lives_here():
		wear_out(WING + randi() % 4, WINGS * 0.3)

func swept(_way: Vector3) -> void:
	arena.city.kaboom.kindle(self, 5.0)
	chief.sure = true
	hurt(max_health / 3)
	chief.sure = false

func nail(_dir: Vector3, fuse: float, power: int) -> void:
	slow = 1.5
	if fuse:
		create_tween().tween_callback(func() -> void: arena.blast(at, fuse, power)).set_delay(1.0)

func show_wound(i: int, on: Vector3, power: int, from: Vector3) -> void:
	if i >= pieces.size() or pieces[i].has("gone"):
		return
	hit_from = from
	var where: Vector3 = pieces[i].mesh.global_transform * on
	if i < WING or i >= LID:
		if is_tough(i):
			scar(i, on, power)
		else:
			Gore.carve(pieces[i], on, clampf(0.14 + power * 0.0011, 0.15, 0.3) * 0.6)
		pieces[i].erase("torn")
		Wounds.redraw(self, i)
	arena.spray(where, away(), clampf(0.25 + power * 0.008, 0.3, 1.5))
	hit_from = null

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

# --- The wheel's end ---

func die() -> void:
	if ending >= 0:
		return
	health = 0
	ending = 0.0
	burns = false
	drop_shade()
	remove_from_group("enemies")
	add_to_group("bowing")
	died = Engine.get_physics_frames()
	for s: Array in shapes:
		s[0].collision_layer = 0
	for s in stones:
		if is_instance_valid(s):
			s.queue_free()
	goal = open_near(at.lerp(arena.player.position, 0.5))
	position = goal
	act = "circles"
	arena.play("silenced", at)
	set_physics_process(true)
	arena.enemy_died(self)

# Over the roof, and there the ring's people let go, one after another. The eye comes last.
func let_go_of_each_other(delta: float) -> void:
	var before := ending
	ending += delta
	t = ending
	var over := goal + Vector3.UP * 10
	if ending < 5.2:
		at = at.lerp(over + Vector3(sin(ending * 9), cos(ending * 7), sin(ending * 8)) * 0.35, 1 - exp(-delta * 3))
		going = Vector3.ZERO
		faces(you())
		turn_now = turn_now.slerp(turn_to, 1 - exp(-delta * 2)).normalized()
		form = move_toward(form, 0, delta)
		rolling = 2.0 + ending * 2.5
		rolled = fposmod(rolled + rolling * delta, TAU)
		beats = 16.0
		beat += beats * delta
		lids = 1.0
	if ending > 1.0 and ending < 5.0:
		for k in 4:
			wing_left[k] = maxf(1 - (ending - 1.0) / 2.6, 0)
		if int(before * 11) != int(ending * 11):
			fling_limb(at + Vector3(randfn(0, 3), randfn(0, 2), randfn(0, 3)), randi() % 8)
			arena.play("limbs_rain", at, randf_range(0.76, 1.17))
		var n := int((ending - 1.0) / 0.33)
		if n != int((before - 1.0) / 0.33) and n < KNOTS:
			lose_knot((n * 5) % KNOTS)
			drop_zombie()
	if before < 5.2 and ending >= 5.2: # nobody holds the eye any more
		going = Vector3.DOWN * 2
	if ending > 5.2:
		going += Vector3.DOWN * 16 * delta
		at += going * delta
		if at.y < ground + 1.4:
			bursts()
			return
	place()

# A body that comes down is dead already.
func drop_zombie() -> void:
	var e: Node3D = arena.make_enemy("walker")
	e.position = Vector3(at.x, ground, at.z)
	arena.game.add_child(e)
	e.unearth()
	e.health = 0
	e.remove_from_group("enemies")
	e.add_to_group("bodies")
	e.points = 0
	e.limp()
	for b: RigidBody3D in e.parts:
		b.position += at - Vector3(at.x, ground, at.z) + Vector3(randfn(0, 2), 0, randfn(0, 2))
		b.linear_velocity = Vector3(randfn(0, 4), randf_range(-2, 4), randfn(0, 4))
	var lying := get_tree().get_nodes_in_group("bodies")
	if lying.size() > Arena.BODIES + 4 and lying[0].parts:
		Deaths.rot_away(lying[0])

func bursts() -> void:
	at.y = ground + 1.3
	arena.play("eye", at)
	arena.play("knell", at, 0.6, 6)
	Wounds.shatter_piece(self, pieces[EYE], 11)
	Wounds.shatter_piece(self, pieces[LID], 3)
	chief.quake(at, 2.0)
	arena.only_here(func() -> void:
		Wreck.dust(arena, at, 2.0)
		Wreck.cracks(arena, Vector3(at.x, ground + 0.01, at.z), 3.5, 11)
		for k in 9:
			arena.spray(at, Vector3(randfn(0, 1), randf_range(0.2, 1), randfn(0, 1)).normalized(), 3.0)
		var slime = arena.burst(at, Color("c8641a"), 60, 0.3)
		slime.fastest = 14
		slime.life = 1.4
		slime.shine = 1.5
		for k in 8:
			arena.splat(Vector3(at.x + randfn(0, 1.8), ground + 0.01, at.z + randfn(0, 1.8)), Vector3.UP, randf_range(1.4, 3.0)))
	remove_from_group("bowing")
	queue_free()

func _exit_tree() -> void:
	drop_shade()
	for s in stones:
		if is_instance_valid(s):
			s.queue_free()

# --- What every player sees and feels of the wheel ---

func drop_shade() -> void:
	if is_instance_valid(shade):
		shade.queue_free()
	shade = null

# Where something is going to come: dark on the floor, and growing.
func darken(where: Vector3, wide: float, long: float, turned: float, takes: float) -> void:
	drop_shade()
	shade = MeshInstance3D.new()
	shade.mesh = Arena.box_mesh(Vector3(1, 0.02, 1))
	shade.material_override = arena.pit
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.position = where + Vector3.UP * 0.035
	shade.rotation.y = turned
	shade.scale = Vector3(wide * 0.15, 1, long)
	arena.game.add_child(shade)
	shade.create_tween().tween_property(shade, "scale", Vector3(wide, 1, long), takes)

func deed(what: String, where: Vector3, to: Vector3, much: float) -> void:
	var me = arena.player
	match what:
		"worn":
			if lives_here():
				wear_out(int(much), much - int(much))
		"sings":
			arena.play("choir", where, much + 0.29)
			chief.dim_lamps(0.2)
		"draws":
			arena.play("inhale", where)
		"screams":
			arena.play("wail", where, 0.94, 4 * much - 2)
			chief.quake(where, 0.6 + much)
			if much > 0.9:
				chief.dim_lamps(1.0)
				if act == "comes":
					arena.hud.announce(Boss.NAMES[kind], true)
		"gust": # from the wheel's wings
			arena.play("gale", where)
			for k in 10:
				var out := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 10 + randf())
				var p := where + out * randf_range(2, 6)
				if arena.is_roof(p):
					var dust = arena.burst(Vector3(p.x, ground + 0.15, p.z), Wreck.rubble_look(arena), 8, 0.16)
					dust.direction = out + to + Vector3.UP * 0.25
					dust.spread = 25
					dust.fastest = 9
					dust.damping = 7
					dust.gravity = -1
					dust.life = 1.0
					dust.shrinks = true
			var off: Vector3 = (me.position - where) * Vector3(1, 0, 1)
			me.velocity += (to if to else off.normalized()) * 4 * much * clampf(1.6 - off.length() / 14, 0, 1)
		"lane":
			var long: float = maxf(reach_of.x, reach_of.y) * 2.6
			darken(Vector3(where.x, ground, where.z), ROUND * 2 + 0.6, long, atan2(to.x, to.z), much)
			arena.play("passage", null)
		"shadow":
			darken(where, 3.0, 9.0, 0.0, much)
		"cuts":
			arena.play("wheel_cut", where)
			for k in 2:
				var p := where + to.cross(Vector3.UP) * (k * 2 - 1) * ROUND + to * 1.5
				if arena.is_roof(p):
					var dust = arena.burst(Vector3(p.x, ground + 0.1, p.z), Wreck.rubble_look(arena), 10, 0.14)
					dust.direction = Vector3.UP - to * 0.6
					dust.spread = 35
					dust.fastest = 8
					dust.life = 0.8
			var off: Vector3 = (me.position - where) * Vector3(1, 0, 1)
			if off.length() < ROUND + 0.7 and me.position.y < where.y + 1.0:
				if chief.strikes(DIVE.hurts, where, to * 12 + off.normalized() * 3 + Vector3.UP * 3.5, true):
					arena.play("rim_blow")
			crush(where, ROUND + 0.6, to)
		"burns":
			arena.play("scorch", where)
			var fire = arena.burst(where + to * 0.1, Color("ff7a20"), 16, 0.2)
			fire.shine = 2.6
			fire.direction = to
			fire.spread = 55
			fire.fastest = 6
			fire.gravity = 2
			fire.life = 0.6
			fire.shrinks = true
			var smoke = arena.burst(where + to * 0.3, Color("1c1816"), 6, 0.3)
			smoke.direction = Vector3.UP
			smoke.spread = 25
			smoke.fastest = 2
			smoke.gravity = 1.5
			smoke.life = 1.6
			smoke.shrinks = true
			arena.splat(where + to * 0.01, to, randf_range(1.2, 2.0), Arena.SOOT, 1)
			var off: Vector3 = me.position - where
			if Vector2(off.x, off.z).length() < GAZE.wide and absf(off.y) < 1.8 and me.dodged > me.DODGE.safe:
				me.safe = minf(me.safe, 0) if me.fall.how == "" else me.safe
				me.hurt(GAZE.hurts, where)
			for e in arena.near(where, 1.3):
				if e != self and not e.boss and (not arena.coop or arena.coop.mine(e)):
					me.smith.light(e, 3.0, 40)
		"sheds":
			arena.play("choir_sheds", where)
			arena.spray(where + Vector3.DOWN * 2, Vector3.DOWN, 1.5)
		"lands":
			drop_shade()
			chief.ring(where, much)
			Wreck.pit(arena, where, 2.0)
			arena.play("headstone", where, 0.85)
			crush(where, 2.6, to)
			var off: Vector3 = me.position - where
			if off.length() < 2.8:
				chief.strikes(ROLL.hurts, where, off.normalized() * 9 + Vector3.UP * 4, true)
		"grinds":
			arena.play("mill", where)
			chief.quake(where, 0.5)
			var under := Vector3(where.x, ground, where.z)
			puff_behind(under, to)
			if randf() < 0.4:
				Wreck.cracks(arena, under + Vector3.UP * 0.01, 1.3, 4)
			var off: Vector3 = (me.position - under) * Vector3(1, 0, 1)
			if absf(off.dot(to)) < 3.3 and absf(off.dot(to.cross(Vector3.UP))) < 1.4 and me.position.y < ground + 3:
				if chief.strikes(ROLL.hurts, under, to * 10 + to.cross(Vector3.UP) * signf(off.dot(to.cross(Vector3.UP))) * 6 + Vector3.UP * 4, true):
					arena.play("tread_crush")
			crush(under + to * 1.5, 2.2, to)
		"crashes":
			arena.play("headstone", where, 0.77, 2)
			chief.quake(where, 1.6 * much + 0.4)
			Wreck.dust(arena, where, 1.6)
			if not arena.is_roof(where):
				Wreck.gap(arena, where, 3.0)
			for k in 3:
				fling_limb(where + to * 1.5 + Vector3.UP, k)
		"clatters":
			arena.play("ribs", where, 0.65 + much * 0.7)
			chief.quake(where, 0.35)
			var out := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * ROUND
			var dust = arena.burst(where + out + Vector3.UP * 0.1, Wreck.rubble_look(arena), 8, 0.13)
			dust.direction = Vector3.UP
			dust.spread = 60
			dust.fastest = 3.5
			dust.life = 0.7
			var off: Vector3 = (me.position - where) * Vector3(1, 0, 1)
			if off.length() < ROUND + 0.5 and me.safe <= 0:
				chief.strikes(12, where, off.normalized() * 8 + Vector3.UP * 2)
		"drops":
			arena.play("fault", where, 0.91)
			chief.quake(where, 1.3)
			Wreck.dust(arena, where + Vector3.UP * 0.1, 1.8)
			Wreck.cracks(arena, where + Vector3.UP * 0.01, 3.4, 10)
			crush(where, ROUND, Vector3.ZERO)
		"tears":
			var stone := Wreck.hole(arena, where)
			arena.play("uproot", where)
			if stone:
				stones.append(stone)
		"hurls":
			arena.play("quarry", where, 0.91)
			for s in stones:
				if is_instance_valid(s) and s.position.distance_to(where) < 7:
					s.queue_free()
					stones.erase(s)
					break
			chief.boulder(where, to, 24, 1.1, much)
		"snaps":
			arena.play("unravel", where)
			for k in 6:
				fling_limb(where + Vector3(randfn(0, 2), randfn(0, 2), randfn(0, 2)), k)
			arena.spray(where, Vector3.UP, 3.0)
		"brushes":
			var near: Array = nearest_part(me.position + Vector3.UP)
			if near[1].distance_to(me.position + Vector3.UP) < 2.3 and me.safe <= 0:
				if chief.strikes(18, near[1], ((me.position - near[1]) * Vector3(1, 0, 1)).normalized() * 6 + to * 5 + Vector3.UP * 2):
					arena.play("wing_rake")
			if randf() < 0.4:
				arena.play("wheel_cut", where, 0.89, -1)
		"closes":
			arena.play("coil", where)
			var off: Vector3 = (me.position - where) * Vector3(1, 0, 1)
			var near: Array = nearest_part(me.position + Vector3.UP * 0.7)
			if Vector2(near[1].x - me.position.x, near[1].z - me.position.z).length() < 1.55 and me.position.y < ground + 0.9 and me.safe <= 0:
				if chief.strikes(COIL.hurts if much < 2.6 else 18, where + off.normalized() * much, off.normalized() * -5 + Vector3.UP * 3, much < 2.6):
					arena.play("lock_ribs")
			for k in 3:
				var out := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * much
				if arena.is_roof(where + out):
					puff_behind(where * Vector3(1, 0, 1) + out + Vector3.UP * ground, out.normalized())
		"wing":
			arena.play("pluck_wing", where)
			for k in 7:
				fling_limb(where + Vector3(randfn(0, 1.2), randfn(0, 1.2), randfn(0, 1.2)), k)
			for k in 3:
				arena.spray(where, Vector3(randfn(0, 1), 0.4, randfn(0, 1)).normalized(), 3.0)
		"knot":
			lose_knot(int(much))
		_:
			super(what, where, to, much)

func puff_behind(where: Vector3, to: Vector3) -> void:
	var dust = arena.burst(where + Vector3.UP * 0.1, Wreck.rubble_look(arena), 9, 0.17)
	dust.direction = Vector3.UP - to * 0.7
	dust.spread = 35
	dust.fastest = 6
	dust.damping = 4
	dust.life = 0.9
	dust.shrinks = true

# Zombies and crates in the wheel's way.
func crush(where: Vector3, wide: float, to: Vector3) -> void:
	for e in arena.near(Vector3(where.x, ground, where.z), wide):
		if e != self and not e.boss and not e.thrown and (not arena.coop or arena.coop.mine(e)):
			arena.hurl(e, to + (e.position - where).normalized() * 0.4 if to else e.position - where, 14, 250)
	var here: Vector2i = arena.cell_of(where)
	var cells := ceili(wide / Arena.CELL)
	for x in range(-cells, cells + 1):
		for y in range(-cells, cells + 1):
			var c := here + Vector2i(x, y)
			if arena.map.get(c) == "c" and arena.cell_center(c.x, c.y).distance_to(where * Vector3(1, 0, 1)) < wide:
				arena.smash(c, to if to else Vector3.UP)
