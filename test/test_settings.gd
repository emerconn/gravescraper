extends "res://test/test_fps.gd"
# Every setting of the player (settings.gd) and every page of the menu (pages.gd): each setting takes each value, is saved and is there again in the next game, and a broken file never stops the game.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_settings.gd -- settings    With the name of a function at the end, only the named function.

const Settings := preload("res://game/settings.gd")
const Keys := preload("res://game/keys.gd")
const Mixer := preload("res://game/mixer.gd")

func _initialize() -> void:
	Settings.path = "user://settings_of_the_suite.cfg"
	DirAccess.remove_absolute(Settings.path)
	Settings.load_all()
	for part: String in Array(OS.get_cmdline_user_args()).filter(has_method) if OS.get_cmdline_user_args().size() > 1 else ["every_value", "in_the_middle", "broken_files", "never_half", "every_page", "changed_keys", "every_key", "other_keyboards", "texts_with_keys", "once_not_held", "packages", "quiet_groups", "other_apps", "windows", "big_letters", "wide_view", "hard_dots", "vsync", "pointers"]:
		await call(part)
	DirAccess.remove_absolute(Settings.path)
	await finish()

# What a setting may be: the ends and the middle of a scale, or the whole list.
func values(what: String) -> Array:
	var may: Variant = Settings.ALL[what][2]
	return [may.x, may.y, snappedf((may.x + may.y) / 2, may.z)] if may is Vector3 else may

func every_value() -> void:
	var a: Node3D = await new_game()
	a.spawn_enemy("walker")
	var lost := {}
	for k in 8: # rounds, in which all settings change together
		var chosen := {}
		for what: String in Settings.ALL:
			var all := values(what)
			chosen[what] = all[k % all.size()]
			a.hud.settings.change(what, chosen[what])
		await frames(30)
		Settings.load_all()
		for what: String in chosen:
			if Settings.now[what] != chosen[what] or typeof(Settings.now[what]) != typeof(Settings.ALL[what][1]):
				lost[what] = [chosen[what], Settings.now[what]]
	check(lost.is_empty(), "every setting takes every value, and is the same in the next game %s" % lost)
	a.hud.settings.start_values(Settings.ALL.keys())
	var others := Settings.ALL.keys().filter(func(what: String) -> bool: return Settings.now[what] != Settings.ALL[what][1] and not (Settings.now[what] is float and is_equal_approx(Settings.now[what], Settings.ALL[what][1])))
	check(others.is_empty(), "and back to the start values %s" % [others.map(func(what: String) -> Array: return [what, Settings.now[what]])])
	a.free()

# The player changes everything while something happens: down the sights, over the edge, in the iron coffin, in a KABOOM. Nothing breaks, and the view is the player's own view again.
func in_the_middle() -> void:
	for where: String in ["sights", "edge", "coffin", "kaboom"]:
		var a: Node3D = await new_game()
		var p = a.player
		a.go_to_floor(1)
		a.timer = INF
		a.to_spawn = 9
		p.god = true
		p.guns.assign([a.Guns.make("rifle", 2)])
		p.loadout.equip(0)
		await frames(20)
		match where:
			"sights": Input.action_press("aim")
			"edge": a.hud.console.run("edge")
			"kaboom": a.kaboom()
			"coffin":
				a.hud.console.run("ride")
				for i in 40:
					await frames(30)
					if p.suit and p.suit.mood == "worn":
						break
		await frames(40)
		var there: bool = {sights = p.aim > 0.9, edge = p.edge.how != "", coffin = p.suit != null, kaboom = a.city.kaboom.since < 20}[where]
		for k in 5:
			for what: String in Settings.ALL:
				var all := values(what)
				a.hud.settings.change(what, all[k % all.size()])
				await frames(1)
			if where == "coffin" and p.suit:
				there = there and p.camera.fov == 80 # the glass is made for that
		a.hud.settings.start_values(Settings.ALL.keys())
		Input.action_release("aim")
		await frames(60)
		check(there and is_finite(p.camera.fov) and (where not in ["sights", "coffin"] or absf(p.camera.fov - 80) < 1), "every setting changes in the middle of the action: %s (view %.0f)" % [where, p.camera.fov])
		a.free()
	Settings.path = "user://no/such/folder/settings.cfg" # a folder nobody may write to
	var b: Node3D = await new_game()
	b.hud.settings.change("lines", 720.0)
	check(Settings.now.lines == 720.0 and b.lines.most() == 720.0, "a player who may not write a file still plays with the new settings")
	b.free()
	Settings.path = "user://settings_of_the_suite.cfg"
	Settings.load_all()

# UPSCALING: hard dots only where a dot of the view is exactly two by two dots of the screen, and soft dots as soon as a heavy fight takes lines away (lines.gd).
func hard_dots() -> void:
	var a: Node3D = await new_game()
	var view := a.get_window()
	var was := view.size
	var is_hard := func() -> bool: return view.scaling_3d_mode == Viewport.SCALING_3D_MODE_NEAREST and view.scaling_3d_scale == 0.5
	var is_soft := func(lines: float) -> bool: return view.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR and absf(view.scaling_3d_scale - minf(lines / view.size.y, 1)) < 0.001
	view.size = Vector2i(3456, 2234)
	check(is_soft.call(1200), "on the first day the dots are soft (%s)" % view.scaling_3d_scale)
	a.hud.settings.change("crisp", true)
	check(is_hard.call() and a.lines.lines == 1117, "with UPSCALING on SHARP a big screen shows each dot two by two (%d lines)" % a.lines.lines)
	a.lines.takes = 12.0
	a.lines.learns(80, 120)
	check(is_soft.call(a.lines.lines) and a.lines.lines < 1117, "when a heavy fight takes lines away the dots are soft (%d lines)" % a.lines.lines)
	a.lines.takes = 2.0
	for i in 30:
		a.lines.learns(120, 120)
	check(is_hard.call(), "and hard again once all lines are back (%d)" % a.lines.lines)
	var others := []
	for size: Vector2i in [Vector2i(1440, 900), Vector2i(2560, 1440), Vector2i(5120, 2880)]:
		view.size = size
		others.append([is_soft.call(1200), a.lines.lines])
	check(others.all(func(o: Array) -> bool: return o[0]), "a screen whose half is far from SHARPNESS stays soft %s" % [others])
	view.size = Vector2i(3840, 2160)
	var big: bool = is_hard.call()
	a.hud.settings.change("crisp", false)
	check(big and is_soft.call(1200), "a 4K screen is hard too, until UPSCALING is on SMOOTH")
	view.size = was
	a.free()

# VSYNC on FAST: not on a Mac, never without a limit, and a computer that shows fewer pictures than the game draws is no slow computer (lines.gd).
func vsync() -> void:
	FileAccess.open(Settings.path, FileAccess.WRITE).store_string("[video]\nrhythm=2\n")
	Settings.has_fast = false
	Settings.load_all()
	var a: Node3D = await new_game()
	check(Settings.now.rhythm == 1 and a.hud.settings.choices("rhythm") == [1, 0] and a.hud.console.run("vsync fast").begins_with("There is no"), "a Mac has no FAST, whatever the file of another computer says")
	Settings.has_fast = true
	var turns := []
	for k in 3:
		a.hud.settings.turn("rhythm")
		turns.append(Settings.now.rhythm)
	check(turns == [2, 0, 1], "ON, FAST, OFF and ON again %s" % [turns])
	var said: String = a.hud.console.run("vsync fast")
	var free := Engine.max_fps
	a.hud.settings.change("limit", 144)
	var own := Engine.max_fps
	a.hud.settings.change("limit", 0)
	a.hud.console.run("vsync on")
	check(free >= Settings.FASTEST[0] and own == 144 and Engine.max_fps == 0 and str(free) in said, "FAST has a limit without being told (%d), and the player's own limit counts more (%d): %s" % [free, own, said])
	a.lines.starts_over()
	a.lines.takes = 13.0
	for i in 5:
		a.lines.learns(75, 60)
	check(a.lines.lines == a.lines.most(), "75 frames a second for a screen that shows 60 cost no lines (%d)" % a.lines.lines)
	a.free()

# The mouse pointer (pointer.gd): the tip is where the pointer clicks, in both pictures, and both are the right size on every desktop.
func pointers() -> void:
	var Pointer := preload("res://game/pointer.gd")
	var wrong := []
	for enlarged: float in [1.0, 1.25, 1.5, 1.75, 2.0, 3.0, 4.0]:
		var dots := Pointer.dots_for(enlarged)
		for what: String in ["splinter", "dagger"]:
			var of := Pointer.picture(what, dots)
			var tip := Vector2i(Pointer.clicks_at(dots))
			var bright := []
			for y in of.get_height():
				for x in of.get_width():
					var c := of.get_pixel(x, y)
					if c.a > 0 and c.v > 0.2:
						bright.append(Vector2i(x, y))
			var first: Vector2i = bright.reduce(func(a: Vector2i, b: Vector2i) -> Vector2i: return b if b.x + b.y < a.x + a.y else a)
			if of.get_width() > 128 or tip not in bright or (tip - first).length() > dots or absf(of.get_width() / 36.0 - minf(enlarged, 3.4)) > 0.35:
				wrong.append([enlarged, what, of.get_size(), tip, first])
	check(wrong.is_empty(), "the pointer clicks where the tip is, and is as big as the desktop %s" % [wrong])

# A file that a player has written by hand, and rubbish: whatever makes no sense is the start value.
func broken_files() -> void:
	for text: String in ["[video]\nlines=\"many\"\nlimit=17\nfull=true\nrhythm=3\nbrightness=\"dark\"\n[mouse]\nsensitivity=[1, 2]\n[score]\nbest=\"all\"\nouts=7\n[learnt]\nx=\"y\"\n[sound]\nvolume=1\n", "[video\nlines=", "\u0000\u0001 nothing at all", ""]:
		FileAccess.open(Settings.path, FileAccess.WRITE).store_string(text)
		var a: Node3D = await new_game()
		check(Settings.now.lines == 1200.0 and Settings.now.limit == 0 and Settings.now.rhythm == 1 and a.hud.sensitivity.value == 1.0 and a.hud.volume.value == 1.0 and a.hud.outs == [] and a.best is int, "a broken file is the start values (%s)" % text.left(12).c_escape())
		check(Settings.now.full == 1, "and full screen stays full screen")
		a.free()
	DirAccess.remove_absolute(Settings.path)
	Settings.load_all()

# The game crashes while saving: what the disk holds at any moment of a save is what the next start finds, so another thread looks all the time.
func never_half() -> void:
	Settings.file.set_value("learnt", "much", "x".repeat(200000)) # a long save, so that many looks fall into a save
	Settings.write("score", "best", 77)
	var all := FileAccess.get_file_as_string(Settings.path).length()
	var looks := [0, 0, false]
	var other := Thread.new()
	other.start(func() -> void:
		while not looks[2]:
			looks[0] += 1
			looks[1] += int(FileAccess.get_file_as_string(Settings.path).length() != all))
	for k in 300:
		Settings.write("score", "best", 78 + k % 20)
	looks[2] = true
	other.wait_to_finish()
	check(looks[0] > 50 and looks[1] == 0, "a crash while saving never leaves half a file (%d looks, %d times half a file or none)" % [looks[0], looks[1]])
	FileAccess.open(Settings.path + Settings.NEW, FileAccess.WRITE).store_string("[score]\n\nbest=5")
	Settings.load_all()
	check(Settings.read("score", "best", 0) >= 78, "half a second file from a crash counts for nothing (%d)" % Settings.read("score", "best", 0))
	Settings.write("score", "best", 77)
	DirAccess.rename_absolute(Settings.path, Settings.path + Settings.NEW)
	Settings.load_all()
	check(Settings.read("score", "best", 0) == 77 and FileAccess.file_exists(Settings.path) and not FileAccess.file_exists(Settings.path + Settings.NEW), "and after a crash on Windows between two names nothing is lost")
	DirAccess.remove_absolute(Settings.path)
	Settings.load_all()

# Every page opens, everything on a page says something short enough, and every button can be pressed.
func every_page() -> void:
	var a: Node3D = await new_game()
	a.hud.lie_down()
	var g = a.hud.grave
	g.open("pause")
	# The grave's colours come from another thread, and came too late when the player switched to another app while the game loaded: everything dark was black (the user, 2026-12-29)
	var film = a.city.film
	var late := ImageTexture3D.new()
	late.create(Image.FORMAT_RGBAH, film.N, film.N, film.N, false, film.tables[film.YOURS][0])
	film.stock[film.YOURS] = late
	g.clear_eyes(0.016)
	check(g.is_in() and a.air.adjustment_color_correction == late, "the menu takes the grave's colours as soon as the colours are ready %s" % [[g.is_in(), g.how]])
	await frames(4)
	g.react(0.016)
	check(g.pages.page == "MENU" and g.spots.any(func(s: Dictionary) -> bool: return g.pages.has(s) and s.name.text == "QUIT"), "the menu opens on the first page")
	for name: String in g.pages.names:
		g.pages.opens(name)
		g.react(0.016)
		var bare := 0 # red lines without words, while the page turns over
		for k in 30:
			g.pages.step(0.016)
			g.react(0.016)
			bare += g.spots.filter(func(s: Dictionary) -> bool: return s.has("line") and s.line.visible and not s.name.text).size()
		check(bare == 0, "no line without words on %s while the page turns over (%d)" % [name, bare])
		for k in 100:
			g.pages.step(0.016)
		var there: Array = g.spots.filter(func(s: Dictionary) -> bool: return g.pages.has(s) and s.name.text)
		var seen: Array = g.writing.filter(func(n: Node3D) -> bool: return n.visible and not g.pages.shows(n))
		check(there.size() >= 5 and seen.is_empty() and there.all(func(s: Dictionary) -> bool: return s.name.visible), "%s shows %d things to use, and nothing of another page" % [name, there.size()])
		var crossed := []
		for i in there.size():
			for j in i:
				if there[i].wall == there[j].wall and there[i].area.grow(-0.032).intersects(there[j].area.grow(-0.032)):
					crossed.append([there[i].name.text, there[j].name.text])
		check(crossed.is_empty(), "nothing on the page %s lies on something else %s" % [name, crossed])
		if name == "MENU":
			continue
		for s: Dictionary in there:
			if s.has("use") and s.use.is_valid() and s.name.text != "QUIT" and not s.has("tab"):
				for k in 3:
					s.use.call()
					g.react(0.016)
	g.pages.opens("MENU")
	g.open("menu")
	g.react(0.016) # the tabs hang anew, because the dead tree is only there outside of a climb
	var tab: Dictionary = g.spots.filter(func(s: Dictionary) -> bool: return s.get("tab", "") == "GRAPHICS")[0]
	var found := []
	for covered: float in [0.0, 1.0]: # with the code the headstone stands before the tabs
		g.lies_over = covered
		g.landed = true
		for k in 20: # the eyes follow the mouse
			g.pointer = g.eye.unproject_position(g.to_global(g.walls[1] * Vector3(tab.area.get_center().x, tab.area.get_center().y, 0)))
			g.face(1.0)
		g.react(0.016)
		found.append(g.over.get("tab", ""))
	check(found == ["GRAPHICS", ""], "a click on the stone with the code turns no page %s" % [found])
	g.shut()
	a.free()

func key(code: int, down := true) -> InputEvent:
	var e: InputEvent = InputEventKey.new() if code > 0 else InputEventMouseButton.new()
	if code > 0:
		e.physical_keycode = code
		e.keycode = code
	else:
		e.button_index = -code
	e.pressed = down
	return e

# The player clicks on a line of the page CONTROLS and presses another key: the new key works, the old key doesn't, and two actions on one key are red.
func changed_keys() -> void:
	var a: Node3D = await new_game()
	a.hud.lie_down()
	var g = a.hud.grave
	g.open("pause")
	g.pages.opens("CONTROLS")
	g.react(0.016)
	var line := func(what: String) -> Dictionary: return g.spots.filter(func(s: Dictionary) -> bool: return g.pages.has(s) and s.has("plate") and s.name.text == Keys.WHAT[what])[0]
	check(Keys.WHAT.keys().all(func(what: String) -> bool: return line.call(what).on.text == Keys.names[what]), "every key is on the page")
	check(Keys.clash().is_empty(), "no two actions share a key on the first day %s" % [Keys.clash()])
	line.call("use").use.call()
	g._input(key(KEY_E))
	g.react(0.016)
	check(Keys.now.use == [KEY_E] and line.call("use").on.text == "E" and line.call("use").red.call() and line.call("lean_right").red.call(), "the new key is on the wall, and red, because the key does something else as well")
	line.call("lean_right").use.call()
	g._input(key(KEY_ESCAPE))
	check(Keys.now.lean_right == [KEY_E] and g.pages.waits_for == "", "Esc keeps the old key")
	line.call("lean_right").use.call()
	g._input(key(-MOUSE_BUTTON_XBUTTON2))
	check(Keys.now.lean_right == [-MOUSE_BUTTON_XBUTTON2] and Keys.clash().is_empty(), "a mouse button works as well, and nothing is red any more")
	g.pages.opens("SOUND")
	g.react(0.016)
	var talk: Dictionary = g.spots.filter(func(s: Dictionary) -> bool: return g.pages.has(s) and s.has("plate") and s.name.text == "key to talk")[0]
	talk.use.call()
	g._input(key(KEY_N))
	g.react(0.016)
	check(Keys.now.talk == [KEY_N] and talk.on.text == "N" and not talk.red.call(), "the key to talk with friends changes on the page SOUND")
	g.pages.opens("MENU")
	g.shut()
	a.player.listen(false)
	a.player.listen(true)
	check(InputMap.event_is_action(key(KEY_E), "use") and not InputMap.event_is_action(key(KEY_F), "use") and InputMap.event_is_action(key(-MOUSE_BUTTON_XBUTTON2), "lean_right"), "the engine knows the new keys, and forgets the old keys")
	Input.parse_input_event(key(KEY_E))
	await physics_frame
	check(Input.is_action_pressed("use"), "and the new key does what the old key did")
	Input.parse_input_event(key(KEY_E, false))
	a.free()
	a = await new_game()
	check(Keys.now.use == [KEY_E] and Keys.cap("F") == "E" and InputMap.event_is_action(key(KEY_E), "use"), "in the next game as well")
	Keys.start_again()
	Keys.bind_all()
	check(Keys.usual and InputMap.event_is_action(key(KEY_F), "use") and Keys.START.keys().all(func(what: String) -> bool: return Keys.now[what] == Keys.START[what]), "and back to the start")
	Settings.file.set_value("keys", "use", "rubbish")
	Settings.file.set_value("keys", "jump", KEY_ESCAPE)
	Settings.file.save(Settings.path)
	Keys.load_all()
	check(Keys.usual, "keys that make no sense are the keys of the first day")
	a.free()

# Every action on a mouse button, the wheel, an arrow, Shift, Ctrl, Tab, Enter and the number pad: the engine hears the new key, and the plate and the name of the action have room beside each other.
func every_key() -> void:
	var a: Node3D = await new_game()
	a.hud.lie_down()
	var g = a.hud.grave
	g.open("pause")
	g.pages.opens("CONTROLS")
	g.react(0.016)
	var deaf := []
	var wide := []
	for code: int in [-MOUSE_BUTTON_MIDDLE, -MOUSE_BUTTON_XBUTTON2, -MOUSE_BUTTON_WHEEL_DOWN, KEY_UP, KEY_RIGHT, KEY_CTRL, KEY_TAB, KEY_ENTER, KEY_KP_7, KEY_KP_ENTER, KEY_PAGEDOWN, KEY_T, KEY_COMMA, KEY_F5]:
		for what: String in Keys.WHAT:
			var spot: Dictionary = g.spots.filter(func(s: Dictionary) -> bool: return g.pages.has(s) and s.has("plate") and s.text.call() == Keys.WHAT[what])[0]
			spot.use.call()
			g._input(key(code))
			g.react(0.016)
			Keys.bind_all()
			if not InputMap.event_is_action(key(code), what) or Keys.now[what] != Keys.codes(what, code) or not spot.on.text:
				deaf.append([what, Keys.names[what]])
			var ends: float = (g.walls[1].affine_inverse() * spot.name.position).x + width_of(spot.name)
			if ends > spot.at.x + 0.55:
				wide.append([what, Keys.names[what], snappedf(ends - spot.at.x, 0.01)])
	check(deaf.is_empty(), "every action takes every key %s" % [deaf])
	check(wide.is_empty(), "and every key has room on the wall %s" % [wide])
	check(Keys.clash().size() == Keys.WHAT.size(), "everything on one key is red, and the player is locked out")
	g._input(key(KEY_ESCAPE))
	g.react(0.016)
	var back: Dictionary = g.spots.filter(func(s: Dictionary) -> bool: return g.pages.has(s) and s.name.text == "START VALUES")[0]
	back.use.call()
	check(Keys.usual and Keys.clash().is_empty(), "and START VALUES lets the player out again")
	Keys.change("swap", -MOUSE_BUTTON_WHEEL_UP)
	Keys.change("melee", KEY_F)
	Keys.change("use", KEY_V)
	Keys.bind_all()
	check(InputMap.event_is_action(key(-MOUSE_BUTTON_WHEEL_UP), "swap") and InputMap.event_is_action(key(-MOUSE_BUTTON_WHEEL_DOWN), "swap") and Keys.names.swap == "WHEEL", "the wheel turns both ways for the other gun")
	check(Keys.clash().is_empty() and Keys.says("[F] Take the axe, or keep V down") == "[V] Take the axe, or keep F down", "two keys that changed places")
	Keys.load_all()
	check(Keys.now.swap.size() == 2 and Keys.now.use == [KEY_V], "also in the next game")
	Keys.start_again()
	g.pages.opens("MENU")
	g.shut()
	a.free()

func width_of(text: Label3D) -> float:
	return text.font.get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, text.font_size).x * text.pixel_size

# A French and a German keyboard, which nobody here has: every key says what stands on the key there, in letters that the game has.
func other_keyboards() -> void:
	var a: Node3D = await new_game()
	Keys.stands_in = {KEY_Q: KEY_A, KEY_W: KEY_Z, KEY_A: KEY_Q, KEY_Z: KEY_W, KEY_SEMICOLON: KEY_M, KEY_M: KEY_COMMA, KEY_2: 0xC9}
	Keys.learn_names()
	check(not Keys.usual and Keys.cap("WASD") == "ZQSD" and Keys.says("[A / D] Move your hand") == "[Q / D] Move your hand" and Keys.cap("Q E") == "A E" and Keys.cap("1 2") == "1 2", "a French keyboard (%s, %s, %s)" % [Keys.cap("WASD"), Keys.cap("Q E"), Keys.cap("1 2")])
	Keys.bind_all()
	check(InputMap.event_is_action(key(KEY_W), "forward"), "and the keys stay where the keys were")
	Keys.stands_in = {KEY_Y: KEY_Z, KEY_Z: KEY_Y, KEY_SEMICOLON: 0xD6, KEY_APOSTROPHE: 0xC4, KEY_BRACKETLEFT: 0xDC, KEY_MINUS: 0xDF}
	Keys.learn_names()
	check(Keys.usual, "a German keyboard has the keys of the first day in the same places")
	var said := [KEY_Y, KEY_SEMICOLON, KEY_APOSTROPHE, KEY_BRACKETLEFT, KEY_MINUS].map(Keys.called)
	check(said == ["Z", "OE", "AE", "UE", "SS"], "and the letters that only Germans have can be read %s" % [said])
	Keys.stands_in = {}
	Keys.learn_names()
	a.free()

# No text of the game names a wrong key: with all keys changed, no text that is drawn has a key of the first day in the text any more.
func texts_with_keys() -> void:
	var a: Node3D = await new_game()
	for what: String in Keys.names:
		Keys.names[what] = "<%s>" % what
	Keys.usual = false
	Keys.said.clear()
	check(Keys.says("[F] Take the axe") == "[<use>] Take the axe" and Keys.says("[V] Keep V down: into your belt") == "[<melee>] Keep <melee> down: into your belt" and Keys.says("[A / D] Move your hand") == "[<left> / <right>] Move your hand", "keys in brackets and in the text")
	check(Keys.says("Right click throws the scythe") == "<aim> throws the scythe" and Keys.says("press 3 to use") == "press <kit1> to use" and Keys.says("Use one with 3 or 4") == "Use one with <kit1> or <kit2>" and Keys.cap("WASD") == "<forward> <left> <back> <right>", "the mouse, the numbers and WASD")
	check(Keys.says("A FRIEND HAS THE 9 LIVES, AND I'M PLAN $4") == "A FRIEND HAS THE 9 LIVES, AND I'M PLAN $4", "and no other word changes")
	var strings := RegEx.create_from_string("\"((?:[^\"\\\\\\n]|\\\\.)*)\"")
	var left := RegEx.create_from_string("\\[(?:[A-Z0-9]|SPACE|SHIFT|CLICK|RIGHT)(?: / [A-Z])?\\] |\\b(?:[Hh]old|[Pp]ress|[Kk]eep|[Hh]ammer) [B-HJ-Z0-9]\\b(?!\\.)|\\bwith [B-HJ-Z]\\b|\\bwith [1-4] or|\\b(?:SPACE|SHIFT)\\b")
	var wrong := []
	var many := 0
	for file: String in DirAccess.get_files_at("res://game"):
		if not file.ends_with(".gd") or file in ["sfx.gd", "foley.gd", "shapes.gd", "keys.gd"]:
			continue
		for line: String in FileAccess.get_file_as_string("res://game/" + file).split("\n"):
			if line.strip_edges().begins_with("#"):
				continue
			for m in strings.search_all(line):
				var text := m.get_string(1)
				if " " in text and Keys.put(text) != text:
					many += 1
				if " " in text and left.search(Keys.put(text)):
					wrong.append([file, text])
	check(wrong.is_empty() and many > 100, "every text of the game names the player's own key (%d texts) %s" % [many, wrong])
	Keys.learn_names()
	a.free()

# Press once to aim and once more to stop. A player who runs like that stops running when the player stops, shoots or aims.
func once_not_held() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	a.timer = INF
	p.god = true
	for what: String in ["once_aim", "once_sprint"]:
		a.hud.settings.change(what, true)
	Keys.bind_all()
	var tap := func(code: int) -> void:
		p._input(key(code))
		await frames(4)
	await tap.call(-MOUSE_BUTTON_RIGHT)
	await frames(30)
	check(p.aim == 1, "one press, and the player aims (%.2f)" % p.aim)
	await tap.call(-MOUSE_BUTTON_RIGHT)
	await frames(30)
	check(p.aim == 0, "one more, and the player doesn't")
	Input.action_press("forward")
	await tap.call(KEY_SHIFT)
	check(p.sprinting, "one press, and the player runs")
	Input.action_release("forward")
	await frames(10)
	Input.action_press("forward")
	await frames(10)
	check(not p.sprinting and not Input.is_action_pressed("sprint"), "but no longer once the player has stopped")
	Input.action_release("forward")
	for what: String in ["once_aim", "once_sprint"]:
		a.hud.settings.change(what, false)
	Keys.bind_all()
	check(InputMap.event_is_action(key(-MOUSE_BUTTON_RIGHT), "aim"), "and holding the key works again")
	a.free()

func packages() -> void:
	var a: Node3D = await new_game()
	check(Settings.package() == "BEST", "the game starts with the best picture (%s)" % Settings.package())
	var lamp: Light3D = a.bounce.lights.filter(func(l: Variant) -> bool: return is_instance_valid(l) and l.shadow_enabled)[0]
	for name: String in Settings.PACKAGES:
		a.hud.settings.take_package(name)
		await frames(3)
		check(a.Reflections.Glare.calm.enabled == Settings.now.soft and Settings.package() == name and lamp.shadow_enabled == (name != "LOW") and a.air.glow_enabled == (name != "LOW") and a.city.rain.amount == Settings.DROPS[Settings.now.rain], "%s sets everything at once" % name)
	a.hud.settings.change("rain", 0)
	check(Settings.package() == "", "a mixture has no name")
	a.hud.settings.take_package("BEST")
	a.free()

# Guns, enemies and surroundings have a volume each, and a sound that belongs to no group goes the old way.
func quiet_groups() -> void:
	var a: Node3D = await new_game()
	for base: String in ["World", "Rooftop"]:
		for of: String in ["enemies", "around"]:
			var target := AudioServer.get_bus_index(base + " " + of)
			check(target > 0 and AudioServer.get_bus_effect_count(target) == 2, "the first shot already has room")
			for key in ["Rooftop guns", "Blows"]:
				check(AudioServer.get_bus_index(key) > target, "the shot reaches the compressor in the same block")
	for of: String in Mixer.GROUPS:
		a.hud.settings.change(of, 0.5)
	check(Mixer.group("gun_rifle") == "guns" and Mixer.group("groan") == "enemies" and Mixer.group("wind") == "around" and Mixer.group("heart") == "", "each sound has a group")
	for name: String in Mixer.EXTRAS:
		check(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(name)) + 12) < 0.1, name + " follows the slider too")
	var bus: String = Mixer.through("World", "groan")
	check(bus == "World enemies" and absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus)) + 12) < 0.1 and AudioServer.get_bus_send(AudioServer.get_bus_index(bus)) == "World", "half the way up is quieter, on the way to the old bus (%s)" % bus)
	check(Mixer.through("World", "heart") == "World" and Mixer.through("Master", "groan") == "Master", "everything else goes the old way")
	for of: String in Mixer.GROUPS:
		a.hud.settings.change(of, 1.0)
	var guns := AudioServer.get_bus_index("Rooftop guns")
	a.hud.settings.change("around", 0.0)
	Mixer.under_thunder(self, 1.0)
	await frames(6)
	check(is_zero_approx(AudioServer.get_bus_volume_db(guns)), "silent lightning leaves the fight alone")
	a.hud.settings.change("around", 1.0)
	Mixer.under_thunder(self, 1.0)
	await frames(6)
	Mixer.under_thunder(self, 1.0)
	a.hud.settings.change("guns", 0.5)
	await frames(6)
	check(absf(AudioServer.get_bus_volume_db(guns) + 24) < 0.1, "two bolts share one dip under the current gun slider")
	for name in ["Thunder", "Warnings", "Behind enemies"]:
		check(is_zero_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(name))), name + " stays clear under thunder")
	await frames(110)
	check(absf(AudioServer.get_bus_volume_db(guns) + 12) < 0.1, "the fight returns to the new gun level")
	a.hud.settings.change("guns", 1.0)
	a.hud.elsewhere = true
	a.hud.is_loud()
	var hushed := AudioServer.get_bus_volume_db(0)
	a.hud.elsewhere = false
	a.hud.is_loud()
	check(hushed < AudioServer.get_bus_volume_db(0) - 12, "and the game is quiet while the player is in another app (%.0f)" % hushed)
	a.free()

# The player goes to another app and comes back, as the engine says so.
func looks(at_the_game: bool) -> void:
	root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN if at_the_game else NOTIFICATION_APPLICATION_FOCUS_OUT)

# While the player is in another app: the icon asks for the player when a friend comes, and there are fewer frames as long as the game waits.
func other_apps() -> void:
	var a: Node3D = await new_game()
	looks(false)
	check(a.hud.elsewhere and not a.hud.calls(), "a test never lets the icon jump")
	looks(true)
	a.need_mouse = true
	a.playing = true
	check(not a.hud.calls(), "the icon stays quiet while the player is in the game")
	looks(false)
	check(a.hud.calls(), "and asks for a player who is in another app")
	looks(true)
	while not a.loaded:
		await process_frame
	for limit: int in [0, 144, 60]:
		a.hud.settings.change("limit", limit)
		a.playing = true
		await process_frame
		await process_frame
		var plays := Engine.max_fps
		looks(false)
		await process_frame
		await process_frame
		var rests := Engine.max_fps
		var stands := paused and not Settings.bright
		looks(true)
		await process_frame
		check(Settings.bright, "the screen stays on while the player is in the game")
		check(plays == limit and rests == Settings.IDLE and stands and Engine.max_fps == limit, "limit %d: %d frames while the game waits behind another app, and the player's own limit is back in the next frame (%d)" % [limit, rests, Engine.max_fps])
	a.hud.settings.change("limit", 0)
	looks(false)
	a.loaded = false
	await process_frame
	await process_frame
	check(Engine.max_fps == 0, "a game that still loads gets every frame")
	a.loaded = true
	a.Net.host()
	a.coop = a.Coop.new(a, a.Net.us)
	await process_frame
	await process_frame
	check(a.coop != null and Engine.max_fps == Settings.IDLE, "a host who waits for the first friend has fewer frames")
	a.coop.net.here[2] = 1
	a.coop.net.quiet[2] = 0.0
	check(not a.hud.settings.waits(), "but not once a friend is there who fights on")
	var friend = a.Coop.Mate.new(2)
	a.coop.mates[2] = friend
	friend.away = true
	a.hud.settings.rests()
	check(a.hud.settings.waits() and Settings.bright, "a friend in the menu lets the game wait, but the screen stays on for friends")
	a.coop.mates.erase(2)
	friend.free()
	a.coop.net.here.erase(2)
	a.hud.settings.rests()
	check(not Settings.bright, "and may go dark once no friend is here")
	a.coop.end()
	a.free()
	a = await new_game()
	check(a.hud.elsewhere, "the next game knows that the player is still in the other app")
	looks(true)
	a.free()

# The start window on a desktop that the player has enlarged. The smallest text has 14 of the 648 units that the display is high.
func windows() -> void:
	for of: Array in [[1.0, Vector2i(1920, 1032), Vector2i(1440, 900)], [1.0, Vector2i(1280, 720), Vector2i(1440, 900)], [1.0, Vector2i(3840, 2112), Vector2i(1440, 900)], [2.0, Vector2i(3840, 2064), Vector2i(2880, 1800)],
			[1.5, Vector2i(3840, 2088), Vector2i(2160, 1350)], [1.5, Vector2i(1920, 1008), Vector2i(1451, 907)], [1.25, Vector2i(2560, 1390), Vector2i(1800, 1125)], [1.0, Vector2i(), Vector2i(1440, 900)], [0.75, Vector2i(1920, 1032), Vector2i(1440, 900)]]:
		var size := Settings.grows(of[0], of[1])
		var over: float = (of[1].y - size.y) / 2.0 # where the title bar is, 31 dots high on Windows, times the scale
		check(size == of[2] and (of[0] <= 1 or size.x < of[1].x and over > 31 * of[0]), "a desktop at %d%% with room for %s has a window of %s with %d dots over the window, and the smallest letters are as high as %.1f dots at 100%%" % [of[0] * 100, of[1], size, over, 14 * size.y / 648.0 / of[0]])
	var a: Node3D = await new_game()
	for i in Settings.SIZES.size():
		Settings.now.size = i
		check(a.hud.settings.measures() == Settings.SIZES[i], "without an enlarged desktop size %d is %s, dot for dot" % [i, Settings.SIZES[i]])
	Settings.now.size = 0
	a.free()

# With the biggest and the smallest letters nothing on the display lies on anything else, and nothing is off the screen.
func big_letters() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	a.go_to_floor(1)
	a.timer = INF
	a.to_spawn = 0
	a.alive = 20
	a.hud.known = {}
	p.god = true
	p.health = 40
	a.cash = 99999
	p.guns.assign([a.Guns.make("sawed_off", 1), a.Guns.make("pistol")])
	p.loadout.equip(0)
	p.kit.have.assign(["drone", "drone"])
	for big: float in [Settings.ALL.letters[2].x, Settings.ALL.letters[2].y]:
		a.hud.settings.change("letters", big)
		var bad := {}
		var seen := 0
		for k in 12:
			a.hud.signs.rests.clear()
			a.hud.signs.read.clear()
			if k % 4 == 0:
				a.hud.announce("SOMETHING HAPPENED\nand here is what happened", true)
				p.graft.out_of_nothing(a, "brute", p.position + Vector3(2.6, 0.6, 1.2).rotated(Vector3.UP, k))
			p.rotation.y = k * 0.93
			await frames(20)
			var all: Dictionary = a.hud.signs.all()
			seen += int("tag" in all)
			for one: String in all:
				if not Rect2(Vector2.ZERO, a.hud.slate.size).grow(2).encloses(all[one]) and one in ["tag", "arrow", "gun", "health"]:
					bad[one + " off the screen"] = all[one]
				if one in ["tag", "arrow"]:
					for other: String in all:
						if other != one and all[one].intersects(all[other]) and other != "watchers":
							bad["%s on %s" % [one, other]] = [all[one], all[other]]
		check(bad.is_empty() and seen > 0, "letters of %d%%: nothing lies on anything (%s, %d tags) %s" % [roundi(big * 100), a.hud.slate.size, seen, bad])
	a.hud.settings.change("letters", 1.0)
	a.free()

# From 60 to 110 degrees the gun stays where the gun was on the screen, from the hip and down the sights, and a turn of the mouse stays the same.
func wide_view() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	a.timer = INF
	p.god = true
	p.guns.assign([a.Guns.make("rifle")])
	p.loadout.equip(0)
	var on_screen := func() -> Vector2:
		var to: Vector3 = p.gun.transform * (p.hands[0].get_meta("sight") as Vector3)
		return Vector2(to.x, to.y) / -to.z / tan(deg_to_rad(p.camera.fov) / 2)
	for how: String in ["from the hip", "down the sights"]:
		if how == "down the sights":
			Input.action_press("aim")
		var where := []
		var turns := []
		for degrees: float in [80.0, 60.0, 110.0]:
			a.hud.settings.change("fov", degrees)
			await frames(60)
			var all := Vector2.ZERO
			for i in 60: # the hands never hold still
				await physics_frame
				all += on_screen.call() / 60
			where.append(all)
			turns.append(tan(deg_to_rad(p.camera.fov) / 2) / tan(deg_to_rad(p.fov) / 2) if how == "from the hip" else 1.0)
		check(where.all(func(at: Vector2) -> bool: return at.distance_to(where[0]) < 0.06) and turns.all(func(t: float) -> bool: return absf(t - 1) < 0.001), "%s the gun is at the same place on the screen in every view %s" % [how, where])
	Input.action_release("aim")
	a.hud.settings.change("fov", 80.0)
	a.free()
