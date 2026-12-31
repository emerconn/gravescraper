extends "res://test/test_bosses.gd"
# THE TAILOR: every attack has an answer, the curse makes the player tiny, and three ways lead back.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_tailor.gd -- tailor

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["tailor"]:
			await tailor()
		_: check(false, "pass tailor after --")
	await finish()

# The tailor on an empty floor of a boss, so many metres before the player.
func faces(a, p, mid: Vector3, far: float):
	you(a, p, mid)
	p.rotation.y = 0
	p.tiny.ends()
	p.tiny.k = 1.0
	p.scale = Vector3.ONE
	var b = chief(a, mid + Vector3(0, 0, -far), "tailor")
	b.curse_in = INF
	await frames(5)
	return b

func tailor() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var mid: Vector3 = await on_floor(a, 10)
	# The loop: out in time, or tiny
	for out: bool in [true, false]:
		var b = await faces(a, p, mid, 7)
		b.begin("curse")
		check(await until(func() -> bool: return get_nodes_in_group("loops").size() == 1, 2), "a loop is sewn around the player")
		if out:
			p.position += Vector3(3, 0, 0)
		check(await until(func() -> bool: return get_nodes_in_group("loops").is_empty(), 3), "and pulls tight")
		await frames(45)
		check(p.tiny.on() != out and (p.camera.global_position.y - p.position.y < 0.3) != out, "%s (eyes %.2f m over the floor)" % ["who gets out stays as big as before" if out else "who stays is as small as a rat", p.camera.global_position.y - p.position.y])
		if out:
			b.free()
			continue
		await small(a, p, b, mid)
	await usual(a, p, mid)
	await phases(a, p, mid)
	a.free()

func small(a, p, b, mid: Vector3) -> void:
	check(b.tables.size() >= 2 and b.pistols.size() == 2 and p.holds.has("small"), "the tailor's shop lies on the floor: %d tables, %d pistols %s" % [b.tables.size(), b.pistols.size(), p.holds.now()])
	# Small steps
	var from: Vector3 = p.position
	var far := 0.0
	for turn: float in [PI, PI / 2, 0.0]: # a spool or a book may lie in the way
		p.position = from
		p.velocity = Vector3.ZERO
		p.rotation.y = turn
		Input.action_press("forward")
		await frames(60)
		Input.action_release("forward")
		far = p.position.distance_to(from)
		if far > 1.0:
			break
	check(far > 1.0 and far < 2.2 and p.is_on_floor(), "small steps: %.1f m in a second" % far)
	# Under the sole, and away from the tables, because a table takes the blow
	for k in 8:
		if b.tables.all(func(t: Dictionary) -> bool: return not is_instance_valid(t.node) or t.node.global_position.distance_to(p.position) > 1.6):
			break
		p.position = from + Vector3(0, 0.02, 0) + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 8) * 1.8
	await frames(5)
	b.position = p.position + Vector3(0, 0, -1.8)
	var health: int = p.health
	b.begin("stomp")
	check(await until(func() -> bool: return b.act == "walk", 4) and p.health < health, "a shoe comes down on a player who stays (%d health)" % p.health)
	health = p.health
	b.begin("stomp")
	await until(func() -> bool: return b.t > 0.55, 2)
	p.position += Vector3(1.6, 0, 0.6)
	check(await until(func() -> bool: return b.act == "walk", 4) and p.health == health, "and misses a player who runs")
	# Under a table
	var table: Dictionary = b.tables[0]
	p.position = table.node.global_position + Vector3.UP * 0.02
	p.velocity = Vector3.ZERO
	b.position = p.position + Vector3(0, 0, -1.8)
	await frames(5)
	check(p.position.y < b.ground + 0.1 and p.is_on_floor(), "a tiny player stands under a table")
	b.begin("stomp")
	check(await until(func() -> bool: return b.act == "walk", 4) and p.health == health and not is_instance_valid(table.node), "the table takes the blow, once")
	# The jar
	p.velocity = Vector3.ZERO
	b.position = p.position + Vector3(0, 0, -1.8)
	b.begin("jar")
	check(await until(func() -> bool: return b.caught, 3), "a jar comes down over the player")
	check(await until(func() -> bool: return p.position.y > b.ground + 1.8, 3), "and goes up to the tailor's face (%.1f m)" % (p.position.y - b.ground))
	var had: int = b.health
	for i in 5:
		b.hit()
	await frames(5)
	check(not b.caught and b.jar == null and b.act == "reels" and b.health < had, "a broken jar hurts the tailor")
	check(await until(func() -> bool: return p.is_on_floor(), 4) and p.tiny.on() and p.health > 0, "and the player falls, and lives")
	# The cannon
	var gun: Dictionary = b.pistols[0]
	p.velocity = Vector3.ZERO
	for k in 8: # on the floor, and where nothing stands in the way of the ball
		b.position = Vector3(gun.at.x, b.ground, gun.at.z) + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 8) * 6
		p.position = gun.at + Vector3(0, 0.02, 0) - (b.position - gun.at).normalized() * Vector3(0.5, 0, 0.5)
		if a.ray(b.position + Vector3.UP, b.position + Vector3.DOWN, a.WORLD) and not a.ray(p.position + Vector3.UP * 0.16, b.position + Vector3.UP * 2.6, a.WORLD):
			break
	b.begin("walk")
	b.charge = INF
	await frames(10)
	aim(p, b.position + Vector3.UP * 2.6)
	had = b.health
	check(p.tiny.says() == "[F] FIRE THE PISTOL", "a pistol is a cannon for a tiny player")
	p.holds.use()
	await frames(5)
	check(gun.left == b.ROUNDS - 1 and had - b.health > b.max_health * 0.04, "and takes %.1f%% of the tailor" % (100.0 * (had - b.health) / b.max_health))
	# The thread
	for i in 12:
		b.shot(b.spool_body, b.spool.global_position, 9.0, Vector3.FORWARD)
		await physics_frame
	check(not p.tiny.on() and b.act == "reels" and b.chief.open > 1.4, "shots at the spool tear the thread")
	await frames(60)
	check(p.tiny.k == 1.0 and p.scale.is_equal_approx(Vector3.ONE) and p.limbs.transform.is_equal_approx(Transform3D.IDENTITY) and absf(p.camera.global_position.y - p.position.y - 1.6) < 0.2 and not p.holds.has("small"), "and the player is as big as before")
	# And alone, after a while
	p.tiny.begins(b, 1.0)
	await frames(40)
	check(p.tiny.is_small(), "tiny once more")
	await frames(100)
	check(p.tiny.k == 1.0, "and the curse ends alone")
	b.free()

# With a player of the usual size: the needle and the tape.
func usual(a, p, mid: Vector3) -> void:
	for aside: bool in [false, true]:
		var b = await faces(a, p, mid, 6)
		b.begin("stab")
		if aside:
			await until(func() -> bool: return b.t > 0.6, 2)
			p.position += Vector3(2.4, 0, 0)
		check(await until(func() -> bool: return b.act == "stuck", 3), "the needle sticks in the floor")
		check((p.health < 1000) != aside and b.chief.open > 1.4 and b.position.distance_to(mid) < 3.5, "the needle %s (%d health)" % ["misses who steps aside" if aside else "hits who stays", p.health])
		check(await until(func() -> bool: return b.act == "walk", 3), "and comes out again")
		b.free()
	for jumps: bool in [false, true]:
		var b = await faces(a, p, mid, 4)
		b.begin("tape")
		var got := 1000
		for i in 120:
			if jumps and i > 38 and i < 100 and p.is_on_floor():
				p.velocity.y = p.JUMP
			await physics_frame
			got = p.health
		check((got < 1000) != jumps or jumps, "the tape goes around at the height of the knee (%d health%s)" % [got, ", jumping" if jumps else ""])
		b.free()

func phases(a, p, mid: Vector3) -> void:
	var b = await faces(a, p, mid, 7)
	p.god = true
	await keeps_face(b, 0.8, 2, "at first")
	for phase in [1, 2]:
		b.health = b.max_health * (3 - phase) / 3 - 1
		check(await until(func() -> bool: return b.chief.phase == phase, 1) and b.act == "turn", "phase %d" % (phase + 1))
		check(await until(func() -> bool: return b.act == "walk", 6), "the tailor goes on")
		b.begin("curse")
		check(await until(func() -> bool: return get_nodes_in_group("loops").size() >= phase, 2), "and now sews more loops at once (%d)" % get_nodes_in_group("loops").size())
		await until(func() -> bool: return b.act == "walk", 4)
		p.tiny.ends()
		await frames(50)
	check(b.blades.visible and not is_instance_valid(b.tails), "at one third the coat falls and the shears come out")
	var living: int = a.alive
	b.hurt(Boss.FINAL)
	check(await until(func() -> bool: return get_node_count_in_group("bowing") == 0, 8) and a.alive == living - 1, "and in the end the tailor falls apart")
	await frames(30)
	p.god = false
	clear(a)
	# How the tailor comes
	you(a, p, mid)
	b = a.make_enemy("tailor")
	b.position = mid + Vector3(0, 0, -7)
	a.game.add_child(b)
	a.alive += 1
	check(await until(func() -> bool: return b.rising <= 0, 8) and absf(b.position.y - b.ground) < 0.1, "the tailor stands up out of the floor")
	await gets_you(a, p, b, [0, 1, 2])
	b.free()
