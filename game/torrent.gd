extends Node3D
# The water of a fire hose (hose.gd), all of the water moved by the graphics chip: the jet, hard and narrow at the mouth and torn into drops further out, and what happens where the jet hits
# (the user, 2026-12-31: "like water from a powerful hose does"): a crown of spray comes back at the player, water shoots along the wall to all sides and runs down, drops patter on the
# floor below, and around an enemy the jet bursts and goes on thinner.

const Arena := preload("res://game/arena.gd")
const Vents := preload("res://game/vents.gd")
const STRANDS := 520 # long blocks that run along the arc
const JET := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
uniform vec3 arc[48];
uniform int last = 1; // number of the last point
uniform float long_ = 1.0; // metres along the arc
uniform float cut = 1e4; // metres to the first enemy in the way
uniform float press = 1.0;
uniform float now;
uniform float fast = 20.0;
const float MANY = 520.0;
varying vec3 paint;
void vertex() {
	float id = float(INSTANCE_ID);
	vec3 d = fract(vec3(id * 0.6180339, id * 0.4142135, id * 0.7320508));
	float e = fract(id * 0.2763932);
	float s = fract(id / MANY + now * fast * (0.92 + 0.16 * e) / long_) * long_; // metres from the mouth. No two strands are equally fast
	float k = s / long_ * float(last);
	int i = clamp(int(k), 0, last - 1);
	vec3 from = arc[i], to = arc[i + 1];
	vec3 way = normalize(to - from + vec3(0.0, 0.0, 1e-5));
	vec3 side = normalize(cross(way, abs(way.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))), over = cross(side, way);
	float torn = smoothstep(1.5, 13.0, s), past = step(cut, s);
	float wide = (0.032 + 0.002 * s * s / (1.0 + 0.05 * s)) * (1.0 + 0.3 * sin(s * 2.3 - now * 34.0 + d.x * 2.0)) * (1.0 + 1.6 * past);
	float turn = d.x * 6.2832 + s * (0.5 + d.z);
	vec2 off = vec2(cos(turn), sin(turn)) * sqrt(d.y) * wide;
	vec3 middle = mix(from, to, fract(k)) + side * off.x + over * off.y;
	middle.y -= 0.0042 * s * s * e * e * torn; // what is torn off falls behind
	vec3 size = vec3(mix(0.03, 0.02, torn) * (0.55 + 0.9 * e), mix(0.03, 0.02, torn) * (0.55 + 0.9 * d.z), mix(0.62, 0.15, torn) * (0.5 + d.z));
	size *= press * step(past * 0.6, d.x) * step(s, long_ - 0.02);
	VERTEX = middle + side * VERTEX.x * size.x + over * VERTEX.y * size.y + way * VERTEX.z * size.z;
	NORMAL = normalize(side * NORMAL.x + over * NORMAL.y + way * NORMAL.z);
	paint = e < 0.12 ? vec3(0.28, 0.54, 0.7) : e < 0.45 ? vec3(0.55, 0.78, 0.9) : vec3(0.86, 0.95, 1.0);
}
void fragment() {
	ALBEDO = to_light(paint);
	ROUGHNESS = 0.14;
	SPECULAR = 0.7;
	EMISSION = to_light(vec3(0.3, 0.62, 0.84)) * 0.2;
}
"""
# of each spray: how many drops, seconds, metres from the middle, which way (y is out of the wall), how far from that way in degrees, flat on the wall or not, m/s, how soon the air stops the drops, m/s² down, and the size of a drop
const SPRAYS := {
	crown = {many = 900, secs = 0.72, room = Vector3(0.09, 0.01, 0.09), way = Vector3(0, 1, 0), spread = 72.0, flat = 0.0, fast = Vector2(1.0, 10.0), drag = Vector2(0.5, 5.0), falls = 15.0, drop = Vector3(0.02, 0.05, 0.02)},
	sheet = {many = 620, secs = 0.85, room = Vector3(0.05, 0.0, 0.05), way = Vector3(1, 0, 0), spread = 180.0, flat = 1.0, fast = Vector2(1.5, 8.5), drag = Vector2(7.0, 13.0), falls = 6.5, drop = Vector3(0.032, 0.11, 0.032)},
	ring = {many = 620, secs = 0.6, room = Vector3(0.05, 0.0, 0.05), way = Vector3(1, 0.06, 0), spread = 180.0, flat = 1.0, fast = Vector2(2.5, 9.5), drag = Vector2(8.0, 14.0), falls = 1.2, drop = Vector3(0.03, 0.1, 0.022)},
	patter = {many = 220, secs = 0.42, room = Vector3(0.75, 0.02, 0.4), way = Vector3(0, 1, 0), spread = 42.0, flat = 0.0, fast = Vector2(0.8, 3.0), drag = Vector2(0.0, 1.0), falls = 11.0, drop = Vector3(0.016, 0.045, 0.016)},
	body = {many = 760, secs = 0.55, room = Vector3(0.16, 0.05, 0.24), way = Vector3(0, 1, 0), spread = 82.0, flat = 0.0, fast = Vector2(2.0, 8.5), drag = Vector2(1.0, 5.0), falls = 14.0, drop = Vector3(0.02, 0.05, 0.02)},
	foam = {many = 54, secs = 0.34, room = Vector3(0.08, 0.02, 0.08), way = Vector3(0, 1, 0), spread = 80.0, flat = 0.0, fast = Vector2(0.8, 4.5), drag = Vector2(3.0, 6.0), falls = 1.0, haze = [0.1, 0.24, 1.0]}, # white where the water breaks. haze: how big a soft cloud is at first, and how thick
	mist = {many = 46, secs = 1.15, room = Vector3(0.2, 0.05, 0.2), way = Vector3(0, 1, 0), spread = 62.0, flat = 0.0, fast = Vector2(1.0, 5.0), drag = Vector2(2.5, 5.0), falls = -0.35, haze = [0.16, 0.4, 0.5]}, # and the finest drops, which hang in the air
}
static var moves := {} # of each spray, shared by every hose
static var drops: StandardMaterial3D
static var haze: ShaderMaterial
static var jet_code: Shader

var jet := MultiMeshInstance3D.new()
var sprays := {}

func _init() -> void:
	top_level = true
	if not jet_code:
		jet_code = Shader.new()
		jet_code.code = JET
	jet.multimesh = Arena.many_of(Arena.box_mesh(Vector3.ONE), STRANDS)
	for i in STRANDS:
		jet.multimesh.set_instance_transform(i, Transform3D.IDENTITY)
	jet.material_override = ShaderMaterial.new()
	jet.material_override.shader = jet_code
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4)
	add_child(jet)
	for kind: String in SPRAYS:
		sprays[kind] = spray(kind)
		add_child(sprays[kind])

static func spray(kind: String) -> GPUParticles3D:
	var k: Dictionary = SPRAYS[kind]
	if kind not in moves:
		var how := ParticleProcessMaterial.new()
		how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		how.emission_box_extents = k.room
		how.direction = k.way
		how.spread = k.spread
		how.flatness = k.flat
		how.initial_velocity_min = k.fast.x
		how.initial_velocity_max = k.fast.y
		how.damping_min = k.drag.x
		how.damping_max = k.drag.y
		how.gravity = Vector3.DOWN * k.falls
		if k.has("haze"):
			how.scale_min = k.haze[0]
			how.scale_max = k.haze[1]
			how.color = Color(1, 1, 1, k.haze[2])
		else:
			how.particle_flag_align_y = true
			how.scale_min = 0.4
			how.scale_max = 1.9
			var thins := Curve.new()
			thins.add_point(Vector2(0, 1))
			thins.add_point(Vector2(0.55, 0.85))
			thins.add_point(Vector2(1, 0.0))
			how.scale_curve = CurveTexture.new()
			how.scale_curve.curve = thins
			var tones := Gradient.new()
			tones.set_color(0, Color("4f93bb"))
			tones.add_point(0.3, Color("8cc6e4"))
			tones.set_color(tones.get_point_count() - 1, Color("d9f1ff"))
			how.color_initial_ramp = GradientTexture1D.new()
			how.color_initial_ramp.gradient = tones
		moves[kind] = how
	if not drops:
		drops = StandardMaterial3D.new()
		drops.vertex_color_use_as_albedo = true
		drops.vertex_color_is_srgb = true
		drops.roughness = 0.14
		drops.metallic_specular = 0.7
		drops.emission_enabled = true
		drops.emission = Color("4fa9dc") # or an orange lamp makes breadcrumbs of the water
		drops.emission_energy_multiplier = 0.2
		drops.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_OBJECT_DITHER # right before the eyes a drop is as big as an enemy
		drops.distance_fade_min_distance = 0.5
		drops.distance_fade_max_distance = 2.0
		haze = Arena.shaded(Vents.VAPOUR, {swirls = Arena.Bits.swirls(), shine = Vector3(0.05, 0.085, 0.11)})
	var all := GPUParticles3D.new()
	all.process_material = moves[kind]
	if k.has("haze"):
		all.draw_pass_1 = QuadMesh.new()
		all.draw_pass_1.size = Vector2.ONE * 2
	else:
		all.draw_pass_1 = Arena.box_mesh(k.drop)
	all.material_override = drops if not k.has("haze") else haze
	all.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	all.amount = k.many
	all.lifetime = k.secs
	all.randomness = 1.0
	all.fixed_fps = 0
	all.emitting = false
	all.visibility_aabb = AABB(Vector3.ONE * -12, Vector3.ONE * 24)
	return all

# Every frame. arc: from the mouth to where the water ends. body: the first enemy in the water, as metres from the mouth, or INF.
func flows(arc: PackedVector3Array, press: float, clock: float, body: float) -> void:
	show()
	var long := 0.0
	for k in arc.size() - 1:
		long += arc[k].distance_to(arc[k + 1])
	var points := arc.duplicate()
	points.resize(48)
	var ink: ShaderMaterial = jet.material_override
	ink.set_shader_parameter("arc", points)
	ink.set_shader_parameter("last", arc.size() - 1)
	ink.set_shader_parameter("long_", maxf(long, 0.1))
	ink.set_shader_parameter("press", press)
	ink.set_shader_parameter("now", clock)
	ink.set_shader_parameter("cut", minf(body, 1e4))
	jet.visible = true

# Every step. hit: where the water ends, or {}. under: the floor below that place, or {}. body: [where, which way the water goes] of the first enemy in the water, or [].
func lands(hit: Dictionary, under: Dictionary, body: Array, press: float) -> void:
	var flat: bool = hit and absf(hit.normal.y) > 0.7
	goes("crown", hit != {}, press * (1.0 if not body else 0.45))
	goes("sheet", hit and not flat, press * (1.0 if not body else 0.5))
	goes("ring", flat, press * (1.0 if not body else 0.5))
	goes("patter", under and not flat, press)
	goes("body", not body.is_empty(), press)
	goes("foam", hit or body, press * (1.0 if not body else 0.2)) # the player still has to see the enemy
	goes("mist", hit or body, press * (1.0 if not body else 0.25))
	if hit:
		var n: Vector3 = hit.normal
		var back: Vector3 = (n + hit.way.bounce(n) * 0.55).normalized() # most of the water comes back the way a ball would
		sprays.crown.global_transform = Transform3D(upright(back), hit.position + n * 0.05)
		for kind: String in ["sheet", "ring"]:
			sprays[kind].global_transform = Transform3D(upright(n), hit.position + n * 0.035)
	if under:
		sprays.patter.global_transform = Transform3D(Basis(), under.position + Vector3.UP * 0.03)
	if body:
		sprays.body.global_transform = Transform3D(upright((Vector3.UP * 0.35 - body[1]).normalized()), body[0] - body[1] * 0.22)
	for kind: String in ["foam", "mist"]:
		sprays[kind].global_transform = sprays.body.global_transform if body else sprays.crown.global_transform

func goes(kind: String, on: bool, much: float) -> void:
	var one: GPUParticles3D = sprays[kind]
	one.emitting = on
	one.amount_ratio = clampf(much, 0.05, 1.0)

# No more water comes, and the last drops still fall.
func stops() -> void:
	jet.hide()
	for kind: String in sprays:
		sprays[kind].emitting = false

static func upright(up: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, up)) if up.y > -0.999 else Basis(Vector3.RIGHT, PI)

# For warmup.gd: everything there is, at once, in front of the player.
static func sample() -> Node3D:
	var all = new()
	all.top_level = false
	all.flows(PackedVector3Array([Vector3(0, 0.1, 0), Vector3(0, 0, -0.3), Vector3(0, -0.1, -0.6)]), 1.0, 0.0, INF)
	for kind: String in all.sprays:
		all.sprays[kind].emitting = true
	return all
