extends Node3D
# Thousands of zombies climb up one side of the tower (issue 39, step 5), pile up in one place until the pile is a ramp, and spill over the parapet.
# The thousands are a picture: a few meshes drawn thousands of times, and the graphics chip works out from the clock and a few numbers of each body where the
# body climbs and what the arms and legs do. So the scripts pay nothing for the mass. The enemies who come over the crest are real enemies (rush.gd).
# The mass is measured along the wall: `u` metres to the side of the middle, and how deep below the parapet's top.

const Arena := preload("res://game/arena.gd")
const Bodies := preload("res://game/bodies.gd")
const Gore := preload("res://game/gore.gd")
const PARTS := ["chest", "head", "thigh0", "arm0", "thigh1", "arm1", "hips", "shin0", "hand0", "shin1", "hand1"] # in the order of the pieces in enemy.gd
const KINDS := [["walker", 0], ["runner", 1], ["walker", 2]] # whose bodies
const SETS := [ # [how coarse, how many of each kind, from how deep, to how deep, how much of the width]. The last set lies on the floor, inside the parapet
	[1, 46, 0.0, 8.0, 0.55], [2, 330, 0.0, 28.0, 1.0], [9, 1070, 14.0, 100.0, 1.0], [1, 28, 0.0, 0.0, 1.0]]
const LONG := 70.0 # metres below the parapet where the mass is when the horde begins
const RISES := 11.0 # seconds until the first hands are on the parapet
const SPILLS := 4.0 # and until the crest has come over the parapet
const FALLS := 7.0 # seconds until the last body is out of sight
const HOLES := 10 # blasts and shots at the same time
const HEAP := Vector3(3.6, 1.1, 3.4) # the ramp on the floor: half as wide as this to each side at the foot, how high at the parapet, and how far onto the floor
const COMES := 1.8 # times as many enemies as an ordinary tide,
const GAPS := [0.55, 1.15] # seconds between two of the enemies, slower than in a tide: a pile that is blown up early is worth the blast
const FROM := 6 # the first floor with a horde
const APART := 4 # floors from one horde to the next
const LONGEST := 90.0 # seconds
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode skip_vertex_transform, diffuse_burley, specular_disabled;
uniform float now = 0.0;
uniform vec3 origin = vec3(0.0); // the outer edge of the parapet's top, in the middle of the mass
uniform vec3 out_ = vec3(0.0, 0.0, 1.0);
uniform vec3 along = vec3(1.0, 0.0, 0.0);
uniform vec2 ends = vec2(-12.0, 12.0); // how far the wall goes to both sides
uniform float crest = 0.0; // where the pile is
uniform float front = 0.0; // how far below the parapet the first bodies are
uniform float pile = 1.0; // how much of the pile is left, and how far the pile has grown
uniform float gone = -1.0; // seconds since all of the bodies let go
uniform vec4 holes[10]; // blasts: along the wall, how deep, how far, seconds ago (less than 0 for none)
uniform vec2 deep = vec2(0.0, 30.0); // where this set of bodies climbs
uniform float share = 1.0;
uniform float spilled = 0.0; // 1: this set lies on the floor
uniform vec3 heap = vec3(3.6, 1.1, 3.4);
varying vec3 dye;
varying float eye;
varying float shade;
varying vec3 glow;
const vec3 AT[11] = { vec3(0.0, 0.1, 0.0), vec3(0.0, 0.5, -0.03), vec3(-0.125, -0.05, 0.0), vec3(-0.37, 0.42, 0.0), vec3(0.125, -0.05, 0.0), vec3(0.37, 0.42, 0.0), vec3(0.0, 0.69, 0.0),
	vec3(0.0, -0.32, 0.0), vec3(0.0, -0.31, 0.0), vec3(0.0, -0.32, 0.0), vec3(0.0, -0.31, 0.0) }; // the joints, each as seen from the joint before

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
float thick(float u, float down) { // how far the mass stands off the wall: a mountain of bodies with the peak at the crest
	float hill = (0.9 + down * 0.36) * pile - abs(u - crest) * 0.55;
	return 0.42 + max(hill, 0.0);
}

void vertex() {
	vec3 r = rnd(INSTANCE_CUSTOM.x), q = rnd(INSTANCE_CUSTOM.x + 5003.0), w = rnd(INSTANCE_CUSTOM.x + 90001.0);
	float quick = 1.1 + 1.3 * r.x; // m/s up the wall
	float long_ = deep.y - deep.x, went = fract(r.y + now * quick / long_);
	float down = deep.x + (1.0 - went) * long_; // as deep below the first bodies
	down = mix(down, deep.x + pow(q.y, 0.7) * 2.6, step(0.72, q.z) * step(deep.x, 1.0)); // some have got there, and hold on
	float held = step(0.72, q.z) * step(deep.x, 1.0);
	float mid = (ends.x + ends.y) * 0.5, half_ = (ends.y - ends.x) * 0.5;
	float u = r.z > 0.55 ? crest + (q.x - 0.5) * (q.x - 0.5) * sign(q.x - 0.5) * 4.0 * 7.5 * (0.4 + down * 0.05) : mix(mid, crest, 1.0 - share) + (q.x * 2.0 - 1.0) * half_ * share;
	u = clamp(u + sin(now * 0.4 + r.x * 40.0) * 0.12, ends.x + 0.3, ends.y - 0.3);
	float depth = front + down;
	float falls = -1.0;
	for (int i = 0; i < 10; i++) {
		if (holes[i].w >= 0.0) {
			float far = length(vec2(u, depth + 0.6) - holes[i].xy);
			if (far < holes[i].z * (0.75 + 0.5 * w.x)) {
				float since = holes[i].w - far * 0.05;
				if (since < 4.0 + 3.0 * w.y) { falls = max(falls, max(since, 0.0)); }
				else { depth += 5.0 * smoothstep(3.0, 0.0, since - 4.0 - 3.0 * w.y); } // and others climb up into the hole
			}
		}
	}
	if (gone >= 0.0) { falls = max(falls, gone - depth * 0.045 - w.z * 1.3); }
	float body_t = now * quick * 3.4 + r.y * 40.0;
	float s = sin(body_t), tw = sin(now * (3.0 + 5.0 * w.y) + w.x * 40.0);
	if (held > 0.5) { s = tw * 0.35 + sign(w.y - 0.5) * 0.4; }
	if (falls > 0.0) { s = sin(now * 9.0 + w.x * 9.0); }
	// The pose, joint after joint
	int part = int(UV.x + 0.5);
	vec3 v = VERTEX, n = NORMAL;
	float side = (part == 4 || part == 5 || part == 9 || part == 10) ? 1.0 : -1.0, a = 0.5 + 0.5 * s * side;
	mat3 turn;
	if (part > 6) { // shins and forearms
		turn = part == 7 || part == 9 ? rx(-mix(1.9, 0.25, a)) : rx(mix(1.0, 0.12, a));
		v = turn * v + AT[part]; n = turn * n;
		part = part == 7 ? 2 : part == 8 ? 3 : part == 9 ? 4 : 5;
	}
	if (part == 1) { turn = rx(0.75 + 0.25 * tw * w.z) * rz(0.35 * (w.y - 0.5) + 0.15 * s) * ry(q.y > 0.45 ? (q.x > 0.5 ? 2.4 : -2.4) * (0.8 + 0.2 * tw) : (w.x - 0.5) * 1.6); /* some have a broken neck, and look at the player */ v = turn * v + AT[1]; n = turn * n; part = 0; }
	if (part == 3 || part == 5) { turn = rz(side * mix(0.5, 0.12, a)) * rx(mix(1.35, 2.95, a)); v = turn * v + AT[part]; n = turn * n; part = 0; }
	if (part == 2 || part == 4) { turn = rz(side * mix(0.5, 0.1, a)) * rx(mix(1.45, 0.1, a)); v = turn * v + AT[part]; n = turn * n; part = 6; }
	if (part == 0) { turn = rx(-0.12) * rz(0.22 * s); v = turn * v + AT[0]; n = turn * n; }
	v += AT[6];
	// Where the body is
	float stands = thick(u, depth) + (w.x - 0.3) * 0.35;
	float slope = depth > 0.0 && stands > 0.6 ? 0.35 * pile : 0.0; // the pile leans back
	vec3 up = vec3(0.0, 1.0, 0.0);
	mat3 lies = mat3(cross(up, out_), up, out_) * rx(slope) * rz((w.z - 0.5) * (held > 0.5 ? 0.5 : 0.8) + 0.08 * s) * ry((w.y - 0.5) * 0.7);
	vec3 at = origin + along * u + out_ * stands - up * (depth + 1.45);
	float size = 0.94 + 0.2 * r.x;
	if (spilled > 0.5) { // over the parapet and down onto the floor, on the belly, head first, or any way
		float grown = clamp(pile * 1.25 - 0.25 * r.x, 0.0, 1.0), far = pow(r.y, 0.8) * heap.z * grown; // from the parapet
		float x = (r.z * 2.0 - 1.0) * heap.x * (0.55 + 0.45 * far / heap.z);
		float high = heap.y * clamp(min(1.0 - far / heap.z, (heap.x - abs(x)) / (heap.x * 0.55)), 0.0, 1.0) * grown;
		mat3 flat_ = rx(-1.45 + 0.28 * q.x) * ry(q.z > 0.6 ? 3.1 * w.x : 0.35 * s);
		lies = mat3(cross(up, out_), up, out_) * ry(3.14159 + (q.y - 0.5) * 2.6) * flat_;
		v.y -= 0.9;
		falls = gone >= 0.0 ? gone - 0.4 - far * 0.25 - w.z * 0.5 : -1.0;
		at = origin + along * (crest + x) - out_ * (0.55 + far) + up * (high - 1.2 + 0.13 + 0.12 * w.y - 1.3 * (1.0 - grown));
		if (grown <= 0.0) { v *= 0.0; }
		if (falls > 0.0) { // the mass pulls every body back over the parapet
			at += out_ * falls * falls * 5.0 + up * min(falls * 3.0, 1.6 + 0.1 * w.x) * (1.0 - smoothstep(0.8, 1.6, falls)) - up * max(falls - 1.0, 0.0) * max(falls - 1.0, 0.0) * 4.9;
			if (falls > 5.0) { v *= 0.0; }
			falls = -1.0;
		}
	}
	if (falls > 0.0) { // arms and legs in the air, away from the wall and down
		vec3 roll = vec3(w.x - 0.5, w.y - 0.5, w.z - 0.5) * 7.0 * falls;
		lies = lies * rx(roll.x) * ry(roll.y) * rz(roll.z);
		v.y -= 0.9; // around the hips
		at += up * 0.9 * size + out_ * falls * (1.2 + 2.6 * w.x) + along * (w.y - 0.5) * 2.4 * falls + up * (1.4 * w.z * falls - 4.9 * falls * falls);
		if (falls > 6.0) { v *= 0.0; }
	}
	vec3 world = at + lies * (v * size);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * (lies * n));
	eye = UV.y;
	float skin = step(0.6, COLOR.a);
	dye = COLOR.rgb * mix(mix(vec3(1.0), vec3(0.55, 0.62, 0.8) + 0.5 * q, 0.75), mix(vec3(1.0), vec3(0.85, 0.95, 0.85) + 0.25 * (w - 0.5), 0.8), skin);
	shade = 1.0 - 0.4 * smoothstep(0.35, 0.0, w.x);
	vec3 faces_ = lies * n; // the moon from above, and the city's light from below, because no lamp reaches the wall
	glow = vec3(0.30, 0.38, 0.48) * (0.35 + 0.65 * max(dot(faces_, normalize(up + out_ * 0.7)), 0.0)) + vec3(0.36, 0.2, 0.08) * max(dot(faces_, normalize(out_ - up)), 0.0);
	glow *= spilled > 0.5 ? 0.3 : 1.25;
}
void fragment() {
	ALBEDO = to_light(dye * shade);
	ROUGHNESS = 0.95;
	EMISSION = to_light(mix(dye * shade * glow, vec3(1.0, 0.8, 0.22) * 2.6, eye)); // the player has to see the mass move, however dark the night is
}
"""

static var made := {} # [which of KINDS, how coarse]: a whole body in one mesh, which arm or leg each corner belongs to is in UV.x, and whether the corner glows in UV.y
static var rows: Array[PackedFloat32Array] = [] # for each of the sets and kinds, in the order of build: what the MultiMesh needs to know about each body

var arena: Node3D
var place := {} # {at, out, along, low, high, crest}: the wall
var t := -1.0 # seconds since the horde began, less than 0 for no horde
var gone := -1.0 # seconds since the horde let go
var clock := 0.0
var pile := 0.0 # how much of the pile there is
var worth := 1.0 # and how much the blasts have left of the pile
var blows := [] # [along the wall, how deep, how far, seconds]
var look: Array[ShaderMaterial] = []
var sets: Array[MultiMeshInstance3D] = []
var ramp: StaticBody3D # the pile on the floor, for everybody who walks there
var last := -99 # the floor with the last horde
var awaited := {} # the wall of a horde that waits for the bodies
var trembles := 0.0
var roars := 0.0

func _ready() -> void:
	name = "horde"

# --- The bodies ---

# All bodies of one kind, coarse or fine, as arrays for a mesh. Runs on another thread.
static func bake(kind: String, nr: int, coarse: int) -> Array:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var where := PackedVector2Array()
	var order := PackedInt32Array()
	var chest: Vector3 = Bodies.shape(kind, "chest")[0]
	var offs := {chest = Vector3(0, chest.y / 2 - 0.01, 0), head = Vector3(0, 0.19, -0.03), thigh = Vector3(0, -0.15, 0), shin = Vector3(0, -0.15, -0.064), arm = Vector3(0, -0.14, 0), hand = Vector3(0, -0.19, 0), hips = Vector3.ZERO}
	for p in PARTS.size():
		var m: Dictionary = Bodies.sculpt(kind, nr, PARTS[p])
		var d: Vector3i = m.dims
		var size: Vector3 = m.size
		var off: Vector3 = offs[PARTS[p].rstrip("01")]
		var fine := coarse * (2 if PARTS[p] == "head" and coarse > 1 else 1)
		var n := Vector3i((Vector3(d) / fine).ceil()).max(Vector3i.ONE)
		var sums := []
		sums.resize(n.x * n.y * n.z)
		for i in m.solid.size():
			if m.solid[i]:
				var c := Vector3i(i % d.x, i / d.x % d.y, i / (d.x * d.y)) * n / d
				var k := c.x + n.x * (c.y + n.y * c.z)
				if sums[k] == null:
					sums[k] = [Vector3.ZERO, 0.0, 0]
				sums[k][0] += Vector3(m.paint[i].r, m.paint[i].g, m.paint[i].b)
				sums[k][1] += m.paint[i].a
				sums[k][2] += 1
		var full := d.x * d.y * d.z / float(sums.size())
		var step := size / Vector3(n)
		for k in sums.size():
			if sums[k] == null or sums[k][2] < full * 0.28:
				continue
			var c := Vector3i(k % n.x, k / n.x % n.y, k / (n.x * n.y))
			var mid := off - size / 2 + (Vector3(c) + Vector3.ONE / 2) * step
			var color := Color(sums[k][0].x / sums[k][2], sums[k][0].y / sums[k][2], sums[k][0].z / sums[k][2], sums[k][1] / sums[k][2])
			for s: Vector3i in Gore.SIDES:
				var o := c + s
				if o == o.clamp(Vector3i.ZERO, n - Vector3i.ONE):
					var other: Variant = sums[o.x + n.x * (o.y + n.y * o.z)]
					if other != null and other[2] >= full * 0.28:
						continue
				side_of(points, normals, order, mid, step / 2, Vector3(s))
				for j in 4:
					colors.append(color)
					where.append(Vector2(p, 0))
		if PARTS[p] == "head":
			for at: Vector3 in m.eyes:
				for s: Vector3i in Gore.SIDES if coarse < 3 else [Vector3i(0, 0, -1), Vector3i(0, 1, 0)]:
					side_of(points, normals, order, off + at + Vector3(0, 0, -0.012 * coarse), Bodies.Faces.EYE / 2 * (1.0 + 0.12 * coarse), Vector3(s))
					for j in 4:
						colors.append(Color.WHITE)
						where.append(Vector2(p, 1))
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = points
	all[Mesh.ARRAY_NORMAL] = normals
	all[Mesh.ARRAY_COLOR] = colors
	all[Mesh.ARRAY_TEX_UV] = where
	all[Mesh.ARRAY_INDEX] = order
	return all

static func side_of(points: PackedVector3Array, normals: PackedVector3Array, order: PackedInt32Array, mid: Vector3, half: Vector3, out: Vector3) -> void:
	var u := Vector3(absf(out.z), absf(out.x), absf(out.y)) * half
	var v := Vector3(absf(out.y), absf(out.z), absf(out.x)) * half
	if out.x + out.y + out.z < 0:
		u = -u
	var first := points.size()
	for corner: Vector3 in [-u - v, u - v, u + v, v - u]:
		points.append(mid + out * half + corner)
		normals.append(out)
	order.append_array([first, first + 2, first + 1, first, first + 3, first + 2])

# Every body, on another thread, long before the first horde comes.
static func prepare() -> void:
	for k in KINDS.size():
		for s: Array in SETS:
			var key := [k, s[0]]
			if key not in made:
				made[key] = null
				Gore.later(bake.bind(KINDS[k][0], KINDS[k][1], s[0]), func(all: Array) -> void:
					var mesh := ArrayMesh.new()
					mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
					made[key] = mesh)
	for n in SETS.size() * KINDS.size():
		if n >= rows.size():
			rows.append(PackedFloat32Array())
			Gore.later(row.bind(n * 10000, SETS[n / KINDS.size()][1]), func(all: PackedFloat32Array) -> void: rows[n] = all)

# For so many bodies of one kind: a place, which only the shader fills in, and the body's number. One body at a time took 14 ms, right when the horde came.
static func row(first: int, many: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(many * 16)
	for i: int in many:
		out[i * 16] = 1.0
		out[i * 16 + 5] = 1.0
		out[i * 16 + 10] = 1.0
		out[i * 16 + 12] = float(first + i)
	return out

static func is_ready() -> bool:
	return not made.is_empty() and made.values().all(func(m: Variant) -> bool: return m != null) and rows.all(func(r: PackedFloat32Array) -> bool: return not r.is_empty())

static var code: Shader

static func looking() -> ShaderMaterial:
	if not code:
		code = Shader.new()
		code.code = LOOK
	var mat := ShaderMaterial.new()
	mat.shader = code
	return mat

# Drawn once while the game loads (warmup.gd): the same shader and a body with the same data for each corner, or the first horde stops the game all the same.
static func sample(look := looking()) -> MultiMeshInstance3D:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var order := PackedInt32Array()
	side_of(points, normals, order, Vector3.ZERO, Vector3.ONE * 0.01, Vector3.BACK)
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = points
	all[Mesh.ARRAY_NORMAL] = normals
	all[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	all[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	all[Mesh.ARRAY_INDEX] = order
	var one := ArrayMesh.new()
	one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_custom_data = true
	copies.mesh = one
	copies.instance_count = 1
	copies.set_instance_transform(0, Transform3D.IDENTITY)
	var out: MultiMeshInstance3D = Arena.drawn(copies, look)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.custom_aabb = AABB(Vector3.ONE * -0.5, Vector3.ONE)
	return out

# The mass, ready to climb.
func build() -> void:
	if sets:
		return
	for s: Array in SETS:
		var mat := looking()
		mat.set_shader_parameter("deep", Vector2(s[2], s[3]))
		mat.set_shader_parameter("share", s[4])
		mat.set_shader_parameter("spilled", float(s[3] == 0))
		mat.set_shader_parameter("heap", HEAP)
		look.append(mat)
		for k in KINDS.size():
			var copies := MultiMesh.new()
			copies.transform_format = MultiMesh.TRANSFORM_3D
			copies.use_custom_data = true
			copies.mesh = made[[k, s[0]]]
			copies.instance_count = s[1]
			copies.buffer = rows[sets.size()]
			var m := MultiMeshInstance3D.new()
			m.multimesh = copies
			m.material_override = mat
			m.layers = Arena.SEEN # like every enemy, or the pictures for the puddles (reflections.gd) show the whole horde six times every 3 seconds, 14 ms each time
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.custom_aabb = AABB(Vector3.ONE * -120, Vector3.ONE * 240)
			add_child(m)
			sets.append(m)

func tell(what: String, value: Variant) -> void:
	for l in look:
		l.set_shader_parameter(what, value)

# --- From the first tremble to the fall ---

# The wall below that edge: how far the wall goes to both sides, and where the pile will be.
func wall_at(at: Vector2i, way: Vector2i) -> Dictionary:
	var side := Vector2i(absi(way.y), absi(way.x))
	var ends := [0, 0]
	for k in 2:
		var on := side * (k * 2 - 1)
		while ends[k] < 9 and arena.map.get(at + on * (ends[k] + 1), " ") != " " and arena.map.get(at + on * (ends[k] + 1) + way, " ") == " ":
			ends[k] += 1
	return {cell = at, at = arena.cell_center(at.x, at.y) + Vector3(way.x, 0, way.y) + Vector3.UP * (Arena.floor_y(arena.wave) + Arena.PARAPET_H), out = Vector3(way.x, 0, way.y), along = Vector3(side.x, 0, side.y),
		low = -ends[0] * 2 - 1.0, high = ends[1] * 2 + 1.0, crest = 0.0}

# since, left: for a friend who comes in the middle.
func begins(where: Dictionary, since := 0.0, left := 1.0) -> void:
	if not is_ready(): # a friend has the horde before this machine has the bodies
		prepare()
		awaited = where
		get_tree().create_timer(0.5, false).timeout.connect(func() -> void:
			if is_same(awaited, where):
				begins(where, since + 0.5, left))
		return
	awaited = {}
	build()
	place = where
	t = since
	gone = -1.0
	worth = left
	pile = smoothstep(RISES - 3, RISES + SPILLS, t) * worth
	blows.clear()
	show()
	global_position = Vector3.ZERO
	for m in sets:
		m.show()
		m.custom_aabb = AABB(place.at - Vector3.ONE * 110, Vector3.ONE * 220)
	tell("origin", place.at)
	tell("out_", place.out)
	tell("along", place.along)
	tell("ends", Vector2(place.low, place.high))
	tell("crest", place.crest)
	tells()
	last = arena.wave
	arena.play("tide_in", place.at + Vector3.DOWN * 8, 0.62, 6)

# Whether the next tide is the horde: the last tide of an open floor with nothing else going on.
func is_due() -> bool:
	return arena.wave >= FROM and arena.wave - last >= APART and is_ready() and not arena.shell and not arena.rig and not arena.crane and not arena.goal and arena.twist() == "" \
		and arena.rush.tide == arena.rush.tides - 1 and not arena.freefall.fits() and randf() < 0.6 # nor where the floor may still break away

# What a friend who joins has to know: [where, which way is out, for how long, how much the blasts have left].
func about() -> Array:
	return [place.cell, Vector2i(roundi(place.out.x), roundi(place.out.z)), t, worth] if t >= 0 and gone < 0 else []

func joins(v: Variant) -> void:
	if v is Array and Arena.Coop.fits(v, [TYPE_VECTOR2I, TYPE_VECTOR2I, TYPE_FLOAT, TYPE_FLOAT]) and v[1] in Arena.Floors.WAYS:
		begins(wall_at(v[0], v[1]), clampf(v[2], 0, LONGEST), clampf(v[3], 0, 1))

func is_there() -> bool:
	return t >= 0

# All of the bodies let go, the first bodies first.
func lets_go() -> void:
	awaited = {}
	if t >= 0 and gone < 0:
		gone = 0.0
		if ramp:
			ramp.queue_free()
			ramp = null
		arena.play("many_throats", crest() + place.out * 3, 0.7, 6)
		arena.play("wall_cry", crest() + place.out * 2 + Vector3.DOWN * 4, 0.8, 4)
		arena.player.shake = maxf(arena.player.shake, 0.8)

func crest() -> Vector3:
	return place.at + place.along * place.crest

# From the first hand on the parapet until the mass lets go, enemies come over the crest.
func is_up() -> bool:
	return t > RISES and gone < 0

# The pile on the floor is solid, so that everybody can walk up and down.
func pave() -> void:
	ramp = StaticBody3D.new()
	ramp.collision_layer = Arena.WORLD
	ramp.collision_mask = 0
	ramp.top_level = true # the points are places in the world
	var shape := CollisionShape3D.new()
	shape.shape = ConvexPolygonShape3D.new()
	var foot: Vector3 = crest() + Vector3.DOWN * Arena.PARAPET_H - place.out * Arena.PARAPET_W
	var points := PackedVector3Array()
	for side: float in [-1, 1]:
		points.append(foot + place.along * side * HEAP.x)
		points.append(foot + place.along * side * HEAP.x * 0.45 + Vector3.UP * HEAP.y)
		points.append(foot + place.along * side * HEAP.x * 0.9 - place.out * HEAP.z)
	shape.shape.points = points
	ramp.add_child(shape)
	arena.level.add_child(ramp)
	for p: CharacterBody3D in [arena.player]: # nobody stands inside the pile
		var off: Vector3 = p.position - foot
		if -off.dot(place.out) < HEAP.z and absf(off.dot(place.along)) < HEAP.x:
			p.velocity += -place.out * 6 + Vector3.UP * 3

# Where an enemy comes over: [the place on the pile, which way is out].
func way_in() -> Array:
	var x := randf_range(-0.42, 0.42) * HEAP.x
	return [crest() + place.along * x - place.out * (Arena.PARAPET_W + 0.4) + Vector3.UP * (HEAP.y * (1 - 0.4 / HEAP.z) * pile - Arena.PARAPET_H + 0.02), place.out]

# --- What the player does to the mass ---

# An explosion. Every game hears of every explosion, so all games have the same holes.
func blast(at: Vector3, reach: float) -> void:
	if t < 0 or gone >= 0:
		return
	var off: Vector3 = at - place.at
	var u := off.dot(place.along)
	var wide := off.dot(place.out)
	if wide > reach + 5 or wide < -reach - HEAP.z or u < place.low - reach or u > place.high + reach or off.y > reach:
		return
	blows.push_front([u, maxf(-off.y, 0), reach * 1.25, 0.0])
	blows.resize(mini(blows.size(), HOLES))
	for k in 4:
		arena.spray(at + place.along * randfn(0, reach * 0.4) + Vector3.UP * randf(), (place.out + Vector3.UP * 1.5).normalized(), 2.2)
	if absf(u - place.crest) < HEAP.x + reach * 0.5 and off.y > -7:
		worth -= 0.36 * clampf(reach / 4, 0.4, 1.4)
		if worth <= 0.05 and arena.rush.leads():
			breaks()

# A shot goes into the mass, or into the pile on the floor: blood, and one body lets go.
func shot(from: Vector3, to: Vector3, what_: Variant) -> void:
	if t < 0 or gone >= 0:
		return
	var way := (to - from).normalized()
	var at := Vector3.INF
	if ramp and is_same(what_, ramp):
		at = to
	else:
		var long := minf(from.distance_to(to), 45)
		var far := 0.0
		while far < long: # along the shot, until the shot is in the mass
			far += 0.6
			var off: Vector3 = from + way * far - place.at
			var u := off.dot(place.along)
			if off.y < 0.3 and u > place.low and u < place.high and off.dot(place.out) > 0 and off.dot(place.out) < 0.8 + maxf((0.9 - off.y * 0.36) * pile - absf(u - place.crest) * 0.55, 0) and -off.y > LONG * (1 - t / RISES):
				at = from + way * far
				blows.push_front([u, maxf(-off.y, 0), 0.85, 0.0])
				blows.resize(mini(blows.size(), HOLES))
				break
	if at == Vector3.INF:
		return
	arena.spray(at, (-way + Vector3.UP * 0.5).normalized(), 1.7)
	arena.play("chunk", at, randf_range(0.85, 1.1), -4)

# The pile is gone, and takes everybody along who was still to come.
func breaks() -> void:
	var rest: int = arena.rush.pile_breaks()
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("horde_falls", [arena.wave, rest])
	falls(rest)

func falls(rest: int) -> void:
	lets_go()
	if rest > 0:
		arena.hud.announce("%d FALL WITH THE PILE" % rest)

# The horde is over, or the player is on another floor.
func ends() -> void:
	awaited = {}
	if ramp:
		ramp.queue_free()
		ramp = null
	t = -1.0
	gone = -1.0
	hide()

func _process(delta: float) -> void:
	if t < 0:
		return
	clock += delta
	t += delta
	if gone >= 0:
		gone += delta
		if gone > FALLS + 5:
			ends()
			return
	for b: Array in blows:
		b[3] += delta
	blows = blows.filter(func(b: Array) -> bool: return b[3] < 11)
	if gone < 0:
		trembles -= delta
		if trembles <= 0: # the tower shakes under so many hands
			trembles = randf_range(0.5, 0.9)
			var near := 1 - clampf(arena.player.position.distance_to(crest()) / 40, 0, 0.7)
			arena.player.shake = maxf(arena.player.shake, 0.32 * near * clampf(t / RISES, 0.3, 1))
			arena.play("many_boots" if randf() < 0.5 else "many_elbows", crest() + place.along * randf_range(-6, 6) + Vector3.DOWN * maxf(LONG * (1 - t / RISES), 1), randf_range(0.6, 0.8), 3)
		roars -= delta
		if roars <= 0 and t > RISES * 0.6:
			roars = randf_range(2.0, 3.2)
			arena.play("many_throats", crest() + place.along * randf_range(-5, 5), randf_range(0.7, 0.95), 2)
		if not ramp and t > RISES + SPILLS * 0.4:
			pave()
		if t > LONGEST and arena.rush.leads():
			breaks()
	pile = move_toward(pile, smoothstep(RISES - 3, RISES + SPILLS, t) * worth, delta * 0.8)
	tells()

func tells() -> void:
	# Far below is only to be seen from the edge.
	var eye := get_viewport().get_camera_3d()
	if eye and sets:
		var over: bool = (eye.global_position - place.at).dot(place.out) > -3.0
		for k in KINDS.size():
			sets[2 * KINDS.size() + k].visible = over
	tell("now", clock)
	tell("front", LONG * (1 - ease(clampf(t / RISES, 0, 1), 0.65)) - 0.25)
	tell("pile", pile)
	tell("gone", gone)
	var all := PackedVector4Array()
	for b: Array in blows.slice(0, HOLES):
		all.append(Vector4(b[0], b[1], b[2], b[3]))
	while all.size() < HOLES:
		all.append(Vector4(0, 0, 0, -1))
	tell("holes", all)
