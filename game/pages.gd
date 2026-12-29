extends RefCounted
# The pages of the menu. The walls of the grave (grave.gd) are too small for everything a player can set, so the walls turn to another page: the tabs stand under CLIMB OUT,
# and the first page is the old menu. CLIMB OUT, QUIT and the tabs are on every page.
#   A new page: a name in NAMES and a function named after the page (write_graphics), which runs when the player opens the page for the first time.
#   A new line: slider(row, ...) on the left wall, button(row, ...) on the right wall, cell(column, row, ...) at the player's feet.
#   A page of another script (the lobby): add("FRIENDS", func() -> void: ...), where the function calls the same three, or grave.put for anything else.
# Whatever is written while a page writes belongs to that page (`owns`), and is only there while the page is open (`shows`).

const Arena := preload("res://game/arena.gd")
const Letters := preload("res://game/letters.gd")
const Settings := preload("res://game/settings.gd")
const FIRST := "MENU"
const TABS := 0.905 # metres from the bottom of the grave
const LEFT := [1.32, 1.055, 0.79, 0.52] # the four grooves, as on the first page
const RIGHT := [1.38, 1.215, 1.05, 0.885, 0.72, 0.555, 0.39] # and the seven buttons across from the grooves
const FEET := {x = [-0.76, 0.0, 0.76], y = [0.755, 0.64, 0.525]}
const TURNS := {line = 0.24, apart = 0.03} # seconds a line needs to turn over, and until the next line follows
const ENDS := 1.5 # when all lines have turned over

var grave: Node3D
var hud: CanvasLayer
var page := FIRST # which one is open
var names: Array[String] = [FIRST, "GRAPHICS"]
var writers := {} # of each page: what writes the page
var writes := "" # the page that is being written, "" for what is on every page
var done := {FIRST: true} # which pages have been written
var turned := 9.0 # seconds since the player opened the page
var line := 0 # how many lines have been written: the lines of a page turn over one after the other
var about: Label3D # what the thing under the player's mouse does, on every page but the first

func _init(on: Node3D) -> void:
	grave = on
	hud = on.hud
	writers = {GRAPHICS = write_graphics}

func add(name: String, writer: Callable) -> void:
	if name not in names:
		names.append(name)
	writers[name] = writer
	done.erase(name)
	hang_tabs()

# The tabs, side by side with the same gaps whatever the names.
func hang_tabs() -> void:
	var size := 0.052
	var gap := 0.13
	var wide: Array = names.map(func(n: String) -> float: return Letters.signs.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x * size / (48 * 0.714))
	var all: float = wide.reduce(func(a: float, b: float) -> float: return a + b, 0.0) + gap * (names.size() - 1)
	for s: Dictionary in grave.spots.filter(func(t: Dictionary) -> bool: return t.has("tab")):
		for n: Node3D in [s.name, s.line]:
			grave.writing.erase(n)
			n.queue_free()
		grave.spots.erase(s)
	var x := -all / 2
	for i in names.size():
		var tab: Dictionary = grave.button(x + wide[i] / 2, TABS, func() -> String: return names[i], opens.bind(names[i]), size, 0.1, 1)
		tab.tab = names[i]
		tab.area = Rect2(x - gap / 2, TABS - 0.055, wide[i] + gap, 0.11)
		tab.long = wide[i] + 0.03 # of the red line
		x += wide[i] + gap

# --- Which page is open ---

func owns(node: Node3D) -> void:
	node.set_meta("page", writes)
	node.set_meta("line", line)

func shows(node: Node3D) -> bool:
	return node.get_meta("page", "") in ["", page]

# Whether the player can use that line right now.
func has(spot: Dictionary) -> bool:
	return spot.get("page", "") in ["", page]

func opens(name: String) -> void:
	if name == page or name not in names:
		return
	page = name
	turned = 0.0
	if not done.get(name):
		done[name] = true
		writes = name
		line = 0
		writers[name].call()
		writes = ""
	grave.reveal()
	grave.shock = maxf(grave.shock, 0.42)
	grave.crumble(26, 0.8)
	grave.noise("soil", 1.12, -5)

# The first page, at once, because the grave always opens with the menu.
func shuts() -> void:
	page = FIRST
	turned = 9.0

# In every frame, after grave.gd has put everything in place: the lines of a new page turn over one after the other, like slabs of earth.
func step(delta: float) -> void:
	var was := turned
	turned += delta
	if was > ENDS:
		return
	for n: Variant in grave.writing:
		if not is_instance_valid(n) or n.get_meta("page", "") != page:
			continue
		var from: float = n.get_meta("line", 0) * TURNS.apart
		var s := clampf((turned - from) / TURNS.line, 0, 1)
		if n.has_meta("moves"): # grave.gd turns the knob of a slider in every frame
			n.visible = s >= 1
			continue
		n.visible = s > 0
		n.basis = (n.get_meta("flat") * Basis(Vector3.RIGHT, -PI / 2 * pow(1 - s, 2))).scaled_local(n.scale)
		if was <= from and turned > from and randf() < 0.4:
			grave.crumble(1, 0.5)
			grave.noise("etch", randf_range(0.9, 1.25), -13)

# --- What a page is written with ---

# Under the player's mouse: what the line does, at the player's feet.
func says(what: String, spot: Dictionary) -> void:
	spot.about = what

# On the left wall, row 0 to 3: a setting to pull along a groove. knob: a kind of make_knob in grave.gd.
func slider(row: int, on: Range, title: String, value: Callable, knob: String, what := "") -> void:
	line += 1
	says(what, grave.slider(0.34, LEFT[row], on, title, value, knob))

# On the right wall, row 0 to 6.
func button(row: int, text: Callable, use: Callable, what := "") -> void:
	line += 1
	says(what, grave.button(-0.36, RIGHT[row], text, use, 0.055, 0.15))

# At the player's feet, three beside each other and three rows: the value on a plate of bone, and the name behind the plate.
func cell(column: int, row: int, plate: Callable, title: String, use: Callable, what := "") -> void:
	line += 1
	says(what, grave.cell(FEET.x[column] - 0.32, FEET.y[row], plate, func() -> String: return title, use))

# A setting with a few choices, as a button: each click takes the next. words: for each choice, or a function that says the words.
func choice(row: int, of: String, title: String, words: Variant, what := "") -> void:
	var text := func() -> String:
		var now: Variant = Settings.now[of]
		return title + ": " + (words.call(now) if words is Callable else words[now])
	button(row, text, func() -> void: hud.settings.turn(of), what)

# The last button of a page: everything on the page as on the first day.
func start_values(of: Array, sliders: Array = []) -> void:
	button(6, func() -> String: return "START VALUES", func() -> void:
		hud.settings.start_values(of)
		for s: Array in sliders:
			s[0].value = s[1]
		grave.crumble(20, 1.0), "Everything on this page as on the first day")

# --- The pages ---

const ON := {true: "ON", false: "OFF"}

func write_graphics() -> void:
	var settings = hud.settings
	slider(0, settings.slider("lines"), "SHARPNESS", func(v: float) -> String: return "%d" % minf(v, maxf(grave.get_window().size.y, 540)), "knife", "How many lines the picture has. Fewer are faster, and the letters stay sharp")
	slider(2, hud.brightness, "BRIGHTNESS", func(v: float) -> String: return "%d%%" % roundi(v * 100), "candle")
	choice(0, "rhythm", "VSYNC", ON, "Off: more frames, and the picture may tear")
	choice(1, "limit", "FRAME LIMIT", func(n: int) -> String: return str(n) if n else "NONE", "A cooler and quieter computer")
	choice(2, "gives", "LESS SHARP WHEN SLOW", ON, "On: the game takes away lines for a moment when frames come late")
	choice(3, "full", "SCREEN", ["WINDOW", "BORDERLESS", "FULL"], "Borderless: other apps come up fast. Full: only the game")
	button(4, func() -> String: return "ON SCREEN %d OF %d" % [mini(Settings.now.screen + 1, DisplayServer.get_screen_count()), DisplayServer.get_screen_count()] if DisplayServer.get_screen_count() > 1 else "", func() -> void: settings.turn("screen"))
	button(5, func() -> String: return "WINDOW: %d X %d" % [settings.SIZES[Settings.now.size].x, settings.SIZES[Settings.now.size].y] if Settings.now.full == 0 else "", func() -> void: settings.turn("size"))
	start_values(["lines", "rhythm", "limit", "gives"], [[hud.brightness, 0.5]])
