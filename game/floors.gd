extends RefCounted
# Generates floor layouts. The same tower seed and floor number always give the same map.
# ' ' no floor at all  '#' wall  'c' crate (jumpable cover)  'P' player  'S' grave zombies rise from  'H' health pickup
#
# Five floors make a block: one theme (how it looks), its own weather, and a boss at the end. Every floor follows a plan,
# and no plan comes back until the others have been used. Floors slowly get bigger.

const Arena := preload("res://game/arena.gd")
const CHUNK := 4
const START := 270 # cells on the first floor, and how many more on each after it. The user found twice that much too big, and
const GROW := 10 # growing by a quarter each floor too fast (2026-12-24).
const MOST := 700
const REACH := 25 # cells a floor may stretch from the tower's middle, or it runs into the neighbours
const GRAVES := 60 # one for every so many open cells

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
# How wide each plan is for its depth. The functions further down draw them.
const PLANS := {
	yard = 1.15, # patches of scattered cover, and open ground
	streets = 1.2, # solid blocks with streets between them
	rooms = 1.15, # rooms with doors
	aisles = 0.7, # long rows to look down
	maze = 1.1,
	rings = 1.0, # walls inside walls, with gates
	nave = 0.62, # a long hall of columns, with chapels off it
	islands = 1.05, # platforms with bridges between them
	arena = 1.1, # for bosses
}
# What each is called where you choose your next floor.
const NAMES := {yard = "OPEN GROUND", streets = "STREETS", rooms = "ROOMS", aisles = "LONG AISLES", maze = "A MAZE", rings = "RINGS", nave = "A GREAT HALL", islands = "ISLANDS"}
# What can be different about the other floor you could climb to: worse in one way, and worth it in another. from: which floor.
# arena.gd does all of it: search for the name in quotes.
const TWISTS := {
	crowd = {name = "FULL HOUSE", bad = "half as many again", good = "they all pay double", from = 2, color = "ffb040"},
	restless = {name = "THE RESTLESS", bad = "most of them run", good = "take one more coffin", from = 2, color = "ff5a4a"},
	blackout = {name = "BLACKOUT", bad = "no lamps, thick fog", good = "a free drone at its end", from = 2, color = "7adfff"},
	infested = {name = "INFESTED", bad = "parasites in many", good = "sodas for half the price", from = 4, color = "a8e05a"},
	brutes = {name = "HEAVYWEIGHTS", bad = "two more brutes", good = "Pack-a-Punch is out there", from = 4, color = "c04dff"},
}
const PATCHES := [
	[["....", ".cc.", "....", "...."], ["#...", "....", "....", "...#"], ["....", "..c.", ".c..", "...."], [".##.", ".#..", "....", "...."], ["....", "...#", "...#", "...."]],
	[["#..#", "....", "....", "#..#"], ["....", ".#..", "....", "...#"], ["#...", "..c.", "....", "..#."], ["....", ".#.#", "....", ".#.#"]],
	[["cc..", "....", "..cc", "...."], ["c..c", "....", ".cc.", "...."], ["....", "c.c.", "....", ".c.c"], ["#c..", "....", "....", "..c#"]],
	[["####", "....", "....", "...."], ["#...", "#...", "#...", "#..."], ["##..", "....", "....", "..##"], ["....", "....", "##.#", "...."]],
	[["....", "....", "....", "...."], ["....", "....", "..c.", "...."]],
]
const WAYS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

static var made := {} # the last few maps, because each takes a moment
static var picked := {} # floor number: {plan, twist}, where you chose the other one

static func block_of(floor_number: int) -> int:
	return (floor_number - 1) / Arena.BOSS_EVERY

# The same list in another order, always the same one for the same key.
static func shuffled(list: Array, key: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var kept: Variant = list[i]
		list[i] = list[j]
		list[j] = kept
	return list

static func theme(tower: int, floor_number: int) -> Dictionary:
	# A different order in every tower, but always out of the graveyard.
	var order := [0] + shuffled(range(1, THEMES.size()), "%d themes %d" % [tower, block_of(floor_number) / THEMES.size()])
	return THEMES[order[block_of(floor_number) % THEMES.size()]]

# The other floor you could climb to instead: another plan than this one and the next, and a twist.
static func other_way(tower: int, floor_number: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%d/other way" % [tower, floor_number])
	var was: Variant = picked.get(floor_number)
	picked.erase(floor_number)
	var not_these := [plan_of(tower, floor_number), plan_of(tower, floor_number + 1), "arena"]
	if was:
		picked[floor_number] = was
	var plans := PLANS.keys().filter(func(k: String) -> bool: return k not in not_these)
	var twists := TWISTS.keys().filter(func(k: String) -> bool: return TWISTS[k].from <= floor_number and (k != "brutes" or (floor_number + 1) % Arena.BOSS_EVERY)) # that one has Pack-a-Punch anyway
	return {plan = plans[rng.randi() % plans.size()], twist = twists[rng.randi() % twists.size()]}

# Pack-a-Punch is out there while you fight, on the floor before each boss.
static func has_press(floor_number: int) -> bool:
	return (floor_number + 1) % Arena.BOSS_EVERY == 0 or twist_of(floor_number) == "brutes"

static func twist_of(floor_number: int) -> String:
	return picked[floor_number].twist if floor_number in picked else ""

# The map it would have, whichever you've chosen. way: {} for the usual one.
static func preview(tower: int, floor_number: int, way: Dictionary) -> Dictionary:
	var was: Variant = picked.get(floor_number)
	picked.erase(floor_number)
	if way:
		picked[floor_number] = way
	var map := generate(tower, floor_number)
	picked.erase(floor_number)
	if was:
		picked[floor_number] = was
	return map

static func plan_of(tower: int, floor_number: int) -> String:
	if floor_number in picked:
		return picked[floor_number].plan
	if floor_number % Arena.BOSS_EVERY == 0:
		return "arena"
	if floor_number == 1: # easy to read, for a start
		return "yard"
	var kinds := PLANS.keys().filter(func(k: String) -> bool: return k != "arena")
	var turn := floor_number - 2 - block_of(floor_number) # bosses don't use one up
	return shuffled(kinds, "%d plans %d" % [tower, turn / kinds.size()])[turn % kinds.size()]

static func weather(tower: int, floor_number: int) -> String:
	if floor_number < 3:
		return "clear"
	return theme(tower, floor_number).weather[((floor_number - 1) % Arena.BOSS_EVERY) / 2 % 2]

# Which cells a floor covers, with a ring of nothing around it. The stairs never move, but the floor reaches out from them
# in another direction each time.
static func area(tower: int, floor_number: int) -> Rect2i:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%d/size" % [tower, floor_number])
	var plan := plan_of(tower, floor_number)
	var cells := mini(START + (floor_number - 1) * GROW, MOST)
	var shape: float = PLANS[plan] if rng.randf() < 0.6 else 1 / PLANS[plan]
	var least := Vector2i(Arena.COLS, Arena.ROWS) # with that ring
	var size := Vector2i(maxi(roundi(sqrt(cells * shape)), least.x - 2), 0)
	size.y = maxi(roundi(float(cells) / size.x), least.y - 2)
	size.x = roundi(float(cells) / size.y) # in case that was too little
	size = (size + Vector2i(2, 2)).max(least)
	var from := Vector2i.ZERO
	for i in 2:
		var ends := [maxi(least[i] - size[i], least[i] / 2 - REACH), mini(0, least[i] / 2 + REACH - size[i])]
		from[i] = rng.randi_range(ends[0], ends[1])
		if plan == "islands": # needs all the room on one side, and not on the side of the landing
			from[i] = ends[rng.randi() % 2 if i == 0 else 1 - floor_number % 2]
	return Rect2i(from, size)

# A map is a dictionary from cell to character, so cells can be below zero.
static func generate(tower: int, floor_number: int) -> Dictionary:
	var key := Vector3i(tower, floor_number, int(floor_number in picked))
	if key not in made:
		if made.size() > 5:
			made.clear()
		made[key] = make(tower, floor_number)
	return made[key]

static func make(tower: int, floor_number: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%d" % [tower, floor_number]) # nearby raw seeds give similar numbers
	var all := area(tower, floor_number)
	var inside := all.grow(-1)
	var map := {}
	for y in range(all.position.y, all.end.y):
		for x in range(all.position.x, all.end.x):
			map[Vector2i(x, y)] = "." if inside.has_point(Vector2i(x, y)) else " "
	match plan_of(tower, floor_number):
		"yard": yard(rng, map, inside)
		"streets": streets(rng, map, inside)
		"rooms": rooms(rng, map, inside)
		"aisles": aisles(rng, map, inside)
		"maze": maze(rng, map, inside)
		"rings": rings(rng, map, inside)
		"nave": nave(rng, map, inside)
		"islands": islands(rng, map, inside, floor_number)
		"arena": arena(rng, map, inside)
	var plan := plan_of(tower, floor_number)
	if plan != "islands" and rng.randf() < 0.4: # the same on both sides
		for at: Vector2i in map:
			var other := Vector2i(all.position.x + all.end.x - 1 - at.x, at.y)
			if at.x < other.x:
				map[other] = map[at]
	for s: Dictionary in Arena.STAIRS:
		fill(map, s.cells.grow(1), ".")
	fill(map, landing(floor_number), ".")
	fill(map, lane(floor_number), ".")
	if floor_number > 1 and plan != "islands" and rng.randf() < 0.7:
		cut_away(rng, map, inside, floor_number)
	if floor_number == 1:
		fill(map, Rect2i(7, Arena.ROWS - 4, 3, 3), ".")
		map[Vector2i(8, Arena.ROWS - 2)] = "P"
	join(map, inside)
	bury(rng, map, floor_number)
	return map

static func fill(map: Dictionary, where: Rect2i, what: String) -> void:
	for y in range(where.position.y, where.end.y):
		for x in range(where.position.x, where.end.x):
			if map.get(Vector2i(x, y), " ") != " ":
				map[Vector2i(x, y)] = what

static func near_stairs(at: Vector2i) -> bool:
	return Arena.STAIRS.any(func(s: Dictionary) -> bool: return s.cells.grow(1).has_point(at))

# Where the coffins come up in front of the stairs once this floor is cleared, with room to walk around behind them.
static func landing(floor_number: int) -> Rect2i:
	return Rect2i(1, 11, 10, 5) if floor_number % 2 else Rect2i(7, 0, 10, 5)

# And in front of the stands beside the stairs, so you can step back and see what's there (the user stood with a wall in the back).
static func lane(floor_number: int) -> Rect2i:
	return Rect2i(5, 4, 3, 8) if floor_number % 2 else Rect2i(10, 4, 3, 8)

static func kept_clear(at: Vector2i, floor_number: int) -> bool:
	return near_stairs(at) or landing(floor_number).has_point(at) or lane(floor_number).has_point(at)

# Opens a way to every place that is walled off. Over a gap that makes a bridge.
static func join(map: Dictionary, inside: Rect2i) -> void:
	var reached := {}
	flood(map, reached, Arena.STAIRS[0].cells.position)
	for start: Vector2i in map:
		if map[start] in "#c " or start in reached:
			continue
		var from := {start: start}
		var queue: Array[Vector2i] = [start]
		var i := 0
		while i < queue.size():
			var at := queue[i]
			i += 1
			if at in reached:
				while at != start:
					at = from[at]
					if map[at] in "#c ":
						map[at] = "."
				break
			for way in WAYS:
				if at + way not in from and inside.has_point(at + way):
					from[at + way] = at
					queue.append(at + way)
		flood(map, reached, start)

static func flood(map: Dictionary, reached: Dictionary, start: Vector2i) -> void:
	var queue: Array[Vector2i] = [start]
	reached[start] = true
	while queue:
		var at: Vector2i = queue.pop_back()
		for way in WAYS:
			if at + way not in reached and map[at + way] not in "#c ":
				reached[at + way] = true
				queue.append(at + way)

# Graves all over, so there's always one near the player but not too near, and somewhere the one medkit.
static func bury(rng: RandomNumberGenerator, map: Dictionary, floor_number: int) -> void:
	var free: Array[Vector2i] = []
	for at: Vector2i in map:
		if map[at] == "." and not kept_clear(at, floor_number):
			free.append(at)
	var graves: Array[Vector2i] = []
	var want := clampi(free.size() / GRAVES, 8, 20)
	for apart: int in [6, 4, 2]:
		for tries in want * 6:
			var at := free[rng.randi_range(0, free.size() - 1)]
			if graves.size() < want and graves.all(func(g: Vector2i) -> bool: return (g - at).length_squared() >= apart * apart):
				graves.append(at)
				map[at] = "S"
	while true:
		var at := free[rng.randi_range(0, free.size() - 1)]
		if map[at] == ".":
			map[at] = "H"
			return

# Takes pieces out of the floor, so you look down the side of the tower: corners, bays, and shafts in the middle.
static func cut_away(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i, floor_number: int) -> void:
	for tries in 8:
		var gap := Rect2i(Vector2i.ZERO, Vector2i(rng.randi_range(4, inside.size.x / 3), rng.randi_range(4, inside.size.y / 3)))
		var most := inside.size - gap.size
		var kind := rng.randi() % 3
		for i in 2:
			gap.position[i] = inside.position[i] + rng.randi_range(3, most[i] - 3)
			if kind == 0 or kind == 1 and i == tries % 2: # against one side, or two
				gap.position[i] = inside.position[i] + most[i] * (rng.randi() % 2)
		if Arena.STAIRS.any(func(s: Dictionary) -> bool: return s.cells.grow(3).intersects(gap)) or landing(floor_number).grow(1).intersects(gap) or lane(floor_number).grow(1).intersects(gap):
			continue
		fill(map, gap.grow(1), ".") # so you can walk around it
		fill(map, gap, " ")

# --- Plans ---

static func yard(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i) -> void:
	var kinds := {}
	for y in range(inside.position.y + 1, inside.end.y - CHUNK, CHUNK):
		for x in range(inside.position.x + 1, inside.end.x - CHUNK, CHUNK):
			var patch := (Vector2i(x, y) - inside.position) / (CHUNK * 2)
			if patch not in kinds:
				kinds[patch] = PATCHES[rng.randi_range(0, PATCHES.size() - 1)]
			var pick: Array = kinds[patch][rng.randi_range(0, kinds[patch].size() - 1)]
			var flip := [rng.randf() < 0.5, rng.randf() < 0.5]
			for i in CHUNK:
				for j in CHUNK:
					map[Vector2i(x + i, y + j)] = pick[CHUNK - 1 - j if flip[0] else j][CHUNK - 1 - i if flip[1] else i]

# Where things of random lengths go along a line, with gaps between them: [start, length] of each.
static func cuts(rng: RandomNumberGenerator, from: int, to: int, short: int, long: int, gap: int) -> Array:
	var all := []
	while from + 2 <= to:
		var size := mini(rng.randi_range(short, long), to - from)
		all.append([from, size])
		from += size + gap + rng.randi() % 2
	return all

static func streets(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i) -> void:
	var rows := cuts(rng, inside.position.y + 2, inside.end.y - 2, 3, 6, 2)
	for across: Array in cuts(rng, inside.position.x + 2, inside.end.x - 2, 3, 6, 2):
		for down: Array in rows:
			var block := Rect2i(across[0], down[0], across[1], down[1])
			var kind := rng.randi() % 8
			if kind == 0: # a square with something in the middle
				map[block.get_center()] = "#"
			elif kind == 1: # goods, stacked up
				for i in block.get_area() / 3:
					map[block.position + Vector2i(rng.randi_range(0, block.size.x - 1), rng.randi_range(0, block.size.y - 1))] = "c"
			else:
				fill(map, block, "#")
				if mini(block.size.x, block.size.y) > 3: # you can go in, and out the other side
					fill(map, block.grow(-1), ".")
					if rng.randf() < 0.5:
						fill(map, Rect2i(block.position.x, block.get_center().y, block.size.x, 1), ".")
					else:
						fill(map, Rect2i(block.get_center().x, block.position.y, 1, block.size.y), ".")
	for i in inside.get_area() / 60:
		map[Vector2i(rng.randi_range(inside.position.x, inside.end.x - 1), rng.randi_range(inside.position.y, inside.end.y - 1))] = "c"

static func rooms(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i) -> void:
	var todo: Array[Rect2i] = [inside]
	while todo:
		var room: Rect2i = todo.pop_back()
		var way := 0 if room.size.x > room.size.y or room.size.x == room.size.y and rng.randf() < 0.5 else 1 # across the long side
		var long := room.size[way]
		if long < 11 or long < 15 and rng.randf() < 0.3:
			furnish(rng, map, room)
			continue
		var at := rng.randi_range(5, long - 6)
		var wall := room
		wall.position[way] += at
		wall.size[way] = 1
		fill(map, wall, "#")
		var width := wall.size[1 - way]
		for i in 1 + width / 11:
			var door := wall
			door.position[1 - way] += rng.randi_range(width * i / (1 + width / 11) + 1, width * (i + 1) / (1 + width / 11) - 3)
			door.size[1 - way] = 2
			fill(map, door, ".")
		var first := room
		first.size[way] = at
		var second := room
		second.position[way] += at + 1
		second.size[way] = long - at - 1
		todo.append_array([first, second])

static func furnish(rng: RandomNumberGenerator, map: Dictionary, room: Rect2i) -> void:
	var middle := room.get_center()
	var inner := room.grow(-2)
	match rng.randi() % 6:
		0: # columns
			for x: int in [inner.position.x, inner.end.x - 1]:
				for y: int in [inner.position.y, inner.end.y - 1]:
					map[Vector2i(x, y)] = "#"
		1: fill(map, Rect2i(inner.position.x, middle.y, inner.size.x, 1), "c")
		2: fill(map, Rect2i(middle - Vector2i.ONE, Vector2i(2, 2)), "#")
		3: # a wall to hide behind
			fill(map, Rect2i(middle.x, inner.position.y, 1, maxi(1, inner.size.y / 2)), "#")
			fill(map, Rect2i(middle.x - 1, inner.position.y, 1, 1), "c")
		4:
			for i in 4:
				map[inner.position + Vector2i(rng.randi_range(0, maxi(0, inner.size.x - 1)), rng.randi_range(0, maxi(0, inner.size.y - 1)))] = "c"

static func aisles(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i) -> void:
	var way := 0 if inside.size.x < inside.size.y else 1 # rows run across the short side
	var y := inside.position[1 - way] + 2
	while y < inside.end[1 - way] - 2:
		var what := "c" if rng.randf() < 0.25 else "#"
		for piece: Array in cuts(rng, inside.position[way] + rng.randi_range(0, 3), inside.end[way], 3, 9, 2):
			var row := Rect2i(0, 0, 1, 1)
			row.position[way] = piece[0]
			row.position[1 - way] = y
			row.size[way] = piece[1]
			fill(map, row, what)
			if what == "#" and rng.randf() < 0.3: # something left at the end of it
				row.size[way] = 1
				fill(map, row, "c")
		y += rng.randi_range(3, 4)

# Passages two cells wide, with enough ways round that you're rarely stuck in a dead end.
static func maze(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i) -> void:
	var rooms := (inside.size + Vector2i.ONE) / 3
	for x in rooms.x * 3 - 1:
		for y in rooms.y * 3 - 1:
			if x % 3 == 2 or y % 3 == 2:
				map[inside.position + Vector2i(x, y)] = "#"
	var been := {Vector2i.ZERO: true}
	var trail: Array[Vector2i] = [Vector2i.ZERO]
	while trail:
		var at: Vector2i = trail.back()
		var ways := WAYS.filter(func(w: Vector2i) -> bool: return Rect2i(Vector2i.ZERO, rooms).has_point(at + w) and at + w not in been)
		if not ways:
			trail.pop_back()
			continue
		var way: Vector2i = ways[rng.randi_range(0, ways.size() - 1)]
		been[at + way] = true
		trail.append(at + way)
		open(map, inside, at, way)
	for x in rooms.x - 1:
		for y in rooms.y - 1:
			if rng.randf() < 0.55:
				open(map, inside, Vector2i(x, y), [Vector2i.RIGHT, Vector2i.DOWN][rng.randi() % 2])

static func open(map: Dictionary, inside: Rect2i, at: Vector2i, way: Vector2i) -> void:
	fill(map, Rect2i(inside.position + at * 3 + way.maxi(0) * 2 + way.mini(0), Vector2i.ONE + Vector2i(absi(way.y), absi(way.x))), ".")

static func rings(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i) -> void:
	var ring := inside.grow(-3)
	while mini(ring.size.x, ring.size.y) > 4:
		fill(map, ring, "#")
		fill(map, ring.grow(-1), ".")
		for side in WAYS: # gates
			var way := 0 if side.x == 0 else 1
			for i in 1 + ring.size[way] / 14:
				var gate := ring
				gate.size[1 - way] = 1
				if side.x + side.y > 0:
					gate.position[1 - way] = ring.end[1 - way] - 1
				gate.size[way] = 3
				gate.position[way] += rng.randi_range(1, maxi(1, ring.size[way] - 4))
				fill(map, gate, ".")
				if rng.randf() < 0.5: # half blocked
					gate.position[1 - way] += -2 if side.x + side.y > 0 else 2
					gate.size[way] = 2
					fill(map, gate, "c")
		ring = ring.grow(-rng.randi_range(4, 5))

static func nave(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i) -> void:
	var way := 1 if inside.size.x < inside.size.y else 0 # it runs along the long side
	var middle := inside.get_center()[1 - way]
	var side := inside.size[1 - way] / 2 # from the middle to the edge
	var columns := [3, 7] if side > 14 else [3]
	var set_at := func(along: int, out: int, what: String) -> void:
		for o: int in [middle + out, middle - 1 - out]: # both sides
			var at := Vector2i.ZERO
			at[way] = along
			at[1 - way] = o
			if inside.has_point(at):
				map[at] = what
	for y in range(inside.position[way] + 2, inside.end[way] - 2):
		var step := y - inside.position[way] - 2
		if step % 4 == 0:
			for out: int in columns:
				set_at.call(y, out, "#")
		elif step % 4 == 2 and rng.randf() < 0.6: # pews
			for out in [1, 2]:
				set_at.call(y, out, "c")
		if step % 7 == 3: # between the chapels
			for out in range(maxi(columns.back() + 3, side - 4), side):
				set_at.call(y, out, "#")
		elif step % 7 == 6 and rng.randf() < 0.5:
			set_at.call(y, side - 2, "c")

# Where gaps run between platforms, on both sides of the stairs.
static func strips(rng: RandomNumberGenerator, from: int, to: int, before: int, after: int) -> Array[int]:
	var all: Array[int] = []
	while to - after >= 6:
		all.append(after)
		after = all[-1] + 3 + rng.randi_range(7, 9)
	while before - from >= 6:
		all.append(before - 3)
		before = all[-1] - rng.randi_range(7, 9)
	all.sort()
	return all

static func islands(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i, floor_number: int) -> void:
	yard(rng, map, inside)
	var gaps := [strips(rng, inside.position.x, inside.end.x, 1, 17), strips(rng, inside.position.y, inside.end.y, mini(4, landing(floor_number).position.y - 1), maxi(12, landing(floor_number).end.y))]
	for i in 2:
		for at: int in gaps[i]:
			var gap := inside
			gap.position[i] = at
			gap.size[i] = 3
			fill(map, gap, " ")
	for i in 2: # a bridge from each platform to the next
		for at: int in gaps[i]:
			var from := inside.position[1 - i]
			for to: int in gaps[1 - i] + [inside.end[1 - i]]:
				if to - from > 3:
					var along := rng.randi_range(from + 1, to - 3)
					for k in 6:
						var cell := Vector2i.ZERO
						cell[i] = at + k / 2
						cell[1 - i] = along + k % 2
						map[cell] = "."
					var landing := Rect2i(0, 0, 1, 1)
					landing.position[i] = at - 1
					landing.position[1 - i] = along
					landing.size[i] = 5
					landing.size[1 - i] = 2
					fill(map, landing, ".")
				from = to + 3

# Room to run, with things to run around.
static func arena(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i) -> void:
	var middle := inside.get_center()
	var many := rng.randi_range(6, 10)
	var from := rng.randf() * TAU
	for i in many:
		for far: float in [0.34, 0.68]:
			var at := middle + Vector2i(Vector2.from_angle(from + TAU * (i + (0.5 if far > 0.5 else 0.0)) / many) * Vector2(inside.size) / 2 * far)
			var big := far > 0.5
			fill(map, Rect2i(at, Vector2i(2, 2) if big else Vector2i(1, 1)), "#" if big or i % 2 else "c")
	for corner: Vector2i in [Vector2i(3, 3), Vector2i(inside.size.x - 5, 3), Vector2i(3, inside.size.y - 5), inside.size - Vector2i(5, 5)]:
		fill(map, Rect2i(inside.position + corner, Vector2i(2, 2)), "c")
