extends "res://game/brute.gd"
# The boss that throws zombies at the player. The hurler has four arms, and each arm can hold a zombie: the hurler goes for the nearest zombie, snatches up
# every other zombie nearby, hoists the zombies overhead and throws the zombies at the player, one right after another (the user wanted four arms, and
# the whole attack faster). With too few zombies in reach the hurler takes bodies, or pulls new zombies out of the floor. Shoot a held zombie and the hurler drops
# that zombie, and staggers when all four hands are empty. Without arms the hurler can't throw at all.
# From further off the hurler whirls a hook on a chain and throws the hook straight at the player: step aside, or the hurler reels the player in. Hurt the hurler or dodge to
# tear loose. At two thirds the sack comes off the hurler's head, and now the hurler also beats the floor with a held zombie.
# At one third the hurler's belly splits and the hurler drops onto all six. The hurler throws nobody any more: the hurler hunts the player, jumps on the player, and spins with all
# arms out until the hurler is dizzy. When the hurler dies the hurler comes apart where the body was sewn together.

const Wreck := Boss.Wreck
const Giants := Bodies.Giants
const TALL := 1.95
const ENTERS := {bait = 0.9, takes = 1.25, hands = [1.7, 2.1, 2.45, 2.75], rises = 3.1, out = 4.3, over = 5.2} # seconds
const ARMS := [3, 5, 11, 12] # the usual two arms, and a second pair below
const SEEK := 13.0 # how far the hurler looks for a zombie
const SNATCH := 3.4 # and how far the hurler reaches for more zombies, once the hurler has the first zombie
const LEAST := 2 # the hurler wants at least this many before throwing, one more every ten floors
const CROWD := 16 # but with so many alive the hurler digs up nobody
const EVERY := 2.4 # seconds between two rounds
const LIFT := 0.6 # seconds to get the zombies over the hurler's head
const THROW := 0.95 # and when the first one goes
const NEXT := 0.27 # and each zombie after the first
const REST := 0.45 # and the throw is done
const FAST := 24.0 # metres a second
const HURTS := 26
const HOOK := {whirls = 1.0, over = 2.7, from = 5.5, to = 18.0}
const CLUB := {takes = 0.35, lands = 1.1, over = 1.8, reach = 14.0}
const MILL := {winds = 0.7, over = 3.3, fast = 4.7, reach = 2.9, hurts = 17}
const DIZZY := 1.6
const BREAKS := [2.6, 2.0, 0.9] # seconds between two acts

var prey: Node3D # the zombie the hurler is going for
var burden: Array[Dictionary] = [] # what the hurler has in all four hands: who, whether the zombie was alive, which arm, and when the zombie goes
var hoisting := -1.0 # seconds since the hurler took hold
var chasing := 0.0
var way_there: Array[Vector2i] = []
var look_again := 0.0
var idle := 1.5 # seconds until the hurler does something else than throwing
var bait: Node3D
var clubbed: Node3D
var sack: MeshInstance3D
var linen: Dictionary # the sack's blocks, like the blocks of a body part
var apron: MeshInstance3D
var guts: Array[Node3D] = []
var hook: Hook

func _ready() -> void:
	size = TALL
	super()
	wind_up = 0.62
	charge = 2.0
	rising = ENTERS.over
	own = 15
	pieces.resize(own)
	loose.resize(own)
	for k in 2: # the second pair of fists stays where the hurler puts the fists as well
		spots.append(Vector3.INF)
		aims.append(Vector3.INF)
		aloft.append(false)
		left_at.append(0.0)
	var spine: Node3D = pieces[0].node
	var chest: Vector3 = Bodies.shape(kind, "chest")[0]
	for i in 2:
		var arm := part(11 + i, "arm%d" % i, spine, Vector3((i * 2 - 1.0) * (chest.x / 2 + 0.02), chest.y - 0.46, -0.04), Vector3(0, -0.14, 0), Vector3(0, 0.14, 0), 3, 1.3)
		part(13 + i, "hand%d" % i, arm, Vector3(0, -ARM, 0), Vector3(0, -0.19, 0), Vector3(0, 0.19, 0), 3, 1.1)
	hunch = 0.35
	carry = 3
	hull.shape.radius = 0.6
	linen = Giants.sack().duplicate()
	sack = MeshInstance3D.new()
	sack.mesh = linen.mesh
	sack.material_override = skin
	linen.mesh = sack
	pieces[1].mesh.add_child(sack)
	for e in eyes: # out through the holes
		e.position.z = -0.272
		e.scale = Vector3(1.2, 1.4, 1)
	pieces[0].mesh.add_child(Bodies.prop("hooks", Giants.hooks()))
	Scars.plan(kind, "head", pieces[1].dims)
	apron = Bodies.prop("apron", Giants.apron())
	pieces[0].mesh.add_child(apron)

# --- How the hurler comes ---

# A zombie stands there, and then the zombie is gone. What pulled the zombie under comes up after the zombie, one hand at a time.
func climb(delta: float) -> void:
	var before: float = ENTERS.over - rising
	rising -= delta
	var here: float = ENTERS.over - maxf(rising, 0)
	var hole := Vector3(position.x, ground, position.z)
	if before <= 0.0 and rising > 3:
		bait = arena.make_enemy("walker")
		bait.position = hole
		arena.game.add_child(bait)
		arena.alive += 1
		bait.points = 0
		bait.unearth()
		bait.speed = 0
		if arena.coop:
			arena.coop.born(bait, arena.coop.net.me, -1)
	if before < ENTERS.bait and here >= ENTERS.bait:
		does("knock", hole)
	if before < ENTERS.takes and here >= ENTERS.takes:
		does("takes", hole)
		if is_instance_valid(bait) and bait.health > 0 and not bait.parts:
			bait.set_physics_process(false)
			var down := bait.create_tween()
			down.tween_property(bait, "position:y", ground - 2.4, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			down.tween_callback(func() -> void:
				bait.sliced = true
				bait.hurt(Boss.FINAL)
				bait.queue_free())
	for k in 4:
		if before < ENTERS.hands[k] and here >= ENTERS.hands[k]:
			does("grips", hole + basis * hand_at(k) * size, Vector3.ZERO, k)
	if before < ENTERS.out and here >= ENTERS.out:
		does("roars", hole)
	var u := 0.1 * smoothstep(ENTERS.hands[0] - 0.15, ENTERS.hands[0], here) + 0.9 * smoothstep(ENTERS.rises, ENTERS.out, here)
	position.y = ground - DEPTH * size * (1 - u)
	var top := (ground - position.y) / size
	stride += delta * 4
	var pelvis: Node3D = pieces[HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(0, 0.62, 0), 0.3)
	var up := smoothstep(ENTERS.out - 0.05, ENTERS.out + 0.3, here) * (1 - smoothstep(ENTERS.over - 0.25, ENTERS.over, here))
	var heaves := sin(here * 23) * 0.05 * (1 - up)
	turn(HIPS, up * 0.15, 0, heaves, 0.3)
	turn(0, -0.35 + up * 0.7, heaves, heaves, 0.3)
	turn(1, 0.3 + up * 0.3, sin(here * 6) * 0.4 * (1 - up), 0.15, 0.3)
	for k in 4:
		var i: int = ARMS[k]
		var side := -1.0 if i in [3, 11] else 1.0
		var out: float = ENTERS.hands[k]
		var at := hand_at(k)
		if here < out + 0.16:
			reach(i, Vector3(at.x * 0.5, top + (0.7 if here >= out - 0.03 else -0.5), at.z * 0.5), Vector3(side, 0, 0.5), 0.7)
		elif here < ENTERS.out - 0.15:
			reach(i, Vector3(at.x, top + 0.05, at.z), Vector3(side, 0.9, 0.3), 0.5)
		else: # all four out to the sides
			var low := i > 10
			turn(i, -0.2 * up, 0, side * (0.3 + up * (0.6 if low else 1.4)), 0.3)
			turn(lower_of(i), 0.4 + up * 0.5, 0, 0, 0.3)
	for k in 2:
		turn(2 + k * 2, 0.1 + sin(here * 14 + k * 3) * 0.2 * (1 - up), 0, 0, 0.3)
		turn(7 + k * 2, -0.25, 0, 0, 0.3)
	if rising <= 0:
		position.y = ground
		spots.fill(Vector3.INF)
		charge = 0.4

# Where each hand comes through, around the hole.
func hand_at(k: int) -> Vector3:
	return [Vector3(-0.62, 0, -0.35), Vector3(0.62, 0, -0.3), Vector3(-0.55, 0, 0.32), Vector3(0.58, 0, 0.3)][k]

# --- Throwing ---

func can_throw() -> bool:
	return not crawling and chief.phase < 2 and not free_arms().is_empty()

func free_arms() -> Array:
	return ARMS.filter(func(i: int) -> bool: return not armless(i) and not burden.any(func(l: Dictionary) -> bool: return l.arm == i))

func facing() -> Vector3:
	return prey.position if is_instance_valid(prey) and hoisting < 0 else arena.player.position

# Where the hurler's hunt leads: null when there's no hunt, and no direction at all while the hurler stands and lifts.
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
	if chasing > 5 or not suits(prey): # the zombie got away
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

# The prey in the first hand, and in the other hands every zombie that is close enough.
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
	arena.play("four_arms", position)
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
		arena.play("haul", position, 0.94)
		arena.play("heave", position)
	var last := THROW
	for l: Dictionary in burden.duplicate():
		if l.has("gone"):
			last = maxf(last, l.goes)
			continue
		var e: Variant = l.who # the zombie may have been freed
		if not is_instance_valid(e) or e.is_queued_for_deletion() or e.held <= 0 or l.alive and e.health <= 0 or armless(l.arm): # shot out of the hurler's hand, or taken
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
			throw_zombie(e)
			continue
		e.held = 1.0
		e.held_at = grip(l.arm)
		carry_zombie(e)
	if hoisting >= last + REST:
		hoisting = -1
		burden.clear()
		charge = EVERY

# Dangling from the hurler's fist by the neck, kicking while the zombie is alive.
func carry_zombie(e: Node3D) -> void:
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

# At where the player will be if the player just keeps going, and the zombie comes down on the player.
func throw_zombie(e: Node3D) -> void:
	let_loose(e)
	var me = arena.player
	var from: Vector3 = e.parts[0].position if e.parts else e.position
	var time := maxf(from.distance_to(me.position) / FAST, 0.2)
	var to: Vector3 = me.position + Vector3.UP * 1.0 + Vector3(me.velocity.x, 0, me.velocity.z) * time * 0.5 - from
	Ragdoll.hurl(e, Vector3(to.x / time, to.y / time + 4.9 * time, to.z / time), HURTS)
	arena.sounds.passing("missile", e, from, randf_range(0.87, 1.14))

func drop() -> void:
	for l in burden:
		if not l.has("gone") and is_instance_valid(l.who):
			l.who.held = 0
			let_loose(l.who)
	burden.clear()
	hoisting = -1
	prey = null

# --- What else the hurler does ---

func begin(what: String, from := 0.0) -> void:
	drop()
	super(what, from)

func done() -> void:
	super()
	idle = BREAKS[chief.phase] * randf_range(0.8, 1.2)
	charge = maxf(charge, 0.3)

func taken_over() -> void:
	super()
	idle = 1.0

func temper(delta: float) -> bool:
	var to: Vector3 = (arena.player.position - position) * Vector3(1, 0, 1)
	if act == "walk":
		if chief.phase > 1: # nothing else to do
			idle -= delta
		elif not prey and hoisting < 0:
			idle -= delta
		if idle > 0 or prey or hoisting >= 0 or not sees or arena.over or arena.player.fall.spared():
			return false
		var what := choose(to.length())
		if what == "":
			idle = 0.4
			return false
		begin(what)
	var before := t
	t += delta
	match act:
		"hook": throw_hook(before, delta)
		"club": club(before, delta)
		"leap": leap(before, delta)
		"mill": mill(before, delta, to)
		"dizzy": dizzy(delta)
		"turn": change(before, delta)
	return true

func choose(far: float) -> String:
	var clear := is_open(arena.player.position)
	if chief.phase > 1:
		if far < 7 and randf() < 0.5 or not clear and far < 5:
			return "mill"
		return "leap" if far > 3.5 and far < 16 else ""
	if far > HOOK.from and far < HOOK.to and clear and not armless(5) and randf() < 0.6:
		return "hook"
	if chief.phase > 0 and far < 11 and not (armless(3) and armless(5)):
		return "club"
	return ""

# Round and round over the hurler's head, and then straight at the player.
func throw_hook(before: float, delta: float) -> void:
	if t < HOOK.whirls:
		face(arena.player.position - position, delta * 1.5)
	stand_still(delta, 8)
	if before < delta * 1.5:
		does("whirls", position)
	if now(before, HOOK.whirls):
		var me = arena.player
		var from: Vector3 = position + Vector3.UP * 1.3 + basis.x * 0.6
		var to: Vector3 = me.position + Vector3.UP * 1.0 + (me.velocity * Vector3(1, 0, 1) * 0.35).limit_length(2.5)
		does("hooks", from, (to - from).normalized())
	if t > HOOK.over:
		done()

# Out of the floor by the legs, over the hurler's head, and into the floor again.
func club(before: float, delta: float) -> void:
	face(arena.player.position - position, delta * 1.4)
	if before < delta * 1.5:
		blow = 2
		strike = 0.0
	strike = t * wind_up / (CLUB.lands - 0.06)
	stand_still(delta, 9)
	var hands: Vector3 = (grip(3) + grip(5)) / 2 if not armless(3) and not armless(5) else grip(3) if not armless(3) else grip(5)
	if now(before, CLUB.takes):
		clubbed = dig_up(0)
		clubbed.points = 0
		clubbed.grab(hands)
		clubbed.orbit = Vector3.ZERO
	if is_instance_valid(clubbed) and clubbed.health > 0 and t < CLUB.lands:
		clubbed.held = 1.0
		clubbed.held_at = hands + Vector3.UP * 0.5
		carry_zombie(clubbed)
	if now(before, CLUB.lands):
		var at := position - basis.z * 1.0 * size
		sag.speed.y -= 2
		does("beats", at, Vector3.ZERO, CLUB.reach)
		if is_instance_valid(clubbed) and clubbed.health > 0:
			let_loose(clubbed)
			clubbed.held = 0
			clubbed.kick = Vector3(randfn(0, 3), 3, randfn(0, 3))
			clubbed.shattered = true
			clubbed.hurt(Boss.FINAL)
		clubbed = null
	if t > CLUB.over:
		done()

# All the hurler's arms out, round and round, and after the player.
func mill(before: float, delta: float, to: Vector3) -> void:
	if t < MILL.winds:
		face(arena.player.position - position, delta)
		stand_still(delta, 8)
		if before < delta * 1.5:
			does("snorts", position)
		return
	var u := smoothstep(MILL.winds, MILL.winds + 0.4, t)
	rotation.y += 12.5 * delta * u * spun
	var want: Vector3 = to.normalized() * MILL.fast if not arena.over else Vector3.ZERO
	going = going.move_toward(want, 9 * delta)
	velocity = Vector3(going.x, velocity.y - 18 * delta, going.z)
	move_and_slide()
	stride += going.length() * delta * 1.4
	walk()
	if int(before * 6) != int(t * 6):
		does("whips", position)
	if is_on_wall():
		var out := get_wall_normal() * Vector3(1, 0, 1)
		var cell: Vector2i = arena.cell_of(position - out.normalized() * 0.9)
		if arena.map.get(cell) == "c":
			arena.smash(cell, -out.normalized())
		elif going.dot(out) < -2:
			does("knock", position - out.normalized() * 0.8)
			t = MILL.over
	if t >= MILL.over:
		going = Vector3.ZERO
		begin("dizzy")
		chief.open = 1.6

func dizzy(delta: float) -> void:
	rotation.y += 2.5 * spun * delta * maxf(1 - t, 0)
	push = Vector3(sin(t * 5), 0, cos(t * 4)) * 1.2
	velocity = Vector3(push.x, velocity.y - 18 * delta, push.z)
	move_and_slide()
	stride += delta * 5
	reeling = 0.4
	walk()
	reeling = 0.0
	turn(1, 0.4, sin(t * 6) * 0.8, sin(t * 7) * 0.4, 0.3)
	if t > DIZZY:
		done()

func change(before: float, delta: float) -> void:
	var shakes := chief.phase == 1
	stand_still(delta, 10)
	if not shakes and now(before, 0.5):
		sag.speed.y -= 3
		arena.play("kneel", position, 0.7)
	if t >= Boss.CHANGES:
		if chief.phase > 1:
			rage = TANTRUM + 1
		done()
		idle = 0.5

# --- The hurler's phases ---

func changes(phase: int, fresh: bool) -> void:
	usual_eyes()
	if phase > 1 and fresh:
		rage = TANTRUM + 1
	if fresh:
		bare_head(true)
		if phase > 1:
			burst_belly(true)
		return
	if lives_here():
		if act == "leap" and t > LEAP.crouch:
			position = to_at
		chief.open = 1.0
		going = Vector3.ZERO
		begin("turn")
	chief.quake(position, 1.0)
	var steps := create_tween()
	steps.tween_callback(bare_head if phase == 1 else burst_belly).set_delay(1.0)
	steps.tween_callback(bellow).set_delay(0.7)

func bellow() -> void:
	arena.play("fury", position + Vector3.UP * 3)
	chief.quake(position, 1.7)
	chief.dim_lamps(0.4)

# The sack comes off, and shows what the sack was hiding.
func bare_head(quietly := false) -> void:
	if not is_instance_valid(sack) or sack.is_queued_for_deletion():
		return
	if not quietly:
		var from: Transform3D = sack.global_transform
		arena.spray(from.origin, -basis.z, 1.8)
		arena.play("rip", from.origin, 0.7, 6)
		arena.add_gib(linen, null, basis.x * 4 * spun + Vector3.UP * 5 + basis.z)
	sack.queue_free()
	for e in eyes: # no holes to look out through
		e.position.z = -0.215
	Wounds.maims(self, 1, 1, quietly)

func tear_off(what: MeshInstance3D, quietly: bool) -> void:
	if not quietly:
		var gone := MeshInstance3D.new()
		gone.mesh = what.mesh
		arena.gib_body(gone, what.global_transform, gone.mesh.get_aabb(), basis.x * 4 * spun + Vector3.UP * 5 + basis.z, gone.mesh.surface_get_material(0))
		gone.material_override = null
	what.queue_free()

# What was in the belly hangs out of the belly now.
func burst_belly(quietly := false) -> void:
	if guts:
		return
	bare_head(quietly)
	if ending < 0:
		Wounds.maims(self, 1, 2, quietly)
		eyes[0].hide()
	tear_off(apron, quietly)
	var chest := pieces[0]
	for k in 4:
		Gore.carve(chest, Vector3(randf_range(-0.15, 0.15), randf_range(-0.34, -0.1), -0.4), 0.19)
	if chest.has("torn"):
		if not quietly and chest.torn.count(1) > 4:
			arena.add_gib(chest, chest.torn, basis.x * 6 * spun + Vector3.UP * 3)
		chest.erase("torn")
	chest.full = maxi(chest.cells.count(1), 1) # that doesn't count as damage
	chest.left = 1.0
	Wounds.redraw(self, 0)
	for k in 3:
		var from: Node3D = chest.mesh
		for n in 4: # each hangs from the one before, and swings
			var link := Node3D.new()
			link.position = Vector3((k - 1) * 0.16, -0.24, -0.3) if n == 0 else Vector3(0, -0.12, 0)
			link.add_child(Arena.mesh_box(Vector3(0.075, 0.13, 0.075) * (1.1 - n * 0.1), Arena.matte([Color("8a3a3a"), Color("6e2626"), Color("9a5a4a")][(k + n) % 3]), Vector3(0, -0.05, 0)))
			from.add_child(link)
			from = link
			guts.append(link)
	if quietly:
		return
	arena.play("gut", position + Vector3.UP, 0.74, 1)
	arena.play("chest", position + Vector3.UP, 0.7, 6)
	for k in 5:
		arena.spray(chest.mesh.global_position + Vector3.DOWN * 0.4, (-basis.z + Vector3(randfn(0, 0.6), randf_range(-0.3, 0.6), randfn(0, 0.6))).normalized(), 2.6)
	arena.stains.bleed(chest.mesh, Vector3(0, -0.2, -0.3), Vector3(0, 0, -1), 3.0)

func sway_guts() -> void:
	for n in guts.size():
		if is_instance_valid(guts[n]):
			guts[n].rotation = guts[n].rotation.lerp(Vector3(sin(clock * 3.1 + n * 0.9) * 0.25 - trunk.speed.x * 0.05 - (trunk.at.x if n % 4 == 0 else 0.0), 0, sin(clock * 2.7 + n) * 0.2 - trunk.speed.z * 0.05), 0.25)

func on_knuckles() -> bool:
	return super() and act in ["walk", "leap"]

func is_limb_gone(n: int) -> bool:
	return armless(7 + n) if n > 3 else super(n)

func bearing(seat: Vector3, lean: Vector3, go: float) -> Array:
	match act:
		"hook":
			var u := smoothstep(HOOK.whirls - 0.08, HOOK.whirls + 0.08, t)
			lean = Vector3(-0.1 + sin(t * 13) * 0.06, sin(t * 13) * 0.2 - 0.3 * (1 - u), 0.1).lerp(Vector3(-0.6, 0.7, 0), u * (1 - smoothstep(HOOK.whirls + 0.4, HOOK.over, t)))
			seat.y -= 0.05
		"leap":
			return crouched(seat, lean)
		"mill":
			lean = Vector3(-0.35, 0, 0.12)
			seat.y -= 0.12 * smoothstep(0, MILL.winds, t)
		"turn":
			if chief.phase == 1: # tears at the head
				lean = Vector3(-0.3 + sin(t * 31) * 0.07, sin(t * 13) * 0.35, sin(t * 9) * 0.15) if t < 1.0 else Vector3(0.45, sin(t * 27) * 0.05, 0)
			else: # doubles over, and goes down on all six
				lean = Vector3(-0.95 + sin(t * 33) * 0.05, 0, 0) if t < 1.05 else Vector3(0.5, sin(t * 27) * 0.05, 0) if t < 2.0 else Vector3(-1.2, 0, 0)
				seat.y -= 0.12 * float(t < 1.05) + 0.2 * smoothstep(2.0, 2.4, t)
	return super(seat, lean, go) if act == "" else [seat, lean]

func uses_arm(k: int, chest: Quaternion, _into: Transform3D) -> bool:
	var side := k * 2 - 1.0
	var i := 3 + k * 2
	match act:
		"hook":
			if k == 0:
				return false
			if t < HOOK.whirls:
				bring(i, chest.inverse() * Quaternion.from_euler(Vector3(2.9 + sin(t * 13) * 0.25, 0, cos(t * 13) * 0.3)), 0.5)
				turn(i + LOWER, 0.3, 0, 0, 0.4)
			elif t < HOOK.whirls + 0.5:
				bring(i, chest.inverse() * Quaternion.from_euler(Vector3(1.4, 0, -0.1)), 0.6)
				turn(i + LOWER, 0.05, 0, 0, 0.6)
			else:
				return false
			return true
		"mill":
			var u := smoothstep(0, MILL.winds * 0.8, t)
			bring(i, chest.inverse() * Quaternion.from_euler(Vector3(0.3, 0, side * 1.45 * u)), 0.35)
			turn(i + LOWER, 0.25, 0, 0, 0.35)
			return true
		"turn":
			var skull := in_body(pieces[1].node).origin
			if t < 1.05:
				if chief.phase == 1:
					reach(i, skull + Vector3(side * 0.24, 0.12 + sin(t * 41 + k) * 0.04, -0.12), Vector3(side, 0.4, 0.3), 0.45)
				else:
					reach(i, in_body(pieces[0].node) * Vector3(side * 0.1, 0.18 + sin(t * 37 + k) * 0.03, -0.5), Vector3(side, -0.2, -0.5), 0.45)
				return true
			if chief.phase == 1 or t < 2.0:
				bring(i, chest.inverse() * Quaternion.from_euler(Vector3(-0.5, 0, side * 1.5)), 0.25)
				turn(i + LOWER, 0.7, 0, 0, 0.25)
				return true
	return false

# --- What everybody sees and feels of the hurler ---

func deed(what: String, at: Vector3, to: Vector3, much: float) -> void:
	match what:
		"knock":
			chief.quake(at, 0.9)
			arena.play("from_below", at)
			Wreck.cracks(arena, at + Vector3.UP * 0.01, 1.5, 7)
			puff(at, 1.3)
		"takes":
			Wreck.pit(arena, at, 1.5)
			Wreck.dust(arena, at + Vector3.UP * 0.2, 1.6)
			arena.play("disappear", at + Vector3.UP)
			chief.quake(at, 1.3)
			var spurts := create_tween().set_loops(6)
			spurts.tween_callback(func() -> void:
				arena.spray(at + Vector3.UP * 0.2, (Vector3.UP + Vector3(randfn(0, 0.25), 0, randfn(0, 0.25))).normalized(), 2.6)
				arena.play("gore", at, randf_range(0.6, 0.9), 5)).set_delay(0.13)
			var scraps := create_tween()
			for k in 5: # what the hurler doesn't want
				scraps.tween_callback(func() -> void:
					var piece := Bodies.model("walker", k % Bodies.LOOKS, ["hand0", "head", "shin1", "arm1", "hand1"][k])
					var m := MeshInstance3D.new()
					m.mesh = piece.mesh
					arena.gib_body(m, Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * 6), at + Vector3.UP * 0.4), m.mesh.get_aabb(), Vector3(randfn(0, 3), randf_range(6, 10), randfn(0, 3)))).set_delay(0.12)
		"grips":
			Wreck.pit(arena, at, 0.8)
			Wreck.dust(arena, at + Vector3.UP * 0.1, 0.9)
			arena.play("claw_stone", at, 1.1 - much * 0.075, much * 0.8)
			chief.quake(at, 0.9 + much * 0.15)
		"roars":
			Wreck.pit(arena, at, 2.4)
			Wreck.dust(arena, at + Vector3.UP * 0.2, 2.2)
			bellow()
			arena.hud.announce(Boss.NAMES[kind], true)
		"snorts":
			arena.play("bull_snort", position + Vector3.UP * 3)
		"whirls":
			arena.play("whip_rage", position + Vector3.UP * 2)
			if is_instance_valid(hook):
				hook.queue_free()
			hook = Hook.new()
			hook.arena = arena
			hook.who = self
			arena.game.add_child(hook)
		"hooks":
			if not is_instance_valid(hook):
				hook = Hook.new()
				hook.arena = arena
				hook.who = self
				arena.game.add_child(hook)
			hook.fly(at, to)
		"beats":
			chief.ring(at, much)
			for k in 3:
				arena.spray(at + Vector3.UP * 0.3, (Vector3.UP + Vector3(randfn(0, 1), 0, randfn(0, 1))).normalized(), 3.0)
			arena.play("chest", at, 0.7, 6)
			for k in 4:
				arena.splat(at + Vector3(randfn(0, 1), 0.01, randfn(0, 1)), Vector3.UP, randf_range(1.2, 2.4))
		"whips":
			arena.play("mill_arm", at, randf_range(0.87, 1.12))
			puff(at, 0.8)
			var me = arena.player
			var off: Vector3 = (me.position - at) * Vector3(1, 0, 1)
			if off.length() < MILL.reach and absf(me.position.y - at.y) < 1.5 and me.safe <= 0:
				if chief.strikes(MILL.hurts, at, off.normalized() * 7 + Vector3.UP.cross(off.normalized()) * 5 * spun + Vector3.UP * 2.5):
					arena.play("hook_blow")
			for e in arena.near(at, MILL.reach):
				if e != self and not e.boss and (not arena.coop or arena.coop.mine(e)):
					arena.hurl(e, e.position - at, 12)
		_:
			super(what, at, to, much)

# --- The hurler's hook ---

# On a chain from the hurler's fist. The hook flies straight, and as far as the chain is long. If the hook catches the player, the hurler reels the player in.
class Hook extends Node3D:
	const FLIES := 27.0
	const LONG := 19.0
	const REELS := 9.0 # metres a second
	const LINKS := 40
	const LETS_GO := 0.02 # share of the hurler's health the player has to take while the hook has the player
	var arena: Node3D
	var who: Node3D
	var mood := "whirls" # flies, has, comes back
	var t := 0.0
	var way := Vector3.FORWARD
	var from := Vector3.ZERO
	var iron: MeshInstance3D
	var links := MultiMeshInstance3D.new()
	var had := 0 # the hurler's health when the hook got the player

	func _init() -> void:
		physics_interpolation_mode = Arena.GLIDES

	func _ready() -> void:
		iron = Bodies.prop("hook", Giants.hook())
		iron.scale = Vector3.ONE * 1.5
		add_child(iron)
		links.multimesh = MultiMesh.new()
		links.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		links.multimesh.use_colors = true
		links.multimesh.mesh = Arena.box_mesh(Vector3(0.05, 0.09, 0.16))
		links.multimesh.instance_count = LINKS
		for i in LINKS:
			links.multimesh.set_instance_color(i, Color("5c6368") if i % 2 else Color("737b80"))
		links.material_override = Arena.ink(Arena.matte(Color.WHITE))[0]
		links.top_level = true
		add_child(links)
		position = who.position + Vector3.UP * 3

	func fist() -> Vector3:
		return who.pieces[10].mesh.global_transform * Vector3(0, -0.25, 0)

	func fly(at: Vector3, to: Vector3) -> void:
		mood = "flies"
		t = 0
		position = at
		from = at
		way = to
		look_at(position + way)
		arena.play("hook_cast", at)

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(who) or who.health <= 0 or who.armless(5) or not who.pieces[10].has("mesh"):
			let_go()
			queue_free()
			return
		var before := t
		t += delta
		var hand := fist()
		var me = arena.player
		match mood:
			"whirls":
				var a := t * 13.0
				position = who.position + Vector3.UP * 2.35 * who.size + Vector3(cos(a), sin(a * 0.5) * 0.15, sin(a)) * minf(0.6 + t * 1.6, 2.0)
				look_at(position + Vector3(-sin(a), 0, cos(a)))
				if int(before * 2.07) != int(t * 2.07):
					arena.play("whirl", position, 0.75 + t * 0.2)
				if t > 2: # no throw was reported
					queue_free()
			"flies":
				var next := position + way * FLIES * delta
				var hit: Dictionary = arena.ray(position, next + way * 0.2, Arena.WORLD)
				position = next if not hit else hit.position
				var chest: Vector3 = me.position + Vector3.UP * 1.0
				if chest.distance_to(position) < 0.95 and me.dodged > me.DODGE.safe and not me.down and not me.fall.spared() and not arena.over:
					mood = "has" if me.holds.take("rope", self) else "back" # nobody reels the iron coffin in
					t = 0
					had = who.health
					me.hurt(8 if not me.suit else 30, position)
					arena.play("hook_in", null, 0.85)
				elif hit or from.distance_to(position) > LONG:
					if hit:
						arena.play("hook_in", position, 1.19)
						arena.burst(position, Color("ffc060"), 14)
						for e in arena.near(position, 1.0):
							e.stagger(way, 8)
					mood = "back"
					t = 0
			"has":
				var to: Vector3 = (who.position - me.position) * Vector3(1, 0, 1)
				position = me.position + Vector3.UP * 0.95 - to.normalized() * 0.2
				if to.length() > 0.1:
					look_at(position - to.normalized())
				if me.dodged < me.DODGE.safe or who.health < had - who.max_health * LETS_GO or who.act != "hook" and who.lives_here() or t > 2.5 or me.down or arena.over:
					let_go()
					arena.spray(position, Vector3.UP, 0.8)
					arena.play("hook_out", null, 1.0)
				elif to.length() < 2.0 * who.size * 0.7:
					let_go()
					who.blow = 1
					who.strike = who.wind_up * 0.7
					who.chief.strikes(30, who.position, -to.normalized() * 10 + Vector3.UP * 4, true)
					arena.play("rip_down", who.position)
				else:
					me.dragged = to.normalized() * REELS * smoothstep(0, 0.2, t) + Vector3.DOWN * 2
					me.shake = maxf(me.shake, 0.4)
					if int(before * 9) != int(t * 9):
						arena.play("hook_link", null, 0.82 + 0.34 * minf(t, 1.0))
			"back":
				position = position.lerp(hand, 1 - exp(-delta * 7))
				if position.distance_to(hand) < 0.6:
					queue_free()
		chain(hand)

	func let_go() -> void:
		if mood == "has":
			arena.player.holds.end("rope")
		mood = "back"
		t = 0

	func _exit_tree() -> void:
		if mood == "has" and arena and is_instance_valid(arena.player):
			arena.player.holds.end("rope")

	# The chain sags when the chain is slack.
	func chain(hand: Vector3) -> void:
		var end := iron.global_transform * Vector3(0, 0, 0.12)
		var far := hand.distance_to(end)
		var slack := 0.0 if mood in ["has", "whirls"] else minf(far * 0.06, 0.8)
		var many := mini(int(far / 0.2) + 1, LINKS)
		var had_ := maxi(links.multimesh.visible_instance_count, 0)
		links.multimesh.visible_instance_count = many
		var along := (end - hand).normalized()
		var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
		for i in many:
			var u := (i + 0.5) / many
			var at := hand.lerp(end, u) + Vector3.DOWN * slack * 4 * u * (1 - u)
			links.multimesh.set_instance_transform(i, Transform3D(Basis(side, side.cross(-along), -along) * Basis(Vector3.BACK, PI / 2 * (i % 2)) * Basis.from_scale(Vector3(1, 1, maxf(far / many / 0.13, 1))), at))
			if i >= had_: # a link that has just come out of the fist
				links.multimesh.reset_instance_physics_interpolation(i)

# --- Being hurt, and dying ---

# What's in the sack gets hurt as well.
func scar(i: int, at: Vector3, power: int) -> int:
	if i == 1 and is_instance_valid(sack) and not sack.is_queued_for_deletion():
		if Scars.hit(linen, kind, "sack", at * 1.25, 0.11, Wounds.lost_share(self) * 1.6):
			linen.erase("torn")
			linen.erase("shed")
			Wounds.draw_again(self, linen)
	return super(i, at, power)

func swept(way: Vector3) -> void:
	drop()
	super(way)

func limp(joined := true) -> void:
	drop()
	super(joined)

# The hurler comes apart where the body was sewn together: one arm after the other, then the knees, then the whole body.
func die() -> void:
	drop()
	if parts or rising > 0 or position.y < ground - 1 or ending >= 0:
		super()
		return
	bow_out()
	burst_belly()
	arena.play("kill", position, 0.55, 5)
	arena.enemy_died(self)

func last_steps(before: float, delta: float) -> void:
	kneeling = smoothstep(2.3, 2.6, ending) * (1 - smoothstep(3.3, 3.6, ending))
	stand_still(delta)
	turn(1, 0.3 - 0.5 * smoothstep(2.2, 2.8, ending), sin(ending * 7) * 0.4, 0.2, 0.2)
	for k in 4:
		var when := 0.7 + k * 0.42
		var i: int = [11, 5, 12, 3][k]
		if before < when and ending >= when and not pieces[i].has("gone"):
			var side: Vector3 = basis.x * (-1.0 if i in [3, 11] else 1.0)
			arena.spray(pieces[i].node.global_position, side, 2.6)
			sever(i, side * randf_range(2, 4) + Vector3.UP * 2)
			trunk.speed += Vector3(0, 0, side.dot(basis.x) * 6)
			chief.quake(position, 0.6)
			arena.play("gut", position, 0.7 + k * 0.08)
	if before < 2.5 and ending >= 2.5:
		arena.play("kneel", position, 0.65, 4)
		puff(position, 1.6)
		chief.quake(position, 1.2)
	if before < 3.0 and ending >= 3.0: # and the head too
		Wounds.maims(self, 1, 3, false, 2)
	if ending >= 3.6:
		arena.play("butcher_end", position)
		for k in 6:
			arena.spray(middle(), (Vector3(randfn(0, 1), randf_range(0.2, 1), randfn(0, 1))).normalized(), 3.0)
		Wounds.bursts_head(self)
		falls_down(-basis.z * 3.5 + Vector3.UP * 2)

# Two bytes: whether the hurler is on all six and sways, and how far along the throw is.
func shows() -> Array:
	return [super()[0] | int(act == "dizzy") << 1 | int(act == "mill") << 2, 0 if hoisting < 0 else clampi(roundi(hoisting * 60) + 1, 1, 255)]

# Friends get the usual eleven parts over the line, and work out the second pair of arms from the eleven parts.
func show_as(a: int, b: int, delta: float) -> void:
	super(a & 1, b, delta)
	chief.open = 1.6 if a & 2 else 1.0
	clock += delta
	if a & 4:
		spread_spare()
	else:
		move_spare((b - 1) / 60.0 if b else -1.0)
	sway_guts()

func calm() -> bool:
	return hoisting < 0 and act == "walk" and super()

func walk() -> void:
	lifting = hoisting >= 0
	super()
	sway_guts()
	if hoisting < 0:
		if act == "mill":
			spread_spare()
		elif wild > 0.4 and ending < 0:
			run_spare()
		else:
			move_spare(-1.0)
		return
	var up := smoothstep(0, LIFT, hoisting)
	var back := smoothstep(LIFT, THROW - 0.1, hoisting) # leans back with the zombies
	var throws := 0.0 # the hurler's whole upper body goes with each throw
	for l in burden:
		throws = maxf(throws, 1 - absf(hoisting - l.goes - 0.05) / 0.16)
	var tremble := sin(hoisting * 31) * 0.05 * up * (1 - throws)
	turn(0, lerpf(-0.8 * (1 - up) + back * 0.35 + tremble, -0.7, throws), 0, tremble, 0.35 if throws < 0.2 else 0.6)
	turn(1, lerpf(0.35 * up, 0.5, throws), 0, 0, 0.3)
	for i: int in [3, 5]:
		raise_arm(i, hoisting)
	move_spare(hoisting)

# On all six: the lower hands come down in between the upper hands and feet.
func run_spare() -> void:
	var into := body.global_transform.affine_inverse()
	for k in 2:
		var side := k * 2 - 1.0
		var at := into * tread(4 + k, gait / TAU + 0.18 - k * 0.09, 0.68, Vector3(side * 0.62, 0, 0.0), 0.5, 0.26)
		reach(11 + k, at + Vector3.UP * 0.13, Vector3(side, 0.6, 0.2), 0.7)

func spread_spare() -> void:
	for k in 2:
		var side := k * 2 - 1.0
		turn(11 + k, 0.2, 0, side * 1.25, 0.3)
		turn(13 + k, 0.2, 0, 0, 0.3)

func move_spare(t_now: float) -> void:
	for k in 2:
		var side := k * 2 - 1.0
		if t_now >= 0:
			raise_arm(11 + k, t_now)
		else: # the lower arms do what the arms above do, bent and further out
			var main: Quaternion = pieces[3 + k * 2].node.quaternion
			bring(11 + k, main * Quaternion.from_euler(Vector3(0.6 + 0.1 * sin(clock * 2.3 + k), 0, side * 0.75)), 0.12)
			turn(13 + k, 1.05 + 0.18 * sin(clock * 1.9 + k * 2), 0, 0, 0.12)

# Up with a zombie in the fist: the upper pair over the hurler's head, the lower pair out to the sides. Then the arm whips forwards.
func raise_arm(i: int, t_now: float) -> void:
	var side := -1.0 if i in [3, 11] else 1.0
	var low := i > 10
	var goes := THROW + ARMS.find(i) * NEXT
	for l in burden:
		if l.arm == i:
			goes = l.goes
	var up := smoothstep(0, LIFT, t_now)
	var back := smoothstep(goes - 0.3, goes - 0.08, t_now)
	if t_now < goes - 0.05:
		turn(i, lerpf(0.9, 2.2 if low else 2.85, up) + back * 0.4, 0, side * lerpf(0.15, 0.85 if low else 0.3, up), 0.32)
		turn(lower_of(i), 0.3 + back * 0.5, 0, 0, 0.32)
	else:
		turn(i, 0.75, 0, side * -0.1, 0.6)
		turn(lower_of(i), 0.1, 0, 0, 0.6)
