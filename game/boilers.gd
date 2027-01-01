extends "res://game/job.gd"
# THREE BOILERS, the objective of the boiler house: F kept down opens the valve of a boiler, and the needle climbs into the red. A boiler that the player leaves too early cools down again.
# In the red nothing stops the boiler any more: the drum glows, screams and shoots rivets, and after FUSE seconds the boiler bursts and takes everybody near along. Three bursts are the objective.
# `heat` of a boiler says everything: 0 to 1 is the pressure, 1 to 2 the time until the burst, and from 2 on the boiler is gone.

const Derrick := preload("res://game/derrick.gd")
const Valves := preload("res://game/valves.gd")
const MANY := 3
const FILLS := 3.6 # seconds with F down until the needle is in the red
const COOLS := 0.03 # share of the pressure that a boiler loses in a second when nobody is at the valve
const FUSE := 5.0
const REACH := 7.0
const KILLS := 4.5 # metres in which no enemy lives on, not even as half a body (`clings_on` in enemy.gd)
const HURTS := 60
const HOT := Color("ff5a1c")

var at: Array[Vector3] = [] # the middle of each boiler, on the floor
var fronts: Array[Vector3] = []
var heat: Array[float] = [0.0, 0.0, 0.0]
var fed: Array[float] = [9.0, 9.0, 9.0] # seconds since a player turned the valve
var all: Array[Dictionary] = [] # of each boiler: root, drum (which shakes), wreck, skin: the boxes that glow, needle, wheel, lamp, body, gone, drawn: the heat the skin shows, steam and cry: seconds until the next

func builds(plan: Dictionary, taken: Dictionary, b: Arena.Mason.Site) -> void:
	for cell in places(plan, taken, MANY, true):
		if b.tired(): await b.go
		solid.append(cell)
		var wall := wall_by(plan, cell)
		var front := -Vector3(wall.x, 0, wall.y) if wall else Vector3.BACK
		at.append(arena.cell_center(cell.x, cell.y) - front * 0.2)
		fronts.append(front)
		boiler(at[-1], front)

# An octagon out of four boxes, as wide as `wide`.
func ring(d: Arena.Dressing, wide: float, high: float, y: float, color: String, shine := 0.5) -> void:
	for k in 4:
		d.add(Vector3(wide, high + k * 0.002, wide * 0.414), Vector3(0, y, 0), d.paint(color, shine), Vector3(0, k * PI / 4, 0))

func boiler(here: Vector3, front: Vector3) -> void:
	var root := Node3D.new()
	root.position = here
	root.rotation.y = atan2(front.x, front.z)
	add_child(root)
	var drum := Node3D.new()
	root.add_child(drum)
	var skin := Arena.Dressing.new({}, 0)
	ring(skin, 1.5, 2.3, 1.45, "7a2a1c", 0.4)
	ring(skin, 1.1, 0.3, 2.74, "7a2a1c", 0.4)
	Arena.batch(drum, skin.boxes)
	var d := Arena.Dressing.new({}, 0)
	for y: float in [0.36, 1.1, 1.86, 2.56]:
		ring(d, 1.6, 0.12, y, "b08a3a", 0.7)
		for k in 8: # rivets
			d.add(Vector3.ONE * 0.07, Vector3(cos(k * PI / 4 + 0.39), 0, sin(k * PI / 4 + 0.39)) * 0.83 + Vector3.UP * y, d.paint("d8b45a", 0.8))
	ring(d, 0.5, 0.2, 2.96, "3c4146")
	d.add(Vector3(0.28, 1.0, 0.28), Vector3(0, 3.5, 0), d.paint("5a5a5a", 0.6)) # up into the ceiling
	d.add(Vector3(0.44, 0.1, 0.44), Vector3(0, 3.9, 0), d.paint("3c4146", 0.6))
	d.add(Vector3(0.14, 2.6, 0.14), Vector3(0.84, 1.5, 0.1), d.paint("8a5a2a", 0.7)) # the gas comes up beside the drum
	d.add(Vector3(0.14, 0.14, 0.8), Vector3(0.84, 1.24, 0.44), d.paint("8a5a2a", 0.7))
	d.add(Vector3(0.84, 0.14, 0.14), Vector3(0.42, 1.24, 0.82), d.paint("8a5a2a", 0.7))
	d.add(Vector3(0.86, 0.5, 0.16), Vector3(0, 0.66, 0.74), d.paint("1c1815", 0.5)) # the door of the fire
	Arena.batch(drum, d.boxes)
	for k in 5:
		drum.add_child(Arena.mesh_box(Vector3(0.09, 0.32, 0.03), Arena.glow(Color("ff7a20"), 3.4), Vector3(-0.3 + k * 0.15, 0.66, 0.84)))
	var dial: Node3D = Derrick.gauge()
	dial.scale = Vector3.ONE * 0.31
	dial.position = Vector3(0, 2.08, 0.84)
	drum.add_child(dial)
	var wheel := MeshInstance3D.new()
	wheel.mesh = Valves.wheel_mesh()
	wheel.scale = Vector3.ONE * 0.72
	wheel.position = Vector3(0, 1.24, 0.96)
	drum.add_child(wheel)
	var base := Arena.Dressing.new({}, 0)
	base.add(Vector3(1.8, 0.22, 1.8), Vector3(0, 0.11, 0), base.paint("3a3430", 0.2))
	Arena.batch(root, base.boxes)
	# What is left: torn plates around a hole full of embers
	var wreck := Node3D.new()
	var torn := Arena.Dressing.new({}, 0)
	for k in 8:
		var turn := k * PI / 4
		var high := rng.randf_range(0.35, 1.15)
		torn.add(Vector3(0.58, high, 0.05), Vector3(sin(turn) * 0.78, 0.2 + high / 2, cos(turn) * 0.78), torn.paint(["2a1c18", "3a2018"][k % 2], 0.4), Vector3(rng.randf_range(0.15, 0.6), turn, rng.randf_range(-0.15, 0.15)))
	for k in 6:
		torn.add(Vector3(0.3, 0.14, 0.24), Vector3(rng.randf_range(-0.45, 0.45), 0.27, rng.randf_range(-0.45, 0.45)), Arena.glow(Color("ff5a18"), 2.2), Vector3(0, rng.randf() * 3, 0.2))
	torn.add(Vector3(0.28, 0.5, 0.28), Vector3(0, 3.74, 0), torn.paint("2a2624", 0.5), Vector3(0.1, 0, 0.16)) # the end of the pipe in the ceiling
	Arena.batch(wreck, torn.boxes)
	wreck.hide()
	root.add_child(wreck)
	Arena.hard(root, [[Vector3(0, 0.11, 0), Vector3(1.8, 0.22, 1.8)]])
	var body := Arena.hard(root, range(4).map(func(k: int) -> Array: return [Vector3(0, 1.5, 0), Vector3(1.5, 2.8, 0.62), k * PI / 4]))
	var lamp := Arena.lamp_of(Color("ff7a30"), 7.0, 1.3, Vector3(0, 1.1, 1.5))
	root.add_child(lamp)
	all.append({root = root, drum = drum, wreck = wreck, skin = skin.boxes, own = skin.boxes[0][3].get_instance_color(skin.boxes[0][4]), needle = dial.get_node("needle"), wheel = wheel, lamp = lamp, body = body, gone = false, drawn = 0.0, steam = 0.0, cry = 0.0})

# --- Playing ---

func gone() -> int:
	return heat.filter(func(much: float) -> bool: return much >= 2).size()

# The boiler that bursts next, or -1.
func next_burst() -> int:
	var best := -1
	for i in heat.size():
		if heat[i] >= 1 and heat[i] < 2 and (best < 0 or heat[i] > heat[best]):
			best = i
	return best

func line() -> String:
	var i := next_burst()
	if i >= 0:
		return "GET AWAY FROM THE BOILER  %d" % ceili((2 - heat[i]) * FUSE)
	return "OPEN THE VALVES OF THE BOILERS  %d OF %d BURST" % [gone(), MANY]

func share() -> float:
	return heat.reduce(func(sum: float, much: float) -> float: return sum + minf(much, 2) / 2, 0.0) / MANY

func next_place() -> Variant:
	var best: Variant = null
	for i in at.size():
		var here := to_global(at[i]) + Vector3.UP * 3.0
		if heat[i] < 1 and (best == null or here.distance_to(arena.player.position) < best[0].distance_to(arena.player.position)):
			best = [here, "BOILER", 3.0]
	return best

func mine_now() -> int:
	for i in at.size():
		if heat[i] < 1 and is_at(to_global(at[i]) + fronts[i] * 0.4, 1.9, 0.45):
			return i
	return -1

func prompt() -> String:
	return "[F] KEEP DOWN: OPEN THE VALVE" if mine_now() >= 0 else ""

func does(v: Array) -> void:
	if arena.Coop.fits(v, [TYPE_INT, TYPE_FLOAT]) and v[0] in range(at.size()) and heat[v[0]] < 1:
		heat[v[0]] = minf(heat[v[0]] + clampf(v[1], 0, 0.2), 1)
		fed[v[0]] = 0.0

func runs(delta: float) -> void:
	if holds_on() and Engine.get_physics_frames() % 6 == 0:
		acts([mine_now(), 6.0 / 60 / FILLS])
	for i in at.size():
		fed[i] += delta
		if heat[i] >= 1 and heat[i] < 2: # every machine counts along, and only the machine that leads says that the boiler is gone
			heat[i] = minf(heat[i] + delta / FUSE, 2.0 if leads() else 1.99)
		elif leads() and fed[i] > 1.0 and heat[i] < 1:
			heat[i] = maxf(heat[i] - COOLS * delta, 0)
	shows(delta)
	if leads() and gone() == MANY:
		finish()

func shows(delta: float) -> void:
	for i in all.size():
		var b := all[i]
		if b.gone:
			continue
		if heat[i] >= 2:
			bursts(i)
			continue
		var was: float = b.drawn
		b.drawn = lerpf(was, heat[i], 1 - exp(-delta * 7)) if absf(heat[i] - was) > 0.0005 else heat[i]
		var much: float = b.drawn
		var here := to_global(at[i])
		b.needle.rotation.z = deg_to_rad(lerpf(210, -34, clampf(much * 0.94 + randfn(0, 0.003 + 0.02 * minf(much, 1)), 0, 1.03)))
		b.wheel.rotation.z = -minf(much, 1) * TAU * 1.5
		if b.drawn != was:
			var red := smoothstep(0.45, 1.7, much)
			for box: Array in b.skin:
				box[3].set_instance_color(box[4], (b.own as Color).lerp(HOT, red))
			b.lamp.light_energy = 1.3 + 4.5 * red
		if fed[i] < 0.2 or much >= 1:
			b.cry -= delta
			if b.cry <= 0:
				b.cry = 0.42 if much < 1 else lerpf(0.9, 0.4, much - 1)
				arena.play("wheel_cry" if much < 1 else "rig_warn", here + Vector3.UP * 1.3, 0.7 + much * 0.3, -2 if much < 1 else 2)
				if was < 1 and much > 0.5:
					arena.play("pipe_anger", here + Vector3.UP * 2, 0.7 + much * 0.3, -8 + 8 * much)
		if was < 1 and heat[i] >= 1 and not b.has("red"):
			b.red = true
			Arena.shadeless(b.drum) # what trembles throws no shadow (#58)
			arena.hud.announce("THE BOILER BURSTS\nRUN", true)
			arena.play("pipe_warn", here + Vector3.UP * 2, 0.8, 4)
			arena.player.rattle(0.5)
		if much > 0.3: # the drum rattles, steam comes out of every joint, and at last the rivets go
			var shakes := (much - 0.3) * 0.014
			b.drum.position = Vector3(randfn(0, shakes), absf(randfn(0, shakes * 0.5)), randfn(0, shakes))
			b.steam -= delta
			if b.steam <= 0:
				b.steam = lerpf(0.7, 0.09, minf((much - 0.3) / 1.4, 1))
				arena.only_here(leaks.bind(i, much))
			if much >= 1:
				arena.player.rattle(0.35 * (much - 0.7) * clampf(1.5 - here.distance_to(arena.player.position) / 12, 0, 1))

# Steam out of a joint, and in the red a rivet with sparks.
func leaks(i: int, much: float) -> void:
	var turn := randf_range(-1.7, 1.7)
	var out: Vector3 = fronts[i].rotated(Vector3.UP, turn)
	var here: Vector3 = to_global(at[i]) + out * 0.8 + Vector3.UP * [0.36, 1.1, 1.86, 2.56].pick_random()
	var steam = arena.burst(here, Color("c8c8c4"), int(8 + 10 * much), 0.1 + 0.08 * much)
	steam.smoke = true
	steam.direction = out + Vector3.UP * 0.3
	steam.spread = 14
	steam.slowest = 2
	steam.fastest = 3 + 4 * much
	steam.damping = 4
	steam.gravity = 1.2
	steam.life = 0.8
	if much < 1:
		return
	var sparks = arena.burst(here, Color("ffc060"), 14, 0.04)
	sparks.shine = 4
	sparks.direction = out
	sparks.spread = 30
	sparks.slowest = 5
	sparks.fastest = 15
	arena.play("hull_hit", here, randf_range(1.3, 1.7), -4)
	if randf() < 0.5:
		var rivet := Arena.mesh_box(Vector3(0.09, 0.09, 0.12), Arena.glow(HOT, 2.4))
		arena.gib_body(rivet, Transform3D(Basis(), here + out * 0.15), AABB(Vector3.ONE * -0.05, Vector3.ONE * 0.1), out * randf_range(9, 17) + Vector3.UP * randf_range(0, 4), rivet.material_override)

func bursts(i: int) -> void:
	var b := all[i]
	b.gone = true
	var here := to_global(at[i]) + Vector3.UP * 1.4
	is_wreck(i)
	if leads():
		arena.blast(here, REACH, int(900 * sqrt(arena.Enemy.toughness(number))))
		for e: Node3D in arena.near(to_global(at[i]), KILLS):
			if not e.boss and not e.giant:
				arena.later.append([get_instance_id(), "scalds", [e]])
	arena.only_here(func() -> void:
		for k in 9: # the drum comes apart into plates that still glow, and the top goes up through the ceiling
			var out: Vector3 = fronts[i].rotated(Vector3.UP, randf_range(-1.6, 1.6)) if k else Vector3.UP
			var size := Vector3(randf_range(0.4, 0.8), randf_range(0.5, 1.2), 0.07) if k else Vector3(1.0, 0.3, 1.0)
			var plate := Arena.mesh_box(size, Arena.glow(HOT, 1.6) if k % 2 else Arena.matte(Color("4a1e16")))
			arena.gib_body(plate, Transform3D(Basis.from_euler(Vector3(randf(), randf() * 6, randf())), here + out * 0.9), AABB(-size / 2, size), out * randf_range(7, 15) + Vector3.UP * (randf_range(2, 7) if k else 12.0), plate.material_override)
		for k in 3: # a wall of steam
			var steam = arena.burst(here + Vector3.UP * (k * 0.5 - 0.3), Color("d8d6d0"), 46, 0.5)
			steam.smoke = true
			steam.rough = k == 1
			steam.direction = fronts[i] + Vector3.UP * 0.2
			steam.spread = 85
			steam.slowest = 4
			steam.fastest = 14
			steam.damping = 6
			steam.gravity = 0.7
			steam.life = 2.4)
	arena.play("blowoff", here, 0.8, 5)
	arena.play("hull_breach", here, 0.9, 3)
	var me: Node3D = arena.player
	var far := here.distance_to(me.position + Vector3.UP)
	me.rattle(clampf(2.2 - far / 12, 0.5, 2.0))
	if far < REACH - 1 and not me.down and not arena.ray(here + fronts[i] * 0.2, me.position + Vector3.UP * 1.2, Arena.WORLD):
		me.hurt(mini(int(HURTS * (1.25 - far / REACH)), me.health - 1), here)
		me.fall.knocked(me.position - here)
	if gone() < MANY:
		arena.hud.announce("%d OF %d BOILERS GONE" % [gone(), MANY], true)

func scalds(e: Variant) -> void:
	if is_instance_valid(e) and not e.is_queued_for_deletion() and e.health > 0:
		e.hurt(e.health + 1)
		arena.later.append([e.get_instance_id(), "blow_apart", [0.6]])

# Where a boiler was: torn plates and embers.
func is_wreck(i: int) -> void:
	var b := all[i]
	b.gone = true
	b.drum.hide()
	b.wreck.show()
	b.lamp.light_energy = 1.0
	if is_instance_valid(b.body):
		b.body.collision_layer = 0
		b.body.queue_free()

# The last burst runs on through all pipes of the house: everybody falls, the lamps go out for a moment, and steam comes out of the ceiling everywhere.
func ends() -> void:
	heat.fill(2.0)
	shows(0.0)
	arena.hud.announce("NO BOILER IS LEFT", true)
	arena.play("pipe_anger", null, 0.6, 4)
	arena.city.bolt.glow(0.8)
	arena.player.rattle(1.8)
	if arena.shell:
		arena.shell.cut_power(true)
	if leads():
		for e: Node3D in arena.near(arena.player.position, 16.0):
			if e.health > 0 and not e.boss and not e.giant and e.rising <= 0:
				arena.hurl(e, Vector3(randfn(0, 1), 0.5, randfn(0, 1)), 8, 60)

func after(delta: float) -> void:
	shows(delta)
	if since < 2.0 and int(since * 9) != int((since - delta) * 9):
		arena.only_here(func() -> void:
			var here: Vector3 = arena.player.position * Vector3(1, 0, 1) + Vector3(randfn(0, 6), arena.level.position.y + 3.8, randfn(0, 6))
			var steam = arena.burst(here, Color("d0cec8"), 26, 0.22)
			steam.smoke = true
			steam.direction = Vector3.DOWN
			steam.spread = 18
			steam.slowest = 4
			steam.fastest = 9
			steam.damping = 3
			steam.life = 1.1
			var sparks = arena.burst(here, Color("ffc060"), 16, 0.045)
			sparks.shine = 4
			sparks.direction = Vector3.DOWN
			sparks.fastest = 8
			arena.play("steam_line", here, randf_range(0.8, 1.2), -2))
	if since >= 1.1 and since - delta < 1.1 and arena.shell:
		arena.shell.cut_power(false)

func shown() -> bool:
	return since > 2.4

func about() -> Array:
	return [Array(heat)]

func catch_up(v: Array) -> void:
	if v.size() == 1 and v[0] is Array and v[0].size() == MANY and v[0].all(func(much: Variant) -> bool: return much is float):
		for i in MANY:
			heat[i] = clampf(v[0][i], 0, 2)

func is_over() -> void:
	heat.fill(2.0)
	for i in all.size():
		is_wreck(i)
		all[i].lamp.hide()
