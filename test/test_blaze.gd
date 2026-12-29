extends "res://test/test_fps.gd"
# "blaze": fire that eats what the fire touches (blaze.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_blaze.gd -- blaze

const Floors := preload("res://game/floors.gd")
const Wreck := preload("res://game/wreck.gd")

func _initialize() -> void:
	await blaze()
	finish()

# A floor of that theme in some tower: [tower, floor].
func floor_of(theme: String, weathers: Array) -> Array:
	for tower_seed in range(1, 200):
		for n in [2, 3, 4, 6, 7, 8, 9, 11, 12, 13]:
			if Floors.theme(tower_seed, n).name == theme and Floors.weather(tower_seed, n) in weathers and Floors.generate(tower_seed, n).values().count("c") >= 6:
				return [tower_seed, n]
	return []

func on_floor(theme: String, weathers := ["clear", "mist", "snow", "ember"]) -> Node3D:
	var at := floor_of(theme, weathers)
	check(at.size() == 2, "a tower with %s (%s)" % [theme, at])
	var a: Node3D = load("res://game/arena.tscn").instantiate()
	a.tower_seed = at[0]
	root.add_child(a)
	while not a.loaded:
		await process_frame
	a.need_mouse = false
	a.player.god = true
	a.timer = INF
	a.to_spawn = 9
	a.go_to_floor(at[1])
	await frames(200)
	clear(a)
	a.city.now = a.city.want.duplicate()
	for key: String in ["haze", "light"]:
		a.city.now[key] = Color(a.city.want[key])
	return a

# Everything that burns there, crates first.
func fuel(a, sign_: String) -> Array:
	var all: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == sign_ and a.blaze.what(c) != "")
	all.sort()
	return all

func blaze() -> void:
	var a = await on_floor("THE CATACOMBS")
	var b = a.blaze
	var all := fuel(a, "c")
	check(all.size() >= 6 and b.what(all[0]) == "coffin", "coffins burn (%d)" % all.size())
	check(a.map.keys().all(func(c: Vector2i) -> bool: return a.map[c] == "c" or b.what(c) == ""), "stone walls and a floor of earth don't")
	var open: Array = a.map.keys().filter(func(at: Vector2i) -> bool: return a.map[at] == ".") # every place that the first place can be reached from
	var gets := func(at: Vector2i) -> bool: return a.path(a.cell_center(at.x, at.y), a.cell_center(open[0].x, open[0].y)).has(open[0])
	open = open.filter(gets)
	var c: Vector2i = all[0]
	seed(1)
	b.catches(c, b.spot(c) + Vector3(-1, 0.8, 0), Array(range(99)).size()) # so many jumps that the fire goes nowhere else
	check(c in b.cells and b.flames.multimesh.visible_instance_count > 5, "a coffin catches")
	await frames(60 * 6)
	var glows := 0
	for i in 1024:
		var g: float = a.holes.blocks.get_pixelv(a.holes.dot(c, i)).g if c in a.holes.slot else 0.0
		glows += int(g > 0.02 and g < 0.5)
	check(glows > 30, "after some seconds the blocks glow (%d)" % glows)
	check(b.lamps.size() == 1 and b.lamps[0].light_energy > 1, "and the fire lights the room (%s)" % [b.lamps.map(func(l: OmniLight3D) -> float: return l.light_energy)])
	var took := 6.0
	while c in b.cells and took < 40:
		await frames(30)
		took += 0.5
	check(took < 25, "every fire ends (%.0f s)" % took)
	check(a.map[c] == "." and not a.grid.is_point_solid(c), "the coffin has burnt down, and the way is open")
	await frames(90)
	check(b.lamps.is_empty() and b.flames.multimesh.visible_instance_count == 0, "nothing burns any more, and no lamp stays")
	check(not b.catches(c, b.spot(c), 0), "nothing burns twice")
	# A fire jumps
	var most := 0
	took = 0
	for next: Vector2i in all.slice(-3): # one fire in some dozens goes out before the fire jumps
		if b.black.size() > 2:
			break
		b.catches(next, b.spot(next) + Vector3.UP, 0)
		while b.cells and took < 200:
			await frames(60)
			took += 1
			most = maxi(most, b.cells.size())
	check(b.black.size() > 2 and most <= b.MOST and took < 200, "the fire jumps on, and ends (%d coffins, %d at once, %d s)" % [b.black.size() - 1, most, took])
	# Enemies and the player
	all = fuel(a, "c").filter(func(at: Vector2i) -> bool: return at not in b.black)
	check(all.size() > 0, "some coffins are left")
	c = all[0]
	b.catches(c, b.spot(c) + Vector3.UP, 99)
	await frames(150)
	var beside := Vector3.INF
	for way: Vector2i in Floors.WAYS:
		if a.map.get(c + way) == ".":
			beside = b.spot(c) + Vector3(way.x, 0, way.y) * 1.35
	var e = dummy(a, beside, "walker")
	await frames(40)
	check(a.player.smith.fires.any(func(f: Array) -> bool: return is_same(f[0], e)), "an enemy who touches the fire burns")
	clear(a)
	a.player.god = false
	a.player.health = 100
	a.player.edge.ends() # a coffin that blew up may have thrown the player over the edge, and a player who hangs there doesn't burn
	a.player.position = beside
	for k in 240:
		a.player.position = beside
		await physics_frame
		if k > 90 and a.player.health < 100:
			break
	check(a.player.health < 100 and a.player.health > 60, "the fire hurts a player who stands there (%d left) %s" % [a.player.health, [c in b.cells, b.cells.get(c, {}).get("t"), a.player.safe, a.player.holds.now(), a.player.edge.how, a.player.last.how, a.player.fall.how, a.player.down, a.over]])
	a.player.god = true
	check(b.weighed.size() > 0 and b.weighed.keys().all(func(at: Vector2i) -> bool: return not a.grid.is_in_boundsv(at) or a.grid.get_point_weight_scale(at) > 1), "enemies would rather walk around the fire")
	check(open.size() > 50 and open.all(gets), "but a fire shuts nobody in")
	var next: Array = fuel(a, "c").filter(func(at: Vector2i) -> bool: return at not in b.black)
	if next:
		e = dummy(a, b.spot(next[0]) + Vector3(1.35, 0, 0), "walker")
		e.position = b.spot(next[0]) + Vector3(1.35, 0, 0)
		for k in 60 * 12:
			e.position = b.spot(next[0]) + Vector3(1.35, 0, 0)
			a.player.smith.light(e, 3.0, 1)
			await physics_frame
			if next[0] in b.cells:
				break
		check(next[0] in b.cells, "and carries the fire on")
	clear(a)
	# The floor remembers
	for k in 200:
		await frames(10)
		if not b.cells:
			break
	var state: Array = b.about(true)
	var had: int = b.black.size()
	a.go_to_floor(a.wave)
	await frames(200)
	check(b.black.is_empty() and b.cells.is_empty(), "a new floor has not burnt")
	b.recalls(state)
	check(b.black.size() == state.filter(func(s: Array) -> bool: return b.what(s[0]) != "").size() and had > 0, "what has burnt stays black for a friend, or when the player comes back")
	a.free()
	# Rain
	a = await on_floor("THE SCAFFOLD", ["rain"])
	b = a.blaze
	all = fuel(a, "c")
	check(all.size() > 0 and b.drowns(all[0]), "rain falls on the pallets")
	b.catches(all[0], b.spot(all[0]) + Vector3.UP, 0)
	await frames(60)
	check(all[0] in b.cells, "a fire starts in the rain")
	await frames(60 * 4)
	check(b.cells.is_empty() and a.map[all[0]] == "c" and b.black.size() == 1, "and the rain puts the fire out before the pallet is gone")
	a.explode(b.spot(all[1]) + Vector3(2.6, 0.5, 0), 4)
	await frames(3)
	a.free()
	# Hedges and carpet
	a = await on_floor("THE GREENHOUSE", ["clear"])
	b = a.blaze
	var hedges := fuel(a, "#").filter(func(at: Vector2i) -> bool: return a.holes.may_fall(at))
	check(hedges.size() > 0, "hedges burn (%d)" % hedges.size())
	var walls: int = a.map.values().count("#")
	hedges.sort_custom(func(m: Vector2i, n: Vector2i) -> bool: return hedges.count(m + Vector2i.LEFT) + hedges.count(m + Vector2i.RIGHT) + hedges.count(m + Vector2i.UP) + hedges.count(m + Vector2i.DOWN) > hedges.count(n + Vector2i.LEFT) + hedges.count(n + Vector2i.RIGHT) + hedges.count(n + Vector2i.UP) + hedges.count(n + Vector2i.DOWN))
	b.catches(hedges[0], b.spot(hedges[0]) + Vector3.UP, 0) # in the middle of the other hedges
	took = 0
	while b.cells and took < 240:
		await frames(60)
		took += 1
	check(took < 240 and a.map.values().count("#") < walls, "a hedge burns down, and the fire ends (%d of %d walls stand, %d s)" % [a.map.values().count("#"), walls, took])
	a.free()
	a = await on_floor("THE OFFICES", ["clear"])
	b = a.blaze
	all = fuel(a, ".")
	check(all.size() > 20, "carpet burns (%d)" % all.size())
	var holes_were: int = Wreck.list(a).size()
	for k in 3:
		b.catches(all[all.size() * (k + 1) / 5], b.spot(all[all.size() * (k + 1) / 5]), 0)
	took = 0
	var costs := []
	while b.cells and took < 240:
		for k in 60:
			await physics_frame
			var began := Time.get_ticks_usec()
			b.step(0.0)
			b.tick -= 1.0 / 60
			costs.append(Time.get_ticks_usec() - began)
		took += 1
	costs.sort()
	print("     a step of the fire: ", costs[costs.size() / 2], " us, at worst ", costs[-1])
	print("     cells of the floor that gave way: ", Wreck.list(a).size() - holes_were, ", burnt: ", b.black.size())
	check(took < 240 and Wreck.list(a).size() <= b.PITS, "a carpet burns, and the fire ends (%d s)" % took)
	a.free()
	await frames(3)
