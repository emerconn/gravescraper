extends MeshInstance3D
# The light of a searchlight in the air: the starting helicopter (copter.gd) and the Apache (gunship.gd). Not a cone with a skin, but dust and rain that shine: for every dot of the
# screen the shader walks along the player's line of sight through the light and adds up what shines there. So the middle is bright and the edges are soft, the light is strongest
# at the lamp and thins out, dust drifts through, the light stops at walls and at the floor, and a player can stand in there. The light points along -z.

const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled, fog_disabled;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float reach = 60.0; // metres
uniform float lamp = 0.22; // half as wide as the lamp
uniform float opens = 0.2; // how much wider the light gets with each metre
uniform vec3 color = vec3(0.8, 0.9, 1.0);
uniform float strong = 1.0;
const int STEPS = 14;
varying vec3 at;
varying flat vec3 eye;
void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}
float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void fragment() {
	vec3 way = normalize(at - eye);
	// Where the line of sight is inside of the light. The mesh is the back of the light, so one end is known.
	float far = distance(at, eye), near = 0.0;
	float a = opens * opens * way.z * way.z - dot(way.xy, way.xy), r = lamp - opens * eye.z;
	float b = -opens * way.z * r - dot(eye.xy, way.xy), c = r * r - dot(eye.xy, eye.xy); // where (lamp - opens z)^2 = x^2 + y^2
	if (c < 0.0 || eye.z > 0.0) { // the eye is outside
		float d = b * b - a * c;
		if (d > 0.0 && abs(a) > 1e-6) {
			float t1 = (-b - sqrt(d)) / a, t2 = (-b + sqrt(d)) / a;
			for (int k = 0; k < 2; k++) {
				float t = k == 0 ? min(t1, t2) : max(t1, t2);
				float z = eye.z + way.z * t;
				if (t > 0.0 && t < far - 0.01 && z <= 0.0 && z > -reach) { near = t; break; }
			}
		}
		if (near == 0.0 && way.z < 0.0 && eye.z > 0.0) { near = min(eye.z / -way.z, far); } // in through the lamp
	}
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).x, 1.0);
	far = min(far, length(p.xyz / p.w) / max(length((MODEL_MATRIX * vec4(way, 0.0)).xyz), 0.001));
	if (far <= near) { discard; }
	float step_ = (far - near) / float(STEPS), sum = 0.0;
	float shift = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))); // or the steps would show as rings
	for (int k = 0; k < STEPS; k++) {
		vec3 q = eye + way * (near + (float(k) + shift) * step_);
		float down = clamp(-q.z, 0.0, reach), wide = lamp + opens * down, off = length(q.xy) / wide;
		float round_ = exp(-off * off * 5.0) - 0.0067; // bright in the middle, and nothing at the edge
		vec3 w = (MODEL_MATRIX * vec4(q, 1.0)).xyz;
		float dust = 0.35 + 1.3 * noise(w * 0.55 + vec3(TIME * 0.5, TIME * 0.8, TIME * 0.3)) * noise(w * 1.7 - vec3(0.0, TIME * 1.6, TIME * 0.4));
		sum += max(round_, 0.0) * dust / (wide * wide + 0.12) * smoothstep(reach, reach * 0.35, down);
	}
	// Dust throws light forward: the light is far brighter when the lamp points at the player.
	float forward = way.z > 0.0 ? 1.0 + 5.0 * pow(way.z, 6.0) : 1.0;
	ALBEDO = to_light(color) * min(sum * step_ * 0.4 * strong * forward, 1.4);
}
"""
static var code: Shader

# long: metres. half: half as wide as the lamp. angle: from the middle of the light to the edge, in degrees.
func _init(long: float, half: float, angle: float, color := Color("cfe2ff"), strong := 1.0) -> void:
	var opens := tan(deg_to_rad(angle))
	var points := PackedVector3Array()
	var order := PackedInt32Array()
	var many := 24
	for k in 2:
		for i in many:
			var turn := i * TAU / many
			points.append(Vector3(cos(turn), sin(turn), 0) * (half + opens * long * k) * 1.02 - Vector3(0, 0, long * k))
	points.append(Vector3.ZERO)
	points.append(Vector3(0, 0, -long))
	for i in many:
		var j := (i + 1) % many
		order.append_array([i, j, many + i, j, many + j, many + i, many * 2, j, i, many * 2 + 1, many + i, many + j]) # the sides, and a lid at both ends
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = points
	all[Mesh.ARRAY_INDEX] = order
	mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	if not code:
		code = Shader.new()
		code.code = LOOK
	var look := ShaderMaterial.new()
	look.shader = code
	for what: Array in [["reach", long], ["lamp", half], ["opens", opens], ["color", Vector3(color.r, color.g, color.b)], ["strong", strong]]:
		look.set_shader_parameter(what[0], what[1])
	material_override = look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func shines(strong: float) -> void:
	visible = strong > 0.01
	material_override.set_shader_parameter("strong", strong)

# What the lamp throws on a wall: hot in the middle, a darker ring, scratches in the mirror behind the lamp, and a soft edge. For light_projector.
static func picture() -> ImageTexture:
	var size := 128
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var streaks := range(28).map(func(_i: int) -> float: return rng.randf_range(0.78, 1.0))
	for x in size:
		for y in size:
			var off := (Vector2(x, y) + Vector2.ONE * 0.5) / size * 2 - Vector2.ONE
			var r := off.length()
			var much := 0.34 + 0.66 * exp(-r * r * 7) - 0.12 * exp(-pow((r - 0.62) / 0.07, 2)) + 0.1 * exp(-pow((r - 0.8) / 0.05, 2))
			much *= streaks[int((off.angle() / TAU + 0.5) * 27.99)] * smoothstep(1.0, 0.82, r)
			image.set_pixel(x, y, Color(much, much, much))
	return ImageTexture.create_from_image(image)
