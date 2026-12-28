# Pictures for the stores: key pictures without the display and the player's hands, for covers, and screenshots as the player sees the game. How to take the pictures: notes/stores.md.
get_tree().process_frame.connect(func() -> void: # no announcement across the middle of the picture
	hud.waiting.clear()
	hud.banner = "")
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
