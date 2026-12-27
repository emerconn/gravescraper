extends RefCounted
# What may be written on your view right now: one paper tag and one arrow, and a second arrow only for a friend who's down. Fifteen
# things once each drew their own, on top of each other and on the very key you had to press.
#
# Something new that has something to say is one line in TAGS or ARROWS, with how much it matters, and a function here named after it:
#   tag_chain() -> Array: ["[F] what F does", [lines under it]], or [] and there's nothing to say
#   arrow_chain() -> Array: [what it says, where, its colour, how near you have to be not to need it], or []
# The first line that has something to say gets the place. If it only explains something, it's a line in TEACHES too: then everybody
# sees it that often in all their games, that long at most, and never again, whether they've done it or not.
# hud.gd draws them, and tells `takes` what else is on the view. Nothing here ever lies on that, or on the crosshair.

const Holds := preload("res://game/holds.gd")

const NOW := 0 # it has hold of you, or is about to kill you
const HAND := 1 # what F, V or Space would do right now
const WAY := 2 # where this floor wants you to go
const NICE := 3 # nice to know, when nothing else is going on
const TAGS := {
	held = NOW, # by whatever has you
	risk = NOW, # with your next shot you'd go over the edge
	holding = HAND, # what you have in your left hand
	take = HAND, # what F would take hold of
	shove = HAND, # somebody stands with his back to an edge
	door = HAND, # the tower holds it shut
	throat = HAND,
	over = HAND, # the edge
	boot = HAND, # what crawls at your feet
	belt = NICE, # your axe is in there
	arm = NICE, # a brute's, that you could put on. Not in a fight: you can't shoot meanwhile, and any blow stops it
	chain = NICE, # of the crane
	climbers = NICE, # somebody hangs on the wall under you
	bell = NICE,
	kick = NICE, # the gravity gun
}
const ARROWS := {
	out = NOW, # the tower comes down
	goal = WAY,
	chain = WAY,
	gun = WAY, # yours, in the machine
	prize = WAY,
	stairs = WAY,
	press = NICE,
	limb = NICE, # a brute's arm you could put on
	staff = NICE, # a dead necromancer's
	gather = NICE,
	bell = NICE,
}
# What explains something: how many times you see it, and for how many seconds at most.
const TEACHES := {
	"Grab the enemy by the throat": [4, 1.8],
	"Punch through, and grab the enemy": [3, 3.0],
	"Tip the enemy over the edge": [4, 3.0],
	"Kick the enemy off": [3, 3.0],
	"Squeeze the enemy": [3, 3.0],
	"Right click puts your gun under the chin": [3, 4.0],
	"Let go of the enemy": [2, 3.0],
	"Throw it, before it bursts": [4, 3.0],
	"Beat enemies with this arm": [8, 4.0],
	"Shove the enemy over the edge": [5, 2.5],
	"One more push": [4, 2.5],
	"RUN AT IT, OR SHOOT THE HAND": [4, 5.0],
	"Over the edge, and hang there by one hand": [4, 4.0],
	"Look over the edge: something hangs there": [4, 6.0],
	"Shoot this chain, and the corner drops": [4, 6.0],
	"Stamp on it": [4, 2.5],
	"Kick it away": [4, 2.5],
	"Kick yourself off it": [4, 3.0],
	"Throw your friend": [5, 3.0],
	"Shove your hand into the brute's": [12, 8.0],
	# What you have in your left hand says so until you've really used it (the user didn't understand the axe and the arm), which is what
	# their own scripts ask. This only keeps it from standing there for ever, for somebody who never will.
	"Cut enemies in half": [30, 12.0],
	"Punch enemies with the big fist": [30, 12.0],
	"Keep it down: jump, and slam the floor": [20, 10.0],
	"Slap enemies with it": [20, 10.0],
	"Keep it down: into your belt": [10, 8.0],
	"Keep it down: take your axe out": [10, 8.0],
	"Keep it down: pull your hand out": [10, 8.0],
	"Keep it down: drop it": [6, 6.0],
	"Put this one on instead": [4, 4.0],
	"SHOVE YOUR HAND IN": [4, 6.0],
	"THE LIMBS GATHER": [6, 7.0],
	"A BELL": [4, 12.0],
}
const READ := 0.7 # seconds it has to be there to count
const RESTS := 6.0 # and until it may come back
const SURE := 0.18 # seconds something that explains has to be true before it says so. In a fight much is, for a moment
const LINGERS := 0.22 # and a tag stays that long after it's over, or it would flicker
const CLOSE := 5.0 # metres: with one of them so near you only want to know what matters now,
const IN_TIDE := 9.0 # and with one of a tide there
const CALMS := 1.2 # seconds after that
const EDGE := 14.0 # nothing is nearer to the edge of the screen, in its units,
const LOW := 30.0 # and a tag is so far over the lower one
const CROSS := Vector2(54, 50) # around the crosshair
const GAP := 6.0 # between two of them
const WINGS := Vector2(150, 215) # an arrow to something behind you stays that far away from the sides and the bottom

var hud: CanvasLayer
var arena: Node3D
var me: CharacterBody3D
var kind := "" # of the tag that's there,
var said := "" # what it says,
var lines: Array = [] # and under it
var up := 0.0 # seconds it has been there
var ended := 0.0 # and since it stopped being true
var way := "" # the arrow that's there,
var way_said := ""
var goes := [] # and all about it
var way_up := 0.0
var friend: Node3D # and the one that's down
var pressed := 0.0 # seconds until you have time to read again
var area := Rect2() # where the tag is
var fixed := false # it has had its place
var there := {} # what's on the view, and where: what's painted on the sheet
var moving := {} # and what moves with the view
var read := {} # seconds of each that explains something, until it counts
var rests := {} # and until when it's away
var waits := {} # how long each has been true
var clock := 0.0

func _init(on: CanvasLayer) -> void:
	hud = on

# --- What's said ---

# Some 30 times a second, before the display is painted.
func step(delta: float) -> void:
	clock += delta
	up += delta
	way_up += delta
	pressed = CALMS if crowded() else pressed - delta
	var most := NOW if has_you() else HAND if is_busy() else NICE
	settle(first(TAGS, "tag_", most, delta), delta)
	var leads := arrow_most()
	var next: Array = first(ARROWS, "arrow_", leads, delta) if leads >= 0 else []
	if not next or next[0] != way:
		if way in ARROWS:
			forget(way_said)
		way = next[0] if next else ""
		way_up = 0.0
		way_said = next[1][0] if next else ""
	goes = next[1] if next else []
	count(way_said, way_up, delta)
	friend = down() if leads >= 0 else null

# How much an arrow has to matter to be there. -1: none may be.
func arrow_most() -> int:
	if has_you() or loud() or me.last.how or me.ledge.out_there() or arena.debt.phase or arena.lights_out:
		return -1
	return NOW if pressed > 0 else WAY if is_busy() or me.suit else NICE

# Whether this is no time to read: somebody's near, a tide is here or about to come, or it's quiet for some other reason.
func is_busy() -> bool:
	return pressed > 0 or arena.rush.mood in ["breath", "feint", "tide", "bell"] or arena.debt.phase != "" or arena.lights_out or has_you()

# Whether anything has hold of you, and not you of it. In the iron coffin you still have to know where to go.
func has_you() -> bool:
	return me.holds.now().any(func(what: String) -> bool: return Holds.ALL[what].rank >= Holds.STRONG and what != "suit")

func crowded() -> bool:
	var far := IN_TIDE if arena.rush.mood in ["tide", "bell"] else CLOSE
	return arena.near(me.position, far).any(func(e: Node3D) -> bool: return e.health > 0 and e.rising <= 0 and not e.clutch)

# What's written across the view in big letters by hud.gd, and leaves no room for a tag.
func loud() -> String:
	if me.stab.how:
		return "stab"
	if me.leech:
		return "leech"
	if me.reach.how in ["bitten", "tug"]:
		return "tear"
	return "friends" if arena.coop and arena.coop.words() and (me.down or not tag_held()) else ""

# The first of these that has something to say: [which, what it said].
func first(all: Dictionary, prefix: String, most: int, delta := 0.0) -> Array:
	if prefix == "tag_" and loud() or prefix == "tag_" and me.suit:
		return []
	for it: String in all:
		if all[it] > most:
			break
		var says: Array = call(prefix + it)
		if says and may(says[0], delta, all[it]):
			return [it, says]
	return []

# Whether it may still be said, if it only explains something.
func may(text: String, delta: float, rank: int) -> bool:
	var what := plain(text)
	if rank == NOW or what not in TEACHES:
		return true
	if what == plain(said) or what == way_said:
		return (up if what == plain(said) else way_up) < TEACHES[what][1]
	if clock < rests.get(what, 0.0) or hud.learnt("saw " + what) >= TEACHES[what][0]:
		return false
	if waits.get(what, [0, -9.0])[1] < clock - 0.2: # it wasn't true a moment ago
		waits[what] = [clock, clock]
	waits[what][1] = clock
	return clock - waits[what][0] >= SURE or delta == 0

# Without its key.
func plain(text: String) -> String:
	return text.substr(text.find("] ") + 2) if text.begins_with("[") else text

func settle(it: Array, delta: float) -> void:
	if not it:
		ended += delta
		if said and (ended > LINGERS or loud() or me.suit):
			forget(plain(said))
			said = ""
			kind = ""
		return
	ended = 0.0
	var text: String = it[1][0]
	if text != said:
		if said:
			forget(plain(said))
		else:
			hud.asked_for = 0.0 # it's held up to you
		said = text
		up = 0.0
		fixed = false
	if kind != it[0] or lines != it[1][1]:
		fixed = false
	kind = it[0]
	lines = it[1][1]
	count(plain(said), up, delta)

func count(what: String, seconds: float, delta: float) -> void:
	if what not in TEACHES or seconds < delta:
		return
	var before: float = read.get(what, 0.0)
	read[what] = before + delta
	if before < READ and read[what] >= READ:
		hud.learn.call("saw " + what)

func forget(what: String) -> void:
	if what in TEACHES:
		rests[what] = clock + RESTS
		if read.get(what, 0.0) >= READ:
			read[what] = 0.0

# --- The tags ---

func tag_held() -> Array: return me.holds.said(true)
func tag_holding() -> Array: return me.holds.said(false)
func tag_belt() -> Array: return line(me.axe.waits()) if me.axe else []
func tag_risk() -> Array: return line(me.flight.risk())
func tag_over() -> Array: return line(me.edge.offers())
func tag_kick() -> Array: return line(me.flight.tag())
func tag_shove() -> Array: return line(arena.Enemy.Brink.prompt(me))
func tag_door() -> Array: return line(arena.haunt.prompt()) if arena.haunt else []
func tag_chain() -> Array: return line(arena.crane.prompt()) if arena.crane else []
func tag_climbers() -> Array: return line(arena.debt.prompt()) if not has_you() else []
func tag_boot() -> Array: return line(arena.rest.prompt())
func tag_bell() -> Array: return line(arena.rush.bell.prompt(), arena.rush.bell.details()) if arena.rush.bell else []

func line(text: String, under: Array = []) -> Array:
	return [text, under] if text else []

func tag_take() -> Array:
	return me.grabs.said() if me.grabs.what not in ["throat", "arm"] else []

func tag_arm() -> Array:
	return me.grabs.said() if me.grabs.what == "arm" else []

# Only while there's time to try it, and never across somebody you have to shoot.
func tag_throat() -> Array:
	if me.grabs.what != "throat" or is_instance_valid(arena.boss) or arena.near(me.position, 3.0).size() > 2 or arena.carriers.worn.any(func(g: RefCounted) -> bool: return g.what == "bomb" and is_instance_valid(g.e) and g.e.position.distance_to(me.position) < 9):
		return []
	return me.grabs.said()

# --- The arrows ---

func arrow_out() -> Array:
	return pointed(arena.collapse.next_place(), hud.AMBER) if arena.collapse else []

func arrow_goal() -> Array:
	return pointed(arena.goal.next_place(), hud.AMBER) if arena.goal else []

func arrow_chain() -> Array:
	return pointed(arena.crane.next_place(), hud.AMBER) if arena.crane and not arena.goal else []

func pointed(to: Variant, color: Color) -> Array:
	return at_least([to[1], to[0], color, to[2]]) if to else []

# Not if you're there already: then the next one may say something.
func at_least(it: Array) -> Array:
	return it if it[1].distance_to(me.position) >= it[3] else []

func machine() -> Node3D:
	return arena.press_stand()

func arrow_gun() -> Array:
	var m := machine()
	return at_least(["YOUR GUN", m.global_position + Vector3.UP * 2.6, purple(m), 7.0]) if m and m.press.at >= 0 and m.press.whose < 0 else []

func arrow_press() -> Array: # when it's any use to you
	var m := machine()
	return [] if arena.goal and not arena.goal.done else at_least(["PACK-A-PUNCH", m.global_position + Vector3.UP * 2.6, purple(m), 7.0]) if m and m.press.at < 0 and arena.cash >= m.price() and not m.blocked() else []

func purple(m: Node3D) -> Color:
	return Color(m.COLORS.pap).lerp(Color.WHITE, 0.25)

func arrow_prize() -> Array:
	var prize: Variant = arena.carriers.prize
	return at_least([arena.Guns.ALL[prize.weapon].name, prize.global_position + Vector3.UP * 1.7, prize.color.lerp(Color.WHITE, 0.3), 4.0]) if is_instance_valid(prize) and prize.lying else []

func arrow_stairs() -> Array: # closer than that it would cover their signs
	return at_least(["STAIRS", arena.stairs_foot(), hud.AMBER, 16.0 if arena.coffins else 4.0]) if arena.next else []

func arrow_limb() -> Array: # nobody knows that you can, until they have
	var limb: Variant = me.graft.points_out()
	return at_least(["SHOVE YOUR HAND IN", limb.global_position + Vector3.UP * 0.5, hud.BONE, 2.3]) if limb else []

func arrow_staff() -> Array: # until the player has had one
	var one: Node3D = me.grabs.closest(me.grabs.Staff.lying(me), 25.0, -1.0) if hud.learnt("staff") < 1 else null
	return at_least(["TAKE THE STAFF", one.global_position + Vector3.UP * 0.7, Color("8aff7a"), 2.3]) if one else []

func arrow_gather() -> Array:
	return pointed(arena.rest.next_place(), Color("8aff7a")) if not arena.collapse else []

func arrow_bell() -> Array:
	var bell: Node3D = arena.rush.bell
	return at_least(["A BELL", bell.middle() + Vector3.UP * 0.5, hud.AMBER, 5.0]) if bell and bell.wants_you() else []

# The nearest friend who's down.
func down() -> Node3D:
	var best: Node3D
	for id: int in arena.coop.mates if arena.coop else {}:
		var m: Node3D = arena.coop.mates[id]
		if m.down and m.global_position.distance_to(me.position) > 2.5 and (not best or m.global_position.distance_to(me.position) < best.global_position.distance_to(me.position)):
			best = m
	return best

# --- Where it stands ---

# hud.gd, whenever it paints something. moves: with the view, so it's painted every frame.
func takes(what: String, where: Rect2, moves := false) -> void:
	(moving if moves else there)[what] = where

func screen() -> Rect2:
	return Rect2(Vector2.ZERO, hud.slate.size)

# Everything that's on the view, by name.
func all() -> Dictionary:
	var found := there.merged(moving)
	found.cross = cross()
	for what: String in found.keys():
		if not found[what].has_area():
			found.erase(what)
	return found

func cross() -> Rect2:
	return Rect2(screen().get_center() - CROSS, CROSS * 2) if not hud.bare else Rect2()

# As low as it goes and in the middle, and beside whatever is there. While you hang from an edge or lie on the floor it's on the right,
# out of the way of your hand, a friend's face, and whoever has your boot. It stays where it is as long as it can.
func place(size: Vector2) -> Rect2:
	var full := screen()
	var aside: bool = me.edge.how or me.edge.helping or me.last.lies()
	var others := all()
	for own: String in ["tag", "arrow", "friend", "earned", "banner"]:
		others.erase(own)
	if fixed and area.size.is_equal_approx(size) and not others.values().any(area.intersects):
		return area
	var best := INF
	for row in 15:
		for k in 15:
			var off: float = (k + 1) / 2 * 28 * (1 if k % 2 else -1)
			var at := Vector2(full.size.x / 2 - size.x / 2 + off, full.size.y - LOW - size.y - row * 16)
			if aside:
				at = Vector2(full.size.x - size.x - 40 - (k + 1) / 2 * 28, full.size.y * 0.46 - 36 + (row + 1) / 2 * 16 * (1 if row % 2 else -1))
			var here := Rect2(at, size)
			var cost := absf(off) + row * 11.0
			if cost >= best or not full.grow(-EDGE).encloses(here) and k:
				continue
			for other: Rect2 in others.values():
				cost += here.grow(GAP).intersection(other).get_area() * 10
			if cost < best:
				best = cost
				area = here
	fixed = true
	return area

# Where an arrow to that goes, so big: over it if it's in view, and to the edge if not. It gives way to everything else that's there. Nothing: there's no
# room, and it waits.
func point(goal: Vector3, size: Rect2) -> Variant:
	var full := screen()
	var camera: Camera3D = me.camera
	var middle := full.size / 2
	var seen := camera.to_local(goal)
	var at := middle + Vector2(seen.x, -seen.y) / maxf(-seen.z, 0.01) * middle.y / tan(deg_to_rad(camera.fov / 2))
	var room := Rect2(Vector2.ONE * WINGS.x, full.size - Vector2(WINGS.x * 2, WINGS.x + WINGS.y))
	if seen.z > -0.5 or not room.has_point(at): # slide along to the edge
		var side := Vector2(seen.x, -seen.y if seen.z < 0 else absf(seen.z)).normalized()
		var reach := room.size / 2 / side.abs().max(Vector2.ONE * 0.001)
		at = room.get_center() + side * minf(reach.x, reach.y)
	var others := all().values()
	var stage := full.grow(-EDGE)
	var here := Rect2(at + size.position, size.size)
	for turn in 6: # out from under whatever it's on, the shortest way
		var under := others.filter(here.intersects)
		if not under:
			return here.position - size.position
		var ways: Array[Rect2] = []
		for other: Rect2 in under:
			for by: Vector2 in [Vector2(0, other.position.y - here.end.y - 1), Vector2(0, other.end.y - here.position.y + 1), Vector2(other.position.x - here.end.x - 1, 0), Vector2(other.end.x - here.position.x + 1, 0)]:
				var try := Rect2(here.position + by, here.size)
				if stage.encloses(try):
					ways.append(try)
		if not ways:
			return null
		var from := here.position
		ways.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.distance_squared_to(from) < b.position.distance_squared_to(from))
		var free := ways.filter(func(r: Rect2) -> bool: return not others.any(r.intersects))
		here = free[0] if free else ways[0]
	return null
