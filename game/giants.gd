extends RefCounted
# What the bosses look like: their blocks, and what they wear. bodies.gd asks here for whoever is in BUILDS. They're bigger than
# anyone else, so they need more blocks, or you'd be looking at a few big cubes.

const Arena := preload("res://game/arena.gd")
const BUILDS := {
	boss = {chest = [Vector3(1.14, 0.8, 0.78), Vector3i(16, 11, 11)], head = [Vector3(0.42, 0.44, 0.44), Vector3i(10, 11, 10)], hips = [Vector3(0.7, 0.32, 0.54), Vector3i(10, 5, 8)],
		thigh = [Vector3(0.36, 0.42, 0.4), Vector3i(6, 7, 6)], shin = [Vector3(0.32, 0.38, 0.48), Vector3i(5, 7, 8)], arm = [Vector3(0.4, 0.46, 0.42), Vector3i(6, 7, 6)], hand = [Vector3(0.38, 0.62, 0.4), Vector3i(6, 10, 6)]},
	hurler = {chest = [Vector3(1.12, 0.84, 0.86), Vector3i(16, 12, 12)], head = [Vector3(0.4, 0.44, 0.42), Vector3i(10, 11, 10)], hips = [Vector3(0.74, 0.32, 0.58), Vector3i(10, 5, 8)],
		thigh = [Vector3(0.36, 0.42, 0.4), Vector3i(6, 7, 6)], shin = [Vector3(0.3, 0.38, 0.46), Vector3i(5, 7, 8)], arm = [Vector3(0.36, 0.48, 0.38), Vector3i(6, 8, 6)], hand = [Vector3(0.34, 0.6, 0.36), Vector3i(6, 10, 6)]},
}
const BONE := Color("cdbf9c")
const RAW := Color("571110")
const DEEP := Color("3c0a0a")
const STONE := Color("74776f")
const SLAB := [Vector3(1.0, 1.36, 0.17), Vector3i(16, 22, 3)]

# The colour of one block, or null for none. p: where it is in its part, -1 to 1 each way. The front is -z.
static func color(kind: String, part: String, c: Vector3i, d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	var p := (Vector3(c) + Vector3.ONE / 2) / Vector3(d) * 2 - Vector3.ONE
	match kind:
		"boss": return keeper(part, p, s, rng)
		"hurler": return butcher(part, p, s, rng)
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

# --- The one that throws: a butcher with somebody else's arms, and a sack over what's left of its face ---

static func butcher(part: String, p: Vector3, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	var x := absf(p.x)
	match part:
		"chest": # more belly than chest
			var wide := lerpf(1.0, 0.82, smoothstep(-0.2, 0.9, p.y))
			var front := lerpf(1.0, 0.72, smoothstep(-0.3, 0.8, p.y)) if p.z < 0 else 0.86
			if pow(x / wide, 3) + pow(absf(p.z) / front, 3) + pow(absf(p.y), 7) * 0.3 > 1.02:
				return null
			if x > 0.62 and absf(p.y + 0.12) < 0.42 and absf(Vector2(p.y + 0.12, p.z * 0.9).length() - 0.36) < 0.09: # where the other pair was sewn on
				return Color("140c0a") if int((p.y + p.z * 2 + 3) * 9) % 2 else DEEP
			if absf(p.y - 0.42 + p.x * 0.18) < 0.05 and p.z < 0 or absf(p.x * 0.6 + p.y - 0.1) < 0.045 and p.z > 0:
				return Color("140c0a") if int((p.x + 1) * 9) % 2 else RAW
			return flesh(p, s, rng, 0.1) * (1.08 if p.y > 0.5 or p.z < -0.6 else 0.94)
		"head": # split from the brow to the chin, and full of teeth all the way
			if pow(x, 3) + pow(absf(p.z), 3) + pow(absf(p.y), 4) > 1.4:
				return null
			if p.z < -0.55 and p.y < 0.62:
				var gape := 0.2 + 0.16 * sin((p.y + 1) * 1.9)
				if x < gape:
					return null if p.z < -0.75 else Color("1c0405")
				if x < gape + 0.22 and p.z < -0.75:
					return Color("b9ab80") if int((p.y + 1) * 5) % 2 else Color("3a0808")
			if p.z < -0.75 and x > 0.55 and x < 0.92 and p.y > 0.1 and p.y < 0.45:
				return Color("080404")
			return Color("5a1a14") if lump(p * 2, 1.0) < -0.25 else s.skin * (0.8 + 0.1 * p.y)
		"hips":
			if x > 0.82 and absf(p.z) > 0.78:
				return null
			return Color("1c120c") if p.y > 0.2 else Color("2a2622")
		"thigh":
			if x > 0.62 and absf(p.z) > 0.62:
				return null
			return Color("26221e") if p.y > -0.5 else Color("1c1814")
		"shin":
			if p.z < -0.35 and p.y > -0.4 or x > 0.7 and p.y > -0.4 and p.z > 0.75:
				return null
			return Color("161310") if p.y < 0.35 else Color("26221e") # boots
		"arm":
			if x > 0.62 and absf(p.z) > 0.62:
				return null
			if p.y > 0.55 and p.y < 0.8:
				return Color("140c0a") if int((p.x + p.z + 2) * 6) % 2 else RAW
			return flesh(p, s, rng, 0.05)
		"hand":
			var fist := p.y < -0.4
			if (x > 0.62 or absf(p.z) > 0.62) and not fist and p.y < 0.2 or x > 0.72 and absf(p.z) > 0.72:
				return null
			if p.y < 0.25 - 0.3 * lump(p * 2, s.stain.x): # up to the wrists in it
				return Color("2b0807") if lump(p * 3, 0.3) > -0.25 else Color("430d0b")
			return flesh(p, s, rng, 0.05)
	return null

# --- What they wear. Boxes: [colour, size, middle, turn] ---

static func sack() -> Array:
	var cloth := ["6e5f42", "615339", "786848"]
	var all := []
	for k in 5: # it bulges, and is tied at the neck
		var w: float = [0.4, 0.5, 0.53, 0.48, 0.34][k]
		all.append([cloth[k % 3], Vector3(w, 0.12, w), Vector3(0.012 * (k % 2), -0.2 + k * 0.112, 0.01), Vector3(0, 0.12 * (k - 2), 0)])
	all.append(["54472f", Vector3(0.18, 0.12, 0.16), Vector3(0.05, 0.33, 0.04), Vector3(0.2, 0, 0.5)])
	all.append(["241a10", Vector3(0.47, 0.05, 0.47), Vector3(0, -0.19, 0.01)])
	for side: float in [-1, 1]:
		all.append(["070404", Vector3(0.15, 0.11, 0.03), Vector3(side * 0.105, 0.055, -0.262), Vector3(0, 0, side * -0.25)])
		all.append(["200605", Vector3(0.05, 0.2, 0.032), Vector3(side * 0.12, -0.08, -0.262)]) # it cries that
	for k in 7: # where its mouth should be, it's sewn shut
		all.append(["150c08", Vector3(0.016, 0.075, 0.03), Vector3((k - 3) * 0.05, -0.125 - absf(k - 3.0) * -0.008, -0.27), Vector3(0, 0, (k % 3 - 1) * 0.3)])
	all.append(["2c0807", Vector3(0.36, 0.022, 0.03), Vector3(0, -0.12, -0.266)])
	return all

static func apron() -> Array:
	var all := [["20160f", Vector3(0.74, 0.66, 0.035), Vector3(0, -0.16, -0.44)], ["20160f", Vector3(0.42, 0.24, 0.035), Vector3(0, 0.26, -0.4), Vector3(0.12, 0, 0)], ["180f0a", Vector3(0.62, 0.34, 0.03), Vector3(0, -0.6, -0.4), Vector3(0.15, 0, 0)],
		["300908", Vector3(0.3, 0.36, 0.04), Vector3(0.12, -0.14, -0.445)], ["250706", Vector3(0.16, 0.5, 0.04), Vector3(-0.18, -0.22, -0.445)], ["3a0b0a", Vector3(0.09, 0.22, 0.042), Vector3(-0.02, 0.02, -0.446)], ["3a0b0a", Vector3(0.12, 0.13, 0.042), Vector3(-0.08, 0.24, -0.42)], ["250706", Vector3(0.4, 0.12, 0.034), Vector3(0.05, -0.66, -0.41), Vector3(0.15, 0, 0)],
		["180f0a", Vector3(0.06, 0.5, 0.03), Vector3(-0.3, 0.3, -0.36), Vector3(0.3, 0, -0.5)], ["180f0a", Vector3(0.06, 0.5, 0.03), Vector3(0.3, 0.3, -0.36), Vector3(0.3, 0, 0.5)]]
	for k in 11:
		all.append(["565b60", Vector3(0.085, 0.05, 0.04), Vector3(-0.46 + k * 0.092, 0.05 - absf(k - 5.0) * -0.012 - 0.04 * sin(k * 0.62), -0.475 + absf(k - 5.0) * 0.012), Vector3(0, 0, 0.0 if k % 2 else 0.9)])
	return all

# Hooks through its back, and what still hangs on them.
static func hooks() -> Array:
	var all := []
	for s: Array in [[-0.34, 0.2], [0.0, 0.3], [0.33, 0.16], [-0.16, -0.2], [0.2, -0.24]]: # through the skin
		all.append(["565b60", Vector3(0.035, 0.34, 0.035), Vector3(s[0], s[1] - 0.02, 0.42), Vector3(0.1, 0, s[0] * 0.4)])
		all.append(["8a9298", Vector3(0.035, 0.035, 0.16), Vector3(s[0], s[1] - 0.18, 0.47)])
		all.append(["8a9298", Vector3(0.035, 0.13, 0.035), Vector3(s[0], s[1] - 0.13, 0.55)])
		if s[1] > 0.1:
			all.append(["4a1613", Vector3(0.13, 0.4, 0.12), Vector3(s[0], s[1] - 0.36, 0.54), Vector3(0, s[0] * 2, 0.1)])
			all.append(["8a7a64", Vector3(0.06, 0.16, 0.06), Vector3(s[0], s[1] - 0.62, 0.54)])
	return all

static func hook() -> Array:
	return [["6a7076", Vector3(0.05, 0.05, 0.3), Vector3(0, 0, 0.02)], ["8a9298", Vector3(0.05, 0.2, 0.05), Vector3(0, -0.09, -0.14)], ["8a9298", Vector3(0.05, 0.05, 0.16), Vector3(0, -0.19, -0.09)], ["aab2b8", Vector3(0.035, 0.12, 0.035), Vector3(0, -0.14, -0.02), Vector3(0.3, 0, 0)], ["4a0c0b", Vector3(0.055, 0.07, 0.055), Vector3(0, -0.19, -0.12)]]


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
