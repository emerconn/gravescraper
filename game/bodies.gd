extends RefCounted
# Sculpts zombies out of small painted blocks. Every kind has a few looks (clothes, hair, wounds), made once and shared.
# A model is what gore.gd needs to know about a part: size, dims, solid (1 for each block), paint (its colour),
# full (how many blocks) and mesh. The front is -z. Arms and legs hang down.

const Arena := preload("res://game/arena.gd")
const Gore := preload("res://game/gore.gd")
const Giants := preload("res://game/giants.gd")
const LOOKS := 4
const PARTS := ["chest", "head", "hips", "thigh0", "thigh1", "shin0", "shin1", "arm0", "arm1", "hand0", "hand1"]
const SHAPES := { # size, and how many blocks
	chest = [Vector3(0.6, 0.5, 0.34), Vector3i(8, 7, 5)],
	head = [Vector3(0.4, 0.42, 0.4), Vector3i(7, 7, 7)],
	hips = [Vector3(0.44, 0.24, 0.3), Vector3i(6, 3, 4)],
	thigh = [Vector3(0.2, 0.36, 0.22), Vector3i(3, 5, 3)],
	shin = [Vector3(0.18, 0.34, 0.32), Vector3i(3, 6, 5)], # with the foot
	arm = [Vector3(0.16, 0.34, 0.17), Vector3i(3, 5, 3)],
	hand = [Vector3(0.17, 0.44, 0.17), Vector3i(3, 7, 3)], # with the forearm
}
const CHESTS := {runner = [Vector3(0.5, 0.5, 0.28), Vector3i(7, 7, 4)], spitter = [Vector3(0.66, 0.5, 0.46), Vector3i(8, 7, 6)], host = [Vector3(0.7, 0.52, 0.5), Vector3i(9, 7, 6)], summoner = [Vector3(0.5, 0.54, 0.3), Vector3i(7, 7, 4)], necromancer = [Vector3(0.56, 0.5, 0.36), Vector3i(7, 7, 5)],
	convict = [Vector3(0.5, 0.5, 0.28), Vector3i(7, 7, 4)], headsman = [Vector3(0.7, 0.54, 0.44), Vector3i(9, 7, 6)]}
# Kinds with a build of their own.
const BUILDS := {brute = {chest = [Vector3(0.92, 0.62, 0.54), Vector3i(11, 7, 7)], head = [Vector3(0.3, 0.32, 0.31), Vector3i(7, 7, 7)], hips = [Vector3(0.54, 0.26, 0.38), Vector3i(6, 3, 4)],
	thigh = [Vector3(0.27, 0.38, 0.29), Vector3i(4, 5, 4)], shin = [Vector3(0.23, 0.35, 0.37), Vector3i(3, 6, 5)], arm = [Vector3(0.31, 0.4, 0.32), Vector3i(4, 5, 4)], hand = [Vector3(0.29, 0.52, 0.3), Vector3i(4, 7, 4)]},
	floater = {chest = [Vector3(1.62, 1.4, 1.5), Vector3i(15, 13, 14)], head = [Vector3(0.36, 0.36, 0.36), Vector3i(7, 7, 7)], hips = [Vector3(0.6, 0.26, 0.5), Vector3i(6, 3, 4)],
	thigh = [Vector3(0.29, 0.38, 0.3), Vector3i(3, 5, 3)], shin = [Vector3(0.23, 0.34, 0.36), Vector3i(3, 6, 5)], arm = [Vector3(0.27, 0.36, 0.28), Vector3i(3, 5, 3)], hand = [Vector3(0.21, 0.46, 0.21), Vector3i(3, 7, 3)]},
	gargoyle = {chest = [Vector3(0.74, 0.58, 0.46), Vector3i(9, 7, 6)], head = [Vector3(0.42, 0.4, 0.44), Vector3i(7, 7, 7)], hips = [Vector3(0.46, 0.26, 0.36), Vector3i(6, 3, 4)],
	thigh = [Vector3(0.27, 0.38, 0.3), Vector3i(3, 5, 3)], shin = [Vector3(0.2, 0.34, 0.38), Vector3i(3, 6, 5)], arm = [Vector3(0.22, 0.36, 0.23), Vector3i(3, 5, 3)], hand = [Vector3(0.24, 0.48, 0.24), Vector3i(3, 7, 3)]},
	gargoyle_raw = {chest = [Vector3(0.74, 0.58, 0.46), Vector3i(9, 7, 6)], head = [Vector3(0.42, 0.4, 0.44), Vector3i(7, 7, 7)], hips = [Vector3(0.46, 0.26, 0.36), Vector3i(6, 3, 4)],
	thigh = [Vector3(0.27, 0.38, 0.3), Vector3i(3, 5, 3)], shin = [Vector3(0.2, 0.34, 0.38), Vector3i(3, 6, 5)], arm = [Vector3(0.22, 0.36, 0.23), Vector3i(3, 5, 3)], hand = [Vector3(0.24, 0.48, 0.24), Vector3i(3, 7, 3)]},
	hurler = {chest = [Vector3(1.0, 0.64, 0.62), Vector3i(11, 7, 7)], head = [Vector3(0.36, 0.36, 0.36), Vector3i(7, 7, 7)], hips = [Vector3(0.62, 0.27, 0.44), Vector3i(6, 3, 4)],
	thigh = [Vector3(0.28, 0.38, 0.3), Vector3i(4, 5, 4)], shin = [Vector3(0.24, 0.35, 0.38), Vector3i(3, 6, 5)], arm = [Vector3(0.36, 0.44, 0.37), Vector3i(4, 5, 4)], hand = [Vector3(0.35, 0.58, 0.36), Vector3i(4, 7, 4)]}}
const SKINS := {walker = "7a9462", runner = "a39a7c", spitter = "93b548", host = "9a8f98", brute = "6d8a58", summoner = "b8a498", necromancer = "8aa694", floater = "8f9c62", gargoyle = "9a9c95", gargoyle_raw = "9a9c95", hurler = "5a463b", boss = "4d463e", convict = "a08a76", soldier = "7f8a68", headsman = "8f8274"}
const SHIRTS := {walker = ["3f4a68", "5c5346", "6e6a60", "2f4a3c"], runner = ["6e2626", "7a4a22", "38383e", "8a8478"], spitter = ["55552f", "4a3a52", "3a4a4a", "5c4a30"], host = ["4c4450", "5a4640", "3c464c", "50503e"], brute = ["33302c", "4a2c22", "2c3440", "3c3a2a"], summoner = ["30101a", "3a1218"], necromancer = ["16281f", "1c2a20"], floater = ["46546c", "7a6248", "5a3c48", "6c6a5c"], gargoyle = ["9a9c95"], gargoyle_raw = ["9a9c95"], hurler = ["2e1c14"], boss = ["1a1418"], convict = ["c4581a"], soldier = ["5a5f38"], headsman = ["1a1512"]}
const TROUSERS := ["26282e", "3a3226", "2a3040", "1f1e1c"]
# Whoever carries something (carrier.gd) wears what goes with it. They're walkers and runners otherwise, and a look beyond LOOKS says so.
const GUISES := ["convict", "soldier", "headsman"]
const WEARS := {convict = {trousers = Color("b04e16"), sleeves = 3, cuff = [1, 2], bald = true, bones = 9, bare = 2, ribs = 2}, soldier = {trousers = Color("454a2c"), sleeves = 0, cuff = [1, 1], bald = false, skull = 2, bones = 9, bare = 2, ribs = 2},
	headsman = {trousers = Color("1d1814"), sleeves = 9, cuff = [1, 1], bald = true, skull = 2, bones = 9, bare = 2, ribs = 2}}
const HAIR := ["1c1612", "4a3420", "6a665e", "2a2220"]

static var made := {}
static var props := {}

# What some kinds wear, made once. Boxes: [colour or material, size, middle, turn]
static func prop(name: String, boxes: Array) -> MeshInstance3D:
	if name not in props:
		var root := Node3D.new()
		for b: Array in boxes:
			var part := Arena.mesh_box(b[1], b[0] if b[0] is Material else Arena.matte(Color(b[0])), b[2])
			if b.size() > 3:
				part.rotation = b[3]
			root.add_child(part)
		props[name] = Arena.merge(root).mesh
		root.free()
	var m := MeshInstance3D.new()
	m.mesh = props[name]
	return m

# The hump a parasite makes on its host's chest, about to split.
static func brood() -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(0.04, -0.03, -0.2)
	for b: Array in [["8c3040", Vector3(0.3, 0.26, 0.2), Vector3.ZERO], ["b8384a", Vector3(0.2, 0.32, 0.17), Vector3(0.03, 0, -0.02)], ["b8384a", Vector3(0.36, 0.14, 0.17), Vector3(0, -0.03, -0.01)],
			["d0a590", Vector3(0.1, 0.1, 0.05), Vector3(-0.06, 0.05, -0.1)], ["3c1220", Vector3(0.03, 0.3, 0.03), Vector3(0.05, 0, -0.105)], ["3c1220", Vector3(0.24, 0.03, 0.03), Vector3(0, -0.05, -0.1)]]:
		var m := Arena.mesh_box(b[1], Arena.matte(Color(b[0])), b[2])
		m.rotation.z = b[2].x * 4
		root.add_child(m)
	root.add_child(Arena.mesh_box(Vector3(0.05, 0.07, 0.03), Arena.glow(Color("ffd23a"), 2.0), Vector3(-0.03, -0.005, -0.11))) # it looks back at you
	return root

static func shape(kind: String, part: String) -> Array:
	if kind in Giants.BUILDS:
		return Giants.BUILDS[kind][part]
	if kind in BUILDS:
		return BUILDS[kind][part]
	return CHESTS[kind] if part == "chest" and kind in CHESTS else SHAPES[part]

# Whose body it is: with one of the looks beyond those everybody can have, somebody else's.
static func guise(kind: String, look: int) -> String:
	return kind if look < LOOKS else GUISES[mini(look - LOOKS, GUISES.size() - 1)]

static func model(kind: String, look: int, part: String) -> Dictionary:
	if look >= LOOKS:
		kind = guise(kind, look)
		look = 0
	var key := [kind, look, part]
	if key not in made:
		made[key] = sculpt(kind, look, part)
		made[key].mesh = Gore.mesh_of(made[key].arrays)
	return made[key]

# All of them, on other threads, so none has to be made in the middle of a fight.
static func make_all(kinds: Array) -> void:
	for kind: String in kinds:
		for part: String in PARTS:
			Gore.grid(shape(kind, part.rstrip("01"))[1]) # here, because the threads share them
			for look in LOOKS if kind not in GUISES else 1:
				var key := [kind, look, part]
				if key not in made:
					Gore.later(sculpt.bind(kind, look, part), func(m: Dictionary) -> void:
						if key not in made:
							m.mesh = Gore.mesh_of(m.arrays)
							made[key] = m)

static func sculpt(kind: String, look: int, part: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([kind, look])
	var style := {
		kind = kind, side = int(part.right(1)) if part.right(1).is_valid_int() else 0,
		skin = Color(SKINS[kind]).lerp(Color("8a8a78"), rng.randf() * 0.35), shirt = Color(SHIRTS[kind][look % SHIRTS[kind].size()]), trousers = Color(TROUSERS[rng.randi() % 4]),
		hair = Color(HAIR[rng.randi() % 4]), bald = kind != "boss" and rng.randf() < 0.35, skull = rng.randi() % 3, # which side of the skull shows, or neither
		ribs = rng.randi() % 3, sleeves = rng.randi_range(0, 4), cuff = [rng.randi_range(1, 5), rng.randi_range(1, 5)], bare = rng.randi() % 3, bones = rng.randi() % 4,
		robed = kind in ["summoner", "necromancer"], stain = Vector3(rng.randi_range(1, 6), rng.randi_range(1, 5), 0)}
	if style.robed:
		style.merge({trousers = style.shirt, sleeves = 0, bald = true, bones = 9, skull = 2, cuff = [0, 0]}, true)
	style.merge(WEARS.get(kind, {}), true)
	var carved := kind.begins_with("gargoyle")
	if carved: # no clothes
		style.merge({trousers = style.skin * 0.86, bald = true, skull = 2, sleeves = 0, cuff = [0, 0], bones = 9}, true)
	rng.seed = hash([kind, look, part])
	var name := part.rstrip("01")
	var form := shape(kind, name)
	var d: Vector3i = form[1]
	var m := {size = form[0], dims = d, solid = PackedByteArray(), paint = PackedColorArray(), root = Vector3.ZERO if name in ["chest", "hips"] else Vector3.UP}
	if name == "head":
		m.brain = true
		m.root = Vector3.DOWN
	m.solid.resize(d.x * d.y * d.z)
	m.paint.resize(m.solid.size())
	var painters := {head = head, chest = chest, hips = hips, thigh = thigh, shin = shin, arm = arm, hand = hand}
	for i in m.solid.size():
		var c := Vector3i(i % d.x, i / d.x % d.y, i / (d.x * d.y))
		var color: Variant = painters[name].call(c, d, style, rng) if kind not in Giants.BUILDS else Giants.color(kind, name, c, d, style, rng)
		if color != null:
			m.solid[i] = 1
			if carved:
				color = stone(color, c, d, rng) if kind == "gargoyle" else raw(color, rng)
			var shade := rng.randf_range(0.8, 1.14)
			m.paint[i] = Color(color.r * shade, color.g * shade, color.b * shade)
	m.full = m.solid.count(1)
	m.arrays = Gore.arrays(Gore.snapshot(m, m.solid))
	return m

# A statue of a zombie, with moss on it. What would be dark on a real one is only deeper.
static func stone(color: Color, c: Vector3i, d: Vector3i, rng: RandomNumberGenerator) -> Color:
	if c.y == d.y - 1 and rng.randf() < 0.3 or rng.randf() < 0.035:
		return Color("56643f")
	var light := lerpf(0.3, 1.0, smoothstep(0.03, 0.42, color.get_luminance()))
	return Color("8d8f88") * light * (0.72 if rng.randf() < 0.1 else 1.0)

# And what's under the stone.
static func raw(color: Color, rng: RandomNumberGenerator) -> Color:
	var light := color.get_luminance()
	if light > 0.7:
		return Color("d2c19a")
	if rng.randf() < 0.07:
		return Color("c2481e")
	return Color("8a2a24") * lerpf(0.35, 1.0, smoothstep(0.03, 0.42, light))

# Each of these gives the colour of a block, or null for no block.

static func head(c: Vector3i, d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	var side := c.x == 0 or c.x == 6
	var end := c.z == 0 or c.z == 6
	if side and end or c.y == 6 and (side or end) or c.y == 0 and (side or c.z > 4):
		return null
	if s.kind == "headsman": # a leather hood with two holes, and it ran down out of the top
		if c.z == 0 and c.y == 4 and c.x in [1, 2, 4, 5]:
			return Color("0a0505")
		if c.x in [2, 3, 4] and c.z in [1, 2, 3] and c.y > 4 or c.z == 0 and (c.x == 3 and c.y > 1 or c.x == 4 and c.y in [2, 5]):
			return Color("6a0f0c") if rng.randf() < 0.8 else Color("a81616")
		return Color("3a2c22") if c.y == 0 or c.x == 3 and c.z == 6 else Color("1d1815")
	if c.z == 0:
		if c.y == 1 and c.x > 0 and c.x < 6:
			return null # the mouth hangs open
		if c.y == 4 and c.x != 3:
			return Color("140a0a") # eye sockets
		if c.y == 3 and c.x == 3:
			return Color("1e1010") # what's left of the nose
		if c.y in [0, 2] and c.x in [2, 4]:
			return Color("cfc39a") # teeth
		if c.y == 2 and c.x == 3 or c.y == 0:
			return Color("4a1414")
	if c.z == 1 and c.y == 1:
		return Color("300606")
	if s.skull < 2 and c.y > 3 and (c.x > 4 if s.skull else c.x < 2) and c.z < 5:
		return Color("cdbf9c") if rng.randf() < 0.75 else Color("7a1414")
	if not s.bald and (c.y == 6 or c.y == 5 and c.z > 3 or c.y > 2 and c.z == 6) and rng.randf() < 0.85:
		return s.hair
	if c.y == 5 and c.z == 0:
		return s.skin * 0.7
	return Color("7a1a14") if rng.randf() < 0.05 else s.skin

static func chest(c: Vector3i, d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	if s.kind == "floater":
		return bloated(c, d, s, rng)
	var side := c.x == 0 or c.x == d.x - 1
	var end := c.z == 0 or c.z == d.z - 1
	if side and end or c.y < 2 and side and s.kind not in ["spitter", "host"] or c.y == 6 and end and side:
		return null
	if s.kind in ["brute", "hurler"]: # muscle, with what's left of a shirt over one shoulder
		var from_middle := absf(c.x - 5)
		if c.y < 2 and from_middle > 3.5 or c.y == 2 and from_middle > 4.5 or c.y == 6 and c.z == 0 and from_middle > 3:
			return null # narrow at the waist
		if (Vector3(c) - s.stain).length() < 1.9:
			return Color("4a0b0b")
		if s.side == 0 and c.x + c.y * 0.6 + rng.randf() < (5.2 if s.ribs else 3.4) or c.y == 0 and rng.randf() < 0.6:
			return s.shirt
		if c.z == 0 and (c.x == 5 and c.y < 6 or c.y in [1, 3] and from_middle < 3 or c.y == 4 and from_middle < 4): # chest and belly
			return s.skin * 0.62
		return Color("6a1a16") if rng.randf() < 0.05 else s.skin * (1.12 if c.z == 0 and c.y == 5 else 0.95)
	if s.kind == "headsman": # a bare belly under two straps, and an apron that starts below it
		if c.z == 0 and c.y == 0 or absf(absf(c.x - 4.0) - 2.0) < 0.6 and c.y > 1 and (c.z == 0 or c.y == 6) or c.y == 2 and c.z in [0, 5]:
			return Color("3b2619") if c.y != 2 or c.x != 4 or c.z else Color("8a8478")
		return Color("5a1210") if rng.randf() < 0.09 or c.z == 0 and c.y > 3 and absf(c.x - 4.0) < 1.5 and rng.randf() < 0.5 else s.skin * (1.08 if c.z == 0 and c.y == 1 else 0.96)
	if s.kind == "convict" and c.z == 3 and c.y == 5 and c.x % 2 == 0: # a number on his back
		return Color("1c1410")
	if s.kind == "host" and c.z < 2 and c.y < 6 and absf(c.x - 4.5) < 3.4 - absf(c.y - 3) * 0.6: # torn open from inside
		return Color("5e0e14") if rng.randf() < 0.7 else Color("d2c6a2")
	if s.kind == "spitter" and c.z == 0 and c.y < 5 and rng.randf() < 0.22: # full of acid
		return Color("c8ff4a")
	if s.ribs < 2 and c.z == 0 and c.y > 0 and c.y < 5 and (c.x > d.x / 2 if s.ribs else c.x < d.x / 2 - 1):
		return Color("d2c6a2") if c.y % 2 else Color("5e0e0e")
	if (Vector3(c) - s.stain).length() < 1.9:
		return Color("4a0b0b")
	if absf(c.x - (d.x - 1) / 2.0) < 1.1 and c.y > 4 and c.z == 0 or c.y == 6 and absf(c.x - (d.x - 1) / 2.0) < 1.6:
		return s.skin
	return s.skin * 0.8 if rng.randf() < (0.3 if c.y == 0 else 0.06) else s.shirt

# A round skin with nothing but gas in it, and a shirt that gave up long ago.
static func bloated(c: Vector3i, d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	var p := (Vector3(c) + Vector3.ONE / 2) / Vector3(d) * 2 - Vector3.ONE
	if p.length() > 1.0 or p.length() < 0.77:
		return null
	if p.z < -0.6 and absf(p.x) < 0.1 and absf(p.y + 0.18) < 0.12: # the navel
		return Color("2a1218")
	if (absf(p.x) > 0.5 or p.z > 0.3) and p.y > -0.35 + rng.randf() * 0.35 and rng.randf() < 0.93:
		return s.shirt
	if p.z < 0.2 and absf(p.y + 0.15) < 0.5 - absf(p.x) * 0.3 and absf(sin(p.x * 7 + 0.8)) < 0.2 + 0.1 * rng.randf(): # the skin is tearing
		return Color("7e1f1f") if rng.randf() < 0.75 else Color("b8463c")
	if absf(sin(p.x * 5 + sin(p.y * 6 + s.ribs) * 1.3 + p.z * 2)) < 0.16: # veins
		return Color("503456")
	if sin(p.x * 4 + s.ribs * 2) * sin(p.y * 5 + 1) * sin(p.z * 4) > 0.3: # bruises
		return Color("66405c")
	return Color("a39a48") if p.y < -0.6 else s.skin

static func hips(c: Vector3i, d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	if c.y == 0 and (c.x == 0 or c.x == d.x - 1) and (c.z == 0 or c.z == d.z - 1):
		return null
	if c.y == d.y - 1:
		return Color("8a7a4a") if c.z == 0 and c.x in [2, 3] else s.shirt if rng.randf() < 0.35 else Color("2e1e12")
	return s.trousers

static func thigh(c: Vector3i, _d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	if s.bones == s.side and c.z == 0 and c.y in [1, 2, 3]: # chewed
		return Color("d2c6a2") if c.x == 1 else Color("6a1010")
	return s.skin if rng.randf() < 0.07 else s.trousers

static func shin(c: Vector3i, _d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	if c.z < 2 and c.y > (1 if c.z == 1 else 0):
		return null
	if c.y < 2:
		return s.skin * (0.7 if c.z == 0 else 0.95) if s.bare == s.side else Color("1c1512")
	if c.y >= s.cuff[s.side]:
		return s.trousers
	return Color("6a1010") if rng.randf() < 0.18 else s.skin

static func arm(c: Vector3i, _d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	if s.kind in ["brute", "hurler"]: # bare, and thick with veins
		return Color("3c5638") if (c.x + c.y * 2 + c.z) % 7 == 0 else s.skin * (1.1 if c.y in [2, 3] else 0.92)
	return s.shirt if c.y >= s.sleeves else Color("6a1010") if rng.randf() < 0.12 else s.skin

static func hand(c: Vector3i, _d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	if s.kind in ["brute", "hurler"]: # fists like hammers
		if c.y > 2 and (c.x == 0 or c.x == 3) and (c.z == 0 or c.z == 3) or c.y == 2 and (c.x in [0, 3] or c.z in [0, 3]):
			return null
		return Color("7a1414") if c.y < 2 and rng.randf() < 0.35 else s.skin * (0.72 if c.y == 1 and c.z == 0 and c.x % 2 else 1.0) if c.y < 2 or (c.x + c.y * 2) % 6 else Color("3c5638")
	if c.y == 0: # claws
		return Color("2a2018") if c.x != 1 and c.z == 0 or c.x == 1 and c.z == 1 else null
	if c.y == 1: # fingers
		return s.skin * 0.8 if c.z < 2 and (c.x != 1 or c.z == 1) else null
	if s.bones - 2 == s.side and c.y in [3, 4, 5]: # down to the bone
		return Color("d2c6a2") if c.x == 1 and c.z == 1 else Color("6a1010") if c.z == 2 else null
	if c.y == 2 and c.z == 2:
		return null
	return Color("5a1010") if c.y < 3 or rng.randf() < 0.1 else s.skin
