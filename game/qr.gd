extends RefCounted
# Makes the square code a phone's camera reads (QR, ISO 18004): bytes only, up to 106 bytes, which is version 1 to 6 with
# medium error correction, so the code can be read with a seventh of the code scratched away. `make` gives rows of true for dark, without
# the empty border the code needs around the edge (4 wide). test_tower.gd reads the code back, and test/tower.mjs has a browser scan the picture.

const BORDER := 4
const EXTRA := [10, 16, 26, 18, 24, 16] # for each version: bytes of error correction in a block,
const BLOCKS := [1, 1, 1, 2, 2, 4] # how many blocks,
const ROOM := [16, 28, 44, 32, 43, 27] # and how many bytes of the text are in each
const LEVEL := 0 # "medium"

static var powers := PackedInt32Array() # of 2, in the field with 256 numbers
static var logs := PackedInt32Array()

static func make(what: String) -> Array[PackedByteArray]:
	var text := what.to_utf8_buffer()
	var v := 1
	while v <= 6 and text.size() + 2 > ROOM[v - 1] * BLOCKS[v - 1]:
		v += 1
	if v > 6:
		return []
	var size := 17 + v * 4
	var dark: Array[PackedByteArray] = [] # 0 light, 1 dark
	var taken: Array[PackedByteArray] = [] # 1 where nothing of the message goes
	for i in size:
		for of: Array[PackedByteArray] in [dark, taken]:
			var row := PackedByteArray()
			row.resize(size)
			of.append(row)
	frame(dark, taken, v)
	write(dark, taken, message(text, v))
	var best: Array[PackedByteArray] = []
	var least := INF
	for mask in 8:
		var one: Array[PackedByteArray] = []
		for y in size:
			var row := dark[y].duplicate()
			for x in size:
				if not taken[y][x] and masks(mask, x, y):
					row[x] = 1 - row[x]
			one.append(row)
		sign_code(one, mask)
		var bad := ugly(one)
		if bad < least:
			least = bad
			best = one
	return best

# --- The message ---

static func fill_tables() -> void:
	if powers:
		return
	powers.resize(512)
	logs.resize(256)
	var x := 1
	for i in 255:
		powers[i] = x
		powers[i + 255] = x
		logs[x] = i
		x <<= 1
		if x > 255:
			x ^= 0x11d

static func times(a: int, b: int) -> int:
	return powers[logs[a] + logs[b]] if a and b else 0

# How many bytes, the bytes, and filling up to the end; then what corrects the bytes; then all blocks shuffled into one another.
static func message(text: PackedByteArray, v: int) -> PackedByteArray:
	fill_tables()
	var all := PackedByteArray([0x40 | text.size() >> 4])
	var left := (text.size() & 15) << 4
	for b in text: # everything is half a byte off
		all.append(left | b >> 4)
		left = (b & 15) << 4
	all.append(left)
	var most: int = ROOM[v - 1] * BLOCKS[v - 1]
	for i in most - all.size():
		all.append(0xec if i % 2 == 0 else 0x11)
	var parts := []
	var checks := []
	for i: int in BLOCKS[v - 1]:
		parts.append(all.slice(i * ROOM[v - 1], (i + 1) * ROOM[v - 1]))
		checks.append(correct(parts[-1], EXTRA[v - 1]))
	var out := PackedByteArray()
	for of: Array in [parts, checks]:
		for k: int in of[0].size():
			for part: PackedByteArray in of:
				out.append(part[k])
	return out

# Reed-Solomon: what's left after dividing the message by a polynomial with `many` roots.
static func correct(what: PackedByteArray, many: int) -> PackedByteArray:
	var by := PackedInt32Array([1])
	for i in many:
		by.append(0)
		for k in range(by.size() - 1, 0, -1):
			by[k] ^= times(by[k - 1], powers[i])
	var rest := PackedByteArray()
	rest.resize(many)
	for b in what:
		var lead := b ^ rest[0]
		rest.remove_at(0)
		rest.append(0)
		for k in many:
			rest[k] ^= times(by[k + 1], lead)
	return rest

# --- The drawing ---

# Three eyes, a small eye, two dotted lines between the eyes, and room for how the code is masked.
static func frame(dark: Array[PackedByteArray], taken: Array[PackedByteArray], v: int) -> void:
	var size := dark.size()
	for corner: Vector2i in [Vector2i(3, 3), Vector2i(size - 4, 3), Vector2i(3, size - 4)]:
		for y in range(-4, 5):
			for x in range(-4, 5):
				var at := corner + Vector2i(x, y)
				if at.x >= 0 and at.y >= 0 and at.x < size and at.y < size:
					var far := maxi(absi(x), absi(y))
					dark[at.y][at.x] = int(far != 2 and far != 4)
					taken[at.y][at.x] = 1
	if v > 1:
		for y in range(-2, 3):
			for x in range(-2, 3):
				dark[size - 7 + y][size - 7 + x] = int(maxi(absi(x), absi(y)) != 1)
				taken[size - 7 + y][size - 7 + x] = 1
	for i in range(8, size - 8):
		dark[6][i] = 1 - i % 2
		dark[i][6] = 1 - i % 2
		taken[6][i] = 1
		taken[i][6] = 1
	for i in 15:
		for at in signs(i, size):
			taken[at.y][at.x] = 1
	taken[size - 8][8] = 1

# Up and down in pairs of columns, from the right.
static func write(dark: Array[PackedByteArray], taken: Array[PackedByteArray], what: PackedByteArray) -> void:
	var size := dark.size()
	var i := 0
	var x := size - 1
	var up := true
	while x > 0:
		if x == 6:
			x -= 1
		for k in size:
			var y := size - 1 - k if up else k
			for side in 2:
				if not taken[y][x - side]:
					dark[y][x - side] = what[i >> 3] >> (7 - (i & 7)) & 1 if i >> 3 < what.size() else 0
					i += 1
		up = not up
		x -= 2

static func masks(mask: int, x: int, y: int) -> bool:
	match mask:
		0: return (x + y) % 2 == 0
		1: return y % 2 == 0
		2: return x % 3 == 0
		3: return (x + y) % 3 == 0
		4: return (y / 2 + x / 3) % 2 == 0
		5: return x * y % 2 + x * y % 3 == 0
		6: return (x * y % 2 + x * y % 3) % 2 == 0
	return ((x + y) % 2 + x * y % 3) % 2 == 0

# Where the bits go that say which level and mask the code has, twice: bit 0 first.
static func signs(i: int, size: int) -> Array[Vector2i]:
	var one := Vector2i(8, i if i < 6 else i + 1) if i < 8 else Vector2i(7 if i == 8 else 14 - i, 8)
	return [one, Vector2i(size - 1 - i, 8) if i < 8 else Vector2i(8, size - 15 + i)]

static func sign_code(dark: Array[PackedByteArray], mask: int) -> void:
	var size := dark.size()
	var what := LEVEL << 3 | mask
	var rest := what
	for i in 10:
		rest = rest << 1 ^ (rest >> 9) * 0x537
	var all := (what << 10 | rest) ^ 0x5412
	for i in 15:
		for at in signs(i, size):
			dark[at.y][at.x] = all >> i & 1
	dark[size - 8][8] = 1

# How hard the code would be to read: long lines, squares, shapes that look like the code's eyes, and too much of one colour.
static func ugly(dark: Array[PackedByteArray]) -> float:
	var size := dark.size()
	var bad := 0.0
	var many := 0
	for turned: bool in [false, true]:
		for a in size:
			var run := 0
			var was := -1
			var seen := 0
			for b in size:
				var here := dark[b][a] if turned else dark[a][b]
				run = run + 1 if here == was else 1
				was = here
				if run == 5:
					bad += 3
				elif run > 5:
					bad += 1
				seen = (seen << 1 | here) & 0x7ff
				if b >= 10 and seen in [0x5d0, 0x05d]:
					bad += 40
	for y in size:
		for x in size:
			many += dark[y][x]
			if x and y and dark[y][x] == dark[y - 1][x] and dark[y][x] == dark[y][x - 1] and dark[y][x] == dark[y - 1][x - 1]:
				bad += 3
	return bad + floorf(absf(many * 20.0 / (size * size) - 10)) * 10
