# Nine moments of the game, the same moments in every run: floor, places, poses, dice and time. So the pictures of two versions can be laid
# side by side, and four moments are also measured for four seconds each, with everybody moving.
#   SIZE=1728x1080x2 OUT=/tmp/before node test/film.mjs test/moments.gd     1.png to 9.png, 8b.png and numbers.txt in that folder
#   AT=61f86e4 SIZE=... OUT=... node test/film.mjs test/moments.gd          the same of the game as the game was at that commit
#   ONLY=2,3 RUNS=0 SIZE=... OUT=... node test/film.mjs test/moments.gd     only the named moments, which look the same as in a full run, and no numbers
#   node test/compare.mjs /tmp/before /tmp/after /tmp/sheet.png             side by side, and how much each has changed
#   ONLY=2 NO_WINDOW=1 SIZE=800x500x1 node test/film.mjs test/moments.gd      without a window, drawn by the processor: no numbers
# Each moment has a separate page (film.mjs) and begins with `on`. A new moment goes at the end, with a new number.
var wait := func(secs: float) -> void: await get_tree().create_timer(secs).timeout
get_tree().process_frame.connect(func() -> void: # no announcement across the middle of the picture
	hud.waiting.clear()
	hud.banner = "")
# A floor with nobody there, and the player standing there with the named gun.
var on := func(n: int, floor_number: int, x: float, z: float, yaw: float, pitch: float, gun_id: String) -> void:
	await again(n)
	go_to_floor(floor_number)
	timer = 1e9 # no enemy comes unasked,
	to_spawn = 9 # and still the floor isn't over when nobody is left
	if rush.bell:
		rush.bell.dumb = true # or whatever hits the bell calls all the other enemies
	city.now = city.want.duplicate()
	for key: String in ["haze", "light"]:
		city.now[key] = Color(city.want[key])
	cash = 0
	player.guns.assign([Guns.make(gun_id)])
	player.loadout.equip(0)
	player.position = Vector3(x, floor_y(floor_number) + 0.02, z)
	player.rotation.y = deg_to_rad(yaw)
	player.camera.rotation.x = deg_to_rad(pitch)
	await wait.call(1.2)
var come := func(all: Array) -> void: # [kind, how far to the right, and ahead]. The enemies really do come: put alone leaves the enemies standing there
	for a: Array in all:
		var e := put(a[0], a[1], a[2])
		e.speed = Enemy.KINDS[a[0]].speed
		e.attack = 0.6
var fires := func(at: Vector3) -> void: # what you hold, at that place
	var to: Vector3 = at - player.camera.global_position
	player.rotation.y = atan2(-to.x, -to.z) - player.drift.y
	player.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length()) - player.drift.x
	player.weapon().ammo = 9
	player.shots.shoot(player.weapon())
var bang := func(right: float, ahead: float) -> void:
	var at := player.position + player.basis * Vector3(right, 1, -ahead)
	explode(at, 4)
	blast(at, 4, 300)
# What goes on during the measuring: the player looks about and shoots, and every enemy who falls is replaced. every, bangs: steps between two shots and explosions.
var fights := func(secs: float, many: int, every: int, bangs := 0) -> void:
	var yaw := player.rotation.y
	var began := Time.get_ticks_msec()
	var step := 0
	while Time.get_ticks_msec() - began < secs * 1000:
		await get_tree().physics_frame
		step += 1
		player.rotation.y = yaw
		if step % 6 == 0 and get_tree().get_nodes_in_group("enemies").size() < many:
			come.call([[["walker", "runner", "walker", "spitter", "walker"][step / 6 % 5], step % 7 * 0.6 - 2.0, 5.0 + step % 5]])
		if bangs and step % bangs == 20:
			bang.call(sin(step) * 1.5, 5.0)
		player.rotation.y = yaw + sin(step * 0.03) * 0.3
		if step % every == 0:
			player.weapon().ammo = 9
			player.shots.shoot(player.weapon())

if not still: # a Mac holds every new app at 120 frames a second for some seconds, between 10 and 16 seconds after the start, and the first measurement used to fall right into that time
	await wait.call(maxf(0.0, 18.0 - Time.get_ticks_msec() / 1000.0))

if moment(1): # a tide on floor 1 comes out of the dark
	await on.call(1, 1, 15, 25, -67, -2, "pistol")
	rush.breathe_in(14)
	await wait.call(3.0)
	player.rotation.y = atan2(-rush.side.x, -rush.side.z)
	for k in 26:
		come.call([[["walker", "walker", "runner", "walker", "host"][k % 5], k % 6 * 1.9 - 5.0 + k % 4 * 0.45, 4.6 + k / 6 * 2.3 + k * 7 % 5 * 0.4]])
	await wait.call(0.6)
	await shot("1 a tide comes out of the dark")

if moment(2, true): # a close fight at a lamp, out in the open, with what's left of the first five on the floor and the wall
	await on.call(2, 1, 15.5, 16.5, -80, -4, "sawed_off")
	for a: Array in [["walker", 0.6, 4.0], ["runner", -1.0, 4.4], ["walker", 2.0, 3.6], ["spitter", -2.2, 4.0], ["walker", 0.2, 3.0]]:
		var e := put(a[0], a[1], a[2])
		await wait.call(0.2)
		for k in 2:
			if is_instance_valid(e) and e.health > 0:
				fires.call(e.position + Vector3.UP * (1.1 + k * 0.4))
				await wait.call(0.2)
		player.rotation.y = deg_to_rad(-80)
		player.camera.rotation.x = deg_to_rad(-4)
	await wait.call(1.4)
	come.call([["walker", -1.7, 4.4], ["walker", 1.5, 4.6], ["walker", 0.0, 3.6], ["spitter", -3.2, 5.6], ["runner", 3.0, 6.0], ["walker", 0.8, 6.4]])
	await wait.call(0.5)
	fires.call(player.position + player.basis * Vector3(0.0, 1.3, -2.6))
	await wait.call(0.04)
	await shot("2 a close fight at a lamp")
	fights.call(4.0, 5, 40)
	await measure("2 a close fight at a lamp", 4.0)

if moment(3, true): # inside, with windows, crates and lamps
	await on.call(3, 2, 18.6, 39, 5, -3, "rifle")
	come.call([["walker", -1.3, 3.7], ["host", 2.2, 5.0], ["runner", 0.2, 7.6], ["walker", 1.0, 6.2], ["spitter", -1.6, 5.8], ["walker", 2.6, 7.4], ["walker", 0.3, 4.4], ["walker", -0.6, 7.4]])
	for k in 5:
		await wait.call(0.1)
		fires.call(player.position + player.basis * Vector3(0.2 + k % 3 * 0.15, 1.1 + k % 2 * 0.4, -4))
		player.rotation.y = deg_to_rad(5)
	fires.call(player.position + player.basis * Vector3(0.7, 1.4, -4))
	await wait.call(0.02)
	await shot("3 inside, with windows, crates and lamps")
	fights.call(4.0, 5, 6)
	await measure("3 inside, with windows, crates and lamps", 4.0)

if moment(4, true): # an oil rig in the rain
	await on.call(4, 3, 30, 27, 15, 0, "smg")
	come.call([["walker", -0.2, 3.6], ["runner", 1.2, 7.0], ["walker", -1.8, 4.6], ["walker", 2.0, 5.4], ["spitter", -3.6, 6.2], ["walker", 0.4, 7.0], ["walker", -2.4, 7.4], ["walker", 3.4, 7.6]])
	for k in 9:
		await wait.call(0.08)
		fires.call(player.position + player.basis * Vector3(-0.2 + k % 3 * 0.25, 1.1 + k % 2 * 0.4, -4))
		player.rotation.y = deg_to_rad(15)
	await wait.call(0.1)
	fires.call(player.position + player.basis * Vector3(-0.5, 1.4, -4))
	await wait.call(0.02)
	await shot("4 an oil rig in the rain")
	fights.call(4.0, 5, 5)
	await measure("4 an oil rig in the rain", 4.0)

if moment(5): # a zombie by the throat, and a shot past the zombie's face
	await on.call(5, 9, 9, 5, -60, 0, "pistol")
	for k in 7:
		put(["walker", "runner", "walker", "spitter", "walker", "host", "walker"][k], [0.5, 1.6, -1.2, 2.3, 0.4, 3.2, 1.3][k], [3.4, 4.0, 4.6, 5.0, 5.8, 6.0, 7.0][k])
	var e := put("walker", 0.0, 1.2)
	await wait.call(0.1)
	player.grabs.take_throat(e)
	await wait.call(0.9)
	player.shots.shoot(player.weapon())
	await wait.call(0.02)
	await shot("5 a zombie by the throat")

if moment(6): # the boss of floor 5
	await on.call(6, 5, 17, 25, 0, 8, "rifle")
	spawn_enemy("boss")
	await wait.call(5.6) # the boss breaks out of the roof
	boss.position = player.position + player.basis * Vector3(-1.3, 0, -6.2)
	boss.charge = INF
	for k in 6:
		fires.call(player.position + player.basis * Vector3(-1.3 + k % 3 * 0.4, 1.9 + k % 2 * 0.7, -4.8))
		await wait.call(0.1)
		player.rotation.y = 0.0
	fires.call(player.position + player.basis * Vector3(-0.65, 2.3, -4.8))
	await wait.call(0.02)
	await shot("6 the boss of floor 5")

if moment(7, true): # an explosion in a crowd, and a rifle
	await on.call(7, 1, 13, 27, 25, -2, "rifle")
	for k in 14:
		put(["walker", "runner", "spitter", "walker", "host"][k % 5], -4.0 + k % 7 * 1.3, 4.0 + k / 7 * 1.8)
	await wait.call(0.8)
	bang.call(-1.4, 5.0)
	await wait.call(0.12)
	player.shots.shoot(player.weapon())
	await wait.call(0.02)
	await shot("7 an explosion in a crowd, and a rifle")
	fights.call(4.0, 14, 6, 80)
	await measure("7 an explosion in a crowd, and a rifle", 4.0)

if moment(8): # over the edge: down into the street, and then up at who stands there
	await on.call(8, 1, 17, 30, 180, 0, "pistol")
	var rim: Array = player.edge.nearest()
	player.position = rim[0]
	player.rotation.y = atan2(-rim[1].off.x, -rim[1].off.z)
	await wait.call(0.3)
	player.edge.goes(rim[1], "blow")
	await wait.call(1.6)
	var looks := func(aside: float, up: float) -> void:
		player.edge.looks = 0.0
		player.edge.grip = 0.9
		player.rotation.y = atan2(player.edge.off.x, player.edge.off.z) + aside
		player.camera.rotation.x = up
	looks.call(PI + 0.5, -1.0)
	await wait.call(0.6)
	looks.call(PI + 0.5, -1.0)
	await shot("8 over the edge, and the street")
	come.call([["walker", 0, 0], ["runner", 0, 0], ["walker", 0, 0], ["spitter", 0, 0], ["walker", 0, 0]])
	var enemies := get_tree().get_nodes_in_group("enemies")
	for k in 5:
		enemies[k].position = player.edge.inside(-1.8 + k * 0.9) - player.edge.off * (1.2 + k % 2 * 0.5)
	for k in 3:
		looks.call(0.0, 0.7)
		await wait.call(0.3)
	looks.call(0.0, 0.7)
	await shot("8b over the edge, and who stands there")

if moment(9): # a cleared floor: the coffins, the stands and the stairs
	await on.call(9, 1, 17, 27, 60, 0, "rifle")
	cash = 2450
	for a: Array in [[0.5, 4.0], [3.0, 5.5], [5.0, 3.0], [2.0, 7.5], [-2.0, 6.0], [6.0, 7.0]]:
		var e := put("walker", 0, 0)
		e.position = by_stairs(a[0], a[1])
		await wait.call(0.1)
		explode(e.position + Vector3(0.5, 0.6, 0.4), 3)
		blast(e.position + Vector3(0.5, 0.6, 0.4), 3, 300)
		await wait.call(0.2)
	await wait.call(1.0)
	alive = 0
	to_spawn = 0
	floor_cleared()
	await wait.call(4.2)
	for a: Array in [["", 1.3, 1.2, 3.4, 6.0], ["b", -0.6, 9.6, 2.0, 0.0]]: # from the stairs, and back to the stairs
		player.position = by_stairs(a[1], a[2])
		var to := by_stairs(a[3], a[4]) - player.position
		player.rotation.y = atan2(-to.x, -to.z)
		await wait.call(0.3)
		await shot("9%s a cleared floor" % a[0])
