extends RefCounted
# How many lines the 3D view is drawn with, before the picture is stretched to the size of the window (the text stays sharp). Usually MOST. When the screen gets
# fewer frames than the screen can show, and the graphics chip is the reason, there are a few lines fewer for a while: nobody sees 100 lines less in a crowded
# fight, but everybody feels a game that jerks. Changing the lines costs nothing.

const MOST := 1200.0
const LEAST := 720.0
const KEEPS := 120.0 # frames a second that the view gives lines away for. On a faster screen more frames are a gift, never paid for with a blurred picture
const LOOKS := 40 # frames from one look to the next
const BUSY := 0.8 # the chip is the reason if the chip draws for this share of the time that a frame has. On a quiet screen the chip works slowly to save power, so that alone says nothing

var arena: Node3D
var lines := MOST
var fixed := false # for measuring and for pictures (film.mjs)
var takes := 0.0 # milliseconds the chip needs, lately
var frames := 0
var since := 0
var well := 0 # looks in a row without a fault
var patience := 8 # and how many there have to be before there are more lines. More each time that was too early

func _init(from: Node3D) -> void:
	arena = from

func fit() -> void:
	arena.get_window().scaling_3d_scale = minf(1, lines / arena.get_window().size.y)

func step() -> void:
	if fixed or DisplayServer.get_name() == "headless":
		return
	var view: RID = arena.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	takes = lerpf(takes, RenderingServer.viewport_get_measured_render_time_gpu(view), 0.1)
	frames += 1
	if frames < LOOKS:
		return
	var now := Time.get_ticks_usec()
	var came := frames * 1e6 / (now - since) # a second
	var wants := clampf(DisplayServer.screen_get_refresh_rate(), 60.0, KEEPS)
	frames = 0
	since = now
	if came < wants * 0.96 and came > 15 and takes > 1000 / wants * BUSY and lines > LEAST: # slower than 15 is the game loading
		patience = mini(patience * 2, 60) if well < 6 and lines < MOST else 8
		lines = maxf(lines * clampf(sqrt(1000 / wants * BUSY / takes), 0.85, 0.96), LEAST)
		well = 0
		fit()
	elif came < wants * 0.96:
		well = 0
	else:
		well += 1
		if well >= patience and lines < MOST:
			lines = minf(lines * 1.04, MOST)
			well = 0
			fit()
