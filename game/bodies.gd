extends RefCounted
# Sculpts zombies out of small painted blocks. Every kind has a few looks (clothes, hair, wounds), made once and shared.
# A model is what gore.gd needs to know about a part: size, dims, solid (1 for each block), paint (the block's colour),
# full (how many blocks) and mesh. The front is -z. Arms and legs hang down.

const Arena := preload("res://game/arena.gd")
const Gore := preload("res://game/gore.gd")
const Giants := preload("res://game/giants.gd")
const Faces := preload("res://game/faces.gd")
const Tint := preload("res://game/tint.gd")
const Innards := preload("res://game/innards.gd")
const LOOKS := 4
const TWO_FACED := ["walker", "runner", "spitter", "host"] # there are so many zombies of the four kinds that each body comes with two heads: "head" and "headb"
const PARTS := ["chest", "head", "hips", "thigh0", "thigh1", "shin0", "shin1", "arm0", "arm1", "hand0", "hand1"]
const SHAPES := { # size, and how many blocks
	chest = [Vector3(0.6, 0.5, 0.34), Vector3i(8, 7, 5)],
	head = [Vector3(0.4, 0.42, 0.4), Faces.DIMS],
	hips = [Vector3(0.44, 0.24, 0.3), Vector3i(6, 3, 4)],
	thigh = [Vector3(0.2, 0.36, 0.22), Vector3i(3, 5, 3)],
	shin = [Vector3(0.18, 0.34, 0.32), Vector3i(3, 6, 5)], # with the foot
	arm = [Vector3(0.16, 0.34, 0.17), Vector3i(3, 5, 3)],
	hand = [Vector3(0.17, 0.44, 0.17), Vector3i(3, 7, 3)], # with the forearm
}
const CHESTS := {runner = [Vector3(0.5, 0.5, 0.28), Vector3i(7, 7, 4)], spitter = [Vector3(0.66, 0.5, 0.46), Vector3i(8, 7, 6)], host = [Vector3(0.7, 0.52, 0.5), Vector3i(9, 7, 6)], summoner = [Vector3(0.5, 0.54, 0.3), Vector3i(7, 7, 4)], necromancer = [Vector3(0.56, 0.5, 0.36), Vector3i(7, 7, 5)],
	convict = [Vector3(0.5, 0.5, 0.28), Vector3i(7, 7, 4)], headsman = [Vector3(0.7, 0.54, 0.44), Vector3i(9, 7, 6)]}
# Kinds with a special build.
const BUILDS := {brute = {chest = [Vector3(0.92, 0.62, 0.54), Vector3i(11, 7, 7)], head = [Vector3(0.3, 0.32, 0.31), Faces.DIMS], hips = [Vector3(0.54, 0.26, 0.38), Vector3i(6, 3, 4)],
	thigh = [Vector3(0.27, 0.38, 0.29), Vector3i(4, 5, 4)], shin = [Vector3(0.23, 0.35, 0.37), Vector3i(3, 6, 5)], arm = [Vector3(0.31, 0.4, 0.32), Vector3i(4, 5, 4)], hand = [Vector3(0.29, 0.52, 0.3), Vector3i(4, 7, 4)]},
	floater = {chest = [Vector3(1.62, 1.4, 1.5), Vector3i(15, 13, 14)], head = [Vector3(0.36, 0.36, 0.36), Faces.DIMS], hips = [Vector3(0.6, 0.26, 0.5), Vector3i(6, 3, 4)],
	thigh = [Vector3(0.29, 0.38, 0.3), Vector3i(3, 5, 3)], shin = [Vector3(0.23, 0.34, 0.36), Vector3i(3, 6, 5)], arm = [Vector3(0.27, 0.36, 0.28), Vector3i(3, 5, 3)], hand = [Vector3(0.21, 0.46, 0.21), Vector3i(3, 7, 3)]},
	gargoyle = {chest = [Vector3(0.74, 0.58, 0.46), Vector3i(9, 7, 6)], head = [Vector3(0.42, 0.4, 0.44), Faces.DIMS], hips = [Vector3(0.46, 0.26, 0.36), Vector3i(6, 3, 4)],
	thigh = [Vector3(0.27, 0.38, 0.3), Vector3i(3, 5, 3)], shin = [Vector3(0.2, 0.34, 0.38), Vector3i(3, 6, 5)], arm = [Vector3(0.22, 0.36, 0.23), Vector3i(3, 5, 3)], hand = [Vector3(0.24, 0.48, 0.24), Vector3i(3, 7, 3)]},
	gargoyle_raw = {chest = [Vector3(0.74, 0.58, 0.46), Vector3i(9, 7, 6)], head = [Vector3(0.42, 0.4, 0.44), Faces.DIMS], hips = [Vector3(0.46, 0.26, 0.36), Vector3i(6, 3, 4)],
	thigh = [Vector3(0.27, 0.38, 0.3), Vector3i(3, 5, 3)], shin = [Vector3(0.2, 0.34, 0.38), Vector3i(3, 6, 5)], arm = [Vector3(0.22, 0.36, 0.23), Vector3i(3, 5, 3)], hand = [Vector3(0.24, 0.48, 0.24), Vector3i(3, 7, 3)]},
	hurler = {chest = [Vector3(1.0, 0.64, 0.62), Vector3i(11, 7, 7)], head = [Vector3(0.36, 0.36, 0.36), Faces.DIMS], hips = [Vector3(0.62, 0.27, 0.44), Vector3i(6, 3, 4)],
	thigh = [Vector3(0.28, 0.38, 0.3), Vector3i(4, 5, 4)], shin = [Vector3(0.24, 0.35, 0.38), Vector3i(3, 6, 5)], arm = [Vector3(0.36, 0.44, 0.37), Vector3i(4, 5, 4)], hand = [Vector3(0.35, 0.58, 0.36), Vector3i(4, 7, 4)]}}
# What zombies look like dead: grey, bruised, yellowed, drowned. Each look of a kind goes some way (TURNS) towards another colour of TONES,
# and the kinds the player has to pick out of a crowd hardly do: a spitter is bile, a brute raw meat, a host has no blood left.
const SKINS := {walker = "82837c", runner = "a08a6e", spitter = "6c6a34", host = "9594a6", brute = "6b4b53", summoner = "a89d8c", necromancer = "6c7e7b", floater = "968f6e", gargoyle = "9a9c95", gargoyle_raw = "9a9c95", hurler = "5a463b", boss = "4d463e", convict = "a8937c", soldier = "7f8478", headsman = "857a76"}
const TONES := ["8c8d84", "7d6c84", "96875a", "667a88"]
const TURNS := {walker = 0.8, runner = 0.3, spitter = 0.12, host = 0.2, brute = 0.2, floater = 0.2}
const SHIRTS := {walker = ["3f4a68", "5c5346", "6e6a60", "2f4a3c"], runner = ["6e2626", "7a4a22", "38383e", "8a8478"], spitter = ["55552f", "4a3a52", "3a4a4a", "5c4a30"], host = ["4c4450", "5a4640", "3c464c", "50503e"], brute = ["33302c", "4a2c22", "2c3440", "3c3a2a"], summoner = ["30101a", "3a1218"], necromancer = ["16281f", "1c2a20"], floater = ["46546c", "7a6248", "5a3c48", "6c6a5c"], gargoyle = ["9a9c95"], gargoyle_raw = ["9a9c95"], hurler = ["2e1c14"], boss = ["1a1418"], convict = ["c4581a"], soldier = ["5a5f38"], headsman = ["1a1512"]}
const TROUSERS := ["26282e", "3a3226", "2a3040", "1f1e1c"]
# A zombie that carries something (carrier.gd) wears what goes with the load. Carriers are walkers and runners otherwise, and a look beyond LOOKS says so.
const GUISES := ["convict", "soldier", "headsman"]
const WEARS := {convict = {trousers = Color("b04e16"), sleeves = 3, cuff = [1, 2], bones = 9, bare = 2, ribs = 2}, soldier = {trousers = Color("454a2c"), sleeves = 0, cuff = [1, 1], bones = 9, bare = 2, ribs = 2},
	headsman = {trousers = Color("1d1814"), sleeves = 9, cuff = [1, 1], bones = 9, bare = 2, ribs = 2}}
const HAIR := ["1c1612", "4a3420", "6a665e", "2a2220"]

static var made := {}
static var props := {}

# What some kinds wear, made once. Boxes: [colour or material, size, middle, turn]. All that has only a colour is one thing to draw, and
# has threads or cracks like the bodies.
static func prop(name: String, boxes: Array) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = prop_mesh(name, boxes)
	return m

static func prop_mesh(name: String, boxes: Array) -> Mesh:
	if name not in props:
		var root := Node3D.new()
		var made := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
		for k in boxes.size():
			var b: Array = boxes[k]
			var turn: Vector3 = b[3] if b.size() > 3 else Vector3.ZERO
			if b[0] is Material:
				var part := Arena.mesh_box(b[1], b[0], b[2])
				part.rotation = turn
				root.add_child(part)
			else:
				add_box(made, Transform3D(Basis.from_euler(turn), b[2]), b[1] + Vector3.ONE * 0.0008 * (k % 5), Tint.of_thing(Color(b[0]))) # no two boxes in one plane, or both flicker
		props[name] = Arena.merge(root).mesh if root.get_child_count() else ArrayMesh.new()
		if made[0]:
			var all := []
			all.resize(Mesh.ARRAY_MAX)
			for k: Array in [[Mesh.ARRAY_VERTEX, 0], [Mesh.ARRAY_NORMAL, 1], [Mesh.ARRAY_COLOR, 2], [Mesh.ARRAY_INDEX, 3]]:
				all[k[0]] = made[k[1]]
			props[name].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
			props[name].surface_set_material(props[name].get_surface_count() - 1, Arena.flesh)
		root.free()
	return props[name]

static func add_box(to: Array, at: Transform3D, size: Vector3, color: Color) -> void:
	for side: Vector3i in Gore.SIDES:
		var out := Vector3(side)
		var u := Vector3(out.y + out.z, 0, absf(out.x)) if side.y == 0 else Vector3(1, 0, 0)
		var v := out.cross(u)
		var first: int = to[0].size()
		for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			to[0].append(at * ((out + u * k.x + v * k.y) * size / 2))
			to[1].append(at.basis * out)
			to[2].append(color)
		to[3].append_array([first, first + 2, first + 1, first, first + 3, first + 2])

# The hump a parasite makes on the host's chest, about to split.
static func brood() -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(0.04, -0.03, -0.2)
	var m := MeshInstance3D.new()
	m.mesh = Giants.sculpt("brood", Vector3(0.38, 0.36, 0.28), Vector3i(12, 11, 9), func(p: Vector3, c: Vector3i, rng: RandomNumberGenerator) -> Variant:
		var far := p.length() + 0.12 * Tint.lump(p * 2.0, 1.0)
		if far > 1.0:
			return null
		var split := absf(p.x - 0.32 - 0.12 * sin(p.y * 5)) # where the hump is going to split
		if p.z < -0.35 and split < 0.09 and absf(p.y) < 0.8:
			return null if c.z == 0 or p.z < -0.75 else Color("160205")
		if p.z < -0.3 and split < 0.27 and absf(p.y) < 0.85:
			return Color("7d1a1c")
		if Vector2(p.x + 0.18, p.y + 0.02).length() < 0.38 and p.z < -0.4: # the skin is thin there, round the eye
			return Color("8c5a4c") if rng.randf() < 0.8 else Color("5a1c22")
		if absf(sin(p.x * 5 + sin(p.y * 6 + 1) * 1.5 + p.z * 2)) < 0.24:
			return Color("2a0814")
		return Color("521522").lerp(Color("7a2c34"), 0.5 + 0.5 * Tint.lump(p * 1.7, 4.0)), {stuff = 0, wet = true}).mesh
	m.material_override = Arena.flesh
	root.add_child(m)
	root.add_child(Arena.mesh_box(Vector3(0.05, 0.07, 0.03), Arena.glow(Color("ffd23a"), 2.0), Vector3(-0.035, -0.005, -0.131))) # the parasite's eye looks back at the player, and stands out of the skin, or eye and skin flicker
	return root

# No zombie in a crowd has quite the same skin or clothes as the zombie beside, though many have the same blocks. nr: the zombie's own number (`tag`), so
# the zombie looks the same to every player, and when the player comes back to where the body lies.
const VARIES := {walker = 1.0, runner = 0.7, host = 0.45, spitter = 0.3, brute = 0.3, floater = 0.3}
const PALES := ["ffffff", "c8d4f0", "f0dcb4", "d8c0e0", "b0aeb4", "e0e8d0", "fff0e8", "a8a0a8"]
const DYES := ["ffffff", "8a8a96", "c89a7a", "8ab0c8", "c86a5a", "98b078", "706860", "d8c890"]
static func dye(skin: Material, kind: String, nr: int) -> void:
	var much: float = VARIES.get(kind, 0.0)
	if much:
		var roll := absi(hash(nr))
		skin.set_shader_parameter("pale", skin.raw(Color.WHITE.lerp(Color(PALES[roll % 8]), much)))
		skin.set_shader_parameter("dyed", skin.raw(Color.WHITE.lerp(Tint.dim(Color(DYES[(roll >> 3) % 8]), 1.25), much)))

static func shape(kind: String, part: String) -> Array:
	if kind in Giants.BUILDS:
		return Giants.BUILDS[kind][part]
	if kind in BUILDS:
		return BUILDS[kind][part]
	return CHESTS[kind] if part == "chest" and kind in CHESTS else SHAPES[part]

# Whose body the zombie has: a look beyond the common looks is a carrier's body.
static func guise(kind: String, look: int) -> String:
	return kind if look < LOOKS else GUISES[mini(look - LOOKS, GUISES.size() - 1)]

static func model(kind: String, look: int, part: String) -> Dictionary:
	if look >= LOOKS:
		kind = guise(kind, look)
		look = 0
	var key := [kind, look, part]
	if key not in made:
		keep(key, Gore.alone(sculpt.bind(kind, look, part)))
	return made[key]

# All models, on other threads, so no model has to be made in the middle of a fight.
static func make_all(kinds: Array) -> void:
	Innards.make_all()
	for kind: String in kinds:
		for part: String in PARTS + (["headb"] if kind in TWO_FACED else []):
			for look in LOOKS if kind not in GUISES else 1:
				var key := [kind, look, part]
				if key not in made:
					Gore.later(sculpt.bind(kind, look, part), func(m: Dictionary) -> void:
						if key not in made:
							keep(key, m))

static func keep(key: Array, m: Dictionary) -> void:
	m.mesh = Gore.mesh_of(m.arrays)
	m.erase("arrays") # the mesh is on the graphics chip now
	made[key] = m

static func sculpt(kind: String, look: int, part: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([kind, look])
	var side := rng.randf_range(-PI, PI)
	var style := {
		kind = kind, side = int(part.right(1)) if part.right(1).is_valid_int() else 0,
		skin = Color(SKINS[kind]).lerp(Color(TONES[look % 4]), TURNS.get(kind, 0.0)), shirt = Color(SHIRTS[kind][look % SHIRTS[kind].size()]), trousers = Color(TROUSERS[rng.randi() % 4]),
		hair = Color(HAIR[rng.randi() % 4]), ribs = rng.randi() % 3, sleeves = rng.randi_range(0, 4), cuff = [rng.randi_range(1, 5), rng.randi_range(1, 5)], bare = rng.randi() % 3, bones = rng.randi() % 4,
		robed = kind in ["summoner", "necromancer"], stain = Vector3(rng.randi_range(1, 6), rng.randi_range(1, 5), 0),
		salt = rng.randf() * TAU, bruise = Tint.BRUISES[(look + rng.randi()) % 4], bib = rng.randf() < 0.7, rags = rng.randf_range(0.2, 0.5),
		lay = Vector3(sin(side), rng.randf_range(-0.2, 0.2), cos(side)).lerp(Vector3.BACK, 0.35)} # which way was down while the body lay there
	if style.robed:
		style.merge({trousers = style.shirt, sleeves = 0, bones = 9, ribs = 2, bib = false, cuff = [0, 0], rags = 9.0}, true)
	style.merge(WEARS.get(kind, {}), true)
	var carved := kind.begins_with("gargoyle")
	if carved: # no clothes
		style.merge({trousers = Tint.dim(style.skin, 0.86), sleeves = 0, cuff = [0, 0], bones = 9, rags = 9.0, bib = false}, true)
	style.face = Faces.style(kind, look, rng, part == "headb")
	rng.seed = hash([kind, look, part])
	var name := part.rstrip("01") if part != "headb" else "head"
	var form := shape(kind, name)
	var d: Vector3i = form[1]
	var m := {size = form[0], dims = d, solid = PackedByteArray(), paint = PackedColorArray(), root = Vector3.ZERO if name in ["chest", "hips"] else Vector3.UP}
	var fine := 1.0 # small blocks that differ this much only look like noise
	if name == "chest" and kind not in Giants.BUILDS:
		m.stuff = 0 # muscle all the way through, and the organs are separate (innards.gd)
	if name == "head":
		m.brain = true
		m.root = Vector3.DOWN
		if kind not in Giants.BUILDS:
			m.eyes = Faces.eyes(style.face)
			m.blind = style.face.blind
			m.fine = 7
			fine = 0.5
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
			if kind in Giants.BUILDS:
				color = Color(color, Tint.guess(color))
			m.paint[i] = Tint.dim(color, 1 + rng.randf_range(-0.18, 0.12) * fine)
	if m.has("fine"): # a nose with nothing behind would fall off at the first shot
		m.full = 1
		m.cells = m.solid
		Gore.loose(m)
		m.solid = m.cells
		for key: String in ["cells", "left", "box"]:
			m.erase(key)
	m.full = m.solid.count(1)
	m.arrays = Gore.arrays(Gore.snapshot(m, m.solid))
	return m

# A statue of a zombie, with moss on the stone. What would be dark on a real zombie is only deeper.
static func stone(color: Color, c: Vector3i, d: Vector3i, rng: RandomNumberGenerator) -> Color:
	if c.y == d.y - 1 and rng.randf() < 0.3 or rng.randf() < 0.035:
		return Tint.dry("4c5a38")
	var light := lerpf(0.26, 1.0, smoothstep(0.03, 0.42, color.get_luminance()))
	return Tint.dim(Tint.dry("868983"), light * (0.72 if rng.randf() < 0.1 else 1.0))

# And what's under the stone.
static func raw(color: Color, rng: RandomNumberGenerator) -> Color:
	var light := color.get_luminance()
	if light > 0.62:
		return Tint.bone("d2c19a")
	if rng.randf() < 0.07:
		return Tint.wet("b8401c")
	return Tint.dim(Tint.wet("822622"), lerpf(0.35, 1.0, smoothstep(0.03, 0.42, light)))

# Each function below gives the colour of a block, or null for no block.

static func head(c: Vector3i, _d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	return Faces.color(c, s, rng)

static func at(c: Vector3i, d: Vector3i) -> Vector3:
	return (Vector3(c) + Vector3.ONE / 2) / Vector3(d) * 2 - Vector3.ONE

# Meat, where the skin is gone.
static func meat(rng: RandomNumberGenerator) -> Color:
	return Tint.wet(["430d0c", "5c1512", "2e0a09", "6b2419"][rng.randi() & 3])

# Cloth that has been in the ground: darker below, and stiff with blood in places.
static func cloth(color: Color, p: Vector3, s: Dictionary, rng: RandomNumberGenerator) -> Color:
	var old := Tint.lump(p * 1.3, s.salt * 2.0)
	if old > 0.4:
		return Color(color.lerp(Color("2a130c"), 0.7), Tint.DRY)
	return Color(Tint.dim(color.lerp(Color("2b2219"), clampf(0.25 - p.y * 0.25, 0, 0.5)), 0.94 if rng.randf() < 0.85 else 0.75), Tint.DRY)

static func chest(c: Vector3i, d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	if s.kind == "floater":
		return bloated(c, d, s, rng)
	var side := c.x == 0 or c.x == d.x - 1
	var end := c.z == 0 or c.z == d.z - 1
	if side and end or c.y < 2 and side and s.kind not in ["spitter", "host"] or c.y == 6 and end and side:
		return null
	var p := at(c, d)
	var middle := absf(c.x - (d.x - 1) / 2.0)
	if s.kind in ["brute", "hurler"]: # muscle, with what's left of a shirt over one shoulder
		var from_middle := absf(c.x - 5)
		if c.y < 2 and from_middle > 3.5 or c.y == 2 and from_middle > 4.5 or c.y == 6 and c.z == 0 and from_middle > 3:
			return null # narrow at the waist
		if (Vector3(c) - s.stain).length() < 1.9:
			return meat(rng)
		if s.side == 0 and c.x + c.y * 0.6 + rng.randf() < (5.2 if s.ribs else 3.4) or c.y == 0 and rng.randf() < 0.6:
			return cloth(s.shirt, p, s, rng)
		if c.z == 0 and (c.x == 5 and c.y < 6 or c.y in [1, 3] and from_middle < 3 or c.y == 4 and from_middle < 4): # chest and belly
			return Tint.dim(Tint.flesh(p, s), 0.58)
		return Tint.wet("4e1213") if rng.randf() < 0.03 else Tint.dim(Tint.flesh(p, s), 1.14 if c.z == 0 and c.y == 5 else 0.95)
	if s.kind == "headsman": # a bare belly under two straps, and an apron that starts below the belly
		if c.z == 0 and c.y == 0 or absf(absf(c.x - 4.0) - 2.0) < 0.6 and c.y > 1 and (c.z == 0 or c.y == 6) or c.y == 2 and c.z in [0, 5]:
			return Tint.dry("3b2619") if c.y != 2 or c.x != 4 or c.z else Tint.dry("8a8478")
		return meat(rng) if rng.randf() < 0.09 or c.z == 0 and c.y > 3 and absf(c.x - 4.0) < 1.5 and rng.randf() < 0.5 else Tint.dim(Tint.flesh(p, s), 1.08 if c.z == 0 and c.y == 1 else 0.96)
	if s.kind == "convict" and c.z == 3 and c.y == 5 and c.x % 2 == 0: # a number on the convict's back
		return Tint.dry("1c1410")
	if s.kind == "host" and c.z < 2 and c.y < 6 and absf(c.x - 4.5) < 3.4 - absf(c.y - 3) * 0.6: # torn open from inside
		return meat(rng) if rng.randf() < 0.7 else Tint.bone("a2946e")
	if s.kind == "spitter" and c.z == 0 and c.y < 5 and rng.randf() < 0.26: # full of acid
		return Tint.ACID
	if s.ribs < 2 and c.y > 0 and c.y < 5 and (c.x > d.x / 2 if s.ribs else c.x < d.x / 2 - 1): # the player can count the ribs, and look in between
		if c.z == 0:
			return (Tint.bone("a2946e") if rng.randf() < 0.85 else Tint.wet("7d1a18")) if c.y % 2 else null
		if c.z == 1:
			return Tint.wet("2a0508" if rng.randf() < 0.7 else "5a0c10")
	if (Vector3(c) - s.stain).length() < 1.9:
		return meat(rng)
	if s.bib and c.z == 0 and middle < 0.6 + c.y * 0.3 + rng.randf() * 0.6 and c.y > 1: # what came out of the zombie's mouth
		return Tint.dry("24100b") if rng.randf() < 0.55 else Tint.wet("30100b") if rng.randf() < 0.7 else Tint.wet("4a0c0c")
	if middle < 1.1 and c.y > 4 and c.z == 0 or c.y == 6 and middle < 1.6:
		return Tint.flesh(p, s)
	if Tint.lump(p * 1.9, s.salt + 2.0) > s.rags or rng.randf() < (0.3 if c.y == 0 else 0.03):
		return Tint.dim(Tint.flesh(p, s), 0.9)
	return cloth(s.shirt, p, s, rng)

# A round skin with nothing but gas inside, and a shirt that gave up long ago.
static func bloated(c: Vector3i, d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	var p := at(c, d)
	if p.length() > 1.0 or p.length() < 0.77:
		return null
	if p.z < -0.6 and absf(p.x) < 0.1 and absf(p.y + 0.18) < 0.12: # the navel
		return Tint.wet("2a1218")
	if (absf(p.x) > 0.5 or p.z > 0.3) and p.y > -0.35 + rng.randf() * 0.35 and rng.randf() < 0.93:
		return cloth(s.shirt, p, s, rng)
	if p.z < 0.2 and absf(p.y + 0.15) < 0.5 - absf(p.x) * 0.3 and absf(sin(p.x * 7 + 0.8)) < 0.2 + 0.1 * rng.randf(): # the skin is tearing
		return Tint.wet("6a1518") if rng.randf() < 0.75 else Tint.wet("a03a34")
	if absf(sin(p.x * 5 + sin(p.y * 6 + s.ribs) * 1.3 + p.z * 2)) < 0.17: # veins, like marble
		return Color(0.27, 0.19, 0.33, Tint.SKIN)
	if sin(p.x * 4 + s.ribs * 2) * sin(p.y * 5 + 1) * sin(p.z * 4) > 0.24: # bruises
		return Color(0.38, 0.24, 0.37, Tint.SKIN)
	return Color(0.52, 0.47, 0.25, Tint.SKIN) if p.y < -0.6 else Tint.dim(Color(s.skin, Tint.SKIN), 1.0 + p.y * 0.12)

static func hips(c: Vector3i, d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	if c.y == 0 and (c.x == 0 or c.x == d.x - 1) and (c.z == 0 or c.z == d.z - 1):
		return null
	if c.y == d.y - 1:
		return Tint.dry("75683f") if c.z == 0 and c.x in [2, 3] else cloth(s.shirt, at(c, d), s, rng) if rng.randf() < 0.35 else Tint.dry("241810")
	return cloth(s.trousers, at(c, d), s, rng)

static func thigh(c: Vector3i, d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	if s.bones == s.side and c.z == 0 and c.y in [1, 2, 3]: # chewed
		return Tint.bone("a2946e") if c.x == 1 else meat(rng)
	var p := at(c, d)
	return Tint.flesh(p, s, 1.0) if Tint.lump(p * 1.7, s.salt + s.side * 2) > s.rags + 0.1 else cloth(s.trousers, p, s, rng)

static func shin(c: Vector3i, d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	if c.z < 2 and c.y > (1 if c.z == 1 else 0):
		return null
	var p := at(c, d)
	if c.y < 2:
		if s.bare != s.side:
			return Tint.dry("1a1310")
		return Color(Tint.dim(s.skin.lerp(Color(0.17, 0.12, 0.17), 0.75 if c.z == 0 else 0.35), 0.9), Tint.SKIN) # the toes are black already
	if c.y >= s.cuff[s.side]:
		return cloth(s.trousers, p, s, rng)
	return meat(rng) if rng.randf() < 0.16 else Tint.flesh(p, s, 2.0)

static func arm(c: Vector3i, d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	var p := at(c, d)
	if s.kind in ["brute", "hurler"]: # bare, and thick with veins
		return Color(0.25, 0.16, 0.27, Tint.SKIN) if (c.x + c.y * 2 + c.z) % 7 == 0 else Tint.dim(Tint.flesh(p, s, 3.0), 1.1 if c.y in [2, 3] else 0.92)
	return cloth(s.shirt, p, s, rng) if c.y >= s.sleeves else meat(rng) if rng.randf() < 0.1 else Tint.flesh(p, s, 3.0)

static func hand(c: Vector3i, d: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	var p := at(c, d)
	if s.kind in ["brute", "hurler"]: # fists like hammers
		if c.y > 2 and (c.x == 0 or c.x == 3) and (c.z == 0 or c.z == 3) or c.y == 2 and (c.x in [0, 3] or c.z in [0, 3]):
			return null
		if c.y < 2:
			return meat(rng) if rng.randf() < 0.4 else Tint.dim(Tint.flesh(p, s, 4.0), 0.72 if c.y == 1 and c.z == 0 and c.x % 2 else 0.95)
		return Tint.flesh(p, s, 4.0) if (c.x + c.y * 2) % 6 else Color(0.25, 0.16, 0.27, Tint.SKIN)
	if c.y == 0: # claws
		return Tint.bone("241a14") if c.x != 1 and c.z == 0 or c.x == 1 and c.z == 1 else null
	var dead := Color(s.skin.lerp(Color(0.16, 0.11, 0.16), 0.72), Tint.SKIN) # the ends of the fingers went first
	if c.y == 1: # fingers
		return dead if c.z < 2 and (c.x != 1 or c.z == 1) else null
	if s.bones - 2 == s.side and c.y in [3, 4, 5]: # down to the bone
		return Tint.bone("a2946e") if c.x == 1 and c.z == 1 else meat(rng) if c.z == 2 else null
	if c.y == 2 and c.z == 2:
		return null
	if s.kind == "runner" and c.y < 5 or c.y < 3: # blood up to the wrists, and up to the elbows on runners
		return meat(rng) if rng.randf() < 0.75 else dead
	return meat(rng) if rng.randf() < 0.07 else Tint.flesh(p, s, 4.0)
