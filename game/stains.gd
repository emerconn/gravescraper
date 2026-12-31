extends RefCounted
# Blood and soot on whatever isn't the floor (pools.gd has the blood on the floor), drops in the air until the drops land, wounds that pump, and
# what a body leaves where the body hits. arena.spray throws blood, and arena.splat makes a mark on the floor or here.

const Arena := preload("res://game/arena.gd")
const Bits := preload("res://game/bits.gd")

const SPLATS := 500 # most blood stains from fighting; the oldest go first
const UNDER := Vector3(0, -0.04, 0) # just under a stain
const STAINS := 10 # that land in one physics step
# Marks are made of blocks like the blocks of the walls. Blood (of whatever colour) is a wet blot, thick and dark in the middle, with
# fingers and drops around the blot. Soot (with a see-through colour) is thick in the middle and crumbles away.
const MARKS := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
#include "res://game/rift.gdshaderinc"
#include "res://game/around.gdshaderinc"
varying flat float wet;
varying vec3 at;
varying vec2 inside;
varying flat vec3 middle;
varying flat vec3 long;
varying flat vec3 wide;
varying flat vec4 on_cell; // the middle of the wall or the crate under the mark, 1 if there is one, and 1 if the mark lies on top
varying flat vec3 into; // the wall
uniform sampler2D gone : filter_nearest; // what is gone from walls and crates (holes.gd)
uniform sampler2D slots : filter_nearest;
uniform float ground = -1e6; // how high the player's floor lies
#include "res://game/dice.gdshaderinc"
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	inside = VERTEX.xz;
	middle = MODEL_MATRIX[3].xyz;
	long = MODEL_MATRIX[0].xyz;
	wide = MODEL_MATRIX[2].xyz;
	wet = step(0.9, COLOR.a);
	on_cell = INSTANCE_CUSTOM;
	into = -normalize(MODEL_MATRIX[1].xyz) * 0.05;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * riven(middle);
}
bool is_bare(vec3 w) { // nothing stands there any more. What is gone takes the mark along, block by block
	if (on_cell.z < 0.5 || w.y < ground - 0.1 || w.y > ground + 4.6) { return false; } // on the next floor there are other holes (`strips`)
	vec2 off = w.xz - on_cell.xy, out_ = abs(into.xz) * 20.0;
	off = mix(off, clamp(off, vec2(-0.99), vec2(0.99)), max(step(vec2(0.7), out_), vec2(on_cell.w))); // some of a wall's boxes stand out of the wall
	off += on_cell.xy;
	int s = int(texelFetch(slots, ivec2(floor(off * 0.5)) & ivec2(63), 0).r * 255.0 + 0.5);
	ivec3 c = ivec3(floor(vec3(off.x, w.y - ground, off.y) * 4.0));
	return s == 0 || s > 1 && texelFetch(gone, ivec2(((s - 2) & 15) * 64 + (c.x & 7) + 8 * (c.z & 7), ((s - 2) >> 4) * 16 + clamp(c.y, 0, 15)), 0).r > 0.5;
}
void fragment() {
	if (is_bare(at + into)) discard;
	float far = clamp(length(fwidth(at)) / 0.07 - 0.4, 0.0, 1.0); // blocks smaller than a pixel would flicker
	if (wet < 0.5) {
		vec3 block = floor(at / 0.07);
		float out_there = distance((block + 0.5) * 0.07, middle) / (length(long) * 0.5) * (0.8 + 0.5 * rnd(floor(block / 3.0)));
		float grain = rnd(block);
		if (mix(grain, 0.5, far) < smoothstep(0.1, 1.0, out_there)) discard;
		ALBEDO = COLOR.rgb * (0.5 + 1.3 * mix(rnd(block + 7.0), 0.5, far));
		ROUGHNESS = 1.0;
	} else {
		vec3 block = floor(at / 0.03125), off = (block + 0.5) * 0.03125 - middle; // the blocks of the wall under the stain (paint.gd)
		float l = dot(long, long), w = dot(wide, wide);
		vec2 p = vec2(l > 0.02 ? dot(off, long) / l : inside.x, w > 0.02 ? dot(off, wide) / w : inside.y) * 2.0; // what's narrower than a block has none
		float turn = floor(atan(p.y, p.x) * 2.2 + middle.x * 9.0), finger = rnd(vec3(turn, floor(middle.xz * 50.0))), grain = mix(rnd(block), 0.5, far);
		float edge = 0.42 + 0.58 * finger, reach = length(p) + (grain - 0.5) * 0.35;
		if (reach > edge) discard;
		float deep = smoothstep(0.0, 0.7, (edge - reach) * min(sqrt(l), 1.2) * 1.6);
		ALBEDO = COLOR.rgb * mix(1.5, 0.42, deep) * (0.8 + 0.4 * grain);
		vec3 tilt = vec3(rnd(block + 3.0), rnd(block + 5.0), rnd(block + 9.0)) - 0.5; // or a big one reflects a lamp as one white square
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt, 0.0)).xyz * 0.25 * (1.0 - far));
		ROUGHNESS = 1.0;
	}
	IRRADIANCE = from_all_sides((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, mat3(INV_VIEW_MATRIX) * NORMAL);
	ALBEDO = to_light(ALBEDO);
}
""" + Bits.WET

var arena: Arena
var splats := MultiMeshInstance3D.new() # all splats at once, because each separate splat costs time
var splat_count := 0
var marks: Array[Transform3D] = [] # where each splat is, because the graphics chip doesn't tell,
var bloody := PackedByteArray() # whether that is blood,
var cells: Array[Vector2i] = [] # and on which wall or crate the splat is, if on any
var drops: Array[Array] = [] # drops still in the air: [from, how far the drops go, power, the step in which the drops land, and the colour if the drops aren't blood]
var landed := 0 # how many of the drops have landed already
var ground := 0.0 # how high the floor lies whose holes the shader knows

func _init(from: Arena) -> void:
	arena = from
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = PlaneMesh.new()
	m.mesh.size = Vector2.ONE
	m.instance_count = SPLATS
	marks.resize(SPLATS)
	bloody.resize(SPLATS)
	cells.resize(SPLATS)
	m.visible_instance_count = 0
	splats.multimesh = m
	var look := Arena.shaded(MARKS)
	splats.material_override = look
	splats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	splats.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)

# The holes in the walls of the player's floor.
func looks(blocks: Texture2D, plan: Texture2D, high: float) -> void:
	splats.material_override.set_shader_parameter("gone", blocks)
	splats.material_override.set_shader_parameter("slots", plan)
	splats.material_override.set_shader_parameter("ground", high)
	ground = high

# A stain on whatever isn't the floor, and never in the air: on what the player sees there, or nowhere.
func sticks(at: Vector3, normal: Vector3, size: float, color: Color, thin: float) -> void:
	var cell := Vector2i.MAX
	if size > 0.05: # what is smaller runs down a floor that leans, and needs the next place
		var on: Dictionary = arena.clings.shown(at + normal * 0.3, at - normal * 0.9)
		if not on or on.has("collider") and on.collider.has_meta("bell"): # a bell swings, and a mark would stay behind in the air
			return
		at = on.position
		normal = on.normal
		cell = on.get("cell", cell)
	var flat := Basis(Quaternion(Vector3.UP, normal)) if normal.y > -0.99 else Basis(Vector3.RIGHT, PI)
	flat = flat * Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3(size, 1, size * thin))
	if size > 0.5:
		var share := fit(Transform3D(flat, at))
		if not share:
			return
		flat = flat.scaled_local(Vector3(share, 1, share))
	var i := splat_count % SPLATS
	marks[i] = Transform3D(flat, at + normal * randf_range(0.012, 0.03)) # slightly different heights, or overlapping marks flicker
	bloody[i] = int(color.r > 0.18 and color.a > 0.9)
	cells[i] = cell
	splats.multimesh.set_instance_transform(i, marks[i])
	splats.multimesh.set_instance_custom_data(i, on_cell(cell, normal))
	splats.multimesh.set_instance_color(i, color.darkened(randf() * 0.5))
	splat_count += 1
	splats.multimesh.visible_instance_count = mini(splat_count, SPLATS)
	if arena.lean.far > arena.lean.LOOSE and normal.y > 0.9 and size > 0.1 and color.r > 0.2: # blood runs down a floor that leans
		arena.lean.runs(at, size, color)

# What the shader has to know about the wall or the crate under a mark.
func on_cell(cell: Vector2i, normal: Vector3) -> Color:
	var middle: Vector3 = arena.cell_center(cell.x, cell.y) if cell != Vector2i.MAX else Vector3.ZERO
	return Color(middle.x, middle.z, float(cell != Vector2i.MAX), float(absf(normal.y) > 0.7))

# How much of a mark's size fits without sticking out into the air past an edge. 0: there's nothing under the mark.
func fit(mark: Transform3D) -> float:
	var up := mark.basis.y.normalized() * 0.15
	var share := 1.0
	while share > 0.1:
		var all_on := true
		for corner: Vector3 in [Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, -0.5), Vector3(-0.5, 0, -0.5)]:
			var at := mark * (corner * share)
			if arena.clings.shown(at + up, at - up).is_empty():
				all_on = false
				break
		if all_on:
			return share
		share *= 0.75
	return 0.0

# Takes the blood and soot off something that goes away. Returns where the blood was.
func wipe(thing: AABB) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in mini(splat_count, SPLATS):
		if thing.has_point(marks[i] * UNDER) or cells[i] != Vector2i.MAX and is_here(marks[i].origin) and thing.has_point(arena.cell_center(cells[i].x, cells[i].y) + Vector3.UP * (arena.level.global_position.y + 0.6)):
			if bloody[i]:
				out.append(marks[i])
			marks[i] = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
			splats.multimesh.set_instance_transform(i, marks[i])
	var old: MultiMeshInstance3D = arena.level.get_node_or_null("stains") if is_instance_valid(arena.level) else null # from the time before (memory.gd)
	for i in old.multimesh.instance_count if old else 0:
		if thing.has_point(old.global_transform * old.multimesh.get_instance_transform(i) * UNDER):
			old.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	return out

# On this floor, and not on the next one, where another wall stands in the same cell.
func is_here(at: Vector3) -> bool:
	return absf(at.y - arena.level.global_position.y - 2.2) < 2.8

# A wall of the next floor has lost blocks, while the player is on the stairs. The shader doesn't know the holes up there yet, so blood goes with the block under the middle of the blood.
func strips(cell: Vector2i) -> void:
	if arena.level.global_position.y < ground + 1:
		return
	for i in mini(splat_count, SPLATS):
		if cells[i] == cell and is_here(marks[i].origin) and arena.holes.is_gone(cell, marks[i] * UNDER):
			marks[i] = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
			splats.multimesh.set_instance_transform(i, marks[i])

# The wall, the crate or the ceiling under the blood breaks, and the blood goes along: blocks of blood fly with the pieces, and some of the blood ends at the foot.
func sheds(thing: AABB, way: Vector3) -> void:
	var all := wipe(thing)
	all.shuffle()
	for t: Transform3D in all.slice(0, 12):
		var out := t.basis.y.normalized()
		var size := t.basis.x.length()
		arena.clots.pour(t.origin, out * 1.4 + way * 2.2 + Vector3.UP * 0.4, int(clampf(size * 34, 6, 60)), 0.9, 0.05)
		if size > 0.3:
			drip(t.origin + out * randf_range(0.2, 0.7), size * 0.7)

# Drops the stains of the floors that the player left, below or above.
func clean_up(low: float, high := INF) -> void:
	for i in mini(splat_count, SPLATS):
		var at := splats.multimesh.get_instance_transform(i).origin.y # not `marks`: blood that runs down a floor that leans moves (lean.gd)
		if at < low or at > high:
			splats.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			marks[i] = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)

# Where the blood of a few sprays lands. A body blown apart throws a hundred drops at once, so the drops take turns.
func stain() -> void:
	var most := mini(landed + STAINS, drops.size())
	while landed < most and drops[landed][3] <= Engine.get_physics_frames():
		var s := drops[landed]
		landed += 1
		var hit := arena.ray(s[0], s[0] + s[1], Arena.WORLD | Arena.ROOF)
		if s.size() > 4: # oil (`oils` in rig.gd)
			if hit:
				arena.splat(hit.position, hit.normal, randf_range(0.3, 0.7) * (0.8 + s[2] * 0.4), s[4])
		elif hit:
			arena.splat(hit.position, hit.normal, randf_range(0.12, 0.3) * (0.8 + s[2] * 0.4))
			blood_lands(hit.position, hit.normal, s[2])
		else:
			drip(s[0] + s[1], 0.16 + s[2] * 0.08, s[2])
	if landed > 200 or landed == drops.size(): # a crowd that bursts leaves thousands, too many to move up in every step
		drops = drops.slice(landed)
		landed = 0

# A spray can land on ten spots at once. One wet slap follows the first
# nearby floor hit. Smaller drops patter at the same sampled contacts.
func blood_lands(at: Vector3, normal: Vector3, power: float) -> void:
	if arena.over or arena.player.camera.global_position.distance_squared_to(at) > 196:
		return
	arena.sounds.clots(at, normal.y, power)
	if power < 0.7 or normal.y < 0.55:
		return
	if Time.get_ticks_msec() - arena.heard.get("blood_floor", -1000) >= 155:
		var weight := smoothstep(0.7, 2.6, power)
		arena.play("blood_floor", at, lerpf(1.2, 0.76, weight), lerpf(-6, 3, weight))

# Blood falling on whatever is below.
func drip(from: Vector3, size: float, power := 0.0) -> void:
	var hit := arena.ray(from + Vector3.UP * 0.2, from + Vector3.DOWN * 4, Arena.WORLD)
	if hit:
		arena.splat(hit.position, hit.normal, size * randf_range(0.6, 1.3))
		if power > 0:
			blood_lands(hit.position, hit.normal, power)

# Where a body hits a surface or another body at full speed: dust, bits of the floor, and a lot of blood. solid: whether the body hit more than another body.
func crater(at: Vector3, normal: Vector3, way: Vector3, solid: bool) -> void:
	var back := (way.bounce(normal) + normal).normalized()
	arena.spray(at + normal * 0.2, back, 3.0)
	arena.spray(at + normal * 0.2, normal, 2.0)
	arena.player.rattle(clampf(1.5 - at.distance_to(arena.player.position) / 14, 0, 1.1))
	if not solid:
		return
	var side := normal.cross(Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.UP).normalized()
	var big := clampf(at.distance_to(arena.player.camera.global_position) / 6, 0.3, 1.2) # at the player's feet the dust would hide everything
	for i in 9: # a ring of dust that runs out along the floor, and some dust straight up
		var dust := arena.burst(at + normal * 0.2, Color("5a5249").darkened(randf() * 0.4), 14 if i else 24, (0.28 if i else 0.4) * big)
		dust.life = 0.9
		dust.direction = side.rotated(normal, i * TAU / 8) + normal * 0.22 if i else normal
		dust.spread = 14 if i else 40
		dust.slowest = 5
		dust.fastest = 17 if i else 14
		dust.damping = 34 # the dust stops well before the player's face
		dust.gravity = 0.6
		dust.smallest = 0.3
		dust.shrinks = true
	var chips := arena.burst(at + normal * 0.1, Color("2a2723"), 40, 0.13)
	chips.life = 1.0
	chips.direction = back
	chips.spread = 60
	chips.slowest = 3
	chips.fastest = 10
	chips.smallest = 0.3
	for i in 11: # blood, and cracks that all go through the middle
		if i < 5:
			arena.mark(at + side.rotated(normal, randf() * TAU) * randf_range(0, 0.9), normal, randf_range(0.7, 1.5), Color("6e0606"), randf_range(0.5, 1))
		else:
			arena.mark(at + side.rotated(normal, randf() * TAU) * 0.2, normal, randf_range(1.6, 3.4), Color("0b0a09"), 0.035)

# Blood pumping out where a part came off.
func bleed(on: Node3D, at: Vector3, dir: Vector3, time: float) -> void:
	var life := on.create_tween().set_loops(int(time / 0.08))
	var i := [0] # in a list, so the function can change the number
	life.tween_callback(func() -> void:
		var from := on.global_transform * at
		if on.is_visible_in_tree():
			var way := (on.global_basis * dir).normalized()
			var b := drop_of(from)
			b.direction = way
			b.spread = 14
			b.slowest = 2.5
			b.fastest = 4.5
			b.smallest = 0.5
			if i[0] % 3 == 0:
				arena.gush.throw("spurt", from, way * lerpf(4.6, 1.6, i[0] * 0.08 / time) * randf_range(0.85, 1.1), 0.034, 0.1, 0.95)
		i[0] += 1
		if i[0] % 3 == 0:
			drip(from + Vector3(randfn(0, 0.35), 0, randfn(0, 0.35)), 0.3)).set_delay(0.08)

# On every machine the bodies bleed without being told.
func drop_of(from: Vector3) -> Bits.Burst:
	arena.apart = true
	var b := arena.burst(from, Arena.BLOOD, 3, 0.05)
	arena.apart = false
	return b
