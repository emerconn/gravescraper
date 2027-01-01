extends "res://game/job.gd"
# LIGHT THE FLARE, the objective of the refinery: a flare stack stands at the edge of the floor, and the gas is off. F kept down opens two gas wheels, far from each other. Then gas hisses out of
# the burner up there and out of the pilot at the foot, and anything hot lights the stack: a shot at the burner or the pilot, an explosion, fire, a burning enemy, or a blow that strikes sparks.
# A column of fire goes up, burning drops rain on the enemies, and after FLAMES seconds the stack is red and soft, breaks over the stump and falls off the tower: the next floor needs the room.

const Derrick := preload("res://game/derrick.gd")
const Valves := preload("res://game/valves.gd")
const MANY := 2
const TURNS := 2.6 # seconds with F down until a wheel is open
const PIVOT := 1.3 # how high the stump is,
const HIGH := 10.4 # and how long the rest
const PILOT := Vector3(0, 1.0, 0.62)
const FLAMES := 5.0
const FALLS := 2.6 # seconds from the first crack until the stack lies over the edge
const GONE := FLAMES + FALLS + 1.3
const DROP := 1.1 # seconds that a burning drop is in the air
const FIRES := ["ff7a20", "ffb040", "ff5a14"]
const HOT := Color("ff5a1c")

var open: Array[float] = [0.0, 0.0] # how far each wheel is open
var spots: Array[Vector3] = []
var fronts: Array[Vector3] = []
var rigs: Array[Node3D] = [] # the pipes with the wheels (`standpipe` in valves.gd)
var was_open: Array[bool] = [false, false]
var heard := 0.0
var valves := Valves.new()
var foot := Vector3.ZERO # of the stack
var out := Vector3.BACK # the way off the tower
var stump := Node3D.new()
var mast := Node3D.new()
var boxes := [] # of the mast, which glow in the end
var lamp: OmniLight3D
var signs: Array[MeshInstance3D] = [] # the lamps at the burner and at the pilot: dark without gas
var hiss := 0.0
var drops := [] # [from, to, seconds, block]
var next_drop := 0.0

# --- What stands there ---

func builds(plan: Dictionary, taken: Dictionary, b: Arena.Mason.Site) -> void:
	valves.arena = arena
	valves.goal = self
	add_child(valves)
	var edge := by_edge(plan, taken)
	foot = arena.cell_center(edge[0].x, edge[0].y)
	out = Vector3(edge[1].x, 0, edge[1].y)
	taken[edge[0]] = Vector2i.ZERO
	solid.append(edge[0])
	stack()
	if b.tired(): await b.go
	for cell in places(plan, taken, MANY):
		var ways := Floors.WAYS.filter(func(way: Vector2i) -> bool: return plan.get(cell + way, " ") == ".")
		var front: Vector2i = ways[rng.randi() % ways.size()] if ways else Vector2i.DOWN
		solid.append(cell)
		spots.append(arena.cell_center(cell.x, cell.y))
		fronts.append(Vector3(front.x, 0, front.y))
		valves.standpipe(spots[-1], fronts[-1])
		if b.tired(): await b.go

# The cell at the outer edge, and the way out. No walkway over the cell, and floor on the other three sides.
func by_edge(plan: Dictionary, taken: Dictionary) -> Array:
	var inside := Floors.area(arena.tower_seed, number).grow(-1)
	var rig: Node3D = get_parent().get_node_or_null("rig")
	var decks: Dictionary = rig.rig.decks if rig else {}
	var stairs := Vector2(Arena.stairs_of(number).cells.get_center())
	var best := []
	var most := -INF
	for cell: Vector2i in Floors.shuffled(plan.keys(), str(rng.randi())):
		if plan[cell] != "." or not inside.has_point(cell) or cell in taken or Floors.kept_clear(cell, number):
			continue
		for way: Vector2i in Floors.WAYS:
			if inside.has_point(cell + way):
				continue
			var side := Vector2i(way.y, way.x)
			var around := [cell - way, cell + side, cell - side, cell - way + side, cell - way - side]
			var worth := minf(Vector2(cell).distance_to(stairs), 14) + rng.randf()
			for c: Vector2i in around:
				worth -= 0.0 if plan.get(c, " ") in ".S" else 6.0
			for c: Vector2i in around + [cell]:
				worth -= 9.0 if Vector3i(c.x, 1, c.y) in decks else 0.0
			if worth > most:
				most = worth
				best = [cell, way]
	return best if best else [places(plan, taken, 1)[0], Vector2i.DOWN]

func stack() -> void:
	for part: Node3D in [stump, mast]:
		part.position = foot
		part.rotation.y = atan2(-out.x, -out.z) # the pilot and the ladder look at the floor
		add_child(part)
	mast.position.y += PIVOT
	var d := Arena.Dressing.new({}, 0)
	d.add(Vector3(1.6, 0.4, 1.6), Vector3(0, 0.2, 0), d.paint("55504a"))
	d.add(Vector3(0.64, 1.0, 0.64), Vector3(0, 0.85, 0), d.paint("3c4146", 0.5))
	d.add(Vector3(0.9, 0.12, 0.9), Vector3(0, PIVOT - 0.08, 0), d.paint("8a9096", 0.6))
	d.add(Vector3(0.5, 0.44, 0.36), PILOT + Vector3(0, -0.02, -0.16), d.paint("c4140c", 0.4)) # the pilot: a red box with a grating
	for k in 4:
		d.add(Vector3(0.05, 0.34, 0.04), PILOT + Vector3(-0.15 + k * 0.1, 0, 0.04), d.paint("1a1a1c", 0.5))
	Arena.batch(stump, d.boxes)
	var m := Arena.Dressing.new({}, 0)
	for k in 8: # red and white, and as thick as a tree
		for turn in 2:
			m.add(Vector3(0.54, HIGH / 8 + turn * 0.002, 0.54), Vector3(0, (k + 0.5) * HIGH / 8, 0), m.paint("d8d2c6" if k % 2 else "b01c12", 0.2), Vector3(0, turn * PI / 4, 0))
	var steel := m.paint("4a5056", 0.5)
	var corner := func(i: int, y: float) -> Vector3: return Vector3([-1, 1, 1, -1][i], 0, [-1, -1, 1, 1][i]) * lerpf(0.78, 0.46, y / HIGH) + Vector3.UP * y
	for i in 4:
		m.boxes.append(Derrick.rod(corner.call(i, 0.0), corner.call(i, HIGH - 0.8), 0.13, steel))
		for k in 5:
			var y := k * (HIGH - 0.8) / 5
			m.boxes.append(Derrick.rod(corner.call(i, y), corner.call((i + 1) % 4, y + (HIGH - 0.8) / 5), 0.07, steel))
			m.boxes.append(Derrick.rod(corner.call(i, y), corner.call((i + 1) % 4, y), 0.08, steel))
	for y: float in [HIGH * 0.5, HIGH - 0.9]: # platforms with railings
		m.add(Vector3(2.0, 0.08, 2.0), Vector3(0, y, 0), steel)
		for side: float in [-1, 1]:
			m.add(Vector3(2.0, 0.06, 0.06), Vector3(0, y + 0.9, side), m.paint("c8941c", 0.4))
			m.add(Vector3(0.06, 0.06, 2.0), Vector3(side, y + 0.9, 0), m.paint("c8941c", 0.4))
			for end: float in [-1, 1]:
				m.add(Vector3(0.06, 0.9, 0.06), Vector3(side, y + 0.45, end), m.paint("c8941c", 0.4))
	for side: float in [-0.2, 0.2]: # the ladder
		m.add(Vector3(0.05, HIGH - 1, 0.05), Vector3(side, HIGH / 2 - 0.5, 0.94), steel)
	for k in 15:
		m.add(Vector3(0.4, 0.04, 0.04), Vector3(0, 0.3 + k * 0.62, 0.94), steel)
	m.add(Vector3(1.0, 0.7, 1.0), Vector3(0, HIGH + 0.3, 0), m.paint("2a2624", 0.5)) # the burner
	m.add(Vector3(1.0, 0.7, 1.0), Vector3(0, HIGH + 0.301, 0), m.paint("2a2624", 0.5), Vector3(0, PI / 4, 0))
	for k in 8:
		m.add(Vector3(0.14, 0.4, 0.14), Vector3(cos(k * PI / 4), 0, sin(k * PI / 4)) * 0.5 + Vector3.UP * (HIGH + 0.8), m.paint("8a9096", 0.6))
	Arena.batch(mast, m.boxes)
	boxes = m.boxes
	for b: Array in boxes:
		b.append(b[3].get_instance_color(b[4]))
	for k in 4:
		signs.append(Arena.mesh_box(Vector3(0.3, 0.3, 0.3), Arena.glow(Color("ffb030"), 3.6), Vector3([0.62, -0.62, 0, 0][k], HIGH + 0.3, [0, 0, 0.62, -0.62][k])))
		mast.add_child(signs[-1])
	signs.append(Arena.mesh_box(Vector3(0.36, 0.24, 0.04), Arena.glow(Color("ffb030"), 3.6), PILOT + Vector3(0, 0, 0.01)))
	stump.add_child(signs[-1])
	for s in signs:
		s.hide()
	Arena.hard(stump, [[Vector3(0, 0.2, 0), Vector3(1.6, 0.4, 1.6)], [Vector3(0, 0.85, 0), Vector3(0.64, 1.0, 0.64)]])
	Arena.hard(stump, [[PILOT + Vector3(0, -0.02, -0.14), Vector3(0.54, 0.5, 0.44)]]).set_meta("burner", true)
	Arena.hard(mast, [[Vector3(0, HIGH / 2, 0), Vector3(0.6, HIGH, 0.6)]])
	Arena.hard(mast, [[Vector3(0, HIGH + 0.4, 0), Vector3(1.5, 1.3, 1.5)]]).set_meta("burner", true)
	lamp = Arena.lamp_of(Color("ffb060"), 9.0, 1.4, foot - out * 1.6 + Vector3.UP * 2.6)
	add_child(lamp)

func light(at: Vector3, color: Color, reach: float) -> OmniLight3D: # for `standpipe`
	var by_wheel := Arena.lamp_of(color, reach, 1.6, at)
	add_child(by_wheel)
	return by_wheel

func burner() -> Vector3:
	return mast.to_global(Vector3(0, HIGH + 0.8, 0))

func pilot() -> Vector3:
	return stump.to_global(PILOT)

# --- Playing ---

func has_gas() -> bool:
	return open.all(func(much: float) -> bool: return much >= 1)

func line() -> String:
	if has_gas():
		return "GAS! SHOOT THE BURNER OF THE STACK"
	return "OPEN THE GAS  %d OF %d" % [open.count(1.0), MANY]

func share() -> float:
	return (open[0] + open[1]) / 2 * 0.8

func next_place() -> Variant:
	if has_gas():
		return [burner() + Vector3.UP * 0.9, "BURNER", 0.0]
	var best: Variant = null
	for i in spots.size():
		var here := to_global(spots[i]) + Vector3.UP * 2.5
		if open[i] < 1 and (best == null or here.distance_to(arena.player.position) < best[0].distance_to(arena.player.position)):
			best = [here, "GAS", 3.0]
	return best

func mine_now() -> int:
	for i in spots.size():
		if open[i] < 1 and is_at(to_global(spots[i]) + fronts[i] * 0.4, 1.7, 0.45):
			return i
	return -1

func prompt() -> String:
	return "[F] KEEP DOWN: OPEN THE GAS" if mine_now() >= 0 else ""

# Wheel 0 or 1 and how much further, or 2: a spark at the burner or the pilot.
func does(v: Array) -> void:
	if not arena.Coop.fits(v, [TYPE_INT, TYPE_FLOAT]):
		return
	if v[0] in range(MANY):
		open[v[0]] = minf(open[v[0]] + clampf(v[1], 0, 0.2), 1)
		if open[v[0]] > 0.995:
			open[v[0]] = 1.0
	elif v[0] == MANY and has_gas():
		finish()

func spark(at: Vector3) -> void:
	arena.play("hull_hit", at, 1.3)
	if has_gas():
		acts([MANY, 1.0])

func met(what: Object, at: Vector3, _damage: float) -> void:
	if is_instance_valid(what) and what.has_meta("burner") and is_ancestor_of(what):
		spark(at)

func shock(at: Vector3, reach: float, _share: float) -> void:
	heated(at, reach)

func heated(at: Vector3, reach: float) -> void:
	for here: Vector3 in [burner(), pilot()]:
		if here.distance_to(at) < reach + 0.5:
			spark(here)
			return

func runs(delta: float) -> void:
	if holds_on() and Engine.get_physics_frames() % 6 == 0:
		acts([mine_now(), 6.0 / 60 / TURNS])
	heard -= delta
	for i in MANY:
		var wheel := valves.wheels[i]
		var to := -open[i] * TAU * 1.5
		if absf(to - wheel.rotation.z) > 0.001:
			wheel.rotation.z = lerpf(wheel.rotation.z, to, 1 - exp(-delta * 9))
			if heard <= 0 and absf(to - wheel.rotation.z) > 0.05:
				heard = 0.4
				var here := to_global(spots[i]) + Vector3.UP * 1.2
				arena.play("wheel_cry", here, 0.7 + open[i] * 0.35, -2)
				arena.only_here(gas.bind(here, 8))
		if open[i] >= 1 and not was_open[i]:
			was_open[i] = true
			opens(i)
	for k in signs.size(): # with gas the lamps at the burner and the pilot flash
		signs[k].visible = has_gas() and fmod(clock, 0.6) < 0.38
	if has_gas():
		hiss -= delta
		if hiss <= 0:
			hiss = 0.16
			arena.only_here(func() -> void:
				gas(burner(), 14)
				gas(pilot() - out * 0.1, 4))
			if int(clock * 2) != int((clock - 0.17) * 2):
				arena.play("steam_line", pilot(), 1.25, -7)

func gas(at: Vector3, many: int) -> void:
	var cloud = arena.burst(at, Color("a8c0a0"), many, 0.16)
	cloud.smoke = true
	cloud.direction = Vector3.UP
	cloud.spread = 24
	cloud.slowest = 1.5
	cloud.fastest = 4
	cloud.gravity = 0.8
	cloud.life = 1.0

func opens(i: int) -> void:
	var here := to_global(spots[i]) + Vector3.UP * 1.9
	rigs[i].get_node("dial").material_override = Arena.glow(Color("60ff70"), 1.4)
	arena.play("valve_stop", here)
	arena.play("blowoff", here, 1.1)
	arena.player.rattle(0.6)
	arena.only_here(gas.bind(here, 40))
	if has_gas():
		arena.hud.announce("GAS\nSHOOT THE BURNER", true)
		arena.play("pipe_anger", burner(), 0.9, 3)

# --- The flare ---

func ends() -> void:
	open.fill(1.0)
	arena.hud.announce("THE FLARE BURNS", true)
	for s in signs:
		s.hide()
	lamp.position = mast.position + Vector3.UP * (HIGH + 2.5)
	lamp.light_color = Color("ff8a38")
	lamp.omni_range = 60
	lamp.omni_attenuation = 0.6 # the light of the flare reaches the far side of the floor
	arena.only_here(func() -> void:
		arena.breaks.show_blast(burner() + Vector3.UP, 5.0, "")
		var flash = arena.burst(burner() + Vector3.UP * 2, Color("fff0c8"), 24, 1.6)
		flash.shine = 6
		flash.life = 0.25
		flash.fastest = 9)
	arena.play("ignite", burner(), 0.7, 6)
	arena.play("boom", burner(), 0.8, 2)
	arena.player.rattle(1.6)
	arena.city.bolt.glow(1.0, burner())
	if leads(): # the pressure of the first flame throws everybody at the foot down
		for e: Node3D in arena.near(to_global(foot), 7.0):
			if e.health > 0 and not e.boss and not e.giant and e.rising <= 0:
				arena.hurl(e, ((e.position - to_global(foot)) * Vector3(1, 0, 1)).normalized() + Vector3.UP * 0.3, 11, 150)

func after(delta: float) -> void:
	if since < GONE:
		burns(delta)
	rains(delta)

func burns(delta: float) -> void:
	var before := since - delta
	var strong := smoothstep(0, 0.3, since) * (1 - smoothstep(FLAMES + 0.6, GONE, since))
	lamp.light_energy = 24.0 * strong * randf_range(0.86, 1.0)
	var top := burner()
	var up := mast.global_basis.y.normalized()
	if Engine.get_physics_frames() % 2 == 0 and mast.visible:
		arena.only_here(func() -> void:
			var fire = arena.burst(top + up * 0.4, Color(FIRES[Engine.get_physics_frames() / 2 % 3]), 48, 1.9)
			fire.burns = true
			fire.shine = 3.4
			fire.direction = up
			fire.spread = 13
			fire.slowest = 10
			fire.fastest = 34
			fire.damping = 7
			fire.gravity = 5
			fire.life = 1.0
			fire.smallest = 0.4
			fire.shrinks = true
			if Engine.get_physics_frames() % 12 == 0:
				var smoke = arena.burst(top + up * 11, Color("1c1816"), 12, 1.3)
				smoke.smoke = true
				smoke.shine = 0.5
				smoke.direction = Vector3.UP
				smoke.spread = 40
				smoke.fastest = 6
				smoke.gravity = 3
				smoke.life = 2.2)
	if int(since * 2.2) != int(before * 2.2):
		arena.play("flame", top, randf_range(0.55, 0.7), 5)
		arena.player.rattle(0.28 * strong)
		if int(since * 2.2) % 2 == 0:
			arena.city.bolt.glow(0.6, top)
	if Engine.get_physics_frames() % 6 == 0 and since > 1.5: # the steel turns red from the top down
		for b: Array in boxes:
			var near_top: float = clampf((b[0] as Transform3D).origin.y / HIGH, 0, 1)
			b[3].set_instance_color(b[4], (b[5] as Color).lerp(HOT, smoothstep(0.9 - since / FLAMES, 1.5 - since / FLAMES, near_top) * 0.85))
	if since < FLAMES: # drops that burn rain on the floor, mostly where enemies are
		next_drop -= delta
		if next_drop <= 0:
			next_drop = 0.11
			lets_drop(top)
	elif mast.visible:
		if before < FLAMES:
			arena.play("leg_shear", to_global(foot) + Vector3.UP * PIVOT, 0.7, 5)
			arena.play("groan_steel", top, 0.75, 5)
			arena.player.rattle(1.2)
			arena.hud.announce("THE STACK GOES OVER THE EDGE")
		falls(since - FLAMES)

# The stack breaks over the stump, leans out and slides off the tower.
func falls(t: float) -> void:
	var on := clampf(t / FALLS, 0, 1)
	var late := maxf(t - FALLS * 0.86, 0)
	mast.transform = Transform3D(Basis(Vector3.UP.cross(out), 0.04 * minf(t * 5, 1) + pow(on, 2.6) * 2.0) * Basis(Vector3.UP, atan2(-out.x, -out.z)), foot + Vector3.UP * (PIVOT - 9 * late * late) + out * (on * on * 0.9 + 4 * late))
	if t < 0.5 and Engine.get_physics_frames() % 4 == 0:
		var sparks = arena.burst(to_global(foot) + Vector3.UP * PIVOT, Color("ffc060"), 22, 0.05)
		sparks.shine = 4
		sparks.fastest = 12
	if t > FALLS + 1.2:
		mast.hide()

func lets_drop(top: Vector3) -> void:
	var to: Vector3 = to_global(foot) + Vector3(randfn(0, 6), 0, randfn(0, 6)) - out * 6
	var all: Array = arena.near(to_global(foot), 24.0).filter(func(e: Node3D) -> bool: return e.health > 0 and e.rising <= 0)
	if all and randf() < 0.7:
		to = all.pick_random().position + Vector3(randfn(0, 0.5), 0, randfn(0, 0.5))
	if not arena.is_roof(to):
		return
	to.y = arena.level.position.y
	var block := Arena.mesh_box(Vector3(0.3, 0.3, 0.3), Arena.glow(Color("ffa030"), 4.0))
	arena.game.add_child(block)
	block.global_position = top
	drops.append([top + Vector3.UP * 2, to, 0.0, block])

func rains(delta: float) -> void:
	for d: Array in drops.duplicate():
		d[2] += delta
		var u: float = d[2] / DROP
		var at := (d[0] as Vector3).lerp(d[1], u) + Vector3.UP * 5 * 4 * u * (1 - u) * 0.6
		if not is_instance_valid(d[3]):
			drops.erase(d)
		elif u >= 1:
			drops.erase(d)
			d[3].queue_free()
			lands(d[1])
		else:
			d[3].global_position = at
			d[3].rotation += Vector3(9, 7, 0) * delta
			if Engine.get_physics_frames() % 3 == 0:
				arena.only_here(func() -> void:
					var tail = arena.burst(at, Color("ff8a28"), 5, 0.2)
					tail.burns = true
					tail.shine = 3
					tail.fastest = 1
					tail.life = 0.45
					tail.shrinks = true)

# Burning gas on the floor. Only enemies near the drop burn, and a careless player.
func lands(at: Vector3) -> void:
	arena.only_here(func() -> void:
		var fire = arena.burst(at + Vector3.UP * 0.2, Color("ff7a20"), 24, 0.42)
		fire.burns = true
		fire.shine = 3
		fire.direction = Vector3.UP
		fire.spread = 70
		fire.fastest = 4
		fire.gravity = 2
		fire.life = 0.9
		fire.shrinks = true)
	arena.play("splinter" if randf() < 0.1 else "ignite", at, randf_range(1.2, 1.6), -6)
	arena.splat(at + Vector3.UP * 0.01, Vector3.UP, 1.1, Arena.SOOT, 1)
	if leads():
		arena.blaze.heat(at, 1.4, 0.25)
		for e: Node3D in arena.near(at, 1.7):
			if e.health > 0 and e.rising <= 0:
				e.hurt(int(260 * sqrt(arena.Enemy.toughness(number))))
				if e.health <= 0 and e.pieces:
					e.blacken()
	var me: Node3D = arena.player
	if not me.down and me.position.distance_to(at) < 1.0:
		me.hurt(mini(8, me.health - 1), at)

func shown() -> bool:
	return since > GONE and drops.is_empty()

func about() -> Array:
	return [Array(open)]

func catch_up(v: Array) -> void:
	if v.size() == 1 and v[0] is Array and v[0].size() == MANY and v[0].all(func(much: Variant) -> bool: return much is float):
		for i in MANY:
			open[i] = clampf(v[0][i], 0, 1)

func is_over() -> void: # only the stump is left
	mast.hide()
	for hard: StaticBody3D in mast.find_children("*", "StaticBody3D", true, false):
		hard.queue_free()
	lamp.hide()
	for s in signs:
		s.hide()

func _exit_tree() -> void:
	for d: Array in drops:
		Arena.rid(d[3])
