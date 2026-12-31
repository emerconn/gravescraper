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
const BITES := 0.25 # seconds from one time to the next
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

const JETS := { # box: half the size of the place where the jet comes out. speed: the slowest and the fastest. least, most: how wide, high and deep a splinter of fire is, or half as wide as a puff of steam is at first. tumbles: degrees a second
	puff = {amount = 18, secs = 2.9, box = Vector3(0.42, 0.04, 0.42), speed = Vector2(0.4, 0.85), least = Vector3.ONE * 0.17, most = Vector3.ONE * 0.28, steam = 0.42, drift = Vector3(0.1, 0.16, 0.05)}, # what a grate breathes out all the time
	hiss = {amount = 22, secs = 0.8, box = Vector3(0.42, 0.04, 0.42), speed = Vector2(2.4, 4.4), least = Vector3.ONE * 0.15, most = Vector3.ONE * 0.26, steam = 0.55}, # before the fire
	wall = {amount = 30, secs = 1.1, box = Vector3(0.9, 0.1, 0.1), speed = Vector2(2.8, 5.2), least = Vector3.ONE * 0.2, most = Vector3.ONE * 0.36, steam = 0.7}, # out of a joint of the floor (haunt.gd)
	flames = {amount = 150, secs = 0.7, box = Vector3(0.45, 0.04, 0.45), speed = Vector2(2.6, 7.5), tumbles = 420, least = Vector3(0.05, 0.18, 0.04), most = Vector3(0.21, 0.62, 0.17)}}
# The graphics chip moves every jet (GPUParticles3D). The fire is splinters and slabs that tumble round all three axes, white hot at the bottom, then yellow, orange and red, and
# goes block by block as soot.
const BLOCK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, shadows_disabled;
varying vec3 cube;
varying flat float u; // how far through the block's life
varying flat float dice;
varying float side; // no two sides are alike, or the blocks melt into one
void vertex() {
	cube = VERTEX;
	u = INSTANCE_CUSTOM.y;
	dice = fract(float(INSTANCE_ID) * 0.618 + 0.1);
	side = dot(normalize(MODEL_NORMAL_MATRIX * NORMAL), vec3(0.4, 0.6, 0.0));
	float far = length(MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD); // right before the player's eyes only small splinters fly, or one block would hide everything
	VERTEX *= mix(0.4, 1.0, smoothstep(0.5, 1.6, far)) * smoothstep(0.15, 0.4, far);
	VERTEX *= smoothstep(-0.5, 0.25, u) * mix(1.0, 0.45, smoothstep(0.25, 0.9, u)) * smoothstep(1.0, 0.9, u);
}
void fragment() {
	float grain = fract(sin(dot(floor((cube + 0.5) * vec3(1.999, 3.999, 1.999)), vec3(12.9898, 78.233, 37.719)) + floor(dice * 97.0)) * 43758.5453);
	float heat = 1.05 - u * (0.9 + 0.5 * dice) + 0.13 * side, coal = 1.0 - smoothstep(0.05, 0.6, heat);
	if (grain < coal * 0.95 - 0.45) { discard; } // half of the soot stays to the end, or nobody sees anything black
	vec3 fire = mix(vec3(0.66, 0.17, 0.012), vec3(1.0, 0.4, 0.025), smoothstep(0.3, 0.55, heat));
	fire = mix(mix(fire, vec3(1.0, 0.72, 0.24), smoothstep(0.6, 0.85, heat)), vec3(1.0, 0.9, 0.62), smoothstep(0.85, 1.05, heat));
	fire *= smoothstep(0.08, 0.42, heat) * mix(1.0, 1.7, smoothstep(0.8, 1.05, heat));
	ALBEDO = to_light(fire * (1.0 - coal * 0.6 * fract(grain * 7.0)) + vec3(0.02, 0.017, 0.015));
}
"""
# Steam is soft, no blocks (the user, 2026-12-30: "weird translucent white boxes ... doesn't look natural or immersive"). Each puff wells up, curls, gets wide and frays until nothing is left,
# and shines only in the light of lamps and of the hot grate, or the steam looks like light.
const VAPOUR := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode skip_vertex_transform, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, vertex_lighting, diffuse_lambert_wrap; // lit at the corners only: each puff covers much of the screen
uniform sampler2D swirls : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
varying flat float u; // how far through the life of the puff
varying flat float dice;
varying float much;
void vertex() {
	u = INSTANCE_CUSTOM.y;
	dice = fract(float(INSTANCE_ID) * 0.618 + 0.1);
	vec3 at = MODEL_MATRIX[3].xyz;
	at.xz += vec2(sin(u * 4.6 + dice * 40.0), cos(u * 3.9 + dice * 29.0)) * 0.16 * u;
	vec3 seen = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	float far = length(seen), wide = length(MODEL_MATRIX[0].xyz) * (0.6 + 2.4 * sqrt(u)), turn = dice * 6.283 + (dice - 0.5) * 2.6 * u;
	much = smoothstep(0.0, 0.14, u) * pow(1.0 - u, 1.3) * smoothstep(0.35, 1.5, far);
	wide *= step(0.001, much); // nothing is drawn right before the player's eyes
	seen.xy += mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * wide;
	VERTEX = seen;
	NORMAL = vec3(0.0, 0.0, 1.0);
	ROUGHNESS = 1.0; // light goes nearly all the way round
}
void fragment() {
	vec2 from = UV * 2.0 - 1.0, at = from * 0.17 + vec2(dice * 7.3, dice * 3.1);
	float big = texture(swirls, at + vec2(0.0, u * 0.13)).r;
	float fine = texture(swirls, at * 2.6 + (big - 0.5) * 0.3 - vec2(dice, u * 0.21)).r;
	float thick = smoothstep(1.0, 0.1, length(from) + (big - 0.5) * 0.7) * smoothstep(0.24 + 0.3 * u, 0.8, big * 0.55 + fine * 0.45);
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	ALBEDO = vec3(1.3, 1.42, 1.5);
	ROUGHNESS = 1.0;
	EMISSION = to_light(vec3(1.0, 0.55, 0.28)) * 0.22 * exp(-u * 6.0); // lit by the hot grate from below
	ALPHA = clamp(COLOR.a * much * thick * 2.0, 0.0, 1.0) * smoothstep(0.0, 0.3, VERTEX.z - behind.z / behind.w); // no hard line where the steam meets a wall
}
"""

static var heat_look: ShaderMaterial
static var looks := {} # whether steam: the material
static var moves := {} # kind of jet: how the blocks fly

var arena: Node3D
var grates: Array[Vector3] = [] # on this floor, in metres
var due: Array[float] = [] # seconds until each does something next
var going := {} # grate: seconds since the grate began to hiss
var fires := {} # grate: everything the player sees of the fire
var steam: Array[GPUParticles3D] = []
var shimmer: Array[MeshInstance3D] = []
var think := 0.0

func add(at: Vector3) -> void:
	grates.append(at)
	due.append(randf_range(4, EVERY[1]))

func _ready() -> void:
	for i in STEAMING:
		var s := jet("puff")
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
		heat_look = Arena.shaded(HEAT)
		heat_look.render_priority = -1 # the shimmer draws what's behind the shimmer again, which would wipe out steam drawn before
	return heat_look

static func look(steams: bool) -> ShaderMaterial:
	if steams not in looks:
		looks[steams] = Arena.shaded(VAPOUR, {swirls = swirls()}) if steams else Arena.shaded(BLOCK)
	return looks[steams]

# Clouds in grey that go on without a seam.
static func swirls() -> ImageTexture:
	var clouds := FastNoiseLite.new()
	clouds.frequency = 0.03
	clouds.fractal_octaves = 4
	var picture := clouds.get_seamless_image(128, 128)
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)

# A jet that shoots up. All jets of one kind share one material, because a new material costs the main thread 4 ms.
static func jet(kind: String) -> GPUParticles3D:
	var k: Dictionary = JETS[kind]
	if kind not in moves:
		var how := ParticleProcessMaterial.new()
		how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		how.emission_box_extents = k.box
		how.direction = Vector3.UP
		how.spread = 10
		how.gravity = k.get("drift", Vector3.ZERO)
		how.color = Color(1, 1, 1, k.get("steam", 1.0))
		how.initial_velocity_min = k.speed.x
		how.initial_velocity_max = k.speed.y
		if k.has("tumbles"):
			how.use_rotation_3d = true
			how.rotation_3d_min = Vector3.ONE * -180
			how.rotation_3d_max = Vector3.ONE * 180
			how.use_rotation_velocity_3d = true
			how.rotation_velocity_3d_min = Vector3.ONE * -k.tumbles
			how.rotation_velocity_3d_max = Vector3.ONE * k.tumbles
		how.use_scale_3d = true
		how.scale_3d_min = k.least
		how.scale_3d_max = k.most
		moves[kind] = how
	var all := GPUParticles3D.new()
	all.process_material = moves[kind]
	if k.has("steam"):
		all.draw_pass_1 = QuadMesh.new()
		all.draw_pass_1.size = Vector2.ONE * 2
	else:
		all.draw_pass_1 = Arena.box_mesh(Vector3.ONE)
	all.material_override = look(k.has("steam"))
	all.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # or four lamps draw all shadows anew in every frame, also while no block flies (#58)
	all.emitting = false
	all.amount = k.amount
	all.lifetime = k.secs
	all.fixed_fps = 0
	all.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 9, 8))
	return all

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
		arena.play("steam", global_position + grates[i])
		arena.play("flame", global_position + grates[i])
		arena.player.rattle(0.7 * clampf(1.2 - grates[i].distance_to(me) / 9, 0, 1))
	if t < WARNING + BURNS:
		parts.lamp.light_energy = 6 + sin(t * 47) * 1.6 + sin(t * 31) * 1.2
		if int(t * 7) != int(before * 7):
			arena.only_here(sparks.bind(global_position + grates[i]))
		if before < WARNING or int((t - WARNING) / BITES) != int((before - WARNING) / BITES): # each fire by the fire's clock, or only one of two fires hurts
			scorch(grates[i], me)
		return
	parts.fire.emitting = false
	parts.lamp.light_energy = move_toward(parts.lamp.light_energy, 0, delta * 14)
	parts.plate.visible = false
	if t > WARNING + BURNS + 1.2:
		for part: Node in parts.values():
			part.queue_free()
		fires.erase(i)
		going.erase(i)
		due[i] = randf_range(EVERY[0], EVERY[1])

# With all other bursts (bits.gd), because each jet is a separate job for the graphics chip.
func sparks(at: Vector3) -> void:
	var some = arena.burst(at + Vector3(randf_range(-0.4, 0.4), 0.1, randf_range(-0.4, 0.4)), Color("ffc060"), 6, 0.034)
	some.direction = Vector3.UP
	some.spread = 26
	some.slowest = 5
	some.fastest = 9
	some.life = 1.1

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
	var parts := {plate = Arena.mesh_box(Vector3(1.24, 0.03, 1.24), Arena.glow(Color("ffb050"), 2.4), at + Vector3.UP * 0.035), lamp = OmniLight3D.new(), hiss = jet("hiss"), fire = jet("flames")}
	parts.lamp.light_color = Color("ff7a2a")
	parts.lamp.light_energy = 0
	parts.lamp.omni_range = 8
	parts.lamp.position = at + Vector3.UP * 1.2
	for blocks: GPUParticles3D in [parts.hiss, parts.fire]:
		blocks.position = at + Vector3.UP * 0.1
		blocks.visibility_aabb = AABB(Vector3.ONE * -100, Vector3.ONE * 200) # the chip only moves blocks in sight, and a fire behind the player would begin once the player turns round
	for part: Node in parts.values():
		add_child(part)
	parts.hiss.emitting = true
	return parts
