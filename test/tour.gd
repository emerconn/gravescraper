# A tour through whole floors as a player sees the floors: a fight at three places, then the cleared floor with the coffins, the stands and the stairs, and at every place a look all round and a few steps.
# Names the places where the game doesn't reach what the screen can show, or draws the 3D view with fewer lines (game/lines.gd), with tower, floor, place and view.
#   VSYNC=1 ADAPTS=1 SIZE=1728x1080x2 node test/film.mjs test/tour.gd                     one floor of each theme in tower 861501, four minutes
#   TOUR=861501:2,861501:4 VSYNC=1 ADAPTS=1 ... node test/film.mjs test/tour.gd           only the floors named
#   TOUR=861501:2 SIZE=... node test/film.mjs test/tour.gd                                without the rhythm: how many frames there could be, and what the chip needs
#   TOUR=861501:2 LOOKS=1 ...                                                             also a picture of the worst view of each floor
var wait := func(secs: float) -> void: await get_tree().create_timer(secs).timeout
get_tree().process_frame.connect(func() -> void:
	hud.waiting.clear()
	hud.banner = "")
var goes := [] # [tower, floor]
for one: String in OS.get_environment("TOUR").split(",", false):
	goes.append([int(one.get_slice(":", 0)), int(one.get_slice(":", 1))])
if not goes:
	var been := {}
	for n in range(1, 30):
		var theme: String = Floors.theme(861501, n).name
		if theme not in been:
			been[theme] = true
			goes.append([861501, n])
var rhythm := OS.get_environment("VSYNC") != ""
var wants := minf(DisplayServer.screen_get_refresh_rate(), 120.0) if rhythm else 120.0
var view := get_viewport().get_viewport_rid()
RenderingServer.viewport_set_measure_render_time(view, true)
var all := [] # [frames a second, tower, floor, theme, place, way, lines, chip, draws]
var covered := 0 # views in which another window lay over this one
var note := func(place: String, turned: float) -> void: # what the player gets while looking there
	await wait.call(0.12)
	var began := Time.get_ticks_usec()
	var drawn := Engine.get_frames_drawn() # the engine draws nothing for a window that another window covers, and then the loop runs twice as fast
	var turns := 0
	var chip := 0.0
	while Time.get_ticks_usec() - began < 450_000:
		await get_tree().process_frame
		turns += 1
		chip += RenderingServer.viewport_get_measured_render_time_gpu(view)
	var frames := Engine.get_frames_drawn() - drawn
	covered += int(turns > frames + 5)
	all.append([frames * 1e6 / (Time.get_ticks_usec() - began), tower_seed, wave, Floors.theme(tower_seed, wave).name, place, turned, lines.lines, chip / turns,
			RenderingServer.viewport_get_render_info(view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), player.position])
var looks_round := func(place: String, first := 0.0) -> void:
	for k in 4:
		player.rotation.y = first + k * PI / 2
		player.camera.rotation.x = 0.0
		await note.call(place, player.rotation.y)
	Input.action_press("forward") # a player who walks moves the player's shadow, and every lamp in reach draws all shadows anew
	await note.call(place + ", walking", player.rotation.y)
	Input.action_release("forward")
var stands := func(at: Vector3) -> void:
	player.position = Vector3(at.x, floor_y(wave) + 0.02, at.z)
	player.velocity = Vector3.ZERO
var fights := func() -> void: # five enemies always come, and the player shoots now and then
	var step := 0
	while to_spawn == 9 and not next:
		await get_tree().physics_frame
		step += 1
		if step % 20 == 0 and get_tree().get_nodes_in_group("enemies").size() < 5:
			var e := put(["walker", "runner", "walker", "spitter"][step / 20 % 4], step % 7 * 0.6 - 2.0, 5.0 + step % 4)
			e.speed = Enemy.KINDS[e.kind].speed
			e.attack = 0.6
		if step % 45 == 0:
			player.weapon().ammo = 9
			player.shots.shoot(player.weapon())
		if step % 240 == 0: # blood and body parts all over the floor, as after a real fight
			var ahead := player.position + player.basis * Vector3(0, 1, -4)
			explode(ahead, 4)
			blast(ahead, 4, 300)

await wait.call(maxf(0.0, 18.0 - Time.get_ticks_msec() / 1000.0)) # macOS holds every new app back for a while (notes/measuring.md)
for go: Array in goes:
	var first_of := all.size()
	tower_seed = go[0]
	go_to_floor(go[1])
	timer = 1e9
	to_spawn = 9
	if rush.bell:
		rush.bell.dumb = true
	var free: Array = map.keys().filter(func(c: Vector2i) -> bool: return map[c] == "." and Floors.WAYS.all(func(w: Vector2i) -> bool: return map.get(c + w, " ") == "."))
	var dice := RandomNumberGenerator.new()
	dice.seed = go[0] + go[1]
	var spots := [player.position]
	for k in 2: # and the two places furthest from there
		var best: Vector3 = spots[0]
		for i in 30:
			var c: Vector2i = free[dice.randi() % free.size()]
			var at := cell_center(c.x, c.y)
			var room := func(p: Vector3) -> float: return spots.map(func(s: Vector3) -> float: return Vector2(s.x - p.x, s.z - p.z).length()).min()
			if room.call(at) > room.call(best):
				best = at
		spots.append(best)
	await wait.call(1.0)
	fights.call()
	for k in spots.size():
		stands.call(spots[k])
		await wait.call(0.8)
		await looks_round.call("fight %d" % (k + 1))
	to_spawn = 0
	goal = null
	slay_all()
	if not next:
		floor_cleared()
	for i in 40: # the crane takes a while to put a floor back
		if next:
			break
		await wait.call(0.5)
		if not next:
			floor_cleared()
	await wait.call(5.0)
	var to_stairs := atan2(by_stairs(0, 9).x - by_stairs(0, 0).x, by_stairs(0, 9).z - by_stairs(0, 0).z)
	for place: Array in [["over the coffins and stands", 9.0, 9.0, 0.7], ["before the stairs", 3.0, 9.0, 0.0], ["at the coffins", 6.0, 6.0, 0.4], ["at the foot of the stairs", 0.0, 1.0, 0.0]]:
		stands.call(by_stairs(place[1], place[2]))
		await wait.call(0.3)
		await looks_round.call(place[0], to_stairs + place[3])
	stands.call(spots[1])
	await wait.call(0.3)
	await looks_round.call("cleared, far from the stairs")
	var worst: Array = all.slice(first_of).reduce(func(a: Array, b: Array) -> Array: return a if a[0] < b[0] or a[0] == b[0] and a[6] < b[6] else b)
	var mine := all.slice(first_of)
	print("FILM %d:%d %s, %d views: worst %d FPS, middle %d FPS, chip up to %.1f ms, %d views under %d, %d with fewer lines" % [go[0], go[1], worst[3], mine.size(), worst[0], mine.map(func(a: Array) -> float: return a[0]).reduce(func(s: float, x: float) -> float: return s + x, 0.0) / mine.size(),
			mine.map(func(a: Array) -> float: return a[7]).max(), mine.filter(func(a: Array) -> bool: return a[0] < wants * 0.97).size(), wants, mine.filter(func(a: Array) -> bool: return a[6] < lines.most()).size()])
	if OS.get_environment("LOOKS"):
		player.position = worst[9]
		player.rotation.y = worst[5]
		await wait.call(0.4)
		await shot("%d-%d worst view, %s" % [go[0], go[1], worst[4]])
if covered or rhythm and all.any(func(a: Array) -> bool: return a[0] > wants * 1.05):
	print("FILM THE NUMBERS DON'T COUNT: another window covered this window in %d views, so run the tour again" % covered)
all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or a[0] == b[0] and a[6] < b[6])
var faults := all.filter(func(a: Array) -> bool: return a[0] < wants * 0.97 or a[6] < lines.most())
print("FILM TOUR %d views, %d under %d or with fewer lines" % [all.size(), faults.size(), wants])
for a: Array in faults.slice(0, 25):
	print("FILM   %d FPS, %d lines, chip %.1f ms, %d shadows: --seed=%d, floor %d (%s), %s, at %s, turned %d" % [a[0], a[6], a[7], a[8], a[1], a[2], a[3], a[4], a[9].snappedf(0.1), wrapf(rad_to_deg(a[5]), -180, 180)])
