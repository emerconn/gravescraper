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
const Keys := preload("res://game/keys.gd")
const FIRST := "MENU"
const TABS := 0.905 # metres from the bottom of the grave
const LEFT := [1.32, 1.055, 0.79, 0.52] # the four grooves, as on the first page
const RIGHT := [1.38, 1.215, 1.05, 0.885, 0.72, 0.555, 0.39] # and the seven buttons across from the grooves
const FEET := {x = [-0.76, 0.0, 0.76], y = [0.755, 0.64, 0.525]}
const TURNS := {line = 0.24, apart = 0.03} # seconds a line needs to turn over, and until the next line follows
const ENDS := 1.5 # when all lines have turned over
const ROOM := 2.5 # metres for all tabs together

var grave: Node3D
var hud: CanvasLayer
var page := FIRST # which one is open
var names: Array[String] = [FIRST, "GRAPHICS", "CONTROLS", "COMFORT", "SOUND"]
var writers := {} # of each page: what writes the page
var doors := {} # of a tab that leads out of the grave (yew.gd): what a click does, instead of opening a page
var shut := {} # tabs that lead nowhere now, so nobody sees the tab
var writes := "" # the page that is being written, "" for what is on every page
var done := {FIRST: true} # which pages have been written
var turned := 9.0 # seconds since the player opened the page
var line := 0 # how many lines have been written: the lines of a page turn over one after the other
var waits_for := "" # the action that gets the next key the player presses
var clash: Array = [] # actions that share a key

func _init(on: Node3D) -> void:
	grave = on
	hud = on.hud
	writers = {GRAPHICS = write_graphics, CONTROLS = write_controls, COMFORT = write_comfort, SOUND = write_sound}

func add(name: String, writer: Callable) -> void:
	if name not in names:
		names.append(name)
	writers[name] = writer
	done.erase(name)
	hang_tabs()

# A tab that opens no page.
func door(name: String, leads: Callable) -> void:
	doors[name] = leads

# Whether the player may go through there now.
func bars(name: String, much: bool) -> void:
	if shut.has(name) != much:
		if much:
			shut[name] = true
		else:
			shut.erase(name)
		hang_tabs()

# The page is gone, with everything that was written on the page.
func drop(name: String) -> void:
	if name not in names:
		return
	names.erase(name)
	for n: Variant in grave.writing.duplicate():
		if is_instance_valid(n) and n.get_meta("page", "") == name:
			grave.writing.erase(n)
			n.queue_free()
	grave.spots.assign(grave.spots.filter(func(s: Dictionary) -> bool: return s.get("page", "") != name))
	hang_tabs()
	if page == name:
		shuts()
		grave.reveal()

# The tabs, side by side with the same gaps whatever the names.
func hang_tabs() -> void:
	var tabs: Array = names + doors.keys().filter(func(name: String) -> bool: return not shut.has(name))
	var long: float = tabs.reduce(func(sum: float, n: String) -> float: return sum + Letters.signs.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x / (48 * 0.714), 0.0)
	var fits := minf(1, ROOM / (long * 0.052 + 0.13 * (tabs.size() - 1))) # with FRIENDS and more the letters get a little smaller, or the outer tabs would stand in the side walls
	var size := 0.052 * fits
	var gap := 0.13 * fits
	var wide: Array = tabs.map(func(n: String) -> float: return Letters.signs.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x * size / (48 * 0.714))
	var all: float = wide.reduce(func(a: float, b: float) -> float: return a + b, 0.0) + gap * (tabs.size() - 1)
	for s: Dictionary in grave.spots.filter(func(t: Dictionary) -> bool: return t.has("tab")):
		for n: Node3D in [s.name, s.line]:
			grave.writing.erase(n)
			n.queue_free()
		grave.spots.erase(s)
	var x := -all / 2
	for i in tabs.size():
		var tab: Dictionary = grave.button(x + wide[i] / 2, TABS, func() -> String: return tabs[i], opens.bind(tabs[i]), size, 0.1, 1)
		tab.tab = tabs[i]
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
	if name in doors:
		doors[name].call()
		return
	if name == page or name not in names:
		return
	page = name
	turned = 0.0
	waits_for = ""
	if not done.get(name):
		done[name] = true
		writes = name
		line = 0
		writers[name].call()
		writes = ""
	grave.reveal()
	grave.shock = maxf(grave.shock, 0.42)
	grave.crumble(26, 0.8)
	grave.noise("turn_page")

# The first page, at once, because the grave always opens with the menu.
func shuts() -> void:
	page = FIRST
	turned = 9.0
	waits_for = ""

# In every frame, after grave.gd has put everything in place: the lines of a new page turn over one after the other, like slabs of earth.
func step(delta: float) -> void:
	if page == "COMFORT":
		for n: Variant in grave.writing:
			if is_instance_valid(n) and n.has_meta("tells"):
				n.modulate = Color(Settings.tell(n.get_meta("tells")))
			elif is_instance_valid(n) and n.has_meta("samples"):
				for bar: Node3D in n.get_children():
					var of: int = bar.get_meta("cross")
					bar.visible = of == Settings.now.cross or of == -1 and Settings.now.cross < 3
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
		n.visible = s > 0 and not n.has_meta("bare")
		n.basis = (n.get_meta("flat") * Basis(Vector3.RIGHT, -PI / 2 * pow(1 - s, 2))).scaled_local(n.scale)
		if was <= from and turned > from and randf() < 0.4:
			grave.crumble(1, 0.5)
			grave.noise("line_flick", randf_range(0.77, 1.21))

# --- What a page is written with ---

# What the line does, for the player whose mouse is on the line. The text stands under CLIMB OUT.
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
	slider(0, settings.packages(), "ALL", func(_v: float) -> String: return Settings.package() if Settings.package() else "MY OWN", "stone", "Everything on this page at once. LOW is for weak computers")
	slider(1, settings.slider("lines"), "SHARPNESS", func(v: float) -> String: return "%d" % minf(hud.arena.lines.near(v), maxf(grave.get_window().size.y, 540)), "knife", "How many lines the picture has. Fewer are much faster, and the letters stay sharp")
	slider(2, hud.brightness, "BRIGHTNESS", func(v: float) -> String: return "%d%%" % roundi(v * 100), "candle")
	choice(0, "rhythm", "VSYNC", ["OFF", "ON", "FAST"], "Fast: aiming follows the mouse sooner. Off: the picture may tear" if Settings.has_fast else "Off: more frames, and the picture may tear")
	choice(1, "limit", "FRAME LIMIT", func(n: int) -> String: return str(n) if n else "AUTO (%d)" % Settings.limits() if Settings.limits() else "NONE", "Fewer frames keep the computer cool and quiet")
	choice(2, "gives", "LESS SHARP WHEN SLOW", ON, "On: the game takes away lines for a moment when frames come late")
	choice(3, "full", "SCREEN", ["WINDOW", "BORDERLESS", "FULL"], "Borderless: other apps come up fast. Full: only the game")
	button(4, func() -> String: return "ON SCREEN %d OF %d" % [grave.get_window().current_screen + 1, DisplayServer.get_screen_count()] if DisplayServer.get_screen_count() > 1 else "", func() -> void: settings.turn("screen"))
	button(5, func() -> String: return "WINDOW: %d X %d" % [settings.measures().x, settings.measures().y] if Settings.now.full == 0 else "", func() -> void: settings.turn("size"))
	var six := [["shadows", "SHADOWS", "Of the lamps. The moon always throws shadows"], ["fog", "FOG", "The haze between the player and the city"], ["reflections", "REFLECTIONS", "Puddles and steel show lamps and enemies, or only the light around"],
		["rain", "RAIN", "How many drops fall"], ["glow", "GLOW", "The halo of lamps and eyes"], ["mess", "BLOOD AND DUST", "How many blocks fly and stay"]]
	for i in six.size():
		var of: Array = six[i]
		var words: Array = ["NONE", "LOW", "HIGH"] if of[0] in ["shadows", "fog"] else ["OFF", "", "ON"] if of[0] in ["reflections", "glow"] else ["LOW", "MEDIUM", "HIGH"]
		cell(i % 3, i / 3, func() -> String: return words[Settings.now[of[0]]], of[1], func() -> void: settings.turn(of[0]), of[2])
	cell(0, 2, func() -> String: return "SHARP" if Settings.now.crisp else "SMOOTH", "UPSCALING", func() -> void: settings.turn("crisp"), "Sharp: hard dots, if the screen has about twice the lines of SHARPNESS")
	start_values(["lines", "crisp", "rhythm", "limit", "gives", "shadows", "fog", "reflections", "rain", "glow", "mess"], [[hud.brightness, 0.5]])

# The keys, four beside each other and five rows, and what the mouse does.
func write_controls() -> void:
	slider(0, hud.sensitivity, "MOUSE", func(v: float) -> String: return "%.1f" % v, "eye")
	slider(1, hud.settings.slider("aim_speed"), "WHILE AIMING", func(v: float) -> String: return "%d%%" % roundi(v * 100), "crosshair", "Of the usual speed")
	choice(0, "flipped", "MOUSE UPSIDE DOWN", ON, "On: the mouse forwards looks down")
	choice(1, "once_aim", "AIM", {false: "HOLD THE KEY", true: "PRESS ONCE"}, "Press once to aim, and once more to stop")
	choice(2, "once_sprint", "SPRINT", {false: "HOLD THE KEY", true: "PRESS ONCE"}, "Press once to run, until the player stops, shoots or is out of breath")
	button(6, func() -> String: return "START VALUES", func() -> void:
		hud.settings.start_values(["aim_speed", "flipped", "once_aim", "once_sprint"])
		hud.sensitivity.value = 1.0
		Keys.start_again()
		clash = Keys.clash()
		grave.crumble(20, 1.0), "Every key and everything on this page as on the first day")
	clash = Keys.clash()
	var all: Array = Keys.WHAT.keys()
	for i in all.size():
		line += 1 if i % 4 == 0 else 0
		var of: String = all[i]
		var spot: Dictionary = grave.cell(-1.16 + i % 4 * 0.59, 0.805 - i / 4 * 0.088, func() -> String: return Keys.names[of] if waits_for != of else "?" if fmod(grave.clock, 0.5) < 0.3 else " ", func() -> String: return Keys.WHAT[of], func() -> void: waits_for = of if waits_for != of else "", 0.82)
		spot.room = 0.53
		spot.red = func() -> bool: return waits_for == of or of in clash
		says("Click to change the key. Red: two actions share a key", spot)

func write_comfort() -> void:
	var settings = hud.settings
	var share := func(v: float) -> String: return "%d%%" % roundi(v * 100)
	slider(0, settings.slider("fov"), "VIEW", func(v: float) -> String: return "%d" % v, "eye", "How much of the world is in view at once, in degrees")
	slider(1, hud.movement, "VIEW MOVEMENT", share, "coffin", "How much steps, falls and blows move the view")
	slider(2, settings.slider("shaking"), "SHAKING", share, "skull", "How much explosions and heavy steps shake the view")
	slider(3, settings.slider("letters"), "TEXT SIZE", share, "letter", "Everything on the display, letters and all")
	choice(0, "soft", "FLASHES", {false: "FULL", true: "SOFT"}, "Soft: nothing glares, and nothing flashes more than three times a second")
	choice(1, "colours", "COLOURS", ["USUAL", "RED AND GREEN", "BLUE AND YELLOW"], "For eyes that mix up the two colours: friends and marks look different")
	choice(2, "cross", "CROSSHAIR", ["LINES", "A DOT", "BIG", "NONE"])
	start_values(["fov", "shaking", "letters", "soft", "colours", "cross"], [[hud.movement, 1.0]])
	sample()

# How a friend, a mark and the crosshair look now, at the player's feet.
func sample() -> void:
	line += 1
	var looks: Array = hud.arena.Coop.Mate.LOOKS
	for i in looks.size():
		var name: Label3D = grave.written(looks[i].name, 0.05, Color.WHITE)
		grave.put(1, Vector2(-0.84 + i * 0.56, 0.72), name)
		name.set_meta("tells", looks[i].color)
	var cross := Node3D.new()
	for part: Array in [["lines", 0.05, 0.012, 0.035], ["big", 0.08, 0.026, 0.06]]:
		for k in 4:
			var way := Vector3([1, -1, 0, 0][k], [0, 0, 1, -1][k], 0)
			var bar := Arena.mesh_box(Vector3(part[3], part[2], 0.004) if k < 2 else Vector3(part[2], part[3], 0.004), Arena.glow(hud.BONE if part[0] == "lines" else hud.GLARING, 0.9), way * part[1])
			bar.set_meta("cross", ["lines", "", "big"].find(part[0]))
			cross.add_child(bar)
	var dot := Arena.mesh_box(Vector3(0.022, 0.022, 0.005), Arena.glow(hud.BONE, 0.9))
	dot.set_meta("cross", -1)
	cross.add_child(dot)
	grave.put(1, Vector2(0, 0.56), cross)
	cross.set_meta("samples", true)

func write_sound() -> void:
	var share := func(v: float) -> String: return "%d%%" % roundi(v * 100)
	slider(0, hud.settings.slider("guns"), "GUNS", share, "shell", "Shots, reloading and explosions")
	slider(1, hud.settings.slider("enemies"), "ENEMIES", share, "skull", "Voices and steps of the dead. The voices say where the dead are")
	slider(2, hud.settings.slider("around"), "SURROUNDINGS", share, "bell", "Wind, rain, thunder, bells and the tower")
	slider(3, hud.volume, "VOLUME", share, "skull", "Everything together")
	choice(0, "hush", "IN THE BACKGROUND", {true: "QUIET", false: "AS LOUD"}, "How loud the game is while another app is in front")
	button(3, func() -> String: return "SOUND: HEADPHONES" if hud.output.button_pressed else "SOUND: SPEAKERS", func() -> void: hud.output.button_pressed = not hud.output.button_pressed, "Best with headphones")
	var voices = hud.arena.voices
	button(1, voice_says, turns_voice, "Friends hear each other from where each friend stands. Off: no microphone, and no traffic")
	button(2, func() -> String: return "MICROPHONE: " + short(Settings.read("voice", "microphone", "Default")) if Settings.now.voice else "", voices.next_microphone, "Bluetooth headphones make the whole game sound worse while the headphones' own microphone is on")
	button(4, func() -> String: return ("HEAR YOURSELF" if voices.tries <= 0 else "TALK NOW: %d" % ceili(voices.tries) if voices.hears_nothing < 3 else "THE SYSTEM KEEPS THE MICROPHONE") if Settings.now.voice else "", voices.tries_out, "Your own voice for some seconds. With headphones on, or the loudspeakers whistle")
	button(5, func() -> String: return "ENEMIES HEAR YOUR VOICE: " + ("ON" if voices.is_overheard() else "OFF") if Settings.now.voice or hud.arena.coop else "", func() -> void: hud.settings.turn("overheard") if voices.hosts() or not hud.arena.coop else hud.tells("ONLY THE HOST DECIDES THAT"), "The host decides for everybody. A whisper reaches hardly any enemy, and a scream brings a crowd")
	for k in 3:
		var id := func() -> int:
			var all: Array = voices.net().others() if voices.net() else []
			all.sort()
			return all[k] if k < all.size() else -1
		var name := func() -> String: return hud.arena.coop.name_of(id.call()) if id.call() >= 0 else ""
		line += 1
		says("How loud this friend's voice is", grave.cell(FEET.x[k] - 0.32, FEET.y[0], func() -> String: return "%d%%" % roundi(voices.loudness.get(id.call(), 1.0) * 100) if id.call() >= 0 else "", name, func() -> void: voices.loudness[id.call()] = LOUD[(LOUD.find(voices.loudness.get(id.call(), 1.0)) + 1) % LOUD.size()] if id.call() >= 0 else 1.0))
		says("A friend who is muted sends nothing to you", grave.cell(FEET.x[k] - 0.32, FEET.y[1], func() -> String: return "" if id.call() < 0 else "MUTED" if voices.muted.get(id.call(), false) else "HEARD", func() -> String: return "voice" if id.call() >= 0 else "", func() -> void: voices.mutes(id.call())))
	line += 1
	var key: Dictionary = grave.cell(FEET.x[0] - 0.32, FEET.y[2], func() -> String: return Keys.names.talk if waits_for != "talk" else "?" if fmod(grave.clock, 0.5) < 0.3 else " ", func() -> String: return "key to talk", func() -> void: waits_for = "talk" if waits_for != "talk" else "")
	key.red = func() -> bool: return waits_for == "talk" or "talk" in clash
	says("Click to change the key. Red: two actions share a key", key)
	start_values(["guns", "enemies", "around", "hush", "voice", "overheard"], [[hud.volume, 1.0]])

const LOUD := [1.0, 1.5, 2.0, 0.25, 0.5, 0.75]

# OFF, a key or an open microphone. On a Mac the microphone only comes with the next start of the game (voices.gd).
func voice_says() -> String:
	var now: int = Settings.now.voice
	if now and OS.get_name() == "macOS" and not ProjectSettings.get_setting("audio/driver/enable_input", false):
		return "VOICES: START THE GAME AGAIN"
	return "VOICES: " + ["OFF", "HOLD " + Keys.cap("B"), "OPEN MICROPHONE"][now]

func turns_voice() -> void:
	hud.settings.turn("voice")

# The name of a microphone, in letters that the game has.
static func short(name: String) -> String:
	var all := ""
	for c in name.to_upper().left(22):
		all += c if c >= "A" and c <= "Z" or c >= "0" and c <= "9" else " "
	return all.strip_edges()

# While the player chooses a new key, the next key or mouse button goes here. Returns whether the event was for that.
func hears(event: InputEvent) -> bool:
	if not waits_for:
		return false
	var code := Keys.pressed(event)
	if code == 0:
		return event is InputEventMouseButton # the button goes up again
	if code != KEY_ESCAPE and not Keys.fits(code):
		return true
	if code != KEY_ESCAPE:
		Keys.change(waits_for, code)
		if not hud.arena.player.deaf:
			Keys.bind_all()
		clash = Keys.clash()
		grave.noise("ink_key")
		grave.crumble(8, 0.6)
	waits_for = ""
	return true
