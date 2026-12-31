extends "res://game/hemp.gd"
# The ropes that the letters of the title hang on (hang_title in grave.gd). Every rope runs from the letter far up over the player's head and gets thinner there, until the dark has the rope. So no
# view ever shows where a rope ends: not the menu's view, however tall the window is, and not the eyes of a player who stands between friends and looks straight up.
# When a rope snaps, the whole rope comes down after the letter: a chain of points that fall, fold, and pile up behind the headstone.
# All ropes are one MultiMesh with the shader of hemp.gd, drawn in one go. Everything here is seen from the bottom of the grave.

const TOP := Vector3(0, 27, 4.8) # where the dark has the ropes, over the middle of the title. The ropes lean over the player, or a tall window would show the tops: such a window shows the sky right over the player's head
const PIECES := 12 # of a rope that hangs: short pieces at the letter, long pieces far up
const LINKS := 40 # and of a rope that falls and folds
const RECOIL := 9.0 # metres a second that the upper end jumps down when the rope snaps
const BEHIND := -3.3 # behind the headstone, where the ropes come to lie
const SLIDES := Vector2(-2.6, 1.6) # a rope slides off the headstone to the back: from there on, and that high over the grass
const SIDES := 4
const ROWS := 6

class Line:
	var letter: Node3D
	var hook := Vector3.ZERO # where on the letter
	var top := Vector3.ZERO
	var phase := 0.0
	var at := PackedVector3Array() # from the letter up
	var fast := PackedVector3Array() # how fast each point falls. Empty while the rope hangs
	var link := 0.5 # metres between two points
	var since := 0.0 # seconds that the rope has been falling
	var rests := false

static var strand: ArrayMesh

var lines: Array[Line] = []
var clock := 0.0
var owed := 0.0 # seconds that the falling ropes still have to fall
var grass := 0.0
var noise: Callable
var whipped := -1.0
var piled := -1.0

func _init(high: float) -> void:
	super(0.0)
	grass = high
	top_level = false
	if not strand:
		strand = twine()
		strand.surface_set_material(0, Arena.shaded(LOOK))

func ties(letter: Node3D, hook: Vector3, x: float, phase: float) -> Line:
	var l := Line.new()
	l.letter = letter
	l.hook = hook
	l.top = TOP + Vector3(x, 0, 0)
	l.phase = phase
	lines.append(l)
	return l

# Once all ropes are tied.
func _ready() -> void:
	multimesh = Arena.many_of(strand, lines.size() * LINKS, "colors", 0)
	for k in multimesh.instance_count:
		multimesh.set_instance_color(k, Color(Color.WHITE * (0.84 + 0.24 * fmod(k * 0.618, 1)), 1))

# lifted: how far the title has gone up into the dark (yew.gd).
func step(delta: float, lifted := 0.0) -> void:
	if lines.all(func(l: Line) -> bool: return l.rests):
		return
	clock += delta
	owed += delta
	var due := owed > 0.008 # in a step of next to no time a push of a hair's breadth would be a speed that throws the rope about
	strand.surface_get_material(0).set_shader_parameter("lost", global_position.y + TOP.y + lifted)
	var first := 0
	for l in lines:
		var foot: Vector3 = l.letter.get_parent().transform * (l.letter.transform * l.hook)
		if not l.fast:
			l.at = hanging(l, foot, l.top + Vector3.UP * lifted, PIECES, 1.7)
		elif due and not l.rests:
			falls(l, foot, owed)
		lies(l.at, first)
		first += l.at.size() - 1
	if due:
		owed = 0.0

# The letter holds the lower end, and the wind runs along the rope in long and in short waves. uneven: how much longer the upper pieces are.
func hanging(l: Line, foot: Vector3, top: Vector3, many: int, uneven := 1.0) -> PackedVector3Array:
	var at := PackedVector3Array()
	var long := foot.distance_to(top)
	for k in many + 1:
		var u := pow(float(k) / many, uneven)
		var s := u * long
		var blows := Vector3(sin(s * 1.1 + clock * 1.9 + l.phase) * 0.045 + sin(s * 0.42 - clock * 0.9 + l.phase) * 0.14, 0, sin(s * 0.8 + clock * 1.3 + l.phase * 2) * 0.1)
		at.append(foot.lerp(top, u) + blows * minf(s / 1.6, 1) * (1 - u))
	return at

func hangs_again() -> void:
	for l in lines:
		l.fast.clear()
		l.rests = false

# The rope snaps far up, where nobody sees the upper end, and every point is thrown so that the point comes down behind the headstone.
func snaps(l: Line) -> void:
	l.link = l.at[0].distance_to(l.top) / LINKS
	l.since = 0.0
	l.at = hanging(l, l.at[0], l.top, LINKS)
	for k in LINKS + 1:
		var down := RECOIL * k / LINKS
		var lands := (sqrt(down * down + 19.6 * maxf(l.at[k].y - grass, 0.1)) - down) / 9.8
		var to := Vector3(l.at[0].x + sin(k * 0.7 + l.phase) * 0.5, 0, BEHIND + cos(k * 0.9 + l.phase) * 0.5)
		l.fast.append((to - l.at[k]) * Vector3(1, 0, 1) / lands + Vector3.DOWN * down)

func falls(l: Line, foot: Vector3, delta: float) -> void:
	var was := l.at.duplicate()
	var pull := Vector3.DOWN * 4.9 * delta
	l.at[0] = was[0].move_toward(foot, 16 * delta) # a letter that lands turns flat all at once
	for k in range(1, LINKS + 1):
		l.at[k] += (l.fast[k] + pull) * delta
	for again in 3: # no piece gets longer, and a piece without room pushes the neighbours aside a little, so the rope folds. A piece that pushes hard holds the rope up like a stick
		for k in LINKS:
			var off := l.at[k + 1] - l.at[k]
			var far := maxf(off.length(), 0.01)
			off *= (0.5 if far > l.link else 0.05) * (1 - l.link / far)
			if k:
				l.at[k] += off
				l.at[k + 1] -= off
			else:
				l.at[1] -= off * 2
	l.since += delta
	l.rests = l.since > 4.0
	for k in range(1, LINKS + 1):
		var at := l.at[k]
		at.z = minf(at.z, SLIDES.x + maxf(at.y - grass - SLIDES.y, 0) * 0.7)
		if at.y < grass + 0.03:
			at = Vector3(was[k].x, grass + 0.03, was[k].z)
		l.at[k] = at
		l.fast[k] = ((at - was[k]) / delta + pull).limit_length(24)
	# The loose ends pass the letters and hit the grass in bunches.
	if noise.is_valid():
		if was[-1].y > grass + 9 and l.at[-1].y <= grass + 9 and clock - whipped > 0.16:
			whipped = clock
			noise.call("cord_whips", randf_range(0.8, 1.24))
		if was[-1].y > grass + 0.05 and l.at[-1].y <= grass + 0.05 and clock - piled > 0.13:
			piled = clock
			noise.call("cord_grass", randf_range(0.79, 1.18))

# One piece of rope for the shader of hemp.gd: a square rope, twisted by a quarter turn, light on two sides and dark on two.
static func twine() -> ArrayMesh:
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var faces := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	for row in ROWS:
		for k in SIDES:
			var first := points.size()
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var a := (k + c.x + (row + c.y) / ROWS) * TAU / SIDES
				points.append(Vector3(cos(a), 0, sin(a)) * 0.021 + Vector3.UP * (row + c.y) / ROWS)
				a = (k + 0.5 + (row + 0.5) / ROWS) * TAU / SIDES
				faces.append(Vector3(cos(a), 0, sin(a)))
				colors.append(Color(["a67c4e", "7b5734"][k % 2], 1))
			order.append_array(PackedInt32Array([first, first + 2, first + 1, first, first + 3, first + 2]))
	all[Mesh.ARRAY_VERTEX] = points
	all[Mesh.ARRAY_NORMAL] = faces
	all[Mesh.ARRAY_COLOR] = colors
	all[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return mesh
