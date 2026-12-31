extends Control
# The page with the things to try (trials.gd): the list in the player's grave, and the card on which the player says GOOD, BAD or SKIP while the game stands
# still. T opens the card while the player tries something, and the list otherwise. Apps for the stores have no such page (version.gd).

const Trials := preload("res://game/trials.gd")
const Letters := preload("res://game/letters.gd")
const Version := preload("res://game/version.gd")
const Keys := preload("res://game/keys.gd")
const BONE := Color("e9e0c9")
const DIM := Color("9c947f")
const AMBER := Color("ffb347")
const PAPER := Color("d6c79c")
const INK := Color("2b1c12")
const KEYS := {KEY_G: "good", KEY_B: "bad", KEY_S: "skip", KEY_R: "again", KEY_N: "next", KEY_L: "list", KEY_X: "stop"}

var arena: Node3D
var about := -1 # the thing on the card, or -1 while the page shows the list
var group := ""
var entry: LineEdit # what is wrong, in a few words
static var drafts := {} # and what the player has typed without a verdict, to look at the thing once more

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP # no click gets through to the grave
	hide()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or arena.hud.console.visible or event.is_command_or_control_pressed():
		return
	var typing := entry != null and is_instance_valid(entry) and entry.has_focus()
	if not visible:
		if event.keycode != KEY_T or not arena.loaded or not has_key() or arena.hud.grave and arena.hud.grave.pages.waits_for: # a test may have no grave
			return
		opens(Trials.now)
	elif event.keycode == KEY_ESCAPE:
		closes()
	elif typing:
		return
	elif event.keycode == KEY_T:
		closes()
	elif about >= 0 and event.keycode in KEYS:
		does(KEYS[event.keycode])
	else:
		return
	get_viewport().set_input_as_handled()

# Whether T still opens the page. The player may have given T to an action, and THINGS TO TRY in the grave opens the page as well.
static func has_key() -> bool:
	return not Keys.now.values().any(func(codes: Array) -> bool: return KEY_T in codes)

# i: the card of that thing, or -1 for the list.
func opens(i := -1) -> void:
	about = i
	show()
	build()

func closes() -> void:
	hide()
	clears()

func clears() -> void:
	entry = null
	for c in get_children():
		c.queue_free()
		remove_child(c)

# For the console: starts the thing with the given words in the title.
func tries(words: String) -> String:
	if not words:
		opens()
		return "%d things to try" % Trials.ALL.size()
	for i in Trials.ALL.size():
		if words.to_lower() in Trials.ALL[i][2].to_lower():
			starts(i)
			return Trials.ALL[i][2]
	return "There is nothing to try with the words " + words

# A whole new game, so that nothing is left of what the player tried before.
func starts(i: int) -> void:
	if arena.coop or Trials.ALL[i][3] == "friend": # nothing starts anew while friends are here
		opens(i)
		return
	Trials.now = i
	Trials.Lessons.now = -1
	arena.playing = Trials.ALL[i][3] != ""
	arena.start_over()

func does(what: String) -> void:
	match what:
		"bad":
			if not entry.text.strip_edges():
				entry.grab_focus()
				entry.edit()
				entry.placeholder_text = "What is wrong? A few words, then Enter"
				return
			judges("bad")
		"good", "skip": judges(what)
		"again": starts(about)
		"next": goes_on()
		"list": opens()
		"stop":
			Trials.now = -1
			if arena.coop: # friends came while the player tried something, and play on
				closes()
				return
			arena.playing = false
			arena.start_over()

func judges(verdict: String) -> void:
	Trials.judge(about, verdict, entry.text.strip_edges(), Version.text())
	drafts.erase(about)
	goes_on()

func goes_on() -> void:
	var i := Trials.next_after(about)
	if i >= 0:
		starts(i)
	else:
		opens()

# --- What the page looks like ---

func build() -> void:
	clears()
	if about >= 0:
		build_card()
	else:
		build_list()

func text(what: String, size: int, color := BONE, font: Font = Letters.plain) -> Label:
	var l := Label.new()
	l.text = what
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	return l

func sheet(color: Color, wide := 14.0, high := 10.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.content_margin_left = wide
	s.content_margin_right = wide
	s.content_margin_top = high
	s.content_margin_bottom = high
	return s

func button(what: String, color: Color, use: Callable) -> Button:
	var b := Button.new()
	b.text = what
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_override("font", Letters.plain)
	b.add_theme_font_size_override("font_size", 20)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, INK if state == "font_color" else Color("8c0f0a"))
	b.add_theme_stylebox_override("normal", sheet(color, 12, 6))
	b.add_theme_stylebox_override("hover", sheet(color.lightened(0.25), 12, 6))
	b.add_theme_stylebox_override("pressed", sheet(color.lightened(0.4), 12, 6))
	b.pressed.connect(use)
	return b

func dark(share: float) -> void:
	var back := ColorRect.new()
	back.color = Color(0.03, 0.025, 0.025, share)
	back.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(back)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

# What the player tries, the words to look for, and the verdict, low on the view so that the player still sees the thing.
func build_card() -> void:
	dark(0.35)
	var of: Array = Trials.ALL[about]
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", sheet(Color(0.05, 0.035, 0.03, 0.95), 22, 16))
	add_child(card)
	card.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 26)
	card.grow_horizontal = GROW_DIRECTION_BOTH
	card.grow_vertical = GROW_DIRECTION_BEGIN
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	rows.custom_minimum_size.x = 720
	card.add_child(rows)
	rows.add_child(text(of[2], 30, AMBER, Letters.heavy))
	var look := text(Keys.says(of[5]), 20)
	look.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(look)
	entry = LineEdit.new()
	entry.text = drafts.get(about, Trials.words_of(about))
	entry.keep_editing_on_text_submit = true # or nothing can be typed any more after Enter without words
	entry.placeholder_text = "What is wrong, in a few words"
	entry.add_theme_font_override("font", Letters.plain)
	entry.add_theme_font_size_override("font_size", 20)
	entry.add_theme_color_override("font_color", INK)
	entry.add_theme_color_override("font_placeholder_color", Color(INK, 0.6))
	entry.add_theme_color_override("caret_color", INK)
	entry.add_theme_stylebox_override("normal", sheet(PAPER, 12, 7))
	entry.add_theme_stylebox_override("focus", sheet(Color("f2e6c0"), 12, 7))
	entry.text_changed.connect(func(words: String) -> void: drafts[about] = words)
	entry.text_submitted.connect(func(_words: String) -> void: does("bad"))
	rows.add_child(entry)
	var verdicts := HBoxContainer.new()
	verdicts.add_theme_constant_override("separation", 8)
	rows.add_child(verdicts)
	for b: Array in [["G  GOOD", Trials.MARKS.good, "good"], ["B  BAD", Trials.MARKS.bad, "bad"], ["S  SKIP", Trials.MARKS.skip, "skip"], [], ["R  AGAIN", PAPER, "again"], ["N  NEXT", PAPER, "next"], ["L  LIST", PAPER, "list"], ["X  STOP", PAPER, "stop"]]:
		if not b:
			var gap := Control.new()
			gap.size_flags_horizontal = SIZE_EXPAND_FILL
			verdicts.add_child(gap)
		elif b[2] != "stop" or Trials.now >= 0:
			verdicts.add_child(button(b[0], b[1], does.bind(b[2])))

func build_list() -> void:
	dark(0.93)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 14)
	add_child(all)
	all.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 30)
	var top := HBoxContainer.new()
	all.add_child(top)
	var title := text("THINGS TO TRY", 48, BONE, Letters.heavy)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	var counted := {"": 0, "good": 0, "bad": 0, "skip": 0}
	for i in Trials.ALL.size():
		counted[Trials.mark_of(i)] += 1
	for k: Array in [["%d OPEN" % counted[""], BONE], ["%d GOOD" % counted.good, Trials.MARKS.good], ["%d BAD" % counted.bad, Trials.MARKS.bad], ["%d SKIPPED" % counted.skip, Trials.MARKS.skip]]:
		top.add_child(text(k[0] + "   ", 20, k[1]))
	top.add_child(button("ESC  BACK", PAPER, closes))
	var both := HBoxContainer.new()
	both.size_flags_vertical = SIZE_EXPAND_FILL
	both.add_theme_constant_override("separation", 22)
	all.add_child(both)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 6)
	names.custom_minimum_size.x = 220
	both.add_child(names)
	if group not in Trials.groups():
		var first: int = Trials.now if Trials.now >= 0 else maxi(Trials.next_after(-1), 0)
		group = Trials.ALL[first][1]
	for g in Trials.groups():
		var open := range(Trials.ALL.size()).filter(func(i: int) -> bool: return Trials.ALL[i][1] == g and Trials.mark_of(i) == "").size()
		var b := button("%s%s" % [g, "  %d" % open if open else ""], PAPER if g == group else PAPER.darkened(0.45), func() -> void:
			group = g
			build())
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		names.add_child(b)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	both.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 7)
	scroll.add_child(rows)
	for i in Trials.ALL.size():
		if Trials.ALL[i][1] == group:
			rows.add_child(row(i))

# One click on the row starts the thing.
func row(i: int) -> Control:
	var of: Array = Trials.ALL[i]
	var verdict := Trials.mark_of(i)
	var on := PanelContainer.new()
	on.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var plain := sheet(Color("241a15") if verdict == "" else Color("16110f"))
	var warm := sheet(Color("4a1a12"))
	for s: StyleBoxFlat in [plain, warm]:
		s.border_width_left = 9
		s.border_color = Trials.MARKS.get(verdict, Color("5a4a34"))
		s.content_margin_left = 22
	on.add_theme_stylebox_override("panel", plain)
	on.mouse_entered.connect(func() -> void: on.add_theme_stylebox_override("panel", warm))
	on.mouse_exited.connect(func() -> void: on.add_theme_stylebox_override("panel", plain))
	on.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			starts(i))
	var lines := VBoxContainer.new()
	lines.mouse_filter = MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", 2)
	on.add_child(lines)
	lines.add_child(text(of[2] + ("   with a friend" if of[3] == "friend" else ""), 20, AMBER if verdict == "" else DIM))
	for what: String in [Keys.says(of[5])] + ([Trials.words_of(i)] if Trials.words_of(i) else []):
		var l := text(what, 17, (BONE if verdict == "" else DIM) if what == Keys.says(of[5]) else Trials.MARKS.bad)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lines.add_child(l)
	return on
