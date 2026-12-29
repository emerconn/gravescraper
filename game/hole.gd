extends Node3D
# The mystery box: an old coffin with a hole gnawed into the side, black inside, and what shows of whatever moves in there. The player never
# sees the thing inside. The player sees the rags around the hole, the candles, the light in the cracks, and what comes out past the player's arm. What's in there is
# dark.gd, and your arm is reach.gd.
#
# `says` shows something here and on every friend's machine. Each thing always looks and sounds the same, because looks and sounds are all the player has
# to go by. When the thing in the box holds a breath the rags are sucked in, the candles nearly go out and everything stops. Only when the thing bites does the player see
# a part of the thing: two rows of teeth round the player's arm, and an eye.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const Dressing := preload("res://game/dressing.gd")
const Reach := preload("res://game/reach.gd")
const RIM := Vector3(0.21, 0.72, 0.35) # the middle of the hole, seen from the box
const WIDE := 0.205 # half of the hole, and
const HIGH := 0.225
const LOW := 0.36 # where the coffin begins, and
const TOP := 1.0 # where the coffin's lid lies
const MID := 0.04 # the coffin's middle, from front to back
const ROWS := [[0.3, 0.36], [0.32, 0.46], [0.24, 0.54], [0.66, 0.62], [0.24, 0.52], [0.2, 0.42]] # from the coffin's feet to the head: how long each part is, and how wide
const BOARDS := 5
const WOOD := ["4c3a22", "56432a", "42341e", "4e3b24", "3c301c"]
const RAW := "94683a" # where the wood is freshly broken
const FIRE := Color("ffb860")
const ASK := [" ### ", "#   #", "    #", "  ## ", "  #  ", "     ", "  #  "]
const SAYS := ["", "rag", "rounds", "steel", "hair", "wet", "warm", "lure", "opens", "rustle", "holds", "breathes", "bites", "chews", "nips", "tugs", "gulps", "shot", "lets_go", "breaks"]
const SWELL := 2.3 # seconds from one swell of a light that lies to the next. A real one flickers like current
const FORGETS := 1.2 # seconds after the last arm has left the box, and whatever was going on in there is over
const FAR := 22.0 # nobody sees the box move from further off

var arena: Node3D
var look := Node3D.new() # all of the box, so the box can rock
var lid := Node3D.new()
var lamp := OmniLight3D.new()
var flames: Array[Node3D] = []
var rags: Array[Dictionary] = []
var hair: Array[Dictionary] = []
var shroud: Array[Node3D] = []
var inside: MeshInstance3D # behind the boards. This mesh shines through the cracks
var question: MeshInstance3D
var rock := Arena.Player.Spring.new(210, 11)
var lifts := Arena.Player.Spring.new(260, 13) # the box's lid
var hops := Arena.Player.Spring.new(420, 13) # all of the box, on the stones below
var what := "" # against a player's hand, right now
var glow := Color.BLACK # and the light the thing gives
var t := 0.0
var clock := randf() * 9
var breath := 0.0 # -1 sucked in, 1 blown out
var hushed := false
var alone := 0.0 # seconds since there was an arm in the box
var gums: Array[Node3D] = [] # with the teeth, above and below
var eye := Node3D.new()
var lids: Array[MeshInstance3D] = []
var bares := 0.0 # how far the teeth are out, 0-1
var bites := 0.0 # seconds the teeth will be there. INF as long as the teeth have a player's arm
var chomps := Arena.Player.Spring.new(520, 17)
var burns := 1.0 # how bright the candles are
var shines := 0.0 # and the cracks
var hair_out := 0.0
var shroud_out := 0.0
var strings: Array[Node3D] = []
var slimed := 0.0
var brass: Array[Node3D] = []
var rolls := 0.0
var weighs := 0.0
var beat := 0.0 # until the thing against the player's hand moves again
var beat_no := 0 # and how often the thing has moved
var idle := randf_range(2, 7)
var wrecked := false # a zombie climbed out of the box

func _init(from: Node3D) -> void:
	arena = from

func _ready() -> void:
	add_child(look)
	look.add_child(lid)
	build()

static var slimy: Array[Material] = [Arena.glow(Color("39470f"), 0.25), Arena.glow(Color("2b360c"), 0.2)]

static func front_at(x: float) -> float:
	var from := -0.98
	for row: Array in ROWS:
		from += row[0]
		if x < from:
			return MID + row[1] / 2
	return MID + ROWS[-1][1] / 2

# What is solid: the coffin on two blocks, and around the hole a front with a hole.
static func solid() -> Array:
	var all := [[Vector3(-0.66, LOW / 2, 0.02), Vector3(0.36, LOW, 0.5)], [Vector3(0.62, LOW / 2, 0.02), Vector3(0.36, LOW, 0.5)], [Vector3(0, LOW / 2, -0.08), Vector3(1.0, LOW, 0.3)]]
	var x := -0.98
	for k in ROWS.size():
		var long: float = ROWS[k][0]
		var wide: float = ROWS[k][1]
		var deep := 0.0 if k != 3 else 0.17 # the hole
		all.append([Vector3(x + long / 2, (LOW + TOP) / 2, MID - deep / 2), Vector3(long, TOP - LOW, wide - deep)])
		all.append([Vector3(x + long / 2, TOP + 0.05, MID), Vector3(long, 0.1, wide - 0.02)])
		if deep:
			var front := MID + wide / 2 - 0.03
			for side: float in [-1, 1]:
				var from := x if side < 0 else x + long
				var to: float = RIM.x + side * WIDE * 0.9
				all.append([Vector3((from + to) / 2, (LOW + TOP) / 2, front), Vector3(absf(to - from), TOP - LOW, 0.06)])
				var ends := TOP if side > 0 else LOW
				var rim: float = RIM.y + side * HIGH * 0.9
				all.append([Vector3(RIM.x, (ends + rim) / 2, front), Vector3(WIDE * 2, absf(ends - rim), 0.06)])
		x += long
	return all

func build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("a hole")
	var d := Dressing.new({}, 1)
	var pick := func() -> Material: return d.paint(WOOD[rng.randi() % WOOD.size()])
	var some := func(low: float, high: float) -> float: return rng.randf_range(low, high)
	var tall := (TOP - LOW) / BOARDS
	# The coffin stands on two blocks, in the earth the coffin was pulled out of
	for x: float in [-0.66, 0.62]:
		d.add(Vector3(0.34, LOW, 0.46), Vector3(x, LOW / 2, 0.02), d.paint("5a5f58"))
		d.add(Vector3(0.4, 0.07, 0.52), Vector3(x, LOW - 0.035, 0.02), d.paint("6b726a"))
	d.add(Vector3(1.0, LOW - 0.01, 0.3), Vector3(0, LOW / 2, -0.08), d.paint("0d0a08")) # lower than the blocks, or both flicker
	for i in 34:
		var x: float = some.call(-1.12, 1.12)
		var out: float = some.call(0.0, 1.0)
		var size := Vector3(some.call(0.1, 0.26), some.call(0.05, 0.2) * (1.2 - out), some.call(0.1, 0.22))
		d.add(size, Vector3(x, size.y * 0.35, 0.06 + out * 0.46), d.paint(["2e2218", "3a2b1e", "251b13"][rng.randi() % 3]), Vector3(some.call(-0.3, 0.3), some.call(0, 3), some.call(-0.3, 0.3)))
	d.skull(Vector3(-0.24, 0.05, 0.4), Vector3(-0.25, PI - 0.5, 0.2))
	for b: Array in [[Vector3(0.05, 0.05, 0.36), Vector3(0.0, 0.1, 0.47), Vector3(0.1, 1.1, 0)], [Vector3(0.04, 0.04, 0.26), Vector3(0.72, 0.12, 0.44), Vector3(0.2, -0.7, 0)]]:
		d.add(b[0], b[1], d.paint("a89a78"), b[2])
	# The coffin's sides, board over board
	var x := -0.98
	for k in ROWS.size():
		var long: float = ROWS[k][0]
		var wide: float = ROWS[k][1]
		var front := MID + wide / 2
		var middle := x + long / 2
		var hole := k == 3
		d.add(Vector3(long, TOP - LOW - 0.02, wide - (0.13 if not hole else 0.3)), Vector3(middle, (TOP + LOW) / 2, MID - (0.0 if not hole else 0.085)), Arena.matte(Color.BLACK))
		for i in BOARDS * 2 if hole else BOARDS:
			var each := tall / 2 if hole else tall
			var y := LOW + each * (i + 0.5)
			var gap := 0.02 if not hole or i % 2 else 0.0 # light comes through there
			var off: float = (y - RIM.y) / HIGH
			var out: float = some.call(-0.004, 0.006)
			if not hole or absf(off) >= 1:
				d.add(Vector3(long - 0.004, each - gap, 0.05), Vector3(middle, y - gap / 2, front - 0.025 + out), pick.call())
				continue
			var gnawed := WIDE * sqrt(1 - off * off)
			for side: float in [-1, 1]: # what's left of the board on both sides of the hole
				var from := x if side < 0 else x + long
				var to: float = RIM.x + side * (gnawed + some.call(-0.03, 0.025))
				d.add(Vector3(absf(to - from), each - gap, 0.05), Vector3((from + to) / 2, y - gap / 2, front - 0.025 + out), pick.call())
				d.add(Vector3(some.call(0.02, 0.05), each - gap - 0.004, 0.056), Vector3(to + side * 0.012, y - gap / 2, front - 0.026 + out), d.paint(RAW))
		x += long
	for side: float in [-1, 1]: # the coffin's ends
		var wide: float = ROWS[0 if side < 0 else -1][1]
		for i in BOARDS:
			d.add(Vector3(0.05, tall - 0.012, wide - 0.01), Vector3(side * 0.985, LOW + tall * (i + 0.5), MID), pick.call())
		for k in 3:
			d.add(Vector3(0.02, 0.022, 0.022), Vector3(side * 1.012, LOW + 0.1 + k * 0.22, MID + wide * 0.32), d.paint("8a8e90", 0.6))
	for b: Array in [[Vector3(0.012, 0.6, 0.2), Vector3(-0.112, 0.68, 0.2)], [Vector3(0.012, 0.6, 0.2), Vector3(0.532, 0.68, 0.2)], [Vector3(0.64, 0.012, 0.2), Vector3(RIM.x, TOP - 0.012, 0.2)], [Vector3(0.64, 0.012, 0.2), Vector3(RIM.x, LOW + 0.008, 0.2)]]: # and nothing but black in there
		d.add(b[0], b[1], Arena.matte(Color.BLACK))
	for i in 17: # splinters, and the marks of teeth
		var a: float = i * TAU / 17 + some.call(-0.12, 0.12)
		var at := RIM + Vector3(cos(a) * WIDE, sin(a) * HIGH * 0.95, -0.012)
		d.add(Vector3(some.call(0.05, 0.13), 0.013, 0.014), at, d.paint([RAW, "8a5a30", "c89a62"][rng.randi() % 3]), Vector3(some.call(-0.5, 0.5), some.call(-0.9, 0.9), a + some.call(-0.45, 0.45)))
	for g: Array in [[-0.62, 0.47, -0.02, 0.58], [0.62, 0.6, 3.3, 0.72], [0.4, 0.96, 3.9, 0.95]]: # old scratches, dragged into the hole: from here, to there
		for i in 4:
			var goes := Vector2(g[0], g[1] + (i - 1.5) * 0.036)
			var to := Vector2(g[2] if g[2] < 1 else RIM.x + WIDE * 0.9, g[3] + (i - 1.5) * 0.03) + Vector2(some.call(-0.05, 0.05), 0)
			for k in 7: # in jerks
				var a := goes.lerp(to, k / 7.0) + Vector2(0, some.call(-0.006, 0.006))
				var b := goes.lerp(to, (k + 1) / 7.0)
				var way := b - a
				var mid := (a + b) / 2
				d.add(Vector3(way.length() + 0.006, 0.013 - 0.007 * absf(k - 3) / 3, 0.006), Vector3(mid.x, mid.y, front_at(mid.x) + 0.006), d.paint("1a0e06" if (k + i) % 3 else RAW), Vector3(0, 0, way.angle()))
	for i in 9: # and what has run out of the hole
		var off: float = some.call(-0.15, 0.16)
		var long: float = some.call(0.05, 0.2)
		d.add(Vector3(some.call(0.014, 0.04), long, 0.008), Vector3(RIM.x + off, RIM.y - HIGH * sqrt(1 - pow(off / 0.19, 2)) - long / 2 + 0.03, RIM.z + 0.003 + i * 0.0005), d.paint(["3a0806", "4a0c08", "2a0605"][i % 3]))
	var lit := Node3D.new() # right behind the boards, and at the back of the hole
	x = -0.98
	for k in ROWS.size():
		var parts: Array = [[x + 0.02, x + ROWS[k][0] - 0.01]] if k != 3 else [[x + 0.01, RIM.x - WIDE - 0.03], [RIM.x + WIDE + 0.03, x + ROWS[k][0] - 0.01]]
		for p: Array in parts:
			lit.add_child(Arena.mesh_box(Vector3(p[1] - p[0], TOP - LOW - 0.04, 0.006), Arena.matte(Color.BLACK), Vector3((p[0] + p[1]) / 2, (TOP + LOW) / 2, MID + ROWS[k][1] / 2 - 0.057)))
		x += ROWS[k][0]
	lit.add_child(Arena.mesh_box(Vector3(0.62, TOP - LOW - 0.04, 0.006), Arena.matte(Color.BLACK), Vector3(RIM.x, (TOP + LOW) / 2, 0.142)))
	inside = Arena.merge(lit)
	inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inside.hide()
	look.add_child(lit)
	Arena.batch(look, d.boxes)
	build_lid(rng)
	build_rags(rng)
	var says := Label3D.new()
	says.text = "REACH IN"
	says.font_size = 40
	says.outline_size = 10
	says.pixel_size = 0.0044
	says.modulate = Color("e8c48a")
	says.position = Vector3(-0.55, 0.7, 0.318)
	says.rotation = Vector3(0, -0.15, 0.03)
	look.add_child(says)
	# The one before you
	var glove := Node3D.new()
	Armory.shape(glove, "open", -1)
	glove.position = Vector3(0.36, 0.2, 0.42)
	glove.rotation = Vector3(0.35, 0.7, -0.25)
	glove.add_child(Arena.mesh_box(Vector3(0.034, 0.03, 0.12), Arena.matte(Color("b8a884")), Vector3(0, 0.0, 0.1)))
	glove.add_child(Arena.mesh_box(Vector3(0.05, 0.034, 0.03), Arena.matte(Color("7a1410")), Vector3(0, 0.0, 0.065)))
	look.add_child(glove)
	lamp.light_color = FIRE
	lamp.omni_range = 5.5
	lamp.position = Vector3(0.05, 1.5, 0.75)
	add_child(lamp)

func build_lid(rng: RandomNumberGenerator) -> void:
	var d := Dressing.new({}, 1)
	var x := -0.98
	for row: Array in ROWS:
		d.add(Vector3(row[0] + 0.004, 0.06, row[1] + 0.06), Vector3(x + row[0] / 2, 0.03, 0), d.paint("4a3424"))
		d.add(Vector3(row[0] + 0.004, 0.04, row[1] - 0.12), Vector3(x + row[0] / 2, 0.08, 0), d.paint("54402c"))
		x += row[0]
	d.add(Vector3(0.95, 0.02, 0.07), Vector3(0.02, 0.108, 0), d.paint("a88642", 0.8))
	d.add(Vector3(0.07, 0.02, 0.36), Vector3(0.26, 0.108, 0), d.paint("a88642", 0.8))
	for at: Array in [[-0.84, 0.03, 0.09], [-0.7, -0.09, 0.17], [-0.5, 0.05, 0.05], [0.6, -0.13, 0.2], [0.75, 0.02, 0.12], [0.9, -0.08, 0.07]]:
		var tall: float = at[2]
		var foot := Vector3(at[0], 0.1, at[1])
		d.add(Vector3(0.062, tall, 0.062), foot + Vector3.UP * tall / 2, d.paint("d8cba8"))
		d.add(Vector3(0.12, 0.014, 0.11), foot + Vector3.UP * 0.007, d.paint("c8b890"))
		d.add(Vector3(0.022, tall * 0.7, 0.02), foot + Vector3(0.034, tall * 0.55, 0.012), d.paint("e4d8b8"))
		var flame := Node3D.new()
		flame.position = foot + Vector3.UP * (tall + 0.012)
		flame.add_child(Arena.mesh_box(Vector3(0.026, 0.052, 0.026), Arena.glow(Color("ff9a28"), 3), Vector3(0, 0.026, 0)))
		flame.add_child(Arena.mesh_box(Vector3(0.016, 0.034, 0.016), Arena.glow(Color("fff0b0"), 4), Vector3(0, 0.05, 0)))
		Arena.merge(flame).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lid.add_child(flame)
		flames.append(flame)
	for along: float in [-0.42, 0.86]: # chains, that were meant to keep the coffin shut
		for i in 9:
			var up := i < 4
			var at := Vector3(along + sin(i * 1.7) * 0.012, -0.34 + i * 0.1 if up else 0.12, front_at(along) - MID + 0.03 if up else front_at(along) - MID - (i - 3.6) * 0.09)
			d.add(Vector3(0.05, 0.1, 0.016) if i % 2 else Vector3(0.016, 0.1, 0.05), at, d.paint("6a6e70", 0.7), Vector3(0 if up else PI / 2, 0, rng.randf_range(-0.1, 0.1)))
	# A sign that tells from far off what the box is
	d.add(Vector3(0.46, 0.68, 0.04), Vector3(-0.36, 0.44, -0.24), d.paint("5e4526"), Vector3(0, 0, 0.06))
	d.add(Vector3(0.12, 0.8, 0.05), Vector3(-0.6, 0.4, -0.25), d.paint("5a3820"), Vector3(0, 0, 0.03))
	Arena.batch(lid, d.boxes)
	var sign := Node3D.new()
	for i in ASK.size():
		for k in 5:
			if ASK[i][k] == "#":
				sign.add_child(Arena.mesh_box(Vector3(0.062, 0.062, 0.016), Arena.glow(FIRE, 1.6), Vector3((k - 2) * 0.064, (3 - i) * 0.066, 0)))
	question = Arena.merge(sign)
	question.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign.position = Vector3(-0.35, 0.45, -0.214)
	sign.rotation.z = 0.06
	lid.add_child(sign)
	lid.position = Vector3(0, TOP, MID)
	lid.rotation.y = 0.025

# Torn lining around the hole, what comes out of the hole when something passes, and a dead body's hair.
func build_rags(rng: RandomNumberGenerator) -> void:
	for i in 8:
		var a := lerpf(0.25, PI - 0.25, i / 7.0) + rng.randf_range(-0.08, 0.08)
		var long := rng.randf_range(0.07, 0.1) if i in [0, 7] else rng.randf_range(0.04, 0.085)
		var root := Node3D.new()
		root.position = RIM + Vector3(cos(a) * WIDE * 0.98, sin(a) * HIGH * 0.93, -0.006 - i % 3 * 0.0013) # no two in the same place, or the two would flicker
		root.rotation.z = -cos(a) * 0.25
		look.add_child(root)
		var parts: Array[Node3D] = []
		var on := root
		for k in 3:
			var one := Node3D.new()
			one.position.y = -long if k else 0.0
			var m := Arena.mesh_box(Vector3(0.05 - k * 0.011, long + 0.006, 0.007 - k * 0.0007), Arena.matte(Color(["4e1620", "42121a", "6e6252"][(i + k / 2) % 3]).darkened(k * 0.12)), Vector3(0, -long / 2, 0))
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			one.add_child(m)
			on.add_child(one)
			parts.append(one)
			on = one
		rags.append({parts = parts, by = rng.randf() * TAU, loose = rng.randf_range(0.75, 1.2)})
	for i in 9:
		var root := Node3D.new()
		var a := i * TAU / 9 + rng.randf_range(-0.2, 0.2)
		root.position = RIM + Vector3(cos(a) * 0.075, sin(a) * 0.07 + 0.02, -0.03)
		look.add_child(root)
		var parts: Array[Node3D] = []
		var on := root
		for k in 5:
			var one := Node3D.new()
			one.position.z = 0.075 if k else 0.0
			var m := Arena.mesh_box(Vector3(0.014 - k * 0.0015, 0.011 - k * 0.001, 0.08), Arena.matte(Color("0e0a08") if i % 3 else Color("2a1c12")), Vector3(0, 0, 0.0375))
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			one.add_child(m)
			on.add_child(one)
			parts.append(one)
			on = one
		root.hide()
		hair.append({root = root, parts = parts, by = rng.randf() * TAU})
	var from := RIM + Vector3(-0.02, -HIGH * 0.86, -0.02)
	for i in 4: # slime runs together over the edge, and hangs down in strings
		var x := (i - 1.5) * 0.08 + rng.randf_range(-0.012, 0.012)
		var root := Node3D.new()
		root.position = RIM + Vector3(x, HIGH * sqrt(maxf(1 - pow(x / WIDE, 2), 0.05)) * 0.92, 0.012)
		var long := rng.randf_range(0.14, 0.4)
		for part: Array in [[Vector3(0.016, long, 0.014), Vector3(0, -long / 2, 0)], [Vector3(0.034, 0.05, 0.03), Vector3(0, -long, 0)], [Vector3(0.028, 0.03, 0.02), Vector3(0, 0, -0.008)]]:
			root.add_child(Arena.mesh_box(part[0], slimy[i % 2], part[1]))
		Arena.merge(root).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.hide()
		look.add_child(root)
		strings.append(root)
	build_teeth(rng)
	for i in 5: # cartridges, that roll to the edge
		var one := Arena.mesh_box(Vector3(0.032, 0.032, 0.084), Arena.glow(Color("d0902c"), 0.45))
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		one.hide()
		look.add_child(one)
		brass.append(one)
	for k in 6:
		var one := Arena.mesh_box(Vector3(0.21 + sin(k * 2.1) * 0.03, 0.013, 0.062), Arena.matte(Color("b4a890") if k % 2 else Color("9c917c")), from)
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		one.hide()
		look.add_child(one)
		shroud.append(one)

# Two rows of teeth round the hole, crooked, wet and brown, and one eye between the rags. Not there unless the thing in the box has the player's hand.
func build_teeth(rng: RandomNumberGenerator) -> void:
	for up: float in [1, -1]:
		var row := Node3D.new()
		row.position = RIM + Vector3(0, up * HIGH * 0.92, 0.005)
		var shown := Node3D.new()
		row.add_child(shown)
		for i in 6:
			var x := (i - 2.5) * 0.062 + rng.randf_range(-0.008, 0.008)
			var high := (1 - sqrt(maxf(1 - pow(x / WIDE, 2), 0.1))) * HIGH * 0.8
			var long := rng.randf_range(0.075, 0.125) * (1.25 if i in [1, 4] else 1.0)
			shown.add_child(Arena.mesh_box(Vector3(0.066, 0.06, 0.07), Arena.glow(Color("5a1418"), 0.35), Vector3(x, -up * (high - 0.012), -0.012)))
			for k in 3: # each gets thinner in steps
				shown.add_child(Arena.mesh_box(Vector3(0.044 - k * 0.012, long / 3 + 0.004, 0.04 - k * 0.009), Arena.glow(Color(["a8925a", "c8b888", "e4dcc0"][k]), 0.32), Vector3(x + rng.randf_range(-0.003, 0.003), -up * (high + 0.02 + long * (k + 0.5) / 3), 0)))
			if i % 2: # and what's between the teeth
				shown.add_child(Arena.mesh_box(Vector3(0.016, 0.05, 0.014), slimy[0], Vector3(x + 0.03, -up * (high + 0.045), 0.012)))
		Arena.merge(shown).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		row.hide()
		look.add_child(row)
		gums.append(row)
	eye.position = RIM + Vector3(0.045, 0.045, -0.1)
	eye.scale = Vector3.ONE * 1.5
	for part: Array in [[Vector3(0.1, 0.075, 0.03), Vector3.ZERO, "d8cf9a", 0.9], [Vector3(0.018, 0.05, 0.008), Vector3(-0.034, 0.004, 0.015), "a02a1c", 0.6], [Vector3(0.05, 0.014, 0.008), Vector3(0.02, -0.026, 0.015), "a02a1c", 0.5]]:
		eye.add_child(Arena.mesh_box(part[0], Arena.glow(Color(part[2]), part[3]), part[1]))
	eye.add_child(Arena.mesh_box(Vector3(0.034, 0.046, 0.014), Arena.glow(Color("e8861c"), 1.5), Vector3(0, 0, 0.016)))
	eye.add_child(Arena.mesh_box(Vector3(0.014, 0.034, 0.012), Arena.matte(Color.BLACK), Vector3(0, 0, 0.022)))
	for up: float in [1, -1]:
		var lid := Arena.mesh_box(Vector3(0.12, 0.05, 0.03), Arena.glow(Color("4a3a30"), 0.2), Vector3(0, up * 0.05, 0.02))
		eye.add_child(lid)
		lids.append(lid)
	for m: MeshInstance3D in eye.get_children():
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eye.hide()
	look.add_child(eye)

# --- What the box does ---

# Here, and for friends.
func says(something: String, light := Color.BLACK) -> void:
	shows(something, light)
	if arena.coop:
		arena.coop.net.tell("dark", [arena.wave, something, light])

# rag, rounds, steel, hair, wet, warm and lure: the named thing is against the player's hand now. "" and nothing is any more.
func shows(something: String, light := Color.BLACK) -> void:
	if wrecked:
		return
	alone = 0.0
	var was: bool = arena.quiet
	arena.quiet = true
	var at := to_global(RIM)
	match something:
		"rag", "rounds", "steel", "hair", "wet", "warm", "lure":
			hushed = false
			what = something
			glow = light
			t = 0
			beat = 0
		"":
			what = ""
		"opens": # the thing in there wasn't dead at all
			calm()
			lifts.speed.y += 3.4
			rock.speed += Vector3(-1.6, 0, 2.2)
			arena.play("box_wake", at)
			dust(at, 16, 1.0)
		"rustle":
			rock.speed += Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.5, 0.5))
			arena.play("sifting", at, randf_range(0.75, 1.27))
			if randf() < 0.4:
				dust(at, 3, 0.5)
		"holds": # the thing in there holds a breath
			hushed = true
			breath = maxf(breath, 0.35)
			arena.play("box_holds", at)
			var motes = arena.burst(at + global_basis.z * 0.42, Color("b8a888"), 26, 0.016) # drawn in
			motes.shine = 0.4
			motes.direction = -global_basis.z
			motes.spread = 26
			motes.slowest = 0.8
			motes.fastest = 1.7
			motes.gravity = 0
			motes.life = 0.34
		"breathes": # the thing let the player go, and breathes again
			hushed = false
			breath = 1.0
			lifts.speed.y += 1.6
			hops.speed.y += 1.4
			rock.speed += Vector3(-2.2, 0, 0)
			bites = 0.3 # right behind your hand
			chomps.speed.y += 14
			arena.play("shut_empty", at)
			dust(at, 14, 1.6)
		"bites":
			hushed = false
			breath = 1.0
			rock.speed += Vector3(4.0, 0, 2.5)
			lifts.speed.y += 2.8
			hops.speed.y += 2.6
			bites = INF
			chomps.speed.y += 16
			arena.play("box_maul", at)
			spill(at, 2.0)
		"chews":
			breath = 0.8
			rock.speed += Vector3(randf_range(1.2, 2.4), 0, randf_range(-2.4, 2.4))
			lifts.speed.y += randf_range(0.8, 2.4)
			hops.speed.y += randf_range(1.4, 2.6)
			bites = INF
			chomps.speed.y += randf_range(12, 18)
			arena.play("chew_bone", at, randf_range(0.78, 1.09))
			spill(at, 1.0)
		"nips": # you got away, but not all of you
			hushed = false
			breath = 1.0
			bites = 0.45
			chomps.speed.y += 18
			rock.speed += Vector3(3.4, 0, 2.0)
			lifts.speed.y += 2.2
			hops.speed.y += 2.0
			arena.play("box_nip", at)
			spill(at, 1.7)
		"tugs": # the thing has the other end of the gun
			hushed = false
			bites = INF
			chomps.speed.y += 9
			rock.speed += Vector3(randf_range(1.6, 2.8), 0, randf_range(-2.4, 2.4))
			lifts.speed.y += randf_range(0.6, 1.6)
			hops.speed.y += randf_range(0.8, 1.6)
			arena.play("tooth_steel", at, randf_range(0.79, 1.09))
			var scrapes = arena.burst(at, Color("ffb050"), 14, 0.018)
			scrapes.direction = global_basis.z
			scrapes.spread = 60
			scrapes.fastest = 2.4
			scrapes.life = 0.5
		"gulps":
			hushed = false
			bites = 0.0
			breath = -1.0
			rock.speed += Vector3(3.0, 0, 1.5)
			lifts.speed.y += 2.4
			arena.play("gun_gulp", at)
			dust(at, 14, 1.6)
		"shot":
			rock.speed += Vector3(-2.4, 0, randf_range(-2, 2))
			lifts.speed.y += 1.6
			arena.play("box_pain", at)
			spill(at, 1.8)
		"lets_go":
			calm()
			rock.speed += Vector3(-2.6, 0, 1.4)
			lifts.speed.y += 1.8
			dust(at, 12, 1.6)
		"breaks":
			breaks()
	arena.quiet = was

static var lumps := {} # built once
# A block with the colour in the mesh, for arena.toss.
static func lump(size: Vector3, mat: Material) -> MeshInstance3D:
	var key := [size, mat]
	if key not in lumps:
		var root := Node3D.new()
		root.add_child(Arena.mesh_box(size, mat))
		lumps[key] = Arena.merge(root).mesh
		root.free()
	var m := MeshInstance3D.new()
	m.mesh = lumps[key]
	return m

static func board(i: int) -> MeshInstance3D:
	return lump(Vector3(0.2 + i % 4 * 0.1, 0.05, 0.12 + i % 3 * 0.08), Dressing.new({}, 0).paint(WOOD[i % WOOD.size()]))

static func chip(i: int) -> MeshInstance3D:
	return lump(Vector3(0.03, 0.02, 0.09 + i * 0.05), Arena.matte(Color("8a5c30")))

static func cartridge() -> MeshInstance3D:
	return lump(Vector3(0.03, 0.03, 0.078), Arena.glow(Color("d0902c"), 0.45))

# One of each kind of lump, and of what the player can drag out: for warmup.gd, or the first lumps take a whole frame.
static func warm() -> Node3D:
	var all := Node3D.new()
	for i in 9:
		all.add_child(board(i))
	for i in 3:
		all.add_child(chip(i))
	all.add_child(cartridge())
	for what: String in ["rounds", "rag", "hair", "arm"]:
		all.add_child(Reach.thing({what = what, id = ""}))
	return all

# On a floor you've come back to: burnt down, and nobody in there.
func sleeps() -> void:
	set_process(false)
	lamp.hide()
	question.hide()
	for n: Node3D in flames + look.find_children("*", "Label3D", false, false) as Array[Node3D]:
		n.hide()

# The player who had an arm in there is gone, whatever was going on.
func calm() -> void:
	what = ""
	hushed = false
	bites = 0.0

# Whether any player's arm is in the box, or just out of the box.
func has_arm() -> bool:
	return arena.player.reach.how != "" and arena.player.reach.hole == self or arena.coop != null and arena.coop.arm_in(global_position) != ""

func dust(at: Vector3, many: int, power: float) -> void:
	var b = arena.burst(at, Color("6a5a48"), many, 0.026) # small: your face is right there
	b.shine = 0
	b.direction = global_basis.z + Vector3.DOWN * 0.2
	b.spread = 50
	b.slowest = 0.3 * power
	b.fastest = 1.5 * power
	b.life = 0.7
	b.shrinks = true

func spill(at: Vector3, power: float) -> void:
	Reach.gore(arena, at, global_basis.z + Vector3.DOWN * 0.3, power)
	for i in 2:
		arena.stains.drip(at + global_basis * Vector3(randf_range(-0.2, 0.2), 0, randf_range(0.1, 0.4)), randf_range(0.2, 0.4))

# A zombie comes out of the box, through the lid.
func breaks() -> void:
	wrecked = true
	calm()
	for n: Node3D in gums + [eye] as Array[Node3D]:
		n.hide()
	arena.play("box_burst", global_position + Vector3.UP)
	for i in 9:
		var one := board(i)
		look.add_child(one)
		one.position = Vector3(randf_range(-0.8, 0.8), TOP + 0.05, randf_range(-0.1, 0.3))
		arena.toss(one, global_basis * Vector3(randf_range(-2.5, 2.5), randf_range(2.5, 5.5), randf_range(0.5, 3.5)), "clack")
		one.free()
	dust(global_position + Vector3.UP * 1.1, 40, 2.4)
	lid.hide()
	lamp.light_energy = 0.25

# --- Every frame ---

func _process(delta: float) -> void:
	if not is_inside_tree() or wrecked:
		return
	var near: float = global_position.distance_to(arena.player.position)
	if near > FAR:
		return
	delta = minf(delta, 0.05)
	clock += delta
	t += delta
	alone = 0.0 if has_arm() else alone + delta
	if alone > FORGETS and (what or hushed or bites > 1): # the player with the arm left, or lost the line. Nobody tells this machine what became of the arm
		calm()
	if what and not hushed:
		goes_on(delta)
	elif near < 9 and not arena.is_cleared() and not hushed: # there's something in there, and the thing hears the player
		idle -= delta
		if idle <= 0:
			idle = randf_range(4, 11) * (0.6 if near < 4 else 1.0)
			shows("rustle")
			lifts.speed.y += randf_range(0.5, 1.7)
	rock.step(Vector3.ZERO, delta)
	lifts.step(Vector3.ZERO, delta)
	hops.step(Vector3.ZERO, delta)
	show_teeth(delta)
	weighs = lerpf(weighs, float(what == "steel"), 1 - exp(-delta * 9)) # something heavy leans on the boards
	look.rotation = Vector3(rock.at.x * 0.05 + weighs * 0.028, rock.at.y * 0.05, rock.at.z * 0.03)
	look.position.y = maxf(hops.at.y, 0) * 0.55
	lid.position.y = TOP + maxf(lifts.at.y, 0) * 0.35
	lid.rotation.z = maxf(lifts.at.y, 0) * 0.22
	# Everything in there breathes, and holds that breath
	var to := 0.12 + 0.16 * sin(clock * 1.9) + 0.06 * sin(clock * 5.3)
	if hushed:
		to = -1.0
	elif what == "warm":
		to = sin(t * TAU / 1.25) * 1.1
	breath = lerpf(breath, to, 1 - exp(-delta * (17 if hushed else 8)))
	for r in rags:
		for k in 3:
			r.parts[k].rotation.x = -breath * r.loose * (0.85 if k == 0 else 0.4) + sin(clock * (6.1 + k) + r.by) * 0.07 * (0.15 if hushed else 1.0)
	burns = lerpf(burns, lerpf(0.06, 0.34, Reach.gloom(arena)) if hushed else 0.3 if arena.is_cleared() else 1.0, 1 - exp(-delta * (22 if hushed else 5)))
	var flickers := 0.86 + 0.14 * sin(clock * 9.1) * sin(clock * 5.7 + 1)
	for i in flames.size():
		var f := flames[i]
		var high := burns * (0.85 + 0.25 * sin(clock * (11 + i) + i * 2.0))
		f.scale = Vector3(lerpf(0.5, 1, burns), maxf(high, 0.12), lerpf(0.5, 1, burns))
		var draws := clampf(breath, -1, 1) # towards the hole, or away from the hole
		f.rotation = Vector3(draws * -0.5 if hushed else sin(clock * 3.1 + i) * 0.08 + draws * 0.12, 0, signf(f.position.x - RIM.x) * draws * -0.35 + sin(clock * 4.3 + i * 2.2) * 0.1)
	question.visible = burns > 0.4 and not hushed
	shines = lerpf(shines, float(what != "" and glow != Color.BLACK and not hushed), 1 - exp(-delta * 13))
	var lies := what == "lure" # the light swells and fades, slowly, like a sleeper's breath
	var swell := 0.5 - 0.5 * cos(t * TAU / SWELL)
	var lit := shines * (0.12 + 0.88 * swell if lies else 0.75 + 0.25 * sin(clock * 21) * sin(clock * 13.7))
	inside.visible = shines > 0.05
	if inside.visible:
		inside.material_override = Arena.glow(glow.darkened(0.25 if not lies else snappedf(0.8 - 0.55 * swell, 0.05)), 1.0)
	lamp.light_color = FIRE.lerp(glow, clampf(shines * 1.3, 0, 1)) if glow != Color.BLACK else FIRE
	lamp.light_energy = (0.95 * burns * flickers) * (1 - shines * 0.5) + lit * 2.6
	hair_out = move_toward(hair_out, float(what == "hair"), delta / (0.28 if what == "hair" else 0.5))
	for h in hair if hair_out > 0 or hair[0].root.visible else []:
		h.root.visible = hair_out > 0.02
		h.root.scale.z = maxf(hair_out, 0.02)
		for k in 5:
			h.parts[k].rotation = Vector3(-0.1 + sin(clock * 5 + h.by - k) * 0.22, sin(clock * 3.7 + h.by * 2 - k * 0.8) * 0.25, 0)
	rolls = move_toward(rolls, float(what == "rounds"), delta / (0.15 if what == "rounds" else 0.3))
	for i in brass.size() if rolls > 0 or brass[0].visible else 0:
		var x := (i - 2) * 0.06 + sin(clock * (13 + i) + i * 3.0) * 0.008
		brass[i].visible = rolls > 0.05 and i < rolls * 7
		brass[i].position = RIM + Vector3(x, -HIGH * sqrt(maxf(1 - pow(x / WIDE, 2), 0.05)) * 0.86 + absf(sin(clock * (17 + i * 2) + i)) * 0.02, lerpf(-0.09, 0.012, rolls) + sin(clock * 11 + i * 2.2) * 0.016)
		brass[i].rotation = Vector3(0, sin(i * 5.3) * 1.2 + sin(clock * 9 + i) * 0.5, clock * (3 + i % 3) * (1 if i % 2 else -1))
	slimed = move_toward(slimed, float(what == "wet") + float(lies) * 0.55, delta / (0.5 if what == "wet" else 0.9))
	for i in strings.size() if slimed > 0 or strings[0].visible else 0:
		strings[i].visible = slimed > 0.02
		strings[i].scale.y = clampf(slimed * 1.5 - i % 3 * 0.25, 0.02, 1) * (1 + 0.12 * sin(clock * 2.7 + i * 1.9))
		strings[i].rotation.z = sin(clock * 1.9 + i) * 0.05
	shroud_out = move_toward(shroud_out, float(what == "rag") * (0.75 + 0.25 * sin(t * 2.6)), delta / 0.4)
	for k in shroud.size() if shroud_out > 0 or shroud[0].visible else 0: # over the edge of the hole, and down
		var along := k * 0.055 - (1 - shroud_out) * 0.52
		shroud[k].visible = along > -0.05
		var over := clampf(along - 0.05, 0, 9)
		shroud[k].position = RIM + Vector3(-0.02 + sin(clock * 2.3 + k * 0.5) * 0.022, -HIGH * 0.86 - over * 0.96, -0.02 + minf(along, 0.05) + 0.022)
		shroud[k].rotation.x = 0.15 if along < 0.05 else PI / 2 - 0.12

# What the thing goes on doing while the thing is there.
func goes_on(delta: float) -> void:
	beat -= delta
	if beat > 0:
		return
	beat_no += 1
	var first := t < 0.1
	var at := to_global(RIM)
	var was: bool = arena.quiet
	arena.quiet = true
	match what:
		"rag": # the rag slides, and gives
			beat = randf_range(0.42, 0.6)
			arena.play("rag_fold", at, randf_range(0.8, 0.95), 0 if first else -2)
			var lint = arena.burst(at, Color("8a8070"), 6, 0.018)
			lint.shine = 0
			lint.direction = global_basis.z
			lint.fastest = 0.8
			lint.gravity = -0.6
			lint.life = 1.1
		"rounds": # the rounds rattle, and roll away
			beat = randf_range(0.09, 0.3)
			arena.play("loose_rounds", at, randf_range(0.95, 1.3), 1 if first else -2)
			rock.speed.z += randf_range(-0.5, 0.5)
			for i in 2 if first else int(randf() < 0.35):
				var one := cartridge()
				look.add_child(one)
				one.position = RIM + Vector3(randf_range(-0.13, 0.13), -HIGH * 0.55, 0.05)
				arena.toss(one, global_basis * Vector3(randf_range(-0.9, 0.9), randf_range(0.4, 1.3), randf_range(0.5, 1.5)), "brass" if i == 0 else "").remove_from_group("gibs")
				one.free()
		"steel": # the steel knocks, and is heavy
			beat = randf_range(0.45, 0.85)
			if first:
				arena.play("steel_find", at)
			else:
				arena.play("steel_shift", at, randf_range(0.77, 0.95))
			rock.speed += Vector3(-2.6 if first else -0.6, 0, randf_range(-0.7, 0.7))
			lifts.speed.y += 1.0 if first else 0.2
			dust(at, 9 if first else 3, 1.0)
			var sparks = arena.burst(at + global_basis * Vector3(randf_range(-0.08, 0.08), -0.06, -0.04), glow if glow != Color.BLACK else Color("ffb050"), 20 if first else 8, 0.02)
			sparks.direction = global_basis.z + Vector3.UP * 0.4
			sparks.spread = 48
			sparks.slowest = 0.5
			sparks.fastest = 2.2
			sparks.life = 0.75
			if glow != Color.BLACK:
				arena.play("steel_glow", at, 1.25, -3)
		"hair": # the hair pulls
			beat = randf_range(0.4, 0.62)
			arena.play("hair_tight", at, randf_range(1.0, 1.25), 2 if first else -1)
			rock.speed.x += 0.8
		"wet": # the wet hand closes softly
			beat = randf_range(0.5, 0.75)
			arena.play("wet_palm", at, randf_range(0.7, 0.85), 1 if first else -2)
			var slime = arena.burst(at + global_basis * Vector3(randf_range(-0.12, 0.12), -HIGH * 0.8, 0.02), Color("5a7a20") if randf() < 0.5 else Color("6a1420"), 7, 0.026)
			slime.shine = 0
			slime.direction = Vector3.DOWN + global_basis.z * 0.6
			slime.spread = 18
			slime.fastest = 0.7
			slime.life = 0.6
			if randf() < 0.6:
				arena.stains.drip(at + global_basis * Vector3(randf_range(-0.1, 0.1), 0, 0.12), 0.12)
		"lure": # the lure doesn't knock. All the player hears is something soft, and very close
			beat = SWELL
			arena.play("false_light", at)
			var glows = arena.burst(at + global_basis.z * 0.03, glow, 5, 0.013) # like spores: the glows hang there
			glows.direction = global_basis.z
			glows.spread = 60
			glows.slowest = 0.05
			glows.fastest = 0.25
			glows.gravity = -0.1
			glows.life = 1.8
		"warm": # the warm thing breathes on the player
			beat = 1.25
			arena.play("hand_breath", at, 0.8, 1)
			var air = arena.burst(at, Color("c8c4bc"), 12, 0.09)
			air.shine = 0
			air.direction = global_basis.z + Vector3.UP * 0.35
			air.spread = 16
			air.slowest = 0.5
			air.fastest = 1.3
			air.damping = 1.4
			air.gravity = -0.35
			air.life = 0.85
			air.shrinks = true
	arena.quiet = was

# The teeth come out of the dark, close on what's there, and grind.
func show_teeth(delta: float) -> void:
	bites -= delta
	bares = move_toward(bares, float(bites > 0), delta / (0.05 if bites > 0 else 0.16))
	chomps.step(Vector3.ZERO, delta)
	var there := bares > 0.01
	if not there and not gums[0].visible:
		return
	var shut := clampf(0.42 + chomps.at.y * 0.9 + 0.1 * sin(clock * 13), 0.0, 1.0)
	for i in 2:
		var up := 1 - i * 2
		gums[i].visible = there
		gums[i].position = RIM + Vector3(sin(clock * 9 + i * 2) * 0.012 * bares, up * (HIGH * 0.92 + 0.06 * (1 - bares) - 0.07 * shut * bares), 0.012 * bares - 0.05 * (1 - bares))
		gums[i].rotation = Vector3(up * (0.5 * (1 - bares) - 0.18 * shut), 0, sin(clock * 7 + i) * 0.05)
	eye.visible = there and bites > 1
	if eye.visible: # the eye looks at the player
		var to: Vector3 = (eye.global_transform.affine_inverse() * arena.player.camera.global_position).normalized()
		eye.rotation = Vector3.ZERO
		for k in [3, 4]:
			eye.get_child(k).position = Vector3(clampf(to.x, -0.7, 0.7) * 0.036, clampf(to.y, -0.6, 0.6) * 0.026, 0.016 + (k - 3) * 0.006)
		var blinks := maxf(1 - absf(fmod(clock, 1.7) - 0.1) * 12, 0) + clampf(chomps.at.y, 0, 0.4)
		for i in 2:
			lids[i].position.y = (1 - i * 2) * lerpf(0.058, 0.026, clampf(blinks, 0, 1))
