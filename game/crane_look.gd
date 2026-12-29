extends RefCounted
# What the crane is made of (crane.gd), all boxes: the mast that comes up from the street, the arm that swings, the hook, chains,
# the railing and the posts, and what's left on top of the tower when the crane has taken the floor away.

const Arena := preload("res://game/arena.gd")
const YELLOW := "c9971a"
const RUST := "6a3a20"
const DARK := "24262a"
static var panes: ArrayMesh # the glass of a floodlight
static var links := {} # one link in one piece, for a chain that moves (winch.gd)
const HOT := Color("ff7414") # the chains that are yours
const LINK := 0.52 # from one link of a chain to the next
const JIB := 58.0 # how long the arm is
const BACK := 17.0
const TOWER := 9.0 # how high the crane's peak is over the arm
const DRUM := 0.52 # half as thick as the drum of the winch

static func paint(color: String, shine := 0.0) -> Material:
	return Arena.Dressing.new({}, 0).paint(color, shine)

static func beam(all: Array, from: Vector3, to: Vector3, thick: float, mat: Material) -> void:
	var way := to - from
	var up := Vector3.UP if absf(way.normalized().y) < 0.98 else Vector3.RIGHT
	all.append([Transform3D(Basis.looking_at(way, up), (from + to) / 2), Vector3(thick, thick, way.length()), mat])

static func box(all: Array, at: Vector3, size: Vector3, mat: Material, turn := Vector3.ZERO) -> void:
	all.append([Transform3D(Basis.from_euler(turn), at), size, mat])

static func draw(on: Node3D, all: Array, shadows := true) -> void:
	var before := on.get_child_count()
	Arena.batch(on, all)
	for i in range(before, on.get_child_count()):
		on.get_child(i).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# From the street to under the arm. at: the middle of the mast, in the city.
static func mast(at: Vector3, street: float, top: float) -> Array:
	var all := []
	var yellow := paint(YELLOW, 0.3)
	var w := 1.7
	for x: float in [-w, w]:
		for z: float in [-w, w]:
			beam(all, at + Vector3(x, street, z), at + Vector3(x, top, z), 0.42, yellow)
	var y := top
	var k := 0
	while y > maxf(street, top - 150): # further down the mast is only a line in the haze
		var low := y - 3.6
		for side in 4:
			var a := Vector3(-w, 0, -w).rotated(Vector3.UP, side * PI / 2)
			var b := Vector3(w, 0, -w).rotated(Vector3.UP, side * PI / 2)
			if k < 12:
				beam(all, at + a + Vector3.UP * y, at + b + Vector3.UP * y, 0.16, yellow)
			beam(all, at + (a if k % 2 else b) + Vector3.UP * y, at + (b if k % 2 else a) + Vector3.UP * low, 0.17, yellow)
		y = low
		k += 1
	return all

# The arm, along -z from the mast, with the bottom of the arm at 0.
static func arm(reach: float) -> Array:
	var all := []
	var yellow := paint(YELLOW, 0.3)
	var dark := paint(DARK, 0.4)
	var w := 1.1
	for x: float in [-w, w]:
		beam(all, Vector3(x, 0, BACK), Vector3(x, 0, -JIB), 0.3, yellow)
	beam(all, Vector3(0, 2.0, 1), Vector3(0, 1.5, -JIB), 0.26, yellow)
	for i in int(JIB / 2.6):
		var z := -i * 2.6
		for x: float in [-w, w]:
			beam(all, Vector3(x, 0.1, z), Vector3(0, 1.9 - i * 0.016, z - 1.3), 0.12, yellow)
			beam(all, Vector3(0, 1.9 - i * 0.016, z - 1.3), Vector3(x, 0.1, z - 2.6), 0.12, yellow)
		if i % 2 == 0:
			beam(all, Vector3(-w, 0, z), Vector3(w, 0, z - 2.6), 0.1, yellow)
	for i in 5: # the walk along the back
		beam(all, Vector3(-w, 0, 1 + i * 3.4), Vector3(w, 0, 1 + i * 3.4), 0.14, dark)
	for k in 3: # what keeps the crane from falling over
		box(all, Vector3(0, -1.5, BACK - 1.6 - k * 1.7), Vector3(2.9, 4.0, 1.5), paint(["6e6a60", "5f5b52", "77736a"][k]))
		box(all, Vector3(0, -0.4, BACK - 1.6 - k * 1.7), Vector3(3.0, 0.3, 1.56), paint("a8481f"))
	for x: float in [-0.9, 0.9]: # the crane's peak, and the lines that hold the arm up
		for z: float in [-0.9, 0.9]:
			beam(all, Vector3(x, 0, z), Vector3(x * 0.25, TOWER, z * 0.25), 0.26, yellow)
		for h: float in [3.0, 6.0]:
			beam(all, Vector3(-0.9, h, x), Vector3(0.9, h, x), 0.12, yellow)
	for x: float in [-0.3, 0.3]:
		beam(all, Vector3(x, TOWER, 0), Vector3(x * 2, 1.8, -JIB * 0.42), 0.09, dark)
		beam(all, Vector3(x, TOWER, 0), Vector3(x * 2, 1.6, -JIB * 0.8), 0.09, dark)
		beam(all, Vector3(x, TOWER, 0), Vector3(x * 2, 0.2, BACK - 2), 0.09, dark)
	box(all, Vector3(0, -0.55, 0), Vector3(4.2, 0.9, 4.2), dark) # what the arm turns on
	box(all, Vector3(0, -0.15, -reach), Vector3(2.6, 0.5, 2.0), dark) # and what runs along the arm, with the winch
	box(all, Vector3(-0.8, 0.5, -reach), Vector3(0.8, 0.9, 1.4), paint("944220", 0.3))
	for x: float in [-1.02, 1.02]: # what the drum hangs in
		box(all, Vector3(x, -0.75, -reach), Vector3(0.2, 1.3, 0.7), paint("944220", 0.3))
	# Where the crane driver sits.
	var cab := Vector3(-2.4, -1.5, -2.2)
	box(all, cab + Vector3(0, -1.25, 0), Vector3(2.1, 0.2, 2.6), dark)
	box(all, cab + Vector3(0, 1.25, 0), Vector3(2.3, 0.2, 2.8), paint(YELLOW))
	box(all, cab + Vector3(0, 0, 1.25), Vector3(2.0, 2.4, 0.15), paint(YELLOW))
	for x: float in [-1, 1]:
		for z: float in [-1.2, 1.2]:
			box(all, cab + Vector3(x, 0, z), Vector3(0.14, 2.4, 0.14), dark)
	box(all, cab + Vector3(0, 0, 1.1), Vector3(1.8, 2.2, 0.06), Arena.glow(Color("ffcf7a"), 1.6))
	box(all, cab + Vector3(0, 1.1, 0), Vector3(1.4, 0.06, 1.8), Arena.glow(Color("ffcf7a"), 2.4))
	box(all, cab + Vector3(0, -0.35, 0.3), Vector3(0.75, 1.0, 0.45), paint("0d0c0b"))
	box(all, cab + Vector3(0.06, 0.38, 0.2), Vector3(0.4, 0.42, 0.42), paint("0d0c0b"), Vector3(0.35, 0.2, 0.3))
	for x: float in [-0.45, 0.45]:
		box(all, cab + Vector3(x, -0.4, -0.2), Vector3(0.18, 0.18, 0.9), paint("0d0c0b"), Vector3(0.25, 0, 0))
	for z: float in [-reach * 0.55, -reach * 0.8, -JIB + 1]: # floodlights that look down on you
		for x: float in [-0.7, 0.7]:
			box(all, Vector3(x, -0.35, z), Vector3(0.8, 0.35, 0.7), dark)
			box(all, Vector3(x, -0.55, z), Vector3(0.66, 0.08, 0.56), Arena.glow(Color("fff0c8"), 4.0))
	return all

# The drum under the winch, which turns as the cable goes up or down. Striped, so the player sees the drum turn. Along x, seen from the middle of the drum.
static func drum() -> Array:
	var all := []
	for k in 4:
		box(all, Vector3.ZERO, Vector3(1.5, DRUM * 2, DRUM * 0.8), paint([DARK, "3a3e42"][k % 2], 0.6), Vector3(k * PI / 4, 0, 0))
	for x: float in [-0.8, 0.8]:
		for k in 2:
			box(all, Vector3(x, 0, 0), Vector3(0.12, DRUM * 2.9, DRUM * 1.1), paint(YELLOW if k else "e8e4d8", 0.3), Vector3(k * PI / 2, 0, 0))
	return all

# Where the red lights go, on the arm.
static func lamps() -> Array[Vector3]:
	return [Vector3(0, 2.2, -JIB), Vector3(0, TOWER + 0.5, 0), Vector3(0, 1.0, BACK), Vector3(0, -0.8, -JIB * 0.45)]

# The block with the hook. The chains hang from the hook block's ring, at 0.
static func hook() -> Array:
	var all := []
	var yellow := paint(YELLOW, 0.3)
	var dark := paint(DARK, 0.5)
	box(all, Vector3(0, 2.6, 0), Vector3(1.7, 2.3, 0.9), yellow)
	for k in 3:
		box(all, Vector3(-0.55 + k * 0.55, 2.6, 0), Vector3(0.22, 2.34, 0.94), dark, Vector3(0, 0, 0.5))
	for x: float in [-0.55, 0.55]:
		box(all, Vector3(x, 3.5, 0), Vector3(0.3, 1.0, 1.15), dark)
	box(all, Vector3(0, 1.2, 0), Vector3(0.5, 0.7, 0.5), dark)
	box(all, Vector3(0.45, 0.75, 0), Vector3(0.35, 0.9, 0.4), dark) # a hook made of blocks
	box(all, Vector3(0.1, 0.25, 0), Vector3(0.95, 0.35, 0.4), dark)
	box(all, Vector3(-0.42, 0.6, 0), Vector3(0.3, 0.6, 0.4), dark)
	box(all, Vector3(0, 0, 0), Vector3(1.5, 0.28, 1.5), paint("7d8488", 0.8))
	return all

# The links of a chain that runs along z, from 0 to the chain's full length, each link across the link before.
static func chain(long: float, yours: bool) -> Array:
	var all := []
	for i in int(long / LINK):
		all.append_array(link(Transform3D(Basis(Vector3.BACK, PI / 2 * (i % 2) + 0.3), Vector3(0, 0, (i + 0.5) * LINK)), yours, i))
	return all

static func link(at: Transform3D, yours: bool, i := 0) -> Array:
	var look: Material = Arena.glow(HOT.darkened(0.12 * (i % 3)), 0.55) if yours else paint(["6f767a", "5f666a", "7a8286"][i % 3], 0.8)
	var thick := 0.15 if yours else 0.13
	var all := []
	for x: float in [-0.17, 0.17]:
		all.append([at * Transform3D(Basis(), Vector3(x, 0, 0)), Vector3(thick, thick, LINK * 1.3), look])
	for z: float in [-0.5, 0.5]:
		all.append([at * Transform3D(Basis(), Vector3(0, 0, z * LINK * 1.15)), Vector3(0.34 + thick, thick, thick), look])
	return all

# The same four boxes as one mesh, so a chain that moves needs only one place for each link.
static func link_mesh(yours: bool) -> ArrayMesh:
	if yours not in links:
		var parts := SurfaceTool.new()
		for b: Array in link(Transform3D(), yours):
			parts.append_from(Arena.box_mesh(b[1]), 0, b[0])
		links[yours] = parts.commit()
	return links[yours]

# What holds a chain to the corner: a bow with a bolt through, as long as an arm. The chain runs along z, and the shackle sits at 0.
static func shackle() -> Array:
	var all := []
	var rust := paint("a8481f", 0.4)
	for x: float in [-0.27, 0.27]:
		box(all, Vector3(x, 0, 0.1), Vector3(0.17, 0.3, 0.75), rust)
	box(all, Vector3(0, 0, 0.5), Vector3(0.71, 0.3, 0.2), rust)
	box(all, Vector3(0, 0, -0.18), Vector3(0.95, 0.17, 0.17), paint("c8ccc4", 0.8))
	for x: float in [-0.46, 0.46]:
		box(all, Vector3(x, 0, -0.18), Vector3(0.14, 0.3, 0.3), paint(YELLOW, 0.3))
	return all

# Steel plates bolted round the lowest part of the two that must hold.
static func armour(long: float) -> Array:
	var all := []
	var i := 0
	while i * 0.95 < long:
		var z := 0.5 + i * 0.95
		box(all, Vector3(0, 0, z), Vector3(0.78, 0.78, 0.86), paint(["4c5358", "555c60", "434a4f"][i % 3], 0.6), Vector3(0, 0, 0.12 * (i % 2)))
		box(all, Vector3(0, 0, z + 0.46), Vector3(0.88, 0.88, 0.12), paint("2c3033", 0.6), Vector3(0, 0, 0.12 * (i % 2)))
		for k in 4:
			box(all, Vector3(0.41, 0, 0).rotated(Vector3.BACK, k * PI / 2) + Vector3(0, 0, z), Vector3(0.09, 0.09, 0.09), paint("9aa2a6", 0.8))
		i += 1
	return all

# What a chain is fastened to at a corner. in_way: towards the middle.
static func anchor(at: Vector3, in_way: Vector3, yours: bool) -> Array:
	var all := []
	var turn := Vector3(0, atan2(in_way.x, in_way.z), 0)
	box(all, at + Vector3.UP * 0.06, Vector3(1.5, 0.12, 1.5), paint("3a3e42", 0.5), turn)
	box(all, at + Vector3.UP * 0.35, Vector3(0.85, 0.6, 0.85), paint("a8481f" if yours else "4c5358", 0.3), turn)
	for k in 4:
		box(all, at + Vector3(0.6, 0.15, 0.6).rotated(Vector3.UP, k * PI / 2 + turn.y), Vector3.ONE * 0.14, paint("9aa2a6", 0.8))
	box(all, at + Vector3.UP * 0.78, Vector3(0.5, 0.3, 0.24), paint(DARK, 0.6), turn)
	if yours: # stripes on the floor around the anchor
		for k in 9:
			box(all, at + in_way * 1.5 + Vector3(-1.2 + k * 0.3, 0.008 + 0.001 * (k % 2), 0).rotated(Vector3.UP, turn.y), Vector3(0.16, 0.012, 0.9), paint("d8a81c" if k % 2 else "16181a"), turn + Vector3(0, 0.5, 0))
	else: # the winch
		var side := in_way.rotated(Vector3.UP, 1.1) * 1.2
		box(all, at + side + Vector3.UP * 0.4, Vector3(1.1, 0.8, 0.8), paint(YELLOW, 0.3), turn)
		box(all, at + side + Vector3.UP * 0.86, Vector3(0.5, 0.2, 0.5), paint(DARK, 0.4), turn)
	return all

static func sign_board(yours: bool) -> Node3D:
	var board := Node3D.new()
	var all := []
	box(all, Vector3.ZERO, Vector3(1.5, 0.86, 0.05), paint("b84a20" if yours else "3a3e42"))
	box(all, Vector3(0, 0, 0.02), Vector3(1.4, 0.76, 0.03), paint("d8d2c0" if yours else "4c5358"))
	Arena.batch(board, all)
	var words := Label3D.new()
	words.text = "DO NOT SHOOT\nTHE CHAIN" if yours else "THIS ONE HOLDS\nEVERYTHING"
	words.font_size = 48
	words.pixel_size = 0.0034
	words.outline_size = 0
	words.modulate = Color("8a1610") if yours else Color("c8ccc4")
	words.position.z = 0.045
	board.add_child(words)
	return board

# Two metres of railing, seen from the middle, along x.
static func rail(lit: bool) -> Array:
	var all := []
	var steel := paint("7d8488", 0.6)
	for high: float in [0.6, 1.1]:
		box(all, Vector3(0, high, 0), Vector3(2.0, 0.08, 0.08), steel if high < 1 else paint(YELLOW, 0.3))
	box(all, Vector3(0, 0.1, 0), Vector3(2.0, 0.2, 0.05), paint("8a6a1c"))
	if lit:
		box(all, Vector3(0, 1.17, 0), Vector3(0.12, 0.08, 0.12), Arena.glow(Color("ff3a18"), 2.5))
	return all

static func stub() -> Array: # between two pieces of railing. The posts stay when the rest is gone
	var all := []
	box(all, Vector3(0, 0.6, 0), Vector3(0.13, 1.2, 0.13), paint("5a6064", 0.6))
	box(all, Vector3(0, 0.03, 0), Vector3(0.32, 0.06, 0.32), paint("3a3e42", 0.5))
	box(all, Vector3(0, 1.06, 0), Vector3(0.17, 0.1, 0.17), paint(YELLOW, 0.3))
	return all

# Something to hold on to in the middle of the floor. tall: with a lamp on the post
static func post(tall: bool) -> Array:
	var all := []
	box(all, Vector3(0, 0.05, 0), Vector3(0.6, 0.1, 0.6), paint("3a3e42", 0.5))
	var high := 3.3 if tall else 1.35
	box(all, Vector3(0, high / 2, 0), Vector3(0.17, high, 0.17), paint("8a9094", 0.6))
	for k in 3: # stripes, so the player sees the post from anywhere
		box(all, Vector3(0, 0.72 + k * 0.22, 0), Vector3(0.21, 0.11, 0.21), paint("e08a14" if k % 2 == 0 else "e8e4d8"))
	if tall:
		box(all, Vector3(0, 3.35, 0), Vector3(1.0, 0.1, 0.1), paint(DARK, 0.4))
		for x: float in [-0.35, 0.35]:
			box(all, Vector3(x, 3.45, 0), Vector3(0.42, 0.3, 0.2), paint(DARK, 0.4))
	return all

# The two panes that shine, on both sides. Separate, because the panes go dark with the light (rush.gd).
static func glass() -> MeshInstance3D:
	if not panes:
		var parts := SurfaceTool.new()
		for x: float in [-0.35, 0.35]:
			parts.append_from(Arena.box_mesh(Vector3(0.34, 0.22, 0.24)), 0, Transform3D(Basis(), Vector3(x, 0, 0)))
		panes = parts.commit()
	var window := MeshInstance3D.new()
	window.mesh = panes
	window.material_override = Arena.glow(Color("ffe2a8"), 3.2)
	window.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return window

# What hangs over the middle on a cable, and swings.
static func lamp() -> Array:
	var all := []
	box(all, Vector3(0, 0.5, 0), Vector3(0.24, 0.5, 0.24), paint(DARK, 0.5))
	box(all, Vector3(0, 0.15, 0), Vector3(0.9, 0.3, 0.9), paint(YELLOW, 0.3))
	box(all, Vector3(0, -0.04, 0), Vector3(1.15, 0.12, 1.15), paint(DARK, 0.4))
	box(all, Vector3(0, -0.12, 0), Vector3(0.8, 0.1, 0.8), Arena.glow(Color("fff0c8"), 5.0))
	for k in 4: # a cage round the lamp
		box(all, Vector3(0.5, -0.24, 0).rotated(Vector3.UP, k * PI / 2), Vector3(0.05, 0.4, 0.05), paint(DARK, 0.4))
	return all

# Steel beams under the floor, which the player sees at the edge and from the floor below. hole: where the stairs come up, and no beam may cross the hole.
static func frame(deck: Rect2, hole: Rect2) -> Array:
	var all := []
	var rust := paint(RUST, 0.3)
	for x: float in [deck.position.x + 0.2, deck.end.x - 0.2]:
		box(all, Vector3(x, -0.75, deck.get_center().y), Vector3(0.4, 0.55, deck.size.y), rust)
	for z: float in [deck.position.y + 0.2, deck.end.y - 0.2]:
		box(all, Vector3(deck.get_center().x, -0.75, z), Vector3(deck.size.x, 0.55, 0.4), rust)
	var room := hole.grow(0.25)
	var beside := [deck.position.x, deck.end.x] # the beams to the left and to the right of the hole
	for k in 6:
		var x := lerpf(deck.position.x, deck.end.x, (k + 1) / 7.0)
		var ends := [deck.position.y + 0.05, deck.end.y - 0.05]
		if x > room.position.x - 0.15 and x < room.end.x + 0.15:
			ends = [ends[0], room.position.y, room.end.y, ends[1]]
		else:
			beside[int(x > room.end.x)] = maxf(beside[0], x) if x < room.end.x else minf(beside[1], x)
		for i in range(0, ends.size(), 2):
			box(all, Vector3(x, -0.72, (ends[i] + ends[i + 1]) / 2), Vector3(0.3, 0.45, ends[i + 1] - ends[i]), rust)
	for z: float in [room.position.y - 0.15, room.end.y + 0.15]: # what the two halves of a beam that is cut hang on
		box(all, Vector3((beside[0] + beside[1]) / 2, -0.7, z), Vector3(beside[1] - beside[0] - 0.3, 0.4, 0.3), rust)
	return all

# The top of the tower once the floor is off the tower: where the floor lay, what stuck in the floor, and lamps.
static func bed(deck: Rect2, y: float) -> Array:
	var all := []
	var stone := paint("5c584c")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var middle := Vector3(deck.get_center().x, y, deck.get_center().y)
	for k in 4: # the edge of the bed, broken here and there
		var along := deck.size.x if k % 2 == 0 else deck.size.y
		var out := (deck.size.y if k % 2 == 0 else deck.size.x) / 2 - 0.3
		var n := int(along / 3)
		for i in n:
			if rng.randf() < 0.8:
				box(all, middle + Vector3((i + 0.5) * along / n - along / 2, 0.45 + rng.randf_range(-0.2, 0.2), out).rotated(Vector3.UP, k * PI / 2), Vector3(along / n * 0.96, 0.9, 0.5), stone, Vector3(0, k * PI / 2, 0))
	for k in 46: # what held the floor down
		var at := middle + Vector3(rng.randf_range(-0.47, 0.47) * deck.size.x, 0, rng.randf_range(-0.47, 0.47) * deck.size.y)
		box(all, at + Vector3.UP * 0.6, Vector3(0.07, rng.randf_range(0.8, 2.0), 0.07), paint(RUST, 0.3), Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)))
	for x: float in [-0.3, 0.3]:
		for z: float in [-0.3, 0.3]:
			box(all, middle + Vector3(x * deck.size.x, 0.25, z * deck.size.y), Vector3(5, 0.5, 5), stone)
	for k in 6:
		var at := middle + Vector3(cos(k * TAU / 6) * deck.size.x * 0.42, 0, sin(k * TAU / 6) * deck.size.y * 0.42)
		box(all, at + Vector3.UP * 1.6, Vector3(0.12, 3.2, 0.12), paint(DARK, 0.4))
		box(all, at + Vector3.UP * 3.3, Vector3(0.7, 0.4, 0.4), Arena.glow(Color("ffe2a8"), 3.0))
	return all

# How big the litter is, and what the litter weighs.
const LITTER := {
	cone = {size = Vector3(0.36, 0.46, 0.36), kg = 3.0}, bucket = {size = Vector3(0.3, 0.32, 0.3), kg = 6.0}, plank = {size = Vector3(0.2, 0.05, 1.9), kg = 9.0},
	helmet = {size = Vector3(0.26, 0.17, 0.3), kg = 1.0}, drum = {size = Vector3(0.6, 0.9, 0.6), kg = 40.0},
}

# Seen from the middle of the litter.
static func litter(kind: String, i: int) -> Array:
	var all := []
	match kind:
		"cone":
			box(all, Vector3(0, -0.21, 0), Vector3(0.36, 0.04, 0.36), paint("e05a18"))
			for k in 3:
				box(all, Vector3(0, -0.13 + k * 0.13, 0), Vector3.ONE * (0.22 - k * 0.055) + Vector3(0, 0.13 - 0.22 + k * 0.055, 0), paint(["e05a18", "e8e4d8", "e05a18"][k]))
		"bucket":
			box(all, Vector3(0, -0.02, 0), Vector3(0.28, 0.28, 0.28), paint(["7d8488", "a8481f", "2f5a7a"][i % 3], 0.4))
			box(all, Vector3(0, 0.13, 0), Vector3(0.3, 0.04, 0.3), paint("3a3e42", 0.5))
			box(all, Vector3(0, 0.145, 0), Vector3(0.22, 0.03, 0.22), paint("9a9484"))
		"plank":
			box(all, Vector3.ZERO, Vector3(0.2, 0.05, 1.9), paint(["8a6a3c", "7a5a34"][i % 2]))
			for z: float in [-0.93, 0.93]:
				box(all, Vector3(0, 0, z), Vector3(0.205, 0.055, 0.05), paint("a8481f"))
		"helmet":
			var color: String = ["e8b81c", "e8e4d8"][i % 2]
			box(all, Vector3(0, 0.015, 0), Vector3(0.22, 0.12, 0.24), paint(color, 0.4))
			box(all, Vector3(0, 0.08, 0), Vector3(0.14, 0.04, 0.17), paint(color, 0.4))
			box(all, Vector3(0, -0.06, -0.03), Vector3(0.26, 0.03, 0.3), paint(color, 0.4))
		"drum":
			var color: String = ["2f5a7a", "a8481f", "8a6a1c"][i % 3]
			for k in 2:
				box(all, Vector3.ZERO, Vector3(0.6, 0.88, 0.25), paint(color, 0.4), Vector3(0, k * PI / 2, 0))
				box(all, Vector3.ZERO, Vector3(0.6, 0.88, 0.25), paint(color, 0.4), Vector3(0, PI / 4 + k * PI / 2, 0))
			for y: float in [-0.2, 0.2]:
				for k in 2:
					box(all, Vector3(0, y, 0), Vector3(0.63, 0.05, 0.27), paint("3a3e42", 0.5), Vector3(0, k * PI / 2, 0))
					box(all, Vector3(0, y, 0), Vector3(0.63, 0.05, 0.27), paint("3a3e42", 0.5), Vector3(0, PI / 4 + k * PI / 2, 0))
	return all

# A hatch in the floor with the lid torn up, instead of a grave. at: on the floor
static func hatch(at: Vector3, turn: float) -> Array:
	var all := []
	var on := Transform3D(Basis(Vector3.UP, turn), at)
	box(all, Vector3(0, 0.012, 0), Vector3(1.1, 0.02, 1.3), paint("050505"))
	for x: float in [-0.6, 0.6]:
		box(all, Vector3(x, 0.04, 0), Vector3(0.12, 0.08, 1.5), paint(YELLOW, 0.3))
	for z: float in [-0.7, 0.7]:
		box(all, Vector3(0, 0.04, z), Vector3(1.1, 0.08, 0.12), paint(DARK, 0.4))
	for k in 5: # the lid stands up, bent from below
		box(all, Vector3(-0.44 + k * 0.22, 0.42 + 0.03 * (k % 2), 0.92 + absf(k - 2) * 0.05), Vector3(0.21, 0.86 - absf(k - 2) * 0.1, 0.05), paint(["5a6064", "4c5358"][k % 2], 0.5), Vector3(0.3 + 0.08 * (k % 2), 0, (k - 2) * 0.04))
	for k in 4: # and what the zombies tore out on the way
		box(all, Vector3(0.9 * cos(k * 1.9), 0.03, 0.9 * sin(k * 1.9) - 0.2), Vector3(0.14, 0.05, 0.3 + 0.1 * (k % 2)), paint(RUST, 0.3), Vector3(0, k * 1.3, 0.1))
	for b: Array in all:
		b[0] = on * b[0]
	return all

static func pipe(long: float, color: String) -> Array: # eight-sided, out of two boxes
	var all := []
	for k in 2:
		box(all, Vector3.ZERO, Vector3(long, 0.3, 0.125), paint(color, 0.5), Vector3(k * PI / 2, 0, 0))
		box(all, Vector3.ZERO, Vector3(long, 0.3, 0.125), paint(color, 0.5), Vector3(PI / 4 + k * PI / 2, 0, 0))
	for x: float in [-0.5, 0.5]:
		box(all, Vector3(x * (long - 0.02), 0, 0), Vector3(0.03, 0.2, 0.2), paint("0c0b0a"))
	return all
