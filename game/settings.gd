extends Node
# Every setting of the player: what the setting is called in the file, the start value, what the setting may be, and what happens when the player changes the setting.
# Any script asks `Settings.now.lines`. A new setting is a line in ALL, a branch in `does` if something has to happen at once, and a line on a page (pages.gd).
# The four oldest settings are the sliders in hud.gd (mouse, view movement, volume, brightness), because forty places ask the sliders.
# A file that is broken, old or written by hand never stops the game: whatever doesn't fit is the start value.

# The name, then: the part of the file, the start value, and what the setting may be: a list, or a Vector3 (from, to, step) for a slider.
const ALL := {
	rhythm = ["video", true, [true, false]], # VSync: a picture only when the screen is ready for the picture
	limit = ["video", 0, [0, 60, 120, 144, 165, 240]], # frames a second, 0 for no limit
	lines = ["video", 1200.0, Vector3(540, 2160, 60)], # how many lines the 3D view is drawn with
	gives = ["video", true, [true, false]], # whether the game may take fewer lines when frames come late (lines.gd)
	full = ["video", 1, [0, 1, 2]], # a window, the whole screen, or the whole screen for the game alone
	screen = ["video", 0, [0, 1, 2, 3, 4, 5, 6, 7]], # the first is 0
	size = ["video", 0, [0, 1, 2, 3, 4, 5, 6]], # of the window, one of SIZES
}
const SIZES := [Vector2i(1440, 900), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440)]

static var path := "user://settings.cfg"
static var file := ConfigFile.new() # also the player's best result and what the player has learnt (hud.gd)
static var now := {} # every setting right now

var arena: Node3D
var sliders := {} # of each setting on a scale, for the walls of the grave

func _init(from: Node3D) -> void:
	arena = from
	process_mode = PROCESS_MODE_ALWAYS

static func _static_init() -> void:
	load_all() # before the first game asks

# What the file says about something, if that makes sense.
static func read(part: String, key: String, start: Variant) -> Variant:
	var said: Variant = file.get_value(part, key, start)
	if said is bool and start is int: # older versions only knew full screen or not
		return int(said)
	if start is float and said is int:
		return float(said)
	return said if typeof(said) == typeof(start) and not (said is float and not is_finite(said)) else start

static func write(part: String, key: String, to: Variant) -> void:
	file.set_value(part, key, to)
	file.save(path)

static func load_all() -> void:
	file.clear()
	file.load(path) # missing on the first run, which leaves the start values
	for what: String in ALL:
		now[what] = fits(what, read(ALL[what][0], what, ALL[what][1]))

# The nearest thing the setting may be.
static func fits(what: String, to: Variant) -> Variant:
	var may: Variant = ALL[what][2]
	if may is Vector3:
		return clampf(snappedf(to, may.z), may.x, may.y)
	return to if to in may else ALL[what][1]

func _ready() -> void:
	if not arena.need_mouse: # a test, or a picture: the window stays as the window is
		return
	for what: String in ["rhythm", "limit"]:
		does(what)
	if now.full != mode() or now.full == 0 and now.size > 0 or now.screen != arena.get_window().current_screen and now.screen > 0:
		does("full")

func change(what: String, to: Variant) -> void:
	now[what] = fits(what, to)
	write(ALL[what][0], what, now[what])
	if what in sliders:
		sliders[what].set_value_no_signal(now[what])
	does(what)

# A setting on a scale as something to pull at.
func slider(what: String) -> HSlider:
	if what not in sliders:
		var s := HSlider.new()
		var may: Vector3 = ALL[what][2]
		s.min_value = may.x
		s.max_value = may.y
		s.step = may.z
		s.value = now[what]
		s.value_changed.connect(func(v: float) -> void: change(what, v))
		s.hide()
		add_child(s)
		sliders[what] = s
	return sliders[what]

# The next thing on the list, for a button.
func turn(what: String) -> void:
	var may: Array = choices(what)
	change(what, may[(may.find(now[what]) + 1) % may.size()])

# What makes sense on this computer.
func choices(what: String) -> Array:
	match what:
		"screen": return range(mini(DisplayServer.get_screen_count(), 8))
		"size":
			var room := DisplayServer.screen_get_usable_rect(arena.get_window().current_screen).size
			return range(SIZES.size()).filter(func(i: int) -> bool: return i == 0 or SIZES[i].x <= room.x and SIZES[i].y <= room.y)
	return ALL[what][2]

func start_values(of: Array) -> void:
	for what: String in of:
		change(what, ALL[what][1])

func does(what: String) -> void:
	match what:
		"rhythm": DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if now.rhythm else DisplayServer.VSYNC_DISABLED)
		"limit": Engine.max_fps = now.limit
		"lines", "gives": arena.lines.starts_over()
		"full", "screen", "size": fits_screen()

# How much of the screen the game has right now, as `full` counts.
func mode() -> int:
	return {Window.MODE_FULLSCREEN: 1, Window.MODE_EXCLUSIVE_FULLSCREEN: 2}.get(arena.get_window().mode, 0)

func fits_screen() -> void:
	var window := arena.get_window()
	var on: int = mini(now.screen, DisplayServer.get_screen_count() - 1)
	if window.current_screen != on: # a window that fills one screen can't move to another
		window.mode = Window.MODE_WINDOWED
		window.current_screen = on
	var wants: int = [Window.MODE_WINDOWED, Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN][now.full]
	if window.mode != wants:
		window.mode = wants
	if now.full == 0 and choices("size").has(now.size):
		window.size = SIZES[now.size]
		window.move_to_center()
