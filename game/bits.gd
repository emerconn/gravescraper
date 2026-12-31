extends MultiMeshInstance3D
# Everything that flies about in small blocks: blood, sparks, earth, fire, smoke. A fight has dozens of bursts in the air at
# once, so all bursts share one mesh, drawn in one go. A burst is written once, as one to three instances of 24 blocks, and the
# shader works out where each block is from the block's age. Nothing has to be done for the blocks while the blocks fly.
# What each block is made of shows without a setting: blood and slime are wet and stretch in the air, small blocks that glow are streaks,
# what `burns` goes from white to black, and `smoke` is a second mesh of soft clouds (the user, 2026-12-30). Only smoke that is `rough`, dust of broken stone, is still made of blocks.

const EACH := 24 # blocks in one instance
const Settings := preload("res://game/settings.gd")
const MOST := 512 # instances
const PUFF := 8 # and in one instance of smoke, because a thread of smoke is many times a single puff
const PUFFS := 448 # instances of smoke
const ROUGH := 160 # and of dust
const BURNS := 32.0 # added to how many blocks an instance has
const FLARES := 4
# For everything here and in gush.gd: the time, which way is up, dice, and the light of the last shots and blasts.
const SHARED := """
uniform float now;
uniform vec3 upwards = vec3(0.0, 1.0, 0.0); // not where the floor leans (lean.gd)
uniform vec4 flares[4]; // where, and how bright the flare still is
uniform vec4 flare_colors[4]; // and how quickly the dark begins around the flare
uniform vec3 wind = vec3(0.16, 0.0, 0.07); // what smoke drifts with
uniform float glass = 0.0; // metres from the eyes that nothing gets nearer than, because the player sits behind a pane (mech.gd)
#include "res://game/dice.gdshaderinc"
#include "res://game/rift.gdshaderinc"
vec3 flared(vec3 at, vec3 n, float around) { // around: how much of the light comes through from behind
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		if (flares[i].w > 0.001) {
			vec3 to = flares[i].xyz - at;
			float d = dot(to, to);
			sum += flare_colors[i].rgb * flares[i].w / (1.0 + d * flare_colors[i].a) * mix(max(dot(to, n) / sqrt(d + 0.0001), 0.0), 1.0, around);
		}
	}
	return sum;
}
"""
# What light does to blood, wherever the blood is: the blood keeps the blood's own colour next to a fire, too, never gets so bright that nothing of the shape is left, and
# what glints on the blood is hard. `wet` has to be there: 1 for blood, 0.7 for blood that has landed and doesn't glint, 0 for anything else.
const WET := """
void light() {
	float much = max(LIGHT_COLOR.r, max(LIGHT_COLOR.g, LIGHT_COLOR.b)) * ATTENUATION / PI, on = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	if (much <= 0.0) { // a lamp that doesn't reach here
	} else if (wet > 0.5) {
		on *= much;
		DIFFUSE_LIGHT += vec3(on / (1.0 + on * 1.3));
		SPECULAR_LIGHT += step(0.994, dot(NORMAL, normalize(LIGHT + VIEW))) * min(much, 1.0) * 0.4 * step(0.9, wet);
	} else {
		DIFFUSE_LIGHT += on * ATTENUATION * LIGHT_COLOR / PI;
	}
}
"""
const LOOK := """
varying vec4 paint;
varying vec3 shine;
varying float wet;
varying vec3 cube;
varying float thick;
varying float coal;
varying float parts;
#ifdef SOFT
uniform sampler2D swirls : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
#endif
void vertex() {
	mat4 m = MODEL_MATRIX; // what a burst is like: see throw()
	float fast = length(m[0].xyz);
	float age = now - m[1].x, life = m[1].y, size = m[1].z;
	float id = UV.x + m[2].x, many = m[2].y;
	bool burns = many > 31.0;
	many -= burns ? 32.0 : 0.0;
	vec3 a = rnd(id), b = rnd(id + 7919.0);
	float mine = life * (0.75 + 0.25 * b.z);
	paint = vec4(COLOR.rgb, 1.0);
#ifdef SMOKE
	shine = vec3(0.0);
	thick = 0.3 + COLOR.a;
#else
	shine = COLOR.rgb * COLOR.a;
#endif
	cube = VERTEX;
	wet = 0.0;
	coal = 0.0;
	parts = 1.0;
	if (age < 0.0 || age > mine || UV.x >= many) {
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
		at += riven(at);
		vec3 speed = dir * (v - damp * t) + upwards * m[2].z * age;
		float u = age / mine;
		float big = size * mix(abs(INSTANCE_CUSTOM.z), 1.0, b.x) * (INSTANCE_CUSTOM.z < 0.0 ? 1.0 - u * u : min(1.0, (1.0 - u) * 5.0));
		float turn = (a.x + age * (b.y * 9.0 - 4.5)) * TAU * 0.5;
#ifdef SMOKE
		// The smoke wells up, thins out while spreading, and curls: smoke that left one place at nearly the same time curls the same way, so a thread stays a thread.
		// Right before the player's eyes there's no smoke, unless the smoke is as thin as what comes out of a barrel.
		float born = m[1].x, loose = min(age * 0.9, 1.0);
		vec3 curl = vec3(sin(born * 3.1 + age * 2.6) + 0.5 * sin(born * 7.3 - age * 4.1), 0.25 * sin(born * 5.0 + age * 3.0), cos(born * 2.7 + age * 2.2) + 0.5 * cos(born * 6.1 + age * 3.7));
		at += curl * 0.075 * loose * loose + (b - 0.5) * size * 5.0 * sqrt(u) + wind * age * loose * (1.0 + age * 0.45);
		big = size * mix(abs(INSTANCE_CUSTOM.z), 1.0, b.x) * (0.4 + 1.6 * sqrt(u));
		turn *= 0.22;
		coal = u;
		float fine = smoothstep(0.03, 0.12, size), far = length(at - CAMERA_POSITION_WORLD);
		paint.a = min(1.0, u * 14.0) * (1.0 - u * u) * smoothstep(mix(0.16, 0.35, fine), mix(0.42, 1.3, fine), far);
		vec3 seen = (VIEW_MATRIX * vec4(at, 1.0)).xyz; // and where the player aims the smoke is thin, or the player would shoot at the player's own smoke
		paint.a *= mix(mix(0.22, 1.0, smoothstep(0.05, 0.24, length(seen.xy) / max(-seen.z, 0.01))), 1.0, smoothstep(2.0, 4.0, far));
#else
		// The big blocks are smaller right before the player's eyes, or a single block is all the player sees of an explosion.
		big *= mix(1.0, smoothstep(0.25 + big, 0.9 + big * 1.6, length(at - CAMERA_POSITION_WORLD)), smoothstep(0.1, 0.24, big));
#endif
		vec3 spin = normalize(b - 0.5 + vec3(0.001)); // each block tumbles a different way
		vec3 cube_at = VERTEX;
		vec3 n = NORMAL;
#ifndef SMOKE
		float most = max(COLOR.r, max(COLOR.g, COLOR.b)), grey = min(COLOR.r, min(COLOR.g, COLOR.b));
		wet = COLOR.a < 0.01 && !burns && grey < most * 0.3 && most > 0.25 ? 1.0 : 0.0;
		float quick = length(speed);
		if ((wet > 0.5 || COLOR.a > 0.5 && size < 0.055) && quick > 0.5) { // drawn out along the block's way
			float longer = wet > 0.5 ? 1.0 + min(quick * 0.22, 2.2) : 1.0 + min(quick * 0.018 / big, 9.0);
			vec3 z = speed / quick, x = normalize(cross(z, spin)), y = cross(z, x);
			float thin = 1.0 / sqrt(longer);
			big *= mix(smoothstep(0.1, 1.3, length(at - CAMERA_POSITION_WORLD)), 1.0, wet);
			cube_at = x * VERTEX.x * thin + y * VERTEX.y * thin + z * VERTEX.z * longer;
			n = x * NORMAL.x + y * NORMAL.y + z * NORMAL.z;
		} else
#endif
		{
			float c = cos(turn), s = sin(turn);
			cube_at = VERTEX * c + cross(spin, VERTEX) * s + spin * dot(spin, VERTEX) * (1.0 - c);
			n = NORMAL * c + cross(spin, NORMAL) * s + spin * dot(spin, NORMAL) * (1.0 - c);
		}
		if (wet > 0.5) { // round like a drop to the light, and nearly black where the blood is thick
			n = normalize(n + normalize(cube_at) * 0.8);
			paint.rgb *= mix(1.3, 0.55, smoothstep(0.015, 0.07, big) * (0.5 + 0.5 * a.x));
		}
		if (burns) { // white, yellow, orange, red, and black
			float heat = 1.0 - u * (0.55 + 0.6 * b.y);
			coal = 1.0 - smoothstep(0.1, 0.92, heat);
			parts = clamp(floor(size / 0.09), 2.0, 9.0);
			vec3 fire = mix(vec3(0.6, 0.23, 0.02), vec3(1.0, 0.42, 0.03), smoothstep(0.3, 0.6, heat)); // the film (film.gd) makes whatever is bright paler, and what is redder than this would be blood
			fire = mix(fire, vec3(1.0, 0.72, 0.3), smoothstep(0.72, 0.97, heat));
			shine = fire * smoothstep(0.1, 0.45, heat) * mix(1.1, 1.0 + COLOR.a, smoothstep(0.62, 0.98, heat)) * (0.6 + 0.4 * abs(n.y)); // or the fire's blocks melt into one
			paint.rgb = vec3(0.05, 0.043, 0.04);
		}
		if (size > 0.012 && length(at - CAMERA_POSITION_WORLD) < glass) { // smaller drops come from the pane
			big = 0.0;
		}
#ifdef SOFT
		// A cloud that turns to the eyes. A cloud is much wider than a block, but one of two big clouds is enough, because the big clouds lie over each other.
		big *= mix(3.0, 1.8, smoothstep(0.08, 0.35, size)) * step(b.z * smoothstep(0.12, 0.3, size), 0.6);
		cube = vec3(VERTEX.xy * 2.0, a.x);
		VERTEX = seen + vec3(mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * big, 0.0);
		n = mat3(INV_VIEW_MATRIX) * vec3(0.0, 0.0, 1.0);
		ROUGHNESS = 1.0; // light goes nearly all the way round
#else
		VERTEX = (VIEW_MATRIX * vec4(at + cube_at * big, 1.0)).xyz;
#endif
#ifdef SMOKE
		shine += COLOR.rgb * flared(at, n, 1.0) * 0.75;
#else
		vec3 near = flared(at, n, 0.25);
		shine += paint.rgb * (wet > 0.5 ? vec3(near.r / (1.0 + near.r)) : near);
#endif
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	}
}
#ifdef SOFT
void fragment() { // like the steam over the grates (vents.gd): the cloud curls, gets wide and frays
	vec2 at = cube.xy * 0.17 + vec2(cube.z * 7.3, cube.z * 3.1);
	float big = texture(swirls, at + vec2(0.0, coal * 0.13)).r;
	float fine = texture(swirls, at * 2.6 + (big - 0.5) * 0.3 - vec2(cube.z, coal * 0.21)).r;
	float cloud = smoothstep(1.0, 0.1, length(cube.xy) + (big - 0.5) * 0.7) * smoothstep(0.22 + 0.32 * coal, 0.8, big * 0.55 + fine * 0.45);
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	ALBEDO = to_light(paint.rgb) * 1.8;
	EMISSION = to_light(shine + paint.rgb * 0.035);
	ROUGHNESS = 1.0;
	ALPHA = clamp(paint.a * thick * cloud * 2.4, 0.0, 1.0) * smoothstep(0.0, 0.2, VERTEX.z - behind.z / behind.w); // no hard line on a wall
}
#elif defined(SMOKE)
void fragment() {
	// Each face is made of smaller blocks that aren't all there.
	vec3 k = floor((cube + 0.5) * 3.999);
	float grain = fract(sin(dot(k, vec3(12.9898, 78.233, 37.719)) + paint.r * 91.0) * 43758.5453);
	// The smoke goes block by block, from the edges and the thin blocks first, and never only fades.
	float left = grain * 1.15 + 0.12 - coal * coal * 1.2;
	if (left < 0.0) discard;
	ALBEDO = paint.rgb;
	EMISSION = shine + paint.rgb * 0.035;
	ALPHA = clamp(paint.a * thick * (0.45 + 0.75 * floor(grain * 3.0) / 2.0), 0.0, 1.0);
	ALBEDO = to_light(ALBEDO);
	EMISSION = to_light(EMISSION);
}
#else
void fragment() {
	ALBEDO = paint.rgb;
	float ember = 1.0;
	if (coal > 0.0) { // what burns down is eaten up, in smaller blocks
		float grain = fract(sin(dot(floor((cube + 0.5) * parts * 0.999), vec3(12.9898, 78.233, 37.719)) + parts) * 43758.5453);
		if (grain < coal * 1.3 - 0.45) discard;
		ember = 1.0 - coal * 0.6 * fract(grain * 7.0);
	}
	EMISSION = shine * ember + paint.rgb * wet * (0.12 + 0.35 * pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.0)); // light comes through where the blood is thin
	ROUGHNESS = 0.9;
	ALBEDO = to_light(ALBEDO);
	EMISSION = to_light(EMISSION);
}
""" + WET + """
#endif
"""

# How a burst flies. Change the burst right after making the burst; the burst is thrown at the end of the frame.
class Burst:
	var at := Vector3.ZERO
	var color := Color.WHITE
	var amount := 10
	var size := 0.05
	var shine := 0.0 # how much the burst glows
	var direction := Vector3.RIGHT
	var spread := 180.0 # degrees
	var slowest := 2.0
	var fastest := 6.0
	var life := 0.6
	var smallest := 1.0 # share of the size
	var damping := 0.0
	var gravity := -9.8
	var shrinks := false # burns away, instead of only being gone
	var burns := false # white, orange, red, black, whatever the burst's colour is. shine: how hot the burst is at first
	var rough := false # smoke made of blocks: dust of broken stone, and what an explosion throws up
	var smoke := false # the player sees through the smoke, the smoke grows, and what flares up nearby lights the smoke from inside. shine: how much thicker the smoke is than usual

# One mesh full of blocks, or of something else that a shader moves (gush.gd).
class Swarm:
	var mesh: MultiMeshInstance3D
	var look := ShaderMaterial.new()
	var next := 0
	var over := 0.0 # when the last one is gone
	func _init(on: MultiMeshInstance3D, code: String, block: Mesh, most: int) -> void:
		mesh = on
		look.shader = Shader.new()
		look.shader.code = code
		on.material_override = look
		on.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.use_custom_data = true
		m.mesh = block
		m.instance_count = most
		m.visible_instance_count = 0
		on.multimesh = m
	func add(what: Transform3D, color: Color, custom: Color, until: float) -> void:
		var m := mesh.multimesh
		m.set_instance_transform(next, what)
		m.set_instance_color(next, color)
		m.set_instance_custom_data(next, custom)
		next += 1
		m.visible_instance_count = maxi(m.visible_instance_count, next)
		next %= m.instance_count
		over = maxf(over, until)
	func step(clock: float) -> void:
		if clock > over: # start at the front again, so there are never more to draw than needed
			next = 0
			if mesh.multimesh.visible_instance_count:
				mesh.multimesh.visible_instance_count = 0
		look.set_shader_parameter("now", clock)

var clock := 0.0
var waiting: Array[Burst] = []
var solid: Swarm
var smoke: Swarm
var dust: Swarm
var swarms: Array[Swarm] = []
var middle := Vector3.INF
var flares: Array[Array] = [] # shots and blasts that still light up what's near: [where, colour, how bright, how far, for how long, since when]

func _ready() -> void:
	solid = Swarm.new(self, "shader_type spatial;\n#include \"res://game/light.gdshaderinc\"\nrender_mode skip_vertex_transform, shadows_disabled;\n" + SHARED + LOOK, blocks(EACH), MOST)
	var hazes := [MultiMeshInstance3D.new(), MultiMeshInstance3D.new()]
	var see_through := "shader_type spatial;\n#include \"res://game/light.gdshaderinc\"\nrender_mode skip_vertex_transform, shadows_disabled, vertex_lighting, depth_draw_never%s;\n#define SMOKE\n%s" + SHARED + LOOK
	smoke = Swarm.new(hazes[0], see_through % [", diffuse_lambert_wrap, specular_disabled, cull_disabled", "#define SOFT\n"], blocks(PUFF, QuadMesh.new()), PUFFS)
	smoke.look.set_shader_parameter("swirls", swirls())
	dust = Swarm.new(hazes[1], see_through % ["", ""], blocks(PUFF), ROUGH)
	for haze: Node in hazes:
		add_child(haze)
	swarms = [solid, smoke, dust]
	stay_near(Vector3.ZERO)

# To the shader of every swarm.
func tell(what: String, value: Variant) -> void:
	for s in swarms:
		s.look.set_shader_parameter(what, value)

# The engine only draws a swarm whose box is in view, so the box goes along with the player.
func stay_near(at: Vector3) -> void:
	if middle.distance_squared_to(at) < 9:
		return
	middle = at
	for s in swarms:
		s.mesh.custom_aabb = AABB(at - Vector3(50, 50, 50), Vector3(100, 100, 100))

# A shot or blast flares up: what's in the air around the flare is bright for a moment. far: where the flare is half as bright.
func flare(at: Vector3, color: Color, much: float, far: float, time: float) -> void:
	flares.push_front([at, color, much, far, time, clock])
	if flares.size() > FLARES:
		flares.pop_back()

func glow() -> void:
	if not flares:
		return
	var where := PackedVector4Array()
	var how := PackedVector4Array()
	for f in flares:
		var left: float = maxf(1 - (clock - f[5]) / f[4], 0)
		where.append(Vector4(f[0].x, f[0].y, f[0].z, f[2] * left * left))
		how.append(Vector4(f[1].r, f[1].g, f[1].b, 1 / (f[3] * f[3])))
	where.resize(FLARES)
	how.resize(FLARES)
	flares = flares.filter(func(f: Array) -> bool: return clock - f[5] < f[4])
	tell("flares", where)
	tell("flare_colors", how)

# Clouds in grey that go on without a seam, for smoke and steam.
static var clouds: ImageTexture
static func swirls() -> ImageTexture:
	if not clouds:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.03
		noise.fractal_octaves = 4
		var picture := noise.get_seamless_image(128, 128)
		picture.generate_mipmaps()
		clouds = ImageTexture.create_from_image(picture)
	return clouds

static func blocks(each: int, one: PrimitiveMesh = BoxMesh.new()) -> ArrayMesh:
	var box := one.get_mesh_arrays()
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var ids := PackedVector2Array()
	var order := PackedInt32Array()
	for k in each:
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
	for s in swarms:
		s.step(clock)
	glow()
	var eye := get_viewport().get_camera_3d()
	if eye:
		stay_near(eye.global_position)

# What a burst is made of, if the caller didn't say so: grey that rises and shrinks away is smoke, and orange that rises and shrinks away burns.
static func settle(b: Burst) -> void:
	if b.shrinks and not b.smoke and not b.burns:
		b.smoke = b.shine < 0.01 and b.gravity >= 0 and b.color.s < 0.4 and b.size > 0.055
		b.burns = b.shine > 1 and b.color.r > 0.9 and b.color.b < 0.35 and b.size > 0.08

func throw(b: Burst) -> void:
	settle(b)
	var left := Settings.some(b.amount)
	var way := b.direction.normalized() * maxf(b.fastest, 0.001)
	var paint := b.color # the colour as on the screen: the shader turns the colour into light
	paint.a = b.shine
	var to := solid if not b.smoke else dust if b.rough else smoke
	var custom := Color(deg_to_rad(b.spread), b.slowest / maxf(b.fastest, 0.001), maxf(b.smallest, 0.01) * (-1.0 if b.shrinks else 1.0), b.damping)
	var each := PUFF if b.smoke else EACH
	while left > 0:
		to.add(Transform3D(way, Vector3(clock, b.life, b.size), Vector3(randi() % 100000, minf(left, each) + BURNS * float(b.burns), b.gravity), b.at), paint, custom, clock + b.life)
		left -= each
