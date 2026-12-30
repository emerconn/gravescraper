extends RefCounted
# The mouse pointer in the grave and on the pages (issue 86): a splinter of bone, and a dagger over whatever a click does something with. No hand, because hands have no fingers here.
# The system moves the pictures, so the pointer is never late. The scripts go on asking for the system's shapes (arrow and pointing hand) and get the pictures instead.

const CELLS := 12 # blocks along each side of a picture,
const BLOCK := 3 # and how many dots of the screen a block has, on a desktop that isn't enlarged
const DOUBLES := ["macOS", "Wayland"] # the displays that enlarge the picture without being asked. Windows and X11 show the picture dot for dot
const TIP := 1 # the block that clicks, along both sides, with the dark rim around

static var worn := 0 # dots to a block in the pictures that the system has now

# From now on, also when the window goes to a screen with bigger or smaller dots. Windows and X11 never send the signal, so the grave asks again (`react`).
static func goes_with(window: Window) -> void:
	if not window.dpi_changed.is_connected(wears):
		window.dpi_changed.connect(wears)
	wears()

static func wears() -> void:
	var dots := dots_for(1.0 if DisplayServer.get_name() in DOUBLES else DisplayServer.screen_get_scale(DisplayServer.window_get_current_screen()))
	if dots == worn:
		return
	worn = dots
	Input.set_custom_mouse_cursor(picture("splinter", dots), Input.CURSOR_ARROW, clicks_at(dots))
	Input.set_custom_mouse_cursor(picture("dagger", dots), Input.CURSOR_POINTING_HAND, clicks_at(dots))

static func dots_for(enlarged: float) -> int:
	return clampi(roundi(BLOCK * enlarged), 2, 10) # a system may refuse more than 128 dots

# The middle of the block at the tip.
static func clicks_at(dots: int) -> Vector2:
	return Vector2.ONE * (TIP * dots + dots / 2)

static func picture(what: String, dots: int) -> Image:
	var small := Image.create_empty(CELLS, CELLS, false, Image.FORMAT_RGBA8)
	for i in CELLS * CELLS:
		var c := Vector2i(i % CELLS, i / CELLS)
		var paint: Variant = splinter(c) if what == "splinter" else dagger(c)
		if paint == null: # a dark rim, so the pointer is as clear on bright stone as in the dark
			for by in 9:
				var next := c + Vector2i(by % 3 - 1, by / 3 - 1)
				if (splinter(next) if what == "splinter" else dagger(next)) != null:
					paint = "0c0908"
		if paint != null:
			small.set_pixelv(c, Color(paint))
	small.resize(CELLS * dots, CELLS * dots, Image.INTERPOLATE_NEAREST)
	return small

# Both lie aslant with the tip at the top left. down: how many blocks from the tip, aside: how far from the middle, above 0 is the upper side.
# The colour of a block, or null where there is nothing.
static func splinter(c: Vector2i) -> Variant:
	var down := (c.x + c.y) / 2.0 - TIP
	var aside := c.x - c.y
	if down < 0 or absf(aside) > 0.5 + down * 0.36 or down > [6.0, 7.5, 9.0, 7.0, 8.5, 6.5, 7.0][clampi(aside + 3, 0, 6)]: # broken off at the end
		return null
	if down > 6 and absi(aside) < 2:
		return "7a3a24" if aside < 1 else "a5613a" # marrow
	return "f4ecd6" if aside > 0 else "d9caa3" if aside == 0 else "a8946a"

static func dagger(c: Vector2i) -> Variant:
	var down := (c.x + c.y) / 2.0 - TIP
	var aside := c.x - c.y
	if down < 0 or down > 9:
		return null
	if down < 5.5: # the blade, with blood on the first half
		if absf(aside) > (0.5 if down < 1 else 1.5):
			return null
		return ("c8281a" if aside > 0 else "8e1410") if down < 3 else "f2f7f8" if aside > 0 else "b4c0c6" if aside == 0 else "77848c"
	if down < 6.5: # the guard
		return ("e2b04a" if aside > 0 else "a87a2c") if absi(aside) <= 4 else null
	return ("6e4a2c" if int(down * 2) % 2 else "4a2f1c") if absi(aside) <= 1 else null
