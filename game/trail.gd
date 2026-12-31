extends Trail3D
# The ribbon that something fast leaves in the air: a blade in a swing, an arrow, a rocket, a diving drone. The engine makes the ribbon (`Trail3D`),
# and the shader breaks the ribbon into square blocks, which go out one by one from the end and from the edges, so nothing about the ribbon is smooth. All ribbons share one
# material. The ribbon goes after `of` alone, on every machine, so friends see the ribbon of whatever friends see.
# A ribbon that nothing pulls along stands still, and the engine leaves the ribbon alone then. A ribbon that moves costs a small mesh for each frame.

const KINDS := { # how: which part of the shader. wide: metres, across: blocks from edge to edge, lasts: seconds, hot: how much the ribbon glows
	steel = {how = 0.0, wide = 0.2, across = 5.0, lasts = 0.24, paint = "c4dae6", hot = 1.35},
	fire = {how = 1.0, wide = 0.3, across = 5.0, lasts = 0.16, paint = "ff8a28", hot = 1.5},
	smoke = {how = 2.0, wide = 0.5, across = 7.0, lasts = 0.6, paint = "8c857c", hot = 0.0},
}
const SCYTHE := Vector3(-0.6, 0, -0.86) # near the tip of the scythe's blade, on the model. From the middle of the blade the ribbon went by close to the eyes and looked far too wide (the user)
const SWINGS := 5.5 # metres a second, seen by the holder of the blade: slower is no swing
const FRIENDS := 9.0 # and this for a friend, because no message says whether the friend swings the blade or only takes the blade out
const JUMPS := 14.0 # metres in one frame: whatever the ribbon goes after has been put somewhere else
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
#include "res://game/rift.gdshaderinc"
render_mode cull_disabled, shadows_disabled, vertex_lighting, specular_disabled;
instance uniform float how = 0.0;
instance uniform float across = 6.0;
instance uniform float along = 40.0; // blocks to a metre
instance uniform float hot = 1.5;
instance uniform vec3 paint = vec3(0.8);
instance uniform vec3 goes = vec3(0.0); // how far the holder of the blade walks while the ribbon lasts: the ribbon comes along, or would fly into the eyes of a player who runs
void vertex() { // CUSTOM0: which way the ribbon goes, and half as wide as the ribbon is
	mat3 turned = transpose(mat3(MODEL_MATRIX));
	VERTEX += turned * goes * (1.0 - COLOR.a);
	VERTEX += turned * riven((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	vec3 off = VERTEX + turned * (NODE_POSITION_WORLD - CAMERA_POSITION_WORLD);
	vec3 side = cross(off, CUSTOM0.xyz);
	if (dot(side, side) > 0.0) { // always broad side to the eyes, and thin right before the eyes
		side = normalize(side);
		VERTEX += side * CUSTOM0.w * smoothstep(0.2, 0.6, length(off));
		NORMAL = normalize(cross(CUSTOM0.xyz, side));
	}
}
void fragment() {
	vec2 at = vec2(UV.x * along, UV.y * across), cell = floor(at);
	float grain = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	float off = abs((cell.y + 0.5) / across * 2.0 - 1.0); // 0 in the middle, 1 at the edge
	vec2 turns = vec2(dFdx(at.x), dFdy(at.x)); // how much of the ribbon is left in the middle of this block, 1 at the blade and 0 at the end, or slanting lines would run through the blocks
	float left = COLOR.a - (fract(at.x) - 0.5) * dot(turns, vec2(dFdx(COLOR.a), dFdy(COLOR.a))) / max(dot(turns, turns), 1e-9);
	if (how > 1.5) { // smoke gets broader and full of holes
		if (off > 0.35 + (1.0 - left) * 1.1 || grain > left * 1.5 + 0.08) discard;
		ALBEDO = paint * (0.7 + 0.45 * grain);
		EMISSION = ALBEDO * 0.03;
	} else { // steel and fire get narrower, one row of blocks after the other, and break up
		if (off > left * 1.25 || grain > left * 2.2 + 0.1) discard;
		float heat = clamp(left * 1.15 - grain * 0.45 - off * 0.15, 0.0, 1.0);
		vec3 shine = paint * mix(0.1, 1.0, heat);
		if (how > 0.5) { // white, yellow, orange, black, as everywhere (bits.gd)
			shine = mix(vec3(0.6, 0.23, 0.02), vec3(1.0, 0.42, 0.03), smoothstep(0.3, 0.6, heat));
			shine = mix(shine, vec3(1.0, 0.72, 0.3), smoothstep(0.72, 0.97, heat)) * smoothstep(0.04, 0.35, heat);
		}
		ALBEDO = vec3(0.05, 0.043, 0.04);
		EMISSION = shine * mix(0.5, max(hot, 0.5), heat);
	}
	ALBEDO = to_light(ALBEDO);
	EMISSION = to_light(EMISSION);
}
"""

static var look: ShaderMaterial
static var fades: Gradient

var of: Node3D # what the ribbon goes after,
var at := Vector3.ZERO # and which point of that
var holder: Node3D # who swings the blade. Without a holder the ribbon is there from the first moment, and gone for good when `of` is gone
var asks: Callable
var was := Vector3.INF # where the blade was for the holder,
var stood := Vector3.ZERO # and where the holder was
var speed := 0.0
var over := 0 # 1: the arrow is stuck in something, and the ribbon gets there in this frame
var rest := 0.0 # seconds until there is nothing left to see
var sways := false # only the sample behind the loading screen

# Behind something that flies. more: what is different from KINDS.
static func behind(thing: Node3D, where: Vector3, kind: String, more := {}) -> Trail3D:
	var t := new()
	t.of = thing
	t.at = where
	t.suits(KINDS[kind].merged(more, true))
	return t

# Behind a blade in a player's hand, whenever the blade is swung. when: says whether the player swings the blade right now.
static func of_blade(thing: Node3D, where: Vector3, who: Node3D, when := Callable(), more := {}) -> Trail3D:
	var t := behind(thing, where, "steel", more)
	t.holder = who
	t.asks = when
	return t

func _init() -> void:
	if not look:
		look = ShaderMaterial.new()
		look.shader = Shader.new()
		look.shader.code = LOOK
		fades = Gradient.new()
		fades.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	process_priority = 90 # once everything is where the player sees everything
	top_level = true
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF # `_process` moves the ribbon. Inside the thrown scythe, which glides, the ribbon came from the middle of the world (notes/glide.md)
	emitting = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_mode = MATERIAL_MODE_CUSTOM
	material = look
	color_gradient = fades
	pin_uv = true # or the blocks would slide along the ribbon
	extra_cull_margin = 1.0
	hide()

func suits(s: Dictionary) -> void:
	width = s.wide
	lifetime = s.lasts
	min_section_length = clampf(s.wide * 0.5, 0.05, 0.6) # shorter pieces make a rounder curve, and a longer mesh
	for what: String in ["how", "across", "hot"]:
		set_instance_shader_parameter(what, s[what])
	set_instance_shader_parameter("along", s.get("along", s.across / s.wide)) # square blocks
	set_instance_shader_parameter("paint", Vector3(Color(s.paint).r, Color(s.paint).g, Color(s.paint).b))

func _process(delta: float) -> void:
	if sways:
		position.x = 60.0 * (Engine.get_process_frames() % 2)
		return
	var goes := over < 2 and is_instance_valid(of) and of.is_visible_in_tree()
	var to := (of.get_global_transform_interpolated() if not over and of.is_physics_interpolated() else of.global_transform) * at if goes else global_position # where the player sees the arrow (notes/glide.md), and at last where the arrow is stuck
	if over == 1:
		over = 2
	if goes and holder:
		goes = swings(to, delta)
	if goes:
		if not emitting or global_position.distance_to(to) > JUMPS:
			global_position = to
			emitting = false # and on again, or the ribbon would begin where the last one ended
			emitting = true
			show()
		var way := (to - global_position).normalized()
		if way: # the engine makes a ribbon thin that goes where the node's top is, so a drone that came straight down had a thread behind
			basis = Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT)
		global_position = to
		rest = lifetime
	elif visible or not holder and (over or not is_instance_valid(of)):
		emitting = false
		rest -= delta
		if rest < 0:
			hide()
			if not holder and (over or not is_instance_valid(of)): # a friend whose line is quiet is out of sight for a while, and the drone with the friend
				queue_free()

# Whether the blade is fast, for the holder: walking and turning round is no swing.
func swings(to: Vector3, delta: float) -> bool:
	if not is_instance_valid(holder) or not holder.is_inside_tree() or delta <= 0:
		return false
	var here := holder.global_transform.orthonormalized().affine_inverse() * to
	var fast := here.distance_to(was) / delta
	var walks := (holder.global_position - stood) / delta
	was = here
	stood = holder.global_position
	speed = lerpf(speed, fast if fast < 60 else 0.0, 1 - exp(-delta * 50)) # faster is only a blade that has just come into the hand
	var least := SWINGS if asks.is_valid() else FRIENDS
	if speed < (least * 0.6 if emitting else least) or asks.is_valid() and not asks.call():
		return false
	set_instance_shader_parameter("goes", walks.limit_length(12) * lifetime)
	return true

# The arrow is stuck, and pulls the ribbon no further.
func ends() -> void:
	over = maxi(over, 1)

# Drawn once behind the loading screen. The sample has to move: a ribbon that stands still has no mesh, and then four shaders were made when the player took the scythe.
static func sample() -> Trail3D:
	var t := new()
	t.top_level = false
	t.sways = true
	t.process_mode = PROCESS_MODE_ALWAYS
	t.emitting = true
	t.show()
	return t
