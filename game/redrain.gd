extends MultiMeshInstance3D
# A boss is dead, and blood rains (issue 39): first a fountain out of the boss, and then all of the blood comes down again on the whole floor, for some ten seconds.
# Every drop is a red streak. The floor gets wet and red (pools.gd), drops land on the player's eyes, and the rain is thickest around the player.

const Arena := preload("res://game/arena.gd")
const DROPS := 4200
const UP := 1.1 # seconds until the blood is back down
const POURS := 8.0
const ENDS := 13.0
const RED := Color("8a0606")
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float now = 0.0;
uniform float amount = 0.0;
uniform vec4 roof = vec4(0.0); // the next floor, from above: from x and z, to x and z
uniform float roof_at = 0.0; // and how high the floor hangs
varying float dark;
void vertex() {
	vec3 room = vec3(24.0, 16.0, 24.0), seed = INSTANCE_CUSTOM.xyz;
	vec3 fall = vec3(0.6, -13.0 - seed.x * 5.0, 0.4);
	vec3 p = mod(seed * room + fall * now - CAMERA_POSITION_WORLD + room * 0.5, room) - room * 0.5;
	float seen = step(INSTANCE_CUSTOM.w, amount) * step(length(p), 11.5) * step(0.9, length(p));
	vec3 there = CAMERA_POSITION_WORLD + p;
	seen *= 1.0 - step(there.y, roof_at) * step(roof.x, there.x) * step(roof.y, there.z) * step(there.x, roof.z) * step(there.z, roof.w); // no blood through a roof
	vec3 along = normalize(fall), across = normalize(cross(along, p));
	dark = 0.4 + 0.6 * fract(seed.x * 37.0);
	vec3 v = CAMERA_POSITION_WORLD + p + (across * VERTEX.x * (0.022 + 0.045 * seed.y * seed.y) + along * VERTEX.y * (0.25 + 0.7 * seed.z)) * seen;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v, 1.0);
}
void fragment() {
	ALBEDO = to_light(vec3(0.62, 0.008, 0.012) * dark);
}
"""

static var ink: ShaderMaterial
static var drops: MultiMesh

var arena: Node3D
var from := Vector3.ZERO # where the boss died
var t := 0.0
var drip := 0.0

# Made behind the loading screen (warmup.gd): the shader alone stopped the game for 0.6 seconds when the first boss died.
static func make() -> void:
	if ink:
		return
	ink = Arena.shaded(LOOK)
	drops = Arena.many_of(QuadMesh.new(), DROPS, "custom")
	for i in DROPS:
		drops.set_instance_transform(i, Transform3D())
		drops.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))

static func sample() -> MultiMeshInstance3D:
	make()
	var out: MultiMeshInstance3D = Arena.drawn(drops, ink)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.custom_aabb = AABB(Vector3.ONE * -0.5, Vector3.ONE) # the shader says where the drops are, so the engine thinks that there is nothing to draw
	return out

func _ready() -> void:
	make()
	material_override = ink
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -5000, Vector3.ONE * 10000)
	multimesh = drops
	arena.play("blood_spout", from)

# How hard the blood rains, 0-1.
func amount() -> float:
	return smoothstep(UP, UP + 0.7, t) * (1 - smoothstep(POURS, ENDS, t))

func _process(_delta: float) -> void:
	ink.set_shader_parameter("now", t)
	ink.set_shader_parameter("amount", amount() * (1 - arena.cover))
	var lid := roof()
	ink.set_shader_parameter("roof", Vector4(lid.position.x, lid.position.y, lid.end.x, lid.end.y))
	ink.set_shader_parameter("roof_at", arena.next.global_position.y if lid else 0.0)

# The next floor, as soon as the floor comes down: under there no blood falls (the user, 2026-12-30).
func roof() -> Rect2:
	if not is_instance_valid(arena.next) or not arena.next.visible:
		return Rect2()
	var cells: Rect2i = Arena.Floors.area(arena.tower_seed, arena.wave + 1).grow(-1)
	return Rect2(cells.position * Arena.CELL, cells.size * Arena.CELL)

func _physics_process(delta: float) -> void:
	t += delta
	if t > ENDS or not is_instance_valid(arena.level):
		queue_free()
		return
	if t < 0.7: # the fountain
		arena.spray(from, (Vector3.UP * 2 + Vector3(randfn(0, 0.5), 0, randfn(0, 0.5))).normalized(), 3.0)
		return
	var hard := amount()
	var you: Vector3 = arena.player.position
	var lid := roof()
	for k in int(hard * 13 + randf()):
		var off := Vector2.from_angle(randf() * TAU) * 13 * sqrt(randf())
		var at := Vector3(you.x + off.x, arena.level.global_position.y, you.z + off.y)
		if arena.pools.is_floor(at, Vector3.UP) and not (arena.shell and arena.shell.is_covered(at)) and not lid.has_point(Vector2(at.x, at.z)):
			arena.pools.paint(at, randf_range(0.14, 0.6), randf_range(0.7, 1.0), randf(), randf_range(0.4, 0.8))
			arena.pools.quiet = 0.0
			if k < 2:
				arena.sounds.downpour(at, hard)
				var b = arena.burst(at + Vector3.UP * 0.04, RED, 5, 0.04)
				b.slowest = 0.8
				b.fastest = 2.6
				b.life = 0.35
	drip -= delta * hard * (1 - arena.cover)
	if drip < 0 and not lid.has_point(Vector2(you.x, you.z)):
		drip = randf_range(0.12, 0.4)
		arena.play("blood_skin", null, randf_range(0.77, 1.21), linear_to_db(maxf(0.01, hard * (1 - arena.cover))))
		arena.player.limbs.splashed(arena.player.position + Vector3.UP, 0.5)
		arena.hud.eyes.land(Vector2(randf() * arena.hud.eyes.wide, randf()), randf_range(0.006, 0.02), randf_range(0.5, 0.9))
