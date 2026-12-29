extends RefCounted
# What the wave of a KABOOM does to you. In the lee of a wall you stay on your feet, an arm before your face. Behind something
# low the wave brings the player to both knees. In the open the wave throws the player to the floor, hit by a nuke: black, for a long
# time, while you feel things come down around you. Then you see double, your heart pounds and the roof shakes under you. You try to
# get up and your arm gives way. You reach for your gun, roll onto your side, hang there on all fours, coughing and dripping, get
# one knee up, stop to breathe, and only then stand, and nearly go over again. The fall costs the player nothing: nobody can hurt the player or comes
# near until the player stands, and the wave never throws the player into anything. All of this is laid over how the player stands and moves anyway (player.gd),
# and you can look around the whole time.
# The free hand is one of the player's real hands, on an arm with an elbow (limbs.gd): against the light, and later on the floor.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
# seconds. free: when you can move again, armed: when you can shoot, over: when you stand
const TIMES := {
	stand = {free = 0.0, armed = 0.0, over = 1.6},
	stagger = {free = 2.3, armed = 1.3, over = 3.1},
	down = {free = 9.8, armed = 4.95, over = 10.5},
	lands = {free = 0.85, armed = 0.3, over = 1.15}, # out of the air (flight.gd), on one knee and a fist
	knocked = {free = 2.15, armed = 2.2, over = 2.5}, # a friend ran into you
}
const BACK := {down = LANDS, knocked = 0.46} # when you're on your back
const PUSHES := [1.05, 1.8] # then: your hand is on the floor, from, to
const UNDER := Vector2(0.03, -0.4) # where the hand stands then: metres to the hand's side, and ahead
const TURNS_IN := 0.8 # and how far the hand turns
const UPRIGHT := 3.0 # seconds before anybody can knock you over again
const LANDS := 0.62 # on your back
const TRIES := 3.55 # your hand finds the floor, and you push
const SINKS := 4.45 # the arm gives way, and down the player goes again
const LIES := 5.0 # if you have no health left and nobody has helped you up yet, this is as far as you get: on your back, with your gun up
const HAND := 5.45 # your hand finds the floor again
const FOURS := [6.2, 8.2] # on hand and knees, from, to
const COUGHS := [6.35, 6.75, 7.45] # and the cough shakes the player
const KNEE := 8.4
const CATCHES := 9.72 # you nearly go over
const SHOCKS := [3.05, 5.75, 7.95] # the roof moves under you
const RAINS := [1.0, 1.45, 1.9, 2.5, 3.3, 4.2, 5.2, 6.6] # what was thrown up comes down
const CARE := 0.9 # you're still safe this long after you stand
const FAR := 4.0 # metres the wave throws the player at most
const EVEN := 0.12 # and over nothing higher or lower than this
const SHIELDS := {from = 0.8, takes = 1.3} # seconds from the flash until the player's hand begins to come up, slowly, and how long the hand takes
const LIMPS := {stand = 4.0, stagger = 6.0, down = 12.0} # seconds you're unsteady after that
const QUICKER := {hurt = 1.45, helped = 1.9} # how much faster the fall goes when zombies got the player down and not a nuke, and when a friend pulls the player up
# Where your eyes go: [when, tilted, moved]. Up is positive, and the roll is to the side you're thrown.
const VIEW := {
	stand = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(-0.16, 0, 0.07), Vector3(0, -0.26, 0.14)], [0.7, Vector3(-0.1, 0, 0.04), Vector3(0, -0.2, 0.08)], [1.6, Vector3.ZERO, Vector3.ZERO]],
	stagger = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3(0.3, 0, 0.08), Vector3(0, -0.1, 0.15)], [0.34, Vector3(-0.2, 0, 0.18), Vector3(0, -0.78, 0)], [0.8, Vector3(-0.32, 0, 0.12), Vector3(0, -0.72, 0)], [1.6, Vector3(-0.24, 0, 0.05), Vector3(0, -0.7, 0)], [2.2, Vector3(-0.12, 0, -0.06), Vector3(0, -0.5, 0)], [3.1, Vector3.ZERO, Vector3.ZERO]],
	lands = [[0, Vector3.ZERO, Vector3.ZERO], [0.07, Vector3(-0.3, 0, 0.05), Vector3(0, -0.72, 0.02)], [0.15, Vector3(-0.52, 0, 0.09), Vector3(0, -0.98, -0.06)], [0.3, Vector3(-0.4, 0, 0.06), Vector3(0, -0.88, -0.04)], [0.52, Vector3(-0.28, 0, 0.03), Vector3(0, -0.84, -0.02)], [0.8, Vector3(-0.12, 0, -0.05), Vector3(0, -0.3, 0)], [1.1, Vector3.ZERO, Vector3.ZERO]],
	knocked = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3(0.4, 0, 0.22), Vector3(0, 0.1, 0)], [0.3, Vector3(1.0, 0, 0.42), Vector3(0, -0.55, 0)], [0.46, Vector3(0.85, 0, 0.36), Vector3(0, -1.34, 0)], [0.58, Vector3(0.55, 0, 0.16), Vector3(0, -1.14, 0)], [0.74, Vector3(0.7, 0, 0.26), Vector3(0, -1.31, 0)],
		[1.05, Vector3(0.4, 0, 0.1), Vector3(0, -1.27, 0)], [1.4, Vector3(-0.1, 0, -0.32), Vector3(0, -1.02, -0.05)], [1.75, Vector3(-0.34, 0, 0.02), Vector3(0, -0.68, 0)], [2.1, Vector3(-0.14, 0, 0.16), Vector3(0.05, -0.18, 0)], [2.45, Vector3.ZERO, Vector3.ZERO]],
	down = [[0, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3(0.55, 0, 0.2), Vector3(0, 0.26, 0)], [0.4, Vector3(1.15, 0, 0.5), Vector3(0, -0.5, 0)], [LANDS, Vector3(0.95, 0, 0.42), Vector3(0, -1.36, 0)], [0.77, Vector3(0.62, 0, 0.2), Vector3(0, -1.12, 0)], [0.98, Vector3(0.8, 0, 0.3), Vector3(0, -1.32, 0)],
		[2.0, Vector3(0.74, 0, 0.16), Vector3(0, -1.31, 0)], [3.1, Vector3(0.55, 0, 0.05), Vector3(0, -1.29, 0)],
		[TRIES + 0.2, Vector3(0.3, 0, -0.06), Vector3(0, -1.2, 0)], [4.12, Vector3(0.0, 0, -0.2), Vector3(0, -0.99, 0)], [4.32, Vector3(0.08, 0, -0.3), Vector3(0, -1.02, 0)], [SINKS + 0.12, Vector3(0.7, 0, 0.18), Vector3(0, -1.34, 0)], [4.75, Vector3(0.5, 0, 0.1), Vector3(0, -1.27, 0)], # not yet
		[LIES, Vector3(0.36, 0, 0.22), Vector3(0, -1.28, 0)], [HAND, Vector3(0.12, 0, 0.08), Vector3(0, -1.2, 0)],
		[5.85, Vector3(-0.2, 0, -0.36), Vector3(0, -1.02, -0.05)], [FOURS[0], Vector3(-0.55, 0, -0.2), Vector3(0, -0.9, -0.12)], [6.6, Vector3(-0.78, 0, -0.08), Vector3(0, -0.95, -0.13)], [7.15, Vector3(-0.62, 0, -0.15), Vector3(0, -0.89, -0.12)], [7.65, Vector3(-0.76, 0, -0.03), Vector3(0, -0.95, -0.13)], # head hanging
		[FOURS[1], Vector3(-0.5, 0, -0.1), Vector3(0, -0.86, -0.1)], [KNEE, Vector3(-0.3, 0, 0.04), Vector3(0, -0.7, 0)], [9.05, Vector3(-0.24, 0, 0.1), Vector3(0, -0.62, 0)], # a long breath
		[9.5, Vector3(-0.08, 0, 0.22), Vector3(0.1, -0.13, 0)], [CATCHES + 0.12, Vector3(-0.14, 0, -0.2), Vector3(-0.14, -0.12, 0)], [10.15, Vector3(0.0, 0, 0.08), Vector3(0.05, -0.02, 0)], [10.7, Vector3.ZERO, Vector3.ZERO]],
}
# And your gun: [when, moved, turned], as seen by the camera.
const GUN := {
	stand = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(0.04, -0.07, 0.07), Vector3(-0.12, 0.1, -0.18)], [0.9, Vector3(0.03, -0.05, 0.05), Vector3(-0.08, 0.06, -0.12)], [1.5, Vector3.ZERO, Vector3.ZERO]],
	stagger = [[0, Vector3.ZERO, Vector3.ZERO], [0.13, Vector3(0.06, 0.15, 0.08), Vector3(0.8, 0.2, -0.3)], [0.36, Vector3(0.05, -0.14, 0.05), Vector3(-0.35, 0.1, -0.3)], [1.0, Vector3(0.05, -0.12, 0.05), Vector3(-0.3, 0.1, -0.25)], [1.6, Vector3.ZERO, Vector3.ZERO]],
	lands = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(0.05, 0.12, 0.05), Vector3(0.55, 0.15, -0.25)], [0.26, Vector3(0.07, -0.05, 0.04), Vector3(0.12, 0.1, -0.4)], [0.55, Vector3(0.06, -0.03, 0.04), Vector3(0.05, 0.08, -0.35)], [1.05, Vector3.ZERO, Vector3.ZERO]],
	knocked = [[0, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3(0.1, 0.22, 0.04), Vector3(1.0, 0.35, -0.5)], [0.46, Vector3(0.26, 0.02, -0.06), Vector3(0.4, -0.7, -1.2)], [0.62, Vector3(0.3, -0.2, -0.02), Vector3(0.0, -0.6, -1.4)], [1.1, Vector3(0.3, -0.22, 0), Vector3(0.05, -0.65, -1.4)], [1.75, Vector3(0.12, -0.16, 0.04), Vector3(-0.3, 0.1, -0.6)], [2.4, Vector3.ZERO, Vector3.ZERO]],
	down = [[0, Vector3.ZERO, Vector3.ZERO], [0.16, Vector3(0.1, 0.24, 0.04), Vector3(1.1, 0.35, -0.5)], [LANDS, Vector3(0.26, 0.06, -0.06), Vector3(0.5, -0.7, -1.2)], [0.8, Vector3(0.3, -0.16, -0.02), Vector3(0.0, -0.6, -1.4)], [1.0, Vector3(0.32, -0.24, 0), Vector3(0.05, -0.7, -1.5)], # beside you
		[3.4, Vector3(0.32, -0.25, 0), Vector3(0.05, -0.7, -1.5)], [4.1, Vector3(0.24, -0.16, 0), Vector3(0.1, -0.4, -1.1)], [SINKS + 0.14, Vector3(0.3, -0.24, 0), Vector3(0.0, -0.6, -1.4)],
		[TIMES.down.armed, Vector3(0.05, -0.03, 0), Vector3(0, 0.05, -0.35)], [HAND, Vector3(0.05, -0.02, 0), Vector3(0, 0.05, -0.3)], [FOURS[0], Vector3(0.09, -0.13, 0.04), Vector3(-0.3, 0.2, -0.5)], [FOURS[1], Vector3(0.09, -0.14, 0.04), Vector3(-0.32, 0.2, -0.5)],
		[KNEE, Vector3(0.07, -0.08, 0.02), Vector3(-0.2, 0.1, -0.4)], [9.5, Vector3(0.08, -0.18, 0.06), Vector3(-0.35, 0.2, -0.3)], [10.6, Vector3.ZERO, Vector3.ZERO]],
}
# How far your eyes are open.
const LIDS := [[0, 1], [LANDS - 0.02, 1], [LANDS, 0], [1.75, 0], [1.95, 0.3], [2.1, 0], [2.5, 0], [2.7, 0.5], [2.82, 0.06], [2.95, 0.1], [3.2, 0.85], [3.3, 0.4], [3.5, 1], [SINKS + 0.08, 1], [SINKS + 0.2, 0], [SINKS + 0.36, 0.1], [SINKS + 0.5, 1], [7.0, 1], [7.1, 0.35], [7.3, 1]]

var me: CharacterBody3D
var arena: Node3D
var how := "": # stand, stagger or down; empty when the fall is over, however the fall ends, and then the player's hand is off the floor
	set(what):
		how = what
		if not how:
			planted = null
var pushed := false # by a friend, not by a KABOOM
var t := 0.0 # seconds since the wave hit the player
var away := Vector3.ZERO # which way the wave pushes
var far := 0.0 # and how many metres
var back := 0.0 # how much of that is backwards for you, and to your right
var right := 0.0
var tilt := Vector3.ZERO # where the player's eyes and gun are now, a little behind where the eyes and the gun are going
var moved := Vector3.ZERO
var lift := Transform3D()
var daze := 0.0 # how dull and blurred everything is, 0-1
var lids := 1.0 # how far your eyes are open
var weak := 0.0 # still in your legs afterwards, 0-1
var stunned := 0.0 # how hard the player's heart pounds, how far away everything sounds and how pale the world is, 0-1
var twice := 0.0 # how far apart you see everything, 0-1
var pace := 1.0 # how much faster the whole fall goes than after a nuke
var slides := Vector3.ZERO # with the roof
var steady := 0.0 # seconds until a friend can knock you over again
var hand: Node3D # the player's free hand while the hand isn't on the gun: null when the hand is
var raised := 0.0 # how far the hand has come from the gun, 0-1
var by := "" # what comes up against the light (comes_up)
var pistol := Transform3D() # where the left pistol of a pair would be
var shields := Vector3(0, 0.05, -0.34) # where the hand is against the light, as the player's eyes see the hand
var held := Transform3D() # where the hand goes, against the light or on the floor, and where the hand was a step ago
var held_was := Transform3D()
var follows := Vector3.ZERO # the player's arms and wrist, without the trembling
var bends := Vector3.ZERO
var planted: Variant # where the hand is on the floor, or null
var leant_at := Vector3.ZERO # and where the player was a step ago
var stoops := 0.0 # how much further down the player has to be for the hand to reach that place

func _init(player: CharacterBody3D) -> void:
	me = player

func helpless() -> bool:
	return how != "" and t < TIMES[how].free

# Whether enemies leave the player alone until the player is up. Not when the player came down on the enemies.
func spared() -> bool:
	return helpless() and how != "lands"

# The player rolls over both legs and gets up, so the legs aren't before the player's eyes. And lying there the player has a gun to look at.
func legs_away() -> bool:
	return me.down and not me.last.lies() or not me.last.lies() and how == "down" and t > SINKS + 0.15 and t < KNEE + 0.25 or how == "knocked" and t > 1.15 and t < 2.0

func armed() -> bool:
	return how == "" or t >= TIMES[how].armed

# The player has no health left, and lies there until a friend helps the player up.
func knock_down(way: Vector3) -> void:
	arena = me.arena
	hit("down", (way * Vector3(1, 0, 1)).normalized() if way * Vector3(1, 0, 1) else me.basis.z)
	far = minf(far, 0.9)
	pace = QUICKER.hurt

# A friend has run into the player. way: which way the friend was going.
func knocked(way: Vector3) -> void:
	arena = me.arena
	if how not in ["", "lands"] or steady > 0 or me.down or arena.over or arena.coop and arena.coop.busy or me.edge.how or not arena.collapse and me.edge.shoved(way, "push") or not me.holds.take("knocked"):
		return
	steady = UPRIGHT
	var flat := (way * Vector3(1, 0, 1)).normalized()
	hit("knocked" if me.is_on_floor() and me.get_floor_normal().y > 0.98 else "stagger", flat if flat else me.basis.z) # on the stairs you hold on
	pushed = true
	arena.play("gear_slam", null)

# Out of the air, and hard: a knee and a fist hit the floor, and a second passes until the player gets going. speed: how the player came.
func lands(hard: float, speed: Vector3) -> void:
	arena = me.arena
	if how != "" and how != "stand" or me.down or not me.holds.take("landed"):
		return
	how = "lands"
	pushed = false
	t = 0
	pace = lerpf(1.4, 0.95, clampf(hard, 0, 1))
	planted = null
	away = Vector3.ZERO
	far = 0
	back = 0
	right = 0.15 * [-1, 1].pick_random()
	slides = (speed * Vector3(1, 0, 1)).limit_length(9) * 0.32
	me.draw = 0
	me.safe = maxf(me.safe, 0.15)
	arena.play("knee", null, pace, -1)
	arena.play("gear_fall", null, pace, 4 * (hard - 1))
	arena.play("air_lost", null, pace, -4)

# You come to on your back, somewhere else, with your eyes still shut (edge.gd).
func comes_to() -> void:
	arena = me.arena
	hit("down", me.basis.z)
	far = 0
	t = 2.35
	pace = QUICKER.hurt
	lids = 0.0

# Through a window, boots first and over and over, and you end up on your back in the dark (last.gd).
func crashes_in(way: Vector3) -> void:
	arena = me.arena
	hit("down", way)
	far = room(3.4)
	pace = QUICKER.hurt
	me.shake = 2.0

# A friend pulls the player up, or the game is over.
func helped_up() -> void:
	pace = QUICKER.helped

# The wave is here. from: which way the wave comes from.
func struck(from: Vector3) -> void:
	arena = me.arena
	if arena.over or me.down:
		return
	if me.suit:
		me.suit.rocked(from)
		return
	if me.edge.how:
		me.edge.rolls_over(-from)
		return
	var lee: Dictionary = arena.ways.shelter(me.position, from)
	if not lee and me.edge.shoved(-from, "gale", 2.2): # and there the wave goes over the player's head
		return
	var falls := "down" if not lee else "stand" if lee.whole else "stagger"
	if falls == "down" and me.is_on_floor() and me.get_floor_normal().y < 0.98: # you hold on to the stairs
		falls = "stagger"
	hit(falls, -from, lee)

func hit(with: String, way: Vector3, lee := {}) -> void:
	if with in ["down", "stagger"]:
		me.holds.take("floored" if with == "down" else "staggered")
	how = with
	pushed = false
	t = 0
	pace = 1.0
	slides = Vector3.ZERO
	planted = null
	away = way
	far = room({down = FAR, knocked = 1.5}.get(how, 0.7)) if how != "stand" else 0.0
	var local := me.basis.inverse() * away
	back = local.z
	right = local.x if absf(local.x) > 0.15 else 0.15 * [-1, 1].pick_random()
	me.shake = {stand = 1.3, stagger = 1.7, down = 2.0, knocked = 1.0}[how]
	var hard: float = {stand = 0.5, stagger = 0.9, down = 1.0, knocked = 1.0}[how]
	me.body.speed += (local * 2.2 + Vector3.DOWN * 0.8) * hard
	me.neck.speed += Vector3(1.6 * back, 0, -1.6 * right) * hard
	me.arms.speed += (local * 1.6 + Vector3.UP * 1.2) * hard
	me.wrist.speed += Vector3(3, -2 * right, -3 * right) * hard
	if how != "knocked" and not me.down:
		arena.play("debris", null, 0.7 if how == "stand" else 1.0, -6 if how == "stand" else 0)
	if how == "stand":
		arena.play("spall", lee.position)
		arena.city.kaboom.shed(lee.position)
		return
	me.reloading = 0
	me.draw = 0
	me.held_for = 0
	me.caught = []

# How far the wave can throw the player: never against anything, over an edge or onto the stairs.
func room(most: float) -> float:
	var stops := KinematicCollision3D.new()
	if me.test_move(me.global_transform.translated(Vector3.UP * EVEN), away * most, stops):
		most = maxf(stops.get_travel().dot(away) - 0.02, 0)
	var ok := 0.0
	while ok < most:
		var to := ok + 0.3
		var under := me.position + away * to + Vector3.UP * 0.5
		var ground: Dictionary = arena.ray(under, under + Vector3.DOWN * 0.8, Arena.SOLID)
		if not ground or absf(ground.position.y - me.position.y) > EVEN or ground.normal.y < 0.98:
			return ok
		ok = to
	return minf(ok, most)

# Before you move.
func step(delta: float) -> void:
	arena = me.arena
	var lying := how == "down" and t > LANDS
	# How dull and blurred everything is, and how double. Both come and go with your heart.
	var numb := 0.0
	if lying:
		numb = 0.12 if me.down else 0.62 * smoothstep(9.5, 4.8, t) # you wait for a friend like that, and shoot
	elif how == "":
		numb = 0.16 * smoothstep(0.35, 0.9, weak) if stunned > 0.1 else 0.0
	daze = move_toward(daze, numb, delta * 0.7)
	twice = move_toward(twice, 0.0 if not lying or me.down else 0.25 + 0.75 * smoothstep(7.5, 3.0, t) * (0.65 + 0.35 * sin(t * 8.4)), delta * 2)
	stunned = move_toward(stunned, 0.9 if lying and not me.down else 0.0, delta * (2.0 if lying else 0.12))
	weak = maxf(weak - delta / LIMPS.get(how, LIMPS.down), 0)
	slides = slides.lerp(Vector3.ZERO, 1 - exp(-delta * 5))
	steady -= delta
	lids = 1.0
	if how == "":
		return
	var before := t
	t += delta * pace
	if me.down:
		t = minf(t, LIES)
	var now := func(when: float) -> bool: return before < when and t >= when
	if how == "down":
		weak = 1.0
		for i in range(1, LIDS.size()):
			if t <= LIDS[i][0]:
				lids = lerpf(LIDS[i - 1][1], LIDS[i][1], smoothstep(LIDS[i - 1][0], LIDS[i][0], t))
				break
		if now.call(LANDS):
			land()
		if pace == 1: # no gasps and coughs if there was no nuke
			for at: float in [0.82, 2.17, 4.9, 8.98]:
				if now.call(at):
					arena.play("ragged", null, randf_range(0.84, 1.13))
			if now.call(6.91) or now.call(7.93):
				arena.play("blood_drop", me.position, randf_range(0.86, 1.2))
			for when: float in SHOCKS:
				if now.call(when):
					aftershock()
			for when: float in RAINS:
				if now.call(when):
					rain(when < 3)
			if t > 1.6 and randf() < delta * 9: # what's burning up there drifts down on you
				var ember = arena.burst(me.position + Vector3(randfn(0, 2.2), 4.5, randfn(0, 2.2)), Color("ff8a30"), 2, 0.05)
				ember.direction = Vector3.DOWN
				ember.spread = 30
				ember.slowest = 0.8
				ember.fastest = 2.2
				ember.gravity = -0.6
				ember.life = 2.6
		if now.call(TRIES) or now.call(HAND): # on the floor beside you, on the side of your free hand
			planted = me.position + me.basis * Vector3(side() * UNDER.x, 0.022, UNDER.y)
			arena.play("chest_palm", planted, 1.07 if t < HAND else 0.88)
			arena.play("struggle_up" if t < HAND else "push_up")
		if now.call(TIMES.down.armed - 0.21):
			arena.play("find_gun")
		if now.call(SINKS): # you're not up yet
			planted = null
			daze = 1.0
			me.shake = maxf(me.shake, 0.8)
			me.body.speed += Vector3(side() * 0.8, -1.2, 0)
			me.arms.speed.y += 0.6
			arena.play("collapse")
		for when: float in COUGHS:
			if now.call(when):
				me.neck.speed += Vector3(-2.6, randf_range(-0.6, 0.6), randf_range(-0.8, 0.8))
				me.body.speed += Vector3(0, -0.9, -0.5)
				arena.play("cough_blood" if when == COUGHS[-1] else "cough", null, randf_range(0.85, 1.04))
				spit()
		if t > FOURS[0] and t < FOURS[1] and randf() < delta * 5: # blood runs out of the player's nose, onto the concrete below
			arena.stains.drip(me.camera.global_position - me.basis.z * randf_range(0.02, 0.16) + me.basis.x * randfn(0, 0.05), 0.045)
		if now.call(FOURS[1]):
			planted = null
		if now.call(KNEE):
			me.body.speed.y -= 0.7
			me.arms.speed.y -= 0.6
			arena.play("stand_up")
		if now.call(CATCHES):
			me.body.speed += Vector3(side() * -1.3, -1.1, 0)
			me.neck.speed.z += side() * 1.6
			me.arms.speed += Vector3(side() * -0.9, -1.2, 0)
			arena.play("boot_catch")
	elif how == "lands":
		if now.call(0.05):
			planted = me.position + me.basis * Vector3(side() * 0.12, 0.05, -0.46)
			arena.play("brace_fist", planted)
		if now.call(0.56):
			planted = null
			arena.play("knees_up", null, pace)
	elif how == "knocked":
		if now.call(BACK.knocked):
			me.shake = maxf(me.shake, 1.1)
			me.arms.speed += Vector3(0.5 * right, 1.2, 0.3)
			me.wrist.speed += Vector3(2, -1.2, -2.4)
			arena.play("floored", null)
			me.scuff(away, 20)
		if now.call(PUSHES[0]):
			planted = me.position + me.basis * Vector3(side() * UNDER.x, 0.022, UNDER.y - 0.14)
			arena.play("palm", planted)
			arena.play("spring_up", null)
		if now.call(PUSHES[1]):
			planted = null
	elif how == "stagger" and now.call(0.34):
		me.body.speed.y -= 1.0
		me.shake = maxf(me.shake, 0.6)
		arena.play("knee")
	if how != "lands": # a landing is no hiding place
		me.safe = maxf(me.safe, CARE if t < TIMES[how].over else 0.0)
		me.dodged = 0.0 if t < TIMES[how].over else 9.0 # what doesn't ask if you're safe asks this
	if helpless():
		me.sprinting = false
		me.dash = move_toward(me.dash, 0, delta * 6)
		me.held_for = 0
	if t >= TIMES[how].over + 0.2:
		how = ""

# The tower isn't done with the wave either: the roof jerks, everything on the roof hops, and the player slides a little.
func aftershock() -> void:
	me.shake = maxf(me.shake, 1.0)
	me.body.speed += Vector3(randf_range(-0.8, 0.8), 0.7, randf_range(-0.5, 0.5))
	me.neck.speed += Vector3(randf_range(-0.8, 0.8), 0, randf_range(-1.2, 1.2))
	if room(0.5) > 0.4:
		slides = away * 1.7
		if planted != null:
			arena.play("glove_skid", planted, 1.03 if t < FOURS[0] else 0.83)
	arena.play("aftershock", me.position + away * 4, randf_range(0.74, 1.07))
	for b: RigidBody3D in arena.get_tree().get_nodes_in_group("gibs"):
		if not b.freeze:
			b.apply_central_impulse(Vector3(randfn(0, 0.5), randf_range(1.5, 3.0), randfn(0, 0.5)) * b.mass)
	for e in arena.near(me.position, 9, "bodies"):
		for b: RigidBody3D in e.parts:
			b.apply_central_impulse(Vector3(randfn(0, 0.3), randf_range(1.0, 2.0), randfn(0, 0.3)) * b.mass)
	for k in 3:
		var dust = arena.burst(me.position + Vector3(randfn(0, 2.5), 0.05, randfn(0, 2.5)), Color("5a4636"), 14, 0.07)
		dust.direction = Vector3.UP
		dust.spread = 60
		dust.fastest = 2.0
		dust.life = 0.8

# A lump of the city comes down near the player, never on the player. While the screen is black the player only feels and hears the lump.
func rain(blind: bool) -> void:
	var out := Vector3.FORWARD.rotated(Vector3.UP, me.rotation.y + randf_range(0.45, 1.2) * [-1, 1].pick_random() if not blind else randf() * TAU) # beside what the player looks at, or the lump lies in front of the player's eyes
	var at: Vector3 = me.position + out * randf_range(3.0, 6.0)
	var under: Dictionary = arena.ray(at + Vector3.UP * 3, at + Vector3.DOWN * 0.6, Arena.SOLID)
	if not under or under.position.y > me.position.y + 0.3: # on a wall, or over the edge
		return
	var lump: RigidBody3D
	for k: int in [1, 0]:
		var size := Vector3(randf_range(0.5, 1), randf_range(0.3, 0.8), randf_range(0.5, 1)) * ([0.5, 0.2][k] as float)
		var look: Material = Arena.matte([Color("4c4a46"), Color("5e5648"), Color("3a3633")].pick_random()) if k == 0 or randf() < 0.4 else Arena.glow(Color("ff7a28"), 2.0)
		lump = arena.gib_body(Arena.mesh_box(size, look), Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), under.position + Vector3(k * 0.4, 9 + k * 2, 0)), AABB(-size / 2, size), Vector3(randfn(0, 0.6), -13, randfn(0, 0.6)), look)
	lump.create_tween().tween_callback(func() -> void: # the tween goes with the lump, if the game starts again meanwhile
		me.shake = maxf(me.shake, 0.75)
		me.body.speed.y += 0.5
		arena.play(["slab", "duct", "rebar"].pick_random(), under.position, randf_range(0.71, 1.09))
		var dust = arena.burst(under.position + Vector3.UP * 0.1, Color("6a5a48"), 26, 0.09)
		dust.direction = Vector3.UP
		dust.spread = 75
		dust.fastest = 4.5
		dust.damping = 4
		dust.life = 1.0).set_delay(0.55)

# Blood and spit, onto the floor.
func spit() -> void:
	var from: Vector3 = me.camera.global_position - me.camera.global_basis.z * 0.24 - me.camera.global_basis.y * 0.07
	var b = arena.burst(from, Arena.BLOOD, 9, 0.02)
	b.shine = 0
	b.direction = -me.camera.global_basis.z
	b.spread = 25
	b.slowest = 1.0
	b.fastest = 3.0
	b.life = 0.5
	arena.stains.drip(from, 0.09)

# Flat on your back.
func land() -> void:
	daze = 1.0
	arena.faint = 0.8
	me.shake = maxf(me.shake, 1.5)
	me.arms.speed += Vector3(0.6 * right, 1.4, 0.3)
	me.wrist.speed += Vector3(2.5, -1.5, -3)
	arena.play("out_cold" if me.down else "backfall")
	for k in 2:
		var b = arena.burst(me.position + Vector3.UP * 0.08, Color("5a4636"), 24, 0.07)
		b.direction = Vector3.UP * 0.4 + away
		b.spread = 90
		b.slowest = 1
		b.fastest = 4.5
		b.damping = 5
		b.gravity = -1.5
		b.life = 1.1

# How fast the wave moves the player.
func push() -> Vector3:
	return away * far * 3.2 * maxf(1 - t / 0.625, 0) + slides if how == "down" or t < 0.625 else Vector3.ZERO

func side() -> int: # of the free hand: a bow is held in the left
	return 1 if me.weapon().id == "bow" else -1

# On top of how you'd hold your head and your gun if you just stood there.
func pose(delta: float) -> void:
	var to := [Vector3.ZERO, Vector3.ZERO]
	var gun := [Vector3.ZERO, Vector3.ZERO]
	var much: float = arena.hud.movement.value
	if how != "":
		to = Armory.along(VIEW[how], t)
		gun = Armory.along(GUN[how], t)
		var over := smoothstep(BACK[how], BACK[how] + 0.48, t) if how in BACK else 0.0 # thrown forwards, you still end up on your back
		to[0].x *= lerpf(lerpf(0.45, 1.0 if back > 0 else -0.5, absf(back)), 1, over) if to[0].x > 0 else 1.0
		to[0].z *= -signf(right) * (0.6 + 0.6 * absf(right))
		if how == "lands": # looking at the enemies, not at the player's own knee
			to[0].x = maxf(to[0].x, minf(-0.6 - me.camera.rotation.x, 0))
		if how == "down" and t > LANDS: # you breathe hard, and hold on to what you can
			var gasp := sin((t - LANDS) * 4.6) * smoothstep(TIMES.down.over, 5.0, t)
			to[0].x += gasp * 0.024
			to[1].y += gasp * 0.018
			gun[0].y += gasp * 0.008
			if t > TRIES + 0.3 and t < SINKS: # your arm shakes under you
				to[1] += Vector3(randfn(0, 0.004), randfn(0, 0.006), 0) * smoothstep(TRIES + 0.3, SINKS, t)
	var quick := 1 - exp(-26 * delta)
	tilt = tilt.lerp(to[0] * Vector3(lerpf(0.4, 1, much), 1, much), quick)
	moved = moved.lerp(to[1] + Vector3.DOWN * stoops, quick)
	lift = lift.interpolate_with(Transform3D(Basis.from_euler(gun[1]), gun[0]), quick)
	me.head.position += moved
	me.head.rotation += Vector3(minf(tilt.x, maxf(1.45 - me.camera.rotation.x, 0)), 0, tilt.z)
	var held_as: Transform3D = me.gun.transform
	me.gun.transform = Transform3D(lift.basis * held_as.basis, held_as.origin + lift.origin) # the gun turns in the player's hand
	hold_up(delta)
	if by == "gun" and raised > 0:
		me.gun.transform = me.gun.transform.interpolate_with(in_fist(me.hands[0], held), smoothstep(0, 1, raised))

# --- Your free hand ---

# What the player puts between the eyes and the light of a KABOOM: the free hand, the left hand with the pistol of a pair ("left"), the left fist with whatever the
# fist has got ("fist"), or the right arm with the gun, while the left hand holds on to something or both hands reload ("gun"). The brute's arm comes up in graft.gd.
func comes_up() -> String:
	if me.graft.worn() or me.hands.size() > 1 and me.reloading > 0:
		return ""
	if me.hands.size() > 1 and me.one.away <= 0:
		return "left"
	if ["club", "staff", "axe"].any(me.holds.has):
		return "fist"
	return "gun" if me.holds.one_hand() or me.reloading > 0 else "hand"

# A gun whose grip is in that fist, both as the player's eyes see the places.
func in_fist(gun: Node3D, fist: Transform3D) -> Transform3D:
	return Transform3D(fist.basis.scaled_local(Vector3.ONE * 0.65), fist.origin - fist.basis * gun.get_node("right").position * 0.65)

# Where the left fist goes with the axe, the staff or a zombie's arm. usual: where the fist would be without a KABOOM.
func wards(usual: Vector3) -> Vector3:
	return usual.lerp(held_was.origin.lerp(held.origin, Engine.get_physics_interpolation_fraction()), warding())

func warding() -> float:
	return smoothstep(0, 1, raised) if by == "fist" else 0.0

# The hand comes up against the light, slowly, once the player has understood what the light is, and stays there until the wave is over. The hand goes along
# with how the player breathes and walks and turns, as the gun does, and never shakes. After the player has been thrown down the hand only ever goes to
# the floor, to push you up. A fist that has something comes up with that thing, the back of the fist to the eyes and the muzzle up and away.
func hold_up(delta: float) -> void:
	var bomb = arena.city.kaboom
	var wave: float = -bomb.due(me.position) # seconds since the wave was here
	var to := 0.0
	if planted != null:
		to = 1.0
	elif how in ["", "stand"] and bomb.since > SHIELDS.from and wave < (1.1 if how == "stand" else 0.0):
		to = 1.0
	var fresh := raised <= 0
	var wants := comes_up()
	if fresh:
		by = wants
	var busy: bool = wants != by or wants == "" or planted != null and by != "hand" or by == "gun" and (me.held_for > 0 or me.aim > 0) or me.draw > 0 or me.blow <= me.blows.BLOW_TIME or arena.over or me.hands_full()
	if busy:
		to = 0.0
	elif to and me.reloading > 0: # both hands go on with the reload, nearer to the eyes
		to = 0.4
	raised = move_toward(raised, to, delta * (1 / SHIELDS.takes if to and planted == null else 14.0 if how == "lands" and to else 5.0 if busy or planted != null or how in ["down", "stagger", "knocked", "lands"] else 0.8))
	if raised <= 0:
		if hand:
			hand.queue_free()
			hand = null
			var on_gun: Node3D = me.hands[0].get_node_or_null("right" if side() > 0 else "left")
			if on_gun and me.hands.size() == 1:
				on_gun.show()
		stoops = 0.0
		return
	if by == "left":
		pistol = me.hands[1].transform
	elif by == "hand" and not hand:
		hand = Node3D.new()
		Armory.shape(hand, "open" if how != "lands" else "fist", side())
		me.limbs.add_child(hand)
	held_was = held
	var s := side() if by != "gun" else 1
	if planted != null and not fresh: # when the roof slides the player along, the hand slides, too, or the arm would be pulled straight
		planted += (me.position - leant_at) * Vector3(1, 0, 1)
	leant_at = me.position
	if planted != null: # flat, under your weight, and turned in, or the player would see no elbow
		held = me.limbs.facing_point(planted, Vector3.DOWN, Basis(Vector3.UP, me.rotation.y + s * TURNS_IN) * Vector3.FORWARD)
		if how == "lands": # knuckles down
			held.basis = held.basis * Basis(Vector3.RIGHT, -0.9)
	elif to:
		# Between your eyes and the light, wherever you look, but never right across your view.
		var light: Vector3 = me.camera.global_basis.inverse() * (bomb.way + Vector3.UP * 0.3)
		var before := Vector3(light.x, light.y, -1) * 0.34 / maxf(-light.z, 0.25)
		before = Vector3((clampf(before.x * s, -0.08, 0.22) if light.z < 0 else 0.22 if light.x * s > 0 else -0.08) * s, clampf(before.y, -0.02, 0.16), -0.34)
		shields = shields.lerp(before, 1 - exp(-delta * 5))
		var breath: float = me.breath
		follows = follows.lerp(me.arms.at, 1 - exp(-delta * 4.5))
		bends = bends.lerp(me.wrist.at, 1 - exp(-delta * 4.5))
		var goes: Vector3 = Vector3(sin(breath * 0.45) * 0.006 + cos(me.bob) * -0.016 * me.pace, sin(breath - 0.6) * 0.009 + me.heave * 0.03 + (absf(sin(me.bob)) - 0.6) * 0.016 * me.pace, me.heave * -0.012) \
			+ Vector3(-bends.y, bends.x, 0) * 0.4 + Vector3(-me.torso.at.y * 0.16, me.torso.at.x * 0.12, 0) + follows * 1.4
		var turns: Vector3 = bends + Vector3(sin(breath * 0.8) * 0.03, sin(breath * 0.37) * 0.04, cos(me.bob) * 0.035 * me.pace)
		held = me.limbs.facing_point(shields + goes, Vector3(0, 0.1, -1).normalized(), Vector3(-s * 0.42, 1, 0.12).normalized())
		if by != "hand":
			var up := Vector3(-s * 0.3, 0.95, -0.25).normalized()
			var x := (Vector3.BACK * s).slide(up).normalized()
			held.basis = Basis(x, (-up).cross(x), -up)
		held.basis = Basis.from_euler(turns) * held.basis
	if fresh:
		held_was = held

# For every frame in between, before the player's arms are drawn (limbs.gd). The hand leaves the gun and comes back to the gun.
func show_hand(between: float) -> void:
	if by == "left" and raised > 0 and me.hands.size() > 1:
		me.hands[1].transform = pistol.interpolate_with(me.gun.transform.affine_inverse() * in_fist(me.hands[1], held_was.interpolate_with(held, between)), smoothstep(0, 1, raised))
	if not hand:
		return
	var on_gun: Node3D = me.hands[0].get_node_or_null("right" if side() > 0 else "left")
	if not on_gun:
		return
	on_gun.hide()
	var eyes: Transform3D = me.camera.global_transform
	var from: Transform3D = me.gun.global_transform * me.hands[0].transform * on_gun.transform
	var to := held_was.interpolate_with(held, between)
	if planted == null: # where the player's eyes see the hand
		to = eyes * to
	var e := smoothstep(0, 1, raised)
	var turn := from.basis.orthonormalized().get_rotation_quaternion().slerp(to.basis.orthonormalized().get_rotation_quaternion(), e)
	var low := eyes.basis * Vector3(side() * 0.05, -0.16, 0.05) * sin(e * PI) if planted == null else Vector3.UP * sin(e * PI) * 0.12
	hand.global_transform = Transform3D(Basis(turn).scaled(Vector3.ONE * lerpf(0.65, 0.92, e)), from.origin.lerp(to.origin, e) + low)
	# An arm has a fixed length: against the light the hand stays nearer, and to the floor the player goes further down.
	var wrist: Vector3 = eyes.affine_inverse() * (hand.global_transform * me.limbs.grip_of(hand).get_meta("wrist"))
	hand.global_position += eyes.basis * me.limbs.short_of(side(), wrist)
	var straight: float = me.limbs.socket(side(), wrist).distance_to(wrist) - me.limbs.ARM * me.limbs.PROPS # the elbow stays bent under the player's weight
	stoops = clampf(stoops + straight * 0.2, 0, 0.35) if planted != null and raised >= 1 else move_toward(stoops, 0, 0.01)
