extends RefCounted
# What the player has picked up to throw (loose.gd): a brick, a skull or a bell in the left fist, with the gun in the right hand, or a chair, a sink or a gas bottle in both hands, with
# the gun away. The thing hangs on a spring as heavy as the thing, V throws where the player looks, and F puts the thing down.
# Two holds (holds.gd): `lug` for the left hand and `load` for both hands.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const Loose := preload("res://game/loose.gd")
# Where the middle of the thing is, as the player's eyes see the thing: carried, drawn back, and at the end of the throw. Left hand, both hands.
const HELD := [[Vector3(-0.4, -0.35, -0.6), Vector3(-0.42, 0.04, -0.3), Vector3(-0.12, -0.02, -0.86)], [Vector3(0, -0.4, -0.7), Vector3(0.02, 0.02, -0.44), Vector3(0, -0.06, -0.9)]]
const FACES := ["skull", "head", "gnome", "relic"] # what has a face, and looks at the player
const COMES := 0.26 # seconds from the floor into the hand
const WINDS := [0.15, 0.24] # seconds the arm goes back, with nothing and with fifteen kilos,
const GOES := 0.07 # and then forward, until the thing leaves the hand
const TEACHES := 3
const RING := {again = 0.52, reach = 34.0, hurry = 1.5, lasts = 6.0} # seconds for a stroke out and a stroke back, metres that the dead hear the bell in the player's hand, and how much faster the dead come for so many seconds

var me: CharacterBody3D
var arena: Node3D
var kind := ""
var code := 0 # whose head (club.gd)
var both := false
var over: bool:
	get: return kind == ""
var look: Node3D
var fists: Array = [] # both gloves, for a thing that takes both hands
var from := Transform3D() # where the thing lay
var t := 0.0
var wind := -1.0 # seconds since the player began to throw
var rang := 9.0 # seconds since the player rang the bell
var shakes := 0.0 # 0-1, how hard the arm shakes the bell
var fresh := false # the player has let go of F since taking the thing
var swing: RefCounted # the weight of the thing on the arm
var at := Transform3D() # where the thing is, in the world
var speed := Vector3.ZERO # how fast the hand is, for a friend who sees the thing go
var dropped := -1 # the thing the player has just put down, which the boots leave alone for a moment
var rests := 0.0

func _init(player: CharacterBody3D) -> void:
	me = player
	swing = me.Spring.new(120, 13)

func holds() -> bool:
	return kind != ""

# F: the thing is off the floor, or out of the air.
func takes(b: RigidBody3D) -> void:
	arena = me.arena
	var what: String = b.get_meta("thing") if b.has_meta("thing") else "head"
	both = Loose.about(what).get("both", false)
	if not me.holds.take("load" if both else "lug", self):
		return
	var flew := b.linear_velocity.length() > 4
	var got: Array = arena.loose.takes(b)
	kind = got[0]
	code = got[1]
	from = got[2]
	t = 0.0
	wind = -1.0
	rang = 9.0
	shakes = 0.0
	fresh = false
	at = from
	swing.at = Vector3.ZERO
	swing.speed = Vector3.ZERO
	look = Loose.look(kind, code)
	look.top_level = true
	arena.game.add_child(look)
	look.global_transform = from
	if both:
		me.reloading = 0
		Armory.fists(me)
	else:
		me.limbs.hold_on(fist, "fist")
	var kg: float = Loose.about(kind).kg
	arena.play("lug_grip", null, 1.15 - kg * 0.02)
	arena.play(Loose.about(kind).sounds[0], from.origin, 1.2 - kg * 0.034, -3)
	if flew: # caught
		me.body.speed += Vector3(0, -0.6, 0.9) * minf(kg * 0.2, 1.5)
		me.rattle(0.4)
		arena.play_for_all("lug_catch", from.origin, 1.17 - kg * 0.027)
	me.body.speed.y -= 0.25 + kg * 0.07
	me.neck.speed.x -= 0.2 + kg * 0.04

# --- For holds.gd ---

func still() -> bool:
	return is_instance_valid(look) and not me.down

func let_go() -> void:
	puts_down(me.velocity + me.basis * Vector3(-0.4, 0.3, -0.8))

# F puts the thing down, unless F belongs to something more important.
func use() -> void:
	if wanted(): # the place that the thing belongs to (skulls.gd)
		arena.job.takes_use()
	elif kind == "bell" and wind < 0:
		if t > COMES and rang > RING.again:
			arena.hud.learn.call("tolled")
			rings()
	elif t > 0.2 and wind < 0:
		puts_down(me.velocity * 0.6 - me.basis.z * 0.9)

func hit() -> bool:
	winds()
	return true

func pace() -> float:
	return clampf(1.0 - (Loose.about(kind).get("kg", 0.0) - 3.0) * 0.022, 0.7, 1.0) if holds() else 1.0

func wanted() -> String:
	return arena.job.prompt() if arena.job and not arena.job.done else ""

func says() -> String:
	if wanted():
		return wanted()
	if kind == "bell":
		return "[F] Hold to ring   [V] Throw" if t > 0.3 and arena.hud.learnt("tolled") < TEACHES else ""
	if arena.hud.learnt("pitched") >= TEACHES or t < 0.3:
		return ""
	return "[V] Throw   [F] Put down"

# F with the bell in the hand (the user, 2026-12-31): two strokes, and as many more as the player holds F. Every enemy who hears the bell comes to the player, also the
# enemies who were still to come.
func rings() -> void:
	rang = maxf(rang - RING.again, 0.0) if shakes > 0.5 else 0.0
	arena.noise.made(at.origin, RING.reach, arena.coop.net.me if arena.coop else -1)
	for e: Node3D in arena.near(at.origin, RING.reach):
		if arena.is_ours(e) and e.health > 0 and e.rising <= 0 and not e.parts and e.lives_here() and e.kind not in ["crow", "leech", "gargoyle", "floater"]:
			if e.at_bell <= 0:
				e.called = Vector3.INF
			e.lost = 0.0
			e.pacing = RING.hurry
			e.pacing_left = RING.lasts

# Where the arm is in the shaking, -1 to 1. late: seconds that something stays behind the arm.
func stroke(late := 0.0) -> float:
	return sin((rang - late) * TAU / RING.again) * shakes

# --- Out of the hand ---

func winds() -> void:
	if wind >= 0 or t < COMES * 0.7:
		return
	wind = 0.0
	me.body.speed += Vector3(0.2, 0.15, 0.7)
	me.torso.speed.y += 1.2

func empties() -> void:
	kind = ""
	me.near.takes_off()
	if both:
		Arena.rid_all(me.grabbing)
		me.grabbing.clear()
		me.drawn = 0.0 # the gun comes up again
	else:
		me.limbs.lets_go()
	me.holds.end("load")
	me.holds.end("lug")
	Arena.rid(look)
	look = null

func puts_down(fast: Vector3) -> void:
	if not holds():
		return
	var what := kind
	var whose := code
	var where := clear_of_walls(at)
	empties()
	if not is_instance_valid(arena.level):
		return
	dropped = randi_range(1000, 1 << 30)
	rests = 1.0
	arena.loose.sends(dropped, what, whose, where, fast, Vector3(0.4, 0.2, 0.3))
	arena.play(Loose.about(what).sounds[0], where.origin, 1.1 - Loose.about(what).kg * 0.03, -4)

# Straight to where the player looks: a little higher the further away that is, because the thing falls on the way.
func throws() -> void:
	var what := kind
	var whose := code
	var kg: float = Loose.about(what).kg
	var eyes: Vector3 = me.camera.global_position
	var out: Vector3 = -me.camera.global_basis.z
	var there: Dictionary = arena.ray(eyes, eyes + out * 26, Arena.WORLD | Arena.ENEMY | Arena.ROOF)
	var to: Vector3 = there.position if there else eyes + out * 26
	var where := clear_of_walls(at)
	var fast := Loose.full_speed(what)
	var far: Vector3 = to - where.origin
	var time := far.length() / fast
	var goes: Vector3 = (far / maxf(time, 0.01) + Vector3.UP * 4.9 * time).normalized() * fast + me.velocity * 0.5
	empties()
	arena.hud.learn.call("pitched")
	arena.loose.sends(randi_range(1000, 1 << 30), what, whose, where, goes, me.camera.global_basis * Vector3(-7 + kg * 0.3, randf_range(-2, 2), randf_range(-2, 2)))
	arena.play("lug_cast", null, 1.22 - kg * 0.035, kg * 0.29 - 2)
	if kg > 3:
		arena.play("lug_strain", null, 1.16 - kg * 0.022, kg * 0.7 - 10)
	me.body.speed += Vector3(0, -0.2, -1.2 - kg * 0.08)
	me.neck.speed += Vector3(-0.7 - kg * 0.05, 0, 0.3)
	me.torso.speed.y -= 2.4
	me.stamina = maxf(me.stamina - kg * 0.012, 0)
	me.rested = 0

# Before a wall the hand holds the thing nearer, and the thing starts on the player's side of the wall.
func clear_of_walls(where: Transform3D) -> Transform3D:
	var eyes: Vector3 = me.camera.global_position
	var hit: Dictionary = arena.ray(eyes, where.origin, Arena.WORLD)
	if hit:
		where.origin = hit.position + (eyes - hit.position).normalized() * 0.3
	return where

# --- Every step ---

func step(delta: float) -> void:
	rests -= delta
	if rests <= 0:
		dropped = -1
	if not holds():
		return
	t += delta
	fresh = fresh or not Input.is_action_pressed("use")
	for k in 2: # the clapper strikes where the arm turns around
		var when: float = RING.again * (0.25 + 0.5 * k)
		if rang < when and rang + delta >= when:
			arena.play_for_all("hand_bell", at.origin, randf_range(0.97, 1.03) - 0.05 * k, 2 - 2 * k)
			me.torso.speed.y += 0.35 * (1 - 2 * k)
			me.neck.speed.z += 0.14 * (1 - 2 * k)
	rang += delta
	shakes = move_toward(shakes, float(rang < RING.again), delta * 8)
	if kind == "bell" and fresh and wind < 0 and rang >= RING.again and shakes > 0 and Input.is_action_pressed("use"):
		rings()
	var kg: float = Loose.about(kind).kg
	if both and (Input.is_action_just_pressed("melee") or Input.is_action_just_pressed("shoot")) and not arena.over:
		winds()
	if wind >= 0:
		wind += delta
		if wind >= back() + GOES:
			throws()
			return
	# The thing is a weight on the arms: the thing stays behind when the player turns or starts, and swings on.
	var by: Vector3 = me.basis.inverse() * (me.velocity - me.velocity_was)
	swing.speed -= by * Vector3(0.12, 0.05, 0.12) * minf(0.6 + kg * 0.05, 1.3)
	swing.at += Vector3(me.wrist.at.y * -0.02, me.wrist.at.x * 0.012, 0) * minf(kg * 0.2, 1.5)
	swing.step(Vector3(0, -0.012 * sin(me.bob * 2) * me.pace, 0), delta)
	swing.at = swing.at.limit_length(0.14)

func back() -> float:
	return lerpf(WINDS[0], WINDS[1], minf(Loose.about(kind).kg / 15.0, 1))

# Where the thing is, as the player's eyes see the thing.
func pose() -> Vector3:
	var way: Array = HELD[int(both)]
	var out: Vector3 = way[0]
	var size := Loose.size_of(kind)
	if both: # a big thing is held lower and further out, so the player sees past the thing
		out += Vector3(0, -size.y * 0.08, -size.z * 0.2)
	else:
		out += Vector3(-size.x * 0.25, 0, 0)
	if wind >= 0:
		var u := smoothstep(0, 1, minf(wind / back(), 1))
		out = out.lerp(way[1], u)
		if wind > back():
			out = way[1].lerp(way[2], (wind - back()) / GOES)
	out += Vector3(0.1 * stroke(), 0.13 * shakes + 0.03 * absf(stroke()), -0.06 * shakes + 0.045 * stroke(0.06)) # up, and from side to side with the whole arm
	out += swing.at + me.arms.at + Vector3(-me.wrist.at.y, me.wrist.at.x, 0) * 0.25
	if not both:
		out += me.PUMPS * me.pumps() * 0.5 * smoothstep(0, 1, me.dash)
	return me.fall.wards(out)

# Every frame, before the arms are drawn.
func show_at(_base: Vector3, _delta: float) -> void:
	if not is_instance_valid(look):
		return
	var eyes: Transform3D = me.camera.global_transform.orthonormalized()
	var tilt := Vector3(0.12 + swing.at.z * 1.5, 0.35 if not both else 0.0, swing.at.x * -1.8)
	if kind in FACES:
		tilt.y = -2.5
	if kind == "chair": # by the back and the seat, the legs ahead
		tilt = Vector3(-1.0, 0, 0) + tilt * 0.5
	if wind >= 0 and not both:
		tilt.x += 0.9 * smoothstep(0, 1, minf(wind / back(), 1))
	var grip := grip_of()
	if grip: # hangs from the fist, and swings around the fist
		tilt = Vector3(tilt.x * 0.6 + 0.3 * stroke(0.1), 0.35, tilt.z + 0.7 * stroke(0.05)) # the mouth of the bell flies out further than the fist
	at = Transform3D(eyes.basis * Basis.from_euler(tilt), eyes * (pose() + Vector3.UP * grip))
	at.origin -= at.basis.y * grip
	var there := from.interpolate_with(at, smoothstep(0, COMES, t))
	if t < COMES:
		at = there
	look.global_transform = there
	if both and me.grabbing.size() > 1:
		var size := Loose.size_of(kind)
		var here: Transform3D = me.camera.global_transform.affine_inverse() * there
		for i in 2:
			var side := 1.0 - i * 2
			var h: Node3D = me.grabbing[i]
			h.position = here.origin + Vector3(side * (minf(size.x, 0.62) / 2 + 0.035), 0.02, 0.05)
			h.rotation = Vector3(0.5, side * 0.3, side * -0.35)

# How far over the middle the handle of the thing is, 0 for a thing without a handle. The glove once held the bell from below like a brick (the user, 2026-12-31).
func grip_of() -> float:
	var about := Loose.about(kind)
	return about.grip - Loose.size_of(kind).y / 2 if about.has("grip") else 0.0

# The left glove: around the handle, or under and beside the thing.
func fist() -> Transform3D:
	if grip_of() and is_instance_valid(look):
		var held: Transform3D = me.limbs.clenched(look.global_transform * Vector3(0, grip_of(), 0), -me.camera.global_basis.z)
		return Transform3D(Basis(me.camera.global_basis.z.normalized(), 0.55 * stroke(0.05)) * held.basis, held.origin) # the wrist turns with the handle
	var size := Loose.size_of(kind) if holds() else Vector3.ONE * 0.2
	var eyes: Transform3D = me.camera.global_transform
	var where: Vector3 = look.global_position if is_instance_valid(look) else eyes * HELD[0][0]
	return me.limbs.clenched(where + eyes.basis * Vector3(-0.02, -minf(size.y, 0.4) * 0.42 - 0.02, 0.05), -eyes.basis.z)

# [which of LOOSE in mate.gd, which thing, where], for the player's friends.
func seen() -> Array:
	return ["head", code, look] if kind == "head" else ["thing", Loose.THINGS.keys().find(kind), look]
