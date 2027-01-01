extends RefCounted
# How the player dies: one chain, as long as the tower is high, and the player can fight in every part of the chain.
#   drags   the blow that should have killed the player puts the player on the floor, and a zombie takes the player by the ankle (hauler.gd) and drags the player
#           to the edge, or to an open grave. The distance left is the player's time. Shoot the zombie, kick the zombie (V), hold on to something (F).
#           A brute nearby takes the player from the zombies (brute_haul.gd): faster, harder, and at the end the brute throws the player (`slung`)
#   heaves  over the edge, and that is the end (the user, 2026-12-27): no ledge, no window, no hook, only the fall into the grave (`doomed`). Only with friends in
#           the game does the player's hand still catch the edge (edge.gd), because a friend can come
#   falls   when the player went over the edge in any other way: past the player's own tower (facade.gd). Steer to the wall (WASD), drag a hand down the wall (F), and go in through a window
#   sinks   into the grave, whose bottom gives way
#   and then the player is one floor further down, in the dark, with the enemies the player left there (memory.gd, vigil.gd), and the stairs are open.
# Miss the window and you land in your own grave (grave.gd). Each time costs more than the last, and the third fall has no window, until
# a boss is dead. The floor above is as the player left the floor when the player comes back (`owed`, `settled`). `edge.how` is "falls" as long as the player falls, so the player's eyes, arms and legs hang from `edge.eyes`; `me.position` stays
# where you went over, until you're somewhere else.

const Arena := preload("res://game/arena.gd")
const Hauler := preload("res://game/hauler.gd")
const BruteHaul := preload("res://game/brute_haul.gd")
const Facade := preload("res://game/facade.gd")
const Wounds := preload("res://game/wounds.gd")
const FLAT := Vector3(1, 0, 1)
const TAKES := {usual = 6.8, least = 0.85, most = 2.0} # seconds to where the zombies drag the player, and how slow and fast the zombies can be, in m/s
const NEAR := 4.5 # metres the way should be at least
const FAR := 17.0
const WAYS := {usual = {near = NEAR, best = 8.5, far = FAR, grave = 8.0, digs = 12.0}, brute = {near = 7.5, best = 16.0, far = 27.0, grave = 13.0, digs = 19.0}} # metres to the edge and to a grave: a brute is more than twice as fast, so a brute has to go further, or the player has no time
const BRUTE := {usual = 4.5, least = 2.2, most = 5.0, slides = 6.8, tows = 10.0, holds = 0.5, rakes = 0.8, again = 0.4} # as TAKES. slides: metres a second in the middle of a pull. holds: share of the time the player can hold on. again: seconds until the next brute is looked for
const TOWED := 1.62 # metres from your hips to the one who has you
const LEG := 0.77 # from your hips to your ankle
const SHORTER := 0.55 # metres less of that along the floor for each metre the ankle is lifted
const SLIDES := 5.0 # metres a second, and nobody drags you any faster
const BACK := 0.5 # and from there to your eyes
const SEES := 1.5 # seconds until the first zombie bends down for the player's boot. The player's eyes are open by then, and the zombie has all the time in the world
const FREES := 1.75 # seconds with nobody on your leg until you're up
const COMING := 5.0 # and no zombie this near on the way to the leg
const NEXT := [0.4, 0.3, 0.2] # seconds until the next zombie comes for the leg, the first time in a run, the second, the third
const HANDS := [3, 5, 7] # so many zombies come, one after another
const PRINTS := 60 # steps you leave blood behind after you've lost a boot
const FREE_WITH := [0.4, 0.3, 0.25] # of your health, the first time, the second and so on
const ROOM := {near = 4.5, far = 8.0} # metres: a zombie that close when the player tears loose is thrown over, and the other zombies stagger
const ENOUGH := 2 # times on one floor. After that the zombies make the dragging short
const GRIPS := {holds = [2.0, 1.4, 1.0, 0.7, 0.5], rakes = 0.95, slows = 0.4, again = 0.55} # seconds you can hold on to something, less each time; how long your hand rakes over the floor and how fast you still go; and seconds in between
const KICKS := 0.55 # seconds between two
const HANGS := {grip = [0.36, 0.28, 0.22], health = 12} # what you have left at the edge
const DROP := 15 # health the player loses by dropping down a shaft on purpose
const PRICE := [0.34, 0.2] # of your health you come to with: after the first fall, and the second
const SINKS := {bottom = 2.1, over = 2.75, deep = 0.42} # seconds in the grave until the bottom gives way, and until the player is out of the grave, and metres the player lies under the floor. Any deeper and the player would see the floor from below
const LIES_SHUT := 2.1 # of what fall.gd does when you land on your back: from there your eyes are shut for another moment
const RISES := [6, 8, 10] # how many get up down there, if nobody lies there
var in_a_grave := 0.4 # how often the player falls into a grave and not through a window, in a building
const CRADLE := 4.6 # metres under the edge the cradle hangs
const HAULS := 1.1 # metres a second one friend pulls the player up
const SWEEPS := 1.7 # seconds to the edge when all players are down, however far the edge is, so that all players fall at the same time
const BESIDE := 1.9 # metres between two of you then: near enough to see each other's face, and not inside each other
const THROWN := 5.8 # metres a second away from the wall, when your hand comes off
const UNSEEN := 3.2 # seconds of a fall in which no window comes
const LOST := 1.25 # seconds before the player can do anything about the fall
const BRAKES := 20.0 # how hard your glove does, in m/s²
const GLOVE := 2.4 # seconds until there's nothing left of yours
const INTO := {glass = 0.15, black = 0.4, over = 0.66} # seconds from there: the player's boots meet the pane, the player's head the floor, and the picture is gone
const DARKNESS := 15.0 # seconds down there until the stairs come down, or until half of the enemies are dead again
const FASTEST := 33.0 # you fall
const PIPE := 0.95 # metres from the middle of the shaft of an oil rig: the drill, and a player's shoulder
const SLOW := 9.5 # and no faster than this into a window
const TOUCH := 0.62 # metres from the wall to your eyes

const SHOOT := ["Shoot the enemy off your leg", "Shoot the arm off the brute"]

var me: CharacterBody3D
var arena: Node3D
var how := "" # drags, heaves, slung, hangs, falls, sinks
var t := 0.0
var tough := false # with a DEAD MAN'S GRIP. The grip goes with the player's other sodas, but not before the dragging is over
var astray := 0.0 # seconds on your back with nobody there
var doomed := false # thrown off by the enemies that dragged the player
var cast_off := false # out of the iron coffin that fell off the tower: only the hook saves the player (overboard.gd)
var fallen := 0 # how often in this run, until a boss is dead
var on_floor := 0
var on_this := 0 # and on this floor
var times := 0 # how often zombies have had the player by the leg, until a boss is dead
# While zombies drag the player
var haulers: Array[Hauler] = []
var way := Vector3.FORWARD # from your head to your boots
var goal := {} # what: edge or grave, at, points: the way there, long, and the edge data
var next_one := 0.0
var came := 0 # how many have
var bruted := false # a brute has had a go at the player: only one each time
var brute_in := 0.0 # seconds until the player's surroundings are looked over for a brute again
var sway := 0.0 # radians a second the player swings round the brute that drags the player
var thud := 0.0 # seconds until a corner can hurt again
var called := false # a zombie that wasn't there before
var had_you := false # and whether one ever did
var free_for := 0.0
var beat := 0.0
var pull := 0.0 # 1 in the middle of a jerk
var fast := 0.0
var pace := 1.0 # metres a second
var strains := 0.0 # 1 while you hold on to something
var held: Variant = null # what that is: where your hand is
var held_for := 0.0
var grips := 0
var rakes := 0.0 # seconds left of your hand on the floor
var hand := Transform3D()
var kicked := 9.0
var boots := [Vector3.ZERO, Vector3.ZERO]
var stub: Array[MeshInstance3D] = [null, null] # a hand that is still round the player's ankle, without the rest of the zombie
var back := 0.0
var bumps := Arena.Player.Spring.new(160, 13)
var yaw_left := 0.0
var pitch_left := 0.0
var turned := 1.0
var stain := Vector3.INF
var over_way := Vector3.FORWARD
var flung := false # by a boss
var lifted := Vector3.ZERO # where the player's eyes were when the zombies heaved the player up
var site: Node # the floor below, once that floor is being built
# While you fall
var off := Vector3.FORWARD # away from the wall
var along := Vector3.RIGHT
var speed := Vector3.ZERO
var start := Vector3.ZERO
var partner: Hauler
var kicks_left := 1
var touching := false # the wall
var slammed := 0.0 # since when the player can touch the wall again, after the zombie went into the wall with the player
var enters := {} # while you're on your way in: t, w the window, from
var slipstream: Node
var rasping: Node
var grinding := 0.0 # 1 while the player's hand drags down the wall
var scraped := 0.0 # seconds of that
var passed := -1
var air_in := 0.0
var turns_down := false
var through := false # there's a floor right under the player: the hole was in the middle
var well := false # down the shaft of a derrick, which has no floor below
var wall: Facade
var front := 0.0 # how far out the wall is, right beside the player
var light: OmniLight3D
var tomb: Node3D # the grave the zombies have opened for the player
var around := {} # which zombies stand at the edge of the grave, and where
var pit: Node3D # and what the grave is like inside
var buried := false # the bottom of the grave held, or the player died in the iron coffin down in the street: the eyes open in the grave down there (grave.gd)
var sunk := 0.0 # metres under the edge you hang in what's left of a window cleaner's cradle, if you have friends
var sinks_at := 0.0 # how fast
var t_up := 0.0
var pullers := {} # and who is hauling you up
var together := false # all of you fall, because nobody was left standing
var gone := false # with friends: the player has fallen off the tower and is dead. No body lies here any more, and the player plays on inside an enemy (soul.gd)
var missed := {} # and who has hit the street already
var spent := false # your arms gave out there
var fellows := [] # everybody who fell with you
var grudge := [] # who has dragged you on this floor
var owed := {} # floor the player fell from: left, how many enemies there were, boss, what share of health the boss had, or 0 if the boss was dead already, and goal, how far the goal had got
var settled := {} # floors you've cleared and been paid for: how many coffins you still had to take there
var returns := {} # what you find up there again, out of `owed`
var opens := -1.0 # seconds until the stairs come down, in the dark
var many_below := 0 # how many were down there
var steps_left := 0 # that you still bleed for
var stood := [true, true]

func _init(player: CharacterBody3D) -> void:
	me = player

# On your back, with your boots in front of you.
func lies() -> bool:
	return how in ["drags", "heaves", "slung", "sinks", "swept"]

func friends() -> bool:
	return arena.coop != null and not arena.coop.net.others().is_empty()

func stage() -> int: # how bad the dragging is by now: 0 the first time
	return clampi(times - 1, 0, 2)

func hands() -> int:
	return 99 if friends() else HANDS[stage()]

# --- The zombies have the player ---

# The blow that should have killed you. Returns false if there's nobody left who could do anything to you: then you just die.
func begins(from: Vector3) -> bool:
	arena = me.arena
	if how or me.suit or arena.over or arena.wave < 1 or arena.collapse or not arena.alive and not arena.still_to_come():
		return false
	var chiefs: bool = arena.boss != null and is_instance_valid(arena.boss) and arena.boss.health > 0
	times += 1
	if on_floor != arena.wave:
		on_floor = arena.wave
		on_this = 0
	on_this += 1
	reset()
	flung = false
	doomed = false
	me.down = true
	me.health = 0 if friends() else 1
	tough = "grip" in me.perks
	me.lose_sodas()
	me.fall.knock_down(me.position - from)
	way = ((from - me.position) * FLAT).normalized() if (from - me.position) * FLAT else -me.basis.z
	how = "drags"
	arena.play("last_blow")
	me.holds.take("ankle", self)
	var beast: CharacterBody3D = brute_near() if not chiefs else null
	goal = far_goal() if beast else {}
	if not goal: # or too near for a brute, and the player would have no time
		beast = null
		goal = nearest_edge(level_of(me.position)) if chiefs else choose(me.position)
	if not goal:
		goal = nearest_edge(level_of(me.position))
	if not goal:
		goal = nearest_edge()
	if not goal: # nowhere to drag you to
		how = ""
		me.down = false
		me.holds.end("ankle")
		return false
	if goal.what != "edge":
		prepare()
	if beast:
		haulers.append(BruteHaul.new(self, beast, 0))
		bruted = true
	sets_pace()
	if chiefs and goal.what == "edge": # a boss doesn't bend down for the player
		thrown_over()
	elif goal.what == "grave":
		opens_grave()
	return true

func sets_pace() -> void:
	var takes: Dictionary = TAKES if not brute() else BRUTE
	pace = clampf(goal.long / takes.usual, takes.least, takes.most) * (0.6 if friends() else 1.0) * (0.75 if tough else 1.0) * (1.0 if friends() else minf(1 + 0.6 * maxi(on_this - ENOUGH, 0), 2.2 if not brute() else 1.3))

# The brute that has the player by the leg, or stands over the player.
func brute() -> BruteHaul:
	return haulers[0] as BruteHaul if haulers and haulers[0].mood != "comes" else null

# A brute that could take the player: near enough, on the player's own floor, and with a way to the player. On a rig, and on a floor that hangs from the crane, there's steel in the way of
# the swing and too little floor, so ordinary zombies drag the player there.
func brute_near() -> CharacterBody3D:
	if bruted or arena.rig or arena.crane or arena.collapse or arena.lean.far > 2 or absf(me.position.y - arena.level.position.y) > 0.6:
		return null
	var best: CharacterBody3D
	var least: float = BruteHaul.SEES
	for e: CharacterBody3D in arena.near(me.position, least):
		var far: float = e.position.distance_to(me.position)
		if far < least and BruteHaul.can(e) and absf(e.position.y - me.position.y) < 1.2 and (far < 3 or range(1, int(BruteHaul.COMES.walk / Arena.CELL)).has(arena.path(e.position, me.position).size())):
			best = e
			least = far
	return best

# A brute has come near while ordinary zombies drag the player. The way begins anew from here, because what is left of the way would be over in a moment.
func brute_takes_over() -> void:
	var beast := brute_near()
	if not beast:
		return
	if route_to(me.position, goal.at, {}).long < BruteHaul.LEAST and not far_goal():
		return
	bruted = true
	haulers.push_front(BruteHaul.new(self, beast, 0 if not haulers.any(func(h: Hauler) -> bool: return h.k == 0) else 1))

# The zombies who had the player fly aside, and don't take the player's boot along.
func throws_off(by: BruteHaul) -> void:
	for h: Hauler in haulers.duplicate():
		if h != by and h.still():
			h.mood = "comes"
			h.let_go()
			h.e.launch((h.e.position - by.e.position) * FLAT + way * -0.5, 8)

# The brute stands over the player.
func clears(by: BruteHaul) -> void:
	by.k = by.arm # the boot on the side of the brute's arm
	came += 1
	var left: float = route_to(me.position, goal.at, {}).long
	var to := far_goal() if left < BruteHaul.LEAST else {}
	if not to:
		goal.long = left
		sets_pace()
		return
	fills_in()
	goal = to
	if goal.what == "grave":
		prepare()
		opens_grave()
	sets_pace()

# Where a brute could drag the player from here, or nothing.
func far_goal() -> Dictionary:
	var to := choose(me.position, true)
	return to if to and to.long >= BruteHaul.LEAST else {}

# The brute's arm is off, and no enemy wants to be the next.
func nobody_else() -> void:
	came = maxi(came, 99)
	for e in arena.near(me.position, ROOM.far):
		if not e.boss and not e.giant and not e.clutch and e.rising <= 0 and not e.lurks:
			e.stagger(((e.position - me.position) * FLAT).normalized(), 6.5)

func reset() -> void:
	t = 0.0
	haulers.clear()
	next_one = 0.0
	came = 0
	bruted = false
	brute_in = 0.0
	sway = 0.0
	thud = 0.0
	called = false
	had_you = false
	free_for = 0.0
	beat = 0.0
	fast = 0.0
	strains = 0.0
	held = null
	grips = 0
	rakes = 0.0
	grinding = 0.0
	slammed = 0.0
	kicked = 9.0
	turned = 1.0
	stain = Vector3.INF
	bumps.at = Vector3.ZERO
	bumps.speed = Vector3.ZERO
	drop_stubs()
	for i in 2:
		boots[i] = me.position + way * LEG

func drop_stubs() -> void:
	for i in 2:
		if stub[i]:
			stub[i].queue_free()
			stub[i] = null

# The floor below is built before the player gets there: already while the zombies drag the player to a grave or a shaft, or else as soon as the player falls.
func prepare() -> void:
	arena = me.arena
	if arena.wave < 2 or no_window() and (well or not me.edge.chosen) or friends() and not together or is_instance_valid(site) and site.number == arena.wave - 1:
		return
	site = arena.mason.ask(arena.wave - 1, {remembered = true, dark = true, ready = true}) # the floor below isn't there before the player can't see the floor below any more

# Now the floor below is there.
func places(soon: float) -> void:
	if is_instance_valid(site) and not site.wanted:
		site.place(soon)
		Arena.Holes.Wreck.shuts(arena)

# Whether the gap is only a hole in the middle, with the rest of the floor on the other side. at: the edge of the hole.
func is_hole(at: Vector3, out: Vector3) -> bool:
	return not is_well(at + out * 0.3) and range(1, 6).any(func(k: int) -> bool: return arena.map.get(arena.cell_of(at + out * (k * 1.8)), " ") not in [" ", Arena.Goals.Bridge.ON])

func no_window() -> bool:
	return doomed or cast_off or well or adrift() or arena.wave < 2 or fallen >= PRICE.size()

# The shaft of an oil rig's derrick goes through the whole tower, so there's no floor below either. The user let go there, landed on the next floor, and that made no sense: the pipe goes straight down.
func is_well(at: Vector3) -> bool:
	return me.arena.rig != null and me.arena.rig.is_well(me.arena.cell_of(at))

# Whether the crane has the floor: then no floor below takes a player who falls, and only the hook saves the player (the user). A player who fell and climbed back up found a floor
# without enemies.
func adrift() -> bool:
	return me.arena.crane != null and me.arena.crane.mood not in ["lands", "down"]

# Where the zombies take the player: the edge, if there's one at the right distance, or else an open grave.
func choose(from: Vector3, far_off := false) -> Dictionary:
	var ways: Dictionary = WAYS.brute if far_off else WAYS.usual
	if level_of(from):
		return along_deck(from, level_of(from))
	var spots := []
	for c: Vector2i in arena.map:
		if not me.edge.stands(c, 0):
			continue
		for to: Vector2i in Arena.Floors.WAYS:
			if arena.map.get(c + to, " ") == " ":
				var out := Vector3(to.x, 0, to.y)
				var at: Vector3 = arena.cell_center(c.x, c.y) + out * 0.5 + Vector3.UP * arena.level.position.y
				var far := ((at - from) * FLAT).length()
				if far > ways.near * 0.8 and far < ways.far and not is_hole(at + out * 0.6, out): # the zombies want to see the player fall all the way
					spots.append([absf(far - ways.best), at, out])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if arena.shell and randf() < in_a_grave:
		var g := digs(from, ways)
		if g:
			return g
	var tries := 0
	for s: Array in spots:
		var e: Dictionary = me.edge.find(s[1], s[2])
		tries += 1
		if e:
			var g := route_to(from, e.foot - e.off * 0.75, {what = "edge", e = e})
			if g.long >= ways.near and g.long < ways.far * 1.3:
				return g
		if tries > 26:
			break
	return digs(from, ways) if not arena.rig and not arena.crane else nearest_edge() # nobody digs a grave in steel, or in a floor that hangs from a crane

# Which walkway of a rig the place is on: 1 above the floor, -1 below the floor, and 0 is the floor, as everywhere else.
func level_of(at: Vector3) -> int:
	if not arena.rig:
		return 0
	var no := clampi(roundi((at.y - arena.level.position.y - 0.4) / Arena.Rig.HIGH), -1, 1)
	return no if no and me.edge.stands(arena.cell_of(at), no) else 0

# On a walkway the zombies stay on the walkway: along the walkway to the nearest place with nothing underneath but the city. If there's none, over
# the railing and down onto the floor, where the dragging goes on.
func along_deck(from: Vector3, no: int) -> Dictionary:
	var best := {}
	var least := INF
	var seen := deck_ways(from, no)
	for c: Vector2i in seen:
		for to: Vector2i in Arena.Floors.WAYS:
			if me.edge.stands(c + to, no):
				continue
			var out := Vector3(to.x, 0, to.y)
			var at: Vector3 = arena.cell_center(c.x, c.y) + out * 0.5 + Vector3.UP * (arena.level.position.y + no * Arena.Rig.HIGH)
			var over: bool = arena.map.get(c + to, " ") == " "
			var what := "side" if not over else "edge" if not is_hole(at + out * 0.6, out) else "shaft"
			var worse: float = absf(seen[c].size() * Arena.CELL - 6.0) + {edge = 0.0, shaft = 5.0, side = 9.0}[what]
			if worse >= least or what == "side" and (no < 0 or arena.map[c + to] not in ".S" or arena.grid.is_point_solid(c + to)):
				continue
			var e: Dictionary = me.edge.find(at, out) if what == "edge" else {foot = at + out * 0.5, off = out}
			if e:
				least = worse
				best = {what = what, e = e, no = no}
	return route_to(from, best.e.foot - best.e.off * 0.75, best) if best else {}

# Every cell of that walkway you can get to without a ramp, and the way there.
func deck_ways(from: Vector3, no: int) -> Dictionary:
	var first: Vector2i = arena.cell_of(from)
	var seen := {first: []}
	var next: Array[Vector2i] = [first]
	while next:
		var c: Vector2i = next.pop_front()
		for to: Vector2i in Arena.Floors.WAYS:
			if c + to not in seen and me.edge.stands(c + to, no) and seen[c].size() < 9:
				seen[c + to] = seen[c] + [c + to]
				next.append(c + to)
	return seen

# A grave that wasn't there before: yours.
func digs(from: Vector3, ways: Dictionary = WAYS.usual) -> Dictionary:
	var free := []
	for c: Vector2i in arena.map:
		if arena.map[c] != "." or Arena.Floors.near_stairs(c) or arena.grid.is_point_solid(c):
			continue
		var at: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * arena.level.position.y
		var far := ((at - from) * FLAT).length()
		if far > ways.near and far < ways.digs:
			var tight: int = Arena.Floors.WAYS.filter(func(to: Vector2i) -> bool: return arena.map.get(c + to, " ") != ".").size()
			free.append([absf(far - ways.grave) + tight * 4 + 3 * int(Arena.Floors.kept_clear(c, arena.wave)), at])
	free.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for f: Array in free.slice(0, 5):
		var g := route_to(from, f[1], {what = "grave"})
		if g.long >= ways.near and g.long < ways.far:
			return g
	return {}

func route_to(from: Vector3, to: Vector3, g: Dictionary) -> Dictionary:
	var points: Array[Vector3] = []
	for c: Vector2i in arena.path(from, to).slice(1) if not g.get("no", 0) else deck_ways(from, g.no).get(arena.cell_of(to), []):
		points.append(arena.cell_center(c.x, c.y))
	if points:
		points.pop_back()
	points.append(to * FLAT)
	var long := 0.0
	var at := from * FLAT
	for p in points:
		long += at.distance_to(p)
		at = p
	g.merge({at = to, points = points, long = long}, true)
	return g

# From where the zombie is now, or from where the player is if the zombie stands in a corner.
func goes_round(from: Vector3) -> void:
	var c: Vector2i = arena.cell_of(from)
	if not arena.grid.is_in_boundsv(c) or arena.grid.is_point_solid(c) or goal.get("no", 0) and not me.edge.stands(c, goal.no):
		from = me.position
	var long: float = goal.long
	goal = route_to(from, goal.at, goal)
	goal.long = long

func nearest_edge(no := 0) -> Dictionary:
	var there: Array = me.edge.nearest(no)
	return route_to(me.position, there[1].foot - there[1].off * 0.75, {what = "edge", e = there[1], no = no}) if there else {}

func lead() -> Hauler:
	for h in haulers:
		if h.mood in ["hauls", "heaves", "slings"]:
			return h
	return null

func on_you() -> int:
	return haulers.filter(func(h: Hauler) -> bool: return h.has_you()).size()

# Which way the zombie goes from there.
func way_on(from: Vector3, near := 0.6) -> Vector3:
	while goal.points.size() > 1 and ((goal.points[0] - from) * FLAT).length() < near:
		goal.points.pop_front()
	var to: Vector3 = (goal.points[0] - from) * FLAT
	return to.normalized() if to.length() > 0.05 else way

func ground_at(at: Vector3) -> float:
	if not arena.rig:
		return arena.level.position.y
	var hit: Dictionary = arena.ray(at + Vector3.UP * 1.2, at + Vector3.DOWN * 2.0, Arena.SOLID)
	return hit.position.y if hit else at.y

func hips() -> Vector3:
	return me.position + way * 0.1 + Vector3.UP * (0.16 + maxf(bumps.at.y, -0.03) - sunken() * 1.25 + lift_up() * float(how == "slung"))

# How far down in your grave you lie.
func sunken() -> float:
	return SINKS.deep * smoothstep(0, 0.42, t) + 9.0 * maxf(t - SINKS.bottom, 0) ** 2 if how == "sinks" else 0.0

# Where the player's ankle is while the zombie has the ankle.
func ankle(i: int) -> Vector3:
	var up := 0.0
	for h in haulers:
		if h.k == i:
			up = maxf(up, h.raises())
	return me.position + way * (0.1 + LEG - SHORTER * up) + way.cross(Vector3.UP) * (0.12 - 0.24 * i) + Vector3.UP * (0.36 + 0.07 * pull + up + lift_up())

func lift_up() -> float:
	return 1.1 * smoothstep(0.1, 0.9, t / Hauler.HEAVES) if how == "heaves" else brute().up if how == "slung" and brute() else 0.0

# You lost a boot, and there's glass everywhere: every step with that foot leaves something behind.
func bleeds_on() -> void:
	for i in 2:
		var down: bool = me.limbs.feet[i].down
		if down and not stood[i] and me.limbs.bare[i] and steps_left > 0:
			steps_left -= 1
			arena.mark(me.limbs.feet[i].at + Vector3.UP * 0.02, Vector3.UP, randf_range(0.2, 0.3), Color("7a0808"), 0.6)
		stood[i] = down

func loses_boot(i: int) -> void:
	if me.limbs.bare[i] or stub[i]:
		return
	var shin: MeshInstance3D = me.limbs.legs[i][2]
	var boot := Arena.shown(shin.mesh, Arena.coat)
	arena.game.add_child(boot)
	boot.global_transform = shin.global_transform
	arena.toss(boot, way * randf_range(2.0, 3.4) + Vector3.UP * 2.6 + way.cross(Vector3.UP) * randf_range(-1, 1), "empty_boot")
	boot.free() # a copy flies
	me.limbs.bares(i)
	steps_left = PRINTS
	arena.play("boot_torn", null, randf_range(0.93, 1.08))

# --- Sixty times a second, before you move ---

func step(delta: float) -> void:
	arena = me.arena
	back = move_toward(back, BACK if lies() else 0.0, delta * 1.8)
	if steps_left > 0 and how == "" and me.edge.how == "":
		bleeds_on()
	if opens > 0:
		waits_for_stairs(delta)
	if how == "":
		astray = astray + delta if me.down and not friends() and not arena.over and not arena.soul.alone else 0.0
		if astray > 2.0: # nothing has you, and nobody will ever get you up
			arena.game_over()
		return
	t += delta
	kicked += delta
	bumps.step(Vector3.ZERO, delta)
	if arena.over and how != "falls":
		ends()
		return
	if how == "falls" and me.edge.how == "": # you've been taken somewhere else
		me.limbs.lets_go()
		clears_up()
		how = ""
		return
	match how:
		"drags": drags(delta)
		"heaves": heaves()
		"slung": slung(delta)
		"sinks": sinks(delta)
		"swept": sweeps(delta)
		"hangs":
			if me.edge.how == "": # back on the roof
				gets_off()

func ends() -> void:
	if how == "slung":
		me.collision_mask = me.MEETS
		if brute():
			brute().drops_you()
	how = ""
	for h: Hauler in haulers.duplicate():
		h.let_go()
	haulers.clear()
	drops_hand()
	drop_stubs()
	me.holds.end("ankle")
	me.dragged = Vector3.ZERO

# For holds.gd: something stronger has you.
func let_go() -> void:
	ends()

# The hook has the player (hook.gd): the wall that flew by and everything else about the fall is gone, and the player is still on this floor.
func hauled_out() -> void:
	cast_off = false
	clears_up()
	enters = {}
	grinding = 0.0
	how = ""

# The player is somewhere else altogether: none of this goes on. For the console and the tests.
func stops() -> void:
	is_back()
	opens = -1.0
	doomed = false
	cast_off = false
	well = false
	enters = {}
	if how == "falls" and me.edge.how:
		me.edge.ends()
	if how in ["", "hangs"]:
		how = ""
		return
	clears_up()
	fills_in()
	ends()
	me.collision_mask = me.MEETS
	me.down = false
	me.fall.how = ""
	together = false

func drags(delta: float) -> void:
	if not me.down: # a friend has you on your feet, or the floor is cleared
		ends()
		return
	if me.fall.t > me.fall.LANDS + 0.3 and me.fall.t < 4.66: # no nuke threw the player down: the player's gun is up in a second
		me.fall.t = 4.66
	var had := on_you()
	for h: Hauler in haulers.duplicate():
		if not h.still():
			h.let_go()
			haulers.erase(h)
	next_one -= delta
	brute_in -= delta
	if brute_in <= 0 and not bruted:
		brute_in = BRUTE.again
		brute_takes_over()
	var many := 1 if friends() else stage() + 1
	if not (haulers and haulers[0] is BruteHaul) and haulers.size() < many and next_one <= 0 and came < hands():
		next_one = 0.15
		var who := nearest_hand()
		if who:
			came += 1
			haulers.append(Hauler.new(self, who, 1 if haulers.any(func(h: Hauler) -> bool: return h.k == 0) else 0))
	keys()
	# The player's legs swing round to the zombie that has the legs, or comes for the legs.
	var one := lead()
	if haulers:
		var to: Vector3 = (((one if one else haulers[0]).pivot() - me.position) * FLAT).normalized()
		if to:
			var turn := clampf(way.signed_angle_to(to, Vector3.UP), -4.5 * delta, 4.5 * delta)
			way = way.rotated(Vector3.UP, turn)
			me.rotate_y(turn) # and the player's head with the legs
	free_for = 0.0 if had or is_coming() else free_for + delta
	if not one:
		fast = 0.0
		pull = move_toward(pull, 0, delta * 4)
		me.dragged = Vector3.ZERO
		if not friends() and (had_you and free_for > FREES or t > 12.0): # or nobody can get at you
			gets_free()
		return
	holds_on(delta)
	var before := sin(beat)
	var big := brute() != null
	beat += delta * (5.4 if one.e.kind != "runner" and not big else 7.4)
	pull = maxf(sin(beat), 0) ** 2
	fast = jerky(pace * (1 + 0.1 * (on_you() - 1)), SLIDES if not big else BRUTE.slides) * (0.0 if held != null else (GRIPS.slows if not big else BRUTE.rakes) if rakes > 0 else 1.0) * one.starts()
	if before <= 0 and sin(beat) > 0:
		jerks()
	# The player is on the end of the zombie's arm.
	var behind: Vector3 = (me.position - one.pivot()) * FLAT
	if big:
		fast *= clampf(1.6 - (behind.length() - one.towed()) * 2.5, 0, 1) # something holds the player back, and the fist never leaves the boot
		behind = behind.rotated(Vector3.UP, sway * delta)
		hits_corners(delta)
	var want: Vector3 = one.pivot() + behind.normalized() * one.towed()
	me.dragged = ((want - me.position) * FLAT / delta).limit_length(SLIDES if not big else BRUTE.tows) + Vector3.DOWN * 2.5
	if held != null:
		me.dragged = Vector3.DOWN
	bleeds()
	if ((goal.at - one.e.position) * FLAT).length() < one.stops():
		arrives()

# That fast in jerks. The faster the zombie is, the smaller the jerks are: the zombie was gone with the hand and without the player, metres ahead.
func jerky(much: float, most := SLIDES) -> float:
	much = minf(much, most)
	var part := clampf((most / much - 1) / 0.75, 0, 2.8)
	return much * (1 - part / 4 + part * pull)

# No zombie has the player's leg, but a zombie is nearly there.
func is_coming() -> bool:
	if haulers.any(func(h: Hauler) -> bool: return h.e.position.distance_to(me.position) < COMING):
		return true
	return came < hands() and next_one > 0 and could_take(COMING) != null

# The brute has turned that fast, in radians a second, and the player swings out on the end of the arm.
func slews(turns: float, delta: float) -> void:
	sway = clampf(sway * exp(-delta * 2.6) - turns * delta * 2.2, -2.4, 2.4)

# A corner, a crate or a lamp post in the way of the player who slides along behind a brute.
func hits_corners(delta: float) -> void:
	thud -= delta
	if thud > 0:
		return
	for i in me.get_slide_collision_count():
		var hit := me.get_slide_collision(i)
		var into: float = -me.dragged.dot(hit.get_normal())
		if absf(hit.get_normal().y) > 0.5 or into < 1.6:
			continue
		thud = 0.4
		sway = -sway * 0.6
		var hard := clampf(into / 5, 0.4, 1.0)
		var at := hit.get_position()
		var dust = arena.burst(at + Vector3.UP * 0.2, Color("8d8578"), int(30 * hard), 0.07)
		dust.shine = 0
		dust.direction = hit.get_normal() + Vector3.UP * 0.6
		dust.spread = 55
		dust.fastest = 3.5
		dust.life = 0.9
		arena.play_for_all("haul_corner", at, randf_range(0.9, 1.15), 2)
		me.rattle(1.5 * hard)
		me.neck.speed += Vector3(1.5, randf_range(-1, 1), signf(way.cross(Vector3.UP).dot(hit.get_normal())) * 3.5) * hard
		me.body.speed += me.basis.inverse() * hit.get_normal() * 2.2 * hard
		return

# As `jerks`, by an arm as thick as the player: the player's hips leave the floor.
func hauled_on() -> void:
	arena.play_for_all("haul_skid", me.position, randf_range(0.88, 1.08), 2 if held == null else -5)
	bumps.speed.y += randf_range(2.4, 3.4) if held == null else 0.8
	sway += randf_range(-1.3, 1.3)
	me.neck.speed += Vector3(randf_range(1.0, 2.0), randf_range(-0.8, 0.8), randf_range(-1.8, 1.8))
	me.arms.speed += Vector3(randf_range(-0.6, 0.6), 1.3, 0.8)
	me.wrist.speed += Vector3(2.0, randf_range(-1.6, 1.6), randf_range(-2, 2))
	me.rattle(0.75)
	me.scuff(way, 16)

func jerks() -> void:
	if brute():
		hauled_on()
		return
	arena.play_for_all("body_drag", me.position, randf_range(0.88, 1.1), -8 if held != null else 0)
	bumps.speed.y += randf_range(0.4, 0.9)
	me.neck.speed += Vector3(randf_range(0.5, 1.1), randf_range(-0.4, 0.4), randf_range(-0.9, 0.9)) * (0.4 if held != null else 1.0)
	me.arms.speed += Vector3(randf_range(-0.3, 0.3), 0.7, 0.4)
	me.wrist.speed += Vector3(1.2, randf_range(-1, 1), randf_range(-1.2, 1.2))
	me.rattle(0.32)
	if held == null:
		me.scuff(way, 5)

# The player goes over every body that lies in the way. And the player's blood marks where the player has been.
func bleeds() -> void:
	if stain.distance_to(me.position) < 0.34:
		return
	stain = me.position
	var under: Dictionary = arena.ray(me.position + Vector3.UP * 0.8 - way * 0.2, me.position + Vector3.DOWN * 0.3 - way * 0.2, Arena.SOLID | Arena.DEAD)
	if under and under.collider is RigidBody3D:
		bumps.speed.y += 2.2
		me.rattle(0.6)
		arena.play("over_bones", me.position, randf_range(0.8, 1.1))
		under.collider.apply_central_impulse((way + Vector3.UP * 0.6) * under.collider.mass * 1.5)
	if brute():
		ploughs()
	for i in 2:
		if brute(): # as wide as the player, and smeared
			for k in 2:
				arena.mark(me.position - way * randf_range(-0.1, 0.35) + way.cross(Vector3.UP) * randf_range(-0.38, 0.38) + Vector3.UP * 0.02, Vector3.UP, randf_range(0.55, 1.05), Color("5c0505").darkened(randf() * 0.4), 0.55)
		arena.mark(me.position - way * randf_range(0.0, 0.25) + way.cross(Vector3.UP) * randf_range(-0.16, 0.16) + Vector3.UP * 0.02, Vector3.UP, randf_range(0.4, 0.75), Color("6e0606").darkened(randf() * 0.3), 0.7)

# Limbs, bodies and zombies who lie or stand where the player slides along behind a brute: all to the side.
func ploughs() -> void:
	var side := way.cross(Vector3.UP)
	var loose: Array = arena.get_tree().get_nodes_in_group("gibs")
	for e in arena.near(me.position, 2.5, "bodies"):
		loose.append_array(e.parts)
	for b: Variant in loose:
		if not is_instance_valid(b) or not b is RigidBody3D or b.freeze:
			continue
		var off: Vector3 = (b.global_position - me.position) * FLAT
		if off.length() < 1.0 and absf(b.global_position.y - me.position.y) < 1:
			b.sleeping = false
			b.apply_central_impulse((side * (signf(off.dot(side)) + 0.01) * 2.4 + way * 1.2 + Vector3.UP * 1.6) * b.mass)
	for e in arena.near(me.position, 1.2):
		if not e.boss and not e.giant and not e.clutch and e.rising <= 0 and e.reeling <= 0 and not e.parts and not e.slams:
			e.stagger(side * (signf((e.position - me.position).dot(side)) + 0.01), 7)

# --- The zombies that come for the player ---

func nearest_hand() -> CharacterBody3D:
	var best := could_take(13.0)
	return best if best else out_of_the_ground()

func could_take(least: float) -> CharacterBody3D:
	var best: CharacterBody3D
	for e: CharacterBody3D in arena.near(me.position, least):
		if Hauler.can(e) and absf(e.position.y - me.position.y) < 1.2 and arena.ray(e.position + Vector3.UP * 0.9, me.position + Vector3.UP * 0.6, Arena.WORLD).is_empty():
			var far: float = e.position.distance_to(me.position + way * TOWED)
			if far < least:
				best = e
				least = far
	return best

# No zombie near that could: then the floor opens at the player's boots, or a zombie comes over the railing.
func out_of_the_ground() -> CharacterBody3D:
	var no := level_of(me.position)
	if called or came or t < (0.5 if no else 2.0) or friends() and not arena.coop.leads():
		return null
	var e: CharacterBody3D = arena.make_enemy("walker")
	if no:
		var there := railing(no)
		arena.game.add_child(e)
		e.ground = there[0].y
		e.lands_at = there[0]
		e.vaults = there[1]
		e.rising = e.RISE * 0.45
		e.position = there[0] + Vector3.DOWN * e.DEPTH
	else:
		var at := me.position + way * (TOWED + 0.2)
		if arena.map.get(arena.cell_of(at), " ") in " #c":
			at = me.position + way * 0.6
		e.position = at * FLAT + Vector3.UP * arena.level.position.y # and from there the zombie digs a way out
		arena.game.add_child(e)
	arena.alive += 1
	if arena.coop:
		arena.coop.born(e, arena.coop.net.me, -1)
	next_one = 1.4 if no else 2.2
	called = true
	return null

# The nearest side of the walkway the player lies on, past the player's boots: [where a zombie that comes over the railing lands, which way is out].
func railing(no: int) -> Array:
	var best := [me.position, way]
	var least := INF
	var here := me.position + way * TOWED
	for c: Vector2i in deck_ways(me.position, no):
		for to: Vector2i in Arena.Floors.WAYS:
			var out := Vector3(to.x, 0, to.y)
			var at: Vector3 = arena.cell_center(c.x, c.y) + out * 0.35 + Vector3.UP * (arena.level.position.y + no * Arena.Rig.HIGH)
			if not me.edge.stands(c + to, no) and at.distance_to(here) < least:
				least = at.distance_to(here)
				best = [at, out]
	return best

# The zombie has the player.
func taken_by(h: Hauler) -> void:
	grudge.append(h.e)
	arena.play_for_all("ankle_crush" if h == brute() else "ankle_lock", ankle(h.k), randf_range(0.94, 1.04))
	me.rattle(0.8 if h != brute() else 1.6)
	me.neck.speed += Vector3(1.6, 0, 1.2 - 2.4 * h.k)
	beat = 0.0
	if lead() == h:
		goes_round(h.e.position)
	if not had_you: # the player looks at the zombie that has the boot. Once: after that the player decides where to look
		look_to(way, -0.17 if h != brute() else 0.02)
	had_you = true

func look_to(to: Vector3, pitch: float) -> void:
	yaw_left = angle_difference(me.rotation.y, atan2(-to.x, -to.z))
	pitch_left = pitch - me.camera.rotation.x
	turned = 0.0

func lost(h: Hauler) -> void:
	if h == partner:
		partner = null
	if h not in haulers:
		return
	haulers.erase(h)
	if how == "slung" and h is BruteHaul and h.mood == "slings" and not arena.over and me.down:
		drops_from_swing(h)
	next_one = NEXT[stage()]
	free_for = 0.0
	if how == "drags" and h.has_you() and not arena.over: # the player got the zombie off, and the zombie takes the boot along
		loses_boot(h.k)
	if how == "drags":
		arena.play("glove", null, 0.7, 2)
		bumps.speed.y -= 1.0

# The player shot the zombie's arm off, and the hand hasn't understood the shot yet.
func keeps_hand(h: Hauler) -> void:
	if stub[h.k]:
		return
	var i := 0 if h.e.armless(3) else 1
	stub[h.k] = Arena.shown(Arena.Bodies.model(h.e.kind, h.e.look, "hand%d" % i).mesh, Arena.flesh)
	stub[h.k].scale = Vector3.ONE * h.e.size
	me.limbs.add_child(stub[h.k])

# The other zombies come along on both sides, and keep off: the player is already caught. For enemy.gd: which way the zombie goes.
func crowd(e: CharacterBody3D, flat: Vector3, dist: float) -> Vector3:
	if how == "sinks": # all round your grave
		var rim: Vector3 = (around.get(e, goal.at + flat.normalized() * -2.6) - e.position) * FLAT
		if e in around: # there's no time to walk round each other
			e.position += rim * 0.09
		return rim if rim.length() > 0.2 else Vector3.ZERO
	if how not in ["drags", "heaves", "slung"]:
		return -flat * float(dist < e.KEEPS_OFF)
	if not e.sees and e.route.size() > 2: # there's a wall between you
		return arena.cell_center(e.route[1].x, e.route[1].y) - e.position
	var side := way.cross(Vector3.UP)
	var on: float = signf(side.dot(-flat)) if absf(side.dot(-flat)) > 0.2 else signf(e.tag % 2 - 0.5)
	var spot: Vector3 = me.position + way * ((e.tag % 7) * 0.55 - 0.9) + side * on * (1.75 + (e.tag % 3) * 0.45)
	if arena.map.get(arena.cell_of(spot), " ") in " #c": # there's no room beside the player, so the zombie comes behind
		spot = me.position - way * (2.3 + (e.tag % 4) * 0.6) + side * on * 0.4
	var to := (spot - e.position) * FLAT
	var on_line := clampf(-flat.dot(way), -1.8, 2.2) # and never over the player, or the zombie would be right before the player's eyes
	var from_you := (-flat - way * on_line) * FLAT
	if from_you.length() < 1.45:
		var out := from_you.normalized() if from_you.length() > 0.1 else side * on
		to = to.limit_length(0.6) + out * (1.45 - from_you.length()) * 8.0
		if from_you.length() < 1.1 and arena.map.get(arena.cell_of(e.position + out * 0.5), " ") not in " #c":
			e.position += out * 0.025
	return to if to.length() > 0.35 else Vector3.ZERO

# --- What you can do ---

func keys() -> void:
	if not me.fall.armed():
		return
	me.kit.keys()
	if Input.is_action_just_pressed("melee"):
		kick()
	if Input.is_action_just_pressed("use"):
		reaches()

# V: the player's boot into the zombie's face.
func kick() -> void:
	var one := lead()
	if kicked < KICKS or not one:
		return
	kicked = 0.0
	arena.play("whip", null, 0.8)
	me.soon(0.13, func() -> void:
		if how == "drags" and one.still():
			arena.play("boot_teeth", null, randf_range(0.9, 1.1))
			me.rattle(0.6)
			me.body.speed += me.basis.inverse() * way * -0.8
			one.kicked())

# F: something near enough to hold on to: {at, normal}, or nothing.
func find_hold() -> Dictionary:
	var eyes: Vector3 = me.camera.global_position
	var best := {}
	var least := 0.86
	for high: float in [0.28, 0.75]:
		var from := Vector3(eyes.x, me.position.y + high, eyes.z)
		for k in 9: # not towards your boots
			var to := (-way).rotated(Vector3.UP, (k - 4) * 0.48)
			var hit: Dictionary = arena.ray(from, from + to * least, Arena.WORLD)
			if hit and absf(hit.normal.y) < 0.4:
				least = from.distance_to(hit.position)
				best = {at = hit.position, normal = hit.normal}
	return best

func reaches() -> void:
	if held != null or rakes > -GRIPS.again or not me.holds.take("claw", self):
		return
	var found := find_hold()
	if found:
		held = found
		held_for = GRIPS.holds[mini(grips, GRIPS.holds.size() - 1)] * (1.6 if tough else 1.0) * (1.0 if not brute() else BRUTE.holds)
		grips += 1
		me.limbs.hold_on(glove, "fist")
		arena.play("dig_glove")
		arena.play("effort" if "effort" in Arena.Sfx.all else "struggle_up", null, 0.95)
		me.rattle(0.5)
	else:
		rakes = GRIPS.rakes
		me.limbs.hold_on(glove, "open")
		arena.play("glove_grit", null, 0.65, 2)

func holds_on(delta: float) -> void:
	strains = move_toward(strains, float(held != null), delta * 6)
	if held != null:
		held_for -= delta
		if fmod(held_for, 0.36) < delta: # the dragging goes in jerks
			arena.play("glove_grit", null, randf_range(0.84, 1.12))
			me.neck.speed += Vector3(0.8, randf_range(-0.6, 0.6), randf_range(-0.8, 0.8))
			crumbs(held.at, 5)
		if held_for <= 0:
			arena.play("glove_off")
			crumbs(held.at, 16)
			me.rattle(0.7)
			drops_hand()
	elif rakes > 0:
		rakes -= delta
		if Engine.get_physics_frames() % 3 == 0:
			crumbs(hand.origin, 4)
			arena.mark(hand.origin + Vector3.DOWN * 0.02, Vector3.UP, 0.12, Color("7a0a0a"))
		if rakes <= 0:
			drops_hand()
			arena.play("glove_off", null, 0.83)
	else:
		rakes -= delta

func drops_hand() -> void:
	if held != null or me.holds.has("claw"):
		me.limbs.lets_go()
	held = null
	rakes = minf(rakes, 0)
	me.holds.end("claw")

func crumbs(at: Vector3, many: int) -> void:
	var grit = arena.burst(at, Color("8d8578").darkened(randf() * 0.4), many, 0.03)
	grit.shine = 0
	grit.direction = way + Vector3.UP * 0.8
	grit.spread = 60
	grit.fastest = 2.6
	grit.life = 0.7

func glove() -> Transform3D:
	return hand

func puts_hand() -> void:
	if how == "sinks" and held != null: # over the rim of your grave
		hand = me.limbs.facing_point(held.at, Vector3.DOWN, way.cross(Vector3.UP) * -1.0)
	elif held != null:
		var ahead: Vector3 = (held.at - me.camera.global_position).normalized()
		hand = me.limbs.facing_point(held.at + held.normal * 0.03, -held.normal, (Vector3.UP * 0.6 + ahead).slide(held.normal).normalized())
	elif rakes > 0:
		var beside: Vector3 = me.camera.global_position - way * 0.22 + way.cross(Vector3.UP) * -0.34
		beside.y = ground_at(me.position) + 0.03
		hand = me.limbs.facing_point(beside + way * 0.12 * sin(rakes * 23), Vector3.DOWN, (-way + way.cross(Vector3.UP) * 0.3).normalized())

# Nobody has you for a moment, and you're up on one knee.
func gets_free() -> void:
	arena.hud.did("freed")
	me.down = false
	gets_off()
	me.fall.t = 7.9
	me.fall.pace = 2.0
	me.neck.speed.x -= 2.0
	arena.play("stand_up")
	arena.play("air_back")
	gives_room()

# A breath or two, and the player decides what to do with the time. Without the pause the player was on the floor again before the player had looked round.
func gives_room() -> void:
	arena.rush.lets_up()
	me.safe = maxf(me.safe, 3.0)
	me.rattle(0.7)
	arena.play("rush_out")
	for e in arena.near(me.position, ROOM.far):
		if e.boss or e.giant or e.clutch or e.rising > 0 or e.lurks:
			continue
		var off: Vector3 = (e.position - me.position) * FLAT
		if off.length() < ROOM.near and e.kind != "brute":
			arena.hurl(e, off.normalized() if off.length() > 0.1 else me.basis.z, lerpf(11, 6, off.length() / ROOM.near))
		else:
			e.stagger(off.normalized(), 6.5)

func gets_off() -> void:
	if how == "falls": # your own gun has kicked you back up there (flight.gd)
		me.limbs.lets_go()
		clears_up()
	ends()
	me.health = maxi(me.health, int(me.max_health * FREE_WITH[clampi(times - 1, 0, 2)]))
	me.safe = maxf(me.safe, 1.8)

# --- Over the edge ---

func arrives() -> void:
	drops_hand()
	if brute():
		how = "slung"
		t = 0.0
		me.dragged = Vector3.ZERO
		me.collision_mask = 0
		brute().slings_you()
		return
	if goal.what == "grave":
		sinks_in()
		return
	if goal.what == "side":
		rolls_you_off()
		return
	if goal.what == "shaft":
		let_down_the_shaft()
		return
	how = "heaves"
	t = 0.0
	flung = false
	over_way = goal.e.off
	lifted = me.camera.global_position
	me.dragged = Vector3.ZERO
	me.limbs.lets_go()
	for h in haulers:
		if h.mood == "hauls":
			h.turn_to("heaves")
	look_to(way, 0.3)
	arena.play("over_shoulder")

# On the end of a brute's arm, round and round or over the shoulder (brute_haul.gd says where the player is), and away.
func slung(delta: float) -> void:
	me.dragged = Vector3.UP * 0.001
	me.velocity = Vector3.ZERO
	me.safe = 1.0
	var h := brute()
	if h and not h.still():
		h.let_go()
		haulers.erase(h)
		if how == "slung":
			drops_from_swing(h)
	if how != "slung":
		return
	if not me.down: # the last enemy is dead
		h.drops_you()
		gets_off()
		return
	pull = move_toward(pull, 0, delta * 4)
	if fmod(t, 0.42) < delta:
		arena.play("haul_whirl", null, 0.78 + 0.25 * t)
		me.rattle(0.5)
	if h.whirls(delta):
		thrown(h)

# The fist opens. Out over the edge, much further than two zombies would heave the player, or down into the grave.
func thrown(h: BruteHaul) -> void:
	me.collision_mask = me.MEETS
	arena.play_for_all("haul_release", h.e.position + Vector3.UP * 2, h.e.throat * 1.5)
	me.shake = 2.0
	if goal.what == "grave":
		arena.play("haul_buried")
		arena.dig(goal.at, 4.0)
		var by := h.e
		sinks_in()
		around[by] = by.position * FLAT + Vector3.UP * by.position.y
		return
	var e: Dictionary = goal.e
	var aside: Vector3 = Vector3.UP.cross(e.off) * signf(h.whole)
	how = "heaves"
	goes_over(me.camera.global_position)
	if how == "falls":
		speed = e.off * BruteHaul.HURLS.out + aside * BruteHaul.HURLS.aside + Vector3.UP * BruteHaul.HURLS.up
		me.edge.yaw_left = angle_difference(me.rotation.y, atan2(e.off.x, e.off.z)) # the player sees the brute at the edge get small
		me.edge.pitch_left = 0.1 - me.camera.rotation.x

# The brute lost the player in the middle of the swing.
func drops_from_swing(h: BruteHaul) -> void:
	var high := h.up
	h.drops_you()
	me.collision_mask = me.MEETS
	how = "drags"
	t = 3.0
	bumps.at.y = high
	bumps.speed.y = 0.0
	me.shake = 1.8
	arena.play("backfall", null, 0.85, 4)
	if goal.what != "grave":
		var here := nearest_edge()
		goal = here if here else goal
	sets_pace()

# Under the railing, and the player drops onto the floor below the railing. A zombie is there already.
func rolls_you_off() -> void:
	for h: Hauler in haulers.duplicate():
		h.let_go()
	haulers.clear()
	drop_stubs()
	next_one = 0.8
	me.position += goal.e.off * (0.75 + 0.95)
	me.velocity = Vector3.ZERO
	me.dragged = Vector3.ZERO
	bumps.speed.y -= 3
	me.neck.speed += Vector3(2.5, 0, 2.5)
	me.shake = 1.2
	arena.play("over_rail")
	var here: Vector3 = me.position * FLAT + Vector3.UP * arena.level.position.y
	goal = choose(here)
	if not goal:
		goal = nearest_edge()
	sets_pace()
	me.soon(0.5, func() -> void:
		if how == "drags":
			arena.play("deck_spill")
			me.shake = 1.8
			bumps.speed.y += 3)

# Into the hole in the middle of a rig. There's nothing to hold on to, and what's down there is the floor below.
func let_down_the_shaft() -> void:
	for h: Hauler in haulers.duplicate():
		h.let_go()
	haulers.clear()
	drop_stubs()
	me.holds.end("ankle")
	me.dragged = Vector3.ZERO
	me.down = false
	me.fall.how = ""
	me.health = maxi(me.health, 1)
	if friends() or not me.edge.goes({foot = goal.e.foot, off = goal.e.off, side = Vector2i(roundi(goal.e.off.x), roundi(goal.e.off.z)), high = 0.0, deep = 0.0, no = goal.no, pane = -1}, "heaved"):
		how = ""
		lies_there()
		return
	me.edge.how = "hangs"
	me.edge.lets_go()

func heaves() -> void:
	me.dragged = Vector3.ZERO
	if not me.down: # the last enemy is dead, and the floor is cleared
		gets_off()
		return
	if not flung and not haulers.any(func(h: Hauler) -> bool: return h.mood == "heaves"): # the player got the zombie at the very last moment
		if t < Hauler.HEAVES * 0.8:
			how = "drags"
			t = 3.0
			bumps.speed.y -= 3
			arena.play("backfall")
			var here := nearest_edge()
			goal = here if here else goal
			return
	if t >= Hauler.HEAVES:
		goes_over()

# from: where the player's eyes are, when the player already is on the way through the air.
func goes_over(from := Vector3.INF) -> void:
	var e: Dictionary = goal.e
	for h: Hauler in haulers.duplicate():
		h.let_go()
	haulers.clear()
	drop_stubs()
	me.down = false
	me.fall.how = ""
	me.holds.end("ankle")
	me.dragged = Vector3.ZERO
	me.health = maxi(me.health, HANGS.health)
	me.position = Vector3(e.foot.x, me.position.y, e.foot.z) - e.off * 0.46
	how = ""
	doomed = not friends()
	if me.edge.goes(e, "heaved"):
		how = "hangs"
		if from != Vector3.INF:
			me.edge.from = from
			me.edge.eyes = from
			me.edge.eyes_was = from
		if doomed:
			me.edge.how = "hangs"
			me.edge.lets_go()
			return
		me.edge.grip = HANGS.grip[stage()] * (1.7 if tough else 1.0)
		me.edge.seen_grip = me.edge.grip
	elif doomed:
		hits()
	else:
		gets_off()

# A boss hits you once, and you fly.
func thrown_over() -> void:
	flung = true
	how = "heaves"
	t = 0.0
	over_way = goal.e.off
	lifted = me.camera.global_position
	me.shake = 2.0
	arena.play("over_shoulder", null, 0.78, 2)
	look_to(-over_way, 0.2)

# --- Where that puts you (after fall.gd) ---

func pose() -> void:
	if turned < 1:
		var before := smoothstep(0, 1, turned)
		turned = minf(turned + 0.034, 1)
		var part := smoothstep(0, 1, turned) - before
		me.rotate_y(yaw_left * part)
		me.camera.rotation.x = clampf(me.camera.rotation.x + pitch_left * part, -1.5, 1.5)
	if back <= 0.001 and how == "":
		return
	var much: float = arena.hud.movement.value
	var room := back
	if room > 0.05:
		var from := me.position + Vector3.UP * (0.4 + lift_up() * float(how == "slung"))
		var behind: Dictionary = arena.ray(from, from - way * (room + 0.22), Arena.WORLD)
		if behind:
			room = maxf(from.distance_to(behind.position) - 0.22, 0.0)
	me.head.position += me.basis.inverse() * (-way * room) + Vector3.UP * (0.15 * back / BACK + bumps.at.y * lerpf(0.3, 1, much)) # on one elbow, to see what has you
	if how == "drags" and lead():
		var hard := 1.0 if not brute() else 2.2
		me.head.position += me.basis.inverse() * (way * 0.05 * pull * much * hard)
		me.head.rotation.z += (0.05 * sin(beat * 0.5) * hard - 0.06 * sway) * much
	if how == "slung":
		me.head.position.y += lift_up()
		me.head.rotation.z -= 0.5 * signf(brute().whole if brute() else 0.0) * smoothstep(0, 0.6, t) * much
	if how == "heaves":
		var u := clampf(t / Hauler.HEAVES, 0, 1)
		var e: Dictionary = goal.e
		var end: Vector3 = e.foot - e.off * 0.25 + Vector3.UP * (e.high + 0.62)
		var top := maxf(end.y, lifted.y) + (0.35 if haulers else 2.6)
		var there := lifted.lerp(end, smoothstep(0, 1, u))
		there.y = lerpf(lerpf(lifted.y, top, sin(u * PI * 0.5)), end.y, u * u)
		me.head.position = me.basis.inverse() * (there - me.position)
		me.head.rotation.z += sin(u * PI) * 0.5 * much
	if how == "sinks":
		var u := smoothstep(0, 0.42, t)
		var end: Vector3 = goal.at - way * 0.35 + Vector3.DOWN * (SINKS.deep + 0.03 * sin(t * 6) + 9.0 * maxf(t - SINKS.bottom, 0) ** 2)
		me.head.position = me.basis.inverse() * (lifted.lerp(end, u) - me.position)
		me.head.rotation.z += 0.12 * sin(t * 2.2) * much
	puts_hand()

# Your legs, for limbs.gd.
func legs(feet: Array[Dictionary], _delta: float) -> void:
	var side := way.cross(Vector3.UP)
	me.limbs.facing_was = me.limbs.facing
	me.limbs.facing = atan2(-way.x, -way.z)
	for i in 2:
		var f := feet[i]
		var one := 1.0 - i * 2
		var h: Hauler
		for other in haulers:
			if other.k == i and other.has_you():
				h = other
		var to := hips() + way * (0.72 + 0.03 * sin(beat + i)) + side * one * (0.2 + 0.05 * sin(beat * 0.5 + i))
		to.y = me.position.y + 0.02 + maxf(bumps.at.y, 0) + 0.1 * float(how == "heaves") + lift_up() * 0.8 - sunken() * 1.1
		if h:
			to = ankle(i) + Vector3.DOWN * 0.1
		if kicked < 0.42 and (i == 1 or not haulers.any(func(o: Hauler) -> bool: return o.k == 1)) and i == (1 if not h else i):
			var up := smoothstep(0, 0.07, kicked) * (1 - smoothstep(0.1, 0.16, kicked))
			var out := smoothstep(0.08, 0.15, kicked) * (1 - smoothstep(0.24, 0.42, kicked))
			to = to.lerp(hips() + way * 0.4 + Vector3.UP * 0.55, up).lerp(hips() + way * 0.66 + Vector3.UP * 0.52 + side * one * -0.02, out)
		boots[i] = boots[i].lerp(to, 0.85 if h else 0.35)
		f.was = f.at
		f.at = boots[i]
		f.down = false
		f.t = 1.0
		f.from = f.at - me.position
		f.tip = lerpf(f.tip, 1.05 if not h else 0.75, 0.3)
		f.yaw = me.limbs.facing - one * 0.25
		if stub[i]:
			stub[i].global_transform = Transform3D(Basis(Vector3.RIGHT, 1.2).rotated(Vector3.UP, me.limbs.facing + 0.4 * one).scaled_local(stub[i].scale), f.at + Vector3.UP * 0.12)

# --- For holds.gd ---

func says() -> String:
	if how == "falls":
		return falls_say()
	if how != "drags" or not me.fall.armed():
		return ""
	if not lead():
		return ""
	if held != null:
		return SHOOT[int(brute() != null)] if me.weapon().ammo or me.weapon().stats.mag == 0 else "[V] Kick the enemy in the face"
	if find_hold():
		return "[F] Hold on"
	return "[V] Kick the enemy in the face" if not me.weapon().ammo and me.weapon().stats.mag else SHOOT[int(brute() != null)]

func more() -> Array:
	return ["V  kick   F  hold on   R  reload, slowly"] if how == "drags" and lead() else []

func falls_say() -> String: # at first there's nothing you could do, and nothing to read
	if t < LOST or enters or grinding > 0.3:
		return ""
	if partner and partner.mood == "clings":
		return "[V] Kick the enemy off"
	if no_window() or fell() > wall.lowest() - 12:
		return ""
	return "[F] Hold on" if touching else "[W] To the wall"

# --- The fall ---

# The player's hand is off the stone (edge.gd), or the player was pushed too hard. Returns false if the fall isn't the business of last.gd.
func falls_from(e: RefCounted) -> bool:
	arena = me.arena
	if friends() and not together or arena.over or arena.collapse or arena.lift and arena.lift.rides(): # the tower is coming down (collapse.gd), or the lift goes up
		return false
	if me.holds.has("ankle"):
		me.holds.end("ankle")
	reset()
	tough = tough and e.why == "heaved" or "grip" in me.perks
	how = "falls"
	if arena.is_dark(): # the city is as black, but for the lightning
		arena.city.turn_to(arena.Floors.weather(arena.tower_seed, arena.wave))
		for at: float in [0.4, 1.7, 2.9]:
			arena.get_tree().create_timer(at, false).timeout.connect(arena.city.lightning)
	off = e.off
	along = e.along
	start = e.eyes
	var glided: bool = e.why == "wings" # the wings have let go of the player out there (wings.gd): the player knows where the wall is, and the fall is as long as from the edge
	touching = false
	scraped = 0.0
	passed = -1
	enters = {}
	turns_down = false
	well = is_well(start + off * 0.6)
	prepare()
	through = not cast_off and not well and (e.chosen or is_hole(start, off) and (not glided or e.in_shaft(arena.cell_of(start))))
	var flown_by: Facade = me.wings.wall_of(off)
	if flown_by: # the wall that the player has seen from the air stays
		wall = flown_by
	elif not cast_off or not is_instance_valid(wall) or wall.is_queued_for_deletion(): # the wall that flew past the coffin flies on past the player
		Arena.rid(wall)
		wall = Facade.new(arena, start, e.foot, off, along, no_window(), fallen)
		wall.visible = not well and (not adrift() or arena.crane.mood == "rests") # beside the tower there's only air, and down the shaft the shaft's own walls
		arena.game.add_child(wall)
	front = wall.front
	if glided:
		start.y = maxf(start.y, e.foot.y + e.high)
		t = LOST
		turns_down = true
	if through: # there's a hole in the middle of the floor, and the player lands on the next floor
		wall.set_process(false)
		speed = off * 0.8 + Vector3.DOWN * 2.0
		places(0.5)
	else:
		speed = off * THROWN + Vector3.DOWN * 1.5 # your boots kick you clear of the wall
		if e.why == "bridge": # out of the offices everything slides back towards the player's tower, or the windows would be over before the player gets there
			speed = -off * minf((start - e.foot).dot(off) * 0.35, 7.0) + Vector3.DOWN * 1.5
	light = Arena.lamp_of(Color("ffa050"), 13.0, 0.0)
	light.light_specular = 0.2
	(arena.game if well else wall).add_child(light) # nobody sees the wall down the well, and nobody would see the light either
	bring_along(e)
	return true

# A zombie that stood over the player, had the player's leg or the player's ankle, comes with the player.
func bring_along(e: RefCounted) -> void:
	partner = null
	kicks_left = 1 + mini(fallen, 1)
	for w in e.below + e.above:
		if w.still() and Hauler.can_fall(w.e):
			var who: CharacterBody3D = w.e
			var from: Vector3 = w.pivot
			who.clutch = null
			partner = Hauler.new(self, who, 0)
			partner.over_with_you(from)
			break
	e.leave_enemies()

func fell() -> float:
	return start.y - me.edge.eyes.y

func from_wall(at: Vector3) -> float:
	return (at - wall.origin).dot(off) - front

# Sixty times a second, instead of edge.gd's own.
func fall(delta: float) -> void:
	var e: RefCounted = me.edge
	me.safe = maxf(me.safe, 0.5)
	var much: float = arena.hud.movement.value
	if arena.over: # on, down to your grave (grave.gd)
		speed.y = maxf(speed.y - 12 * delta, -FASTEST)
		e.eyes += speed * delta
		return
	if enters:
		comes_in(delta)
		return
	keeps_clear(delta)
	if partner and not partner.still():
		partner = null
	if through:
		falls_in(delta)
		return
	var move := Input.get_vector("left", "right", "forward", "back")
	var clung := partner != null and partner.mood == "clings"
	var to: Vector3 = me.basis * Vector3(move.x, 0, move.y)
	if move.y < 0 and to.dot(off) < 0.2: # forwards is to the wall, unless the player looks away from the wall
		to = (to.normalized() * 0.5 - off).normalized() * move.length()
	var want: Vector3 = to * (8.5 if not clung else 4.5)
	var flat := speed * FLAT
	var wits := smoothstep(LOST * 0.7, LOST, t) # at first the player only sees the zombies get small
	flat = flat.move_toward(want if move else flat * 0.4, (18.0 * wits if move else 3.0) * delta)
	if clung:
		flat += off * 6.0 * delta # the zombie drags the player away from the wall
	if e.shot == 0.0: # nothing holds the player, so every shot pushes the player away from where the shot goes, and a sawed-off a long way
		flat += me.camera.global_basis.z * FLAT * me.shots.KICK.get(me.weapon().id, 0.5) * 2.4
	var down := -speed.y
	down += 15.0 * (1 - down / FASTEST) * delta
	e.eyes += flat * delta
	var s: float = (e.eyes - wall.origin).dot(along)
	var there: float = wall.stone_at(s)
	if there == -INF and wall.visible: # past the corner: the wind has you back
		flat += along * -signf(s) * 30 * delta
		there = front
	front = move_toward(front, there, delta * 16)
	var gap := from_wall(e.eyes)
	var near_to := TOUCH if grinding <= 0 else 0.42 # an arm's length
	if grinding > 0 and gap > near_to:
		e.eyes -= off * (gap - near_to) * minf(delta * 9, 1)
	if e.eyes.y > wall.top + Arena.FLOOR_H / 2 + 0.3 or not wall.visible: # there's no wall yet, or none at all
		gap = 9.0
	if well:
		flat = tumbles(flat, down)
	if gap < near_to:
		e.eyes += off * (near_to - gap) * minf(delta * 14, 1)
		if flat.dot(off) < 0:
			if not touching and flat.dot(off) < -2.5:
				arena.play("backfall", null, 1.2)
				me.rattle(1.0)
			flat -= off * flat.dot(off)
	if clung and gap < TOUCH + 0.25: # there's no hand free for the wall, but there's the zombie between the player and the wall
		scrapes_off()
		down *= 0.72 # the zombie's back hit the wall, and not the player's
		flat += off * 1.6
		clung = false
	touching = gap < TOUCH + 0.35 and not clung and t > slammed
	var drags_hand: bool = touching and not me.hook.busy() and t > LOST and Input.is_action_pressed("use")
	var near: Dictionary = wall.next_window(s, e.eyes.y - 0.45)
	if not is_instance_valid(slipstream):
		slipstream = arena.sounds.play_on("fall_wind")
	if slipstream:
		slipstream.pitch_scale = 0.64 + 0.66 * down / FASTEST
		slipstream.volume_db = Arena.Sfx.LEVELS.fall_wind - 15 * (1 - smoothstep(0, 4.8, t)) - 6 * (1 - down / FASTEST)
	if not drags_hand and is_instance_valid(rasping):
		arena.hush(rasping)
		rasping = null
	if drags_hand:
		arena.hud.did("brake")
		brakes(delta, down)
		down = maxf(down - (BRAKES if not no_window() and scraped < GLOVE * (1.5 if tough else 1.0) else 7.0) * delta, 3.4)
		if near:
			flat = flat.move_toward(along * clampf((near.s - s) * 5, -5, 5) - off, 60 * delta)
	elif me.limbs.place.is_valid() and grinding > 0:
		grinding = maxf(grinding - delta * 3, 0)
	speed = flat + Vector3.DOWN * down
	e.eyes += Vector3.DOWN * down * delta
	rushes(delta, down, near)
	if together and t > 0.3 and t - delta <= 0.3: # which friends fall too? The friends look at the player as well
		var m: Node3D = beside_you()
		if m:
			var to_mate: Vector3 = m.parts[-1].global_position - e.eyes
			e.pitch_left = clampf(atan2(to_mate.y, (to_mate * FLAT).length()), -0.6, 0.5) - me.camera.rotation.x
			e.yaw_left = angle_difference(me.rotation.y, atan2(-to_mate.x, -to_mate.z)) * 0.8 # and the street in the corner of your eye
			e.turned = 0.0
	if t > LOST and not turns_down: # the player has seen the zombies get small. Now where the player is going
		turns_down = true
		e.pitch_left = clampf(-0.72 - me.camera.rotation.x, -2.4, 0.4)
		e.yaw_left = angle_difference(me.rotation.y, atan2(off.x, off.z) - 0.9) # along the wall, which is on your left, with the street under you
		e.turned = 0.0
	e.roll = (0.42 * e.spins * smoothstep(0, 0.6, t) * (1 - smoothstep(LOST, LOST + 0.9, t)) + 0.09 * sin(t * 2.7) * float(not touching)) * much
	e.struggles = 1.0
	if (touching or gap < 1.2) and t > LOST and down < SLOW:
		for w: Dictionary in wall.windows:
			if absf(w.s - s) < 1.0 and absf(e.eyes.y - 0.45 - w.y) < 1.0:
				goes_in(w)
				return
	if me.hook.mood != "flies" and (fell() > wall.lowest() or no_window() and t > UNSEEN or e.eyes.y < arena.City.STREET + 26):
		hits()

# The friend who falls nearest to you, or null.
func beside_you() -> Node3D:
	var best: Node3D = null
	for m: Node3D in arena.coop.mates.values() if arena.coop and together else []:
		if m.visible and m.aloft == 2 and m.parts[-1].global_position.distance_to(me.edge.eyes) < (9.0 if not best else best.parts[-1].global_position.distance_to(me.edge.eyes)):
			best = m
	return best

# Down the shaft: the pipe in the middle and the steel rings on the walls throw the player about, and nothing there can be held on to.
func tumbles(flat: Vector3, down: float) -> Vector3:
	var e: RefCounted = me.edge
	var derrick: Node3D = arena.rig.derrick
	var from: Vector3 = (e.eyes - derrick.to_global(derrick.c)) * FLAT
	var room := Vector3(derrick.wide.x, 0, derrick.wide.y) - Vector3(0.55, 0, 0.55)
	var out := Vector3.ZERO
	if from.length() < PIPE:
		out = from.normalized() if from.length() > 0.05 else -off
	elif absf(from.x) > room.x or absf(from.z) > room.z:
		out = Vector3(-signf(from.x), 0, 0) if absf(from.x) > room.x else Vector3(0, 0, -signf(from.z))
	if out and flat.dot(out) < 0:
		var at: Vector3 = e.eyes - out * 0.4 + Vector3.DOWN * 0.5
		flat = (flat - out * flat.dot(out)) * 0.6 + out * randf_range(2.6, 4.2)
		e.spins = signf(randf() - 0.5) * 1.5
		me.neck.speed += Vector3(randf_range(-2, 2), randf_range(-2, 2), 3.0 * e.spins) * arena.hud.movement.value
		me.rattle(1.6)
		arena.play("well_strike", at, randf_range(0.72, 1.08), 3 * smoothstep(6, 26, down))
		arena.spray(at, out * 1.5 + Vector3.UP * (3 + down * 0.4), 1.4)
	return flat

# A friend is there to look at, and not to be inside of.
func keeps_clear(delta: float) -> void:
	for id: int in arena.coop.mates if arena.coop and together else {}:
		var m: Node3D = arena.coop.mates[id]
		if not m.visible or m.aloft != 2:
			continue
		var to: Vector3 = m.parts[-1].global_position - me.edge.eyes
		var aside := to.dot(along)
		if absf(aside) < BESIDE * 0.8 and absf(to.y) < 2.6 and absf(to.dot(off)) < 1.6:
			var way_off := -signf(aside) if absf(aside) > 0.05 else 1.0 if arena.coop.net.me < id else -1.0
			speed += along * way_off * (1 - absf(aside) / BESIDE) * 16 * delta

# No wall, no windows: a hole, the dark, and the floor.
func falls_in(delta: float) -> void:
	var e: RefCounted = me.edge
	speed.y -= 16 * delta
	e.eyes += speed * delta
	e.roll = 0.5 * e.spins * smoothstep(0, 0.7, t) * arena.hud.movement.value
	e.struggles = 1.0
	var ground: float = Arena.floor_y(arena.wave - 1)
	me.fall.lids = smoothstep(ground + 1.4, ground + 2.4, e.eyes.y)
	if e.eyes.y > ground + 1.4:
		return
	if e.chosen: # the player let go on purpose, and lands on one knee
		var where: Vector3 = e.eyes
		clears_up()
		how = ""
		drops_in(where, off)
		return
	arena.play("skull_floor", null, 0.76)
	Arena.Sfx.stunned(arena.get_tree())
	me.shake = 2.0
	if no_window():
		hits()
		return
	if together:
		arena.coop.net.tell("window", [arena.wave])
	var from: Vector3 = e.eyes
	clears_up()
	how = ""
	arrives_below(from, off, true)

# The player goes into the wall with the zombie first, at that speed. What's left of the zombie goes on without the player.
func scrapes_off() -> void:
	var at: Vector3 = me.edge.eyes - off * (from_wall(me.edge.eyes) - 0.05) + Vector3.DOWN * 0.7
	slammed = t + 0.35
	arena.play("spine_wall")
	me.rattle(1.6)
	me.neck.speed += Vector3(2.0, randf_range(-1, 1), 2.0)
	for k in 3:
		arena.spray(at + Vector3.UP * 0.3 * k, off * 0.6 + Vector3.UP * 1.2, 1.0)
	partner.e.wound(0, Vector3(0, 0.05, 0.1), 60)
	partner.fast = off * 3.5 + along * randf_range(-2, 2) + Vector3.UP * 3.0
	partner.turn_to("spins")

# The player's glove on the wall at that speed: sparks, mortar, and what's left of the skin under the glove.
func brakes(delta: float, down: float) -> void:
	if grinding <= 0:
		me.limbs.hold_on(me.edge.glove, "open")
		arena.play("dig_glove", null, 0.9, 4)
		me.rattle(0.8)
	grinding = 1.0
	scraped += delta
	me.rattle(0.25 + 0.3 * down / FASTEST)
	me.neck.speed += Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * delta * 14
	var at := scrape_at()
	var ahead: Vector3 = (-me.basis.z).slide(off).normalized()
	for k in 2:
		var b = arena.burst(at, [Color("ffa038"), Color("e8590c")][k], [14, 7][k], [0.013, 0.022][k])
		b.direction = Vector3.DOWN * down + ahead * randf_range(1.0, 5.0) + off * 0.7 + Vector3.UP * randf_range(2.0, 5.0) # the sparks fall with the player, a little slower, so the sparks go up in front of the player
		b.spread = 9
		b.slowest = down * 0.62
		b.fastest = down * 0.95 + 1
		b.life = 0.6
	if Engine.get_physics_frames() % 2 == 0:
		var grit = arena.burst(at, Color("8d8578").darkened(randf() * 0.5), 4, 0.03)
		grit.shine = 0
		grit.direction = Vector3.DOWN * down + ahead * 3.0 + off + Vector3.UP * 3.0
		grit.spread = 14
		grit.slowest = down * 0.5
		grit.fastest = down * 0.85 + 1
		grit.life = 0.8
	if Engine.get_physics_frames() % 5 == 0:
		arena.spray(at, Vector3.UP * 1.0 + off * 0.3, 0.25)
	if not is_instance_valid(rasping):
		rasping = arena.sounds.play_on("wall_glove")
	if rasping:
		rasping.pitch_scale = lerpf(0.51, 1.38, down / FASTEST)
		rasping.volume_db = Arena.Sfx.LEVELS.wall_glove - 5 * (1 - down / FASTEST)
	me.arms.speed += Vector3(randfn(0, 0.5), randfn(0, 0.5), 0)

func scrape_at() -> Vector3:
	var e: RefCounted = me.edge
	var ahead: Vector3 = (-me.basis.z).slide(off).normalized()
	return e.eyes - off * (from_wall(e.eyes) - 0.03) + ahead * 0.36 + Vector3.DOWN * 0.2

# Where the player's left hand is, for edge.gd: on the wall, reaching for the wall, or before the player's face when the glass comes.
func palm() -> Transform3D:
	if enters:
		return me.camera.global_transform * Transform3D(Basis.from_euler(Vector3(1.2, 0.5, 0.5)), Vector3(-0.1, 0.02, -0.36))
	if grinding > 0.5:
		var shakes := Vector3(randfn(0, 0.004), randfn(0, 0.004), randfn(0, 0.004))
		return me.limbs.facing_point(scrape_at() + shakes, -off, (Vector3.UP * 0.7 + (-me.basis.z).slide(off)).normalized())
	return me.camera.global_transform * Transform3D(Basis.from_euler(Vector3(0.9, 0.1, 0.1 + sin(t * 9) * 0.1)), Vector3(-0.16, 0.05 + sin(t * 7) * 0.03, -0.5))

# What goes past: windows, the light of the windows, and what hangs in the air.
func rushes(delta: float, down: float, near: Dictionary) -> void:
	var e: RefCounted = me.edge
	var at: float = (wall.top - e.eyes.y) / Arena.FLOOR_H
	light.global_position = e.eyes + off * 1.1 + Vector3.UP * (fposmod(at + 0.5, 1.0) - 0.5) * Arena.FLOOR_H
	light.light_energy = 1.9 * float(at > wall.dark - 0.6 and at < Facade.STOREYS and not no_window())
	light.light_color = Color("ffa050")
	if well: # one red lamp after another
		light.global_position = e.eyes + off * 0.6 + Vector3.UP * (fposmod(at, 1.0) - 0.5) * Arena.FLOOR_H
		light.light_color = Color("ff4a2a")
		light.light_energy = 6.0 + 5.0 * absf(sin(at * PI)) # brightest beside a lamp
	if grinding > 0.5: # the sparks are bright enough to see by
		light.global_position = scrape_at() + off * 0.35
		light.light_color = Color("ffb060")
		light.light_energy = randf_range(1.2, 3.4)
		if near and down < SLOW * 1.3 and e.eyes.y - near.y < 5.0: # the player will go in through the near window: the light of the window is on the player's glove
			light.global_position = near.at + off * 0.7
			light.light_color = Color("ffd890")
			light.light_energy = 5.0
	if floori(at) != passed:
		passed = floori(at)
		if at > 0:
			var lit: bool = not no_window() and passed >= wall.dark and passed < Facade.STOREYS
			arena.sounds.room_pass(lit, down)
	air_in -= delta
	if air_in <= 0:
		air_in = 0.05
		for k in 2:
			var b = arena.burst(e.eyes + Vector3.DOWN * randf_range(6, 16) + off * randf_range(-0.5, 3.0) + along * randf_range(-3.5, 3.5), Color("9aa6ac") if k else Color("c8b080"), 3, 0.03)
			b.shine = 0
			b.gravity = 0
			b.slowest = 0
			b.fastest = 0.5
			b.life = 1.2

# V.
func kicks() -> void:
	if not partner or partner.mood != "clings" or kicked < 0.4:
		return
	kicked = 0.0
	me.edge.kicked = 0.0
	arena.play("knee_whirl")
	me.soon(0.14, func() -> void:
		if how != "falls" or not partner or partner.mood != "clings":
			return
		arena.play("jaw_heel", null, randf_range(0.9, 1.1))
		me.rattle(0.8)
		arena.spray(partner.e.mouth(), partner.at.normalized(), 0.8)
		kicks_left -= 1
		if kicks_left <= 0:
			partner.fast = off * 5 + Vector3.DOWN * 3 + along * randf_range(-3, 3)
			partner.turn_to("spins")
			speed -= off * 4.0) # and you the other way, back to the wall

# --- In ---

# Boots first, through the glass, into a stranger's room. The player only sees the beginning of the room.
func goes_in(w: Dictionary) -> void:
	arena.hud.did("window")
	places(INTO.over)
	enters = {t = 0.0, w = w, from = me.edge.eyes, broke = false, dark = false}
	if partner:
		partner.turn_to("spins")
	if together:
		arena.coop.net.tell("window", [arena.wave])
	me.edge.yaw_left = angle_difference(me.rotation.y, atan2(off.x, off.z))
	me.edge.pitch_left = -0.42 - me.camera.rotation.x
	me.edge.turned = 0.5
	me.limbs.hold_on(me.edge.glove, "open")
	stop_wind()
	arena.play("window_lunge")

func comes_in(delta: float) -> void:
	var e: RefCounted = me.edge
	enters.t += delta
	var u: float = enters.t / INTO.over
	var at: Vector3 = enters.w.at
	e.eyes = enters.from.bezier_interpolate(at + off * 0.95 + Vector3.UP * 0.75, at + off * 0.1 + Vector3.UP * 0.35, at - off * 1.0 + Vector3.DOWN * 0.45, clampf(u, 0, 1))
	e.roll = lerpf(e.roll, 0.5 * smoothstep(0.4, 1.0, u) * e.spins, 0.2) * arena.hud.movement.value
	light.global_position = at + off * 0.35 + Vector3.UP * 0.4
	light.light_color = Color("ffd890")
	light.light_energy = 6.0
	if not enters.broke and enters.t > INTO.glass:
		enters.broke = true
		arena.play("boots_through")
		me.shake = 2.0
		me.body.speed += me.basis.inverse() * off * 1.5
		for k in 4:
			var b = arena.burst(at + Vector3(0, [0.3, -0.4, 0.0, 0.6][k], 0) + off * 0.08, [Color("bfe4ea"), Color("e8fbff")][k % 2], [46, 34, 16, 8][k], [0.03, 0.06, 0.11, 0.2][k])
			b.direction = (off if k % 2 else -off) + Vector3.UP * 0.25
			b.spread = 65
			b.slowest = 1.5
			b.fastest = 8
			b.life = 0.9
	if enters.broke and enters.t < INTO.black and Engine.get_physics_frames() % 2 == 0: # the glass comes along, past the player's face
		var b = arena.burst(e.eyes - off * 0.5 + Vector3(randfn(0, 0.2), randfn(0, 0.2), randfn(0, 0.2)), Color("dff4f8"), 7, 0.045)
		b.direction = off + Vector3.UP * 0.2
		b.spread = 50
		b.fastest = 4
		b.life = 0.5
	if not enters.dark and enters.t > INTO.black:
		enters.dark = true
		arena.play("skull_floor")
		Arena.Sfx.stunned(arena.get_tree())
		me.shake = 2.0
	me.fall.lids = 1.0 - smoothstep(INTO.black - 0.04, INTO.black + 0.02, enters.t)
	if u >= 1:
		var from: Vector3 = e.eyes
		enters = {}
		clears_up()
		how = ""
		arrives_below(from, -off)

# The player's legs, over what edge.gd makes of the legs: both boots before the player.
func boots_first(feet: Array[Dictionary]) -> void:
	var u := smoothstep(0.0, 0.14, enters.t)
	for i in 2:
		var one := 1.0 - i * 2
		var to: Vector3 = me.edge.eyes - off * (0.86 - 0.14 * i) + along * one * 0.15 + Vector3.DOWN * (0.42 + 0.06 * i)
		feet[i].at = (feet[i].at as Vector3).lerp(to, u)
		feet[i].tip = lerpf(feet[i].tip, 1.1, u)
		feet[i].yaw = atan2(off.x, off.z) - one * 0.15

# --- With friends you don't split up ---

# The player's hand is off the stone, and the player falls onto a window cleaner's cradle one floor down. The cradle gives way under the player, and the player is left
# hanging from the rope of the cradle. Friends can haul the player up from the edge (F there), together faster. Returns false if there's no friend, or if the fall is the
# second time.
func catches_rope(e: RefCounted) -> bool:
	arena = me.arena
	spent = false
	if not friends() or together or arena.over or arena.collapse or arena.lift and arena.lift.rides(): # beside the lift hangs no cradle, but under the deck a hook
		sunk = 0.0
		sinks_at = 0.0
		pullers.clear()
		return false
	if sunk > 0:
		sunk = 0.0
		pullers.clear()
		spent = true # the rope is used up until the next floor
		return false
	how = ""
	e.leave_enemies()
	e.how = "hangs" # also if a friend has thrown the player past the edge (flight.gd)
	sunk = 0.01
	sinks_at = 1.0
	pullers.clear()
	e.grip = 1.0
	e.seen_grip = 1.0
	e.hop = Vector2(e.s, e.s)
	arena.play("slips", null, 1.5, -3)
	arena.play_for_all("pain", e.eyes, 1.25, 4)
	hang_cradle(e.top(e.s), e.off)
	arena.coop.net.tell("cradle", [e.top(e.s), e.off])
	return true

func in_the_cradle(delta: float) -> bool:
	var e: RefCounted = me.edge
	if sunk <= 0:
		return false
	for id: int in pullers.keys():
		var m = arena.coop.mates.get(id) if arena.coop else null
		if not m or m.down or not m.visible:
			pullers.erase(id)
	if sinks_at > 0: # still falling
		sinks_at += 17 * delta
		sunk += sinks_at * delta
		if sunk >= CRADLE:
			sunk = CRADLE
			sinks_at = 0.0
			arena.play_for_all("cradle_drop", e.eyes)
			e.jerks(1.4)
	elif pullers:
		e.grip = maxf(e.grip, 0.3) # the player's arms don't do the work any more
		sunk -= HAULS * pullers.size() * (0.4 + 0.9 * absf(sin(t_up * 4.4))) * delta
		t_up += delta
		if absf(sin(t_up * 4.4)) < 0.08:
			arena.play_for_all("cradle_lift", e.eyes, randf_range(0.9, 1.08))
			e.swing.speed += e.along * randf_range(-0.5, 0.5)
		if sunk <= 0.05:
			sunk = 0.0
			var by: int = pullers.keys()[0]
			pullers.clear()
			e.wrist(by, 1)
			return false
	e.eyes = e.hangs_at() + e.off * 0.45 + Vector3.DOWN * sunk + e.swing.at * arena.hud.movement.value + Vector3.UP * e.drop.at.y
	e.struggles = maxf(e.struggles, 0.3)
	return true

# A friend has the rope, or has let go of the rope, or has the player by the wrist.
func wrist(from: int, what: int) -> void:
	if sunk <= 0:
		me.edge.wrist(from, what)
	elif what == 1:
		pullers[from] = true
		arena.coop.net.tell("wrist", [from, 4]) # the friend knows that the player knows (wrist.gd)
		arena.play("cloth_grab", null, 0.8, 3)
	elif what in [0, 2]:
		pullers.erase(from)

func on_the_rope() -> Transform3D:
	var e: RefCounted = me.edge
	var at: Vector3 = e.top(e.s) + e.off * 0.62 + Vector3.DOWN * (sunk - 0.34)
	return Transform3D(Basis.looking_at(Vector3.UP, -e.off), at)

# No player is standing any more: the player who leads sends all players over the edge at once. Returns false if the fall would be the end anyway.
func takes_all() -> bool:
	arena = me.arena
	if no_window() or arena.over or arena.collapse:
		return false
	var n: int = arena.wave
	if not arena.memory.note(n - 1):
		return false
	var all: Array = arena.coop.net.here.keys()
	var spots := side_by_side(all)
	arena.coop.net.tell("all_fall", [n, fallen, arena.memory.notes[n - 1], all, spots])
	plunge(arena.memory.notes[n - 1], fallen, all, spots)
	return true

# Where each of you goes over, next to one another along the same edge: [the edge there, which way is out], or nothing if there's no
# room for that player, who then takes the nearest. A player who hangs out there already stays there, and the other players come to the hanging player.
func side_by_side(all: Array) -> Array:
	var from: Vector3 = me.position
	var there := {}
	for id: int in all:
		var m: Node3D = arena.coop.mates.get(id)
		if m and m.hanging or id == arena.coop.net.me and me.edge.how:
			there[id] = m.global_position if m else me.position
			from = there[id]
	var one: Array = me.edge.nearest(0, from)
	var e: Dictionary = one[1] if one else {}
	var good := []
	for k: int in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6] if e else []:
		var at: Vector3 = e.foot + Vector3.UP.cross(e.off) * BESIDE * k
		if there.values().all(func(o: Vector3) -> bool: return ((o - at) * FLAT).length() > BESIDE * 0.85) and me.edge.find(at - e.off * 0.75 + Vector3.UP * 0.02, e.off, 1.2):
			good.append([at, e.off])
	return all.map(func(id: int) -> Array: return good.pop_front() if not there.has(id) and good else [])

# There's no player left to keep the zombies off: the zombies take each player by the legs and run. note: the floor below as the player who leads
# remembers the floor, so all players come to the same floor. all: every player who falls, and spots: where each goes over (side_by_side). A player who
# joins now waits until the fall is over.
func plunge(note: PackedByteArray, how_often: int, all: Array, spots := []) -> void:
	arena = me.arena
	ends()
	is_back()
	arena.memory.notes[arena.wave - 1] = note
	fallen = how_often
	together = true
	fellows = all
	missed.clear()
	sunk = 0.0
	pullers.clear()
	site = null
	prepare()
	me.health = maxi(me.health, 1)
	arena.hud.announce("THE DEAD HAVE ALL OF YOU")
	arena.play("taken_together")
	if me.edge.how: # you hang there already
		slips_soon()
		return
	goal = {}
	var mine: Variant = spots[all.find(arena.coop.net.me)] if spots.size() == all.size() else []
	if mine is Array and arena.Coop.fits(mine, [TYPE_VECTOR3, TYPE_VECTOR3]) and absf(mine[0].y - me.position.y) < 1.5: # not from a walkway over the edge
		var e: Dictionary = me.edge.find(mine[0] - mine[1] * 0.75 + Vector3.UP * 0.02, mine[1], 1.2)
		if e:
			goal = route_to(me.position, e.foot - e.off * 0.75, {what = "edge", e = e, no = e.no})
	if not goal:
		goal = nearest_edge(level_of(me.position))
	if not goal:
		goal = nearest_edge()
	if not goal:
		hits()
		return
	reset()
	how = "swept"
	me.down = true
	if me.fall.how != "down":
		me.fall.knock_down(me.basis.z)
		me.fall.t = me.fall.LANDS + 0.3
	way = ((goal.points[0] - me.position) * FLAT).normalized() if (goal.points[0] - me.position) * FLAT else -me.basis.z
	me.collision_mask = 0
	me.dragged = Vector3.UP * 0.001
	pace = goal.long / SWEEPS
	stain = Vector3.INF
	for e: CharacterBody3D in arena.near(me.position, 14):
		if haulers.size() < 2 and arena.is_ours(e) and Hauler.can(e) and absf(e.position.y - me.position.y) < 1.2:
			var h := Hauler.new(self, e, haulers.size())
			haulers.append(h)
			e.position = me.position + way * (TOWED + 0.1) + way.cross(Vector3.UP) * (0.3 - 0.6 * h.k)
			h.turn_to("hauls")
	look_to(way, -0.17)

# Boots first, faster than you could count, and over.
func sweeps(delta: float) -> void:
	me.dragged = Vector3.UP * 0.001
	me.velocity = Vector3.ZERO
	me.safe = 1.0
	if t < 0.25:
		return
	beat += delta * 15
	if sin(beat) > 0 and sin(beat - delta * 15) <= 0:
		jerks()
	pull = maxf(sin(beat), 0) ** 2
	fast = pace * (0.5 + pull)
	var left := fast * delta
	while left > 0 and goal.points:
		var to: Vector3 = (goal.points[0] - me.position) * FLAT
		if to.length() <= left:
			me.position += to
			left -= to.length()
			goal.points.pop_front()
		else:
			me.position += to.normalized() * left
			way = way.slerp(to.normalized(), 1 - exp(-delta * 9)).normalized() if way.dot(to) > -0.95 * to.length() else to.normalized()
			left = 0
	me.position.y = lerpf(me.position.y, ground_at(me.position), 0.3)
	bleeds()
	me.fall.lids = 0.45 + 0.35 * sin(t * 13) - 0.25 * smoothstep(0.8, 1.5, t)
	if t < SWEEPS * (2.5 if goal.points else 1.35): # not before the others, or you'd never see each other on the way down
		return
	me.collision_mask = me.MEETS
	arena.play("over_shoulder")
	goes_over()
	if me.edge.how:
		how = "" # how the player hangs is not up to the player any more: the hanging lasts only a moment
		slips_soon()
	else:
		hits()

func slips_soon() -> void:
	me.soon(0.75, func() -> void:
		if together and me.edge.how and how != "falls":
			me.edge.how = "hangs"
			me.edge.lets_go())

func all_missed() -> bool:
	return fellows.all(func(id: int) -> bool: return missed.has(id) or id not in arena.coop.net.here or arena.coop.net.silent(id))

func pulled_in() -> void:
	if not together:
		return
	var from: Vector3 = me.edge.eyes if me.edge.how else me.position
	if how == "swept":
		ends()
		me.collision_mask = me.MEETS
	enters = {}
	clears_up()
	how = ""
	arena.play("boots_through")
	Arena.Sfx.stunned(arena.get_tree(), 0.28)
	arrives_below(from, -off)

# What's left of the cradle: a board on one rope, tipped over, and a bucket.
func hang_cradle(top: Vector3, out: Vector3) -> void:
	var n := Node3D.new()
	me.arena.game.add_child(n)
	n.position = top + out * 0.62
	n.basis = Basis(Vector3.UP.cross(out), Vector3.UP, out)
	n.add_to_group("cradles")
	var rope := Arena.matte(Color("c9b98a"))
	var steel := Arena.matte(Color("7d8488"))
	var all := [[Transform3D(Basis(), Vector3(0, -3.4, 0)), Vector3(0.035, 7.4, 0.035), rope], [Transform3D(Basis(Vector3.BACK, 0.16), Vector3(1.6, -1.6, 0)), Vector3(0.03, 3.0, 0.03), rope]]
	var tipped := Transform3D(Basis(Vector3.BACK, -1.05), Vector3(0.55, -7.6, 0))
	for k in 3:
		all.append([tipped * Transform3D(Basis(), Vector3(0, 0, (k - 1) * 0.22)), Vector3(2.6, 0.05, 0.2), Arena.matte([Color("6a4a2a"), Color("7a5634"), Color("5a3d22")][k])])
	for side: float in [-1.0, 1.0]:
		all.append([tipped * Transform3D(Basis(), Vector3(0, 0.95, side * 0.33)), Vector3(2.6, 0.05, 0.05), steel])
		for x: float in [-1.25, 0.0, 1.25]:
			all.append([tipped * Transform3D(Basis(), Vector3(x, 0.48, side * 0.33)), Vector3(0.05, 0.95, 0.05), steel])
	all.append([Transform3D(Basis(Vector3.BACK, 0.4), Vector3(1.35, -9.3, 0.2)), Vector3(0.3, 0.34, 0.3), Arena.matte(Color("8a2a1e"))])
	Arena.batch(n, all)
	n.create_tween().tween_callback(n.queue_free).set_delay(40.0)

# No friend came in time. The player lies by the stairs until the floor is cleared or a friend gets the player up, and no zombie drags the player.
# off: the player has fallen into the street, so nobody can help the player up.
func lies_there(off := false) -> void:
	spent = false
	if not friends():
		me.done_for(me.position + me.basis.z)
		return
	if off:
		dies()
	me.down = true
	me.lose_sodas()
	me.fall.knock_down(me.basis.z)
	arena.play("down")

func dies() -> void:
	gone = true
	arena.Epitaph.falls(arena)
	arena.soul.tells(["gone"])

# On both feet again, or on another floor.
func is_back() -> void:
	if gone:
		gone = false
		arena.soul.tells(["back"])

func eyes_at() -> Vector3:
	return me.edge.eyes

# Where the zombie is when the zombie has the player: right before the player's eyes, a little lower.
func beside() -> Vector3:
	var ahead: Vector3 = -me.camera.global_basis.z
	ahead = (ahead * FLAT).normalized() if absf(ahead.y) < 0.95 else -me.basis.z
	return ahead * 0.72 + off * 0.42 + me.basis.x * 0.16 + Vector3.DOWN * 1.02

func grabbed_by() -> void:
	arena.play("coat_fists")
	arena.play("face_in_wind", null, partner.e.throat)
	me.rattle(0.9)
	me.neck.speed += Vector3(1.5, 1.5, -2)

func stop_wind() -> void:
	arena.hush(slipstream)
	arena.hush(rasping)
	slipstream = null
	rasping = null

# The player has missed all windows.
func hits() -> void:
	stop_wind()
	me.limbs.lets_go()
	if cast_off and me.god:
		me.edge.wakes(me.health)
		return
	opens = -1.0
	if together: # a friend may still hit a window
		if not missed.has(arena.coop.net.me):
			missed[arena.coop.net.me] = true
			arena.coop.net.tell("missed", [])
			arena.play("floored", null, 0.8, 4)
		me.fall.lids = 0.0
		speed = Vector3.ZERO
		return
	me.health = 0
	grinding = 0.0
	arena.game_over()
	clears_up() # but for the wall: the wall goes on past the player, into the player's grave

func clears_up() -> void:
	stop_wind()
	if partner:
		var e: Variant = partner.e
		if is_instance_valid(e) and e.clutch == partner: # the zombie goes on falling, and has left the tower
			partner.lands()
			e._physics_process(1 / 60.0)
			if e.is_queued_for_deletion():
				e.set_physics_process(false)
		partner = null
	if is_instance_valid(wall) and not arena.over:
		wall.queue_free()
	if well and is_instance_valid(light):
		light.queue_free()
	drop_stubs()

# --- One floor down ---

# The player let go of a ledge inside the tower on purpose (edge.gd), and is on the floor below: hurt a little, awake and armed. A fall like
# that isn't one of the falls that cost a whole share of the player's health, and never the last fall.
func drops_in(from: Vector3, into: Vector3) -> void:
	var health: int = me.health
	var falls := fallen
	arrives_below(from, into, true, true)
	arena.play("ceiling_in")
	fallen = falls
	me.health = health if me.god else maxi(health - DROP, mini(health, 10))
	me.velocity = Vector3.DOWN * 9
	me.edge.yours()
	me.edge.lands = true
	me.rattle(0.8)

# You're on the floor below. into: which way you were flung.
func arrives_below(from: Vector3, into: Vector3, by_the_ceiling := false, on_purpose := false) -> void:
	var share: float = PRICE[mini(fallen, PRICE.size() - 1)]
	if tough:
		share = maxf(share, 0.5 - 0.15 * fallen)
	share -= minf(scraped, 1.5) * 0.04
	fallen += 1
	var both := together
	together = false
	missed.clear()
	writes_down()
	remembers()
	if not is_instance_valid(site) or site.number != arena.wave - 1:
		prepare()
	places(0.0)
	var up: Node3D = arena.next
	sweep_away(arena)
	me.limbs.lets_go()
	me.edge.ends()
	var was: Node3D = arena.come_to(site)
	arena.next = null
	for old in [was, up]:
		if old:
			arena.mason.clear_away(old)
	arena.yard.coffins.clear()
	arena.stains.splat_count = 0
	arena.stains.splats.multimesh.visible_instance_count = 0
	arena.timer = 4.0
	for kit: Node3D in arena.get_tree().get_nodes_in_group("pickups"): # nothing down there is worth falling for
		if arena.level.is_ancestor_of(kit):
			kit.queue_free()
	# Near the edge you came in by.
	var spot := inside_near(from, into, by_the_ceiling)
	me.position = spot + Vector3.UP * (0.05 if not by_the_ceiling else 2.6)
	me.velocity = Vector3.ZERO
	if not on_purpose:
		me.lose_sodas()
	me.health = maxi(int(me.max_health * share), 8)
	me.down = false
	me.stamina = 1.0
	if not on_purpose:
		me.fall.crashes_in(into)
		me.fall.t = LIES_SHUT # you've been out for a moment
		me.fall.pace = 1.65
		me.fall.lids = 0.0
	var ahead := most_room(spot, into) # you end up with as much of the floor before you as there is
	if not on_purpose: # else nothing turns the player's view
		me.rotation.y = atan2(-ahead.x, -ahead.z)
		me.camera.rotation.x = -0.12
	me.shown.clear()
	me.shown_was.clear()
	if by_the_ceiling: # what light there is up there comes down with you
		lamp(spot + Vector3.UP * 3.2, Color("ff9a4a"), 3.4, 8.0)
	elif arena.shell: # and here the city's, through the hole you made
		lamp(spot - into * 0.9 + Vector3.UP * 1.9, Color("8fb4e0"), 3.0, 8.5)
	if by_the_ceiling:
		me.fall.far = 0.0
		if arena.shell:
			arena.shell.open_roof(spot + Vector3.UP * Arena.WALL_H, 1.2)
		arena.dig(spot + Vector3.UP * 2.8, 3.0)
	elif arena.shell:
		for p: Dictionary in arena.shell.panes:
			if arena.shell.to_global(p.at).distance_to(me.position + Vector3.UP * 1.6) < 3.4:
				arena.shell.break_pane(p.i, into)
				break
	else:
		var here := hatch_near(spot, ahead)
		if here != Vector3.INF: # the window was under this deck: the player has crawled up out of there, and doesn't remember the crawling
			Facade.hatch(arena, here, ahead)
			for k in 6:
				arena.mark((here + (me.position - here).normalized() * 0.85).lerp(me.position, k / 6.0) + Vector3(randfn(0, 0.07), 0.02, randfn(0, 0.07)), Vector3.UP, randf_range(0.25, 0.5), Color("6e0606"), 0.7)
	for k in 3 if not by_the_ceiling else 0: # and the glass comes with you
		var b = arena.burst(me.position + Vector3.UP * (0.6 + k * 0.4) - into * 0.8, Color("bfe4ea"), [40, 26, 14][k], [0.04, 0.08, 0.14][k])
		b.direction = into + Vector3.UP * 0.3
		b.spread = 55
		b.slowest = 1.0
		b.fastest = 9
		b.life = 1.4
	if both: # not on top of each other
		me.position += into.cross(Vector3.UP) * 0.9 * (arena.coop.net.me - 0.5)
		if arena.map.get(arena.cell_of(me.position), " ") not in ".S":
			me.position = spot + Vector3.UP * 0.05
	if not arena.coop or arena.coop.leads():
		arena.memory.stir(site, 0.1, true)
	arena.get_tree().create_timer(1.75, false).timeout.connect(shows_you.bind(arena.level.get_instance_id())) # the player's eyes open, and for a moment the player sees the whole floor
	if (not arena.coop or arena.coop.leads()) and site.dead.size() + int(not site.done) * 9 < 3: # the player never killed an enemy there, or the dead are all gone
		for k in RISES[mini(fallen, RISES.size()) - 1]:
			arena.spawn_enemy("walker")
	site = null
	opens = DARKNESS
	many_below = 0
	glimmers()
	arena.get_tree().create_timer(0.9, false).timeout.connect(arena.hud.announce.bind("FLOOR %d\nTHE DEAD REMEMBER YOU" % arena.wave))

# How the floor above is, for when the player comes back.
func writes_down() -> void:
	var n: int = arena.wave
	if arena.is_dark():
		settled[n] = settled.get(n, 0)
		return
	if settled.has(n): # the floor is cleared, and maybe the player hadn't taken all of the coffins yet
		settled[n] = arena.yard.picks if arena.next else settled[n]
		return
	owed[n] = {left = arena.alive + arena.still_to_come()}
	if arena.slab:
		owed[n].slab = arena.slab.gone.duplicate()
	if n % Arena.BOSS_EVERY == 0:
		var chief: Variant = arena.boss
		owed[n].boss = float(chief.health) / chief.max_health if is_instance_valid(chief) and chief.health > 0 else 1.0 if arena.boss_due else 0.0
	if arena.goal and not arena.goal.done:
		owed[n].goal = [Array(arena.goal.shares), arena.goal.gone, arena.goal.purse]
	if arena.job and not arena.job.done:
		owed[n].job = arena.job.about()

# Whether what that floor wanted from you still isn't done. (mason.gd)
func unfinished(n: int) -> bool:
	return owed.has(n) and (owed[n].has("goal") or owed[n].has("job"))

func shows_you(where: int) -> void:
	if arena.level.get_instance_id() != where or arena.over:
		return
	if not arena.shell:
		arena.city.lightning()
	for lamp in arena.get_tree().get_nodes_in_group("last_lamps"):
		lamp.burns = false
		lamp.tries = 6
		lamp.t = 0.0

# What light there is, besides that one lamp: the city, which still shines in from outside.
func glimmers() -> void:
	if arena.shell:
		return
	for turn in 4:
		var out := (-off if turn == 0 else Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 4)) * 7.5
		lamp(me.position + out + Vector3.UP * 3.4, Color("6f93c0"), 4.5, 16.0)

func lamp(at: Vector3, color: Color, bright: float, reach: float) -> void:
	var street_lamp := Arena.lamp_of(color, reach, bright)
	street_lamp.light_specular = 0.15
	arena.level.add_child(street_lamp)
	street_lamp.global_position = at

# The player has to last down there for a while, or put half of the enemies down again. With friends the player who leads says when.
func waits_for_stairs(delta: float) -> void:
	opens -= delta
	if arena.next or arena.over or not arena.is_dark():
		opens = -1.0
		return
	if arena.coop and not arena.coop.leads():
		opens = maxf(opens, 0.1)
		return
	var left: int = arena.alive + (arena.vigil.left() if arena.vigil else 0)
	many_below = maxi(many_below, left)
	if opens <= 0 or opens < DARKNESS - 5 and left * 2 <= many_below:
		if arena.coop:
			arena.coop.net.tell("stairs", [arena.wave])
		opens_up()

# The way back up, with a light on the stairs. The floor above goes on where the player left.
func opens_up() -> void:
	opens = -1.0
	if arena.next:
		return
	lamp(arena.stairs_foot() + Vector3.UP * 2.7, Color("ff9438"), 7.0, 17.0)
	arena.lower_next()
	arena.builder.build_stairs()
	arena.play("stairs_below")
	arena.hud.announce("%s\nGet back up to %d" % ["THE STAIRS" if not arena.lift else "THE LIFT", arena.wave + 1])

# Somewhere before your boots that a trapdoor fits, or INF.
func hatch_near(spot: Vector3, into: Vector3) -> Vector3:
	for to: Vector3 in [into * 2.0, into * 2.0 + into.cross(Vector3.UP) * 1.0, into * 2.0 - into.cross(Vector3.UP) * 1.0, into * 2.6]:
		var c: Vector2i = arena.cell_of(spot + to)
		if arena.is_roof(spot + to) and range(9).all(func(k: int) -> bool: return arena.map.get(c + Vector2i(k % 3 - 1, k / 3 - 1), " ") == "." and not arena.grid.is_point_solid(c + Vector2i(k % 3 - 1, k / 3 - 1)) or c + Vector2i(k % 3 - 1, k / 3 - 1) == arena.cell_of(spot) or arena.map.get(c + Vector2i(k % 3 - 1, k / 3 - 1), " ") == " " and k != 4): # there's a way round the hatch
			return Vector3(arena.cell_center(c.x, c.y).x, spot.y, arena.cell_center(c.x, c.y).z)
	return Vector3.INF

func most_room(spot: Vector3, into: Vector3) -> Vector3:
	var best := into
	var most := -INF
	for turn: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6]:
		var way_on := into.rotated(Vector3.UP, turn)
		var from := spot + Vector3.UP * 0.7
		var hit: Dictionary = arena.ray(from, from + way_on * 9, Arena.WORLD)
		var far := (from.distance_to(hit.position) if hit else 9.0) - absf(turn) * 1.2
		if far > most:
			most = far
			best = way_on
	return best

func inside_near(from: Vector3, into: Vector3, anywhere := false) -> Vector3:
	var best := Vector3.ZERO
	var least := INF
	for c: Vector2i in arena.map:
		if arena.map[c] not in ".S" or arena.grid.is_point_solid(c) or Arena.stairwell(arena.wave).grow(1.5).has_point(Vector2(c * Arena.CELL) + Vector2.ONE * Arena.CELL / 2):
			continue
		var at: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * Arena.floor_y(arena.wave)
		var way_out := c - Vector2i(roundi(into.x), roundi(into.z))
		var far := ((at - from) * FLAT).length() + (12.0 if ((at - arena.stairs_foot()) * FLAT).length() < 9 else 0.0) + (0.0 if anywhere or arena.map.get(way_out, " ") == " " else 6.0)
		if far < least:
			least = far
			best = at - into * 0.3 * float(not anywhere)
	return best

# Every enemy on the floor the player leaves. The enemies are taken apart a little each frame.
static func sweep_away(from: Node3D) -> void:
	for e in from.get_tree().get_nodes_in_group("enemies") + from.get_tree().get_nodes_in_group("bodies") + from.get_tree().get_nodes_in_group("bowing") + from.get_tree().get_nodes_in_group("gibs"):
		if e.is_queued_for_deletion():
			continue
		if e.has_method("stop_casting") and e.casting >= 0: # now, while the body the spell is working on is still in one piece
			e.stop_casting()
		for group in e.get_groups():
			e.remove_from_group(group)
		e.hide()
		e.process_mode = Node.PROCESS_MODE_DISABLED
		from.mason.rubble.append(e)
	from.alive = 0
	from.to_spawn = 0
	from.waking = 0
	from.boss_due = false
	from.boss = null
	if from.coop:
		from.coop.roll.clear()
		from.coop.dead.clear()
		from.coop.risable.clear()

# The player goes back up, and leaves the enemies that are still about down there. (arena.enter_next)
func leaves_enemies() -> void:
	arena = me.arena
	if arena.is_dark():
		sweep_away(arena)

# The zombies that dragged the player, as the zombies are when the player goes: which zombies, and what the player shot off. The same zombies are the first up there.
func remembers() -> void:
	var all := []
	for e: Variant in grudge:
		if is_instance_valid(e) and not e.is_queued_for_deletion() and e.health > 0:
			all.append([e.kind, e.look, range(2, e.own).filter(func(i: int) -> bool: return e.pieces[i].has("gone")), e.max_health])
	grudge = all.slice(-3)

func come_back() -> void:
	for g: Variant in grudge:
		if not g is Array or arena.over:
			continue
		var e: CharacterBody3D = arena.make_enemy(g[0])
		e.look = g[1]
		var steps: Vector3 = arena.stairs_foot()
		var near: Array = arena.spawns.duplicate()
		near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(steps) < b.distance_squared_to(steps))
		e.position = near[randi() % mini(near.size(), 3)] if near else arena.ways.pick_grave()
		arena.game.add_child(e)
		for i: int in g[2]:
			if i not in [arena.Enemy.HIPS]:
				e.vanish(e.pieces[i])
		if g[2].any(func(i: int) -> bool: return i in [2, 4, 7, 9]):
			Wounds.start_legless(e)
		arena.alive += 1
		arena.to_spawn = maxi(arena.to_spawn - 1, 0)
		if arena.coop:
			arena.coop.born(e, arena.coop.next_prey(), arena.to_spawn)
	grudge = []

# How many enemies come on this floor: if the player fell from this floor, only the enemies that were left, and no enemy at all if the player had cleared the floor. (arena.start_wave)
func still_owed(many: int) -> int:
	var n: int = me.arena.wave
	returns = owed.get(n, {})
	owed.erase(n)
	if settled.has(n):
		returns = {}
		grudge = []
		return 0
	if not returns:
		return many
	var left: int = mini(returns.left, many)
	if left and (not me.arena.coop or me.arena.coop.leads()):
		me.arena.get_tree().create_timer(1.6, false).timeout.connect(come_back)
	else:
		grudge = []
	return left

# A boss the player left is as badly hurt as before, and a boss the player killed stays dead.
func boss_waits(due: bool) -> bool:
	return due and not settled.has(me.arena.wave) and returns.get("boss", 1.0) > 0

func hurts_boss(boss: CharacterBody3D) -> void:
	if not returns.has("boss"):
		return
	boss.health = clampi(int(boss.max_health * returns.boss), 1, boss.max_health)
	returns.erase("boss")

# And what you had started still runs.
func goes_on() -> void:
	if returns.has("goal") and me.arena.goal:
		me.arena.goal.hear(returns.goal[0], returns.goal[1])
		me.arena.goal.purse = returns.goal[2]
		returns.erase("goal")
	if returns.has("job") and me.arena.job:
		me.arena.job.catch_up(returns.job)
		returns.erase("job")

# A boss is dead: the player has earned the reward.
func pays_off() -> void:
	fallen = 0
	times = 0
	for i in 2:
		me.limbs.bares(i, false) # and a pair of boots

# --- Your grave ---

func opens_grave() -> void:
	tomb = arena.builder.grave(goal.at + Vector3.UP * 0.02, false, false, hash([arena.tower_seed, arena.wave, fallen]))
	tomb.rotation.y = 0.0
	tomb.scale = Vector3.ONE
	arena.level.add_child(tomb)
	tomb.global_position = goal.at + Vector3.UP * 0.02
	arena.dig(goal.at, 2.0)
	arena.play("grave_mouth", goal.at)

# Feet first. The player catches the rim with one hand, the zombies stand all round the grave and look down at the player, and there's earth on the player's eyes.
func sinks_in() -> void:
	places(SINKS.over)
	how = "sinks"
	t = 0.0
	lifted = me.camera.global_position
	me.dragged = Vector3.ZERO
	me.collision_mask = 0
	me.position = Vector3(goal.at.x, me.position.y, goal.at.z)
	for h: Hauler in haulers.duplicate():
		h.let_go()
	haulers.clear()
	drop_stubs()
	# What's round the hole: earth, further than you can see from in there.
	var here: Vector3 = goal.at
	pit = Node3D.new()
	pit.position = here
	arena.game.add_child(pit)
	pit.rotation.y = atan2(way.x, way.z)
	var rng := RandomNumberGenerator.new()
	var earth := []
	for row in 4: # the walls of the grave, block on block
		for k in 9:
			for one: float in [-1.0, 1.0]:
				for spot: Vector3 in [Vector3(one * 0.82, 0, (k - 4) * 0.3)] + ([Vector3((k - 4) * 0.3, 0, one * 1.28)] if absi(k - 4) < 3 else []):
					var size := Vector3.ONE * rng.randf_range(0.28, 0.36)
					earth.append([Transform3D(Basis.from_euler(Vector3(randfn(0, 0.08), randfn(0, 0.12), randfn(0, 0.08))), spot + Vector3(rng.randf_range(-0.05, 0.05), row * 0.26 - 0.72 + rng.randf_range(-0.03, 0.03), rng.randf_range(-0.05, 0.05))), size, [arena.dirt, arena.mud, arena.pit][rng.randi() % 3]])
	Arena.batch(pit, earth)
	around.clear()
	var there: Array = arena.near(here, 7).filter(func(e: CharacterBody3D) -> bool: return Hauler.can(e))
	there.sort_custom(func(a: CharacterBody3D, b: CharacterBody3D) -> bool: return a.position.distance_squared_to(here) < b.position.distance_squared_to(here))
	for e: CharacterBody3D in there.slice(0, 6): # where the player sees the zombies, over the player's feet and beside the player
		e.hunch = 0.14 if around.is_empty() else 0.55 # a zombie at the player's feet would only show the player a back
		around[e] = here + way.rotated(Vector3.UP, [0.0, 0.75, -0.75, 1.5, -1.5, 2.3][around.size()]) * [1.95, 1.75, 1.75, 1.45, 1.45, 1.6][around.size()]
	for side: Array in [[Vector3(3.2, -0.9, 0), Vector3(4.8, 1.7, 9)], [Vector3(-3.2, -0.9, 0), Vector3(4.8, 1.7, 9)], [Vector3(0, -0.9, 3.4), Vector3(9, 1.7, 4.2)], [Vector3(0, -0.9, -3.4), Vector3(9, 1.7, 4.2)]]:
		pit.add_child(Arena.mesh_box(side[1], arena.mud, side[0]))
	var candle := Arena.lamp_of(Color("ff9a4a"), 4.5, 2.6) # from below, onto the zombies' faces
	candle.light_specular = 0.2
	candle.position = Vector3(0.0, 0.12, 0.35)
	pit.add_child(candle)
	arena.dig(here, 3.0)
	arena.play("earth_back")
	me.shake = 1.4
	look_to(way, 0.7)

func sinks(delta: float) -> void:
	if not me.down and t < SINKS.bottom: # the last enemy is dead: the player climbs out
		fills_in()
		drops_hand()
		me.collision_mask = me.MEETS
		gets_off()
		return
	me.dragged = Vector3.UP * 0.001 # you don't fall through the floor by yourself
	me.velocity = Vector3.ZERO
	me.safe = 1.0
	if is_instance_valid(tomb) and t > 0.16:
		tomb.hide() # or the tomb would be a lid
	var before := t - delta
	if before < 0.3 and t >= 0.3:
		held = {at = goal.at + way * 0.12 + way.cross(Vector3.UP) * -0.56 + Vector3.UP * 0.12, normal = Vector3.UP}
		me.limbs.hold_on(glove, "open")
		arena.play("dig_glove", null, 0.74)
		me.rattle(0.6)
	if t > 0.5 and t < SINKS.bottom and Engine.get_physics_frames() % 7 == 0: # spadefuls
		var from: Vector3 = goal.at + Vector3(randf_range(-0.6, 0.6), randf_range(0.3, 0.9), randf_range(-0.8, 0.8))
		for big in 2:
			var b = arena.burst(from, Color(["3a2818", "55391f"][big]), [26, 10][big], [0.035, 0.07][big])
			b.shine = 0
			b.direction = Vector3.DOWN
			b.spread = 50
			b.fastest = 2.6
			b.life = 0.7
	for at: float in [0.75, 1.25, 1.7]:
		if before < at and t >= at:
			arena.play("eyes_full", null, randf_range(0.8, 1.1))
			me.neck.speed += Vector3(randf_range(-1.5, 0.5), randf_range(-1, 1), randf_range(-1.5, 1.5))
			me.rattle(0.5)
	me.fall.lids = minf(1.0, 1.15 - 0.55 * smoothstep(0.6, SINKS.bottom, t) - 0.5 * absf(sin(t * 7)) * smoothstep(0.7, 1.4, t)) * (1 - smoothstep(SINKS.bottom + 0.2, SINKS.bottom + 0.4, t))
	if before < SINKS.bottom and t >= SINKS.bottom:
		drops_hand()
		me.shake = 1.6
		if no_window(): # the grave stays the same grave
			buried = true
			arena.play("grave_seal")
		else:
			arena.play("earth_gives")
	if t >= SINKS.over:
		var here: Vector3 = goal.at
		fills_in()
		me.collision_mask = me.MEETS
		if buried:
			me.down = false
			me.health = 0
			how = ""
			arena.game_over()
			return
		me.down = false
		me.fall.how = ""
		me.holds.end("ankle")
		how = ""
		arrives_below(here, way, true)

func fills_in() -> void:
	for n in [pit, tomb]:
		Arena.rid(n)
	pit = null
	tomb = null
