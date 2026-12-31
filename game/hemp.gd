extends MultiMeshInstance3D
# A rope that bends: three strands of hard little blocks, twisted round each other. Each copy of the mesh is one piece of the rope, LONG metres, and the shader bends
# the piece along a curve. For that a copy's transform holds no turn and no size, but how far the piece goes, which way the rope runs at both ends, and where the piece
# begins. Two pieces that meet run the same way there, so nobody sees a joint, and a script only moves some forty points. The helicopter's rope is made of that (arrival.gd).

const Arena := preload("res://game/arena.gd")
const LONG := 0.34 # metres of rope in one piece
const ROUND := 3 # and how often the strands go round in one piece. Whole turns, or the strands would jump at a joint
const BLOCKS := 6 # in one strand, once round
const STRAND := 0.0105 # from the middle of the rope to the middle of a strand
const THICK := 0.0185 # one strand
const PAINT := ["ecca8e", "d8b074", "ab8353"] # each strand has a colour, so everybody sees the twist from far away
const HAIRS := 9 # fibres that stick out of each piece
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
#include "res://game/around.gdshaderinc"
render_mode skip_vertex_transform, diffuse_burley, specular_disabled;
uniform float lost = 1e5; // so high up the dark has the rope (gallows.gd)
void vertex() {
	vec3 goes = MODEL_MATRIX[0].xyz, begins = MODEL_MATRIX[1].xyz, ends = MODEL_MATRIX[2].xyz, from = MODEL_MATRIX[3].xyz;
	float u = VERTEX.y, uu = u * u, uuu = uu * u;
	vec3 here = from + begins * (uuu - 2.0 * uu + u) + goes * (3.0 * uu - 2.0 * uuu) + ends * (uuu - uu);
	vec3 way = normalize(begins * (3.0 * uu - 4.0 * u + 1.0) + goes * (6.0 * u - 6.0 * uu) + ends * (3.0 * uu - 2.0 * u) + vec3(0.0, -1e-5, 0.0));
	// The shortest turn from straight down to the way the rope runs here, so the strands never spin.
	vec3 axis = cross(vec3(0.0, -1.0, 0.0), way);
	float much = 1.0 / max(1.0 - way.y, 0.05);
	vec3 side = vec3(-way.y, 0.0, 0.0) + cross(axis, vec3(1.0, 0.0, 0.0)) + axis * axis.x * much;
	vec3 deep = vec3(0.0, 0.0, way.y) + cross(axis, vec3(0.0, 0.0, -1.0)) - axis * axis.z * much;
	float hair = step(COLOR.a, 0.5) * smoothstep(1.2, 3.0, distance(here, INV_VIEW_MATRIX[3].xyz)); // far away the hairs lie in the rope, or the hairs would flicker
	here += (side * VERTEX.x + deep * VERTEX.z) * (1.0 - 0.6 * hair) * (1.0 - smoothstep(lost - 12.0, lost, here.y));
	NORMAL = mat3(VIEW_MATRIX) * (side * NORMAL.x + way * NORMAL.y + deep * NORMAL.z);
	VERTEX = (VIEW_MATRIX * vec4(here, 1.0)).xyz;
}
void fragment() {
	ALBEDO = to_light(COLOR.rgb);
	ROUGHNESS = 0.95;
	IRRADIANCE = from_all_sides((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, mat3(INV_VIEW_MATRIX) * NORMAL);
}
"""

static var piece: ArrayMesh

var at := PackedVector3Array() # where the rope runs, from the upper end down

# most: metres of rope at most.
func _init(most: float) -> void:
	if not piece:
		piece = twists()
		piece.surface_set_material(0, Arena.shaded(LOOK))
	multimesh = Arena.many_of(piece, ceili(most / LONG) + 1, "colors")
	var rng := Arena.seeded(7)
	for k in multimesh.instance_count: # some of the rope is darker, from many hands
		multimesh.set_instance_color(k, Color(Color.WHITE * rng.randf_range(0.8, 1.08), 1))
	multimesh.visible_instance_count = 0
	top_level = true
	custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# The rope runs through all the points. first: how many pieces lie in ropes before this rope (gallows.gd).
func lies(points: PackedVector3Array, first := 0) -> void:
	at = points
	var many := mini(points.size() - 1, multimesh.instance_count - first)
	multimesh.visible_instance_count = first + many
	var way := points[0].direction_to(points[1])
	for k in many:
		var goes := points[k + 1] - points[k]
		var next := points[k].direction_to(points[k + 2]) if k + 2 < points.size() else points[k].direction_to(points[k + 1])
		var far := goes.length()
		multimesh.set_instance_transform(first + k, Transform3D(goes, way * far, next * far, points[k]))
		way = next

# Where the pieces of a rope of that length begin and end, in metres from the upper end. The pieces are counted from the lower end, so the strands stay
# where the hands are when the helicopter lets out more rope, and only the first piece, up in the helicopter, is a short piece.
static func marks(long: float) -> PackedFloat32Array:
	var all := PackedFloat32Array([0.0])
	for k in range(ceili(long / LONG - 0.001) - 1, -1, -1):
		all.append(long - k * LONG)
	return all

# One piece. x and z in metres from the middle of the rope, y from 0 to 1 along the rope.
static func twists() -> ArrayMesh:
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var faces := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	var rng := Arena.seeded(3)
	var step := 1.0 / (ROUND * BLOCKS)
	var climbs := Vector2(TAU * STRAND * ROUND, LONG).normalized() # how a strand runs: round the rope, and along the rope
	var put := func(size: Vector3, middle: Vector3, turn: Basis, color: Color, shades: bool) -> void:
		for axis in 3:
			for side: float in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[axis] = side
				var a := Vector3.ZERO
				a[(axis + 1) % 3] = 1.0
				var b := n.cross(a)
				var first := points.size()
				for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var here := middle + turn * ((n + a * corner.x + b * corner.y) * size / 2)
					points.append(Vector3(here.x, here.y / LONG, here.z))
					faces.append(turn * n)
					var deep := smoothstep(STRAND * 0.5, STRAND + THICK * 0.45, Vector2(here.x, here.z).length()) if shades else 1.0 # dark between the strands
					colors.append(Color(color * lerpf(0.5, 1.0, deep), color.a))
				order.append_array(PackedInt32Array([first, first + 2, first + 1, first, first + 3, first + 2]))
	for strand in 3:
		for k in ROUND * BLOCKS:
			var angle := TAU * (strand / 3.0 + (k + 0.5) / BLOCKS)
			var out := Vector3(cos(angle), 0, sin(angle))
			var way := Vector3(-sin(angle), 0, cos(angle)) * climbs.x + Vector3(0, climbs.y, 0)
			var turn := Basis(way.cross(out), way, out) * Basis(Vector3.UP, rng.randf_range(-0.16, 0.16))
			put.call(Vector3(THICK, LONG * step / climbs.y * 1.16, THICK) * Vector3(rng.randf_range(0.94, 1.08), 1, rng.randf_range(0.94, 1.08)), out * STRAND + Vector3.UP * LONG * (k + 0.5) * step, turn, Color(Color(PAINT[strand]) * rng.randf_range(0.84, 1.1), 1), true)
	for k in HAIRS:
		var out := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.5, 1.2))
		put.call(Vector3(0.0014, rng.randf_range(0.009, 0.018), 0.0014), out * (STRAND + THICK * 0.6) + Vector3.UP * LONG * rng.randf_range(0.03, 0.97), turn, Color(Color("d8bb84"), 0), false)
	all[Mesh.ARRAY_VERTEX] = points
	all[Mesh.ARRAY_NORMAL] = faces
	all[Mesh.ARRAY_COLOR] = colors
	all[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return mesh

# For the warm-up.
static func sample() -> Node3D:
	var rope := new(1.0)
	rope.lies(PackedVector3Array([Vector3(0, 0.3, 0), Vector3.ZERO, Vector3(0.1, -0.3, 0)]))
	rope.top_level = false
	return rope
