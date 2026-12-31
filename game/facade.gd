extends Node3D
# The wall you fall along once your hand is off the edge (last.gd): stone, ledges, the number of every floor you've been on, and
# windows. The first storeys are dark and nailed shut, and further down there's light, with a room behind the glass and a zombie
# in the room who watches the player go by. The facade stands a little further out than the tower's own wall, so there's room for the rooms, and
# is built two storeys a frame, faster than you fall.

const Arena := preload("res://game/arena.gd")
const FLAT := Vector3(1, 0, 1)
const STOREYS := 18
const DARK := 3 # storeys that have no light, unless the player comes on wings: then the floor right below has lit windows (wings.gd)
const APART := 2.7 # metres between two windows
const SIDES := 4 # so many to the left and to the right of you
const OPEN := Vector2(1.5, 2.3) # how big the windows are
const DEEP := 1.5 # metres the rooms go back
const PAPERS := ["c8803c", "b8623a", "a8703e", "9c7a3a", "b04a34"] # what's on the rooms' walls

var arena: Node3D
var off := Vector3.ZERO # away from the wall
var along := Vector3.ZERO
var origin := Vector3.ZERO # everything about the facade is measured from here
var edge := 0.0 # how far out the edge of the floor is. Far behind `origin` when the player falls from deep in the bridge (bridge.gd)
var plan := [] # of the floor the player fell from: the tower's wall follows this plan until there's another floor underneath (city.gd)
var front := 0.0 # how far out the wall is where the player began
var top := 0.0 # the middle of the first storey
var shut := false # every window is nailed shut: this time there's no way in
var dark := DARK
var sides := SIDES
var windows: Array[Dictionary] = [] # that you can get in by: at, s, y
var storey := 0
var rng := RandomNumberGenerator.new()
var turn := Basis()
var boxes := []
var streaks := Arena.Bleeds.new()

func _init(from: Node3D, at: Vector3, foot: Vector3, out: Vector3, way: Vector3, nailed: bool, times: int, first_lit := DARK, wide := SIDES) -> void:
	arena = from
	off = out
	along = way
	origin = at * FLAT
	shut = nailed
	dark = first_lit
	sides = wide
	turn = Basis(along, Vector3.UP, off)
	rng.seed = hash([arena.tower_seed, arena.wave, times])
	plan = Arena.ground_plan(arena.tower_seed, arena.wave)
	edge = (foot - origin).dot(off)
	front = wall_at(0.0)
	if front < edge - 9.0: # there's nothing under this corner: the nearest part of the wall
		front = edge - DEEP
	front += DEEP
	top = Arena.floor_y(arena.wave) - 4.0 - Arena.FLOOR_H / 2
	streaks.ours = false
	add_child(streaks)

func under() -> int:
	return maxi(arena.wave - 1, 1)

# How far down the last window is.
func lowest() -> float:
	return STOREYS * Arena.FLOOR_H + 5.0

# How far out the tower's own wall is there. s: metres along the wall.
func wall_at(s: float) -> float:
	var best := -INF
	for r: Rect2 in plan:
		var a := (Vector3(r.position.x, 0, r.position.y) - origin).dot(along)
		var b := (Vector3(r.end.x, 0, r.end.y) - origin).dot(along)
		if s > minf(a, b) - 0.3 and s < maxf(a, b) + 0.3:
			best = maxf(best, maxf((Vector3(r.position.x, 0, r.position.y) - origin).dot(off), (Vector3(r.end.x, 0, r.end.y) - origin).dot(off)))
	return best

# And the wall the player sees go by. Where the tower ends early there's a piece of wall all the same. -INF is past the wall's corner.
func stone_at(s: float) -> float:
	var real := wall_at(s) + DEEP
	return real if real > edge - 9.0 and absf(real - front) < 6 else front if absf(s) < 7.5 else -INF

func _process(_delta: float) -> void:
	for i in 2 if sides <= SIDES else 1: # a wide wall is twice the work
		if storey < STOREYS + 2:
			build(storey)
			storey += 1

func box(at: Vector3, size: Vector3, mat: Material) -> void:
	boxes.append([Transform3D(turn, at), size, mat])

# at: seen from the middle of a window: along, up, out.
func put(middle: Vector3, at: Vector3, size: Vector3, mat: Material) -> void:
	box(middle + turn * at, size, mat)

func build(i: int) -> void:
	boxes = []
	var y := top - i * Arena.FLOOR_H
	var n := under()
	if n - i > 0 and not shut: # whose floor that was
		var number := number_sign(str(n - i))
		number.transform = Transform3D(turn, origin + along * APART * 0.5 + off * (stone_at(APART * 0.5) + 0.05) + Vector3.UP * (y + 2.2))
		add_child(number)
	var ledges := roundi(sides * APART / 3) - 1
	for side in ledges * 2 + 1: # a ledge under each
		var by := (side - ledges) * 3.0
		if absf(stone_at(by) - front) < 6:
			box(origin + along * by + off * (stone_at(by) + 0.05) + Vector3.UP * (y - 2.6), Vector3(3.0, 0.34, 0.3), Arena.matte(Color("4a453e")))
	for k in range(-sides, sides + 1):
		var s := k * APART
		var out := stone_at(s)
		if out < edge - 9.0 or absf(out - front) > 6:
			continue
		var stone: Material = [arena.brick, arena.stone, arena.brick][(k + i * 2 + 9) % 3]
		if i == 0: # what the facade stands on up there, or the player would see into the facade from above
			box(origin + along * s + off * (out - DEEP / 2) + Vector3.UP * (y + 3.0), Vector3(APART, 0.3, DEEP + 0.2), Arena.matte(Color("3d3933")))
		if absi(k) == sides or stone_at(s + APART * signf(k)) == -INF: # and round the corner
			box(origin + along * (s + APART / 2 * signf(k)) + off * (out - DEEP / 2) + Vector3.UP * y, Vector3(0.06, Arena.FLOOR_H, DEEP), stone)
		var middle := origin + along * (s + (i % 2) * 0.4) + off * out + Vector3.UP * y
		var x := -(i % 2) * 0.4 # the middle of the stone, seen from the window
		var lit := i >= dark and i < STOREYS and not shut and (absi(k) < 2 or rng.randf() < 0.7)
		var room := lit and absi(k) < sides
		if room: # stone all round the room
			var left := APART / 2 - OPEN.x / 2 + x
			var right := APART / 2 - OPEN.x / 2 - x
			put(middle, Vector3(-OPEN.x / 2 - left / 2, 0, -0.03), Vector3(left, Arena.FLOOR_H, 0.06), stone)
			put(middle, Vector3(OPEN.x / 2 + right / 2, 0, -0.03), Vector3(right, Arena.FLOOR_H, 0.06), stone)
			var over := (Arena.FLOOR_H - OPEN.y) / 2
			for up: float in [-1.0, 1.0]:
				put(middle, Vector3(0, up * (OPEN.y + over) / 2, -0.03), Vector3(OPEN.x, over, 0.06), stone)
			furnish(middle)
		else:
			put(middle, Vector3(x, 0, -0.03), Vector3(APART, Arena.FLOOR_H, 0.06), stone)
			put(middle, Vector3(0, 0, 0.02), Vector3(OPEN.x, OPEN.y, 0.06), Arena.glow(Color("d89a4c"), 0.5) if lit else Arena.matte(Color("0b0d10")))
		for side: float in [-1.0, 1.0]:
			put(middle, Vector3(side * 0.82, 0, 0.1), Vector3(0.16, 2.6, 0.24), Arena.matte(Color("3a3632")))
		put(middle, Vector3(0, 1.24, 0.1), Vector3(1.8, 0.18, 0.26), Arena.matte(Color("46413b")))
		put(middle, Vector3(0, -1.26, 0.16), Vector3(1.9, 0.18, 0.42), Arena.matte(Color("4e4841")))
		if room:
			windows.append({at = middle, s = s + (i % 2) * 0.4, y = middle.y})
			put(middle, Vector3(0, 0.62, 0.05), Vector3(OPEN.x, 0.07, 0.05), Arena.matte(Color("2c2622")))
		elif not lit and (shut or rng.randf() < 0.5): # nailed shut
			for b in 3:
				put(middle, Vector3(rng.randf_range(-0.1, 0.1), -0.8 + b * 0.75, 0.09), Vector3(1.7, 0.24, 0.06), arena.planks)
	Arena.batch(self, boxes)
	boxes = []
	var dice := Arena.seeded(hash([arena.tower_seed, n - i])) # the blood of that floor
	for k in arena.bleeds.many(n - i):
		var s := dice.randf_range(-SIDES, SIDES) * APART
		if absf(stone_at(s) - front) < 6:
			streaks.runs(origin + along * s + off * (stone_at(s) + 0.05) + Vector3.UP * (y + Arena.FLOOR_H / 2), off, dice.randf_range(2.2, 6.0), dice.randf_range(0.5, 1.8), arena.bleeds.clock - 60.0)

# A room, and the zombies at home there. The room glows without a lamp: a lamp for each room would be far too many.
func furnish(m: Vector3) -> void:
	var paper := Color(PAPERS[rng.randi() % PAPERS.size()])
	var what := rng.randi() % 7
	if what == 3:
		paper = Color("35507c") # there's only a television on
	elif what == 5:
		paper = Color("a02414")
	var deep := DEEP - 0.06
	var wide := APART - 0.1
	var bottom := -OPEN.y / 2 - 0.12
	put(m, Vector3(0, 0, -deep), Vector3(wide, 3.0, 0.05), Arena.glow(paper, 0.52))
	put(m, Vector3(0, -0.55, -deep + 0.03), Vector3(wide, 0.05, 0.03), Arena.glow(paper.darkened(0.5), 0.3)) # a rail along the wall
	for side: float in [-1.0, 1.0]:
		put(m, Vector3(side * wide / 2, 0, -deep / 2 - 0.04), Vector3(0.05, 3.0, deep - 0.06), Arena.glow(paper.darkened(0.25), 0.3))
	put(m, Vector3(0, bottom, -deep / 2 - 0.04), Vector3(wide, 0.06, deep - 0.06), Arena.glow(Color("4a2c18"), 0.35))
	put(m, Vector3(0, 1.32, -deep / 2 - 0.04), Vector3(wide, 0.06, deep - 0.06), Arena.glow(paper.lightened(0.15), 0.7))
	var wood := Arena.glow(Color("3a2212"), 0.25)
	var dark := Arena.matte(Color("1c130e"))
	if what != 3: # a bulb
		put(m, Vector3(0.1, 1.12, -0.8), Vector3(0.02, 0.36, 0.02), dark)
		put(m, Vector3(0.1, 0.92, -0.8), Vector3(0.12, 0.14, 0.12), Arena.glow(Color("fff0c0"), 4.0))
	match what:
		0, 1, 5: # with both hands on the glass, right before you
			var x := rng.randf_range(-0.3, 0.3)
			person(m, Vector3(x, bottom, -0.24), 1.0)
			if what == 5: # blood all over the pane
				for k in 7:
					put(m, Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.9, 0.5), -0.02), Vector3(rng.randf_range(0.05, 0.2), rng.randf_range(0.1, 0.7), 0.01), Arena.glow(Color("7a0a06"), 0.35))
		2: # dinner, and all the zombies look up
			put(m, Vector3(0, -0.48, -0.85), Vector3(1.5, 0.06, 0.6), wood)
			for side: float in [-1.0, 1.0]:
				put(m, Vector3(side * 0.6, -0.85, -0.85), Vector3(0.07, 0.7, 0.07), wood)
			for x: float in [-0.52, 0.0, 0.52]:
				person(m, Vector3(x, bottom + 0.18 - 0.4, -1.18), 0.0)
		3: # and the back of an armchair, with a zombie in the chair who has turned round
			put(m, Vector3(-0.45, -0.3, -1.3), Vector3(0.7, 0.46, 0.05), Arena.glow(Color("a8d0ff"), 2.2))
			put(m, Vector3(0.35, -0.75, -0.55), Vector3(0.7, 0.8, 0.5), dark)
			person(m, Vector3(0.35, bottom - 0.35, -0.5), 0.0)
		4: # a zombie is eating another zombie
			put(m, Vector3(-0.1, bottom + 0.16, -0.7), Vector3(1.25, 0.24, 0.34), Arena.glow(Color("6a4a3a"), 0.3))
			put(m, Vector3(-0.1, bottom + 0.05, -0.45), Vector3(1.0, 0.03, 0.5), Arena.glow(Color("8a0c06"), 0.4))
			person(m, Vector3(0.1, bottom - 0.32, -0.95), 0.45)
		6: # nobody. A chair lies there, and a door stands open
			put(m, Vector3(-0.55, -0.35, -deep + 0.05), Vector3(0.7, 1.7, 0.04), dark)
			put(m, Vector3(0.4, bottom + 0.25, -0.7), Vector3(0.44, 0.42, 0.06), wood)
			put(m, Vector3(0.4, bottom + 0.08, -0.45), Vector3(0.42, 0.06, 0.44), wood)

# feet: where the zombie stands. hands: 1 on the glass, 0 down.
func person(m: Vector3, feet: Vector3, hands: float) -> void:
	var cloth := Arena.glow(Color(["34302a", "2a3038", "3c2420", "2c3426"][rng.randi() % 4]), 0.22)
	var skin := Arena.glow(Color(["9a9a72", "8a8468", "a08a70"][rng.randi() % 3]), 0.32)
	put(m, feet + Vector3(0, 0.95, 0), Vector3(0.44, 1.05, 0.24), cloth)
	put(m, feet + Vector3(0, 1.62, 0.04), Vector3(0.25, 0.28, 0.24), skin)
	put(m, feet + Vector3(0, 1.79, 0.0), Vector3(0.27, 0.09, 0.27), Arena.matte(Color("1a120c")))
	put(m, feet + Vector3(0, 1.52, 0.165), Vector3(0.13, 0.05, 0.02), Arena.matte(Color("120806"))) # the zombie's mouth is open
	for side: float in [-1.0, 1.0]:
		put(m, feet + Vector3(side * 0.06, 1.66, 0.165), Vector3(0.05, 0.035, 0.02), Arena.glow(Color("ffe9a0"), 4.0))
		var hand := Vector3(side * 0.34, lerpf(0.7, 1.62 + 0.1 * side, hands), lerpf(0.05, 0.2, hands))
		put(m, feet + Vector3(side * 0.29, lerpf(1.05, 1.42, hands), lerpf(0.0, 0.1, hands)), Vector3(0.12, 0.6, 0.13), cloth)
		put(m, feet + hand, Vector3(0.15, 0.17, 0.05), skin)

# The next one under you that you could still get to: from there, and that far along.
func next_window(s: float, y: float) -> Dictionary:
	var best := {}
	var least := INF
	for w: Dictionary in windows:
		var far: float = y - w.y
		if far > -0.4 and absf(w.s - s) < 2.6 and far + absf(w.s - s) < least:
			least = far + absf(w.s - s)
			best = w
	return best

# A trapdoor in a deck, flung open, with light coming up out of the hole. Through the trapdoor the player crawled onto a floor that has no walls.
static func hatch(arena_of: Node3D, at: Vector3, into: Vector3) -> void:
	var on := Node3D.new()
	arena_of.level.add_child(on)
	on.global_position = at
	on.rotation.y = atan2(into.x, into.z)
	var steel := Arena.matte(Color("4a4f52"))
	var rust := Arena.matte(Color("6a3c22"))
	var inside := Arena.matte(Color("241a14"))
	const HIGH := 0.36 # the hatch stands up out of the deck, as hatches do on ships, so there's really something to look down into
	var all := []
	for side: float in [-1.0, 1.0]:
		all.append([Transform3D(Basis(), Vector3(side * 0.57, HIGH / 2, 0)), Vector3(0.08, HIGH, 1.22), steel])
		all.append([Transform3D(Basis(), Vector3(0, HIGH / 2, side * 0.57)), Vector3(1.22, HIGH, 0.08), rust if side > 0 else steel])
		all.append([Transform3D(Basis(), Vector3(side * 0.52, HIGH / 2 - 0.01, 0)), Vector3(0.03, HIGH, 1.04), inside])
		all.append([Transform3D(Basis(), Vector3(0, HIGH / 2 - 0.01, side * 0.52)), Vector3(1.04, HIGH, 0.03), inside])
		all.append([Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(side * 0.2, 0.3, 0.42)), Vector3(0.05, 0.66, 0.05), rust]) # a ladder, that you came up by
	for k in 3:
		all.append([Transform3D(Basis(), Vector3(0, 0.1 + k * 0.2, 0.42)), Vector3(0.4, 0.04, 0.05), rust])
	all.append([Transform3D(Basis(), Vector3(0, 0.012, 0)), Vector3(1.0, 0.015, 1.0), Arena.glow(Color("a8541a"), 1.0)])
	var lid := Transform3D(Basis(Vector3.RIGHT, 1.95), Vector3(0, HIGH + 0.02, 0.6)) # the lid lies back, torn half off
	for k in 3:
		all.append([lid * Transform3D(Basis(), Vector3((k - 1) * 0.4, 0.02, 0.56)), Vector3(0.38, 0.05, 1.1), [steel, rust, steel][k]])
	all.append([lid * Transform3D(Basis(), Vector3(0, 0.07, 0.7)), Vector3(0.9, 0.05, 0.08), steel])
	Arena.batch(on, all)
	var body := StaticBody3D.new()
	body.collision_layer = Arena.WORLD
	var shape := Arena.box_shape(Vector3(1.22, HIGH, 1.22))
	shape.position.y = HIGH / 2
	body.add_child(shape)
	on.add_child(body)
	arena_of.in_the_way(at)
	var light := Arena.lamp_of(Color("ff9438"), 6.0, 3.2)
	light.light_specular = 0.1
	light.position = Vector3(0, 0.6, 0)
	on.add_child(light)

# Which floor the storey was, on the wall. All numbers are drawn once while loading (warmup.gd).
static func number_sign(what: String) -> Label3D:
	var number := Label3D.new()
	number.text = what
	number.font = Arena.Hud.Letters.heavy
	number.font_size = 84
	number.pixel_size = 0.018
	number.outline_size = 0
	number.modulate = Color("b8301c")
	return number
