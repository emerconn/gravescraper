extends Node3D
# The wind, and everything that hangs in the wind: rags and hair on zombies, banners, strips of cloth, torn tape, sheets of plastic, chains.
# There is one wind for all of that, the wind that also slants the rain (city.gd), as numbers that all shaders share: how strong and which way,
# a gust that runs across the floor, up to four pushes (explosions, the rotor of an Apache), and a pull that takes everything the same way.
# Each thing is a row of hard little blocks. The shader (LOOK) works out where each block hangs, so nothing here is moved by a script.
# What hangs near each other is one MultiMesh, made once with the floor. Nothing here is solid, and nothing throws a shadow.

const Arena := preload("res://game/arena.gd")
const Gunship := preload("res://game/gunship.gd")
const Drapes := preload("res://game/drapes.gd")
const WAY := Vector2(0.894, 0.447) # which way the wind blows, in x and z. The rain slants the same way
const BODIES := 10 # who pushes strips and chains aside: the player, and the enemies nearest to the player
const BLOWS := 1.5 # seconds until everything hangs still again after an explosion
const WASH := 62.0 # metres that the rotor's wind reaches. An Apache stays 24 to 32 m from the player
const NEAR := 15.0 # metres up to which rags and hair on zombies are drawn
const CLOTH := 1.0 # what a block is made of, in the alpha of the block's colour
const PLASTIC := 0.6
const VEIL := 0.5 # plastic or thin linen with light behind (issue 86)
const IRON := 0.2
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
#include "res://game/rift.gdshaderinc"
#include "res://game/around.gdshaderinc"
render_mode skip_vertex_transform, diffuse_burley, specular_schlick_ggx;
global uniform vec4 wind_pull; // x, z: what pulls everything the same way, then where down is on a floor that leans
global uniform vec4 puff0; // where something pushes the air away, and how far
global uniform vec4 puff1;
global uniform vec4 puff2;
global uniform vec4 puff3;
global uniform vec4 puffs; // and how strongly each of the four pushes. Less than 0: sucks
global uniform vec4 heart_at; // the light of the heartbeat (sight.gd), as in paint.gd
global uniform vec4 heart_rings;
uniform vec4 bodies[10]; // who pushes things aside: where, and how wide: 0 for nobody
uniform vec4 strips[112]; // the cloth in two doorways, 8 strips of 7 points each (drapes.gd): how far each point is from where the point hangs in still air, and how far the strip has twisted
uniform float worn = 0.0; // 1: on a zombie, and no zombie pushes the zombie's own rags
instance uniform vec3 dyed = vec3(1.0); // the zombie's own cloth
instance uniform vec3 going = vec3(0.0); // how fast the zombie goes: rags trail behind. For what has come off a wall, x: how far down everything is, 0 to 1
varying vec3 spot;
varying flat float veil; // 1: light shines through

#include "res://game/dice.gdshaderinc"
#include "res://game/gusts.gdshaderinc"
const vec3 PLACES = vec3(0.1127, 0.5, 0.8873), SHARES = vec3(0.2778, 0.4444, 0.2778); // three places stand for the whole way from the nail to the block (Gauss)
// How far a weight on a nail swings in a gust, exactly: the weight swings late, past the resting place, and calms down. quick: 6.283 for one swing a second, calms: 1 for a weight that never swings back.
float sway(float since, float dies, float quick, float calms) {
	if (since <= 0.0) {
		return 0.0;
	}
	float own = calms * quick, beat = quick * sqrt(1.0 - calms * calms);
	vec2 ends = vec2(dies, 6.0 * dies), much = quick * quick / (quick * quick - 2.0 * own * ends + ends * ends) * vec2(1.0, -1.0);
	return dot(much, exp(-ends * since)) - exp(-own * since) * ((much.x + much.y) * cos(beat * since) + dot(much, own - ends) / beat * sin(beat * since));
}
vec3 push(vec4 from, float strong, vec3 at) {
	vec3 off = at - from.xyz;
	float far = length(off);
	return off / max(far, 0.3) * strong * smoothstep(from.w, from.w * 0.3, far);
}
void vertex() {
	// Each block's own numbers: metres from the nail down to the block, how light the thing is, any number (over 1: right on the stone of a parapet), and how long the whole thing is (less than 0: against a wall).
	float from = INSTANCE_CUSTOM.x, light = INSTANCE_CUSTOM.y, whole = abs(INSTANCE_CUSTOM.w), wall = step(INSTANCE_CUSTOM.w, 0.0);
	vec3 across = MODEL_MATRIX[0].xyz, up = MODEL_MATRIX[1].xyz, out_ = MODEL_MATRIX[2].xyz, nail = MODEL_MATRIX[3].xyz;
	vec3 size = vec3(length(across), length(up), length(out_));
	across /= size.x;
	out_ /= size.z;
	float down_there = going.x * (1.0 - worn); // nothing holds the nail any more, and the nail ends on the floor
	float number = fract(INSTANCE_CUSTOM.z);
	veil = step(0.45, COLOR.a) * step(COLOR.a, 0.55);
	bool swings = veil > 0.5 && down_there <= 0.0; // cloth in a doorway has weight: a script says where
	int strip = int(INSTANCE_CUSTOM.z) * 7;
	nail.y = mix(nail.y, max(nail.y, bounce_at.y + 0.03 + 0.05 * number), step(0.001, down_there));
	vec3 pushed = push(puff0, puffs.x, nail) + push(puff1, puffs.y, nail) + push(puff2, puffs.z, nail) + push(puff3, puffs.w, nail);
	vec2 rough = wind_pull.xy + pushed.xz - going.xz * 0.5 * worn; // hits the whole thing at once
	vec2 leans = rough * light + wind_pull.zw; // how far to the side for each metre down
	if (worn < 0.5 && !swings) {
		for (int i = 0; i < 10 && bodies[i].w > 0.0; i++) {
			vec3 off = nail - vec3(0.0, whole * 0.75, 0.0) - bodies[i].xyz;
			float beside = length(off.xz);
			leans += off.xz / max(beside, 0.05) * smoothstep(bodies[i].w, bodies[i].w * 0.3, beside) * step(abs(off.y), 1.4) * 1.5;
		}
	}
	leans += (out_.xz + across.xz * (number - 0.5) * 2.4) * down_there * down_there * 24.0; // and the rest swings out and lies down
	// The wind: long and heavy things swing slowly, short and light things fast, and no two alike. The further down, the later, so a wave runs down from the nail.
	float quick = 3.8 / sqrt(whole) * (0.8 + 0.35 * light) * (0.85 + 0.3 * fract(number * 7.0)), ran = wind.z - dot(nail.xz, wind.xy) / max(length(wind.xy), 0.001) - number * 9.0;
	vec2 gusts[2];
	float dies[2], since[2], hard;
	for (int i = 0; i < 2; i++) {
		gusts[i] = gust(nail.xz, i, dies[i], since[i]);
	}
	vec3 ends[2], at = nail; // where the block begins and where the block ends
	for (int i = 0; i < 4; i++) { // from the nail down, bit by bit, so nothing gets longer. The last bit is the block
		float s = i < 3 ? from * PLACES[i] : from + size.y * 0.5;
		vec2 blows = wind.xy * (0.45 + 0.14 * sin((ran - s * 1.8) / 1.5) + 0.08 * sin((ran - s * 1.8) / 0.83));
		for (int k = 0; k < 2; k++) {
			blows += gusts[k] * sway(since[k] - 0.3 * (number + s), dies[k], quick, 0.1 + 0.12 * light);
		}
		hard = length(blows) * 0.35 + length(rough);
		blows *= light;
		vec2 to = (blows / (1.0 + 0.25 * length(blows)) + leans) * (0.55 + 0.9 * s / whole); // the nearer to level, the harder to lift
		float into = dot(to, out_.xz) + 0.1 / whole * step(INSTANCE_CUSTOM.z, 1.0); // a wall is in the way, 10 cm behind the nail, and the cloth lies down against the wall softly
		to += out_.xz * (sqrt(into * into + 0.02) - into) * 0.5 * wall;
		ends[0] = at;
		at += normalize(vec3(to.x, -1.0, to.y)) * (i < 3 ? from * SHARES[i] : size.y);
	}
	ends[1] = at;
	float phase = dot(nail, vec3(1.9, 0.7, 2.3)) + INSTANCE_CUSTOM.z * 6.283, clock = wind.w;
	float flaps = min(light * (0.15 + 0.6 * hard), 1.2) * (1.0 - 0.5 * wall) * (1.0 - down_there), twist = 0.0;
	for (int i = 0; i < 2; i++) { // slow waves, and the loose end of light things flutters
		float s = from + size.y * float(i), q = s / whole;
		float wave = (sin(clock * 1.7 + phase - s * 4.5) + wall) * 0.25 * min(s, 1.2) + (sin(clock * 4.3 + phase * 1.7 - s * 10.0) + wall) * 0.09 * min(light * hard * 2.0, 1.0); // before a wall only away from the wall
		vec3 off = (ends[i] - nail) / max(s, 0.01);
		ends[i] += (vec3(0.0, dot(off, out_), 0.0) - out_ * off.y) * wave * flaps * q;
		if (swings) {
			float n = s / 0.4;
			int k = min(int(n), 7);
			vec4 to = mix(k > 0 ? strips[strip + k - 1] : vec4(0.0), strips[strip + min(k, 6)], fract(n));
			ends[i] += to.xyz;
			twist = to.w * q;
		}
	}
	vec3 y = ends[0] - ends[1];
	float high = length(y);
	y /= high;
	across += out_ * sin(clock * 1.1 + phase + from * 2.5) * 0.7 * light * min(hard * 2.0, 1.0) * (1.0 - wall) + vec3(0.0, 0.001, 0.0); // what hangs free turns as well
	across = across * cos(twist) + out_ * sin(twist);
	vec3 x = normalize(across - y * dot(across, y)), z = cross(x, y);
	spot = VERTEX * size + INSTANCE_CUSTOM.z * 7.0 + from;
	vec3 here = (ends[0] + ends[1]) * 0.5 + x * VERTEX.x * size.x + y * VERTEX.y * high + z * VERTEX.z * size.z;
	if (nail.y > bounce_at.y - 0.1) { // rags of a zombie that lies there lie on the floor
		here.y = max(here.y, bounce_at.y + 0.02 + VERTEX.y * 0.01);
	}
	NORMAL = mat3(VIEW_MATRIX) * (x * NORMAL.x + y * NORMAL.y + z * NORMAL.z);
	VERTEX = (VIEW_MATRIX * vec4(here + riven(here), 1.0)).xyz;
}
void fragment() {
	float iron = step(COLOR.a, 0.4), plastic = step(COLOR.a, 0.8) - iron, far = clamp(length(fwidth(spot)) * 30.0 - 0.3, 0.0, 1.0);
	float grain = mix(rnd(floor(spot * 40.0)), 0.5, far);
	vec3 paint = COLOR.rgb * dyed * (0.78 + 0.4 * grain);
	ROUGHNESS = mix(mix(0.95, 0.24 + 0.2 * grain, plastic), 0.42 + 0.3 * grain, iron);
	METALLIC = 0.35 * iron;
	vec3 shine = vec3(0.0), here = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, faces = mat3(INV_VIEW_MATRIX) * NORMAL;
	if (heart_at.w > 0.0) {
		vec3 off = here - heart_at.xyz;
		vec2 late = heart_rings.xz - length(off);
		vec2 lit = step(vec2(0.0), late) * (exp(-late * 0.35) + 1.6 * exp(-late * late * 5.0)) * heart_rings.yw;
		shine = (paint * 1.3 + 0.09) * smoothstep(0.7, 1.5, length(off)) * vec3(0.72, 0.86, 1.0) * (lit.x + lit.y) * (0.45 + 0.55 * max(dot(faces, -normalize(off)), 0.0)) * heart_at.w;
	}
	IRRADIANCE = from_all_sides(here, faces);
	ALBEDO = to_light(paint);
	EMISSION = to_light(shine);
}
// Lamps light the front of everything. Through a veil shines only a lamp that stands low behind (the lantern on the floor), and an enemy between lamp and veil is a shadow.
// With light from the ceiling behind as well, every shadow drowned.
void light() {
	float to_lamp = dot(NORMAL, LIGHT), on = max(to_lamp, 0.0), low = smoothstep(0.4, 0.1, (INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).y), smooth_ = 1.0 - ROUGHNESS;
	vec3 much = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += much * (on * (1.0 - 0.6 * veil) + step(to_lamp, 0.0) * veil * low * 1.8);
	SPECULAR_LIGHT += much * on * pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 4.0 + 90.0 * smooth_) * smooth_ * smooth_ * SPECULAR_AMOUNT * 3.0;
}
"""

static var looks: Array[ShaderMaterial] = []

# What hangs on a floor, and what a zombie wears.
static func look(worn := false) -> ShaderMaterial:
	if not looks:
		for k in 2:
			looks.append(Arena.shaded(LOOK, {worn = float(k)}))
	return looks[int(worn)]

# --- The wind ---

var arena: Node3D
var strong := 0.3
var run := 0.0 # metres the gusts have run
var clock := 0.0
var pull := Vector2.ZERO
var blasts := [] # [where, how far, how strong, seconds]
var pushes := [] # what the shaders were told last: [where and how far, how strong]
var drapes: Drapes # the cloth in the doorways
var drift := Vector3.ZERO # how far the wind has carried the mist (mist.gd)

func _ready() -> void:
	name = "flutter"
	drapes = Drapes.new(arena)

# An explosion blows everything away from the blast, and everything swings back once.
func blast(at: Vector3, reach: float) -> void:
	blasts.push_front([at, reach * 3.0 + 2.0, clampf(reach * 1.6, 2.5, 8.0), 0.0])
	blasts.resize(mini(blasts.size(), 4))

# Every Apache, also a friend's: [where the wind comes from, how strong]. Less than 0: the Apache is still on the way up, and draws the air along.
func rotors() -> Array:
	var all := []
	for d in get_tree().get_nodes_in_group("drones"):
		if d is Gunship:
			all.append(d.wind())
	if arena.arrival:
		all.append(arena.arrival.wind())
	if arena.coop:
		for m in arena.coop.mates.values():
			for d: Array in m.drones.values():
				if d[1] == "apache" and is_instance_valid(d[0]) and d[0].visible:
					all.append([d[0].global_position, Gunship.lifts(d[0].global_position.y - arena.floor_y(maxi(arena.wave, 1)))])
	return all

func _process(delta: float) -> void:
	if not arena.player:
		return
	var me: Vector3 = arena.player.position
	var indoors: float = arena.cover if arena.shell else 0.0
	var lull := 0.85 + 0.25 * sin(run * 0.033 + 2 * sin(run * 0.013)) # so the gusts don't come in a steady beat
	strong = lerpf(strong, arena.city.now.wind * lull * (1 - arena.rush.hush) * (1 - 0.75 * indoors), 1 - exp(-delta * 3)) # the wind drops before the enemies come, as the rain's wind does
	var storm: Vector3 = arena.city.gust() * 0.17 # the wave of a KABOOM, and the wind that blows back
	var to := Vector2(storm.x, storm.z)
	pushes.clear()
	for r: Array in rotors():
		var off: Vector3 = r[0] - me
		if r[1] < 0:
			to += Vector2(off.x, off.z).normalized() * -r[1] * 3.4
		elif pushes.size() < 2:
			pushes.append([Vector4(r[0].x, minf(r[0].y, me.y + 1.5), r[0].z, WASH), r[1] * 3.6])
	pull = pull.lerp(to, 1 - exp(-delta * 9))
	for b: Array in blasts:
		b[3] += delta
		if pushes.size() < 4:
			pushes.append([Vector4(b[0].x, b[0].y, b[0].z, b[1]), b[2] * exp(-b[3] * 3.4) * cos(b[3] * 5.5)])
	blasts = blasts.filter(func(b: Array) -> bool: return b[3] < BLOWS)
	var much: float = pull.length() + (pushes[0][1] if pushes else 0.0)
	run += delta * 8 * lull # about as fast as gusts.gdshaderinc believes
	clock += delta * (1.1 + 3.2 * strong + 1.6 * clampf(much, 0, 4))
	drift -= Vector3(WAY.x, 0, WAY.y) * delta * 0.13 * (0.5 + strong) + Vector3(pull.x, 0, pull.y) * delta * 0.25 # less than 0, because the shader looks up where the mist came from
	var down: Vector3 = arena.lean.down
	tell("wind", Vector4(WAY.x * strong, WAY.y * strong, run, clock))
	tell("wind_pull", Vector4(pull.x, pull.y, down.x / maxf(-down.y, 0.2), down.z / maxf(-down.y, 0.2)))
	var how := Vector4.ZERO
	for i in 4:
		if i < pushes.size():
			how[i] = pushes[i][1]
			tell("puff%d" % i, pushes[i][0])
	tell("puffs", how)
	drapes.tell(look(), Engine.get_physics_interpolation_fraction())

func tell(what: String, value: Vector4) -> void:
	RenderingServer.global_shader_parameter_set(what, value)

# Who walks past, and how fast. The mist has the list already, nearest first, with the place where each body was a moment ago.
func _physics_process(delta: float) -> void:
	drapes.step(delta)
	var all := PackedVector4Array()
	for who: Variant in arena.mist.wakes:
		if not is_instance_valid(who):
			continue
		var at: Vector3 = who.global_position
		if all.size() < BODIES:
			if arena.shell and arena.shell.veils:
				arena.sounds.brush(who, at)
			all.append(Vector4(at.x, at.y + 1.0, at.z, 0.95))
		if "rags" in who and is_instance_valid(who.rags):
			who.rags.set_instance_shader_parameter("going", (at + Vector3.UP * 0.7 - arena.mist.wakes[who]) * 1.6)
	all.resize(BODIES)
	look().set_shader_parameter("bodies", all)

# --- What hangs there ---

# By the walls of a theme: what hangs on a wall, and in which colours. No red: blood is the strongest red there is.
const HANGS := {
	crypt = [["banner", ["3a2a4a", "2c2038"]], ["rags", ["a89c7c", "8c8266", "746a52"]], ["chains", []]],
	container = [["sheet", ["93a3a6", "a8b4b4", "7e8e92"]], ["tape", []], ["chains", []], ["rags", ["8a9a9c", "6c7c80"]]],
	hedge = [["rags", ["8a8468", "6e6a52", "9a9274"]], ["banner", ["2f4a3a", "3c5a48"]]],
	office = [["sheet", ["8e9aa2", "a2acb2"]], ["rags", ["a2a698", "8c9084", "b4b6a6"]]],
	tile = [["sheet", ["9ab0a8", "aabeb6", "88a098"]], ["rags", ["a8aea6", "8e968e"]]],
	tank = [["chains", []], ["rags", ["94805e", "766448"]], ["chains", []]],
	arch = [["banner", ["4a2468", "5a3078"]], ["chains", []]],
	flat = [["rags", ["8a8a94", "6c6a78", "a89c84"]], ["chains", []]],
	bowels = [["rags", ["8a6a5c", "7a5a50", "9a7a66"]]], # skin
	neon = [["rags", ["c45ab8", "7a56d8", "3aa8c0"]], ["banner", ["4a1c5c", "3a1448"]], ["chains", []]], # streamers from the last night. Tape hangs only on building sites (the user, about the club)
}
const VEILS := { # by the walls of a theme: what hangs in a doorway instead of a door, and the colour of the lantern behind
	crypt = [["b9ab88", "a99a76", "c6ba9a"], "ffb469"], arch = [["b9ab88", "a99a76", "c6ba9a"], "ffb469"], office = [["b4c0c2", "a6b4b8", "c2ccca"], "e8f2ff"],
	tile = [["b8c8be", "a8bab0", "c6d2c8"], "dff5e4"], container = [["b0bcbc", "9fadae", "c0c8c4"], "ffd9a0"], tank = [["b8a884", "a69672", "c4b694"], "ff9a48"], flat = [["9a96a4", "86828f", "aea9b6"], "ffd9a0"], neon = [["b88ab4", "9a86c0", "8ab4bc"], "ff6ad8"]}
const TAPE := ["d8a818", "17171a"]
const SHROUD := ["8a7c60", "6c604a", "9c8e70"]

# Collects what hangs somewhere, and then hangs up everything in one go.
class Hangs:
	var all := [] # [the nail and the block's size, colour, the block's own numbers]
	var dice := RandomNumberGenerator.new() # separate from the scenery's dice
	var theme := {}
	var longest := 0.0

	func _init(random_seed: int, of := {}) -> void:
		dice.seed = random_seed
		theme = of

	func some(low: float, high: float) -> float:
		return dice.randf_range(low, high)

	func pick(from: Array) -> Variant:
		return from[dice.randi() % from.size()]

	# One block: this wide, high and thick, `from` metres down from the nail.
	func block(nail: Vector3, out: Vector3, size: Vector3, from: float, color: Color, light: float, number: float, whole: float) -> void:
		var up := Vector3.UP
		all.append([Transform3D(Basis(up.cross(out) * size.x, up * size.y, out * size.z), nail), color, Color(from, light, number, whole)])
		longest = maxf(longest, absf(whole))

	# A strip of cloth, narrower and torn towards the end. against: on a wall, and not free on all sides.
	func strip(nail: Vector3, out: Vector3, wide: float, long: float, colors: Array, light := 1.0, against := true, step := 0.13) -> void:
		var many := maxi(ceili(long / step), 2)
		var number := dice.randf()
		var aside := Vector3.UP.cross(out)
		var whole := many * step * (-1.0 if against else 1.0)
		for k in many:
			var q := float(k) / many
			var w := wide * (1 - 0.5 * q * q) * some(0.86, 1.0)
			block(nail + aside * (wide - w) * some(-0.5, 0.5) * q, out, Vector3(w, step, 0.018), k * step, Color(Color(pick(colors)) * some(0.8, 1.08), CLOTH), light, number, whole)

	# Links, across and along by turns.
	func chain(nail: Vector3, out: Vector3, long: float, against := true, thick := 1.0) -> void:
		var step := 0.1 * thick
		var many := maxi(ceili(long / step), 3)
		var number := dice.randf()
		for k in many:
			var size := Vector3(0.062, 0.125, 0.024) if k % 2 else Vector3(0.024, 0.125, 0.062)
			block(nail, out, size * thick, k * step, Color(Color(pick(["6a5c4c", "5a5450", "7a6248"])), IRON), 0.11 / thick, number, many * step * (-1.0 if against else 1.0))

	# Rope with a noose at the end.
	func noose(nail: Vector3, out: Vector3, long: float) -> void:
		var number := dice.randf()
		var whole := long + 0.5
		var aside := Vector3.UP.cross(out)
		var rope := func(at: Vector3, size: Vector3, from: float) -> void: block(at, out, size, from, Color(Color(pick(["c0a878", "a48e60"])), CLOTH), 0.22, number, whole)
		for k in ceili(long / 0.1):
			rope.call(nail, Vector3(0.05, 0.1, 0.05), k * 0.1)
		for k in 3: # the knot
			rope.call(nail, Vector3(0.1, 0.04, 0.1), long + k * 0.05)
		for k in 7:
			var a := TAU * (k + 0.5) / 7
			rope.call(nail + aside * sin(a) * 0.13, Vector3(0.085, 0.085, 0.05), long + 0.27 - cos(a) * 0.15)

	# A sheet of plastic: strips side by side that move together, with pieces torn out.
	func sheet(nail: Vector3, out: Vector3, wide: float, long: float, colors: Array, against := true) -> void:
		var step := 0.2
		var rows := ceili(long / step)
		var across := ceili(wide / step)
		var number := dice.randf()
		for i in across:
			var lasts := rows - dice.randi() % 4
			for k in lasts:
				if i % 2 and k > 1 and k < rows - 4 and dice.randf() < 0.12: # between two whole strips, or the piece below a hole hangs from nothing
					continue
				block(nail + Vector3.UP.cross(out) * (i + 0.5 - across / 2.0) * step, out, Vector3(step * 0.97, step, 0.014), k * step, Color(Color(pick(colors)) * some(0.86, 1.05), PLASTIC), 0.62, number, rows * step * (-1.0 if against else 1.0))

	# Strips from the top of a doorway nearly to the floor, instead of a door. drapes.gd moves each strip, so a body parts the strips. which: the first or the second doorway of the floor.
	func veil(nail: Vector3, out: Vector3, wide: float, long: float, colors: Array, which := 0) -> void:
		var nails := Drapes.nails(nail, out, wide)
		for i in nails.size():
			var number := which * Drapes.STRIPS + i + dice.randf() * 0.99
			var rows := ceili((long - (some(0.3, 1.1) if dice.randf() < 0.22 else some(0, 0.12))) / 0.2)
			for k in rows:
				block(nails[i], out, Vector3(wide / nails.size() * 1.12, 0.2, 0.012), k * 0.2, Color(Color(pick(colors)) * some(0.9, 1.04), VEIL), 0.3, number, long)

	# Torn tape, black and yellow.
	func tape(nail: Vector3, out: Vector3, long: float, against := true) -> void:
		var number := dice.randf()
		var many := ceili(long / 0.12)
		for k in many:
			block(nail, out, Vector3(0.085, 0.12, 0.012), k * 0.12, Color(Color(TAPE[k % 2]), PLASTIC), 1.35, number, many * 0.12 * (-1.0 if against else 1.0))

	# What holds all that on a wall: an iron peg from the wall to the nail, because the nail is 14 cm in front of the wall. The peg falls with the rest.
	func peg(nail: Vector3, out: Vector3) -> void:
		block(nail - out * 0.12, out, Vector3(0.035, 0.035, 0.3), -0.02, Color(Color("4a4642"), IRON), 0.0, 0.0, -1.0)

	# A wall, as in dressing.gd. at: the middle of the cell, sides: which of left, right, back and front are open.
	func wall(at: Vector3, sides: Array) -> void:
		for i in 4:
			if not sides[i] or dice.randf() > 0.7:
				continue
			var out: Vector3 = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][i]
			var top := at + out * 1.14 + Vector3.UP * (Arena.WALL_H - 0.3)
			var aside := Vector3.UP.cross(out)
			var kind: Array = pick(HANGS[theme.wall])
			match kind[0]:
				"rags":
					for k in dice.randi_range(3, 5):
						var nail := top + aside * some(-0.8, 0.8) + Vector3.DOWN * some(0, 0.5)
						peg(nail, out)
						strip(nail, out, some(0.1, 0.24), some(0.6, 1.7), kind[1])
				"banner":
					var wide := some(0.6, 0.9)
					var long := some(1.6, 2.5)
					block(top, out, Vector3(wide + 0.24, 0.06, 0.06), -0.03, Color(Color("4a3a28"), CLOTH), 0.0, 0.0, -1.0)
					for side: float in [-0.5, 0.5]:
						peg(top + aside * side * wide, out)
					var number := dice.randf()
					for column in 5: # with a pale stripe, and torn at the end
						var step := 0.16
						var many := ceili((long - some(0, 0.6)) / step)
						for k in many:
							block(top + aside * (column - 2) * wide / 5, out, Vector3(wide / 5, step, 0.02), k * step, Color(Color("b09a5a") if column in [0, 4] and k % 5 else Color(pick(kind[1])) * some(0.85, 1.1), CLOTH), 0.55, number, -long)
				"sheet":
					var wide := some(1.2, 1.8)
					sheet(top + Vector3.UP * 0.1, out, wide, some(1.8, 2.8), kind[1])
					for k in 3:
						peg(top + Vector3.UP * 0.08 + aside * (k - 1) * (wide / 2 - 0.1), out)
				"tape":
					for k in dice.randi_range(1, 3):
						var nail := top + aside * some(-0.8, 0.8) + Vector3.DOWN * some(0.2, 1.6)
						peg(nail, out)
						tape(nail, out, some(0.8, 2.0))
				"chains":
					for k in dice.randi_range(1, 3):
						var nail := top + aside * some(-0.8, 0.8)
						peg(nail, out)
						chain(nail, out, some(0.9, 2.4))

	# A cell out in the open, wherever the floor ends beside that cell. gates: where a ramp goes down instead.
	func edges(cell: Vector2i, at: Vector3, plan: Dictionary, gates: Dictionary) -> void:
		for way: Vector2i in Arena.Floors.WAYS:
			if plan.get(cell + way, " ") != " " or [cell, way] in gates:
				continue
			var out := Vector3(way.x, 0, way.y)
			if theme.shell == "crane": # round the posts that stay when the railing goes
				if dice.randf() < 0.4:
					tape(at + out * 0.92 + Vector3.UP.cross(out) + Vector3.UP * 1.08, -out, some(0.6, 1.0), false)
			else:
				edge(at, out, not Arena.Floors.WAYS.any(func(w: Vector2i) -> bool: return cell + way + w not in plan))

	# Loose ends of chain and cloth on the hook that carries the whole floor.
	func hook(crane: Node3D) -> void:
		for k in 8:
			var out := Vector3.BACK.rotated(Vector3.UP, k * PI / 4)
			var nail: Vector3 = crane.middle + Vector3.UP * crane.HOOK + out * 0.75
			if k % 2:
				chain(nail, out, some(1.5, 3.5), false, 2.6)
			else:
				strip(nail, out, 0.3, some(1.8, 3.0), SHROUD, 1.0, false, 0.24)
		hang(crane.rigging)

	# Tied to the parapet, or to the railing at a gap in the floor, where the cloth hangs free. way: out over the edge.
	func edge(at: Vector3, way: Vector3, railing: bool) -> void:
		if dice.randf() > 0.42:
			return
		var aside := Vector3.UP.cross(way)
		var first := all.size()
		for k in dice.randi_range(1, 4):
			var nail := at + aside * some(-0.9, 0.9) + (way * 1.3 + Vector3.UP * 1.12 if railing else way * 0.985 + Vector3.UP * (Arena.PARAPET_H - 0.01))
			if theme.wall in ["container", "tank"] and dice.randf() < 0.6:
				tape(nail, -way, some(0.5, 0.9), not railing)
			else:
				strip(nail, -way, some(0.1, 0.24), some(0.45, 0.95), SHROUD if theme.wall != "crypt" else HANGS.crypt[1][1], 1.0, not railing)
		if not railing:
			for b: Array in all.slice(first): # the nail is right on the stone, so the wind can't press the cloth any further in
				b[2].b += 1

	# On the outside of a railing over the player's head, and under the walkway: chains, or nooses on the gallows. Nothing hangs lower than a head.
	func rail(at: Vector3, out: Vector3) -> void:
		var nail := at + Vector3.UP.cross(out) * some(-0.8, 0.8)
		var roll := dice.randf()
		if roll < 0.2:
			if theme.name == "THE GALLOWS":
				noose(nail + Vector3.DOWN * 0.15, out, some(0.25, 0.5))
			else:
				chain(nail + Vector3.DOWN * 0.15, out, some(0.4, 1.0), false, 1.3)
		elif roll < 0.42:
			if theme.name == "THE GALLOWS":
				strip(nail + Vector3.UP * 1.04, out, some(0.1, 0.2), some(0.7, 1.4), HANGS.crypt[1][1], 1.0, false)
			else:
				tape(nail + Vector3.UP * 1.04, out, some(0.7, 1.3), false)

	# Heavy chains in the tower over a shaft, from a beam of the tower: `from` and `to` are the ends of the beam.
	func lattice(from: Vector3, to: Vector3) -> void:
		var out := Vector3.UP.cross(to - from).normalized()
		for k in 2:
			chain(from.lerp(to, some(0.12, 0.42) + k * 0.46), out, some(4.0, 7.5), false, 3.0)

	# Round a lamp post: a long torn strip that shows the wind from afar.
	func post(at: Vector3) -> void:
		var out: Vector3 = pick([Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK])
		var nail := at + Vector3.UP * some(0.62, 0.8)
		if theme.wall in ["container", "tank"]:
			tape(nail, out, some(1.2, 1.9), false)
		else:
			strip(nail, out, 0.2, some(1.0, 1.5), SHROUD, 1.0, false)

	# Everything collected so far, as one thing to draw. b: who builds the floor bit by bit (mason.gd), and says when to rest.
	func hang(root: Node3D, b: Variant = null) -> void:
		if not all:
			return
		var mine := all
		var reach := longest + 0.1
		all = []
		longest = 0.0
		var many: MultiMesh = Arena.Flutter.room_for(mine.size())
		var box := AABB(mine[0][0].origin, Vector3.ZERO)
		for i in mine.size():
			if b and i % 12 == 0 and b.tired(): await b.go
			Arena.Flutter.put(many, i, mine[i])
			box = box.expand(mine[i][0].origin)
		var on := {} # cell: what hangs on the wall there, [which copy, and the block], for the day the wall breaks (clings.gd)
		for i in mine.size():
			if b and i % 40 == 0 and b.tired(): await b.go
			var held: Vector3 = (mine[i][0].origin - mine[i][0].basis.z.normalized() * 0.3) / Arena.CELL # in the wall behind the nail
			on.get_or_add(Vector2i(floori(held.x), floori(held.z)), []).append([i] + mine[i])
		var m: MultiMeshInstance3D = Arena.Flutter.shown(many)
		m.set_meta("on", on)
		m.custom_aabb = box.grow(reach) # the engine only knows where the nails are
		m.visibility_range_end = 55
		m.add_to_group("hangs") # what hangs on a wall goes with the wall (clings.gd)
		root.add_child(m)

# The wall behind has gone, and what hung there comes down and stays on the floor. blocks: [where, colour, numbers]. Chains fall like stones, and cloth sails.
func falls(blocks: Array) -> void:
	var lying := get_tree().get_nodes_in_group("heaps")
	if lying.size() >= Arena.Clings.HEAPS:
		lying[0].queue_free()
	var m := shown(copies(blocks))
	var box := AABB(blocks[0][0].origin, Vector3.ZERO)
	var light := 0.0
	var long := 0.0
	for b: Array in blocks:
		box = box.expand(b[0].origin)
		light += b[2].g / blocks.size()
		long = maxf(long, absf(b[2].a))
	var high := box.end.y
	m.custom_aabb = AABB(Vector3(box.position.x, 0, box.position.z), Vector3(box.size.x, high, box.size.z)).grow(long + 0.1)
	m.visibility_range_end = 55
	m.add_to_group("heaps")
	arena.level.add_child(m)
	var secs := sqrt(maxf(high, 0.1) / 4.9) * (1.0 + 0.8 * minf(light, 1.0))
	arena.sounds.unhooked(blocks, arena.level.to_global(box.get_center()), secs, m)
	var down := m.create_tween().set_parallel()
	down.tween_property(m, "position:y", -high, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	down.tween_method(func(far: float) -> void: m.set_instance_shader_parameter("going", Vector3(far, 0, 0)), 0.01, 1.0, secs)

static func room_for(blocks: int) -> MultiMesh:
	return Arena.many_of(Arena.box_mesh(Vector3.ONE), blocks, "colors custom")

static func put(many: MultiMesh, i: int, block: Array) -> void:
	many.set_instance_transform(i, block[0])
	many.set_instance_color(i, block[1])
	many.set_instance_custom_data(i, block[2])

static func copies(all: Array) -> MultiMesh:
	var many := room_for(all.size())
	for i in all.size():
		put(many, i, all[i])
	return many

static func shown(many: MultiMesh, worn := false) -> MultiMeshInstance3D:
	var m := MultiMeshInstance3D.new()
	m.multimesh = many
	m.material_override = look(worn)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

# To be drawn once while the game loads.
static func sample(on_zombie: bool) -> MultiMeshInstance3D:
	var h := Hangs.new(1)
	h.chain(Vector3.ZERO, Vector3.BACK, 0.3)
	return shown(copies(h.all), on_zombie)

# --- What zombies wear ---

const WEARS := Arena.Enemy.PEOPLE + ["brute"]
static var worn := {} # the MultiMesh of each look, shared by every zombie of that look

# One more draw for a zombie at most: rags on the chest, or hair on the head. Neither goes along with what is shot off, because both go when the piece goes.
static func dress(e: Node3D) -> void:
	var kind: String = e.kind
	var hairy: bool = e.tag % 5 < 2 and kind in ["walker", "runner", "host"] or e.tag % 7 == 0 and kind == "spitter"
	if kind not in WEARS or e.tag % 11 == 0 and kind == "walker":
		return
	var key := [e.look, kind, hairy, e.tag % 3]
	if key not in worn:
		worn[key] = copies(hair(key) if hairy else rags(key, e.pieces[0].size))
	var m := shown(worn[key], true)
	m.custom_aabb = AABB(Vector3.ONE * -0.9, Vector3.ONE * 1.8)
	m.visibility_range_end = NEAR
	if not hairy:
		var dye: Variant = e.skin.get_shader_parameter("dyed")
		if dye is Vector4:
			m.set_instance_shader_parameter("dyed", Vector3(dye.x, dye.y, dye.z))
	e.pieces[int(hairy)].mesh.add_child(m)
	e.rags = m

static func rags(key: Array, size: Vector3) -> Array:
	var h := Hangs.new(hash(key))
	var robed: bool = key[1] in Arena.Enemy.ROBED
	var shirts: Array = Arena.Bodies.SHIRTS[Arena.Bodies.guise(key[1], key[0])]
	var shirt: Color = Color(shirts[key[0] % shirts.size()]).lerp(Color("2b2219"), 0.2)
	var colors := [shirt.lightened(0.42), shirt.lightened(0.26), shirt.lightened(0.08)] # paler than the shirt, or nobody sees the rags
	var half := size / 2
	for k in 12 if robed else 10: # round the hem, and in front over the belly
		var out: Vector3 = [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT][k % 4]
		var aside := Vector3.UP.cross(out)
		var room := half.x if out.z else half.z
		h.strip(out * ((half.z if out.z else half.x) + 0.03) + aside * h.some(-0.8, 0.8) * room + Vector3.DOWN * half.y * h.some(-0.3, 0.9), out, h.some(0.1, 0.18), h.some(0.5, 0.9) if robed else h.some(0.35, 0.75), colors, 0.42, false, 0.085)
	for side: float in [-1, 1]: # and where the sleeves have come off
		h.strip(Vector3(side * (half.x + 0.03), half.y * 0.8, h.some(-0.06, 0.06)), Vector3(side, 0, 0), 0.12, h.some(0.2, 0.42), colors, 0.42, false, 0.085)
	return h.all

static func hair(key: Array) -> Array:
	var h := Hangs.new(hash(key))
	var color := Color(h.pick(Arena.Bodies.HAIR))
	for k in 13: # round the head, all but the face
		var a := lerpf(-2.2, 2.2, k / 12.0) + h.some(-0.08, 0.08)
		var out := Vector3(sin(a), 0, cos(a))
		h.strip(Vector3(out.x, 0, out.z) * 0.215 / maxf(absf(out.x), absf(out.z)) + Vector3.UP * h.some(0.08, 0.19), out, 0.05, h.some(0.26, 0.6), [color, color.lightened(0.12), color.darkened(0.25)], 0.4, false, 0.07)
	return h.all
