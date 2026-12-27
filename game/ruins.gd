extends Node3D
# What falls while the tower comes down (collapse.gd, wayout.gd), and the dust that comes with the rubble. All rubble is copies that a shader
# moves, so a cell of a floor going costs next to nothing: slabs and lumps that fall and lie there (`shard`), a wall of dust made of
# lumps of blocks, black at the bottom, that rolls after the player (`cloud`), and what the cloud throws ahead (`grit`).
# One set of copies can only be lit by a few lamps, so the shaders work out alone what the lamps near the player, the moon and the air
# do to the copies (`lit_by`). A shaft of light stands in everything that leads down (`shaft`).

const Arena := preload("res://game/arena.gd")
const SHARDS := 2400
const CLOUDS := 360
const GRITS := 1100
const LAMPS := 6 # that light the copies, the nearest to the player
const LIGHT := """
uniform float clock = 0.0;
uniform vec4 lamps[6]; // where, and how bright
uniform vec3 moon = vec3(0.3, 0.8, 0.5);
uniform vec3 moonlight = vec3(0.0);
uniform vec3 air = vec3(0.4);
float rnd(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
mat3 turned(vec3 way, float a) {
	float s = sin(a), c = cos(a), o = 1.0 - c;
	return mat3(vec3(o * way.x * way.x + c, o * way.x * way.y + way.z * s, o * way.z * way.x - way.y * s),
		vec3(o * way.x * way.y - way.z * s, o * way.y * way.y + c, o * way.y * way.z + way.x * s),
		vec3(o * way.z * way.x + way.y * s, o * way.y * way.z - way.x * s, o * way.z * way.z + c));
}
vec3 light_on(vec3 at, vec3 n) {
	vec3 sum = air * (0.62 + 0.38 * n.y) + moonlight * max(dot(n, moon), 0.0);
	for (int i = 0; i < 6; i++) {
		vec3 to = lamps[i].xyz - at;
		float far = length(to), much = max(1.0 - far / 9.5, 0.0);
		sum += vec3(1.0, 0.4, 0.15) * lamps[i].w * much * much * max(dot(n, to / max(far, 0.01)) * 0.75 + 0.25, 0.0);
	}
	return sum * 1.7;
}
"""
const SHARD := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode world_vertex_coords, unshaded, shadows_disabled;
""" + LIGHT + """
varying vec3 light;
varying vec3 at;
void vertex() { // the shard falls, turning, and lies there
	float s = clock - INSTANCE_CUSTOM.x, seed = INSTANCE_CUSTOM.y * 6.28;
	vec3 axis = normalize(vec3(sin(seed * 3.0), cos(seed * 5.0) * 0.6, cos(seed * 2.0)) + 0.01);
	vec3 middle = MODEL_MATRIX[3].xyz;
	float high = max(INSTANCE_CUSTOM.z - 8.5 * s * s, 0.0);
	mat3 turn = turned(axis, high * 0.34);
	VERTEX = middle + turn * (VERTEX - middle) * step(0.0, s) + vec3(0.0, high, 0.0);
	at = VERTEX;
	light = light_on(at, turn * normalize(NORMAL));
}
void fragment() {
	float grain = rnd(floor(at / 0.12));
	ALBEDO = COLOR.rgb * light * (0.75 + 0.5 * mix(grain, 0.5, clamp(length(fwidth(at)) * 5.0, 0.0, 1.0)));
	ALBEDO = to_light(ALBEDO);
}
"""
const CLOUD := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode world_vertex_coords, unshaded, shadows_disabled;
""" + LIGHT + """
void vertex() { // the cloud wells up, rolls over and over on the way to the player, and falls in
	float s = clock - INSTANCE_CUSTOM.x, seed = INSTANCE_CUSTOM.y;
	vec3 rolls = vec3(INSTANCE_CUSTOM.z, 0.0, INSTANCE_CUSTOM.w), middle = MODEL_MATRIX[3].xyz, off = VERTEX - middle;
	float far = length(rolls), big = smoothstep(0.0, 0.5, s) * (0.7 + 0.3 * min(s * 0.5, 1.0)) * (1.0 - smoothstep(2.9, 4.4, s)) * step(0.0, s) * step(s, 4.4);
	mat3 turn = turned(far > 0.1 ? normalize(cross(vec3(0.0, 1.0, 0.0), rolls)) : vec3(0.0, 1.0, 0.0), s * (0.5 + 0.9 * seed));
	big *= 1.0 + 0.1 * sin(s * 5.0 + seed * 20.0);
	off = turn * off * big;
	VERTEX = middle + off + rolls * (1.0 - exp(-max(s, 0.0) * 1.25)) + vec3(0.0, 0.35 * s, 0.0);
	vec3 n = turn * normalize(NORMAL);
	float up = clamp(0.5 + off.y / max(length(MODEL_MATRIX[1].xyz) * big, 0.01), 0.0, 1.0); // black where the cloud touches the ground
	COLOR.rgb *= light_on(VERTEX, n) * mix(0.4, 1.15, up);
}
void fragment() { ALBEDO = COLOR.rgb; ALBEDO = to_light(ALBEDO); }
"""
const GRIT := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode world_vertex_coords, unshaded, shadows_disabled;
uniform float ground = 0.0;
""" + LIGHT + """
void vertex() { // the grit is thrown, bounces off the floor once at most, and is gone
	float s = clock - INSTANCE_CUSTOM.x, seed = INSTANCE_CUSTOM.y;
	vec3 middle = MODEL_MATRIX[3].xyz, off = VERTEX - middle;
	mat3 turn = turned(normalize(vec3(seed - 0.4, 0.5, 0.7 - seed)), s * (4.0 + 9.0 * seed));
	float here = step(0.0, s) * (1.0 - smoothstep(1.0, 1.6, s));
	middle += vec3(INSTANCE_CUSTOM.z, 0.0, INSTANCE_CUSTOM.w) * (1.0 - exp(-max(s, 0.0) * 1.9));
	middle.y += (1.0 + 4.5 * seed) * s - 6.5 * s * s;
	middle.y = max(middle.y, ground + 0.06);
	VERTEX = middle + turn * off * here;
	COLOR.rgb *= light_on(VERTEX, turn * normalize(NORMAL));
}
void fragment() { ALBEDO = COLOR.rgb; ALBEDO = to_light(ALBEDO); }
"""
const SHAFT := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, blend_add, depth_draw_never, cull_front, fog_disabled, shadows_disabled;
uniform vec3 color = vec3(1.0, 0.72, 0.36);
uniform float clock = 0.0;
uniform float much = 1.0;
uniform float sill = 0.6; // where in the shaft the floor is that the light comes out of
varying vec3 at;
varying vec3 here; // the same place, in the box that the shaft fills
varying flat vec3 eye;
float rnd(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void vertex() {
	here = VERTEX;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}
float fades(float up) { return up > sill ? pow(max(1.0 - (up - sill) / (1.0 - sill), 0.0), 1.7) : 0.25 + 0.75 * clamp(up / sill, 0.0, 1.0); }
void fragment() { // how much of a round beam you look through, and how bright that is at each height
	vec3 way = here - eye;
	float a = max(dot(way.xz, way.xz), 1e-6), b = dot(eye.xz, way.xz), c = dot(eye.xz, eye.xz) - 0.25;
	float inside = b * b - a * c;
	if (inside <= 0.0) discard;
	float from = clamp((-b - sqrt(inside)) / a, 0.0, 1.0), to = clamp((-b + sqrt(inside)) / a, 0.0, 1.0);
	float sum = 0.0;
	for (int i = 0; i < 4; i++) {
		vec3 p = eye + way * mix(from, to, (float(i) + 0.5) / 4.0);
		sum += fades(p.y + 0.5) * smoothstep(0.5, 0.1, length(p.xz));
	}
	float metres = (to - from) * length(at - CAMERA_POSITION_WORLD);
	vec3 speck = vec3(at.x, at.y - clock * 0.9, at.z) / 0.07;
	float dust = step(0.992, rnd(floor(speck))) * fades(here.y + 0.5);
	ALBEDO = color;
	ALPHA = clamp((1.0 - exp(-sum / 4.0 * metres * 0.55)) * 0.8 + dust * 0.5, 0.0, 1.0) * much * smoothstep(0.0, 1.2, metres);
	ALBEDO = to_light(ALBEDO);
}
"""

static var shaders := {}
static var ball: ArrayMesh

var arena: Node3D
var shards := MultiMeshInstance3D.new()
var clouds := MultiMeshInstance3D.new()
var grits := MultiMeshInstance3D.new()
var clock := 1.0
var next_shard := 0
var next_cloud := 0
var next_grit := 0
var lamps: Array = [] # of the floor you're on
var shafts: Array[ShaderMaterial] = []

static func look(which: String, values := {}) -> ShaderMaterial:
	if which not in shaders:
		shaders[which] = Shader.new()
		shaders[which].code = {shard = SHARD, cloud = CLOUD, grit = GRIT, shaft = SHAFT}[which]
	var m := ShaderMaterial.new()
	m.shader = shaders[which]
	for key: String in values:
		m.set_shader_parameter(key, values[key])
	return m

static func many(count: int, mesh: Mesh = null) -> MultiMesh:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.use_colors = true
	all.use_custom_data = true
	all.mesh = mesh if mesh else Arena.box_mesh(Vector3.ONE)
	all.instance_count = count
	all.visible_instance_count = 0
	return all

# A lump of dust one metre across: small blocks in a heap of balls, and only the sides of the blocks the player can see.
static func lump() -> ArrayMesh:
	if ball:
		return ball
	const N := 8
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var full := {}
	var balls := [[Vector3(-0.32, -0.25, 0.1), 0.62], [Vector3(0.38, -0.32, -0.2), 0.56], [Vector3(0.05, 0.3, 0.05), 0.6], [Vector3(-0.1, -0.2, -0.48), 0.45], [Vector3(0.3, -0.1, 0.48), 0.42]]
	for i in N * N * N:
		var c := Vector3i(i % N, i / N % N, i / N / N)
		var off := (Vector3(c) - Vector3.ONE * (N - 1) / 2.0) / (N / 2.0)
		if balls.any(func(b: Array) -> bool: return off.distance_to(b[0]) < b[1]) and rng.randf() > 0.06:
			full[c] = rng.randf_range(0.55, 1.0)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	for c: Vector3i in full:
		for side: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]:
			if c + side in full:
				continue
			var n := Vector3(side)
			var a := Vector3(n.y, n.z, n.x)
			var b := n.cross(a)
			var middle := (Vector3(c) - Vector3.ONE * (N - 1) / 2.0 + n * 0.5) / N
			var first := points.size()
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				points.append(middle + (a * k.x + b * k.y) * 0.5 / N)
				normals.append(n)
				colors.append(Color.WHITE * full[c])
			order.append_array([first, first + 2, first + 1, first, first + 3, first + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = order
	ball = ArrayMesh.new()
	ball.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return ball

func _init(from: Node3D) -> void:
	arena = from
	name = "ruins"
	for swarm: Array in [[shards, "shard", SHARDS, null], [clouds, "cloud", CLOUDS, lump()], [grits, "grit", GRITS, null]]:
		swarm[0].multimesh = many(swarm[2], swarm[3])
		swarm[0].material_override = look(swarm[1])
		swarm[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		swarm[0].custom_aabb = AABB(Vector3.ONE * -500, Vector3.ONE * 1000)
		add_child(swarm[0])

# What the game has to have drawn once before the drawing is needed (warm_up in arena.gd).
static func samples() -> Array:
	var all := []
	for of: Array in [["shard", null], ["cloud", lump()], ["grit", null]]:
		var sample := MultiMeshInstance3D.new()
		sample.multimesh = many(1, of[1])
		sample.multimesh.visible_instance_count = 1
		sample.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.1), Vector3.ZERO))
		sample.multimesh.set_instance_color(0, Color.GRAY)
		sample.material_override = look(of[0], {clock = 1.0})
		all.append(sample)
	all.append(Arena.mesh_box(Vector3.ONE * 0.1, look("shaft")))
	return all

# The shard falls from `high` over where the shard will lie.
func shard(at: Transform3D, size: Vector3, color: Color, high: float, when := clock) -> void:
	if next_shard >= SHARDS:
		return
	var all := shards.multimesh
	all.set_instance_transform(next_shard, at.scaled_local(size))
	all.set_instance_color(next_shard, color)
	all.set_instance_custom_data(next_shard, Color(when, randf(), high, 0))
	next_shard += 1
	all.visible_instance_count = next_shard

# rolls: how far the cloud goes, in metres.
func cloud(at: Vector3, rolls: Vector3, size: float, when := clock) -> void:
	var all := clouds.multimesh
	all.set_instance_transform(next_cloud, Transform3D(Basis(Vector3.UP, randf() * TAU).scaled_local(Vector3(randf_range(0.85, 1.3), randf_range(0.7, 1), randf_range(0.85, 1.3)) * size), at))
	all.set_instance_color(next_cloud, dust())
	all.set_instance_custom_data(next_cloud, Color(when, randf(), rolls.x, rolls.z))
	next_cloud = (next_cloud + 1) % CLOUDS
	all.visible_instance_count = maxi(all.visible_instance_count, next_cloud)

func grit(at: Vector3, rolls: Vector3, size: float, when := clock) -> void:
	var all := grits.multimesh
	all.set_instance_transform(next_grit, Transform3D(Basis.from_scale(Vector3(1, randf_range(0.5, 1), randf_range(0.6, 1)) * size), at))
	all.set_instance_color(next_grit, dust().lightened(randf() * 0.12))
	all.set_instance_custom_data(next_grit, Color(when, randf(), rolls.x, rolls.z))
	next_grit = (next_grit + 1) % GRITS
	all.visible_instance_count = maxi(all.visible_instance_count, next_grit)

static func dust() -> Color:
	return Color("7d7061").darkened(randf() * 0.45)

# Something has landed there: a ring of dust along the floor.
func ring(at: Vector3, many_of: int, far: float, size := 0.22) -> void:
	for k in many_of:
		var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		grit(at + way * randf_range(0.1, 0.5) + Vector3.UP * 0.1, way * far * randf_range(0.4, 1.2), size * randf_range(0.4, 1.2))

# A new floor: what lies on the last one is out of sight, and there's only so much.
func new_floor(y: float, lights: Array) -> void:
	next_shard = 0
	shards.multimesh.visible_instance_count = 0
	lamps = lights
	grits.material_override.set_shader_parameter("ground", y)

# Light that comes up out of a hole. at: the middle of the hole, on the floor, and how far down and up the light goes.
func shaft(on: Node3D, at: Vector3, size: Vector2, down: float, up: float, much := 1.0, color := Color(1, 0.72, 0.36)) -> MeshInstance3D:
	var m := look("shaft", {sill = down / (down + up), much = much, color = Vector3(color.r, color.g, color.b)})
	var beam := Arena.mesh_box(Vector3.ONE, m, at + Vector3.UP * (up - down) / 2)
	beam.scale = Vector3(size.x, down + up, size.y)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(beam)
	shafts.append(m)
	if shafts.size() > 14: # floors that are long gone
		shafts.pop_front()
	return beam

func lit_by(material: ShaderMaterial) -> void:
	material.set_shader_parameter("clock", clock)
	material.set_shader_parameter("lamps", near_you)
	material.set_shader_parameter("moon", arena.moonlight.global_basis.z)
	var c: Color = arena.moonlight.light_color * arena.moonlight.light_energy * (1.0 - 0.8 * arena.cover)
	material.set_shader_parameter("moonlight", Vector3(c.r, c.g, c.b))
	c = arena.air.ambient_light_color * arena.air.ambient_light_energy
	material.set_shader_parameter("air", Vector3(c.r, c.g, c.b))

var near_you := PackedVector4Array()

func _process(delta: float) -> void:
	clock += delta
	if Engine.get_process_frames() % 8 == 0 or not near_you:
		var here: Vector3 = arena.player.position
		var all := lamps.filter(func(l: Variant) -> bool: return is_instance_valid(l) and l.is_inside_tree()).map(func(l: OmniLight3D) -> Vector4: return Vector4(l.global_position.x, l.global_position.y, l.global_position.z, l.light_energy * 0.5))
		all.sort_custom(func(a: Vector4, b: Vector4) -> bool: return here.distance_squared_to(Vector3(a.x, a.y, a.z)) < here.distance_squared_to(Vector3(b.x, b.y, b.z)))
		all.resize(LAMPS)
		near_you = PackedVector4Array(all.map(func(l: Variant) -> Vector4: return l if l is Vector4 else Vector4.ZERO))
	for swarm in [shards, clouds, grits]:
		lit_by(swarm.material_override)
	for m in shafts:
		m.set_shader_parameter("clock", clock)
