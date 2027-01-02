extends "res://test/test_coop.gd"
# Every kind of enemy, the same for all players. test/coop.sh starts the players: SUITES=kinds scripts/test.sh

# Each player runs into a zombie that hunts the other player (bulk.gd), and the zombie is down for both.
func runs_into_one() -> void:
	var p = a.player
	var open := func(c: Vector2i) -> bool: return range(5).all(func(k: int) -> bool: return a.map.get(c - Vector2i(0, k), " ") == "." and not a.Floors.near_stairs(c - Vector2i(0, k)))
	var from: Array = a.map.keys().filter(open)
	from.sort_custom(func(b: Vector2i, c: Vector2i) -> bool: return b.x < c.x)
	var c: Vector2i = from[0] if who == 0 else from[-1]
	await all_at("one in each way")
	var one := put("walker", a.cell_center(c.x, c.y - 2) + Vector3.UP * a.floor_y(a.wave), 1 - who, 0.0)
	await wait(0.2)
	p.god = false # or the player would never be out of breath
	p.velocity = Vector3.ZERO
	p.position = one.position + Vector3(0, 0.05, 2.6)
	p.rotation.y = 0
	p.stamina = 1.0
	Input.action_press("forward")
	Input.action_press("sprint")
	var down := await until(func() -> bool: return not one.parts.is_empty(), 3)
	Input.action_release("forward")
	Input.action_release("sprint")
	p.god = true
	check(down and p.stamina < 0.95, "run into a zombie that hunts your friend, and the zombie goes down (%.2f breath left)" % p.stamina)
	await all_at("both are down")
	await wait(3)
	await same("and get up again")
	one.hurt(9999)
	await until(func() -> bool: return a.coop.roll.is_empty(), 6)
	await all_at("and gone")

# The enemies that are more than a pose.
func kinds() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	p.position = Vector3(10 + who * 14, 0, 16)
	await until(func() -> bool: return "tread" in a.Sfx.all, 30) # on a busy machine that takes longer than all of this
	await all_at("begin")
	if who == 0:
		for k in 6:
			put("walker", Vector3(8 + k * 3, 0, 8), k % 2)
		put("brute", Vector3(12, 0, 6), 1)
		put("boss", Vector3(20, 0, 6), 0).charge = 9e9 # the ram doesn't run off
	await wait(2)
	check(a.coop.roll.size() == 8, "everybody has the enemies (%d)" % a.coop.roll.size())
	await same("big enemies")
	check(await until(func() -> bool: return "tread" in a.heard, 3), "both players hear the ram put a foot down")
	await all_at("heard the ram")
	var made: Array = a.Sfx.all.tread
	if of_kind("boss").any(a.coop.mine): # the player that the ram is after has only just come, and that player's machine is still making the sounds
		a.Sfx.all.erase("tread")
	else:
		a.heard.erase("tread")
		check(await until(func() -> bool: return "tread" in a.heard, 3), "also while the player that the ram is after has no sounds yet")
	await all_at("heard the ram without sounds")
	a.Sfx.all.tread = made
	for e in of_kind("boss"):
		e.max_health = 100000
		e.health = 100000
		e.told = 100000
	await all_at("one big boss")
	for i in 60: # both at once, never in step with the messages
		for e in of_kind("boss"):
			e.hurt(25)
		await wait(randf_range(0.02, 0.07))
	await all_at("both shot the ram")
	await wait(0.8)
	for e in of_kind("boss"):
		check(e.health == 100000 - 60 * 25 * 2, "every shot of both counts (%d of %d)" % [100000 - e.health, 60 * 25 * 2])
	await all_at("counted")
	# Nailed to a wall by a bolt
	var nailed := func() -> bool: return a.coop.roll.values().any(func(e) -> bool: return e.pieces[0].mesh.has_node("stake") and e.position.y > 0.2)
	if who == 0:
		var e = put("walker", Vector3(14, 0, 24), 0)
		var wall := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(4, 4, 0.4)
		wall.add_child(shape)
		wall.position = Vector3(14, 2, 27)
		a.level.add_child(wall)
		var bolt = p.shots.Arrow.new()
		bolt.arena = a
		bolt.bolt = true
		bolt.gun = {id = "crossbow"}
		bolt.stats = a.Guns.make("crossbow").stats
		bolt.position = e.position + Vector3.UP
		a.game.add_child(bolt)
		await frames(3)
		bolt.Stake.new(bolt, e, bolt.Stake.behind(a, {collider = e}, Vector3.BACK), Vector3.BACK)
		await until(func() -> bool: return not is_instance_valid(e) or not e.stake, 12)
		check(is_instance_valid(e) and e.health > 0, "the zombie gets off the wall again")
		wall.free()
		await all_at("off the wall")
		e.hurt(99999)
	else:
		check(await until(nailed, 8), "TWO sees the zombie hang there on the bolt")
		check(await until(func() -> bool: return not nailed.call(), 9), "and get off")
		await all_at("off the wall")
	await all_at("and dead")
	if who == 0:
		put("summoner", Vector3(14, 0, 24), 1)
	var casts := func() -> bool:
		p.position = Vector3(10 + who * 14, 0.05, 16) # the ram pushes a player about, and a summoner with a player right beside never casts, but attacks
		return a.coop.roll.values().any(func(e) -> bool: return e.kind == "summoner" and e.casting > 1)
	check(await until(casts, 30), "the summoner's ritual shows") # the ram is in the same room, and a blow of the ram stops the ritual
	await wait(1)
	check(a.coop.roll.values().filter(func(e) -> bool: return e.frenzy > 0).size() >= 7, "and drives all the zombies mad (%d)" % a.coop.roll.values().filter(func(e) -> bool: return e.frenzy > 0).size())
	await all_at("mad")
	for e in a.coop.roll.values():
		if e.kind == "summoner" and who == 1:
			e.hurt(1)
	await until(func() -> bool: return not a.coop.roll.values().any(func(e) -> bool: return e.casting >= 0), 4)
	check(a.coop.roll.values().all(func(e) -> bool: return e.frenzy == 0), "until the summoner is hit")
	await all_at("calm")
	if who == 0:
		for e in a.coop.roll.values():
			if e.boss: # all three phases of the boss at once
				e.chief.sure = true
			e.hurt(99999 if e.kind != "walker" else e.health) # in one piece, for the necromancer
	check(await until(func() -> bool: return a.coop.roll.is_empty(), 6), "the enemies die for everybody (%d left)" % a.coop.roll.size())
	await wait(2.5)
	var up: Array = get_nodes_in_group("bodies").filter(func(e) -> bool: return e.parts.is_empty() or not e.is_physics_processing())
	check(up.is_empty(), "and fall down, whichever player the enemies were after (%d still stand)" % up.size())
	var necro = put("necromancer", Vector3(16, 0, 12), 1) if who == 0 else null
	var most := [0] # a function keeps a separate copy of a number
	await until(func() -> bool:
		most[0] = maxi(most[0], a.coop.roll.values().map(func(e) -> int: return e.revivals.size() if e.kind == "necromancer" else 0).max() if a.coop.roll else 0)
		return a.coop.roll.size() > 1, 16)
	var fate: Array = ["freed"] if who == 0 and not is_instance_valid(necro) else [necro.health, necro.position, necro.whose, necro.casting, "attack %.1f, fierce %.1f, reeling %.1f, staff %s, %d bodies to raise of %d" % [necro.attack, necro.fierce, necro.reeling, not necro.unarmed(), necro.subjects().size(), get_node_count_in_group("bodies")], p.position, a.coop.mates.values().map(func(m: Node3D) -> Vector3: return m.position)] if who == 0 else []
	check(most[0] > 0, "bodies come together for everybody (%d at once) %s" % [most[0], fate])
	check(a.coop.roll.size() > 1, "and get up (%d)" % (a.coop.roll.size() - 1))
	await wait(1.5)
	for e in a.coop.roll.values():
		if e.whose != who and e.kind == "walker": # a leg off, and nothing else
			e.sever(2, Vector3.UP)
			e.lose(2)
	await same("the raised")
	for e in a.coop.roll.values():
		if e.whose == who:
			e.hurt(99999)
	await until(func() -> bool: return a.coop.roll.is_empty(), 6)
	await runs_into_one()
	await wait(0.6)
	check(await until(func() -> bool: return a.coop.roll.is_empty(), 6), "and can be killed again (%d left)" % a.coop.roll.size())
	await all_at("killed")
	if who == 0:
		put("floater", Vector3(12, 0, 14), 1)
		put("floater", Vector3(22, 0, 14), 0)
	check(await until(func() -> bool: return a.coop.roll.values().filter(func(e) -> bool: return e.air > 0.9 and e.position.y > 1).size() == 2, 5), "the bloated fill up and float")
	check(a.coop.roll.values().all(func(e) -> bool: return e.pieces[0].mesh.scale.x > 0.9), "and the bloated look full")
	await same("bloated")
	for e in a.coop.roll.values():
		if e.whose != who: # each bursts the other's
			e.hurt(9999)
	check(await until(func() -> bool: return a.coop.roll.is_empty() and get_nodes_in_group("enemies").is_empty(), 5), "burst for everybody")
	await wait(1)
	await havoc(0.5)
	await same("the end")

# The bosses: the player that the boss isn't after sees the boss change, feels what the boss does, and hurts the boss as much.
func chiefs() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	await all_at("begin")
	for kind: String in a.Boss.KINDS:
		p.position = Vector3(14 + who * 6, 0, 20)
		p.velocity = Vector3.ZERO
		if who == 0:
			var made = put(kind, Vector3(17, 0, 8), 1)
			made.charge = 9e9
		check(await until(func() -> bool: return of_kind(kind).size() == 1, 5), "a %s comes" % kind)
		var b = of_kind(kind)[0]
		b.charge = 9e9
		b.attack = 9e9
		calm_down(b)
		b.speed = 0.0
		await wait(1.0)
		check(b.whose == 1 or b.calm(), "the boss is after TWO")
		await all_at(kind)
		if who == 0: # and ONE hurts the boss
			b.hurt(b.max_health * 2)
		check(await until(func() -> bool: return b.chief.phase == 1, 3), "everybody sees the boss change (%d of %d)" % [b.health, b.max_health])
		await wait(3.2 if kind != "climber" else 9.0) # that one falls, and has to climb up again
		await all_at(kind + " changed")
		b.charge = 9e9
		calm_down(b)
		if kind == "climber":
			await antennas(b)
		p.fall.how = ""
		p.god = false
		p.safe = -1.0
		p.health = 100
		p.position = Vector3(16 + who * 2, 0, 14)
		await wait(0.3)
		if who == 1:
			b.does("ring", Vector3(17, 0, 10), Vector3.ZERO, 14.0)
		await until(func() -> bool: return p.health < 100, 4)
		check(p.health < 100, "and feels what the boss does to the floor (%d)" % p.health)
		p.god = true
		await all_at(kind + " did that")
		b.chief.lately = 0.0
		if who == 0:
			b.hurt(b.max_health * 2)
		check(await until(func() -> bool: return b.chief.phase == 2, 3), "and again")
		await wait(3.2 if kind != "climber" else 9.0)
		b.charge = 9e9
		calm_down(b)
		await same(kind + " again")
		b.chief.sure = true
		if who == 0:
			b.hurt(b.max_health * 2)
		check(await until(func() -> bool: return of_kind(kind).is_empty(), 4), "the boss dies for both")
		for e in a.coop.roll.values(): # enemies that the boss dug up, or let fall
			e.hurt(99999)
		check(await until(func() -> bool: return a.coop.roll.is_empty(), 4), "and so do the enemies that came with the boss")
		await until(func() -> bool: return not get_node_count_in_group("bowing"), 12)
		await all_at(kind + " is dead")
		for e in get_nodes_in_group("bodies"):
			e.queue_free()
		await wait(0.5)

# THE TAILOR sews a loop around TWO: both see the loop, TWO is tiny, ONE sees a tiny friend, and the thread tears for TWO alone (tailor.gd, tiny.gd).
func tinies() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	p.position = Vector3(12 + who * 10, 0, 20)
	p.velocity = Vector3.ZERO
	await all_at("begin")
	if who == 0:
		var made = put("tailor", Vector3(20, 0, 10), 1)
		made.charge = 9e9
	check(await until(func() -> bool: return of_kind("tailor").size() == 1, 5), "THE TAILOR comes")
	var b = of_kind("tailor")[0]
	b.charge = 9e9
	b.attack = 9e9
	b.curse_in = 9e9
	b.speed = 0.0
	check(await until(func() -> bool: return b.shop != null and b.tables.size() > 0, 5), "the shop lies on both floors")
	FileAccess.open(notes + "/%d.shop" % who, FileAccess.WRITE).store_string(str(b.tables.map(func(t: Dictionary) -> Vector3: return t.at.snapped(Vector3.ONE * 0.1))))
	await all_at("the shop")
	check(FileAccess.get_file_as_string(notes + "/0.shop") == FileAccess.get_file_as_string(notes + "/1.shop"), "and is the same shop")
	if b.lives_here():
		b.begin("curse")
	check(await until(func() -> bool: return get_node_count_in_group("loops") > 0, 5), "both see the loop")
	if who == 1:
		check(await until(func() -> bool: return p.tiny.on(), 5), "and TWO stands in the loop")
	else:
		var friend: Node3D = a.coop.mates.values()[0]
		check(await until(func() -> bool: return friend.big < 0.11, 8), "ONE sees a tiny friend")
		var head: Vector3 = friend.parts[-1].global_position - friend.global_position
		check(head.y < 0.3 and not p.tiny.on(), "with the head %.2f m over the floor" % head.y)
	await all_at("tiny")
	if who == 1:
		for i in 14:
			b.shot(b.spool_body, b.spool.global_position, 9.0, Vector3.FORWARD)
			await physics_frame
		check(await until(func() -> bool: return p.tiny.k == 1.0, 4), "the thread tears, and TWO grows")
	else:
		var friend: Node3D = a.coop.mates.values()[0]
		check(await until(func() -> bool: return friend.big == 1.0, 8), "and ONE sees that")
	await all_at("big again")

# ONE shoots at the antenna of TWO's Climber, and both see the marks of the lightning.
func antennas(b) -> void:
	await until(func() -> bool: return b.act == "hangs" or not b.lives_here(), 8)
	check(b.antenna.works(), "the Climber has an antenna on both sides")
	await all_at("antenna")
	if who == 0:
		b.chief.lately = 0.0
		b.wound(b.ANTENNA, Vector3.UP * 0.4, 20)
		b.hurt(int(b.max_health * 0.07))
	check(await until(func() -> bool: return b.antenna.stage == 1, 4), "ONE bends the antenna, and both see that (%d)" % b.antenna.stage)
	await all_at("bent")
	a.player.fall.how = ""
	if not b.lives_here(): # the edge on the other side of the tower
		b.perch = b.perches.reduce(func(far: Array, one: Array) -> Array: return one if one[0].distance_to(b.trunk_at) > far[0].distance_to(b.trunk_at) else far)
	if who == 1:
		b.begin("storm")
	check(await until(func() -> bool: return is_instance_valid(b.antenna.marks) and b.antenna.marks.at.size() >= 5, 4), "both see the marks on the floor")
	check(await until(func() -> bool: return not b.antenna.loaded and not is_instance_valid(b.antenna.marks), 4) and b.antenna.heat > 0.3, "and the lightning")
	check(b.perch[0].distance_to(b.nearest_perch(b.trunk_at)[0]) < 0.1, "both know which edge the Climber hangs from")
	await wait(1.5)
	calm_down(b)
	await all_at("lightning")

# Crows, gargoyles and the boss that throws zombies.
func wings() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	a.to_spawn = 5
	var p = a.player
	p.god = true
	await all_at("begin")
	for id: String in ["drone", "kamikaze", "apache"]: # everybody sees what a friend has in the air
		var kit = p.kit
		kit.arena = a
		if who == 0:
			kit.prop = kit.model(id)
			p.camera.add_child(kit.prop)
			kit.how = id
			kit.let_go({drone = kit.Quad, kamikaze = kit.Dart, apache = kit.Gunship}[id].new(), Vector3.UP * 3)
			kit.how = ""
			await until(func() -> bool: return kit.flying[-1].look.is_visible_in_tree(), 8)
		else:
			check(await until(func() -> bool: return a.coop.mates[0].drones.size() == 1 and a.coop.mates[0].drones.values()[0][0].visible, 10), "the %s of ONE is there" % id)
		await wait(0.5)
		if who and id == "drone": # the same as the player who flies the drone sees the drone, not with all four arms on one side
			var quad: Node3D = a.coop.mates[0].drones.values()[0][0]
			var rotors := range(4).map(func(k: int) -> Vector3: return quad.global_basis.inverse() * (quad.get_node("arm%d/rotor" % k).global_position - quad.global_position))
			check(rotors.reduce(func(sum: Vector3, r: Vector3) -> Vector3: return sum + r).length() < 0.3 and absf(quad.scale.x - kit.Quad.GROWS) < 0.01, "with a rotor at each corner, and as big as the real drone %s" % [rotors])
			a.coop.mates[0].shoots(quad.global_position, quad.global_position + Vector3(3, -4, 0))
			await wait(0.3)
			check((-quad.get_node("gun").global_basis.z.normalized()).angle_to(Vector3(3, -4, 0)) < 0.1, "and the drone's gun points where the drone shoots")
		await all_at(id)
		if who == 0:
			kit.flying[-1].queue_free()
		check(who == 0 or await until(func() -> bool: return a.coop.mates[0].drones.is_empty(), 5), "and the copy goes when the drone goes")
		await all_at(id + " gone")
	if who == 0:
		for k in 4:
			put("crow", Vector3(8 + k * 3, 0, 8), k % 2)
	await wait(5)
	check(of_kind("crow").size() == 4 and of_kind("crow").all(func(c) -> bool: return not c.placed.is_empty()) and of_kind("crow").filter(func(c) -> bool: return c.position.y > 2).size() > 0, "crows circle over both %s" % [of_kind("crow").map(func(c) -> Array: return [c.mood, c.position.round(), c.placed.size()])])
	await same("crows")
	for c in of_kind("crow"):
		if c.whose != who:
			c.hurt(50)
	check(await until(func() -> bool: return of_kind("crow").is_empty() and not get_node_count_in_group("crows"), 4), "each shoots the other's")
	await all_at("no crows")
	if who == 0:
		put("gargoyle", Vector3(12, 0, 8), 1)
	check(await until(func() -> bool: return of_kind("gargoyle").size() == 1, 5), "a gargoyle comes")
	var g = of_kind("gargoyle")[0]
	check(await until(func() -> bool: return g.mood == "perch" and g.since > 0.6, 14), "and sits on a wall (%s)" % g.mood)
	await all_at("the gargoyle sits")
	# The player that the gargoyle is after looks away, the other player stares at the gargoyle.
	var most := [0.0]
	var from: Vector3 = g.position
	for i in 60 * 5:
		await physics_frame
		if who == 0:
			p.position = Vector3(g.position.x, 9, g.position.z) + Vector3(6, 0, 6)
			p.velocity = Vector3.ZERO
			aim(p, g.chest())
			if i > 60:
				most[0] = maxf(most[0], g.position.distance_to(from))
			else:
				from = g.position
		else:
			aim(p, p.camera.global_position * 2 - g.chest())
	check(who == 1 or most[0] < 0.05 and g.mood == "perch", "the gargoyle doesn't move while anybody looks (%.2f m, %s)" % [most[0], g.mood])
	await all_at("stared")
	p.rotation.y += PI
	check(await until(func() -> bool: return g.mood in ["wake", "dive", "stuck", "ground"], 14), "and goes on when nobody does (%s)" % g.mood)
	await wait(1.5)
	if g and is_instance_valid(g):
		g.hurt(g.crust_full * 2 / 3 if g.crust > 0 else 1)
	await wait(1)
	check(not is_instance_valid(g) or g.crust <= 0, "both crack the gargoyle's stone")
	await same("the gargoyle")
	for e in a.coop.roll.values():
		if e.whose == who:
			e.hurt(99999)
	await until(func() -> bool: return a.coop.roll.is_empty(), 5)
	await all_at("the thrower")
	if who == 0:
		put("hurler", Vector3(12, 0, 24), 1)
		for k in 4:
			put("walker", Vector3(14 + k * 2, 0, 24), k % 2)
	await wait(1)
	for h in of_kind("hurler"):
		h.charge = 0.0
	await wait(7)
	check(of_kind("hurler").size() == 1, "the hurler is there")
	if who == 0:
		for h in of_kind("hurler"):
			h.sever(11, Vector3.UP)
	check(await until(func() -> bool: return of_kind("hurler").all(func(h) -> bool: return h.pieces[11].has("gone") and h.pieces[13].has("gone")), 5), "an arm of the hurler's second pair comes off for everybody")
	await same("thrown about")
	if who == 1: # the hurler is gone with the player that the hurler was after
		a.coop.net.line.close()
		await wait(0.2)
	await wait(6)
	await same("and another player has the hurler")

# Parasites: out of a host, on a friend's face, off the face again.
func faces() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.position = Vector3(12 + who * 6, 0, 16)
	aim(p, Vector3(15, 1.6, 8) if who else Vector3(18, 1.6, 16))
	await all_at("begin")
	for k in 4: # shot off, thrown off, knifed, and down with the parasite on the player's face
		if who == 0:
			put("host", Vector3(17, 0, 10), 1)
		await until(func() -> bool: return of_kind("host").size() == 1, 5)
		await wait(0.5)
		await all_at("a host %d" % k)
		p.health = 100
		if who == 1:
			var h = of_kind("host")[0]
			h.hurt(h.health)
		check(await until(func() -> bool: return of_kind("leech").size() == 1 and of_kind("host").is_empty(), 5), "the parasite leaves the host for everybody")
		if not of_kind("leech"):
			return
		var l = of_kind("leech")[0]
		check(await until(func() -> bool: return not is_instance_valid(l) or l.on or l.shown == l.WORN, 12), "and gets TWO in the face")
		await all_at("on the face of TWO %d" % k)
		await wait(0.4)
		if not is_instance_valid(l):
			check(false, "the parasite is gone")
			return
		if who == 0:
			var off := func() -> float: return l.links[0].global_position.distance_to(a.coop.mates[1].parts[-1].global_position) if is_instance_valid(l) else 99.0
			check(await until(func() -> bool: return off.call() < 0.8 and l.maw != null and l.visible, 4), "ONE sees the parasite there, with an open mouth (%.2f m off)" % off.call())
		await all_at("seen %d" % k)
		match k:
			0:
				if who == 0:
					l.hurt(500)
				check(await until(func() -> bool: return of_kind("leech").is_empty() and p.leech == null, 4), "a friend can shoot the parasite off")
			1:
				if who == 0:
					l.launch(Vector3.FORWARD, 12)
				check(await until(func() -> bool: return of_kind("leech").size() == 1 and l.whose == 0 and p.leech == null, 4), "or knock the parasite off, and then the parasite is after that friend")
				await wait(0.5)
				if who == 0 and is_instance_valid(l):
					l.hurt(500)
				await until(func() -> bool: return of_kind("leech").is_empty(), 4)
			2:
				if who == 1:
					p.grip = 2.0
				check(await until(func() -> bool: return not is_instance_valid(l) or l.in_hand or l.shown == l.HELD, 3), "the parasite is in TWO's hand")
				await wait(0.3)
				if who == 0 and is_instance_valid(l):
					check(l.links[0].global_position.distance_to(a.coop.mates[1].global_position + Vector3.UP * 1.3) < 1.0, "ONE sees the parasite there (%s)" % (l.links[0].global_position - a.coop.mates[1].global_position))
				if who == 1:
					for i in 60 * 4:
						await physics_frame
						if p.stab.ready():
							Input.action_press("use")
							await frames(3)
							Input.action_release("use")
							break
				check(await until(func() -> bool: return of_kind("leech").is_empty(), 7), "and the knife kills the parasite for everybody")
				await wait(2)
			3:
				if who == 1:
					p.safe = 0
					p.hurt(500, p.position + Vector3.FORWARD)
					check(not p.down, "no other enemy can hurt a player with a parasite on the face")
					p.hurt(500, p.position + Vector3.FORWARD, true)
					check(p.down and p.leech == null, "going down shakes the parasite off")
				await wait(1)
				check(of_kind("leech").size() == 1, "and the parasite is still alive")
				await wait(3)
				check(p.leech == null or who == 0, "the parasite leaves a player alone who is down")
				p.god = true
				for e in a.coop.roll.values():
					e.hurt(500)
		await wait(1)
		p.bare = 99
	await same("without parasites")

# A zombie in the fist of ONE: TWO sees the zombie there, can shoot the zombie there, and can take the zombie away.
# ONE lifts the necromancer's staff (feud.gd). Both players see three friendly zombies get up, kill the same enemies, lose the same limbs and fall apart.
func raised() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	if "drop_due" in a:
		a.drop_due = false
	p.position = Vector3(18 + who * 2, 0, 18)
	p.rotation.y = 0
	var Staff := preload("res://game/staff.gd")
	var allies := func() -> Array: return get_nodes_in_group("allies")
	await all_at("begin")
	for e in a.coop.roll.values():
		e.hurt(9999)
	if who == 0:
		for k in 2: # two of the three get up from here, and one digs a way out
			var e = put("walker", Vector3(16 + k * 4, 0, 13), 0)
			e.health = 1
			e.hurt(5) # a harder blow tears the body apart, and then nobody can raise the body
	check(await until(func() -> bool: return a.coop.roll.is_empty() and get_nodes_in_group("bodies").filter(func(b) -> bool: return b.can_rise()).size() >= 2, 15), "two bodies lie there")
	await wait(2.0)
	await all_at("bodies")
	if who == 0:
		Staff.takes(p, Staff.out_of_nothing(a, p.position - p.basis.z * 1.4 + Vector3.UP * 0.6))
		await wait(0.6)
		check(p.holds.has("staff") and p.holds.on.staff.idle() == "", "the staff works with friends in the game")
		p.holds.on.staff.hit()
	else:
		check(await until(func() -> bool: return not get_nodes_in_group("raisings").is_empty(), 6), "TWO sees ONE raise")
		var r = get_nodes_in_group("raisings")[0]
		await frames(5)
		check(r.bodies.size() + r.diggers.size() == 3 and r.tip.distance_to(a.coop.mates[0].global_position) < 3.5, "threads go from the staff of ONE to three places (%d bodies)" % r.bodies.size())
	check(await until(func() -> bool: return allies.call().size() == 3 and allies.call().all(func(e) -> bool: return e.rising <= 0 or not a.coop.mine(e)), 12), "three friendly zombies are up (%d)" % allies.call().size())
	check(await until(func() -> bool: return get_nodes_in_group("raisings").is_empty(), 4), "and the raising is over")
	check(allies.call().all(func(e) -> bool: return e.whose == 0 and e.is_physics_processing() == (who == 0) and e.feud.friend and is_instance_valid(e.feud.lamp) and not e.is_in_group("enemies") and e.collision_layer == a.ENEMY), "the friendly zombies of ONE, with green lamps on both machines, and nobody's enemies")
	await wait(2.0)
	await all_at("up")
	var seen := func() -> Dictionary:
		var out := {}
		for e in allies.call():
			out[e.tag] = [e.position, a.coop.gone_of(e), e.whose]
		return out
	var compare := func(at: String) -> void:
		var least := ["nothing"]
		for k in 3:
			FileAccess.open(notes + "/%d.pals %s %d" % [who, at, k], FileAccess.WRITE).store_string(var_to_str(seen.call()))
			var from_friend: Dictionary = await noted(1 - who, "pals %s %d" % [at, k])
			var mine: Dictionary = await noted(who, "pals %s %d" % [at, k])
			var off := mine.keys().filter(func(t: int) -> bool: return not from_friend.has(t) or from_friend[t][1] != mine[t][1] or from_friend[t][2] != mine[t][2] or from_friend[t][0].distance_to(mine[t][0]) > 1.6)
			if off.size() + absi(mine.size() - from_friend.size()) < least.size():
				least = off
			await wait(0.3)
		check(least.is_empty(), "%s: both players see the same friendly zombies %s" % [at, least])
	await compare.call("up")
	check(a.alive == 0 and a.coop.roll.is_empty(), "no friendly zombie counts (%d)" % a.alive)
	# Enemies who hunt TWO walk past the friendly zombies of ONE
	await all_at("before the fight")
	if who == 0:
		for k in 4:
			var e = put("walker", Vector3(15 + k * 2, 0, 11), 1)
			e.max_health = 140
			e.health = 140
	await until(func() -> bool: return a.coop.roll.size() == 4, 5)
	await all_at("the fight")
	var fought := false
	var from := Time.get_ticks_msec()
	while not a.coop.roll.is_empty() and Time.get_ticks_msec() - from < 60000:
		fought = fought or a.coop.roll.values().any(func(e) -> bool: return e.feud != null and not e.feud.friend)
		await physics_frame
	check(a.coop.roll.is_empty(), "the friendly zombies kill enemies who hunted TWO (%d are left)" % a.coop.roll.size())
	check(fought or who == 1, "and the enemies turned on the friendly zombies, on the machine of ONE")
	await compare.call("after the fight")
	# Lost limbs, and the end of one friendly zombie
	if who == 0 and allies.call():
		allies.call()[0].sever(5, Vector3.UP * 2)
		await wait(0.5)
	await compare.call("a lost arm")
	var life_was: float = allies.call()[0].feud.life if who == 0 and allies.call() else 0.0
	await all_at("before the shot")
	if who == 1 and allies.call():
		a.coop.pals.values()[0].hurt(20)
		await wait(0.5)
	await all_at("after the shot")
	if who == 0 and allies.call():
		check(allies.call().any(func(e) -> bool: return e.feud.life < e.feud.LIFE - 5) and life_was > 0, "a friend's shot hurts a friendly zombie of ONE, on the machine of ONE (%s)" % [allies.call().map(func(e): return roundi(e.feud.life))])
	var many_then: int = allies.call().size()
	await all_at("before one falls")
	if who == 0 and many_then:
		allies.call()[0].feud.takes(99999.0, 0, Vector3.FORWARD)
	check(many_then > 0 and await until(func() -> bool: return allies.call().size() == many_then - 1, 5), "one friendly zombie falls apart for both players (%d are left)" % allies.call().size())
	await compare.call("one has fallen")
	# The floor ends, although friendly zombies are there
	if who == 0:
		a.to_spawn = 0
		a.slay_all()
	check(await until(func() -> bool: return a.alive == 0, 8), "no enemy is left")
	if who == 0:
		a.Feud.raises(a, func() -> Vector3: return p.position + Vector3.UP * 2)
	check(await until(func() -> bool: return allies.call().size() == many_then + 2, 12), "three more come (%d)" % allies.call().size())
	check(a.alive == 0, "and still nobody counts the friendly zombies (%d)" % a.alive)
	await all_at("the end")
	if who == 0:
		goes()
		await wait(4)
	else:
		check(await until(func() -> bool: return allies.call().is_empty() and a.coop.pals.is_empty(), 15), "ONE has left, and the friendly zombies of ONE fall apart")

# Carriers, the zombies who wear what the player wants: there's one of each for all players.
func brings() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	a.carriers.came = true
	var p = a.player
	p.god = true
	p.position = Vector3(16 + who * 4, 0, 19)
	p.rotation.y = 0
	var mate := func(): return a.coop.mates.values()[0]
	var one := func(): return a.coop.roll.values()[0] if a.coop.roll else null
	var bring := func(what: String) -> void:
		if who == 0:
			a.carriers.asked = what
			a.spawn_enemy()
		check(await until(func() -> bool: return one.call() != null and one.call().gear != null, 6) and one.call().gear.what == what, "both see who has the %s" % what)
		var e = one.call()
		if a.coop.mine(e): # the machine that moves the carrier puts the carrier there
			e.vaults = Vector3.ZERO
			e.rising = 0
			e.speed = 0
			e.ground = 0.0
			e.position = Vector3(18, 0, 9)
			e.attack = INF
		check(await until(func() -> bool: return e.position.distance_to(Vector3(18, 0, 9)) < 1.5, 5), "and where the carrier is")
	var tell_place := func(at: String, where: Vector3) -> float: # the distance between the places where the two players see a warhead or a prize
		FileAccess.open(notes + "/%d.%s" % [who, at], FileAccess.WRITE).store_string(var_to_str(where))
		await all_at(at)
		await wait(0.1)
		return where.distance_to(str_to_var(FileAccess.get_file_as_string(notes + "/%d.%s" % [1 - who, at])))
	await all_at("begin")
	# The warhead: TWO kills the carrier, kicks the warhead, and shoots the warhead
	await bring.call("bomb")
	await all_at("bomb")
	if who == 1:
		one.call().hurt(99999, true)
	check(await until(func() -> bool: return get_nodes_in_group("warheads").size() == 1, 5), "the warhead falls off for both")
	var w = get_first_node_in_group("warheads")
	await wait(1)
	await until(func() -> bool: return w.linear_velocity.length() < 0.1, 6)
	await wait(1.5)
	var off: float = await tell_place.call("lies", w.position)
	check(off < 0.5 and a.coop.roll.is_empty(), "and lies in the same place (%.2f m apart)" % off)
	var was: Vector3 = w.position
	if who == 1:
		p.rotation.y = PI # away from the edge
		a.carriers.kick_bomb(w, false)
		p.rotation.y = 0
	await wait(1)
	await until(func() -> bool: return w.linear_velocity.length() < 0.1, 6)
	await wait(1.5)
	off = await tell_place.call("kicked", w.position)
	check(w.position.distance_to(was) > 0.8 and off < 0.5, "TWO rolls the warhead, and ONE sees where the warhead goes (%.1f m, %.2f apart)" % [w.position.distance_to(was), off])
	if who == 1:
		w.shot()
	check(await until(func() -> bool: return a.city.kaboom.since < 1, 5), "TWO hits the warhead, and the warhead takes off for both")
	await wait(0.6)
	check(a.city.kaboom.count == 1 and get_nodes_in_group("warheads").is_empty(), "one KABOOM for all")
	off = await tell_place.call("way", a.city.kaboom.way)
	check(off < 0.01, "from the same side")
	await wait(14)
	p.fall.how = ""
	a.city.kaboom.since = 99
	p.position = Vector3(16 + who * 4, 0, 19)
	await all_at("calm")
	# The dead carrier wears no warhead any more, on nobody's screen, or the warhead would go off a second time
	var bare := func(e) -> bool: return not is_instance_valid(e) or e.gear == null and e.pieces.all(func(piece) -> bool: return piece.has("gone") or not piece.has("gear"))
	await bring.call("bomb")
	var carrier = one.call()
	await all_at("cracks")
	if who == 1:
		carrier.gear.split = true
		carrier.gear.act = 0.6
		carrier.gear.cracks(true)
	check(await until(func() -> bool: return a.coop.roll.is_empty(), 5), "the carrier cracks the warhead, and is dead for both")
	await wait(1)
	check(bare.call(carrier) and get_nodes_in_group("warheads").is_empty() and a.city.kaboom.count == 1, "nothing of the warhead is left on the carrier, and there was no KABOOM (%s, %d, %d)" % [is_instance_valid(carrier) and [carrier.gear, carrier.pieces.slice(11).map(func(piece) -> bool: return piece.has("gone")), carrier.pieces.size()], get_node_count_in_group("warheads"), a.city.kaboom.count])
	if is_instance_valid(carrier) and carrier.pieces.size() > 11:
		carrier.wound(11, Vector3.ZERO, 30)
	await wait(1)
	check(a.city.kaboom.count == 1 and get_nodes_in_group("warheads").is_empty(), "shooting at the dead one doesn't change that")
	await all_at("cracked")
	await bring.call("bomb")
	carrier = one.call()
	await all_at("on the carrier's back")
	if who == 1:
		carrier.wound(11, Vector3.ZERO, 30)
	check(await until(func() -> bool: return a.city.kaboom.count == 2, 5), "TWO hits the warhead on the carrier's back, and there's one KABOOM for both")
	check(await until(func() -> bool: return bare.call(carrier) and get_nodes_in_group("warheads").is_empty() and a.carriers.loose.is_empty(), 1), "and no second bomb is left on the carrier")
	await wait(14)
	check(a.city.kaboom.count == 2, "nor does one go off later")
	p.fall.how = ""
	a.city.kaboom.since = 99
	p.position = Vector3(16 + who * 4, 0, 19)
	for e in get_nodes_in_group("bodies"):
		e.free()
	await all_at("calm again")
	# The belts: ONE hits the belts
	await bring.call("ammo")
	await all_at("ammo")
	if who == 0:
		one.call().wound(11, Vector3(0, 0, -0.2), 30)
	check(await until(func() -> bool: return a.carriers.cooking.size() == 1, 4), "the carrier's belts go off for both")
	check(await until(func() -> bool: return get_nodes_in_group("piles").size() == 1 and a.coop.roll.is_empty(), 6) and get_first_node_in_group("piles").share == 0.5, "and half of the ammo is left for each")
	await wait(1)
	for g in p.guns:
		g.ammo = 0
		g.reserve = 0
	p.position = get_first_node_in_group("piles").things[0].position * Vector3(1, 0, 1)
	check(await until(func() -> bool: return p.weapon().ammo > 0, 3), "each player takes one half")
	p.position = Vector3(16 + who * 4, 0, 19)
	await all_at("full")
	# The axe: TWO pulls the axe out
	await bring.call("axe")
	await all_at("axe")
	if who == 1:
		p.position = one.call().position * Vector3(1, 0, 1) + Vector3(0, 0, 1.7)
		p.rotation.y = 0
		await wait(0.2)
		Input.action_press("use")
		await frames(2)
		Input.action_release("use")
		check(await until(func() -> bool: return p.axe and p.axe.loose, 3), "TWO pulls the axe out")
	carrier = one.call()
	check(await until(func() -> bool: return a.coop.roll.is_empty(), 5), "and the carrier is dead for both")
	await wait(0.6)
	check(bare.call(carrier), "without an axe in the head")
	if who == 0:
		var friend_axe: Node3D = mate.call().loose.get(mate.call().LOOSE.find("axe"))
		check(friend_axe and friend_axe.visible and friend_axe.global_position.distance_to(mate.call().global_position) < 2.2 and get_node_count_in_group("axes") == 0, "ONE sees the axe in TWO's hand")
	await all_at("seen")
	if who == 1:
		p.axe.drops()
	check(await until(func() -> bool: return get_nodes_in_group("axes").size() == 1, 4), "TWO loses the axe, and the axe lies there for both")
	await wait(1.5)
	await all_at("both")
	a.carriers.wants(get_first_node_in_group("axes")) # at the same moment
	await until(func() -> bool: return get_nodes_in_group("axes").is_empty(), 3)
	await wait(0.5)
	var has: float = await tell_place.call("has", Vector3.UP * float(p.axe != null))
	check(has > 0.5 and get_nodes_in_group("axes").is_empty(), "both want the axe, and one player has the axe")
	if p.axe:
		p.axe.bites = 13
		p.axe.drops()
	await until(func() -> bool: return get_nodes_in_group("axes").size() == 1, 3)
	await all_at("gone")
	for loose_axe in get_nodes_in_group("axes"):
		a.carriers.gone(loose_axe)
		loose_axe.queue_free()
	# Both pull at the same one
	await bring.call("axe")
	p.position = one.call().position * Vector3(1, 0, 1) + Vector3(0.7 - who * 1.4, 0, 1.5)
	p.rotation.y = 0
	await wait(0.4)
	await all_at("both pull")
	p.rotation.y = atan2(p.position.x - one.call().position.x, p.position.z - one.call().position.z)
	p.grabs.take_axe(one.call())
	check(p.axe != null, "both have hold of the axe")
	await until(func() -> bool: return a.coop.roll.is_empty(), 5)
	await wait(1.2)
	has = await tell_place.call("pulled", Vector3.UP * float(p.axe != null))
	check(has > 0.5 and get_nodes_in_group("axes").is_empty(), "and only one player has an axe")
	if p.axe:
		p.axe.drops()
	await until(func() -> bool: return get_nodes_in_group("axes").size() == 1, 3)
	await all_at("put down")
	# What sticks in a boss
	if who == 0:
		a.wave = 5
		a.boss = put("boss", Vector3(18, 0, 6), 0)
		a.carriers.arm(a.boss)
	check(await until(func() -> bool: return is_instance_valid(a.carriers.prize) and a.carriers.prize.on != null, 5), "both see what sticks in the boss")
	await wait(0.5)
	var ids: float = await tell_place.call("which", Vector3.UP * a.Guns.ALL.keys().find(a.carriers.prize.weapon))
	check(ids < 0.1, "the same thing (%s)" % a.carriers.prize.weapon)
	if who == 0:
		a.boss.health = a.boss.max_health / 4
	check(await until(func() -> bool: return a.carriers.prize.lying, 8), "the prize is torn out")
	off = await tell_place.call("torn", a.carriers.prize.global_position)
	check(off < 0.1, "and falls in the same place (%.2f)" % off)
	var id: String = a.carriers.prize.weapon
	a.carriers.wants(a.carriers.prize)
	await until(func() -> bool: return not is_instance_valid(a.carriers.prize), 3)
	has = await tell_place.call("yours", Vector3.UP * float(not p.loadout.owned(id).is_empty()))
	check(has > 0.5 and not is_instance_valid(a.carriers.prize), "both want the prize, and only one player gets the prize")
	await all_at("end")

# What the players shoot off crawls to the same grave for everybody, and what climbs out of the grave is the same for both players.
func leftovers() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	a.rush.mood = "calm" # the mood stays calm without a clock, and nothing climbs out in the middle of a tide
	a.wave = 3
	var p = a.player
	p.god = true
	p.position = Vector3(10 + who * 14, 0, 26)
	p.rotation.y = 0
	a.spawns.assign([Vector3(18, 0, 11)])
	var r = a.rest
	await wait(0.5)
	await all_at("begin")
	# Each player shoots something off a zombie that hunts that player
	if who == 0:
		for k in 6:
			put("walker", Vector3(12 + k * 2, 0, 16), k % 2)
	await wait(1.2)
	check(a.coop.roll.size() == 6, "everybody has the walkers (%d)" % a.coop.roll.size())
	await all_at("there")
	a.wave = 3
	await wait(0.3)
	for e in a.coop.roll.values():
		if a.coop.mine(e):
			e.sever(3, Vector3.UP * 2)
			e.sever(5, Vector3.UP * 2)
	check(await until(func() -> bool: return r.strays.filter(func(s) -> bool: return s.mood == "crawls").size() >= 8, 30), "the arms shot off by both players crawl for both players (%d, %s on floor %d, open %s, %d left)" % [r.crawling(), r.strays.map(func(s) -> String: return s.mood), a.wave, r.is_open(), a.alive])
	await all_at("crawling")
	check(r.hole.is_finite() and r.hole.distance_to(Vector3(18, 0, 11)) < 0.1, "to the same grave")
	await wait(1.0)
	var spots := {}
	for s in r.strays:
		if is_instance_valid(s.b) and s.mood == "crawls":
			spots[s.id] = s.at()
	var f := FileAccess.open(notes + "/%d.spots" % who, FileAccess.WRITE)
	f.store_string(var_to_str(spots))
	f.close()
	var from_friend: Dictionary = await noted(1 - who, "spots")
	var both: Array = spots.keys().filter(func(id: int) -> bool: return from_friend.has(id))
	var off: Array = both.map(func(id: int) -> float: return spots[id].distance_to(from_friend[id]))
	off.sort()
	check(both.size() >= 6 and off[off.size() * 3 / 4] < 2.2, "the same arms, at about the same places (%d of %d, most arms %.1f m apart or less)" % [both.size(), spots.size(), off[off.size() * 3 / 4]])
	await all_at("seen")
	# What one kicks away or shoots to bits, both lose
	if who == 1:
		var some: Array = r.strays.filter(func(s) -> bool: return s.mood == "crawls")
		some[0].kick(Vector3(0, 4, 9))
		some[1].burst(Vector3.UP)
		print("TWO kicked %d and burst %d" % [some[0].id, some[1].id])
		var g := FileAccess.open(notes + "/burst", FileAccess.WRITE)
		g.store_string(str(some[1].id))
		g.close()
	else:
		await until(func() -> bool: return FileAccess.file_exists(notes + "/burst"), 9)
		await wait(0.1)
		var id := int(FileAccess.get_file_as_string(notes + "/burst"))
		check(await until(func() -> bool: return r.find(id) == null, 9), "what TWO burst is gone for ONE too")
	check(await until(func() -> bool: return r.inside.size() >= 8, 30), "the arms get into the grave for both (%d)" % r.inside.size())
	await all_at("in there")
	if who == 1:
		p.position = r.hole + Vector3(0, 0.02, 1.2)
		await wait(0.3)
		var had: int = r.inside.size()
		p.blows.blow_lands()
		check(r.inside.size() == had - 1, "TWO stamps on an arm")
		f = FileAccess.open(notes + "/stamped", FileAccess.WRITE)
		f.store_string(var_to_str({n = r.inside.size()}))
		f.close()
		p.position = Vector3(24, 0, 26)
	else:
		await until(func() -> bool: return FileAccess.file_exists(notes + "/stamped"), 9)
		await wait(0.4)
		check(r.inside.size() <= 11, "and there's one arm less for ONE (%d)" % r.inside.size())
	await all_at("stamped")
	# The heap comes
	if who == 0:
		a.hud.known.heap = 1 # the first one ever would wait until nobody else is left
		r.inside.append_array(a.Rest.scraps(8, 4))
		r.killed = 99
	check(await until(func() -> bool: return of_kind("heap").size() == 1, 25), "the heap climbs out for both")
	var e = of_kind("heap")[0]
	check(await until(func() -> bool: return e.act == "hunts", 15), "all of the heap (%s)" % e.act)
	await wait(1)
	await all_at("out")
	f = FileAccess.open(notes + "/%d.made" % who, FileAccess.WRITE)
	f.store_string(var_to_str({made = e.pieces.map(func(q: Dictionary) -> Array: return q.what), links = e.links.size(), limbs = e.limbs.size(), health = e.max_health}))
	f.close()
	var other: Dictionary = await noted(1 - who, "made")
	check(other.made == e.pieces.map(func(q: Dictionary) -> Array: return q.what) and other.links == e.links.size() and other.limbs == e.limbs.size() and other.health == e.max_health, "made of the same (%d links, %d limbs, %d)" % [e.links.size(), e.limbs.size(), e.max_health])
	await wait(1.5)
	await same("the heap is after one player")
	await until(func() -> bool: return e.links[-1].at.y > -0.2 and e.links[-1].at.y < 2.5, 3) # the end of the heap may still be in the ground
	check(e.links[0].at.distance_to(e.position) < 3.2 and e.links[-1].at.y > -0.2 and e.links[-1].at.y < 2.5, "and the heap hangs together (%s, the front %.1f m off, the end %.1f m high, %s, %d links)" % ["mine" if a.coop.mine(e) else "of the friend", e.links[0].at.distance_to(e.position), e.links[-1].at.y, e.act, e.links.size()])
	await all_at("whole")
	# Both cut the heap
	if who == 1:
		e.touched_part = e.links[2].i # or the heap's arms may take the damage
		e.hurt(ceili(e.links[2].strength) + 1)
	check(await until(func() -> bool: return e.links.size() == 2, 9), "cut by one player, the heap is short for both (%d links)" % e.links.size())
	await all_at("cut")
	if who == 0 and e.limbs: # and at once the other takes off a limb
		var limb = e.limbs[0]
		e.wound(limb.i, Vector3.ZERO, 40)
		e.hurt(ceili(limb.strength))
	await wait(0.5)
	await same("cut in two, and a limb off")
	if who == 1:
		e.hurt(99999)
	check(await until(func() -> bool: return of_kind("heap").is_empty(), 9), "and the heap dies for both")
	check(await until(func() -> bool: return get_nodes_in_group("bowing").is_empty(), 9) and p.dragged == Vector3.ZERO, "until nothing is left of the heap")

# TWO comes when most of the heap is in the grave already, and has to go on alone with the heap. And halves are only there once.
func heirs() -> void:
	if who == 0:
		a = load("res://game/arena.tscn").instantiate()
		a.need_mouse = false
		a.tower_seed = 77
		a.Gore.at_once = true
		root.add_child(a)
		current_scene = a
		await frames(3)
		await until(func() -> bool: return a.coop.leads(), 10)
		a.go_to_floor(3)
		a.timer = INF
		await wait(0.5)
		a.rest.inside = a.Rest.scraps(13, 5)
		a.rest.open_up(a.ways.pick_grave())
		check(await until(func() -> bool: return a.coop.mates.size() == 1, 25), "a friend comes")
	else:
		await wait(7)
		await enter_room(false)
	var r = a.rest
	var p = a.player
	p.god = true
	a.timer = INF
	a.to_spawn = 5
	await all_at("both here")
	await wait(0.5)
	check(r.inside.size() == 13 and r.inside.all(func(grave_part: Dictionary) -> bool: return grave_part.bones and grave_part.bones[0].has("cells")) and r.hole.is_finite(), "both know what's in the grave (%d)" % r.inside.size())
	var f := FileAccess.open(notes + "/%d.hole" % who, FileAccess.WRITE)
	f.store_string(var_to_str({at = r.hole, parts = r.inside.map(func(grave_part: Dictionary) -> Array: return [grave_part.id, grave_part.bones.map(func(b: Dictionary) -> String: return b.what[2])])}))
	f.close()
	var other: Dictionary = await noted(1 - who, "hole")
	check(other.at.distance_to(r.hole) < 0.1 and other.parts == r.inside.map(func(grave_part: Dictionary) -> Array: return [grave_part.id, grave_part.bones.map(func(b: Dictionary) -> String: return b.what[2])]), "and the grave is the same, with the same parts inside")
	await all_at("the grave")
	# Four bodies shot down to a chest and an arm
	if who == 0:
		for k in 4:
			var e = put("walker", p.position + Vector3(k * 1.2 - 2, 0, -3), 0)
			await wait(0.1)
			for i: int in [2, 3, 4]:
				e.sever(i, Vector3.UP * 2)
			e.hurt(e.health)
	await wait(1)
	check(await until(func() -> bool: return get_nodes_in_group("bodies").is_empty(), 4), "no body lies there any more, for either (%d)" % get_nodes_in_group("bodies").size())
	await wait(1.5)
	var halves := {} # by number, because a half that sinks into the grave is out here and in the grave for a moment
	for x in r.strays:
		if x.id & 63 == 0: # a chest, whether the arm is still on the chest or not
			halves[x.id] = [x.gait, x.mood]
	for grave_part: Dictionary in r.inside:
		if grave_part.id > 0 and grave_part.id & 63 == 0:
			halves[grave_part.id] = "in the grave"
	check(halves.size() == 4, "and there are four halves, not more (%s, all that crawls: %s)" % [halves, r.strays.map(func(x) -> Array: return [x.gait, x.mood, x.id & 63, x.id >> 6])])
	await all_at("halves")
	# ONE goes
	if who == 0:
		a.free()
		a = null
		goes()
		await until(func() -> bool: return FileAccess.file_exists(notes + "/done"), 60)
		return
	check(await until(func() -> bool: return a.coop.leads(), 20), "TWO leads now")
	r.met = true
	r.killed = 99
	check(await until(func() -> bool: return of_kind("heap").size() == 1, 30), "and the heap climbs out for TWO")
	var e = of_kind("heap")[0]
	check(e.links.size() > 3 and e.health > 500 and e.links.all(func(l) -> bool: return e.pieces[l.i].mesh.mesh != null), "of all that was in there (%d links, %d limbs, %d health)" % [e.links.size(), e.limbs.size(), e.health])
	check(await until(func() -> bool: return e.act == "hunts", 9), "the heap is after TWO")
	e.hurt(99999)
	check(await until(func() -> bool: return of_kind("heap").is_empty(), 9), "and can be killed")
	FileAccess.open(notes + "/done", FileAccess.WRITE).close()

# The nearest place on this floor with nothing around that place, the same for both.
func open_place(near: Vector3) -> Vector3:
	var free: Array = a.map.keys().filter(func(at: Vector2i) -> bool:
		for x in range(-2, 3):
			for y in range(-2, 3):
				if a.map.get(at + Vector2i(x, y), " ") != ".":
					return false
		return true).map(func(at: Vector2i) -> Vector3: return a.cell_center(at.x, at.y))
	free.sort_custom(func(x: Vector3, y: Vector3) -> bool: return x.distance_to(near) < y.distance_to(near))
	return free[0] if free else near

# One enemy is left that neither player finds, and TWO's machine moves that enemy. The player who leads fetches the enemy, for both (astray.gd).
func unfound() -> void:
	await in_order([0, 1])
	await enter_room(false)
	var p = a.player
	var c = a.coop
	a.timer = INF
	p.god = true
	if who == 0:
		a.go_to_floor(2)
	check(await until(func() -> bool: return a.wave == 2, 10), "both are on floor 2")
	a.timer = INF
	await wait(1)
	a.rest.risen = true
	a.rare.clear()
	a.to_spawn = 0
	p.position = a.stairs_foot() - Vector3.UP * 1.5 + Vector3(0, 0, who * 1.5)
	await all_at("there")
	var S = a.astray
	var ground: float = a.floor_y(2)
	var under: Vector3 = Vector3(18, ground - 2.6, 18)
	if who == 0:
		a.rush.mood = "end"
		put("walker", under, 1, 0.0)
	check(await until(func() -> bool: return c.roll.size() == 1 and c.roll.values()[0].whose == 1, 5), "one enemy is left, and that enemy hunts TWO")
	var e = c.roll.values()[0]
	var stays := func() -> void: # the machine that moves the enemy moves the enemy back there
		while is_instance_valid(e) and not e.has_meta("free"):
			if c.mine(e) and (who == 1 or e.has_meta("stays")):
				e.position = under
				e.velocity = Vector3.ZERO
			await physics_frame
	stays.call()
	await wait(1)
	if who == 0:
		S.met()
		S.alone = S.LONG - 1
		a.timer = 0.0
	check(await until(func() -> bool: return is_instance_valid(e) and e.whose == 0, 5), "ONE takes the enemy over")
	check(await until(func() -> bool: return is_instance_valid(e) and e.position.y > ground - 0.3 and e.position.distance_to(under) > 3, 9), "and the enemy comes out of a grave for both")
	await all_at("up")
	# A friend sees the enemy, and ONE doesn't
	if who == 1:
		p.position = open_place(Vector3(18, 0, 18)) + Vector3.UP * (ground + 0.05)
	await wait(0.5)
	if who == 0:
		p.position += Vector3.UP * 60
		p.set_physics_process(false)
		var here: Vector3 = c.place_of(1)
		var clear: Array = range(8).map(func(k: int) -> Vector3: return here + Vector3.RIGHT.rotated(Vector3.UP, k * PI / 4) * 3).filter(func(at: Vector3) -> bool: return a.ray(c.eyes_of(1), at + Vector3.UP, a.WORLD).is_empty())
		check(clear.size() > 0, "there's room beside TWO")
		c.think = INF
		e.set_physics_process(false)
		e.rising = 0.0
		e.position = clear[0]
		await wait(0.3)
		S.met()
		S.alone = S.LONG - 1
		await wait(2.5)
		check(S.sent.is_empty() and S.alone < 1, "a friend sees the enemy, so nobody fetches the enemy")
		p.set_physics_process(true)
		p.position = a.stairs_foot() - Vector3.UP * 1.5
		p.velocity = Vector3.ZERO
		e.set_physics_process(true)
		e.set_meta("stays", true)
		await wait(0.3)
		S.sent[e.get_instance_id()] = 0.0
		S.alone = S.LONG - 1
	check(await until(func() -> bool: return c.roll.is_empty() and a.next != null, 12), "what can't come is gone for both, and the floor ends")
	await all_at("over")
