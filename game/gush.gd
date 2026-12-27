extends MultiMeshInstance3D
# Blood in the air as one piece of something wet: ropes, sheets and arcs, which stretch, get thin and tear into drops. All the blood is one
# mesh like in bits.gd, written once and moved by the shader. Each has 60 blocks:
#   jet    five ropes of twelve, one after another out of the wound: what a bullet does
#   sheet  six rows of ten, which split into strands and the strands into drops: a shotgun, a blow, a body bursting
#   arc    two strands of thirty that fly side by side and stay one long curve: a blade. `across` is the way the arc is drawn out
#   spurt  three ropes of twenty that pump: where something came off, one after another
# How thick a block is follows from how far the block has been drawn out, and the block's colour from how thick the block is.
const Bits := preload("res://game/bits.gd")
const EACH := 60
const MOST := 170
const KINDS := ["jet", "sheet", "arc", "spurt"]
const LEAVES := {jet = 70, sheet = 130, arc = 130, spurt = 24} # blocks that go on when the rope is torn, and land (clots.gd)
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode skip_vertex_transform, shadows_disabled, fog_disabled; // with a golden haze before the blood the film takes blood for rust
""" + Bits.SHARED + """
varying vec3 paint;
varying vec3 lit;
varying float thin;
varying float wet;
vec3 fly(vec3 way, float t, float fall) { // from the wound
	return way * t + upwards * fall * t * t * 0.5;
}
void vertex() {
	// The gush's speed, [when, for how long, how thick], [dice, which kind, how the gush falls] and where. Then the way across, and how wide the gush goes.
	mat4 m = MODEL_MATRIX;
	float fast = length(m[0].xyz), age = now - m[1].x, life = m[1].y, size = m[1].z, seed = m[2].x, fall = m[2].z;
	float wide = INSTANCE_CUSTOM.x, reach = INSTANCE_CUSTOM.y, ground = INSTANCE_CUSTOM.z;
	int kind = int(m[2].y + 0.5), id = int(UV.x);
	vec3 way = m[0].xyz / max(fast, 0.001);
	vec3 across = normalize(COLOR.rgb - way * dot(COLOR.rgb, way) + vec3(0.0001, 0.0, 0.0002)), flat_up = normalize(cross(way, across));
	int row = kind == 0 ? id % 12 : kind == 1 ? id / 10 : kind == 2 ? id % 30 : id % 20; // along the strand
	int strand = kind == 0 ? id / 12 : kind == 1 ? id % 10 : kind == 2 ? id / 30 : id / 20;
	vec3 own = rnd(seed + float(id) + 991.0), whole = rnd(seed + float(strand) * 17.0 + 3.0);
	float u = age / life;
	vec3 p0, p1, beside = across;
	float before, torn, t = age, split = 0.0;
	vec3 sway = vec3(0.0);
	bool out_yet = true;
	if (kind == 1) {
		float r = float(row), c = float(strand);
		float bend = (c - 4.5) / 4.5 * wide, bend_next = (c - 3.5) / 4.5 * wide;
		float v = fast * (0.45 + 0.55 * (r + 0.5) / 6.0) * (0.85 + 0.15 * cos(c * 1.7 + seed));
		float v_next = fast * (0.45 + 0.55 * (r + 1.5) / 6.0) * (0.85 + 0.15 * cos(c * 1.7 + seed));
		float wave = sin(c * 1.4 + seed) * 0.12 + sin(r * 1.9 + seed * 0.7) * 0.06;
		vec3 dir = normalize(way * cos(bend) + across * sin(bend) + flat_up * wave);
		vec3 dir_next = normalize(way * cos(bend_next) + across * sin(bend_next) + flat_up * (sin((c + 1.0) * 1.4 + seed) * 0.12 + sin(r * 1.9 + seed * 0.7) * 0.06));
		p0 = fly(dir * v, t, fall);
		p1 = fly(dir * v_next, t, fall);
		beside = fly(dir_next * v, t, fall) - p0;
		before = fast * 0.012;
		torn = 0.42 + 0.3 * own.x;
		split = smoothstep(0.0, 0.14, u - 0.08 - 0.34 * whole.x - 0.08 * own.y);
		sway = across * cos(c * 1.4 + seed) * 0.5 + way * cos(r * 1.9 + seed * 0.7) * 0.4;
	} else if (kind == 2) {
		float k = float(row), v = fast * (0.72 + 0.28 * whole.x) * (1.0 - float(strand) * 0.22);
		float a0 = (k / 29.0 - 0.5) * 2.0 * wide, a1 = ((k + 1.0) / 29.0 - 0.5) * 2.0 * wide;
		vec3 off = flat_up * 0.09 * (whole.y - 0.5);
		p0 = fly(normalize(way * cos(a0) + across * sin(a0) + off + flat_up * 0.05 * sin(k * 0.7 + seed)) * v * (1.0 + 0.07 * sin(k * 1.1 + seed)), t, fall);
		p1 = fly(normalize(way * cos(a1) + across * sin(a1) + off + flat_up * 0.05 * sin((k + 1.0) * 0.7 + seed)) * v * (1.0 + 0.07 * sin((k + 1.0) * 1.1 + seed)), t, fall);
		before = size * 1.2;
		torn = 0.2 + 0.45 * (1.0 - abs(k / 29.0 - 0.5) * 1.4) * (0.5 + 0.5 * own.x) + 0.1 * own.y;
	} else {
		float k = float(row), lag = kind == 0 ? mix(0.009, 0.016, whole.x) : 0.0135;
		float t0 = age - k * lag, t1 = age - (k + 1.0) * lag; // the next one left the wound later
		float around = whole.y * TAU, off = wide * sqrt(whole.z);
		vec3 dir = way + (across * cos(around) + flat_up * sin(around)) * off;
		vec3 snake = across * sin(k * 0.9 + whole.x * 20.0) + flat_up * sin(k * 1.2 + whole.z * 20.0), snake_next = across * sin((k + 1.0) * 0.9 + whole.x * 20.0) + flat_up * sin((k + 1.0) * 1.2 + whole.z * 20.0);
		float pump = kind == 0 ? 1.0 - 0.045 * k : 0.62 + 0.38 * sin(k * 0.55 + seed), pump_next = kind == 0 ? 0.955 - 0.045 * k : 0.62 + 0.38 * sin((k + 1.0) * 0.55 + seed);
		float v = fast * (kind == 0 ? mix(0.55, 1.0, whole.z) : 1.0);
		out_yet = t0 > 0.0;
		p0 = fly((dir + snake * 0.05) * v * pump, max(t0, 0.0), fall);
		p1 = fly((dir + snake_next * 0.05) * v * pump_next, max(t1, 0.0), fall);
		before = v * lag;
		u = max(t0, 0.0) / (life - (kind == 0 ? 12.0 : 20.0) * lag);
		torn = 0.22 + 0.4 * own.x + (kind == 0 ? 0.02 * k : 0.1);
	}
	vec3 along = p1 - p0, mid = (p0 + p1) * 0.5;
	float far = length(along);
	paint = vec3(0.0);
	lit = vec3(0.0);
	thin = 0.0;
	wet = 1.0;
	if (!out_yet || age < 0.0 || u > 1.0 || far < 0.0005 || dot(mid, way) > reach || dot(mid, upwards) < ground || length(m[3].xyz + mid - CAMERA_POSITION_WORLD) < glass) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		vec3 z = along / far;
		vec3 x = beside - z * dot(beside, z);
		float gap = length(x);
		x = gap > 0.0005 ? x / gap : normalize(cross(z, vec3(0.31, 0.9, 0.29)));
		vec3 y = cross(z, x);
		float breaks = smoothstep(0.0, 0.1, u - torn), lump = 0.55 + 0.9 * own.y;
		vec3 big;
		float drop, depth;
		if (kind == 1) {
			depth = clamp(size * size * 1.1 / max(far + gap, 0.001) * lump, size * 0.12, size);
			drop = size * (0.25 + 0.45 * own.z);
			float cord = size * 0.32 * lump;
			big = vec3(mix(gap * 1.06, cord, split), mix(depth, cord, split), far * 1.12);
			depth = mix(depth, cord, split);
		} else {
			depth = size * lump * clamp(sqrt(before / far), 0.22, 1.25);
			drop = size * (0.35 + 0.5 * own.z);
			big = vec3(depth, depth, far + depth * 0.6);
		}
		vec3 torn_off = vec3(drop * 0.8, drop * 0.8, drop * (1.0 + min(fast * 0.12, 1.4)));
		big = mix(big, torn_off, breaks) * min(1.0, (1.0 - u) * 7.0);
		depth = mix(depth, drop * 0.7, breaks);
		vec3 q = x * VERTEX.x * big.x + y * VERTEX.y * big.y + z * VERTEX.z * big.z;
		vec3 n = normalize(x * NORMAL.x + y * NORMAL.y + z * NORMAL.z + normalize(x * VERTEX.x + y * VERTEX.y + z * VERTEX.z * 0.4) * 0.9 + sway * (1.0 - split)); // round to the light
		thin = 1.0 - smoothstep(0.012, 0.05, depth);
		paint = mix(vec3(0.3, 0.0, 0.006), vec3(0.74, 0.014, 0.009), thin) * (kind == 1 ? 0.45 + 0.65 * own.x : 0.75 + 0.4 * own.x);
		vec3 at = m[3].xyz + mid + q;
		lit = paint * (1.0 - 1.0 / (1.0 + flared(at, n, 0.35).r));
		VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	}
}
void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.0);
	ALBEDO = paint;
	ROUGHNESS = 1.0;
	EMISSION = lit + paint * (0.2 + 0.4 * thin * (0.3 + rim)); // the blood is never lost in the dark, and light comes through where the blood is thin
	ALBEDO = to_light(ALBEDO);
	EMISSION = to_light(EMISSION);
}
""" + Bits.WET

var arena: Node3D
var swarm: Bits.Swarm
var waiting: Array[Dictionary] = []

func _ready() -> void:
	swarm = Bits.Swarm.new(self, LOOK, Bits.blocks(EACH), MOST)
	arena.bits.swarms.append(swarm)

# Blood leaves a body. The pellets of one load, and all shots that hit the same place at once, make one big gush.
func pour(at: Vector3, dir: Vector3, power: float, how: String, across: Vector3) -> void:
	for w in waiting:
		if w.at.distance_to(at) < 0.5 and w.how == how:
			w.at = w.at.lerp(at, power / (w.power + power))
			w.dir = (w.dir + dir).normalized()
			w.power += power
			return
	waiting.append({at = at, dir = dir.normalized(), power = power, how = how, across = across})

func _process(_delta: float) -> void:
	for w in waiting:
		var much: float = minf(w.power, 6)
		var fast: float = 2.6 + sqrt(much) * 2.4
		arena.clots.pour(w.at, (w.dir + Vector3.UP * 0.25) * fast, int(30 + 60 * much), 0.9) # and all around
		match w.how:
			"arc":
				throw("arc", w.at, w.dir * fast * 0.95, 0.028 + 0.008 * minf(much, 3), 0.95, 0.75, w.across)
				if much > 2:
					throw("jet", w.at, (w.dir + Vector3.UP * 0.4) * fast * 0.8, 0.045, 0.4, 0.8)
			"sheet":
				for k in clampi(int(much / 1.3), 1, 4):
					var aside: Vector3 = w.dir.cross(Vector3.UP).normalized() * randfn(0, 0.45)
					throw("sheet", w.at, (w.dir + aside + Vector3.UP * randf_range(0.0, 0.7)).normalized() * fast * randf_range(0.8, 1.15), 0.055, randf_range(0.3, 0.55), 0.7)
				throw("jet", w.at, (w.dir * 0.4 + Vector3.UP * randf_range(0.5, 1.0)).normalized() * fast * 1.1, 0.05, 0.6, 0.85)
			_:
				throw("jet", w.at, (w.dir + Vector3.UP * randf_range(0.1, 0.4)).normalized() * fast * 1.1, 0.034 + 0.014 * minf(much, 2), 0.3, randf_range(0.6, 0.85))
				if much > 0.28: # and some blood comes back out, or the enemy the player shot hides all the blood from the player
					throw("jet", w.at, (w.dir * -0.25 + Vector3.UP * randf_range(0.4, 0.9) + w.dir.cross(Vector3.UP) * randfn(0, 0.7)).normalized() * fast * 0.85, 0.032 + 0.01 * minf(much, 2), 0.45, 0.75)
	waiting.clear()

# way: which way and how fast. across: see above; without `across` any direction. wide: how far the blood spreads, in radians. life: in seconds.
func throw(kind: String, at: Vector3, way: Vector3, size: float, wide: float, life: float, across := Vector3.ZERO) -> void:
	if across == Vector3.ZERO:
		across = way.cross(Vector3.UP).rotated(way.normalized(), randf_range(-0.7, 0.7))
	var wall: Dictionary = arena.ray(at, at + way * life, arena.WORLD | arena.ROOF)
	var low: Dictionary = arena.ray(at + Vector3.UP * 0.1, at + Vector3.DOWN * 5, arena.WORLD)
	arena.clots.pour(at, way, ceili(LEAVES[kind] * minf(size / 0.04, 1.6)), maxf(wide, 0.12), clampf(size, 0.001, 0.05), across, 0.2 if kind == "arc" else 1.0)
	var clock: float = arena.bits.clock
	swarm.add(Transform3D(way, Vector3(clock, life, size), Vector3(randi() % 50000, KINDS.find(kind), -9.8), at), Color(across.x, across.y, across.z),
		Color(wide, at.distance_to(wall.position) + 0.05 if wall else 100.0, low.position.y - at.y if low else -100.0, 0), clock + life)
