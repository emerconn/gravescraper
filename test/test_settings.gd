extends "res://test/test_fps.gd"
# Every setting of the player (settings.gd) and every page of the menu (pages.gd): each setting takes each value, is saved and is there again in the next game, and a broken file never stops the game.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_settings.gd -- settings    With the name of a function at the end, only the named function.

const Settings := preload("res://game/settings.gd")

func _initialize() -> void:
	Settings.path = "user://settings_of_the_suite.cfg"
	DirAccess.remove_absolute(Settings.path)
	Settings.load_all()
	for part: String in Array(OS.get_cmdline_user_args()).filter(has_method) if OS.get_cmdline_user_args().size() > 1 else ["every_value", "broken_files", "every_page"]:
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
	check(Settings.ALL.keys().all(func(what: String) -> bool: return Settings.now[what] == Settings.ALL[what][1]), "and back to the start values")
	a.free()

# A file of an older version, a file that a player has written by hand, and rubbish.
func broken_files() -> void:
	for text: String in ["[video]\nlines=\"many\"\nlimit=17\nfull=true\nrhythm=3\nbrightness=\"dark\"\n[mouse]\nsensitivity=[1, 2]\n[score]\nbest=\"all\"\nouts=7\n[learnt]\nx=\"y\"\n[sound]\nvolume=1\n", "[video\nlines=", "\u0000\u0001 nothing at all", ""]:
		FileAccess.open(Settings.path, FileAccess.WRITE).store_string(text)
		var a: Node3D = await new_game()
		check(Settings.now.lines == 1200.0 and Settings.now.limit == 0 and Settings.now.rhythm == true and a.hud.sensitivity.value == 1.0 and a.hud.volume.value == 1.0 and a.hud.outs == [] and a.best is int, "a broken file is the start values (%s)" % text.left(12).c_escape())
		check(Settings.now.full == 1, "and full screen stays full screen")
		a.free()
	DirAccess.remove_absolute(Settings.path)
	Settings.load_all()

# Every page opens, everything on a page says something short enough, and every button can be pressed.
func every_page() -> void:
	var a: Node3D = await new_game()
	a.hud.lie_down()
	var g = a.hud.grave
	g.open("pause")
	await frames(4)
	g.react(0.016)
	check(g.pages.page == "MENU" and g.spots.any(func(s: Dictionary) -> bool: return g.pages.has(s) and s.name.text == "QUIT"), "the menu opens on the first page")
	for name: String in g.pages.names:
		g.pages.opens(name)
		g.react(0.016)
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
	g.shut()
	a.free()
