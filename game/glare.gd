extends CompositorEffect
# For the player who can't stand flashing lights (FLASHES: SOFT on the page COMFORT). Whatever flashes, from muzzle fire to the climber's lightning, goes through
# this limit on the finished picture: no place of the screen gets brighter faster than RISES, so more than three flashes a second can't happen, and nobody has to think
# of this script when making a new light. Getting darker is never held up. Without the setting the script is asleep and costs nothing.
# How: the picture is cut into places (PLACES). Each place knows how bright the player has seen the place lately (`low`), also while the player turns (`back`). When the
# place wants to be much brighter, the brightest dots are cut off (`most`) until the place is only as bright as allowed.

const PLACES := Vector2i(80, 45)
const SLACK := 0.04 # of white: so much brighter at once is no flash (a flash starts at 0.1),
const RISES := 0.18 # and more than that comes slowly, in shares of white a second
const CUT := 2.0 # metres in one frame: the player sees with another camera now, and everything is new
const HEAD := """#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(push_constant, std430) uniform Job { mat4 back; ivec2 size; float delta; float fresh; } job;
float seen(float l) { return l / (l + 0.8); } // from light to how bright a screen shows the light, roughly as the film does (AgX)
float light(vec3 c) { return max(dot(c, vec3(0.2126, 0.7152, 0.0722)), 0.0); }
"""
const LOOK := HEAD + """
layout(set = 0, binding = 0) uniform sampler2D drawn;
layout(set = 0, binding = 1) uniform sampler2D was;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D now;
void main() {
	ivec2 at = ivec2(gl_GlobalInvocationID.xy), grid = imageSize(now);
	if (any(greaterThanEqual(at, grid))) return;
	float dots[64], mean = 0.0;
	for (int i = 0; i < 64; i++) {
		float l = seen(light(min(textureLod(drawn, (vec2(at) + (vec2(i % 8, i / 8) + 0.5) / 8.0) / vec2(grid), 0.0).rgb, vec3(500.0))));
		dots[i] = l >= 0.0 ? l : 0.0; // and no number that is none
		mean += dots[i] / 64.0;
	}
	vec4 before = job.back * vec4((vec2(at) + 0.5) / vec2(grid) * 2.0 - 1.0, 0.01, 1.0); // where the player saw this place in the last frame
	vec2 from = (before.xy / before.w * 0.5 + 0.5) * vec2(grid);
	float low = mean, most = 1.0;
	if (job.fresh < 0.5 && before.w > 0.0 && all(greaterThanEqual(from, vec2(0.0))) && all(lessThan(from, vec2(grid)))) {
		low = 0.0;
		vec2 corner = floor(from - 0.5), part = from - 0.5 - corner;
		for (int k = 0; k < 4; k++) { // the brightest of what the place was made of, or lamps would go dim while the player turns
			ivec2 step_ = ivec2(k & 1, k >> 1);
			vec2 share = mix(1.0 - part, part, vec2(step_));
			if (share.x * share.y > 0.06)
				low = max(low, texelFetch(was, clamp(ivec2(corner) + step_, ivec2(0), grid - 1), 0).r);
		}
		float may = low + SLACK;
		if (mean > may) {
			float least = 0.0;
			for (int k = 0; k < 10; k++) {
				float half_ = (least + most) / 2.0, sum = 0.0;
				for (int i = 0; i < 64; i++) sum += min(dots[i], half_) / 64.0;
				if (sum > may) most = half_; else least = half_;
			}
		}
		low = min(min(mean, may), low + RISES * job.delta);
	}
	imageStore(now, at, vec4(low, most, 0.0, 0.0));
}
"""
const DIM := HEAD + """
layout(rgba16f, set = 0, binding = 0) uniform restrict image2D drawn;
layout(set = 0, binding = 1) uniform sampler2D now;
void main() {
	ivec2 at = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(at, job.size))) return;
	vec4 c = imageLoad(drawn, at);
	float l = light(c.rgb), most = textureLod(now, (vec2(at) + 0.5) / vec2(job.size), 0.0).g;
	if (seen(l) > most) imageStore(drawn, at, vec4(c.rgb * (0.8 * most / (1.0 - most)) / l, c.a));
}
"""

static var calm := new() # one for every game, or each new game would leave pictures on the chip
var chip: RenderingDevice
var smooth_: RID
var programs: Array[RID] = []
var runs: Array[RID] = []
var places: Array[RID] = [] # two pictures that take turns: what is, and what was
var turn := 0
var was_lens := Projection.IDENTITY
var was_at := Transform3D.IDENTITY
var was_when := 0

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color = true
	enabled = false

func set_up() -> void:
	chip = RenderingServer.get_rendering_device()
	for text: String in [LOOK, DIM]:
		var code := RDShaderSource.new()
		code.source_compute = text.replace("SLACK", str(SLACK)).replace("RISES", str(RISES))
		programs.append(chip.shader_create_from_spirv(chip.shader_compile_spirv_from_source(code)))
		runs.append(chip.compute_pipeline_create(programs[-1]))
	for i in 2:
		var form := RDTextureFormat.new()
		form.width = PLACES.x
		form.height = PLACES.y
		form.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
		form.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
		places.append(chip.texture_create(form, RDTextureView.new()))
	var state := RDSamplerState.new()
	state.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	state.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	smooth_ = chip.sampler_create(state)

static func turned(at: Transform3D) -> Projection:
	return Projection(Transform3D(at.basis.orthonormalized(), Vector3.ZERO))

func _render_callback(_when: int, data: RenderData) -> void:
	var drawn: RenderSceneBuffersRD = data.get_render_scene_buffers()
	if not drawn or drawn.get_internal_size().x <= 256: # the small camera of the reflections
		return
	if not chip:
		set_up()
	var view := data.get_render_scene_data()
	var lens := view.get_cam_projection()
	var at := view.get_cam_transform()
	var when := Time.get_ticks_usec()
	var delta := (when - was_when) / 1e6
	var fresh := delta > 0.3 or at.origin.distance_to(was_at.origin) > CUT
	var back := was_lens * turned(was_at).inverse() * turned(at) * lens.inverse()
	was_lens = lens
	was_at = at
	was_when = when
	turn = 1 - turn
	var size := drawn.get_internal_size()
	var words := PackedFloat32Array()
	for x in 4:
		for y in 4:
			words.append(back[x][y])
	var job := words.to_byte_array() + PackedInt32Array([size.x, size.y]).to_byte_array() + PackedFloat32Array([minf(delta, 0.1), float(fresh)]).to_byte_array()
	runs_on(0, job, [drawn.get_color_texture(), places[1 - turn], places[turn]], PLACES, 2)
	runs_on(1, job, [drawn.get_color_texture(), places[turn]], size, 0)

# One program over a picture. image: which of the pictures the program writes to.
func runs_on(which: int, job: PackedByteArray, pictures: Array, size: Vector2i, image: int) -> void:
	var parts: Array[RDUniform] = []
	for i in pictures.size():
		var one := RDUniform.new()
		one.binding = i
		one.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE if i == image else RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		if i != image:
			one.add_id(smooth_)
		one.add_id(pictures[i])
		parts.append(one)
	var work := chip.compute_list_begin()
	chip.compute_list_bind_compute_pipeline(work, runs[which])
	chip.compute_list_bind_uniform_set(work, UniformSetCacheRD.get_cache(programs[which], 0, parts), 0)
	chip.compute_list_set_push_constant(work, job, job.size())
	chip.compute_list_dispatch(work, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
	chip.compute_list_end()
