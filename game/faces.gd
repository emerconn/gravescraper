extends RefCounted
# Faces: the heads of all zombies that aren't bosses, in blocks half as big as the blocks of the bodies (bodies.gd). Each face is put together from
# what has happened to the face: the mouth, the nose, the eyes, the hair, how much of the skull shows. The parts are picked so that the four looks
# of a common kind never have the same mouth or the same hair. Kinds with lists in `style` may have the same mouth twice.
# A head is 13 blocks wide (0-12, the middle is 6), 14 high (0 is where the head sits on the neck) and 13 deep. z 0 is only for what sticks
# out: the brow, the nose, the cheekbones. The flat of the face is at z 1, and the sockets are two blocks deep.

const Tint := preload("res://game/tint.gd")
const DIMS := Vector3i(13, 14, 13)
const WIDE := [3, 4, 4, 5, 5, 5, 5, 5, 5, 5, 6, 6, 5, 4] # from the middle to the side, row by row
const FRONT := [3, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 3]
const BACK := [9, 9, 9, 9, 10, 11, 12, 12, 12, 12, 12, 12, 11, 10]
const MOUTHS := ["open", "sewn", "grin", "jawless", "torn", "gape"]
const HAIRS := ["patches", "none", "strands", "crown", "long"]
const NOSES := ["gone", "half", "whole", "gone"]
const EYES := [Vector3(-0.0923, 0.06, -0.148), Vector3(0.0923, 0.06, -0.148)] # on a head 0.4 wide, and a little behind the brow
const EYE := Vector3(0.06, 0.046, 0.03)

static var hull := PackedByteArray() # what every head has: 0 no block, 1 deep inside, 2 near enough to the outside to be painted

static func shell() -> PackedByteArray:
	if hull:
		return hull
	var there := PackedByteArray()
	there.resize(DIMS.x * DIMS.y * DIMS.z)
	for i in there.size():
		var c := Vector3i(i % DIMS.x, i / DIMS.x % DIMS.y, i / (DIMS.x * DIMS.y))
		var wide: float = WIDE[c.y] + 0.5
		var deep: float = (BACK[c.y] - FRONT[c.y] + 1) / 2.0
		var out := pow(absf(c.x - 6) / wide, 3.4) + pow(absf(c.z - (BACK[c.y] + FRONT[c.y]) / 2.0) / deep, 3.4)
		if out <= 1.0:
			there[i] = 1 if absf(c.x - 6) < 2.5 and c.z > 5 and c.z < 9 and c.y > 5 and c.y < 10 or out < 0.12 and c.y > 1 and c.y < 11 and c.z > 5 else 2
	hull = there
	return hull

# What this one has been through. other: the second face that goes with the same body (Bodies.TWO_FACED).
static func style(kind: String, look: int, rng: RandomNumberGenerator, other := false) -> Dictionary:
	var shift := absi(hash(kind)) % 7 + 3 * int(other) # so that two kinds don't begin with the same
	if other:
		look = (look + 2) % 4
	var s := {mouth = MOUTHS[(look + shift) % MOUTHS.size()], hair = HAIRS[(look + shift * 2) % HAIRS.size()], nose = NOSES[(look + shift) % NOSES.size()],
		hangs = -1, blind = -1, bone = [-1, 1, 0][rng.randi() % 3], cries = rng.randi() % 3, ears = [rng.randf() < 0.65, rng.randf() < 0.65], brow = [2, 4, 2, 0][(look + shift) % 4], cheek = rng.randi() % 2 * 2 - 1, skew = [-1, 0, 0, 1][rng.randi() % 4]}
	match (look + shift) % 4:
		0: s.hangs = rng.randi() % 2
		2: s.blind = rng.randi() % 2
	match kind:
		"spitter": # spitters retch all day: nothing holds a spitter's mouth shut
			s.merge({mouth = ["gape", "torn", "jawless", "gape"][look], hair = ["strands", "none", "patches", "none"][look], hangs = -1}, true)
		"runner":
			s.merge({mouth = (["grin", "open", "torn", "grin"] if not other else ["sewn", "gape", "jawless", "torn"])[look]}, true)
		"summoner", "necromancer":
			s.merge({mouth = ["sewn", "grin", "sewn", "open"][look], hair = "none", hangs = -1, blind = -1, bone = -1}, true)
		"brute":
			s.merge({mouth = ["grin", "torn", "open", "sewn"][look], hair = ["none", "patches", "none", "crown"][look], hangs = -1}, true)
		"gargoyle", "gargoyle_raw":
			s.merge({mouth = ["grin", "gape", "open", "grin"][look], hair = "none", hangs = -1, blind = -1, nose = "gone"}, true)
		"soldier":
			s.merge({mouth = "torn", hair = "crown", hangs = -1, blind = 0}, true)
		"convict":
			s.merge({mouth = "sewn", hair = "none", hangs = 1, blind = -1, nose = "half"}, true)
	return s

# Where the zombie's eyes are, on a head 0.4 wide: [left, right]. `blind` is the eye that is gone, if any.
static func eyes(f: Dictionary) -> Array:
	var all: Array = EYES.duplicate()
	if f.hangs >= 0:
		all[f.hangs] = Vector3(all[f.hangs].x * 1.05, -0.045, -0.21)
	return all

# The colour of a block of the face, or null for none.
static func color(c: Vector3i, s: Dictionary, rng: RandomNumberGenerator) -> Variant:
	if s.kind == "headsman":
		return hood(c, rng)
	var there := shell()[c.x + DIMS.x * (c.y + DIMS.y * c.z)]
	if there == 1:
		return Tint.DEEP
	var f: Dictionary = s.face
	var x := c.x - 6
	var ax := absi(x)
	var y := c.y
	var z := c.z
	if z == 0:
		return relief(x, y, s, f)
	if ax > 4 and y > 5 and y < 9 and z > 5 and z < 8: # an ear, or where the ear was
		if f.ears[int(x > 0)]:
			return Tint.dim(s.skin, 0.5 if z == 6 and y == 7 and ax == 6 else 0.92)
		return null if ax == 6 else Tint.wet("52090c") if rng.randf() < 0.7 else Tint.BLACK
	if there == 0:
		return null
	var front := z < 5
	var skin: Color = s.skin
	# The mouth, and what's under the mouth.
	if front and y < 6:
		var m: Variant = mouth(x - (f.skew if y < 3 else 0), y, z, s, f, rng)
		if m is Color:
			return m
		if m == null:
			return null
	# The eyes.
	if front and (y == 8 or y == 9):
		var blind: bool = f.blind == int(x > 0)
		var empty: bool = f.hangs == int(x > 0) or blind
		if ax > 1 and ax < 5:
			if ax == f.brow and y == 9 and z < 3 and not empty: # the zombie frowns, or is in pain
				return ring(skin, 0.7)
			if z < 3:
				return null
			return Tint.wet("3a0508") if empty and (ax == 3 or rng.randf() < 0.5) else Tint.BLACK
		if ax == 5 and z == 1:
			return null
		if ax == 1 and z < 3 or ax == 5:
			return Tint.wet("4a1418") if empty and rng.randf() < 0.5 else ring(skin, 0.75)
	if front and z < 3 and ax > 0 and ax < 6 and (y == 7 or y == 10):
		return ring(skin, 0.6 if y == 7 else 0.45)
	# The nose.
	if z < 3 and y > 4 and y < 8 and f.nose != "whole":
		if ax == 0 or ax == 1 and y < 7 and (f.nose == "gone" or x == f.cheek):
			return null if z == 1 else Tint.wet("1c0407")
	# What's under the scalp.
	if f.bone and y > 8 and x * f.bone > 0 and z > 1 and z < 10:
		if y > 10 and ax > 2 and z > 3 and z < 8 and (y > 11 or ax > 4): # a hole in the skull, and what's in there
			return null if y > 12 or ax > 5 or rng.randf() < 0.25 else Tint.wet("a8596a") if rng.randf() < 0.7 else Tint.wet("5c1a26")
		if y > 9 + int(z > 7) and ax > 1 or y == 9 and ax > 3 and z > 3:
			return Tint.bone("a3956f") if rng.randf() < 0.86 else Tint.wet("5a0c0e")
		if ax > 0 or y == 9:
			return Tint.wet("6a1014") if rng.randf() < 0.7 else Tint.wet("3a0709") # where the skin was torn off
	# Hair.
	var h: Variant = hair(x, y, z, s, f, rng)
	if h != null:
		return h
	return face_skin(Vector3(c), s, f, rng)

# What sticks out in front: the brow, the nose, the cheekbones, stitches, and what an eye hangs from.
static func relief(x: int, y: int, s: Dictionary, f: Dictionary) -> Variant:
	var ax := absi(x)
	var skin: Color = s.skin
	if f.hangs >= 0 and y > 4 and y < 10 and x == (3 if f.hangs else -3): # the zombie's eye hangs from this block
		return Tint.wet("6a1016") if y > 5 else null
	if y == 10 and ax > 0 and ax < 5:
		return Tint.dim(skin, 0.8 if ax > 1 else 0.68)
	if y > 5 and y < 9 and f.nose != "gone":
		if f.nose == "whole" and (ax == 0 or ax == 1 and y == 6) or f.nose == "half" and (x == 0 and y > 6 or x == -f.cheek and y == 6):
			return Tint.dim(skin, 1.06 if y > 6 else 0.86)
	if y == 7 and ax > 2 and ax < 5:
		return Tint.dim(skin, 1.08)
	if y == 1 and ax < 3 and f.mouth not in ["jawless", "gape"]:
		return Tint.dim(skin, 0.95)
	if y > 1 and y < 5 and f.mouth == "sewn" and ax < 5 and ax % 2 == 0: # thread
		return Tint.dry("120c0a")
	return null

# The zombie's mouth. False where there's nothing but skin.
static func mouth(x: int, y: int, z: int, s: Dictionary, f: Dictionary, rng: RandomNumberGenerator) -> Variant:
	var ax := absi(x)
	var tooth := ax < 4 and z == 1
	match f.mouth:
		"sewn": # shut with thread, and the lips swell around the thread
			if z == 1 and y == 3 and ax < 5:
				return Tint.wet("1a0406")
			if z == 1 and (y == 2 or y == 4) and ax < 5:
				return Tint.wet("4c1218") if ax % 2 == 0 else Tint.dim(s.skin, 0.62)
			return false
		"grin": # no lips at all
			if ax > 4 or y < 1 or z > 2:
				return false
			if z == 2:
				return Tint.wet("2a0508")
			if y == 1 or y == 5:
				return Tint.wet("5a1015") if ax < 4 or y == 5 else false
			if y == 3:
				return Tint.BLACK if (x + 9) % 3 else teeth(rng)
			return Tint.BLACK if x == f.cheek * 2 else teeth(rng)
		"jawless": # the jaw is gone, and the tongue hangs down
			if y == 5 and z < 3 and ax < 5:
				return Tint.wet("5a1015")
			if y == 4 and ax < 5:
				return teeth(rng) if tooth and x != f.cheek else Tint.BLACK if z < 3 and ax < 4 else Tint.wet("4a0b10")
			if y < 4 and z < 5:
				if ax < 2 and z == 3 and y > 0 or x == f.cheek and z == 2 and y > 0 and y < 3:
					return Tint.wet("7c2a38") if ax == 0 else Tint.wet("5c1a26")
				if z == 4 and ax < 4:
					return Tint.wet("2c0609")
				return null
			return false
		"gape": # the jaw is out of joint, down on the chest
			if y == 5 and z < 3 and ax < 4:
				return teeth(rng) if tooth and ax % 2 == 0 else Tint.BLACK
			if y > 1 and y < 5 and ax < 4:
				return null if z < 4 else Tint.wet("1a0306")
			if y == 1 and ax < 4 and z < 3:
				return teeth(rng) if tooth and ax % 2 else Tint.wet("4a0b10")
			if ax == 4 and y > 1 and y < 5: # the cheeks are all stretched
				return Tint.wet("5a1015") if rng.randf() < 0.55 else Tint.dim(s.skin, 0.6)
			return false
	# "open" and "torn"
	if f.mouth == "torn" and x * f.cheek > 2 and y > 1 and y < 6: # this cheek's gone, back to the ear
		if ax > 4 or ax == 4 and z == 1:
			return null
		if y == 3:
			return Tint.BLACK
		return teeth(rng) if y in [2, 4] and z % 2 == 0 else Tint.wet("52090c")
	if ax < 4:
		if y == 3:
			return null if z < 4 else Tint.wet("1a0306")
		if y == 4 or y == 2:
			if z == 1:
				return teeth(rng) if (x + y) % 2 == 0 and x != f.cheek * 3 else Tint.wet("30070a")
			return Tint.wet("30070a") if z == 2 else false
	if (y == 5 or y == 1) and z == 1 and ax < 4: # what's left of the lips
		return Tint.dim(s.skin.lerp(Tint.LIPS, 0.6), 0.85)
	return false

static func teeth(rng: RandomNumberGenerator) -> Color:
	return Tint.bone(["b5a67a", "a08e5e", "7a6840", "c2b48c"][rng.randi() % 4]) if rng.randf() < 0.93 else Tint.wet("4a0b10")

static func hair(x: int, y: int, z: int, s: Dictionary, f: Dictionary, rng: RandomNumberGenerator) -> Variant:
	var there := false
	var ax := absi(x)
	match f.hair:
		"none": return null
		"patches": there = y > 8 and (y > 10 or z > 5) and sin(x * 1.1 + f.cheek) * sin(z * 0.9 + y * 0.5) > 0.1
		"strands": there = (y > 11 or z > 9 or ax > 4 and z > 4) and y > 2 and (x * 5 + z * 3) % 4 != 0 and (y > 6 or (x * 7 + z * 5) % 3 == 0)
		"crown": there = (z > 7 or ax > 4 and z > 3) and y > 6 and y < 12 # bald on top
		"long": there = y > 11 or y == 11 and z > 1 or (ax > 4 and z > 3 or z > 8) and y > 1 + absi(x * 3 + z) % 3
	if not there or rng.randf() < 0.06:
		return null
	return Tint.dim(s.hair, 0.75 if (x + z) % 2 else 1.1)

# Bruises, veins and where the blood sank to, which a face this near can show.
static func face_skin(c: Vector3, s: Dictionary, f: Dictionary, rng: RandomNumberGenerator) -> Color:
	var x := c.x - 6
	var ax := absf(x)
	if f.cries and c.z < 2 and c.y < 7 and c.y > 1 and (ax == 3 if f.cries == 1 else x == 2 * f.cheek or x == -4 * f.cheek): # blood ran out of the eyes
		return Tint.wet("3a100b")
	if c.y < 6 and c.z < 2 and ax < 4 and f.mouth != "sewn" and rng.randf() < 0.5 - ax * 0.05: # and out of the mouth
		return Tint.wet("4c0a0d") if rng.randf() < 0.4 else Tint.dry("2c120c")
	var p := (c + Vector3.ONE / 2) / Vector3(DIMS) * 2 - Vector3.ONE
	var skin: Color = Tint.flesh(p * 0.9, s, 0.2)
	if c.y > 3 and c.y < 7 and ax > 3 and c.z < 5: # hollow cheeks
		skin = Tint.dim(skin.lerp(Tint.HOLLOW, 0.4), 0.8)
	elif c.y > 10 and c.z < 3:
		skin = Tint.dim(skin, 1.08)
	return skin if rng.randf() > 0.025 else Tint.wet("5a0c0e")

static func ring(skin: Color, much: float) -> Color:
	return Color(skin.lerp(Tint.HOLLOW, much), Tint.SKIN)

# A leather hood with two holes, and blood ran down out of the top.
static func hood(c: Vector3i, rng: RandomNumberGenerator) -> Variant:
	var there := shell()[c.x + DIMS.x * (c.y + DIMS.y * c.z)]
	if there == 1:
		return Tint.DEEP
	if there == 0 or c.z == 0:
		return Tint.dry("120d0b") if c.z == 0 and c.y == 10 and c.x > 1 and c.x < 11 else null
	var ax := absi(c.x - 6)
	if c.z < 4 and c.y > 7 and c.y < 10 and ax > 1 and ax < 5:
		return null if c.z < 3 else Tint.BLACK
	if absi(c.x - 5) < 3 and c.z > 2 and c.z < 8 and c.y > 10 or c.z < 3 and (c.x == 6 and c.y > 3 or c.x == 7 and c.y in [2, 3, 4, 7, 10, 11] or c.x == 4 and c.y > 9 or c.x == 5 and c.y > 5 and c.y < 9):
		return Tint.wet("6a0f0c") if rng.randf() < 0.8 else Tint.wet("a01414")
	if c.y < 2 or ax == 0 and c.z > 9 or c.y == 5 and c.z < 4: # seams
		return Tint.dry("3a2c22")
	return Tint.dry("1d1815" if rng.randf() < 0.8 else "2a211b")
