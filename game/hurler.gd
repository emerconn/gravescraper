extends "res://game/brute.gd"
# The boss of floor 10: it picks up the nearest zombie, holds it over its head and throws it at you.
# With nobody in reach it takes a body, or pulls a new one out of the floor.
# Shoot what it's holding and it drops it and staggers. Take both its arms and it can't throw at all.

const SEEK := 13.0 # how far it looks for one
const EVERY := 4.5 # seconds between two throws
const LIFT := 0.85 # seconds to get it over its head
const THROW := 1.45 # and when it lets go
const OVER := 1.9
const FAST := 15.0 # metres a second
const HURTS := 30

var prey: Node3D # what it's going for, or holding
var was_alive := false
var hoisting := -1.0 # seconds since it took hold
var chasing := 0.0
var way_there: Array[Vector2i] = []
var look_again := 0.0

func _ready() -> void:
	super()
	charge = 3.0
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
	return not crawling and not (armless(3) and armless(5))

func facing() -> Vector3:
	return prey.position if is_instance_valid(prey) and hoisting < 0 else arena.player.position

# Where its business takes it: null when it has none, and no direction at all while it stands and lifts.
func errand(delta: float) -> Variant:
	if not is_instance_valid(prey):
		prey = null
		hoisting = -1
	if not can_throw():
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
			prey = dig_up()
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
	return is_instance_valid(e) and not e.is_queued_for_deletion() and e.rising <= 0 and e.kind not in ["leech", "brute", "crow"] and not e.boss and e.held <= 0 and e.toss_time <= 0 and (e.health > 0 or e.parts) and absf(e.position.y - position.y) < 1.5

func find() -> Node3D:
	for group: String in ["enemies", "bodies"] if not arena.coop or not arena.coop.net.others() else ["enemies"]: # bodies lie somewhere else for everybody
		var near: Array = arena.near(position, SEEK, group).filter(func(e) -> bool: return e != self and suits(e))
		if near:
			near.sort_custom(func(a, b) -> bool: return a.position.distance_squared_to(position) < b.position.distance_squared_to(position))
			return near[0]
	return null

# Straight out of the floor by the neck.
func dig_up() -> Node3D:
	var e: Node3D = arena.make_enemy("walker")
	e.position = position - basis.z * 1.2
	arena.game.add_child(e)
	arena.alive += 1
	e.points = 20
	e.unearth()
	if arena.coop:
		arena.coop.born(e, arena.coop.net.me, -1)
	arena.dig(e.position, 1.2)
	return e

func take_hold() -> void:
	was_alive = prey.health > 0
	prey.grab(grip())
	prey.orbit = Vector3.ZERO
	hoisting = 0
	strike = 9.0
	arena.play("grasp", prey.position, 0.8)
	if was_alive:
		arena.play("scream", prey.position, 1.1, -5)

func grip() -> Vector3:
	var hands := [8, 10].filter(func(i: int) -> bool: return not is_lost(i) and not is_lost(i - LOWER))
	var at := Vector3.ZERO
	for i: int in hands:
		at += pieces[i].mesh.global_transform * Vector3(0, -0.22, 0)
	return at / maxi(hands.size(), 1) + Vector3.UP * 0.3

func hoist(delta: float) -> void:
	var before := hoisting
	hoisting += delta
	if before < THROW:
		if prey.is_queued_for_deletion() or prey.held <= 0 or was_alive and prey.health <= 0: # shot out of its hands, or taken
			drop()
			charge = EVERY
			reeling = 1.0
			push = basis.z * 2.5
			jolt += Vector3(0.6, 0, 0.2)
			arena.play("snarl", position, 0.7)
			return
		if before < 0.16 and hoisting >= 0.16:
			arena.play("hoist", position, 0.69)
		prey.held = 1.0
		prey.held_at = grip()
		carry_it()
	if before < THROW and hoisting >= THROW:
		throw_it()
	if hoisting >= OVER:
		hoisting = -1
		prey = null
		charge = EVERY

# Lying across both hands, kicking while it's alive. Its own weight would have it dangling at the knees.
func carry_it() -> void:
	if not prey.parts:
		return
	var torso: RigidBody3D = prey.parts[0]
	var pull: Vector3 = (prey.held_at - torso.position) * 14
	var across := Basis(Vector3.UP, -basis.x, basis.z) # on its back, head to one side
	var turning: Quaternion = (across.orthonormalized().get_rotation_quaternion() * torso.global_basis.get_rotation_quaternion().inverse()).normalized()
	torso.linear_velocity = pull.limit_length(14)
	torso.angular_velocity = turning.get_axis().normalized() * wrapf(turning.get_angle(), -PI, PI) * 9 if turning.get_angle() > 0.02 else Vector3.ZERO
	for b: RigidBody3D in prey.parts:
		b.gravity_scale = 0.35
		b.sleeping = false
		if b != torso:
			b.linear_velocity = b.linear_velocity.lerp(torso.linear_velocity, 0.12)
	if prey.health > 0 and randf() < 0.35:
		prey.parts.pick_random().apply_central_impulse(random_direction() * 6)

func let_loose() -> void:
	if is_instance_valid(prey):
		for b: RigidBody3D in prey.parts:
			b.gravity_scale = 1

func calm() -> bool:
	return hoisting < 0 and super()

# At where you'll be if you just keep going, and it comes down on you.
func throw_it() -> void:
	let_loose()
	var me = arena.player
	var from: Vector3 = prey.parts[0].position if prey.parts else grip()
	var time := maxf(from.distance_to(me.position) / FAST, 0.25)
	var to: Vector3 = me.position + Vector3.UP * 1.0 + Vector3(me.velocity.x, 0, me.velocity.z) * time * 0.5 - from
	prey.hurl(Vector3(to.x / time, to.y / time + 4.9 * time, to.z / time), HURTS)
	arena.play("hurl", from, 0.71)

func drop() -> void:
	if hoisting >= 0 and hoisting < THROW and is_instance_valid(prey):
		prey.held = 0
		let_loose()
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

func walk() -> void:
	lifting = hoisting >= 0
	super()
	if hoisting < 0:
		return
	var up := smoothstep(0, LIFT, hoisting)
	var back := smoothstep(LIFT, THROW - 0.12, hoisting) # leans back with it
	var gone := hoisting > THROW - 0.1
	var tremble := sin(hoisting * 31) * 0.05 * up * float(not gone)
	turn(0, -0.8 * (1 - up) + back * 0.4 + tremble if not gone else -0.85, 0, tremble, 0.3 if not gone else 0.6)
	turn(1, 0.35 * up if not gone else 0.5, 0, 0, 0.3)
	for k in 2:
		var side := 1.0 if k else -1.0
		turn(3 + k * 2, lerpf(0.9, 2.95, up) + back * 0.25 if not gone else 0.9, 0, side * (-0.12 + tremble), 0.3 if not gone else 0.6)
		turn(8 + k * 2, 0.35 + back * 0.4 if not gone else 0.1, 0, 0, 0.3 if not gone else 0.6)
