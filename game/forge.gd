extends RefCounted
# Builds guns out of small blocks. armory.gd says where a gun is, in boxes; here each box is cut into blocks of about 6 mm (CELL) on a
# separate grid, painted one by one with what the box is made of, worn bare at the edges, chipped at the corners, dirty where two parts meet.
# Nothing here touches a node, so the forge runs on another thread (Gore.later), and gives back plain arrays, one lot for each group that moves.
#
# What's cut into a box, or stands out of the box, is the box's sixth entry (work): a list of
#   "round"                       the box's long corners are gone, so the box is a barrel and not a beam
#   [side, u, v, rows]            a little picture, one letter for each block, rows split by "/". And then, if needed, how often the picture
#   [side, u, v, rows, n, step]   comes again and how many blocks further: a number along the first way, or Vector2i(along, down)
# side: "l" and "r" are the left and right side, "x" both. u counts from the muzzle, v from the top. "t" top and "u" underneath: u from
# the left, v from the muzzle. "f" muzzle end and "b" the end towards you: u from the left, v from the top. Less than 0 counts from the
# other end (-1 is the last block), and MID puts the picture in the middle. A letter:
#   .  nothing     #  a block gone     @  two gone, deep and black     %  three
#   -  cut in once the gun is forged, with the gun's light at the bottom     =  the same, only at level II
#   +  stands out, of the same stuff
#   d s b ... another stuff (STUFF), level with the rest. D S B: the same, but the block stands out: a screw, a rivet
# ">1847" as rows cuts the number in, three blocks wide each, readable from both sides, and ">o1847" writes the number in bone.

const CELL := 0.0092 # in the gun's own measure, and the gun is held at 0.65 of full size: 6 mm before the player's eyes
const MID := 99
const SIDES := [Vector3i(-1, 0, 0), Vector3i(1, 0, 0), Vector3i(0, -1, 0), Vector3i(0, 1, 0), Vector3i(0, 0, -1), Vector3i(0, 0, 1)]
const DIGITS := {"0": "###/#.#/#.#/#.#/###", "1": ".#./##./.#./.#./###", "2": "##./..#/.#./#../###", "3": "##./..#/.#./..#/##.", "4": "#.#/#.#/###/..#/..#", "5": "###/#../##./..#/##.", "6": ".##/#../###/#.#/###", "7": "###/..#/.#./.#./.#.", "8": "###/#.#/###/#.#/###", "9": "###/#.#/###/..#/##.",
	"R": "##./#.#/##./#.#/#.#", "I": "###/.#./.#./.#./###", "P": "##./#.#/##./#../#..", "X": "#.#/#.#/.#./#.#/#.#", "V": "#.#/#.#/#.#/#.#/.#.", "+": ".#./###/.#./.#./.#.", "-": ".../.../###/.../...", " ": ".../.../.../.../..."}

# What there is to build of. how: which of the ways in dab the stuff is painted in. bare: what the stuff looks like where the stuff is worn, and wears: how often
# an edge is worn. dirt: what gathers in the corners. Colours are written as the player sees the colours.
const STUFF := {
	d = {color = "5c6880", metal = 0.24, rough = 0.4, how = "steel", bare = "b4bfca", wears = 0.62, dirt = "3a261a"}, # blued steel
	s = {color = "98a1aa", metal = 0.28, rough = 0.34, how = "steel", bare = "e6edf2", wears = 0.6, dirt = "4a3a2c"}, # bright steel
	k = {color = "50535c", metal = 0.05, rough = 0.55, how = "rubber", bare = "7c7e86", wears = 0.4, dirt = "4a3c2e"}, # rubber
	w = {color = "7c4c2a", metal = 0.0, rough = 0.62, how = "wood", bare = "c08a50", wears = 0.45, dirt = "26150a"}, # coffin wood
	b = {color = "dcaa48", metal = 0.4, rough = 0.32, how = "brass", bare = "ffdf8e", wears = 0.55, dirt = "4a4524"},
	u = {color = "b8602f", metal = 0.4, rough = 0.34, how = "brass", bare = "ff9f62", wears = 0.5, dirt = "2f6a58"}, # copper
	o = {color = "dccfa6", metal = 0.0, rough = 0.6, how = "bone", bare = "fff6da", wears = 0.4, dirt = "5a3a1e"},
	c = {color = "7c7258", metal = 0.0, rough = 0.95, how = "cloth", bare = "a89c7e", wears = 0.3, dirt = "332318"}, # a strip of a shroud
	p = {color = "d8cdb6", metal = 0.0, rough = 0.95, how = "cloth", bare = "f0e8d2", wears = 0.25, dirt = "7a6444"}, # linen
	x = {color = "b83628", metal = 0.0, rough = 0.75, how = "cloth", bare = "e07058", wears = 0.3, dirt = "4a120c"}, # red paper
	y = {color = "d89c22", metal = 0.1, rough = 0.5, how = "paint", bare = "9aa2aa", wears = 0.55, dirt = "5a3416"}, # yellow paint
	r = {color = "8e3020", metal = 0.1, rough = 0.55, how = "paint", bare = "9aa2aa", wears = 0.45, dirt = "3a1a12"}, # red lead
	t = {color = "74796f", metal = 0.0, rough = 0.95, how = "stone", bare = "a2a89e", wears = 0.35, dirt = "343a2a"},
	e = {color = "c4e4f0", metal = 0.0, rough = 0.2, how = "ice", bare = "ffffff", wears = 0.5, dirt = "7ab4d2"},
	h = {color = "b0605c", metal = 0.02, rough = 0.36, how = "leather", bare = "e8a698", wears = 0.34, dirt = "5a1a20"}, # living skin
	v = {color = "7a0a08", metal = 0.1, rough = 0.25, how = "wet", bare = "b01410", wears = 0.0, dirt = "300404"}, # an enemy's blood
	glove = {color = "786454", metal = 0.0, rough = 0.7, how = "leather", bare = "b89c80", wears = 0.6, dirt = "3a2c24"},
}

static var order := PackedInt32Array() # which corners make a triangle: the same for every square, so the order is made once and cut to length

# parts: boxes as in armory.gd. Gives {group: arrays for a mesh}.
static func build(parts: Array, pivots: Dictionary, glow: Color, level: int, cell := CELL) -> Dictionary:
	var made := {}
	var groups := {}
	for i: int in parts.size():
		var p: Array = parts[i]
		var n: String = p[3] if p.size() > 3 and p[3] else "body"
		if n not in groups:
			groups[n] = []
			made[n] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedVector2Array()]
		groups[n].append(i)
	var stuffs := {}
	for n: String in groups:
		var pivot: Vector3 = pivots.get(n, Vector3.ZERO)
		for i: int in groups[n]:
			var others: Array = []
			var p: Array = parts[i]
			var turn: Vector3 = p[4] if p.size() > 4 and p[4] else Vector3.ZERO
			for k: int in groups[n]:
				var q: Array = parts[k]
				if k != i and turn.is_equal_approx(q[4] if q.size() > 4 and q[4] else Vector3.ZERO):
					others.append(q)
			cut(made[n], p, others, pivot, stuffs, glow, level, cell, i)
	var all := {}
	for n: String in made:
		all[n] = arrays(made[n])
	return all

static func arrays(of: Array) -> Array:
	var many: int = of[0].size() / 4 * 6
	while order.size() < many:
		var first: int = order.size() / 6 * 4
		order.append_array([first, first + 2, first + 1, first, first + 3, first + 2])
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = of[0]
	all[Mesh.ARRAY_NORMAL] = of[1]
	all[Mesh.ARRAY_COLOR] = of[2]
	all[Mesh.ARRAY_TEX_UV] = of[3]
	all[Mesh.ARRAY_TEX_UV2] = of[4]
	all[Mesh.ARRAY_INDEX] = order.slice(0, many)
	return all

# How a stuff looks on this gun: [colour, bare, dirt, how metallic, how rough, way of painting the stuff, how worn, glow or 0]
static func stuff(code: String, glow: Color, level: int) -> Array:
	if code == "g" or code[0] == "!": # the stuff shines, and "!ff2a1a 0.9" says how much
		var much := 2.0 + level * 0.6 if code == "g" else float(code.get_slice(" ", 1)) if " " in code else 2.2
		return [glow if code == "g" else Color(code.substr(1, 6)), Color.WHITE, Color.BLACK, 0.0, 1.0, "glow", 0.0, much]
	var material: Dictionary = STUFF[code[0] if ":" in code else code]
	var color := Color(material.color)
	if ":" in code: # the same stuff in another colour: "o:8c9296" is gray bone (bones.gd)
		color = Color(code.get_slice(":", 1))
		return [color, color.lightened(0.35), color.darkened(0.62), material.metal, material.rough, material.how, material.wears, 0.0]
	if level > 0 and material.metal > 0.2: # stained with the gun's own light
		color = color.lerp(glow.darkened(0.4), 0.55)
	return [color, Color(material.bare), Color(material.dirt), material.metal, material.rough, material.how, material.wears, 0.0]

# One box.
static func cut(to: Array, part: Array, others: Array, pivot: Vector3, stuffs: Dictionary, glow: Color, level: int, cell: float, salt: int) -> void:
	var size: Vector3 = part[1]
	var n := Vector3i(maxi(1, roundi(size.x / cell)), maxi(1, roundi(size.y / cell)), maxi(1, roundi(size.z / cell)))
	var one := size / Vector3(n)
	var half := one / 2
	var many := n.x * n.y * n.z
	var layer := n.x * n.y
	var steps := PackedInt32Array([-1, 1, -n.x, n.x, -layer, layer])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([salt, part[0], size])
	var gone := PackedByteArray() # 1: no block there. 2: and there's light at the bottom
	gone.resize(many)
	var other := {} # block: another stuff than the rest of the box
	var out := [] # what stands out: [side, block, stuff]
	var holes := PackedInt32Array()
	var work: Array = part[5] if part.size() > 5 else []
	var long := 2 if n.z >= n.x and n.z >= n.y else 1 if n.y >= n.x else 0
	var look := stuff_of(part[0], stuffs, glow, level)
	if "round" in work:
		var a := (long + 1) % 3
		var b := (long + 2) % 3
		if n[a] > 2 and n[b] > 2:
			for k: int in n[long]:
				for ca: Array in [[0, 1], [n[a] - 1, -1]]:
					for cb: Array in [[0, 1], [n[b] - 1, -1]]:
						for more: Array in [[0, 0], [0, 1], [1, 0]] if mini(n[a], n[b]) > 5 else [[0, 0]]:
							var c := Vector3i()
							c[long] = k
							c[a] = ca[0] + ca[1] * more[0]
							c[b] = cb[0] + cb[1] * more[1]
							var at := c.x + c.y * n.x + c.z * layer
							if not gone[at]:
								gone[at] = 1
								holes.append(at)
	for w: Variant in work:
		if w is Array:
			stamp(w, n, level, gone, holes, other, out)
	# The gun has been dropped more than once
	var how: String = look[5]
	if how not in ["glow", "wet", "ice", "leather"] and mini(n.x, n.y) > 1 and maxi(n.x, n.y) > 2 and n.z > 1:
		var breaks: float = {steel = 0.16, brass = 0.12, rubber = 0.2, cloth = 0.3}.get(how, 0.42)
		for k in 8:
			if rng.randf() < breaks:
				var at := (n.x - 1) * (k & 1) + (n.y - 1) * (k >> 1 & 1) * n.x + (n.z - 1) * (k >> 2) * layer
				if not gone[at]:
					gone[at] = 1
					holes.append(at)
		for k: int in int(float(n[long]) * float({wood = 0.09, bone = 0.1, stone = 0.12, cloth = 0.05, paint = 0.03}.get(how, 0.0))):
			var c := Vector3i((n.x - 1) * (rng.randi() & 1), (n.y - 1) * (rng.randi() & 1), (n.z - 1) * (rng.randi() & 1))
			c[long] = rng.randi() % n[long]
			var at := c.x + c.y * n.x + c.z * layer
			if not gone[at]:
				gone[at] = 1
				holes.append(at)
	# The box's blocks are painted when first seen, so that a block looks the same from all sides
	var paint := PackedColorArray()
	paint.resize(many)
	paint.fill(Color(0, 0, 0, 0)) # not painted yet
	var shine := PackedVector2Array()
	shine.resize(many)
	var fresh := PackedVector2Array() # how each block looked when the gun was new (`like_new`)
	fresh.resize(many)
	var streaks := PackedFloat32Array()
	for k in 97:
		streaks.append(rng.randf())
	var turn := Basis.from_euler(part[4]) if part.size() > 4 and part[4] else Basis.IDENTITY
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var news := PackedVector2Array()
	var back := turn.inverse()
	for s in 6:
		var side: Vector3i = SIDES[s]
		var a := s >> 1 # the axis the side looks along
		var u := 2 if a == 0 else 0
		var v := 2 if a == 1 else 1
		var sign_ := 1 if s & 1 else -1
		var du: int = steps[u * 2 + 1]
		var dv: int = steps[v * 2 + 1]
		var first: int = (n[a] - 1) * steps[s] if s & 1 else 0
		# What other boxes hide of this side, and the dirt around the other boxes
		var hidden := PackedByteArray()
		var plane := sign_ * size[a] / 2
		for q: Array in others:
			var from: Vector3 = back * (q[2] - part[2])
			var wide: Vector3 = q[1] / 2
			if q.size() > 5: # something's cut into that one, and you may look in
				wide -= Vector3.ONE * cell * 2.2
			var low: float = (from[a] - wide[a] - plane) * sign_ # as seen from this side: where the other box begins and ends, above the side or below
			var high: float = (from[a] + wide[a] - plane) * sign_
			if sign_ < 0:
				var was := low
				low = high
				high = was
			if high < 0.00005 or low > one[a] * 0.6:
				continue
			var u0 := (from[u] - wide[u] + size[u] / 2) / one[u]
			var u1 := (from[u] + wide[u] + size[u] / 2) / one[u]
			var v0 := (from[v] - wide[v] + size[v] / 2) / one[v]
			var v1 := (from[v] + wide[v] + size[v] / 2) / one[v]
			if u1 < -0.5 or v1 < -0.5 or u0 > n[u] + 0.5 or v0 > n[v] + 0.5:
				continue
			if not hidden:
				hidden.resize(n[u] * n[v])
			var covers := low < -0.00005
			for y in range(maxi(0, floori(v0 - 0.7)), mini(n[v], ceili(v1 + 0.7))):
				for x in range(maxi(0, floori(u0 - 0.7)), mini(n[u], ceili(u1 + 0.7))):
					if covers and x >= u0 - 0.05 and x + 1 <= u1 + 0.05 and y >= v0 - 0.05 and y + 1 <= v1 + 0.05:
						hidden[x + y * n[u]] = 2
					elif not hidden[x + y * n[u]]:
						hidden[x + y * n[u]] = 1
		var face := Vector3(side)
		var ru := Vector3.ZERO
		var rv := Vector3.ZERO
		ru[u] = half[u]
		rv[v] = half[v]
		if Vector3(side).dot(ru.cross(rv)) < 0:
			ru = -ru
		var corner := face * half
		var c0 := corner - ru - rv
		var c1 := corner + ru - rv
		var c2 := corner + ru + rv
		var c3 := corner - ru + rv
		var nu := ru.normalized()
		var nv := rv.normalized()
		for y in n[v]:
			var at: int = first + y * dv
			for x in n[u]:
				var here: int = at + x * du
				var h: int = hidden[x + y * n[u]] if hidden else 0
				if gone[here] or h == 2:
					continue
				if paint[here].a == 0:
					dab(here, n, layer, long, look if here not in other else stuff_of(other[here], stuffs, glow, level), streaks, rng, paint, shine, fresh)
				var middle := Vector3((here % n.x + 0.5) * one.x, (here / n.x % n.y + 0.5) * one.y, (here / layer + 0.5) * one.z) - size / 2
				var color := paint[here]
				if h == 1 and shine[here].x >= 0:
					color = color.lerp(look[2], 0.45) * 0.72
				var leans := (face + nu * rng.randf_range(-0.07, 0.07) + nv * rng.randf_range(-0.07, 0.07)).normalized()
				var gloss := shine[here]
				points.append(middle + c0)
				points.append(middle + c1)
				points.append(middle + c2)
				points.append(middle + c3)
				for k in 4:
					normals.append(leans)
					colors.append(color)
					uvs.append(gloss)
					news.append(fresh[here])
	# Around whatever has been cut out
	for here: int in holes:
		var c := Vector3i(here % n.x, here / n.x % n.y, here / layer)
		var middle := Vector3((c.x + 0.5) * one.x, (c.y + 0.5) * one.y, (c.z + 0.5) * one.z) - size / 2
		for s in 6:
			var side: Vector3i = SIDES[s]
			var next: Vector3i = c - side # who looks at us from there
			if next.x < 0 or next.y < 0 or next.z < 0 or next.x >= n.x or next.y >= n.y or next.z >= n.z:
				continue
			var there: int = here - steps[s]
			if gone[there]:
				continue
			if paint[there].a == 0:
				dab(there, n, layer, long, look if there not in other else stuff_of(other[there], stuffs, glow, level), streaks, rng, paint, shine, fresh)
			var color := paint[there]
			var gloss := shine[there]
			var outside: bool = c.x == 0 and s == 0 or c.x == n.x - 1 and s == 1 or c.y == 0 and s == 2 or c.y == n.y - 1 and s == 3 or c.z == 0 and s == 4 or c.z == n.z - 1 and s == 5
			if gone[here] > 1: # there's light in the cut
				color = glow if outside else glow.darkened(0.35)
				gloss = Vector2(-(2.0 + level * 0.6), 1.0)
			elif gloss.x >= 0:
				var deep := gone[here + steps[s]] if not outside else 0
				color = color.lerp(look[2], 0.3) * (0.62 if outside else 0.3 if deep else 0.45) # dirt gets in there, and light doesn't
				color.a = 1.0
				gloss = Vector2(gloss.x * 0.5, minf(gloss.y + 0.25, 1.0))
			var face := Vector3(side)
			var ru := Vector3(0, half.y, 0) if s < 2 else Vector3(half.x, 0, 0)
			var rv := Vector3(0, 0, half.z) if s < 4 else Vector3(0, half.y, 0)
			if face.dot(ru.cross(rv)) < 0:
				ru = -ru
			var on := middle - face * half
			points.append(on - ru - rv)
			points.append(on + ru - rv)
			points.append(on + ru + rv)
			points.append(on - ru + rv)
			for k in 4:
				normals.append(face)
				colors.append(color)
				uvs.append(gloss)
				news.append(OLD) # what is cut out stays dark
	# And what stands out
	for o: Array in out:
		var s: int = o[0]
		var here: int = o[1]
		if gone[here]:
			continue
		var part_look: Array = look if o[2] == "" else stuff_of(o[2], stuffs, glow, level)
		dab(here, n, layer, long, part_look, streaks, rng, paint, shine, fresh)
		var color := paint[here].lerp(part_look[1], 0.4) if part_look[7] == 0 else paint[here] # every hand goes over a block that stands out
		var gloss := shine[here]
		var face := Vector3(SIDES[s])
		var middle := Vector3((here % n.x + 0.5) * one.x, (here / n.x % n.y + 0.5) * one.y, (here / layer + 0.5) * one.z) - size / 2
		var high: float = half[s >> 1] * 0.42
		var on := middle + face * (half + Vector3.ONE * high)
		for t in 6:
			var side := Vector3(SIDES[t])
			if side.dot(face) < -0.5:
				continue
			var thick := half
			thick[s >> 1] = high
			var ru := Vector3(0, thick.y, 0) if t < 2 else Vector3(thick.x, 0, 0)
			var rv := Vector3(0, 0, thick.z) if t < 4 else Vector3(0, thick.y, 0)
			if side.dot(ru.cross(rv)) < 0:
				ru = -ru
			var m := on + side * thick
			points.append(m - ru - rv)
			points.append(m + ru - rv)
			points.append(m + ru + rv)
			points.append(m - ru + rv)
			for k in 4:
				normals.append(side)
				colors.append(color if t == s else color * 0.8)
				uvs.append(gloss)
				news.append(fresh[here])
	to[0].append_array(Transform3D(turn, part[2] - pivot) * points)
	to[1].append_array(Transform3D(turn, Vector3.ZERO) * normals if turn != Basis.IDENTITY else normals)
	to[2].append_array(colors)
	to[3].append_array(uvs)
	to[4].append_array(news)

static func stuff_of(code: String, stuffs: Dictionary, glow: Color, level: int) -> Array:
	if code not in stuffs:
		stuffs[code] = stuff(code, glow, level)
	return stuffs[code]

# Puts a little picture on a side.
static func stamp(w: Array, n: Vector3i, level: int, gone: PackedByteArray, holes: PackedInt32Array, other: Dictionary, out: Array) -> void:
	var text: String = w[3]
	var rows: PackedStringArray
	var writes := text[0] == ">"
	if writes:
		rows = PackedStringArray(["", "", "", "", ""])
		for letter: String in text.substr(1 if text[1] < "a" else 2):
			var digit_rows: PackedStringArray = String(DIGITS[letter]).split("/")
			for k in 5:
				rows[k] += ("." if rows[k] else "") + digit_rows[k]
	else:
		rows = text.split("/")
	var wide := 0
	for row: String in rows:
		wide = maxi(wide, row.length())
	var times: int = w[4] if w.size() > 4 else 1
	var step := Vector2i.ZERO
	if w.size() > 5:
		step = w[5] if w[5] is Vector2i else Vector2i(int(w[5]), 0)
	var layer := n.x * n.y
	for name: String in {x = ["l", "r"]}.get(w[0], [w[0]]):
		var s: int = {l = 0, r = 1, u = 2, t = 3, f = 4, b = 5}[name]
		var a := s >> 1
		var across: int = n.z if a == 0 else n.x
		var down: int = n.z if a == 1 else n.y
		var u0: int = (across - wide) / 2 if w[1] == MID else across + int(w[1]) - wide + 1 if w[1] < 0 else int(w[1])
		var v0: int = (down - rows.size()) / 2 if w[2] == MID else down + int(w[2]) - rows.size() + 1 if w[2] < 0 else int(w[2])
		for k in times:
			for y in rows.size():
				var row: String = rows[y] if not writes or text[1] < "a" else rows[y].replace("#", text[1])
				var v := v0 + y + step.y * k
				if v < 0 or v >= down:
					continue
				for x in row.length():
					var letter: String = row[x]
					var u := u0 + x + step.x * k
					if writes and s == 1: # the row reads the other way from there
						u = across - 1 - u0 - x if w[1] != MID else u0 + wide - 1 - x
					if letter == "." or letter == " " or u < 0 or u >= across:
						continue
					var c := Vector3i()
					if a == 0:
						c = Vector3i(0, n.y - 1 - v, u)
					elif a == 1:
						c = Vector3i(u, 0, v)
					else:
						c = Vector3i(u, n.y - 1 - v, 0)
					c[a] = n[a] - 1 if s & 1 else 0
					var inwards := -1 if s & 1 else 1
					var deep := 0
					var lit := 1
					match letter:
						"#": deep = 1
						"@": deep = 2
						"%": deep = 3
						"-":
							deep = int(level > 0)
							lit = 2
						"=":
							deep = int(level > 1)
							lit = 2
						"+": out.append([s, c.x + c.y * n.x + c.z * layer, ""])
						_:
							var at := c.x + c.y * n.x + c.z * layer
							if letter == letter.to_upper():
								out.append([s, at, letter.to_lower()])
							else:
								other[at] = letter
					for d in mini(deep, n[a]):
						c[a] += inwards * int(d > 0)
						var at := c.x + c.y * n.x + c.z * layer
						if not gone[at]:
							gone[at] = lit
							holes.append(at)

# Paints one block: the block's colour, and how metallic and rough the block is. Glowing blocks say how much, below 0.
static func dab(at: int, n: Vector3i, layer: int, long: int, look: Array, streaks: PackedFloat32Array, rng: RandomNumberGenerator, paint: PackedColorArray, shine: PackedVector2Array, fresh: PackedVector2Array) -> void:
	var x := at % n.x
	var y := at / n.x % n.y
	var z := at / layer
	var edges := int(x == 0 or x == n.x - 1) + int(y == 0 or y == n.y - 1) + int(z == 0 or z == n.z - 1)
	var along := z if long == 2 else y if long == 1 else x # which way the stuff was sawn, drawn or grown
	var across := x + y * 5 if long == 2 else x + z * 5 if long == 1 else y + z * 5
	var streak: float = streaks[across % 97]
	var next: float = streaks[(across * 7 + (along >> 2) * 13 + 5) % 97]
	var dice := rng.randf()
	var fine := rng.randf()
	var color: Color = look[0]
	var metal: float = look[3]
	var rough: float = look[4]
	var run := streaks[(across * 3 + (along >> 2) * 17 + 40) % 97] # the surface is rubbed off in long strokes, not in dots
	var worn: bool = edges > 1 and run < look[6] and dice < 0.9 or edges > 2
	match look[5]:
		"glow":
			paint[at] = Color(color * (0.86 + 0.28 * fine), 1.0)
			shine[at] = Vector2(-look[7], 1.0)
			fresh[at] = OLD
			return
		"steel": # brushed one way, blue where the steel was hot, brown where hands have been
			if worn:
				color = look[1] * (0.72 + 0.4 * fine)
				metal = minf(metal + 0.15, 0.55)
				rough *= 0.8
			else:
				color *= (0.84 + 0.16 * streak + 0.16 * next + 0.08 * fine)
				if sin(x * 0.9 + streaks[3] * 9.0) * sin(y * 0.8 + streaks[4] * 9.0) * sin(z * 0.37 + streaks[5] * 9.0) > 0.42:
					color = color.lerp(look[2], 0.45)
					rough = minf(rough + 0.3, 1.0)
				elif dice > 0.965: # scratched
					color = color.lerp(look[1], 0.55)
				elif next > 0.93:
					color = color.lerp(look[1], 0.3)
		"brass":
			if worn:
				color = look[1] * (0.8 + 0.3 * fine)
				rough *= 0.8
			else:
				color *= (0.74 + 0.26 * next + 0.2 * fine)
				if sin(x * 1.3 + streaks[3] * 9.0) * sin(y * 1.1 + streaks[4] * 9.0 + z * 0.5) > 0.72 or dice > 0.96:
					color = color.lerp(look[2], 0.5)
					rough = minf(rough + 0.35, 1.0)
					metal *= 0.5
		"rubber": # chequered, so the rubber doesn't slip
			color *= (1.12 if (x + y + z) % 2 else 0.84) * (0.9 + 0.16 * fine)
			if worn:
				color = color.lerp(look[1], 0.75)
			elif dice > 0.94:
				color = color.lerp(look[2], 0.6)
		"wood": # along the grain, and dark where the wood has split
			color *= 0.62 + 0.5 * streak + 0.26 * next + 0.1 * fine
			if streak < 0.13 and next > 0.25:
				color = color.lerp(look[2], 0.8)
				rough = 1.0
			elif worn:
				color = color.lerp(look[1], 0.7)
				rough *= 0.8
			elif next > 0.93:
				color = color.lerp(look[1], 0.35)
			elif sin(along * 0.33 + streaks[8] * 9.0) * sin(across * 1.7 + streaks[9] * 9.0) > 0.88: # a knot
				color = color.lerp(look[2], 0.6)
		"bone": # cracks along the bone, brown at the bottom of the cracks
			color *= 0.84 + 0.12 * streak + 0.14 * fine
			if streak > 0.84 and next > 0.4 or dice > 0.965:
				color = color.lerp(look[2], 0.72)
			elif worn:
				color = look[1] * (0.92 + 0.12 * fine)
			elif sin(along * 0.4 + streaks[8] * 9.0) > 0.7:
				color = color.lerp(look[2], 0.22)
		"stone":
			color *= 0.74 + 0.22 * next + 0.3 * fine
			if dice > 0.93:
				color = color.lerp(look[2], 0.7)
			elif worn:
				color = look[1] * (0.8 + 0.25 * fine)
			elif sin(x * 0.7 + streaks[3] * 9.0) * sin(y * 0.6 + streaks[4] * 9.0) * sin(z * 0.5 + streaks[5] * 9.0) > 0.3: # moss
				color = color.lerp(Color(0.22, 0.27, 0.13), 0.7)
		"paint": # and steel where the paint has come off
			color *= 0.84 + 0.14 * next + 0.16 * fine
			if worn or dice > 0.975:
				color = look[1] * (0.62 + 0.4 * fine)
				metal = 0.4
				rough = 0.4
			elif edges > 1 or dice > 0.95: # and rust around that
				color = color.lerp(look[2], 0.6)
				rough = 0.95
		"cloth": # over and under
			color *= (1.12 if (x + y + z) % 2 else 0.86) * (0.84 + 0.2 * next + 0.14 * fine)
			if worn:
				color = color.lerp(look[1], 0.7)
			elif sin(x * 0.8 + streaks[3] * 9.0) * sin(y * 0.7 + streaks[4] * 9.0) * sin(z * 0.6 + streaks[5] * 9.0) > 0.34:
				color = color.lerp(look[2], 0.6)
		"leather":
			color *= 0.8 + 0.2 * next + 0.24 * fine
			if worn:
				color = color.lerp(look[1], 0.75)
			elif dice > 0.93:
				color = color.lerp(look[2], 0.5)
		"ice":
			color *= 0.7 + 0.35 * next + 0.2 * fine
			rough = 0.12 + 0.3 * fine
			if dice > 0.8 or worn:
				color = look[1]
			elif dice < 0.2:
				color = color.lerp(look[2], 0.8)
		"wet":
			color *= 0.7 + 0.7 * fine
			rough = 0.15 + 0.25 * fine
			if dice > 0.8:
				color = look[1]
			elif dice < 0.25:
				color = look[2]
	paint[at] = Color(color.r, color.g, color.b, 1.0)
	shine[at] = Vector2(metal, rough)
	fresh[at] = like_new(look, edges, streak, next, fine, (x + y + z) % 2 == 1)

const OLD := Vector2(-1, -1) # a block that a rag can't make any newer

# How the block looked before anybody fired the gun: even, dark and oiled, a bright line along every edge, and the pattern of the stuff without dirt and scratches. Colour and
# roughness in two numbers below 0, because above 0 the mesh would say something else (UV2 in paint.gd): red and green, and blue and how rough.
static func like_new(look: Array, edges: int, streak: float, next: float, fine: float, odd: bool) -> Vector2:
	var color: Color = look[0]
	var rough: float = look[4]
	match look[5]:
		"steel", "brass":
			color = color * (0.98 + 0.05 * streak + 0.04 * fine)
			rough *= 0.5
		"rubber":
			color = color * (1.05 if odd else 0.85)
			rough *= 0.85
		"wood":
			color = color * (0.8 + 0.34 * streak + 0.14 * next)
			rough *= 0.45
		"cloth", "leather":
			color = color * (1.1 if odd else 0.94)
			rough *= 0.8
		"paint":
			color = color * (1.02 + 0.05 * fine)
			rough *= 0.45
		_:
			color = color * (0.9 + 0.16 * next + 0.06 * fine)
			rough *= 0.7
	if edges > 1:
		color = color.lerp(look[1], 0.34)
	var red: float = roundf(clampf(color.r, 0.0, 1.0) * 255.0)
	var green: float = roundf(clampf(color.g, 0.0, 1.0) * 255.0)
	var blue: float = roundf(clampf(color.b, 0.0, 1.0) * 255.0)
	return Vector2(-2.0 - red * 256.0 - green, -2.0 - blue * 256.0 - roundf(clampf(rough, 0.0, 1.0) * 255.0))
