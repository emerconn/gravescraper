extends RefCounted
# Shadows burnt into the walls (issue 39). A zombie in the light of a KABOOM is gone after the wave, but not the shape of the zombie: black on the
# floor and on the wall behind, arms up, with the stone around the shape bleached. The shape is a decal, thrown along the light, so the shape bends from the floor
# up the wall by nothing but the throw. The shapes stay as long as the floor does. At first the shapes glow, hottest along the edge, and slowly go dark (issue 86).

const Arena := preload("res://game/arena.gd")
const SHAPES := 6
const WIDE := 48 # dots of 5 cm to a picture,
const HIGH := 64
const MOST := 30 # shapes on a floor
const GLOWS := 2.6 # how brightly, once the fire has gone by,
const COOLS := 36.0 # and seconds until the glow is gone: a player who was thrown down stands again some ten seconds after the wave, and is to see the glow

static var shapes: Array[ImageTexture] = []
static var embers: Array[ImageTexture] = [] # what glows of each shape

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
			embers.append(ImageTexture.create_from_image(hot(on, dice)))
	return shapes[which % SHAPES]

# What still glows of a burnt shape: embers in patches, most of the embers along the edge. The weakest go out first, so the shape goes dark patch by patch.
static func hot(on: Image, dice: RandomNumberGenerator) -> Image:
	var patches := Image.create_empty(WIDE / 5, HIGH / 5, false, Image.FORMAT_L8)
	for i in patches.get_width() * patches.get_height():
		patches.set_pixel(i % patches.get_width(), i / patches.get_width(), Color(dice.randf(), 0, 0))
	patches.resize(WIDE, HIGH, Image.INTERPOLATE_BILINEAR)
	var glow := Image.create_empty(WIDE, HIGH, false, Image.FORMAT_RGB8)
	for x in range(2, WIDE - 2):
		for y in range(2, HIGH - 2):
			if on.get_pixel(x, y).a < 0.9:
				continue
			var edge := 0.0
			for by: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				edge = maxf(edge, 0.5 * float(on.get_pixel(x + by.x, y + by.y).a < 0.9) + 0.25 * float(on.get_pixel(x + by.x * 2, y + by.y * 2).a < 0.9))
			var heat := (patches.get_pixel(x, y).r * 2.3 - 1.05 + edge) * dice.randf_range(0.3, 1.2)
			if heat > 0.12:
				glow.set_pixel(x, y, Color(1.0, lerpf(0.42, 0.62, minf(heat, 1)), 0.06) * minf(heat, 1))
	return glow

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
	var which := randi() % SHAPES
	d.texture_albedo = shape(which)
	d.texture_emission = embers[which]
	d.emission_energy = GLOWS * randf_range(0.7, 1.2)
	d.size = Vector3(WIDE, 0, HIGH) * 0.05 * big + Vector3.UP * far
	d.transform = Transform3D(Basis(x, y, z), at - z * (HIGH * 0.025 - 0.05) * big - y * (far / 2 + 0.25))
	d.upper_fade = 0.02
	d.lower_fade = 0.02
	d.cull_mask = 1 # the floor and the walls, and nobody who walks there later
	arena.level.add_child(d)
	d.global_position = d.position
	d.create_tween().tween_property(d, "emission_energy", 0.0, COOLS * randf_range(0.7, 1.1)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
