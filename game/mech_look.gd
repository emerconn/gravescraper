extends RefCounted
# What the iron coffin (mech.gd) is made of, inside and out. Like the zombies and the player's legs the coffin is painted block by block, in chunks:
# each has a size, a place, and a painter that gives the colour of a block or null for none. A part is a few chunks in one mesh.
# The front is -z. The whole coffin is worked out on other threads while the game loads.

const Arena := preload("res://game/arena.gd")
const Gore := preload("res://game/gore.gd")
const BLOCK := 0.07 # metres, outside
const FINE := 0.028 # and inside, right before your eyes
const RIM := 0.0105 # around the glass
const IRON := Color("41474a")
const DARK := Color("1f2326")
const RUST := Color("6e3f25")
const OXIDE := Color("84402a") # what girders are painted with
const STEEL := Color("727a7a")
const BRASS := Color("b98f3a")
const VELVET := Color("4c0f18")
const STONE := Color("686c64")
const BONE := Color("d9cfae")
const HAZARD := Color("c99a22")
const AMBER := Color("ffb040")
const OUTSIDE := ["hull", "lid", "thigh", "shin", "foot", "upper", "gun", "barrels", "ram", "fist", "jaw_up", "jaw_low", "eye"]
const INSIDE := ["frame", "rim", "dash", "gauge", "needle", "charm", "links", "candle", "flame", "lever", "shutter"]
const LETTERS := ["###.#.###", "#.#.#.#.#", "##..#.###", "#.#.#.#..", "#.#.#.#.."] # on the lid, from the top
const SKULL := [" ##### ", "#######", "#######", "#oo#oo#", "#oo#oo#", " ##o## ", " #o#o# "] # o: a hole

static var made := {}

static func part(name: String) -> MeshInstance3D:
	if made.is_empty():
		make()
	var m := MeshInstance3D.new()
	m.name = name
	m.mesh = made[name]
	if name in ["eye", "flame", "needle"]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		m.material_override = Arena.coat
	return m

static func make() -> void:
	var all := chunks()
	for name: String in all:
		var mesh := ArrayMesh.new()
		made[name] = mesh
		Gore.later(weld.bind(all[name], hash(name)), func(arrays: Array) -> void: mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays))
	var glows := {
		eye = [[Vector3(0.72, 0.2, 0.05), AMBER, 3.0, Vector3(0, 1.2, -0.4)], [Vector3(0.13, 0.13, 0.06), Color("fff0d0"), 5.0, Vector3(0.5, 1.5, -0.42)], [Vector3(0.13, 0.13, 0.06), Color("fff0d0"), 5.0, Vector3(-0.5, 1.5, -0.42)]],
		flame = [[Vector3(0.012, 0.026, 0.012), Color("ffb648"), 5.0, Vector3(0, 0.012, 0)], [Vector3(0.007, 0.016, 0.007), Color("fff2c0"), 7.0, Vector3(0, 0.024, 0)]],
		needle = [[Vector3(0.006, 0.05, 0.004), Color("ff3a1c"), 1.6, Vector3(0, 0.02, 0)]]}
	for name: String in glows:
		var root := Node3D.new()
		for g: Array in glows[name]:
			root.add_child(Arena.mesh_box(g[0], Arena.glow(g[1], g[2]), g[3]))
		made[name] = Arena.merge(root).mesh
		root.free()

# --- Painters ---

static func noise(x: float, y: float, z: float) -> float:
	return fposmod(sin(x * 12.9898 + y * 78.233 + z * 37.719) * 43758.5453, 1.0)

# Colour, with rust in patches, and worn bright at the edges.
static func worn(color: Color, c: Vector3i, d: Vector3i, much := 0.3) -> Color:
	var patch := noise(floorf(c.x / 3.0), floorf(c.y / 3.0), floorf(c.z / 3.0)) * 0.6 + noise(c.x, c.y, c.z) * 0.4
	var edge := int(c.x == 0 or c.x == d.x - 1) + int(c.y == 0 or c.y == d.y - 1) + int(c.z == 0 or c.z == d.z - 1)
	if edge > 1 and patch > 0.45:
		return color.lerp(STEEL, 0.45)
	return color.lerp(RUST, 0.75) if patch > 1 - much else color

static func paint(color: Color, rusty := 0.3) -> Callable:
	return func(c: Vector3i, d: Vector3i) -> Variant: return worn(color, c, d, rusty)

# Black and yellow, for enemies that get in the coffin's way.
static func stripes(c: Vector3i, d: Vector3i) -> Variant:
	return worn(HAZARD if posmod(c.y + c.x + c.z, 6) < 3 else DARK, c, d, 0.15)

# Rounded along z.
static func pipe(color: Color) -> Callable:
	return func(c: Vector3i, d: Vector3i) -> Variant:
		return null if d.x > 2 and (c.x == 0 or c.x == d.x - 1) and (c.y == 0 or c.y == d.y - 1) else worn(color, c, d, 0.12)

# How wide a coffin is at this share of the coffin's height, from the middle: narrow at the feet, widest at the shoulders.
static func half_width(up: float) -> float:
	return lerpf(0.52, 1.0, up / 0.7) if up < 0.7 else lerpf(1.0, 0.6, (up - 0.7) / 0.3)

static func quilt(x: int, y: int) -> Color:
	var a := posmod(x + y, 6)
	var b := posmod(x - y, 6)
	return BRASS * 0.7 if a == 0 and b == 0 else VELVET * 0.5 if a == 0 or b == 0 else VELVET * (0.85 + 0.12 * absi(a - 3))

# The box you stand in, hollow and open at the front, lined with velvet.
static func paint_hull(c: Vector3i, d: Vector3i) -> Variant:
	var wide := half_width(float(c.y) / (d.y - 1)) * d.x / 2.0
	var off := absf(c.x - (d.x - 1) / 2.0)
	if off > wide:
		return null
	if off < wide - 2 and c.y > 1 and c.y < d.y - 2 and c.z < d.z - 2:
		return null
	if off < wide - 1 and c.y > 0 and c.y < d.y - 1 and c.z < d.z - 1 and c.z > 0:
		return quilt(c.x + c.z, c.y)
	if c.y in [5, 18, 23]: # straps, riveted on
		return BRASS if (c.x + c.z) % 3 == 0 else DARK
	if c.z == 0 and c.y % 3 == 1 and off > wide - 1:
		return STEEL * 0.8
	return worn(IRON, c, d, 0.36)

# The coffin's front: plate, with a slit to look out of, letters cut into the plate and a cross on top.
static func paint_lid(c: Vector3i, d: Vector3i) -> Variant:
	var mid := (d.x - 1) / 2
	var off := absi(c.x - mid)
	var wide := half_width(float(c.y) / (d.y - 1)) * d.x / 2.0
	if off > wide or c.y in [19, 20, 21] and off < 6:
		return null
	if c.z == 2:
		return quilt(c.x, c.y)
	var rim := off > wide - 1 or c.y == 0 or c.y == d.y - 1
	if c.z == 1:
		var line := 17 - c.y
		if line >= 0 and line < 5 and off < 5 and LETTERS[line][mid - c.x + 4] == "#":
			return Color("0c0d0e")
		if c.y in [18, 22] and off < 7:
			return BRASS
		return STEEL if rim and c.y % 3 == 1 else worn(IRON * 1.12, c, d, 0.24)
	# On top of the lid.
	if rim:
		return worn(DARK, c, d, 0.2)
	if off < 2 and c.y > 0 and c.y < 12 or off < 5 and c.y in [7, 8]:
		return BRASS * (0.8 if off == 1 and c.y not in [7, 8] else 1.0)
	return null

static func paint_grave(side: int) -> Callable: # a headstone on each shoulder
	return func(c: Vector3i, d: Vector3i) -> Variant:
		var end := mini(c.z, d.z - 1 - c.z)
		if c.y > d.y - 3 and end < c.y - d.y + 3:
			return null
		var out := c.x == (d.x - 1 if side > 0 else 0)
		if out and (c.z == d.z / 2 and c.y > 1 and c.y < d.y - 1 or c.y == d.y - 4 and end > 0):
			return Color("23251f")
		var moss := noise(floorf(c.z / 2.0), floorf(c.y / 2.0), side) > 0.72 or c.y < 2
		return Color("4a5a34") if moss and noise(c.x, c.y, c.z) > 0.3 else STONE

# The plate your view goes through: a coffin again. The layer nearest to you, the last one, is soft.
static func paint_frame(c: Vector3i, d: Vector3i) -> Variant:
	var x := absf(c.x - (d.x - 1) / 2.0) * FINE
	var y := (c.y - (d.y - 1) / 2.0) * FINE
	var more: float = [0.0, 0.0, 0.034, 0.068][c.z]
	var wide := (lerpf(0.47, 0.645, (y + 0.3) / 0.42) if y < 0.12 else lerpf(0.645, 0.48, (y - 0.12) / 0.19)) + more
	if x < wide and y > -0.3 - more and y < 0.305 + more:
		return null
	if c.z > 1:
		return quilt(c.x, c.y)
	var lip := x < wide + FINE * 1.5 and y > -0.3 - FINE * 1.5 and y < 0.305 + FINE * 1.5
	return BRASS if lip and (c.x + c.y) % 5 == 0 else DARK * 1.5 if lip else worn(IRON, c, d, 0.35)

# The steel that holds the glass, screwed onto that: a ring of blocks half as big, with bolts all around.
static func paint_rim(c: Vector3i, d: Vector3i) -> Variant:
	var x := absf(c.x - (d.x - 1) / 2.0) * RIM
	var y := (c.y - (d.y - 1) / 2.0) * RIM + 0.0025
	var wide := lerpf(0.47, 0.645, (y + 0.3) / 0.42) if y < 0.12 else lerpf(0.645, 0.48, (y - 0.12) / 0.19)
	var out := maxf(maxf(x - wide, -0.3 - y), y - 0.305) # how far from the opening
	if out < 0.0 or out > RIM * 3:
		return null
	var along := roundi(c.x + c.y * 0.8) if absf(y) > 0.28 else c.y
	var bolt := posmod(along, 11)
	if bolt < 2 and out > RIM * 0.6 and out < RIM * 2.6:
		return STEEL * (1.05 if c.z == d.z - 1 else 0.6)
	if c.z == d.z - 1: # only the bolts stand out
		return null
	if out < RIM: # rubber
		return Color("0d0e0e")
	return worn(IRON * 1.25, c, d, 0.42)

static func paint_gauge(c: Vector3i, d: Vector3i) -> Variant:
	var off := Vector2(c.x - (d.x - 1) / 2.0, c.y - (d.y - 1) / 2.0)
	var far := off.length()
	if far > d.x / 2.0 + 0.2:
		return null
	if far > d.x / 2.0 - 1.2:
		return BRASS * (0.62 if c.z else 0.5)
	if c.z == d.z - 1: # sunk in
		return null
	var turn := rad_to_deg(atan2(off.x, off.y)) # from straight up
	if absf(turn) < 125 and far > d.x / 2.0 - 2.6:
		return Color("8e1a14") if turn < -75 else Color("14120e") if posmod(roundi(turn / 21.0), 2) == 0 else BONE * 0.6
	return BONE * 0.55

static func paint_dash(c: Vector3i, d: Vector3i) -> Variant:
	if c.y == d.y - 1:
		return BRASS * 0.8 if (c.x % 7 == 3) and c.z % 3 == 1 else Color("2c1c12") * (1.0 + 0.3 * float(c.z % 2)) # planks, nailed down
	return worn(IRON * 0.8, c, d, 0.3)

static func paint_skull(c: Vector3i, d: Vector3i) -> Variant:
	var what: String = SKULL[d.y - 1 - c.y][c.x]
	var back := d.z - 1 - c.z # from the skull's face
	if what == " " or back == 0 and what == "o" or c.y < 2 and back > 3 or back == d.z - 1 and (c.x in [0, d.x - 1] or c.y == d.y - 1):
		return null
	return Color("090605") if what == "o" and back == 1 else Color("c9c2aa") * (0.8 if c.y == 1 else 1.0)

static func paint_flat(color: Color) -> Callable:
	return func(_c: Vector3i, _d: Vector3i) -> Variant: return color

# --- Chunks: [size, where, painter, how big the chunk's blocks are] ---

static func chunks() -> Dictionary:
	var all := {}
	var hull := [[Vector3(1.16, 1.9, 0.92), Vector3(0, 0.73, 0.04), paint_hull], [Vector3(0.84, 0.21, 0.5), Vector3(0, -0.26, 0.03), paint(DARK, 0.2)],
		[Vector3(0.7, 0.77, 0.28), Vector3(0, 0.62, 0.62), paint(DARK, 0.4)], # what drives the coffin, on the coffin's back
		[Vector3(0.42, 0.21, 0.07), Vector3(0, 0.5, 0.79), paint_flat(Color("3a1208"))]]
	for side: int in [-1, 1]:
		hull.append_array([[Vector3(0.21, 0.91, 0.21), Vector3(side * 0.22, 1.22, 0.62), paint(Color("5a4030"), 0.6)], [Vector3(0.28, 0.07, 0.28), Vector3(side * 0.22, 1.48, 0.62), paint(DARK, 0.1)], # chimneys
			[Vector3(0.21, 0.28, 0.28), Vector3(side * 0.24, 0.06, 0.6), paint(STEEL * 0.7, 0.3)], # and what the coffin flies with
			[Vector3(0.14, 0.7, 0.56), Vector3(side * 0.68, 1.36, 0.02), paint_grave(side)], [Vector3(0.21, 0.21, 0.28), Vector3(side * 0.62, 1.05, 0.02), paint(STEEL * 0.8, 0.2)],
			[Vector3(0.21, 0.28, 0.35), Vector3(side * 0.34, -0.08, 0.03), paint(STEEL * 0.75, 0.2)], [Vector3(0.21, 0.21, 0.14), Vector3(side * 0.5, 1.5, -0.35), paint(DARK, 0.2)]])
	all.hull = hull
	all.lid = [[Vector3(1.16, 1.9, 0.21), Vector3(0.58, 0, -0.105), paint_lid]] # the lid turns on the left edge
	all.thigh = [[Vector3(0.28, 0.63, 0.07), Vector3(0, -0.32, 0.12), paint(OXIDE, 0.2)], [Vector3(0.28, 0.63, 0.07), Vector3(0, -0.32, -0.12), paint(OXIDE, 0.2)], [Vector3(0.07, 0.56, 0.21), Vector3(0, -0.32, 0), paint(OXIDE * 0.7, 0.2)],
		[Vector3(0.28, 0.21, 0.28), Vector3(0, 0, 0), paint(STEEL * 0.8, 0.2)], [Vector3(0.28, 0.21, 0.28), Vector3(0, -0.66, 0), paint(STEEL * 0.8, 0.2)]]
	all.shin = [[Vector3(0.21, 0.56, 0.21), Vector3(0, -0.34, 0), stripes], [Vector3(0.28, 0.35, 0.07), Vector3(0, -0.26, -0.14), paint(IRON, 0.4)], [Vector3(0.07, 0.49, 0.07), Vector3(0, -0.3, 0.17), paint_flat(Color("c4cccb"))], [Vector3(0.14, 0.14, 0.14), Vector3(0, -0.56, 0.17), paint(DARK, 0.2)]]
	all.foot = [[Vector3(0.42, 0.14, 0.49), Vector3(0, 0.07, 0.02), paint(IRON, 0.3)], [Vector3(0.28, 0.14, 0.28), Vector3(0, 0.2, 0.04), paint(STEEL * 0.7, 0.25)], [Vector3(0.21, 0.14, 0.14), Vector3(0, 0.07, 0.33), paint(STEEL * 0.8, 0.2)]]
	for x: float in [-0.15, 0.0, 0.15]: # the foot's toes
		all.foot.append([Vector3(0.1, 0.12, 0.21), Vector3(x, 0.06, -0.33 + absf(x) * 0.3), paint(STEEL * 0.8, 0.2)])
	all.upper = [[Vector3(0.21, 0.21, 0.63), Vector3(0, 0, 0.3), paint(OXIDE, 0.25)], [Vector3(0.28, 0.28, 0.21), Vector3(0, 0, 0), paint(STEEL * 0.8, 0.2)], [Vector3(0.07, 0.07, 0.6), Vector3(0, 0.15, 0.3), paint_flat(Color("c4cccb"))]]
	all.gun = [[Vector3(0.3, 0.3, 0.6), Vector3(0, 0, -0.3), paint(IRON, 0.25), 0.05], [Vector3(0.35, 0.35, 0.1), Vector3(0, 0, -0.05), stripes, 0.05], [Vector3(0.35, 0.35, 0.1), Vector3(0, 0, -0.55), paint(DARK, 0.15), 0.05],
		[Vector3(0.2, 0.3, 0.4), Vector3(0.24, -0.03, -0.3), paint_box, 0.05], [Vector3(0.05, 0.1, 0.5), Vector3(-0.17, 0.02, -0.3), paint_belt, 0.025], [Vector3(0.1, 0.05, 0.5), Vector3(0, 0.17, -0.3), paint(STEEL * 0.7, 0.2), 0.05]]
	all.barrels = [[Vector3(0.12, 0.12, 0.7), Vector3(0, 0, -0.33), pipe(DARK), 0.04], [Vector3(0.28, 0.28, 0.08), Vector3(0, 0, -0.3), pipe(STEEL * 0.6), 0.04], [Vector3(0.28, 0.28, 0.08), Vector3(0, 0, -0.68), pipe(STEEL * 0.6), 0.04]]
	for i in 6:
		all.barrels.append([Vector3(0.056, 0.056, 0.78), Vector3(cos(i * TAU / 6), sin(i * TAU / 6), 0) * 0.095 + Vector3(0, 0, -0.38), paint_barrel, 0.028])
	all.ram = [[Vector3(0.3, 0.3, 0.5), Vector3(0, 0, -0.25), paint(OXIDE, 0.25), 0.05], [Vector3(0.35, 0.35, 0.1), Vector3(0, 0, -0.45), stripes, 0.05], [Vector3(0.35, 0.35, 0.1), Vector3(0, 0, -0.05), paint(DARK, 0.2), 0.05], [Vector3(0.1, 0.1, 0.45), Vector3(0, 0.19, -0.25), paint(STEEL * 0.7, 0.2), 0.05]]
	all.fist = [[Vector3(0.35, 0.35, 0.25), Vector3(0, 0, -0.12), paint(IRON * 1.1, 0.35), 0.05], [Vector3(0.4, 0.15, 0.15), Vector3(0, 0.12, -0.2), paint(STEEL * 0.8, 0.2), 0.05], [Vector3(0.1, 0.05, 0.02), Vector3(0, 0.02, -0.25), paint_flat(Color("5a0c0c")), 0.02]]
	for x: float in [-0.08, 0.08]: # what slides out of the ram
		all.fist.append([Vector3(0.07, 0.07, 0.85), Vector3(x, 0, 0.42), paint_flat(Color("c4cccb")), 0.035])
	all.jaw_up = []
	for x: float in [-0.13, 0.0, 0.13]: # hooks, not fingers
		all.jaw_up.append_array([[Vector3(0.09, 0.09, 0.24), Vector3(x, 0.02, -0.11), paint(STEEL * 0.8, 0.3), 0.03], [Vector3(0.075, 0.18, 0.075), Vector3(x, -0.05, -0.25), paint_claw, 0.025]])
	all.jaw_low = [[Vector3(0.21, 0.09, 0.24), Vector3(0, -0.02, -0.11), paint(STEEL * 0.8, 0.3), 0.03], [Vector3(0.15, 0.15, 0.075), Vector3(0, 0.05, -0.25), paint_claw, 0.025]]
	# What you see from in there.
	all.frame = [[Vector3(70, 40, 4) * FINE, Vector3.ZERO, paint_frame, FINE]]
	all.rim = [[Vector3(132, 66, 2) * RIM, Vector3.ZERO, paint_rim, RIM]]
	all.dash = [[Vector3(0.98, 0.112, 0.168), Vector3.ZERO, paint_dash, FINE]]
	all.gauge = [[Vector3(0.126, 0.126, 0.027), Vector3.ZERO, paint_gauge, 0.009]]
	all.charm = [[Vector3(7, 7, 6) * 0.0115, Vector3(0, -0.03, 0), paint_skull, 0.0115]]
	all.links = []
	for i in 6:
		all.links.append([Vector3(0.012, 0.018, 0.006) if i % 2 else Vector3(0.006, 0.018, 0.012), Vector3(0, -0.008 - i * 0.017, 0), paint_flat(BRASS), 0.006])
	all.candle = [[Vector3(0.036, 0.05, 0.036), Vector3(0, 0.025, 0), paint_flat(Color("e4dabb")), 0.012], [Vector3(0.012, 0.02, 0.012), Vector3(0.022, 0.012, 0.006), paint_flat(Color("d8cdab")), 0.006], [Vector3(0.06, 0.012, 0.06), Vector3.ZERO, paint_flat(BRASS), 0.012]]
	all.lever = [[Vector3(0.03, 0.16, 0.03), Vector3(0, -0.06, 0), paint_flat(STEEL * 0.7), 0.015], [Vector3(0.045, 0.045, 0.045), Vector3(0, 0.065, 0), paint_flat(Color("8e1a16")), 0.015], [Vector3(0.09, 0.03, 0.09), Vector3(0, -0.14, 0), paint(DARK, 0.2), 0.015]]
	all.shutter = [[Vector3(48, 12, 2) * FINE, Vector3.ZERO, paint_shutter, FINE]]
	return all

static func paint_box(c: Vector3i, d: Vector3i) -> Variant: # the gun's cartridges come in a small coffin too
	var off := absf(c.y - (d.y - 1) / 2.0)
	var wide := half_width(1.0 - float(c.z) / (d.z - 1)) * d.y / 2.0
	return null if off > wide else BRASS if c.x == d.x - 1 and (c.z == 2 or c.y == d.y / 2 and c.z < 6) else worn(Color("3b2416"), c, d, 0.1)

static func paint_belt(c: Vector3i, _d: Vector3i) -> Variant:
	return null if c.z % 3 == 2 else Color("8d4a2a") if c.y == 3 else Color("c99a3c")

static func paint_barrel(c: Vector3i, d: Vector3i) -> Variant:
	return Color("0b0b0c") if c.z == 0 else STEEL * (0.55 + 0.25 * float(c.z) / d.z)

static func paint_claw(c: Vector3i, d: Vector3i) -> Variant:
	return Color("6a1010") if noise(c.x, c.y, c.z) > 0.55 else STEEL * 1.1

static func paint_shutter(c: Vector3i, d: Vector3i) -> Variant:
	if c.y < 3:
		return HAZARD if posmod(c.x + c.y, 6) < 3 else DARK
	return STEEL if c.x % 6 == 2 and c.y % 5 == 0 else worn(IRON, c, d, 0.3)

# Turns chunks into one mesh, with only the sides you can see.
static func weld(parts: Array, seed_of: int) -> Array:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_of
	for p: Array in parts:
		var size: Vector3 = p[0]
		var painter: Callable = p[2]
		var block: float = p[3] if p.size() > 3 else BLOCK
		var d := Vector3i((size / block).round()).maxi(1)
		var cells: Array = []
		cells.resize(d.x * d.y * d.z)
		for i in cells.size():
			cells[i] = painter.call(Vector3i(i % d.x, i / d.x % d.y, i / (d.x * d.y)), d)
		var step := size / Vector3(d)
		var corner: Vector3 = p[1] - size / 2
		var half := step / 2
		for i in cells.size():
			if cells[i] == null:
				continue
			var c := Vector3i(i % d.x, i / d.x % d.y, i / (d.x * d.y))
			var mid := corner + (Vector3(c) + Vector3.ONE * 0.5) * step
			var shade := rng.randf_range(0.84, 1.13)
			var color: Color = cells[i]
			color = Color(color.r * shade, color.g * shade, color.b * shade)
			for k in 6:
				var axis := k / 2
				var ahead := k % 2 == 1
				var n := c
				n[axis] += 1 if ahead else -1
				if n[axis] >= 0 and n[axis] < d[axis] and cells[n.x + d.x * (n.y + d.y * n.z)] != null:
					continue
				var out := Vector3.ZERO
				out[axis] = 1 if ahead else -1
				var u := Vector3.ZERO
				u[(axis + 1) % 3] = half[(axis + 1) % 3]
				var v := Vector3.ZERO
				v[(axis + 2) % 3] = half[(axis + 2) % 3]
				if not ahead:
					u = -u
				var face := mid + out * half
				var first := points.size()
				points.append_array([face - u - v, face + u - v, face + u + v, face - u + v])
				for j in 4:
					normals.append(out)
					colors.append(color)
				order.append_array([first, first + 2, first + 1, first, first + 3, first + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = order
	return arrays

# The whole coffin on both feet, for the stand in the shop.
static func toy() -> Node3D:
	var root := Node3D.new()
	var put := func(name: String, at: Vector3, turn := Vector3.ZERO) -> void:
		var m := part(name)
		m.position = at
		m.rotation = turn
		root.add_child(m)
	put.call("hull", Vector3(0, 1.02, 0))
	put.call("lid", Vector3(-0.58, 1.75, -0.42))
	put.call("eye", Vector3(0, 1.02, 0))
	for side: float in [-1.0, 1.0]:
		put.call("thigh", Vector3(side * 0.34, 0.96, 0), Vector3(-0.5, 0, 0))
		put.call("shin", Vector3(side * 0.34, 0.4, 0.3), Vector3(0.5, 0, 0))
		put.call("foot", Vector3(side * 0.34, -0.2, 0))
		put.call("upper", Vector3(side * 0.74, 2.05, 0), Vector3(PI * 0.62, 0, 0))
	put.call("gun", Vector3(0.78, 1.55, 0.2))
	put.call("barrels", Vector3(0.78, 1.55, -0.42))
	put.call("ram", Vector3(-0.78, 1.55, 0.2))
	put.call("fist", Vector3(-0.78, 1.55, -0.38))
	put.call("jaw_up", Vector3(-0.78, 1.69, -0.6), Vector3(0.5, 0, 0))
	put.call("jaw_low", Vector3(-0.78, 1.41, -0.6), Vector3(-0.5, 0, 0))
	return root
