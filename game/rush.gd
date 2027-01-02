extends Node3D
# The shape of a fight. An ordinary floor breathes: a few strays, then everybody stops and listens while the lamps on one side go
# out towards the player, and out of that dark comes a tide. A lull with shaking hands, and again, each tide bigger than the last. The zombie
# that is left at the end gets everything the others had. The leader decides which zombies come, when and from where; friends are told what
# to see of the fight (`inhale`, `exhale`, `turn_last`), and each machine shows the fight without help.
#   calm    a few strays
#   breath  nobody comes. The living zombies listen, the lamps die on one side, and wherever a zombie will come in, something stirs
#   feint   the floor breathed in and nothing came. The lamps are back, a breath is let out right behind the player, and then the zombies come
#   tide    all zombies come from that side, until the tide is broken: until the zombies that came for the player are dead, no matter which zombies still hang about
#   lull    the lamps are back, and one or two still come
#   end     nobody is left to come
#   stream  a floor with a goal: a few at a time for as long as the goal takes, and a tide as big as any whenever something was done (surge)
#   bell    a player rang the bell, and all zombies come at once (bell.gd)
# Only one big event happens at a time (stage.gd): as long as another event has the turn, a lull goes on.
# "" on a boss's floor and in most tests: one zombie after another, as before tides. Stop arena.timer and nothing here moves on.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Bell := preload("res://game/bell.gd")
const Above := preload("res://game/above.gd")
const Tunnel := preload("res://game/tunnel.gd")
const BREATH := 3.0 # seconds
const QUICK := 2.3 # one on a floor with a goal
const BREATHS := [2.2, 5.0] # higher up the player never knows how long the breath is
const LIES := [3.6, 5.2] # seconds after one that ended in nothing: the lamps stutter for up to 3.2 of the seconds, and then the light has to be steady for a moment
const PATIENCE := [3.0, 7.0] # seconds after the last stray came until the floor breathes in: on floor 1, and higher up
const LULL := [6.0, 9.0]
const ALONE := 50.0 # and how long a lull may be, as long as another event has the turn (stage.gd),
const AFTER := 4.0 # and when the other event is over, so long at least
const FAST := [0.2, 0.35] # seconds between two of a tide
const SLOW := [0.8, 1.9] # and between two of the others
const NEAR := 7.5 # metres; nobody of a tide comes in nearer to you than that,
const TOO_NEAR := 5.5 # and at the last moment not nearer than that, wherever you've gone
const FRONT := 15.0 # as many as can come from within that distance, so the tide hits the player all at once,
const FAR := 27.0 # and nobody from further
const FEW := 5 # places are enough for that. No tide is smaller, either
const SIDE := deg_to_rad(62) # how far to both sides of the tide's middle a tide comes from,
const BESIDE := deg_to_rad(100) # and at the very most
const APART := 2.1 # metres between two places where zombies come in
const HASTE := 1.8 # times as fast out of the ground
const GROWS := 35.0 # seconds on a floor with a goal until one more enemy comes at once
const GAINS := 0.5 # how much bigger each tide is, as a share of the first
const TOO_LONG := 18.0 # seconds; if a few zombies of a tide are lost, the fight goes on without the lost zombies,
const ON_YOU := 9.0 # and when no zombie of the tide has been so near to any player
const FOR := 4.0 # for so long
const WILD := {scuttle = 6.4} # crawlers of a tide with only crawlers
const WRIST := 0.03 # of the model of a hand: from the middle up to the wrist
const FOREARM := 0.34 # metres on the wall, where the arms are bigger
const UPPER := 0.44
const ELBOW := 0.17 # how high over the earth the elbow of an arm in a grave bends
const GOES_BACK := 0.45 # seconds until a hand is back in the earth, or gone over the edge
const STOPPED := 60.0 # an arena.timer longer than this means a test or the console has stopped the clock
const REARS := 1.25 # seconds the last one screams
const MAD := {speed = 3.6, crawl = 5.6, health = 1.6, size = 1.2} # and what the last zombie is like then
const PLAIN := Arena.Enemy.PEOPLE # who can do all of that

var arena: Node3D
var bell: Bell # this floor's, or null
var above := Above.new() # the zombies that wait around the hole in the next floor
var mood := ""
var t := 0.0 # seconds in this mood
var tides := 0 # this floor has,
var tide := 0 # and how many tides have come
var left_in := 0 # how many may come now
var crowd := 0 # and how many this tide had to begin with
var lasts := 0.0 # how long this lull or calm is
var broken_at := 1 # with so many left a tide is broken
var side := Vector3.FORWARD # where the tide comes from,
var other_side := Vector3.ZERO # and, high up, sometimes from there as well,
var from := Vector3.ZERO # as seen from here
var feint := false # this breath ends in nothing
var feints := 0 # and so many of this floor did
var flavour := "" # who's in this tide, if all the zombies are the same: runners, crawlers, or a brute with some of the brute's friends
var quiet_for := 0.0 # how long no zombie of the tide has been on the player
var looked := 0.0 # when the ways in were last looked for
var ways: Array[Dictionary] = [] # the places where zombies come in: how, at, and what let_in needs
var used := 0
var unproven: Array[Dictionary] = [] # ways nobody has walked yet
var swell := 0 # how many a surge brings
var due := 0.0 # and when
var waited := 0.0 # because another event had the turn
var later := 0 # and one after that
var rests := 0.0 # hardly anybody comes for so long
var whole := 0 # how many this floor had to begin with
# What everybody sees
var breathing := 0.0 # seconds left of a breath,
var breath := 1.0 # how long the breath is,
var began := 0.0 # and when the breath began
var spots: Array = [] # what stirs then: [how, where, which way is out]
var halves := {} # [look, side, half]: a fist or a forearm out of the model of a hand
var hands: Array[Dictionary] = [] # and comes out of the earth, or slaps against a window (reach_up)
var climbers := [] # enemies who hang at an edge and wait for the tide (sends_up)
var dark := false # a side of the floor has no lamps
var dusk := 0.0 # how dark the floor is, 0-1: a cloud before the moon
var hush := 0.0 # how still
var cuts := 0.0 # how much of the city has no light on that side, from the horizon towards you
var heed := 0.0 # how much everybody looks that way
var heeds := Vector3.FORWARD
var looks := 0.0 # and for how many more seconds
var shaken := 0.0 # the player's hands, once the tide is over
var last_one: Node3D
var ember: OmniLight3D # the light in the last zombie
var drinks := [] # the ways of the blood into the last zombie
var drinks_at := 0 # the step when the ways were worked out, and the first time
var drinks_since := 0
var lamps: Array[Dictionary] = []
var held := {} # the lights that aren't as bright as usual because of all this. Nothing else touches the held lights (haunt.gd)
var dip := 0.0 # the lamps flinch at every stroke of the bell
var clock := 0.0
var deafens := false # this explosion doesn't ring the bell
var won := false # everybody was dead before the bell hung still
var told := false # you've been near a bell, or rung one, so you know
var kept_side := Vector3.ZERO # the last one, so the next is another

func _init() -> void:
	name = "rush"
	above.rush = self
	add_child(above)
	dim_candles() # which only means that the candles burn: the candles are the same as in the player's last run

func leads() -> bool:
	return not arena.coop or arena.coop.leads()

# --- A floor begins ---

# How many come then, of so many: some may be up there already.
func begin(many: int) -> int:
	relight()
	won = false
	last_one = null
	mood = ""
	t = 0.0
	rests = 0.0
	tide = 0
	left_in = 0
	swell = 0
	later = 0
	waited = 0.0
	whole = 0
	feints = 0
	tides = 0
	flavour = ""
	ways.clear()
	kept_side = Vector3.ZERO
	settle()
	for e in arena.get_tree().get_nodes_in_group("enemies"): # from the floor below, which the bell belonged to
		e.called = Vector3.INF
	var met: int = above.join()
	many = maxi(many - met, 0)
	if not arena.coop: # whatever went wrong down there, this floor ends when the zombies here are dead
		arena.alive = arena.get_tree().get_nodes_in_group("enemies").filter(func(e: Node3D) -> bool: return e.health > 0 and not e.is_queued_for_deletion()).size()
	if arena.wave % Arena.BOSS_EVERY == 0:
		return many
	mood = "stream" if arena.goal else "calm"
	if arena.goal:
		tides = arena.goal.STEPS[arena.goal.kind]
		return many
	tides = 2 if arena.wave < 4 else 3 if arena.wave < 10 else 4
	tides = maxi(tides, ceili(many / 17.0)) # or the zombies would wait in line to get in
	left_in = mini(maxi((2 if arena.wave < 3 else 3 if arena.wave < 8 else 4) - met, 0), many)
	lasts = PATIENCE[0] if arena.wave == 1 else randf_range(PATIENCE[0], PATIENCE[1])
	arena.timer = 1.6 if not met else 0.4
	return many

# You're on a floor where all of this is long over (memory.gd).
func elsewhere() -> void:
	above.forget()
	relight()
	mood = ""
	swell = 0
	later = 0
	last_one = null
	won = false
	settle()
	if bell: # there's no zombie left that the bell could call
		bell.dumb = true
		bell.clapper.hide()

# And ends. Returns whether all zombies were dead before the bell hung still; friends have been told.
func finish() -> bool:
	exhale()
	calm_down()
	mood = ""
	swell = 0
	if leads():
		won = bell != null and bell.left > 0
	if won and bell:
		bell.stroke(1.0)
	return won

# Which lamps and which bell this floor has.
func settle() -> void:
	bell = arena.level.get_node_or_null("bell")
	if bell and bell.stands:
		arena.in_the_way(bell.stands_on())
	arena.city.bolt.smashed.clear()
	arena.city.bolt.light_up(99.0) # or a lamp that lightning has put out for a moment would look like that for good
	lamps.clear()
	if arena.shell:
		for l: Dictionary in arena.shell.lamps:
			lamps.append({at = arena.shell.to_global(l.at), inside = l, out = false, turns = INF, to = false})
	else:
		for l in arena.level.get_children():
			if l is OmniLight3D and l.has_meta("shine") and is_instance_valid(l.get_meta("shine")): # a KABOOM may have taken the lamp, before the slab came down (slab.gd)
				lamps.append({at = l.global_position, light = l, full = l.light_energy, shine = l.get_meta("shine"), look = l.get_meta("shine").material_override, out = false, turns = INF, to = false})

# --- Who may come, and when ---

func lets_in() -> bool:
	return left_in > 0 if mood in ["calm", "tide", "lull", "bell", "end"] else mood not in ["breath", "feint"]

# One has just come. Seconds until the next.
func next_in() -> float:
	left_in -= 1
	if mood == "calm":
		t = 0.0
	var gap: Array = FAST if mood in ["tide", "bell"] else [1.4, 2.6] if mood == "lull" else SLOW
	if mood == "tide" and flavour == "horde":
		gap = arena.horde.GAPS
	return randf_range(gap[0], gap[1])

# A scream (noise.gd): two who were still on the way come at once. No more than the floor has anyway, never in a breath or a tide, and never while a KABOOM or a boss keeps everybody away.
func hurries_in() -> void:
	if arena.timer > 2.5 or arena.to_spawn <= 0 or arena.debt.phase or mood not in ["calm", "lull", "stream", ""]:
		return
	if mood in ["calm", "lull"]:
		left_in = maxi(left_in, 0) + 2
	arena.timer = minf(arena.timer, 0.4)

# How many zombies the next tide brings, of the zombies still to come.
func tide_size() -> int:
	var after := tides - tide - 1
	if after <= 0:
		return arena.to_spawn
	var all := 0.0
	for k in range(tide, tides):
		all += 1 + k * GAINS
	return clampi(roundi((arena.to_spawn - after * stragglers()) * (1 + tide * GAINS) / all), mini(FEW + arena.wave / 6, arena.to_spawn), arena.to_spawn)

func stragglers() -> int:
	return 0 if arena.wave == 1 else 1 if arena.wave < 9 else 2

# On the first floors as long as there's a tide to come, so that a player who has never seen a bell gets there in time.
func is_too_late() -> bool:
	return arena.to_spawn < whole * Bell.HALF if arena.wave > 3 else arena.to_spawn < FEW or tide + int(mood == "breath") >= tides

func _physics_process(delta: float) -> void:
	if arena.over:
		return
	clock += delta
	show_breath(delta)
	if arena.next or arena.wave < 1 or mood == "":
		return
	whole = maxi(whole, arena.to_spawn)
	if bell and is_too_late() and leads() and not bell.rung and not bell.dumb and arena.timer < STOPPED:
		bell.fall_silent()
		if arena.coop:
			arena.coop.net.tell("dumb", [arena.wave])
	if not leads():
		return
	if arena.timer < STOPPED:
		lead(delta)

func lead(delta: float) -> void:
	if arena.debt.phase: # the zombies the player threw off have the turn, and no other zombie does anything until the thrown zombies have come
		if mood == "tide":
			breaks()
		return
	if arena.timer > 2.5: # a KABOOM. Nobody comes until you're on your feet
		if mood in ["breath", "feint", "tide"]:
			breaks()
		return
	t += delta
	match mood:
		"calm", "lull":
			if not arena.stage.free_for("breath") and t < ALONE or arena.crane and not arena.crane.is_out(): # what's going on is enough for you
				lasts = maxf(lasts, t + AFTER)
				return
			if mood == "lull" and t >= 2.6 and t - delta < 2.6: # the floor is quiet, but not empty
				var there: Vector3 = arena.player.position + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 13
				arena.play_for_all(["wrong_side", "rush_hinge", "many_elbows"].pick_random(), there + Vector3.UP, randf_range(0.8, 1.0), 2)
			if left_in <= 0 and (t > lasts or mood == "calm" and arena.alive == 0 and t > 1.5) or t > lasts + 12:
				plan()
				breathe_in(tide_size(), breath_of())
		"breath":
			prove()
			keep_up()
			hold_on()
			if t >= breath and feint:
				feint = false
				feints += 1
				mood = "feint"
				t = 0.0
				lasts = randf_range(LIES[0], LIES[1])
				say("feint")
				relent()
			elif t >= breath:
				comes()
		"feint":
			keep_up()
			hold_on()
			if climbers and int(t * 5) != int((t - delta) * 5): # and one after the other slips off
				slips(climbers.pop_back())
			if t >= lasts: # and now all at once
				comes(true)
		"tide":
			if left_in > 0 and arena.to_spawn > 0:
				t = 0.0 # zombies are still coming
				quiet_for = 0.0
			else:
				var stormers := storming()
				quiet_for = 0.0 if stormers.any(func(e: Node3D) -> bool: return nearest(e.position, people()) < ON_YOU) else quiet_for + delta
				if stormers.size() <= broken_at or t > TOO_LONG or t > 6 and quiet_for > FOR:
					breaks()
		"bell":
			left_in = arena.to_spawn
			if left_in <= 0 and arena.alive <= broken_at:
				breaks()
		"end":
			arena.carriers.sent_for()
			left_in = arena.to_spawn # no zombie should be left, but any zombie that is left may come in
		"stream":
			rests -= delta
			if swell and arena.goal and not arena.goal.done:
				due -= delta
				if not arena.stage.free_for("breath") and waited < ALONE:
					waited += delta
					due = maxf(due, AFTER)
				elif due <= 0: # the surge fills up the crowd, and doesn't come on top of all the others
					waited = 0.0
					swell = clampi(swell - maxi(arena.alive - 3, 0), 3, maxi(Arena.CROWD - arena.alive, 3))
					other_side = Vector3.ZERO
					flavour = ""
					if arena.wave > 5:
						plan()
					breathe_in(swell, QUICK if arena.wave < 6 else breath_of())
	if arena.goal and arena.goal.done and (dark or mood == "feint"):
		later = 0
		breaks()
	if mood in ["lull", "tide", "bell", "end"] and arena.to_spawn == 0 and arena.alive == 1 and not is_instance_valid(last_one) and not arena.goal and (not arena.job or arena.job.done) and not arena.rest.fights():
		pick_last()

# Zombies the player hasn't met yet come when the player can tell the new kind apart from the rest: the first spitter alone, once the first tide of floor 3 is
# broken, and the first host once a lamp burns on floor 4.
func too_soon(kind: String) -> bool:
	if kind == "spitter":
		return arena.wave == 3 and mood in ["calm", "breath", "tide"] and tide < 2
	return arena.wave == 4 and arena.goal != null and arena.goal.kind == "power" and arena.goal.running() == 0

# The player has just torn loose, and any zombie that is left has to begin again.
func lets_up() -> void:
	if arena.timer > STOPPED:
		return
	if leads():
		if mood in ["breath", "feint", "tide"]:
			breaks()
		if mood == "lull":
			t = 0.0
		rests = maxf(rests, 8.0)
		arena.timer = maxf(arena.timer, 4.5) if arena.to_spawn > 0 else arena.timer
	calm_down()

# What the next breath is like. The first floors always do the same, so that the player learns what a breath means. Then the breaths begin to lie to the player.
func plan() -> void:
	if arena.horde.is_due():
		feint = false
		flavour = "horde"
		return
	feint = arena.wave > 3 and tide > 0 and feints == 0 and randf() < 0.36
	flavour = ""
	if arena.wave > 5 and tide > 0 and randf() < 0.42:
		flavour = ["runners", "crawlers", "brute"].pick_random()

func breath_of() -> float:
	if flavour == "horde":
		return arena.horde.RISES + 1.0
	return BREATH if arena.wave < 4 else randf_range(BREATHS[0], BREATHS[1])

# Every zombie stops, and the floor gets dark on one side.
func breathe_in(many: int, secs := BREATH, anywhere := false) -> void:
	if many <= 0:
		mood = "end"
		return
	mood = "breath"
	t = 0.0
	left_in = many
	broken_at = maxi(many / 5, 1)
	var all := gather()
	pick_side(all, many)
	if flavour == "horde" and not horde_comes(all, anywhere):
		flavour = ""
		breath = BREATH
		secs = BREATH
	if flavour == "horde":
		return
	climbers.clear()
	ways = choose(all, side, many if not other_side else ceili(many / 2.0))
	if other_side:
		ways.append_array(choose(all, other_side, many / 2).filter(func(w: Dictionary) -> bool: return w not in ways))
		ways.shuffle()
	unproven = ways.duplicate()
	used = 0
	looked = clock
	var stirs := (ways + all.filter(func(w: Dictionary) -> bool: return w not in ways and is_ahead(w.at, SIDE) and w.how in ["window", "grave"] and ways.all(func(o: Dictionary) -> bool: return o.at.distance_to(w.at) > APART)).slice(0, maxi(9 - ways.size(), 0))).slice(0, 14).map(stirs_at) # more hands than will come
	if arena.coop:
		arena.coop.net.tell("breath", [arena.wave, from, side, other_side, secs, flavour, stirs])
	inhale(from, side, other_side, secs, flavour, stirs)

# A side of the tower that the player can see, with enough wall for thousands. False if there is none. anywhere: ordered in the console, behind the player too.
func horde_comes(all: Array[Dictionary], anywhere := false) -> bool:
	var best := {}
	var most := -INF
	var view: Vector3 = (-arena.player.camera.global_basis.z * Vector3(1, 0, 1)).normalized()
	for w in all:
		if w.how != "edge" or w.at.y < arena.floor_y(arena.wave) - 1 or Tunnel.is_rim(arena, w.at, w.out):
			continue
		var wall: Dictionary = arena.horde.wall_at(arena.cell_of(w.at), Vector2i(roundi(w.out.x), roundi(w.out.z)))
		var to: Vector3 = (w.at - from) * Vector3(1, 0, 1)
		if not anywhere and view.dot(to.normalized()) < -0.2: # the end of the fight has to be in sight
			continue
		var score := minf(minf(-wall.low, wall.high), 7) + 3 * view.dot(to.normalized()) - absf(to.length() - 13) * 0.3
		var free := true # the pile lies on open floor
		for k in 3:
			for s: int in [-1, 0, 1]:
				free = free and arena.map.get(wall.cell - Vector2i(roundi(w.out.x), roundi(w.out.z)) * k + Vector2i(roundi(wall.along.x), roundi(wall.along.z)) * s, " ") == "."
		if free and minf(-wall.low, wall.high) >= 4 and score > most and not arena.path(w.at, from).is_empty():
			most = score
			best = wall
			side = to.normalized()
	if not best:
		return false
	other_side = Vector3.ZERO
	var more := roundi(left_in * (arena.horde.COMES - 1))
	arena.to_spawn += more
	left_in += more
	arena.rare = arena.rare.slice(0, 2) # nearly everybody climbs
	ways = [{how = "edge", at = best.at - best.out * 0.65 - Vector3.UP * Arena.PARAPET_H, out = best.out}]
	unproven = []
	used = 0
	looked = clock
	if arena.coop:
		arena.coop.net.tell("horde", [arena.wave, best.cell, Vector2i(roundi(best.out.x), roundi(best.out.z))])
		arena.coop.net.tell("breath", [arena.wave, from, side, other_side, breath_of(), flavour, []])
	arena.horde.begins(best)
	inhale(from, side, other_side, breath_of(), flavour, [])
	return true

# The pile is gone: nobody else of this tide comes. How many that is.
func pile_breaks() -> int:
	if mood not in ["breath", "tide"] or flavour != "horde":
		return 0
	var rest := mini(left_in, arena.to_spawn)
	arena.to_spawn -= rest
	left_in = 0
	if mood == "breath": # before the first enemy was up
		breaks()
	return rest

static func stirs_at(w: Dictionary) -> Array:
	return [w.how, w.at, w.get("out", w.pane.out if w.has("pane") else Vector3.ZERO)]

# What friends have to be told of the tide, and show without help (turns_to).
func say(what: String) -> void:
	if arena.coop:
		arena.coop.net.tell("tide", [arena.wave, what])

# suddenly: the lamps are on, because the player was told that the breath was nothing.
func comes(suddenly := false) -> void:
	mood = "tide"
	t = 0.0
	quiet_for = 0.0
	tide += 1
	crowd = left_in + climbers.size()
	for e: Variant in climbers:
		if is_instance_valid(e):
			e.peeks = randf() * 0.8
	climbers.clear()
	arena.timer = 0.0
	if swell: # nobody else was going to come
		arena.to_spawn = swell
	say("slam" if suddenly else "comes")
	if suddenly:
		slam()
	flood()

# The zombies of a tide that are after the player. A zombie that stays away from the player on purpose doesn't keep the lamps out.
func storming() -> Array:
	return arena.get_tree().get_nodes_in_group("enemies").filter(func(e: Node3D) -> bool: return e.storms and e.health > 0 and not e.is_queued_for_deletion())

# The tide is broken.
func breaks() -> void:
	var over: bool = arena.to_spawn <= 0 and not arena.goal
	say("over" if over else "broken")
	exhale()
	if over:
		all_storm()
	else:
		calm_down()
	t = 0.0
	left_in = 0
	ways.clear()
	if arena.goal:
		mood = "stream"
		swell = later
		later = 0
		due = 5.0
		rests = 7.0
		return
	if arena.to_spawn <= 0:
		mood = "end"
		return
	mood = "lull"
	lasts = randf_range(LULL[0], LULL[1]) - (1.5 if arena.wave == 1 else 0.0)
	left_in = mini(stragglers(), arena.to_spawn - 1)
	arena.timer = maxf(arena.timer, 1.8)

# Something was done on a floor with a goal, and the zombies have noticed.
func surge(many: int, after := 0.0) -> void:
	if not arena.goal or not leads() or arena.timer > STOPPED:
		return
	if mood != "stream": # one after the other
		later = many
		return
	swell = many
	due = after

# How many a floor with a goal may have at once, when there's no tide. After one there's hardly anybody for a while.
func stream() -> int:
	if arena.goal and arena.goal.bridge and arena.goal.bridge.is_busy():
		return arena.goal.bridge.many()
	var dark_still: bool = arena.wave == 4 and arena.goal and arena.goal.kind == "power" # the first floor with that goal: more zombies with every lamp
	var long := mini(int(arena.goal.clock / GROWS), clampi(arena.wave / 2, 1, 6)) if arena.goal and not arena.goal.done else 0 # the longer the goal takes, the more come at once (the user, 2026-12-31)
	return (2 if rests > 0 else 3 + arena.wave / 5 if not dark_still else 3 + arena.goal.running()) + long + (3 if arena.coop else 0)

# --- Where from ---

# Everybody who may be hunted.
func people() -> Array:
	return arena.coop.standing().values() if arena.coop and arena.coop.standing() else [arena.player.position]

func nearest(at: Vector3, all: Array) -> float:
	return all.reduce(func(least: float, p: Vector3) -> float: return minf(least, Vector2(at.x - p.x, at.z - p.z).length()), INF)

# All the ways in there are: graves, over the parapet, up out of the shafts of a rig, by the windows and through the ceiling.
func gather(reach := FAR) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var all := people()
	from = all.reduce(func(sum: Vector3, p: Vector3) -> Vector3: return sum + p, Vector3.ZERO) / all.size()
	var ground: float = arena.floor_y(arena.wave)
	for s: Vector3 in arena.spawns:
		var far := nearest(s, all)
		if far > NEAR and far < reach:
			found.append({how = "grave", at = s})
	if arena.crane: # up through the crane floor's hatches, and down the chains (let_in there)
		return found
	if arena.shell:
		for p: Dictionary in arena.shell.panes:
			var inner: Vector3 = arena.shell.to_global(p.at - p.out * 1.6) * Vector3(1, 0, 1) + Vector3.UP * ground
			var far := nearest(inner, all)
			if far > NEAR and far < reach and arena.map.get(arena.cell_of(inner), " ") in ".S":
				found.append({how = "window", at = inner, pane = p})
		for c: Vector2i in arena.shell.covered:
			if arena.shell.plan[c] in ".S":
				var at: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * ground
				var far := nearest(at, all)
				if far > NEAR and far < 16:
					found.append({how = "roof", at = at, cell = c})
		for w: Dictionary in Tunnel.rims(arena): # up out of the tunnels of the worm. In the open the loop below finds the tunnels like any other edge
			var far := nearest(w.at, all)
			if far > NEAR and far < reach:
				found.append(w)
		return found
	var decks: Dictionary = arena.rig.rig.decks if arena.rig else {}
	for at: Vector2i in arena.map:
		if arena.map[at] != "." or Floors.kept_clear(at, arena.wave) or arena.ways.is_taken(at):
			continue
		var here: Vector3 = arena.cell_center(at.x, at.y) + Vector3.UP * ground
		var far := nearest(here, all)
		if far > NEAR and far < reach:
			for way in Floors.WAYS:
				if arena.map.get(at + way, " ") == " " and Vector3i(at.x + way.x, -1, at.y + way.y) not in decks and not (arena.rift and arena.rift.strip.has_point(at + way)):
					var out := Vector3(way.x, 0, way.y)
					found.append({how = "edge", at = here + out * 0.35, out = out})
	for w: Dictionary in arena.rift.ways_up() if arena.rift else []: # up out of the storeys below
		var far := nearest(w.at, all)
		if far > NEAR and far < reach:
			found.append(w)
	for d: Vector3i in decks:
		if d.y > 0: # off a walkway over your head
			for way in Floors.WAYS:
				var under := Vector2i(d.x + way.x, d.z + way.y)
				if d + Vector3i(way.x, 0, way.y) not in decks and arena.map.get(under, " ") in ".S":
					var out := Vector3(way.x, 0, way.y)
					var here: Vector3 = arena.cell_center(under.x, under.y) + Vector3.UP * ground
					var far := nearest(here, all)
					if far > NEAR and far < 18:
						found.append({how = "deck", at = here - out * 0.4, out = out})
		else: # up out of the dark, and then by the ramps
			var here: Vector3 = arena.cell_center(d.x, d.z) + Vector3.UP * (ground - Arena.Rig.HIGH)
			var far := nearest(here, all)
			if far > NEAR * 0.7 and far < reach:
				for way in Floors.WAYS:
					if d + Vector3i(way.x, 0, way.y) not in decks and arena.map.get(Vector2i(d.x + way.x, d.z + way.y), "#") == " ":
						var out := Vector3(way.x, 0, way.y)
						found.append({how = "edge", at = here + out * 0.35, out = out})
	return found if found.size() > 6 or reach > FAR else gather(FAR * 1.8)

func is_towards(at: Vector3, way: Vector3, wide := SIDE, here := from) -> bool:
	var to := (at - here) * Vector3(1, 0, 1)
	return to.length() > 0.5 and to.angle_to(way) < wide

# On one of the sides the zombies come from.
func is_ahead(at: Vector3, wide := SIDE, here := from) -> bool:
	return is_towards(at, side, wide, here) or other_side != Vector3.ZERO and is_towards(at, other_side, wide, here)

# Whether one may still come in there, wherever you've gone since: not beside you, and not behind you.
func is_fair(w: Dictionary) -> bool:
	var all := people()
	if nearest(w.at, all) < TOO_NEAR:
		return false
	if mood == "bell": # that was warning enough
		return true
	return all.any(func(p: Vector3) -> bool: return is_ahead(w.at, BESIDE, p)) and all.all(func(p: Vector3) -> bool: return is_ahead(w.at, BESIDE, p) or w.at.distance_to(p) > 14)

# The player walks on while the floor is quiet, or into the dark while the zombies come. New ways in, then, as seen from here.
func keep_up() -> void:
	if flavour == "horde": # the pile stays where the pile is
		return
	if clock - looked < 0.5:
		return
	var good := ways.filter(is_fair)
	if good.size() >= mini(FEW - 1, ways.size()) and (from.distance_to(people()[0]) < 4 or arena.coop):
		return
	looked = clock
	var many := maxi(left_in, FEW)
	var all := gather()
	good = choose(all, side, many)
	if other_side:
		good.append_array(choose(all, other_side, ceili(many / 2.0)))
	good = good.filter(is_fair)
	if good.size() < 3: # there's nothing further on that way. So the zombies come from wherever the player is looking now
		pick_side(all, many)
		other_side = Vector3.ZERO
		heeds = side
		looks = maxf(looks, 1.5)
		arena.play("rush_front", people()[0] + side * 9 + Vector3.UP, 1.1)
		good = choose(all, side, many).filter(is_fair)
	var fresh := good.filter(func(w: Dictionary) -> bool: return spots.all(func(o: Array) -> bool: return o[1].distance_to(w.at) > 1.0)).slice(0, 8).map(stirs_at)
	ways = good
	unproven = ways.duplicate()
	if fresh and mood == "breath":
		if arena.coop:
			arena.coop.net.tell("hands", [arena.wave, fresh])
		reach_up(fresh)

# In front of you or beside you, where there are enough ways in and some lamps to go out. Behind you only if there's no other.
func pick_side(all: Array[Dictionary], many: int) -> void:
	var view: Vector3 = (-arena.player.camera.global_basis.z * Vector3(1, 0, 1)).normalized()
	other_side = Vector3.ZERO
	var best := -INF
	for k in 16:
		var way := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 16)
		var ins := all.filter(func(w: Dictionary) -> bool: return is_towards(w.at, way)).size()
		var ahead := view.dot(way)
		var score := 3.0 * minf(ins / maxf(many, 4.0), 1.0) + 0.3 * mini(lamps.filter(func(l: Dictionary) -> bool: return is_towards(l.at, way)).size(), 5)
		score += 1.2 if ahead > 0.3 else 0.6 if ahead > -0.2 else -4.0
		score += randf() * 1.2 - 1.6 * maxf(kept_side.dot(way), 0)
		if arena.crane and arena.crane.drops_there(way): # all the zombies' weight on a corner the player can let go
			score += 3.0
		var hit: Dictionary = arena.ray(from + Vector3.UP * 1.6, from + Vector3.UP * 1.6 + way * 12, Arena.WORLD)
		score += 1.8 * (from.distance_to(hit.position) / 12 if hit else 1.0) # where the player can see the zombies come
		if score > best:
			best = score
			side = way
	kept_side = side
	if arena.wave > 9 and tide == tides - 1 and randf() < 0.5: # the last tide from two sides, both sides in sight
		var others := range(16).map(func(k: int) -> Vector3: return Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 16)).filter(func(way: Vector3) -> bool:
			return way.angle_to(side) > 1.7 and way.dot(view) > -0.25 and all.filter(func(w: Dictionary) -> bool: return is_towards(w.at, way, 0.8)).size() >= 3)
		if others:
			other_side = others.pick_random()

# So many of the ways on that side, spread out, or zombies would rise through other zombies. Not all ways through the ceiling.
func choose(all: Array[Dictionary], way: Vector3, many: int) -> Array[Dictionary]:
	var chosen: Array[Dictionary] = []
	for w in all: # the nearest, more or less: a tide is on you soon
		w.far = w.at.distance_to(from) + randf() * 3
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.far < b.far)
	var enough := clampi(ceili(many * 0.8), 3, 10) # places. Better one after another from there than from far off, or from behind you
	for pass_by: Array in [[SIDE * clampf(many / 12.0, 0.6, 1), FRONT + many * 0.25], [SIDE, FRONT + many * 0.25], [BESIDE * 0.85, FRONT + many * 0.25], [SIDE, INF], [BESIDE, INF], [PI, INF]]:
		if chosen.size() >= enough:
			break
		var wide: float = pass_by[0]
		for w in all:
			if chosen.size() >= many or w.far > pass_by[1] or pass_by[1] == INF and chosen.size() >= enough:
				break
			if is_towards(w.at, way, wide) and (w.how not in ["roof", "deck"] or chosen.filter(func(c: Dictionary) -> bool: return c.how == w.how).size() < ceili(many * 0.34)) \
					and chosen.all(func(c: Dictionary) -> bool: return c.at.distance_to(w.at) > APART):
				chosen.append(w)
	chosen.reverse() # the furthest set out first, so that all zombies are on the player at once
	return chosen

# While the floor is quiet: whether the zombies really come from there, or have to go around and end up behind the player. One way each step.
func prove() -> void:
	if unproven.is_empty():
		return
	var w: Dictionary = unproven.pop_back()
	if ways.size() > 4 and not (w.how == "edge" and w.at.y < arena.floor_y(arena.wave) - 1) and leads_round(w):
		ways.erase(w)
	elif w.how == "edge":
		sends_up(w)

func leads_round(w: Dictionary) -> bool:
	var way: Array[Vector2i] = arena.path(w.at, from)
	if way.is_empty():
		return true
	if way.size() <= 5:
		return false
	var last: Vector2i = way[-5]
	return not is_towards(arena.cell_center(last.x, last.y), side, deg_to_rad(110)) or way.size() * Arena.CELL > w.at.distance_to(from) * 2.4 + 12

# One of the tide is there already: climbs up the outside while the floor is quiet, and hangs at the edge with the face just over the edge until all come. A real enemy from the
# first second: the player sees the enemy from above, and can shoot the enemy or push the enemy off. Before, two arms without a body lay on the wall (the user).
func sends_up(w: Dictionary) -> void:
	if left_in <= 0 or arena.alive >= Arena.CROWD or (swell if arena.goal else arena.to_spawn) <= 0 or flavour == "horde" or not arena.ways.goes_down(w.at, w.out) \
			or climbers.any(func(e: Variant) -> bool: return is_instance_valid(e) and e.lands_at.distance_to(w.at) < APART * 0.6):
		return
	var fast := minf(0.2 + arena.wave * 0.03, 0.45) if arena.wave > 1 else 0.0
	var kind := "runner" if flavour == "runners" or flavour == "" and randf() < fast else "host" if flavour == "" and arena.wave > 4 and randf() < 0.12 else "walker"
	climbers.append(arena.spawn_enemy(kind, {at = w.at, edge = [w.at, w.out], legs = flavour != "crawlers"}))
	left_in -= 1
	if arena.goal: # nobody else was going to come
		swell -= 1
	else:
		arena.to_spawn -= 1
	used += 1
	w.used = used

# The enemies at the edge stay there, with the face just over the edge.
func hold_on() -> void:
	for e: Variant in climbers:
		if is_instance_valid(e):
			e.peeks = 0.2

# Nothing was going to come after all: the hands slip, and the enemy falls to the street. The enemy still comes with the tide.
func slips(e: Variant) -> void:
	if not is_instance_valid(e) or e.health <= 0 or not e.vaults:
		return
	e.unpaid = true
	e.loses_hold(Vector3.ZERO)
	left_in += 1
	if arena.goal:
		swell += 1
	else:
		arena.to_spawn += 1

# Where this zombie comes in: {} if the arena decides, as always. ours: whether the zombie hunts the player, and not a friend.
func way_for(kind: String, legs: bool, ours: bool) -> Dictionary:
	if arena.goal and arena.goal.bridge and arena.goal.bridge.is_open() and kind in PLAIN + ["brute"]:
		return arena.goal.bridge.way_in()
	if flavour == "horde" and mood == "tide" and arena.horde.is_up() and legs and ours and kind in Arena.Enemy.COMMON:
		return {at = arena.horde.crest(), edge = arena.horde.way_in()}
	if ways.is_empty() or mood not in ["tide", "bell"] or kind not in PLAIN + ["brute", "floater"]:
		return {}
	if ways.filter(is_fair).size() < mini(4, ways.size()) and clock - looked > 0.5:
		looked = clock
		if mood == "bell":
			ways = spread(maxi(arena.to_spawn, 6))
		else:
			looked = -INF
			keep_up()
	ways.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.get("used", 0) < b.get("used", 0)) # the last zombie that came in there is out of the way first
	for w in ways:
		if not is_fair(w):
			continue
		if w.how == "grave" or (legs or w.how == "edge") and kind in Arena.Enemy.COMMON and (w.how != "edge" or ours) and (w.how != "roof" or w.cell in arena.shell.covered):
			used += 1
			w.used = used
			var entry := {at = w.at + (Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)) if w.how == "grave" else Vector3.ZERO)}
			match w.how:
				"edge": entry.edge = [w.at, w.out]
				"deck": entry.how = {how = "deck", at = w.at - w.out * 0.2 + Vector3.UP * (Arena.Rig.HIGH + 0.9), speed = w.out * randf_range(1.8, 3.4) + Vector3.UP}
				"roof": entry.how = {how = "roof", cell = w.cell, at = w.at + Vector3.UP * (Arena.WALL_H - 0.6), speed = Vector3(randfn(0, 0.6), -4, randfn(0, 0.6))}
				"window": entry.how = {how = "window", pane = w.pane, at = arena.shell.to_global(w.pane.at + w.pane.out * 0.5) + Vector3.DOWN * 0.7, speed = -w.pane.out * randf_range(5.5, 8) + Vector3.UP * 2.5}
			return entry
	var graves: Array = arena.spawns.filter(func(g: Vector3) -> bool: return is_fair({at = g})) # so the zombie has to come from a grave
	if graves:
		graves.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(from) < b.distance_to(from))
		return {at = graves.slice(0, 4).pick_random()}
	graves = arena.spawns.filter(func(g: Vector3) -> bool: return nearest(g, people()) > NEAR)
	if graves and mood == "tide": # as far to that side as there is one
		graves.sort_custom(func(a: Vector3, b: Vector3) -> bool: return ((a - from) * Vector3(1, 0, 1)).angle_to(side) < ((b - from) * Vector3(1, 0, 1)).angle_to(side))
		return {at = graves[0]}
	return {}

# Who the next zombie of a tide is, if all are alike: a kind, and whether the zombie has legs. {} if any kind may come.
func who() -> Dictionary:
	if mood == "lull" and arena.wave == 3 and tide == 1: # the first spitter, alone
		return {kind = "spitter", legs = true}
	if mood == "tide" and arena.wave == 2 and tide == 1 and left_in == 4: # and the first runner, in the middle of a crowd: luck alone sometimes sent none
		return {kind = "runner", legs = true}
	if mood != "tide" or left_in <= 0:
		return {}
	match flavour:
		"runners": return {kind = "runner", legs = true}
		"crawlers": return {kind = "walker", legs = false}
		"horde": return {kind = ["walker", "walker", "runner", "runner", "host"].pick_random(), legs = true}
		"brute":
			if arena.get_tree().get_nodes_in_group("enemies").all(func(e: Node3D) -> bool: return e.kind != "brute" or not e.storms):
				return {kind = "brute", legs = true}
			return {kind = "walker", legs = true}
	return {}

# The zombie rolls off a walkway, and gets up down here.
func drop_in(e: Node3D, how: Dictionary) -> void:
	if how.how == "bridge":
		arena.goal.bridge.lets_out(e, how.at)
		return
	e.ground = arena.floor_y(arena.wave)
	e.rising = 0.0
	e.position = how.at - Vector3.UP * 0.9
	if arena.is_ours(e):
		e.velocity = how.speed
		e.limp()
		e.shove(how.speed)
	else:
		e.position.y = e.ground
	arena.play("rush_entry", how.at, e.throat)

# A new zombie is here, on every machine.
func came(e: Node3D) -> void:
	if e.boss or e.kind not in PLAIN and e.kind != "brute" or arena.next: # over the stairs, that is
		return
	if mood in ["tide", "bell"] or dark:
		e.haste = HASTE
		e.storms = e.kind not in Arena.Enemy.ROBED
		e.pacing = 1.45
		e.zest = 1.3
		e.pacing_left = INF
		if e.crawling and flavour == "crawlers":
			e.speed = maxf(e.speed, WILD.scuttle)
	if dusk > 0.1:
		e.usual_eyes()
	if bell and bell.calls() and not e.has_meta("called"):
		e.set_meta("called", true)
		e.speed = maxf(e.speed * Bell.MAD, Bell.HURRY if not e.crawling else 0.0)
	if bell and bell.calls() and e.tag % 100 < Bell.TO_BELL * 100: # the other zombies want the player who rang the bell
		e.called = bell.under()

# --- What every player sees and hears of the tide ---

# The leader says that the zombies come, or that this tide is broken. The other machines keep up, because one may have to go on with the tide.
func turns_to(what: String) -> void:
	t = 0.0
	left_in = 0
	ways.clear()
	match what:
		"comes", "slam":
			mood = "tide"
			tide += 1
			if what == "slam":
				slam()
			flood()
		"feint":
			mood = "feint"
			relent()
		"over":
			mood = "end"
			exhale()
			all_storm()
		"broken":
			mood = "stream" if arena.goal else "lull"
			lasts = LULL[1]
			exhale()
			calm_down()

func inhale(at: Vector3, way: Vector3, second: Vector3, secs: float, who_comes: String, stirs: Array) -> void:
	from = at
	side = way
	other_side = second
	flavour = who_comes
	breath = secs
	breathing = secs
	began = clock
	spots = []
	let_go()
	reach_up(stirs)
	dark = true
	heeds = way
	looks = secs + 2.0
	eats_light()
	listen_to(at + way * 30 + Vector3.UP * 2, secs)
	arena.play("tide_in", at + way * 12 + Vector3.UP * 2, clampf(3.0 / secs, 0.79, 1.27))
	if flavour == "crawlers":
		arena.play("many_elbows", at + way * 9)
	elif flavour == "runners":
		arena.play("many_boots", at + way * 14 + Vector3.UP)

# The furthest first, and the last lamp right before the zombies come.
func eats_light() -> void:
	var there := lamps.filter(func(l: Dictionary) -> bool: return not l.out and lies_there(l.at))
	there.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_to(from) > b.at.distance_to(from))
	for i in there.size(): # not all as long after the one before, but at the same time for all friends
		there[i].turns = began + 0.3 + (breath - 0.6) * (i + fposmod(there[i].at.x * 0.37 + there[i].at.z * 0.61, 1) * 0.4) / maxi(there.size(), 1)
		there[i].to = false

func lies_there(at: Vector3) -> bool:
	return (at - from).dot(side) > 1.0 or other_side != Vector3.ZERO and (at - from).dot(other_side) > 1.0

# Nothing. One lamp after another comes back, and a breath is let out right behind the player.
func relent() -> void:
	dark = false
	breathing = 0.0
	looks = 0.0
	for h in hands: # the hands slip off again, one by one
		h.goes = clock - began + randf_range(0.1, 1.3)
	for l in lamps:
		if l.out or l.turns < INF:
			l.turns = clock + randf_range(0.3, 1.5)
			l.to = true
	arena.play("false_sigh", arena.player.camera.global_position + arena.player.basis.z * 0.9 + Vector3.DOWN * 0.1)

# And then all lamps go at once.
func slam() -> void:
	dark = true
	dusk = maxf(dusk, 0.75)
	heeds = side
	looks = 2.5
	for l in lamps:
		if lies_there(l.at):
			l.turns = clock + randf() * 0.12
			l.to = false
	arena.play("power_cut", arena.player.position + side * 8 + Vector3.UP * 2)
	arena.player.neck.speed += Vector3(0.8, randf_range(-0.6, 0.6), 0)

# The living zombies stand still and lift both head and shoulders.
func listen_to(at: Vector3, secs: float) -> void:
	for e in arena.get_tree().get_nodes_in_group("enemies"):
		e.groan = maxf(e.groan, secs + randf_range(0.5, 3))
		if e.lives_here() and not e.final and not e.lurks and e.harks <= 0:
			e.hark(secs + randf_range(-0.2, 0.2))
			e.hears = at

# A hand against a window, another out of the earth: before a zombie comes the player sees how many zombies there are. At an edge the zombies hang there in person (sends_up).
func reach_up(stirs: Array) -> void:
	var first := spots.size()
	spots.append_array(stirs)
	var on := clock - began # some come later, because you've walked on
	for k in range(first, spots.size()):
		var how: String = spots[k][0]
		var turn := randf() * TAU
		for n in 2:
			var at: Vector3 = spots[k][1]
			var out: Vector3 = spots[k][2] if how != "grave" else Vector3.FORWARD.rotated(Vector3.UP, turn + n * PI + randf_range(-0.5, 0.5))
			var side_of := out.cross(Vector3.UP)
			match how: # where the hand gets hold, or the arm leaves the earth
				"window":
					at += out * 1.9 + side_of * ((n - 0.5) * 0.9 + randfn(0, 0.12)) + Vector3.UP * randf_range(1.2, 1.9)
				"grave":
					if n and randf() < 0.5:
						continue
					at += out * 0.22 + Vector3.UP * 0.03
				_:
					continue
			var h := {how = how, claw = hooked(randi() % arena.Bodies.LOOKS, n), at = at, way = -out if how != "grave" else out, aside = side_of * (n * 2 - 1.0), slams = false, left = -1.0, goes = breath + 0.5 + k * 0.29, there = false,
				up = breath * (0.28 + 0.5 * (k + n * 0.35) / spots.size()) if not first else on + 0.1 + (k - first + n * 0.4) * 0.15,
				secs = randf_range(1.5, 2.1)}
			h.clods = earth(h.claw, at) if how == "grave" else []
			hands.append(h)

# An arm: the fist, the forearm, the upper arm and what is below the shoulder, each with the pivot at the joint. A fist bends at the
# wrist. With fist and forearm in one piece, flat on the stone, the arm had a corner like a shelf (the user: "look like right angles").
func hooked(look: int, n: int, on: Node3D = self) -> Node3D:
	var all := Node3D.new()
	var hand: Dictionary = arena.Bodies.model("walker", look, "hand%d" % n)
	var arm: Mesh = arena.Bodies.model("walker", look, "arm%d" % n).mesh
	for k in 4:
		var bone := Node3D.new()
		var m := MeshInstance3D.new()
		m.mesh = fist_or_arm(hand, look, n, k) if k < 2 else arm
		m.position.y = WRIST if k < 2 else -0.15
		m.material_override = Arena.flesh
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bone.add_child(m)
		all.add_child(bone)
	all.visible = false
	on.add_child(all)
	return all

# Half of the model of a hand: 0 the fist, 1 the forearm, with one row of blocks in both, so that no gap opens at the wrist.
func fist_or_arm(hand: Dictionary, look: int, n: int, half: int) -> Mesh:
	var key := [look, n, half]
	if key not in halves:
		var d: Vector3i = hand.dims
		var solid: PackedByteArray = hand.solid.duplicate()
		for i in solid.size():
			var row := i / d.x % d.y
			if row > 2 if half == 0 else row < 2:
				solid[i] = 0
		halves[key] = arena.Gore.mesh_of(arena.Gore.arrays(arena.Gore.snapshot(hand, solid)))
	return halves[key]

# How a bone is turned that points along `to`, with the front of the bone towards `front`.
static func along(to: Vector3, front: Vector3) -> Basis:
	var z := -(front - to * front.dot(to)).normalized()
	return Basis((-to).cross(z), -to, z)

# Puts the four bones of an arm in place: [the joint, which way the bone points from there, which way the front looks]. Bigger than real arms, because the floor is dark.
func bends(claw: Node3D, joints: Array) -> void:
	for k in 4:
		claw.get_child(k).global_transform = Transform3D(along(joints[k][1], joints[k][2]), joints[k][0]).scaled_local(Vector3.ONE * 1.4)

# An arm that stands in a grave, `on` seconds after the arm began. The place where the arm leaves the earth never moves (issue 102): the upper arm turns around
# that place and slides up and down through that place, and the elbow bends just over the earth. The hand shoots up, feels about, slams down on the edge of the grave,
# pulls, slips and tries again. Behind a window the hand slaps against the glass and slides down. back: 0-1, how far the arm is on the way down.
func feels(h: Dictionary, on: float, back: float) -> void:
	var glass: bool = h.how == "window"
	var odd: float = h.up * 40
	var tries: float = on / h.secs
	var u := fmod(tries, 1)
	var holds := smoothstep(0.36, 0.42, u) * (1 - smoothstep(0.86, 0.94, u))
	var pulls := smoothstep(0.46, 0.8, u) + 0.12 * sin(u * 45) * holds
	var slips := smoothstep(0.8, 0.86, u)
	var limp := maxf(1 - smoothstep(0.08, 0.3, on), smoothstep(0, 0.4, back)) # 1: the arm is straight, and goes through the hole like a rod
	var sunk := 0.95 * pow(1 - minf(on / 0.14, 1), 2) + 1.1 * pow(clampf((back - 0.3) / 0.7, 0, 1), 2)
	var aim: Vector3 = h.way.rotated(Vector3.UP, 0.5 * sin(floorf(tries) * 2.4 + odd)) # never twice the same place
	var sways := sin(on * 3.3 + odd)
	var ahead: float = 0.35 + 0.4 * sin(on * 2.1 + odd * 2) if not glass else -0.2
	var upper: Vector3 = (Vector3.UP + h.way * ahead * 0.3 + h.aside * 0.25 * sways).normalized() # in the air
	var fore: Vector3 = (Vector3.UP + h.way * ahead + h.aside * 0.8 * sways).normalized()
	var fist: Vector3 = (fore + h.aside * 0.7 * sin(on * 3.3 + odd - 1.1) + h.way * 0.5 * sin(on * 5.3 + odd) * float(not glass)).normalized()
	upper = upper.slerp((Vector3.UP + aim * (0.4 - 0.6 * pulls - 0.25 * slips) * float(not glass)).normalized(), holds).slerp(Vector3.UP, limp) # and on the edge
	var elbow: Vector3 = h.at + upper * (ELBOW + (0.12 * pulls + 0.08 * slips) * holds * (1 - limp) * (1 if not glass else -1) - sunk)
	var rise := clampf((h.at.y + 0.17 - elbow.y) / FOREARM, -0.7, 0.7)
	fore = fore.slerp(aim * sqrt(1 - rise * rise) + Vector3.UP * rise if not glass else (Vector3.UP + aim * 0.25).normalized(), holds).slerp(Vector3.UP, limp)
	fist = fist.slerp((aim + Vector3.DOWN * (0.3 + 0.25 * pulls + 0.1 * sin(on * 7 + odd))).normalized() if not glass else Vector3.UP, holds).slerp(Vector3.UP, limp)
	var wrist := elbow + fore * FOREARM
	var front: Vector3 = Vector3.UP * 0.6 - h.way
	bends(h.claw, [[wrist, fist, front], [wrist, fore, front], [elbow - upper * UPPER, upper, front], [elbow - upper * UPPER * 1.9, upper, front]])
	if h.clods and (holds > 0.5) != h.slams and back == 0: # crumbs fly from the edge, and fall into the hole when the hand slips
		h.slams = holds > 0.5
		if h.slams:
			arena.play("palm_dirt", wrist + fist * 0.2, randf_range(0.79, 1.18))
		else:
			arena.play("slip_dirt", h.at + Vector3.UP * 0.15, randf_range(0.82, 1.17))
		arena.only_here(arena.burst.bind(wrist + fist * 0.2 if h.slams else h.at + Vector3.UP * 0.15, Color("2f2015"), 9, 0.06))
	for c: Array in h.clods: # the arm pushes the earth aside, and behind the arm the earth falls after
		c[3] = lerpf(c[3], (upper * 0.7 + fore * 0.5).dot(c[1]), 0.25)
		c[0].transform = Transform3D(Basis(Vector3.UP.cross(c[1]), c[3] * 1.1) * c[2], h.at + c[1] * (0.19 + 0.1 * maxf(c[3], 0)) + Vector3.UP * (lerpf(-0.28, 0.04, minf(on / 0.14, 1) * (1 - smoothstep(0.75, 1, back))) + 0.06 * c[3]))

# The earth that the arm pushes up, where the arm comes out of the ground: [clod, on which side of the arm, how the clod is turned, how hard the arm pushes].
func earth(claw: Node3D, foot: Vector3) -> Array:
	var clods := []
	for k in 6:
		var clod: MeshInstance3D = Arena.mesh_box(Vector3(randf_range(0.14, 0.24), randf_range(0.1, 0.18), randf_range(0.14, 0.24)), arena.dirt, foot + Vector3.DOWN)
		claw.add_child(clod)
		clods.append([clod, Vector3.RIGHT.rotated(Vector3.UP, (k + randf() * 0.6) * TAU / 6), Basis.from_euler(Vector3(randf_range(-0.5, 0.5), randf() * TAU, randf_range(-0.5, 0.5))), 0.0])
	return clods

# Every hand goes back to where the hand came from: into the earth, over the edge, away from the glass. At once: the floor is gone.
func let_go(at_once := false) -> void:
	for h in hands:
		if at_once or not h.there:
			h.claw.queue_free()
		elif h.left < 0:
			h.left = clock
	hands.assign(hands.filter(func(h: Dictionary) -> bool: return not h.claw.is_queued_for_deletion()))

# Each hand slams down, feels about, and goes back when the rest of the zombie comes. Never just gone (the user).
func grasp() -> void:
	var on := clock - began
	for h: Dictionary in hands.duplicate():
		if h.left < 0 and h.there and (on > h.goes or not dark and mood != "feint"):
			h.left = clock
			arena.play("fist_earth" if h.clods else "fist_recedes", h.at, randf_range(0.8, 1.13))
		if h.left < 0 and (on < h.up or not dark and mood != "feint"):
			continue
		var back := clampf((clock - h.left) / GOES_BACK, 0, 1) if h.left >= 0 else 0.0
		if back >= 1:
			h.claw.queue_free()
			hands.erase(h)
			continue
		if not h.there:
			h.there = true
			h.claw.show()
			arena.play("rush_palm", h.at, randf_range(0.7, 0.95), -2)
		feels(h, on - h.up, back)

# The zombies come.
func flood() -> void:
	breathing = 0.0
	arena.play("rush_front", arena.player.position + side * 9 + Vector3.UP)
	arena.play("many_throats", arena.player.position + side * 15 + Vector3.UP)
	arena.player.rattle(0.55)
	if flavour == "brute":
		arena.play("rush_brute", arena.player.position + side * 13 + Vector3.UP * 2)

# No other zombie is to come, so a zombie that is left has nothing to wait for.
func all_storm() -> void:
	flavour = ""
	for e in arena.get_tree().get_nodes_in_group("enemies"):
		if e.kind in PLAIN and not e.lurks:
			e.storms = true
			if e.casting >= 0 and e.lives_here(): # in the middle of a ritual, that would have no end
				e.stop_casting()

# The zombies are only ordinary zombies again.
func calm_down() -> void:
	flavour = ""
	for e in arena.get_tree().get_nodes_in_group("enemies"):
		if e.storms:
			e.storms = false
			e.pacing_left = randf_range(1, 4)

func exhale() -> void:
	arena.horde.lets_go()
	if not dark:
		return
	dark = false
	breathing = 0.0
	shaken = 1.0
	arena.play("rush_out")
	for l in lamps: # the lamps next to the player first
		if l.out or l.turns < INF:
			l.turns = clock + 0.3 + (l.at - from).length() * 0.07 + randf() * 0.3
			l.to = true

func show_breath(delta: float) -> void:
	hush = move_toward(hush, float(breathing > 0), delta * (1.4 if breathing > 0 else 2.2))
	cuts = move_toward(cuts, float(dark), delta * (0.62 if not dark else 1.2 / breath if breathing > 0 else 6.0))
	var gloom := 0.0
	if dark:
		gloom = 1.0 if not arena.goal and not arena.shell else 0.7 # inside there'd be nothing left to see by
	elif is_instance_valid(last_one) and last_one.final: # there's only one light then
		gloom = 0.8
	elif bell and bell.left > 0:
		gloom = 0.55
	elif arena.rest.looms():
		gloom = 0.6
	elif arena.slab and arena.slab.is_falling(): # and the light under the hole shines all the more
		gloom = 0.85
	var was := dusk
	dusk = move_toward(dusk, gloom, delta * (0.42 if gloom > dusk else 0.6))
	looks -= delta
	heed = move_toward(heed, float(looks > 0), delta * 3)
	shaken = move_toward(shaken, 0, delta / 5.5)
	dip = move_toward(dip, 0, delta * 3.5)
	if dusk != was:
		dim_candles()
	if (dusk != was or dusk > 0.3) and Engine.get_physics_frames() % 6 == 0:
		for e in arena.get_tree().get_nodes_in_group("enemies"):
			if e.kind in PLAIN and e.eyes:
				e.usual_eyes()
	if shaken > 0 and arena.player.reloading > 0: # the player tries to load the gun
		arena.player.wrist.speed += Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1.4)) * 0.55 * shaken
		arena.player.arms.speed += Vector3(randfn(0, 1), randfn(0, 1), 0) * 0.035 * shaken
	if hands:
		grasp()
	if breathing > 0 and flavour == "brute" and fmod(breath - breathing, 0.72) < delta: # something heavy is on the way
		arena.player.rattle(0.2 + 0.35 * (1 - breathing / breath))
		arena.play("rush_heel", from + side * (9 + 8 * breathing / breath), 0.91)
	if breathing > 0:
		if Engine.get_physics_frames() % 8 == 0: # and a zombie that has just got up
			listen_to(from + heeds * 30 + Vector3.UP * 2, breathing)
		breathing -= delta
		arena.only_here(stir)
	burn()
	if is_instance_valid(last_one):
		show_last()

# Every candle goes down too.
func dim_candles() -> void:
	for of: Array in Arena.Dressing.candles:
		var m: Arena.Paint = Arena.Dressing.candles[of]
		m.emission_energy_multiplier = of[1] * (1 - dusk * 0.93)
		m.albedo_color = Color(of[0]).darkened(dusk * 0.85)
	for l: Light3D in arena.get_tree().get_nodes_in_group("candles") if arena else []:
		l.light_energy = l.get_meta("power") * (1 - dusk * 0.93)

# The player is dead, and the dark isn't the player's trouble any more: from the grave the player always sees the moon. The next run has all the candles.
func fade(delta: float) -> void:
	if dark or hands or dusk > 0 or hush > 0 or cuts > 0:
		dark = false
		breathing = 0.0
		let_go(true)
		hush = move_toward(hush, 0, delta * 2)
		cuts = move_toward(cuts, 0, delta)
		dusk = move_toward(dusk, 0, delta * 1.4)
		dim_candles()

# Wherever a zombie is about to come in.
func stir() -> void:
	var on := 1 - breathing / breath
	if on < 0.25 or spots.is_empty():
		return
	var step := Engine.get_physics_frames()
	for i in spots.size():
		if (step + i * 7) % 9:
			continue
		var at: Vector3 = spots[i][1]
		match spots[i][0]:
			"grave": # the earth moves
				var earth = arena.burst(at + Vector3(randf_range(-0.35, 0.35), 0.12, randf_range(-0.5, 0.5)), Color("2f2015"), int(3 + on * 7), 0.07)
				earth.direction = Vector3.UP
				earth.spread = 30
				earth.slowest = 0.8
				earth.fastest = 1.2 + on * 2.6
				earth.life = 0.7
			"roof": # dust
				var from_there := at + Vector3(randf_range(-0.8, 0.8), Arena.WALL_H - 0.1, randf_range(-0.8, 0.8))
				var dust = arena.burst(from_there, Color(arena.shell.look.stone).lightened(0.2) if arena.shell else Color.GRAY, 8, 0.055)
				dust.direction = Vector3.DOWN
				dust.spread = 12
				dust.slowest = 0.2
				dust.fastest = 1.8
				dust.life = 1.0
				if randf() < 0.05:
					arena.play("gravel_rain", from_there, 1.3, -4)
			"edge": # a hand has hold of the edge from the other side
				var grit = arena.burst(at + Vector3(randf_range(-0.6, 0.6), 0.05 + Arena.PARAPET_H * float(not (arena.rift and arena.rift.is_open())), randf_range(-0.6, 0.6)), Color("6a665e"), 5, 0.055)
				grit.direction = Vector3.UP
				grit.fastest = 2.2
				grit.life = 0.6
				if randf() < 0.05:
					arena.play("wrong_side", at + Vector3.UP, 1.35, -5)
			"deck": # rust, and something heavy crawling up there
				var rust = arena.burst(at + Vector3(randf_range(-0.7, 0.7), Arena.Rig.HIGH - 0.1, randf_range(-0.7, 0.7)), Color("7a4a26"), 6, 0.05)
				rust.direction = Vector3.DOWN
				rust.spread = 14
				rust.slowest = 0.2
				rust.fastest = 1.6
				rust.life = 0.9
				if randf() < 0.05:
					arena.play("rush_hinge", at + Vector3.UP * 3, 1.3, -6)
			"window": # hands on the glass
				if randf() < 0.12:
					arena.play("glass_hands", at + Vector3.UP * 2, 0.8, 2)
	if randf() < 0.03:
		var i := randi() % spots.size()
		if spots[i][0] == "grave":
			arena.play("rush_grave", spots[i][1], 0.8, -7)

# --- Lamps ---

func burn() -> void:
	for l in lamps:
		if l.turns < clock:
			var since: float = clock - l.turns
			if since - get_physics_process_delta_time() <= 0:
				if arena.crane:
					arena.play("cage_spark" if l.to else "cage_dark", l.at, randf_range(0.89, 1.13))
				else:
					arena.play("light_eaten" if not l.to else "light_finds", l.at, randf_range(0.8, 1.15), 2 if not l.to else -3)
				if not l.to:
					arena.only_here(arena.burst.bind(l.at, Color("ffd890"), 16))
			if l.to and since < arena.city.Bolt.WAKES: # the lamp stutters
				light(l, arena.city.Bolt.wakes(hash(l.at), since))
			elif not l.to and since < 0.4: # and struggles on the way out
				light(l, float(sin(since * 61 + l.at.x) > -0.2))
			else:
				l.out = not l.to
				l.turns = INF
				light(l, float(l.to))
		elif (dip > 0 or l.get("dips", false)) and not l.out: # once more at the end, or the lamp stays held for good
			l.dips = dip > 0
			light(l, 1 - dip * 0.75)

func light(l: Dictionary, much: float) -> void:
	var lamp: Variant = l.light if not l.has("inside") else l.inside.light
	if not is_instance_valid(lamp) or arena.haunt and arena.haunt.holds(lamp): # the tower has a hand around the lamp
		return
	if much < 0.99:
		held[lamp] = true
	else:
		held.erase(lamp)
	if l.has("inside"):
		arena.shell.douse(l.inside, much)
	elif is_instance_valid(l.light):
		l.light.light_energy = l.full * much
		for shine_mesh: MeshInstance3D in [l.shine] + l.light.get_meta("and", []):
			shine_mesh.material_override = l.look if much > 0.4 else arena.slate

func is_out(lamp: OmniLight3D) -> bool:
	return lamps.any(func(l: Dictionary) -> bool: return l.out and (l.light if not l.has("inside") else l.inside.light) == lamp)

# All lamps at once, because the player is elsewhere.
func relight() -> void:
	dark = false
	breathing = 0.0
	spots = []
	let_go(true)
	looks = 0.0
	shaken = 0.0
	lamps.clear()
	held.clear()

# --- The last one ---

func pick_last() -> void:
	for e in arena.get_tree().get_nodes_in_group("enemies"):
		if e.health > 0 and not e.is_queued_for_deletion() and e.rising <= 0 and not e.parts and e.frozen <= 0:
			last_one = e
			if arena.coop:
				arena.coop.net.tell("last", [e.tag])
			turn_last(e)
			return

# The last zombie gets everything the others had. Only the owner's machine moves the last zombie, but every player sees the last zombie.
func turn_last(e: Node3D) -> void:
	last_one = e
	drinks.clear()
	for l in lamps: # every lamp there is
		if l.turns == INF and not l.out:
			l.turns = clock + randf() * 0.25
			l.to = true
	arena.play("swallows_all", e.position + Vector3.UP * 1.5)
	if e.kind not in PLAIN:
		if e.lives_here() and e.kind == "brute":
			e.health = mini(e.health, int(e.max_health * e.BRUTE.rage)) # the brute gets furious
		return
	e.final = true
	e.stiff = false
	e.lame = -1
	e.carry = 0
	e.pacing = 1.1
	e.pacing_left = INF
	e.called = Vector3.INF
	ember = Arena.lamp_of(Color("ff2410"), 8.5, 0.0, Vector3(0, 1.1, 0))
	e.body.add_child(ember)
	e.speed = MAD.crawl if e.crawling else maxf(e.speed, MAD.speed) # on every machine, because the zombie may turn to another player
	if e.lives_here():
		e.swallows = REARS
		e.harks = 0.0
		e.lost = 0.0
		e.health += int(e.max_health * (MAD.health - 1))
		e.max_health = maxi(e.max_health, e.health)
		e.excite(1.0)

# The last zombie bends over backwards and takes everything in. Moves the zombie instead of the zombie's own step.
func rear(e: Node3D, delta: float) -> void:
	e.swallows -= delta
	var k := clampf(1 - e.swallows / REARS, 0, 1)
	e.velocity = Vector3(0, e.velocity.y - 18 * delta, 0)
	e.move_and_slide()
	e.face(arena.player.position - e.position, delta)
	e.shamble(0.0)
	var up := smoothstep(0.0, 0.22, k) * (1 - smoothstep(0.86, 1.0, k))
	var shiver := sin(clock * 71) * 0.07 * up
	e.turn(0, 0.8 * up + shiver, sin(clock * 9) * 0.12 * up, shiver, 0.5)
	e.turn(1, 0.95 * up, sin(clock * 23) * 0.25 * up, 0, 0.5)
	for n in 2:
		var out := n * 2 - 1.0
		e.turn(3 + n * 2, 0.5 + shiver * 2, 0, out * (0.3 + 1.35 * up), 0.5)
		e.turn(8 + n * 2, 0.35 + shiver * 3, 0, 0, 0.5)
	if e.swallows <= 0:
		arena.play_for_all("last_cry", e.position + Vector3.UP * 1.5, e.throat)
		e.trunk.speed += Vector3(-9, 0, 0)
		e.attack = 0.2
		for i in 20:
			var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 20)
			var ring = arena.burst(e.position + way * 0.5 + Vector3.UP * (0.15 + i % 2 * 1.1), Color("ff2a10") if i % 2 else Color("3a2620"), 8, 0.07 if i % 2 else 0.2)
			ring.shine = 2.0 * float(i % 2)
			ring.direction = way + Vector3.UP * 0.1
			ring.spread = 9
			ring.slowest = 4
			ring.fastest = 13
			ring.damping = 12
			ring.gravity = 0.3
			ring.life = 0.9
			ring.shrinks = true

# What the other zombies had runs into the last zombie, and then the last zombie comes with all of the light burning in the zombie's back.
func show_last() -> void:
	var e := last_one
	if e.health <= 0 or not is_instance_valid(ember):
		return
	var taking: bool = not e.has_meta("full")
	ember.light_energy = move_toward(ember.light_energy, 7.0 if taking else 4.0 + sin(clock * 17) * 1.2, 0.1)
	if taking and ember.light_energy >= 6.9:
		e.set_meta("full", true)
		arena.player.rattle(0.5)
	if e.skin and e.frozen <= 0: # the zombie glows from inside, and is bigger than before
		e.skin.emission = Color("ff1406")
		e.skin.emission_energy_multiplier = ember.light_energy * 0.045
	if e.size < MAD.size:
		e.size = minf(e.size + 0.004, MAD.size)
		e.body.scale = Vector3.ONE * e.size
		if not e.crawling and not e.hull.disabled:
			e.hull.shape.height = 1.8 * e.size
			e.hull.position.y = 0.9 * e.size
	var step := Engine.get_physics_frames()
	var heart: Vector3 = e.middle()
	if taking and step % 3 == 0:
		arena.only_here(func() -> void:
			for way: PackedVector3Array in ways_to_last(heart):
				for k in way.size() - 1: # from corner to corner, each stretch a little later than the stretch before
					if step - drinks_since < k * 9:
						break
					var to := way[k + 1] - way[k]
					for big: bool in [false, true] if way.size() == 2 else [(step / 3 + k) % 2 == 0]:
						var run = arena.burst(way[k], Color("c81408") if big else Color("ff3a1a"), 3 if big else 6, 0.1 if big else 0.05)
						run.direction = to.normalized() + Vector3.UP * 0.05 * float(way.size() == 2)
						run.spread = 4
						run.life = 0.5 if way.size() == 2 else 0.36
						run.slowest = to.length() * (1.7 if way.size() == 2 else 1.9)
						run.fastest = to.length() * (2.5 if way.size() == 2 else 2.75) # and never further than the corner
						run.gravity = 0.0
						run.shine = 1.6)
	elif not taking and step % 4 == 0:
		arena.only_here(func() -> void: # the zombie steams
			var smoke = arena.burst(heart + e.basis.z * 0.25 + Vector3.UP * randf_range(-0.4, 0.4), Color("5a0a06"), 5, 0.13)
			smoke.direction = Vector3.UP + e.basis.z
			smoke.fastest = 1.6
			smoke.gravity = 1.4
			smoke.life = 0.8
			smoke.shrinks = true
			var glow = arena.burst(heart + e.basis.z * 0.2, Color("ff4a1a"), 3, 0.045)
			glow.direction = Vector3.UP
			glow.fastest = 2.4
			glow.gravity = 1.0
			glow.shine = 3.0)

# How the blood gets from each body, and out of the floor, to the last zombie: around walls, crates and stands, never through (the user), as the
# summoner's threads go. Worked out again now and then, because the last zombie moves.
func ways_to_last(heart: Vector3) -> Array:
	var step := Engine.get_physics_frames()
	if not drinks or step - drinks_at > 24:
		drinks_at = step
		if not drinks:
			drinks_since = step
		drinks.clear()
		var all: Array = arena.get_tree().get_nodes_in_group("bodies").filter(func(b: Node3D) -> bool: return b.parts and b.position.distance_to(heart) < 30).map(func(b: Node3D) -> Vector3: return b.parts[0].position)
		for tries in 20: # and out of the floor
			if all.size() >= 5:
				break
			var at := heart + Vector3(randfn(0, 3), -1.0, randfn(0, 3))
			if arena.ray(at + Vector3.UP * 0.5, heart, Arena.WORLD).is_empty():
				all.append(at)
		for at: Vector3 in all.slice(0, 9):
			var from := at + Vector3.UP * 0.35
			drinks.append(PackedVector3Array([from] + Arena.Rites.around(arena, from, heart, Vector3(at.x, arena.floor_y(maxi(arena.wave, 1)), at.z)) + [heart]))
	return drinks

# Everything the last zombie took comes out again.
func died(e: Node3D) -> void:
	if not e.final:
		return
	e.final = false
	Arena.rid(ember)
	arena.player.rattle(0.7)
	if not arena.quiet: # or the player who killed the zombie says how the body came apart
		e.blow_apart.call_deferred(1.0)
	for k in 5:
		arena.spray(e.middle(), Vector3(randfn(0, 1), randf_range(0.6, 1.6), randfn(0, 1)).normalized(), 3.0)
	arena.play("last_burst", e.position)

# --- The bell ---

# The bell swings, and a zombie that isn't part of the bet stays away.
func calls() -> bool:
	return bell != null and bell.left > 0

# What a machine that shoots for the player leaves out: calling the zombies is up to the player.
func deaf() -> Array[RID]:
	var all: Array[RID] = []
	if bell:
		all.append(bell.hard.get_rid())
	return all

# And an explosion that isn't your doing.
func deafened(what: Callable) -> void:
	deafens = true
	what.call()
	deafens = false

# A blow with whatever is in your hands, as far as that.
func swung(reach: float) -> void:
	if not bell:
		return
	var off: Vector3 = bell.middle() - arena.player.camera.global_position
	if off.length() < reach and (off * Vector3(1, 0, 1)).normalized().dot(-arena.player.basis.z) > 0.2:
		bell.struck(bell.middle() - off.normalized() * 0.3, -arena.player.basis.z)

# A player hit the bell. With friends, the leader says when the ring counts.
func ring() -> void:
	if not bell or bell.rung or bell.dumb or arena.next:
		return
	if not leads():
		arena.coop.net.tell("want_bell", [arena.wave])
		return
	arena.to_spawn += ceili((arena.to_spawn + arena.alive) * Bell.MORE)
	var many: int = arena.to_spawn + arena.alive
	var secs := Bell.LONG + Bell.EACH * many
	if arena.coop:
		arena.coop.net.tell("wave", [arena.wave, arena.to_spawn]) # that there are more now: nobody comes for a while, who'd bring the number along
		arena.coop.net.tell("bell", [arena.wave, secs])
	mood = "bell"
	t = 0.0
	left_in = arena.to_spawn
	crowd = left_in
	broken_at = 1
	flavour = ""
	arena.timer = maxf(arena.timer, Bell.LISTENS) # with a KABOOM on the way no zombie comes until the player is on both feet
	ways = spread(many)
	used = 0
	rings(secs)

# From everywhere around the bell at once, because the bell was warning enough, but never right beside the player.
func spread(many: int) -> Array[Dictionary]:
	var chosen: Array[Dictionary] = []
	var all := gather()
	for w in all:
		w.far = w.at.distance_to(bell.under()) + randf() * 9
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.far < b.far)
	for w in all:
		if chosen.size() >= clampi(many, 6, 18):
			break
		if (w.how not in ["roof", "deck"] or chosen.filter(func(c: Dictionary) -> bool: return c.how == w.how).size() < 4) and chosen.all(func(c: Dictionary) -> bool: return c.at.distance_to(w.at) > APART):
			chosen.append(w)
	return chosen

# On every machine.
func rings(secs: float) -> void:
	if not bell:
		return
	exhale() # whatever was about to come from one side comes from all sides
	shaken = 0.0
	breathing = 0.0
	told = true
	t = 0.0
	mood = "bell" # friends as well, for what the bell looks like
	bell.swing(secs)
	if arena.player.health > 0 and arena.player.camera.global_position.distance_to(bell.middle()) < 5: # right beside your head
		arena.player.neck.speed += Vector3(1.5, 0, 0)
	heeds = ((bell.global_position - arena.player.position) * Vector3(1, 0, 1)).normalized()
	looks = Bell.LISTENS + 0.6
	listen_to(bell.middle(), Bell.LISTENS + 0.3)
	for e in arena.get_tree().get_nodes_in_group("enemies"):
		came(e)
	arena.hud.announce("YOU'VE CALLED EVERY ENEMY\nkill all enemies before the bell hangs still")

# --- For a friend who comes in the middle of a fight ---

func state() -> Dictionary:
	return {mood = mood, tide = tide, whole = whole, from = from, side = side, other = other_side, dark = dark, flavour = flavour,
		last = last_one.tag if is_instance_valid(last_one) and last_one.health > 0 else 0, bell = [bell.rung, bell.dumb, bell.left, bell.total] if bell else [], won = won,
		tides = tides, feints = feints, horde = arena.horde.about(), breath = [breath, breathing], stirs = spots if breathing > 0 else []}

func hear_state(s: Dictionary) -> void:
	hear_bell(s.get("bell"))
	if arena.next: # the fight is over, and what's left is the bell
		return
	if not Arena.Coop.fits([s.get("mood"), s.get("tide"), s.get("whole"), s.get("from"), s.get("side"), s.get("other"), s.get("dark"), s.get("flavour"), s.get("last")], [TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_BOOL, TYPE_STRING, TYPE_INT]):
		return
	mood = s.mood
	tide = s.tide
	whole = s.whole
	if Arena.Coop.fits([s.get("tides"), s.get("feints")], [TYPE_INT, TYPE_INT]): # the player may have to go on with the fight
		tides = clampi(s.tides, 0, 40)
		feints = s.feints
	from = s.from
	side = s.side
	other_side = s.other
	flavour = s.flavour
	arena.horde.joins(s.get("horde"))
	if s.dark:
		dark = true
		heeds = side
	var secs: Variant = s.get("breath")
	if s.dark and secs is Array and Arena.Coop.fits(secs, [TYPE_FLOAT, TYPE_FLOAT]) and secs[1] > 0 and Arena.Coop.are_places(s.get("stirs")): # the zombies are about to come
		breath = clampf(secs[0], 0.5, 14)
		breathing = clampf(secs[1], 0, breath)
		began = clock - (breath - breathing)
		looks = breathing + 2.0
		spots = []
		let_go(true)
		reach_up(s.stirs)
		eats_light()
	elif s.dark:
		for l in lamps:
			if lies_there(l.at):
				l.out = true
				light(l, 0.0)
	for e in arena.get_tree().get_nodes_in_group("enemies"):
		came(e)
	if s.last and arena.coop.roll.has(s.last):
		turn_last(arena.coop.roll[s.last])

func hear_bell(rings: Variant) -> void:
	if bell and rings is Array and Arena.Coop.fits(rings, [TYPE_BOOL, TYPE_BOOL, TYPE_FLOAT, TYPE_FLOAT]):
		if rings[2] > 0:
			bell.swing(clampf(rings[3], 1, 999))
			bell.left = clampf(rings[2], 0.1, rings[3])
		bell.rung = rings[0]
		bell.dumb = rings[1]
		bell.clapper.visible = not bell.dumb

# --- For the console ---

func cheat(what: String) -> String:
	if not leads():
		return "Only the player who has been here longest can do that"
	match what:
		"above":
			if not arena.next:
				return "Clear the floor first"
			if (arena.wave + 1) % Arena.BOSS_EVERY == 0:
				return "Never before a boss"
			above.stay = true
			above.begin(3, 4.5, true)
			return "Listen"
		"bell":
			if not bell:
				return "There's none on this floor"
			bell.rung = false
			bell.dumb = false
			ring()
			return "All enemies"
		"last":
			for e in arena.get_tree().get_nodes_in_group("enemies"):
				if e.kind in PLAIN:
					e.unearth()
					turn_last(e)
					return "That one"
			return "No enemy here can be the last enemy"
		"horde":
			if arena.next or arena.to_spawn <= 0 or arena.goal:
				return "Not on this floor, or no enemies left to come"
			if not arena.horde.is_ready():
				arena.horde.prepare()
				return "The horde is on the way. Once more in a few seconds"
			mood = "lull"
			arena.timer = 0.0
			feint = false
			flavour = "horde"
			breathe_in(tide_size(), breath_of(), true)
			return "Look over the edge" if arena.horde.is_there() else "No side of this floor is wide enough"
		"tide", "feint", "runners", "crawlers", "brute":
			if arena.goal:
				mood = "stream"
				surge(8)
				return "The enemies have heard the noise"
			if arena.next or arena.to_spawn <= 0:
				return "No enemies left to come"
			mood = "lull"
			arena.timer = 0.0
			plan()
			feint = feint or what == "feint"
			if what in ["runners", "crawlers", "brute"]:
				flavour = what
			breathe_in(tide_size(), breath_of())
			return "Listen"
	return ""
