extends "res://test/test_fps.gd"
# The night train (train.gd), and the floor with the tracks.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_train.gd -- train
#   -- yards    a bot clears a floor with the tracks on some towers
#   -- lures    how many each train takes when the player walks across right before the train

func _initialize() -> void:
	await call(OS.get_cmdline_user_args()[0])
	await finish()

# The floor with the tracks, and no enemy comes.
func with_train(tower := 1) -> Node3D:
	var a: Node3D = await new_game()
	a.tower_seed = tower
	a.hud.console.run("train")
	await frames(10)
	a.timer = INF
	a.rest.met = true
	a.rest.rose = 99
	a.train.ends()
	a.slay_all()
	await frames(5)
	return a

func train() -> void:
	var Floors = load("res://game/floors.gd")
	var Train = load("res://game/train.gd")
	var wrong := []
	for tower in range(1, 60):
		var n: int = Floors.first_train(tower) if tower % 3 else 11 + tower % 9
		Floors.picked = {n: {plan = "railway", twist = "crowd"}}
		var map: Dictionary = Floors.generate(tower, n)
		var rails: Array = map.keys().filter(func(c: Vector2i) -> bool: return map[c] == "T")
		var rows := {}
		for c: Vector2i in rails:
			rows[c.y] = true
		if rows.size() != 2 or Train.gaps(map).size() != 4 or rails.any(func(c: Vector2i) -> bool: return Floors.kept_clear(c, n)):
			wrong.append([tower, n])
		Floors.picked = {}
		for k in range(2, 30):
			if Floors.plan_of(tower, k) == "railway" and (k < 10 or k % 5 == 0 or Floors.falls(tower, k) or Floors.slabbed(tower, k) or Floors.hoisted(tower, k)):
				wrong.append([tower, k, "usual"])
	check(wrong.is_empty(), "two rows of tracks go right through the floor, away from stairs and stands, and never on a floor with another big event %s" % [wrong.slice(0, 5)])
	for tower: int in [1, 5]:
		var a: Node3D = await with_train(tower)
		var line = a.train
		var p = a.player
		p.god = true
		var y: float = a.floor_y(a.wave)
		var z: float = line.position.z
		var middle: float = (line.from + line.to) / 2
		check(line.t == INF and line.up == 0 and not line.train.visible and line.bars[0].collision_layer == a.WORLD, "tower %d: no train, and the gates are shut" % tower)
		var on := []
		for k in 8:
			on.append(zombie_at(a, "walker" if k else "brute", Vector3(lerpf(line.from + 4, line.to - 4, k / 7.0), 0, z + (k % 3 - 1) * 0.9)))
		var beside := [zombie_at(a, "walker", Vector3(middle, 0, z + 3.6)), zombie_at(a, "walker", Vector3(middle + 4, 0, z - 3.6))]
		var stand := func() -> void: # nobody walks
			for e in on + beside:
				if is_instance_valid(e) and not e.parts:
					e.velocity = Vector3.ZERO
					e.set_physics_process(false)
		stand.call()
		p.position = Vector3(middle, y + 0.05, z + 9 * signf(16 - z))
		line.comes(1 if tower == 1 else -1, -12.0)
		await frames(60 * 6)
		check(line.reds.any(func(m) -> bool: return m.material_override.emission_energy_multiplier > 2) and line.train.visible, "six seconds before the train the red lamps are on")
		while line.t < -1.0:
			await frames(1)
		check(line.up > 0.9 and line.bars[0].collision_layer == 0 and on.all(func(e) -> bool: return e.health > 0), "the gates are up before the train is there")
		while line.t < line.gone():
			for e in on + beside:
				if is_instance_valid(e) and (e.get_instance_id() in line.met or e in beside and line.t > 1):
					e.set_physics_process(true)
			await frames(1)
		await frames(20)
		var alive := on.filter(func(e) -> bool: return is_instance_valid(e) and e.health > 0)
		check(alive.is_empty() and line.took >= 8, "the train takes everybody on the tracks along, the brute too (%d live, %d hit)" % [alive.size(), line.took])
		check(beside.filter(func(e) -> bool: return is_instance_valid(e) and e.health > 0).size() >= 1, "and leaves out who stands beside the tracks")
		check(line.gore[0].visible, "blood sticks to the front")
		await frames(120)
		check(line.up < 0.1 and line.bars[0].collision_layer == a.WORLD and line.hull.collision_layer == 0, "the gates are shut again")
		a.slay_all()
		await thrown_aside(a, line)
		await catches_up(a)
		var held = a.train
		a.floor_cleared()
		await frames(120)
		held.comes(1, -0.2) # and the player climbs while a train goes through
		a.enter_next()
		await frames(200)
		check(a.train == null and (not is_instance_valid(held) or held.t == INF), "upstairs no train comes")
		a.queue_free()
		await frames(3)
		Floors.picked = {}
	await holds()

# A friend's computer that stood still for a moment hears once a second where the train of the player who leads is.
func catches_up(a) -> void:
	var T = a.train
	T.comes(1, -9.0)
	var passes: int = T.passes
	T.hear([T.number, 1, T.t + 0.8])
	var from: float = T.t
	await frames(6)
	check(absf(T.t - from - 0.9) < 0.02 and T.passes == passes, "a train that is late catches up, and stays the same train (%.2f s in a tenth of a second)" % (T.t - from))
	T.hear([T.number, 1, T.t - 0.5])
	from = T.t
	await frames(6)
	var waits: bool = T.t == from
	await frames(30)
	check(waits and absf(T.t - from - 0.1) < 0.02, "a train that is early waits (%.2f s)" % (T.t - from))
	T.t = -1.0
	T.hear([T.number, 1, -1.5])
	from = T.t
	await frames(6)
	check(T.t > from + 0.09, "but never right before the player")
	T.ends()

# High up, where the free fall may come at any moment, the floor with the tracks never breaks away (the suite `horde` stood in a church all at once).
func holds() -> void:
	var a: Node3D = await new_game()
	var n := 11
	while a.Floors.plan_of(1, n) != "railway" or a.Goals.of(1, n) != "":
		n += 1
	a.go_to_floor(n)
	await frames(10)
	var line = a.train
	a.train = null
	var would: bool = a.freefall.fits()
	a.train = line
	check(line != null and would and not a.freefall.fits(), "floor %d would break away without the train, and holds with the train" % n)
	a.queue_free()
	await frames(3)

# The player stands on the tracks, at several places, and always ends up alive on the floor beside the tracks.
func thrown_aside(a, line) -> void:
	var p = a.player
	var y: float = a.floor_y(a.wave)
	var wrong := []
	for k in 8:
		p.god = false
		p.max_health = 100
		p.health = 100
		p.safe = 0
		p.velocity = Vector3.ZERO
		p.position = Vector3(lerpf(line.from + 1.5, line.to - 1.5, k / 7.0), y + 0.05, line.position.z + [0.0, 1.2, -1.2, 0.2][k % 4])
		line.comes(1 if k % 2 else -1, -0.3)
		while line.t < line.gone() + 0.1:
			await frames(1)
		for i in 240:
			if p.flight.how == "" and p.edge.how == "" and p.fall.how == "" and p.is_on_floor():
				break
			if p.edge.hangs():
				Input.action_press("jump")
				await frames(2)
				Input.action_release("jump")
			await frames(1)
		var off: float = absf(p.position.z - line.position.z)
		if p.health != 100 - line.HURTS or a.over or off < 1.5 or not a.is_roof(p.position) or absf(p.position.y - y) > 1.5:
			wrong.append("%d: health %d, %.1f m beside, at %s, edge '%s', flight '%s'" % [k, p.health, off, p.position, p.edge.how, p.flight.how])
	check(wrong.is_empty(), "the train throws the player off the tracks, and the player loses %d %s" % [line.HURTS, wrong])
	p.god = true

# Through a whole fight without the console: trains come again and again, and the floor ends.
func yards() -> void:
	for tower: int in [1, 5, 861501]:
		var a: Node3D = await new_game()
		a.tower_seed = tower
		a.hud.console.run("train")
		a.player.god = true
		a.player.endless = true
		a.player.loadout.take("rifle")
		var i := 0
		while not a.next and i < 60 * 240:
			play(a, i)
			await frames(1)
			i += 1
		check(a.next != null, "tower %d: a bot clears the floor after %d seconds, and %d trains took %d" % [tower, i / 60, a.train.passes, a.train.taken])
		for key: String in ["shoot", "forward"]:
			Input.action_release(key)
		a.queue_free()
		await frames(3)
		load("res://game/floors.gd").picked = {}

# How many each train takes when the player never shoots, and walks across the tracks four seconds before each train, with the crowd behind.
func lures() -> void:
	for tower: int in [1, 5, 861501]:
		var a: Node3D = await new_game()
		a.tower_seed = tower
		a.hud.console.run("train")
		var p = a.player
		p.god = true
		var line = a.train
		var said := []
		var passes := 0
		var side := signf(16 - line.position.z)
		var goal := side * 6.5
		for i in 60 * 110:
			if line.t > -4.0 and line.t - 1 / 60.0 <= -4.0:
				side = -side
			goal = move_toward(goal, side * 5.0, 5.0 / 60)
			p.position = Vector3((line.from + line.to) / 2, a.floor_y(a.wave) + 0.05, line.position.z + goal)
			p.velocity = Vector3.ZERO
			if line.t > line.gone() and line.passes > passes:
				passes = line.passes
				said.append(line.took)
			await frames(1)
			if a.next:
				break
		print("tower %d: the trains took %s, %d still come, %d are here" % [tower, said, a.to_spawn, a.alive])
		a.queue_free()
		await frames(3)
		load("res://game/floors.gd").picked = {}
