extends RefCounted
# The glass of an optic. The reticle isn't painted on the glass: like in a real optic the reticle is light that seems to come from far away along the
# barrel, so the reticle stays on what the player would hit, slides about in the glass as the gun moves, and is gone when the light leaves the glass. Sizes are the
# tangent of an angle, close to life: an EOTech's ring is 0.02 across. The scope magnifies only what's in the scope's glass.

const SCOPE := 1.65 # how much bigger things are in the scope
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
#ifdef SCOPED
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
#endif
uniform int kind; // 0 a dot, 1 a ring, 2 a scope
uniform vec2 aim = vec2(9.0); // where the barrel points; nowhere if the gun isn't in the player's hands
uniform float bigger;
varying vec2 middle; // where you see the middle of the glass
varying vec2 right; // the gun's right
varying float wide; // how big the player sees the glass
float noise(vec2 p) {
	return fract(sin(dot(floor(p), vec2(127.1, 311.7))) * 43758.5);
}
float line(vec2 p, vec2 a, vec2 b) {
	return length(p - a - (b - a) * clamp(dot(p - a, b - a) / dot(b - a, b - a), 0.0, 1.0));
}
void vertex() {
	vec3 m = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, r = (MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
	middle = m.xy / max(-m.z, 0.001);
	right = normalize(r.xy + vec2(0.0001, 0.0));
	wide = length((MODELVIEW_MATRIX * vec4(VERTEX.x, 0.0, 0.0, 0.0)).xyz) / max(-m.z, 0.001);
}
// How far p is from what glows.
float reticle(vec2 p) {
	float r = length(p);
	if (kind == 0) return r - 0.0025;
	if (kind == 1) {
		vec2 q = abs(p);
		float tick = max(abs(min(q.x, q.y)) - 0.0007, abs(max(q.x, q.y) - 0.0164) - 0.0025);
		return min(min(abs(r - 0.0139) - 0.0007, tick), r - 0.0012);
	}
	return min(line(p, vec2(0.0), vec2(0.0105, -0.0125)), line(p, vec2(0.0), vec2(-0.0105, -0.0125))) - 0.0015;
}
void fragment() {
	vec2 at = UV * vec2(2.0, -2.0) + vec2(-1.0, 1.0);
	float r = kind == 1 ? length(max(abs(at) - vec2(0.76, 0.7), 0.0) / vec2(0.24, 0.3)) : length(at);
	float px = fwidth(r);
	float inside = 1.0 - smoothstep(1.0 - px, 1.0, r);
	vec2 seen = VERTEX.xy / -VERTEX.z;
	vec2 d = seen - aim;
	vec2 off = (middle - aim) / wide; // the player's eye isn't quite behind the glass
	float dot_ = fwidth(seen.y) * 0.75;
	mat2 roll = mat2(vec2(right.x, -right.y), vec2(right.y, right.x));
	vec2 p = roll * d;
	float far = reticle(p);
	float core = 1.0 - smoothstep(-dot_, dot_, far);
	float halo = exp(-max(far, 0.0) / 0.0018) * 0.4 + exp(-max(far, 0.0) / 0.008) * 0.09;
	if (kind == 0) { // a bright light is never quite round to an eye
		float a = atan(p.y, p.x);
		halo += pow(abs(cos(a * 3.0 + 0.4)), 24.0) * exp(-length(p) / 0.0022) * 0.5;
	} else if (kind == 1) { // laser light is grainy, and the grain crawls
		float grain = noise(p * 1400.0 + floor(TIME * 24.0) * 7.0) * 0.6 + noise(seen * 900.0) * 0.4;
		core *= 0.62 + grain * 0.6;
		halo *= 0.8 + grain * 0.5;
	}
	// The other side of the glass reflects the reticle once more, faintly and out of focus, on the opposite side.
	float ghost = exp(-max(reticle(roll * (seen - middle * 2.0 + aim)), 0.0) / 0.0028) * 0.05;
	vec3 red = vec3(1.0, 0.035, 0.012);
	vec3 light = red * (halo + ghost) + mix(red, vec3(1.0, 0.42, 0.3), core * 0.45) * core;
	if (aim.x > 5.0) light = vec3(0.0);

	// Coated glass: the glass takes a little red away, and gives the red back at the edge. The reflected light slides over the glass as the gun moves.
	float slide = dot(at + off * 1.4, vec2(0.55, 0.83));
	float shine = smoothstep(0.2, 0.0, abs(slide - 0.42)) * 0.035 + smoothstep(0.06, 0.0, abs(slide - 0.08)) * 0.02;
	float dust = step(0.9965, noise(at * 46.0 + 3.0)) * 0.05 * noise(at * 46.0);
	vec3 glass = vec3(0.004, 0.02, 0.026) + vec3(0.5, 0.75, 1.0) * (shine + dust);
	float dark = 0.2;
	float rim = smoothstep(0.72, 1.0, r);
	glass += vec3(0.16, 0.012, 0.02) * rim * rim * smoothstep(-0.6, 0.9, -at.y + at.x * 0.4);
	float bevel = smoothstep(0.9, 0.96, r);
	dark = mix(dark, 0.85, bevel);
	glass = mix(glass, vec3(0.3, 0.42, 0.5) * smoothstep(0.1, 1.0, dot(at, vec2(-0.5, 0.8))) * 0.5, bevel);
	if (!FRONT_FACING) { // from the other end you see the coating
		glass += vec3(0.32, 0.03, 0.05) * (0.35 + shine * 9.0);
		dark = 0.75;
	}
#ifdef SCOPED
	vec2 flip = vec2(1.0, sign(dFdy(SCREEN_UV.y) * dFdy(seen.y)));
	vec2 to = d * 0.5 * abs(vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1])) * flip;
	float grow = 1.0 / bigger + 0.14 * pow(r, 5.0); // bent at the edge
	vec3 view = vec3(0.0);
	for (int i = 0; i < 3; i++) // where the colours come apart
		view[i] = to_screen(texture(screen, SCREEN_UV - to * (1.0 - grow * (1.0 + float(i - 1) * 0.007 * r * r))).rgb)[i];
	view *= vec3(0.93, 1.0, 0.98);
	// Etched in the glass, for further away: black, so the player loses the lines in the dark.
	float etched = line(p, vec2(0.0, -0.017), vec2(0.0, -0.074)) - 0.0004;
	for (int i = 0; i < 3; i++)
		etched = min(etched, line(p, vec2(-0.0072 + float(i) * 0.0016, -0.028 - float(i) * 0.013), vec2(0.0072 - float(i) * 0.0016, -0.028 - float(i) * 0.013)) - 0.0004);
	view *= 1.0 - 0.85 * (1.0 - smoothstep(-dot_, dot_, etched));
	view = view * (1.0 - core * 0.95) * (1.0 - min(halo, 1.0) * 0.5) + light + glass * 0.6;
	// The player's eye has to be right behind a scope. When the gun kicks, the scope's shadow swings in from the side.
	float shade = smoothstep(1.0, 0.82, r) * smoothstep(1.12, 0.78, length(at + off * 2.2));
	ALBEDO = view * shade * inside;
	ALPHA = inside;
#else
	ALBEDO = (glass + light) * inside;
	ALPHA = max(dark, max(core * 0.95, halo * 0.6)) * inside;
#endif
	ALBEDO = to_light(ALBEDO);
}
"""

static var looks := {}

# mine: in the player's hands, so the reticle glows; "aim" must be kept up to date. The scope only shows a picture while the player looks through the scope, because
# that takes a copy of the whole screen.
static func look(kind: String, mine: bool) -> ShaderMaterial:
	var key := [kind, mine]
	if key not in looks:
		var scoped := mine and kind == "acog"
		var shader := Shader.new()
		shader.code = LOOK.replace("render_mode", "#define SCOPED\nrender_mode") if scoped else LOOK
		for other: ShaderMaterial in looks.values(): # each has to be compiled only once
			if other.shader.code == shader.code:
				shader = other.shader
		looks[key] = ShaderMaterial.new()
		looks[key].shader = shader
		looks[key].set_shader_parameter("kind", ["dot", "holo", "acog"].find(kind))
		looks[key].set_shader_parameter("bigger", SCOPE)
	return looks[key]
