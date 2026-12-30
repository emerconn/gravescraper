extends Node3D
# Everything is built out of boxes. The meshes and materials that everybody shares, and many boxes drawn as one thing.
# arena.gd is this file with a game around the boxes (`extends`), so the whole game writes Arena.mesh_box, Arena.glow, Arena.batch.

const Paint := preload("res://game/paint.gd")
const Laid := Paint.Laid
const CHAR := Color("2a2220") # what's left of the colours of a body burnt black

# Physics layers
const WORLD := 1
const PLAYER := 2
const ENEMY := 4
const BODY := 16 # ragdoll torsos, so torsos bump into each other
const DEAD := 32 # bodies and loose parts: shots tear bodies and parts up and go on
const ROOF := 64 # ceilings (shell.gd). Only what moves or shoots meets ceilings: looking up at the sky doesn't
const GRATE := 128 # walkways (rig.gd): the player stands on walkways, and sees and shoots through walkways
const SOLID := WORLD | GRATE # whatever can be stood on
const FENCE := 8 # invisible: keeps everyone on the tower but lets shots out
const RAILS := 256 # the railings of walkways, as high as the railings look. The fences there are taller, and only stop bodies that walk
const AIR := SOLID | RAILS # what's in the way of everything that flies

# Making materials and meshes anew for every zombie and shot caused stutters. Don't change a shared material or mesh: duplicate() the material or mesh first.
static var boxes := {}
static var mattes := {}
static var glows := {}
static var shared := {} # what batch() draws with
static var inks := {} # material: which of the shared materials, and in what colour
static var coat := painted() # for anything made of painted blocks
static var cloth := sewn() # and for sleeves: nothing chips off sleeves
static var flesh: Paint = Paint.body() # for anybody
static var burnt: Paint = charred()

# A surface of this colour. The colour decides the material.
static func matte(color: Color) -> Paint:
	if color not in mattes:
		mattes[color] = Paint.thing(Paint.guess(color, 0.0), color)
	return mattes[color]

static func glow(color: Color, energy := 2.0) -> Paint:
	var key := [color, energy]
	if key not in glows:
		var m := plain()
		m.albedo_color = color
		m.emission = color
		m.emission_energy_multiplier = energy
		glows[key] = m
	return glows[key]

# A surface with nothing but a colour, like all that glows.
static func plain() -> Paint:
	return Paint.new()

# A part of only skin, only bone or only wet flesh: the colour says which (tint.gd).
static var bodily := {}
static func made_of(color: Color) -> Paint:
	if color not in bodily:
		var m: Paint = Paint.body()
		m.albedo_color = Color(color, 1)
		m.set_shader_parameter("like", color.a)
		bodily[color] = m
	return bodily[color]

# Parts painted block by block: the colours are in the mesh.
static func painted() -> Paint:
	return Paint.thing("worn", Color.WHITE, 0.0, 0.85, {blocks = 77.0, edge = 0.0, stands = 0.0})

static func sewn() -> Paint:
	var m := plain()
	m.roughness = 0.85
	return m

static func charred() -> Paint:
	var m: Paint = Paint.body()
	m.albedo_color = CHAR
	return m

static func box_mesh(size: Vector3) -> BoxMesh:
	if size not in boxes:
		boxes[size] = BoxMesh.new()
		boxes[size].size = size
	return boxes[size]

static func mesh_box(size: Vector3, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = box_mesh(size)
	m.material_override = mat
	m.position = at
	if is_glowing(mat):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

static func is_glowing(mat: Material) -> bool: # and throws no shadow, or a lamp would stand in the lamp's own light
	return mat is Paint and mat.emission_energy_multiplier > 1.0 and mat.emission != Color.BLACK

# For what turns or floats all the time, and whose shadow nobody would miss: in each frame in which something moves, every lamp in reach draws all shadows anew (#58).
static func shadeless(root: Node) -> void:
	for m: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Something solid. No material makes the box invisible.
static func box(root: Node3D, at: Vector3, size: Vector3, mat: Material, layer := WORLD) -> void:
	var body: StaticBody3D = root.get_node_or_null("solid%d" % layer) # one body for the whole floor, or moving the floor takes long
	if not body:
		body = StaticBody3D.new()
		body.name = "solid%d" % layer
		body.collision_layer = layer
		root.add_child(body)
	body.add_child(box_shape(size, at))
	if mat:
		root.add_child(mesh_box(size, mat, at))

# Something solid that isn't a plain box, so that blood and shots go where the player sees something, and not to the front of an invisible box (issue 60).
# all: [where, size, and how the box is turned around y]
static func hard(on: Node3D, all: Array) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = WORLD
	for b: Array in all:
		var shape := box_shape(b[1], b[0])
		if b.size() > 2:
			shape.rotation.y = b[2]
		body.add_child(shape)
	on.add_child(body)
	return body

# Every box under a node, as [where, size, material].
static func gather(root: Node3D, into: Array) -> void:
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var at := m.transform
		var up: Node = m
		while up != root:
			up = up.get_parent()
			at = up.transform * at
		into.append([at, m.mesh.size, m.material_override])

# Draws lots of boxes as copies of one box, each with the box's own colour. Separate meshes, or one mesh for each material, take far longer.
# Adds to each box where the box went: the copies, and which copy the box is.
static func batch(root: Node3D, all: Array) -> void:
	var kinds := by_ink(all)
	for mat: Material in kinds:
		var copies := box_copies(kinds[mat].size())
		var size := AABB()
		for i in copies.instance_count:
			var b: Array = kinds[mat][i]
			put_box(copies, i, b)
			var box := b[0] * AABB(-b[1] / 2, b[1]) as AABB
			size = size.merge(box) if i else box
		var one := drawn(copies, mat)
		one.set_meta("size", size) # for the code that measures the thing (extent in guns.gd): without a display there is no other way to know
		one.set_meta("boxes", kinds[mat]) # and for the tests, which look for anything that hangs in the air
		root.add_child(one)

static func by_ink(all: Array) -> Dictionary:
	var kinds := {}
	for b: Array in all:
		if b[2] not in inks:
			inks[b[2]] = ink(b[2])
		var use: Array = inks[b[2]]
		if use[0] not in kinds:
			kinds[use[0]] = []
		kinds[use[0]].append(b)
	return kinds

static func box_copies(many: int) -> MultiMesh:
	return many_of(box_mesh(Vector3.ONE), many, "colors")

static func put_box(copies: MultiMesh, i: int, b: Array) -> void:
	copies.set_instance_transform(i, b[0].scaled_local(b[1] + Vector3.ONE * 2 * hair(b, i)))
	copies.set_instance_color(i, inks[b[2]][1])
	b.append_array([copies, i])

# How much further out than meant each side of a box is drawn. Where two faces lie in exactly the same place, the graphics chip shows now one face and now the other, and
# pipes, trims and door frames flickered whenever the view moved (#56). So a small box is drawn further out than a big box, and the trim always wins over the wall.
# Boxes of the same size take turns, and the same box in the next cell has another turn. A hair is 0.1 to 1.5 mm, and nobody sees that much.
static func hair(b: Array, i: int) -> float:
	var size: Vector3 = b[1]
	var cell := Vector3i((b[0].origin / 2).floor())
	var turn := (cell.x & 1) + 2 * (cell.z & 1) + 4 * (i & 3)
	var out := 0.00005 * (10 - log(size.x * size.y * size.z + 1e-9) / log(2)) + 0.00004 * turn
	var most := minf(size.x, minf(size.y, size.z)) * 0.1 # a thin box grows less, but never by the same as the next thin box: teeth and mouth of the painted zombie flickered
	return out if out < most else most + (out - most) * 0.3

static func drawn(copies: MultiMesh, mat: Material) -> MultiMeshInstance3D:
	var instances := MultiMeshInstance3D.new()
	instances.multimesh = copies
	instances.material_override = mat
	if is_glowing(mat):
		instances.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instances

# A shared material that takes the colour from each copy, and the colour that makes the shared material look like the given material.
static func ink(mat: Material) -> Array:
	if not mat is Paint or not mat.kind or mat.emission != Color.BLACK or mat.how.has("wet"): # materials like that can't share, and no floor does
		return [mat, Color.WHITE]
	var key: Array = mat.alike()
	if key not in shared:
		shared[key] = mat.duplicate()
		shared[key].albedo_color = Color.WHITE
		shared[key].metallic = key[1]
		shared[key].roughness = 0.95 - key[1] * 0.78
	return [shared[key], mat.albedo_color] # the colour as on the screen: the shader turns the colour into light

# Turns everything under a node into one mesh, because each separate thing takes time to draw.
static var unit_box := []
static var sides := [] # of that box, in pairs, eight points each: [which way the side faces, which way x and y go on the side, where on the side each point is, and which of the two sides]
static func merge(root: Node3D) -> MeshInstance3D:
	var all := {} # material: [points, which way the points face, texture coordinates, colours if any, and the order]
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var at := Transform3D.IDENTITY
		var up: Node = m
		while up != root:
			at = up.transform * at
			up = up.get_parent()
		if m.material_override not in all:
			all[m.material_override] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array(), PackedVector2Array(), PackedFloat32Array()]
		var to: Array = all[m.material_override]
		if not unit_box:
			unit_box = BoxMesh.new().surface_get_arrays(0)
			for k in 3:
				var n: Vector3 = unit_box[Mesh.ARRAY_NORMAL][k * 8].abs()
				var axes: Array = [0, 2, 1.0] if n.y > 0.5 else [2, 1, -1.0] if n.x > 0.5 else [0, 1, -1.0]
				var on := PackedVector2Array()
				var which := []
				for i in range(k * 8, k * 8 + 8):
					var v: Vector3 = unit_box[Mesh.ARRAY_VERTEX][i]
					on.append(Vector2(v[axes[0]], v[axes[1]] * axes[2]))
					which.append(signf(unit_box[Mesh.ARRAY_NORMAL][i].dot(n)) * (1.0 if n.x > 0.5 else -1.0))
				sides.append([axes, on, which])
		var from: Array = unit_box if m.mesh is BoxMesh else m.mesh.surface_get_arrays(0) # a mesh comes back from the graphics chip, which takes long
		var first: int = to[0].size()
		var many: int = from[Mesh.ARRAY_VERTEX].size()
		to[0].append_array((at if m.mesh is not BoxMesh else at.scaled_local(m.mesh.size)) * from[Mesh.ARRAY_VERTEX])
		var turn := Transform3D(at.basis.inverse().transposed(), Vector3.ZERO)
		var faces: PackedVector3Array = turn * from[Mesh.ARRAY_NORMAL]
		if not at.basis.get_scale().is_equal_approx(Vector3.ONE):
			for i in many:
				faces[i] = faces[i].normalized()
		to[1].append_array(faces)
		if m.material_override is Paint: # each box says where on the box a point is, or nobody would know any more where the box's edges are
			to[5].resize(first)
			to[6].resize(first * 4)
			if m.mesh is BoxMesh:
				var size: Vector3 = m.mesh.size * at.basis.get_scale()
				for side: Array in sides:
					var across := Vector2(size[side[0][0]], size[side[0][1]])
					to[2].append_array(Transform2D(0, across, 0, Vector2.ZERO) * side[1])
					var way := at.basis[side[0][0]].normalized()
					for w: float in side[2]:
						to[5].append(across / 2)
						to[6].append_array([way.x, way.y, way.z, w])
			else:
				var forged: bool = m.material_override.how.has("forged") # on forged parts the texture coordinates say how the part shines
				for i in many:
					to[2].append(from[Mesh.ARRAY_TEX_UV][i] if forged else Vector2.ZERO)
					to[5].append(-Vector2.ONE)
					to[6].append_array([1.0, 0.0, 0.0, 1.0])
		elif from[Mesh.ARRAY_TEX_UV] != null:
			to[2].resize(first)
			to[2].append_array(from[Mesh.ARRAY_TEX_UV])
		if from[Mesh.ARRAY_COLOR] != null:
			while to[3].size() < first:
				to[3].append(Color.WHITE)
			to[3].append_array(from[Mesh.ARRAY_COLOR])
		var order: Variant = from[Mesh.ARRAY_INDEX]
		for i in many if order == null else order.size():
			to[4].append(first + (i if order == null else order[i]))
	for child in root.get_children():
		child.free()
	var whole := MeshInstance3D.new()
	whole.mesh = ArrayMesh.new()
	for mat: Material in all:
		var made := []
		made.resize(Mesh.ARRAY_MAX)
		var many: int = all[mat][0].size()
		for k: Array in [[Mesh.ARRAY_VERTEX, 0], [Mesh.ARRAY_NORMAL, 1], [Mesh.ARRAY_TEX_UV, 2], [Mesh.ARRAY_COLOR, 3]]:
			if all[mat][k[1]]:
				while all[mat][k[1]].size() < many: # no such values in the last meshes
					all[mat][k[1]].append(Color.WHITE if k[1] == 3 else Vector2.ZERO)
				made[k[0]] = all[mat][k[1]]
		if mat is Paint:
			made[Mesh.ARRAY_TEX_UV2] = all[mat][5]
			made[Mesh.ARRAY_TANGENT] = all[mat][6]
		made[Mesh.ARRAY_INDEX] = all[mat][4]
		whole.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
		whole.mesh.surface_set_material(whole.mesh.get_surface_count() - 1, mat)
	root.add_child(whole)
	return whole

# Many copies of one mesh. each: what differs from copy to copy, "colors", "custom" or both. shown: how many are drawn at first, -1 for all.
static func many_of(mesh: Mesh, many: int, each := "", shown := -1) -> MultiMesh:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.use_colors = each.begins_with("colors")
	all.use_custom_data = each.ends_with("custom")
	all.mesh = mesh
	all.instance_count = many
	all.visible_instance_count = shown
	return all

static func lamp_of(color: Color, reach: float, bright := 1.0, at := Vector3.ZERO) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.omni_range = reach
	lamp.light_energy = bright
	lamp.position = at
	return lamp

# A solid box for a body.
static func box_shape(size: Vector3, at := Vector3.ZERO) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = at
	return shape

static func shown(mesh: Mesh, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	return m

# Dice that always fall the same way.
static func seeded(by: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = by
	return rng

# Away with a node that may be gone already.
static func rid(thing: Variant) -> void:
	if is_instance_valid(thing):
		thing.queue_free()

static func rid_all(things: Array) -> void:
	things.map(rid)
	things.clear()

# A material with one of the game's own shaders. The same text is always the same shader, so the engine prepares each text once.
static var shaders := {}
static func shaded(code: String, values := {}) -> ShaderMaterial:
	if code not in shaders:
		shaders[code] = Shader.new()
		shaders[code].code = code # before a material gets the shader, or a canvas stays white and fog is fifty times too thick
	var m := ShaderMaterial.new()
	m.shader = shaders[code]
	for key: String in values:
		m.set_shader_parameter(key, values[key])
	return m
