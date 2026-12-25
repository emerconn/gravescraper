extends "res://game/brute.gd"
# The boss of floor 5, the one that charges. Somebody buried it with a church bell over its head, a gravestone chained to its arm
# and every cross they had in its back, and none of it helped.
# It paws the ground, puts the stone in front of it and comes. It can't turn much, so step aside: it runs on into a wall or through
# the parapet, its bell rings, and while it's dazed everything you do to it counts for more.
# Its fists send a ring through the floor that you jump over. Whoever stands next to it gets the stone across their body.
# At two thirds the bell splits, and it smashes the stone on its own skull. Now it charges twice, and throws pieces of the roof.
# At one third it tears its own chest open. Its heart lies bare, and hurts twice as much, but it runs on its knuckles, charges three
# times and jumps at you.
# When it's dead it gets up once more, and charges one last time, over the edge.

const Wreck := Boss.Wreck
const Giants := Bodies.Giants
const TALL := 2.1
const ENTERS := {knocks = [0.35, 1.25, 2.0], bursts = 2.6, second = 3.35, out = 4.5, over = 5.4} # seconds
const STONE := 11 # the piece after its hands
const HOLDS := 0.4 # the share of a shot that gets through the stone
const RAM := {paws = 1.15, again = 0.5, fast = 9.2, turn = 0.9, most = 2.6, hurts = 34}
const CHARGES := {push = 18.0, brake = 9.0, turn = 0.9}
const DAZE := [2.4, 2.0, 1.7]
const QUAKE := {lifts = 0.85, reach = [15.0, 17.0, 17.0]}
const SWIPE := {back = 0.5, lands = 0.66, over = 1.2, reach = 3.7, hurts = 27}
const LOB := {digs = 0.4, lifts = 0.95, goes = 1.15, over = 1.6, hurts = 24}
const LEAP := {crouch = 0.6, air = 0.85, over = 1.5, high = 4.2, hurts = 30}
const RESTS := [2.6, 1.8, 1.0] # seconds between two of these
const LAST := {kneels = 1.9, rises = 0.7, fast = 9.5, most = 5.0}

var act := "walk" # paw, ram, dazed, quake, swipe, lob, leap, turn
var t := 0.0 # seconds since that began
var runs := 0 # charges it has left
var way := Vector3.FORWARD
var from_at := Vector3.ZERO
var to_at := Vector3.ZERO
var belled := true
var bared := false # its heart
var tender := false # that's where this one goes
var stoned := false # or into the stone
var heart: MeshInstance3D
var bell: MeshInstance3D
var rock: Node3D # what it's about to throw
var landing: MeshInstance3D
var ending := -1.0 # seconds since it died
var last := Vector3.ZERO # which way it goes then

func _ready() -> void:
	size = TALL
	super()
	wind_up = QUAKE.lifts
	damage = 35
	carry = 3
	hunch = 0.55
	tilt = 0.12
	rising = ENTERS.over
	charge = 1.2
	own = 12
	pieces.resize(own)
	loose.resize(own)
	pieces[STONE] = Giants.gravestone().duplicate()
	var joint := Node3D.new()
	joint.position = Vector3(0, -0.2, 0.3)
	pieces[10].node.add_child(joint)
	var m := MeshInstance3D.new()
	m.mesh = pieces[STONE].mesh
	m.material_override = skin
	joint.add_child(m)
	pieces[STONE].merge({node = joint, mesh = m, home = pieces[10].node, at = joint.position, hinge = Vector3(0, 0.3, 0), mass = 30.0, bend = 0.1, on = 10}, true)
	pieces[10].mesh.add_child(Bodies.prop("shackles", Giants.shackles()))
	pieces[0].mesh.add_child(Bodies.prop("crosses", Giants.crosses()))
	bell = Bodies.prop("bell", Giants.bell())
	bell.position = Vector3(0, 0.08, 0.02)
	pieces[1].mesh.add_child(bell)
	for e in eyes:
		e.scale = Vector3(1.4, 1.6, 1)
	hull.shape.radius = 0.62

func set_layers() -> void:
	super()
	if ending >= 0:
		outline.collision_layer = 0
		collision_layer = Arena.DEAD if not parts else 0

func _physics_process(delta: float) -> void:
	if ending >= 0:
		last_charge(delta)
		return
	super(delta)
	beat(delta)

func show_as(a: int, b: int, delta: float) -> void:
	super(a & 1, 0, delta)
	chief.open = 1.6 if b else 1.0
	beat(delta)

func shows() -> Array:
	return [int(wild > 0.5), int(act == "dazed")]

func calm() -> bool:
	return act == "walk" and super()

func taken_over() -> void:
	act = "walk"
	charge = 1.0
	runs = 0
	collision_mask = Arena.WORLD | Arena.FENCE
	chief.open = 1.0
	if is_instance_valid(rock):
		rock.queue_free()

# --- How it comes ---

# You feel it before you see it: something knocks from under the roof, and each time a few old crosses come up further through the
# floor. They're in its back.
func climb(delta: float) -> void:
	var before: float = ENTERS.over - rising
	rising -= delta
	var now: float = ENTERS.over - maxf(rising, 0)
	var hole := Vector3(position.x, ground, position.z)
	for k in 3:
		if before < ENTERS.knocks[k] and now >= ENTERS.knocks[k]:
			does("knock", hole, Vector3.ZERO, k)
	if before < ENTERS.bursts and now >= ENTERS.bursts:
		does("burst", hole)
	if before < ENTERS.second and now >= ENTERS.second:
		does("grip", hole + basis.x * 1.4 * size * 0.5)
	if before < ENTERS.out and now >= ENTERS.out:
		does("roars", hole)
	var u := smoothstep(ENTERS.bursts, ENTERS.bursts + 0.3, now) * 0.28 + smoothstep(ENTERS.second, ENTERS.second + 0.45, now) * 0.32 + smoothstep(ENTERS.second + 0.6, ENTERS.out, now) * 0.4
	var deep := 0.42 # the crosses in its back come up first, further with each knock
	for k in 3:
		deep -= 0.14 * smoothstep(ENTERS.knocks[k], ENTERS.knocks[k] + 0.12, now)
	position.y = ground - DEPTH * size * (1 - u + deep)
	var top := (ground - position.y) / size
	stride += delta * 4
	var pelvis: Node3D = pieces[HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(0, 0.62, 0), 0.3)
	var heaves := sin(now * 26) * 0.05 * float(now < ENTERS.out)
	var up := smoothstep(ENTERS.out - 0.1, ENTERS.out + 0.25, now) * (1 - smoothstep(ENTERS.over - 0.25, ENTERS.over, now)) # it throws its head back
	turn(HIPS, -0.15 + up * 0.2, 0, heaves * 0.5, 0.3)
	turn(0, lerpf(-0.75, -0.3, smoothstep(ENTERS.second, ENTERS.out, now)) + up * 0.6, heaves, heaves, 0.3)
	turn(1, 0.5 - up * 0.2, sin(now * 5) * 0.3 * (1 - up), 0.1, 0.3)
	for k in 2:
		var side := k * 2 - 1.0
		var i := 3 + k * 2
		var out: float = ENTERS.bursts if k == 1 else ENTERS.second - 0.12 # the stone comes first
		if now < out + 0.22: # straight up through the floor
			reach(i, Vector3(side * 0.3, top + (1.0 if now >= out else -0.4), -0.2), Vector3(side, 0, 0.5), 0.7)
		elif now < ENTERS.out: # and down on the edge of the hole
			reach(i, Vector3(side * 0.62, top + 0.06, -0.3), Vector3(side, 0.9, 0.4), 0.45)
		else:
			turn(i, -0.5 * up, 0, side * (0.3 + up * 0.7), 0.25)
			turn(i + LOWER, 0.5, 0, 0, 0.25)
		turn(2 + k * 2, 0.1 + sin(now * 14 + k * 3) * 0.2 * (1 - smoothstep(4.0, 4.5, now)), 0, 0, 0.3)
		turn(7 + k * 2, -0.25, 0, 0, 0.3)
	if now < ENTERS.bursts and randf() < 0.3: # dust jumps
		var dust = arena.burst(hole + Vector3(randfn(0, 1.1), 0.05, randfn(0, 1.1)), dust_color(), 3, 0.06)
		dust.direction = Vector3.UP
		dust.spread = 25
		dust.life = 0.5
	if rising <= 0:
		position.y = ground
		spots.fill(Vector3.INF)
		charge = 0.6

func dust_color() -> Color:
	return dust

# --- What it does ---

func rams() -> bool:
	return act == "ram"

func breaks_through() -> bool:
	return true

func on_knuckles() -> bool:
	return super() and (act in ["walk", "paw", "ram"] or ending >= 0)

func heavy(what: String) -> float:
	return CHARGES[what] if act == "ram" else super(what) * (1.0 if what != "turn" else 1.35)

func begin(what: String, from := 0.0) -> void:
	act = what
	t = from
	strike = 9.0

func done() -> void:
	begin("walk")
	charge = RESTS[chief.phase] * randf_range(0.8, 1.2)
	attack = maxf(attack, 0.5)
	chief.open = 1.0
	think = 0

func choose(to: Vector3) -> String:
	var far := to.length()
	if far < 3.4:
		return "swipe" if randf() < 0.65 else "quake"
	var straight := is_open(arena.player.position)
	if chief.phase > 0 and (not straight or far > 8 and randf() < 0.35) and not armless(3):
		return "lob"
	if chief.phase > 1 and far > 4.5 and randf() < 0.45:
		return "leap"
	if far > 5.5 and straight:
		return "paw"
	return "quake" if far < 12 and not (armless(3) and armless(5)) else "paw" if straight else ""

func temper(delta: float) -> bool:
	guard = -9.0
	var to: Vector3 = (arena.player.position - position) * Vector3(1, 0, 1)
	if act == "walk":
		charge -= delta
		if charge > 0 or not sees or arena.over or arena.player.fall.helpless():
			return false
		var what := choose(to)
		if what == "":
			charge = 0.5
			return false
		begin(what)
		runs = chief.phase
	var before := t
	t += delta
	match act:
		"paw": paw(before, delta)
		"ram": ram_on(delta, to)
		"dazed": dazed(delta)
		"quake": quake(before, delta)
		"swipe": swipe(before, delta, to)
		"lob": lob(before, delta)
		"leap": leap(before, delta)
		"turn": change(before, delta)
	return true

func stand_still(delta: float, much := 6.0) -> void:
	going = going.move_toward(Vector3.ZERO, much * delta)
	velocity = Vector3(going.x, velocity.y - 18 * delta, going.z)
	move_and_slide()
	stride += maxf(going.length() * delta * 1.2, absf(turning) * 0.05)
	walk()

func now(before: float, when: float) -> bool:
	return before < when and t >= when

# Scrapes over the ground with one foot, head down, and what it breathes out steams.
func paw(before: float, delta: float) -> void:
	face(arena.player.position - position, delta)
	stand_still(delta, 12)
	if before < delta * 1.5 or runs < chief.phase and before <= RAM.paws - RAM.again + delta:
		does("snorts", position)
	for when: float in [0.3, 0.68, 0.98]:
		if now(before, when):
			does("scrapes", position + basis.x * 0.3 * size, basis.z, when)
	if now(before, RAM.paws - 0.62): # it draws in air for as long as it still stands
		does("draws", position + Vector3.UP * 3)
	if t < RAM.paws:
		return
	if arena.over:
		done()
		return
	way = ((arena.player.position - position) * Vector3(1, 0, 1)).normalized()
	begin("ram")

func ram_on(delta: float, to: Vector3) -> void:
	var by := to.dot(way) # how far ahead you still are
	if by > 1.5:
		way = way.slerp(to.normalized(), clampf(RAM.turn * delta / maxf(way.angle_to(to), 0.001), 0, 1)).normalized()
	rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), 0.25)
	off = 0
	sees = true
	route.clear()
	var fast: float = RAM.fast * (1 + 0.12 * chief.phase) * (0.75 if slow > 0 else 1.0)
	drive(way * fast, delta)
	shamble(Vector2(velocity.x, velocity.z).length() * delta)
	if act != "ram": # it has hit something
		return
	if belled and randf() < 0.5:
		var sparks = arena.burst(position + basis * Vector3(0.7, 0.1, 0.2) * size, Color("ffb050"), 4, 0.04)
		sparks.direction = -way + Vector3.UP * 0.4
		sparks.spread = 25
		sparks.fastest = 6
	if t > RAM.most or t > 0.5 and by < -2.2 or arena.over:
		skid()

# Past you. It digs its heels in and comes round again, if it has any more in it.
func skid() -> void:
	puff(position, 1.8)
	arena.play("shoulder", position, 0.7)
	if runs > 0 and not arena.over:
		runs -= 1
		begin("paw", RAM.paws - RAM.again)
	else:
		done()

# It has you.
func carry_off() -> void:
	if act != "ram":
		super()
		return
	var me = arena.player
	var to: Vector3 = (me.position - position) * Vector3(1, 0, 1)
	if to.length() > 0.8 * size or to.dot(way) < -0.3 or absf(me.position.y - position.y) > 2.2 or going.length() < CRASH:
		return
	if chief.strikes(RAM.hurts, position, way * 9 + basis.x * signf(to.dot(basis.x)) * 4 + Vector3.UP * 3, true):
		arena.play("ram", null, 0.8, 3)
		trunk.speed.x -= 4

func struck_wall(at: Vector3, out: Vector3) -> void:
	if act != "ram":
		return
	does("rings", at, out, float(arena.map.get(arena.cell_of(position - out), " ") == " "))
	push = out * 3.5
	begin("dazed")
	chief.open = 1.6
	if not pieces[STONE].has("gone"):
		chip(Vector3(randf_range(-0.3, 0.3), randf_range(-0.6, 0.1), 0.05), 0.26)

# It staggers about under its bell. This is when you hurt it.
func dazed(delta: float) -> void:
	push = push.lerp(Vector3.ZERO, 1 - exp(-3.0 * delta))
	going = Vector3.ZERO
	velocity = Vector3(push.x, velocity.y - 18 * delta, push.z) + basis.x * sin(t * 3.1) * 0.7
	move_and_slide()
	stride += delta * 5
	reeling = maxf(0.6 - t * 0.2, 0.2)
	walk()
	reeling = 0.0
	turn(1, 0.5 + sin(t * 4.3) * 0.25, sin(t * 3.4) * 0.7, sin(t * 5.2) * 0.35, 0.3)
	if t >= DAZE[chief.phase]:
		if runs > 0 and chief.phase > 1:
			runs -= 1
			chief.open = 1.0
			begin("paw", 0.2)
		else:
			done()

# Both fists up, everything it has into the floor. Later on twice in a row.
func quake(before: float, delta: float) -> void:
	face(arena.player.position - position, delta)
	if before < delta * 1.5:
		blow = 2
		strike = 0.0
		does("snorts", position)
	var was := strike
	strike += delta * (1.0 if t < QUAKE.lifts + 0.3 else 0.8)
	stand_still(delta, 9)
	if was < wind_up + 0.06 and strike >= wind_up + 0.06:
		var strong := 1.0 if not (armless(3) or armless(5)) else 0.7
		does("ring", position - basis.z * 0.95 * size, Vector3.ZERO, QUAKE.reach[chief.phase] * strong)
		sag.speed.y -= 2
		if chief.phase > 0 and t < 1.6:
			strike = wind_up * 0.3
			return
	if strike > wind_up + STRIKE:
		done()

# The stone all the way round, at whoever is too near.
func swipe(before: float, delta: float, to: Vector3) -> void:
	if before < delta * 1.5:
		does("swings", position, Vector3.ZERO, 0.6)
	if t < SWIPE.back:
		face(arena.player.position - position, delta * 2)
	elif t < SWIPE.lands + 0.12: # its whole body goes with it
		rotation.y += 4.5 * delta
	stand_still(delta, 8)
	if now(before, SWIPE.back):
		does("swings", position, Vector3.ZERO, 0.45)
	if now(before, SWIPE.lands):
		sag.speed.y -= 1
		does("sweeps", position, basis.x)
	if t > SWIPE.over:
		done()

# A piece of the roof, thrown.
func lob(before: float, delta: float) -> void:
	face(arena.player.position - position, delta * 1.5)
	stand_still(delta, 8)
	if now(before, LOB.digs):
		does("digs", position + basis * Vector3(-0.35, 0, -0.75) * size)
	if now(before, LOB.goes):
		var me = arena.player
		var hand: Vector3 = pieces[8].mesh.global_position
		var to: Vector3 = me.position + (me.velocity * Vector3(1, 0, 1) * 0.55).limit_length(4)
		does("throws", hand, to)
	if t > LOB.over:
		if chief.phase > 1 and runs > 0:
			runs -= 1
			begin("lob", 0.1)
		else:
			done()

# Down on its haunches, and through the air to where you are.
func leap(before: float, delta: float) -> void:
	if t < LEAP.crouch:
		face(arena.player.position - position, delta * 1.6)
		stand_still(delta, 12)
		if before < delta * 1.5:
			does("snorts", position)
		return
	if now(before, LEAP.crouch):
		var me = arena.player
		from_at = position
		to_at = open_near(me.position + (me.velocity * Vector3(1, 0, 1) * 0.4).limit_length(3))
		does("jumps", from_at, to_at, LEAP.air)
	var u := clampf((t - LEAP.crouch) / LEAP.air, 0, 1)
	if u < 1:
		position = from_at.lerp(to_at, u) + Vector3.UP * 4 * LEAP.high * u * (1 - u)
		velocity = (to_at - from_at) / LEAP.air
		spots.fill(Vector3.INF)
		airborne(u)
		return
	if before < LEAP.crouch + LEAP.air:
		position = to_at
		velocity = Vector3.ZERO
		going = Vector3.ZERO
		sag.speed.y -= 3
		does("lands", to_at, Vector3.ZERO, QUAKE.reach[2] * 0.7)
	stand_still(delta, 12)
	if t > LEAP.crouch + LEAP.over:
		done()

func airborne(u: float) -> void:
	var pelvis: Node3D = pieces[HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(0, 0.6, 0), 0.3)
	turn(HIPS, -0.5 + u * 0.3, 0, 0, 0.3)
	turn(0, -0.3 - u * 0.5, 0, 0, 0.3)
	turn(1, 0.7, 0, 0, 0.3)
	for k in 2:
		var side := k * 2 - 1.0
		turn(3 + k * 2, lerpf(2.6, 1.3, smoothstep(0.6, 1, u)), 0, side * 0.35, 0.3)
		turn(8 + k * 2, 0.5, 0, 0, 0.3)
		turn(2 + k * 2, 0.9 - u * 0.4, 0, side * 0.3, 0.3)
		turn(7 + k * 2, -1.5 + u, 0, 0, 0.3)

# The middle of the nearest cell it can stand in.
func open_near(at: Vector3) -> Vector3:
	var best: Vector3 = position
	var least := INF
	for c: Vector2i in arena.map:
		if arena.map[c] in ".SHP":
			var middle: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * ground
			if middle.distance_squared_to(at) < least:
				least = middle.distance_squared_to(at)
				best = middle
	return best

# --- Its phases ---

func changes(phase: int, fresh: bool) -> void:
	usual_eyes()
	if fresh:
		if phase == 1:
			drop_bell(true)
			drop_stone(true)
		else:
			drop_bell(true)
			bare_heart(true)
			rage = TANTRUM + 1
		return
	if lives_here():
		if act == "leap" and t > LEAP.crouch: # not in the air
			position = to_at
		chief.open = 1.0
		begin("turn")
		runs = 0
		going = Vector3.ZERO
	var steps := create_tween()
	arena.play("knell", middle(), 0.6, 6)
	chief.quake(position, 1.0)
	if phase == 1:
		steps.tween_callback(drop_bell).set_delay(0.55)
		steps.tween_callback(drop_stone).set_delay(0.95)
		steps.tween_callback(bellow).set_delay(0.35)
	else:
		steps.tween_callback(bare_heart).set_delay(1.25)
		steps.tween_callback(bellow).set_delay(0.45)

func bellow() -> void:
	arena.play("defiance", position + Vector3.UP * 3, 0.75, 6)
	arena.play("bellow", position + Vector3.UP * 3, 0.7, 6)
	chief.quake(position, 1.8)
	chief.dim_lamps(0.4)

# First: both hands on the bell, tearing at it; then the stone comes down on what was under it. Second: on its knees, both hands in
# its own chest.
func change(before: float, delta: float) -> void:
	kneeling = 0.0
	if chief.phase > 1:
		kneeling = smoothstep(0, 0.35, t) * (1 - smoothstep(1.7, 2.1, t))
	stand_still(delta, 10)
	if chief.phase == 1 and now(before, 1.5) or chief.phase == 2 and now(before, 0.3):
		sag.speed.y -= 2.5
		puff(position - basis.z * 0.5, 1.6)
		arena.play("kneel", position, 0.7)
	if t >= Boss.CHANGES:
		kneeling = 0.0
		if chief.phase > 1:
			rage = TANTRUM + 1
		done()
		charge = 0.4

# Boxes like these for a hand: [when, from the feet, where the elbow goes]
func uses_arm(k: int, chest: Quaternion, _into: Transform3D) -> bool:
	var side := k * 2 - 1.0
	var i := 3 + k * 2
	match act:
		"paw", "ram":
			if wild > 0.4:
				return false
			if k == 1: # the stone in front
				bring(i, chest.inverse() * Quaternion.from_euler(Vector3(1.25, 0, -0.45)), 0.3)
				turn(i + LOWER, 1.5, 0, 0, 0.3)
			else:
				bring(i, chest.inverse() * Quaternion.from_euler(Vector3(-0.8 + sin(gait) * 0.5, 0, -0.5)), 0.3)
				turn(i + LOWER, 0.5, 0, 0, 0.3)
			return true
		"swipe":
			if k == 0:
				return false
			var u := smoothstep(SWIPE.back, SWIPE.lands + 0.06, t)
			var home := smoothstep(SWIPE.lands + 0.15, SWIPE.over, t)
			bring(i, chest.inverse() * Quaternion.from_euler(Vector3(0, lerpf(lerpf(-1.5, 1.6, u), 0, home), 0)) * Quaternion.from_euler(Vector3(0, 0, lerpf(1.45, 0.3, home))), 0.5 if t > SWIPE.back else 0.25)
			turn(i + LOWER, lerpf(0.7, 0.1, u), 0, 0, 0.4)
			return true
		"lob":
			if k == 1:
				return false
			if t < LOB.digs + 0.1:
				reach(i, Vector3(-0.35, 0.0, -0.72), Vector3(side, 0.4, 0.4), 0.4)
			elif t < LOB.goes:
				bring(i, chest.inverse() * Quaternion.from_euler(Vector3(lerpf(1.2, 3.3, smoothstep(LOB.digs, LOB.lifts, t)), 0, side * 0.2)), 0.25)
				turn(i + LOWER, 0.6, 0, 0, 0.25)
			else:
				bring(i, chest.inverse() * Quaternion.from_euler(Vector3(0.7, 0, side * -0.2)), 0.6)
				turn(i + LOWER, 0.05, 0, 0, 0.6)
			return true
		"turn":
			var skull := in_body(pieces[1].node).origin
			if chief.phase == 1:
				if t < 0.6 or k == 0 and t < 1.0: # at the bell
					reach(i, skull + Vector3(side * 0.36, 0.12 + sin(t * 40 + k) * 0.03, -0.1), Vector3(side, 0.4, 0.3), 0.4)
				elif t < 1.35: # up with the stone
					bring(i, chest.inverse() * Quaternion.from_euler(Vector3(2.9, 0, side * 0.3)), 0.3)
					turn(i + LOWER, 0.7, 0, 0, 0.3)
				elif t < 1.65:
					reach(i, skull + Vector3(side * 0.1, 0.25, -0.25), Vector3(side, 0, -0.4), 0.7)
				else:
					bring(i, chest.inverse() * Quaternion.from_euler(Vector3(-0.6, 0, side * 1.1)), 0.25)
					turn(i + LOWER, 0.6, 0, 0, 0.25)
				return true
			var open := smoothstep(1.1, 1.35, t)
			if t < 1.75:
				reach(i, in_body(pieces[0].node) * Vector3(side * lerpf(0.08, 0.5, open), 0.42 + sin(t * 37 + k) * 0.02, -0.5), Vector3(side, -0.2, -0.5), 0.45)
			else:
				bring(i, chest.inverse() * Quaternion.from_euler(Vector3(-0.7, 0, side * 1.2)), 0.25)
				turn(i + LOWER, 0.4, 0, 0, 0.25)
			return true
	return false

func bearing(seat: Vector3, lean: Vector3, go: float) -> Array:
	match act:
		"paw": # drags a foot back over the floor
			var down := smoothstep(0, 0.5, t)
			lean = lean.lerp(Vector3(-0.75 + sin(clock * 34) * 0.02, 0.45, 0.06), down)
			seat += Vector3(0, -0.07, 0.08 + sin(t * 9) * 0.04) * down
		"ram":
			if wild < 0.5:
				lean = Vector3(-0.92, 0.55 + sin(gait) * 0.12, 0.12)
				seat.y -= 0.04
		"swipe":
			var u := smoothstep(SWIPE.back, SWIPE.lands + 0.06, t)
			var home := smoothstep(SWIPE.lands + 0.2, SWIPE.over, t)
			lean = Vector3(-0.25 - 0.25 * u, lerpf(-0.95 * smoothstep(0, SWIPE.back, t), 1.0, u) * (1 - home), 0.15 * u)
			seat.y -= 0.08
		"lob":
			var low := smoothstep(0, LOB.digs, t) * (1 - smoothstep(LOB.digs, LOB.lifts, t))
			var up := smoothstep(LOB.digs, LOB.lifts, t) * (1 - smoothstep(LOB.goes - 0.05, LOB.goes + 0.1, t))
			lean = lean.lerp(Vector3(-1.1, 0.4, 0), low).lerp(Vector3(0.35, 0.6, 0), up)
			if t > LOB.goes:
				lean = lean.lerp(Vector3(-0.8, -0.6, 0), 1 - smoothstep(LOB.goes + 0.1, LOB.over, t))
			seat.y -= 0.16 * low
		"leap":
			var low := smoothstep(0, LEAP.crouch, t) if t < LEAP.crouch else 1 - smoothstep(LEAP.crouch + LEAP.air + 0.1, LEAP.crouch + LEAP.over, t)
			lean = lean.lerp(Vector3(-0.85, 0, 0), low)
			seat.y -= 0.2 * low
		"turn":
			if chief.phase == 1:
				lean = Vector3(-0.35 + sin(t * 30) * 0.06, sin(t * 11) * 0.3, sin(t * 7) * 0.12) if t < 0.6 else Vector3(0.2, 0, 0) if t < 1.35 else Vector3(-0.75, 0, 0) if t < 1.7 else Vector3(0.4, sin(t * 26) * 0.05, 0)
			elif t > 1.75:
				lean = Vector3(0.45, sin(t * 28) * 0.05, 0)
				seat.y += 0.03
	return [seat, lean]

func drop_bell(quietly := false) -> void:
	if not belled:
		return
	belled = false
	if not quietly:
		var from: Transform3D = bell.global_transform
		for k in 2:
			var half := Bodies.prop("bell%d" % k, Giants.bell(k))
			var side: Vector3 = from.basis.x.normalized() * (k * 2 - 1)
			arena.gib_body(half, from, half.mesh.get_aabb(), side * 5 + Vector3.UP * 4 - from.basis.z.normalized() * 2, half.mesh.surface_get_material(0)).angular_velocity = Vector3(randfn(0, 3), randfn(0, 3), (0.5 - k) * 9)
			half.material_override = null
		var sparks = arena.burst(from.origin, Color("ffc060"), 60, 0.06)
		sparks.fastest = 11
		arena.play("wreck", from.origin, 1.25, 5)
		arena.play("knell", from.origin, 0.8, 8)
		arena.spray(from.origin, Vector3.UP, 2.0)
	bell.queue_free()

func drop_stone(quietly := false) -> void:
	var piece := pieces[STONE]
	if piece.has("gone"):
		return
	var at: Transform3D = piece.mesh.global_transform
	if not quietly:
		shatter_stone(at)
	vanish(piece)
	torn = false # everybody sees that by themselves

func shatter_stone(at: Transform3D) -> void:
	for k in 9:
		var lump := Vector3(randf_range(0.3, 0.8), randf_range(0.3, 0.8), randf_range(0.2, 0.34))
		var spot := at * Vector3(randf_range(-0.35, 0.35), randf_range(-0.5, 0.5), 0)
		var look := Arena.matte(Giants.STONE * [0.65, 0.8, 0.95][k % 3])
		arena.gib_body(Arena.mesh_box(lump, look), Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * 3), spot), AABB(-lump / 2, lump), Vector3(randfn(0, 4), randf_range(2, 8), randfn(0, 4)), look)
	Wreck.dust(arena, at.origin, 1.5)
	arena.play("wreck", at.origin, 0.95, 5)
	arena.play("wall_crash", at.origin, 0.9, 3)

# Its ribs come open, and there it is.
func bare_heart(quietly := false) -> void:
	if bared:
		return
	bared = true
	var chest := pieces[0]
	for k in 5:
		Gore.carve(chest, Vector3(randf_range(-0.1, 0.1), randf_range(-0.16, 0.16), -0.36), 0.2)
	if chest.has("torn"):
		if not quietly and chest.torn.count(1) > 4:
			arena.add_gib(chest, chest.torn, basis.x * 7 * spun - basis.z * 2 + Vector3.UP * 4)
		chest.erase("torn")
	Gore.measure(chest)
	chest.full = int(chest.full * chest.left) # that doesn't count as damage
	Gore.measure(chest)
	redraw(0)
	heart = Bodies.prop("heart", [[Arena.glow(Color("ff3a18"), 2.6), Vector3(0.2, 0.22, 0.16), Vector3.ZERO], [Arena.glow(Color("ff6a28"), 3.2), Vector3(0.12, 0.14, 0.2), Vector3(0.05, 0.03, 0)], ["5a0f10", Vector3(0.09, 0.14, 0.12), Vector3(-0.09, 0.08, 0)], ["5a0f10", Vector3(0.05, 0.2, 0.05), Vector3(0.04, 0.18, 0.02)]])
	heart.position = Vector3(0.02, 0.0, -0.24)
	chest.mesh.add_child(heart)
	if quietly:
		return
	arena.play("rip", position + Vector3.UP * 2, 0.6, 6)
	arena.play("tear_free", position + Vector3.UP * 2, 0.6, 5)
	arena.play("crack", position, 0.6, 6)
	for k in 5:
		arena.spray(chest.mesh.global_position, (-basis.z + Vector3(randfn(0, 0.6), randf_range(0, 0.7), randfn(0, 0.6))).normalized(), 2.6)
	arena.bleed(chest.mesh, Vector3(0, 0, -0.3), Vector3(0, 0.2, -1), 2.5)

var beats := 0.0
func beat(delta: float) -> void:
	if not is_instance_valid(heart):
		return
	beats += delta * (9.5 if act != "dazed" else 14.0)
	var thump := pow(maxf(sin(beats), 0), 4) + 0.6 * pow(maxf(sin(beats - 0.9), 0), 6)
	heart.scale = Vector3.ONE * (0.92 + 0.35 * thump)
	if thump > 0.5 and randf() < 0.2:
		arena.drip(heart.global_position, 0.4)

# --- What you do to it ---

func is_heart(at: Vector3) -> bool:
	return bared and at.z < -0.02 and absf(at.x) < 0.24 and absf(at.y) < 0.25

func wound(i: int, at: Vector3, power: int) -> void:
	if i == STONE:
		chip(at, clampf(0.05 + power * 0.0006, 0.06, 0.2))
		stoned = true
		return
	if i == 1 and belled:
		ding(pieces[1].mesh.global_transform * at)
		return
	tender = i == 0 and is_heart(at)
	if tender:
		var b = arena.burst(heart.global_position, Color("ff5a20"), 14, 0.06)
		b.direction = away() * -1
		b.spread = 50
		arena.play("gore", heart.global_position, 1.4, 4)
	super(i, at, power)

func hurt(amount: int, head := false) -> void:
	if amount >= Boss.FINAL:
		pass
	elif head and belled:
		amount = maxi(amount * 2 / 5, 1)
	elif tender:
		amount *= 2
	elif stoned:
		amount = maxi(int(amount * HOLDS), 1)
	tender = false
	stoned = false
	super(amount, head)

func chip(at: Vector3, much: float) -> void:
	var piece := pieces[STONE]
	if piece.has("gone"):
		return
	var where: Vector3 = piece.mesh.global_transform * at
	Gore.carve(piece, at, much)
	piece.erase("torn")
	Gore.loose(piece)
	redraw(STONE)
	var grit = arena.burst(where, Giants.STONE, 9, 0.07)
	grit.direction = -away()
	grit.spread = 55
	grit.fastest = 7
	arena.burst(where, Color("ffc060"), 4)
	arena.play("impact", where, 0.8, 2)
	if piece.left < 0.45 and health > 0:
		drop_stone()

func ding(where: Vector3) -> void:
	if not belled:
		return
	var sparks = arena.burst(where - away() * 0.4, Color("ffc060"), 9, 0.04)
	sparks.direction = -away()
	sparks.spread = 60
	sparks.fastest = 8
	arena.play("clack", where, 0.42, 6)
	knock(1, Vector3.ZERO, 20)

func show_wound(i: int, at: Vector3, power: int, from: Vector3) -> void:
	hit_from = from
	if i == STONE:
		chip(at, clampf(0.05 + power * 0.0006, 0.06, 0.2))
	elif i == 1 and belled:
		ding(pieces[1].mesh.global_transform * at)
	else:
		super(i, at, power, from)
	tender = false
	hit_from = null

# --- What everybody sees and feels of it ---

func deed(what: String, at: Vector3, to: Vector3, much: float) -> void:
	match what:
		"knock":
			chief.quake(at, 0.7 + much * 0.35)
			arena.play("pound", at, 0.62 - much * 0.05, 4 + much * 2)
			arena.play("strain", at, 0.6, much * 2)
			Wreck.cracks(arena, at + Vector3.UP * 0.01, 1.2 + much * 1.2, 5 + int(much) * 2)
			var d = arena.burst(at + Vector3.UP * 0.1, dust, 14 + int(much) * 8, 0.09)
			d.direction = Vector3.UP
			d.spread = 65
			d.fastest = 3 + much * 1.5
			d.life = 0.8
		"burst":
			Wreck.pit(arena, at, 2.3)
			Wreck.dust(arena, at + Vector3.UP * 0.3, 2.6)
			arena.explode(at + Vector3.UP * 0.2, 1.2)
			arena.play("wreck", at, 0.62, 8)
			arena.play("debris", at, 0.8, 6)
			chief.quake(at, 2.0)
			chief.dim_lamps(0.8)
			for k in 12:
				var lump := Vector3(randf_range(0.3, 0.9), randf_range(0.2, 0.35), randf_range(0.3, 0.8))
				var look := Arena.matte((Wreck.rubble_look(arena) * [0.6, 0.75, 0.9][k % 3]).clamp())
				arena.gib_body(Arena.mesh_box(lump, look), Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf())), at + Vector3(randfn(0, 0.8), 0.5, randfn(0, 0.8))), AABB(-lump / 2, lump), Vector3(randfn(0, 3.5), randf_range(5, 11), randfn(0, 3.5)), look)
		"grip":
			arena.play("slam", at, 0.9, 3)
			chief.quake(at, 1.2)
			puff(at, 1.5)
		"roars":
			bellow()
			arena.hud.announce(arena.Floors.theme(arena.tower_seed, arena.wave).boss)
		"snorts":
			arena.play("snarl", position + Vector3.UP * 3, 0.55, 7)
			for side: float in [-1, 1]:
				var steam = arena.burst(pieces[1].mesh.global_transform * Vector3(side * 0.2, -0.15, -0.35), Color("a8a49a"), 9, 0.16)
				steam.direction = -basis.z + basis.x * side * 0.6 + Vector3.DOWN * 0.3
				steam.spread = 14
				steam.fastest = 5
				steam.damping = 6
				steam.gravity = 1.2
				steam.life = 0.9
				steam.shrinks = true
		"draws":
			arena.play("roar", at, 0.95, 3)
		"scrapes":
			arena.play("grind", at, 0.7, 9)
			arena.play("stomp", at, 0.8, 1)
			var grit = arena.burst(at + Vector3.UP * 0.05, dust, 18, 0.1)
			grit.direction = to + Vector3.UP * 0.5
			grit.spread = 22
			grit.fastest = 8
			grit.life = 0.8
			arena.player.shake = maxf(arena.player.shake, 0.5)
		"rings":
			arena.play("wreck", at, 0.8, 5)
			if belled:
				arena.play("knell", at, 0.55, 9)
				arena.play("clack", at, 0.3, 9)
			chief.quake(at, 1.6)
			if much > 0:
				Wreck.gap(arena, at, 2.8)
			for e in arena.near(at, 2.6):
				if e != self and not e.boss and (not arena.coop or arena.coop.mine(e)):
					e.launch(-to, 12)
		"ring":
			puff(at, 2.0)
			chief.ring(at, much)
		"swings":
			arena.play("swing", at, much, 9)
		"sweeps":
			sweep()
		"digs":
			Wreck.pit(arena, at, 0.9)
			Wreck.dust(arena, at, 1.0)
			arena.play("wreck", at, 1.2, 2)
			rock = Node3D.new()
			for k in 4:
				rock.add_child(Arena.mesh_box(Vector3(randf_range(0.2, 0.42), randf_range(0.16, 0.3), randf_range(0.2, 0.42)), Arena.matte((Wreck.rubble_look(arena) * randf_range(0.6, 1.0)).clamp()), Vector3(randfn(0, 0.08), randfn(0, 0.08), randfn(0, 0.08))))
			rock.position = Vector3(0, -0.36, -0.05)
			pieces[8].mesh.add_child(rock)
		"throws":
			if is_instance_valid(rock):
				rock.queue_free()
			arena.play("hurl", at, 0.6, 5)
			chief.boulder(at, Vector3(to.x, ground, to.z), LOB.hurts)
		"jumps":
			arena.play("hoist", at, 0.6, 5)
			puff(at, 2.2)
			mark_landing(to, much)
		"lands":
			if is_instance_valid(landing):
				landing.queue_free()
			chief.ring(at, much)
			Wreck.pit(arena, at, 1.6)
			var off: Vector3 = arena.player.position - at
			if off.length() < 2.7:
				chief.strikes(LEAP.hurts, at, (off * Vector3(1, 0, 1)).normalized() * 9 + Vector3.UP * 4, true)

# It gets dark where it's going to come down.
func mark_landing(at: Vector3, takes: float) -> void:
	landing = MeshInstance3D.new()
	landing.mesh = Arena.box_mesh(Vector3(1, 0.02, 1))
	landing.material_override = arena.pit
	landing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	landing.position = at + Vector3.UP * 0.03
	landing.scale = Vector3(0.8, 1, 0.8)
	arena.game.add_child(landing)
	var grows := landing.create_tween()
	grows.tween_property(landing, "scale", Vector3(3.6, 1, 3.6), takes)
	grows.parallel().tween_property(landing, "rotation:y", 1.2, takes)
	grows.tween_callback(landing.queue_free)

# Whoever stands around it is thrown the way the stone goes.
func sweep() -> void:
	var me = arena.player
	var off: Vector3 = (me.position - position) * Vector3(1, 0, 1)
	arena.play("ram", position, 1.1, 2)
	var side: Vector3 = Vector3.UP.cross(off.normalized())
	if off.length() < SWIPE.reach and absf(me.position.y - position.y) < 2 and off.normalized().dot(-basis.z) > -0.75:
		if chief.strikes(SWIPE.hurts, position, off.normalized() * 6 + side * 7 + Vector3.UP * 3):
			arena.play("collision", null, 0.8, 4)
	for e in arena.near(position, SWIPE.reach):
		if e != self and not e.boss and (not arena.coop or arena.coop.mine(e)):
			var out: Vector3 = ((e.position - position) * Vector3(1, 0, 1)).normalized()
			e.launch(out + Vector3.UP.cross(out), 13)
	for c in 9:
		var cell: Vector2i = arena.cell_of(position) + Vector2i(c % 3 - 1, c / 3 - 1)
		if arena.map.get(cell) == "c":
			arena.smash(cell, (arena.cell_center(cell.x, cell.y) - position * Vector3(1, 0, 1)).normalized())

# --- Its end ---

func lingers() -> bool:
	return false

func die() -> void:
	if parts or rising > 0 or position.y < ground - 1 or ending >= 0:
		super()
		return
	health = 0
	ending = 0.0
	remove_from_group("enemies")
	add_to_group("bowing")
	collision_mask = Arena.WORLD | Arena.FENCE
	if is_instance_valid(rock):
		rock.queue_free()
	died = Engine.get_physics_frames()
	drop_bell()
	bare_heart()
	set_layers()
	begin("walk")
	rage = 0.0
	kneeling = 0.0
	wild = 0.0
	arena.play("kill", position, 0.5, 5)
	arena.play("kneel", position, 0.6, 3)
	chief.quake(position, 1.4)
	last = way_off()
	arena.enemy_died(self)

# The nearest edge it can run straight to.
func way_off() -> Vector3:
	var best := Vector3.ZERO
	var least := 24.0
	for k in 16:
		var to := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 16)
		if arena.ray(position + Vector3.UP * 2.2, position + Vector3.UP * 2.2 + to * 26, Arena.WORLD):
			continue
		var far := 0.0
		while far < 26 and arena.is_roof(position + to * far):
			far += 0.5
		if far < least and far > 3 and arena.is_roof(position + to * (far - 1.2)) and not arena.is_roof(position + to * (far + 4)):
			least = far
			best = to
	return best

# On its knees, with its heart slower and slower. Then it's up again.
func last_charge(delta: float) -> void:
	var before := ending
	ending += delta
	if parts:
		falls(delta)
		return
	var rises: float = LAST.kneels + LAST.rises
	t = ending
	beats += delta * lerpf(9, 2, clampf(ending / LAST.kneels, 0, 1)) if ending < LAST.kneels else delta * 16
	if is_instance_valid(heart):
		heart.scale = Vector3.ONE * (0.9 + 0.5 * pow(maxf(sin(beats), 0), 4))
	if randf() < 0.3:
		arena.drip(pieces[0].mesh.global_position - basis.z * 0.6, 0.6)
	if ending < rises or not last:
		kneeling = smoothstep(0, 0.4, ending) * (1 - smoothstep(LAST.kneels, rises, ending))
		if last:
			rotation.y = lerp_angle(rotation.y, atan2(-last.x, -last.z), 0.05)
		stand_still(delta)
		if ending < LAST.kneels:
			turn(1, -0.5, 0, 0.2, 0.1)
		if before < LAST.kneels and ending >= LAST.kneels:
			if last:
				bellow()
			else: # nowhere to go: it falls on its face
				arena.spray(pieces[0].mesh.global_position, -basis.z, 4)
				falls_down(-basis.z * 3)
		return
	wild = move_toward(wild, 1.0 if not (armless(3) or armless(5)) else 0.0, delta * 3)
	rage = TANTRUM + 1
	strike = 9.0
	collision_mask = Arena.WORLD
	rotation.y = lerp_angle(rotation.y, atan2(-last.x, -last.z), 0.2)
	going = going.move_toward(last * LAST.fast, 16 * delta)
	velocity = Vector3(going.x, velocity.y - 18 * delta, going.z)
	move_and_slide()
	shoulder()
	shamble(going.length() * delta)
	if randf() < 0.4:
		arena.spray(pieces[0].mesh.global_position, (last + Vector3.UP * 0.5).normalized(), 0.8)
	if is_on_wall():
		var cell: Vector2i = arena.cell_of(position + last * 1.4)
		if arena.map.get(cell) == "c":
			arena.quiet = true
			arena.smash(cell, last)
			arena.quiet = false
		elif arena.is_roof(position + last * 2.2):
			last = Vector3.ZERO
			falls_down(going * 0.4)
			return
	if not arena.is_roof(position + last * 1.5) and arena.map.get(arena.cell_of(position + last * 1.5), " ") == " ": # through the parapet
		Wreck.gap(arena, position + last * 1.4, 3.6)
		arena.play("wreck", position, 0.62, 9)
		arena.play("scream", position, 0.45, 6)
		chief.quake(position, 2.0)
		falls_down(last * 9.5 + Vector3.UP * 3.5)
	elif ending > rises + LAST.most:
		falls_down(going)

func falls_down(speed_now: Vector3) -> void:
	remove_from_group("bowing")
	add_to_group("bodies")
	collision_layer = 0
	limp()
	shove(speed_now)
	for b in parts:
		b.collision_layer = Arena.DEAD
		if speed_now.length() > 6 and last:
			b.collision_mask = 0

# All the way down to the street. You hear it arrive.
func falls(delta: float) -> void:
	position = parts[0].position + Vector3.DOWN * 0.9 * size
	if position.y > ground - 4:
		super._physics_process(delta)
		return
	remove_from_group("bodies")
	if position.y < arena.city.STREET + 6 or parts[0].linear_velocity.length() < 0.5:
		arena.play("boom", null, 0.5, -4)
		arena.play("rumble", null, 0.8, 0)
		arena.player.shake = maxf(arena.player.shake, 0.5)
		queue_free()
