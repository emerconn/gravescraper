extends "res://test/test_fps.gd"
# The player's left hand: which enemies have hold of the player (every pair of holds), every gun in one hand, what F takes hold of, and holding a zombie by the throat.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_hand.gd -- hand    With the name of a function at the end, only that function.

const Holds := preload("res://game/holds.gd")
const Throat := preload("res://game/throat.gd")
const Club := preload("res://game/club.gd")

# Something that has hold of you, and nothing else.
class Holder extends RefCounted:
	var gone := false
	func let_go() -> void: gone = true

# A generator with a cord, and nothing else.
class Engine_ extends Node3D:
	const CORD := Vector3(0, 0.9, 0)
	var done := false
	var shares := [0.0]
	var rigs := []
	func pull(_i: int) -> void: pass

const PARTS := { # the suite was the longest of all, so there are three. With every new hold there are a hundred pairs more, so `hand` and `hand3` try half of the pairs each
	"hand": ["pairs"],
	"hand3": ["pairs"],
	"hand2": ["near_a_wall", "out_of_the_hands", "one_handed", "taking_hold", "by_the_throat", "whats_left", "which_target", "right_before_wall", "in_the_middle", "through_a_door"]}
func _initialize() -> void:
	var a: Node3D = await new_game(true)
	a.timer = INF
	a.wave = 1
	clear(a)
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else PARTS[OS.get_cmdline_user_args()[0]]:
		await call(part, a, a.player)
		print("TIME ", part, " ", Time.get_ticks_msec() / 1000)
	a.free()
	await finish()

func you(a, p, at := Vector3(18, 0, 20)) -> void:
	p.holds.drop("rodeo")
	for w in get_nodes_in_group("warheads"):
		w.free()
	a.carriers.loose.clear()
	p.holds.drop("ride")
	p.holds.drop("throat")
	p.holds.drop("club")
	p.holds.drop("staff")
	p.holds.drop("doll")
	for b in get_nodes_in_group("dolls"):
		b.free()
	for b in get_nodes_in_group("staffs"):
		b.free()
	p.last.stops()
	stand_at(a, p, at)
	a.alive = 50
	p.fall.how = ""
	p.fall.steady = 0.0
	p.down = false
	p.stamina = 1.0
	p.safe = -1.0

func tap(key: String, n := 2) -> void:
	Input.action_press(key)
	await frames(n)
	Input.action_release(key)

# A zombie right in front of the player, already in the player's hand.
func hold(a, p, kind := "walker", health := 100000):
	var e = dummy(a, p.position - p.basis.z * 1.4, kind)
	e.health = health
	e.max_health = health
	if kind == "floater":
		e.air = 1.0
		e.position.y += 1.9
	await frames(2)
	await tap("use")
	await frames(30)
	return e

func held(p, e) -> bool:
	return p.holds.has("throat") and p.holds.on.throat.captive == e

# --- Every pair ---

func pairs(a, p) -> void:
	var kit = p.kit
	you(a, p)
	kit.have[0] = "mech"
	await tap("kit1")
	await frames(400)
	var suit = kit.flying[0]
	check(suit.mood == "open", "there's an iron coffin")
	var engine := Engine_.new()
	engine.rigs.append(Node3D.new())
	var handle := Node3D.new()
	handle.name = "handle"
	engine.rigs[0].add_child(handle)
	engine.add_child(engine.rigs[0])
	a.game.add_child(engine)
	engine.position = Vector3(18, 0, 15)
	var box: Node3D = a.yard.stand("box", "", Vector3(18, 0, 21.6), PI, 0.0)
	await frames(70)
	var bug := func() -> Node3D:
		var l = a.Leech.new()
		l.arena = a
		l.position = p.position - p.basis.z * 2
		a.game.add_child(l)
		l.rising = 0
		p.bare = 99.0
		return l
	# Each hold, as the hold begins in the game: the hold asks first, or other code asks for the hold.
	you(a, p)
	var smith: Node3D = a.yard.stand("bench", "", p.position - p.basis.z * 1.5, p.rotation.y, 0.0)
	var starts := {
		suit = func() -> void:
			if p.holds.can_you(Holds.USE):
				suit.board(),
		floored = func() -> void: p.fall.hit("down", p.basis.z) if not p.suit else suit.rocked(p.basis.z),
		staggered = func() -> void: p.fall.hit("stagger", p.basis.z) if not p.suit else suit.rocked(p.basis.z),
		knocked = func() -> void: p.fall.knocked(p.basis.z),
		face = func() -> void:
			var l = bug.call()
			if l.can_latch():
				l.latch(),
		knife = func() -> void:
			var l = bug.call()
			if l.can_latch():
				l.latch()
				p.stab.take(l),
		fist = func() -> void:
			if p.holds.take("fist", Holder.new()):
				p.dragged = Vector3(0, 1, 0),
		rope = func() -> void:
			if p.holds.take("rope", Holder.new()):
				p.dragged = Vector3(0, -2, 1),
		leg = func() -> void:
			if p.holds.take("leg", Holder.new()):
				p.dragged = Vector3(0, -0.4, 0),
		sleeve = func() -> void: # as if there were a wall right in front of you
			var e = dummy(a, p.position - p.basis.z * 1.2)
			var out: Vector3 = -p.basis.z
			e.upset = Brink.new(e, {out = out, rim = p.position + out + Vector3.UP * 1.2, inside = p.position - out * 0.42, high = 1.2, pane = -1, over = p.position + out * 0.7 + Vector3.UP * 1.2, lies = false})
			e.upset.mood = "sways"
			e.upset.grabs(p),
		rail = func() -> void:
			p.holds.take("rail", Holder.new()),
		sewn = func() -> void:
			if p.holds.take("sewn", Holder.new()):
				p.dragged = Vector3(0, -1, 0.4),
		pocket = func() -> void:
			kit.have[0] = "drone"
			if not p.fall.helpless() and not p.hands_full() and p.holds.free_for("pocket"):
				kit.begin(0),
		bench = func() -> void: # the player's gun lies on the gunsmith's bench
			if p.holds.can_you(Holds.USE):
				smith.use(),
		soda = func() -> void:
			if p.holds.can_you(Holds.USE):
				kit.drink("skull"),
		cord = func() -> void:
			if p.holds.can_you(Holds.USE):
				kit.pull_cord(engine, 0),
		ride = func() -> void:
			var e = dummy(a, p.position - p.basis.z * 1.5, "brute")
			e.rotation.y = p.rotation.y
			if p.holds.can_you(Holds.USE):
				p.grabs.Ride.new(p, e),
		throat = func() -> void:
			var e = dummy(a, p.position - p.basis.z * 1.4)
			if p.holds.can_you(Holds.USE):
				Throat.new(p, e),
		club = func() -> void:
			if p.holds.can_you(Holds.USE):
				Club.new(p, "arm0", 0, p.global_transform),
		doll = func() -> void:
			if p.holds.can_you(Holds.USE):
				load("res://game/doll.gd").new(p, 3, p.global_transform),
		staff = func() -> void:
			if p.holds.can_you(Holds.USE):
				load("res://game/staff.gd").new(p, 0, p.global_transform),
		box = func() -> void:
			if p.holds.can_you(Holds.USE):
				box.dark = p.reach.Dark.new(a)
				p.reach.begin(box),
		jaws = func() -> void:
			if p.holds.take("jaws", p.reach):
				p.reach.shop = box
				p.reach.hole = box.hole
				p.reach.dark = p.reach.Dark.new(a)
				p.reach.how = "bitten",
		haul = func() -> void:
			if p.holds.take("haul", p.reach):
				p.reach.shop = box
				p.reach.got = {what = "arm"}
				p.reach.show_arm()
				p.reach.away = 1.0
				p.reach.how = "out",
		collar = func() -> void: p.holds.take("collar", Holder.new()),
		axe = func() -> void:
			var axe_body = a.carriers.lays("axe", Transform3D(Basis(), p.position + Vector3(0, 1, -1)), Vector3.ZERO)
			if p.holds.can_you(Holds.USE):
				axe_body.taken(true)
			else:
				axe_body.free(),
		edge = func() -> void: # the player goes over the edge
			var there: Array = p.edge.nearest()
			if not p.holds.free_for("edge"): # or your hand would lie on the parapet
				return
			p.position = there[0]
			p.edge.goes(there[1], "blow"),
		vault = func() -> void: p.holds.take("vault", Holder.new()), # over a railing (hurdle.gd)
		hurdle = func() -> void: p.holds.take("hurdle", Holder.new()),
		leap = func() -> void: p.holds.take("leap", Holder.new()), # to the other half of a floor (rift.gd)
		sled = func() -> void: # on a dead enemy who lies there (sled.gd)
			var e = dummy(a, p.position)
			e.limp()
			e.hurt(e.health)
			p.sled.arena = a
			p.sled.mounts(e),
		lug = func() -> void: # something to throw (lug.gd)
			if p.holds.can_you(Holds.USE):
				p.lug.takes(a.loose.throws(randi_range(1000, 1 << 30), "brick", 0, p.global_transform, Vector3.ZERO, Vector3.ZERO, true)),
		load = func() -> void: # and what takes both hands
			if p.holds.can_you(Holds.USE):
				p.lug.takes(a.loose.throws(randi_range(1000, 1 << 30), "sink", 0, p.global_transform, Vector3.ZERO, Vector3.ZERO, true)),
		hose = func() -> void: # the nozzle of a fire hose (nozzle.gd)
			if p.holds.can_you(Holds.USE):
				var r = a.hose.Reel.new()
				r.at = p.position + Vector3(0, 1.3, -1.5)
				r.out = Vector3.BACK
				a.hose.reels.append(r)
				p.nozzle.takes(r),
		wrist = func() -> void: p.holds.take("wrist", Holder.new()),
		stump = func() -> void:
			if p.holds.can_you(Holds.USE):
				p.graft.takes(a.Graft.out_of_nothing(a, "brute", p.position - p.basis.z * 1.4 + Vector3.UP * 0.4)),
		graft = func() -> void: # the graft is on, and takes the player's hand without F as soon as the graft can have the hand
			p.graft.puts_on_at_once("brute"),
		graft_right = func() -> void: p.holds.take("graft_right", Holder.new()), # a second brute's arm (the suite arm checks the rest)
		stump_right = func() -> void: p.holds.take("stump_right", Holder.new()),
		lifted = func() -> void: # as a friend's gravity gun has you
			p.flight.kept_out = 0.0
			p.flight.lifted(-1, p.position + Vector3.UP * 3),
		airborne = func() -> void: # the floor broke, and the player falls with the floor (freefall.gd)
			if p.holds.take("airborne", Holder.new()):
				p.dragged = Vector3(0, 0.1, 2),
		landed = func() -> void: p.fall.lands(1.0, Vector3.ZERO),
		slope = func() -> void:
			if p.holds.take("slope", Holder.new()):
				p.dragged = Vector3(0, -3, 2),
		ankle = func() -> void: p.holds.take("ankle", Holder.new()),
		gullet = func() -> void: p.holds.take("gullet", Holder.new()),
		rodeo = func() -> void: # the warhead at the edge
			if p.holds.can_you(Holds.USE) and p.grabs.Rodeo.brings(p):
				p.grabs.Rodeo.begins(p, get_nodes_in_group("warheads")[-1]),
		claw = func() -> void: p.holds.take("claw", Holder.new()),
		bad = func() -> void: p.holds.take("bad", Holder.new()),
		sawing = func() -> void: p.holds.take("sawing", Holder.new()),
		handless = func() -> void: p.holds.take("handless", Holder.new()),
		strap = func() -> void: p.holds.take("strap", Holder.new()),
		small = func() -> void: p.holds.take("small", Holder.new()), # as small as a rat (tiny.gd)
	}
	var arm := ["box", "jaws", "haul"] # one after the other, all in reach.gd
	check(starts.keys().all(func(k: String) -> bool: return k in Holds.ALL) and starts.size() == Holds.ALL.size(), "each of the holds is tried")
	var asks := ["ride", "suit", "soda", "cord", "throat", "club", "staff", "doll", "box", "bench", "axe", "stump", "lug", "load", "rodeo", "hose"] # what you do yourself, with F
	var wrong := []
	var stuck := []
	var both := 0
	var beaten := 0
	var waited := 0
	var half := int("hand3" in OS.get_cmdline_user_args())
	for first: String in starts.keys().filter(func(k: String) -> bool: return starts.keys().find(k) % 2 == half):
		for second: String in starts:
			if first == second or first in ["floored", "staggered"] and second in ["floored", "staggered"] or first in arm and second in arm: # another KABOOM
				continue
			you(a, p)
			p.holds.on.clear()
			await physics_frame
			starts[first].call()
			await physics_frame
			var had: bool = p.holds.has(first)
			var others: Dictionary = p.holds.on.duplicate()
			var could: bool = p.holds.can_you(Holds.USE) if second in asks else not p.holds.both_hands() and not p.fall.helpless() if second == "pocket" else true
			var dodges: bool = p.dodged < p.DODGE.safe # so nothing lands on your face
			starts[second].call()
			await frames(2)
			var clash: bool = p.holds.clash(first, second)
			var wins: bool = could and (not clash or Holds.ALL[second].rank > Holds.ALL[first].rank) and not (dodges and second in ["face", "knife"])
			var ok := true
			var now: Array = p.holds.now().filter(func(x: String) -> bool: return x != "knife" or p.stab.how != "slip") # the player's hands are on the way back then
			ok = had and p.holds.has(second) == wins and now.has(first) == (not clash or not wins)
			ok = ok and not now.any(func(x: String) -> bool: return now.any(func(y: String) -> bool: return p.holds.clash(x, y)))
			if wins and clash and others.has(first):
				ok = ok and (not is_instance_valid(others[first]) or others[first].how == "over" if first == "rodeo" else others[first].gone if others[first] is Holder else p.reach.how == "" if first in arm else p.edge.how == "" if first == "edge" else p.flight.how != "lifted" if first == "lifted" else others[first].over or [first, second] == ["graft", "stump"])
			if not p.holds.pulled():
				ok = ok and p.dragged == Vector3.ZERO
			both += int(wins and not clash)
			beaten += int(wins and clash)
			waited += int(not wins)
			if not ok:
				wrong.append("%s, then %s: %s has you, %s" % [first, second, now, wins])
			# And then all holds are over, and the player has both hands back
			if p.suit:
				suit.get_off()
				suit.turn_to("open")
				suit.happened[0.38] = true
			p.fall.how = ""
			if p.stab.how:
				p.stab.finish()
			clear(a)
			p.flight.ends()
			for id: String in ["graft_right", "stump_right", "fist", "rope", "leg", "sewn", "rail", "throat", "club", "staff", "doll", "collar", "sleeve", "edge", "vault", "hurdle", "leap", "wrist", "slope", "ankle", "claw", "bad", "sawing", "handless", "strap", "small", "gullet", "bench", "airborne", "sled", "lug", "load", "rodeo", "hose"] + arm:
				p.holds.drop(id)
			if p.axe: # the axe would come back out of the player's belt
				p.holds.drop("axe")
				p.axe.gone()
			kit.cancel()
			p.graft.gone()
			if "rodeo" in [first, second]: # the ride leaves the player at the parapet, and the free hand on the stone
				p.position = Vector3(18, 0, 20)
			await frames(22)
			var left: Node3D = p.hands[0].get_node("left")
			if p.holds.now() or p.leech or not p.grabbing.is_empty() or not left.visible or p.limbs.palm.visible or not p.gun.visible or p.dragged or p.one.much > 0 or not p.holds.can_you(Holds.SHOOT | Holds.USE | Holds.MOVE | Holds.HURT):
				stuck.append("%s, then %s: %s" % [first, second, p.holds.now()])
	check(wrong.is_empty(), "of every two that want you the stronger one gets you (%d together, %d let go, %d had to wait) %s" % [both, beaten, waited, wrong.slice(0, 6)])
	check(stuck.is_empty(), "and when the holds are over you have both hands again %s" % [stuck.slice(0, 6)])
	# An enemy that is gone has no hold of the player
	you(a, p)
	var ghost := Node.new()
	p.holds.take("rope", ghost)
	p.dragged = Vector3.ONE
	ghost.free()
	await frames(2)
	check(not p.holds.has("rope") and p.dragged == Vector3.ZERO, "what isn't there any more has no hold of you")
	suit.queue_free()
	kit.flying.clear()
	smith.free()
	engine.free()
	box.free()
	await frames(2)

# --- Guns ---

func one_handed(a, p) -> void:
	var bad := []
	var looks := []
	for id: String in a.Guns.ALL:
		for level in 3:
			you(a, p)
			p.guns.assign([a.Guns.make(id, level)])
			p.loadout.equip(0)
			var g: Dictionary = p.weapon()
			await frames(40)
			var usual: Transform3D = p.gun.transform
			var e = await hold(a, p)
			if not held(p, e) or p.one.much < 1:
				bad.append("%s %d: no hand for the zombie" % [id, level])
				continue
			# Exactly one hand is on the gun, the other on the zombie's throat, and both arms reach
			if p.hands[0].get_node("left").visible or not p.limbs.palm.visible or p.hands.size() > 1 and p.one.away < 1:
				looks.append("%s %d has too many hands" % [id, level])
			for side in 2:
				var hand: Node3D = p.limbs.hand_of(side)
				var fore: Node3D = p.limbs.arms[side][1]
				var wrist: Vector3 = hand.global_transform * Vector3.ZERO
				if not fore.visible or fore.global_position.distance_to(wrist) > 0.34 or fore.scale.z > 1.12:
					looks.append("%s %d: arm %d is %.2f too long" % [id, level, side, fore.scale.z])
			# Something to shoot at, past the held zombie
			var other = dummy(a, p.position - p.basis.z * (3.5 if id != "bow" else 2.1) + p.basis.x * 0.25)
			await frames(5)
			var ammo: int = g.ammo
			var before: int = other.health
			var far := 0.0
			var ways := []
			for k in 60:
				if k % 30 == 0:
					Input.action_press("shoot")
				if k % 30 == 24:
					Input.action_release("shoot")
				await physics_frame
				far = maxf(far, p.one.arm.at.length())
				ways.append(p.aim_way())
			Input.action_release("shoot")
			var shot: bool = g.ammo < ammo or p.heat > 0 or id in ["scythe", "bow"] and other.health < before
			if not shot:
				bad.append("%s %d doesn't fire" % [id, level])
			if id not in ["pistol", "scythe", "bow", "crossbow"] and far < 0.05:
				bad.append("%s %d doesn't kick" % [id, level])
			if not held(p, e) or e.health < 100000 and not g.stats.has("blast") and not g.stats.has("fuse") and id != "freeze": # what bursts next to the held zombie hurts the held zombie
				bad.append("%s %d hits the zombie you're holding %s %d" % [id, level, held(p, e), e.health])
			# No reloading, except a pistol
			if g.stats.mag and not g.stats.has("heat"):
				g.ammo = mini(g.ammo, g.stats.mag - 1)
				await tap("reload")
				await frames(3)
				if (p.reloading > 0) != (id == "pistol"):
					bad.append("%s %d: reloading %.1f" % [id, level, p.reloading])
				if id == "pistol":
					var secs: float = p.reload_time
					await frames(int(secs * 60) + 4)
					if g.ammo != g.stats.mag or secs <= g.stats.reload:
						bad.append("%s %d isn't reloaded (%d)" % [id, level, g.ammo])
			# And back
			p.holds.drop("throat")
			clear(a)
			a.alive = 50
			await frames(90)
			if p.reloading > 0:
				await frames(int(p.reloading * 60) + 5)
			var hidden: Array = p.hands[0].get_children().filter(func(n: Node3D) -> bool: return not n.visible and n.name not in ["fresh", "mag", "fan0", "fan1", "links", "gore", "ash", "black"]).map(func(n: Node3D) -> String: return String(n.name))
			if hidden.has("left") and p.hands.size() > 1:
				hidden.erase("left")
			if p.one.much > 0 or p.one.arm.at.length() > 0.01 or hidden or p.hands.size() > 1 and not p.hands[1].visible or p.gun.transform.origin.distance_to(usual.origin) > 0.06 and id != "bow":
				looks.append("%s %d isn't back in both hands: %s %.2f" % [id, level, hidden, p.gun.transform.origin.distance_to(usual.origin)])
	check(bad.is_empty(), "every gun fires with one hand, and only a pistol can be reloaded %s" % [bad.slice(0, 8)])
	check(looks.is_empty(), "one hand is on the gun and the other on the zombie's throat, and after that the gun is in both hands again %s" % [looks.slice(0, 8)])
	# What makes the guns different
	var kicks := {}
	for id: String in ["pistol", "revolver", "sawed_off", "minigun"]:
		you(a, p)
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		await frames(30)
		await hold(a, p)
		await frames(30)
		var low: float = p.one.arm.at.x
		var most := low
		var back: float = p.position.z
		for k in 70:
			if k == 0 or id == "minigun":
				Input.action_press("shoot")
			if k == 6 and id != "minigun":
				Input.action_release("shoot")
			await physics_frame
			most = maxf(most, p.one.arm.at.x)
		Input.action_release("shoot")
		kicks[id] = [low, most, absf(p.position.z - back)]
		clear(a)
	check(kicks.revolver[1] > 0.45 and kicks.pistol[1] < 0.15, "a revolver kicks to the sky (%.2f rad) and a pistol doesn't (%.2f)" % [kicks.revolver[1], kicks.pistol[1]])
	check(kicks.sawed_off[1] > 0.4 and kicks.sawed_off[2] > 0.25, "a sawed-off throws you back (%.2f m)" % kicks.sawed_off[2])
	check(kicks.minigun[0] < -0.55 and kicks.minigun[1] > -0.1, "the minigun hangs down until the minigun has climbed up (%.2f to %.2f)" % [kicks.minigun[0], kicks.minigun[1]])
	# A pair: one hits
	you(a, p)
	p.guns.assign([a.Guns.make("pistol", 1)])
	p.loadout.equip(0)
	await frames(30)
	await hold(a, p)
	var left_fired := false
	for k in 5:
		await click()
		left_fired = left_fired or p.recoil[1] > 0
	check(not left_fired, "of a pair only the right one fires")
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	clear(a)

# --- F ---

func taking_hold(a, p) -> void:
	you(a, p)
	a.hud.known = {}
	var e = dummy(a, p.position - p.basis.z * 1.5)
	await frames(2)
	check(p.grabs.what == "throat" and p.grabs.tag().begins_with("[F]"), "the first time a tag tells you (%s)" % p.grabs.tag())
	a.hud.known = {throat = 99}
	await frames(2)
	check(p.grabs.what == "throat" and p.grabs.tag() == "", "and later the tag doesn't")
	var ok := true
	for off: Vector3 in [Vector3(0, 0, -2.4), Vector3(1.4, 0, 0), Vector3(0, 0, 1.2), Vector3(0, 2, -1.2)]:
		e.position = p.position + p.basis * off
		await frames(1)
		ok = ok and p.grabs.what == ""
	check(ok, "only right in front of you, within arm's reach")
	var kinds := []
	for kind: String in ["brute", "gargoyle"]:
		clear(a)
		var big = dummy(a, p.position - p.basis.z * 1.5, kind)
		await frames(1)
		if p.grabs.what:
			kinds.append(kind)
	check(kinds.is_empty(), "no player holds an enemy of the wrong kinds %s" % [kinds])
	# A shop comes first, if the shop has something for the player
	clear(a)
	a.alive = 50
	e = dummy(a, p.position - p.basis.z.rotated(Vector3.UP, 0.45) * 1.15)
	var crate = a.yard.stand("ammo", "", a.level.to_local(p.position - p.basis.z * 1.55), p.rotation.y, 0)
	a.cash = 100000
	p.weapon().reserve = 0
	await frames(60)
	check(a.shop == crate and p.grabs.what == "shop", "what you can buy comes first (%s)" % p.grabs.tag())
	await tap("use")
	await frames(2)
	check(p.weapon().reserve > 0 and not p.holds.has("throat"), "F buys the ammo")
	check(p.grabs.what == "throat", "and when there's nothing more to buy, F is for the zombie's throat")
	crate.free()
	clear(a)
	# A little too early still counts
	a.alive = 50
	e = dummy(a, p.position - p.basis.z * 2.3)
	await tap("use")
	await frames(3)
	e.position = p.position - p.basis.z * 1.5
	await frames(4)
	await tap("use")
	check(held(p, e), "F a moment too early still counts, and pressing F twice doesn't let go again")
	clear(a)
	await frames(3)
	check(not p.holds.has("throat") and not p.limbs.place.is_valid(), "and if the zombie is gone your hand is free")

# --- The zombie's throat ---

func by_the_throat(a, p) -> void:
	# The held zombie goes where the player goes
	you(a, p)
	var from: Vector3 = p.position
	var e = await hold(a, p)
	check(held(p, e) and e.position.distance_to(p.position) < 1.1 and p.limbs.palm.visible, "F, and you have the zombie by the throat (%.2f m from you)" % e.position.distance_to(p.position))
	Input.action_press("forward")
	Input.action_press("sprint")
	var gap := 0.0
	var fist := 0.0
	var slides := []
	for k in 60:
		await physics_frame
		gap = maxf(gap, Vector2(e.position.x - p.position.x, e.position.z - p.position.z).length())
		var throat: Vector3 = e.pieces[1].node.global_position
		fist = maxf(fist, throat.distance_to(p.limbs.palm.global_position))
		slides.append(e.spots[0])
	Input.action_release("sprint")
	Input.action_release("forward")
	var walked: float = p.position.distance_to(from)
	check(walked > 1.8 and walked < 3.2 and gap < 1.1 and fist < 0.2, "you walk at half speed and the zombie comes along (%.1f m in a second, never more than %.2f m away, your fist %.2f m from the zombie's neck)" % [walked, gap, fist])
	var steps := {}
	for s: Vector3 in slides:
		steps[s.snapped(Vector3.ONE * 0.02)] = true
	check(steps.size() < 12, "the zombie's feet step along and don't slide (%d places in a second)" % steps.size())
	for k in 40: # right round
		p.rotation.y += PI / 40
		await physics_frame
	await frames(20)
	var to: Vector3 = p.basis.inverse() * (e.position - p.position)
	check(held(p, e) and to.z < -0.5 and absf(to.x) < 0.8, "and turns with you %s" % to)
	# The zombie's weight pulls at the player's arm, and nothing trembles (the user called that fake)
	var spots := []
	await frames(30)
	for k in 180:
		await process_frame
		spots.append(p.camera.global_transform.affine_inverse() * p.limbs.palm.global_position)
	var jerks := []
	for k in range(1, spots.size() - 1):
		jerks.append((spots[k + 1] - spots[k] * 2 + spots[k - 1]).length() * 1000)
	jerks.sort()
	var goes: float = spots.map(func(v: Vector3) -> float: return v.distance_to(spots[0])).max() * 1000
	check(jerks[int(jerks.size() * 0.9)] < 9 and jerks[-1] < 90 and goes > 8, "your fist goes with the zombie (%.0f mm) and doesn't shake (%.1f mm, %.1f at most)" % [goes, jerks[int(jerks.size() * 0.9)], jerks[-1]])
	# The held zombie takes the blows from ahead
	p.holds.on.throat.claw = 9.0
	p.holds.on.throat.next_claw = INF # the zombie's free hand hurts the player now and then, and has a separate test below
	var hp: int = p.health
	var pieces: int = e.pieces.filter(func(x: Dictionary) -> bool: return x.has("gone")).size()
	for k in 3:
		p.safe = 0
		p.hurt(12, p.position - p.basis.z * 2)
		await frames(3)
	var lost: int = e.pieces.filter(func(x: Dictionary) -> bool: return x.has("gone")).size() - pieces
	check(p.health == hp and lost >= 3 and held(p, e), "blows from ahead hit the zombie, and take pieces off (%d gone)" % lost)
	p.safe = 0
	p.hurt(12, p.position + p.basis.z * 2)
	check(p.health < hp, "and blows from behind hit you")
	hp = p.health
	p.safe = 0
	p.hurt(12, p.position + p.basis.x * 2)
	check(p.health < hp, "and from the side")
	# Acid
	hp = p.health
	p.safe = 0
	var orb = a.Enemy.Orb.new()
	orb.arena = a
	orb.position = p.position - p.basis.z * 5 + Vector3.UP * 1.4
	orb.aim(p.position + Vector3.UP * 1.1 + p.holds.on.throat.way() * 0.4, 9.0)
	a.game.add_child(orb)
	var torn: int = p.holds.on.throat.torn
	await until(func() -> bool: return not p.holds.has("throat") or p.holds.on.throat.torn > torn, 2.0)
	check(p.health == hp and (not p.holds.has("throat") or p.holds.on.throat.torn > torn), "acid too (%d of %d health, %d torn off)" % [p.health, hp, p.holds.on.throat.torn - torn if p.holds.has("throat") else -1])
	# Over the player's head the zombie is an umbrella
	for up: bool in [false, true]:
		you(a, p)
		e = await hold(a, p)
		p.camera.rotation.x = 1.2 if up else 0.0
		await frames(30)
		p.health = 100
		p.safe = -1
		torn = p.holds.on.throat.torn
		p.hurt(10, p.position + Vector3.UP * 4)
		check((p.health == 100 and p.holds.on.throat.torn > torn) == up, "what comes from above hits %s" % ("the zombie you hold over your head" if up else "you"))
		p.camera.rotation.x = 0
	# Held over a hot grate the zombie burns
	you(a, p)
	e = await hold(a, p, "walker", 80)
	var grates = a.Vents.new()
	grates.arena = a
	grates.position = e.position
	a.game.add_child(grates)
	grates.scorch(Vector3.ZERO, Vector3.ONE * 50)
	check(held(p, e) and p.smith.fires.any(func(f: Array) -> bool: return is_same(f[0], e)), "held over a hot grate the zombie is a torch")
	p.smith.fires.clear()
	grates.free()
	# The held zombie's limbs are no medicine
	you(a, p)
	e = await hold(a, p)
	p.perks.append("drinker")
	p.health = 50
	for k in 3:
		p.safe = 0
		p.hurt(12, p.position - p.basis.z * 2)
		await frames(3)
	check(p.health == 50, "and what enemies tear off the zombie doesn't heal you")
	p.perks.erase("drinker")
	# Your own shots
	you(a, p)
	p.guns.assign([a.Guns.make("rifle")])
	p.loadout.equip(0)
	await frames(30)
	e = await hold(a, p)
	var throat: RefCounted = p.holds.on.throat
	var whole: float = e.pieces[1].get("left", 1.0)
	throat.shot_through(p.camera.global_position, (e.pieces[1].mesh.global_position - p.camera.global_position).normalized(), p.weapon().stats)
	await frames(3)
	check(e.pieces[1].get("left", 1.0) < whole and held(p, e), "shoot through the zombie's face, and there's a hole in the face")
	var across := {}
	for id: String in ["pistol", "revolver", "smg", "rifle", "nail_gun"]:
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		await frames(60)
		var n := 0
		for k in 90:
			await physics_frame
			var met: Dictionary = e.struck(p.camera.global_position, p.aim_way())
			n += int(met and met.piece < 2) # the zombie's hand comes across now and then, and the player may shoot the hand off
		across[id] = n * 100 / 90
	check(held(p, e) and across.values().max() <= 35, "but the zombie's face and chest are seldom in the way while you stand still (%% of the time: %s)" % across)
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	await frames(30)
	you(a, p)
	e = await hold(a, p)
	# Until there's nothing left of the zombie
	var blows := 0
	while p.holds.has("throat") and blows < 30:
		p.safe = 0
		p.hurt(12, p.position - p.basis.z * 2)
		await frames(3)
		blows += 1
	check(p.holds.has("club") and p.holds.on.club.still() and e.health <= 0, "until all you're holding is an arm (%d more blows)" % blows)
	# How long one lasts
	var many := []
	for k in 6:
		you(a, p)
		e = await hold(a, p)
		var n := 0
		while p.holds.has("throat") and n < 40:
			p.safe = 0
			p.hurt(12, p.position - p.basis.z * 2)
			await frames(2)
			n += 1
		many.append(n)
		p.holds.drop("throat")
		p.holds.drop("club")
		clear(a)
		await frames(2)
	check(many.min() >= 4 and many.max() <= 14, "a held zombie takes some blows before the zombie comes apart %s" % [many])
	# V
	you(a, p)
	e = await hold(a, p)
	var behind = dummy(a, p.position - p.basis.z * 3.2)
	await frames(2)
	await tap("melee")
	var fast := 0.0
	for k in 20:
		await physics_frame
		if e.parts:
			fast = maxf(fast, Vector2(e.parts[0].linear_velocity.x, e.parts[0].linear_velocity.z).length())
	await frames(10)
	check(not p.holds.has("throat") and fast > 12 and e.position.distance_to(p.position) > 3, "V kicks the zombie off (%.0f m/s)" % fast)
	check(not behind.parts.is_empty(), "into the zombie behind")
	# In a hurry
	you(a, p)
	e = dummy(a, p.position - p.basis.z * 1.4)
	await frames(2)
	await tap("use")
	await tap("melee")
	await frames(30)
	check(not p.holds.has("throat") and e.position.distance_to(p.position) > 2.5, "F and V right after each other: grabbed and kicked off")
	# You jump
	you(a, p)
	e = await hold(a, p)
	await tap("jump")
	await frames(3)
	check(not p.holds.has("throat") and p.velocity.y > 1, "Space drops the zombie, and you jump")
	await frames(50)
	# Over the edge
	you(a, p, a.cell_center(a.area.position.x + 8, a.area.position.y) + Vector3(0, 0, 2.0))
	p.rotation.y = 0
	e = await hold(a, p)
	await tap("melee")
	await frames(90)
	check(not is_instance_valid(e) or e.position.y < -2, "or over the edge")
	# Or walked there, and let go
	you(a, p, a.cell_center(a.area.position.x + 8, a.area.position.y) + Vector3(0, 0, 3.0))
	p.rotation.y = 0
	e = await hold(a, p)
	Input.action_press("forward")
	await frames(70)
	Input.action_release("forward")
	a.hud.known = {}
	check(p.grabs.tag() == "[F] Tip the enemy over the edge", "at the edge the tag says so (%s)" % p.grabs.tag())
	await tap("use")
	await frames(110)
	check(not is_instance_valid(e) or e.position.y < -2, "walked to the edge and let go, the zombie goes over")
	# F again
	you(a, p)
	e = await hold(a, p)
	await tap("use")
	await frames(30)
	check(not p.holds.has("throat") and e.health > 0 and e.position.distance_to(p.position) < 2.6 and not e.parts.is_empty(), "F again drops the zombie at your feet (%.1f m)" % e.position.distance_to(p.position))
	await until(func() -> bool: return e.parts.is_empty() and e.getting_up <= 0, 8.0)
	check(e.parts.is_empty() and e.clutch == null and e.collision_layer == a.ENEMY and e.body.transform.origin == Vector3.ZERO, "and the zombie gets up again")
	await tap("use")
	await frames(2)
	# The player isn't safe behind the held zombie
	you(a, p)
	e = await hold(a, p)
	e.damage = 14
	hp = p.health
	await frames(60 * 6)
	check(held(p, e) and p.health < hp and p.health >= hp - 25, "the zombie's other hand gets at you if you wait too long (%d health)" % (hp - p.health))
	e.sever(8, Vector3.ZERO)
	p.health = 100
	await frames(60 * 6)
	check(p.health == 100, "unless the zombie has no other hand")
	# A brute
	you(a, p)
	e = await hold(a, p)
	p.safe = 0
	p.hurt(60, p.position - p.basis.z * 2)
	await frames(20)
	check(not p.holds.has("throat") and p.health == 100 and e.position.distance_to(p.position) > 1.5, "a brute tears the zombie out of your hand")
	# Under the zombie's chin
	for id: String in ["pistol", "sawed_off", "crossbow", "tesla"]:
		you(a, p)
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		await frames(30)
		e = await hold(a, p, "walker", 60)
		behind = dummy(a, p.position - p.basis.z * 2.4)
		Input.action_press("aim")
		await frames(20)
		var there: bool = p.holds.on.throat.ready()
		await click()
		Input.action_release("aim")
		await frames(3)
		check(there and e.health <= 0 and not p.holds.has("throat") and behind.lost > 0, "%s: with your gun under the zombie's chin the zombie dies of one shot, and the zombie behind can't see" % id)
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	# Walls
	a.tower_seed = 1
	you(a, p, a.cell_center(a.area.position.x + 8, a.area.position.y) + Vector3(0, 0, 3.5))
	p.rotation.y = 0
	e = await hold(a, p)
	Input.action_press("forward")
	await frames(120)
	var wall: Dictionary = a.ray(p.position + Vector3.UP * 0.6, p.position + Vector3.UP * 0.6 + Vector3.FORWARD * 4, a.WORLD)
	var closes := [] # for a second, because the zombie sways and snaps at the player: 9 to 27 cm
	var yours := 9.0
	for i in 60:
		await physics_frame
		closes.append(e.position.z - wall.position.z)
		yours = minf(yours, p.position.z - wall.position.z)
	Input.action_release("forward")
	closes.sort()
	check(held(p, e) and closes[30] > 0.13 and closes[0] > 0.0 and yours > 0.7, "with the zombie's back to a wall the zombie stays out of the wall, and you give way (%.2f m, %.2f at least, you %.2f)" % [closes[30], closes[0], yours])
	clear(a)

func until(what: Callable, most: float) -> bool:
	for i in int(most * 60):
		if what.call():
			return true
		await physics_frame
	return false

# --- What's left of the zombie ---

func whats_left(a, p) -> void:
	for part: String in ["arm0", "head"]:
		you(a, p)
		p.guns.assign([a.Guns.make("rifle")])
		p.loadout.equip(0)
		await frames(30)
		var club := Club.new(p, part, 0, p.camera.global_transform.translated_local(Vector3(-0.4, -0.3, -0.7)))
		await frames(30)
		var at: Vector3 = p.camera.global_transform.affine_inverse() * club.upper.global_position
		check(p.holds.has("club") and p.limbs.palm.visible and at.x < -0.25 and at.length() < 1.0, "%s: you hold the club at your side, and see past the club %s" % [part, at])
		var worn := []
		for k in Club.WORN + 1:
			clear(a)
			var e = dummy(a, p.position - p.basis.z * 1.9)
			club.slapped = 9.0
			await tap("melee")
			await frames(20)
			worn.append([e.health < 100000, Club.worn_of(club.code), p.holds.has("club")])
		check(worn == [[true, 1, true], [true, 2, true], [true, 3, true], [true, 3, false]], "%s: V slaps zombies with the club until the club breaks %s" % [part, worn])
		check(not is_instance_valid(club.upper) and not p.limbs.place.is_valid(), "%s: and then your hand is free" % part)
	# R
	you(a, p)
	p.weapon().ammo = 5
	await frames(20)
	Club.new(p, "arm1", 4, p.camera.global_transform)
	await frames(30)
	await tap("reload")
	await until(func() -> bool: return p.reloading > 0, 1.0)
	check(not p.holds.has("club") and p.reloading > 0, "R drops the club and reloads")
	p.reloading = 0
	# The next one
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	await frames(30)
	Club.new(p, "arm1", 4, p.camera.global_transform)
	var e = dummy(a, p.position - p.basis.z * 1.4)
	await frames(30)
	await tap("use")
	await frames(20)
	check(held(p, e), "F drops the club for the next zombie")
	# With no zombie near the club stays in the player's hand, until the player keeps V down
	you(a, p)
	Club.new(p, "arm1", 4, p.camera.global_transform)
	await frames(30)
	await tap("use")
	await frames(30)
	check(p.holds.has("club"), "a tap of F with no zombie near leaves the club in your hand")
	Input.action_press("melee")
	await frames(30)
	Input.action_release("melee")
	check(not p.holds.has("club"), "and V kept down drops the club")
	# The player can jump and dodge with the club
	you(a, p)
	Club.new(p, "arm1", 4, p.camera.global_transform)
	await frames(20)
	await tap("jump")
	await frames(3)
	check(p.holds.has("club") and p.velocity.y > 1, "you can jump with the club")
	await frames(50)
	await tap("dodge")
	check(p.holds.has("club") and p.dodging > 0, "and dodge")
	await frames(60)
	p.holds.drop("club")

# F is only for what's right before the player: the front, close up, with the player looking at the front (the user bought things from behind, and things the user never meant).
func right_before_wall(a, p) -> void:
	var wrong := []
	var tried := {}
	for n: int in [2, 3, 4, 6, 8, 9, 11, 14]:
		you(a, p)
		a.go_to_floor(n)
		a.timer = INF
		a.to_spawn = 0
		await frames(4)
		if n in [3, 8, 14]: # and everything for sale once the wave is over
			clear(a)
			a.alive = 0
			over_at_once(a)
			await frames(230)
		clear(a)
		a.alive = 50
		a.cash = 0
		for s in get_nodes_in_group("shops"):
			if s.get_parent() != a.level or s.is_queued_for_deletion() or s.waits:
				continue
			tried[s.kind] = tried.get(s.kind, 0) + 1
			var deep: float = s.FRONTS[s.kind][1]
			var half: float = s.FRONTS[s.kind][0]
			var at := func(x: float, z: float) -> Vector3: return s.to_global(Vector3(x, 0, z)) * Vector3(1, 0, 1) + Vector3.UP * (a.floor_y(n) + 0.05)
			var there := {
				front = [at.call(0, deep + 0.8), 0.0, -0.2, true], aside = [at.call(half * 0.7, deep + 0.9), 0.3, -0.1, true],
				behind = [at.call(0, -deep - 0.7), PI, -0.2, false], behind_too = [at.call(0, -deep - 0.7), 0.0, -0.2, false],
				stand_side = [at.call(half + 0.7, 0), PI / 2, -0.2, false], far = [at.call(0, deep + 1.9), 0.0, -0.2, false],
				turned = [at.call(0, deep + 0.8), PI * 0.6, -0.2, false], away = [at.call(0, deep + 0.8), PI, -0.2, false], at_your_feet = [at.call(0, deep + 0.9), 0.0, -1.35, false],
			}
			for how: String in there:
				p.position = there[how][0]
				p.velocity = Vector3.ZERO
				p.rotation.y = s.global_rotation.y + there[how][1]
				p.camera.rotation.x = there[how][2]
				p.head.position = Vector3(0, p.EYES, 0)
				if (s.before_you() < INF) != there[how][3]:
					wrong.append([n, s.kind, how])
			# There has to be room for you there
			var ask := PhysicsShapeQueryParameters3D.new()
			ask.shape = CapsuleShape3D.new()
			ask.shape.radius = 0.36
			ask.shape.height = 1.5
			ask.transform.origin = at.call(0, deep + 0.8) + Vector3.UP * 0.95
			ask.collision_mask = a.WORLD
			if p.get_world_3d().direct_space_state.intersect_shape(ask, 1):
				wrong.append([n, s.kind, "no room before the stand"])
	p.camera.rotation.x = 0
	check(wrong.is_empty() and tried.size() >= 9, "you only buy from right before the stand, whatever the stand is %s %s" % [tried, wrong.slice(0, 8)])
	# A zombie between the player and a stand: F is for the zombie
	a.go_to_floor(1)
	a.timer = INF
	a.to_spawn = 0
	await frames(4)
	you(a, p)
	a.alive = 50
	a.cash = 100000
	p.weapon().reserve = 0
	var crate = a.yard.stand("ammo", "", a.level.to_local(p.position - p.basis.z * 1.55), p.rotation.y, 0)
	await frames(60)
	check(p.grabs.what == "shop", "a crate of ammo right before you")
	var e = dummy(a, p.position - p.basis.z * 0.9)
	await frames(2)
	check(p.grabs.what == "throat", "and a zombie between you and the crate")
	e.position = p.position - p.basis.z * 1.2
	var other = dummy(a, p.position - p.basis.z.rotated(Vector3.UP, 0.7) * 0.9)
	await frames(2)
	check(p.grabs.what == "throat" and p.grabs.target == e, "also with another zombie nearer, at your side: F takes the zombie you look at")
	clear(a)
	a.alive = 50
	p.position = crate.position + crate.global_basis.z * (0.27 + 0.45) # as near as you get
	p.camera.rotation.x = -1.3
	await frames(3)
	check(p.grabs.what == "shop", "up against the crate you look down at the crate")
	p.camera.rotation.x = 0
	crate.free()
	clear(a)

# --- The gun never sinks into a wall (near.gd) ---

# How many things under some nodes the graphics chip takes for nearer than the things are, and how many there are.
func twins(all: Array) -> Array:
	var many := [0, 0]
	for root: Node in all:
		for m: Node in [root] + root.find_children("*", "GeometryInstance3D", true, false):
			var looks := [m.material_override] if (m is MeshInstance3D or m is MultiMeshInstance3D) and m.material_override else []
			if m is MeshInstance3D and not looks:
				looks = range(m.mesh.get_surface_count()).map(func(i: int) -> Material: return m.get_active_material(i))
			for look: Material in looks:
				many[0] += int("Z_CLIP_SCALE" in look.shader.code if look is ShaderMaterial else look.use_z_clip_scale)
				many[1] += 1
	return many

func near_a_wall(a, p) -> void:
	you(a, p)
	var stands := Vector3(18, 0, 20)
	var wrong := []
	var things := Node3D.new()
	a.game.add_child(things)
	var post := func(on: bool, at := Vector3(0.32, 1.5, -0.66)) -> void: # a doorpost right before the gun
		for old in things.get_children():
			old.free()
		if on:
			a.box(things, stands + p.basis * at, Vector3(0.36, 3, 0.4), a.matte(Color.GRAY))
	for id: String in a.Guns.ALL:
		post.call(false)
		clear(a)
		stand_at(a, p, stands)
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		await frames(40)
		var mine: Array = p.hands + [p.fire] + p.limbs.arms[0]
		if twins(mine)[0]:
			wrong.append([id, "with nothing near", twins(mine)])
		post.call(true)
		await frames(3)
		var now := twins(mine)
		if now[0] != now[1] or now[1] < 6:
			wrong.append([id, "before a post", now])
		if p.hands.size() == 1 and p.limbs.palm.visible == false and twins(p.limbs.arms[1])[0] != twins(p.limbs.arms[1])[1]:
			wrong.append([id, "the left arm on the gun", twins(p.limbs.arms[1])])
		await frames(20) # until the shadow has looked for new pieces
		if twins(p.find_children("*", "Node3D", false, false).filter(func(n: Node) -> bool: return n.get_script() == a.Player.Shade))[0]:
			wrong.append([id, "a shadow with a separate shader"])
		var other: Node3D = a.Guns.model(id) # on a rack
		if twins([things, other])[0]:
			wrong.append([id, "the wall, or the same gun on a rack"])
		other.free()
	check(wrong.is_empty(), "with a post right before the gun every gun, both gloves, the sleeves and the fire lie before the post, and nothing else does %s" % [wrong.slice(0, 6)])
	post.call(false)
	await frames(40)
	check(twins(p.hands + p.limbs.arms[0])[0] == 0 and p.near.worn.is_empty(), "and all is as before once the player has gone")
	# What the player holds in the world is before the glove
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	await frames(60)
	var e = dummy(a, p.position - p.basis.z * 0.85)
	await until(func() -> bool: return p.limbs.landed, 3)
	check(p.limbs.on == "zombie" and twins(p.hands)[0] > 0 and twins(p.limbs.arms[1] + [p.limbs.palm])[0] == 0, "a zombie the player holds off: the gun lies before the zombie, and the left glove doesn't (%s, %s of the gun, %s of the arm)" % [p.limbs.on, twins(p.hands), twins(p.limbs.arms[1] + [p.limbs.palm])])
	e.position = p.position - p.basis.z * 1.0
	Throat.new(p, e)
	await frames(5)
	check(p.holds.has("throat") and twins(p.hands + p.limbs.arms[0] + [p.limbs.palm])[0] == 0, "with a zombie by the throat nothing does, because the gun is under the zombie's chin")
	p.holds.drop("throat")
	clear(a)
	# What the player carries in the left hand
	post.call(true, Vector3(-0.3, 1.5, -0.62))
	Club.new(p, "arm1", 4, p.camera.global_transform)
	await frames(30)
	var club = p.holds.on.get("club")
	var arm := twins([club.upper, club.fore, p.limbs.palm] + p.limbs.arms[1]) if club else [0, 1]
	check(arm[0] == arm[1], "a zombie's arm in the left hand lies before a post, too (%d of %d)" % arm)
	p.holds.drop("club")
	# A magazine that flies away is an ordinary thing
	p.weapon().ammo = 0
	await tap("reload")
	var flew := []
	for i in 90:
		await physics_frame
		for b in get_nodes_in_group("gibs"):
			if b not in flew:
				flew.append(b)
	check(flew.size() > 0 and twins(flew.filter(func(b: Variant) -> bool: return is_instance_valid(b)))[0] == 0 and twins(p.hands)[0] > 0, "and the magazine that falls out of the gun is before the post only when the magazine really is (%d)" % flew.size())
	things.free()
	clear(a)
	# Nothing that belongs on a gun or into the hands is forgotten, or the thing would vanish behind the gun
	var all := {}
	for fit: String in a.Guns.FITS:
		all[fit] = a.Guns.model(a.Guns.FITS[fit].gun, 2, true, fit)
	for id: String in a.Guns.ALL:
		all[id + " with every part"] = a.Guns.model(id)
		var parts := {}
		for part: String in a.Guns.Extras.Sets.of(id):
			parts[part] = part
		a.Guns.Extras.put_on(all[id + " with every part"], id, parts)
	for id: String in a.Player.Kit.ALL:
		all[id] = a.Player.Kit.model(id)
	for id: String in a.Player.Kit.Soda.sold():
		all[id + " can"] = a.Player.Kit.Soda.can(id)
	var forgotten := {}
	for id: String in all:
		a.Player.Near.puts_on([all[id]])
		var many := twins([all[id]])
		if many[0] != many[1] or not many[1]:
			forgotten[id] = many
		all[id].free()
	check(forgotten.is_empty() and all.size() > 45, "every attachment, every part, every thing out of a pocket and every can has a twin (%d) %s" % [all.size(), forgotten])

# Whatever leaves the player's hands near a wall is an ordinary thing again, or the thing would be seen through every wall. And a hand that is in something, or on something, stays there.
func out_of_the_hands(a, p) -> void:
	you(a, p)
	p.guns.assign([a.Guns.make("rifle")])
	p.loadout.equip(0)
	var wall := Node3D.new()
	a.game.add_child(wall)
	a.box(wall, p.position + p.basis * Vector3(0, 1.5, -0.95), Vector3(2, 3, 0.4), a.matte(Color.GRAY))
	await frames(60)
	check(p.near.wearing.size() > 0, "the player stands right before a wall")
	Club.new(p, "head", 4, p.camera.global_transform)
	await frames(40)
	var held: int = twins([p.holds.on.club.upper])[0]
	p.holds.drop("club")
	await frames(10)
	var lies := get_nodes_in_group("gibs").filter(func(b: Variant) -> bool: return is_instance_valid(b))
	check(held > 1 and lies.size() > 0 and twins(lies)[0] == 0, "a zombie's head that the player drops there has ordinary eyes (%d in the hand, %d lies there)" % [held, lies.size()])
	p.graft.puts_on_at_once("brute")
	await frames(40)
	held = twins(p.near.in_left_hand())[0]
	p.graft.falls_off(Vector3(0, 3, 0))
	await frames(10)
	lies = get_nodes_in_group("gibs").filter(func(b: Variant) -> bool: return is_instance_valid(b))
	check(held > 1 and lies.size() > 1 and twins(lies)[0] == 0, "and so is a brute's arm that falls off there (%d on the player, %d lie there)" % [held, lies.size()])
	# Open hands come for the fists while the player drinks
	p.kit.drink(p.Kit.Soda.sold()[0])
	await until(func() -> bool: return p.kit.t > p.Kit.Soda.PRESSED + 0.1, 4)
	var palms := twins(p.grabbing)
	check(p.kit.how == "soda" and palms[0] == palms[1] and palms[1] > 2, "the open hands that crush a can lie before the wall (%d of %d)" % palms)
	await until(func() -> bool: return p.kit.how == "", 4)
	# A flare that catches fire in the hand
	p.kit.have[0] = "apache"
	await frames(30)
	await tap("kit1")
	await until(func() -> bool: return p.kit.t > 0.6, 3)
	var burns := twins([p.kit.prop]) if is_instance_valid(p.kit.prop) else [0, 1]
	check(burns[0] == burns[1] and burns[1] > 4, "the fire of a flare in the hand lies before the wall (%d of %d)" % burns)
	await until(func() -> bool: return p.kit.how == "", 4)
	clear(a)
	wall.free()
	await frames(60)
	# Into the iron coffin
	p.kit.have[0] = "mech"
	await tap("kit1")
	await until(func() -> bool: return p.kit.flying.size() > 0 and is_instance_valid(p.kit.flying[-1]) and p.kit.flying[-1].get("mood") == "open", 12)
	var coffin = p.kit.flying[-1]
	p.position = coffin.position + Vector3(0, 0, 1.15)
	p.rotation.y = 0
	await frames(30)
	var before: int = p.near.wearing.size()
	coffin.board()
	await frames(30)
	check(before > 0 and p.suit == coffin and twins(p.limbs.arms[0] + p.limbs.arms[1])[0] == 0, "at the levers of the iron coffin the sleeves are ordinary sleeves (%d wore twins before)" % before)
	coffin.free()
	p.suit = null
	you(a, p)

# --- What kind the held enemy is ---

func which_target(a, p) -> void:
	# A spitter spits where you look
	you(a, p)
	var e = await hold(a, p, "spitter")
	var crowd := []
	for k in 3:
		crowd.append(dummy(a, p.position - p.basis.z * 6 + p.basis.x * (k - 1) * 0.8))
	await until(func() -> bool: return crowd.any(func(o: Node3D) -> bool: return o.health < 100000), 4.0) # the breath in, and six metres through the air
	check(held(p, e) and e.global_basis.z.dot(p.basis.z) > 0.7 and crowd.any(func(o: Node3D) -> bool: return o.health < 100000) and p.health == 100, "a spitter turns away from you, and spits at the enemies you point the spitter at")
	# The bloated: a bomb
	you(a, p)
	e = await hold(a, p, "floater", 70)
	check(held(p, e) and p.holds.on.throat.by_leg and e.position.y > p.position.y + 1.2, "a bloated one you have by the leg")
	crowd = [dummy(a, p.position - p.basis.z * 6)]
	await tap("melee")
	var number: int = e.get_instance_id() # a function that keeps a freed enemy is an error in the log
	await until(func() -> bool: return not is_instance_id_valid(number) or instance_from_id(number).burst_open, 2.0)
	await frames(60)
	check(not is_instance_valid(e) and crowd[0].health < 100000 and p.health == 100, "you throw the floater, and the floater bursts over the crowd")
	you(a, p)
	e = await hold(a, p, "floater", 70)
	number = e.get_instance_id()
	check(await until(func() -> bool: return not is_instance_id_valid(number), 5.0) and not p.holds.has("throat"), "hold on to the floater, and the floater bursts over you")
	await frames(90)
	check(p.health < 100, "which hurts (%d)" % p.health)
	for d in a.game.get_children():
		if d.get_script() and d.get_script().resource_path.get_file() in ["orb.gd", "downpour.gd"]:
			d.free()
	# A host hatches among enemies
	you(a, p)
	e = await hold(a, p, "host", 110)
	crowd = [dummy(a, p.position - p.basis.z * 5)]
	await tap("melee")
	await frames(50)
	var bugs := get_nodes_in_group("enemies").filter(func(o: Node3D) -> bool: return o.kind == "leech")
	check(bugs.size() == 1 and bugs[0].position.distance_to(p.position) > 2.5, "a host you kick away hatches over there")
	# Or in the player's hand, once the host's chest is open
	for quick: bool in [true, false]:
		you(a, p)
		p.bare = 99.0
		e = await hold(a, p, "host", 110)
		for k in Throat.OPENS:
			p.safe = 0
			p.hurt(12, p.position - p.basis.z * 2)
			await frames(3)
		check(held(p, e) and p.holds.on.throat.hatching > 0, "blows open a host's chest")
		check(p.grabs.tag().begins_with("[V]"), "and the tag says what to do (%s)" % p.grabs.tag())
		if quick:
			await tap("melee")
			await frames(50)
			bugs = get_nodes_in_group("enemies").filter(func(o: Node3D) -> bool: return o.kind == "leech")
			check(bugs.size() == 1 and not p.leech and bugs[0].position.distance_to(p.position) > 2.5, "kick the host off, and the host hatches over there")
		else:
			await until(func() -> bool: return p.leech != null, Throat.HATCHES + 1.5)
			check(p.leech != null and not p.holds.has("throat") and e.health <= 0, "wait, and the parasite comes out at your face")
	clear(a)
	await frames(30)
	# A parasite that comes from ahead
	for does: String in ["waits", "kicks", "shoots", "steps aside"]:
		you(a, p)
		p.bare = 99.0
		e = await hold(a, p)
		var l = a.Leech.new()
		l.arena = a
		l.position = p.position - p.basis.z * 3.2
		a.game.add_child(l)
		l.rising = 0
		l.attack = 0
		check(await until(func() -> bool: return l.rides != null, 4.0) and held(p, e) and p.leech == null, "a parasite lands on the one you hold")
		await frames(20)
		check(l.links[0].global_position.distance_to(e.pieces[1].mesh.global_position) < 0.6 and p.grabs.tag() == "[V] Kick both enemies off", "and hangs on the zombie's back (%.2f m)" % l.links[0].global_position.distance_to(e.pieces[1].mesh.global_position))
		match does:
			"waits":
				await until(func() -> bool: return p.leech != null, 2.5)
				check(p.leech == l and not p.holds.has("throat"), "then the parasite climbs over to you")
			"kicks":
				await tap("melee")
				await frames(30)
				check(p.leech == null and not p.holds.has("throat") and (not is_instance_valid(l) or l.rides == null and l.position.distance_to(p.position) > 2), "V kicks both enemies off")
			"shoots":
				l.hurt(9999)
				await frames(3)
				check(held(p, e) and not is_instance_valid(p.holds.on.throat.rider), "shot, the parasite is gone, and you still have the zombie")
			"steps aside":
				await tap("dodge")
				await frames(10)
				check(p.leech == null and l.rides == null and not p.holds.has("throat"), "C, and neither enemy has you")
		if p.leech:
			p.leech.let_go()
		clear(a)
		await frames(40)
	# One that burns
	you(a, p)
	e = await hold(a, p)
	p.smith.light(e, 9.0, 1)
	crowd = [dummy(a, p.position - p.basis.z * 1.9)]
	var burns := func() -> bool: return p.smith.fires.any(func(f: Array) -> bool: return is_same(f[0], crowd[0]))
	for k in 60 * 8:
		if burns.call() or not held(p, e):
			break
		crowd[0].position = e.position - p.basis.z * 0.9
		await physics_frame
	check(held(p, e) and burns.call(), "a burning zombie sets fire to any enemy the zombie touches (held %s, %d burn)" % [held(p, e), p.smith.fires.size()])
	p.smith.fires.clear()
	# A frozen one
	you(a, p)
	e = await hold(a, p, "walker", 80)
	e.chill(2.0, 0, 100)
	await frames(5)
	check(held(p, e) and e.frozen > 0, "the zombie freezes in your hand")
	await tap("melee")
	await frames(6)
	check(not is_instance_valid(e) or e.health <= 0 or e.sliding != Vector3.ZERO, "and V sends the zombie across the floor")
	clear(a)

# --- In the middle of holding a zombie ---

func in_the_middle(a, p) -> void:
	# The player dodges out of the hold
	you(a, p)
	var e = await hold(a, p)
	await tap("dodge")
	check(not p.holds.has("throat") and p.dodging > 0, "C lets go of the zombie and you step away")
	await frames(60)
	# The zombie dies in the player's hand
	you(a, p)
	e = await hold(a, p, "walker", 80)
	e.hurt(500)
	await frames(3)
	check(not p.holds.has("throat") and not p.limbs.place.is_valid(), "dead, the zombie slips out of your hand")
	# The enemies get the player, by the held zombie's own hand
	for by: String in ["the zombie's claw", "the zombie's fire"]:
		you(a, p)
		e = await hold(a, p)
		var th: RefCounted = p.holds.on.throat
		p.health = 1
		if by == "the zombie's fire":
			p.smith.light(e, 9.0, 1)
			th.next_burn = 0.0
		else:
			th.claw = th.CLAWS.winds + 0.07
			th.next_claw = 9.0
		await frames(2)
		var again: bool = not a.over and not p.holds.has("throat") and p.last.how == "drags"
		var apart := 0.0
		for k in 10:
			await physics_frame
			for x: Dictionary in e.pieces if is_instance_valid(e) else []:
				if x.has("part") and not x.has("gone"):
					apart = maxf(apart, x.mesh.global_position.distance_to(x.part.global_position))
		check(again and apart < 0.1, "%s gets you, you lie on your back, and the zombie doesn't come apart from the zombie's own body (%.2f m)" % [by, apart])
		p.last.stops()
		p.fall.how = ""
		p.smith.fires.clear()
		p.health = 100
		clear(a)
		await frames(60)
	# An explosion
	you(a, p)
	e = await hold(a, p, "walker", 80)
	a.blast(p.position - p.basis.z * 2 + Vector3.UP, 4.0, 300)
	await frames(20)
	check(not p.holds.has("throat") or e.crawling, "blown up, the zombie is gone too, unless the blast only cost the zombie the legs")
	# A parasite
	you(a, p)
	e = await hold(a, p)
	var bug = a.Leech.new()
	bug.arena = a
	bug.position = p.position - p.basis.z * 2
	a.game.add_child(bug)
	bug.rising = 0
	p.bare = 99.0
	bug.latch()
	await frames(20)
	check(p.leech == bug and not p.holds.has("throat") and p.grabbing.size() == 2 and not p.limbs.palm.visible, "a parasite on your face, and you need both hands")
	clear(a)
	bug = null
	await frames(30)
	# The wave
	you(a, p)
	e = await hold(a, p)
	a.kaboom(Vector3.BACK)
	await until(func() -> bool: return not p.holds.has("throat"), 8.0)
	await frames(30)
	check(not p.holds.has("throat") and p.fall.how != "", "a KABOOM takes the zombie out of your hand")
	await until(func() -> bool: return p.fall.how == "", 14.0)
	check(p.hands[0].get_node("left").visible and p.one.much == 0, "and afterwards your gun is in both hands")
	# Another floor
	you(a, p)
	e = await hold(a, p)
	a.go_to_floor(2)
	a.timer = INF
	await frames(10)
	check(not p.holds.has("throat") or not held(p, e), "the zombie is gone with the zombie's floor")
	# You die
	clear(a)
	p.fall.how = ""
	e = dummy(a, p.position - p.basis.z * 1.3)
	Throat.new(p, e)
	await frames(20)
	p.health = 1
	p.safe = 0
	p.hurt(50, p.position + p.basis.z * 2)
	await frames(5)
	check(p.last.how != "" and not p.holds.has("throat"), "you die, and the zombie falls")
	a.over = false

# --- A shut door between you ---

func through_a_door(a, p) -> void:
	a.go_to_floor(2)
	a.timer = INF
	await frames(10)
	var s = a.shell
	check(s != null and not s.doors.is_empty(), "there are doors on floor 2")
	var tried := 0
	var quiet := 0
	var bursts := 0
	for at: Vector2i in s.doors.keys().slice(0, 3):
		var d: Dictionary = s.doors[at]
		if d.broken or not d.shut:
			continue
		tried += 1
		you(a, p, d.node.global_position + d.along * 0.8)
		p.rotation.y = atan2(d.along.x, d.along.z)
		var e = dummy(a, d.node.global_position - d.along * 0.75)
		await frames(3)
		quiet += int(p.grabs.what != "throat" or d.strain > 0)
		d.strain = 0.2 # the zombie is hammering
		await frames(2)
		var knows: bool = p.grabs.what == "throat"
		await tap("use")
		await frames(40)
		bursts += int(knows and d.broken and held(p, e) and (p.position - e.position).dot(d.along) > 0 and e.position.distance_to(p.position) < 1.2)
		p.holds.drop("throat")
		clear(a)
		await frames(2)
	check(tried > 0 and quiet == tried, "you can't grab one through a shut door that you know nothing about (%d of %d)" % [quiet, tried])
	check(bursts == tried, "if the zombie is hammering on the door, your fist goes through the wood and the zombie comes out by the hole (%d of %d)" % [bursts, tried])
