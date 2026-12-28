extends MultiMeshInstance3D
# The tower bleeds (issue 39). Down the outside runs the blood that was spilled on each floor: the more blood on a floor, the more streaks below the floor's edge,
# nearest to where the blood lies, and the streaks run on while the player looks. Below hang the streaks of every floor the player has been on. The wall a
# player falls along (facade.gd) has the same streaks, so a falling player passes all the blood of the whole climb.

const Arena := preload("res://game/arena.gd")
const MOST := 900
const EACH := 44 # streaks below one floor
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode cull_disabled;
uniform float now = 0.0;
varying flat vec4 mine; // which one, when the blood came, how far down and how wide in metres
varying vec2 at;
float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	mine = INSTANCE_CUSTOM;
	at = vec2((UV.x - 0.5) * mine.w, UV.y * mine.z);
}
void fragment() {
	vec2 c = floor(at / 0.07);
	float each = rnd(vec2(c.x, mine.x * 97.0)), wide = floor(mix(c.x, c.x / 2.0, 0.5));
	float side = abs(c.x * 0.14 / mine.w);
	float far = mine.z * (0.12 + 0.88 * each * each) * (1.0 - side * side * 0.75);
	float down = min(far, max(now - mine.y, 0.0) * (0.35 + each * 1.3)); // each stream has a separate speed
	float tip = down - c.y * 0.07;
	if (tip < 0.0 || rnd(c + mine.x * 31.0) < 0.3 * smoothstep(0.3, 1.0, at.y / max(down, 0.1)) * step(0.14, tip)) { discard; }
	float old = clamp((now - mine.y) / 240.0, 0.0, 1.0) * 0.45;
	vec3 red = mix(vec3(0.62, 0.006, 0.01), vec3(0.34, 0.0, 0.006), rnd(c * 1.7 + 3.0)) * (1.0 + 0.7 * step(tip, 0.14));
	red = mix(red, vec3(0.13, 0.02, 0.012), old);
	ALBEDO = to_light(red);
	EMISSION = to_light(red * 0.62); // blood is the strongest red there is, on a dark wall as well
	ROUGHNESS = 0.1 + 0.6 * old;
	SPECULAR = 0.7;
}
"""

static var ink: ShaderMaterial

var arena: Node3D
var spilled := {} # floor: how much blood, in square metres
var hung := {} # floor: how many streaks
var plan := [] # the outline of the tower, which follows the floor the player is on
var clock := 1000.0 # so the blood of long ago has run down already
var count := 0
var ours := true # the tower's own streaks, and not a copy for the wall the player falls along

func _init() -> void:
	if not ink:
		var made := Shader.new()
		made.code = LOOK
		ink = ShaderMaterial.new()
		ink.shader = made
	material_override = ink
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -300, Vector3.ONE * 900)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	var quad := QuadMesh.new()
	quad.center_offset.y = -0.5 # hangs from the top edge
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0

func _process(delta: float) -> void:
	if ours:
		clock += delta
		ink.set_shader_parameter("now", clock)

# How many streaks so much blood makes.
func many(floor_number: int) -> int:
	return mini(int(sqrt(spilled.get(floor_number, 0.0)) * 3.2), EACH)

# at: the middle of the upper edge, on the wall. out: away from the wall.
func runs(at: Vector3, out: Vector3, long: float, wide: float, born: float) -> void:
	var i := count % MOST
	multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP.cross(out) * wide, Vector3.UP * long, out), at + out * 0.03))
	multimesh.set_instance_custom_data(i, Color(randf(), born, long, wide))
	count += 1
	multimesh.visible_instance_count = mini(count, MOST)

# A place on the outline, as near to there as a few tries find. [where, which way is out]
func rim(near: Vector2, tries: int, dice: RandomNumberGenerator) -> Array:
	var best := []
	for k in tries:
		var r: Rect2 = plan[dice.randi() % plan.size()]
		var side := dice.randi() % 4
		var out: Vector2 = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP][side]
		var at := r.get_center() + out * r.size / 2 + Vector2(out.y, out.x).abs() * r.size * dice.randf_range(-0.48, 0.48)
		if plan.all(func(o: Rect2) -> bool: return not o.has_point(at + out * 0.4)) and (not best or at.distance_to(near) < best[0].distance_to(near)):
			best = [at, out]
	return best

func hangs(floor_number: int, near: Vector2, tries: int, born: float, dice: RandomNumberGenerator) -> void:
	var spot := rim(near, tries, dice)
	if spot:
		runs(Vector3(spot[0].x, Arena.floor_y(floor_number) - 0.04, spot[0].y), Vector3(spot[1].x, 0, spot[1].y), dice.randf_range(2.2, 6.4), dice.randf_range(0.5, 2.2), born)

# Blood lands on the floor the player is on.
func takes(at: Vector3, much: float) -> void:
	var n: int = arena.wave
	spilled[n] = spilled.get(n, 0.0) + much
	if plan and hung.get(n, 0) < many(n):
		hung[n] = hung.get(n, 0) + 1
		var dice := RandomNumberGenerator.new()
		hangs(n, Vector2(at.x, at.z), 14, clock, dice)

# The tower below the player has another shape, up to that height (raise_to in city.gd). The blood gets the shape from there and never works out the shape alone:
# when the player climbs, the tower only changes some seconds after the floor, and once all blood hung in the air on the outline of the floor below.
func moves_in(y: float, shape: Array) -> void:
	plan = shape if not arena.crane else []
	count = 0
	multimesh.visible_instance_count = 0
	if not plan:
		return
	var dice := RandomNumberGenerator.new()
	for n: int in spilled:
		if n > 0 and Arena.floor_y(n) < y + 1:
			hung[n] = many(n)
			dice.seed = hash([arena.tower_seed, n])
			for k in hung[n]:
				hangs(n, plan[0].get_center(), 4, clock - 200.0, dice)
