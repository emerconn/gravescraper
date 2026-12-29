extends RefCounted
# The player falls off the tower while HANGMAN'S ROPE is still in the player's gun and the first end is stuck in a wall, a post or the floor (`arena.ropes.line`).
# The rope gets tight with a jerk, the player hangs on the gun, and Space climbs up the rope, hand over hand. Once for each rope: after a while the rope gives way,
# and the player falls on as without a rope. F stays with the zipline hook (hook.gd) the whole time, and the last metres over the edge are the hook's (`arrives`).

const SLACK := 4.2 # metres that the player falls into the rope
const BITES := 0.32 # seconds until the rope has stopped the fall
const HOLDS := 10.0 # seconds until the rope gives way
const CLIMBS := 3.1 # m/s
const HAND := 0.42 # seconds for each hand

var arena: Node3D
var mood := "" # jerks, hangs, climbs
var by_friend := false # a friend has shot the rope, and pulls
var t := 0.0
var speed := Vector3.ZERO
var low := 0.0 # how far under the edge the player hangs
var stepped := -9 # the last step of the game that this script saw. After a gap the player is somewhere else altogether

func _init(from: Node3D) -> void:
	arena = from

func could() -> bool:
	var me = arena.player
	if by_friend:
		return me.edge.how == "falls" and not (arena.over or arena.collapse or me.last.doomed)
	var rope: RefCounted = arena.ropes.held
	return rope != null and not rope.going and rope.ends[0].kind == "fixed" and me.edge.how == "falls" and not me.edge.chosen \
		and not (arena.over or arena.collapse or arena.freefall.how or me.last.together or me.last.doomed or me.last.how == "falls" and me.last.enters)

# A friend's rope reaches the player who hangs outside or falls (ropes.gd). The player hangs there no longer.
func saved() -> void:
	var me = arena.player
	if arena.over or arena.collapse or me.last.doomed or me.edge.how not in ["hangs", "falls"]:
		return
	by_friend = true
	mood = ""
	stepped = Engine.get_physics_frames()
	me.shake = maxf(me.shake, 0.8)
	arena.hud.announce("A FRIEND'S ROPE\nHold on")
	if me.edge.how == "hangs":
		by_friend = false
		me.hook.arrives()

func says() -> String:
	return {hangs = "[SPACE] Climb up the rope", climbs = "[SPACE] Climb up the rope"}.get(mood, "") if t < 3 or mood == "hangs" else ""

# Sixty times a second while the player falls (edge.gd). True if the rope holds the player now.
func step(delta: float) -> bool:
	if Engine.get_physics_frames() - stepped > 2:
		mood = ""
		by_friend = false
	stepped = Engine.get_physics_frames()
	if not could():
		if mood: # the stone with the hook broke, or the player let go
			slips()
		by_friend = false
		return false
	var me = arena.player
	var e: RefCounted = me.edge
	var top: Vector3 = e.top(e.s)
	var under: Vector3 = top + e.off * 1.9 # clear of the ledges on the wall, or the player sees nothing but stone
	t += delta
	if mood == "":
		if top.y - e.eyes.y < SLACK and not by_friend or me.hook.mood in ["flies", "bites", "pulls"]:
			return false
		turn_to("jerks")
		speed = me.last.speed if me.last.how == "falls" else Vector3.DOWN * 17 * e.t
		if me.last.partner: # the jerk throws off an enemy who clings to the player
			me.last.kicks_left = 1
			me.last.kicked = 9.0
			me.last.kicks()
		me.hook.gone()
		arena.ropes.sound("rope_slam", null, 0.7, 4)
		arena.ropes.crumbs(top, 24)
		me.shake = maxf(me.shake, 1.3)
	me.safe = maxf(me.safe, 0.5)
	var sway: Vector3 = e.along * sin(t * 1.7) * 0.35 * exp(-t * 0.18) + e.off * 0.2 * absf(sin(t * 2.3)) * exp(-t * 0.3)
	match mood:
		"jerks":
			e.eyes += speed * delta * (1 - clampf(t / BITES, 0, 1)) ** 2
			e.struggles = 1.0
			me.neck.speed += Vector3(0.8, 0, randf_range(-0.6, 0.6))
			if t >= BITES:
				low = top.y - e.eyes.y
				e.yaw_left = angle_difference(me.rotation.y, atan2(e.off.x, e.off.z))
				e.pitch_left = 0.75 - me.camera.rotation.x
				e.turned = 0.0
				e.turns_in = 0.5
				me.limbs.hold_on(on_rope, "fist")
				turn_to("hangs")
		"hangs":
			e.eyes = e.eyes.lerp(under + Vector3.DOWN * low + sway, 1 - exp(-delta * 5))
			e.roll = sin(t * 1.7) * 0.06 * arena.hud.movement.value
			if t > HOLDS * 0.6 and randf() < delta * 3: # one strand after another
				arena.ropes.sound("snag", null, 1.3, -4)
				me.shake = maxf(me.shake, 0.4)
			if e.wants_up > 0 or by_friend:
				e.wants_up = 0.0
				turn_to("climbs")
			elif t > HOLDS:
				var rope: RefCounted = arena.ropes.held
				arena.ropes.held = null
				rope.snaps()
				slips()
				return false
		"climbs":
			var pull := sin(PI * fposmod(t / HAND, 1.0))
			if floori(t / HAND) != floori((t - delta) / HAND):
				arena.ropes.sound("hauling", null, 0.8)
				me.arms.speed += Vector3(randf_range(-0.4, 0.4), -0.9, 0.6)
			low -= CLIMBS * delta * pull * PI / 2 * (4.0 if by_friend else 1.0)
			e.eyes = e.eyes.lerp(under + Vector3.DOWN * low + sway * 0.5, 1 - exp(-delta * 12))
			e.roll = sin(t * PI / HAND) * 0.05 * arena.hud.movement.value
			if low < 0.8:
				mood = ""
				by_friend = false
				arena.ropes.drops()
				me.hook.arrives()
	return true

# The rope holds the player no longer, and the fall goes on from right here.
func slips() -> void:
	mood = ""
	var e: RefCounted = arena.player.edge
	if e.how == "falls":
		e.t = 0.0
		e.from = e.eyes
		arena.player.limbs.hold_on(e.glove, "open") # and the hand gropes about, as in any fall

# The player's left fist on the rope, over the gun. In a climb the fist goes up the rope, and the rope comes down with the fist.
func on_rope() -> Transform3D:
	var me = arena.player
	var top: Vector3 = me.edge.top(me.edge.s) + Vector3.UP * 0.1
	var from: Vector3 = me.flash_mesh.global_position
	var high := 0.16 + (0.3 * absf(cos(PI * t / HAND / 2)) if mood == "climbs" else 0.1)
	var at := Geometry3D.get_closest_point_to_segment(me.camera.global_transform * Vector3(-0.06, high, -0.5), from, top)
	return me.limbs.clenched(at, (top - from).normalized())

func turn_to(what: String) -> void:
	mood = what
	t = 0.0
