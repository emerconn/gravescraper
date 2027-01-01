extends RefCounted
# The player gets thrown. The gravity gun is empty and points at something right before the player: the gun kicks the player away from
# the wall or floor there, over the enemies' heads, over a wall, out over the street and back (`kicks`). Or a friend points a gravity gun at the player: the player hangs there on a
# rope of light, goes on shooting, and flies where the friend aims, boots first, through every enemy on the way (`lifted`, `thrown`). The player always
# comes down hard, on one knee and a fist (Fall.lands), and the enemies around the player go over.
#
# how: lifted (a friend has the player), flies (straight, where the friend aimed), leaps (through the air, as the player falls). Empty on the player's feet.
# Whatever interrupts the flight, the player falls on as before (`let_go`), so no player can stop in the air, on top of a wall or over the street: only
# `lands`, `catches` (the edge, edge.gd) and `goes_down` (past the edge) end the flight.
#
# With friends: the thrown player's game moves the thrown player, as always. The thrower only says "lift" (which player), "throw" (where to), and where the lifted player hangs
# is worked out here from where the thrower's gun points, which every game is told anyway. `ropes` says which player holds which player, for every screen.

const Arena := preload("res://game/arena.gd")
const FLAT := Vector3(1, 0, 1)
const LOOSE := Arena.SOLID | Arena.ROOF # what stops you up there: no fence
const KICK := {near = 2.7, far = 4.6, out = 9.0, speed = 13.8, weak = 0.72, least = 6.4, saves = 20.0, deep = 9.0} # near: metres to what you kick off, far: to a boss, out: over the street. least: always up that fast. deep: metres you've fallen, and you can't get back up
const THROWN := 27.0 # metres a second
const AMONG := 21.0 # and with a crowd in the way, so there's time to swing something and to scream
const FAR := 26.0 # metres a friend can throw the player
const REACH := 22.0 # and from where a friend can pick the player up
const HANGS := 3.0 # metres before the friend,
const HIGHER := 0.6 # and above where the friend points, so the player hangs over the heads of the crowd
const WEARS := 5.0 # seconds, and the rope of light gets thin and flickers,
const HOLDS := 7.5 # and then the rope breaks. Nobody hangs up there and shoots for ever
const STEERS := {flies = 9.0, leaps = 7.0, most = 7.4, out = 10.0} # metres a second, and then metres a second squared. most: how fast you get by steering
const CLAWS := 24.0 # metres a second squared, back to the stone, unless you really want to go
const RISES := 0.42 # seconds in which your head comes up after a kick, and your body turns to where you'll come down
const GRAVITY := 18.0
const LOOSE_IN := 1.0 # seconds of kicking about and you're free
const BOOTS := {flies = 120, leaps = 60, lands = 45, under = 130} # what the boots do to enemies. The numbers grow with the floors
const BURSTS := 2 # and the first enemies a thrown friend hits come apart, on any floor
const AROUND := 2.7 # metres from the player, and enemies go over
const ARMS := 1.9 # metres from the edge, and the player still gets a hand on the edge
const CLEARS := {near = 3.6, far = 7.0, safe = 2.6} # metres: when the player comes up over the edge among the enemies that waited there, so many go down and the other enemies back off. And seconds nobody hurts the player
const DENTS := 6 # broken places that stay
const GLOW := "b06bff"
const LINKS := 9
const COILS := 7 # links round your chest

var me: CharacterBody3D
var arena: Node3D
var clears := false # the player comes up over the edge of the tower, and the enemies that waited there give way
var how := ""
var t := 0.0
var way := Vector3.ZERO # which way you go
var by := -1 # the friend who has you, or threw you
var anchor := Vector3.INF # where the player hangs, if no friend has the player (the console, the tests)
var goals: Array = []
var solid := true # the last of the goals is on something solid
var met: Array = [] # who you've hit on the way
var pushed := Vector3.ZERO # how far you've steered away from where you were sent
var struggles := 0.0 # how close you are to being free, 0-1
var works := 0.0 # how much your legs do
var level: Node3D
var stuck := 0
var fell := 0.0 # how fast, just before you came down
var kept_out := 0.0 # seconds until a friend can pick the player up again
var tilt := Vector3.ZERO # of your head
var stops := false # you're there
var fast := THROWN
var let_up := false # the player has let go of the key that leads out over the street, so when the player presses the key again the player means the street
var turn_left := 0.0 # radians your body still turns you by
var looks_up := INF # how far the player's head comes up alone, or INF
var turned := 1.0 # share of that
var looked := -INF # where your head was a step ago
# The one you have
var holding := -1
var held_for := 0.0
var seen := false # the friend really hangs there
var threw := -1 # the friend the player has just thrown, and when
var threw_at := -9.0
var field_sound: Node
var ropes := {} # which player has which player, for all players: number, number
var beams := {} # and what you see of that
var clock := 0.0
var since := {} # and for how long: number, seconds
var glows := {} # and the light under the hanging players
var dents: Array = [] # where you've broken the floor

func _init(player: CharacterBody3D) -> void:
	me = player

func middle() -> Vector3:
	return me.position + Vector3.UP * 0.9

func eyes() -> Vector3:
	return me.edge.eyes if me.edge.how else me.camera.global_position

func over_roof(at: Vector3) -> bool:
	return arena.is_roof(at)

# How much more wind you hear (sounds.gd).
func wind() -> float:
	return clampf(me.velocity.length() / 3, 0, 9) if how else 0.0

# --- You kick yourself off something ---

# What the player would be kicked away from now, or nothing: a wall, a crate, the floor, a boss. An ordinary enemy in between is
# an enemy to pick up instead. Only once for each time the player is in the air, unless there's nothing but the street below.
func off_what() -> Dictionary:
	arena = me.arena
	if arena.over or me.down or me.suit or me.fall.helpless() or not me.fall.armed() or how in ["lifted", "flies"] or holding >= 0 or me.caught or me.smith.stone != null or arena.rest.holds_some():
		return {}
	var from := eyes()
	var outside: bool = me.edge.how != "" or how != "" and not over_roof(from)
	if how == "leaps" and not outside or me.edge.how in ["over", "up"] or how == "" and not me.holds.free_for("lifted") or me.ledge.over > 0 or aimed_friend() >= 0: # leaning out the gravity gun plucks climbers off the wall (debt.gd)
		return {}
	var dir: Vector3 = me.aim_way()
	if me.smith.has("stone") and not outside and dir.y > -0.9 and dir.y < -0.1: # the floor is where the gun with the stone part gets the gravestones. Steeper than this and the player points at the player's own boots
		return {}
	var reach: float = KICK.out if outside else KICK.far
	var hit: Dictionary = arena.ray(from, from + dir * reach, LOOSE | Arena.ENEMY)
	if not hit: # for a player who hangs there or falls, the side of the tower, or the air
		return {at = from + dir * 2, normal = -dir, much = 1.0} if me.edge.how == "falls" and not me.last.doomed or me.edge.how == "hangs" and dir.y < -0.35 else {}
	var gap := from.distance_to(hit.position)
	var who: Variant = hit.collider.get_meta("zombie") if hit.collider.has_meta("zombie") else hit.collider
	if who is Arena.Enemy:
		return {at = hit.position, normal = hit.normal, much = 1.0, who = who} if who.boss else {}
	if gap > KICK.near and not outside:
		return {}
	return {at = hit.position, normal = hit.normal, much = 1.0 if outside else lerpf(1, KICK.weak, smoothstep(1.7, KICK.near, gap))}

# How fast that throws you off the floor, or off the stone. You keep some of the speed you had, and go a little where your keys push.
func off_like(off: Dictionary) -> Vector3:
	var to: Vector3 = -me.aim_way() * KICK.speed * off.much
	var up: float = maxf(to.y, KICK.least * lerpf(0.8, 1, off.much)) if me.is_on_floor() or me.edge.how else to.y
	var most := sqrt(maxf((KICK.speed * off.much) ** 2 - up * up, 1))
	var flat := (to * FLAT).limit_length(most)
	if me.is_on_floor():
		flat = (flat + ((me.velocity * FLAT) * 0.7).limit_length(4) + wants_now() * 1.5).limit_length(maxf(flat.length(), 5.5))
	return flat + Vector3.UP * up

func wants_now() -> Vector3:
	var move := Input.get_vector("left", "right", "forward", "back")
	return me.basis * Vector3(move.x, 0, move.y)

# Where you'd come down.
func down_at(speed: Vector3) -> Vector3:
	return me.position + speed * FLAT * maxf(2 * speed.y / GRAVITY, 0.1)

# You've been staring at the floor to do this. Now your head comes up, and if there's anybody where you'll come down, your body
# turns round to the enemies, so the player sees the enemies' faces come up under the boots.
func looks_there(speed: Vector3) -> void:
	var there := down_at(speed)
	var flat := (there - me.position) * FLAT
	turn_left = 0.0
	looks_up = maxf(-0.5, me.camera.rotation.x)
	turned = 0.0
	var under: Array = arena.near(there, 3.0).filter(can_hit)
	if under and flat.length() > 2.0:
		var middle := Vector3.ZERO
		for e in under:
			middle += (e.position - me.position) * FLAT / under.size()
		if arena.hud.movement.value > 0.3 and middle.length() > 1:
			turn_left = angle_difference(me.rotation.y, atan2(-middle.x, -middle.z))
		looks_up = maxf(-0.72, me.camera.rotation.x)
	elif flat.length() <= 2.0:
		looks_up = maxf(-0.8, me.camera.rotation.x)

# The player comes up over the edge and over the enemies' heads. The body doesn't turn the player round to the enemies: the body once did, and that turn felt wrong (the user).
func keeps_looking() -> void:
	turned = 0.0
	turn_left = 0.0
	looks_up = maxf(-0.12, me.camera.rotation.x)

func kicks(off: Dictionary) -> void:
	var dir: Vector3 = me.aim_way()
	var speed: float = KICK.speed * off.much
	var to := off_like(off)
	var from: String = me.edge.how
	if from:
		var last: Variant = me.get("last") # how you die (last.gd)
		if from == "falls" and last and last.how == "falls":
			if last.fell() > KICK.deep: # too far down to get back up: the kick pushes the player to the wall, and slows the player down
				last.speed += -dir * 15
				splash(off, 0.0)
				return
			last.gets_off()
		if from == "falls": # as much as the player needs to get back up there, if the player knows where to point the gun
			speed = clampf(sqrt(2 * GRAVITY * maxf(me.edge.top(me.edge.s).y - me.edge.eyes.y + 2.2, 0)) * 1.12, speed, KICK.saves)
		off_the_edge()
	if from == "falls":
		to = -dir * speed
	if not begins("leaps"):
		return
	by = -1
	me.velocity = to
	if from == "" and dir.y < -0.5:
		looks_there(to)
	arena.hud.learn.call("kicked_off")
	splash(off, 0.7 if from == "" else 0.0)
	if off.has("who"):
		blow(off.who, dir, BOOTS.leaps, false)
		off.who.grab(off.at) # the gravity gun slows the boss down, as ever
	for e in arena.near(off.at, 2.2): # and every enemy that stands there gets hurled
		if not e.boss and can_hit(e):
			arena.hurl(e, (e.position - me.position) * FLAT + dir * FLAT, 9)

# What the kick does to the player, and to what the gun points at.
func splash(off: Dictionary, much: float) -> void:
	var to: Vector3 = -me.aim_way()
	me.rattle(0.9)
	me.body.speed += me.basis.inverse() * to * -2.2
	me.neck.speed += Vector3(1.8, 0, randf_range(-1.2, 1.2))
	me.arms.speed += Vector3(0, -1.6, 1.4)
	me.wrist.speed += Vector3(3.2, randf_range(-1, 1), randf_range(-1.5, 1.5))
	arena.play_for_all("sole_blast", off.at)
	arena.play("updraft")
	if much > 0:
		ring(off.at, off.normal, much)
	var flash = arena.burst(off.at + off.normal * 0.15, Color(GLOW), 34, 0.09)
	flash.direction = off.normal
	flash.spread = 80
	flash.fastest = 9
	flash.life = 0.5

# The sawed-off, both barrels, with nothing under the player's feet: the shot throws the player about a little.
func recoils(id: String) -> void:
	if id != "sawed_off" or me.is_on_floor() or me.in_air < 0.08 or how == "flies" or me.edge.how:
		return
	me.velocity = (me.velocity - me.aim_way() * 6.2).limit_length(13)
	me.body.speed.z += 1.5

func off_the_edge() -> void:
	var at: Vector3 = me.edge.eyes + me.edge.off * 0.22
	me.edge.ends()
	me.position = at - Vector3.UP * me.EYES

# false if something stronger has you.
func begins(what: String) -> bool:
	arena = me.arena
	if not me.holds.has("lifted") and not me.holds.take("lifted", self):
		return false
	how = what
	t = 0.0
	met.clear()
	stuck = 0
	pushed = Vector3.ZERO
	stops = false
	fast = THROWN
	let_up = false
	turned = 1.0
	level = arena.level
	me.dodging = 0
	me.sprinting = false
	me.collision_mask = LOOSE
	return true

# --- A friend has you ---

# The friend says so. false: something stronger has the player, or the player has only just got away.
func lifted(who: int, at := Vector3.INF) -> bool:
	arena = me.arena
	if arena.over or me.down or me.suit or kept_out > 0 or arena.coop and arena.coop.busy or not me.holds.free_for("lifted") and how == "":
		return false
	if me.edge.how == "up":
		return false
	if me.edge.how:
		off_the_edge() # out of the air, or off the stone
	var fresh := how != "lifted"
	if not begins("lifted"):
		return false
	by = who
	anchor = at
	struggles = 0.0
	works = 1.0
	if fresh:
		me.safe = maxf(me.safe, 0.5) # an enemy that was just about to hit the player misses
		me.velocity.y = maxf(me.velocity.y, 3.0)
		me.body.speed += Vector3(0, -1.6, 0)
		me.neck.speed += Vector3(1.6, 0, [-1.6, 1.6].pick_random())
		me.arms.speed.y -= 1.8
		arena.play_for_all("air_hook", middle())
	return true

# Where the player hangs: before the friend's gun, wherever the gun points. Never in the floor.
func hangs_at() -> Vector3:
	var at := anchor
	if by >= 0 and arena.coop and arena.coop.mates.has(by):
		var m: Node3D = arena.coop.mates[by]
		at = m.parts[-1].global_position - m.guns[0].global_basis.z.normalized() * HANGS + Vector3.UP * HIGHER
	if over_roof(at):
		at.y = maxf(at.y, arena.level.position.y + 2.0) if not arena.rig else at.y
	return at

# From out there the roof is in the way: up beside the roof first, and then in over the stone, or through the window.
func past_the_stone(to: Vector3) -> Vector3:
	var here := me.position
	if not over_roof(to) or over_roof(here) and here.y > level.position.y - 0.4 or arena.rig and arena.rig.holds(here):
		return to
	var r := rim(8.0)
	if not r:
		return to
	var top: float = r.e.foot.y + r.e.high
	if here.y < top or arena.shell and r.gap > 1.8:
		return r.e.foot + r.e.off * (r.e.deep + 0.75) + Vector3.UP * (r.e.high + 1.4)
	return Vector3(to.x, maxf(to.y, top + 1.3), to.z) if not arena.shell else r.e.foot - r.e.off * 1.5 + Vector3.UP * (r.e.high + 1.3)

func has_you() -> bool:
	if by < 0:
		return anchor != Vector3.INF
	var m: Variant = arena.coop.mates.get(by) if arena.coop else null
	return m != null and m.visible and m.stands() and m.held.begins_with("gravity") and m.global_position.distance_to(me.position) < REACH + 6

# The friend lets go, or loses the player.
func dropped() -> void:
	if how != "lifted":
		return
	if struggles < 1 and t < HOLDS:
		arena.play("cord_slack")
	how = "leaps"
	t = 0.0
	met.clear()
	kept_out = 0.4

# You've kicked yourself free.
func shakes_loose() -> void:
	if arena.coop and by >= 0:
		arena.coop.net.tell("shook", [by])
	dropped()
	kept_out = 2.5 if struggles >= 1 else 0.4
	arena.play("cord_snap")
	me.body.speed.y -= 1.0
	snaps(middle())

# The rope of light breaks.
func snaps(at: Vector3) -> void:
	for k in 2:
		var bits = arena.burst(at, Color(GLOW) if k else Color("f2e4ff"), 26, 0.05)
		bits.fastest = 6.0
		bits.life = 0.7

# Off the player goes, boots first, by way of `points`.
func thrown(points: Array, on_something: bool, from: Vector3) -> void:
	if how != "lifted":
		return
	begins("flies")
	solid = on_something
	goals = path(points, from)
	through_window()
	over_parapet()
	way = middle().direction_to(goals[0])
	if in_the_way() > 1:
		fast = AMONG
	me.velocity = way * fast
	me.rattle(1.1)
	me.body.speed += me.basis.inverse() * way * -3.0
	me.neck.speed += Vector3(2.4, 0, [-1.8, 1.8].pick_random())
	me.arms.speed += Vector3(0, -1.0, 2.2)
	arena.play("air_bolt")
	arena.play_for_all("flung_cry", middle())

# How many enemies the player will go through.
func in_the_way() -> int:
	return arena.near((middle() + goals[-1]) / 2, middle().distance_to(goals[-1]) / 2 + 1).filter(func(e) -> bool:
		return can_hit(e) and Geometry3D.get_closest_point_to_segment(e.middle(), middle(), goals[-1]).distance_to(e.middle()) < 1.3).size()

# Straight there, or by way of the thrower's line of sight, or over the top. Under a ceiling you just hit what's in the way.
func path(points: Array, from: Vector3) -> Array:
	var at := middle()
	var first: Vector3 = points[0]
	if arena.ways.fits([at, first]):
		return points.duplicate()
	var beside := Geometry3D.get_closest_point_to_segment(at, from, first)
	if arena.ways.fits([at, beside, first]):
		return [beside] + points
	if not arena.shell:
		var over: Vector3 = arena.ways.over_top(at, points)[0]
		if arena.ways.fits([at, over, first]):
			return [over] + points
	return points.duplicate()

# The friend aims off the roof, not at what stands around the roof.
func over_parapet() -> void:
	if solid or arena.shell:
		return
	var from := middle()
	for i in range(goals.size()):
		var to: Vector3 = goals[i]
		var steps := ceili(from.distance_to(to) / 0.4)
		for k in range(1, steps + 1):
			var at := from.lerp(to, float(k) / steps)
			if not over_roof(at) and over_roof(from.lerp(to, float(k - 1) / steps)):
				var least: float = level.position.y + Arena.PARAPET_H + 1.05
				if at.y < least:
					goals.insert(i, Vector3(at.x, least, at.z) - (to - from).normalized() * FLAT * 0.5)
				return
		from = to

# If there's a window on the way the player goes through the middle of the window, and not against the wall below.
func through_window() -> void:
	if not arena.shell or goals.size() > 1:
		return
	var a: Vector3 = arena.shell.to_local(middle())
	var b: Vector3 = arena.shell.to_local(goals[0])
	for p: Dictionary in arena.shell.panes:
		var before: float = (a - p.at).dot(p.out)
		var after: float = (b - p.at).dot(p.out)
		if before >= 0 or after <= 0:
			continue
		var at := a.lerp(b, before / (before - after))
		var side: Vector3 = p.out.cross(Vector3.UP)
		var aside: float = (at - p.at).dot(side)
		if absf(aside) < p.wide / 2 + 0.2 and absf(at.y - p.at.y) < 1.7:
			var hole: Vector3 = arena.shell.to_global(p.at + side * clampf(aside, 0.5 - p.wide / 2, p.wide / 2 - 0.5))
			goals = [hole - p.out * 0.4, hole + p.out * 6]
			solid = false
			return

# --- Sixty times a second ---

# Before you move.
func step(delta: float) -> void:
	arena = me.arena
	t += delta
	kept_out -= delta
	if arena.next and how == "":
		level = arena.level
		gets_down()
	works = move_toward(works, 0.0, delta * 0.5)
	keep(delta)
	if how and (arena.level != level or me.suit):
		ends() # you were taken along to another floor

# Instead of how you'd move by yourself. wants: where your keys push you.
func moves(speed: Vector3, wants: Vector3, delta: float) -> Vector3:
	me.dodging = 0
	match how:
		"lifted": return hang(speed, wants, delta)
		"flies": return fly(wants, delta)
	if me.wings.open or me.wings.stoop >= 0:
		return me.wings.moves(speed, wants, delta)
	var out := not over_roof(me.position)
	var flat := speed * FLAT
	if arena.over: # only the player's body is left
		wants = Vector3.ZERO
	var before := flat.length()
	flat += wants.limit_length(1) * float(STEERS.out if out else STEERS.leaps) * delta
	flat = flat.limit_length(maxf(before, STEERS.most))
	if out:
		var r := rim(8.0)
		var outward: float = wants.dot(r.e.off) if r else 0.0
		let_up = let_up or outward < 0.3
		# The player goes no further than the player must, and claws for the stone: down along the wall at arm's length, where the hand finds the stone. A key the player
		# held anyway when you went doesn't count, only one you press out there.
		if r and not (outward > 0.3 and let_up and by < 0 and anchor == Vector3.INF):
			var goes: float = flat.dot(r.e.off)
			var along: Vector3 = flat - r.e.off * goes
			goes = move_toward(goes, clampf((0.9 - r.gap) * 4, -5, 5) if outward > -0.3 else -7.0, CLAWS * delta)
			flat = r.e.off * goes + along.limit_length(maxf(along.length() - 20 * delta, 3))
	speed = flat.limit_length(20) + Vector3.UP * speed.y + arena.lean.down * GRAVITY * delta # on a leaning floor this pulls downhill
	way = speed.normalized()
	return speed

func hang(speed: Vector3, wants: Vector3, delta: float) -> Vector3:
	if not has_you():
		dropped()
		return speed
	var tries: bool = wants.length() > 0.4 or Input.is_action_pressed("jump") and not arena.over
	struggles = move_toward(struggles, 1.0 if tries else 0.0, delta / LOOSE_IN * (1.0 if tries else 0.6))
	if tries:
		works = 1.0
		me.body.speed += me.basis.inverse() * wants.limit_length(1) * delta * 14
		if Time.get_ticks_msec() - arena.heard.get("air_kick", -500) > 340:
			arena.play_for_all("air_kick", middle())
	if struggles >= 1 or t > HOLDS and by >= 0:
		shakes_loose()
		return speed
	var to := past_the_stone(hangs_at()) - (me.position + Vector3.UP * 1.1) + Vector3(sin(t * 1.3) * 0.12, sin(t * 1.9) * 0.14, cos(t * 1.1) * 0.12)
	speed += (to * 38 - speed * 6.5) * delta # the player is a weight on a rope: late, past the goal, and back
	return speed.limit_length(16)

func fly(wants: Vector3, delta: float) -> Vector3:
	me.safe = maxf(me.safe, 0.15)
	var aside := (wants.limit_length(1) - way * wants.limit_length(1).dot(way)) * float(STEERS.flies)
	if goals.size() == 1:
		goals[0] += aside * delta
	pushed = pushed.lerp(aside, 1 - exp(-6 * delta))
	var to: Vector3 = goals[0] - middle()
	while to.length() < fast * delta * 1.05:
		if goals.size() == 1:
			stops = true
			return to / delta
		goals.pop_front()
		to = goals[0] - middle()
	way = to.normalized()
	return way * fast

# After you've moved.
func after(delta: float) -> void:
	if how == "":
		return
	var speed := me.velocity
	var to := middle()
	arena.pierce(to - speed * delta * 2, to + speed * delta * 3)
	if how != "lifted" and speed.length() > 6:
		rams()
	if how == "":
		return
	if arena.over: # the player is dead, and comes down like this
		if how == "leaps" and me.is_on_floor():
			drops_dead()
		return
	match how:
		"lifted": pass
		"flies":
			var hit := meets()
			stuck = stuck + 1 if me.get_real_velocity().length() < fast * 0.3 else 0
			if hit:
				crash(hit.get_position(), hit.get_normal())
			elif not over_roof(me.position) and over_roof(me.position - speed * delta * 1.5) and catches(true):
				pass
			elif not solid and not over_roof(me.position): # the friend missed, and the light lets go of the player out there
				goes_on(way * 9)
			elif stops:
				if solid:
					var wall: Dictionary = arena.ray(to, to + way * 1.3, LOOSE)
					crash(wall.get("position", to + way * 0.5), wall.get("normal", Vector3.UP))
				else: # nothing there, so you go on
					goes_on(way * fast * 0.6)
			elif stuck > 3 or t > 1.7:
				goes_on(way * 5)
		"leaps":
			if me.is_on_floor():
				if t > 0.05 and stands_well():
					lands()
			else:
				fell = -speed.y
				if me.is_on_ceiling():
					bumps()
				if me.wings.open: # nothing falls
					me.wings.after(delta)
				elif not over_roof(me.position) and (me.wings.stoop >= 0 or not catches(false)) and me.position.y < level.position.y - (3.0 if not arena.rig else 6.5):
					goes_down()
				elif t > 6: # wherever that is, you can't stay there
					put_back()

# Like a sack.
func drops_dead() -> void:
	arena.play_for_all("back_sack", me.position)
	arena.spray(me.position + Vector3.UP * 0.2, Vector3.UP + me.velocity * FLAT * 0.1, 2.0)
	broken(me.position, Vector3.UP, 0.8)
	me.rattle(1.4)
	me.velocity *= 0.3
	ends()

# What the player ran into, if the hit stops the player.
func meets() -> KinematicCollision3D:
	for i in me.get_slide_collision_count():
		var c := me.get_slide_collision(i)
		if c.get_normal().dot(way) < -0.55:
			return c
	return null

func goes_on(speed: Vector3) -> void:
	how = "leaps"
	t = 0.0
	me.velocity = speed

# The ceiling, with your head.
func bumps() -> void:
	me.velocity.y = -1.0
	me.rattle(0.8)
	me.body.speed.y -= 2.0
	me.neck.speed += Vector3(-2.0, 0, randf_range(-1, 1))
	arena.play("crown_stop")
	if arena.shell:
		arena.shell.wear(me.position + Vector3.UP * 2.2, 70)

# A wall, a crate, the floor: the stone breaks where the player hits, and the player comes down.
func crash(at: Vector3, normal: Vector3) -> void:
	if normal.y <= 0.6: # or `lands` does the ring
		arena.play_for_all("back_stone", at)
		ring(at, normal, 1.0)
	me.rattle(1.6)
	for e in arena.near(me.position, 2.1):
		if can_hit(e) and (normal.y <= 0.6 or e.boss or e.kind == "brute"): # the other enemies on the floor get the blow from `lands`
			blow(e, way, BOOTS.flies)
	fell = 13.0
	if normal.y > 0.6:
		me.velocity = way * FLAT * 5
		if not arena.ray(me.position + Vector3.UP * 0.3, me.position + Vector3.DOWN * 0.2, Arena.SOLID): # only the corner of something
			goes_on(way * FLAT * 5)
		elif stands_well():
			lands()
		else: # the boots slip (`stands_well`), or the player would fly against the same railing for ever
			goes_on(me.velocity)
		return
	me.body.speed += me.basis.inverse() * way * 3.0
	me.neck.speed += Vector3(-2.6, 0, randf_range(-1.5, 1.5))
	arena.play("air_lost")
	goes_on(normal * 2.6 + Vector3.UP * 1.2)

# --- Enemies in the player's way ---

func can_hit(e: Node3D) -> bool:
	return e not in met and e.rising <= 0 and not e.thrown and not e.parts and not e.clutch and e.health > 0 and not me.holds.keeps(e)

func rams() -> void:
	var flat := (me.velocity * FLAT).normalized()
	var stats: Dictionary = me.weapon().stats
	var blade: bool = stats.get("mode") == "swing" and not me.hands_full() and not me.weapon().has("away")
	if arena.later.size() > 3: # `later` still has work with the last enemies
		return
	for e in arena.near(me.position, 1.55 if not blade else 2.3):
		if not can_hit(e) or how == "leaps" and e.position.y < me.position.y - 1.2 and me.velocity.y > -3: # over the enemy's head
			continue
		if blade and not e.boss and e.kind != "brute":
			cuts(e, stats, flat if flat else Vector3.UP)
		else:
			blow(e, flat if flat else Vector3.UP, BOOTS[how])
		if how == "":
			return
		break # the others a step later: each is a lot of work
	if arena.coop: # and a friend is no better off
		for id: int in arena.coop.mates:
			var m: Node3D = arena.coop.mates[id]
			if id != by and id not in met and m.visible and m.stands() and m.global_position.distance_to(me.position) < 1.2 and m.aloft == 0:
				met.append(id)
				arena.coop.net.tell("knock", [id, flat])

# With a blade in the player's hands the blade goes through every enemy the player flies past.
func cuts(e: Node3D, stats: Dictionary, to: Vector3) -> void:
	if met.all(func(x: Variant) -> bool: return typeof(x) == TYPE_INT): # the blade is held out for the cut. Friends are numbers, and don't ask what the other entries are: the enemies may be gone
		arena.play_for_all("blade_flight", middle())
		me.blows.slash_from = Transform3D(me.gun.basis.orthonormalized(), me.gun.position)
		me.blows.slash = 0
		me.blows.combo = me.blows.ONE_ARC
	met.append(e)
	var side := to.cross(Vector3.UP).normalized() * float([-1, 1].pick_random())
	me.blows.cut_down(e, stats, Vector3.UP.rotated(to, randf_range(-0.6, 0.6)), (to + side * 0.6).normalized())
	arena.spray(e.middle(), (to + Vector3.UP * 0.5).normalized(), 2.4)
	me.rattle(0.5)
	if e.health > 0:
		e.stagger(to, 9)

func blow(e: Node3D, to: Vector3, hurts: int, bounces := true) -> void:
	met.append(e)
	hurts = int(hurts * sqrt(e.toughness(arena.wave)))
	arena.play("heel_row", e.position, randf_range(0.92, 1.14))
	arena.spray(e.middle(), (to + Vector3.UP * 0.4).normalized(), 1.8)
	arena.hud.hit_marker(false)
	me.rattle(0.7)
	me.body.speed += me.basis.inverse() * to * 1.2 + Vector3.DOWN * 0.5
	if e.giant:
		e.bash(me.position)
		e.hurt(hurts)
	elif e.boss or e.kind == "brute": # off the enemy's chest, and the enemy goes down on a knee
		e.hurt(hurts)
		e.stagger(to, 13)
		e.sag.speed.y -= 7
		e.trunk.speed.x += 7
		if e.kind == "brute" and how == "flies":
			e.buckles()
	else:
		var bursts: bool = how == "flies" and met.size() <= BURSTS and e.kind in Arena.Enemy.PEOPLE
		if bursts: # two boots at that speed
			e.kick = to * 11 + Vector3.UP * 5 + e.random_direction() * 2
			hurts = e.max_health * 2
			arena.play_for_all("heel_burst", e.position)
		arena.later.append([e.get_instance_id(), "hurt", [hurts]])
		if not bursts: # not in the same step: both are a lot of work
			arena.later.append([e.get_instance_id(), "launch", [to + e.random_direction() * 0.4, 9 if how == "flies" else 7]])
		return
	if bounces and how == "flies" or bounces and how == "leaps" and (me.velocity * FLAT).length() > 6:
		arena.play_for_all("rib_stop", e.position)
		me.rattle(1.4)
		goes_on(-to * 4.2 + Vector3.UP * 4.5)

# --- Down again ---

# Whether the player can stay there. On top of a wall, a parapet or a ceiling the boots slip, towards the nearest floor.
func stands_well() -> bool:
	var c: Vector2i = arena.cell_of(me.position)
	var high: float = me.position.y - level.position.y
	var firm: bool = not arena.ray(me.position + Vector3.UP * 0.3, me.position + Vector3.DOWN * 0.35, Arena.SOLID).is_empty() # and not only the edge of something
	if firm and arena.rig and arena.rig.holds(me.position) or firm and over_roof(me.position) and arena.map.get(c, " ") != "#" and high < 1.75 and high > -0.6:
		return true
	if arena.next and (high > Arena.FLOOR_H - 0.4 or arena.stairwell(arena.wave).has_point(Vector2(me.position.x, me.position.z))): # up there already, or on the stairs
		return true
	if me.wings.flew and firm and over_roof(me.position) and has_room(): # on wings the player lands on whatever is solid: a container, a wall, a stand (the user, 2026-12-31)
		return true
	if arena.shell and high > Arena.WALL_H - 0.3: # through the panel, and in
		for near: Vector3 in [Vector3.ZERO, Vector3(0.4, 0, 0), Vector3(-0.4, 0, 0), Vector3(0, 0, 0.4), Vector3(0, 0, -0.4)]:
			arena.shell.drop(arena.cell_of(me.position + near), Vector3.DOWN)
	var home := nearest_floor()
	var to := (home - me.position) * FLAT
	me.velocity = to.normalized() * 4.5 + Vector3.UP * 2.6
	if t > 0.3:
		arena.play("scuff", null, 0.9, 4)
	return false

# Whether a whole player fits there: under a ceiling, the next floor or an invisible fence the boots slip.
func has_room() -> bool:
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = CapsuleShape3D.new()
	ask.shape.radius = 0.36
	ask.shape.height = 1.6
	ask.collision_mask = LOOSE | Arena.FENCE
	ask.transform.origin = me.position + Vector3.UP * 1.05
	return me.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty()

# The next floor comes down over the wall on which the player stands, and there is no room for a head between the two: the player jumps down.
func gets_down() -> void:
	var high: float = me.position.y - level.position.y if is_instance_valid(level) else 0.0
	if how or not arena.next or arena.lift or me.edge.how or me.suit or not me.is_on_floor() or high < Arena.FLOOR_H - Arena.SLAB_H - 1.9 or high > Arena.FLOOR_H - 0.6 or arena.map.get(arena.cell_of(me.position)) != "#":
		return
	if begins("leaps"):
		me.velocity = ((nearest_floor() - me.position) * FLAT).normalized() * 4.5 + Vector3.UP
		arena.play("scuff", null, 0.9, 4)

func nearest_floor() -> Vector3:
	var at: Vector2i = arena.cell_of(me.position)
	var best := Vector3.INF
	var least := INF
	for x in range(-5, 6):
		for y in range(-5, 6):
			var c := at + Vector2i(x, y)
			if arena.map.get(c, " ") in " #c/SPH":
				continue
			var p: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * level.position.y
			var far := ((p - me.position) * FLAT).length_squared()
			if far < least:
				least = far
				best = p
	return best if best != Vector3.INF else arena.by_stairs(0, 1.5) + Vector3.UP * level.position.y

func put_back() -> void:
	if me.wings.flew and me.position.y < level.position.y - 1:
		me.wings.falls_off()
		return
	me.position = nearest_floor() + Vector3.UP * 0.05
	ends()

func lands() -> void:
	var hard := clampf(fell / 11, 0, 1.3)
	var at := me.position
	var mine := by < 0 and anchor == Vector3.INF
	var speed := me.velocity
	var room := clears
	ends()
	if room:
		gives_way(at)
	if me.holds.has("throat"): # and the enemy held by the throat comes down under the player
		var e: Node3D = me.holds.on.throat.captive
		me.holds.drop("throat")
		arena.hurl(e, -me.basis.z, 6, int(BOOTS.under * sqrt(e.toughness(arena.wave))))
	if hard < 0.42: # the friend only let the player down
		return
	me.velocity = Vector3.ZERO
	me.fall.lands(hard, speed if me.wings.stoop < 0 else Vector3.ZERO) # a dive ends where the dive hits, also on top of a container
	if mine and me.camera.rotation.x < -0.38: # and you look up at what you've done, unless you're looking somewhere yourself
		looks_up = -0.34
		turn_left = 0.0
		turned = 0.45
	me.rattle(1.0 + 0.6 * hard)
	if not room:
		arena.play_for_all("slab_knee", at, lerpf(1.14, 0.91, hard), 6 * (hard - 1))
	ring(at + me.basis * Vector3(me.fall.side() * 0.12, 0, -0.75), Vector3.UP, hard) # before the player, where the player sees the ring
	for e in arena.near(at, AROUND * minf(hard, 1.15)):
		if e.giant or not can_hit(e):
			continue
		var out: Vector3 = (e.position - at) * FLAT
		var hurts: int = BOOTS.under if out.length() < 1.05 else BOOTS.lands
		if e.boss or e.kind == "brute":
			e.stagger(out, 12)
			e.hurt(int(hurts * sqrt(e.toughness(arena.wave))))
		else:
			arena.hurl(e, out if out.length() > 0.1 else speed * FLAT, 10, int(hurts * sqrt(e.toughness(arena.wave))))
	me.wings.slams(at)
	me.hook.lands(at)

# The player has come up over the edge, and there's a ring of floor around the player with no enemy inside.
func gives_way(at: Vector3) -> void:
	me.safe = maxf(me.safe, CLEARS.safe)
	arena.play_for_all("vault_land", at)
	for e in arena.near(at, CLEARS.far):
		if e.boss or e.giant or e.clutch or e.rising > 0 or e.lurks or e.thrown or e.parts or e.health <= 0 or e.below > 0:
			continue
		var out: Vector3 = (e.position - at) * FLAT
		if out.length() < CLEARS.near and e.kind != "brute":
			arena.hurl(e, out.normalized() if out.length() > 0.1 else me.basis.z, lerpf(11, 7, out.length() / CLEARS.near))
		else:
			e.stagger(out.normalized(), 8)

# The floor breaks where the player's knee and fist hit: dust in a ring, cracks that bend and branch, and on a solid floor the slabs
# tip up. Every player's machine makes the same ring from the same number.
func ring(at: Vector3, normal: Vector3, much: float) -> void:
	var seed := randi() & 0xffffff
	if arena.coop:
		arena.coop.net.tell("breaks", [at, normal, much, seed])
	breaks(at, normal, much, seed)

func breaks(at: Vector3, normal: Vector3, much: float, seed: int) -> void:
	arena = me.arena
	arena.only_here(raise_dust.bind(at, normal, much))
	broken(at, normal, much, seed)

func broken(at: Vector3, normal: Vector3, much: float, seed := randi()) -> void:
	var rng := Arena.seeded(seed)
	var side := normal.cross(Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.UP).normalized()
	var stone: Color = Color(Arena.Floors.theme(arena.tower_seed, maxi(arena.wave, 1)).ground)
	var dark := Arena.matte(Color("17130f"))
	var shades := [0.5, 0.68, 0.85, 1.1].map(func(k: float) -> Material: return Arena.matte(Color(stone.r * k, stone.g * k, stone.b * k).clamp()))
	var all := []
	# Bent pieces, each a little higher than the last, or the pieces flicker.
	var line := func(from: Vector3, way: Vector3, long: float, wide: float) -> bool:
		var to := from + way * long
		if arena.ray(at + to + normal * 0.15, at + to - normal * 0.15, Arena.WORLD).is_empty(): # past an edge
			return false
		all.append([Transform3D(Basis(way, normal, way.cross(normal)), (from + to) / 2 + normal * (0.008 + all.size() * 0.0002)), Vector3(long * 1.08, 0.008, wide), dark])
		return true
	var many := rng.randi_range(6, 8)
	for i in many:
		var way := side.rotated(normal, (i + rng.randf_range(-0.3, 0.3)) * TAU / many)
		var here := way * rng.randf_range(0.05, 0.16)
		var wide := rng.randf_range(0.035, 0.06) * much
		for k in rng.randi_range(3, 5):
			var long := rng.randf_range(0.14, 0.34) * much
			if not line.call(here, way, long, wide):
				break
			here += way * long
			if k > 0 and rng.randf() < 0.45: # and a small crack leaves the big crack
				line.call(here, way.rotated(normal, rng.randf_range(0.5, 1.0) * [-1.0, 1.0][rng.randi() % 2]), long * 0.8, wide * 0.6)
			way = way.rotated(normal, rng.randf_range(-0.65, 0.65))
			wide *= 0.75
	if much > 0.75 and all.size() > 9: # the floor's slabs lean outwards around a dent
		for k in 5:
			var a := k * TAU / 5 + rng.randf() * 0.5
			all.append([facing(normal, side, a) * Transform3D(Basis(), Vector3(0.07, 0.014 + k * 0.001, 0)), Vector3(rng.randf_range(0.18, 0.27) * much, 0.012, rng.randf_range(0.15, 0.23) * much), dark])
		many = rng.randi_range(9, 12)
		for k in many:
			var out := facing(normal, side, (k + rng.randf_range(-0.3, 0.3)) * TAU / many)
			var size := Vector3(rng.randf_range(0.1, 0.2), rng.randf_range(0.04, 0.07), rng.randf_range(0.09, 0.22)) * much
			all.append([out * Transform3D(Basis(Vector3.BACK, rng.randf_range(0.18, 0.7)), Vector3(rng.randf_range(0.22, 0.34) * much, size.x * 0.16, 0)), size, shades[rng.randi() % 4]])
			if k % 3 == 0:
				all.append([out * Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * 3), Vector3(rng.randf_range(0.55, 1.1) * much, 0.03, 0)), Vector3.ONE * rng.randf_range(0.04, 0.1), shades[rng.randi() % 4]])
	if not all:
		return
	var root := Node3D.new()
	arena.level.add_child(root)
	root.global_position = at
	Arena.batch(root, all)
	dents.append(root)
	dents = dents.filter(is_instance_valid)
	while dents.size() > DENTS:
		dents.pop_front().queue_free()

# Lying on the surface, with x that way round.
func facing(normal: Vector3, side: Vector3, a: float) -> Transform3D:
	var out := side.rotated(normal, a)
	return Transform3D(Basis(out, normal, out.cross(normal)), Vector3.ZERO)

func raise_dust(at: Vector3, normal: Vector3, much: float) -> void:
	var side := normal.cross(Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.UP).normalized()
	var big := clampf(at.distance_to(me.camera.global_position) / 5, 0.35, 1.0)
	for i in 8:
		var out := side.rotated(normal, i * TAU / 8)
		var dust = arena.burst(at + normal * 0.1 + out * 0.5, Color("5a5249").darkened(randf() * 0.4), int(12 * much) + 2, 0.2 * big) # the dust starts around the player, not in the player's face
		dust.life = 0.8
		dust.direction = out + normal * 0.13
		dust.spread = 14
		dust.slowest = 4
		dust.fastest = 15 * much
		dust.damping = 30
		dust.gravity = 0.6
		dust.smallest = 0.3
		dust.shrinks = true
	var chips = arena.burst(at + normal * 0.1, Color("2a2723"), int(26 * much), 0.1 * big)
	chips.direction = normal
	chips.spread = 65
	chips.slowest = 2
	chips.fastest = 8
	chips.smallest = 0.3

# On your feet, or somewhere else has you.
func ends() -> void:
	if how == "":
		return
	how = ""
	clears = false
	by = -1
	anchor = Vector3.INF
	goals.clear()
	me.holds.end("lifted")
	if me.edge.how == "":
		me.collision_mask = me.MEETS
	me.edge.flung_for = 0.0
	me.edge.left_at = me.velocity

# For holds.gd: something stronger wants you. You fall on.
func let_go() -> void:
	if how == "lifted" and arena.coop and by >= 0:
		arena.coop.net.tell("shook", [by])
	if how:
		how = "leaps"
		t = 0.0
		fell = 0.0

func says() -> String:
	if how != "lifted" or by < 0:
		return ""
	return "%s has you" % arena.coop.name_of(by)

func more() -> Array:
	return ["kick about to get loose"] if how == "lifted" and struggles <= 0 and t > 1.2 else []

# --- The edge ---

# The nearest edge you could get a hand on from out there: {e, stand, gap}, or nothing.
func rim(most: float) -> Dictionary:
	var at := me.position
	var from: Vector2i = Arena.cell_at(at)
	var n := ceili(most / Arena.CELL)
	var all := []
	for no: int in [0, 1, -1] if arena.rig else [0]:
		for x in range(-n, n + 1):
			for y in range(-n, n + 1):
				var c := from + Vector2i(x, y)
				if not me.edge.stands(c, no):
					continue
				for w: Vector2i in Arena.Floors.WAYS:
					if arena.map.get(c + w, " ") != " " or no and me.edge.stands(c + w, no):
						continue
					var out := Vector3(w.x, 0, w.y)
					var along := out.cross(Vector3.UP)
					var brink: Vector3 = arena.cell_center(c.x, c.y) + out * Arena.CELL / 2 + Vector3.UP * (level.position.y + no * Arena.Rig.HIGH)
					brink += along * clampf((at - brink).dot(along), -0.75, 0.75)
					var gap := (at - brink) * FLAT
					if gap.dot(out) > -0.2 and gap.length() < most:
						all.append([gap.length() + absf(at.y - brink.y) * 0.3 * float(no != 0), brink, out, gap.dot(out)])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for a: Array in all.slice(0, 3):
		var stand: Vector3 = a[1] - a[2] * 0.5
		var e: Dictionary = me.edge.find(stand, a[2])
		if e:
			return {e = e, stand = stand, gap = a[3]}
	return {}

# The player's hand slams onto the stone as the player goes past the edge. crossing: on the way out, or else on the way down.
func catches(crossing: bool) -> bool:
	if not crossing and me.velocity.y > 1.0:
		return false
	var r := rim(ARMS + 0.6 if crossing else ARMS)
	if not r:
		return false
	var top: float = r.e.foot.y + r.e.high
	var high: float = me.position.y + me.EYES - top
	if high > (3.6 if crossing else 2.1) or high < -1.0:
		return false
	take_edge(r)
	return true

func take_edge(r: Dictionary) -> void:
	var speed := me.velocity
	var seen: Vector3 = me.camera.global_position
	ends()
	me.position.y = r.stand.y # where friends look for the player
	if me.edge.goes(r.e, "thrown"):
		me.edge.from = seen
		me.edge.eyes = seen
		me.edge.eyes_was = seen
		me.edge.swing.speed += speed.limit_length(9) * FLAT * 0.12
	else:
		me.position = r.stand + Vector3.UP * 0.05
		me.velocity = Vector3.ZERO

# Past the whole edge.
func goes_down() -> void:
	if me.wings.flew: # a flight on wings can end a long way out, and nothing puts the player back on the roof
		me.wings.falls_off()
		return
	var r := rim(9.0)
	if not r:
		var there: Array = me.edge.nearest()
		if not there:
			put_back()
			return
		r = {stand = there[0], e = there[1]}
	take_edge(r)
	if me.edge.how:
		me.edge.eyes = me.edge.from
		me.edge.lets_go()

# The player goes over with a hand round an enemy's throat: the enemy doesn't let go of the player either. The enemy is on the player's leg then, and when the player's hand
# comes off the stone the enemy falls with the player.
func throat_you_had() -> Node3D:
	if not me.holds.has("throat") or not me.holds.free_for("edge"):
		return null
	var e: Node3D = me.holds.on.throat.captive
	me.holds.on.throat.let_go(false)
	return e

func takes_along(e: Node3D) -> void:
	if not e or not is_instance_valid(e) or e.boss or not me.edge.Tread.can(e, me.edge) or not me.edge.below.is_empty():
		return
	var w = me.edge.Tread.new(me.edge, e, 0.0, false)
	w.turn_to("clings")
	me.edge.below.append(w)
	arena.play("tip_cry", null, e.throat)

# --- You have a friend in your gun ---

# The friend the player points the gun at, or -1. Easier if the friend is in the air: this may be the last chance the friend has.
func aimed_friend() -> int:
	if not arena.coop or me.weapon().id != "gravity" or me.weapon().has("away") or how == "lifted":
		return -1
	var from := eyes()
	var dir: Vector3 = me.aim_way()
	var best := -1
	var least := 1.0
	var hit: Dictionary = arena.ray(from, from + dir * REACH, Arena.WORLD | Arena.ENEMY)
	var first: float = from.distance_to(hit.position) if hit and hit.collider.collision_layer & Arena.WORLD == 0 else INF # the player points at an enemy
	for id: int in arena.coop.mates:
		var m: Node3D = arena.coop.mates[id]
		if not m.visible or not m.stands() or not m.body.visible or arena.coop.net.silent(id):
			continue
		var to: Vector3 = m.parts[11].global_position - from
		var far := to.dot(dir)
		var lost: bool = m.hanging or m.aloft and not over_roof(to + from) # then this may be the last chance the friend has
		var room := 0.5 + far * 0.025 if not lost else 1.5 + far * 0.08
		var aside := (to - dir * far).length()
		var off := aside / room
		if id == threw and clock - threw_at < 1.2 and not lost: # what the player shoots at now is what the friend is flying into
			continue
		if far < 0.8 or far > REACH or off >= least or not lost and first < far or arena.ray(from + dir * minf(2.2, far / 2) if lost else from, from + to, Arena.WORLD): # over the parapet, you lean
			continue
		if not lost and arena.near(from + dir * far / 2, far / 2 + 1).any(func(e: Node3D) -> bool: # an enemy is nearer to the player and to the line of aim: the player means the enemy
			var there: Vector3 = e.middle() - from
			return there.dot(dir) > 0.5 and there.dot(dir) < far + 0.3 and e != me.leech and (there - dir * there.dot(dir)).length() < maxf(aside, 0.3)):
			continue
		best = id
		least = off
	return best

func picks_up(id: int) -> void:
	holding = id
	held_for = 0.0
	seen = false
	ropes[arena.coop.net.me] = id
	arena.coop.net.tell("lift", [id])
	arena.only_here(arena.burst.bind(arena.coop.mates[id].parts[11].global_position, Color(GLOW), 40)) # on the friend's screen the burst would be right before the friend's eyes
	me.arms.speed.z += 1.0

func gives_up(tell := true) -> void:
	if holding < 0:
		return
	holding = -1
	if arena.coop:
		ropes.erase(arena.coop.net.me)
		if tell:
			arena.coop.net.tell("lift", [-1])

# Every step, for the friend the player has: whether the player still has the friend.
func keep(delta: float) -> void:
	if not arena.coop:
		ropes.clear()
		holding = -1
		return
	if holding < 0:
		return
	held_for += delta
	var m: Variant = arena.coop.mates.get(holding)
	if m == null or not m.visible or not m.stands() or me.weapon().id != "gravity" or me.weapon().has("away") or me.down or arena.over or me.fall.helpless() or me.hands_full() or how in ["lifted", "flies"] or me.edge.how or arena.coop.busy:
		gives_up()
		return
	seen = seen or m.aloft == 1
	if seen and m.aloft != 1 or not seen and held_for > 1.2: # the friend got away
		gives_up()
		return
	me.arms.speed += Vector3(randfn(0, 0.1), randfn(0, 0.14), 0) # a friend weighs something

# The player throws the friend where the player aims.
func throws() -> void:
	var to := target(eyes(), me.aim_way())
	arena.coop.net.tell("throw", [holding, to[0], to[1], eyes()])
	threw = holding
	threw_at = clock
	gives_up(false)
	arena.hud.learn.call("threw")
	me.rattle(0.6)
	me.body.speed.z += 1.6

# Where the throw goes: [the place, whether there's something there]. Aimed at a crowd the friend goes through the whole crowd and comes down at the end.
func target(from: Vector3, dir: Vector3) -> Array:
	var hit: Dictionary = arena.ray(from, from + dir * FAR, LOOSE)
	var wall: float = from.distance_to(hit.position) if hit else FAR
	var last := 0.0
	var crowd: Array = []
	for e in arena.near(from + dir * FAR / 2, FAR / 2 + 2):
		if e.boss or e.kind == "crow" or e.rising > 0 or e.parts or e == me.leech:
			continue
		var to: Vector3 = e.middle() - from
		var far := to.dot(dir)
		if far > 2.0 and far < wall + 0.8 and (to - dir * far).length() < 0.6 + far * 0.03:
			crowd.append([far, e.position])
	crowd.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var there := Vector3.INF
	for c: Array in crowd:
		if there != Vector3.INF and c[0] > last + 5.0:
			break
		last = c[0]
		there = c[1]
	if there != Vector3.INF:
		var on := there + (dir * FLAT).normalized() * 0.9
		return [(on if over_roof(on) else there) + Vector3.UP * 0.95, true]
	if not hit:
		return [from + dir * FAR, false]
	if arena.ways.is_low_edge(hit.position + dir * 0.1) and hit.normal.y < 0.6: # the player means over the edge
		return [hit.position + (dir * FLAT).normalized() * 6 + Vector3.UP, false]
	return [hit.position + (Vector3.UP * 0.95 if hit.normal.y > 0.6 else hit.normal * 0.55), true]

# You yourself, from there. For the console.
func sent(from: Vector3, dir: Vector3) -> void:
	var to := target(from, dir)
	thrown([to[0]], to[1], from)

# From the others (coop.gd).
func hear(from: int, what: String, v: Array) -> void:
	arena = me.arena
	var line = arena.coop
	match what:
		"breaks":
			breaks(v[0], v[1].normalized(), clampf(v[2], 0.1, 1.4), v[3])
		"lift":
			if v[0] < 0:
				if ropes.get(from, -1) == line.net.me and by == from:
					dropped()
				ropes.erase(from)
				return
			for who: int in ropes.keys(): # nobody hangs on two ropes
				if ropes[who] == v[0]:
					ropes.erase(who)
			ropes[from] = v[0]
			if v[0] == holding: # the other player took the friend from this player
				gives_up(false)
			if v[0] == line.net.me and not lifted(from):
				line.net.tell("shook", [from])
				ropes.erase(from)
		"throw":
			ropes.erase(from)
			if v[0] == line.net.me and by == from and how == "lifted":
				if v[1].distance_to(me.position) < 80 and v[3].distance_to(me.position) < 60:
					thrown([v[1]], v[2], v[3])
				else:
					dropped()
		"shook":
			ropes.erase(v[0])
			if v[0] == line.net.me and holding == from:
				gives_up(false)
				arena.play("cord_snap", me.position + Vector3.UP)

# --- What you see ---

# On the paper tag (grabs.gd), the first few times.
func tag() -> String:
	if me.weapon().id != "gravity" or me.weapon().has("away") or me.weapon().ammo == 0 and holding < 0 or me.reloading > 0:
		return ""
	arena = me.arena
	var hud = arena.hud
	if holding >= 0:
		return "[CLICK] Throw your friend" if hud.learnt("threw") < 6 else ""
	if hud.learnt("threw") < 4:
		var id := aimed_friend()
		if id >= 0:
			return "[CLICK] Pick up and throw %s" % arena.coop.name_of(id)
	if me.is_on_floor() and me.fall.how == "" and hud.learnt("kicked_off") < 3 and off_what():
		return "[CLICK] Kick yourself off"
	return ""

# Before anything else on that tag: the player only sees the floor, so nothing else would say that the kick goes over the edge.
func risk() -> String:
	if me.weapon().id != "gravity" or me.weapon().has("away") or me.weapon().ammo == 0 or me.reloading > 0 or not me.is_on_floor() or me.camera.rotation.x > -0.3:
		return ""
	var off := off_what()
	return "[CLICK] Kick yourself over the edge" if off and not over_roof(down_at(off_like(off))) else ""

# After your head and your gun have moved.
func pose(delta: float) -> void:
	var to := Vector3.ZERO
	var much: float = arena.hud.movement.value
	if how == "" and me.fall.how != "lands" or me.camera.rotation.x < looked - 0.004: # the turn is over, or the player wants to look down
		turned = 1.0
	if turned < 1:
		var before := smoothstep(0, 1, turned)
		turned = minf(turned + delta / RISES, 1)
		var now := (smoothstep(0, 1, turned) - before) / maxf(1 - before, 0.001)
		me.rotate_y(turn_left * now)
		turn_left -= turn_left * now
		if me.camera.rotation.x < looks_up:
			me.camera.rotation.x = lerpf(me.camera.rotation.x, looks_up, now)
	looked = me.camera.rotation.x if turned < 1 else -INF
	if how:
		var mine := me.basis.inverse() * me.velocity
		match how:
			"lifted": to = Vector3(sin(t * 0.8) * 0.06 + mine.z * 0.012 - 0.12 - 0.36 * works * smoothstep(0, 0.3, t), 0, sin(t * 0.63 + 1) * 0.15 - mine.x * 0.018) # down at your boots, kicking
			"flies": to = Vector3(0.1 * -signf(mine.z), 0, clampf(-(me.basis.inverse() * pushed).x * 0.03, -0.3, 0.3))
			"leaps": to = Vector3(clampf(mine.y * 0.012, -0.12, 0.14), 0, clampf(-mine.x * 0.016, -0.2, 0.2))
	tilt = tilt.lerp(to, 1 - exp(-7 * delta))
	if tilt.length() > 0.001:
		me.head.rotation.x = clampf(me.head.rotation.x + tilt.x * much, -1.5 - me.camera.rotation.x, 1.5 - me.camera.rotation.x)
		me.head.rotation.z += tilt.z * much
	if how in ["flies", "leaps"]:
		me.camera.fov += clampf(me.velocity.length() - 7, 0, 20) * 0.75 * much * smoothstep(0, 0.12, t)

# Your hips, for limbs.gd. base: your feet at this moment.
func hips(base: Vector3) -> Vector3:
	var head: Vector3 = base + Vector3.UP * me.EYES
	match how:
		"flies": return head + way * 0.4 + Vector3.DOWN * 0.64
		"lifted": return head + me.basis.z * 0.17 + Vector3.DOWN * 0.72 - me.velocity.limit_length(6) * 0.02
	return head + me.basis.z * 0.16 + Vector3.DOWN * 0.66

# How far the player's hips lean back, and with the hips the rest of the body.
func leans() -> float:
	return 0.85 * way.dot(-Basis(Vector3.UP, me.limbs.facing).z) if how == "flies" else 0.0

# On one knee: the other foot flat beside your fist.
func kneels(feet: Array[Dictionary], delta: float) -> void:
	for i in 2:
		var f := feet[i]
		f.was = f.at
		var to: Vector3 = me.position + me.basis * (Vector3(0.17, 0.02, 0.46) if i == 0 else Vector3(-0.2, 0, -0.2))
		f.at = f.at.lerp(to, 1 - exp(-delta * 22)) if f.at.distance_to(to) < 3 else to
		f.from = f.at - me.position
		f.down = false
		f.t = 0.0
		f.tip = lerpf(f.tip, -0.9 if i == 0 else 0.0, 1 - exp(-delta * 20))
		f.yaw = me.rotation.y

# And your legs: out before you, or tucked in and then reaching for the floor, or kicking.
func dangle(feet: Array[Dictionary], delta: float) -> void:
	var on := hips(me.position)
	var turn := Basis(Vector3.UP, me.limbs.facing)
	for i in 2:
		var f := feet[i]
		var one := 1.0 - i * 2
		var to := Vector3.ZERO
		var tip := -0.5
		var yaw: float = me.limbs.facing - one * 0.1
		match how:
			"flies":
				var aside := way.cross(Vector3.UP).normalized()
				to = way * (0.8 - 0.12 * i) + aside * one * 0.12 + Vector3.UP * (0.2 - 0.16 * i)
				tip = 1.15
				yaw = atan2(-way.x, -way.z)
			"lifted":
				var kicking := sin(t * (4.0 + 7.0 * works) + i * PI)
				var wild := smoothstep(0, 0.65, works) # out in front of the player, where the player sees the boots
				to = turn * Vector3(one * 0.13, lerpf(-0.76, -0.2, wild) + 0.16 * absf(kicking), kicking * lerpf(0.14, 0.34, wild) - lerpf(0.1, 0.66, wild)) - me.velocity.limit_length(8) * 0.03
				tip = -0.3 + 0.6 * kicking
			"leaps":
				var down := clampf(-me.velocity.y / 9, -1, 1)
				to = turn * (Vector3(one * 0.12, -0.7 + 0.1 * i, 0.22 + 0.1 * i).lerp(Vector3(one * 0.1, -0.5 - 0.08 * i, -0.12), smoothstep(-0.9, 0.1, down)).lerp(Vector3(one * 0.1, -0.68 + 0.1 * i, -0.42 + 0.12 * i), smoothstep(0.1, 0.8, down)))
				tip = lerpf(-0.6, 0.7, smoothstep(-0.2, 0.7, down))
		var was: Vector3 = (f.at - me.position if f.down else f.from) - (on - me.position) # as the player's hips see the foot, or the feet would be left behind
		f.from = was.lerp(to, 1 - exp(-delta * 13)) if was.length() < 2 else to
		f.was = f.at
		f.at = on + f.from
		if (f.was - f.at).length() > 3:
			f.was = f.at
		f.from = f.at - me.position
		f.down = false
		f.t = 1.0
		f.tip = lerpf(f.tip, tip, 1 - exp(-delta * 12))
		f.yaw = lerp_angle(f.yaw, yaw, 1 - exp(-delta * 12))

# Every frame: the ropes of light between a gun and the player who hangs on the rope, on this screen and the friends'. The ropes run to a coil round the chest.
func show(delta: float) -> void:
	clock += delta
	if how == "lifted":
		if not is_instance_valid(field_sound):
			field_sound = me.arena.sounds.play_on("lift_field")
		if is_instance_valid(field_sound):
			var wear := smoothstep(WEARS, HOLDS, t)
			field_sound.pitch_scale = 0.95 + struggles * 0.58 + wear * 0.18
			if by < 0:
				field_sound.volume_db = Arena.Sfx.LEVELS.lift_field + 3 * struggles - (16 * wear if sin(t * 47) < wear - 0.5 else 0)
	elif is_instance_valid(field_sound):
		me.arena.hush(field_sound)
		field_sound = null
	for who: int in beams.keys():
		if not ropes.has(who):
			for link: Node3D in beams[who]:
				link.queue_free()
			beams.erase(who)
			glows[who].queue_free()
			glows.erase(who)
			since.erase(who)
	if not ropes or not me.arena.coop:
		return
	for who: int in ropes.keys():
		var from: Variant = end_of(who, true)
		var to: Variant = end_of(ropes[who], false)
		if from == null or to == null or from.distance_to(to) > 40: # a player on the rope is gone
			ropes.erase(who)
			continue
		var yours: bool = ropes[who] == me.arena.coop.net.me # not before your eyes
		if not beams.has(who):
			beams[who] = []
			since[who] = 0.0
			for k in LINKS * 2 + COILS * 2:
				var core := k >= LINKS and k < LINKS * 2
				var link := Arena.mesh_box(Vector3(0.013, 0.013, 1) if core else Vector3(0.022, 0.022, 1), Arena.glow(Color("f2e4ff") if core else Color(GLOW), 3.5 if core else 2.2))
				link.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				me.arena.game.add_child(link)
				beams[who].append(link)
			glows[who] = Arena.lamp_of(Color(GLOW), 4.5)
			me.arena.game.add_child(glows[who])
		since[who] += delta
		var worn := smoothstep(WEARS, HOLDS, since[who])
		var there := randf() > worn * 0.75 # the light goes out now and then, more and more
		if yours and is_instance_valid(field_sound):
			field_sound.volume_db = Arena.Sfx.LEVELS.lift_field + 3 * struggles - (0.0 if there else 16.0)
		elif not yours:
			me.arena.sounds.engine(glows[who], "lift_field", 0.95 + worn * 0.18, 0.0 if there else -16.0, to)
		glows[who].global_position = to + Vector3.DOWN * 1.1
		glows[who].light_energy = (2.6 + sin(clock * 19) * 0.5) * float(there) * lerpf(1, 0.5, worn) * (1.0 if not yours else 0.5)
		var along: Vector3 = (to - from).normalized()
		var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := side.cross(along)
		var ends_at: Vector3 = to - along * 0.3
		for strand in 2:
			var was: Vector3 = from
			for k in LINKS:
				var u := (k + 1.0) / LINKS
				var wide := sin(u * PI) * (0.12 if strand == 0 else 0.07) * (1 + worn)
				var a := k * 1.9 + clock * (21 if strand == 0 else -17) + strand * 2.0
				var next: Vector3 = from.lerp(ends_at, u) + (side * sin(a) + up * cos(a * 1.3)) * wide
				var link: Node3D = beams[who][strand * LINKS + k]
				Arena.stretch_out(link, was, next)
				link.visible = link.visible and there
				link.scale *= Vector3(1 - worn * 0.6, 1 - worn * 0.6, 1) * (Vector3(0.5, 0.5, 1) if yours else Vector3.ONE)
				was = next
		for ring in 2: # round the hanging player's chest, loose, one over the other
			for k in COILS:
				var at: Array = [k, k + 1].map(func(n: int) -> Vector3:
					var a := n * TAU / COILS + clock * (2.6 if ring else -3.4)
					return to + Vector3(sin(a) * 0.33, (ring - 0.5) * 0.24 + sin(a * 2 + clock * 7 + ring) * 0.05, cos(a) * 0.27))
				var link: Node3D = beams[who][LINKS * 2 + ring * COILS + k]
				Arena.stretch_out(link, at[0], at[1])
				link.visible = there
				if yours: # the coil is right under the player's chin
					link.scale *= Vector3(0.4, 0.4, 1)
		if randf() < delta * 14:
			me.arena.only_here(func() -> void:
				var spark = me.arena.burst(to + Vector3(randfn(0, 0.2), randfn(0, 0.3), randfn(0, 0.2)) + Vector3.DOWN * 0.9 * float(yours), Color(GLOW), 3, 0.05 if not yours else 0.02)
				spark.fastest = 2.0
				spark.gravity = 0.4)

func end_of(who: int, gun: bool) -> Variant:
	if who == me.arena.coop.net.me:
		return me.flash_mesh.global_position if gun else me.camera.global_position + Vector3.DOWN * 0.58 - me.basis.z * 0.1
	var m: Variant = me.arena.coop.mates.get(who)
	if m == null or not m.visible:
		return null
	return m.muzzle.global_position if gun else m.parts[11].global_position
