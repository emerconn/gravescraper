extends Node3D
# The transport helicopter that brings the player to the roof (arrival.gd), and the soldier in the helicopter's open door: only what both look like and how
# the soldier's joints move. The nose points to -z and the soldier stands in the door on the right, +x.
# Nothing here is kept: with the helicopter all meshes go.

const Arena := preload("res://game/arena.gd")
const Belts := preload("res://game/belts.gd")
const Beam := preload("res://game/beam.gd")
const SILL := -1.0 # how high the floor of the cabin is
const HOOK := Vector3(0, -1.3, -0.1) # where the rope hangs, under the belly
const STANDS := Vector3(1.04, SILL, 0.05) # the soldier's boots, right on the edge
const POLE := Vector3(1.13, 0, -0.56) # which the soldier's left hand holds on to
const TALL := 1.03 # with more the helmet is in the roof of the cabin
const BLADE := 5.6
const LONG := 70.0 # metres, the shaft of light
const OPENS := 9.0 # degrees from the middle of the light to the edge

var rotor: Node3D
var tail: Node3D
var beam := SpotLight3D.new() # the searchlight under the nose
var cabin := OmniLight3D.new()
var work := OmniLight3D.new() # always on the side of the helicopter that the player sees, or the helicopter is only a white dot in front of the towers
var lamp: MeshInstance3D # of the searchlight
var ray: Beam # what everybody sees of the searchlight in the air
var glare := MeshInstance3D.new() # and of the lamp, when the lamp points at the player
var shines := 1.0 # 0-1: how bright the searchlight is
static var spot: ImageTexture # what the searchlight throws on a wall
var soldier := Node3D.new()
var chest := Node3D.new()
var head := Node3D.new()
var arms: Array[Array] = [] # right and left: shoulder, elbow, hand
var blinks: Array[MeshInstance3D] = []

func _init() -> void:
	add_child(hull())
	rotor = blades()
	rotor.position = Vector3(0, 2.45, -0.1)
	add_child(rotor)
	tail = back_blades()
	tail.position = Vector3(0.3, 2.1, 8.5)
	add_child(tail)
	for at: Array in [[Vector3(-1.36, 0.0, -1.7), "ff2a1c"], [Vector3(1.36, 0.0, -1.7), "30ff6a"], [Vector3(0, 2.95, 8.55), "fff2d8"], [Vector3(0, -1.36, 1.9), "ff2a1c"]]:
		var lit := Arena.mesh_box(Vector3.ONE * 0.24, Arena.glow(Color(at[1]), 9), at[0])
		blinks.append(lit)
		add_child(lit)
	lamp = Arena.mesh_box(Vector3(0.5, 0.36, 0.36), Arena.glow(Color("e8f4ff"), 9), Vector3(0, -1.24, -3.0))
	add_child(lamp)
	for light: Light3D in [beam, cabin, work]:
		light.add_to_group("bare") # arena.gd gives none of the three a shadow: the lights are there for less than a minute
	if not spot:
		spot = Beam.picture()
	beam.position = Vector3(0, -1.25, -3.2)
	beam.spot_range = LONG
	beam.spot_angle = OPENS
	beam.spot_angle_attenuation = 0.5
	beam.spot_attenuation = 0.4
	beam.light_color = Color("d8ecff")
	beam.light_volumetric_fog_energy = 1.0
	beam.light_projector = spot
	beam.shadow_enabled = true # the one light with a shadow here: everybody at the grave throws a long one
	beam.shadow_bias = 0.06
	add_child(beam)
	glare.mesh = QuadMesh.new()
	glare.material_override = glares()
	glare.position = Vector3(0, 0, -0.4)
	beam.add_child(glare)
	cabin.position = Vector3(0.2, 0.7, 0.0)
	cabin.omni_range = 5.5
	cabin.light_color = Color("ff9a50")
	cabin.light_energy = 3.2
	add_child(cabin)
	work.light_color = Color("d4e2ff") # cold, so the soldier stands out from the orange cabin
	add_child(work)
	ray = Beam.new(LONG, 0.24, OPENS)
	beam.add_child(ray)
	dress_soldier()
	for m: Node in find_children("*", "GeometryInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# What a strong lamp looks like that points at the player. The night train has the same (train.gd).
static func glares() -> StandardMaterial3D:
	var round_ := GradientTexture2D.new()
	round_.gradient = Gradient.new()
	round_.gradient.set_color(0, Color.WHITE)
	round_.gradient.set_color(1, Color.BLACK)
	round_.gradient.add_point(0.12, Color(0.55, 0.55, 0.55))
	round_.gradient.add_point(0.45, Color(0.07, 0.07, 0.07))
	round_.fill = GradientTexture2D.FILL_RADIAL
	round_.fill_from = Vector2(0.5, 0.5)
	round_.fill_to = Vector2(1.0, 0.5)
	var bright := StandardMaterial3D.new()
	bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bright.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bright.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bright.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bright.billboard_keep_scale = true
	bright.disable_fog = true
	bright.albedo_texture = round_
	return bright

func turn_blades(delta: float) -> void:
	rotor.rotation.y += delta * 26
	tail.rotation.x += delta * 41

# seconds: of the scene. The lamps at the sides blink, one after the other. All lamps grow with the distance, or nobody would find the helicopter between
# the lit windows. eyes: who looks.
func shine(seconds: float, eyes: Vector3) -> void:
	var far := global_position.distance_to(eyes)
	for i in blinks.size():
		blinks[i].visible = fmod(seconds + i * 0.27, 1.1) < 0.55
		blinks[i].scale = Vector3.ONE * maxf(1, far * 0.035)
	lamp.scale = Vector3.ONE * maxf(1, far * 0.012)
	lamp.visible = shines > 0.05
	beam.visible = shines > 0.01
	beam.light_energy = 24 * shines
	ray.shines(shines * 0.9)
	var at_you := maxf(-beam.global_basis.z.dot(beam.global_position.direction_to(eyes)), 0)
	glare.scale = Vector3.ONE * far * (0.05 + 0.3 * pow(at_you, 8)) * shines
	glare.material_override.albedo_color = Color("dcecff") * (0.35 + 1.2 * pow(at_you, 8)) * shines
	var way := (global_transform.affine_inverse() * eyes).normalized()
	var away := smoothstep(9, 40, far)
	work.position = way * lerpf(3.2, 9.0, away) + Vector3.UP * 0.9
	work.omni_range = lerpf(7, 22, away)
	work.light_energy = lerpf(6, 60, away)

# --- The helicopter ---

static func hull() -> Node3D:
	var rng := Arena.seeded(51)
	var olive := ["5a644a", "525c44", "646e53"].map(func(c: String) -> Material: return Arena.Paint.thing("steel", Color(c), 0.2, 0.75))
	var dark := Arena.Paint.thing("steel", Color("2a2f33"), 0.2, 0.8)
	var steel := Arena.Paint.thing("steel", Color("8b9390"), 0.3, 0.6)
	var glass := Arena.matte(Color("16242b"))
	var shine := Arena.matte(Color("4a6a78"))
	var bone := Arena.matte(Color("d9cfb4"))
	var red := Arena.glow(Color("ff3a20"), 2.2)
	var all := Node3D.new()
	var put := func(size: Vector3, at: Vector3, what: Variant = olive, turn := Vector3.ZERO) -> void:
		var m := Arena.mesh_box(size, what[rng.randi() % what.size()] if what is Array else what, at)
		m.rotation = turn
		all.add_child(m)
	var both := func(size: Vector3, at: Vector3, what: Variant = olive, turn := Vector3.ZERO) -> void:
		for s: float in [-1, 1]:
			put.call(size, at * Vector3(s, 1, 1), what, turn * Vector3(1, s, s))
	# The cabin: a floor, a roof, posts, and nothing between the posts on both sides.
	for i in 7:
		var z := -1.65 + i * 0.55
		put.call(Vector3(2.5, 0.2, 0.56), Vector3(0, SILL - 0.1, z), dark if i % 2 else olive)
		put.call(Vector3(2.44 + 0.08 * (i % 2), 0.24, 0.56), Vector3(0, 1.2, z))
	put.call(Vector3(1.5, 0.22, 3.4), Vector3(0, SILL - 0.28, 0), olive)
	put.call(Vector3(0.7, 0.1, 0.7), Vector3(0, SILL - 0.36, -0.1), dark) # the hatch the rope comes out of
	for s: float in [-1, 1]:
		for x: float in [-1, 1]:
			put.call(Vector3(0.12, 0.07, 0.78) if x > 0 else Vector3(0.78, 0.07, 0.12), Vector3(s * 0.38, SILL - 0.4, -0.1) if x > 0 else Vector3(0, SILL - 0.4, -0.1 + s * 0.38), steel)
	put.call(Vector3(0.16, 0.12, 0.16), Vector3(0, SILL - 0.42, -0.1), steel)
	both.call(Vector3(0.18, 2.2, 0.26), Vector3(1.17, 0.1, -1.45))
	both.call(Vector3(0.2, 2.2, 0.34), Vector3(1.17, 0.1, 1.5))
	both.call(Vector3(0.07, 0.07, 2.7), Vector3(1.2, 1.04, 0), steel) # the rail the doors slide on
	for i in 4: # and the doors, slid all the way back
		both.call(Vector3(0.07, 0.52, 1.1), Vector3(1.3, SILL + 0.3 + i * 0.52, 2.15))
	both.call(Vector3(0.05, 0.42, 0.5), Vector3(1.33, 0.52, 2.1), glass)
	both.call(Vector3(0.05, 0.62, 0.13), Vector3(1.345, -0.4, 2.15), bone) # a grave's cross on each door
	both.call(Vector3(0.05, 0.13, 0.42), Vector3(1.345, -0.28, 2.15), bone)
	put.call(Vector3(2.3, 2.2, 0.16), Vector3(0, 0.1, 1.7), dark) # the wall behind the cabin, with a net and a red lamp
	for i in 5:
		put.call(Vector3(0.03, 1.7, 0.03), Vector3(-0.9 + i * 0.45, 0.1, 1.6), steel)
		put.call(Vector3(2.0, 0.03, 0.03), Vector3(0, -0.6 + i * 0.36, 1.6), steel)
	put.call(Vector3(0.5, 0.09, 0.12), Vector3(0, 1.05, 1.55), red)
	put.call(Vector3(1.9, 0.07, 0.5), Vector3(0, SILL + 0.45, 1.3), Arena.matte(Color("7a2a1c"))) # a bench
	put.call(Vector3(0.6, 0.34, 0.4), Vector3(-0.6, SILL + 0.18, 0.6), Arena.matte(Color("5a5238")))
	put.call(Vector3(0.5, 0.3, 0.42), Vector3(-0.75, SILL + 0.15, -0.6), Arena.matte(Color("4a4630")))
	put.call(Vector3(0.1, 0.04, 1.8), Vector3(0.25, 1.05, -0.1), red)
	put.call(Vector3(0.05, 2.1, 0.05), POLE + Vector3.UP * (SILL + 1.05), steel)
	# The nose, with two pilots under glass.
	put.call(Vector3(2.3, 1.0, 0.9), Vector3(0, -0.6, -2.1))
	put.call(Vector3(2.0, 0.9, 0.7), Vector3(0, -0.65, -2.8))
	put.call(Vector3(1.5, 0.66, 0.5), Vector3(0, -0.68, -3.35))
	put.call(Vector3(0.9, 0.4, 0.3), Vector3(0, -0.7, -3.7), dark)
	put.call(Vector3(2.2, 0.95, 0.1), Vector3(0, 0.42, -2.62), glass, Vector3(0.5, 0, 0))
	both.call(Vector3(0.09, 0.95, 0.9), Vector3(1.12, 0.45, -2.05), glass)
	both.call(Vector3(0.05, 0.12, 0.7), Vector3(1.17, 0.72, -2.05), shine)
	put.call(Vector3(2.26, 0.2, 1.1), Vector3(0, 1.0, -1.95))
	put.call(Vector3(0.12, 1.02, 0.14), Vector3(0, 0.42, -2.66), olive, Vector3(0.5, 0, 0))
	both.call(Vector3(0.12, 1.02, 0.14), Vector3(1.08, 0.42, -2.66), olive, Vector3(0.5, 0, 0))
	both.call(Vector3(0.1, 0.05, 0.05), Vector3(0.42, 0.42, -2.75), Arena.glow(Color("60ff80"), 2.5)) # what the pilots see by
	both.call(Vector3(0.3, 0.2, 0.08), Vector3(0.5, -0.75, -3.62), Arena.glow(Color("fff0d0"), 3))
	# Engines, and what the rotor sits on.
	put.call(Vector3(1.3, 0.6, 3.4), Vector3(0, 1.6, 0.3))
	both.call(Vector3(0.6, 0.62, 2.3), Vector3(0.86, 1.62, 0.5))
	both.call(Vector3(0.48, 0.48, 0.12), Vector3(0.86, 1.62, -0.7), dark)
	both.call(Vector3(0.44, 0.44, 0.5), Vector3(0.95, 1.66, 1.85), dark)
	both.call(Vector3(0.3, 0.3, 0.05), Vector3(0.95, 1.66, 2.12), Arena.glow(Color("ff5a18"), 1.8))
	put.call(Vector3(0.42, 0.7, 0.42), Vector3(0, 2.1, -0.1), dark)
	# The tail, thinner and thinner.
	for i in 9:
		var u := i / 8.0
		put.call(Vector3(lerpf(1.9, 0.44, sqrt(u)), lerpf(1.7, 0.5, sqrt(u)), 0.72), Vector3(0, lerpf(0.3, 0.75, u), 2.15 + i * 0.7))
	put.call(Vector3(0.22, 2.1, 0.9), Vector3(0, 1.6, 8.4), olive, Vector3(-0.3, 0, 0))
	put.call(Vector3(0.24, 0.26, 0.9), Vector3(0, 2.3, 8.62), bone, Vector3(-0.3, 0, 0))
	put.call(Vector3(2.9, 0.1, 0.66), Vector3(0, 0.75, 7.7))
	# Skids
	both.call(Vector3(0.14, 0.14, 4.4), Vector3(1.25, -2.05, -0.2), dark)
	both.call(Vector3(0.14, 0.14, 0.5), Vector3(1.25, -1.93, -2.55), dark, Vector3(0.6, 0, 0))
	for z: float in [-1.3, 1.0]:
		both.call(Vector3(0.1, 1.0, 0.12), Vector3(1.05, -1.6, z), dark, Vector3(0, 0, 0.42))
	return whole(all)

# One mesh out of many boxes.
static func whole(all: Node3D) -> Node3D:
	var one := Arena.merge(all)
	if one.get_parent():
		one.get_parent().remove_child(one)
	all.free()
	return one

static func blades() -> Node3D:
	var all := Node3D.new()
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI / 2)
		var blade := Arena.mesh_box(Vector3(0.42, 0.06, BLADE - 0.4), Arena.matte(Color("34393a")))
		blade.transform = Transform3D(turn * Basis(Vector3.BACK, 0.06), turn * Vector3(0, 0, -BLADE / 2 - 0.1))
		all.add_child(blade)
		var end := Arena.mesh_box(Vector3(0.4, 0.055, 0.32), Arena.matte(Color("c9a227")))
		end.transform = Transform3D(turn, turn * Vector3(0, 0, -BLADE))
		all.add_child(end)
	all.add_child(Arena.mesh_box(Vector3(0.7, 0.26, 0.7), Arena.matte(Color("7b8380"))))
	return whole(all)

static func back_blades() -> Node3D:
	var all := Node3D.new()
	all.add_child(Arena.mesh_box(Vector3(0.05, 2.3, 0.18), Arena.matte(Color("34393a"))))
	all.add_child(Arena.mesh_box(Vector3(0.05, 0.18, 2.3), Arena.matte(Color("34393a"))))
	all.add_child(Arena.mesh_box(Vector3(0.14, 0.24, 0.24), Arena.matte(Color("7b8380"))))
	return whole(all)

# --- The soldier ---

const CLOTH := "a08e66" # sand, so the arms show before the dark vest and the green helicopter
const VEST := "2a3024"
const SKIN := "b98a6c"

func dress_soldier() -> void:
	soldier.position = STANDS
	soldier.rotation.y = -PI / 2 # out of the door
	soldier.scale = Vector3.ONE * TALL
	add_child(soldier)
	var legs := Node3D.new()
	for s: float in [-1, 1]:
		for b: Array in [[Vector3(0.17, 0.12, 0.3), Vector3(s * 0.15, 0.06, -0.04), "1c1814"], [Vector3(0.15, 0.36, 0.17), Vector3(s * 0.15, 0.28, 0.01), CLOTH], [Vector3(0.16, 0.12, 0.05), Vector3(s * 0.15, 0.46, -0.09), VEST],
				[Vector3(0.18, 0.4, 0.2), Vector3(s * 0.12, 0.6, 0.0), CLOTH], [Vector3(0.06, 0.2, 0.15), Vector3(s * 0.23, 0.6, 0.0), VEST]]:
			legs.add_child(Arena.mesh_box(b[0], Arena.matte(Color(b[2])), b[1]))
	legs.add_child(Arena.mesh_box(Vector3(0.38, 0.16, 0.22), Arena.matte(Color("20211a")), Vector3(0, 0.82, 0)))
	soldier.add_child(whole(legs))
	chest.position.y = 0.88
	soldier.add_child(chest)
	var trunk := Node3D.new()
	for b: Array in [[Vector3(0.38, 0.2, 0.22), Vector3(0, 0.08, 0), CLOTH], [Vector3(0.44, 0.36, 0.28), Vector3(0, 0.32, 0), VEST], [Vector3(0.52, 0.12, 0.22), Vector3(0, 0.48, 0.01), CLOTH], [Vector3(0.16, 0.1, 0.16), Vector3(0, 0.56, 0), SKIN],
			[Vector3(0.11, 0.14, 0.07), Vector3(-0.13, 0.22, -0.17), "4a4a30"], [Vector3(0.11, 0.14, 0.07), Vector3(0, 0.22, -0.17), "3a3a26"], [Vector3(0.11, 0.14, 0.07), Vector3(0.13, 0.22, -0.17), "4a4a30"],
			[Vector3(0.07, 0.36, 0.03), Vector3(-0.15, 0.36, -0.145), "20211a"], [Vector3(0.07, 0.36, 0.03), Vector3(0.15, 0.36, -0.145), "20211a"], [Vector3(0.3, 0.4, 0.14), Vector3(0, 0.3, 0.2), "3a3a26"], [Vector3(0.05, 0.3, 0.05), Vector3(0.12, 0.6, 0.24), "20211a"]]:
		trunk.add_child(Arena.mesh_box(b[0], Arena.matte(Color(b[2])), b[1]))
	chest.add_child(whole(trunk))
	head.position.y = 0.74
	chest.add_child(head)
	var face := Node3D.new()
	for b: Array in [[Vector3(0.24, 0.27, 0.25), Vector3.ZERO, SKIN], [Vector3(0.25, 0.09, 0.05), Vector3(0, -0.1, -0.115), "6e4a34"], [Vector3(0.05, 0.07, 0.04), Vector3(0, -0.02, -0.14), "a87a5e"], [Vector3(0.05, 0.035, 0.02), Vector3(-0.06, 0.035, -0.126), "14100e"],
			[Vector3(0.05, 0.035, 0.02), Vector3(0.06, 0.035, -0.126), "14100e"], [Vector3(0.26, 0.05, 0.04), Vector3(0, 0.075, -0.12), "3a2a1a"]]:
		face.add_child(Arena.mesh_box(b[0], Arena.matte(Color(b[2])), b[1]))
	head.add_child(whole(face))
	var helmet := Belts.trimming("helmet") # the same as on the dead soldier who carries belts (belts.gd)
	helmet.scale = Vector3.ONE * 0.76
	helmet.position.y = 0.02
	head.add_child(helmet)
	for s: float in [1, -1]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(s * 0.29, 0.47, 0)
		chest.add_child(shoulder)
		var upper := Node3D.new()
		upper.add_child(Arena.mesh_box(Vector3(0.13, 0.32, 0.15), Arena.matte(Color(CLOTH)), Vector3(0, -0.14, 0)))
		upper.add_child(Arena.mesh_box(Vector3(0.03, 0.1, 0.1), Arena.matte(Color("c9bd9a")), Vector3(s * 0.07, -0.1, 0))) # a badge
		shoulder.add_child(whole(upper))
		var elbow := Node3D.new()
		elbow.position.y = -0.29
		shoulder.add_child(elbow)
		var fore := Node3D.new()
		fore.add_child(Arena.mesh_box(Vector3(0.11, 0.26, 0.12), Arena.matte(Color(CLOTH)), Vector3(0, -0.12, 0)))
		fore.add_child(Arena.mesh_box(Vector3(0.1, 0.12, 0.11), Arena.matte(Color("1f1b18")), Vector3(0, -0.3, 0)))
		elbow.add_child(whole(fore))
		var hand := Node3D.new()
		hand.position.y = -0.3
		elbow.add_child(hand)
		arms.append([shoulder, elbow, hand])

# How the soldier stands. throws: 0-1 through a toss, below 0 for none. salutes: 0-1, how far the hand is up at the helmet. eyes: what the soldier looks at.
func pose(seconds: float, throws: float, salutes: float, eyes: Vector3) -> void:
	var sway := sin(seconds * 1.7) * 0.04
	chest.rotation = Vector3(0.1 - 0.12 * salutes, 0, sway)
	var to := chest.global_transform.affine_inverse() * eyes - head.position
	head.rotation = Vector3(clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.7, 0.4), clampf(atan2(-to.x, -to.z), -0.9, 0.9), 0)
	# The left hand holds on to the pole beside the soldier, at the height of the chest. Up at the rail over the door the arm went through the helmet (the user).
	var way: Vector3 = chest.global_transform.affine_inverse() * (global_transform * (POLE + Vector3.UP * (SILL + 1.28))) - arms[1][0].position
	var far := clampf(way.length(), 0.1, 0.62)
	way = way.normalized()
	var bend := Vector3(-0.2, -1, 0.5)
	bend = (bend - way * bend.dot(way)).normalized()
	var share := clampf((0.29 * 0.29 + far * far - 0.33 * 0.33) / (2 * 0.29 * far), -1, 1)
	var first := way * share + bend * sqrt(1 - share * share)
	arms[1][0].quaternion = Quaternion(Vector3.DOWN, first)
	arms[1][1].quaternion = arms[1][0].quaternion.inverse() * Quaternion(Vector3.DOWN, (way * far - first * 0.29).normalized())
	var rest := [Vector3(-0.35, 0, 0.12), Vector3(-0.7, 0, 0)]
	if throws >= 0: # back, and underarm out of the door
		var back := smoothstep(0, 0.4, throws) * (1 - smoothstep(0.4, 0.6, throws))
		var out := smoothstep(0.42, 0.62, throws) * (1 - smoothstep(0.75, 1.0, throws))
		rest[0] = rest[0].lerp(Vector3(0.75, 0, 0.1), back).lerp(Vector3(-1.75, 0, 0.05), out)
		rest[1] = rest[1].lerp(Vector3(-0.3, 0, 0), back).lerp(Vector3(-0.1, 0, 0), out)
		chest.rotation.x -= 0.22 * out - 0.1 * back
	var upper := Quaternion(Vector3.DOWN, Vector3(0.7, 0.42, -0.58).normalized()) # out to the side and up, and the glove at the rim of the helmet
	var fore := upper.inverse() * Quaternion(Vector3.DOWN, Vector3(-0.62, 0.72, 0.3).normalized())
	arms[0][0].quaternion = Quaternion.from_euler(rest[0]).slerp(upper, salutes)
	arms[0][1].quaternion = Quaternion.from_euler(rest[1]).slerp(fore, salutes)
