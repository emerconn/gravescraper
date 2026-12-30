# Pictures for the stores: key pictures without the display and the player's hands, for covers, and screenshots as the player sees the game. How to take the pictures: notes/stores.md.
get_tree().process_frame.connect(func() -> void: # no announcement across the middle of the picture
	hud.waiting.clear()
	hud.banner = "")
var wait := func(secs: float) -> void: await get_tree().create_timer(secs).timeout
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
var fires := func(at: Vector3) -> void: # what you hold, at that place
	var to: Vector3 = at - player.camera.global_position
	player.rotation.y = atan2(-to.x, -to.z) - player.drift.y
	player.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length()) - player.drift.x
	player.weapon().ammo = 9
	player.shots.shoot(player.weapon())
# A camera that isn't the player's, for a cover: where, and what the camera looks at, as metres to the player's right, up and ahead. The player, the hands and the display are gone.
var films := func(from: Vector3, at: Vector3, wide: float) -> void:
	var eye := Camera3D.new()
	game.add_child(eye)
	eye.far = player.camera.far
	eye.fov = wide
	var place := func(v: Vector3) -> Vector3: return player.global_position + player.basis * Vector3(v.x, v.y, -v.z)
	eye.look_at_from_position(place.call(from), place.call(at))
	eye.make_current()
	hud.hide()
	player.camera.hide()
	player.limbs.hide()
	player.sheen.hide()
var lamp := func(at: Vector3, color: String, bright: float, reach: float) -> void: # for a cover only
	var l := OmniLight3D.new()
	l.light_color = Color(color)
	l.light_energy = bright
	l.omni_range = reach
	game.add_child(l)
	l.global_position = player.global_position + player.basis * Vector3(at.x, at.y, -at.z)

if moment(1): # cover: the crowd on the roof, seen from low down, with a lamp behind and the city over all heads
	await on.call(1, 1, 15.5, 16.5, -80, 0, "pistol")
	for a: Array in [["walker", -0.1, 2.5], ["runner", -1.5, 3.1], ["walker", 1.45, 3.2], ["spitter", -2.9, 4.4], ["walker", 0.7, 4.6], ["walker", -0.8, 4.9], ["host", 2.9, 4.6], ["walker", 2.0, 6.2], ["walker", -2.0, 6.4], ["runner", 0.1, 6.9], ["walker", 3.9, 6.6], ["walker", -3.9, 6.4], ["walker", 1.0, 3.9], ["runner", -2.3, 5.2], ["spitter", 3.3, 5.6]]:
		var e := put(a[0], a[1], a[2])
		e.speed = 0.7
		e.attack = 0.4
	await wait.call(0.5)
	films.call(Vector3(0, 0.55, 0.3), Vector3(0, 1.75, 4.0), 60.0)
	lamp.call(Vector3(-1.5, 2.6, 5.6), "ff9a40", 5.0, 9.0)
	lamp.call(Vector3(2.6, 2.0, 0.2), "7aa8dc", 3.4, 8.0)
	lamp.call(Vector3(-2.8, 1.4, 0.4), "ff7a3a", 1.6, 6.0)
	await shot("1 the crowd")

# Screenshots with hardly any blood, as the player sees the game, for stores that show the page to everybody from 12 on (store/epic/settings.md): the shots miss, and nobody is hurt yet.
var come := func(all: Array) -> void: # [kind, how far to the right, and ahead]
	for a: Array in all:
		var e := put(a[0], a[1], a[2])
		e.speed = Enemy.KINDS[a[0]].speed
		e.attack = 0.6
var misses := func(right: float, up: float, ahead: float, yaw: float, pitch: float) -> void: # a shot between the enemies, and the player looks ahead again
	fires.call(player.position + player.basis * Vector3(right, up, -ahead))
	player.rotation.y = deg_to_rad(yaw)
	player.camera.rotation.x = deg_to_rad(pitch)
	await wait.call(0.02)

if moment(2): # the roof, and the city behind
	await on.call(2, 1, 15, 25, -67, 1, "rifle")
	come.call([["walker", -1.9, 4.6], ["runner", 1.9, 5.4], ["walker", -3.4, 6.2], ["walker", 3.3, 6.8], ["host", -0.9, 8.0], ["walker", 1.0, 8.6], ["spitter", 4.6, 8.8], ["walker", -4.8, 9.0], ["walker", 0.1, 10.5], ["runner", -2.6, 11.0], ["walker", 2.6, 11.5]])
	await wait.call(0.6)
	await misses.call(0.3, 2.3, 7.0, -67, 1)
	await shot("2 the roof")

if moment(3): # the cathedral, dark shapes before the windows
	await on.call(3, 2, 18.6, 39, 5, 0, "smg")
	come.call([["walker", -1.7, 6.0], ["runner", 1.9, 7.0], ["walker", 0.9, 9.0], ["host", -0.7, 9.6], ["walker", 1.7, 11.0], ["walker", -1.6, 12.0], ["walker", 0.3, 13.0]])
	await wait.call(0.6)
	await misses.call(0.15, 2.2, 6.0, 5, 0)
	await shot("3 the cathedral")

if moment(4): # the oil rig in the rain
	await on.call(4, 3, 30, 27, 15, 1, "sawed_off")
	come.call([["walker", -2.3, 5.6], ["runner", 2.2, 6.4], ["walker", -4.0, 7.6], ["walker", 3.8, 8.0], ["spitter", -1.0, 9.0], ["walker", 1.4, 9.8], ["walker", -5.2, 10.0], ["walker", 5.2, 10.6]])
	await wait.call(0.6)
	await misses.call(0.2, 2.6, 6.0, 15, 1)
	await shot("4 the rig")

if moment(5): # the nightclub, down the longest way from where the player comes in
	await again(5)
	go_to_floor(12)
	timer = 1e9
	to_spawn = 9
	player.guns.assign([Guns.make("smg")])
	player.loadout.equip(0)
	await wait.call(1.6)
	var far := 0.0
	var yaw := 0.0
	for k in 72:
		var way := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(k * 5))
		var eye := player.position + Vector3.UP * 1.6
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + way * 40, AIR))
		var long := eye.distance_to(hit.position) if hit else 40.0
		if long > far:
			far = long
			yaw = k * 5.0
	print("CLUB at ", player.position, ", the longest way is ", far, " m at ", yaw)
	player.rotation.y = deg_to_rad(yaw)
	player.camera.rotation.x = 0.0
	come.call([["walker", -1.3, 4.4], ["runner", 1.4, 5.2], ["walker", 0.6, 7.4], ["host", -1.0, 8.2], ["walker", 1.2, 9.4], ["walker", -0.4, 11.0]])
	await wait.call(0.6)
	await misses.call(0.1, 2.0, 5.0, yaw, 0)
	await shot("5 the nightclub")

if moment(6): # the boss of floor 5
	await on.call(6, 5, 17, 25, 0, 8, "rifle")
	spawn_enemy("boss")
	await wait.call(5.6) # the boss breaks out of the roof
	boss.position = player.position + player.basis * Vector3(-1.5, 0, -6.6)
	boss.charge = INF
	await wait.call(0.3)
	await misses.call(1.5, 3.0, 8.0, 0, 8)
	await shot("6 the boss")

if moment(7): # the floor on the crane
	await again(7)
	hud.console.run("god")
	go_to_floor(7)
	timer = 1e9
	player.guns.assign([Guns.make("rifle")])
	player.loadout.equip(0)
	await wait.call(16.0) # until the floor hangs out over the city
	come.call([["walker", -1.8, 5.5], ["runner", 1.7, 6.5], ["walker", 0.7, 8.0], ["walker", -3.0, 8.5], ["walker", 2.9, 9.5]])
	await wait.call(0.6)
	print("CRANE at ", player.position, " looks ", rad_to_deg(player.rotation.y))
	await shot("7 the crane")
