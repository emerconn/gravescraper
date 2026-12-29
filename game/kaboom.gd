extends RefCounted
# The KABOOM power-up: a nuke at the edge of the city. This file keeps the KABOOM's clock, and has the shader code that paints the KABOOM over
# everything outside. Nothing more is drawn for the KABOOM: the ring of fire and the wall of dust are only worked out where the player looks
# past the fire and the dust, in the shaders of the sky, the towers and the streets (city.gd).
# Seconds from picking the KABOOM up: 0.12 the flash is brightest, 1.0 the flash begins to fade, 0.8 the player's hand comes up (SHIELDS in
# fall.gd), and the wave sets off at the edge of the city and puts out the lights as the wave comes, 2 everything on the roof begins to tremble, 3.9 the air
# is sucked towards the wave, 4.4 the wave is at the edge of the player's roof, 5.3 at the other edge, 9 the wave is gone, 11 to 31 the lights come back
# on, 11 to 34 the sky fades. Where the wave meets the player everything happens at once: shockwave, bang, push and light. Nothing may get
# there before the wave, or the blow feels like three small blows instead of one big blow.

const Bolt := preload("res://game/bolt.gd")
const Burnt := preload("res://game/burnt.gd")
const Deaths := preload("res://game/deaths.gd")
const SWELL := 0.12
const FADES := 1.0
const SETS_OFF := 0.8
const TREMBLES := 2.0
const ARRIVES := 4.4 # at the edge of your roof
const CROSSES := 0.9 # and this long until the wave is on the other side: slow enough for the player to see the wave coming
const LEAVES := 9.0
const FASTEST := 140.0 # metres a second beyond that
const OVER := 34.0
const FAR := 640.0 # metres to where the KABOOM went off
const WAVE_FROM := 110.0 # the wave starts this far from there
const LIGHT := 0.24 # how high the light stands: what throws a shadow in the light has a place behind that is out of the wind
const GUSTS := {sucks = 0.55, after = 0.9, every = 0.09} # seconds before the wave gets to the player that dust flies towards the wave, seconds after the wave that rubble flies past, and how often
const BREAKS := 8 # crates on your roof, at most
const RETURNS := 8.6 # seconds after the wave got to the player, the wind blows back into the empty space, once
const TORCHES := 20 # how many can burn at once
const SCARRED := 0.12 # share of the furthest towers that each one leaves burnt out
const NOISE := """
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
"""
# Where a pixel is, for INV_PROJECTION_MATRIX: depth goes from 0 to 1, unlike the other two.
const DEPTH := """
vec4 on_screen(float depth_there, vec2 uv) {
	return vec4(uv * 2.0 - 1.0, depth_there, 1.0);
}
"""
# The shockwave: a thin wall of air so dense that the air bends what's behind the wall, in blocks, like thick glass bricks (smooth, the wall turned the
# fire into marble), with a white edge of mist where the wall runs over the floor and the walls. The shockwave is right at the front, so the player sees the shockwave cross the roof and the shockwave is the blow.
const AIR := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec2 middle;
uniform vec2 zero;
uniform float front;
uniform float street;
uniform float high;
uniform float clock;
uniform mat4 outside = mat4(1.0);
uniform mat4 inside = mat4(1.0);
varying vec3 at;
varying vec2 out_of;
""" + NOISE + DEPTH + """
void vertex() {
	float a = VERTEX.x * 0.5, r = front; // a piece of a circle around where the KABOOM went off
	vec2 to = normalize(middle - zero);
	vec2 way = vec2(to.x * cos(a) - to.y * sin(a), to.x * sin(a) + to.y * cos(a));
	at = vec3(zero.x + way.x * r, street + (VERTEX.y + 0.5) * high, zero.y + way.y * r);
	out_of = way;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * outside * vec4(at, 1.0);
}
void fragment() {
	vec3 to = at - (inside * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	float far = length(to);
	vec4 p = INV_PROJECTION_MATRIX * on_screen(texture(depth, SCREEN_UV).x, SCREEN_UV);
	float behind = length(p.xyz / p.w) - far; // how far beyond the shockwave is what the player sees through the shockwave
	float wide = clamp(far / 26.0, 0.25, 4.0);
	vec2 q = floor((vec2(dot(to.xz, vec2(-out_of.y, out_of.x)), to.y) / wide + 90.0) * 3.2) / 3.2; // from where the player is, or the shader would draw rings
	vec2 ripple = vec2(noise(q * 0.9 + vec2(clock * 3.0, 0.0)), noise(q * 0.9 + vec2(9.0, -clock * 4.0))) - 0.5;
	ripple += (vec2(noise(q * 2.7 + vec2(3.0, clock * 5.0)), noise(q * 2.7 + vec2(0.0, 40.0 + clock * 5.0))) - 0.5) * 0.4;
	float much = smoothstep(330.0, 90.0, far) * smoothstep(1.0, 0.75, (at.y - street) / high);
	float glances = 1.0 - abs(dot(to.xz / max(length(to.xz), 0.01), out_of)); // the player sees more of the shockwave when looking along the shockwave
	float close = smoothstep(26.0, 2.0, far);
	vec3 seen = to_screen(texture(screen, SCREEN_UV + (ripple * (0.07 + 0.09 * close) + vec2(0.0, 0.018)) * much).rgb);
	float rim = smoothstep(1.6 + far * 0.03, 0.0, behind) * step(0.0, behind);
	float mist = clamp(rim * (0.75 + ripple.x) + glances * glances * 0.55 + smoothstep(0.1, 0.5, ripple.y + 0.25 * close) * 0.16, 0.0, 0.92) * much;
	ALBEDO = mix(seen * (1.0 + 0.3 * much), vec3(1.0, 0.88, 0.76), mist);
	ALPHA = smoothstep(0.0, 0.15, much);
	ALBEDO = to_light(ALBEDO);
}
"""
# What you see lying on your back: everything twice, and blurred.
const DAZE := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float much = 0.0;
uniform float clock = 0.0;
uniform float lids = 1.0; // how far your eyes are open
uniform float twice = 0.0; // how far apart the two eyes see things
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	vec2 wide = vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) * much;
	vec2 swim = vec2(sin(clock * 2.3), cos(clock * 1.9)) * 0.022 * wide + vec2(0.021 * cos(clock * 0.9), 0.006 * sin(clock * 1.3)) * twice;
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785;
		sum += to_screen(texture(screen, SCREEN_UV + vec2(cos(a), sin(a)) * wide * (i % 2 == 0 ? 0.005 : 0.011) + (i < 4 ? swim : -swim)).rgb);
	}
	ALBEDO = sum / 8.0 * (1.0 - 0.75 * much * smoothstep(0.25, 0.75, distance(SCREEN_UV, vec2(0.5))));
	float slit = abs(SCREEN_UV.y - 0.5) * 2.0 + pow(abs(SCREEN_UV.x - 0.5) * 2.0, 2.0) * 0.35; // the lids meet in the middle
	ALBEDO *= smoothstep(lids * 1.7, lids * 1.7 - 0.3, slit);
	ALPHA = smoothstep(0.0, 0.1, max(much, (1.0 - lids) * 0.2));
	ALBEDO = to_light(ALBEDO);
}
"""
# Paints the wave over whatever is on the roof: the walls, the floor and everyone the wave has already passed.
const WASH := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
"""
const WASHES := """
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	vec4 at = INV_PROJECTION_MATRIX * on_screen(texture(depth, SCREEN_UV).x, SCREEN_UV);
	vec3 to = (INV_VIEW_MATRIX * vec4(at.xyz / at.w, 0.0)).xyz;
	float far = length(to);
	if (far > 70.0) { discard; } // the city paints the wave in the city's own shaders
	vec4 seen = wall(out_there(CAMERA_POSITION_WORLD), mat3(inside) * to / far, far);
	ALBEDO = seen.rgb / max(1.0 - seen.a, 0.001);
	ALPHA = 1.0 - seen.a;
	ALBEDO = to_light(ALBEDO);
}
"""
const LOOK := Bolt.LIGHT + """
uniform vec2 middle; // of our tower
uniform float street = -120.0;
uniform vec3 haze = vec3(0.1, 0.14, 0.17);
uniform float thick = 0.002; // the fog
uniform vec2 zero = vec2(0.0, -640.0); // where the KABOOM went off
uniform float glare = 0.0; // the flash
uniform float clock = 0.0;
uniform float fire = 0.0; // how much of the horizon burns
uniform float dust = 0.0; // what the wave leaves lying in the streets
uniform float front = 0.0; // how far the wave has come from there; 0 before the wave sets off
uniform float high = 160.0; // up to where the wave reaches
uniform float roof = 0.0; // how high your floor is
uniform float power = 1.0; // share of the blocks with lights on, behind the wave
uniform float power_was = 1.0; // and in front of the wave
uniform float scars = 0.0; // share of the furthest towers that burnt out
uniform vec2 yours; // where the player's floor is among all the towers: a crane may have carried the floor off
uniform mat4 outside = mat4(1.0); // where the city is while the player's floor leans (lean.gd), as the player sees the city from there
uniform mat4 inside = mat4(1.0); // and the way back
uniform vec2 cut = vec2(0.0, -1.0); // the side the enemies come from (rush.gd): the lights on the side go out from the horizon towards the player,
uniform vec2 cut_too = vec2(0.0); // and sometimes another one,
uniform float cuts = 0.0; // so far, 0 to 1
const float EDGE = 430.0; // how far away the ring of fire is

vec4 seen_at(vec3 p) { return outside * vec4(p, 1.0); }
vec3 out_there(vec3 p) { return (inside * vec4(p, 1.0)).xyz; }

// What the fire and the flash add to the sky and the haze that way.
vec3 blaze(vec3 d) {
	if (fire + glare < 0.001) { return vec3(0.0); }
	vec2 to = normalize(zero - middle);
	float side = dot(normalize(d.xz + vec2(0.0001)), to) * 0.5 + 0.5;
	float low = exp(-(sqrt(d.y * d.y + 0.015) - 0.12) * (d.y > 0.0 ? 3.6 : 1.8)); // without a sharp line at the horizon
	vec3 burning = mix(vec3(0.72, 0.26, 0.05), vec3(2.0, 0.86, 0.16), low * side * side) * low * (0.42 + 0.75 * side * side);
	float at_blast = max(dot(d, normalize(vec3(to.x, 0.06, to.y))), 0.0);
	vec3 white = vec3(5.0, 3.6, 2.0) * pow(at_blast, 9.0) + vec3(1.5, 0.85, 0.42) * low * (0.35 + 0.65 * side);
	return burning * fire + white * glare;
}
// How far along a line of sight a round wall is, or less than 0. From outside the wall the near side, from inside the far side.
float crosses(vec2 from, vec2 d, float r) {
	float a = dot(d, d), b = dot(from, d), c = dot(from, from) - r * r;
	float h = b * b - a * c;
	return h < 0.0 ? -1.0 : (-b + (c > 0.0 ? -sqrt(h) : sqrt(h))) / a;
}
// The ring of fire around the city, in blocks. Alpha is how much the ring hides.
vec4 ring(vec3 from, vec3 d, float far) {
	float t = crosses(from.xz - middle, d.xz, EDGE);
	if (t < 0.0 || t > far) { return vec4(0.0); }
	vec3 p = from + d * t;
	float side = dot(normalize(p.xz - middle), normalize(zero - middle)) * 0.5 + 0.5;
	vec2 cell = floor(vec2(atan(p.x - middle.x, p.z - middle.y) * EDGE, p.y - street) / 6.5);
	float tall = (7.0 + 40.0 * pow(noise(vec2(cell.x * 0.14, clock * 0.25)), 1.6)) * (0.55 + 0.75 * side * side) * fire;
	float heat = 1.0 - cell.y / max(tall, 0.1) + (noise(vec2(cell.x * 0.37, cell.y * 0.21 - clock * 1.5)) - 0.5) * 1.1;
	float smoke = smoothstep(-0.9, 0.0, heat) * step(0.35, noise(vec2(cell.x * 0.2, cell.y * 0.13 - clock * 0.5))) * fire;
	vec3 hot = heat > 0.8 ? vec3(3.2, 2.1, 0.8) : heat > 0.5 ? vec3(2.7, 1.2, 0.2) : heat > 0.22 ? vec3(1.7, 0.68, 0.08) : vec3(0.72, 0.27, 0.04);
	vec3 paint = heat > 0.0 ? hot : vec3(0.05, 0.022, 0.018);
	return vec4(mix(paint, haze + blaze(d), 1.0 - exp(-t * thick * 0.2)), heat > 0.0 ? 1.0 : smoke * 0.75);
}
// The wave: a round wall of dust with the fire behind the dust, a few layers deep. Over the player's roof the wave is six layers of flames, with
// soot between the layers and gaps to see the next layer through. Alpha is how much the player sees through all the layers.
vec4 wall(vec3 from, vec3 d, float far) {
	vec3 seen = vec3(0.0);
	float left = 1.0; // of what's behind the wave
	float near = 1.0 - smoothstep(22.0, 60.0, abs(front - distance(yours, zero)));
	int layers = near > 0.0 ? 6 : 3;
	for (int i = 0; i < layers; i++) {
		if (left < 0.04) { break; }
		float k = float(i);
		float t = crosses(from.xz - zero, d.xz, front - near * 1.2 - k * mix(10.0, 2.5, near));
		if (t < 0.0 || t > min(far, 900.0)) { continue; }
		vec3 p = from + d * t;
		float grain = exp2(clamp(floor(log2(t / 26.0)), -3.0, 2.0)) * 1.6; // finer when the wave is close
		vec2 q = (floor(vec2(atan(p.x - zero.x, p.z - zero.y) * 640.0, p.y - street) / grain + k * 0.5) + 0.5) * grain;
		float boil = noise(q * vec2(0.03, 0.036) + vec2(k * 7.0, -clock * 1.7)) * 0.5 + noise(q * 0.1 + vec2(k * 3.0, -clock * 2.9)) * 0.3 + noise(q * 0.33 + vec2(k, -clock * 5.0)) * 0.2;
		float body = 0.72 + 0.42 * noise(vec2(q.x * 0.016 + k * 5.0, clock * 0.6)) - q.y / high + (boil - 0.5) * 0.9;
		vec3 paint = mix(vec3(0.03, 0.016, 0.012), vec3(0.36, 0.17, 0.09), floor(smoothstep(0.2, 0.8, boil) * 7.0) / 6.0) * (0.45 + 0.75 * q.y / high);
		paint += vec3(1.45, 0.6, 0.1) * smoothstep(0.16, 0.0, body); // the light comes from behind
		paint += vec3(1.6, 0.68, 0.11) * smoothstep(0.66, 0.76, boil);
		float a = mix(0.6, 0.88, smoothstep(8.0, 45.0, t));
		if (near > 0.0) {
			float up = q.y - roof + street; // over your floor
			float tongue = noise(vec2(q.x * 0.34 + k * 11.0, q.y * 0.12 - clock * 7.0)); // taller than wide, and fast
			float lick = noise(vec2(q.x * 1.1 + k * 5.0, q.y * 0.4 - clock * 11.0));
			float heat = tongue * 0.85 + lick * 0.35 + boil * 0.75 - 0.79 - max(up, 0.0) / 60.0 - (i == 0 ? 0.14 : 0.0);
			float soot = noise(q * vec2(0.16, 0.13) + vec2(k * 5.0 + 3.0, -clock * 2.6)) - 0.52 + clamp(up, 0.0, 30.0) * 0.006;
			vec3 hot = heat > 0.42 ? vec3(3.0, 2.0, 0.8) : heat > 0.27 ? vec3(2.4, 1.1, 0.16) : heat > 0.13 ? vec3(1.6, 0.64, 0.06) : vec3(0.74, 0.28, 0.03);
			bool black = soot > heat;
			paint = mix(paint, black ? vec3(0.07, 0.03, 0.02) * (0.5 + boil) : hot, near);
			body = mix(body, max(heat, soot - 0.05), near);
			a = mix(a, black ? 0.62 : 0.9, near);
		}
		if (body > 0.0) {
			paint = mix(paint, haze + blaze(d), 1.0 - exp(-t * thick * 0.7));
			a *= smoothstep(0.0, 4.0, t) * (i < 3 ? 1.0 : near); // a body in the wave is a black shape
			seen += paint * a * left;
			left *= 1.0 - a;
		}
	}
	return vec4(seen, left);
}
// Everything between the player and what's there. The first 64 metres are the engine's own fog (city.gd).
vec3 through_air(vec3 color, vec3 from, vec3 d, float far) {
	if (far < 1e5) { // not the sky
		color = mix(color, haze + blaze(d) + lit_air(from, d, far), (1.0 - exp(-max(far - 64.0, 0.0) * thick)) * (1.0 - glare * 0.8));
	}
	if (fire > 0.01) {
		vec4 r = ring(from, d, far);
		color = mix(color, r.rgb, r.a);
	}
	if (front > 0.0 && front < 1500.0) {
		vec4 w = wall(from, d, far);
		color = color * w.a + w.rgb;
	}
	return color;
}
float passed(vec2 p) { return step(distance(p, zero), front); } // whether the wave has been there
// Whether the lights are on there. The lights go out all at once and come back block by block.
float lit(vec2 p) {
	vec2 q = p - middle;
	q = floor(sign(q) * max(abs(q) - 22.0, 0.0) / 54.0 + 0.5);
	vec2 block_way = normalize(q + vec2(0.001));
	float out_there = step(0.12 + 0.3 * hash(q * 2.7 + 1.9), max(dot(block_way, cut), dot(block_way, cut_too))) * step(1.0 - cuts * 1.3, length(q) / 9.0 + 0.25 * hash(q * 1.7 + 0.6));
	return step(0.02 + 0.96 * hash(q * 1.31 + 3.7), mix(power_was, power, passed(p))) * (1.0 - out_there * step(0.001, cuts));
}
"""

static var looks := {} # built once

var arena: Node3D
var since := 999.0 # seconds since the last one
var way := Vector3.FORWARD # from here to where the KABOOM went off
var middle := Vector3.ZERO
var clock := 0.0 # for what moves in the fire
var count := 0 # KABOOMs, so far
var starts := FAR # how far from there your roof begins and ends
var ends := FAR
var over_you := false
var met := INF # when the wave got to the player
var fragile := [] # crates that the wave will break
var bare := [] # and walls that face the fire: the wave eats into the walls (holes.gd)
var tinder := [] # and what the wave sets on fire (blaze.gd)
var draws_air := false
var ringing: Node
var roar: AudioStreamPlayer3D
var next_crackle := 0.0
var burning := [] # everyone and everything that does: [what, seconds left, for how long]
var light := OmniLight3D.new() # one light for all the fires
var had := 0.0 # how much was still burning when the last KABOOM went off
var glare := 0.0
var fire := 0.0
var dust := 0.0
var power := 1.0
var power_was := 1.0
var front := 0.0
var scars := 0.0
var murk := 0.0 # dust around you

static func bent(what: String) -> ShaderMaterial:
	if what not in looks:
		looks[what] = ShaderMaterial.new()
		looks[what].shader = Shader.new()
		looks[what].shader.code = {air = AIR, daze = DAZE, wash = WASH + NOISE + DEPTH + LOOK + WASHES}[what]
		looks[what].render_priority = -1 if what == "air" else 100 # the air draws what's behind the air again, so what the player sees through comes after
	return looks[what]

# Another KABOOM goes on from where the last KABOOM was. from: where a friend saw the KABOOM.
func begin(from: Variant = null) -> void:
	if since < ARRIVES + CROSSES + 1: # the same wave brings both
		return
	if fire < 0.02:
		clock = 0
		point(somewhere() if from == null else from)
	else: # you may have climbed on since
		point(way)
	had = fire
	since = 0
	count += 1
	over_you = false
	met = INF
	draws_air = false
	arena.hush(ringing)
	arena.player.neck.speed += Vector3(-1.1, 0.5, 0.4) # you flinch from the light
	fragile = arena.map.keys().filter(func(c: Vector2i) -> bool: return arena.map[c] == "c")
	fragile.shuffle()
	fragile = fragile.slice(0, BREAKS) if not arena.coop or arena.coop.leads() else [] # the others hear about each crate
	bare = []
	tinder = []
	var towards := Vector2i(signi(roundi(way.x)), 0) if absf(way.x) > absf(way.z) else Vector2i(0, signi(roundi(way.z)))
	if not arena.coop or arena.coop.leads():
		bare = arena.map.keys().filter(func(c: Vector2i) -> bool: return arena.map[c] == "#" and arena.map.get(c + towards, " ") != "#")
		bare.shuffle()
		tinder = arena.map.keys().filter(func(c: Vector2i) -> bool: return arena.blaze.what(c) != "" and (arena.map[c] != "#" or arena.map.get(c + towards, " ") != "#"))
		tinder.shuffle()
		tinder.resize(mini(tinder.size(), 14))
	for e in arena.get_tree().get_nodes_in_group("enemies"): # the enemies stop and look at the light, and then go on
		e.pacing = 0.0
		e.pacing_left = randf_range(0.9, 1.5)
		if randf() < 0.3:
			e.flinch = 1.0
			e.jolt += Vector3(0.4, randf_range(-0.4, 0.4), 0)

# The wave comes from there, and here is where the wave meets the player's roof and leaves the roof.
func point(to: Vector3) -> void:
	way = to
	starts = INF
	ends = 0
	for corner: Vector2i in [arena.area.position, arena.area.end, Vector2i(arena.area.position.x, arena.area.end.y), Vector2i(arena.area.end.x, arena.area.position.y)]:
		var far := gap(Vector3(corner.x, 0, corner.y) * arena.CELL)
		starts = minf(starts, far)
		ends = maxf(ends, far)

# How far the point is from where the KABOOM went off.
func gap(p: Vector3) -> float:
	var zero := middle + way * FAR
	return Vector2(p.x - zero.x, p.z - zero.z).length()

# Seconds until the wave gets there, less than 0 once the wave has.
func due(p: Vector3) -> float:
	return ARRIVES + (gap(p) - starts) / (ends - starts) * CROSSES - since if since < LEAVES else -99.0

# While every head turns to the light.
func stares() -> bool:
	return since < 1.3

# While the bodies are still flying.
func sweeping() -> bool:
	return since > ARRIVES and since < ARRIVES + CROSSES + 2

func step(delta: float) -> void:
	var before := since
	since += delta
	clock += delta
	if before < SWELL and since >= SWELL: # what would jump does so in the brightest light
		power_was = power
		power = 0
	glare = smoothstep(0, SWELL, since) * minf(exp((FADES - since) * 2.1), 1) if since < 6 else 0.0
	glare = maxf(glare, 0.9 * exp((met - since) * 9)) if since >= met and since < met + 1.5 else glare # and once more as the wave hits the player
	glare *= arena.hud.Settings.flashes()
	fire = maxf(smoothstep(SETS_OFF, ARRIVES, since), had) * (1 - smoothstep(11, OVER, since))
	var past := -due(arena.player.position)
	if before < 0.14 and since >= 0.14:
		arena.play("flinch")
	if before < TREMBLES and since >= TREMBLES:
		arena.play("forewarning", arena.player.camera.global_position + way * 3.5)
	if not over_you and not draws_air and past >= -GUSTS.sucks and since < LEAVES:
		draws_air = true
		arena.play("vacancy")
	if before < met + RETURNS - 0.88 and since >= met + RETURNS - 0.88:
		arena.play("backdraft", arena.player.position - way * 4)
	if before < SETS_OFF and since >= SETS_OFF:
		arena.play("sleeve")
		if not is_instance_valid(roar):
			roar = arena.sounds.play_on("firefront", arena.player.position)
	if is_instance_valid(roar):
		if since >= OVER:
			arena.hush(roar)
			roar = null
		else:
			# Follow the front past a moving listener. The fires beyond the roof die with the city glow.
			var swell := smoothstep(-2.45, 0, past) * (1 - smoothstep(0, 3.4, past)) if since < LEAVES else 0.0
			roar.position = arena.player.camera.global_position + way * clampf(-past * 13, -3, 3)
			roar.volume_db = roar.max_db + linear_to_db(maxf(0.001, 0.83 * swell * swell + 0.17 * fire))
			roar.pitch_scale = 0.61 + 0.49 * swell
	murk = smoothstep(-0.12, 0.05, past) * exp(-maxf(past, 0) * 2.3) if past < 5 else 0.0
	if since >= SWELL:
		power = smoothstep(11, 31, since)
		dust = 1 - smoothstep(10, 29, since)
		var u := (since - SETS_OFF) / (ARRIVES - SETS_OFF) # slower and slower, but the wave still seems to come faster and faster
		var over := (since - ARRIVES) / CROSSES
		front = WAVE_FROM if u < 0 else lerpf(WAVE_FROM, starts, u * (1.75 - 0.75 * u)) if u < 1 else lerpf(starts, ends, over) if over < 1 else ends + (over - 1) * CROSSES * FASTEST
		if since > LEAVES:
			front = 9999.0
	if (past > -GUSTS.sucks and past < GUSTS.after or returns() > 0.3) and int(before / GUSTS.every) != int(since / GUSTS.every):
		if past < GUSTS.after:
			gale(past < 0, 0.7 if past < 0 else 1.0)
		else:
			gale(true, 0.3)
	if before < ARRIVES and since >= ARRIVES:
		scars = minf(scars + SCARRED, 0.8)

# Where the light comes from. The ball of fire rises, so every shadow on the roof turns and draws in, until what lies in one is
# exactly what will be out of the wind.
func shines() -> Vector3:
	var u := 1 - smoothstep(0, 2.6, since)
	return (way + Vector3.UP * lerpf(LIGHT, 0.05, u * u)).rotated(Vector3.UP, u * 0.45)

# How hard the wind blows back, 0-1.
func returns() -> float:
	return exp(-pow((since - met - RETURNS) / 0.7, 2)) if since > met else 0.0

# The wave's light grows as the wave comes, 0-1, and is gone soon after the wave has passed.
func nears() -> float:
	var soon := due(arena.player.position)
	return smoothstep(2.2, 0.0, soon) * smoothstep(-1.2, -0.2, soon) if since < LEAVES else 0.0

# For the shaders.
func look() -> Dictionary:
	var zero := middle + way * FAR
	return {zero = Vector2(zero.x, zero.z), glare = glare, fire = fire, dust = dust, front = front, power = power, power_was = power_was, scars = scars, clock = clock}

# A direction in which the player can see the wave coming, and from which a wall to hide behind is near enough to get to in time.
func somewhere() -> Vector3:
	var ahead: Vector3 = (-arena.player.basis.z * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, randf_range(-0.5, 0.5))
	var from := Time.get_ticks_usec()
	var spots: Array = arena.ways.within(arena.player.position, 10.0)
	var best := ahead
	var least := INF
	for k in 9: # a little to the left, a little to the right, and further
		var try := ahead.rotated(Vector3.UP, (k + 1) / 2 * 0.2 * (1 if k % 2 else -1))
		if try.dot(-arena.player.basis.z) < 0.6: # hardly in view
			continue
		for spot: Array in spots:
			if spot[0] >= least:
				break
			if arena.ways.shelter(spot[1], try, false):
				least = spot[0]
				best = try
				break
		if least <= 6 or Time.get_ticks_usec() - from > 2500:
			break
	return best

# Rubble and dust shoot over the roof. The rubble and dust fly past walls and over walls, but never through a wall: there the rubble and dust burst.
# Just before that the air is sucked the other way.
func gale(sucked := false, big := 1.0) -> void:
	var me: Vector3 = arena.player.position
	var way := -self.way if sucked else self.way
	var across := way.cross(Vector3.UP)
	for k in 20:
		var high: float = [0.25, 0.8, 1.5, 2.4, 4.6][k % 5] + randf_range(-0.2, 0.4)
		var from := me + across * (k - 9.5 + randf_range(-0.5, 0.5)) * 1.3 + way * randf_range(6, 15) + Vector3.UP * high
		if high < arena.WALL_H and arena.map.get(arena.cell_of(from), " ") == "#": # in the middle of one
			continue
		var hit: Dictionary = arena.ray(from, from - way * 34, arena.WORLD)
		var free: float = from.distance_to(hit.position) if hit else 34.0
		if free < 1:
			continue
		var cloud := k % 4 == 0
		var b = arena.burst(from, Color(["7a5a42", "3a2f28", "241c18", "55402f"][k % 4]), 14 if cloud else 11, (0.32 if cloud else randf_range(0.08, 0.2)) * big)
		b.direction = -way
		b.spread = 2.5 if hit else 9.0 if high < 2 else 6.0
		b.slowest = 11 if cloud else 18
		b.fastest = 24 if cloud else 40
		b.smallest = 0.25
		b.gravity = 0.0
		if sucked:
			b.slowest *= 0.4
			b.fastest *= 0.45
		elif k % 3 == 0: # sparks among the rubble
			b.color = Color(["ff9a30", "ffc860", "ff5a14"][k / 3 % 3])
			b.shine = 3.0
			b.size = randf_range(0.05, 0.11)
			b.fastest = 46
		b.life = free / b.fastest
		if hit and k % 2 and not sucked:
			puff(hit.position, hit.normal, 12)
			arena.splat(hit.position, hit.normal, randf_range(1.2, 3.2), arena.SOOT, 1) # and the soot leaves the walls black

# The player feels the wave in the building before the wave is there: dust jumps off the floor, whatever lies about hops, and the player's gun rattles.
func tremble(much: float) -> void:
	var me: CharacterBody3D = arena.player
	me.shake = maxf(me.shake, much * 0.5)
	me.wrist.speed += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * much * 0.9
	me.arms.speed += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * much * 0.25
	if Engine.get_physics_frames() % 5:
		return
	for k in 7:
		var at := me.position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (7 if k else 2)
		if arena.map.get(arena.cell_of(at), " ") in "# ":
			continue
		var b = arena.burst(at + Vector3.UP * 0.03, Color(["8a7862", "5a4a3a", "a08a70"][k % 3]), 5, randf_range(0.03, 0.07))
		b.direction = Vector3.UP
		b.spread = 30
		b.slowest = 0.8 * much
		b.fastest = 3.2 * much
		b.gravity = -12.0
		b.smallest = 0.4
		b.life = 0.15 + 0.4 * much
	for g: RigidBody3D in arena.get_tree().get_nodes_in_group("gibs"):
		if randf() < 0.3 and not g.freeze and g.position.distance_to(me.position) < 9:
			g.apply_central_impulse(Vector3(randf_range(-0.4, 0.4), randf_range(0.7, 2.0), randf_range(-0.4, 0.4)) * g.mass * much)

func puff(at: Vector3, out: Vector3, many: int) -> void:
	var b = arena.burst(at + out * 0.1, Color("7a6552"), many, 0.13)
	b.direction = out + Vector3.UP * 0.5
	b.spread = 70
	b.slowest = 1.5
	b.fastest = 7
	b.damping = 6
	b.gravity = -3
	b.smallest = 0.3
	b.life = 0.8

# The wall the player is behind shakes, bits of the wall come down on the player and dust is knocked out of the wall.
func shed(at: Vector3) -> void:
	var across := way.cross(Vector3.UP)
	var top: float = arena.WALL_H if at.y - arena.player.position.y > 1.6 or arena.player.position.distance_to(at) > 2 else at.y - arena.player.position.y
	for k in 6:
		await arena.get_tree().create_timer(0.03 + k * 0.1, false).timeout
		arena.player.shake = maxf(arena.player.shake, 1.25 - k * 0.15)
		for n in 5:
			var spot := at + across * randf_range(-2.2, 2.2) - way * 0.1
			spot.y = arena.player.position.y + randf_range(0.5, 1.0) * top
			var b = arena.burst(spot, Color(["a08a70", "6a6258", "7a6552", "3a342c", "a08a70"][n]), 12, [0.07, 0.13, 0.1, 0.12, 0.09][n])
			b.direction = Vector3.UP * 0.3 - way
			b.spread = 65
			b.slowest = 0.5
			b.fastest = 3.4
			b.smallest = 0.3
			b.life = 1.0
			b.gravity = -11.0 if n % 2 else -4.0
			b.shrinks = n % 2 == 0

# Sixty times a second: the wave goes over the roof from one side to the other and takes along everybody the wave meets, one after the other.
func roll(delta: float) -> void:
	smoulder(delta)
	var soon := due(arena.player.position)
	if soon > 0 and since > TREMBLES and since < LEAVES:
		tremble(clampf(1 - soon / 3, 0.1, 1) ** 2)
	if since < ARRIVES - 0.3 or since > ARRIVES + CROSSES + 1:
		return
	var you: CharacterBody3D = arena.player
	if not over_you and due(you.position) <= 0:
		over_you = true
		met = since
		arena.Sfx.vacuum()
		arena.Sfx.muffle(0.0)
		arena.play("nuke") # the bang is the shockwave, so the player hears the bang when the shockwave hits the player and never before
		if you.leech: # off your face first
			you.leech.wave = count
			you.leech.swept(-way)
		for d in arena.get_tree().get_nodes_in_group("drones"):
			d.swept(-way)
		you.fall.struck(way)
		if arena.crane: # the floor swings away from the wave
			arena.lean.kick(-way, 20)
		var thrown: bool = you.fall.how == "down"
		if thrown: # the player's shape too
			Burnt.burns(arena, you.position, 1.05, shines())
		ringing = arena.play("ringing", null, 1.0 if thrown else 1.19, 0 if thrown else -8)
	var next: Node3D
	var least := 0.0
	for e in arena.get_tree().get_nodes_in_group("enemies"):
		if e.wave != count and due(e.position) <= least and (not arena.coop or arena.coop.mine(e) or not (e.boss or e.slams)): # one enemy each step: the blow is a lot of work. An enemy that survives the wave feels the wave once, not once for each player
			least = due(e.position)
			next = e
	for e in arena.get_tree().get_nodes_in_group("bodies"):
		if e.wave != count and due(e.position) <= 0:
			next = e if not next else next
	if next:
		next.wave = count
		if next.is_in_group("enemies") and next.kind not in ["crow", "leech", "floater", "gargoyle"]:
			Burnt.burns(arena, next.position, next.size, shines())
		next.swept(-way)
	else:
		for c: Vector2i in fragile:
			if due(arena.cell_center(c.x, c.y)) < -0.2: # not before the crate has shielded whatever is behind the crate
				fragile.erase(c)
				arena.smash(c, -way)
				break
		for c: Vector2i in tinder.duplicate():
			if due(arena.cell_center(c.x, c.y)) < -0.15:
				tinder.erase(c)
				if arena.blaze.leads():
					arena.blaze.catches(c, arena.blaze.spot(c) + way + Vector3.UP * 0.6, 0)
		for c: Vector2i in bare:
			if due(arena.cell_center(c.x, c.y)) < 0:
				bare.erase(c)
				arena.holes.shot(arena.cell_center(c.x, c.y) + way * 1.05 + Vector3.UP * (arena.floor_y(arena.wave) + randf_range(1.4, 3.4)), randf_range(0.5, 1.0), -way)
				break
	if arena.shell:
		arena.shell.sweep(due, -way)
	for g: RigidBody3D in arena.get_tree().get_nodes_in_group("gibs"):
		var ago := -due(g.position)
		if ago >= 0 and ago < delta and not g.freeze:
			g.apply_central_impulse((way * randf_range(-16, -8) + Vector3.UP * randf_range(2, 6)) * g.mass)
	if since < ARRIVES or since > ARRIVES + CROSSES:
		return
	for k in 3: # flames rolling along the floor
		var at := middle - way * (front - FAR)
		at += way.cross(Vector3.UP) * ((you.position - middle).dot(way.cross(Vector3.UP)) + randf_range(-17, 17))
		at.y = arena.floor_y(arena.wave) + 0.2
		if arena.map.get(Vector2i(floori(at.x / arena.CELL), floori(at.z / arena.CELL)), " ") in "# ":
			continue
		var b = arena.burst(at, Color(["ff5a10", "ffa030", "ff3808"][k]), 10, 0.4)
		b.shine = 2.4
		b.direction = Vector3.UP * 0.7 - way
		b.spread = 38
		b.slowest = 4
		b.fastest = 17
		b.gravity = 2.0
		b.smallest = 0.4
		b.life = 0.55
		b.shrinks = true

# --- Fire on everybody the wave met ---

func kindle(what: Node3D, secs: float) -> void:
	arena.play("ignite", what.position)
	burning.append([what, secs, secs])
	if burning.size() > TORCHES:
		burning.pop_front()

# Bodies burn with a trail of fire and smoke behind the body, then smoke, and then only glow. The nearest fire lights up what's around the body.
func smoulder(delta: float) -> void:
	# One bed of crackle from the closest body, even when the whole crowd catches.
	next_crackle -= delta
	var crackle := over_you and next_crackle <= 0
	var close := 16.0
	var ember := Vector3.ZERO
	var left := 0.0
	var nearest := INF
	var spot := Vector3.ZERO
	for burning_body: Array in burning.duplicate():
		if not is_instance_valid(burning_body[0]) or burning_body[0].is_queued_for_deletion() or burning_body[1] <= 0:
			burning.erase(burning_body)
			continue
		burning_body[1] -= delta
		var hot := clampf((burning_body[1] / burning_body[2] - 0.55) * 4, 0, 1) # flames for the first third
		var part: Variant = burning_body[0].pieces.pick_random() if "pieces" in burning_body[0] and burning_body[0].pieces else null
		var at: Vector3 = part.mesh.global_position if part and is_instance_valid(part.get("mesh")) else burning_body[0].position # the body may have lost the picked piece
		if randf() < delta * lerpf(2, 13, hot):
			flame(at, lerpf(0.07, 0.2, hot), randi_range(3, 4 + int(hot * 6)))
		var far := at.distance_to(arena.player.position)
		if crackle and far < close:
			close = far
			ember = at
			left = burning_body[1] / burning_body[2]
		if hot > 0 and far < nearest:
			nearest = far
			spot = at
	if left > 0:
		next_crackle = randf_range(0.48, 1.05)
		if since < met + 1.0 or not is_instance_valid(arena.blaze.roar):
			arena.play("embers", ember, 0.85 + left * 0.28, linear_to_db(left))
	light.light_energy = move_toward(light.light_energy, 3.5 if nearest < 25 else 0.0, delta * 9)
	light.visible = light.light_energy > 0.01
	if nearest < 25:
		light.position = light.position.lerp(spot + Vector3.UP * 0.5, 0.25) if light.position.distance_to(spot) < 8 else spot
	if since > ARRIVES + CROSSES + 2 and since < LEAVES * 2 and arena.get_tree().get_node_count_in_group("bodies") > arena.BODIES and Engine.get_physics_frames() % 9 == 0:
		var old: Node3D = arena.get_tree().get_first_node_in_group("bodies") # there were too many at once
		if old.parts:
			flame(old.parts[0].position, 0.12, 14)
			Deaths.rot_away(old)

# A lick of fire and the smoke above the fire.
func flame(at: Vector3, big: float, many: int) -> void:
	big = minf(big, at.distance_to(arena.player.camera.global_position) * 0.05) # right before the player's eyes the flame would hide everything
	var fire = arena.burst(at, [Color("ff7a18"), Color("ffb040"), Color("ff3c08")].pick_random(), many, big)
	fire.shine = 2.4
	var smoke = arena.burst(at + Vector3.UP * 0.2, Color("1c1816"), maxi(many / 2, 1), big)
	for b in [fire, smoke]:
		b.direction = Vector3.UP
		b.spread = 24
		b.slowest = 0.5
		b.fastest = 1.8
		b.gravity = 1.4
		b.life = 0.55 if b == fire else 1.3
		b.smallest = 0.4
		b.shrinks = true
