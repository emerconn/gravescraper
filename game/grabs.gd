extends RefCounted
# F is the player's left hand, and F takes hold of whatever matters most right in front of the player. ALL is the list of what there is.
# F only ever takes. Whatever the player hits with is V's: a tap hits, and V kept down puts the weapon away or gets the axe out (`v` in blows.gd; the
# user). Only a brute's arm on the player's arm comes off with F kept down, because V does something else with the brute's arm (graft.gd).
#
# Something new is a line in ALL and up to three functions here, named after the line in ALL:
#   find_ledge() -> Variant: the ledge the player would take hold of now, or null. `closest` finds the ledge among many, by how near the ledge is and how much in front of the player
#   says_ledge(ledge) -> String: what the ledge's paper tag says. "[F] ..." if the player can take the ledge. "" and the ledge is there, but no tag tells the player
#   take_ledge(ledge): take the ledge
# While something has your left hand (holds.gd), F belongs to that.

const Arena := preload("res://game/arena.gd")
const Holds := preload("res://game/holds.gd")
const Throat := preload("res://game/throat.gd")
const Reach := preload("res://game/reach.gd")
const Axe := preload("res://game/axe.gd")
const Wrist := preload("res://game/wrist.gd")
const Staff := preload("res://game/staff.gd")
const Wings := preload("res://game/wings.gd")
const Doll := preload("res://game/doll.gd")
const Ride := preload("res://game/ride.gd")
const Rodeo := preload("res://game/rodeo.gd")
# The first entry there is what F takes. near: metres. ahead: how much in front of the player: 1 is exactly where the player looks, 0 beside the player. early: how
# long before that a press of F still counts, in seconds.
const ALL := {
	wrist = {near = 1.9, ahead = 0.0}, # of a friend who hangs from the edge (wrist.gd)
	rail = {early = 0.4}, # something to hold on to, when the floor leans or is about to (lean.gd)
	axe = {near = 2.1, ahead = 0.75, early = 0.25}, # in an executioner's skull, or standing in the floor (axe.gd)
	lift = {}, # the lever on the deck (lift.gd)
	bell = {}, # a dead boss's. F does nothing to the bell, but the bell's tag says what V would (toll.gd)
	shop = {}, # whatever stand the player walks up to and uses, from right before the stand's front (`before_you` in shop.gd)
	coffin = {}, # the iron one, open (mech.gd)
	cord = {}, # of a generator (goals.gd)
	job = {}, # something of the floor's objective (job.gd)
	collar = {near = 1.9, ahead = 0.5}, # of a friend whose arm is in the mystery box (reach.gd)
	gift = {}, # held out to you by a hand in a grave (rest.gd)
	staff = {near = 2.1, ahead = 0.6, early = 0.25}, # a dead necromancer's, with the necromancer's hand on the staff (staff.gd)
	doll = {near = 2.1, ahead = 0.6, early = 0.25}, # a dead summoner's (doll.gd)
	wings = {near = 2.3, ahead = 0.55, early = 0.25}, # a dead gargoyle's (wings.gd)
	ride = {early = 0.4}, # a brute that shows the player the back (ride.gd)
	bone = {early = 0.25}, # out of a dead body, with the bone gun in the hands (bones.gd)
	arm = {near = 2.1, ahead = 0.65, early = 0.25}, # a brute's arm that the player shot off, to put on (graft.gd)
	throat = {near = 1.8, ahead = 0.72, early = 0.25, door = 2.2}, # an enemy's (throat.gd), and how near if there's a shut door between the player and the enemy, because the enemy can't come any nearer
	prize = {near = 2.1, ahead = 0.75}, # what stuck in a boss (prize.gd). After the throat, or the player would swap the best gun when the player only wanted the enemy off
	tossed = {near = 2.1, ahead = 0.6}, # a gun that a dead spectator has thrown (live.gd)
	club = {near = 2.0, ahead = 0.3}, # or an ordinary arm, to beat enemies with (club.gd)
	hose = {}, # the fire hose on the wall, or the nozzle on the floor (hose.gd)
	rodeo = {early = 0.25}, # a warhead at the edge, or just over the edge, to ride down (rodeo.gd)
	warhead = {near = 1.9, ahead = 0.75}, # that lies there (warhead.gd)
	thing = {early = 0.45}, # whatever lies about to be thrown, or flies by (loose.gd). The last of all: things lie everywhere, and an urn beside the warhead once took F away from the warhead
}
const TEACHES := 4 # times the tag tells the player about an enemy's throat
const SMALL := ["throat", "axe", "collar", "club", "staff", "doll"] # what doesn't push an arm out of the player's hand (rank in holds.gd)

const HANDS := ["wrist", "axe", "collar", "staff", "doll", "ride", "arm", "throat", "club"] # what nobody can take with a stump (rot.gd)

var me: CharacterBody3D
var arena: Node3D
var what := "" # what F would take hold of now
var target: Variant = null
var pressed := 9.0 # seconds since you last pressed F for nothing

func _init(player: CharacterBody3D) -> void:
	me = player

# After you and before the zombies, once arena.shop is up to date.
func step(delta: float) -> void:
	arena = me.arena
	pressed += delta
	var now := Input.is_action_just_pressed("use")
	what = ""
	target = null
	if Ride.falls_on(me):
		return
	if not me.holds.can_you(Holds.USE):
		pressed = 9.0
		if now:
			me.holds.use() # which may leave your hand free for the next one
		return
	if me.down or arena.over:
		return
	for kind: String in ALL:
		if me.rot.how == "off" and kind in HANDS:
			continue
		var found: Variant = call("find_" + kind)
		if found == null:
			continue
		if what == "" or can_take(kind, found): # one you can take before one you can't, like a crate of ammo when you're full
			what = kind
			target = found
		if can_take(what, target):
			break
	if now:
		pressed = 0.0
	if what not in ["", "bell"] and pressed <= ALL[what].get("early", 0.0): # the bell is for V
		pressed = 9.0
		if what in SMALL:
			for small: String in ["club", "staff", "doll"]:
				if me.holds.has(small):
					me.holds.drop(small)
		call("take_" + what, target)

func can_take(kind: String, thing: Variant) -> bool:
	var said := says(kind, thing)
	return said == "" or said.begins_with("[F]") or kind == "bell"

func says(kind: String, thing: Variant) -> String:
	return call("says_" + kind, thing) if is_instance_valid(thing) else ""

# What a paper tag says about what F would take, and the lines under the tag.
func said() -> Array:
	var label := says(what, target) if what else ""
	return [label, call("more_" + what, target) if has_method("more_" + what) else []] if label else []

# What there is to say about the player's hands, whether or not there's room for the tag on the player's view (signs.gd).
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

# Of all the given nodes the nearest that isn't further than `near`, or too far to the side. turns: how much counts whether the player looks at the node.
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

# Whether the player could reach the node with an arm: not through a floor, and not through a wall.
func in_reach(n: Node3D, high := 1.5) -> bool:
	return absf(n.global_position.y - me.global_position.y) < high and arena.ray(me.global_position + Vector3.UP * 1.4, n.global_position + Vector3.UP * 0.9, Arena.WORLD).is_empty()

# --- What there is ---

func find_axe() -> Variant:
	if me.axe or not me.holds.free_for("axe") and not me.holds.has("club") and not me.holds.has("staff") and not me.holds.has("doll") or not me.fall.armed():
		return null
	var there: Array = arena.get_tree().get_nodes_in_group("axes").filter(func(a: Node3D) -> bool: return a.stuck)
	var skulls := {} # a head: whose. A zombie on the floor is long, so there the head counts and not the feet
	for g in arena.carriers.worn:
		if g.what == "axe" and g.still_worn() and g.e.health > 0 and g.e.rising <= 0 and not g.e.clutch: # standing, lying, on the way up or frozen: the axe always comes out (the user)
			skulls[g.e.pieces[1].node if g.e.parts or g.e.getting_up > 0 or g.e.crawling else g.e] = g.e
	var best := closest((there + skulls.keys()).filter(in_reach), ALL.axe.near, ALL.axe.ahead)
	return skulls.get(best, best)

func says_axe(target: Node3D) -> String: return "[F] Pull the axe out of the skull" if target is Arena.Enemy else "[F] Take the axe"

func take_axe(target: Node3D) -> void:
	if target is Arena.Enemy:
		Axe.new(me).pull(target)
	else:
		arena.carriers.wants(target)

func find_prize() -> Variant:
	var target: Variant = arena.carriers.prize
	return closest([target].filter(in_reach), ALL.prize.near, ALL.prize.ahead) if is_instance_valid(target) and target.lying else null

func says_prize(target: Node3D) -> String: return target.prompt()
func more_prize(target: Node3D) -> Array[String]: return target.about()

func take_prize(target: Node3D) -> void:
	if not me.loadout.owned(target.weapon):
		arena.carriers.wants(target)

func find_tossed() -> Variant:
	if not arena.studio or not arena.studio.live:
		return null
	return closest(arena.studio.live.tossed.values().filter(func(g: Variant) -> bool: return is_instance_valid(g) and g.lies and g.gun), ALL.tossed.near, ALL.tossed.ahead)

func says_tossed(g: Node3D) -> String: return "[F] Take the %s" % g.gun.stats.name
func more_tossed(_g: Node3D) -> Array[String]:
	var lines: Array[String] = []
	if me.guns.size() >= me.loadout.SLOTS and not me.loadout.owned(_g.gun.id):
		lines.append("your %s stays here" % me.weapon().stats.name)
	return lines
func take_tossed(g: Node3D) -> void: g.taken()

func find_rodeo() -> Variant: return Rodeo.finds(me)
func says_rodeo(_w: Node3D) -> String: return "[F] Ride the warhead down"
func more_rodeo(_w: Node3D) -> Array[String]: return ["nobody comes back from that ride, but the floor is won", "V kicks the warhead over the edge"]
func take_rodeo(w: Node3D) -> void: Rodeo.begins(me, w)

func find_bone() -> Variant: return me.bones.finds()
func says_bone(_e: Node3D) -> String: return me.bones.says()
func more_bone(_e: Node3D) -> Array[String]: return me.bones.more()
func take_bone(_e: Node3D) -> void: me.bones.takes()

func find_warhead() -> Variant:
	return closest(arena.get_tree().get_nodes_in_group("warheads").filter(func(w: Node3D) -> bool: return w.mood == "lies" and absf(w.position.y - me.position.y) < 1.5), ALL.warhead.near, ALL.warhead.ahead)

func says_warhead(_w: Node3D) -> String: return "[F] Roll the warhead"
func more_warhead(w: Node3D) -> Array[String]:
	if w.split:
		return ["a zombie cracked the warhead: one shot, and the warhead is only a grenade now", "V kicks the warhead"]
	return ["one shot, and the whole city burns", "V kicks the warhead. Over the edge the warhead goes off in the street"]
func take_warhead(w: Node3D) -> void: arena.carriers.kick_bomb(w, false)

func find_rail() -> Variant: return arena.crane if arena.crane and arena.lean.may_grab() != null and (arena.lean.is_dire() or not arena.lean.at_winch()) else null
func says_rail(_crane: Node3D) -> String: return "[F] Hold on"
func take_rail(_crane: Node3D) -> void: arena.lean.take(arena.lean.may_grab())

func find_wrist() -> Variant:
	if not arena.coop or me.edge.how or not me.fall.armed():
		return null
	return closest(arena.coop.mates.values().filter(func(m: Node3D) -> bool: return m.hanging and m.visible and not m.away), ALL.wrist.near, ALL.wrist.ahead)

func says_wrist(m: Node3D) -> String: return "[F] Take %s by the wrist" % arena.coop.name_of(arena.coop.mates.find_key(m))
func take_wrist(m: Node3D) -> void: Wrist.new(me, m, arena.coop.mates.find_key(m))

# Unless an enemy stands between the player and the stand: then F is for the enemy.
func find_shop() -> Variant:
	var throat_zombie: Variant = find_throat() if arena.shop else null
	if throat_zombie:
		var to: Vector3 = (throat_zombie.global_position - me.global_position) * Vector3(1, 0, 1)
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

func find_job() -> Variant:
	return arena.job if arena.job and not arena.job.done and arena.job.prompt() else null

func says_job(job: Node3D) -> String: return job.prompt()
func take_job(job: Node3D) -> void: job.takes_use()

func find_collar() -> Variant:
	return closest(arena.coop.mates.values().filter(func(m: Node3D) -> bool: return m.reaches and m.stands()), ALL.collar.near, ALL.collar.ahead) if arena.coop else null

func says_collar(m: Node3D) -> String: return "[F] Pull %s out by the collar" % m.look().name
func take_collar(m: Node3D) -> void: me.reach.collar = Reach.Collar.new(me, arena.coop.mates.find_key(m))

func find_gift() -> Variant: return arena.rest if arena.rest.can_take() else null
func says_gift(_rest: Node3D) -> String: return "[F] Take the gift out of the hand"
func take_gift(rest: Node3D) -> void: rest.take()

func find_lift() -> Variant: return arena.lift if arena.lift and arena.lift.prompt() else null
func says_lift(l: Node3D) -> String: return l.prompt()
func more_lift(l: Node3D) -> Array[String]: return l.more()
func take_lift(l: Node3D) -> void: l.pulls()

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
	if me.graft.blow or me.graft2.blow or arena.collapse: # not in the way of that, and down there you have to see where you run
		return ""
	if Throat.way_to(e, me) is Vector2i:
		return "[F] Punch through, and grab the enemy" if arena.hud.learnt("punch") < 3 else ""
	return "[F] Grab the enemy by the throat" if arena.hud.learnt("throat") < TEACHES else ""

func take_throat(e: Node3D) -> void:
	Throat.new(me, e)

func find_staff() -> Variant: return Staff.finds(me, ALL.staff.near, ALL.staff.ahead)
func says_staff(_b: Node3D) -> String: return "[F] Take the staff, hand and all"
func take_staff(b: Node3D) -> void: Staff.takes(me, b)

func find_doll() -> Variant: return Doll.finds(me, ALL.doll.near, ALL.doll.ahead)
func says_doll(_b: Node3D) -> String: return "[F] Take the doll"
func take_doll(b: Node3D) -> void: Doll.takes(me, b)

func find_wings() -> Variant: return closest(Wings.lying(me), ALL.wings.near, ALL.wings.ahead) if me.fall.armed() and me.holds.free_for("strap") else null
func says_wings(_b: Node3D) -> String: return "[F] Put the wings on"
func take_wings(b: Node3D) -> void: me.wings.takes(b)

func find_ride() -> Variant: return Ride.finds(me)
func says_ride(_e: Node3D) -> String: return "[F] Climb onto the brute's back" if arena.hud.learnt("ride") < 6 else ""
func take_ride(e: Node3D) -> void: Ride.new(me, e)

func find_arm() -> Variant:
	var b: Variant = me.graft.finds(ALL.arm.near, ALL.arm.ahead)
	return null if b and me.graft.beside(b) > 0.45 and find_throat() else b # the arm or the enemy, whichever the player looks at

func says_arm(b: Node3D) -> String: return me.graft.prompt(b)
func more_arm(b: Node3D) -> Array[String]: return me.graft.quality(b)
func take_arm(b: Node3D) -> void: me.graft.next().takes(b)

func find_hose() -> Variant: return arena.hose.finds(me) if me.holds.free_for("hose") and me.fall.armed() else null
func says_hose(n: Node3D) -> String: return "[F] Take the fire hose" if not arena.hose.reel_of(n).broken else "[F] Take the nozzle"
func take_hose(n: Node3D) -> void: me.nozzle.takes(arena.hose.reel_of(n))

func find_thing() -> Variant:
	if me.holds.has("axe") or me.holds.has("club") or me.holds.has("staff") or not me.holds.free_for("lug") or not me.fall.armed():
		return null
	return arena.loose.finds(me, 1.9)
func says_thing(b: Node3D) -> String: return "[F] Take " + arena.loose.about(b.get_meta("thing", "head")).name if arena.hud.learnt("lugged") < 6 or b.linear_velocity.length() < 1 else "[F] Catch"
func take_thing(b: Node3D) -> void:
	arena.hud.learn.call("lugged")
	me.lug.takes(b)

func find_club() -> Variant: return me.graft.finds_club(ALL.club.near, ALL.club.ahead)
func says_club(_b: Node3D) -> String: return "[F] Beat enemies with this arm"
func take_club(b: Node3D) -> void: me.graft.takes_club(b)
