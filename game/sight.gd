extends MeshInstance3D
# Nearly dead, the player sees by the heart (issue 39). Everything beyond arm's reach sinks into the dark, until only lamps and eyes are left as points. With
# every heartbeat a ring of pale light runs out from the player over the floor, the walls and the dead, block by block, so the player sees the enemies once a
# beat, each time a step closer. This is the dark: one sheet in front of the eyes that takes the light away from what stands behind the sheet, by how far
# off that is. The ring is in paint.gd, because a ring can only shine on what has a colour.

const FAST := 13.0 # metres a second that a ring runs
const FAR := 26.0 # and how far
const DARK := """
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D depth : hint_depth_texture, filter_nearest;
global uniform vec4 heart_at;
global uniform vec4 heart_rings;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
float ring(float far, float at) { return step(far, at) * exp((far - at) * 0.3); }
void fragment() {
	vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	float away = length(there.xyz / there.w), far = distance((floor((INV_VIEW_MATRIX * vec4(there.xyz / there.w, 1.0)).xyz * 6.0 + 0.01) + 0.5) / 6.0, heart_at.xyz); // block by block
	float seen = max(smoothstep(3.0, 1.0, away), clamp(ring(far, heart_rings.x) * heart_rings.y + ring(far, heart_rings.z) * heart_rings.w, 0.0, 1.0));
	ALBEDO = vec3(mix(1.0, mix(0.045, 1.0, seen), heart_at.w));
}
"""

var arena: Node3D
var rings := [[FAR, 0.0], [FAR, 0.0]] # how far each ring is, and how strong
var sunk := 0.0 # how far everything has gone dark
var beaten := 0.0
var on := false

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
	visible = sunk > 0.004 or not arena.loaded # drawn once before anybody looks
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
