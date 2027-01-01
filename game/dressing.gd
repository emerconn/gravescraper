extends RefCounted
# Makes each theme look like somewhere. Walls and crates get a builder each, and open floor gets clutter you can walk over.
# Everything here is only for show and stays inside the cells of the wall or crate; collision is made in builder.gd.

const Arena := preload("res://game/arena.gd")
const Stained := preload("res://game/stained.gd")
const Bowels := preload("res://game/bowels_look.gd") # walls and organs of THE BOWELS
const H := 4.0 # walls

var lives := [] # what moves in the walls of THE BOWELS: [what, cell, where, out of the wall, how big] (bowels_life.gd)
var grates: Array[Vector3] = [] # glowing grates, which are more than decoration (vents.gd)
var boxes := [] # what has been added: [where, size, material] of each, for Arena.batch
var stage := Vector3.INF # the middle of the studio's stage: painted scenery turns the painted side there
var bare := {} # cells whose ceiling has to stay free, for a mirror ball (disco.gd)
var rng := RandomNumberGenerator.new()
var look: Dictionary

func _init(theme: Dictionary, random_seed: int) -> void:
	look = theme
	rng.seed = random_seed

static var made := {}
var stuff := "" # what all the boxes are made of (laid.gd), or by the colour
var edge := 0.022 # how much of each box's edges is worn. 0 for many that make up one thing

# what: what the box is made of (laid.gd), if the colour doesn't make that plain.
func paint(color: String, shine := 0.0, what := stuff) -> Material:
	if not what and shine and look.get("wall") in ["neon", "tile", "flat"]: # lacquer and chrome don't rust
		what = "gunmetal"
	var key := [color, shine, what, look.is_empty(), edge]
	if key not in made:
		var hue := Color(color)
		made[key] = Arena.Paint.thing(what if what else Arena.Paint.guess(hue, shine), hue * 1.15, shine * 0.7, 0.95 - shine * 0.55, {edge = edge, stands = 0.0 if look.is_empty() else 1.0})
	return made[key]

# The same for what has been made and painted: green is only a colour there. As leaves the green zombie on the target had dark gaps in the face.
func coated(color: String) -> Material:
	return paint(color, 0.0, "worn" if Arena.Paint.guess(Color(color), 0.0) == "leaves" else "")

# The body of a wall. The stones are where the stones are in the world, so the stones go on from one cell to the next.
func built(color: String, what: String, shine := 0.0) -> Material:
	var key := [color, shine, what]
	if key not in made:
		var m := Arena.Paint.wall(what, Color(color) * 1.15, H, {stands = 1.0})
		m.metallic = shine * 0.7
		m.roughness = 0.95 - shine * 0.55
		made[key] = m
	return made[key]

static var candles := {} # everything small that glows in a theme, as [color, power]: rush.gd lets the glow go down with the lamps

var saints := {} # the windows right through a wall (shell.gd)
var glows := false # whether anything on this side of the wall has been lit

func lit(color: String, power := 2.0) -> Material:
	glows = true
	if not look:
		return Arena.glow(Color(color), power)
	var key := [color, power]
	if key not in candles:
		candles[key] = Arena.glow(Color(color), power).duplicate()
	return candles[key]

# --- What glows lights the room ---

var lights := [] # [where, colour, power, reach, which way or nowhere, which church window, on what]
var on := Vector3i.ZERO # what is being made: a cell, and which part of the cell (clings.gd)

const APART := 2.2 # metres between two small lights of different colours. Closer, and nobody tells one light from the other, but the chip pays for both

# A small light for something that glows, unless there's one of that colour already nearby: each light costs wherever the light reaches.
func shines(at: Vector3, color: String, power: float, reach: float, way := Vector3.ZERO, window := 0) -> void:
	if lights.any(func(l: Array) -> bool: return l[1] == color and l[0].distance_to(at) <= (3.0 if way else reach * 0.8) and (not way or (l[4] * Vector3(1, 0, 1)).dot(way) > 0)): # a window right through a wall shines on both sides
		return
	var others := lights.filter(func(l: Array) -> bool: return l[1] != color and not way and not l[4] and l[0].distance_to(at) <= APART)
	if others and hash(Vector3i(at * 8)) % 2: # the place decides which colour shines. Once the first colour always did, and no orange tube in the club lit anything
		return
	for l: Array in others:
		lights.erase(l)
	lights.append([at, color, power, reach, way, window, on])

# rush.gd lets every such light go down with the lamps.
static func light(l: Array) -> Light3D:
	var out: Light3D = SpotLight3D.new() if l[4] else OmniLight3D.new()
	out.position = l[0]
	out.light_color = Color(l[1])
	out.light_energy = l[2]
	out.set_meta("power", l[2])
	out.add_to_group("candles")
	if l[4]: # coloured blocks on the floor
		out.basis = Basis.looking_at(l[4])
		out.spot_range = l[3]
		out.spot_angle = 36
		out.spot_attenuation = 0.5
		out.light_projector = Stained.pictures(l[5])[2]
		out.light_volumetric_fog_energy = 0.1 # fog knows nothing of the picture, and would be white
	else:
		out.omni_range = l[3]
	return out

func add(size: Vector3, at: Vector3, mat: Material, turn := Vector3.ZERO) -> void:
	boxes.append([Transform3D(Basis.from_euler(turn), at), size, mat])

func some(low: float, high: float) -> float:
	return rng.randf_range(low, high)

# at: the middle of a cell, on the floor. sides: which of left, right, back and front are open.
func wall(at: Vector3, sides: Array) -> void:
	call("wall_" + look.wall, at, sides)

func crate(at: Vector3) -> void:
	call("crate_" + look.crate, at)

# Calls back for each open side: which way the side faces, and the side's middle on the face of the wall.
func faces(at: Vector3, sides: Array, each: Callable) -> void:
	for i in 4:
		if sides[i]:
			var way: Vector3 = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][i]
			glows = false
			each.call(way, at + way, absf(way.x) > 0)
			sides[i] = not glows # cloth would hang over the lamp (flutter.gd)

# A size given as along the wall, up, and out of the wall.
static func flat(along: float, up: float, out: float, turned: bool) -> Vector3:
	return Vector3(out, up, along) if turned else Vector3(along, up, out)

static func aside(by: float, turned: bool) -> Vector3:
	return Vector3(0, 0, by) if turned else Vector3(by, 0, 0)

# --- Ceilings, 0.25 thick on top of the walls ---

# cell: which cell, so pipes and beams run on from one cell to the next. open: whether the player can stand under the ceiling.
func ceiling(at: Vector3, cell: Vector2i, open: bool) -> void:
	var up := at + Vector3.UP * (H + 0.125)
	var under := at + Vector3.UP * H
	var plate := func(color: String, shine := 0.0) -> void: add(Vector3(2, 0.25, 2), up, paint(color, shine))
	match look.wall:
		"office": # tiles in a grid, and some tiles have come down
			plate.call("2b3038")
			if open:
				for x: float in [-0.5, 0.5]:
					for z: float in [-0.5, 0.5]:
						if rng.randf() > 0.14:
							var hangs := rng.randf() < 0.05
							add(Vector3(0.96, 0.04, 0.96), under + Vector3(x, -0.03 if not hangs else -0.24, z), paint(["b9bcb4", "adb0a8", "9c9a88"][rng.randi() % 3]), Vector3(0, 0, 0.5 if hangs else 0.0))
						elif rng.randf() < 0.5: # a cable
							dangles(under + Vector3(x, 0, z), 0.03, some(0.3, 0.8), paint("16181c"), 0.2)
		"tile":
			plate.call("87938f")
			if open and cell.y % 3 == 0:
				add(Vector3(2, 0.16, 0.16), under + Vector3(0, -0.18, -0.4), paint("6f7b77", 0.7))
				add(Vector3(2, 0.1, 0.1), under + Vector3(0, -0.14, -0.1), paint("8a3a2a", 0.4))
				add(Vector3(0.06, 0.29, 0.2), under + Vector3(0.5, -0.135, -0.4), paint("30363a", 0.8)) # what holds the pipes
				add(Vector3(0.05, 0.22, 0.14), under + Vector3(-0.3, -0.1, -0.1), paint("30363a", 0.8))
			if open and rng.randf() < 0.12: # the pipe drips
				add(Vector3(some(0.4, 1.1), 0.012, some(0.4, 1.1)), under + Vector3(some(-0.4, 0.4), -0.008, some(-0.4, 0.4)), paint("4a5648"), Vector3(0, some(0, 3), 0))
		"tank":
			plate.call("2a2420", 0.3)
			if open and cell.x % 3 == 0:
				add(Vector3(0.3, 0.3, 2), under + Vector3(0, -0.15, 0), paint("4a3a2c", 0.5))
			if open and cell.y % 4 < 2:
				var z := some(-0.02, 0.02) + 0.5 * (cell.y % 2)
				add(Vector3(2, 0.26, 0.26), under + Vector3(0, -0.42, z), paint(["7a5530", "5a5a56"][cell.y % 2], 0.7))
				add(Vector3(0.05, 0.36, 0.05), under + Vector3(0.6, -0.15, z), paint("2c2622", 0.6)) # and hangs from a rod
			if open and rng.randf() < 0.1:
				dangles(under + Vector3(some(-0.7, 0.7), 0, some(-0.7, 0.7)), 0.05, some(0.4, 1.1), paint("7d8488", 0.8), 0.0)
		"arch": # ribs
			plate.call("3c3733")
			if open:
				if cell.x % 3 == 0:
					add(Vector3(0.34, 0.4, 2), under + Vector3(0, -0.2, 0), paint("6a635e"))
				if cell.y % 3 == 0:
					add(Vector3(2, 0.4, 0.34), under + Vector3(0, -0.2, 0), paint("6a635e"))
				if cell.x % 3 == 0 and cell.y % 3 == 0:
					add(Vector3(0.6, 0.3, 0.6), under + Vector3(0, -0.45, 0), paint("8a857c"))
					add(Vector3(0.26, 0.2, 0.26), under + Vector3(0, -0.66, 0), paint("a88642", 0.6))
		"neon":
			plate.call("0e0b14", 0.8)
			if open and cell not in bare and rng.randf() < 0.3:
				var color: String = ["ff2ad0", "2ae8ff", "8a4aff"][(cell.x / 3 + cell.y / 3) % 3 if cell.x + cell.y >= 0 else 0]
				add(Vector3(1.9, 0.05, 0.06) if cell.y % 2 else Vector3(0.06, 0.05, 1.9), under + Vector3(0, -0.04, 0), lit(color, 2.2))
				shines(under + Vector3.DOWN * 0.5, color, 1.6, 5.0)
		"flat": # all black, with pipes for the lamps, and a dark lamp here and there
			add(Vector3(2, 0.25, 2), up, paint("121216", 0.0, "worn"))
			if open and cell.y % 3 == 0:
				add(Vector3(2, 0.07, 0.07), under + Vector3(0, -0.16, 0), paint("3a3c42", 0.8))
				add(Vector3(0.04, 0.2, 0.04), under + Vector3(0.7, -0.07, 0), paint("2a2b30", 0.8))
				if rng.randf() < 0.35:
					var x := some(-0.6, 0.4)
					add(Vector3(0.05, 0.16, 0.05), under + Vector3(x, -0.24, 0), paint("2a2b30", 0.8))
					add(Vector3(0.24, 0.24, 0.34), under + Vector3(x, -0.4, 0.05), paint("17171b", 0.6), Vector3(some(0.3, 0.8), some(-0.6, 0.6), 0))
			if open and rng.randf() < 0.12:
				dangles(under + Vector3(some(-0.7, 0.7), 0, some(-0.7, 0.7)), 0.035, some(0.3, 0.9), paint("0c0c0f"), 0.25)
		"crypt": # stones that will come down one day, and roots
			plate.call("34312a")
			if open:
				for k in 3:
					add(Vector3(some(0.5, 1.0), 0.1 + rng.randi() % 9 * 0.02 + k * 0.006, some(0.5, 1.0)), under + Vector3(some(-0.5, 0.5), -0.04, some(-0.5, 0.5)), paint(["45423a", "3a372f", "504c42"][k]), Vector3(0, some(-0.1, 0.1), 0))
				if rng.randf() < 0.2:
					for k in 3:
						dangles(under + Vector3(some(-0.6, 0.6), 0, some(-0.6, 0.6)), 0.04, some(0.3, 0.9), paint("3b2a1a"), 0.3)
		"hedge": # panes in a white frame, with the sky behind the panes, and what has grown up to the panes
			add(Vector3(2, 0.05, 2), up, glass("a8d8c0", 0.16))
			for k: float in [-1, 1]: # never into the next cell's frame, or the two frames flicker
				add(Vector3(0.08, 0.22, 2), up + Vector3(k * 0.96, 0, 0), paint("d4dacc"))
				add(Vector3(2, 0.21, 0.08), up + Vector3(0, 0, k * 0.96), paint("d4dacc"))
			if open and rng.randf() < 0.45: # ivy along the frame, and a strand that hangs down from the ivy. Never from a pane: leaves under glass float (the user)
				var turned := rng.randf() < 0.5
				var side := 0.96 if rng.randf() < 0.5 else -0.96
				var from := some(-0.5, 0.5)
				for way: Vector3 in [aside(1, turned), aside(-1, turned), Vector3.DOWN]:
					grows(under + Vector3.UP * 0.03 + aside(from, turned) + aside(side, not turned), way, rng.randi_range(2, 4))
		"bowels":
			Bowels.ceiling(self, at, cell, open)
		_:
			plate.call("33363a", 0.5)

# A cable, a chain or a root from there down, and never beside the ceiling. slants: how far to each side at most.
func dangles(from: Vector3, thick: float, long: float, mat: Material, slants: float) -> void:
	var turn := Vector3(some(-slants, slants), 0, some(-slants, slants))
	add(Vector3(thick, long, thick), from + Basis.from_euler(turn) * Vector3.DOWN * (long / 2 - 0.03), mat, turn)

# Clumps of leaves from there on, each stuck in the clump before.
func grows(from: Vector3, way: Vector3, many: int) -> void:
	var before := 0.0
	for k in many:
		var big := some(0.14, 0.3)
		from += (way + Vector3(some(-0.3, 0.3), some(-0.3, 0.1), some(-0.3, 0.3))).normalized() * (before + big) * 0.42
		add(Vector3.ONE * big, from, paint(["2b4a26", "35592c", "1f3a1c"][k % 3]), Vector3(some(-1, 1), some(-1, 1), 0))
		before = big

static var panes := {}
func glass(color: String, thick: float) -> Material:
	if color not in panes:
		var m := StandardMaterial3D.new()
		m.emission_enabled = true
		m.emission = Color(color)
		m.emission_energy_multiplier = 0.05
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(color, thick)
		m.roughness = 0.1
		panes[color] = m
	return panes[color]

# --- Walls ---

# A dead arm that hangs over the sill of an open grave: a torn sleeve, a forearm with a wound, a hand, and what has run down the wall. One green block there looked like a mossy stick, because green
# paint is leaves (the user: "what is this green thing?").
func hanging_arm(face: Vector3, way: Vector3, turned: bool) -> void:
	var lean := way * some(-0.12, 0.12)
	for b: Array in [[0.16, 0.15, 0.3, 0.13, 1.08, "3a4048"], [0.17, 0.17, 0.15, 0.25, 1.02, "30353c"], [0.13, 0.2, 0.13, 0.255, 0.86, "8e957c"], [0.118, 0.19, 0.118, 0.255, 0.68, "7f8870"], [0.126, 0.07, 0.126, 0.256, 0.76, "5e1410"],
			[0.14, 0.13, 0.08, 0.25, 0.53, "979c84"], [0.144, 0.08, 0.076, 0.24, 0.44, "6c7059"]]: # width, height, depth, how far out, how high
		add(flat(b[0], b[1], b[2], turned), face + way * b[3] + Vector3.UP * 1.08 + Basis.from_euler(lean) * Vector3.UP * (b[4] - 1.08), paint(b[5], 0.0, "worn"), lean) # the arm leans in one piece, or at some angles two sides lie in one place and flicker
	for k in 3:
		add(flat(0.04 + 0.012 * k, some(0.2, 0.5), 0.012 + 0.003 * k, turned), face + way * 0.012 + Vector3.UP * some(0.55, 0.72) + aside(-0.09 + k * 0.08, turned), paint("3c0705", 0.0, "worn"))

func wall_crypt(at: Vector3, sides: Array) -> void:
	add(Vector3(2, H - 0.3, 2), at + Vector3.UP * (H - 0.3) / 2, built("4d5049", "ashlar"))
	add(Vector3(2.16, 0.16, 2.16), at + Vector3.UP * (H - 0.22), paint("666a60"))
	add(Vector3(1.9, 0.2, 1.9), at + Vector3.UP * (H - 0.06), paint("3b3e38"))
	add(Vector3(2.1, 0.36, 2.1), at + Vector3.UP * 0.18, paint("3b3e38"))
	var each := func(way: Vector3, face: Vector3, turned: bool) -> void:
		match rng.randi() % 5:
			0, 1: # drawers for the dead
				for row in 3:
					for k: float in [-0.48, 0.48]:
						add(flat(0.86, 0.84, 0.06, turned), face + way * 0.01 + Vector3.UP * (0.86 + row * 0.95) + aside(k, turned), paint("5d6058"))
						add(flat(0.3, 0.07, 0.03, turned), face + way * 0.05 + Vector3.UP * (0.92 + row * 0.95) + aside(k, turned), paint("a88642", 0.8))
			2: # one is open
				add(flat(1.0, 1.0, 0.04, turned), face + way * 0.005 + Vector3.UP * 1.5, lit("050303", 0.0))
				for side: float in [-0.55, 0.55]:
					add(flat(0.1, 1.2, 0.1, turned), face + way * 0.04 + Vector3.UP * 1.5 + aside(side, turned), paint("666a60"))
				add(flat(1.24, 0.11, 0.11, turned), face + way * 0.045 + Vector3.UP * 2.08, paint("5d6058"))
				add(flat(1.24, 0.11, 0.16, turned), face + way * 0.06 + Vector3.UP * 0.95, paint("5d6058"))
				hanging_arm(face + aside(some(-0.26, 0.26), turned), way, turned)
			3: # ivy
				for k in 9:
					add(Vector3.ONE * some(0.14, 0.34), face + aside(some(-0.9, 0.9), turned) + Vector3.UP * (H - 0.4 - k * some(0.15, 0.38)), paint(["2f4424", "3b5230"][k % 2]), Vector3(some(-1, 1), some(-1, 1), 0))
			4: # a torch
				add(flat(0.08, 0.5, 0.08, turned), face + way * 0.12 + Vector3.UP * 2.1, paint("2a1c10"), Vector3(0.25 * way.z, 0, -0.25 * way.x))
				add(Vector3(0.14, 0.2, 0.14), face + way * 0.18 + Vector3.UP * 2.45, lit("ff9a40", 3))
				shines(face + way * 0.6 + Vector3.UP * 2.6, "ff8a30", 2.2, 6.0)
	faces(at, sides, each)


func wall_container(at: Vector3, sides: Array) -> void:
	var color: String = ["8a5226", "2f5a6a", "8a6a24", "4a5a3a"][absi(hash(Vector3i(at / 4))) % 4]
	add(Vector3(1.94, 1.9, 1.94), at + Vector3.UP * 0.98, paint(color, 0.3))
	add(Vector3(1.94, 1.9, 1.94), at + Vector3.UP * 2.98, paint(["2f5a6a", "8a5226", "50545a", "8a6a24"][absi(hash(Vector3i(at / 4) + Vector3i.ONE)) % 4], 0.3))
	for y: float in [0.05, 1.95, 2.05, 3.94]:
		add(Vector3(2.0, 0.1, 2.0), at + Vector3.UP * y, paint("26282c", 0.5))
	var each := func(way: Vector3, face: Vector3, turned: bool) -> void:
		for k in 7: # corrugated
			add(flat(0.12, 1.75, 0.05, turned), face - way * 0.01 + Vector3.UP * 0.99 + aside(-0.87 + k * 0.29, turned), paint(color, 0.3))
			add(flat(0.12, 1.75, 0.05, turned), face - way * 0.01 + Vector3.UP * 2.99 + aside(-0.87 + k * 0.29, turned), paint("50545a", 0.3))
		if rng.randf() < 0.25:
			add(flat(0.7, 0.5, 0.03, turned), face + way * 0.03 + Vector3.UP * 1.2, paint("d8a81c"))
			add(flat(0.5, 0.08, 0.02, turned), face + way * 0.05 + Vector3.UP * 1.2, paint("1a1a1a"))
		elif rng.randf() < 0.3: # scaffolding
			for k: float in [-0.85, 0.85]:
				add(Vector3(0.07, H, 0.07), face + way * 0.12 + Vector3.UP * H / 2 + aside(k, turned), paint("9a9a90", 0.8))
			add(flat(2.0, 0.07, 0.07, turned), face + way * 0.12 + Vector3.UP * 2.0, paint("9a9a90", 0.8))
			add(flat(0.05, 2.5, 0.05, turned), face + way * 0.12 + Vector3.UP * 1.0, paint("9a9a90", 0.8), Vector3(0.95, 0, 0) if turned else Vector3(0, 0, 0.95))
	faces(at, sides, each)


func wall_hedge(at: Vector3, sides: Array) -> void:
	add(Vector3(2, 0.4, 2), at + Vector3.UP * 0.2, paint("76786c"))
	add(Vector3(1.86, H - 0.6, 1.86), at + Vector3.UP * (H / 2 + 0.1), paint("22381f"))
	for k in 5:
		add(Vector3(some(0.4, 0.9), some(0.2, 0.5), some(0.4, 0.9)), at + Vector3(some(-0.6, 0.6), H - some(0.1, 0.3), some(-0.6, 0.6)), paint(["2b4a26", "35592c"][k % 2]), Vector3(0, some(0, 3), 0))
	var each := func(_way: Vector3, face: Vector3, turned: bool) -> void:
		for k in 11:
			add(Vector3.ONE * some(0.22, 0.5), face + aside(some(-0.85, 0.85), turned) - _way * 0.08 + Vector3.UP * some(0.6, H - 0.4), paint(["2b4a26", "35592c", "1f3a1c"][k % 3]), Vector3(some(-1, 1), some(-1, 1), some(-1, 1)))
		for k in rng.randi() % 5: # roses
			var there := face + aside(some(-0.8, 0.8), turned) + Vector3.UP * some(0.8, 3)
			add(Vector3.ONE * 0.24, there, paint("2b4a26"), Vector3(some(-1, 1), some(-1, 1), 0)) # the leaf that holds the rose
			add(Vector3.ONE * 0.13, there + _way * 0.14, paint(["8a1424", "b8b0a0"][rng.randi() % 2]), Vector3(0.6, 0.6, 0))
	faces(at, sides, each)


func wall_office(at: Vector3, sides: Array) -> void:
	add(Vector3(1.9, H - 0.4, 1.9), at + Vector3.UP * (H - 0.4) / 2, built("49505c", "plaster"))
	add(Vector3(2, 0.4, 2), at + Vector3.UP * (H - 0.2), paint("2b3038"))
	add(Vector3(1.98, 0.14, 1.98), at + Vector3.UP * 0.07, paint("20242a"))
	var each := func(way: Vector3, face: Vector3, turned: bool) -> void:
		match rng.randi() % 5:
			0: # filing cabinets
				for k: float in [-0.5, 0.5]:
					add(flat(0.86, 1.9, 0.09, turned), face - way * 0.01 + Vector3.UP * 1.05 + aside(k, turned), paint("7c8078", 0.4))
					for row in 4:
						add(flat(0.76, 0.4, 0.03, turned), face + way * 0.04 + Vector3.UP * (0.36 + row * 0.46) + aside(k, turned), paint("8f938a", 0.4))
						add(flat(0.2, 0.05, 0.03, turned), face + way * 0.065 + Vector3.UP * (0.42 + row * 0.46) + aside(k, turned), paint("2a2c2e"))
			1: # a window into a dark room, a hand on the glass
				add(flat(1.5, 1.5, 0.04, turned), face - way * 0.03 + Vector3.UP * 1.9, paint("16222c", 0.9))
				for k: float in [-0.78, 0, 0.78]:
					add(flat(0.08, 1.6, 0.07, turned), face - way * 0.02 + Vector3.UP * 1.9 + aside(k, turned), paint("2b3038"))
				for k in 4:
					add(flat(0.035, 0.16, 0.02, turned), face + way * 0.0 + Vector3.UP * (1.95 + 0.02 * (k % 3)) + aside(-0.4 + k * 0.05, turned), paint("6a0f0f"))
			2: # notices
				for k in 5:
					add(flat(some(0.2, 0.34), some(0.25, 0.4), 0.015, turned), face - way * (0.04 - k * 0.002) + Vector3.UP * some(1.3, 2.5) + aside(some(-0.7, 0.7), turned), paint(["c8c4b4", "b8a858", "a8b8c0"][k % 3]), Vector3(some(-0.2, 0.2), 0, 0) if turned else Vector3(0, 0, some(-0.2, 0.2)))
			3: # a strip light
				add(flat(1.4, 0.1, 0.12, turned), face + way * 0.02 + Vector3.UP * 3.1, lit("d8ecff", 2.2))
				shines(face + way * 0.5 + Vector3.UP * 3.0, "d8ecff", 1.2, 5.0)
			4: # a clock that has stopped, and a plant that has too
				add(flat(0.5, 0.5, 0.05, turned), face - way * 0.02 + Vector3.UP * 2.6, paint("d8d4c4"))
				add(flat(0.04, 0.2, 0.02, turned), face + way * 0.02 + Vector3.UP * 2.68, paint("151515"))
				add(flat(0.3, 0.4, 0.3, turned), face + way * 0.14 + Vector3.UP * 0.2 + aside(0.6, turned), paint("6e4c2c"))
				for k in 4:
					add(Vector3(0.05, 0.7, 0.05), face + way * 0.14 + Vector3.UP * 0.65 + aside(0.6, turned), paint("5a5230"), Vector3(some(-0.5, 0.5), 0, some(-0.5, 0.5)))
	faces(at, sides, each)


func wall_tile(at: Vector3, sides: Array) -> void:
	add(Vector3(1.94, H, 1.94), at + Vector3.UP * H / 2, built("a9b5b0", "tiled", 0.3))
	add(Vector3(2.0, 0.24, 2.0), at + Vector3.UP * 0.12, paint("3f5a54", 0.3))
	add(Vector3(2.0, 0.12, 2.0), at + Vector3.UP * 1.5, paint("3f6a60", 0.3))
	add(Vector3(2.0, 0.14, 2.0), at + Vector3.UP * (H - 0.07), paint("5f6b68"))
	var each := func(way: Vector3, face: Vector3, turned: bool) -> void:
		match rng.randi() % 5:
			0, 1: # cold drawers
				for row in 3:
					add(flat(1.5, 0.78, 0.08, turned), face + Vector3.UP * (0.68 + row * 0.9), paint("8b9599", 0.9))
					add(flat(0.36, 0.06, 0.06, turned), face + way * 0.07 + Vector3.UP * (0.68 + row * 0.9), paint("30363a", 0.8))
			2: # something was dragged along the wall
				for k in 5:
					add(flat(some(0.2, 0.5), 0.05, 0.012, turned), face - way * 0.012 + Vector3.UP * (1.2 + k * 0.06) + aside(-0.6 + k * 0.28, turned), paint("5a0b0b"))
				add(flat(0.2, 0.22, 0.012, turned), face - way * 0.012 + Vector3.UP * 1.3 + aside(-0.75, turned), paint("5a0b0b"))
			3:
				add(flat(1.2, 0.08, 0.1, turned), face + way * 0.02 + Vector3.UP * 3.2, lit("b8ffe6", 2.4))
				shines(face + way * 0.5 + Vector3.UP * 3.0, "b8ffe6", 1.2, 5.0)
			4: # sinks
				add(flat(0.8, 0.2, 0.24, turned), face + way * 0.08 + Vector3.UP * 0.95, paint("c8d0cc", 0.4))
				add(flat(0.06, 0.25, 0.14, turned), face + way * 0.05 + Vector3.UP * 1.17, paint("8b9599", 0.9))
				add(flat(0.7, 0.8, 0.03, turned), face - way * 0.01 + Vector3.UP * 2.0, paint("33474a", 1.0))
	faces(at, sides, each)


func wall_tank(at: Vector3, sides: Array) -> void:
	add(Vector3(1.8, H - 0.3, 1.8), at + Vector3.UP * H / 2, built("3d342d", "boiler", 0.4))
	for y: float in [0.2, 1.4, 2.6, 3.8]:
		add(Vector3(1.96, 0.16, 1.96), at + Vector3.UP * y, paint("6a4c2c", 0.6))
	var each := func(way: Vector3, face: Vector3, turned: bool) -> void:
		var first := rng.randi() % 3
		for k in rng.randi_range(1, 3): # pipes, each in a separate third of the wall: two pipes in one place flickered
			var x := (first + k) % 3 * 0.55 - 0.55 + rng.randi_range(-15, 15) * 0.01
			add(flat(0.16, H, 0.16, turned), face + aside(x, turned) + Vector3.UP * H / 2, paint(["8a5a2a", "5a5a5a", "5c4020"][k % 3], 0.7))
			for y: float in [0.8, 2.1, 3.3]:
				add(flat(0.22, 0.12, 0.22, turned), face + aside(x, turned) + Vector3.UP * y, paint("2c2622", 0.6))
		match rng.randi() % 4:
			0: # the fire
				add(flat(0.99, 0.8, 0.17, turned), face - way * 0.045 + Vector3.UP * 0.8, paint("1c1815", 0.5))
				for k in 4:
					add(flat(0.125, 0.5, 0.03, turned), face + way * 0.05 + Vector3.UP * 0.8 + aside(-0.33 + k * 0.22, turned), lit("ff7a20", 3.2))
			1: # a valve
				add(flat(0.07, 0.07, 0.24, turned), face + Vector3.UP * 1.5, paint("2c2622", 0.6)) # the axle
				add(flat(0.5, 0.09, 0.06, turned), face + way * 0.12 + Vector3.UP * 1.5, paint("a8781c"))
				add(flat(0.09, 0.5, 0.06, turned), face + way * 0.12 + Vector3.UP * 1.5, paint("a8781c"))
			2: # dials
				for k: float in [-0.355, 0.045]: # half a centimetre beside every pipe, or two sides flicker
					add(flat(0.3, 0.3, 0.15, turned), face - way * 0.035 + Vector3.UP * 2.0 + aside(k, turned), paint("2c2622", 0.6))
					add(flat(0.22, 0.22, 0.03, turned), face + way * 0.045 + Vector3.UP * 2.0 + aside(k, turned), lit("ffb060", 0.8))
	faces(at, sides, each)


# A picture of glass and lead (stained.gd), deep in a stone frame with a pointed arch.
func church_window(face: Vector3, way: Vector3, turned: bool, kind: int) -> void:
	const BLOCK := 1 / 32.0
	const FOOT := 1.0 # metres over the floor
	const OUT := 18.8 # blocks from the middle to the outside of the frame
	glows = true
	shines(face + way * 0.15 + Vector3.UP * 3.3, "ffffff", 34.0, 6.5, way * 0.8 + Vector3.DOWN, kind)
	var there := func(x: float, y: float, out: float) -> Vector3: return face + way * out + Vector3.UP * (FOOT + y * BLOCK) + aside(x * BLOCK, turned)
	add(flat(1.34, 0.1, 0.24, turned), there.call(0, -1.2, -0.03), paint("7a7269")) # a little over the wall below, or both tops flicker
	for side: float in [-1, 1]:
		add(flat((OUT - 16.1) * BLOCK, Stained.SPRINGS * BLOCK, 0.16, turned), there.call(side * (OUT + 16.1) / 2, Stained.SPRINGS / 2.0, -0.03), paint("6a635e"))
		for k in 7: # the arch, stone by stone, and the wall over the arch
			var low: float = Stained.SPRINGS + k * (Stained.TALL - Stained.SPRINGS) / 7.0
			var inner: float = Stained.half(low + 2.6) * 16 / 15 + 0.1 # the opening is a metre wide, and the frame stands back a little, or two faces lie in one plane and flicker
			var rim := minf(inner + 4.4, OUT)
			var high: float = (Stained.TALL - Stained.SPRINGS) / 7.0 * BLOCK
			add(flat((rim - inner) * BLOCK, high, 0.18, turned), there.call(side * (inner + rim) / 2, low + 1.857, -0.02), paint(["7a7269", "726a62"][k % 2]))
			if OUT - rim > 0.2:
				add(flat((OUT - rim) * BLOCK, high, 0.11, turned), there.call(side * (OUT + rim) / 2, low + 1.857, -0.055), paint("625b56"))
	add(flat(OUT * 2 * BLOCK, 0.12, 0.13, turned), there.call(0, Stained.TALL + 1.92, -0.045), paint("6a635e"))
	add(flat(0.2, 0.2, 0.22, turned), there.call(0, Stained.TALL + 0.5, -0.01), paint("7a7269"))

# The wall around a window that goes right through the wall, and the one pane in the middle: from the other side the picture is the other way round, as in a real church (the user, 2026-12-30).
func pierced(at: Vector3, s: Dictionary) -> void:
	const BLOCK := 1 / 30.0 # the opening is just a metre wide, four blocks of the wall (holes.gd)
	var turned: bool = s.out.x != 0
	var stone := built("554f4b", "ashlar")
	add(flat(1.8, 1.0, 1.8, turned), at + Vector3.UP * 0.5, stone)
	add(flat(1.8, H - 3.0, 1.8, turned), at + Vector3.UP * (3.0 + (H - 3.0) / 2), stone)
	for side: float in [-1, 1]:
		add(flat(0.9 - 15 * BLOCK, 2.0, 1.8, turned), at + Vector3.UP * 2.0 + aside(side * (0.9 + 15 * BLOCK) / 2, turned), stone)
		for k in 7: # the arch, all the way through
			var inner: float = Stained.half(Stained.SPRINGS + k * (Stained.TALL - Stained.SPRINGS) / 7.0 + 2.6)
			if inner < 14.8:
				var high: float = (Stained.TALL - Stained.SPRINGS) / 7.0 / 32.0
				add(flat((15 - inner) * BLOCK, high, 1.8, turned), at + Vector3.UP * (1.0 + Stained.SPRINGS / 32.0 + (k + 0.5) * high) + aside(side * (15 + inner) / 2 * BLOCK, turned), stone)
	var glass := Stained.paint(s.kind)
	if look:
		candles[["ffffff", Stained.GLOWS, s.kind]] = glass
	s.glass = [Transform3D(Basis(), at + Vector3.UP * 2.0), flat(1.0, 2.0, 0.04, turned), glass]

func wall_arch(at: Vector3, sides: Array) -> void:
	var saint: Variant = saints.get(Vector2i(on.x, on.z))
	if saint:
		pierced(at, saint)
	else:
		add(Vector3(1.8, H, 1.8), at + Vector3.UP * H / 2, built("554f4b", "ashlar"))
	add(Vector3(2.0, 0.5, 2.0), at + Vector3.UP * 0.25, paint("6a635e"))
	add(Vector3(2.0, 0.3, 2.0), at + Vector3.UP * (H - 0.15), paint("6a635e"))
	var each := func(way: Vector3, face: Vector3, turned: bool) -> void:
		for k: float in [-0.86, 0.86]: # buttresses
			add(flat(0.24, H - 0.6, 0.2, turned), face - way * 0.02 + Vector3.UP * (H / 2 + 0.1) + aside(k, turned), paint("6a635e"))
		if saint: # stained glass
			church_window(face, way, turned, saint.kind)
		elif rng.randf() < 0.6: # a saint without a head
			add(flat(0.5, 0.5, 0.3, turned), face + Vector3.UP * 0.75, paint("6a635e"))
			add(flat(0.36, 1.1, 0.24, turned), face + Vector3.UP * 1.55, paint("8a857c"))
			add(flat(0.5, 0.2, 0.2, turned), face + way * 0.06 + Vector3.UP * 1.75, paint("8a857c"))
		else:
			for k in 4:
				var tall := some(0.12, 0.3)
				add(Vector3(0.08, tall, 0.08), face + way * 0.06 + aside(-0.4 + k * 0.26, turned) + Vector3.UP * (0.5 + tall / 2), paint("d8cfb4"))
				add(Vector3(0.04, 0.08, 0.04), face + way * 0.06 + aside(-0.4 + k * 0.26, turned) + Vector3.UP * (0.55 + tall), lit("ffb040", 3))
			shines(face + way * 0.35 + Vector3.UP * 0.9, "ffa038", 1.6, 4.0)
	faces(at, sides, each)


func wall_neon(at: Vector3, sides: Array) -> void:
	add(Vector3(1.94, H, 1.94), at + Vector3.UP * H / 2, paint("17131f", 0.6))
	add(Vector3(2.0, 0.12, 2.0), at + Vector3.UP * 0.06, paint("3a3048", 0.8))
	add(Vector3(2.0, 0.12, 2.0), at + Vector3.UP * (H - 0.06), paint("3a3048", 0.8))
	var each := func(way: Vector3, face: Vector3, turned: bool) -> void:
		var color: String = ["ff2ad0", "2ae8ff", "ffd02a", "8a4aff"][rng.randi() % 4]
		var kind := rng.randi() % 5
		if kind in [0, 1, 4]:
			shines(face + way * 0.6 + Vector3.UP * 1.9, color, 2.0, 5.0)
		match kind:
			0:
				for k in 3:
					add(flat(1.8, 0.05, 0.05, turned), face + Vector3.UP * (0.8 + k * 0.9), lit(color, 2.6))
			1: # a crossed-out circle of tubes
				for k in 8:
					var way_round := TAU * k / 8
					var tube := Vector3(0, sin(way_round) * 0.6 + 2.1, 0) + aside(cos(way_round) * 0.6, turned)
					add(flat(0.48, 0.05, 0.05, turned), face + tube, lit(color, 2.8), Vector3(-(way_round + PI / 2), 0, 0) if turned else Vector3(0, 0, way_round + PI / 2))
			2: # speakers
				for y: float in [0.8, 2.0]:
					add(flat(1.2, 1.1, 0.12, turned), face - way * 0.02 + Vector3.UP * y, paint("0e0c12"))
					add(flat(0.7, 0.7, 0.04, turned), face + way * 0.05 + Vector3.UP * y, paint("3a3642", 0.6))
					add(flat(0.24, 0.24, 0.04, turned), face + way * 0.07 + Vector3.UP * y, lit(color, 1.2))
			3: # mirror tiles
				for row in 6:
					for k in 5:
						if rng.randf() < 0.8:
							add(flat(0.3, 0.5, 0.02, turned), face - way * 0.02 + Vector3.UP * (0.5 + row * 0.55) + aside(-0.68 + k * 0.34, turned), paint(["8a86a8", "5a5678", "a8a4c8"][rng.randi() % 3], 1.0))
			4:
				add(flat(0.06, H - 0.6, 0.05, turned), face + Vector3.UP * H / 2 + aside(-0.8, turned), lit(color, 2.6))
				add(flat(0.06, H - 0.6, 0.05, turned), face + Vector3.UP * H / 2 + aside(0.8, turned), lit("2ae8ff", 2.6))
	faces(at, sides, each)

# Scenery: one side is painted canvas, and the next side only the raw wood behind the canvas. Between the sets hangs black cloth.
func wall_flat(at: Vector3, sides: Array) -> void:
	add(Vector3(1.9, H, 1.9), at + Vector3.UP * H / 2, paint("17171b"))
	var scene := absi(floori(at.x / 8) + floori(at.z / 8)) % 3 # the same picture along a whole set
	var each := func(way: Vector3, face: Vector3, turned: bool) -> void:
		var cloth := hash(Vector2i(floori(at.x / 6), floori(at.z / 6))) % 4 == 0 # a whole wall is painted, raw or hung with cloth, never cell by cell
		match 2 if cloth else int((stage - face).dot(way) < 0):
			0: painted_set(face, way, turned, scene)
			1: # the back: boards, a frame, a brace, and a sandbag that holds the whole thing up
				for k in 4:
					add(flat(0.46, H - 0.5, 0.03, turned), face - way * 0.03 + Vector3.UP * (H - 0.5) / 2 + aside(-0.72 + k * 0.48, turned), paint(["8a6a42", "7d5f3a", "947348"][(k + rng.randi() % 2) % 3]))
				for x: float in [-0.93, 0.0, 0.93]:
					add(flat(0.08, H - 0.45, 0.06, turned), face + Vector3.UP * (H - 0.45) / 2 + aside(x, turned), paint("a88654"))
				for y: float in [0.1, 1.8, 3.5]:
					add(flat(1.9, 0.09, 0.05, turned), face + way * 0.005 + Vector3.UP * y, paint("a88654"))
				add(flat(0.07, 2.4, 0.05, turned), face + way * 0.03 + Vector3.UP * 0.95 + aside(0.46, turned), paint("9a7a4a"), Vector3(0.52, 0, 0) if turned else Vector3(0, 0, 0.52))
				add(flat(0.5, 0.2, 0.2, turned), face + way * 0.1 + Vector3.UP * 0.1 + aside(some(-0.5, 0.5), turned), paint("3a3a34"))
			_: # black cloth in folds, and here and there a socket
				for k in 7:
					add(flat(0.25, H - 0.16, 0.05 + 0.03 * (k % 2), turned), face + Vector3.UP * (H / 2) + aside(-0.84 + k * 0.28, turned), paint(["1b1b21", "141418"][k % 2]))
				if rng.randf() < 0.35:
					var socket := aside(some(-0.5, 0.5), turned)
					add(flat(0.3, 0.42, 0.12, turned), face + way * 0.05 + Vector3.UP * 1.3 + socket, paint("6a6d74", 0.6))
					add(flat(0.05, 0.05, 0.05, turned), face + way * 0.11 + Vector3.UP * 1.42 + socket, lit("ff3a2a", 2.5))
	faces(at, sides, each)

# What is painted on the canvas: a morning over hills, a street with one lit window, or the sea. All flat, and all a lie.
func painted_set(face: Vector3, way: Vector3, turned: bool, scene: int) -> void:
	var band := func(low: float, high: float, color: String, out := 0.0) -> void: add(flat(1.98, high - low, 0.03, turned), face - way * (0.02 - out) + Vector3.UP * (low + high) / 2, coated(color))
	match scene:
		0:
			for k in 5:
				band.call(1.2 + k * 0.56, 1.76 + k * 0.56, ["f2c79a", "eab48e", "c99aa0", "9a92b4", "7d8cb8"][k])
			band.call(0.0, 1.0, "5a7a4a", 0.004)
			for k in 4:
				add(flat(0.5, some(0.3, 0.7), 0.03, turned), face - way * 0.012 + Vector3.UP * 1.1 + aside(-0.72 + k * 0.48, turned), coated(["6c8c56", "4e6e46"][k % 2]))
			if rng.randf() < 0.4:
				add(flat(0.6, 0.6, 0.03, turned), face - way * 0.006 + Vector3.UP * 2.3 + aside(some(-0.5, 0.5), turned), coated("ffe9a8"))
		1:
			band.call(0.0, H, "7a4436")
			for row in 9: # the joints between the painted bricks
				band.call(0.36 + row * 0.42, 0.4 + row * 0.42, "5c332a", 0.004)
			add(flat(0.9, 1.2, 0.03, turned), face - way * 0.004 + Vector3.UP * 2.1, coated("d8cfb8"))
			add(flat(0.74, 1.04, 0.03, turned), face + way * 0.002 + Vector3.UP * 2.1, coated(["ffd878", "2c3446"][rng.randi() % 2]))
			for side: Vector3 in [aside(1, turned), Vector3.UP]:
				add(flat(0.05, 1.04, 0.03, turned) if side.y == 0 else flat(0.74, 0.05, 0.03, turned), face + way * 0.008 + Vector3.UP * 2.1, coated("d8cfb8"))
		_:
			for k in 6:
				band.call(k * 0.67, k * 0.67 + 0.67, ["2a5a78", "347090", "4a8ca4", "f0b078", "e88a6a", "a86a8a"][k])
			for k in 3:
				add(flat(some(0.4, 0.8), 0.05, 0.03, turned), face - way * 0.008 + Vector3.UP * some(0.3, 1.8) + aside(some(-0.5, 0.5), turned), coated("cfe4e6"))
	for x: float in [-0.97, 0.97]: # and the canvas has come off the frame at the edge
		add(flat(0.05, H, 0.05, turned), face + Vector3.UP * H / 2 + aside(x, turned), paint("8a6a42"))

func wall_bowels(at: Vector3, sides: Array) -> void:
	Bowels.wall(self, at, sides)

# --- Crates: 2 m wide, 1.2 m high ---

func crate_organ(at: Vector3) -> void:
	Bowels.organ(self, at)

func crate_coffin(at: Vector3) -> void:
	add(Vector3(2, 0.5, 2), at + Vector3.UP * 0.25, paint("4d5049"))
	add(Vector3(1.8, 0.1, 1.8), at + Vector3.UP * 0.55, paint("666a60"))
	for k: float in [-0.48, 0.48]:
		add(Vector3(0.82, 0.5, 1.7), at + Vector3(k, 0.85, 0), paint("6e502e"))
		add(Vector3(0.88, 0.1, 1.76), at + Vector3(k, 1.14, 0), paint("7a5c36"), Vector3(0, some(-0.05, 0.05), 0))
		add(Vector3(0.08, 0.03, 0.7), at + Vector3(k, 1.2, 0.1), paint("a88642", 0.8))
		add(Vector3(0.36, 0.03, 0.08), at + Vector3(k, 1.2, -0.05), paint("a88642", 0.8))

func crate_pallet(at: Vector3) -> void:
	for z: float in [-0.8, 0, 0.8]:
		add(Vector3(1.86, 0.11, 0.14), at + Vector3(0, 0.055, z), paint("5a4024"))
	for k in 5:
		add(Vector3(0.3, 0.1, 1.9), at + Vector3(-0.8 + k * 0.4, 0.15, 0), paint("6a4c2c"))
	for row in 3:
		for k in 3:
			add(Vector3(some(1.75, 1.9), 0.3, 0.56), at + Vector3(0, 0.36 + row * 0.32, -0.62 + k * 0.62), paint(["9a968a", "8a8678"][(row + k) % 2]), Vector3(0, some(-0.03, 0.03), 0))
	for k: float in [-0.5, 0.5]:
		add(Vector3(0.06, 1.04, 1.94), at + Vector3(k, 0.68, 0), paint("d8a81c"))

# Three layers of steel beams, tied down with straps.
func crate_girders(at: Vector3) -> void:
	for row in 3:
		for k in 2 + row % 2:
			var by := (k - (1 + row % 2) / 2.0) * 0.66
			var up := 0.2 + row * 0.39
			var rust: String = ["8a5628", "7a4a24", "a0642a", "6a4a2c"][rng.randi() % 4]
			for y: float in [-0.16, 0.16]:
				add(Vector3(1.98, 0.055, 0.42), at + Vector3(some(-0.01, 0.01), up + y, by), paint(rust, 0.35))
			add(Vector3(1.98, 0.3, 0.07), at + Vector3(0, up, by), paint(rust, 0.35))
	for x: float in [-0.6, 0.6]:
		add(Vector3(0.09, 1.2, 2.0), at + Vector3(x, 0.6, 0), paint("d8a81c"))
		add(Vector3(0.16, 0.08, 2.04), at + Vector3(x, 1.18, 0), paint("26282c"))

func crate_planter(at: Vector3) -> void:
	add(Vector3(2, 0.7, 2), at + Vector3.UP * 0.35, paint("7a7c70"))
	add(Vector3(1.7, 0.1, 1.7), at + Vector3.UP * 0.7, paint("2c1f14"))
	for k in 12: # leaves stand in the earth, and a flower on a leaf
		var big := some(0.25, 0.5)
		var there := at + Vector3(some(-0.65, 0.65), 0.75 + big * some(0.3, 0.48), some(-0.65, 0.65))
		add(Vector3.ONE * big, there, paint(["2b4a26", "35592c", "56562a"][k % 3]), Vector3(some(-1, 1), some(-1, 1), 0))
		if k < 5:
			add(Vector3.ONE * 0.14, there + Vector3.UP * (big / 2 + 0.05), paint(["8a1424", "c8b040", "b8b0c0"][k % 3]), Vector3(0.5, 0.5, 0))

func crate_desk(at: Vector3) -> void:
	add(Vector3(2, 0.09, 2), at + Vector3.UP * 0.78, paint("7a6248"))
	add(Vector3(1.9, 0.74, 1.8), at + Vector3.UP * 0.37, paint("3b414b"))
	for k: float in [-0.5, 0.5]:
		var turn := Vector3(0, some(-0.4, 0.4) + (PI if k > 0 else 0.0), 0)
		add(Vector3(0.7, 0.42, 0.06), at + Vector3(k, 1.05, 0), paint("16181c"), turn)
		add(Vector3(0.62, 0.34, 0.07), at + Vector3(k, 1.05, 0), lit("3a78b8", 1.2) if rng.randf() < 0.4 else paint("0c1216", 0.9), turn)
		add(Vector3(0.5, 0.04, 0.2), at + Vector3(k, 0.85, 0.5 * signf(k)), paint("b0aea4"))
	for k in 6:
		add(Vector3(0.3, 0.015, 0.4), at + Vector3(some(-0.8, 0.8), 0.835 + k * 0.004, some(-0.8, 0.8)), paint("c8c4b4"), Vector3(0, some(0, 3), 0))

func crate_gurney(at: Vector3) -> void:
	for x: float in [-0.55, 0.55]:
		add(Vector3(0.84, 0.08, 1.9), at + Vector3(x, 0.72, 0), paint("9aa4a8", 0.9))
		for z: float in [-0.8, 0.8]:
			for k: float in [-0.34, 0.34]:
				add(Vector3(0.05, 0.68, 0.05), at + Vector3(x + k, 0.35, z), paint("6f787c", 0.9))
		add(Vector3(0.78, 0.12, 1.84), at + Vector3(x, 0.82, 0), paint("b8beb8"))
		if rng.randf() < 0.75: # a body under a sheet
			add(Vector3(0.52, 0.22, 1.2), at + Vector3(x, 0.98, 0.2), paint("ccd2cc"))
			add(Vector3(0.3, 0.26, 0.32), at + Vector3(x, 1.0, -0.62), paint("ccd2cc"))
			add(Vector3(0.36, 0.02, 0.4), at + Vector3(x, 1.1, some(-0.2, 0.3)), paint("6a0f0f"))

func crate_vent(at: Vector3) -> void:
	add(Vector3(1.9, 1.05, 1.9), at + Vector3.UP * 0.55, paint("6a6660", 0.6))
	add(Vector3(2.0, 0.1, 2.0), at + Vector3.UP * 1.12, paint("4a4640", 0.6))
	add(Vector3(1.4, 0.04, 1.4), at + Vector3.UP * 1.17, paint("141210"))
	for k in 4:
		add(Vector3(1.3, 0.03, 0.2), at + Vector3.UP * 1.19, paint("8a8680", 0.7), Vector3(0, PI * k / 4, 0))
	for z: float in [-0.96, 0.96]:
		for k in 5:
			add(Vector3(1.5, 0.06, 0.05), at + Vector3(0, 0.3 + k * 0.15, z), paint("2a2622"))

func crate_pew(at: Vector3) -> void:
	for z: float in [-0.6, 0.4]:
		add(Vector3(2, 0.1, 0.55), at + Vector3(0, 0.5, z), paint("66492a"))
		add(Vector3(2, 0.75, 0.1), at + Vector3(0, 0.82, z + 0.3), paint("735434"))
		for x: float in [-0.947, 0.947]: # not exactly at the edge of the cell, where candles stand
			add(Vector3(0.1, 1.15, 0.7), at + Vector3(x, 0.58, z + 0.05), paint("3c2412"))
	for k in 3:
		add(Vector3(0.2, 0.06, 0.28), at + Vector3(some(-0.7, 0.7), 0.58, [-0.6, 0.4][k % 2]), paint(["6a1a1a", "1a2a4a"][k % 2]), Vector3(0, some(-1, 1), 0))

# Flight cases, black with edges of steel, and what went on the road in there.
func crate_case(at: Vector3) -> void:
	for x: float in [-0.5, 0.5]:
		var high := 1.12 if x < 0 else some(0.7, 1.1)
		var mid := at + Vector3(x, 0.08 + high / 2, 0)
		add(Vector3(0.9, high, 1.86), mid, paint(["1c1d22", "23242b"][int(x > 0)], 0.3))
		for side: float in [-1, 1]:
			for y: float in [-1, 1]:
				add(Vector3(0.05, 0.05, 1.9), mid + Vector3(side * 0.44, y * (high / 2 - 0.02), 0), paint("a4a8ae", 0.9))
				add(Vector3(0.94, 0.05, 0.05), mid + Vector3(0, y * (high / 2 - 0.02), side * 0.92), paint("a4a8ae", 0.9))
			add(Vector3(0.94, 0.03, 0.03), mid + Vector3(0, high * 0.22, side * 0.93), paint("8a8e94", 0.9))
			for k: float in [-0.25, 0.25]:
				add(Vector3(0.12, 0.16, 0.04), mid + Vector3(k, high * 0.22, side * 0.94), paint("c4c8cc", 0.9))
			add(Vector3(0.4, 0.09, 0.02), mid + Vector3(some(-0.12, 0.12), -high * 0.12, side * 0.935), paint(["d8b83a", "c8403a", "d8d4c4"][rng.randi() % 3]), Vector3(0, 0, some(-0.08, 0.08)))
			for k: float in [-0.7, 0.7]:
				add(Vector3(0.1, 0.09, 0.1), at + Vector3(x + side * 0.32, 0.045, k), paint("0e0e10"))

func crate_slot(at: Vector3) -> void:
	add(Vector3(2, 0.4, 2), at + Vector3.UP * 0.2, paint("2a2036"))
	for x: float in [-0.5, 0.5]:
		for side: float in [-1, 1]:
			var color: String = ["ff2ad0", "2ae8ff", "ffd02a"][rng.randi() % 3]
			add(Vector3(0.86, 0.8, 0.84), at + Vector3(x, 0.8, side * 0.48), paint("5a1a3a", 0.6))
			add(Vector3(0.66, 0.26, 0.06), at + Vector3(x, 0.92, side * 0.9), lit("f4ecd0", 1.2))
			for k in 3:
				add(Vector3(0.12, 0.14, 0.03), at + Vector3(x - 0.2 + k * 0.2, 0.92, side * 0.935), paint(["b01818", "d8a81c", "186a28"][rng.randi() % 3]))
			add(Vector3(0.88, 0.05, 0.05), at + Vector3(x, 1.18, side * 0.9), lit(color, 2.6))

# --- Clutter on open floor, all flat or thin ---

func clutter(at: Vector3) -> void:
	var spot := at + Vector3(some(-0.7, 0.7), 0, some(-0.7, 0.7))
	var turn := Vector3(0, some(0, TAU), 0)
	match look.wall:
		"bowels":
			Bowels.clutter(self, at)
		"crypt": # mostly bare. No grass: sticks on concrete looked silly
			match rng.randi() % 6:
				0:
					skull(spot, Vector3(some(-0.25, 0.1), turn.y, some(-0.45, 0.45)))
				1, 2:
					for k in 7: # leaves
						add(Vector3(some(0.06, 0.12), 0.015, some(0.06, 0.12)), spot + Vector3(some(-0.6, 0.6), 0.012 + k * 0.001, some(-0.6, 0.6)), paint(["72502a", "7a5a20"][k % 2]), Vector3(0, some(0, 3), 0))
		"container":
			if look.shell == "crane": # what lies about there slides (crane.gd)
				pass
			elif rng.randf() < 0.4: # a cone
				add(Vector3(0.34, 0.04, 0.34), spot + Vector3.UP * 0.02, paint("c8501a"), turn)
				add(Vector3(0.2, 0.3, 0.2), spot + Vector3.UP * 0.18, paint("c8501a"), turn)
				add(Vector3(0.15, 0.08, 0.15), spot + Vector3.UP * 0.36, paint("d8d4c4"), turn)
			else:
				for k in 4:
					add(Vector3(0.14, 0.04, some(0.8, 1.5)), spot + Vector3(some(-0.07, 0.07), 0.02 + k * 0.03, 0), paint("7a5a34"), Vector3(0, some(-0.5, 0.5) + turn.y, 0))
		"hedge":
			for k in 8:
				add(Vector3(0.09, 0.015, 0.09), spot + Vector3(some(-0.7, 0.7), 0.012 + k * 0.001, some(-0.7, 0.7)), paint(["8a1424", "4a5a2a", "b8b0a0"][k % 3]), Vector3(0, some(0, 3), 0))
		"office":
			for k in 7:
				add(Vector3(0.21, 0.01, 0.3), spot + Vector3(some(-0.7, 0.7), 0.012 + k * 0.003, some(-0.7, 0.7)), paint("c8c4b4"), Vector3(0, some(0, 3), 0))
		"tile":
			add(Vector3(0.34, 0.015, 0.34), at + Vector3.UP * 0.01, paint("20282a", 0.9))
			for k in 4:
				add(Vector3(0.02, 0.02, 0.3), at + Vector3(-0.12 + k * 0.08, 0.02, 0), paint("8b9599", 0.9))
			for k in 4:
				add(Vector3(some(0.1, 0.3), 0.012, some(0.1, 0.3)), spot + Vector3(k * 0.2, 0.014, k * 0.13), paint("5a0b0b", 0.6), Vector3(0, some(0, 3), 0))
		"tank":
			add(Vector3(1.5, 0.02, 1.5), at + Vector3.UP * 0.012, paint("1a1613", 0.4))
			for k in 6:
				add(Vector3(1.5, 0.03, 0.06), at + Vector3(0, 0.022, -0.65 + k * 0.26), paint("6a5a4a", 0.7))
			if rng.randf() < 0.5:
				add(Vector3(1.2, 0.012, 1.2), at + Vector3.UP * 0.02, lit("ff7a18", 0.9))
				grates.append(at)
				shines(at + Vector3.UP * 0.5, "ff6a10", 3.0, 4.6)
		"flat": # a cross of tape that says where to stand, cables, or the cards that said what to say
			match rng.randi() % 3:
				0:
					for a: float in [0.78, -0.78]:
						add(Vector3(0.5, 0.012, 0.06), spot + Vector3.UP * (0.012 + a * 0.002), paint("e0dccc"), Vector3(0, a, 0))
				1:
					for k in 9:
						add(Vector3(0.05, 0.035, 0.44), spot + Vector3(cos(k * 0.8) * (0.3 + k * 0.03), 0.02 + k * 0.004, sin(k * 0.8) * (0.3 + k * 0.03)), paint("0d0d10"), Vector3(0, -k * 0.8, 0))
				2:
					for k in 4:
						add(Vector3(0.42, 0.012, 0.3), spot + Vector3(some(-0.5, 0.5), 0.012 + k * 0.004, some(-0.5, 0.5)), paint("d8d2be"), Vector3(0, some(0, 3), 0))
		"arch":
			add(Vector3(1.5, 0.014, 2.0), at + Vector3.UP * 0.01, paint("3a1650"))
			for x: float in [-0.68, 0.68]:
				add(Vector3(0.06, 0.018, 2.0), at + Vector3(x, 0.012, 0), paint("a88642", 0.6))
		"neon": # dance floor
			for i in 2:
				for j in 2:
					var color: String = ["b01a90", "1a90b0", "5a2ab0", "b0901a"][rng.randi() % 4]
					add(Vector3(0.94, 0.02, 0.94), at + Vector3(i - 0.5, 0.012, j - 0.5), lit(color, 0.8))
					shines(at + Vector3(i - 0.5, 0.4, j - 0.5), color, 1.6, 4.0)

func skull(at: Vector3, turn: Vector3) -> void:
	var way := Basis.from_euler(turn)
	for b: Array in [[Vector3(0.2, 0.15, 0.22), Vector3(0, 0.16, 0.02), "a89a78"], [Vector3(0.16, 0.08, 0.17), Vector3(0, 0.08, -0.015), "9a8c6a"], [Vector3(0.12, 0.05, 0.13), Vector3(0, 0.025, -0.02), "8a7c5c"],
			[Vector3(0.058, 0.055, 0.02), Vector3(-0.05, 0.125, -0.092), "0e0a08"], [Vector3(0.058, 0.055, 0.02), Vector3(0.05, 0.125, -0.092), "0e0a08"], [Vector3(0.026, 0.035, 0.02), Vector3(0, 0.078, -0.094), "0e0a08"],
			[Vector3(0.1, 0.012, 0.02), Vector3(0, 0.049, -0.092), "0e0a08"]]: # sockets, nose and between the teeth
		add(b[0], at + way * b[1], paint(b[2]), turn)

# Something to see from anywhere on the floor, on a free cell against the edge.
func landmark(at: Vector3) -> void:
	match look.wall:
		"bowels":
			Bowels.tusk(self, at)
		"crypt": # a dead tree
			add(Vector3(0.3, 2.6, 0.3), at + Vector3.UP * 1.3, paint("2a2018"), Vector3(0.06, 0, 0.05))
			for k in 9: # each branch begins in the trunk
				var long := some(0.8, 1.7)
				var turn := Vector3(some(-0.9, 0.9), some(0, 3), some(-0.9, 0.9))
				add(Vector3(0.1, long, 0.1), at + Vector3.UP * 1.3 + Basis.from_euler(Vector3(0.06, 0, 0.05)) * Vector3.UP * some(0.1, 1.25) + Basis.from_euler(turn) * Vector3.UP * (long / 2 - 0.05), paint("2a2018"), turn)
		"container": # a floodlight
			add(Vector3(0.1, 3.8, 0.1), at + Vector3.UP * 1.9, paint("9a9a90", 0.8))
			for k: float in [-0.35, 0.35]:
				add(Vector3(0.6, 0.45, 0.2), at + Vector3(k, 3.9, 0), paint("26282c"), Vector3(0.4, 0, 0))
				add(Vector3(0.5, 0.35, 0.22), at + Vector3(k, 3.88, 0.02), lit("fff4d8", 3.5), Vector3(0.4, 0, 0))
			shines(at + Vector3(0, 3.7, 0.5), "fff4d8", 3.0, 9.0)
		"hedge": # an urn on a pillar
			add(Vector3(0.6, 1.4, 0.6), at + Vector3.UP * 0.7, paint("8a8a7e"))
			add(Vector3(0.7, 0.58, 0.7), at + Vector3.UP * 1.67, paint("9a9a8e"))
			for k in 7:
				var big := some(0.25, 0.4)
				add(Vector3.ONE * big, at + Vector3(some(-0.3, 0.3), 1.96 + big * some(0.1, 0.45), some(-0.3, 0.3)), paint("35592c"), Vector3(some(-1, 1), some(-1, 1), 0))
		"office": # a water cooler
			add(Vector3(0.4, 1.0, 0.4), at + Vector3.UP * 0.5, paint("b8b8b0"))
			add(Vector3(0.32, 0.5, 0.32), at + Vector3.UP * 1.25, lit("4a90b8", 0.8))
		"tile": # a drip
			add(Vector3(0.04, 2.0, 0.04), at + Vector3.UP * 1.0, paint("9aa4a8", 0.9))
			add(Vector3(0.5, 0.04, 0.04), at + Vector3.UP * 2.0, paint("9aa4a8", 0.9))
			add(Vector3(0.18, 0.32, 0.08), at + Vector3(0.2, 1.8, 0), lit("a01818", 0.7))
		"tank": # a chimney
			add(Vector3(0.7, 4.6, 0.7), at + Vector3.UP * 2.3, paint("4a3a30", 0.4))
			for k in 4:
				add(Vector3(0.8, 0.12, 0.8), at + Vector3.UP * (0.6 + k * 1.2), paint("6a4228", 0.6))
			add(Vector3(0.5, 0.12, 0.5), at + Vector3.UP * 4.62, lit("ff5a18", 3))
			shines(at + Vector3.UP * 5.2, "ff5a18", 2.0, 6.0)
		"arch": # a candle stand
			add(Vector3(0.1, 1.5, 0.1), at + Vector3.UP * 0.75, paint("a88642", 0.8))
			add(Vector3(0.9, 0.07, 0.1), at + Vector3.UP * 1.5, paint("a88642", 0.8))
			for k in 5:
				add(Vector3(0.06, 0.24, 0.06), at + Vector3(-0.4 + k * 0.2, 1.65, 0), paint("d8cfb4"))
				add(Vector3(0.035, 0.08, 0.035), at + Vector3(-0.4 + k * 0.2, 1.82, 0), lit("ffb040", 3.2))
			shines(at + Vector3.UP * 2.1, "ffa038", 2.0, 5.0)
		"flat": # a lamp on a tripod that nobody has turned off
			for k in 3:
				add(Vector3(0.05, 1.5, 0.05), at + Vector3(cos(TAU * k / 3) * 0.3, 0.7, sin(TAU * k / 3) * 0.3), paint("2a2b30", 0.8), Vector3(sin(TAU * k / 3) * -0.42, 0, cos(TAU * k / 3) * 0.42))
			add(Vector3(0.06, 1.2, 0.06), at + Vector3.UP * 1.9, paint("3a3c42", 0.8))
			add(Vector3(0.5, 0.42, 0.36), at + Vector3.UP * 2.6, paint("17171b", 0.5))
			add(Vector3(0.4, 0.32, 0.4), at + Vector3.UP * 2.6, lit("fff0d0", 3.2))
			shines(at + Vector3.UP * 2.6, "ffe8c0", 2.4, 7.0)
		"neon": # a palm made of tubes
			add(Vector3(0.09, 2.72, 0.09), at + Vector3.UP * 1.36, lit("ffd02a", 2.4), Vector3(0, 0, 0.08))
			shines(at + Vector3.UP * 2.0, "2affa0", 2.0, 5.0)
			for k in 6:
				add(Vector3(0.9, 0.06, 0.06), at + Vector3(-0.1 + cos(TAU * k / 6) * 0.4, 2.5, sin(TAU * k / 6) * 0.4), lit("2affa0", 2.6), Vector3(0, -TAU * k / 6, -0.4))
