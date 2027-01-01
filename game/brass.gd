extends MultiMeshInstance3D
# Empty shells: out of the gun, down, two bounces, and then the shells lie there until there are MOST newer shells. Where and when each shell comes
# down is worked out once, when the shell is thrown, and the shader does the rest, so a floor full of shells costs nothing.
const Bits := preload("res://game/bits.gd")
const MOST := 360
const G := 11.0
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
#include "res://game/rift.gdshaderinc"
render_mode skip_vertex_transform, shadows_disabled;
""" + Bits.SHARED + """
uniform float lowest = -1e6; // the shells on floors the player has left are gone
uniform float highest = 1e6;
varying vec3 light;
void vertex() {
	mat4 m = MODEL_MATRIX; // [how fast, when and which way the shell rolls, long and thick and how high the ground is, where], and as custom: when the shell lands, dice, how fast the shell is still going then, when the shell rolls over an edge
	float age = now - m[1].x, lands = INSTANCE_CUSTOM.x, dice = INSTANCE_CUSTOM.y;
	vec3 b = rnd(dice + 5.0), v = m[0].xyz, along = vec3(m[1].y, 0.0, m[1].z), at;
	float up = INSTANCE_CUSTOM.z, second = 2.0 * up / 11.0, third = second * 0.4, whole = lands + second + third;
	at = m[3].xyz + v * min(age, lands) - vec3(0.0, 5.5, 0.0) * min(age, lands) * min(age, lands);
	float t = age - lands;
	if (t > 0.0) {
		at.y = m[2].z;
		at += along * min(t, second + third);
		if (t < second) at.y += up * t - 5.5 * t * t;
		else if (t < second + third) { float s = t - second; at.y += up * 0.4 * s - 5.5 * s * s; }
		at += along * 0.35 * (1.0 - exp(-max(t - second - third, 0.0) * 6.0)); // the shell rolls a little
		float off = t - INSTANCE_CUSTOM.w;
		if (INSTANCE_CUSTOM.w > 0.0 && off > 0.0) at += along * off * 0.6 - vec3(0.0, 5.5, 0.0) * off * off; // over an edge, and down
	}
	float left = max(whole - age, 0.0), yaw = b.x * TAU + left * 7.0 * (b.y - 0.5), pitch = left * mix(14.0, 26.0, b.z);
	vec3 z = vec3(cos(yaw) * cos(pitch), sin(pitch), sin(yaw) * cos(pitch)), x = normalize(cross(vec3(0.0, 1.0, 0.0), vec3(cos(yaw), 0.0, sin(yaw)))), y = cross(z, x);
	light = vec3(0.0);
	bool falls = lands > 20.0 || INSTANCE_CUSTOM.w > 0.0 && t > INSTANCE_CUSTOM.w; // past the tower, down to where nobody sees a shell any more
	if (age < 0.0 || at.y < lowest && !falls || at.y > highest || age > lands && lands > 20.0 || at.y < m[3].y - 25.0) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		vec3 n = x * NORMAL.x + y * NORMAL.y + z * NORMAL.z;
		at.y += m[2].y * 0.5;
		float near = min(1.0, 0.45 + age * 1.4); // right beside the player's eyes the shell would be as big as a bottle
		at += x * VERTEX.x * m[2].y * near + y * VERTEX.y * m[2].y * near + z * VERTEX.z * m[2].x * near;
		light = flared(at, n, 0.2);
		VERTEX = (VIEW_MATRIX * vec4(at + riven(at), 1.0)).xyz;
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	}
}
void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * light;
	METALLIC = 0.35;
	ROUGHNESS = 0.28;
	SPECULAR = 0.9;
	ALBEDO = to_light(ALBEDO);
	EMISSION = to_light(EMISSION);
}
"""
# long and thick in metres, colour, how fast the shell is thrown out. Bigger than real shells, or the player would never see a shell
const ALL := {
	pistol = [0.055, 0.022, "d2a24a", 2.4], smg = [0.055, 0.022, "d2a24a", 3.0], rifle = [0.085, 0.024, "c4954a", 3.2], minigun = [0.1, 0.028, "c4954a", 3.6], drone = [0.05, 0.02, "d2a24a", 2.0], cannon = [0.2, 0.06, "b98b3c", 3.0]}
var arena: Node3D
var swarm: Bits.Swarm
var floor_now := 0
var lie := {} # which shell: [where the shell came down, what kind]

func _ready() -> void:
	swarm = Bits.Swarm.new(self, LOOK, shell(), MOST)
	arena.bits.swarms.append(swarm)

# A rim, a body, a neck and a black hole, along z.
static func shell() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Array in [[Vector3(1.1, 1.1, 0.1), -0.45, 0.75], [Vector3(0.94, 0.94, 0.66), -0.07, 1.0], [Vector3(0.74, 0.74, 0.22), 0.37, 0.95], [Vector3(0.5, 0.5, 0.03), 0.485, 0.08]]:
		var box := BoxMesh.new().get_mesh_arrays()
		for k: int in box[Mesh.ARRAY_INDEX]:
			tool.set_normal(box[Mesh.ARRAY_NORMAL][k])
			tool.set_color(Color(part[2], part[2], part[2]))
			tool.add_vertex(box[Mesh.ARRAY_VERTEX][k] * part[0] + Vector3.BACK * part[1])
	return tool.commit()

# Out of this gun, at a place, to the gun's right, while the shooter moves. Returns when the player hears the shell land, or -1 if the shell never does.
func out(id: String, at: Vector3, right: Vector3, speed := Vector3.ZERO, audible := true) -> float:
	if arena.wave != floor_now: # up or down
		floor_now = arena.wave
		only(arena.floor_y(floor_now) - 4, arena.floor_y(floor_now) + 5.4)
	var of: Array = ALL.get(id, ALL.pistol)
	var v: Vector3 = (right * randf_range(0.7, 1.1) + Vector3.UP * randf_range(0.6, 1.0) + right.cross(Vector3.UP) * randf_range(-0.35, 0.15)) * of[3] + speed * 0.8
	var level := Vector3(v.x, 0, v.z)
	var wall: Dictionary = arena.ray(at, at + level * 0.9, arena.WORLD)
	if wall: # the shell drops at the foot of the wall
		v = level * (maxf(at.distance_to(wall.position) - 0.1, 0) / maxf(level.length() * 0.9, 0.01)) + Vector3.UP * v.y
	var lands := 0.8
	var ground := {}
	for i in 2: # where the shell comes down depends on how high the ground is there
		var over := at + Vector3(v.x, 0, v.z) * lands
		ground = arena.ray(over + Vector3.UP * 0.1, over + Vector3.DOWN * 14, arena.SOLID)
		if not ground:
			break
		lands = (v.y + sqrt(maxf(v.y * v.y + 2 * G * (at.y - ground.position.y), 0.01))) / G
	if ground:
		lie[swarm.next] = [ground.position, id]
	else:
		lie.erase(swarm.next)
		lands = 99.0
	var fast: float = absf(v.y - G * minf(lands, 3)) * randf_range(0.2, 0.32)
	var along := Vector3(v.x, 0, v.z).rotated(Vector3.UP, randf_range(-0.5, 0.5)) * 0.38 + Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.25, 0.25))
	var off := rolls_off(at + Vector3(v.x, 0, v.z) * lands, along, fast, ground.position.y) if ground else 0.0
	if off:
		lie.erase(swarm.next)
	swarm.add(Transform3D(v, Vector3(arena.bits.clock, along.x, along.z), Vector3(of[0], of[1], ground.position.y + 0.004 if ground else 0.0), at), Color(of[2]), Color(lands, randi() % 1000, fast, off), INF)
	if audible and ground:
		var cue: String = {cannon = "cannon_brass", minigun = "belt_brass", drone = "drone_brass"}.get(id, "casing")
		var contact := at + Vector3(v.x, 0, v.z) * lands
		contact.y = ground.position.y
		get_tree().create_timer(lands, false).timeout.connect(clink.bind(cue, contact, arena.wave))
	return lands if ground else -1.0

# When, in seconds after the landing, a shell that bounces and rolls that way has no ground any more, or 0 if the shell stays: a shell that landed on the parapet rolled on through the air
# and hung there over the street (the user, 2026-12-31).
func rolls_off(from: Vector3, along: Vector3, fast: float, high: float) -> float:
	var bounces := 2.8 * fast / G # as in the shader: two bounces, and then the shell rolls a little
	for k in 5:
		var far := (bounces + 0.35) * k / 4.0
		var there := Vector3(from.x, high, from.z) + along * far
		if not arena.ray(there + Vector3.UP * 0.12, there + Vector3.DOWN * 0.1, arena.SOLID):
			return maxf(minf(far, bounces), 0.02) if far <= bounces else bounces - log(maxf(1 - (far - bounces) / 0.35, 0.05)) / 6
	return 0.0

# What the shells lie on goes, and the shells drop. Each shell keeps the shell's own place in the swarm: once a shell that dropped took the place of another shell
# in the list, and the game broke on the shell that was gone.
func drops(thing: AABB) -> void:
	var next := swarm.next
	for k: int in lie.keys():
		var was: Array = lie[k]
		if thing.grow(0.2).has_point(was[0]):
			swarm.next = k
			out(was[1], was[0] + Vector3.UP * 0.05, Vector3(randfn(0, 0.3), 0, randfn(0, 0.3)), Vector3.ZERO, false)
	swarm.next = next

func clink(cue: String, at: Vector3, floor_number: int) -> void:
	if arena.wave != floor_number or arena.over or not is_inside_tree():
		return
	if at.distance_squared_to(arena.player.camera.global_position) < 484:
		arena.play(cue, at)

# Shells that lie between the two heights are still there.
func only(low: float, high: float) -> void:
	swarm.look.set_shader_parameter("lowest", low)
	swarm.look.set_shader_parameter("highest", high)
