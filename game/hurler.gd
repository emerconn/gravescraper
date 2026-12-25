extends "res://game/brute.gd"
# The boss of floor 10. It has four arms, and each can hold somebody: it goes for the nearest zombie, snatches up whoever else is
# near, hoists them all over its head and throws them at you, one right after another (the user wanted four arms, and all of it
# faster). With too few in reach it takes bodies, or pulls new ones out of the floor.
# Shoot what it's holding and it drops that one, and staggers when its hands are empty. Without arms it can't throw at all.

const ARMS := [3, 5, 11, 12] # the usual two, and a second pair below them
const SEEK := 13.0 # how far it looks for one
const SNATCH := 3.4 # and how far it reaches for the others, once it has that one
const LEAST := 2 # it wants at least this many before it throws, one more every ten floors
const CROWD := 16 # but with so many alive it digs up nobody
const EVERY := 2.4 # seconds between two rounds
const LIFT := 0.6 # seconds to get them over its head
const THROW := 0.95 # and when the first one goes
const NEXT := 0.27 # and each one after it
const REST := 0.45 # and it's done
const FAST := 24.0 # metres a second
const HURTS := 26

var prey: Node3D # what it's going for
var burden: Array[Dictionary] = [] # what it has in its hands: who, whether they were alive, which arm, and when it goes
var hoisting := -1.0 # seconds since it took hold
var chasing := 0.0
var way_there: Array[Vector2i] = []
var look_again := 0.0

func _ready() -> void:
	super()
	charge = 2.0
	own = 15
	pieces.resize(own)
	loose.resize(own)
	var spine: Node3D = pieces[0].node
	var chest: Vector3 = Bodies.shape(kind, "chest")[0]
	for i in 2:
		var arm := part(11 + i, "arm%d" % i, spine, Vector3((i * 2 - 1.0) * (chest.x / 2 + 0.02), chest.y - 0.42, -0.04), Vector3(0, -0.14, 0), Vector3(0, 0.14, 0), 3, 1.3)
		part(13 + i, "hand%d" % i, arm, Vector3(0, -ARM, 0), Vector3(0, -0.19, 0), Vector3(0, 0.19, 0), 3, 1.1)
	hunch = 0.35
	lame = -1
	carry = 3
	pieces[1].mesh.add_child(Bodies.prop("sack", [["8a7650", Vector3(0.4, 0.4, 0.4), Vector3(0, 0.02, 0.01)], ["7a6845", Vector3(0.3, 0.09, 0.3), Vector3(0, 0.25, 0.02)], ["6b5a3a", Vector3(0.12, 0.12, 0.12), Vector3(0.03, 0.33, 0.03), Vector3(0.2, 0, 0.4)],
		["3a2c1a", Vector3(0.42, 0.045, 0.42), Vector3(0, -0.16, 0.01)], ["120a08", Vector3(0.1, 0.075, 0.02), Vector3(-0.078, 0.05, -0.198)], ["120a08", Vector3(0.1, 0.075, 0.02), Vector3(0.078, 0.05, -0.198)], ["5a1010", Vector3(0.16, 0.12, 0.02), Vector3(0.02, -0.08, -0.2)]]))
	for e in eyes: # out through the holes
		e.position.z -= 0.045
	var gear := [["241610", Vector3(0.5, 0.6, 0.03), Vector3(0, -0.12, -0.33)], ["241610", Vector3(0.09, 0.5, 0.03), Vector3(-0.27, 0.16, -0.31), Vector3(0, 0, -0.35)], ["241610", Vector3(0.09, 0.5, 0.03), Vector3(0.27, 0.16, -0.31), Vector3(0, 0, 0.35)], ["5a1010", Vector3(0.24, 0.3, 0.035), Vector3(0.06, -0.14, -0.332)]]
	for k in 9: # a chain across, and hooks on its back
		gear.append(["6a7076", Vector3(0.075, 0.045, 0.035), Vector3(-0.36 + k * 0.09, 0.26 - k * 0.055, -0.35), Vector3(0, 0, -0.55 + (0.6 if k % 2 else 0.0))])
	for side: float in [-1, 0, 1]:
		gear.append(["6a7076", Vector3(0.03, 0.3, 0.03), Vector3(side * 0.26, 0.0, 0.34)])
		gear.append(["9aa2a8", Vector3(0.03, 0.03, 0.13), Vector3(side * 0.26, -0.14, 0.4)])
		gear.append(["9aa2a8", Vector3(0.03, 0.1, 0.03), Vector3(side * 0.26, -0.1, 0.46)])
	pieces[0].mesh.add_child(Bodies.prop("butcher", gear))

func can_throw() -> bool:
	return not crawling and not free_arms().is_empty()

func free_arms() -> Array:
	return ARMS.filter(func(i: int) -> bool: return not armless(i) and not burden.any(func(l: Dictionary) -> bool: return l.arm == i))

func facing() -> Vector3:
	return prey.position if is_instance_valid(prey) and hoisting < 0 else arena.player.position

# Where its business takes it: null when it has none, and no direction at all while it stands and lifts.
func errand(delta: float) -> Variant:
	if not is_instance_valid(prey):
		prey = null
	if hoisting < 0 and not can_throw() or crawling:
		drop()
		return null
	if hoisting >= 0:
		hoist(delta)
		return Vector3.ZERO
	charge -= delta
	if charge > 0:
		return null
	if not prey:
		prey = find()
		chasing = 0
		look_again = 0
		if not prey:
			prey = dig_up(0)
	chasing += delta
	if chasing > 5 or not suits(prey): # it got away
		prey = null
		charge = 0.5
		return null
	var to := (prey.position - position) * Vector3(1, 0, 1)
	if to.length() < 1.7 * size:
		take_hold()
		return Vector3.ZERO
	look_again -= delta
	if look_again <= 0:
		look_again = 0.25
		way_there = arena.path(position, prey.position)
	if way_there.size() > 2:
		to = (arena.cell_center(way_there[1].x, way_there[1].y) - position) * Vector3(1, 0, 1)
		if to.length() < 0.5:
			way_there.remove_at(0)
	return to.normalized() * 1.5

func suits(e: Node3D) -> bool:
	return is_instance_valid(e) and not e.is_queued_for_deletion() and e.rising <= 0 and e.kind not in ["leech", "brute", "crow"] and not e.boss and e.held <= 0 and not e.stake and e.toss_time <= 0 and (e.health > 0 or e.parts) and absf(e.position.y - position.y) < 1.5

func find() -> Node3D:
	for group: String in ["enemies", "bodies"] if not arena.coop or not arena.coop.net.others() else ["enemies"]: # bodies lie somewhere else for everybody
		var near: Array = arena.near(position, SEEK, group).filter(func(e) -> bool: return e != self and suits(e))
		if near:
			near.sort_custom(func(a, b) -> bool: return a.position.distance_squared_to(position) < b.position.distance_squared_to(position))
			return near[0]
	return null

# Straight out of the floor by the neck.
func dig_up(k: int) -> Node3D:
	var e: Node3D = arena.make_enemy("walker")
	e.position = position - (basis.z * 1.2).rotated(Vector3.UP, k * 1.3)
	arena.game.add_child(e)
	arena.alive += 1
	e.points = 20
	e.unearth()
	if arena.coop:
		arena.coop.born(e, arena.coop.net.me, -1)
	arena.dig(e.position, 1.2)
	return e

# One in the first hand, and in the others whoever is close enough.
func take_hold() -> void:
	hoisting = 0
	strike = 9.0
	take(prey)
	prey = null
	for group: String in ["enemies", "bodies"] if not arena.coop or not arena.coop.net.others() else ["enemies"]:
		for e: Node3D in arena.near(position, SNATCH * size, group):
			if free_arms() and e != self and suits(e):
				take(e)
	while burden.size() < LEAST + arena.wave / 20 and free_arms() and arena.alive < CROWD:
		take(dig_up(burden.size()))
	arena.play("grasp", position, 0.8)
	if burden.any(func(l: Dictionary) -> bool: return l.alive):
		arena.play("scream", position + Vector3.UP * 2, 1.1, -5)

func take(e: Node3D) -> void:
	var arm: int = free_arms()[0]
	burden.append({who = e, alive = e.health > 0, arm = arm, goes = THROW + burden.size() * NEXT})
	e.grab(grip(arm))
	e.orbit = Vector3.ZERO

# Under a fist, by the neck.
func grip(arm: int) -> Vector3:
	return pieces[lower_of(arm)].mesh.global_transform * Vector3(0, -0.26, 0) + Vector3.DOWN * 0.3

func hoist(delta: float) -> void:
	var before := hoisting
	hoisting += delta
	if before < 0.12 and hoisting >= 0.12:
		arena.play("hoist", position, 0.8)
		arena.play("heave", position)
	var last := THROW
	for l: Dictionary in burden.duplicate():
		if l.has("gone"):
			last = maxf(last, l.goes)
			continue
		var e: Variant = l.who # it may have been freed
		if not is_instance_valid(e) or e.is_queued_for_deletion() or e.held <= 0 or l.alive and e.health <= 0 or armless(l.arm): # shot out of its hand, or taken
			let_loose(e)
			if is_instance_valid(e):
				e.held = 0
			burden.erase(l)
			jolt += Vector3(0.35, randf_range(-0.4, 0.4), 0.2)
			if burden.is_empty(): # all for nothing
				hoisting = -1
				charge = EVERY + 1.5
				reeling = 1.0
				push = basis.z * 2.5
				arena.play("defiance", position, 0.74)
				return
			continue
		last = maxf(last, l.goes)
		if hoisting >= l.goes:
			l.gone = true
			throw_it(e)
			continue
		e.held = 1.0
		e.held_at = grip(l.arm)
		carry_it(e)
	if hoisting >= last + REST:
		hoisting = -1
		burden.clear()
		charge = EVERY

# Dangling from its fist by the neck, kicking while it's alive.
func carry_it(e: Node3D) -> void:
	if not e.parts:
		return
	var torso: RigidBody3D = e.parts[0]
	var pull: Vector3 = (e.held_at - torso.position) * 16
	var turning: Quaternion = (basis.orthonormalized().get_rotation_quaternion() * torso.global_basis.get_rotation_quaternion().inverse()).normalized()
	torso.linear_velocity = pull.limit_length(18)
	torso.angular_velocity = turning.get_axis().normalized() * wrapf(turning.get_angle(), -PI, PI) * 9 if turning.get_angle() > 0.02 else Vector3.ZERO
	for b: RigidBody3D in e.parts:
		b.gravity_scale = 0.35
		b.sleeping = false
		if b != torso:
			b.linear_velocity = b.linear_velocity.lerp(torso.linear_velocity, 0.12)
	if e.health > 0 and randf() < 0.35:
		e.parts.pick_random().apply_central_impulse(random_direction() * 6)

func let_loose(e: Variant) -> void:
	if is_instance_valid(e):
		for b: RigidBody3D in e.parts:
			b.gravity_scale = 1

func calm() -> bool:
	return hoisting < 0 and super()

# At where you'll be if you just keep going, and it comes down on you.
func throw_it(e: Node3D) -> void:
	let_loose(e)
	var me = arena.player
	var from: Vector3 = e.parts[0].position if e.parts else e.position
	var time := maxf(from.distance_to(me.position) / FAST, 0.2)
	var to: Vector3 = me.position + Vector3.UP * 1.0 + Vector3(me.velocity.x, 0, me.velocity.z) * time * 0.5 - from
	e.hurl(Vector3(to.x / time, to.y / time + 4.9 * time, to.z / time), HURTS)
	arena.play("hurl", from, randf_range(0.7, 0.84))

func drop() -> void:
	for l in burden:
		if not l.has("gone") and is_instance_valid(l.who):
			l.who.held = 0
			let_loose(l.who)
	burden.clear()
	hoisting = -1
	prey = null

func swept(way: Vector3) -> void:
	drop()
	super(way)

func limp(joined := true) -> void:
	drop()
	super(joined)

func die() -> void:
	drop()
	super()

func shows() -> Array:
	return [super()[0], 0 if hoisting < 0 else clampi(roundi(hoisting * 60) + 1, 1, 255)]

# Friends get the usual eleven parts over the line, and work out the second pair of arms from those.
func show_as(a: int, b: int, delta: float) -> void:
	super(a, b, delta)
	move_spare((b - 1) / 60.0 if b else -1.0)

func walk() -> void:
	lifting = hoisting >= 0
	super()
	if hoisting < 0:
		move_spare(-1.0)
		return
	var up := smoothstep(0, LIFT, hoisting)
	var back := smoothstep(LIFT, THROW - 0.1, hoisting) # leans back with them
	var throws := 0.0 # its whole upper body goes with each one
	for l in burden:
		throws = maxf(throws, 1 - absf(hoisting - l.goes - 0.05) / 0.16)
	var tremble := sin(hoisting * 31) * 0.05 * up * (1 - throws)
	turn(0, lerpf(-0.8 * (1 - up) + back * 0.35 + tremble, -0.7, throws), 0, tremble, 0.35 if throws < 0.2 else 0.6)
	turn(1, lerpf(0.35 * up, 0.5, throws), 0, 0, 0.3)
	for i: int in [3, 5]:
		raise_arm(i, hoisting)
	move_spare(hoisting)

func move_spare(t: float) -> void:
	for k in 2:
		var side := k * 2 - 1.0
		if t >= 0:
			raise_arm(11 + k, t)
		else: # they do what the ones above them do, bent and further out
			var main: Quaternion = pieces[3 + k * 2].node.quaternion
			bring(11 + k, main * Quaternion.from_euler(Vector3(0.6 + 0.1 * sin(clock * 2.3 + k), 0, side * 0.75)), 0.12)
			turn(13 + k, 1.05 + 0.18 * sin(clock * 1.9 + k * 2), 0, 0, 0.12)

# Up with somebody in its fist: the upper pair over its head, the lower one out to the sides. Then it whips forwards.
func raise_arm(i: int, t: float) -> void:
	var side := -1.0 if i in [3, 11] else 1.0
	var low := i > 10
	var goes := THROW + ARMS.find(i) * NEXT
	for l in burden:
		if l.arm == i:
			goes = l.goes
	var up := smoothstep(0, LIFT, t)
	var back := smoothstep(goes - 0.3, goes - 0.08, t)
	if t < goes - 0.05:
		turn(i, lerpf(0.9, 2.2 if low else 2.85, up) + back * 0.4, 0, side * lerpf(0.15, 0.85 if low else 0.3, up), 0.32)
		turn(lower_of(i), 0.3 + back * 0.5, 0, 0, 0.32)
	else:
		turn(i, 0.75, 0, side * -0.1, 0.6)
		turn(lower_of(i), 0.1, 0, 0, 0.6)
