extends RefCounted
# Bodies take up room. The player can't walk through an enemy, and neither can the iron coffin (mech.gd). A player who leans on an enemy of
# the player's size slowly pushes the enemy back, and after a moment shoulders the enemy aside, so no crowd ever shuts the player in. Run or dash
# into an enemy and the enemy goes down, which costs breath. A brute is a wall, unless the player weighs four tons and comes at the brute with jets behind.
# None of this is done by the physics engine: bulk.gd only takes away the part of a step that would lead into an enemy (`meets`), just
# before that step is made. So no enemy can ever hold the player by standing there, or throw the player anywhere.

const Arena := preload("res://game/arena.gd")
const YOU := 0.4 # metres from the player's middle to where the player ends,
const COFFIN := 0.95 # and the iron coffin, with room for the arms of an enemy that stands before the coffin's glass
const ENEMY := 0.38 # and an enemy of the player's size. Together the two say how near sidestep.gd lets an enemy come
const HEAVY := 0.65 # a brute or a boss, for each metre of the enemy's size
const GIVES := 0.8 # metres a second that an enemy moves back when the player leans on the enemy
const BARGES := 0.45 # seconds of leaning until the enemy is shouldered aside
const KNOCKS := 3.6 # metres a second. Faster than this, running, and the enemy is knocked back,
const FLOORS := 6.0 # and faster than this the enemy goes down
const BREATH := {stagger = 0.12, floors = 0.2, wall = 0.18} # what each costs
const SHUT_IN := 0.8 # seconds without any way out until the player gets one
const SMALL := ["leech", "crow"]
const UPRIGHT := 0.75 # metres above the floor. A body whose chest is higher than that is still falling, and in the way

var me: CharacterBody3D
var arena: Node3D:
	get: return me.arena
var clock := 0.0
var leaned := {} # enemy's id: how long the player has leaned on the enemy
var ran_into := {} # and when the player last ran into the enemy
var wedged := 0.0
var free := 0.0 # seconds in which nobody is in the way

func _init(player: CharacterBody3D) -> void:
	me = player

# Where the enemy's middle is, and how near to that the player or the coffin (wide) may come. Nothing if the enemy isn't in the way.
func body_of(e: Node3D, wide: float) -> Array:
	if e.rising > 0.5 or e.held > 0 or e.clutch or e.lurks or e.clinging or e.goes_down or e.kind in SMALL:
		return []
	if e.parts:
		var high: float = e.parts[0].position.y - me.position.y
		return [e.parts[0].position, wide + 0.25 * e.size] if high > UPRIGHT * e.size and high < 2.2 and not e.goals and not e.stake and not e.parts[0].freeze else []
	if e.health <= 0 and not e.giant and e.dying <= 0:
		return []
	if e.giant:
		if e.has_method("nearest_part"):
			var part: Vector3 = e.nearest_part(me.position + Vector3.UP)[1]
			return [part, 1.1 + wide] if absf(part.y - me.position.y - 1) < 2.4 else []
		return [e.nearest_to(me.position), 0.35 + wide]
	if e.volts and e.volts.falls: # stiff as a board, and on the way down (shock.gd)
		return []
	if e.upset and not e.upset is Arena.Enemy.Brink or e.slams and (e.headlong or e.seized >= 0) or e.kind == "floater" and e.floats() \
			or e.kind == "gargoyle" and e.mood not in ["ground", "perch"]:
		return [] # the enemy flies, or is on the way past the player
	var up: float = me.position.y - e.position.y
	if up > (0.55 if e.crawling else 1.5 * e.size) or up < (-1.7 if wide == YOU else -2.4):
		return []
	if e.rouse and e.rouse.old_hull: # still on the floor
		return []
	if e.crawling:
		return [e.position + e.basis.z * clampf((me.position - e.position).dot(e.basis.z), -0.4, 0.4) * e.size, 0.2 + wide]
	return [e.position, wide + (HEAVY * e.size if is_heavy(e) else ENEMY)]

static func is_heavy(e: Node3D) -> bool:
	return e.slams or e.boss or e.giant or e.kind == "gargoyle"

# Every enemy a step at that speed would lead into: [enemy, away from the enemy, how fast into the enemy, how much of that still fits].
func meets(speed: Vector3, wide: float, delta: float) -> Array:
	var all := []
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies") + arena.get_tree().get_nodes_in_group("bodies"):
		if not e.giant and (absf(e.position.x - me.position.x) > 3 or absf(e.position.z - me.position.z) > 3):
			continue
		var b := body_of(e, wide)
		if not b:
			continue
		var out: Vector3 = (me.position - b[0]) * Vector3(1, 0, 1)
		var far := out.length()
		if far > b[1] + speed.length() * delta:
			continue
		out = out / far if far > 0.05 else me.basis.z
		var into := -speed.dot(out)
		if far < b[1] - 0.02 and not e.parts:
			parts(e, out, b[1] - far, delta)
		if into > 0 and far - into * delta < b[1]:
			all.append([e, out, into, maxf(far - b[1], 0) / delta])
	return all

# Too near, because the enemy moved there, or something pushed the enemy: the enemy moves back, and never the player.
func parts(e: Node3D, out: Vector3, deep: float, delta: float) -> void:
	if e.lives_here() and e.can_process() and e.frozen <= 0 and not e.giant and not e.stake and e.kind != "gargoyle":
		e.move_and_collide(-out * minf(deep, 2.5 * delta))

# The enemy is falling already, or dead on both feet: the enemy goes on ahead, and only holds up the player for as long as the fall takes. What's
# left of the speed into the enemy.
func topples(e: Node3D, out: Vector3, into: float) -> float:
	if not e.parts:
		e.limp()
	var torso: RigidBody3D = e.parts[0]
	for b: RigidBody3D in e.parts:
		var slow := into * 1.1 - b.linear_velocity.dot(-out)
		if slow > 0 and b.position.y > torso.position.y - 0.3: # at the chest, so the feet stay behind and the enemy goes over
			b.linear_velocity -= out * slow * 0.7
			b.sleeping = false
	torso.angular_velocity = torso.angular_velocity.lerp(out.cross(Vector3.UP) * 5, 0.3)
	return into * 0.55

# --- On foot ---

# What's left of that speed. wants: the player means to go somewhere.
func on_foot(speed: Vector3, wants: bool, delta: float) -> Vector3:
	clock += delta
	free = maxf(free - delta, 0)
	var up := Vector3(0, speed.y, 0)
	var flat := speed - up
	var stopped := false
	for hit: Array in meets(flat, YOU, delta):
		var e: Node3D = hit[0]
		var out: Vector3 = hit[1]
		var into := -flat.dot(out) # another enemy may have taken some of the speed already
		if into <= 0:
			continue
		if e.parts or e.health <= 0:
			flat += out * (into - minf(into, maxf(hit[3], topples(e, out, into))))
			continue
		if into > KNOCKS and (me.sprinting or me.dodging > 0) and clock - ran_into.get(e.get_instance_id(), -9.0) > 0.7 and free <= 0:
			var after: Variant = runs_into(e, out, into)
			if after is float: # the enemy is out of the way
				flat *= after
				continue
			flat = after
			continue
		if free > 0:
			flat += out * into * 0.5
			continue
		stopped = true
		flat += out * (into - minf(into, maxf(hit[3], leans(e, out, into, delta))))
	if not stopped:
		leaned.clear()
	wedged = wedged + delta if stopped and wants and flat.length() < 0.6 else 0.0
	if wedged > SHUT_IN:
		wedged = 0
		if is_shut_in():
			free = 0.8
			for e: Node3D in arena.near(me.position, 1.5):
				e.stagger(e.position - me.position, 5)
			arena.play("make_room")
	return flat + up

# Slowly back the enemy goes, and then to the side the enemy is on already.
func leans(e: Node3D, out: Vector3, into: float, delta: float) -> float:
	if is_heavy(e) or e.frozen > 0 or e.stake:
		return 0.0
	if e.lives_here():
		e.move_and_collide(-out * minf(into, GIVES) * delta)
	if into < 1:
		return GIVES
	var id := e.get_instance_id()
	leaned[id] = leaned.get(id, 0.0) + delta
	if leaned[id] > BARGES and me.stamina > 0.02:
		leaned[id] = -0.25
		var side := side_of(e, -out)
		e.stagger(side - out * 0.35, 5.5)
		me.stamina -= 0.04
		me.rested = 0
		var by: Vector3 = me.basis.inverse() * side
		me.body.speed += Vector3(by.x * 0.7, -0.4, -0.5)
		me.neck.speed.z -= by.x * 0.9
		me.arms.speed += Vector3(by.x * 0.9, 0.3, 0.5)
		me.wrist.speed.z -= by.x * 1.8
		arena.play("elbow_past", e.position)
	return GIVES

# To which side of the player's way the enemy is, or the side with more room.
func side_of(e: Node3D, way: Vector3) -> Vector3:
	var right := way.cross(Vector3.UP).normalized()
	var off: float = (e.position - me.position).dot(right)
	if absf(off) > 0.12:
		return right * signf(off)
	var from: Vector3 = e.position + Vector3.UP * 0.7
	var open := func(to: Vector3) -> bool: return arena.ray(from, from + to * 1.4, Arena.WORLD | Arena.FENCE).is_empty()
	return right if open.call(right) and (not open.call(-right) or randf() < 0.5) else -right

# At a run. What's left of the player's speed if the enemy is out of the way now, or where the player goes if the enemy isn't.
func runs_into(e: Node3D, out: Vector3, into: float) -> Variant:
	ran_into[e.get_instance_id()] = clock
	if ran_into.size() > 60:
		ran_into.clear()
	me.rested = 0
	if is_heavy(e) or e.frozen > 0 or e.stake: # like running into a wall
		me.stamina = maxf(me.stamina - BREATH.wall, 0)
		me.bump(out)
		me.dash = 0
		arena.play("meat_wall", e.position)
		e.jolt += Vector3(0.12, randf_range(-0.15, 0.15), 0)
		return out * 2.2
	var side := side_of(e, -out)
	var past: float = absf((e.position - me.position).dot(me.velocity.cross(Vector3.UP).normalized())) # how far beside the player's way the enemy stands
	var tired: bool = me.stamina < 0.1
	var falls: bool = not tired and past < 0.5 and (into > FLOORS or is_unsteady(e))
	var by: Vector3 = me.basis.inverse() * out
	if falls:
		floors(e, (side * 0.3 - out).normalized(), clampf(into * 0.85, 3.8, 7.0))
	else:
		e.stagger(side * 0.7 - out, 7.5)
	if me.dodging <= 0:
		me.stamina = maxf(me.stamina - (BREATH.floors if falls else BREATH.stagger), 0)
	var hard := 1.0 if falls else 0.65
	me.shake = maxf(me.shake, 0.6 * hard)
	me.body.speed += (by * 1.7 + Vector3.DOWN * 0.7) * hard
	me.neck.speed += Vector3(-by.z * 1.5, 0, (me.basis.inverse() * side).x * 1.3) * hard
	me.arms.speed += (by * 1.6 + Vector3.UP * 0.5) * hard
	me.wrist.speed += Vector3(1.8, by.x * 2, by.x * 2) * hard
	arena.play("run_flat" if falls else "chest_check", e.position)
	return 0.8 if me.dodging > 0 else 0.42 if falls else 0.6

# Off the ground, and over backwards.
func floors(e: Node3D, way: Vector3, fast: float) -> void:
	e.launch(way, fast)
	if not e.parts:
		return
	e.toss_time = 0.15
	var over := Vector3.UP.cross(way) * 4.5
	for b: RigidBody3D in e.parts:
		b.linear_velocity = way * fast * randf_range(0.85, 1.05) + Vector3.UP * 1.5 + over.cross(b.position - e.parts[0].position)
		b.angular_velocity = over

# In the middle of a blow, on one leg, or just pushed.
static func is_unsteady(e: Node3D) -> bool:
	return e.crawling or e.reeling > 0 or e.trip > 0 or e.getting_up > 0 or e.strike < e.wind_up + e.STRIKE or e.lame >= 0 and randf() < 0.5

# Whether there's no direction left that is open, not even for a step.
func is_shut_in() -> bool:
	var from: Vector3 = me.position + Vector3.UP * 0.7
	for k in 8:
		var way := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 8)
		if arena.ray(from, from + way * 0.9, Arena.SOLID | Arena.FENCE).is_empty() and arena.get_tree().get_nodes_in_group("enemies").all(func(e: Node3D) -> bool:
				var b: Array = body_of(e, YOU) if e.position.distance_squared_to(me.position) < 9 else []
				return not b or ((me.position + way * 0.5 - b[0]) * Vector3(1, 0, 1)).length() > b[1] - 0.1):
			return false
	return true

# --- In the iron coffin ---

# Enemies of the player's size are kicked over or shoved aside, and the coffin hardly notices. A brute stops the coffin dead.
func in_coffin(m: Node3D, speed: Vector3, delta: float) -> Vector3:
	clock += delta
	var up := Vector3(0, speed.y, 0)
	var flat := speed - up
	for hit: Array in meets(flat, COFFIN, delta):
		var e: Node3D = hit[0]
		var out: Vector3 = hit[1]
		var into := -flat.dot(out)
		var id := e.get_instance_id()
		if e == m.gripped or into <= 0 or m.ramming > 0 and e in m.ran_over:
			continue
		if e.parts or e.health <= 0 and not e.giant:
			flat += out * (into - minf(into, maxf(hit[3], topples(e, out, into) * (1.5 if not e.slams else 1.0))))
			continue
		var before: float = clock - ran_into.get(id, -9.0)
		if is_heavy(e):
			flat += out * (into - minf(into, hit[3]))
			if into > 2.0 and before > 0.5:
				ran_into[id] = clock
				m.clang(e, out, into)
				flat += out * 1.6
			elif into > 0.3 and before > 0.25:
				m.grinds(e, out)
			continue
		if before > 0.35 and into > 0.6:
			ran_into[id] = clock
			flat *= 0.86
			m.tramples(e, -out, into)
		elif not e.parts:
			flat += out * (into - minf(into, maxf(hit[3], GIVES * 1.5)))
			if e.lives_here() and e.frozen <= 0 and not e.stake:
				e.move_and_collide(-out * GIVES * 1.5 * delta)
	return flat + up
