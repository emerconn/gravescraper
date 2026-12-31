extends "res://game/trial_page.gd"
# HOW TO PLAY: the page in the player's grave with every move of the game (lessons.gd). A click loads a small situation for the move, in a new game, and `mark` on the display (hud.gd)
# says what to do until the player has done the move. A move that the player has done once, wherever that was, is crossed off. What is a surprise stays scratched out until the player has
# met the thing. Every app has this page, also the apps from the stores.

const Lessons := preload("res://game/lessons.gd")
const DONE := Color("c4362a")
const NEXT := KEY_ENTER # the lesson after the one that is done

var ready_at := 0 # when the last command of the lesson was done, in ms
var learnt_at := -1.0 # seconds since the player has done what the lesson wants, or -1

func _process(delta: float) -> void:
	if Lessons.now < 0:
		learnt_at = -1.0
	elif learnt_at >= 0:
		learnt_at += delta
	elif arena.hud.console.todo or not arena.loaded: # the commands of the lesson still run, and nothing of that is the player's doing
		ready_at = Time.get_ticks_msec()
	elif Lessons.done(arena.hud, ready_at):
		learnt_at = 0.0
		arena.play("paper_done")

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or arena.hud.console.visible or event.is_command_or_control_pressed():
		return
	if visible and event.keycode == KEY_ESCAPE:
		closes()
	elif not visible and learnt_at >= 0 and event.keycode in [NEXT, KEY_KP_ENTER] and not get_tree().paused and not arena.hud.asks():
		goes_on()
	else:
		return
	get_viewport().set_input_as_handled()

func starts(i: int) -> void:
	if arena.coop or Lessons.ALL[i][Lessons.RUNS] == "friend": # nothing starts anew while friends are here
		return
	Trials.now = -1
	Lessons.now = i
	arena.playing = true
	arena.start_over()

# The next move that the player hasn't done yet, or the list when nothing is left.
func goes_on() -> void:
	var i := Lessons.next_after(arena.hud, Lessons.now)
	if i >= 0:
		starts(i)
	else:
		opens()

# Back to the menu, for a real climb.
func stops() -> void:
	Lessons.now = -1
	arena.playing = false
	arena.start_over()

# --- What the page looks like ---

func build() -> void:
	clears()
	build_list()

func build_list() -> void:
	dark(0.93)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 14)
	add_child(all)
	all.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 30)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	all.add_child(top)
	var title := text("HOW TO PLAY", 48, BONE, Letters.heavy)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	var known := range(Lessons.ALL.size()).filter(func(i: int) -> bool: return Lessons.knows(arena.hud, i))
	top.add_child(text("%d OF %d DONE" % [known.size(), Lessons.ALL.size()], 20, DONE.lightened(0.2)))
	if Lessons.now >= 0:
		top.add_child(button("STOP THE LESSON", PAPER, stops))
	top.add_child(button("ESC  BACK", PAPER, closes))
	all.add_child(text("Click a move, and the tower makes room for the lesson. A few things up there want to meet you first." if not arena.coop else "With friends nothing can be loaded: read here, and try up there.", 18, DIM))
	var both := HBoxContainer.new()
	both.size_flags_vertical = SIZE_EXPAND_FILL
	both.add_theme_constant_override("separation", 22)
	all.add_child(both)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 6)
	names.custom_minimum_size.x = 300
	both.add_child(names)
	if group not in Lessons.groups():
		group = Lessons.ALL[maxi(Lessons.now if Lessons.now >= 0 else Lessons.next_after(arena.hud, -1), 0)][Lessons.GROUP]
	for g in Lessons.groups():
		var of := range(Lessons.ALL.size()).filter(func(i: int) -> bool: return Lessons.ALL[i][Lessons.GROUP] == g)
		var b := button("%s  %d/%d" % [g, of.filter(func(i: int) -> bool: return i in known).size(), of.size()], PAPER if g == group else PAPER.darkened(0.45), func() -> void:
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
	for i in Lessons.ALL.size():
		if Lessons.ALL[i][Lessons.GROUP] == group:
			rows.add_child(row(i))

# The move, the key in the player's own keys, and what to know. Scratched out while the thing is still a surprise.
func row(i: int) -> Control:
	var of: Array = Lessons.ALL[i]
	var knows := Lessons.knows(arena.hud, i)
	var hidden: bool = of[Lessons.SECRET] and not knows
	var loads: bool = not hidden and not arena.coop and of[Lessons.RUNS] != "friend"
	var on := PanelContainer.new()
	var plain := sheet(Color("16110f") if knows or hidden else Color("241a15"))
	var warm := sheet(Color("4a1a12"))
	for s: StyleBoxFlat in [plain, warm]:
		s.border_width_left = 9
		s.border_color = DONE if knows else Color("2a221a") if hidden else AMBER
		s.content_margin_left = 22
	on.add_theme_stylebox_override("panel", plain)
	if loads:
		on.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		on.mouse_entered.connect(func() -> void: on.add_theme_stylebox_override("panel", warm))
		on.mouse_exited.connect(func() -> void: on.add_theme_stylebox_override("panel", plain))
		on.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				starts(i))
	var lines := VBoxContainer.new()
	lines.mouse_filter = MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", 2)
	on.add_child(lines)
	var head := HBoxContainer.new()
	head.mouse_filter = MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 14)
	lines.add_child(head)
	head.add_child(text(of[Lessons.TITLE] if not hidden else scratched(of[Lessons.TITLE]), 20, Color("4a3d30") if hidden else DIM if knows else AMBER))
	if knows:
		head.add_child(text("DONE", 20, DONE, Letters.heavy))
	if of[Lessons.RUNS] == "friend":
		head.add_child(text("with a friend", 17, DIM))
	if hidden:
		lines.add_child(text("You will find out.", 17, Color("5a4c3c")))
		return on
	var tag: String = of[Lessons.TAG]
	var keys := HBoxContainer.new()
	keys.mouse_filter = MOUSE_FILTER_IGNORE
	keys.add_theme_constant_override("separation", 9)
	lines.add_child(keys)
	var cap := PanelContainer.new() # the key, as on the display
	cap.mouse_filter = MOUSE_FILTER_IGNORE
	cap.add_theme_stylebox_override("panel", sheet(DIM if knows else BONE, 8, 1))
	cap.add_child(text(Keys.cap(tag.get_slice("]", 0).substr(1)), 17, INK))
	keys.add_child(cap)
	keys.add_child(text(Keys.says(tag.substr(tag.find("]") + 2)), 17, DIM if knows else BONE))
	var l := text(of[Lessons.KNOW], 17, DIM if knows else BONE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(l)
	return on

# As long as the words are, so that the page looks like a page with something scratched out.
func scratched(what: String) -> String:
	return " ".join(Array(what.split(" ")).map(func(word: String) -> String: return "▬".repeat(maxi(word.length(), 2))))
