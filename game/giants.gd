extends RefCounted
# What the bosses look like: the blocks, and what the bosses wear. bodies.gd asks here for every kind in BUILDS. Bosses are bigger than
# any other enemy, so bosses need more blocks, or the player would be looking at a few big cubes.

const Arena := preload("res://game/arena.gd")
const Gore := preload("res://game/gore.gd")
const Tint := preload("res://game/tint.gd")
const BUILDS := {
	boss = {chest = [Vector3(1.14, 0.8, 0.78), Vector3i(16, 11, 11)], head = [Vector3(0.42, 0.44, 0.44), Vector3i(15, 16, 15)], hips = [Vector3(0.7, 0.32, 0.54), Vector3i(10, 5, 8)],
		thigh = [Vector3(0.36, 0.42, 0.4), Vector3i(6, 7, 6)], shin = [Vector3(0.32, 0.38, 0.48), Vector3i(5, 7, 8)], arm = [Vector3(0.4, 0.46, 0.42), Vector3i(6, 7, 6)], hand = [Vector3(0.38, 0.62, 0.4), Vector3i(6, 10, 6)]},
	hurler = {chest = [Vector3(1.12, 0.84, 0.86), Vector3i(16, 12, 12)], head = [Vector3(0.4, 0.44, 0.42), Vector3i(15, 16, 15)], hips = [Vector3(0.74, 0.32, 0.58), Vector3i(10, 5, 8)],
		thigh = [Vector3(0.36, 0.42, 0.4), Vector3i(6, 7, 6)], shin = [Vector3(0.3, 0.38, 0.46), Vector3i(5, 7, 8)], arm = [Vector3(0.36, 0.48, 0.38), Vector3i(6, 8, 6)], hand = [Vector3(0.34, 0.6, 0.36), Vector3i(6, 10, 6)]},
	tailor = {chest = [Vector3(0.66, 0.84, 0.44), Vector3i(14, 18, 10)], head = [Vector3(0.34, 0.46, 0.38), Vector3i(15, 20, 16)], hips = [Vector3(0.5, 0.32, 0.4), Vector3i(10, 6, 8)],
		thigh = [Vector3(0.2, 0.42, 0.23), Vector3i(4, 8, 5)], shin = [Vector3(0.18, 0.38, 0.42), Vector3i(4, 8, 9)], arm = [Vector3(0.18, 0.46, 0.2), Vector3i(4, 9, 4)], hand = [Vector3(0.19, 0.64, 0.2), Vector3i(4, 13, 4)]},
}
const BONE := Color("cdbf9c")
const RAW := Color("571110")
const DEEP := Color("3c0a0a")
const STONE := Color("74776f")
const SLAB := [Vector3(1.0, 1.36, 0.17), Vector3i(16, 22, 3)]

# The colour of one block, or null for none. p: where the block is in the part, -1 to 1 each way. The front is -z.
static func color(kind: String, part: String, c: Vector3i, d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	var p := (Vector3(c) + Vector3.ONE / 2) / Vector3(d) * 2 - Vector3.ONE
	match kind:
		"boss": return keeper(part, p, s, rng)
		"hurler": return butcher(part, p, s, rng)
		"tailor": return tailor(part, p, s, rng)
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

# --- The ram, which charges: the ram was buried with a church bell over the head and every cross there was in the back ---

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
			if p.z < -0.35 and p.x > 0.12 and x < 0.8 and p.y > -0.55 and p.y < 0.35: # and the seam didn't hold on this side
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

# The gravestone chained to the ram's right arm, as a separate part (ram.gd). The letters are the same on every ram.
static func gravestone() -> Dictionary:
	const LETTERS := ["###..#..###", "#.#..#..#.#", "###..#..###", "##...#..#..", "#.#..#..#.."]
	return sculpt("slab", SLAB[0], SLAB[1], func(p: Vector3, c: Vector3i, rng: RandomNumberGenerator) -> Variant:
		var y := -p.y # the stone is upside down while the arm hangs
		if y > 0.62 and Vector2(p.x, (y - 0.62) * 1.9).length() > 0.98 or absf(p.x) > 0.93 and absf(fmod(c.y * 7.3, 3)) < 1:
			return null
		var stone := STONE * (0.72 if rng.randf() < 0.1 else 1.0)
		if c.y > 17 and rng.randf() < 0.4 or rng.randf() < 0.05:
			stone = Color("4d5a38")
		if c.z == 2: # cut into the front of the stone
			var row := c.y - 6
			var at := c.x - 2
			if row >= 0 and row < 5 and at >= 0 and at < 11 and LETTERS[row][10 - at] == "#":
				return Color("1c1d1a")
			if c.y in [13, 14] and c.x > 2 and c.x < 13 and c.x % 4 != 0:
				return Color("3a3c36")
		return stone, {stuff = 3, root = Vector3.UP})

# A separate part that isn't in bodies.gd, made once.
static var made := {}
static var ahead := false # while the game loads: the parts are made on other threads, and nobody waits for the parts
static func sculpt(name: String, size: Vector3, d: Vector3i, painter: Callable, more := {}) -> Dictionary:
	if ahead and name not in made:
		Gore.later(work_out.bind(name, size, d, painter, more), func(m: Dictionary) -> void: keep(name, m))
		return {mesh = null}
	if name not in made:
		keep(name, Gore.alone(work_out.bind(name, size, d, painter, more)))
	return made[name]

static func keep(name: String, m: Dictionary) -> void:
	if name not in made:
		m.mesh = Gore.mesh_of(m.arrays)
		m.erase("arrays")
		made[name] = m

# Goes through `later` or `alone`, like everything that paints.
static func work_out(name: String, size: Vector3, d: Vector3i, painter: Callable, more: Dictionary) -> Dictionary:
	var rng := Arena.seeded(hash(name))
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
			m.paint[i] = Color(paint.r * shade, paint.g * shade, paint.b * shade, Tint.WET if m.has("wet") else Tint.DRY if m.get("stuff", 3) else paint.a if paint.a == Tint.BONE else Tint.guess(paint))
	m.full = m.solid.count(1)
	m.arrays = Gore.arrays(Gore.snapshot(m, m.solid))
	return m

# The biggest parts, on other threads while the game loads, because each part takes too long to make at the moment of use.
static func make_all() -> void:
	ahead = true
	choir()
	sack()
	for part: String in ["chest", "head", "jaw", "palm", "finger", "tip", "fore0", "fore1", "upper0", "upper1", "thigh0", "thigh1", "shin0", "shin1", "hips"]:
		titan(part)
	ahead = false

# Everything the Choir is made of.
static func choir() -> Array:
	return range(3).map(knot) + [eyeball(), lid(true), lid(false)] + range(4).map(func(k: int) -> Dictionary: return {mesh = limb_mesh(k > 1, k % 2)})

# --- The hurler, which throws: a butcher with another man's arms, and a sack over what's left of the face ---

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
			if p.y < 0.25 - 0.3 * lump(p * 2, s.stain.x): # up to the wrists in blood
				return Color("2b0807") if lump(p * 3, 0.3) > -0.25 else Color("430d0b")
			return flesh(p, s, rng, 0.05)
	return null

# --- The tailor of the dead: thin, polite, in a coat sewn from the skins of many people, with a doll's face of porcelain ---

const HIDES := ["7d5f4b", "5f5046", "8b7257", "54403f", "94806c", "4c4a44", "6f4f3c"]
const CHINA := Color("c9c2b2")

# One patch of the coat, with a seam all around. across: which way around the body, high: how high.
static func patch(across: float, high: float) -> Color:
	var at := Vector2(across * 1.9 + floorf(high * 2.3) * 0.37, high * 2.3)
	var cell := at.floor()
	var off := at - cell
	if minf(off.x, off.y) < 0.13:
		return Color("120b09") if int((across + high) * 23) % 2 else Color("3a1512") # thread, and what the thread pulls together
	return Color(HIDES[posmod(int(cell.x) * 3 + int(cell.y) * 5, HIDES.size())]) * 0.62

static func tailor(part: String, p: Vector3, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	var x := absf(p.x)
	match part:
		"chest":
			var wide := lerpf(0.68, 1.0, smoothstep(-0.7, 0.7, p.y)) # a waist, and padded shoulders
			if pow(x / wide, 3.4) + pow(absf(p.z) / lerpf(0.75, 1.0, smoothstep(-0.6, 0.6, p.y)), 3) > 1.05:
				return null
			if p.z < -0.45 and x < 0.3 - 0.12 * p.y: # a waistcoat, with buttons of bone
				if x < 0.09 and int((p.y + 1) * 9) % 3 == 1:
					return Color("b9ad8c")
				return Color("4a1014") if int((p.x + 1) * 13) % 2 else Color("38090d")
			return patch(p.x + p.z, p.y)
		"head":
			if pow(x, 2.6) + pow(absf(p.z), 2.8) + pow(absf(p.y), 3.4) > 1.2 or p.y < -0.6 and p.z > 0.2:
				return null
			if p.z > -0.35: # hair, combed flat with a parting
				return Color("0c0908") if absf(p.x + 0.35) < 0.07 and p.y > 0.6 else Color("17110e") * rng.randf_range(0.8, 1.3)
			if p.y > 0.72:
				return Color("17110e")
			if Vector2((x - 0.42) * 1.0, (p.y - 0.12) * 1.3).length() < 0.3: # buttons for eyes, with four holes
				var hole := Vector2(absf(x - 0.42) - 0.09, absf(p.y - 0.12) - 0.08).length() < 0.07
				return Color("050303") if hole else Color("1b1512")
			if p.z < -0.6 and absf(p.y + 0.5 - 0.2 * x * x) < 0.05 and x < 0.62: # a smile, sewn shut
				return Color("5a0f10")
			if p.z < -0.6 and absf(p.y + 0.5 - 0.2 * x * x) < 0.13 and x < 0.6 and int((p.x + 1) * 9) % 2:
				return Color("140c0a")
			if x > 0.5 and x < 0.85 and absf(p.y + 0.18) < 0.16: # painted cheeks
				return CHINA.lerp(Color("8c2f33"), 0.55)
			if absf(sin(p.x * 5 + sin(p.y * 4) * 2)) < 0.05: # cracks
				return CHINA * 0.45
			return CHINA * (0.94 + 0.06 * p.y)
		"hips":
			return null if x > 0.85 and absf(p.z) > 0.75 else patch(p.x + p.z, p.y * 0.4 - 1.5)
		"thigh", "shin":
			if part == "shin" and p.z < -0.2 and p.y > -0.55 or x > 0.7 and absf(p.z) > 0.8:
				return null
			if part == "shin" and p.y < -0.55: # polished shoes, long and pointed
				return null if p.z < -0.75 and x > 0.55 else Color("0d0b0c") if p.y > -0.85 else Color("2a1c12")
			return Color("26262b") if int((p.x + 1) * 4.1 + (p.z + 1) * 3.1) % 2 else Color("15151a") # pinstripes
		"arm":
			return null if x > 0.7 and absf(p.z) > 0.7 else patch(p.x + p.z * 0.7 + 3.0, p.y * 0.8)
		"hand":
			if p.y > 0.15:
				return null if x > 0.75 and absf(p.z) > 0.75 else patch(p.x + p.z + 5.0, p.y * 0.7)
			if p.y > 0.0:
				return Color("a9a28f") # a cuff, once white
			if p.y < -0.75: # thimbles
				return null if x > 0.5 and absf(p.z) > 0.5 else Color("7d8288")
			return null if (x > 0.62 or absf(p.z) > 0.62) and p.y > -0.35 else flesh(p, s, rng, 0.0).lerp(Color("a99f92"), 0.6)
	return null

# The tails of the coat, down to the calves, with a pocket from which a doll looks out.
static func tails() -> Array:
	var all := []
	for k in 9:
		var a := lerpf(-2.35, 2.35, k / 8.0)
		for row in 3:
			var out := 0.25 + 0.05 * row
			all.append([patch(k * 0.31, row * 0.5 + 2.0), Vector3(0.17, 0.26, 0.03), Vector3(sin(a) * out, -0.2 - row * 0.24, cos(a) * out * 0.85), Vector3(-0.14 * cos(a), a, 0)])
	for side: float in [-1, 1]:
		all.append(["2c2019", Vector3(0.18, 0.16, 0.04), Vector3(side * 0.31, -0.24, -0.05), Vector3(0, side * 1.4, 0)])
		all.append([["a08a6e", "82837c"][int(side > 0)], Vector3(0.07, 0.08, 0.07), Vector3(side * 0.335, -0.13, -0.05)])
		all.append([["6e2626", "3f4a68"][int(side > 0)], Vector3(0.04, 0.13, 0.04), Vector3(side * 0.36, -0.17, -0.12), Vector3(0.5, 0, side * 0.6)])
	return all

# What a tailor needs: the tape around the neck, spools across the back, a cushion full of pins on the arm.
static func kit() -> Array:
	var all := []
	for side: float in [-1, 1]:
		for k in 8:
			all.append([["b8a23c", "a8902f"][k % 2], Vector3(0.055, 0.085, 0.014), Vector3(side * (0.13 + 0.012 * k), 0.4 - k * 0.083, -0.24 - 0.012 * sin(k * 0.8)), Vector3(0.05, 0, side * 0.12)])
			all.append(["1a1610", Vector3(0.03, 0.01, 0.018), Vector3(side * (0.13 + 0.012 * k), 0.42 - k * 0.083, -0.241 - 0.012 * sin(k * 0.8)), Vector3(0.05, 0, side * 0.12)])
	all.append(["b8a23c", Vector3(0.34, 0.05, 0.05), Vector3(0, 0.44, -0.05)])
	all.append(["3b2a1a", Vector3(0.62, 0.045, 0.06), Vector3(0, 0.12, 0.25), Vector3(0, 0, 0.32)])
	for k in 5:
		var at := Vector3(-0.24 + k * 0.12, 0.05 + k * 0.04 + 0.1, 0.27)
		all.append([["c8b98a", "1d1a18", "27402f", "2b3358", "8a8f96"][k], Vector3(0.085, 0.14, 0.085), at, Vector3(0, 0.4, 0.32)])
		for end: float in [-1, 1]:
			all.append(["4c3a26", Vector3(0.11, 0.025, 0.11), at + Vector3(-0.026 * end, 0.078 * end, 0), Vector3(0, 0.4, 0.32)])
	return all

static func cushion() -> Array:
	var all := [["6e1216", Vector3(0.13, 0.1, 0.13), Vector3.ZERO], ["8a1a1e", Vector3(0.09, 0.13, 0.09), Vector3.ZERO]]
	for k in 9:
		var a := k * 2.4
		var out := Vector3(sin(a) * 0.05, 0.08, cos(a) * 0.05)
		all.append(["aab2b8", Vector3(0.007, 0.09, 0.007), out, Vector3(cos(a) * 0.4, 0, -sin(a) * 0.4)])
		all.append([["d8d0c0", "b8a23c", "2b3358"][k % 3], Vector3.ONE * 0.018, out * 1.6, Vector3.ZERO])
	return all

# As long as a lance, with an eye that a rope goes through.
static func needle() -> Array:
	var all := []
	for k in 7:
		var thick := lerpf(0.045, 0.012, k / 6.0)
		all.append([Arena.Paint.thing("steel", Color(["5d666d", "6b757d"][k % 2]), 0.8, 0.35), Vector3(thick, 0.21, thick), Vector3(0, -0.3 - k * 0.2, 0)])
	var steel := Arena.Paint.thing("steel", Color("6b757d"), 0.8, 0.35)
	all.append_array([[steel, Vector3(0.02, 0.16, 0.05), Vector3(-0.022, -0.1, 0)], [steel, Vector3(0.02, 0.16, 0.05), Vector3(0.022, -0.1, 0)], [steel, Vector3(0.06, 0.03, 0.05), Vector3(0, -0.02, 0)]])
	return all

static func shears() -> Array:
	var all := []
	for side: float in [-1, 1]:
		all.append(["8a9298", Vector3(0.045, 0.62, 0.02), Vector3(side * 0.09, -0.5, 0.012 * side), Vector3(0, 0, side * 0.2)])
		all.append(["c2cad0", Vector3(0.012, 0.6, 0.012), Vector3(side * 0.065, -0.5, 0.012 * side), Vector3(0, 0, side * 0.2)])
		all.append(["2c2420", Vector3(0.12, 0.04, 0.04), Vector3(side * 0.07, -0.02, 0)])
		all.append(["2c2420", Vector3(0.04, 0.14, 0.04), Vector3(side * 0.12, -0.08, 0)])
	all.append(["565b60", Vector3(0.05, 0.05, 0.06), Vector3(0, -0.2, 0)])
	return all

# --- What the bosses wear. Boxes: [colour, size, middle, turn] ---

# Over the hurler's head, and hollow: shoot a hole in the sack and the player sees the head inside. The sack bulges, and is tied at the neck.
static func sack() -> Dictionary:
	const FORM := [[-0.36, 0.22], [-0.24, 0.265], [-0.19, 0.245], [-0.1, 0.27], [0.04, 0.285], [0.16, 0.27], [0.25, 0.2], [0.29, 0.1], [0.36, 0.09]] # how high, and how wide there
	return sculpt("sack", Vector3(0.56, 0.7, 0.56), Vector3i(17, 21, 17), func(p: Vector3, c: Vector3i, rng: RandomNumberGenerator) -> Variant:
		var q := p * Vector3(0.28, 0.35, 0.28)
		var wide := 0.0
		for k in FORM.size() - 1:
			if q.y >= FORM[k][0] and q.y <= FORM[k + 1][0]:
				wide = lerpf(FORM[k][1], FORM[k + 1][1], (q.y - FORM[k][0]) / (FORM[k + 1][0] - FORM[k][0]))
		if q.y > 0.27: # the end of the sack flops over
			q.x -= 0.05
		if pow(absf(q.x) / wide, 3) + pow(absf(q.z) / wide, 3) > 1.05 or absf(q.x) < 0.2 and absf(q.z) < 0.21 and q.y < 0.225:
			return null
		var side := absf(q.x)
		if q.z < -0.17:
			if absf(side - 0.105) < 0.066 and absf(q.y - 0.055) < 0.045:
				return null # the hurler looks out through two holes
			if absf(side - 0.105) < 0.09 and absf(q.y - 0.055) < 0.075:
				return Color("2c2114")
			if absf(side - 0.12) < 0.028 and q.y < 0.0 and q.y > -0.17 - 0.04 * (c.x % 2): # the hurler cries blood
				return Color("3a0906")
			if absf(q.y + 0.115) < 0.018 and side < 0.17 or side < 0.18 and absf(q.y + 0.115) < 0.055 and c.x % 3 == 2: # where the mouth should be, the sack is sewn shut
				return Color("150c08") if c.x % 3 == 2 else Color("2c0807")
		if absf(q.y + 0.2) < 0.02:
			return Color("241a10")
		if q.y < -0.22 and rng.randf() < 0.45:
			return Color("36100b")
		var fold := sin(atan2(q.x, q.z) * 9 + q.y * 6)
		return [Color("6e5f42"), Color("615339"), Color("786848")][c.y / 3 % 3] * (0.72 if fold < -0.55 else 1.0) * rng.randf_range(0.9, 1.05), {stuff = Gore.LINEN})

static func apron() -> Array:
	var all := [["20160f", Vector3(0.74, 0.66, 0.035), Vector3(0, -0.16, -0.44)], ["20160f", Vector3(0.42, 0.24, 0.035), Vector3(0, 0.26, -0.4), Vector3(0.12, 0, 0)], ["180f0a", Vector3(0.62, 0.34, 0.03), Vector3(0, -0.6, -0.4), Vector3(0.15, 0, 0)],
		["300908", Vector3(0.3, 0.36, 0.04), Vector3(0.12, -0.14, -0.445)], ["250706", Vector3(0.16, 0.5, 0.04), Vector3(-0.18, -0.22, -0.445)], ["3a0b0a", Vector3(0.09, 0.22, 0.042), Vector3(-0.02, 0.02, -0.446)], ["3a0b0a", Vector3(0.12, 0.13, 0.042), Vector3(-0.08, 0.24, -0.42)], ["250706", Vector3(0.4, 0.12, 0.034), Vector3(0.05, -0.66, -0.41), Vector3(0.15, 0, 0)],
		["180f0a", Vector3(0.06, 0.5, 0.03), Vector3(-0.3, 0.3, -0.36), Vector3(0.3, 0, -0.5)], ["180f0a", Vector3(0.06, 0.5, 0.03), Vector3(0.3, 0.3, -0.36), Vector3(0.3, 0, 0.5)]]
	for k in 11:
		all.append(["565b60", Vector3(0.085, 0.05, 0.04), Vector3(-0.46 + k * 0.092, 0.05 - absf(k - 5.0) * -0.012 - 0.04 * sin(k * 0.62), -0.475 + absf(k - 5.0) * 0.012), Vector3(0, 0, 0.0 if k % 2 else 0.9)])
	return all

# Hooks through the hurler's back, and what still hangs on the hooks.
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


# Everything the bosses wear, so nothing has to be put together in the middle of a fight.
static func wear() -> Dictionary:
	return {bell = bell(), bell0 = bell(0), bell1 = bell(1), crosses = crosses(), shackles = shackles(), apron = apron(), hooks = hooks(), hook = hook(), girders = girders(), heart = heart(), nerve = nerve(), tails = tails(), kit = kit(), cushion = cushion(), needle = needle(), shears = shears()}

# What a ram's eye hangs on, down from the socket.
static func nerve() -> Array:
	return [["6a1512", Vector3(0.045, 0.045, 0.04), Vector3(0, 0, 0)], ["8c2620", Vector3(0.024, 0.05, 0.024), Vector3(0.004, -0.04, -0.01)], ["5a0f10", Vector3(0.022, 0.05, 0.022), Vector3(-0.003, -0.08, -0.018)], ["8c2620", Vector3(0.026, 0.045, 0.026), Vector3(0.008, -0.12, -0.026)],
		["b5a58c", Vector3(0.085, 0.075, 0.05), Vector3(0.012, -0.165, -0.015)], ["7a1512", Vector3(0.03, 0.02, 0.052), Vector3(-0.022, -0.137, -0.016)]]

static func heart() -> Array:
	return [[Arena.glow(Color("ff3a18"), 2.6), Vector3(0.2, 0.22, 0.16), Vector3.ZERO], [Arena.glow(Color("ff6a28"), 3.2), Vector3(0.12, 0.14, 0.2), Vector3(0.05, 0.03, 0)], ["5a0f10", Vector3(0.09, 0.14, 0.12), Vector3(-0.09, 0.08, 0)], ["5a0f10", Vector3(0.05, 0.2, 0.05), Vector3(0.04, 0.18, 0.02)]]

# half: -1 the whole bell, or only the left (0) or right (1) side, once the bell has split.
const RINGS := [[-0.3, 0.4, 0.1], [-0.2, 0.37, 0.12], [-0.08, 0.33, 0.14], [0.06, 0.305, 0.14], [0.2, 0.28, 0.14], [0.31, 0.22, 0.1], [0.38, 0.13, 0.07]] # of the bell: how high, how wide, how thick
static func bell(half := -1) -> Array:
	var all := []
	var bronze := ["453b26", "4b4029", "3f3724", "3f4433"]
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

# Every cross and railing the buriers could find, driven into the ram's back.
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

# --- The one that climbs the tower: teeth like gravestones, nails like coffin lids, and as big as a house ---
# Every part of the climber is made in small units and drawn SCALE times as big, so shots tear into the climber as into any enemy.

const SCALE := 4.0
const TITAN := { # size, and how many blocks
	chest = [Vector3(1.55, 1.25, 0.9), Vector3i(24, 19, 14)], head = [Vector3(0.9, 0.98, 0.96), Vector3i(18, 20, 19)], jaw = [Vector3(0.78, 0.36, 0.76), Vector3i(16, 7, 15)],
	palm = [Vector3(0.62, 0.2, 0.6), Vector3i(12, 4, 12)], finger = [Vector3(0.125, 0.135, 0.46), Vector3i(3, 3, 10)], tip = [Vector3(0.11, 0.115, 0.44), Vector3i(3, 3, 10)],
	fore = [Vector3(0.4, 0.4, 1.3), Vector3i(8, 8, 26)], upper = [Vector3(0.44, 0.44, 1.2), Vector3i(8, 8, 22)], thigh = [Vector3(0.5, 0.5, 1.2), Vector3i(8, 8, 18)], shin = [Vector3(0.42, 0.5, 1.3), Vector3i(7, 8, 20)], hips = [Vector3(1.1, 0.6, 0.8), Vector3i(15, 8, 11)],
}
const PALE := Color("3f423b")

static func titan(part: String) -> Dictionary:
	var form: Array = TITAN[part.rstrip("01")]
	return sculpt("titan_" + part, form[0], form[1], titan_block.bind(part.rstrip("01")), titan_root(part))

static func titan_root(part: String) -> Dictionary:
	return {root = Vector3.ZERO if part in ["chest", "hips"] else Vector3.DOWN if part == "head" else Vector3.BACK, stuff = 0}

# The climber's skin: drowned grey, darker in the hollows, with old seams.
static func hide(p: Vector3, seed_of: float, rng: RandomNumberGenerator) -> Color:
	var skin := PALE.lerp(Color("565346"), 0.5 + 0.5 * lump(p * 0.8, seed_of + 3))
	var l := lump(p * 1.5, seed_of)
	if l > 0.3:
		skin = skin.lerp(Color("2b2a30"), 0.55)
	elif l < -0.45:
		skin = skin.lerp(Color("35160f"), 0.6)
	elif absf(sin(p.x * 4 + sin(p.z * 5 + seed_of) * 1.5 + p.y * 3)) < 0.07:
		skin = skin.lerp(Color("201f26"), 0.6)
	return skin * rng.randf_range(0.93, 1.05)

static func titan_block(p: Vector3, _c: Vector3i, rng: RandomNumberGenerator, part: String) -> Variant:
	var x := absf(p.x)
	match part:
		"head": # a skull with a little skin left. Nothing covers the teeth
			var narrow := lerpf(0.74, 1.0, smoothstep(-0.45, 0.1, p.y))
			var round_of := pow(x / narrow, 2.6) + pow(absf(p.z), 2.8) + pow(maxf(p.y, 0), 2.6)
			if round_of > 1.1:
				return null
			if p.y < -0.42 and p.z < 0.25: # the upper teeth: a row of gravestones
				if p.z < -0.66 and x < 0.72 or x > 0.5 and x < 0.76:
					var at := (p.x + 0.72) / 0.36 if p.z < -0.66 else p.z * 3.4
					var off := absf(fposmod(at, 1.0) - 0.5)
					var long := -0.98 + 0.12 * sin(floorf(at) * 5.0)
					if p.y < -0.5:
						return null if off > 0.36 or p.y < long or p.y < long + 0.1 and off > 0.18 else Tint.dim(Tint.bone("7f7c69"), 0.62 + 0.2 * sin(floorf(at) * 7.0) + 0.25 * (p.y + 1))
					return Color("2e0b0a")
				return Color("150304") if p.y > -0.6 else null
			if p.z < -0.35:
				var hole := Vector2((x - 0.4) * 1.0, (p.y - 0.14) * 1.12).length()
				if hole < 0.31: # the sockets, deep enough to climb into
					return null if p.z < -0.55 else Color("060304")
				if hole < 0.38:
					return Color("1d1512")
			if p.z < -0.6:
				if x < 0.17 - (p.y + 0.35) * 0.18 and p.y > -0.36 and p.y < 0.04: # no nose
					return null if p.z < -0.74 else Color("0b0506")
				if p.y < -0.26: # gums
					return Color("3a0f0d")
				if p.y > 0.42 and p.y < 0.56 and x > 0.1 and x < 0.8: # a brow
					return hide(p, 2.0, rng) * 1.15
			if round_of < 0.42 and p.y > -0.5: # nothing in there but what a brain needs
				return Color("7a3a40") if round_of > 0.2 else null
			if x > 0.6 and p.y < -0.02 and p.z < 0.1 and p.z > -0.8: # hollow cheeks, down to the sinew
				return Color("2a0c0b") if int((p.y + 1) * 9 + p.z * 3) % 2 else hide(p, 2.0, rng) * 0.7
			if p.y > 0.5 and lump(p * 2.0, 1.1) > 0.1: # the bone shows
				return BONE * 0.42
			return hide(p, 2.0, rng)
		"jaw": # hinged at the back
			if pow(x, 3.5) + pow(absf(p.z), 3.5) > 1.15:
				return null
			var front := p.z < -0.6 and x < 0.86
			var teeth := front or x > 0.62 and x < 0.94 and p.z < 0.35
			if p.y > -0.1:
				if not teeth:
					return null
				var at := (p.x + 0.86) / 0.43 if front else p.z * 3.2 + 0.5
				var off := absf(fposmod(at, 1.0) - 0.5)
				var high := 0.86 + 0.14 * sin(floorf(at) * 4.0 + 1)
				return null if off > 0.35 or p.y > high or p.y > high - 0.3 and off > 0.17 else Tint.dim(Tint.bone("7f7c69"), 0.55 + 0.2 * sin(floorf(at) * 7.0) + 0.2 * p.y)
			if p.y > -0.42:
				return Color("2e0b0a") if teeth else Color("3d1013") if x < 0.4 and p.z < 0.6 else Color("150304") # and a tongue
			return hide(p, 4.0, rng) * 0.85
		"chest":
			var wide := lerpf(0.7, 1.0, smoothstep(-0.8, 0.4, p.y))
			var round_of := pow(x / wide, 3) + pow(absf(p.z) / lerpf(0.7, 1.0, smoothstep(-0.8, 0.3, p.y)), 3) + pow(maxf(p.y, 0), 7) * 0.4
			if round_of > 1.05 or round_of < 0.35 and absf(p.y) < 0.75 and (x > 0.2 or p.z < 0):
				return null
			if p.z < 0 and p.y < 0.35 and p.y > -0.6 and x > 0.16 and x < 0.78: # ribs you could climb
				return BONE * 0.42 if int((p.y + 1) * 6.5) % 2 else Color("1c0606")
			return hide(p, 6.0, rng)
		"palm": # the back of the hand is up, the fingers go forwards
			if x > 0.85 and absf(p.z) > 0.8 or p.z > 0.7 and x > 0.7:
				return null
			if p.y < -0.5:
				return Color("332822") if lump(p * 2, 3) > -0.1 else Color("2b110e")
			if p.y > 0.4 and p.z < 0.3 and absf(fposmod(p.x * 2, 1.0) - 0.5) < 0.17: # sinews
				return hide(p, 8.0, rng) * 1.3
			return hide(p, 8.0, rng)
		"finger":
			if absf(p.z) < 0.55 and x > 0.5 and absf(p.y) > 0.5: # bones covered with skin, thick at the joints
				return null
			return hide(p, 9.0, rng) * (1.2 if absf(p.z) > 0.75 else 0.95) if p.y > -0.5 else Color("332822")
		"tip":
			if p.z < -0.25 and p.y > 0.2: # the nail, like the lid of a coffin
				return null if p.z < -0.85 and x > 0.5 else Color("1a100a") if x < 0.5 or int((p.z + 1) * 5) % 2 else Color("2c1c10")
			if p.z < -0.5 or absf(p.z) < 0.4 and x > 0.5 and p.y < -0.5:
				return null
			return hide(p, 9.5, rng) * (1.15 if p.z > 0.75 else 0.95) if p.y > -0.5 else Color("2b1a16")
		"fore", "upper", "thigh", "shin":
			var thick := lerpf(0.78, 1.0, 0.5 + 0.5 * sin((p.z + 0.4) * 2.4))
			if Vector2(p.x, p.y).length() > 1.18 * thick:
				return null
			if part == "fore" and p.y > 0.2 and x < 0.5 and p.z > -0.5 and p.z < 0.35: # flayed along the bone
				return BONE * 0.45 if x < 0.2 else Color("2e0c0a")
			return hide(p * Vector3(1, 1, 2), 10.0 + part.length(), rng)
		"hips":
			if x > 0.85 and absf(p.z) > 0.7:
				return null
			return Color("26231e") if rng.randf() < 0.8 else Color("1c1a16")
	return null

# What the city leaves in the climber when the climber falls for the second time. The first time the city leaves the antenna (antenna.gd).
static func girders() -> Array:
	var all := []
	for s: Array in [[Vector3(0.5, 0.45, 0.1), Vector3(0.7, 0.3, -0.5), 1.5], [Vector3(-0.35, 0.2, -0.1), Vector3(-0.5, 0.2, 0.8), 1.3], [Vector3(0.15, -0.2, 0.0), Vector3(1.2, 0.5, 0.2), 1.1]]:
		var turn := Basis.from_euler(s[1])
		for y: float in [-0.045, 0.045]:
			all.append(["5a2c1c", Vector3(0.1, 0.016, s[2]), s[0] + turn * Vector3(0, y, 0), turn.get_euler()])
		all.append(["46220f", Vector3(0.018, 0.08, s[2]), s[0], turn.get_euler()])
	return all

# --- The wheel: people who hold on to each other, round an eye ---

const WHEEL := 2.8 # how many times as big the wheel's parts are drawn as made
const KNOT := [Vector3(0.52, 0.5, 0.92), Vector3i(10, 10, 18)]
const EYE := [Vector3(1.1, 1.1, 1.1), Vector3i(17, 17, 17)]
const LID := [Vector3(1.26, 0.64, 1.26), Vector3i(18, 9, 18)]

static func knot(n: int) -> Dictionary: # one person of the wheel, with the neighbour grown into the body
	return sculpt("knot%d" % n, KNOT[0], KNOT[1], knot_block.bind(n), {stuff = 0})

static func knot_block(p: Vector3, _c: Vector3i, rng: RandomNumberGenerator, n: int) -> Variant:
	var fat := 0.86 + 0.14 * sin(p.z * 5.0 + n) + 0.1 * lump(p * 1.6, n * 2.0)
	if Vector2(p.x, p.y).length() > fat:
		return null
	var l := lump(p * 1.9, n * 1.7 + 0.6)
	if absf(p.z) < 0.55 and p.y > -0.1 and absf(p.x) < 0.75 and n != 1: # ribs
		return BONE * 0.34 if int((p.z + 1) * 8.5) % 2 else Color("1a0908")
	if absf(sin(p.z * 9 + p.x * 3)) < 0.12: # sewn, or held together by something like that
		return Color("120908")
	var skin: Color = [Color("4a4a3e"), Color("50443c"), Color("3f4640")][n]
	if l > 0.28:
		return Color("35160f")
	if l < -0.3: # what's left of the person's clothes
		return [Color("20242c"), Color("2c2018"), Color("26262a")][n] * rng.randf_range(0.9, 1.1)
	return skin * rng.randf_range(0.9, 1.08)

static func eyeball() -> Dictionary: # the eye looks along -z
	return sculpt("eyeball", EYE[0], EYE[1], func(p: Vector3, _c: Vector3i, _rng: RandomNumberGenerator) -> Variant:
		var far := p.length()
		if far > 1.0 or far < 0.62:
			return null
		var off := Vector2(p.x, p.y).length()
		if p.z < 0:
			if off < 0.2 or absf(p.x) < 0.09 and absf(p.y) < 0.36: # a slit
				return Color("050203")
			if off < 0.46:
				return Color("c8641a") if int(atan2(p.y, p.x) * 9) % 2 else Color("8a2f10")
			if off < 0.52:
				return Color("2a0a06")
		if absf(sin(atan2(p.y, p.x) * 5 + off * 4)) < 0.16 * off + 0.04: # veins
			return Color("7a1512")
		return Color("a89f86") * (0.8 - 0.25 * off), {stuff = Gore.JELLY, wet = true})

static func lid(up: bool) -> Dictionary: # half a shell. The lid's hinge is the middle of the eye
	return sculpt("lid%d" % int(up), LID[0], LID[1], func(p: Vector3, _c: Vector3i, rng: RandomNumberGenerator) -> Variant:
		var q := Vector3(p.x, (p.y + 1) / 2 if up else (p.y - 1) / 2, p.z)
		if q.length() > 1.0 or q.length() < 0.86 or q.z > 0.45:
			return null
		if absf(q.y) < 0.16 and q.z < 0: # lashes, and the lashes are fingers
			return Color("5a4a3c") if int((p.x + 1) * 9) % 2 else Color("1a0a08")
		return Color("4a3a34").lerp(Color("35160f"), 0.5 + 0.5 * lump(q * 2, 3.0)) * rng.randf_range(0.88, 1.08), {stuff = 0})

# An arm with the hand, or a leg with the foot, in one piece, pointing down from where the limb is joined on. Grey, and nothing worn.
static func limb_mesh(leg: bool, look: int) -> Mesh:
	var name := "%s limb %d" % ["leg" if leg else "arm", look]
	return sculpt(name, Vector3(0.19, 0.82, 0.22) if leg else Vector3(0.17, 0.8, 0.16), Vector3i(4, 16, 4), func(p: Vector3, c: Vector3i, rng: RandomNumberGenerator) -> Variant:
		var thick := lerpf(1.25, 0.8, smoothstep(0.7, -0.4, p.y)) + 0.2 * sin(p.y * 6 + look)
		if p.y > 0.9:
			return Color("2a0a09") if Vector2(p.x, p.z).length() < 1.0 else null # where the limb was torn off
		if p.y < -0.62 and not leg: # fingers, spread
			if c.y < 3 and (c.x == 1 + look and c.z > 0 or c.z > 1) or p.z > 0.6:
				return null
			return Color("1a120e") if c.y == 0 else Color("4a443a") * rng.randf_range(0.85, 1.0)
		if leg and p.y < -0.8:
			return Color("3a352d") if p.z < 0.6 else null
		if Vector2(p.x, p.z).length() > thick * 1.1:
			return null
		var l := lump(p * Vector3(1, 3, 1), 2.0 + look * 2 + int(leg))
		if l > 0.35:
			return Color("2f2430")
		if l < -0.45:
			return Color("35120e")
		return Color("5d574b").lerp(Color("4a4a44"), float(look)) * rng.randf_range(0.88, 1.06), {root = Vector3.UP, stuff = 0}).mesh

# A head with a light still on inside.
static func lit_head(look: int) -> Mesh:
	const Bodies := preload("res://game/bodies.gd")
	var name := "lit head %d" % look
	if name not in made:
		var mesh := ArrayMesh.new()
		var tool := SurfaceTool.new()
		tool.append_from(Bodies.model("host", look, "head").mesh, 0, Transform3D())
		tool.set_material(Arena.flesh)
		tool.commit(mesh)
		var shine := SurfaceTool.new()
		for at: Vector3 in Bodies.model("host", look, "head").eyes:
			shine.append_from(Arena.box_mesh(Bodies.Faces.EYE * 1.25), 0, Transform3D(Basis(), at))
		shine.set_material(Arena.glow(Color("ffb040"), 3))
		shine.commit(mesh)
		made[name] = {mesh = mesh}
	return made[name].mesh
