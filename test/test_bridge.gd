extends "res://test/test_fps.gd"
# The fallen skyscraper (bridge.gd, issue 84). "bridge": which floors, the fall, the offices, enemies over the bridge, both ways to win, and the player who falls along.
# "bridge2": the rare cases.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_bridge.gd -- bridge job

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		await call(args[1])
	elif args[0] == "bridge":
		await places()
		await job()
		await hold()
	elif args[0] == "bridge2":
		await trouble()
		await trouble2()
		await coffins()
		await hooked()
	await finish()

# The floor with the bridge, right before the first crack.
func up_to(a, tower: int) -> Node3D:
	a.Floors.picked.clear()
	a.tower_seed = tower
	a.city.move_to_friends()
	a.go_to_floor(a.Goals.Bridge.floor_of(tower))
	await frames(3)
	a.player.god = true
	return a.goal.bridge

# Every tower has one such floor, on a side where the tower next door has room to come down.
func places() -> void:
	var a: Node3D = await new_game()
	var bad := []
	var floors := {}
	var ways := {}
	for k in 40:
		var tower: int = 3 + k * 2477
		a.Floors.picked.clear()
		var all := range(1, 30).filter(func(n: int) -> bool: return a.Goals.of(tower, n) == "bridge")
		if all.size() != 1:
			bad.append([tower, all])
			continue
		floors[all[0]] = floors.get(all[0], 0) + 1
		var map: Dictionary = a.Floors.generate(tower, all[0])
		var site: Dictionary = a.Goals.Bridge.find(map)
		ways[site.way] = ways.get(site.way, 0) + 1
		for i in 4:
			var c: Vector2i = site.cell + Vector2i(absi(site.way.y), absi(site.way.x)) * i
			if map[c] not in ".c" or map.get(c + site.way, " ") != " ":
				bad.append([tower, all[0], c, map[c]])
	check(bad.size() < 4, # where every open floor hangs from a crane
		 "every tower has one floor where the tower next door falls %s %s %s" % [floors, ways, bad.slice(0, 4)])
	a.free()

func job() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var b = await up_to(a, 2480)
	var g = a.goal
	check(g.kind == "bridge" and b.t < 0 and g.line() == "", "floor %d begins as any other floor" % a.wave)
	var times := {}
	var most := {}
	var until := func(what: Callable, secs: float, name: String) -> void:
		var steps := 0
		while not what.call() and steps < secs * 60:
			var from := Time.get_ticks_usec()
			b._physics_process(0.0)
			times[name] = maxf(times.get(name, 0.0), (Time.get_ticks_usec() - from) / 1000.0)
			most[name] = maxi(most.get(name, 0), a.alive)
			steps += 1
			await physics_frame
	p.position = b.middle() - b.out * 9 + Vector3.UP * 0.05
	p.rotation.y = atan2(-b.out.x, -b.out.z)
	await until.call(func() -> bool: return b.t >= 0, 30, "before")
	check(b.t >= 0 and a.stage.now() == "bridge", "the first crack comes some %d seconds later" % b.clock)
	await until.call(func() -> bool: return b.t >= b.SLAMS, 15, "falls")
	await frames(3)
	check(b.is_open() and a.map.get(b.cells(0, 1)[0]) == b.ON, "the tower lies against the floor, and the gap is open")
	await until.call(func() -> bool: return a.alive > 5, 20, "comes")
	check(a.alive > 5, "enemies climb out of the mass (%d)" % a.alive)
	var here := {}
	await until.call(func() -> bool:
		for e in root.get_tree().get_nodes_in_group("enemies"):
			if e.health > 0 and not b.holds(e.position) and (e.position - b.middle()).dot(b.out) < -1 and e.position.y < b.global_position.y + 1:
				here[e.tag] = true
		return here.size() >= 5, 25, "fight")
	check(here.size() >= 5, "and run down the bridge onto the floor (%d)" % here.size())
	print("longest step in ms: ", times, ", enemies ", most)
	# The pipes, one with real shots
	var pipe := func(k: int) -> void:
		p.velocity = Vector3.ZERO
		p.position = b.deep_in(b.look.PIPES[k].z + 1.2, b.look.PIPES[k].x * 0.25, 0.1)
		var to: Vector3 = b.look.pipe_at(k) - p.position - Vector3.UP * 1.6
		p.rotation.y = atan2(-to.x, -to.z)
		p.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	for e in root.get_tree().get_nodes_in_group("enemies"):
		a.slay(e)
	await frames(2)
	pipe.call(0)
	await frames(4)
	aim(p, b.look.pipe_at(0))
	p.shots.shoot(p.weapon())
	await frames(3)
	check(g.shares[b.PIPE] > 0, "a shot wears down a gas pipe (%.2f)" % g.shares[b.PIPE])
	for k in 3:
		pipe.call(k)
		for i in 40:
			a.wears_down(b.look.pipes[k].hit, b.look.pipe_at(k), 60.0)
		await frames(4)
	check(b.pipes() == 3 and b.flees >= 0, "three pipes burst, and the bridge begins to give")
	check(b.line().begins_with("GET OFF"), "the display says what to do: " + b.line())
	p.position = b.deep_in(9.0, -1.0, 0.1)
	await until.call(func() -> bool: return b.torn >= 0, 9, "gives")
	await frames(3)
	check(g.done and p.edge.how == "falls", "the bridge tears off with the player on the bridge, and the player falls (%s)" % p.edge.how)
	check(a.map.get(b.cells(0, 1)[0], " ") == " " and b.gate != null, "and the fence is back")
	p.last.stops()
	p.edge.ends()
	p.position = b.middle() - b.out * 6 + Vector3.UP * 0.05
	await until.call(func() -> bool: return b.look.gone, 12, "lies")
	check(b.look.gone and a.city.tops[a.city.beside[b.site.way]].foot.y < b.middle().y - 40, "only the stump of the tower is left")
	for i in 60 * 30:
		await physics_frame
		for e in root.get_tree().get_nodes_in_group("enemies"):
			if e.health > 0 and i % 60 == 0:
				a.slay(e)
		if a.next:
			break
	check(a.next != null, "and the floor ends as every floor")
	a.free()

# Hold the bridge until the bridge breaks, from the floor.
func hold() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var b = await up_to(a, 9911)
	b.begins()
	b.t = b.SLAMS - 0.1
	p.position = b.middle() - b.out * 12 + Vector3.UP * 0.05
	var most := 0
	for i in 60 * 100:
		await physics_frame
		most = maxi(most, a.alive)
		if i % 120 == 0:
			for e in root.get_tree().get_nodes_in_group("enemies"):
				if e.health > 0 and randf() < 0.4:
					a.slay(e)
		if b.torn >= 0:
			break
	check(b.torn >= 0 and absf(b.t - b.SLAMS - b.HOLDS - b.FLEES) < 2, "the bridge breaks after %d seconds of holding" % (b.t - b.SLAMS))
	check(most <= a.CROWD, "never more than %d enemies at once" % most)
	await frames(30)
	check(p.edge.how == "" and a.goal.done, "a player on the floor stays there")
	a.free()

func look() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var b = await up_to(a, 2480)
	p.position = b.middle() - b.out * 9 + Vector3.UP * 0.05
	b.begins()
	b.t = b.SLAMS - 0.5
	for k in 12:
		await frames(90)
		print("t %.1f alive %d " % [b.t, a.alive], root.get_tree().get_nodes_in_group("enemies").map(func(e): var s: Vector3 = b.seen(e.position); return "%s z%.1f x%.1f y%.1f v%.1f%s%s" % [e.kind[0], s.z, s.x, s.y, e.velocity.length(), " limp" if e.parts else "", " rising" if e.rising > 0 else ""]))
	print("player ", b.seen(p.position), " ", p.edge.how)
	a.free()

# The console, a player who falls down a floor in the middle, a KABOOM, a player who dies on the bridge, and enemies on the bridge at the end.
func trouble() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var b = await up_to(a, 9911)
	var n: int = a.wave
	var way: Vector2i = b.site.way
	var stump: Dictionary = a.city.tops[a.city.beside[way]]
	var whole: float = stump.foot.y
	b.begins()
	b.t = b.SLAMS - 0.1
	await frames(60 * 6)
	check(b.is_open() and b.look.throng.look.size() == b.look.Throng.SETS.size(), "the mass is there")
	b.strain(1, 0.4, b.look.pipe_at(1))
	var held: float = a.goal.shares[b.HOLD]
	p.last.writes_down() # as if the player fell, and came back
	var wrote: Array = p.last.owed[n].goal
	a.go_to_floor(n - 1)
	await frames(30)
	check(absf(stump.foot.y - whole) < 0.1, "the tower stands again while the player is on another floor")
	a.go_to_floor(n)
	await frames(6)
	b = a.goal.bridge
	a.goal.hear(wrote[0], wrote[1]) # as goes_on in last.gd does. The console forgets what is owed
	await frames(3)
	check(b.is_open() and a.goal.shares[b.HOLD] >= held and absf(a.goal.shares[b.PIPE + 1] - 0.4) < 0.01 and b.body.collision_layer == a.WORLD, "back on the floor the bridge is there, as the player left the bridge (%.2f)" % a.goal.shares[b.HOLD])
	await frames(60 * 9)
	check(a.alive > 3, "and enemies come (%d)" % a.alive)
	# Everybody on the bridge falls along, the dead too
	var dead = put_dead(a, b.deep_in(8, 1, 0.5))
	await frames(150)
	var lay: float = dead.parts[0].position.y if is_instance_valid(dead) and dead.parts else INF
	for i in 60 * 20:
		if root.get_tree().get_nodes_in_group("enemies").any(func(e): return e.health > 0 and b.is_on_bridge(e.position) and b.seen(e.position).z > 8):
			break
		for e in root.get_tree().get_nodes_in_group("enemies") if i % 90 == 0 else []: # who stands about on the floor keeps new enemies away
			if e.health > 0 and not b.is_on_bridge(e.position):
				a.slay(e)
		await physics_frame
	var there := root.get_tree().get_nodes_in_group("enemies").filter(func(e): return b.is_on_bridge(e.position) and b.seen(e.position).z > 2.5) # not an enemy who gets off in the last moment
	b.gives()
	b.flees = b.FLEES - 0.1
	await frames(20)
	check(b.torn >= 0 and there.size() > 0 and there.all(func(e): return not is_instance_valid(e) or e.parts or e.health <= 0 or e.position.y < b.global_position.y), "%d enemies on the bridge lose the hold %s" % [there.size(), there.filter(func(e): return is_instance_valid(e) and not e.parts and e.health > 0).map(func(e): return [e.kind, e.position.y - b.global_position.y, e.rising, e.crawling, e.getting_up])])
	await frames(60)
	check(not is_instance_valid(dead) or dead.parts.is_empty() or dead.parts[0].position.y < lay - 3, "and the dead fall along")
	check(range(a.area.position.x, a.area.end.x).all(func(x: int) -> bool: return range(a.area.position.y, a.area.end.y).all(func(y: int) -> bool: return a.map.has(Vector2i(x, y)) and a.map[Vector2i(x, y)] != b.ON)), "the map is whole again")
	var ended := false
	for i in 60 * 40:
		await physics_frame
		for e in root.get_tree().get_nodes_in_group("enemies") if i % 60 == 0 else []:
			if e.health > 0 and e.position.y > b.global_position.y - 1:
				a.slay(e)
		if a.next:
			ended = true
			break
	check(ended and b.is_down(), "the count is right, and the floor ends (%d)" % a.alive)
	# The console in the middle
	a.go_to_floor(n)
	await frames(6)
	b = a.goal.bridge
	b.begins()
	b.t = b.SLAMS - 1.0
	await frames(20)
	a.floor_cleared()
	check(a.next == null, "no floor comes down while the tower next door is in the way")
	for i in 60 * 14:
		await physics_frame
		if a.next:
			break
	check(a.next != null and b.torn > 4, "a floor that is over waits until the tower is down")
	a.free()

# With the zipline hook a player who fell through a hole in the bridge is back at once and the job goes on, and so is a player who fell with the bridge.
func hooked() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var b = await up_to(a, 9911)
	b.begins()
	b.t = b.SLAMS - 0.1
	await frames(60)
	for what: String in ["a hole", "the end"]:
		p.hook.has = true
		p.position = b.deep_in(10.5, 2.9, 0.2) if what == "a hole" else b.deep_in(15, 0.5, 0.1)
		if what == "the end":
			await frames(10)
			b.tears()
		var fell := false
		for i in 60 * 12:
			await physics_frame
			fell = fell or p.edge.how == "falls"
			if p.hook.can():
				Input.action_press("use")
				await physics_frame
				Input.action_release("use")
			if fell and p.edge.how == "" and p.flight.how == "" and p.is_on_floor() and p.position.y < b.global_position.y + 0.6:
				break
		check(fell and p.edge.how == "" and absf(p.position.y - b.global_position.y) < 0.6 and not p.hook.has, "%s: the hook brings the player back onto the floor (%s, %s)" % [what, p.edge.how, b.middle() - p.position])
		check(b.is_open() == (what == "a hole") and a.level == b.goal.get_parent() and a.wave == b.goal.number, "%s: and the floor is as the player left the floor" % what)
	a.free()

# The iron coffin on the bridge at the end, with the player inside and without the player.
func coffins() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	for inside: bool in [true, false]:
		var b = await up_to(a, 9911)
		b.begins()
		b.t = b.SLAMS - 0.1
		await frames(60)
		var c = p.Kit.Mech.new()
		c.arena = a
		a.game.add_child(c)
		p.kit.flying.append(c)
		p.position = b.deep_in(9, 0, 0.1)
		c.comes_down(b.deep_in(8, 0, 0))
		c.position = b.deep_in(8, 0, 0)
		c.mood = "open"
		await frames(10)
		if inside:
			c.board()
			await frames(120)
			check(p.suit == c and b.is_on_bridge(p.position), "the player stands on the bridge in the iron coffin")
		else:
			p.position = b.middle() - b.out * 6 + Vector3.UP * 0.05
		b.tears()
		await frames(90)
		if inside:
			check(p.suit == c and absf(p.position.y - b.global_position.y) < 1.5 and not b.is_on_bridge(c.position), "and stands on the floor when the bridge is gone, coffin and all (%s)" % b.seen(p.position))
			c.go_off()
			await frames(200)
		else:
			await frames(120)
			check(not is_instance_valid(c) or c.position.y < b.global_position.y - 1, "an empty coffin falls along")
		clear(a)
	a.free()

func put_dead(a, at: Vector3) -> Node3D:
	var e = a.make_enemy("walker")
	e.position = at
	a.game.add_child(e)
	a.alive += 1
	e.rising = 0.0
	e.position = at
	e.ground = a.floor_y(a.wave)
	a.slay(e)
	e.limp()
	return e

func trouble2() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var b = await up_to(a, 9911)
	b.begins()
	b.t = b.SLAMS - 0.1
	await frames(60 * 4)
	a.kaboom()
	for i in 60 * 40:
		await physics_frame
		if b.torn >= 0:
			break
	check(b.torn >= 0, "the wave of a KABOOM tears the bridge off")
	for i in 60 * 80:
		await physics_frame
		for e in root.get_tree().get_nodes_in_group("enemies") if i % 60 == 0 else []:
			if e.health > 0:
				a.slay(e)
		if a.next:
			break
	check(a.next != null, "and the floor ends")
	a.free()
	a = await new_game()
	p = a.player
	b = await up_to(a, 9911)
	b.begins()
	b.t = b.SLAMS - 0.1
	await frames(60 * 4)
	p.god = false
	p.position = b.deep_in(10, 0, 0.1)
	await frames(5)
	p.health = 1
	p.hurt(50, b.deep_in(14, 0, 1))
	var was: Vector3 = p.position
	for i in 60 * 25:
		await physics_frame
		if a.over or p.last.how == "falls":
			break
	check(p.down or a.over or p.last.how == "falls", "dying on the bridge goes on as anywhere (%s, over %s, moved %.1f m, at %s)" % [p.last.how, a.over, p.position.distance_to(was), b.seen(p.position)])
	b.gives()
	b.flees = b.FLEES - 0.1
	await frames(60)
	check(p.position.is_finite() and p.position.y > b.global_position.y - 2, "and the player isn't lost when the bridge falls")
	a.free()
