extends "res://test/test_coop.gd"
# What dead friends do (soul.gd), and THE COLLECTOR with friends (collector.gd). test/coop.sh starts the games.

# ONE dies and walks on as a zombie. TWO sees the name, holds nobody, and gets saved.
func souls() -> void:
	await in_order([0, 1])
	await enter_room()
	var p = a.player
	var c = a.coop
	await empty_floor()
	p.god = who == 1
	p.position = Vector3(12 + who * 8, 0, 14)
	await wait(0.5)
	if who == 0:
		for k in 5:
			a.spawn_enemy("walker")
			var e = get_nodes_in_group("enemies")[-1]
			e.vaults = Vector3.ZERO
			e.rising = 0.0
			e.position = Vector3(13 + k * 1.8, 0, 6)
			e.health = 300
	check(await until(func() -> bool: return c.roll.size() >= 5, 6), "there are zombies (%d)" % c.roll.size())
	await all_at("zombies")
	if who == 0:
		p.hurt(500, p.position + Vector3.FORWARD)
		check(p.down and not a.over, "ONE is down")
		await until(func() -> bool: return p.last.lead() != null, 3) # the zombies drag the body away
		Input.action_press("jump")
		await wait(2.5)
		Input.action_release("jump")
		check(not a.soul.rides() and not p.last.gone, "while the zombies drag ONE away ONE still has a body, and SPACE changes nothing (last '%s')" % p.last.how)
		var early := false
		await until(func() -> bool: # over the edge, off the stone, out of the cradle and down: nobody helps ONE
			early = early or a.soul.rides() and not p.last.gone
			return p.last.gone, 75)
		check(p.last.gone and not early, "ONE falls off the tower, and only then is dead (down %s, last '%s', edge '%s')" % [p.down, p.last.how, p.edge.how])
		if not await until(func() -> bool: return a.soul.rides(), 9):
			check(false, "and slips into a zombie (down %s, last '%s', edge '%s', waits %.1f s, %s)" % [p.down, p.last.how, p.edge.how, a.soul.waits, c.roll.values().map(func(z) -> Array: return [z.kind, z.rising, z.parts.size(), z.feud, z.upset, a.soul.fits(z)])])
			return
		check(p.last.how == "" and p.down, "and walks on inside a zombie")
		var e = a.soul.rider.e
		check(c.pals.has(e.tag) and not c.roll.has(e.tag), "and nobody counts that zombie")
		await all_at("inside")
		e.position = Vector3(16, 0, 12)
		a.soul.rider.life = 9999.0
		var from: Vector3 = e.position
		a.soul.yaw = 0.0
		Input.action_press("back")
		await wait(1.0)
		Input.action_release("back")
		check(e.position.distance_to(from) > 0.7, "ONE walks (%.2f m)" % e.position.distance_to(from))
		note("walked")
		for n in 3:
			var foe = null
			for tag: int in c.roll:
				if not a.soul.saved.has(tag) and c.roll[tag].health > 0:
					foe = c.roll[tag]
			if not foe or not a.soul.rides():
				check(false, "there is a zombie for save %d (inside: %s)" % [n + 1, a.soul.rides()])
				break
			for tries in 4: # the zombie walks on meanwhile, and now and then out of reach
				if a.soul.saves > n or not p.down or not is_instance_valid(foe):
					break
				if not c.mine(foe):
					c.take(foe)
				foe.position = c.mates[1].global_position + Vector3(1.8, 0, 0)
				e = a.soul.rider.e
				a.soul.rider.life = 9999.0
				e.position = foe.position + Vector3(1.3, 0, 0)
				a.soul.yaw = PI / 2
				await frames(2)
				Input.action_press("aim")
				await until(func() -> bool: return a.soul.saves > n or not p.down, 1)
				Input.action_release("aim")
				await wait(0.3)
			check(a.soul.saves == n + 1 or not p.down, "save %d" % (n + 1))
			if n < 2 and is_instance_valid(foe):
				foe.position = Vector3(30, 0, 30)
		check(await until(func() -> bool: return not p.down, 3), "after three saves ONE stands again")
		check(p.camera.current and p.health > 0 and not a.soul.rides(), "in the own body (health %d)" % p.health)
	else:
		check(await until(func() -> bool: return c.mates[0].down, 6), "TWO sees that ONE is down")
		check(await until(func() -> bool: return c.pals.size() == 1 and a.soul.who.size() >= 1, 90), "and that ONE is in a zombie (%d, %s)" % [c.pals.size(), a.soul.who])
		if c.pals.is_empty():
			return
		var e = c.pals.values()[0]
		check(e != null and "sign" in e.feud and e.feud.sign != null and e.feud.sign.text == c.name_of(0), "with the name of ONE over the head")
		check(not a.over, "and the game goes on")
		check(a.soul.gone.has(0) and not c.mates[0].visible, "no body of ONE lies on the tower")
		await all_at("inside")
		await noted(0, "walked")
		check(await until(func() -> bool: return c.mates.has(0) and not c.mates[0].down, 40), "TWO sees ONE stand again")
		check(await until(func() -> bool: return c.mates[0].visible and not a.soul.gone.has(0), 3), "with a body")
		check(await until(func() -> bool: return c.pals.is_empty(), 4), "and the zombie falls apart (%d)" % c.pals.size())
	await all_at("over")

# The Collector comes for the nearest player, takes only from the player who was touched, and goes over the edge for both.
func collects() -> void:
	await in_order([0, 1])
	await enter_room()
	var p = a.player
	var c = a.coop
	await empty_floor()
	p.god = true
	a.cash = 1000
	p.position = Vector3(6, 0, 22) if who == 0 else Vector3(24, 0, 8)
	if who == 0:
		await wait(0.3)
		print(a.collector.calls())
	check(await until(func() -> bool: return a.collector.stage == "opens", 14), "the stones open for both (%s)" % a.collector.stage)
	check(await until(func() -> bool: return a.collector.stage == "here", 14), "the Collector comes up (%s)" % a.collector.stage)
	var f = a.collector.figure
	await wait(1.0)
	await all_at("up")
	if who == 0:
		f.position = c.mates[1].global_position + Vector3(0, 0, 4.0)
	await wait(1.5)
	check(f.position.distance_to(p.position if who == 1 else c.mates[1].global_position) < 4.6, "both see the Collector near TWO (%s)" % f.position)
	check(await until(func() -> bool: return f.mode == "reaches", 12), "both see the arm come up")
	await wait(2.0)
	check(a.cash == (500 if who == 1 else 1000), "only TWO has lost money ($%d)" % a.cash)
	await all_at("touched")
	# TWO pushes the Collector over the edge.
	var edge: Array = an_edge(a)
	if who == 0:
		f.rests_for = 99.0
		f.position = edge[0] - edge[1] * 0.25
	await wait(1.0)
	if who == 1:
		p.position = edge[0] - edge[1] * 1.8
		check(await until(func() -> bool: return f.position.distance_to(edge[0]) < 1.4, 5), "TWO sees the Collector at the edge (%.2f m)" % f.position.distance_to(edge[0]))
		for k in 8:
			if a.collector.stage == "":
				break
			f.stagger(edge[1], 9.0)
			await wait(0.3)
	check(await until(func() -> bool: return a.collector.stage == "", 6), "TWO's kicks send the Collector over, for both (%s)" % a.collector.stage)
	check(a.cash == 1000, "and the money comes back ($%d)" % a.cash)
	await all_at("over")
