extends RefCounted
# The church windows: eight pictures of coloured glass and lead, made of blocks of 3 cm like every wall. The user, about the first windows: "just big blocks of varying
# colors". A picture is a list of shapes from the back to the front. Each shape is a piece of glass, big shapes are cut into smaller pieces, and wherever two pieces meet there's lead.
# The same picture falls on the floor as light (`thrown`). Worked out on the other thread, once for each window (Gore.later).

const WIDE := 30 # blocks
const TALL := 64
const SPRINGS := 38 # from here on the window narrows to a point
const N := 64 # the picture is square, because the shader wants square pictures
const GLOWS := 1.0 # how much light comes through
const LEAD := Color("0c0c10")
const GLASS := {ruby = "b8341c", rust = "8a3a1a", amber = "d8842a", gold = "e0b040", straw = "e8d890", leaf = "3c9a50", moss = "2c5a34", sea = "2a8a96", sky = "6aa8e0", cobalt = "2a56c8", night = "18225a", violet = "7a3cc0", plum = "461c6e", bone = "e4dcc0", ash = "9a96a8", flesh = "a4b080", soot = "14121c"}

# Shapes: [what, colour, numbers ...]. x is 0 in the middle, y is 0 at the foot. "o": middle x, y, half as wide, half as high. "p": corners. "l": from, to, how thick.
# A colour with "/" is cut into pieces, a colour with "." is painted on the glass, without lead around.
const PICTURES := [
	# A saint of bones with a candle
	{back = ["cobalt", "night", "cobalt"], rays = [0, 45, 14], shapes = [["o", "gold/", 0, 45, 11, 11], ["o", "straw", 0, 45, 8, 8], ["p", "plum/", -13, 0, -9, 26, -5, 38, 5, 38, 9, 26, 13, 0], ["p", "violet/", -8, 0, -5, 30, 0, 36, 5, 30, 8, 0], ["o", "plum", 0, 43, 7, 8], ["o", "bone", 0, 43, 5, 6],
		["o", "soot.", -2, 44, 1.4, 1.6], ["o", "soot.", 2, 44, 1.4, 1.6], ["l", "soot.", 0, 41, 0, 42, 1], ["l", "soot.", -2, 39, 3, 39, 1], ["l", "bone", -8, 20, -1, 25, 3], ["l", "bone", 8, 20, 1, 25, 3], ["l", "straw", 0, 24, 0, 31, 3], ["o", "amber", 0, 34, 2, 3.4], ["l", "gold.", 0, 33, 0, 34, 1]]},
	# The reaper
	{back = ["violet", "plum", "cobalt"], shapes = [["o", "straw/", 5, 50, 8, 8], ["p", "night/", -12, 0, -10, 24, -6, 42, 1, 47, 5, 41, 7, 24, 9, 0], ["p", "soot/", -6, 0, -5, 26, -1, 38, 3, 26, 4, 0], ["o", "soot", -1, 41, 4.6, 5.6], ["o", "bone", -1, 40, 3.2, 4.2], ["o", "soot.", -2, 41, 1, 1.2], ["o", "soot.", 1, 41, 1, 1.2], ["l", "soot.", -2, 37, 1, 37, 1],
		["l", "amber", 11, 0, 8, 54, 2], ["p", "sky/", 9, 56, 0, 58, -8, 54, -13, 46, -6, 51, 2, 53, 8, 52], ["o", "bone", 9, 30, 2.4, 2.4], ["l", "night", 3, 33, 8, 30, 4], ["p", "moss/", -15, 0, -15, 5, -4, 7, 6, 4, 15, 6, 15, 0]]},
	# A raven on a skull
	{back = ["amber", "ruby", "rust"], rays = [0, 40, 16], shapes = [["o", "straw", 0, 48, 9, 9], ["o", "bone/", 0, 14, 11, 11], ["p", "bone/", -7, 8, -6, 1, 6, 1, 7, 8], ["o", "soot", -4.5, 14, 3, 3.4], ["o", "soot", 4.5, 14, 3, 3.4], ["p", "soot", -1, 10, 0, 13, 1.5, 10], ["l", "soot.", -3, 1, -3, 5, 1], ["l", "soot.", 0, 1, 0, 5, 1], ["l", "soot.", 3, 1, 3, 5, 1],
		["p", "night/", -12, 24, -9, 38, -3, 46, 4, 44, 7, 36, 4, 28, -2, 25], ["p", "violet/", -13, 20, -10, 35, -3, 38, 0, 30, -4, 25], ["o", "night", 3, 47, 5, 4.6], ["p", "gold", 7, 49, 14, 46, 7, 45], ["o", "ruby.", 4, 48, 1.1, 1.1], ["l", "gold", -1, 24, -1, 28, 2], ["l", "gold", 3, 24, 3, 29, 2]]},
	# The heart
	{back = ["cobalt", "night"], rays = [0, 28, 18], shapes = [["o", "gold/", 0, 28, 14, 16], ["p", "amber/", -6, 38, -8, 47, -3, 44, -1, 57, 3, 46, 7, 49, 6, 38], ["p", "straw", -3, 38, -2, 45, 1, 50, 3, 44, 3, 38], ["o", "ruby/", -5, 32, 6, 6.4], ["o", "ruby/", 5, 32, 6, 6.4], ["p", "ruby/", -11, 31, 0, 13, 11, 31], ["l", "ash", -14, 38, 13, 20, 2.2], ["l", "gold", -13, 34, -10, 40, 2], ["p", "ash", 11, 23, 15, 16, 9, 19],
		["o", "ruby", 7, 13, 1.6, 2.4], ["o", "ruby", 2, 8, 1.6, 2.4], ["l", "rust.", -8, 33, -4, 36, 1], ["l", "moss", -12, 26, 12, 29, 1.6], ["p", "leaf/", -15, 0, -15, 6, 0, 3, 15, 6, 15, 0]]},
	# The tower, and the hands of the dead
	{back = ["night", "plum", "cobalt"], shapes = [["o", "straw/", -6, 50, 6, 6], ["p", "cobalt/", -7, 6, -7, 44, -3, 46, -3, 53, 0, 60, 3, 53, 3, 46, 7, 44, 7, 6], ["p", "sky/", 1, 6, 1, 45, 6, 43, 6, 6], ["l", "gold.", -5, 12, -5, 13, 2], ["l", "gold.", -2, 16, -2, 17, 2], ["l", "gold.", 4, 14, 4, 15, 2], ["l", "gold.", -5, 24, -5, 25, 2], ["l", "gold.", 3, 27, 3, 28, 2], ["l", "gold.", -2, 32, -2, 33, 2], ["l", "gold.", 4, 37, 4, 38, 2], ["l", "gold.", -4, 39, -4, 40, 2], ["l", "ruby.", 0, 58, 0, 59, 2],
		["p", "moss/", -15, 0, -15, 9, -8, 12, 0, 8, 8, 12, 15, 9, 15, 0], ["l", "flesh", -11, 2, -11, 17, 3], ["l", "flesh", -13, 17, -9, 20, 2], ["l", "flesh", 11, 2, 11, 20, 3], ["l", "flesh", 9, 23, 13, 20, 2], ["l", "flesh", 1, 0, 0, 12, 3], ["l", "flesh", -2, 12, 2, 15, 2], ["o", "ash/", 11, 47, 5, 2.4], ["o", "ash/", -12, 38, 4, 2]]},
	# A hand out of the grave
	{back = ["sea", "cobalt", "night"], shapes = [["o", "straw", 6, 49, 5, 5], ["p", "ash/", -13, 8, -13, 26, -10, 31, -5, 31, -2, 26, -2, 8], ["l", "soot.", -8, 18, -8, 27, 2], ["l", "soot.", -11, 24, -5, 24, 2], ["p", "moss/", -15, 0, -15, 11, -8, 14, 0, 10, 8, 14, 15, 11, 15, 0], ["p", "rust/", -6, 0, -3, 9, 5, 12, 10, 8, 12, 0], ["p", "flesh/", 1, 6, 2, 24, 7, 25, 8, 6],
		["o", "flesh", 4.5, 28, 5, 4.6], ["l", "flesh", 0, 30, -1, 37, 2.4], ["l", "flesh", 3, 32, 3, 40, 2.4], ["l", "flesh", 7, 32, 8, 39, 2.4], ["l", "flesh", 9, 28, 12, 33, 2.4], ["l", "ruby.", 3, 20, 6, 20, 1], ["l", "ruby.", 4, 17, 4, 19, 1], ["o", "leaf", -12, 4, 3, 3], ["o", "leaf", 13, 4, 3, 3]]},
	# The rose
	{back = ["cobalt", "ruby", "violet"], rose = true, shapes = []},
	# The angel with the sword
	{back = ["sky", "cobalt", "sea"], rays = [0, 50, 12], shapes = [["o", "gold/", 0, 49, 7, 7], ["p", "bone/", -5, 36, -14, 47, -15, 22, -9, 12, -6, 26], ["p", "bone/", 5, 36, 14, 47, 15, 22, 9, 12, 6, 26], ["l", "ash.", -12, 20, -8, 34, 1], ["l", "ash.", 12, 20, 8, 34, 1], ["l", "ash.", -14, 27, -10, 40, 1], ["l", "ash.", 14, 27, 10, 40, 1], ["p", "ruby/", -9, 0, -5, 30, -3, 39, 3, 39, 5, 30, 9, 0], ["p", "amber/", -3, 0, -2, 34, 2, 34, 3, 0],
		["o", "bone", 0, 46, 4, 5], ["o", "soot.", -1.6, 47, 1.1, 1.3], ["o", "soot.", 1.6, 47, 1.1, 1.3], ["l", "soot.", -1, 43, 2, 43, 1], ["l", "ash", 0, 4, 0, 27, 2.4], ["l", "gold", -4, 27, 4, 27, 2.4], ["l", "gold", 0, 28, 0, 32, 2], ["o", "bone", 0, 30, 2.4, 1.8]]},
]

static var made := {} # window: [colours and how rough, slopes and lead, what falls on the floor], as pictures for the graphics chip
static var paints := {}
static var skins := {} # window: the picture and the colours, for what stays in the stone
static var sheet: Image # all windows beside each other, 32 blocks each, for the big windows in the outer wall (shell.gd)
static var all_beside: ImageTexture

# How wide the opening is there, from the middle, in blocks.
static func half(y: float) -> float:
	return WIDE / 2.0 if y <= SPRINGS else maxf(sqrt(maxf(WIDE * WIDE - (y - SPRINGS) * (y - SPRINGS), 0)) - WIDE / 2.0, 0)

static func pictures(window: int) -> Array:
	if window not in made:
		var dark := Image.create_empty(N, N, true, Image.FORMAT_RGBA8)
		var wall := Image.create_empty(128, 128, true, Image.FORMAT_RGB8)
		made[window] = [ImageTexture.create_from_image(dark), ImageTexture.create_from_image(dark), ImageTexture.create_from_image(wall)]
		Arena.Gore.later(draw.bind(window), func(all: Array) -> void:
			skins[window] = all[0]
			for k in 3:
				made[window][k].update(all[k])
			if sheet:
				lays_beside(window, all[0]))
	return made[window]

static func beside() -> ImageTexture:
	if not sheet:
		sheet = Image.create_empty(PICTURES.size() * 32, N, false, Image.FORMAT_RGBA8)
		all_beside = ImageTexture.create_from_image(sheet)
		for window in PICTURES.size():
			var done: ImageTexture = pictures(window)[0]
			if not is_zero_approx(done.get_image().get_pixel(15, 60).a): # drawn already
				lays_beside(window, done.get_image())
	return all_beside

static func lays_beside(window: int, picture: Image) -> void:
	var one: Image = picture.duplicate()
	one.clear_mipmaps()
	sheet.blit_rect(one, Rect2i(0, 0, WIDE, N), Vector2i(window * 32 + 1, 0))
	all_beside.update(sheet)

const Arena := preload("res://game/arena.gd")

# The glass of a window, as one box with the picture on both sides. Goes dark with the lamps, like everything small that glows (Dressing.candles).
static func paint(window: int) -> Arena.Paint:
	if window not in paints:
		var m := Arena.Paint.new()
		var all := pictures(window)
		m.sets({laid = all[0], relief = all[1], wide = float(N), still = 0.0, glass = 1.0})
		m.emission_energy_multiplier = GLOWS
		paints[window] = m
	return paints[window]

# Which piece of glass there is in each block, and which colour. Then lead between the pieces.
static func draw(window: int) -> Array:
	var of: Dictionary = PICTURES[window]
	var dice := Arena.seeded(hash(["window", window]))
	var grid := 6.0 # blocks: about as big as a piece is
	var seeds := {}
	for x in range(-4, 5):
		for y in range(-1, 13):
			seeds[Vector2i(x, y)] = (Vector2(x, y) + Vector2(dice.randf_range(0.12, 0.88), dice.randf_range(0.12, 0.88))) * grid
	var cell_at := PackedInt32Array() # which cut piece each block belongs to
	var piece := PackedInt32Array()
	var ink := PackedInt32Array() # which colour
	var painted := PackedByteArray()
	for all: Variant in [cell_at, piece, ink]:
		all.resize(WIDE * TALL)
	painted.resize(WIDE * TALL)
	var colours: Array = GLASS.keys()
	for y in TALL:
		for x in WIDE:
			var at := Vector2(x - WIDE / 2.0 + 0.5, y + 0.5)
			var i := y * WIDE + x
			var cell := Vector2i((at / grid).floor())
			var least := INF
			for a in range(-1, 2):
				for b in range(-1, 2):
					var c := cell + Vector2i(a, b)
					var far := at.distance_squared_to(seeds.get(c, Vector2(999, 999)))
					if far < least:
						least = far
						cell_at[i] = (c.x + 8) * 32 + c.y + 4
			var edge := half(at.y) - absf(at.x)
			if edge < 2.2: # a border of small panes
				piece[i] = 90000 + int(at.y / 4.0) * 2 + int(at.x > 0)
				ink[i] = colours.find(["gold", "ruby", "leaf"][int(at.y / 4.0) % 3])
			elif of.get("rose", false):
				rose(at, i, piece, ink, colours)
			else:
				var back: Array = of.back
				var ray := 0
				if of.has("rays"):
					var from := at - Vector2(of.rays[0], of.rays[1])
					ray = int((from.angle() + PI) / TAU * of.rays[2])
					piece[i] = 50000 + ray * 100 + int(from.length() / 9.0)
					ink[i] = colours.find(back[(ray + int(from.length() / 9.0)) % back.size()])
				else:
					piece[i] = 50000 + cell_at[i]
					ink[i] = colours.find(back[cell_at[i] % back.size()])
	for k: int in of.shapes.size():
		lay(of.shapes[k], (k + 1) * 1000, cell_at, piece, ink, painted, colours)
	return shown(piece, ink, painted, colours, dice)

# The great rose above two lancets.
static func rose(at: Vector2, i: int, piece: PackedInt32Array, ink: PackedInt32Array, colours: Array) -> void:
	var from := at - Vector2(0, 41)
	var far := from.length()
	if far < 13.0:
		var ring := int(far / 3.4)
		var many: int = [1, 6, 12, 12][mini(ring, 3)]
		var part := int(fposmod(from.angle() / TAU + 0.5 / many + ring * 0.04, 1.0) * many)
		piece[i] = 10000 + ring * 100 + part
		ink[i] = colours.find([["gold"], ["ruby", "violet"], ["cobalt", "sky", "gold"], ["ruby", "cobalt"]][mini(ring, 3)][part % [1, 2, 3, 2][mini(ring, 3)]])
	elif at.y < 27.0 and absf(absf(at.x) - 6.5) < 5.6 - maxf(at.y - 20.0, 0) * 0.75:
		var side := int(at.x > 0)
		var inner := absf(absf(at.x) - 6.5) < 2.6 - maxf(at.y - 19.0, 0) * 0.4 and at.y > 4
		piece[i] = 20000 + side * 1000 + int(at.y / (5.0 if inner else 7.0)) * 10 + int(inner) + 2 * int(absf(at.x) > 6.5) * int(not inner)
		ink[i] = colours.find(["leaf", "gold", "violet", "sea"][int(at.y / 5.0 + side) % 4] if inner else ["cobalt", "night"][int(at.y / 7.0) % 2])
	else:
		piece[i] = 30000 + int(at.y / 6.0) * 10 + int((at.x + 15) / 6.0)
		ink[i] = colours.find(["plum", "night", "cobalt"][int(at.y / 6.0 + (at.x + 15) / 6.0) % 3])

# One shape over what is there.
static func lay(of: Array, number: int, cell_at: PackedInt32Array, piece: PackedInt32Array, ink: PackedInt32Array, painted: PackedByteArray, colours: Array) -> void:
	var name: String = of[1]
	var cut := name.ends_with("/")
	var brush := name.ends_with(".")
	var colour := colours.find(name.trim_suffix("/").trim_suffix("."))
	var n: Array = of.slice(2)
	var corners := PackedVector2Array()
	var box := Rect2()
	match of[0]:
		"o":
			box = Rect2(n[0] - n[2], n[1] - n[3], n[2] * 2, n[3] * 2)
		"l":
			box = Rect2(Vector2(n[0], n[1]), Vector2.ZERO).expand(Vector2(n[2], n[3])).grow(n[4] / 2.0 + 0.5)
		"p":
			for k in range(0, n.size(), 2):
				corners.append(Vector2(n[k], n[k + 1]))
			box = Rect2(corners[0], Vector2.ZERO)
			for c in corners:
				box = box.expand(c)
	for y in range(maxi(floori(box.position.y), 0), mini(ceili(box.end.y) + 1, TALL)):
		for x in range(maxi(floori(box.position.x) + WIDE / 2, 0), mini(ceili(box.end.x) + WIDE / 2 + 1, WIDE)):
			var at := Vector2(x - WIDE / 2.0 + 0.5, y + 0.5)
			var there := false
			match of[0]:
				"o":
					there = Vector2((at.x - n[0]) / n[2], (at.y - n[1]) / n[3]).length_squared() < 1.0
				"l":
					there = at.distance_to(Geometry2D.get_closest_point_to_segment(at, Vector2(n[0], n[1]), Vector2(n[2], n[3]))) < n[4] / 2.0 + 0.2
				"p":
					there = Geometry2D.is_point_in_polygon(at, corners)
			var i := y * WIDE + x
			if there and piece[i] < 90000:
				ink[i] = colour
				painted[i] = int(brush)
				if not brush:
					piece[i] = number + (cell_at[i] if cut else 0)

# The pictures for the graphics chip.
static func shown(piece: PackedInt32Array, ink: PackedInt32Array, painted: PackedByteArray, colours: Array, dice: RandomNumberGenerator) -> Array:
	var skin := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	var form := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	var floor_ := Image.create_empty(128, 128, false, Image.FORMAT_RGB8)
	var shades := {} # piece: how thick the glass is there, and which way the piece leans in the lead
	for y in TALL:
		for x in WIDE:
			var i := y * WIDE + x
			var at := Vector2(x - WIDE / 2.0 + 0.5, y + 0.5)
			var mine := piece[i]
			if mine not in shades:
				shades[mine] = [dice.randf_range(0.62, 1.25), Vector2(dice.randf_range(-1, 1), dice.randf_range(-1, 1)) * 0.07]
			var lead := absf(at.x) > half(at.y)
			if not lead and not painted[i]: # between two pieces, on one side only, so the lead is one block wide
				lead = x + 1 < WIDE and piece[i + 1] != mine or y + 1 < TALL and piece[i + WIDE] != mine
			var c := LEAD
			if not lead:
				c = Color(GLASS[colours[ink[i]]])
				var thick: float = shades[mine][0] * dice.randf_range(0.86, 1.1) * (1.0 if dice.randf() > 0.03 else 1.5) # bubbles
				c = Color(minf(c.r * thick, 1), minf(c.g * thick, 1), minf(c.b * thick, 1))
			var row := TALL - 1 - y
			var lean: Vector2 = shades[mine][1] + Vector2(dice.randf_range(-1, 1), dice.randf_range(-1, 1)) * 0.025 if not lead else Vector2.ZERO
			skin.set_pixel(x, row, Color(c.r, c.g, c.b, 0.55 if lead else 0.16))
			form.set_pixel(x, row, Color(0.5 + lean.x, 0.5 + lean.y, 1.0 if lead else 0.3, 0.35 if lead else 0.0))
			floor_.fill_rect(Rect2i(64 + (x - WIDE / 2) * 2, row * 2, 2, 2), c if not lead else Color.BLACK)
	for one: Image in [skin, form]:
		one.generate_mipmaps()
	return [skin, form, blurred(floor_)]

# The light on the floor. The moon behind clouds is no point, so the colours run into each other and the lead is gone, the more the further the light goes: the top of the
# window lands furthest from the wall. A sharp picture on the floor looked like a cartoon (the user, 2026-12-30).
static func blurred(sharp: Image) -> Image:
	const STRIPS := 16
	var out := Image.create_empty(128, 128, false, Image.FORMAT_RGB8)
	for k in STRIPS:
		var soft := sharp.duplicate() as Image
		var size := int(lerpf(11, 30, float(k) / (STRIPS - 1)))
		soft.generate_mipmaps()
		soft.resize(size, size, Image.INTERPOLATE_TRILINEAR)
		soft.resize(128, 128, Image.INTERPOLATE_CUBIC)
		var high := 128 / STRIPS
		out.blit_rect(soft, Rect2i(0, k * high, 128, high), Vector2i(0, k * high))
	out.generate_mipmaps()
	return out

# --- A broken window ---

const SIDES := ["left", "right", "above", "below"]
const TEETH := {wide = [0.014, 0.055], long = [1.0, 5.0], longer = [8.0, 18.0], often = 0.44} # share of the way around the window, and blocks from the stone to the tip

static var splinter: Arena.Paint # glass and lead, block by block. Each corner says how much light comes through

static func shard_paint() -> Arena.Paint:
	if not splinter:
		splinter = Arena.Paint.new()
		splinter.sets({forged = 1.0, still = 0.0})
	return splinter

# What stays in the stone: pointed teeth of the very picture that was there, all around, and the lead between the pieces a little longer, for everything breaks beside the lead. The first broken windows
# were twelve flat squares that stood askew in the opening ("dont look realistic or immersive", the user, 2026-12-31). Nothing floats: what doesn't hang on the stone isn't there.
# Gives the arrays of a mesh for each of SIDES, and for the splinters that lie on the sill. Runs on the other thread.
static func teeth(picture: Image, salt: int) -> Dictionary:
	var dice := Arena.seeded(salt)
	var all := [] # the teeth: from, tip, to, how long
	var from := 0.0
	while from < 1.0:
		var wide := dice.randf_range(TEETH.wide[0], TEETH.wide[1])
		var long: Array = TEETH.longer if dice.randf() < TEETH.often else TEETH.long
		all.append([from, from + wide * dice.randf_range(0.15, 0.85), from + wide, dice.randf_range(long[0], long[1])])
		from += wide
	var kept := {}
	for y in TALL:
		for x in WIDE:
			var at := Vector2(x - WIDE / 2.0 + 0.5, y + 0.5)
			var beside := half(at.y) - absf(at.x)
			if beside < 0:
				continue
			var turn := fposmod(Vector2(at.x / WIDE * 2, (at.y - TALL * 0.45) / TALL * 2).angle() / TAU, 1.0)
			for t: Array in all:
				if turn <= t[2]:
					var long: float = t[3] * clampf((turn - t[0]) / (t[1] - t[0]) if turn < t[1] else (t[2] - turn) / (t[2] - t[1]), 0, 1)
					var far := minf(beside, at.y)
					var c := picture.get_pixel(x, TALL - 1 - y)
					if far < long + (2.6 if c.a > 0.4 else 0.0):
						kept[Vector2i(x, y)] = ["below" if at.y < beside else "above" if at.y > SPRINGS + 4 else "left" if at.x < 0 else "right", c, far < 1.2]
					break
	var made := {}
	for side: String in SIDES:
		var here := {}
		var queue := kept.keys().filter(func(c: Vector2i) -> bool: return kept[c][0] == side and kept[c][2])
		for c: Vector2i in queue:
			here[c] = kept[c][1]
		while queue:
			var c: Vector2i = queue.pop_back()
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if c + way in kept and c + way not in here and kept[c + way][0] == side:
					here[c + way] = kept[c + way][1]
					queue.append(c + way)
		if here:
			var mesh := Shape.new()
			for c: Vector2i in here:
				mesh.block(c, here, Transform3D(Basis(), Vector3(-0.5, -1, 0)))
			made[side] = mesh.arrays()
	var lies := Shape.new()
	for k in dice.randi_range(7, 11): # on the sill
		var bit := {}
		var long := dice.randi_range(3, 7)
		var of := Vector2i(dice.randi_range(1, WIDE - 9), dice.randi_range(1, 30))
		var thin := dice.randf_range(0.35, 1.0)
		for y in long:
			for x in maxi(roundi((long - y) * thin), 1):
				bit[Vector2i(x, y)] = picture.get_pixel(of.x + x, TALL - 1 - of.y - y)
		var flat := Basis(Vector3.UP, dice.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2 + dice.randf_range(-0.05, 0.05))
		var spot := Vector3(dice.randf_range(-0.34, 0.34), 0.03 + 0.001 * k, dice.randf_range(0.1, 0.72) * (k % 2 * 2 - 1))
		for c: Vector2i in bit:
			lies.block(c, bit, Transform3D(flat, spot))
	made.lies = lies.arrays()
	return made

# A mesh out of flat blocks.
class Shape:
	const THICK := 0.014 # metres to each side
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	var colours := PackedColorArray()
	var looks := PackedVector2Array()
	var order := PackedInt32Array()

	# c: which block, of: all blocks. The sides between two blocks are never seen.
	func block(c: Vector2i, of: Dictionary, at: Transform3D) -> void:
		var size := Vector2(1.0 / WIDE, 1.0 / 32.0)
		var low := Vector2(c) * size
		var high := low + size
		var skin: Color = of[c]
		var lead := skin.a > 0.4
		var thick := THICK * (1.35 if lead else 1.0)
		var look := Vector2(0.45 if lead else -0.4, 0.5 if lead else 0.1)
		var colour := Color(skin, 1.0) if not lead else Color("2a2a30")
		var face := func(a: Vector3, b: Vector3, d: Vector3, e: Vector3, way: Vector3) -> void:
			var n := points.size()
			for p: Vector3 in [a, b, d, e]:
				points.append(at * p)
				ways.append(at.basis * way)
				colours.append(colour)
				looks.append(look)
			for k: int in [0, 1, 2, 0, 2, 3]:
				order.append(n + k)
		face.call(Vector3(low.x, high.y, thick), Vector3(high.x, high.y, thick), Vector3(high.x, low.y, thick), Vector3(low.x, low.y, thick), Vector3.BACK)
		face.call(Vector3(high.x, high.y, -thick), Vector3(low.x, high.y, -thick), Vector3(low.x, low.y, -thick), Vector3(high.x, low.y, -thick), Vector3.FORWARD)
		if c + Vector2i.RIGHT not in of:
			face.call(Vector3(high.x, high.y, thick), Vector3(high.x, high.y, -thick), Vector3(high.x, low.y, -thick), Vector3(high.x, low.y, thick), Vector3.RIGHT)
		if c + Vector2i.LEFT not in of:
			face.call(Vector3(low.x, high.y, -thick), Vector3(low.x, high.y, thick), Vector3(low.x, low.y, thick), Vector3(low.x, low.y, -thick), Vector3.LEFT)
		if c + Vector2i.UP not in of: # below: the picture counts from the foot
			face.call(Vector3(low.x, low.y, thick), Vector3(high.x, low.y, thick), Vector3(high.x, low.y, -thick), Vector3(low.x, low.y, -thick), Vector3.DOWN)
		if c + Vector2i.DOWN not in of:
			face.call(Vector3(low.x, high.y, -thick), Vector3(high.x, high.y, -thick), Vector3(high.x, high.y, thick), Vector3(low.x, high.y, thick), Vector3.UP)

	func arrays() -> Array:
		var all := []
		all.resize(Mesh.ARRAY_MAX)
		all[Mesh.ARRAY_VERTEX] = points
		all[Mesh.ARRAY_NORMAL] = ways
		all[Mesh.ARRAY_COLOR] = colours
		all[Mesh.ARRAY_TEX_UV] = looks
		all[Mesh.ARRAY_INDEX] = order
		return all
