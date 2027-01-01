extends "res://test/test_fps.gd"
# The jobs on a floor, and the current.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_goals.gd -- goals

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["goals"]:
			await goals()
			await shocks()
		["wages"]: await wages()
		_: check(false, "pass goals or wages after --")
	await finish()

# Floors that want something else than everybody dead.
func goals() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	var found := {} # kind: [tower, floor]
	var share := 0
	var could := 0
	var in_a_row := 0
	var wrong := []
	for tower in range(1, 60):
		for n in range(1, 41): # the later floors have an old goal now and then (LATE)
			var kind: String = a.Goals.of(tower * 31, n)
			var derrick: bool = a.Floors.usual_plan(tower * 31, n) in a.Rig.DERRICKS
			if derrick != (kind == "blowout"):
				wrong.append([tower * 31, n, kind])
			could += int(n >= a.Goals.LATE and n % 5 and n != a.Floors.LIFT and not a.Floors.hoisted(tower * 31, n) and not a.Floors.on_air(tower * 31, n) and not a.Floors.lives(tower * 31, n) and not a.Floors.splits(tower * 31, n) and not derrick)
			if kind:
				share += int(kind in ["power", "marked"] and n > 4)
				in_a_row += int(kind in ["power", "marked"] and n > 4 and a.Goals.of(tower * 31, n - 1) in ["power", "marked", "bridge"])
				if not found.has(kind):
					found[kind] = [tower * 31, n]
	check(wrong.is_empty(), "every floor with a derrick has the job to blow up the rig, and no other floor has that job %s" % [wrong.slice(0, 4)])
	check(found.size() == 5 and share > could * 0.08 and share < could * 0.3 and in_a_row == 0 and a.Goals.of(31, 4) == "power" and range(1, 3).all(func(n: int) -> bool: return a.Goals.of(31, n) == "") and a.Goals.of(31, 5) == "", "later floors have a power cut or the marked now and then, never two in a row %s (%d of %d)" % [found, share, could])
	for kind: String in found:
		a.tower_seed = found[kind][0]
		var n: int = found[kind][1]
		a.Floors.picked.clear()
		a.go_to_floor(n)
		await frames(60 * 4)
		var g = a.goal
		var ground: float = a.floor_y(n)
		if not g or g.kind != kind:
			check(false, "floor %d is one with a goal (%s)" % [n, kind])
			continue
		await frames(60 * 6)
		check(a.alive > 0 and a.next == null, "%s: the enemies come (%d)" % [kind, a.alive])
		a.slay_all()
		await frames(30)
		var more := false
		for k in 60 * 14:
			await physics_frame
			more = more or a.to_spawn + a.alive > 0
		check(a.next == null and more, "%s: killing all the enemies isn't enough" % kind)
		match kind:
			"power":
				check(a.shell.lamps.all(func(l): return l.light.light_energy == 0), "the floor is dark")
				check(g.spots.size() == 3 and g.spots.all(func(s): return a.path(a.stairs_foot(), g.to_global(s) + Vector3(0, 0.1, 0)).size() > 1), "three generators, and a way to each %s" % [g.spots])
				for i in 3:
					var there: Vector3 = g.to_global(g.spots[i])
					var side: Vector3 = g.rigs[i].global_basis.z
					check(a.map.get(a.cell_of(there + side * 1.6), " ") == ".", "the cord comes out where the player can stand")
					var beside := func() -> void:
						p.velocity = Vector3.ZERO
						p.position = there + side * 1.3 + Vector3.UP * 0.1
						p.rotation.y = atan2(side.x, side.z)
					beside.call()
					await frames(10)
					check(g.prompt() == "[F] PULL THE CORD" and g.at_cord() == i, "you're told what to do with one")
					check(g.next_place()[0].distance_to(there) < 3, "and which is the next")
					if i == 0: # tap F, and the generator needs a few pulls; leave the generator, and the pulls are lost
						await frames(60)
						check(g.shares[0] == 0, "the generator doesn't start alone")
						for k in 2:
							Input.action_press("use")
							await frames(3)
							Input.action_release("use")
							for f in 80:
								beside.call()
								await physics_frame
						check(absf(g.shares[0] - 2.0 / g.PULLS) < 0.02 and p.kit.how == "" and p.gun.visible, "one tap is one pull, and then you have your gun again (%.2f)" % g.shares[0])
						await frames(60 * 6)
						check(g.shares[0] < 2.0 / g.PULLS - 0.03, "the generator loses the pulls")
					Input.action_press("use")
					var pulls := 0
					for k in 60 * 12:
						beside.call()
						await physics_frame
						pulls = k
						if g.shares[i] >= 1:
							break
					Input.action_release("use")
					check(g.shares[i] >= 1 and pulls < 60 * 5, "hold F, and the player pulls until the generator runs (%.1f s)" % (pulls / 60.0))
					await frames(50)
					check(p.kit.how == "" and g.rigs[i].get_node("handle").visible, "and lets go of the cord")
					if i == 0:
						await frames(150)
						var lit: int = a.shell.lamps.filter(func(l): return l.light.light_energy > 0).size()
						check(lit > 0 and lit < a.shell.lamps.size(), "one generator lights a part of the floor (%d of %d)" % [lit, a.shell.lamps.size()])
			"blowout": # by hand in test_derrick.gd
				p.position = a.stairs_foot() - Vector3.UP * 1.5
				for i in 3:
					for k in g.Valves.NOTCHES:
						g.pull(i)
					await frames(60 * 8 if i < 2 else 60 * 10)
			"bridge": # by hand in test_bridge.gd
				p.position = a.stairs_foot() - Vector3.UP * 1.5
				g.bridge.begins()
				g.bridge.t = g.bridge.SLAMS - 0.1
				await frames(20)
				for i in 9:
					g.bridge.strain(i % 3, 0.34, g.bridge.look.pipe_at(i % 3))
				await frames(60 * 14)
			"drill":
				p.position = a.stairs_foot() - Vector3.UP * 1.5
				await frames(120)
				check(g.shares[0] == 0, "nothing happens while nobody is in the ring")
				for k in 60 * 50:
					p.position = g.to_global(g.spots[0]) + Vector3(1.6, 0.1, 0)
					p.velocity = Vector3.ZERO
					await physics_frame
					if g.done:
						break
			"marked":
				var together := 0
				for k in 60 * 150:
					await physics_frame
					together = maxi(together, g.marks.size())
					if k % 60 == 0:
						for e in get_nodes_in_group("enemies"):
							if e.tag in g.marks or randf() < 0.2:
								a.slay(e)
					if g.done:
						check(a.rush.tide >= 3 and together == 1 and g.clock > 30, "each marked zombie comes with a separate tide (%d tides, %d at once, %d s)" % [a.rush.tide, together, g.clock])
						break
		check(g.done, "%s: the goal can be done" % kind)
		var last := 0
		for k in 60 * 25:
			await physics_frame
			if is_instance_valid(a.rush.last_one) and a.rush.last_one.final and a.rush.last_one.health > 0:
				last += 1
				if last == 1:
					check(get_nodes_in_group("enemies").size() == 1, "%s: the rest die when the goal is done, and all the lost strength runs into the last zombie" % kind)
				if last == 120:
					a.slay(a.rush.last_one)
			if a.next:
				break
		check(last >= 120, "%s: the strengthened zombie is the last one" % kind)
		check(a.next != null and get_nodes_in_group("enemies").is_empty(), "%s: and when the last zombie is dead the stairs come" % kind)
	a.free()

# A floor with a job pays for as many enemies as the floor would have without the job, however long the player waits (issue 59).
func wages() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	for kind: String in ["power", "drill", "marked"]:
		var n := 0
		for tower in range(1, 200):
			for floor_number in range(4, 24):
				if not n and a.Goals.of(tower * 31, floor_number) == kind:
					a.tower_seed = tower * 31
					n = floor_number
		a.Floors.picked.clear()
		p.perks.clear()
		a.go_to_floor(n)
		p.position = a.stairs_foot() - Vector3.UP * 1.5
		var g = a.goal
		var usual: int = a.usual(n)
		var pays: int = g.purse
		var kills := 0
		var paid := 0
		var after := 0 # kills since the last one that paid
		var died := {}
		var extra := [a.hatch(dummy(a, p.position + Vector3(2, 0, 3), "host")), dummy(a, p.position + Vector3(-2, 0, 3))] # a parasite and a raised zombie
		extra[1].raised = true
		var first: int = a.score
		for e in extra:
			died[e.tag] = true
			a.slay(e)
		check(a.score > first and g.purse == pays, "%s: a parasite and a raised zombie pay, and take the pay of no other enemy" % kind)
		var purse: int = g.purse
		for k in 60 * 200:
			await physics_frame
			paid += purse - g.purse # some die without the test: over the edge, or in fire
			purse = g.purse
			if k % 25 == 0:
				for e in get_nodes_in_group("enemies"):
					if e.tag not in died and e.tag not in g.marks and e.health > 0 and e.rising <= 0:
						died[e.tag] = true
						var had: int = a.score
						var left: int = g.purse
						a.slay(e)
						kills += 1
						paid += left - g.purse # not what comes on top on any floor: a parasite and a raised zombie
						after = after + 1 if a.score == had else 0
						purse = g.purse
						break
			if after > 25:
				break
		check(not g.done and a.next == null and after > 25 and absi(pays - usual) <= maxi(6, usual / 4) and absi(paid - pays) <= 2 and g.purse == 0, "%s: %d enemies die while the player waits, and %d of the enemies pay, as on a floor without a job (%d)" % [kind, kills, paid, usual])
		var rich := [a.score, a.cash]
		var host = dummy(a, p.position + Vector3(0, 0, 3), "host")
		p.perks.append("evict")
		host.hurt(9999, true)
		var leech = a.hatch(dummy(a, p.position + Vector3(2, 0, 3), "host"))
		a.slay(leech)
		a.Deaths.goes_over(dummy(a, p.position + Vector3(-2, 0, 3)))
		await frames(3)
		check([a.score, a.cash] == rich and a.hud.dust_for < 1, "%s: nor does a head, a parasite or a shove over the edge, and the money turns to dust %s" % [kind, [a.score - rich[0], a.cash - rich[1]]])
		for k in 60 * 20:
			await physics_frame
			if get_nodes_in_group("enemies").size() >= 2:
				break
		check(get_nodes_in_group("enemies").size() >= 2, "%s: and enemies still come for the player" % kind)
		a.player.last.writes_down()
		check(a.player.last.owed[n].goal[2] == 0, "%s: a fall and the way back up don't fill the purse" % kind)
		a.player.last.owed.clear()
		if kind == "marked":
			for k in 60 * 60:
				await physics_frame
				if g.marks:
					break
			var marked = get_nodes_in_group("enemies").filter(func(e: Node3D) -> bool: return e.tag in g.marks)
			var had: int = a.score
			if marked:
				a.slay(marked[0])
			check(marked.size() == 1 and a.score > had, "the marked enemy always pays")
			a.rest.level = a.level
			a.rest.hole = p.position + Vector3(3, 0, 3)
			var heap = a.rest.out_of_nothing(15, 4)
			had = a.score
			a.slay(heap)
			check(a.score > had and g.purse == 0, "and so does the heap, which comes once on a floor")
	a.free()

# A generator that catches holds up every enemy nearby (shock.gd), each enemy in a different way, and lets go of all the enemies again.
func shocks() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	a.rest.met = true
	a.rest.rose = 99
	a.go_to_floor(4)
	await frames(60 * 3)
	var g = a.goal
	clear(a)
	a.timer = INF
	a.to_spawn = 0
	# The generator with the most room around, and every enemy at a place in sight of the generator.
	var free := func(i: int, far: float) -> Array:
		var from: Vector3 = g.to_global(g.spots[i]) + Vector3.UP * 1.4
		return a.map.keys().filter(func(c) -> bool:
			var at: Vector3 = a.cell_center(c.x, c.y) + Vector3.UP * a.floor_y(4)
			return a.map[c] == "." and a.cell_of(from) != c and at.distance_to(from) < far and a.ray(from, at + Vector3.UP * 1.1, a.WORLD).is_empty() and a.ray(from, at + Vector3.UP * 0.4, a.WORLD).is_empty()).map(func(c) -> Vector3: return a.cell_center(c.x, c.y) + Vector3.UP * (a.floor_y(4) + 0.02))
	var best := range(3)
	best.sort_custom(func(x: int, y: int) -> bool: return free.call(x, 7.5).size() > free.call(y, 7.5).size())
	var gen: int = best[0]
	var engine: Vector3 = g.to_global(g.spots[gen])
	var places: Array = free.call(gen, 7.5)
	places.sort_custom(func(x: Vector3, y: Vector3) -> bool: return x.distance_to(engine) < y.distance_to(engine))
	var side: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD].filter(func(w): return a.map.get(a.cell_of(engine + w * 1.6), " ") == ".")[0]
	var all := {}
	var who := func(name: String, kind := "walker") -> Node3D:
		var e = a.make_enemy(kind)
		a.game.add_child(e)
		a.alive += 1
		e.unearth()
		e.rising = 0
		e.position = places[(all.size() * 3 + 2) % places.size()] + Vector3(all.size() % 3 * 0.35 - 0.35, 0, all.size() % 4 * 0.3 - 0.45)
		e.ground = a.floor_y(4)
		all[name] = e
		return e
	who.call("a walker")
	who.call("a runner", "runner")
	who.call("a spitter", "spitter").begin_cast()
	who.call("a host", "host")
	who.call("a brute", "brute")
	who.call("a summoner", "summoner")
	who.call("one without an arm").sever(3, Vector3.UP)
	Wounds.start_legless(who.call("a crawler"))
	who.call("a nearly dead zombie").health = 1
	who.call("one in the ground").rising = 1.2
	who.call("one of ice").chill(9.0, 0, 50)
	who.call("a thrown zombie").launch(Vector3.FORWARD, 3)
	who.call("one that gets up").launch(Vector3.BACK, 1)
	who.call("a crow", "crow")
	all["a crow"].position = engine + side * 2.5 + Vector3.UP
	who.call("the bloated", "floater")
	who.call("a gargoyle", "gargoyle").be("ground")
	var bug = who.call("a parasite", "leech")
	bug.rising = 0
	bug.show()
	var away = who.call("one far off")
	var far: Array = a.map.keys().filter(func(c) -> bool: return a.map[c] == "." and (a.cell_center(c.x, c.y) + Vector3.UP * a.floor_y(4)).distance_to(engine) > 17)
	away.position = a.cell_center(far[0].x, far[0].y) + Vector3.UP * (a.floor_y(4) + 0.02)
	await frames(6)
	for i in g.PULLS - 1:
		g.pull(gen)
	p.god = false
	p.health = p.max_health
	var front: Vector3 = g.rigs[gen].global_basis.z # where the cord comes out
	p.position = engine + front * 1.3 + Vector3.UP * 0.1
	p.rotation.y = atan2(front.x, front.z)
	p.velocity = Vector3.ZERO
	var cash: int = a.cash
	var stone: int = all["a gargoyle"].crust
	Input.action_press("use")
	for i in 60:
		await physics_frame
		if g.shares[gen] >= 1:
			break
	Input.action_release("use")
	check(g.shares[gen] >= 1 and p.kit.flung > 0 and a.shock.visible, "the last pull, and the current goes through the player's hand as well")
	for e in all.values(): # whatever the engine's start has brought is no part of this
		if is_instance_valid(e) and e.health > 0:
			e.attack = 0.0
	a.to_spawn = 0
	await frames(24)
	var caught := all.keys().filter(func(n: String) -> bool: return is_instance_valid(all[n]) and all[n].volts != null)
	check(caught.size() >= 15 and "one far off" not in caught, "the current jumps to every enemy nearby, from enemy to enemy, and no further (%d of %d, not %s)" % [caught.size(), all.size(), all.keys().filter(func(n: String) -> bool: return n not in caught)])
	check(all["a spitter"].casting < 0 and all["a summoner"].casting < 0, "every enemy that was casting something has stopped")
	check(a.shock.multimesh.instance_count < 900 and a.shock.glare.visible, "there's light")
	var at := {}
	for n: String in caught:
		at[n] = all[n].position
	var rose: float = all["one in the ground"].rising
	var hips := []
	var head := []
	var big = all["a brute"]
	var knelt := 0.0
	var lit := {}
	for k in 100:
		await physics_frame
		knelt = maxf(knelt, big.kneeling)
		lit[all["a gargoyle"].seams.filter(func(seam): return seam.visible).size()] = true
		hips.append(all["a walker"].pieces[6].node.position.y)
		head.append(all["a walker"].pieces[1].node.quaternion.get_euler().x)
	var moved := func(n: String) -> float: return ((all[n].position - at[n]) * Vector3(1, 0, 1)).length() if is_instance_valid(all[n]) else 0.0
	var walks := ["a walker", "a runner", "a spitter", "a host", "a summoner", "one without an arm", "a crawler", "one in the ground", "the bloated", "a brute", "a gargoyle"].filter(func(n: String) -> bool: return n in at and moved.call(n) > 0.35)
	check(walks.is_empty(), "and the enemies can't get away from the spot %s" % [walks.map(func(n: String) -> String: return "%s %.1f m" % [n, moved.call(n)])])
	var shakes := 0.0
	for k in range(1, head.size()):
		shakes += absf(head[k] - head[k - 1]) / head.size()
	check(shakes > 0.03 and hips.max() > 0.62 and head.reduce(func(x: float, y: float) -> float: return x + y) / head.size() > 0.12, "up on the toes with heads thrown back, shaking hard (%.3f a step)" % shakes)
	check(all["one in the ground"].rising == rose and rose > 0, "no zombie climbs out of the grave in the current (%.2f)" % all["one in the ground"].rising)
	check(not is_instance_valid(all["a crow"]) or all["a crow"].mood in ["down", "tumble"], "a crow lies on the floor")
	check(not is_instance_valid(bug) or bug.dazed > 0 or bug.flying, "and a parasite lies on the back")
	check(all["a gargoyle"].crust < stone and all["a gargoyle"].crust > stone / 2 and lit.size() > 2, "the gargoyle's stone cracks, and light comes out of the stone here and there")
	check(knelt > 0.9, "a brute fights the current until the brute's knee gives way")
	check(all["a nearly dead zombie"].health <= 0 and a.cash == cash, "only the nearly dead zombie dies of the current, and the death pays nothing")
	check(["a walker", "a runner", "a host", "a brute", "a crawler"].all(func(n: String) -> bool: return all[n].health > all[n].max_health * 0.85), "the others hardly feel the current")
	check(p.health == p.max_health, "and nobody touches you")
	# A zombie comes near the current, and the player shoots a zombie in the current.
	var late = who.call("one who comes later")
	await frames(20)
	check(late.volts != null, "a zombie that gets there meanwhile is caught as well")
	var stiff = all["one without an arm"]
	stiff.position = engine + side * 3.2 # with nobody and nothing beside the zombie
	var stood: Vector3 = stiff.position
	await frames(2)
	stiff.stagger(side, 6)
	await frames(5)
	check(stiff.parts.is_empty() and stiff.body.rotation.length() > 0.05, "push a zombie, and the zombie goes over in one piece (%s)" % stiff.body.rotation)
	var fell := false
	for k in 60:
		await physics_frame
		if stiff.parts:
			fell = true
			break
	check(fell and (stiff.parts[1].position - stood).dot(side) > 0.9 and stiff.volts != null, "as stiff as a board, and the current still has the zombie (%.2f m that way)" % ((stiff.parts[1].position - stood).dot(side) if fell else 0.0))
	var shot = all["a walker"]
	shot.hurt(shot.health / 2)
	shot.hurt(shot.health)
	check(shot.health <= 0 and a.cash > cash, "the player may use the current, and the kill pays")
	await frames(10)
	check(not shot.parts.is_empty(), "the zombie goes off, and is thrown (%s)" % [shot.kick])
	# The current is over.
	p.god = true # the zombies would drag the player away by now
	var last := 0
	for k in 60 * 6:
		await physics_frame
		if all.values().any(func(e) -> bool: return is_instance_valid(e) and e.volts != null):
			last = k
	check(last > 40 and last < 60 * 5, "then the current lets go of all the enemies (after %.1f s more)" % (last / 60.0))
	for k in 60 * 4: # the knee gives way again when anything else hits the brute meanwhile
		if big.kneeling < 0.1:
			break
		await physics_frame
	check(big.kneeling < 0.1, "a brute gets up again (%.1f)" % big.kneeling)
	var g2 = all["a gargoyle"]
	check(g2.seams.filter(func(seam): return seam.visible).size() <= ceili((1 - float(g2.crust) / g2.crust_full) * g2.seams.size()), "and a gargoyle has only the cracks from the current")
	var before := {}
	for n: String in all:
		if is_instance_valid(all[n]) and all[n].health > 0 and all[n].pieces.size() >= 11:
			before[n] = all[n].position
			check(all[n].body.rotation.length() < 0.1 or all[n].upset or n in ["a gargoyle", "the bloated", "a brute"], "%s stands straight again (%s)" % [n, all[n].body.rotation])
	p.god = true
	p.position += side * 0.5
	await frames(60 * 4)
	var still := before.keys().filter(func(n: String) -> bool: return is_instance_valid(all[n]) and all[n].health > 0 and all[n].position.distance_to(before[n]) < 0.3 and all[n].position.distance_to(p.position) > 3 and n not in ["one far off", "a gargoyle", "a spitter", "a summoner"])
	check(still.is_empty(), "and the enemies come for the player again %s" % [still])
	check(a.shock.held.is_empty() and a.shock.fields.is_empty() and not a.shock.visible and not a.shock.glare.visible, "nothing of the current is left (%d)" % a.shock.held.size())
	# Gone in the middle of the current, with the floor and everybody on the floor.
	a.hud.console.run("shock 2")
	await frames(30)
	check(a.shock.visible, "`shock` in the console shows the current")
	a.go_to_floor(2)
	await frames(60 * 6)
	check(a.shock.held.is_empty() and not a.shock.visible, "and the current is over on another floor as well")
	a.free()
