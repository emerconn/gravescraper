extends "res://test/test_bosses.gd"
# Carriers, the zombies who wear what the player wants: the warhead, the belts, the axe, and what sticks in a boss.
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
	await left_behind(a, p) # from here on on other floors, with walls
	await indoors_with_bomb(a, p)
	await prizes(a, p)
	await swaps(a, p)

# The carrier stands there, and does nothing unless told to.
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
	for loot in a.carriers.loose.values():
		if is_instance_valid(loot):
			loot.free()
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
			wrong.append("tower %d has no warhead on the first three floors" % tower)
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
	check(wrong.is_empty() and seen.size() == 4 and empty.keys() == [0], "on two ordinary floors out of three a zombie carries something, never on floor 1, and everybody meets the warhead by floor 3 %s %s" % [wrong.slice(0, 2), seen])
	var tower: int = a.tower_seed
	var many := []
	var before := []
	a.wave = 2
	for n: int in [2, 3, 6, 7, 8]:
		fresh(a, p)
		a.wave = n - 1
		a.start_wave()
		a.rush.mood = "" # or the carrier would wait for a tide (test_rush.gd)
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

# A blade sets the warhead off as well (the user), and the next floor waits for the player to get over the KABOOM.
func blades(a, p) -> void:
	var had: Array = p.guns.duplicate()
	p.guns.assign([a.Guns.make("scythe", 0, "tether")])
	p.loadout.equip(0)
	var said := []
	for how: String in ["lies", "behind", "looks", "front", "thrown"]:
		fresh(a, p)
		p.drawn = 9.0
		p.cooldown = 0.0
		p.blows.slash = 9.0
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
			p.shots.shoot(p.weapon())
			await frames(25)
		# A waist cut can leave a live crawler. The shell must still be on the
		# carrier. Finish the kill to check the same intact drop in both cases.
		if how == "front" and is_instance_valid(e) and e.health > 0:
			check(e.crawling and e.pieces[e.HIPS].has("gone") and e.gear and e.gear.still_worn() and not warhead(a), "the cut took only the legs and left the warhead on the carrier")
			a.slay(e)
			await frames(2)
		var w = warhead(a)
		said.append(w.mood if w else "gone" if a.awe <= 0 else "up")
		a.awe = 0.0
	check(said == ["up", "up", "up", "lies", "up"], "the scythe sets a warhead off: a warhead that lies there, a warhead on the carrier's back from behind or if you look at the warhead, and a thrown warhead. From the front the warhead is yours %s" % [said])
	fresh(a, p)
	p.guns.assign(had)
	p.loadout.equip(0)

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
	check(died and stood > 12 and came > stood + 3.5 and came < stood + 7, "after a KABOOM the next floor waits until you stand again, and some seconds more (the zombies died after %.1f s, you stood after %.1f, the floor came after %.1f)" % [died, stood, came])

func warheads(a, p) -> void:
	# The carrier comes at the player, faster the nearer the carrier is, and beats the warhead on the floor
	fresh(a, p)
	var e = carrier(a, Vector3(18, 0, 21), "bomb", false)
	check(e.gear and e.pieces.size() == 12 and e.look >= a.Bodies.LOOKS and e.max_health < 200, "the carrier has a warhead on the back, and is made of flesh for all that")
	await frames(20)
	var slow: float = e.speed
	for i in 60 * 9:
		await physics_frame
		if e.gear and e.gear.act >= 0:
			break
	check(e.gear and e.gear.act >= 0 and e.speed > slow * 1.4 and p.health == 100, "the carrier runs at you, faster and faster (%.1f to %.1f m/s), and dives to the floor before you" % [slow, e.speed])
	var kabooms: int = a.city.kaboom.count
	var there: Vector3 = e.position
	await frames(130)
	check(p.health < 60 and p.health > 0 and not warhead(a), "the warhead cracks, and that hurts you badly (%d left)" % p.health)
	check(a.city.kaboom.count == kabooms and (not is_instance_valid(e) or e.health <= 0), "but the KABOOM is wasted, and the carrier is in pieces")
	fresh(a, p)
	e = carrier(a, Vector3(18, 0, 5), "bomb", false)
	await frames(50)
	check(e.gear.act > 0, "the carrier is beating the warhead on the floor")
	p.position = Vector3(18, 0, 11.5)
	await frames(80)
	check(p.health == 100, "and if you run, the bang doesn't reach you (%d)" % p.health)
	# Kill the carrier in the middle of the beating, and the warhead is the player's
	fresh(a, p)
	e = carrier(a, Vector3(18, 0, 5), "bomb", false)
	await frames(50)
	e.hurt(e.health, true)
	await frames(3)
	check(warhead(a) != null and p.health == 100, "kill the beating carrier, and the warhead falls out of the carrier's hands")
	kabooms = a.city.kaboom.count
	var cracked = warhead(a)
	await frames(60)
	var near_zombie = dummy(a, cracked.position * Vector3(1, 0, 1) + Vector3(1.5, 0, 0))
	p.position = Vector3(18, 0, -9)
	var leaks: bool = cracked.split
	cracked.shot()
	await frames(20)
	check(leaks and a.city.kaboom.count == kabooms and warhead(a) == null and near_zombie.health < 100000, "but the carrier has split the warhead, and a split warhead is only good for a dirty bang")
	# A clean kill: the warhead falls off, rolls, and lies there
	fresh(a, p)
	kabooms = a.city.kaboom.count
	e = carrier(a, Vector3(18, 0, 10), "bomb")
	await frames(5)
	aim(p, e.pieces[1].mesh.global_position)
	e.hurt(e.health, true)
	await frames(2)
	var w = warhead(a)
	check(w != null and e.gear == null and e.pieces[11].has("gone"), "kill the carrier and the warhead falls off the carrier's back")
	await frames(200)
	for k in 400: # the shell may still roll
		if not is_instance_valid(w) or w.linear_velocity.length() < 0.1:
			break
		await physics_frame
	check(is_instance_valid(w) and w.mood == "lies" and w.linear_velocity.length() < 0.15 and w.position.y < 1.1 and w.position.y > 0.1 and a.city.kaboom.count == kabooms, "the warhead comes to rest on the floor (%.2f m/s, %.2f m high) and waits" % [w.linear_velocity.length(), w.position.y])
	# An arm left by the scythe can take F before the warhead.
	for limb in get_nodes_in_group("arms"):
		limb.free()
	# Roll the warhead, kick the warhead
	p.position = w.position * Vector3(1, 0, 1) + Vector3(0, 0, -1.5)
	aim(p, w.position)
	await frames(3)
	check("Roll" in p.grabs.tag() and p.grabs.more().size() == 2, "the tag says what you can do with the warhead (%s)" % p.grabs.tag())
	var was: Vector3 = w.position
	a.heard.erase("shell_push")
	await press("use")
	await frames(40)
	check("shell_push" in a.heard, "F sounds a shove against the casing")
	check(w.position.distance_to(was) > 1.0, "F rolls the warhead (%.1f m)" % w.position.distance_to(was))
	await frames(100)
	p.position = w.position * Vector3(1, 0, 1) + Vector3(0, 0, -1.5)
	aim(p, w.position)
	await frames(2)
	was = w.position
	a.heard.erase("shell_boot")
	await press("melee")
	await frames(40)
	check("shell_boot" in a.heard, "V sounds a boot striking the casing")
	check(w.position.distance_to(was) > 2.0 and w.mood == "lies" and a.city.kaboom.count == kabooms, "V kicks the warhead (%.1f m), and that doesn't set the warhead off" % w.position.distance_to(was))
	await frames(120)
	# One shot
	var walker = dummy(a, Vector3(12, 0, 12))
	p.position = Vector3(18, 0, 3)
	aim(p, w.position)
	var where: Vector3 = ((w.position - p.position) * Vector3(1, 0, 1)).normalized()
	p.loadout.take("pistol")
	await frames(30)
	for i in 6: # the warhead isn't big, that far off
		if is_instance_valid(w) and w.mood == "lies":
			aim(p, w.position)
			await click()
	check(is_instance_valid(w) and w.mood == "up", "one shot and the warhead takes off")
	await frames(50)
	check(a.city.kaboom.count == kabooms + 1 and a.city.kaboom.way.dot(where) > 0.85 and not is_instance_valid(w), "and the KABOOM comes from where the warhead went (%.2f)" % a.city.kaboom.way.dot(where))
	# No second KABOOM in the middle of the first
	var second = a.carriers.lays("bomb", Transform3D(Basis(), Vector3(16, 1, 8)), Vector3.ZERO)
	await frames(20)
	second.shot()
	check(second.mood == "lies", "another warhead waits while the KABOOM is coming")
	await frames(60 * 7)
	check(a.city.kaboom.count == kabooms + 1 and (not is_instance_valid(walker) or walker.health < 100000) and (not is_instance_valid(second) or second.is_queued_for_deletion() or second.mood == "down"), "the wave takes that one along, and kills as always")
	await frames(60 * 8)
	# On the carrier's back
	fresh(a, p)
	kabooms = a.city.kaboom.count
	e = carrier(a, Vector3(18, 0, 10), "bomb")
	await frames(3)
	e.wound(11, Vector3.ZERO, 35)
	await frames(20)
	w = warhead(a)
	check(is_instance_valid(e) and e.health <= 0 and w and w.mood == "up" and e.parts and e.parts[0].position.y > 2.5, "hit the warhead on the carrier's back and the warhead drags the carrier along (%.1f m up)" % (e.parts[0].position.y if e.parts else 0.0))
	await frames(40)
	check(a.city.kaboom.count == kabooms + 1, "into the sky, and there comes the KABOOM")
	# An explosion sets the warhead off too, but not a small explosion
	fresh(a, p)
	e = carrier(a, Vector3(18, 0, 14), "bomb")
	e.health = 100000
	a.blast(e.position + Vector3.UP, 3, 70)
	await frames(2)
	var small: bool = e.gear != null and e.health < 100000
	a.blast(e.position + Vector3.UP, 3, 300)
	await frames(2)
	check(small and e.gear == null and warhead(a).mood == "up", "a rocket next to the carrier sets the warhead off, an exploding bullet doesn't")
	# Off the roof, with the carrier or without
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
	check(w and w.mood == "down" and a.city.kaboom.count == kabooms, "thrown off the roof, the warhead goes down with the carrier")
	await frames(120)
	check(a.city.kaboom.count == kabooms + 1 and get_nodes_in_group("warheads").is_empty(), "and goes off in the street")
	# The gravity gun
	await frames(60)
	fresh(a, p)
	kabooms = a.city.kaboom.count
	p.guns.assign([a.Guns.make("gravity")])
	p.loadout.equip(0)
	w = a.carriers.lays("bomb", Transform3D(Basis(Vector3.BACK, 1.5), Vector3(18, 0.6, 9)), Vector3.ZERO)
	await frames(60)
	aim(p, w.position + Vector3.UP * 0.4)
	await frames(20)
	aim(p, w.position + Vector3.UP * 0.4)
	await click()
	check(w in p.caught and w.mood == "held", "the gravity gun takes hold of the warhead")
	await frames(60)
	check(w.position.y > 1.0, "the warhead floats (%.1f m)" % w.position.y)
	aim(p, Vector3(18, 0.1, 13)) # at the floor
	await click()
	await frames(12)
	check(is_instance_valid(w) and w.mood == "up" or a.city.kaboom.count > kabooms, "and where you hurl the warhead, the warhead goes off")
	await frames(60)
	check(a.city.kaboom.count == kabooms + 1, "once")

# What the player can do about the carrier once the carrier is coming through the air.
func dives(a, p) -> void:
	var till := func(e, at: float) -> void:
		for i in 200:
			if not is_instance_valid(e) or not e.gear or e.gear.act >= at:
				return
			await physics_frame
	# The carrier lands at the player's feet
	fresh(a, p)
	var e = carrier(a, HERE + Vector3(0, 0, 4.3), "bomb", false)
	await till.call(e, 0.5)
	var off: float = e.position.distance_to(p.position)
	check(e.gear.split and off < 1.9, "the carrier dives from a few steps off, lands at your feet, and the warhead splits at the first blow (%.1f m)" % off)
	# V
	e.health = 1000
	await frames(6)
	await press("melee")
	var stopped := false
	for i in 20:
		await physics_frame
		stopped = stopped or is_instance_valid(e) and e.gear != null and e.gear.act < 0
	await frames(30)
	check(stopped and p.health == 100 and e.health > 0, "V throws the carrier off stride, and the warhead doesn't crack (%d left)" % p.health)
	var node: Node3D = e.pieces[11].node
	check(node.position.distance_to(e.pieces[11].at) < 0.05, "the warhead is back on the carrier's shoulder")
	await till.call(e, 0.3)
	check(e.gear and e.gear.act >= 0.3, "and the carrier comes again")
	# Hit the warhead once the warhead has split
	fresh(a, p)
	var kabooms: int = a.city.kaboom.count
	var cash: int = a.cash
	e = carrier(a, HERE + Vector3(0, 0, 4.3), "bomb", false)
	await till.call(e, 0.6)
	e.wound(11, Vector3.ZERO, 35)
	await frames(6)
	check(a.city.kaboom.count == kabooms and p.health < 60 and (not is_instance_valid(e) or e.health <= 0), "hit the warhead once the warhead has split and the warhead goes off in your face, without a KABOOM (%d left)" % p.health)
	# Let the carrier finish: a claw just before doesn't save the player, and nobody pays the player
	fresh(a, p)
	cash = a.cash
	e = carrier(a, HERE + Vector3(0, 0, 4.3), "bomb", false)
	for i in 3:
		dummy(a, HERE + Vector3(i - 1.0, 0, 3.0)).health = 60
	await till.call(e, 1.25)
	p.hurt(8, p.position + Vector3.BACK)
	await frames(50)
	check(p.health < 65 and p.fall.how != "", "a claw just before the warhead cracks doesn't save you (%d left)" % p.health)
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
	e.gear.rest = INF # the carrier would be here before that
	p.smith.light(e, 6.0, 1)
	await frames(80)
	check(e.gear and e.gear.fuse > 1.5, "a convict on fire has a fuse")
	await frames(200)
	check(a.city.kaboom.count == kabooms + 1, "and then the warhead goes off")
	await frames(60)
	fresh(a, p)
	kabooms = a.city.kaboom.count
	e = carrier(a, Vector3(18, 0, 14), "bomb")
	e.gear.rest = INF # the carrier would be here before that
	p.smith.light(e, 6.0, 1)
	await frames(80)
	e.hurt(e.health, true)
	await frames(3)
	check(warhead(a) and warhead(a).fuse > 1.0 and warhead(a).mood == "lies", "kill the carrier first, and the warhead lies there with the fuse still burning")
	await frames(200)
	check(a.city.kaboom.count == kabooms + 1, "until the warhead goes off")
	await frames(60)

func belts(a, p) -> void:
	fresh(a, p)
	p.guns.assign([a.Guns.make("pistol"), a.Guns.make("smg")])
	p.loadout.equip(0)
	use_up(p)
	var e = carrier(a, Vector3(18, 0, 10), "ammo")
	check(e.gear and e.pieces.size() == 13, "a dead soldier, hung with belts and a crate")
	e.hurt(e.health, true)
	await frames(10)
	var pile = get_first_node_in_group("piles")
	check(pile and pile.share == 1.0 and pile.things.size() >= 6 and e.gear == null, "shoot the carrier in the head and all the ammo falls off")
	await frames(60)
	p.position = pile.things[0].position * Vector3(1, 0, 1)
	await frames(4)
	check(p.guns.all(p.loadout.is_full) and pile.taken, "walk over the ammo, and every gun is full")
	await frames(60)
	check(not is_instance_valid(pile), "and the ammo is gone")
	await cooked(a, p)

func use_up(p) -> void:
	for g in p.guns:
		g.ammo = 1
		g.reserve = 0

func cooked(a, p) -> void:
	# The carrier's belts are hit
	fresh(a, p)
	use_up(p)
	var e = carrier(a, Vector3(18, 0, 10), "ammo")
	var near_zombie = dummy(a, Vector3(19.5, 0, 10.5))
	var far_off = dummy(a, Vector3(16, 0, 12))
	await frames(2)
	e.wound(11, Vector3(0, 0, -0.2), 35)
	await frames(30)
	check(e.gear and e.gear.cooks and e.health > 0, "hit the carrier's belts and the belts begin to go off, and the carrier dances")
	p.position = Vector3(18, 0, 8.2)
	await frames(120)
	for i in 3: # where the bullets fly is chance
		if p.health == 100:
			a.carriers.cook(900 + i, p.position + Vector3(0.6, 1.0, 1.2), null)
			await frames(140)
	check(near_zombie.health + far_off.health < 200000 and p.health < 100 and p.health > 40, "the bullets fly everywhere: that hurts the zombies (%d) and you (%d)" % [200000 - near_zombie.health - far_off.health, 100 - p.health])
	p.position = HERE # or the player would have the ammo before the ammo lies there
	use_up(p)
	await frames(20)
	for i in 300: # how long the carrier dances is chance
		if get_first_node_in_group("piles"):
			break
		await physics_frame
	var pile = get_first_node_in_group("piles")
	check((not is_instance_valid(e) or e.health <= 0) and pile and pile.share == 0.5, "the belts kill the carrier, and half of the ammo is left (%s, %s)" % [e.health if is_instance_valid(e) else "gone", pile.share if pile else "no ammo"])
	if not pile:
		return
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
	check(a.carriers.cooking.size() == 1, "blow the carrier apart and the ammo goes off too")
	await frames(140)
	var pile = get_first_node_in_group("piles")
	check(pile and pile.share == 0.5 and a.carriers.cooking.is_empty(), "and leaves half")
	# With the carrier's helmet
	fresh(a, p)
	e = carrier(a, Vector3(18, 0, 10), "ammo")
	await frames(2)
	e.wound(1, Vector3(0, 0.1, -0.15), 35)
	await frames(3)
	check(e.gear.helmet == null, "a helmet flies off when you shoot at the helmet")
	# A bang next to what lies there
	fresh(a, p)
	pile = a.carriers.lays("ammo", Transform3D(Basis(), Vector3(18, 0.5, 10)), Vector3.ZERO)
	await frames(40)
	a.blast(Vector3(18, 0.5, 10), 3, 200)
	await frames(2)
	check(pile.share == 0.5 and a.carriers.cooking.size() == 1, "a blast sets the ammo off on the floor as well")
	await frames(150)

func axes(a, p) -> void:
	fresh(a, p)
	var steel := range(a.carriers.Axe.LASTS + 1).map(func(n: int) -> Dictionary: return a.carriers.Axe.steel(n))
	check(steel.all(func(s: Dictionary) -> bool: return not a.Gore.loose(s).has(1)) and steel[-1].cells.count(1) > 20, "no block hangs in the air under a worn blade (%s blocks left)" % [steel.map(func(s: Dictionary) -> int: return s.cells.count(1))])
	p.guns.assign([a.Guns.make("rifle")])
	p.loadout.equip(0)
	var e = carrier(a, Vector3(18, 0, 4.9), "axe")
	check(e.gear and e.size > 1.2 and e.max_health > 250, "a big zombie, with an axe in the skull (%d health)" % e.max_health)
	await frames(4)
	aim(p, e.pieces[1].mesh.global_position)
	await frames(2)
	check("skull" in p.grabs.tag(), "the tag says what F does (%s)" % p.grabs.tag())
	await press("use")
	check(p.axe and p.holds.has("axe") and e.gear.pulled == p.axe, "F takes hold of the axe")
	await frames(20)
	check(e.health > 0 and p.one.much > 0.9, "pulling takes a moment, and your other hand still has the gun")
	var loaded: int = p.weapon().ammo
	Input.action_press("shoot")
	await frames(20)
	Input.action_release("shoot")
	check(p.weapon().ammo < loaded, "which still shoots")
	await frames(20)
	check(e.health <= 0 and p.axe and p.axe.loose and p.holds.has("axe") and get_node_count_in_group("axes") == 0, "you rip the axe out, and that kills the carrier")
	await frames(40)
	# Also out of the head of an executioner who lies on the floor or gets up
	for how: String in ["lies", "gets up"]:
		fresh(a, p)
		p.guns.assign([a.Guns.make("rifle")])
		p.loadout.equip(0)
		var low = carrier(a, Vector3(18, 0, 4.7), "axe")
		await frames(4)
		low.limp()
		low.held = 0.0
		for i in 400:
			await physics_frame
			if how == "lies" and i > 14 or low.getting_up > 0 and low.parts.is_empty():
				break
		var head: Vector3 = low.pieces[1].node.global_position
		p.position = head * Vector3(1, 0, 1) + Vector3(0, 0, -1.3)
		await frames(2)
		aim(p, low.pieces[1].node.global_position)
		await frames(2)
		var state := [low.parts.size() > 0, low.getting_up > 0]
		check(state[["lies", "gets up"].find(how)] and "skull" in p.grabs.tag(), "the executioner %s, and the tag still offers the axe (%s, %s)" % [how, p.grabs.tag(), state])
		await press("use")
		await frames(60)
		check(low.health <= 0 and p.axe and p.axe.loose, "and F rips the axe out, too")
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
	check(worn.get_faces().size() < a.carriers.Axe.worn(0).get_faces().size() * 1.6 and worn != a.carriers.Axe.worn(0), "and you see the damage")
	# Reloading puts the axe away for a moment
	p.weapon().ammo = 3
	await press("reload")
	await frames(25)
	check(not p.holds.has("axe") and p.reloading > 0, "to reload you put the axe in your belt")
	await frames(int(p.weapon().stats.reload * 60) + 40)
	check(p.holds.has("axe") and p.weapon().ammo == p.weapon().stats.mag, "and then the axe is back in your hand")
	# V kept down puts the axe away, and kept down again takes the axe out. A tap hits
	for d in get_nodes_in_group("bodies") + get_nodes_in_group("arms"):
		d.free()
	await press("use")
	await frames(30)
	check(p.holds.has("axe"), "F leaves the axe in your hand")
	var keeps := func(secs: float, key := "melee") -> void:
		Input.action_press(key)
		await frames(int(secs * 60))
		Input.action_release(key)
		await frames(20)
	var bites: int = p.axe.bites
	p.axe.swing = 9.0
	await press("melee")
	await frames(3)
	check(p.holds.has("axe") and p.axe.swing < 0.2, "a tap of V swings the axe, also at nobody")
	await frames(60)
	p.axe.swing = 9.0
	await keeps.call(0.5)
	check(not p.holds.has("axe") and p.axe != null and p.axe.swing > 1, "V kept down puts the axe in your belt, and doesn't strike a blow")
	check(p.axe.waits() == "[V] Keep V down: take your axe out" or a.hud.learnt("drawn") > 0, "and the tag says how you get the axe back")
	await keeps.call(1.6)
	check(p.holds.has("axe") and p.axe.bites == bites, "V kept down again puts the axe in your hand, and the axe stays there however long you keep V down")
	# A used axe says so, but not before something the player would buy
	a.hud.known.clear()
	a.hud.known.cuts = 5
	await frames(80)
	check(p.axe.says().begins_with("[V] Keep V down"), "a used axe says how you put the axe away (%s)" % p.axe.says())
	a.cash = 0
	var crate = a.yard.stand("ammo", "", a.level.to_local(p.position - p.basis.z * 1.5), p.rotation.y, 0.0)
	await frames(60)
	check(p.grabs.what == "shop" and p.axe.says() == "" and a.hud.asked.contains("Ammo"), "but not before a crate of ammo (%s, %s)" % [p.axe.says(), a.hud.asked])
	crate.free()
	# With an arm in that hand the axe can't come out, and no tag says so
	await keeps.call(0.5)
	a.Graft.Club.new(p, "arm1", 4, p.camera.global_transform)
	await frames(30)
	check(p.holds.has("club") and p.axe.waits() == "", "an arm in your hand: nothing about the axe")
	await press("use")
	await frames(30)
	check(p.holds.has("club") and not p.axe.wanted, "and F leaves the arm and the axe in place")
	await keeps.call(0.5)
	check(not p.holds.has("club") and not p.holds.has("axe"), "V kept down drops the arm")
	await keeps.call(0.5)
	check(p.holds.has("axe"), "and the next time the axe comes out")
	# With a zombie's arm nailed on as well
	p.graft.puts_on_at_once("brute")
	await frames(10)
	check(p.holds.has("axe") and p.graft.how == "on", "the arm and the axe together, and the axe is in your hand")
	await keeps.call(2.0, "use")
	check(p.holds.has("axe") and p.graft.how == "on", "F doesn't tear that arm off with an axe in the arm's hand")
	await keeps.call(0.5)
	check(not p.holds.has("axe") and p.graft.how == "on" and p.holds.has("graft"), "V puts the axe away, and that arm stays on")
	var far = dummy(a, p.position - p.basis.z * 5.0)
	far.health = 300
	await frames(3)
	await keeps.call(0.6)
	check(not p.holds.has("axe") and p.graft.since < 2, "with a zombie near, V kept down is that arm's slam (%.1f)" % p.graft.since)
	far.free()
	await frames(120)
	await keeps.call(0.5)
	check(p.holds.has("axe"), "and with nobody about V kept down gets the axe out")
	await keeps.call(0.5)
	await keeps.call(1.5, "use")
	check(p.graft.how == "", "F tears the arm off")
	for d in get_nodes_in_group("arms"):
		d.free()
	# A zombie right before the player: a tap cuts the zombie at once, and with V kept down the axe is away after that
	await keeps.call(0.5)
	check(p.holds.has("axe"), "and the axe is still there")
	var zombie = dummy(a, p.position + Vector3(0, 0, 1.4))
	zombie.health = 100000
	await frames(3)
	p.axe.swing = 9.0
	Input.action_press("melee")
	await frames(3)
	check(p.axe.swing < 0.2, "with a zombie in reach the axe hits at once")
	await frames(60)
	Input.action_release("melee")
	await frames(20)
	check(not p.holds.has("throat") and not p.holds.has("axe"), "and with V kept down the axe is in your belt after that")
	zombie.free()
	await keeps.call(0.5)
	# Whatever else wants that hand
	var throat = dummy(a, p.position + Vector3(0, 0, 1.4))
	throat.health = 300
	await frames(3)
	await press("use")
	await frames(20)
	check(p.holds.has("throat") and not p.holds.has("axe") and p.axe, "a throat goes before the axe")
	p.holds.drop("throat")
	await frames(60)
	check(p.holds.has("axe"), "and after that the axe is there again")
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
			check(not p.holds.has("axe") and p.axe, "with something on your face, the axe is in your belt")
			clear(a)
			p.leech = null
			await frames(60)
		else:
			p.fall.steady = 0
			p.fall.knocked(Vector3.FORWARD)
			await frames(5)
			check(not p.holds.has("axe") and p.axe, "and when you're knocked over")
			await frames(60 * 4)
	check(p.holds.has("axe"), "you never lose the axe")
	# The axe breaks
	p.axe.bites = a.carriers.Axe.LASTS - 1
	var last = dummy(a, p.position + Vector3(0, 0, 2.0))
	last.health = 300
	last.max_health = 300
	var next_one = dummy(a, p.position + Vector3(0.9, 0, 2.2))
	next_one.health = 300
	p.rotation.y = PI
	await press("melee")
	await frames(50)
	check(p.axe == null and not p.holds.has("axe") and [last, next_one].filter(func(d) -> bool: return d.health <= 0).size() == 1, "after fourteen bites the axe breaks off in the last zombie, and cuts nobody behind that zombie")
	await frames(20)
	check(not p.limbs.place.is_valid() and p.one.much < 0.1, "and both your hands are on the gun again")
	# The carrier's head comes off
	fresh(a, p)
	e = carrier(a, Vector3(18, 0, 9), "axe")
	await frames(2)
	e.sever(1, Vector3.UP * 3)
	e.lose(1)
	await frames(80)
	var lies = get_first_node_in_group("axes")
	check(e.health <= 0 and lies and lies.stuck and get_node_count_in_group("axes") == 1, "shoot off the carrier's head and the axe drops, and stands there in the floor")
	check(lies.global_position.y > 0.35 and lies.global_position.y < 0.95 and (lies.global_transform * a.carriers.Axe.HEAD_AT).y < 0.2, "blade down, with the haft where your hand is (%.2f)" % lies.global_position.y)
	p.position = lies.global_position * Vector3(1, 0, 1) + Vector3(0, 0, -1.2)
	aim(p, lies.global_position)
	await frames(2)
	await press("use")
	await frames(40)
	check(p.axe and p.axe.loose and get_nodes_in_group("axes").is_empty(), "F picks the axe up")
	# With friends the leader's yes takes a moment, and an enemy may have grabbed the player by then (#87)
	p.axe.drops()
	var post := RefCounted.new()
	check(p.holds.take("rail", post) and not p.holds.free_for("axe"), "the left hand holds on to something")
	get_first_node_in_group("axes").taken(true)
	await frames(2)
	check(p.axe == null and get_node_count_in_group("axes") == 1, "a player in stronger hands gets no axe, and the axe falls back instead of vanishing (%d)" % get_node_count_in_group("axes"))
	p.holds.end("rail")
	get_first_node_in_group("axes").taken(true)
	await frames(2)
	check(p.axe and p.axe.loose and get_nodes_in_group("axes").is_empty(), "and then the axe can be taken")
	# Killed any other way
	fresh(a, p)
	e = carrier(a, Vector3(18, 0, 9), "axe")
	await frames(2)
	e.hurt(e.health)
	await frames(80)
	check(get_node_count_in_group("axes") == 1, "the axe falls out of a dead carrier too")
	# The player dies with the axe
	fresh(a, p)
	a.carriers.Axe.new(p).pick_up(a.carriers.lays("axe", Transform3D(Basis(), Vector3(18, 1, 4)), Vector3.ZERO))
	get_first_node_in_group("axes").free()
	a.carriers.loose.clear()
	await frames(5)
	a.over = true
	await frames(5)
	check(p.axe == null and not p.holds.has("axe"), "when you die the axe falls out of your hand")
	a.over = false
	fresh(a, p)

# An axe in your hand, whole.
func armed(a, p) -> void:
	var laid_axe = a.carriers.lays("axe", Transform3D(Basis(), p.position + Vector3(0, 1, 1)), Vector3.ZERO)
	laid_axe.taken(true)
	await frames(40)

func chops(a, p) -> void:
	# Running with an empty gun: the axe stays in the hand
	fresh(a, p)
	p.guns.assign([a.Guns.make("rifle")])
	p.loadout.equip(0)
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
	check(changes <= 1, "running with an empty gun the axe doesn't go in and out of your belt (%d times)" % changes)
	await frames(int(p.weapon().stats.reload * 60) + 90)
	check(p.holds.has("axe") and p.weapon().ammo > 0, "stand still and you reload, and then the axe is back")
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
	check(p.holds.has("throat"), "F a moment too early still gets the zombie by the throat")
	p.holds.drop("throat")
	await frames(70)
	check(p.holds.has("axe"), "and the axe comes back afterwards")
	clear(a)
	for d in get_nodes_in_group("bodies"):
		d.free()
	await frames(2)
	# Through the floor
	fresh(a, p)
	var laid_axe = a.carriers.lays("axe", Transform3D(Basis(), p.position + Vector3(0, 1, 1.0)), Vector3.ZERO)
	await frames(60)
	check(laid_axe.stuck and p.grabs.what == "axe", "one that stands before you, you can take (%s, %s, %s)" % [laid_axe.stuck, p.grabs.what, laid_axe.global_position - p.position])
	laid_axe.global_position.y -= 3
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
	check(frozen and e.health <= 0 and warhead(a) and warhead(a).mood == "lies", "a frozen carrier shatters, and the warhead doesn't")
	fresh(a, p)
	e = carrier(a, Vector3(18, 0, 4.4), "bomb")
	await frames(2)
	await press("use")
	await frames(25)
	check(p.holds.has("throat") and e.gear and e.gear.act < 0, "you can hold the carrier by the throat, and then the carrier can't beat the warhead on the floor")
	e.gear.hit(11, Vector3.ZERO, 10)
	await frames(3)
	check(not p.holds.has("throat") and warhead(a).mood == "up", "the warhead goes off in your hand")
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
		check(e.health > 0 and e.gear == null and e.pieces.slice(11).all(func(piece) -> bool: return piece.has("gone")), "a carrier raised by a necromancer has no %s any more" % what)
		e.hurt(99999)
		await frames(3)
	check(a.carriers.loose.size() <= 3, "and nobody has one twice")
	# Two carriers, and a KABOOM from somewhere else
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
	# A friend comes in later, and nonsense comes from another player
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
	p.loadout.equip(0)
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
	check(get_nodes_in_group("warheads").is_empty() and a.carriers.loose.is_empty(), "climb on without the warhead and the warhead doesn't come along")
	var shook := 0.0
	for i in 150:
		await physics_frame
		shook = maxf(shook, p.shake)
	check(shook > 1.4 and a.city.kaboom.count == kabooms and p.health == 100, "the warhead goes off in the empty floor below, which you only feel (%.1f)" % shook)

# Where there are doors, crates and walls.
func indoors_with_bomb(a, p) -> void:
	fresh(a, p)
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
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
	check(not p.axe.reaches(e), "there's a door between you and the zombie")
	await press("melee")
	await frames(40)
	check(d.broken and p.axe.bites == 0, "the axe takes the door off the hinges, and that costs the axe nothing")
	check(not is_instance_valid(e) or e.health < 300 and not e.sliced, "the door flies at the zombie that stood behind the door, and the zombie isn't cut through a door")
	clear(a)
	# A crate, and an axe that stood on the crate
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
	check(a.map[cell] == ".", "the axe splits a crate")
	check(high < 1.2 or stuck.global_position.y - a.floor_y(2) < 1.0, "and what stood on the crate comes down (%.1f m to %.1f)" % [high, stuck.global_position.y - a.floor_y(2)])
	stuck.queue_free()
	# A window, also when the player doesn't stand in the middle of the window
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
	check(p.axe.bites == 1, "stone takes a piece out of the axe (%d)" % p.axe.bites)
	fresh(a, p, p.position)

func fresh_axe(p) -> void:
	p.axe.bites = 0
	p.axe.swing = 9.0

# You want what stuck in the boss, and your hands are full.
func swaps(a, p) -> void:
	fresh(a, p, await on_floor(a, 10))
	p.guns.assign([a.Guns.make("pistol"), a.Guns.make("rifle", 2, "bayonet", {rail = "rifle_torch"})])
	p.loadout.equip(1)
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
	check(p.grabs.what == "throat", "a zombie right before you comes first (%s)" % p.grabs.what)
	clear(a)
	await frames(2)
	check(name in "".join(p.grabs.more()), "the tag says which gun you'd leave here (%s)" % [p.grabs.more()])
	await press("use")
	await frames(3)
	var prize = a.carriers.prize
	check(p.weapon().id == "scythe" and prize and prize.gun and prize.gun.level == 2 and prize.lying, "F swaps the guns, and yours stands there now")
	check(name in p.grabs.tag(), "and the tag names your gun (%s)" % p.grabs.tag())
	var said: Array = a.carriers.list()
	await press("use")
	await frames(3)
	check(p.weapon().id == "rifle" and p.weapon().level == 2 and p.weapon().ammo == 21 and a.carriers.prize.gun.id == "scythe", "and F gives you back the gun you had, as you left that gun")
	a.carriers.clear()
	for v in said:
		a.carriers.again(v)
	check(said.size() == 1 and a.carriers.prize and a.carriers.prize.gun.id == "rifle" and a.carriers.prize.gun.ammo == 21 and a.carriers.prize.gun.fit == "bayonet" and a.carriers.prize.gun.extras == {rail = "rifle_torch"} and a.carriers.prize.look.find_child("rifle_torch", true, false), "who comes in later sees that too")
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
		var prize = a.carriers.prize
		await frames(3)
		var hidden: bool = kind in Prize.SURPRISE
		check(prize.is_visible_in_tree() != hidden and get_nodes_in_group("playing_prize_pulse").is_empty() == hidden, "the %s %s" % [kind, "gives nothing away" if hidden else "shows the prize"])
		check(absf(prize.global_basis.get_scale().x - 1) < 0.05, "the prize in the %s has the normal size (%.2f)" % [kind, prize.global_basis.get_scale().x])
		var seen: bool = prize.on == b and prize.global_position.distance_to(b.middle() if b.giant else b.position + Vector3.UP * 2) < 14
		check(seen and prize.weapon in Prize.wonders() and prize.weapon != "scythe", "a %s sticks in the %s, and you don't have one" % [prize.weapon, kind])
		b.health = b.max_health / 4
		b.chief.sure = false
		await until(func() -> bool: return prize.lying, 6)
		check(prize.lying and prize.is_visible_in_tree() and a.is_roof(prize.global_position) and prize.on == null and absf(prize.global_basis.get_scale().x - 1) < 0.05, "the prize is torn loose at the last change and stands on the roof (%s)" % prize.global_position)
		check(p.position.distance_to(prize.global_position) < 11, "near you (%.1f m)" % p.position.distance_to(prize.global_position))
		if kind == "boss":
			clear(a)
			p.position = prize.global_position + Vector3(0, 0, -1.6)
			p.rotation.y = PI
			await frames(2)
			check(p.grabs.tag() == "[F] Take the " + a.Guns.ALL[prize.weapon].name and p.grabs.more().size() > 0, "the tag says what the prize is (%s)" % p.grabs.tag())
			var id: String = prize.weapon
			await press("use")
			check(p.weapon().id == id and a.carriers.prize.gun, "F takes the prize, and the gun you had stands there now")
			await frames(3)
			p.guns.assign([a.Guns.make("pistol"), a.Guns.make("scythe")])
			p.loadout.equip(0)
		clear(a)
	# Dead at once
	var mid: Vector3 = await on_floor(a, 5)
	you(a, p, mid + Vector3(0, 0, 6))
	var b = chief(a, mid, "hurler")
	a.carriers.arm(b)
	var prize = a.carriers.prize
	a.slay(b)
	await frames(110)
	check(is_instance_valid(prize) and prize.lying, "kill the boss before that and you still get the prize")
	var heap = get_first_node_in_group("piles")
	check(heap and heap.swallowed and heap.share == 1.0, "and everything the boss had swallowed falls out of the boss")
	if not heap:
		return
	p.guns[0].reserve = 0 # only now: a piece once flew all the way to the player, and an empty gun takes the whole load at once
	p.guns[0].ammo = 0
	p.position = heap.things[0].position * Vector3(1, 0, 1) + Vector3.UP * a.floor_y(5)
	await frames(4)
	check(p.loadout.is_full(p.guns[0]), "with ammo for all your guns")
	a.carriers.leave()
	await frames(60)
	check(a.carriers.prize == null and get_nodes_in_group("piles").is_empty(), "what you leave behind stays down there")
	await frames(150)
