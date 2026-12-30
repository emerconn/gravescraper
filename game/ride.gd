extends RefCounted
# The player rides a brute. F right behind a brute, or a jump onto the shoulders, and the player sits behind the brute's head with one ear in the left fist. The
# brute runs, through enemies, crates and walls, and wants the player off: the brute bucks, scrapes along walls and reaches over the shoulder. The ear
# is the grip: the ear tears, strand by strand (saddle.gd). In the end the brute runs over the edge, and the player jumps off in time, or not.
#
# how: climbs (up the brute's back), rides, tips (the brute hangs over the edge, and there is one last moment to jump), slides (the brute is dead and slides across the floor with
# the player on the back), alone (the player has jumped off, and the brute runs on over the edge).
#
# The brute is moved from the player's step (`carries`) and not from the brute's own, so the brute and the player's eyes never are a step apart. For enemy.gd the
# ride is a `clutch`, as a throat is, and brute.gd asks `rider` how the brute holds the body meanwhile. Every way off goes through flight.gd (`begins`),
# which knows how to get a player down from anywhere: nothing here ever puts the player on the floor.

const Arena := preload("res://game/arena.gd")
const Saddle := preload("res://game/saddle.gd")
const Wreck := preload("res://game/wreck.gd")
const FLAT := Vector3(1, 0, 1)
const NEAR := {behind = 2.3, back = 0.35, dazed = 2.0, drop = 1.05} # metres from the brute's middle. back: how far behind the brute the player has to be, as a cosine. dazed: from any side, while the brute finds balance. drop: from above
const CLIMBS := 0.62 # seconds until the player sits
const PACE := {slow = 3.6, runs = 5.4, fast = 8.4, gains = 6.5} # metres a second, and how many more each second
const TURNS := {most = 1.7, tight = 2.3, gains = 5.5, slides = 13.0} # radians a second, and that many more each second: 300 kilos turn late. slides: how hard the feet push the brute into the new direction
const LASTS := 21.0 # seconds until the brute has had enough, and runs for the edge
const RAVES := 9.0 # and seconds after that until the player flies in any case: up on a walkway there is no edge to run at
const HOLDS := 24.0 # seconds the ear lasts when nothing pulls at the ear
const COSTS := {fast = 0.028, scrape = 0.09, buck = 0.055, wall = 0.05, bump = 0.09, fist = 0.3, mad = 0.03} # of the grip. fast, scrape and mad: for each second
const DUCKED := 0.13 # of the grip back: the fist went over the player's head, and the brute hit the brute's own skull
const BUCKS := [2.6, 4.4] # seconds until the brute bucks again
const FIST := {first = 4.6, again = [4.0, 6.5], comes = 1.05, tells = 0.5, hurts = 9} # when an arm comes over the shoulder. tells: seconds before, from when C is right
const DUCKS := {lasts = 0.52, again = 0.75}
const SPURS := 1.7 # seconds that a blow with the butt drives the brute on
const SKULL := 2.2 # times as much from a shot into the head, by the player who sits right behind
const WALL := 0.09 # of the brute's health for each wall
const WARY := 4.5 # metres before the edge, and the brute turns away alone, as long as the brute hasn't had enough
const SEES := 9.0 # how far ahead the brute's way is looked at
const RIM := 1.25 # metres to where the floor ends, and over the brute goes
const TIPS := 0.42 # seconds the brute hangs there
const SLIDES := 1.35
const SLOPE := 20.0 # degrees the floor may lean. Soon after that the brute slides as well (BRUTES in lean.gd)
const AGAIN := 4.0 # seconds before the same brute lets anybody up again

var me: CharacterBody3D
var arena: Node3D
var beast: CharacterBody3D
var saddle: Saddle
var how := "climbs"
var t := 0.0 # seconds in this
var since := 0.0 # and since the player went for the brute
var over := false
var level: Node3D
var grip := 1.0
var mad := false
var spur := 0.0 # seconds left
var steer := 0.0 # -1 the left ear, 1 the right
var going := Vector3.ZERO
var veer := 0.0 # what the brute wants to turn, -1 to 1, and for how long
var veer_for := 0.0
var next_buck := 2.2
var bucked := 9.0
var next_fist: float = FIST.first
var fist := -1.0 # seconds since the arm began to come, or below 0
var arm := 1 # which: 0 left, 1 right
var ducked := 9.0 # seconds since the player ducked
var next_crash := 0.0 # seconds until the next wall counts
var stuck := 0.0
var ahead := {what = "free", far = SEES} # what the brute runs at: edge, wall or free, and how far off
var aims := Vector3.ZERO # which way a brute runs that has had enough
var rim := {} # the edge the brute goes over (edge.gd)
var eye := Arena.Player.Spring.new(210, 20) # where the player's eyes are, as the brute sees that place
var from := Vector3.ZERO # where the eyes were
var yaw_owed := 0.0 # radians the player still has to be turned with the brute
var pitch_to := INF
var was: Array[Transform3D] = [] # how the brute stood a step ago, piece by piece,
var now: Array[Transform3D] = [] # and stands now
var place_was := Transform3D()
var place := Transform3D()
var tilted := 0.0 # how the brute usually holds the head
var run_over := 0 # how many enemies
var steered := false

# --- Getting on ---

# Whether this is a brute that anybody could ride, wherever the player is.
static func can(e: Variant) -> bool:
	return is_instance_valid(e) and e.kind == "brute" and not e.boss and e.health > 0 and e.rising <= 0 and e.parts.is_empty() and not e.crawling and not e.clutch and not e.upset and not e.stake and not e.volts \
		and not e.lurks and not e.goes_down and not e.feud and e.frozen <= 0 and e.held <= 0 and e.pinned <= 0 and e.toppling <= 0 and e.dying <= 0 and e.teeter <= 0 and e.seized < 0 and e.swallows <= 0 and e.below <= 0 \
		and not e.pieces[1].has("gone") and Time.get_ticks_msec() > e.shook + AGAIN * 1000 and e.ridden < 0 # nor one with a friend up there

static func may(me: CharacterBody3D) -> bool:
	var arena: Node3D = me.arena
	return me.fall.armed() and not me.suit and not me.down and not me.edge.how and not arena.over and not arena.collapse and arena.lean.far < SLOPE / 2 and me.holds.free_for("ride")

# The brute F would take the player up now, or null.
static func finds(me: CharacterBody3D) -> Variant:
	if not may(me):
		return null
	var best: Variant = null
	var least := INF
	for e: Node3D in me.get_tree().get_nodes_in_group("enemies"):
		if e.kind != "brute" or e.position.distance_squared_to(me.position) > 9:
			continue
		var to: Vector3 = (e.position - me.position) * FLAT
		var far := to.length()
		var up: float = me.position.y - e.position.y
		var behind: float = -to.normalized().dot(e.basis.z) if far > 0.1 else 1.0
		var dazed: bool = e.reeling > 0 or e.winded > 0 or e.kneeling > 0.3 or e.getting_up > 0
		if up < -0.9 or up > 2.8 or far > (NEAR.dazed if dazed and behind < NEAR.back else NEAR.behind) or behind < NEAR.back and not dazed and up < 1.0 \
				or far > 0.5 and to.normalized().dot(-me.basis.z) < 0.55 or far >= least or not can(e) or not me.grabs.in_reach(e, 3.0):
			continue
		least = far
		best = e
	return best

# The player comes down on a brute's shoulders: nobody has to press a key for that. Not into the face of a brute that sees the player come.
static func falls_on(me: CharacterBody3D) -> bool:
	if me.is_on_floor() or me.in_air < 0.12 or me.velocity.y > -0.5 or not may(me):
		return false
	for e: Node3D in me.get_tree().get_nodes_in_group("enemies"):
		if e.kind != "brute":
			continue
		var off: Vector3 = me.position - e.position
		if off.y > 0.75 and off.y < 2.9 and (off * FLAT).length() < NEAR.drop and (off.y > 1.7 or (off * FLAT).normalized().dot(e.basis.z) > -0.1) and can(e):
			new(me, e)
			return true
	return false

# For the console: a brute down on a knee right in front of the player, who sees the brute's back.
static func brings(me: CharacterBody3D) -> bool:
	var arena: Node3D = me.arena
	if not may(me) or arena.next or arena.wave < 1:
		return false
	var before := me.get_tree().get_nodes_in_group("enemies")
	arena.spawn_enemy("brute")
	for e: Node3D in me.get_tree().get_nodes_in_group("enemies"):
		if e not in before and e.kind == "brute":
			if e.parts.is_empty():
				e.unearth()
			e.vaults = Vector3.ZERO
			e.position = me.position - me.basis.z * 1.7
			e.ground = me.position.y
			e.rotation.y = me.rotation.y
			e.winded = 6.0
			return true
	return false

func _init(player: CharacterBody3D, e: CharacterBody3D) -> void:
	me = player
	arena = me.arena
	if not me.holds.take("ride", self):
		over = true
		return
	beast = e
	level = arena.level
	if arena.coop and not arena.coop.mine(e):
		arena.coop.take(e)
	e.clutch = self
	e.glides(false)
	e.rider = self
	e.rouse = null
	e.getting_up = 0.0
	e.outline.collision_layer = Arena.ENEMY
	tilted = e.tilt
	calms_down()
	going = (e.velocity * FLAT).limit_length(PACE.runs)
	from = me.camera.global_position
	eye.at = e.global_transform.affine_inverse() * from
	yaw_owed = angle_difference(me.rotation.y, e.rotation.y)
	pitch_to = -0.24
	place = e.global_transform
	keeps_pose()
	keeps_pose()
	me.collision_mask = 0 # the brute carries the player
	me.dodging = 0
	me.sprinting = false
	me.velocity = Vector3.ZERO
	saddle = Saddle.new(self)
	me.limbs.hold_on(saddle.fist, "fist")
	me.body.speed += Vector3(0, 0.8, -1.6)
	me.neck.speed += Vector3(1.4, 0, -0.8)
	me.arms.speed += Vector3(0.6, -1.6, 0.8)
	arena.play("snatch_cloth", null, 0.85)
	arena.play_for_all("brute_over", e.position + Vector3.UP * 2, e.throat * 1.5)
	arena.hud.learn.call("ride")

# Whatever the brute was in the middle of.
func calms_down() -> void:
	beast.strike = 9.0
	beast.attack = 1.5
	beast.reeling = 0.0
	beast.winded = 0.0
	beast.kneeling = 0.0
	beast.guard = 0.0 # no arm before the head
	beast.unseen = 0.0
	beast.kept = 0.0
	beast.headlong = false
	beast.floored = 0.0

# --- For holds.gd ---

# A brute that has been switched off lies under the slab (slab.gd).
func still() -> bool:
	return is_instance_valid(beast) and not beast.is_queued_for_deletion() and beast.process_mode != Node.PROCESS_MODE_DISABLED and arena.level == level and (beast.clutch == self or how == "slides" and not beast.parts.is_empty())

# The strongest thing first, and one thing at a time.
func says() -> String:
	var hud = arena.hud
	if how == "tips" or how == "rides" and runs_out():
		return "[SPACE] Jump off the brute"
	if how != "rides":
		return ""
	if fist >= FIST.comes - FIST.tells and ducked > DUCKS.lasts:
		return "[C] Duck"
	if hud.learnt("rode") < 3 and since < 7:
		return "[A / D] Pull the ears"
	return "[V] Hit the brute: faster" if hud.learnt("spurred") < 2 and since > 8 and since < 14 else ""

func more() -> Array:
	return ["W drives the brute on. SPACE jumps off"] if says().begins_with("[A") else []

# Whether the edge is near, and the brute won't turn any more.
func runs_out() -> bool:
	return ahead.what == "edge" and ahead.far < maxf(speed() * 0.95, 3.0) and (mad or spur > 0 or ahead.far < 2.6)

func use() -> void: pass

# V: the butt comes down on the skull, and the brute runs. The gun does the hitting, so the player sees the blow.
func hit() -> bool:
	if how == "rides" and me.blow >= me.blows.MELEE.delay and me.reloading <= 0:
		spurs()
	return false

func spurs() -> void:
	spur = SPURS
	arena.hud.learn.call("spurred")
	me.soon(me.blows.MELEE.lands, func() -> void:
		if over or how != "rides":
			return
		beast.trunk.speed += Vector3(-7, randf_range(-3, 3), 0)
		arena.spray(saddle.head() + Vector3.UP * 0.12, (Vector3.UP + going.normalized() * 0.5).normalized(), 0.6)
		arena.play("skull_butt", saddle.head())
		arena.play_for_all("defiance", beast.position + Vector3.UP * 2, 1.25)
		me.shake = maxf(me.shake, 0.6))

# Fire under the brute's feet (vents.gd asks every `clutch`): the brute runs all the faster.
func smarts() -> void:
	spur = maxf(spur, 1.2)
	beast.hurt(int(30 * beast.toughness(arena.wave)))

# Acid meets the brute and not the player (orb.gd).
func catches(damage: int, _from: Vector3) -> bool:
	beast.hurt(damage * 3)
	return true

# Something stronger has the player, a friend took the brute, or the ride is over. dropped: false when the brute goes limp (ragdoll.gd), and the player goes down with a dead brute.
func let_go(dropped := true) -> void:
	if over:
		if how == "alone": # the brute died on the way to the edge
			frees()
		return
	if not dropped and how in ["climbs", "rides", "tips"] and is_instance_valid(beast) and beast.health <= 0:
		frees()
		how = "slides"
		t = 0.0
		return
	over = true
	me.limbs.lets_go()
	me.holds.end("ride")
	me.collision_mask = me.MEETS
	me.velocity = going * 0.5
	if how != "slides": # a low ceiling pushes the player down between the brute's shoulders, and the boots into the floor
		me.position.y = maxf(me.position.y, place.origin.y + 0.05)
	me.edge.yours()
	saddle.goes()
	if how != "alone":
		frees()
		falls_off.bind(me, level, place.origin - (rim.off * 0.4 if rim else Vector3.ZERO), not rim.is_empty()).call_deferred() # with everything the ride knows, because the ride may be freed by then

# Something ended the ride while the player sat out over the parapet: the player goes past the edge with a hand for the stone, and never down through nothing.
# inside: where the player stands on the floor instead. tipped: whether the brute already hung over the edge. Player and floor may be freed by then, so both are a Variant.
static func falls_off(me: Variant, on: Variant, inside: Vector3, tipped: bool) -> void:
	if not is_instance_valid(me) or not is_instance_valid(on) or not me.is_inside_tree() or me.arena.level != on or me.arena.over or me.suit or me.flight.how or me.edge.how or me.last.how:
		return
	var out: bool = not me.arena.is_roof(me.position)
	if out and me.flight.begins("leaps"):
		return
	if out or tipped: # something stronger has the player, and keeps the player on the floor
		me.position = inside + Vector3.UP * 0.05

# The brute is only a brute again.
func frees() -> void:
	if not is_instance_valid(beast) or beast.clutch != self:
		return
	keeps_still()
	beast.clutch = null
	beast.glides()
	beast.rider = null
	beast.charging = false
	beast.tilt = tilted
	beast.off = 0.0
	beast.kick = Vector3.ZERO
	beast.shook = Time.get_ticks_msec()
	beast.usual_eyes()
	beast.think = 0
	beast.attack = maxf(beast.attack, 1.2)

# The pose as the pose is at this step, without what `show_at` did for the frames in between.
func keeps_still() -> void:
	beast.body.transform = Transform3D(Basis.from_scale(Vector3.ONE * beast.size), Vector3.ZERO)
	for i in mini(now.size(), beast.pieces.size()):
		beast.pieces[i].node.transform = now[i]

func keeps_pose() -> void:
	was = now
	now = []
	for piece: Dictionary in beast.pieces:
		now.append(piece.node.transform)
	if was.size() != now.size():
		was = now
	place_was = place
	place = beast.global_transform

# --- Sixty times a second ---

# From enemy.gd, instead of the brute's own step. The player's step has moved the brute already, unless the player is off.
func step(delta: float) -> void:
	if how == "alone":
		runs_on(delta)

# From player.gd, instead of moving the player.
func carries(delta: float) -> void:
	t += delta
	since += delta
	spur -= delta
	bucked += delta
	ducked += delta
	next_crash -= delta
	if how == "slides":
		if t <= delta:
			goes_down()
			if rim: # dead in the last moment, half over the edge
				goes_with()
				return
		slides(delta)
		return
	if beast.parts or beast.crawling or beast.toppling > 0 or beast.frozen > 0 or beast.volts or arena.lean.far > SLOPE or beast.position.y < level.position.y - 1.5 and not arena.rig: # nothing to ride any more
		leaves(Vector3.UP * 4.5 + going * 0.5)
		return
	keeps_still()
	calms_down()
	if how == "climbs" and t > CLIMBS:
		how = "rides"
		t = 0.0
		beast.sag.speed.y -= 2.5
		arena.play_for_all("defiance", beast.position + Vector3.UP * 2, 1.1)
	if how == "tips":
		hangs_over(delta)
	else:
		listens(delta)
		if not gone():
			runs(delta)
	if gone():
		return
	beast.kick = going * 1.15 + Vector3.UP * 0.6 # should a shot kill the brute now, the brute goes down the way the brute was running
	beast.shamble(Vector2(beast.velocity.x, beast.velocity.z).length() * delta)
	keeps_pose()
	sits(delta)

# In the middle of a step: the player is off, or the brute has just died under the player.
func gone() -> bool:
	return over or how == "slides"

func speed() -> float:
	return (going * FLAT).length()

func forward() -> Vector3:
	return -beast.basis.z

# The keys, and what the brute has in mind.
func listens(delta: float) -> void:
	var keys := Input.get_vector("left", "right", "forward", "back") if how == "rides" and not arena.over else Vector2.ZERO
	steer = move_toward(steer, keys.x, delta * 6)
	if absf(keys.x) > 0.5 and not steered:
		steered = true
		arena.hud.learn.call("rode")
	if keys.y < -0.4:
		spur = maxf(spur, 0.1)
	elif keys.y > 0.4:
		spur = minf(spur, 0.0)
	if how != "rides":
		return
	if Input.is_action_just_pressed("jump"):
		jumps()
		return
	if Input.is_action_just_pressed("dodge") and ducked > DUCKS.again:
		ducked = 0.0
		me.body.speed += Vector3(0, -3.4, -0.6)
		me.neck.speed += Vector3(-2.2, 0, 0.5 * (1 - arm * 2))
		arena.play("cloth_shift", null, 1.1)
	var costs: float = 1.0 / HOLDS + COSTS.fast * float(spur > 0) + COSTS.mad * float(mad)
	next_buck -= delta
	if next_buck <= 0 and fist < 0:
		bucks()
	reaches_back(delta)
	if how != "rides":
		return
	if not mad and t > LASTS:
		goes_mad()
	elif t > LASTS + RAVES:
		thrown()
		return
	loses(costs * delta)

# The ear tears. The last strand, and the player flies.
func loses(much: float) -> void:
	if me.god and grip - much < 0.12: # nothing ends for a player who can't die, but the brute still has enough one day
		much = grip - 0.12
	grip = minf(grip - much, 1.0)
	saddle.tears(grip)
	if grip <= 0 and how == "rides":
		thrown()

# Up go the hind legs, or the shoulders.
func bucks() -> void:
	next_buck = randf_range(BUCKS[0], BUCKS[1]) * (0.7 if mad else 1.0)
	bucked = 0.0
	var side: float = [-1.0, 1.0].pick_random()
	beast.sag.speed.y += 2.6
	beast.trunk.speed += Vector3(-9, side * 4, side * 5)
	me.body.speed += Vector3(side * 0.9, 2.3, -0.8)
	me.neck.speed += Vector3(-1.7, 0, side * -1.8)
	me.arms.speed += Vector3(side * -0.6, 1.5, 0.4)
	me.wrist.speed += Vector3(2.4, side * 1.6, side * 2.0)
	me.shake = maxf(me.shake, 0.55)
	arena.play_for_all("brute_empty", beast.position + Vector3.UP * 2, beast.throat * 1.7)
	arena.play("cloth_shift", null, 0.8)
	loses(COSTS.buck)

# An arm comes over the shoulder, hangs there, and closes. C at the right moment, and the fist goes over the player's head and into the brute's own skull.
func reaches_back(delta: float) -> void:
	if fist < 0:
		next_fist -= delta
		if next_fist > 0 or bucked < 0.7 or beast.armless(3) and beast.armless(5) or ahead.what == "edge" and ahead.far < 6: # the edge is enough to think of
			return
		arm = randi() % 2
		if beast.armless(3 + arm * 2):
			arm = 1 - arm
		fist = 0.0
		arena.play_for_all("brute_reach", saddle.head(), beast.throat * 1.6)
		return
	var before := fist
	fist += delta
	if beast.armless(3 + arm * 2) or before < FIST.comes and maxf(beast.loose[3 + arm * 2], beast.loose[8 + arm * 2]) > 0.55: # a shot into that arm
		arena.play("brute_cut", saddle.head())
		beast.trunk.speed += Vector3(4, 0, 0)
		fist_over()
	elif before < FIST.comes and fist >= FIST.comes:
		if ducked < DUCKS.lasts:
			arena.play("fist_stop", saddle.head())
			arena.spray(saddle.head() + Vector3.UP * 0.1, Vector3.UP, 0.8)
			beast.trunk.speed += Vector3(-8, 0, (arm * 2 - 1) * -5)
			beast.hurt(beast.max_health / 14)
			me.shake = maxf(me.shake, 0.7)
			grip = minf(grip + DUCKED, 1.0)
			arena.hud.learn.call("ducked")
		else:
			var side := arm * 2 - 1.0
			arena.play("fist_go", saddle.head())
			me.body.speed += Vector3(-side * 3.2, -1.0, 1.2)
			me.neck.speed += Vector3(2.0, side * 1.5, side * 3.4)
			me.wrist.speed += Vector3(3.0, -side * 4, side * 5)
			me.shake = maxf(me.shake, 1.2)
			me.safe = 0.0
			me.hurt(FIST.hurts, beast.position + forward())
			if over: # that was the last of the player's health
				return
			loses(COSTS.fist)
	elif fist > FIST.comes + 0.45:
		fist_over()

func fist_over() -> void:
	fist = -1.0
	next_fist = randf_range(FIST.again[0], FIST.again[1])

# Enough. Straight for the nearest edge, whatever the player pulls at.
func goes_mad() -> void:
	mad = true
	next_buck = 0.8
	beast.glare(Color("ff2a14"), 1.9)
	arena.play_for_all("roar", beast.position + Vector3.UP * 2, 0.8)
	me.shake = maxf(me.shake, 0.8)
	beast.trunk.speed.x += 6

# --- Off ---

# Off the brute through the air. Whatever happens on the way down is flight.gd's.
func leaves(speed_now: Vector3) -> void:
	if not me.flight.begins("leaps"): # which lets go of the brute, too
		let_go()
	me.velocity = speed_now
	me.edge.yours()

# SPACE. Back onto the floor when the edge is near, or else where the player looks.
func jumps() -> void:
	arena.hud.learn.call("rode off")
	arena.play("push_off", null, 0.9)
	me.body.speed += Vector3(0, -1.2, 0.8)
	var to: Vector3 = (-me.camera.global_basis.z * FLAT).normalized() * 4.0 + going * 0.35
	var at_edge: bool = how == "tips" or ahead.what == "edge" and ahead.far < 5.5 or runs_out() # as soon as the tag says so
	if at_edge:
		var out: Vector3 = rim.off if rim else going.normalized()
		to = -out * 4.6 + forward().cross(Vector3.UP) * steer * 1.5
		how = "alone" # and the brute runs on
		t = 0.0
	var b := beast
	leaves(to + Vector3.UP * 5.4)
	if not at_edge:
		b.stumble(going, 0.9)

# No ear left.
func thrown() -> void:
	arena.play("collar_torn", null, 0.7)
	arena.play_for_all("defiance", beast.position + Vector3.UP * 2, 0.95)
	arena.spray(saddle.head(), Vector3.UP + forward().cross(Vector3.UP) * -1.0, 1.4)
	me.shake = maxf(me.shake, 1.3)
	me.neck.speed += Vector3(3.0, 0, [-3.0, 3.0].pick_random())
	var b := beast
	var ran := going
	leaves(ran * 0.55 + forward().cross(Vector3.UP) * [-3.4, 3.4].pick_random() + Vector3.UP * 6.4)
	b.stumble(ran * 0.6, 1.1) # the brute needs a moment as well

# The brute runs on over the edge without the player.
func runs_on(delta: float) -> void:
	if not is_instance_valid(beast):
		return
	t += delta
	keeps_still()
	calms_down()
	veer_for = 0.0
	steer = 0.0
	if not rim:
		rim = brink(RIM)
	if rim:
		sends_over(rim)
		return
	if t > 1.6 or beast.health <= 0 or beast.parts:
		frees()
		return
	moves(PACE.fast, 0.0, delta)
	beast.shamble(speed() * delta)
	keeps_pose()

# Through the parapet, and down.
func sends_over(e: Dictionary) -> void:
	var b := beast
	frees()
	if not is_instance_valid(b):
		return
	arena.play_for_all("teeter", b.position + Vector3.UP * 2)
	arena.play_for_all("roar", b.position + Vector3.UP * 2, 0.72)
	if not b.parts:
		b.over = e.off
		b.teeter = 0.1
		b.launch(e.off, 20)
	b.shove(e.off * 6.5 + Vector3.UP * (3.0 if e.high < 0.6 else 5.5))

# --- The run ---

func runs(delta: float) -> void:
	if Engine.get_physics_frames() % 3 == 0:
		looks_ahead()
	veer_for -= delta
	if veer_for <= 0:
		veer = 0.0
		if how == "rides" and mad:
			veer = to_edge()
		elif ahead.what != "free" and ahead.far < WARY and spur <= 0 and absf(steer) < 0.3: # a brute in the brute's right mind turns before the edge, and before a wall that won't break
			veer = roomier()
			veer_for = 0.5
	var fast: float = PACE.fast if spur > 0 or mad else PACE.slow if Input.is_action_pressed("back") else PACE.runs
	if how == "climbs":
		fast = PACE.slow
	elif fist >= 0: # one arm less to run with
		fast = minf(fast, PACE.runs)
	var turns: float = clampf(-steer * (1.0 if not mad else 0.4) + veer, -1, 1) * float(TURNS.tight if fast < PACE.runs else TURNS.most)
	moves(fast, turns, delta)
	if gone():
		return
	tramples()
	if over or how != "rides":
		return
	if ahead.what == "edge" and ahead.far < 3.5 and speed() > 2.5 and (mad or spur > 0 or absf(steer) > 0.3 or ahead.far < 1.0):
		var e := brink(RIM + speed() / 60)
		if e:
			tips_over(e)

# 300 kilos: the feet turn late, and the weight still goes where the weight was going.
func moves(fast: float, turns: float, delta: float) -> void:
	var b := beast
	b.turning = move_toward(b.turning, turns, TURNS.gains * delta)
	b.rotation.y += b.turning * delta
	yaw_owed += b.turning * delta
	b.off = clampf(b.turning * 0.45, -0.8, 0.8)
	b.charging = true
	var before := going
	var along := going.dot(forward())
	var aside := going - forward() * along
	going = forward() * move_toward(along, fast, PACE.gains * delta * (1.0 if along < fast else 1.6)) + aside.move_toward(Vector3.ZERO, TURNS.slides * delta)
	going.y = 0
	bursts()
	if gone() and how != "alone":
		return
	if arena.rig and absf(b.position.y - level.position.y) > 1:
		going = arena.rig.keeps_on(b, going)
	b.going = going
	b.velocity = Vector3(going.x, b.velocity.y - 18 * delta, going.z)
	b.move_and_slide()
	b.global_position.y = maxf(b.global_position.y, level.position.y - 8)
	if b.is_on_wall():
		meets_wall(before, delta)
	var really: float = (b.get_real_velocity() * FLAT).length()
	stuck = stuck + delta if really < 0.9 and how == "rides" else maxf(stuck - delta, 0)
	if stuck > 0.5:
		veer = roomier() if veer_for <= 0 else veer
		veer_for = maxf(veer_for, 0.6)
	if stuck > 3.5: # wherever that is, the ride ends
		thrown()

# Crates, walls and doorways don't stop the brute. Walls that carry the stairs and the stands do.
func bursts() -> void:
	if speed() < 3.0 or absf(beast.position.y - level.position.y) > 1.0:
		return
	var way := going.normalized()
	var broke := ""
	for side: float in [-0.5, 0.0, 0.5]:
		var at: Vector3 = beast.position + way * (0.62 * beast.size + 0.4) + way.cross(Vector3.UP) * side
		var cell: Vector2i = arena.holes.cell_at(at)
		var what: String = arena.holes.kind(cell)
		if what == "c":
			arena.smash(cell, way)
			broke = broke if broke else "crate"
		elif what in ["#", "D"] and arena.holes.may_fall(cell):
			arena.holes.falls(cell, way + Vector3.UP * 0.15)
			broke = "wall"
	if not broke:
		return
	var hard := 1.0 if broke == "wall" else 0.5
	beast.trunk.speed += Vector3(-6 * hard, 0, randf_range(-3, 3))
	me.shake = maxf(me.shake, 1.35 * hard)
	me.body.speed += Vector3(0, -1.2, -2.2) * hard
	me.neck.speed += Vector3(-2.4, 0, randf_range(-1.5, 1.5)) * hard
	me.wrist.speed += Vector3(-3, randf_range(-2, 2), 2) * hard
	going *= 0.72 if broke == "wall" else 0.86
	if broke == "wall" and next_crash <= 0:
		next_crash = 0.5
		arena.play_for_all("wreck", beast.position + way)
		arena.spray(saddle.head(), way, 0.8)
		if how == "rides":
			beast.hurt(int(beast.max_health * WALL))
			loses(COSTS.wall)

# Something solid that stays: the edge of the tower, or a wall beside the stairs.
func meets_wall(before: Vector3, delta: float) -> void:
	var out: Vector3 = (beast.get_wall_normal() * FLAT).normalized()
	var hard := -before.dot(out)
	if hard <= 0.1 or out == Vector3.ZERO:
		return
	going = going.slide(out)
	if hard > 3.0 and next_crash <= 0:
		next_crash = 0.4
		var at: Vector3 = beast.position - out * 0.6 * beast.size + Vector3.UP * 1.4
		beast.trunk.speed += Vector3(-6, 0, randf_range(-4, 4))
		me.shake = maxf(me.shake, 1.0)
		me.body.speed += me.basis.inverse() * -out * 2.4
		arena.play_for_all("shoulder", at, 0.8)
		beast.puff(at, 1.2)
		var to_side: float = forward().cross(out).y
		veer = signf(to_side) if absf(to_side) > 0.15 else roomier()
		veer_for = 0.55
		if how == "rides":
			loses(COSTS.bump)
	elif how == "rides": # along the stone with the player's knee
		if Engine.get_physics_frames() % 7 == 0:
			var grit = arena.burst(beast.position - out * 0.6 * beast.size + Vector3.UP * randf_range(1.0, 1.9), beast.dust, 6, 0.05)
			grit.direction = out + Vector3.UP - going.normalized()
			grit.fastest = 4
		me.shake = maxf(me.shake, 0.4)
		loses(COSTS.scrape * delta)

# How far the brute can run that way, and what comes then: edge, wall or free. Whatever breaks doesn't count.
func run_to(way: Vector3, most := SEES) -> Dictionary:
	var high: float = beast.position.y - level.position.y
	var no := roundi(high / Arena.Rig.HIGH) if arena.rig else 0
	var far := 0.6
	while far < most:
		var cell: Vector2i = arena.holes.cell_at(beast.position + way * far)
		var what: String = arena.map.get(cell, " ")
		if no and Vector3i(cell.x, no, cell.y) not in arena.rig.rig.decks or not no and (what == "/" or what == "#" and not arena.holes.may_fall(cell)):
			return {what = "wall", far = far}
		if what == " " and not no:
			return {what = "wall" if in_hole(beast.position + way * far) else "edge", far = far}
		far += 0.7
	return {what = "free", far = most}

# In a tunnel of the worm. The fence round the hole keeps the brute out, and a hole in the middle of the floor is no edge of the tower to go over.
func in_hole(at: Vector3) -> bool:
	return arena.Worm.Tunnel.mouths(arena).any(func(m: Vector3) -> bool: return maxf(absf(at.x - m.x), absf(at.z - m.z)) < Arena.CELL)

# The edge of the tower right before the brute (edge.gd), or nothing.
func brink(near: float) -> Dictionary:
	var e: Dictionary = me.edge.find(beast.position, going, near)
	return {} if e and in_hole(e.foot + e.off * 0.3) else e

func looks_ahead() -> void:
	ahead = run_to(going.normalized() if speed() > 1 else forward())

# To which side there is more floor: 1 left, -1 right.
func roomier() -> float:
	var sides := [0.0, 0.0]
	for i in 2:
		for angle: float in [0.9, 1.7]:
			sides[i] += run_to(forward().rotated(Vector3.UP, angle * (1 - i * 2))).far
	return 1.0 if sides[0] >= sides[1] else -1.0

# The turn towards the nearest edge that nothing solid hides.
func to_edge() -> float:
	if aims == Vector3.ZERO or stuck > 0.5:
		var least := INF
		var was_ := aims
		for side: Vector2i in Arena.Floors.WAYS:
			var way := Vector3(side.x, 0, side.y)
			var there := run_to(way, 60.0)
			var worth: float = there.far - way.dot(forward()) * 4 + (0.0 if there.what == "edge" else 80.0) + (100.0 if way == was_ else 0.0)
			if worth < least:
				least = worth
				aims = way
	return clampf(angle_difference(beast.rotation.y, atan2(-aims.x, -aims.z)) * 2.6, -1, 1)

# Every enemy in the way: under the feet, or through the air. One a step, because a body that goes limp is a lot of work.
func tramples() -> void:
	if speed() < 2.2 or arena.later.size() > 4:
		return
	var way := going.normalized()
	if arena.coop and next_crash <= 0: # a friend is no better off
		for id: int in arena.coop.mates:
			var m: Node3D = arena.coop.mates[id]
			if m.visible and m.stands() and m.aloft == 0 and m.global_position.distance_to(beast.position + way * 0.6) < 1.3:
				next_crash = 1.5
				arena.coop.net.tell("knock", [id, way])
	for e: Node3D in arena.near(beast.position + way * 0.75 * beast.size, 1.15 * beast.size):
		if e == beast or e.rising > 0.6 or e.clutch or e.goes_down or e.thrown and e.parts or e.health <= 0:
			continue
		var at: Vector3 = e.middle()
		if e.boss or e.giant or e.slams: # as heavy as the brute, or heavier
			if next_crash > 0 or way.dot((e.position - beast.position) * FLAT) < 0.3:
				continue
			next_crash = 0.8
			arena.play_for_all("hull_bowl", at)
			me.shake = maxf(me.shake, 1.3)
			going *= 0.3
			beast.trunk.speed += Vector3(-7, 0, randf_range(-3, 3))
			if e.kind == "brute" and spur > 0:
				e.bowled(way)
			else:
				e.stagger(way, 14)
				veer = roomier()
				veer_for = 0.8
			e.hurt(int(60 * sqrt(e.toughness(arena.wave))))
			loses(COSTS.bump)
			return
		run_over += 1
		beast.trunk.speed.x -= 2.2
		me.shake = maxf(me.shake, 0.6)
		arena.play("brute_through", at)
		var side: float = signf((e.position - beast.position).dot(beast.basis.x))
		var to: Vector3 = (way + beast.basis.x * side * randf_range(0.5, 1.3)).normalized() # to the side, or the player rides blind
		if run_over % 3 == 1 and e.pieces.size() >= 11 and not e.crawling:
			e.wound(0, Vector3(0, 0, -0.12), 160)
		else:
			arena.spray(at + to * 0.3, (to + beast.basis.x * side * 0.7 + Vector3.UP * 0.3).normalized(), 1.25)
		e.hurt(e.max_health)
		if not is_instance_valid(e):
			return
		if not e.parts:
			arena.later.push_front([e.get_instance_id(), "launch", [to, 13 + speed()]])
		else:
			e.shove(to * (speed() + 4) + Vector3.UP * randf_range(3.5, 6.5))
		return

# --- The edge ---

# The brute goes through the parapet with the chest first, and hangs there for a moment. The last one to jump.
func tips_over(e: Dictionary) -> void:
	how = "tips"
	t = 0.0
	rim = e
	fist = -1.0
	me.shake = maxf(me.shake, 1.4)
	me.body.speed += Vector3(0, -0.6, -2.4)
	me.neck.speed += Vector3(-3.2, 0, 0)
	arena.play_for_all("wreck", e.foot + Vector3.UP)
	if e.high > 0.9:
		tears_out(arena, e.foot + e.off * e.deep * 0.5)
	if e.pane >= 0:
		arena.shell.break_pane(e.pane, e.off)

# The piece of parapet goes on every player's machine.
static func tears_out(arena: Node3D, at: Vector3) -> void:
	if arena.crane: # the railings there are the crane's
		return
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("ramming", [arena.wave, at])
	Wreck.gap(arena, at, 2.4)

func hangs_over(delta: float) -> void:
	if Input.is_action_just_pressed("jump") and not arena.over:
		jumps()
		return
	var b := beast
	b.teeter = b.TEETER * 0.5
	b.over = rim.off
	b.rotation.y = lerp_angle(b.rotation.y, atan2(-rim.off.x, -rim.off.z), 1 - exp(-delta * 9))
	going = going.move_toward(rim.off * 1.5, 26 * delta)
	var room: float = (rim.foot - b.position).dot(rim.off)
	b.position += (going * delta).limit_length(maxf(room - 0.25, 0))
	b.velocity = going
	if pitch_to == INF:
		pitch_to = -0.95 # the street
	if t > TIPS:
		goes_with()

# Too late: the player goes down with the brute, as after any other fall off the edge.
func goes_with() -> void:
	var r := {stand = rim.foot - rim.off * 0.5, e = rim}
	var b := beast
	arena.hud.learn.call("rode over")
	how = "alone" # so `let_go` leaves the brute to sends_over
	me.flight.begins("leaps")
	how = "alone"
	sends_over(rim)
	me.flight.take_edge(r)
	if me.edge.how:
		me.edge.eyes = me.edge.from
		me.edge.lets_go()
	for piece: RigidBody3D in b.parts if is_instance_valid(b) else []: # the player sees the brute fall ahead
		piece.linear_velocity += Vector3.DOWN * 2

# --- A dead brute ---

# On the brute's chest, across the floor, with the player on the back.
func goes_down() -> void:
	me.shake = maxf(me.shake, 1.2)
	me.neck.speed += Vector3(-3.4, 0, 0)
	me.body.speed += Vector3(0, -2.6, -1.2)
	arena.play_for_all("brute_flat", beast.position)
	if arena.rig == null and speed() > 3:
		beast.shove(going * 1.1)

func slides(delta: float) -> void:
	if not is_instance_valid(beast) or beast.parts.is_empty():
		leaves(going * 0.6 + Vector3.UP * 2.5)
		return
	var chest: RigidBody3D = beast.parts[0]
	if t < SLIDES * 0.6 and beast.passes < 0:
		going = going.move_toward(Vector3.ZERO, 4.5 * delta)
		for b in beast.parts:
			var goes: Vector3 = b.linear_velocity
			b.linear_velocity = Vector3(lerpf(goes.x, going.x, 0.5), minf(goes.y, 1.0), lerpf(goes.z, going.z, 0.5))
			b.sleeping = false
		if Engine.get_physics_frames() % 5 == 0 and speed() > 2:
			beast.puff(chest.position + going.normalized() * 0.7 - Vector3.UP * 0.2, 0.8)
			arena.stains.drip(Vector3(chest.position.x, beast.ground, chest.position.z), 0.7)
	else:
		going = (chest.linear_velocity * FLAT).limit_length(8)
	var at: Vector3 = chest.position + Vector3.UP * 0.62 - going.normalized() * 0.3
	at.y = maxf(at.y, level.position.y - 6)
	puts_eyes(me.position + Vector3.UP * me.EYES + (at - me.position - Vector3.UP * me.EYES).limit_length(14 * delta))
	if t > SLIDES or t > 0.5 and speed() < 1.2:
		leaves(going * 0.6 + Vector3.UP * 3.0)

# --- Where the player is ---

# Behind the brute's neck, where the player sees over the head and the arm reaches the ear. A friend's eyes are there, too (mate.gd).
static func seat(on: Node3D, duck := 0.0) -> Vector3:
	return on.pieces[0].node.global_transform * Vector3(0, 0.6, 0) + Vector3.UP * (lerpf(0.46, 0.62, on.wild) - 0.3 * duck) + on.basis.z * lerpf(0.46, 0.3, on.wild) # up on the neck at full speed, or the brute's back hides the gun

func sits(delta: float) -> void:
	var into := beast.global_transform.affine_inverse()
	var duck := smoothstep(0, 0.1, ducked) * (1 - smoothstep(DUCKS.lasts - 0.14, DUCKS.lasts, ducked))
	var to: Vector3 = into * seat(beast, duck)
	if how == "climbs":
		var u := smoothstep(0, 1, t / CLIMBS)
		var up: Vector3 = (into * from).lerp(to, u) + Vector3.UP * sin(u * PI) * 0.25 + Vector3.RIGHT * sin(u * PI * 2) * 0.07 # hand over hand
		eye.at = up
		eye.speed = Vector3.ZERO
	else:
		eye.stiff = lerpf(120, 260, arena.hud.movement.value) # with less view movement the player's back takes up more of the ride
		eye.damp = lerpf(26, 19, arena.hud.movement.value)
		eye.step(to, delta)
	var at: Vector3 = beast.global_transform * eye.at
	var middle: Vector3 = beast.position + Vector3.UP * (at.y - beast.position.y)
	var hit: Dictionary = arena.ray(middle, at + (at - middle).normalized() * 0.28, Arena.WORLD)
	if hit: # never through a wall
		at = hit.position - (at - middle).normalized() * 0.28
	hit = arena.ray(middle - Vector3.UP * 0.7, at + Vector3.UP * 0.25, Arena.SOLID | Arena.ROOF)
	if hit: # or a ceiling
		at.y = minf(at.y, hit.position.y - 0.25)
	puts_eyes(at)

func puts_eyes(at: Vector3) -> void:
	me.position = at - Vector3.UP * me.EYES
	me.velocity = Vector3.ZERO
	me.velocity_was = Vector3.ZERO
	me.edge.left_at = Vector3.ZERO
	me.in_air = 0.0

# --- Every frame (holds.gd) ---

# The player's eyes are on the way from one step to the next, and so is the brute, or the brute's head would tremble before the player's eyes. The player turns with the brute, a little late.
func show_at(_base: Vector3, delta: float) -> void:
	if not is_instance_valid(beast):
		return
	var turns := yaw_owed * (1 - exp(-delta * 11))
	yaw_owed -= turns
	me.rotate_y(turns)
	if pitch_to != INF:
		me.camera.rotation.x = lerpf(me.camera.rotation.x, pitch_to, (1 - exp(-delta * 7)) * minf(arena.hud.movement.value, 1))
		if absf(me.camera.rotation.x - pitch_to) < 0.03 or me.turned.length() > 0.01 and how != "tips" or how == "rides" and t > 1.0:
			pitch_to = INF
	if how != "slides" and beast.parts.is_empty():
		var part := Engine.get_physics_interpolation_fraction()
		beast.body.global_transform = place_was.interpolate_with(place, part) * Transform3D(Basis.from_scale(Vector3.ONE * beast.size), Vector3.ZERO)
		for i in mini(now.size(), beast.pieces.size()):
			beast.pieces[i].node.transform = was[i].interpolate_with(now[i], part)
	saddle.show_at(delta)

# --- How the brute holds the body (brute.gd asks) ---

# On the knuckles like a gorilla at full speed, and upright when an arm comes over the shoulder.
func gallops() -> bool:
	return how in ["rides", "alone"] and fist < 0 and (spur > 0 or mad or how == "alone")

# Hips and chest: bent forwards under the player's weight, and thrown up when the brute bucks.
func bears(at: Vector3, lean: Vector3) -> Array:
	var up := exp(-bucked * 3.2) * sin(minf(bucked * 9, PI * 2)) if bucked < 1.5 else 0.0
	var upright: float = 1 - beast.wild
	lean.x += -0.24 * upright * clampf(speed() / PACE.runs, 0, 1) + 0.26 * beast.wild + up * 0.75 # not quite flat, so the player sees head and ears ahead
	lean.z += -steer * 0.16
	if fist >= 0:
		var side := arm * 2 - 1.0
		lean += Vector3(0.22, side * 0.3, side * -0.12) * smoothstep(0, 0.4, fist) * (1 - smoothstep(FIST.comes, FIST.comes + 0.4, fist))
	at.y += maxf(up, 0) * 0.16
	beast.tilt = tilted * 0.2 - steer * 0.5 + sin(since * 9) * 0.1 * float(mad)
	return [at, lean]

# Whether this arm comes for the player: up, back over the shoulder, a moment above the player's head, and then the fist closes.
func reaches(k: int, into: Transform3D) -> bool:
	if fist < 0 or k != arm:
		return false
	var side := k * 2 - 1.0
	var eyes: Vector3 = into * me.camera.global_position
	var shoulder: Vector3 = beast.in_body(beast.pieces[3 + k * 2].node).origin
	var u: float = fist / FIST.comes
	var up := shoulder + Vector3(side * 0.16, 0.62, -0.1) # the hand goes up where the player sees the hand
	var to := up.lerp(eyes + Vector3(side * 0.2, 0.2, -0.16), smoothstep(0.35, 0.8, u))
	if fist >= FIST.comes:
		to = (eyes + Vector3(-side * 0.1, 0.02, -0.22)).lerp(shoulder + Vector3(side * 0.3, -0.2, -0.3), smoothstep(FIST.comes + 0.1, FIST.comes + 0.45, fist))
	beast.reach(3 + k * 2, to, Vector3(side * 0.9, 0.3, 0.4), 0.28 if fist < FIST.comes else 0.6)
	return true

# --- What the player sees of the ride ---

# The player lies half on the brute's back, and friends see that (limbs.gd).
func hips(base: Vector3) -> Vector3:
	return base + Vector3.UP * (me.head.position.y - 0.56) + (beast.basis.z if is_instance_valid(beast) else me.basis.z) * 0.3

# The boots hold on to the ribs.
func boots(feet: Array[Dictionary]) -> void:
	saddle.boots(feet)

func paint(hud: CanvasLayer) -> void:
	saddle.paint(hud)
