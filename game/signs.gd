extends RefCounted
# What may be written on your view right now: one paper tag and one arrow, and a second arrow only for a friend who's down. Fifteen
# scripts once each drew a separate tag, on top of the other tags and on the very key the player had to press.
#
# A new script that has something to say is one line in TAGS or ARROWS, with how much the message matters, and a function here named after the line:
#   tag_chain() -> Array: ["[F] what F does", [lines under the first]], or [] when there's nothing to say
#   arrow_chain() -> Array: [what the arrow says, where, the arrow's colour, how near the player has to be not to need the arrow], or []
# The first line that has something to say gets the place. If the line only explains something, the line is in TEACHES too: then every player
# sees the text that often in all games, that long at most, and never again, whether the player has done what the text says or not.
# hud.gd draws the tag and arrows, and tells `takes` what else is on the view. Nothing here ever lies on the rest of the view, or on the crosshair.

const Holds := preload("res://game/holds.gd")

const NOW := 0 # an enemy has hold of the player, or is about to kill the player
const HAND := 1 # what F, V or Space would do right now
const WAY := 2 # where this floor wants you to go
const NICE := 3 # nice to know, when nothing else is going on
const TAGS := {
	held = NOW, # by whatever has you
	coffin = NOW, # the iron coffin goes over the edge
	risk = NOW, # with your next shot you'd go over the edge
	holding = HAND, # what you have in your left hand
	take = HAND, # what F would take hold of
	rope = HAND, # one end is out there, and the other still in the gun
	shove = HAND, # an enemy stands with the back to an edge
	door = HAND, # the tower holds the door shut
	throat = HAND,
	over = HAND, # the edge
	boot = HAND, # what crawls at your feet
	lesson = HAND, # what the lesson wants (lessons.gd), as long as nothing else in reach says so
	belt = NICE, # your axe is in there
	wings = NICE, # on the player's back
	arm = NICE, # a brute's arm, that the player could put on. Not in a fight: the player can't shoot meanwhile, and any blow stops the putting on
	chain = NICE, # of the crane
	worm = NICE, # a tunnel of the worm, down or up
	climbers = NICE, # an enemy hangs on the wall under the player
	bell = NICE,
	kick = NICE, # the gravity gun
}
const ARROWS := {
	lesson = NOW, # where the gravedigger sends the player
	out = NOW, # the tower comes down
	light = NOW, # the slab comes down
	goal = WAY,
	chain = WAY,
	gun = WAY, # yours, in the machine
	prize = WAY,
	stairs = WAY,
	press = NICE,
	limb = NICE, # a brute's arm you could put on
	staff = NICE, # a dead necromancer's
	doll = NICE, # a dead summoner's
	wings = NICE, # a dead gargoyle's
	gather = NICE,
	bell = NICE,
	lock = NICE, # of the slab over the player
}
# Texts that explain something: how many times the player sees the text, and for how many seconds at most.
const TEACHES := {
	"Grab the enemy by the throat": [4, 1.8],
	"Punch through, and grab the enemy": [3, 3.0],
	"Tip the enemy over the edge": [4, 3.0],
	"Kick the enemy off": [3, 3.0],
	"Squeeze the enemy": [3, 3.0],
	"Right click puts your gun under the chin": [3, 4.0],
	"Let go of the enemy": [2, 3.0],
	"Throw the floater, before the floater bursts": [4, 3.0],
	"Beat enemies with this arm": [8, 4.0],
	"Shove the enemy over the edge": [5, 2.5],
	"One more push": [4, 2.5],
	"Jump in, and slide down to the floor below": [3, 3.5],
	"Go in, and climb up to the next floor": [3, 3.5],
	"RUN AT THE DOOR, OR SHOOT THE HAND": [4, 5.0],
	"Over the edge, and hang there by one hand": [4, 4.0],
	"Look over the edge: something hangs there": [4, 6.0],
	"Shoot this chain, and the corner drops": [4, 6.0],
	"Stamp on the limb": [4, 2.5],
	"Click: shoot the other end. Hold: pull": [6, 4.0],
	"Kick the limb away": [4, 2.5],
	"Kick yourself off": [4, 3.0],
	"Throw your friend": [5, 3.0],
	"Shove your hand into the brute's": [12, 8.0],
	# What the player has in the left hand says so until the player has really used the axe, arm or club (the user didn't understand the axe and the arm), which is what
	# the scripts of the axe, arm and club ask. The numbers here only keep the text from standing there for ever, for a player who never will.
	"Cut enemies in half": [30, 12.0],
	"Punch enemies with the big fist": [30, 12.0],
	"Keep V down: jump, and slam the floor": [20, 10.0],
	"Slap enemies": [20, 10.0],
	"Keep V down: into your belt": [10, 8.0],
	"Keep V down: take your axe out": [10, 8.0],
	"Keep F down: pull your hand out": [10, 8.0],
	"Keep V down to let go": [6, 6.0],
	"Tear off an arm": [12, 8.0],
	"Shake the mouse": [6, 5.0],
	"Open the wings in the air": [10, 10.0],
	"Beat the wings, and rise": [8, 5.0],
	"Fly in through a lit window": [8, 6.0],
	"Dive, and slam the floor": [8, 5.0],
	"Keep V down: blow the enemies away": [12, 8.0],
	"Put this one on instead": [4, 4.0],
	"SHOVE YOUR HAND IN": [4, 6.0],
	"THE LIMBS GATHER": [6, 7.0],
	"A BELL": [4, 12.0],
}
const READ := 0.7 # seconds a text has to be there to count
const RESTS := 6.0 # and until the text may come back
const SURE := 0.18 # seconds something that explains has to be true before the text shows. In a fight much is true, for a moment
const LINGERS := 0.22 # and a tag stays that long after the tag stops being true, or the tag would flicker
const CLOSE := 5.0 # metres: with an enemy so near the player only wants to know what matters now,
const IN_TIDE := 9.0 # and with one of a tide there
const CALMS := 1.2 # seconds after that
const EDGE := 14.0 # nothing is nearer to the edge of the screen, in the screen's units,
const LOW := 30.0 # and a tag is so far over the lower one
const CROSS := Vector2(54, 50) # around the crosshair
const GAP := 6.0 # between two texts
const WRITES := 11.0 # metres from which the player reads what is written on a stand
const BEHIND := 190.0 # an arrow to something behind you stays that far away from the bottom
const MOST_LIFT := 60.0 # and an arrow to something in view never goes further up than that, or waits. With 230 the arrow over a headline showed the stairs 14 m up in the air (the user, 2026-12-30)

var hud: CanvasLayer
var arena: Node3D
var me: CharacterBody3D
var kind := "" # of the tag that is there,
var said := "" # what the tag says,
var lines: Array = [] # and the lines under the tag
var up := 0.0 # seconds the tag has been there
var ended := 0.0 # and since the tag stopped being true
var way := "" # the arrow that is there,
var way_said := ""
var goes := [] # and everything about the arrow
var way_up := 0.0
var tip := Vector2.ZERO # where the arrow of the last `point` really points,
var turn := 0.0 # how far the arrow is turned from straight down,
var lifted := {} # and for each arrow how far up the arrow gave way, and until when at least
var friend: Node3D # and the friend that is down
var pressed := 0.0 # seconds until you have time to read again
var area := Rect2() # where the tag is
var fixed := false # the tag has had a place
var there := {} # what's on the view, and where: what's painted on the sheet
var moving := {} # and what moves with the view
var written: Array[Rect2] = [] # and what is written on the stands near the player
var covered := false # an announcement hides some of that writing
var read := {} # seconds of each text that explains something, until the text counts
var rests := {} # and until when the text is away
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
	if has_you() or loud() or me.last.how or me.suit and me.suit.over.falls() or me.ledge.out_there() or arena.debt.phase or arena.lights_out:
		return -1
	return NOW if pressed > 0 else WAY if is_busy() or me.suit else NICE

# Whether this is no time to read: an enemy is near, a tide is here or about to come, or the floor is quiet for some other reason.
func is_busy() -> bool:
	return pressed > 0 or arena.rush.mood in ["breath", "feint", "tide", "bell"] or arena.debt.phase != "" or arena.lights_out or has_you()

# Whether anything has hold of the player, and not the player of an enemy. In the iron coffin the player still has to know where to go.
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
	return "friends" if (arena.coop and arena.coop.words() or arena.soul.rides()) and (me.down or not tag_held()) else ""

# The first entry in `all` that has something to say: [which, what the entry said].
func first(all: Dictionary, prefix: String, most: int, delta := 0.0) -> Array:
	if prefix == "tag_" and (loud() or me.suit and not me.suit.over.says()):
		return []
	for sign_name: String in all:
		if all[sign_name] > most:
			break
		var says: Array = call(prefix + sign_name)
		if says and (sign_name == "lesson" or may(says[0], delta, all[sign_name])): # a lesson stays until the player has done the move, also when a hint says the same words
			return [sign_name, says]
	return []

# Whether a text may still be shown, if the text only explains something.
func may(text: String, delta: float, rank: int) -> bool:
	var what := plain(text)
	if rank == NOW or what not in TEACHES:
		return true
	if what == plain(said) or what == way_said:
		return (up if what == plain(said) else way_up) < TEACHES[what][1]
	if clock < rests.get(what, 0.0) or hud.learnt("saw " + what) >= TEACHES[what][0]:
		return false
	if waits.get(what, [0, -9.0])[1] < clock - 0.2: # the text wasn't true a moment ago
		waits[what] = [clock, clock]
	waits[what][1] = clock
	return clock - waits[what][0] >= SURE or delta == 0

# The text without the key.
func plain(text: String) -> String:
	return text.substr(text.find("] ") + 2) if text.begins_with("[") else text

func settle(tag: Array, delta: float) -> void:
	if not tag:
		ended += delta
		if said and (ended > LINGERS or loud() or me.suit):
			forget(plain(said))
			said = ""
			kind = ""
		return
	ended = 0.0
	var text: String = tag[1][0]
	if text != said:
		if said:
			forget(plain(said))
		else:
			hud.asked_for = 0.0 # the tag is held up to the player
		said = text
		up = 0.0
		fixed = false
	if kind != tag[0] or lines != tag[1][1]:
		fixed = false
	kind = tag[0]
	lines = tag[1][1]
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

func tag_lesson() -> Array: return arena.digger.tag() if arena.digger else line(hud.Lessons.ALL[hud.Lessons.now][hud.Lessons.TAG]) if hud.Lessons.now >= 0 and hud.moves.learnt_at < 0 else []
func tag_coffin() -> Array: return line(me.suit.over.says()) if me.suit else []
func tag_held() -> Array: return me.holds.said(true)
func tag_holding() -> Array: return me.holds.said(false)
func tag_belt() -> Array: return line(me.axe.waits()) if me.axe else []
func tag_wings() -> Array: return [me.wings.says(), me.wings.more()] if me.wings.says() else []
func tag_risk() -> Array: return line(me.flight.risk())
func tag_over() -> Array: return line(me.edge.offers() if me.edge.offers() else me.sled.offers())
func tag_kick() -> Array: return line(me.flight.tag())
func tag_shove() -> Array: return line(arena.Enemy.Brink.prompt(me))
func tag_door() -> Array: return line(arena.haunt.prompt()) if arena.haunt else []
func tag_worm() -> Array: return line(arena.worm.prompt())
func tag_chain() -> Array: return line(arena.crane.prompt()) if arena.crane else []
func tag_climbers() -> Array: return line(arena.debt.prompt()) if not has_you() else []
func tag_boot() -> Array: return line(arena.rest.prompt())
func tag_rope() -> Array: return line(arena.ropes.prompt())
func tag_bell() -> Array: return line(arena.rush.bell.prompt(), arena.rush.bell.details()) if arena.rush.bell else []

func line(text: String, under: Array = []) -> Array:
	return [text, under] if text else []

func tag_take() -> Array:
	return me.grabs.said() if me.grabs.what not in ["throat", "arm"] else []

func tag_arm() -> Array:
	return me.grabs.said() if me.grabs.what == "arm" else []

# Only while there's time to try the throat, and never across an enemy the player has to shoot.
func tag_throat() -> Array:
	if me.grabs.what != "throat" or is_instance_valid(arena.boss) or arena.near(me.position, 3.0).size() > 2 or arena.carriers.worn.any(func(g: RefCounted) -> bool: return g.what == "bomb" and is_instance_valid(g.e) and g.e.position.distance_to(me.position) < 9):
		return []
	return me.grabs.said()

# --- The arrows ---

func arrow_lesson() -> Array:
	var to: Array = arena.digger.arrow() if arena.digger else []
	return at_least(to) if to else []

func arrow_out() -> Array:
	return pointed(arena.collapse.next_place(), hud.AMBER) if arena.collapse else []

func arrow_goal() -> Array:
	return pointed(arena.goal.next_place(), hud.AMBER) if arena.goal else pointed(arena.job.next_place(), hud.AMBER) if arena.job and not arena.job.done else []

func arrow_light() -> Array: # there the slab crushes nobody
	return at_least(["RUN TO THE LIGHT", arena.slab.safe_place(), hud.BONE, 2.0]) if arena.slab and arena.slab.is_falling() else []

func arrow_lock() -> Array: # until the player has broken a lock or two
	var to: Variant = arena.slab.next_lock() if arena.slab and hud.learnt("slab") < 3 else null
	return ["SHOOT THE LOCK", to, hud.AMBER, 3.0] if to else []

func arrow_chain() -> Array:
	return pointed(arena.crane.next_place(), hud.AMBER) if arena.crane and not arena.goal else []

func pointed(to: Variant, color: Color) -> Array:
	return at_least([to[1], to[0], color, to[2]]) if to else []

# Not if you're there already: then the next one may say something.
func at_least(tag: Array) -> Array:
	return tag if tag[1].distance_to(me.position) >= tag[3] else []

# The same for what lies on a floor. Whatever lies on the floor below is of no use any more once the player goes up the stairs (issue 72), nor is what lies on the floor above for a player who fell.
func lies(tag: Array) -> Array:
	return at_least(tag) if absf(tag[1].y - me.position.y) < arena.FLOOR_H * 0.8 and not arena.goes_up(1.0, 0.5) else []

func machine() -> Node3D:
	return arena.press_stand()

func arrow_gun() -> Array:
	var m := machine()
	return at_least(["YOUR GUN", m.global_position + Vector3.UP * 2.6, purple(m), 7.0]) if m and m.press.at >= 0 and m.press.whose < 0 else []

func arrow_press() -> Array: # when the machine is any use to the player
	var m := machine()
	return [] if arena.goal and not arena.goal.done else at_least(["BLACK FORGE", m.global_position + Vector3.UP * 2.6, purple(m), 7.0]) if m and m.press.at < 0 and arena.cash >= m.price() and not m.blocked() else []

func purple(m: Node3D) -> Color:
	return Color(m.COLORS.pap).lerp(Color.WHITE, 0.25)

func arrow_prize() -> Array:
	var prize: Variant = arena.carriers.prize
	return lies([arena.Guns.ALL[prize.weapon].name, prize.global_position + Vector3.UP * 1.7, prize.color.lerp(Color.WHITE, 0.3), 4.0]) if is_instance_valid(prize) and prize.lying else []

func arrow_stairs() -> Array: # closer than that the arrow would cover the stairs' signs
	return lies(["STAIRS" if not arena.lift or not arena.lift.is_way() else "LIFT", arena.stairs_foot(), hud.AMBER, 16.0 if arena.yard.coffins else 4.0]) if arena.next else []

func arrow_limb() -> Array: # no player knows that a hand can go in, until the player has tried
	var limb: Variant = me.graft.points_out()
	return lies(["SHOVE YOUR HAND IN", limb.global_position + Vector3.UP * 0.5, hud.BONE, 2.3]) if limb else []

func arrow_staff() -> Array: # until the player has had one
	var one: Node3D = me.grabs.closest(me.grabs.Staff.lying(me), 25.0, -1.0) if hud.learnt("staff") < 1 else null
	return lies(["TAKE THE STAFF", one.global_position + Vector3.UP * 0.7, Color("8aff7a"), 2.3]) if one else []

func arrow_doll() -> Array:
	var one: Node3D = me.grabs.closest(me.grabs.Doll.lying(me), 25.0, -1.0) if hud.learnt("doll") < 1 else null
	return lies(["TAKE THE DOLL", one.global_position + Vector3.UP * 0.4, Color("ff8a70"), 2.3]) if one else []

func arrow_wings() -> Array:
	var one: Node3D = me.grabs.closest(me.grabs.Wings.lying(me), 30.0, -1.0) if hud.learnt("wings") < 1 else null
	return lies(["TAKE THE WINGS", one.global_position + Vector3.UP * 0.5, Color("ff8a70"), 2.6]) if one else []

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

# --- Where a tag or arrow stands ---

# hud.gd calls this function whenever hud.gd paints something. moves: with the view, so the thing is painted every frame.
func takes(what: String, where: Rect2, moves := false) -> void:
	(moving if moves else there)[what] = where

func screen() -> Rect2:
	return Rect2(Vector2.ZERO, hud.slate.size)

# Everything that is on the view, by name.
func all() -> Dictionary:
	var found := there.merged(moving)
	found.cross = cross()
	for what: String in found.keys():
		if not found[what].has_area():
			found.erase(what)
	return found

# What the stands and headstones near the player say: an arrow goes beside the writing, and an announcement hides the writing underneath, or two texts lie on top of each other.
func reads_stands() -> void:
	written.clear()
	var says: Rect2 = moving.get("banner", Rect2())
	if not goes and not says.has_area() and not is_instance_valid(friend) and not covered: # nothing to give way to
		return
	covered = false
	var eye: Transform3D = me.camera.global_transform
	for s: Label3D in arena.get_tree().get_nodes_in_group("writing"):
		var off := eye.origin - s.global_position
		var here := Rect2()
		if s.is_visible_in_tree() and off.length() < minf(WRITES, s.visibility_range_end if s.visibility_range_end else INF) and (s.billboard or off.dot(s.global_basis.z) > 0) and off.dot(eye.basis.z) > 0.5:
			var box := s.get_aabb()
			for k: int in [0, 2, 4, 6]: # the corners of the front
				var at := on_view((s.global_transform * box.get_endpoint(k)) * eye)
				here = here.expand(at) if k else Rect2(at, Vector2.ZERO)
			written.append(here)
		var gone := float(here.has_area() and here.intersects(says))
		covered = covered or gone > 0
		if s.transparency != gone:
			s.transparency = gone

# Where on the view something is, seen from the player's eyes.
func on_view(seen: Vector3) -> Vector2:
	var middle := screen().size / 2
	return middle + Vector2(seen.x, -seen.y) / maxf(-seen.z, 0.01) * middle.y / tan(deg_to_rad(me.camera.fov / 2))

func cross() -> Rect2:
	return Rect2(screen().get_center() - CROSS, CROSS * 2)

# The tag stands as low as possible and in the middle, and beside whatever is there. While the player hangs from an edge or lies on the floor the tag is on the right,
# out of the way of the player's hand, a friend's face, and the enemy that has the player's boot. The tag stays in place as long as possible.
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

# Where an arrow to `goal` goes. size: the arrow and the words over the arrow, seen from the arrow's tip. Gives back where the tip is as far as the words are concerned, `tip` is the
# exact place, and `turn` how far the arrow is turned from straight down. Nothing: there's no room, and the arrow waits.
# In view the tip is always right on the thing, and gives way to whatever is there only straight up. The arrow once took the shortest way out, down and to the side as well, and showed
# places where nothing was (the user). Out of view the arrow lies at the edge of the screen and points there.
func point(goal: Vector3, size: Rect2, which := "arrow") -> Variant:
	var full := screen()
	var stage := full.grow(-EDGE)
	var seen: Vector3 = me.camera.to_local(goal)
	var at := on_view(seen)
	var others := all().values() + written
	turn = 0.0
	if seen.z < -0.3 and stage.has_point(at):
		var from := Rect2(Vector2(clampf(at.x + size.position.x, stage.position.x, stage.end.x - size.size.x), at.y + size.position.y), size.size)
		var here := from
		for again in 8:
			var under := others.filter(here.intersects)
			if not under:
				break
			here.position.y = under.map(func(r: Rect2) -> float: return r.position.y).min() - size.size.y - 1
		var was: Array = lifted.get(which, [0.0, 0.0])
		if from.position.y - here.position.y < was[0] - 1 and hud.time < was[1]: # down again only after a moment, or the arrow would hop
			var stays := Rect2(from.position - Vector2(0, was[0]), size.size)
			if not others.any(stays.intersects):
				here = stays
		var lift := from.position.y - here.position.y
		if here.position.y < stage.position.y or lift > MOST_LIFT or others.any(here.intersects):
			return null
		if lift >= was[0] - 1 or hud.time >= was[1]:
			lifted[which] = [lift, hud.time + 0.35]
		tip = Vector2(at.x, at.y - lift)
		return here.position - size.position
	var side := Vector2(seen.x, -seen.y if seen.z < 0 else absf(seen.z)).normalized()
	var room := Rect2(stage.position + size.size / 2, stage.size - size.size)
	if seen.z >= 0: # behind the player: over the gun and the heart
		room.size.y -= BEHIND
	var reach := room.size / 2 / side.abs().max(Vector2.ONE * 0.001)
	var middle := room.get_center() + side * minf(reach.x, reach.y)
	var here := Rect2(middle - size.size / 2, size.size)
	turn = side.angle() - PI / 2
	for again in 6: # along the edge, out from under whatever is there
		var under := others.filter(here.intersects)
		if not under:
			tip = Vector2(here.get_center().x, here.end.y - 20)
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
