extends Node3D
# The hand of the tower, when a friend is the tower (haunt.gd): as big as the player, hacked out of the same stone as the floor the hand comes out
# of, with something red running through the cracks. The hand comes out of floors, ceilings and walls, closes around what the hand wants, and has
# a tag on the wrist with the friend's name. Shoot the hand. The wrist is at the origin, the hand reaches up along y, and the palm looks along -z.
# Out in the open there's nothing to come out of, so there the hand is a giant's, with an arm that comes up from below the edge (`stretch`).

const Arena := preload("res://game/arena.gd")
const Letters := preload("res://game/letters.gd")
const BLOCK := 0.1
const FINGERS := [[-0.27, 0.27, 0.86], [-0.09, 0.31, 1.0], [0.09, 0.3, 0.96], [0.27, 0.23, 0.78]] # where each finger begins on the palm, how long the first bone is, and the whole finger
const BONES := [1.0, 0.82, 0.66]
const PALM := Vector3(0.72, 0.62, 0.24)
const ARM := 2.4 # how much arm there is behind the wrist
const TAG := Vector2(0.6, 0.27)
const VEINS := Color("ff2a12")
const LINKS := 15 # pieces of an arm that comes over the edge

static var made := {} # the hand's parts, once for all hands: [stone, what glows in the stone]

var arena: Node3D
var stone: Material
var bones: Array[Array] = [] # of each finger, from the palm on. The thumb is the last
var curls: Array[float] = [0, 0, 0, 0, 0]
var close := 0.0 # what the hand is trying to do: 0 open, 1 a fist
var spread := 0.0 # and 1 with the fingers as far apart as the fingers go
var out := 0.0 # how far the hand has come, 0-1
var long := 1.0 # and how far that is, in metres
var home := Transform3D() # where the wrist is then
var clock := randf() * 20
var twitch := 0.0
var hurt := 0.0 # the hand has just been hit, 1 to 0
var tag: Node3D
var swing := 0.0
var swing_speed := 0.0
var was := Vector3.ZERO
var bodies: Array[StaticBody3D] = []
var limb: Array[MultiMeshInstance3D] = [] # the long arm: the stone, and what glows in the stone
var shoulder := Vector3.ZERO # and where that begins, out there

# look: of the floor. whose: what the tag on the wrist says, or "".
func _init(from: Node3D, look: Dictionary, whose := "", size := 1.0) -> void:
	arena = from
	make()
	stone = Arena.matte(Color(look.get("stone", "57534c")).lightened(0.34))
	scale = Vector3.ONE * size
	add_part(self, "arm", Vector3.ZERO)
	add_part(self, "palm", Vector3.ZERO)
	for i in 5:
		var joints: Array[Node3D] = []
		var on: Node3D = self
		var at: Vector3 = Vector3(FINGERS[i][0], PALM.y - 0.03, 0) if i < 4 else Vector3(PALM.x / 2 - 0.04, 0.16, -0.02)
		for k in 3 if i < 4 else 2:
			var joint := Node3D.new()
			joint.position = at
			on.add_child(joint)
			add_part(joint, "bone%d%d" % [i, k], Vector3.ZERO)
			joints.append(joint)
			at = Vector3(0, length(i, k), 0)
			on = joint
		bones.append(joints)
	for b: Array in [[Vector3(0.8, 1.5, 0.5), Vector3(0, 0.55, -0.1)], [Vector3(0.5, ARM * 0.6, 0.5), Vector3(0, -ARM * 0.3, 0)]]: # what a shot meets, a little roomier than the hand looks
		var body := StaticBody3D.new()
		body.collision_layer = Arena.DEAD # shots notice the hand and go on, and nobody bumps into the hand
		body.collision_mask = 0
		body.set_meta("stone_hand", self)
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = b[0] * size
		body.add_child(shape)
		body.position = b[1]
		body.scale = Vector3.ONE / size # a body can't be scaled
		add_child(body)
		bodies.append(body)
	if whose:
		hang_tag(whose)

static func length(i: int, k: int) -> float:
	return FINGERS[i][1] * BONES[k] if i < 4 else [0.26, 0.22][k]

func add_part(on: Node3D, what: String, at: Vector3) -> void:
	for lit in 2:
		if made[what][lit]:
			var m := MeshInstance3D.new()
			m.mesh = made[what][lit]
			m.material_override = stone if not lit else Arena.glow(VEINS, 1.7)
			m.position = at
			if lit:
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			on.add_child(m)

# Every part of the hand, out of rough blocks. Colours are only light and dark: the floor says which stone the hand is.
static func make() -> void:
	if made:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var block := func(to: Array, size: Vector3, at: Vector3, dark := 1.0) -> void:
		var shade := rng.randf_range(0.62, 1.0) * dark
		var color := Color(shade, shade * rng.randf_range(0.94, 1.0), shade * rng.randf_range(0.86, 0.96))
		if rng.randf() < 0.07: # moss
			color = Color(0.42, 0.52, 0.3) * shade
		color.a = 1
		to.append([size * rng.randf_range(0.93, 1.12), at + Vector3(rng.randfn(0, 0.006), 0, rng.randfn(0, 0.006)), color])
	var lump := func(size: Vector3, from: Vector3, each: Vector3) -> Array: # a box of blocks, with the edges knocked off
		var all := []
		var many := Vector3i((size / each).round()).max(Vector3i.ONE)
		each = size / Vector3(many)
		for x in many.x:
			for y in many.y:
				for z in many.z:
					var rim := int(x == 0 or x == many.x - 1) + int(z == 0 or z == many.z - 1)
					if rim == 0 and many.x > 2 and many.z > 2 or rim == 2 and rng.randf() < 0.12:
						continue
					block.call(all, each, from + Vector3(-size.x / 2 + (x + 0.5) * each.x, (y + 0.5) * each.y, -size.z / 2 + (z + 0.5) * each.z))
		return all
	var arm: Array = []
	for k in 8: # thicker the further down
		var wide := 0.42 + k * 0.035 + rng.randf_range(-0.02, 0.03)
		arm += lump.call(Vector3(wide, ARM / 8, wide * 0.72), Vector3(rng.randfn(0, 0.012), -(k + 1) * ARM / 8, 0), Vector3.ONE * 0.15)
	var cracks := []
	for k in 3: # the red cracks that run through the arm, on the back and the front
		var x := (k - 1) * 0.12
		var y := -ARM * 0.9
		while y < 0.02:
			var up := rng.randf_range(0.12, 0.24)
			for z: float in [-1.0, 1.0]:
				cracks.append([Vector3(0.022, up, 0.03), Vector3(x, y + up / 2, z * (0.17 + maxf(-y, 0) * 0.045)), Color.WHITE])
			y += up
			x = clampf(x + rng.randf_range(-0.06, 0.06), -0.16, 0.16)
	made.arm = [mesh_of(arm), mesh_of(cracks)]
	var link: Array = lump.call(Vector3(1, 1.12, 0.86), Vector3(0, -0.56, 0), Vector3(0.21, 0.24, 0.21))
	for k in 5: # what has broken off, and what grows on the stone
		link.append([Vector3.ONE * rng.randf_range(0.1, 0.24), Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.4, 0.4), [-0.45, 0.45][k % 2]), Color(0.42, 0.52, 0.3) * rng.randf_range(0.6, 0.9) if k < 2 else Color(0.5, 0.48, 0.44)])
	cracks = []
	for k in 7:
		var turn := Vector2.from_angle(k * TAU / 7 + rng.randf_range(-0.2, 0.2))
		var on := turn * minf(0.51 / maxf(absf(turn.x), 0.001), 0.44 / maxf(absf(turn.y), 0.001)) # on the outside of the link
		var x := 0.0
		for j in 4:
			var to := rng.randf_range(-0.1, 0.1)
			var by := Vector3(0, 0, 1) if absf(on.x) > 0.5 else Vector3.RIGHT
			cracks.append([Vector3(0.045, 0.3, 0.045), Vector3(on.x, -0.42 + j * 0.28, on.y) + by * to, Color.WHITE])
			cracks.append([Vector3(0.045, 0.045, 0.045) + by * absf(to - x), Vector3(on.x, -0.56 + j * 0.28, on.y) + by * (to + x) / 2, Color.WHITE])
			x = to
	made.link = [mesh_of(link), mesh_of(cracks)]
	var palm: Array = lump.call(PALM, Vector3.ZERO, Vector3(0.12, 0.125, 0.12))
	palm += lump.call(Vector3(0.26, 0.34, 0.12), Vector3(0.2, 0.02, -0.15), Vector3(0.13, 0.115, 0.12)) # the ball of the thumb
	cracks = []
	for i in 4:
		var x := 0.0
		for k in 5:
			var to: float = FINGERS[i][0] * (k + 1) / 5.0
			for z: float in [-1.0, 1.0]:
				cracks.append([Vector3(0.022, 0.12, 0.03), Vector3(to, 0.07 + k * 0.115, z * 0.123), Color.WHITE])
				cracks.append([Vector3(absf(to - x) + 0.02, 0.022, 0.03), Vector3((x + to) / 2, 0.015 + k * 0.115, z * 0.123), Color.WHITE])
			x = to
	made.palm = [mesh_of(palm), mesh_of(cracks)]
	for i in 5:
		for k in 3 if i < 4 else 2:
			var high := length(i, k)
			var thick := (0.15 - k * 0.012) * (1.0 if i < 4 else 1.15)
			var bone: Array = lump.call(Vector3(thick, high * 0.92, thick * 1.1), Vector3(0, 0.02, 0), Vector3.ONE * 0.085)
			block.call(bone, Vector3(thick * 1.22, 0.075, thick * 1.35), Vector3(0, 0.0, 0), 0.8) # the finger's knuckle
			if k == (2 if i < 4 else 1): # broken off to a point
				block.call(bone, Vector3(thick * 0.72, 0.09, thick * 0.8), Vector3(0, high, 0.01), 0.55)
				block.call(bone, Vector3(thick * 0.4, 0.09, thick * 0.45), Vector3(0, high + 0.075, 0.015), 0.4)
			made["bone%d%d" % [i, k]] = [mesh_of(bone), mesh_of([[Vector3(0.018, high * 0.8, 0.02), Vector3(0, high * 0.45, thick * 0.56), Color.WHITE]]) if k < 2 else null]

static func mesh_of(boxes: Array) -> ArrayMesh:
	var box := BoxMesh.new().get_mesh_arrays()
	var from: PackedVector3Array = box[Mesh.ARRAY_VERTEX]
	var ways: PackedVector3Array = box[Mesh.ARRAY_NORMAL]
	var order: PackedInt32Array = box[Mesh.ARRAY_INDEX]
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for b: Array in boxes:
		for i in order:
			points.append(from[i] * b[0] + b[1])
			normals.append(ways[i])
			colors.append(b[2])
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = points
	all[Mesh.ARRAY_NORMAL] = normals
	all[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return mesh

# The name of the friend whose hand this is, on paper, tied around the wrist. The name can be read from both sides.
func hang_tag(whose: String) -> void:
	var on := Node3D.new()
	on.position = Vector3(0, -0.05, 0)
	add_child(on)
	for z: float in [-1.0, 1.0]:
		on.add_child(Arena.mesh_box(Vector3(0.52, 0.035, 0.03), Arena.matte(Color("8a7550")), Vector3(0, 0, z * 0.2)))
	tag = Node3D.new()
	tag.position = Vector3(0, -0.02, 0.24)
	on.add_child(tag)
	tag.add_child(Arena.mesh_box(Vector3(0.012, 0.2, 0.012), Arena.matte(Color("8a7550")), Vector3(0, -0.08, 0)))
	var paper := Arena.mesh_box(Vector3(TAG.x, TAG.y, 0.014), Arena.glow(Color("d6c79c"), 0.4), Vector3(0, -0.18 - TAG.y / 2, 0))
	tag.add_child(paper)
	for z: float in [1.0, -1.0]:
		var name := Label3D.new()
		name.text = whose
		name.font = Letters.signs
		name.font_size = 48
		name.outline_size = 0
		name.shaded = false
		name.modulate = Color("2b1c12")
		name.pixel_size = minf(TAG.x * 0.84 / Letters.signs.get_string_size(whose, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x, 0.0036)
		name.position = Vector3(0, 0, z * 0.011)
		name.rotation.y = 0.0 if z > 0 else PI
		paper.add_child(name)

# Where the hand comes to, which way the hand reaches, which way the palm looks, and how far the hand comes to get there.
func from_there(at: Vector3, reaches: Vector3, palm: Vector3, far := 1.6) -> void:
	var y := reaches.normalized()
	var z := -(palm - y * palm.dot(y)).normalized()
	home = Transform3D(Basis(y.cross(z), y, z), at)
	long = far
	place()

# The same, for a hand that goes from one place to another alone: set `home` to the pose, or something in between.
static func pose(at: Vector3, reaches: Vector3, palm: Vector3) -> Transform3D:
	var y := reaches.normalized()
	var z := -(palm - y * palm.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), at)

# A separate arm, as long as the arm has to be, from a shoulder below the edge of the floor and over the edge to the wrist.
func stretch(from: Vector3) -> void:
	shoulder = from
	for lit in 2:
		var links := MultiMeshInstance3D.new()
		links.multimesh = MultiMesh.new()
		links.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		links.multimesh.mesh = made.link[lit]
		links.multimesh.instance_count = LINKS
		links.material_override = stone if not lit else Arena.glow(VEINS, 1.7)
		links.top_level = true
		links.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4)
		if lit:
			links.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(links)
		limb.append(links)
	for m in get_children().slice(0, 2): # the short one
		if m is MeshInstance3D and m.mesh in made.arm:
			m.hide()

func follow_arm() -> void:
	var size := scale.x
	var wrist := global_position - global_basis.y * 0.05
	var up := Vector3.UP * (3.0 + shoulder.distance_to(wrist) * 0.3)
	var down := -global_basis.y.normalized() * (0.8 * size + shoulder.distance_to(wrist) * 0.22) # out of the wrist, whichever way that points
	var at := func(u: float) -> Vector3: return wrist.bezier_interpolate(wrist + down, shoulder + up, shoulder, u)
	for i in LINKS:
		var a: Vector3 = at.call(float(i) / LINKS)
		var b: Vector3 = at.call((i + 1.0) / LINKS)
		var way := a - b
		var side := way.cross(global_basis.z).normalized() if absf(way.normalized().dot(global_basis.z.normalized())) < 0.97 else way.cross(Vector3.UP).normalized()
		var thick := size * lerpf(0.4, 0.95, sqrt((i + 0.5) / LINKS)) * (1 + 0.05 * sin(i * 2.4 + clock * 2.0))
		var where := Transform3D(Basis(side * thick, way * 1.06, side.cross(way).normalized() * thick), (a + b) / 2)
		for links in limb:
			links.multimesh.set_instance_transform(i, where)

func place() -> void:
	var size := scale.x
	transform = Transform3D(home.basis.scaled_local(Vector3.ONE * size), home.origin - home.basis.y * long * (1 - out))
	visible = out > 0.01
	if limb:
		follow_arm()

# There's a hole in the hand, and the friend who is the tower felt the shot. holds: the hand doesn't let go yet.
func hit(at: Vector3, holds := false, left := 0) -> void:
	hurt = 1.0 if not holds else 0.6
	twitch = 1.0
	if not holds:
		for b in bodies:
			b.collision_layer = 0
	for k in 3:
		var chips = arena.burst(at, [Color("8a857a"), Color("4c4a44"), VEINS.darkened(0.45)][k], [26, 16, 30][k], [0.07, 0.15, 0.05][k])
		chips.spread = 80
		chips.slowest = 2.0
		chips.fastest = 9.0
		chips.life = 1.1
		chips.smallest = 0.35
	if arena.crane:
		arena.play("claw_spall", at, 0.91 + left * 0.12)
	else:
		arena.play("hand_chips", at, 0.91 + left * 0.12)
		arena.play("stone_scream", at, 1.11 - left * 0.15, -3 * left)

# The middle of the hand, for whatever wants to hit the hand.
func middle() -> Vector3:
	return to_global(Vector3(0, 0.45, 0))

# The hand is never still: fingers feel about, and the hand shakes when hurt or straining.
func step(delta: float) -> void:
	clock += delta
	hurt = move_toward(hurt, 0, delta * 2.2)
	twitch = move_toward(twitch, 0, delta * 1.4)
	place()
	for i in 5:
		var feels := sin(clock * (1.9 + i * 0.37) + i * 1.7) * 0.07 + sin(clock * 11 + i * 2.3) * 0.16 * twitch
		var to := close + (feels if close < 0.9 else feels * 0.3) - hurt * 0.55
		curls[i] = lerpf(curls[i], to, 1 - exp(-delta * (13.0 - i * 0.9)))
		var c := curls[i]
		for k in bones[i].size():
			var bone: Node3D = bones[i][k]
			if i < 4:
				bone.rotation = Vector3(-(0.12 + c * [1.35, 1.6, 1.15][k]), 0, -(FINGERS[i][0] * (0.35 + 0.75 * spread) * (1 - clampf(c, 0, 1))) if k == 0 else 0.0)
			elif k == 0:
				bone.rotation = Vector3(-(0.2 + c * 0.95), -0.3 - c * 0.5, -0.95 - 0.35 * spread * (1 - c) + c * 0.7)
			else:
				bone.rotation = Vector3(-(0.1 + c * 1.0), 0, 0.15)
	if hurt > 0 or twitch > 0.5:
		position += Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 0.02 * maxf(hurt, twitch * 0.4)
	if tag and visible: # hangs straight down, whichever way the hand goes, and swings when the hand moves
		var pace := (global_position - was) / maxf(delta, 0.001) if was else Vector3.ZERO
		was = global_position
		swing_speed += (-swing * 60 - swing_speed * 3.0 + clampf(pace.length(), 0, 8) * 5 * sin(clock * 3)) * delta
		swing = clampf(swing + swing_speed * delta, -0.9, 0.9)
		var up := global_basis.orthonormalized().inverse() * Vector3.UP
		var way := Basis(Quaternion(Vector3.UP, up) if up.y > -0.99 else Quaternion(Vector3.BACK, PI))
		tag.basis = way * Basis(Vector3.BACK, swing) * Basis(Vector3.UP, sin(clock * 1.3) * 0.25)
