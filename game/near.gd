extends RefCounted
# What the player holds never sinks into a wall, a crate or an enemy. While something solid is near the gun, the gun, the gloves on the gun and the sleeves behind
# the gloves wear twins of the usual materials, and the graphics chip takes a twin for nearer to the eyes than the thing is (Z_CLIP_SCALE). Size, light and shadow stay as before.
# With nothing near the gun the game draws as if this script were not there: a twin also lies over empty shells, smoke and drops of rain that fly between the gun and the eyes.
# A hand that holds something in the world (a railing, a throat, an edge, a door) never wears a twin, or the glove would be drawn over whatever the glove holds.

const Arena := preload("res://game/arena.gd")
const PULLS := 0.5 # everything the player holds then counts as 5 to 6 cm away
const ROOM := 0.2 # metres around the gun, the sleeves and what is in the left hand in which something solid counts: enough for a fast turn, and for the arms of an enemy
const STAYS := 0.4 # seconds until the usual materials are back
const FRIEND := 1.7 # metres to a friend, who has no body that a query would find (`elbow` in coop.gd)
const BESIDE := ["face", "knife", "bench", "box", "jaws", "throat", "vault", "hurdle", "staggered", "cord"] # there the gun or the hands are meant to be in, on or under something

static var twins := {} # a material: the twin
static var usual := {} # and back
static var shaders := {} # each shader has to be compiled only once

var me: CharacterBody3D
var worn := [] # [what is drawn, the usual material]
var wearing := [] # which things wear twins, by number, because a thing may be gone by the next step
var calm := 9.0 # seconds since something solid was near the gun
var shape := BoxShape3D.new()
var room := AABB() # around the gun, in the gun's own metres
var measured := 0 # which gun that is

func _init(player: CharacterBody3D) -> void:
	me = player
	twins.clear() # of the last game. The shaders stay
	usual.clear()

static func twin(mat: Material) -> Material:
	if not mat or mat in usual:
		return mat
	if mat not in twins:
		var made: Material = mat.duplicate()
		if made is ShaderMaterial:
			if mat.shader not in shaders:
				shaders[mat.shader] = Shader.new()
				shaders[mat.shader].code = mat.shader.code.replace("void vertex() {", "void vertex() {\n\tZ_CLIP_SCALE = %.1f;" % PULLS)
			made.shader = shaders[mat.shader]
		else:
			made.use_z_clip_scale = true
			made.z_clip_scale = PULLS
		twins[mat] = made
		usual[made] = mat
	return twins[mat]

# The usual material again: for a shadow, which would need a separate shader otherwise, and for whatever leaves the player's hands.
static func plain(mat: Material) -> Material:
	return usual.get(mat, mat)

# A setting that changes while the player holds the thing, for both.
static func tell(mat: ShaderMaterial, what: String, value: Variant) -> void:
	mat.set_shader_parameter(what, value)
	if mat in twins:
		twins[mat].set_shader_parameter(what, value)

func step(delta: float) -> void:
	calm = 0.0 if meets() else calm + delta
	var all := held() if calm < STAYS else []
	var now := all.map(func(n: Node) -> int: return hash([n.get_instance_id(), n.get_child_count()])) # a flare catches fire in the player's hand, and an open hand comes for a fist
	if now == wearing:
		return
	takes_off()
	wearing = now
	worn = puts_on(all)

# What wears a twin now, and the usual material of each: [what is drawn, the material, which surface].
static func puts_on(all: Array) -> Array:
	var dressed := []
	for root: Node in all:
		for m: Node in [root] + root.find_children("*", "GeometryInstance3D", true, false):
			var one := m is MultiMeshInstance3D
			if m is MeshInstance3D and not m.material_override and m.mesh: # many boxes made into one mesh bring the materials along
				for i: int in m.mesh.get_surface_count():
					dressed.append([m, m.get_surface_override_material(i), i])
					m.set_surface_override_material(i, twin(m.get_active_material(i)))
			elif one or m is MeshInstance3D:
				dressed.append([m, m.material_override])
				m.material_override = twin(m.material_override if m.material_override or not one else m.multimesh.mesh.surface_get_material(0))
	return dressed

# From the next step on everything wears the usual materials, or twins of something else. Whatever copies a thing out of the player's hands calls takes_off first: the copy lies
# somewhere in the world, and with a twin the copy would be seen through every wall.
func takes_off() -> void:
	for w: Array in worn:
		if is_instance_valid(w[0]) and w.size() < 3:
			w[0].material_override = w[1]
		elif is_instance_valid(w[0]) and w[2] < w[0].get_surface_override_material_count(): # an axe has another blade after a blow
			w[0].set_surface_override_material(w[2], w[1])
	worn.clear()
	wearing = []

# Whatever of the player's own is before the player's eyes, and not on something in the world.
func held() -> Array:
	var limbs: Node3D = me.limbs
	var all: Array = me.hands.duplicate()
	all.append(me.fire)
	if me.kit.how and is_instance_valid(me.kit.prop):
		all.append(me.kit.prop)
		all.append_array(me.grabbing)
	var left := in_left_hand()
	if left:
		all.append_array(left)
		all.append(limbs.palm)
	for i in 2:
		var hand: Node3D = limbs.hand_of(i)
		if hand and hand != me.fall.hand and (hand != limbs.palm or left):
			all.append_array(limbs.arms[i])
	return all

# What the player carries in the left hand, while the player doesn't hit with the thing: that has to go into the enemy.
func in_left_hand() -> Array:
	var on: Dictionary = me.holds.on
	if me.axe and me.axe.out() and me.axe.loose and me.axe.swing > me.axe.AGAIN and is_instance_valid(me.axe.look):
		return [me.axe.look]
	if me.holds.has("club") and on.club.slapped > on.club.HITS.again:
		return [on.club.upper] + ([on.club.fore] if on.club.fore else [])
	if me.nozzle.reel and is_instance_valid(me.nozzle.look):
		return [me.nozzle.look]
	if me.lug.holds() and me.lug.wind < 0:
		return [me.lug.look]
	if me.holds.has("staff"):
		return [on.staff.look]
	if me.holds.has("doll"):
		return [on.doll.look]
	if me.holds.has("graft") and not me.graft.blow and me.graft.look:
		return [me.graft.look] + ([me.graft2.look] if me.graft2.look and not me.graft2.blow else [])
	return []

# Whether something solid is near the gun, or near what the player has in both hands.
func meets() -> bool:
	if me.suit or not me.gun.visible or me.fall.raised > 0 or BESIDE.any(me.holds.has):
		calm = STAYS # at once
		return false
	if measured != me.hands[0].get_instance_id():
		measured = me.hands[0].get_instance_id()
		room = AABB()
		for gun: Node3D in me.hands:
			for m: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
				if m.is_visible_in_tree():
					room = room.merge(me.gun.global_transform.affine_inverse() * m.global_transform * m.get_aabb())
	var at: Transform3D = me.gun.global_transform if not me.kit.how else me.camera.global_transform * Transform3D(Basis(), Vector3(0, -0.2, -0.4)) # where the hands show a thing out of a pocket
	var all := room
	for n: Node3D in [me.limbs.arms[0][1], me.limbs.arms[1][1]] + in_left_hand():
		if n.visible:
			all = all.expand(at.affine_inverse() * n.global_position)
	shape.size = all.size * at.basis.get_scale() + Vector3.ONE * ROOM * 2
	var asks := PhysicsShapeQueryParameters3D.new()
	asks.shape = shape
	asks.transform = Transform3D(at.basis.orthonormalized(), at * all.get_center())
	asks.collision_mask = Arena.AIR | Arena.ROOF | Arena.ENEMY # the bell and the empty iron coffin are on the layer of the ceilings
	return not me.get_world_3d().direct_space_state.intersect_shape(asks, 1).is_empty() or me.arena.coop and me.arena.coop.mates.values().any(func(m: Node3D) -> bool: return m.visible and m.global_position.distance_to(me.position) < FRIEND)

# Something of each kind, for warmup.gd.
static func sample(kinds: Array) -> Node3D:
	var root := Node3D.new()
	for n: Node3D in kinds:
		root.add_child(n)
	puts_on([root])
	return root
