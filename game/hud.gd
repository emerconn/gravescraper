extends CanvasLayer

const Console := preload("res://game/console.gd")
const Shop := preload("res://game/shop.gd")
const SETTINGS := "user://settings.cfg"

var health := label(34, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_BOTTOM)
var ammo := label(34, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_BOTTOM)
var score := label(26, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)
var wave := label(26, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_TOP)
var cross := label(26, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER)
var marker := label(44, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER)
var banner := label(56, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_TOP)
var menu := label(34, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER)
var prompt := label(28, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_BOTTOM)
var power := label(26, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_BOTTOM)
var boss := ProgressBar.new()
var console := Console.new()
var options := VBoxContainer.new()
var sensitivity := HSlider.new() # multiplies the player's base sensitivity
var red := ColorRect.new()
var dim := ColorRect.new()
var arrow := Polygon2D.new() # points at whatever just hit you

func label(size: int, h: HorizontalAlignment, v: VerticalAlignment) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.horizontal_alignment = h
	l.vertical_alignment = v
	return l

func _ready() -> void:
	red.color = Color(1, 0, 0.1)
	dim.color = Color(0.02, 0.03, 0.08, 0.7)
	for c: Control in [red, health, ammo, score, wave, cross, marker, banner, prompt, power, boss, dim, menu]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		var margin := 0 if c is ColorRect or c == cross or c == marker else 24
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, margin)
	arrow.polygon = [Vector2(-28, -110), Vector2(0, -140), Vector2(28, -110), Vector2(0, -120)]
	arrow.color = Color("ff3040")
	arrow.modulate.a = 0
	add_child(arrow)
	banner.offset_top = 110
	prompt.offset_bottom = -170
	power.modulate = Color("ffd84a")
	boss.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	boss.offset_left = -260
	boss.offset_right = 260
	boss.offset_top = 28
	boss.offset_bottom = 48
	boss.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("c02020")
	boss.add_theme_stylebox_override("fill", fill)
	cross.text = "+"
	marker.text = "×"
	red.modulate.a = 0
	marker.modulate.a = 0
	banner.modulate.a = 0
	build_options()
	add_child(console)
	console.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 24)

func build_options() -> void:
	var title := label(26, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER)
	sensitivity.min_value = 0.1
	sensitivity.max_value = 3
	sensitivity.step = 0.1
	sensitivity.custom_minimum_size = Vector2(360, 32)
	sensitivity.value_changed.connect(func(v: float) -> void: title.text = "Mouse sensitivity %.1f" % v)
	var config := ConfigFile.new()
	config.load(SETTINGS) # missing on the first run, which leaves the default
	sensitivity.value = config.get_value("mouse", "sensitivity", 1.0)
	sensitivity.value_changed.emit(sensitivity.value) # sets the title even if the value is unchanged
	sensitivity.value_changed.connect(func(v: float) -> void:
		config.set_value("mouse", "sensitivity", v)
		config.save(SETTINGS))
	options.mouse_filter = Control.MOUSE_FILTER_STOP # a near miss shouldn't start the game
	options.add_child(title)
	options.add_child(sensitivity)
	add_child(options)
	options.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)

func refresh(arena: Node3D, paused: bool) -> void:
	var p = arena.player
	var perks := ""
	for id: String in p.perks:
		perks += Shop.PERKS[id].name + "\n"
	health.text = perks + "HP %d" % p.health
	health.modulate = Color("ff5566") if p.health <= 30 else Color.WHITE
	var g: Dictionary = p.weapon()
	var count := "%d / %d" % [g.ammo, g.reserve]
	if g.stats.get("mode") == "swing":
		count = ""
	elif p.reloading > 0:
		count = "OVERHEATED" if g.stats.has("heat") else "RELOADING"
	elif g.stats.has("heat"):
		count = "%d   HEAT %d%%" % [g.ammo, p.heat * 100]
	var other := ""
	if p.guns.size() > 1:
		other = "[Q] %s\n" % p.guns[1 - p.slot].stats.name
	ammo.text = "%s%s\n%s" % [other, g.stats.name, count]
	score.text = "$%d\nSCORE %d\nBEST %d" % [arena.cash, arena.score, arena.best]
	prompt.text = arena.shop.prompt() if arena.shop and not arena.over else ""
	prompt.modulate = Color.WHITE if arena.shop and arena.cash >= arena.shop.price() else Color("ff7766")
	power.text = ("INSTA-KILL %d   " % ceili(arena.insta) if arena.insta > 0 else "") + ("DOUBLE POINTS %d" % ceili(arena.double) if arena.double > 0 else "")
	boss.visible = is_instance_valid(arena.boss) and arena.boss.health > 0
	if boss.visible:
		boss.max_value = arena.boss.max_health
		boss.value = arena.boss.health
	wave.text = "FLOOR %d\n%s" % [maxi(arena.wave, 1), "CLIMB" if arena.next else "ZOMBIES %d" % (arena.alive + arena.to_spawn)]
	dim.visible = paused or arena.over
	menu.visible = dim.visible
	options.visible = paused # needs a free cursor
	cross.visible = not dim.visible
	if arena.over:
		menu.text = "YOU DIED\nFloor %d   Score %d   Best %d\n\nClick to play again\n\nThis was tower %d\nAdd ?seed=%d to the address to replay it" % [arena.wave, arena.score, arena.best, arena.tower_seed, arena.tower_seed]
	else:
		menu.text = "GRAVESCRAPER\nClick to play\n\nWASD move   Mouse aim   Left click shoot\nSpace jump   R reload   Q swap guns   E buy   Esc pause   ` console\n\nClear each floor to climb the tower\nKills earn money for guns, perks and Pack-a-Punch"

func fade(c: CanvasItem, from: float, hold: float, time: float) -> void:
	c.modulate.a = from
	create_tween().tween_property(c, "modulate:a", 0.0, time).set_delay(hold)

func hit_marker(head: bool) -> void:
	marker.modulate = Color("ffcf40") if head else Color.WHITE
	fade(marker, 1, 0.04, 0.12)

func hurt_flash(angle: float) -> void:
	arrow.position = red.size / 2
	arrow.rotation = angle
	fade(arrow, 1, 0.4, 0.4)
	fade(red, 0.35, 0, 0.35)

func announce(text: String) -> void:
	banner.text = text
	fade(banner, 1, 1.2, 0.6)
