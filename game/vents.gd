extends Node3D
# The glowing grates of the boilers: the grates steam, the air above the grates shimmers, and now and then a grate blasts out fire.
# One Vents node looks after all the grates of a floor. Only grates near the player do anything.

const Arena := preload("res://game/arena.gd")
const NEAR := 18.0 # metres
const STEAMING := 5 # at once; the nearest grates
const WIDE := 0.85 # how far from the middle of a grate the fire gets you
const TALL := 2.6
const WARNING := 1.1 # seconds the grate hisses and brightens first
const BURNS := 1.3 # and seconds the grate burns
const EVERY := [9.0, 26.0] # seconds between two blasts of the same grate
const BITE := 12 # what the fire does to the player each time
const HEAT := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
varying float seed;
void vertex() {
	seed = MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z;
	vec3 to = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz; // stands up, and turns to you
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	vec3 at = MODEL_MATRIX[3].xyz + side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}
void fragment() {
	vec2 edge = smoothstep(vec2(0.0), vec2(0.3, 0.12), UV) * smoothstep(vec2(0.0), vec2(0.3, 0.5), 1.0 - UV);
	float much = edge.x * edge.y;
	float a = sin(UV.y * 18.0 + TIME * 7.0 + seed) + sin(UV.y * 10.0 + UV.x * 9.0 + TIME * 4.6);
	float b = sin(UV.x * 25.0 + TIME * 5.3 + seed) + sin(UV.y * 14.0 + TIME * 6.1);
	ALBEDO = to_screen(texture(screen, SCREEN_UV + vec2(a, b) * 0.0015 * much).rgb) + vec3(0.05, 0.015, 0.0) * much;
	ALPHA = smoothstep(0.0, 0.25, much);
	ALBEDO = to_light(ALBEDO);
}
"""

static var steam_look: StandardMaterial3D
static var fire_look: StandardMaterial3D
static var heat_look: ShaderMaterial

var arena: Node3D
var grates: Array[Vector3] = [] # on this floor, in metres
var due: Array[float] = [] # seconds until each does something next
var going := {} # grate: seconds since the grate began to hiss
var fires := {} # grate: everything the player sees of the fire
var steam: Array[CPUParticles3D] = []
var shimmer: Array[MeshInstance3D] = []
var think := 0.0
var bite := 0.0

func add(at: Vector3) -> void:
	grates.append(at)
	due.append(randf_range(4, EVERY[1]))

func _ready() -> void:
	for i in STEAMING:
		var s := puff()
		steam.append(s)
		add_child(s)
		var h := MeshInstance3D.new()
		h.mesh = QuadMesh.new()
		h.mesh.size = Vector2(1.6, 1.05)
		h.mesh.center_offset = Vector3(0, 0.52, 0)
		h.material_override = heat()
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.extra_cull_margin = 2
		h.hide()
		shimmer.append(h)
		add_child(h)

static func heat() -> ShaderMaterial:
	if not heat_look:
		heat_look = ShaderMaterial.new()
		heat_look.shader = Shader.new()
		heat_look.shader.code = HEAT
		heat_look.render_priority = -1 # the shimmer draws what's behind the shimmer again, which would wipe out steam drawn before
	return heat_look

# Soft, see-through and slowly growing.
static func puff() -> CPUParticles3D:
	if not steam_look:
		steam_look = StandardMaterial3D.new()
		var soft := GradientTexture2D.new()
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(0.5, 0.5)
		soft.fill_to = Vector2(0.5, 0.0)
		soft.width = 64
		soft.height = 64
		soft.gradient = Gradient.new()
		soft.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
		steam_look.albedo_texture = soft
		steam_look.albedo_color = Color(0.95, 0.8, 0.7, 0.62)
		steam_look.vertex_color_use_as_albedo = true
		steam_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		steam_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		steam_look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		steam_look.billboard_keep_scale = true
	var s := CPUParticles3D.new()
	s.mesh = QuadMesh.new()
	s.mesh.size = Vector2.ONE * 0.95
	s.material_override = steam_look
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.emitting = false
	s.amount = 18
	s.lifetime = 2.6
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	s.emission_box_extents = Vector3(0.5, 0.02, 0.5)
	s.direction = Vector3.UP
	s.spread = 12
	s.gravity = Vector3(0.12, 0.25, 0.05)
	s.initial_velocity_min = 0.35
	s.initial_velocity_max = 0.8
	s.angle_max = 360
	s.scale_amount_min = 0.6
	s.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1))
	s.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0, 0.2, 1])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	s.color_ramp = fade
	return s

# White hot at the bottom, then yellow, orange and red, and the fire ends as soot.
static func flames() -> CPUParticles3D:
	if not fire_look:
		fire_look = StandardMaterial3D.new()
		fire_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fire_look.vertex_color_use_as_albedo = true
		fire_look.vertex_color_is_srgb = true
	var fire := CPUParticles3D.new()
	fire.emitting = false
	fire.mesh = Arena.box_mesh(Vector3.ONE * 0.42)
	fire.material_override = fire_look
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.amount = 90
	fire.lifetime = 0.6
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fire.emission_box_extents = Vector3(0.42, 0.05, 0.42)
	fire.direction = Vector3.UP
	fire.spread = 9
	fire.gravity = Vector3.ZERO
	fire.initial_velocity_min = 3
	fire.initial_velocity_max = 7.5
	fire.angle_max = 90
	fire.angular_velocity_max = 260
	fire.scale_amount_min = 0.25
	var size := Curve.new()
	size.add_point(Vector2(0, 0.7))
	size.add_point(Vector2(0.25, 1))
	size.add_point(Vector2(1, 0.1))
	fire.scale_amount_curve = size
	var hot := Gradient.new()
	hot.offsets = PackedFloat32Array([0, 0.14, 0.38, 0.66, 0.86, 1])
	hot.colors = PackedColorArray([Color("fff6cc"), Color("ffcc3c"), Color("ff7a14"), Color("d82c08"), Color("5c1408"), Color("1c1210")])
	fire.color_ramp = hot
	return fire

func _physics_process(delta: float) -> void:
	if not grates or arena.level != get_parent():
		return
	var me: Vector3 = arena.player.position - global_position
	think -= delta
	if think <= 0:
		think = 0.4
		look_around(me)
	for i in grates.size():
		if i in going:
			burn(i, delta, me)
		elif grates[i].distance_to(me) < NEAR:
			due[i] -= delta
			if due[i] <= 0:
				going[i] = 0.0
				arena.play("hiss", global_position + grates[i])
	bite -= delta

# Moves the steam to the nearest grates.
func look_around(me: Vector3) -> void:
	var order := range(grates.size())
	order.sort_custom(func(a: int, b: int) -> bool: return grates[a].distance_squared_to(me) < grates[b].distance_squared_to(me))
	var wanted: Array = order.slice(0, STEAMING).map(func(i: int) -> Vector3: return grates[i]).filter(func(g: Vector3) -> bool: return g.distance_to(me) < NEAR)
	for k in STEAMING:
		if steam[k].emitting and steam[k].position in wanted:
			wanted.erase(steam[k].position) # stays in place
			continue
		steam[k].emitting = false
		shimmer[k].hide()
	for k in STEAMING:
		if not steam[k].emitting and wanted:
			steam[k].position = wanted.pop_back()
			steam[k].restart()
			shimmer[k].position = steam[k].position
			shimmer[k].show()

func burn(i: int, delta: float, me: Vector3) -> void:
	var before: float = going[i]
	going[i] += delta
	var t: float = going[i]
	if i not in fires:
		fires[i] = light_up(grates[i])
	var parts: Dictionary = fires[i]
	var heating := clampf(t / WARNING, 0, 1)
	parts.plate.scale = Vector3(1, 1 + heating, 1)
	parts.plate.visible = t > WARNING or int(t * lerpf(7, 22, heating)) % 2 == 0 # flickers faster and faster
	if t < WARNING:
		parts.lamp.light_energy = heating * heating * 2.5
		return
	if before < WARNING:
		parts.hiss.emitting = false
		parts.fire.emitting = true
		parts.fire.restart()
		parts.sparks.emitting = true
		parts.sparks.restart()
		arena.play("steam", global_position + grates[i])
		arena.play("flame", global_position + grates[i])
		arena.player.shake = maxf(arena.player.shake, 0.7 * clampf(1.2 - grates[i].distance_to(me) / 9, 0, 1))
	if t < WARNING + BURNS:
		parts.lamp.light_energy = 6 + sin(t * 47) * 1.6 + sin(t * 31) * 1.2
		if bite <= 0:
			bite = 0.25
			scorch(grates[i], me)
		return
	parts.fire.emitting = false
	parts.sparks.emitting = false
	parts.lamp.light_energy = move_toward(parts.lamp.light_energy, 0, delta * 14)
	parts.plate.visible = false
	if t > WARNING + BURNS + 1.2:
		for part: Node in parts.values():
			part.queue_free()
		fires.erase(i)
		going.erase(i)
		due[i] = randf_range(EVERY[0], EVERY[1])

# Fire doesn't care who you are.
func scorch(at: Vector3, me: Vector3) -> void:
	if in_fire(at, me):
		arena.player.hurt(BITE, global_position + at)
	arena.rest.scorched(global_position + at, WIDE)
	for e in arena.near(global_position + at, 1.6):
		if e.rising <= 0 and in_fire(at, e.position - global_position) and (not arena.coop or arena.coop.mine(e)): # every player's machine has separate fires
			if e.clutch: # held into the fire by the throat: a torch
				e.clutch.smarts()
				arena.player.smith.light(e, 9.0, 1)
			else:
				e.hurt(int(30 * e.toughness(arena.wave)))
	for e in arena.near(global_position + at, 1.6, "bodies"):
		for b: RigidBody3D in e.parts:
			b.apply_central_impulse(Vector3(randfn(0, 0.6), 2.2, randfn(0, 0.6)) * b.mass)

static func in_fire(at: Vector3, who: Vector3) -> bool:
	return absf(who.x - at.x) < WIDE and absf(who.z - at.z) < WIDE and who.y - at.y < TALL and who.y > at.y - 0.5

# What a grate about to go off needs.
func light_up(at: Vector3) -> Dictionary:
	var parts := {plate = Arena.mesh_box(Vector3(1.24, 0.03, 1.24), Arena.glow(Color("ffb050"), 2.4), at + Vector3.UP * 0.035), lamp = OmniLight3D.new(), hiss = puff(), fire = flames(), sparks = CPUParticles3D.new()}
	parts.lamp.light_color = Color("ff7a2a")
	parts.lamp.light_energy = 0
	parts.lamp.omni_range = 8
	parts.lamp.position = at + Vector3.UP * 1.2
	var hiss: CPUParticles3D = parts.hiss
	hiss.position = at
	hiss.amount = 26
	hiss.lifetime = 0.7
	hiss.initial_velocity_min = 2.5
	hiss.initial_velocity_max = 4.5
	hiss.scale_amount_max = 0.7
	parts.fire.position = at + Vector3.UP * 0.1
	var sparks: CPUParticles3D = parts.sparks
	sparks.position = parts.fire.position
	sparks.mesh = Arena.box_mesh(Vector3.ONE * 0.05)
	sparks.material_override = Arena.glow(Color("ffc060"))
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # or four lamps draw all shadows anew in every frame, also while no spark flies (#58)
	sparks.amount = 30
	sparks.lifetime = 1.1
	sparks.direction = Vector3.UP
	sparks.spread = 26
	sparks.initial_velocity_min = 5
	sparks.initial_velocity_max = 9
	sparks.emitting = false
	for part: Node in parts.values():
		add_child(part)
	hiss.emitting = true
	return parts
