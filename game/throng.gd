extends Node3D
# The mass of enemies in the fallen skyscraper (bridge.gd): thousands press forward through the broken offices, climb over each other at the wreckage and never get
# less. A picture like the horde on the wall (horde.gd): the same bodies, and the graphics chip works out from the clock and the number of a body where the body is and
# what arms and legs do. Places are measured on the bridge: x across, y up from the slanted floor, z how deep in.

const Arena := preload("res://game/arena.gd")
const Horde := preload("res://game/horde.gd")
const SETS := [ # [which of the horde's sets has the numbers of the bodies, how many of each kind, from how deep in the mass, to how deep]. The last set crawls down the front of the tower, head first
	[1, 130, 0.0, 6.0], [2, 520, 4.0, 30.0], [0, 26, 0.0, 0.0]]
const HOLES := 6 # blasts and shots at the same time
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode skip_vertex_transform, diffuse_burley, specular_disabled;
uniform float now = 0.0;
uniform mat4 place = mat4(1.0);
uniform float front = 25.0; // how deep in the first bodies are
uniform vec2 deep = vec2(0.0, 20.0); // where this set of bodies runs, from the first body on
uniform float back = 46.0; // the storey ends here
uniform vec2 wide = vec2(3.7, 16.5); // half of the width at the wreckage, and further in
uniform float press = 0.0; // how wild the mass is, 0-1
uniform vec3 front_wall = vec3(0.0); // how high up on the front of the tower the bodies come out, how high the mouth is, and half of the width. 0: no wall
uniform float gone = -1.0; // seconds since the bridge tore off
uniform vec4 holes[6]; // where on the bridge (x, z), how far, seconds ago (less than 0 for none)
varying vec3 dye;
varying float eye;
varying vec3 glow;
const vec3 AT[11] = { vec3(0.0, 0.1, 0.0), vec3(0.0, 0.5, -0.03), vec3(-0.125, -0.05, 0.0), vec3(-0.37, 0.42, 0.0), vec3(0.125, -0.05, 0.0), vec3(0.37, 0.42, 0.0), vec3(0.0, 0.69, 0.0),
	vec3(0.0, -0.32, 0.0), vec3(0.0, -0.31, 0.0), vec3(0.0, -0.32, 0.0), vec3(0.0, -0.31, 0.0) }; // the joints, as in horde.gd

vec3 rnd(float n) {
	uvec3 k = uvec3(uint(int(n)), uint(int(n)) * 747796405u + 2891336453u, uint(int(n)) ^ 277803737u);
	k = k * 1664525u + 1013904223u;
	k.x += k.y * k.z; k.y += k.z * k.x; k.z += k.x * k.y;
	k ^= k >> uvec3(16u);
	k.x += k.y * k.z; k.y += k.z * k.x; k.z += k.x * k.y;
	return vec3(k & uvec3(65535u)) / 65535.0;
}
mat3 rx(float a) { float c = cos(a), s = sin(a); return mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c)); }
mat3 ry(float a) { float c = cos(a), s = sin(a); return mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c)); }
mat3 rz(float a) { float c = cos(a), s = sin(a); return mat3(vec3(c, s, 0.0), vec3(-s, c, 0.0), vec3(0.0, 0.0, 1.0)); }

void vertex() {
	vec3 r = rnd(INSTANCE_CUSTOM.x), q = rnd(INSTANCE_CUSTOM.x + 5003.0), w = rnd(INSTANCE_CUSTOM.x + 90001.0);
	float quick = 1.5 + 1.9 * r.x, long_ = deep.y - deep.x;
	float went = fract(r.y - now * quick / long_); // 0 at the front: there the body goes down under the others, and begins anew far behind
	float down = deep.x + pow(went, 1.35) * long_;
	float held = step(0.6, q.z) * step(deep.x, 1.0); // some have got there, and reach over the wreckage
	down = mix(down, pow(q.y, 1.3) * 2.4, held);
	float z = front + down + 0.3 * sin(now * 2.1 + r.y * 30.0) * press;
	float half_ = mix(wide.x, wide.y, smoothstep(1.0, 7.0, down));
	float x = (q.x * 2.0 - 1.0) * half_ + 0.18 * sin(now * 1.3 + r.x * 40.0);
	float falls = gone >= 0.0 ? max(gone - w.z * 0.5, 0.0) : -1.0, dead = 0.0;
	for (int i = 0; i < 6; i++) {
		if (holes[i].w >= 0.0 && length(vec2(x, z) - holes[i].xy) < holes[i].z * (0.7 + 0.5 * w.x)) {
			dead = max(dead, smoothstep(0.0, 0.35, holes[i].w - 0.1 * w.y) * (1.0 - smoothstep(1.6 + w.y, 2.6 + w.y, holes[i].w))); // down, and others are there
		}
	}
	float body_t = now * quick * 3.3 + r.y * 40.0, s = sin(body_t), tw = sin(now * (3.0 + 5.0 * w.y) + w.x * 40.0);
	if (held > 0.5) { s = tw * 0.4; }
	int part = int(UV.x + 0.5);
	vec3 v = VERTEX + NORMAL * UV.y * (0.014 + 0.05 * smoothstep(0.0, 12.0, down)), n = NORMAL; // eyes grow with the depth, so that a sea of eyes shows from the player's floor
	float side = (part == 4 || part == 5 || part == 9 || part == 10) ? 1.0 : -1.0, a = s * side, bend = max(0.0, cos(body_t) * side);
	mat3 turn;
	if (part > 6) { // shins and forearms
		turn = part == 7 || part == 9 ? rx(-0.15 - 1.1 * bend) : rx(0.25 + 0.5 * w.y + 0.3 * tw * w.z);
		v = turn * v + AT[part]; n = turn * n;
		part = part == 7 ? 2 : part == 8 ? 3 : part == 9 ? 4 : 5;
	}
	if (part == 1) { turn = rx(0.38 + 0.2 * tw * w.z) * rz(0.5 * (w.y - 0.5) + 0.12 * s) * ry((w.x - 0.5) * 0.9); v = turn * v + AT[1]; n = turn * n; part = 0; }
	if (part == 3 || part == 5) { // most reach out for the player, some let the arms swing
		float high = q.y > 0.35 ? 1.25 + 0.55 * w.z + 0.3 * tw + held * (0.6 + 0.5 * a) : 0.5 * a;
		turn = rz(side * (0.12 + 0.3 * w.x)) * rx(high); v = turn * v + AT[part]; n = turn * n; part = 0; }
	if (front_wall.x > 0.0 && part != 0 && part != 6) { // hand over hand
		turn = part == 3 || part == 5 ? rz(side * mix(0.5, 0.15, 0.5 + 0.5 * a)) * rx(mix(1.9, 2.9, 0.5 + 0.5 * a)) : rz(side * 0.35) * rx(0.5 - 0.5 * a);
		v = turn * VERTEX + AT[part]; n = turn * NORMAL;
		if (UV.x > 6.5) { mat3 low = rx(part == 2 || part == 4 ? -0.9 - 0.5 * a : 0.5); v = turn * (low * VERTEX + AT[int(UV.x + 0.5)]) + AT[part]; n = turn * low * NORMAL; }
		part = part == 2 || part == 4 ? 6 : 0;
	}
	if (part == 2 || part == 4) { turn = rx(0.62 * a + 0.1); v = turn * v + AT[part]; n = turn * n; part = 6; }
	if (part == 0) { turn = rx(-0.25 - 0.2 * r.z) * rz(0.14 * s); v = turn * v + AT[0]; n = turn * n; }
	v += AT[6] + vec3(0.0, 0.05 * abs(cos(body_t)), 0.0);
	mat3 world = mat3(place);
	vec3 level_in = normalize(vec3(world[2].x, 0.0, world[2].z)), up = vec3(0.0, 1.0, 0.0);
	mat3 lies = mat3(cross(up, level_in), up, level_in) * rx(-0.12) * rz(0.12 * s) * ry((w.y - 0.5) * 0.8);
	float heap = 1.15 * exp(-max(down - 0.4, 0.0) * 0.55) * (0.35 + 0.65 * w.x); // over each other, where the mass is stuck
	float under = (1.0 - held) * smoothstep(0.035, 0.0, went);
	vec3 at = (place * vec4(x, heap - 1.7 * under, z, 1.0)).xyz;
	float size = (0.94 + 0.2 * r.x) * step(z, back);
	if (dead > 0.0) { lies = lies * rx(1.45 * dead); at.y -= 0.25 * dead; }
	if (falls > 0.0) {
		vec3 roll = (w - 0.5) * 6.0 * falls;
		lies = lies * rx(roll.x) * ry(roll.y) * rz(roll.z);
		v.y -= 0.9;
		at += up * (0.9 + 1.5 * w.x * falls - 4.9 * falls * falls) + level_in * (w.y - 0.6) * 5.0 * falls;
		if (falls > 5.0) { size = 0.0; }
	}
	if (front_wall.x > 0.0) { // out of the windows, down the front, and into the mouth from above
		float on = clamp(went * 1.12, 0.0, 1.0), high = mix(front_wall.y, front_wall.x * (0.45 + 0.55 * q.x), on);
		float aside = (q.y * 2.0 - 1.0) * mix(wide.x * 0.95, front_wall.z, smoothstep(0.0, 0.75, on));
		float in_ = smoothstep(0.07, 0.0, on);
		mat3 down_ = mat3(world[0], -world[1], -world[2]) * rz((w.x - 0.5) * 0.9 + 0.16 * s) * rx(-0.12 + 1.2 * in_);
		lies = down_;
		v.y -= 0.7;
		size = (0.94 + 0.2 * r.x) * step(went, 0.985) * step(0.004, went) * step(front, deep.y + 26.0);
		at = (place * vec4(aside, high, -0.34 + 1.4 * in_ + 0.03 * s, 1.0)).xyz;
		if (falls > 0.0) {
			lies = lies * rx((w.x - 0.5) * 7.0 * falls) * ry((w.y - 0.5) * 7.0 * falls);
			at += -level_in * falls * (0.8 + 2.0 * w.x) - up * 4.9 * falls * falls;
			if (falls > 5.0) { size = 0.0; }
		}
	}
	vec3 to = at + lies * (v * size);
	VERTEX = (VIEW_MATRIX * vec4(to, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * (lies * n));
	eye = UV.y;
	float skin = step(0.6, COLOR.a);
	dye = COLOR.rgb * mix(mix(vec3(1.0), vec3(0.55, 0.62, 0.8) + 0.5 * q, 0.75), mix(vec3(1.0), vec3(0.85, 0.95, 0.85) + 0.25 * (w - 0.5), 0.8), skin) * (1.0 - 0.4 * smoothstep(0.35, 0.0, w.x));
	vec3 faces = lies * n; // fires burn behind the mass, and little light comes in from the player's floor
	float flicker = 0.75 + 0.25 * sin(now * 9.0 + sin(now * 5.3) * 2.0);
	glow = vec3(1.5, 0.55, 0.16) * flicker * (0.16 + pow(max(dot(faces, normalize(level_in + up * 0.7)), 0.0), 1.5)) * (0.5 + smoothstep(0.0, 9.0, down)) + vec3(0.42, 0.3, 0.2) * max(dot(faces, -level_in), 0.0);
	if (front_wall.x > 0.0) { glow = vec3(0.4, 0.46, 0.55) * (0.45 + 0.55 * max(dot(faces, up), 0.0)) + vec3(0.7, 0.26, 0.08) * max(faces.y, 0.0) * flicker; }
}
void fragment() {
	ALBEDO = to_light(dye);
	ROUGHNESS = 0.95;
	EMISSION = to_light(mix(dye * glow, vec3(1.0, 0.72, 0.16) * 5.0, eye));
}
"""

static var code: Shader

var bridge: Node3D
var clock := 0.0
var press := 0.0
var came := 60.0 # how deep in the first bodies are: the mass comes out of the depth
var gone := -1.0
var blows := [] # [x, z, how far, seconds]
var look: Array[ShaderMaterial] = []

static func looking() -> ShaderMaterial:
	if not code:
		code = Shader.new()
		code.code = LOOK
	var mat := ShaderMaterial.new()
	mat.shader = code
	return mat

# The bodies are made on another thread, long before (`prepare` in horde.gd).
func build() -> void:
	if look or not Horde.is_ready():
		return
	for s: Array in SETS:
		var mat := looking()
		mat.set_shader_parameter("deep", Vector2(s[2], s[3]) if s[3] else Vector2(0, 18))
		mat.set_shader_parameter("front_wall", Vector3(bridge.look.CROWN - 2, bridge.look.HIGH + 0.3, 14) if not s[3] else Vector3.ZERO)
		look.append(mat)
		for k in Horde.KINDS.size():
			var copies := MultiMesh.new()
			copies.transform_format = MultiMesh.TRANSFORM_3D
			copies.use_custom_data = true
			copies.mesh = Horde.made[[k, Horde.SETS[s[0]][0]]]
			copies.instance_count = Horde.SETS[s[0]][1]
			copies.buffer = Horde.rows[s[0] * Horde.KINDS.size() + k]
			copies.visible_instance_count = s[1]
			var m := MultiMeshInstance3D.new()
			m.multimesh = copies
			m.material_override = mat
			m.layers = Arena.SEEN # as in horde.gd
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.custom_aabb = AABB(Vector3.ONE * -300, Vector3.ONE * 600)
			add_child(m)
	tell("back", bridge.look.DEEP + 2.0)

func tell(what: String, value: Variant) -> void:
	for l in look:
		l.set_shader_parameter(what, value)

func blast(at: Vector3, reach: float) -> void:
	if at.z > bridge.LONG - 4 - reach:
		blows.push_front([at.x, at.z, reach * 1.1, 0.0])
		blows.resize(mini(blows.size(), HOLES))

func step(delta: float, where: Transform3D) -> void:
	build()
	clock += delta
	press = move_toward(press, float(bridge.rushing()), delta * 1.5)
	came = move_toward(came, bridge.LONG - 0.6, delta * 11)
	if gone >= 0:
		gone += delta
	for b: Array in blows:
		b[3] += delta
	blows = blows.filter(func(b: Array) -> bool: return b[3] < 4)
	tell("now", clock)
	tell("place", Projection(where))
	tell("front", came)
	tell("press", press)
	tell("gone", gone)
	var all := PackedVector4Array()
	for k in HOLES:
		all.append(Vector4(blows[k][0], blows[k][1], blows[k][2], blows[k][3]) if k < blows.size() else Vector4(0, 0, 0, -1))
	tell("holes", all)
