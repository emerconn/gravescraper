extends "res://test/test_fps.gd"
# "bulk": nobody walks through anybody (bulk.gd): the player and the iron coffin against every kind of enemy, in the open, in a crowd, in a
# corner, at the edge and on the stairs.

const Bulk := preload("res://game/bulk.gd")

func _initialize() -> void:
	await on_foot()
	await elsewhere()
	await in_the_coffin()
	await finish()

func ahead(p, far: float, right := 0.0) -> Vector3:
	return p.position + p.basis * Vector3(right, 0, -far)

# How near the player's middle came to the enemy's, on the floor, while the enemy stood.
func nearest(p, e) -> float:
	return ((p.position - e.position) * Vector3(1, 0, 1)).length() if is_instance_valid(e) and e.health > 0 and not e.parts and e.rising <= 0 else 99.0

func go(a, p, where := Vector3(18, 0, 26)) -> void:
	for key in ["forward", "back", "left", "right", "sprint", "shoot", "aim"]:
		Input.action_release(key)
	clear(a)
	a.alive = 50
	p.velocity = Vector3.ZERO
	p.position = where
	p.rotation.y = 0
	p.camera.rotation.x = 0
	p.stamina = 1.0
	p.winded = false
	p.dodged = 9.0
	await frames(25)

func on_foot() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	a.timer = INF
	p.god = true
	# Walking
	for kind in ["walker", "runner", "spitter", "host", "summoner", "brute", "hurler", "boss"]:
		await go(a, p)
		var e = dummy(a, ahead(p, 2.6), kind)
		e.attack = 999
		var stood: Vector3 = e.position
		var least := 99.0
		Input.action_press("forward")
		for i in 40:
			await physics_frame
			least = minf(least, nearest(p, e))
		var heavy: bool = Bulk.is_heavy(e)
		check(least > (0.72 if not heavy else 1.15), "you can't walk through a %s (%.2f m)" % [kind, least])
		if heavy:
			check(((e.position - stood) * Vector3(1, 0, 1)).length() < 0.35, "and the player doesn't move the heavy enemy (%.2f m)" % ((e.position - stood) * Vector3(1, 0, 1)).length())
			continue
		for i in 80:
			await physics_frame
			least = minf(least, nearest(p, e))
		check(p.position.z < stood.z - 0.5 and least > 0.6 and not e.parts, "but the enemy is shouldered aside, still standing (%.1f m past the enemy, %.2f m)" % [stood.z - p.position.z, least])
	# Running
	p.god = false # or the player would never be out of breath
	await go(a, p)
	var one = dummy(a, ahead(p, 4.0))
	one.lame = -1
	Input.action_press("forward")
	Input.action_press("sprint")
	var down := false
	var least := 99.0
	var slowest := 9.0
	for i in 60:
		await physics_frame
		least = minf(least, nearest(p, one))
		if one.parts and not down:
			down = true
			slowest = 9.0
		if down:
			slowest = minf(slowest, p.velocity.length())
			p.sprinting = false
	check(down and least > 0.6 and p.stamina < 0.8 and slowest < 5, "run into a zombie and the zombie goes down, which costs breath (%.2f left) and speed (%.1f m/s)" % [p.stamina, slowest])
	await go(a, p)
	p.stamina = 0.09
	p.winded = false
	one = dummy(a, ahead(p, 1.6))
	p.sprinting = true
	p.velocity = -p.basis.z * 7.5
	Input.action_press("forward")
	Input.action_press("sprint")
	await frames(12)
	check(one.parts.is_empty(), "with no breath left the player doesn't knock the zombie down")
	await go(a, p)
	var big = dummy(a, ahead(p, 4.0), "brute")
	Input.action_press("forward")
	Input.action_press("sprint")
	least = 99.0
	var back := 0.0
	for i in 60:
		await physics_frame
		least = minf(least, nearest(p, big))
		back = maxf(back, p.velocity.z)
	check(big.parts.is_empty() and least > 1.1 and back > 1, "a brute doesn't move, and the player bounces off (%.2f m, %.1f m/s back)" % [least, back])
	p.god = true
	# Crawlers: not through, but over
	await go(a, p)
	one = dummy(a, ahead(p, 2.4))
	one.crawling = true
	one.set_hull()
	Input.action_press("forward")
	least = 99.0
	for i in 32:
		await physics_frame
		least = minf(least, nearest(p, one))
	check(least > 0.5, "nor through one that crawls (%.2f m)" % least)
	await go(a, p)
	one = dummy(a, ahead(p, 2.2))
	one.crawling = true
	one.set_hull()
	one.attack = 999
	Input.action_press("forward")
	await frames(8)
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	await frames(34)
	check(p.position.z < one.position.z - 0.6 and one.parts.is_empty(), "but the player can jump over the crawler (%.1f m past the crawler)" % (one.position.z - p.position.z))
	# Into the middle of a crowd so tight that the enemies hardly have room, with the player's back in a corner of the crowd. There's always a way out.
	var worst := 0.0
	for turn in 4:
		await go(a, p)
		for k in 22:
			var e = dummy(a, p.position + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 7) * (0.95 + 0.75 * (k / 7)))
			e.speed = 1.6
			e.attack = 999
			e.set_physics_process(true)
		await frames(30)
		p.rotation.y = turn * PI / 2
		Input.action_press("forward")
		var secs := 0.0
		while ((p.position - Vector3(18, 0, 26)) * Vector3(1, 0, 1)).length() < 3.2 and secs < 14:
			await physics_frame
			secs += 1 / 60.0
			p.god = true
		worst = maxf(worst, secs)
		Input.action_release("forward")
	check(worst < 9, "22 enemies around the player never hold the player for good (%.1f s to get out on foot)" % worst)
	await go(a, p)
	for k in 14:
		dummy(a, p.position + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 7) * (0.95 + 0.75 * (k / 7)))
	Input.action_press("forward")
	Input.action_press("dodge")
	await frames(2)
	Input.action_release("dodge")
	await frames(45)
	var got: float = 26 - p.position.z
	check(got > 2.2, "and a dodge gets you out at once (%.1f m)" % got)
	# In a corner between two walls, with three in front of you
	await go(a, p)
	var corner := Vector2i(9, 11)
	for c in [corner + Vector2i(-1, 0), corner + Vector2i(0, 1), corner + Vector2i(-1, 1)]:
		a.map[c] = "#"
	var at: Vector3 = a.cell_center(corner.x, corner.y)
	var walls := []
	for c in [Vector3(-2, 1.5, 0), Vector3(0, 1.5, 2)]: # as solid as the walls look
		var wall := StaticBody3D.new()
		wall.collision_layer = 1
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(2, 3, 2)
		wall.add_child(shape)
		wall.position = at + c
		a.game.add_child(wall)
		walls.append(wall)
	p.position = at + Vector3(-0.5, 0.05, 0.5)
	for k in 5:
		dummy(a, p.position + Vector3(0.7, 0, -0.7).rotated(Vector3.UP, (k - 2) * 0.55) * (1.0 if k % 2 else 0.9))
	p.rotation.y = -PI / 4
	Input.action_press("forward")
	var secs := 0.0
	while p.position.distance_to(at) < 2.6 and secs < 12:
		await physics_frame
		secs += 1 / 60.0
	check(secs < 6, "nor in a corner (%.1f s)" % secs)
	walls.map(func(w): w.free())
	for c in [corner + Vector2i(-1, 0), corner + Vector2i(0, 1), corner + Vector2i(-1, 1)]:
		a.map[c] = "."
	# Enemies that lie there, hang there or fly
	await go(a, p)
	one = dummy(a, ahead(p, 2.0))
	one.launch(Vector3.FORWARD, 0)
	Input.action_press("forward")
	await frames(50)
	check(p.position.z < 23, "nobody on the floor stops you (%.1f m)" % (26 - p.position.z))
	await go(a, p)
	one = dummy(a, ahead(p, 0.3)) # the zombie came out of a grave right there
	await frames(60)
	check(nearest(p, one) > 0.7 and p.position.distance_to(Vector3(18, p.position.y, 26)) < 0.5, "one that comes up inside you goes, not you (%.2f m, you moved %.2f)" % [nearest(p, one), p.position.distance_to(Vector3(18, p.position.y, 26))])
	await go(a, p)
	a.free()

# Right at an edge, on a floor that leans, on the stairs, and enemies that aren't on the floor at all.
func elsewhere() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	a.timer = INF
	p.god = true
	await go(a, p)
	var one = dummy(a, ahead(p, 2.0) + Vector3.UP * 2.2, "floater")
	Input.action_press("forward")
	await frames(50)
	check(p.position.z < 23.5, "you walk under the bloated (%.1f m)" % (26 - p.position.z))
	await go(a, p)
	one = dummy(a, ahead(p, 2.0), "crow")
	Input.action_press("forward")
	await frames(50)
	check(p.position.z < 23.5, "a crow doesn't hold you up (%.1f m)" % (26 - p.position.z))
	# With the enemy's back to the edge
	var there: Array = p.edge.nearest(0)
	var out: Vector3 = there[1].off if there[1] is Dictionary and "off" in there[1] else Vector3.ZERO
	for runs in [false, true]:
		await go(a, p, there[0] - out * 3.2)
		p.rotation.y = atan2(-out.x, -out.z)
		one = dummy(a, there[0] - out * 0.7)
		one.attack = 999
		var least := 99.0
		Input.action_press("forward")
		if runs:
			Input.action_press("sprint")
		for i in 100:
			await physics_frame
			least = minf(least, nearest(p, one))
		check(least > 0.6 and p.edge.how == "" and p.is_on_floor(), "at the edge the player never ends up in the enemy, nor over the edge (%.2f m, %s)" % [least, "running" if runs else "walking"])
	# On the way up, with an enemy on the steps
	await go(a, p)
	a.wave = 1
	a.to_spawn = 0
	a.floor_cleared()
	await frames(150)
	var st: Dictionary = a.stairs_of(1)
	p.position = stairs_foot(a, 1) + Vector3(1, 0, 0)
	p.rotation.y = 0 if st.up < 0 else PI
	var on: Vector3 = p.position - p.basis.z * 5
	var step: Dictionary = a.ray(on + Vector3.UP * 5, on + Vector3.DOWN, a.SOLID)
	if step:
		one = dummy(a, step.position + Vector3.UP * 0.05)
		one.attack = 999
	await frames(10)
	Input.action_press("forward")
	var secs := 0.0
	while a.next and secs < 12:
		await physics_frame
		secs += 1 / 60.0
	check(step and a.wave == 2, "nobody on the stairs keeps you down there (%.1f s, %s)" % [secs, step.get("position", "no step")])
	Input.action_release("forward")
	a.free()
	# On a floor that leans
	a = await new_game()
	p = a.player
	p.god = true
	await hang(a)
	var worst := 0.0
	for way in [Vector3.FORWARD, Vector3.RIGHT]:
		clear(a)
		a.alive = 50
		p.position = Vector3(18, 0, 16)
		p.velocity = Vector3.ZERO
		a.crane.leans = [Vector3.RIGHT, 9] # and the crane's floor keeps that lean
		a.lean.to(Vector3.RIGHT, 9)
		await frames(200)
		p.position = Vector3(18, 0, 16)
		p.rotation.y = atan2(-way.x, -way.z)
		one = dummy(a, p.position + way * 2.0)
		one.attack = 999
		var least := 99.0
		Input.action_press("forward")
		for i in 90:
			await physics_frame
			least = minf(least, nearest(p, one))
		Input.action_release("forward")
		worst = maxf(worst, 1.0 - least)
	check(a.lean.far > 6 and worst < 0.4, "nor through one on a floor that leans (%.1f degrees, %.2f m)" % [a.lean.far, 1.0 - worst])
	a.free()

func in_the_coffin() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	a.timer = INF
	p.god = true
	var m = p.Kit.Mech.new()
	m.arena = a
	a.game.add_child(m)
	m.comes_down(m.lands_at(p.position + Vector3(0, 0, -4)))
	p.kit.flying.append(m)
	while m.mood != "open":
		await physics_frame
	await frames(30)
	m.board()
	while not m.worn():
		await physics_frame
	p.god = false
	var least := 99.0
	for kind in ["walker", "runner", "spitter", "host", "summoner", "brute", "hurler", "boss"]:
		await go(a, p)
		m.hull = m.whole
		var e = dummy(a, ahead(p, 4.0), kind)
		e.attack = 999
		if not Bulk.is_heavy(e):
			e.health = 80
			e.max_health = 80
		least = 99.0
		var shook := 0.0
		var stopped := 9.0
		Input.action_press("forward")
		for i in 110:
			await physics_frame
			var near := nearest(p, e)
			least = minf(least, near)
			if near < least + 0.1:
				shook = maxf(shook, p.shake)
				stopped = minf(stopped, -p.velocity.z)
		if Bulk.is_heavy(e):
			check(least > 1.45 and stopped < 0.6 and shook > 0.35, "the coffin walks into a %s and stands still (%.2f m, %.1f m/s, shaking %.1f)" % [kind, least, stopped, shook])
		else:
			check(least > 0.95 and p.position.z < 21.5 and (not is_instance_valid(e) or e.health <= 0 or e.parts), "a %s goes down under the coffin (%.2f m, %d m further)" % [kind, least, 26 - p.position.z])
	# With jets
	for kind in ["walker", "brute", "hurler", "boss"]:
		await go(a, p)
		var e = dummy(a, ahead(p, 4.2), kind)
		e.attack = 999
		e.rotation.y = PI # the enemy looks at the player
		var stood: Vector3 = e.position
		m.rammed = 9.0
		least = 99.0
		Input.action_press("dodge")
		await frames(2)
		Input.action_release("dodge")
		var back := 0.0
		var lay := 0
		var up := -1
		var flat := 0.0
		for i in 520 if kind == "brute" else 70:
			await physics_frame
			least = minf(least, nearest(p, e))
			back = maxf(back, p.velocity.z)
			if e.parts:
				lay += 1
				flat = minf(flat, e.parts[0].global_basis.z.y) # the brute's chest points up when the brute lies face up
			elif lay > 0 and e.getting_up <= 0 and up < 0:
				up = i
		match kind:
			"walker":
				check(lay > 0 and e.position.distance_to(stood) > 3, "C sends a walker flying (%.1f m)" % e.position.distance_to(stood))
			"brute":
				check(lay > 90 and least > 1.4 and flat < -0.3, "C bowls a brute over: the brute lies face up (%.1f) for %.1f s, and the player never went through the brute (%.2f m)" % [flat, lay / 60.0, least])
				check(up > 0 and up < 480 and e.health > 0, "and then the brute gets up again (after %.1f s)" % [up / 60.0])
			_:
				check(lay == 0 and least > 1.4 and back > 3, "a %s throws you back (%.1f m/s, %.2f m)" % [kind, back, least])
	# One in front of a wall, and one at the edge
	await go(a, p)
	var row := []
	for k in 6:
		row.append(dummy(a, ahead(p, 3.0 + k * 0.5, randf_range(-0.6, 0.6))))
		row[-1].health = 80
		row[-1].max_health = 80
	Input.action_press("forward")
	await frames(150)
	check(26 - p.position.z > 6, "six in a row don't hold the coffin up (%.1f m)" % (26 - p.position.z))
	# A brute that charges
	await go(a, p)
	var e = dummy(a, ahead(p, 9.0), "brute")
	e.rage = 9.0
	e.speed = 1.35
	e.attack = 0.0
	least = 99.0
	var pushed := 0.0
	for i in 200:
		await physics_frame
		least = minf(least, nearest(p, e))
		pushed = maxf(pushed, p.velocity.length())
	check(least > 1.4, "a brute that charges the coffin stops at the coffin's front (%.2f m, pushes the coffin %.1f m/s)" % [least, pushed])
	await go(a, p)
	check(p.suit == m, "still in the coffin")
	a.free()
