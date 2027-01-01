extends "res://test/test_fps.gd"
# What the gunsmith puts on guns.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_fits.gd -- fits

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["fits"]:
			var a: Node3D = await new_game(true)
			a.timer = INF
			clear(a)
			await extras(a, a.player)
			clear(a)
			await attachments(a, a.player)
			var had: int = a.player.bought.size()
			a.Guns.made.erase(["pyre alone", 2])
			a.Guns.ready_alone("pyre", 2) # and the game starts over before the other thread is done
			a.free()
			a = await new_game(true)
			check(had > 20 and a.player.bought.is_empty(), "a new run starts without any attachments (%d before)" % had)
			a.Guns.ready_alone("pyre", 2)
			await frames(10)
			check(a.Guns.ready_alone("pyre", 2), "and the wall gets everything that wasn't finished when the last run ended")
			a.free()
		_: check(false, "pass fits after --")
	await finish()

func attachments(a, p) -> void:
	for id: String in a.Guns.ALL:
		check(a.Guns.FITS.values().any(func(f): return f.gun == id) or id not in ["pistol", "sawed_off", "revolver"], "there's something for the %s" % id)
	for fit: String in a.Guns.FITS: # every attachment on every gun the attachment is for, at every level
		for level in 3:
			var g: Dictionary = a.Guns.make(a.Guns.FITS[fit].gun, level, fit)
			var model: Node3D = a.Guns.model(g.id, level, true, fit)
			check(model.get_child_count() > 2 and g.stats.damage > 0, "%s goes on the %s" % [fit, g.stats.name])
			model.free()
			for line in a.Guns.about(g.id, level, fit):
				var wide: float = a.hud.plain.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
				if wide > a.hud.BESIDE:
					check(false, "'%s' fits beside the menu (%d)" % [line, wide])

	# The switch
	await with(a, p, "switch")
	var before: int = p.weapon().ammo
	Input.action_press("shoot")
	await frames(60)
	Input.action_release("shoot")
	check(before - p.weapon().ammo >= 8, "the switch makes a pistol fire for as long as the player holds the trigger (%d in a second)" % (before - p.weapon().ammo))

	# The bell
	await with(a, p, "bell")
	var near_one = dummy(a, Vector3(18, 0, 9))
	near_one.speed = 2.0
	near_one.attack = 0.0
	await frames(30)
	p.weapon().ammo = 2
	p.shots.shoot(p.weapon())
	await frames(3)
	check(near_one.harks <= 0, "the bell waits for the last round")
	p.shots.shoot(p.weapon())
	await frames(25)
	var stood: Vector3 = near_one.position
	await frames(60)
	check(near_one.harks > 0 and near_one.position.distance_to(stood) < 0.1, "and then the bell stops the zombies on the spot (%.2f m)" % near_one.position.distance_to(stood))
	await frames(150)
	check(near_one.harks <= 0 and near_one.position.distance_to(stood) > 0.3, "for a while")

	# Fanning the hammer
	await with(a, p, "fanning")
	p.weapon().ammo = 6
	Input.action_press("shoot")
	await frames(40)
	Input.action_release("shoot")
	check(p.weapon().ammo <= 1, "you empty a revolver in no time from the hip (%d left)" % p.weapon().ammo)
	check(p.smith.busy(), "with your left hand on the hammer")
	await with(a, p, "fanning")
	Input.action_press("aim")
	await frames(30)
	Input.action_press("shoot")
	await frames(40)
	Input.action_release("shoot")
	Input.action_release("aim")
	check(p.weapon().ammo == 5 and p.shots.scatter(p.weapon().stats) < 0.001, "but down the sights the gun fires one careful shot (%d left)" % p.weapon().ammo)

	# The devil's chamber
	await with(a, p, "cursed")
	check(p.weapon().black in range(1, 7), "one round in the drum is cursed (%d)" % p.weapon().black)
	p.weapon().black = 5
	var hurts := []
	for k in 3:
		clear(a)
		var there = dummy(a, Vector3(18, 0, 8))
		await frames(2)
		aim(p, there.pieces[0].mesh.global_position)
		p.shots.shoot(p.weapon())
		hurts.append(100000 - there.health)
	check(hurts[1] > hurts[0] * 5 and hurts[2] < hurts[0] * 2, "and hits six times as hard, once %s" % [hurts])
	p.weapon().ammo = 0
	await frames(60 * 3)
	check(p.weapon().ammo == 6 and p.weapon().black > 0, "the next drum has another (%d)" % p.weapon().black)

	# Taped magazines
	await with(a, p, "tape")
	var took := []
	for k in 3:
		p.weapon().ammo = 0
		await frames(2)
		took.append(p.reload_time)
		await frames(int(p.reload_time * 60) + 4)
	check(took[0] < 0.9 and took[1] > 1.7 and took[2] < 0.9 and p.weapon().ammo == p.weapon().stats.mag, "with two magazines taped together, every other reload is a flick %s" % [took])

	# The pillow
	await with(a, p, "pillow")
	var hunter = dummy(a, Vector3(18, 0, 10))
	hunter.speed = 2.0
	hunter.attack = 0.0
	await frames(60)
	var came: float = 10.0 - hunter.position.z
	aim(p, hunter.pieces[0].mesh.global_position)
	p.shots.shoot(p.weapon())
	check(came > 0.8 and hunter.lost > 2, "a zombie hit through the pillow loses the player")
	var most := 0.0
	for k in 120:
		await physics_frame
		most = maxf(most, absf(angle_difference(hunter.rotation.y, atan2(hunter.position.x - p.position.x, hunter.position.z - p.position.z))))
	check(most > 0.3 or hunter.position.distance_to(p.position) > 7, "and goes off somewhere else (turned %.1f)" % most)
	await frames(60)
	check(hunter.lost <= 0, "but not for good")

	# The spike
	await with(a, p, "bayonet")
	var first = dummy(a, Vector3(18, 0, 5.8))
	var second = dummy(a, Vector3(18.1, 0, 6.3))
	var beside = dummy(a, Vector3(20, 0, 5))
	await frames(2)
	p.blows.melee()
	await frames(14)
	check(100000 - first.health >= 200 and 100000 - second.health >= 200 and beside.health == 100000, "the spike goes through two, further than a butt reaches (%d, %d)" % [100000 - first.health, 100000 - second.health])
	check(p.weapon().bloody > 0, "and is bloody")
	await with(a, p, "bayonet")
	var in_the_way = dummy(a, Vector3(18, 0, 9))
	Input.action_press("forward")
	Input.action_press("sprint")
	await frames(60)
	Input.action_release("forward")
	Input.action_release("sprint")
	check(in_the_way.health <= 100000 - 200, "the player can run zombies through (%d)" % (100000 - in_the_way.health))

	# The urn
	await with(a, p, "urn")
	p.smith.use(p.weapon())
	await frames(3)
	check(get_nodes_in_group("lobs").is_empty(), "an empty urn goes nowhere")
	for k in 8:
		var one = dummy(a, Vector3(18 + k * 0.4, 0, 9))
		one.hurt(1000000)
	check(p.weapon().ash == 8 and p.smith.gauge()[1] == 1, "eight dead fill the urn")
	clear(a)
	await frames(40)
	var around := range(3).map(func(k): return dummy(a, Vector3(17 + k, 0, 15)))
	aim(p, Vector3(18, 0.8, 15))
	Input.action_press("gadget")
	await frames(2)
	Input.action_release("gadget")
	check(get_nodes_in_group("lobs").size() == 1 and p.weapon().ash == 0, "G fires the urn")
	await frames(60)
	check(around.all(func(e): return e.health < 100000 - 350), "and the urn breaks among the zombies %s" % [around.map(func(e): return 100000 - e.health)])
	check(around.any(func(e): return e.lost > 0 or e.parts), "and the zombies can't see")

	await fire_and_ropes(a, p)

func fire_and_ropes(a, p) -> void:
	# Fire
	await with(a, p, "dragon")
	var burnt = dummy(a, Vector3(18, 0, 7))
	var away = dummy(a, Vector3(26, 0, 12))
	await frames(2)
	aim(p, burnt.pieces[0].mesh.global_position)
	p.shots.shoot(p.weapon())
	await frames(2)
	var at_once: int = 100000 - burnt.health
	await frames(200)
	check(at_once == 100000 or at_once > 0 and 100000 - burnt.health > at_once + 100, "dragon's breath burns on (%d, then %d)" % [at_once, 100000 - burnt.health])
	burnt = dummy(a, Vector3(18, 0, 8)) # a whole one
	var next_to = dummy(a, Vector3(18.8, 0, 8.2))
	p.smith.light(burnt, 5.0, 20)
	await frames(300)
	check(next_to.health < 100000 and away.health == 100000, "and the fire catches on a zombie beside the burning zombie")
	await frames(60 * 10)
	check(p.smith.fires.is_empty(), "until the fire is out")
	await with(a, p, "dragon")
	for k in 5: # weak zombies, to see the zombies die of the fire
		var weak = dummy(a, Vector3(16 + k * 0.9, 0, 7))
		weak.health = 60
		p.smith.light(weak, 4.0, 20)
	await frames(200)
	check(get_nodes_in_group("enemies").is_empty(), "the zombies die of the fire")
	clear(a)
	for kind: String in ["leech", "crow", "floater", "gargoyle", "brute", "hurler"]: # everybody burns
		var any = dummy(a, Vector3(18, 0, 8), kind)
		p.smith.light(any, 1.5, 20)
		await frames(130)
		check(not is_instance_valid(any) or any.health < 100000 or any.get("crust") != null, "a %s burns too" % kind)
		clear(a)
	await with(a, p, "pyre")
	var lit = dummy(a, Vector3(18, 0, 9))
	await frames(2)
	aim(p, lit.pieces[0].mesh.global_position)
	p.draw = 1.0
	p.shots.shoot(p.weapon())
	await frames(20)
	check(p.smith.fires.size() > 0, "burning arrows set zombies on fire")
	await with(a, p, "pyre")
	p.camera.rotation.x = -0.35
	p.draw = 1.0
	p.shots.shoot(p.weapon())
	await frames(20)
	var arrow = get_nodes_in_group("arrows")[-1]
	var walks_in = dummy(a, arrow.global_position * Vector3(1, 0, 1))
	await frames(20)
	check(p.smith.fires.any(func(f): return f[0] == walks_in), "and a burning arrow in the floor burns a zombie that walks into the fire")

	# Crow feathers
	for fit: String in ["feathers", "pyre"]:
		await with(a, p, fit)
		var heads := range(3).map(func(k): return dummy(a, Vector3(18 + [2.0, -1.0, 1.5][k], 0, 12 + k * 5)))
		await frames(2)
		aim(p, Vector3(18, 1.6, 13))
		p.draw = 1.0
		p.weapon().stats.pierce = 5
		p.shots.shoot(p.weapon())
		await frames(50)
		var got: int = heads.filter(func(e): return e.health < 100000).size()
		check(got >= 2 if fit == "feathers" else got <= 1, "%s: %d of three heads in the wrong place" % [fit, got])

	# Dynamite
	await with(a, p, "dynamite")
	var crowd := range(4).map(func(k): return dummy(a, Vector3(17 + k * 0.8, 0, 9)))
	await frames(2)
	aim(p, crowd[1].pieces[0].mesh.global_position)
	p.shots.shoot(p.weapon())
	await frames(20)
	check(p.smith.charges.size() == 1 and crowd[3].health == 100000, "the fuse on a bolt burns down")
	await frames(130)
	check(p.smith.charges.is_empty() and crowd.all(func(e): return e.health < 100000 - 150), "and then the bolt takes every zombie around along %s" % [crowd.map(func(e): return 100000 - e.health)])

	# The winch
	await with(a, p, "winch")
	var far_one = dummy(a, Vector3(18, 0, 15))
	await frames(2)
	aim(p, far_one.pieces[0].mesh.global_position)
	Input.action_press("shoot")
	await frames(90)
	Input.action_release("shoot")
	check(far_one.position.distance_to(p.position) < 4, "the winch pulls zombies to the player (%.1f m)" % far_one.position.distance_to(p.position))
	check(p.smith.rope == null, "and lets go")
	await with(a, p, "winch")
	a.box(a.level, Vector3(18, 2, 19), Vector3(6, 4, 0.5), a.stone)
	await frames(2)
	aim(p, Vector3(18, 2, 19))
	var began: float = p.position.z
	Input.action_press("shoot")
	await frames(80)
	Input.action_release("shoot")
	check(p.position.z > began + 11, "and you to a wall (%.1f m)" % (p.position.z - began))
	await frames(40)
	check(p.is_on_floor() and p.smith.haul == Vector3.ZERO, "where you're on your feet again")
	await with(a, p, "winch")
	aim(p, Vector3(18, 2, 19))
	Input.action_press("shoot")
	await frames(24)
	var pulled: bool = p.smith.haul != Vector3.ZERO
	p.fall.knock_down(Vector3.RIGHT)
	await frames(20)
	var down_at: float = p.position.z
	await frames(40)
	check(pulled and absf(p.position.z - down_at) < 2.5, "the winch lets go when the player is knocked down (%.1f m)" % (p.position.z - down_at))
	Input.action_release("shoot")
	p.fall.helped_up()
	for k in 60 * 12: # until you're on your feet
		await physics_frame
		if p.fall.how == "":
			break
	await with(a, p, "winch")
	aim(p, Vector3(18, 2, 19))
	await click()
	await frames(30)
	check(p.smith.rope == null and p.position.z < 4, "a click only shoots")

	await current_and_saws(a, p)

func current_and_saws(a, p) -> void:
	# The battery
	await with(a, p, "battery")
	var wired := range(2).map(func(k): return dummy(a, Vector3(17 + k * 3, 0, 9)))
	var free_one = dummy(a, Vector3(18.5, 0, 9.5))
	await frames(2)
	aim(p, wired[0].pieces[0].mesh.global_position)
	p.shots.shoot(p.weapon())
	await frames(40)
	var alone: int = wired[0].health
	await frames(30)
	check(wired[0].health == alone, "one live nail does nothing")
	aim(p, wired[1].pieces[0].mesh.global_position)
	p.shots.shoot(p.weapon())
	await frames(90)
	check(wired[0].health < alone - 60 and wired[1].health < 100000 - 100 and free_one.health == 100000, "but with two nailed zombies, current jumps between the two (%d and %d)" % [alone - wired[0].health, 100000 - wired[1].health])
	await frames(60 * 8)
	check(p.smith.live.is_empty(), "until the nails are dead")

	# The lid
	await with(a, p, "lid")
	p.safe = 0
	p.hurt(40, p.position - p.basis.z * 2)
	var ahead: int = p.max_health - p.health
	p.health = p.max_health
	p.safe = 0
	p.hurt(40, p.position + p.basis.z * 2)
	check(ahead < 16 and p.max_health - p.health == 40, "a coffin lid stops most of a blow from ahead (%d), and none from behind" % ahead)

	# The grinder
	await with(a, p, "grinder")
	var close_one = dummy(a, Vector3(18, 0, 4.7))
	var further = dummy(a, Vector3(18, 0, 7))
	p.camera.rotation.x = 1.4 # so no bullet hits the zombies
	Input.action_press("shoot")
	await frames(80)
	check(close_one.health < 100000 - 300 and further.health == 100000, "saw blades tear up who's close (%d)" % (100000 - close_one.health))
	var cut := func() -> bool: return range(2, 6).any(func(i: int) -> bool: return close_one.pieces[i].has("gone"))
	for i in 60 * 3: # the blades pick the part by chance
		if cut.call():
			break
		await physics_frame
	Input.action_release("shoot")
	check(cut.call(), "and take limbs off")
	await with(a, p, "harness")
	check(p.weapon().stats.walk > 0.8 and p.heft < 0.8, "the harness carries the minigun for you")

	await wonders(a, p)

func wonders(a, p) -> void:
	# The weather vane
	await with(a, p, "vane")
	var losses := []
	for k in 4:
		clear(a)
		var under = dummy(a, Vector3(18, 0, 10))
		await frames(2)
		aim(p, under.pieces[0].mesh.global_position)
		p.shots.shoot(p.weapon())
		await frames(20)
		losses.append(100000 - under.health)
	check(losses[3] > losses[0] * 2.5 and losses[2] == losses[0], "every fourth shot of the tesla comes out of the sky %s" % [losses])

	# The jar
	await with(a, p, "jar")
	var target = dummy(a, Vector3(18, 0, 10))
	await frames(2)
	aim(p, target.pieces[0].mesh.global_position)
	await click()
	await frames(10)
	var one: int = 100000 - target.health
	check(p.weapon().ammo == 9 and one > 200, "a click is one shot from the jar (%d, %d left)" % [one, p.weapon().ammo])
	await frames(50)
	Input.action_press("shoot")
	await frames(100)
	check(p.weapon().ammo == 9 and p.smith.jar == 4, "holding on fills the jar")
	Input.action_release("shoot")
	await frames(6)
	check(p.weapon().ammo == 5 and 100000 - target.health - one > one * 5, "and four go off as one (%d)" % (100000 - target.health - one))

	# The mill
	await with(a, p, "teeth")
	var floats := range(3).map(func(k): return dummy(a, Vector3(17 + k, 0, 9)))
	await frames(2)
	aim(p, Vector3(18, 1, 9))
	p.shots.shoot(p.weapon())
	await frames(100)
	check(p.caught.size() >= 2 and floats.all(func(e): return e.health < 100000 - 200), "what floats is ground up %s" % [floats.map(func(e): return 100000 - e.health)])
	p.caught.clear()
	clear(a)
	for e in get_nodes_in_group("bodies"):
		e.free()
	await frames(30)
	var bomb = a.carriers.lays("bomb", Transform3D(Basis(), Vector3(18, 0.4, 9)), Vector3.ZERO)
	await frames(20)
	aim(p, bomb.position)
	p.shots.shoot(p.weapon())
	await frames(40)
	check(p.caught == [bomb] and bomb.mood == "held", "the grinder grinds on a warhead as well (%s, %s)" % [bomb.mood, p.caught])
	await frames(80)
	check(not is_instance_valid(bomb) or bomb.mood == "up", "until that has had enough")
	if is_instance_valid(bomb):
		bomb.queue_free()
	p.caught.clear()

	# The gravestone
	await with(a, p, "stone")
	aim(p, Vector3(18, 1, 11))
	p.shots.shoot(p.weapon())
	await frames(40)
	check(p.smith.stone != null and p.smith.stone.position.distance_to(p.camera.global_position) < 4.5, "with nobody there, the gravity gun has a gravestone")
	var in_line := range(3).map(func(k): return dummy(a, Vector3(18, 0, 9 + k * 2)))
	await frames(2)
	var spent: int = p.weapon().ammo
	p.cooldown = 0
	p.shots.shoot(p.weapon())
	await frames(40)
	check(in_line.all(func(e): return e.health <= 100000 - 500) and p.weapon().ammo == spent, "which goes through all the zombies %s" % [in_line.map(func(e): return 100000 - e.health)])
	await frames(120)
	check(p.smith.stone == null and p.smith.flying.is_empty(), "and breaks")
	p.shots.shoot(p.weapon())
	await frames(10)
	p.guns.append(a.Guns.make("pistol"))
	p.loadout.equip(1)
	await frames(3)
	check(p.smith.stone == null, "the stone drops when the player takes another gun")

	# The scythe on a chain
	await with(a, p, "tether")
	var reached := range(3).map(func(k): return dummy(a, Vector3(17.6 + k * 0.5, 0, 8 + k * 2.5)))
	await frames(40)
	p.drawn = 9.0
	Input.action_press("aim")
	await frames(2)
	Input.action_release("aim")
	check(p.smith.sickle != null, "right click throws the scythe")
	var looks := []
	var mouse := func(by: Vector2) -> void:
		var e := InputEventMouseMotion.new()
		e.screen_relative = by
		p._unhandled_input(e)
	a.playing = true
	for side: int in [1, -1]: # all the way round, first slowly and then in one go
		for k in 30:
			mouse.call(Vector2(side * 40, side * 20))
		mouse.call(Vector2(side * 3000, side * 1500))
		looks.append([absf(angle_difference(p.rotation.y, PI)), absf(p.camera.rotation.x)])
	check(looks.all(func(l): return l[0] > 0.3 and l[0] < 0.75 and l[1] < 0.75), "and the player can't turn away from the scythe while the scythe is out there %s" % [looks])
	p.rotation.y = PI
	p.camera.rotation.x = 0
	Input.action_press("shoot")
	await frames(10)
	check(p.blows.slash > 1, "and the player can't cut with the scythe until the scythe is back")
	Input.action_release("shoot")
	await frames(110)
	check(p.smith.sickle == null and reached.all(func(e): return e.health < 100000 - 300), "the scythe cuts every zombie on the way and comes back %s" % [reached.map(func(e): return 100000 - e.health)])
	mouse.call(Vector2(700, 0))
	check(absf(angle_difference(p.rotation.y, PI)) > 0.8, "and then you turn as you like")

	# Incense
	await with(a, p, "censer")
	p.cooldown = 0
	p.shots.shoot(p.weapon())
	await frames(20)
	var coughs = dummy(a, Vector3(18, 0, 5.2))
	await frames(90)
	check(p.smith.clouds.size() == 1 and coughs.health < 100000 and coughs.lost > 0, "the smoke left behind chokes zombies (%d)" % (100000 - coughs.health))
	await frames(60 * 5)
	check(p.smith.clouds.is_empty(), "and blows away")

	# Snow
	await with(a, p, "snow")
	var cold_zombies := range(4).map(func(k): return dummy(a, Vector3(16.5 + k, 0, 7)))
	var too_far = dummy(a, Vector3(18, 0, 15))
	Input.action_press("shoot")
	await frames(100)
	Input.action_release("shoot")
	check(cold_zombies.all(func(e): return e.frozen > 0 or e.health < 99000) and too_far.cold <= 0, "a blizzard freezes everyone in front of you, close up %s" % [cold_zombies.map(func(e): return snappedf(e.frozen, 0.1))])

	# Ice
	await with(a, p, "ice")
	Input.action_press("shoot")
	for k in 60:
		aim(p, Vector3(18 + sin(k * 0.35) * 1.1, 0, 6.5 + k * 0.03))
		await physics_frame
	Input.action_release("shoot")
	check(p.smith.glazed.size() > 0, "the freeze ray leaves ice on the floor (%d)" % p.smith.glazed.size())
	var skater = dummy(a, Vector3(18, 0, 10.5))
	skater.speed = 3.0
	var fell := false
	for k in 150:
		await physics_frame
		fell = fell or not skater.parts.is_empty()
	check(fell and skater.health > 0, "and zombies slip on the ice")
	clear(a)
	await frames(60 * 15)
	check(p.smith.glazed.is_empty(), "until the ice melts")

# Standard attachments (sets.gd): every weapon has parts of that weapon only, one in each place, and no part ever sits where a special attachment is.
func extras(a, p) -> void:
	# The fire of a gun with a brake comes out of the ports of the brake, on both sides, and nowhere else (the user, 2026-12-31: an X of fire out of two ports on each side "makes no sense")
	for id: String in ["pistol", "smg", "revolver", "rifle"]:
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		p.loadout.add_extra(id + "_comp")
		var wrong_way := []
		for level: int in 3:
			var fire: MultiMesh = p.Fire.shape(id, level, Color.WHITE, p.fire.ports)
			for n in fire.instance_count:
				var at: Vector3 = fire.get_instance_transform(n).origin
				if absf(at.x) > 0.1 and at.z < 0.35 and not fire.has_meta("sign") and not p.fire.ports.any(func(port: Vector3) -> bool: return absf(at.z - port.z) < 0.09 and absf(at.y - port.y) < 0.05):
					wrong_way.append([level, at])
		check(p.fire.ports.size() == 2 and wrong_way.is_empty(), "the fire of the %s comes out of the two ports on each side %s" % [id, wrong_way])
	var E = a.Guns.Extras
	var wrong := []
	var few := []
	for id: String in a.Guns.ALL:
		var plain: Dictionary = a.Guns.make(id).stats
		var specials: Array = a.Guns.FITS.keys().filter(func(f): return a.Guns.FITS[f].gun == id)
		var set: Array = E.Sets.of(id)
		if specials.size() != 2 or set.size() < 5 or set.size() > 8 or set.map(func(q): return E.ALL[q].name).any(func(n): return set.filter(func(q): return E.ALL[q].name == n).size() > 1):
			few.append([id, specials, set])
		for part: String in set:
			var one: Dictionary = E.ALL[part]
			var stats: Dictionary = a.Guns.make(id, 0, "", {one.place: part}).stats
			var keys: Array = one.get("times", {}).keys() + one.get("sets", {}).keys()
			if not keys and not one.has("light") or keys.any(func(key: String) -> bool: return key != "kick" and (not plain.get(key) or stats[key] == plain[key])):
				wrong.append([part, keys.map(func(key: String) -> Array: return [key, plain.get(key), stats.get(key)])])
			for special: String in specials:
				var both: Dictionary = a.Guns.make(id, 0, special, {one.place: part})
				if both.extras.is_empty() != (one.place in a.Guns.FITS[special].takes):
					wrong.append([part, special])
	check(few.is_empty(), "every weapon has two special attachments and five to eight parts that only this weapon has %s" % [few])
	check(wrong.is_empty(), "every part changes the weapon, and no part shares a place with a special attachment %s" % [wrong])
	# Every part is on the gun, at every level, as a child that friends' machines count in the same order
	var lost := []
	for id: String in a.Guns.ALL:
		for level in 3:
			var all := {}
			for part: String in E.Sets.of(id):
				if E.ALL[part].place not in all:
					all[E.ALL[part].place] = part
			p.guns.assign([a.Guns.make(id, level, "", all)])
			p.loadout.equip(0)
			await frames(2)
			var worn: Dictionary = p.weapon().extras
			if worn.size() != all.size() - int(p.weapon().stats.has("dual") and all.values().any(func(part: String) -> bool: return E.ALL[part].has("hold"))):
				lost.append([id, level, "parts gone", worn])
			for gun: Node3D in p.hands:
				if worn.values().any(func(part: String) -> bool: return not gun.has_node(part)):
					lost.append([id, level])
			if p.extras.lamps.size() != p.hands.size() or not p.extras.lamps.all(func(l: Light3D) -> bool: return l.is_visible_in_tree()):
				lost.append([id, level, "no light"])
	check(lost.is_empty(), "every part is on every weapon, and the flashlight is lit %s" % [lost])
	# Two barrels, so two long barrels and two choke tubes
	for part: String in ["sawed_off_long", "sawed_off_choke"]:
		check(E.ALL[part].boxes.any(func(b): return absf(b[1].x + 0.0265) < 0.001) and E.ALL[part].boxes.any(func(b): return absf(b[1].x - 0.0265) < 0.001), "%s: one for each barrel" % part)
	# A bigger magazine goes on with the slant of the gun's own magazine, right where that magazine ends
	var askew := []
	for part: String in ["pistol_mag", "pistol_quick", "rifle_mag", "rifle_quick", "smg_quick", "minigun_crate"]:
		var foot: Array = E.Sets.foot_of_mag(E.ALL[part].gun)
		var turn: Vector3 = foot[4] if foot.size() > 4 else Vector3.ZERO
		var top: Vector3 = foot[2] - Basis.from_euler(turn).y * foot[1].y / 2
		if E.ALL[part].boxes.any(func(b): return b[4] != turn) or E.ALL[part].boxes.map(func(b): return b[1].distance_to(top)).min() > 0.06:
			askew.append([part, turn, top])
	check(askew.is_empty(), "a bigger magazine follows the slant of the grip %s" % [askew])
	# The left hand holds the foregrip, on every gun, but for the time of a reload
	var loose := []
	for part: String in E.ALL.keys().filter(func(q): return E.ALL[q].has("hold")):
		var id: String = E.ALL[part].gun
		p.guns.assign([a.Guns.make(id, 0, "", {E.ALL[part].place: part})])
		p.loadout.equip(0)
		await frames(50)
		var left: Node3D = p.hands[0].get_node("left")
		if left.position.distance_to(E.ALL[part].hold) > 0.02 or not left.get_node("rest").visible:
			loose.append([id, left.position])
		if id in ["pistol", "smg", "rifle"]:
			p.weapon().ammo = 1
			Input.action_press("reload")
			await frames(2)
			Input.action_release("reload")
			var furthest := 0.0
			for i in int(p.weapon().stats.reload * 60) + 20:
				await physics_frame
				await process_frame
				furthest = maxf(furthest, left.position.distance_to(E.ALL[part].hold))
			if furthest < 0.12 or left.position.distance_to(E.ALL[part].hold) > 0.02:
				loose.append([id, "reload", furthest, left.position])
	check(loose.is_empty(), "the left hand holds the foregrip on every gun, and leaves the foregrip only to reload %s" % [loose])
	# At the bench no arm ever crosses the other arm, for no part of no gun, and the hand that works has the part (the user, 2026-12-31)
	clear(a)
	var Bench: GDScript = load("res://game/bench.gd")
	var crossed := []
	var empty_handed := []
	var both := 0
	var passed := 0
	for id: String in a.Guns.ALL.keys().filter(func(q: String) -> bool: return not E.Sets.of(q).is_empty()):
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		p.position = Vector3(18, 0, 3)
		p.rotation.y = PI
		p.camera.rotation.x = 0
		var table = a.yard.stand("bench", "", Vector3(18, 0, 4.55), PI, 0.0)
		for k in 90:
			await frames(2)
			if a.shop == table and table.racks.size() > 5:
				break
		table.use()
		await frames(34)
		var works = p.holds.on.get("bench")
		if not works:
			crossed.append([id, "no bench"])
			continue
		table.fills()
		for part: String in Bench.all_for(p.weapon()):
			works.goes = part
			works.next_job()
			both += int(works.job.two)
			passed += int(works.job.over > 0)
			var far := 9.0
			for k in 60:
				if works.job.is_empty():
					break
				works.show_at(Vector3.ZERO, 0.04)
				if works.job and works.how_far() > works.TAKES + 0.1:
					var at: Vector3 = p.camera.global_transform.affine_inverse() * (works.job.node.global_transform * works.job.middle)
					far = minf(far, minf(p.grabbing[0].position.distance_to(at), p.grabbing[1].position.distance_to(at)) if not works.job.two else 0.0)
				if p.grabbing[0].position.x < p.grabbing[1].position.x + 0.03:
					crossed.append([part, works.how_far() if works.job else 0.0, p.grabbing[0].position, p.grabbing[1].position])
			if far > 0.09:
				empty_handed.append([part, far])
		p.holds.drop("bench")
		table.free()
		await frames(2)
	check(crossed.is_empty(), "at the bench the right hand is always right of the left hand %s" % [crossed.slice(0, 5)])
	check(empty_handed.is_empty() and both > 3 and passed > 3, "a hand has every part, %d parts take both hands, and %d go from hand to hand %s" % [both, passed, empty_handed.slice(0, 5)])
	# At the bench
	clear(a)
	p.bought.clear()
	p.guns.assign([a.Guns.make("rifle", 0, "urn")])
	p.loadout.equip(0)
	var special: String = p.weapon().fit
	p.position = Vector3(18, 0, 3)
	p.rotation.y = PI
	p.camera.rotation.x = 0
	var bench = a.yard.stand("bench", "", Vector3(18, 0, 4.55), PI, 0.0)
	await frames(60)
	a.cash = 10000
	check(a.shop == bench and "Work on your" in bench.prompt(), "F at the bench is for the gun in your hands (%s)" % bench.prompt())
	bench.use()
	await frames(40)
	var work = p.holds.on.get("bench")
	check(work and is_instance_valid(work.gun) and p.hands_full() and work.marks.size() == 5, "the gun lies on the bench, and five places glow")
	var pick := func(part: String) -> void:
		var r: Dictionary = bench.racks.filter(func(rack): return rack.id == part)[0]
		aim(p, bench.to_global(Vector3(r.at.x, r.at.y, bench.BOARDS + 0.05)))
		await frames(4)
		if bench.item != part:
			wrong.append([part, bench.item])
		p.holds.on.bench.use()
		await frames(114)
	for part: String in ["rifle_laser", "rifle_mag", "rifle_foregrip", "rifle_cheek"]:
		var cash: int = a.cash
		await pick.call(part)
		if a.cash != cash - E.ALL[part].price or p.weapon().extras.get(E.ALL[part].place, "") != part:
			wrong.append([part, a.cash, p.weapon().extras])
	check(wrong.is_empty() and p.weapon().fit == special and p.weapon().extras.size() == 4 and work.marks.keys() == ["muzzle"], "look at a part, F, and your hand puts the part on, beside the special attachment %s" % [wrong])
	await pick.call("rifle_comp")
	check(work.marks.is_empty() and p.weapon().extras.muzzle == "rifle_comp", "and with a part in every place nothing glows any more")
	await pick.call("rifle_comp")
	check(not p.weapon().extras.has("muzzle") and p.bought.has("rifle_comp") and work.marks.has("muzzle"), "F again takes the part off, and the part stays yours")
	var had: int = a.cash
	await pick.call("rifle_long")
	var pulls := []
	var r: Dictionary = bench.racks.filter(func(rack): return rack.id == "rifle_comp")[0]
	aim(p, bench.to_global(Vector3(r.at.x, r.at.y, bench.BOARDS + 0.05)))
	await frames(4)
	work.use()
	# The player looks at what the hand is about to do (the user, 2026-12-31): how many degrees the eyes are off the board or the gun, at the worst
	var off := {}
	var looks := func(what: String, at: Vector3) -> void:
		off[what] = maxf(off.get(what, 0.0), rad_to_deg((at - p.camera.global_position).angle_to(-p.camera.global_basis.z)))
	for i in 180: # what the hand has, and what is on the gun meanwhile
		var now := [work.job.get("part", ""), work.job.get("off", false), p.weapon().extras.get("muzzle", "")]
		if not pulls or pulls[-1] != now:
			pulls.append(now)
		await process_frame
		if not work.job:
			continue
		var u: float = work.how_far()
		if u > work.BRINGS + 0.16 and u < work.TURNS: # the hand works on the gun
			looks.call("off the gun" if work.job.off else "onto the gun", work.job.node.global_transform * work.job.middle)
		elif absf(u - work.TAKES) < 0.06: # the hand is at the board
			looks.call("back to the board" if work.job.off else "from the board", work.on_board(work.job.part).gun.global_position)
	check(off.size() == 4 and off.values().max() < 12, "the eyes go down to the gun and up to the board before the hand does (degrees off at the worst: %s)" % [off])
	check(pulls == [["rifle_long", true, ""], ["rifle_comp", false, ""], ["", false, "rifle_comp"]], "the hand first takes the old part off, and then puts the new part on: never one part over the other %s" % [pulls])
	check(a.cash == had - E.ALL.rifle_long.price and p.weapon().extras.muzzle == "rifle_comp" and p.bought.has("rifle_long"), "a part you own goes on for nothing, and the other part comes off (%d)" % (had - a.cash))
	a.cash = 10000
	pulls.clear() # the other special attachment goes where the muzzle brake is
	r = bench.racks.filter(func(rack): return rack.id == "bayonet")[0]
	aim(p, bench.to_global(Vector3(r.at.x, r.at.y, bench.BOARDS + 0.05)))
	await frames(4)
	work.use()
	for i in 260:
		if work.job and (not pulls or pulls[-1] != [work.job.part, work.job.off]):
			pulls.append([work.job.part, work.job.off])
		await physics_frame
	check(pulls == [["urn", true], ["rifle_comp", true], ["bayonet", false]] and p.weapon().fit == "bayonet" and not p.weapon().extras.has("muzzle") and p.weapon().extras.size() == 4, "a special attachment comes on once the other special attachment and the part in that place are off %s" % [pulls])
	var hangs := func(part: String) -> bool:
		return bench.racks.filter(func(rack): return rack.id == part)[0].gun.visible
	check(not hangs.call("bayonet") and not hangs.call("rifle_laser") and hangs.call("urn") and hangs.call("rifle_comp"), "a special attachment on the gun leaves the wall like every other part, and what came off hangs there again")
	a.cash = 10
	await pick.call("urn")
	await frames(60)
	check(p.weapon().fit == "urn" and a.cash == 10 and hangs.call("bayonet"), "a special attachment you own goes on again for nothing (%s, $%d)" % [p.weapon().fit, a.cash])
	await pick.call("bayonet")
	await frames(60)
	check(p.weapon().fit == "bayonet" and a.cash == 10, "and so does the other special attachment (%s, $%d)" % [p.weapon().fit, a.cash])
	await pick.call("rifle_torch")
	check(p.weapon().extras.rail == "rifle_laser" and a.cash == 10, "without the money nothing happens")
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	await frames(40)
	check(not p.holds.has("bench") and not p.hands_full() and p.gun.visible and p.grabbing.is_empty(), "Space, and the gun is in your hands again")
	check(p.hands[0].has_node("rifle_laser") and p.hands[0].get_node("mag").has_node("rifle_mag"), "with every part on the gun")
	aim(p, Vector3(18, 1.5, 4.4))
	await frames(20)
	var way: Vector3 = p.aim_way()
	check(p.extras.rays[0].dot.visible and (p.extras.rays[0].dot.global_position - p.camera.global_position).normalized().angle_to(way) < 0.02, "the laser's dot lies where the next shot goes %s" % [[p.extras.rays[0].dot.visible, p.extras.rays[0].dot.global_position, p.camera.global_position, way, p.reloading, p.stowed, p.gun.visible]])
	# The gun reaches into a wall: the beam begins before the stone, still on the laser for the player's eyes, and goes along with the gun (the user, 2026-12-31)
	var stood: Vector3 = p.position
	var was_turned: float = p.rotation.y
	var wall: Dictionary = a.ray(p.camera.global_position, p.camera.global_position - p.basis.z * 30, a.WORLD)
	var beams := []
	p.position = Vector3(wall.position.x, stood.y, wall.position.z) + wall.normal * 0.42
	for turn: float in [0.0, 0.5, -0.4]:
		p.rotation.y = was_turned + turn
		for k in 12:
			p.velocity = Vector3.ZERO
			await physics_frame
		await process_frame
		var eyes: Vector3 = p.camera.global_position
		var ray_: Dictionary = p.extras.rays[0]
		var begins: Vector3 = ray_.beam.global_position + ray_.beam.global_basis.z / 2
		beams.append([ray_.beam.visible, (begins - eyes).angle_to(ray_.from.global_position - eyes), ray_.beam.global_position, a.ray(eyes, begins, a.WORLD).is_empty()])
	check(beams.all(func(b: Array) -> bool: return not b[0] or b[1] < 0.06 and b[3]) and beams[1][2].distance_to(beams[2][2]) > 0.02, "with the gun in a wall the beam still begins at the laser and goes along %s" % [beams])
	p.position = stood
	p.rotation.y = was_turned
	await frames(10)
	Input.action_press("forward")
	Input.action_press("sprint")
	p.rotation.y += PI
	await frames(40)
	var barrel: Vector3 = -p.extras.rays[0].from.global_basis.z.normalized()
	var beam: Vector3 = -p.extras.rays[0].beam.global_basis.z.normalized()
	check(barrel.angle_to(p.aim_way()) > 0.2 and beam.angle_to(barrel) < 0.03, "and while the player sprints, the laser goes where the barrel points (%.2f off the crosshair, %.3f off the barrel)" % [barrel.angle_to(p.aim_way()), beam.angle_to(barrel)])
	Input.action_release("forward")
	Input.action_release("sprint")
	p.guns[0] = a.Guns.make(p.guns[0].id, 1, p.guns[0].fit, p.guns[0].extras)
	p.loadout.equip(0)
	check(p.weapon().stats.mag > a.Guns.make("rifle", 1).stats.mag, "the parts stay on through Black Forge")
	p.loadout.add_extra("rifle_torch")
	await frames(2)
	check(p.extras.lamps.size() == 1 and p.extras.rays.is_empty(), "a flashlight takes the place of the laser")
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	await frames(2)
	check(p.extras.lamps.is_empty(), "and another gun has no light")
	# What the player has paid for in this run costs nothing for the next gun of that kind, however the player lost the first gun
	p.loadout.take("smg")
	p.loadout.take("rifle")
	p.position = Vector3(18, 0, 3)
	p.rotation.y = PI
	p.camera.rotation.x = 0
	await frames(60)
	var tags := func() -> Array: return bench.racks.filter(func(rack): return rack.tick.visible and not rack.price.visible).map(func(rack): return str(rack.id))
	var owned: Array = tags.call()
	owned.sort()
	check(p.weapon().fit == "" and p.weapon().extras.is_empty() and owned == ["bayonet", "rifle_cheek", "rifle_comp", "rifle_foregrip", "rifle_laser", "rifle_long", "rifle_mag", "rifle_torch", "urn"], "a new rifle comes bare, and the wall still knows what is yours %s" % [owned])
	a.cash = 0
	bench.use()
	await frames(40)
	work = p.holds.on.get("bench")
	for part: String in ["bayonet", "rifle_mag"]:
		await pick.call(part)
	check(p.weapon().fit == "bayonet" and p.weapon().extras == {mag = "rifle_mag"} and a.cash == 0, "and everything goes on the new rifle for nothing %s" % [[p.weapon().fit, p.weapon().extras, a.cash]])
	check(not p.bought.has("rifle_quick"), "but what the player has never bought still has a price")
	p.holds.drop("bench")
	await frames(20)
	# A pair of pistols leaves no hand for a foregrip
	p.guns.assign([a.Guns.make("pistol", 1, "", {rail = "pistol_foregrip", mag = "pistol_mag"})])
	p.loadout.equip(0)
	await frames(60)
	check(p.weapon().extras == {mag = "pistol_mag"} and bench.racks.size() == 9 and not bench.racks.any(func(rack): return rack.id == "pistol_foregrip"), "nobody sells a foregrip for a pistol in each hand")
	# Each pistol of a pair has a laser and a flashlight (the user), and nothing shines out of the holster
	p.guns.assign([a.Guns.make("pistol", 1, "", {rail = "pistol_laser"})])
	p.loadout.equip(0)
	await frames(60)
	var E2 = p.extras
	var apart: Vector3 = E2.rays[0].from.global_position - E2.rays[-1].from.global_position
	check(E2.rays.size() == 2 and E2.rays.all(func(r: Dictionary) -> bool: return r.beam.visible) and apart.length() > 0.2, "each pistol of a pair has a laser (%.2f m apart)" % apart.length())
	check(E2.rays[0].dot.global_position.distance_to(E2.rays[1].dot.global_position) < 0.05, "and both lasers meet where the next shot goes")
	p.one.away = 1.0
	E2.show()
	check(E2.rays[0].beam.visible and not E2.rays[1].beam.visible and not E2.rays[1].dot.visible, "a pistol in the holster has no laser")
	p.guns.assign([a.Guns.make("pistol", 1, "", {rail = "pistol_torch"})])
	p.loadout.equip(0)
	await frames(60)
	check(E2.lamps.size() == 2 and E2.lamps.all(func(l: Light3D) -> bool: return l.is_visible_in_tree() and l.light_projector != null), "each pistol of a pair has a flashlight, and each barrel throws a shadow in the light")
	p.one.away = 1.0
	E2.show()
	check(E2.lamps[0].visible and not E2.lamps[1].visible, "and the pistol in the holster is dark")
	p.one.away = 0.0
	# Every attachment alone on the wall, with the back on the boards, in the attachment's own place, and as big as the place allows
	var hung := []
	for id: String in a.Guns.ALL:
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		await frames(50)
		if bench.racks.size() != 2 + E.Sets.of(id).size():
			hung.append([id, bench.racks.size()])
		for rack: Dictionary in bench.racks:
			var there: AABB = a.Guns.extent(rack.gun)
			var back: float = rack.gun.position.z + there.position.z
			if absf(back - bench.BOARDS) > 0.03 and rack.id != bench.item or there.size.x > rack.wide + 0.03 or there.size.y > rack.high + 0.03 or maxf(there.size.x / rack.wide, there.size.y / rack.high) < 0.3:
				hung.append([rack.id, back, there.size])
	check(hung.is_empty(), "every attachment hangs on the wall alone, for every gun %s" % [hung])
	check(bench.racks.all(func(rack): return rack.rests), "and what nobody touches hangs still, or every lamp nearby would draw all shadows in every frame")
	# The gun on the bench lies still whatever goes on, touches nothing, and hides no price. For every gun (the user, about the pistol and the rifle)
	var B = bench.Bench
	var bad := []
	for id: String in a.Guns.ALL:
		var bare = a.Guns.make(id)
		var there: Transform3D = B.bed(id, 0).at
		for fit: String in [""] + a.Guns.FITS.keys().filter(func(f): return a.Guns.FITS[f].gun == id):
			var parts := {}
			for part: String in E.Sets.of(id):
				if E.fits_on(bare, part) and not parts.has(E.ALL[part].place):
					parts[E.ALL[part].place] = part
			p.guns.assign([a.Guns.make(id, 0, fit, E.beside(parts, fit))])
			p.loadout.equip(0)
			var one = B.new(bench)
			var takes: AABB = AABB(one.gun.transform * a.Guns.extent(one.gun).get_center(), Vector3.ZERO)
			for m: GeometryInstance3D in one.gun.find_children("*", "GeometryInstance3D", true, false):
				if m is MeshInstance3D and m.mesh is ArrayMesh and m.is_visible_in_tree():
					for v: Vector3 in m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
						takes = takes.expand(bench.global_transform.affine_inverse() * (m.global_transform * v))
			if not one.gun.transform.is_equal_approx(there) or takes.position.y < B.TOP - 0.006 or takes.end.y > 1.24 and fit != "lid" or takes.position.z < -0.13:
				bad.append([id, fit, one.gun.transform.origin - there.origin, takes])
			p.holds.drop("bench")
			await frames(1)
	check(bad.is_empty(), "every gun lies on the bench in one place, with any part, above the wood and below the prices %s" % [bad])
	# Names and prices all come at once, for both guns
	p.guns.assign([a.Guns.make("smg"), a.Guns.make("tesla")])
	p.loadout.equip(0)
	var seen := {}
	for i in 90:
		await physics_frame
		seen[bench.find_children("*", "Label3D", true, false).filter(func(l): return l.is_visible_in_tree()).size()] = true
	var after: int = bench.find_children("*", "Label3D", true, false).filter(func(l): return l.is_visible_in_tree()).size()
	p.loadout.equip(1)
	await frames(2)
	var other: int = bench.find_children("*", "Label3D", true, false).filter(func(l): return l.is_visible_in_tree()).size()
	check(seen.size() <= 3 and after > 8 and other > 8 and bench.racks.size() == 2 + E.Sets.of("tesla").size(), "the wall is empty or full, never half full, and the wall of the other gun is there at once (%s, %d, %d)" % [seen.keys(), after, other])
	# The rag
	p.guns.assign([a.Guns.make("rifle")])
	p.loadout.equip(0)
	await frames(60)
	p.grime.blood = 0.8
	bench.use()
	await frames(40)
	aim(p, bench.to_global(Vector3(-0.1, 0.8, bench.BOARDS)))
	await frames(4)
	var asked: String = p.holds.on.bench.says()
	p.holds.on.bench.use()
	await frames(90)
	var half: float = p.grime.blood
	await frames(150)
	check(asked == "[F] Clean your gun" and half > 0.0 and half < 0.6 and p.grime.blood == 0 and p.weapon().clean == 1.0 and p.holds.on.bench.says() == "Your gun is spotless", "look at the gun, F, and the rag wipes the gun clean, stroke by stroke (%s, %.2f, %.2f, %s)" % [asked, half, p.grime.blood, p.holds.on.bench.says()])
	# A new part, a part that comes off, a special attachment and the Black Forge leave the gun as clean, or as worn, as the gun was (the user, issue 101)
	var kept := []
	for clean: float in [1.0, 0.4]:
		var dried := 0.0 if clean == 1 else 3.0 # blood on the bayonet
		p.guns[0] = a.Guns.make("rifle")
		p.guns[0].merge({clean = clean, bloody = dried})
		for how: Array in [["rifle_mag", true], ["rifle_mag", false], ["bayonet", true], ["bayonet", false], ["rifle_long", true], ["forge"], ["console"]]:
			if how[0] == "forge":
				p.loadout.hand_over()
				p.loadout.take_back()
			elif how[0] == "console":
				a.hud.console.run("pap 2")
			else:
				p.holds.on.bench.change(how[0], how[1])
			if p.weapon().get("clean") != clean or p.weapon().get("bloody") != dried or p.holds.on.bench.says() != ("Your gun is spotless" if clean == 1 else "[F] Clean your gun"):
				kept.append([how, clean, p.weapon().get("clean"), p.holds.on.bench.says()])
	check(kept.is_empty() and p.weapon().level == 2 and p.weapon().extras == {muzzle = "rifle_long"}, "and a new part, the Black Forge and the console leave the gun exactly as clean as the gun was %s" % [[kept, p.weapon().level, p.weapon().extras]])
	p.holds.drop("bench")
	await frames(5)
	p.grime.splashed(p.camera.global_position - p.camera.global_basis.z, 1.0)
	check(p.weapon().clean < 1 and p.grime.blood > 0, "and the next enemy makes the gun dirty again")
	# The player sees past a drawn bow with everything on the bow, and the laser's dot lies on the crosshair while the bow hangs aslant (the user)
	p.guns.assign([a.Guns.make("bow", 0, "feathers", {quiver = "bow_quiver", limbs = "bow_limbs", string = "bow_string", front = "bow_rod", rail = "bow_laser"})])
	p.loadout.equip(0)
	p.camera.rotation.x = 0.0
	await frames(50)
	var off_by: float = rad_to_deg((p.extras.rays[0].dot.global_position - p.camera.global_position).angle_to(p.aim_way()))
	Input.action_press("shoot")
	Input.action_press("aim")
	await frames(110)
	var nearest := 99.0
	var eyes: Transform3D = p.camera.global_transform.affine_inverse()
	for m: MeshInstance3D in p.gun.find_children("*", "MeshInstance3D", true, false):
		if m.is_visible_in_tree() and m.mesh is ArrayMesh:
			for v: Vector3 in m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var to: Vector3 = eyes * (m.global_transform * v)
				if to.z < -0.05:
					nearest = minf(nearest, rad_to_deg(to.angle_to(eyes.basis * p.aim_way())))
	check(off_by < 0.5 and p.draw >= 1 and p.aim >= 1 and nearest > 3.0, "the laser's dot lies on the crosshair of a bow at rest (%.2f degrees), and nothing of a drawn bow stands before the crosshair (%.1f degrees)" % [off_by, nearest])
	Input.action_release("aim")
	Input.action_release("shoot")
	await frames(40)
	# No band of the gun goes across through a part (the user, about the minigun's heavy barrels): in the part's length, and out on both sides
	var across := []
	for id: String in E.ALL:
		var gun: String = E.ALL[id].gun
		for one: Array in E.ALL[id].boxes:
			for of: Array in a.Guns.Armory.MODELS[gun].parts:
				if (of[3] if of.size() > 3 else "") != one[3] or of.size() > 4 and of[4] or one.size() > 4 and one[4] or one[1].is_equal_approx(of[2]): # the same middle: a bigger one instead of the gun's own
					continue
				var low: Vector3 = one[1] - one[0] / 2 - of[2] + of[1] / 2
				var high: Vector3 = of[2] + of[1] / 2 - one[1] - one[0] / 2
				if one[0].z > of[1].z * 2 and low.z < -0.003 and high.z < -0.003 and (low.x > 0.003 and high.x > 0.003 and absf(one[1].y - of[2].y) < (one[0].y + of[1].y) / 2 - 0.003 or low.y > 0.003 and high.y > 0.003 and absf(one[1].x - of[2].x) < (one[0].x + of[1].x) / 2 - 0.003):
					across.append([id, one[1], of[2], of[1]])
	check(across.is_empty(), "no band of a gun goes across through a part %d %s" % [across.size(), across.slice(0, 8)])
	# What a part does is said in plain words and numbers (the user read words without a number as a loss)
	var riddles := []
	for id: String in E.ALL.keys() + a.Guns.FITS.keys():
		var what: String = B.about(id).what
		if ["again", "half as", "third", "quarter", "fifth"].any(func(word: String) -> bool: return word in what) or what.length() > 46:
			riddles.append([id, what])
	check(riddles.is_empty(), "every part says plainly what the player gets %s" % [riddles])
	# Nothing on a gun stands before the sights (the user, about the air tank)
	var covers := []
	for id: String in a.Guns.ALL:
		for level in 3:
			var line: Vector3 = a.Guns.sights_of(id, level).get("sight", Vector3.INF)
			for part: String in a.Guns.FITS.keys().filter(func(f): return a.Guns.FITS[f].gun == id) + E.Sets.of(id):
				var on_gun: Array = a.Guns.FITS[part].parts.filter(func(b): return b.size() < 4 or b[3] != "gore").map(func(b): return [Transform3D(Basis.from_euler(b[4] if b.size() > 4 else Vector3.ZERO), b[2]), b[1]]) if part in a.Guns.FITS \
					else E.ALL[part].boxes.map(func(b): return [Transform3D(Basis.from_euler(b[4]), b[1]), b[0]])
				for b: Array in on_gun:
					var takes: AABB = b[0] * AABB(-b[1] / 2, b[1])
					if takes.end.y > line.y + 0.002 and takes.position.y < line.y + 0.004 and takes.position.x < 0.012 and takes.end.x > -0.012 and [id, part] not in covers:
						covers.append([id, part, takes.end.y, line.y])
	check(covers.is_empty(), "no part of any gun stands before the sights %s" % [covers])
	# The floor goes while the hand still has a part, for example because a friend went up
	p.guns.assign([a.Guns.make("rifle")])
	p.loadout.equip(0)
	await frames(50)
	bench.use()
	await frames(40)
	r = bench.racks.filter(func(rack): return rack.id == "rifle_laser")[0]
	aim(p, bench.to_global(Vector3(r.at.x, r.at.y, bench.BOARDS + 0.05)))
	await frames(4)
	p.holds.on.bench.use()
	await frames(30)
	var busy: bool = p.holds.has("bench") and not p.holds.on.bench.job.is_empty()
	bench.free()
	await frames(5)
	check(busy and not p.holds.has("bench") and p.weapon().extras == {rail = "rifle_laser"} and p.gun.is_visible_in_tree(), "without the bench the player has the gun again, with the part on the way on the gun %s" % [p.weapon().extras])
