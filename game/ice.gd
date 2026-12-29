extends Node3D
# A patch of ice on the floor (BLACK ICE, the freeze ray's attachment; smith.gd says who slips on the ice). The patch was one flat glowing box, and
# the user missed everything ice has. Now the patch is cracked like ice: plates with five or six corners each, big in the middle and small at the
# rim, every one of another height and tilt, so each reflects a lamp another way. Crystals stand up along the rim, and crumbs of frost lie
# around the patch. The patch freezes outwards ring by ring and melts from the rim. What's inside the ice, cracks, bubbles and milk, is in the shader
# (`frost` in paint.gd). There are SHAPES shapes of ice, made while loading, and each patch is one shape turned another way.

const Paint := preload("res://game/paint.gd")
const SHAPES := 4
const RINGS := [1.0, 1.5, 1.95, 2.4, 2.8] # metres wide the patch is when each ring is there

static var look: ShaderMaterial
static var shapes := [] # of each shape: a mesh for every ring, and the ring's plates: [middle, what the mesh is made of]

var arena: Node3D
var shape := randi() % SHAPES
var wide := 0.05 # how wide the patch is right now, in metres
var rings: Array[MeshInstance3D] = []

static func ink() -> ShaderMaterial:
	if not look:
		look = Paint.new()
		look.sets({frost = 1.0})
	return look

func _init(from: Node3D) -> void:
	arena = from
	make()

func grow(to: float) -> void:
	wide = to
	for k in RINGS.size():
		var there := clampf((wide - (RINGS[k - 1] if k else 0.0)) / 0.3, 0.0, 1.0)
		if there > 0 and rings.size() <= k:
			rings.append(ring(k))
		if rings.size() > k:
			rings[k].visible = there > 0
			var jerk := there * (1 + 0.5 * sin(there * PI)) # the ring comes up out of the floor with a jerk
			rings[k].scale = Vector3(lerpf(0.86, 1.0, there), maxf(jerk, 0.01), lerpf(0.86, 1.0, there))

func ring(k: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.material_override = ink()
	add_child(m)
	var of: Dictionary = shapes[shape][k]
	var fits := func(plate: Array) -> bool: # not over the edge, and not into a wall or a crate
		var there := global_transform * (plate[0] as Vector3)
		return arena.is_roof(there) and arena.map.get(arena.cell_of(there), ".") not in ["#", "c"]
	var all: Array = of.plates.filter(fits)
	m.mesh = of.mesh if all.size() == of.plates.size() else mesh_of(all)
	return m

# --- What the patches are made of ---

static func make() -> void:
	if shapes:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for n in SHAPES:
		shapes.append(cracked(rng))

static func mesh_of(plates: Array) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var says := PackedVector2Array()
	for p: Array in plates:
		points.append_array(p[1])
		normals.append_array(p[2])
		says.append_array(p[3])
	for i in range(0, points.size(), 3): # clockwise as the player sees the triangles from outside, or the triangles would be drawn from behind
		if (points[i + 2] - points[i]).cross(points[i + 1] - points[i]).dot(normals[i]) < 0:
			var other := points[i + 1]
			points[i + 1] = points[i + 2]
			points[i + 2] = other
			var said := says[i + 1]
			says[i + 1] = says[i + 2]
			says[i + 2] = said
	var mesh := ArrayMesh.new()
	if points:
		var all := []
		all.resize(Mesh.ARRAY_MAX)
		all[Mesh.ARRAY_VERTEX] = points
		all[Mesh.ARRAY_NORMAL] = normals
		all[Mesh.ARRAY_TEX_UV] = says
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return mesh

# A field that has cracked: everything nearer to one point than to any other is one plate.
static func cracked(rng: RandomNumberGenerator) -> Array:
	var lobes := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
	var rim := func(way: float) -> float: # the rim never ends in a circle
		return 1.4 * (0.8 + 0.13 * sin(way * 2 + lobes[0]) + 0.1 * sin(way * 3 + lobes[1]) + 0.07 * sin(way * 7 + lobes[2]))
	var seeds: Array[Vector2] = []
	for k in 400: # further apart in the middle
		var at := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 1.4
		var room: float = lerpf(0.36, 0.14, at.length() / 1.4) * [0.45, 0.7, 1.0, 1.5][rng.randi() % 4] if k > 12 else 0.4 # a few big plates first, and splinters between the big plates
		if at.length() < rim.call(at.angle()) and seeds.all(func(o: Vector2) -> bool: return o.distance_to(at) > room):
			seeds.append(at)
	var inside := seeds.size()
	for k in 40: # and some outside, so that the last plates end somewhere
		var way := (k + rng.randf_range(-0.4, 0.4)) / 40.0 * TAU
		seeds.append(Vector2.from_angle(way) * (rim.call(way) + rng.randf_range(0.05, 0.2)))
	var rings_of := []
	for k in RINGS.size():
		rings_of.append([])
	var put := func(at: Vector2, plate: Array) -> void:
		var k := 0
		while k < RINGS.size() - 1 and at.length() * 2 > RINGS[k]:
			k += 1
		rings_of[k].append(plate)
	for i in inside:
		var at := seeds[i]
		var shape := PackedVector2Array([at + Vector2(-0.4, -0.4), at + Vector2(0.4, -0.4), at + Vector2(0.4, 0.4), at + Vector2(-0.4, 0.4)])
		for j in seeds.size():
			if j != i and seeds[j].distance_to(at) < 0.85:
				shape = cut(shape, (at + seeds[j]) / 2, (at - seeds[j]).normalized())
		if shape.size() > 2:
			var out := at.length() / 1.4
			put.call(at, plate(shape, at, rng.randf_range(0.012, 0.05) * lerpf(1.2, 0.6, out), Vector2(rng.randfn(0, 0.045), rng.randfn(0, 0.045)), rng.randf()))
	for k in 26: # crystals: the crystals grow where the patch ends and in some cracks, and lean outwards
		var way := rng.randf() * TAU
		var at: Vector2 = Vector2.from_angle(way) * rim.call(way) * (rng.randf_range(0.82, 1.03) if k % 4 else rng.randf_range(0.1, 0.75))
		for more in rng.randi_range(1, 3):
			put.call(at, crystal(at + Vector2(rng.randfn(0, 0.03), rng.randfn(0, 0.03)), rng.randf_range(0.04, 0.19) / (1 + more * 0.4), way + rng.randfn(0, 0.6), rng))
	for k in 46: # frost that crept on over the floor
		var way := rng.randf() * TAU
		var at: Vector2 = Vector2.from_angle(way) * rim.call(way) * rng.randf_range(0.97, 1.22)
		var turn := rng.randf() * TAU
		var size := rng.randf_range(0.012, 0.045)
		var shape := PackedVector2Array()
		for c in 4:
			shape.append(at + Vector2.from_angle(turn + c * TAU / 4 + rng.randf_range(-0.3, 0.3)) * size)
		put.call(at, plate(shape, at, 0.006, Vector2.ZERO, 1.0 + rng.randf()))
	return rings_of.map(func(plates: Array) -> Dictionary: return {plates = plates, mesh = mesh_of(plates)})

# What's left of the plate on the side of the line that `keeps` points to.
static func cut(shape: PackedVector2Array, on: Vector2, keeps: Vector2) -> PackedVector2Array:
	var left := PackedVector2Array()
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var far_a := (a - on).dot(keeps)
		var far_b := (b - on).dot(keeps)
		if far_a >= 0:
			left.append(a)
		if far_a * far_b < 0:
			left.append(a.lerp(b, far_a / (far_a - far_b)))
	return left

# One plate: [middle, corners, normals, what each corner says: which plate the corner is on (over 1: only frost), and metres to the plate's edge].
static func plate(shape: PackedVector2Array, at: Vector2, high: float, tilt: Vector2, id: float) -> Array:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var says := PackedVector2Array()
	var top := func(p: Vector2) -> Vector3: return Vector3(p.x, maxf(high + (p - at).dot(tilt), 0.004), p.y)
	var mid := Vector2.ZERO
	for p in shape:
		mid += p / shape.size()
	for i in shape.size():
		var a := mid + (shape[i] - mid) * 0.985 # a crack between the plates
		var b := mid + (shape[(i + 1) % shape.size()] - mid) * 0.985
		if a.distance_to(b) < 0.002:
			continue
		var out := (b - a).normalized().orthogonal()
		if out.dot(a - mid) < 0: # round the other way
			var c := a
			a = b
			b = c
			out = -out
		var up := Vector3(-tilt.x, 1, -tilt.y).normalized()
		points.append_array([top.call(mid), top.call(a), top.call(b)])
		var clear := 0.014 * float(hash(Vector2i(a * 1000)) % 3 == 0) # not every edge has turned white
		says.append_array([Vector2(id, absf((a - mid).dot(out)) + clear), Vector2(id, clear), Vector2(id, clear)])
		normals.append_array([up, up, up])
		var side := Vector3(out.x, 0.35, out.y).normalized()
		var low_a := Vector3(a.x, 0, a.y) + Vector3(out.x, 0, out.y) * 0.004
		var low_b := Vector3(b.x, 0, b.y) + Vector3(out.x, 0, out.y) * 0.004
		points.append_array([top.call(a), low_a, low_b, top.call(a), low_b, top.call(b)])
		for k in 6:
			normals.append(side)
			says.append(Vector2(id, 0.004))
	return [Vector3(at.x, 0, at.y), points, normals, says]

static func crystal(at: Vector2, high: float, way: float, rng: RandomNumberGenerator) -> Array:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var says := PackedVector2Array()
	var thick := high * rng.randf_range(0.14, 0.26) + 0.006
	var turn := rng.randf() * TAU
	var lean := Vector2.from_angle(way) * high * rng.randf_range(0.1, 0.8)
	var tip := Vector3(at.x + lean.x, high, at.y + lean.y)
	var id := rng.randf() * 0.99
	for i in 4:
		var a := at + Vector2.from_angle(turn + i * TAU / 4) * thick
		var b := at + Vector2.from_angle(turn + (i + 1) * TAU / 4) * thick
		var low_a := Vector3(a.x, 0, a.y)
		var low_b := Vector3(b.x, 0, b.y)
		var mid_a := low_a.lerp(tip, 0.62) + Vector3(a.x - at.x, 0, a.y - at.y) * 0.4 # as thick nearly up to the crystal's point
		var mid_b := low_b.lerp(tip, 0.62) + Vector3(b.x - at.x, 0, b.y - at.y) * 0.4
		points.append_array([mid_a, low_a, low_b, mid_a, low_b, mid_b, tip, mid_a, mid_b])
		var out := ((a + b) / 2 - at).normalized()
		for k in 9:
			normals.append(Vector3(out.x, 0.25 if k < 6 else 0.8, out.y).normalized())
			says.append(Vector2(id, [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.01, 0.01][k] + 0.006))
	return [Vector3(at.x, 0, at.y), points, normals, says]
