extends Node3D
# What the worm looks like: rings of blocks, each ring drawn as copies of one of four shapes, a round mouth with three wheels of teeth, and arms of the eaten along the body.
# `place` puts everything where the worm is on the way (`Way`): one transform for each ring and each arm, so the whole worm costs next to nothing.
# The shapes are made on another thread as soon as a floor has a worm (`prepare`), like the parts of the bosses.

const Arena := preload("res://game/arena.gd")
const Giants := preload("res://game/giants.gd")
const Tint := preload("res://game/tint.gd")
const STEP := 0.5 # metres from one ring to the next
const RINGS := 50
const LONG := RINGS * STEP + 1.0 # metres
const WIDE := 1.55 # metres from the middle of the worm to the skin
const TAIL := 14 # rings that get thinner and thinner
const ORDER := [0, 1, 2, 3, 0, 2, 1, 3] # which shape comes after which. 0 is soft all around
# Plates of concrete and bone in the skin of each shape: [where around the worm, and how far to both sides, in radians]
const PLATES := [[], [[0.4, 0.3], [1.9, 0.42], [3.9, 0.36]], [[1.2, 0.46], [2.9, 0.28], [4.9, 0.4]], [[0.1, 0.28], [1.6, 0.3], [3.4, 0.42], [5.0, 0.24]]]
const ARMS := 26
const TEETH := [[1.62, 0.98, 17, -0.42], [1.32, 0.68, 13, 0.02], [1.02, 0.34, 10, 0.46]] # wheels of teeth: metres to the gum, metres to the tips, how many teeth, and how deep in the mouth

# The way of the worm, worked out from a few points: the same way on every machine.
class Way:
	const EACH := 0.25 # metres from one place to the next
	var spots: Array[Transform3D] = [] # -z is ahead
	var long := 0.0

	func _init(points: PackedVector3Array) -> void:
		var fine := PackedVector3Array()
		for i in points.size() - 1:
			var many := maxi(ceili(points[i].distance_to(points[i + 1]) / 0.12), 2)
			for k in many:
				fine.append(points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], float(k) / many))
		fine.append(points[-1])
		var at := fine[0]
		var up := Vector3.BACK
		var left := 0.0
		for i in range(1, fine.size()):
			var step := fine[i] - fine[i - 1]
			var far := step.length()
			while far > 0.0 and left <= far:
				at = fine[i - 1] + step * (left / far)
				var ahead := step / far
				up = (up - ahead * up.dot(ahead)).normalized() # carried along, so the worm never rolls over
				spots.append(Transform3D(Basis(ahead.cross(up), up, -ahead), at))
				left += EACH
			left -= far
		long = (spots.size() - 1) * EACH

	func at(s: float) -> Transform3D:
		var k := clampf(s / EACH, 0.0, spots.size() - 1.001)
		return spots[int(k)].interpolate_with(spots[int(k) + 1], k - int(k))

	# How far along the way the worm first is above that height, coming from below, or the last time, going down.
	func reaches(y: float, last := false) -> float:
		var k := spots.rfind_custom(func(t: Transform3D) -> bool: return t.origin.y > y) if last else spots.find_custom(func(t: Transform3D) -> bool: return t.origin.y > y)
		return maxi(k, 0) * EACH

var rings: Array[MultiMeshInstance3D] = []
var arms: Array[MultiMeshInstance3D] = []
var wheels: Array[MeshInstance3D] = []
var head := Node3D.new()
var skin: Arena.Paint
var parts: Array[Transform3D] = [] # of each ring, as last drawn
var splits := 99 # from this ring on the worm is another half: dead (worm.gd)
var flash := 0.0

static func prepare() -> void:
	Giants.ahead = true
	for n in PLATES.size():
		ring(n)
	for k in TEETH.size():
		wheel(k)
	lips()
	lump()
	Giants.ahead = false

static func ready() -> bool:
	return range(PLATES.size()).all(func(n: int) -> bool: return ring_name(n) in Giants.made) and "worm lump" in Giants.made

static func ring_name(n: int) -> String:
	return "worm ring %d" % n

# How the skin is coloured there: grey and pink skin over raw flesh, with blood in the folds.
static func hide_of(a: float, z: float, deep: float, salt: float, rng: RandomNumberGenerator) -> Color:
	var l := sin(a * 3.0 + salt) * sin(a * 5.0 + z * 2.0 + salt * 1.7) + 0.4 * sin(a * 11.0 + salt * 3.1)
	if deep > 0.07:
		return Color("4a0d12") if rng.randf() < 0.6 else Color("6a161b")
	if absf(sin(a * 7.0 + salt + z * 1.2)) < 0.12:
		return Color("4e1c2c") # veins
	return Color("8f3f44") if l > 0.35 else Color("9c5450").lerp(Color("7a2c33"), rng.randf() * 0.7) if l > -0.35 else Color("8d7268")

static func ring(n: int) -> Mesh:
	return Giants.sculpt(ring_name(n), Vector3(3.96, 3.96, 0.74), Vector3i(36, 36, 6), func(p: Vector3, _c: Vector3i, rng: RandomNumberGenerator) -> Variant:
		var r := Vector2(p.x, p.y).length() * 1.98
		if r < 1.0 or r > 1.98:
			return null
		var a := atan2(p.y, p.x)
		var fold := 1 - p.z * p.z # thick in the middle, and a fold to the next ring
		var out := WIDE - 0.16 + 0.17 * fold + 0.05 * sin(a * 9 + n * 2.0) + (0.0 if n else -0.09)
		for plate: Array in PLATES[n]:
			var off := absf(angle_difference(a, plate[0]))
			if off < plate[1] + rng.randf_range(-0.05, 0.02) and r > out - 0.08 and absf(p.z) < 0.9:
				if r > out + 0.17 + 0.07 * sin(plate[0] * 9 + p.z * 2):
					return null
				if n == 3 and int(plate[0] * 10) % 2: # ribs of something big
					return Color("cdbf9c", Tint.BONE) if absf(p.z - 0.2) < 0.3 or absf(p.z + 0.55) < 0.2 else null if r > out + 0.05 else Color("3c0a0a")
				if absf(sin(off * 9.0 + p.z * 3.0 + plate[0] * 7.0)) < 0.13: # cracks, with rust in the cracks
					return Color("150f0c") if r < out + 0.12 else null
				if rng.randf() < 0.07:
					return Color("4a2a18")
				var stone := [Color("33342f"), Color("382a24"), Color("2a2d30")][int(plate[0] * 10 + n) % 3] as Color # concrete, brick, slate
				return stone * rng.randf_range(0.7, 1.05) if off < plate[1] - 0.09 or r < out + 0.1 else null
		if r > out or r < out - 0.34:
			return null
		return hide_of(a, p.z, out - r, n * 1.9, rng), {stuff = 0}).mesh

# A wheel of teeth: a ring of gum, and teeth that point to the middle, broken here and there.
static func wheel(k: int) -> Mesh:
	var out: float = TEETH[k][0]
	var tip: float = TEETH[k][1]
	var many: int = TEETH[k][2]
	return Giants.sculpt("worm teeth %d" % k, Vector3(out * 2, out * 2, 0.46), Vector3i(40, 40, 5), func(p: Vector3, c: Vector3i, rng: RandomNumberGenerator) -> Variant:
		var r := Vector2(p.x, p.y).length() * out
		if r > out or r < tip:
			return null
		if r > out - 0.2:
			return Color("6d1a1f") if rng.randf() < 0.7 else Color("8d2a2e")
		var u := (r - tip) / (out - 0.2 - tip) # 0 at the tip, 1 at the gum
		var a := fposmod(atan2(p.y, p.x) / TAU * many, 1.0) - 0.5
		var which := int(fposmod(atan2(p.y, p.x) / TAU * many, many))
		if which % 5 == 2 and u < 0.45 or absf(a) * TAU / many * r > 0.03 + 0.17 * u or c.z > 1 + int(u * 3.4):
			return null
		return Color("b8a87c", Tint.BONE) if u < 0.62 else Color("6e5530") if rng.randf() < 0.7 else Color("571110"), {stuff = 0}).mesh

# The lips: a thick rim that rolls outwards, wrinkled and raw. The front is -z.
static func lips() -> Mesh:
	return Giants.sculpt("worm lips", Vector3(4.3, 4.3, 1.36), Vector3i(40, 40, 12), func(p: Vector3, _c: Vector3i, rng: RandomNumberGenerator) -> Variant:
		var r := Vector2(p.x, p.y).length() * 2.15
		var a := atan2(p.y, p.x)
		var front := (1 - p.z) / 2 # 1 at the very front
		var middle := 1.5 + 0.22 * sin(front * PI * 0.9)
		var thick := (0.2 + 0.2 * sin(clampf(front, 0.02, 0.98) * PI)) * (1 + 0.2 * sin(a * 13))
		if absf(r - middle) > thick:
			return null
		if front > 0.72 and r < middle:
			return Color("b4353a") if rng.randf() < 0.5 else Color("8a1f26")
		return Color("5a1218") if absf(sin(a * 13)) < 0.22 else hide_of(a, p.z, 0.0, 4.0, rng), {stuff = 0}).mesh

# A piece of the worm, for when the worm bursts.
static func lump() -> Mesh:
	return Giants.sculpt("worm lump", Vector3(1.0, 0.7, 0.8), Vector3i(10, 7, 8), func(p: Vector3, _c: Vector3i, rng: RandomNumberGenerator) -> Variant:
		if p.length() > 1.05 + 0.25 * sin(p.x * 5 + p.y * 7 + p.z * 4):
			return null
		return hide_of(p.x * 3, p.z, 0.0, 2.0, rng) if p.y > 0.35 else Color("5e1016") if rng.randf() < 0.7 else Color("8c2228"), {stuff = 0}).mesh

func _init() -> void:
	physics_interpolation_mode = Arena.GLIDES
	skin = Arena.flesh.duplicate()
	skin.emission = Color("ff3018")
	skin.emission_energy_multiplier = 0.0
	skin.set_shader_parameter("wet", 1.0)
	for n in PLATES.size():
		rings.append(copies(ring(n), RINGS / 2))
	for look in 2:
		arms.append(copies(Giants.limb_mesh(false, look), ARMS / 2))
	add_child(head)
	var rim := MeshInstance3D.new()
	rim.mesh = lips()
	rim.material_override = skin
	head.add_child(rim)
	for k in TEETH.size():
		var m := MeshInstance3D.new()
		m.mesh = wheel(k)
		m.material_override = skin
		m.position.z = TEETH[k][3]
		wheels.append(m)
		head.add_child(m)
	head.add_child(Arena.mesh_box(Vector3(2.4, 2.4, 0.05), Arena.matte(Color("0c0304")), Vector3(0, 0, 0.95)))
	head.add_child(Arena.mesh_box(Vector3(0.8, 0.8, 0.05), Arena.glow(Color("d8300c"), 1.5), Vector3(0, 0, 0.85))) # the throat glows, and the teeth stand black before the glow
	head.add_child(Arena.mesh_box(Vector3(0.5, 1.2, 0.05), Arena.glow(Color("d8300c"), 1.5), Vector3(0, 0, 0.84)))
	head.add_child(Arena.mesh_box(Vector3(1.2, 0.5, 0.05), Arena.glow(Color("d8300c"), 1.5), Vector3(0, 0, 0.84)))
	var light := OmniLight3D.new() # on whatever is about to be eaten, and on the lips
	light.light_color = Color("ff6436")
	light.light_energy = 1.5
	light.omni_range = 11.0
	light.light_specular = 0.6
	light.position.z = -2.1
	light.add_to_group("bare")
	head.add_child(light)
	Arena.show_in_the_dark(self) # the player sees the worm on the darkest floor
	parts.resize(RINGS)

# Drawn once while the game loads (warmup.gd).
static func sample() -> MultiMeshInstance3D:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = Giants.limb_mesh(false, 0)
	all.instance_count = 1
	all.set_instance_transform(0, Transform3D())
	return Arena.drawn(all, Arena.flesh)

func copies(mesh: Mesh, many: int) -> MultiMeshInstance3D:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = mesh
	all.instance_count = many
	all.set_instance_transform(0, Transform3D()) # or the game waits for the graphics chip, and copies that nobody sees count for the box (notes/glide.md)
	all.visible_instance_count = 0
	var one := Arena.drawn(all, skin)
	add_child(one)
	return one

# s: how far along the way the mouth is. t: a clock. wild: how much the worm thrashes, 0 to 1. off: for each half of a dead worm, how far the half has been thrown.
func place(way: Way, s: float, t: float, wild := 0.0, off: Array = [Vector3.ZERO, Vector3.ZERO]) -> void:
	var used := [0, 0, 0, 0]
	var bent := [0, 0]
	var jumps: bool = parts[0].origin.distance_to(way.at(s - 0.75).origin) > 2 # a new pass
	for i in RINGS:
		var back := 0.75 + i * STEP
		var here := way.at(s - back)
		var thin := smoothstep(0, TAIL, RINGS - i)
		var thick := (0.3 + 0.7 * thin) * (1 + 0.055 * sin(i * 0.85 + t * 7.0)) # a squeeze runs down the body
		if wild > 0:
			here.origin += here.basis * Vector3(sin(i * 0.31 + t * 11.0) * 0.9, absf(sin(i * 0.23 + t * 8.0)) * 0.7, 0) * wild
		here.origin += off[int(i >= splits)]
		parts[i] = here
		var n: int = ORDER[i % ORDER.size()]
		if used[n] < rings[n].multimesh.instance_count:
			rings[n].multimesh.set_instance_transform(used[n], here.scaled_local(Vector3(thick, thick, 1.0)))
			used[n] += 1
		if i % 2 and i / 2 < ARMS: # an arm that waves
			var k := i / 2 & 1
			var around := i * 2.4
			var turn := here.basis * Basis(Vector3.BACK, around) * Basis(Vector3.RIGHT, 0.75 + 0.35 * sin(t * 5.0 + i)) * Basis(Vector3.BACK, PI + 0.3 * sin(t * 4.1 + i * 2.0))
			var root := here * (Vector3(-sin(around), cos(around), 0) * (WIDE - 0.05) * thick)
			arms[k].multimesh.set_instance_transform(bent[k], Transform3D(turn.scaled_local(Vector3.ONE * 1.25), root - turn * Vector3(0, 0.45, 0)))
			bent[k] += 1
	for n in 4:
		rings[n].multimesh.visible_instance_count = used[n]
	for k in 2:
		arms[k].multimesh.visible_instance_count = bent[k]
	var front := way.at(s)
	front.origin += off[0]
	head.transform = front.scaled_local(Vector3.ONE * (1 + 0.05 * sin(t * 9.0)))
	if jumps:
		reset_physics_interpolation()
		for all: MultiMeshInstance3D in rings + arms:
			all.multimesh.reset_instances_physics_interpolation()
	for k in wheels.size():
		wheels[k].rotation.z = t * [5.5, -7.5, 10.0][k]
	if flash > 0:
		flash = maxf(flash - 0.08, 0)
		skin.emission_energy_multiplier = flash * 0.5

# Whether a place on the skin is soft: not on a plate. The nearest ring says which plates there are.
func is_soft(at: Vector3) -> bool:
	var best := 0
	for i in RINGS:
		if parts[i].origin.distance_squared_to(at) < parts[best].origin.distance_squared_to(at):
			best = i
	var here := parts[best].affine_inverse() * at
	var a := atan2(here.y, here.x)
	return PLATES[ORDER[best % ORDER.size()]].all(func(plate: Array) -> bool: return absf(angle_difference(a, plate[0])) > plate[1])
