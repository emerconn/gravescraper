extends Node3D
# THE FRONT of the fallen skyscraper (bridge_look.gd), and the breaks. Whatever of the tower the player sees from near is built of blocks: pillars, floor slabs, windows
# with shards in the frames, rooms with a real depth behind the windows, torn cladding, cables, soot. The windows are where the city's shader (TOWERS in city.gd) paints
# the windows, so nobody sees where the blocks end and the painted walls begin. In the storeys of the breaks (`ruin`) nothing is painted flat either: slabs, pillars, bits of
# wall, a lift shaft, fires and smoke, each a box of the city's shader, so the grave a hundred metres away sees the same broken tower as the player.
# Places are measured as in the offices: x across, y up from the floor of the bridge, z how deep in. On a wall: a along the wall, y up, z into the house.

const Arena := preload("res://game/arena.gd")
const BAY := 2.6 # from window to window
const ROW := 3.6 # and from storey to storey, as `style` 0 of the city's shader has the windows
const EDGE := Vector2(0.2, 0.22) # the wall beside, under and over a window, as a part of a bay and of a storey
const ROOM := 3.2 # so deep are the rooms behind the front
const CELLS := 7 # the tower breaks in so many pieces across, and as many deep in
const LOW := -14.0 # from about here down the tower is only painted,
const BREAK := 13.0 # and from about here up the tower may be broken
const COAT := 0.3 # so far before the front the smooth wall stands that covers the front until the windows burst
const HOLE := [4.5, -0.35, 4.95] # half of the width of the opening, and from where to where the opening goes
const BARE := -1.0 # what a box of the city's shader is, in place of how many windows are lit (`look.z` in TOWERS): bare concrete,
const FIRE := -2.0 # a fire,
const SMOKE := -3.0 # smoke that drifts off,
const DROPS := -4.0 # and something that falls now and then
enum {STONE, STEEL, GLASS, WOOD, COLD, WARM, SHAKY, COLD_ROOM, WARM_ROOM, SHAKY_ROOM}

static var stock: Array[Material] = [] # what the front is made of, in the order above

var look: Node3D # bridge_look.gd
var todo: Array[Callable] = [] # what is still to be built
var upper := Node3D.new() # the front from the floor of the bridge up,
var lower := Node3D.new() # and what is under the bridge: at the end both fall apart
var piles := [{}, {}] # of both: kind: [[where, size, colour], ...]
var coats := [] # the smooth wall before the front, in pieces: [box as in `far`, when the piece goes]
var far := [] # boxes for the city's shader: [where in the upright city, size, which part, what]
var stub := [] # the torn end of the stump, as `stump` gives the boxes
var painted: MultiMesh # and all of the boxes as one thing
var dice := RandomNumberGenerator.new()
var aside := 0.0 # where the middle of the tower is
var from := 0.0 # the front's left corner
var to := 0.0
var deep := [ROOM, ROOM, ROOM] # how deep the rooms are behind the front and behind both sides: less where the opening is right at the corner
var room_deep := ROOM # and behind the window that is being built
var row := 0.0 # at what height a storey begins, in the city's picture
var heights := [] # how many storeys are left over BREAK, for each piece of the tower
var clock := 0.0
var fire: OmniLight3D
var shines: OmniLight3D

func _ready() -> void:
	name = "face"
	dice.seed = hash([look.arena.tower_seed, "front"])
	look.finds()
	aside = look.shifted()
	from = -look.WIDE / 2 - aside
	to = look.WIDE / 2 - aside
	for k in 2:
		deep[k + 1] = clampf(absf([from, to][k]) - HOLE[0] - 0.4, 0.5, ROOM)
	row = fposmod(look.city.STREET - look.home.y, ROW)
	for k in 2:
		var part: Node3D = [upper, lower][k]
		part.top_level = true
		part.hide()
		add_child(part)
	if not stock:
		mixes()
	var high := dice.randf_range(0, TAU)
	var turn := dice.randf_range(0, TAU)
	for i in CELLS:
		heights.append([])
		for j in CELLS:
			var n := 2.3 + 1.6 * sin(i * 1.05 + high) + 1.3 * cos(j * 0.9 + turn) + dice.randf_range(-0.9, 0.9) + (1.6 if j == 0 and i in [0, CELLS - 1] else 0.0)
			if j > 1: # behind the front the tower ends far more wildly: from the grave, a hundred metres below, a difference of two storeys looks like a straight cut
				n = 3.4 + 3.2 * sin(i * 1.7 + j * 0.6 + high) + 2.6 * cos(j * 1.6 + turn) + dice.randf_range(-1.2, 1.2)
			heights[i].append(clampi(roundi(n), 1 if j == 0 else 0, 5 if j < 2 else 9))
	plan()

# Materials of the offices, only with the colour in each box, and rooms that glow a little, because a lamp for each room would cost too much.
static func mixes() -> void:
	var d := Arena.Dressing.new({}, 0)
	for m: Material in [d.paint("808080"), d.paint("808080", 0.4), d.paint("808080", 0.9), d.paint("7a6248", 0.0, "timber")]:
		stock.append(Arena.ink(m)[0])
	for glows: Array in [["dfe8ff", 1.9], ["ffb468", 1.7], ["d8e6ff", 1.9]]:
		stock.append(Arena.glow(Color(glows[0]), glows[1]).duplicate())
	for glows: Array in [["33465c", 1.0], ["6e451f", 1.0], ["33465c", 1.0]]:
		var m: Material = d.paint("8d8a7c", 0.0, "plaster").duplicate()
		m.emission = Color(glows[0])
		m.emission_energy_multiplier = glows[1]
		stock.append(m)

# --- What is to be built ---

func plan() -> void:
	var out: Vector3 = look.bridge.out
	var across: Vector3 = look.bridge.across
	# Where the city's shader begins to count windows on each wall: along the wall as `p.x` in TOWERS
	var shade: float = look.tower.look.r * 91.7
	var walls := [ # [the wall, how long, along the wall from there]
		[Transform3D(Basis(), Vector3(from, 0, 0)), to - from],
		[Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(from, 0, look.DEEP / CELLS)), look.DEEP / CELLS],
		[Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(to, 0, 0)), look.DEEP / CELLS]]
	for w in walls.size():
		var wall: Transform3D = walls[w][0]
		var turned := Basis(across, Vector3.UP, out) # the wall in the city
		var way := turned * -wall.basis.z
		var along := Vector3(-way.z, 0, way.x)
		var goes := signf(along.dot(turned * wall.basis.x)) # the city may count the windows from the other end
		var starts := along.dot(look.home + turned * wall.origin) / BAY + shade # what the city counts at the wall's first corner
		var a := 0.0
		var number := 0
		while a < walls[w][1] - 0.01:
			var into := fposmod(starts + goes * a / BAY, 1.0) # how far into a bay this is
			if goes < 0:
				into = 1 - into
			if into > 0.998:
				into = 0.0
			var ends := minf(a + (1 - into) * BAY, walls[w][1])
			var glass := Vector2(maxf(a + (EDGE.x - into) * BAY, a + 0.4), minf(a + (1 - EDGE.x - into) * BAY, walls[w][1] - 0.4))
			var y := row + floorf((LOW - row) / ROW) * ROW
			var n := 0
			while y < BREAK + ROW * 6:
				var middle: Vector3 = wall * Vector3((a + ends) / 2, 0, 0.5)
				var left := storeys(middle)
				var over := roundi((y - top()) / ROW)
				if over < left:
					todo.append(bay.bind(wall, Vector2(a, ends), glass if glass.y - glass.x > 0.5 else Vector2.ZERO, y, over == left - 1, hash([w, number, n]), deep[w]))
				if over < 0:
					var piece := AABB(wall * Vector3(a, y, -COAT), Vector3.ZERO).expand(wall * Vector3(ends, y + ROW, -COAT + 0.12))
					if w > 0 or piece.end.x < -look.bridge.HALF or piece.position.x > look.bridge.HALF or piece.end.y < -0.4 or piece.position.y > look.HIGH + 0.4: # the wall before the opening goes with the slam
						coats.append([piece, dice.randf_range(1.0, look.bridge.BREAKS) if dice.randf() < 0.12 else look.bridge.BREAKS + dice.randf_range(0.0, 3.6)]) # a few windows burst with the first cracks, and nearly all in the dust of the fall
				y += ROW
				n += 1
			a = ends
			number += 1
	todo.append(cracks)
	todo.append(hangs)
	for i in CELLS:
		todo.append(crown.bind(i))
	todo.append(under)
	todo.append(ends)
	todo.append(parts)
	todo.append(stands)
	todo.reverse()
	coats.sort_custom(func(c: Array, e: Array) -> bool: return c[1] > e[1])

# From here on the tower may be broken: the beginning of a storey.
func top() -> float:
	return row + roundf((BREAK - row) / ROW) * ROW

func storeys(at: Vector3) -> int:
	return heights[clampi(int((at.x - from) / look.WIDE * CELLS), 0, CELLS - 1)][clampi(int(at.z / look.DEEP * CELLS), 0, CELLS - 1)]

# A little in each step, long before anybody sees the front. Whether all is built.
func builds(whole := false) -> bool:
	var began := Time.get_ticks_usec()
	while todo and (whole or Time.get_ticks_usec() - began < 700):
		todo.pop_back().call()
	return todo.is_empty()

# All boxes of one kind as copies of one box, some hundred in each step.
func stands() -> void:
	for k in 2:
		for kind: int in piles[k]:
			var all: Array = piles[k][kind]
			var copies := Arena.box_copies(all.size())
			copies.custom_aabb = AABB(Vector3(from - 4, LOW - 12, -5), Vector3(look.WIDE + 8, 60, 14))
			var one := Arena.drawn(copies, stock[kind])
			one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # every lamp near the edge would draw the whole front into the lamp's shadow
			for begins in range(0, all.size(), 250):
				todo.append(func() -> void:
					for i in range(begins, mini(begins + 250, all.size())):
						var b: Array = all[i]
						copies.set_instance_transform(i, b[0].scaled_local(b[1] + Vector3.ONE * 2 * Arena.hair(b, i)))
						copies.set_instance_color(i, b[2]))
			[upper, lower][k].add_child(one)
	lamps()

func add(kind: int, at: Transform3D, size: Vector3, color := Color.WHITE) -> void:
	var pile: Dictionary = piles[int(at.origin.y < -0.4)]
	if kind not in pile:
		pile[kind] = []
	pile[kind].append([at, size, color])

func some(low: float, high: float) -> float:
	return dice.randf_range(low, high)

func maybe(chance: float) -> bool:
	return dice.randf() < chance

# --- One window, and the room behind the window ---

# How far that place is from the opening, in metres. Less than 0: in the opening.
func off(at: Vector3) -> float:
	if at.z > ROOM + 0.5:
		return 9.0
	var d := Vector2(absf(at.x) - HOLE[0], maxf(at.y - HOLE[2], HOLE[1] - at.y))
	return Vector2(maxf(d.x, 0), maxf(d.y, 0)).length() + minf(maxf(d.x, d.y), 0) + 0.32 * sin(at.x * 2.3 + at.y * 1.1) + 0.24 * sin(at.y * 3.7 - at.x * 1.9)

# a: from where to where on the wall. glass: the same for the window, or nothing. y: where the storey begins. torn: over this storey there is nothing any more.
func bay(wall: Transform3D, a: Vector2, glass: Vector2, y: float, torn: bool, number: int, far_in: float) -> void:
	room_deep = far_in
	dice.seed = hash([look.arena.tower_seed, number])
	var middle := (a.x + a.y) / 2
	var wide := a.y - a.x
	var here := wall * Vector3(middle, y + ROW / 2, 0)
	var near := off(Vector3(clampf(0.0, here.x - wide / 2, here.x + wide / 2) if absf(wall.basis.x.x) > 0.5 else here.x, clampf(2.0, y, y + ROW), here.z))
	var harm := maxf(clampf(1 - near / 8, 0, 1), clampf(1 - (top() + 5 - y) / 13, 0, 0.85)) * some(0.7, 1.2) + some(0, 0.25)
	var soot := clampf(1 - (top() + 3 - y) / 12, 0, 0.75) * some(0.6, 1.2)
	var put := func(kind: int, at: Vector3, size: Vector3, color := Color.WHITE, turn := Vector3.ZERO) -> void:
		add(kind, wall * Transform3D(Basis.from_euler(turn), at), size, color)
	var tone := func(color: String, light := 1.0) -> Color:
		return (Color(color) * light * some(1.1, 1.45)).lerp(Color("0d0b0a"), soot)
	room(put, a, y, harm, soot, torn, near, wall)
	if near < 0.3 or torn:
		breaks(put, wall, a, glass, y, torn, near, tone)
		return
	# The frame: a pillar, the edge of the floor
	if harm < 0.95 or maybe(0.5):
		put.call(STONE, Vector3(a.x, y + ROW / 2, 0.08), Vector3(0.56, ROW, 0.6), tone.call("615f59"))
	if harm > 0.55: # the concrete is off, and the bars show
		for k in 3:
			put.call(STEEL, Vector3(a.x - 0.16 + k * 0.16, y + some(0.8, 2.8), -0.24), Vector3(0.035, some(0.7, 1.8), 0.035), tone.call("5a3a28"), Vector3(some(-0.08, 0.08), 0, some(-0.1, 0.1)))
		put.call(STONE, Vector3(a.x, y + some(1, 2.6), -0.215), Vector3(0.5, some(0.7, 1.5), 0.03), tone.call("35322e"))
	for k in 3:
		if maybe(1.1 - harm * 0.8):
			put.call(STONE, Vector3(a.x + (k + 0.5) * wide / 3, y + some(-0.02, 0.02), -0.09 + some(-0.03, 0.03)), Vector3(wide / 3 + 0.01, 0.42, 0.36), tone.call("6b685f"))
		else:
			crumbs(put, Vector3(a.x + (k + 0.5) * wide / 3, y, 0.05), tone, 3)
	# Cladding under, over and beside the window, or what is behind the cladding
	var glazed := glass != Vector2.ZERO
	var sill := y + EDGE.y * ROW
	var lintel := y + (1 - EDGE.y) * ROW
	for part: Array in [[y + 0.2, sill], [lintel, y + ROW - 0.2]] if glazed else [[y + 0.2, y + ROW / 2], [y + ROW / 2, y + ROW - 0.2]]:
		for k in 2:
			var at := Vector3(lerpf(a.x + 0.28, a.y - 0.28, 0.25 + 0.5 * k), (part[0] + part[1]) / 2, 0.03)
			var size := Vector3((wide - 0.56) / 2 - 0.025, part[1] - part[0] - 0.02, 0.18)
			if size.x < 0.1:
				continue
			if maybe(harm * 0.72):
				bare(put, at, size, tone)
				if maybe(0.35): # the panel hangs by one corner
					put.call(STEEL, at + Vector3(some(-0.2, 0.2), -0.4, -0.3), Vector3(size.x, size.y, 0.05), tone.call("4d5560"), Vector3(some(0.1, 0.5), some(-0.3, 0.3), some(0.3, 1.1) * (1 if maybe(0.5) else -1)))
			else:
				put.call(STEEL if maybe(0.25) else STONE, at, size, tone.call("474d54" if k else "4d535a"), Vector3(0, 0, some(-0.12, 0.12) * float(maybe(harm * 0.5))))
	if not glazed:
		return
	var high := lintel - sill
	var long := glass.y - glass.x
	var center := (glass.x + glass.y) / 2
	for edge: Array in [[a.x + 0.28, glass.x], [glass.y, a.y - 0.28]]:
		if edge[1] - edge[0] > 0.04:
			put.call(STONE, Vector3((edge[0] + edge[1]) / 2, sill + high / 2, 0.04), Vector3(edge[1] - edge[0], high, 0.2), tone.call("474d54"))
	window(put, center, sill, long, high, harm, tone)
	if maybe(0.14) and harm < 0.8:
		cooler(put, Vector3(center + some(-0.2, 0.2), sill - 0.36, -0.36), tone, maybe(0.3))

# Frame, sill, glass or what is left of the glass, blinds.
func window(put: Callable, center: float, sill: float, long: float, high: float, harm: float, tone: Callable) -> void:
	var bent := some(-0.09, 0.09) * float(maybe(harm))
	var dark: Color = tone.call("22262b")
	put.call(STONE, Vector3(center, sill - 0.03, -0.14), Vector3(long + 0.2, 0.09, 0.42), tone.call("77736a"))
	for side in [-1, 1]:
		put.call(STEEL, Vector3(center + side * (long / 2 - 0.04), sill + high / 2, 0.0), Vector3(0.08, high, 0.12), dark)
		put.call(STEEL, Vector3(center, sill + high / 2 + side * (high / 2 - 0.04), 0.0), Vector3(long, 0.08, 0.12), dark)
	if harm < 0.9 or maybe(0.4):
		put.call(STEEL, Vector3(center, sill + high / 2, 0.02), Vector3(0.06, high, 0.08), dark, Vector3(bent * 2, 0, bent))
	var whole := maybe(0.2 - harm * 0.2)
	for side in [-1, 1]:
		var pane := Vector3(center + side * long / 4, sill + high / 2, 0.03)
		if whole or maybe(0.12 * (1 - harm)):
			put.call(GLASS, pane, Vector3(long / 2 - 0.1, high - 0.12, 0.02), Color("1a2630"))
			continue
		for k in dice.randi_range(1, 4): # shards stand in the frame, with the points inwards
			var on := dice.randi() % 3
			var size := Vector3(some(0.12, 0.34), some(0.15, 0.62), 0.018)
			var at := pane + Vector3(some(-0.3, 0.3), -high / 2 + size.y * 0.4, 0) if on == 0 else pane + Vector3(some(-0.3, 0.3), high / 2 - size.y * 0.4, 0) if on == 1 else pane + Vector3(side * (long / 4 - 0.12), some(-0.7, 0.7), 0)
			put.call(GLASS, at, size, Color("3d5563"), Vector3(0, 0, some(-0.6, 0.6)))
	if maybe(0.3): # blinds, crooked and with gaps
		var left := dice.randi_range(3, 9)
		var slant := some(-0.22, 0.22)
		for k in left:
			if maybe(0.85):
				put.call(STEEL, Vector3(center + some(-0.03, 0.03), sill + high - 0.15 - k * 0.12, 0.18), Vector3(long - 0.12, 0.07, 0.025), tone.call("8a867a"), Vector3(0.5, 0, slant * float(k > 1) + some(-0.03, 0.03)))
	elif maybe(0.28): # a curtain blows out
		var down := some(0.8, 1.7)
		for k in 3:
			put.call(STONE, Vector3(center - long * 0.3 + k * 0.24, sill + high - 0.1 - down / 2, 0.16 - 0.1 * k), Vector3(0.24, down * some(0.7, 1.0), 0.03), tone.call(["6d4038", "77705c", "3f4d55"][int(center * 7) % 3]), Vector3(0.2 * k, 0.25 * (k % 2), some(-0.06, 0.06)))
	if maybe(0.25 + harm * 0.5):
		crumbs(put, Vector3(center + some(-0.4, 0.4), sill + 0.07, -0.14), tone, dice.randi_range(1, 4))

func crumbs(put: Callable, at: Vector3, tone: Callable, many: int) -> void:
	for k in many:
		var size := some(0.08, 0.3)
		put.call(STONE, at + Vector3(some(-0.35, 0.35), size * 0.3, some(-0.1, 0.12)), Vector3(size * some(0.8, 1.5), size, size), tone.call(["6a675f", "57544d", "7b776c"][k % 3]), Vector3(some(-0.5, 0.5), some(0, 6), some(-0.5, 0.5)))

# The cladding is gone: insulation, torn, and steel mesh.
func bare(put: Callable, at: Vector3, size: Vector3, tone: Callable) -> void:
	put.call(STONE, at + Vector3.BACK * 0.08, Vector3(size.x, size.y, 0.1), tone.call("33302c"))
	for k in 2:
		if maybe(0.7):
			put.call(STONE, at + Vector3((k - 0.5) * size.x * 0.5, some(-0.05, 0.05), 0.0), Vector3(size.x * some(0.3, 0.5), size.y * some(0.5, 0.95), 0.08), tone.call("8f7c4c"), Vector3(some(-0.1, 0.1), 0, some(-0.15, 0.15)))
	for k in 4:
		put.call(STEEL, at + Vector3((k - 1.5) * size.x / 4, some(-0.04, 0.04), -0.07), Vector3(0.022, size.y * some(0.7, 1.1), 0.022), tone.call("6b4a34"), Vector3(some(-0.12, 0.05), 0, some(-0.06, 0.06)))
	for k in 2:
		put.call(STEEL, at + Vector3(0, (k - 0.5) * size.y * 0.5, -0.075), Vector3(size.x * some(0.7, 1.0), 0.022, 0.022), tone.call("6b4a34"), Vector3(0, some(-0.06, 0.06), some(-0.05, 0.05)))

func cooler(put: Callable, at: Vector3, tone: Callable, loose: bool) -> void:
	var turn := Vector3(some(0.1, 0.5), 0, some(0.2, 0.6)) if loose else Vector3.ZERO
	var b := Basis.from_euler(turn)
	put.call(STEEL, at, Vector3(0.86, 0.58, 0.44), tone.call("8b8a80"), turn)
	put.call(STONE, at + b * Vector3(-0.14, 0, -0.225), Vector3(0.44, 0.44, 0.02), Color("0f1113"), turn)
	put.call(STEEL, at + b * Vector3(-0.14, 0, -0.24), Vector3(0.44, 0.05, 0.02), tone.call("55585a"), turn + Vector3(0, 0, 0.7))
	put.call(STEEL, at + b * Vector3(-0.14, 0, -0.24), Vector3(0.44, 0.05, 0.02), tone.call("55585a"), turn - Vector3(0, 0, 0.8))
	put.call(STONE, at + Vector3(0.2, -0.75, 0.2), Vector3(0.1, 0.9, 0.03), tone.call("3a2c20")) # rust runs down the wall
	if loose:
		put.call(STEEL, at + Vector3(0.3, 0.5, 0.15), Vector3(0.03, 0.9, 0.03), Color("15181a"), Vector3(0.2, 0, 0.2))

# Behind the window: floor, back wall, maybe a wall to the next room, furniture as dark shapes, and in some rooms light.
func room(put: Callable, a: Vector2, y: float, harm: float, soot: float, torn: bool, near: float, wall: Transform3D) -> void:
	var wide := a.y - a.x
	var middle := (a.x + a.y) / 2
	var deep := room_deep - 0.1
	if near < 1.0 and wall.basis.x.x > 0.5: # the offices are there already: only what is beside and over the offices
		var at := wall * Vector3(middle, y, 0)
		if y < HOLE[2] and y + ROW > HOLE[2]: # half a room over the ceiling of the offices
			put.call(STONE, Vector3(middle, (HOLE[2] + y + ROW) / 2, deep), Vector3(wide, y + ROW - HOLE[2], 0.1), Color("2c2b29"))
		if absf(at.x) + wide / 2 < HOLE[0] + 0.3:
			return
		var outside := absf(at.x) + wide / 2 - (HOLE[0] - 0.15) # how much of the room is left beside the offices
		if outside < wide and y < HOLE[2] and y + ROW > HOLE[1]:
			var way := signf(at.x)
			put.call(STONE, Vector3(middle + way * (wide - outside) / 2, y + ROW / 2, deep), Vector3(outside, ROW, 0.1), Color("2c2b29"))
			put.call(STONE, Vector3(middle + way * (wide - outside) / 2, y, 1.7), Vector3(outside, 0.3, ROOM - 0.3), Color("3a3834"))
			return
	if maybe(0.06 + soot * 0.75) and near > 2: # the room burns, and the flames come out of the window
		var high := some(1.2, 2.4)
		var part := "crown" if y > -0.4 else "low"
		blazes(func(at: Transform3D, size: Vector3, what: float) -> void: box(part, wall * at, size, what), Vector3(middle, y + 0.2, deep * 0.4), Vector3(wide * some(0.5, 0.9), high, minf(0.9, deep * 0.4)), dice)
		if maybe(soot * 1.1):
			blazes(func(at: Transform3D, size: Vector3, what: float) -> void: box(part, wall * at, size, what), Vector3(middle + some(-0.2, 0.2), y + ROW * 0.45, -0.3), Vector3(some(1.0, 1.5), some(1.6, 3.4), 0.4), dice)
	var kind := STONE # what the walls are made of
	var lamp := -1
	var dark := Color("34322e").lerp(Color("0d0b0a"), soot)
	if maybe(0.26 - soot * 0.2) and not torn:
		var which := dice.randi() % 5
		kind = [COLD_ROOM, WARM_ROOM, WARM_ROOM, SHAKY_ROOM, COLD_ROOM][which]
		lamp = [COLD, WARM, WARM, SHAKY, COLD][which]
		dark = Color(["7d8890", "8d7a5c", "7c8a78"][dice.randi() % 3])
	put.call(STONE, Vector3(middle, y, room_deep / 2 + 0.05), Vector3(wide + 0.02, 0.3, room_deep - 0.1), Color("45423c").lerp(Color("0d0b0a"), soot * 0.7)) # the floor of this room, and the ceiling of the room below
	put.call(kind, Vector3(middle, y + ROW / 2, deep), Vector3(wide + 0.02, ROW - 0.3 if not torn else some(0.6, 3.2), 0.1), dark)
	if maybe(0.55) or lamp >= 0:
		put.call(kind, Vector3(a.x, y + ROW / 2, deep / 2 + 0.35), Vector3(0.1, ROW - 0.3, deep - 0.7), dark * 0.8)
	if lamp >= 0:
		put.call(kind, Vector3(a.y, y + ROW / 2, deep / 2 + 0.35), Vector3(0.09, ROW - 0.3, deep - 0.7), dark * 0.8)
		var hangs := some(-0.5, 0.5) * float(maybe(0.4))
		put.call(lamp, Vector3(middle + some(-0.3, 0.3), y + ROW - 0.45 - absf(hangs) * 0.7, deep * some(0.35, 0.7)), Vector3(1.3, 0.07, 0.2), Color.WHITE, Vector3(0, some(-0.2, 0.2), hangs))
	var shape := Color("191a1c") if lamp >= 0 else Color("1f1d1b")
	for k in dice.randi_range(1, 3) if deep > 1.8 else 0: # a desk with a screen, a cupboard, shelves, or a chair on the back wall
		var at := Vector3(some(a.x + 0.5, maxf(a.y - 0.5, a.x + 0.6)), y + 0.15, some(1.2, maxf(deep - 0.5, 1.21)))
		match dice.randi() % 4:
			0:
				put.call(WOOD, at + Vector3.UP * 0.72, Vector3(1.3, 0.07, 0.7), shape * 1.6, Vector3(0, some(-0.4, 0.4), some(-0.15, 0.15)))
				put.call(STONE, at + Vector3.UP * 0.36, Vector3(0.4, 0.7, 0.6), shape)
				put.call(COLD if lamp >= 0 and maybe(0.3) else STONE, at + Vector3(0.1, 1.02, 0), Vector3(0.55, 0.38, 0.06), shape)
			1:
				put.call(STONE, at + Vector3.UP * 0.95, Vector3(0.8, 1.9, 0.5), shape * 1.3, Vector3(some(-0.25, 0.25) * float(maybe(0.4)), some(-0.2, 0.2), 0))
			2:
				for i in 3:
					put.call(WOOD, Vector3(at.x, at.y + 0.5 + i * 0.55, deep - 0.3), Vector3(1.4, 0.06, 0.4), shape * 1.5, Vector3(0, 0, some(-0.1, 0.1)))
					put.call(STONE, Vector3(at.x + some(-0.4, 0.4), at.y + 0.72 + i * 0.55, deep - 0.3), Vector3(some(0.2, 0.7), 0.36, 0.26), shape * 1.2)
			3:
				put.call(STONE, at + Vector3.UP * 0.45, Vector3(0.5, 0.09, 0.5), shape, Vector3(some(-0.3, 1.2), some(0, 6), 0))
				put.call(STONE, at + Vector3(0, 0.8, 0.22), Vector3(0.46, 0.6, 0.07), shape, Vector3(some(-0.3, 0.6), some(0, 6), 0))
	if harm > 0.5 and maybe(0.7): # the ceiling hangs down into the room
		put.call(STONE, Vector3(middle + some(-0.4, 0.4), y + ROW - some(0.5, 0.9), some(0.6, 1.8)), Vector3(some(0.7, 1.5), 0.05, some(0.7, 1.4)), dark * 1.5, Vector3(some(0.2, 0.9), 0, some(-0.5, 0.5)))

# A storey torn open: the wall is blocks, and the blocks end where the opening or the sky begins. Bars stick out of every edge.
func breaks(put: Callable, wall: Transform3D, a: Vector2, glass: Vector2, y: float, torn: bool, near: float, tone: Callable) -> void:
	var across := maxi(roundi((a.y - a.x) / 0.44), 1)
	var wide := (a.y - a.x) / across
	var high := ROW / 8
	var paints := [tone.call("615f59"), tone.call("6b685f"), tone.call("4a5057")] # pillar, edge of the floor, cladding: each whole piece has one colour, or the wall looks tiled
	for i in across:
		var x := a.x + (i + 0.5) * wide
		var stands_on := Vector3(-1, 0, 0) # the last piece still in place in this column: which kind, how high the piece reaches, and how tall the piece is
		var ends := y + 1.5 + 1.1 * sin(x * 1.7 + y) + some(-0.6, 0.7) if torn else INF # so high the wall still stands here
		if torn and (i == 0 or maybe(0.12)):
			ends = y + some(2.2, 4.4) # a pillar stands longest
		for k in 10 if torn else 8:
			var at := Vector3(x, y + (k + 0.5) * high, 0.06)
			var left := minf(off(wall * at) if near < 1 else 9.0, (ends - at.y))
			if left < 0:
				if left > -0.5 and maybe(0.45): # a bar, bent outwards
					put.call(STEEL, at + Vector3(some(-0.2, 0.2), 0, -0.2), Vector3(0.045, some(0.5, 1.7), 0.045), tone.call("6a4028"), Vector3(some(-1.3, 0.4), some(-0.5, 0.5), some(-0.8, 0.8)))
				continue
			var in_window := at.x > glass.x and at.x < glass.y and at.y > y + EDGE.y * ROW and at.y < y + (1 - EDGE.y) * ROW
			var pillar := i == 0
			var floor_ := k == 0
			if in_window and left > 0.4:
				if k == 2 or maybe(0.12):
					put.call(GLASS, at + Vector3(some(-0.1, 0.1), some(-0.1, 0), 0), Vector3(some(0.12, 0.3), some(0.2, 0.5), 0.02), Color("3d5563"), Vector3(0, 0, some(-0.6, 0.6)))
				continue
			var loose := clampf(1 - left / 0.9, 0, 1)
			if loose == 0: # still in place, and one piece with whatever is in place right below
				var which := 0 if pillar else 1 if floor_ else 2
				var tall := high
				if stands_on.x == which and is_equal_approx(stands_on.y, at.y - high / 2) and (at.y < -0.4) == (at.y - high < -0.4): # never from under the bridge up: both parts fall alone
					tall += stands_on.z
					piles[int(at.y < -0.4)][STONE].pop_back()
				stands_on = Vector3(which, at.y + high / 2, tall)
				put.call(STONE, Vector3(at.x, at.y + high / 2 - tall / 2, [-0.22, -0.26, -0.06][which] + 0.25), Vector3(wide + 0.004, tall + 0.004, 0.5), paints[which])
				continue
			put.call(STONE, at + Vector3(some(-0.12, 0.12) * loose, some(-0.1, 0.1) * loose, some(-0.22, 0.12) * loose), Vector3(wide * some(0.95, 1.04 + 0.35 * loose), high * some(0.98, 1.05 + 0.3 * loose), (0.62 if pillar or floor_ else 0.3) + some(0, 0.35) * loose),
					tone.call(["6b685f", "57544d", "615f59", "474d54"][(k + i * 3) % 4] if not in_window else "57544d"), Vector3(some(-0.35, 0.35), some(-0.4, 0.4), some(-0.35, 0.35)) * loose)
			if loose > 0.4 and maybe(0.3): # brick shows in the break
				put.call(STONE, at + Vector3(0, 0, 0.3), Vector3(wide * 0.9, high * 0.5, 0.3), tone.call("5e3a2c"), Vector3(some(-0.3, 0.3), some(-0.3, 0.3), 0))
	if torn: # what is left of the floor over this storey hangs down
		for k in dice.randi_range(1, 3):
			var at := Vector3(some(a.x, a.y), y + some(1.6, 3.4), some(0.2, 2.6))
			put.call(STONE, at, Vector3(some(0.6, 1.9), 0.24, some(0.6, 1.8)), tone.call("6b685f"), Vector3(some(-0.9, 0.5), some(-0.4, 0.4), some(-0.7, 0.7)))
			put.call(STEEL, at + Vector3.UP * 0.5, Vector3(0.05, some(1.0, 2.4), 0.05), tone.call("6a4028"), Vector3(some(-0.4, 0.4), 0, some(-0.4, 0.4)))

# --- What runs over the whole front ---

# How far out the front is there, or nothing where a window is.
func skin(x: float, y: float) -> float:
	var u := fposmod(x - from - ahead(), BAY)
	var v := fposmod(y - row, ROW)
	if v < 0.21 or v > ROW - 0.21:
		return -0.28
	if u < 0.28 or u > BAY - 0.28:
		return -0.23
	return INF if u > EDGE.x * BAY - 0.05 and u < (1 - EDGE.x) * BAY + 0.05 and v > EDGE.y * ROW - 0.05 and v < (1 - EDGE.y) * ROW + 0.05 else -0.065

# From the front's corner to the first pillar.
func ahead() -> float:
	var across: Vector3 = look.bridge.across
	return (1 - fposmod((look.home.dot(across) + from) / BAY + look.tower.look.r * 91.7, 1.0)) * BAY

# Cracks run out from the opening, over pillars and slabs, in jags.
func cracks() -> void:
	dice.seed = hash([look.arena.tower_seed, "cracks"])
	for k in 15:
		var side := k % 3
		var at := Vector2(some(-4.4, 4.4), HOLE[2] + 0.2) if side == 0 else Vector2((HOLE[0] + 0.2) * (1 if side == 1 else -1), some(0, 4.6))
		var way := (at - Vector2(0, 1.5)).angle() + some(-0.4, 0.4)
		var thick := some(0.07, 0.13)
		for i in dice.randi_range(9, 26):
			var long := some(0.3, 0.8)
			var turn := way + some(-0.75, 0.75)
			var next := at + Vector2.from_angle(turn) * long
			var middle := (at + next) / 2
			var deep := skin(middle.x, middle.y)
			if middle.x > from + 0.3 and middle.x < to - 0.3 and deep < INF and off(Vector3(middle.x, middle.y, 0)) > 0:
				add(STONE, Transform3D(Basis(Vector3.BACK, turn), Vector3(middle.x, middle.y, deep)), Vector3(long * 1.1, thick, 0.03), Color("0a0909"))
				if maybe(0.3):
					add(STONE, Transform3D(Basis.from_euler(Vector3(some(-0.4, 0.4), some(0, 6), some(-0.4, 0.4))), Vector3(middle.x, middle.y, deep + 0.02)), Vector3.ONE * some(0.12, 0.3), Color("6a675f") * some(0.6, 1.0))
			at = next
			thick *= 0.95

# Cables, drainpipes, ropes of steel. The tower leans, so whatever hangs hangs away from the front.
func hangs() -> void:
	dice.seed = hash([look.arena.tower_seed, "hangs"])
	for k in 34:
		var x := some(from + 1, to - 1)
		var y := some(-1, top() + 4) if absf(x) > 6 else some(6, top() + 4)
		var long := some(1.0, 5.5)
		if absf(x) <= 6:
			long = minf(long, y - 5) # over the opening nothing hangs in the way
		var way := Basis.from_euler(Vector3(0.19, 0, some(-0.05, 0.05)))
		var at := Vector3(x, y, -0.3)
		add(STEEL, Transform3D(way, at + way * Vector3.DOWN * long / 2), Vector3(0.05, long, 0.05), Color("15181a"))
		if maybe(0.5): # and something at the end
			add(STONE if k % 2 else STEEL, Transform3D(way * Basis(Vector3.UP, some(0, 6)), at + way * Vector3.DOWN * (long + 0.2)), Vector3(some(0.3, 0.8), some(0.2, 0.7), some(0.1, 0.4)), Color(["57544d", "4d5560", "8b8a80"][k % 3]))
	for x: float in [from + 1.3, to - 3.9, 7.4 + ahead() * 0.2]:
		var y := LOW + 2
		while y < top() - 2:
			var long := some(2.5, 5.0)
			if maybe(0.86):
				add(STEEL, Transform3D(Basis.from_euler(Vector3(0, 0, some(-0.02, 0.02) + 0.3 * float(maybe(0.15)))), Vector3(x, y + long / 2, -0.38)), Vector3(0.17, long, 0.17), Color("4a4f50") * some(0.8, 1.1))
				add(STEEL, Transform3D(Basis(), Vector3(x, y + long, -0.34)), Vector3(0.27, 0.1, 0.27), Color("5a3a28"))
			y += long

func lamps() -> void:
	fire = OmniLight3D.new()
	fire.position = Vector3(3.0, top() + 1.5, -3.0)
	fire.light_color = Color("ff7a28")
	fire.omni_range = 20
	fire.light_energy = 7.0
	shines = OmniLight3D.new() # what falls out of the opening onto the wall around the opening
	shines.position = Vector3(0, 6.2, -3.2)
	shines.light_color = Color("ffb070")
	shines.omni_range = 14
	shines.light_energy = 2.6
	for l: OmniLight3D in [fire, shines]:
		l.add_to_group("bare")
		upper.add_child(l)

# --- The breaks, for the city's shader ---

# at: in the upright tower, as everywhere here. part: which part of the tower the box moves with (`FULL` in bridge_look.gd). what: BARE and so on, or 0 for a wall with windows.
func box(part: String, at: Transform3D, size: Vector3, what := 0.0) -> void:
	far.append([Transform3D(Basis(look.bridge.across, Vector3.UP, look.bridge.out), look.home) * at, size, part, what])

func between(part: String, x: Vector2, y: Vector2, z: Vector2, what := 0.0) -> void:
	box(part, Transform3D(Basis(), Vector3(x.x + x.y, y.x + y.y, z.x + z.y) / 2), Vector3(x.y - x.x, y.y - y.x, z.y - z.x), what)

# What is left over BREAK once the top has come off.
func crown(i: int) -> void:
	dice.seed = hash([look.arena.tower_seed, "crown", i])
	ruin(func(at: Transform3D, size: Vector3, what: float) -> void: box("crown", at, size, what), Vector2(from, 0), Vector2(look.WIDE, look.DEEP), top(), 1, heights, dice, true, [i])
	for k in 2: # and what hangs from the top while the top falls
		box("top", Transform3D(Basis.from_euler(Vector3(some(-0.5, 0.5), some(0, 6), some(-0.5, 0.5))), Vector3(some(from + 2, to - 2), top() - some(0, 2), some(2, look.DEEP - 2))), Vector3(some(1, 4), some(2, 6), some(0.5, 3)), BARE)

# Under the bridge: the lower end of the part that leans.
func under() -> void:
	dice.seed = hash([look.arena.tower_seed, "under"])
	var deep := []
	for i in CELLS:
		deep.append([])
		for j in CELLS:
			deep[i].append(dice.randi_range(0, 3))
	ruin(func(at: Transform3D, size: Vector3, what: float) -> void: box("low", at, size, what), Vector2(from, 0), Vector2(look.WIDE, look.DEEP), -look.CUT, -1, deep, dice)
	for k in 40: # where the storey of the bridge tears off in the end: hidden in the walls until then
		var x := some(5.5, 16) * (1 if maybe(0.5) else -1)
		if x > from + 3.5 and x < to - 4:
			var high := some(0.4, 3.8)
			between("low", Vector2(x, x + some(0.4, 1.6)), Vector2(-0.6, high), Vector2(0, some(0.4, 1.4)) + Vector2.ONE * some(ROOM + 0.4, 24), BARE)

# A fire of tongues, wide at the foot, each with a beat of the tongue's own. at: the middle of the foot.
static func blazes(emit: Callable, at: Vector3, size: Vector3, rng: RandomNumberGenerator) -> void:
	for k in 7:
		var u := (k + 0.5) / 7 - 0.5
		var high := size.y * (1.05 - 1.5 * absf(u)) * rng.randf_range(0.45, 1.0)
		emit.call(Transform3D(Basis(), at + Vector3(u * size.x, high / 2, rng.randf_range(-0.3, 0.3) * size.z)), Vector3(size.x * rng.randf_range(0.16, 0.3), high, size.z * rng.randf_range(0.35, 0.8)), FIRE)

# The storeys of a break: solid at first, then slabs, pillars and bits of wall, a lift shaft that stands alone, bent steel, fires, smoke. up: 1 or -1, which way the break looks.
# emit(where, size, what) gets each box. In front: the front is made of blocks (`bay`), so nothing of the city's stands there.
static func ruin(emit: Callable, corner: Vector2, wide: Vector2, y: float, up: int, left: Array, rng: RandomNumberGenerator, front := false, rows := range(CELLS)) -> void:
	var piece := wide / CELLS
	var some := func(low: float, high: float) -> float: return rng.randf_range(low, high)
	var slab := func(at: Vector3, size: Vector3, turn: Vector3, what: float) -> void: emit.call(Transform3D(Basis.from_euler(turn), at), size, what)
	for i: int in rows:
		for j in CELLS:
			var n: int = left[i][j]
			var x := Vector2(corner.x + i * piece.x, corner.x + (i + 1) * piece.x)
			var z := Vector2(corner.y + j * piece.y, corner.y + (j + 1) * piece.y)
			if front and j == 0:
				z.x += ROOM
				x += Vector2(ROOM * float(i == 0), -ROOM * float(i == CELLS - 1)) / 2
			var middle := Vector3((x.x + x.y) / 2, 0, (z.x + z.y) / 2)
			var size := Vector3(x.y - x.x, 0, z.y - z.x)
			var solid := maxi(n - 3 if up > 0 else n - 2, 0)
			if solid:
				slab.call(middle + Vector3.UP * (y + up * solid * ROW / 2), size + Vector3.UP * solid * ROW, Vector3.ZERO, 0.0)
			for s in range(solid, n + 1):
				var floor_ := y + up * s * ROW
				var last := s == n
				var cut := Vector3(some.call(0.55, 1.12), 1, some.call(0.55, 1.12)) if s >= n - 1 else Vector3.ONE
				var slope := Vector3(some.call(-0.16, 0.16), 0, some.call(-0.16, 0.16)) if last else Vector3.ZERO
				slab.call(middle + Vector3(some.call(-0.6, 0.6) * float(last), floor_, some.call(-0.6, 0.6) * float(last)), (size + Vector3.UP * 0.45) * cut, slope, BARE)
				if last and rng.randf() < 0.55: # a piece of the slab hangs down over the edge
					var side: float = [-1, 1][rng.randi() % 2]
					slab.call(middle + Vector3(side * size.x * 0.6, floor_ - some.call(0.6, 1.6), some.call(-1, 1)), Vector3(some.call(1.5, 3), 0.35, some.call(1.5, 3.5)), Vector3(some.call(-0.3, 0.3), 0, -side * some.call(0.6, 1.4)), BARE)
				if last:
					if up > 0 and rng.randf() < 0.24: # and flames over everything
						blazes(emit, middle + Vector3.UP * floor_, Vector3(4.2, some.call(4.0, 7.5), 3.0), rng)
					if rng.randf() < 0.6: # a pillar with nothing on top
						var high: float = some.call(1.2, 6.5)
						slab.call(Vector3(x.x + 0.5, floor_ + up * high / 2, z.x + 0.5), Vector3(0.8, high, 0.8), Vector3(some.call(-0.12, 0.12), 0, some.call(-0.12, 0.12)), BARE)
					for k in rng.randi_range(0, 3): # bent steel
						var long: float = some.call(2.0, 6.0)
						slab.call(middle + Vector3(some.call(-2, 2), floor_ + up * long * 0.35, some.call(-2, 2)), Vector3(0.16, long, 0.16), Vector3(some.call(-0.8, 0.8), 0, some.call(-0.8, 0.8)), BARE)
					break
				for at: Vector2 in [x, z]: # pillars
					slab.call(Vector3(at.x + 0.45 if at == x else middle.x, floor_ + up * ROW / 2, middle.z if at == x else at.x + 0.45), Vector3(0.75, ROW, 0.75), Vector3.ZERO, BARE)
				# The outer wall, as far as the wall still stands. Between the pieces inside there is a wall only now and then
				for w: Array in [[i == 0, Vector3(x.x + 0.15, 0, middle.z), Vector3(0.3, 0, size.z)], [i == CELLS - 1, Vector3(x.y - 0.15, 0, middle.z), Vector3(0.3, 0, size.z)], [j == 0 and not front, Vector3(middle.x, 0, z.x + 0.15), Vector3(size.x, 0, 0.3)], [j == CELLS - 1, Vector3(middle.x, 0, z.y - 0.15), Vector3(size.x, 0, 0.3)]]:
					if w[0]:
						if up > 0 and s >= n - 3 and rng.randf() < 0.4: # flames out of the windows
							var out: Vector3 = (w[1] - Vector3(corner.x + wide.x / 2, 0, corner.y + wide.y / 2)) * Vector3(signf(1 - w[2].x), 0, signf(1 - w[2].z)).max(Vector3.ZERO)
							blazes(emit, w[1] + out.normalized() * 0.5 + Vector3.UP * (floor_ + 1.4), Vector3(1.8, some.call(2.2, 4.5), 1.8), rng)
						for half: float in [-0.25, 0.25]:
							var high: float = ROW if s < n - 1 and rng.randf() < 0.85 else some.call(0.3, 1.0) * ROW
							slab.call(w[1] + Vector3(w[2].x * half if w[2].x > 0.4 else 0.0, floor_ + up * high / 2, w[2].z * half if w[2].z > 0.4 else 0.0), Vector3(w[2].x / (2 if w[2].x > 0.4 else 1), high, w[2].z / (2 if w[2].z > 0.4 else 1)), Vector3.ZERO, 0.0)
				if rng.randf() < 0.4:
					slab.call(middle + Vector3.UP * (floor_ + up * ROW * 0.4), Vector3(0.25, ROW * 0.8, size.z * some.call(0.4, 1.0)) if rng.randf() < 0.5 else Vector3(size.x * some.call(0.4, 1.0), ROW * 0.8, 0.25), Vector3.ZERO, BARE)
				if up > 0 and rng.randf() < (0.32 if s >= n - 2 else 0.1): # a storey burns
					var high: float = some.call(1.2, 3.0)
					blazes(emit, middle + Vector3(some.call(-1, 1), floor_ + 0.2, some.call(-1, 1) - (1.0 if front and j == 0 else 0.0)), Vector3(some.call(2.5, 4.5), high * 1.5, some.call(1.5, 3.0)), rng)
	if up < 0 or CELLS - 1 not in rows:
		return
	for k in 2: # lift shafts: four walls that stand alone, broken at the top
		var at := Vector3(corner.x + wide.x * [0.36, 0.62][k], y, corner.y + wide.y * [0.5, 0.58][k])
		var high: float = [some.call(17, 24), some.call(9, 15)][k]
		for side in 4:
			var off_ := Vector3.RIGHT.rotated(Vector3.UP, side * PI / 2) * 2.2
			for part in 2:
				var tall: float = high * (some.call(0.65, 1.0) if part else 1.0)
				slab.call(at + off_ + off_.cross(Vector3.UP) * (part - 0.5) + Vector3.UP * tall / 2, (off_.cross(Vector3.UP).abs() + off_.abs() * 0.18 + Vector3.UP * tall) * Vector3(1, 1, 1), Vector3.ZERO, BARE)
	for k in 90: # small, or the smoke is a crate that glows from below
		var plume := Vector2([0.12, 0.45, 0.8][k % 3], [0.7, 0.35, 0.85][k % 3])
		slab.call(Vector3(corner.x + wide.x * (plume.x + some.call(-0.08, 0.08)), y + some.call(6, 16), corner.y + wide.y * (plume.y + some.call(-0.08, 0.08))), Vector3(some.call(0.9, 1.9), some.call(0.7, 1.3), some.call(0.9, 1.9)), Vector3.ZERO, SMOKE)
	for k in 9:
		slab.call(Vector3(corner.x + wide.x * [-0.03, 1.03][k % 2], y + some.call(2, 9), corner.y + wide.y * some.call(0.3, 1.0)), Vector3(some.call(0.4, 1.4), some.call(0.3, 0.8), some.call(0.4, 1.4)), Vector3.ZERO, DROPS) # never before the front: the crown leans out over the player's floor

# What stays of the tower for the rest of the run, over the painted stump: [where, size, what] of each box. y: where the stump ends.
static func stump(of: Node3D, which: Dictionary, y: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([of.laid, "stump"])
	var b: Array = of.list[which.first]
	var left := []
	for i in CELLS:
		left.append([])
		for j in CELLS:
			left[i].append(clampi(roundi(1.8 + 1.5 * sin(i * 1.3 + 1) + 1.1 * cos(j * 1.1) + rng.randf_range(-1, 1)), 0, 5))
	var all := []
	ruin(func(at: Transform3D, size: Vector3, what: float) -> void: all.append([at, size, what]), Vector2(b[1].x - b[0].x / 2, b[1].z - b[0].z / 2), Vector2(b[0].x, b[0].z), y, 1, left, rng)
	return all

# The torn end of the stump, twice: here for the fall, and for the rest of the run in the city, where nobody sees that end before the tower lies in the street.
func ends() -> void:
	stub = stump(look.city, look.tower, look.home.y - look.CUT)
	if look.tower.has("ruin"):
		return
	var rest := MultiMeshInstance3D.new()
	rest.multimesh = canvas(stub.size())
	rest.material_override = look.city.towers.material_override
	rest.hide()
	look.city.add(rest)
	look.tower.ruin = rest
	for begins in range(0, stub.size(), 250):
		todo.append(func() -> void:
			for i in range(begins, mini(begins + 250, stub.size())):
				paint(rest.multimesh, i, stub[i][0], stub[i][1], stub[i][2], look.tower.look))

# One box for the city's shader, with the number of the part that the box belongs to (0: the box stands still).
static func paint(on: MultiMesh, i: int, at: Transform3D, size: Vector3, what: float, look_: Color, part := 0) -> void:
	on.set_instance_transform(i, at.scaled_local(size))
	on.set_instance_custom_data(i, Color(look_.r if what == 0 else fposmod(i * 0.618, 1.0), look_.g + part, look_.b if what == 0 else what, look_.a))

static func canvas(many: int) -> MultiMesh:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.use_custom_data = true
	all.mesh = BoxMesh.new()
	all.instance_count = many
	return all

# The tower as the city draws the tower, in parts that move. x: across, from the middle of the bridge.
func parts() -> void:
	var x := Vector2(from, to)
	var back: float = look.DEEP
	var half: float = look.bridge.HALF + 0.32
	var long: float = look.bridge.LONG + 0.8
	var side := back / CELLS # so back in the sides are built of blocks, too
	var inside := Vector2(from + deep[1], to - deep[2])
	var high: float = look.HIGH + 0.4
	var crown_ := top()
	var low := row + floorf((LOW - row) / ROW) * ROW
	var street: float = look.city.STREET - look.home.y
	between("stump", x, Vector2(street - 1, -look.CUT), Vector2(0, back))
	between("low", x, Vector2(-look.CUT, low), Vector2(0, side))
	between("low", inside, Vector2(low, -0.4), Vector2(ROOM, side))
	var z := side
	for h: Array in look.HOLES + [[0, 0, back, back]]: # with a shaft under each hole in the floor of the bridge
		between("low", x, Vector2(-look.CUT, -0.4), Vector2(z, h[2]))
		if h[2] < back:
			between("low", Vector2(x.x, h[0]), Vector2(-look.CUT, -0.4), Vector2(h[2], h[3]))
			between("low", Vector2(h[1], x.y), Vector2(-look.CUT, -0.4), Vector2(h[2], h[3]))
		z = h[3]
	for ends: Array in [[inside.x, -half, x.x], [half, inside.y, x.y]]:
		between("high", Vector2(ends[0], ends[1]), Vector2(-0.4, high), Vector2(ROOM, side))
		between("high", Vector2(minf(ends[0], ends[2]) if ends[2] < 0 else ends[0], maxf(ends[1], ends[2])), Vector2(-0.4, high), Vector2(side, long))
	between("high", Vector2(x.x, x.x + 0.5), Vector2(-0.4, high), Vector2(long, back))
	between("high", Vector2(x.y - 0.5, x.y), Vector2(-0.4, high), Vector2(long, back))
	between("high", x, Vector2(-0.4, high), Vector2(back - 0.3, back))
	between("high", inside, Vector2(high, crown_), Vector2(ROOM, side))
	between("high", x, Vector2(high, crown_), Vector2(side, back))
	between("front", Vector2(-half, half), Vector2(-0.4, high), Vector2(-COAT, 0.6))
	between("top", x + Vector2(-COAT, COAT), Vector2(crown_, street + look.TALL), Vector2(-COAT, back + COAT))
	between("top", x * 0.6, Vector2(street + look.TALL, street + look.TALL + 9), Vector2(back * 0.2, back * 0.8))
	for c in coats:
		c.append(far.size())
		between("front", Vector2(c[0].position.x, c[0].end.x), Vector2(c[0].position.y, c[0].end.y), Vector2(c[0].position.z, c[0].end.z))
	for b: Array in stub:
		far.append([b[0], b[1], "ruin", b[2]])
	painted = canvas(far.size())
	for begins in range(0, far.size(), 250):
		todo.append(func() -> void:
			for i in range(begins, mini(begins + 250, far.size())):
				paint(painted, i, far[i][0], far[i][1], far[i][3], look.tower.look, look.FULL[far[i][2]]))

# --- The fall ---

# The smooth wall before the front bursts, window by window.
func bursts(t: float) -> void:
	while coats and coats[-1][1] < t:
		var c: Array = coats.pop_back()
		painted.set_instance_transform(c[2], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		if t < c[1] + 0.2:
			var middle: Vector3 = c[0].get_center()
			look.lump(0, look.home + look.bridge.across * middle.x + Vector3.UP * middle.y + look.bridge.out * (middle.z - 1), some(1.2, 3), -look.bridge.out * some(2, 9), t)

func moves(high: Transform3D, low: Transform3D) -> void:
	var turned := Transform3D(Basis(look.bridge.across, Vector3.UP, look.bridge.out), Vector3.ZERO)
	upper.global_transform = high * turned
	lower.global_transform = low * turned
	upper.visible = look.bridge.t > 0.7 # nothing of the front shows before the first window bursts
	lower.visible = upper.visible
	fire.visible = look.bridge.t > look.bridge.SLAMS - 1.1
	shines.visible = look.bridge.t > look.bridge.SLAMS

func _process(delta: float) -> void:
	if not upper.visible or not fire:
		return
	clock += delta
	var beat := 0.75 + 0.2 * sin(clock * 11) * sin(clock * 7.3) + 0.12 * sin(clock * 23)
	fire.light_energy = 7.0 * beat
	var on := float(sin(clock * 19) + sin(clock * 6.1) + sin(clock * 2.7) > -0.6)
	stock[SHAKY].emission_energy_multiplier = 0.1 + 1.8 * on
	stock[SHAKY_ROOM].emission_energy_multiplier = 0.06 + 0.94 * on
