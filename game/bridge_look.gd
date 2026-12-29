extends Node3D
# What the fallen skyscraper looks like (bridge.gd): the offices that everybody can walk into, the tower that leans, falls, gets stuck and tears off, dust and rubble.
# The tower is drawn like every tower of the city (TOWERS in city.gd), in parts that move: `pose` says where the tower is, worked out from the clock, so every friend sees the
# same fall. Where the tower stands upright, places are measured as in the city. In the offices: x across, y up from the slanted floor, z how deep in.

const Arena := preload("res://game/arena.gd")
const Topple := preload("res://game/topple.gd")
const Ruins := preload("res://game/ruins.gd")
const Throng := preload("res://game/throng.gd")
const DEEP := 38.0 # metres that the tower is deep, away from the player's tower (deeper, and the helicopter of arrival.gd flies through the back),
const WIDE := 36.0 # wide
const TALL := 330.0 # and high over the street
const CUT := 60.0 # the tower breaks so far under the bridge,
const CROWN := 22.0 # and the top comes off so far over the bridge
const HIGH := 4.4 # metres from the floor of the offices to the ceiling
const LOW := 1.15 # what is left of a wall in the middle of the bridge,
const HIDES := 1.7 # and how far from the middle the wall still hides a pipe
const HOLES := [[1.7, 4.0, 9.2, 11.8], [-4.0, -1.7, 15.4, 17.8]] # in the floor: from x to x, from z to z
const PIPES := [Vector3(-3.1, 0, 7.6), Vector3(3.1, 0, 14.6), Vector3(-3.1, 0, 21.0)]
const FULL := {stump = 1, low = 2, top = 3, high = 4, front = 5} # which part of the tower moves how (`falls` in city.gd)
const LUMPS := 320 # only small lumps near the player: a big lump up close is a smooth box and no dust
const BLOCKS := 150

var bridge: Node3D
var arena: Node3D
var city: Node3D
var throng: Throng
var d: Arena.Dressing # what the offices are made of
var steps: Array[Callable] = [] # what is still to be built, one thing in each step
var tower := {} # one of city.tops
var fallen: MultiMeshInstance3D
var home := Vector3.ZERO # where the edge of the bridge is while the tower stands
var over := Vector3.FORWARD # what the tower leans around
var swarms: Array[MultiMeshInstance3D] = [] # dust and rubble
var used := [0, 0]
var pipes: Array[Dictionary] = [] # {light, flame, node}
var lamp: Node3D # the lamp that swings
var bulb: OmniLight3D
var clock := 0.0
var gone := false

func _ready() -> void:
	arena = bridge.arena
	city = arena.city
	d = Arena.Dressing.new({}, hash([arena.tower_seed, bridge.goal.number, "bridge"]))
	bridge.body = StaticBody3D.new()
	bridge.body.collision_layer = 0
	bridge.place.add_child(bridge.body)
	throng = Throng.new() # only here: a floor that nobody goes to is never in the world
	throng.bridge = bridge
	throng.top_level = true
	throng.hide()
	add_child(throng)
	steps = [floors, sides, crossings, mouth, above, rooms, wreckage, hall, clutter, gas, lamps, draws]

# A bit of the offices in each step, long before anybody sees the offices.
func prepare() -> void:
	if steps:
		steps.pop_front().call()
	else:
		throng.build()

func _exit_tree() -> void: # the player leaves the floor in the middle: the tower stands again until the player is back, or lies in the street if the player fell with the tower
	if is_instance_valid(fallen):
		fallen.queue_free()
	for s: Variant in swarms:
		if is_instance_valid(s):
			s.queue_free()
	if tower and not gone and is_instance_valid(city) and city.is_inside_tree():
		stands(city, tower, true, INF if bridge.torn < 0 else home.y - CUT)

# --- The offices ---

func add(size: Vector3, at: Vector3, mat: Material, turn := Vector3.ZERO) -> void:
	d.add(size, at, mat, turn)

# The same, and solid. No material: nobody sees the box.
func solid(size: Vector3, at: Vector3, mat: Material = null, turn := Vector3.ZERO) -> void:
	if mat:
		add(size, at, mat, turn)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.transform = Transform3D(Basis.from_euler(turn), at)
	bridge.body.add_child(shape)

func some(low: float, high: float) -> float:
	return d.some(low, high)

func floors() -> void:
	var long: float = bridge.LONG
	var cuts := [-0.6]
	for h: Array in HOLES:
		cuts.append_array([h[2], h[3]])
	cuts.append(long + 1.0)
	for i in cuts.size() - 1:
		var from := -bridge.HALF as float
		var to: float = bridge.HALF
		for h: Array in HOLES:
			if absf(h[2] - cuts[i]) < 0.01:
				from = h[1] if h[0] < -3 else from
				to = h[0] if h[1] > 3 else to
		solid(Vector3(to - from, 0.35, cuts[i + 1] - cuts[i]), Vector3((from + to) / 2, -0.175, (cuts[i] + cuts[i + 1]) / 2), d.built("39434c", "carpet"))
	for h: Array in HOLES: # the broken edge, and what held the floor together
		for k in 26:
			var u := some(0, 1)
			var at := Vector3([h[0], h[1], lerpf(h[0], h[1], u), lerpf(h[0], h[1], u)][k % 4], -0.2, [lerpf(h[2], h[3], u), lerpf(h[2], h[3], u), h[2], h[3]][k % 4])
			if k % 3 == 0:
				add(Vector3(0.035, 0.035, some(0.5, 1.2)), at + Vector3.DOWN * some(0, 0.2), d.paint("5a3a28"), Vector3(some(-0.7, 0.7), some(0, 6), 0))
			else:
				add(Vector3(some(0.2, 0.5), some(0.15, 0.4), some(0.2, 0.5)), at, d.paint("6a675f"), Vector3(some(-0.4, 0.4), some(0, 6), some(-0.4, 0.4)))
	for k in 34: # the front edge of the storey, torn off, over the edge of the player's floor
		var at := Vector3(some(-4.4, 4.4), some(-0.22, -0.02), some(-0.9, 0.3))
		add(Vector3(some(0.2, 0.7), some(0.12, 0.3), some(0.2, 0.7)), at, d.paint(["6a675f", "57544d", "7b776c"][k % 3]), Vector3(some(-0.3, 0.3), some(0, 6), some(-0.3, 0.3)))
	for k in 12:
		add(Vector3(0.04, 0.04, some(0.6, 1.8)), Vector3(some(-4, 4), some(-0.3, 0.1), -0.6), d.paint("5a3a28"), Vector3(some(-0.5, 0.7), some(-0.5, 0.5), 0))

func sides() -> void:
	var long: float = bridge.LONG
	for s: float in [-1, 1]:
		solid(Vector3(0.3, HIGH + 0.4, long + 0.6), Vector3(s * (bridge.HALF + 0.15), HIGH / 2, long / 2 - 0.1), d.built("9a9484", "plaster"))
		add(Vector3(0.05, 0.16, long), Vector3(s * (bridge.HALF - 0.02), 0.08, long / 2), d.paint("2b3038"))
		add(Vector3(0.04, 0.12, long), Vector3(s * (bridge.HALF - 0.02), 1.05, long / 2), d.paint("5b4a36", 0.0, "timber"))
		var z := 1.6
		while z < long - 2:
			match d.rng.randi() % 4:
				0: # a door, half open or nailed shut
					add(Vector3(0.09, 2.3, 1.15), Vector3(s * (bridge.HALF - 0.02), 1.15, z), d.paint("2b3038"))
					add(Vector3(0.07, 2.15, 0.95), Vector3(s * (bridge.HALF - 0.07), 1.08, z), d.paint("5b4a36", 0.0, "timber"))
					for k in 3 if d.rng.randf() < 0.5 else 0:
						add(Vector3(0.05, 0.16, 1.5), Vector3(s * (bridge.HALF - 0.13), 0.6 + k * 0.6, z), d.paint("7a6248", 0.0, "timber"), Vector3(some(-0.25, 0.25), 0, 0))
				1: # the plaster is off, and the studs show
					add(Vector3(0.03, some(1.2, 2.6), some(1.0, 2.0)), Vector3(s * (bridge.HALF - 0.012), some(1.4, 2.6), z), d.paint("1c1b19"))
					for k in 3:
						add(Vector3(0.05, some(1.6, 2.8), 0.08), Vector3(s * (bridge.HALF - 0.03), 1.9, z - 0.6 + k * 0.6), d.paint("7a6248", 0.0, "timber"))
				2: # a window into the next office
					add(Vector3(0.05, 1.3, 1.9), Vector3(s * (bridge.HALF - 0.02), 1.9, z), d.paint("10171d", 0.9))
					for k: float in [-0.95, 0.0, 0.95]:
						add(Vector3(0.09, 1.4, 0.07), Vector3(s * (bridge.HALF - 0.03), 1.9, z + k), d.paint("2b3038"))
				3: # blood, and a frame that hangs by one nail
					add(Vector3(0.05, 0.6, 0.8), Vector3(s * (bridge.HALF - 0.03), 1.9, z), d.paint("2a2c2e"), Vector3(some(-0.6, 0.6), 0, 0))
					add(Vector3(0.06, 0.48, 0.68), Vector3(s * (bridge.HALF - 0.035), 1.9, z), d.paint("8a9a8a"), Vector3(some(-0.6, 0.6), 0, 0))
			z += some(2.0, 3.0)

# The walls across the bridge. Half of each wall is broken out, and there's the way through.
func crossings() -> void:
	for w: Array in bridge.WALLS:
		var broken: float = w[2] if w[1] < -3.9 else w[1] # the end that stands alone
		var way := signf(broken - (w[1] + w[2]) / 2)
		var stands := HIDES * -way # before the pipe the wall stands up to the ceiling, and in the middle of the bridge only the foot is left, so that the player sees the mass from the floor
		var edge: float = w[1] if way > 0 else w[2]
		solid(Vector3(absf(stands - edge), HIGH, 0.24), Vector3((stands + edge) / 2, HIGH / 2, w[0]), d.built("8d8a7c", "plaster"))
		solid(Vector3(absf(broken - stands), LOW, 0.24), Vector3((stands + broken) / 2, LOW / 2, w[0]), d.built("8d8a7c", "plaster"))
		for k in 13: # the broken edge, in blocks
			add(Vector3(some(0.1, 0.45), some(0.25, 0.5), some(0.2, 0.3)), Vector3(stands + way * some(0, 0.18), LOW + 0.1 + k * 0.25, w[0]), d.paint(["8d8a7c", "6a675f"][k % 2]), Vector3(0, some(-0.2, 0.2), some(-0.3, 0.3)))
			add(Vector3(some(0.2, 0.5), some(0.1, 0.4), some(0.2, 0.28)), Vector3(lerpf(stands, broken, k / 12.0), LOW + some(-0.05, 0.12), w[0]), d.paint(["8d8a7c", "6a675f"][k % 2]), Vector3(0, some(-0.2, 0.2), some(-0.3, 0.3)))
		for k in 3: # and the studs, bent
			add(Vector3(0.05, some(1.2, 2.6), 0.09), Vector3(lerpf(stands, broken, some(0.1, 1)), LOW + 0.7, w[0]), d.paint("5f666c", 0.4), Vector3(some(-0.4, 0.4), 0, some(-0.3, 0.3)))
		for k in 10: # and what fell off
			add(Vector3(some(0.15, 0.5), some(0.1, 0.3), some(0.15, 0.4)), Vector3(broken + way * some(0, 1.0), 0.08, w[0] + some(-0.7, 0.7)), d.paint("7f7c70"), Vector3(some(-0.3, 0.3), some(0, 6), some(-0.3, 0.3)))
		add(Vector3(0.9, 0.3, 0.06), Vector3(stands - way * 0.8, 2.9, w[0] + 0.15), d.paint("12351e")) # the way out
		add(Vector3(0.7, 0.14, 0.03), Vector3(stands - way * 0.8, 2.9, w[0] + 0.19), Arena.glow(Color("4dff88"), 1.6))

# Around the mouth: the front of the tower is torn open, and curtains and cables hang out.
func mouth() -> void:
	for k in 74:
		var side := k % 3
		var at := Vector3([-1, 1, some(-1, 1)][side] * (bridge.HALF + 0.35) + some(-0.25, 0.25) * float(side < 2), some(-0.1, HIGH + 0.3) if side < 2 else HIGH + some(0.1, 0.5), some(-0.35, 0.25))
		add(Vector3(some(0.25, 0.9), some(0.2, 0.8), some(0.2, 0.6)), at, d.paint(["3d4247", "57544d", "2f3338", "6a675f"][k % 4]), Vector3(some(-0.4, 0.4), some(0, 6), some(-0.4, 0.4)))
	for k in 16: # what held the walls together
		add(Vector3(0.04, 0.04, some(0.5, 1.7)), Vector3(some(-1, 1) * (bridge.HALF + 0.4), HIGH + some(-0.1, 0.4), -0.5), d.paint("5a3a28"), Vector3(some(-0.2, 1.2), some(-0.6, 0.6), 0))
	for k in 7:
		var long := some(0.7, 2.4)
		add(Vector3(some(0.4, 0.9), long, 0.03), Vector3(some(-3.6, 3.6), HIGH - long / 2, some(-0.2, 0.2)), d.paint(["6d6a5e", "4a3530"][k % 2], 0.0, "worn"), Vector3(0.19 + some(-0.1, 0.1), some(-0.3, 0.3), some(-0.1, 0.1)))

func above() -> void:
	var long: float = bridge.LONG
	solid(Vector3(bridge.HALF * 2 + 0.6, 0.35, long + 1), Vector3(0, HIGH + 0.17, long / 2), d.paint("3c3a36"))
	for ix in 5: # tiles in a grid of tin, and many tiles are down
		for iz in int(long / 1.6):
			var at := Vector3(-3.2 + ix * 1.6, HIGH - 0.35, 0.8 + iz * 1.6)
			if d.rng.randf() < 0.52:
				add(Vector3(1.52, 0.05, 1.52), at, d.paint("a8a495"), Vector3.ZERO if d.rng.randf() < 0.75 else Vector3(some(-0.5, 0.5), 0, some(-0.3, 0.3)))
			elif d.rng.randf() < 0.3: # hangs by one corner
				add(Vector3(1.5, 0.05, 1.5), at + Vector3.DOWN * 0.5, d.paint("8d8a7c"), Vector3(some(0.5, 1.1), some(-0.5, 0.5), some(-0.4, 0.4)))
	for ix in 6:
		add(Vector3(0.05, 0.05, long), Vector3(-4 + ix * 1.6, HIGH - 0.33, long / 2), d.paint("7c8078", 0.4))
	for k in 26: # cables
		var high := some(0.5, 2.4)
		add(Vector3(0.035, high, 0.035), Vector3(some(-3.7, 3.7), HIGH - 0.2 - high / 2, some(0.3, long - 1)), d.paint("15181a"), Vector3(some(-0.12, 0.12) + 0.19, 0, some(-0.12, 0.12))) # straight down, as the floor slants
	add(Vector3(0.5, 0.45, long * 0.8), Vector3(-1.4, HIGH - 0.1, long * 0.45), d.paint("5f666c", 0.5)) # an air duct, and the end hangs down
	add(Vector3(0.5, 0.45, 3.0), Vector3(-1.4, HIGH - 0.95, long * 0.45 - 6.6), d.paint("5f666c", 0.5), Vector3(-0.5, 0, 0.1))

# Desks that slid down against the walls, chairs, cabinets.
func rooms() -> void:
	for at: Vector3 in [Vector3(-2.9, 0, 4.9), Vector3(-3.0, 0, 1.9), Vector3(2.7, 0, 12.2), Vector3(-3.0, 0, 10.0), Vector3(-2.6, 0, 18.5)]:
		desk(at, some(-0.5, 0.5))
	for k in 6: # filing cabinets, some on the side
		var lies := k % 2 == 0
		var at := Vector3([3.55, -3.55][k / 3 % 2], 0.42 if lies else 0.78, [22.0, 8.6, 16.6, 3.3, 12.0, 23.4][k]) # never where the enemies come out of a gap
		solid(Vector3(0.62, 1.5, 0.6), at, d.paint("7c8078", 0.4), Vector3(PI / 2 if lies else 0.0, some(-0.2, 0.2), 0))
		for row in 4 if not lies else 0:
			add(Vector3(0.66, 0.3, 0.5), at + Vector3(0, -0.54 + row * 0.36, 0), d.paint("8f938a", 0.4))
	for k in 9:
		var at := Vector3(some(-3.2, 3.2), 0.25, some(1.5, bridge.LONG - 3))
		var turn := Vector3(some(-1.5, 1.5), some(0, 6), some(-0.4, 0.4))
		var b := Basis.from_euler(turn)
		for part: Array in [[Vector3(0.5, 0.08, 0.5), Vector3(0, 0, 0)], [Vector3(0.46, 0.6, 0.07), Vector3(0, 0.38, 0.24)], [Vector3(0.07, 0.4, 0.07), Vector3(0, -0.22, 0)], [Vector3(0.56, 0.05, 0.08), Vector3(0, -0.42, 0)]]:
			add(part[0], at + b * part[1], d.paint("23272c"), turn)

func desk(at: Vector3, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	var tips := some(-0.05, 0.12)
	solid(Vector3(1.6, 0.76, 0.8), at + Vector3.UP * 0.38, null, Vector3(0, turn, 0))
	for part: Array in [[Vector3(1.7, 0.07, 0.85), Vector3(0, 0.76, 0), "7a6248"], [Vector3(0.45, 0.7, 0.75), Vector3(-0.55, 0.37, 0), "3b414b"], [Vector3(0.45, 0.7, 0.75), Vector3(0.55, 0.37, 0), "3b414b"], [Vector3(1.1, 0.4, 0.04), Vector3(0, 0.55, -0.36), "3b414b"]]:
		add(part[0], at + b * part[1], d.paint(part[2]), Vector3(0, turn, tips * 0.3))
	add(Vector3(0.62, 0.42, 0.06), at + b * Vector3(0.2, 1.02, 0.1), d.paint("16181c"), Vector3(tips, turn, 0))
	add(Vector3(0.55, 0.34, 0.07), at + b * Vector3(0.2, 1.02, 0.1), d.lit("3a78b8", 1.0) if d.rng.randf() < 0.35 else d.paint("0c1216", 0.9), Vector3(tips, turn, 0))
	for k in 4:
		add(Vector3(0.3, 0.015, 0.4), at + b * Vector3(some(-0.7, 0.7), 0.8 + k * 0.004, some(-0.3, 0.3)), d.paint("c8c4b4"), Vector3(0, some(0, 3), 0))

# At the end of the real place: desks, beams and slabs across the whole bridge. Behind all of that the mass presses.
func wreckage() -> void:
	var z: float = bridge.LONG - 0.7
	solid(Vector3(bridge.HALF * 2, 0.9, 1.2), Vector3(0, 0.45, z), null)
	for k in 46:
		var at := Vector3(some(-3.9, 3.9), 0, z + some(-0.7, 0.8))
		at.y = some(0.1, 1.0) * (1 - 0.35 * absf(at.z - z))
		add(Vector3(some(0.4, 1.6), some(0.12, 0.5), some(0.2, 0.7)), at, d.paint(["6a675f", "7a6248", "3b414b", "57544d", "7c8078"][k % 5]), Vector3(some(-0.7, 0.7), some(0, 6), some(-0.7, 0.7)))
	for k in 9:
		add(Vector3(0.13, 0.13, some(1.5, 3.4)), Vector3(some(-3.6, 3.6), some(0.6, 1.3), z), d.paint("5a3a28", 0.3), Vector3(some(-0.9, 0.9), some(0, 6), 0))
	var wall := StaticBody3D.new() # shots into the mass end in bodies
	wall.collision_layer = 0
	wall.set_meta("flesh", true)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(bridge.HALF * 2 + 1, HIGH, 0.6)
	shape.position = Vector3(0, HIGH / 2, bridge.LONG + 0.4)
	wall.add_child(shape)
	bridge.place.add_child(wall)
	bridge.mass = wall

# Behind the wreckage the whole storey is one hall, full of enemies: floor, ceiling, columns, lamps that still burn, and fire at the far end.
func hall() -> void:
	var long: float = bridge.LONG
	var deep := DEEP - long
	var aside := shifted()
	add(Vector3(WIDE - 1, 0.35, deep), Vector3(-aside, -0.18, long + deep / 2 + 0.5), d.built("39434c", "carpet"))
	add(Vector3(WIDE - 1, 0.35, deep), Vector3(-aside, HIGH + 0.18, long + deep / 2 + 0.5), d.paint("3c3a36"))
	for ix in 5:
		for iz in 3:
			add(Vector3(0.7, HIGH, 0.7), Vector3(-aside - WIDE * 0.36 + ix * WIDE * 0.18, HIGH / 2, long + 3.5 + iz * 6), d.paint("77736a"))
	for s: float in [-1, 1]: # back walls of the offices beside the bridge
		add(Vector3(WIDE / 2, HIGH, 0.3), Vector3(s * (bridge.HALF + 0.3 + WIDE / 4), HIGH / 2, long + 0.6), d.built("8d8a7c", "plaster"))
	for k in 16:
		var lies := d.rng.randf() < 0.3
		add(Vector3(1.6, 0.06, 0.3), Vector3(some(-WIDE / 2 + 2, WIDE / 2 - 2) - aside, HIGH - (0.9 if lies else 0.25), long + some(2, deep - 2)), d.lit("dfe8ff" if k % 3 else "ff6a30", 1.7), Vector3(0, some(-0.4, 0.4), some(-0.6, 0.6) if lies else 0.0))
	for k in 30: # the fire at the far end
		add(Vector3(some(0.5, 1.8), some(0.6, 3.0), 0.5), Vector3(some(-WIDE / 2 + 1, WIDE / 2 - 1) - aside, some(0.4, 2.0), DEEP - 0.4), Arena.glow(Color(["ff7a20", "ffb040", "d83c08"][k % 3]), 2.2), Vector3(0, 0, some(-0.3, 0.3)))

func clutter() -> void:
	for k in 90: # paper, tiles, glass and splinters all over the floor
		var z := some(0, bridge.LONG - 1)
		var at := Vector3(some(-3.8, 3.8), 0.012 + k * 0.0003, z)
		if HOLES.any(func(h: Array) -> bool: return at.x > h[0] - 0.3 and at.x < h[1] + 0.3 and z > h[2] - 0.3 and z < h[3] + 0.3):
			continue
		match k % 5:
			0, 1: add(Vector3(0.21, 0.012, 0.3), at, d.paint("c8c4b4"), Vector3(0, some(0, 6), 0))
			2: add(Vector3(some(0.3, 0.9), 0.04, some(0.3, 0.9)), at + Vector3.UP * 0.02, d.paint("a8a495"), Vector3(some(-0.05, 0.05), some(0, 6), 0))
			3: add(Vector3(some(0.1, 0.35), some(0.06, 0.22), some(0.1, 0.35)), at + Vector3.UP * 0.05, d.paint("6a675f"), Vector3(some(-0.4, 0.4), some(0, 6), 0))
			4: add(Vector3(some(0.4, 1.3), 0.02, some(0.4, 1.3)), at, Arena.matte(Color("3a0a08")), Vector3(0, some(0, 6), 0)) # old blood

# A thick yellow pipe beside a cracked column, with a flame out of the leak.
func gas() -> void:
	for k in PIPES.size():
		var at: Vector3 = PIPES[k]
		var out := -signf(at.x)
		solid(Vector3(0.7, HIGH, 0.7), at + Vector3(-out * 0.55, HIGH / 2, 0), d.paint("77736a"))
		for i in 9: # cracks in the column
			add(Vector3(0.03, some(0.3, 0.9), 0.05), at + Vector3(-out * 0.19, some(0.4, 3.4), some(-0.3, 0.3)), d.paint("151413"), Vector3(some(-0.7, 0.7), 0, 0))
		var node := Node3D.new()
		node.position = at
		bridge.place.add_child(node)
		var paint := Arena.Dressing.new({}, 0)
		paint.add(Vector3(0.36, HIGH, 0.36), Vector3(0, HIGH / 2, 0), paint.paint("c8921c", 0.3))
		for high: float in [0.5, 1.7, 3.2]:
			paint.add(Vector3(0.48, 0.14, 0.48), Vector3(0, high, 0), paint.paint("4a4e52", 0.5))
		paint.add(Vector3(0.3, 0.1, 0.52), Vector3(0, 2.3, 0), paint.paint("a01810", 0.3))
		Arena.batch(node, paint.boxes)
		var flame := Node3D.new()
		flame.position = Vector3(out * 0.18, 1.25, 0)
		for i in 3:
			flame.add_child(Arena.mesh_box(Vector3(0.5 - i * 0.13, 0.2 - i * 0.05, 0.2 - i * 0.05), Arena.glow(Color(["ff6a10", "ffb040", "6fb4ff"][i]), 2.6), Vector3(out * (0.35 - i * 0.08), 0.06 * i, 0)))
		Arena.shadeless(flame)
		node.add_child(flame)
		var hit := StaticBody3D.new()
		hit.collision_layer = 0
		hit.set_meta("pipe", k)
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(0.6, HIGH, 0.6) # a little wider than the pipe, so that shots count
		shape.position = Vector3(0, HIGH / 2, 0)
		hit.add_child(shape)
		node.add_child(hit)
		pipes.append({node = node, flame = flame, light = light(at + Vector3(out * 0.8, 1.6, 0), Color("ff8a30"), 4.4, 2.4), hit = hit, jig = 0.0})

func pipe_at(k: int) -> Vector3:
	return bridge.place.global_transform * (PIPES[k] + Vector3.UP * 1.3)

func light(at: Vector3, color: Color, reach: float, bright: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.omni_range = reach
	l.light_energy = bright
	l.add_to_group("bare") # the lamp swings and the fire flickers, and shadows would be drawn anew in every frame
	bridge.place.add_child(l)
	return l

func lamps() -> void:
	lamp = Node3D.new()
	lamp.position = Vector3(0.9, HIGH - 0.2, 3.4)
	lamp.add_child(Arena.mesh_box(Vector3(0.03, 1.1, 0.03), Arena.matte(Color("15181a")), Vector3(0, -0.55, 0)))
	lamp.add_child(Arena.mesh_box(Vector3(1.3, 0.09, 0.34), Arena.matte(Color("8f938a")), Vector3(0, -1.12, 0)))
	lamp.add_child(Arena.mesh_box(Vector3(1.2, 0.05, 0.26), Arena.glow(Color("e8f0ff"), 2.6), Vector3(0, -1.18, 0)))
	Arena.shadeless(lamp)
	bridge.place.add_child(lamp)
	bulb = light(Vector3(0.9, 2.6, 3.4), Color("dfe8ff"), 9, 2.2)
	light(Vector3(0, 2.8, bridge.LONG - 3.5), Color("ff7a28"), 14, 5.0)
	light(Vector3(0.5, 2.6, 12), Color("ff9a50"), 8, 1.2)

func draws() -> void:
	Arena.batch(bridge.place, d.boxes)

# --- The tower ---

# How far the gap is from the middle of the tower, as far as the tower reaches.
func shifted() -> float:
	if not tower:
		tower = city.tops[city.beside[bridge.site.way]]
	return clampf((bridge.site.at - tower.at).dot(bridge.across), -WIDE / 2 + 6, WIDE / 2 - 6)

# A tower of the city that may fall (skyline in city.gd): a slab with a machine room and a mast, and rows of windows as high as the storeys.
static func raise(of: Node3D, at: Vector3, way: Vector2i, rng: RandomNumberGenerator) -> void:
	var size := Vector2(DEEP, WIDE) if way.x else Vector2(WIDE, DEEP)
	var first: int = of.list.size()
	var tip: int = of.tips.size()
	var look := Color(rng.randf(), 0.1, rng.randf_range(0.2, 0.32), of.STREET + TALL)
	of.tier(at, size.x, size.y, 0, TALL, look)
	of.tier(at, size.x * 0.6, size.y * 0.6, TALL, TALL + 9, look)
	of.mast(at + Vector3(size.x * 0.12, 0, 0), TALL + 9, 34, 3, look)
	of.tops.append({at = at, half = WIDE / 2, look = look, first = first, many = of.list.size() - first, tip = tip, tips = of.tips.size() - tip, foot = of.tips[tip][1]})

# The tower stands in the city, or not. low: only as high as that, after the fall.
static func stands(of: Node3D, which: Dictionary, there: bool, low := INF) -> void:
	for k: int in which.many:
		var b: Array = of.list[which.first + k]
		if low < INF and k == 0:
			of.topple.put(which.first, Vector3(b[0].x, low - of.STREET, b[0].z), Vector3(b[1].x, (low + of.STREET) / 2, b[1].z), Basis(), b[3])
		else:
			of.topple.put(which.first + k, b[0] if there and low == INF else Vector3.ZERO, b[1], Basis(), b[3])
	for k: int in range(which.tip, which.tip + which.tips):
		var b: Array = of.tips[k]
		of.beacons.multimesh.set_instance_transform(k, Transform3D(Basis.from_scale(b[0] if there and low == INF else Vector3.ZERO), b[1]))
	which.foot.y = minf(low + 6, of.tips[which.tip][1].y)

# From here on the tower is drawn alone, in parts: the stump, the part under the bridge, the storey of the bridge and what's above, and the top.
func begins() -> void:
	while steps:
		prepare()
	var aside := shifted()
	var out: Vector3 = bridge.out
	over = Vector3.UP.cross(-out)
	home = tower.at * Vector3(1, 0, 1) - out * DEEP / 2 + bridge.across * aside + Vector3.UP * (bridge.middle().y + CUT * (1 - cos(bridge.LEAN)))
	var all := [] # as in `list` of city.gd
	var look: Color = tower.look
	# from x to x across, seen from the middle of the bridge, from z to z deep in, from y to y over the bridge
	var part := func(which: String, x: Vector2, z: Vector2, y: Vector2, plain := false) -> void:
		var size: Vector3 = bridge.across.abs() * (x.y - x.x) + out.abs() * (z.y - z.x) + Vector3.UP * (y.y - y.x)
		all.append([size, home + bridge.across * (x.x + x.y) / 2 + out * (z.x + z.y) / 2 + Vector3.UP * (y.x + y.y) / 2, 0.0, Color(look.r, look.g + FULL[which], 0.0 if plain else look.b, 9999.0 if plain else look.a)])
	var x := Vector2(-WIDE / 2 - aside, WIDE / 2 - aside)
	var half: float = bridge.HALF + 0.32
	var long: float = bridge.LONG + 0.8
	part.call("stump", x, Vector2(0, DEEP), Vector2(city.STREET - home.y - 1, -CUT))
	var z := 0.0
	for h: Array in HOLES + [[0, 0, DEEP, DEEP]]: # with a shaft under each hole in the floor of the bridge
		part.call("low", x, Vector2(z, h[2]), Vector2(-CUT, -0.4))
		if h[2] < DEEP:
			part.call("low", Vector2(x.x, h[0]), Vector2(h[2], h[3]), Vector2(-CUT, -0.4))
			part.call("low", Vector2(h[1], x.y), Vector2(h[2], h[3]), Vector2(-CUT, -0.4))
		z = h[3]
	part.call("high", Vector2(x.x, -half), Vector2(0, long), Vector2(-0.4, HIGH + 0.4))
	part.call("high", Vector2(half, x.y), Vector2(0, long), Vector2(-0.4, HIGH + 0.4))
	part.call("high", Vector2(x.x, x.x + 0.5), Vector2(long, DEEP), Vector2(-0.4, HIGH + 0.4))
	part.call("high", Vector2(x.y - 0.5, x.y), Vector2(long, DEEP), Vector2(-0.4, HIGH + 0.4))
	part.call("high", x, Vector2(DEEP - 0.3, DEEP), Vector2(-0.4, HIGH + 0.4))
	part.call("high", x, Vector2(0, DEEP), Vector2(HIGH + 0.4, CROWN))
	part.call("front", Vector2(-half, half), Vector2(0, 1), Vector2(-0.4, HIGH + 0.4))
	part.call("top", x, Vector2(0, DEEP), Vector2(CROWN, city.STREET + TALL - home.y))
	part.call("top", x * 0.6, Vector2(DEEP * 0.2, DEEP * 0.8), Vector2(city.STREET + TALL - home.y, city.STREET + TALL + 9 - home.y))
	for k in 22: # broken walls and beams that show when the top is off
		var at := Vector2(some(x.x + 1, x.y - 3), some(0, DEEP - 3))
		part.call("high", Vector2(at.x, at.x + some(0.6, 3)), Vector2(at.y, at.y + some(0.6, 3)), Vector2(CROWN - 1, CROWN + some(0.5, 5)), true)
	fallen = MultiMeshInstance3D.new()
	fallen.multimesh = city.boxes(all, BoxMesh.new())
	fallen.material_override = city.towers.material_override.duplicate()
	city.add(fallen)
	city.inks.append(fallen.material_override)
	stands(city, tower, false)
	for k in 2:
		var swarm := MultiMeshInstance3D.new()
		swarm.multimesh = MultiMesh.new()
		swarm.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		swarm.multimesh.use_custom_data = true
		swarm.multimesh.mesh = Ruins.lump() if k == 0 else BoxMesh.new()
		swarm.multimesh.instance_count = [LUMPS, BLOCKS][k]
		swarm.multimesh.visible_instance_count = 0
		swarm.material_override = city.topple.swarms[k].material_override.duplicate()
		city.add(swarm)
		city.inks.append(swarm.material_override)
		swarms.append(swarm)
	warns()
	shows()

# How far the fall is, 0-1: slowly at first, and then all of the weight.
func fell() -> float:
	var t: float = bridge.t
	var u := clampf((t - bridge.BREAKS) / (bridge.SLAMS - bridge.BREAKS), 0, 1)
	var p := (cosh(3.4 * u) - 1) / (cosh(3.4) - 1)
	var after: float = t - bridge.SLAMS
	return p if after < 0 else 1 - 0.035 * exp(-3.0 * after) * absf(sin(after * 8))

# Where the tower is, for whatever stands around `home` in the upright tower. In the end the edge of the bridge lies on the edge of the player's floor.
func pose(p: float) -> Transform3D:
	var to: Vector3 = bridge.middle() - home
	var out: Vector3 = bridge.out
	var swings := CUT * sin(bridge.LEAN * p)
	var at: Vector3 = home - out * (swings + (-to.dot(out) - CUT * sin(bridge.LEAN)) * p * p) + bridge.across * to.dot(bridge.across) * p * p + Vector3.UP * to.y * p
	return Transform3D(Basis(over, bridge.LEAN * p), at)

# And after the bridge has torn off: straight down, a little away from the player's tower. The upper part rolls over to one side, the lower part stands up.
func drop(s: float, upper: bool) -> Transform3D:
	var from := pose(1.0)
	var out: Vector3 = bridge.out
	var away: Vector3 = out * (2.6 * s + 0.7 * s * s) - Vector3.UP * (4.8 * s * s if upper else 5.6 * s * s) + bridge.across * (1.6 * s * s if upper else 0.0)
	var turn := Basis(out, -0.055 * s * s) * Basis(over, -0.03 * s - 0.012 * s * s) if upper else Basis(over, -0.075 * s)
	return Transform3D(turn * from.basis, from.origin + away)

# What moves, in this moment.
func shows() -> void:
	var t: float = bridge.t
	var torn: float = bridge.torn
	var now := pose(fell())
	if t < bridge.BREAKS and t > 0:
		now.basis = Basis(over, 0.0012 * sin(t * 31) * t / bridge.BREAKS)
	var low := now
	var top := now
	var since: float = t - (bridge.SLAMS - 1.1)
	if since > 0: # the top breaks off, stays behind, and goes down behind the tower
		top = Transform3D(Basis(over, -0.10 * since * since) * now.basis, now.origin + Vector3.UP * (0.6 * since - 5.0 * since * since) + bridge.out * (5.0 * since + 2.0 * since * since))
	if torn >= 0:
		now = drop(torn, true)
		low = drop(torn, false)
		bridge.place.global_transform = now * Transform3D(Basis(bridge.across, Vector3.UP, bridge.out), Vector3.ZERO)
	var rows := PackedVector4Array()
	for at: Transform3D in [Transform3D(), low * Transform3D(Basis(), -home), top * Transform3D(Basis(), -home), now * Transform3D(Basis(), -home),
			now * Transform3D(Basis(), -home) if t < bridge.SLAMS else Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.DOWN * 900), Transform3D()]:
		for row in 3:
			rows.append(Vector4(at.basis.x[row], at.basis.y[row], at.basis.z[row], at.origin[row]))
	var mat: ShaderMaterial = fallen.material_override
	mat.set_shader_parameter("falls", rows)
	var dark := lerpf(city.STREET + TALL, city.STREET, clampf((t - 0.8) / 4.6, 0, 1) ** 1.2)
	mat.set_shader_parameter("doom", Vector4(dark, smoothstep(0, 0.3, t) * lerpf(1.0, 0.35, smoothstep(bridge.SLAMS, bridge.SLAMS + 4, t)), 0.75 * smoothstep(bridge.SLAMS - 1.2, bridge.SLAMS, t), home.y + CROWN))
	for swarm in swarms:
		swarm.material_override.set_shader_parameter("since", t)

func step(delta: float, before: float) -> void:
	clock += delta
	var t: float = bridge.t
	if fallen and (t < bridge.SLAMS + 6 or bridge.torn >= 0): # and in between the tower lies still
		shows()
	elif fallen:
		for swarm in swarms:
			swarm.material_override.set_shader_parameter("since", t)
	if t < bridge.SLAMS:
		cracks(before)
	if t > bridge.SLAMS:
		var wild := 1.0 if bridge.flees >= 0 else 0.0
		lamp.rotation = Vector3(0.19 + sin(clock * 1.9) * (0.13 + 0.25 * wild), 0, sin(clock * 1.5 + 1) * (0.1 + 0.2 * wild))
		bulb.light_energy = 2.2 * float(sin(clock * 23) + sin(clock * 7.7) + sin(clock * 3.1) > -1.3 + 1.2 * wild)
		for k in pipes.size():
			var p := pipes[k]
			var share: float = bridge.goal.shares[bridge.PIPE + k]
			p.jig = maxf(p.jig - delta * 3, 0)
			if share >= 1 and p.flame.visible:
				bursts(k)
			p.flame.scale = Vector3.ONE * (0.8 + 1.5 * share + 0.25 * sin(clock * 27 + k) + p.jig)
			p.light.light_energy = (2.0 + 2.5 * share + 0.8 * sin(clock * 19 + k * 2)) * float(share < 1)
		throng.visible = t > bridge.SLAMS + 0.6
		if throng.visible:
			throng.step(delta, bridge.place.global_transform)
	if bridge.torn > 7.5 and not gone:
		ends()

# --- Dust and rubble ---

func lump(which: int, at: Vector3, size: float, speed: Vector3, when: float) -> void:
	var all := swarms[which].multimesh
	var i: int = used[which] % all.instance_count
	used[which] += 1
	var much := Vector3(some(0.8, 1.25), some(0.75, 1), some(0.8, 1.25)) if which == 0 else Vector3(some(0.5, 1), some(0.2, 0.7), some(0.4, 1))
	all.set_instance_transform(i, Transform3D(Basis.from_scale(much * size), at))
	all.set_instance_custom_data(i, Color(speed.x, speed.y, speed.z, when))
	all.visible_instance_count = mini(used[which], all.instance_count)

func around(much: float) -> Vector3:
	return Vector3(some(-1, 1), some(-1, 1), some(-1, 1)) * much

# Before the fall: dust shoots out of the storeys that are about to break, and the front comes off.
func warns() -> void:
	var out: Vector3 = bridge.out
	for k in Topple.JETS.size():
		for i in 8:
			lump(0, home + bridge.across * some(-15, 15) + Vector3.UP * [16, -4, 28, 4][k] - out * 2, some(3, 7), -out * some(8, 26) + Vector3.UP * some(-4, 8), Topple.JETS[k] + some(0, 0.25))
	for i in 24:
		lump(0, home + bridge.across * some(-18, 18) + Vector3.DOWN * some(20, 34), some(6, 13), -out * some(4, 26) + Vector3.UP * some(0, 24), bridge.BREAKS + some(0, 0.6))
	for i in 60:
		lump(1, home + bridge.across * some(-17, 17) + Vector3.UP * some(-10, 90) - out, some(0.8, 3.0), -out * some(1, 8), some(1.0, bridge.BREAKS + 2.5))

# Over the edge, along the whole side, and low over the floor.
func slams() -> void:
	var out: Vector3 = bridge.out
	var at: Vector3 = bridge.middle()
	var t: float = bridge.t
	for i in 110:
		var u := some(-1, 1)
		lump(0, at + bridge.across * u * 17 + out * some(0, 2) + Vector3.UP * some(-2, 9), some(0.6, 2.2), -out * some(3, 17) + bridge.across * u * some(2, 9) + Vector3.UP * some(1, 9), t + some(0, 0.35))
	for i in 40:
		lump(0, at + out * some(4, 24) + bridge.across * some(-24, 24) + Vector3.UP * CROWN, some(3, 8), out * some(-4, 14) + bridge.across * some(-14, 14) + Vector3.UP * some(2, 22), t + some(0, 0.6))
	for i in 50:
		lump(1, at + bridge.across * some(-9, 9) + Vector3.UP * some(0, 14), some(0.4, 1.6), -out * some(1, 9) + bridge.across * some(-4, 4) + Vector3.UP * some(0, 8), t + some(0, 0.4))
	bridge.mass.collision_layer = Arena.WORLD
	for p in pipes:
		p.hit.collision_layer = Arena.WORLD
	arena.only_here(func() -> void:
		for k in 6:
			var b = arena.burst(at + bridge.across * some(-5, 5) + Vector3.UP * some(0.3, 2), Color(["a89c8a", "7a7164", "988c7a"][k % 3]), 30, [0.28, 0.14, 0.08][k % 3])
			b.direction = -out + Vector3.UP * 0.4
			b.spread = 40
			b.slowest = 3
			b.fastest = 15
			b.gravity = -9.0 if k % 2 else -1.0
			b.life = 1.6
			b.smallest = 0.3
		for k in 9: # what was in the offices slides out onto the floor
			var size: Vector3 = [Vector3(1.6, 0.1, 0.8), Vector3(0.5, 0.7, 0.75), Vector3(0.6, 0.42, 0.06), Vector3(0.5, 0.6, 0.5)][k % 4]
			var paint: Material = Arena.matte(Color(["7a6248", "3b414b", "16181c", "23272c"][k % 4]))
			arena.gib_body(Arena.mesh_box(size, paint), Transform3D(Basis.from_euler(around(1.5)), at + bridge.across * some(-3.4, 3.4) + out * some(0.5, 2) + Vector3.UP * some(0.6, 2)), AABB(-size / 2, size), -out * some(5, 12) + Vector3.UP * some(1, 4), paint))

# The tower lies there already, for a player who comes later.
func lies() -> void:
	throng.came = bridge.LONG
	bridge.mass.collision_layer = Arena.WORLD
	for k in pipes.size():
		pipes[k].hit.collision_layer = Arena.WORLD if bridge.goal.shares[bridge.PIPE + k] < 1 else 0
	shows()

func cracks(before: float) -> void:
	var t: float = bridge.t
	var me: CharacterBody3D = arena.player
	var near: Vector3 = me.camera.global_position + (home - me.position).normalized() * 9
	var passes := func(at: float) -> bool: return before < at and t >= at
	if passes.call(0.02):
		arena.play("crown_break", near, 0.6, 5)
		me.shake = maxf(me.shake, 0.9)
		heeds(1.6)
	for k in Topple.JETS.size():
		if passes.call(Topple.JETS[k]):
			arena.play(["groan_steel", "front_tear", "groan_steel", "above_gives"][k], near, [0.6, 0.7, 0.5, 0.6][k], 4)
			me.shake = maxf(me.shake, 0.5 + 0.1 * k)
	if passes.call(bridge.BREAKS):
		arena.play("crown_break", near, 0.72, 7)
		me.shake = maxf(me.shake, 1.3)
		heeds(4.0)
	if passes.call(bridge.SLAMS - 2.6):
		arena.play("groan_steel", near, 0.42, 7)
	if passes.call(bridge.SLAMS - 1.2):
		arena.play("backdraft", near, 0.6, 6)
	if t > bridge.BREAKS:
		me.shake = maxf(me.shake, 0.25 + 0.9 * fell())

# Everybody looks at the tower.
func heeds(secs: float) -> void:
	arena.rush.heeds = bridge.out
	arena.rush.looks = secs
	arena.rush.listen_to(bridge.middle() + bridge.out * 20 + Vector3.UP * 20, secs)

# --- The pipes, and the end ---

func sparks(k: int, at: Vector3) -> void:
	pipes[k].jig = 0.9
	arena.only_here(func() -> void:
		var b = arena.burst(at, Color("ffc060"), 30, 0.045)
		b.shine = 3.0
		b.fastest = 10.0)
	arena.play("ding", at, 0.75 + 0.4 * bridge.goal.shares[bridge.PIPE + k], 2)

func bursts(k: int) -> void:
	var p := pipes[k]
	p.hit.collision_layer = 0
	p.flame.hide()
	var at := pipe_at(k)
	for m in p.node.get_children():
		if m is MultiMeshInstance3D: # the pipe hangs from the ceiling in two pieces
			m.rotation = Vector3(0.12, 0.3, 0.16 * signf(PIPES[k].x))
			m.position.y = 0.7
	for i in 14:
		lump(0, at + around(1), some(1.2, 3), around(7) + Vector3.UP * 3, bridge.t + some(0, 0.3))

func gives() -> void:
	for i in 30:
		lump(0, bridge.deep_in(some(1, 24), some(-3.5, 3.5), HIGH - 0.4), some(0.7, 1.8), Vector3.DOWN * some(1, 4), bridge.t + some(0, bridge.FLEES - 1))
	for i in 40:
		lump(1, bridge.deep_in(some(1, 24), some(-3.6, 3.6), HIGH - 0.3), some(0.2, 0.7), Vector3.DOWN, bridge.t + some(0, bridge.FLEES - 0.5))

func tears() -> void:
	throng.gone = 0.0
	bridge.mass.collision_layer = 0
	for p in pipes:
		p.hit.collision_layer = 0
	var out: Vector3 = bridge.out
	var at: Vector3 = bridge.middle()
	var t: float = bridge.t
	for i in 120:
		lump(0, at + bridge.across * some(-17, 17) + out * some(1, 6) + Vector3.UP * some(-9, 4), some(0.7, 2.6), out * some(-2, 9) + Vector3.UP * some(-2, 13), t + some(0, 1.4))
	for i in 60:
		lump(1, at + bridge.across * some(-16, 16) + out * some(0, 8) + Vector3.UP * some(-2, 16), some(0.5, 2.8), out * some(0, 8) + Vector3.UP * some(-3, 6), t + some(0, 1.0))
	for i in 70: # out of the street, when the tower lands
		var way := Vector3.FORWARD.rotated(Vector3.UP, some(0, TAU))
		lump(0, Vector3(at.x, city.STREET, at.z) + out * 16 + way * some(6, 22), some(12, 24), way * some(12, 40) + Vector3.UP * some(20, 95), t + 5.4 + some(0, 0.6))

# The tower lies in the street, and only the stump is left, for the rest of the run.
func ends() -> void:
	gone = true
	stands(city, tower, true, home.y - CUT)
	fallen.hide()
	bridge.place.hide()
	throng.hide()
	arena.play("rumble", null, 0.5, 6)
	arena.play("slab_slam", arena.player.camera.global_position + bridge.out * 6 + Vector3.DOWN * 5, 0.4, 6)
	arena.player.shake = maxf(arena.player.shake, 1.5)
