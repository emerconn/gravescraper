extends RefCounted
# What becomes of a boss's head, chest and legs. The user: the face fell off long before the boss was beaten, and the boss went on as if
# nothing had happened. So nothing a player shoots takes a whole chunk out of a boss. A hit draws blood, then takes the skin, then the flesh
# down to the bone, and here and there one block off the outside (`hit`).
# How far that goes anywhere is up to the boss's health: every block has a separate number (`grain`), smooth from one block to the next, and
# gives way once so much is lost. The numbers make wounds with a middle and an edge, the same wounds for every friend, and are the reason why a
# face says how much health is left. Eyes and teeth only ever get bloody (`is_face`), so the player always sees which boss is looking at the player.
# What really comes off comes off at set moments, and is made by hand (`loses`): at two thirds, at one third, and when the boss dies.

const Gore := preload("res://game/gore.gd")
const Tint := preload("res://game/tint.gd")
const BLOODY := 1 # how bad a block is
const RAW := 2
const BARE := 3 # to the bone
const HOLE := 4
const GONE := 9 # what `loses` says of a block that comes off. Of other blocks `loses` says a number from above, or what's to be seen inside (UNDER and on)
const UNDER := 20 # flesh, bone, brain, dark, tooth

const FLESH := Color(0.5, 0.055, 0.06, Tint.WET)
const BONE := Color(0.7, 0.62, 0.46, Tint.BONE)
const TOOTH := Color(0.72, 0.65, 0.43, Tint.BONE)
const DARK := Color(0.045, 0.008, 0.012, Tint.WET)

# Before anything happens to the piece: the colours are the same for all bosses of a kind until then.
static func prepare(piece: Dictionary) -> void:
	Gore.split(piece)
	if piece.has("sore"):
		return
	piece.sore = PackedByteArray()
	piece.sore.resize(piece.cells.size())
	piece.clean = piece.paint
	piece.paint = piece.paint.duplicate()

# For which patterns a face gives way evenly, and not one half first. Worked out by trying a hundred for each face.
const SALTS := {"boss head": 80, "hurler head": 17, "climber head": 80, "wheel eye": 17, "tailor head": 17}

# How much a block stands, 0 to 1. mid: where the block is, -0.5 to 0.5.
static func grain(mid: Vector3, i: int, salt: float) -> float:
	var v := sin(mid.x * 11 + salt + 1.7 * sin(mid.y * 7 + salt)) + sin(mid.y * 10 + 2.1 + 1.5 * sin(mid.z * 8 + salt * 1.3)) + sin(mid.z * 9 + salt * 0.7 + 1.6 * sin(mid.x * 6 + 1.0))
	return clampf(0.5 + v * 0.2 + (posmod(i * 37, 11) - 5) * 0.01, 0, 1)

# How bad a block may get, with this share of the boss's health lost.
static func most(grain_of: float, i: int, lost: float) -> int:
	if grain_of < lost * 0.45 - 0.08 and posmod(i * 53, 9) < 7:
		return HOLE
	if grain_of < lost * 0.75 - 0.08:
		return BARE
	if grain_of < 0.03 + lost * 0.92:
		return RAW
	return BLOODY if grain_of < 0.1 + lost * 1.15 else 0

# A hit. kind and part say which boss and piece. Returns how many blocks look worse than before; blocks that came off are in `torn`, and what tore
# along with the torn blocks is in `shed`, for a scrap that flies off.
static func hit(piece: Dictionary, kind: String, part: String, at: Vector3, radius: float, lost: float) -> int:
	prepare(piece)
	var d: Vector3i = piece.dims
	var g := Gore.grid(d)
	var near: PackedInt32Array = g.near
	var middles: PackedVector3Array = g.mid
	var shape := Vector3(randf_range(0.8, 1.35), randf_range(0.8, 1.35), randf_range(0.8, 1.35)) * radius
	var low := Gore.cell_at(piece, at - shape * 1.1)
	var high := Gore.cell_at(piece, at + shape * 1.1)
	var cells: PackedByteArray = piece.cells
	var sore: PackedByteArray = piece.sore
	var paint: PackedColorArray = piece.paint
	var solid: PackedByteArray = piece.solid
	var torn: PackedByteArray = piece.get("torn", PackedByteArray())
	torn.resize(cells.size())
	var shed := PackedByteArray()
	shed.resize(cells.size())
	for key in ["cells", "sore", "paint", "torn"]: # changed in here and handed back, or each change copies the whole array
		piece.erase(key)
	var size: Vector3 = piece.size
	var salt := float(SALTS.get(kind + " " + part, hash(kind + part) % 100))
	var worse := 0
	var cloth: bool = piece.get("stuff", -1) == Gore.LINEN
	for z in range(low.z, high.z + 1):
		for y in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				var i := x + d.x * (y + d.y * z)
				if not cells[i]:
					continue
				var far := ((middles[i] * size - at) / shape).length()
				if far > 1.1 or far > 0.5 and randf() < (far - 0.4) * 0.9:
					continue
				var open := -1
				var behind := -1
				for k in 6:
					var other := near[i * 6 + k]
					if other < 0 or not cells[other]:
						open = k
						if other < 0 or not solid[other]: # the block is on the outside
							behind = near[i * 6 + (k ^ 1)]
				if open < 0:
					continue
				var may := most(grain(middles[i], i, salt), i, lost)
				if is_face(kind, part, middles[i] * 2):
					may = BLOODY if may > BLOODY and posmod(i * 29, 5) < 2 else 0
				var to := mini(sore[i] + (2 if far < 0.5 else 1), may)
				if to <= sore[i]:
					continue
				worse += 1
				if to == HOLE:
					if behind >= 0 and (cells[behind] or cloth): # never more than one deep
						cells[i] = 0
						torn[i] = 1
						continue
					to = BARE
					if sore[i] == BARE:
						worse -= 1
						continue
				if to > BLOODY:
					shed[i] = 1
				sore[i] = to
				paint[i] = look(piece, i, to)
	piece.cells = cells
	piece.sore = sore
	piece.paint = paint
	piece.torn = torn
	piece.shed = shed
	return worse

# The colour of a block, with `bad` for how bad the block is.
static func look(piece: Dictionary, i: int, bad: int) -> Color:
	var clean: Color = piece.clean[i]
	var some := posmod(i * 37, 11)
	var much: float = Gore.DARK[some]
	match piece.get("stuff", -1):
		Gore.LINEN:
			return [clean, Color(clean.lerp(Color(0.24, 0.02, 0.02), 0.62), Tint.WET), Tint.dim(Color(0.27, 0.022, 0.026, Tint.WET), 0.6 + much * 0.4), Tint.dim(Color(0.14, 0.012, 0.016, Tint.WET), 0.6 + much * 0.4)][bad]
		Gore.JELLY: # an eye: first the eye is bloodshot
			return [clean, Color(clean.lerp(Color(0.5, 0.04, 0.03), 0.8 if posmod(i * 29, 5) < 2 else 0.12), Tint.WET), Tint.dim(Color(0.36, 0.025, 0.03, Tint.WET), 0.5 + much * 0.5), Tint.dim(Color(0.13, 0.01, 0.014, Tint.WET), much)][bad]
	match bad:
		BLOODY:
			return Color(clean.lerp(Gore.STAIN, 0.45 + 0.4 * float(i & 1)), Tint.WET)
		RAW:
			return Tint.dim(FLESH, much)
		BARE:
			return Tint.dim(FLESH, much * 0.8) if some == 4 else Tint.dim(BONE, 0.72 + some * 0.028)
	return clean

# How the piece looks to a friend who comes when the boss is already hurt.
static func ages(piece: Dictionary, kind: String, part: String, lost: float) -> void:
	for k in 14:
		hit(piece, kind, part, Vector3(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4), randf_range(-0.5, 0.1)) * piece.size, 0.2 * piece.size.x, lost)
	piece.erase("torn")
	piece.erase("shed")

# --- What stays: eyes and teeth. p: where on that part, -1 to 1 each way. The front is -z ---

static func is_face(kind: String, part: String, p: Vector3) -> bool:
	var x := absf(p.x)
	match kind + " " + part:
		"boss head":
			return p.z < -0.5 and p.y > -0.75 and p.y < -0.25 or p.z < -0.78 and p.y > 0.0 and p.y < 0.42 and x > 0.16 and x < 0.7
		"hurler head":
			return p.z < -0.5 and p.y < 0.62 and x < 0.42 + 0.16 * sin((p.y + 1) * 1.9) or p.z < -0.75 and x > 0.55 and x < 0.92 and p.y > 0.1 and p.y < 0.45
		"tailor head":
			return p.z < -0.35 and Vector2((x - 0.42), (p.y - 0.12) * 1.3).length() < 0.3 or p.z < -0.6 and x < 0.62 and absf(p.y + 0.5) < 0.16
		"climber head":
			return p.y < -0.42 and p.z < 0.25 or p.z < -0.35 and Vector2(x - 0.4, (p.y - 0.14) * 1.12).length() < 0.38
		"climber jaw":
			return p.y > -0.1
		"wheel eye":
			return p.z < 0 and Vector2(p.x, p.y).length() < 0.5
	return false

# --- What comes off at set moments ---

# What becomes of each block then is the same for all bosses of a kind. The work takes too long for the frame of the change, so a boss that comes has the blocks
# worked out on the other thread (`plan`).
static var plans := {}

static func plan(kind: String, part: String, d: Vector3i) -> void:
	for phase: int in [1, 2, 3]:
		var key := "%s %s %d" % [kind, part, phase]
		if key not in plans:
			Gore.later(planned.bind(kind + " " + part, phase, d), func(made: PackedByteArray) -> void: plans[key] = made)

static func planned(whose: String, phase: int, d: Vector3i) -> PackedByteArray:
	var made := PackedByteArray()
	var middles: PackedVector3Array = Gore.grid(d).mid
	for i in middles.size():
		made.append(by_hand(whose, phase, middles[i] * 2, i))
	return made

# phase: 1 at two thirds of the boss's health, 2 at one third. Changes the piece and returns the blocks that came off, for a caller that wants to throw
# the blocks.
static func loses(piece: Dictionary, kind: String, part: String, phase: int) -> PackedByteArray:
	prepare(piece)
	var key := "%s %s %d" % [kind, part, phase]
	if key not in plans:
		plans[key] = Gore.alone(planned.bind(kind + " " + part, phase, piece.dims))
	var plan_of: PackedByteArray = plans[key]
	var cells: PackedByteArray = piece.cells.duplicate()
	var paint: PackedColorArray = piece.paint.duplicate()
	var sore: PackedByteArray = piece.sore
	var under: Dictionary = piece.get("under", {}).duplicate()
	var off := PackedByteArray()
	off.resize(cells.size())
	for i in plan_of.size():
		var bad := plan_of[i]
		if not bad or not cells[i]:
			continue
		if bad == GONE:
			cells[i] = 0
			off[i] = 1
		elif bad >= UNDER:
			var some := 0.7 + 0.05 * posmod(i * 37, 11)
			under[i] = Tint.dim([FLESH, BONE, Color(0.62, 0.3, 0.34, Tint.WET), DARK, TOOTH][bad - UNDER], some)
		elif bad > sore[i]:
			sore[i] = bad
			paint[i] = look(piece, i, bad)
	piece.cells = cells
	piece.paint = paint
	piece.sore = sore
	piece.under = under
	piece.erase("torn")
	Gore.loose(piece)
	return off

# A lump with a rough edge: under 1 is inside.
static func lump(p: Vector3, at: Vector3, wide: Vector3, i: int) -> float:
	return ((p - at) / wide).length() + (posmod(i * 53, 7) - 3) * 0.035

# Whether blood has run down there from `top`: each column of blocks to a different length.
static func ran(p: Vector3, across: float, top: float, longest: float) -> bool:
	var column := absf(sin(floorf(across * 7.5) * 12.9)) # 0 to 1
	return p.y < top and p.y > top - longest * column

static func by_hand(whose: String, phase: int, p: Vector3, i: int) -> int:
	var x := absf(p.x)
	var chips := posmod(i * 29, 5) # 0 to 4, all mixed up
	match whose:
		"boss head":
			var crown := lump(p, Vector3(-0.35, 1.05, 0.15), Vector3(0.85, 0.52, 0.95), i)
			if phase == 1: # the bell split on the ram's head, and the ram broke the gravestone over the skull: the crown is stove in on one side
				var hole := lump(p, Vector3(-0.66, 0.95, -0.55), Vector3(0.74, 0.58, 0.95), i)
				if hole < 1 and p.y > 0.44:
					return GONE
				if hole < 1.35 and p.y > 0.4:
					return RAW if chips < 3 else BARE
				if p.z < -0.8 and p.x > -0.2 and absf(p.y - 0.68 + 0.13 * float(int((p.x + 1) * 5) % 2)) < 0.07: # and a crack goes on to the other side
					return GONE
				if (p.z < -0.75 or p.x < -0.75) and p.x < -0.05 and ran(p, p.x + p.z, 0.7, 1.5):
					return RAW
			elif phase == 2: # half the ram's crown is gone, one eye hangs out on the nerve, and that cheek is torn open to the molars
				if crown < 1:
					return GONE
				if p.x > 0.1 and p.x < 0.74 and p.y > -0.02 and p.y < 0.5: # the eye's socket
					if p.z < -0.62:
						return GONE
					if p.z < -0.3:
						return UNDER + 3 if x < 0.62 else UNDER
				var cheek := p.x > 0.5 and p.y > -0.85 and p.y < -0.12 and p.z < 0.25 + 0.15 * sin(p.y * 9)
				if cheek and p.x > 0.72:
					return GONE
				if cheek and p.x > 0.55: # what was behind the cheek
					return UNDER + 3 if absf(p.y + 0.5) < 0.09 or p.y > -0.24 else UNDER + 4 if posmod(int((p.z + 1) * 7.5), 3) else UNDER + 3
				if p.x > 0.3 and p.y < 0.55 and (p.z < -0.6 or p.x > 0.8) and ran(p, p.z - p.x, 0.0, 1.3):
					return RAW
				if p.y > 0.3 and crown < 1.3:
					return RAW if chips < 3 else BARE
			elif p.y > 0.5 + 0.1 * (chips - 2) * 0.7: # everything over the eyes
				return GONE
			elif p.y > 0.2 and p.z > -0.7:
				return UNDER + 2 if x < 0.62 and p.z < 0.7 else UNDER + 1
		"tailor head": # the porcelain breaks: first half of the face, then all of the porcelain, and then the head
			var edge := p.x * 0.9 + 0.18 * sin(p.y * 6) + 0.1 * (chips - 2)
			if phase < 3 and p.z < -0.5 and (edge > 0.1 or phase == 2):
				if p.z < -0.86:
					return GONE
				if p.y < -0.28 and p.y > -0.72: # teeth, too many, where the smile was
					return UNDER + 4 if int((p.x + 1) * 8) % 2 else UNDER + 3
				if Vector2((x - 0.42), (p.y - 0.12) * 1.3).length() < 0.3:
					return UNDER + 3
				return RAW if chips < 3 else BARE
			if phase == 3 and p.y > -0.1 + 0.12 * (chips - 2):
				return GONE if p.y > 0.3 else UNDER + 2
		"hurler head": # split from the brow to the chin already
			if phase == 1: # the scalp stuck to the sack, and an ear
				var scalp := lump(p, Vector3(-0.45, 1.05, -0.45), Vector3(0.75, 0.42, 0.75), i)
				if scalp < 1 or p.x > 0.84 and lump(p, Vector3(0.95, 0.02, 0.05), Vector3(0.3, 0.42, 0.45), i) < 1:
					return GONE
				if p.y > 0.55 and scalp < 1.8:
					return RAW if chips < 3 else BARE
				if x > 0.84 and lump(p, Vector3(0.95, 0.02, 0.05), Vector3(0.3, 0.6, 0.65), i) < 1:
					return RAW
				if (p.z < -0.75 or p.x < -0.75) and ran(p, p.x - p.z, 0.72, 1.0):
					return RAW
			elif phase == 2: # the split goes on through the brow and deep into the head, with teeth all the way in, and has torn one eye out
				var gape := 0.2 + 0.05 * sin(p.y * 11)
				if p.z < -0.05 - p.y * 0.25 and p.y > -0.85:
					if x < gape:
						return GONE
					if x < gape + 0.15 and p.z > -0.8 and p.y < 0.55:
						return UNDER + 4 if int((p.y + 1) * 8) % 2 and p.z > -0.65 or p.z < -0.65 and int((p.y + 1) * 8) % 2 == 0 else UNDER
				if p.x < -0.42 and p.y > 0.02 and p.y < 0.52:
					if p.z < -0.6:
						return GONE
					if p.z < -0.3:
						return UNDER + 3
				if p.x < -0.3 and p.z < 0.3 and absf(p.y + 0.2 + 0.1 * p.x) < 0.09: # that half of the jaw hangs
					return GONE
				if p.x < -0.2 and p.y < 0.1 and (p.z < -0.7 or p.x < -0.8) and chips < 4:
					return RAW
				if p.y > 0.5 and x < gape + 0.3 and p.z < 0.3:
					return RAW if chips < 3 else BARE
			elif p.x < 0.06 * (chips - 2) - 0.05: # the head comes apart there
				return GONE
			elif p.x < 0.5 and x < 0.8 and p.y > -0.1:
				return UNDER + 2 if p.y < 0.75 and absf(p.z) < 0.7 else UNDER + 1
		"climber head": # hollow, but for a brain
			var deep := pow(x, 2.6) + pow(absf(p.z), 2.8) + pow(maxf(p.y, 0), 2.6) < 0.5
			var hole := 9.0
			if phase == 1: # what the climber hit on the way down: a hole over one eye, and the other eye is gone, brow and all
				hole = lump(p, Vector3(-0.6, 0.72, -0.5), Vector3(0.52, 0.46, 0.62), i)
				var socket := lump(p, Vector3(0.44, 0.24, -0.85), Vector3(0.44, 0.42, 0.42), i)
				if socket < 1:
					return GONE
				if socket < 1.7 and p.z > -0.76: # the player looks right into the climber's head
					return UNDER + 3
				if socket < 1.35:
					return RAW if chips < 3 else BLOODY
				if p.z < -0.5 and p.x > 0.1 and p.x < 0.8 and ran(p, p.x, 0.0, 0.7):
					return RAW
			elif phase == 2: # where the mast went in, a cheek, and some teeth
				hole = lump(p, Vector3(0.4, 0.9, 0.0), Vector3(0.62, 0.5, 0.7), i)
				if p.y < -0.5 and p.z < -0.66 and (p.x > 0.0 and p.x < 0.36 or p.x > -0.72 and p.x < -0.36 and p.y < -0.74 + 0.04 * chips):
					return GONE
				if p.x < -0.5 and p.y > -0.42 and p.y < 0.0 + 0.08 * sin(p.z * 9) and p.z > -0.8 and p.z < 0.2: # sinews, and nothing behind the sinews
					return UNDER + 3 if p.x > -0.62 else GONE if posmod(int((p.z + 1) * 9.5), 3) else RAW
			else:
				hole = lump(p, Vector3(0, 0.95, -0.1), Vector3(1.3, 0.78, 1.25), i)
			if hole < 1:
				return GONE if not deep else UNDER + 2
			if hole < 1.35:
				return RAW if chips < 3 else BARE
		"climber jaw":
			if p.y > -0.1 and p.z < -0.6 and (phase == 1 and p.x > 0.43 and p.y > 0.25 + 0.1 * chips or phase == 2 and p.x < -0.0 and p.x > -0.43 and p.y > 0.05 * chips):
				return GONE
		"wheel eye":
			var out := p.length()
			if phase == 1: # a gash, and half of the gash full of blood
				var gash := absf((p.y - 0.62) + (p.x + 0.1) * 0.62 + 0.05 * sin(p.x * 14)) # how far off that line
				if p.z < 0.1 and p.x < 0.72 and p.x > -0.85 and gash < 0.1:
					return GONE if out > 0.84 else 0
				if p.z < 0.2 and gash < 0.24:
					return RAW if chips < 4 else BLOODY
				if p.z < 0.3 and p.y - 0.4 + p.x * 0.5 > -0.25 and Vector2(p.x, p.y).length() > 0.52 and chips < 4:
					return BLOODY
			elif phase == 2: # something has burst in the eye, and runs out
				var bite := lump(p, Vector3(-0.66, -0.42, -0.68), Vector3(0.5, 0.52, 0.6), i)
				if bite < 1:
					return GONE if out > 0.72 else 0
				if bite < 1.4:
					return RAW if chips < 3 else BARE
				if p.y < -0.42 and p.z < 0.1 and p.x < -0.1 and ran(p, p.x - p.z, -0.4, 1.0): # and down the eye
					return RAW
				if p.z < 0 and absf(p.y + 0.02 - p.x * 0.4) < 0.06 and p.x > 0.05: # and the slit has torn
					return GONE if out > 0.86 else UNDER + 3
				if p.z < 0.4 and Vector2(p.x, p.y).length() > 0.52 and chips < 3:
					return RAW if chips < 1 else BLOODY
		"wheel lid":
			var hole := lump(p, Vector3(0.42, -0.2, -0.75), Vector3(0.24, 0.95, 0.5), i) if phase == 1 else lump(p, Vector3(-0.35, -0.4, -0.75), Vector3(0.4, 0.9, 0.6), i)
			if hole < 1:
				return GONE
			if hole < 1.4:
				return RAW if chips < 3 else BLOODY
	return 0
