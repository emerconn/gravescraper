extends RefCounted
# What the bosses look like: their blocks, and what they wear. bodies.gd asks here for whoever is in BUILDS. They're bigger than
# anyone else, so they need more blocks, or you'd be looking at a few big cubes.

const Arena := preload("res://game/arena.gd")
const BUILDS := {
	boss = {chest = [Vector3(1.14, 0.8, 0.78), Vector3i(16, 11, 11)], head = [Vector3(0.42, 0.44, 0.44), Vector3i(10, 11, 10)], hips = [Vector3(0.7, 0.32, 0.54), Vector3i(10, 5, 8)],
		thigh = [Vector3(0.36, 0.42, 0.4), Vector3i(6, 7, 6)], shin = [Vector3(0.32, 0.38, 0.48), Vector3i(5, 7, 8)], arm = [Vector3(0.4, 0.46, 0.42), Vector3i(6, 7, 6)], hand = [Vector3(0.38, 0.62, 0.4), Vector3i(6, 10, 6)]},
}
const BONE := Color("cdbf9c")
const RAW := Color("6e1613")
const DEEP := Color("3c0a0a")
const STONE := Color("74776f")
const SLAB := [Vector3(1.0, 1.36, 0.17), Vector3i(16, 22, 3)]

# The colour of one block, or null for none. p: where it is in its part, -1 to 1 each way. The front is -z.
static func color(kind: String, part: String, c: Vector3i, d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	var p := (Vector3(c) + Vector3.ONE / 2) / Vector3(d) * 2 - Vector3.ONE
	match kind:
		"boss": return keeper(part, p, s, rng)
	return null

# Smooth lumps that are the same everywhere, for bruises and veins.
static func lump(p: Vector3, seed_of: float) -> float:
	return sin(p.x * 3.1 + seed_of) * sin(p.y * 3.7 + seed_of * 1.7 + 1) * sin(p.z * 3.3 + seed_of * 0.6 + 2)

static func flesh(p: Vector3, s: Dictionary, rng: RandomNumberGenerator, dirt := 0.0) -> Color:
	var l := lump(p * 1.6, s.stain.x)
	var skin: Color = s.skin
	if l > 0.3:
		skin = skin.lerp(Color("4a2c3c"), 0.5) # bruises
	elif l < -0.4:
		skin = skin.lerp(Color("4c1210"), 0.65)
	elif absf(sin(p.x * 6 + sin(p.y * 7 + s.ribs) * 1.4 + p.z * 3)) < 0.09:
		skin = skin.lerp(Color("3a2e44"), 0.45) # veins
	var mud := lump(p.rotated(Vector3.UP, 0.7) * 1.9, s.stain.y * 1.3 + 0.7) * 0.6 + 0.4 - p.y * 0.35
	if mud > 1.0 - dirt * 1.6 + rng.randf() * 0.12:
		skin = Color("2a2118").lerp(skin, 0.25)
	return skin

# --- The one that charges: it was buried with a church bell over its head and every cross they had in its back ---

static func keeper(part: String, p: Vector3, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	var x := absf(p.x)
	match part:
		"chest":
			var wide := lerpf(0.66, 1.0, smoothstep(-0.9, 0.25, p.y)) # narrow at the waist, all shoulders above
			var back := lerpf(0.55, 1.0, smoothstep(-0.8, 0.5, p.y))
			if pow(x / wide, 3) + pow(absf(p.z) / (back if p.z > 0 else 0.92), 3) + pow(maxf(p.y, 0), 6) * 0.35 > 1.02:
				return null
			if p.z < -0.5 and x < 0.07 and p.y < 0.75: # sewn shut once
				return Color("1c0f0c") if int((p.y + 1) * 9) % 2 else DEEP
			if p.z < -0.35 and p.x > 0.12 and x < 0.8 and p.y > -0.55 and p.y < 0.35: # and it didn't hold on this side
				return BONE * 0.85 if int((p.y + 1) * 5.5) % 2 else RAW
			if p.z < -0.5 and p.y > 0.25 and p.y < 0.36 or p.z < -0.5 and p.y < -0.1 and int((p.y + 1) * 5) % 2 and x < 0.55:
				return s.skin * 0.55
			return flesh(p, s, rng, 0.18 - p.y * 0.12) * (1.1 if p.y > 0.3 else 0.9)
		"head": # crushed flat by the bell: hardly any skin, no nose, and all teeth
			if pow(x, 3) + pow(absf(p.z), 3) + pow(absf(p.y), 4) > 1.35 or p.y < -0.3 and p.z > 0.5:
				return null
			if p.z < -0.78:
				if p.y > 0.0 and p.y < 0.42 and x > 0.16 and x < 0.7:
					return Color("080404")
				if p.y > -0.75 and p.y < -0.25: # a grin from ear to ear
					return Color("120505") if absf(p.y + 0.5) < 0.1 else Color("b5a77c") if int((p.x + 1) * 5) % 2 else Color("8f8058")
				if x < 0.14 and p.y > -0.2 and p.y < 0.2:
					return Color("160808")
			if p.z < -0.5 and p.y > -0.75 and p.y < -0.25:
				return Color("2a0808")
			return BONE * (0.52 + 0.16 * p.y) if lump(p * 1.1, 2.0) > -0.16 else Color("3d120f") if lump(p * 2.4, 0.4) > -0.2 else Color("5a1a14")
		"hips":
			if x > 0.8 and absf(p.z) > 0.75:
				return null
			return Color("241c14") if p.y > 0.3 else Color("2c2822")
		"thigh":
			if x > 0.6 and absf(p.z) > 0.6:
				return null
			return Color("2e2b26") if p.y > -0.4 - 0.4 * rng.randf() else flesh(p, s, rng, 0.35)
		"shin":
			if p.z < -0.35 and p.y > -0.35 or x > 0.7 and p.y > -0.3 and p.z > 0.75:
				return null
			if p.y < -0.72 and p.z < -0.7:
				return Color("1c1612") # nails
			return flesh(p, s, rng, 0.45)
		"arm":
			if x > 0.6 and absf(p.z) > 0.6:
				return null
			return flesh(p, s, rng, 0.08) * (1.12 if absf(p.y) < 0.4 else 0.92)
		"hand":
			var fist := p.y < -0.35
			if (x > 0.6 or absf(p.z) > 0.6) and not fist and absf(p.y + 0.1) < 0.3 or x > 0.7 and absf(p.z) > 0.7:
				return null
			if fist:
				if p.z < -0.6 and absf(fposmod(p.x * 2, 1.0) - 0.5) < 0.12:
					return DEEP
				return RAW * 0.8 if p.y < -0.62 and lump(p * 2.2, s.stain.x) > -0.12 else flesh(p, s, rng, 0.3) * 0.85
			return flesh(p, s, rng, 0.08)
	return null

# The gravestone chained to its right arm, as a part of its own (ram.gd). It says what it says on all of them.
static func gravestone() -> Dictionary:
	const LETTERS := ["###..#..###", "#.#..#..#.#", "###..#..###", "##...#..#..", "#.#..#..#.."]
	return sculpt("slab", SLAB[0], SLAB[1], func(p: Vector3, c: Vector3i, rng: RandomNumberGenerator) -> Variant:
		var y := -p.y # it's upside down while the arm hangs
		if y > 0.62 and Vector2(p.x, (y - 0.62) * 1.9).length() > 0.98 or absf(p.x) > 0.93 and absf(fmod(c.y * 7.3, 3)) < 1:
			return null
		var stone := STONE * (0.72 if rng.randf() < 0.1 else 1.0)
		if c.y > 17 and rng.randf() < 0.4 or rng.randf() < 0.05:
			stone = Color("4d5a38")
		if c.z == 2: # cut into its front
			var row := c.y - 6
			var at := c.x - 2
			if row >= 0 and row < 5 and at >= 0 and at < 11 and LETTERS[row][10 - at] == "#":
				return Color("1c1d1a")
			if c.y in [13, 14] and c.x > 2 and c.x < 13 and c.x % 4 != 0:
				return Color("3a3c36")
		return stone, {stuff = 3, root = Vector3.UP})

# A part of its own that isn't in bodies.gd, made once.
static var made := {}
static func sculpt(name: String, size: Vector3, d: Vector3i, painter: Callable, more := {}) -> Dictionary:
	const Gore := preload("res://game/gore.gd")
	if name not in made:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(name)
		var m := {size = size, dims = d, solid = PackedByteArray(), paint = PackedColorArray(), root = Vector3.ZERO}
		m.merge(more, true)
		m.solid.resize(d.x * d.y * d.z)
		m.paint.resize(m.solid.size())
		for i in m.solid.size():
			var c := Vector3i(i % d.x, i / d.x % d.y, i / (d.x * d.y))
			var paint: Variant = painter.call((Vector3(c) + Vector3.ONE / 2) / Vector3(d) * 2 - Vector3.ONE, c, rng)
			if paint != null:
				m.solid[i] = 1
				var shade := rng.randf_range(0.82, 1.12)
				m.paint[i] = Color(paint.r * shade, paint.g * shade, paint.b * shade)
		m.full = m.solid.count(1)
		m.mesh = Gore.mesh_of(Gore.arrays(Gore.snapshot(m, m.solid)))
		made[name] = m
	return made[name]

# --- What they wear. Boxes: [colour, size, middle, turn] ---

# half: -1 all of it, or only the left (0) or right (1) side, once it has split.
static func bell(half := -1) -> Array:
	var all := []
	var bronze := ["453b26", "4b4029", "3f3724", "3f4433"]
	const RINGS := [[-0.3, 0.4, 0.1], [-0.2, 0.37, 0.12], [-0.08, 0.33, 0.14], [0.06, 0.305, 0.14], [0.2, 0.28, 0.14], [0.31, 0.22, 0.1], [0.38, 0.13, 0.07]]
	for r: Array in RINGS:
		var n := 14
		for k in n:
			var a := (k + 0.5) * TAU / n
			var side := int(sin(a) > 0)
			if half >= 0 and side != half:
				continue
			var front := cos(a) < -0.86
			if front and r[0] > -0.1 and r[0] < 0.1 or front and r[0] > 0.1 and r[0] < 0.25 and side: # a hole to see through
				continue
			all.append([bronze[(k * 5 + int(r[0] * 40)) % 4 if (k * 5 + int(r[0] * 40)) % 4 >= 0 else 0], Vector3(TAU * r[1] / n * 1.12, r[2], 0.05), Vector3(sin(a) * r[1], r[0], cos(a) * r[1]), Vector3(0, a, 0)])
	if half < 1:
		all.append(["2c2a20", Vector3(0.06, 0.16, 0.06), Vector3(-0.05, 0.46, 0)])
		all.append(["2c2a20", Vector3(0.18, 0.05, 0.06), Vector3(0, 0.54, 0)])
	if half != 0:
		all.append(["2c2a20", Vector3(0.06, 0.16, 0.06), Vector3(0.05, 0.46, 0)])
	return all

# Every cross and railing they could find, driven into its back.
static func crosses() -> Array:
	var all := []
	for s: Array in [[-0.36, 0.42, 0.3, -0.35, 0.34, 0.95], [-0.08, 0.46, 0.36, -0.5, 0.08, 1.15], [0.24, 0.44, 0.34, -0.42, -0.2, 0.9], [0.42, 0.3, 0.3, -0.7, -0.5, 0.75], [-0.28, 0.12, 0.4, -1.0, 0.3, 0.7], [0.12, 0.1, 0.42, -1.15, -0.1, 0.8]]:
		var turn := Basis.from_euler(Vector3(-s[3], 0, s[4]))
		var from := Vector3(s[0], s[1], s[2])
		var long: float = s[5]
		var wood: String = ["3d2c1c", "4c3a26", "2f2418"][int(absf(s[0]) * 100) % 3]
		all.append([wood, Vector3(0.075, long, 0.06), from + turn * Vector3(0, long * 0.3, 0), turn.get_euler()])
		all.append([wood, Vector3(0.36, 0.075, 0.055), from + turn * Vector3(0, long * 0.56, 0.005), turn.get_euler()])
	for s: Array in [[-0.44, 0.2, 0.34, 0.8, 0.5], [0.0, 0.28, 0.4, 0.75, 0.0], [0.34, 0.08, 0.4, 1.1, -0.3], [-0.12, -0.12, 0.38, 1.3, 0.15]]:
		var turn := Basis.from_euler(Vector3(s[3], 0, s[4]))
		var from := Vector3(s[0], s[1], s[2])
		all.append(["26282b", Vector3(0.035, 0.7, 0.035), from + turn * Vector3(0, 0.22, 0), turn.get_euler()])
		all.append(["26282b", Vector3(0.08, 0.08, 0.05), from + turn * Vector3(0, 0.6, 0), turn.get_euler() + Vector3(0, 0, 0.78)])
	for k in 13: # a chain over one shoulder
		var t := k / 12.0
		all.append(["565b60", Vector3(0.1, 0.06, 0.045), Vector3(lerpf(-0.5, 0.36, t), lerpf(0.36, -0.3, t), -0.4 - sin(t * PI) * 0.03), Vector3(0, 0, -0.65 + (0.7 if k % 2 else 0.0))])
	return all

# What holds the stone on.
static func shackles() -> Array:
	var all := []
	for y: float in [-0.12, 0.1]:
		for side: float in [-1, 1]:
			all.append(["565b60", Vector3(0.05, 0.07, 0.62), Vector3(side * 0.225, y, 0.06)])
		all.append(["565b60", Vector3(0.5, 0.07, 0.05), Vector3(0, y, -0.225)])
		all.append(["6a7076", Vector3(0.5, 0.07, 0.05), Vector3(0, y, 0.385)])
	return all
