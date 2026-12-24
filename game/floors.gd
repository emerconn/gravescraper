extends RefCounted
# Generates floor layouts. The same tower seed and floor number always give the same map.
# '#' wall  'c' crate (jumpable cover)  'P' player  'S' grave zombies rise from  'H' health pickup
#
# Five floors make a block: one theme (how it looks), its own weather, and a boss at the end. Within a block every
# floor is laid out in another way, and each block is bigger than the last.

const Arena := preload("res://game/arena.gd")
const CHUNK := 4
const MIN_COVER := 6
const GROW := 2 # cells added on every side for each block
const MOST_GROWTH := 6

# How a theme looks is up to dressing.gd; "wall" and "crate" say which of its builders to use.
const THEMES := [
	{name = "THE GRAVEYARD", boss = "THE GRAVEKEEPER", wall = "crypt", crate = "coffin", ground = "3a4030", line = "23271f", stone = "4c4f48", lamp = "ff9a40", weather = ["clear", "mist"]},
	{name = "THE SCAFFOLD", boss = "THE FOREMAN", wall = "container", crate = "pallet", ground = "4a4844", line = "2e2c29", stone = "57534c", lamp = "fff0c8", weather = ["rain", "clear"]},
	{name = "THE GARDENS", boss = "THE GROUNDSMAN", wall = "hedge", crate = "planter", ground = "4d5a4c", line = "2f3a2f", stone = "6d6e66", lamp = "ffc873", weather = ["mist", "rain"]},
	{name = "THE OFFICES", boss = "THE LANDLORD", wall = "office", crate = "desk", ground = "343b48", line = "272c37", stone = "5a5f68", lamp = "cfe6ff", weather = ["storm", "clear"]},
	{name = "THE MORGUE", boss = "THE SURGEON", wall = "tile", crate = "gurney", ground = "5f6b68", line = "3c4846", stone = "717c79", lamp = "a8ffd8", weather = ["snow", "mist"]},
	{name = "THE BOILERS", boss = "THE STOKER", wall = "tank", crate = "vent", ground = "37312c", line = "1c1815", stone = "4b4038", lamp = "ff5a28", weather = ["ember", "storm"]},
	{name = "THE CATHEDRAL", boss = "THE BISHOP", wall = "arch", crate = "pew", ground = "46413f", line = "2a2626", stone = "5d5753", lamp = "ffb45a", weather = ["snow", "clear"]},
	{name = "THE NIGHTCLUB", boss = "THE BOUNCER", wall = "neon", crate = "slot", ground = "1f1a2b", line = "4a2a6a", stone = "2f2a3c", lamp = "ff4ad0", weather = ["storm", "rain"]},
]
const LAYOUTS := {
	yard = [["....", ".cc.", "....", "...."], ["#...", "....", "....", "...#"], ["....", "..c.", ".c..", "...."], [".##.", ".#..", "....", "...."], ["....", "...#", "...#", "...."]],
	halls = [["####", "....", "....", "...."], ["#...", "#...", "#...", "#..."], ["##..", "....", "....", "..##"], ["....", "....", "##.#", "...."], ["#..#", "....", "....", "#..c"]],
	columns = [["#..#", "....", "....", "#..#"], ["....", ".#..", "....", "...#"], ["#...", "..c.", "....", "..#."], ["....", ".#.#", "....", ".#.#"]],
	maze = [["##.#", "#...", "..#.", "#.##"], ["####", "....", ".###", "...."], ["#..#", "#..#", "#..#", "...."], [".##.", "....", ".##.", "...."], ["#.##", "#...", "###.", "...."], ["..#.", "###.", "....", ".###"]],
	market = [["cc..", "....", "..cc", "...."], ["c..c", "....", ".cc.", "...."], ["....", "c.c.", "....", ".c.c"], ["#c..", "....", "....", "..c#"]],
	arena = [["....", "....", "....", "...."], ["....", ".#..", "....", "...."], ["....", "....", "..c.", "...."], ["c...", "....", "....", "...."]],
}

static func block_of(floor_number: int) -> int:
	return (floor_number - 1) / Arena.BOSS_EVERY

static func theme(tower: int, floor_number: int) -> Dictionary:
	# A different order in every tower, but always out of the graveyard.
	var order := range(1, THEMES.size())
	var rng := RandomNumberGenerator.new()
	var round := block_of(floor_number) / THEMES.size()
	rng.seed = hash("%d themes %d" % [tower, round])
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var kept: int = order[i]
		order[i] = order[j]
		order[j] = kept
	return THEMES[([0] + order)[block_of(floor_number) % THEMES.size()]]

static func layout_of(tower: int, floor_number: int) -> String:
	if floor_number % Arena.BOSS_EVERY == 0:
		return "arena"
	var kinds := ["yard", "halls", "columns", "maze", "market"]
	return kinds[(tower + block_of(floor_number) * 2 + floor_number * 2) % kinds.size()]

static func weather(tower: int, floor_number: int) -> String:
	if floor_number < 3:
		return "clear"
	return theme(tower, floor_number).weather[((floor_number - 1) % Arena.BOSS_EVERY) / 2 % 2]

# Which cells a floor covers. Bigger ones reach out on every side, so stairs stay where they are.
static func area(floor_number: int) -> Rect2i:
	return Rect2i(0, 0, Arena.COLS, Arena.ROWS).grow(mini(block_of(floor_number) * GROW, MOST_GROWTH))

# A map is a dictionary from cell to character, so cells can be below zero.
static func generate(tower: int, floor_number: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%d" % [tower, floor_number]) # nearby raw seeds give similar numbers
	while true: # nearly every try is good
		var map := layout(rng, LAYOUTS[layout_of(tower, floor_number)], floor_number)
		if is_good(map, area(floor_number)):
			return map
	return {}

static func layout(rng: RandomNumberGenerator, chunks: Array, floor_number: int) -> Dictionary:
	var all := area(floor_number)
	var inside := all.grow(-1)
	var map := {}
	for y in range(all.position.y, all.end.y):
		for x in range(all.position.x, all.end.x):
			map[Vector2i(x, y)] = "." if inside.has_point(Vector2i(x, y)) else "#"

	var mirrored := rng.randf() < 0.5
	var room := all.grow(-2)
	for y in range(2 - CHUNK * 3, all.end.y, CHUNK):
		if y < room.position.y or y + CHUNK > room.end.y:
			continue
		var row := {}
		for x in range(5 - CHUNK * 3, all.end.x, CHUNK):
			if x < room.position.x or x + CHUNK > room.end.x:
				continue
			var opposite := 14 - x # of the tower's middle, which is between 8 and 9
			var pick := [chunks[rng.randi_range(0, chunks.size() - 1)], rng.randf() < 0.5, rng.randf() < 0.5]
			if mirrored and opposite in row:
				pick = [row[opposite][0], not row[opposite][1], row[opposite][2]]
			row[x] = pick
			for i in CHUNK:
				for j in CHUNK:
					var what: String = pick[0][CHUNK - 1 - j if pick[2] else j][CHUNK - 1 - i if pick[1] else i]
					if not near_stairs(Vector2i(x + i, y + j)):
						map[Vector2i(x + i, y + j)] = what

	if floor_number == 1:
		map[Vector2i(8, Arena.ROWS - 2)] = "P"
	# A grave in every corner, so there is always one well away from the player. More as you climb.
	for x: int in [inside.position.x, inside.end.x - 3]:
		for y: int in [inside.position.y, inside.end.y - 2]:
			put(rng, map, "S", Rect2i(x, y, 3, 2))
	for i in mini(floor_number / 3, 4) + block_of(floor_number) / 2:
		put(rng, map, "S", Rect2i(inside.position.x, inside.position.y + 1, inside.size.x, inside.size.y - 2)) # shops stand along the first and last rows
	put(rng, map, "H", Rect2i(5, 2, 8, 12))
	return map

static func near_stairs(at: Vector2i) -> bool:
	return Arena.STAIRS.any(func(s: Dictionary) -> bool: return s.cells.grow(1).has_point(at))

# Puts something on a random empty cell, away from the stairs.
static func put(rng: RandomNumberGenerator, map: Dictionary, what: String, where: Rect2i) -> void:
	var free: Array[Vector2i] = []
	for y in range(where.position.y, where.end.y):
		for x in range(where.position.x, where.end.x):
			var at := Vector2i(x, y)
			if map[at] == "." and not near_stairs(at):
				free.append(at)
	map[free[rng.randi_range(0, free.size() - 1)]] = what

# Enough cover, and no walled-off pockets: anywhere open can be reached from anywhere else.
static func is_good(map: Dictionary, all: Rect2i) -> bool:
	var open := {}
	var inside := all.grow(-1)
	for at: Vector2i in map:
		if inside.has_point(at) and map[at] not in "#c":
			open[at] = true
	if inside.get_area() - open.size() < MIN_COVER:
		return false
	var queue: Array[Vector2i] = [open.keys()[0]]
	open.erase(queue[0])
	while queue:
		var at: Vector2i = queue.pop_back()
		for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if open.erase(at + step):
				queue.append(at + step)
	return open.is_empty()
