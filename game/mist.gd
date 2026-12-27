extends FogVolume
# The air of the floor the player is on: thicker in rooms, so lamps have a glow around the lamp and light comes through a hole in shafts, and mist that
# lies on the floor. Everybody who moves pushes the mist aside and leaves a wake, and a blast sweeps the mist away for some seconds.
# The haze over everything further off isn't here but in city.gd (`volumetric_fog_density`). The engine reckons both together and lights both by every lamp.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const MOST := 28 # bodies that push the mist aside, the nearest to the player
const BLASTS := 4
const SWEEPS := 7.0 # seconds until the mist is back after a blast
const OVER := 5.0 # metres that the mist goes on past the edge of the floor
# What the air is like: how thick everywhere, how high the mist on the floor is, and how thick the mist. By how the floor is built, and inside by the walls.
const AIRS := {open = [0.0, 0.8, 0.16], crane = [0.0, 0.3, 0.02], rig = [0.005, 0.6, 0.1],
	office = [0.008, 0.4, 0.02], tile = [0.010, 0.8, 0.12], tank = [0.026, 0.5, 0.05], arch = [0.019, 0.6, 0.05], neon = [0.017, 0.6, 0.12], crypt = [0.022, 0.9, 0.13], hedge = [0.018, 0.8, 0.08]}
const LOOK := """
shader_type fog;
uniform vec4 bodies[28]; // where, and how wide the mist gives way: 0 for nobody
uniform vec4 wakes[28]; // and where each body was a moment ago
uniform vec4 blasts[4]; // where, and how far
uniform float back[4]; // how much of the mist is back
uniform float air = 0.0;
uniform float knee = 0.8;
uniform float deep = 0.1;
uniform float ground = 0.0;
uniform vec4 edge = vec4(0.0); // the floor from above: from x, z to x, z
uniform vec3 drift = vec3(0.0);
uniform vec4 fires[6]; // what burns (blaze.gd): where, and how strong: 0 for nothing
uniform float murky = 0.0; // smoke that hangs under the ceiling
uniform float swept = 0.0; // 1: the wave of a KABOOM has blown everything away

float rnd(vec3 c) { return fract(sin(dot(c, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float billow(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(rnd(i), rnd(i + vec3(1, 0, 0)), f.x), mix(rnd(i + vec3(0, 1, 0)), rnd(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(rnd(i + vec3(0, 0, 1)), rnd(i + vec3(1, 0, 1)), f.x), mix(rnd(i + vec3(0, 1, 1)), rnd(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void fog() {
	vec3 p = WORLD_POSITION;
	float high = p.y - ground;
	vec2 out_there = max(edge.xy - p.xz, p.xz - edge.zw);
	float past = max(out_there.x, out_there.y); // metres past the edge
	high += max(past, 0.0) * 0.7; // the mist spills over the edge, and falls
	float puffs = billow(p * vec3(0.42, 0.9, 0.42) + drift) * 0.65 + billow(p * vec3(1.1, 1.7, 1.1) + drift * 2.1) * 0.35;
	float lies = smoothstep(knee * (0.35 + 1.5 * puffs), 0.0, high) * step(-6.0, high) * smoothstep(0.22, 0.75, puffs);
	float much = 1.0;
	for (int i = 0; i < 28; i++) {
		if (bodies[i].w <= 0.0) { break; }
		vec3 along = wakes[i].xyz - bodies[i].xyz, off = p - bodies[i].xyz;
		float u = clamp(dot(off, along) / max(dot(along, along), 0.001), 0.0, 1.0);
		vec3 aside = off - along * u;
		aside.y *= 0.6;
		float far = length(aside) / (bodies[i].w * (1.0 + 0.5 * u));
		much *= mix(smoothstep(0.55, 1.25, far), 1.0, u * 0.5) * (1.0 + 0.7 * exp(-(far - 1.5) * (far - 1.5) * 6.0) * (1.0 - u)); // what's pushed aside piles up around the body
	}
	for (int i = 0; i < 4; i++) {
		if (blasts[i].w > 0.0) {
			float far = distance(p, blasts[i].xyz) / blasts[i].w;
			much *= mix(smoothstep(0.8, 1.05, far) * (1.0 + 1.6 * exp(-(far - 1.15) * (far - 1.15) * 30.0) * (1.0 - back[i])), 1.0, back[i]);
		}
	}
	lies *= mix(1.0, 0.25, smoothstep(0.0, 0.6, past)) * smoothstep(5.0, 1.0, past); // hardly any past the edge, or a player who hangs there sees nothing else
	float smoke = 0.0, glow = 0.0;
	for (int i = 0; i < 6; i++) {
		if (fires[i].w <= 0.0) { break; }
		vec3 off = p - fires[i].xyz;
		float up = off.y + 0.6, wide = 0.75 + max(up, 0.0) * 0.5, bend = up * 0.22;
		off.xz += vec2(sin(drift.y * 40.0 + up * 1.3), cos(drift.y * 31.0 + up * 1.1)) * bend;
		float column = smoothstep(wide, wide * 0.25, length(off.xz)) * smoothstep(-0.6, 0.9, up) * fires[i].w / (1.0 + up * 0.35);
		smoke += column;
		glow += column * exp(-max(up, 0.0) * 1.1);
	}
	smoke = smoke * (0.4 + 1.1 * puffs) * 0.34 + murky * 0.05 * smoothstep(1.0, 3.6, high) * (0.5 + puffs) * step(past, 0.3);
	DENSITY = ((air * (0.7 + 0.6 * puffs) * step(past, 0.3) + deep * lies) * much + smoke) * (1.0 - swept);
	ALBEDO = mix(vec3(0.9, 0.95, 1.0), vec3(0.3, 0.27, 0.25), clamp(smoke / max(DENSITY, 0.0001), 0.0, 1.0));
	EMISSION = vec3(1.0, 0.26, 0.04) * glow * 0.16;
}
"""

var arena: Node3D
var clock := 0.0
var wakes := {} # who: where that body was a moment ago
var blasts := [] # [where, how far, seconds]
var number := 0 # the floor this is for

func _ready() -> void:
	name = "mist"
	shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	var made := Shader.new()
	made.code = LOOK # before the material gets the shader, or the engine takes a thick fog of the engine's own without a word
	material = ShaderMaterial.new()
	material.shader = made

# A blast sweeps the mist away. big: metres.
func sweep(at: Vector3, big: float) -> void:
	blasts.push_front([at, big, 0.0])
	blasts.resize(mini(blasts.size(), BLASTS))

func settle(floor_number: int) -> void:
	number = floor_number
	var all: Rect2i = Floors.area(arena.tower_seed, number)
	var from := Vector2(all.position) * Arena.CELL
	var to := Vector2(all.end) * Arena.CELL
	size = Vector3(to.x - from.x + OVER * 2, Arena.FLOOR_H + 4.0, to.y - from.y + OVER * 2)
	var y := Arena.floor_y(number)
	position = Vector3((from.x + to.x) / 2, y + size.y / 2 - 4.0, (from.y + to.y) / 2)
	material.set_shader_parameter("ground", y)
	material.set_shader_parameter("edge", Vector4(from.x, from.y, to.x, to.y))

func _physics_process(delta: float) -> void:
	if not arena.player:
		return
	var now := maxi(arena.wave, 1)
	if now != number:
		settle(now)
	clock += delta
	var look: Dictionary = Floors.theme(arena.tower_seed, number)
	var kind: Array = AIRS.get(look.wall if look.shell == "inside" else look.shell, AIRS.open)
	var weather: Dictionary = arena.city.now
	var misty := clampf(inverse_lerp(0.004, 0.0105, weather.fog), 0, 1)
	var dry: float = 1.0 - 0.75 * weather.rain * float(look.shell != "inside") # rain beats the mist down
	material.set_shader_parameter("air", kind[0] + 0.002 * misty)
	material.set_shader_parameter("knee", kind[1] * (1 + 0.8 * misty))
	material.set_shader_parameter("deep", kind[2] * dry * (1 - 0.35 * misty)) # the haze is thick enough then
	material.set_shader_parameter("drift", arena.flutter.drift + Vector3.DOWN * clock * 0.02)
	material.set_shader_parameter("swept", smoothstep(0.0, 1.0, arena.city.kaboom.murk))
	arena.moonlight.light_volumetric_fog_energy = lerpf(6.0, 1.6, clampf(inverse_lerp(0.002, 0.006, weather.fog), 0, 1)) # shafts through every hole, but no white wall where the haze is thick
	give_way(delta)

# Everybody near the player who stands in the mist, or flies through the mist.
func give_way(delta: float) -> void:
	var me: Vector3 = arena.player.position
	var near := []
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies") + arena.get_tree().get_nodes_in_group("bodies"):
		if e.position.distance_squared_to(me) < 900:
			near.append([e.position.distance_squared_to(me), e])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var all := [arena.player] + near.slice(0, MOST - 1).map(func(n: Array) -> Node3D: return n[1])
	var bodies := PackedVector4Array()
	var behind := PackedVector4Array()
	var were := wakes
	wakes = {}
	for who: Node3D in all:
		var at := who.global_position + Vector3.UP * 0.7
		var was: Vector3 = were.get(who, at)
		was = was.lerp(at, 1 - exp(-delta * 1.6)) if was.distance_to(at) < 6 else at
		wakes[who] = was
		bodies.append(Vector4(at.x, at.y, at.z, 0.75 * (who.size if "size" in who and who.size is float else 1.0)))
		behind.append(Vector4(was.x, was.y, was.z, 0))
	bodies.resize(MOST)
	behind.resize(MOST)
	material.set_shader_parameter("bodies", bodies)
	material.set_shader_parameter("wakes", behind)
	var swept := PackedVector4Array()
	var back := PackedFloat32Array()
	for b: Array in blasts:
		b[2] += delta
		swept.append(Vector4(b[0].x, b[0].y, b[0].z, b[1] * (1 - exp(-b[2] * 5))))
		back.append(smoothstep(0.25, 1.0, b[2] / SWEEPS))
	blasts = blasts.filter(func(b: Array) -> bool: return b[2] < SWEEPS)
	swept.resize(BLASTS)
	back.resize(BLASTS)
	material.set_shader_parameter("blasts", swept)
	material.set_shader_parameter("back", back)
