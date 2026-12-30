extends RigidBody3D
# A crate that a rope has torn out of the crate's place (ropes.gd): the very same boxes, but loose, heavy, and able to swing. The way under the crate is open from then on.
# After LASTS seconds without a rope, or after a hard blow, the crate breaks.

const Arena := preload("res://game/arena.gd")
const LASTS := 14.0
const HARD := 15.0 # m/s: a blow like that breaks the crate

var arena: Node3D
var follows := false # a friend's rope pulls the crate, and the friend's machine says where the crate is
var goes := [] # [place, turn, speed]
var unheard := 0.0 # seconds since the friend's machine said anything about the crate
var free := 0.0 # seconds without a rope
var speed_was := Vector3.ZERO
var boxes: Array = [] # [place, size, material] as the crate sees the boxes

static func take(arena: Node3D, at: Vector2i) -> RigidBody3D:
	var me: RigidBody3D = new()
	me.arena = arena
	var middle: Vector3 = arena.cell_center(at.x, at.y) + Vector3.UP * (arena.level.position.y + Arena.CRATE_H / 2)
	var crates: Dictionary = arena.level.get_meta("crates", {})
	for b: Array in crates.get(at, []):
		var place: Transform3D = b[0]
		place.origin += Vector3.UP * (arena.level.position.y) - middle
		if b[1] != Vector3.ZERO:
			me.boxes.append([place, b[1], b[2]])
		b[1] = Vector3.ZERO
		if b.size() > 3:
			b[3].set_instance_transform(b[4], Transform3D(Basis.from_scale(Vector3.ZERO), middle))
	if at in crates:
		crates[at] = []
	arena.breaks.frees(at, Vector3.UP)
	arena.breaks.let_fall(AABB(middle - Vector3(1, 0.6, 1), Vector3(2, Arena.CRATE_H, 2)), Vector3.UP)
	me.position = middle
	me.set_meta("place", at)
	arena.game.add_child(me)
	return me

func _init() -> void:
	physics_interpolation_mode = Arena.GLIDES

func _ready() -> void:
	mass = 110
	collision_layer = Arena.DEAD
	collision_mask = Arena.SOLID
	continuous_cd = true
	linear_damp = 0.1
	angular_damp = 0.8
	set_meta("weighs", 1.9)
	add_to_group("ballast")
	if not boxes: # a floor without furniture
		boxes = [[Transform3D(), Vector3(1.5, 1.1, 1.5), arena.planks]]
	Arena.batch(self, boxes)
	var size := AABB()
	for i in boxes.size():
		var box: AABB = boxes[i][0] * AABB(-boxes[i][1] / 2, boxes[i][1])
		size = size.merge(box) if i else box
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = (size.size * 0.94).clamp(Vector3.ONE * 0.4, Vector3(1.9, 1.3, 1.9))
	shape.position = size.get_center()
	add_child(shape)

func _physics_process(delta: float) -> void:
	if follows:
		freeze = goes.size() > 0
		if goes:
			unheard += delta
			if unheard < 0.3: # no news, no way on
				goes[0] += goes[2] * delta
			position = position.lerp(goes[0], 0.35)
			quaternion = quaternion.slerp(goes[1], 0.35)
		free += delta
		if free > LASTS * 4:
			breaks()
		return
	if arena.coop and Engine.get_physics_frames() % 6 == 0 and not sleeping:
		arena.coop.net.tell("noose", ["box", [get_meta("place"), position, quaternion, linear_velocity]])
	arena.ropes.swings(self)
	free = 0.0 if Engine.get_physics_frames() - get_meta("roped", -99) < 30 else free + delta
	var hit := (speed_was - linear_velocity).length()
	if hit > HARD or free > LASTS or global_position.y < arena.level.position.y - 30:
		breaks()
		return
	if hit > 5:
		arena.play("splinter", global_position, 0.8, -4)
	speed_was = linear_velocity

func breaks() -> void:
	if arena.coop and not follows:
		arena.coop.net.tell("noose", ["gone", [get_meta("place")]])
	var all := boxes.map(func(b: Array) -> Array: return [global_transform * b[0], b[1], b[2]])
	arena.breaks.crumble(all, global_position, speed_was.limit_length(1.0), 0.0)
	arena.play("splinter", global_position)
	queue_free()
