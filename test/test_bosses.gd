extends "res://test/test_fps.gd"
# The bosses: which boss comes when, what the bosses do and what the player can do about a boss. scripts/test.sh runs each part as a separate suite:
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
	a.carriers.came = true
	await frames(3)
	clear(a)
	return a.cell_center(a.area.get_center().x, a.area.get_center().y) + Vector3.UP * a.floor_y(n)

func you(a, p, at: Vector3, health := 1000) -> void:
	p.last.stops()
	if p.edge.how:
		p.edge.ends()
	stand_at(a, p, at)
	p.down = false
	p.max_health = health
	p.health = health
	p.safe = -1.0
	p.shake = 0.0
	p.fall.how = ""
	p.fall.steady = 0.0

# The tests here want to know what a boss does up here, not what happens when the boss throws the player off (last.gd).
func stays_up(p) -> void:
	if p.edge.how == "hangs" or p.last.how:
		p.last.stops()
		p.edge.ends()

# A boss that does nothing unprompted.
func chief(a, at: Vector3, kind: String):
	var e = dummy(a, at, kind)
	e.max_health = Boss.health(maxi(a.wave, 1))
	e.health = e.max_health
	e.charge = INF
	e.attack = INF
	e.ground = at.y
	e.chief.age = 1.0
	return e

# Shot in the face for as long as the player likes, the boss still has a face (scars.gd). least: how much of the boss's head is left then, eyes: how many eyes the player sees.
func keeps_face(b, least: float, eyes: int, when: String) -> void:
	var head: Dictionary = b.pieces[1]
	for i in 150:
		b.wound(1, Vector3(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4), -0.45) * head.size, [22, 60, 200][i % 3])
		if i % 10 == 0:
			await physics_frame
	await frames(3)
	var seen: int = b.eyes.filter(func(e) -> bool: return e.visible).size()
	check(head.get("left", 1.0) > least and seen == eyes and head.has("sore") and head.sore.count(0) < head.sore.size(), "%s the boss still has a face, after 150 shots at the face (%.0f%% of the boss's head, %d eyes)" % [when, head.get("left", 1.0) * 100, seen])

func until(what: Callable, most: float) -> bool:
	for i in int(most * 60):
		if what.call():
			return true
		await physics_frame
	return false

# The player stays in one place until the boss gets the player there, and then the player moves elsewhere. phases: the phase the boss is in each time.
func gets_you(a, p, b, phases: Array) -> void:
	var mid: Vector3 = p.position
	b.charge = 1.0
	b.attack = 1.0
	var open: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] in ".SH")
	var strange := []
	var longest := 0.0
	for phase: int in phases:
		var c: Vector2i = open.pick_random()
		p.position = a.cell_center(c.x, c.y) + Vector3.UP * (a.floor_y(a.wave) + 0.02)
		p.velocity = Vector3.ZERO
		p.health = p.max_health
		b.health = [b.max_health, b.max_health / 2, b.max_health / 4][phase]
		var takes := 0.0
		while p.health == p.max_health and takes < 60 or takes < 3:
			await physics_frame
			stays_up(p)
			takes += 1 / 60.0
			longest = maxf(longest, takes)
			if b.rising <= 0 and (in_wall(a, b) or not a.is_roof(b.position) and b.act != "leap" or b.position.y < b.ground - 0.5): # the boss may come out of the ground, and jump over a corner of the street
				strange.append([b.act, b.position - mid])
	check(strange.is_empty() and longest < 30, "floor %d: the boss is never in a wall or off the roof, and gets the player everywhere (%.0f s at most) %s" % [a.wave, longest, strange.slice(0, 3)])

func puts_wall(a, at: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(3, 4, 0.4)
	wall.add_child(shape)
	wall.position = at + Vector3.UP * 2 - a.level.position
	a.level.add_child(wall)
	return wall

func in_wall(a, what) -> bool:
	return a.map.get(a.cell_of(what.position)) == "#" and what.position.y < a.floor_y(a.wave) + a.WALL_H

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
	check(Boss.health(5) < Boss.health(10) / 2 and Boss.health(20) > Boss.health(15) * 1.4, "how strong a boss is goes by the floor (%d, %d, %d, %d)" % [Boss.health(5), Boss.health(10), Boss.health(15), Boss.health(20)])

	# How the ram comes
	var mid: Vector3 = await on_floor(a, 5)
	you(a, p, mid + Vector3(0, 0, 8))
	a.boss_due = true
	a.spawn_enemy()
	var b = a.boss
	check(b.kind == "boss" and b.position.distance_to(p.position) > 6.5 and p.position.distance_to(b.position) < 22, "the ram comes up near the player, but not on top of the player (%.1f m)" % b.position.distance_to(p.position))
	var hidden: bool = b.pieces[1].mesh.global_position.y < b.ground
	check(await until(func() -> bool: return b.rising <= 0, 7) and hidden and absf(b.position.y - b.ground) < 0.1, "the ram breaks out of the roof")
	await frames(60)
	check(a.level.get_children().any(func(n) -> bool: return n is Node3D and n.name.begins_with("@Node3D")), "and leaves a hole")

	# The ram's phases
	you(a, p, mid + Vector3(0, 0, 9))
	b = chief(a, mid, "boss")
	b.hurt(b.max_health * 5)
	check(b.health == b.max_health * 2 / 3, "no hit goes further than a phase (%d of %d)" % [b.health, b.max_health])
	await frames(3)
	var was: int = b.health
	b.hurt(100)
	check(b.chief.phase == 1 and was - b.health <= 25, "the ram changes, and hardly feels anything meanwhile (%d of 100)" % (was - b.health))
	await frames(180)
	check(not b.belled and b.pieces[b.STONE].has("gone") and b.act == "walk", "the ram's bell and the ram's stone are gone")
	await keeps_face(b, 0.88, 2, "after the ram's first change")
	b.chief.lately = 0.0
	b.hurt(b.max_health * 5)
	await frames(190)
	check(b.chief.phase == 2 and is_instance_valid(b.heart) and b.wild > 0.5, "then the ram's heart lies bare, and the ram goes on all fours")
	await frames(150)
	check(a.sight.night > 7.5 and a.sight.visible, "and no lamp shines around the ram any more (%.1f m)" % a.sight.night)
	await keeps_face(b, 0.7, 2, "nearly dead, one eye hanging on a nerve,")
	check(b.eyes[1].get_parent() == b.nerve and b.pieces[1].left < 0.9, "and part of the ram's head is gone")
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
	check(steady > b.max_health / 10 and steady < b.max_health * 0.65, "what hurts the ram too fast counts for less (%.0f%% of the ram's health in two seconds, instead of 120)" % (100.0 * steady / b.max_health))

	b.hurt(Boss.FINAL)
	check(b.health <= 0, "what the console does ends the ram for good")
	await until(func() -> bool: return get_node_count_in_group("bowing") == 0, 9)
	check(not is_instance_valid(b) or b.pieces[1].has("gone"), "and then the ram's head bursts")

	# The ram's charge. The ram runs over a player who stays, and runs past a player who steps aside.
	for aside in [false, true]:
		you(a, p, mid + Vector3(0, 0, 7))
		b = chief(a, mid + Vector3(0, 0, -5), "boss")
		b.rotation.y = PI
		b.sees = true
		b.think = 9.0
		await frames(5)
		b.begin("paw")
		check(not await until(func() -> bool: return b.act == "ram", 0.9), "the player sees the charge coming")
		await until(func() -> bool: return b.act == "ram" and b.position.distance_to(p.position) < 4.5, 3)
		if aside:
			p.position.x += 3.0
		await frames(50)
		if aside:
			check(p.health == 1000, "one step aside is enough")
		else:
			check(p.health == 1000 - b.RAM.hurts and p.fall.how == "knocked", "the ram knocks the player down (%d health)" % p.health)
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
	check(await until(func() -> bool: return b.act == "dazed", 2) and b.chief.open > 1.5, "at the parapet the ram rings the ram's bell, and feels more (%s, %.1f m from the edge)" % [b.act, (edge - b.position).dot(off)])
	check(Boss.Wreck.list(a).size() > gaps and a.ray(b.position + Vector3.UP * 0.9, b.position + Vector3.UP * 0.9 + off * 4, a.WORLD).is_empty(), "and a piece of the parapet is gone")
	await frames(60)
	check(b.position.y > b.ground - 0.2 and a.is_roof(b.position - off * 0.6), "but the ram stays up there")

	# The ring
	for how in ["stay", "jump", "wall", "dodge"]:
		you(a, p, mid + Vector3(0, 0, 7))
		var wall: StaticBody3D
		if how == "wall":
			wall = puts_wall(a, mid + Vector3(0, 0, 4.5))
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
	check(p.health < 1000 and b.position.distance_to(mid + Vector3(0, 0, 5)) < 2.5 and absf(b.position.y - b.ground) < 0.1, "the ram jumps on the player (%d health, %.1f m off)" % [p.health, b.position.distance_to(mid + Vector3(0, 0, 5))])

	# Everything the player has works on the ram
	var useless := []
	for id: String in a.Guns.ALL:
		for level in [0, 2]:
			you(a, p, mid + Vector3(0, 0, 3.4 if id == "scythe" else 6.0))
			b = chief(a, mid, "boss")
			b.speed = 0.0
			b.rotation.y = PI
			p.guns.assign([a.Guns.make(id, level)])
			p.loadout.equip(0)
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
	check(useless.is_empty(), "every gun hurts the ram, and none throws the ram %s" % [useless])
	you(a, p, mid + Vector3(0, 0, 14))
	b = chief(a, mid, "boss")
	a.blast(b.position + Vector3.UP, 5, 500)
	check(b.health < b.max_health and b.parts.is_empty(), "a blast hurts the ram")
	b.frozen = 3.0
	await frames(30)
	b.hurt(1)
	check(b.frozen == 0 and b.health > b.max_health / 2, "frozen, the ram breaks out")

	# The ram jumps over a wall, but never through a wall, and what the ram throws doesn't either
	for of: Array in [["leap", 6.0, 0.0], ["leap", 6.0, 4.0], ["lob", 8.0, 0.0], ["lob", 8.0, 4.0], ["lob", 8.0, 6.0]]:
		you(a, p, mid + Vector3(0, 0, of[1]))
		b = chief(a, mid + Vector3(0, 0, -6), "boss")
		b.rotation.y = PI
		var cells: Array = range(-3, 4).map(func(k: int) -> Vector2i: return a.cell_of(mid + Vector3(k * a.CELL, 0, of[2])))
		var were: Array = cells.map(func(c: Vector2i) -> String: return a.map[c])
		for c: Vector2i in cells:
			a.map[c] = "#"
		b.begin(of[0])
		var inside := 0
		for i in 100 if of[0] == "leap" else 160:
			await physics_frame
			inside += int(in_wall(a, b)) + get_nodes_in_group("boulders").filter(func(r) -> bool: return in_wall(a, r)).size()
		for k in cells.size():
			a.map[cells[k]] = were[k]
		var near: bool = of[1] - of[2] < 3 # the player is safe right behind the wall
		var gets: bool = b.position.distance_to(p.position) < 2.5 if of[0] == "leap" else p.health < 1000
		check(inside == 0 and gets != near, "%s with a wall %.0f m in front of the player: %s, and the ram is never in the wall (%d steps)" % [of[0], of[1] - of[2], "gets you" if gets else "doesn't get you", inside])
	# The player has been out of the ram's sight for too long, so the ram goes under and comes up near the player. But first the ram finishes the jump
	you(a, p, mid + Vector3(0, 0, 6))
	b = chief(a, mid + Vector3(0, 0, -6), "boss")
	b.rotation.y = PI
	var hides: StaticBody3D = puts_wall(a, mid)
	b.begin("leap")
	await frames(60)
	p.position = mid + Vector3(0, 0, -6)
	b.sees = false
	b.think = 1.0
	b.unseen = b.LOST + 1
	b.nearest_way = 0 # and the ram hasn't come any nearer in all that time
	check(await until(func() -> bool: return b.rising > 0, 3) and b.act == "walk", "the ram lands before the ram goes under (%s)" % b.act)
	await until(func() -> bool: return b.rising <= 0, 6)
	var came_up: Vector3 = b.position
	await frames(30)
	check(b.position.distance_to(came_up) < 2.0, "and stays where the ram comes up (%.1f m)" % b.position.distance_to(came_up))
	hides.free()

	# The ram never gets stuck, and there's nowhere the ram doesn't get the player
	for n: int in [5, 25]:
		mid = await on_floor(a, n)
		you(a, p, mid, 100000)
		b = chief(a, mid + Vector3(4, 0, 4), "boss")
		b.speed = 2.0
		await gets_you(a, p, b, [0, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2])

	# How the ram ends
	mid = await on_floor(a, 5)
	you(a, p, mid + Vector3(0, 0, 6))
	b = chief(a, mid, "boss")
	a.alive = 1
	a.timer = 0.0
	b.health = 10
	b.chief.phase = 2
	b.hurt(100)
	check(b.health <= 0 and get_node_count_in_group("bowing") == 1 and a.next == null, "dead, the ram isn't done yet")
	await frames(120)
	check(a.next == null, "and the next floor waits for the ram")
	var id: int = b.get_instance_id()
	var ground: float = b.ground
	check(await until(func() -> bool: return not instance_from_id(id) or instance_from_id(id).position.y < ground - 3, 9), "the ram charges once more, over the edge")
	check(await until(func() -> bool: return a.next != null, 8), "and then the next floor comes")
	check(await until(func() -> bool: return not instance_from_id(id), 9), "the ram falls all the way to the street")

# --- The one with four arms ---

# The hurler throws zombies, and does nothing else.
func thrower(a):
	var h = dummy(a, Vector3(18, 0, 12), "hurler")
	h.idle = INF
	return h

func hurler(a, p) -> void:
	for moves in [false, true]:
		stand_at(a, p, Vector3(18, 0, 3))
		var h = thrower(a)
		var w = dummy(a, Vector3(20.5, 0, 12))
		h.speed = 1.6
		h.charge = 0.0
		var waited := 0
		while h.hoisting < 0 and waited < 300:
			waited += 1
			await physics_frame
		check(h.burden.size() == 2 and h.burden[0].who == w, "the hurler goes for the nearest zombie, and gets another zombie (%.1f s)" % (waited / 60.0))
		while h.hoisting >= 0 and h.hoisting < h.THROW - 0.1:
			await physics_frame
		check(w.parts.size() > 0 and w.parts[0].position.y > 2.3, "and lifts the zombies over the hurler's head (%.1f m)" % (w.parts[0].position.y if w.parts else 0.0))
		var worst := 100
		var thrown := 0
		for i in 130:
			await physics_frame
			var gone: int = h.burden.filter(func(l): return l.has("gone")).size()
			if gone > thrown and moves: # out of the way of each thrown zombie
				p.position.x += 3
			thrown = maxi(thrown, gone)
			worst = mini(worst, p.health)
		check(thrown == 2 and (worst == 100 if moves else worst < 80), "you can get out of the way of both" if moves else "and the zombies hit a player who stays (%d health)" % worst)
		await frames(120)
		check(not is_instance_valid(w) or w.health > 0 and w.parts.is_empty() and w.is_in_group("enemies"), "the thrown one gets up again, or has gone over the edge")
	stand_at(a, p, Vector3(18, 0, 3))
	var h = thrower(a)
	var living: int = a.alive
	h.charge = 0.0
	while h.hoisting < 0.3:
		await physics_frame
	check(a.alive == living + 2 and h.burden[0].who.points == 20, "with nobody near, the hurler pulls two zombies out of the floor")
	for l in h.burden.duplicate():
		check(h.hoisting >= 0, "the hurler goes on with the zombies that are left")
		l.who.hurt(100000)
		await frames(3)
	check(h.hoisting < 0 and h.reeling > 0 and h.charge > 3, "shoot all of the held zombies, and the hurler staggers")
	clear(a)
	h = thrower(a)
	for k in 6:
		dummy(a, Vector3(15.5 + k, 0, 11 + k % 2 * 2))
	h.charge = 0.0
	while h.hoisting < 0.5:
		await physics_frame
	var arms: Array = h.burden.map(func(l): return l.arm)
	check(arms.size() == 4 and h.ARMS.all(func(i): return i in arms) and h.burden.all(func(l): return l.who.held > 0), "with a crowd around, there's a zombie in each of the hurler's four hands %s" % [arms])
	var held: Array = h.burden.map(func(l): return l.who)
	h.sever(11, Vector3.UP) # shot off, with the zombie the arm held
	h.lose(11)
	await frames(3)
	check(h.burden.size() == 3 and h.free_arms().is_empty() and h.pieces[13].has("gone") and not h.crawling, "an arm of the second pair comes off, and drops the zombie the arm held")
	h.chief.sure = true
	h.hurt(h.health)
	await frames(3)
	check(held.all(func(e): return e.held <= 0), "and the dying hurler lets go of all the zombies")
	check(await until(func() -> bool: return get_node_count_in_group("bowing") == 0, 6) and [3, 5, 11, 12].all(func(i): return h.pieces[i].has("gone")), "the hurler comes apart along the seams")
	clear(a)
	h = thrower(a)
	for i in h.ARMS:
		check(h.can_throw(), "the hurler throws with whatever arms the hurler has left")
		h.sever(i, Vector3.UP)
		h.lose(i)
	h.charge = 0.0
	await frames(90)
	check(not h.can_throw() and h.hoisting < 0, "without any arms the hurler can't throw")
	await hooked(a, p)

func hooked(a, p) -> void:
	# A hook on a chain
	for how in ["stay", "aside", "shoot", "dodge"]:
		you(a, p, Vector3(18, 0, 3))
		var h = chief(a, Vector3(18, 0, 14), "hurler")
		h.idle = INF
		h.rotation.y = 0
		await frames(3)
		h.begin("hook")
		await until(func() -> bool: return is_instance_valid(h.hook) and h.hook.mood == "flies", 3)
		check(h.t > 0.9, "you see the hook coming (%.1f s)" % h.t)
		if how == "aside":
			p.position.x += 2.5
		elif how != "stay":
			await until(func() -> bool: return is_instance_valid(h.hook) and h.hook.mood == "has", 2)
			await frames(12)
			if how == "shoot":
				h.hurt(h.max_health / 30)
			else:
				p.dodged = 0.0
		var nearest_to := 99.0
		for i in 110:
			await physics_frame
			nearest_to = minf(nearest_to, p.position.distance_to(h.position))
		var ok: bool = {stay = p.health == 1000 - 8 - 30 and nearest_to < 3.5, aside = p.health == 1000, shoot = p.health == 992 and nearest_to > 5, dodge = p.health == 992 and nearest_to > 5}[how]
		check(ok and p.dragged == Vector3.ZERO, "%s: %d health, %.1f m from the hurler" % [how, p.health, nearest_to])
		check(await until(func() -> bool: return not is_instance_valid(h.hook) and h.act == "walk", 3), "and the hurler takes the hook back")
	var mid := Vector3(18, 0, 8)
	var b
	# Beating the floor with a zombie
	you(a, p, mid + Vector3(0, 0, 6))
	b = chief(a, mid, "hurler")
	b.idle = INF
	b.rotation.y = PI
	var living: int = a.alive
	b.begin("club")
	await frames(150)
	check(p.health == 978 and a.alive == living and b.act == "walk", "the hurler beats the floor with a zombie (%d health)" % p.health)
	# The hurler's phases
	you(a, p, mid + Vector3(0, 0, 9))
	b = chief(a, mid, "hurler")
	b.idle = INF
	await keeps_face(b, 0.97, 2, "at first")
	check(b.sack.visible and b.linen.sore.count(0) < b.linen.sore.size() - 10, "the hurler's sack stays on, and soaks up the shots")
	b.hurt(b.max_health * 5)
	await frames(180)
	check(b.chief.phase == 1 and not is_instance_valid(b.sack) and b.can_throw(), "at two thirds the sack comes off")
	b.chief.lately = 0.0
	b.hurt(b.max_health * 5)
	await frames(190)
	check(b.chief.phase == 2 and b.wild > 0.5 and not b.can_throw() and b.guts.size() == 12, "at one third the hurler goes on all six and throws no zombies any more")
	var feet := []
	b.idle = INF
	b.speed = 2.4
	for i in 60:
		p.position = b.position - b.basis.z * 6
		await physics_frame
		for k in 2:
			if not b.aloft[4 + k] and b.lower_of(11 + k) == 13 + k:
				feet.append((b.pieces[13 + k].node.global_transform * Vector3(0, -b.HAND, 0)).distance_to(b.spots[4 + k]))
	feet.sort()
	check(feet[feet.size() / 2] < 0.6, "all six on the floor (%.2f m off)" % feet[feet.size() / 2])
	await keeps_face(b, 0.7, 1, "nearly dead")
	for far in [2.0, 9.0]:
		you(a, p, mid + Vector3(0, 0, far))
		b = chief(a, mid, "hurler")
		b.idle = INF
		b.health = b.max_health / 4
		b.chief.age = 0.0
		await frames(5)
		b.begin("mill" if far < 5 else "leap")
		await frames(130)
		check(p.health < 1000, "%s (%d health)" % ["the hurler spins with all arms out" if far < 5 else "and the hurler jumps on the player", p.health])
	# How the hurler comes: a zombie goes down, and the hurler comes up
	mid = await on_floor(a, 10)
	you(a, p, mid + Vector3(0, 0, 9))
	b = a.make_enemy("hurler")
	b.position = mid
	a.game.add_child(b)
	a.alive = 2
	await frames(10)
	var bait = b.bait
	check(is_instance_valid(bait) and bait.health > 0, "a zombie stands where the hurler is going to come up")
	check(await until(func() -> bool: return b.rising <= 0, 7) and a.alive == 2 and absf(b.position.y - b.ground) < 0.1, "the zombie is gone, and the hurler is there (%d alive)" % a.alive)
	# Never stuck
	mid = await on_floor(a, 20)
	you(a, p, mid, 100000)
	b = chief(a, mid + Vector3(4, 0, 4), "hurler")
	b.idle = 1.0
	b.speed = 2.5
	await gets_you(a, p, b, [0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 2, 2, 2, 2])

# --- The one that climbs the tower ---

# On a floor for bosses, where the climber hangs already, and the player this far in and to the climber's right.
func hangs(a, p, deep := 7.0, aside := 0.0):
	you(a, p, Vector3(0, a.level.position.y, 0))
	var b = a.make_enemy("climber")
	b.position = Vector3(0, a.level.position.y, 0)
	a.game.add_child(b)
	a.alive += 1
	for place in b.perches: # somewhere without walls
		b.perch = place
		if range(-9, 10).all(func(x: int) -> bool: return range(1, 12).all(func(z: int) -> bool: return a.map.get(a.cell_of(b.spot(z, x, 0)), " ") in ".cSHP")):
			break
	b.hide_below()
	b.hold_body(0.0)
	for k in 2:
		b.hold_on(k)
		b.hands[k].at = b.hands[k].to
	b.trunk_at = b.trunk_to
	b.head_at = b.head_to
	b.begin("hangs")
	b.rest = INF
	b.here_for = -INF
	b.chief.age = 1.0
	p.position = b.spot(deep, aside, 0.02)
	p.velocity = Vector3.ZERO
	await frames(20)
	return b

func climber(a, p) -> void:
	for n: int in [5, 15, 35]:
		for tower in [1, 2, 3]:
			a.tower_seed = tower
			await on_floor(a, n)
			var hanging_boss = await hangs(a, p)
			check(hanging_boss.perches.size() > 8 and hanging_boss.perches.all(func(at: Array) -> bool: return a.is_roof(at[0] - at[1]) and not a.is_roof(at[0] + at[1] * 3)), "tower %d, floor %d: the climber can hang in %d places" % [tower, n, hanging_boss.perches.size()])
	a.tower_seed = 1
	await on_floor(a, 15)
	# How the climber comes
	a.boss_due = true
	a.wave = 15
	you(a, p, a.cell_center(a.area.get_center().x, a.area.get_center().y) + Vector3.UP * a.floor_y(15))
	var b = a.make_enemy("climber")
	b.position = p.position
	a.game.add_child(b)
	a.alive = 2
	a.boss_due = false
	check(b.head_at.y < b.ground - 5 and b.rising > 0, "the climber starts out of sight, far down the wall")
	check(await until(func() -> bool: return b.act == "hangs", 10) and b.head_at.y > b.ground + 1 and b.hands.all(func(h) -> bool: return h.at.y > b.ground + 1), "and then the climber's hands and head come over the edge (head at %.1f m)" % (b.head_at.y - b.ground))
	var wrists := []
	for k in 2:
		var fore: Transform3D = b.pieces[b.FORE + k].node.global_transform
		wrists.append((fore * Vector3(0, 0, -1.3)).distance_to(b.hands[k].at + b.pieces[b.PALM + k].node.global_basis.z.normalized() * 1.2))
	check(wrists.max() < 0.4, "the climber's arms reach the climber's hands %s" % [wrists])

	# What the climber does, and what the player can do about the climber
	for what in ["slap", "sweep", "grab"]:
		for moves in [false, true]:
			b = await hangs(a, p)
			b.k_now = 1
			b.begin(what)
			var before: int = p.health
			var warned := 0.0
			for i in 60 * 5:
				await physics_frame
				warned += 1 / 60.0
				if moves:
					match what:
						"slap":
							if b.t > 0.85 and b.t < 0.9:
								p.position += b.right() * 3.5
						"sweep":
							if b.t > 0.75 and absf(b.aside_of(b.hands[1].at) - b.aside_of(p.position)) < 3.6 and p.is_on_floor():
								p.velocity.y = p.JUMP
						"grab":
							if b.t > b.GRAB.follows and b.t < b.GRAB.follows + 0.1:
								p.dodged = 0.0
				if p.health < before or b.has_you or b.act == "hangs":
					break
			if moves:
				check(p.health == before and not b.has_you, "%s: the player can get out of the climber's way" % what)
			else:
				check((p.health < before or b.has_you) and warned > 0.9, "%s: the climber gets a player who just stands there, after %.1f s" % [what, warned])
	# In the climber's fist
	for fights in [false, true]:
		b = await hangs(a, p)
		b.k_now = 0
		b.begin("grab")
		await until(func() -> bool: return b.has_you, 3)
		await frames(80)
		check(p.position.y > b.ground + 1.8 and p.position.distance_to(b.head_at) < 7, "the climber holds the player up to the climber's face (%.1f m up, %.1f m from the face)" % [p.position.y - b.ground, p.position.distance_to(b.head_at)])
		if fights:
			b.hurt(int(b.max_health * 0.03))
			await frames(3)
			check(not b.has_you and p.dragged == Vector3.ZERO and p.health == 1000, "hurt the climber, and the climber drops the player")
		else:
			await until(func() -> bool: return not b.has_you, 4)
			check(p.health == 1000 - b.GRAB.bites and p.dragged == Vector3.ZERO, "or the climber bites (%d)" % p.health)
		await frames(90)
		check(absf(p.position.y - b.ground) < 0.2 and a.is_roof(p.position), "and you're back on the roof")
	# From out there the climber throws
	b = await hangs(a, p, 7.0)
	b.begin("toss")
	var gaps: int = Boss.Wreck.list(a).size()
	check(await until(func() -> bool: return get_node_count_in_group("boulders") >= 2, 3) and Boss.Wreck.list(a).size() > gaps, "the climber tears a piece out of the parapet and throws the piece")
	await frames(100)
	check(p.health < 1000, "at you (%d)" % p.health)
	b = await hangs(a, p, 7.0)
	var living: int = a.alive
	b.begin("feed")
	await frames(200)
	var fed: Array = get_nodes_in_group("enemies").filter(func(e) -> bool: return e != b)
	check(a.alive == living + 2 and fed.size() == 2 and fed.all(func(e) -> bool: return e.health > 0 and a.is_roof(e.position) and e.position.y > b.ground - 1), "the climber puts zombies on the roof by the handful")

	# The climber's hands
	b = await hangs(a, p)
	var shot := func(part: int, much: float) -> void:
		b.chief.lately = 0.0
		b.wound(part, Vector3.ZERO, 20)
		b.hurt(int(b.max_health * much))
	shot.call(b.PALM + 1, 0.05)
	check(b.act == "hangs", "a hand takes a while")
	shot.call(b.PALM + 1, 0.05)
	await frames(2)
	check(b.act == "dangles" and b.k_now == 1, "until the hand lets go")
	await frames(50)
	check(b.head_at.y < b.ground + 2.2 and b.hands[1].at.y < b.ground + 1, "then the whole climber hangs from the other hand")
	check(await until(func() -> bool: return b.act == "hangs", 8) and b.hands[1].at.y > b.ground + 0.5, "if the player doesn't get that hand too, the climber takes hold again")
	var was: int = b.health
	for k in 2:
		shot.call(b.PALM + k, 0.1)
		await frames(3)
	check(b.act == "falls", "both hands at once, and the climber falls")
	check(await until(func() -> bool: return b.chief.phase == 1, 6) and b.health <= b.max_health * 2 / 3 and was - b.health > b.max_health / 5, "which costs the climber a third (%d of %d left)" % [b.health, b.max_health])
	check(await until(func() -> bool: return b.act == "hangs", 9) and b.chief.phase == 1, "and the climber climbs back up, still in the second phase")
	b.rest = INF
	b.here_for = -INF
	check(b.pieces.slice(b.DIGITS).filter(func(digit) -> bool: return digit.has("gone")).size() >= 6 and not b.eyes[1].visible, "with fingers missing, and an eye")
	await keeps_face(b, 0.8, 1, "after the climber's first fall")
	# Without shots at the hands the same happens
	b.chief.lately = 0.0
	b.hurt(b.max_health * 5)
	await frames(3)
	check(b.act == "falls" and b.chief.phase == 2, "hurt the climber badly enough and the climber falls as well (%s, phase %d, %d of %d)" % [b.act, b.chief.phase, b.health, b.max_health])
	check(await until(func() -> bool: return b.act == "hangs", 12), "and comes again")
	b.rest = INF
	b.here_for = -INF
	a.alive = 1
	a.timer = 0.0
	for k in 2:
		shot.call(b.PALM + k, 0.1)
		await frames(3)
	var id: int = b.get_instance_id()
	check(await until(func() -> bool: return not instance_from_id(id) or instance_from_id(id).health <= 0, 8), "the third time nothing catches the climber")
	check(await until(func() -> bool: return a.next != null, 9), "and the next floor comes")
	check(await until(func() -> bool: return not instance_from_id(id), 9), "the climber falls all the way to the street")

	await lightning_from(a, p)

	# Everything the player has works on the climber
	await on_floor(a, 15)
	var useless := []
	for id_of: String in a.Guns.ALL:
		for level in [0, 2]:
			b = await hangs(a, p, 3.0 if id_of == "scythe" else 6.0, 3.5 if id_of == "scythe" else 0.0)
			p.guns.assign([a.Guns.make(id_of, level)])
			p.loadout.equip(0)
			p.drawn = 9.0
			p.cooldown = 0
			await frames(2)
			aim(p, b.head_at if id_of != "scythe" else b.hands[1].at)
			Input.action_press("shoot")
			await frames(60)
			Input.action_release("shoot")
			await frames(40)
			if b.health == b.max_health and id_of != "gravity" or id_of == "gravity" and b.hands[0].worn == 0:
				useless.append([id_of, level])
	check(useless.is_empty(), "every gun does something to the climber %s" % [useless])
	b = await hangs(a, p, 3.0, 3.5)
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	aim(p, b.hands[1].at)
	p.blows.blow_lands()
	check(b.health < b.max_health and b.hands[1].worn > 0, "so does the butt of one")
	was = b.health
	a.blast(b.hands[0].at, 3, 300)
	check(b.health < was and b.hands[0].worn > 0, "and a blast at the climber's hand")
	check(b.nearest_to(p.position).distance_to(p.position) < 3 and a.near(b.head_at + Vector3.DOWN, 2.5).has(b), "a search for the climber finds the nearest part")
	b.swept(Vector3.FORWARD)
	check(b.health < b.max_health * 0.7 and b.health > 0, "a KABOOM costs the climber a third")

	# The climber gets the player everywhere, and never stays away
	for n: int in [15, 40]:
		await on_floor(a, n)
		b = await hangs(a, p)
		b.rest = 0.5
		b.here_for = 0
		p.max_health = 100000
		p.health = 100000
		var open: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] in ".SH")
		var longest := 0.0
		var since := 0.0
		var acts := {}
		for round_of in 14:
			var c: Vector2i = open.pick_random()
			p.position = a.cell_center(c.x, c.y) + Vector3.UP * (a.floor_y(n) + 0.02)
			p.velocity = Vector3.ZERO
			var due: bool = round_of in [5, 10]
			for i in 60 * 6:
				if due and b.act not in ["travels", "falls"]: # out of sight nothing hurts the climber much, and nothing makes the climber fall
					due = false
					b.chief.lately = 0.0
					b.hurt(b.max_health)
				var before: int = p.health
				await physics_frame
				stays_up(p)
				acts[b.act] = true
				since = 0.0 if p.health < before else since + 1 / 60.0
				longest = maxf(longest, since)
		check(longest < 42 and acts.size() >= 6 and acts.has("falls") and a.is_roof(p.position), "floor %d: the climber never leaves the player alone for long (%.0f s, %s)" % [n, longest, acts.keys()])
	b.hurt(Boss.FINAL)
	check(b.health <= 0 and b.act == "dies", "and the console can end the climber")
	await frames(400)

# A climber who hangs there with the antenna in the head, and does nothing unprompted.
func with_antenna(a, p, deep := 7.0, aside := 0.0):
	var b = await hangs(a, p, deep, aside)
	b.chief.age = 0.0 # without the fall
	b.health = int(b.max_health * 0.45)
	await frames(3)
	b.act = "hangs"
	return b

# Lightning out of the antenna (antenna.gd).
func lightning_from(a, p) -> void:
	await on_floor(a, 15)
	var b = await hangs(a, p)
	check(not b.antenna.works() and not b.wants_storm(), "the climber comes without an antenna, and without lightning")
	b = await with_antenna(a, p)
	check(b.antenna.works() and b.antenna.solid.collision_layer != 0 and b.wants_storm(), "below half of the health the climber wants lightning")
	b.last_act = "storm"
	check(not range(40).any(func(_k: int) -> bool: return b.wants_storm()), "but never twice in a row")
	b.last_act = ""
	p.fall.knocked(Vector3.BACK)
	check(b.chief.helpless() and not b.wants_storm(), "and not while the player lies on the floor")
	# The marks are fair wherever the player stands
	var spots: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] in ".SH")
	var few := []
	var shut := []
	p.fall.how = ""
	for tries in 60:
		var c: Vector2i = spots.pick_random()
		p.position = a.cell_center(c.x, c.y) + Vector3(randf_range(-0.6, 0.6), a.floor_y(15) + 0.02, randf_range(-0.6, 0.6))
		var all: Array = b.antenna.plan(7)
		if all.size() < 4:
			few.append([c, all.size()])
		if all and not range(32).any(func(k: int) -> bool: # a place in 0.6 seconds' walk that no lightning reaches, with nothing in between
				var to: Vector3 = p.position + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 32) * 2.2
				return a.is_roof(to) and a.ray(p.position + Vector3.UP * 0.6, to + Vector3.UP * 0.6, a.WORLD).is_empty() and all.all(func(at: Vector3) -> bool: return Vector2(at.x - to.x, at.z - to.z).length() > b.Antenna.WIDE + 0.4)):
			shut.append([c, all])
	check(few.size() < 12, "nearly everywhere on the floor there is room for the marks %s" % [few.slice(0, 6)])
	check(shut.is_empty(), "and always a way out of the marks %s" % [shut.slice(0, 2)])
	# What the lightning does
	for moves in [false, true]:
		b = await with_antenna(a, p, 7.0, 1.0)
		var in_mark = null
		b.begin("storm")
		check(await until(func() -> bool: return is_instance_valid(b.antenna.marks) and b.antenna.marks.at.size() >= 5, 2), "marks light up on the floor (%d)" % (b.antenna.marks.at.size() if is_instance_valid(b.antenna.marks) else 0))
		var all: Array = b.antenna.marks.at.duplicate()
		check(all[0].distance_to(p.position) < 1.0 and all.all(func(at: Vector3) -> bool: return at.distance_to(p.position) < 5.0), "the first where the player stands, and the rest around the player")
		if moves:
			in_mark = dummy(a, all[2])
			for k in 64:
				var to: Vector3 = p.position + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 64) * 2.2
				if all.all(func(at: Vector3) -> bool: return Vector2(at.x - to.x, at.z - to.z).length() > b.Antenna.WIDE + 0.4):
					p.position = to
					break
		var steps := 0
		while b.antenna.loaded and steps < 200:
			steps += 1
			await physics_frame
		await frames(2)
		check(steps > 55 and steps < 80, "the player has about a second (%.2f s)" % (steps / 60.0))
		check(b.antenna.rounds == 1 and not is_instance_valid(b.antenna.marks), "then the lightning strikes all marks at once")
		if moves:
			check(p.health == 1000, "a player who walked out of the marks feels nothing")
			check(in_mark.volts != null and in_mark.volts.is_in(), "and an enemy in a mark is shocked")
		else:
			check(p.health == 1000 - b.Antenna.HURTS and a.shock.tingles > 0, "a player who stays gets hurt (%d)" % p.health)
		check(await until(func() -> bool: return b.act == "hangs", 3), "and the climber goes on")
	b.rest = INF # or the climber draws the next lightning before the current of this lightning is gone
	check(await until(func() -> bool: return a.shock.fields.is_empty() and a.shock.arcs <= 0 and not a.shock.visible, 9), "and then nothing of the current is left")
	# Under steel the lightning comes out of the steel
	b = await with_antenna(a, p)
	var low: Vector3 = p.position + Vector3.UP * 0.02
	check(b.antenna.way_to(low)[0][1] == b.antenna.way_to(low)[1][0], "in the open the lightning comes down in one piece")
	a.box(a.level, low - a.level.position + Vector3.UP * 3.0, Vector3(3, 0.2, 3), a.slate, a.GRATE)
	await frames(2)
	var legs: Array = b.antenna.way_to(low)
	check(legs[0][1].y > low.y + 3.1 and legs[1][0].y < low.y + 3.0, "under a walkway the lightning goes into the steel and comes out below %s" % [legs])
	a.level.get_node("solid%d" % a.GRATE).queue_free()
	# Whatever takes the climber's hand off the edge ends the lightning
	b = await with_antenna(a, p)
	b.begin("storm")
	await until(func() -> bool: return is_instance_valid(b.antenna.marks), 2)
	b.lets_go(1)
	await frames(100)
	check(p.health == 1000 and not b.antenna.loaded and b.antenna.rounds == 0 and not is_instance_valid(b.antenna.marks), "a climber who loses hold loses the lightning, too")
	# Shooting the antenna off
	b = await with_antenna(a, p)
	var middle: Vector3 = b.antenna.global_transform * Vector3(0, 0.6, 0)
	var from: Vector3 = p.camera.global_position
	var met: Dictionary = b.struck(from, (middle - from).normalized())
	check(met.get("piece") == b.ANTENNA, "the player can hit the antenna %s" % [met])
	var hits := func(much: float) -> void:
		b.chief.lately = 0.0
		b.wound(b.ANTENNA, Vector3.UP * 0.5, 20)
		b.hurt(int(b.max_health * much))
	var had: int = b.health
	hits.call(0.06)
	check(b.antenna.stage == 1 and had - b.health < b.max_health * 0.02, "the antenna bends, and the climber feels only some of the shot (%d of %d)" % [had - b.health, b.max_health])
	for k in 8:
		hits.call(0.03)
		await frames(2)
	check(b.antenna.stage == 2 and b.antenna.works(), "however much the player shoots, the antenna lasts for %d rounds" % b.Antenna.ROUNDS)
	b.antenna.rounds = b.Antenna.ROUNDS
	hits.call(0.05)
	await frames(3)
	check(b.antenna.stage == 3 and not b.wants_storm() and b.act == "reels" and b.chief.open > 1, "then the antenna comes off, and the climber reels (%s)" % b.act)
	check(await until(func() -> bool: return b.act == "hangs", 4) and b.chief.open == 1.0 and not b.antenna.works(), "and there is no more lightning")
	check(b.struck(from, (middle - from).normalized()).get("piece") != b.ANTENNA, "shots go through where the antenna was")

# --- The wheel ---

# In the air over a roof without walls, where you stand in the middle.
func floats(a, p, act: String, from := Vector3(0, 8, -20)):
	var mid: Vector3 = a.cell_center(a.area.get_center().x, a.area.get_center().y) + Vector3.UP * a.level.position.y
	you(a, p, mid)
	var b = a.make_enemy("wheel")
	b.position = mid
	a.game.add_child(b)
	a.alive += 1
	b.at = mid + from
	b.bearing = atan2(from.x, from.z)
	b.goal = b.at
	b.way = -(from * Vector3(1, 0, 1)).normalized()
	b.chief.age = 1.0
	b.begin(act)
	b.rest = INF
	p.position = mid + Vector3.UP * 0.02
	await frames(2)
	return b

func bare_floor(a, n: int) -> void:
	await on_floor(a, n)
	for c: Vector2i in a.map:
		if a.map[c] in "#c":
			a.map[c] = "."
	for shape: CollisionShape3D in a.level.get_node("solid1").get_children():
		if shape.position.y > 0.5 and shape.shape.size.y > 1.0 and shape.shape.size.y != a.PARAPET_H + a.SLAB_H:
			shape.disabled = true
	await frames(3)

func wheel(a, p) -> void:
	await bare_floor(a, 20)
	# How the wheel comes
	var b = await floats(a, p, "comes")
	check(b.rising > 0 or b.at.distance_to(p.position) > 30, "at first the wheel is far away")
	check(await until(func() -> bool: return b.act == "circles", 9) and b.lids < 1.01, "then the wheel comes up over the edge, and goes round the tower")
	var out := 0
	b.rest = INF
	await frames(60)
	for i in 60 * 8:
		await physics_frame
		out += int(a.is_roof(b.at))
	check(out < 60 and b.at.y > b.ground + 4, "out there, between the others (%d steps over the roof)" % out)

	# Across the roof
	for how in ["stay", "aside", "wall"]:
		b = await floats(a, p, "warns")
		var walls := []
		if how == "wall":
			for x in [-2, -1, 0, 1, 2]:
				var c: Vector2i = a.cell_of(p.position + Vector3(x * 2.0, 0, -6))
				a.map[c] = "#"
				walls.append(c)
		var line: Vector3 = p.position
		var hit := false
		for i in 60 * 5:
			await physics_frame
			if how == "aside" and b.act == "warns" and b.t > b.DIVE.sure:
				p.position.x = move_toward(p.position.x, line.x + 8, 5 / 60.0)
			elif how == "aside" and b.act == "dives":
				p.position.x = move_toward(p.position.x, line.x + 8, 5 / 60.0)
			hit = hit or p.health < 1000
			if b.act in ["circles", "coin", "lies"]:
				break
		check(hit == (how == "stay"), "flat across the roof: %s (%d health, %s)" % [how, p.health, b.act])
		if how == "wall":
			check(b.act in ["coin", "lies"] and b.chief.open > 1.2, "a wall stops the wheel, and the wheel lies there")
		for c in walls:
			a.map[c] = "."

	# What the wheel looks at burns
	for how in ["stay", "walk", "wall", "shoot"]:
		b = await floats(a, p, "gazes", Vector3(0, 9, -18))
		var wall: StaticBody3D
		if how == "wall":
			wall = StaticBody3D.new()
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = Vector3(8, 4, 0.4)
			wall.add_child(shape)
			wall.position = p.position + Vector3(0, 2, -1.4) - a.level.position
			a.level.add_child(wall)
		for i in 60 * 5:
			await physics_frame
			if how == "walk":
				p.position += Vector3(4.9, 0, 0).rotated(Vector3.UP, i * 0.012) / 60.0
			if how == "shoot" and i == 100:
				b.touched_part = b.EYE
				b.hurt(int(b.max_health * 0.04))
				await frames(2)
				check(not b.burns, "hurt the wheel's eye and the wheel stops looking")
				break
			if b.act != "gazes":
				break
		match how:
			"stay": check(p.health < 960, "what the wheel looks at burns (%d health)" % p.health)
			"walk": check(p.health > 985, "keep moving and the wheel's gaze doesn't get the player (%d)" % p.health)
			"wall": check(p.health == 1000, "the wheel can't look through a wall (%d)" % p.health)
		if wall:
			wall.free()

	# Some let go
	b = await floats(a, p, "rains", Vector3(0, 9, -22))
	var living: int = a.alive
	await frames(330)
	var fell: Array = get_nodes_in_group("enemies").filter(func(e) -> bool: return e != b)
	check(a.alive >= living + 2 and fell.size() == a.alive - living + living - 1 - 1 or fell.size() >= 2 and fell.all(func(e) -> bool: return a.is_roof(e.position)), "zombies fall off the wheel onto the roof (%d)" % fell.size())

	# On the wheel's edge, then flat, then up again with parts of the floor
	for aside in [false, true]:
		b = await floats(a, p, "falls")
		var seen := {}
		for i in 60 * 16:
			await physics_frame
			seen[b.act] = true
			if aside and b.act == "rolls" and b.at.distance_to(p.position) < 14:
				p.position += b.way.cross(Vector3.UP) * 5 / 60.0
				p.position = b.open_near(p.position) if not a.is_roof(p.position) else p.position
			if b.act == "lies" and b.t > 1.0:
				break
		check(seen.has("rolls") and seen.has("coin") and b.act == "lies" and absf(b.at.y - b.ground - 1.8) < 0.5, "the wheel falls on the wheel's edge, rolls and topples %s" % [seen.keys()])
		if not aside:
			check(p.health < 1000, "over you, if you just stand there (%d)" % p.health)
		check(b.lids > 0.9 and b.chief.open > 1.5, "and the wheel lies there with an open eye")
	var holes: int = a.map.values().count(" ")
	b.begin("lifts")
	await frames(60)
	check(a.map.values().count(" ") > holes and b.stones.size() > 0, "the wheel takes %d pieces of the floor along" % b.stones.size())
	var hole: Vector2i = a.cell_of(Boss.Wreck.list(a).filter(func(w: Array) -> bool: return w[0] == "hole")[-1][1])
	var over: Vector3 = a.cell_center(hole.x, hole.y) + a.level.position
	check(a.ray(over + Vector3.UP, over + Vector3.DOWN * 3, a.WORLD).is_empty() and a.grid.is_point_solid(hole), "where the pieces were the player can look down")
	check(not a.ray(over + Vector3(2, 1, 0), over + Vector3(2, -1, 0), a.WORLD).is_empty(), "and next to the hole the player stands as before")
	p.position = over + Vector3(2.2, 0, 0)
	for i in 60:
		p.velocity = Vector3(-5, p.velocity.y, 0)
		await physics_frame
	check(p.position.y > b.ground - 0.1, "you can't fall in")
	var thrown = dummy(a, over + Vector3(0, 1.0, 0))
	thrown.limp()
	var number: int = thrown.get_instance_id() # a function that keeps a freed enemy is an error in the log
	thrown = null
	check(await until(func() -> bool: return not is_instance_id_valid(number), 5), "but enemies can")
	await until(func() -> bool: return b.act != "lifts", 4)

	# The wheel's wings
	b = await floats(a, p, "circles")
	for i in 3:
		b.chief.lately = 0.0
		b.wound(b.WING, Vector3.ZERO, 20)
		b.hurt(int(b.max_health * 0.03))
	await frames(3)
	check(b.wing_left[0] == 0 and b.act == "plunges", "a wing shot to pieces, and the wheel comes down")
	check(range(4).all(func(w: int) -> bool: return absf(b.pieces[b.WING + w].mesh.global_basis.determinant()) > 0.001), "and a shot meets no part without a size, or the log fills up")
	check(await until(func() -> bool: return b.act == "lies", 9), "and lies on the roof")
	# The wheel's phases
	b = await floats(a, p, "circles")
	b.hurt(b.max_health * 5)
	await frames(10)
	check(b.chief.phase == 1 and range(12).filter(b.is_there).size() == 10, "at two thirds two of the ring's people have let go")
	await keeps_face(b, 0.9, 0, "behind the wheel's lids")
	b.chief.lately = 0.0
	b.chief.turning = 0.0
	b.hurt(b.max_health * 5)
	check(await until(func() -> bool: return b.act == "winds", 6) and b.form == 1, "at one third the ring breaks, and the wheel is a snake")
	b.rest = INF
	await frames(240)
	var knots: Array = range(12).map(func(n: int) -> Vector3: return b.pieces[b.knot(n)].node.position)
	var gaps: Array = range(11).map(func(n: int) -> float: return knots[n].distance_to(knots[n + 1]))
	check(gaps.max() < b.SPACE * 1.35 and gaps.min() > b.SPACE * 0.4, "one behind the other (%.1f to %.1f m apart)" % [gaps.min(), gaps.max()])
	for how in ["stay", "out"]:
		b = await floats(a, p, "winds", Vector3(0, 5, -14))
		b.health = b.max_health / 4
		b.chief.age = 0.0
		await frames(200)
		b.rest = INF
		p.position = b.middle_of
		p.health = 1000
		b.begin("coils")
		var hung := false # off the roof, where you hang by one hand
		for i in 60 * 6:
			await physics_frame
			hung = hung or p.edge.how != ""
			if how == "out" and b.act == "coils" and b.t > b.COIL.gathers * 0.7: # while there's still a way out
				var off: Vector3 = (p.position - b.goal) * Vector3(1, 0, 1)
				var to: Vector3 = off.normalized() if off.length() > 0.3 else Vector3.RIGHT
				p.position += to * 7.5 / 60.0 * float(off.length() < 10)
				if absf(off.length() - b.COIL.wide) < 1.6:
					p.dodged = 0.0
			if b.act == "winds" or not a.is_roof(p.position):
				break
		if p.edge.how:
			p.edge.ends()
		check(p.health < 960 or hung if how == "stay" else p.health >= 960, "the wheel closes round the player: %s (%d health%s)" % [how, p.health, ", over the edge" if hung else ""]) # the way out may lead over the edge

	# Everything the player has works on the wheel
	var useless := []
	for id: String in a.Guns.ALL:
		for level in [0, 2]:
			b = await floats(a, p, "lies", Vector3(0, 1.8, -9 if id != "scythe" else -6))
			p.guns.assign([a.Guns.make(id, level)])
			p.loadout.equip(0)
			p.drawn = 9.0
			p.cooldown = 0
			await frames(30)
			aim(p, b.at)
			Input.action_press("shoot")
			await frames(60)
			Input.action_release("shoot")
			await frames(40)
			if b.health == b.max_health and id != "gravity" or id == "gravity" and b.slow <= 0:
				useless.append([id, level])
	check(useless.is_empty(), "every gun does something to the wheel %s" % [useless])
	b = await floats(a, p, "circles")
	b.touched_part = b.EYE
	b.hurt(300)
	var shut: int = b.max_health - b.health
	b.lids = 1.0
	b.touched_part = b.EYE
	var was: int = b.health
	b.hurt(300)
	check(shut < 110 and was - b.health == 300, "the wheel's lids take most of a shot while the lids are shut (%d and %d)" % [shut, was - b.health])
	was = b.health
	a.blast(b.at, 3, 300)
	check(b.health < was, "a blast hurts the wheel")
	b.swept(Vector3.FORWARD)
	check(b.health < b.max_health * 0.7 and b.health > 0, "a KABOOM costs the wheel a third")

	# On a real floor: the wheel gets the player everywhere
	for n: int in [20, 45]:
		await on_floor(a, n)
		b = await floats(a, p, "circles")
		b.rest = 0.5
		p.max_health = 100000
		p.health = 100000
		var open: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] in ".SH")
		var longest := 0.0
		var since := 0.0
		var acts := {}
		var lost := 0
		for round_of in 16:
			var c: Vector2i = open.pick_random()
			while a.map[c] == " ":
				c = open.pick_random()
			p.position = a.cell_center(c.x, c.y) + Vector3.UP * (a.floor_y(n) + 0.02)
			p.velocity = Vector3.ZERO
			if round_of in [6, 11]:
				b.chief.lately = 0.0
				b.lids = 1.0 # behind shut lids a third of the blow is left, and the wheel stayed in the first phase
				b.hurt(b.max_health) # five times as much would be more than Boss.FINAL on floor 45
			for i in 60 * 6:
				var before: int = p.health
				await physics_frame
				stays_up(p)
				acts[b.act] = true
				since = 0.0 if p.health < before else since + 1 / 60.0
				longest = maxf(longest, since)
				lost += int(b.at.distance_to(b.middle_of) > 60 or b.at.y < b.ground - 3)
		check(longest < 50 and acts.size() >= 9 and lost == 0, "floor %d: the wheel never leaves the player alone for long (%.0f s), does every attack (%s) and is never lost (%d)" % [n, longest, acts.keys(), lost])

	# How the wheel ends
	await bare_floor(a, 20)
	b = await floats(a, p, "circles")
	a.alive = 1
	a.timer = 0.0
	b.hurt(Boss.FINAL)
	check(b.health <= 0 and get_node_count_in_group("bowing") == 1, "the wheel is dead, and stays up there")
	await frames(60 * 4)
	check(a.next == null and get_node_count_in_group("bodies") >= 5, "while the ring's people let go, and the sky rains people (%d)" % get_node_count_in_group("bodies"))
	var id_of: int = b.get_instance_id()
	check(await until(func() -> bool: return not instance_from_id(id_of), 6), "the eye comes last")
	check(await until(func() -> bool: return a.next != null, 4), "and the next floor comes")
