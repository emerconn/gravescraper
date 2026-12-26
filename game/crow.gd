extends "res://game/enemy.gd"
# Carrion crows, half rotten. One shot kills any of them, but they come as a flock. They circle overhead, and a few at a time
# drop down in front of you, hang there screeching for a moment, and dive at your face. Shoot it, hit it (V) or dodge (C).
# One that dives into a wall, or is knocked about, lies flapping on the floor for a while.
# Everything aims at a zombie's chest, so "position" is MID below the bird: where the feet would be of a zombie with its chest there.
# They have no body parts, so anything about those does nothing. flock.gd draws all of them at once and says who dives.

const MID := 1.1
const DAMAGE := 7
const RING := {near = 4.5, far = 8.0, low = 5.4, high = 7.6} # where they circle: how far from you, and how high above the floor
const TELL := {ahead = 6.2, up = 3.3, most = 1.5, hang = 0.55} # the warning: where, how long it may take to get there, and seconds it hangs there
const STOOP := {fast = 13.0, sure = 2.6, reach = 0.85} # a dive: closer than "sure" it can't turn any more, so you can step aside
const CLAW := 0.42 # seconds in your face
const DAZED := 1.5 # seconds on the floor
const STRAY := 6.0 # seconds out of your sight before it comes back in from the sky. Nobody else can finish a floor for you
const WING := Vector3(0.1, 0.06, -0.07) # where one grows from the body
const ARM_LONG := 0.4 # to its joint
const NECK := Vector3(0, 0.1, -0.3)
const EYE := Vector3(0.1, 0.035, 0.03) # from the middle of its head
const FEATHERS := ["1c1c24", "5f5a52"]

const MOODS := ["circle", "hover", "dive", "claw", "climb", "tumble", "down", "sit"]
const BEATS := {circle = 10.5, hover = 19.0, dive = 6.0, claw = 34.0, climb = 17.0, tumble = 24.0, down = 27.0, sit = 15.0} # of its wings

static var models := {} # built once

var mood := "circle" # hover, dive, claw, climb, tumble, down
var since := 0.0 # seconds in it
var hang := 0.0
var rest := 0.0 # before it may dive again
var ring := randf_range(RING.near, RING.far)
var high := randf_range(RING.low, RING.high)
var bearing := Vector3.FORWARD # where it hangs, as seen from you
var way := Vector3.FORWARD # of a dive
var tone := randf_range(0.8, 1.25)
var skull := randi() % 3 # 0: nothing left on its head
var flat_way := Vector3.FORWARD
var bank := 0.0
var placed := {} # part: where it is now
var ablaze := false # by a KABOOM
var screech := randf_range(0.5, 5)
var was := Vector3.ZERO # when somebody else moves it: where, and what it did
var shown := ""
var seat := [] # on the edge: where, and which way is out

# How many come at once. Floor 7 had 14 of them, which was too many (the user).
static func many(floor_number: int) -> int:
	return mini(3 + floor_number / 6, 6)

func _ready() -> void:
	add_to_group("enemies")
	add_to_group("crows")
	make_models()
	points = FLIERS.crow.points
	max_health = FLIERS.crow.health
	health = max_health
	speed = FLIERS.crow.speed * randf_range(0.88, 1.12)
	size = randf_range(1.1, 1.4)
	rising = 0
	ground = position.y
	collision_layer = Arena.ENEMY
	collision_mask = Arena.WORLD # not the fence, or they couldn't come in
	hull.shape = SphereShape3D.new()
	hull.shape.radius = 0.42 # easier to hit than it looks
	hull.position.y = MID
	add_child(hull)
	body.position.y = MID
	body.scale = Vector3.ONE * size
	add_child(body)
	pieces = [models.body.duplicate()]
	pieces[0].mesh = body # where a blade meets it, and what it breaks into
	rest = randf_range(1.0, 4.0)
	arrive()

# From far away, all from the same side.
func arrive() -> void:
	var others := get_tree().get_nodes_in_group("crows").filter(func(c: Node3D) -> bool: return c != self and c.mood == "circle")
	var from: Vector3 = others[0].position if others else arena.city.middle + random_direction() * 8 # over our own roof, so never out of a neighbour's wall
	from = (from - arena.player.position) * Vector3(1, 0, 1)
	position = arena.player.position + from.normalized() * maxf(from.length(), 34) + random_direction() * 3.5
	position.y = ground + high + randf_range(2, 5)
	velocity = -from.normalized() * speed
	turn_to("circle")
	unseen = 0

func turn_to(what: String) -> void:
	if what == "dive":
		arena.passing("dive", self, position + Vector3.UP * MID)
	mood = what
	since = 0
	hang = 0

func _physics_process(delta: float) -> void:
	since += delta
	rest -= delta
	slow -= delta
	stride += delta * BEATS[mood] * (0.6 if slow > 0 else 1.0)
	think -= delta
	if think <= 0:
		think = 0.25
		sees = position.distance_to(arena.player.position) < 40 and clear(position)
	unseen = 0.0 if sees else unseen + delta
	if unseen > STRAY and not arena.over:
		arrive()
	if held > 0:
		held -= delta
		velocity = velocity.lerp(((held_at - position) * 5).limit_length(14), 1 - exp(-6 * delta))
		body.rotation += spin * delta
		mood = "tumble"
		since = 0
	else:
		if arena.debt.phase == "hush" and mood in ["circle", "climb", "hover", "dive"] and arena.debt.edges:
			sits_down()
		call(mood, delta)
	if is_queued_for_deletion():
		return
	if position.y + MID > ground + Arena.WALL_H + 0.8 and mood in ["circle", "climb"]:
		position += velocity * delta # nothing up there to run into
	else:
		var before := velocity
		move_and_slide()
		if get_slide_collision_count():
			bump(before)
			if is_queued_for_deletion():
				return
	pose(delta)

func shows() -> Array:
	return [MOODS.find(mood), 0]

func show_as(a: int, _b: int, delta: float) -> void:
	if MOODS[a % MOODS.size()] != mood:
		turn_to(MOODS[a % MOODS.size()])
	shown = mood
	since += delta
	stride += delta * BEATS[mood]
	velocity = velocity.lerp(((position - was) / delta).limit_length(20), 0.3)
	was = position
	pose(delta)

func disturbed() -> bool:
	return held > 0 or mood == "tumble" and shown != "tumble"

func calm() -> bool:
	return held <= 0 and mood in ["circle", "climb"]

func taken_over() -> void:
	if not disturbed() and mood != "circle":
		leave()

# Nothing between a bird here and your eyes.
func clear(from: Vector3) -> bool:
	return arena.ray(from + Vector3.UP * MID, arena.player.camera.global_position, Arena.WORLD).is_empty()

func pace() -> float:
	return (1 + frenzy * 0.3) * (0.5 if slow > 0 else 1.0)

# --- What it does ---

func circle(delta: float) -> void:
	var off: Vector3 = (position - arena.flock.middle) * Vector3(1, 0, 1)
	var out := off.normalized()
	var want: Vector3 = out.cross(Vector3.UP) * arena.flock.turn * speed + out * (ring + sin(stride * 0.11) - off.length()) * 1.1
	want.y = (ground + high - MID + sin(stride * 0.17) * 0.8 - position.y) * 0.9
	velocity = velocity.move_toward(want.limit_length(speed * 1.35) * pace(), 11 * delta)
	screech -= delta
	if screech <= 0:
		screech = randf_range(4, 11)
		arena.play("caw", position + Vector3.UP * MID, randf_range(0.92, 1.08))

# Only from in front of you, where you can see it coming.
func may_dive() -> bool:
	var to: Vector3 = (position - arena.player.position) * Vector3(1, 0, 1)
	return mood == "circle" and rest <= 0 and to.length() < RING.far + 3 and to.normalized().dot(-arena.player.basis.z) > 0.6 \
		and clear(spot(ahead(to)))

# Halfway to the middle of your view.
func ahead(to: Vector3) -> Vector3:
	return (to.normalized() - arena.player.basis.z).normalized()

func spot(from: Vector3) -> Vector3:
	return arena.player.position + from * TELL.ahead + Vector3.UP * (TELL.up - MID)

func warn() -> void:
	turn_to("hover")
	bearing = ahead((position - arena.player.position) * Vector3(1, 0, 1))

func hover(delta: float) -> void:
	var to := spot(bearing) - position
	velocity = velocity.move_toward((to * 3.4).limit_length(11), 34 * delta)
	if to.length() < 1.1 or since > TELL.most:
		if hang == 0:
			arena.play("crow_warn", position + Vector3.UP * MID)
		hang += delta
	if hang > TELL.hang:
		if arena.over or arena.player.down or arena.player.leech or not clear(position): # your face is taken
			leave()
			return
		way = (arena.player.camera.global_position - position - Vector3.UP * MID).normalized()
		turn_to("dive")

func dive(delta: float) -> void:
	var to: Vector3 = arena.player.camera.global_position + Vector3.DOWN * 0.12 - position - Vector3.UP * MID
	if to.length() > STOOP.sure:
		way = way.slerp(to.normalized(), 1 - exp(-6 * delta))
	velocity = way * minf(3 + since * 32, STOOP.fast) * pace()
	if to.length() < STOOP.reach and arena.player.dodged > arena.player.DODGE.safe and not arena.over:
		var me = arena.player
		me.hurt(int(DAMAGE * (1 + frenzy * 0.5)), position)
		me.neck.speed += Vector3(randf_range(1.5, 3), randf_range(-2, 2), randf_range(-3, 3))
		arena.play("peck", position + Vector3.UP * MID)
		feathers(8, 0.5)
		turn_to("claw")
	elif way.dot(to) < 0 or since > 1.5: # past you
		leave()

# All wings and claws, right in front of your eyes.
func claw(_delta: float) -> void:
	var eye: Transform3D = arena.player.camera.global_transform
	velocity = Vector3.ZERO
	var to := eye * Vector3(sin(stride) * 0.1, 0.06 + cos(stride * 0.7) * 0.06, -0.62)
	var wall: Dictionary = arena.ray(eye.origin, to - eye.basis.z * 0.3, Arena.WORLD)
	if wall: # your nose is against it
		to = eye.origin.lerp(wall.position, 0.5)
	position = position.lerp(to + Vector3.DOWN * MID, 0.45)
	if since > CLAW or arena.over or arena.player.down:
		velocity = -eye.basis.z * 3 + Vector3.UP * 4
		leave()

# Up and away, over whatever is there.
func leave() -> void:
	turn_to("climb")
	rest = randf_range(2.5, 5.5)

func climb(delta: float) -> void:
	var under := position.y + MID < ground + 0.6 # fell off: straight up the way it came, or it's stuck below the floor
	var on := Vector3.ZERO if under else (velocity * Vector3(1, 0, 1)).normalized() * 5.5
	velocity = velocity.move_toward((on + Vector3.UP * 6.5) * pace(), 26 * delta)
	if position.y + MID > ground + RING.low - 0.6:
		turn_to("circle")

# When it goes quiet (debt.gd) they come down on the parapet and look out over it, at what's on its way up.
func sits_down() -> void:
	var near: Array = arena.debt.edges.filter(func(e: Array) -> bool: return Vector2(e[2].x - position.x, e[2].z - position.z).length() < 14)
	var e: Array = (near if near else arena.debt.edges).pick_random()
	var out := Vector3(e[1].x, 0, e[1].y)
	seat = [e[2] + out * 0.3 + out.cross(Vector3.UP) * randf_range(-0.7, 0.7) + Vector3.UP * (Arena.PARAPET_H + 0.24 * size - MID), out]
	turn_to("sit")

func sit(delta: float) -> void:
	var to: Vector3 = seat[0] - position
	velocity = velocity.move_toward((to * 4).limit_length(13), 40 * delta) if to.length() > 0.05 else Vector3.ZERO
	if arena.debt.phase != "hush":
		leave()

# Out of control in the air.
func tumble(delta: float) -> void:
	velocity.y -= 13 * delta
	body.rotation += spin * delta
	if impact and since > 0.8:
		hurt(impact) # flung this hard, it comes apart by itself
	elif since > 1.2:
		leave()

# On its back on the floor.
func down(delta: float) -> void:
	velocity = Vector3(move_toward(velocity.x, 0, 9 * delta), velocity.y - 18 * delta, move_toward(velocity.z, 0, 9 * delta))
	if is_on_floor() and randf() < 0.09: # flops about
		velocity += Vector3(randfn(0, 1.2), 1.8, randfn(0, 1.2))
		spin.y = randf_range(-6, 6)
		arena.play("flutter", position)
	if since > DAZED:
		velocity.y = 3.5
		leave()

func bump(before: Vector3) -> void:
	if mood == "dive" and before.length() > 6 or mood == "tumble":
		var hard := before.length()
		if impact and held <= 0:
			hurt(impact)
			return
		if held > 0:
			return
		arena.play("crop", position)
		if hard > 5:
			feathers(12, 0.6)
			arena.spray(middle(), -before.normalized(), 0.4)
		velocity = before.bounce(get_slide_collision(0).get_normal()) * 0.25
		if is_on_floor():
			turn_to("down")
		else:
			turn_to("tumble")
			spin = random_direction() * 9

# --- How it moves ---

# Works out where every part of it is. The wings row: the arm leads, the tip follows, folds on the way up and spreads on the way
# down, and the body rides up on every stroke.
func pose(delta: float) -> void:
	var fast := velocity.length()
	var heading := velocity * Vector3(1, 0, 1)
	var before := flat_way
	if heading.length() > 0.5:
		flat_way = heading.normalized()
	bank = lerpf(bank, clampf(before.signed_angle_to(flat_way, Vector3.UP) / delta * 0.55, -1.1, 1.1), 0.12)
	var facing_you := eyes_of_prey() - body.global_position
	var fold := 0.0
	var work := 1.0
	var legs := 1.35 # tucked in behind it
	var to := body.quaternion
	match mood:
		"circle", "climb":
			work = clampf(sin(since * 0.9 + ring * 7) * 2.4 + 0.9, 0, 1) if mood == "circle" else 1.0 # glides now and then
			to = turned(flat_way, asin(clampf(velocity.y / maxf(fast, 0.1), -0.8, 0.8)) * 0.8 + 0.1, bank)
		"hover": # upright, claws first
			var near := clampf(hang * 5, 0, 1)
			to = turned(facing_you, lerpf(0.0, 0.75, near), 0)
			legs = lerpf(1.2, -0.7, near)
		"dive":
			var tucked := smoothstep(0, 0.16, since)
			fold = tucked
			work = 1 - tucked
			to = turned(velocity, 0, 0)
			if facing_you.length() < 3: # opens up just before it hits
				fold = 0.35
				legs = -0.9
		"claw":
			to = turned(facing_you, 0.7 + sin(stride * 0.8) * 0.25, sin(stride * 0.6) * 0.5)
			legs = -0.6 + sin(stride * 1.4) * 0.5
		"sit":
			var there := 1 - clampf(fast / 2, 0, 1)
			work = 1 - there
			fold = there
			to = turned(heading if there < 0.5 or not seat else seat[1], 0.55 * there, 0)
			legs = 1.35 * (1 - there)
		"down":
			body.rotation.y += spin.y * delta
			to = Quaternion.from_euler(Vector3(0.2, body.rotation.y, PI - 0.3))
			work = 0.8 if fmod(since, 0.7) < 0.45 else 0.15
			legs = 0.4 + sin(stride * 1.3) * 0.6
	if mood != "tumble":
		body.quaternion = body.quaternion.slerp(to, 0.32 if mood != "circle" else 0.2)
	if work > 0.46 and mood not in ["down", "tumble", "sit"] and facing_you.length_squared() < 49 and fmod(stride, TAU) < delta * BEATS[mood] * (0.6 if slow > 0 else 1.0):
		arena.play("feathers", body.global_position, 1.23 if mood == "claw" else 0.93)
	var t := stride + 0.45 * sin(stride) # down faster than up
	var lift := sin(t)
	var rises := cos(t)
	body.position.y = MID - lift * 0.075 * work * size
	var here := body.global_transform
	placed.clear()
	placed.body = here
	placed.legs = here * Transform3D(Basis(Vector3.RIGHT, legs), Vector3(0, -0.09, 0.02))
	var look_at_you := (here.basis.inverse() * facing_you).normalized()
	look_at_you.z = minf(look_at_you.z, -0.35)
	var head := here * Transform3D(Basis.looking_at(look_at_you.normalized()), NECK)
	placed["head%d" % mini(skull, 1)] = head
	var wide := 1.7 if mood in ["hover", "dive", "claw"] else 1.2
	placed.eyes = head * Transform3D(Basis.from_scale(Vector3(1.1, wide, wide)), Vector3(0, EYE.y, EYE.z) * (1 - wide))
	placed.gut = here
	for side: float in [-1, 1]:
		var up := 0.2 + lift * 0.95 * work - fold * 0.1
		var tip := (-0.95 * maxf(rises, 0) + 0.3 * maxf(-rises, 0)) * work - 0.12 - fold * 0.05
		var back := 0.08 + 0.3 * maxf(rises, 0) * work + fold * 0.85
		var tip_back := 0.12 + 0.35 * maxf(rises, 0) * work + fold * 1.25
		var arm := here * Transform3D(Basis(Vector3.BACK, up * side) * Basis(Vector3.UP, -back * side) * Basis(Vector3.RIGHT, -0.3 * rises * work), Vector3(WING.x * side, WING.y, WING.z))
		var n := int(side > 0)
		placed["arm%d" % n] = arm
		placed["tip%d" % n] = arm * Transform3D(Basis(Vector3.BACK, tip * side) * Basis(Vector3.UP, -tip_back * side), Vector3(ARM_LONG * side, 0, 0))

static func turned(to: Vector3, pitch: float, roll: float) -> Quaternion:
	if to.length() < 0.05:
		to = Vector3.FORWARD
	to = to.normalized()
	var b := Basis.looking_at(to, Vector3.UP if absf(to.y) < 0.98 else Vector3.RIGHT)
	return (b * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)).get_rotation_quaternion()

# --- What you do to it ---

func hurt(amount: int, _head := false) -> void:
	if health <= 0:
		return
	recent = amount
	health -= amount
	if health <= 0:
		arena.by_itself(die)

func die() -> void:
	health = 0
	remove_from_group("enemies")
	remove_from_group("crows")
	arena.flock.rest() # you get a moment before the next one
	collision_layer = 0
	hide()
	if not placed:
		pose(0.016)
	var off := kick * 0.8 if kick else away() * clampf(recent * 0.03, 1.5, 6)
	arena.spray(middle(), away(), 1.3)
	arena.play("squawk", position + Vector3.UP * MID)
	if cold > 0.5: # brittle
		arena.play("shatter", position, 1.5)
		arena.burst(middle(), Color("a8f0ff"), 24)
	if sliced: # its head and a wing go one way, and the rest beats on with the other
		feathers(20, 1.1)
		var n := randi() % 2
		var side := body.global_basis.x.normalized() * (n * 2 - 1)
		drop(["head%d" % mini(skull, 1)], velocity * 0.6 + side * 1.5 + Vector3.UP * 4)
		drop(["arm%d" % n, "tip%d" % n], velocity * 0.5 + side * 3.5 + Vector3.UP * 2)
		flutter(drop(["body", "legs", "arm%d" % (1 - n), "tip%d" % (1 - n)], velocity * 0.7 - side * 1.5), n)
	elif not ablaze and (kick or recent >= 60 or randf() < 0.2): # nothing left of it but bits
		feathers(24, 1.4)
		arena.spray(middle(), (away() + Vector3.UP).normalized(), 1.8)
		arena.play("pluck", position)
		shatter_piece(pieces[0], 3)
		for n in 2:
			drop(["arm%d" % n, "tip%d" % n], off + random_direction() * 4 + Vector3.UP * 3)
		drop(["head%d" % mini(skull, 1)], off + random_direction() * 3 + Vector3.UP * 4)
	else:
		feathers(14, 0.9)
		var torn := randi() % 3 # a wing, or it only drops
		var whole := ["body", "head%d" % mini(skull, 1), "legs"]
		for n in 2:
			if n == torn:
				drop(["arm%d" % n, "tip%d" % n], off + random_direction() * 3 + Vector3.UP * 3)
			else:
				whole.append_array(["arm%d" % n, "tip%d" % n])
		var falls := drop(whole, velocity * 0.6 + off)
		flutter(falls, torn)
		if ablaze:
			arena.city.kaboom.kindle(falls, 6.0)
	queue_free()
	arena.enemy_died(self)

# Some of its parts, falling together.
func drop(names: Array, how_fast: Vector3) -> RigidBody3D:
	var from: Transform3D = placed[names[0]]
	var m := MeshInstance3D.new()
	m.mesh = models[names[0]].mesh
	for name: String in names.slice(1):
		var other := MeshInstance3D.new()
		other.name = name
		other.mesh = models[name].mesh
		other.material_override = arena.gib_look()
		other.transform = from.affine_inverse() * placed[name]
		m.add_child(other)
	return arena.gib_body(m, from, m.mesh.get_aabb(), how_fast)

# Still beating what wings it has left, all the way down. With one gone it spins round the other and bleeds where that was.
func flutter(b: RigidBody3D, torn: int) -> void:
	var m: MeshInstance3D = b.get_children().filter(func(c: Node) -> bool: return c is MeshInstance3D)[0]
	b.linear_damp = 0.7
	if torn < 2:
		var side := torn * 2 - 1.0
		b.angular_velocity = Vector3(randf_range(-3, 3), -side * randf_range(13, 20), randf_range(-3, 3))
		var stump := Arena.mesh_box(Vector3(0.1, 0.09, 0.13), Arena.matte(Color("7a1414")), Vector3(side * 0.12, 0.05, -0.05))
		m.add_child(stump)
		arena.bleed(m, stump.position, Vector3(side, 0.3, 0), 1.6)
	var arms := []
	for n in 2:
		var arm := m.get_node_or_null("arm%d" % n)
		if arm:
			m.get_node("tip%d" % n).reparent(arm)
			arms.append([arm, n * 2 - 1])
	var beat := b.create_tween()
	for k in 9: # weaker and weaker
		for arm: Array in arms:
			beat.parallel().tween_property(arm[0], "rotation:z", (0.9 if k % 2 else -0.7) * (1 - k / 9.0) * arm[1], 0.09 + k * 0.012)
		beat.tween_interval(0.001)

func feathers(amount: int, power: float) -> void:
	for tone_of: String in FEATHERS:
		var b = arena.burst(middle(), Color(tone_of), amount, 0.05)
		b.slowest = 0.6
		b.fastest = 2.0 + power * 3.5
		b.damping = 4.5
		b.gravity = -0.9 # they float down
		b.smallest = 0.3
		b.life = 2.6

func halve(_off: Vector3, _normal: Vector3, _way: Vector3, _hurts: int, _fast: float) -> void:
	sliced = true
	hurt(health)

func launch(dir: Vector3, power: float) -> void:
	held = 0
	dir.y = 0
	velocity = dir.normalized() * power + Vector3.UP * minf(power * 0.4, 6)
	spin = random_direction() * 13
	turn_to("tumble")
	feathers(5, 0.4)

func stagger(from: Vector3, power: float) -> void:
	launch(from, power)

func grab(at: Vector3) -> void:
	held = HELD_TIME
	held_at = at + random_direction() * randf_range(0.5, 1.6) - Vector3.UP * MID
	spin = random_direction() * randf_range(5, 11)

func chill(amount: float, hit: int, _power: int) -> void:
	cold += amount * 4
	slow = 1.5
	hurt(hit)

func swept(from: Vector3) -> void: # it falls out of the sky, on fire
	velocity = from * 16 + Vector3.UP * 3
	ablaze = true
	hurt(health)

func nail(_dir: Vector3, _fuse: float, _power: int) -> void: pass
func struck(_from: Vector3, _dir: Vector3) -> Dictionary: return {}
func is_head(_at: Vector3) -> bool: return false
func clings_on(_amount: int, _chance := CLING, _waist := false, _way := Vector3.ZERO) -> bool: return false
func wound(_i: int, _at: Vector3, _power: int) -> void: pass
func maul(_hit: Dictionary, _s: Dictionary, _dir: Vector3, _force: float) -> void: pass
func slice(_plane: Plane, _way: Vector3) -> void: pass
func gash(_plane: Plane, _way: Vector3) -> void: pass
func blow_apart(_chance: float) -> void: pass
func sever(_i: int, _speed_now: Vector3) -> void: pass
func lose(_i: int) -> void: pass
func limp(_joined := true) -> void: pass
func shove(_speed_now: Vector3) -> void: pass

# --- What it looks like ---

static func make_models() -> void:
	if models:
		return
	models.body = sculpt(Vector3(0.27, 0.27, 0.72), Vector3i(5, 5, 13), torso)
	models.legs = sculpt(Vector3(0.24, 0.24, 0.18), Vector3i(5, 5, 4), claws)
	for n in 2:
		models["head%d" % n] = sculpt(Vector3(0.21, 0.21, 0.44), Vector3i(4, 4, 8), beak.bind(n == 0))
		var arm := sculpt(Vector3(ARM_LONG + 0.04, 0.1, 0.44), Vector3i(8, 2, 8), inner.bind(n))
		var tip := sculpt(Vector3(0.6, 0.05, 0.44), Vector3i(11, 1, 8), outer.bind(n))
		models["arm%d" % n] = moved(arm, Vector3((ARM_LONG / 2) * (n * 2 - 1), 0, 0.13))
		models["tip%d" % n] = moved(tip, Vector3(0.29 * (n * 2 - 1), -0.022, 0.13))
	var eyes := Node3D.new()
	for side: float in [-1, 1]:
		eyes.add_child(Arena.mesh_box(Vector3(0.03, 0.055, 0.055), Arena.glow(Color("ff1408"), 1.6), EYE * Vector3(side, 1, 1)))
	models.eyes = {mesh = Arena.merge(eyes).mesh}
	eyes.free()
	models.gut = {mesh = Arena.box_mesh(Vector3(0.13, 0.1, 0.24)).duplicate()} # something still burns in there. It's what you see of them from below
	models.gut.mesh.material = Arena.glow(Color("c01808"), 1.1)

# As in bodies.gd: a colour for every block, or null for none.
static func sculpt(size: Vector3, d: Vector3i, painter: Callable) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(d)
	var m := {size = size, dims = d, solid = PackedByteArray(), paint = PackedColorArray(), root = Vector3.ZERO}
	m.solid.resize(d.x * d.y * d.z)
	m.paint.resize(m.solid.size())
	for i in m.solid.size():
		var color: Variant = painter.call(Vector3i(i % d.x, i / d.x % d.y, i / (d.x * d.y)), rng)
		if color != null:
			m.solid[i] = 1
			var shade := rng.randf_range(0.78, 1.2)
			m.paint[i] = Color(color.r * shade, color.g * shade, color.b * shade)
	m.full = m.solid.count(1)
	m.mesh = Gore.mesh_of(Gore.arrays(Gore.snapshot(m, m.solid)))
	return m

# So a wing turns where it's joined on.
static func moved(m: Dictionary, by: Vector3) -> Dictionary:
	var tool := SurfaceTool.new()
	tool.append_from(m.mesh, 0, Transform3D(Basis(), by))
	m.mesh = tool.commit()
	return m

static func torso(c: Vector3i, rng: RandomNumberGenerator) -> Variant:
	var side := absi(c.x - 2)
	if c.z > 8: # the tail, a ragged fan
		return null if c.y != 2 or side > (1 if c.z < 10 else 2) or c.z == 12 and c.x % 2 or rng.randf() < 0.08 else Color(FEATHERS[0])
	if c.z < 2 and (side > 1 or c.y < 2 or side == 1 and c.y == 4):
		return null
	if c.z > 6 and (side > 1 or c.y in [0, 4]) or side == 2 and c.y in [0, 4] or c.z == 2 and c.y == 0:
		return null
	if c.x == 0 and c.z in [3, 4, 5, 6] and c.y in [1, 2]: # ribs
		return Color("a89c7c") if c.z % 2 else Color("6a1010")
	if c.y == 0 and side < 2:
		return Color("7a1814") if rng.randf() < 0.6 else Color("2a0a0a") # hollowed out
	if rng.randf() < 0.07:
		return Color("7a1a14")
	return Color(FEATHERS[1]) if c.y > 2 and c.z > 0 and c.z < 6 or c.y == 1 else Color(FEATHERS[0])

static func beak(c: Vector3i, rng: RandomNumberGenerator, bare: bool) -> Variant:
	var side := c.x in [0, 3]
	if c.z < 4: # hooked, and hanging open
		if side or c.y == 3 or c.z == 0 and c.y != 1 or c.z == 1 and c.y != 1 and c.y != 2 or c.y == 0 and c.z < 2:
			return null
		return Color("4a1010") if c.y == 0 else Color("8a7c5c") if c.z else Color("5c523c")
	if side and (c.y in [0, 3] or c.z == 7) or c.z == 7 and c.y == 3:
		return null
	if bare:
		return Color("a89c7c") if rng.randf() < 0.85 else Color("7a1414")
	return Color("6e1a16") if rng.randf() < 0.12 else Color(FEATHERS[0])

# The arm: bone and sinew in front, and what feathers it has left behind that. The left one is worse.
static func inner(c: Vector3i, rng: RandomNumberGenerator, n: int) -> Variant:
	if c.z < 2:
		if c.y == 1 and c.z == 1:
			return null
		if n == 0 and c.x < 6: # down to the bone, with sinew round the joints
			return Color("8f8566") if c.x > 0 and c.x < 5 else Color("5a1512")
		return Color("5a1512") if rng.randf() < 0.1 else Color(FEATHERS[0])
	if c.y == 1 or c.z == 7 and c.x % 3 == n or rng.randf() < ((0.24 if n == 0 else 0.07) if c.z > 2 else 0.0):
		return null
	return Color(FEATHERS[1]) if c.z < 4 else Color(FEATHERS[0])

# The hand: long feathers like fingers.
static func outer(c: Vector3i, rng: RandomNumberGenerator, n: int) -> Variant:
	var out := c.x if n else 10 - c.x # from the joint
	if c.z == 0 and out < 6:
		return Color("8f8566") if n == 0 and out < 3 else Color("5a1512") if rng.randf() < 0.15 else Color(FEATHERS[0])
	if out > 4 and (c.z % 2 or out > [8, 9, 10, 10, 9, 8, 7, 6][c.z] or c.z == (4 if n == 0 else 9)): # one is missing
		return null
	if out <= 4 and c.z == 7 and out % 2 or rng.randf() < 0.04:
		return null
	return Color(FEATHERS[1]) if c.z == 1 or out < 2 and c.z < 4 else Color(FEATHERS[0])

static func claws(c: Vector3i, _rng: RandomNumberGenerator) -> Variant:
	if c.y > 0:
		return Color("6b5d38") if c.x in [1, 3] and c.z == 2 else null
	return Color("8a7a4a") if c.x in [1, 3] else Color("2a2018") if c.z == 0 else null
