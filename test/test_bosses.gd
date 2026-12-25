extends "res://test/test_fps.gd"
# The bosses: who comes when, what they do and what you can do about it. ./test.sh runs each part as a suite of its own:
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_bosses.gd -- ram

const Boss := preload("res://game/boss.gd")

func _initialize() -> void:
	var part: String = OS.get_cmdline_user_args()[0]
	var a: Node3D = await new_game(true)
	a.timer = INF
	clear(a)
	await call(part, a, a.player)
	a.free()
	await finish()

# On a real floor for bosses, with nobody else there.
func on_floor(a, n: int) -> Vector3:
	clear(a)
	a.go_to_floor(n)
	a.timer = INF
	a.to_spawn = 0
	a.boss_due = false
	a.drop_due = false
	await frames(3)
	clear(a)
	return a.cell_center(a.area.get_center().x, a.area.get_center().y) + Vector3.UP * a.floor_y(n)

func you(a, p, at: Vector3, health := 1000) -> void:
	stand_at(a, p, at)
	p.max_health = health
	p.health = health
	p.safe = -1.0
	p.shake = 0.0
	p.fall.how = ""
	p.fall.steady = 0.0

# One that does nothing by itself.
func chief(a, at: Vector3, kind: String):
	var e = dummy(a, at, kind)
	e.max_health = Boss.health(maxi(a.wave, 1))
	e.health = e.max_health
	e.charge = INF
	e.attack = INF
	e.ground = at.y
	e.chief.age = 1.0
	return e

func until(what: Callable, most: float) -> bool:
	for i in int(most * 60):
		if what.call():
			return true
		await physics_frame
	return false

func ram(a, p) -> void:
	# Who comes
	var orders := {}
	for tower in range(1, 30):
		var all: Array = range(5, 5 * (3 * Boss.KINDS.size() + 1), 5).map(func(n: int) -> String: return Boss.who(tower, n))
		var first: Array = all.slice(0, Boss.KINDS.size())
		var second: Array = all.slice(Boss.KINDS.size(), Boss.KINDS.size() * 2)
		var twice := range(1, all.size()).any(func(i: int) -> bool: return all[i] == all[i - 1])
		orders[str(all)] = true
		if all[0] != "boss" or not Boss.KINDS.all(func(k: String) -> bool: return k in first and k in second) or twice and Boss.KINDS.size() > 1:
			check(false, "tower %d has the wrong bosses %s" % [tower, all])
	check(orders.size() >= (4 if Boss.KINDS.size() > 3 else 1), "floor 5 has the one that charges, then every other comes once, in %d different orders" % orders.size())
	check(Boss.health(5) < Boss.health(10) / 2 and Boss.health(20) > Boss.health(15) * 1.4, "how strong it is goes by the floor (%d, %d, %d, %d)" % [Boss.health(5), Boss.health(10), Boss.health(15), Boss.health(20)])

	# How it comes
	var mid: Vector3 = await on_floor(a, 5)
	you(a, p, mid + Vector3(0, 0, 8))
	a.boss_due = true
	a.spawn_enemy()
	var b = a.boss
	check(b.kind == "boss" and b.position.distance_to(p.position) > 6.5 and p.position.distance_to(b.position) < 22, "it comes up near you, but not on top of you (%.1f m)" % b.position.distance_to(p.position))
	var hidden: bool = b.pieces[1].mesh.global_position.y < b.ground
	check(await until(func() -> bool: return b.rising <= 0, 7) and hidden and absf(b.position.y - b.ground) < 0.1, "it breaks out of the roof")
	await frames(60)
	check(a.level.get_children().any(func(n) -> bool: return n is Node3D and n.name.begins_with("@Node3D")), "and leaves a hole")

	# Its phases
	you(a, p, mid + Vector3(0, 0, 9))
	b = chief(a, mid, "boss")
	b.hurt(b.max_health * 5)
	check(b.health == b.max_health * 2 / 3, "no hit goes further than a phase (%d of %d)" % [b.health, b.max_health])
	await frames(3)
	var was: int = b.health
	b.hurt(100)
	check(b.chief.phase == 1 and was - b.health <= 25, "it changes, and hardly feels anything meanwhile (%d of 100)" % (was - b.health))
	await frames(180)
	check(not b.belled and b.pieces[b.STONE].has("gone") and b.act == "walk", "its bell and its stone are gone")
	b.chief.lately = 0.0
	b.hurt(b.max_health * 5)
	await frames(190)
	check(b.chief.phase == 2 and is_instance_valid(b.heart) and b.wild > 0.5, "then its heart lies bare, and it goes on its knuckles")
	var costs := func(at: Vector3) -> int:
		b.chief.lately = 0.0
		var before: int = b.health
		b.wound(0, at, 50)
		b.hurt(50)
		return before - b.health
	var at_heart: int = costs.call(Vector3(0, 0, -0.3))
	var beside: int = costs.call(Vector3(0.45, -0.3, -0.3))
	check(at_heart == 100 and beside == 50, "and hurts twice as much (%d and %d)" % [at_heart, beside])
	b.chief.lately = 0.0
	var steady := 0
	for i in 120: # two seconds of far too much
		was = b.health
		b.health = b.max_health / 4
		b.hurt(b.max_health / 100)
		steady += b.max_health / 4 - b.health
		b.health = was
		await physics_frame
	check(steady > b.max_health / 10 and steady < b.max_health / 2, "what hurts it too fast counts for less (%.0f%% of its health in two seconds, instead of 120)" % (100.0 * steady / b.max_health))

	b.hurt(Boss.FINAL)
	check(b.health <= 0, "what the console does ends it for good")
	await until(func() -> bool: return get_node_count_in_group("bowing") == 0, 9)

	# Its charge. Stay and it runs you over, step aside and it runs on.
	for aside in [false, true]:
		you(a, p, mid + Vector3(0, 0, 7))
		b = chief(a, mid + Vector3(0, 0, -5), "boss")
		b.rotation.y = PI
		b.sees = true
		b.think = 9.0
		await frames(5)
		b.begin("paw")
		check(not await until(func() -> bool: return b.act == "ram", 0.9), "you see it coming")
		await until(func() -> bool: return b.act == "ram" and b.position.distance_to(p.position) < 4.5, 3)
		if aside:
			p.position.x += 3.0
		await frames(50)
		if aside:
			check(p.health == 1000, "one step aside is enough")
		else:
			check(p.health == 1000 - b.RAM.hurts and p.fall.how == "knocked", "it knocks you off your feet (%d health)" % p.health)
	# Through the parapet
	var lane_to: Array = lane(a, " ")
	var off: Vector3 = lane_to[1]
	var edge: Vector3 = lane_to[0] - off
	var gaps: int = Boss.Wreck.list(a).size()
	you(a, p, edge - off * 1.2)
	b = chief(a, edge - off * 8.5, "boss")
	b.rotation.y = atan2(-off.x, -off.z)
	b.begin("paw", 1.0)
	await until(func() -> bool: return b.act == "ram" and b.position.distance_to(p.position) < 4.5, 3)
	p.position += off.cross(Vector3.UP) * 3
	check(await until(func() -> bool: return b.act == "dazed", 2) and b.chief.open > 1.5, "at the parapet it rings its own bell, and feels more (%s, %.1f m from the edge)" % [b.act, (edge - b.position).dot(off)])
	check(Boss.Wreck.list(a).size() > gaps and a.ray(b.position + Vector3.UP * 0.9, b.position + Vector3.UP * 0.9 + off * 4, a.WORLD).is_empty(), "and a piece of the parapet is gone")
	await frames(60)
	check(b.position.y > b.ground - 0.2 and a.is_roof(b.position - off * 0.6), "but it stays up there itself")

	# The ring
	for how in ["stay", "jump", "wall", "dodge"]:
		you(a, p, mid + Vector3(0, 0, 7))
		var wall: StaticBody3D
		if how == "wall":
			wall = StaticBody3D.new()
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = Vector3(3, 4, 0.4)
			wall.add_child(shape)
			wall.position = mid + Vector3(0, 2, 4.5) - a.level.position
			a.level.add_child(wall)
		await frames(3)
		b = chief(a, mid, "boss")
		b.chief.ring(mid, 15.0, 22)
		await until(func() -> bool:
			var rings: Array = a.game.get_children().filter(func(n) -> bool: return n is Boss.Ring)
			return rings.is_empty() or rings[0].far > 5.2, 2)
		if how == "jump":
			Input.action_press("jump")
		elif how == "dodge":
			p.dodged = 0.0
		await frames(4)
		Input.action_release("jump")
		await frames(60)
		check(p.health == (978 if how == "stay" else 1000), "a ring in the floor: %s (%d health)" % [how, p.health])
		if wall:
			wall.free()
	# The stone, and pieces of the roof
	you(a, p, mid + Vector3(0, 0, 2.8))
	b = chief(a, mid, "boss")
	b.rotation.y = PI
	b.begin("swipe")
	await frames(60)
	check(p.health == 1000 - b.SWIPE.hurts, "too near, and you get the stone (%d)" % p.health)
	for moves in [false, true]:
		you(a, p, mid + Vector3(0, 0, 10))
		b = chief(a, mid, "boss")
		b.rotation.y = PI
		b.begin("lob")
		await until(func() -> bool: return get_node_count_in_group("boulders") > 0, 3)
		if moves:
			p.position.x += 4.5
		await frames(110)
		check((p.health == 1000) == moves, "a piece of the roof comes down where you %s (%d)" % ["were" if moves else "are", p.health])
	you(a, p, mid + Vector3(0, 0, 5))
	b = chief(a, mid + Vector3(0, 0, -6), "boss")
	b.rotation.y = PI
	b.begin("leap")
	await frames(100)
	check(p.health < 1000 and b.position.distance_to(mid + Vector3(0, 0, 5)) < 2.5 and absf(b.position.y - b.ground) < 0.1, "it jumps on you (%d health, %.1f m off)" % [p.health, b.position.distance_to(mid + Vector3(0, 0, 5))])

	# Everything you have works on it
	var useless := []
	for id: String in a.Guns.ALL:
		for level in [0, 2]:
			you(a, p, mid + Vector3(0, 0, 3.4 if id == "scythe" else 6.0))
			b = chief(a, mid, "boss")
			b.speed = 0.0
			b.rotation.y = PI
			p.guns.assign([a.Guns.make(id, level)])
			p.equip(0)
			p.drawn = 9.0
			p.cooldown = 0
			await frames(2)
			aim(p, b.position + Vector3.UP * 2.0)
			Input.action_press("shoot")
			await frames(60)
			Input.action_release("shoot")
			await frames(40)
			if b.health == b.max_health and id != "gravity" or b.thrown or b.position.distance_to(mid) > 2:
				useless.append([id, level])
	check(useless.is_empty(), "every gun hurts it, and none throws it %s" % [useless])
	you(a, p, mid + Vector3(0, 0, 14))
	b = chief(a, mid, "boss")
	a.blast(b.position + Vector3.UP, 5, 500)
	check(b.health < b.max_health and b.parts.is_empty(), "a blast hurts it")
	b.frozen = 3.0
	await frames(30)
	b.hurt(1)
	check(b.frozen == 0 and b.health > b.max_health / 2, "frozen, it breaks out")

	# It never gets stuck, and there's nowhere it doesn't get you
	for n: int in [5, 25]:
		mid = await on_floor(a, n)
		you(a, p, mid, 100000)
		b = chief(a, mid + Vector3(4, 0, 4), "boss")
		b.charge = 1.0
		b.attack = 1.0
		b.speed = 2.0
		var open: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] in ".SH")
		var strange := []
		var longest := 0.0
		var since := 0.0
		for round_of in 14:
			var c: Vector2i = open.pick_random()
			p.position = a.cell_center(c.x, c.y) + Vector3.UP * (a.floor_y(n) + 0.02)
			p.velocity = Vector3.ZERO
			b.health = [b.max_health, b.max_health / 2, b.max_health / 4][round_of % 3 if round_of < 9 else 2]
			b.chief.phase = maxi(b.chief.phase, round_of % 3)
			for i in 60 * 6:
				var before: int = p.health
				await physics_frame
				since = 0.0 if p.health < before else since + 1 / 60.0
				longest = maxf(longest, since)
				if a.map.get(a.cell_of(b.position), " ") in "# " and i % 20 == 0 or b.position.y < b.ground - 0.5:
					strange.append(b.position - mid)
		check(strange.is_empty() and longest < 25, "floor %d: it's never in a wall or off the roof, and never leaves you alone for long (%.0f s) %s" % [n, longest, strange.slice(0, 3)])

	# How it ends
	mid = await on_floor(a, 5)
	you(a, p, mid + Vector3(0, 0, 6))
	b = chief(a, mid, "boss")
	a.alive = 1
	a.timer = 0.0
	b.health = 10
	b.chief.phase = 2
	b.hurt(100)
	check(b.health <= 0 and get_node_count_in_group("bowing") == 1 and a.next == null, "dead, it isn't done yet")
	await frames(120)
	check(a.next == null, "and the next floor waits for it")
	var id: int = b.get_instance_id()
	var ground: float = b.ground
	check(await until(func() -> bool: return not instance_from_id(id) or instance_from_id(id).position.y < ground - 3, 9), "it charges once more, over the edge")
	check(await until(func() -> bool: return a.next != null, 8), "and then the next floor comes")
	check(await until(func() -> bool: return not instance_from_id(id), 9), "it falls all the way to the street")
