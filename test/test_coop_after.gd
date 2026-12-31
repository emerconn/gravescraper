extends "res://test/test_coop.gd"
# THE COLLECTOR with friends (collector.gd). test/coop.sh starts the games.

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
