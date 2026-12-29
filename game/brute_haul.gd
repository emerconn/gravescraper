extends "res://game/hauler.gd"
# A brute that has the player by the ankle (last.gd; the user, 2026-12-29: brutes should drag the player too, "much faster and more powerfully"). The brute comes
# through the crowd, throws the zombie aside that has the boot, stands over the player, and closes one fist round the ankle. Then the brute strides off with the player behind, one arm back, and
# every pull has the player off the floor. At the edge the brute swings the player round by the leg, or over the shoulder, and throws. Into a grave the brute slams the player.
# Only the arm counts: shoot the arm off and the fist stays on the boot without the brute, and nobody else dares to come.
# brute.gd asks `lugs` how the brute holds hips, chest and arms meanwhile (`bears`, `reaches`), as `rider` is asked in a ride.

const Brute := preload("res://game/brute.gd")
const SEES := 15.0 # metres in which a brute takes over from the ordinary zombies
const LEAST := 8.0 # metres the way of a brute has to be at least, or an ordinary zombie drags the player: with a brute the player has to have time too
const COMES := {speed = 4.6, gains = 7.0, gives_up = 7.0, walk = 22.0} # metres a second to the player, how quickly the brute gets there, seconds, and metres of way at most
const STANDS := 0.98 # metres from the player's ankle to the brute: face to face
const AWAY := 0.5 # and with the arm behind
const LIFTS := 0.52 # metres the fist hangs higher than an ordinary zombie's hand on the floor
const SHOULDER := 0.62 # how far that shoulder is turned back
const BESIDE := 0.5 # metres from the brute's middle to that shoulder: the player slides along behind the shoulder, or the arm is too short
const OVER_YOU := 1.0 # seconds the brute stands over the player
const GRABS := 0.62 # and seconds until the fist is shut
const KICKED := 5 # kicks, and the fist opens
const FEELS := 2.0 # so much of the brute's whole health, the other way round: half of all health gone, and the brute lets go
const ROUND := {whole = 1.75, half = 1.05, over = 0.95, clear = 2.7, high = 1.28, far = 1.5} # seconds of the swing, metres that have to be free round the brute, how high the player flies, and how far from the brute
const TEARS := 0.75 # with less than this share of the arm left the player's weight tears the arm off
const HURLS := {out = 12.5, up = 4.2, aside = 2.5} # metres a second the player flies off with

var gains := 0.0
var trail: Array[Vector2i] = []
var look_again := 0
var hunkers := 0.0 # 1 while the brute is bent down to the boot
var heading := 0.0 # which way the brute walked a step ago
# The swing
var middle := Vector3.ZERO
var first := Vector3.ZERO # which way the player was from the brute
var begins_at := Vector3.ZERO # and where the player lay, which is a place on the floor
var out := Vector3.ZERO # where the player goes
var ends_at := 0.0 # metres past the brute
var whole := 0.0 # radians, or 0 when the player goes over the brute's shoulder
var turned := 0.0
var lasts := 1.0
var up := 0.0 # metres the player is off the floor
var grave := false

static func can(who: CharacterBody3D) -> bool:
	return who.kind == "brute" and not who.boss and who.lives_here() and who.health > 0 and not who.clutch and not who.upset and not who.crawling and who.parts.is_empty() and who.rising <= 0 and not who.stake and not who.volts and not who.feud \
		and who.dying <= 0 and who.toppling <= 0 and who.getting_up <= 0 and who.frozen <= 0 and who.reeling <= 0 and who.pinned <= 0 and who.held <= 0 and who.teeter <= 0 and who.winded <= 0 and who.floored <= 0 and who.seized < 0 \
		and who.rider == null and who.ridden < 0 and (who.rage <= 0 or who.rage > Brute.TANTRUM) and who.pieces.size() >= who.own and not (who.armless(3) and who.armless(5)) and not who.is_lost(2) and not who.is_lost(4)

# For the console: a brute some metres before the player, if there is none yet.
static func brings(me: CharacterBody3D) -> bool:
	var arena: Node3D = me.arena
	if arena.next or arena.wave < 1 or arena.rig or arena.crane:
		return false
	if me.last.brute_near():
		return true
	var best := Vector3.INF
	var least := INF
	for c: Vector2i in arena.map:
		var at: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * arena.level.position.y
		var to := (at - me.position) * FLAT
		var worse := absf(to.length() - 8) - to.normalized().dot(-me.basis.z) * 3
		if arena.map[c] == "." and not arena.grid.is_point_solid(c) and to.length() < 13 and to.length() > 4 and worse < least and arena.ray(me.position + Vector3.UP, at + Vector3.UP, Arena.WORLD).is_empty():
			best = at
			least = worse
	if best == Vector3.INF:
		return false
	var before := me.get_tree().get_nodes_in_group("enemies")
	arena.spawn_enemy("brute")
	for e: Node3D in me.get_tree().get_nodes_in_group("enemies"):
		if e not in before and e.kind == "brute":
			if e.parts.is_empty():
				e.unearth()
			e.vaults = Vector3.ZERO
			e.position = best
			e.ground = best.y
			e.rotation.y = atan2(best.x - me.position.x, best.z - me.position.z)
			return true
	return false

func _init(of: RefCounted, who: CharacterBody3D, leg: int) -> void:
	super(of, who, leg)
	faces = false
	if who.armless(3 + arm * 2):
		arm = 1 - arm
	who.lugs = self
	who.guard = 0.0
	who.kneeling = 0.0
	who.headlong = false
	who.off = 0.0
	who.glare(Color("ff2a14"), 1.5)
	gains = (who.velocity * FLAT).length()

func has_you() -> bool:
	return mood in ["hauls", "slings"] or mood == "bends" and t > GRABS * 0.7

func raises() -> float:
	return lifts * LIFTS * (1.0 if mood != "slings" else 0.45)

func reach() -> float:
	return lerpf(STANDS, AWAY, lifts) if mood != "slings" else STANDS

func towed() -> float:
	return 0.1 + last.LEG - last.SHORTER * raises() + reach()

func stands_at() -> Vector3:
	return last.ankle(k) + last.way * reach() - (pivot() - e.position)

func pivot() -> Vector3:
	return e.position + e.basis.x * ((arm * 2 - 1) * BESIDE * (1.0 if mood != "slings" else 0.0))

func girth() -> float:
	return 0.8

func stops() -> float: # before the open grave, and not in the grave
	return 0.5 if last.goal.what != "grave" else 1.35

# The brute first turns round and gets going: 300 kilos.
func starts() -> float:
	return smoothstep(0.2, 1.0, t)

func let_go(falls := true) -> void:
	if is_instance_valid(e) and e.clutch == self:
		e.lugs = null
		e.going = Vector3.ZERO
		e.usual_eyes()
	super(falls)

# The arm is gone, or the ice has the brute. The fist stays round the boot, the brute goes down on a knee, and the other enemies stagger back.
func lets_go_of_you() -> void:
	var torn: bool = e.armless(3 + arm * 2)
	var had := has_you()
	if torn and had:
		last.keeps_hand(self)
		last.nobody_else()
		var shoulder: Vector3 = e.pieces[3 + arm * 2].node.global_position if not e.pieces[3 + arm * 2].has("gone") else e.position + Vector3.UP * 1.6
		for n in 3:
			arena.spray(shoulder, (Vector3.UP * (0.6 + 0.4 * n) - last.way * 0.5 + e.random_direction() * 0.5).normalized(), 2.6)
		me.shake = maxf(me.shake, 1.6)
		arena.play_for_all("brute_cut", e.position + Vector3.UP * 1.6)
	let_go()
	if e.health > 0 and e.frozen <= 0:
		e.buckles()
		e.trunk.speed += Vector3(7, 0, 0)

func shaken(much: float) -> void:
	wobble += much
	e.flinch = 1.0
	e.trunk.speed += Vector3(3, randf_range(-3, 3), randf_range(-2, 2))
	if wobble >= 1:
		arena.play_for_all("defiance", e.position + Vector3.UP * 2, 1.2)
		let_go()
		e.buckles()

func feels() -> float:
	return FEELS

# The player's boot: in the face while the brute bends down, and on the fist after that.
func kicked() -> void:
	kicks += 1
	if mood in ["looms", "bends"]:
		e.bruise(Vector3(randf_range(-0.05, 0.05), 0.0, -0.14))
	else:
		arena.spray(last.ankle(k), Vector3.UP + last.way * 0.4, 0.5)
		e.trunk.speed += Vector3(-2, (1 - 2 * arm) * -5, 0)
	e.hurt(maxi(int(8 * sqrt(e.toughness(arena.wave))), 1))
	if still():
		was = e.health
		shaken(1.0 / KICKED + 0.03)

# --- What the brute does ---

func step(delta: float) -> void:
	e.guard -= delta
	e.strike = 9.0
	if e.reeling > 0 and mood != "comes": # a load of buckshot: once is not enough
		e.reeling = 0.0
		shaken(0.45)
		if not still():
			return
	if has_you() and not e.armless(3 + arm * 2) and minf(e.pieces[3 + arm * 2].get("left", 1.0), e.pieces[8 + arm * 2].get("left", 1.0)) < TEARS:
		e.sever(3 + arm * 2, last.way * -2 + Vector3.UP * 2)
		e.lose(3 + arm * 2)
	super(delta)
	if still() and Engine.get_physics_frames() % 5 == 0 and e.velocity.length() > 1: # every zombie in the way
		e.going = e.velocity
		e.shoulder()

func shows(quick := 0.25, target: Variant = null) -> void:
	e.walk()
	stares(quick, target)

# Through the crowd to the player, round the walls.
func comes(delta: float) -> void:
	var to := stands_at()
	var far := ((to - e.position) * FLAT).length()
	look_again -= 1
	if look_again <= 0:
		look_again = 12
		trail.clear()
		if far > 2.6 and not e.is_open(me.position + Vector3.UP * 0.05):
			trail = arena.path(e.position, me.position)
	while trail.size() > 1 and ((arena.cell_center(trail[1].x, trail[1].y) - e.position) * FLAT).length() < 0.5:
		trail.pop_front()
	if trail.size() > 2:
		to = arena.cell_center(trail[1].x, trail[1].y)
	gains = move_toward(gains, COMES.speed * (1.3 if e.rage > 0 else 1.0), COMES.gains * delta)
	goes_to(to, gains if trail.size() > 2 else minf(gains, 1.4 + far * 2.2), delta)
	turns((to if far > 1.2 else last.ankle(k)) * FLAT - e.position * FLAT, 0.14)
	shows()
	if far < 3.8: # before the brute's shoulder does, or the zombie would take the boot along
		last.throws_off(self)
	if far < 0.35:
		turn_to("looms")
		last.clears(self)
		arena.play_for_all("defiance", e.mouth(), 0.92)
		me.shake = maxf(me.shake, 1.2)
	elif t > COMES.gives_up:
		let_go()

# The player sees nothing but the brute: the chest leans out over the player, and the head comes down between the shoulders.
func looms(delta: float) -> void:
	goes_to(stands_at(), 1.5, delta)
	turns(-last.way)
	var sees_ankle: bool = t > OVER_YOU * 0.65 and last.t > last.SEES - 0.35
	hunkers = lerpf(hunkers, 0.18, 0.08)
	shows(0.14, last.ankle(k) if sees_ankle else null)
	if t > OVER_YOU and last.t > last.SEES:
		turn_to("bends")
		arena.play_for_all("brute_reach", e.mouth(), e.throat * 1.5)

func bends(delta: float) -> void:
	hunkers = lerpf(0.18, 1.0, smoothstep(0, GRABS, t))
	goes_to(stands_at(), 3.0, delta)
	turns(-last.way)
	shows(0.25, last.ankle(k))
	if t >= GRABS:
		turn_to("hauls")
		heading = e.rotation.y
		last.taken_by(self)

func hauls(delta: float) -> void:
	var way: Vector3 = last.way_on(e.position, 0.35)
	goes_to(e.position + way, last.fast, delta)
	waits += delta * float(last.held == null)
	if e.position.distance_to(stood) > 0.35:
		stood = e.position
		waits = 0.0
	elif waits > 1.2: # something is in the way
		waits = 0.0
		through = 0.8 * float(tries % 2)
		tries += 1
		last.goes_round(e.position)
	lifts = move_toward(lifts, 1.0, delta * 2.2)
	hunkers = move_toward(hunkers, 0.0, delta * 2.6)
	turns(way, 0.13)
	last.slews(angle_difference(heading, e.rotation.y) / delta, delta) # the player swings out in the turns
	heading = e.rotation.y
	shows()

# --- The end: round and round, or over the shoulder ---

# last.gd says that the brute is there. The swing needs room on all sides. Without room, and when the player wants little view movement, the player goes over the shoulder.
func slings_you() -> void:
	turn_to("slings")
	grave = last.goal.what == "grave"
	middle = e.position
	begins_at = me.position
	first = ((me.position - middle) * FLAT).normalized()
	out = last.goal.e.off if not grave else ((last.goal.at - middle) * FLAT).normalized()
	ends_at = maxf((((last.goal.e.foot if not grave else last.goal.at) - middle) * FLAT).dot(out) + (0.5 if not grave else 0.0), 0.8)
	whole = 0.0
	lasts = ROUND.over
	if not grave and arena.hud.movement.value > 0.5:
		var side := first.signed_angle_to(out, Vector3.UP)
		for more: float in [TAU, 0.0]:
			for spin: float in [1.0, -1.0] if arm else [-1.0, 1.0]:
				var angle := fposmod(side * spin, TAU) - 0.9 + more # the player is let go a little before the player is straight out over the edge
				if whole == 0.0 and angle > 1.2 and is_clear(angle, spin):
					whole = angle * spin
					lasts = lerpf(ROUND.half, ROUND.whole, clampf((angle - 2.5) / TAU, 0, 1))
	if whole:
		last.look_to(last.way, -0.42) # at the brute, and the city flies past behind
	arena.play_for_all("over_shoulder", e.position + Vector3.UP, 0.74, 5)

func is_clear(angle: float, spin: float) -> bool:
	var from: Vector3 = middle + Vector3.UP * (last.goal.e.high + 0.25 if last.goal.e.high > 0.9 else 1.3)
	for n in 12:
		if not arena.ray(from, from + first.rotated(Vector3.UP, spin * angle * n / 11.0) * ROUND.clear, Arena.WORLD).is_empty():
			return false
	return true

func slings(delta: float) -> void:
	hunkers = move_toward(hunkers, 0.0, delta * 3)
	goes_to(middle, 0.0, delta)
	if whole:
		turns((-last.way).rotated(Vector3.UP, 0.7 * (arm * 2 - 1)), 0.5) # with that shoulder ahead
	else:
		turns(out, 0.2)
	shows(0.3)

# From last.gd, sixty times a second: where the player is on the end of that arm. Returns true when the fist opens.
func whirls(delta: float) -> bool:
	var before := turned
	var u := clampf(last.t / lasts, 0, 1)
	if whole:
		turned = whole * pow(u, 1.7)
		up = ROUND.high * smoothstep(0, 0.24, u) # over the parapet before the player gets there
		var to := first.rotated(Vector3.UP, turned)
		me.position = Vector3(middle.x, begins_at.y, middle.z) + to * lerpf(((begins_at - middle) * FLAT).length(), ROUND.far, u)
		last.way = -to
		me.rotate_y(turned - before) # as in the dragging, the player's head goes with the legs
	else:
		var w := pow(smoothstep(0.12, 1.0, u), 1.35)
		var side := out.cross(Vector3.UP)
		var from: Vector3 = (begins_at - middle) * FLAT
		var lateral := lerpf(from.dot(side), 0.42 * (arm * 2 - 1), smoothstep(0, 0.4, w)) * (1 - smoothstep(0.6, 1, w))
		me.position = Vector3(middle.x, begins_at.y, middle.z) + out * lerpf(from.dot(out), ends_at, w) + side * lateral
		up = 1.75 * sin(minf(w / 0.55, 1) * PI / 2) if w < 0.55 else lerpf(1.75, 0.0 if grave else maxf(last.goal.e.high + 0.3, 1.0), ((w - 0.55) / 0.45) ** 2)
		last.way = last.way.slerp(out, 1 - exp(-delta * 7)).normalized() if last.way.dot(out) > -0.95 else out
	return u >= 1

# Something ended the swing. The player is where the floor is.
func drops_you() -> void:
	if not arena.is_roof(me.position) or whole == 0.0:
		me.position = begins_at

# --- For brute.gd: how the brute holds the body ---

func bears(seat: Vector3, lean: Vector3) -> Array:
	var back := 1.0 - 2.0 * arm # which way that shoulder goes back
	var pull: float = last.pull
	match mood:
		"looms", "bends":
			seat += Vector3(0, -0.17, 0.06) * hunkers
			lean = Vector3(lerpf(-0.22, -1.2, hunkers), -back * 0.35 * hunkers, 0)
		"hauls":
			seat += Vector3(0, -0.09 - 0.09 * hunkers, 0)
			lean = Vector3(lerpf(-0.42 - 0.24 * pull, -1.1, hunkers), back * SHOULDER * lifts + lean.y * 0.4, lean.z * 0.6 + back * 0.12 * pull)
		"slings":
			var u := clampf(last.t / lasts, 0, 1)
			if whole: # leans back against the player's weight
				seat += Vector3(0, -0.1, 0)
				lean = Vector3(0.24 * smoothstep(0, 0.3, u) - 0.5 * smoothstep(0.88, 1, u), -back * 0.25, 0)
			else: # up, and with the whole back over the front
				lean = Vector3(lerpf(-0.3, 0.2, smoothstep(0, 0.35, u)) - 1.25 * smoothstep(0.42, 0.85, u), back * SHOULDER * (1 - 2 * smoothstep(0.3, 0.8, u)), 0)
	return [seat, lean]

# The arm that has the player goes exactly to the boot.
func reaches(i: int, into: Transform3D) -> bool:
	if i != arm or mood in ["comes", "looms"]:
		return false
	var side := i * 2 - 1.0
	var quick := 0.12 + 0.6 * smoothstep(0, GRABS, t) if mood == "bends" else 0.92
	var bend := Vector3(side, 0.3, 0.5) if mood == "bends" else Vector3(side, 0.4, -0.3)
	if mood == "slings" and not whole and ((last.ankle(k) - e.position) * FLAT).dot(out) > 1.1: # the fist is open, and only swings on
		return false
	e.reach(3 + i * 2, into * last.ankle(k), bend, quick)
	return true
