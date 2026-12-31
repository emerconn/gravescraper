extends RefCounted
# Whatever the player can take from the floor shines for a moment, again and again: a band of light runs over the thing, first over what is near and then over what is further off, like a
# wave from the player outwards. The user: "really hard to see things on the floor that can be picked up and used", and no arrow for everything.
# The light is one material for everything, laid over the thing's own blocks (`material_overlay`), so nothing has to be made or moved.

const Arena := preload("res://game/arena.gd")
const EVERY := 2.2 # seconds from one shine to the next. The shader has the same number
const FAR := 12.0 # metres: what is further off waits until the player comes nearer
const MOST := 12 # things at once, the nearest first
const ARMS := 2 # and of the arms that lie about everywhere only so many
const LOOKS := 0.25 # seconds between two looks around
const LIGHT := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
#include "res://game/rift.gdshaderinc"
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
varying vec3 there; // from the middle of the thing
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	there = at - NODE_POSITION_WORLD;
	VERTEX += NORMAL * 0.003 + transpose(mat3(MODEL_MATRIX)) * riven(at);
}
void fragment() {
	float run = fract((TIME - length(NODE_POSITION_WORLD - CAMERA_POSITION_WORLD) * 0.05) / 2.2) * 2.2 / 0.55; // 0 to 1 while the light runs over the thing, and then nothing
	float on = sin(3.1416 * clamp(run, 0.0, 1.0));
	float band = smoothstep(0.16, 0.0, abs(dot(there, normalize(vec3(0.7, 1.0, 0.35))) - (run * 1.5 - 0.75)));
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = to_light(vec3(1.0, 0.9, 0.66) * clamp(on * (0.1 + 0.3 * rim * rim) + band * on * 0.75, 0.0, 1.0));
}
"""

static var look: ShaderMaterial

var arena: Node3D
var due := 0.0
var shines: Array[Node3D] = [] # what has the light on now

func _init(from: Node3D) -> void:
	arena = from

static func light() -> ShaderMaterial:
	if not look:
		look = Arena.shaded(LIGHT)
	return look

func step(delta: float) -> void:
	due -= delta
	if due > 0:
		return
	due = LOOKS
	var now := near()
	for n: Variant in shines:
		if is_instance_valid(n) and n not in now:
			lays(n, false)
	for n in now:
		if n not in shines:
			lays(n, true)
	shines = now

# Everything around the player that F could take from the floor, nothing that anybody holds or that is on the way through the air.
func near() -> Array[Node3D]:
	var here: Vector3 = arena.player.position
	var tree: SceneTree = arena.get_tree()
	var all: Array = arena.loose.things.values().filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.linear_velocity.length() < 2)
	for group: String in ["dolls", "staffs", "lost_wings"]:
		all.append_array(tree.get_nodes_in_group(group))
	all.append_array(tree.get_nodes_in_group("axes").filter(func(a: Node3D) -> bool: return a.stuck))
	all.append_array(tree.get_nodes_in_group("warheads").filter(func(w: Node3D) -> bool: return w.mood == "lies"))
	if arena.carriers.prize != null and is_instance_valid(arena.carriers.prize) and arena.carriers.prize.lying:
		all.append(arena.carriers.prize)
	if arena.studio and arena.studio.live:
		all.append_array(arena.studio.live.tossed.values().filter(func(g: Variant) -> bool: return is_instance_valid(g) and g.lies and g.gun))
	var arms: Array = arena.player.graft.lying(false) + sorted(arena.player.graft.lying(true), here).slice(0, ARMS)
	var found: Array[Node3D] = []
	found.assign(sorted(all + arms, here).slice(0, MOST))
	return found

func sorted(all: Array, here: Vector3) -> Array:
	var close := all.filter(func(n: Node3D) -> bool: return n.is_inside_tree() and not n.is_queued_for_deletion() and n.is_visible_in_tree() and n.global_position.distance_to(here) < FAR)
	close.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(here) < b.global_position.distance_squared_to(here))
	return close

func lays(on: Node3D, much: bool) -> void:
	for m: GeometryInstance3D in on.find_children("*", "GeometryInstance3D", true, false):
		if not m is Label3D and not m is GPUParticles3D and (m.material_overlay == null or m.material_overlay == look):
			m.material_overlay = light() if much else null

# Behind the loading screen, or the first thing on the first floor would make the shader in the middle of the game: once as one mesh and once as copies.
static func sample() -> Node3D:
	var root := Node3D.new()
	var one := Arena.mesh_box(Vector3.ONE * 0.1, Arena.matte(Color.GRAY))
	one.material_overlay = light()
	root.add_child(one)
	var many := Arena.drawn(Arena.many_of(Arena.box_mesh(Vector3.ONE * 0.1), 1), Arena.matte(Color.GRAY))
	many.material_overlay = light()
	root.add_child(many)
	return root
