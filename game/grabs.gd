extends RefCounted
# F is your left hand, and it takes hold of whatever matters most right in front of you. This is the list of what there is.
# One rule for all of it: a tap takes, and F kept down puts away what's in that hand. The axe goes into your belt, somebody's arm or
# head falls, and an arm you've nailed on comes off again (graft.gd). A tap with nothing in reach takes the axe out of your belt. One
# press never does two of these.
#
# Something new is a line in ALL and up to three functions here, named after it:
#   find_ledge() -> Variant: the one you'd take hold of now, or null. `closest` finds it among many, by how near it is and how much in front of you
#   says_ledge(it) -> String: what its paper tag says. "[F] ..." if you can take it. "" and it's there, but nobody tells you
#   take_ledge(it): do it
# While something has your left hand (holds.gd), F belongs to that.

const Arena := preload("res://game/arena.gd")
const Holds := preload("res://game/holds.gd")
const Throat := preload("res://game/throat.gd")
const Reach := preload("res://game/reach.gd")
const Axe := preload("res://game/axe.gd")
const Wrist := preload("res://game/wrist.gd")
# The first one that's there is it. near: metres. ahead: how much in front of you: 1 is exactly where you look, 0 beside you. early: how
# long before that a press of F still counts, in seconds.
const ALL := {
	wrist = {near = 1.9, ahead = 0.0}, # of a friend who hangs from the edge (wrist.gd)
	rail = {early = 0.4}, # something to hold on to, when the floor leans or is about to (lean.gd)
	axe = {near = 2.1, ahead = 0.75, early = 0.25}, # in somebody's skull, or standing in the floor (axe.gd)
	bell = {}, # a dead boss's. F does nothing to it, but its tag says what V would (toll.gd)
	shop = {}, # whatever you walk up to and use, from right before its front (`before_you` in shop.gd)
	coffin = {}, # the iron one, open (mech.gd)
	cord = {}, # of a generator (goals.gd)
	collar = {near = 1.9, ahead = 0.5}, # of a friend whose arm is in the mystery box (reach.gd)
	gift = {}, # held out to you by a hand in a grave (rest.gd)
	arm = {near = 2.1, ahead = 0.65, early = 0.25}, # that you shot off, to nail it on (graft.gd)
	throat = {near = 1.8, ahead = 0.72, early = 0.25, door = 2.2}, # somebody's (throat.gd), and how near if there's a shut door between you, because he can't come any nearer
	prize = {near = 2.1, ahead = 0.75}, # what stuck in a boss (prize.gd). After the throat, or you'd swap your best gun when you only wanted him off you
	club = {near = 2.0, ahead = 0.3}, # or an ordinary one, to beat them with it (club.gd)
	warhead = {near = 1.9, ahead = 0.75}, # that lies there (warhead.gd)
}
const TEACHES := 4 # times the tag tells you about somebody's throat
const LONG := 0.3 # seconds F is down until that's no tap any more
const SMALL := ["throat", "axe", "collar", "club"] # what doesn't push an arm out of your hand by itself (rank in holds.gd)

var me: CharacterBody3D
var arena: Node3D
var what := "" # what F would take hold of now
var it: Variant = null
var pressed := 9.0 # seconds since you last pressed F for nothing
var press := "" # down: it hasn't done anything yet. tap: nor had it when you let go

func _init(player: CharacterBody3D) -> void:
	me = player

# After you and before the zombies, once arena.shop is up to date.
func step(delta: float) -> void:
	arena = me.arena
	pressed += delta
	var now := Input.is_action_just_pressed("use")
	what = ""
	it = null
	if not me.holds.can_you(Holds.USE):
		pressed = 9.0
		press = ""
		if now:
			me.holds.use() # which may leave your hand free for the next one
		return
	if me.down or arena.over:
		return
	for kind: String in ALL:
		var found: Variant = call("find_" + kind)
		if found == null:
			continue
		if what == "" or can_take(kind, found): # one you can take before one you can't, like a crate of ammo when you're full
			what = kind
			it = found
		if can_take(what, it):
			break
	if now:
		pressed = 0.0
		press = "down"
	elif press == "down" and not Input.is_action_pressed("use"):
		press = "tap" if pressed <= LONG else ""
	var either: bool = what in ["throat", "club"] and (me.holds.has("axe") or me.holds.has("club")) # it depends on how long you press
	var takes := what not in ["", "bell"] # that one's for V
	if takes and pressed <= (LONG if either else ALL[what].get("early", 0.0)) and (press == "tap" or not either):
		pressed = 9.0
		press = ""
		if what in SMALL and me.holds.has("club"):
			me.holds.drop("club")
		call("take_" + what, it)
	elif press == "down" and pressed >= LONG and (not takes or either) and puts_away():
		pressed = 9.0 # and it doesn't go on to that arm
		press = ""
	elif press == "tap" and (pressed > ALL.throat.early or not takes and arena.near(me.position, 4.0).is_empty()):
		press = "" # whether there was anything or not, or it would come out by itself later
		if not takes and me.axe and me.axe.can_draw():
			me.axe.draws()

# Whether there was anything. An arm that's nailed on takes longer than that (`pulls` in graft.gd).
func puts_away() -> bool:
	if me.holds.has("club"):
		me.holds.drop("club")
		arena.hud.learn.call("dropped club")
		return true
	return me.axe != null and me.axe.stows()

func can_take(kind: String, thing: Variant) -> bool:
	var said := says(kind, thing)
	return said == "" or said.begins_with("[F]") or kind == "bell"

func says(kind: String, thing: Variant) -> String:
	return call("says_" + kind, thing) if is_instance_valid(thing) else ""

# What a paper tag says about this, and the lines under it.
func said() -> Array:
	var on_it := says(what, it) if what else ""
	return [on_it, call("more_" + what, it) if has_method("more_" + what) else []] if on_it else []

# What there is to say about your hands, whether or not there's room for it on your view (signs.gd).
func tag() -> String:
	var all := hands()
	return all[0] if all else ""

func more() -> Array[String]:
	var lines: Array[String] = []
	var all := hands()
	lines.assign(all[1] if all else [])
	return lines

func hands() -> Array:
	for about: String in ["held", "risk", "holding", "take", "arm", "throat", "over", "kick"]:
		var all: Array = me.arena.hud.signs.call("tag_" + about)
		if all:
			return all
	return []

# Of all these the nearest that isn't further than this, or too far to the side. turns: how much it counts whether you look at it.
func closest(all: Array, near: float, ahead: float, turns := 0.0) -> Node3D:
	var best: Node3D
	var least := INF
	for n: Node3D in all:
		var to: Vector3 = (n.global_position - me.global_position) * Vector3(1, 0, 1)
		var far := to.length()
		if far < near and (to.dot(-me.basis.z) >= far * ahead or far < 0.7 and ahead <= 0): # right where you stand is neither before nor behind you
			var worth := far + to.angle_to(-me.basis.z) * turns
			if worth < least:
				least = worth
				best = n
	return best

# Whether you could reach it with your arm: not through a floor, and not through a wall.
func in_reach(n: Node3D, high := 1.5) -> bool:
	return absf(n.global_position.y - me.global_position.y) < high and arena.ray(me.global_position + Vector3.UP * 1.4, n.global_position + Vector3.UP * 0.9, Arena.WORLD).is_empty()

# --- What there is ---

func find_axe() -> Variant:
	if me.axe or not me.holds.free_for("axe") and not me.holds.has("club") or not me.fall.armed():
		return null
	var there: Array = arena.get_tree().get_nodes_in_group("axes").filter(func(a: Node3D) -> bool: return a.stuck)
	for g in arena.carriers.worn:
		if g.what == "axe" and g.on_him() and g.e.health > 0 and g.e.rising <= 0 and not g.e.parts and g.e.frozen <= 0 and g.e.getting_up <= 0 and not g.e.clutch:
			there.append(g.e)
	return closest(there.filter(in_reach), ALL.axe.near, ALL.axe.ahead)

func says_axe(it: Node3D) -> String: return "[F] Pull it out of his skull" if it is Arena.Enemy else "[F] Take the axe"

func take_axe(it: Node3D) -> void:
	if it is Arena.Enemy:
		Axe.new(me).pull(it)
	else:
		arena.carriers.wants(it)

func find_prize() -> Variant:
	var it: Variant = arena.carriers.prize
	return closest([it].filter(in_reach), ALL.prize.near, ALL.prize.ahead) if is_instance_valid(it) and it.lying else null

func says_prize(it: Node3D) -> String: return it.prompt()
func more_prize(it: Node3D) -> Array[String]: return it.about()

func take_prize(it: Node3D) -> void:
	if not me.owned(it.weapon):
		arena.carriers.wants(it)

func find_warhead() -> Variant:
	return closest(arena.get_tree().get_nodes_in_group("warheads").filter(func(w: Node3D) -> bool: return w.mood == "lies" and absf(w.position.y - me.position.y) < 1.5), ALL.warhead.near, ALL.warhead.ahead)

func says_warhead(_w: Node3D) -> String: return "[F] Roll it"
func more_warhead(w: Node3D) -> Array[String]:
	if w.split:
		return ["he cracked it: one shot, and it's only a grenade now", "V kicks it"]
	return ["one shot, and the whole city burns", "V kicks it. Over the edge it goes off in the street"]
func take_warhead(w: Node3D) -> void: arena.carriers.kick_it(w, false)

func find_rail() -> Variant: return arena.crane if arena.crane and arena.lean.may_grab() != null else null
func says_rail(_crane: Node3D) -> String: return "[F] Hold on"
func take_rail(_crane: Node3D) -> void: arena.lean.take(arena.lean.may_grab())

func find_wrist() -> Variant:
	if not arena.coop or me.edge.how or not me.fall.armed():
		return null
	return closest(arena.coop.mates.values().filter(func(m: Node3D) -> bool: return m.hanging and m.visible and not m.away), ALL.wrist.near, ALL.wrist.ahead)

func says_wrist(m: Node3D) -> String: return "[F] Take %s by the wrist" % arena.coop.name_of(arena.coop.mates.find_key(m))
func take_wrist(m: Node3D) -> void: Wrist.new(me, m, arena.coop.mates.find_key(m))

# Unless one of them stands between you and it: then F is for him.
func find_shop() -> Variant:
	var him: Variant = find_throat() if arena.shop else null
	if him:
		var to: Vector3 = (him.global_position - me.global_position) * Vector3(1, 0, 1)
		if to.length() < arena.shop.before_you() + 0.2 and to.normalized().dot(-me.basis.z) > 0.95:
			return null
	return arena.shop

func says_shop(s: Node3D) -> String: return s.prompt()
func more_shop(s: Node3D) -> Array[String]: return s.details()
func take_shop(s: Node3D) -> void: s.use()

func find_coffin() -> Variant:
	for d: Variant in me.kit.flying:
		if is_instance_valid(d) and d.has_method("prompt") and d.prompt():
			return d
	return null

func says_coffin(suit: Node3D) -> String: return suit.prompt()
func take_coffin(suit: Node3D) -> void: suit.board()

func find_cord() -> Variant:
	for wants: Variant in [arena.goal, arena.relic]:
		if wants and wants.at_cord() >= 0:
			return wants
	return null

func says_cord(goal: Node3D) -> String: return goal.prompt()
func take_cord(goal: Node3D) -> void: me.kit.pull_cord(goal, goal.at_cord())

func find_collar() -> Variant:
	return closest(arena.coop.mates.values().filter(func(m: Node3D) -> bool: return m.reaches and m.stands()), ALL.collar.near, ALL.collar.ahead) if arena.coop else null

func says_collar(m: Node3D) -> String: return "[F] Pull %s out by the collar" % m.look().name
func take_collar(m: Node3D) -> void: me.reach.collar = Reach.Collar.new(me, arena.coop.mates.find_key(m))

func find_gift() -> Variant: return arena.rest if arena.rest.can_take() else null
func says_gift(_rest: Node3D) -> String: return "[F] Take it out of the hand"
func take_gift(rest: Node3D) -> void: rest.take()

func find_bell() -> Variant: return arena.toll if arena.toll and is_instance_valid(arena.toll) and arena.toll.in_reach(me) else null
func says_bell(bell: Node3D) -> String: return bell.prompt()
func take_bell(_bell: Node3D) -> void: pass

func find_throat() -> Variant:
	if not me.fall.armed():
		return null
	return closest(arena.get_tree().get_nodes_in_group("enemies").filter(func(e: Node3D) -> bool:
		if not Throat.can_hold(e, me):
			return false
		var way: Variant = Throat.way_to(e, me)
		return way is Vector2i or way == true and ((e.position - me.position) * Vector3(1, 0, 1)).length() < ALL.throat.near), ALL.throat.door, ALL.throat.ahead, 1.2)

func says_throat(e: Node3D) -> String:
	if me.graft.blow or arena.collapse: # not in the way of that, and down there you have to see where you run
		return ""
	if Throat.way_to(e, me) is Vector2i:
		return "[F] Punch through, and grab him" if arena.hud.learnt("punch") < 3 else ""
	return "[F] Grab him by the throat" if arena.hud.learnt("throat") < TEACHES else ""

func take_throat(e: Node3D) -> void:
	Throat.new(me, e)

func find_arm() -> Variant:
	var b: Variant = me.graft.finds(ALL.arm.near, ALL.arm.ahead)
	return null if b and me.graft.beside(b) > 0.45 and find_throat() else b # whichever of them you look at

func says_arm(b: Node3D) -> String: return me.graft.prompt(b)
func more_arm(b: Node3D) -> Array[String]: return me.graft.quality(b)
func take_arm(b: Node3D) -> void: me.graft.takes(b)

func find_club() -> Variant: return me.graft.finds_club(ALL.club.near, ALL.club.ahead)
func says_club(_b: Node3D) -> String: return "[F] Beat them with his arm"
func take_club(b: Node3D) -> void: me.graft.takes_club(b)
