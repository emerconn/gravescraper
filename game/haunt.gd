extends Node3D
# Somebody is the tower: a friend scanned the code on your headstone with their phone, sees this floor from above, and plays against
# you with one finger. arena.haunt is null until you invite one. The line to the phone is phone.gd, its page web/tower.html.
#
# What it can do costs blood (`blood`, up to FULL), which fills slowly by itself, faster when somebody is hurt, and at once when they
# jump: when a noise makes you turn round, run or shoot at nothing (`watch_you`). So it pays to listen, wait and pick the moment:
#   lamp    a hand of stone closes around a lamp, and it's dark
#   door    throws one shut and leans on it
#   rise    the floor heaves where the finger went, a hand breaks out at the end of it, and the next one climbs out there
#   steam   the same on a rig, where there's nothing to climb out of: a pipe bursts all along it
#   roof    dust trickles, and that piece of the ceiling comes down
#   sky     where there's no ceiling: lightning, into whatever is tallest there. The dead it strikes only get up burning, and wild
#   slap    in the open, pulled in from the edge: a giant's hand comes over it, stands there, and comes down flat
#   hold    one of them on strings, that goes where the finger goes, and wild when it's let go
#   claw    instead of all that is made of stone, on a floor that hangs from a crane, far away from the tower: a steel claw on a chain,
#           down out of the dark over you. It has you off your feet for a moment. Lamps and strings are done by the same one
#   dark    all of its blood: every lamp dies, one after another towards you, and when they're back everybody stands nearer
#   knock   behind a wall, steps where there's nobody, or one of them jerks. That's free, but after three you stop listening for a while
# While you shop it can do nothing to you but walk about overhead. It gets the floor that hangs there, and sets one `trap` in it.
# Rules: everything warns you for about a second, so you can see and hear it, and has an answer: get out of the way, break the door,
# tear loose, cut the strings, or shoot the hand, which costs the tower blood and blinds it (`struck`). Nothing here takes the last of your health,
# and nothing makes a floor longer than it was: who climbs out is one of those that were coming anyway (`spare`).
#
# The game of whoever invited it decides about everything (`leads`): a phone only ever asks, and never counts. What it starts is told
# to friends (`tell`), and every machine shows it by itself: hurting you is up to your own, hurting a zombie to the one that moves it.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Phone := preload("res://game/phone.gd")
const StoneHand := preload("res://game/stone_hand.gd")
const Vents := preload("res://game/vents.gd")
const Wreck := preload("res://game/wreck.gd")
const Rigging := preload("res://game/crane_look.gd")
const Qr := preload("res://game/qr.gd")
const NAMES := ["MOTHER", "NANA", "THE LANDLADY", "OLD BONES", "HUNGER", "UNCLE", "THE CELLAR", "LITTLE SISTER"] # nobody types one, so nobody has to read what they'd type
const FULL := 5.0 # as many as its hand has fingers
const FILLS := 3.8 # seconds for one of them
const COSTS := {lamp = 1.0, door = 1.0, rise = 2.0, steam = 2.0, roof = 2.0, sky = 3.0, hold = 2.0, knock = 0.0, slap = 3.0, dark = 5.0, claw = 2.0}
const WARNS := {lamp = 0.95, door = 0.95, roof = 1.6, sky = 2.2, hold = 0.5, steam = 1.3, slap = 1.75, dark = 1.4, claw = 1.6} # seconds. `rise` takes as long as its crack is
const LASTS := {lamp = 10.0, door = 4.5, steam = 3.2, hold = 7.0, dark = 1.9}
const WILD := 6.0 # seconds one goes on that it let go of
const REACHES := {lamp = 2.4, door = 1.7, wall = 1.6, one = 1.8} # metres from a finger
const LONGEST := 9.0 # metres of a crack
const RUNS := 6.5 # and how fast it goes
const GRABS := 1.05 # metres around the hand that gets you by the ankle
const GRIPS := 1.0 # seconds it holds you by it
const CLAW := {size = 1.0, high = 14.0, from = 7.5, drops = 0.34, lifts = 1.7, holds = 2.2} # how big, how far up it comes from, how high it hangs before it drops, for how long it does, how high it has you, and for how long
const NEARER := 5.5 # metres from you that they stand after the dark, at least
const HARD := 3 # shots for a giant's hand
const LONG := 1.42 # how long one is from its wrist to where its fingers end, when it lies flat, at size 1
const TIRES := 20.0 # seconds until a noise is forgotten. Each one before that is weaker
const LISTENS := 3 # and after so many you don't listen any more
const JUMPS := 1.3 # seconds after a noise in which what you do is because of it
const GRACE := 7.0 # and until a phone that's gone quiet has let go: somebody only looked at a message
const SPRINGS := {lamp = 4.5, door = 2.6, rise = 2.6, steam = 2.6, slap = 3.4, roof = 2.0, sky = 3.0} # metres, how near you have to come to a trap
const FALLS_ON := 1.25 # and under a piece of the ceiling
const STRIKES := 4.0 # metres around a finger that lightning looks for something tall
const BLIND := 3.0 # seconds, when somebody shot its hand
const EXTRA := 2 # who may climb out on a floor that has nobody left to come, and one more every few floors
const HURTS := ["rise", "steam", "roof", "sky", "slap", "claw"]
const BOTH := 3 # of those at once
const SHOW := 44 # zombies in one picture
const PUPPETS := ["walker", "runner", "spitter", "host", "brute", "summoner", "necromancer"] # who can hang on strings
const KINDS := ["walker", "runner", "spitter", "host", "brute", "summoner", "necromancer", "floater", "gargoyle", "boss", "hurler", "climber", "wheel", "crow", "leech"]
# What has happened since the last picture: [which, where, how much]
const HURT := 1
const DIED := 2
const BEGAN := 3 # what it asked for. how much: which of DEEDS
const SPOILED := 4 # somebody shot its hand
const NO := 5 # it can't have that
const OPEN := 6 # a crate or a piece of the ceiling is gone
const DONE := 7 # it worked
const FELL := 8 # somebody died
const CLEARED := 9
const ENDS := 10 # and where what has begun ends
const JUMPED := 11 # they were frightened
const SET := 12 # a trap. how much: which of DEEDS
const DEEDS := ["lamp", "door", "rise", "steam", "roof", "sky", "hold", "knock", "slap", "dark", "claw"]
const POKES := 1 << 20 # instead of a cell: one of them
const PRINTS := 30 # footprints with nobody in them


var arena: Node3D
var whose := -1 # whose game it's in, if that's a friend's
var name_now := 0
var here := false # somebody is the tower
var blood := FULL
var blind := 0.0
var touches: Array[Dictionary] = [] # what's going on
var many := 0
var spare := 0 # how many it may still wake on this floor
var level := 0 # which floor all of this is about: its node
var lamps: Array[Dictionary] = [] # {at, out: which way the hand comes, light, on, off, energy, of: shell.gd's, dark: it holds it, touched}
var clock := 0.0
var breath := 0.0
var breathed := 0.0
var blink := 0.0
var stirs := 0.0 # it has just woken up, and every lamp shows it
var settled := 0.0 # seconds on this floor, which may still be being built
var health_was := 100
var blow_was := 9.0
var slash_was := 9.0
var knocked := -9.0
var noises: Array[float] = [] # when there was one
var laughed := -9.0
var jokes := 0 # it may laugh once for each time it has bitten or frightened you
var leapt := {} # when a friend was last frightened
var scare := {} # the last noise: {at, left, off: how far you were turned away from it, ran}
var fed := false # it has had its first blood
var lapse := 0.0 # seconds since the phone was there
var trap := {} # {id: of which floor, what, at, to}
var set_at := -9.0
var wild: Array[Array] = [] # whom lightning has struck: [who, seconds left]
var prints: MultiMesh
var printed := 0
var dirt := 0.0 # seconds until more can fall into your grave
var said_here := 0.0
var news: Array[Array] = []
var handles := {} # the id of one of them: the number the phone knows it by
var by_handle := {}
var places := {} # and where it was
var next_handle := 0
var told_floor := -1 # which one the phone has
var told_crates := {}
var told_roof := 0
var was_next := false
var was_over := false

func _init(from: Node3D) -> void:
	arena = from
	process_physics_priority = 1 # after they've moved, or whoever hangs on strings would put its arms down again

# The one there is, or a new one.
static func of(arena: Node3D) -> Node3D:
	if not arena.haunt:
		StoneHand.make() # not in the middle of a fight
		arena.haunt = new(arena)
		arena.game.add_child(arena.haunt)
	return arena.haunt

# --- Who is the tower ---

func leads() -> bool:
	return whose < 0

# The code to scan. Opens the line if there is none.
static func invite(arena: Node3D) -> void:
	if not Phone.us:
		Phone.open()
	of(arena).whose = -1
	DisplayServer.clipboard_set(Phone.us.page) # for somebody who isn't in the room

func throw_out() -> void:
	Phone.hang_up()
	fed = false
	if here:
		leaves()

func called() -> String:
	return NAMES[name_now]

func comes(who: int) -> void:
	name_now = posmod(who, NAMES.size())
	if here:
		return
	here = true
	lapse = 0.0
	if not fed: # once, or whoever looked at a message for a moment would come back with a full hand
		blood = FULL * 0.6
	fed = true
	health_was = arena.player.health
	if leads() and Phone.us and Phone.us.known: # everybody started again
		tell(["here", name_now])
		return
	arena.hud.announce("%s IS THE TOWER\nshoot the hand" % called())
	sound("stone_lid", null, 0.7)
	sound("strain", arena.player.position + Vector3.UP * 5, 0.6, 3)
	blink = 2.5
	stirs = 1.3
	arena.player.shake = maxf(arena.player.shake, 0.8)
	if leads():
		if Phone.us:
			Phone.us.known = true
		tell(["here", name_now])

# Everything is as it was before.
func leaves() -> void:
	here = false
	for t in touches:
		end(t)
	touches.clear()
	trap = {}
	for l in lamps: # the ones it holds. If the power is out, that has nothing to do with it
		relight(l)
		if lit(l) and not (l.of and l.of.mood != "on"):
			l.light.light_energy = l.energy
	for w in wild:
		if is_instance_valid(w[0]) and arena.is_ours(w[0]):
			w[0].excite(0.0)
	wild.clear()
	arena.hud.announce("%s LETS GO" % called())
	sound("answer", arena.player.position + Vector3.DOWN * 4, 0.8)
	if leads():
		tell(["gone"])
	whose = -1

func tell(what: Array) -> void:
	if arena.coop:
		arena.coop.net.tell("haunt", what)

# --- Every frame, also when the game stands still: what comes from the phone, and what goes to it ---

func run(delta: float) -> void:
	var line = Phone.us
	if not line:
		return
	line.poll(delta)
	dirt -= delta
	lapse = 0.0 if line.held else lapse + delta
	if here and lapse > 1:
		for t in touches: # nobody holds the strings
			if t.what == "hold" and t.t < LASTS.hold:
				lets_go(t)
	if here and lapse > GRACE:
		line.known = false
		leaves()
	for i in 20:
		var m: Array = line.next()
		if m and m[0] == Phone.HELLO and m.size() > 1 and m[1] >= 0:
			line.name = m[1] % NAMES.size()
		if line.held and not here:
			told_floor = -1
			comes(line.name if line.name >= 0 else randi() % NAMES.size())
			line.name = name_now
		if not m:
			break
		if here:
			asks(m)
	if here and line.is_due():
		if told_floor != floor_id():
			line.say(floor_plan())
			told_floor = floor_id()
		line.say(picture())

# The next floor hangs over you, and all of it is there: it's built bit by bit (mason.gd).
func hangs() -> bool:
	if not arena.next:
		return false
	var site: Node = arena.Mason.site_of(arena.next)
	return site == null or site.done

# The floor it plays on: the one you're on, or the next one while that hangs over you.
func view() -> Dictionary:
	if hangs():
		var n: int = arena.wave + 1
		var site: Node = arena.Mason.site_of(arena.next)
		return {node = arena.next, n = n, map = site.map if site and site.map else Floors.generate(arena.tower_seed, n), area = Floors.area(arena.tower_seed, n), shell = arena.next.get_node_or_null("shell"), rig = arena.next.get_node_or_null("rig"), goal = arena.next.get_node_or_null("goal")}
	return {node = arena.level, n = maxi(arena.wave, 1), map = arena.map, area = arena.area, shell = arena.shell, rig = arena.rig, goal = arena.goal}

func floor_id() -> int:
	return hash([arena.tower_seed, maxi(arena.wave, 1) + int(hangs()), (arena.next if hangs() else arena.level).get_instance_id()])

# It says what a finger did, and never what that does. Everything is checked here: it's somebody else's device.
func asks(m: Array) -> void:
	var numbers := m.size() - 1
	var at := Vector3(m[1] / 100.0, 0, m[2] / 100.0) if numbers >= 2 and m[0] != Phone.HOLD else Vector3.ZERO
	at.y = Arena.floor_y(maxi(arena.wave, 1))
	var idle: bool = get_tree().paused or arena.wave == 0
	if hangs() and not idle and m[0] in [Phone.TAP, Phone.PRESS, Phone.LINE]:
		if numbers == (4 if m[0] == Phone.LINE else 2):
			plan_ahead(m[0], at, Vector3(m[3] / 100.0, 0, m[4] / 100.0) if numbers == 4 else at)
		return
	match m[0]:
		Phone.HELLO:
			told_floor = -1
			if numbers >= 1 and m[1] >= 0 and m[1] < NAMES.size() and m[1] != name_now:
				name_now = m[1]
				Phone.us.name = name_now
				tell(["here", name_now])
		Phone.TAP, Phone.PRESS:
			if numbers != 2:
				return
			if idle:
				rattle()
			elif m[0] == Phone.TAP:
				touch(at)
			else:
				ask("roof" if arena.shell and arena.shell.is_covered(at) else "sky", at)
		Phone.LINE:
			if numbers == 4:
				if idle:
					rattle()
				else:
					var to := Vector3(m[3] / 100.0, at.y, m[4] / 100.0)
					ask("steam" if arena.rig else "slap" if not arena.shell and from_edge(arena.map, at, to) else "rise", at, to)
		Phone.HOLD:
			if numbers == 3:
				var e = instance_from_id(by_handle.get(m[1], 0))
				if is_instance_valid(e) and e.health > 0 and not get_tree().paused:
					pull(e, Vector3(m[2] / 100.0, at.y, m[3] / 100.0))
		Phone.LAUGH:
			if clock - laughed > 4 and jokes > 0 and arena.wave > 0 and not get_tree().paused:
				jokes -= 1
				tell(["laughs"])
				laughs()
		Phone.FIST:
			ask("dark", arena.player.position)
		Phone.DROP:
			for t in touches:
				if t.what == "hold" and t.t < LASTS.hold:
					lets_go(t)

# You're lying in your grave. Earth comes down on you, so you know somebody is there.
func rattle() -> void:
	var g = arena.hud.grave
	if dirt > 0 or not g or not g.how:
		return
	dirt = 0.4
	g.crumble(26, 1.3)
	g.shock = maxf(g.shock, 0.7)
	g.noise(["knocking", "soil", "overhead"].pick_random(), randf_range(0.6, 0.8), 2)
	g.lamp.light_energy = 0.1
	news.append([DONE, Vector3.ZERO, 0])

# At you. All of the building does.
func laughs() -> void:
	laughed = clock
	stirs = 1.0
	blink = 1.6
	startle(arena.player.position + arena.player.basis.z * 4) # from behind you
	for k in 5:
		get_tree().create_timer(0.05 + k * 0.21, false).timeout.connect(func() -> void:
			sound("choke", arena.player.position + Vector3(sin(k * 2.1) * 5, 4, cos(k * 2.1) * 5), 0.62 - k * 0.035, 4)
			arena.player.shake = maxf(arena.player.shake, 0.3))

# A tap: whatever is nearest there. A lamp or a door, or else one of them, a wall, or the floor.
func touch(at: Vector3) -> void:
	look_about()
	var it := thing_at(at, lamps, arena.shell)
	if it:
		ask(it[0], at, at, it[1])
		return
	var who: Node3D = null
	for e in arena.near(at, 3.0):
		if e.kind in PUPPETS and e.rising <= 0 and not e.parts and flat(e.position, at) < (1.4 if not who else flat(who.position, at)):
			who = e
	if who:
		ask("knock", who.position, Vector3.ZERO, Vector2i(who.tag % POKES, POKES))
		return
	for way: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var c: Vector2i = arena.cell_of(at + way * REACHES.wall)
		if arena.map.get(c, " ") == "#":
			ask("knock", at, at, c)
			return
	if on_floor(at) != Vector3.INF:
		ask("knock", at, at, Vector2i.MAX)
	else:
		news.append([NO, at, 0])

# Which lamp or door is there: [which of COSTS, its key], or nothing.
func thing_at(at: Vector3, of: Array[Dictionary], shell: Node3D) -> Array:
	var best := []
	var far := INF
	for i in of.size():
		var d := flat(of[i].at, at)
		if d < minf(far, REACHES.lamp):
			far = d
			best = ["lamp", Vector2i(i, 0)]
	if shell:
		for c: Vector2i in shell.doors:
			var d := flat(arena.cell_center(c.x, c.y), at)
			if d <= minf(far, REACHES.door):
				far = d
				best = ["door", c]
	return best

# From the last cell before the drop, or from past it, and inwards: a hand over the edge, and not a crack.
static func from_edge(map: Dictionary, at: Vector3, to: Vector3) -> bool:
	var c := Vector2i(floori(at.x / Arena.CELL), floori(at.z / Arena.CELL))
	var way := Vector2(to.x - at.x, to.z - at.z).normalized()
	return map.get(c, " ") == " " or Floors.WAYS.any(func(w: Vector2i) -> bool: return map.get(c + w, " ") == " " and way.dot(-Vector2(w)) > 0.7)

# --- While you shop: the floor that hangs over you ---

# One trap, for whoever comes near it up there. A tap anywhere else is somebody who walks about over your head.
func plan_ahead(how: int, at: Vector3, to: Vector3) -> void:
	var v := view()
	var what := ""
	var cell := Vector2i(floori(at.x / Arena.CELL), floori(at.z / Arena.CELL))
	at.y = 0
	to.y = 0
	match how:
		Phone.TAP:
			var it := thing_at(at, lamps_on(v), v.shell)
			if not it:
				overhead(at)
				return
			what = it[0]
		Phone.PRESS:
			if v.map.get(cell, " ") not in " #":
				what = "roof" if v.shell and cell in v.shell.covered else "sky" if not v.shell else ""
		Phone.LINE:
			what = "steam" if v.rig else "claw" if v.node.get_node_or_null("crane") else "slap" if not v.shell and from_edge(v.map, at, to) else "rise"
	if what == "" or clock - set_at < 0.5:
		news.append([NO, at, 0 if what == "" else 1])
		return
	set_at = clock
	trap = {id = v.node.get_instance_id(), what = what, at = at, to = to}
	news.append([SET, at, DEEDS.find(what)])
	news.append([ENDS, to, DEEDS.find(what)])
	overhead(at, true)

# Steps, or something heavy that's being put down.
func overhead(at: Vector3, heavy := false) -> void:
	if not heavy and not is_heard():
		return
	noises.append(clock)
	tell(["overhead", at, heavy])
	above(at, heavy)

func above(at: Vector3, heavy: bool) -> void:
	if not arena.next:
		return
	var under := Vector3(at.x, Arena.floor_y(arena.wave + 1) - Arena.SLAB_H - 0.05, at.z)
	var fresh := noises.size() <= 1 or heavy
	startle(under)
	var goes: Vector3 = (arena.player.position - at) * Vector3(1, 0, 1)
	for k in 1 if heavy else 5:
		get_tree().create_timer(0.05 + k * 0.47, false).timeout.connect(func() -> void:
			var foot: Vector3 = under + goes.limit_length(1).normalized() * minf(k * 0.8, goes.length()) if not heavy else under
			sound("stone_lid" if heavy else "overhead", foot, 0.7 if heavy else 0.8 + 0.06 * (k % 2), (4 if heavy else 6 if fresh else -2))
			arena.player.shake = maxf(arena.player.shake, 0.55 if heavy else 0.32)
			var was: bool = arena.apart
			arena.apart = true
			for big in 2: # what comes loose under it
				var dust = arena.burst(foot, Color(["a49a86", "6f685b"][big]), [60, 14][big] * (2 if heavy else 1), [0.05, 0.13][big])
				dust.direction = Vector3.DOWN
				dust.spread = 50 if heavy else 28
				dust.slowest = 0.3
				dust.fastest = 3.2
				dust.life = 1.7
			arena.apart = was)

# Whoever comes near it sets it off, with all of its warning.
func watch_trap() -> void:
	if not trap or arena.next or arena.over or arena.wave < 1 or blind > 0:
		return
	if trap.id != arena.level.get_instance_id(): # you took the other way up
		trap = {}
		return
	if arena.alive <= 0 and arena.still_to_come() <= 0:
		return
	var people: Array = [arena.player.global_position]
	if arena.coop:
		people = arena.coop.standing().values()
	var from: Vector3 = Vector3(trap.at.x, Arena.floor_y(arena.wave), trap.at.z)
	var to: Vector3 = Vector3(trap.to.x, from.y, trap.to.z)
	for at: Vector3 in people:
		var there := Geometry3D.get_closest_point_to_segment(at, from, to) if trap.what in ["steam", "slap"] else to if trap.what == "rise" else from
		if flat(at, there) < SPRINGS[trap.what] and absf(at.y - from.y) < 2:
			var what: String = trap.what
			var it := thing_at(from, lamps, arena.shell) if what in ["lamp", "door"] else [what, Vector2i.ZERO]
			trap = {}
			if it:
				ask(it[0], from, to, it[1], true)
			return

# --- Noises, and what they do to you ---

# After three of them you know it's only somebody's finger.
func is_heard() -> bool:
	noises = noises.filter(func(at: float) -> bool: return clock - at < TIRES)
	if noises.size() < LISTENS:
		return true
	news.append([NO, arena.player.position, 3])
	return false

func startle(at: Vector3) -> void:
	var p = arena.player
	scare = {at = at, left = JUMPS, off = turned_away(at), ran = p.sprinting}

func turned_away(at: Vector3) -> float:
	var p = arena.player
	return absf((-p.global_basis.z * Vector3(1, 0, 1)).signed_angle_to((at - p.global_position) * Vector3(1, 0.001, 1), Vector3.UP))

# Every machine watches its own player: whoever turns round to it, runs, or shoots at nothing has jumped.
func watch_you(delta: float) -> void:
	if not scare:
		return
	scare.left -= delta
	if scare.left <= 0:
		scare = {}
		return
	var p = arena.player
	if p.holds.has("face") or p.holds.has("knife") or p.fall.helpless() or p.down:
		return
	var turned: bool = scare.off > 1.2 and turned_away(scare.at) < 0.7
	var runs: bool = p.sprinting and not scare.ran
	var fires: bool = p.flash_time > 0 and arena.near(p.position, 18).all(func(e: Node3D) -> bool: return e.rising > 0 or turned_away(e.position) > 0.35)
	if turned or runs or fires:
		scare = {}
		if leads():
			frightened(p.position)
		else:
			tell(["jumped"])

func frightened(at: Vector3) -> void:
	blood = minf(blood + 1, FULL)
	jokes = 1
	news.append([JUMPED, at, 0])

static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# Whether it may do that now, and what it costs. what: one of COSTS.
func ask(what: String, at: Vector3, to := Vector3.ZERO, key := Vector2i.ZERO, free := false) -> bool:
	var no := func(why: int) -> bool:
		news.append([NO, at, why])
		return false
	if arena.over or arena.is_cleared() or arena.wave < 1 or blind > 0 or arena.city.kaboom.sweeping():
		return no.call(1)
	if arena.crane and what in ["rise", "slap"]: # there's nothing of the tower's under this floor or beside it
		what = "claw"
	if blood < COSTS[what] and not free:
		return no.call(2)
	if what in HURTS and touches.filter(func(t: Dictionary) -> bool: return t.what in HURTS).size() >= BOTH:
		return no.call(1)
	match what:
		"knock":
			if clock - knocked < 0.9:
				return no.call(1)
			if not is_heard():
				return false
			knocked = clock
			to = Vector3([1.0, 0.55, 0.3][noises.size()], 0, 0) # how strong it is
			noises.append(clock)
		"lamp":
			var l := lamps[key.x]
			if not lit(l) or l.dark or touches.any(func(t: Dictionary) -> bool: return is_same(t.get("lamp"), l)):
				return no.call(1)
			at = l.at
		"door":
			var d: Dictionary = arena.shell.doors.get(key, {broken = true})
			if d.broken or d.get("held", 0.0) > 0 or touches.any(func(t: Dictionary) -> bool: return t.what == "door" and t.key == key):
				return no.call(1)
			at = arena.cell_center(key.x, key.y)
		"rise", "steam", "claw":
			if what == "claw" and (touches.any(func(t: Dictionary) -> bool: return t.what == "claw") or arena.crane.falling or arena.crane.is_groaning()): # there's only one, and a corner that drops is enough
				return no.call(1)
			for i in 40: # a finger that began on a wall means the floor beside it
				if on_floor(at) != Vector3.INF or flat(at, to) < 0.3:
					break
				at = at.move_toward(to, 0.25)
			if on_floor(at) == Vector3.INF:
				return no.call(0)
			to = runs_to(at, to)
			if what != "steam" and arena.map.get(arena.cell_of(to), " ") not in ".SPH":
				return no.call(0)
		"slap":
			var land := lands_on(at, to)
			if not land:
				return no.call(0)
			if touches.any(func(t: Dictionary) -> bool: return t.what == "slap"):
				return no.call(1)
			at = land[0]
			to = land[1]
		"dark":
			if arena.rig or arena.is_dark() or touches.any(func(t: Dictionary) -> bool: return t.what == "dark") or arena.player.leech:
				return no.call(1)
		"roof":
			var c: Vector2i = arena.cell_of(at)
			if arena.map.get(c, "#") in "#c":
				return no.call(0)
			if touches.any(func(t: Dictionary) -> bool: return t.what == "roof" and t.key == c):
				return no.call(1)
			key = c
			at = arena.cell_center(c.x, c.y)
		"sky":
			if on_floor(at) == Vector3.INF:
				return no.call(0)
	at.y = Arena.floor_y(arena.wave)
	to.y = at.y
	blood -= COSTS[what] * float(not free)
	many += 1
	news.append([BEGAN, at, DEEDS.find(what)])
	if what in ["rise", "steam", "slap", "claw"]:
		news.append([ENDS, to, DEEDS.find(what)])
	tell(["starts", many, what, at, to, key])
	begin(many, what, at, to, key)
	return true

# On the floor, or INF where there is none.
func on_floor(at: Vector3) -> Vector3:
	return at if arena.map.get(Vector2i(floori(at.x / Arena.CELL), floori(at.z / Arena.CELL)), " ") in ".SPHDc" else Vector3.INF

# As far as the floor goes on that way, without a wall in it.
func runs_to(from: Vector3, to: Vector3) -> Vector3:
	var way := ((to - from) * Vector3(1, 0, 1)).limit_length(LONGEST)
	var good := from
	for i in ceili(way.length() / 0.25) + 1:
		var p := from + way.normalized() * minf(i * 0.25, way.length())
		if on_floor(p) == Vector3.INF:
			break
		if arena.map.get(arena.cell_of(p), " ") in ".SPH": # under a crate, but not up through it
			good = p
	return good

# Where a giant's hand comes over the edge, and where its fingers end when it lies there. Not through a wall.
func lands_on(at: Vector3, to: Vector3) -> Array:
	var way := ((to - at) * Vector3(1, 0, 1)).normalized()
	if way == Vector3.ZERO:
		return []
	for i in 12: # the finger may have begun out in the air
		if on_floor(at) != Vector3.INF:
			break
		at += way * 0.5
	if on_floor(at) == Vector3.INF:
		return []
	while on_floor(at - way * 0.2) != Vector3.INF:
		at -= way * 0.2
	var end := at
	var most := clampf(flat(at, to), 5.0, LONGEST)
	while flat(at, end) < most and on_floor(end + way * 0.25) != Vector3.INF:
		end += way * 0.25
	return [at, end] if flat(at, end) >= 3.6 else []

# --- What it does ---

# On every machine. key: which lamp, door or piece of the ceiling.
func begin(id: int, what: String, at: Vector3, to: Vector3, key: Vector2i) -> void:
	look_about()
	blink = maxf(blink, 0.7)
	var t := {id = id, what = what, at = at, to = to, key = key, t = 0.0, hand = null, step = 0, spoiled = false}
	match what:
		"lamp":
			var l := {}
			for o in lamps: # by where it is: friends may have found them in another order
				if flat(o.at, at) < 1 and (not l or flat(o.at, at) < flat(l.at, at)):
					l = o
			if not l:
				return
			t.lamp = l
			var up: bool = l.out.y > 0.5
			var wall: bool = not up and arena.map.get(arena.cell_of(l.at + l.out * 0.6), " ") == "#"
			var hand := grow(t, 0.92 if up else 1.0 if wall else 2.3)
			if arena.crane: # from above
				hand.from_there(l.at + Vector3.UP * 0.9, Vector3.DOWN, Vector3.RIGHT if hash(key) % 2 else Vector3.BACK, CLAW.high)
			elif up: # out of the ceiling beside it, and around it from below
				var side: Vector3 = Vector3.RIGHT if hash(key) % 2 else Vector3.BACK
				hand.from_there(l.at + Vector3.UP * 0.36 + side * 0.36, Vector3.DOWN, -side, 1.4)
			elif wall: # straight out of it, and down over the lamp
				hand.from_there(l.at + l.out * 0.02 + Vector3.UP * 0.32, -l.out + Vector3.UP * 0.12, Vector3.DOWN, 1.5)
			else: # out of the corner post, or from outside, and over the top of it
				hand.from_there(l.at + l.out * 0.95 + Vector3.DOWN * 1.75, Vector3.UP - l.out * 0.1, -l.out, 4.4)
			hand.spread = 1.0
			sound("stone_coil", l.at)
			sound("wire_bend", l.at)
		"door":
			if not arena.shell or not arena.shell.doors.has(key):
				return
			var d: Dictionary = arena.shell.doors[key]
			var side: float = signf((arena.player.global_position - d.node.global_position).dot(d.along))
			for k in 2: # one on each side, or from behind it'd be a door that just doesn't open
				var way: Vector3 = d.along * (side if side else 1.0) * (1 - k * 2)
				var hand := grow(t, 1.3, "hand" if not k else "other")
				hand.from_there(d.node.global_position + Vector3.UP * 2.5 + way * 0.38, Vector3.DOWN, -way, 2.1)
				hand.spread = 0.8
			sound("door_fingers", at + Vector3.UP * 2)
			lesson("door")
		"rise", "steam":
			t.long = at.distance_to(to)
			t.runs = clampf(t.long / RUNS, 0.65, 1.4)
			t.earth = crack(at, to, what == "steam")
			sound("steam_line" if what == "steam" else "fault_split", at)
			if what == "steam":
				t.jets = []
			else:
				sound("heaves", at)
		"roof":
			if not arena.shell:
				return
			var hand := grow(t, 0.95)
			var side := Vector3.RIGHT.rotated(Vector3.UP, hash(id) % 6)
			hand.from_there(at + Vector3.UP * (Arena.WALL_H + 0.3), Vector3.DOWN, side, 0.8) # its fingers come through
			hand.close = 0.1
			hand.spread = 1.0
			sound("stone_nails", at + Vector3.UP * 4)
			sound("gravel_rain", at + Vector3.UP * 4, 0.86)
		"sky":
			t.light = OmniLight3D.new()
			t.light.light_color = Color("8fd0ff")
			t.light.light_energy = 0.0
			t.light.omni_range = 9.0
			add_child(t.light)
			sound("hair_rise", at + Vector3.UP * 2)
		"slap":
			var way := (to - at).normalized()
			var size := clampf(at.distance_to(to) / 1.6, 2.2, 3.5)
			var hand := grow(t, size)
			t.way = way
			var out := at - way * 1.0 # behind the parapet
			t.waits = StoneHand.pose(out + Vector3.UP * (1.25 - 0.62 * size), Vector3.UP + way * 0.12, way)
			t.stands = StoneHand.pose(at + way * 0.6 + Vector3.UP * (1.0 + 0.75 * size), Vector3.UP + way * 0.5, way)
			t.lies = StoneHand.pose(to - way * LONG * size + Vector3.UP * (0.17 * size), way, Vector3.DOWN)
			hand.home = t.waits
			hand.long = 3.0
			hand.stretch(out - way * 1.2 + Vector3.DOWN * 7)
			t.hard = HARD
			t.shade = Node3D.new() # the dark of a hand
			for b: Array in [[-0.1, 0.0, 0.76, 0.85]] + StoneHand.FINGERS.map(func(f: Array) -> Array: return [0.62 + f[2] * 0.36, f[0] * 1.25, 0.17, f[2] * 0.86]) + [[0.45, 0.52, 0.34, 0.17]]: # how far along, how far aside, how wide, how long
				var part := Arena.mesh_box(Vector3(b[2], 0.02 / size, b[3]), arena.pit, Vector3(b[1], 0, b[0] + (0.42 if b[3] == 0.85 else 0.0)))
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				t.shade.add_child(part)
			t.shade.position = to - way * LONG * size + Vector3.UP * 0.035
			t.shade.rotation.y = atan2(way.x, way.z)
			t.shade.scale = Vector3.ONE * 0.01
			add_child(t.shade)
			sound("ledge_grip", at)
			sound("spalling", at + Vector3.UP)
			lesson("slap")
		"claw":
			var hand := grow(t, CLAW.size)
			t.way = (to - at).normalized() if flat(at, to) > 0.3 else Vector3.RIGHT.rotated(Vector3.UP, hash(id) % 6)
			t.low = to + Vector3.UP * LONG * CLAW.size * 0.86 # its fingers on the floor
			t.start = to - t.way * clampf(flat(at, to), 2.0, 5.0) + Vector3.UP * CLAW.from
			hand.from_there(t.start, Vector3.DOWN, t.way, CLAW.high)
			hand.spread = 1.0
			t.shade = Node3D.new() # the dark of an open claw
			for k in 5:
				var part := Arena.mesh_box(Vector3(0.22, 0.02, 1.0) if k else Vector3(0.8, 0.02, 0.8), arena.pit, Vector3(0, 0, 0.72) if k else Vector3.ZERO)
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var arm := Node3D.new()
				arm.rotation.y = k * PI / 2 + PI / 4
				arm.add_child(part)
				t.shade.add_child(arm)
			t.shade.position = to + Vector3.UP * 0.035
			t.shade.scale = Vector3.ONE * 0.01
			add_child(t.shade)
			sound("chain_out", t.start + Vector3.UP * 4, 0.8, 4)
			sound("girder", t.start + Vector3.UP * 6, 1.1, 2)
			lesson("claw")
		"dark":
			t.order = lamps.filter(lit)
			t.order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return flat(a.at, arena.player.position) > flat(b.at, arena.player.position))
			t.order = t.order.map(func(l: Dictionary) -> Array: return [l, false])
			sound("drain_light")
		"knock":
			t.wall = wall_at(at, key) if key != Vector2i.MAX and key.y != POKES else []
			t.much = to.x
			startle(at)
			if key.y == POKES:
				for e in get_tree().get_nodes_in_group("enemies"):
					if e.tag % POKES == key.x and e.kind in PUPPETS:
						t.who = e
	touches.append(t)

# as_what: "hand", or "other" if it needs two.
func grow(t: Dictionary, size: float, as_what := "hand") -> StoneHand:
	var hand := StoneHand.new(arena, Floors.theme(arena.tower_seed, maxi(arena.wave, 1)) if not arena.crane else {stone = "7d5a10"}, called(), size)
	add_child(hand)
	if arena.crane: # it hangs on a chain, out of the dark
		var chain := Node3D.new()
		chain.position.y = -StoneHand.ARM * 0.9
		chain.rotation.x = PI / 2
		Rigging.draw(chain, Rigging.chain(4.0, false))
		chain.add_child(Arena.mesh_box(Vector3(0.12, 0.12, 40), Rigging.paint(Rigging.DARK, 0.5), Vector3(0, 0, 24)))
		hand.add_child(chain)
	hand.visible = false
	t[as_what] = hand
	return hand

func hands_of(t: Dictionary) -> Array:
	return [t.hand, t.get("other")].filter(func(h: Variant) -> bool: return is_instance_valid(h))

# The first few times you're told what to do about it.
func lesson(what: String) -> void:
	arena.hud.learn.call("tower " + what)

# On a paper tag, by hud.gd.
func prompt() -> String:
	var p = arena.player
	if p.suit or p.down:
		return ""
	for t in touches:
		if t.spoiled or arena.hud.learnt("tower " + t.what) > 4:
			continue
		if t.has("grip"):
			return "[C] TEAR YOUR LEG LOOSE" if t.what != "claw" else "[C] TEAR LOOSE"
		if t.what == "door" and t.step == 1 and arena.shell and arena.shell.doors.has(t.key) and arena.shell.doors[t.key].held > 0:
			var off: Vector3 = arena.shell.doors[t.key].node.global_position - p.global_position
			if off.length() < 2.6 and absf(off.y) < 1.5 and turned_away(arena.shell.doors[t.key].node.global_position) < 0.9:
				return "[SHIFT] RUN AT IT, OR SHOOT THE HAND"
	return ""

# Where on that wall, and which way it looks.
func wall_at(at: Vector3, c: Vector2i) -> Array:
	var middle: Vector3 = arena.cell_center(c.x, c.y)
	var off := (at - middle) * Vector3(1, 0, 1)
	var way := Vector3(signf(off.x), 0, 0) if absf(off.x) > absf(off.z) else Vector3(0, 0, signf(off.z))
	return [middle + way * 1.02 + Vector3.UP * (at.y + 1.5), way]

func _physics_process(delta: float) -> void:
	clock += delta
	if arena.level.get_instance_id() != level: # everything belonged to the floor you left
		look_about()
	if whose >= 0 and (not arena.coop or whose not in arena.coop.net.here): # they left, and their phone with them
		leaves()
	if not here and not touches:
		return
	watch_you(delta)
	var was: bool = arena.apart
	arena.apart = true # every machine shows all of this by itself
	breathe(delta)
	blind = maxf(blind - delta, 0)
	calm_down(delta)
	if leads():
		fill(delta)
		watch_trap()
	elif arena.player.health < health_was: # it feeds on you too
		tell(["ouch", health_was - arena.player.health])
	health_was = arena.player.health
	swat()
	for t in touches.duplicate():
		if t not in touches: # something else ended it
			continue
		t.t += delta
		for hand: StoneHand in hands_of(t):
			hand.step(delta)
		if t.spoiled:
			t.gone = t.get("gone", 0.0) + delta
			for hand: StoneHand in hands_of(t):
				hand.close = 0.0
				hand.out = move_toward(hand.out, 0, delta * (1.0 if t.gone < 0.3 else 5.0))
			if t.get("earth"):
				t.earth.on.position.y = -0.5 * t.gone / 0.7
			if t.gone > 0.7:
				end(t)
				touches.erase(t)
		elif call("do_" + t.what, t, delta):
			end(t)
			touches.erase(t)
	arena.apart = was

# Blood comes by itself, and faster when somebody is hurt.
func fill(delta: float) -> void:
	said_here += delta
	if arena.coop and said_here > 8: # for whoever comes later
		said_here = 0
		tell(["here", name_now])
	if arena.over or arena.wave < 1:
		return
	blood = minf(blood + delta / FILLS, FULL)
	if arena.player.health < health_was:
		bites(arena.player.position, health_was - arena.player.health)

func bites(at: Vector3, much: int) -> void:
	blood = minf(blood + much / 16.0, FULL)
	jokes = 1
	if Phone.us:
		Phone.us.takes += 1
	news.append([HURT, at, mini(much, 255)])

func end(t: Dictionary) -> void:
	if t.what == "steam":
		arena.hush(t.get("voice"))
	elif t.what == "dark":
		arena.lights_out = false
	for hand: StoneHand in hands_of(t):
		hand.queue_free()
	for on: Variant in [t.get("earth", {}).get("on"), t.get("light"), t.get("shade"), t.get("roots")] + t.get("jets", []):
		if is_instance_valid(on):
			on.queue_free()
	lets_loose(t)
	if t.has("lamp"):
		relight(t.lamp)
	if t.what == "door" and arena.shell and arena.shell.doors.has(t.key):
		var d: Dictionary = arena.shell.doors[t.key]
		d.held = 0.0
		if d.shut and not d.broken:
			for leaf: Node3D in d.leaves:
				leaf.rotation.y = 0.0
	if t.what == "hold":
		cut(t)
	if t.what == "dark":
		for o: Array in t.order:
			relight(o[0])
		if not arena.player.leech:
			arena.city.dim = 1.0

# That, for holds.gd.
class Leg extends RefCounted:
	var haunt: Node
	var t: Dictionary
	func _init(of: Node, touch: Dictionary) -> void:
		haunt = of
		t = touch
	func still() -> bool: return is_instance_valid(haunt) and t.has("grip")
	func let_go() -> void: haunt.lets_loose(t)
	func says() -> String: return haunt.prompt()

# Whatever had you by the leg.
func lets_loose(t: Dictionary) -> void:
	if t.erase("grip"):
		arena.player.holds.end("leg")

# Somebody hit its hand: with a shot (player.gd's trace), a blast, a boot. It lets go of whatever it had, and the phone goes black.
# A giant's takes a few.
func struck(hand: Node3D, at: Vector3, told := false) -> void:
	for t in touches:
		if hand not in hands_of(t) or t.spoiled or not hand.visible:
			continue
		if not told:
			tell(["struck", t.id])
			arena.hud.hit_marker(true)
		arena.player.shake = maxf(arena.player.shake, clampf(0.6 - at.distance_to(arena.player.position) / 20, 0, 0.5))
		if t.get("hard", 1) > 1:
			t.hard -= 1
			hand.hit(at, true, t.hard)
			continue
		t.spoiled = true
		hand.hit(at)
		for other: StoneHand in hands_of(t):
			other.twitch = 1.0
		lets_loose(t)
		if t.what == "door" and arena.shell and arena.shell.doors.has(t.key):
			arena.shell.doors[t.key].held = 0.0
		if t.has("lamp"):
			relight(t.lamp)
		if t.what == "hold":
			cut(t)
		if leads():
			blind = BLIND
			blood = maxf(blood - 1, 0)
			news.append([SPOILED, at, DEEDS.find(t.what)])

func blasted(at: Vector3, reach: float) -> void:
	for t in touches:
		for hand: StoneHand in hands_of(t):
			if not t.spoiled and hand.visible and hand.middle().distance_to(at) < reach + 0.6 * hand.scale.x:
				t.hard = 1
				struck(hand, hand.middle())

# The butt of your gun, or a blade.
func swat() -> void:
	var p = arena.player
	var lands: bool = blow_was < p.MELEE.lands and p.blow >= p.MELEE.lands or slash_was < p.CUT_TIME and p.slash >= p.CUT_TIME
	blow_was = p.blow
	slash_was = p.slash
	if not lands:
		return
	for t in touches:
		for hand: StoneHand in hands_of(t):
			var off: Vector3 = hand.middle() - p.camera.global_position
			if not t.spoiled and hand.visible and (t.has("grip") or off.length() < 2.5 + 0.6 * hand.scale.x and off.normalized().dot(-p.camera.global_basis.z) > 0.4):
				struck(hand, hand.middle() - off.normalized() * 0.2)

# It never takes the last of it: that's up to them.
func hurt_you(much: int, from: Vector3, over := false) -> void:
	var p = arena.player
	if p.fall.helpless() or p.down or arena.over:
		return
	if p.health <= 1 and not p.suit: # and it doesn't keep the dead off you either
		p.shake = maxf(p.shake, 0.6)
		return
	if over and p.dodging <= 0 and p.safe <= p.HURT_DELAY: # a scratch a moment ago is no shelter from a ceiling
		p.safe = 0.0
	var before: int = p.health
	p.hurt(clampi(much, 1, maxi(p.health - 1, 1)), from)
	if over and p.health < before:
		p.fall.knocked(p.position - from if flat(p.position, from) > 0.2 else p.basis.z)
	if p.health < before and leads():
		news.append([DONE, p.position, 1])

# --- One by one. Each returns whether it's over ---

func do_lamp(t: Dictionary, delta: float) -> bool:
	var l: Dictionary = t.lamp
	if not is_instance_valid(l.light) or not is_instance_valid(l.on) or l.of and l.of.mood == "dead": # shot down with its piece of the ceiling
		return true
	var hand: StoneHand = t.hand
	if t.t < WARNS.lamp:
		var s: float = t.t / WARNS.lamp
		hand.out = smoothstep(0, 0.55, s)
		hand.close = smoothstep(0.55, 1.0, s) * 0.55
		var on := randf() > 0.25 + s * 0.4
		show_lamp(l, on, randf_range(0.5, 1.3))
	elif t.step == 0:
		t.step = 1
		l.dark = true
		show_lamp(l, false)
		sound("glass_fist", l.at)
		arena.burst(l.at, Color("fff0c0"), 26)
	elif t.t < WARNS.lamp + LASTS.lamp:
		hand.close = 0.6 + 0.05 * sin(clock * 2.6)
		if l.light.light_energy > 0: # a generator started meanwhile, but it still holds this one
			show_lamp(l, false)
		if randf() < delta * 1.5: # some of it gets out between its fingers
			arena.burst(l.at, Color("ffd890"), 3)
	else:
		if t.step == 1:
			t.step = 2
			relight(l)
			sound("bulb_back", l.at)
		hand.close = 0.1
		hand.out = move_toward(hand.out, 0, delta * 1.8)
		return hand.out <= 0
	return false

func do_door(t: Dictionary, delta: float) -> bool:
	var s = arena.shell
	if not s or not s.doors.has(t.key):
		return true
	var d: Dictionary = s.doors[t.key]
	if d.broken: # right through its fingers
		for one: StoneHand in hands_of(t):
			one.hit(one.middle())
		if is_instance_valid(t.get("roots")):
			t.roots.queue_free()
		t.spoiled = true
		return false
	var here_at: Vector3 = d.node.global_position
	var hands := hands_of(t)
	if t.t < WARNS.door: # it creaks and shivers, and they come down over it
		var share: float = t.t / WARNS.door
		var off: Vector3 = arena.player.global_position - here_at
		var most := 0.24 if absf(off.dot(d.along)) < 1.5 and absf(off.dot(d.along.cross(Vector3.UP))) < 1.3 and absf(off.y) < 2 else 1.0 # you stand in it: only their fingers, over your head
		for one: StoneHand in hands:
			one.out = move_toward(one.out, most * smoothstep(0, 0.6, share), delta * 4)
			one.close = 0.35 * share
		if not d.shut:
			d.speed += randfn(0, 7) * share - signf(d.angle) * delta * 30 * share
		if randf() < delta * 14:
			var dust = arena.burst(here_at + Vector3(randf_range(-0.8, 0.8), 2.95, randf_range(-0.5, 0.5)), Color("8a8272"), 5, 0.05)
			dust.direction = Vector3.DOWN
			dust.life = 1.0
	elif t.step == 0:
		t.step = 1
		var stood_open: bool = not d.shut
		s.slam(t.key, LASTS.door)
		for one: StoneHand in hands:
			one.out = 1.0
			one.close = 0.12
			one.twitch = 1.0
		t.roots = roots(d)
		sound("sealed_in", here_at + Vector3.UP)
		if stood_open:
			sound("slam_door", here_at + Vector3.UP)
			arena.player.shake = maxf(arena.player.shake, clampf(0.9 - here_at.distance_to(arena.player.position) / 12, 0, 0.8))
			slam_dust(here_at, d.along)
			caught_in(t.key, d, here_at)
	elif t.t < WARNS.door + LASTS.door and d.held > 0:
		var shoved: float = d.get("shoved", 0.0)
		d.shoved = move_toward(shoved, 0, delta * 2.5)
		var pulls: float = absf(sin(clock * 2.3)) * 0.05 + 0.09 * shoved + 0.05 * d.strain / s.HOLDS
		for one: StoneHand in hands:
			one.spread = 1.0
			one.close = 0.1 + 0.06 * sin(clock * 5) + 0.25 * shoved
			one.twitch = maxf(one.twitch, 0.25 + 0.75 * maxf(d.strain / s.HOLDS, shoved))
		if d.shut and absf(d.angle) < 0.02: # it bulges, and strains under them
			for i in 2:
				d.leaves[i].rotation.y = pulls * (i * 2 - 1) * signf(sin(clock * 1.15))
		var grown: float = clampf((t.t - WARNS.door) / 0.6, 0, 1)
		t.roots.multimesh.visible_instance_count = int(t.roots.multimesh.instance_count * grown)
	else:
		if is_instance_valid(t.get("roots")):
			t.roots.queue_free()
			t.roots = null
			for i in 2:
				d.leaves[i].rotation.y = d.angle * (i * 2 - 1)
		for one: StoneHand in hands:
			one.out = move_toward(one.out, 0, delta * 2.0)
		return hands.all(func(one: StoneHand) -> bool: return one.out <= 0)
	return false

# What runs in its hands grows down over both halves of the door, on both sides.
func roots(d: Dictionary) -> MultiMeshInstance3D:
	var all := []
	var across: Vector3 = d.along.cross(Vector3.UP)
	for side: float in [-1.0, 1.0]:
		for k in 7:
			var x := (k - 3) * 0.17
			var y := 2.45
			while y > 0.25:
				var down := randf_range(0.1, 0.26)
				var to := clampf(x + randf_range(-0.12, 0.12) + 0.02 * (k - 3), -0.92, 0.92)
				all.append([Vector3(0.028, down, 0.03), Vector3(x, y - down / 2, side * 0.1)])
				all.append([Vector3(absf(to - x) + 0.028, 0.028, 0.03), Vector3((x + to) / 2, y - down, side * 0.1)])
				x = to
				y -= down
				if randf() < 0.13:
					break
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[1].y > b[1].y)
	var on := MultiMeshInstance3D.new()
	on.multimesh = MultiMesh.new()
	on.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	on.multimesh.mesh = Arena.box_mesh(Vector3.ONE)
	on.multimesh.instance_count = all.size()
	on.multimesh.visible_instance_count = 0
	for i in all.size():
		var at: Vector3 = all[i][1]
		on.multimesh.set_instance_transform(i, Transform3D(Basis(across, Vector3.UP, d.along).scaled_local(all[i][0]), across * at.x + Vector3.UP * at.y + d.along * at.z))
	on.material_override = Arena.glow(StoneHand.VEINS, 1.7)
	on.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.position = d.node.global_position
	add_child(on)
	return on

func slam_dust(at: Vector3, along: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var dust = arena.burst(at + Vector3.UP * (0.4 + k * 1.1), Color("7d7566").darkened(randf() * 0.3), 16, [0.05, 0.11, 0.2][k])
			dust.direction = along * side
			dust.spread = 70
			dust.slowest = 1.0
			dust.fastest = 7.0
			dust.damping = 5.0
			dust.life = 1.2
			dust.gravity = 1.5

# Whoever stands in it gets it in the face, and is thrown out to the side they came from. One of its own loses an arm.
func caught_in(key: Vector2i, d: Dictionary, at: Vector3) -> void:
	var across: Vector3 = d.along.cross(Vector3.UP)
	var p = arena.player
	var off: Vector3 = p.global_position - at
	var in_it: bool = absf(off.dot(d.along)) < 0.95 and absf(off.dot(across)) < 1.1 and absf(off.y) < 1.5
	if in_it and p.suit: # no door is any good against that
		arena.shell.break_door(key, d.along)
	elif in_it:
		var way: Vector3 = d.along * (signf(off.dot(d.along)) if absf(off.dot(d.along)) > 0.05 else 1.0)
		p.position += way * (1.0 - absf(off.dot(d.along)) if absf(off.dot(d.along)) < 1.0 else 0.0) # out of the leaves, and of the hand
		p.velocity = way * 7.0
		p.dodging = 0.0
		hurt_you(14, at - way)
	for e in arena.near(at, 1.5):
		off = e.position - at
		if absf(off.dot(d.along)) > 1.0 or e.rising > 0 or not arena.is_ours(e) or e.giant:
			continue
		var way: Vector3 = d.along * (signf(off.dot(d.along)) if absf(off.dot(d.along)) > 0.05 else 1.0)
		if e.kind in ["walker", "runner", "spitter", "host"] and not e.parts:
			var i: int = [3, 5].pick_random()
			if not e.pieces[i].has("gone"):
				e.sever(i, way * 3 + Vector3.UP * 3)
				e.lose(i)
		if e.health > 0 and not e.boss:
			e.hurt(30)
			if e.health > 0:
				e.stagger(way, 9)

func do_rise(t: Dictionary, delta: float) -> bool:
	var goes: float = t.t / t.runs
	heave(t.earth, goes * t.long, t.t, delta)
	if goes < 1.0:
		rumble(t, delta)
		return false
	if t.step == 0:
		t.step = 1
		t.up = t.t
		var p = arena.player
		var way: Vector3 = (t.to - t.at).normalized() if t.long > 0.3 else -p.basis.z
		arena.dig(t.to + Vector3.UP * 0.1, 1.6)
		sound("grab_ankle", t.to)
		p.shake = maxf(p.shake, clampf(0.9 - t.to.distance_to(p.position) / 12, 0, 0.7))
		if flat(p.position, t.to) < GRABS and absf(p.position.y - t.to.y) < 0.6 and p.is_on_floor() and p.dodging <= 0 and p.safe <= 0 and not p.down and p.holds.can_you(p.Holds.HURT) and p.holds.take("leg", Leg.new(self, t)): # by the leg
			var ahead: Vector3 = (-p.camera.global_basis.z * Vector3(1, 0, 1)).normalized()
			var hand := grow(t, 0.88) # out of the floor right before you, where you see it, and never around your eyes
			hand.from_there(Vector3(p.position.x, t.to.y, p.position.z) + ahead * 0.92 + Vector3.UP * 0.36, Vector3.UP - ahead * 0.22, -ahead, 1.7)
			hand.tag.position.z *= -1.25 # so you can read whose it is
			t.grip = GRIPS
			p.reloading = 0
			hurt_you(10, t.to + ahead)
			sound("ankle_vise", t.to)
			sound("ankle_crack", t.to)
			lesson("rise")
			blood_at(t.to + ahead * 0.4 + Vector3.UP * 0.4)
		else:
			var hand := grow(t, 1.0)
			hand.from_there(t.to + Vector3.UP * 0.85, Vector3.UP, way, 2.4)
			hand.spread = 1.0
	var since: float = t.t - t.up
	var hand: StoneHand = t.hand
	if t.has("grip"):
		has_you(t, delta)
		hand.out = smoothstep(0, 0.12, since)
		hand.close = 0.55 * smoothstep(0.04, 0.17, since) + 0.05 * sin(clock * 14)
		hand.spread = 0.3
		hand.twitch = maxf(hand.twitch, 0.4)
	else:
		hand.out = smoothstep(0, 0.14, since) if since < 1.0 else 1 - smoothstep(1.25, 1.7, since)
		hand.close = 0.0 if since < 0.5 else 0.85 * smoothstep(0.5, 0.8, since) # it takes hold of the edge, and pulls
	if since > 0.95 and t.step == 1:
		t.step = 2
		var from: Vector3 = t.to
		if t.long > 0.3: # back along its crack if somebody stands on the end of it, so you see who comes
			for who: Vector3 in arena.coop.standing().values() if arena.coop else [arena.player.position]:
				if flat(who, from) < 1.2:
					from = t.to.move_toward(t.at, 2.3)
		arena.dig(from + Vector3.UP * 0.1, 1.2)
		if leads():
			wakes(from)
	t.earth.on.position.y = -0.5 * smoothstep(3.4, 4.6, since)
	return since > 4.6

# It pulls you down by the leg, until you tear loose (C), hit it or shoot it.
func has_you(t: Dictionary, delta: float) -> void:
	var p = arena.player
	t.grip -= delta
	var torn: bool = p.dodging > 0
	if torn or t.grip <= 0 or p.suit or p.down or arena.over or p.fall.helpless():
		lets_loose(t)
		if torn:
			t.hand.twitch = 1.0
			p.shake = maxf(p.shake, 0.6)
			sound("wriggle_free")
			blood_at(t.hand.middle())
		return
	p.dragged = Vector3.DOWN * 0.4
	p.body.speed += Vector3(18 * sin(clock * 23), -210 * 0.4, -30 * 0.4) * delta
	p.neck.speed += Vector3(-170 * 0.44, 0, 34 * sin(clock * 17)) * delta
	p.shake = maxf(p.shake, 0.24)
	p.dodged = maxf(p.dodged, p.DODGE.again) # you can always tear loose, if you've got the breath for it
	if p.stamina < 0.1:
		p.stamina = 0.1

func blood_at(at: Vector3) -> void:
	for k in 2:
		var b = arena.burst(at, Color(["8a0a08", "5a0505"][k]), [26, 14][k], [0.05, 0.1][k])
		b.spread = 80
		b.slowest = 1.0
		b.fastest = 5.0
		b.life = 0.9

# One of those that would have come anyway climbs out here instead of from a grave. With as many on the floor as there can be, or
# nobody left to come, it's whoever is furthest away and out of your sight.
func wakes(at: Vector3) -> void:
	if arena.next or arena.over:
		return
	if arena.alive >= Arena.CROWD or arena.vigil: # nobody new comes to a floor you've come back to
		fetches(at)
		return
	if arena.to_spawn > 0:
		arena.to_spawn -= 1
	elif spare > 0:
		spare -= 1
	else:
		fetches(at)
		return
	var roll := randf()
	var kind := "runner" if arena.wave > 1 and roll < 0.25 else "spitter" if arena.wave > 3 and roll < 0.33 else "walker"
	var e = arena.make_enemy(kind)
	e.position = at
	arena.game.add_child(e)
	e.rotation.y = randf() * TAU
	arena.alive += 1
	if arena.coop:
		var there: Dictionary = arena.coop.standing()
		var prey: int = arena.coop.net.me
		for id: int in there:
			if there.has(prey) and there[id].distance_to(at) < there[prey].distance_to(at) or not there.has(prey):
				prey = id
		arena.coop.born(e, prey, arena.to_spawn)
	news.append([DONE, at, 2])

# As when one has lost you (LOST in enemy.gd): it goes under, and comes out here.
func fetches(at: Vector3) -> void:
	var best: Node3D = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.kind not in ["walker", "runner", "spitter", "host"] or not arena.is_ours(e) or e.rising > 0 or not e.calm() or e.health <= 0 or e.stake or e.frenzy > 0:
			continue
		var off: float = e.position.distance_to(arena.player.position)
		if off < 11 or best and off < best.position.distance_to(arena.player.position):
			continue
		if turned_away(e.position) < 0.9 and not arena.ray(arena.player.camera.global_position, e.position + Vector3.UP * 1.2, Arena.WORLD):
			continue # you'd see it go
		best = e
	if not best:
		return
	best.unseen = 0.0
	best.rising = best.RISE
	best.velocity = Vector3.ZERO
	best.position = at + Vector3.DOWN * best.DEPTH * best.size
	news.append([DONE, at, 2])

func do_steam(t: Dictionary, delta: float) -> bool:
	heave(t.earth, clampf(t.t / t.runs, 0, 1) * t.long, t.t, delta)
	var way: Vector3 = (t.to - t.at).normalized() if t.long > 0.1 else Vector3.RIGHT
	if t.t < WARNS.steam:
		if Engine.get_physics_frames() % 6 == 0: # it hisses out of the joints first
			var from: Vector3 = t.at + way * randf_range(0, minf(t.t / t.runs, 1) * t.long)
			var wisp = arena.burst(from + Vector3.UP * 0.1, Color("c8ccca"), 6, 0.1)
			wisp.direction = Vector3.UP
			wisp.spread = 20
			wisp.fastest = 3.5
			wisp.gravity = 0.3
			wisp.life = 0.7
			wisp.shrinks = true
		return false
	if t.step == 0:
		t.step = 1
		t.bite = 0.0
		var many_jets := clampi(ceili(t.long / 0.9), 1, 9)
		for k in many_jets:
			var jet := Vents.puff()
			jet.amount = 40
			jet.lifetime = 0.95
			jet.color = Color(1.0, 1.2, 1.35, 1.25)
			jet.initial_velocity_min = 3.0
			jet.initial_velocity_max = 5.5
			jet.scale_amount_max = 1.9
			jet.emission_box_extents = Vector3(absf(way.x), 0.1, absf(way.z)) * 0.8 + Vector3.ONE * 0.1
			jet.position = t.at.lerp(t.to, (k + 0.5) / many_jets) + Vector3.UP * 0.1
			add_child(jet)
			jet.emitting = true
			t.jets.append(jet)
		t.voice = arena.play_on("scaled_pipe", (t.at + t.to) / 2, 0.87)
		sound("blowoff", (t.at + t.to) / 2)
		arena.player.shake = maxf(arena.player.shake, clampf(0.7 - t.to.distance_to(arena.player.position) / 14, 0, 0.5))
	if t.t < WARNS.steam + LASTS.steam:
		t.bite -= delta
		if t.bite <= 0:
			t.bite = 0.35
			scald(t.at, t.to)
		if Engine.get_physics_frames() % 3 == 0:
			var hot = arena.burst(t.at.lerp(t.to, randf()) + Vector3.UP * 0.1, Color("dfe4e4").darkened(randf() * 0.25), 14, randf_range(0.1, 0.24))
			hot.direction = Vector3.UP
			hot.spread = 14
			hot.slowest = 3.0
			hot.fastest = 9.0
			hot.damping = 6.0
			hot.gravity = 1.0
			hot.life = 1.0
			hot.shrinks = true
		return false
	for jet: CPUParticles3D in t.jets:
		jet.emitting = false
	if t.step == 1:
		t.step = 2
		arena.hush(t.get("voice"))
	t.earth.on.position.y = -0.05 * (t.t - WARNS.steam - LASTS.steam)
	return t.t > WARNS.steam + LASTS.steam + 1.2

func scald(from: Vector3, to: Vector3) -> void:
	var p = arena.player
	var there := Geometry3D.get_closest_point_to_segment(p.position, from, to)
	if flat(p.position, there) < 0.75 and p.position.y - from.y < 1.9 and p.position.y > from.y - 0.5:
		hurt_you(7, there - p.basis.z * 0.3)
		arena.hud.eyes.splash(Vector2.DOWN, 0.15)
	for e in arena.near((from + to) / 2, from.distance_to(to) / 2 + 1):
		if arena.is_ours(e) and e.rising <= 0 and not e.boss and flat(e.position, Geometry3D.get_closest_point_to_segment(e.position, from, to)) < 0.75 and absf(e.position.y - from.y) < 1.5:
			unpaid(e.hurt.bind(int(9 * e.toughness(arena.wave))))

func do_roof(t: Dictionary, delta: float) -> bool:
	var s = arena.shell
	if not s:
		return true
	var hand: StoneHand = t.hand
	var up: Vector3 = t.at + Vector3.UP * (Arena.WALL_H - 0.1)
	if t.step == 0 and t.key not in s.covered: # it's down already
		t.spoiled = true
		return false
	if t.t < WARNS.roof:
		var share: float = t.t / WARNS.roof
		hand.out = 0.25 + 0.75 * smoothstep(0, 0.5, share)
		hand.close = 0.08 + 0.4 * share + 0.14 * sin(clock * 9)
		if Engine.get_physics_frames() % 3 == 0: # all of it trickles, so you see how much will come down
			var dust = arena.burst(up + Vector3(randf_range(-0.95, 0.95), 0, randf_range(-0.95, 0.95)), Color(s.look.stone).lightened(0.25), int(5 + 9 * share), 0.05 + 0.04 * share)
			dust.direction = Vector3.DOWN
			dust.spread = 10
			dust.slowest = 0.3
			dust.fastest = 2.5
			dust.life = 1.1
		if randf() < delta * (3 + 8 * share):
			sound("gravel_rain", up, randf_range(0.93, 1.24), -4 + 6 * share)
		return false
	if t.step == 0:
		t.step = 1
		if leads():
			s.drop(t.key, Vector3.DOWN) # friends are told by itself
			news.append([DONE, t.at, 0])
		hand.home.origin += Vector3.DOWN * 1.1 # it comes down after it
		hand.close = 0.9
		hand.twitch = 1.0
	if t.step == 1 and t.t > WARNS.roof + 0.4:
		t.step = 2
		var p = arena.player
		if absf(p.position.x - t.at.x) < FALLS_ON and absf(p.position.z - t.at.z) < FALLS_ON and p.position.y < t.at.y + 2.5 and p.dodging <= 0:
			hurt_you(20, t.at + Vector3.UP * 3, true)
		for e in arena.near(t.at, 1.5):
			if arena.is_ours(e) and e.rising <= 0 and not e.boss and not e.giant:
				unpaid(e.hurt.bind(int(45 * e.toughness(arena.wave))))
	if t.t > WARNS.roof + 0.55:
		hand.out = move_toward(hand.out, 0, delta * 1.6)
	return t.t > WARNS.roof + 1.4

# What's tallest around there: [how high, where its top is, what]. The walls and posts of the floor count, and so do you.
func tallest(at: Vector3) -> Array:
	var best := [-INF, at, null]
	var tries := func(top: Vector3, what: Variant) -> void:
		var far := flat(top, at)
		var high: float = top.y - far * 0.02
		if far < STRIKES and high > best[0]:
			best[0] = high
			best[1] = top
			best[2] = what
	var from: Vector2i = arena.cell_of(at)
	for x in range(-3, 4):
		for z in range(-3, 4):
			var c := from + Vector2i(x, z)
			if arena.map.get(c, " ") == "#":
				tries.call(arena.cell_center(c.x, c.y) + Vector3.UP * (at.y + Arena.WALL_H), c)
	for l in lamps:
		if is_instance_valid(l.light):
			tries.call(l.at + Vector3.UP * 0.2, l)
	if not arena.player.down:
		tries.call(arena.player.position + Vector3.UP * 1.85, arena.player)
	if arena.coop:
		for id: int in arena.coop.mates:
			if arena.coop.mates[id].stands() and arena.coop.mates[id].visible:
				tries.call(arena.coop.mates[id].global_position + Vector3.UP * 1.85, id)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.rising <= 0 and e.kind in PUPPETS: # and nothing that flies
			tries.call(e.position + Vector3.UP * (1.75 * e.size if not e.crawling else 0.6), e)
	return best

func do_sky(t: Dictionary, delta: float) -> bool:
	if t.t < WARNS.sky:
		var share: float = t.t / WARNS.sky
		if Engine.get_physics_frames() % 4 == 0: # the air crackles around whatever it would be
			t.top = tallest(t.at)
			var top: Vector3 = t.top[1]
			arena.player.smith.spark(top + Vector3(randfn(0, 0.2), randf_range(-0.6, 0.1), randfn(0, 0.2)), int(5 + 14 * share), 0.05 + 0.05 * share)
			var lines := []
			for k in 2: # it feels its way up from there
				crooked(lines, top, top + Vector3(randfn(0, 0.9), randf_range(0.6, 1.6 + 2.5 * share), randfn(0, 0.9)), 0.02 + 0.05 * share)
			var from := clock * 2.6 # and runs around the place it could still go to
			for k in 3:
				var a: Vector3 = t.at + Vector3.FORWARD.rotated(Vector3.UP, from + k * TAU / 3) * STRIKES + Vector3.UP * 0.12
				crooked(lines, a, t.at + Vector3.FORWARD.rotated(Vector3.UP, from + k * TAU / 3 + 0.5) * STRIKES + Vector3.UP * 0.12, 0.04 + 0.04 * share)
				arena.player.smith.spark(a, 3, 0.07)
			strokes(lines, 0.13)
			t.light.position = top + Vector3.UP * 0.3
			t.light.light_energy = (1.0 + 5.0 * share) * randf_range(0.4, 1.0)
			if t.top[2] is CharacterBody3D and t.top[2] == arena.player: # it's you: your hair stands up
				arena.player.shake = maxf(arena.player.shake, 0.12 + 0.35 * share)
		if randf() < delta * (4 + 10 * share):
			sound("streamer", t.at + Vector3.UP * 2, randf_range(0.73, 1.06) + share * 0.61, -5 + 6 * share)
		return false
	if t.step == 0 and leads():
		var top: Array = tallest(t.at)
		var who := -1
		if top[2] is int:
			who = top[2]
		elif top[2] is CharacterBody3D and top[2] == arena.player:
			who = arena.coop.net.me if arena.coop else 0
		tell(["strikes", t.id, top[1], who])
		strike(t, top[1], who == (arena.coop.net.me if arena.coop else 0))
	return t.t > WARNS.sky + 1.0

func strike(t: Dictionary, top: Vector3, you: bool) -> void:
	t.step = 1
	var was_apart: bool = arena.apart
	arena.apart = true
	for k in 3: # down from the clouds, more and more crooked the nearer it gets, and two that miss
		var end := top if k == 0 else top + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
		if k:
			end.y = t.at.y
		var from := end + Vector3(randf_range(-7, 7), 75, randf_range(-7, 7))
		var was := from
		var lines := []
		for i in 13:
			var next := from.lerp(end, 1 - pow(1 - (i + 1) / 13.0, 2.0))
			if i < 12:
				next += Vector3(randfn(0, 1), randfn(0, 0.3), randfn(0, 1)) * (0.35 + 0.05 * (next.y - end.y)) * (1 + k * 0.5)
			lines.append([was, next, [0.26, 0.09, 0.07][k]])
			if k == 0 and i > 6 and randf() < 0.6: # and side shoots
				crooked(lines, next, next + Vector3(randfn(0, 2), -randf_range(0.5, 2.5), randfn(0, 2)), 0.07)
			was = next
		strokes(lines, [0.26, 0.17, 0.3][k])
	t.light.light_energy = 16.0
	t.light.position = top + Vector3.UP * 0.5
	t.light.omni_range = 16.0
	var dims: Tween = t.light.create_tween()
	dims.tween_property(t.light, "light_energy", 0.0, 0.5)
	arena.splat(Vector3(top.x, t.at.y, top.z), Vector3.UP, 2.4, Arena.SOOT, 1.0)
	arena.player.smith.spark(top, 60, 0.09)
	arena.apart = was_apart
	arena.city.lightning()
	sound("ground_strike", top)
	arena.player.shake = maxf(arena.player.shake, clampf(1.6 - top.distance_to(arena.player.position) / 14, 0.3, 1.4))
	if you:
		hurt_you(30, top + arena.player.basis.z * 0.3, true)
	for l in lamps:
		if flat(l.at, top) < 0.6 and lit(l) and not l.dark: # it takes the lamp with it, for a while
			l.dark = true
			show_lamp(l, false)
			get_tree().create_timer(12.0, false).timeout.connect(relight.bind(l))
	if leads():
		news.append([DONE, top, 3])
	for e in arena.near(Vector3(top.x, t.at.y, top.z), 2.4): # the dead can't die of it. They burn, and they're furious
		if not e.boss and e.rising <= 0 and e.health > 0 and not e.giant:
			arena.player.smith.light(e, WILD, 0)
			if arena.is_ours(e) and e.kind in PUPPETS:
				if not e.parts:
					e.stagger((e.position - top) * Vector3(1, 0, 1), 6)
				e.excite(1.0)
				wild.append([e, WILD + 2.0])

func calm_down(delta: float) -> void:
	for w in wild.duplicate():
		w[1] -= delta
		if not is_instance_valid(w[0]) or w[0].health <= 0 or w[1] <= 0:
			if is_instance_valid(w[0]) and w[0].health > 0 and arena.is_ours(w[0]):
				w[0].excite(0.0)
			wild.erase(w)

# What the tower does to its own dead is worth nothing, or a friend who likes you would clear the floor for you.
func unpaid(what: Callable) -> void:
	var was := [arena.cash, arena.score, arena.best]
	what.call()
	arena.cash = was[0]
	arena.score = was[1]
	arena.best = was[2]

# --- The hand over the edge ---

# It waits behind the parapet with its fingers over it, stands up, and comes down flat. Then it goes back the way it came.
func do_slap(t: Dictionary, delta: float) -> bool:
	var hand: StoneHand = t.hand
	var size: float = hand.scale.x
	var lands: float = WARNS.slap
	var raises: float = lands - 0.72
	var drops: float = lands - 0.2
	if t.t < raises:
		hand.out = smoothstep(0, 0.45, t.t)
		hand.close = 0.5 + 0.1 * sin(clock * 6)
		hand.spread = 0.7
		if randf() < delta * 26: # it crumbles where it holds on
			var grit = arena.burst(t.at + t.way.cross(Vector3.UP) * randf_range(-0.4, 0.4) * size + Vector3.UP * 1.2, Color("77776c"), 8, randf_range(0.06, 0.14))
			grit.direction = t.way + Vector3.UP * 0.5
			grit.spread = 50
			grit.fastest = 3.0
			grit.life = 1.0
	elif t.t < drops:
		var u: float = (t.t - raises) / (drops - raises)
		if t.step == 0 and not t.has("stood"):
			t.stood = true
			sound("tower_swing", hand.middle())
		hand.home = t.waits.interpolate_with(t.stands, smoothstep(0, 0.75, u))
		hand.close = lerpf(0.5, 0.02, smoothstep(0, 0.6, u))
		hand.spread = 1.0
	elif t.t < lands:
		var u: float = pow((t.t - drops) / (lands - drops), 2.0)
		hand.home = t.stands.interpolate_with(t.lies, u)
	elif t.step == 0:
		t.step = 1
		hand.home = t.lies
		hand.twitch = 1.0
		comes_down(t, size)
	elif t.t < lands + 0.9:
		hand.home = t.lies
		hand.close = 0.06 + 0.22 * smoothstep(0.3, 0.9, t.t - lands)
	else: # its fingers scrape back over the floor
		var u: float = (t.t - lands - 0.9) / 1.3
		var back: float = smoothstep(0, 1, u) * flat(t.at, t.to) * 0.75
		hand.home = t.lies.translated(-t.way * back + Vector3.UP * 0.5 * size * smoothstep(0.1, 0.9, u)).interpolate_with(t.waits, smoothstep(0.55, 1.0, u))
		hand.close = 0.3 + 0.2 * u
		if u < 0.6 and Engine.get_physics_frames() % 3 == 0:
			var tip: Vector3 = t.to - t.way * back
			var grit = arena.burst(tip + t.way.cross(Vector3.UP) * randf_range(-0.4, 0.4) * size + Vector3.UP * 0.1, Color("77776c"), 10, 0.09)
			grit.direction = -t.way + Vector3.UP * 0.6
			grit.fastest = 5.0
			grit.life = 0.8
		if t.step == 1:
			t.step = 2
			sound("finger_grooves", t.to)
		if u > 1:
			hand.out = move_toward(hand.out, 0, delta * 2.4)
			return hand.out <= 0
	if is_instance_valid(t.shade): # dark where it's going to be, and growing
		var there := smoothstep(0, 0.85, t.t / lands)
		t.shade.scale = Vector3.ONE * maxf(size * there, 0.01)
		t.shade.visible = t.t < lands
	return false

func comes_down(t: Dictionary, size: float) -> void:
	var wide := 0.46 * size
	var side: Vector3 = t.way.cross(Vector3.UP)
	var long := flat(t.at, t.to)
	var from: Vector3 = t.to - t.way * minf(long, LONG * size)
	var middle := from.lerp(t.to, 0.55)
	var p = arena.player
	sound("flat_palm", middle)
	sound("slab_return", middle)
	p.shake = maxf(p.shake, clampf(1.7 - middle.distance_to(p.position) / 16, 0.2, 1.5))
	Wreck.cracks(arena, middle, 0.8 * size, 12)
	for k in 26: # everything flies out from under it
		var at: Vector3 = from.lerp(t.to, randf()) + side * wide * [-1.0, 1.0][k % 2] + Vector3.UP * 0.1
		var dust = arena.burst(at, Color(["8a8272", "5b564c", "3e3a34"].pick_random()), 12, randf_range(0.08, 0.26))
		dust.direction = (at - middle).normalized() + Vector3.UP * 0.35
		dust.spread = 30
		dust.slowest = 2.0
		dust.fastest = 11.0
		dust.damping = 5.0
		dust.life = 1.3
	if leads():
		for i in int(long / 0.8) + 1:
			for x: float in [-0.7, 0.0, 0.7]:
				arena.smash(arena.cell_of(from + t.way * i * 0.8 + side * wide * x), t.way + Vector3.UP) # friends are told by itself
		news.append([DONE, middle, 4])
	var under := func(at: Vector3, more := 0.0) -> bool:
		var off := (at - from) * Vector3(1, 0, 1)
		return absf(off.dot(side)) < wide + more and off.dot(t.way) > -0.3 and off.dot(t.way) < from.distance_to(t.to) + 0.3 + more and absf(at.y - t.at.y) < 1.6
	if under.call(p.position, 0.25) and p.dodging <= 0:
		var off: float = (p.position - from).dot(side)
		var way: Vector3 = side * (signf(off) if absf(off) > 0.05 else 1.0)
		if not p.suit and not p.fall.helpless(): # out from under it, or you'd see it from the inside
			var goes: float = wide + 0.55 - absf(off)
			var hit: Dictionary = arena.ray(p.position + Vector3.UP, p.position + Vector3.UP + way * (goes + 0.5), Arena.WORLD | Arena.FENCE)
			p.position += way * (goes if not hit else maxf(p.position.distance_to(hit.position - Vector3.UP) - 0.5, 0))
		hurt_you(22, p.position - way * 1.5, true)
		arena.hud.eyes.splash(Vector2.DOWN, 0.3)
	for e in arena.near(middle, long):
		if arena.is_ours(e) and e.rising <= 0 and not e.boss and not e.giant and under.call(e.position):
			unpaid(e.blasted.bind(middle + Vector3.UP * 0.2, int(120 * e.toughness(arena.wave))) if e.has_method("blasted") else e.hurt.bind(int(120 * e.toughness(arena.wave))))

# --- The claw ---

# A chain runs out over you, and it hangs there, opens, and drops, in the way the finger went. The dark on the floor says where.
func do_claw(t: Dictionary, delta: float) -> bool:
	var hand: StoneHand = t.hand
	var p = arena.player
	if t.t < WARNS.claw:
		var u: float = t.t / WARNS.claw
		var falls := pow(clampf((t.t - WARNS.claw + CLAW.drops) / CLAW.drops, 0, 1), 1.6)
		var sways := 0.16 * sin(clock * 3.4) * (1 - falls)
		hand.out = 1 - pow(1 - clampf(u / 0.55, 0, 1), 2.0)
		hand.home = StoneHand.pose(t.start.lerp(t.low, falls) + t.way * sways * 2, Vector3.DOWN + t.way * (sways + 0.5 * falls * (1 - falls)), t.way)
		hand.close = 0.7 - 0.7 * smoothstep(0.5, 0.75, u)
		t.shade.scale = Vector3.ONE * maxf(CLAW.size * 1.5 * smoothstep(0, 0.8, u), 0.01)
		if falls > 0 and not t.has("stood"):
			t.stood = true
			sound("tower_swing", hand.middle(), 1.2)
			sound("chain_out", hand.middle(), 1.2, 4)
		return false
	if t.step == 0:
		t.step = 1
		t.free = t.t
		t.shade.hide()
		claws(t)
	if t.has("grip"):
		lifts_you(t, delta)
		t.free = t.t
		if t.has("grip"):
			return false
	var m: Variant = t.get("mate") # a friend of yours it has, on their own machine
	if m != null and is_instance_valid(m) and t.t - WARNS.claw < CLAW.holds + 0.3 and (t.t - WARNS.claw < 0.6 or m.global_position.y > t.to.y + 0.25):
		has_there(hand, m.global_position, m.global_basis.z * -1.0)
		t.free = t.t
		return false
	var since: float = t.t - t.free
	hand.home = hand.home.interpolate_with(StoneHand.pose(hand.home.origin, Vector3.DOWN, t.way), 1 - exp(-delta * 6))
	hand.close = 0.85 * smoothstep(0, 0.16, since) if not t.has("had") else 0.1
	hand.out = 1 - smoothstep(0.45, 1.5, since)
	if since > 0.45 and not t.has("up"):
		t.up = true
		sound("chain_out", hand.middle(), 0.7, 2)
	return since > 1.5

# It's down.
func claws(t: Dictionary) -> void:
	var p = arena.player
	sound("iron_land", t.to, 1.25, -4)
	sound("ankle_vise", t.to + Vector3.UP)
	p.shake = maxf(p.shake, clampf(1.3 - t.to.distance_to(p.position) / 14, 0, 1.0))
	for k in 3:
		var bits = arena.burst(t.to + Vector3.UP * 0.1, [Color("ffd070"), Color("8a8272"), Color("ffb040")][k], [24, 16, 14][k], [0.045, 0.16, 0.03][k])
		bits.shine = [3.5, 0.0, 3.5][k]
		bits.direction = Vector3.UP * 0.5 + t.way * 0.4
		bits.spread = 85
		bits.fastest = [10.0, 5.0, 13.0][k]
		bits.life = 0.8
	if leads():
		news.append([DONE, t.to, 4])
	if flat(p.position, t.to) < GRABS and absf(p.position.y - t.to.y) < 0.6 and p.dodging <= 0 and p.safe <= 0 and not p.down and p.holds.can_you(p.Holds.HURT) and p.holds.take("leg", Leg.new(self, t)):
		t.grip = CLAW.holds
		t.had = true
		p.reloading = 0
		hurt_you(12, t.to + p.basis.z)
		blood_at(p.position + Vector3.UP * 1.2 - p.basis.z * 0.4)
		p.neck.speed += Vector3(2.4, 0, 1.2)
		sound("cloth_grab", null, 0.7, 5)
	for id: int in arena.coop.mates if arena.coop else {}:
		var m: Node3D = arena.coop.mates[id]
		if m.stands() and m.visible and flat(m.global_position, t.to) < GRABS:
			t.mate = m
			t.had = true
	for e in arena.near(t.to, 1.35):
		if arena.is_ours(e) and e.rising <= 0 and not e.boss and not e.giant and absf(e.position.y - t.to.y) < 1.5:
			unpaid(e.hurt.bind(int(60 * e.toughness(arena.wave))))
			if e.health > 0:
				e.stagger(((e.position - t.to) * Vector3(1, 0, 1)).normalized(), 7)

# In front of you, with its fingers round your collar, so you see what has you.
func has_there(hand: StoneHand, at: Vector3, ahead: Vector3) -> void:
	hand.out = 1.0
	hand.close = 0.62 + 0.04 * sin(clock * 11)
	hand.spread = 0.5
	hand.home = StoneHand.pose(at + ahead * 0.98 + Vector3.UP * (1.42 + LONG * CLAW.size * 0.8), Vector3.DOWN - ahead * 0.3, -ahead)

# Up, with your legs kicking, until you tear loose, somebody shoots it, or it has had enough of you.
func lifts_you(t: Dictionary, delta: float) -> void:
	var p = arena.player
	t.grip -= delta
	var torn: bool = Input.is_action_just_pressed("dodge") or p.dodging > 0
	if torn or t.grip <= 0 or p.suit or p.down or arena.over or p.fall.helpless():
		lets_loose(t)
		if torn:
			t.hand.twitch = 1.0
			sound("wriggle_free")
			blood_at(t.hand.middle())
		return
	var on: float = CLAW.holds - t.grip
	var to: Vector3 = t.to + Vector3.UP * CLAW.lifts * smoothstep(0.12, 0.7, on) + (t.way * sin(on * 3.1) + t.way.cross(Vector3.UP) * cos(on * 2.3) * 0.4) * 0.35
	p.dragged = ((to - p.position) * 8).limit_length(5.0) + Vector3.UP * 0.001
	p.neck.speed += Vector3(-60 * sin(clock * 9), 0, 80 * sin(clock * 6.1)) * delta
	p.body.speed += Vector3(20 * sin(clock * 8), 14 * sin(clock * 13), 0) * delta
	p.shake = maxf(p.shake, 0.2)
	has_there(t.hand, p.position, (-p.camera.global_basis.z * Vector3(1, 0, 1)).normalized())

# --- The dark ---

# Every lamp dies, the furthest first. Then there's nothing, and nobody makes a sound. Fire a shot and it's over at once.
func do_dark(t: Dictionary, delta: float) -> bool:
	var p = arena.player
	if arena.city.kaboom.sweeping() or arena.over:
		return true
	var out := func(share: float) -> void:
		if not p.leech:
			arena.city.dim = share
	if t.t < WARNS.dark:
		var u: float = t.t / WARNS.dark
		for i: int in t.order.size():
			var o: Array = t.order[i]
			if not o[1] and u > float(i + 1) / (t.order.size() + 1):
				o[1] = true
				o[0].dark = true
				show_lamp(o[0], false)
				if flat(o[0].at, p.position) < 22:
					sound("black_glass", o[0].at, 1.28 - u * 0.61, 5 * u - 2)
					arena.burst(o[0].at, Color("fff0c0"), 12)
		out.call(lerpf(1.0, 0.45, u * u))
		return false
	if t.step == 0:
		t.step = 1
		arena.lights_out = true
		sound("total_dark")
		for e in get_tree().get_nodes_in_group("enemies"):
			if arena.is_ours(e):
				e.hark(LASTS.dark)
	var since: float = t.t - WARNS.dark
	if t.step < 3:
		if p.flash_time > 0 and since > 0.25: # you see them for as long as that lasts
			t.step = maxi(t.step, 2)
			since = LASTS.dark
			t.t = WARNS.dark + since
		out.call(0.012)
		if t.step == 1 and since > 0.8:
			t.step = 2
			nearer()
		if since < LASTS.dark:
			return false
		t.step = 3
		arena.lights_out = false
		sound("surge_back")
		p.shake = maxf(p.shake, 0.4)
		if arena.near(p.position, 14).size() > 0:
			sound("closer")
		for o: Array in t.order:
			relight(o[0])
	var u := clampf((since - LASTS.dark) / 0.5, 0, 1)
	out.call(lerpf(0.5, 1.0, u) * (1.0 if u >= 1 or fmod(since, 0.13) < 0.08 else 0.35))
	return u >= 1

# Nobody saw it. They stand where they'd have been in a few steps, look at you, and none is close enough to touch you.
func nearer() -> void:
	var people: Array = arena.coop.standing().values() if arena.coop else [arena.player.position]
	if not people:
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		if not arena.is_ours(e) or e.kind not in PUPPETS or e.rising > 0 or e.parts or e.health <= 0 or e.frozen > 0 or e.stake or e.crawling:
			continue
		people.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(e.position) < b.distance_to(e.position))
		var way: Array = arena.path(e.position, people[0])
		var to: Vector3 = e.position
		for k in range(1, mini(way.size(), 7)):
			var next: Vector3 = arena.cell_center(way[k].x, way[k].y) + Vector3.UP * e.position.y
			if arena.shell and arena.shell.doors.has(way[k]) and arena.shell.doors[way[k]].shut or people.any(func(at: Vector3) -> bool: return at.distance_to(next) < NEARER) or get_tree().get_nodes_in_group("enemies").any(func(o: Node3D) -> bool: return o != e and flat(o.position, next) < 0.9):
				break
			to = next
		e.position = to
		var off: Vector3 = people[0] - to
		e.rotation.y = atan2(-off.x, -off.z)

# A crooked line in so many pieces, for `strokes`: more and more so in the middle.
func crooked(into: Array, from: Vector3, to: Vector3, wide: float, many := 3) -> void:
	var was := from
	for i in many:
		var next := from.lerp(to, (i + 1.0) / many)
		if i < many - 1:
			next += Vector3(randfn(0, 1), randfn(0, 0.6), randfn(0, 1)) * from.distance_to(to) * 0.13
		into.append([was, next, wide])
		was = next

# Lines of light, all of them drawn as one: each of its own took too long when lightning strikes.
func strokes(all: Array, time: float) -> void:
	var it := MultiMeshInstance3D.new()
	it.multimesh = MultiMesh.new()
	it.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	it.multimesh.mesh = Arena.box_mesh(Vector3.ONE)
	it.multimesh.instance_count = all.size()
	for i in all.size():
		var way: Vector3 = all[i][1] - all[i][0]
		var side := way.cross(Vector3.UP if absf(way.normalized().y) < 0.98 else Vector3.RIGHT).normalized()
		it.multimesh.set_instance_transform(i, Transform3D(Basis(side * all[i][2], way, side.cross(way).normalized() * all[i][2]), all[i][0] + way / 2))
	it.material_override = Arena.glow(Color("c4e8ff"), 3)
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	it.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4)
	add_child(it)
	var life := it.create_tween()
	life.tween_callback(it.queue_free).set_delay(time)

# Every machine makes these by itself.
func sound(what: String, at: Variant = null, pitch := 1.0, louder := 0.0) -> void:
	quietly(arena.play.bind(what, at, pitch, louder))

# What every machine shows by itself, and friends needn't be told.
func quietly(what: Callable) -> void:
	var was: bool = arena.quiet
	arena.quiet = true
	what.call()
	arena.quiet = was

# --- On strings ---

# A finger is on one of them, and wants it there. The first time it costs something.
func pull(e: Node3D, to: Vector3) -> void:
	for t in touches.duplicate():
		if t.what == "hold" and t.tag == e.tag:
			if t.t >= LASTS.hold: # it had let go of this one. So once more
				if blood >= COSTS.hold and not t.spoiled:
					end(t)
					touches.erase(t)
				continue
			t.to = to
			if clock - t.get("told", -1.0) > 0.22:
				t.told = clock
				tell(["pull", e.tag, to])
			return
	if touches.any(func(t: Dictionary) -> bool: return t.what == "hold" and not t.spoiled and t.t < LASTS.hold):
		return # one at a time
	if e.kind not in PUPPETS or e.rising > 0 or e.parts or e.frozen > 0 or e.stake or e.dying > 0:
		news.append([NO, e.position, 1])
	elif ask("hold", e.position, to):
		var t := touches[-1]
		t.tag = e.tag
		t.who = e
		t.health = e.health
		tell(["pull", e.tag, to])

func do_hold(t: Dictionary, delta: float) -> bool:
	var e = t.get("who")
	if not is_instance_valid(e) or e.health <= 0 or e.is_queued_for_deletion() or e.parts:
		if t.t < 0.5 and not t.has("who"): # which one it is comes in a moment
			return false
		snap_strings(t)
		return true
	if t.step == 0:
		t.step = 1
		t.lines = strings(e)
		if arena.crane:
			var hand := grow(t, 1.1)
			hand.close = 0.3
			hand.spread = 0.6
		elif not arena.shell: # a giant's, from over the edge
			var hand := grow(t, 1.9)
			hand.close = 0.3
			hand.spread = 0.6
			hand.stretch(beyond(e.position))
			t.giant = true
		elif arena.shell.is_covered(e.position):
			var hand := grow(t, 0.92)
			hand.close = 0.3
			hand.spread = 0.6
		sound("taut", e.position + Vector3.UP * 2, 0.7, 3)
		sound(Arena.Sfx.Foley.CALLS.get(e.kind, "groan"), e.position + Vector3.UP, e.throat * 1.25, 3)
	if t.get("health", e.health) - e.health >= 12 and t.t < LASTS.hold: # cut loose
		t.t = LASTS.hold + WILD
		snap_strings(t)
		if leads():
			news.append([SPOILED, e.position, 99])
	if t.t < LASTS.hold:
		steer(e, t.to, t)
		follow(t, e, delta)
		return false
	if t.step == 1:
		t.step = 2
		snap_strings(t)
	if arena.is_ours(e) and t.t < LASTS.hold + WILD:
		e.lost = 0.0
		e.excite(1.0)
		return false
	if arena.is_ours(e):
		e.excite(0.0)
	return true

func lets_go(t: Dictionary) -> void:
	t.t = maxf(t.t, LASTS.hold)
	if leads():
		tell(["drops", t.id])

# Whoever moves it makes it go there, around walls. Close to one of you it knows what to do by itself.
func steer(e: Node3D, to: Vector3, t: Dictionary) -> void:
	if not arena.is_ours(e):
		return
	e.excite(0.75)
	var near_you: bool = flat(to, arena.player.position) < 1.6
	if near_you or flat(to, e.position) < 0.5:
		e.lost = 0.0 if near_you else 0.2
		if not near_you:
			e.harks = maxf(e.harks, 0.2) # it stands there, and waits
		return
	t.look = t.get("look", 0.0) - 1 / 60.0
	if t.look <= 0:
		t.look = 0.25
		var way: Array = arena.path(e.position, to)
		t.next = arena.cell_center(way[1].x, way[1].y) if way.size() > 2 else to
	e.harks = 0.0
	e.lost = 0.3
	e.stray = ((t.get("next", to) - e.position) * Vector3(1, 0, 1)).normalized()

# Four of them, from its hands, its head and its back.
func strings(e: Node3D) -> MultiMeshInstance3D:
	var on := MultiMeshInstance3D.new()
	on.multimesh = MultiMesh.new()
	on.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	on.multimesh.mesh = Arena.box_mesh(Vector3.ONE)
	on.multimesh.instance_count = 4
	on.material_override = Arena.glow(Color("ff3a20"), 1.6)
	on.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4)
	add_child(on)
	follow({lines = on, hand = null, t = 0.0}, e, 0.0)
	return on

func follow(t: Dictionary, e: Node3D, delta: float) -> void:
	var over: Vector3 = Vector3(e.position.x, e.ground + 16, e.position.z) # out of the night, where there's no ceiling
	if t.hand:
		var hand: StoneHand = t.hand
		var under: bool = t.has("giant") or arena.crane != null or arena.shell and arena.shell.is_covered(e.position)
		t.under = move_toward(t.get("under", float(under)), float(under), delta * 4)
		var hangs := Vector3(e.position.x, e.ground + (6.6 if t.has("giant") else 4.05), e.position.z)
		hangs = hand.home.origin.lerp(hangs, 1 - exp(-delta * 7)) if t.has("hung") else hangs
		hand.from_there(hangs, Vector3.DOWN, e.basis.z, 5.0 if t.has("giant") else CLAW.high if arena.crane else 1.8)
		t.hung = true
		hand.out = smoothstep(0, WARNS.hold, t.t) * t.under
		hand.twitch = maxf(hand.twitch, 0.3)
		over = over.lerp(hangs + Vector3.DOWN * 1.05 * hand.scale.x, t.under)
	for k in 2: # its arms go up with them
		var i := 3 + k * 2
		if arena.is_ours(e) and not e.armless(i) and not e.crawling:
			e.turn(i, 2.3 + 0.35 * sin(clock * 6 + k * 2.4), 0, (k * 2 - 1) * (0.55 + 0.2 * sin(clock * 4.1 + k)), 0.7)
			e.turn(e.lower_of(i), 0.35 + 0.3 * sin(clock * 7 + k), 0, 0, 0.6)
	for k in 4:
		var i: int = [8, 10, 1, 0][k]
		if e.pieces.size() <= i or e.pieces[i].has("gone"):
			t.lines.multimesh.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			continue
		var from: Vector3 = e.pieces[i].mesh.global_position
		var to := over + Vector3([-0.25, 0.25, 0.0, 0.05][k], 0, [0.05, 0.05, -0.1, 0.2][k])
		var way := to - from
		var side := way.cross(Vector3.RIGHT).normalized() * 0.014
		t.lines.multimesh.set_instance_transform(k, Transform3D(Basis(side, way, side.cross(way).normalized() * 0.014), from + way / 2))

# Outside, below the nearest edge.
func beyond(at: Vector3) -> Vector3:
	var best := at + Vector3.RIGHT * 20
	var far := INF
	for c: Vector2i in arena.map:
		if arena.map[c] == " ":
			continue
		for w in Floors.WAYS:
			if arena.map.get(c + w, " ") == " ":
				var there: Vector3 = arena.cell_center(c.x, c.y) + Vector3(w.x, 0, w.y) * 3.0
				if flat(there, at) < far:
					far = flat(there, at)
					best = there
	return Vector3(best.x, Arena.floor_y(arena.wave) - 8, best.z)

func snap_strings(t: Dictionary) -> void:
	if t.get("lines") and is_instance_valid(t.lines):
		t.lines.queue_free()
		t.lines = null
		var e = t.get("who")
		if is_instance_valid(e):
			sound("cable_snap", e.position + Vector3.UP * 2, 1.2)
	if t.hand and is_instance_valid(t.hand) and not t.spoiled:
		t.hand.queue_free()
		t.hand = null

func cut(t: Dictionary) -> void:
	snap_strings(t)
	var e = t.get("who")
	if is_instance_valid(e) and e.health > 0 and arena.is_ours(e):
		e.excite(0.0)
		e.lost = 0.0
		if t.spoiled: # it drops on its face
			e.stagger(Vector3(randfn(0, 1), 0, randfn(0, 1)).normalized(), 5)

func do_knock(t: Dictionary, _delta: float) -> bool:
	var much: float = t.much # the first after a while is loud and close, the next ones less and less
	if is_instance_valid(t.get("who")): # one of them jerks, as if somebody had pulled at it
		if t.step == 0:
			t.step = 1
			var e = t.who
			if e.health > 0 and not e.parts:
				e.trunk.speed += Vector3(randfn(0, 5), randfn(0, 7), randfn(0, 6))
				if arena.is_ours(e):
					e.hark(0.7)
				sound(Arena.Sfx.Foley.CALLS.get(e.kind, "groan"), e.position + Vector3.UP * 1.5, e.throat * 1.4, 6 * much)
		return t.t > 0.7
	if not t.wall: # somebody walks there, towards you, and there's nobody
		if t.t > 0.1 + t.step * 0.52:
			t.step += 1
			var to: Vector3 = (arena.player.position - t.at) * Vector3(1, 0, 1)
			var foot: Vector3 = t.at + to.limit_length(1).normalized() * minf(t.step * lerpf(0.7, 1.1, much), maxf(to.length() - 1.4, 0) * lerpf(0.5, 1.0, much))
			sound("drag" if t.step % 2 else "shuffle", foot, 0.72, -6 + 15 * much)
			var dust = arena.burst(foot + Vector3.UP * 0.05, Color("6f685b"), 8, 0.05)
			dust.direction = Vector3.UP
			dust.fastest = 1.6
			footprint(foot, to.normalized(), t.step % 2)
		return t.step >= 6
	var due: float = [0.05, 0.38, 0.62, 1.3][t.step]
	if t.t > due:
		t.step += 1
		if t.step > 3:
			return true
		var at: Vector3 = t.wall[0]
		sound("knocking" if t.step < 3 else "batter", at, [0.8, 0.86, 0.7][t.step - 1], [1, 2, 5][t.step - 1] - 9 + 13 * much)
		var dust = arena.burst(at + Vector3(randfn(0, 0.2), randfn(0, 0.3), randfn(0, 0.2)), Color("6f685b"), int(6 + 20 * much), 0.06)
		dust.direction = t.wall[1]
		dust.spread = 60
		dust.fastest = 3.5
		dust.life = 1.0
		arena.player.shake = maxf(arena.player.shake, clampf(0.1 + 0.4 * much - at.distance_to(arena.player.position) / 20, 0, 0.35))
	return false

# A bare foot, wet, and nobody in it. They don't use the places blood has (`splat`), or drumming on a phone would wipe the floor.
func footprint(at: Vector3, way: Vector3, left: bool) -> void:
	if not prints:
		prints = MultiMesh.new()
		prints.transform_format = MultiMesh.TRANSFORM_3D
		prints.mesh = Arena.box_mesh(Vector3.ONE)
		prints.instance_count = PRINTS * 7
		prints.visible_instance_count = 0
		var on := MultiMeshInstance3D.new()
		on.name = "prints"
		on.multimesh = prints
		on.material_override = Arena.matte(Color("120c0a"))
		on.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		on.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4)
		add_child(on)
	if way == Vector3.ZERO or on_floor(at) == Vector3.INF:
		return
	var side := way.cross(Vector3.UP) * (-1.0 if left else 1.0) # away from the other foot
	var i := (printed % PRINTS) * 7
	printed += 1
	var parts := [[-0.08, 0.0, 0.1, 0.11], [0.05, 0.02, 0.12, 0.13]] # heel and ball: how far forwards, how far out, how wide, how long
	for k in 5:
		parts.append([0.15 + 0.035 * (1 - absf(k - 1) * 0.5), -0.05 + k * 0.03, 0.024, 0.035])
	for k in 7:
		var b: Array = parts[k]
		prints.set_instance_transform(i + k, Transform3D(Basis(side, Vector3.UP, side.cross(Vector3.UP)).scaled_local(Vector3(b[2], 0.012, b[3]) * 1.15), at + side * (0.13 + b[1] * 1.15) + way * b[0] * 1.15 + Vector3.UP * 0.01))
	prints.visible_instance_count = mini(printed, PRINTS) * 7

# --- Earth ---

# Clods along a line, that lie in the floor until it has got to them. steel: a seam in a floor of a rig instead.
func crack(from: Vector3, to: Vector3, steel: bool) -> Dictionary:
	var on := MultiMeshInstance3D.new()
	on.multimesh = MultiMesh.new()
	on.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	on.multimesh.use_colors = true
	on.multimesh.mesh = Arena.box_mesh(Vector3.ONE)
	on.material_override = Arena.coat
	on.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4)
	var way := (to - from).normalized() if from.distance_to(to) > 0.1 else Vector3.RIGHT
	var side := way.cross(Vector3.UP)
	var long := maxf(from.distance_to(to), 0.4)
	var look := Floors.theme(arena.tower_seed, maxi(arena.wave, 1))
	var colors := ["3a2818", "261a10", look.ground, look.stone] if not steel else ["15181a", "2a2e32", "3c4146", "0c0d0e"]
	var clods := []
	var wander := 0.0
	for i in int(long / (0.075 if not steel else 0.11)) + (22 if not steel else 0):
		var end := i >= int(long / 0.075) and not steel # a heap where it breaks through
		var there := randf_range(-0.7, 0.7) if end else float(i) / (long / (0.075 if not steel else 0.11)) * long
		wander = clampf(wander + randfn(0, 0.09), -0.3, 0.3) if not steel else 0.0
		var off := randfn(0, 0.34 if end else 0.13) + wander if not steel else randf_range(-0.09, 0.09)
		var size := Vector3(randf_range(0.12, 0.42), randf_range(0.1, 0.32), randf_range(0.12, 0.4)) * (1.25 if end else 1.0) if not steel else Vector3(0.13, 0.035, 0.1)
		clods.append({far = long + there * 0.1 if end else there, at = (to if end else from) + way * there + side * off, size = size, turn = Basis.from_euler(Vector3(randfn(0, 0.5), randf() * TAU, randfn(0, 0.5)) if not steel else Vector3(randfn(0, 0.12), atan2(-way.z, way.x), 0)), high = randf_range(0.2, 1.0) * (1.4 if end else 1.0), up = -1.0, color = Color(colors.pick_random()).lightened(randf() * 0.12)})
	on.multimesh.instance_count = clods.size()
	for i in clods.size():
		on.multimesh.set_instance_color(i, clods[i].color)
		on.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), clods[i].at))
	add_child(on)
	var lit := MultiMeshInstance3D.new() # and what runs in its hand runs down there too
	lit.multimesh = MultiMesh.new()
	lit.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	lit.multimesh.mesh = on.multimesh.mesh
	lit.material_override = Arena.glow(StoneHand.VEINS if not steel else Color("ff9a50"), 2.2)
	lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lit.custom_aabb = on.custom_aabb
	var veins := []
	var was := Vector3.ZERO
	for i in ceili(long / 0.3) + 1:
		var next := side * randf_range(-0.16, 0.16) * float(not steel) + way * minf(i * 0.3, long)
		if i:
			veins.append([(i - 1) * 0.3, Transform3D(Basis.looking_at(next - was).scaled_local(Vector3(randf_range(0.04, 0.1) if not steel else 0.05, 0.05, was.distance_to(next) + 0.05)), from + (was + next) / 2 + Vector3.UP * 0.03)])
		was = next
	lit.multimesh.instance_count = veins.size()
	for i in veins.size():
		lit.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), from))
	on.add_child(lit)
	return {on = on, clods = clods, steel = steel, lit = lit.multimesh, veins = veins}

# far: how much of it has broken open.
func heave(earth: Dictionary, far: float, _time: float, delta: float) -> void:
	var copies: MultiMesh = earth.on.multimesh
	for i: int in earth.veins.size():
		if earth.veins[i][0] >= 0 and earth.veins[i][0] <= far:
			earth.lit.set_instance_transform(i, earth.veins[i][1])
			earth.veins[i][0] = -1.0
	for i: int in earth.clods.size():
		var c: Dictionary = earth.clods[i]
		if c.far > far or c.up >= 0.6:
			continue
		if c.up < 0:
			c.up = 0.0
		c.up = minf(c.up + delta, 0.6)
		var u: float = c.up / 0.6
		var hop: float = sin(minf(u * 1.35, 1) * PI) * 0.45 * c.high * float(not earth.steel) # it jumps, and settles crooked
		var stays: float = c.size.y * (0.32 if not earth.steel else 0.45)
		copies.set_instance_transform(i, Transform3D((c.turn as Basis).rotated(Vector3.UP, u * c.high).scaled_local(c.size * minf(u * 5, 1)), c.at + Vector3.UP * (stays + hop)))

func rumble(t: Dictionary, delta: float) -> void:
	var front: Vector3 = t.at.lerp(t.to, minf(t.t / t.runs, 1))
	if randf() < delta * 22:
		var b = arena.burst(front + Vector3.UP * 0.1, Color("3a2a1a"), 10, [0.05, 0.1].pick_random())
		b.direction = Vector3.UP
		b.spread = 45
		b.slowest = 1
		b.fastest = 4.5
		b.life = 0.8
		b.smallest = 0.4
	arena.player.shake = maxf(arena.player.shake, clampf(0.45 - front.distance_to(arena.player.position) / 16, 0, 0.35))
	if fmod(t.t, 0.3) < delta:
		sound("fault_run", front, randf_range(0.84, 1.29))

# --- Lamps ---

# Which there are on this floor. Whatever it was doing on the last one is over.
func look_about() -> void:
	var now: int = arena.level.get_instance_id()
	if now != level:
		for t in touches:
			end(t)
		touches.clear()
		lamps.clear()
		spare = EXTRA + arena.wave / 4
		settled = 0.0
		blood = maxf(blood, FULL * 0.5)
		if prints:
			prints.visible_instance_count = 0
		printed = 0
	level = now
	if not lamps:
		find_lamps()

# Only adds to them. Those it knows stay as they are: one that lightning has put out looks like no lamp at all.
func find_lamps() -> bool:
	var before := lamps.size()
	for l in lamps_on(view() if not hangs() else {node = arena.level, n = arena.wave, shell = arena.shell}):
		if not lamps.any(func(o: Dictionary) -> bool: return o.light == l.light):
			lamps.append(l)
	return lamps.size() != before

func lamps_on(v: Dictionary) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	if v.shell:
		for l: Dictionary in v.shell.lamps:
			all.append({at = v.shell.to_global(l.at) + Vector3.UP * (l.on.position.y), out = Vector3.UP, light = l.light, on = l.on, off = l.off, energy = 2.1, of = l, dark = false, touched = false})
		return all
	var shines: Material = Arena.glow(Color(Floors.theme(arena.tower_seed, v.n).lamp), 2.6)
	var glows: Array = v.node.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and n.material_override == shines)
	for light: OmniLight3D in v.node.get_children().filter(func(n: Node) -> bool: return n is OmniLight3D and not n.get_script()): # those with one have a will of their own (memory.gd)
		glows.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.distance_squared_to(light.position) < b.position.distance_squared_to(light.position))
		if glows and glows[0].position.distance_to(light.position) < 2.6:
			var out: Vector3 = (glows[0].position - light.position) * Vector3(1, 0, 1)
			all.append({at = glows[0].global_position, out = out.normalized() if out.length() > 0.1 else Vector3.RIGHT, light = light, on = glows[0], off = null, energy = light.light_energy, of = null, dark = false, touched = false})
	return all

# Whether there's light in it, as far as the tower can help it: not when the power is out (goals.gd) or it has been shot down.
func lit(l: Dictionary) -> bool:
	return is_instance_valid(l.light) and is_instance_valid(l.on) and not arena.rush.held.has(l.light) and (not l.of or l.of.mood != "dead" and not l.of.get("cut", false))

func holds(light: OmniLight3D) -> bool:
	return lamps.any(func(l: Dictionary) -> bool: return l.touched and l.light == light)

func show_lamp(l: Dictionary, on: bool, much := 1.0) -> void:
	if not is_instance_valid(l.light) or not is_instance_valid(l.on):
		return
	l.touched = true
	l.light.light_energy = l.energy * much if on else 0.0
	if l.of:
		l.of.gripped = true # shell.gd leaves it alone meanwhile
		l.on.visible = on
		l.off.visible = not on
	else:
		l.on.material_override = Arena.glow(Color(Floors.theme(arena.tower_seed, maxi(arena.wave, 1)).lamp), 2.6) if on else arena.slate

# It lets go of one. Whatever else keeps it dark goes on doing that.
func relight(l: Dictionary) -> void:
	if not l.touched:
		return
	l.dark = false
	l.touched = false
	if l.of:
		l.of.gripped = false
	if not is_instance_valid(l.light) or not is_instance_valid(l.on) or l.of and l.of.mood == "dead":
		return
	var burns: bool = (not l.of or not l.of.get("cut", false)) and not arena.rush.is_out(l.light)
	show_lamp(l, burns)
	l.touched = false
	if l.of:
		l.of.gripped = false

# --- The building breathes ---

# All light goes up and down with it, dust falls when it breathes out, and doors that stand open move. Deeper the more it could do.
func breathe(delta: float) -> void:
	var deep := 0.5 + 0.5 * blood / FULL if leads() else 0.8
	breath += delta * 1.15
	var air := sin(breath)
	stirs = maxf(stirs - delta, 0)
	if stirs > 0:
		air = [-4.0, -2.0, 1.0, 5.0].pick_random()
	settled += delta
	if settled < 12 and fmod(settled, 1.0) < delta and not touches:
		if find_lamps():
			told_floor = -1
	for l in lamps:
		if not l.dark and lit(l) and not (l.of and l.of.mood != "on") and not l.touched:
			l.light.light_energy = l.energy * maxf(1 + 0.2 * deep * air, 0.05)
	breathed += delta
	if breathed > TAU / 1.15:
		breathed = 0.0
		sound("inhale" if randf() < 0.5 else "strain", arena.player.position + Vector3(randfn(0, 4), 5, randfn(0, 4)), 0.55, -14 + 5 * deep)
		if arena.shell:
			for d: Dictionary in arena.shell.doors.values():
				if not d.shut and not d.broken:
					d.speed += 1.6 * signf(d.angle) * -1
			for k in 5:
				var from: Vector3 = arena.player.position + Vector3(randfn(0, 4), 0, randfn(0, 4))
				if arena.shell.is_covered(from):
					var dust = arena.burst(Vector3(from.x, arena.shell.top() - 0.05, from.z), Color(arena.shell.look.stone).lightened(0.2), 6, 0.04)
					dust.direction = Vector3.DOWN
					dust.life = 1.4
					dust.fastest = 1.0
	# And the windows of the tower under you.
	var was := blink
	blink = maxf(blink - delta, 0)
	if was > 0:
		var on: float = 0.24 if blink <= 0 else [0.0, 0.97][int(blink * 9) % 2]
		var copies: MultiMesh = arena.city.shaft.multimesh
		for i in copies.instance_count:
			copies.set_instance_custom_data(i, Color(0.37, 0.05, on, 9999))

# --- What the phone sees ---

# All of the floor as it is now: walls, crates, doors, lamps, graves, and what stands there.
func floor_plan() -> String:
	look_about()
	var v := view()
	var all: Rect2i = v.area
	var look := Floors.theme(arena.tower_seed, v.n)
	var rows := []
	var bare := []
	for y in range(all.position.y, all.end.y):
		var row := ""
		for x in range(all.position.x, all.end.x):
			row += v.map.get(Vector2i(x, y), " ")
		rows.append(row)
	if v.shell:
		for at: Vector2i in v.map:
			if v.map[at] not in " #" and at not in v.shell.covered:
				bare.append([at.x, at.y])
	told_crates.clear()
	for at: Vector2i in v.map:
		if v.map[at] == "c":
			told_crates[at] = true
	told_roof = v.shell.covered.size() if v.shell else 0
	var things := []
	for s: Node3D in get_tree().get_nodes_in_group("shops"):
		if s.get_parent() == v.node:
			things.append([s.kind, roundi(s.global_position.x * 100), roundi(s.global_position.z * 100)])
	for p: Node3D in get_tree().get_nodes_in_group("pickups"):
		if p.get_parent() == v.node:
			things.append(["medkit", roundi(p.global_position.x * 100), roundi(p.global_position.z * 100)])
	if v.goal:
		for s: Vector3 in v.goal.spots:
			things.append([v.goal.kind, roundi(s.x * 100), roundi(s.z * 100)])
	var steps: Rect2i = Arena.stairs_of(v.n).cells
	var burning := lamps if not hangs() else lamps_on(v)
	return JSON.stringify({id = floor_id(), floor = v.n, theme = look.name, inside = v.shell != null, rig = v.rig != null, crane = v.node.get_node_or_null("crane") != null, x = all.position.x, y = all.position.y, rows = rows, bare = bare,
		lamps = burning.map(func(l: Dictionary) -> Array: return [roundi(l.at.x * 100), roundi(l.at.z * 100), roundi((l.at.y - Arena.floor_y(v.n)) * 100)]), lamp = look.lamp, ground = look.ground, stone = look.stone,
		doors = v.shell.doors.keys().map(func(c: Vector2i) -> Array: return [c.x, c.y, int(absf(v.shell.doors[c].along.x) > 0.5)]) if v.shell else [],
		decks = v.rig.rig.decks.keys().filter(func(d: Vector3i) -> bool: return d.y == 1).map(func(d: Vector3i) -> Array: return [d.x, d.z]) if v.rig else [],
		things = things, stairs = [steps.position.x, steps.position.y, steps.size.x, steps.size.y], name = name_now, me = arena.coop.net.me if arena.coop else 0,
		trap = [DEEDS.find(trap.what), roundi(trap.at.x * 100), roundi(trap.at.z * 100), roundi(trap.to.x * 100), roundi(trap.to.z * 100)] if trap and trap.id == v.node.get_instance_id() else null})

func handle_of(e: Node3D) -> int:
	var id := e.get_instance_id()
	if not handles.has(id):
		while by_handle.has(next_handle):
			next_handle = (next_handle + 1) % 250
		handles[id] = next_handle
		by_handle[next_handle] = id
	places[id] = e.position
	return handles[id]

# Some 300 bytes, four times a second: everybody's place, what's dark, which doors are how, and what has happened.
func picture() -> PackedByteArray:
	var them := get_tree().get_nodes_in_group("enemies")
	var ids := {}
	for e: Node3D in them:
		ids[e.get_instance_id()] = true
	for id: int in handles.keys():
		if not ids.has(id):
			news.append([DIED, places[id], 0])
			by_handle.erase(handles[id])
			handles.erase(id)
			places.erase(id)
	if hangs() and not was_next:
		news.append([CLEARED, Vector3.ZERO, 0])
	was_next = hangs()
	if arena.over and not was_over:
		Phone.us.eaten += 1
		news.append([FELL, arena.player.position, 0])
	was_over = arena.over
	var v := view()
	for c: Vector2i in told_crates.keys():
		if v.map.get(c) != "c":
			told_crates.erase(c)
			news.append([OPEN, arena.cell_center(c.x, c.y), 0])
	if v.shell and v.shell.covered.size() != told_roof:
		told_roof = v.shell.covered.size()
		told_floor = -1 # it gets all of it again
	var out := PackedByteArray([Phone.PICTURE, int(get_tree().paused) | int(arena.over) << 1 | int(hangs()) << 2 | int(arena.wave == 0) << 3 | int(blind > 0) << 4 | int(spare <= 0 and arena.still_to_come() <= 0) << 5 | int(jokes > 0) << 6 | int(not trap.is_empty()) << 7,
		roundi(blood * 40), clampi(roundi(lerpf(1.25, 0.42, arena.hud.dread) * 100), 0, 255), Phone.us.takes & 255, Phone.us.eaten & 255])
	var place := func(at: Vector3) -> void:
		var i := out.size()
		out.resize(i + 4)
		out.encode_s16(i, clampi(roundi(at.x * 100), -32000, 32000))
		out.encode_s16(i + 2, clampi(roundi(at.z * 100), -32000, 32000))
	var turned := func(y: float) -> void: out.append(posmod(roundi(y / TAU * 256), 256))
	var you = arena.player
	var hearts := [[arena.coop.net.me if arena.coop else 0, you.position, you.rotation.y, float(you.health) / you.max_health, you.down or arena.over]]
	if arena.coop:
		for id: int in arena.coop.mates:
			var m: Node3D = arena.coop.mates[id]
			if m.visible:
				var back: Vector3 = m.parts[-1].global_basis.z # of their head
				hearts.append([id, m.global_position, atan2(back.x, back.z), m.health, m.down])
	out.append(hearts.size())
	for h: Array in hearts:
		out.append(h[0] | int(h[4]) << 4)
		place.call(h[1])
		turned.call(h[2])
		out.append(clampi(roundi(h[3] * 255), 0, 255))
	them.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.distance_squared_to(you.position) < b.position.distance_squared_to(you.position))
	them = them.slice(0, SHOW)
	out.append(them.size())
	for e: Node3D in them:
		var held := touches.any(func(t: Dictionary) -> bool: return t.what == "hold" and t.get("who") == e and t.step == 1)
		out.append(handle_of(e))
		out.append(maxi(KINDS.find(e.kind), 0) | int(e.crawling) << 4 | int(e.rising > 0) << 5 | int(held) << 6 | int(e.frenzy > 0) << 7)
		place.call(e.position)
		turned.call(e.rotation.y)
	var off := 0 # and which of them it's holding
	var mine := 0
	for i in mini(lamps.size(), 32) if not hangs() else 0:
		off |= int(lamps[i].dark or not lit(lamps[i])) << i
		mine |= int(lamps[i].dark) << i
	var i := out.size()
	out.resize(i + 8)
	out.encode_u32(i, off)
	out.encode_u32(i + 4, mine)
	var doors: Array = v.shell.doors.values() if v.shell else []
	out.append(mini(doors.size(), 255))
	for d: Dictionary in doors.slice(0, 255):
		out.append(3 if d.broken else 4 if d.get("held", 0.0) > 0 else 0 if d.shut else 1 if d.goal > 0 else 2)
	news = news.slice(-24)
	out.append(news.size())
	for n in news:
		out.append(n[0])
		place.call(n[1])
		out.append(clampi(n[2], 0, 255))
	news.clear()
	return out

# --- For friends ---

# What the one who invited it says, and what we say to them. It comes from somebody else's computer.
func hear(from: int, v: Array) -> void:
	var Coop = arena.Coop
	if v.is_empty() or not v[0] is String:
		return
	var rest := v.slice(1)
	if v[0] == "struck": # anybody can shoot it
		if Coop.fits(rest, [TYPE_INT]):
			for t in touches:
				if t.id == rest[0] and t.hand and not t.spoiled:
					struck(t.hand, t.hand.middle(), true)
		return
	if v[0] == "ouch":
		if leads() and here and Coop.fits(rest, [TYPE_INT]) and arena.coop.mates.has(from):
			bites(arena.coop.mates[from].global_position, clampi(rest[0], 1, 100))
		return
	if v[0] == "jumped":
		if leads() and here and arena.coop.mates.has(from) and clock - leapt.get(from, -9.0) > 3:
			leapt[from] = clock
			frightened(arena.coop.mates[from].global_position)
		return
	if v[0] == "here" and leads(): # there's only one
		if here and Phone.us and Phone.us.held and arena.coop.net.me < from:
			tell(["here", name_now]) # and that's mine
			return
		if Phone.us:
			Phone.hang_up(true)
		if here:
			leaves()
	elif here and leads() or v[0] == "here" and here and whose < from and whose in arena.coop.net.here: # two others have one each. That's over in a moment
		return
	arena.quiet = true
	match v[0]:
		"here":
			if Coop.fits(rest, [TYPE_INT]):
				whose = from
				comes(rest[0])
		"gone":
			if here and from == whose:
				leaves()
		"laughs":
			if here and from == whose and clock - laughed > 3:
				laughs()
		"overhead":
			if here and from == whose and Coop.fits(rest, [TYPE_VECTOR3, TYPE_BOOL]):
				noises = noises.filter(func(at: float) -> bool: return clock - at < TIRES)
				noises.append(clock)
				above(rest[0], rest[1])
		"starts":
			if from == whose and here and Coop.fits(rest, [TYPE_INT, TYPE_STRING, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_VECTOR2I]) and rest[1] in DEEDS and touches.size() < 24 and rest[2].distance_to(rest[3]) < 300 and (rest[1] not in ["rise", "steam", "slap", "claw"] or rest[2].distance_to(rest[3]) <= LONGEST + 1) and (rest[1] != "claw" or arena.crane) and (rest[1] != "slap" or rest[2].distance_to(rest[3]) > 1):
				begin(rest[0], rest[1], rest[2], rest[3], rest[4])
		"pull":
			if from == whose and Coop.fits(rest, [TYPE_INT, TYPE_VECTOR3]):
				for t in touches:
					if t.what == "hold" and (not t.has("tag") or t.tag == rest[0]) and arena.coop.roll.has(rest[0]):
						t.tag = rest[0]
						t.who = arena.coop.roll[rest[0]]
						t.to = rest[1]
						if not t.has("health"):
							t.health = t.who.health
		"drops":
			if from == whose and Coop.fits(rest, [TYPE_INT]):
				for t in touches:
					if t.id == rest[0]:
						t.t = maxf(t.t, LASTS.get(t.what, 0.0))
		"strikes":
			if from == whose and Coop.fits(rest, [TYPE_INT, TYPE_VECTOR3, TYPE_INT]):
				for t in touches:
					if t.id == rest[0] and t.what == "sky" and t.step == 0:
						strike(t, rest[1], rest[2] == arena.coop.net.me)
	arena.quiet = false

# --- For the console and the tests: what a finger would do, near you and for free ---

func try_out(what: String) -> bool:
	if not here and leads(): # or friends wouldn't see any of it for the first seconds
		tell(["here", name_now])
	here = true
	blood = FULL
	blind = 0.0
	noises.clear()
	look_about()
	var p = arena.player
	var ahead: Vector3 = p.position - p.basis.z * 5
	match what:
		"lamp", "door":
			var best := Vector2i.MAX
			var far := 30.0
			for i in lamps.size():
				var off: Vector3 = lamps[i].at - p.position
				var d: float = off.length() + 12.0 * float((off * Vector3(1, 0, 1)).normalized().dot(-p.basis.z) < 0.4)
				if what == "lamp" and d < far and lit(lamps[i]):
					far = d
					best = Vector2i(i, 0)
			for c: Vector2i in arena.shell.doors if arena.shell and what == "door" else {}:
				var off: Vector3 = arena.shell.doors[c].node.global_position - p.position
				var d: float = off.length() + 12.0 * float((off * Vector3(1, 0, 1)).normalized().dot(-p.basis.z) < 0.4)
				if d < far and not arena.shell.doors[c].broken:
					far = d
					best = c
			return best != Vector2i.MAX and ask(what, p.position, p.position, best)
		"rise", "steam", "claw":
			return ask("steam" if arena.rig else "rise", ahead - p.basis.z * 4 + p.basis.x * 2.5, ahead + p.basis.z * 1.2)
		"roof", "sky":
			return ask("roof" if arena.shell and arena.shell.is_covered(ahead) else "sky", ahead)
		"hold":
			for e in arena.near(p.position, 25):
				if e.kind in PUPPETS and e.rising <= 0 and not e.parts:
					pull(e, p.position - p.basis.z * 4 + p.basis.x * 5)
					return touches.any(func(t: Dictionary) -> bool: return t.what == "hold")
		"slap":
			if arena.shell or arena.rig:
				return false
			var best: Array = []
			for w: Vector2i in Floors.WAYS: # from whichever side it can reach you
				var out := Vector3(w.x, 0, w.y)
				var from: Vector3 = p.position
				while on_floor(from) != Vector3.INF:
					from += out
				var land := lands_on(from, p.position - p.basis.z * 1.8)
				if land and (not best or flat(land[1], p.position) < flat(best[1], p.position)):
					best = [from, p.position - p.basis.z * 1.8]
			return best != [] and ask("slap", best[0], best[1])
		"dark":
			return ask("dark", p.position)
		"knock":
			var hit: Dictionary = arena.ray(p.position + Vector3.UP * 1.5, p.position + Vector3.UP * 1.5 - p.basis.z * 30, Arena.WORLD)
			return not hit.is_empty() and ask("knock", hit.position, hit.position, arena.cell_of(hit.position - p.basis.z * 0.5))
	return false
