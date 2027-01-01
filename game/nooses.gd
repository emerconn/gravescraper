extends "res://game/job.gd"
# HANG THE ENEMIES, the objective of the gallows floor: a few gallows stand about, each with a noose over a trapdoor, an iron weight, and a lever. The player lures, shoves or throws an enemy onto
# the trapdoor and pulls the lever with F, or shoots the lever: the trapdoor falls open, the weight comes down, and the rope jerks the enemy up by the neck (rope.gd hangs the enemy, muscles.gd
# lets the enemy fight). Some seconds later the rope lets go, the body falls into the pit, and the trapdoor shuts again. With the fifth enemy all gallows take the enemies around.

const MANY := 4 # gallows
const WANTED := 5 # enemies
const HALF := 0.74 # half of the trapdoor, in metres
const DEEP := 1.3 # less than the player jumps
const TALL := [3.35, 2.7] # the beam in the open, and under a walkway
const SHORT := 0.85 # metres of rope between the beam and the neck
const ON := 0.98 # metres from the middle of the trapdoor in which an enemy stands on the trapdoor
const TIES := 0.1 # seconds after the lever until the rope jerks,
const COUNTS := 0.7 # the enemy counts,
const HANGS := 6.5 # the enemy is dead,
const DROPS := 7.8 # the rope lets go,
const SHUTS := 9.2 # and the trapdoor begins to shut, for so long
const SHUTTING := 0.8
const AMBER := "ffb060"
const RED := "ff3018" # the lantern while an enemy hangs,
const GLOW := "ff7a4a" # and the light of the lantern, which still shows the enemy

var at: Array[Vector3] = [] # the middle of each trapdoor, on the floor
var cells: Array[Vector2i] = []
var high: Array[float] = []
var roots: Array[Node3D] = []
var flaps := [] # the two leaves of each trapdoor
var plates: Array[CollisionShape3D] = []
var beams: Array[StaticBody3D] = []
var levers: Array[Node3D] = []
var knobs: Array[MeshInstance3D] = []
var weights: Array[Node3D] = []
var lines: Array[MeshInstance3D] = [] # that the weights hang from
var loops: Array[Node3D] = [] # the nooses while nobody hangs
var lamps: Array[OmniLight3D] = []
var t: Array[float] = [] # seconds since the lever went down, or -1
var pulls: Array[int] = [] # how often each lever went down
var hanged := [] # on the machine that leads: [the enemy, the rope] of each gallows, or []
var hung := 0
var last := 0.0 # seconds since the last enemy counted

func builds(plan: Dictionary, taken: Dictionary, b: Arena.Mason.Site) -> void:
	var decks: Dictionary = Arena.Rig.of(arena.tower_seed, number).get("decks", {})
	var under := func(cell: Vector2i) -> bool: return range(9).any(func(k: int) -> bool: return Vector3i(cell.x + k % 3 - 1, 1, cell.y + k / 3 - 1) in decks)
	var apart := taken.duplicate()
	for d: Vector3i in decks: # the beam is higher than a walkway
		for k in 9 if d.y == 1 else 0:
			apart[Vector2i(d.x + k % 3 - 1, d.z + k / 3 - 1)] = Vector2i.ZERO
	cells = places(plan, apart, MANY)
	if cells.size() < 2:
		cells = places(plan, taken, MANY)
	for cell in cells:
		if b.tired(): await b.go
		taken[cell] = Vector2i.ZERO
		at.append(arena.cell_center(cell.x, cell.y))
		high.append(TALL[int(under.call(cell))])
		gallows(at[-1], rng.randi() % 4 * PI / 2, high[-1])

func gallows(here: Vector3, turn: float, tall: float) -> void:
	opens(Rect2(here.x - HALF, here.z - HALF, HALF * 2, HALF * 2))
	var root := Node3D.new()
	root.position = here
	root.rotation.y = turn
	add_child(root)
	roots.append(root)
	var d := Arena.Dressing.new({}, rng.randi())
	var wood := ["77583a", "634830", "8a6a46"]
	var pit := [[Vector3(0, -DEEP - 0.08, 0), Vector3(HALF * 2 + 0.3, 0.16, HALF * 2 + 0.3)]]
	for side: float in [-1.0, 1.0]:
		pit.append([Vector3(side * (HALF + 0.075), -DEEP / 2 - 0.03, 0), Vector3(0.15, DEEP, HALF * 2 + 0.3)])
		pit.append([Vector3(0, -DEEP / 2 - 0.03, side * (HALF + 0.075)), Vector3(HALF * 2, DEEP, 0.15)])
	for w: Array in pit:
		d.boxes.append([Transform3D(Basis(), w[0]), w[1], arena.slate])
	for k in 9: # who was hanged here before
		d.add(Vector3(0.06, 0.06, rng.randf_range(0.2, 0.4)), Vector3(rng.randf_range(-0.5, 0.5), -DEEP + 0.04, rng.randf_range(-0.5, 0.5)), arena.bone, Vector3(0, rng.randf() * TAU, 0))
	d.skull(Vector3(0.3, -DEEP, 0.2), Vector3(0, rng.randf() * TAU, 0.4))
	for side: float in [-1.0, 1.0]: # a frame of planks around the trapdoor, two posts with braces, and the beam
		d.add(Vector3(0.16, 0.05, HALF * 2 + 0.32), Vector3(side * (HALF + 0.08), 0.02, 0), d.paint(wood[1]))
		d.add(Vector3(HALF * 2, 0.05, 0.16), Vector3(0, 0.02, side * (HALF + 0.08)), d.paint(wood[1]))
		d.add(Vector3(0.2, tall, 0.2), Vector3(side * 1.0, tall / 2, 0), d.paint(wood[0]))
		d.add(Vector3(0.34, 0.24, 0.5), Vector3(side * 1.0, 0.12, 0), d.paint(wood[2]))
		d.add(Vector3(0.12, 0.95, 0.12), Vector3(side * 0.7, tall - 0.36, 0), d.paint(wood[2]), Vector3(0, 0, side * 0.78))
		d.add(Vector3(0.12, 1.0, 0.12), Vector3(side * 1.0, 0.45, 0.36), d.paint(wood[2]), Vector3(-0.6, 0, 0))
		d.add(Vector3(0.24, 0.07, 0.24), Vector3(side * 1.0, tall - 0.3, 0), d.paint("2a2c2e", 0.7))
	d.add(Vector3(2.9, 0.24, 0.24), Vector3(-0.18, tall, 0), d.paint(wood[0]))
	for x: float in [0.0, -1.5]: # where the rope runs over the beam
		d.add(Vector3(0.1, 0.3, 0.3), Vector3(x, tall, 0), d.paint("2a2c2e", 0.7))
	d.add(Vector3(1.5, 0.045, 0.045), Vector3(-0.75, tall + 0.16, 0), d.paint("a27a46"))
	var stand := Vector3(1.0, 0, 0.62) # of the lever
	d.add(Vector3(0.3, 0.08, 0.34), stand + Vector3.UP * 0.04, d.paint("2a2c2e", 0.7))
	d.add(Vector3(0.16, 0.9, 0.2), stand + Vector3.UP * 0.5, d.paint(wood[2]))
	d.add(Vector3(0.22, 0.16, 0.26), stand + Vector3.UP * 0.92, d.paint("3a3d40", 0.7))
	var lantern := Vector3(1.0, tall - 0.62, 0.3)
	d.add(Vector3(0.04, 0.04, 0.3), lantern + Vector3(0, 0.26, -0.1), d.paint("2a2c2e", 0.7))
	d.add(Vector3(0.18, 0.04, 0.18), lantern + Vector3.UP * 0.16, d.paint("2a2c2e", 0.7))
	d.add(Vector3(0.18, 0.04, 0.18), lantern + Vector3.DOWN * 0.13, d.paint("2a2c2e", 0.7))
	Arena.batch(root, d.boxes)
	knobs.append(Arena.mesh_box(Vector3(0.13, 0.24, 0.13), Arena.glow(Color(AMBER), 3.0), lantern))
	root.add_child(knobs[-1])
	lamps.append(Arena.lamp_of(Color(AMBER), 7.0, 2.0, lantern + Vector3(-0.3, -0.1, 0.6)))
	root.add_child(lamps[-1])
	Arena.hard(root, pit + [[Vector3(-1.0, tall / 2, 0), Vector3(0.22, tall, 0.22)], [Vector3(1.0, tall / 2, 0), Vector3(0.22, tall, 0.22)], [stand + Vector3.UP * 0.5, Vector3(0.24, 1.0, 0.3)]])
	beams.append(Arena.hard(root, [[Vector3(0, tall, 0), Vector3(2.2, 0.24, 0.24)]]))
	var plate := Arena.hard(root, [[Vector3(0, -0.15, 0), Vector3(HALF * 2, 0.3, HALF * 2)]])
	plates.append(plate.get_child(0))
	var both := []
	for side: float in [-1.0, 1.0]:
		var leaf := Node3D.new() # turns around the outer side
		leaf.position = Vector3(side * HALF, -0.02, 0)
		root.add_child(leaf)
		var boards := Arena.Dressing.new({}, rng.randi())
		for k in 5:
			boards.add(Vector3(HALF - 0.015, 0.06, HALF * 0.4 - 0.014), Vector3(-side * HALF / 2, -0.01, (k - 2) * HALF * 0.4), boards.paint(["6a4c2c", "5b4126", "735535"][rng.randi() % 3]))
		for z: float in [-0.45, 0.45]:
			boards.add(Vector3(HALF - 0.06, 0.02, 0.09), Vector3(-side * HALF / 2, 0.025, z), boards.paint("2a2c2e", 0.7))
		Arena.batch(leaf, boards.boxes)
		both.append(leaf)
	flaps.append(both)
	var lever := Node3D.new()
	lever.position = stand + Vector3.UP * 0.94
	root.add_child(lever)
	var iron := Arena.Dressing.new({}, 1)
	iron.add(Vector3(0.06, 0.72, 0.06), Vector3(0, 0.36, 0), iron.paint("50555a", 0.8))
	iron.add(Vector3(0.11, 0.2, 0.11), Vector3(0, 0.76, 0), iron.paint("a01c14", 0.3))
	Arena.batch(lever, iron.boxes)
	levers.append(lever)
	var weight := Node3D.new()
	root.add_child(weight)
	var block := Arena.Dressing.new({}, 1)
	for box: Array in [[Vector3(0.36, 0.34, 0.36), 0.0], [Vector3(0.26, 0.1, 0.26), 0.22], [Vector3(0.1, 0.12, 0.1), 0.32]]:
		block.add(box[0], Vector3.UP * box[1], block.paint("33373b", 0.7))
	Arena.batch(weight, block.boxes)
	weights.append(weight)
	lines.append(Arena.mesh_box(Vector3(0.045, 1, 0.045), d.paint("a27a46")))
	root.add_child(lines[-1])
	var loop := Node3D.new()
	loop.position.y = tall - 0.1
	root.add_child(loop)
	var hemp := Arena.Dressing.new({}, 1)
	var long := tall - 0.1 - 2.05
	hemp.add(Vector3(0.05, long, 0.05), Vector3.DOWN * long / 2, hemp.paint("b08a50"))
	hemp.add(Vector3(0.1, 0.22, 0.1), Vector3.DOWN * (long - 0.02), hemp.paint("a27a46"))
	for k in 10:
		var way := TAU * k / 10
		hemp.add(Vector3(0.115, 0.046, 0.046), Vector3(cos(way) * 0.17, -long - 0.28 + sin(way) * 0.2, 0), hemp.paint("b08a50"), Vector3(0, 0, way + PI / 2))
	Arena.batch(loop, hemp.boxes)
	Arena.shadeless(loop)
	loops.append(loop)
	t.append(-1.0)
	pulls.append(0)
	hanged.append([])
	shows(t.size() - 1)

# --- What the player has to do ---

func line() -> String:
	return "HANG THE ENEMIES  %d OF %d" % [mini(hung, WANTED), WANTED]

func share() -> float:
	return minf(hung / float(WANTED), 1)

func lever_at(i: int) -> Vector3:
	return levers[i].global_position

func next_place() -> Variant:
	var best: Variant = null
	for i in at.size():
		var here := lever_at(i) + Vector3.UP
		if t[i] < 0 and (best == null or here.distance_to(arena.player.position) < best[0].distance_to(arena.player.position)):
			best = [here, "GALLOWS", 4.0]
	return best

# Who stands or lies on that trapdoor.
func on_trap(i: int) -> Variant:
	var here := to_global(at[i])
	var best: Variant = null
	for e: Node3D in arena.near(here, 2.2):
		var off := (e.position - here) * Vector3(1, 0, 1)
		if e.health > 0 and not e.boss and not e.giant and e.rising <= 0 and absf(e.position.y - here.y) < 1.3 and off.length() < ON and e.pieces.size() > 1 and (best == null or off.length() < ((best.position - here) * Vector3(1, 0, 1)).length()):
			best = e
	return best

func at_lever() -> int:
	for i in at.size():
		if t[i] < 0 and is_at(lever_at(i), 1.9, 0.35):
			return i
	return -1

func prompt() -> String:
	var i := at_lever()
	return "" if i < 0 else "[F] HANG THE ENEMY" if on_trap(i) else "[F] PULL THE LEVER"

func use() -> void:
	if at_lever() >= 0:
		arena.player.body.speed += Vector3(0, -0.5, -0.4)
		acts([at_lever()])

# A bullet or a thrown thing meets the lever (wears_down in arena.gd).
func met(_what: Object, where: Vector3, _damage: float) -> void:
	for i in at.size():
		if t[i] < 0 and where.distance_to(lever_at(i) + Vector3.UP * 0.2) < 0.75:
			arena.play("ricochet", where, 0.8)
			acts([i])
			return

func does(v: Array) -> void:
	if arena.Coop.fits(v, [TYPE_INT]) and v[0] in range(at.size()) and t[v[0]] < 0:
		pulled(v[0])

# --- The lever is down ---

func pulled(i: int) -> void:
	t[i] = 0.0
	pulls[i] += 1
	var here := to_global(at[i])
	arena.play("trap_set", lever_at(i), 0.8, 3)
	arena.play("hatch", here, 0.75, 5)
	arena.play("door_bolts", here, 0.9, 1)
	if here.distance_to(arena.player.position) < 12:
		arena.player.rattle(0.5)
	plates[i].disabled = true
	weighs(i, 30.0)
	if leads():
		var e: Variant = on_trap(i)
		hanged[i] = [e, null] if e else []
	arena.only_here(func() -> void:
		var dust = arena.burst(here, Color("6a5a40"), 26, 0.06)
		dust.direction = Vector3.UP
		dust.fastest = 3)

# An open trapdoor isn't worth the way for anybody who walks.
func weighs(i: int, much: float) -> void:
	arena.grid.set_point_weight_scale(cells[i], much)
	if arena.rig:
		arena.rig.weigh(cells[i], much)

func runs(delta: float) -> void:
	last += delta
	hangs(delta)
	if leads() and hung >= WANTED and last > 1.3 and clock > 1:
		finish()

func hangs(delta: float) -> void:
	for i in at.size():
		if t[i] < 0:
			loops[i].rotation = Vector3(0.05 * sin(clock * 0.9 + i), 0.5 * sin(clock * 0.31 + i * 2), 0.04 * sin(clock * 1.1 + i))
			continue
		var was := t[i]
		t[i] += delta
		if leads():
			leads_on(i, was)
		if was < 0.34 and t[i] >= 0.34:
			arena.play("iron_land", roots[i].to_global(Vector3(-1.5, 0.2, 0)), 0.9, 2)
		if was < SHUTS and t[i] >= SHUTS:
			if in_pit(i, arena.player.position): # nobody shuts the player in
				t[i] = was
				continue
			arena.play("weight_creak", to_global(at[i]), 1.1)
		if t[i] >= SHUTS + SHUTTING:
			shut(i)
		shows(i)

func in_pit(i: int, where: Vector3) -> bool:
	var off := where - to_global(at[i])
	return maxf(absf(off.x), absf(off.z)) < HALF + 0.3 and off.y < -0.15 and off.y > -DEEP - 1

func leads_on(i: int, was: float) -> void:
	if hanged[i].is_empty():
		if was < 1.2 and t[i] >= 1.2: # nobody hangs there
			t[i] = SHUTS
		return
	var e: Variant = hanged[i][0]
	var there: bool = is_instance_valid(e) and not e.is_queued_for_deletion()
	if was < TIES and t[i] >= TIES and there and e.health > 0:
		ties(i, e)
	if was < COUNTS and t[i] >= COUNTS and hanged[i][1]:
		counts(i)
	if was < HANGS and t[i] >= HANGS and there and e.health > 0:
		e.doomed = true
		e.spared = 0
		e.hurt(e.health)
	if was < DROPS and t[i] >= DROPS and hanged[i][1] and not hanged[i][1].going:
		hanged[i][1].snaps()

func ties(i: int, e: Node3D) -> void:
	if e.clutch:
		e.clutch.let_go(false)
	e.limp()
	e.thrown = true
	if not e.parts:
		return
	var neck := 1 if not e.pieces[1].has("gone") else 0
	var rope = arena.ropes.strings([e, neck], {collider = beams[i], normal = Vector3.DOWN, position = roots[i].to_global(Vector3(0, high[i] - 0.13, 0))}, 0.0)
	rope.least = SHORT
	rope.stats.slams = 1 # the enemy lives through the jerk, and fights
	hanged[i][1] = rope
	e.health = maxi(e.health, int(e.max_health * 0.7))
	arena.play_for_all("rope_taut", to_global(at[i]) + Vector3.UP * 2, 0.85, 5)
	arena.play_for_all("noose_gasp", to_global(at[i]) + Vector3.UP * 2, 0.9, 4)

func counts(i: int) -> void:
	hung += 1
	last = 0.0
	arena.play_for_all("toll", roots[i].to_global(Vector3.UP * 3), 0.9 + 0.05 * hung, 2)

func shut(i: int) -> void:
	t[i] = -1.0
	hanged[i] = []
	plates[i].disabled = false
	weighs(i, 1.0)
	arena.play("hatch_shut", to_global(at[i]), 0.85, 2)
	if not leads():
		return
	for e: Node3D in arena.near(to_global(at[i]), 3.0) + arena.near(to_global(at[i]), 3.0, "bodies"):
		if in_pit(i, e.parts[0].global_position if e.parts else e.position + Vector3.UP * 0.2):
			if e.health <= 0:
				arena.mason.clear_body(e)
			else: # fell in and can't climb out: back up out of a grave
				if e.parts:
					e.Ragdoll.recovers_fully(e)
				e.goes_under(arena.ways.way_back())

# How a gallows looks so many seconds after the lever.
func shows(i: int) -> void:
	var back := clampf((t[i] - SHUTS) / SHUTTING, 0, 1) if t[i] >= 0 else 1.0 # 1: everything is ready again
	var fell := minf(t[i] / 0.16, 1) if t[i] >= 0 else 0.0
	var swing := exp(-t[i] * 3) * 0.35 * sin(t[i] * 14) if t[i] > 0.16 else 0.0
	var open := (1.62 * fell * fell + swing) * (1 - smoothstep(0, 1, back))
	flaps[i][0].rotation.z = -open
	flaps[i][1].rotation.z = open
	levers[i].rotation.x = lerpf(0.95 * minf(fell * 1.6, 1), -0.6, back) if t[i] >= 0 else -0.6
	var down := minf(t[i] / 0.34, 1) if t[i] >= 0 else 0.0
	var y := lerpf(high[i] - 0.95, 0.2, down * down * (1 - smoothstep(0, 1, back)))
	weights[i].position = Vector3(-1.5, y, 0)
	lines[i].position = Vector3(-1.5, (high[i] + y + 0.35) / 2, 0)
	lines[i].scale.y = high[i] - y - 0.35
	loops[i].visible = t[i] < TIES or back >= 1
	var red := t[i] >= 0 and back < 1
	knobs[i].material_override = Arena.glow(Color(RED if red else AMBER), 3.0)
	lamps[i].light_color = Color(GLOW if red else AMBER)
	lamps[i].light_energy = 4.5 if red and not old else 2.0

# --- The end ---

func ends() -> void:
	hung = maxi(hung, WANTED)
	arena.hud.announce("THE GALLOWS ARE FULL")
	arena.play("reckoning", null, 0.8)
	arena.play("toll", null, 0.7, 4)
	arena.player.rattle(1.0)
	arena.city.bolt.glow(0.9)
	var free: Array = get_tree().get_nodes_in_group("enemies").filter(func(e: Node3D) -> bool:
		return e.health > 0 and not e.boss and not e.giant and e.rising <= 0 and not e.clinging and e.kind in e.PEOPLE and not hanged.any(func(h: Array) -> bool: return h and is_same(h[0], e)))
	for i in at.size():
		if t[i] >= 0 and t[i] < DROPS:
			continue
		pulled(i)
		if not leads():
			continue
		var here := to_global(at[i])
		var near := free.filter(func(e: Node3D) -> bool: return e.position.distance_to(here) < 16)
		near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.distance_squared_to(here) < b.position.distance_squared_to(here))
		if near: # the rope comes for the nearest enemy
			hanged[i] = [near[0], null]
			free.erase(near[0])

func after(delta: float) -> void:
	hangs(delta)

func lets_go() -> bool:
	return super() and t.all(func(s: float) -> bool: return s < 0 or s > HANGS) or since > 12

func about() -> Array:
	return [hung, Array(pulls)]

func catch_up(v: Array) -> void:
	if not arena.Coop.fits(v, [TYPE_INT, TYPE_ARRAY]) or v[1].size() != at.size() or not v[1].all(func(n: Variant) -> bool: return n is int):
		return
	hung = clampi(v[0], 0, WANTED)
	for i in at.size():
		if v[1][i] > pulls[i]:
			if v[1][i] == pulls[i] + 1 and t[i] < 0 and clock > 1:
				pulled(i)
			pulls[i] = v[1][i]

func is_over() -> void:
	for i in at.size():
		t[i] = -1.0
		plates[i].disabled = false
		shows(i)
		lamps[i].hide()
		knobs[i].hide()
