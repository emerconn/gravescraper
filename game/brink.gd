extends RefCounted
# A zombie that was pushed at an edge and doesn't go over the edge at once: the zombie is thrown up on the parapet, the heels are on the outer rim, the
# arms go round and the zombie looks at the player. A zombie that runs into an edge alone (headlong.gd) folds over the parapet instead, on the belly, and kicks
# at the air with the head hanging out over the street. Another push, a shot or a bump from another body, and the zombie is gone. Left
# alone, one zombie in three finds the feet again and jumps back at the player, or right on top of the player, and the rest go. And pushing the zombie isn't safe
# either: now and then the zombie gets hold of the player's arm, and the player stands there with the zombie hanging on the arm over the street. Every small push does this
# (`stagger` in enemy.gd calls `takes`): the butt of your gun, a dodge, a friend, another zombie, or a brute in a rage.
# What throws bodies about (shotguns, the gravity gun) goes by none of this file's rules: shotguns and the gravity gun are the other way off the roof.
# enemy.gd calls `step` instead of the enemy's own step, through `upset`. Friends see the state in the zombie's pose, and the player who pushes the zombie has the zombie from then on.

const Arena := preload("res://game/arena.gd")
const Ragdoll := preload("res://game/ragdoll.gd")
const WHO := ["walker", "runner", "spitter", "host", "summoner", "necromancer", "floater"] # a brute has another way of falling off
const NEAR := 1.4 # metres from the zombie to the edge
const LAMP := 0.8 # metres the zombie keeps from a lamp on the parapet
const HOP := 0.3 # seconds until the zombie's heels are on the parapet
const HANGS := [1.35, 2.3] # and how long the zombie sways there
const SAVES := 0.33 # how many of the zombies the player leaves alone catch the parapet again
const DEAF := 0.16 # seconds after the zombie got there in which a hit is still part of the hit that sent the zombie
const BACK := 0.4 # seconds to come down on your side again
const HEAVE := 0.55 # and if the zombie has to come up first
const NEXT := 2.4 # metres from where the zombie would land to the player, and the zombie jumps right at the player
const LANDS_ON := {hurts = 8, push = 8.5, room = 1.5} # what the landing does. room: metres behind the player, or the zombie comes down beside the player
const CATCHES := {least = 0.22, grows = 0.02, runner = 0.15, most = 0.55, rest = 12.0} # how often the zombie gets the player's arm. rest: seconds until the next zombie may
const HANGS_ON := 4.6 # seconds until the zombie has climbed up the arm
const NEAREST := 0.72 # metres from the player's middle to the zombie's. Any nearer and the player would see the zombie from inside
const BUMPS := 1.15 # how close a body has to get to bump into the zombie
const TIPPED := 1.05 # radians. From there on the zombie is a body in the air
const HIPS_AT := 0.69 # metres over the feet, which is what the zombie lies on
const BLIND := 0.4 # seconds in which nothing holds the zombie back once the zombie goes, or the zombie would catch on the wall

var arena: Node3D
var who: CharacterBody3D
var out := Vector3.ZERO # over the edge
var rim := Vector3.ZERO # where the zombie's heels are
var inside := Vector3.ZERO # and where the zombie comes down after getting back
var from := Vector3.ZERO
var over := 0.0 # how high the zombie has to go to get there
var back := 1.0 # 1 if the zombie went backwards, -1 if the zombie ran into the parapet and hangs over the parapet on the belly
var there := Vector3.ZERO # where the zombie is while swaying: the feet, or where the feet would be if the zombie stood up in the air
var turned := 0.0
var mood := "hops"
var t := 0.0
var clock := randf() * 9
var time := randf_range(HANGS[0], HANGS[1])
var saves := randf() < SAVES
var tilt := 0.0 # how far the zombie leans out, in radians
var spin := 0.0 # and how fast the lean grows once the zombie goes
var speed := 1.6 # metres a second away from the building
var next_grit := 0.0
var yours := false # the player had something to do with the fall, so the fall is paid
var known := false # you've learnt from this one
var on_you := false # the zombie comes down on top of the player
var beside := Vector3.ZERO # or right next to you, that way
var struck := false # the zombie is there
var hangs_on: Sleeve
var shoved := false # hard, and by the player, so the player goes along with the push

# The edge the zombie would go over if the zombie were pushed that way, or nothing: {out, rim, inside, high, pane, over}. over: where the belly
# would lie on the edge.
static func edge(e: CharacterBody3D, way: Vector3, near := NEAR, at := e.position) -> Dictionary:
	var a: Node3D = e.arena
	var flat := (way * Vector3(1, 0, 1)).normalized()
	var ground: float = a.level.position.y
	var c := Vector2i(floori(at.x / Arena.CELL), floori(at.z / Arena.CELL))
	var level := 0
	if a.rig:
		level = roundi((at.y - ground) / a.rig.HIGH)
	if absf(at.y - ground - level * Arena.Rig.HIGH) > 0.5 or not stands(a, c, level):
		return {}
	var best := {}
	var most := 0.5
	for side: Vector2i in Arena.Floors.WAYS:
		var off := Vector3(side.x, 0, side.y)
		var middle: Vector3 = a.cell_center(c.x, c.y) + off * Arena.CELL / 2
		var far := (middle - at).dot(off)
		if flat.dot(off) < most or far > near or stands(a, c + side, level) or level == 0 and a.map.get(c + side, " ") != " " or a.rig and is_way_on(a, c, side, level):
			continue
		var found := look_at_edge(a, at + off * far, off, level)
		if found:
			found.merge({out = off, inside = at + off * (far - 0.85)})
			best = found
			most = flat.dot(off)
	return best

# The same for a zombie on the way there, up to so many metres off.
static func ahead(e: CharacterBody3D, way: Vector3, far: float) -> Dictionary:
	for k in int(far / 0.4):
		var at: Vector3 = e.position + way * 0.4 * (k + 1)
		if e.arena.map.get(Vector2i(floori(at.x / Arena.CELL), floori(at.z / Arena.CELL)), " ") == " ":
			return edge(e, way, 2.0, at - way * 0.4)
	return {}

static func stands(a: Node3D, c: Vector2i, level: int) -> bool:
	return a.map.get(c, " ") not in " #c" if level == 0 else a.rig and Vector3i(c.x, level, c.y) in a.rig.rig.decks

# A ramp leaves there, or another one arrives, so there's no edge.
static func is_way_on(a: Node3D, c: Vector2i, side: Vector2i, level: int) -> bool:
	return level == 0 and [c, side] in a.rig.rig.gates or level != 0 and a.rig.rig.ramps.any(func(r: Dictionary) -> bool:
		return r.top == c and r.way == side and r.level == level or r.top + r.way * (a.rig.LONG + 1) == c and r.way == -side and r.level - 1 == level)

# What stands there: a parapet, a kerb with a railing, a window or nothing at all. foot: where the floor ends.
static func look_at_edge(a: Node3D, foot: Vector3, off: Vector3, level: int) -> Dictionary:
	var along := off.cross(Vector3.UP)
	var post: float = a.builder.post_by(foot, off) if level == 0 else 99.0
	if absf(post) < LAMP:
		foot -= along * (LAMP - absf(post)) * (signf(post) if post else 1.0)
	var rim := foot + off * (Arena.PARAPET_W - 0.08 if level == 0 else 0.0)
	var top: Dictionary = a.ray(rim + Vector3.UP * 2.1, rim + Vector3.DOWN * 0.4, Arena.WORLD)
	var high := clampf(top.position.y - foot.y, 0, 9) if top else 0.0
	if high > Arena.PARAPET_H + 0.2 or a.ray(foot - off * 0.4 + Vector3.UP * 1.7, rim + off * 0.3 + Vector3.UP * 1.7, Arena.WORLD): # a post, or a wall
		return {}
	var pane := -1
	if a.shell and high > Arena.PARAPET_H - 0.2: # only through a window
		var here: Vector3 = a.shell.to_local(rim)
		for p: Dictionary in a.shell.panes:
			if p.out.dot(off) > 0.9 and absf((here - p.at).dot(off)) < 0.6 and absf((here - p.at).dot(off.cross(Vector3.UP))) < p.wide / 2 - 0.3:
				pane = p.i
		if pane < 0:
			return {}
	return {rim = rim + Vector3.UP * high, high = high, pane = pane, over = Vector3(foot.x, foot.y + (maxf(high, 1.1) if high > 0.2 or level != 0 else 0.0), foot.z) + off * (0.3 if level == 0 else 0.0)}

# What zombies do to one another: the player gets no money for that.
static var enemy_pushes := false
static func by_enemies(e: CharacterBody3D, way: Vector3, power: float) -> void:
	if e.arena.rig and absf(e.position.y - e.arena.rig.global_position.y) > 1: # a walkway is so narrow that half of the crowd would go over the side
		return
	enemy_pushes = true
	takes(e, way, power)
	enemy_pushes = false

# A push that isn't hard enough to throw the zombie. Returns whether the push did nothing more.
static func takes(e: CharacterBody3D, way: Vector3, power: float) -> bool:
	notice(e)
	if e.upset:
		e.upset.pushed(way, power)
		return true
	if not can(e) or e.arena.lean.far > e.arena.lean.WALKERS: # on such a slope the zombie slides
		return false
	var found := edge(e, way)
	if found:
		new(e, found)
	return not found.is_empty()

# A friend's zombie, and the zombie hangs there already: from now on the zombie falls for this player.
static func notice(e: CharacterBody3D) -> void:
	if not e.flags & e.arena.Coop.TEETERS:
		return
	e.flags &= ~e.arena.Coop.TEETERS
	if e.upset or not can(e):
		return
	for side: Vector2i in Arena.Floors.WAYS:
		var off := Vector3(side.x, 0, side.y)
		if e.arena.is_roof(e.position - off * 1.5) and not e.arena.is_roof(e.position + off * 0.5):
			var brink: RefCounted = new(e, {out = off, rim = e.position, inside = e.position - off * 1.4 + Vector3.DOWN * (e.position.y - e.ground), high = 1.0, pane = -1,
				over = e.position + Vector3.UP * (HIPS_AT - 0.13) * e.size, lies = off.dot(-e.basis.z) > 0.3})
			brink.mood = "sways"
			brink.t = DEAF + 0.05 # so what the player did to the zombie counts
			return

static func can(e: CharacterBody3D) -> bool:
	return e.kind in WHO and e.health > 0 and not e.clutch and not (e.gear and e.gear.pulled) and not e.crawling and not e.parts and not e.stake and e.rising <= 0 and e.dying <= 0 and e.toppling <= 0 and e.getting_up <= 0 and e.held <= 0 and e.frozen <= 0 \
		and not (e.has_method("floats") and e.floats())

func _init(e: CharacterBody3D, found: Dictionary) -> void:
	who = e
	arena = e.arena
	yours = not enemy_pushes
	if arena.coop: # every player's game has the same dice, or taking the zombie over would throw the dice again
		var dice := RandomNumberGenerator.new()
		dice.seed = hash([e.tag, "edge"])
		time = dice.randf_range(HANGS[0], HANGS[1])
		saves = dice.randf() < SAVES
	out = found.out
	rim = found.rim
	inside = found.inside
	from = e.position
	there = rim
	turned = e.rotation.y
	over = maxf(rim.y - from.y, 1.15 if found.high < 0.6 else 0.0) + 0.22 - (rim.y - from.y) / 2 # there's a railing on a low one
	if found.get("lies", out.dot(-e.basis.z) > 0.3 and found.over.y > from.y + 0.9): # belly first
		back = -1.0
		there = found.over + Vector3.UP * (0.13 - HIPS_AT) * e.size
		over = 0.25
	e.upset = self
	e.reeling = 0
	e.trip = 0
	e.kept = 0
	e.strike = 9.0
	e.velocity = Vector3.ZERO
	e.spared = 1 # the zombie goes over the edge alive
	if e.casting >= 0:
		e.stop_casting()
	if e.gear:
		e.gear.spoil()
	if found.pane >= 0:
		arena.shell.break_pane(found.pane, out)
	arena.play("up_on_wall", from, who.throat)
	stares(rim)

func step(delta: float) -> void:
	t += delta
	clock += delta
	who.velocity = Vector3.ZERO
	who.flinch = move_toward(who.flinch, 0, 0.07)
	who.tighten(delta)
	match mood:
		"hops": hop()
		"sways": sway(delta)
		"tips": tip(delta)
		"arm": on_your_arm()
		"drops":
			if turn_of_mine():
				falls(1.3)
		"lands": land()

# Off the feet and up on the parapet, folded around the blow with everything else trailing behind.
func hop() -> void:
	var u := clampf(t / HOP, 0, 1)
	who.position = from.lerp(there, u) + Vector3.UP * over * 4 * u * (1 - u)
	who.rotation.y = lerp_angle(turned, atan2(out.x, out.z) if back > 0 else atan2(-out.x, -out.z), u)
	if back < 0:
		lie(lerpf(0.5, 1.45, u))
		flail(0.35)
		if u >= 1:
			settles()
		return
	who.body.rotation.x = -0.25 * sin(u * PI)
	who.pieces[who.HIPS].node.position = who.pieces[who.HIPS].node.position.lerp(Vector3(0, 0.66, 0), 0.4)
	who.turn(who.HIPS, 0.15, 0, 0, 0.4)
	who.turn(0, -0.6, 0, 0, 0.45)
	who.turn(1, -0.3, 0, who.tilt, 0.4)
	for k in 2:
		var side := k * 2 - 1.0
		who.turn(3 + k * 2, 1.7, 0, side * 0.5, 0.45)
		who.turn(8 + k * 2, 0.3, 0, 0, 0.4)
		who.turn(2 + k * 2, 0.95, 0, side * 0.12, 0.45)
		who.turn(7 + k * 2, -0.7, 0, 0, 0.4)
	if u >= 1:
		settles()

func settles() -> void:
	mood = "sways"
	t = 0
	spin = 0
	arena.play("rim_heels" if back > 0 else "belly_rim", rim)
	grit(14)

# Face down, turned round the hips.
func lie(pitch: float) -> void:
	var turned_by := Basis(Vector3.RIGHT, -pitch) * Basis(Vector3.BACK, 0.1 * sin(clock * 6.3))
	var hips: Vector3 = Vector3.UP * HIPS_AT * who.size
	who.body.transform = Transform3D(turned_by.scaled(Vector3.ONE * who.size), hips - turned_by * hips)

# Kicking with nothing under the feet, clawing down the outside of the wall, and always one look back at the player.
func flail(speed_of: float) -> void:
	var pelvis: Node3D = who.pieces[who.HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(0, HIPS_AT, 0), 0.4)
	who.turn(who.HIPS, 0.1, 0.12 * sin(clock * 8.1), 0, speed_of)
	who.turn(0, -0.35 + 0.25 * sin(clock * 7.3) + who.jolt.x, 0.35 * sin(clock * 5.7), 0, speed_of)
	var look_back := signf(sin(clock * 1.7))
	who.turn(1, 0.5, look_back * 1.25, who.tilt * 0.4, 0.25)
	for k in 2:
		var side := k * 2 - 1.0
		who.turn(3 + k * 2, 2.35 + 0.7 * sin(clock * 11 + k * 2.6), 0, side * (0.3 + 0.3 * sin(clock * 8 + k)), speed_of)
		who.turn(8 + k * 2, 0.45 + 0.4 * sin(clock * 13 + k * 2), 0, 0, speed_of)
		var kick := sin(clock * 12.5 + k * PI)
		who.turn(2 + k * 2, 0.1 + 0.55 * kick, 0, side * (0.12 + 0.1 * kick), speed_of)
		who.turn(7 + k * 2, -0.65 - 0.55 * cos(clock * 12.5 + k * PI), 0, 0, speed_of)

# A zombie that goes over takes the zombie on the parapet next to the fall along.
static func falls_by(e: CharacterBody3D) -> bool:
	return "mood" in e.upset and e.upset.mood in ["tips", "drops"]

# The wrong way up for a pendulum: the zombie goes out, throws the arms round and comes back a little less each time.
func sway(delta: float) -> void:
	var u := t / time
	var lean := 0.32 + 0.27 * sin(clock * 4.7) + 0.07 * sin(clock * 11.3) + (-0.75 if saves else 0.25) * smoothstep(0.55, 1, u)
	tilt = lerpf(tilt, lean, 0.22)
	if back > 0:
		pose()
	else: # like a plank on a wall, and more and more of the plank is on the wrong side
		who.position = there
		lie(1.3 + tilt * 0.9)
		flail(0.4)
	next_grit -= delta
	if next_grit <= 0:
		next_grit = randf_range(0.18, 0.4)
		grit(5)
		if randf() < 0.4:
			arena.play("rim_pebbles", rim, randf_range(0.84, 1.17))
	if (Engine.get_physics_frames() + who.shift) % 4 == 0 and t > DEAF:
		for e in arena.near(who.position + Vector3.DOWN * (there.y - inside.y), 2.0):
			var off: Vector3 = (e.position - who.position) * Vector3(1, 0, 1)
			if e != who and off.length() < BUMPS + 0.3 * float(e.slams) and e.rising <= 0 and (falls_by(e) if e.upset else e.velocity.length() > 0.6 or e.flow.length() > 0.6 or e.parts):
				arena.play("rim_stagger", who.position + Vector3.UP)
				goes(out, 3)
				return
	if t < time:
		return
	if saves:
		comes_back()
	else:
		goes(out, 0)

func pose() -> void:
	who.position = there + out * 0.02 * sin(clock * 6.1)
	who.rotation.y = lerp_angle(who.rotation.y, atan2(out.x, out.z) + 0.16 * sin(clock * 3.3), 0.3)
	who.body.rotation = Vector3(tilt, 0, 0.07 * sin(clock * 5.9))
	var pelvis: Node3D = who.pieces[who.HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(0.05 * sin(clock * 5.9), 0.6, -0.1 * tilt), 0.35)
	who.turn(who.HIPS, -0.35 * tilt, 0, 0.06 * sin(clock * 5.9), 0.35)
	var chest := Quaternion.from_euler(Vector3(-0.8 * tilt - 0.08 + who.jolt.x, 0.3 * sin(clock * 4.1), 0.16 * sin(clock * 5.3)))
	who.bring(0, chest, 0.35)
	var you: Vector3 = who.pieces[1].home.global_basis.inverse() * (who.eyes_of_prey() - who.pieces[1].node.global_position)
	who.turn(1, clampf(atan2(you.y, Vector2(you.x, you.z).length()), -0.9, 0.7), clampf(atan2(-you.x, -you.z), -1.3, 1.3), who.tilt * 0.4, 0.3)
	for k in 2: # one after the other, right round
		var side := k * 2 - 1.0
		who.bring(3 + k * 2, chest.inverse() * Quaternion.from_euler(Vector3(-clock * 12.5 - k * 2.5, 0, side * (0.75 + 0.25 * sin(clock * 7 + k)))), 0.6)
		who.turn(8 + k * 2, 0.25 + 0.2 * sin(clock * 9 + k), 0, 0, 0.4)
		var lifts := maxf(sin(clock * 4.7 + (0.4 if k else PI)), 0) * smoothstep(0.2, 0.5, tilt) # the leg the zombie isn't standing on
		who.turn(2 + k * 2, 0.42 + 0.5 * tilt + 0.75 * lifts, 0, side * 0.1, 0.35)
		who.turn(7 + k * 2, -0.62 - 0.7 * lifts, 0, 0, 0.35)

# Small stones from under the zombie's heels, falling a long way down.
func grit(many: int) -> void:
	var b = arena.burst(rim + out * 0.06, Color("8a8278"), many, 0.05)
	b.direction = out + Vector3.UP * 0.3
	b.spread = 45
	b.slowest = 0.4
	b.fastest = 1.8
	b.smallest = 0.3
	b.life = 1.3

# --- What you're told ---

const LESSONS := 5 # zombies pushed over, until the player knows
const GRABS := 3 # and how often you're told what to do with one on your arm

static var let_be := -99999 # until then nobody gets your arm, in physics frames

# The player pushed the zombie, by hand. One zombie teaches the player one thing.
static func learnt(e: CharacterBody3D) -> void:
	if e.upset and e.upset.has_method("sway") and not e.upset.known:
		e.upset.known = true
		e.arena.hud.learn.call("shove")

# A zombie stands with the back to an edge, or hangs there already, within the player's reach.
static func prompt(p: CharacterBody3D) -> String:
	if p.arena.hud.learnt("shove") >= LESSONS or p.hands_full() or p.holds.has("throat") or p.holds.has("sleeve") or p.down or p.fall.helpless() or p.weapon().stats.get("mode") == "swing" or p.weapon().has("away"):
		return ""
	var there := ""
	for e in p.blows.in_front("enemies", p.blows.MELEE.reach):
		if e.upset and e.upset.has_method("sway"):
			return "[V] One more push" if e.upset.mood in ["sways", "hops"] else ""
		if there == "" and can(e) and not e.upset and edge(e, e.position - p.position):
			there = "[V] Shove the enemy over the edge"
	return there

# --- What becomes of the zombie ---

func pushed(way: Vector3, power: float) -> void:
	yours = yours or not enemy_pushes
	if mood == "arm":
		drops_off()
	elif mood == "sways" or mood == "hops" and t > HOP * 0.6:
		goes(way, power)
	elif mood == "lands" and not off_again(way, power): # the zombie is nearly down
		ends()
		who.launch(way, maxf(power, 6))

# Any wound will do.
func hit() -> void:
	yours = true
	if mood == "arm":
		drops_off()
	elif mood == "sways" and t > DEAF:
		goes(who.away(), 3.5)
	elif mood == "lands":
		off_again(who.away(), 3.5)

# While the zombie is still over the wall on the way back, a push does the same again.
func off_again(way: Vector3, power: float) -> bool:
	if t > secs() * 0.35:
		return false
	if from.y < rim.y - 0.4:
		drops_off()
	else:
		goes(way, power)
	return true

# The zombie goes. A hard push sends the zombie further out than losing balance does.
func goes(way: Vector3, power: float) -> void:
	mood = "tips"
	t = 0
	speed = 1.5 + clampf(power, 0, 12) * 0.24 * maxf(way.dot(out), 0.3)
	spin = 1.2 + clampf(power, 0, 12) * 0.32
	tilt = maxf(tilt, 0.1)
	arena.play("horror_back", who.mouth(), who.throat * (0.67 if who.kind == "host" else 1.0))
	arena.play("last_heel", rim)
	who.glare(Color("fff0b0"), 1.5)
	grit(18)
	stares(rim)
	shoved = power > 8

func tip(delta: float) -> void:
	spin += 10 * sin(tilt) * delta
	tilt += spin * delta
	var gone := smoothstep(0.2, TIPPED, tilt)
	who.position = there + out * speed * t * 0.5 + Vector3.DOWN * 0.1 * gone
	if back < 0: # head first, and the boots are the last the player sees of the zombie
		lie(1.3 + tilt)
		flail(0.45)
		if tilt > TIPPED and turn_of_mine():
			falls()
		return
	who.body.rotation = Vector3(tilt, 0, 0.1 * sin(clock * 6))
	who.turn(who.HIPS, 0, 0, 0, 0.2)
	who.turn(0, -0.55, 0.2 * sin(clock * 9), 0, 0.3)
	who.turn(1, -0.4, 0, who.tilt, 0.3)
	for k in 2: # the zombie reaches for the player, or for anything
		var side := k * 2 - 1.0
		who.turn(3 + k * 2, 1.55 + 0.4 * sin(clock * 23 + k * 2), 0, side * 0.25, 0.4)
		who.turn(8 + k * 2, 0.15, 0, 0, 0.4)
		who.turn(2 + k * 2, 0.5 + 0.6 * float(k == who.look % 2), 0, side * 0.15, 0.3)
		who.turn(7 + k * 2, -0.3, 0, 0, 0.3)
	if tilt > TIPPED and turn_of_mine():
		falls()

static var busy := -1 # the step in which the last one went limp, which is a lot of work

# One in each step is enough. The next one hangs in the air for that long.
static func turn_of_mine() -> bool:
	if busy == Engine.get_physics_frames():
		return false
	busy = Engine.get_physics_frames()
	return true

func falls(turns := 0.0) -> void:
	var axis := Vector3.UP.cross(out)
	var heel: Vector3 = who.position + Vector3.UP * (HIPS_AT * who.size if back < 0 else turns) # what the zombie turned around
	who.unpaid = not yours
	who.velocity = out * speed
	if shoved:
		arena.player.ledge.looks_after(who)
	who.limp()
	who.thrown = true
	who.resting = 0
	who.met = [who]
	who.impact = who.max_health * 3 / 5 # where there's only a floor below, a storey down, the fall hurts the zombie
	for b: RigidBody3D in who.parts:
		b.linear_velocity = axis.cross(b.position - heel) * minf(spin, 4.0) + out * speed
		b.angular_velocity = axis * minf(spin, 4.0) + Vector3(randfn(0, 0.6), randfn(0, 0.6), randfn(0, 0.6))
	who.speed_before = who.parts[0].linear_velocity
	if who.frozen <= 0:
		who.usual_eyes()

# --- On your arm ---

# The player pushes the zombie, and the zombie gets hold of the player instead. Returns whether the zombie did. Only at a wall the player can be pulled against, and only by an arm
# that has nothing else to do.
func catches(p: CharacterBody3D) -> bool:
	var high := rim.y - p.position.y
	if mood != "sways" or back < 0 or high < 0.7 or high > 1.5 or not p.ledge.able() or not p.holds.free_for("sleeve") or p.weapon().has("away") or (rim - p.position).dot(out) > 2.3 or arena.hud.learnt("shove") < 2 \
		or Engine.get_physics_frames() < let_be or who.armless(3) and who.armless(5) or randf() > minf(CATCHES.least + CATCHES.grows * arena.wave + CATCHES.runner * float(who.kind == "runner"), CATCHES.most):
		return false
	grabs(p)
	return true

# What holds.gd knows of the grip. Whatever the player does to the zombie knocks the zombie off: V, a shot, F, or C, which tears the player loose.
class Sleeve:
	var brink: RefCounted
	var over := false
	func _init(b: RefCounted) -> void:
		brink = b
	func still() -> bool:
		return is_instance_valid(brink.who) and brink.who.upset == brink and brink.mood == "arm"
	func let_go() -> void:
		brink.drops_off()
	func use() -> void:
		brink.drops_off()
	func says() -> String:
		return "[V] Knock the enemy off your arm" if brink.arena.hud.learnt("sleeve") < GRABS else ""

func grabs(p: CharacterBody3D) -> void:
	hangs_on = Sleeve.new(self)
	if not p.holds.take("sleeve", hangs_on):
		hangs_on = null
		return
	p.limbs.hold_on(wrist, "fist")
	mood = "arm"
	t = 0
	yours = true
	known = true
	from = who.position
	p.velocity = out * 3
	p.neck.speed += Vector3(-4.5, 1.0, 2.6)
	p.body.speed += Vector3(-0.8, -1.6, -2.4)
	p.arms.speed += Vector3(-0.8, -1.4, -1.0)
	p.wrist.speed += Vector3(-3, 3, 3)
	p.shake = maxf(p.shake, 0.8)
	arena.play("seam_catch", rim)
	arena.play("mouth_at_wrist", who.mouth(), who.throat)
	who.glare(Color("fff0b0"), 1.6)
	grit(20)

func has_you() -> bool:
	return hangs_on and arena.player.holds.on.get("sleeve") == hangs_on

# How far the zombie has pulled the player out, 0 to 1.
func pulls() -> float:
	return clampf(t / HANGS_ON, 0, 1) + 0.25 * haul()

# The zombie goes up the player's arm hand over hand, with the zombie's whole weight on the arm each time.
func haul() -> float:
	return pow(maxf(sin(t * TAU / 1.15 - 0.9), 0), 2) * smoothstep(0.2, 0.5, t)

# Where your fist is, stretched out over the wall.
func wrist() -> Transform3D:
	var side := out.cross(Vector3.UP)
	var at := rim + out * (0.2 + 0.03 * haul()) + Vector3.UP * (0.16 - 0.1 * haul()) - side * (0.12 + 0.03 * sin(clock * 2.3)) + Vector3.UP * 0.012 * sin(clock * 31)
	return arena.player.limbs.clenched(at, (out * 0.9 + Vector3.DOWN * 0.45).normalized())

func on_your_arm() -> void:
	var p: CharacterBody3D = arena.player
	var stands := inside + out * 0.42 # right up against the wall
	var off := (stands - p.position) * Vector3(1, 0, 1)
	if not has_you() or off.length() > 2.4:
		drops_off()
		return
	p.dragged = (off * 9).limit_length(6) + Vector3.DOWN
	var u := smoothstep(0, 0.32, t)
	var pull := haul()
	var climbs := clampf(t / HANGS_ON, 0, 1)
	var hangs := rim + out * (0.66 - 0.08 * climbs) + Vector3.UP * (lerpf(-1.78, -1.36, climbs) - 0.05 * sin(clock * 5.3) + 0.07 * pull) + out.cross(Vector3.UP) * 0.07 * sin(clock * 1.9)
	who.position = from.lerp(hangs, u) + Vector3.DOWN * 0.18 * sin(u * PI)
	who.rotation.y = lerp_angle(who.rotation.y, atan2(out.x, out.z), 0.3)
	tilt = lerpf(tilt, 0.14 + 0.05 * sin(clock * 3.1), 0.2)
	who.body.rotation = Vector3(tilt, 0, 0.07 * sin(clock * 1.9))
	var pelvis: Node3D = who.pieces[who.HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(0, 0.66, 0), 0.35)
	who.turn(who.HIPS, 0.1, 0.1 * sin(clock * 5), 0, 0.3)
	who.turn(0, 0.05 + 0.12 * pull, 0.12 * sin(clock * 4.1), 0, 0.3)
	var you: Vector3 = who.pieces[1].home.global_basis.inverse() * (p.camera.global_position - who.pieces[1].node.global_position)
	who.turn(1, clampf(atan2(you.y, Vector2(you.x, you.z).length()), -0.9, 0.95), clampf(atan2(-you.x, -you.z), -1.3, 1.3), who.tilt * 0.3, 0.4)
	var fist := wrist()
	for k in 2: # both hands on the player's sleeve, one further up than the other, and the hands change places with each haul
		var up := fposmod(t / 1.15 + k * 0.5, 1.0)
		var grip := fist.origin - fist.basis.z * -0.07 + fist.basis.z * 0.17 * (1 - absf(up * 2 - 1)) + Vector3.UP * 0.05
		if not who.armless(3 + k * 2):
			who.reach(3 + k * 2, who.body.global_transform.affine_inverse() * grip, Vector3(k * 2 - 1, -0.7, -0.2), 0.75)
		var kick := sin(clock * 9.5 + k * PI)
		who.turn(2 + k * 2, 0.45 + 0.6 * kick, 0, (k * 2 - 1) * 0.12, 0.4)
		who.turn(7 + k * 2, -0.75 - 0.45 * cos(clock * 9.5 + k * PI), 0, 0, 0.4)
	if pull > 0.5 and not struck: # the player feels each haul
		struck = true
		p.neck.speed += Vector3(-1.9, 0.5, 0.9)
		p.body.speed += Vector3(-0.3, -1.1, -1.0)
		p.arms.speed += Vector3(randf_range(-0.6, 0.2), -0.7, -0.4)
		p.wrist.speed += Vector3(randf_range(-2, 1), randf_range(-1.5, 1.5), randf_range(-2, 2))
		p.shake = maxf(p.shake, 0.3)
		arena.play("seam_strain" if climbs < 0.5 else "seam_fails", null, 0.85 + 0.26 * climbs, 3 * climbs)
		arena.play("mouth_at_wrist", who.mouth(), who.throat * (0.9 + 0.22 * climbs), 6 * climbs - 2)
		arena.play("ledge_gust", rim, 0.92 + 0.24 * climbs, 4 * climbs)
		grit(8)
	elif pull < 0.1:
		struck = false
	if climbs >= 1:
		lets_loose()
		comes_back()

# The zombie is off the arm, and there's nothing under the zombie.
func drops_off() -> void:
	lets_loose()
	if mood == "drops" or not is_instance_valid(who):
		return
	arena.hud.learn.call("sleeve")
	mood = "drops"
	speed = 1.5
	spin = 0.7
	arena.play("sleeve_free")
	arena.play("horror_back", who.mouth(), who.throat * 1.1)
	arena.player.neck.speed += Vector3(2.4, -0.5, -1.2)
	arena.player.body.speed += Vector3(0.3, 0.7, 1.4)
	shoved = true

func lets_loose() -> void:
	struck = false
	var p: CharacterBody3D = arena.player
	if hangs_on:
		hangs_on.over = true
		if p.holds.on.get("sleeve") == hangs_on:
			p.holds.end("sleeve")
		hangs_on = null # the brink and the sleeve hold on to each other
		p.limbs.lets_go()
		let_be = Engine.get_physics_frames() + int(CATCHES.rest * 60)

# --- Back at you ---

# The zombie got back, and isn't slow. If the player still stands there, the zombie comes down on the player.
func comes_back() -> void:
	mood = "lands"
	t = 0
	struck = false
	from = who.position
	tilt = who.body.rotation.x if back > 0 else 0.0
	var p: CharacterBody3D = arena.player
	var off := (p.position - inside) * Vector3(1, 0, 1)
	on_you = off.length() < NEXT and absf(p.position.y - inside.y) < 0.5 and not arena.over and not p.down and not p.fall.helpless() and p.suit == null and not (arena.coop and arena.coop.busy)
	beside = Vector3.ZERO
	if on_you and not has_room(p.position - out * 0.3, -out, LANDS_ON.room): # the player can't go anywhere, so the zombie comes down next to the player
		on_you = false
		for side: Vector3 in [p.basis.x, -p.basis.x, out.cross(Vector3.UP), -out.cross(Vector3.UP)]:
			if has_room(p.position, side, 1.3):
				beside = p.position + side
				break
	arena.play("rim_leap", who.mouth(), who.throat)

func has_room(at: Vector3, way: Vector3, far: float) -> bool:
	return arena.is_roof(at + way * far) and arena.ray(at + Vector3.UP * 0.7, at + Vector3.UP * 0.7 + way * far, Arena.WORLD | Arena.FENCE).is_empty()

func secs() -> float:
	return HEAVE if from.y < rim.y - 0.4 else BACK

# Down off the wall, arms first.
func land() -> void:
	var u := clampf(t / secs(), 0, 1)
	var p: CharacterBody3D = arena.player
	var to := inside if beside == Vector3.ZERO else Vector3(beside.x, inside.y, beside.z)
	if on_you:
		var off := (from - p.position) * Vector3(1, 0, 1)
		off = off.normalized() if off.length() > 0.1 else out
		to = Vector3(p.position.x, inside.y, p.position.z) + off * who.PRESSES
		if not struck and u > 0.5:
			struck = true
			lands_on(p, off)
	var arc := maxf(0.25, rim.y + 0.12 - lerpf(from.y, to.y, 0.4))
	who.position = from.lerp(to, u) + Vector3.UP * arc * 4 * u * (1 - u)
	if not arena.over and who.position.y < p.position.y + 1.9: # never into you
		var off := (who.position - p.position) * Vector3(1, 0, 1)
		if off.length() < NEAREST:
			off = off.normalized() if off.length() > 0.05 else out
			who.position = Vector3(p.position.x, who.position.y, p.position.z) + off * NEAREST
	tilt = lerpf(tilt, -0.35 * (1 - u), 0.3)
	if back > 0:
		who.body.rotation = Vector3(tilt, 0, 0)
	else:
		lie(1.3 * (1 - smoothstep(0, 1, u)))
	who.turn(who.HIPS, -0.1, 0, 0, 0.3)
	who.turn(0, -0.5 * u, 0, 0, 0.3)
	who.turn(1, 0.3, 0, who.tilt, 0.3)
	for k in 2:
		var side := k * 2 - 1.0
		who.turn(3 + k * 2, 1.75, 0, side * (0.2 if not on_you else -0.05), 0.35)
		who.turn(8 + k * 2, 0.5 if not on_you else 0.15, 0, 0, 0.35)
		who.turn(2 + k * 2, 0.5 - 0.3 * u, 0, side * 0.1, 0.35)
		who.turn(7 + k * 2, -0.7 + 0.4 * u, 0, 0, 0.35)
	if u < 1:
		return
	ends()
	arena.play("safe_boots", who.position, 0.87)
	who.velocity = -out * 2.5
	who.trunk.at = Vector3(-0.5, 0, 0)
	who.pacing = 1.5
	who.pacing_left = 2.0
	who.zest = 1.5
	who.attack = 0.0 if not on_you else 0.55
	who.think = 0
	if on_you:
		who.kept = 1.0 # face to face, and the zombie wants past the player's arm

# Both hands on the player's shoulders and the zombie's whole weight behind the hands. The player goes back with the zombie.
func lands_on(p: CharacterBody3D, off: Vector3) -> void:
	if p.safe > 0.05: # you were quicker
		on_you = false
		inside = Vector3(who.position.x, inside.y, who.position.z) - out * 0.4
		return
	p.velocity = -off * LANDS_ON.push + Vector3.UP * 0.8
	p.hurt(LANDS_ON.hurts, who.position)
	var by := p.basis.inverse() * -off
	p.body.speed += Vector3(by.x * 2.2, -1.9, by.z * 2.2)
	p.neck.speed += Vector3(4.2, randf_range(-1.2, 1.2), randf_range(-2.4, 2.4))
	p.arms.speed += Vector3(1.3, -1.0, 1.5)
	p.wrist.speed += Vector3(3.5, -4.5, -5)
	p.shake = maxf(p.shake, 1.0)
	arena.play("shoulders_down", who.position)

func ends() -> void:
	lets_loose()
	who.upset = null
	who.spared = 0
	who.body.transform = Transform3D(Basis.from_scale(Vector3.ONE * who.size), Vector3.ZERO)
	who.spots.fill(Vector3.INF)
	who.firm = 0.1

# The zombie has gone limp, whatever the cause. Out there nothing may hold the zombie back.
func lets_go() -> void:
	ends()
	if mood == "lands" or mood == "hops" and t < HOP * 0.5 or who.kick.dot(out) < -1: # such a blow takes the zombie the other way
		return
	Ragdoll.slips_through(who, BLIND)

# --- Zombies that see the fall ---

const SEES := 10.0 # metres
const GAPES := 0.95 # seconds the zombies stop for
const JADED := 14.0 # and until such a fall stops the zombies again

static var jaded := 0 # when, in physics frames

# A zombie that looks that way stops, holds an arm before the face and stares. Only now and then, or zombies would stand about all the time.
func stares(at: Vector3) -> void:
	gape(arena, at, who)

static func gape(a: Node3D, at: Vector3, but: Node3D) -> void:
	var now := Engine.get_physics_frames()
	if now < jaded and now > jaded - int(JADED * 60):
		return
	var many := 0
	for e in a.near(at, SEES):
		if e == but or e.upset or e.boss or e.slams or not e.has_method("gapes") or e.position.distance_to(a.player.position) < 2.2 or many > 5:
			continue
		if a.ray(e.position + Vector3.UP * 1.5, at + Vector3.UP, Arena.WORLD).is_empty():
			e.gapes(at, GAPES * randf_range(0.7, 1.3))
			many += 1
	if many:
		jaded = now + int(JADED * 60)
