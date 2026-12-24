extends RefCounted
# Body parts that can be shot to pieces. A part is a plain box until it's first hit, then a grid of small
# blocks: hits remove blocks, and blocks no longer joined to the body fall off.
#
# A piece is a dictionary: mesh (the MeshInstance3D), size, root (where it joins the body, in the mesh's space),
# and once damaged: dims, cells (1 for each block still there), left (share remaining), box (bounds of what's left).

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

# Removes the blocks around a point. Returns how many.
static func carve(piece: Dictionary, at: Vector3, radius: float) -> int:
	split(piece)
	var low := cell_at(piece, at - Vector3.ONE * radius)
	var high := cell_at(piece, at + Vector3.ONE * radius)
	var hit := cell_at(piece, at)
	var gone := 0
	for z in range(low.z, high.z + 1):
		for y in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				var c := Vector3i(x, y, z)
				var i := index(piece.dims, c)
				# Rough edges
				if piece.cells[i] and (c == hit or center(piece, c).distance_to(at) < radius * randf_range(0.75, 1.1)):
					piece.cells[i] = 0
					gone += 1
	for extra in piece.mesh.get_children(): # eyes, mouth
		if extra is MeshInstance3D and extra.position.distance_to(at) < radius + 0.04:
			extra.hide()
	return gone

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
	var count := 0
	var low := d
	var high := Vector3i.ZERO
	while queue:
		var c: Vector3i = queue.pop_back()
		count += 1
		low = low.min(c)
		high = high.max(c)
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
	piece.left = float(count) / kept.size()
	if count:
		var half: Vector3 = piece.size / Vector3(d) / 2
		piece.box = AABB(center(piece, low) - half, center(piece, high) - center(piece, low) + half * 2)
	return fell

# Down the middle of a part, where the bone is.
static func is_core(d: Vector3i, c: Vector3i) -> bool:
	var long := d.max_axis_index()
	for axis in 3:
		if (axis != long or d[axis] < 7) and absf((c[axis] + 0.5) / d[axis] - 0.5) > 0.2:
			return false
	return true

# The outside keeps its old material; anything newly exposed is flesh or bone.
static func build(piece: Dictionary, cells: PackedByteArray, flesh: Material, bone: Material) -> ArrayMesh:
	var d: Vector3i = piece.dims
	var half: Vector3 = piece.size / Vector3(d) / 2
	var points := [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var normals := [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for z in d.z:
		for y in d.y:
			for x in d.x:
				var c := Vector3i(x, y, z)
				if not cells[index(d, c)]:
					continue
				var mid := center(piece, c)
				for side: Vector3i in SIDES:
					var n := c + side
					var outside := n != n.clamp(Vector3i.ZERO, d - Vector3i.ONE)
					if not outside and cells[index(d, n)]:
						continue
					var layer := 0 if outside else 2 if is_core(d, c) else 1
					var out := Vector3(side)
					var u := Vector3(side.abs().z, side.abs().x, side.abs().y) * half
					var v := Vector3(side.abs().y, side.abs().z, side.abs().x) * half
					if side.x + side.y + side.z < 0:
						u = -u
					var m := mid + out * half
					points[layer].append_array([m - u - v, m + u + v, m + u - v, m - u - v, m - u + v, m + u + v])
					for i in 6:
						normals[layer].append(out)
	var mesh := ArrayMesh.new()
	for layer in 3:
		if points[layer]:
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = points[layer]
			arrays[Mesh.ARRAY_NORMAL] = normals[layer]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count() - 1, [piece.skin, flesh, bone][layer])
	return mesh
