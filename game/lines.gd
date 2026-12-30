extends RefCounted
# How many lines the 3D view is drawn with, before the picture is stretched to the size of the window (the text stays sharp). Usually as many as the player has chosen (`most`). When the screen gets
# fewer frames than the screen can show, and the graphics chip is the reason, there are a few lines fewer for a while: nobody sees 100 lines less in a crowded
# fight, but everybody feels a game that jerks. Changing the lines costs nothing.
# With UPSCALING on SHARP (`crisp`) the view has exactly half the lines of the window, if that is near what the player has chosen, and each dot becomes two by two dots of the
# screen with hard edges, instead of being smeared a little (issue 86). At any other size hard dots would be of different widths, so then the picture is stretched softly.

const Settings := preload("res://game/settings.gd")
const LEAST := 0.6 # of the lines the player has chosen
const KEEPS := 120.0 # frames a second that the view gives lines away for. On a faster screen more frames are a gift, never paid for with a blurred picture
const LOOKS := 40 # frames from one look to the next
const SETTLES := 1.0 # seconds after the player has come back to the game that say nothing: the window is still on the way to the screen
const BUSY := 0.8 # the chip is the reason if the chip draws for this share of the time that a frame has. On a quiet screen the chip works slowly to save power, so that alone says nothing
const CLIMBS := 1.08 # times as many lines, one step on the way back up
const SOON := 3 # looks without a fault, a second, until the next step up when the chip has time to spare

const HALF := [0.7, 1.05] # half the window's lines may be so many times the lines the player has chosen, and hardly more, because more lines cost frames

var arena: Node3D
var lines := chosen()
var fixed := false # for measuring and for pictures (film.mjs)
var takes := 0.0 # milliseconds the chip needs, lately
var frames := 0
var since := 0 # when the first of the frames came, in microseconds
var away := false # the player is in another app, or the game is covered
var well := 0 # looks in a row without a fault
var patience := 8 # and how many there have to be before there are more lines, if the chip is nearly busy. More each time that was too early

func _init(from: Node3D) -> void:
	arena = from

static func chosen() -> float:
	return Settings.now.get("lines", Settings.ALL.lines[1])

func most() -> float:
	return near(chosen())

# How many lines the view gets for a number that the player chooses.
func near(wanted: float) -> float:
	var half := arena.get_window().size.y / 2.0 if arena.is_inside_tree() else 0.0
	return half if Settings.now.get("crisp", false) and half >= wanted * HALF[0] and half <= wanted * HALF[1] else wanted

# Whether each dot of the view is exactly two by two dots of the screen right now.
func is_hard() -> bool:
	return Settings.now.get("crisp", false) and is_equal_approx(lines, arena.get_window().size.y / 2.0)

# Whether the player sees the game. Few frames come while nobody does, whatever the graphics chip could do: after a look at another app the picture was blurred (#55).
func is_seen() -> bool:
	return arena.get_window().has_focus() and DisplayServer.window_can_draw()

# All lines at once, and everything learned before is forgotten.
func starts_over() -> void:
	lines = most()
	well = 0
	patience = 8
	takes = 0.0
	frames = 0
	since = Time.get_ticks_usec() + int(SETTLES * 1e6)
	fit()

# With a new size of the window half of the window is something else, so the view starts with all lines again.
func resized() -> void:
	if Settings.now.get("crisp", false):
		lines = most()
	fit()

func fit() -> void:
	var view := arena.get_window()
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST if is_hard() else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = 0.5 if is_hard() else minf(1, lines / view.size.y)

func step() -> void:
	if fixed or not Settings.now.gives:
		return
	if away != not is_seen():
		away = not away
		starts_over()
	if away or Time.get_ticks_usec() < since or DisplayServer.get_name() == "headless":
		return
	var view: RID = arena.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	takes = lerpf(takes, RenderingServer.viewport_get_measured_render_time_gpu(view), 0.1)
	frames += 1
	if frames < LOOKS:
		return
	var now := Time.get_ticks_usec()
	var wants := clampf(DisplayServer.screen_get_refresh_rate(), 60.0, KEEPS)
	learns(frames * 1e6 / (now - since), minf(wants, Engine.max_fps) if Engine.max_fps else wants)
	frames = 0
	since = now

# came: frames a second, wants: how many the screen can show.
func learns(came: float, wants: float) -> void:
	if came < wants * 0.96 and came > 15 and takes > 1000 / wants * BUSY and lines > most() * LEAST: # slower than 15 is the game loading
		patience = mini(patience * 2, 60) if well < 6 and lines < most() else 8
		lines = maxf(lines * clampf(sqrt(1000 / wants * BUSY / takes), 0.85, 0.96), most() * LEAST)
		well = 0
		fit()
	elif came < wants * 0.96:
		well = 0
	else:
		well += 1
		var spare := takes * pow(CLIMBS, 1.5) < 1000 / wants * BUSY # not everything that the chip does depends on the lines. Without this look the picture stayed blurred for two minutes after one heavy second (#55)
		if well >= (maxi(patience / 8, SOON) if spare else patience) and lines < most():
			lines = minf(lines * CLIMBS, most())
			well = 0
			fit()
