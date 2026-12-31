extends Node3D
# Everything outside the tower: a city of skyscrapers on a grid of streets far below, the sky, and the weather.
# Drawn in a handful of calls: all towers are boxes in one multimesh, and shaders paint the windows, traffic, clouds and rain.

const Kaboom := preload("res://game/kaboom.gd")
const Street := preload("res://game/street.gd")
const Film := preload("res://game/film.gd")
const Bolt := preload("res://game/bolt.gd")
const Clouds := preload("res://game/clouds.gd")
const Topple := preload("res://game/topple.gd")
const Bridge := preload("res://game/bridge.gd")
const Colossus := preload("res://game/colossus.gd")
const Rain := preload("res://game/rain.gd")
const STREET := -120.0 # how far down the street is from the first floor
const BLOCK := 54.0 # from one street to the next
const ROOM := 22.0 # how much further away everything is, so our tower can be wide
const GRAVE := 98.0 # how far from the tower the player's grave is: a cemetery takes up the block in front of the tower (grave.gd)
const ROW := 3.6 # from one row of our own tower's windows to the next
const LEDGE := 0.14 # how far the one under each sticks out
const LEDGES := 30 # so many ledges from the top; further down nobody can tell
const MOON_BACK := 19.0 # seconds from a KABOOM until the moon shines again
# clouds: how much of the sky. fog: how thick. rain, snow, storm and wind: 0-1. The colours are the haze and the light from the sky.
const WEATHER := {
	clear = {clouds = 0.35, fog = 0.0016, rain = 0.0, snow = 0.0, storm = 0.0, wind = 0.3, haze = "16232c", light = "93a9b0"},
	rain = {clouds = 0.85, fog = 0.0034, rain = 0.6, snow = 0.0, storm = 0.35, wind = 0.5, haze = "1b262b", light = "8398a0"},
	storm = {clouds = 1.0, fog = 0.0042, rain = 1.0, snow = 0.0, storm = 1.0, wind = 1.0, haze = "141c24", light = "7486a0"},
	mist = {clouds = 0.7, fog = 0.0105, rain = 0.0, snow = 0.0, storm = 0.0, wind = 0.1, haze = "2a3a36", light = "93aaa0"},
	snow = {clouds = 0.75, fog = 0.0048, rain = 0.0, snow = 1.0, storm = 0.0, wind = 0.45, haze = "2c3843", light = "a9bccb"},
	ember = {clouds = 0.6, fog = 0.0036, rain = 0.0, snow = 0.0, storm = 0.25, wind = 0.4, haze = "35180f", light = "b58a74"},
}

# What is behind a window of the nearest towers: a room of blocks with a ceiling lamp and furniture, sometimes a body, sometimes a television. Nothing of
# the room is really there: the line of sight goes on behind the glass, and the first thing the line meets is what the player sees. So rooms shift as the
# player moves, and cost only where a window is.
const ROOMS := """
// How far along the line a box begins, or a million.
float meets(vec3 from, vec3 d, vec3 near_corner, vec3 far_corner) {
	vec3 a = (near_corner - from) / d, b = (far_corner - from) / d;
	vec3 begins = min(a, b), ends = max(a, b);
	float t = max(max(begins.x, begins.y), begins.z);
	return t > 0.0 && t < min(min(ends.x, ends.y), ends.z) ? t : 1e6;
}
// from: where on the window, in metres from the room's lower corner. d: x along the wall, y up, z into the house. id: which room. on: how much the lamp is on.
vec3 room(vec3 from, vec3 d, vec2 size, vec2 id, vec3 lamp, float on) {
	d += vec3(0.00001);
	float a = hash(id + 0.7), b = hash(id * 1.3 + 2.9), c = hash(id * 1.7 + 5.3), e = hash(id * 2.1 + 8.1);
	vec3 big = vec3(size, 3.0 + 2.5 * a);
	vec3 paper = b < 0.25 ? vec3(0.6, 0.52, 0.4) : b < 0.5 ? vec3(0.38, 0.47, 0.42) : b < 0.75 ? vec3(0.36, 0.44, 0.54) : vec3(0.62, 0.6, 0.56);
	vec3 ends = mix(-from, big - from, step(0.0, d)) / d;
	float t = min(min(ends.x, ends.y), ends.z);
	vec3 paint = t == ends.y ? (d.y < 0.0 ? vec3(0.36, 0.27, 0.17) : vec3(0.7)) : t == ends.z ? paper : paper * 0.55;
	vec3 tint = c < 0.5 ? vec3(0.4, 0.31, 0.2) : vec3(0.24, 0.32, 0.36);
	// Along the back wall something wide, on one side something tall, and a picture. A window begins 0.8 m over the floor, so nothing is lower than that.
	float left = b * (big.x - 1.2), hit = meets(from, d, vec3(left, 0.0, big.z - 1.0), vec3(left + 1.2 + c, 1.1 + 0.6 * a, big.z));
	if (hit < t) { t = hit; paint = tint; }
	float side = c < 0.5 ? 0.0 : big.x - 0.5;
	hit = meets(from, d, vec3(side, 0.0, 1.0 + a), vec3(side + 0.5, 1.8 + 0.7 * b, 2.0 + a));
	if (hit < t) { t = hit; paint = tint.zyx * 0.9; }
	hit = meets(from, d, vec3(big.x * 0.5 - 0.4, 1.9, big.z - 0.1), vec3(big.x * 0.5 + 0.4, 2.5, big.z));
	if (hit < t && e > 0.5) { t = hit; paint = vec3(e, 0.5, a) * 0.7; }
	vec3 glows = vec3(0.0);
	vec3 bulb = vec3(big.x * 0.5, size.y - 0.25, big.z * 0.5);
	hit = meets(from, d, bulb - vec3(0.35, 0.1, 0.35), bulb + vec3(0.35, 0.25, 0.35));
	if (hit < t) { t = hit; glows = lamp * on * 1.5; }
	// A television: the light of the picture jumps a few times a second.
	float tv = step(0.93, hash(id * 6.1)) * (0.35 + 0.65 * hash(vec2(floor(TIME * 3.0), id.x + id.y * 3.0)));
	vec3 screen = vec3(big.x * 0.5, 1.6, big.z - 1.3);
	if (tv > 0.0) {
		hit = meets(from, d, screen - vec3(0.6, 0.35, 0.1), screen + vec3(0.6, 0.35, 0.1));
		if (hit < t) { t = hit; glows = vec3(0.45, 0.7, 1.0) * tv; paint = vec3(0.0); }
	}
	// A body in one room of five: a black shape that stands there, or walks past from one wall to the other and back.
	if (e < 0.2) {
		float walks = step(0.1, e) * (abs(fract(TIME / 3600.0 * floor(120.0 + 120.0 * a) + b) * 2.0 - 1.0) * (big.x + 3.0) - 1.5 - big.x * 0.5);
		vec3 feet = vec3(big.x * 0.5 + walks, 0.0, 0.8 + c);
		hit = min(meets(from, d, feet + vec3(-0.25, 0.0, -0.15), feet + vec3(0.25, 1.4, 0.15)), meets(from, d, feet + vec3(-0.14, 1.4, -0.14), feet + vec3(0.14, 1.72, 0.14)));
		if (hit < t) { t = hit; paint = vec3(0.05); glows = vec3(0.0); }
	}
	vec3 spot = floor((from + d * (t - 0.01)) / 0.25) * 0.25 + 0.125; // light and paint in blocks
	vec3 to_bulb = spot - bulb, to_screen_there = spot - screen;
	paint *= 0.85 + 0.3 * hash(spot.xy * 3.1 + spot.z * 1.7 + id);
	vec2 corner = min(spot.xy, big.xy - spot.xy);
	paint *= t == ends.z && min(corner.x, corner.y) < 0.3 ? 0.55 : 1.0; // dark where the walls meet
	return glows + paint * (lamp * on * 2.7 / (1.0 + 0.22 * dot(to_bulb, to_bulb)) + vec3(0.35, 0.6, 1.0) * tv * 0.8 / (1.0 + dot(to_screen_there, to_screen_there)));
}
"""
const TOWERS := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded;
uniform float streetlight = 1.0; // how much of the glow over the streets the player sees: all of the glow from the tower, next to nothing from among the graves (`goes_down`)
uniform vec3 moon = vec3(0.3, 0.6, 0.7);
uniform float stares = 0.0; // the windows go out until only pairs of eyes are left
varying vec3 at;
varying vec3 way;
varying flat vec4 look; // seed, style, how much is lit, how high the top is
varying flat vec2 out_from; // lightning has put the building out (bolt.gd)
varying flat float close; // 1 for the towers in the two nearest rings of blocks: there are rooms behind the windows
// The tower that falls (topple.gd). `at` and `way` stay where the tower was built, so every window stays in the wall, and `there` and `faces` are where the wall is now.
uniform vec4 falls[24]; // where each of the eight parts is at most, three rows each. The first part is the stump
uniform vec4 doom; // down to where the tower is dark, how much the lamps go mad, how much the break burns, and how high the break is
uniform float rips = 0.0; // and how much the other joints burn
uniform float sooted = 0.0; // how black the walls around the break are
varying flat float part; // 0 for every other tower
varying vec3 there;
varying vec3 faces;
""" + Kaboom.NOISE + Kaboom.LOOK + Bolt.DARK + ROOMS + """
void vertex() {
	look = INSTANCE_CUSTOM;
	vec3 corner = VERTEX;
	if (look.z < -1.5 && look.z > -2.5) { // a tongue of fire jumps
		corner.y = (corner.y + 0.5) * (0.62 + 0.38 * sin(TIME * (6.0 + 7.0 * look.x) + look.x * 50.0) * sin(TIME * 4.1 + look.x * 90.0)) - 0.5;
	}
	at = (MODEL_MATRIX * vec4(corner, 1.0)).xyz;
	way = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec2 stands = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
	out_from = dark_from(stands);
	close = step(max(abs(stands.x - middle.x), abs(stands.y - middle.y)), 155.0);
	float behind = front - distance(at.xz, zero); // the buildings reel when the wave goes through the city
	if (behind > 0.0 && behind < 260.0 && distance(at.xz, middle) > 60.0) {
		at.xz += normalize(at.xz - zero) * 9.0 * pow((at.y - street) / 300.0, 2.0) * exp(-behind / 60.0) * sin(behind / 16.0);
	}
	part = floor(look.y);
	there = at;
	faces = way;
	if (part > 0.0) {
		int k = int(part) * 3 - 3;
		there = vec3(dot(falls[k], vec4(at, 1.0)), dot(falls[k + 1], vec4(at, 1.0)), dot(falls[k + 2], vec4(at, 1.0)));
		faces = vec3(dot(falls[k].xyz, way), dot(falls[k + 1].xyz, way), dot(falls[k + 2].xyz, way));
	}
	if (look.z < -2.5) { // no wall, but smoke that drifts off, or something that comes loose now and then (bridge_face.gd)
		vec3 whole = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, off = at - whole;
		if (part > 0.0) { int k = int(part) * 3 - 3; whole = vec3(dot(falls[k], vec4(whole, 1.0)), dot(falls[k + 1], vec4(whole, 1.0)), dot(falls[k + 2], vec4(whole, 1.0))); }
		if (look.z > -3.5) {
			float k = fract(TIME * (0.05 + 0.05 * look.x) + look.x * 7.0);
			there = whole + off * smoothstep(0.0, 0.12, k) * (0.4 + 1.5 * k) * (1.0 - smoothstep(0.65, 1.0, k)) + vec3(9.0 * k * k + 3.0 * sin(look.x * 40.0 + k * 5.0), 30.0 * k, 14.0 * k * k);
		} else {
			float s = mod(TIME + look.x * 97.0, 5.0 + 14.0 * fract(look.x * 7.3)), a = s * (2.0 + 4.0 * look.x);
			off = vec3(off.x, off.y * cos(a) - off.z * sin(a), off.y * sin(a) + off.z * cos(a)) * step(s, 5.5);
			there = whole + off - vec3(0.0, 4.9 * s * s, 0.0);
		}
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * seen_at(there);
}
void fragment() {
	float seed = look.x * 91.7;
	int style = int(fract(look.y) * 5.0);
	vec3 stone = mix(mix(vec3(0.10, 0.105, 0.11), vec3(0.17, 0.14, 0.115), hash(vec2(seed, 1.0))), vec3(0.055, 0.075, 0.09), float(style == 1 || style == 3));
	vec2 to_us = at.xz - middle;
	float far = length(to_us);
	float burnt = step(260.0, far) * step(hash(vec2(seed, 21.0)), scars); // in an earlier one
	stone *= 1.0 - burnt * 0.75;
	float ablaze = fire * smoothstep(0.15, 0.7, (far - 270.0) / 200.0 + (hash(vec2(seed, 13.0)) - 0.5) * 0.7);
	vec3 face = vec3((0.32 + 0.68 * max(dot(faces, moon), 0.0)) * (1.0 - glare * 0.9) * (1.0 - flash * 0.8)) + struck_by(there, faces);
	vec3 color = stone * face;
	float facing = max(dot(way, normalize(vec3(zero.x - at.x, 60.0, zero.y - at.z))), 0.0); // the side towards the fire
	vec3 heat = facing * (vec3(1.5, 0.42, 0.1) * fire + vec3(9.0, 6.2, 3.4) * glare);
	color += stone * heat;
	float power_on = lit(at.xz) * (1.0 - burnt) * (1.0 - glare * 0.8);
	if (look.z < -0.5) { // concrete, broken and bare, in blocks
		color = mix(vec3(0.15, 0.145, 0.135), vec3(0.1, 0.075, 0.06), step(0.8, fract(look.x * 13.0))) * face * (0.75 + 0.5 * hash(floor(vec2(at.x + at.z * 1.3, at.y + at.x * 0.7) / 0.45))) + stone * heat;
	} else if (abs(way.y) < 0.6) {
		vec2 size = style == 0 ? vec2(2.6, 3.6) : style == 1 ? vec2(1.5, 3.6) : style == 2 ? vec2(3.4, 4.0) : style == 3 ? vec2(5.2, 3.6) : vec2(2.0, 3.4);
		vec2 p = vec2(dot(at.xz, normalize(vec2(-way.z, way.x))), at.y - street) / size + vec2(seed, 0.0);
		vec2 cell = floor(p), f = fract(p);
		float blur = clamp(max(fwidth(p.x), fwidth(p.y)) * 1.7 - 0.35, 0.0, 1.0);
		vec2 edge = style == 1 ? vec2(0.12, 0.05) : style == 3 ? vec2(0.03, 0.3) : style == 4 ? vec2(0.28, 0.12) : vec2(0.2, 0.22);
		float glass = step(edge.x, f.x) * step(f.x, 1.0 - edge.x) * step(edge.y, f.y) * step(f.y, 1.0 - edge.y);
		float row = floor((at.y - street) / size.y);
		float gone = step(out_from.x, at.y) * step(max(out_from.y, 0.0), hash(vec2(row, seed + 5.0)));
		float surges = (0.45 * step(0.3, hash(cell * 1.3 + seed)) + smoothstep(14.0, 0.0, abs(at.y - out_from.x))) * step(out_from.y, -0.5) * (1.0 - gone); // every lamp flares up before the lamp goes out
		power_on *= 1.0 - gone;
		float late = step(0.955, hash(vec2(cell.y, seed))); // a whole floor working late
		// Some lights stay on or off all night. In most rooms people are up, and a few times a minute a light turns on or off, each room at
		// separate times. A third of the lights every minute or two was "too subtle" (the user, 2026-12-24). The number of times an hour is whole, because TIME starts over after an hour.
		float awake = step(0.3, hash(cell * 2.3 + seed));
		float often = floor(mix(60.0, 240.0, hash(cell * 4.7 + seed)));
		float moment = (TIME / 3600.0 + hash(cell * 5.9 + seed)) * often * awake;
		vec2 dice = cell + seed + vec2(17.3, 5.1) * mod(floor(moment), often);
		vec2 dice_before = cell + seed + vec2(17.3, 5.1) * mod(floor(moment) - awake, often);
		float dark = 1.0 - look.z - late * 0.6;
		float on = mix(step(dark, hash(dice_before)), step(dark, hash(dice)), smoothstep(0.0, 0.25 * often / 3600.0, fract(moment))) * power_on;
		on = max(on, min(surges * 3.0, 1.0) * (1.0 - burnt));
		vec3 lamp = mix(vec3(1.0, 0.66, 0.3), vec3(0.72, 0.88, 1.0), step(0.72, hash(cell * 1.7 + seed)));
		lamp *= 0.35 + 0.9 * hash(cell * 3.1 + seed) + surges * 2.6;
		if (part > 0.0) { // the lamps flicker, go out floor by floor, and half of the lamps spit once more while the tower falls
			float spits = step(0.3, hash(vec2(floor(TIME * 11.0 + hash(cell) * 9.0), cell.x + cell.y * 3.7)));
			float dark_there = step(doom.x, at.y);
			on = mix(on * mix(1.0, spits, doom.y), step(mix(0.93, 0.45, doom.z), hash(cell * 2.9 + seed)) * spits * doom.y, dark_there);
			lamp *= 1.0 + 0.7 * dark_there;
		}
		if (close * glass * (1.0 - blur) > 0.0) {
			vec3 look_in = normalize(there - out_there(CAMERA_POSITION_WORLD));
			if (part > 0.0) { int k = int(part) * 3 - 3; look_in = falls[k].xyz * look_in.x + falls[k + 1].xyz * look_in.y + falls[k + 2].xyz * look_in.z; }
			vec3 inside_room = room(vec3(f * size, 0.0), vec3(dot(look_in.xz, normalize(vec2(-way.z, way.x))), look_in.y, max(-dot(look_in, way), 0.001)), size, cell + seed, lamp, on);
			on = max(on, step(0.93, hash((cell + seed) * 6.1)) * power_on); // a television in a dark room
			lamp = inside_room;
		}
		if (stares > 0.0) { // when a fight goes badly, the city looks at the player
			float big = floor(clamp(far / 62.0, 1.0, 7.0)); // far away an eye is several windows wide
			vec2 head = floor(cell / (big * vec2(7.0, 6.0))), spot = cell / big - head * vec2(7.0, 6.0), who = floor(spot);
			float eye = step(0.52, hash(head * 1.9 + seed + 4.0)) * float(who.y == floor(hash(head * 2.7 + seed) * 5.0) && (who.x == 1.0 || who.x == 3.0));
			on *= step(stares * 1.3, hash(cell * 7.7 + seed) + 0.25 * eye);
			vec3 to_you = normalize(out_there(CAMERA_POSITION_WORLD) - at);
			vec2 gaze = vec2(dot(to_you.xz, normalize(vec2(-way.z, way.x))), to_you.y);
			vec2 in_eye = abs(spot + f / big - who - 0.5 - gaze * 0.2);
			eye *= step(in_eye.x, 0.32) * step(in_eye.y, 0.36) * step(0.035, fract(TIME * 0.17 + hash(head + 7.0))); // and every pair blinks alone
			eye *= smoothstep(0.35 + 0.5 * hash(head * 3.3 + 2.0), 0.45 + 0.5 * hash(head * 3.3 + 2.0), stares);
			lamp = mix(lamp, vec3(2.6, 1.75, 0.35), eye);
			on = max(on, eye);
			blur *= 1.0 - eye;
		}
		vec3 pane = vec3(0.022, 0.034, 0.042) * (0.6 + 1.4 * smoothstep(street, street + 260.0, at.y)) * (1.0 + flash * 2.0) + stone * 0.15 * face + heat * vec3(0.06);
		if (flash > 0.0) { // glass shows you the bolt
			vec2 back = reflect(at.xz - out_there(CAMERA_POSITION_WORLD).xz, normalize(way.xz + vec2(0.0001)));
			pane += PALE * flash * 1.6 * pow(max(dot(normalize(back), normalize(struck.xz - at.xz)), 0.0), 40.0);
		}
		if (ablaze > 0.0) { // rooms on fire
			float room_burns = step(1.0 - ablaze, hash(cell * 1.9 + seed)) * (0.45 + 0.8 * noise(vec2(cell.x * 0.9 + seed, cell.y * 0.7 - clock * 1.7)));
			pane = mix(pane, vec3(2.8, 0.95, 0.16) * room_burns, step(0.01, room_burns));
			on *= 1.0 - ablaze;
		}
		float hit = step(1.0, front) * smoothstep(16.0, 0.0, abs(distance(at.xz, zero) - front - 80.0 * hash(cell * 2.9 + seed))) * hash(cell * 3.7 + seed); // every pane bursts
		pane += vec3(2.6, 2.0, 1.3) * hit;
		vec3 sharp = mix(color, mix(pane, lamp, on), glass);
		float share = (1.0 - edge.x * 2.0) * (1.0 - edge.y * 2.0);
		vec3 smooth_one = mix(color, mix(pane, vec3(0.62, 0.5, 0.35), look.z * power_on), share);
		color = mix(sharp, smooth_one, blur);
		// ledges, and light on the crown
		color = mix(color, stone * face * 1.5, step(0.93, fract((at.y - street) / (size.y * 12.0))) * 0.8);
		float crown = smoothstep(9.0, 0.0, look.w - at.y) * step(0.5, hash(vec2(seed, 7.0)));
		vec3 paint = hash(vec2(seed, 9.0)) < 0.5 ? vec3(1.0, 0.62, 0.25) : hash(vec2(seed, 9.0)) < 0.75 ? vec3(0.25, 0.9, 0.75) : vec3(0.95, 0.12, 0.1);
		color += paint * crown * 0.75 * power_on;
		if (ablaze > 0.0) { // and flames climbing out of the towers
			vec2 q = floor(vec2(dot(at.xz, normalize(vec2(-way.z, way.x))) + seed * 31.0, at.y) / 4.5);
			float lick = noise(vec2(q.x * 0.45, q.y * 0.2 - clock * 1.3)) + 0.25 * noise(vec2(q.x * 1.3, q.y * 0.6 - clock * 2.7)) - 1.15 + ablaze * 0.62;
			color = lick > 0.16 ? vec3(3.0, 1.7, 0.5) : lick > 0.07 ? vec3(2.4, 0.75, 0.1) : lick > 0.0 ? vec3(1.2, 0.2, 0.03) : color;
		}
	}
	if (part > 0.0) { // pale with the dust of the walls, and fire in the joints, in blocks
		float long = (street + 400.0 - doom.w) / 5.0, joint = abs(fract((at.y - doom.w) / long + 0.5) - 0.5) * long;
		color += vec3(0.24, 0.222, 0.196) * doom.y * (0.45 + 0.35 * faces.y + 0.9 * max(dot(faces, moon), 0.0)) * (0.7 + 0.6 * hash(floor(vec2(at.x + at.z, at.y) / 1.2)));
		vec2 lump = floor(vec2(at.x - at.z, at.y) / 1.3);
		float lick = (noise(vec2(lump.x * 0.4, lump.y * 0.3 - TIME * 3.0)) + 0.4 * hash(lump + floor(TIME * 7.0))) * (abs(at.y - doom.w) < long * 0.5 ? doom.z : rips) - joint / 13.0 - sooted;
		color = lick > 0.62 ? vec3(3.0, 1.9, 0.6) : lick > 0.42 ? vec3(2.2, 0.85, 0.1) : lick > 0.3 ? vec3(0.95, 0.24, 0.03) : color + vec3(0.6, 0.23, 0.04) * max(lick + 0.35, 0.0);
	}
	color *= 1.0 - sooted * 0.6 * smoothstep(-12.0, 0.0, at.y - doom.w); // black from the fire, more and more towards the break
	if (look.z < -2.5) { // smoke, lit from below, and stones
		color = look.z > -3.5 ? (vec3(0.06, 0.056, 0.058) * (1.0 + 0.7 * faces.y) + vec3(0.13, 0.038, 0.008) * max(-faces.y, 0.0)) * (0.6 + 0.8 * hash(floor(at.xz / 0.4) + floor(at.y / 0.4) * 1.7)) : vec3(0.13, 0.12, 0.11) * face * (0.7 + 0.6 * hash(floor(at.xz / 0.3) + floor(at.y / 0.3)));
	} else if (look.z < -1.5) { // flames, in blocks that jump
		vec2 q = floor(vec2(at.x + at.z * 0.8, at.y) / 0.45);
		float lick = noise(vec2(q.x * 0.55, q.y * 0.32 - TIME * 3.2)) + 0.35 * hash(q + floor(TIME * 8.0));
		color = lick > 0.95 ? vec3(3.0, 1.9, 0.6) : lick > 0.6 ? vec3(2.3, 0.85, 0.1) : lick > 0.35 ? vec3(1.1, 0.26, 0.03) : vec3(0.12, 0.03, 0.02);
	}
	color *= mix(0.25, 1.0, smoothstep(street - 5.0, street + 130.0, there.y)) * mix(0.6, 1.0, streetlight);
	color += vec3(0.55, 0.26, 0.08) * exp(-(there.y - street) / 20.0) * 0.8 * power_on * streetlight; // the glow of the streets
	color = mix(color, vec3(0.2, 0.09, 0.05) + blaze(normalize(vec3(to_us.x, 0.0, to_us.y))) * 0.25, dust * passed(at.xz) * exp(-(at.y - street) / 42.0));
	vec3 eye = out_there(CAMERA_POSITION_WORLD), to = there - eye;
	ALBEDO = through_air(color, eye, normalize(to), length(to));
	ALBEDO = to_light(ALBEDO);
}
"""
const STREETS := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded;
uniform float block = 54.0;
uniform float room;
varying vec3 at;
""" + Kaboom.NOISE + Kaboom.LOOK + """
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * seen_at(at);
}
vec3 cars(float along, float across, float seed) {
	float side = sign(across);
	float lane = floor(abs(across) / 2.6);
	float p = along / 7.0 + side * TIME * (1.1 + 0.5 * hash(vec2(lane, seed)));
	float here = step(0.62, hash(vec2(floor(p), seed + lane * 7.0 + side)));
	float spot = smoothstep(0.32, 0.0, abs(fract(p) - 0.5)) * smoothstep(1.2, 0.2, abs(mod(abs(across), 2.6) - 1.3)) * step(lane, 1.0);
	return (side > 0.0 ? vec3(1.0, 0.9, 0.65) : vec3(1.0, 0.1, 0.05)) * here * spot * 2.2;
}
void fragment() {
	vec2 p = at.xz - middle;
	p = sign(p) * max(abs(p) - room, 0.0) / block;
	vec2 off = (fract(p) - 0.5) * block; // streets run between the blocks
	vec2 id = floor(p);
	float power_on = lit(at.xz) * (1.0 - glare * 0.8);
	vec3 color = vec3(0.02, 0.022, 0.025);
	float road = max(step(abs(off.x), 8.0), step(abs(off.y), 8.0));
	color += road * vec3(0.05, 0.032, 0.018);
	vec2 lamps = abs(fract(at.xz / 13.5) - 0.5) * 13.5;
	color += vec3(1.0, 0.52, 0.16) * (smoothstep(5.0, 0.0, length(vec2(abs(abs(off.x) - 7.0), lamps.y))) + smoothstep(5.0, 0.0, length(vec2(abs(abs(off.y) - 7.0), lamps.x)))) * 0.9 * power_on;
	if (abs(off.x) < 6.0) color += cars(at.z, off.x, id.x) * power_on;
	if (abs(off.y) < 6.0) color += cars(at.x, off.y, id.y + 50.0) * power_on;
	vec3 eye = out_there(CAMERA_POSITION_WORLD), to = at - eye;
	vec2 spot = floor(at.xz / 3.0) * 3.0;
	float cloud = noise(spot * 0.03 + clock * 0.12) * 0.6 + noise(spot * 0.11 - clock * 0.2) * 0.4; // rolling through the streets
	color = mix(color, vec3(0.2, 0.09, 0.05) * (0.4 + cloud * 1.2) + blaze(normalize(vec3(at.x - middle.x, 0.0, at.z - middle.y))) * 0.25 * cloud, dust * passed(at.xz) * (0.55 + 0.45 * cloud));
	color += vec3(1.7, 0.75, 0.2) * smoothstep(30.0, 0.0, abs(distance(spot, zero) - front - 34.0 * noise(spot * 0.13 + clock))) * step(1.0, front); // lit by what's coming
	ALBEDO = through_air(color, eye, normalize(to), length(to));
	ALBEDO = to_light(ALBEDO);
}
"""
const SKY := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled;
uniform float cover = 0.5;
uniform float wind = 0.3;
uniform float gloom = 0.0;
uniform vec3 moon = vec3(0.3, 0.6, 0.7);
uniform vec3 star_from = vec3(0.0, 1.0, 0.0); // a shooting star, and how much of the way is behind the star. Below 0 there is none
uniform vec3 star_to = vec3(0.0, 1.0, 0.0);
uniform float flight = -1.0;
uniform float glows = 2.0;
varying vec3 dir;
""" + Kaboom.NOISE + Kaboom.LOOK + """
void vertex() { dir = VERTEX; }
void fragment() {
	vec3 d = normalize(dir);
	float up = max(d.y, 0.0);
	vec3 color = mix(haze * 1.15, vec3(0.006, 0.01, 0.018) + haze * 0.12, pow(up, 0.45));
	color += vec3(0.5, 0.25, 0.1) * exp(-up * 9.0) * 0.16; // the city lights the bottom of the sky
	float to_moon = max(dot(d, moon), 0.0);
	vec3 burning = blaze(d);
	color += burning;
	vec2 q = d.xz / (up + 0.12);
	vec2 s = d.xz / (up + 0.3) * 130.0;
	float star = step(0.985, hash(floor(s))) * smoothstep(0.45, 0.0, length(fract(s) - 0.5)) * smoothstep(0.05, 0.3, up);
	color += star * (0.2 + 0.6 * hash(floor(s) + 31.0)) * 0.9; // some stars are bright and some are faint, and every star stays exactly as bright (the user, 2026-12-26)
	if (flight >= 0.0) { // a shooting star: a bright head, and a tail that gets thinner and goes out
		float whole = acos(clamp(dot(star_from, star_to), -1.0, 1.0));
		vec3 along = normalize(star_to - star_from * dot(star_from, star_to));
		float past = flight - atan(dot(d, along), dot(d, star_from)) / whole; // how far behind the head, as a part of the whole way
		float back = clamp(past / 0.5, 0.0, 1.0);
		float aside = abs(dot(d, cross(star_from, along)));
		float line = smoothstep(0.006 * (1.0 - back * 0.8), 0.0, aside) * step(0.0, past) * pow(1.0 - back, 1.8);
		line += exp(-(aside * aside + past * past * whole * whole) * 22000.0) * 1.2;
		color += vec3(0.78, 0.95, 1.0) * line * glows * smoothstep(0.0, 0.08, flight) * smoothstep(1.0, 0.75, flight);
	}
	color += vec3(0.75, 0.85, 0.8) * (pow(to_moon, 350.0) * 0.6 + pow(to_moon, 22.0) * 0.14);
	vec2 drift = vec2(TIME * 0.012, TIME * 0.007) * (0.4 + wind * 2.5);
	float c = noise(q * 1.1 + drift) * 0.55 + noise(q * 2.7 - drift * 0.6 + 7.0) * 0.28 + noise(q * 6.3 + drift * 1.6) * 0.17;
	float cloud = smoothstep(1.02 - cover * 0.8, 1.18 - cover * 0.55, c + 0.22) * smoothstep(0.0, 0.16, d.y);
	vec3 puff = haze * (0.55 + c * 0.7) + vec3(0.6, 0.68, 0.66) * pow(to_moon, 5.0) * (1.0 - c) * 0.35;
	vec3 eye = out_there(CAMERA_POSITION_WORLD);
	vec3 air = lit_air(eye, d, 1e6);
	if (flash > 0.0) { // where the lightning comes out of the clouds, and what the clouds look like from inside
		float at_bolt = max(dot(d, normalize(struck + vec3(0.0, 260.0, 0.0) - eye)), 0.0);
		puff += PALE * flash * (pow(at_bolt, 40.0) * 1.3 + pow(at_bolt, 3.0) * 0.4) * (0.2 + 1.1 * smoothstep(0.3, 0.75, c));
	}
	puff += (burning * 0.8 + vec3(0.9, 0.17, 0.04) * fire * (0.3 + 0.7 * exp(-up * 1.6))) * (0.45 + 1.1 * c); // lit from below
	color = mix(color, puff, cloud * 0.92) + air * exp(-up * 2.2);
	color *= 1.0 - gloom * 0.93 * (1.0 - flash);
	ALBEDO = through_air(color, eye, d, 1e6);
	ALBEDO = to_light(ALBEDO);
}
"""
const BEACONS := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded;
varying vec3 at;
varying flat float when;
""" + Kaboom.NOISE + Kaboom.LOOK + Bolt.DARK + """
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	when = INSTANCE_CUSTOM.x + 2.0 * step(dark_from(at.xz).y, 0.97); // over 1 the light is out
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * seen_at(at);
}
void fragment() {
	vec3 eye = out_there(CAMERA_POSITION_WORLD), to = at - eye;
	ALBEDO = through_air(vec3(3.0, 0.12, 0.06) * (0.08 + lit(at.xz) * step(when, 1.0) * smoothstep(0.75, 0.95, sin(TIME * 2.2 + when * 6.28))), eye, normalize(to), length(to));
	ALBEDO = to_light(ALBEDO);
}
"""

var arena: Node3D
var now := {} # the weather at the moment, sliding towards the weather in `want`
var want: Dictionary = WEATHER.clear
var flash := 0.0 # how bright lightning is right now
var dim := 1.0 # less with something on your face
var strike := 6.0 # until the next lightning
var wish := 12.0 # until the next shooting star
var flight := -1.0 # how much of the way the shooting star has behind the star, below 0 for none
var streak := 1.0 # how many seconds the shooting star takes
var stares := 0.0 # how much the city looks at the player
var bolt := Bolt.new()
var env: Environment
var film := Film.new() # what becomes of all colours
var place := {} # the theme whose colours the film shows, {of: which floor, name, shade, lamp}
var shade := Color.WHITE # what isn't lit goes towards that
var airy := 1.0 # and how much light the theme has without lamps
var towers := MultiMeshInstance3D.new()
var shaft := MultiMeshInstance3D.new() # our own
var stands_under := [] # what the tower under the player's floor covers, and up to which floor the tower reaches
var stands_at := 0.0
var sky := MeshInstance3D.new()
var air := MeshInstance3D.new() # the front of a KABOOM's wave
var wash := MeshInstance3D.new() # the wave, on the player's roof
var daze := MeshInstance3D.new() # and what the wave does to the player's eyes
var rain := Rain.new() # and snow, ash and embers
var pours := 0.0 # how much rain falls right now, 0-1: none while the ash of a KABOOM falls. For everything that falling rain does (now.rain is the weather)
var list := [] # every box: [size, middle, turn, look]
var tips := [] # where the red lights go
var tops: Array[Dictionary] = [] # every tower: where the tower stands, how wide half of the tower is, and what lightning would hit
var middle := Vector3.ZERO # of our tower
var kaboom := Kaboom.new()
var moon_home := Basis() # how the moon shines
var outside := Transform3D() # where the whole city is while the floor leans, as the player sees the city from there (lean.gd)
var inks: Array[ShaderMaterial] = [] # of everything the KABOOM paints on
var painted := {} # what the inks were told last
var clouds := Clouds.new() # the sea of clouds around floor 12
var street := Street.new() # what lies down there, and who falls on the street
var beacons := MultiMeshInstance3D.new() # the lights on the tips of the towers
var laid := 0 # the tower that the whole city was made for
var topple := Topple.new() # the tower beside the player's tower that falls once
var colossus := Colossus.new() # the giant who walks behind the city, and comes nearer
var falls_one := 0 # which of `tops` that is
var beside := {} # and on which side which of `tops` may fall against the player's floor (bridge.gd)

func setup(from: Node3D, moon: Vector3) -> void:
	arena = from
	env = arena.air
	now = want.duplicate()
	for key: String in ["haze", "light"]:
		now[key] = Color(want[key])
	middle = Vector3(arena.COLS, 0, arena.ROWS) * arena.CELL / 2
	kaboom.middle = middle
	kaboom.arena = arena
	moon_home = arena.moonlight.basis
	lay_out()
	towers.material_override = arena.shaded(TOWERS, {moon = moon})
	add(towers)
	beacons.material_override = arena.shaded(BEACONS)
	add(beacons)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2.ONE * 1500
	ground.position = middle + Vector3.UP * STREET
	ground.material_override = arena.shaded(STREETS, {block = BLOCK, room = ROOM}) # a block is centred on the tower
	add(ground)
	shaft.material_override = arena.shaded(TOWERS, {moon = moon}) # a separate mesh: when the floor leans, the tower under the floor leans along
	shaft.material_override.shader = towers.material_override.shader
	add(shaft)
	clouds.setup(self, moon)
	add(clouds)
	raise_to(0, arena.ground_plan(arena.tower_seed, 1))
	sky.mesh = SphereMesh.new()
	sky.mesh.radius = 1400
	sky.mesh.height = 2800
	sky.material_override = arena.shaded(SKY, {moon = moon})
	sky.material_override.render_priority = -128 # behind everything, or the sky paints over signs in the air
	add(sky)
	rain.setup(from)
	add_child(rain)
	inks = [shaft.material_override, towers.material_override, beacons.material_override, ground.material_override, sky.material_override, clouds.material_override, Kaboom.bent("air"), Kaboom.bent("wash")]
	add_child(bolt)
	bolt.setup(self) # needs everything added above
	add_child(street)
	street.setup(arena, self)
	street.make_way(arena.ground_plan(arena.tower_seed, 1))
	add_child(topple)
	topple.setup(self, moon)
	add_child(colossus)
	colossus.setup(self, moon)
	kaboom.light.light_color = Color("ff8a30")
	kaboom.light.omni_range = 8
	kaboom.light.light_energy = 0
	kaboom.light.hide()
	add_child(kaboom.light)
	for pane: MeshInstance3D in [air, wash, daze]:
		pane.mesh = QuadMesh.new()
		pane.material_override = Kaboom.bent({air: "air", wash: "wash", daze: "daze"}[pane])
		pane.hide()
		add(pane)
	air.mesh.subdivide_width = 40
	for ink in inks:
		ink.set_shader_parameter("middle", Vector2(middle.x, middle.z))
		ink.set_shader_parameter("street", STREET)
	look_about()
	shade = place.shade
	airy = place.airy
	film.make(Film.YOURS)
	film.make(place.name)
	apply()

func lay_out() -> void:
	laid = arena.tower_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["city", laid])
	list.clear()
	tips.clear()
	for t in tops:
		if t.has("ruin"): # what is left of the skyscraper that fell (bridge_look.gd)
			t.ruin.queue_free()
	tops.clear()
	skyline(rng)
	for i in Topple.SPARE:
		list.append([Vector3.ZERO, Vector3(5000, 0, 0), 0.0, Color()])
	towers.multimesh = boxes(list, BoxMesh.new())
	beacons.multimesh = boxes(tips, BoxMesh.new())

# The player has joined friends who are on another tower by now, so what's around the tower is another city.
func move_to_friends() -> void:
	if arena.tower_seed == laid:
		return
	lay_out()
	street.lay_down(self)
	topple.stands()
	colossus.stands()
	street.make_way(arena.ground_plan(arena.tower_seed, maxi(arena.wave, 1)))

# Fills the list with every tower but ours.
func skyline(rng: RandomNumberGenerator) -> void:
	for x in range(-9, 10):
		for z in range(-9, 10):
			var far := maxi(absi(x), absi(z))
			if far == 0 or x == 0 and z == -1 or far > 5 and rng.randf() < 0.3:
				continue
			var at := middle + Vector3(x, 0, z) * BLOCK + Vector3(signi(x), 0, signi(z)) * ROOM
			if x == 1 and z == -1:
				falls_one = tops.size()
				building(at, Topple.WIDE.x, Topple.WIDE.y, Topple.TALL, rng, Topple.KINDS[rng.randi() % Topple.KINDS.size()])
			elif x == 5 and z == 0: # the dead giant leans there (colossus.gd)
				building(at + Vector3(16, 0, 0), 34, 34, 350, rng, 2)
			elif Vector2i(x, z) in Bridge.SIDES:
				beside[Vector2i(x, z)] = tops.size()
				Bridge.Look.raise(self, at, Vector2i(x, z), rng)
			else:
				fill_block(at, far, rng, 85.0 if x == 1 and z == 0 else view(x, z)) # that tower falls past there

# On one side the player always looks far out over the city, from floor 3 on: there the towers stay low, and there the giant walks (colossus.gd).
func view(x: int, z: int) -> float:
	return 112.0 + 14 * x if x > 0 and x < 8 and absi(z) <= x * 0.65 else INF

func add(m: GeometryInstance3D) -> void:
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3.ONE * -3000, Vector3.ONE * 6000)
	add_child(m)

static func boxes(from: Array, mesh: Mesh) -> MultiMesh:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.use_custom_data = true
	all.mesh = mesh
	all.instance_count = from.size()
	for i in from.size():
		all.set_instance_transform(i, Transform3D(Basis(Vector3.UP, from[i][2]) * Basis.from_scale(from[i][0]), from[i][1]))
		all.set_instance_custom_data(i, from[i][3])
	return all

# One box of a tower. base and top are heights above the street.
func tier(at: Vector3, wide: float, deep: float, base: float, top: float, look: Color, turn := 0.0) -> void:
	list.append([Vector3(wide, top - base, deep), Vector3(at.x, STREET + (base + top) / 2, at.z), turn, look])

func mast(at: Vector3, base: float, tall: float, thick: float, look: Color) -> void:
	tier(at, thick, thick, base, base + tall * 0.6, look)
	tier(at, thick * 0.45, thick * 0.45, base + tall * 0.6, base + tall, look)
	tips.append([Vector3.ONE * maxf(1.4, thick * 0.6), Vector3(at.x, STREET + base + tall, at.z), 0.0, Color(randf(), 0, 0, 0)])

# A block of the city: one giant, or a few towers that are merely tall. Close blocks leave gaps to see past.
func fill_block(at: Vector3, far: int, rng: RandomNumberGenerator, most := INF) -> void:
	var giant := most == INF and rng.randf() < (0.22 if far == 1 else 0.3 if far < 5 else 0.42)
	var spots := [Vector3.ZERO] if giant else [Vector3(-10, 0, -10), Vector3(10, 0, -10), Vector3(-10, 0, 10), Vector3(10, 0, 10)]
	for spot: Vector3 in spots:
		if not giant and rng.randf() < 0.12:
			continue
		var tall := rng.randf_range(210, 330) if giant else rng.randf_range(60, 185)
		if far > 4:
			tall *= 1.25
		if giant and rng.randf() < 0.16:
			tall *= 1.45 # one you can't stop looking at
		var from_grave := at + spot - middle + Vector3(0, 0, GRAVE)
		if absf(angle_difference(atan2(from_grave.x, from_grave.z), atan2(arena.moon_way.x, arena.moon_way.z))) < 0.3: # from there you can see the moon
			tall = minf(tall, from_grave.length() * 0.6)
		tall = minf(tall, most)
		var wide := rng.randf_range(24, 33) if giant else rng.randf_range(13, 18.5)
		building(at + spot, wide, wide * rng.randf_range(0.75, 1.0), tall, rng)

func building(at: Vector3, wide: float, deep: float, tall: float, rng: RandomNumberGenerator, kind := -1) -> void:
	var first := list.size()
	var look := Color(rng.randf(), rng.randf() * 0.999, rng.randf_range(0.06, 0.32), STREET + tall)
	var tip := tips.size()
	match kind if kind >= 0 else rng.randi() % (8 if tall > 190 else 5):
		0, 1: # stepped back again and again, like the old towers
			var base := 0.0
			var steps := rng.randi_range(3, 5)
			for i in steps:
				var top := tall * (0.42 + 0.58 * (i + 1.0) / steps)
				var in_by := 1 - i * rng.randf_range(0.13, 0.17)
				tier(at, wide * in_by, deep * in_by, base, top, look)
				if i == 1: # wings
					tier(at, wide * 1.04, deep * 0.5, 0, top * 0.8, look)
				base = top
			if tall > 150 or rng.randf() < 0.3:
				mast(at, tall, tall * rng.randf_range(0.12, 0.24), wide * 0.12, look)
		2: # a plain slab with a machine room, a water tank and an aerial
			tier(at, wide, deep, 0, tall, look)
			tier(at, wide * 0.5, deep * 0.5, tall, tall + 5, look)
			tier(at + Vector3(wide * 0.3, 0, deep * 0.25), 3, 3, tall, tall + 6, Color(look.r, 0.1, 0, 9999))
			if rng.randf() < 0.5:
				mast(at + Vector3(-wide * 0.25, 0, 0), tall, 18, 1.2, look)
		3: # two halves of different height
			tier(at + Vector3(-wide * 0.24, 0, 0), wide * 0.5, deep, 0, tall, look)
			tier(at + Vector3(wide * 0.24, 0, deep * 0.06), wide * 0.48, deep * 0.86, 0, tall * 0.8, look)
			tips.append([Vector3.ONE * 1.4, Vector3(at.x - wide * 0.24, STREET + tall + 1, at.z), 0.0, Color(rng.randf(), 0, 0, 0)])
		4: # still being built: bare floors at the top, and a crane
			tier(at, wide, deep, 0, tall * 0.8, look)
			for i in 6:
				tier(at, wide * 0.96, deep * 0.96, tall * (0.8 + i * 0.033), tall * (0.8 + i * 0.033) + 0.8, Color(look.r, 0.1, 0, 9999))
			tier(at, wide * 0.3, deep * 0.3, tall * 0.8, tall, Color(look.r, 0.1, 0, 9999))
			# On the side away from us, with the crane's long arm swung out past us or away. The arm would reach right across our floor.
			var out := at + Vector3(wide * 0.4 * (1 if at.x > middle.x else -1), 0, 0)
			var turn := atan2(at.x - middle.x, at.z - middle.z) + rng.randf_range(0.4, 1.4) * (1 if rng.randf() < 0.5 else -1)
			tier(out, 1.6, 1.6, tall * 0.7, tall + 26, Color(look.r, 0.1, 0, 9999))
			tier(out + Vector3(sin(turn), 0, cos(turn)) * 14, 1.3, 46, tall + 22, tall + 23.6, Color(look.r, 0.1, 0, 9999), turn)
			tips.append([Vector3.ONE * 1.5, Vector3(out.x, STREET + tall + 27, out.z), 0.0, Color(rng.randf(), 0, 0, 0)])
		5: # twisting on the way up
			for i in 14:
				tier(at, wide * (0.86 - i * 0.022), deep * (0.86 - i * 0.022), tall * i / 14, tall * (i + 1) / 14, look, i * 0.075)
			mast(at, tall, tall * 0.1, 3, look)
		6: # a needle of bundled shafts that drop away one by one
			for i in 7:
				var way := TAU * i / 6
				var out := Vector3(cos(way), 0, sin(way)) * wide * (0.3 if i < 6 else 0.0)
				tier(at + out, wide * 0.4, wide * 0.4, 0, tall * (0.5 + 0.07 * i) if i < 6 else tall, look, way)
			mast(at, tall, tall * 0.3, wide * 0.1, look)
		7: # thin glass with a hole through the top
			tier(at, wide * 0.7, deep * 0.45, 0, tall * 0.84, look)
			for side: float in [-1, 1]:
				tier(at + Vector3(side * wide * 0.27, 0, 0), wide * 0.16, deep * 0.45, tall * 0.84, tall * 0.96, look)
			tier(at, wide * 0.7, deep * 0.45, tall * 0.96, tall, look)
			tips.append([Vector3.ONE * 1.5, Vector3(at.x, STREET + tall + 1, at.z), 0.0, Color(rng.randf(), 0, 0, 0)])
	tops.append({at = at, half = wide / 2, look = look, first = first, many = list.size() - first, tip = tip, tips = tips.size() - tip, foot = tips[tip][1] if tips.size() > tip else Vector3(at.x, STREET + tall, at.z)})

# Our own tower reaches up to just under the floor the player is on. A ledge runs around the tower under every row
# of windows (3.6 m, like style 0 in TOWERS): a zombie that climbs the tower needs something to hold on to (debt.gd).
func raise_to(y: float, plan: Array) -> void:
	stands_under = plan
	stands_at = y
	stands_up()
	arena.bleeds.moves_in(y, plan)
	clouds.stands_on(plan)
	if street.spots:
		street.make_way(plan)

# The tower under the floor, without the tunnels that the worm has eaten into the tower (tunnel.gd).
func stands_up() -> void:
	var top: float = stands_at - arena.SLAB_H - 0.02
	var all := []
	var wall := Color(0.37, 0.05, 0.24, 9999)
	for r: Rect2 in arena.Worm.Tunnel.around(arena, stands_at, stands_under):
		var at := Vector3(r.get_center().x, 0, r.get_center().y)
		all.append([Vector3(r.size.x, top - STREET, r.size.y), at + Vector3.UP * (top + STREET) / 2, 0.0, wall])
		for i in LEDGES:
			var high := STREET + (floorf((top - STREET) / ROW) - i) * ROW
			all.append([Vector3(r.size.x + LEDGE * 2, 0.3, r.size.y + LEDGE * 2), at + Vector3.UP * high, 0.0, Color(0.37, 0.05, 0, 9999)])
	shaft.multimesh = boxes(all, BoxMesh.new())

# The floor the player is on leans, or a crane has carried the floor off. The floor never moves, so the whole city goes the other way.
# ours: how the tower under the player goes, if not like the rest (lift.gd).
func tilt(to: Transform3D, ours: Variant = null) -> void:
	outside = to
	for ink: ShaderMaterial in inks:
		var here: Transform3D = to if ink != inks[0] else ours if ours != null else to if arena.crane else Transform3D() # our own tower leans along with the player, unless a crane has taken the floor off the tower
		ink.set_shader_parameter("outside", Projection(here))
		ink.set_shader_parameter("inside", Projection(here.affine_inverse()))
	sky.basis = to.basis
	street.air.transform = to
	arena.moon.position = to * (arena.moon_way * 1250)
	arena.bits.tell("upwards", to.basis.y)

func turn_to(name: String) -> void:
	want = WEATHER[name]

func _process(delta: float) -> void:
	if not env or get_tree().paused:
		return
	var k := 1 - exp(-delta * 0.35)
	var aim := clouds.within(want)
	for key: String in aim:
		now[key] = now[key].lerp(Color(aim[key]), k) if aim[key] is String else lerpf(now[key], aim[key], k)
	sky.global_position = arena.player.camera.global_position
	var bad: bool = arena.wave > 0 and not arena.over and not is_below() and (arena.danger.level > 0.72 or arena.player.health < arena.player.max_health * 0.3)
	stares = move_toward(stares, float(bad), delta / (5.0 if bad else 9.0))
	bolt.step(delta)
	flash = bolt.level * (1.0 if bolt.is_near() else 0.45) # far away the city gets less light and less contrast
	look_about()
	shade = shade.lerp(place.shade, 1 - exp(-delta * 1.1))
	airy = lerpf(airy, place.airy, 1 - exp(-delta * 1.1))
	film.turn_to(place.name, delta)
	arena.only_here(kaboom.step.bind(delta))
	if now.storm > 0.12 and kaboom.fire < 0.3 and not (arena.collapse and arena.collapse.wayout): # one light at a time, and none in the morning
		strike -= delta
		if strike <= 0:
			strike = randf_range(5, 16) / now.storm
			bolt.comes()
	flight = flight + delta / streak if flight >= 0 and flight < 1 else -1.0
	wish -= delta
	if wish <= 0:
		wish = randf_range(15, 45)
		if now.clouds < 0.75 and kaboom.fire <= 0:
			shooting_star()
	apply()

# Somewhere in the part of the sky that the player can see, down at a slant. One in five is a big one.
func shooting_star() -> void:
	var big := randf() < 0.2
	var ahead: Vector3 = arena.player.camera.global_basis.get_euler() # only which way the player looks matters
	var turn := ahead.y + randf_range(-0.55, 0.55)
	var side := (1.0 if randf() < 0.5 else -1.0) * (randf_range(0.8, 1.2) if big else randf_range(0.45, 0.8))
	var high := randf_range(0.7, 1.1) # lower, the towers are in the way
	var way := func(yaw: float, up: float) -> Vector3: return Vector3.FORWARD.rotated(Vector3.RIGHT, up).rotated(Vector3.UP, yaw)
	var s: ShaderMaterial = sky.material_override
	s.set_shader_parameter("star_from", way.call(turn - side / 2, high))
	s.set_shader_parameter("star_to", way.call(turn + side / 2, high - randf_range(0.2, 0.45)))
	s.set_shader_parameter("glows", 9.0 if big else 4.5)
	streak = randf_range(1.5, 2.1) if big else randf_range(0.8, 1.2)
	flight = 0.0

# Halfway up the stairs the player is in the colours of the next floor already.
func look_about() -> void:
	var n := maxi(arena.wave, 1)
	if not arena.is_dark() and arena.goes_up(arena.FLOOR_H * 0.4):
		n += 1
	var of := [arena.tower_seed, n, Film.Floors.picked.get(n)]
	if place.get("of") != of:
		var theme: Dictionary = Film.Floors.theme(arena.tower_seed, n)
		place = {of = of, name = theme.name, shade = Film.even(Color(theme.shade)), lamp = Color(theme.lamp), airy = theme.get("air", 1.0)}

func _physics_process(delta: float) -> void:
	if not get_tree().paused:
		arena.only_here(kaboom.roll.bind(delta))

# Into one of the towers, or down on your own roof if you say where. (bolt.gd)
func lightning(at: Variant = null) -> void:
	bolt.strike(at)

func gust() -> Vector3:
	return kaboom.way * (-34 * kaboom.murk + 13 * kaboom.returns()) + (arena.arrival.gust() if arena.arrival else Vector3.ZERO) if not is_below() else Vector3.ZERO

# Whether you look at all this from your grave, where the light is always the same and your eyes are always clear.
func is_below() -> bool:
	return arena.hud and arena.hud.grave and arena.hud.grave.is_in()

# From the tower the streets glow far down there. A player who stands down there sees no glow on the walls, only dim windows (yew.gd). much: how far the player is there, 0-1.
func goes_down(much: float) -> void:
	for ink: ShaderMaterial in [towers.material_override, shaft.material_override]:
		ink.set_shader_parameter("streetlight", 1 - 0.96 * much)

func apply() -> void:
	var below := is_below()
	var up := float(not below) # what happens up there: nothing of that is to be seen from the player's grave
	var fire: float = kaboom.fire * up
	var glare: float = kaboom.glare * up
	var murk: float = kaboom.murk * up
	var since: float = kaboom.since if not below else 999.0
	var cover: float = arena.cover * up
	var lit: float = flash * up # the game may stand still in the middle of one
	var choked: float = topple.veil * up # the dust of the fallen tower
	var thick: float = now.fog + murk * 0.035 + choked * 0.032
	# On a floor the player has come back to there's nothing but the dark: out in the open the dark closes in around the player, the whole city has gone
	# out and the moon is a dead red disc. Only lightning shows the player the rest of the floor, for half a second.
	var gloom: float = arena.gloom * (1 - fire) * up
	var out: float = gloom * (1 - cover)
	var dusk: float = arena.rush.dusk * up # a cloud before the moon, when the enemies are about to come (rush.gd)
	var tone: Color = shade if not below else Color.WHITE
	var haze: Color = Film.toned(now.haze, tone, 0.6 * up).lerp(Topple.DUST, choked * 0.8).darkened(dusk * 0.72)
	env.volumetric_fog_density = thick + gloom * 0.022 + out * 0.035 * (1 - lit * 0.9)
	env.volumetric_fog_emission = haze.darkened(cover * 0.6).lerp(Color("8a3a18"), fire * 0.55 + murk * 0.3).lerp(Color("030405").lerp(Color("3c4658"), lit * (1 - cover)), maxf(gloom * 0.8, out)) # what's far away in there is only dark
	env.background_color = haze
	env.glow_intensity = 0.55 + dusk * 0.1 # so that eyes and lamps have a halo in the dark
	env.ambient_light_color = Film.toned(now.light, tone, 0.7 * up).lerp(Color("ff8a4a"), fire * 0.55).lerp(Color("ffd9a8"), glare)
	env.ambient_light_energy = 0.24 * lerpf(1, airy, up * (1 - gloom)) * (1 - dusk * lerpf(0.68, 0.3, cover)) * (1 - cover * 0.45) * (1 - gloom * 0.3) * (1 - out * 0.35) + fire * 0.12 + glare * 0.5
	var soft: bool = arena.lines.Settings.now.soft # the limit for flashes works on the picture before the exposure and the film (glare.gd)
	# Too much light for the player's eyes: who looks at the flash sees nothing but white, and who looks away a glaring roof with hard shadows.
	env.tonemap_exposure = pow(2, glare * lerpf(1.6, 6.0, smoothstep(-0.3, 0.6, -arena.player.camera.global_basis.z.dot(kaboom.way))) * (1 - cover * 0.4)) if glare > 0 and not soft else 1.0
	env.adjustment_color_correction = film.here if not below and not (arena.arrival and arena.arrival.stage == "lies") else film.stock[Film.YOURS] # the menu's colours stay until the rope pulls, or the light jumps at the click
	env.adjustment_brightness = lerpf(1, dim, up) * (1 + glare * 0.6 * float(not soft)) * (1 - 0.3 * arena.debt.still * up)
	# There's only one light for all of the outside. The fire has the light first, low and long, and then the moon gets the light back.
	var moon: DirectionalLight3D = arena.moonlight
	var burning: bool = since < MOON_BACK
	moon.basis = Basis.looking_at(-kaboom.shines()) if burning else outside.basis * moon_home # a fire's shadows show where the player is safe, and safety is worked out on the floor
	if burning:
		moon.light_energy = fire * (1.5 + 3 * kaboom.nears()) * (1 - smoothstep(MOON_BACK - 6, MOON_BACK, since)) + glare * 7 \
			+ arena.MOONLIGHT * (1 - smoothstep(0, kaboom.SWELL, since)) # or the floor gets darker first
		moon.light_color = Color("ff7a30").lerp(Color("ffd29a"), glare)
	else:
		moon.light_energy = arena.MOONLIGHT * smoothstep(MOON_BACK, MOON_BACK + 5, since) * (1 - choked * 0.75) * (1 - gloom * 0.4) * (1 - out * 0.72) * (1 - dusk * 0.78)
		moon.light_color = Film.toned(Color("c4dccb"), tone, 0.45 * up)
	bolt.shine(env, moon, up, burning)
	moon.light_specular = 1 - gloom # or in a bolt of lightning every stain on the floor is a white square
	arena.moonlit.albedo_color = Color("d9e6c4").lerp(Color("c8401c"), minf(fire * 1.6, 1)).lerp(Color("5a2c16"), murk).lerp(Color("2a3432"), dusk * 0.8).lerp(Color("3a0b06"), gloom) # through the smoke
	var paint: Dictionary = kaboom.look()
	if below:
		paint.merge({glare = 0.0, fire = 0.0, dust = 0.0, power = 1.0, power_was = 1.0, front = 9999.0}, true)
	paint.haze = haze.lerp(Color("5a2c16"), murk).lerp(Color("030405").lerp(Color("2c3644"), lit), gloom * 0.92)
	paint.haze = Vector3(paint.haze.r, paint.haze.g, paint.haze.b) # plain numbers: the engine turns a Color into light (paint.gd)
	paint.power *= 1 - gloom * 0.97
	paint.power_was *= 1 - gloom * 0.97
	paint.thick = thick
	paint.flash = lit
	paint.struck = bolt.foot
	paint.cut = Vector2(arena.rush.side.x, arena.rush.side.z)
	paint.cut_too = Vector2(arena.rush.other_side.x, arena.rush.other_side.z)
	paint.cuts = arena.rush.cuts * (1 - fire) * up
	var carried: Vector3 = arena.lean.gone # the wave meets you where you are, and not where you'd be without the crane
	paint.zero += Vector2(carried.x, carried.z)
	paint.yours = Vector2(middle.x + carried.x, middle.z + carried.z)
	paint.roof = arena.floor_y(maxi(arena.wave, 1)) + carried.y
	paint.high = arena.player.position.y + carried.y - STREET + 40 # over your roof, however high that is
	for ink: ShaderMaterial in [towers.material_override, shaft.material_override]:
		ink.set_shader_parameter("stares", smoothstep(0.0, 1.0, stares))
	for key: String in paint: # hardly anything changes from one frame to the next
		if painted.get(key) != paint[key]:
			for ink in inks:
				ink.set_shader_parameter(key, paint[key])
	painted = paint
	clouds.step(get_process_delta_time(), place.lamp * (1 - dusk) * (1 - gloom), (1 - dusk * 0.78) * (1 - gloom * 0.85) * (1 - fire * 0.7))
	air.visible = since > 2.4 and since < kaboom.ARRIVES + kaboom.CROSSES + 0.3
	wash.visible = since > 3.0 and since < kaboom.ARRIVES + kaboom.CROSSES + 0.7
	var dazed: float = arena.player.fall.daze
	daze.visible = (dazed > 0.01 or arena.player.fall.lids < 1) and not (arena.hud and arena.hud.grave and arena.hud.grave.eye.current) and not arena.soul.rides()
	daze.material_override.set_shader_parameter("twice", arena.player.fall.twice)
	daze.material_override.set_shader_parameter("lids", arena.player.fall.lids)
	daze.material_override.set_shader_parameter("much", dazed)
	daze.material_override.set_shader_parameter("clock", kaboom.clock)
	var s: ShaderMaterial = sky.material_override
	s.set_shader_parameter("cover", minf(now.clouds + dusk * 0.5 + choked, 1))
	s.set_shader_parameter("gloom", gloom)
	s.set_shader_parameter("wind", now.wind)
	s.set_shader_parameter("flight", flight)
	var ash := smoothstep(kaboom.ARRIVES, kaboom.ARRIVES + 2, since) * fire * lerpf(0.3, 1, smoothstep(22, 13, since))
	pours = now.rain * (1 - smoothstep(0.0, 0.6, ash)) # drops, rings, splashes on the gun and the sound stop together, and come back together (the user: the rings went on without any rain)
	rain.step(get_process_delta_time(), now, now.wind * (1 - arena.rush.hush * up), gust(), ash, want == WEATHER.ember) # the wind drops before the enemies come
