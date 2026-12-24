extends Node3D
# The parasite's mouth up close, for when it's on your face: hooked fangs that open and snap shut, two rings of teeth
# grinding against each other inside them, a throat that swallows, a tongue that comes for you, and strings of spit.
# It faces -z. leech.gd says when it bites.

const Arena := preload("res://game/arena.gd")
const WIDE := Vector2(0.125, 0.105) # from the middle to the lips
const FANGS := 9
const DEEP := 0.17

static var meshes := {}

var fangs: Array[Node3D] = []
var rings: Array[Node3D] = []
var throat := MeshInstance3D.new()
var lips := MeshInstance3D.new()
var tongue := Node3D.new()
var strings: Array[MeshInstance3D] = []
var lamp := OmniLight3D.new()

func _ready() -> void:
	if meshes.is_empty():
		make_meshes()
	lips.mesh = meshes.lips
	throat.mesh = meshes.throat
	add_child(lips)
	add_child(throat)
	add_child(Arena.mesh_box(Vector3(0.2, 0.18, 0.01), Arena.matte(Color("050001")), Vector3(0, 0, DEEP * 0.9))) # nothing to see at the end
	for i in FANGS:
		var a := i * TAU / FANGS + 0.2
		var root := Node3D.new()
		root.position = Vector3(cos(a) * WIDE.x * 0.98, sin(a) * WIDE.y * 0.98, -0.02)
		root.rotation.z = a
		var fang := Node3D.new() # turns about the lip
		root.add_child(fang)
		var m := MeshInstance3D.new()
		m.mesh = meshes["fang%d" % (i % 3)]
		fang.add_child(m)
		add_child(root)
		fangs.append(fang)
	for k in 2:
		var ring := MeshInstance3D.new()
		ring.mesh = meshes["ring%d" % k]
		ring.position.z = 0.025 + k * 0.04
		add_child(ring)
		rings.append(ring)
	for k in 5: # a chain of joints, so it can bend
		var joint := MeshInstance3D.new()
		joint.mesh = meshes["tongue" if k < 4 else "barb"]
		tongue.add_child(joint)
	add_child(tongue)
	var spit := StandardMaterial3D.new()
	spit.albedo_color = Color(0.9, 0.75, 0.7, 0.34)
	spit.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for k in 6:
		var s := Arena.mesh_box(Vector3(0.003, 0.003, 1), spit)
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(s)
		strings.append(s)

# bite: 1 just after a bite, falling to 0 at the next. t: seconds, for everything that never stops. pulled: how far you've got it off.
func chew(bite: float, t: float, pulled: float) -> void:
	# It opens slowly, holds, and snaps shut faster than you can see.
	var open := smoothstep(0.92, 0.42, bite) * (1 - smoothstep(0.1, 0.03, bite))
	open = clampf(open + pulled * 0.35, 0, 1)
	var gnaw := sin(t * 27) * 0.09 * (1 - open)
	for i in fangs.size():
		var late := sin(i * 2.7) * 0.12
		fangs[i].rotation.y = lerpf(0.75 + gnaw * (1 if i % 2 else -1), -0.6 + late, open) + randfn(0, 0.02 + pulled * 0.06)
		fangs[i].position.z = -0.012 * (1 - open)
	lips.scale = Vector3(1 + open * 0.16, 1 + open * 0.2, 1 + (1 - open) * 0.35 + sin(t * 9) * 0.06)
	rings[0].rotation.z = sin(t * 5.2) * 0.55 + t * 0.5
	rings[1].rotation.z = -sin(t * 6.3) * 0.6 - t * 0.8
	rings[0].scale = Vector3.ONE * (0.92 + open * 0.16)
	rings[1].scale = Vector3.ONE * (1.05 - open * 0.12 + sin(t * 14) * 0.03)
	var gulp := pow(maxf(sin(bite * TAU * 1.5), 0), 2)
	throat.scale = Vector3(lips.scale.x * (1.06 - gulp * 0.12), lips.scale.y * (1.06 - gulp * 0.12), 1 + gulp * 0.2)
	# Out through the open teeth, tasting about, and back before they close.
	var out := open * (0.55 + 0.45 * sin(t * 11)) * (1 - pulled * 0.6)
	var at := Vector3(0, 0, 0.09)
	var way := Vector3(sin(t * 6.1) * 0.35, cos(t * 7.3) * 0.3, -1).normalized()
	for k in tongue.get_child_count():
		var joint: Node3D = tongue.get_child(k)
		joint.position = at
		joint.basis = Basis.looking_at(way, Vector3.UP).scaled(Vector3(1 - k * 0.13, 1 - k * 0.13, 0.35 + out * 0.95))
		at += way * 0.045 * (0.35 + out * 0.95)
		way = (way + Vector3(sin(t * 9 + k), cos(t * 8 + k * 1.3), 0) * 0.16).normalized()
	for k in strings.size(): # between a fang and the lip across, and they sag
		var a: Vector3 = to_local(fangs[k].get_child(0).to_global(Vector3(-0.02, 0, -0.06)))
		var b := Vector3(cos(k * 2.4 + 1), sin(k * 2.4 + 1), 0) * Vector3(WIDE.x, WIDE.y, 0) * 0.8 + Vector3(0, -0.01, -0.02 - 0.03 * sin(t * 3 + k))
		var long := maxf(a.distance_to(b), 0.01)
		strings[k].transform = Transform3D(Basis.looking_at((b - a) / long, Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT) * Basis.from_scale(Vector3(0.7 - open * 0.4, 0.7 - open * 0.4, long)), (a + b) / 2)

# --- Shapes ---

static func make_meshes() -> void:
	for k in 3:
		meshes["fang%d" % k] = tooth([0.115, 0.092, 0.128][k], [0.0155, 0.014, 0.0165][k], [0.05, 0.034, 0.06][k])
	for k in 2:
		var many: int = [13, 9][k]
		var wide: Vector2 = WIDE * [0.74, 0.46][k]
		var tools := SurfaceTool.new()
		tools.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11 + k
		for i in many:
			var a := (i + rng.randf_range(-0.16, 0.16)) * TAU / many
			var one := tooth([0.05, 0.036][k] * rng.randf_range(0.8, 1.2), [0.0085, 0.0065][k], [0.026, 0.02][k])
			tools.append_from(one, 0, Transform3D(Basis(Vector3.BACK, a) * Basis(Vector3.UP, -0.55 + rng.randf_range(-0.15, 0.15)), Vector3(cos(a) * wide.x, sin(a) * wide.y, 0)))
		meshes["ring%d" % k] = tools.commit()
		meshes["ring%d" % k].surface_set_material(0, bone())
	# The lips: thick, folded, darker outside and raw inside.
	meshes.lips = tube(func(u: float, v: float) -> Array:
		var a := u * TAU
		var fold := 1 + 0.13 * sin(a * 9 + 0.6) + 0.06 * sin(a * 23)
		var thick := 0.036 * fold
		var b := v * TAU
		var from := Vector2(WIDE.x + 0.014, WIDE.y + 0.014) + Vector2.ONE * cos(b) * thick
		var raw := smoothstep(0.3, -0.9, cos(b))
		return [Vector3(cos(a) * from.x, sin(a) * from.y, 0.012 - sin(b) * thick * 1.15), Color("35101a").lerp(Color("a82a36"), raw).lightened(0.12 * maxf(sin(a * 9), 0))], 90, 12)
	# And the throat: ridges going down into the dark.
	meshes.throat = tube(func(u: float, v: float) -> Array:
		var a := u * TAU
		var narrow := (lerpf(1.0, 0.3, pow(v, 0.8)) + 0.4 * (1 - smoothstep(0.0, 0.1, v))) * (1 + 0.1 * sin(v * 34) + 0.04 * sin(a * 7 + v * 5))
		return [Vector3(cos(a) * WIDE.x * narrow, sin(a) * WIDE.y * narrow, v * DEEP), Color("8e1f2a").lerp(Color("0a0102"), smoothstep(0.15, 0.95, v)).lightened(0.1 * maxf(sin(v * 34), 0) * (1 - v))], 44, 26, true)
	meshes.tongue = tube(func(u: float, v: float) -> Array:
		var a := u * TAU
		var thick := 0.017 * (1 + 0.12 * sin(v * PI))
		return [Vector3(cos(a) * thick, sin(a) * thick * 0.75, -v * 0.05), Color("7a1622").lerp(Color("c44a52"), maxf(sin(a), 0) * 0.7)], 14, 6)
	var barb := SurfaceTool.new()
	barb.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5: # a claw of five hooks at its tip
		var a := i * TAU / 5
		barb.append_from(tooth(0.034, 0.0055, 0.014), 0, Transform3D(Basis(Vector3.BACK, a) * Basis(Vector3.UP, 0.5), Vector3(cos(a), sin(a), 0) * 0.009))
	meshes.barb = barb.commit()
	meshes.barb.surface_set_material(0, bone())

static var hard: StandardMaterial3D
static func bone() -> StandardMaterial3D:
	if not hard:
		hard = Arena.plain()
		hard.roughness = 0.18
		hard.metallic_specular = 0.75
	return hard

static var soft: StandardMaterial3D
static func wet() -> StandardMaterial3D:
	if not soft:
		soft = Arena.plain()
		soft.roughness = 0.12
		soft.metallic_specular = 0.9
	return soft

# Hooked: thick and stained at the root, thin and pale at the tip. It grows towards -z and bends towards -x.
static func tooth(long: float, thick: float, bend: float) -> ArrayMesh:
	var m := tube(func(u: float, v: float) -> Array:
		var a := u * TAU
		var r := thick * pow(1 - v, 0.75) + 0.0004
		return [Vector3(cos(a) * r * 1.25 - bend * v * v, sin(a) * r, -long * v), Color("4a1a14").lerp(Color("b79b62"), smoothstep(0.02, 0.22, v)).lerp(Color("f2ead2"), smoothstep(0.35, 0.95, v)) * (0.9 + 0.1 * sin(a * 3))], 9, 9)
	m.surface_set_material(0, bone())
	return m

# A skin around something: "at" gives the place and the colour for how far round (0-1) and how far along (0-1).
static func tube(at: Callable, around: int, along: int, inside := false) -> ArrayMesh:
	var tools := SurfaceTool.new()
	tools.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in along + 1:
		for i in around + 1:
			var p: Array = at.call(fmod(float(i) / around, 1.0), float(j) / along)
			tools.set_color(p[1])
			tools.set_smooth_group(0)
			tools.add_vertex(p[0])
	for j in along:
		for i in around:
			var a := j * (around + 1) + i
			var b := a + around + 1
			for k: int in ([a, b, a + 1, a + 1, b, b + 1] if inside else [a, a + 1, b, a + 1, b + 1, b]):
				tools.add_index(k)
	tools.generate_normals()
	var m := tools.commit()
	m.surface_set_material(0, wet())
	return m
