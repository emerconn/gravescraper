extends RefCounted
# The game's own letters, as if hacked into stone with a knife. Each is a few cuts; `font` makes a real font file out of them,
# in memory, so they work wherever letters do. `cuts` has the same shapes for whoever wants to draw or build them alone.

# For each letter how wide it is and where the knife goes: lines of points, across from 0 and up from 0 to 1.
const SHAPES := {
	"A": [0.64, [[0, 0, 0.3, 1], [0.32, 1, 0.64, 0], [0.13, 0.32, 0.54, 0.36]]],
	"B": [0.56, [[0.05, 0, 0.05, 1], [0.0, 0.98, 0.48, 0.82, 0.44, 0.6, 0.08, 0.53], [0.08, 0.53, 0.56, 0.36, 0.5, 0.1, 0, 0.02]]],
	"C": [0.54, [[0.52, 0.84, 0.3, 1, 0.04, 0.78, 0.04, 0.24, 0.27, 0, 0.54, 0.16]]],
	"D": [0.6, [[0.05, 0, 0.05, 1], [0, 0.99, 0.38, 0.92, 0.58, 0.62, 0.56, 0.3, 0.34, 0.05, 0, 0.01]]],
	"E": [0.5, [[0.05, 0, 0.05, 1], [0, 0.96, 0.5, 0.99], [0.05, 0.52, 0.42, 0.5], [0, 0.03, 0.5, 0.05]]],
	"F": [0.49, [[0.05, 0, 0.05, 1], [0, 0.96, 0.5, 0.99], [0.05, 0.5, 0.42, 0.48]]],
	"G": [0.6, [[0.54, 0.83, 0.3, 1, 0.04, 0.77, 0.04, 0.24, 0.27, 0, 0.56, 0.14], [0.55, 0.02, 0.56, 0.48], [0.3, 0.46, 0.62, 0.46]]],
	"H": [0.6, [[0.05, 0, 0.05, 1], [0.55, 0, 0.55, 1], [0.05, 0.48, 0.55, 0.53]]],
	"I": [0.16, [[0.08, 0, 0.08, 1]]],
	"J": [0.44, [[0.38, 1, 0.38, 0.22, 0.2, 0.01, 0, 0.2]]],
	"K": [0.58, [[0.05, 0, 0.05, 1], [0.54, 1, 0.06, 0.45], [0.2, 0.55, 0.58, 0]]],
	"L": [0.46, [[0.05, 1, 0.05, 0], [0, 0.04, 0.45, 0.06]]],
	"M": [0.74, [[0.04, 0, 0.07, 1], [0.05, 1, 0.37, 0.36], [0.35, 0.36, 0.67, 1], [0.67, 1, 0.7, 0]]],
	"N": [0.6, [[0.05, 0, 0.05, 1], [0.04, 1, 0.56, 0], [0.55, 0, 0.55, 1]]],
	"O": [0.6, [[0.28, 1, 0.04, 0.76, 0.04, 0.24, 0.28, 0], [0.28, 0, 0.56, 0.23, 0.56, 0.76, 0.27, 1]]],
	"P": [0.54, [[0.05, 0, 0.05, 1], [0, 0.98, 0.42, 0.93, 0.53, 0.72, 0.4, 0.47, 0.06, 0.42]]],
	"Q": [0.62, [[0.28, 1, 0.04, 0.76, 0.04, 0.24, 0.28, 0], [0.28, 0, 0.56, 0.23, 0.56, 0.76, 0.27, 1], [0.34, 0.3, 0.66, -0.1]]],
	"R": [0.57, [[0.05, 0, 0.05, 1], [0, 0.98, 0.42, 0.93, 0.52, 0.73, 0.4, 0.5, 0.06, 0.45], [0.24, 0.46, 0.57, 0]]],
	"S": [0.52, [[0.5, 0.86, 0.26, 1, 0.04, 0.78, 0.1, 0.59, 0.44, 0.42, 0.5, 0.2, 0.25, 0, 0, 0.15]]],
	"T": [0.56, [[0, 0.95, 0.56, 0.98], [0.28, 0.97, 0.28, 0]]],
	"U": [0.58, [[0.05, 1, 0.05, 0.24, 0.28, 0], [0.28, 0, 0.53, 0.24, 0.53, 1]]],
	"V": [0.6, [[0, 1, 0.3, 0], [0.3, 0, 0.6, 1]]],
	"W": [0.84, [[0, 1, 0.2, 0], [0.2, 0, 0.42, 0.74], [0.42, 0.74, 0.63, 0], [0.63, 0, 0.84, 1]]],
	"X": [0.58, [[0.02, 1, 0.58, 0], [0.56, 1, 0, 0]]],
	"Y": [0.56, [[0, 1, 0.28, 0.48], [0.56, 1, 0.27, 0.46], [0.28, 0.5, 0.28, 0]]],
	"Z": [0.54, [[0.02, 0.96, 0.54, 0.97], [0.52, 0.98, 0.02, 0.02], [0, 0.03, 0.55, 0.05]]],
	"0": [0.56, [[0.27, 1, 0.04, 0.76, 0.04, 0.24, 0.27, 0], [0.27, 0, 0.52, 0.23, 0.52, 0.76, 0.26, 1]]],
	"1": [0.34, [[0, 0.76, 0.2, 1], [0.2, 1, 0.2, 0]]],
	"2": [0.54, [[0.02, 0.78, 0.24, 1, 0.5, 0.8, 0.44, 0.52, 0.02, 0.03], [0, 0.04, 0.55, 0.05]]],
	"3": [0.52, [[0.02, 0.93, 0.46, 0.95], [0.46, 0.96, 0.22, 0.58], [0.2, 0.58, 0.48, 0.42, 0.46, 0.14, 0.23, 0, 0, 0.12]]],
	"4": [0.58, [[0.36, 1, 0.02, 0.32], [0, 0.32, 0.6, 0.33], [0.42, 0.66, 0.42, 0]]],
	"5": [0.52, [[0.08, 1, 0.06, 0.56], [0.05, 0.96, 0.5, 0.98], [0.06, 0.57, 0.36, 0.6, 0.5, 0.36, 0.42, 0.1, 0.2, 0, 0, 0.13]]],
	"6": [0.58, [[0.46, 1, 0.14, 0.66, 0.04, 0.28], [0.05, 0.36, 0.28, 0, 0.55, 0.26, 0.32, 0.56, 0.07, 0.34]]],
	"7": [0.52, [[0, 0.95, 0.52, 0.98], [0.51, 0.98, 0.17, 0]]],
	"8": [0.6, [[0.16, 0.97, 0.08, 0.78, 0.2, 0.56], [0.16, 0.97, 0.44, 0.98, 0.52, 0.78, 0.42, 0.56], [0.2, 0.55, 0.42, 0.56], [0.2, 0.55, 0.04, 0.32, 0.12, 0.03], [0.42, 0.55, 0.56, 0.32, 0.48, 0.03], [0.12, 0.03, 0.48, 0.03]]],
	"9": [0.58, [[0.52, 0.66, 0.3, 0.44, 0.03, 0.72, 0.3, 1, 0.54, 0.7], [0.54, 0.76, 0.42, 0.3, 0.14, 0]]],
	".": [0.12, [[0.06, 0.01, 0.065, 0.13]]],
	",": [0.14, [[0.1, 0.13, 0.02, -0.14]]],
	":": [0.12, [[0.06, 0.12, 0.06, 0.25], [0.06, 0.58, 0.06, 0.71]]],
	";": [0.14, [[0.1, 0.13, 0.02, -0.14], [0.08, 0.58, 0.08, 0.71]]],
	"!": [0.14, [[0.08, 1, 0.06, 0.33], [0.06, 0.02, 0.065, 0.14]]],
	"?": [0.48, [[0.01, 0.82, 0.22, 1, 0.46, 0.82, 0.4, 0.6, 0.22, 0.46], [0.22, 0.48, 0.21, 0.32], [0.21, 0.02, 0.215, 0.14]]],
	"'": [0.1, [[0.07, 1, 0.03, 0.74]]],
	"\"": [0.24, [[0.06, 1, 0.03, 0.74], [0.21, 1, 0.18, 0.74]]],
	"+": [0.46, [[0, 0.48, 0.46, 0.5], [0.23, 0.74, 0.23, 0.24]]],
	"-": [0.3, [[0, 0.45, 0.3, 0.47]]],
	"=": [0.44, [[0, 0.62, 0.44, 0.64], [0, 0.34, 0.44, 0.35]]],
	"/": [0.4, [[0, -0.05, 0.4, 1.03]]],
	"\\": [0.4, [[0, 1.03, 0.4, -0.05]]],
	"|": [0.1, [[0.05, -0.1, 0.05, 1.1]]],
	"(": [0.24, [[0.22, 1.08, 0.03, 0.7, 0.03, 0.26, 0.22, -0.1]]],
	")": [0.24, [[0.02, 1.08, 0.21, 0.7, 0.21, 0.26, 0.02, -0.1]]],
	"[": [0.24, [[0.24, 1.05, 0.04, 1.03], [0.04, 1.05, 0.04, -0.08], [0.02, -0.06, 0.24, -0.06]]],
	"]": [0.24, [[0, 1.05, 0.2, 1.03], [0.2, 1.05, 0.2, -0.08], [0, -0.06, 0.22, -0.06]]],
	"{": [0.28, [[0.28, 1.05, 0.13, 0.9, 0.13, 0.6, 0.0, 0.48, 0.13, 0.36, 0.13, 0.06, 0.28, -0.08]]],
	"}": [0.28, [[0, 1.05, 0.15, 0.9, 0.15, 0.6, 0.28, 0.48, 0.15, 0.36, 0.15, 0.06, 0, -0.08]]],
	"<": [0.42, [[0.42, 0.8, 0.02, 0.48], [0.02, 0.48, 0.42, 0.16]]],
	">": [0.42, [[0, 0.8, 0.4, 0.48], [0.4, 0.48, 0, 0.16]]],
	"%": [0.66, [[0.02, -0.02, 0.62, 1.02], [0.12, 0.96, 0.03, 0.78, 0.15, 0.62, 0.24, 0.8, 0.12, 0.96], [0.52, 0.38, 0.42, 0.2, 0.54, 0.03, 0.64, 0.21, 0.52, 0.38]]],
	"$": [0.52, [[0.5, 0.82, 0.26, 0.94, 0.04, 0.76, 0.1, 0.59, 0.44, 0.42, 0.5, 0.22, 0.25, 0.06, 0, 0.18], [0.26, 1.13, 0.25, -0.13]]],
	"&": [0.62, [[0.6, 0, 0.1, 0.72, 0.24, 1, 0.42, 0.8, 0.05, 0.3, 0.2, 0, 0.6, 0.4]]],
	"#": [0.6, [[0.14, -0.02, 0.24, 1.02], [0.38, -0.02, 0.48, 1.02], [0, 0.66, 0.6, 0.68], [0, 0.32, 0.58, 0.34]]],
	"*": [0.4, [[0.2, 0.98, 0.2, 0.5], [0, 0.86, 0.4, 0.6], [0.4, 0.86, 0, 0.6]]],
	"_": [0.5, [[0, -0.08, 0.5, -0.07]]],
	"~": [0.5, [[0, 0.42, 0.15, 0.58, 0.34, 0.4, 0.5, 0.56]]],
	"^": [0.42, [[0, 0.62, 0.21, 0.98], [0.21, 0.98, 0.42, 0.62]]],
	"@": [0.8, [[0.54, 0.62, 0.3, 0.6, 0.28, 0.34, 0.54, 0.36, 0.56, 0.62], [0.56, 0.36, 0.76, 0.44, 0.7, 0.86, 0.36, 1, 0.04, 0.68, 0.08, 0.2, 0.4, -0.02, 0.7, 0.1]]],
	"`": [0.16, [[0.02, 1.02, 0.14, 0.8]]],
}
static var usual: Font = ThemeDB.fallback_font # Godot's own
static var heavy := font(1.0, 0.2, 0.86, 1.0, 0.13) # what's scratched
static var plain := font(0.25, 0.15, 0.92, 0.84, 0.12) # what you have to read
static var signs := font(0.45, 0.175, 0.92, 0.9, 0.13) # in the world

const TALL := 714.0 # of a capital, in a font that's 1000 high
const FROM := 32
const TO := 126

# From here on every sign in the world is written like this.
static func use() -> void:
	ThemeDB.get_default_theme().default_font = signs

# rough: 0 clean, 1 hacked with splinters. thick: of a cut, as a share of the height. wide: how far they're squeezed.
# small: how much lower the small letters are. They're capitals as well, cut a second time, so two of the same never look alike.
static func font(rough: float, thick: float, wide: float, small: float, apart: float) -> FontFile:
	var glyf := PackedByteArray()
	var loca := PackedInt32Array([0, 0]) # letter 0 is what a missing one looks like: nothing
	var widths := PackedInt32Array([500])
	var most := [0, 0] # points and contours in one letter
	for code in range(FROM, TO + 1):
		var c := char(code)
		if c == " ":
			loca.append(glyf.size())
			widths.append(int(TALL * (0.3 * wide + apart)))
			continue
		var size := TALL * (small if c != c.to_upper() else 1.0)
		var shape := cuts(c, rough, thick, wide)
		var points := 0
		var low := Vector2i.ONE * 9999
		var high := -low
		var all := []
		for cut in shape:
			var there: Array[Vector2i] = []
			for p in cut:
				var at := Vector2i((p * size).round())
				if there.is_empty() or there[-1] != at:
					there.append(at)
					low = low.min(at)
					high = high.max(at)
			all.append(there)
			points += there.size()
		most = [maxi(most[0], points), maxi(most[1], all.size())]
		for n: int in [all.size(), low.x, low.y, high.x, high.y]:
			short(glyf, n)
		var end := -1
		for cut: Array in all:
			end += cut.size()
			short(glyf, end)
		short(glyf, 0) # no instructions
		for i in points:
			glyf.append(1) # a corner, not a curve
		for axis in 2:
			var was := 0
			for cut: Array in all:
				for p: Vector2i in cut:
					short(glyf, p[axis] - was)
					was = p[axis]
		while glyf.size() % 4:
			glyf.append(0)
		loca.append(glyf.size())
		widths.append(int(size * (SHAPES[c.to_upper()][0] * wide + thick * 0.35 + apart)))
	return pack(glyf, loca, widths, most)

# A letter as shapes to fill, all running the same way around, one for each cut.
static func cuts(c: String, rough: float, thick: float, wide := 1.0) -> Array[PackedVector2Array]:
	var rng := RandomNumberGenerator.new()
	rng.seed = c.unicode_at(0) * 7 + 5
	if c >= "0" and c <= "9": # you have to read these while running
		rough *= 0.55
		thick *= 0.8
	var all: Array[PackedVector2Array] = []
	var lean := rng.randf_range(-0.05, 0.05) * rough
	var side := thick * 0.35 # so the first cut doesn't start left of zero
	for line: Array in SHAPES[c.to_upper()][1]:
		var points := PackedVector2Array()
		for i in range(0, line.size(), 2):
			var p := Vector2(line[i], line[i + 1]) + Vector2(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.035, 0.035)) * rough
			points.append(Vector2((p.x + lean * p.y) * wide + side, p.y))
		for i in points.size() - 1:
			var a := points[i]
			var b := points[i + 1]
			var way := (b - a).normalized()
			var out := way.orthogonal()
			var long := a.distance_to(b)
			var w := thick * rng.randf_range(0.9, 1.12)
			var over := minf(thick * 0.3, long * 0.3) # past the corner, or it'd have a notch
			a -= way * over * (1 + rough * rng.randf_range(0, 0.5) * float(i == 0))
			b += way * over * (1 + rough * rng.randf_range(0, 1.1) * float(i == points.size() - 2))
			long = a.distance_to(b)
			var steps := 1 + int(rough * long * 5)
			var cut := PackedVector2Array()
			for k in steps + 1: # there on one side and back on the other
				var t := float(k) / steps
				cut.append(a + way * long * clampf(t + 0.1 * rough * (rng.randf() - 0.5), 0, 1) + out * w * 0.5 * (lerpf(1.0, 0.8, t) + rough * rng.randf_range(-0.3, 0.16)))
			for k in steps + 1:
				var t := 1 - float(k) / steps
				cut.append(a + way * long * clampf(t + 0.1 * rough * (rng.randf() - 0.5), 0, 1) - out * w * 0.5 * (lerpf(0.8, 0.95, t) + rough * rng.randf_range(-0.3, 0.16)))
			all.append(round_right(cut))
			if rough > 0.5 and long > 0.3 and rng.randf() < 0.55: # the point slipped: a thin scratch beside it
				var off := out * w * rng.randf_range(0.72, 0.95) * (1.0 if rng.randf() < 0.5 else -1.0)
				var from := a.lerp(b, rng.randf_range(0.0, 0.35)) + off
				var to := a.lerp(b, rng.randf_range(0.75, 1.12)) + off * rng.randf_range(0.8, 1.2)
				all.append(round_right(PackedVector2Array([from, from.lerp(to, 0.4) + out * 0.022, to, from.lerp(to, 0.5) - out * 0.02])))
	return all

static func round_right(cut: PackedVector2Array) -> PackedVector2Array:
	if not Geometry2D.is_polygon_clockwise(cut):
		cut.reverse()
	return cut

static func short(to: PackedByteArray, n: int) -> void:
	to.append(n >> 8 & 255)
	to.append(n & 255)

static func long(to: PackedByteArray, n: int) -> void:
	short(to, n >> 16)
	short(to, n)

# The tables a font file needs, and no more.
static func pack(glyf: PackedByteArray, loca: PackedInt32Array, widths: PackedInt32Array, most: Array) -> FontFile:
	var count := widths.size()
	var tables := {}
	var add := func(name: String, shorts: Array) -> PackedByteArray:
		var bytes := PackedByteArray()
		for n: int in shorts:
			short(bytes, n)
		tables[name] = bytes
		return bytes
	var places := PackedByteArray()
	for at in loca:
		long(places, at)
	var across := PackedByteArray()
	for w in widths:
		short(across, w)
		short(across, 0)
	var last := TO - FROM + 1
	add.call("OS/2", [3, 500, 400, 5, 0, 650, 600, 0, 75, 650, 600, 0, 350, 50, 250, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 64, FROM, TO, 1000, -250, 0, 1000, 250, 0, 0, 0, 0, 500, int(TALL), 0, 32, 1])
	add.call("cmap", [0, 1, 3, 1, 0, 12, 4, 32, 0, 4, 4, 1, 0, TO, 0xffff, 0, FROM, 0xffff, 1 - FROM, 1, 0, 0])
	tables.glyf = glyf
	add.call("head", [1, 0, 1, 0, 0, 0, 0x5f0f, 0x3cf5, 3, 1000, 0, 0, 0, 0, 0, 0, 0, 0, -200, -300, 1200, 1000, 0, 8, 2, 1, 0])
	add.call("hhea", [1, 0, 1000, -250, 0, 1100, 0, 0, 1200, 1, 0, 0, 0, 0, 0, 0, 0, count])
	tables.hmtx = across
	tables.loca = places
	add.call("maxp", [1, 0, count, most[0], most[1], 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0])
	add.call("name", [0, 0, 6])
	add.call("post", [3, 0, 0, 0, -100, 50, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	assert(last == count - 1)
	var file := PackedByteArray()
	for n: int in [1, 0, tables.size(), 128, 3, tables.size() * 16 - 128]:
		short(file, n)
	var at := 12 + tables.size() * 16
	for name: String in tables: # in the order of the alphabet, as above
		file.append_array(name.to_ascii_buffer())
		long(file, 0) # nobody checks the sum
		long(file, at)
		long(file, tables[name].size())
		at += (tables[name].size() + 3) / 4 * 4
	for name: String in tables:
		file.append_array(tables[name])
		while file.size() % 4:
			file.append(0)
	var f := FontFile.new()
	f.data = file
	return f

# The same as things with a front and sides, one mesh for all of them, 1 high. "front" in its meta is the paint on the front,
# which is its own: change it as you like.
static func solid(what: String, rough: float, thick: float, wide: float, deep: float, apart := 0.1) -> MeshInstance3D:
	var front := [PackedVector3Array(), PackedVector3Array()] # points and normals
	var sides := [PackedVector3Array(), PackedVector3Array()]
	var add := func(to: Array, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
		to[0].append_array([a, c, b] if (b - a).cross(c - a).dot(out) > 0 else [a, b, c]) # clockwise is towards you
		to[1].append_array([out, out, out])
	var x := 0.0
	for c in what:
		if c == " ":
			x += 0.34 * wide + apart
			continue
		for cut in cuts(c, rough, thick, wide):
			var at := func(i: int, z: float) -> Vector3: return Vector3(cut[i % cut.size()].x + x, cut[i % cut.size()].y, z)
			var filled := Geometry2D.triangulate_polygon(cut)
			for i in range(0, filled.size(), 3):
				add.call(front, at.call(filled[i], deep), at.call(filled[i + 1], deep), at.call(filled[i + 2], deep), Vector3.BACK)
			var area := 0.0
			for i in cut.size():
				area += cut[i].cross(cut[(i + 1) % cut.size()])
			for i in cut.size():
				var out: Vector3 = (at.call(i + 1, 0) - at.call(i, 0)).cross(Vector3.BACK).normalized() * signf(area)
				add.call(sides, at.call(i, deep), at.call(i, 0), at.call(i + 1, deep), out)
				add.call(sides, at.call(i + 1, deep), at.call(i, 0), at.call(i + 1, 0), out)
		x += SHAPES[c.to_upper()][0] * wide + thick * 0.35 + apart
	var mesh := ArrayMesh.new()
	for face: Array in [front, sides]:
		var all := []
		all.resize(Mesh.ARRAY_MAX)
		all[Mesh.ARRAY_VERTEX] = face[0]
		all[Mesh.ARRAY_NORMAL] = face[1]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	var m := MeshInstance3D.new()
	m.mesh = mesh
	var paint := StandardMaterial3D.new() # with the same features as Arena.plain(), so it's no new shader
	for one: Array in [["front", Color.WHITE], ["side", Color("2a100c")]]:
		var p: StandardMaterial3D = paint.duplicate()
		p.vertex_color_use_as_albedo = true
		p.vertex_color_is_srgb = true
		p.emission_enabled = true
		p.emission = Color.BLACK
		p.albedo_color = one[1]
		p.cull_mode = BaseMaterial3D.CULL_BACK
		m.set_surface_override_material(0 if one[0] == "front" else 1, p)
		m.set_meta(one[0], p)
	return m
