extends RefCounted
# Blood and soot on whatever isn't the floor (pools.gd has the blood on the floor), drops in the air until the drops land, wounds that pump, and
# what a body leaves where the body hits. arena.spray throws blood, and arena.splat makes a mark on the floor or here.

const Arena := preload("res://game/arena.gd")
const Bits := preload("res://game/bits.gd")

const SPLATS := 500 # most blood stains from fighting; the oldest go first
const STAINS := 10 # that land in one physics step
# Marks are made of blocks like the blocks of the walls. Blood (of whatever colour) is a wet blot, thick and dark in the middle, with
# fingers and drops around the blot. Soot (with a see-through colour) is thick in the middle and crumbles away.
const MARKS := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
#include "res://game/around.gdshaderinc"
varying flat float wet;
varying vec3 at;
varying vec2 inside;
varying flat vec3 middle;
varying flat vec3 long;
varying flat vec3 wide;
float rnd(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	inside = VERTEX.xz;
	middle = MODEL_MATRIX[3].xyz;
	long = MODEL_MATRIX[0].xyz;
	wide = MODEL_MATRIX[2].xyz;
	wet = step(0.9, COLOR.a);
}
void fragment() {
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
		vec3 tilt = vec3(rnd(block + 3.0), rnd(block + 5.0), rnd(block + 9.0)) - 0.5; // or a big one mirrors a lamp as one white square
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
var drops: Array[Array] = [] # drops still in the air: [from, how far the drops go, power, the step in which the drops land]
var landed := 0 # how many of the drops have landed already

func _init(from: Arena) -> void:
	arena = from
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = PlaneMesh.new()
	m.mesh.size = Vector2.ONE
	m.instance_count = SPLATS
	m.visible_instance_count = 0
	splats.multimesh = m
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = MARKS
	splats.material_override = look
	splats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	splats.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)

# A stain on whatever isn't the floor.
func sticks(at: Vector3, normal: Vector3, size: float, color: Color, thin: float) -> void:
	var flat := Basis(Quaternion(Vector3.UP, normal)) if normal.y > -0.99 else Basis(Vector3.RIGHT, PI)
	flat = flat * Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3(size, 1, size * thin))
	if size > 0.5:
		var share := fit(Transform3D(flat, at))
		if not share:
			return
		flat = flat.scaled_local(Vector3(share, 1, share))
	var i := splat_count % SPLATS
	# Slightly different heights, or overlapping marks flicker.
	splats.multimesh.set_instance_transform(i, Transform3D(flat, at + normal * randf_range(0.012, 0.03)))
	splats.multimesh.set_instance_color(i, color.darkened(randf() * 0.5))
	splat_count += 1
	splats.multimesh.visible_instance_count = mini(splat_count, SPLATS)
	if arena.lean.far > arena.lean.LOOSE and normal.y > 0.9 and size > 0.1 and color.r > 0.2: # blood runs down a floor that leans
		arena.lean.runs(at, size, color)

# How much of a mark's size fits without sticking out into the air past an edge. 0: there's nothing under the mark.
func fit(mark: Transform3D) -> float:
	var up := mark.basis.y.normalized() * 0.15
	var share := 1.0
	while share > 0.1:
		var all_on := true
		for corner: Vector3 in [Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, -0.5), Vector3(-0.5, 0, -0.5)]:
			var at := mark * (corner * share)
			if arena.ray(at + up, at - up, Arena.WORLD).is_empty():
				all_on = false
				break
		if all_on:
			return share
		share *= 0.75
	return 0.0

# Takes the blood and soot off something that goes away.
func wipe(thing: AABB) -> void:
	for i in mini(splat_count, SPLATS):
		if thing.has_point(splats.multimesh.get_instance_transform(i) * Vector3(0, -0.04, 0)): # just under the stain
			splats.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))

# Drops the stains on the floor you left.
func clean_up() -> void:
	arena.brass.only(Arena.floor_y(arena.wave + 1) - 0.1, Arena.floor_y(arena.wave + 1) + 5.4)
	for i in mini(splat_count, SPLATS):
		if splats.multimesh.get_instance_transform(i).origin.y < Arena.floor_y(arena.wave + 1) - 0.1:
			splats.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))

# Where the blood of a few sprays lands. A body blown apart throws a hundred drops at once, so the drops take turns.
func stain() -> void:
	var most := mini(landed + STAINS, drops.size())
	while landed < most and drops[landed][3] <= Engine.get_physics_frames():
		var s := drops[landed]
		landed += 1
		var hit := arena.ray(s[0], s[0] + s[1], Arena.WORLD | Arena.ROOF)
		if hit:
			arena.splat(hit.position, hit.normal, randf_range(0.12, 0.3) * (0.8 + s[2] * 0.4))
			blood_lands(hit.position, hit.normal, s[2])
		else:
			drip(s[0] + s[1], 0.16 + s[2] * 0.08, s[2])
	if landed > 200 or landed == drops.size(): # a crowd that bursts leaves thousands, too many to move up in every step
		drops = drops.slice(landed)
		landed = 0

# A spray can land on ten spots at once. One wet slap follows the first
# nearby floor hit. Leave small drips, walls and gaps quiet.
func blood_lands(at: Vector3, normal: Vector3, power: float) -> void:
	if power < 0.7 or normal.y < 0.55 or arena.over or arena.player.camera.global_position.distance_squared_to(at) > 196:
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
	arena.player.shake = maxf(arena.player.shake, clampf(1.5 - at.distance_to(arena.player.position) / 14, 0, 1.1))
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
