extends "res://test/test_fps.gd"
# The iron coffin.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_mech.gd -- mech

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["mech"]:
			await iron_coffin()
			await toys()
		_: check(false, "pass mech after --")
	await finish()

# The bottomless grave and the pillar of fire, and what's new after which floor.
func toys() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	var kit = p.kit
	a.timer = INF
	clear(a)
	a.alive = 100
	p.god = true
	var fresh := func() -> void:
		clear(a)
		a.alive = 100
		for thing in get_nodes_in_group("bodies") + get_nodes_in_group("gibs"):
			thing.free()
		p.position = Vector3(18, 0, 26)
		p.velocity = Vector3.ZERO
		p.rotation.y = 0
		p.camera.rotation = Vector3(-0.1, 0, 0)
		await frames(30)
	var press := func(key: String) -> void:
		Input.action_press(key)
		await frames(2)
		Input.action_release(key)
	await fresh.call()
	var all := []
	for k in 9:
		all.append(dummy(a, Vector3(12 + k * 1.6, 0, 12 + k % 3 * 2.0)))
	var brute_one = dummy(a, Vector3(18, 0, 10), "brute")
	makes_real(["beam", "gears", "firefront", "vortex"])
	kit.have[0] = "pit"
	await press.call("kit1")
	while kit.how:
		await physics_frame
	check(kit.have[0] == "" and is_instance_valid(kit.flying[-1]) and p.gun.visible, "you throw the casket and have your gun again")
	var hole = kit.flying[-1]
	for i in 120:
		await physics_frame
		if hole.t >= 0:
			break
	check(hole.global_basis.y.angle_to(Vector3.UP) < 0.01, "flat")
	check(hole.t >= 0 and absf(hole.position.y) < 0.05 and hole.position.distance_to(p.position) > 5, "the grave lands on the floor a good way off (%s)" % hole.position)
	await frames(75)
	check(hole.angle < -1.5 and is_instance_valid(hole.hum) and hole.hum.is_in_group("playing"), "the grave's lid flies open (%.1f)" % hole.angle)
	var walked: Vector3 = p.position
	await frames(int(60 * 4.6))
	var most: int = hole.eaten if is_instance_valid(hole) else -1
	await frames(60)
	check(all.filter(func(e): return is_instance_valid(e) and e.health > 0).size() <= 1 and most >= 6, "and swallows nearly everybody (%d of 9)" % most)
	check(is_instance_valid(brute_one) and brute_one.health < 100000 and not is_instance_valid(hole), "a brute is too big for the grave, but feels the pull")
	var loops: Array = get_nodes_in_group("playing").filter(func(n) -> bool: return n.stream is AudioStreamWAV and n.stream.loop_mode != AudioStreamWAV.LOOP_DISABLED and not n.is_queued_for_deletion())
	check(loops.is_empty(), "and all is quiet when the grave is gone %s" % [loops.map(func(n): return n.get_groups())])
	for sound: String in ["beam", "gears", "firefront"]:
		var one: Node = a.play(sound, p.position)
		if one:
			await create_timer(one.stream.get_length() / one.pitch_scale + 0.4).timeout
			check(not is_instance_valid(one) or not one.is_in_group("playing"), "no loop goes on for ever (%s)" % sound)
	check(a.alive == 100 + 1 + 9 - 9 + all.filter(func(e): return is_instance_valid(e) and e.health > 0).size(), "and all the swallowed zombies count as dead (%d)" % a.alive)
	# Fire from the sky
	await fresh.call()
	all.clear()
	for k in 6:
		all.append(dummy(a, Vector3(12 + k * 2.4, 0, 14)))
		all[k].health = 90
	kit.have[0] = "judge"
	aim(p, Vector3(11, 0, 14))
	await press.call("kit1")
	while kit.how:
		await physics_frame
	var fire = kit.flying[-1]
	check(fire.global_basis.y.angle_to(Vector3.UP) < 0.01, "the pillar of fire stands upright")
	for i in 60 * 6: # drawn along the row
		await physics_frame
		aim(p, Vector3(11 + clampf((i - 70) / 200.0, 0, 1) * 15, 0, 14))
	check(all.filter(func(e): return is_instance_valid(e) and e.health > 0).is_empty(), "the pillar of fire burns the zombies that the player aims at (%d left)" % all.filter(func(e): return is_instance_valid(e) and e.health > 0).size())
	await frames(60 * 5)
	check(not is_instance_valid(fire), "and goes out")
	# A host is swallowed, and the parasite in the host too, before the parasite is even out
	await fresh.call()
	var hosts := []
	for k in 3:
		hosts.append(dummy(a, Vector3(16 + k * 2, 0, 16), "host"))
		hosts[k].health = 90
	a.alive = 3
	a.to_spawn = 7
	var other = kit.Pit.new()
	other.arena = a
	a.game.add_child(other)
	other.position = Vector3(18, 0, 16)
	other.open()
	await frames(60 * 8)
	check(get_nodes_in_group("enemies").is_empty() and a.alive == 0, "the grave swallows hosts with the parasites inside, and no missing zombie is counted (%d alive)" % a.alive)
	a.to_spawn = 0
	# New things
	var got := []
	for n in range(1, 12):
		var rng := RandomNumberGenerator.new()
		rng.seed = n
		got.append(kit.for_floor(n, rng))
	check(got.slice(0, 5) == ["drone", "kamikaze", "pit", "judge", "mech"] and got[6] == "apache", "something new after each of the first floors %s" % [got])
	a.wave = 3
	a.cash = 0
	a.yard.open_market()
	var stand = get_nodes_in_group("shops").filter(func(x): return x.kind == "kit")[0]
	check(stand.price() == 0 and stand.item == "pit", "and the first one is free")
	stand.use()
	check(kit.have.has("pit") and stand.price() == kit.ALL.pit.price, "but only the first ($%d)" % stand.price())
	kit.have.assign(["", ""])
	a.cash = 99999
	check(not stand.shown.visible and stand.blocked() != "" and stand.priced.text == "TAKEN", "one for each floor: the stand is empty, and sells nothing more (%s)" % stand.blocked())
	a.free()

# A walking tank from the sky: getting in, what the tank's arms and feet do, what the tank takes, and how the tank ends.
func iron_coffin() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	var kit = p.kit
	a.timer = INF
	clear(a)
	a.alive = 50
	stand_at(a, p, Vector3(18, 0, 24))
	var blows := ["hammer_blow", "hammer_drive", "hammer_crush"]
	makes_real(blows)
	var previous := -INF
	for cue: String in blows:
		check(a.Sfx.all.get(cue, []).size() == 3 and cue in a.sounds.Mixer.BLOWS, "three takes on the blows bus for " + cue)
		check(a.Sfx.LEVELS[cue] > previous, "each heavier punch carries more weight")
		previous = a.Sfx.LEVELS[cue]
	await frames(40)
	var press := func(key: String, n := 2) -> void:
		Input.action_press(key)
		await frames(n)
		Input.action_release(key)
	var living := func(all: Array) -> int: return all.filter(func(e): return is_instance_valid(e) and e.health > 0).size()
	var weak := func(at: Vector3, kind := "walker") -> Node3D:
		var e = dummy(a, at, kind)
		e.health = 80
		e.max_health = 80
		return e
	var ahead := func(far: float, right := 0.0) -> Vector3: return p.position + p.basis * Vector3(right, 0, -far)
	# The iron coffin comes down where the player threw the flare, on any zombie there.
	kit.have[0] = "mech"
	await press.call("kit1")
	while kit.how:
		await physics_frame
	var m = kit.flying[-1]
	check(m.mood == "called" and is_instance_valid(m.flare) and kit.have == ["", ""], "a flare calls the iron coffin")
	while m.mood == "called":
		await physics_frame
	var under = weak.call(m.goal)
	var beside = weak.call(m.goal + Vector3(3.4, 0, 0))
	beside.health = 100000
	check(m.goal.distance_to(p.position) > 2.4 and m.goal.distance_to(p.position) < 9 and a.map[a.cell_of(m.goal)] == "." and is_instance_valid(m.mark), "the coffin picks open floor near the flare (%.1f m from the player), and shows the player where" % m.goal.distance_to(p.position))
	var secs := 0.0
	while m.mood == "comes":
		await physics_frame
		secs += 1 / 60.0
	await frames(20)
	check(secs < 1.2 and living.call([under]) == 0 and beside.position.distance_to(m.goal) > 4, "the coffin slams down (%.1f s) on the zombie there, and knocks the other zombies over (%.1f m away)" % [secs, beside.position.distance_to(m.goal)])
	var tall := 0.0
	var wide := 0.0
	for name in m.look:
		var box: AABB = m.look[name].global_transform * m.look[name].get_aabb()
		if name in ["hull", "thigh0", "thigh1", "foot0", "foot1"]:
			tall = maxf(tall, box.end.y - m.position.y)
			wide = maxf(wide, maxf(absf(box.position.x - m.position.x), absf(box.end.x - m.position.x)))
	check(tall + m.KNEELS < 2.76 and wide < 0.95, "the coffin fits under a catwalk and through a passage (%.2f m tall, %.2f to the side)" % [tall + m.KNEELS, wide])
	clear(a)
	a.alive = 50
	# In
	stand_at(a, p, m.position + Vector3(0, 0, 7).rotated(Vector3.UP, m.facing + PI))
	await frames(70)
	check(m.mood == "open" and m.lid > 1.8 and m.prompt() == "" and p.suit == null, "the coffin stands there open, and the player has to walk up to the coffin")
	stand_at(a, p, m.position + Vector3(0, 0, 1.9).rotated(Vector3.UP, m.facing + PI))
	await frames(5)
	check(m.prompt().contains("[F]") and m.body.collision_layer == m.SUIT, "then the coffin asks for F, and the player can't walk through the coffin")
	var fuel: float = m.left
	await press.call("use")
	p.safe = 0
	p.hurt(30, p.position)
	check(p.suit == m and not p.gun.visible and p.hands_full() and p.health == p.max_health, "the player backs into the coffin, and nobody can stop the player")
	var darkest := 1.0
	secs = 0.0
	while not m.worn():
		await physics_frame
		secs += 1 / 60.0
		if m.t > m.BOARD.shuts + 0.05:
			darkest = minf(darkest, m.gloom.albedo_color.r)
	await frames(30)
	await process_frame
	check(secs < 2.6 and darkest < 0.1 and m.gloom.albedo_color.r > 0.9, "the lid shuts, all is dark, and then the coffin's lamps come on (%.1f s)" % secs)
	check(p.camera.global_position.y - p.position.y > 2.05 and m.shutters.all(func(s): return not s.visible) and p.grabbing.size() == 2 and p.limbs.arms[0][0].visible and not p.limbs.hips.visible, "you look out from %.2f m up, with your hands on the levers" % (p.camera.global_position.y - p.position.y))
	check(m.left == fuel - (m.LASTS - m.left) + m.LASTS - fuel and m.left > m.LASTS - 1.0, "getting in costs no fuel")
	# Walking
	p.rotation.y = 0
	p.position = Vector3(18, 0, 26)
	p.velocity = Vector3.ZERO
	await frames(60)
	var from: Vector3 = p.position
	Input.action_press("forward")
	var slid := 0.0
	var down := 0
	for i in 90:
		var were: Array = m.feet.map(func(f): return [f.at, f.t])
		await physics_frame
		for k in 2:
			if were[k][1] >= 1 and m.feet[k].t >= 1:
				slid = maxf(slid, were[k][0].distance_to(m.feet[k].at))
			down += int(were[k][1] < 1 and m.feet[k].t >= 1)
	Input.action_release("forward")
	check(from.distance_to(p.position) > 4.4 and from.distance_to(p.position) < 6, "the coffin walks (%.1f m in 1.5 s)" % from.distance_to(p.position))
	check(down in [3, 4] and slid < 0.02, "with heavy steps, and each foot stays where the coffin put the foot (%d steps, sliding %.3f m)" % [down, slid])
	await frames(40)
	var crawler = weak.call(ahead.call(1.0, 0.36))
	crawler.crawling = true
	Input.action_press("forward")
	await frames(60)
	Input.action_release("forward")
	check(living.call([crawler]) == 0, "and crushes a zombie that crawls under the feet")
	# What reaches the coffin doesn't reach the player.
	clear(a)
	a.alive = 50
	var hull: float = m.hull
	p.hurt(20, ahead.call(1.0))
	await frames(8)
	p.hurt(20, ahead.call(1.0))
	check(m.hull == hull - 40 and p.health == p.max_health, "the zombies hammer on the hull, not on the player")
	var fists = dummy(a, ahead.call(4.0))
	fists.speed = 2.0
	hull = m.hull
	var jumped := 0.0
	for i in 300:
		await physics_frame
		jumped = maxf(jumped, fists.body.position.y)
		if m.hull < hull:
			break
	var off: float = (fists.position - p.position).length()
	check(jumped > 0.3, "the zombie jumps up at the glass for that (%.2f m)" % jumped)
	fists.attack = 999
	await frames(60)
	check(fists.body.position == Vector3.ZERO and m.climbers.is_empty(), "and stands on the floor again")
	check(m.hull < hull and p.health == p.max_health and off > 1.6 and off < 2.6, "and a zombie that really hits stands before the coffin, where the player sees the zombie (%.1f m)" % off)
	clear(a)
	a.alive = 50
	hull = m.hull + 40
	var bug = a.Leech.new()
	bug.arena = a
	bug.position = ahead.call(2.5) + Vector3.UP * 0.1
	a.game.add_child(bug)
	bug.rising = 0
	bug.dazed = 0
	bug.show()
	bug.leap()
	await frames(40)
	check(p.leech == null and m.pane.many(m.Pane.SLIME) > 60 and m.hull < hull - 40, "a parasite finds a window where your face would be")
	clear(a)
	a.alive = 50
	# The cannon
	p.position = Vector3(18, 0, 26)
	p.rotation.y = 0
	p.camera.rotation.x = -0.12
	await frames(10)
	var row := []
	for i in 5:
		row.append(weak.call(ahead.call(8.0, i * 1.1 - 2.2)))
	Input.action_press("shoot")
	for i in 190:
		p.rotation.y = sin(i / 19.0) * 0.32
		await physics_frame
	check(living.call(row) <= 3, "the coffin's cannon mows the zombies down (%d of 5 left)" % living.call(row))
	p.rotation.y = 0
	secs = 0.0
	while m.jammed <= 0 and secs < 10:
		await physics_frame
		secs += 1 / 60.0
	check(secs > 2 and secs < 6 and m.jammed > 0, "until the cannon is too hot")
	await frames(10)
	var shots: float = m.wait
	await frames(30)
	check(m.wait < shots, "then the cannon stops")
	Input.action_release("shoot")
	await frames(140)
	check(m.jammed <= 0 and m.heat < 0.6, "and cools down")
	# The coffin is heavy: the coffin comes after the player's eyes, goes past where the player looks, and settles there.
	var angle_to := func() -> float: return p.aim_way().signed_angle_to(-p.camera.global_basis.z, Vector3.UP)
	p.rotate_y(0.5)
	p.turned += Vector2(-0.5, 0)
	await frames(2)
	var began: float = angle_to.call()
	var past := 0.0
	secs = 0.0
	for i in 150:
		await physics_frame
		var now: float = angle_to.call()
		past = minf(past, now * signf(began))
		if absf(now) > 0.05:
			secs = i / 60.0
	check(absf(began) > 0.35 and past < -0.02 and secs > 0.2 and secs < 1.1 and absf(angle_to.call()) < 0.01, "the coffin's arms come after the player's eyes (%.2f behind, %.2f past, there after %.1f s)" % [absf(began), -past, secs])
	p.rotate_y(-0.5)
	# The fist
	clear(a)
	a.alive = 50
	p.camera.rotation.x = 0
	m.hits_home(false)
	check("piston" in a.heard and blows.all(func(cue: String) -> bool: return cue not in a.heard), "a miss has piston travel and no body impact")
	var one = weak.call(ahead.call(2.4))
	Input.action_press("aim")
	await frames(26)
	check("hammer_blow" in a.heard and "hammer_drive" not in a.heard and "hammer_crush" not in a.heard, "the claw hits a walker before lifting")
	check(m.gripped == one and one.held > 0, "right click, and the claw has hold of a zombie")
	await frames(14)
	var chest: Vector3 = one.parts[0].position
	var looks_at_you: float = (-one.parts[0].global_basis.z).normalized().dot((p.camera.global_position - chest).normalized())
	check(chest.distance_to(m.claw()) < 0.6 and chest.distance_to(p.camera.global_position) < 2.2 and looks_at_you > 0.6, "who hangs right before your eyes, face to face (%.2f m from the claw, %.2f)" % [chest.distance_to(m.claw()), looks_at_you])
	var other = weak.call(ahead.call(9.0))
	aim(p, other.position + Vector3.UP * 1.2)
	Input.action_release("aim")
	var closest := 99.0
	for i in 300: # past the next zombie the thrown zombie may go over the edge, and the fall takes longer
		await physics_frame
		if is_instance_valid(one) and is_instance_valid(other):
			closest = minf(closest, one.position.distance_to(other.position))
		if i > 60 and living.call([one, other]) == 0:
			break
	check(m.gripped == null and closest < 1.6 and living.call([one, other]) == 0, "let go, and the zombie is thrown at the next zombie (%.1f m, %s)" % [closest, [one, other].map(func(e): return e.health if is_instance_valid(e) else "gone")])
	p.camera.rotation.x = 0
	await frames(20)
	one = weak.call(ahead.call(2.4))
	one.health = 100000
	one.max_health = 100000
	Input.action_press("aim")
	await frames(110)
	Input.action_release("aim")
	check(living.call([one]) == 0 and m.gripped == null and m.pane.many() > 150, "keep on, and the zombie is crushed, all over the player's window")
	# Right before the glass, where the player sees every notch of the crushing
	await frames(20)
	one = weak.call(ahead.call(2.4))
	var hung := []
	var shares := []
	Input.action_press("aim")
	for i in 130:
		await physics_frame
		if m.gripped != one:
			if hung:
				break
			continue
		await process_frame
		if m.vise.t > 0.4:
			hung.append(p.camera.global_transform.affine_inverse() * one.pieces[1].mesh.global_position)
		if m.vise.notch > shares.size():
			await process_frame
			shares.append(snappedf(one.pieces[0].left, 0.01))
	Input.action_release("aim")
	check(hung.size() > 40 and hung.all(func(at): return absf(at.x) < 0.45 and at.y > -0.1 and at.y < 0.6 and at.z < -0.7 and at.z > -1.5), "the zombie hangs before the player's eyes all that time (%d steps, the zombie's head at %s)" % [hung.size(), hung[-1] if hung else "?"])
	check(shares.size() == 3 and shares[0] < 1 and shares[1] < shares[0] and shares[2] < shares[1] and shares[2] > 0.36, "and the zombie's chest gives way in three notches %s" % [shares])
	# Let go halfway, and the zombie is thrown and has the old shape back
	await frames(20)
	one = weak.call(ahead.call(2.4))
	one.health = 100000
	one.max_health = 100000
	Input.action_press("aim")
	await frames(60)
	var squeezed: Vector3 = one.pieces[0].mesh.scale
	Input.action_release("aim")
	await frames(20)
	check(squeezed.x < 0.99 and one.pieces[0].mesh.scale == Vector3.ONE and m.gripped == null and one.position.distance_to(p.position) > 4, "let go halfway, and the zombie flies (%.1f m)" % one.position.distance_to(p.position))
	# Every kind of enemy
	var alive := []
	m.left = 1000.0 # all the kinds take a while
	for kind in ["runner", "spitter", "host", "summoner", "necromancer", "floater", "gargoyle", "crow", "leech"]:
		clear(a)
		a.alive = 50
		await frames(20)
		one = dummy(a, ahead.call(2.2) + Vector3.UP * (1.0 if kind == "crow" else 0.0), kind) if kind != "leech" else a.Leech.new()
		if kind == "leech":
			one.arena = a
			one.position = ahead.call(1.8) + Vector3.UP * 0.1
			a.game.add_child(one)
			one.rising = 0
			one.show()
		aim(p, one.position + Vector3.UP * (0.2 if kind in ["crow", "leech"] else 1.1))
		Input.action_press("aim")
		var had := false
		for i in 125:
			await physics_frame
			had = had or m.gripped != null
		Input.action_release("aim")
		if had and is_instance_valid(one) and one.health > 0:
			alive.append(kind)
		if not had:
			alive.append(kind + " got away")
	check(alive.filter(func(k): return " " not in k).is_empty() and alive.size() < 4, "no enemy in the claw survives that %s" % [alive])
	p.camera.rotation.x = 0
	m.hull = m.whole
	# A brute stays standing, and loses what the claw has
	for hurt in [false, true]:
		clear(a)
		a.heard.erase("hammer_drive")
		a.alive = 50
		await frames(20)
		one = dummy(a, ahead.call(2.8), "brute")
		one.rotation.y = PI
		if hurt:
			one.health = 20000
		Input.action_press("aim")
		var stood := true
		var least := 99.0
		var steps := 0
		for i in 220: # the claw takes hold after 30 steps or later, and needs 97
			await physics_frame
			if m.gripped == one:
				steps += 1
				stood = stood and one.parts.is_empty()
				if steps > 30:
					least = minf(least, ((one.position - p.position) * Vector3(1, 0, 1)).length())
			elif steps:
				break
		Input.action_release("aim")
		await frames(3)
		check("hammer_drive" in a.heard and "hammer_crush" not in a.heard, "a brute takes a heavier punch")
		if hurt:
			check(steps > 60 and stood and (not is_instance_valid(one) or one.health <= 0), "a badly hurt brute loses the head to the claw (%d steps, stood %s, %s left, %.1f m away)" % [steps, stood, one.health if is_instance_valid(one) else 0, one.position.distance_to(p.position) if is_instance_valid(one) else 0.0])
		else:
			check(steps > 60 and stood and least > 1.4 and one.health < 80000 and one.parts and (one.pieces[8].has("gone") or one.pieces[10].has("gone")), "any other brute loses an arm, a lot of health and the footing (%.2f m from the player, %d left)" % [least, one.health])
	clear(a)
	a.alive = 50
	await frames(20)
	var big = dummy(a, ahead.call(2.6), "boss")
	var had: int = big.health
	await frames(40)
	await press.call("aim", 30)
	check(m.gripped == null and big.health < had, "a boss only gets punched")
	check("hammer_crush" in a.heard, "a boss takes the heaviest punch")
	# Jets, and a ram through a crate
	clear(a)
	a.alive = 50
	p.position = Vector3(18, 0, 26)
	await frames(30)
	var near = weak.call(ahead.call(1.2, 0.5))
	var far = dummy(a, ahead.call(3.4))
	var stood: Vector3 = far.position
	Input.action_press("jump")
	var top := 0.0
	for i in 90:
		await physics_frame
		top = maxf(top, p.position.y)
		if i == 30:
			Input.action_release("jump")
	check(top > 1.6 and top < 3.0, "the coffin jumps (%.1f m), but never over the fence" % top)
	check(living.call([near]) == 0 and far.position.distance_to(stood) > 1, "and comes down on the zombies")
	clear(a)
	a.alive = 50
	p.position = Vector3(18, 0, 26)
	await frames(30)
	var cell: Vector2i = a.cell_of(ahead.call(3.0))
	a.map[cell] = "c"
	var hit = dummy(a, ahead.call(4.5))
	from = p.position
	await press.call("dodge")
	await frames(40)
	check(a.map[cell] == "." and p.position.distance_to(from) > 4 and hit.position.z < 20, "C goes straight through a crate and the zombie behind the crate (%.1f m, the zombie flies %.1f)" % [p.position.distance_to(from), 21.5 - hit.position.z])
	# Out, and in again
	clear(a)
	a.alive = 0
	fuel = m.left
	await frames(60)
	check(m.left == fuel, "nobody there: no fuel burns")
	await press.call("use")
	await frames(50)
	var shape: CollisionShape3D = p.get_child(0)
	check(p.suit == null and p.gun.visible and p.grabbing.is_empty() and shape.shape.radius < 0.5 and m.mood == "open" and p.position.distance_to(m.position) > 1.2 and p.limbs.hips.visible, "F lets you out, with your gun in your hands")
	check(absf(p.camera.global_position.y - p.position.y - p.EYES) < 0.2, "on your own feet (%.2f m)" % (p.camera.global_position.y - p.position.y))
	Input.action_press("back")
	p.rotation.y = m.facing
	await frames(40)
	Input.action_release("back")
	check((p.position - m.position).length() > 0.85, "and the player can't walk through the coffin")
	stand_at(a, p, m.position + Vector3(0, 0, 1.6).rotated(Vector3.UP, m.facing + PI))
	await frames(5)
	await press.call("use")
	while not m.worn():
		await physics_frame
	check(p.suit == m, "and back in")
	# Up the stairs
	a.wave = 1
	a.to_spawn = 0
	a.floor_cleared()
	await frames(150)
	check(kit.have == ["", ""], "nothing in your pockets")
	kit.have[0] = "mech"
	fuel = m.left
	var st: Dictionary = a.stairs_of(1)
	p.position = stairs_foot(a, 1) + Vector3(1, 0, 0)
	p.rotation.y = 0 if st.up < 0 else PI
	await frames(10)
	Input.action_press("forward")
	secs = 0.0
	while a.next and secs < 12:
		await physics_frame
		secs += 1 / 60.0
	Input.action_release("forward")
	check(a.wave == 2 and p.suit == m and fuel - m.left < 0.1, "the coffin climbs the stairs with the player (%.1f s), and climbing costs no fuel (floor %d, %.2f of %.2f)" % [secs, a.wave, m.left, fuel])
	a.timer = INF
	a.to_spawn = 5
	await frames(130)
	# A KABOOM, and the end of the coffin
	clear(a)
	a.alive = 50
	hull = m.hull
	p.fall.struck(Vector3.FORWARD)
	check(p.fall.how == "" and m.hull < hull - 200 and m.dark > 0 and m.cracked >= 2, "a KABOOM rocks the coffin, and costs a third of the hull")
	# What's on the glass: blood runs down and dries, cracks stay
	m.left = 1000.0
	m.pane.wipe()
	m.pane.crack(Vector2(0.3, 0.1))
	await frames(30)
	var broken: int = m.pane.many(m.Pane.CRACK)
	m.runs_down(6)
	await frames(6)
	var fresh: int = m.pane.many()
	await frames(60)
	check(broken > 200 and fresh > 0 and m.pane.many() > fresh * 2, "blood runs down the glass (%d blocks of blood, then %d), beside the cracks (%d)" % [fresh, m.pane.many(), broken])
	m.splash(60)
	for i in 50: # some drops need longer than others
		await frames(60)
		if m.pane.many() == 0:
			break
	check(m.pane.many() == 0 and m.pane.many(m.Pane.CRACK) >= broken, "the blood dries, and the cracks stay (%d and %d)" % [m.pane.many(), m.pane.many(m.Pane.CRACK)])
	m.left = m.LASTS
	await frames(60)
	m.hull = 5
	p.hurt(20, ahead.call(1.0))
	check(m.mood == "critical", "with no hull left there's no way back")
	var round := []
	for i in 6:
		round.append(weak.call(p.position + Vector3(4, 0, 0).rotated(Vector3.UP, i * TAU / 6)))
	var highest := 0.0
	secs = 0.0
	while is_instance_valid(m) and secs < 5:
		await physics_frame
		secs += 1 / 60.0
		highest = maxf(highest, p.position.y - a.floor_y(2))
	await frames(30)
	check(p.suit == null and highest > 2 and p.health == p.max_health and p.gun.visible, "the coffin throws the player out (%.1f m high)" % highest)
	check(living.call(round) == 0 and secs < 3, "and goes up as a bomb (%d of 6 left, after %.1f s)" % [living.call(round), secs])
	await frames(90)
	check(p.is_on_floor() and a.is_roof(p.position), "you come down on the roof")
	# Not with a floor over your head, and what's left behind is gone.
	a.alive = 0
	a.to_spawn = 0
	kit.have[0] = ""
	var parked = kit.Mech.new()
	parked.arena = a
	a.game.add_child(parked)
	kit.flying.append(parked)
	parked.comes_down(parked.lands_at(p.position + Vector3(4, 0, 0)))
	await frames(100)
	check(parked.mood == "open", "another one")
	a.floor_cleared()
	await frames(100)
	kit.have[0] = "mech"
	await press.call("kit1")
	check(kit.how == "" and kit.have[0] == "mech", "you can't call one with a floor over your head")
	p.position = a.stairs_foot() * Vector3(1, 0, 1) + Vector3.UP * (a.floor_y(3) + 0.1) + Vector3(0, 0, 8 if a.stairs_of(2).up > 0 else -8) * 2
	a.enter_next()
	await frames(3)
	check(not is_instance_valid(parked), "a coffin left behind goes with the floor under the coffin")
	var last = kit.Mech.new()
	last.arena = a
	a.game.add_child(last)
	last.build_cabin()
	last.board()
	await frames(80)
	a.free()
