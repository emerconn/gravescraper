extends Node
# Every setting of the player: what the setting is called in the file, the start value, what the setting may be, and what happens when the player changes the setting.
# Any script asks `Settings.now.lines`. A new setting is a line in ALL, a branch in `does` if something has to happen at once, and a line on a page (pages.gd).
# The four oldest settings are the sliders in hud.gd (mouse, view movement, volume, brightness), because forty places ask the sliders.
# A file that is broken, old or written by hand never stops the game: whatever doesn't fit is the start value.

# The name, then: the part of the file, the start value, and what the setting may be: a list, or a Vector3 (from, to, step) for a slider.
const ALL := {
	rhythm = ["video", 1, [1, 2, 0]], # VSYNC. 1: a picture only when the screen is ready for the picture. 2, FAST: the game draws on, and the screen takes the newest whole picture. 0: pictures may tear
	limit = ["video", 0, [0, 60, 120, 144, 165, 240]], # frames a second, 0 for no limit
	lines = ["video", 1200.0, Vector3(540, 2160, 60)], # how many lines the 3D view is drawn with
	crisp = ["video", false, [false, true]], # hard dots, where the view has exactly half the lines of the window (lines.gd)
	gives = ["video", true, [true, false]], # whether the game may take fewer lines when frames come late (lines.gd)
	shadows = ["video", 2, [2, 1, 0]], # of the lamps. The moon always throws shadows, because the shadows show where the KABOOM can't reach
	fog = ["video", 2, [2, 1, 0]], # how fine the haze is, 0 for none
	reflections = ["video", 2, [2, 0]], # whether puddles and steel show what the player sees, or only the light all around
	rain = ["video", 2, [2, 1, 0]], # how many drops
	glow = ["video", 2, [2, 0]], # the halo of lamps and eyes
	mess = ["video", 2, [2, 1, 0]], # how many blocks blood, dust and sparks have
	full = ["video", 1, [0, 1, 2]], # a window, the whole screen, or the whole screen for the game alone
	aim_speed = ["mouse", 1.0, Vector3(0.2, 2.0, 0.1)], # of the mouse while the player aims, times the usual speed
	flipped = ["mouse", false, [false, true]], # whether the mouse forwards looks down
	once_aim = ["keys", false, [false, true]], # press once to aim and once more to stop, instead of holding the key down
	once_sprint = ["keys", false, [false, true]],
	fov = ["view", 80.0, Vector3(60, 110, 1)], # how much the player sees at once, in degrees from the lower edge of the screen to the upper edge
	shaking = ["view", 1.0, Vector3(0, 1, 0.1)], # how much of every shake reaches the view. VIEW MOVEMENT counts as well
	soft = ["view", false, [false, true]], # no glaring flashes (`flashes`)
	colours = ["view", 0, [0, 1, 2]], # who can't tell red from green, or blue from yellow, gets other colours for marks and friends (`tell`)
	letters = ["view", 1.0, Vector3(0.8, 1.3, 0.05)], # how big the display is, letters and all
	cross = ["view", 0, [0, 1, 2, 3]], # lines, a dot, big and bright, nothing
	guns = ["sound", 1.0, Vector3(0, 1, 0.05)], # how loud (mixer.gd)
	enemies = ["sound", 1.0, Vector3(0, 1, 0.05)],
	around = ["sound", 1.0, Vector3(0, 1, 0.05)],
	hush = ["sound", true, [true, false]], # quiet while the player is in another app
	screen = ["video", -1, [-1, 0, 1, 2, 3, 4, 5, 6, 7]], # the first is 0, and -1 is wherever the system opens the game
	size = ["video", 0, [0, 1, 2, 3, 4, 5, 6]], # of the window, one of SIZES
}
const SIZES := [Vector2i(1440, 900), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440)]

const PACKAGES := { # one button for everything (`package`)
	LOW = {lines = 720.0, shadows = 0, fog = 0, reflections = 0, rain = 0, glow = 0, mess = 0},
	MEDIUM = {lines = 900.0, shadows = 1, fog = 1, reflections = 0, rain = 1, glow = 2, mess = 1},
	HIGH = {lines = 1080.0, shadows = 1, fog = 2, reflections = 2, rain = 2, glow = 2, mess = 2},
	BEST = {lines = 1200.0, shadows = 2, fog = 2, reflections = 2, rain = 2, glow = 2, mess = 2},
}
const MESS := [0.35, 0.65, 1.0] # how many of the blocks are left
const DROPS := [2500, 5000, 9000]
const IDLE := 30 # frames a second at most while the game waits behind another app
const FASTEST := [120, 240] # frames a second with VSYNC on FAST and no limit of the player: twice what the screen shows, but between the two
const SOFT := 0.3 # how much of a flash is left for a player who can't stand flashes
const TELLS := [{}, {"ffb040": "ffe14a", "5dc8ff": "3f9bff", "ff5a4a": "ff7a1c", "7dff8a": "f4f4ff", "ff5a3a": "ff9a1c", "a3130c": "8a4a00", "2f5a1c": "1c4a8a"},
	{"ffb040": "f4f4ff", "5dc8ff": "2fe0d0", "7dff8a": "ff9ad8", "2f5a1c": "0c5a5a"}] # for each of the `colours`: which colour stands for which. Blood stays blood

const Mixer := preload("res://game/mixer.gd")

const OLD := "godot/app_userdata/Gravescraper/settings.cfg" # where versions up to 0.3.0 kept the settings. A small g, or Linux finds nothing. Goes once the testers have a newer version
const NEW := ".new" # behind the name of the second file (`saves`)
static var path := "user://settings.cfg"
static var file := ConfigFile.new() # also the player's best result and what the player has learnt (hud.gd)
static var now := {} # every setting right now
static var has_fast := OS.get_name() != "macOS" # on a Mac the engine makes no difference between FAST and ON, and a few Linux computers have no FAST (`stays_fast`)
static var shows := 0 # how many pictures a second the screen shows (`limits`), 0 before anybody has asked
static var bright := true # the screen stays on although nobody touches the mouse, as project.godot says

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
	saves()

# A crash in the middle of saving costs nothing: everything goes into a second file, and then the second file gets the name. The engine has a switch for that, too
# (OS.set_use_file_access_save_and_swap), but on Windows a save then takes 4 ms and sometimes 50, in the middle of a fight, and a crash can still take the file.
static func saves(of := file, at := path) -> void:
	if of.save(at + NEW) == OK:
		DirAccess.rename_absolute(at + NEW, at)

# Windows takes the old file away before the second file gets the name. After a crash in between only the second file is there, with everything inside.
static func mends(at: String) -> void:
	if not FileAccess.file_exists(at) and FileAccess.file_exists(at + NEW):
		DirAccess.rename_absolute(at + NEW, at)

static func load_all() -> void:
	file.clear()
	mends(path)
	if not FileAccess.file_exists(path) and file.load(OS.get_data_dir().path_join(OLD)) == OK:
		saves()
	file.load(path) # missing on the first run, which leaves the start values
	for what: String in ALL:
		now[what] = fits(what, read(ALL[what][0], what, ALL[what][1]))

# The nearest thing the setting may be.
static func fits(what: String, to: Variant) -> Variant:
	var may: Variant = ALL[what][2]
	if may is Vector3:
		return clampf(snappedf(to, may.z), may.x, may.y)
	if what == "rhythm" and to == 2 and not has_fast: # a file from another computer
		return 1
	return to if to in may else ALL[what][1]

# Which package the player's settings are, or "" for a mixture of the player's own.
static func package() -> String:
	for name: String in PACKAGES:
		if PACKAGES[name].keys().all(func(what: String) -> bool: return now[what] == PACKAGES[name][what]):
			return name
	return ""

func take_package(name: String) -> void:
	for what: String in PACKAGES[name]:
		change(what, PACKAGES[name][what])

# The packages as something to pull at: LOW at the left, BEST at the right.
func packages() -> HSlider:
	if not sliders.has("package"):
		var s := HSlider.new()
		s.max_value = PACKAGES.size() - 1
		s.step = 1
		s.value = maxi(PACKAGES.keys().find(package()), 0)
		s.value_changed.connect(func(v: float) -> void: take_package(PACKAGES.keys()[int(v)]))
		s.hide()
		add_child(s)
		sliders.package = s
	return sliders.package

# How many blocks of a burst or a spray there are.
static func some(many: int) -> int:
	return many if now.mess == 2 else maxi(roundi(many * MESS[now.mess]), 1)

# How much of a flash the player sees.
static func flashes() -> float:
	return SOFT if now.soft else 1.0

# The colour of a mark or a friend, as the player can tell the colour from others.
static func tell(color: String) -> String:
	return TELLS[now.colours].get(color, color)

func _ready() -> void:
	for what: String in ["letters", "fog", "reflections", "rain", "glow", "soft"]:
		if now[what] != ALL[what][1]:
			does(what)
	for what: String in Mixer.GROUPS:
		does(what)
	if not arena.need_mouse: # a test, or a picture: the window stays as the window is
		return
	for what: String in ["rhythm", "limit"]:
		does(what)
	if now.full != mode() or now.full == 0 and now.size > 0 or goes_to() != arena.get_window().current_screen:
		does("full")

func change(what: String, to: Variant) -> void:
	now[what] = fits(what, to)
	write(ALL[what][0], what, now[what])
	if what in sliders:
		sliders[what].set_value_no_signal(now[what])
	if "package" in sliders and package():
		sliders.package.set_value_no_signal(PACKAGES.keys().find(package()))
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
	change(what, may[(may.find(now[what] if what != "screen" else arena.get_window().current_screen) + 1) % may.size()])

# What makes sense on this computer.
func choices(what: String) -> Array:
	match what:
		"rhythm": return ALL.rhythm[2] if has_fast else [1, 0]
		"screen": return range(clampi(DisplayServer.get_screen_count(), 1, 8)) # `turn` divides by how many there are
		"size":
			var room := DisplayServer.screen_get_usable_rect(arena.get_window().current_screen).size
			return range(SIZES.size()).filter(func(i: int) -> bool: return i == 0 or SIZES[i].x <= room.x and SIZES[i].y <= room.y)
	return ALL[what][2]

# Whether the game waits while the player is in another app: never while a new game loads, because every frame does a part of that work, and never while a friend fights on.
func waits() -> bool:
	return arena.hud.elsewhere and arena.loaded and (not arena.coop or arena.coop.alone())

# Frames a second at most, 0 for no limit. With VSYNC on FAST nothing holds the graphics chip back, so without a limit of the player there is a limit all the same.
static func limits() -> int:
	if now.limit or now.rhythm != 2:
		return now.limit
	if shows == 0 or Engine.get_process_frames() % 60 == 0: # not in every frame, because Windows and Linux take a while to answer
		shows = roundi(DisplayServer.screen_get_refresh_rate()) # -1 when the system doesn't say
	return clampi(shows * 2, FASTEST[0], maxi(FASTEST[1], shows))

# Some systems have no FAST. There the engine goes back to ON with the next picture, and from then on the menu offers only ON and OFF, as on a Mac. The file keeps FAST.
func stays_fast() -> void:
	if now.rhythm == 2 and DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_ENABLED and DisplayServer.get_name() != "headless":
		has_fast = false
		now.rhythm = 1
		does("limit")

# In every frame of a real game: fewer frames while the game waits, and without friends the screen may go dark as usual. The player's own limit is back in the first frame after the player has come back.
func rests() -> void:
	var most := limits()
	if waits():
		most = mini(most, IDLE) if most else IDLE
	if Engine.max_fps != most:
		Engine.max_fps = most
	var stays: bool = not waits() or arena.coop != null and not arena.coop.net.others().is_empty()
	if bright != stays: # only then, because some systems never say whether the screen stays on
		bright = stays
		DisplayServer.screen_set_keep_on(stays)

func start_values(of: Array) -> void:
	for what: String in of:
		change(what, ALL[what][1])

func does(what: String) -> void:
	match what:
		"rhythm":
			DisplayServer.window_set_vsync_mode([DisplayServer.VSYNC_DISABLED, DisplayServer.VSYNC_ENABLED, DisplayServer.VSYNC_MAILBOX][now.rhythm])
			Engine.max_fps = limits()
			get_tree().create_timer(0.5).timeout.connect(stays_fast)
		"limit": Engine.max_fps = limits()
		"lines", "gives", "crisp": arena.lines.starts_over()
		"full", "screen", "size": fits_screen()
		"shadows":
			for lamp: Variant in arena.bounce.lights:
				arena.shade(lamp)
		"fog":
			arena.air.volumetric_fog_enabled = now.fog > 0
			RenderingServer.environment_set_volumetric_fog_volume_size(64 if now.fog == 2 else 40, 64 if now.fog == 2 else 40)
		"reflections": arena.reflections.shows(now.reflections > 0)
		"rain": arena.city.rain.amount = DROPS[now.rain]
		"soft": arena.Reflections.Glare.calm.enabled = now.soft
		"glow": arena.air.glow_enabled = now.glow > 0
		"colours":
			for friend: Node3D in arena.coop.mates.values() if arena.coop else []: # the names over the friends' heads. A friend's clothes keep the colour until the next game
				friend.sign.modulate = Color(friend.look().color)
		"letters":
			arena.get_window().content_scale_factor = now.letters
			if arena.hud.is_node_ready():
				arena.hud.fit_sheet()
		"guns", "enemies", "around": Mixer.sets(what, now[what])
		"hush": arena.hud.is_loud()

# How much of the screen the game has right now, as `full` counts.
func mode() -> int:
	return {Window.MODE_FULLSCREEN: 1, Window.MODE_EXCLUSIVE_FULLSCREEN: 2}.get(arena.get_window().mode, 0)

# The screen the player has chosen, or the screen the game is on when that one is gone.
func goes_to() -> int:
	return now.screen if now.screen in range(DisplayServer.get_screen_count()) else arena.get_window().current_screen

func fits_screen() -> void:
	var window := arena.get_window()
	var on := goes_to()
	if window.current_screen != on: # a window that fills one screen can't move to another
		window.mode = Window.MODE_WINDOWED
		window.current_screen = on
	var wants: int = [Window.MODE_WINDOWED, Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN][now.full]
	if window.mode != wants:
		window.mode = wants
		get_tree().create_timer(1.5).timeout.connect(fits_window) # a Mac takes a second to leave the full screen, and gives the window a height of the Mac's own
	fits_window()

func fits_window() -> void:
	var window := arena.get_window()
	if now.full == 0 and window.mode == Window.MODE_WINDOWED and choices("size").has(now.size) and window.size != measures():
		window.size = measures()
		window.move_to_center()

# How many dots the window has. Every size but the first is what the player has chosen, dot for dot.
func measures() -> Vector2i:
	return SIZES[now.size] if now.size > 0 or OS.get_name() == "macOS" else grows(DisplayServer.screen_get_scale(), DisplayServer.screen_get_usable_rect().size)

# The start size grows with the desktop, as far as the screen has room: on Windows and Linux 1440 x 900 dots are half as big on a desktop enlarged to 200%, and so was every letter.
static func grows(scale: float, room: Vector2i) -> Vector2i:
	var fits := Vector2(room) / Vector2(SIZES[0]) * 0.9 # the engine puts what is in the window in the middle of the room, and the title bar needs half of the rest
	return Vector2i(Vector2(SIZES[0]) * clampf(minf(fits.x, fits.y), 1.0, maxf(scale, 1.0)))
