extends "res://test/test_fps.gd"
# "horde": thousands of zombies climb up a side of the tower (horde.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_horde.gd -- horde

const Floors := preload("res://game/floors.gd")

func _initialize() -> void:
	await horde()
	finish()

func horde() -> void:
	var a: Node3D = load("res://game/arena.tscn").instantiate()
	a.Jobs.off = true # every floor is over once every enemy is dead
	a.tower_seed = 1
	root.add_child(a)
	while not a.loaded:
		await process_frame
	a.need_mouse = false
	a.player.god = true
	var h = a.horde
	h.prepare()
	var waited := 0
	while not h.is_ready() and waited < 3000:
		await process_frame
		waited += 1
	check(h.is_ready(), "all bodies are made")
	var sizes := {}
	for key in h.made:
		sizes[key] = h.made[key].surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3
	var many := 0
	var all := 0
	for s: Array in h.SETS:
		for k in h.KINDS.size():
			many += s[1]
			all += s[1] * sizes[[k, s[0]]]
	print("     triangles to a body: ", sizes, ", ", many, " bodies, ", all / 1000, " thousand triangles")
	check(many > 4000 and all < 2500000, "thousands, and still few triangles")
	# Three hordes: one that nobody stops, one that is blown up, one that is blown up before the first enemy
	for how: String in ["nobody stops the horde", "blasts", "early"]:
		a.go_to_floor(16)
		await frames(200)
		clear(a)
		a.alive = 0
		a.goal = null
		a.to_spawn = 14
		a.rush.tides = 3
		a.rush.tide = 2
		a.timer = 0.0
		var middle := Vector3.ZERO
		var cells: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == ".")
		var first: Vector2i = cells[0] # and not `cells[0]` in there: the sort moves the cell about, and the player stood in another place in every third run
		cells.sort_custom(func(m: Vector2i, n: Vector2i) -> bool: return a.path(a.cell_center(m.x, m.y), a.cell_center(first.x, first.y)).size() < a.path(a.cell_center(n.x, n.y), a.cell_center(first.x, first.y)).size())
		middle = a.cell_center(cells[cells.size() / 2].x, cells[cells.size() / 2].y) + Vector3.UP * a.floor_y(16)
		a.player.position = middle
		a.player.velocity = Vector3.ZERO
		var said: String = a.rush.cheat("horde")
		check(h.is_there(), "%s: the horde begins (%s)" % [how, said])
		if not h.is_there():
			continue
		var came: int = a.to_spawn
		check(came == 25, "%s: nearly twice as many (%d)" % [how, came])
		if how == "early":
			await frames(60 * 9)
			for k in 4:
				a.explode(h.crest() + Vector3.DOWN * 1.5 + h.place.out, 4)
				await frames(8)
			check(h.gone >= 0 and a.to_spawn == 0, "blown up before the first hand is up, and nobody comes (%d left)" % a.to_spawn)
		else:
			await frames(int(60 * (h.RISES + 0.5)))
			check(h.is_up(), "%s: hands on the parapet" % how)
			if how == "blasts":
				await frames(60 * 2)
				a.timer = INF # nobody else comes for now
				a.player.position = h.crest() - h.place.out * (a.PARAPET_W + h.HEAP.z + 0.8) + Vector3.DOWN * (a.PARAPET_H - 0.05)
				a.player.rotation.y = atan2(-h.place.out.x, -h.place.out.z)
				var low: float = a.player.position.y
				var high := low
				Input.action_press("forward")
				for k in 200:
					await physics_frame
					for e in get_nodes_in_group("enemies"): # the way is free
						if e.position.distance_to(a.player.position) < 5:
							a.uncount(e)
							e.remove_from_group("enemies")
							e.queue_free()
					high = maxf(high, a.player.position.y)
					if high > low + 0.9:
						break
				Input.action_release("forward")
				check(high > low + 0.7 and not a.player.edge.how, "the player walks up the pile (%.2f m up)" % (high - low))
				a.timer = 0.0
				a.player.position = middle
				h.shot(h.crest() + h.place.out * 8 + Vector3.UP * 3, h.crest() + Vector3.DOWN * 6, null)
				check(h.blows.size() == 1, "a shot goes into the mass")
				await frames(60 * 4)
				var before: int = a.to_spawn
				for k in 4:
					a.explode(h.crest() + Vector3.UP * 0.5, 4)
					await frames(10)
				check(h.gone >= 0 and h.ramp == null and a.to_spawn == 0 and before > 0, "%s: three blasts, and the pile falls with everybody still to come (%d)" % [how, before])
		var over := 0
		var on_floor := 0
		var high_up := 0
		var on_pile := {}
		var secs := 0
		var seen := {}
		while secs < 60 * 200 and (a.to_spawn > 0 or a.alive > 0 or h.gone < 0):
			await physics_frame
			secs += 1
			for e in get_nodes_in_group("enemies"):
				if not seen.has(e.get_instance_id()):
					seen[e.get_instance_id()] = e.position
					over += int(h.place and Vector2(e.position.x - h.crest().x, e.position.z - h.crest().z).length() < 3.5)
				elif e.rising <= 0 and h.gone < 0 and h.place and e.is_on_floor() and e.position.y > a.floor_y(16) + 0.35 and e.position.distance_to(h.crest()) < 5 and not on_pile.has(e.get_instance_id()):
					on_pile[e.get_instance_id()] = true
					high_up += 1
				elif e.rising <= 0 and e.position.distance_to(a.player.position) < (3.0 if e.kind != "crow" or secs < 60 * 60 else 12.0) and e.health > 0: # a crow may circle for a long time, and a player would shoot
					on_floor += 1
					e.hurt(99999)
			if a.next:
				break
		if how == "nobody stops the horde":
			check(over >= came - 4 and seen.size() >= came, "enemies come over the crest (%d of %d)" % [over, seen.size()])
			check(high_up >= 5, "enemies walk down the pile (%d were seen on the pile)" % high_up)
			check(on_floor >= came * 0.8, "and all of the enemies get to the player (%d of %d)" % [on_floor, came])
		check(h.gone >= 0 or not h.is_there(), "%s: the horde ends (%d s)" % [how, secs / 60])
		check(a.alive == a.rush.above.waiting() and a.to_spawn == 0, "%s: nobody is left (%d alive, %d to come)" % [how, a.alive, a.to_spawn])
		await frames(60 * 13)
		check(not h.is_there() and h.ramp == null and not h.visible, "%s: nothing is left of the mass" % how)
		for k in 60 * 60: # what lay about may still climb out of the grave
			if a.next:
				break
			await physics_frame
			for e in get_nodes_in_group("enemies"):
				if e.rising <= 0 and e.health > 0 and k % 60 == 0:
					e.hurt(99999)
		check(a.next != null, "%s: and the floor is over (%s, %d alive, %d to come)" % [how, a.rush.mood, a.alive, a.to_spawn])
	a.free()
	await frames(3)
