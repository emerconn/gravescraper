extends RefCounted
# One of them that has you by the ankle (last.gd). He comes to your boots, bends down, and drags you, either walking backwards with
# both hands round your ankle and his face to you, or walking off with one arm behind him. At the edge he heaves you over it, and
# whoever fell with you is one of these too. Shoot him or his arm, or kick him in the face, and he lets go.
# enemy.gd calls `step` instead of its own, through `clutch`, like throat.gd and tread.gd. What he does is part of his pose, so friends
# see it.

const Arena := preload("res://game/arena.gd")
const FLAT := Vector3(1, 0, 1)
const KINDS := ["walker", "runner", "host", "spitter"]
const HIP := 0.7 # how high his hips are over his feet
const BENDS := 0.42 # seconds until he has you
const LOOKS := 0.62 # seconds the first of them only stands over you
const LONG := {back = 0.8, away = 0.36} # metres from your ankle to where he stands: with his face to you, and walking off, when he only has one arm behind him
const UP := 0.24 # and how much higher he holds it then
const TWIST := 0.75 # and how far he turns that shoulder back to you, in radians
const HEAVES := 0.62 # seconds until you're over his shoulder
const HOLDS_ON := 3 # kicks

var last: RefCounted
var me: CharacterBody3D
var arena: Node3D
var e: CharacterBody3D
var k := 0 # which of your legs he has: 0 the right one, 1 the left
var mood := "comes" # comes, looms, bends, hauls, heaves, dives, clings, spins
var t := 0.0
var clock := randf() * 9
var faces := true # he walks backwards, looking at you
var arm := 0 # the one he drags with if he doesn't: 0 left, 1 right
var hunch := 0.0 # what he had before
var was := 0 # health
var wobble := 0.0 # 1 and he lets go
var kicks := 0
var waits := 0.0 # seconds he hasn't got any further
var stood := Vector3.INF
var tries := 0
var through := 0.0 # seconds in which nothing stops him
var slowly := false # he's the first one, and lets you see it
var cocks := 0.0 # his head, to one side
var lifts := 0.0 # how far he has your boot up to where his hand hangs, 0 to 1
# In the air
var at := Vector3.ZERO # his hips, as seen from your eyes
var fast := Vector3.ZERO
var tilt := 0.0
var ground := 0.0
var spins_by := 0.0

static func can(who: CharacterBody3D) -> bool:
	return who.kind in KINDS and who.lives_here() and who.health > 0 and not who.clutch and not who.upset and not who.crawling and who.parts.is_empty() and who.rising <= 0 and not who.stake and who.dying <= 0 and who.toppling <= 0 and who.getting_up <= 0 \
		and who.frozen <= 0 and who.reeling <= 0 and who.pinned <= 0 and who.held <= 0 and who.casting < 0 and not who.torch and who.pieces.size() >= who.own and not who.armless(3) and not who.armless(5) and not who.is_lost(2) and not who.is_lost(4)

static func can_fall(who: CharacterBody3D) -> bool:
	return who.kind in KINDS and who.health > 0 and who.parts.is_empty() and who.pieces.size() >= who.own and not who.is_lost(2) and not who.is_lost(4)

func _init(of: RefCounted, who: CharacterBody3D, leg: int) -> void:
	last = of
	me = of.me
	arena = of.arena
	e = who
	k = leg
	faces = who.kind != "runner" and who.tag % 4 > 0
	arm = who.tag % 2
	hunch = e.hunch
	was = e.health
	e.clutch = self
	e.strike = 9.0
	e.trip = 0
	e.sideways = 0

func still() -> bool:
	return is_instance_valid(e) and e.clutch == self and e.health > 0 and e.parts.is_empty()

# He really has you, and isn't only on his way.
func has_you() -> bool:
	return mood in ["hauls", "heaves"] or mood == "bends" and t > bending() * 0.6

func bending() -> float:
	return BENDS * (2.0 if slowly else 1.0)

func turn_to(what: String) -> void:
	mood = what
	t = 0.0

# Acid that would have met you doesn't meet him.
func catches(_damage: int, _at: Vector3) -> bool:
	return false

# Fire, from a grate he drags you over (vents.gd).
func smarts() -> void:
	e.hurt(int(20 * e.toughness(arena.wave)))
	if still():
		was = e.health
		shaken(0.3)

# From here on he's enemy.gd's again.
func let_go(_falls := true) -> void:
	if not is_instance_valid(e) or e.clutch != self:
		return
	e.clutch = null
	e.hunch = hunch
	if mood in ["dives", "clings", "spins"]:
		var pelvis: Node3D = e.pieces[e.HIPS].node
		var turned := Basis.from_euler(Vector3(tilt, 0, 0))
		pelvis.transform = Transform3D(turned, Vector3(0, HIP, 0) - turned * Vector3(0, HIP, 0)) * pelvis.transform
		e.body.transform = Transform3D(Basis.from_scale(Vector3.ONE * e.size), Vector3.ZERO)
	elif e.health <= 0 and e.kick == Vector3.ZERO: # over backwards, away from your boots
		e.kick = last.way * randf_range(2.2, 3.4) + Vector3.UP * 1.6
	e.spots.fill(Vector3.INF)
	e.think = 0
	e.attack = maxf(e.attack, 1.0)
	last.lost(self)

# --- Sixty times a second ---

func step(delta: float) -> void:
	t += delta
	clock += delta
	e.velocity = Vector3.ZERO
	e.flinch = move_toward(e.flinch, 0, 0.07)
	e.jolt = e.jolt.lerp(Vector3.ZERO, 0.1)
	wobble = maxf(wobble - delta * 0.05, 0)
	if arena.over and mood not in ["dives", "clings", "spins"]:
		let_go()
		return
	if e.frozen > 0 or e.reeling > 0 or e.pinned > 0 or e.held > 0 or e.is_lost(2) or e.is_lost(4) or e.is_lost(7) or e.is_lost(9) or e.armless(3) and (faces or arm == 0) or e.armless(5) and (faces or arm == 1):
		lets_go_of_you()
		return
	var lost: int = was - e.health
	was = e.health
	if lost > 0:
		shaken(0.9 * lost / e.max_health)
		if not still():
			return
	call(mood, delta)

func lets_go_of_you() -> void:
	if mood in ["dives", "clings", "spins"]:
		turn_to("spins")
		return
	arena.play("teeter" if e.health > 0 and "teeter" in Arena.Sfx.all else "stumble", e.position, e.throat)
	if has_you() and (e.armless(3) or e.armless(5)):
		last.keeps_hand(self)
	let_go()

# much: 1 is enough.
func shaken(much: float) -> void:
	wobble += much
	e.flinch = 1.0
	e.trunk.speed += Vector3(5, randf_range(-3, 3), randf_range(-2, 2))
	if wobble >= 1 and mood not in ["dives", "clings", "spins"]:
		let_go()
		e.stagger(last.way, 5.0)

# Your boot, in his face.
func kicked() -> void:
	kicks += 1
	e.wound(1 if not e.pieces[1].has("gone") else 0, Vector3(randf_range(-0.05, 0.05), 0, -0.1), 30)
	arena.spray(e.mouth(), last.way, 0.6)
	e.hurt(maxi(int(8 * sqrt(e.toughness(arena.wave))), 1))
	if still():
		was = e.health
		shaken(1.0 / HOLDS_ON + 0.08)

# --- What he does ---

func puts(i: int, to: Vector3, bend: Vector3, quick := 0.45) -> void:
	e.reach(i, e.body.global_transform.affine_inverse() * to, bend, quick)

# His head, on you. If he walks off he looks back over his shoulder, as far as his neck goes.
func stares(quick := 0.25, at_it: Variant = null) -> void:
	var skull: Node3D = e.pieces[1].node
	var to: Vector3 = skull.global_position.direction_to(me.camera.global_position if at_it == null else at_it)
	var mine: Vector3 = (e.body.global_basis.orthonormalized() * e.pieces[e.HIPS].node.basis.orthonormalized() * e.pieces[0].node.basis.orthonormalized()).inverse() * to
	var looks := 1.0 if faces or sin(clock * 0.9) > -0.2 else 0.0
	e.turn(1, clampf(asin(clampf(mine.y, -1, 1)), -0.7, 0.9) + e.flinch * 0.8, clampf(atan2(-mine.x, -mine.z), -1.5, 1.5) * looks, e.tilt * 0.5 + cocks, quick)

func goes_to(to: Vector3, fastest: float, delta: float) -> float:
	var off := (to - e.position) * FLAT
	var far := off.length()
	if far > 0.001:
		e.velocity = off / far * minf(fastest, far / delta)
	through -= delta
	if e.velocity.length() > 0.05 and through <= 0: # along a wall, never into it
		var chest: Vector3 = e.position + Vector3.UP * 0.7
		var wall: Dictionary = arena.ray(chest, chest + e.velocity.normalized() * 0.4, Arena.WORLD)
		if wall and arena.shell: # a door flies open before him
			var door: Vector2i = arena.cell_of(chest + e.velocity.normalized() * 0.9)
			if door in arena.shell.doors and arena.shell.doors[door].shut:
				arena.shell.open_door(door, e.velocity.normalized(), 5.0)
				wall = {}
		if wall:
			e.velocity = e.velocity.slide((wall.normal * FLAT).normalized())
	e.position += e.velocity * delta
	e.position.y = lerpf(e.position.y, last.ground_at(e.position), 0.3)
	e.close = true
	e.stride += e.velocity.length() * delta * TAU / e.two_steps()
	return far

func turns(way: Vector3, quick := 0.2) -> void:
	e.rotation.y = lerp_angle(e.rotation.y, atan2(-way.x, -way.z), quick)

# Metres from him to you, on the end of his arm.
func towed() -> float:
	return last.TOWED - lifts * (LONG.back - LONG.away - 0.05 + last.SHORTER * UP)

func stands_at() -> Vector3:
	return last.ankle(k) + last.way * (LONG.back if faces else LONG.away)

# He isn't in a hurry: they have you.
func comes(delta: float) -> void:
	var far := goes_to(stands_at(), maxf(e.speed * 1.25, 2.7) + last.fast, delta) # as fast as the others drag you away from him, too
	turns((last.ankle(k) - e.position) * FLAT)
	e.walk()
	if far < 0.3:
		slowly = last.came == 1 and not last.had_you
		turn_to("bends" if not slowly else "looms")
		arena.play(Arena.Sfx.Foley.STRIKE.get(e.kind, "snarl"), e.mouth(), e.throat * 0.9)
	elif t > 3.0: # he can't get there
		let_go()

# The first one has all the time in the world. He stands over you until your eyes are open, looks you in the face with his head to one
# side, and then at your boot.
func looms(delta: float) -> void:
	goes_to(stands_at(), 1.5, delta)
	turns(-last.way)
	e.hunch = lerpf(e.hunch, 0.22, 0.1)
	e.walk()
	var sees_it: bool = t > LOOKS * 0.6 and last.t > last.SEES - 0.35
	cocks = lerpf(cocks, 0.0 if sees_it else 0.42 * (1 - 2 * (e.tag % 2)), 0.09)
	stares(0.14, last.ankle(k) if sees_it else null)
	if t > LOOKS and last.t > last.SEES:
		turn_to("bends")

func bends(delta: float) -> void:
	var u := smoothstep(0, bending(), t)
	cocks = lerpf(cocks, 0.0, 0.1)
	goes_to(stands_at(), 3.0 + last.fast, delta)
	turns(-last.way if faces or u < 0.7 else last.way)
	e.hunch = lerpf(hunch, 0.95, u)
	e.walk()
	stares(0.25, last.ankle(k) if slowly and u < 0.8 else null)
	for i in 2:
		if faces or i == arm:
			puts(3 + i * 2, last.ankle(k), Vector3(i * 2 - 1, 0.3, 0.5), 0.15 + 0.6 * u)
	if t >= bending():
		turn_to("hauls")
		last.taken_by(self)

# Step by step, and with every step a jerk.
func hauls(delta: float) -> void:
	var lead: bool = last.lead() == self and last.how == "drags"
	if lead:
		var way: Vector3 = last.way_on(e.position)
		goes_to(e.position + way, last.fast, delta)
		waits += delta * float(last.held == null)
		if e.position.distance_to(stood) > 0.35:
			stood = e.position
			waits = 0.0
		elif waits > 1.6: # something is in his way
			waits = 0.0
			through = 0.8 * float(tries % 2)
			tries += 1
			last.goes_round(e.position)
		turns(-(way * 0.35 + last.way) if faces else way, 0.12)
	else:
		var beside: Vector3 = stands_at() + last.way * (0.1 * float(faces)) + last.way.cross(Vector3.UP) * (0.16 if k == 0 else -0.16)
		goes_to(beside, 5.0 if last.how == "drags" else 25.0, delta)
		turns(-last.way if faces else last.way, 0.12)
	var pull: float = last.pull # 1 in the middle of a jerk
	if not faces:
		lifts = move_toward(lifts, 1.0, delta * 3)
		e.sideways = lerpf(e.sideways, TWIST * (1 - 2 * arm), 0.1)
	e.hunch = (0.95 if faces else 0.72) - 0.3 * pull * float(faces) + 0.15 * pull * float(not faces) + 0.12 * last.strains
	e.walk()
	stares()
	for i in 2:
		if faces:
			puts(3 + i * 2, last.ankle(k) + last.way.cross(Vector3.UP) * (0.05 - 0.1 * i), Vector3(i * 2 - 1, 0.25, 0.5), 0.9)
		elif i == arm:
			puts(3 + i * 2, last.ankle(k), Vector3((i * 2 - 1) * 1.0, 0.5, -0.4), 0.9)

# Up, round, and over.
func heaves(delta: float) -> void:
	var u := clampf(t / HEAVES, 0, 1)
	e.hunch = lerpf(1.1, -0.3, smoothstep(0.1, 0.8, u))
	goes_to(e.position, 0.0, delta)
	turns(last.over_way.rotated(Vector3.UP, 0.9 * (1 - 2 * k)), 0.16)
	e.walk()
	stares()
	for i in 2:
		puts(3 + i * 2, last.ankle(k), Vector3(i * 2 - 1, 0.25, 0.5), 0.7)

# --- Falling with you ---

# His hips are there, seen from your eyes, and all of him is turned around them.
func place(turned: float, yaw: float) -> void:
	tilt = turned
	e.rotation.y = yaw
	var turn := Basis.from_euler(Vector3(tilt, 0, 0))
	e.body.transform = Transform3D(turn.scaled_local(Vector3.ONE * e.size), Vector3(0, HIP, 0) - turn * Vector3(0, HIP, 0))
	e.position = last.eyes_at() + at - Vector3.UP * HIP
	var pelvis: Node3D = e.pieces[e.HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(0, HIP - 0.02, 0), 0.4)
	e.turn(e.HIPS, 0, 0, 0, 0.3)

func over_with_you(from: Vector3) -> void:
	faces = true
	ground = e.ground
	e.ground = -1e6 # or he'd be gone as soon as he's below the roof
	at = from - last.eyes_at()
	fast = Vector3.ZERO
	turn_to("dives")
	e.think = 0
	arena.play("scream", null, e.throat * 1.1, 4)

func flails(much := 1.0) -> void:
	e.turn(0, 0.15 * sin(clock * 5), 0.2 * sin(clock * 3.7), 0, 0.25)
	for i in 2:
		var side := i * 2 - 1.0
		e.turn(2 + i * 2, 0.4 + sin(clock * 11 + i * 2.6) * 0.8 * much, 0, side * 0.2, 0.3)
		e.turn(7 + i * 2, -0.7 - 0.4 * sin(clock * 9 + i), 0, 0, 0.3)

# He comes after you through the air, with both arms out.
func dives(delta: float) -> void:
	var hold: Vector3 = last.beside() if t > 0.7 else Vector3(0, 1.7, 0) + last.off * 1.3 # where he's got you. First he only comes down after you
	var to := hold - at
	fast = fast.lerp(to * 4.6, 1 - exp(-delta * 6))
	at += fast * delta
	var yaw := atan2(at.x, at.z)
	place(lerpf(tilt, -0.55 + 0.3 * sin(clock * 2.3), 0.08), yaw)
	flails()
	stares(0.4)
	for i in 2:
		puts(3 + i * 2, last.eyes_at() + Vector3(0, -0.25, 0) + me.basis.x * (0.2 - 0.4 * i) * signf(-me.basis.z.dot(at)), Vector3(i * 2 - 1, 0.3, 0.5), 0.25)
	if to.length() < 0.4 and t > 1.2:
		turn_to("clings")
		last.grabbed_by(self)

# And he has you: his arms round you, his face right before yours.
func clings(_delta: float) -> void:
	at = at.lerp(last.beside(), 0.2) + Vector3(randfn(0, 0.006), randfn(0, 0.006), randfn(0, 0.006))
	place(lerpf(tilt, -0.2 + 0.12 * sin(clock * 3.1), 0.1), atan2(at.x, at.z))
	flails(0.6)
	stares(0.5)
	for i in 2:
		puts(3 + i * 2, last.eyes_at() + Vector3(0, -0.3, 0) + me.basis.x * (0.16 - 0.32 * i) * signf(-me.basis.z.dot(at)), Vector3(i * 2 - 1, 0.3, 0.5), 0.5)

# Your boot has sent him off: he turns over and over, and is gone.
func spins(delta: float) -> void:
	if fast.length() < 4:
		fast = last.off * 5.0 + Vector3.DOWN * 2.0
	fast += Vector3.DOWN * delta * 9
	at += fast * delta
	spins_by += delta * 9
	place(spins_by, e.rotation.y + delta * 3)
	flails(1.5)
	if t > 1.5: # and with that he's one more you threw off
		last.partner = null
		lands()

func lands() -> void:
	e.clutch = null
	e.position.y = minf(e.position.y, ground - e.FALL - 1)
	e.ground = ground
