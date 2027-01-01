extends RefCounted
# What THE BOWELS are made of (bowels.gd): walls of muscle with ribs, eyes and glowing sacs, organs in place of crates, sores in place of graves, a ceiling like the inside of a chest,
# the jaws of the mouths, and the heart. Everything stays pale or brown, because blood has to be the strongest red.

const Arena := preload("res://game/arena.gd")
const Paint := preload("res://game/paint.gd")
const H := 4.0
const BONE := ["c2b492", "b3a583", "cfc3a2"]
const FLESH := ["9c716b", "8f6564", "a57c72", "83595c"]
const ORGANS := ["7a4c4c", "91686a", "a08480", "6a4549"]
const GLOWS := "ffc486"
const WET := 0.42 # how rough flesh is: slime lies over everything, so every lamp glints in the walls. Dry flesh (0.95) looked like cardboard

static var made := {}

# Smooth and wet, with veins that beat. what: "gut" or "sinew".
static func meat(color: String, what := "gut") -> Paint:
	if [color, what] not in made:
		made[[color, what]] = Paint.thing(what, Color(color) * 1.12, 0.0, WET, {living = 1.0, edge = 0.0, stands = 0.0}) if what == "gut" else slimy(Paint.wall(what, Color(color) * 1.12, H, {living = 1.0}))
	return made[[color, what]]

static func slimy(m: Paint) -> Paint:
	m.roughness = WET
	return m

# d: the dressing that collects the boxes (dressing.gd).
static func wall(d, at: Vector3, sides: Array) -> void:
	var tone: String = FLESH[absi(hash(Vector3i(at / 6))) % 4]
	d.add(Vector3(1.86, H, 1.86), at + Vector3.UP * H / 2, meat("946a67", "sinew"))
	d.add(Vector3(2.06, 0.3, 2.06), at + Vector3.UP * 0.15, meat(tone)) # the wall grows out of the floor
	d.add(Vector3(1.96, 0.22, 1.96), at + Vector3.UP * 0.4, meat("7a5a56"))
	d.add(Vector3(2.04, 0.26, 2.04), at + Vector3.UP * (H - 0.13), meat(tone))
	var each := func(way: Vector3, face: Vector3, turned: bool) -> void:
		for k in 2:
			swells(d, face + Vector3.UP * (1.1 + k * 1.55 + d.some(-0.3, 0.3)) + d.aside(d.some(-0.35, 0.35), turned), way, turned, tone, d.some(0.7, 1.15))
		match d.rng.randi() % 11:
			9: # a nest of eyes, each as big as a fist
				for k in 3:
					eye(d, face + Vector3.UP * (1.25 + k * 0.62) + d.aside(d.some(0.1, 0.5) * (k % 2 * 2 - 1), turned), way, turned)
			10:
				for k in 2:
					d.lives.append(["feelers", Vector2i(d.on.x, d.on.z), face + Vector3.UP * d.some(0.9, 2.2) + d.aside(-0.45 + k * 0.9, turned), way, d.some(0.9, 1.35)])
			0, 1, 2:
				for k: float in [-0.62, 0.62]:
					rib(d, face + d.aside(k, turned), way, turned)
			3: eye(d, face + Vector3.UP * d.some(1.5, 2.3) + d.aside(d.some(-0.4, 0.4), turned), way, turned)
			4, 5: # a sac with something alight inside
				var spot: Vector3 = face + Vector3.UP * d.some(1.9, 2.6) + d.aside(d.some(-0.4, 0.4), turned)
				for b: Array in [[0.62, 0.74, 0.2, 0.02], [0.48, 0.58, 0.34, 0.06]]:
					d.add(d.flat(b[0], b[1], b[2], turned), spot + way * b[3], meat("8d7062"))
				d.add(d.flat(0.36, 0.44, 0.4, turned), spot + way * 0.09, d.lit(GLOWS, 1.7))
				d.shines(spot + way * 0.7, GLOWS, 1.7, 5.0)
			6: # tendons
				for k in 5:
					d.add(d.flat(0.05 + 0.01 * k, H - 0.4, 0.07, turned), face + way * 0.02 + Vector3.UP * H / 2 + d.aside(-0.7 + k * 0.33, turned), d.paint(BONE[k % 3], 0.0, "worn"), way * d.some(-0.08, 0.08))
			7: # boils
				for k in 3:
					d.lives.append(["boil", Vector2i(d.on.x, d.on.z), face + Vector3.UP * d.some(0.9, 2.4) + d.aside(-0.55 + k * 0.55, turned), way, d.some(0.75, 1.25)])
				for k in 7:
					var big: float = d.some(0.1, 0.24)
					d.add(Vector3.ONE * big, face + Vector3.UP * d.some(0.7, 2.9) + d.aside(d.some(-0.7, 0.7), turned), meat(["a08a60", "8d7062"][k % 2]), Vector3(d.some(-1, 1), d.some(-1, 1), 0))
			8: # a vein as thick as an arm, all along the wall
				var y: float = d.some(1.2, 2.6)
				for k in 4:
					var next: float = y + d.some(-0.22, 0.22)
					var slope := atan2(next - y, 0.5)
					d.add(d.flat(0.58, 0.15, 0.17, turned), face + way * 0.049 + Vector3.UP * (y + next) / 2 + d.aside(-0.75 + k * 0.5, turned), meat("57465e"), Vector3(-slope, 0, 0) if turned else Vector3(0, 0, slope))
					y = next
	d.faces(at, sides, each)

# A swelling under the skin: lumps that lie half over each other, thick in the middle. Each lump is two boxes across each other, so that no lump has four corners: big single boxes looked like
# cardboard (the user, 2026-12-31: "should feel disgusting and real").
static func swells(d, at: Vector3, way: Vector3, turned: bool, tone: String, big: float) -> void:
	var tones := [tone, tone, FLESH[(FLESH.find(tone) + 1) % 4], "8a4a46"]
	for k in 8:
		var off := 0.0 if k == 0 else 0.2 * big + 0.05 * k
		var turn: float = k * 2.4 + d.some(-0.4, 0.4)
		var size: float = big * (0.6 if k == 0 else d.some(0.2, 0.44))
		var spot: Vector3 = at - way * 0.05 + d.aside(cos(turn) * off, turned) + Vector3.UP * sin(turn) * off * 1.15
		var lean: float = d.some(-0.3, 0.3)
		var thick: float = (0.33 if k == 0 else 0.14 + 0.024 * k) + d.some(0.0, 0.02)
		for half in 2:
			d.add(d.flat(size * (1.0 - 0.14 * half), size * d.some(0.72, 0.95), thick - 0.011 * half, turned), spot, meat(tones[k % 4]), way * (lean + half * 0.79))

# A rib comes out of the floor, bends out into the room and goes into the ceiling.
static func rib(d, foot: Vector3, way: Vector3, turned: bool) -> void:
	const PARTS := 7
	var out := func(k: float) -> float: return 0.02 + 0.2 * sin(PI * clampf(k / PARTS, 0, 1))
	for k in PARTS:
		var lean := atan2(out.call(k + 1.0) - out.call(float(k)), H / PARTS)
		d.add(d.flat(0.2 - 0.02 * absf(k - 3), H / PARTS + 0.05, 0.2, turned), foot + way * (out.call(k + 0.5) - 0.05) + Vector3.UP * (k + 0.5) * H / PARTS, d.paint(BONE[k % 3], 0.0, "worn"), Vector3(0, 0, -lean * way.x) if turned else Vector3(lean * way.z, 0, 0))

# An eye in the wall that never shuts quite.
static func eye(d, at: Vector3, way: Vector3, turned: bool) -> void:
	var there := func(x: float, y: float, out: float) -> Vector3: return at + d.aside(x, turned) + Vector3.UP * y + way * out
	d.add(d.flat(1.0, 0.72, 0.134, turned), at, meat("8f6564")) # flatter than every swelling, or two sides lie in one place
	d.add(d.flat(0.62, 0.34, 0.24, turned), at, d.paint("d8cfb6", 0.4, "worn"))
	d.add(d.flat(0.4, 0.42, 0.25, turned), at, d.paint("cfc4a8", 0.4, "worn"))
	for k in 5: # bloodshot. Iris, pupil and lids are alive (bowels_life.gd)
		var turn: float = 0.5 + k * 1.3
		d.add(d.flat(0.13, 0.012, 0.2505, turned), there.call(cos(turn) * 0.19, sin(turn) * 0.1, 0.0), d.paint("a03028", 0.4, "worn"), way * turn * (1.0 if way.x + way.z > 0 else -1.0))
	d.lives.append(["eye", Vector2i(d.on.x, d.on.z), at, way, 1.0])
	for up: float in [-1, 1]: # the lids, bent round the ball
		for k: float in [-1, 0, 1]:
			d.add(d.flat(0.36, 0.17 if k else 0.2, 0.36 - 0.05 * absf(k), turned), there.call(k * 0.27, up * (0.25 - 0.09 * absf(k)), 0.0), meat("a57c72"), way * (k * up * (0.45 if turned else -0.45) * (1.0 if way.x + way.z > 0 else -1.0)))

# The inside of a chest: a spine along the ceiling, and a rib to each side of the spine.
static func ceiling(d, at: Vector3, cell: Vector2i, open: bool) -> void:
	d.add(Vector3(2, 0.25, 2), at + Vector3.UP * (H + 0.125), meat("7d5756", "sinew"))
	if not open:
		return
	var under := at + Vector3.UP * H
	var bone: Material = d.paint(BONE[posmod(cell.x + cell.y, 3)], 0.0, "worn")
	if posmod(cell.x, 4) == 0: # vertebrae
		for k: float in [-0.66, 0.0, 0.66]:
			d.add(Vector3(0.5, 0.3, 0.46), under + Vector3(0, -0.12, k), bone)
			d.add(Vector3(0.12, 0.3, 0.3), under + Vector3(0, -0.36, k + 0.05), bone, Vector3(0.35, 0, 0))
	elif posmod(cell.y, 2) == 0:
		d.add(Vector3(2.02, 0.24, 0.2), under + Vector3(0, -0.05 - 0.03 * (posmod(cell.x, 4) % 2), 0), bone)
	var tone: String = FLESH[posmod(cell.x * 3 + cell.y, 4)]
	for k in 4:
		var size: float = d.some(0.5, 1.1)
		d.add(Vector3(size, 0.12 + 0.055 * k + d.some(0.0, 0.045), size * d.some(0.7, 1.1)), under + Vector3(d.some(-0.45, 0.45), 0, d.some(-0.45, 0.45)), meat(tone), Vector3(0, d.some(-0.6, 0.6), 0))
	if d.rng.randf() < 0.16: # what drips from there has thickened
		for k in d.rng.randi_range(1, 3):
			d.lives.append(["slime", cell, under + Vector3(d.some(-0.6, 0.6), -0.1, d.some(-0.6, 0.6)), Vector3.RIGHT, 1.0])
			d.dangles(under + Vector3(d.some(-0.6, 0.6), 0, d.some(-0.6, 0.6)), 0.035 + 0.02 * k, d.some(0.3, 1.0), meat("9a8268"), 0.05)

static func organ(d, at: Vector3) -> void:
	var tone: String = ORGANS[d.rng.randi() % 4]
	d.add(Vector3(1.94, 0.62, 1.86), at + Vector3.UP * 0.31, meat(tone))
	d.add(Vector3(1.7, 0.42, 1.76), at + Vector3.UP * 0.78, meat(tone), Vector3(0, d.some(-0.06, 0.06), 0))
	d.add(Vector3(1.36, 0.24, 1.42), at + Vector3.UP * 1.07, meat(tone), Vector3(0, d.some(-0.2, 0.2), 0))
	for k in 7: # lobes
		var turn: float = TAU * k / 7 + d.some(-0.2, 0.2)
		d.add(Vector3(0.56, d.some(0.45, 0.8), 0.5), at + Vector3(cos(turn) * 0.72, d.some(0.34, 0.6), sin(turn) * 0.72), meat(ORGANS[k % 4] if k % 3 == 0 else tone), Vector3(d.some(-0.15, 0.15), -turn, d.some(-0.15, 0.15)))
	for k in 2: # a vessel over the top
		d.add(Vector3(1.6, 0.09, 0.1), at + Vector3(0, 1.17 - 0.01 * k, d.some(-0.4, 0.4)), meat("57465e"), Vector3(0, d.some(-0.8, 0.8), 0))

# Where enemies come out of the floor: a sore with a swollen rim.
static func sore(at: Vector3, turn: float) -> Array:
	var all := []
	var dice := Arena.seeded(hash(at))
	all.append([Transform3D(Basis(Vector3.UP, turn), at + Vector3.UP * 0.012), Vector3(1.0, 0.02, 1.3), Arena.matte(Color("0b0506"))])
	for k in 14:
		var way := TAU * k / 14
		var big := dice.randf_range(0.26, 0.4)
		all.append([Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3(-sin(way), 0, cos(way)), dice.randf_range(0.0, 0.5)), at + Basis(Vector3.UP, turn) * Vector3(cos(way) * 0.62, 0.05, sin(way) * 0.78)), Vector3(big, dice.randf_range(0.14, 0.26), big), meat(["8a5a50", "9a7a62", "7a5250"][k % 3])])
	for k in 3: # skin that tore, over the hole
		all.append([Transform3D(Basis(Vector3.UP, turn + dice.randf_range(-0.5, 0.5)), at + Vector3(0, 0.1 + 0.02 * k, dice.randf_range(-0.5, 0.5))), Vector3(1.3, 0.035, 0.08), meat("9a8268")])
	return all

# Flat enough to walk over.
static func clutter(d, at: Vector3) -> void:
	var spot: Vector3 = at + Vector3(d.some(-0.5, 0.5), 0, d.some(-0.5, 0.5))
	match d.rng.randi() % 5:
		0: # teeth that grew where no mouth is
			d.add(Vector3(0.62, 0.05, 0.5), spot + Vector3.UP * 0.02, meat("8a5a50"), Vector3(0, d.some(0, 3), 0))
			for k in 5:
				var tall: float = d.some(0.09, 0.2)
				d.add(Vector3(0.09, tall, 0.08), spot + Vector3(cos(k * 1.3) * 0.18, 0.03 + tall / 2, sin(k * 1.3) * 0.15), d.paint(BONE[k % 3], 0.0, "worn"), Vector3(d.some(-0.3, 0.3), k, d.some(-0.3, 0.3)))
		1, 2: # boils
			for k in 6:
				var big: float = d.some(0.1, 0.26)
				d.add(Vector3(big, big * 0.5, big), spot + Vector3(d.some(-0.4, 0.4), big * 0.18, d.some(-0.4, 0.4)), meat(["a08a60", "8d7062", "7a5a56"][k % 3]), Vector3(0, d.some(0, 3), 0))
		_: # a vein that lies on the floor
			var from := at + Vector3(-0.95, 0.03, d.some(-0.5, 0.5))
			for k in 4:
				var to := from + Vector3(0.5, 0, d.some(-0.2, 0.2))
				d.add(Vector3(0.58, 0.09, 0.13), (from + to) / 2, meat("57465e"), Vector3(0, -atan2(to.z - from.z, 0.5), 0))
				from = to

# A tusk that has grown through the floor.
static func tusk(d, at: Vector3) -> void:
	d.add(Vector3(0.9, 0.24, 0.9), at + Vector3.UP * 0.12, meat("8a5a50"))
	d.add(Vector3(0.62, 0.2, 0.62), at + Vector3.UP * 0.3, meat("7a5a56"), Vector3(0, 0.6, 0))
	var from := at + Vector3.UP * 0.2
	var lean := -0.2
	for k in 7:
		var long := 0.52 - 0.03 * k
		var turn := Basis(Vector3.BACK, lean)
		d.add(Vector3(0.34 - 0.04 * k, long + 0.08, 0.32 - 0.038 * k), from + turn * Vector3.UP * long / 2, d.paint(BONE[k % 3], 0.0, "worn"), Vector3(0, 0, lean))
		from += turn * Vector3.UP * long
		lean += 0.16

# --- The mouths ---

const LIPS := [[Vector3(2, 1.0, 1.0), Vector3(0, 3.5, 0), "946a67"], [Vector3(2, 0.17, 1.24), Vector3(0, 3.04, 0), "a3685f"], # the frame of a doorway (`hang` in shell.gd): [size, where, colour]
	[Vector3(0.123, 3.0, 1.163), Vector3(-0.9765, 1.5, 0), "8f6564"], [Vector3(0.123, 3.0, 1.163), Vector3(0.9765, 1.5, 0), "8f6564"],
	[Vector3(0.165, 1.1, 1.26), Vector3(-0.965, 0.75, 0), "a3685f"], [Vector3(0.165, 1.0, 1.28), Vector3(-0.965, 2.2, 0), "98615a"], [Vector3(0.165, 0.9, 1.27), Vector3(0.965, 0.6, 0), "98615a"], [Vector3(0.165, 1.2, 1.25), Vector3(0.965, 1.9, 0), "a3685f"],
	[Vector3(0.62, 0.16, 1.3), Vector3(-0.72, 2.9, 0), "a3685f"], [Vector3(0.62, 0.16, 1.3), Vector3(0.72, 2.9, 0), "98615a"], [Vector3(0.36, 0.17, 1.22), Vector3(-0.84, 2.75, 0), "98615a"], [Vector3(0.36, 0.17, 1.22), Vector3(0.84, 2.75, 0), "a3685f"]] # and the corners are round

static var jaws := {}

# A gum a metre tall that hangs from the lintel (up) or stands on the floor, or the teeth along the gum's edge. Scaled, so that the mouth gapes and shuts.
static func jaw(up: bool, teeth: bool) -> Mesh:
	if [up, teeth] not in jaws:
		var root := Node3D.new()
		var way := -1.0 if up else 1.0
		var dice := Arena.seeded(5 + int(up))
		if teeth:
			for row in 2: # a row before and a row behind the gum of the other jaw, and the teeth of one jaw stand in the gaps of the other
				for k in 6 - int(up):
					var x := (k - (5 - int(up)) / 2.0) * 0.32
					var long := dice.randf_range(0.42, 0.6) + 0.2 * float(k in [1, 4 - int(up)])
					var out := (row * 2 - 1) * 0.24
					for part in 3: # thick at the root, thin at the tip, and bent inwards
						root.add_child(Arena.mesh_box(Vector3(0.23 - 0.07 * part, long * 0.42, 0.2 - 0.055 * part), Paint.thing("worn", Color(["ded2ae", "cfc19a", "e6dcbd"][(k + row) % 3]), 0.0, 0.5, {edge = 0.0, stands = 0.0}), Vector3(x, way * long * (0.14 + 0.33 * part), out * (1.0 - 0.12 * part))))
		else:
			for b: Array in [[Vector3(1.86, 1.0, 0.42), 0.5, "6a3c3a"], [Vector3(1.84, 0.24, 0.78), 0.9, "a3685f"], [Vector3(1.7, 0.16, 0.86), 0.86, "ad7468"], [Vector3(1.8, 0.3, 0.6), 0.62, "8f5c55"], [Vector3(1.83, 0.34, 0.54), 0.3, "98615a"]]:
				root.add_child(Arena.mesh_box(b[0], meat(b[2]), Vector3(0, way * b[1], 0)))
		var whole := Arena.merge(root)
		jaws[[up, teeth]] = whole.mesh
		root.free()
	return jaws[[up, teeth]]

# --- The heart ---

static var alight := {} # what the heart is made of, and glows from the inside with every beat (bowels.gd)

# [the chambers below, the chambers above, the vessels]: what beats first, what beats after, and what holds the heart between the walls. From the middle of the cell on the floor.
static func heart() -> Array[MeshInstance3D]:
	var all: Array[MeshInstance3D] = []
	for part: Array in [
			[[Vector3(0.8, 0.95, 0.72), Vector3(0, 1.35, 0), "86423a", 0.1], [Vector3(0.62, 0.55, 0.58), Vector3(-0.12, 0.85, 0.02), "7c3a34", 0.25], [Vector3(0.36, 0.34, 0.36), Vector3(-0.22, 0.52, 0.02), "70342f", 0.35], [Vector3(0.5, 0.72, 0.6), Vector3(0.36, 1.42, 0.12), "7c3f3a", -0.12],
				[Vector3(0.18, 0.7, 0.2), Vector3(0.1, 1.3, 0.36), "a88a5a", 0.3], [Vector3(0.16, 0.6, 0.2), Vector3(-0.18, 1.2, -0.36), "a88a5a", -0.2], [Vector3(0.08, 0.9, 0.09), Vector3(-0.1, 1.25, 0.4), "57465e", 0.3]],
			[[Vector3(0.52, 0.42, 0.54), Vector3(-0.3, 1.98, 0.05), "8a4c44", 0.2], [Vector3(0.48, 0.4, 0.48), Vector3(0.32, 2.0, -0.05), "7c443e", -0.2]],
			[[Vector3(0.3, 0.8, 0.3), Vector3(0.02, 2.4, 0), "9a6a5c", 0.1], [Vector3(0.28, 0.7, 0.28), Vector3(-0.08, 3.0, 0.02), "9a6a5c", 0.22], [Vector3(0.26, 0.9, 0.26), Vector3(-0.16, 3.65, 0.02), "8f6258", 0.0], [Vector3(0.2, 0.7, 0.2), Vector3(0.3, 2.5, 0.1), "57465e", -0.3], [Vector3(0.18, 1.4, 0.18), Vector3(0.5, 3.3, 0.14), "57465e", -0.12],
				[Vector3(0.9, 0.17, 0.18), Vector3(-0.72, 2.05, 0.05), "57465e", 0.1], [Vector3(0.9, 0.17, 0.18), Vector3(0.74, 2.1, -0.05), "9a6a5c", -0.1], [Vector3(0.17, 0.17, 1.0), Vector3(0.1, 2.0, 0.65), "57465e", 0.0], [Vector3(0.17, 0.17, 1.0), Vector3(-0.1, 1.95, -0.65), "9a6a5c", 0.0], [Vector3(0.2, 0.5, 0.2), Vector3(-0.26, 0.22, 0.02), "57465e", 0.0]]]:
		var root := Node3D.new()
		for b: Array in part:
			if b[2] not in alight:
				alight[b[2]] = meat(b[2]).duplicate()
				alight[b[2]].emission = {"a88a5a": Color("b8894a"), "57465e": Color("5a3c78"), "9a6a5c": Color("a85a44"), "8f6258": Color("8a4a3a")}.get(b[2], Color("a80c12"))
			root.add_child(Arena.mesh_box(b[0], alight[b[2]], b[1]))
			root.get_child(-1).rotation.z = b[3]
		var whole := Arena.merge(root)
		root.remove_child(whole)
		root.free()
		all.append(whole)
	return all
