extends Node
# An experiment (issue 39, the last point): light that is traced through the blocks. A 3D picture of 24 x 5 x 24 metres around the player says which blocks of
# 12.5 cm are there and in what colour. The boxes of the floor go in when something has changed, every body goes in fresh each frame, and paint.gd follows
# the light from block to block: to one lamp, so that every rib throws a hard shadow, and out of a puddle, so that the player sees what stands behind.
# The engine's own ray tracing does not work on a Mac yet (Godot 4.8, rendering_device_driver_metal.cpp), so all of this is done with plain shaders.

const Arena := preload("res://game/arena.gd")
const Gore := preload("res://game/gore.gd")
const SIZE := Vector3i(192, 40, 192) # blocks
const EACH := 0.125 # metres
const COARSE := 4 # blocks to one side of a big block, which says whether anything is in there
const STEP := 2.0 # metres the picture moves on at a time
const FILL := """
#version 450
layout(local_size_x = 1) in;
layout(std430, set = 0, binding = 0) readonly buffer Boxes { float b[]; };
layout(rgba8, set = 0, binding = 1) uniform writeonly image3D fine;
layout(r8, set = 0, binding = 2) uniform writeonly image3D rough;
layout(push_constant) uniform P { vec4 from; vec4 lift; }; // the corner of the picture, and how high the boxes' floor lies
void main() {
	uint i = gl_GlobalInvocationID.x * 16u;
	vec3 o = vec3(b[i + 3u], b[i + 7u], b[i + 11u]) + lift.xyz - from.xyz;
	vec3 x = vec3(b[i], b[i + 4u], b[i + 8u]), y = vec3(b[i + 1u], b[i + 5u], b[i + 9u]), z = vec3(b[i + 2u], b[i + 6u], b[i + 10u]);
	vec3 half_ = (abs(x) + abs(y) + abs(z)) * 0.5;
	vec3 per = vec3(dot(x, x), dot(y, y), dot(z, z));
	if (min(per.x, min(per.y, per.z)) < 0.0000001) return;
	ivec3 lo = max(ivec3(floor((o - half_) * 8.0)), ivec3(0)), hi = min(ivec3(floor((o + half_) * 8.0)), ivec3(191, 39, 191));
	ivec3 n = hi - lo + 1;
	if (any(lessThanEqual(n, ivec3(0))) || n.x * n.y * n.z > 90000) return; // the floor's own slabs throw no shadow on anything that can be seen
	vec4 color = vec4(b[i + 12u], b[i + 13u], b[i + 14u], 1.0);
	vec3 slack = 0.0625 / sqrt(per); // half a block, or thin things would fall between the blocks
	for (int a = lo.x; a <= hi.x; a++) for (int c = lo.y; c <= hi.y; c++) for (int d = lo.z; d <= hi.z; d++) {
		vec3 w = (vec3(a, c, d) + 0.5) * 0.125 - o;
		vec3 l = abs(vec3(dot(w, x), dot(w, y), dot(w, z)) / per);
		if (all(lessThan(l, max(vec3(0.5), slack)))) {
			imageStore(fine, ivec3(a, c, d), color);
			imageStore(rough, ivec3(a, c, d) >> 2, vec4(1.0));
		}
	}
}
"""

var arena: Node3D
var chip: RenderingDevice
var parts := {}
var corner := Vector3.INF
var due := 0.0
var on := false
var lamp: OmniLight3D # the one lamp whose light is traced
var tones := {} # what colour a body part is, on the whole

func _init(from: Node3D) -> void:
	arena = from
	name = "traced"
	process_priority = 90

func turn_on(which: OmniLight3D) -> void:
	chip = RenderingServer.get_rendering_device()
	if not chip:
		return
	if not parts:
		RenderingServer.call_on_render_thread(sets_up)
		RenderingServer.force_sync()
		for name_: String in ["all", "rough"]:
			var tex := Texture3DRD.new()
			tex.texture_rd_rid = parts[name_]
			parts[name_ + "_tex"] = tex
		RenderingServer.global_shader_parameter_set("blocks_there", parts.all_tex)
		RenderingServer.global_shader_parameter_set("blocks_rough", parts.rough_tex)
	on = true
	lamp = which
	lamp.shadow_enabled = false # the traced shadows take the place of the engine's
	corner = Vector3.INF

func sets_up() -> void:
	var source := RDShaderSource.new()
	source.source_compute = FILL
	var made := chip.shader_compile_spirv_from_source(source)
	if made.compile_error_compute:
		push_error("SHADER ERROR: " + made.compile_error_compute)
		return
	parts.shader = chip.shader_create_from_spirv(made)
	parts.line = chip.compute_pipeline_create(parts.shader)
	for name_: String in ["stone", "all", "stone_rough", "rough"]:
		var f := RDTextureFormat.new()
		f.texture_type = RenderingDevice.TEXTURE_TYPE_3D
		var big := SIZE if name_ in ["stone", "all"] else SIZE / COARSE
		f.width = big.x
		f.height = big.y
		f.depth = big.z
		f.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM if name_ in ["stone", "all"] else RenderingDevice.DATA_FORMAT_R8_UNORM
		f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
		parts[name_] = chip.texture_create(f, RDTextureView.new())

func fills(boxes: PackedByteArray, many: int, fine: RID, rough: RID, from: Vector3, lift: Vector3) -> void:
	if not many:
		return
	var buffer := chip.storage_buffer_create(boxes.size(), boxes)
	var all: Array[RDUniform] = []
	for r: Array in [[RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, buffer], [RenderingDevice.UNIFORM_TYPE_IMAGE, fine], [RenderingDevice.UNIFORM_TYPE_IMAGE, rough]]:
		var one := RDUniform.new()
		one.uniform_type = r[0]
		one.binding = all.size()
		one.add_id(r[1])
		all.append(one)
	var with := chip.uniform_set_create(all, parts.shader, 0)
	var list := chip.compute_list_begin()
	chip.compute_list_bind_compute_pipeline(list, parts.line)
	chip.compute_list_bind_uniform_set(list, with, 0)
	chip.compute_list_set_push_constant(list, PackedFloat32Array([from.x, from.y, from.z, 0, lift.x, lift.y, lift.z, 0]).to_byte_array(), 32)
	chip.compute_list_dispatch(list, many, 1, 1)
	chip.compute_list_end()
	chip.free_rid(buffer) # and the set with the buffer

func works(stone: PackedByteArray, stones: int, bodies: PackedByteArray, many: int, from: Vector3, lift: Vector3) -> void:
	if not parts.has("line"):
		return
	if stones:
		chip.texture_clear(parts.stone, Color(0, 0, 0, 0), 0, 1, 0, 1)
		chip.texture_clear(parts.stone_rough, Color(0, 0, 0, 0), 0, 1, 0, 1)
		fills(stone, stones, parts.stone, parts.stone_rough, from, lift)
	chip.texture_copy(parts.stone, parts.all, Vector3.ZERO, Vector3.ZERO, Vector3(SIZE), 0, 0, 0, 0)
	chip.texture_copy(parts.stone_rough, parts.rough, Vector3.ZERO, Vector3.ZERO, Vector3(SIZE / COARSE), 0, 0, 0, 0)
	fills(bodies, many, parts.all, parts.rough, from, Vector3.ZERO)

func _process(delta: float) -> void:
	if not on:
		return
	due -= delta
	var me: Vector3 = arena.player.position
	var want := Vector3(snappedf(me.x, STEP) - SIZE.x * EACH / 2, arena.floor_y(maxi(arena.wave, 1)), snappedf(me.z, STEP) - SIZE.z * EACH / 2)
	var stone := PackedFloat32Array()
	if want != corner or due <= 0:
		corner = want
		due = 1.0
		for m: Node in arena.level.find_children("*", "MultiMeshInstance3D", true, false):
			if m.multimesh and m.multimesh.use_colors and m.multimesh.mesh == Arena.box_mesh(Vector3.ONE) and not m.multimesh.use_custom_data and m.visible:
				stone.append_array(m.multimesh.buffer)
	var bodies := PackedFloat32Array()
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies") + arena.get_tree().get_nodes_in_group("bodies"):
		if e.position.distance_to(me) > 14 or not "pieces" in e:
			continue
		for p: Dictionary in e.pieces:
			if p.has("gone") or not p.has("size"):
				continue
			var at: Transform3D = p.mesh.global_transform.scaled_local(p.size * 0.92)
			var key: Variant = p.get("what", 0)
			if key not in tones:
				var sum := Vector3.ZERO
				var n := 0
				for i in range(0, p.paint.size(), 3):
					if p.solid[i]:
						sum += Vector3(p.paint[i].r, p.paint[i].g, p.paint[i].b)
						n += 1
				sum /= maxi(n, 1)
				tones[key] = Color(sum.x, sum.y, sum.z)
			bodies.append_array(row(at, tones[key]))
		for eye: MeshInstance3D in e.eyes if "eyes" in e else []:
			if is_instance_valid(eye) and eye.is_visible_in_tree():
				bodies.append_array(row(eye.global_transform.scaled_local(Vector3.ONE * 0.1), Color(1, 0.98, 0.4)))
	RenderingServer.call_on_render_thread(works.bind(stone.to_byte_array(), stone.size() / 16, bodies.to_byte_array(), bodies.size() / 16, corner, arena.level.global_position))
	RenderingServer.global_shader_parameter_set("traced_at", Vector4(corner.x, corner.y, corner.z, 1.0))
	if is_instance_valid(lamp):
		var l := lamp.global_position
		RenderingServer.global_shader_parameter_set("traced_lamp", Vector4(l.x, l.y, l.z, lamp.omni_range))

static func row(t: Transform3D, c: Color) -> PackedFloat32Array:
	return PackedFloat32Array([t.basis.x.x, t.basis.y.x, t.basis.z.x, t.origin.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y, t.basis.x.z, t.basis.y.z, t.basis.z.z, t.origin.z, c.r, c.g, c.b, 1])
