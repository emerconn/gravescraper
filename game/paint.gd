extends ShaderMaterial
# The one shader for everything solid in the world, with the names a StandardMaterial3D has, so whoever changes one of these needn't
# know. Each further shader costs the browser 50 to 600 ms, and everything that comes to lie on the world (light, blood, rain) has to
# go into all of them: so add to this one, and never make a second.
# What a floor or wall is laid out of comes from two pictures (laid.gd). Here it's only put where it belongs, each block with a sharp
# edge however near you are, and smaller ones fading into each other further off, so nothing crawls when you walk.

const Laid := preload("res://game/laid.gd")

const LOOK := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy_multiplier = 1.0;
uniform float metallic = 0.0;
uniform float roughness = 1.0;
uniform sampler2D laid : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white; // colour, and how rough
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black; // which way it slopes, how high it is and how much metal
uniform sampler2D about : filter_linear, repeat_enable, hint_default_transparent; // what stands near, a dot for each cell: walls, graves, puddles
uniform float wide = 0.0; // metres the pictures cover. 0: there are none
uniform float still = 1.0; // 1: they stay where they are in the world, 0: they go with what they're on
uniform float top = 0.0; // how high up a wall they start, in metres
uniform float grey = 1.0; // for pictures that are only as grey as this
uniform float wet = 0.0;
varying vec2 at;
varying flat vec3 right;
varying flat vec3 under;
varying flat float up;
const float BLOCK = 32.0; // to a metre

void vertex() {
	vec3 big = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 n = NORMAL, p = VERTEX * big + 0.37 * (big.yzx + big.zxy) * float(still < 0.5);
	mat3 turn = mat3(MODEL_MATRIX[0].xyz / big.x, MODEL_MATRIX[1].xyz / big.y, MODEL_MATRIX[2].xyz / big.z);
	if (still > 0.5) {
		n = turn * n;
		p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		turn = mat3(1.0);
	}
	vec3 a = abs(n);
	up = n.y;
	if (a.y >= max(a.x, a.z) - 0.01) {
		at = p.xz;
		right = vec3(1.0, 0.0, 0.0);
		under = vec3(0.0, 0.0, 1.0);
	} else if (a.x > a.z) {
		at = vec2(p.z, top - p.y);
		right = vec3(0.0, 0.0, 1.0);
		under = vec3(0.0, -1.0, 0.0);
	} else {
		at = vec2(p.x, top - p.y);
		right = vec3(1.0, 0.0, 0.0);
		under = vec3(0.0, -1.0, 0.0);
	}
	right = mat3(VIEW_MATRIX) * (turn * right);
	under = mat3(VIEW_MATRIX) * (turn * under);
}

void fragment() {
	vec3 paint = COLOR.rgb * albedo_color.rgb;
	float rough = roughness, metal = metallic;
	if (wide > 0.0) {
		// Blocks with sharp edges, however near: the picture is only smoothed over the width of a pixel.
		vec2 p = at * BLOCK, along = dFdx(p), down = dFdy(p), one = 1.0 / vec2(wide * BLOCK);
		vec2 edge = floor(p + 0.5);
		vec2 q = (edge + clamp((p - edge) / max(sqrt(along * along + down * down), vec2(0.0001)), -0.5, 0.5)) * one;
		vec4 skin = textureGrad(laid, q, along * one, down * one), form = textureGrad(relief, q, along * one, down * one);
		paint *= skin.rgb * grey;
		rough = skin.a;
		metal = form.a;
		vec2 slope = form.xy * 2.0 - 1.0;
		float high = form.z;
		if (up > 0.5) { // underfoot
			vec4 near = texture(about, at / 128.0);
			vec3 earth = vec3(0.14, 0.107, 0.075) * (0.6 + 0.6 * high);
			paint = mix(paint, earth, clamp((near.g - 0.32 - high * 0.35) * 7.0, 0.0, 1.0)); // dug out of a grave
			float dirt = clamp((near.r - 0.1 - high * 0.36) * 5.0, 0.0, 1.0) * 0.55; // it's never swept along the walls
			paint = mix(paint, vec3(0.06, 0.052, 0.042), dirt);
			rough = mix(rough, 1.0, dirt);
			metal *= 1.0 - dirt;
			float pool = wet * clamp((near.b - 0.3 - high * 0.42) * 24.0, 0.0, 1.0); // water stands in what lies low
			paint *= 1.0 - wet * 0.15 - pool * 0.3;
			rough = mix(rough * (1.0 - wet * 0.35), 0.17, pool);
			metal *= 1.0 - pool;
			slope *= 1.0 - pool * 0.7;
		} else { // broken off at the side of a slab, and in its own shade underneath
			paint *= up < -0.5 ? 0.55 : 1.0;
		}
		// NEXT: blood that stays (a map of the floor from above) goes here. It fills what lies low first: high is 0 at the bottom of a seam.
		NORMAL = normalize(NORMAL + (right * slope.x + under * slope.y) * 1.2);
	}
	ALBEDO = paint;
	EMISSION = emission.rgb * emission_energy_multiplier;
	METALLIC = metal;
	ROUGHNESS = rough;
	// NEXT: light of our own that stops at walls. IRRADIANCE = vec4(lit / shut, shut) adds it to the air's and takes that away where no sky is.
	// NEXT: a skyline to reflect. RADIANCE = vec4(what's seen along reflect(-VIEW, NORMAL), 1.0); the engine does roughness, metal and angle.
}
"""

static var one: Shader

# @export, or duplicate() forgets them
@export var albedo_color := Color.WHITE:
	set(v):
		albedo_color = v
		set_shader_parameter("albedo_color", v)
@export var emission := Color.BLACK:
	set(v):
		emission = v
		set_shader_parameter("emission", v)
@export var emission_energy_multiplier := 1.0:
	set(v):
		emission_energy_multiplier = v
		set_shader_parameter("emission_energy_multiplier", v)
@export var metallic := 0.0:
	set(v):
		metallic = v
		set_shader_parameter("metallic", v)
@export var roughness := 1.0:
	set(v):
		roughness = v
		set_shader_parameter("roughness", v)
@export var kind := "" # what it's laid out of, or nothing

func _init() -> void:
	if not one:
		one = Shader.new()
		one.code = LOOK
	shader = one

# A floor in its own colours. about: Laid.about, once it's known what stands on it.
static func ground(what: String, base: Color, line: Color, wet := 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = new()
	m.lay(what, base, line)
	m.set_shader_parameter("wet", wet)
	return m

# Something made of stone, brick or wood. top: how high it is, so that it begins with a whole one there.
static func wall(what: String, color: Color, top := 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = new()
	m.lay(what)
	m.albedo_color = color
	m.set_shader_parameter("top", top)
	return m

func lay(what: String, base := Laid.GREY, line := Laid.DARK) -> void:
	kind = what
	var made := Laid.pictures(what, base, line)
	set_shader_parameter("laid", made[0])
	set_shader_parameter("relief", made[1])
	set_shader_parameter("wide", made[0].get_width() * Laid.BLOCK)
	set_shader_parameter("grey", 1.0 if base != Laid.GREY else 1 / Laid.GREY.r)

# The same for something that moves: what it's made of goes with it.
func loose() -> ShaderMaterial:
	var m: ShaderMaterial = duplicate()
	m.set_shader_parameter("still", 0.0)
	return m
