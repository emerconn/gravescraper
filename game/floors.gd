extends RefCounted
# Generates floor layouts. The same tower seed and floor number always give the same map.
# '#' wall  'c' crate (jumpable cover)  'P' player  'S' grave zombies rise from  'H' health pickup
# Changing anything here changes what every existing seed builds.

const Arena := preload("res://game/arena.gd")
const CHUNK := 4
const MIDDLE := Rect2i(5, 2, 8, 12) # filled with chunks; the sides are kept for the stairs
const MIN_COVER := 6

const THEMES := [
	{name = "THE GRAVEYARD", ground = "3d4230", chunks = [
		[".S..", "....", "..S.", "...."],
		["#...", "....", "..S.", "...#"],
		["....", ".cc.", "....", ".S.."],
		[".##.", ".#..", "....", "..S."],
		["....", "S..#", "...#", "...."],
	]},
	{name = "THE MAZE", ground = "3b3d42", chunks = [
		["##.#", "#...", "..#.", "#.##"],
		["####", "....", ".###", "...."],
		["#..#", "#..#", "#..#", "...."],
		[".##.", "....", ".##.", "...."],
		["#.##", "#...", "###.", "...."],
		["..#.", "###.", "....", ".###"],
	]},
	{name = "THE OPEN ROOF", ground = "35404a", chunks = [
		["....", ".c..", "....", "...."],
		["....", "....", "..#.", "...."],
		["....", ".cc.", "....", "...."],
		["c...", "....", "....", "...#"],
		[".#..", "....", "...c", "...."],
	]},
]

# Never the same theme twice in a row; the seed picks where it starts and the order.
static func theme(tower: int, floor_number: int) -> Dictionary:
	return THEMES[(tower + floor_number * (1 + tower / 3 % 2)) % THEMES.size()]

static func generate(tower: int, floor_number: int) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%d" % [tower, floor_number]) # nearby raw seeds give similar numbers
	var chunks: Array = theme(tower, floor_number).chunks
	while true: # nearly every try is good
		var map := layout(rng, chunks, floor_number)
		if is_good(map):
			return map
	return []

static func layout(rng: RandomNumberGenerator, chunks: Array, floor_number: int) -> Array[String]:
	var map: Array[String] = []
	for y in Arena.ROWS:
		var edge := y == 0 or y == Arena.ROWS - 1
		map.append("#".repeat(Arena.COLS) if edge else "#" + ".".repeat(Arena.COLS - 2) + "#")

	var mirrored := rng.randf() < 0.5
	for y in range(MIDDLE.position.y, MIDDLE.end.y, CHUNK):
		var chunk: Array
		var flip_x := false
		var flip_y := false
		for x in range(MIDDLE.position.x, MIDDLE.end.x, CHUNK):
			if mirrored and x > MIDDLE.position.x:
				flip_x = not flip_x
			else:
				chunk = chunks[rng.randi_range(0, chunks.size() - 1)]
				flip_x = rng.randf() < 0.5
				flip_y = rng.randf() < 0.5
			for i in CHUNK:
				for j in CHUNK:
					map[y + j][x + i] = chunk[CHUNK - 1 - j if flip_y else j][CHUNK - 1 - i if flip_x else i]

	if floor_number == 1:
		map[Arena.ROWS - 2][8] = "P"
	# A grave in every corner, so there is always one well away from the player. More as you climb.
	for x: int in [1, Arena.COLS - 4]:
		for y: int in [1, Arena.ROWS - 3]:
			put(rng, map, "S", Rect2i(x, y, 3, 2))
	for i in mini(floor_number / 3, 4):
		put(rng, map, "S", Rect2i(1, 1, Arena.COLS - 2, Arena.ROWS - 2))
	for i in 2 if floor_number <= 3 else 1:
		put(rng, map, "H", MIDDLE)
	return map

# Puts something on a random empty cell, away from the stairs.
static func put(rng: RandomNumberGenerator, map: Array[String], what: String, area: Rect2i) -> void:
	var free: Array[Vector2i] = []
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var at := Vector2i(x, y)
			if map[y][x] == "." and not Arena.STAIRS.any(func(s: Dictionary) -> bool: return s.cells.grow(1).has_point(at)):
				free.append(at)
	var at := free[rng.randi_range(0, free.size() - 1)]
	map[at.y][at.x] = what

# Enough cover, and no walled-off pockets: anywhere open can be reached from anywhere else.
static func is_good(map: Array[String]) -> bool:
	var open := {}
	for y in range(1, Arena.ROWS - 1):
		for x in range(1, Arena.COLS - 1):
			if map[y][x] not in "#c":
				open[Vector2i(x, y)] = true
	if (Arena.COLS - 2) * (Arena.ROWS - 2) - open.size() < MIN_COVER:
		return false
	var queue: Array[Vector2i] = [open.keys()[0]]
	open.erase(queue[0])
	while queue:
		var at: Vector2i = queue.pop_back()
		for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if open.erase(at + step):
				queue.append(at + step)
	return open.is_empty()
