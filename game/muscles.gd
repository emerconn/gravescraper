extends RefCounted
# Muscles for an enemy off the feet: hanging on a rope, dragged, floating, falling, on the back like a beetle, and dying. A limp enemy is a heap of parts on joints (ragdoll.gd). A muscle is
# one more joint between two parts that pulls the limb into a pose, with a strength that has a limit, so a strong rope wins against a weak arm. A pose changes all the time (`poses`),
# and nothing pushes the body from outside, so an enemy who kicks on a rope swings the way a real body swings.
# `moves` looks at every limp enemy a few times a second and gives muscles to the eight enemies nearest to the player. The muscles always end alone, and the body then comes to rest.
# On a friend's machine the enemy is a puppet and shows the pose that comes over the line, so friends see the same struggle.

const Arena := preload("res://game/arena.gd")
const Enemy := preload("res://game/enemy.gd")
static var most := 8 # enemies with muscles at once. Eight cost 0.6 ms a step in the debug engine, and nearly all of that because a body that struggles never rests
const STIFF := 70.0 # how hard a muscle pulls for each radian, how much the muscle brakes, and the most a muscle can do, in newton metres
const BRAKES := 4.0
const TORQUE := 46.0
const SPANS := 2.7 # how far a limb may turn while the muscles work: both hands get up to the neck. Usually an arm only turns by the `bend` of the piece
const FADES := 0.25 # seconds in which the last strength goes
const FALLS := 4.0 # m/s downwards: that is a fall
const CRAMPS := {curls = 1.5, arches = 1.3, kicks = 1.9, boxes = 2.6} # how an enemy dies, and seconds until the strength is gone: rolls up, bends back, one leg runs on, and both fists up like whatever burns
const TWITCH := 0.16 # seconds of the last twitch, some time later
const JOLT := 0.22 # seconds that current stiffens a body
const REACHES := 1.15 # metres over the floor, for a body of the usual size: from there down both arms go out to break the fall

static var busy: Array[RefCounted] = [] # all muscles there are

var e: Enemy
var how := ""
var t := 0.0
var clock := randf() * TAU # runs faster the harder the enemy fights
var strong := 1.0
var told := -1.0 # the strength the joints know
var over := 0.0 # seconds until the end, once the end has begun
var cramp := ""
var idle: Array[int] = [] # pieces that something else moves
var falling := true # until the body lies there
var twitches := 0.0 # when the last twitch comes, and which limb twitches
var limb := 0
var wall := Vector3.ZERO # the way to the tower, for an enemy who falls outside

# --- Who gets muscles ---

# In every step of a limp enemy (tumble in enemy.gd).
static func moves(who: Enemy, delta: float) -> void:
	if who.sinews:
		who.sinews.step(delta)
	elif (Engine.get_physics_frames() + who.tag) % 5 == 0 and not (who.health <= 0 and who.wracked):
		var why := wants(who)
		if why:
			gives(who, why)

# What a limp enemy would do now, or "" for nothing.
static func wants(who: Enemy) -> String:
	if who.boss or who.frozen > 0 or who.parts.size() < 3 or who.parts[0].freeze:
		return ""
	if who.sinews and who.sinews.how == "volts":
		return "volts"
	if who.health <= 0:
		return "falls" if who.plummets and who.parts[0].linear_velocity.y < -FALLS else "" if who.plummets or who.shattered else "dies"
	if who.yanked and Engine.get_physics_frames() - who.yanked[0] < 25:
		return "clawed" if who.yanked[1] < 0 else "hangs" if who.yanked[2] else "drags"
	if who.held > 0:
		return "floats"
	if who.parts[0].linear_velocity.y < -FALLS or who.goals or who.parts[0].linear_velocity.length() > FALLS * 1.5:
		return "falls"
	if "floored" in who and who.floored > 0 and who.resting > 0:
		return "beetle"
	if who.arena.lean.far > who.arena.lean.LOOSE and not who.arena.lean.pours_out(): # the floor leans, and the enemy lies there and holds on (claws in lean.gd)
		return "slides"
	return ""

static func gives(who: Enemy, why: String) -> void:
	busy = busy.filter(func(m: RefCounted) -> bool: return is_instance_valid(m.e) and m.e.sinews == m)
	if most <= 0:
		return
	if busy.size() >= most: # the enemy furthest away goes limp
		var me: Vector3 = who.arena.player.position
		var far := func(m: RefCounted) -> float: return m.e.position.distance_squared_to(me)
		var last: RefCounted = busy.reduce(func(a: RefCounted, b: RefCounted) -> RefCounted: return a if far.call(a) > far.call(b) else b)
		if far.call(last) < who.position.distance_squared_to(me) * 1.2 + 1:
			who.wracked = who.wracked or who.health <= 0
			return
		last.ends()
	who.sinews = new(who, why)
	busy.append(who.sinews)

func _init(who: Enemy, why: String) -> void:
	e = who
	begins(why)
	for piece in e.pieces:
		if not piece.has("link") or not is_instance_valid(piece.link) or piece.has("muscle"):
			continue
		piece.link.swing_span = maxf(SPANS, piece.bend)
		piece.link.twist_span = 1.2
		var j := Generic6DOFJoint3D.new()
		j.top_level = true
		j.position = piece.link.position
		j.node_a = piece.link.node_a
		j.node_b = piece.link.node_b
		for x: String in ["x", "y", "z"]:
			j.set("linear_limit_%s/enabled" % x, false) # the old joint holds, this one only turns
			j.set("angular_limit_%s/enabled" % x, false)
			j.set("angular_spring_%s/enabled" % x, true)
			j.set("angular_spring_%s/stiffness" % x, STIFF)
			j.set("angular_spring_%s/damping" % x, BRAKES)
			j.set("angular_drive_%s/torque_limit" % x, 0.0)
		e.add_child(j)
		e.joints.append(j) # whatever takes the joints of the body away takes the muscles, too
		piece.muscle = j

func begins(why: String) -> void:
	how = why
	t = 0.0
	over = 0.0
	told = -1.0
	wall = Vector3.ZERO
	falling = true
	idle.assign([3, 5, 8, 10] if how == "clawed" else [])
	if how == "dies":
		var burns: bool = e.torch or e.skin.albedo_color.v < 0.4 or e.arena.player.smith.fires.any(func(f: Array) -> bool: return is_same(f[0], e))
		cramp = "boxes" if burns else "arches" if e.arena.shock.fields else ["curls", "curls", "arches", "kicks"].pick_random()
		twitches = CRAMPS[cramp] + randf_range(0.4, 1.5)
		limb = [2, 4, 3, 5].pick_random()

# --- Every step ---

func step(delta: float) -> void:
	if e.parts.is_empty():
		ends()
		return
	t += delta
	if Engine.get_physics_frames() % 6 == 0:
		var why := wants(e)
		if why and why != how and not (how == "dies" and e.health <= 0):
			begins(why)
		elif not why and how != "dies" and over <= 0: # landed, let go of, or cut off
			over = FADES
	if over > 0:
		over -= delta
		strong = minf(strong, maxf(over / FADES, 0))
		if over <= 0:
			ends()
			return
	else:
		poses(delta)
	if not e.sinews: # the pose was the last
		return
	if absf(strong - told) > 0.06 or strong <= 0.0 and told > 0:
		told = strong
		for i in e.pieces.size():
			if e.pieces[i].has("muscle"):
				for x in ["x", "y", "z"]:
					e.pieces[i].muscle.set("angular_drive_%s/torque_limit" % x, 0.0 if i in idle else TORQUE * strong * e.size)
	if strong > 0.05 and Engine.get_physics_frames() % 10 == 0:
		for b in e.parts:
			b.sleeping = false

# The limb turns against whatever the limb hangs from: x lifts an arm or a thigh ahead, and bends an elbow. A knee bends the other way.
func put(i: int, x: float, y := 0.0, z := 0.0) -> void:
	if i < e.pieces.size() and e.pieces[i].has("muscle"):
		e.pieces[i].muscle.set_angular_target_rotation(Quaternion.from_euler(Vector3(x, y, z)))

func poses(delta: float) -> void:
	match how:
		"hangs": hangs(delta)
		"drags": drags(delta)
		"floats": rows(delta, 6.5, 0.75)
		"falls": falls(delta)
		"beetle": beetle(delta)
		"dies": dies()
		"clawed": clawed(delta)
		"slides": slides(delta)
		"volts": volts()

# On a rope, with nothing under the feet. By the neck: both hands at the noose, now and then one hand lets go and claws at the air, and the legs run. By a leg or an arm: the enemy rolls up to get at the rope.
# The strength goes with the enemy's health, and at the end only shivers are left.
func hangs(delta: float) -> void:
	var life := clampf(float(e.health) / maxi(e.max_health, 1), 0, 1)
	var wild := smoothstep(0.08, 0.6, life) * (0.72 + 0.28 * sin(t * 1.7)) # comes in waves
	clock += delta * lerpf(4.0, 13.0, wild)
	if wild > 0.08 and fmod(clock, PI) < delta * lerpf(4.0, 13.0, wild) and e.pieces.size() > 9 and e.pieces[7 if sin(clock) > 0 else 9].has("muscle"):
		e.arena.play_for_all("rope_kick", e.parts[0].position, randf_range(0.81, 1.22), linear_to_db(wild))
	var shiver := (1 - smoothstep(0.1, 0.3, life)) * 0.16 * sin(t * 47)
	strong = lerpf(0.22, 1.0, wild)
	var i: int = e.yanked[1]
	var by_neck: bool = i in [0, 1]
	for k in 2:
		var side := k * 2 - 1.0
		var claws := smoothstep(0.35, 0.6, sin(t * 1.3 + k * 2.6)) * wild
		if by_neck:
			put(3 + k * 2, lerpf(2.45, 1.5 + sin(clock * 0.9 + k * 2) * 0.9, claws) + shiver, 0, lerpf(side * -0.3, side * 0.7, claws))
			put(8 + k * 2, lerpf(2.1, 0.7 + 0.5 * sin(clock * 1.1 + k), claws))
		else:
			put(3 + k * 2, 2.5 + 0.5 * sin(clock * 0.8 + k * 2.2), 0, side * 0.25)
			put(8 + k * 2, 0.6 + 0.5 * sin(clock + k * 1.7))
		var runs := clock + k * PI
		put(2 + k * 2, (0.75 + 0.95 * sin(runs)) * lerpf(0.25, 1.0, wild) + shiver, 0, side * 0.12)
		put(7 + k * 2, -(0.75 + 0.75 * cos(runs)) * lerpf(0.3, 1.0, wild) - shiver)
	put(1, -0.35 + 0.35 * sin(clock * 0.4), 0.5 * sin(clock * 0.23), 0.25)
	var rolls := maxf(sin(t * 2.4), 0) * wild
	put(e.HIPS, (0.4 * sin(clock * 0.5) * wild if by_neck else 1.15 * rolls) + shiver, 0, 0.28 * sin(clock * 0.31) * wild)

# Pulled over the floor: both heels against the pull, the trunk back, and the hands at the rope or in the floor.
func drags(delta: float) -> void:
	clock += delta * 9.0
	strong = 0.95
	var by_neck: bool = e.yanked[1] in [0, 1]
	for k in 2:
		var side := k * 2 - 1.0
		var digs := maxf(sin(clock + k * PI), 0)
		put(2 + k * 2, 1.35 - 0.7 * digs, 0, side * 0.22)
		put(7 + k * 2, -0.15 - 1.1 * digs)
		if by_neck:
			put(3 + k * 2, 2.4 + 0.2 * sin(clock * 0.7 + k), 0, side * -0.25)
			put(8 + k * 2, 2.0)
		else:
			put(3 + k * 2, 1.7 + 0.8 * sin(clock * 0.8 + k * PI), 0, side * 0.45)
			put(8 + k * 2, 0.7 + 0.5 * cos(clock * 0.8 + k * PI))
	put(1, -0.4, 0.4 * sin(clock * 0.3), 0)
	put(e.HIPS, 0.35 + 0.2 * sin(clock * 0.5))

# Nothing to hold on to: both arms go round like the arms of a mill, and the legs run on.
func rows(delta: float, fast: float, much: float) -> void:
	clock += delta * fast
	strong = 0.85
	for k in 2:
		var side := k * 2 - 1.0
		var turns := clock + k * PI * 0.8
		put(3 + k * 2, 1.5 + 1.35 * much * sin(turns), 0, side * (0.75 + 0.55 * cos(turns)) * much)
		put(8 + k * 2, 0.45 + 0.35 * sin(turns + 1.2))
		put(2 + k * 2, 0.55 + 0.8 * much * sin(clock * 0.9 + k * PI), 0, side * 0.2)
		put(7 + k * 2, -0.75 - 0.6 * much * cos(clock * 0.9 + k * PI))
	put(1, 0.3, 0.35 * sin(clock * 0.4), 0)
	put(e.HIPS, 0.25 * sin(clock * 0.5), 0, 0.2 * sin(clock * 0.37))

# Off the tower the enemy turns to the wall while falling, and claws at the wall. Too late.
func falls(delta: float) -> void:
	var out: bool = not e.arena.is_roof(e.position) and e.parts[0].linear_velocity.y < -FALLS * 0.5
	if out and not wall:
		wall = tower_from(e.position)
	if not out or not wall:
		if not out and braces():
			strong = 1.0
		else:
			rows(delta, 11.0, 1.0)
		return
	clock += delta * 12.0
	strong = 1.0
	var torso := e.parts[0]
	var off: Quaternion = (Basis.looking_at(wall) * torso.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	torso.angular_velocity = torso.angular_velocity.lerp((off.get_axis() * wrapf(off.get_angle(), -PI, PI) * 7.0).limit_length(9.0), 1 - exp(-delta * 22))
	for k in 2:
		var side := k * 2 - 1.0
		put(3 + k * 2, 2.1 + 0.75 * sin(clock + k * PI), 0, side * 0.2)
		put(8 + k * 2, 0.35 + 0.35 * cos(clock + k * PI))
		put(2 + k * 2, 0.9 + 0.6 * sin(clock + k * PI + 1), 0, side * 0.3)
		put(7 + k * 2, -1.1 - 0.4 * cos(clock + k * PI))
	put(1, -0.5)
	put(e.HIPS, 0.0)

# The way from there to the nearest part of the floor, or zero when no floor is near.
func tower_from(at: Vector3) -> Vector3:
	var cell: Vector2i = e.arena.cell_of(at)
	for far in range(1, 7):
		for way: Vector2i in Arena.Floors.WAYS:
			if e.arena.map.get(cell + way * far, " ") != " ":
				return Vector3(way.x, 0, way.y)
	return Vector3.ZERO

# A brute on the back: arms and legs beat the air.
func beetle(delta: float) -> void:
	clock += delta * 6.0
	strong = 1.0
	for k in 2:
		var side := k * 2 - 1.0
		put(3 + k * 2, 1.5 + 0.75 * sin(clock + k * 2.3), 0, side * (0.5 + 0.35 * sin(clock * 0.7 + k)))
		put(8 + k * 2, 0.6 + 0.4 * sin(clock * 1.2 + k))
		put(2 + k * 2, 1.35 + 0.5 * sin(clock * 0.9 + k * PI), 0, side * 0.3)
		put(7 + k * 2, -1.2 - 0.6 * cos(clock * 0.9 + k * PI))
	put(1, 0.45 + 0.2 * sin(clock * 0.8), 0.4 * sin(clock * 0.5), 0)
	put(e.HIPS, 0.3 * sin(clock * 0.6))

# The body cramps, the strength runs out, and some time later one limb twitches for the last time.
func dies() -> void:
	var lasts: float = CRAMPS[cramp]
	if falling and t < 0.8: # still on the way down
		if braces():
			strong = 1.0
			t = minf(t, 0.7)
			return
		if e.parts[0].position.y - e.ground < 0.35 * e.size:
			falling = false
			t = 0.0
	if t >= lasts:
		if t > twitches + TWITCH:
			ends()
			return
		strong = float(t > twitches) * 0.8
		if t > twitches:
			if t - e.get_physics_process_delta_time() <= twitches:
				e.arena.sounds.on_stone(e, limb + 5, true)
			put(limb, 1.1 if limb in [2, 4] else 0.9)
			put(limb + 5, -0.9 if limb in [2, 4] else 1.2)
		return
	var u := t / lasts
	if t >= 0.18 and t - e.get_physics_process_delta_time() < 0.18:
		e.arena.sounds.on_stone(e, 7 if limb % 2 == 0 else 9, false)
	var tight := smoothstep(0.0, 0.18, u)
	strong = tight * (1 - smoothstep(0.55, 1.0, u)) * (0.9 if e.health <= 0 else 1.0)
	var shakes := 0.07 * sin(t * 51) * tight
	for k in 2:
		var side := k * 2 - 1.0
		match cramp:
			"curls": # round the wound, knees to the chest
				put(3 + k * 2, 0.75 + shakes, 0, side * -0.55)
				put(8 + k * 2, 2.0)
				put(2 + k * 2, 1.5 + shakes - 0.3 * k)
				put(7 + k * 2, -1.8 + 0.4 * k)
			"arches": # bent back, with claws
				put(3 + k * 2, -0.5 + shakes, 0, side * 0.5)
				put(8 + k * 2, 1.5 + shakes)
				put(2 + k * 2, -0.35 + shakes)
				put(7 + k * 2, -0.2 - 0.5 * absf(sin(t * 9 + k)))
			"kicks": # one leg runs on, slower and slower
				var runs := sin(t * lerpf(17, 7, u) + k)
				put(3 + k * 2, 0.4, 0, side * 0.3)
				put(8 + k * 2, 1.1)
				put(2 + k * 2, 0.5 + 0.7 * runs * float(k == limb % 2))
				put(7 + k * 2, -0.6 - 0.6 * runs * float(k == limb % 2))
			"boxes": # the heat pulls all limbs in, slowly
				var slow := smoothstep(0.0, 0.7, u)
				put(3 + k * 2, 1.35 * slow, 0, side * -0.1)
				put(8 + k * 2, 2.1 * slow)
				put(2 + k * 2, 0.9 * slow)
				put(7 + k * 2, -1.3 * slow)
	put(1, 0.55 if cramp in ["arches"] else -0.5)
	put(e.HIPS, {curls = 0.75, arches = -0.6, kicks = 0.1, boxes = 0.35}[cramp] + shakes)

# In the claw of the iron coffin (vise.gd): the legs run in the air. The hands beat on the glass, and vise.gd moves the hands.
func clawed(delta: float) -> void:
	var life: float = e.yanked[2]
	clock += delta * 13.0
	strong = maxf(life, 0.15)
	for k in 2:
		var runs := clock + k * PI
		put(2 + k * 2, 0.8 + 0.9 * sin(runs) * life, 0, (k * 2 - 1) * 0.12)
		put(7 + k * 2, -0.8 - 0.7 * cos(runs) * life)
	put(1, 0.0)
	put(e.HIPS, 0.3 * sin(clock * 0.5) * life)

# On a floor that leans: hand over hand up the slope, and the feet look for a hold.
func slides(delta: float) -> void:
	clock += delta * 5.5
	strong = 0.9
	for k in 2:
		var side := k * 2 - 1.0
		put(3 + k * 2, 2.1 + 0.7 * sin(clock + k * PI), 0, side * 0.25)
		put(8 + k * 2, 0.5 + 0.45 * cos(clock + k * PI))
		put(2 + k * 2, 0.45 + 0.45 * sin(clock + k * PI + 1.2), 0, side * 0.3)
		put(7 + k * 2, -0.7 - 0.5 * cos(clock + k * PI + 1.2))
	put(1, 0.5)
	put(e.HIPS, 0.0, 0, 0.15 * sin(clock * 0.5))

# Current stiffens every limb at once, and the body slaps the floor.
func volts() -> void:
	if t > JOLT:
		ends()
		return
	strong = 1.6
	for k in 2:
		var side := k * 2 - 1.0
		put(3 + k * 2, -0.4 if limb % 2 else 0.9, 0, side * 0.4)
		put(8 + k * 2, 1.9)
		put(2 + k * 2, -0.4 if limb % 2 else 0.7)
		put(7 + k * 2, -0.1 if limb % 2 else -1.2)
	put(1, 0.6)
	put(e.HIPS, -0.7 if limb % 2 else 0.6)

# A body near a generator, the living and the dead (shock.gd).
static func shocks(who: Enemy) -> void:
	if who.parts.size() < 3 or who.parts[0].freeze or who.sinews and who.sinews.how not in ["volts", "dies"]:
		return
	if who.sinews:
		who.sinews.begins("volts")
	else:
		gives(who, "volts")
	if who.sinews:
		who.sinews.limb = randi()

# Both arms go down to the floor to break the fall, whichever way the body falls. False when the floor is not that near.
func braces() -> bool:
	var torso := e.parts[0]
	if torso.position.y - e.ground > REACHES * e.size or torso.position.y - e.ground < 0.35 * e.size or torso.linear_velocity.y > -0.6:
		return false
	var down := torso.global_basis.orthonormalized().inverse() * Vector3.DOWN
	for k in 2:
		var side := k * 2 - 1.0
		var way := (down + Vector3(side * 0.25, 0, -0.35)).normalized()
		if e.pieces[3 + k * 2].has("muscle"):
			e.pieces[3 + k * 2].muscle.set_angular_target_rotation(Quaternion(Vector3.DOWN, way))
		put(8 + k * 2, 0.35)
		put(2 + k * 2, 0.5)
		put(7 + k * 2, -0.8)
	put(1, -0.4 if down.z < 0 else 0.5) # the head goes away from the floor
	return true

# --- The end ---

# The muscles go, and each limb turns only as far as a limb usually does again. Nothing jerks: a limb that is further off keeps the angle.
func ends() -> void:
	if not is_instance_valid(e):
		return
	for piece in e.pieces:
		if piece.has("muscle"):
			if is_instance_valid(piece.muscle):
				e.joints.erase(piece.muscle)
				piece.muscle.queue_free()
			piece.erase("muscle")
			if piece.has("link") and is_instance_valid(piece.link) and piece.has("part") and e.pieces[piece.on].has("part"):
				var turned: Basis = e.pieces[piece.on].part.global_basis.orthonormalized().inverse() * piece.part.global_basis.orthonormalized()
				piece.link.swing_span = clampf((turned * Vector3.UP).angle_to(piece.link.get_meta("straight")) + 0.1, piece.bend, SPANS)
	e.wracked = e.wracked or e.health <= 0
	e.sinews = null
