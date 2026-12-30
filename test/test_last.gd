extends "res://test/test_edge.gd"
# How you die (last.gd): dragged by the ankle, over the edge or into a grave, past your own floors, and one floor down in the dark.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_last.gd -- dying    With the name of a function after dying, only that function.

const HALVES := { # the suite was the longest of all, so there are two
	false: ["dragged", "hauler_hand", "getting_off", "from_the_floor", "falling", "both_of_you", "one_floor_down", "floor_you_left", "no_more_windows", "your_grave"],
	true: ["a_boss", "brute_drags", "off_the_brute", "brute_throws", "brute_in_the_way", "brute_on_floors", "in_the_way", "on_a_rig", "every_floor"]}
func _initialize() -> void:
	var a: Node3D = await new_game(true)
	a.timer = INF
	clear(a)
	var began := Time.get_ticks_msec()
	for part: String in Array(OS.get_cmdline_user_args()).filter(has_method) if OS.get_cmdline_user_args().size() > 1 else HALVES[OS.get_cmdline_user_args() == PackedStringArray(["dying2"])]:
		if a.over:
			a.free()
			a = await new_game(true)
		a.timer = INF
		a.to_spawn = 0
		clear(a)
		await call(part, a, a.player)
		print("TIME ", part, " ", (Time.get_ticks_msec() - began) / 1000)
		if again:
			a = again
			again = null
	a.free()
	await finish()

func some(a, p, many := 5, health := 100000) -> Array:
	var all := []
	for k in 16: # with room in front of you
		if a.ray(p.position + Vector3.UP, p.position + Vector3.UP - p.basis.z * 5, a.WORLD).is_empty():
			break
		p.rotate_y(TAU / 16)
	for i in many:
		var e = dummy(a, p.position - p.basis.z * (1.2 + i * 0.8) + p.basis.x * [0.0, 1.4, -1.4, 2.4, -2.4][i % 5])
		e.health = health
		e.max_health = health
		e.speed = 1.6
		all.append(e)
	return all

# The blow that should have killed you.
func dies(a, p) -> void:
	p.god = false
	p.safe = -1.0
	p.health = 5
	p.hurt(30, p.position - p.basis.z * 1.2)

func ready(a, p, floor_no := 0) -> void:
	if floor_no:
		a.go_to_floor(floor_no)
		await frames(2)
	a.timer = INF
	a.to_spawn = 0
	clear(a)
	p.last.fallen = 0
	p.last.times = 0
	p.last.on_this = 0
	p.last.settled.clear()
	p.last.owed.clear()
	p.last.returns = {}
	you(a, p, a.by_stairs(0, 6.5) + Vector3.UP * a.floor_y(a.wave))
	await frames(3)

func dragged(a, p) -> void:
	await ready(a, p, 2)
	p.last.in_a_grave = 0.0
	p.add_perk("skull")
	some(a, p)
	var from: Vector3 = p.position
	dies(a, p)
	var last = p.last
	check(last.how == "drags" and p.down and not a.over and p.health == 1 and p.perks.is_empty(), "the blow that kills you puts you on your back, and your sodas are gone")
	check(last.goal.what == "edge" and last.goal.long > 3 and last.goal.long < 25, "and the zombies know where to take the player (%.1f m)" % last.goal.long)
	check(await until(func() -> bool: return last.lead() != null, 2.5), "a zombie has the player's ankle")
	check(await until(func() -> bool: return p.fall.armed(), 1) and not p.fall.legs_away() and last.haulers.size() == 1, "the player has a gun, the player's legs are in view, and only one zombie comes, the first time")
	var one: Node3D = last.lead().e
	await frames(80)
	check(p.position.distance_to(from) > 0.5, "and drags you (%.1f m)" % p.position.distance_to(from))
	var near := 9.0
	for e in a.near(p.position, 9):
		if e != one:
			near = minf(near, e.position.distance_to(p.position))
	check(near > 1.0, "the others keep off (%.1f m)" % near)
	var t0: float = last.t
	check(await until(func() -> bool: return p.edge.how != "", 16), "to the edge")
	check(not p.down and p.edge.why == "heaved" and p.edge.how == "falls" and last.doomed and last.site == null, "and over the edge, with no hand on the stone and no floor below (%s)" % p.edge.how)
	p.hook.has = true
	var saved := false
	Input.action_press("forward") # to the wall, a hand on the wall, up, and whatever else has ever saved a player
	Input.action_press("use")
	for k in 60 * 8:
		if a.over:
			break
		saved = saved or p.edge.how != "falls" or p.hook.can() or last.enters != {} or p.edge.says().contains("Hold on") or p.edge.says().contains("wall")
		if k % 20 == 0:
			await tap("jump")
		await frames(1)
	Input.action_release("forward")
	Input.action_release("use")
	check(a.over and not saved and a.wave == 2 and last.fell() > 40, "thrown off the tower the player is dead: no ledge, no window, no hook (%d m, %.1f s)" % [last.fell(), last.t])

# The zombie that drags the player has a hand on the player's boot, all the way: facing the player, walking off with the boot, before the other zombies are there,
# and when the dragging goes fast. The hand was most of a metre away from the boot, because the zombie was still held off by the player's hand, or gone ahead without the player.
func hauler_hand(a, p) -> void:
	for how: String in ["facing the player", "walking off", "a runner", "with other zombies on the way", "the third time"]:
		await ready(a, p, 2)
		var last = p.last
		last.on_floor = 2
		last.on_this = 2 * int(how == "the third time")
		last.times = 2 * int(how == "the third time") + int(how == "with other zombies on the way")
		for e in some(a, p):
			e.tag = e.tag / 4 * 4 + int(how != "walking off")
			if how == "a runner":
				e.kind = "runner"
		await frames(20) # until the player's own hand is on the zombie's chest
		dies(a, p)
		var off := []
		var far := 0.0
		for i in 60 * 6:
			await frames(1)
			var h = last.lead()
			if h and h.t > 0.4 and last.how == "drags":
				off.append([0, 1].map(func(k: int) -> float: return (h.e.pieces[8 + 2 * k].node.global_transform * Vector3(0, -0.36, 0)).distance_to(last.ankle(h.k))).min())
				far = maxf(far, h.e.position.distance_to(p.position))
		off.sort()
		check(off.size() > 60 and off[off.size() / 2] < 0.22 and off[off.size() * 19 / 20] < 0.45, "the zombie's hand is on the player's boot, %s (%.2f m from the boot, %.2f at most, in %d steps)" % ([how] + ([off[off.size() / 2], off[off.size() * 19 / 20]] if off else [INF, INF]) + [off.size()]))
		check(far < 2.2, "and never without you (%.1f m)" % far)
		last.stops()

func getting_off(a, p) -> void:
	await ready(a, p, 2)
	var last = p.last
	var all := some(a, p, 5, 60)
	dies(a, p)
	await until(func() -> bool: return last.lead() != null, 3)
	var first = last.lead().e
	var boot: Mesh = p.limbs.legs[0][2].mesh
	first.hurt(1000)
	await frames(3)
	check(last.how == "drags" and last.lead() == null and p.dragged == Vector3.ZERO and first.clutch == null, "kill the zombie and the zombie lets go")
	check(last.stub[0] == null and p.limbs.bare[0] and last.steps_left > 0, "but the zombie takes the player's boot along")
	var seen: Array = a.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.mesh == boot and not m.is_queued_for_deletion())
	check(seen.size() == 1 and seen[0].get_parent() is RigidBody3D, "the boot flies, and no second boot hangs in the air (%s)" % [seen])
	for i in 2:
		check(await until(func() -> bool: return last.lead() != null, 4) and last.lead().e != first and p.down, "and another one takes you")
		last.lead().e.hurt(1000)
		await frames(2)
	check(await until(func() -> bool: return last.how == "", 4) and not p.down and p.health == int(p.max_health * last.FREE_WITH[0]) and not a.over, "nobody after that, and you're up with some of your health (%s, %d)" % [last.how, p.health])
	check(await until(func() -> bool: return p.fall.how == "", 3) and p.collision_layer == a.PLAYER and p.is_on_floor(), "on your feet")
	p.god = true
	check(await until(func() -> bool: return a.near(p.position, 1.7).size() > 0, 16), "and the zombies come for the player again (%s)" % [a.near(p.position, 12).map(func(e) -> Array: return [snappedf(e.position.distance_to(p.position), 0.1), e.clutch, e.reeling, e.speed, e.attack, e.getting_up, e.lost, e.harks, e.velocity.snappedf(0.1), e.route.size()])])
	p.god = false
	# Two zombies the second time, three the third.
	for time: int in [2, 3]:
		clear(a)
		you(a, p, a.by_stairs(0, 6.5) + Vector3.UP * a.floor_y(a.wave))
		some(a, p)
		dies(a, p)
		check(await until(func() -> bool: return last.on_you() == mini(time, last.haulers.size()) and last.haulers.size() == time, 9), "%d zombies the next time (%d)" % [time, last.haulers.size()])
		check(-p.basis.z.dot(last.way) > 0.85, "and the player sees the zombies (%.2f)" % -p.basis.z.dot(last.way))
		last.ends()
		p.down = false
		p.fall.how = ""
	# With no zombie near, a zombie comes out of the ground at the player's boots
	last.times = 0
	clear(a)
	a.to_spawn = 3
	you(a, p, a.by_stairs(0, 6.5) + Vector3.UP * a.floor_y(a.wave))
	a.alive = 0
	dies(a, p)
	check(await until(func() -> bool: return last.lead() != null, 9) and a.alive == 1, "with no zombie near, a zombie comes out of the ground at the player's boots (%s, came %d, alive %d, %s)" % [last.how, last.came, a.alive, get_nodes_in_group("enemies").map(func(e) -> Array: return [e.position - p.position, e.rising, last.Hauler.can(e)])])
	last.ends()
	p.down = false
	a.to_spawn = 0
	# An arm off, ice, and the zombie's legs
	for what: String in ["arm", "ice", "leg", "boots", "launch"]:
		clear(a)
		last.times = 0
		you(a, p, a.by_stairs(0, 6.5) + Vector3.UP * a.floor_y(a.wave))
		some(a, p, 1)
		dies(a, p)
		await until(func() -> bool: return last.lead() != null, 3)
		var h = last.lead()
		match what:
			"arm":
				h.faces = true
				h.e.sever(3, Vector3.ZERO)
			"ice": h.e.chill(5, 0, 0)
			"leg": h.e.sever(2, Vector3.ZERO)
			"boots":
				var whole := face_blocks(h.e)
				var paint: PackedColorArray = h.e.pieces[1].paint
				for k in 4:
					if last.lead() == h:
						await tap("melee")
						await frames(40)
				check(face_blocks(h.e) == whole and h.e.pieces[1].paint != paint, "the player's boot bruises the face and takes no block out of the head (%d of %d)" % [face_blocks(h.e), whole])
				var other = some(a, p, 1)[0]
				whole = face_blocks(other)
				a.lean.clutch = other
				a.lean.kicks_off()
				a.lean.clutch = null
				await frames(10)
				check(face_blocks(other) == whole, "nor does the boot on a floor that leans")
			"launch": h.e.launch(Vector3.FORWARD, 12)
		await frames(3)
		check(last.lead() != h and not h.still(), "%s: the zombie lets go" % what)
		if what == "arm":
			check(last.stub[h.k] != null, "but the zombie's hand doesn't")
		last.ends()
		p.down = false
		p.fall.how = ""
		check(last.stub[0] == null and last.stub[1] == null and p.dragged == Vector3.ZERO, "and nothing of the hand is left")

func face_blocks(e) -> int:
	return -1 if e.pieces[1].has("gone") else e.pieces[1].get("cells", e.pieces[1].solid).count(1)

# What you can do on your back.
func from_the_floor(a, p) -> void:
	await ready(a, p, 2)
	var last = p.last
	some(a, p, 1)
	p.kit.have[0] = "drone"
	dies(a, p)
	await until(func() -> bool: return last.lead() != null and p.fall.armed(), 3)
	var had: int = p.weapon().ammo
	last.turned = 1.0
	p.camera.rotation.x = 1.3 # not at the zombie, or the zombie may lose the arm
	Input.action_press("shoot")
	await frames(4)
	Input.action_release("shoot")
	check(p.weapon().ammo == had - 1, "you can shoot")
	await frames(30)
	await tap("use")
	await frames(2)
	check(last.held != null or last.rakes > 0 and p.limbs.place.is_valid(), "your hand rakes over the floor")
	await frames(150)
	check(last.rakes <= 0 and not p.limbs.place.is_valid(), "and comes back")
	last.held = {at = p.camera.global_position + p.basis.x * -0.5, normal = p.basis.x}
	last.held_for = 1.0
	p.holds.take("claw", last)
	p.limbs.hold_on(last.glove, "fist")
	var at: Vector3 = p.position
	await frames(30)
	check(p.position.distance_to(at) < 0.1 and p.one.alone(), "hold on to something and you stay, with your gun in one hand")
	await frames(50)
	check(last.held == null and p.position.distance_to(at) > 0.1, "for a moment (%.2f m)" % p.position.distance_to(at))
	await tap("kit1")
	await frames(3)
	check(p.kit.how == "drone", "what's in your pockets works from here")
	check(await until(func() -> bool: return get_nodes_in_group("drones").size() > 0, 3), "and up the drone goes")
	for d in get_nodes_in_group("drones"):
		d.queue_free()
	await until(func() -> bool: return p.kit.how == "", 3)
	p.weapon().ammo = 0
	await frames(6)
	check(p.reloading > p.weapon().stats.reload * 1.3, "reloading takes longer")
	last.ends()
	p.down = false
	p.fall.how = ""

func hangs(a, p) -> void:
	var there: Array = p.edge.nearest()
	p.position = there[0]
	p.edge.goes(there[1], "blow")
	await frames(50)

func falling(a, p) -> void:
	await ready(a, p, 3)
	p.health = 80
	await hangs(a, p)
	p.edge.grip = 0.0
	await frames(20)
	var last = p.last
	check(p.edge.how == "falls" and last.how == "falls" and last.wall.windows.size() > 40, "your hand comes off the stone, and there are windows (%d)" % last.wall.windows.size())
	check(last.site != null and last.site.number == 2, "and the floor below is being built")
	await frames(60)
	check(last.fell() > 5 and not a.over and p.health == 80, "you fall")
	var t0 := 0
	while not a.over and t0 < 400:
		t0 += 1
		await frames(1)
	check(a.over and last.fell() > 80 and last.t < 7, "do nothing and the player dies (%d m, %.1f s)" % [last.fell(), last.t])
	await frames(60)

# To the wall, a hand on the wall, and in.
func save(a, p) -> bool:
	p.edge.grip = 0.0
	await frames(70)
	p.rotation.y = atan2(p.last.off.x, p.last.off.z)
	p.edge.turned = 1.0
	Input.action_press("forward")
	Input.action_press("use")
	var n: int = a.wave
	await until(func() -> bool: return a.wave < n or a.over, 7)
	Input.action_release("forward")
	Input.action_release("use")
	return a.wave == n - 1 and not a.over

func one_floor_down(a, p) -> void:
	a.tower_seed = no_derrick(a, 3)
	await ready(a, p, 2)
	for e in some(a, p, 5, 60):
		a.slay(e)
	await frames(200)
	await ready(a, p, 3)
	some(a, p, 5)
	a.alive = 5
	a.to_spawn = 3
	p.add_perk("skull")
	await hangs(a, p)
	var last = p.last
	check(await save(a, p), "drag your hand down the wall and you're in, one floor down (floor %d, %s)" % [a.wave, last.how])
	check(last.how == "" and p.edge.how == "" and p.fall.how == "down" and p.health > 20 and p.health < 45 and p.perks.is_empty() and p.collision_layer == a.PLAYER, "on your back, with a third of your health and no sodas (%d)" % p.health)
	check(a.is_dark() and a.next == null and a.alive == 0 and a.is_roof(p.position) and absf(p.position.y - a.floor_y(2)) < 0.5, "in the dark, and there's no way up yet")
	check(get_nodes_in_group("shops").all(func(s) -> bool: return s.waits or not a.level.is_ancestor_of(s)), "nothing is for sale")
	check(await until(func() -> bool: return a.vigil != null and a.vigil.awake.size() > 0, 2) and p.fall.how != "" and a.vigil.awake[0].e.position.distance_to(p.position) < 7, "a zombie lies before the player's boots, with glowing eyes (%s, %s)" % [p.fall.t, a.vigil.awake.map(func(w) -> float: return w.e.position.distance_to(p.position)) if a.vigil else a.vigil])
	check(await until(func() -> bool: return a.alive > 0, 9), "the zombies get up again (%d of %d)" % [a.alive, a.vigil.left() if a.vigil else -1])
	check(await until(func() -> bool: return p.fall.how == "", 3) and p.is_on_floor(), "and so did you")
	check(a.yard.coffins.is_empty() and a.yard.market.is_empty() and a.to_spawn == 0, "nobody else comes, and there's no market")
	# Up again, on your own feet
	p.god = true
	check(await until(func() -> bool: return a.next != null, 16), "after a while the stairs come down")
	var here: Vector3 = p.position
	check(await climbs(a, p), "back up (%s of %s)" % [(p.position - here).snappedf(0.1), a.wave])
	check(a.to_spawn <= 8 and a.to_spawn >= 6 and a.alive <= 2 and not a.is_dark(), "where only the enemies are left that were there when the player fell (%d)" % a.to_spawn)
	var still: Array = get_nodes_in_group("enemies").filter(func(e) -> bool: return e.position.y < a.floor_y(3) - 3)
	check(still.is_empty(), "and nobody follows you")
	await frames(200)
	p.god = false
	check(not a.over and p.is_on_floor(), "and the game goes on")
	# Who dragged you is up there, without the arm you shot off
	var late: int = a.alive
	p.last.grudge = [["runner", 1, [5, 10], 50]]
	p.last.come_back()
	var dragger = get_nodes_in_group("enemies")[-1]
	check(a.alive == late + 1 and dragger.kind == "runner" and dragger.armless(5) and not dragger.armless(3) and p.last.grudge.is_empty(), "and the zombie that dragged the player is there, without the arm the player shot off")

# To the stairs and up, like anybody.
func climbs(a, p) -> bool:
	var n: int = a.wave
	await until(func() -> bool: return a.steps.size() > 0 and a.steps[-1].visible, 9)
	await frames(100)
	for e in get_nodes_in_group("enemies"):
		e.free()
	if a.vigil:
		a.vigil.queue_free()
		a.vigil = null
	a.alive = 0
	on_stairs = false
	var foot := stairs_foot(a, n)
	p.position = foot - Vector3(0, 0, a.stairs_of(n).up * 1.5)
	p.position.y = a.floor_y(n) + 0.05
	for i in 60 * 14:
		if a.wave != n:
			break
		play(a, i)
		await physics_frame
	for k: String in ["forward", "back", "left", "right", "sprint", "jump", "shoot"]:
		Input.action_release(k)
	return a.wave == n + 1

# The zombie has the player, and the player the zombie: first the zombie has to go.
func both_of_you(a, p) -> void:
	a.tower_seed = no_derrick(a, 3)
	for what: String in ["kick", "wall"]:
		await ready(a, p, 3)
		var last = p.last
		await hangs(a, p)
		some(a, p, 1)
		await until(func() -> bool: return p.edge.above.size() > 0, 9)
		p.edge.grip = 0.0
		await frames(3)
		check(last.partner != null, "the zombie that stood over the player comes with the player")
		a.alive = 1
		a.timer = 0.0
		Input.action_press("forward")
		Input.action_press("use")
		check(await until(func() -> bool: return last.partner == null or last.partner.mood == "clings", 3) and last.partner != null, "and has both arms round the player")
		p.rotation.y = atan2(last.off.x, last.off.z)
		p.edge.turned = 1.0
		check(last.grinding == 0, "so there's no hand for the wall")
		if what == "kick":
			await tap("melee")
			await frames(12)
			check(last.partner == null or last.partner.mood == "spins", "V sends the zombie off")
		check(await until(func() -> bool: return a.wave == 2 or a.over, 6) and not a.over, "%s: and you're in (%.1f s)" % [what, last.t])
		Input.action_release("forward")
		Input.action_release("use")
		check(a.cash < 400 and a.yard.coffins.is_empty() and last.owed.has(3) and last.owed[3].left == 0, "the zombie was the last enemy, but the floor isn't cleared before the player is back (%d, %s)" % [a.cash, last.owed])
		a.cash = 0
		await frames(60)

# Up there nothing is done twice, and nothing you did is gone.
func floor_you_left(a, p) -> void:
	# Cleared, and one of your coffins still there
	await ready(a, p, 5)
	a.boss_due = false
	a.alive = 0
	var had: int = a.cash
	a.floor_cleared()
	await frames(150)
	check(a.cash == had and a.yard.picks == 2 and a.yard.coffins.size() == 3, "a boss is dead, and there are two coffins to take")
	a.yard.picks = 1
	p.last.fallen = 1
	await hangs(a, p)
	check(await save(a, p), "you fall")
	await frames(400)
	a.vigil = null
	clear(a)
	p.last.opens_up()
	had = a.cash
	check(await climbs(a, p) and a.to_spawn == 0 and not a.boss_due, "come back up, and nobody is there, not even the boss")
	a.timer = 0.0
	check(await until(func() -> bool: return a.next != null, 3), "the stairs are open")
	await frames(150)
	check(a.cash == had and a.yard.picks == 1 and a.yard.coffins.size() == 3 and p.last.fallen == 2, "nobody pays you twice, and there's one coffin left for you (%d, %d, %d)" % [a.cash - had, a.yard.picks, a.yard.coffins.size()])
	# The boss, as badly hurt as before
	a.free()
	a = await new_game(true)
	again = a
	p = a.player
	a.timer = INF
	await ready(a, p, 5)
	a.boss_due = true
	a.spawn_enemy()
	await frames(5)
	a.boss.health = int(a.boss.max_health * 0.4)
	a.alive = 1
	a.to_spawn = 4
	await hangs(a, p)
	check(await save(a, p) and absf(p.last.owed[5].boss - 0.4) < 0.01 and p.last.owed[5].left == 5, "you fall from a boss (%s)" % p.last.owed)
	p.last.opens_up()
	await frames(120)
	a.enter_next()
	check(a.boss_due and a.to_spawn == 5, "the boss is still up there")
	a.spawn_enemy()
	await frames(5)
	check(absf(float(a.boss.health) / a.boss.max_health - 0.4) < 0.01 and a.boss.chief.phase == 1, "with every hole the player put in the boss (%.2f, phase %d)" % [float(a.boss.health) / a.boss.max_health, a.boss.chief.phase])
	# Two generators run
	a.free()
	a = await new_game(true)
	again = a
	p = a.player
	a.timer = INF
	await ready(a, p, 4)
	check(a.goal != null and a.goal.kind == "power", "floor 4 has no power")
	a.goal.shares[0] = 1.0
	a.goal.shares[2] = 1.0
	a.alive = 3
	await hangs(a, p)
	check(await save(a, p), "the player falls with two generators running")
	check(a.goal == null, "below there's nothing to do")
	p.last.opens_up()
	await frames(120)
	a.enter_next()
	await frames(3)
	check(a.goal != null and not a.goal.done and a.goal.shares[0] >= 1 and a.goal.shares[1] < 1 and a.goal.shares[2] >= 1, "the two generators still run, and the third still doesn't (%s)" % [a.goal.shares if a.goal else null])

# On the walkways too: the zombies take the player from there, whether over the city or down onto the floor.
func on_a_rig(a, p) -> void:
	for n: int in [3, 7, 11]:
		for no: int in [1, -1]:
			await ready(a, p, n)
			if not a.rig:
				continue
			var there: Array = a.rig.rig.decks.keys().filter(func(d: Vector3i) -> bool: return d.y == no)
			if there.is_empty():
				continue
			for k in range(there.size() / 2, there.size()): # somewhere you can stand
				var c: Vector3i = there[k]
				p.position = a.cell_center(c.x, c.z) + Vector3.UP * (a.floor_y(n) + no * a.Rig.HIGH + 0.05)
				await frames(5)
				if absf(p.position.y - a.floor_y(n) - no * a.Rig.HIGH) < 0.1:
					break
			a.alive = 3
			a.to_spawn = 3
			dies(a, p)
			var last = p.last
			var from: float = p.position.y
			check(last.how == "drags" and last.goal.get("no", 0) == no, "floor %d, walkway %d: the zombies know the way (%s, %.1f m)" % [n, no, last.goal.what, last.goal.long])
			check(await until(func() -> bool: return last.lead() != null, 7), "a zombie comes over the railing (%.1f s)" % last.t)
			var up := 0.0
			var fell: bool = last.goal.what == "side"
			var ok: bool = await until(func() -> bool:
				up = maxf(up, p.position.y - from)
				return p.edge.how != "" or a.wave != n or fell and p.last.how == "" and not p.down, 45) # with nobody down there you get away
			check(ok and up < 0.6, "and gets you over an edge, and never up through the grating (%.1f, %s, %.1f s, %s)" % [up, last.goal.what, last.t, [last.how, a.over, p.position - a.level.position, last.goal.get("long"), last.haulers.size(), last.came, p.down]])
			if last.goal.what == "shaft":
				check(await until(func() -> bool: return a.wave == n - 1, 4) and not a.over, "down the shaft, onto the floor below")
			p.last.stops()
			p.edge.ends()
			p.down = false
			p.fall.how = ""

func no_more_windows(a, p) -> void:
	await ready(a, p, 4)
	var last = p.last
	last.fallen = 1
	await hangs(a, p)
	check(await save(a, p) and p.health < 25, "the second time leaves you less (%d)" % p.health)
	await ready(a, p, 4)
	last.fallen = 2
	await hangs(a, p)
	check(not await save(a, p) and a.over and last.t < 4.5, "the third time there's no window (%.1f s)" % last.t)
	await frames(30)
	a.free()
	a = await new_game(true)
	again = a
	p = a.player
	a.timer = INF
	await ready(a, p, 1)
	await hangs(a, p)
	check(not await save(a, p) and a.over, "and none under the first floor")
	await frames(30)

func your_grave(a, p) -> void:
	await ready(a, p, 3)
	var last = p.last
	some(a, p, 5)
	dies(a, p)
	last.goal = last.digs(p.position)
	check(not last.goal.is_empty(), "there's room for a grave")
	last.opens_grave()
	check(await until(func() -> bool: return last.how == "sinks", 20), "the zombies drag the player there")
	check(await until(func() -> bool: return a.wave == 2, 5) and not a.over, "and the bottom of the grave gives way")
	check(p.position.y > a.floor_y(2) + 1 or p.is_on_floor(), "you come out of the ceiling")
	await frames(60)
	check(p.is_on_floor() and last.pit == null and p.collision_mask == p.MEETS and p.fall.how == "down", "onto the floor below")
	await frames(400)
	await ready(a, p, 1)
	some(a, p, 5)
	dies(a, p)
	last.goal = last.digs(p.position)
	last.opens_grave()
	check(await until(func() -> bool: return a.over, 25) and a.wave == 1 and last.buried, "on the first floor the grave is the end")
	await frames(10)

func a_boss(a, p) -> void:
	await ready(a, p, 5)
	var last = p.last
	a.boss_due = false
	a.spawn_enemy("boss")
	await frames(5)
	a.boss.rising = 0
	dies(a, p)
	check(last.how == "heaves", "a boss doesn't bend down for you")
	check(await until(func() -> bool: return p.edge.how != "", 3), "the boss hits the player over the edge")
	check(not await save(a, p) and a.over and a.wave == 5, "and that is the end as well")
	last.fallen = 2
	last.pays_off()
	check(last.fallen == 0, "when the boss is dead the count starts again from the beginning")

# Whatever else happens in the middle of the chain.
func in_the_way(a, p) -> void:
	for what: String in ["kaboom", "cleared", "floor", "freeze", "over", "blast", "all_gone"]:
		for when: String in ["drags", "falls"]:
			await ready(a, p, 3)
			some(a, p, 4)
			if when == "drags":
				dies(a, p)
				await until(func() -> bool: return p.last.lead() != null, 3)
			else:
				await hangs(a, p)
				p.edge.grip = 0.0
				await frames(40)
			match what:
				"kaboom":
					a.city.kaboom.start(a.player.position) if a.city.kaboom.has_method("start") else a.power_up("nuke")
					await frames(300)
				"cleared":
					clear(a)
					a.alive = 0
					a.floor_cleared()
				"floor": a.go_to_floor(2)
				"freeze":
					for e in get_nodes_in_group("enemies"):
						e.chill(5, 0, 0)
				"over": a.game_over()
				"blast": a.blast(p.position, 5, 100)
				"all_gone":
					for e in get_nodes_in_group("enemies"):
						a.slay(e)
			await until(func() -> bool: return a.over or p.last.how == "" and p.edge.how == "" and not p.down, 45)
			await frames(20)
			var said := "%s while the player %s (%s, %s, wave %d%s)" % [what, when, p.last.how, p.edge.how, a.wave, ", over" if a.over else ""]
			check(p.position.is_finite() and p.camera.global_position.is_finite() and (a.over or p.last.how == "" and p.edge.how == "" and not p.down and p.collision_layer == a.PLAYER and p.collision_mask == p.MEETS), said)
			p.last.reset()
			if a.over:
				a.free()
				a = await new_game(true)
				p = a.player
				a.timer = INF
			else:
				clear(a)
				a.city.kaboom.since = 999.0
				p.fall.how = ""
				p.last.how = ""
				p.down = false
	again = a

# Every kind of floor has somewhere to take you, and a way in below.
func every_floor(a, p) -> void:
	for n: int in [2, 3, 4, 6, 7, 8, 9, 11, 13]:
		await ready(a, p, n)
		some(a, p, 5)
		dies(a, p)
		var last = p.last
		var what: String = last.goal.get("what", "nothing")
		var walls := 0 # how long the zombie that drags the player is in a wall
		var went: bool = await until(func() -> bool:
			walls += int(last.lead() != null and a.map.get(a.cell_of(last.lead().e.position), " ") in "#c")
			return last.how in ["hangs", "sinks"] or p.edge.how != "", 22)
		check(walls < 12, "never through a wall (%d steps)" % walls)
		check(went, "floor %d, %s: the zombies get the player there (%s, %.1f of %.1f m, %.1f s)" % [n, a.Floors.theme(a.tower_seed, n).name, last.how, last.goal.long, p.position.distance_to(last.goal.at), last.t])
		if last.how == "sinks":
			check(await until(func() -> bool: return a.wave == n - 1, 5), "and out of the ceiling")
		else:
			a.alive = 9
			var end: bool = await until(func() -> bool: return a.over or a.wave != n, 8)
			check(end and a.over == (what != "shaft"), "and thrown off the tower the player is dead (%s, %d m)" % [what, last.fell()])
		if a.over:
			a.free()
			a = await new_game(true)
			p = a.player
			a.timer = INF
			continue
		check(a.is_roof(p.position) and a.map.get(a.cell_of(p.position), " ") in ".S", "onto floor")
		await frames(120)
		check(p.position.y - a.floor_y(n - 1) > -0.3 and p.position.y - a.floor_y(n - 1) < 3.3, "and not through the floor (%.2f)" % (p.position.y - a.floor_y(n - 1)))
	again = a

# --- A brute has the player (brute_haul.gd) ---

const BruteHaul := preload("res://game/brute_haul.gd")

func a_brute(a, p, far := 6.0, health := 100000):
	var e = dummy(a, p.position - p.basis.z * far, "brute")
	e.health = health
	e.max_health = health
	e.speed = 1.4
	return e

# How far the player slides in a second, once the dragging is under way.
func slides(p) -> float:
	await frames(70)
	var far := 0.0
	var was: Vector3 = p.position
	for i in 90:
		await frames(1)
		if p.last.how != "drags" or p.last.lead() == null:
			return far / maxf(i / 60.0, 0.1)
		far += ((p.position - was) * Vector3(1, 0, 1)).length()
		was = p.position
	return far / 1.5

func brute_drags(a, p) -> void:
	await ready(a, p, 2)
	var last = p.last
	last.in_a_grave = 0.0
	some(a, p)
	dies(a, p)
	await until(func() -> bool: return last.lead() != null, 3)
	var slow := await slides(p)
	var walked: float = last.pace
	last.stops()
	await ready(a, p, 2)
	some(a, p)
	var e = a_brute(a, p, 9.0)
	dies(a, p)
	check(last.haulers.size() == 1 and last.haulers[0] is BruteHaul and last.goal.long >= BruteHaul.LEAST, "a brute 9 m away comes for the player, and the way is long enough (%.1f m)" % last.goal.long)
	check(await until(func() -> bool: return last.brute() != null, 5), "through the crowd, to the player's boots (%.1f s)" % last.t)
	check(last.lead() == null and last.brute().mood == "looms", "and stands over the player first")
	check(await until(func() -> bool: return last.lead() != null, 3) and last.lead().e == e, "the brute has the player by the ankle (%.1f s)" % last.t)
	var grip: float = last.t
	var fast := await slides(p)
	check(fast > slow * 1.6 and fast < slow * 4 and last.pace >= walked * 2, "and drags the player more than twice as fast as a zombie (%.1f and %.1f m a second, on the whole %.1f and %.1f)" % [fast, slow, last.pace, walked])
	check(await until(func() -> bool: return last.how == "slung", 9), "to the edge")
	check(last.t < 0.1 and Engine.get_physics_frames() > 0, "where the brute takes the player by the leg and swings")
	# The fist on the boot, all the way
	for faces: int in 2:
		last.stops()
		await ready(a, p, 2)
		e = a_brute(a, p, 4.0)
		e.tag = e.tag / 2 * 2 + faces
		dies(a, p)
		var off := []
		var far := 0.0
		var up := 0.0
		var secs := 0
		for i in 60 * 14:
			await frames(1)
			var h = last.brute()
			if h and h.mood == "hauls":
				secs += 1
				if h.t > 0.5:
					off.append((h.e.pieces[8 + 2 * h.arm].node.global_transform * Vector3(0, -0.36, 0)).distance_to(last.ankle(h.k)))
					far = maxf(far, h.e.position.distance_to(p.position))
					up = maxf(up, last.hips().y - p.position.y)
			elif secs:
				break
		off.sort()
		check(off.size() > 60 and off[off.size() / 2] < 0.2 and off[off.size() * 19 / 20] < 0.4, "the brute's fist is on the player's boot, with the %s arm (%.2f m from the boot, %.2f at most, in %d steps)" % [["left", "right"][faces], off[off.size() / 2] if off else INF, off[off.size() * 19 / 20] if off else INF, off.size()])
		check(far < 2.3 and up > 0.24, "never without the player (%.1f m), and the player's hips leave the floor (%.2f m)" % [far, up])
		check(secs > 60 * 3.5, "and the player has time (%.1f s from the grip to the edge)" % (secs / 60.0))
	# Zombies have the player already
	last.stops()
	await ready(a, p, 2)
	some(a, p, 3)
	dies(a, p)
	await until(func() -> bool: return last.lead() != null, 3)
	var first = last.lead().e
	var bare: bool = p.limbs.bare[0]
	check(BruteHaul.brings(p), "a brute comes near")
	e = get_nodes_in_group("enemies").filter(func(z) -> bool: return z.kind == "brute")[0]
	check(await until(func() -> bool: return last.brute() != null, 8) and first.clutch == null and last.haulers.size() == 1 and p.limbs.bare[0] == bare, "a brute who comes later throws the zombie aside, and the player keeps the boot (%s, %s, %s, boot %s and %s, %.1f s)" % [last.how, last.haulers.map(func(h) -> Array: return [h.mood, h.e.kind]), first.clutch, bare, p.limbs.bare[0], last.t])
	check(await until(func() -> bool: return last.lead() != null, 3) and last.lead().e == e and last.goal.long >= BruteHaul.LEAST, "and the way begins anew (%.1f m)" % last.goal.long)
	last.stops()

# How the player gets loose, and what the player has afterwards.
func off_the_brute(a, p) -> void:
	for what: String in ["arm", "shots", "head", "death", "leg", "ice", "boots", "launch"]:
		await ready(a, p, 2)
		p.fall.how = ""
		var last = p.last
		var others := some(a, p, 4)
		var e = a_brute(a, p, 5.0, 756 if what in ["shots", "head"] else 100000)
		dies(a, p)
		await until(func() -> bool: return last.lead() != null, 6)
		await frames(30)
		var h = last.lead()
		var shots := 0
		match what:
			"arm": e.sever(3 + 2 * h.arm, Vector3.ZERO)
			"shots": # a pistol, at the arm that has the boot, as a player hits who lies on the floor
				while last.lead() == h and shots < 40:
					shots += 1
					var to: Vector3 = e.pieces[[8, 3][int(shots % 4 == 0)] + 2 * h.arm].mesh.global_transform * Vector3(randf_range(-0.12, 0.12), randf_range(-0.16, 0.16), 0) - p.camera.global_position
					for k in 3: # the head lies back on the floor, so the gun points higher than the camera is turned
						var aims: Vector3 = p.aim_way()
						p.rotation.y += angle_difference(atan2(-aims.x, -aims.z), atan2(-to.x, -to.z))
						p.camera.rotation.x += atan2(to.y, Vector2(to.x, to.z).length()) - atan2(aims.y, Vector2(aims.x, aims.z).length())
					p.weapon().ammo = 9
					p.shots.shoot(p.weapon())
					await frames(14)
			"head":
				while last.lead() == h and shots < 40:
					shots += 1
					e.hurt(50, true)
					await frames(12)
			"death": a.slay(e)
			"leg": e.sever(2, Vector3.ZERO)
			"ice": e.chill(5, 0, 0)
			"boots":
				while last.lead() == h and shots < 20:
					shots += 1
					await tap("melee")
					await frames(36)
			"launch": e.launch(Vector3.FORWARD, 25)
		await frames(3)
		check(last.lead() != h and not h.still() and e.lugs == null and last.how == "drags", "%s: the brute lets go (%d shots or kicks)" % [what, shots])
		if what in ["arm", "shots"] and e.armless(3 + 2 * h.arm):
			check(last.stub[h.k] != null and e.winded > 0, "the fist stays on the boot, and the brute goes down on a knee")
			check(await until(func() -> bool: return last.how == "", 4) and not p.down and p.health > 20 and others.all(func(z) -> bool: return z.clutch == null), "nobody else dares, and the player is up (%.1f s)" % last.t)
		if what == "shots":
			check(shots > 2 and shots < 18, "a brute's arm takes more than a zombie's, and not too much (%d shots)" % shots)
		check(not last.brute_near() or last.how == "", "and the same brute doesn't come for the leg again")
		last.stops()
		check(last.stub[0] == null and p.dragged == Vector3.ZERO and p.collision_mask == p.MEETS, "and nothing of the hand is left")

class WithFriend extends "res://game/last.gd":
	func friends() -> bool:
		return true

func brute_throws(a, p) -> void:
	await ready(a, p, 2)
	var last = p.last
	last.in_a_grave = 0.0
	for view: float in [1.0, 0.0]: # round and round, and over the shoulder
		await ready(a, p, 1)
		a.hud.movement.value = view
		var e = a_brute(a, p, 4.0)
		dies(a, p)
		var ok: bool = await until(func() -> bool: return last.how == "slung", 16)
		var h = last.brute()
		check(ok and h != null, "the brute is at the edge")
		var off: Vector3 = last.goal.e.off
		var foot: Vector3 = last.goal.e.foot
		check((h.whole != 0) == (view > 0.5), "%s (%.1f radians)" % ["round and round" if view else "over the shoulder", h.whole])
		var high := 0.0
		var hand := 0.0
		var inside := 0
		while last.how == "slung":
			high = maxf(high, p.camera.global_position.y - a.floor_y(1))
			if last.t > 0.3 and h.whole != 0:
				hand = maxf(hand, (h.e.pieces[8 + 2 * h.arm].node.global_transform * Vector3(0, -0.36, 0)).distance_to(last.ankle(h.k)))
			await frames(1)
		check(high > 1.5 and high < 3.6, "the player flies high (%.1f m)" % high)
		check(hand < 0.5, "with the fist on the boot (%.2f m)" % hand)
		check(last.how == "falls" and last.doomed and p.edge.how == "falls" and last.speed.dot(off) > 9 and e.lugs == null, "and far out (%.1f m a second)" % last.speed.dot(off))
		await frames(60)
		check((p.edge.eyes - foot).dot(off) > 7, "further than any zombie throws (%.1f m from the edge after a second)" % (p.edge.eyes - foot).dot(off))
		check(await until(func() -> bool: return a.over, 6) and a.wave == 1, "and that is the end")
		a.free()
		a = await new_game(true)
		again = a
		p = a.player
		a.timer = INF
		last = p.last
		last.in_a_grave = 0.0
	# With a friend the player's hand still catches the edge
	await ready(a, p, 2)
	p.last = WithFriend.new(p)
	last = p.last
	last.in_a_grave = 0.0
	a_brute(a, p, 4.0)
	dies(a, p)
	await until(func() -> bool: return last.how in ["slung", ""], 30)
	check(last.how == "slung", "a brute drags a player who has friends (%s)" % last.how)
	check(await until(func() -> bool: return p.edge.how == "hangs", 5) and not last.doomed and not a.over and not p.down, "and with a friend in the game the player's hand catches the edge (%s)" % p.edge.how)
	p.edge.ends()
	p.last = a.Player.Last.new(p)
	# A grave
	await ready(a, p, 2)
	last = p.last
	last.in_a_grave = 1.0
	a_brute(a, p, 4.0)
	dies(a, p)
	check(last.arena.shell == null or last.goal.what == "grave", "a brute drags the player to a grave too")
	last.goal = last.digs(p.position, last.WAYS.brute)
	check(not last.goal.is_empty(), "far enough away (%.1f m)" % last.goal.get("long", 0.0))
	last.opens_grave()
	check(await until(func() -> bool: return last.how == "slung", 16), "the brute stands before the grave")
	check(await until(func() -> bool: return last.how == "sinks", 3) and last.lifted.y - a.floor_y(2) > 0.3, "and slams the player down into the grave")
	check(await until(func() -> bool: return a.wave == 1, 5) and not a.over, "and the bottom of the grave gives way")
	await frames(200)
	last.stops()

# Whatever ends the dragging, the player is on the floor or on the way down, and can move again.
func brute_in_the_way(a, p) -> void:
	for what: String in ["kaboom", "cleared", "floor", "freeze", "arm", "death", "gone", "over", "blast"]:
		for when: String in ["drags", "slung"]:
			await ready(a, p, 2)
			p.last.in_a_grave = 0.0
			some(a, p, 3)
			var e = a_brute(a, p, 4.0)
			dies(a, p)
			await until(func() -> bool: return p.last.how == when and p.last.lead() != null, 16)
			await frames(25)
			var there: bool = p.last.how == when
			match what:
				"kaboom":
					a.city.kaboom.start(p.position) if a.city.kaboom.has_method("start") else a.power_up("nuke")
					await frames(200)
				"cleared":
					clear(a)
					a.alive = 0
					a.floor_cleared()
				"floor": a.go_to_floor(3)
				"freeze": e.chill(5, 0, 0)
				"arm": e.sever(3 + 2 * p.last.lead().arm, Vector3.ZERO)
				"death": a.slay(e)
				"gone": e.free()
				"over": a.game_over()
				"blast": a.blast(p.position, 5, 100)
			await until(func() -> bool: return a.over or p.last.how == "" and p.edge.how == "" and not p.down, 30)
			await frames(20)
			var said := "%s while a brute has the player (%s%s): %s, %s, floor %d%s" % [what, when, "" if there else ", but never got there", p.last.how, p.edge.how, a.wave, ", over" if a.over else ""]
			check(there and p.position.is_finite() and p.camera.global_position.is_finite() and (a.over or p.last.how == "" and p.edge.how == "" and not p.down and p.collision_layer == a.PLAYER and p.collision_mask == p.MEETS and a.is_roof(p.position)), said)
			p.last.reset()
			if a.over:
				a.free()
				a = await new_game(true)
				p = a.player
				a.timer = INF
			else:
				clear(a)
				a.city.kaboom.since = 999.0
				p.fall.how = ""
				p.last.how = ""
				p.down = false
	again = a

# On every kind of floor: never through a wall, and always to the end. On a rig ordinary zombies drag the player.
func brute_on_floors(a, p) -> void:
	for n: int in [1, 2, 3, 4, 6, 7, 8, 9, 13]:
		await ready(a, p, n)
		if a.rig or a.crane:
			some(a, p, 3)
			a_brute(a, p, 6.0)
			dies(a, p)
			check(not p.last.haulers.any(func(h) -> bool: return h is BruteHaul) and p.last.how == "drags", "floor %d: there's steel over the player, and ordinary zombies drag the player" % n)
			p.last.stops()
			continue
		some(a, p, 4)
		a_brute(a, p, 5.0)
		dies(a, p)
		var last = p.last
		var walls := 0
		var got := [0.0, 0.0] # when the brute had the player, and when the swing began
		var went: bool = await until(func() -> bool:
			walls += int(last.lead() != null and a.map.get(a.cell_of(last.lead().e.position), " ") in "#c")
			if not got[0] and last.brute() and last.lead():
				got[0] = last.t
			if not got[1] and last.how == "slung":
				got[1] = 1.0
			return last.how in ["hangs", "sinks", "falls"] or p.edge.how != "", 30)
		check(went and got[0] > 0 and got[1] > 0, "floor %d, %s: the brute gets the player to the end (%s, %s, %.1f m, %s)" % [n, a.Floors.theme(a.tower_seed, n).name, last.how, last.goal.what, last.goal.long, got])
		check(walls < 12, "never through a wall (%d steps)" % walls)
		await until(func() -> bool: return a.over or a.wave != n, 9)
		await frames(60)
		if a.over:
			a.free()
			a = await new_game(true)
			p = a.player
			a.timer = INF
	again = a
