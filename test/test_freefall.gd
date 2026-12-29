extends "res://test/test_fps.gd"
# "freefall": the floor breaks away in the middle of a fight (freefall.gd): cracks, twenty seconds in the air, the landing, and the next floor. "freefall2": what can come between. "freefall3": every other big thing that the console can start, in the middle of the fall.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_freefall.gd -- freefall

const Floors := preload("res://game/floors.gd")

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["freefall2"]: await between()
		["freefall3"]: await anything()
		_: await freefall()
	finish()

# On an open floor, with so many enemies around the player and so many still to come.
func crowd(a: Node3D, n: int, many: int, more: int) -> void:
	a.go_to_floor(n)
	await frames(30)
	clear(a)
	a.alive = 0
	a.to_spawn = 0
	a.timer = 1000.0
	var cells: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "." and not a.grid.is_point_solid(c))
	var middle: Vector3 = a.cell_center(9, 8)
	cells.sort_custom(func(c: Vector2i, d: Vector2i) -> bool: return a.cell_center(c.x, c.y).distance_to(middle) < a.cell_center(d.x, d.y).distance_to(middle))
	a.player.position = a.cell_center(cells[0].x, cells[0].y) + Vector3.UP * (a.floor_y(n) + 0.05)
	a.player.velocity = Vector3.ZERO
	a.player.fall.how = ""
	for i in many:
		a.spawn_enemy(["walker", "walker", "runner", "spitter"][i % 4])
		var e: Node3D = a.get_tree().get_nodes_in_group("enemies")[-1]
		e.unearth()
		e.vaults = Vector3.ZERO
		e.position = a.cell_center(cells[3 + i].x, cells[3 + i].y) + Vector3.UP * a.floor_y(n)
		e.ground = a.floor_y(n)
	a.to_spawn = more
	await frames(5)

func there(a: Node3D) -> Array:
	return a.get_tree().get_nodes_in_group("enemies").filter(func(e: Node) -> bool: return not e.is_queued_for_deletion() and e.health > 0)

func until(what: Callable, most: int) -> bool:
	for i in most:
		if what.call():
			return true
		await physics_frame
	return what.call()

func freefall() -> void:
	var a := await new_game()
	var p = a.player
	var f = a.freefall
	var open := range(f.FROM, 40).filter(func(n: int) -> bool: return Floors.shell(1, n) == "open" and Floors.plan_of(1, n) not in ["arena", "crane"])
	var n: int = open[0]
	await crowd(a, n, 12, 14)
	p.god = true
	var level: Node3D = a.level
	check(f.goes() and f.how == "cracks", "the floor cracks (floor %d)" % n)
	await frames(100)
	check(f.cracks.multimesh.visible_instance_count > 20 and a.stage.now() == "freefall", "cracks run across the floor, and nothing else big begins (%d)" % f.cracks.multimesh.visible_instance_count)
	check(await until(func() -> bool: return f.how == "falls", 400), "the floor breaks")
	check(a.level != level and a.wave == n and p.position.y > a.floor_y(n) + 8, "the floor is gone, the number stays")
	check(f.adrift.things.size() > 20 and f.adrift.crowd.size() > 8, "slabs and zombies fall along (%d, %d)" % [f.adrift.things.size(), f.adrift.crowd.size()])
	await frames(150)
	check(f.fallers.size() >= 9 and there(a).size() == a.alive, "the enemies fall along, and all count (%d, %d, %d)" % [f.fallers.size(), there(a).size(), a.alive])
	check((p.position - f.middle).length() < 7, "the slab under the player stays where the fight is %s" % (p.position - f.middle).snappedf(0.1))
	# Steering, and a shot pushes
	f.shoved = Vector3.ZERO
	p.rotation.y = 0
	p.camera.rotation.x = 0
	var far := 0.0
	for key: String in ["right", "left", "back", "forward"]: # a wall that falls along may stand in one way
		var was: Vector3 = p.position
		Input.action_press(key)
		await frames(40)
		Input.action_release(key)
		far = maxf(far, p.position.distance_to(was))
	check(far > 1.0, "the player steers through the air (%.1f m)" % far)
	var worst := 0
	var sum := 0
	var held := false
	var kicked := false
	var before: int = a.alive + a.to_spawn
	var steps := 0
	var out := 0.0
	while f.how == "falls" and steps < 1500:
		steps += 1
		var off: Vector3 = (p.position - f.middle).abs() - Vector3(f.Gutted.HALF.x, 8, f.Gutted.HALF.y)
		out = maxf(out, maxf(off.x, maxf(off.y, off.z)))
		var from := Time.get_ticks_usec()
		f._physics_process(0.0)
		f._process(1 / 60.0)
		for one in f.fallers.duplicate():
			if one.still():
				one.step(0.0)
		var took := Time.get_ticks_usec() - from
		sum += took
		worst = maxi(worst, took)
		await physics_frame
		if f.clinging() and not held:
			held = true
			var one = f.clinging()[0]
			for k in 10: # another enemy may hold the player as well, and get the boot first
				await frames(12)
				p.blow = 9.0
				f.hit()
				if not is_instance_valid(one.e) or one.mood != "clings":
					break
			kicked = not is_instance_valid(one.e) or one.mood != "clings"
	check(out <= 0.0, "the player stays between the walls all the time (%.1f)" % out)
	check(held, "an enemy gets hold of the player in the air")
	check(kicked, "and the boot gets the enemy off")
	print("     %d steps in the air, %.2f ms of script a step, at worst %.2f" % [steps, sum / 1000.0 / maxi(steps, 1), worst / 1000.0])
	check(f.how == "" and a.level.visible and absf(p.position.y - a.floor_y(n)) < 4, "the player has crashed through the roof")
	check(a.wave == n and a.alive == there(a).size() and a.to_spawn == 0, "every enemy who is left counts (%d and %d, of %d)" % [a.alive, there(a).size(), before])
	await frames(200)
	check(p.is_on_floor() and a.is_roof(p.position) and not p.dragged, "the player stands on the floor")
	check(there(a).all(func(e: Node3D) -> bool: return a.is_roof(e.position) and absf(e.position.y - a.floor_y(n)) < 3), "and so do the enemies")
	var spot: Vector3 = f.spot
	check(a.path(spot, a.stairs_foot()).size() > 0, "a way leads from the crater to the stairs")
	# The fight ends, and the floor after the broken floor comes down
	a.timer = 0.0
	for i in 60:
		for e in there(a):
			e.hurt(e.health * 20)
		await frames(20)
		if a.next:
			break
	check(a.next != null and a.Mason.site_of(a.next).number == n + 1, "the next floor comes down")
	await frames(300)
	check(a.memory.notes.get(n) == null and a.player.last.settled.has(n), "the broken floor counts as cleared")
	a.player.position = Vector3(a.stairs_foot().x, 0, a.stairs_foot().z)
	a.enter_next()
	check(a.wave == n + 1 and f.how == "" and f.done and not f.fits(), "and there the run goes on, and the floor never breaks again")
	a.queue_free()
	await frames(5)

# The floor cracks, and the player is in the air so many seconds later.
func falls(a: Node3D, n: int, many: int, more: int, secs := 1.0) -> bool:
	a.freefall.done = false
	await crowd(a, n, many, more)
	a.player.health = a.player.max_health
	if not a.freefall.goes():
		return false
	var f = a.freefall
	return await until(func() -> bool: return f.how == "falls" and f.t > secs, 600)

func down(a: Node3D) -> bool:
	var f = a.freefall
	return await until(func() -> bool: return f.how == "", 1400)

func between() -> void:
	var a := await new_game()
	var p = a.player
	var f = a.freefall
	# The player hangs from the edge when the floor should break: the floor holds
	p.god = true
	await crowd(a, 12, 6, 6)
	f.goes()
	await frames(60)
	a.hud.console.run("edge")
	await until(func() -> bool: return f.how != "cracks", 400)
	check(f.how == "" and not f.done and a.wave == 12 and a.level.visible, "the floor holds while the player hangs from the edge (%s)" % p.edge.how)
	# The floor breaks without being asked, in the second half of the tides
	await crowd(a, range(f.due() + 3, 40).filter(func(n: int) -> bool: return Floors.shell(1, n) == "inside" and not a.Goals.of(1, n) and not Floors.has_press(n) and n % 5)[0], 12, 12)
	await until(func() -> bool: return f.is_ready(), 600)
	f.prepare()
	a.rush.mood = "tide"
	a.rush.tides = 4
	a.rush.tide = 1
	a.timer = 1.0
	check(not f.wants(), "not in the first tide")
	a.rush.tide = 3
	a.rush.t = 0.0
	check(await until(func() -> bool: return f.how == "cracks", 300), "the floor breaks in a later tide with a crowd around the player (%s, %s, %d near)" % [f.fits(), a.stage.now(), a.near(p.position, f.CLOSE).size()])
	a.timer = 1000.0
	await until(func() -> bool: return f.how == "falls", 400)
	f.t = f.FALLS - 1.5
	await down(a)
	# An inside floor breaks as well, and every enemy dies in the air
	var inside: int = range(12, 40).filter(func(n: int) -> bool: return Floors.shell(1, n) == "inside" and not a.Goals.of(1, n))[0]
	check(await falls(a, inside, 8, 0), "a floor under a roof breaks (floor %d)" % inside)
	for i in 30:
		for e in there(a):
			e.hurt(e.health * 20)
		await frames(5)
	check(a.alive == 0 and not a.next, "every enemy is dead, and no floor comes down in the air (%d)" % a.alive)
	check(await down(a), "the player lands")
	a.timer = 0.0
	check(await until(func() -> bool: return a.next != null, 900), "and the next floor comes down")
	# No health left up there: the player falls on
	p.god = false
	check(await falls(a, 16, 8, 6), "the floor breaks once more")
	p.hurt(500, p.position + Vector3.BACK, true)
	check(p.health == 15 and not a.over and f.how == "falls" and p.last.how == "", "nobody dies in the air (%d)" % p.health)
	await until(func() -> bool: return not p.fall.helpless() and p.holds.has("airborne"), 200)
	check(not p.fall.helpless() and p.holds.has("airborne"), "and the player comes to (%s, %.1f, %d, %s, %s, %.1f)" % [p.fall.how, p.fall.t, f.knocked, p.holds.now(), f.how, f.t])
	p.god = true
	# A blast throws the enemies about in the air
	var hit: Array = there(a) # another enemy may come nearer meanwhile
	for e in hit:
		e.launch(Vector3.RIGHT, 9.0)
	await frames(20)
	check(there(a).all(func(e: Node3D) -> bool: return e.clutch == null or e not in hit), "a blast tears the enemies off")
	await frames(120)
	check(there(a).size() > 0 and there(a).all(func(e: Node3D) -> bool: return e.clutch != null), "and the enemies find back to the player")
	# A KABOOM in the middle
	a.kaboom()
	await frames(560)
	check(f.how == "falls" and p.dragged, "a KABOOM changes nothing about the fall (%s, %.0f s)" % [p.fall.how, f.t])
	check(await down(a), "the player lands after a KABOOM")
	await frames(700)
	check(await until(func() -> bool: return p.is_on_floor() and a.is_roof(p.position), 120), "and stands (%s, %s, %.2f m over the floor, %s %s %s, %s)" % [p.is_on_floor(), a.map.get(a.cell_of(p.position)), p.position.y - a.floor_y(a.wave), p.fall.how, p.edge.how, p.last.how, p.holds.now()])
	# The console goes to another floor in the middle
	check(await falls(a, 17, 8, 6, 3.0), "the floor breaks once more")
	a.go_to_floor(5)
	await frames(30)
	check(f.how == "" and a.wave == 5 and a.level.visible and absf(p.position.y - a.floor_y(5)) < 2 and not p.holds.has("airborne") and a.alive == there(a).size(), "the console ends the fall")
	check(f.gutted == null and get_nodes_in_group("enemies").all(func(e: Node3D) -> bool: return e.clutch == null), "and nothing of the fall is left")
	# And to a floor the player has been on
	check(await falls(a, 13, 8, 6, 3.0), "the floor breaks once more")
	a.go_back(5)
	check(await until(func() -> bool: return a.wave == 5, 600), "the console goes back")
	await frames(60)
	check(f.how == "" and a.is_roof(p.position) and absf(p.position.y - a.floor_y(5)) < 2, "and the fall is over there, too")
	# With little health and nothing under the boots
	check(await falls(a, 16, 8, 0, 3.0), "the floor breaks once more")
	for s in f.adrift.things:
		s.gone = true
		s.node.queue_free()
	p.god = false
	f.t = f.FALLS - 1.0
	for e in there(a):
		e.clutch.thrown(Vector3.ZERO)
		e.clutch.at = f.middle + Vector3(9, 5, 0)
		e.clutch.after = 9.0
	p.health = 20
	p.position = f.middle + Vector3(-8, 0, -6)
	check(await down(a), "the player lands hard")
	await frames(5)
	check(not a.over and (p.last.how == "drags" or p.health <= 1), "the zombies come for the player (%s, %d)" % [p.last.how, p.health])
	a.queue_free()
	await frames(5)

# Whatever the console starts in the air, the fall ends, the player stands on a floor, and the number of enemies is right.
func anything() -> void:
	var a := await new_game()
	var p = a.player
	var f = a.freefall
	for line: String in ["clear", "spawn brute", "spawn leech 2", "spawn crow 3", "horde", "last", "die", "throw", "saddle", "ride", "bolt near", "ring 5", "carry bomb", "back 3", "floor 4", "worm", "edge", "fall"]: # and "fall" may end in the player's grave
		a.stands_again()
		p.god = true
		if not await falls(a, 12, 6, 4, 1.5):
			check(false, "%s: the floor breaks (%s, %s, %s, %s, %s, %s, %s, %s, %s)" % [line, p.edge.how, p.last.how, p.flight.how, p.fall.how, p.down, a.over, a.next != null, a.wave, p.holds.now()])
			continue
		var said: String = a.hud.console.run(line)
		await frames(60)
		if f.how == "falls":
			f.t = maxf(f.t, f.FALLS - 1.5)
		var ends := await until(func() -> bool: return f.how == "", 400)
		await until(func() -> bool: return p.is_on_floor() and not p.fall.helpless(), 700)
		check(ends and (a.over or a.collapse != null or p.last.how != "" or p.edge.how != "" or p.suit != null or p.flight.how != "" or p.is_on_floor() and absf(p.position.y - a.floor_y(a.wave)) < 4), "%s: the player is down (%s) on floor %d, %.1f m over the floor, %s %s %s" % [line, said.left(40).replace("\n", " "), a.wave, p.position.y - a.floor_y(a.wave), p.last.how, p.edge.how, p.holds.now()])
		check(a.alive == there(a).size() or a.collapse != null, "%s: every enemy counts (%d and %d)" % [line, a.alive, there(a).size()])
		p.last.stops()
		if p.suit:
			p.suit.leave()
			await until(func() -> bool: return p.suit == null, 300)
		if p.leech:
			p.leech.slip()
		p.flight.ends()
		if p.edge.how:
			p.edge.ends()
		p.kit.cancel()
	a.queue_free()
	await frames(5)
