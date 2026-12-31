extends MeshInstance3D
# Nearly dead, the player sees by the heart (issue 39). Everything beyond arm's reach sinks into the dark, until only lamps and eyes are left as points. With
# every heartbeat a ring of pale light runs out from the player over the floor, the walls and the dead, block by block, so the player sees the enemies once a
# beat, each time a step closer. This is the dark: one sheet in front of the eyes that takes the light away from what stands behind the sheet, by how far
# off that is. The ring is in paint.gd, because a ring can only shine on what has a colour.
# The same sheet is the circle of darkness around a boss (`benights` in ram.gd, issue 86): a ball that takes the light of every lamp, torch and shot, on the floor and on the
# way to the player's eyes. Never all of the light, and eyes and embers are bright enough to be seen in there.

const FAST := 13.0 # metres a second that a ring runs
const FAR := 26.0 # and how far
const DARK := """
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D depth : hint_depth_texture, filter_nearest;
uniform vec4 night = vec4(0.0); // the middle of a boss's darkness, and how far the darkness reaches
global uniform vec4 heart_at;
global uniform vec4 heart_rings;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
float ring(float far, float at) { return step(far, at) * exp((far - at) * 0.3); }
void fragment() {
	vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	float away = length(there.xyz / there.w), far = distance((floor((INV_VIEW_MATRIX * vec4(there.xyz / there.w, 1.0)).xyz * 6.0 + 0.01) + 0.5) / 6.0, heart_at.xyz); // block by block
	float seen = max(smoothstep(3.0, 1.0, away), clamp(ring(far, heart_rings.x) * heart_rings.y + ring(far, heart_rings.z) * heart_rings.w, 0.0, 1.0));
	ALBEDO = vec3(mix(1.0, mix(0.045, 1.0, seen), heart_at.w));
	if (night.w > 0.1) {
		vec3 eye = CAMERA_POSITION_WORLD, spot = (INV_VIEW_MATRIX * vec4(there.xyz / there.w, 1.0)).xyz, way = (spot - eye) / max(away, 0.01);
		float on_floor = distance((floor(spot * 5.0 + 0.01) + 0.5) / 5.0, night.xyz) / night.w; // the edge is made of blocks
		float nearest = dot(night.xyz - eye, way), half_ = sqrt(max(night.w * night.w - dot(night.xyz - eye, night.xyz - eye) + nearest * nearest, 0.0));
		float through = max(min(nearest + half_, away) - max(nearest - half_, 0.0), 0.0) / night.w; // how much of the ball lies between the eyes and the thing
		ALBEDO *= mix(0.26, 1.0, smoothstep(0.62, 1.0, on_floor)) * mix(0.42, 1.0, exp(-0.9 * through * through)); // squared, or the ball has an edge like a dome of glass
	}
}
"""

var arena: Node3D
var rings := [[FAR, 0.0], [FAR, 0.0]] # how far each ring is, and how strong
var sunk := 0.0 # how far everything has gone dark
var beaten := 0.0
var on := false
var night := 0.0 # how far a boss's darkness reaches right now

func _ready() -> void:
	mesh = QuadMesh.new()
	extra_cull_margin = 16384
	custom_aabb = AABB(Vector3.ONE * -1000, Vector3.ONE * 2000)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var made := ShaderMaterial.new()
	var dark := Shader.new()
	dark.code = DARK
	made.shader = dark
	made.render_priority = 100 # over the smoke and the fire
	material_override = made

func _process(delta: float) -> void:
	var p = arena.player
	var hud = arena.hud
	var hurt := clampf(1 - (p.health - 10) / 26.0, 0, 1) if not arena.over and (not hud.grave or not hud.grave.is_in()) and p.last.how == "" else 0.0 # a player who is dragged away has to see the zombies
	sunk = move_toward(sunk, hurt * (0.6 if p.down else 1.0), delta * (0.8 if hurt > sunk else 2.0))
	var dark := 0.0
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if e.boss and e.has_method("benights") and not (hud.grave and hud.grave.is_in()):
			dark = e.benights()
			material_override.set_shader_parameter("night", Vector4(e.global_position.x, e.global_position.y + 1.6, e.global_position.z, night))
	night = move_toward(night, dark, delta * 5.0)
	if night <= 0.1:
		material_override.set_shader_parameter("night", Vector4.ZERO)
	visible = sunk > 0.004 or night > 0.1 or not arena.loaded # drawn once before anybody looks
	if hud.beaten < beaten and sunk > 0: # the heart beats
		rings.pop_back()
		rings.push_front([0.3, 1.0])
	beaten = hud.beaten
	for r: Array in rings:
		r[0] = minf(r[0] + FAST * delta, FAR)
		r[1] = 1 - smoothstep(FAR * 0.45, FAR, r[0])
	if not visible:
		if on:
			RenderingServer.global_shader_parameter_set("heart_at", Vector4.ZERO)
		on = false
		return
	on = true
	var at: Vector3 = p.global_position + Vector3.UP
	RenderingServer.global_shader_parameter_set("heart_at", Vector4(at.x, at.y, at.z, sunk))
	RenderingServer.global_shader_parameter_set("heart_rings", Vector4(rings[0][0], rings[0][1], rings[1][0], rings[1][1]))
