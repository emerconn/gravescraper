extends RefCounted
# Body parts that can be shot to pieces. A part is a plain box until it's first hit, then a grid of small
# blocks: hits remove blocks, and blocks no longer joined to the body fall off.
#
# A piece is a dictionary: mesh (the MeshInstance3D), size, root (where it joins the body, in the mesh's space),
# and once damaged: dims, cells (1 for each block still there), left (share remaining), box (bounds of what's left),
# torn (blocks the last hits knocked out) and cuts (planes, in the mesh's space, that slice the blocks; what's under them stays).

const BLOCK := 0.075
const CHEST_BLOCK := 0.105 # it's big, and redrawing it takes time
const SIDES := [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]

static func bounds(piece: Dictionary) -> AABB:
	return piece.get("box", AABB(-piece.size / 2, piece.size))

static func split(piece: Dictionary) -> void:
	if piece.has("cells"):
		return
	var d := Vector3i((piece.size / (CHEST_BLOCK if piece.root == Vector3.ZERO else BLOCK)).round()).max(Vector3i.ONE * 3)
	piece.dims = d
	piece.skin = piece.mesh.material_override
	piece.cells = PackedByteArray()
	piece.cells.resize(d.x * d.y * d.z)
	piece.cells.fill(1)
	piece.cuts = []

static func index(d: Vector3i, c: Vector3i) -> int:
	return c.x + d.x * (c.y + d.y * c.z)

static func cell_at(piece: Dictionary, at: Vector3) -> Vector3i:
	return Vector3i(((at / piece.size + Vector3.ONE / 2) * Vector3(piece.dims)).floor()).clamp(Vector3i.ZERO, piece.dims - Vector3i.ONE)

static func center(piece: Dictionary, c: Vector3i) -> Vector3:
	return ((Vector3(c) + Vector3.ONE / 2) / Vector3(piece.dims) - Vector3.ONE / 2) * piece.size

# Where a line first meets what's left of the piece, in the mesh's space, or null.
static func meet(piece: Dictionary, from: Vector3, dir: Vector3) -> Variant:
	var back: Transform3D = piece.mesh.global_transform.affine_inverse()
	var a := back * from
	var d := (back.basis * dir).normalized()
	var at: Variant = AABB(-piece.size / 2, piece.size).intersects_ray(a, d)
	if at == null or not piece.has("cells"):
		return at
	var inside := AABB(-piece.size / 2, piece.size).grow(0.01)
	at += d * 0.005
	while inside.has_point(at):
		if piece.cells[index(piece.dims, cell_at(piece, at))]:
			return at
		at += d * BLOCK * 0.4
	return null # straight through a hole

# Knocks out an uneven lump around a point. Returns how many blocks.
static func carve(piece: Dictionary, at: Vector3, radius: float) -> int:
	split(piece)
	if not piece.has("torn"):
		piece.torn = PackedByteArray()
		piece.torn.resize(piece.cells.size())
	var shape := Vector3(randf_range(0.8, 1.35), randf_range(0.8, 1.35), randf_range(0.8, 1.35))
	var low := cell_at(piece, at - shape * radius)
	var high := cell_at(piece, at + shape * radius)
	var hit := cell_at(piece, at)
	var gone := 0
	for z in range(low.z, high.z + 1):
		for y in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				var c := Vector3i(x, y, z)
				var i := index(piece.dims, c)
				# Rough edges
				if piece.cells[i] and (c == hit or ((center(piece, c) - at) / shape).length() < radius * randf_range(0.8, 1.1)):
					piece.cells[i] = 0
					piece.torn[i] = 1
					gone += 1
	for extra in piece.mesh.get_children(): # eyes, mouth
		if extra is MeshInstance3D and extra.position.distance_to(at) < radius + 0.04:
			extra.hide()
	return gone

# Slices a piece with a plane in world space. It keeps what's under the plane; the rest comes back as a piece
# of its own, without a mesh. Empty if there's nothing worth cutting off.
static func cut(piece: Dictionary, world_plane: Plane) -> Dictionary:
	var plane: Plane = piece.mesh.global_transform.affine_inverse() * world_plane
	var reach: float = (piece.size / 2).dot(plane.normal.abs())
	if absf(plane.d) > reach - 0.02:
		return {}
	split(piece)
	var d: Vector3i = piece.dims
	var half: float = (piece.size / Vector3(d) / 2).dot(plane.normal.abs())
	var under: PackedByteArray = piece.cells.duplicate()
	var over: PackedByteArray = piece.cells.duplicate()
	var most := [0, 0] # blocks mostly on each side
	for i in under.size():
		if piece.cells[i]:
			var high := plane.distance_to(center(piece, Vector3i(i % d.x, i / d.x % d.y, i / (d.x * d.y))))
			under[i] = int(high < half)
			over[i] = int(high > -half)
			most[int(high > 0)] += 1
	if most.min() < 3:
		return {}
	var off := piece.duplicate()
	for key in ["dirty", "torn"]:
		off.erase(key)
	off.cells = over
	off.cuts = piece.cuts + [-plane]
	measure(off)
	piece.cells = under
	piece.cuts = piece.cuts + [plane]
	measure(piece)
	return off

# Whether a spot is on a side that has been cut away.
static func is_cut(piece: Dictionary, at: Vector3) -> bool:
	return piece.get("cuts", []).any(func(p: Plane) -> bool: return p.distance_to(at) > 0)

static func measure(piece: Dictionary) -> void:
	var d: Vector3i = piece.dims
	var low := d
	var high := Vector3i.ZERO
	for i in piece.cells.size():
		if piece.cells[i]:
			var c := Vector3i(i % d.x, i / d.x % d.y, i / (d.x * d.y))
			low = low.min(c)
			high = high.max(c)
	var count: int = piece.cells.count(1)
	piece.left = float(count) / piece.cells.size()
	if count:
		var half: Vector3 = piece.size / Vector3(d) / 2
		piece.box = AABB(center(piece, low) - half, center(piece, high) - center(piece, low) + half * 2)

# Splits off everything no longer joined to the body and returns those blocks (empty if none).
static func loose(piece: Dictionary) -> PackedByteArray:
	var d: Vector3i = piece.dims
	var axis: int = piece.root.abs().max_axis_index()
	var end := d[axis] - 1 if piece.root[axis] > 0 else 0
	var kept := PackedByteArray()
	kept.resize(piece.cells.size())
	var queue: Array[Vector3i] = []
	for z in d.z:
		for y in d.y:
			for x in d.x:
				var c := Vector3i(x, y, z)
				if piece.cells[index(d, c)] and (is_core(d, c) if piece.root == Vector3.ZERO else c[axis] == end):
					kept[index(d, c)] = 1
					queue.append(c)
	if queue.is_empty() and piece.cuts and piece.root == Vector3.ZERO: # a slab from beside the spine
		var i: int = piece.cells.find(1)
		if i >= 0:
			kept[i] = 1
			queue.append(Vector3i(i % d.x, i / d.x % d.y, i / (d.x * d.y)))
	while queue:
		var c: Vector3i = queue.pop_back()
		for side: Vector3i in SIDES:
			var n := c + side
			if n == n.clamp(Vector3i.ZERO, d - Vector3i.ONE):
				var i := index(d, n)
				if piece.cells[i] and not kept[i]:
					kept[i] = 1
					queue.append(n)
	var fell := PackedByteArray()
	for i in kept.size():
		if piece.cells[i] and not kept[i]:
			if fell.is_empty():
				fell.resize(kept.size())
			fell[i] = 1
	piece.cells = kept
	measure(piece)
	return fell

# Down the middle of a part, where the bone is.
static func is_core(d: Vector3i, c: Vector3i) -> bool:
	var long := d.max_axis_index()
	for axis in 3:
		if (axis != long or d[axis] < 7) and absf((c[axis] + 0.5) / d[axis] - 0.5) > 0.2:
			return false
	return true

# What a block looks like inside: 1 flesh, 2 bone, 3 brain.
static func inside(piece: Dictionary, c: Vector3i) -> int:
	var d: Vector3i = piece.dims
	var rim := c.x == 0 or c.z == 0 or c.x == d.x - 1 or c.z == d.z - 1
	if piece.has("brain"):
		if c.y < d.y / 3:
			return 1
		return 2 if rim or c.y == d.y - 1 else 3
	if piece.root == Vector3.ZERO: # ribs and a spine
		return 2 if rim and c.y % 2 and c.y > 1 or absf((c.x + 0.5) / d.x - 0.5) < 0.2 and c.z == d.z / 2 else 1
	return 2 if is_core(d, c) else 1

# A block with its cut-off side missing: [points, way it faces, material] for each face.
static func sliced(faces: Array, cuts: Array, layer: int) -> Array:
	for plane: Plane in cuts:
		var kept := []
		var rim := PackedVector3Array()
		for face in faces:
			var points: PackedVector3Array = face[0]
			var now := PackedVector3Array()
			for i in points.size():
				var a := points[i]
				var b := points[(i + 1) % points.size()]
				var high_a := plane.distance_to(a)
				var high_b := plane.distance_to(b)
				if high_a <= 0:
					now.append(a)
				if (high_a <= 0) != (high_b <= 0):
					now.append(a.lerp(b, high_a / (high_a - high_b)))
					rim.append(now[-1])
			if now.size() > 2:
				kept.append([now, face[1], face[2]])
		if rim.size() > 2:
			var mid := Vector3.ZERO
			for p in rim:
				mid += p / rim.size()
			var x := plane.normal.cross(Vector3.UP if absf(plane.normal.y) < 0.9 else Vector3.RIGHT).normalized()
			var y := plane.normal.cross(x)
			var around := Array(rim)
			around.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2((a - mid).dot(y), (a - mid).dot(x)) < atan2((b - mid).dot(y), (b - mid).dot(x)))
			kept.append([PackedVector3Array(around), plane.normal, layer])
		faces = kept
	return faces

# The outside keeps its old material; anything newly exposed is one of the insides: flesh, bone or brain.
static func build(piece: Dictionary, cells: PackedByteArray, insides: Array) -> ArrayMesh:
	var d: Vector3i = piece.dims
	var half: Vector3 = piece.size / Vector3(d) / 2
	var points := [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var normals := [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for z in d.z:
		for y in d.y:
			for x in d.x:
				var c := Vector3i(x, y, z)
				if not cells[index(d, c)]:
					continue
				var mid := center(piece, c)
				var within := inside(piece, c)
				var cuts: Array = piece.cuts.filter(func(p: Plane) -> bool: return p.distance_to(mid) > -half.dot(p.normal.abs()))
				var faces := []
				for side: Vector3i in SIDES:
					var n := c + side
					var outside := n != n.clamp(Vector3i.ZERO, d - Vector3i.ONE)
					var hidden: bool = not outside and cells[index(d, n)]
					if hidden and not cuts:
						continue
					var layer := -1 if hidden else 0 if outside else within
					var out := Vector3(side)
					var u := Vector3(side.abs().z, side.abs().x, side.abs().y) * half
					var v := Vector3(side.abs().y, side.abs().z, side.abs().x) * half
					if side.x + side.y + side.z < 0:
						u = -u
					var m := mid + out * half
					if cuts:
						faces.append([PackedVector3Array([m - u - v, m + u - v, m + u + v, m - u + v]), out, layer])
						continue
					points[layer].append_array([m - u - v, m + u + v, m + u - v, m - u - v, m - u + v, m + u + v])
					for i in 6:
						normals[layer].append(out)
				if not cuts:
					continue
				for face in sliced(faces, cuts, within):
					if face[2] < 0:
						continue
					for i in range(2, face[0].size()):
						var a: Vector3 = face[0][0]
						var b: Vector3 = face[0][i - 1]
						var e: Vector3 = face[0][i]
						points[face[2]].append_array([a, b, e] if (b - a).cross(e - a).dot(face[1]) < 0 else [a, e, b])
						for j in 3:
							normals[face[2]].append(face[1])
	var mesh := ArrayMesh.new()
	for layer in 4:
		if points[layer]:
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = points[layer]
			arrays[Mesh.ARRAY_NORMAL] = normals[layer]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count() - 1, piece.skin if layer == 0 else insides[layer - 1])
	return mesh
