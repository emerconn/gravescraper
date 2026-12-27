extends RefCounted
# Shadows burnt into the walls (issue 39). A zombie in the light of a KABOOM is gone after the wave, but not the shape of the zombie: black on the
# floor and on the wall behind, arms up, with the stone around the shape bleached. The shape is a decal, thrown along the light, so the shape bends from the floor
# up the wall by nothing but the throw. The shapes stay as long as the floor does.

const Arena := preload("res://game/arena.gd")
const SHAPES := 6
const WIDE := 48 # dots of 5 cm to a picture,
const HIGH := 64
const MOST := 30 # shapes on a floor

static var shapes: Array[ImageTexture] = []

# A figure of blocks with raised arms, seen from the fire. Around the figure the light has bleached everything, less and less.
static func shape(which: int) -> ImageTexture:
	if shapes.is_empty():
		for k in SHAPES:
			var dice := RandomNumberGenerator.new()
			dice.seed = k + 7
			var on := Image.create_empty(WIDE, HIGH, false, Image.FORMAT_RGBA8)
			for x in WIDE:
				for y in HIGH:
					var far := Vector2(x / 2 * 2 - 23, (y / 2 * 2 - 36) * 0.8).length() / 23.0
					on.set_pixel(x, y, Color(0.78, 0.7, 0.58, 0.3 * clampf(1 - far * far, 0, 1)))
			var black := func(x: int, y: int, wide: int, high: int) -> void: on.fill_rect(Rect2i(x, y, wide, high), Color(0.004, 0.003, 0.003, 0.93))
			var tilt := dice.randi_range(-2, 2)
			for side in [-1, 1]:
				black.call(24 + side * 4 - 3, 46, 6, 17) # legs, one bent
				black.call(24 + side * (4 + dice.randi_range(0, 2)) - 3, 54, 6, 9)
				var out := dice.randi_range(8, 12)
				black.call(24 + tilt + (0 if side > 0 else -out), 29, out, 6) # the upper arm goes out to the side,
				var up := dice.randi_range(10, 16)
				black.call(24 + tilt + side * out - 3, 33 - up, 6, up + 2) # the forearm goes up,
				black.call(24 + tilt + side * (out - 1) - 3, 30 - up, 7, 5) # and the hand before the face
			black.call(17 + tilt, 28, 14, 20)
			black.call(19 + tilt * 2, 16, 10, 10)
			black.call(22 + tilt, 25, 5, 4)
			shapes.append(ImageTexture.create_from_image(on))
	return shapes[which % SHAPES]

# at: the feet. big: how big, a zombie is 1. to_light: which way the fire is.
static func burns(arena: Node3D, at: Vector3, big: float, to_light: Vector3) -> void:
	if not is_instance_valid(arena.level):
		return
	var mine: Array = arena.level.get_children().filter(func(c: Node) -> bool: return c is Decal)
	if mine.size() >= MOST:
		mine[0].free()
	var y := to_light.normalized()
	var x := Vector3.UP.cross(y).normalized()
	var z := x.cross(y) # down along the shape
	var head := at + Vector3.UP * 1.7 * big
	var hit: Dictionary = arena.ray(head, head - y * 16, Arena.WORLD)
	var far: float = head.distance_to(hit.position) + 0.7 if hit else 9.0
	var d := Decal.new()
	d.texture_albedo = shape(randi())
	d.size = Vector3(WIDE, 0, HIGH) * 0.05 * big + Vector3.UP * far
	d.transform = Transform3D(Basis(x, y, z), at - z * (HIGH * 0.025 - 0.05) * big - y * (far / 2 + 0.25))
	d.upper_fade = 0.02
	d.lower_fade = 0.02
	d.cull_mask = 1 # the floor and the walls, and nobody who walks there later
	arena.level.add_child(d)
	d.global_position = d.position
