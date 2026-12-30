extends SubViewport
# What puddles, fresh blood, steel and wet flesh reflect. Two pictures: what the player sees at the same moment (zombies, lamps, muzzle flashes), copied from the last
# frame, and everything beyond the edge of the view (the towers, the steel overhead, the walls), taken from where the player is, in all six directions.
# Only what really shines looks into the two pictures (seen.gdshaderinc). The engine's own reflections and probes do the same for every dot of the screen, also for dry
# stone, and took a fifth of the graphics chip's time.

const Arena := preload("res://game/arena.gd")
const Glare := preload("res://game/glare.gd")
const EVERY := 3.0 # seconds between two pictures of all around, because lamps go out and towers burn,
const WALKED := 4.0 # or metres, because walls and walkways are near. Each picture costs six frames a little time
const LOW := 0.35 # metres over the floor
const SIDE := 256 # dots
# Which way the camera looks for each side, and what's up there. The same order as in seen.gdshaderinc.
const WAYS := [[Vector3.RIGHT, Vector3.UP], [Vector3.LEFT, Vector3.UP], [Vector3.BACK, Vector3.UP], [Vector3.FORWARD, Vector3.UP], [Vector3.UP, Vector3.BACK], [Vector3.DOWN, Vector3.BACK]]

# Copies what the engine has drawn, before the display comes on top.
class Seen extends CompositorEffect:
	const WIDE := Vector2i(960, 600) # always the same, or every material hears of a new picture
	const COPY := """#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D drawn;
layout(set = 0, binding = 1) uniform DEPTH depth;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D onto;
layout(push_constant, std430) uniform Job { vec2 lens; ivec2 size; ivec2 from; ivec2 none; } job;
void main() { // the light, and in the fourth number how many metres away
	ivec2 at = ivec2(gl_GlobalInvocationID.xy);
	vec2 on = (vec2(at) + 0.5) / vec2(job.size);
	float d = texelFetch(depth, ivec2(on * vec2(textureSize(depth OF))), 0).r;
	imageStore(onto, job.from + at, vec4(min(textureLod(drawn, on, 0.0).rgb, vec3(60.0)), job.lens.y / (d + job.lens.x)));
}
"""
	var side := -1 # which way the small camera looks in this frame
	var shown := [Texture2DRD.new(), Texture2DRD.new()] # what the player sees, and all around
	var pictures: Array[RID] = []
	var chip: RenderingDevice
	var smooth_: RID
	var ways := {} # smooth edges or not: [the program, how to run the program]

	func _init() -> void:
		effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
		access_resolved_color = true

	func set_up() -> void:
		chip = RenderingServer.get_rendering_device()
		for size: Vector2i in [WIDE, Vector2i(3, 2) * SIDE]:
			var form := RDTextureFormat.new()
			form.width = size.x
			form.height = size.y
			form.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
			form.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
			var picture := chip.texture_create(form, RDTextureView.new())
			chip.texture_clear(picture, Color.BLACK, 0, 1, 0, 1)
			shown[pictures.size()].texture_rd_rid = picture
			RenderingServer.global_shader_parameter_set(["seen", "beyond"][pictures.size()], shown[pictures.size()])
			pictures.append(picture)
		var state := RDSamplerState.new()
		state.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
		state.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
		smooth_ = chip.sampler_create(state)

	func way(many: bool) -> Array:
		if many not in ways:
			var code := RDShaderSource.new()
			code.source_compute = COPY.replace("DEPTH", "sampler2DMS" if many else "sampler2D").replace(" OF", "" if many else ", 0")
			var program := chip.shader_create_from_spirv(chip.shader_compile_spirv_from_source(code))
			ways[many] = [program, chip.compute_pipeline_create(program)]
		return ways[many]

	func _render_callback(_when: int, data: RenderData) -> void:
		var drawn: RenderSceneBuffersRD = data.get_render_scene_buffers()
		if not drawn:
			return
		var around := drawn.get_internal_size() == Vector2i.ONE * SIDE
		if around and side < 0:
			return
		if not chip:
			set_up()
		var many := drawn.get_msaa_3d() != RenderingServer.VIEWPORT_MSAA_DISABLED
		var by := way(many)
		var parts: Array[RDUniform] = []
		for what: Array in [[RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, smooth_, drawn.get_color_texture()], [RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, smooth_, drawn.get_depth_texture(many)], [RenderingDevice.UNIFORM_TYPE_IMAGE, pictures[int(around)]]]:
			var one := RDUniform.new()
			one.uniform_type = what[0]
			one.binding = parts.size()
			for id: RID in what.slice(1):
				one.add_id(id)
			parts.append(one)
		var view := data.get_render_scene_data()
		var lens := view.get_cam_projection()
		var size := Vector2i.ONE * SIDE if around else WIDE
		var from := Vector2i(side % 3, side / 3) * SIDE if around else Vector2i.ZERO
		var work := chip.compute_list_begin()
		chip.compute_list_bind_compute_pipeline(work, by[1])
		chip.compute_list_bind_uniform_set(work, UniformSetCacheRD.get_cache(by[0], 0, parts), 0)
		chip.compute_list_set_push_constant(work, PackedFloat32Array([lens.z.z, lens.w.z]).to_byte_array() + PackedInt32Array([size.x, size.y, from.x, from.y, 0, 0]).to_byte_array(), 32)
		chip.compute_list_dispatch(work, size.x / 8, size.y / 8, 1)
		chip.compute_list_end()
		if not around:
			RenderingServer.global_shader_parameter_set("seen_from", lens * Projection(view.get_cam_transform().affine_inverse()))

static var seen := Seen.new() # one for every game, or each new game would leave the pictures on the chip
var arena: Node3D
var eye := Camera3D.new()
var sees := Compositor.new() # also takes the photographs (album.gd)
var left := 0.0
var to_take := 0 # sides
var taken_at := Vector3.INF

func _init(from: Node3D) -> void:
	arena = from
	size = Vector2i.ONE * SIDE
	msaa_3d = Viewport.MSAA_2X # like the view, or the engine makes every shader twice
	positional_shadow_atlas_size = 0 # nobody sees the shadows of lamps in a puddle
	render_target_update_mode = UPDATE_DISABLED
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF # a viewport glides unless told otherwise, and the camera would look between two sides (notes/glide.md)
	eye.fov = 90
	eye.cull_mask = 1 # no enemy and nothing in the player's hands, or both would stand still in every puddle
	add_child(eye)
	works([])

# What happens to every finished picture: the reflections take a copy, a photograph too, and the limit for flashes comes last (glare.gd).
func works(more: Array) -> void:
	var all: Array[CompositorEffect] = [seen]
	all.append_array(more)
	all.append(Glare.calm)
	sees.compositor_effects = all

# Without the picture of what the player sees, whatever shines only reflects the light all around, and the shader has less to do.
func shows(on: bool) -> void:
	seen.enabled = on
	if not on:
		RenderingServer.global_shader_parameter_set("seen_from", Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO)) # every look into the picture ends at once

func _enter_tree() -> void:
	RenderingServer.scenario_set_compositor(find_world_3d().scenario, sees.get_rid()) # whichever camera the player sees with: a player who falls to death sees with the camera of the grave

func _process(_delta: float) -> void: # one side in each frame
	var light: Color = arena.air.ambient_light_color.srgb_to_linear() * arena.air.ambient_light_energy
	RenderingServer.global_shader_parameter_set("air_light", Vector4(light.r, light.g, light.b, 0)) # what the engine would add to everything
	seen.side = -1
	if not to_take:
		return
	to_take -= 1
	seen.side = to_take
	eye.basis = Basis.looking_at(WAYS[to_take][0], WAYS[to_take][1])
	render_target_update_mode = UPDATE_ONCE

func step(delta: float) -> void:
	left -= delta
	var at: Vector3 = arena.player.position
	at.y = arena.floor_y(maxi(arena.wave, 1) + int(arena.goes_up(Arena.FLOOR_H - 0.5))) + LOW
	if to_take or (left > 0 and at.distance_to(taken_at) < WALKED) or arena.city.is_below():
		return
	left = EVERY
	taken_at = at
	eye.position = at
	to_take = WAYS.size()
