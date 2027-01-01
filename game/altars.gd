extends "res://game/job.gd"
# THREE ALTARS, the objective of the cathedral: the church is dark, and each altar whose candles burn gives back the lamps around the altar. F kept down lights one candle after the other.
# Enemies who come near an altar put the candles out again, one after the other, so the player has to clear the ground around an altar first. When all three burn at the same time, the light
# goes through the whole church.

const MANY := 3
const CANDLES := 9
const LIGHTS := 2.4 # seconds with F down until all candles of an altar burn
const DIES := 0.2 # share of an altar's candles that one enemy puts out in a second
const NEAR := 1.7 # metres from the altar to an enemy who does
const FLAME := "ffb040"
const DIM := 0.16 # share of the lamps' light that is left at first: dark, but the player finds the way

var at: Array[Vector3] = [] # the middle of each altar, on the floor
var fronts: Array[Vector3] = [] # which way each altar looks
var lit: Array[float] = [0.0, 0.0, 0.0]
var flames := [] # for each altar: the flames, one mesh for each candle
var lamps: Array[OmniLight3D] = []
var embers: Array[Node3D] = [] # the red glass that hangs over an altar until the candles burn
var shone: Array[bool] = [false, false, false] # the lamps around are on

func builds(plan: Dictionary, taken: Dictionary, b: Arena.Mason.Site) -> void:
	for cell in places(plan, taken, MANY, true):
		if b.tired(): await b.go
		solid.append(cell)
		var wall := wall_by(plan, cell)
		var front := -Vector3(wall.x, 0, wall.y) if wall else Vector3.BACK
		at.append(arena.cell_center(cell.x, cell.y) - front * 0.35)
		fronts.append(front)
		altar(at[-1], front)

func altar(here: Vector3, front: Vector3) -> void:
	var root := Node3D.new()
	root.position = here
	root.rotation.y = atan2(front.x, front.z)
	add_child(root)
	var d := Arena.Dressing.new({}, rng.randi())
	for box: Array in [[Vector3(1.9, 0.16, 1.2), Vector3(0, 0.08, 0.1), "4a4542"], [Vector3(1.5, 0.78, 0.6), Vector3(0, 0.55, -0.05), "6b645e"], [Vector3(1.7, 0.1, 0.74), Vector3(0, 0.99, -0.05), "7d756d"],
			[Vector3(0.62, 0.012, 0.76), Vector3(0, 1.047, -0.05), "5a1620"], [Vector3(0.62, 0.5, 0.012), Vector3(0, 0.79, 0.326), "5a1620"], [Vector3(0.62, 0.04, 0.016), Vector3(0, 0.56, 0.328), "c8a040"],
			[Vector3(0.3, 0.3, 0.05), Vector3(-0.52, 0.6, 0.26), "5b5550"], [Vector3(0.3, 0.3, 0.05), Vector3(0.52, 0.6, 0.26), "5b5550"],
			[Vector3(0.1, 0.9, 0.08), Vector3(0, 1.5, -0.3), "b08a3a"], [Vector3(0.5, 0.1, 0.08), Vector3(0, 1.66, -0.3), "b08a3a"], [Vector3(0.24, 0.08, 0.16), Vector3(0, 1.08, -0.3), "b08a3a"]]:
		d.add(box[0], box[1], d.paint(box[2], 0.35 if box[2] in ["c8a040", "b08a3a"] else 0.0))
	var mine: Array[MeshInstance3D] = []
	for k in CANDLES:
		var tall := rng.randf_range(0.12, 0.34)
		var x := -0.72 + 1.44 * k / (CANDLES - 1)
		var z := 0.12 if k % 2 else -0.08
		if absf(x) < 0.12:
			z = 0.16
		d.add(Vector3(0.07, tall, 0.07), Vector3(x, 1.04 + tall / 2, z), d.paint("d8cfb4"))
		var flame := Arena.mesh_box(Vector3(0.035, 0.09, 0.035), Arena.glow(Color(FLAME), 3.4), Vector3(x, 1.1 + tall, z))
		flame.hide()
		root.add_child(flame)
		mine.append(flame)
	Arena.batch(root, d.boxes)
	Arena.hard(root, [[Vector3(0, 0.08, 0.1), Vector3(1.9, 0.16, 1.2)], [Vector3(0, 0.6, -0.05), Vector3(1.6, 0.9, 0.66)]])
	flames.append(mine)
	var ember := Node3D.new()
	ember.position = Vector3(0.95, 2.05, 0.25)
	ember.add_child(Arena.mesh_box(Vector3(0.13, 0.2, 0.13), Arena.glow(Color("ff3a1c"), 2.2)))
	for box: Array in [[Vector3(0.17, 0.03, 0.17), Vector3(0, 0.115, 0)], [Vector3(0.1, 0.04, 0.1), Vector3(0, -0.12, 0)], [Vector3(0.016, 1.9, 0.016), Vector3(0, 1.08, 0)]]:
		ember.add_child(Arena.mesh_box(box[0], Arena.matte(Color("8a6a30")), box[1]))
	var red := Arena.lamp_of(Color("ff4a28"), 4.4, 1.6, Vector3(0, 0, 0.25))
	red.name = "light"
	ember.add_child(red)
	root.add_child(ember)
	embers.append(ember)
	var lamp := Arena.lamp_of(Color(FLAME), 7.0, 0.0, Vector3(0, 1.75, 0.5))
	lamp.hide()
	root.add_child(lamp)
	lamps.append(lamp)

func begins() -> void:
	if arena.shell:
		arena.shell.cut_power(true, DIM)

func line() -> String:
	return "LIGHT THE ALTARS  %d OF %d BURN" % [burning(), MANY]

func share() -> float:
	return (lit[0] + lit[1] + lit[2]) / MANY

func burning() -> int:
	return lit.filter(func(much: float) -> bool: return much >= 1).size()

func next_place() -> Variant:
	var best: Variant = null
	for i in at.size():
		var here := to_global(at[i]) + Vector3.UP * 1.9
		if lit[i] < 1 and (best == null or here.distance_to(arena.player.position) < best[0].distance_to(arena.player.position)):
			best = [here, "ALTAR", 3.0]
	return best

func mine_now() -> int:
	for i in at.size():
		if lit[i] < 1 and is_at(to_global(at[i]), 1.75, 0.5):
			return i
	return -1

func prompt() -> String:
	return "[F] LIGHT THE CANDLES" if mine_now() >= 0 else ""

func use() -> void:
	arena.play("lamp_match", arena.player.position)

func does(v: Array) -> void:
	if arena.Coop.fits(v, [TYPE_INT, TYPE_FLOAT]) and v[0] in range(at.size()):
		lit[v[0]] = minf(lit[v[0]] + clampf(v[1], 0, 0.3), 1)

func runs(delta: float) -> void:
	if holds_on() and Engine.get_physics_frames() % 6 == 0:
		acts([mine_now(), 6.0 / 60 / LIGHTS])
	if leads():
		for i in at.size():
			for e: Node3D in arena.near(to_global(at[i]), NEAR):
				if lit[i] > 0 and e.health > 0 and e.rising <= 0 and not e.thrown:
					lit[i] = maxf(lit[i] - DIES * delta, 0)
	show_flames(delta)
	if leads() and burning() == MANY and clock > 1:
		finish()

func show_flames(delta: float) -> void:
	for i in flames.size():
		var many := ceili(lit[i] * CANDLES - 0.01) if lit[i] < 1 else CANDLES
		for k in CANDLES:
			var flame: MeshInstance3D = flames[i][k]
			if flame.visible != (k < many):
				flame.visible = k < many
				if k < many:
					arena.play("wick", flame.global_position, 1.3, -7)
				else:
					arena.only_here(puff.bind(flame.global_position))
			if flame.visible: # each flame flickers alone
				flame.scale = Vector3(1, 0.8 + 0.35 * sin(clock * (9 + k) + k * 2.1), 1)
		lamps[i].visible = many > 0
		lamps[i].light_energy = lerpf(lamps[i].light_energy, 3.2 * many / CANDLES * (0.93 + 0.07 * sin(clock * 11 + i)), 1 - exp(-delta * 9))
		if (lit[i] >= 1) != shone[i]:
			shone[i] = lit[i] >= 1
			embers[i].get_node("light").visible = not shone[i]
			if shone[i]:
				arena.play("current", to_global(at[i]), 0.8, -4)
				arena.player.rattle(0.3)
				if arena.shell:
					arena.shell.restore(to_global(at[i]), at.map(to_global))

func puff(here: Vector3) -> void:
	arena.play("wick", here, 0.7, -3)
	var smoke = arena.burst(here, Color("6a6460"), 3, 0.05)
	smoke.direction = Vector3.UP
	smoke.fastest = 0.8
	smoke.gravity = 0.6
	smoke.life = 1.1

func ends() -> void:
	lit.fill(1.0)
	show_flames(1.0)
	arena.hud.announce("THE CHURCH IS BRIGHT AGAIN")
	arena.play("reckoning", null, 1.2)
	arena.player.rattle(0.8)
	arena.city.bolt.glow(0.9)
	if arena.shell:
		arena.shell.cut_power(false)
	for i in at.size(): # a wave of light and heat goes out from each altar, and throws every enemy there off the feet
		var here := to_global(at[i]) + Vector3.UP
		var ring = arena.burst(here, Color("ffd890"), 60, 0.09)
		ring.fastest = 11
		ring.life = 0.9
		if leads():
			for e: Node3D in arena.near(here, 5.0):
				if e.health > 0 and not e.boss:
					arena.hurl(e, ((e.position - here) * Vector3(1, 0, 1)).normalized() + Vector3.UP * 0.4, 9, 60)

func after(delta: float) -> void:
	show_flames(delta)

func about() -> Array:
	return [Array(lit)]

func catch_up(v: Array) -> void:
	if v.size() == 1 and v[0] is Array and v[0].size() == MANY and v[0].all(func(much: Variant) -> bool: return much is float):
		for i in MANY:
			lit[i] = clampf(v[0][i], 0, 1)

func is_over() -> void: # burnt down
	if arena.shell and arena.shell.is_inside_tree() and arena.job == self:
		arena.shell.cut_power(false)
	for mine: Array in flames:
		for flame: MeshInstance3D in mine:
			flame.hide()
	for lamp in lamps:
		lamp.hide()
	for ember in embers:
		ember.get_node("light").hide()
		(ember.get_child(0) as MeshInstance3D).material_override = arena.slate
