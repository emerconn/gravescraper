extends GPUParticles3D
# Everything that falls from the sky: rain, snow, and the ash and embers after a KABOOM. The graphics chip moves every drop, and one draw shows all of the drops.
# A drop ends exactly where the drop hits: the engine draws how high everything lies, seen from above (`field`), and every drop asks that picture.
# So nothing falls under a roof, and floors, crates, parapets, enemies and walls all get wet alike. Where a drop hits, the same drop flies apart in blocks.

const MANY := 9000 # in a storm
const BLOCKS := 7 # to a drop: three make the falling drop, and all of the blocks fly when the drop hits
const LAST_FLAKE := 20.0 # seconds that the slowest flake needs down from the sky
const FIELD := Vector3(32, 24, 32) # metres around the player that the picture shows
const FRESH := 0.1 # seconds between two pictures, because enemies walk. A picture draws the whole floor once more, some 280 draws. With nobody there three times as long
const ONLY_RAIN := 1 << 24 # the render layer that no camera sees, only the rain: grating, which has gaps, and glass roofs, which the picture leaves out

const EDGES := 64 # near the player, that water drips from
const BLASTS := 4 # explosions at once that push the rain aside
const FRONT := 48.0 # m/s: slower than real life, or nobody would see the front run out
const FALLS := """
shader_type particles;
render_mode disable_force, disable_velocity;
uniform vec3 eye;
uniform vec3 ahead; // the way the player looks, flat
uniform vec3 fall = vec3(0.0, -21.0, 0.0); // metres a second
uniform vec3 drifts = vec3(0.0, -1.5, 0.0); // the same for flakes and ash
uniform float snow = 0.0;
uniform float ember = 0.0; // embers from a boiler rise
uniform float ash = 0.0; // share of the drops that are burning ash
uniform vec4 gun; // where the back of the gun is that the player holds, and how much falls on the gun
uniform vec3 muzzle;
uniform vec4 edges[EDGES]; // where water drips from: the middle of an edge 2 m long, and which way the edge runs (0 along x, 1 along z)
uniform int dripping = 0; // how many of the edges are there
uniform vec4 blasts[BLASTS]; // where something has just exploded, and how far the blast reaches
uniform vec2 fronts[BLASTS]; // how far the front of each blast had got a frame ago, and now
const uint ON_GUN = 16u; // the first drops only ever hit the gun,
const uint DRIPS = 5u; // and the next only drip from edges, five from each
const float HIGH = 10.0; // metres over the eyes where a drop begins
const float LASTS = 0.4; // seconds a drop flies apart
const vec2 THROWS = vec2(9.0, 34.0); // m/s that a blast throws a drop, at the end of the blast's reach and more towards the middle. The drops fall at 21
#include "res://game/dice.gdshaderinc"
#include "res://game/gusts.gdshaderinc"

vec3 gusts(vec3 at) { // metres a second, sideways
	vec2 all = vec2(0.0);
	for (int back = 0; back < 2; back++) {
		float dies, since;
		vec2 blows = gust(at.xz, back, dies, since);
		all += blows * (exp(-dies * since) - exp(-6.0 * dies * since));
	}
	return vec3(all.x, 0.0, all.y) * 4.8;
}

float dice(inout uint s) {
	s = s * 747796405u + 2891336453u;
	uint k = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;
	return float((k >> 22u) ^ k) / 4294967296.0;
}
// CUSTOM: seconds since the hit (-1: falls, -2: waits until more rain falls), what the drop is (0 rain, 1 snow, 2 ash, 3 ember), a number of the drop's own, how big.
void process() {
	uint s = INDEX * 7919u + 13u;
	float mine = dice(s), far = step(0.72, dice(s)); // every fourth drop falls further away, where no splash shows
	s = NUMBER * 9973u + uint(TIME * 977.0) * 26699u + INDEX * 104729u + RANDOM_SEED;
	s = s * 747796405u + 2891336453u;
	if (INDEX < ON_GUN) {
		CUSTOM.x += DELTA;
		if (RESTART || CUSTOM.x > 0.2) {
			CUSTOM = vec4(-0.4 * dice(s), 4.0, dice(s), (0.14 + 0.16 * dice(s)) * step(dice(s), gun.w * 1.5));
		}
		TRANSFORM = mat4(1.0);
		TRANSFORM[3].xyz = mix(gun.xyz, muzzle, CUSTOM.z) + vec3(0.02 * fract(CUSTOM.z * 57.0) - 0.01, 0.0, 0.02 * fract(CUSTOM.z * 91.0) - 0.01); // the hits go with the gun
	} else {
		bool again = RESTART || CUSTOM.x < -1.5;
		float kind = CUSTOM.y;
		vec3 way = kind < 0.5 ? fall + gusts(TRANSFORM[3].xyz) : kind > 4.5 ? VELOCITY : drifts + 0.35 * gusts(TRANSFORM[3].xyz);
		if (!again) { // USERDATA1.yzw: how fast an explosion throws the drop. Falls off soon, and the drop falls again
			for (int i = 0; i < BLASTS; i++) {
				vec3 from = TRANSFORM[3].xyz - blasts[i].xyz;
				float away = length(from);
				if (away >= fronts[i].x && away < fronts[i].y && away < blasts[i].w) {
					float much = 1.0 - away / blasts[i].w;
					again = again || much > 0.72 && CUSTOM.x < 0.0 && kind < 0.5; // in the fire there is no water
					USERDATA1.yzw += (from / max(away, 0.3) + vec3(0.0, 0.25, 0.0)) * (THROWS.x + THROWS.y * much) * (0.7 + 0.6 * CUSTOM.z);
				}
			}
			USERDATA1.yzw *= exp(-DELTA * (kind > 0.5 && kind < 4.5 ? 1.5 : 2.6));
			way += USERDATA1.yzw * step(CUSTOM.x, -0.01);
		}
		TRANSFORM[0].xyz = way; // DROP lays the blocks of the drop along the way
		if (!again && CUSTOM.x >= 0.0) {
			CUSTOM.x += DELTA;
			again = CUSTOM.x > (kind < 0.5 ? LASTS : 1.3);
		} else if (!again) {
			if (kind > 4.5 && USERDATA1.x > 0.0) { // the drop hangs and grows
				USERDATA1.x -= DELTA;
			} else if (COLLIDED && ember < 0.5) {
				float under = abs(COLLISION_DEPTH) / max(abs(COLLISION_NORMAL.y), 0.02), falls_by = max(-way.y, 0.5); // metres below the surface there. The engine says both numbers with a minus: a floor faces down
				if (under < falls_by * DELTA * 1.6 + 0.25) {
					TRANSFORM[3].xyz -= way * under / falls_by;
					TRANSFORM[1].xyz = abs(COLLISION_NORMAL.y) > 0.5 ? COLLISION_NORMAL * sign(COLLISION_NORMAL.y) : vec3(0.0, 1.0, 0.0);
					CUSTOM.xy = vec2(0.0, kind > 4.5 ? 0.0 : kind);
				} else if (TRANSFORM[3].y + under < eye.y + 0.7) { // against the side of an enemy, a crate or a parapet
					TRANSFORM[3].xyz -= way * DELTA;
					TRANSFORM[1].xyz = normalize(vec3(-way.x, 0.6, -way.z));
					CUSTOM.x = 0.0;
				} else { // the wind has blown the drop in under a roof
					again = true;
				}
			} else {
				VELOCITY.y -= 9.8 * DELTA; // only a drip gets faster
				TRANSFORM[3].xyz += way * (0.9 + 0.25 * CUSTOM.z) * DELTA;
				if (kind > 0.5 && kind < 4.5) {
					TRANSFORM[3].xyz += vec3(cos(TIME * 1.3 + CUSTOM.z * 40.0), 0.0, -sin(TIME * 1.1 + CUSTOM.z * 71.0)) * 0.55 * DELTA;
				}
				vec3 off = TRANSFORM[3].xyz - eye;
				again = off.y < -HIGH;
				if (off.y > HIGH + 14.0) { // the player falls faster than the rain
					TRANSFORM[3].y -= 2.0 * HIGH;
				}
				if (kind > 0.5 && kind < 4.5 && length(off.xz) > 15.0) { // the player walks, and flakes left behind come in again ahead
					TRANSFORM[3].xz -= off.xz * 1.95;
				}
			}
		}
		if (again) {
			USERDATA1.yzw = vec3(0.0);
			bool hot = mine > 1.0 - ash;
			float slow = max(max(snow, ember), float(hot));
			CUSTOM = vec4(-1.0, hot ? (dice(s) > 0.55 ? 3.0 : 2.0) : ember > 0.5 ? 3.0 : snow, dice(s), 0.7 + 0.6 * dice(s));
			float turn = dice(s) * 6.283, out_ = far > 0.5 && slow < 0.5 ? 12.0 + 20.0 * dice(s) : 14.0 * pow(dice(s), 0.66);
			vec3 at = vec3(cos(turn), 0.0, sin(turn)) * out_ + ahead * (slow > 0.5 ? 0.0 : 5.0);
			way = slow > 0.5 ? drifts : fall;
			float high = ember > 0.5 ? dice(s) * 2.0 * HIGH - HIGH : RESTART ? dice(s) * 24.2 - 1.7 : HIGH + 8.0 * dice(s); // spread out, or all drops hit at the same time, and the rain beats like waves. At the start over a whole round, the splash too: 1.15 seconds
			at += way * ((high + 1.7) / min(way.y, -0.5)) * step(slow, 0.5); // so the drop comes down there
			at.y = high;
			TRANSFORM = mat4(1.0);
			TRANSFORM[3].xyz = eye + at;
			TRANSFORM[0].xyz = way;
			if (!hot && mine > AMOUNT_RATIO) {
				CUSTOM.x = -2.0;
			}
			if (INDEX < ON_GUN + uint(dripping) * DRIPS && snow + ember + ash < 0.1 && AMOUNT_RATIO > 0.1) {
				vec4 edge = edges[(INDEX - ON_GUN) / DRIPS];
				float along = dice(s) * 2.0 - 1.0;
				CUSTOM = vec4(-1.0, 5.0, dice(s), 0.9 + 0.5 * dice(s));
				TRANSFORM[3].xyz = edge.xyz + vec3(1.0 - edge.w, 0.0, edge.w) * floor(along * 16.0) / 16.0;
				VELOCITY = vec3(0.0, -0.4, 0.0);
				USERDATA1.x = 0.15 + 0.9 * dice(s);
			}
		}
	}
}
"""
const DROP := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
#include "res://game/around.gdshaderinc"
render_mode skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled, blend_mix, specular_disabled;
uniform float clear = 0.6; // metres before the eyes where nothing shows
uniform float dust = 0.0; // 1: flakes are the dust of the fallen tower
varying flat vec4 paint;
varying flat float glows;
varying vec3 there;

float dice(float n, float k) {
	return fract(sin(n * 91.7 + k * 12.9898) * 43758.5453);
}
void vertex() {
	// VERTEX is a corner of one of the three sides of a block that can be seen, UV.x says which block
	int n = int(UV.x + 0.5);
	float t = INSTANCE_CUSTOM.x, kind = INSTANCE_CUSTOM.y, mine = INSTANCE_CUSTOM.z, big = INSTANCE_CUSTOM.w, k = float(n);
	vec3 at = MODEL_MATRIX[3].xyz, eye = CAMERA_POSITION_WORLD, size = vec3(0.0);
	float far = distance(at, eye), dot_ = far / 900.0; // about a dot of the screen
	mat3 turn = mat3(1.0);
	glows = 0.0;
	paint = vec4(0.62, 0.74, 0.82, 0.5);
	if (kind < 0.5 && t < 0.0) { // rain: a thick head and a thin tail
		if (n < 3) {
			vec3 y = normalize(MODEL_MATRIX[0].xyz), x = normalize(cross(y, vec3(0.3, 0.1, 1.0)));
			turn = mat3(x, y, cross(x, y));
			float near = smoothstep(1.4, 3.0, far), wide = ((n == 0 ? 0.017 : n == 1 ? 0.011 : 0.006) * big + 0.35 * dot_) * near; // right before the eyes a drop would be a bar that hides enemies
			size = vec3(wide, n == 0 ? 0.1 : n == 1 ? 0.22 : 0.3, wide);
			at -= y * (n == 0 ? 0.05 : n == 1 ? 0.21 : 0.47);
			paint.a = (n == 0 ? 0.75 : n == 1 ? 0.5 : 0.3) * near;
		}
	} else if (kind < 0.5 || (kind > 3.5 && kind < 4.5 && t > 0.0)) { // the hit: blocks fly up and out, and one stands in the middle
		vec3 up = normalize(MODEL_MATRIX[1].xyz), x = normalize(cross(up, abs(up.x) > 0.7 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0))), z = cross(x, up);
		// No two hits alike (the user: with six blocks in an even star after every drop the rain looked "way too perfect"). What the hit is: a tick, an uneven crown, a column with a bead, or now and then a fat one
		float what = dice(mine, 51.0), much = mix(0.5, 1.5, pow(dice(mine, 52.0), 1.7)) * (what > 0.94 ? 1.35 : 1.0), lasts = mix(0.45, 1.0, dice(mine, 53.0));
		float whole = min(t / ((kind > 3.5 ? 0.2 : 0.4) * lasts), 1.0), luck = dice(mine, k + 17.0);
		float around_ = 6.283 * (mine * 7.0 + luck + 0.35 * k), spin = 6.283 * dice(mine, k + 29.0);
		vec3 blown = vec3(MODEL_MATRIX[0].x, 0.0, MODEL_MATRIX[0].z) * 0.09; // the wind pushes the splash over
		big *= much;
		turn = mat3(vec3(cos(spin), 0.0, -sin(spin)), vec3(0.0, 1.0, 0.0), vec3(sin(spin), 0.0, cos(spin)));
		if (n == 0) { // a flat patch of water, and out of the patch a column
			float tall = what < 0.4 ? 0.2 : what > 0.72 && what < 0.94 ? 1.25 : 0.4 + 0.5 * luck;
			float high = 0.12 * tall * big * sin(min(whole * 1.5, 1.0) * 3.14);
			size = mix(vec3(0.007 + 0.008 * luck, high, 0.007 + 0.008 * luck) * vec3(sqrt(big), 1.0, sqrt(big)), vec3((0.04 + 0.06 * luck) * big, 0.007, (0.04 + 0.06 * dice(mine, 61.0)) * big), step(whole, 0.14));
			at += up * size.y * 0.5 + blown * t * 0.5;
		} else if (what > 0.72 && what < 0.94 && n == 1) { // the bead that tears off the column
			at += up * (0.12 * 1.25 * big * min(whole * 1.7, 1.0) + 0.02) + blown * t - vec3(0.0, 2.2 * t * t, 0.0);
			size = vec3(0.014, 0.02, 0.014) * sqrt(big);
		} else {
			float there_ = step(what < 0.4 ? 0.62 : what > 0.72 && what < 0.94 ? 0.7 : 0.14, luck); // a tick has two or three blocks, a crown up to six
			float quick = (0.25 + 1.3 * dice(mine, k + 7.0)) * big, rises = (0.6 + 2.1 * dice(mine, k + 3.0) * (what < 0.4 ? 0.5 : 1.0)) * sqrt(big);
			at += (x * cos(around_) + z * sin(around_)) * (0.012 + quick * t) + blown * t + up * rises * t - vec3(0.0, 4.9 * t * t, 0.0);
			float thick = (0.005 + 0.014 * pow(dice(mine, k + 5.0), 2.0)) * sqrt(big) + 0.45 * dot_;
			size = vec3(thick, thick * (1.0 + 1.6 * dice(mine, k + 41.0)), thick) * there_ * step(-0.004, dot(at - MODEL_MATRIX[3].xyz, up));
		}
		size *= (1.0 - whole * whole) * (1.0 - smoothstep(15.0, 20.0, far));
		paint = vec4(vec3(0.56, 0.7, 0.8) * (0.85 + 0.3 * luck), 0.4 + 0.3 * dice(mine, k + 71.0));
	} else if (kind > 4.5) { // a drip: one fat drop with a small drop behind
		if (n < 2) {
			size = vec3(0.022, 0.034, 0.022) * big * (n == 0 ? 1.0 : 0.6) + 0.3 * dot_;
			at.y += float(n) * 0.055;
			paint.a = 0.9;
		}
	} else if (n == 0 && kind < 3.5) { // flakes, ash and embers
		size = vec3(kind < 1.5 ? 0.06 : 0.022) * big * (1.0 - max(t, 0.0) / 1.3) + 0.3 * dot_; // half as big, and nobody notices that snow falls
		size *= (1.0 - smoothstep(10.0, 15.0, far)) * smoothstep(1.2, 2.6, far);
		size *= 1.0 - 0.62 * dust;
		paint = kind < 1.5 ? vec4(mix(vec3(0.85, 0.9, 0.95), vec3(0.2, 0.15, 0.11), dust), 0.95) : vec4(0.05, 0.045, 0.045, 0.95);
		if (kind > 2.5) {
			paint.rgb = vec3(1.0, 0.31, 0.08);
			glows = 2.6;
		}
	}
	size *= (kind > 3.5 && kind < 4.5 ? 1.0 : smoothstep(clear, clear + 0.6, far)) * step(-1.5, t); // a drop that waits for more rain isn't there
	vec3 sees = (eye - at) * turn;
	there = at + turn * (VERTEX * size * (step(vec3(0.0), sees) * 2.0 - 1.0));
	VERTEX = (VIEW_MATRIX * vec4(there, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * turn * (NORMAL * sign(sees)));
}
void fragment() {
	ALBEDO = to_light(paint.rgb);
	ALPHA = paint.a;
	EMISSION = ALBEDO * (0.045 + glows);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	IRRADIANCE = from_all_sides(there, vec3(0.0, 1.0, 0.0));
}
// Water takes light from every side, and most of all shines before a lamp.
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION / PI * (0.45 + 0.3 * max(dot(NORMAL, LIGHT), 0.0) + 1.2 * pow(max(dot(LIGHT, -VIEW), 0.0), 6.0));
}
"""

const Arena := preload("res://game/arena.gd")

static var plate: PlaneMesh

var arena: Node3D
var field := GPUParticlesCollisionHeightField3D.new()
var falls: ShaderMaterial
var drop: ShaderMaterial
var due := 0.0 # seconds until the next picture
var looked := 0.0 # and until the next look for edges
var clock := 0.0 # for the rings in the puddles (paint.gd), which must not ask for TIME
var wet := 0.0 # how wet everything under the sky is
var blasts := [] # [where and how far, how far the front has got]
var calm := true # the shader knows of no blast
var lingers := 0.0 # seconds that the last drops and flakes still need down to the floor, once nothing new falls
var roofed := 0.0 # how dry everything on the player's floor is again, because the next floor hangs over the player

func setup(from: Node3D) -> void:
	arena = from
	falls = Arena.shaded(FALLS.replace("EDGES", str(EDGES)).replace("BLASTS", str(BLASTS)))
	drop = Arena.shaded(DROP)
	dusts(false) # every game has the same material
	process_material = falls
	draw_pass_1 = blocks()
	material_override = drop
	amount = MANY
	amount_ratio = 0 # until `step` says how much falls
	lifetime = 600 # then all drops start again, and nobody sees that. Longer, and the engine can't count short frames any more
	explosiveness = 1
	fixed_fps = 0
	use_fixed_seed = true # so that two runs of a test show the same picture
	seed = 7
	visibility_aabb = AABB(Vector3.ONE * -3000, Vector3.ONE * 6000)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = Arena.SEEN # not in the pictures for the puddles (reflections.gd)
	field.size = FIELD
	field.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_1024
	field.heightfield_mask = 1 | Arena.SEEN | ONLY_RAIN
	add_child(field)

# The three sides of a block that can be seen, for each block of a drop. The shader turns the sides towards the player.
static func blocks() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in BLOCKS:
		for side in 3:
			var out := Vector3.ZERO
			out[side] = 1
			var a := Vector3.ZERO
			a[(side + 1) % 3] = 1
			var b := out.cross(a)
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				tool.set_normal(out)
				tool.set_uv(Vector2(n, 0))
				tool.add_vertex((out + a * corner.x + b * corner.y) / 2)
	tool.index()
	return tool.commit()

# Something that keeps the rain off although the picture would show gaps there: a plate over each cell, for the rain only. The plates' height is `high`.
static func roof(cells: Array, high: float) -> MultiMeshInstance3D:
	if not plate:
		plate = PlaneMesh.new()
		plate.size = Vector2.ONE * Arena.CELL
	var all := MultiMeshInstance3D.new()
	all.multimesh = Arena.many_of(plate, cells.size())
	for i in cells.size():
		all.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3((cells[i].x + 0.5) * Arena.CELL, high, (cells[i].y + 0.5) * Arena.CELL)))
	all.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	all.layers = ONLY_RAIN
	return all

# Flakes are snow, or the brown dust of the fallen tower (wayout.gd). White flakes in the light of the morning glowed like lamps.
func dusts(on: bool) -> void:
	drop.set_shader_parameter("dust", float(on))

# The weather, in every frame of the game: what falls, which way, and how much. ash: how much of what falls is ash, hot: embers rise from the boilers.
func step(delta: float, now: Dictionary, wind: float, gust: Vector3, ash: float, hot: bool) -> void:
	var much := maxf(maxf(now.rain, now.snow * 0.8), 0.35 if hot else 0.0)
	var pours: float = arena.city.pours * float(not arena.next or not arena.next.visible) # the next floor is a roof
	clock = fmod(clock + delta, 3600.0)
	wet = move_toward(wet, minf(now.rain * 1.7, 1), delta * (0.4 if now.rain > 0.1 else 0.03))
	roofed = move_toward(roofed, 1, delta * 0.4) if arena.next and arena.next.visible else 0.0 # what stands down here dries, and upstairs everything is wet from the first moment on
	RenderingServer.global_shader_parameter_set("rain", Vector4(pours, clock, wet, roofed))
	if much <= 0.02:
		much = 0.0
	lingers = LAST_FLAKE if much > 0 or ash > 0.01 else lingers - delta # a flake falls for up to 19 seconds. All flakes in the air were gone at once (the user)
	visible = lingers > 0 or not arena.loaded # behind the menu, or the first drop takes 50 ms
	field.visible = visible
	var down: Basis = arena.city.outside.basis # straight down out there, however the player's floor leans (lean.gd)
	var rises: bool = hot and now.rain < 0.1
	var fall := down * (Vector3(wind * 5, -21, wind * 2.5) + gust)
	amount_ratio = much # how much of what could fall: the shader makes the others wait
	for what: Array in [["fall", fall], ["drifts", down * (Vector3(wind * 2.6, 1.1 if rises else -1.5, wind) + gust)], ["snow", float(now.snow > now.rain)], ["ember", float(rises)], ["ash", ash]]:
		falls.set_shader_parameter(what[0], what[1])

# An explosion throws all drops outwards, and for a moment no rain falls there.
func blast(at: Vector3, reach: float) -> void:
	if visible:
		arena.sounds.scatter_rain(at, reach * 3.0 + 3.0, FRONT)
		blasts.push_front([Vector4(at.x, at.y, at.z, reach * 3.0 + 3.0), 0.0])
		blasts.resize(mini(blasts.size(), BLASTS))

func pushes(delta: float) -> void:
	if not blasts and calm:
		return
	calm = blasts.is_empty()
	var there := PackedVector4Array()
	var fronts := PackedVector2Array()
	for b: Array in blasts:
		there.append(b[0])
		fronts.append(Vector2(b[1], b[1] + FRONT * delta))
		b[1] += FRONT * delta
	blasts = blasts.filter(func(b: Array) -> bool: return b[1] < b[0].w)
	there.resize(BLASTS)
	fronts.resize(BLASTS)
	falls.set_shader_parameter("blasts", there)
	falls.set_shader_parameter("fronts", fronts)

# The rain falls around whichever camera looks, also in the player's grave, where the game stands still.
func _process(delta: float) -> void:
	var eyes: Camera3D = get_viewport().get_camera_3d()
	if not visible or not eyes:
		return
	pushes(delta)
	var eye := eyes.global_position
	falls.set_shader_parameter("eye", eye)
	falls.set_shader_parameter("ahead", (-eyes.global_basis.z * Vector3(1, 0, 1)).normalized())
	var gun: Node3D = arena.player.gun
	var held: float = arena.city.pours * (1 - arena.dry) * float(gun.is_visible_in_tree() and not arena.player.suit)
	falls.set_shader_parameter("gun", Vector4(gun.global_position.x, gun.global_position.y + 0.03, gun.global_position.z, held))
	falls.set_shader_parameter("muzzle", arena.player.flash_mesh.global_position + Vector3.UP * 0.015)
	drop.set_shader_parameter("clear", 1.8 if arena.city.is_below() else 1.1 if arena.player.suit else 0.6) # nothing falls before the letters of the menu, or inside the iron coffin
	due -= delta
	if due > 0:
		return
	due = FRESH if get_tree().get_first_node_in_group("enemies") else FRESH * 3
	looked -= due
	if looked <= 0 and arena.city.pours > 0.1:
		looked = 1.0
		drips(eye)
	field.global_position = eye
	RenderingServer.particles_collision_height_field_update(field.get_base()) # enemies have walked, though the picture's place may be the same

# Water runs off the walls and the walkways near the player, along each edge that has no more wall or walkway behind.
func drips(eye: Vector3) -> void:
	var ground: float = arena.floor_y(maxi(arena.wave, 1))
	var middle := Arena.cell_at(eye)
	var decks: Dictionary = arena.rig.rig.decks if arena.rig else {}
	var all := PackedVector4Array()
	for x in range(-5, 6):
		for y in range(-5, 6):
			var at := middle + Vector2i(x, y)
			for high: float in [Arena.WALL_H, Arena.Rig.HIGH]:
				var there := func(c: Vector2i) -> bool: return arena.map.get(c) == "#" if high == Arena.WALL_H else Vector3i(c.x, 1, c.y) in decks
				if not there.call(at) or high == Arena.WALL_H and arena.shell:
					continue
				for way: Vector2i in Arena.Floors.WAYS:
					if not there.call(at + way):
						var to: Vector3 = arena.cell_center(at.x, at.y) + Vector3(way.x, 0, way.y) * 1.04
						all.append(Vector4(to.x, ground + high - 0.08, to.z, float(way.x != 0)))
	var order := Array(all)
	order.sort_custom(func(a: Vector4, b: Vector4) -> bool: return Vector2(a.x - eye.x, a.z - eye.z).length_squared() < Vector2(b.x - eye.x, b.z - eye.z).length_squared())
	arena.sounds.runoff(order, eye)
	all = PackedVector4Array(order.slice(0, EDGES))
	falls.set_shader_parameter("dripping", all.size())
	all.resize(EDGES)
	falls.set_shader_parameter("edges", all)
