extends ShaderMaterial
# The one shader for everything solid in the world, with the names a StandardMaterial3D has, so code that changes a Paint needn't
# know. Each further shader costs 50 to 600 ms the first time, and everything that comes to lie on the world (light, blood, rain) has to
# go into every shader: so add to this shader, and never make a second.
# What a floor or wall is laid out of comes from two pictures (laid.gd). Here the picture is only put in place, each block with a sharp
# edge however near the player is, and smaller blocks fading into each other further off, so nothing crawls when the player walks.

const Laid := preload("res://game/laid.gd")

const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
#include "res://game/around.gdshaderinc"
#include "res://game/seen.gdshaderinc"
#include "res://game/disco.gdshaderinc"
#include "res://game/rift.gdshaderinc"
render_mode ambient_light_disabled; // the engine would look for what each dot reflects, also on dry stone (reflections.gd)
uniform vec4 albedo_color = vec4(1.0);
uniform vec4 emission = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy_multiplier = 1.0;
uniform float metallic = 0.0;
uniform float roughness = 1.0;
uniform sampler2D laid : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white; // colour, and how rough
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black; // which way the block slopes, how high the block is, and how much metal, or of the block's own colour
uniform sampler2D about : filter_linear, repeat_enable, hint_default_transparent; // what stands near, a dot for each cell: walls, graves, puddles
uniform sampler2D blood : filter_linear, repeat_enable, hint_default_black; // this floor from above: how much blood lies there, how fresh the blood is, and how much water (pools.gd)
uniform float bled = 0.0; // 1: the floor the player is on
uniform float wide = 0.0; // blocks the pictures cover. 0: there are none
uniform float blocks = 32.0; // to a metre
uniform float still = 1.0; // 1: the blocks stay in place in the world, 0: the blocks go with the thing
uniform float top = 0.0; // how high up a wall the blocks start, in metres
uniform float grey = 1.0; // more than 1: for pictures that are only as grey as this number, because the colour comes from the thing under the picture
uniform float edge = 0.0; // metres of a box's edges that are worn
uniform float stands = 0.0; // 1: on a floor, so there's dirt at the foot
uniform float wet = 0.0;
uniform float flesh = 0.0; // 1: a body, and COLOR.a says which material the colour is of (tint.gd)
uniform float like = 0.0; // or `like` says the material, for something made of one material only
uniform float frost = 0.0; // 1: ice (ice.gd)
uniform float living = 0.0; // 1: THE BOWELS. The heart beats through the veins of floor, walls and organs (bowels.gd)
global uniform vec4 pulse_at; // where that heart is, and how strong the heart still beats
global uniform vec4 pulse; // how far the last two beats have run, how far the breath is, and how far around the heart everything is dead
uniform float glass = 0.0; // 1: a church window. The picture lies on the box once, and light comes through whatever isn't lead (stained.gd)
uniform float mirror = 0.0; // 1: a mirror ball with the lamps on (disco.gd)
uniform float forged = 0.0; // 1: a gun in small blocks, and each block says what the block is made of (forge.gd)
uniform vec4 muzzle = vec4(0.0, -1000.0, 0.0, 0.0); // of the gun in the player's hands, and how hot the muzzle is (grime.gd)
uniform vec3 barrel = vec3(0.0, 0.0, -1.0);
uniform vec3 been = vec3(0.0, 1.0, 0.0); // blood on the gun, how dry the blood is, and rain
uniform float clean = 0.0; // how much of the gun is like new, since a rag has wiped the gun (bench.gd)
uniform vec4 wiped = vec4(-1000.0, 1.0, 0.0, 1.25); // the rag at work: how far back from the muzzle the rag has come, how much blood the rag leaves, how much is like new behind the rag. And how near the gun has to be to show all that
uniform vec3 soiled = vec3(0.0); // blood on the player's clothes and boots, how dry the blood is, and a number that makes the stains of each piece different (limbs.gd)
varying vec3 spot; // where on the gun or on the piece of clothing, in metres
uniform vec4 pale = vec4(1.0); // this body's own skin,
uniform vec4 dyed = vec4(1.0); // and cloth
global uniform vec4 heart_at; // where the player's heart beats, and how dark everything has gone (sight.gd)
global uniform vec4 heart_rings; // how far the last two beats have run out, and how strong each ring is
global uniform vec4 quake; // a step of the giant (colossus.gd): from which side, a clock in seconds, and how strong
global uniform vec4 rain; // how much falls now, a clock in seconds, how wet everything under the sky is, and how much of that has dried under the next floor (rain.gd)
varying vec2 at;
varying vec2 in_face; // from the middle of this side of the box, in metres
varying flat vec2 half_face; // and how far that goes
varying flat vec3 right;
varying flat vec3 under;
varying flat float up;
varying float high_up;
varying vec3 lies_at; // where in the world, for light()
varying vec3 swayed; // how far this point is drawn from the point's own place (rift.gdshaderinc)
varying float reflects; // 1: water or fresh blood lies here, as flat as glass
const float PORE = 160.0; // blocks to a metre of skin

float rnd(vec2 c) {
	uvec2 k = uvec2(ivec2(c) + 4096);
	uint h = k.x * 1664525u ^ k.y * 1013904223u;
	h ^= h >> 15u;
	h *= 2246822519u;
	h ^= h >> 13u;
	return float(h & 65535u) / 65535.0;
}

// Rings in a puddle, made of blocks: a drop hits, and a ring runs out, sometimes with a smaller ring behind. c: which block. Which way the water leans there, and how strong the ring is.
// No two rings are alike (the user: "way too perfect"): how far, how fast and how strong a ring runs, whether a second ring follows, which way the ring is drawn out, how crooked and how broken the ring is.
vec3 rings(vec2 c) {
	vec3 all = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		vec2 g = c + float(i) * vec2(9.0, 13.0), cell = floor(g / 24.0); // one drop at a time in each cell of 75 cm, and two such nets over each other
		float mine = rnd(cell + float(i) * 57.0), clock = rain.y * (1.1 + 1.5 * mine) + mine * 9.0, k = fract(clock), n = mod(floor(clock), 997.0);
		float a = rnd(cell * 7.0 + vec2(n * 3.0, n)), b = fract(a * 57.0);
		vec2 off = mod(g, 24.0) - 9.0 - floor(6.0 * vec2(a, b));
		float d = fract(a * 223.0), e = fract(a * 397.0), wide_ = mix(2.6, 9.5, b * d + 0.25 * e), out_ = k * wide_;
		vec2 long_ = vec2(cos(e * 6.283), sin(e * 6.283));
		vec2 bent = off + long_ * dot(off, long_) * 0.5 * (d - 0.35);
		float far = length(bent) + 0.9 * smoothstep(1.5, 6.0, out_) * sin(3.7 * dot(bent, vec2(long_.y, -long_.x)) / max(length(bent), 1.0) + d * 6.283);
		float ring = (step(abs(far - out_), 0.4 + 0.4 * d) + 0.6 * step(abs(far - out_ + 2.0 + 1.6 * e), 0.6) * step(3.0, out_) * step(0.45, e)) * (1.0 - k * k) * (0.35 + 0.85 * fract(a * 611.0));
		ring *= step(rnd(c + n * 13.0), 1.0 - (0.15 + 0.6 * e) * k); // the ring breaks up on the way out
		ring += step(length(off), 1.0) * step(k, 0.12) * 1.8 * (0.4 + 0.8 * d);
		ring *= step(fract(a * 131.0), rain.x + 0.25);
		all += vec3(off / max(length(off), 0.5), 1.0) * ring;
	}
	return all;
}

//HOLES
void vertex() {
	//HOLE_OF
	vec3 big = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	mat3 turn = mat3(MODEL_MATRIX[0].xyz / big.x, MODEL_MATRIX[1].xyz / big.y, MODEL_MATRIX[2].xyz / big.z);
	vec3 p = VERTEX * big, world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, n = NORMAL;
	int which = all(lessThan(abs(abs(VERTEX) - 0.5), vec3(0.0001))) ? INSTANCE_ID : 0; // only a copy keeps the same number, and every copy is a copy of the box that is a metre wide (the place of the node is no help: for a copy the engine gives the place of the copy). For a single thing the number is the turn in which the engine draws the thing, and changes as soon as something else comes into view
	if (flesh > 0.5) { // however big the body is or swells, and not the same on every one of many small blocks
		p = big.x > 0.3 ? VERTEX : p + 0.37 * (big.yzx + big.zxy) + 0.137 * float(which % 512);
	}
	high_up = world.y;
	up = (turn * n).y;
	if (UV2.x > 0.0) { // one of many boxes in one mesh (merge in boxes.gd): the mesh says where on the box this point is
		in_face = UV * big.x;
		half_face = UV2 * big.x;
		at = in_face;
		right = TANGENT;
		under = BINORMAL;
	} else {
		if (still > 0.5) {
			n = turn * n;
		}
		vec3 a = abs(n);
		if (a.y >= max(a.x, a.z) - 0.01) {
			in_face = p.xz;
			at = world.xz;
			right = vec3(1.0, 0.0, 0.0);
			under = vec3(0.0, 0.0, 1.0);
		} else if (a.x > a.z) {
			in_face = vec2(p.z, -p.y);
			at = vec2(world.z, top - world.y);
			right = vec3(0.0, 0.0, 1.0);
			under = vec3(0.0, -1.0, 0.0);
		} else {
			in_face = vec2(p.x, -p.y);
			at = vec2(world.x, top - world.y);
			right = vec3(1.0, 0.0, 0.0);
			under = vec3(0.0, -1.0, 0.0);
		}
		half_face = UV2.x < 0.0 || edge == 0.0 && glass == 0.0 ? vec2(100.0) : abs(in_face); // every corner is as far from the middle. Less than 0: the mesh is no box
	}
	if (still < 0.5) {
		if (flesh > 0.5) {
			at = in_face;
		} else if (half_face.y > half_face.x + 0.0001 && glass == 0.0) { // along the box, as wood grows
			in_face = in_face.yx;
			half_face = half_face.yx;
			vec3 was = right;
			right = under;
			under = was;
		}
		vec2 other = fract(floor(half_face * 2000.0 + 0.3719) * vec2(0.01885, 0.04565) + NORMAL.y * 0.37 + float(which & 1023) * vec2(0.618, 0.755)); // no two the same, and the same however the thing is turned: with `up` the pattern jumped whenever something rocked. And 0.3719, because with 0.5 a box of 110.5 mm lay right between two patterns, and the eyeball on the slider jumped from the one to the other while the eyeball turned
		if (flesh < 0.5) {
			at = in_face + half_face + floor(other * wide) / blocks * step(glass, 0.0); // the first block begins at the box's corner
		}
		right = turn * right;
		under = turn * under;
	}
	right = mat3(VIEW_MATRIX) * right;
	under = mat3(VIEW_MATRIX) * under;
	spot = VERTEX;
	if (frost > 0.5 || forged > 0.5) {
		in_face = UV;
	}
	if (forged > 0.5) {
		half_face = UV2; // how the block looked when the gun was new (like_new in forge.gd)
	}
	swayed = vec3(0.0);
	if (rift.w > 0.5) {
		swayed = riven(world);
		VERTEX += inverse(mat3(MODEL_MATRIX)) * swayed;
	}
}

void fragment() {
	//HOLE_SEEN
	vec3 plain = NORMAL; // without the slopes of the blocks
	vec3 paint = COLOR.rgb * albedo_color.rgb;
	float rough = roughness, metal = metallic;
	vec3 glint = vec3(0.0), leans = vec3(0.0);
	vec2 off_middle = vec2(0.0); // from here to the middle of the block, in metres: on a floor the whole block reflects one thing (reflections.gd)
	reflects = 0.0;
	float soaked = 0.0, falls = 0.0; // by the rain, and how much rain falls there now
	if (rain.z > 0.0 && flesh < 0.5 && forged < 0.5) {
		vec3 lies = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz - swayed;
		falls = mix(1.0, texture(bounced, (lies.xz + (mat3(INV_VIEW_MATRIX) * NORMAL).xz * 0.6 + 32.0) / 128.0).a, step(abs(lies.y - bounce_at.y - 2.0), 3.0)); // only where the sky can be seen
		soaked = rain.z * smoothstep(0.4, 0.75, falls) * (1.0 - rain.w * step(lies.y, bounce_at.y + 5.95)); // the next floor is a roof (6 m up)
		falls = rain.x * smoothstep(0.8, 0.95, falls);
	}
	if (wide > 0.0) {
		// Blocks with sharp edges, however near: the picture is only smoothed over the width of a pixel.
		vec2 p = at * blocks, along = dFdx(p), down = dFdy(p), one = vec2(1.0 / wide), pixel = max(sqrt(along * along + down * down), vec2(0.0001));
		vec2 seam = floor(p + 0.5);
		vec2 q = (seam + clamp((p - seam) / pixel, -0.5, 0.5)) * one;
		vec4 skin = textureGrad(laid, q, along * one, down * one), form = textureGrad(relief, q, along * one, down * one);
		vec2 slope = form.xy * 2.0 - 1.0;
		float high = form.z;
		if (grey > 1.0) { // laid over something that has a colour
			paint = mix(paint * skin.rgb * grey, skin.rgb, form.a);
			rough = clamp(roughness * skin.a * 1.2, 0.05, 1.0);
			metal *= 1.0 - form.a;
			if (edge > 0.0) {
				vec2 off = half_face - abs(in_face);
				float to_edge = min(off.x, off.y), wide_ = min(edge, min(half_face.x, half_face.y) * 0.18), dot_ = max(pixel.x, pixel.y) / blocks;
				float worn = clamp((wide_ * (0.35 + 1.1 * high) - to_edge) / dot_ + 0.5, 0.0, 1.0) * clamp(wide_ / dot_, 0.0, 1.0);
				paint *= 1.0 + worn * mix(0.32, 0.85, metallic); // rubbed bare
				rough *= 1.0 - worn * 0.25;
				slope += (off.x < off.y ? vec2(sign(in_face.x), 0.0) : vec2(0.0, sign(in_face.y))) * worn * 0.5; // and round, so the edge catches the light
			}
			if (stands > 0.5 && abs(up) < 0.5) { // splashed and kicked, all along the floor
				float foot = mod(high_up + 0.03, 6.0);
				float dirt = clamp((0.62 - foot) * 1.7 - high * 0.55, 0.0, 1.0) * 0.6;
				paint = mix(paint, vec3(0.06, 0.052, 0.042), dirt);
				rough = mix(rough, 1.0, dirt);
				metal *= 1.0 - dirt;
			}
			paint *= 1.0 - 0.3 * soaked;
			rough *= 1.0 - 0.5 * soaked;
			if (soaked > 0.2 && still > 0.5 && abs(up) < 0.5) { // water runs down the walls, in threads of blocks
				float thread = rnd(vec2(floor(p.x), 7.0)), down_ = fract(floor(p.y) / 96.0 - rain.y * (0.25 + 0.5 * thread) + thread * 31.0);
				float runs = step(0.62, thread) * step(0.8, down_) * soaked;
				rough = mix(rough, 0.12, runs);
				paint = mix(paint, paint * 0.55 + vec3(0.09, 0.115, 0.13) * smoothstep(0.95, 1.0, down_), runs);
			}
		} else {
			paint *= skin.rgb;
			rough = skin.a;
			metal = form.a;
			if (up > 0.5) { // underfoot
				vec4 near = texture(about, at / 128.0);
				vec3 earth = vec3(0.14, 0.107, 0.075) * (0.6 + 0.6 * high);
				paint = mix(paint, earth, clamp((near.g - 0.32 - high * 0.35) * 7.0, 0.0, 1.0)); // dug out of a grave
				float dirt = clamp((near.r - 0.1 - high * 0.36) * 5.0, 0.0, 1.0) * 0.55; // dirt is never swept along the walls
				paint = mix(paint, vec3(0.06, 0.052, 0.042), dirt);
				rough = mix(rough, 1.0, dirt);
				metal *= 1.0 - dirt;
				float wet_ = max(wet, soaked);
				float pool = wet_ * clamp((near.b - 0.12 - high * 0.42) * 24.0, 0.0, 1.0); // water stands in what lies low
				if (bled > 0.5) { // and where a fire hose has been
					float water = texture(blood, (at + 32.0) / 128.0).b;
					wet_ = max(wet_, clamp(water * 5.0, 0.0, 1.0));
					pool = max(pool, clamp((water - 0.1 - high * 0.3) * 14.0, 0.0, 1.0));
				}
				paint *= 1.0 - wet_ * 0.15 - pool * 0.3;
				rough = mix(rough * (1.0 - wet_ * 0.45), 0.08, pool);
				metal *= 1.0 - pool;
				slope *= 1.0 - pool;
				reflects = pool;
				falls *= pool * clamp(1.6 - max(pixel.x, pixel.y), 0.0, 1.0); // too small to see far away
				if (falls > 0.02) {
					vec3 ring = rings(floor(p)) * falls;
					slope += ring.xy * 0.45;
					paint += vec3(0.3, 0.36, 0.4) * min(ring.z, 1.0);
					glint = vec3(0.1, 0.135, 0.15) * min(ring.z, 1.0); // a little light, as the drops have, or nobody sees a ring on a dark floor
				}
				if (quake.w > 0.004 && pool > 0.0) { // the water shivers in rings that run in from the rims
					vec2 cell = floor(p / 40.0), mid = mod(floor(p), 40.0) - 20.0 + 7.0 * (vec2(rnd(cell), rnd(cell + 9.0)) - 0.5);
					float far_in = length(mid), wave = sin(far_in * 0.85 + quake.z * 34.0) * quake.w * smoothstep(24.0, 12.0, far_in) * clamp(1.6 - max(pixel.x, pixel.y), 0.0, 1.0);
					slope += mid / max(far_in, 0.5) * wave * 0.5 * pool;
					glint += vec3(0.11, 0.14, 0.155) * max(wave, 0.0) * pool;
				}
				if (bled > 0.5) { // the seams fill first, then the hollows, and in a pool the stones are gone
					float small = clamp(max(pixel.x, pixel.y) * 1.2 - 0.4, 0.0, 1.0); // blocks smaller than a pixel
					vec2 mine = floor(p) + 0.5;
					vec4 lies = texture(blood, (mix(mine, p, small) / blocks + 32.0) / 128.0);
					float grain = mix(rnd(mine), 0.5, small);
					float deep = lies.r - 0.06 - high * 0.2 - grain * 0.12;
					float there = clamp(deep * 40.0 + 0.5, 0.0, 1.0);
					float old = clamp(1.0 - lies.g + (0.14 - deep) * 1.6 * (1.0 - lies.g * 0.6), 0.0, 1.0); // dry from the edges on
					vec3 red = mix(mix(vec3(0.5, 0.002, 0.004), vec3(0.3, 0.0, 0.004), clamp(deep * 2.0, 0.0, 1.0)), vec3(0.13, 0.024, 0.014), old) * (0.75 + 0.5 * grain);
					paint = mix(paint, red, there);
					glint = glint * (1.0 - there) + red * there * mix(0.12, 0.03, old); // or on a dark floor blood would be black, and blood is the strongest red there is
					rough = mix(rough, mix(0.1, 0.8, old), there);
					metal *= 1.0 - there;
					slope *= 1.0 - there * (1.0 - old) * clamp(deep * 7.0, 0.0, 1.0);
					reflects = max(reflects * (1.0 - there), there * (1.0 - old) * clamp(deep * 7.0, 0.0, 1.0));
				}
				SPECULAR = 0.5 + 0.5 * reflects;
				if (rough < 0.7) {
					float whole = (1.0 - reflects) * clamp(2.0 - max(pixel.x, pixel.y) * 2.0, 0.0, 1.0); // not in water, and not where a block is hardly bigger than a pixel
					vec2 middle = floor(p) + 0.5;
					off_middle = (middle / blocks - at) * whole;
					leans = vec3((textureLod(relief, middle * one, 0.0).xy * 2.0 - 1.0 - slope) * whole, 0.0);
				}
			} else if (up < -0.5) { // in the shade of the box
				paint *= 0.55;
			}
		}
		if (living > 0.5) {
			vec3 lies = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz - swayed;
			float far = distance(lies, pulse_at.xyz), dead = smoothstep(0.0, 1.5, pulse.w - far), vein = form.a * (1.0 - reflects);
			vec2 late = pulse.xy - far;
			vec2 runs = step(vec2(0.0), late) * exp(-late * 0.75);
			float beat = (runs.x + runs.y * 0.7) * exp(-far * 0.03) * pulse_at.w * (1.0 - dead);
			metal = 0.0;
			vec2 waves = vec2(dot(lies.xz, vec2(1.1, 0.5)) + lies.y * 0.9, dot(lies.xz, vec2(-0.5, 1.3)) + lies.y * 0.6) - pulse.z * vec2(1.0, 0.8); // floor and walls breathe: a swell runs under the skin, and the light of the lamps slides over the swell
			slope += (vec2(cos(waves.x), cos(waves.y)) * 0.13 + 0.16 * vec2(cos(waves.x * 3.1), cos(waves.y * 2.7)) * beat) * max(1.0 - dead, 0.0);
			paint *= 1.0 + 0.35 * beat;
			paint = mix(paint, vec3(dot(paint, vec3(0.3, 0.5, 0.2))) * vec3(0.78, 0.84, 0.86), dead * 0.88);
			rough = mix(rough, 0.75, dead * 0.7);
			glint += vein * (beat * vec3(1.0, 0.44, 0.13) * 0.75 + vec3(0.035, 0.012, 0.02) * pulse_at.w * (1.0 - dead)); // as when a lamp shines through a hand
		}
		leans = NORMAL + (right * (slope.x + leans.x) + under * (slope.y + leans.y)) * 1.2;
		NORMAL = normalize(NORMAL + (right * slope.x + under * slope.y) * 1.2);
	}
	vec3 shine = emission.rgb * emission_energy_multiplier + glint;
	if (living > 0.5) { // the heart glows through the meat, and not like paint: brighter where the meat is thin, and less at the sides
		shine = emission.rgb * emission_energy_multiplier * (0.25 + 3.4 * dot(paint, vec3(0.34))) * (0.3 + 0.7 * pow(max(dot(NORMAL, VIEW), 0.0), 1.5)) + glint;
	}
	if (glass > 0.0) { // light from outside: clouds go by before the moon, and a bolt out there lights every pane
		shine = paint * (emission_energy_multiplier * (0.84 + 0.16 * sin(rain.y * 0.5 + high_up) * sin(rain.y * 0.19 + 1.3)) + dot(air_light.rgb, vec3(1.2)));
	}
	if (forged > 0.5) {
		paint *= COLOR.rgb; // written as the player sees the colour, or there would be only three kinds of black
		metal = max(in_face.x, 0.0); // less than 0: how much the block glows
		rough = in_face.y;
		shine += paint * max(-in_face.x, 0.0);
		float close = 1.0 - smoothstep(wiped.w, wiped.w + 0.3, length(VERTEX)); // what's in your hands, and not what hangs on a wall
		if (close > 0.01) {
			vec3 c = floor((spot - NORMAL * 0.0001) / 0.006); // a block of the gun
			float a = rnd(c.xy + c.z * 17.0), b = rnd(c.yz * 3.0 + c.x * 29.0 + 5.0);
			vec3 here = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, off = here - muzzle.xyz;
			float back = -dot(off, barrel), beside = length(off + barrel * back);
			bool under_rag = back < wiped.x + (a - 0.5) * 0.07; // the rag has been there
			float shiny = under_rag ? wiped.z : clean;
			if (half_face.x < -1.5 && fract(a * 7.3 + b * 3.1) * 0.98 + 0.01 < shiny) { // like new, block by block. The wear comes back the same way
				vec2 code = -half_face - 1.5;
				vec3 first = vec3(floor(code.x / 256.0), mod(code.x, 256.0), floor(code.y / 256.0)) / 255.0;
				paint = mix(paint, albedo_color.rgb * first * first, close);
				rough = mix(rough, mod(code.y, 256.0) / 255.0, close);
			}
			if (been.z > 0.01) { // rain: darker, and drops that come and go
				float drop = step(1.0 - 0.13 * been.z, rnd(c.xz + c.y * 13.0 + floor(TIME * 0.6 + a * 7.0) * 3.0));
				paint *= 1.0 - 0.28 * been.z * close;
				rough = mix(rough, 0.16, 0.7 * been.z * close);
				if (drop > 0.5) {
					rough = 0.04;
					metal = max(metal, 0.6);
					paint = mix(paint, vec3(0.5, 0.58, 0.64), 0.55 * close);
					shine += vec3(0.05, 0.065, 0.075) * close;
				}
			}
			float cloud = 0.5 + 0.5 * sin(c.x * 0.23 + sin(c.z * 0.15) * 2.2) * sin(c.y * 0.29 + c.z * 0.12 + 1.3);
			if (cloud * 0.6 + a * 0.4 < been.x * (under_rag ? wiped.y : 1.0) * close * (1.12 - 0.5 * smoothstep(0.0, 0.6, back))) { // blood, most of the blood in front
				paint = mix(vec3(0.46, 0.004, 0.004), vec3(0.14, 0.022, 0.014), been.y) * (0.65 + 0.6 * b);
				metal = 0.0;
				rough = mix(0.14, 0.85, been.y);
			}
			float hot = muzzle.w * exp(-max(back, 0.0) / (0.05 + 0.27 * muzzle.w)) * step(-0.05, back) * (1.0 - smoothstep(0.045, 0.1, beside)) * (0.78 + 0.44 * b) * (metal > 0.2 ? 1.0 : 0.25);
			vec3 ember = mix(vec3(0.55, 0.015, 0.0), vec3(1.0, 0.27, 0.02), smoothstep(0.2, 0.5, hot));
			shine += mix(ember, vec3(1.0, 0.74, 0.34), smoothstep(0.6, 0.95, hot)) * hot * hot * 2.6 * close;
		}
	}
	if (soiled.x > 0.004) { // blood soaks into cloth in patches, with drops all around
		vec3 c = floor((spot + 0.0037) / 0.0095);
		float a = rnd(c.xy + c.z * 17.0 + soiled.z), b = rnd(c.yz * 3.0 + c.x * 29.0 + 5.0);
		vec3 w = c + soiled.z * 7.0;
		float cloud = 0.5 + 0.25 * (sin(w.x * 0.41 + sin(w.z * 0.27) * 2.1) * sin(w.y * 0.37 + w.z * 0.19 + 1.3) + sin(w.y * 0.83 + w.x * 0.61) * sin(w.z * 0.71 - w.x * 0.33));
		if (cloud * 0.8 + a * 0.2 < soiled.x * 0.95 || a > 1.0 - soiled.x * 0.16) {
			paint = mix(vec3(0.36, 0.004, 0.004), vec3(0.11, 0.018, 0.012), soiled.y) * (0.6 + 0.7 * b);
			metal = 0.0;
			rough = mix(0.22, 0.9, soiled.y);
		}
	}
	if (flesh > 0.5) {
		vec2 p = at * PORE, c = floor(p), q = c / PORE;
		float far = clamp(length(fwidth(p)) * 0.75 - 0.3, 0.0, 1.0); // too small to see from there
		float a = mix(rnd(c), 0.5, far), of = like > 0.0 ? like : COLOR.a;
		if (of > 0.87) { // cloth, leather, hair: threads
			paint *= dyed.rgb * (0.86 + 0.24 * a) * (1.0 + (mod(c.x + c.y, 2.0) - 0.5) * 0.09 * (1.0 - far)) * (1.0 - 0.1 * wet);
			rough = 0.93 - wet * (0.32 + 0.2 * a); // soaked with rain
		} else if (of > 0.62) { // skin: pores, and veins that come up in places
			float vein = abs(sin(q.x * 21.0 + sin(q.y * 29.0) * 1.5 + sin(q.y * 13.0 + q.x * 8.0) * 1.9));
			float here = smoothstep(-0.05, 0.3, sin(q.x * 8.0 + 1.3) * sin(q.y * 7.0 + 0.4));
			paint *= pale.rgb * (0.9 + 0.17 * a - 0.22 * step(0.95, a));
			paint = mix(paint, paint * vec3(0.52, 0.42, 0.66), (1.0 - smoothstep(0.05, 0.16, vein)) * here * 0.85);
			rough = 0.62 - 0.2 * a - wet * 0.26; // rain runs down the skin
			NORMAL = normalize(NORMAL + (right * (a - 0.5) + under * (fract(a * 37.0) - 0.5)) * (0.12 + 0.2 * wet) * (1.0 - far));
		} else if (of > 0.37) { // wet: clots, and the flesh glistens
			vec2 lump = floor((c + 2.0 * vec2(sin(c.y * 0.9), sin(c.x * 1.3))) / 3.0); // clots, each as big as three pores or so
			float b = mix(rnd(lump + 71.0), 0.5, far);
			paint *= 0.52 + 0.45 * a + 0.55 * b * b;
			float bleeds = 1.0 - smoothstep(0.36, 0.5, paint.g / max(paint.r, 0.001)); // brains don't
			paint *= mix(vec3(1.0), vec3(1.5, 0.45, 0.45), bleeds); // only red, and so is what shines on the flesh, or a lamp makes rust of the red
			metal = 0.6 * bleeds;
			rough = 0.2 + 0.26 * b + 0.06 * a;
			SPECULAR = 0.6;
			vec2 slope = (vec2(b, fract(b * 57.0)) - 0.5) * 0.42 + (vec2(a, fract(a * 37.0)) - 0.5) * 0.07;
			NORMAL = normalize(NORMAL + (right * slope.x + under * slope.y) * (1.0 - far));
		} else if (of > 0.17) { // bone: cracks, and what stuck in the cracks
			float crack = abs(sin(q.x * 47.0 + sin(q.y * 61.0) * 1.3));
			paint *= 0.88 + 0.2 * a;
			paint = mix(paint, paint * vec3(0.5, 0.3, 0.24), (1.0 - smoothstep(0.04, 0.14, crack)) * 0.8 * (1.0 - far * 0.6));
			rough = 0.5;
		} else { // the block glows without a lamp
			paint *= 0.75 + 0.5 * a;
			shine = max(shine, paint * 0.85);
		}
		// What's done to a body shows in how the body glows: fire is only in the cracks, and blue is ice.
		if ((emission.r + emission.b) * emission_energy_multiplier > 0.01) {
			float line = abs(sin(q.x * 33.0 + sin(q.y * 23.0) * 2.1) * sin(q.y * 35.0 + sin(q.x * 19.0) * 1.7));
			float ice = smoothstep(0.05, 0.42, (emission.b - emission.r) * emission_energy_multiplier);
			if (emission.r > 0.7 && emission.g < 0.15) { // the body was hit, and the hit shines through skin more than through cloth
				shine *= 0.45 + 2.4 * dot(paint, vec3(0.34));
			} else if (emission.r > 0.7 && emission.b < 0.1 && emission.g > 0.2) {
				float where = smoothstep(-0.35, 0.45, sin(q.x * 9.0 + 2.0) * sin(q.y * 7.0 + q.x * 3.0));
				shine *= mix(0.2 + 3.2 * (1.0 - smoothstep(0.0, 0.08 + 0.2 * where, line)) * (0.3 + 0.7 * where) * (0.5 + a), 0.9, far * 0.7);
			} else if (ice > 0.0) {
				float facet = rnd(floor((c + 1.5 * a) / 7.0) + 13.0), split = 1.0 - smoothstep(0.0, 0.07, line);
				paint = mix(paint, vec3(0.4, 0.62, 0.78) * (0.55 + 0.5 * facet + 0.12 * a), ice * 0.72);
				paint = mix(paint, vec3(0.86, 0.95, 1.0), split * ice * 0.75 * (1.0 - far * 0.7));
				rough = mix(rough, 0.1 + 0.12 * a, ice);
				SPECULAR = mix(0.5, 0.95, ice);
				vec2 tilt = vec2(facet, fract(facet * 57.0)) - 0.5;
				NORMAL = normalize(NORMAL + (right * tilt.x + under * tilt.y) * 0.7 * ice * (1.0 - far));
				shine *= 1.0 - 0.72 * ice;
			}
		}
	}
	if (frost > 0.5) { // plates of ice. The player looks into the ice: what's in there moves against the surface when the player does. in_face: which plate, and how far from the plate's edge
		vec2 slant = vec2(dot(VIEW, right), dot(VIEW, under)) / max(dot(VIEW, NORMAL), 0.3);
		vec2 p = at * 56.0, c = floor(p), deep = floor((at - slant * 0.05) * 56.0), q = deep / 56.0;
		float far = clamp(length(fwidth(p)) * 0.75 - 0.3, 0.0, 1.0), crumb = step(1.0, in_face.x);
		float a = mix(rnd(c), 0.5, far), b = mix(rnd(deep + 31.0), 0.5, far), plate = fract(in_face.x * 7.3);
		float milk = smoothstep(0.25, 1.0, 0.5 + 0.5 * sin(q.x * 6.3 + sin(q.y * 5.1) * 1.7 + plate * 3.0) * sin(q.y * 7.4 + sin(q.x * 4.3) * 1.4)); // where air froze in
		float line = abs(sin(q.x * 8.0 + sin(q.y * 13.0) * 1.7) * sin(q.y * 9.0 + sin(q.x * 12.0) * 1.6));
		float crack = (1.0 - smoothstep(0.012, 0.05, line)) * (0.5 + 0.5 * b);
		float rim = 1.0 - smoothstep(0.002, 0.009 + 0.012 * plate, in_face.y + 0.008 * (a - 0.5)); // broken edges are white
		float dust = step(0.55 + 0.4 * plate, a) * step(0.62, fract(plate * 5.0)) * (1.0 - far); // and on some plates frost has settled
		paint = mix(vec3(0.012, 0.07, 0.115), vec3(0.15, 0.4, 0.52), milk * (0.55 + 0.45 * b)) * (0.55 + 0.9 * plate);
		paint += vec3(0.36, 0.58, 0.68) * crack * 0.7 + vec3(0.5, 0.7, 0.78) * step(0.975, b) * (1.0 - far); // and bubbles
		paint = mix(paint, vec3(0.7, 0.86, 0.94), clamp(rim * 0.62 + dust * 0.5 + crumb * 0.75, 0.0, 0.9));
		rough = 0.05 + 0.07 * a + 0.4 * dust + 0.3 * rim + 0.4 * crumb;
		SPECULAR = 0.95;
		vec2 tilt = vec2(rnd(floor((c + 1.5 * a) / 6.0) + 13.0), a) - 0.5;
		NORMAL = normalize(NORMAL + (right * tilt.x + under * tilt.y) * 0.14 * (1.0 - far));
		float grain = rnd(c + 91.0), when = fract(grain * 57.0) * 6.283; // and some grains flash as you pass, each from another side
		float glint = step(0.92, grain) * pow(max(sin(when + dot(slant, vec2(cos(when * 3.0), sin(when * 3.0))) * 7.0 + TIME * (0.5 + fract(grain * 13.0))), 0.0), 20.0) * (1.0 - far * 0.6);
		shine = paint * 0.24 + vec3(0.75, 0.93, 1.0) * glint * 1.9; // a little light from the ice, or nobody would see the ice on a dark floor
	}
	vec3 here_ = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz - swayed, faces = mat3(INV_VIEW_MATRIX) * NORMAL;
	//HOLE_SHOWN
	if (heart_at.w > 0.0) { // nearly dead: each heartbeat runs out as a ring of light, block by block
		vec3 off = (floor(here_ * 6.0 + faces * 0.1) + 0.5) / 6.0 - heart_at.xyz;
		vec2 late = heart_rings.xz - length(off); // metres that each ring is past this block
		vec2 light = step(vec2(0.0), late) * (exp(-late * 0.35) + 1.6 * exp(-late * late * 5.0)) * heart_rings.yw;
		shine += (paint * 1.3 + 0.09 + 0.16 * flesh) * smoothstep(0.7, 1.5, length(off)) * vec3(0.72, 0.86, 1.0) * (light.x + light.y) * (0.45 + 0.55 * max(dot(faces, -normalize(off)), 0.0)) * heart_at.w;
	}
	ALBEDO = paint;
	EMISSION = shine;
	METALLIC = metal;
	ROUGHNESS = rough;
	ALBEDO = to_light(ALBEDO);
	vec4 around = from_all_sides(here_, faces);
	vec3 air = mix(air_light.rgb, around.rgb, around.a);
	EMISSION = to_light(EMISSION) + ALBEDO * (1.0 - metal) * air;
	lies_at = here_;
	if (mirror > 0.0) {
		EMISSION += flashes(faces, mat3(INV_VIEW_MATRIX) * VIEW) * ALBEDO * mirror;
	}
	if (CAMERA_VISIBLE_LAYERS != 1u) { // the picture for the puddles needs no puddles
		if (up > 0.5 && wide > 0.0) {
			here_.xz += off_middle;
			faces = mat3(INV_VIEW_MATRIX) * normalize(leans);
		}
		EMISSION += reflects_back(here_, normalize(here_ + swayed - CAMERA_POSITION_WORLD), faces, mat3(INV_VIEW_MATRIX) * plain, rough, mix(vec3(0.16 * SPECULAR * SPECULAR), ALBEDO, metal), metal, air, rnd(floor(at * 32.0)), up > 0.5 ? 1.0 : reflects);
	}
}

// The engine's own light (Burley and GGX) but for one thing: a puddle reflects the lamp already (reflections.gd), and with the engine's shine on top each lamp was a white ball on the floor.
void light() {
	float to_lamp = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	if (SPECULAR_AMOUNT > 15.0) { // the light of a mirror ball. No other lamp shines like that, and the number says which ball
		if (ATTENUATION * to_lamp > 0.0) {
			vec4 ball = SPECULAR_AMOUNT < 17.0 ? mirrors[0] : SPECULAR_AMOUNT < 19.0 ? mirrors[1] : mirrors[2];
			float far = max(distance(lies_at, ball.xyz), 0.01);
			vec3 much = thrown((lies_at - ball.xyz) / far, far, ball.w) * LIGHT_COLOR * ATTENUATION * (0.35 + 0.65 * to_lamp) * 190.0;
			DIFFUSE_LIGHT += much / PI;
			SPECULAR_LIGHT += much * 0.008; // the club is black, and black lacquer gives no light back but this
		}
	} else if (ATTENUATION * to_lamp > 0.0) { // the engine asks for every lamp in this part of the screen, also for lamps that don't reach here or stand behind a wall. The engine's own light skips the lamps alone, a light() doesn't
		float to_eye = clamp(dot(NORMAL, VIEW), 0.0001, 1.0); // a hair over 1, and a power makes a dot that is no number: a white ball on the screen
		vec3 half_way = normalize(LIGHT + VIEW + vec3(0.00001));
		float turned = clamp(dot(LIGHT, half_way), 0.0, 1.0), even = clamp(dot(NORMAL, half_way), 0.0, 1.0), slant = 2.0 * turned * turned * ROUGHNESS - 0.5;
		vec3 rest = 1.0 - vec3(to_lamp, to_eye, turned), fifth = rest * rest;
		fifth *= fifth * rest; // to the power of five
		vec3 much = LIGHT_COLOR * ATTENUATION * to_lamp;
		DIFFUSE_LIGHT += much / PI * (1.0 + slant * fifth.x) * (1.0 + slant * fifth.y);
		float a = max(ROUGHNESS * ROUGHNESS, 0.001), fall = 1.0 + even * even * (a * a - 1.0), shine = a * a / (PI * fall * fall) * 0.5 / max(mix(2.0 * to_lamp * to_eye, to_lamp + to_eye, a), 0.0001);
		vec3 back = mix(vec3(0.04 + 0.1 * frost), ALBEDO, METALLIC);
		SPECULAR_LIGHT += much * SPECULAR_AMOUNT * shine * (back + (1.0 - back) * fifth.z) * (1.0 - reflects);
	}
}
"""

static var one: Shader
static var cut: Shader # the same for walls with holes (holes.gd): what is left of the outside,
static var deep: Shader # and what the player sees in the hole. A shader that moves a point back (`DEPTH`) is slow, because the chip works out every wall behind a wall
# The parts that are only in there. A block that is gone lets the line of sight in, and the line goes on from block to block until one stands there.
const HOLES := """
uniform sampler2D gone : filter_nearest;
uniform sampler2D slots : filter_nearest;
uniform float ground = 0.0; // how high the floor lies
uniform float now = 0.0; // for the glow of a fire. A shader that asks for TIME and leaves points out makes the engine draw the shadows of all lamps nearby anew in every frame
varying flat vec2 cell_at; // the middle of the cell that this box belongs to
vec2 block_at(vec3 w) { // gone, and how burnt. w: where, over the floor. What sticks out of the cell goes with the nearest block in the cell
	vec3 c = floor(vec3(clamp(w.x, cell_at.x - 0.99, cell_at.x + 0.99), clamp(w.y, 0.01, 3.99), clamp(w.z, cell_at.y - 0.99, cell_at.y + 0.99)) * 4.0);
	int s = int(texelFetch(slots, ivec2(floor(cell_at * 0.5)) & ivec2(63), 0).r * 255.0 + 0.5) - 2;
	return s >= 0 ? texelFetch(gone, ivec2((s & 15) * 64 + (int(c.x) & 7) + 8 * (int(c.z) & 7), (s >> 4) * 16 + int(c.y)), 0).rg : vec2(0.0);
}
bool is_gone(vec3 w) { return block_at(w).r > 0.5; }
"""
const HOLE_LEFT := """
	if (is_gone((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz - swayed - vec3(0.0, ground, 0.0) - mat3(INV_VIEW_MATRIX) * NORMAL * 0.004)) { discard; }
"""
const HOLE_SEEN := """
	vec3 from_here = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz - swayed - vec3(0.0, ground, 0.0), broken = vec3(0.0), broken_way = mat3(INV_VIEW_MATRIX) * NORMAL;
	vec3 behind = from_here - broken_way * 0.004;
	bool there = false;
	DEPTH = FRAGCOORD.z;
	if (is_gone(behind + 0.0007) || is_gone(behind - 0.0007)) { // a hair more than what's left out of the outside, or there would be gaps between the two
		vec3 dir = PROJECTION_MATRIX[3][3] > 0.5 ? -INV_VIEW_MATRIX[2].xyz : normalize(from_here + swayed + vec3(0.0, ground, 0.0) - INV_VIEW_MATRIX[3].xyz);
		dir += vec3(0.00001);
		vec3 p = from_here + dir * 0.003, c = floor(p * 4.0), way = sign(dir), next = ((c + step(vec3(0.0), dir)) * 0.25 - p) / dir, each = 0.25 / abs(dir);
		float t = 0.0;
		for (int i = 0; i < 40; i++) {
			vec3 now_at = p + dir * (t + 0.004);
			if (any(greaterThan(abs((into_box * vec4(now_at + vec3(0.0, ground, 0.0), 1.0)).xyz), vec3(0.5)))) { break; } // out on the other side of this box
			there = !is_gone(now_at);
			if (there) { break; }
			vec3 which = step(next, min(next.yzx, next.zxy)); // the side the line leaves the block by
			t = dot(next * which, vec3(1.0)) / max(dot(which, vec3(1.0)), 1.0);
			next += each * which;
			broken_way = -way * which;
		}
		broken = p + dir * t;
		broken_way = normalize(broken_way + vec3(0.0, 0.0001, 0.0));
	}
	if (!there) { discard; }
"""
const HOLE_SHOWN := """
	{
		here_ = broken + vec3(0.0, ground, 0.0);
		faces = broken_way;
		vec2 flat_ = abs(faces.y) > 0.5 ? here_.xz : abs(faces.x) > 0.5 ? here_.zy : here_.xy;
		vec3 id = floor(broken * 4.0 - faces * 0.5);
		float grain = rnd(floor(flat_ * 32.0)), lump = rnd(id.xz + id.y * 17.0);
		paint = COLOR.rgb * albedo_color.rgb * (0.55 + 0.45 * lump) * (0.75 + 0.4 * grain) + vec3(0.02, 0.017, 0.013);
		rough = 0.95;
		if (living > 0.5) { // raw meat
			paint = mix(vec3(0.27, 0.085, 0.08), vec3(0.4, 0.17, 0.14), lump) * (0.6 + 0.6 * grain) * mix(1.0, 0.6, smoothstep(0.0, 1.5, pulse.w - distance(here_, pulse_at.xyz)));
			rough = 0.25 + 0.3 * grain;
		}
		metal = 0.0;
		shine = vec3(0.0);
		NORMAL = normalize(mat3(VIEW_MATRIX) * (faces + (vec3(grain, rnd(floor(flat_ * 32.0) + 9.0), lump) - 0.5) * 0.35));
		LIGHT_VERTEX = (VIEW_MATRIX * vec4(here_ + swayed, 1.0)).xyz;
		vec4 seen_there = PROJECTION_MATRIX * vec4(LIGHT_VERTEX, 1.0);
		DEPTH = seen_there.z / seen_there.w;
	}
"""
const BURNT := """
	vec3 on_ = here_ - vec3(0.0, ground, 0.0) - faces * 0.006;
	vec3 burnt_ = vec3(block_at(on_).g, block_at(on_ + 0.11).g, block_at(on_ - 0.11).g); // and of the blocks beside, so the edge between burnt and whole is ragged
	if (max(burnt_.x, max(burnt_.y, burnt_.z)) > 0.004) { // fire (blaze.gd): first the seams glow, then everything is black, block by block
		vec2 q = abs(faces.y) > 0.5 ? here_.xz : abs(faces.x) > 0.5 ? here_.zy : here_.xy;
		vec2 c = floor(q * 32.0);
		float fine = rnd(c + 3.0), rough_ = rnd(floor(c / 4.0) + 11.0);
		float cold = step(0.501, burnt_.x), far = (burnt_.x - cold * 0.5) * 2.0;
		far = mix(far, max(far, max(fract(burnt_.y * 2.0), fract(burnt_.z * 2.0)) * 0.8), 0.6 * step(0.5, fine));
		float done = step(0.12 + 0.3 * rough_ + 0.18 * fine, far);
		paint = mix(paint * (1.0 - 0.5 * smoothstep(0.0, 0.3, far)), vec3(0.05, 0.044, 0.04) * (0.45 + 0.9 * fine), done);
		rough = mix(rough, 0.97, done);
		metal *= 1.0 - done;
		shine *= 1.0 - done;
		vec2 plank = c + vec2(floor(rnd(vec2(floor(c.y / 7.0), 5.0)) * 9.0), 0.0); // charred wood splits into squares
		vec2 seam = abs(fract(plank / vec2(9.0, 7.0)) - 0.5) * vec2(9.0, 7.0);
		float split = max(step(4.0, seam.x), step(3.0, seam.y));
		float breath = 0.55 + 0.45 * sin(now * (1.3 + rough_ * 2.6) + rough_ * 40.0);
		float hot = (1.0 - cold) * (1.0 - smoothstep(0.75, 1.0, far) * 0.3);
		paint *= 1.0 - 0.6 * split * done;
		shine += hot * done * (split * breath * (0.35 + 0.65 * fine) * vec3(1.9, 0.5, 0.05) + step(0.9, fine) * breath * vec3(0.8, 0.2, 0.02));
		shine += hot * (1.0 - done) * step(0.3, fine) * smoothstep(0.1, 0.45, far) * vec3(1.5, 0.5, 0.07) * (0.4 + 0.6 * breath); // where the fire is eating now
	}
"""

# @export, or duplicate() forgets the variables
@export var albedo_color := Color.WHITE:
	set(v):
		albedo_color = v
		set_shader_parameter("albedo_color", raw(v))
@export var emission := Color.BLACK:
	set(v):
		emission = v
		set_shader_parameter("emission", raw(v))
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
@export var kind := "" # what the thing is laid out of, or nothing
@export var how := {} # every other setting

func _init() -> void:
	if not one:
		one = Shader.new()
		one.code = LOOK
	shader = one

# The same material, for what a hole has left of a wall's outside.
func holed() -> ShaderMaterial:
	if not cut:
		cut = with_holes("", HOLE_LEFT, BURNT)
	var m: ShaderMaterial = duplicate()
	m.shader = cut
	return m

# And for the inside of every wall.
static func hollow() -> ShaderMaterial:
	if not deep:
		deep = with_holes("into_box = inverse(MODEL_MATRIX);", HOLE_SEEN, HOLE_SHOWN + BURNT)
	var m := ShaderMaterial.new()
	m.shader = deep
	return m

static func with_holes(of: String, seen: String, shown: String) -> Shader:
	var out := Shader.new()
	out.code = LOOK.replace("TIME", "now").replace("//HOLES", HOLES + ("varying flat mat4 into_box;" if of else "")).replace("//HOLE_OF", "cell_at = INSTANCE_CUSTOM.xy;" + of).replace("//HOLE_SEEN", seen).replace("//HOLE_SHOWN", shown)
	return out

# A colour as plain numbers for a shader, as on the screen (light.gdshaderinc). A Color handed to a shader is turned into light by the engine.
static func raw(c: Color) -> Vector4:
	return Vector4(c.r, c.g, c.b, c.a)

func sets(what: Dictionary) -> void:
	how = how.merged(what, true) # a copy may still have the same one
	for k: String in what:
		set_shader_parameter(k, what[k])

# A floor in the floor's own colours. The mason also says what stands on the floor (Laid.about).
static func ground(what: String, base: Color, line: Color, wet := 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = new()
	m.lay(what, base, line)
	m.sets({wet = wet})
	return m

# A wall or a parapet, laid out of one material from end to end. top: how high the wall is, so that the wall begins with a whole stone there.
static func wall(what: String, color: Color, top := 0.0, more := {}) -> ShaderMaterial:
	var m: ShaderMaterial = new()
	m.lay(what)
	m.albedo_color = color
	m.sets({top = top})
	m.sets(more)
	return m

# A single thing: the grain goes with the thing, and the edges are worn.
static func thing(what: String, color: Color, metal := 0.0, rough := 1.0, more := {}) -> ShaderMaterial:
	var m := wall(what, color, 0.0, {still = 0.0, edge = 0.022, stands = 1.0})
	m.metallic = metal
	m.roughness = rough
	m.sets(more)
	return m

func lay(what: String, base := Laid.GREY, line := Laid.DARK) -> void:
	kind = what
	var made := Laid.pictures(what, base, line)
	set_shader_parameter("laid", made[0])
	set_shader_parameter("relief", made[1])
	set_shader_parameter("wide", float(made[0].get_width())) # a whole number is forgotten by duplicate()
	set_shader_parameter("grey", 1.0 if base != Laid.GREY else 1 / Laid.GREY.r)

# A body: every corner of the body says what the corner is made of. Each body has separate skin and cloth: `pale` and `dyed`.
static func body() -> ShaderMaterial:
	var m: ShaderMaterial = new()
	m.set_shader_parameter("flesh", 1.0)
	m.set_shader_parameter("still", 0.0)
	return m

# The same for something that moves: the pattern goes with the thing.
func loose() -> ShaderMaterial:
	var m: ShaderMaterial = duplicate()
	m.sets({still = 0.0, edge = 0.022})
	return m

# Everything but the colour. Things with the same answer can be drawn together (ink in boxes.gd).
func alike() -> Array:
	return [kind, snappedf(metallic, 0.2), how.get("top", 0.0), how.get("still", 1.0), how.get("edge", 0.0), how.get("stands", 0.0), how.get("blocks", 32.0), how.get("living", 0.0)]

# What the thing is probably made of, by the colour.
static func guess(color: Color, metal: float) -> String:
	if metal > 0.12:
		return "steel"
	if color.s > 0.36 and color.v > 0.2 and color.v < 0.75:
		if color.h > 0.04 and color.h < 0.12:
			return "timber"
		if color.h > 0.2 and color.h < 0.45:
			return "leaves"
	return "worn"
