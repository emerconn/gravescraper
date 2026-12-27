# Nine moments of the game, the same moments in every run: floor, places, poses, dice and time. So the pictures of two versions can be laid
# side by side, and four moments are also measured for four seconds each, with everybody moving.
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
	player.equip(0)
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
	player.shoot(player.weapon())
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
			player.shoot(player.weapon())


var lantern := func(at: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Color("ffb060")
	l.light_energy = 5.0
	l.omni_range = 11.0
	l.position = at
	game.add_child(l)
	l.shadow_enabled = true
	return l
# What the traced light costs: SIZE=1728x1080x2 node test/film.mjs test/traced.gd      the same fight with the engine's shadows, with one traced lamp, and as traced pictures
for way: String in ["the engine's shadows", "one lamp traced"]:
	if moment(1 if way.begins_with("the") else 2, true):
		await on.call(1 if way.begins_with("the") else 2, 16, 20.0, 24.0, -40, -14, "smg")
		var f := -player.basis.z
		come.call([["walker", -1.1, 3.6], ["runner", 0.9, 3.2], ["walker", 2.4, 5.0], ["walker", -2.4, 5.5], ["runner", 0.2, 6.5], ["walker", 1.4, 7.0]])
		var l: OmniLight3D = lantern.call(player.position + f * 5.2 + Vector3.UP * 2.3)
		if way == "one lamp traced":
			traced.turn_on(l)
		fights.call(5.0, 8, 12)
		await measure(way, 4.0)
