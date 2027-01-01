extends RefCounted
# How an attachment hangs on the gunsmith's wall and lies in the player's hand: alone, without the gun. Special attachments (fits.gd) and standard parts (sets.gd)
# go the same way. Many attachments are several pieces that sit far apart on the gun. On the wall the pieces come together, each piece with the back on
# the boards and on pegs, turned so that the player sees the broadest side. shop.gd builds the wall, and bench.gd brings the pieces to the gun.

const Arena := preload("res://game/arena.gd")
const Guns := preload("res://game/guns.gd")
const Fits := preload("res://game/fits.gd")
const Sets := preload("res://game/sets.gd")
const NEAR := 0.008 # metres. Boxes closer than twice that are one piece
const GAP := 0.02 # between two pieces on the wall, before the pieces are made bigger
const MOST := 2.6 # times as big as on the gun
const DEEP := 0.19 # how far the attachment may stand out from the boards
const UPRIGHT := ["bell", "censer", "scythe_torch"] # what hangs from something, and never lies on one side
const PEG := "4a5258"
const PAINT := "a8926a" # the shape that stays on the boards while the attachment is away
const LINE := 0.014 # and how much bigger than the attachment the shape is
const EDGES := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]] # of a box, between the corners that get_endpoint counts

static var known := {} # attachment: the pieces, as lists of blocks

# Each block of an attachment, as the gun sees the block: [where the block is and how the block is turned, size, the block's line in the table].
static func blocks(part: String) -> Array:
	if part not in Fits.ALL:
		return Sets.ALL[part].boxes.map(func(b: Array) -> Array: return [Transform3D(Basis.from_euler(b[4]), b[1]), b[0], b])
	var wall: Dictionary = Fits.ALL[part].get("wall", {})
	var hides: Array = wall.get("hides", []) + ["gore"] # no blood: a new spike is clean
	return (Fits.ALL[part].parts + wall.get("adds", [])).filter(func(b: Array) -> bool: return b.size() < 4 or b[3] not in hides) \
			.map(func(b: Array) -> Array: return [Transform3D(Basis.from_euler(b[4] if b.size() > 4 else Vector3.ZERO), b[2]), b[1], b])

static func room_of(piece: Array, seen := Basis.IDENTITY) -> AABB:
	var all := AABB()
	for k in piece.size():
		var one := Transform3D(seen) * (piece[k][0] as Transform3D) * AABB(-piece[k][1] / 2, piece[k][1])
		all = all.merge(one) if k else one
	return all

# The pieces an attachment falls into without the gun. A lone block of a special attachment says nothing on the wall, so such a block isn't there.
static func pieces(part: String) -> Array:
	if part not in known:
		var all := []
		for b: Array in blocks(part):
			var one := [b]
			var room := room_of(one).grow(NEAR)
			for piece: Array in all.duplicate():
				if piece.any(func(o: Array) -> bool: return room_of([o]).grow(NEAR).intersects(room)):
					one += piece
					all.erase(piece)
			all.append(one)
		if part in Fits.ALL and all.any(func(piece: Array) -> bool: return piece.size() > 1):
			all = all.filter(func(piece: Array) -> bool: return piece.size() > 1)
		known[part] = all
	return known[part]

static func middle_of(part: String) -> Vector3:
	return room_of(pieces(part).reduce(func(sum: Array, piece: Array) -> Array: return sum + piece, [])).get_center()

# The attachment alone, a child for each piece, all where the pieces are on the gun.
static func loose(part: String, level: int) -> Node3D:
	var root := Node3D.new()
	root.name = part
	var all := pieces(part)
	for i in all.size():
		var piece: Node3D
		if part in Fits.ALL:
			piece = Guns.Armory.shown(Guns.meshes(part + " alone", level)["piece%d" % i])
		else:
			piece = Node3D.new()
			Guns.Extras.draw(piece, all[i].map(func(b: Array) -> Array: return b[2]), Vector3.ZERO, Color("7dffc8"), true)
		root.add_child(piece)
	return root

# How the attachment hangs in a place so wide and so high. seen: how the attachment is turned, with +z out of the wall. big: how many times bigger than on the gun. moves: how far each piece
# goes from the piece's place on the gun, as the gun sees that. middle: of everything then, as the gun sees that. room: of each piece on the wall, from the middle.
static func lay(part: String, wide: float, high: float) -> Dictionary:
	var all := pieces(part)
	var side := Basis(Vector3.UP, PI / 2) # the muzzle to the left, as the player sees the gun on the bench
	var ways: Array[Basis] = [side, Basis(Vector3.UP, PI), Basis(Vector3.RIGHT, PI / 2) * side] # from the side, from the muzzle, from above
	var shows := ways.map(func(way: Basis) -> float: return all.reduce(func(sum: float, piece: Array) -> float: return sum + room_of(piece, way).size.x * room_of(piece, way).size.y, 0.0))
	var way: Basis = ways[0] if maxf(shows[1], shows[2]) < shows[0] * 1.5 else ways[1] if shows[1] >= shows[2] else ways[2]
	var best := {score = 0.0}
	for rolled in 1 if part in UPRIGHT else 2:
		var seen := Basis(Vector3.BACK, rolled * PI / 2) * way
		var rooms := all.map(func(piece: Array) -> AABB: return room_of(piece, seen))
		var layouts := [together(rooms)]
		for across in range(1, rooms.size() + 1) if rooms.size() > 1 else []:
			layouts.append(in_rows(rooms, across))
		for k in layouts.size():
			var moves: Array = layouts[k]
			if not moves:
				continue
			var whole := AABB()
			for i in rooms.size():
				whole = whole.merge(rooms[i] * Transform3D(Basis(), -moves[i])) if i else rooms[i] * Transform3D(Basis(), -moves[i])
			var big := minf(minf(wide / whole.size.x, high / whole.size.y), minf(DEEP / whole.size.z, MOST))
			var score: float = big * (1.0 if k == 0 else 0.75) * (0.65 if rolled else 1.0)
			if score > best.score:
				best = {score = score, seen = seen, big = big, whole = whole, moves = moves, rooms = rooms}
	var middle: Vector3 = best.whole.get_center()
	var back: Basis = best.seen.inverse()
	return {seen = best.seen, big = best.big, size = best.whole.size * best.big, moves = best.moves.map(func(m: Vector3) -> Vector3: return back * m), middle = back * middle,
		room = range(all.size()).map(func(i: int) -> AABB: return AABB((best.rooms[i].position + best.moves[i] - middle) * best.big, best.rooms[i].size * best.big))}

# The pieces stay as the pieces are on the gun, only closer. Nothing, if one piece would hide most of another piece.
static func together(rooms: Array) -> Array:
	var moves := []
	moves.resize(rooms.size())
	moves.fill(Vector3.ZERO)
	for axis in 2:
		var order := range(rooms.size())
		order.sort_custom(func(a: int, b: int) -> bool: return rooms[a].position[axis] < rooms[b].position[axis])
		var reaches: float = rooms[order[0]].end[axis]
		var closer := 0.0
		for i: int in order:
			closer += maxf(rooms[i].position[axis] - reaches - GAP, 0)
			moves[i][axis] = -closer
			reaches = maxf(reaches, rooms[i].end[axis])
	var over := false
	for i in rooms.size():
		for k in i:
			var a := Rect2(rooms[i].position.x + moves[i].x, rooms[i].position.y + moves[i].y, rooms[i].size.x, rooms[i].size.y)
			var b := Rect2(rooms[k].position.x + moves[k].x, rooms[k].position.y + moves[k].y, rooms[k].size.x, rooms[k].size.y)
			var both := a.intersection(b).get_area()
			if both > 0.4 * minf(a.get_area(), b.get_area()):
				return []
			over = over or both > 0
	for i in rooms.size(): # each piece has the back on the boards, but for pieces that lie over each other
		moves[i].z = 0.0 if over else -rooms[i].position.z
	return moves

# The pieces side by side, so many in a row.
static func in_rows(rooms: Array, across: int) -> Array:
	var most := Vector3.ZERO
	for room: AABB in rooms:
		most = most.max(room.size)
	var moves := []
	for i in rooms.size():
		var to := Vector3((i % across) * (most.x + GAP), -(i / across) * (most.y + GAP), rooms[i].size.z / 2)
		moves.append(to - rooms[i].get_center())
	return moves

# The attachment in the place, ready to go under something that hangs on the wall with the middle there.
static func put(node: Node3D, laid: Dictionary) -> Node3D:
	node.basis = laid.seen.scaled(Vector3.ONE * laid.big)
	node.position = -(node.basis * laid.middle)
	for i in laid.moves.size():
		node.get_child(i).position = laid.moves[i]
	return node

# Pegs of steel under each piece, right where the piece's lowest edge is, from the boards out to the front of the piece.
static func pegs(part: String, laid: Dictionary) -> Array:
	var all := pieces(part)
	var boxes := []
	for i in all.size():
		var room: AABB = laid.room[i]
		var on := Transform3D(laid.seen.scaled(Vector3.ONE * laid.big), Vector3.ZERO) * Transform3D(Basis(), laid.moves[i] - laid.middle)
		for share: float in [0.22, 0.78] if room.size.x > 0.12 else [0.5]:
			var x := room.position.x + room.size.x * share
			var under := lowest(all[i], on, x)
			var out: float = room.end.z + laid.size.z / 2 # from the boards
			boxes.append([Vector3(x, under - 0.005, out / 2 + 0.004 - laid.size.z / 2), Vector3(0.01, 0.01, out + 0.012), PEG])
			boxes.append([Vector3(x, under + 0.001, room.end.z + 0.008), Vector3(0.01, 0.022, 0.008), PEG])
	return boxes

# How far down the blocks go over this place: along the edges of each block, because many blocks are slanted.
static func lowest(piece: Array, on: Transform3D, x: float) -> float:
	var least := INF
	for b: Array in piece:
		var place: Transform3D = on * b[0]
		var room := AABB(-b[1] / 2, b[1])
		var corners := range(8).map(func(k: int) -> Vector3: return place * room.get_endpoint(k))
		for edge: Array in EDGES:
			var a: Vector3 = corners[edge[0]]
			var c: Vector3 = corners[edge[1]]
			if (a.x - x) * (c.x - x) <= 0:
				least = minf(least, minf(a.y, c.y) if absf(a.x - c.x) < 0.0001 else lerpf(a.y, c.y, (x - a.x) / (c.x - a.x)))
	return least if least < INF else 0.0

# The attachment's shape, painted flat on the boards, from the blocks alone. A little bigger than the attachment, so a dark attachment has a pale line round the attachment.
static func shape(part: String, laid: Dictionary) -> Node3D:
	var flat := Node3D.new()
	flat.scale = Vector3(1, 1, 0.01)
	var inside := Node3D.new()
	inside.basis = laid.seen.scaled(Vector3.ONE * laid.big)
	inside.position = -(inside.basis * laid.middle)
	flat.add_child(inside)
	var all := []
	for i in laid.moves.size():
		all.append_array(pieces(part)[i].map(func(b: Array) -> Array: return [Transform3D(Basis(), laid.moves[i]) * b[0], b[1] + Vector3.ONE * LINE / laid.big, Arena.matte(Color(PAINT))]))
	Arena.batch(inside, all)
	for drawn: GeometryInstance3D in inside.get_children():
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return flat
