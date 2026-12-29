extends Node3D
# The wooden sign in the middle of the lobby (lobby.gd): which tower the friends climb next. The leader chooses, with R for another tower or the tower of the last
# climb, or types a number, and everybody reads the choice. In the menu the chosen tower is built at once, for everybody, so all friends see the tower stand
# there. After a climb the choice waits until all bells ring, or the dead players' headstones and photographs would be gone.

const Arena := preload("res://game/arena.gd")
const Dressing := preload("res://game/dressing.gd")
const Letters := preload("res://game/letters.gd")
const Epitaph := preload("res://game/epitaph.gd")
enum {NEW, SAME, TYPED}
const SAYS := ["ANOTHER TOWER", "THE SAME TOWER AGAIN", "THE TOWER YOU CHOSE"]
const DIGITS := 6
const SETTLES := 1.6 # seconds after the last digit that the number counts

static var choice := NEW # lasts while the game builds the chosen tower

var lobby: Node3D
var arena: Node3D
var typed := ""
var typed_for := 0.0
var next := 0 # the tower of the next climb after a climb, or 0: any
var boards: Array[Node3D] = []
var big: Label3D
var small: Label3D
var keys: Label3D
var swing := 0.0 # of the boards, after a change
var said := ""

func _init(of: Node3D) -> void:
	lobby = of
	arena = of.arena

func _ready() -> void:
	var d := Dressing.new({}, 66)
	var wood := ["5a4028", "4c3420", "664a30"]
	d.add(Vector3(0.16, 2.3, 0.16), Vector3(0, 1.1, 0), d.paint("3c2a1a"), Vector3(0, 0.1, 0.03))
	Arena.batch(self, d.boxes)
	for i in 2:
		var on := Node3D.new()
		on.position = Vector3(0, 1.88 - i * 0.5, 0.11)
		on.rotation.z = [0.03, -0.05][i]
		add_child(on)
		var b := Dressing.new({}, 67 + i)
		for k in 3: # planks
			b.add(Vector3(2.0 - i * 0.3 + b.some(-0.06, 0.06), 0.15 - i * 0.02, 0.06), Vector3(b.some(-0.04, 0.04), (k - 1) * (0.152 - i * 0.02), 0), b.paint(wood[k]))
		for side: float in [-1, 1]:
			b.add(Vector3(0.04, 0.04, 0.04), Vector3(side * 0.7, 0.03, 0.03), b.paint("1c1f22"))
		Arena.batch(on, b.boxes)
		boards.append(on)
	big = write(boards[0], 0.26, Color("f0dcae"))
	small = write(boards[1], 0.13, Color("d8c48e"))
	keys = write(self, 0.09, Color("b9ab84"))
	keys.position = Vector3(0, 1.02, 0.15)
	var glows := OmniLight3D.new() # or nobody could read the sign
	glows.position = Vector3(0, 2.5, 0.9)
	glows.light_color = Color("ffb066")
	glows.omni_range = 3.2
	glows.light_energy = 1.6
	glows.add_to_group("bare")
	add_child(glows)

func write(on: Node3D, size: float, color: Color) -> Label3D:
	var l := Label3D.new()
	l.font = Letters.heavy
	l.font_size = 96
	l.outline_size = 0
	l.pixel_size = size / (96 * 0.714)
	l.modulate = color
	l.position.z = 0.045
	on.add_child(l)
	return l

# --- The choice ---

# The tower that the next climb goes up. In the menu that tower stands there already.
func tower() -> int:
	return next if arena.over else arena.tower_seed

func step(delta: float) -> void:
	if typed:
		typed_for += delta
		if typed_for > SETTLES:
			sets()
	var says: Array = shows()
	if says[0] + says[1] != said:
		if said:
			swing = 1.0
			lobby.noise("board_fall", global_position + Vector3.UP * 1.6)
		said = says[0] + says[1]
	big.text = says[0]
	small.text = says[1]
	keys.text = lobby.Keys.says("R another    0-9 choose a number") if lobby.leads() and lobby.is_open() else ""
	swing = move_toward(swing, 0, delta * 1.1)
	for i in 2:
		boards[i].rotation = Vector3(sin(swing * 21 + i) * 0.35 * swing, 0, [0.03, -0.05][i] + sin(swing * 26) * 0.16 * swing)

# What everybody reads, from what the leader's game says.
func shows() -> Array:
	var of := [choice, tower()]
	if not lobby.leads() and arena.coop and lobby.people.has(arena.coop.net.runs_room()):
		of = lobby.people[arena.coop.net.runs_room()].tower
	if typed:
		return [typed + "_", SAYS[TYPED]]
	return ["TOWER %d" % of[1] if of[1] else "ANY TOWER", SAYS[of[0]]]

# The leader types, or takes the next choice. Whether the key was for the sign.
func takes(event: InputEventKey) -> bool:
	if not lobby.leads() or not event.pressed:
		return false
	var digit := event.unicode - 48
	if digit >= 0 and digit < 10 and (typed or digit > 0):
		typed = (typed + str(digit)).left(DIGITS) if typed.length() < DIGITS else str(digit)
		typed_for = 0.0
		lobby.noise("chisel", global_position + Vector3.UP * 1.8, 1.1)
		return true
	if event.keycode == KEY_BACKSPACE and typed:
		typed = typed.left(-1)
		return true
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER] and typed:
		sets()
		return true
	if lobby.is_key(event, "reload"):
		typed = ""
		if choice != SAME and last_tower() > 0:
			picks_last()
		else:
			picks_any()
		return true
	return false

func last_tower() -> int:
	var kept: Variant = arena.hud.config.get_value("last", "tower", 0)
	return arena.tower_seed if arena.over else kept if kept is int else 0

func picks_last() -> void:
	picks(SAME, last_tower())

func picks_any() -> void:
	picks(NEW, 0 if arena.over else randi_range(1, 999999))

# The number that everybody reads, or 0.
func shows_number() -> int:
	return int(big.text.trim_prefix("TOWER "))

func sets() -> void:
	var number := int(typed)
	typed = ""
	if number > 0:
		picks(TYPED, number)

func picks(what: int, number: int) -> void:
	choice = what
	next = number
	if not arena.over and number != arena.tower_seed and arena.coop:
		arena.coop.goes_to(number)
