extends RefCounted
# Over whatever is in the player's way, with a hand on top: Space while the player goes towards the railing of a ramp or a walkway, a crate, a bench or what is left of a wall.
# The left glove grips one place, the view leans to that hand and dips, and the legs swing over on the player's right, one leg first and the other leg after. Behind there the
# player lands with bent knees and goes on. Without room behind, or when the player is slow before something wide, the player gets up onto the top instead.
# The fences of ramps and walkways (FENCE in boxes.gd) stop everybody who walks or jumps, so on the way the player has no body to bump into.
# The edge of the tower belongs to edge.gd.

const Arena := preload("res://game/arena.gd")
const FLAT := Vector3(1, 0, 1)
const TALL := 2.3 # metres from the floor the player jumps from to the highest top the player gets over
const LOW := 0.55 # and to the lowest that is worth a hand. Anything lower is a step or a jump
const WIDE := 2.7 # metres of a crate or a wall that the player gets across in one go
const SLOW := 2.0 # metres a second: any slower, and the player gets up onto something as wide as a crate
const NEAR := [0.74, 0.1] # metres to the railing, and seconds of run on top
const EARLY := 0.7 # metres more to a window
const BROAD := 1.9 # metres from one side to the other: any wider, and the opening is no window but a passage
const PAST := 0.58 # metres behind the railing where the player has a body again, clear of the fence
const KERB := 1.13 # metres from the floor to the top of the railing on a kerb
const DEEP := 3.4 # metres from the player's boots down to where the player lands, at most: the height of a walkway
const EYES := 0.78 # metres over the railing at the top of the vault. Any more, and the arm is too short for the railing
const TIMES := [0.66, 0.46] # seconds a vault takes: from a standstill, and out of a sprint
const LEANS := {roll = 0.2, nod = 0.3, aside = 0.13} # radians to the hand and down, and metres to the hand
const LAG := 0.24 # share of the time the left leg comes after the right leg
const HAND := 0.24 # metres the hand is to the left of the player's way

var me: CharacterBody3D
var arena: Node3D
var how := "" # what this is in holds.gd: vault with the left hand on the railing, hurdle without. Empty while the player isn't over a railing
var t := 0.0
var long := 0.6
var out := Vector3.ZERO # over the railing
var right := Vector3.ZERO # and along the railing, to the player's right
var bar := Vector3.ZERO # the top of the railing where the player goes over
var rises := 0.0 # metres the railing goes up for each metre to the right
var from := Vector3.ZERO
var to := Vector3.ZERO
var at := Vector3.ZERO # where the player's boots would be if the player stood
var top := 0.0 # how high that is over the railing
var over := 0.5 # the share of the time in which the player gets to the railing
var ease_in := 1.0
var past := PAST
var wide := 0.0 # metres from the edge where the hand is to the edge on the other side
var leaves := 0.5 # the share of the time in which the player gets there
var gap := 0.0 # how wide the opening of a window is, 0 for anything else
var center := 0.0 # metres to the right from the player to the middle of the opening
var steers := 1.0 # the share of the way after which the player is in the middle
var onto := false # the player ends on the top
var speed := Vector3.ZERO # behind the railing
var stood := 0.0 # how high the floor was that the player jumped from
var spent := false # this press of Space is used up. Else the player went back over the other railing of a ramp at once
var fist := false # a pistol is in that hand
var gripped := false
var pressed := 0.0 # how far that fist is on the railing, 0-1
var pistol := Transform3D() # and where the pistol would be otherwise
var seat := Vector3.ZERO # the player's hips, as the player's eyes see the hips, and a step ago
var seat_was := Vector3.ZERO
var kicked: Array[int] = []

func _init(player: CharacterBody3D) -> void:
	me = player

# Space, on the floor or in the jump before the railing. True if there's nothing left for Space to do.
func vault() -> bool:
	if me.edge.spaced < 0.03: # Space went down in this step
		spent = false
	if spent or how:
		return true
	arena = me.arena
	if me.is_on_floor():
		stood = me.position.y
	var sight: Vector3 = (-me.basis.z * FLAT).normalized()
	var way: Vector3 = me.edge.wish()
	if way == Vector3.ZERO:
		way = sight
	if not (finds(way) and minf(sight.dot(out), way.dot(out)) > 0.3 and plans()) and not (finds_block() and plans_block()):
		return false
	var left_free: bool = me.reloading <= 0 and me.weapon().id != "bow" and not me.holds.now().any(func(held: String) -> bool: return me.holds.ALL[held].needs & me.holds.LEFT)
	fist = left_free and me.hands.size() > 1
	var what := "vault" if left_free and not fist else "hurdle"
	if not me.holds.take(what, self):
		return false
	how = what
	arena.hud.did("hurdle")
	t = 0.0
	spent = true
	gripped = false
	pressed = 0.0
	kicked.clear()
	at = me.position
	seat = me.basis.z * 0.16 + Vector3.DOWN * 0.66
	seat_was = seat
	me.collision_mask = 0
	me.edge.jumped = false
	me.stamina -= 0.06 * float(me.sprinting)
	me.body.speed.y -= 1.1
	me.arms.speed.y -= 1.0
	arena.play("vault_push")
	return true

# The railing the player would run into that way.
func finds(way: Vector3) -> bool:
	wide = 0.0
	gap = 0.0
	onto = false
	if not arena.rig: # no other floor has railings that anybody bumps into
		return false
	var far: float = NEAR[0] + NEAR[1] * maxf(me.velocity.dot(way), 0)
	for high: float in [0.85, 0.4, 1.3, 0.0, -0.3]:
		var eye := me.position + Vector3.UP * high
		var hit: Dictionary = arena.ray(eye, eye + way * far, Arena.RAILS)
		if not hit or absf(hit.normal.y) > 0.1 or not arena.ray(hit.position - hit.normal * 0.35, hit.position, Arena.RAILS): # the end of a railing, not the side
			continue
		out = -hit.normal
		right = out.cross(Vector3.UP)
		bar = Vector3.DOWN * 999
		for deep: float in [0.04, 0.12]: # beside a walkway a ramp has two railings, one right behind the other
			var up: Dictionary = arena.ray(hit.position + out * deep + Vector3.UP * 1.7, hit.position + out * deep + Vector3.DOWN * 0.1, Arena.RAILS)
			if up and up.position.y > bar.y:
				bar = up.position
				rises = -up.normal.dot(right) / up.normal.y
		past = PAST
		return bar.y - me.position.y > -0.4 and bar.y - me.position.y < TALL
	# On the kerb round a shaft stands a railing that is only drawn (builder.gd), and a walkway may hang below
	var foot := Vector3(me.position.x, arena.level.position.y + 0.2, me.position.z)
	var kerb: Dictionary = arena.ray(foot, foot + way * far, Arena.WORLD)
	if not kerb or absf(kerb.normal.y) > 0.1 or absf(me.position.y - foot.y - 0.5) > 0.9:
		return false
	out = -kerb.normal
	right = out.cross(Vector3.UP)
	rises = 0.0
	bar = Vector3(kerb.position.x, arena.level.position.y + KERB, kerb.position.z) + out * Arena.PARAPET_W / 2
	past = Arena.PARAPET_W / 2 + 0.48
	var lid: Dictionary = arena.ray(bar + Vector3.UP * 0.5, bar + Vector3.DOWN * 1.2, Arena.WORLD)
	return lid and absf(lid.position.y - arena.level.position.y - Arena.KERB_H) < 0.05

# Anything solid before the player with a flat top, on any floor. Only with a key towards the thing: Space alone is a jump. In a jump only what is thin, or nobody could jump onto a crate,
# and the opening of a window: Space once had to come in the last tenth of a second before the sill. A window also takes a player who comes in half beside the opening.
func finds_block() -> bool:
	var way: Vector3 = me.edge.wish()
	if way == Vector3.ZERO or way.dot((-me.basis.z * FLAT).normalized()) < 0.5:
		return false
	var far: float = NEAR[0] + NEAR[1] * maxf(me.velocity.dot(way), 0)
	return [0.0, -0.35, 0.35, -0.65, 0.65].any(func(aside: float) -> bool: return finds_top(way, way.cross(Vector3.UP) * aside, far) and (aside == 0 or gap > 0))

func finds_top(way: Vector3, aside: Vector3, far: float) -> bool:
	gap = 0.0
	for high: float in [0.45, 0.95, 1.5]:
		var eye := me.position + aside + Vector3.UP * high
		var hit: Dictionary = arena.ray(eye, eye + way * (far + EARLY), Arena.WORLD)
		if not hit or absf(hit.normal.y) > 0.1 or hit.collider.has_meta("steps"):
			continue
		out = -(hit.normal * FLAT).normalized()
		if way.dot(out) < 0.6:
			return false
		right = out.cross(Vector3.UP)
		rises = 0.0
		var lid := func(deep: float) -> Dictionary: return arena.ray(Vector3(hit.position.x, stood + TALL + 0.3, hit.position.z) + out * deep, Vector3(hit.position.x, stood + LOW, hit.position.z) + out * deep, Arena.WORLD)
		var up: Dictionary = lid.call(0.08)
		if not up or up.normal.y < 0.95 or up.position.y - stood > TALL:
			return false
		bar = up.position
		for deep: float in [0.15, 0.7, 1.2]: # stone on both sides of the opening
			var middle := Vector3(bar.x, maxf(bar.y + 0.7, stood + 1.5), bar.z) + out * deep
			var sides := [right, -right].map(func(to_side: Vector3) -> float: return middle.distance_to(arena.ray(middle, middle + to_side * 2, Arena.WORLD).get("position", Vector3.INF)))
			if sides[0] + sides[1] < BROAD:
				gap = sides[0] + sides[1]
				center = (bar - me.position).dot(right) + (sides[0] - sides[1]) / 2
				break
		if bar.y < me.position.y + (0.3 if not gap else -0.1) or not gap and eye.distance_to(hit.position) > far:
			return false
		wide = 0.08
		if gap: # a window with holes in the sill is a window still: the highest stone that is left counts, and the last
			hit.position += right * (center - (hit.position - me.position).dot(right))
			for k in range(1, int((WIDE + 0.2) / 0.15)):
				var on: Dictionary = lid.call(0.08 + k * 0.15)
				if on and on.position.y - stood > TALL: # stone as high as the player's chest and higher
					return false
				if on:
					wide = 0.08 + k * 0.15
					bar.y = maxf(bar.y, on.position.y)
			return wide < WIDE
		while wide < WIDE + 0.2:
			var on: Dictionary = lid.call(wide + 0.15)
			if not on or absf(on.position.y - bar.y) > 0.12:
				break
			wide += 0.15
		return me.is_on_floor() or wide < 1.0 or gap > 0
	return false

# Across, or up onto the top.
func plans_block() -> bool:
	past = wide + 0.52
	onto = false
	if wide < WIDE and (wide < 1.0 or gap > 0 or (me.velocity * FLAT).dot(out) > SLOW) and plans():
		return true
	past = 0.42
	onto = true
	return wide > 0.7 and plans()

# Where the player comes down, and whether there's room for the player there and on the way.
func plans() -> bool:
	var pace := me.velocity * FLAT
	var run := clampf(pace.dot(out) / (me.SPEED * me.SPRINT), 0, 1)
	long = lerpf(TIMES[0], TIMES[1], run) + maxf(bar.y - me.position.y - 1.25, 0) * 0.4 + (wide / lerpf(3.2, 6.0, run) if not onto else 0.12)
	ease_in = lerpf(1.5, 1.0, run)
	from = me.position
	var near := maxf((bar - from).dot(out), 0.05)
	var aside := clampf(pace.dot(right) * long * 0.8, -1, 1) if not gap else center
	var share := near / (near + past)
	steers = share if gap else 1.0
	over = pow(share, 1 / ease_in)
	leaves = pow((near + wide) / (near + past), 1 / ease_in) if not onto else over
	var by := (from - bar).dot(right) + aside * share / steers
	bar.y += rises * by
	bar += right * by
	if bar.y - stood > TALL:
		return false
	to = from + out * (near + past) + right * aside
	top = maxf(bar.y + EYES - me.EYES, from.y - 0.3)
	var land: Dictionary = arena.ray(Vector3(to.x, top + 0.3 if not onto else bar.y + 0.4, to.z), Vector3(to.x, stood - DEEP, to.z), Arena.SOLID)
	if not land or land.normal.y < 0.7 or not arena.is_roof(land.position + Vector3.UP * 0.1):
		return false
	to.y = maxf(land.position.y + 0.02, top - 0.5 * me.GRAVITY * pow(long * (1 - leaves), 2)) # the player falls the rest of the way as after any jump
	speed = out * clampf(pace.dot(out) * 0.9, 2.6, 6.5) + right * pace.dot(right) + Vector3.DOWN * (2 * (top - to.y) / (long * (1 - leaves)) if to.y > land.position.y + 0.1 else 0.0)
	if onto:
		speed = out * clampf(pace.dot(out) * 0.7, 0.8, 4.0)
		to.y = land.position.y + 0.02
		if absf(to.y - bar.y) > 0.15:
			return false
	# The player stands behind the railing, and gets there with the legs drawn up: up on this side, over the railing, and down
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = CapsuleShape3D.new()
	ask.shape.radius = 0.38
	ask.shape.height = 1.7
	ask.collision_mask = me.MEETS | Arena.RAILS
	ask.transform.origin = land.position + Vector3.UP * 0.95
	var space: PhysicsDirectSpaceState3D = me.get_world_3d().direct_space_state
	if not space.intersect_shape(ask, 1).is_empty():
		return false
	ask.shape.radius = 0.26
	ask.shape.height = 0.9
	ask.collision_mask = Arena.AIR | Arena.ROOF
	var high := maxf(bar.y + 0.6, from.y + 1.1)
	var goes := [from + Vector3.UP * 1.1, Vector3(from.x, high, from.z), Vector3(to.x, high, to.z), to + Vector3.UP * 0.6]
	if gap:
		goes.insert(2, Vector3(from.x, high, from.z) + out * near * 0.5 + right * center) # before the sill already in the middle
	for i in goes.size() - 1:
		ask.transform.origin = goes[i]
		ask.motion = goes[i + 1] - goes[i]
		if space.cast_motion(ask)[0] < 1:
			return false
	return true

func still() -> bool:
	return how != ""

# Something stronger wants the player: the player falls on from here, with a body again.
func let_go() -> void:
	if not how:
		return
	me.holds.end(how)
	how = ""
	me.collision_mask = me.MEETS
	if gripped:
		me.limbs.lets_go()
	me.edge.yours()

# How fast the player goes in this step, instead of walking.
func moves(delta: float) -> Vector3:
	if me.position.distance_to(at) > 0.5: # put somewhere else
		let_go()
		return me.velocity
	if t >= long:
		me.velocity = speed
		let_go()
		me.body.speed.y -= 1.9 # the player's knees take the rest
		me.neck.speed.x -= 0.7
		return speed
	t = minf(t + delta, long)
	var was := at
	at = spot(t / long)
	arena.pierce(was + Vector3.UP * 1.3, at + Vector3.UP * 1.3) # through a window
	if t / long > 0.15:
		kicks()
	return (at - me.position) / delta

func spot(u: float) -> Vector3:
	var far := pow(u, ease_in)
	var on := from.lerp(to, far)
	if steers < 1:
		on += right * (to - from).dot(right) * (smoothstep(0, steers, far) - far)
	if u < leaves:
		on.y = lerpf(from.y, top, sin(minf(u / over, 1) * PI / 2))
	else:
		var v := (u - leaves) / (1 - leaves)
		on.y = lerpf(top, to.y, v * v if not onto else smoothstep(0, 1, v))
	return on

# The boots shove back every enemy behind the railing.
func kicks() -> void:
	for e in arena.near(at + out * 0.7, 1.1):
		if e.get_instance_id() not in kicked and absf(e.position.y - to.y) < 1.8 and (e.position - at).dot(out) > 0:
			kicked.append(e.get_instance_id())
			e.stagger(out + right * randf_range(-0.3, 0.3), 8)
			arena.play("vault_boots", e.position)

# --- What the player sees ---

# How far the player leans on the hand, 0-1.
func leans() -> float:
	var u := t / long
	return smoothstep(0, 0.3, u) * (1 - smoothstep(minf(leaves + 0.1, 0.92), 1, u)) if how else 0.0

func pose() -> void:
	if not how:
		return
	var much: float = arena.hud.movement.value
	var u := t / long
	var lean := leans()
	me.head.rotation.z += LEANS.roll * lean * much
	me.head.rotation.x = maxf(me.head.rotation.x - LEANS.nod * smoothstep(0, 0.22, u) * (1 - smoothstep(minf(leaves, 0.9), 0.97, u)) * much, -1.5 - me.camera.rotation.x)
	me.head.position += me.basis.inverse() * (right * -LEANS.aside + Vector3.DOWN * 0.04) * lean * much
	var legs := smoothstep(0.1, over * 0.8, u) * (1 - smoothstep(0.9, 1, u))
	me.gun.position += Vector3(0.07, 0.1, 0.05) * legs # the arm with the gun gives way to the legs, up and out
	me.gun.rotate_object_local(Vector3.RIGHT, 0.45 * legs)
	me.gun.rotate_object_local(Vector3.BACK, -0.3 * lean)
	if how != "vault" and not fist:
		return
	var there: bool = u < leaves + 0.62 * (1 - leaves) and me.limbs.too_far(grip()) < 0.16
	if there and not gripped:
		gripped = true
		if wide == 0.0:
			arena.play("rail_palm")
		else:
			arena.play("crate_palm" if arena.map.get(arena.cell_of(bar + out * 0.12)) == "c" else "sill_palm")
		if not fist:
			me.limbs.hold_on(grip, "fist")
	elif gripped and not there and u > over and me.limbs.place.is_valid():
		me.limbs.lets_go()
	if fist:
		pistol = me.hands[1].transform
		pressed = move_toward(pressed, float(there), 1 / 60.0 / (0.12 if there else 0.2))

# Every frame, before the arms are drawn: with a pistol in each hand the left fist comes down on the railing, pistol and all.
func props() -> void:
	if how and fist and pressed > 0 and me.hands.size() > 1:
		var ahead := (out * 0.8 - right * 0.35 + Vector3.DOWN * 0.55).normalized()
		var held := Basis.looking_at(ahead, Vector3.UP)
		var hand: Vector3 = me.hands[1].get_node("right").position
		var rail := Transform3D(held.scaled_local(Vector3.ONE * 0.65), bar - right * HAND + Vector3.UP * (0.06 - rises * HAND))
		rail.origin -= rail.basis * hand
		var usual: Transform3D = me.gun.global_transform * pistol
		var e := smoothstep(0, 1, pressed)
		me.hands[1].global_transform = Transform3D(Basis(usual.basis.get_rotation_quaternion().slerp(held.get_rotation_quaternion(), e)).scaled_local(Vector3.ONE * 0.65), usual.origin.lerp(rail.origin, e))

# The glove round the railing: always the same place.
func grip() -> Transform3D:
	var on := bar - right * HAND + Vector3.DOWN * rises * HAND + out * minf(wide * 0.4, 0.2)
	return me.limbs.clenched(on + Vector3.UP * (0.02 if wide == 0.0 else 0.05), (out * 0.5 + Vector3.DOWN).normalized())

# The player's hips, for limbs.gd. base: the player's boots at this moment.
func hips(base: Vector3, part: float) -> Vector3:
	return base + Vector3.UP * me.EYES + seat_was.lerp(seat, part)

# One leg first: the right boot swings up and over while the left boot still pushes off the floor, then the left knee comes up after, and the right boot is down first.
func swings(feet: Array[Dictionary]) -> void:
	var u := t / long
	var eye: Vector3 = at + Vector3.UP * me.EYES
	var lean := smoothstep(0.05, over * 0.8, u) * (1 - smoothstep(minf(leaves + 0.12, 0.95), 1, u))
	seat_was = seat
	seat = (me.basis.z * 0.16 + Vector3.DOWN * 0.66).lerp(right * 0.22 - out * 0.12 + Vector3.DOWN * 0.52, lean * (0.4 if onto else 1.0))
	seat.y = maxf(seat.y, clears(eye + seat, 0.2) - eye.y)
	var on: Vector3 = eye + seat
	for i in 2:
		var f := feet[i]
		var side := 1.0 - i * 2
		var v := clampf((u - LAG * i) / (1 - LAG), 0, 1) # both the same way, one after the other
		var goes := over * (1 - LAG * i) # when this boot is over the edge, and when the boot is past everything
		var gone := maxf(leaves, goes + 0.05)
		var stands_: Vector3 = me.basis.x * side * 0.11 + me.basis.z * 0.05 + Vector3.DOWN * 0.78
		var keys := [[0.0, stands_], [goes * 0.45, right * 0.5 + out * 0.3 + Vector3.DOWN * 0.24], [goes, out * 0.84 + right * 0.12 + Vector3.DOWN * 0.3], [gone, out * 0.8 + Vector3.DOWN * 0.34],
			[gone + 0.45 * (1 - gone), out * 0.6 + Vector3.DOWN * 0.52], [1.0, right * side * 0.1 + out * 0.3 + Vector3.DOWN * 0.72]]
		if i == 1: # stays behind, stretched, and then the knee comes through between the arms
			keys = [[0.0, stands_], [goes * 0.4, out * -0.42 + right * -0.04 + Vector3.DOWN * 0.66], [goes, right * 0.34 + out * 0.12 + Vector3.DOWN * 0.3], [gone, right * 0.2 + out * 0.5 + Vector3.DOWN * 0.32],
				[gone + 0.5 * (1 - gone), out * 0.5 + Vector3.DOWN * 0.5], [1.0, right * side * 0.1 + out * 0.05 + Vector3.DOWN * 0.78]]
		var n := 1
		while n < keys.size() - 1 and v > keys[n][0]:
			n += 1
		var leg: Vector3 = keys[n - 1][1].lerp(keys[n][1], smoothstep(keys[n - 1][0], keys[n][0], v)) + right * side * 0.05 * lean
		var to_there: Vector3 = on + leg
		if onto: # a boot on the top, then all of the weight on that boot, and the other boot beside
			var step := bar + out * (0.3 + 0.12 * i) + right * side * 0.11
			var comes := smoothstep(over * (0.35 + 0.5 * i), over * (0.85 + 0.6 * i), u)
			to_there = (at + stands_ + Vector3.UP * me.EYES if i == 0 else from + stands_ + Vector3.UP * me.EYES).lerp(step, comes) + Vector3.UP * sin(comes * PI) * 0.2
			to_there.y = maxf(to_there.y, clears(to_there, 0.02))
		else:
			to_there.y = maxf(to_there.y, clears(to_there, 0.13))
		f.was = f.at
		f.at = f.at.lerp(to_there, smoothstep(0, 0.2, u) if i == 0 else smoothstep(0.08, 0.3, u))
		f.from = f.at - me.position
		f.down = false
		f.t = 1.0
		var level := clampf(1 + leg.y / 0.7, 0, 1) if not onto else 0.0 # the toes point up while the leg is out in front of the player
		f.tip = lerpf(f.tip, level, 0.35)
		f.yaw = lerp_angle(f.yaw, atan2(-leg.x, -leg.z) if level > 0.4 and leg.dot(out) > 0.3 else me.rotation.y, 0.35)

# How high something has to be here to stay that far over the railing. Further from the railing there's no need.
func clears(here: Vector3, room: float) -> float:
	var off := here - bar
	return bar.y + rises * off.dot(right) + room - maxf(maxf(-off.dot(out), off.dot(out) - wide) - 0.24, 0) * 2.5
