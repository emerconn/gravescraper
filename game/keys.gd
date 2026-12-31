extends RefCounted
# Which key does what, and the only place that knows. Scripts ask the engine for actions ("use", "melee") as ever, and the player changes the keys on the page CONTROLS (pages.gd).
# Every text in the game names a key by the key of the first day: "[F] Take the axe", "Keep V down". Whatever draws a text asks `says(text)` or `cap("F")` first, and the player reads
# the player's own key. So a new text just says F.
# A key is known by the place on the keyboard, and shown with the letter that the player's keyboard has there: W is Z on a French keyboard.
# A number stands for each key: the engine's number of the place, and for the mouse the button's number with a minus.

const Settings := preload("res://game/settings.gd")
const START := {forward = [KEY_W], left = [KEY_A], back = [KEY_S], right = [KEY_D], sprint = [KEY_SHIFT], jump = [KEY_SPACE], dodge = [KEY_C], melee = [KEY_V],
	use = [KEY_F], reload = [KEY_R], shoot = [-MOUSE_BUTTON_LEFT], aim = [-MOUSE_BUTTON_RIGHT], lean_left = [KEY_Q], lean_right = [KEY_E], gadget = [KEY_G, -MOUSE_BUTTON_MIDDLE], swap = [-MOUSE_BUTTON_WHEEL_UP, -MOUSE_BUTTON_WHEEL_DOWN],
	slot1 = [KEY_1], slot2 = [KEY_2], kit1 = [KEY_3], kit2 = [KEY_4], talk = [KEY_B, -MOUSE_BUTTON_XBUTTON1]} # `talk` stands on the page SOUND (voices.gd)
const WHAT := {forward = "forwards", left = "left", back = "back", right = "right", sprint = "sprint", jump = "jump", dodge = "dodge", melee = "hit",
	use = "take, buy", reload = "reload", shoot = "shoot", aim = "aim", lean_left = "lean left", lean_right = "lean right", gadget = "gadget", swap = "other gun",
	slot1 = "gun 1", slot2 = "gun 2", kit1 = "pocket 1", kit2 = "pocket 2"}
const FIRST_DAY := {"W": "forward", "A": "left", "S": "back", "D": "right", "SHIFT": "sprint", "SPACE": "jump", "C": "dodge", "V": "melee", "F": "use", "R": "reload", "CLICK": "shoot", "RIGHT": "aim",
	"Q": "lean_left", "E": "lean_right", "G": "gadget", "1": "slot1", "2": "slot2", "3": "kit1", "4": "kit2", "B": "talk"} # what a text calls a key
const MOUSE := {-MOUSE_BUTTON_LEFT: "CLICK", -MOUSE_BUTTON_RIGHT: "RIGHT", -MOUSE_BUTTON_MIDDLE: "MIDDLE", -MOUSE_BUTTON_WHEEL_UP: "WHEEL UP", -MOUSE_BUTTON_WHEEL_DOWN: "WHEEL DOWN", -MOUSE_BUTTON_XBUTTON1: "MOUSE 4", -MOUSE_BUTTON_XBUTTON2: "MOUSE 5"}
const SHORT := {KEY_SPACE: "SPACE", KEY_SHIFT: "SHIFT", KEY_CTRL: "CTRL", KEY_ALT: "ALT", KEY_META: "CMD", KEY_CAPSLOCK: "CAPS", KEY_ENTER: "ENTER", KEY_KP_ENTER: "ENTER 2", KEY_BACKSPACE: "BACK", KEY_DELETE: "DEL", KEY_INSERT: "INS",
	KEY_UP: "UP KEY", KEY_DOWN: "DOWN KEY", KEY_LEFT: "LEFT KEY", KEY_RIGHT: "RIGHT KEY", KEY_PAGEUP: "PG UP", KEY_PAGEDOWN: "PG DOWN"} # short enough for a plate of bone
const ABROAD := {"Ä": "AE", "Ö": "OE", "Ü": "UE", "ß": "SS", "ẞ": "SS", "É": "E'", "È": "E'", "À": "A'", "Ç": "C'", "Ù": "U'", "Ñ": "N'", "Ò": "O'", "Ì": "I'", "Å": "AA", "Ø": "OE", "Æ": "AE", "Ő": "OE", "Ű": "UE", "Ş": "S'", "Ğ": "G'", "İ": "I'", "Ł": "L'", "Ż": "Z'"} # keys of other keyboards, in letters that the game has (letters.gd)
const NEVER := [KEY_ESCAPE, KEY_QUOTELEFT, KEY_F11, KEY_F12, -MOUSE_BUTTON_WHEEL_LEFT, -MOUSE_BUTTON_WHEEL_RIGHT] # the menu, the console, and what the system wants
const PART := "keys" # of the file

static var now := {} # which keys do each action
static var names := {} # and what the first of the keys is called
static var stands_in := {} # tests pretend another keyboard: which letter is on which place
static var usual := true # all keys are as on the first day, and are called the same
static var said := {} # texts that have been put into the player's keys
static var reads: RegEx # finds the keys in a text

static func _static_init() -> void:
	load_all()

static func load_all() -> void:
	for action: String in START:
		var code: Variant = Settings.read(PART, action, 0)
		now[action] = codes(action, code) if code != 0 and fits(code) else START[action].duplicate()
	learn_names()

static func fits(code: int) -> bool:
	return code not in NEVER and (code in MOUSE or code > 0 and OS.get_keycode_string(code) != "")

# The wheel turns both ways for the other gun, whichever way the player turned the wheel when choosing.
static func codes(action: String, code: int) -> Array:
	return START.swap.duplicate() if action == "swap" and code in START.swap else [code]

static func change(action: String, code: int) -> void:
	now[action] = codes(action, code)
	Settings.write(PART, action, code)
	learn_names()

static func start_again() -> void:
	for action: String in START:
		now[action] = START[action].duplicate()
		if Settings.file.has_section_key(PART, action):
			Settings.file.erase_section_key(PART, action)
	Settings.saves()
	learn_names()

# Again when the player comes back to the game: the player may have chosen another keyboard meanwhile.
static func learn_names() -> void:
	names.clear()
	said.clear()
	for action: String in now:
		names[action] = called(now[action][0]) if now[action] != START.swap else "WHEEL"
	usual = FIRST_DAY.keys().all(func(token: String) -> bool: return names[FIRST_DAY[token]] == token)

# What stands on that key of the player's keyboard, in letters that the game has (letters.gd).
static func called(code: int) -> String:
	if code < 0:
		return MOUSE.get(code, "MOUSE %d" % -code)
	if code in SHORT:
		return SHORT[code]
	if code >= KEY_0 and code <= KEY_9: # a French keyboard has & there, and everybody still says 1
		return char(code)
	var there: int = stands_in.get(code, code) if DisplayServer.get_name() == "headless" else DisplayServer.keyboard_get_label_from_physical(code)
	if there > 127 and there < KEY_SPECIAL and char(there).to_upper() in ABROAD:
		return ABROAD[char(there).to_upper()]
	var name := OS.get_keycode_string(there if there > 32 and there < 127 or there & KEY_SPECIAL else code)
	return {Comma = ",", Period = ".", Slash = "/", BackSlash = "\\", Semicolon = ";", Apostrophe = "'", BracketLeft = "[", BracketRight = "]", Minus = "-", Equal = "=", Plus = "+"}.get(name, name).to_upper()

# Actions that share a key with another action.
static func clash() -> Array:
	return now.keys().filter(func(a: String) -> bool: return now.keys().any(func(b: String) -> bool: return a != b and now[a].any(func(code: int) -> bool: return code in now[b])))

# --- What a text says ---

# A key that a text or a script names, as the player's keyboard has the key: "F", "SPACE", "A / D", "WASD".
static func cap(what: String) -> String:
	if usual:
		return what
	if what in FIRST_DAY:
		return names[FIRST_DAY[what]]
	if what == "WASD":
		var four: Array = ["forward", "left", "back", "right"].map(func(a: String) -> String: return names[a])
		return "ARROWS" if four == ["UP KEY", "LEFT KEY", "DOWN KEY", "RIGHT KEY"] else ("" if four.all(func(n: String) -> bool: return n.length() == 1) else " ").join(four)
	for between: String in [" / ", " "]:
		if between in what:
			return between.join(Array(what.split(between)).map(cap))
	return what

# A whole text in the player's keys: whatever stands in brackets, single capital letters but A and I, and "click" and "right click".
static func says(text: String) -> String:
	if usual:
		return text
	if text not in said:
		if said.size() > 400: # texts with numbers in the text
			said.clear()
		said[text] = put(text)
	return said[text]

static func put(text: String) -> String:
	if not reads:
		reads = RegEx.create_from_string(r"\[([A-Z0-9][A-Z0-9 /]*)\]|(?<![\w'$.])([B-HJ-Z])(?![\w'.]\w)(?![\w'])|(?:\b[Pp]ress ([1-4])\b)|(?:(?:(?<=ress [1-4] and )|(?<=with [1-4] or )|(?<=with )(?=[1-4] or [1-4]))([1-4])\b)|\b(A)(?= (?:or|and) D\b)|(?i:(?:the )?\bright (?:click|mouse button)\b)|(?i:\b(?<!right )click(?:ing)?\b)|\b(SPACE|Space|SHIFT|Shift|WASD)\b")
	var out := ""
	var from := 0
	for m in reads.search_all(text):
		var all := m.get_string()
		var low := all.to_lower()
		var to := all
		if m.get_string(1):
			to = "[%s]" % cap(m.get_string(1))
		elif m.get_string(2):
			to = cap(all)
		elif m.get_string(3):
			to = all.left(-1) + cap(m.get_string(3))
		elif m.get_string(4) or m.get_string(5):
			to = cap(all)
		elif low.begins_with("right") or low.begins_with("the right"):
			to = all if names.aim == "RIGHT" else names.aim
		elif low.begins_with("click"):
			to = all if names.shoot == "CLICK" else names.shoot
		elif cap(low.to_upper()) != low.to_upper():
			to = cap(low.to_upper())
		out += text.substr(from, m.get_start() - from) + to
		from = m.get_end()
	return out + text.substr(from)

# --- The engine ---

# The engine's actions, from the player's keys. A key that the player presses once instead of holding the key down (aim, sprint) goes to an action "aim key", and `presses` does the rest.
static func bind_all() -> void:
	for of: String in now:
		var once: bool = Settings.now.get("once_" + of, false)
		var action := of + " key" if once else of
		for name: String in [of, of + " key"]:
			if InputMap.has_action(name):
				InputMap.action_erase_events(name)
			elif name == action or name == of:
				InputMap.add_action(name)
		if once:
			Input.action_release(of)
		for code: int in now[of]:
			var e: InputEvent
			if code < 0:
				e = InputEventMouseButton.new()
				e.button_index = -code
			else:
				e = InputEventKey.new()
				e.physical_keycode = code
			InputMap.action_add_event(action, e)

# None of the keys do anything while the player is in the menu.
static func unbind() -> void:
	for of: String in now:
		Input.action_release(of)
		for name: String in [of, of + " key"]:
			if InputMap.has_action(name):
				InputMap.action_erase_events(name)

# Whether the player holds the key of that action down right now, also in the menu, where no action has a key.
static func is_down(action: String) -> bool:
	return now[action].any(func(code: int) -> bool: return Input.is_physical_key_pressed(code) if code > 0 else Input.is_mouse_button_pressed(-code))

# For the player who presses once to aim or to sprint, and once more to stop.
static func presses(event: InputEvent) -> void:
	for of: String in ["aim", "sprint"]:
		if Settings.now["once_" + of] and InputMap.has_action(of + " key") and event.is_action_pressed(of + " key"):
			if Input.is_action_pressed(of):
				Input.action_release(of)
			else:
				Input.action_press(of)

# The number of a key or a mouse button that the player has just pressed, 0 for anything else.
static func pressed(event: InputEvent) -> int:
	if event is InputEventKey and event.pressed and not event.echo:
		return event.physical_keycode if event.physical_keycode else event.keycode
	if event is InputEventMouseButton and event.pressed:
		return -event.button_index
	return 0
