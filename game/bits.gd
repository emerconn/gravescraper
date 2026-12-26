extends MultiMeshInstance3D
# Everything that flies about in small blocks: blood, sparks, earth, fire, smoke. A fight has dozens of bursts in the air at
# once, so they all share one mesh, drawn in one go. A burst is written once, as one to three instances of 24 blocks, and the
# shader works out where each block is from its age. Nothing has to be done for them while they fly.

const EACH := 24 # blocks in one instance
const MOST := 512 # instances
const LOOK := """
shader_type spatial;
render_mode skip_vertex_transform, shadows_disabled;
uniform float now;
uniform vec3 upwards = vec3(0.0, 1.0, 0.0); // not where the floor leans (lean.gd)
varying vec3 paint;
varying float shine;
vec3 rnd(float n) { // three numbers from 0 to 1
	uvec3 k = uvec3(uint(int(n)), uint(int(n)) * 747796405u + 2891336453u, uint(int(n)) ^ 277803737u);
	k = k * 1664525u + 1013904223u;
	k.x += k.y * k.z; k.y += k.z * k.x; k.z += k.x * k.y;
	k ^= k >> uvec3(16u);
	k.x += k.y * k.z; k.y += k.z * k.x; k.z += k.x * k.y;
	return vec3(k & uvec3(65535u)) / 65535.0;
}
void vertex() {
	mat4 m = MODEL_MATRIX; // what a burst is like: see throw()
	float fast = length(m[0].xyz);
	float age = now - m[1].x, life = m[1].y, size = m[1].z;
	float id = UV.x + m[2].x;
	vec3 a = rnd(id), b = rnd(id + 7919.0);
	float mine = life * (0.75 + 0.25 * b.z);
	paint = COLOR.rgb;
	shine = COLOR.a;
	if (age < 0.0 || age > mine || UV.x >= m[2].y) {
		VERTEX = vec3(0.0, 0.0, 10.0); // behind you, and no size at all
	} else {
		vec3 way = m[0].xyz / max(fast, 0.0001);
		vec3 side = normalize(cross(way, abs(way.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		vec3 up = cross(side, way);
		float off = INSTANCE_CUSTOM.x * (INSTANCE_CUSTOM.x > 3.0 ? acos(1.0 - 2.0 * a.x) / PI : a.x), around = a.y * TAU;
		vec3 dir = way * cos(off) + (side * cos(around) + up * sin(around)) * sin(off);
		float v = fast * mix(INSTANCE_CUSTOM.y, 1.0, a.z), damp = INSTANCE_CUSTOM.w;
		float t = damp > 0.0 ? min(age, v / damp) : age;
		vec3 at = m[3].xyz + dir * (v * t - damp * t * t * 0.5) + upwards * m[2].z * age * age * 0.5;
		float u = age / mine;
		float big = size * mix(abs(INSTANCE_CUSTOM.z), 1.0, b.x) * (INSTANCE_CUSTOM.z < 0.0 ? 1.0 - u * u : min(1.0, (1.0 - u) * 5.0));
		// The big ones are smaller right before your eyes, or a single one is all you see of an explosion.
		big *= mix(1.0, smoothstep(0.25 + big, 0.9 + big * 1.6, length(at - CAMERA_POSITION_WORLD)), smoothstep(0.1, 0.24, big));
		vec3 spin = normalize(b - 0.5 + vec3(0.001)); // each tumbles its own way
		float turn = (a.x + age * (b.y * 9.0 - 4.5)) * TAU * 0.5, c = cos(turn), s = sin(turn);
		vec3 p = VERTEX * c + cross(spin, VERTEX) * s + spin * dot(spin, VERTEX) * (1.0 - c);
		vec3 n = NORMAL * c + cross(spin, NORMAL) * s + spin * dot(spin, NORMAL) * (1.0 - c);
		VERTEX = (VIEW_MATRIX * vec4(at + p * big, 1.0)).xyz;
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	}
}
void fragment() {
	ALBEDO = paint;
	EMISSION = paint * shine;
	ROUGHNESS = 0.9;
}
"""

# How a burst flies. Change it right after making it; it's thrown at the end of the frame.
class Burst:
	var at := Vector3.ZERO
	var color := Color.WHITE
	var amount := 10
	var size := 0.05
	var shine := 0.0 # how much it glows
	var direction := Vector3.RIGHT
	var spread := 180.0 # degrees
	var slowest := 2.0
	var fastest := 6.0
	var life := 0.6
	var smallest := 1.0 # share of the size
	var damping := 0.0
	var gravity := -9.8
	var shrinks := false # burns away, instead of only being gone

var look := ShaderMaterial.new()
var clock := 0.0
var next := 0
var over := 0.0 # when the last one is gone
var waiting: Array[Burst] = []

func _ready() -> void:
	look.shader = Shader.new()
	look.shader.code = LOOK
	material_override = look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-500, -100, -500), Vector3(1000, 20000, 1000))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = blocks()
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0

static func blocks() -> ArrayMesh:
	var box := BoxMesh.new().get_mesh_arrays()
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var ids := PackedVector2Array()
	var order := PackedInt32Array()
	for k in EACH:
		for i: int in box[Mesh.ARRAY_INDEX]:
			order.append(i + points.size())
		points.append_array(box[Mesh.ARRAY_VERTEX])
		normals.append_array(box[Mesh.ARRAY_NORMAL])
		for i in box[Mesh.ARRAY_VERTEX].size():
			ids.append(Vector2(k, 0))
	all[Mesh.ARRAY_VERTEX] = points
	all[Mesh.ARRAY_NORMAL] = normals
	all[Mesh.ARRAY_TEX_UV] = ids
	all[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return mesh

func _process(delta: float) -> void:
	clock += delta
	for b in waiting:
		throw(b)
	waiting.clear()
	if clock > over: # start at the front again, so there are never more to draw than needed
		next = 0
		multimesh.visible_instance_count = 0
	look.set_shader_parameter("now", clock)

func throw(b: Burst) -> void:
	var left := b.amount
	var way := b.direction.normalized() * maxf(b.fastest, 0.001)
	var paint := b.color # as it is: this renderer turns it into light by itself
	paint.a = b.shine
	while left > 0:
		multimesh.set_instance_transform(next, Transform3D(way, Vector3(clock, b.life, b.size), Vector3(randi() % 100000, left, b.gravity), b.at))
		multimesh.set_instance_color(next, paint)
		multimesh.set_instance_custom_data(next, Color(deg_to_rad(b.spread), b.slowest / maxf(b.fastest, 0.001), maxf(b.smallest, 0.01) * (-1.0 if b.shrinks else 1.0), b.damping))
		next += 1
		multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, next)
		next %= MOST
		left -= EACH
	over = maxf(over, clock + b.life)
