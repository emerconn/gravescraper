extends RefCounted
# What the wave of a KABOOM does to you. In the lee of a wall you stay on your feet, an arm before your face. Behind something
# low it brings you to your knees. In the open it throws you on your back, and you've just been hit by a nuke: everything goes
# black, you lie there, try to get up and sink back, reach for your gun, roll onto your side, get to your knees, stop to breathe,
# and only then stand, swaying. It costs you nothing: nobody can hurt you or comes near until you stand, and it never throws you
# into anything. All of this is laid over how you stand and move anyway (player.gd), and you can look around the whole time.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
# seconds. free: when you can move again, armed: when you can shoot, over: when you stand
const TIMES := {
	stand = {free = 0.0, armed = 0.0, over = 1.6},
	stagger = {free = 2.3, armed = 1.3, over = 3.1},
	down = {free = 6.3, armed = 3.7, over = 7.0},
}
const LANDS := 0.55 # on your back
const LOOKS := [1.7, 2.7] # you look at your hand from, to
const SINKS := 3.2 # back down, after the first try
const HAND := 4.1 # your hand finds the floor
const LIES := 3.75 # if nobody has helped you up yet, this is as far as you get: on your back, with your gun up
const KNEE := 5.7
const CARE := 0.9 # you're still safe this long after you stand
const FAR := 2.9 # metres it throws you at most
const DAZZLES := [0.14, 2.3] # seconds from the flash: your hand goes up to keep the light out of your eyes, and comes halfway down
const RAISES := 1.15 # seconds before it hits, it goes up again
const LIMPS := 6.0 # seconds you're unsteady after that
# Where your eyes go: [when, tilted, moved]. Up is positive, and the roll is to the side you're thrown.
const VIEW := {
	stand = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(-0.16, 0, 0.07), Vector3(0, -0.26, 0.14)], [0.7, Vector3(-0.1, 0, 0.04), Vector3(0, -0.2, 0.08)], [1.6, Vector3.ZERO, Vector3.ZERO]],
	stagger = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3(0.3, 0, 0.08), Vector3(0, -0.1, 0.15)], [0.34, Vector3(-0.2, 0, 0.18), Vector3(0, -0.78, 0)], [0.8, Vector3(-0.32, 0, 0.12), Vector3(0, -0.72, 0)], [1.6, Vector3(-0.24, 0, 0.05), Vector3(0, -0.7, 0)], [2.2, Vector3(-0.12, 0, -0.06), Vector3(0, -0.5, 0)], [3.1, Vector3.ZERO, Vector3.ZERO]],
	down = [[0, Vector3.ZERO, Vector3.ZERO], [0.13, Vector3(0.45, 0, 0.14), Vector3(0, 0.12, 0)], [LANDS, Vector3(0.95, 0, 0.36), Vector3(0, -1.32, 0)], [0.72, Vector3(0.7, 0, 0.22), Vector3(0, -1.14, 0)], [0.92, Vector3(0.78, 0, 0.26), Vector3(0, -1.3, 0)],
		[1.6, Vector3(0.7, 0, 0.12), Vector3(0, -1.3, 0)], [2.4, Vector3(0.52, 0, 0.02), Vector3(0, -1.29, 0)],
		[2.95, Vector3(0.2, 0, -0.1), Vector3(0, -1.06, 0)], [SINKS, Vector3(0.62, 0, 0.12), Vector3(0, -1.31, 0)], [3.35, Vector3(0.55, 0, 0.1), Vector3(0, -1.27, 0)], # not yet
		[3.7, Vector3(0.36, 0, 0.24), Vector3(0, -1.28, 0)], [HAND, Vector3(0.12, 0, 0.08), Vector3(0, -1.2, 0)],
		[4.5, Vector3(-0.2, 0, -0.34), Vector3(0, -1.0, 0)], [4.9, Vector3(-0.52, 0, -0.2), Vector3(0, -0.88, 0)], [5.2, Vector3(-0.6, 0, -0.12), Vector3(0, -0.92, 0)], [5.5, Vector3(-0.5, 0, -0.1), Vector3(0, -0.84, 0)], # head hanging
		[KNEE, Vector3(-0.36, 0, 0.02), Vector3(0, -0.68, 0)], [6.05, Vector3(-0.3, 0, 0.12), Vector3(0, -0.56, 0)], [6.45, Vector3(-0.12, 0, 0.16), Vector3(0.05, -0.14, 0)], [6.75, Vector3(-0.08, 0, -0.1), Vector3(-0.06, -0.08, 0)], [7.2, Vector3.ZERO, Vector3.ZERO]],
}
# And your gun: [when, moved, turned], as seen by the camera.
const GUN := {
	stand = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(0.04, -0.07, 0.07), Vector3(-0.12, 0.1, -0.18)], [0.9, Vector3(0.03, -0.05, 0.05), Vector3(-0.08, 0.06, -0.12)], [1.5, Vector3.ZERO, Vector3.ZERO]],
	stagger = [[0, Vector3.ZERO, Vector3.ZERO], [0.13, Vector3(0.06, 0.15, 0.08), Vector3(0.8, 0.2, -0.3)], [0.36, Vector3(0.05, -0.14, 0.05), Vector3(-0.35, 0.1, -0.3)], [1.0, Vector3(0.05, -0.12, 0.05), Vector3(-0.3, 0.1, -0.25)], [1.6, Vector3.ZERO, Vector3.ZERO]],
	down = [[0, Vector3.ZERO, Vector3.ZERO], [0.16, Vector3(0.1, 0.24, 0.04), Vector3(1.1, 0.35, -0.5)], [LANDS, Vector3(0.26, 0.06, -0.06), Vector3(0.5, -0.7, -1.2)], [0.75, Vector3(0.3, -0.16, -0.02), Vector3(0.0, -0.6, -1.4)], [0.95, Vector3(0.32, -0.24, 0), Vector3(0.05, -0.7, -1.5)], # beside you
		[2.6, Vector3(0.32, -0.25, 0), Vector3(0.05, -0.7, -1.5)], [2.95, Vector3(0.24, -0.16, 0), Vector3(0.1, -0.4, -1.1)], [SINKS + 0.05, Vector3(0.3, -0.24, 0), Vector3(0.0, -0.6, -1.4)],
		[TIMES.down.armed, Vector3(0.05, -0.03, 0), Vector3(0, 0.05, -0.35)], [HAND, Vector3(0.05, -0.02, 0), Vector3(0, 0.05, -0.3)], [4.9, Vector3(0.09, -0.12, 0.04), Vector3(-0.3, 0.2, -0.5)], [5.5, Vector3(0.09, -0.13, 0.04), Vector3(-0.32, 0.2, -0.5)],
		[KNEE, Vector3(0.07, -0.08, 0.02), Vector3(-0.2, 0.1, -0.4)], [6.5, Vector3(0.08, -0.18, 0.06), Vector3(-0.35, 0.2, -0.3)], [7.2, Vector3.ZERO, Vector3.ZERO]],
}
# How far your eyes are open.
const LIDS := [[0, 1], [LANDS - 0.02, 1], [LANDS, 0], [0.95, 0], [1.2, 0.4], [1.32, 0.08], [1.45, 0.1], [1.75, 0.85], [1.84, 0.35], [2.05, 1], [SINKS, 1], [SINKS + 0.1, 0.1], [SINKS + 0.35, 1]]

var me: CharacterBody3D
var arena: Node3D
var how := "" # stand, stagger or down; empty when it's over
var t := 0.0 # seconds since it hit you
var away := Vector3.ZERO # which way it pushes
var far := 0.0 # and how many metres
var back := 0.0 # how much of that is backwards for you, and to your right
var right := 0.0
var tilt := Vector3.ZERO # where your eyes and your gun are now, a little behind where they're going
var moved := Vector3.ZERO
var lift := Transform3D()
var daze := 0.0 # how dull and blurred everything is, 0-1
var lids := 1.0 # how far your eyes are open
var weak := 0.0 # still in your legs afterwards, 0-1
var raised := 0.0 # your arm: 1 before your face
var shields := Vector3(0, 0.05, -0.31) # where it is then, as your eyes see it
var arm: Node3D
var palm: Node3D # flat on the floor
var planted: Variant # where that hand is on the floor, or null

func _init(player: CharacterBody3D) -> void:
	me = player

func helpless() -> bool:
	return how != "" and t < TIMES[how].free

func armed() -> bool:
	return how == "" or t >= TIMES[how].armed

# You have no health left, and lie there until someone helps you up.
func knock_down(way: Vector3) -> void:
	arena = me.arena
	hit("down", (way * Vector3(1, 0, 1)).normalized() if way * Vector3(1, 0, 1) else me.basis.z)
	far = minf(far, 0.9)

# The wave is here. from: which way it comes from.
func struck(from: Vector3) -> void:
	arena = me.arena
	if arena.over or me.down:
		return
	var lee: Dictionary = arena.shelter(me.position, from)
	how = "down" if not lee else "stand" if lee.whole else "stagger"
	if how == "down" and me.is_on_floor() and me.get_floor_normal().y < 0.98: # you hold on to the stairs
		how = "stagger"
	hit(how, -from, lee)

func hit(with: String, way: Vector3, lee := {}) -> void:
	how = with
	t = 0
	away = way
	far = room(FAR if how == "down" else 0.7) if how != "stand" else 0.0
	var local := me.basis.inverse() * away
	back = local.z
	right = local.x if absf(local.x) > 0.15 else 0.15 * [-1, 1].pick_random()
	me.shake = {stand = 1.3, stagger = 1.7, down = 2.0}[how]
	var hard: float = {stand = 0.5, stagger = 0.9, down = 1.0}[how]
	me.body.speed += (local * 2.2 + Vector3.DOWN * 0.8) * hard
	me.neck.speed += Vector3(1.6 * back, 0, -1.6 * right) * hard
	me.arms.speed += (local * 1.6 + Vector3.UP * 1.2) * hard
	me.wrist.speed += Vector3(3, -2 * right, -3 * right) * hard
	arena.play("debris", null, 0.7 if how == "stand" else 1.0, -6 if how == "stand" else 0)
	if how == "stand":
		arena.play("spall", lee.position)
		arena.city.kaboom.shed(lee.position)
		return
	me.reloading = 0
	me.draw = 0
	me.held_for = 0
	me.caught = []

# How far it can throw you: never against anything, over an edge or onto the stairs.
func room(most: float) -> float:
	var ok := 0.0
	while ok < most:
		var to := ok + 0.3
		for high: float in [0.4, 1.4]:
			var from := me.position + Vector3.UP * high
			if arena.ray(from, from + away * (to + 0.5), Arena.WORLD | Arena.FENCE):
				return ok
		var under := me.position + away * to + Vector3.UP * 0.5
		var ground: Dictionary = arena.ray(under, under + Vector3.DOWN * 0.8, Arena.WORLD)
		if not ground or absf(ground.position.y - me.position.y) > 0.12 or ground.normal.y < 0.98:
			return ok
		ok = to
	return minf(ok, most)

# Before you move.
func step(delta: float) -> void:
	arena = me.arena
	var numb := 0.55 * smoothstep(6.6, 3.4, t) if how == "down" and t > LANDS else 0.0
	if me.down: # you wait for a friend like that, and shoot
		numb = minf(numb, 0.12)
	daze = move_toward(daze, numb, delta * 0.75)
	weak = maxf(weak - delta / LIMPS, 0)
	lids = 1.0
	if how == "":
		return
	var before := t
	t += delta
	if me.down:
		t = minf(t, LIES)
	if how == "down":
		weak = 1.0
		for i in range(1, LIDS.size()):
			if t <= LIDS[i][0]:
				lids = lerpf(LIDS[i - 1][1], LIDS[i][1], smoothstep(LIDS[i - 1][0], LIDS[i][0], t))
				break
		if before < LANDS and t >= LANDS:
			land()
		if before < SINKS and t >= SINKS: # you're not up yet
			daze = 0.9
			me.shake = maxf(me.shake, 0.7)
			me.arms.speed.y += 0.6
			arena.play("backfall", null, 1.15, -7)
		if before < HAND and t >= HAND: # on the floor beside you, on the side of your free hand
			planted = me.position + me.basis * Vector3(side() * 0.36, 0.025, -0.72)
			arena.play("palm", planted)
		if before < KNEE and t >= KNEE:
			me.body.speed.y -= 0.7
			me.arms.speed.y -= 0.6
			arena.play("effort")
		if t >= KNEE + 0.15:
			planted = null
	elif how == "stagger" and before < 0.34 and t >= 0.34:
		me.body.speed.y -= 1.0
		me.shake = maxf(me.shake, 0.6)
		arena.play("knee")
	me.safe = maxf(me.safe, CARE if t < TIMES[how].over else 0.0)
	me.dodged = 0.0 if t < TIMES[how].over else 9.0 # what doesn't ask if you're safe asks this
	if helpless():
		me.sprinting = false
		me.dash = move_toward(me.dash, 0, delta * 6)
		me.held_for = 0
	if t >= TIMES[how].over + 0.2:
		how = ""

# Flat on your back.
func land() -> void:
	daze = 1.0
	arena.faint = 0.8
	me.shake = maxf(me.shake, 1.5)
	me.arms.speed += Vector3(0.6 * right, 1.4, 0.3)
	me.wrist.speed += Vector3(2.5, -1.5, -3)
	arena.play("backfall")
	arena.play("ringing")
	for k in 2:
		var b = arena.burst(me.position + Vector3.UP * 0.08, Color("5a4636"), 24, 0.07)
		b.direction = Vector3.UP * 0.4 + away
		b.spread = 90
		b.slowest = 1
		b.fastest = 4.5
		b.damping = 5
		b.gravity = -1.5
		b.life = 1.1

# How fast it moves you.
func push() -> Vector3:
	return away * far * 3.2 * maxf(1 - t / 0.625, 0) if how == "down" or t < 0.625 else Vector3.ZERO

func side() -> int: # of the hand that's free: a bow is held in the left
	return 1 if me.weapon().id == "bow" else -1

# On top of how you'd hold your head and your gun if you just stood there.
func pose(delta: float) -> void:
	var to := [Vector3.ZERO, Vector3.ZERO]
	var gun := [Vector3.ZERO, Vector3.ZERO]
	if how != "":
		to = Armory.along(VIEW[how], t)
		gun = Armory.along(GUN[how], t)
		var over := smoothstep(LANDS, 1.1, t) if how == "down" else 0.0 # thrown forwards, you still end up on your back
		to[0].x *= lerpf(lerpf(0.45, 1.0 if back > 0 else -0.5, absf(back)), 1, over) if to[0].x > 0 else 1.0
		to[0].z *= -signf(right) * (0.6 + 0.6 * absf(right))
		if how == "down" and t > LANDS: # you breathe hard, and everything trembles
			var gasp := sin((t - LANDS) * 5.2) * smoothstep(TIMES.down.over, 5.0, t)
			to[0].x += gasp * 0.022
			to[1].y += gasp * 0.016
			gun[0].y += gasp * 0.006
			gun[1] += Vector3(randfn(0, 0.02), randfn(0, 0.02), randfn(0, 0.02)) * smoothstep(TIMES.down.over, 3.5, t)
	var quick := 1 - exp(-26 * delta)
	tilt = tilt.lerp(to[0], quick)
	moved = moved.lerp(to[1], quick)
	lift = lift.interpolate_with(Transform3D(Basis.from_euler(gun[1]), gun[0]), quick)
	me.head.position += moved
	me.head.rotation += Vector3(minf(tilt.x, maxf(1.45 - me.camera.rotation.x, 0)), 0, tilt.z)
	var held: Transform3D = me.gun.transform
	me.gun.transform = Transform3D(lift.basis * held.basis, held.origin + lift.origin) # it turns in your hand
	hold_up(delta)

# Your free hand: up against the light, before your face when the wave comes, and later on the floor.
func hold_up(delta: float) -> void:
	var bomb = arena.city.kaboom
	var wave: float = -bomb.due(me.position)
	var to := 0.0
	if how == "down" and t > LOOKS[0] and t < LOOKS[1]: # is it still there?
		to = 1.0
	elif bomb.since > DAZZLES[0] and wave < (1.1 if how == "stand" else 0.12):
		to = 1.0 if bomb.since < DAZZLES[1] or wave > -RAISES else 0.5 # low enough to see what's coming
	var free: bool = me.hands.size() == 1 and me.reloading <= 0 and me.draw <= 0 and me.blow > me.BLOW_TIME and not arena.over and not me.leech
	if not free:
		to = 0.0
	raised = move_toward(raised, to, delta * (4.0 if to == 0 else 0.9 if to < raised else 3.4 if bomb.since < 1 else 1.6))
	var other: Node3D = me.hands[0].get_node_or_null("right" if side() > 0 else "left")
	if raised <= 0 and planted == null or me.hands.size() > 1:
		if arm:
			arm.queue_free()
			arm = null
			if other:
				other.show()
		return
	if not arm:
		arm = Node3D.new()
		Armory.hold(arm, side(), Color.WHITE)
		me.camera.add_child(arm)
		palm = Node3D.new()
		palm.top_level = true
		arm.add_child(palm)
		Armory.box(palm, "glove", Vector3(0.13, 0.05, 0.17), Vector3(0, 0, -0.02), Vector3.ZERO, Color.WHITE, 0) # one block: no fingers
	if other: # it's the same one
		other.hide()
	var s := side()
	palm.visible = planted != null
	if planted != null:
		arm.top_level = true
		var pushes := smoothstep(HAND, HAND + 0.12, t) * (1 - smoothstep(KNEE, KNEE + 0.15, t))
		var hand: Vector3 = planted + Vector3.UP * (1 - pushes) * 0.5
		var flat := Basis(Vector3.UP, me.rotation.y + s * -0.3)
		arm.global_transform = reach(hand + flat * Vector3(0, 0.07, 0.12), me.camera.global_transform * Vector3(s * 0.24, -0.3, 0.05), s).scaled_local(Vector3.ONE * 1.4)
		palm.global_transform = Transform3D(flat.scaled(Vector3.ONE * 1.35), hand)
	else:
		arm.top_level = false
		var u := smoothstep(0, 1, raised)
		var shakes := 0.012 if how == "down" else 0.004
		var before := Vector3(s * 0.09, 0.03, -0.42)
		if how != "down": # between your eyes and the light, wherever you look
			var light: Vector3 = me.camera.global_basis.inverse() * (bomb.way + Vector3.UP * 0.16)
			before = Vector3(light.x, light.y, -1) * 0.31 / maxf(-light.z, 0.25)
			before = Vector3((clampf(before.x * s, -0.1, 0.22) if light.z < 0 else 0.22 if light.x * s > 0 else -0.1) * s, # never right across your view
				clampf(before.y, -0.03, 0.12), -0.31)
			shields = shields.lerp(before, 1 - exp(-delta * 9))
			before = shields
		arm.transform = reach(Vector3(s * 0.34, -0.5, -0.24).lerp(before + Vector3(randfn(0, shakes), randfn(0, shakes), 0), u), Vector3(s * 0.42, -0.34, -0.02), s)
		if how == "down" and u > 0.4 and randf() < delta * 14: # the glove smokes
			me.puff(arm.global_position, 2, 0.02)

# A hand here, on an arm that comes from there.
func reach(hand: Vector3, shoulder: Vector3, s: int) -> Transform3D:
	var built := Basis.from_euler(Vector3(0.42, s * 0.4, 0)) * Vector3.BACK # as Armory.arm makes it
	return Transform3D(Basis(Quaternion(built, (shoulder - hand).normalized())), hand)
