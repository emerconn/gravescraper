extends CanvasLayer
# What the player sees that isn't the world. The display is meant to happen to the player and not to look like an interface: the player's heart in the ribs, which
# is health and breath (chest.gd); the blood on the player's eyes and the veins in the eyes (eyes.gd); what's in the gun, in the
# lower right corner; and the heads of the zombies that are left, who hang over the top of the view and look down at the player. Things have tags, and the
# rest is scratched. What you don't need right now isn't there, and what's urgent gets in your face.
# Most of the display is drawn by hand in paint(). Sizes are for a screen 648 high; the display stretches from there.

const Console := preload("res://game/console.gd")
const Shop := preload("res://game/shop.gd")
const Guns := preload("res://game/guns.gd")
const Letters := preload("res://game/letters.gd")
const Version := preload("res://game/version.gd")
const Eyes := preload("res://game/eyes.gd")
const Chest := preload("res://game/chest.gd")
const Grave := preload("res://game/grave.gd")
const Signs := preload("res://game/signs.gd")
const Trials := preload("res://game/trials.gd")
const TrialPage := preload("res://game/trial_page.gd")
const MovePage := preload("res://game/move_page.gd")
const Lessons := preload("res://game/lessons.gd")
const BESIDE := 240.0 # how wide the text beside the menu may be; the tests check that everything fits
const FEW_TAGS := 5 # so many upgrades hang there with what each upgrade does. With more, only the names
const Settings := preload("res://game/settings.gd")
const Keys := preload("res://game/keys.gd")
const BONE := Color("e9e0c9")
const DIM_BONE := Color("9c947f")
const BLOOD := Color("b3130f")
const AMBER := Color("ffb347")
const ASH := Color("8f8d88")
const GLARING := Color("40ffe0") # a crosshair that nothing in the game looks like
const INK := Color(0.035, 0.04, 0.04, 0.82)
const REPAINT := 1.0 / 32
const SIZES := [14, 17, 20, 24, 30, 38, 48, 64, 84] # text only comes in the sizes of this list, so warmup.gd can prepare the letters
const LEGEND := [["WASD", "move"], ["SHIFT", "sprint"], ["CLICK", "shoot"], ["RIGHT", "aim"], ["R", "reload"], ["SPACE", "jump"], ["C", "dodge"], ["V", "hit"], ["Q E", "lean"], ["1 2", "guns"], ["3 4", "pockets"], ["F", "buy"]]
const PAPER := Color("d6c79c")
const WRITING := Color("2b1c12") # on paper
const FOLDS := 480.0 # no line on a paper tag is wider than this number, or there'd be no room for the tag beside the heart and the gun
const LOOK_DOWN := 30 # the most heads of zombies left that the player sees
const READS := {starts = 1.8, letter = 0.08, least = 3.0, most = 6.0, title = 4.6, hurry = 0.7} # seconds an announcement stays: depends on how much there is to read, with zombies after the player. title: a floor or a boss. hurry: the share of the seconds when another announcement waits
const FALLS := 0.35 # and until the next announcement takes the place
const HUSHED := 0.35 # of the volume, while the player is in another app
const LESSON := 1.5 # what teaches you something waits so long after that

var heavy := Letters.heavy
var plain := Letters.plain
var sheet := SubViewport.new() # most of the display is painted on this sheet, only every REPAINT seconds: painting all of the display every frame took a quarter of the frame
var slate := Control.new() # what lies on the sheet
var glass := Control.new() # what can't wait, straight on the screen: anything that moves with the view
var ink := slate # whichever of the two is being painted
var lettered := 0.0 # how sharp the letters were made
var painted := 0.0 # when the sheet was last painted
var step_was := 0
var eyes := Eyes.new()
var chest := Chest.new()
var cans := {} # soda: seconds since the player drank the can, or below 0 since the player lost the can
var grave: Grave # the menu
static var elsewhere := false # the player is in another app, also when a friend starts the next game meanwhile
var pulse := 0.0: # 1 at every heartbeat
	set(to):
		if to >= 1 and pulse < 0.7:
			eyes.thump()
			beaten = 0.0
		pulse = to
var beaten := 0.0 # seconds since the last one
var dread := 0.0 # how bad things look for the player, 0-1
var shows := {} # what's on the screen: how clearly, 0-1
var health_was := 100
var hurt_for := 9.0 # seconds since that changed
var watchers: Array[Dictionary] = [] # the heads of the zombies that are left
var floor_for := 9.0 # seconds on this floor
var killed_for := 9.0 # seconds since there was one less
var breathed := 0.0
var ago := 0.0 # seconds since the sheet was last painted
var goal_text := "" # what this floor wants from the player, if the goal isn't only killing everybody
var goal_share := 0.0
var signs := Signs.new(self) # which tag and which arrow you see, and where
var asked: String: # what that tag says
	get: return signs.said
var asked_for := 0.0
var gun_was := "" # what you had in your hands,
var gun_for := 0.0 # for how long,
var shots := 0 # how much was in the gun
var fired := 0.0 # and 1 right after a shot
var arena: Node3D
var paused := true
var time := 0.0
var floor_shown := 0
var earned := 0 # money made just now, all together
var earned_for := 9.0
var dust := 0 # money that a kill would have been worth, on a floor that pays no more
var dust_for := 9.0
var made_was := 0
var marker := 0.0
var marker_head := false
var banner := ""
var banner_time := 9.0
var banner_stays := 3.0 # until the announcement falls apart
var waiting: Array[String] = [] # what's announced after that
var lessons: Array[Dictionary] = [] # and lessons that can wait until there's time to read
var fps := Label.new()
var slowest := 0.0 # longest frame since the counter last changed
var fps_time := 0.0
var fps_frames := 0
var version := Label.new() # which version this is, at the bottom, always (the user: for a friend who plays another version, and for every screenshot of a bug)
var show_fps := Button.new()
var output := Button.new()
var invite := Button.new() # brings a friend into your tower
var invited := 0.0 # seconds in which the button says that the code is copied
var told := "" # why the player plays alone again, for the player in the grave,
var told_for := 0.0 # and for how many seconds
var console := Console.new()
var trials: TrialPage # the things to try, or null in an app from a store
var moves := MovePage.new() # how to play
static var config := Settings.file
var settings: Settings # everything the player can set but the four sliders below
var keep_best: Callable # saves the best result
var outs := [] # the floors you've rung the bell on and got out from (collapse.gd), over all your games
var keep_out: Callable
var learn: Callable # and that you've done this once more
var did_at := {} # when the player did each move last in this game, in ms
var known := {} # how often you've done something the tags explain, over all your games
var sensitivity := HSlider.new() # multiplies the player's base sensitivity
var movement := HSlider.new() # how much of your body's movement the view follows, 0-1
var volume := HSlider.new() # of everything, 0-1
var brightness := HSlider.new() # how light the dark is, 0-1. The slider leaves bright places alone
var arrow := Node2D.new() # claw marks towards whatever just hit you

func _ready() -> void:
	arena = console.arena
	signs.arena = arena
	signs.me = arena.player
	Letters.use()
	console.theme = Theme.new()
	console.theme.default_font = Letters.usual
	var shown := TextureRect.new()
	for c: Control in [eyes, shown, chest, glass, fps, slate]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		(sheet if c == slate else self).add_child(c)
		if c != chest:
			c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.transparent_bg = true
	sheet.disable_3d = true
	sheet.size_2d_override_stretch = true
	sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(sheet)
	shown.texture = sheet.get_texture()
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown.material = CanvasItemMaterial.new()
	shown.material.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA # what's half see-through has been darkened once already
	slate.draw.connect(paint)
	glass.draw.connect(paint_glass)
	get_viewport().size_changed.connect(fit_sheet)
	fit_sheet()
	arrow.draw.connect(func() -> void:
		for claw in 3: # three slashes, thick in the middle
			var points := PackedVector2Array()
			var bow: float = [0.34, 0.5, 0.28][claw]
			for k in 18:
				var t := k / 8.0 if k < 9 else (17 - k) / 8.0
				points.append(Vector2.from_angle(lerpf(-bow, bow, t) - PI / 2 + claw * 0.06) * (132 + claw * 21 + (2 + sin(t * PI) * 13 if k < 9 else 0.0) + hash(mini(k, 17 - k) * 7 + claw) % 3))
			arrow.draw_colored_polygon(points, Color("e01a14")))
	arrow.modulate.a = 0
	add_child(arrow)
	fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fps.add_theme_font_override("font", plain)
	fps.add_theme_font_size_override("font_size", 17)
	fps.add_theme_constant_override("outline_size", 5)
	fps.add_theme_color_override("font_outline_color", INK)
	fps.modulate = DIM_BONE
	fps.offset_top = 3
	version.text = "TOWER %d   %s" % [arena.tower_seed, Version.text()] # one line in the middle (the user: both numbers for every screenshot of a bug)
	version.mouse_filter = Control.MOUSE_FILTER_IGNORE
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version.add_theme_font_override("font", plain)
	version.add_theme_font_size_override("font_size", 14)
	version.modulate = Color(0.78, 0.78, 0.78, 0.6)
	add_child(version)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 3)
	remember()
	if Version.tries():
		trials = TrialPage.new()
		trials.arena = arena
		add_child(trials)
	moves.arena = arena
	add_child(moves)
	add_child(console)
	console.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 24)
	if arena.need_mouse:
		lie_down()
		if arena.playing: # you've started again
			if not Trials.goes(): # a lesson or something to try begins at once
				grave.climb()
		else:
			grave.open("menu")

# The place you see before you start, when you pause and when you're dead.
func lie_down() -> void:
	if not grave:
		grave = Grave.new(arena, self)
		add_child(grave)

func fit_sheet() -> void:
	sheet.size = get_window().size.max(Vector2i.ONE * 2) # as sharp as the screen
	sheet.size_2d_override = Vector2i(get_viewport().get_visible_rect().size.max(Vector2.ONE * 2))
	painted = -9.0
	signs.fixed = false
	make_letters()

# The settings, as the player left the settings. The sliders that the player sees are in the grave.
# The brightness slider has been let go: working all colours out again (film.gd) takes a moment, so not for every step of the slider.
func light_rests(at: float) -> void:
	if brightness.value == at:
		arena.city.film.sees(arena.air.tonemap_agx_contrast)

func remember() -> void:
	Settings.load_all()
	Keys.load_all()
	Keys.bind_all()
	settings = Settings.new(arena)
	add_child(settings)
	for of: Array in [[sensitivity, "mouse", "sensitivity", 0.1, 3.0], [movement, "view", "movement", 0.0, 1.0], [volume, "sound", "volume", 0.0, 1.0], [brightness, "video", "brightness", 0.0, 1.0]]:
		var slider: HSlider = of[0]
		slider.min_value = of[3]
		slider.max_value = of[4]
		slider.step = 0.1 if slider not in [volume, brightness] else 0.05
		slider.value = Settings.read(of[1], of[2], 1.0 if slider != brightness else 0.5)
		slider.value_changed.connect(func(v: float) -> void:
			config.set_value(of[1], of[2], v)
			Settings.saves())
	is_loud()
	volume.value_changed.connect(func(_v: float) -> void: is_loud())
	var light := func(v: float) -> void: arena.air.tonemap_agx_contrast = arena.city.Film.contrast(v)
	light.call(brightness.value)
	arena.city.film.sees(arena.air.tonemap_agx_contrast)
	brightness.value_changed.connect(light)
	brightness.value_changed.connect(func(v: float) -> void: get_tree().create_timer(0.4).timeout.connect(light_rests.bind(v)))
	output.toggle_mode = true
	output.button_pressed = Settings.read("sound", "headphones", false)
	arena.Sfx.output(output.button_pressed)
	output.toggled.connect(func(phones: bool) -> void:
		arena.Sfx.output(phones)
		config.set_value("sound", "headphones", phones)
		Settings.saves())
	show_fps.toggle_mode = true
	fps.visible = Settings.read("video", "fps", false)
	show_fps.button_pressed = fps.visible
	show_fps.toggled.connect(func(on: bool) -> void:
		fps.visible = on
		config.set_value("video", "fps", on)
		Settings.saves())
	invite.pressed.connect(func() -> void: arena.invite())
	for c: Control in [sensitivity, movement, volume, brightness, show_fps, output, invite]:
		c.hide()
		add_child(c)
	arena.best = maxi(arena.best, Settings.read("score", "best", 0))
	for what: String in config.get_section_keys("learnt") if config.has_section("learnt") else PackedStringArray():
		known[what] = Settings.read("learnt", what, 0)
	learn = func(what: String) -> void:
		did_at[what] = Time.get_ticks_msec()
		known[what] = learnt(what) + 1
		if known[what] < 12 and DisplayServer.get_name() != "headless": # by then you do. And the tests all share one file
			config.set_value("learnt", what, known[what])
			Settings.saves()
	outs = Settings.read("score", "outs", []).filter(func(n: Variant) -> bool: return n is int and n > 0)
	keep_out = func(from: int) -> void: # a stone for each time you got out of there
		outs.append(from)
		if Trials.helps(): # the console brought the player there
			return
		config.set_value("score", "outs", outs)
		Settings.saves()
	keep_best = func() -> void:
		if arena.best > Settings.read("score", "best", 0) and not Trials.helps():
			config.set_value("score", "best", arena.best)
			Settings.saves()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		elsewhere = what == NOTIFICATION_APPLICATION_FOCUS_OUT
		Keys.learn_names() # the player may come back with another keyboard
		is_loud()

# The game's icon jumps in the Dock, or the button lights up in the taskbar, until the player is back. Only while the player is in another app, and never for a test or a picture.
func calls() -> bool:
	if not elsewhere or not arena.need_mouse:
		return false
	get_window().request_attention()
	return true

# How loud everything is, and much quieter while the player is in another app.
func is_loud() -> void:
	var v: float = volume.value * (HUSHED if elsewhere and Settings.now.hush else 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v * v, 0.00001))) # squared, because ears work that way

# The player has done one of the moves of the page MOVES (lessons.gd). Only the first time is written down.
func did(what: String) -> void:
	did_at[what] = Time.get_ticks_msec()
	if learnt(what) == 0:
		learn.call(what)

# A door, a pane or a crate has broken. The player did that if the player has just shot or struck.
func broke() -> void:
	if arena.player.cooldown > -0.4 or arena.player.swing > 0:
		did("breaks")

# A tag tells you about something the first few times, and then you know.
func learnt(what: String) -> int:
	return known.get(what, 0)

# The FPS counter changes twice a second. The slowest frame shows hitches that the average hides.
func _process(delta: float) -> void:
	invited -= delta
	told_for -= delta
	fps_frames += 1
	fps_time += delta
	slowest = maxf(slowest, delta)
	if fps_time >= 0.5:
		fps.text = "%d FPS   slowest frame %d ms" % [roundi(fps_frames / fps_time), roundi(slowest * 1000)]
		fps_frames = 0
		fps_time = 0.0
		slowest = 0.0
	time += delta
	if get_tree().paused:
		return
	banner_time += delta
	if waiting and banner_time > banner_stays + FALLS:
		slams(waiting.pop_front())
	pulse = move_toward(pulse, 0, delta * 2.6)
	marker = move_toward(marker, 0, delta * 6)
	if dust_for < 0.12 and dust_for + delta >= 0.12 and earned_for + delta >= 1.5:
		arena.play("money_dust", null, randf_range(0.81, 1.22))
	for t: String in ["beaten", "hurt_for", "killed_for", "floor_for", "earned_for", "dust_for", "asked_for"]:
		set(t, get(t) + delta)

# Makes every letter in every size used. Drawing letters without this function sends the whole sheet of letters to the graphics
# chip again for each new one, which took four seconds of loading.
func make_letters() -> void:
	var writer := TextServerManager.get_primary_interface()
	var over := get_viewport().get_oversampling()
	if is_equal_approx(over, lettered):
		return
	if lettered == 0: # the signs in the world: the same sizes on any screen
		for size: int in [32, 40, 48]:
			for outline: int in [0, 10, 12, 24]:
				writer.font_render_range(Letters.signs.get_rids()[0], Vector2i(size, outline), 32, 126)
	lettered = over
	for f: Font in [heavy, plain]:
		var rid: RID = f.get_rids()[0]
		writer.font_set_oversampling(rid, over)
		for size: int in SIZES if f == heavy else SIZES.slice(0, 5):
			for outline: int in outlines(f):
				writer.font_render_range(rid, Vector2i(roundi(size * over), roundi(outline * over)), 33, 126)

func outlines(f: Font) -> Array:
	return [0, 6] if f == heavy else [0, 5]

# All letters, for warmup.gd. Everything else drawn on the screen as well.
func letters() -> Control:
	var all := Control.new()
	var text := ""
	for i in range(33, 127):
		text += char(i)
	all.draw.connect(func() -> void:
		var faint := Color(1, 1, 1, 0.01)
		all.draw_rect(Rect2(0, 0, 2, 2), faint)
		all.draw_rect(Rect2(0, 0, 9, 9), faint, false, 1.0)
		all.draw_line(Vector2.ZERO, Vector2(3, 5), faint, 2.0)
		all.draw_line(Vector2.ZERO, Vector2(3, 5), faint)
		all.draw_circle(Vector2(2, 2), 2, faint)
		all.draw_arc(Vector2(5, 5), 4, 0, 3, 8, faint, 2.0)
		all.draw_colored_polygon([Vector2.ZERO, Vector2(3, 0), Vector2(0, 3)], faint)
		for f: Font in [heavy, plain]:
			for size: int in SIZES if f == heavy else SIZES.slice(0, 5):
				for outline: int in outlines(f):
					if outline:
						all.draw_string_outline(f, Vector2(0, 90), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, 0.01))
				all.draw_string(f, Vector2(0, 90), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 1, 1, 0.01)))
	eyes.land(Vector2(eyes.wide / 2, 0), 0.01, 0.1) # too thin to see
	eyes.dab()
	all.tree_exited.connect(eyes.wipe)
	return all

# How badly hurt you look, 0-1. Nothing until a quarter is gone, then faster and faster.
func damage() -> float:
	return pow(clampf((0.8 - float(arena.player.health) / arena.player.max_health) / 0.8, 0, 1), 1.8)

func refresh(from: Node3D, is_paused: bool) -> void:
	arena = from
	paused = is_paused
	var p = arena.player
	if floor_shown != arena.wave:
		floor_shown = arena.wave
		killed_for = 0
		floor_for = 0
		goal("")
	if arena.made > made_was: # in money, or the number wouldn't fit what the player has then
		earned = arena.made - made_was + (earned if earned_for < 1.1 else 0)
		earned_for = 0
	made_was = arena.made
	if p.health != health_was:
		hurt_for = 0
		health_was = p.health
	var share := clampf(float(p.health) / p.max_health, 0, 1)
	var bad := 1.0 if arena.over else 0.42 if p.down or p.last.how in ["falls", "hangs"] else damage() # down, you still want to see what you shoot at
	var delta := get_process_delta_time()
	# What the player's heart does when the player can't hear the heart, because nothing has happened to the player yet.
	dread = move_toward(dread, maxf(bad, arena.danger.level * 0.55) if not arena.over else 1.0, delta * 0.6)
	if beaten > lerpf(1.25, 0.5, dread) and dread > 0.12 and not get_tree().paused:
		pulse = 1
	eyes.wash = arena.city.pours * (1 - arena.dry)
	if arena.city.now.snow > 0.2 and not get_tree().paused: # your breath freezes in front of you
		breathed += delta * (1 + p.strain * 1.6)
		if breathed > 3.0:
			breathed = 0
			eyes.breathe_out(arena.city.now.snow * (0.45 + 0.55 * p.strain))
	var away := lie()
	if arena.over and away: # down there you have to read your own headstone
		bad = 0.0
		dread = minf(dread, 0.15)
	eyes.rinse = arena.over and away or p.last.how != "" and p.last.t > 1.0 # and while zombies drag the player, the player has to see the zombies
	eyes.show_state(bad if not paused else 0.0, clampf(dread * 0.6 - 0.12, 0, 0.45) if not paused else 0.0)
	eyes.visible = eyes.visible and (not away or arena.over)
	arrow.visible = not away
	if not arena.loaded: # drawn once before anyone looks, or the first blood and the first heartbeat take a whole frame
		eyes.show_state(0.01, 0.01)
		eyes.dab() # and what dries the blood
	var hidden: bool = p.suit != null or paused or arena.over or away or is_quiet()
	var heart := see("heart", not hidden and (share < 0.7 or hurt_for < 4 or dread > 0.3 or p.down), delta)
	var ribs := see("ribs", not hidden and p.stamina < 0.98, delta)
	chest.position = Vector2(104, ink.size.y - 92)
	chest.show_state(share, p.stamina, p.winded, clampf(maxf(bad, dread * 0.7), 0, 1), pulse, heart if arena.loaded else 0.02, ribs if arena.loaded else 0.02, delta)
	if not visible:
		return
	glass.queue_redraw()
	# At 120 frames a second every other frame also has a physics step. The sheet goes with the frames that don't.
	var stepped := step_was != Engine.get_physics_frames()
	step_was = Engine.get_physics_frames()
	ago = time - painted
	if ago > REPAINT * 1.6 or ago > REPAINT and not stepped or ago < 0:
		painted = time
		if not paused and not arena.over and arena.wave > 0:
			signs.step(clampf(ago, 0, 0.1))
			school()
		slate.queue_redraw()
		sheet.render_target_update_mode = SubViewport.UPDATE_ONCE

# Whether HOW TO PLAY or the page with the things to try is open, which needs the mouse.
func asks() -> bool:
	return moves.visible or trials != null and trials.visible

# Puts you in your grave and gets you out again. Returns whether you're there now.
func lie() -> bool:
	if arena.over and not grave and DisplayServer.get_name() != "headless":
		lie_down()
	if not grave:
		return false
	var where := "out" if arena.over and arena.collapse and arena.collapse.how == "out" else "death" if arena.over else "" if not paused else "pause" if arena.wave > 0 else "menu"
	if where:
		if where == "death" and grave.how != where:
			keep_best.call()
		grave.open(where)
	elif grave.how == "menu":
		grave.climb()
	elif grave.how:
		grave.shut()
	return grave.eye.current

# How clearly something is there: what you need comes at once, and what you don't fades away.
func see(what: String, need: bool, delta: float) -> float:
	shows[what] = move_toward(shows.get(what, 0.0), float(need), delta * (6.0 if need else 1.6))
	return shows[what]

# For a floor that wants something else from the player than killing everybody. share: how far the player is, 0-1. "" when the goal is over.
func goal(what: String, share := 0.0) -> void:
	goal_text = what
	goal_share = clampf(share, 0, 1)

func is_full() -> bool:
	return settings.mode() > 0

func friends() -> String:
	if not arena.coop:
		return "PLAY WITH FRIENDS"
	if invited > 0:
		return "COPIED. SEND THE CODE"
	var c = arena.coop
	if c.Net.Host.us and c.Net.Host.us.asks:
		return "ASKING THE ROUTER"
	if not c.net.is_in():
		return "LOOKING FOR THE HOST"
	return "COPY THE CODE AGAIN" # who is here stands on the headstones (lobby.gd)

# Under that button: a friend's code, or why the last code didn't work, or why only friends at home can join.
func joins() -> String:
	if not arena.coop:
		return told if told_for > 0 else "JOIN WITH A COPIED CODE"
	if arena.coop.net.has_relay():
		return "OVER A RELAY: BOTH ROUTERS ARE STRICT"
	var why := shut_out()
	return "HOME ONLY: " + why[1].to_upper() if why else "" # one line, or the text runs into the button above

# Why nobody gets in from the internet, and what helps. [] if friends can, or while the router is still being asked.
func shut_out() -> Array:
	var Host = arena.Net.Host
	if not Host.us or Host.us.asks or Host.us.lets_in():
		return []
	return {none = ["No router answers", "Turn on UPnP"], off = ["The router says no", "Turn on UPnP"], shared = ["Your provider gives several homes one address", "Let a friend host"]}.get(Host.Door.why, [])

# News for a player who may be in the grave, where no announcement can be read.
func tells(text: String) -> void:
	announce(text)
	told = text.get_slice("\n", 0)
	told_for = 12.0

func hit_marker(head: bool) -> void:
	marker = 1
	marker_head = head

func hurt_flash(angle: float) -> void:
	arrow.position = ink.size / 2
	arrow.rotation = angle
	arrow.modulate.a = 1
	create_tween().tween_property(arrow, "modulate:a", 0.0, 0.5).set_delay(0.3)
	if not arena.player.suit: # in the iron coffin there's glass before the player's eyes
		eyes.splash(Vector2.UP.rotated(angle), clampf((health_was - arena.player.health) / 40.0, 0.2, 1))

# now: the text is about a danger, or a new floor, and doesn't wait until the player has read the last text.
func announce(text: String, now := false) -> void:
	if now or banner_time > banner_stays + FALLS:
		if now:
			waiting.clear()
		slams(text)
	elif text != banner and text not in waiting:
		waiting.append(text)
		if waiting.size() > 3:
			waiting.pop_front()
		banner_stays = maxf(minf(banner_stays, reads(banner) * READS.hurry), banner_time)

func slams(text: String) -> void:
	banner = text
	banner_time = 0
	banner_stays = reads(text) * (READS.hurry if waiting else 1.0)

# Long enough to read the text twice (the user: the text was gone too quickly).
func reads(text: String) -> float:
	var long := clampf(READS.starts + READS.letter * text.length(), READS.least, READS.most)
	return maxf(long, READS.title) if text.begins_with("FLOOR") or text in arena.Boss.NAMES.values() else long

# What the player has to be told once, in all games together. The lesson waits until nobody's near and no tide is here or about to come. still: whether
# the lesson is still true by then. then: what else happens at that moment.
func teach(what: String, text: String, still: Callable, then := Callable()) -> void:
	if learnt(what) == 0 and lessons.all(func(l: Dictionary) -> bool: return l.what != what):
		lessons.append({what = what, text = text, still = still, then = then})

func school() -> void:
	if not lessons or signs.is_busy() or banner_time < banner_stays + LESSON or waiting:
		return
	var l: Dictionary = lessons.pop_front()
	if l.still.is_valid() and l.still.call():
		learn.call(l.what)
		announce(l.text)
		if l.then.is_valid():
			l.then.call()

# --- Drawing ---

# x is the left end, the middle or the right end, for -1, 0 and 1. y is the bottom of the letters. Returns the width.
func text(at: Vector2, what: String, size: int, color := BONE, align := -1, f: Font = heavy, outline := 6) -> float:
	var width := f.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	at.x -= width * (align + 1) / 2
	if outline:
		ink.draw_string_outline(f, at, what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0.02, 0.02, 0.02, 0.85 * color.a))
	ink.draw_string(f, at, what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return width

# The biggest of the given sizes that fits.
func fitting(what: String, wide: float, sizes: Array, f: Font = plain) -> int:
	for size: int in sizes:
		if f.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= wide:
			return size
	return sizes[-1]

# In as many lines as needed to be no wider than `wide`.
func folded(what: String, size: int, wide: float) -> Array[String]:
	var lines: Array[String] = [""]
	for word in what.split(" "):
		var longer := (lines[-1] + " " + word).lstrip(" ")
		if lines[-1] and plain.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > wide:
			lines.append(word)
		else:
			lines[-1] = longer
	return lines

# A torn strip.
func strip(area: Rect2, color := INK, torn := 7.0) -> void:
	var points := PackedVector2Array()
	var steps := maxi(int(area.size.x / 22), 3)
	for k in steps + 1:
		points.append(area.position + Vector2(area.size.x * k / steps, (hash(k * 7 + int(area.size.x)) % 100) / 100.0 * torn - torn / 2))
	points.append(area.position + Vector2(area.size.x + torn, area.size.y * 0.4))
	for k in range(steps, -1, -1):
		points.append(area.position + Vector2(area.size.x * k / steps, area.size.y + (hash(k * 13 + int(area.size.x)) % 100) / 100.0 * torn - torn / 2))
	points.append(area.position + Vector2(-torn, area.size.y * 0.6))
	ink.draw_colored_polygon(points, color)

# A tag: stiff old paper with the corners cut off, a little torn, dirty along the edges.
func paper(area: Rect2, color := PAPER, seed := 0) -> void:
	var cut := minf(area.size.y * 0.24, 22)
	var worn := func(k: int) -> Vector2: return Vector2(hash(k * 7 + seed) % 30 / 10.0, hash(k * 11 + seed) % 30 / 10.0) - Vector2(1.5, 1.5)
	var from := area.position
	var to := area.end
	var points := PackedVector2Array([Vector2(from.x + cut, from.y), Vector2(to.x - cut, from.y), Vector2(to.x, from.y + cut), Vector2(to.x, lerpf(from.y, to.y, 0.62)), Vector2(to.x - 1, to.y), Vector2(lerpf(from.x, to.x, 0.4), to.y), Vector2(from.x, to.y - 1), Vector2(from.x, from.y + cut)])
	for k in points.size():
		points[k] += worn.call(k)
	ink.draw_colored_polygon(points, color.darkened(0.42))
	for k in points.size():
		points[k] = points[k].move_toward(area.get_center(), 3.2)
	ink.draw_colored_polygon(points, color)
	for k in 3: # stains
		var at := from + Vector2(hash(k * 17 + seed) % 100, hash(k * 29 + seed) % 100) / 100 * (area.size - Vector2(30, 24)) + Vector2(15, 12)
		ink.draw_circle(at, 4 + hash(k + seed) % 6, Color(color.darkened(0.5), 0.16))

func key_width(what: String, size: int) -> float:
	return maxf(plain.get_string_size(Keys.cap(what), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 14, size + 10)

# A key, knocked out of bone: the player's own key for what the game calls F, SPACE and so on (keys.gd). Returns the key's width.
func key(at: Vector2, what: String, size := 17, seen := 1.0) -> float:
	var width := key_width(what, size)
	var high := size + 9.0
	var off := hash(what) % 3 - 1.0
	var shape := func(grow: float, down: float) -> PackedVector2Array:
		return PackedVector2Array([at + Vector2(1 - grow, off - grow + down), at + Vector2(width + grow, -grow + down), at + Vector2(width - 1 + grow, high + off + grow + down), at + Vector2(-grow, high - 1 + grow + down)])
	ink.draw_colored_polygon(shape.call(1.5, 2.5), Color(Color("1a0f0c"), seen * seen))
	ink.draw_colored_polygon(shape.call(0.0, 2.0), Color(Color("8a1712"), seen * seen))
	ink.draw_colored_polygon(shape.call(0.0, 0.0), Color(Color("dcd0b2"), seen))
	text(at + Vector2(width / 2, high - 6), Keys.cap(what), size, Color(WRITING, seen), 0, plain, 0)
	return width

# Nothing to read while the helicopter brings the player to the roof, or while the player falls in the iron coffin, but for the key that opens the door.
func is_quiet() -> bool:
	return arena.arrival != null and arena.arrival.hides_display() or arena.player.holds.has("rodeo") and not arena.player.holds.on.rodeo.says() or arena.player.suit != null and arena.player.suit.over.falls() and not arena.player.suit.over.says()

func paint_glass() -> void:
	if not arena or arena.over or paused or grave and grave.eye.current or is_quiet():
		return
	ink = glass
	signs.moving.clear()
	if arena.player.fall.armed():
		paint_cross()
	paint_earned()
	paint_dust()
	paint_banner()
	signs.reads_stands()
	if signs.goes: # after everything that the arrows must give way to
		point_at("arrow", signs.goes[1], signs.goes[0], signs.goes[2])
	if is_instance_valid(signs.friend):
		point_at("friend", signs.friend.global_position + Vector3.UP, "%s IS DOWN" % signs.friend.look().name, Color(Settings.tell("ff5a3a")))

func paint() -> void:
	if not arena or arena.over:
		return
	ink = slate
	signs.there.clear()
	if paused:
		if arena.wave > 0:
			paint_build()
	elif (not grave or not grave.eye.current) and not is_quiet():
		if arena.player.suit:
			paint_levers()
		else:
			paint_health()
			paint_sodas()
			paint_ammo()
			paint_side()
		paint_watchers()
		paint_floor()
		paint_money()
		paint_trial()
		arena.bets.paint(self)
		paint_boss()
		if not arena.player.last.how:
			paint_goal()
		if shows.get("heart", 0.0) > 0:
			signs.takes("heart", Rect2(chest.position - Vector2(50, 62), Vector2(100, 124)))
		if arena.player.holds.has("ride"):
			arena.player.holds.on.ride.paint(self)
		paint_prompt()

# How much is left, scratched beside your heart. Not there while you're well.
func paint_health() -> void:
	var p = arena.player
	var share: float = float(p.health) / p.max_health
	var seen := see("health", share < 0.5 or hurt_for < 2.5 and share < 1, ago)
	if seen > 0:
		var bad := damage()
		var at := Vector2(176, ink.size.y - 58) + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (bad * 1.4 + pulse * bad * 4)
		var wide := text(at, str(p.health), 64 if share < 0.3 else 48, Color(BONE.lerp(Color("ff3a26"), clampf(bad * 1.4 + pulse * 0.3, 0, 1)), seen))
		signs.takes("health", Rect2(at - Vector2(4, 48), Vector2(wide + 8, 54)))
	if p.shots.trophies and "trophies" in p.perks: # a line for each head, crossed out in fives
		var color := Color(Color(Shop.PERKS.trophies.color).lerp(BONE, 0.3), 0.85)
		for k in p.shots.trophies:
			var at := Vector2(178 + k * 7 + k / 5 * 8, ink.size.y - 30)
			if k % 5 == 4:
				ink.draw_line(at + Vector2(-32, -2), at + Vector2(3, -17), color, 3)
			else:
				ink.draw_line(at + Vector2(hash(k) % 3 - 1, 0), at + Vector2(hash(k * 3) % 3 - 1, -17), color, 3)

# What's in the gun, in the lower right corner, across from the heart: a round for each shot under the number, and small beside the number what's left.
# The ammo once hung from the gun on a paper tag, and the user found that weird.
func paint_ammo() -> void:
	if arena.player.graft2.how: # a brute's arm on each side, and the gun is put away
		return
	var p = arena.player
	var g: Dictionary = p.weapon()
	var s: Dictionary = g.stats
	var now := in_magazine()
	fired = fired * exp(-ago * 11)
	if g.id != gun_was:
		gun_was = g.id
		gun_for = 0.0
	elif g.ammo < shots:
		fired = 1.0
	shots = g.ammo
	gun_for += ago
	if g.has("away"): # the gun is in the machine, and not the player's until the player takes the gun out (the user)
		shows.ammo = 0.0
		return
	var seen := see("ammo", p.suit == null and not arena.soul.rides(), ago) # always, also while the player runs or has busy hands, or the player doesn't know how much ammo is left (the user). The iron coffin has gauges in the cabin
	if seen <= 0:
		return
	var low := runs_low()
	var right: float = ink.size.x - 20
	var at := Vector2(right, ink.size.y - 42) + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * low * (1.5 + pulse * 3)
	var bone := BONE.lerp(Color("ff3a26"), clampf(low * 1.3 + pulse * 0.3 * low, 0, 1))
	var known := lerpf(1.0, 0.5, smoothstep(3.0, 4.0, gun_for)) # the gun's name matters when the player has just got the gun out
	signs.takes("gun", Rect2(right - 194, ink.size.y - 122, 208, 116))
	text(Vector2(right, ink.size.y - 100), s.name, 17, Color(Color(s.glow).lerp(BONE, 0.55), seen * known), 1, plain, 5)
	if s.has("heat"):
		text(at, "TOO HOT" if p.reloading > 0 else "%d%%" % roundi(p.heat * 100), 48, Color(BONE.lerp(Color("ff6a1a"), p.heat), seen), 1)
		bar(right, p.heat, Color("ff6a1a"), seen)
	elif s.get("mode") == "swing":
		for k in 3: # what the blade has cut
			ink.draw_line(Vector2(right - 20 - k * 24, at.y), Vector2(right - 6 - k * 24, at.y - 38), Color(Color("b3160e"), seen), 5)
	else:
		if g.reserve or s.reserve:
			at.x -= text(at, str(g.reserve), 24, Color(BONE if g.reserve else Color("ff3a26"), 0.8 * seen), 1) + 14
		var hot: int = g.get("hot", 0)
		var wide := text(at + Vector2(0, -5 * fired), str(now), 64, Color(Color("ff7a22") if hot > 0 and now else bone, seen), 1)
		if now == 0 and g.reserve == 0: # crossed out
			ink.draw_line(at + Vector2(-wide - 6, -4), at + Vector2(6, -40), Color(Color("d0200f"), seen), 6)
		rounds(right, now, s.mag, hot, seen)

# A round for each shot, standing side by side like in a magazine, and a used round is only a shadow. Too many rounds are a bar.
func rounds(right: float, now: int, most: int, hot: int, seen: float) -> void:
	var each := minf(188.0 / most, 11.0)
	if each < 2.4:
		bar(right, float(now) / most, Color("c99a4a"), seen)
		return
	var black: int = arena.player.smith.black()
	var fat := maxf(each - 1.6, 1.4)
	var top: float = ink.size.y - 32
	for k in most:
		var x := right - (k + 1) * each + each - fat
		var there := k < now
		var color := Color("c99a4a") if there else Color(0.02, 0.02, 0.02)
		if there and k + 1 == black:
			color = Color("d0200f")
		elif there and now - k <= hot:
			color = Color("ff6a1a")
		ink.draw_rect(Rect2(x, top + 4, fat, 11), Color(color, (1.0 if there else 0.45) * seen))
		ink.draw_rect(Rect2(x + fat * 0.2, top, fat * 0.6, 4), Color(color.lightened(0.25) if there else color, (1.0 if there else 0.45) * seen)) # the round's tip

func bar(right: float, share: float, color: Color, seen: float) -> void:
	ink.draw_rect(Rect2(right - 188, ink.size.y - 32, 188, 12), Color(INK, INK.a * seen))
	ink.draw_rect(Rect2(right - 187 * share, ink.size.y - 31, 187 * share, 10), Color(color, seen))

# 0 with plenty in your gun, 1 with nothing.
func runs_low() -> float:
	var p = arena.player
	var g: Dictionary = p.weapon()
	if g.stats.has("heat"):
		return p.heat if p.heat > 0.6 else 0.0
	if g.stats.get("mode") == "swing" or g.has("away"):
		return 0.0
	return clampf(1 - float(g.ammo) / maxf(g.stats.mag * 0.3, 1.01), 0, 1)

# What's in the magazine, which fills up as you reload.
func in_magazine() -> int:
	var p = arena.player
	var g: Dictionary = p.weapon()
	if p.reloading <= 0:
		return g.ammo
	return int(mini(g.stats.mag, g.ammo + g.reserve) * (1 - clampf(p.reloading / p.reload_time, 0, 1)))

# The cans the player has drunk, in a row over the heart for as long as the cans work. A new can says what the can is, and lost cans drop away.
func paint_sodas() -> void:
	var at := Vector2(26, ink.size.y - 216)
	if cans:
		signs.takes("sodas", Rect2(at - Vector2(2, 2), Vector2(34 * cans.size() + 4, 42)))
	var newest: float = cans.values().filter(func(t: float) -> bool: return t >= 0).min() if cans.values().any(func(t: float) -> bool: return t >= 0) else 0.0
	for id: String in Shop.Soda.sold():
		var had: bool = cans.has(id) and cans[id] >= 0
		if id in arena.player.perks:
			if not had:
				cans[id] = 0.0
			cans[id] += ago
			var new: float = clampf(1 - (cans[id] - 3.5) / 0.6, 0, 1)
			var grown := 1 + 0.7 * maxf(1 - cans[id] * 3, 0)
			paint_can(at, id, grown, 1.0)
			if new > 0 and cans[id] - ago <= newest + 0.01:
				text(at + Vector2(0, -12), Shop.PERKS[id].name, 17, Color(Color(Shop.PERKS[id].color).lerp(BONE, 0.3), new), -1, plain, 5)
			at.x += 34
		elif cans.has(id):
			if had:
				cans[id] = -0.001
			cans[id] -= ago
			if cans[id] < -0.9:
				cans.erase(id)
				continue
			paint_can(at + Vector2(hash(id) % 9 * cans[id], 420 * cans[id] * cans[id]), id, 1.0, 1 + cans[id] / 0.9)
			at.x += 34

func paint_can(at: Vector2, id: String, big: float, seen: float) -> void:
	var size := Vector2(26, 36) * big
	var from := at + (Vector2(26, 36) - size) / 2
	var color := Color(Shop.PERKS[id].color).darkened(0.3)
	ink.draw_rect(Rect2(from - Vector2.ONE * 2, size + Vector2.ONE * 4), Color(0.04, 0.03, 0.03, 0.75 * seen))
	ink.draw_rect(Rect2(from + Vector2(0, size.y * 0.09), Vector2(size.x, size.y * 0.82)), Color(color, seen))
	ink.draw_rect(Rect2(from + Vector2(size.x * 0.1, size.y * 0.09), Vector2(size.x * 0.12, size.y * 0.82)), Color(color.lightened(0.35), seen))
	for y: float in [0.0, 0.91]:
		ink.draw_rect(Rect2(from + Vector2(size.x * 0.08, size.y * y), Vector2(size.x * 0.84, size.y * 0.09)), Color(Color("b8bcc0"), seen))
	var dot := size.x * 0.145
	for y in 5:
		for x in 5:
			if Shop.Soda.ART[id][y][x] == "#":
				ink.draw_rect(Rect2(from + Vector2(size.x * 0.14 + x * dot, size.y * 0.25 + y * dot), Vector2(dot, dot)), Color(Color("fff4dc"), seen))

# --- The zombies that are left ---

# The heads hang over the top of the view and look down at the player, as over the edge of a grave: one head for each zombie. A zombie with shut eyes is still in the
# ground. Kill a zombie, and a head falls. The heads lean in when the fight gets bad, and the last few heads are big.
func paint_watchers() -> void:
	var left := clampi(arena.alive + arena.still_to_come() - arena.debt.unnoticed(), 0, 99)
	var rush = arena.rush
	var ahead: Vector3 = arena.player.basis.inverse() * rush.heeds # the heads hang between the player and the world, looking at the player. The heads turn round for what comes from the world
	var looks: float = (PI - absf(atan2(ahead.x, -ahead.z))) * (1.0 if ahead.x >= 0 else -1.0) * float(rush.looks > 0)
	var rings: float = rush.bell.angle if rush.bell and rush.bell.left > 0 else 0.0
	var there := watchers.filter(func(w: Dictionary) -> bool: return w.falls < 0)
	for k in mini(left - there.size(), 5): # a few in each frame: a floor with forty enemies took 6 ms to find room for all heads
		var w := {at = free_spot(there), falls = -1.0, down = 0.0, seed = randi() % 1000, turn = 0.0, spins = randf_range(-5, 5)}
		watchers.append(w)
		there.append(w)
	if there.size() > left:
		killed_for = 0
	while there.size() > left: # one head of the zombies that are awake
		var gone: Dictionary = there.pop_at(randi() % clampi(arena.alive + there.size() - left, 1, there.size()))
		gone.falls = 0.0
	watchers = watchers.filter(func(w: Dictionary) -> bool: return w.falls < 0.75)
	if watchers.is_empty():
		return
	var near := clampf(maxf(maxf(arena.danger.level * 1.3, 1.5 - killed_for * 0.35), 0.85 if left <= 3 and goal_text == "" or rush.heed > 0 or rings else 0.0), 0.34, 1)
	shows.watch = move_toward(shows.get("watch", 0.0), near, ago * 2)
	var close: float = shows.watch
	var boss: bool = is_instance_valid(arena.boss) and arena.boss.health > 0
	var big := lerpf(2.1, 1.35, clampf((left - 1) / 7.0, 0, 1) if goal_text == "" else 1.0) * (0.8 if left > 20 else 1.0) if not boss else 1.0 # a few heads mean nothing where the zombies never stop coming, and big heads would hang into what the player has to do there
	var reach := clampf(50 + left * 12.0, 70, minf(350, ink.size.x * 0.32))
	make_room(there.slice(0, LOOK_DOWN), 21 * big / reach, 1 - exp(-ago * 7))
	var middle := ink.size.x / 2
	signs.takes("watchers", Rect2(middle - reach, 0, reach * 2, 60))
	# The dark that the heads come out of.
	var black := Color(0.01, 0.015, 0.015, 0.8 * close)
	var none := Color(black, 0)
	ink.draw_polygon(PackedVector2Array([Vector2(middle - reach - 90, 0), Vector2(middle + reach + 90, 0), Vector2(middle + reach, 40 * big * close), Vector2(middle - reach, 40 * big * close)]), PackedColorArray([black, black, none, none]))
	var i := 0
	for w in watchers:
		var awake: bool = i < arena.alive or rush.looks > 0 # then even the zombies in the ground have heard the noise
		i += int(w.falls < 0)
		if w.falls < 0 and i > LOOK_DOWN:
			continue
		w.down = move_toward(w.down, 1.0, ago * 3)
		w.turn = lerpf(w.turn, looks, 1 - exp(-ago * (4 + w.seed % 6))) # not all at once
		w.rings = rings * (0.7 + w.seed % 4 * 0.12)
		watcher(Vector2(middle + w.at * reach, 0), w, big * (0.86 + w.seed % 5 * 0.07), close, awake)
		if w.falls >= 0:
			w.falls += ago
	ink.draw_set_transform(Vector2.ZERO)
	if left > 0 and goal_text == "" and not arena.next and (left <= 5 or killed_for < 1.6): # where the zombies never stop coming the number would only mislead the player
		var seen := 1.0 if left <= 5 else clampf((1.6 - killed_for) * 2, 0, 1)
		text(Vector2(middle + reach + 34 * big, 32), "%d LEFT" % left, 24, Color(BONE, seen * 0.95), -1)

# Where a new head hangs: as far from the other heads as possible. The place once depended on how many heads there were, and where a new zombie comes for each zombie that
# dies the number is always the same, so all heads hung in one place (the user).
static func free_spot(there: Array) -> float:
	var best := 0.0
	var room := -1.0
	for k in 16:
		var at := randf_range(-1, 1)
		var off := 2.0
		for w: Dictionary in there:
			off = minf(off, absf(w.at - at))
		if off > room:
			room = off
			best = at
	return best

# The heads push each other aside until no head hangs in front of another head. need: from one head to the next, where 2 is all there is.
static func make_room(hanging: Array, need: float, share: float) -> void:
	if hanging.size() < 2:
		return
	need = minf(need, 1.9 / (hanging.size() - 1)) # in a crowd the heads overlap a little, all by the same amount
	hanging.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	for k in range(1, hanging.size()):
		var short := maxf(need - hanging[k].at + hanging[k - 1].at, 0) * 0.5 * share
		hanging[k - 1].at = maxf(hanging[k - 1].at - short, -1)
		hanging[k].at = minf(hanging[k].at + short, 1)

# One zombie's head, hanging down.
func watcher(at: Vector2, w: Dictionary, big: float, close: float, awake: bool) -> void:
	var t: float = time * (0.6 + w.seed % 7 * 0.13) + w.seed
	var hang: float = (4 + 15 * close + (w.seed % 9) * 1.1 + sin(t) * 2.2) * big * w.down
	var lean: float = sin(t * 0.7) * 0.16 + sin(t * 3.1) * 0.05 * close + w.get("rings", 0.0) # the heads swing with the bell
	var gone := 0.0
	if w.falls >= 0:
		hang += w.falls * 60 + w.falls * w.falls * 620
		lean = w.spins * w.falls
		gone = clampf((w.falls - 0.35) / 0.4, 0, 1)
	var from := at + Vector2(sin(t * 0.5) * 3, 0) # where the neck comes out of the edge of the screen. The neck stays there, and the head swings below like the clapper of the bell (the user)
	var head := from + Vector2(0, hang).rotated(lean if w.falls < 0 else 0.0)
	ink.draw_set_transform(head, lean, Vector2.ONE * big)
	var skin := Color(Color("10191a").lerp(Color("24352c"), w.seed % 4 * 0.2), (0.55 + 0.45 * close) * (1 - gone))
	if w.falls >= 0:
		skin = Color(Color("5a0c08"), 1 - gone)
	else:
		ink.draw_rect(Rect2(-4, -hang / big - 14, 8, hang / big + 16), skin) # the neck, and enough of the neck above the edge
		if w.seed % 3 == 0: # and one reaches for you
			var arm := 10 + 13 * close + sin(t * 1.7) * 4
			ink.draw_set_transform(from + Vector2(11 * big, 0), sin(t * 0.9) * 0.2 + w.get("rings", 0.0) * 0.8, Vector2.ONE * big)
			ink.draw_rect(Rect2(-2.5, -14, 5, arm + 14), skin)
			for k in 3:
				ink.draw_rect(Rect2(-4 + k * 3, arm - 1, 2, 5 + (w.seed + k) % 3), skin)
			ink.draw_set_transform(head, lean, Vector2.ONE * big)
	var narrow := 1 - 0.2 * absf(sin(w.turn)) # from the side
	ink.draw_rect(Rect2(-9 * narrow, 0, 18 * narrow, 16), skin)
	ink.draw_rect(Rect2(-7 * narrow + 3 * sin(w.turn), -5 - 3 * close, 14 * narrow, 4), skin.darkened(0.3)) # the jaw hangs open
	ink.draw_rect(Rect2(-9, 15, 18, 1.5), Color(Color("a8c8ba"), 0.5 * close * (1 - gone))) # some moon on the scalp
	ink.draw_rect(Rect2(-9, 3, 1.5, 12), Color(Color("a8c8ba"), 0.25 * close * (1 - gone)))
	var blink := sin(t * 2.3 + w.seed) > 0.985
	if w.falls >= 0 or not awake or blink:
		if w.falls < 0:
			for side: float in [-1.0, 1.0]:
				var flat := cos(w.turn + side * 0.46)
				if flat > 0.12:
					ink.draw_rect(Rect2(sin(w.turn + side * 0.46) * 9 - 2 * flat, 7, 4 * flat, 1.2), Color("7a6a2a"))
		else:
			for side: float in [-1.0, 1.0]:
				ink.draw_line(Vector2(side * 4 - 2, 5), Vector2(side * 4 + 2, 9), Color(Color("ff3a22"), 1 - gone), 1.6)
		return
	var last: bool = is_instance_valid(arena.rush.last_one) and arena.rush.last_one.final
	var glow := Color("ffd23a").lerp(Color("ff5a2a"), clampf(close * 1.4 - 0.7, 0, 1) * 0.7) if not last else Color("ff2412")
	for side: float in [-1.0, 1.0]:
		var round_head: float = w.turn + side * 0.46 # where that eye is on the head, from the side that the player sees
		var flat := cos(round_head)
		if flat < 0.12: # the head is looking the other way
			continue
		var x := sin(round_head) * 9.0
		ink.draw_circle(Vector2(x, 7.5), 5.5 if not last else 8.0, Color(glow, 0.16 * close))
		ink.draw_rect(Rect2(x - 2.2 * flat, 6, 4.4 * flat, 2.6 + close), Color(glow, 0.55 + 0.45 * close))
		ink.draw_rect(Rect2(x - 0.8 * flat + sin(t * 1.3) * 1.2 * flat, 6.4, 1.5 * flat, 1.8 + close), Color(0.1, 0.02, 0))

# Another kind of floor: what the floor wants, and a rope that gets shorter as the rope burns.
func paint_goal() -> void:
	var seen := see("goal", goal_text != "", ago)
	if seen <= 0:
		return
	var at := Vector2(ink.size.x / 2, 98 if not is_instance_valid(arena.boss) or arena.boss.health <= 0 else 146)
	var wide := maxf(heavy.get_string_size(goal_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x, 240.0)
	text(at, goal_text, 24, Color(BONE, seen), 0)
	signs.takes("goal", Rect2(at.x - wide / 2 - 6, at.y - 22, wide + 12, 44))
	var from := at + Vector2(-wide / 2, 13)
	ink.draw_line(from, from + Vector2(wide, 1), Color(0, 0, 0, 0.6 * seen), 9)
	ink.draw_line(from, from + Vector2(wide, 1), Color(Color("5a4a34"), seen), 4)
	ink.draw_line(from, from + Vector2(wide * goal_share, 1), Color(AMBER, seen), 6)
	ink.draw_circle(from + Vector2(wide * goal_share, 0), 6 + sin(time * 23) * 1.6, Color(Color("ff7a2a"), 0.8 * seen))
	ink.draw_circle(from + Vector2(wide * goal_share, 0), 3, Color(Color("fff0c0"), seen))

# Which way something is, and how far. Not at all if there's no room for the arrow.
func point_at(which: String, goal: Vector3, what: String, color: Color) -> void:
	what = "%s %d m" % [what, goal.distance_to(arena.player.position)]
	var wide := maxf(heavy.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 8, 52)
	var size := Rect2(-wide / 2, -82, wide, 86) # the words stand over the arrow, and the arrow's tip on the thing
	var where: Variant = signs.point(goal, size, which)
	if where == null:
		return
	var here := Rect2(where + size.position, size.size)
	signs.takes(which, here, true)
	var bounce := sin(time * 5) * 4 - 4
	ink.draw_set_transform(signs.tip, signs.turn)
	for k in 2: # two quick cuts of a knife
		var end := Vector2(0, bounce - k * 12 + (12 if signs.turn else 0))
		for fat: float in [4.5, 0.0]:
			var paint := Color(0.02, 0.02, 0.02, 0.7) if fat else color
			ink.draw_colored_polygon(PackedVector2Array([end + Vector2(-19 - fat, -14 - fat), end + Vector2(-13 + fat * 0.3, -14 - fat), end + Vector2(3 + fat, fat * 0.6), end + Vector2(-2, 4 + fat)]), paint)
			ink.draw_colored_polygon(PackedVector2Array([end + Vector2(17 + fat, -17 - fat), end + Vector2(20 + fat, -11), end + Vector2(1, 5 + fat), end + Vector2(-4 - fat * 0.4, 0)]), paint)
	ink.draw_set_transform(Vector2.ZERO)
	text(Vector2(here.get_center().x, here.position.y + 26), what, 20, color, 0)

# --- Money ---

# How high the player is, always (the user had to pause to see the floor number).
func paint_floor() -> void:
	if arena.wave < 1 or arena.over:
		return
	var fresh := clampf(2.0 - floor_for / 3.0, 0, 1)
	var at := Vector2(ink.size.x - 24, 54)
	var wide := text(at, str(arena.wave), 48, Color(BONE.lerp(AMBER, fresh), 0.95), 1)
	wide += 8 + text(at + Vector2(-wide - 8, 0), "FLOOR", 20, Color(BONE, 0.85), 1, plain, 5)
	signs.takes("floor", Rect2(at.x - wide - 4, at.y - 42, wide + 8, 48))

# Always there (the user missed the money), and bright when the money changes or the player can spend money.
func paint_money() -> void:
	if arena.wave < 1:
		return
	var seen := see("cash", earned_for < 2.2 or arena.carriers.double > 0 or arena.next != null or arena.shop != null, ago)
	var wide := text(Vector2(24, 52), "$" + thousands(arena.cash), 38, Color(AMBER if not arena.goal or arena.goal.purse > 0 or arena.next else ASH, lerpf(0.92, 1.0, seen))) # gray while the floor pays for no enemy
	var double: float = arena.carriers.double
	if double > 0 and (double > 5 or fmod(double, 0.5) < 0.32): # twice the money, and the last five seconds blink
		wide += 12 + text(Vector2(36 + wide, 52), "x2", 38, Color("fff0a0"))
	signs.takes("money", Rect2(20, 18, wide + 8, 40))

# What the player tries right now (trials.gd), or learns (lessons.gd), small under the money: the title, what to look for or to know, and a key for what comes next.
func paint_trial() -> void:
	if arena.digger:
		paint_task("SCHOOL  %d OF %d" % [mini(arena.digger.step + 1, arena.Digger.STEPS.size()), arena.Digger.STEPS.size()], "Shoot the gravedigger, and school is over.", "", "", arena.digger.since)
	elif Lessons.now >= 0:
		var of: Array = Lessons.ALL[Lessons.now]
		var i := Lessons.next_after(self, Lessons.now) if moves.learnt_at >= 0 else -1
		paint_task(of[Lessons.TITLE], of[Lessons.KNOW], "" if moves.learnt_at < 0 else "ENTER", "back to the list" if i < 0 else "next: " + Lessons.ALL[i][Lessons.TITLE], moves.learnt_at)
	elif trials and Trials.now >= 0:
		paint_task(Trials.ALL[Trials.now][2], Trials.ALL[Trials.now][5], "T" if trials.has_key() else "", "good or bad?")

# done: seconds since the player has done what the lesson wants, or -1. Then a red stamp comes down on the words.
func paint_task(title: String, what: String, with: String, then: String, done := -1.0) -> void:
	var at := Vector2(24, 82)
	var lines := folded(Keys.says(what), 14, 236)
	var area := Rect2(at - Vector2(8, 20), Vector2(256, 32 + lines.size() * 17 + 28 * int(with != "")))
	strip(area, Color(INK, 0.6))
	text(at, title, fitting(title, 236, [20, 17, 14]), AMBER, -1, plain, 0)
	for line in lines:
		at.y += 17
		text(at + Vector2(0, 3), line, 14, BONE, -1, plain, 0)
	at.y += 12
	if with:
		text(at + Vector2(key(at, with, 14) + 8, 17), then, 14, DIM_BONE, -1, plain, 0)
	if done >= 0:
		var lands := 1 + 2.2 * pow(maxf(1 - done / 0.16, 0), 2)
		ink.draw_set_transform(area.position + Vector2(area.size.x - 36, 9), -0.16, Vector2.ONE * lands)
		text(Vector2(0, 8), "DONE", 27, Color(Color("d2281c"), minf(done / 0.08, 1)), 0, heavy, 5)
		ink.draw_set_transform(Vector2.ZERO)
	signs.takes("trial", area)

# What the player has just made, by the crosshair, all in one number that grows until the player stops for a second.
func paint_earned() -> void:
	if earned_for > 1.5 or earned <= 0 or arena.wave == 0:
		return
	var slam := 1 + pow(maxf(1 - earned_for / 0.12, 0), 2) * 0.5
	var gone := clampf((earned_for - 1.0) / 0.5, 0, 1)
	var size: int = 20 if earned < 100 else 24 if earned < 400 else 30 if earned < 1000 else 38
	ink.draw_set_transform(ink.size / 2 + Vector2(64, 58 - gone * gone * 30), -0.06, Vector2.ONE * slam)
	var wide := text(Vector2.ZERO, "+%d" % earned, size, Color(AMBER.lerp(Color("ff4a2c"), clampf(earned / 900.0, 0, 1)), 1 - gone))
	signs.takes("earned", Rect2(ink.size / 2 + Vector2(60, 58 - size - gone * gone * 30), Vector2(wide + 8, size + 6)), true)
	ink.draw_set_transform(Vector2.ZERO)

# A kill on a floor with a job that has paid for all enemies: the number slams in as always, but gray, and falls apart into blocks.
func crumbles(much: int) -> void:
	dust = much + (dust if dust_for == 0 else 0) # the head and the rest of the enemy, in one step
	dust_for = 0.0

func paint_dust() -> void:
	if dust_for > 1.2 or earned_for < 1.5:
		return
	var from := ink.size / 2 + Vector2(64, 58)
	var what := "+%d" % dust
	var wide := heavy.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	if dust_for < 0.22:
		text(from, what, 30, ASH)
	var falls := maxf(dust_for - 0.12, 0.0)
	for k in 46 if falls else 0:
		var at := from + Vector2(hash(k * 7) % 100 / 100.0 * wide, -hash(k * 13) % 100 / 100.0 * 24)
		var out := Vector2(hash(k * 31) % 100 - 50, -hash(k * 41) % 90) * 1.1
		var big := 4.0 + hash(k * 3) % 7
		ink.draw_rect(Rect2(at + out * falls + Vector2(0, 420 * falls * falls), Vector2.ONE * big), Color(ASH.darkened(hash(k * 5) % 50 / 100.0), 1 - clampf((dust_for - 0.6) / 0.6, 0, 1)))
	signs.takes("earned", Rect2(from + Vector2(-4, -30), Vector2(wide + 8, 36)), true)

static func thousands(n: int) -> String:
	var s := str(n)
	for i in range(s.length() - 3, 0, -3):
		s = s.insert(i, ",")
	return s

# --- What you carry ---

# What the player could use right now, from below: [the key, the name, the colour, whether the thing would help the player out of ammo]. A gun in the machine isn't the player's
# until the player has taken the gun out.
func carried() -> Array:
	var p = arena.player
	var all := []
	if p.guns.size() > 1 and not p.guns[1 - p.slot].has("away"):
		var other: Dictionary = p.guns[1 - p.slot]
		all.append([str(2 - p.slot), other.stats.name, Color(other.stats.glow), other.ammo > 0])
	for i: int in [1, 0]:
		if p.kit.have[i]:
			var thing: Dictionary = Shop.Kit.ALL[p.kit.have[i]]
			all.append([str(i + 3), thing.name, Color(thing.color), false])
	return all

# The player's other gun and the pockets, on tags at the right. The tags stay there, too (the user).
func paint_side() -> void:
	var p = arena.player
	var low: bool = runs_low() > 0.6
	var seen := see("side", p.suit == null and not arena.soul.rides(), ago)
	var under: float = ink.size.y - 20 - 98 * shows.get("ammo", 0.0) # over what's in your gun
	var at := Vector2(ink.size.x - 16 + 30 * (1 - seen), under)
	if seen > 0:
		for row: Array in carried():
			at.y -= label(at, row[0], row[1], row[2], seen, low and row[3])
		if p.hook.has: # a smaller tag a little apart, not a pocket: F, and only in a fall (hook.gd)
			at.y -= 6 + label(at - Vector2(0, 6), "F", Shop.Kit.ALL.hook.name + (" x2" if arena.Nails.has("claw") and not p.hook.spent else ""), Color(Shop.Kit.ALL.hook.color), seen * (1.0 if p.edge.how == "falls" else 0.5), p.hook.can(), 14)
	at.x = ink.size.x - 16
	if seen > 0 and at.y < under:
		signs.takes("side", Rect2(at.x - 200, at.y, 216, under - at.y))
	var full: Array = p.smith.gauge() if p.gun.visible else []
	if full: # what's fitted to the gun, and whether the attachment is ready
		var ready: bool = full[1] >= 0.999
		var warm := 0.75 + 0.25 * sin(time * 7)
		if ready and full[2]: # G does something now
			at.y -= label(at, full[2], ("TURN THE " if full[0] == "WHEEL" else "FIRE THE ") + full[0], Color("ff8a2a") * warm + Color(0.1, 0.05, 0, 1), 1, false)
		else:
			var width := text(at - Vector2(0, 8), full[0] + (" READY" if ready else ""), 14, Color("ff8a2a") if ready else BONE, 1, plain, 5)
			ink.draw_rect(Rect2(at.x - width - 92, at.y - 17, 82, 7), INK)
			ink.draw_rect(Rect2(at.x - width - 91, at.y - 16, 80 * full[1], 5), Color("ff8a2a") if ready else Color("b0522a"))
			at.y -= 26
	for helper: Array in lasting(): # what's still up there for you
		var d: Node3D = helper[0]
		var id: String = d.name.rstrip("0123456789")
		var share := clampf(d.left / (d.lasts if "lasts" in d else d.LASTS), 0, 1)
		var short := share < 0.2 and fmod(time, 0.4) < 0.2
		var width := text(at - Vector2(0, 8), Shop.Kit.ALL[id].name, 14, Color(BONE, helper[1]), 1, plain, 5)
		ink.draw_rect(Rect2(at.x - width - 92, at.y - 17, 82, 7), Color(INK, INK.a * helper[1]))
		ink.draw_rect(Rect2(at.x - width - 91, at.y - 16, 80 * share, 5), Color(Color("ff4a38") if short else Color(Shop.Kit.ALL[id].color), helper[1]))
		at.y -= 26 * helper[1]

# What the levers of the iron coffin do, for as long as the player is inside (the user). How the coffin is doing is on the coffin's gauges.
func paint_levers() -> void:
	var suit = arena.player.suit
	if not suit.worn():
		return
	var worn: bool = suit.mood == "worn"
	var seen := clampf(suit.t * 5, 0, 1) if worn else 1.0
	var at := ink.size - Vector2(16 - 30 * (1 - seen), 20)
	for lever: Array in [["F", "climb out"], ["R", "blow up the coffin"], ["C", "ram enemies"], ["SPACE", "jets"], ["RIGHT", "grab. Let go: throw. Keep on: crush"], ["CLICK", "cannon"]].slice(0 if worn else 2): # there's no way back once the coffin is going up
		at.y -= label(at, lever[0], lever[1], AMBER, seen, false)
	signs.takes("levers", Rect2(at.x - 380, at.y, 396, ink.size.y - at.y))
	if not worn:
		text(at + Vector2(-8, -16) + Vector2(randf_range(-2, 2), randf_range(-2, 2)), "THE COFFIN IS GOING UP", 48, AMBER if fmod(time, 0.24) < 0.12 else Color("ff2a1c"), 1)

# A small tag with a key on the paper, whose right lower corner is there. Returns the tag's height.
func label(at: Vector2, which: String, what: String, color: Color, seen: float, urgent: bool, size := 17) -> float:
	var wide := plain.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + key_width(which, 14) + 30
	var shakes := sin(time * 31) * 2.5 if urgent else 0.0
	ink.draw_set_transform(at + Vector2(shakes, 0), sin(time * 1.3 + at.y) * 0.012 - 0.02)
	paper(Rect2(-wide, -29, wide, 28), Color(PAPER.lerp(color, 0.16) if not urgent else Color("e0523a"), seen), hash(what))
	key(Vector2(-wide + 9, -26), which, 14, seen)
	text(Vector2(-14, -9), what, size, Color(WRITING, seen), 1, plain, 0)
	ink.draw_set_transform(Vector2.ZERO)
	return 35.0

# What's still up in the air for the player, and how clearly the display says so: a second after a drone is done, the drone's bar fades away.
func lasting() -> Array:
	var all := []
	for d: Variant in arena.player.kit.flying:
		if is_instance_valid(d) and not d.is_queued_for_deletion():
			var seen: float = clampf((1.4 - d.since) / 0.4, 0, 1) if d.get("mood") in ["leave", "fall", "dive"] else 1.0
			if seen > 0:
				all.append([d, seen])
	return all

func paint_cross() -> void:
	var p = arena.player
	if p.suit:
		paint_slit()
		return
	var s: Dictionary = p.weapon().stats
	var at := ink.size / 2
	var kick: float = maxf(p.recoil[0], p.recoil[1])
	at += p.aim_spot() * ink.size.y / 2 # where the barrel points, which is never quite where you look
	var gap: float = 5 + p.shots.scatter(s) * 260 + kick * 9 + Vector2(p.velocity.x, p.velocity.z).length() * 0.45
	var shown: float = (1 - clampf(p.aim * 2, 0, 1) if p.optic() else 1.0) * (1 - p.dash)
	gap += p.dash * 22
	gap *= 1 - p.aim * 0.4
	var big: bool = Settings.now.cross == 2
	if Settings.now.cross in [0, 2]:
		for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			ink.draw_line(at + way * (gap - 1), at + way * (gap + (9 if not big else 17)), Color(0, 0, 0, (0.55 if not big else 0.9) * shown), 2.6 if not big else 6.5)
			ink.draw_line(at + way * gap, at + way * (gap + (8 if not big else 16)), Color(BONE if not big else GLARING, shown), 1.2 if not big else 3.4)
	if Settings.now.cross == 1:
		ink.draw_circle(at, 4.0, Color(0, 0, 0, 0.7 * shown))
		ink.draw_circle(at, 2.6, Color(BONE, shown))
	elif Settings.now.cross < 3:
		ink.draw_circle(at, 1.1 if not big else 2.4, Color(BONE if not big else GLARING, shown))
	if p.knacks.breath() > 0.15: # MOMENT OF SILENCE: the ring closes while the player holds still
		ink.draw_arc(at, 17, -PI / 2, -PI / 2 + TAU * p.knacks.breath(), 28, Color("b06bff") if p.knacks.hushed() else Color(BONE, 0.35), 2.6 if p.knacks.hushed() else 1.4)
	paint_marker(at)
	var empty: bool = s.mag and p.weapon().ammo == 0 and p.reloading <= 0 and s.get("mode") != "swing" and not s.has("heat") and not p.weapon().has("away")
	if empty: # right where you look
		var beats := 0.6 + 0.4 * sin(time * 16)
		var where := at + (Vector2(-13, 62) if not signs.said or not signs.area.intersects(Rect2(at + Vector2(-20, 56), Vector2(44, 44))) else Vector2(40, -14)) # not on a paper tag
		signs.takes("empty", Rect2(at + Vector2(-60, 56), Vector2(120, 44)), true)
		if p.one.alone() and not p.one.reloads(p.weapon()) and not p.holds.has("club") and not p.holds.has("staff") and not p.holds.has("doll"): # you need the other hand for that
			if p.holds.has("throat"): # and a zombie is in the other hand
				key(where, "V", 20)
		elif p.weapon().reserve:
			key(where, "R", 20)
		else:
			text(at + Vector2(0, 92), "EMPTY", 30, Color(Color("ff3a26"), beats), 0)

# In the iron coffin: a square for the cannon that gets wider as the cannon fires, and red when the cannon is too hot.
func paint_slit() -> void:
	var suit = arena.player.suit
	if not suit.worn():
		return
	var at: Vector2 = ink.size / 2 + arena.player.aim_spot() * ink.size.y / 2 # where the coffin's arms point
	var wide: float = 15 + suit.spin * 5 + suit.heat * 9 + (5 if suit.flash > 0 else 0)
	var color := Color("ffcf80").lerp(Color("ff2a1c"), suit.heat) if suit.jammed <= 0 else Color("ff2a1c")
	for x: float in [-1, 1]:
		for y: float in [-1, 1]:
			var corner := at + Vector2(x, y) * wide
			for pass_of: Array in [[Color(0, 0, 0, 0.55), 5.0], [color, 2.6]]:
				ink.draw_line(corner, corner - Vector2(x * 8, 0), pass_of[0], pass_of[1])
				ink.draw_line(corner, corner - Vector2(0, y * 8), pass_of[0], pass_of[1])
	ink.draw_circle(at, 1.6, color)
	paint_marker(at)

func paint_marker(at: Vector2) -> void:
	if marker > 0: # four quick cuts, and with a headshot the cuts bleed
		var color := Color("ff2a1a") if marker_head else BONE
		var far := 7 + (1 - marker) * (15 if marker_head else 7)
		var long := 15.0 if marker_head else 8.0
		for k in 4:
			var way := Vector2.from_angle(PI / 4 + k * PI / 2 + (hash(k) % 5 - 2) * 0.05)
			var fat := way.orthogonal() * maxf((3.4 if marker_head else 2.0) * marker, 0.4) # any thinner and the cut can't be filled
			ink.draw_colored_polygon(PackedVector2Array([at + way * far + fat, at + way * (far + long), at + way * far - fat, at + way * (far - 3)]), Color(color, marker))

# --- Bosses ---

# A long wound across the top, sewn shut from both ends as the boss dies.
func paint_boss() -> void:
	if not is_instance_valid(arena.boss) or arena.boss.health <= 0:
		shows.boss = 0.0
		return
	var share: float = float(arena.boss.health) / arena.boss.max_health
	var was: float = shows.get("boss", 0.0)
	var struck := maxf(was - share, 0)
	shows.boss = share if was < share else move_toward(was, share, ago * maxf(0.08, struck * 2.5))
	var at := Vector2(ink.size.x / 2, 66) + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * minf(struck * 60, 4)
	gash(at, 292, 13, Color(0.03, 0.01, 0.01, 0.85))
	for k in 23: # stitches
		var x := (k - 11) * 25.0
		var lean := (hash(k) % 7 - 3) * 0.9
		var open := absf(x) < 280 * share
		ink.draw_line(at + Vector2(x - lean, -11 if not open else -16), at + Vector2(x + lean, 11 if not open else 16), Color("6e5f48") if not open else Color(Color("6e5f48"), 0.35), 2)
	gash(at, 286 * was, 9.5, Color("f2c08a"))
	gash(at, 286 * share, 9.5 + pulse * 1.2, BLOOD)
	gash(at, 280 * share, 4.5 + sin(time * 5) * 0.8, Color("ff4a30"))
	text(at + Vector2(0, 42), "KILL %s" % arena.Boss.NAMES[arena.boss.kind], 30, BONE, 0) # the boss is the objective of a boss floor (the user, 2026-12-31)
	signs.takes("boss", Rect2(at.x - 296, at.y - 18, 592, 66))

# A cut with ragged lips, this far to both sides.
func gash(at: Vector2, long: float, high: float, color: Color) -> void:
	if long < 3:
		return
	var points := PackedVector2Array()
	for side: int in [-1, 1]:
		for k in 24: # the last one is where the other side begins
			var t := (k / 12.0 - 1) * -side
			points.append(at + Vector2(t * long, side * high * (pow(1 - absf(t), 0.35)) * (0.72 + hash(k * 13 + side) % 10 * 0.045)))
	ink.draw_colored_polygon(points, color)

# --- What the game wants from the player right now ---

# The moment to stab the parasite. Dark until then.
func paint_stab() -> void:
	var now: bool = arena.player.stab.ready()
	var at := Vector2(ink.size.x / 2, ink.size.y * 0.89) + (Vector2(randf_range(-4, 4), randf_range(-4, 4)) if now else Vector2.ZERO)
	var s = arena.player.stab
	signs.takes("tag", Rect2(at.x - 142, at.y - 48, 284, 86))
	strip(Rect2(at.x - 142, at.y - 48, 284, 86), Color(0.25, 0.01, 0.0, 0.9) if now else INK, 14)
	key(at + Vector2(38 + 10 - key_width("F", 38) - 116, -31 + (5 if now else 0)), "F", 38)
	if not now:
		ink.draw_rect(Rect2(at.x - 120, at.y - 36, 58, 60), Color(0, 0, 0, 0.62))
		ink.draw_arc(at + Vector2(-92, -8), lerpf(96, 34, clampf(s.t / s.opens, 0, 1)), 0, TAU, 40, Color(BONE, 0.7), 5) # closes in on the key
	text(at + Vector2(-44, 14), "NOW" if now else "WAIT", 64 if now else 48, Color("ff4a2c") if now else DIM_BONE, -1)

# Which key to smash, and how far along you are.
func paint_leech(says: String, grip: float, or_else := "") -> void:
	var down := fmod(time, 0.24) < 0.12
	var at := Vector2(ink.size.x / 2 + randf_range(-3, 3) * (0.3 + grip), ink.size.y * 0.78 + randf_range(-2, 2) * grip)
	signs.takes("tag", Rect2(at.x - 180, at.y - 46, 370, 132 if or_else else 104))
	key(at + Vector2(38 + 10 - key_width("F", 38) - 176, -32 + (6 if down else 0)), "F", 38) # a long name grows to the left
	text(at + Vector2(-112, 14), says, 64, BONE if down else Color("ff4a34"), -1)
	for k in 26: # the parasite comes off tooth by tooth
		var there := k < grip * 26
		var x := at.x - 172 + k * 13.6
		ink.draw_colored_polygon(PackedVector2Array([Vector2(x, at.y + 30), Vector2(x + 11, at.y + 30), Vector2(x + 5 + hash(k) % 3, at.y + (52 if there else 44) + hash(k * 3) % 5)]), Color("ff4a30") if there else Color(BONE, 0.4))
	if or_else:
		text(at + Vector2(0, 80), Keys.says(or_else), 24, BONE, 0, plain, 5)

func paint_prompt() -> void:
	match signs.loud():
		"stab":
			if arena.player.stab.how == "hold":
				paint_stab()
			return
		"leech":
			paint_leech("RIP PARASITE OFF", arena.player.grip)
			return
		"tear":
			paint_leech("TEAR LOOSE" if arena.player.reach.how == "bitten" else "TEAR THE GUN OUT", arena.player.reach.grip, "" if arena.player.reach.how == "bitten" else "S lets the box have the gun")
			return
		"friends":
			paint_friends()
			return
	var what: String = signs.said
	if what == "":
		return
	var stands: bool = signs.kind != "take" or arena.player.grabs.what != "shop" or not arena.shop # nothing you'd pay for
	var usable := what.begins_with("[")
	var button := what.get_slice("]", 0).substr(1) if usable else ""
	what = Keys.says(what.substr(button.length() + 3) if usable else what)
	var first := 44 + key_width(button, 20) - 30 if usable else 0.0
	var cost := ""
	if "  $" in what: # on a separate corner
		cost = "$" + thousands(int(what.get_slice("  $", 1)))
		what = what.get_slice("  $", 0)
	var size := fitting(what, FOLDS - first, [24, 20])
	var said := folded(what, size, FOLDS - first)
	var price := heavy.get_string_size(cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 22 if cost else 0.0
	var width: float = said.map(func(line: String) -> float: return plain.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x).max() + first
	var more := []
	for line: String in signs.lines:
		more.append_array(folded(Keys.says(line), 17, FOLDS))
	var wide := width + price
	for line: String in more:
		wide = maxf(wide, plain.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x)
	wide += 56
	var taller := (said.size() - 1) * (size + 3.0)
	var high := 56.0 + taller + more.size() * 22
	var poor: bool = usable and not stands and arena.cash < arena.shop.price()
	var swings := exp(-asked_for * 7) * cos(asked_for * 19) # the tag is held up to the player
	var here: Rect2 = signs.place(Vector2(wide, high))
	signs.takes("tag", here)
	var at := here.position + Vector2(wide / 2, 36)
	ink.draw_set_transform(at + Vector2(0, swings * 50), -0.018 + swings * 0.12)
	paper(Rect2(-wide / 2, -36, wide, high), PAPER if usable else PAPER.darkened(0.22), 3)
	ink.draw_circle(Vector2(-wide / 2 + 12, -36 + high / 2), 4.5, Color("1a120c"))
	var x := -(width + price) / 2 + 6
	if usable:
		key(Vector2(x, -24), button, 20)
	for i in said.size():
		text(Vector2(x + first, i * (size + 3)), said[i], size, WRITING, -1, plain, 0)
	if cost:
		text(Vector2(x + width + 14, 3), cost, 30, Color(Settings.tell("a3130c" if poor else "2f5a1c")), -1, heavy, 0)
		if poor:
			ink.draw_line(Vector2(x + width + 8, 0), Vector2(x + width + price, -18), Color(Settings.tell("a3130c")), 4)
	for i in more.size():
		text(Vector2(0, taller + 25 + i * 22), more[i], 17, Color("8a1c10") if i == 0 and more.size() > 1 else Color(WRITING, 0.86), 0, plain, 0)
	ink.draw_set_transform(Vector2.ZERO)

# When the player is down, when the player helps a friend, and when the friends aren't there yet.
func paint_friends() -> void:
	var said: Array = arena.coop.words() if arena.coop else arena.soul.words()
	if said.is_empty(): # over since the tag was chosen
		return
	var at := Vector2(ink.size.x / 2, ink.size.y - 84)
	var big := fitting(said[0], ink.size.x - 80, [48, 38, 30, 24], heavy)
	if arena.player.down:
		at += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (1 + pulse * 3)
	var wide := maxf(text(at, said[0], big, Color("ff4a34") if arena.player.down else BONE, 0), text(at + Vector2(0, 27), Keys.says(said[1]), 17, BONE, 0, plain, 5))
	signs.takes("tag", Rect2(at.x - wide / 2 - 4, at.y - big, wide + 8, big + 34 + 26 * float(said[2] >= 0)))
	if said[2] >= 0:
		for k in 30: # scratches, one after the other
			var there: bool = k < said[2] * 30
			var x := at.x - 165 + k * 11.2
			ink.draw_line(Vector2(x + hash(k) % 4, at.y + 38), Vector2(x + 5 - hash(k * 3) % 4, at.y + 56), AMBER if there else Color(BONE, 0.25), 5 if there else 2)

# Slams in letter by letter, shakes, bleeds, and then the letters lose hold and drop.
func paint_banner() -> void:
	if banner_time > banner_stays + 0.95 or banner == "":
		return
	var lines := Keys.says(banner).split("\n")
	var size := fitting(lines[0], ink.size.x - 120, [84, 64, 48, 38, 30] if banner.begins_with("FLOOR") else [64, 48, 38, 30], heavy)
	var wide := heavy.get_string_size(lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var each := minf(0.028, 0.35 / lines[0].length())
	var landed := lines[0].length() * each + 0.09
	var shakes := maxf(1 - maxf(banner_time - 0.05, 0) / (landed + 0.15), 0) * 7
	var from := Vector2(ink.size.x / 2 - wide / 2, 204) + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shakes
	if banner_time < banner_stays + 0.45:
		signs.takes("banner", Rect2(ink.size.x / 2 - wide / 2 - 8, 204 - size, wide + 16, size + (48 if lines.size() > 1 else 10)), true)
	for shade: bool in [true, false]:
		var x := 0.0
		for i in lines[0].length():
			var letter := lines[0][i]
			var long := heavy.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			var t := banner_time - i * each
			if t > 0 and letter != " ":
				var seed := hash(i * 31 + banner.length())
				var loose := maxf(banner_time - banner_stays - (seed % 40) / 100.0, 0) # when the letter lets go
				var slam := 1 + pow(maxf(1 - t / 0.09, 0), 2) * 2.6
				var at := from + Vector2(x + long / 2, (seed % 9) - 4.0 + loose * loose * 900 + minf(loose * 40, 6))
				var fade := clampf(t / 0.05, 0, 1) * (1 - clampf(loose / 0.45, 0, 1))
				ink.draw_set_transform(at, ((seed % 13) - 6) * 0.011 + loose * ((seed % 7) - 3) * 0.9, Vector2.ONE * slam)
				if shade:
					ink.draw_char_outline(heavy, Vector2(-long / 2, 0), letter, size, 6, Color(0.02, 0.0, 0.0, 0.9 * fade))
					ink.draw_char(heavy, Vector2(-long / 2 + 4, 5), letter, size, Color(Color("8d0b08"), fade))
					if loose <= 0 and seed % 3 == 0: # the letter bleeds
						var runs := minf(maxf(t - 0.2, 0) * (14 + seed % 30), 46)
						ink.draw_rect(Rect2(seed % 11 - 5, 0, 3, runs), Color(Color("a00d08"), fade))
						ink.draw_circle(Vector2(seed % 11 - 3.5, runs), 2.6, Color(Color("a00d08"), fade * float(runs > 0)))
				else:
					ink.draw_char(heavy, Vector2(-long / 2, 0), letter, size, Color(BONE.lerp(Color.WHITE, maxf(1 - t / 0.2, 0)), fade))
			x += long
	ink.draw_set_transform(Vector2.ZERO)
	if lines.size() > 1:
		var t := clampf((banner_time - landed) / 0.12, 0, 1)
		var gone := clampf((banner_time - banner_stays - 0.25) / 0.4, 0, 1)
		text(Vector2(ink.size.x / 2 + (1 - t) * 90, 246), lines[1].to_upper(), fitting(lines[1].to_upper(), ink.size.x - 60, [30, 24, 20], heavy), Color(AMBER, t * (1 - gone)), 0)

# --- While you lie in your grave ---

# What you've made of yourself: your guns on the left and your upgrades on the right, each on a tag that hangs over the edge.
func paint_build() -> void:
	var p = arena.player
	var at := Vector2(20, 0)
	for g: Dictionary in p.guns:
		at.y = entry(at, g.stats.name, Guns.about(g.id, g.level, g.get("fit", "")), Color(g.stats.glow))
	var all: Array = p.perks.duplicate()
	all.sort_custom(func(a: String, b: String) -> bool: return [Shop.PERKS[a].color, Shop.PERKS[a].name] < [Shop.PERKS[b].color, Shop.PERKS[b].name]) # each build together
	var spots := tag_spots(all.size(), ink.size)
	var told := all.size() <= FEW_TAGS
	var read := -1
	for k in all.size():
		var perk: Dictionary = Shop.PERKS[all[k]]
		entry(spots[k].position, perk.name, [perk.what] if told else [], Color(perk.color), spots[k].size.x)
		if not told and spots[k].has_point(glass.get_local_mouse_position()):
			read = k
	if read >= 0:
		var perk: Dictionary = Shop.PERKS[all[read]]
		entry(Vector2(spots[-1].position.x - BESIDE - 40, spots[read].position.y), perk.name, [perk.what], Color(perk.color))
	elif not told:
		text(Vector2(ink.size.x - 22, spots.map(func(r: Rect2) -> float: return r.end.y).max() + 20), "Point at a name to read what the upgrade does", 14, Color(BONE, 0.7), 1, plain, 5)

# Where the tags of so many upgrades hang: up to FEW_TAGS with what each does, more with the names alone, in rows from the right. Never before the FPS counter in the middle, and never
# as far down as the writing on the grave's wall (the user: with many coffins the menu "looks like shit").
static func tag_spots(many: int, size: Vector2) -> Array[Rect2]:
	var spots: Array[Rect2] = []
	var told := many <= FEW_TAGS
	var step := 55.0 if told else 39.0
	var rows := maxi(int((size.y * 0.5 - 20) / step), 1)
	var columns := ceili(float(many) / rows)
	var wide := minf(BESIDE + 26 if told else 168.0, (size.x / 2 - 130) / maxi(columns, 1) - 8)
	for k in many:
		spots.append(Rect2(size.x - 20 - wide - (k / rows) * (wide + 8), (k % rows) * step, wide, step))
	return spots

# A tag with a name and a few lines under the name, on a string from the tag above. Returns where the next tag goes.
func entry(at: Vector2, name: String, lines: Array, color: Color, wide := BESIDE + 26) -> float:
	var high := 27.0 + lines.size() * 16
	var turn := sin(time * 0.9 + at.y * 0.05 + at.x) * 0.012
	var hang := 12.0
	for side: int in [0, 1]:
		var x := at.x + 22 + side * (wide - 44)
		ink.draw_line(Vector2(x, at.y - 2), Vector2(x, at.y + hang + 6), Color("8a7a5a"), 2)
	ink.draw_set_transform(at + Vector2(wide / 2, hang), turn)
	paper(Rect2(-wide / 2, 0, wide, high), PAPER.lerp(color, 0.14), hash(name))
	ink.draw_rect(Rect2(-wide / 2 + 5, 9, 4, high - 17), color.darkened(0.25))
	text(Vector2(-wide / 2 + 15, 20), name, fitting(name, wide - 24, [17, 15, 13, 11], plain), WRITING, -1, plain, 0)
	for i in lines.size():
		text(Vector2(-wide / 2 + 15, 36 + i * 16), lines[i], 14, Color(WRITING, 0.85), -1, plain, 0)
	ink.draw_set_transform(Vector2.ZERO)
	return at.y + hang + high
