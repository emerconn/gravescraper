extends "res://test/test_bosses.gd"
# Those who wear what you want: the warhead, the belts, the axe, and what sticks in a boss.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_carriers.gd -- carry

const Carrier := preload("res://game/carrier.gd")
const Prize := preload("res://game/prize.gd")
const HERE := Vector3(18, 0, 3)

func carry(a, p) -> void:
	await who_comes(a, p)
	await blades(a, p)
	await warheads(a, p)
	await dives(a, p)
	await belts(a, p)
	await burning(a, p)
	await axes(a, p)
	await chops(a, p)
	await ugly(a, p)
	await awed(a, p)
	await left_behind(a, p) # from here on on other floors, with walls on them
	await indoors_with_it(a, p)
	await prizes(a, p)
	await swaps(a, p)

# He stands there, and does nothing by himself unless he's told to.
func carrier(a, at: Vector3, what: String, stands := true):
	a.carriers.asked = what
	a.spawn_enemy()
	var e = get_nodes_in_group("enemies")[-1]
	e.rising = 0.0
	e.position = at
	e.ground = at.y
	e.velocity = Vector3.ZERO
	if stands:
		e.frozen = 0
		e.speed = 0
		e.attack = INF
	return e

func fresh(a, p, at := HERE) -> void:
	for it in a.carriers.loose.values():
		if is_instance_valid(it):
			it.free()
	a.carriers.loose.clear()
	a.carriers.cooking.clear()
	for w in get_nodes_in_group("warheads") + get_nodes_in_group("axes") + get_nodes_in_group("piles"):
		w.free()
	if p.axe:
		p.axe.bites = 0
		p.holds.end("axe")
		p.limbs.lets_go()
		p.axe.gone()
	for e in get_nodes_in_group("bodies"):
		e.free()
	stand_at(a, p, at)
	p.stamina = 1.0
	p.fall.how = ""
	p.fall.steady = 0.0
	p.shake = 0.0
	a.city.kaboom.since = 999.0
	a.city.kaboom.fire = 0.0
	a.quiet = false

func press(what: String) -> void:
	Input.action_press(what)
	await frames(2)
	Input.action_release(what)
	await frames(1)

func warhead(a):
	var all := get_nodes_in_group("warheads").filter(func(w): return not w.is_queued_for_deletion())
	return all[-1] if all else null

func who_comes(a, p) -> void:
	var wrong := []
	var seen := {}
	var empty := {}
	for tower in range(1, 80):
		var all: Array = range(1, 24).map(func(n: int) -> String: return Carrier.who(tower, n))
		if "bomb" not in all.slice(0, 3):
			wrong.append("tower %d has no warhead on its first three floors" % tower)
		if [5, 10, 15, 20].any(func(n: int) -> bool: return all[n - 1] != ""):
			wrong.append("tower %d has one on a boss's floor" % tower)
		if all.filter(func(w: String) -> bool: return w != "").size() < 11 or all.filter(func(w: String) -> bool: return w != "").size() > 14:
			wrong.append("tower %d has %s" % [tower, all])
		var some := all.filter(func(w: String) -> bool: return w != "")
		if range(1, some.size()).any(func(i: int) -> bool: return some[i] == some[i - 1]):
			wrong.append("tower %d has the same one twice in a row" % tower)
		empty[all.slice(0, 3).find("")] = true
		for w: String in all:
			seen[w] = seen.get(w, 0) + 1
	check(wrong.is_empty() and seen.size() == 4 and empty.keys() == [0], "on two ordinary floors out of three somebody carries something, never on floor 1, and everybody meets the warhead by floor 3 %s %s" % [wrong.slice(0, 2), seen])
	var tower: int = a.tower_seed
	var many := []
	var before := []
	a.wave = 2
	for n: int in [2, 3, 6, 7, 8]:
		fresh(a, p)
		a.wave = n - 1
		a.start_wave()
		a.rush.mood = "" # or he'd wait for a tide (test_rush.gd)
		a.boss_due = false
		a.alive = 0
		var whole := 0
		var at := -1
		var all := 0
		while a.to_spawn > 0:
			var there: int = get_node_count_in_group("enemies")
			a.spawn_enemy()
			a.to_spawn -= 1
			for e in get_nodes_in_group("enemies").slice(there):
				whole += 1
				if e.gear:
					all += 1
					at = whole
		many.append(all == int(a.carriers.brings(n) != ""))
		if at >= 0:
			before.append(float(at) / whole)
	check(many.all(func(ok: bool) -> bool: return ok), "one comes on a floor that has one, and never two")
	check(before.size() >= 2 and before.all(func(share: float) -> bool: return share > 0.25 and share < 0.9), "and in the middle of the others %s" % [before])
	a.wave = 1
	a.to_spawn = 0
	a.timer = INF
	fresh(a, p)

# A blade sets it off as well (the user), and the next floor waits for you to get over it.
func blades(a, p) -> void:
	var had: Array = p.guns.duplicate()
	p.guns.assign([a.Guns.make("scythe", 0, "tether")])
	p.equip(0)
	var said := []
	for how: String in ["lies", "behind", "looks", "front", "thrown"]:
		fresh(a, p)
		p.drawn = 9.0
		p.cooldown = 0.0
		p.slash = 9.0
		var e = null
		if how in ["lies", "thrown"]:
			a.carriers.lays("bomb", Transform3D(Basis(), Vector3(18, 0.5, 5.0 if how == "lies" else 10.0)), Vector3.ZERO, 0, 9000)
			await frames(30)
		else:
			e = carrier(a, Vector3(18, 0, 4.9), "bomb")
			e.set_physics_process(false)
			e.rotation.y = 0.0 if how != "behind" else PI
			await frames(2)
			var bomb: Vector3 = e.gear.at_rest().origin
			aim(p, bomb if how == "looks" else Vector3(18, 1.1, 4.9))
			await frames(2)
			e.set_physics_process(true)
		if how == "thrown":
			Input.action_press("aim")
			await frames(2)
			Input.action_release("aim")
			await frames(45)
		else:
			p.shoot(p.weapon())
			await frames(25)
		var w = warhead(a)
		said.append(w.mood if w else "gone" if a.awe <= 0 else "up")
		a.awe = 0.0
	check(said == ["up", "up", "up", "lies", "up"], "the scythe sets a warhead off: one that lies there, one on his back from behind or if you look at it, and thrown. From the front it's yours %s" % [said])
	fresh(a, p)
	p.guns.assign(had)
	p.equip(0)

func awed(a, p) -> void:
	fresh(a, p)
	p.god = false
	p.health = 100
	a.alive = 0
	dummy(a, Vector3(18, 0, 9))
	a.to_spawn = 0
	a.timer = 0.0
	a.kaboom(Vector3.FORWARD)
	var k = a.city.kaboom
	var died := 0.0
	var stood := 0.0
	var came := 0.0
	for i in 60 * 40:
		await physics_frame
		if not died and a.alive == 0:
			died = k.since
		if p.fall.helpless():
			stood = k.since
		if a.next:
			came = k.since
			break
	check(died and stood > 12 and came > stood + 3.5 and came < stood + 7, "after a KABOOM the next floor waits until you stand again, and some seconds more (they died after %.1f s, you stood after %.1f, it came after %.1f)" % [died, stood, came])

func warheads(a, p) -> void:
	# He comes at you, faster the nearer he is, and beats it on the floor
	fresh(a, p)
	var e = carrier(a, Vector3(18, 0, 21), "bomb", false)
	check(e.gear and e.pieces.size() == 12 and e.look >= a.Bodies.LOOKS and e.max_health < 200, "he has a warhead on his back, and is made of flesh for all that")
	await frames(20)
	var slow: float = e.speed
	for i in 60 * 9:
		await physics_frame
		if e.gear and e.gear.act >= 0:
			break
	check(e.gear and e.gear.act >= 0 and e.speed > slow * 1.4 and p.health == 100, "he runs at you, faster and faster (%.1f to %.1f m/s), and throws himself down before you" % [slow, e.speed])
	var kabooms: int = a.city.kaboom.count
	var there: Vector3 = e.position
	await frames(130)
	check(p.health < 60 and p.health > 0 and not warhead(a), "it cracks, and that hurts you badly (%d left)" % p.health)
	check(a.city.kaboom.count == kabooms and (not is_instance_valid(e) or e.health <= 0), "but the big one is wasted, and he's in pieces")
	fresh(a, p)
	e = carrier(a, Vector3(18, 0, 5), "bomb", false)
	await frames(50)
	check(e.gear.act > 0, "he's beating it on the floor")
	p.position = Vector3(18, 0, 11.5)
	await frames(80)
	check(p.health == 100, "and if you run, it doesn't reach you (%d)" % p.health)
	# Killed in the middle of that, it's yours
	fresh(a, p)
	e = carrier(a, Vector3(18, 0, 5), "bomb", false)
	await frames(50)
	e.hurt(e.health, true)
	await frames(3)
	check(warhead(a) != null and p.health == 100, "kill him while he does, and it falls out of his hands")
	kabooms = a.city.kaboom.count
	var cracked = warhead(a)
	await frames(60)
	var near_it = dummy(a, cracked.position * Vector3(1, 0, 1) + Vector3(1.5, 0, 0))
	p.position = Vector3(18, 0, -9)
	var leaks: bool = cracked.split
	cracked.shot()
	await frames(20)
	check(leaks and a.city.kaboom.count == kabooms and warhead(a) == null and near_it.health < 100000, "but he has split it, and all it's good for is a dirty bang")
	# A clean kill: it falls off, rolls, and lies there
	fresh(a, p)
	kabooms = a.city.kaboom.count
	e = carrier(a, Vector3(18, 0, 10), "bomb")
	await frames(5)
	aim(p, e.pieces[1].mesh.global_position)
	e.hurt(e.health, true)
	await frames(2)
	var w = warhead(a)
	check(w != null and e.gear == null and e.pieces[11].has("gone"), "kill him and it falls off his back")
	await frames(200)
	check(is_instance_valid(w) and w.mood == "lies" and w.linear_velocity.length() < 0.15 and w.position.y < 1.1 and w.position.y > 0.1 and a.city.kaboom.count == kabooms, "it comes to rest on the floor (%.2f m/s, %.2f m high) and waits" % [w.linear_velocity.length(), w.position.y])
	# Roll it, kick it
	p.position = w.position * Vector3(1, 0, 1) + Vector3(0, 0, -1.5)
	aim(p, w.position)
	await frames(3)
	check("Roll" in p.grabs.tag() and p.grabs.more().size() == 2, "it says what you can do with it (%s)" % p.grabs.tag())
	var was: Vector3 = w.position
	await press("use")
	await frames(40)
	check(w.position.distance_to(was) > 1.0, "F rolls it (%.1f m)" % w.position.distance_to(was))
	await frames(100)
	p.position = w.position * Vector3(1, 0, 1) + Vector3(0, 0, -1.5)
	aim(p, w.position)
	await frames(2)
	was = w.position
	await press("melee")
	await frames(40)
	check(w.position.distance_to(was) > 2.0 and w.mood == "lies" and a.city.kaboom.count == kabooms, "V kicks it (%.1f m), and that doesn't set it off" % w.position.distance_to(was))
	await frames(120)
	# One shot
	var walker = dummy(a, Vector3(12, 0, 12))
	p.position = Vector3(18, 0, 3)
	aim(p, w.position)
	var where: Vector3 = ((w.position - p.position) * Vector3(1, 0, 1)).normalized()
	p.take("pistol")
	await frames(30)
	for i in 6: # it isn't big, that far off
		if is_instance_valid(w) and w.mood == "lies":
			aim(p, w.position)
			await click()
	check(is_instance_valid(w) and w.mood == "up", "one shot and it takes off")
	await frames(50)
	check(a.city.kaboom.count == kabooms + 1 and a.city.kaboom.way.dot(where) > 0.85 and not is_instance_valid(w), "and the KABOOM comes from where it went (%.2f)" % a.city.kaboom.way.dot(where))
	# No second one in the middle of it
	var second = a.carriers.lays("bomb", Transform3D(Basis(), Vector3(16, 1, 8)), Vector3.ZERO)
	await frames(20)
	second.shot()
	check(second.mood == "lies", "another one waits while that's coming")
	await frames(60 * 7)
	check(a.city.kaboom.count == kabooms + 1 and (not is_instance_valid(walker) or walker.health < 100000) and (not is_instance_valid(second) or second.is_queued_for_deletion() or second.mood == "down"), "the wave takes that one along, and kills as always")
	await frames(60 * 8)
	# On his back
	fresh(a, p)
	kabooms = a.city.kaboom.count
	e = carrier(a, Vector3(18, 0, 10), "bomb")
	await frames(3)
	e.wound(11, Vector3.ZERO, 35)
	await frames(20)
	w = warhead(a)
	check(is_instance_valid(e) and e.health <= 0 and w and w.mood == "up" and e.parts and e.parts[0].position.y > 2.5, "hit it on his back and it drags him along (%.1f m up)" % (e.parts[0].position.y if e.parts else 0.0))
	await frames(40)
	check(a.city.kaboom.count == kabooms + 1, "into the sky, and that's the KABOOM")
	# An explosion does it too, but not a small one
	fresh(a, p)
	e = carrier(a, Vector3(18, 0, 14), "bomb")
	e.health = 100000
	a.blast(e.position + Vector3.UP, 3, 70)
	await frames(2)
	var small: bool = e.gear != null and e.health < 100000
	a.blast(e.position + Vector3.UP, 3, 300)
	await frames(2)
	check(small and e.gear == null and warhead(a).mood == "up", "a rocket next to him sets it off, an exploding bullet doesn't")
	# Off the roof, with him or without
	await frames(60)
	fresh(a, p)
	kabooms = a.city.kaboom.count
	e = carrier(a, Vector3(18, 0, 8), "bomb")
	var edge := Vector3.ZERO
	for at: Vector2i in a.map:
		if a.map[at] == " ":
			edge = a.cell_center(at.x, at.y)
			break
	e.limp()
	e.position = edge + Vector3.DOWN * 9
	for b in e.parts:
		b.position = edge + Vector3.DOWN * 8
	await frames(4)
	w = warhead(a)
	check(w and w.mood == "down" and a.city.kaboom.count == kabooms, "thrown off the roof, it goes down with him")
	await frames(120)
	check(a.city.kaboom.count == kabooms + 1 and get_nodes_in_group("warheads").is_empty(), "and goes off in the street")
	# The gravity gun
	await frames(60)
	fresh(a, p)
	kabooms = a.city.kaboom.count
	p.guns.assign([a.Guns.make("gravity")])
	p.equip(0)
	w = a.carriers.lays("bomb", Transform3D(Basis(Vector3.BACK, 1.5), Vector3(18, 0.6, 9)), Vector3.ZERO)
	await frames(60)
	aim(p, w.position + Vector3.UP * 0.4)
	await frames(20)
	aim(p, w.position + Vector3.UP * 0.4)
	await click()
	check(w in p.caught and w.mood == "held", "the gravity gun takes hold of it")
	await frames(60)
	check(w.position.y > 1.0, "it floats (%.1f m)" % w.position.y)
	aim(p, Vector3(18, 0.1, 13)) # at the floor
	await click()
	await frames(12)
	check(is_instance_valid(w) and w.mood == "up" or a.city.kaboom.count > kabooms, "and where you hurl it, it goes off")
	await frames(60)
	check(a.city.kaboom.count == kabooms + 1, "once")

# What you can do about him once he's coming through the air.
func dives(a, p) -> void:
	var till := func(e, at: float) -> void:
		for i in 200:
			if not is_instance_valid(e) or not e.gear or e.gear.act >= at:
				return
			await physics_frame
	# He lands at your feet
	fresh(a, p)
	var e = carrier(a, HERE + Vector3(0, 0, 4.3), "bomb", false)
	await till.call(e, 0.5)
	var off: float = e.position.distance_to(p.position)
	check(e.gear.split and off < 1.9, "he dives from a few steps off, lands at your feet, and it splits at the first blow (%.1f m)" % off)
	# V
	e.health = 1000
	await frames(6)
	await press("melee")
	var stopped := false
	for i in 20:
		await physics_frame
		stopped = stopped or is_instance_valid(e) and e.gear != null and e.gear.act < 0
	await frames(30)
	check(stopped and p.health == 100 and e.health > 0, "V throws him off his stride, and it doesn't crack (%d left)" % p.health)
	var node: Node3D = e.pieces[11].node
	check(node.position.distance_to(e.pieces[11].at) < 0.05, "it's back on his shoulder")
	await till.call(e, 0.3)
	check(e.gear and e.gear.act >= 0.3, "and he comes again")
	# Hit it once it has split
	fresh(a, p)
	var kabooms: int = a.city.kaboom.count
	var cash: int = a.cash
	e = carrier(a, HERE + Vector3(0, 0, 4.3), "bomb", false)
	await till.call(e, 0.6)
	e.wound(11, Vector3.ZERO, 35)
	await frames(6)
	check(a.city.kaboom.count == kabooms and p.health < 60 and (not is_instance_valid(e) or e.health <= 0), "hit it once it has split and it goes off in your face, without a KABOOM (%d left)" % p.health)
	# Let him finish: a claw just before doesn't save you, and nobody pays you
	fresh(a, p)
	cash = a.cash
	e = carrier(a, HERE + Vector3(0, 0, 4.3), "bomb", false)
	for i in 3:
		dummy(a, HERE + Vector3(i - 1.0, 0, 3.0)).health = 60
	await till.call(e, 1.25)
	p.hurt(8, p.position + Vector3.BACK)
	await frames(50)
	check(p.health < 65 and p.fall.how != "", "a claw just before it cracks doesn't save you (%d left)" % p.health)
	check(a.cash == cash, "and nobody pays you for that ($%d)" % (a.cash - cash))
	# Dodge
	fresh(a, p)
	e = carrier(a, HERE + Vector3(0, 0, 4.3), "bomb", false)
	await till.call(e, 1.22)
	Input.action_press("back")
	await press("dodge")
	await frames(30)
	Input.action_release("back")
	check(p.health == 100 and p.fall.how == "", "but a dodge does (%d left)" % p.health)
	# Only walk away
	fresh(a, p)
	e = carrier(a, HERE + Vector3(0, 0, 4.3), "bomb", false)
	await till.call(e, 0.75)
	Input.action_press("back")
	await frames(60)
	Input.action_release("back")
	check(p.health < 95 and p.health > 25, "just walking backwards costs you (%d left)" % p.health)
	await frames(60)

func burning(a, p) -> void:
	fresh(a, p)
	var kabooms: int = a.city.kaboom.count
	var e = carrier(a, Vector3(18, 0, 12), "ammo")
	p.smith.light(e, 6.0, 1)
	await frames(80)
	check(e.gear and e.gear.cooks, "a soldier on fire goes off")
	await frames(140)
	fresh(a, p)
	e = carrier(a, Vector3(18, 0, 14), "bomb")
	e.gear.rest = INF # he'd be here before that
	p.smith.light(e, 6.0, 1)
	await frames(80)
	check(e.gear and e.gear.fuse > 1.5, "a convict on fire has a fuse")
	await frames(200)
	check(a.city.kaboom.count == kabooms + 1, "and then it goes")
	await frames(60)
	fresh(a, p)
	kabooms = a.city.kaboom.count
	e = carrier(a, Vector3(18, 0, 14), "bomb")
	e.gear.rest = INF # he'd be here before that
	p.smith.light(e, 6.0, 1)
	await frames(80)
	e.hurt(e.health, true)
	await frames(3)
	check(warhead(a) and warhead(a).fuse > 1.0 and warhead(a).mood == "lies", "kill him first, and it lies there with the fuse still burning")
	await frames(200)
	check(a.city.kaboom.count == kabooms + 1, "until it goes")
	await frames(60)

func belts(a, p) -> void:
	fresh(a, p)
	p.guns.assign([a.Guns.make("pistol"), a.Guns.make("smg")])
	p.equip(0)
	use_up(p)
	var e = carrier(a, Vector3(18, 0, 10), "ammo")
	check(e.gear and e.pieces.size() == 13, "a dead soldier, hung with belts and a crate")
	e.hurt(e.health, true)
	await frames(10)
	var pile = get_first_node_in_group("piles")
	check(pile and pile.share == 1.0 and pile.things.size() >= 6 and e.gear == null, "shoot him in the head and all of it falls off")
	await frames(60)
	p.position = pile.things[0].position * Vector3(1, 0, 1)
	await frames(4)
	check(p.guns.all(p.is_full) and pile.taken, "walk over it, and every gun is full")
	await frames(60)
	check(not is_instance_valid(pile), "and it's gone")
	await cooked(a, p)

func use_up(p) -> void:
	for g in p.guns:
		g.ammo = 1
		g.reserve = 0

func cooked(a, p) -> void:
	# His belts are hit
	fresh(a, p)
	use_up(p)
	var e = carrier(a, Vector3(18, 0, 10), "ammo")
	var near_him = dummy(a, Vector3(19.5, 0, 10.5))
	var far_off = dummy(a, Vector3(16, 0, 12))
	await frames(2)
	e.wound(11, Vector3(0, 0, -0.2), 35)
	await frames(30)
	check(e.gear and e.gear.cooks and e.health > 0, "hit his belts and they begin to go off, and he dances")
	p.position = Vector3(18, 0, 8.2)
	await frames(120)
	for i in 3: # where they fly is chance
		if p.health == 100:
			a.carriers.cook(900 + i, p.position + Vector3(0.6, 1.0, 1.2), null)
			await frames(140)
	check(near_him.health + far_off.health < 200000 and p.health < 100 and p.health > 40, "they fly everywhere: that hurts them (%d) and you (%d)" % [200000 - near_him.health - far_off.health, 100 - p.health])
	p.position = HERE # or you'd have it before it lies there
	use_up(p)
	await frames(20)
	var pile = get_first_node_in_group("piles")
	check((not is_instance_valid(e) or e.health <= 0) and pile and pile.share == 0.5, "that's the end of him, and half of it is left")
	await frames(60)
	p.position = pile.things[0].position * Vector3(1, 0, 1)
	for i in 4:
		await physics_frame
	var half := true
	for g in p.guns:
		half = half and g.ammo == g.stats.mag and g.reserve == g.stats.reserve / 2
	check(half, "which is what you get (%d and %d)" % [p.guns[0].reserve, p.guns[1].reserve])
	await blown(a, p)

func blown(a, p) -> void:
	# Blown apart
	fresh(a, p)
	var e = carrier(a, Vector3(18, 0, 10), "ammo")
	a.blast(e.position + Vector3.UP, 4, 500)
	await frames(8)
	check(a.carriers.cooking.size() == 1, "blow him apart and it goes off too")
	await frames(140)
	var pile = get_first_node_in_group("piles")
	check(pile and pile.share == 0.5 and a.carriers.cooking.is_empty(), "and leaves half")
	# With his helmet
	fresh(a, p)
	e = carrier(a, Vector3(18, 0, 10), "ammo")
	await frames(2)
	e.wound(1, Vector3(0, 0.1, -0.15), 35)
	await frames(3)
	check(e.gear.helmet == null, "a helmet flies off when you shoot at it")
	# A bang next to what lies there
	fresh(a, p)
	pile = a.carriers.lays("ammo", Transform3D(Basis(), Vector3(18, 0.5, 10)), Vector3.ZERO)
	await frames(40)
	a.blast(Vector3(18, 0.5, 10), 3, 200)
	await frames(2)
	check(pile.share == 0.5 and a.carriers.cooking.size() == 1, "a blast sets it off on the floor as well")
	await frames(150)

func axes(a, p) -> void:
	fresh(a, p)
	p.guns.assign([a.Guns.make("rifle")])
	p.equip(0)
	var e = carrier(a, Vector3(18, 0, 4.9), "axe")
	check(e.gear and e.size > 1.2 and e.max_health > 250, "a big one, with an axe in his skull (%d health)" % e.max_health)
	await frames(4)
	aim(p, e.pieces[1].mesh.global_position)
	await frames(2)
	check("skull" in p.grabs.tag(), "the tag says what F does (%s)" % p.grabs.tag())
	await press("use")
	check(p.axe and p.holds.has("axe") and e.gear.pulled == p.axe, "F takes hold of it")
	await frames(20)
	check(e.health > 0 and p.one.much > 0.9, "it takes a moment, and your other hand still has the gun")
	var loaded: int = p.weapon().ammo
	Input.action_press("shoot")
	await frames(20)
	Input.action_release("shoot")
	check(p.weapon().ammo < loaded, "which still shoots")
	await frames(20)
	check(e.health <= 0 and p.axe and p.axe.loose and p.holds.has("axe") and get_node_count_in_group("axes") == 0, "you rip it out, and that kills him")
	await frames(40)
	# V
	for i in 5:
		var d = dummy(a, p.position + Vector3([-1.6, -0.8, 0.0, 0.8, 1.6][i], 0, 2.1))
		d.health = 300
		d.max_health = 300
	var foes := get_nodes_in_group("enemies")
	p.rotation.y = PI
	p.camera.rotation.x = 0
	await press("melee")
	await frames(40)
	var cut := foes.filter(func(d) -> bool: return d.health <= 0 and d.sliced)
	check(cut.size() == 5 and p.axe.bites == 5, "V cuts everybody in front of you in two, and each takes a piece of the blade (%d, %d)" % [cut.size(), p.axe.bites])
	check(cut.all(func(d) -> bool: return d.pieces.size() > 11 or d.pieces[1].has("gone") or d.pieces[1].has("cuts")), "really in two")
	var worn: Mesh = a.carriers.Axe.worn(5)
	check(worn.get_faces().size() < a.carriers.Axe.worn(0).get_faces().size() * 1.6 and worn != a.carriers.Axe.worn(0), "and you see it")
	# Reloading puts it away for a moment
	p.weapon().ammo = 3
	await press("reload")
	await frames(25)
	check(not p.holds.has("axe") and p.reloading > 0, "to reload you put it in your belt")
	await frames(int(p.weapon().stats.reload * 60) + 40)
	check(p.holds.has("axe") and p.weapon().ammo == p.weapon().stats.mag, "and then it's back in your hand")
	# V kept down puts it away, and kept down again takes it out. A tap hits
	for d in get_nodes_in_group("bodies") + get_nodes_in_group("arms"):
		d.free()
	await press("use")
	await frames(30)
	check(p.holds.has("axe"), "F leaves it in your hand")
	var keeps := func(secs: float, key := "melee") -> void:
		Input.action_press(key)
		await frames(int(secs * 60))
		Input.action_release(key)
		await frames(20)
	var bites: int = p.axe.bites
	p.axe.swing = 9.0
	await press("melee")
	await frames(3)
	check(p.holds.has("axe") and p.axe.swing < 0.2, "a tap of V swings it, also at nobody")
	await frames(60)
	p.axe.swing = 9.0
	await keeps.call(0.5)
	check(not p.holds.has("axe") and p.axe != null and p.axe.swing > 1, "V kept down puts it in your belt, and that's no blow")
	check(p.axe.waits() == "[V] Keep it down: take your axe out" or a.hud.learnt("drawn") > 0, "and the tag says how you get it back")
	await keeps.call(1.6)
	check(p.holds.has("axe") and p.axe.bites == bites, "kept down again it's in your hand, and stays there however long you do")
	# Used, it says so, but not before something you'd buy
	a.hud.known.clear()
	a.hud.known.cuts = 5
	await frames(80)
	check(p.axe.says().begins_with("[V] Keep it down"), "used, it says how you put it away (%s)" % p.axe.says())
	a.cash = 0
	var crate = a.stand("ammo", "", a.level.to_local(p.position - p.basis.z * 1.5), p.rotation.y, 0.0)
	await frames(60)
	check(p.grabs.what == "shop" and p.axe.says() == "" and a.hud.asked.contains("Ammo"), "but not before a crate of ammo (%s, %s)" % [p.axe.says(), a.hud.asked])
	crate.free()
	# With an arm in that hand it can't come out, and nobody says so
	await keeps.call(0.5)
	a.Graft.Club.new(p, "arm1", 4, p.camera.global_transform)
	await frames(30)
	check(p.holds.has("club") and p.axe.waits() == "", "an arm in your hand: nothing about the axe")
	await press("use")
	await frames(30)
	check(p.holds.has("club") and not p.axe.wanted, "and F leaves both where they are")
	await keeps.call(0.5)
	check(not p.holds.has("club") and not p.holds.has("axe"), "V kept down drops the arm")
	await keeps.call(0.5)
	check(p.holds.has("axe"), "and the next time it's the axe")
	# With somebody else's arm on as well
	p.graft.puts_on_at_once("brute")
	await frames(10)
	check(p.holds.has("axe") and p.graft.how == "on", "both of them, and it's the axe that's in your hand")
	await keeps.call(2.0, "use")
	check(p.holds.has("axe") and p.graft.how == "on", "F doesn't tear that arm off with an axe in its hand")
	await keeps.call(0.5)
	check(not p.holds.has("axe") and p.graft.how == "on" and p.holds.has("graft"), "V puts the axe away, and that arm stays on")
	var far = dummy(a, p.position - p.basis.z * 5.0)
	far.health = 300
	await frames(3)
	await keeps.call(0.6)
	check(not p.holds.has("axe") and p.graft.since < 2, "with somebody near, V kept down is that arm's slam (%.1f)" % p.graft.since)
	far.free()
	await frames(120)
	await keeps.call(0.5)
	check(p.holds.has("axe"), "and with nobody about it gets the axe out")
	await keeps.call(0.5)
	await keeps.call(1.5, "use")
	check(p.graft.how == "", "F tears the arm off")
	for d in get_nodes_in_group("arms"):
		d.free()
	# Somebody right before you: a tap cuts him at once, and kept down it's away after that
	await keeps.call(0.5)
	check(p.holds.has("axe"), "and the axe is still there")
	var him = dummy(a, p.position + Vector3(0, 0, 1.4))
	him.health = 100000
	await frames(3)
	p.axe.swing = 9.0
	Input.action_press("melee")
	await frames(3)
	check(p.axe.swing < 0.2, "with somebody in reach it hits at once")
	await frames(60)
	Input.action_release("melee")
	await frames(20)
	check(not p.holds.has("throat") and not p.holds.has("axe"), "and kept down it's in your belt after that")
	him.free()
	await keeps.call(0.5)
	# Whatever else wants that hand
	var throat = dummy(a, p.position + Vector3(0, 0, 1.4))
	throat.health = 300
	await frames(3)
	await press("use")
	await frames(20)
	check(p.holds.has("throat") and not p.holds.has("axe") and p.axe, "a throat goes before it")
	p.holds.drop("throat")
	await frames(60)
	check(p.holds.has("axe"), "and after that it's there again")
	clear(a)
	for other: String in ["face", "knocked"]:
		if other == "face":
			var l = a.Leech.new()
			l.arena = a
			l.position = p.position + Vector3(0, 0.4, 2.0)
			a.game.add_child(l)
			a.alive += 1
			l.rising = 0
			p.bare = 99.0
			l.latch()
			await frames(10)
			check(not p.holds.has("axe") and p.axe, "with something on your face, it's in your belt")
			clear(a)
			p.leech = null
			await frames(60)
		else:
			p.fall.steady = 0
			p.fall.knocked(Vector3.FORWARD)
			await frames(5)
			check(not p.holds.has("axe") and p.axe, "and when you're knocked over")
			await frames(60 * 4)
	check(p.holds.has("axe"), "you never lose it")
	# It breaks
	p.axe.bites = a.carriers.Axe.LASTS - 1
	var last = dummy(a, p.position + Vector3(0, 0, 2.0))
	last.health = 300
	last.max_health = 300
	var next_one = dummy(a, p.position + Vector3(0.9, 0, 2.2))
	next_one.health = 300
	p.rotation.y = PI
	await press("melee")
	await frames(50)
	check(p.axe == null and not p.holds.has("axe") and [last, next_one].filter(func(d) -> bool: return d.health <= 0).size() == 1, "after fourteen it breaks off in the last one, and nobody after him")
	await frames(20)
	check(not p.limbs.place.is_valid() and p.one.much < 0.1, "and both your hands are on the gun again")
	# His head comes off
	fresh(a, p)
	e = carrier(a, Vector3(18, 0, 9), "axe")
	await frames(2)
	e.sever(1, Vector3.UP * 3)
	e.lose(1)
	await frames(80)
	var lies = get_first_node_in_group("axes")
	check(e.health <= 0 and lies and lies.stuck and get_node_count_in_group("axes") == 1, "shoot off his head and it drops, and stands there in the floor")
	check(lies.global_position.y > 0.35 and lies.global_position.y < 0.95 and (lies.global_transform * a.carriers.Axe.HEAD_AT).y < 0.2, "blade down, with the haft where your hand is (%.2f)" % lies.global_position.y)
	p.position = lies.global_position * Vector3(1, 0, 1) + Vector3(0, 0, -1.2)
	aim(p, lies.global_position)
	await frames(2)
	await press("use")
	await frames(40)
	check(p.axe and p.axe.loose and get_nodes_in_group("axes").is_empty(), "F picks it up")
	# Killed any other way
	fresh(a, p)
	e = carrier(a, Vector3(18, 0, 9), "axe")
	await frames(2)
	e.hurt(e.health)
	await frames(80)
	check(get_node_count_in_group("axes") == 1, "it falls out of a dead one too")
	# You die with it
	fresh(a, p)
	a.carriers.Axe.new(p).pick_up(a.carriers.lays("axe", Transform3D(Basis(), Vector3(18, 1, 4)), Vector3.ZERO))
	get_first_node_in_group("axes").free()
	a.carriers.loose.clear()
	await frames(5)
	a.over = true
	await frames(5)
	check(p.axe == null and not p.holds.has("axe"), "when you die it falls out of your hand")
	a.over = false
	fresh(a, p)

# An axe in your hand, whole.
func armed(a, p) -> void:
	var it = a.carriers.lays("axe", Transform3D(Basis(), p.position + Vector3(0, 1, 1)), Vector3.ZERO)
	it.taken(true)
	await frames(40)

func chops(a, p) -> void:
	# Running with an empty gun: it stays where it is
	fresh(a, p)
	p.guns.assign([a.Guns.make("rifle")])
	p.equip(0)
	await armed(a, p)
	p.weapon().ammo = 0
	var changes := 0
	var there := true
	Input.action_press("forward")
	Input.action_press("sprint")
	p.sprinting = true
	for i in 200:
		await physics_frame
		p.stamina = 1.0
		if i % 40 == 0:
			p.rotation.y += PI
		if p.holds.has("axe") != there:
			there = not there
			changes += 1
	Input.action_release("forward")
	Input.action_release("sprint")
	check(changes <= 1, "running with an empty gun it doesn't go in and out of your belt (%d times)" % changes)
	await frames(int(p.weapon().stats.reload * 60) + 90)
	check(p.holds.has("axe") and p.weapon().ammo > 0, "stand still and you reload, and then it's back")
	# F a little too early for a throat
	fresh(a, p)
	await armed(a, p)
	var e = dummy(a, p.position + Vector3(0, 0, 1.95))
	e.health = 300
	e.velocity = Vector3(0, 0, -2)
	Input.action_press("use")
	await frames(2)
	Input.action_release("use")
	e.position = p.position + Vector3(0, 0, 1.6)
	await frames(10)
	check(p.holds.has("throat"), "F a moment too early still gets him by the throat")
	p.holds.drop("throat")
	await frames(70)
	check(p.holds.has("axe"), "and the axe comes back afterwards")
	clear(a)
	for d in get_nodes_in_group("bodies"):
		d.free()
	await frames(2)
	# Through the floor
	fresh(a, p)
	var it = a.carriers.lays("axe", Transform3D(Basis(), p.position + Vector3(0, 1, 1.0)), Vector3.ZERO)
	await frames(60)
	check(it.stuck and p.grabs.what == "axe", "one that stands before you, you can take (%s, %s, %s)" % [it.stuck, p.grabs.what, it.global_position - p.position])
	it.global_position.y -= 3
	await frames(1)
	check(p.grabs.what != "axe", "but not through the floor")

func ugly(a, p) -> void:
	# Frozen, burnt, raised, by the throat
	fresh(a, p)
	var e = carrier(a, Vector3(18, 0, 10), "bomb")
	e.chill(1.0, 0, 100)
	await frames(3)
	var frozen: bool = e.frozen > 0
	e.hurt(1)
	await frames(3)
	check(frozen and e.health <= 0 and warhead(a) and warhead(a).mood == "lies", "frozen he shatters, and the warhead doesn't")
	fresh(a, p)
	e = carrier(a, Vector3(18, 0, 4.4), "bomb")
	await frames(2)
	await press("use")
	await frames(25)
	check(p.holds.has("throat") and e.gear and e.gear.act < 0, "you can hold him by the throat, and then he can't beat it on the floor")
	e.gear.hit(11, Vector3.ZERO, 10)
	await frames(3)
	check(not p.holds.has("throat") and warhead(a).mood == "up", "it goes off in your hand")
	await frames(60)
	fresh(a, p)
	for what: String in ["bomb", "ammo", "axe"]:
		e = carrier(a, Vector3(18, 0, 9), what)
		e.crawling = false
		await frames(2)
		e.hurt(e.health, false)
		await frames(130)
		if not is_instance_valid(e) or not e.can_rise(): # in too many pieces
			continue
		e.rise_again()
		await frames(40)
		check(e.health > 0 and e.gear == null and e.pieces.slice(11).all(func(piece) -> bool: return piece.has("gone")), "raised by a necromancer he has no %s any more" % what)
		e.hurt(99999)
		await frames(3)
	check(a.carriers.loose.size() <= 3, "and nobody has one twice")
	# Two of them, and a KABOOM from somewhere else
	fresh(a, p)
	e = carrier(a, Vector3(18, 0, 14), "axe")
	var other = carrier(a, Vector3(16, 0, 14), "bomb")
	p.god = true
	a.power_up("nuke")
	var kabooms: int = a.city.kaboom.count
	await frames(60 * 7)
	check(get_node_count_in_group("axes") == 1 and get_nodes_in_group("warheads").is_empty() and a.city.kaboom.count == kabooms, "in a KABOOM the axe is left, and no second warhead")
	p.god = false
	await frames(60 * 8)
	# Somebody comes in later, and nonsense from someone else
	fresh(a, p)
	a.carriers.lays("bomb", Transform3D(Basis(Vector3.BACK, 1.5), Vector3(15, 0.5, 9)), Vector3.ZERO)
	a.carriers.lays("axe", Transform3D(Basis(), Vector3(18, 2, 9)), Vector3.ZERO, 5)
	a.carriers.lays("ammo", Transform3D(Basis(), Vector3(21, 1, 9)), Vector3.ZERO, 1)
	await frames(200)
	var all: Array = a.carriers.list()
	var places: Array = all.map(func(d: Array) -> Vector3: return d[2].origin)
	fresh(a, p)
	for n in get_nodes_in_group("axes") + get_nodes_in_group("piles"):
		n.free()
	for d in all + [["bomb", "x", 1, 2, 3], [], ["axe", 5, Transform3D(Basis(), Vector3(NAN, 0, 0)), Vector3.ZERO, 1], 7]:
		a.carriers.again(d)
	await frames(60)
	var there: Array = a.carriers.loose.values()
	check(all.size() == 3 and there.size() == 3 and there[0].position.distance_to(places[0]) < 0.4 and there[1].bites == 5 and there[1].global_position.distance_to(places[1]) < 1.2 and there[2].share == 0.5, "who comes in later finds the same things in the same places")
	fresh(a, p)

func left_behind(a, p) -> void:
	fresh(a, p)
	p.guns.assign([a.Guns.make("pistol")])
	p.equip(0)
	var kabooms: int = a.city.kaboom.count
	a.wave = 2
	a.go_to_floor(2)
	a.timer = INF
	a.to_spawn = 0
	clear(a)
	a.alive = 0
	a.carriers.lays("bomb", Transform3D(Basis(), stairs_foot(a, 2) + Vector3.UP * (a.floor_y(2) + 1)), Vector3.ZERO)
	a.floor_cleared()
	await frames(90)
	p.position = a.by_stairs(0, 0) + Vector3.UP * (a.floor_y(3) + 0.1)
	a.enter_next()
	a.timer = INF
	await frames(2)
	check(get_nodes_in_group("warheads").is_empty() and a.carriers.loose.is_empty(), "climb on without it and it doesn't come along")
	var shook := 0.0
	for i in 150:
		await physics_frame
		shook = maxf(shook, p.shake)
	check(shook > 1.4 and a.city.kaboom.count == kabooms and p.health == 100, "it goes off in the empty floor below, which you only feel (%.1f)" % shook)

# Where there are doors, crates and walls.
func indoors_with_it(a, p) -> void:
	fresh(a, p)
	p.guns.assign([a.Guns.make("pistol")])
	p.equip(0)
	await on_floor(a, 2)
	fresh(a, p, p.position)
	var s = a.shell
	var cell := Vector2i.ZERO
	var d: Dictionary
	for at: Vector2i in s.doors:
		d = s.doors[at]
		var step := Vector2i(roundi(d.along.x), roundi(d.along.z))
		if d.shut and a.map.get(at + step) == "." and a.map.get(at - step) == ".":
			cell = at
			break
	var here: Vector3 = d.node.global_position
	p.position = here - d.along * 1.15
	p.rotation.y = atan2(-d.along.x, -d.along.z)
	await armed(a, p)
	d.shut = true
	var e = dummy(a, here + d.along * 1.1)
	e.health = 300
	e.max_health = 300
	e.route.clear()
	await frames(2)
	check(not p.axe.reaches(e), "there's a door between you and him")
	await press("melee")
	await frames(40)
	check(d.broken and p.axe.bites == 0, "the axe takes the door off its hinges, and that costs it nothing")
	check(not is_instance_valid(e) or e.health < 300 and not e.sliced, "it flies at whoever stood behind it, and he isn't cut through a door")
	clear(a)
	# A crate, and an axe that stood on it
	var crate := Vector3.INF
	for at: Vector2i in a.map:
		if a.map[at] == "c":
			crate = a.cell_center(at.x, at.y) + Vector3.UP * a.floor_y(2)
			for way in a.Floors.WAYS:
				if a.map.get(at + way) == ".":
					p.position = crate + Vector3(way.x, 0, way.y) * 1.75
					p.rotation.y = atan2(way.x, way.y)
					cell = at
					break
			if p.position.distance_to(crate) < 2:
				break
	fresh_axe(p)
	var stuck = a.carriers.lays("axe", Transform3D(Basis(), crate + Vector3.UP * 2.4), Vector3.ZERO)
	stuck.spin = Vector3(-8, 0, 0)
	await frames(70)
	var high: float = stuck.global_position.y - a.floor_y(2)
	p.axe.which = 1
	await press("melee")
	await frames(70)
	check(a.map[cell] == ".", "it splits a crate")
	check(high < 1.2 or stuck.global_position.y - a.floor_y(2) < 1.0, "and what stood on it comes down (%.1f m to %.1f)" % [high, stuck.global_position.y - a.floor_y(2)])
	stuck.queue_free()
	# A window, also when you don't stand in the middle of it
	var pane: Dictionary = {}
	for q: Dictionary in s.panes:
		var beside: Vector3 = s.to_global(q.at) - q.out * 1.5 + q.out.cross(Vector3.UP) * 1.1
		if not q.broken and a.map.get(a.cell_of(beside)) == ".":
			pane = q
			p.position = beside * Vector3(1, 0, 1) + Vector3.UP * a.floor_y(2)
			p.rotation.y = atan2(-q.out.x, -q.out.z)
			break
	fresh_axe(p)
	await frames(10)
	await press("melee")
	await frames(30)
	check(pane and pane.broken and p.axe.bites == 0, "a window breaks")
	# Stone
	for at: Vector2i in a.map:
		if a.map[at] == "#" and a.map.get(at + Vector2i(0, 1)) == "." and a.map.get(at + Vector2i(0, 2)) == ".":
			p.position = a.cell_center(at.x, at.y + 1) + Vector3(0, a.floor_y(2), 0)
			p.rotation.y = 0
			break
	fresh_axe(p)
	for b in get_nodes_in_group("bodies"):
		b.free()
	await frames(10)
	await press("melee")
	await frames(30)
	check(p.axe.bites == 1, "stone takes a piece out of it (%d)" % p.axe.bites)
	fresh(a, p, p.position)

func fresh_axe(p) -> void:
	p.axe.bites = 0
	p.axe.swing = 9.0

# You want what stuck in the boss, and your hands are full.
func swaps(a, p) -> void:
	fresh(a, p, await on_floor(a, 10))
	p.guns.assign([a.Guns.make("pistol"), a.Guns.make("rifle", 2)])
	p.equip(1)
	p.weapon().ammo = 21
	var name: String = p.weapon().stats.name
	a.carriers.prize = Prize.new()
	a.carriers.prize.arena = a
	a.carriers.prize.weapon = "scythe"
	a.carriers.prize.id = 7
	a.game.add_child(a.carriers.prize)
	a.carriers.prize.lies(p.position + Vector3(0, 0, 1.7))
	var e = dummy(a, p.position + Vector3(0, 0, 1.4))
	await frames(2)
	check(p.grabs.what == "throat", "somebody right before you comes first (%s)" % p.grabs.what)
	clear(a)
	await frames(2)
	check(name in "".join(p.grabs.more()), "the tag says which gun you'd leave here (%s)" % [p.grabs.more()])
	await press("use")
	await frames(3)
	var it = a.carriers.prize
	check(p.weapon().id == "scythe" and it and it.gun and it.gun.level == 2 and it.lying, "F swaps them, and yours stands there now")
	check(name in p.grabs.tag(), "which it says (%s)" % p.grabs.tag())
	var said: Array = a.carriers.list()
	await press("use")
	await frames(3)
	check(p.weapon().id == "rifle" and p.weapon().level == 2 and p.weapon().ammo == 21 and a.carriers.prize.gun.id == "scythe", "and F gives you back the one you had, as you left it")
	a.carriers.clear()
	for v in said:
		a.carriers.again(v)
	check(said.size() == 1 and a.carriers.prize and a.carriers.prize.gun.id == "rifle" and a.carriers.prize.gun.ammo == 21, "who comes in later sees that too")
	a.carriers.clear()
	await frames(3)

func prizes(a, p) -> void:
	p.guns.assign([a.Guns.make("pistol"), a.Guns.make("scythe")])
	for kind: String in Boss.KINDS:
		var mid: Vector3 = await on_floor(a, 10)
		you(a, p, mid + Vector3(0, 0, 6))
		var b = chief(a, mid, kind)
		a.boss = b
		a.carriers.arm(b)
		var it = a.carriers.prize
		await frames(3)
		var seen: bool = it.is_visible_in_tree() and it.on == b and it.global_position.distance_to(b.middle() if b.giant else b.position + Vector3.UP * 2) < 14
		check(seen and it.weapon in Prize.wonders() and it.weapon != "scythe", "a %s sticks in the %s, and you don't have one" % [it.weapon, kind])
		b.health = b.max_health / 4
		b.chief.sure = false
		await until(func() -> bool: return it.lying, 6)
		check(it.lying and a.is_roof(it.global_position) and it.on == null and absf(it.global_basis.get_scale().x - 1) < 0.05, "it's torn loose at the last change and stands on the roof (%s)" % it.global_position)
		check(p.position.distance_to(it.global_position) < 11, "near you (%.1f m)" % p.position.distance_to(it.global_position))
		if kind == "boss":
			clear(a)
			p.position = it.global_position + Vector3(0, 0, -1.6)
			p.rotation.y = PI
			await frames(2)
			check(p.grabs.tag() == "[F] Take the " + a.Guns.ALL[it.weapon].name and p.grabs.more().size() > 0, "the tag says what it is (%s)" % p.grabs.tag())
			var id: String = it.weapon
			await press("use")
			check(p.weapon().id == id and a.carriers.prize.gun, "F takes it, and the gun you had stands there now")
			await frames(3)
			p.guns.assign([a.Guns.make("pistol"), a.Guns.make("scythe")])
			p.equip(0)
		clear(a)
	# Dead at once
	var mid: Vector3 = await on_floor(a, 5)
	you(a, p, mid + Vector3(0, 0, 6))
	var b = chief(a, mid, "hurler")
	a.carriers.arm(b)
	var it = a.carriers.prize
	p.guns[0].reserve = 0
	p.guns[0].ammo = 0
	a.slay(b)
	await frames(110)
	check(is_instance_valid(it) and it.lying, "kill it before that and you still get it")
	var heap = get_first_node_in_group("piles")
	check(heap and heap.swallowed and heap.share == 1.0, "and everything it had swallowed falls out of it")
	p.position = heap.things[0].position * Vector3(1, 0, 1) + Vector3.UP * a.floor_y(5)
	await frames(4)
	check(p.is_full(p.guns[0]), "with ammo for all your guns")
	a.carriers.leave()
	await frames(60)
	check(a.carriers.prize == null and get_nodes_in_group("piles").is_empty(), "what you leave behind stays down there")
	await frames(150)
