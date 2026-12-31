extends RefCounted
# Generates floor layouts. The same tower seed and floor number always give the same map.
# ' ' no floor at all  '#' wall  'c' crate (jumpable cover)  'P' player  'S' grave zombies rise from  'H' health pickup  'D' door  '/' under a ramp (rig.gd)
# 'T' the tracks of the night train (train.gd): floor like any other, but nothing stands there
#
# Every floor is a different place: a shell (out in the open, inside a building: shell.gd, or on a rig with walkways at three heights: rig.gd), a theme that goes with the shell (how the floor
# looks), and a plan. No plan or theme comes back until the other plans or themes of the same shell have been used. Every fifth floor has a boss.
# Floors slowly get bigger.

const Arena := preload("res://game/arena.gd")
const Rig := preload("res://game/rig.gd")
const Lift := preload("res://game/lift.gd")
const CHUNK := 4
const START := 270 # cells on the first floor, and how many more on each floor after the first. The user found twice that much too big, and
const GROW := 10 # growing by a quarter each floor too fast (2026-12-24).
const MOST := 700
const REACH := 25 # cells a floor may stretch from the tower's middle, or the floor runs into the neighbours
const GRAVES := 60 # one for every so many open cells
const COURSE := ["open", "inside", "rig", "inside"] # the shells of the floors before each boss. The first floors go in this order, later floors in any
const FALLS := 11 # from here on one floor breaks away in the middle of the fight
const HOIST := 7 # the first floor that hangs from a crane, in every run (crane.gd)
const HOISTS := 0.45 # and how many of the open floors above the second boss do
const SLAB := 8 # the first floor on which the next floor hangs over the player on chains (slab.gd), in half of all towers
const SLABS := 0.45 # and how many of the open floors above the second boss do
const LIVE := 6 # the second floor under a roof from this floor on is a TV studio (on_air)
const HALL := 17 # how many cells the studio's hall is wide, with the wall between the hall and the rest
const STAGE := 3.0 # half as wide as the round stage in the hall is, in cells,
const SEATS := 5.1 # how far from the middle of the stage the rope before the dead audience is,
const ARC := 1.05 # and how far the seats go round the stage to each side
const ALIVE := 6 # from this floor on: the first floor under a roof is made of flesh, once in a run (bowels.gd)
const SPLIT := 8 # from this floor on: the first floor without another big moment breaks in two, once in a run (rift.gd)
const LIFT := 14 # the floor with the broken stairs and the lift (lift.gd), in every run: the last floor before a boss, where nothing falls and nothing hangs on chains
const ROOMY := {inside = 1.55, rig = 1.6, crane = 0.95, railway = 1.5, rift = 1.2} # walls and shafts take up a lot of the room

# How a theme looks is up to dressing.gd; "wall" and "crate" say which dressing.gd builders to use. Each theme has two separate colours, so the player knows
# the theme by the colours alone: lamp is the light, shade is what the moon, the air and the dark are toned with. left: how much of all other colours is left (film.gd).
# air: how much more light there is everywhere, where what the light falls on is so dark that the player wouldn't find the way.
const THEMES := [
	{name = "THE GRAVEYARD", shell = "open", boss = "THE GRAVEKEEPER", wall = "crypt", crate = "coffin", ground = "3a4030", line = "23271f", stone = "4c4f48", lamp = "ff9a40", shade = "2c5a94", weather = ["clear", "mist"]},
	{name = "THE SCAFFOLD", shell = "open", boss = "THE FOREMAN", wall = "container", crate = "pallet", ground = "4a4844", line = "2e2c29", stone = "57534c", lamp = "ffe88a", shade = "4a3ca0", weather = ["rain", "clear"]},
	{name = "THE GARDENS", shell = "open", boss = "THE GROUNDSMAN", wall = "hedge", crate = "planter", ground = "4d5a4c", line = "2f3a2f", stone = "6d6e66", lamp = "ffc8a8", shade = "12805a", weather = ["mist", "rain"]},
	{name = "THE HOIST", shell = "crane", boss = "THE RIGGER", wall = "container", crate = "girders", ground = "57513f", line = "33302a", stone = "5c584c", lamp = "ffd890", shade = "2038c0", weather = ["clear", "rain"]},
	{name = "THE OFFICES", shell = "inside", boss = "THE LANDLORD", wall = "office", crate = "desk", ground = "343b48", line = "272c37", stone = "5a5f68", lamp = "cfe6ff", shade = "1048c0", left = 0.85, air = 1.8, weather = ["storm", "clear"]},
	{name = "THE MORGUE", shell = "inside", boss = "THE SURGEON", wall = "tile", crate = "gurney", ground = "5f6b68", line = "3c4846", stone = "717c79", lamp = "a8ffd8", shade = "0a6048", left = 0.85, weather = ["snow", "mist"]},
	{name = "THE BOILERS", shell = "inside", boss = "THE STOKER", wall = "tank", crate = "vent", ground = "37312c", line = "1c1815", stone = "4b4038", lamp = "ffa448", shade = "5e5044", air = 3.0, weather = ["ember", "storm"]},
	{name = "THE CATHEDRAL", shell = "inside", boss = "THE BISHOP", wall = "arch", crate = "pew", ground = "46413f", line = "2a2626", stone = "5d5753", lamp = "ffb84e", shade = "5a28b0", weather = ["snow", "clear"]},
	{name = "THE NIGHTCLUB", shell = "inside", boss = "THE BOUNCER", wall = "neon", crate = "slot", ground = "1f1a2b", line = "4a2a6a", stone = "2f2a3c", lamp = "ff4ad0", shade = "3a20e8", left = 1.15, air = 1.4, weather = ["storm", "rain"]},
	{name = "THE CATACOMBS", shell = "inside", boss = "THE SEXTON", wall = "crypt", crate = "coffin", ground = "38352c", line = "1e1c17", stone = "49463c", lamp = "ffc070", shade = "7a4a28", left = 0.8, air = 2.2, weather = ["mist", "storm"]},
	{name = "THE GREENHOUSE", shell = "inside", boss = "THE BOTANIST", wall = "hedge", crate = "planter", ground = "4a4436", line = "2c281f", stone = "7a8078", lamp = "d0ff70", shade = "0a7068", air = 1.8, weather = ["clear", "rain"]},
	{name = "THE STUDIO", shell = "inside", once = true, boss = "THE HOST", wall = "flat", crate = "case", ground = "26262c", line = "15151a", stone = "35343c", lamp = "ffd9a0", shade = "2a2f9c", left = 1.0, air = 1.5, weather = ["clear", "rain"]},
	{name = "THE BOWELS", shell = "inside", once = true, boss = "THE HEART", wall = "bowels", crate = "organ", ground = "836260", line = "3a2229", stone = "87635f", lamp = "ffd6b4", shade = "6a1450", air = 2.0, weather = ["mist", "storm"]},
	{name = "THE RIG", shell = "rig", boss = "THE DRILLER", wall = "container", crate = "pallet", ground = "3a4046", line = "1b1f23", stone = "5e5136", lamp = "ffb84a", shade = "0a7890", weather = ["storm", "rain"]},
	{name = "THE REFINERY", shell = "rig", boss = "THE REFINER", wall = "tank", crate = "vent", ground = "3b362f", line = "191612", stone = "5a5048", lamp = "e8e048", shade = "7a4a18", weather = ["ember", "mist"]},
	{name = "THE GALLOWS", shell = "rig", boss = "THE HANGMAN", wall = "crypt", crate = "coffin", ground = "33372f", line = "1c1f19", stone = "4c4a40", lamp = "ffe2c0", shade = "4a5a78", left = 0.3, air = 1.3, weather = ["mist", "storm"]},
]
# How wide each plan is for the plan's depth, and which shell the plan needs. The functions further down draw the plans.
const PLANS := {
	yard = {wide = 1.15, shell = "open"}, # patches of scattered cover, and open ground
	streets = {wide = 1.2, shell = "open"}, # solid blocks with streets between the blocks
	rings = {wide = 1.0, shell = "open"}, # walls inside walls, with gates
	islands = {wide = 1.05, shell = "open"}, # platforms with bridges between the platforms
	railway = {wide = 1.0, shell = "open"}, # a goods yard on both sides of the tracks (train.gd)
	wards = {wide = 1.25, shell = "inside"}, # a corridor with rooms on both sides
	hall = {wide = 1.1, shell = "inside"}, # a big hall with rooms all around the hall
	rooms = {wide = 1.15, shell = "inside"}, # rooms that lead into each other
	aisles = {wide = 0.7, shell = "inside"}, # long rows to look down
	maze = {wide = 1.1, shell = "inside"},
	nave = {wide = 0.62, shell = "inside"}, # a long hall of columns, with chapels off the hall
	studio = {wide = 1.1, shell = "inside", once = true}, # a round stage, a dead audience around the stage, and painted scenery (studio.gd)
	bowels = {wide = 1.1, shell = "inside", once = true}, # chambers without a straight wall, a throat from each to the next, and somewhere a heart
	rift = {wide = 1.45, shell = "open", once = true}, # breaks in two in the middle of the fight, along the cells of `rift`
	gantry = {wide = 1.15, shell = "rig"}, # walkways over the floor, and two shafts in the floor
	derrick = {wide = 1.1, shell = "rig"}, # one big shaft with a drill in the shaft
	stacks = {wide = 1.2, shell = "rig"}, # platforms everywhere
	arena = {wide = 1.1, shell = "open"}, # for bosses
	crane = {wide = 1.1, shell = "open"}, # nothing but a deck that hangs from a crane, and leans
	shaft = {wide = 1.1, shell = "open", once = true}, # the stairs are broken, and beside the stairs stands the lift
	lift = {wide = 1.0, shell = "open", once = true}, # the deck of the lift on the outside of the tower (lift.gd). Never a floor that the player climbs to
}
# What each is called where you choose your next floor.
const NAMES := {yard = "OPEN GROUND", streets = "STREETS", rooms = "ROOMS", aisles = "LONG AISLES", maze = "A MAZE", rings = "RINGS", nave = "A GREAT NAVE", islands = "ISLANDS", wards = "CORRIDORS", hall = "HALL AND CHAMBERS", bowels = "THE BOWELS", rift = "OPEN GROUND", studio = "A SHOW", gantry = "GANTRIES", derrick = "THE DRILL", stacks = "HIGH PLATFORMS", crane = "FROM A CRANE", railway = "THE NIGHT TRAIN", shaft = "THE LIFT", lift = "THE LIFT"}
# What can be different about the other floor the player could climb to: worse in one way, and worth the trouble in another. from: which floor.
# arena.gd does all the twists: search for the name in quotes.
const TWISTS := {
	crowd = {name = "FULL HOUSE", bad = "half as many again", good = "every enemy pays double", from = 2, color = "ffb040"},
	restless = {name = "THE RESTLESS", bad = "most enemies run", good = "take one more coffin", from = 2, color = "ff5a4a"},
	blackout = {name = "BLACKOUT", bad = "no lamps, thick fog", good = "a free drone at the end", from = 2, color = "7adfff"},
	infested = {name = "INFESTED", bad = "parasites in many", good = "sodas for half the price", from = 4, color = "a8e05a"},
	brutes = {name = "HEAVYWEIGHTS", bad = "two more brutes", good = "the Black Forge at half the price", from = 4, color = "c04dff"},
	# Only once the player who leads has nailed the twist to the dead tree (`grown`, nails.gd).
	march = {name = "SLOW MARCH", bad = "twice as many enemies", good = "no enemy runs", from = 2, color = "c8b48a", grown = true},
	charity = {name = "CHARITY NIGHT", bad = "enemies pay nothing", good = "take two more coffins", from = 2, color = "7dff8a", grown = true},
	glass = {name = "GLASS BONES", bad = "blows hurt twice as much", good = "your shots do, too", from = 3, color = "d8f0ff", grown = true},
	gas = {name = "BAD GAS", bad = "the dead burst a moment later", good = "ammo and bandages are free", from = 3, color = "9ab83a", grown = true},
}
const PATCHES := [
	[["....", ".cc.", "....", "...."], ["#...", "....", "....", "...#"], ["....", "..c.", ".c..", "...."], [".##.", ".#..", "....", "...."], ["....", "...#", "...#", "...."]],
	[["#..#", "....", "....", "#..#"], ["....", ".#..", "....", "...#"], ["#...", "..c.", "....", "..#."], ["....", ".#.#", "....", ".#.#"]],
	[["cc..", "....", "..cc", "...."], ["c..c", "....", ".cc.", "...."], ["....", "c.c.", "....", ".c.c"], ["#c..", "....", "....", "..c#"]],
	[["####", "....", "....", "...."], ["#...", "#...", "#...", "#..."], ["##..", "....", "....", "..##"], ["....", "....", "##.#", "...."]],
	[["....", "....", "....", "...."], ["....", "....", "..c.", "...."]],
]
const STAIRS_IN: Array[Vector2i] = [Vector2i(2, 5), Vector2i(14, 5)] # a cell of the stairs in each half (STAIRS in arena.gd)
const WAYS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

static var made := {} # the last few maps, because each takes a moment
static var roofed := {} # the same keys: what `covered` says about the maps
static var hearts := {} # the same keys: the cell of the heart on a floor of flesh (bowels.gd)
static var drawing := {} # and the map that another thread is working on: [task, the task's answer]. Never two at once, see `ahead`
static var picked := {} # floor number: {plan, twist}, where you chose the other one
static var grown: Array[String] = [] # what the leader has nailed to the dead tree (nails.gd): the twists in there are open
static var living := {} # tower: which floor is made of flesh
static var splitting := {} # and which floor breaks in two
static var courses := {} # tower and block: the shells of the block's floors

static func block_of(floor_number: int) -> int:
	return (floor_number - 1) / Arena.BOSS_EVERY

# The same list in another order, always the same one for the same key.
static func shuffled(list: Array, key: String) -> Array:
	var rng := Arena.seeded(hash(key))
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var kept: Variant = list[i]
		list[i] = list[j]
		list[j] = kept
	return list

# The shell of a floor, and how many floors with the same shell came before that floor. Bosses have an open roof and don't count.
static func turn_of(tower: int, floor_number: int) -> Array:
	var block := block_of(floor_number)
	var i := (floor_number - 1) % Arena.BOSS_EVERY
	if i >= COURSE.size():
		return ["open", 0]
	var shells := course(tower, block)
	var more := course(tower, block_of(HOIST)).count(shells[i]) - COURSE.count(shells[i]) if block > block_of(HOIST) else 0 # what that block had more or less of
	return [shells[i], block * COURSE.count(shells[i]) + more + shells.slice(0, i).count(shells[i])]

# The shells of the four floors before a boss.
static func course(tower: int, block: int) -> Array:
	var key := Vector2i(tower, block)
	if key not in courses:
		courses[key] = COURSE if block == 0 else shuffled(COURSE.duplicate(), "%d course %d" % [tower, block])
		if block == block_of(HOIST): # out in the open, or the player wouldn't see the floor lean
			var turns: Array = courses[key]
			turns[turns.find("open")] = turns[(HOIST - 1) % Arena.BOSS_EVERY]
			turns[(HOIST - 1) % Arena.BOSS_EVERY] = "open"
			turns[turns.rfind("inside")] = "open" # and one more floor in the open after the crane, where the tower next door falls (bridge.gd)
			if has_slab(tower): # that is the floor before the boss then, and the floor under the slab lies in the open as well
				turns[(SLAB - 1) % Arena.BOSS_EVERY] = "open"
				turns[SLAB % Arena.BOSS_EVERY] = "open"
		if block == block_of(LIFT): # one floor under a roof less, so the block keeps the open floor that may break away
			var turns: Array = courses[key]
			if turns[-1] != "inside":
				turns[turns.rfind("inside")] = turns[-1]
			turns[-1] = "open"
	return courses[key]

# An item from the list, a different item each turn until all have been used, and never the same twice in a row.
static func take_turns(list: Array, turn: int, key: String) -> Variant:
	var order := shuffled(list.duplicate(), "%s %d" % [key, turn / list.size()])
	if turn >= list.size() and shuffled(list.duplicate(), "%s %d" % [key, turn / list.size() - 1])[-1] == order[0]:
		order.reverse()
	return order[turn % list.size()]

static func shell(tower: int, floor_number: int) -> String:
	return PLANS[plan_of(tower, floor_number)].shell

static func is_inside(tower: int, floor_number: int) -> bool:
	return shell(tower, floor_number) == "inside"

static func themes_of(what: String) -> Array:
	return THEMES.filter(func(t: Dictionary) -> bool: return t.shell == what and not t.has("once"))

# The floor with the TV studio, LIVE ON AIR: the second floor under a roof from floor LIVE on, and then every seventh.
static func on_air(tower: int, floor_number: int) -> bool:
	if floor_number <= LIVE or turn_of(tower, floor_number)[0] != "inside" or hoisted(tower, floor_number):
		return false
	return range(LIVE, floor_number).filter(func(n: int) -> bool: return turn_of(tower, n)[0] == "inside").size() % 7 == 1

# The hall of the studio, from the wall with the gates on, on the side of the floor that the stairs are not on. all: the floor's area.
static func hall_of(all: Rect2i) -> Rect2i:
	var inside := all.grow(-1)
	return Rect2i(Vector2i(Arena.COLS if all.position.x == 0 else inside.position.x, inside.position.y), Vector2i(HALL - 1, inside.size.y))

# The middle of the stage in cells, and which way the seats are: 1 or -1 along x.
static func stage_of(all: Rect2i) -> Array:
	var room := hall_of(all)
	var way := 1 if all.position.x == 0 else -1
	return [Vector2(room.position.x + 6.0 if way > 0 else room.end.x - 6.0, room.position.y + room.size.y / 2.0), way]

# What the theme is if the player hasn't chosen another floor.
static func usual_theme(tower: int, floor_number: int) -> Dictionary:
	if floor_number <= 1: # always out of the graveyard
		return THEMES[0]
	if hoisted(tower, floor_number) or floor_number == LIFT:
		return themes_of("crane")[0]
	if on_air(tower, floor_number):
		return THEMES[THEMES.find_custom(func(t: Dictionary) -> bool: return t.wall == "flat")]
	if lives(tower, floor_number):
		return THEMES[THEMES.find_custom(func(t: Dictionary) -> bool: return t.name == "THE BOWELS")]
	if splits(tower, floor_number): # looks like any floor, until the crack comes
		var beside := [floor_number - 1, floor_number + 1].filter(func(n: int) -> bool: return n % Arena.BOSS_EVERY != 0).map(func(n: int) -> String: return usual_theme(tower, n).name) # a boss's floor asks for this one
		return shuffled(themes_of("open"), "%d split" % tower).filter(func(t: Dictionary) -> bool: return t.name not in beside)[0]
	var turn := turn_of(tower, floor_number)
	if floor_number % Arena.BOSS_EVERY == 0:
		return other_theme(tower, floor_number, THEMES.filter(func(t: Dictionary) -> bool: return t.shell != "crane" and not t.has("once")))
	return take_turns(themes_of(turn[0]), turn[1], "%d themes %s" % [tower, turn[0]])

# A theme that neither neighbouring floor has.
static func other_theme(tower: int, floor_number: int, from: Array) -> Dictionary:
	var next_to := [usual_theme(tower, floor_number - 1).name, usual_theme(tower, floor_number + 1).name]
	for t: Dictionary in shuffled(from.duplicate(), "%d/%d theme" % [tower, floor_number]):
		if t.name not in next_to:
			return t
	return from[0]

static func theme(tower: int, floor_number: int) -> Dictionary:
	if floor_number in picked and picked[floor_number].plan in ["crane", "lift"]:
		return themes_of("crane")[0]
	if floor_number in picked:
		return other_theme(tower, floor_number, themes_of(shell(tower, floor_number)))
	return usual_theme(tower, floor_number)

# Which twists of the dead tree are open: the leader says so, and friends hear that.
static func opened() -> Array:
	return grown.filter(func(id: String) -> bool: return id in TWISTS)

static func hears(said: Array) -> void:
	grown.assign(said.filter(func(id: Variant) -> bool: return id is String and id in TWISTS))

# The other floor you could climb to instead: another plan than this one and the next, and a twist.
static func other_way(tower: int, floor_number: int) -> Dictionary:
	if floor_number < 2: # no twist is that early, and a number divided by nothing ends the app on Windows and Linux
		return {}
	var rng := Arena.seeded(hash("%d/%d/other way" % [tower, floor_number]))
	var was: Variant = picked.get(floor_number)
	picked.erase(floor_number)
	var taken_plans := [plan_of(tower, floor_number), plan_of(tower, floor_number + 1), "arena"]
	if was:
		picked[floor_number] = was
	var plans := PLANS.keys().filter(func(k: String) -> bool: return k not in taken_plans and not PLANS[k].has("once") and (k != "crane" or floor_number > HOIST and usual_plan(tower, floor_number - 1) != "crane"))
	if rng.randf() < 0.75: # something else altogether
		plans = plans.filter(func(k: String) -> bool: return PLANS[k].shell != turn_of(tower, floor_number)[0])
	var twists := TWISTS.keys().filter(func(k: String) -> bool: return TWISTS[k].from <= floor_number and (not TWISTS[k].has("grown") or k in grown))
	var plan: String = plans[rng.randi() % plans.size()] if floor_number != first_train(tower) else "railway"
	if plan == "crane": # in the fog the player wouldn't see the floor lean
		twists = twists.filter(func(k: String) -> bool: return k != "blackout")
	return {plan = plan, twist = twists[rng.randi() % twists.size()]}

# Whether the floor hangs from a crane, if the player hasn't chosen another floor.
static func hoisted(tower: int, floor_number: int) -> bool:
	if floor_number <= HOIST + Arena.BOSS_EVERY or floor_number % Arena.BOSS_EVERY == 0 or floor_number in [LIFT - 1, LIFT]: # the lift stands on a building site as well
		return floor_number == HOIST
	var rng := Arena.seeded(hash("%d/%d/hoist" % [tower, floor_number]))
	return turn_of(tower, floor_number)[0] == "open" and rng.randf() < HOISTS

# Whether the next floor hangs over this one on chains (slab.gd): only out in the open, never under a boss's floor, with the crane or on a rig.
static func slabbed(tower: int, floor_number: int) -> bool:
	if floor_number < SLAB or floor_number % Arena.BOSS_EVERY in [0, Arena.BOSS_EVERY - 1] or falls(tower, floor_number) or splits(tower, floor_number) or shell(tower, floor_number) != "open" or plan_of(tower, floor_number) in ["crane", "railway"] or plan_of(tower, floor_number + 1) == "crane":
		return false
	var rng := Arena.seeded(hash("%d/%d/chains" % [tower, floor_number]))
	return has_slab(tower) if floor_number == SLAB else rng.randf() < SLABS

# The floor that breaks away in the middle of the fight (freefall.gd): the first open floor from floor 11 to 14 on, or else the first floor under a roof. So that floor has no job, no worm and
# no other floor on chains. Before that such a floor was so rare that half of all towers had none before floor 22.
static func falls(tower: int, floor_number: int) -> bool:
	return floor_number >= FALLS and floor_number < FALLS + 10 and floor_number == falling_floor(tower)

static func falling_floor(tower: int) -> int:
	var first := FALLS + absi(hash("%d falls" % tower)) % 4
	var under_roof := 0
	for n in range(first, FALLS + 10):
		if n % Arena.BOSS_EVERY in [0, Arena.BOSS_EVERY - 1] or hoisted(tower, n) or hoisted(tower, n + 1) or on_air(tower, n): # nor beside a crane that waits for the next floor
			continue
		var what: String = turn_of(tower, n)[0]
		if what == "open":
			return n
		if what == "inside" and not under_roof:
			under_roof = n
	return under_roof # 0: one tower in forty has no such floor

# The first floor to which the other of the two ways up leads over the tracks of the night train.
static func first_train(tower: int) -> int:
	return 3 + absi(hash("%d train" % tower)) % 2

static func has_slab(tower: int) -> bool:
	return hash("%d slab" % tower) % 2 == 0

# The first floor of this tower under a slab. For the console and the tests.
static func slab_floor(tower: int) -> int:
	var n := SLAB
	while not slabbed(tower, n) and n < 99:
		n += 1
	return n

# The floor that is made of flesh.
static func lives(tower: int, floor_number: int) -> bool:
	if floor_number < ALIVE:
		return false
	if tower not in living:
		var n := ALIVE
		while n % Arena.BOSS_EVERY == 0 or hoisted(tower, n) or falls(tower, n) or on_air(tower, n) or turn_of(tower, n)[0] != "inside":
			n += 1
		living[tower] = n
	return living[tower] == floor_number

# The floor that breaks in two. Never a floor that lies in the open anyway: the slab, the bridge and the falling floor need every open floor.
static func splits(tower: int, floor_number: int) -> bool:
	if floor_number < SPLIT:
		return false
	if tower not in splitting:
		var n := SPLIT
		while n % Arena.BOSS_EVERY == 0 or hoisted(tower, n) or falls(tower, n) or lives(tower, n) or on_air(tower, n) or turn_of(tower, n)[0] == "open":
			n += 1
		splitting[tower] = n
	return splitting[tower] == floor_number

# The strip of cells that breaks away there, two cells wide and as deep as the floor: between the stairs the player came by and the stairs the player leaves by.
static func rift(floor_number: int) -> Rect2i:
	return Rect2i(11 if floor_number & 1 else 5, -99, 2, 199)

# The cell in which the heart of that floor beats, with walls all round.
static func heart(tower: int, floor_number: int) -> Vector2i:
	generate(tower, floor_number)
	return hearts.get(key_of(tower, floor_number), Vector2i.MAX)

# Some floors everybody has to meet, so there's only one way up to such a floor.
static func one_way(floor_number: int, tower := 0) -> bool:
	return floor_number % Arena.BOSS_EVERY == 0 or floor_number in [HOIST, LIFT] or tower > 0 and (lives(tower, floor_number) or splits(tower, floor_number))

# Black Forge is out there while you fight: on the floor before the first boss, and after that boss on every floor (the user, 2026-12-30).
const PRESSES := 6 # from this floor on
static func has_press(floor_number: int) -> bool:
	return floor_number >= PRESSES or floor_number == Arena.BOSS_EVERY - 1 or twist_of(floor_number) == "brutes"

static func twist_of(floor_number: int) -> String:
	return picked[floor_number].twist if floor_number in picked else ""

# The map the floor would have, whichever floor the player has chosen. way: {} for the usual floor.
static func preview(tower: int, floor_number: int, way: Dictionary) -> Dictionary:
	return as_if(floor_number, way, generate.bind(tower, floor_number))

# Does something as if you had chosen this way to a floor, or the usual one.
static func as_if(floor_number: int, way: Dictionary, what: Callable) -> Variant:
	var was: Variant = picked.get(floor_number)
	if way:
		picked[floor_number] = way
	else:
		picked.erase(floor_number)
	var out: Variant = what.call()
	if was:
		picked[floor_number] = was
	else:
		picked.erase(floor_number)
	return out

static func plan_of(tower: int, floor_number: int) -> String:
	return picked[floor_number].plan if floor_number in picked else usual_plan(tower, floor_number)

static func usual_plan(tower: int, floor_number: int) -> String:
	if floor_number % Arena.BOSS_EVERY == 0:
		return "arena"
	if floor_number == 1: # easy to read, for a start
		return "yard"
	if hoisted(tower, floor_number):
		return "crane"
	if floor_number == LIFT:
		return "shaft"
	if lives(tower, floor_number):
		return "bowels"
	if splits(tower, floor_number):
		return "rift"
	var turn := turn_of(tower, floor_number)
	if floor_number == 2: # a corridor full of doors, to begin with
		return "wards"
	if on_air(tower, floor_number):
		return "studio"
	var not_here := ["arena", "crane"] + (["railway"] if floor_number < 2 * Arena.BOSS_EVERY or falls(tower, floor_number) else []) # floor 8 or 9 has the bridge
	return take_turns(PLANS.keys().filter(func(k: String) -> bool: return k not in not_here and not PLANS[k].has("once") and PLANS[k].shell == turn[0]), turn[1], "%d plans %s" % [tower, turn[0]])

static func weather(tower: int, floor_number: int) -> String:
	if floor_number < 3:
		return "clear"
	return theme(tower, floor_number).weather[((floor_number - 1) % Arena.BOSS_EVERY) / 2 % 2]

# Which cells a floor covers, with a ring of nothing around the floor. The stairs never move, but the floor reaches out from the stairs
# in another direction each time.
static func area(tower: int, floor_number: int) -> Rect2i:
	if plan_of(tower, floor_number) == "lift":
		return Lift.DECK.grow(1)
	var rng := Arena.seeded(hash("%d/%d/size" % [tower, floor_number]))
	var plan := plan_of(tower, floor_number)
	var cells := roundi(mini(START + (floor_number - 1) * GROW, MOST) * ROOMY.get(plan, ROOMY.get(PLANS[plan].shell, 1.0)))
	var shape: float = PLANS[plan].wide if rng.randf() < 0.6 or plan == "rift" else 1 / PLANS[plan].wide
	var least := Vector2i(Arena.COLS, Arena.ROWS) # with that ring
	var size := Vector2i(maxi(roundi(sqrt(cells * shape)), least.x - 2), 0)
	size.y = maxi(roundi(float(cells) / size.x), least.y + (9 if plan == "railway" else -2)) # with the tracks, and what lies behind the tracks
	size.x = roundi(float(cells) / size.y) # in case that was too little
	size = (size + Vector2i(2, 2)).max(least)
	if PLANS[plan].shell == "rig": # beside the stairs there has to be a shaft
		size.x = maxi(size.x, least.x + 9)
	if plan == "studio": # the stairs on one side, and the hall on the other side
		size = Vector2i(least.x + HALL, maxi(least.y, 18))
	var from := Vector2i.ZERO
	for i in 2:
		var ends := [maxi(least[i] - size[i], least[i] / 2 - REACH), mini(0, least[i] / 2 + REACH - size[i])]
		from[i] = rng.randi_range(ends[0], ends[1])
		if plan == "islands" or PLANS[plan].shell == "rig": # needs all the room on one side, and not on the side of the landing
			from[i] = ends[rng.randi() % 2 if i == 0 else 1 - floor_number % 2]
		elif plan == "railway" and i == 1:
			from[i] = ends[1 - floor_number % 2]
		elif plan == "studio" and i == 0:
			from[i] = [least.x - size.x, 0][rng.randi() % 2]
		elif plan == "rift" and i == 0: # room on both sides of the crack
			from[i] = ends[floor_number & 1]
		elif plan == "crane": # the same on every side of the hook
			from[i] = (least[i] - size[i]) / 2
		elif i == 0 and floor_number in [LIFT, LIFT + 1]: # both floors end right beside the broken stairs, and there goes the lift
			from[i] = least.x - size.x
	return Rect2i(from, size)

# A map is a dictionary from cell to character, so cells can be below zero.
static func generate(tower: int, floor_number: int) -> Dictionary:
	var key := key_of(tower, floor_number)
	if key in made:
		return made[key]
	finish()
	return made[key] if key in made else make(tower, floor_number)

static func key_of(tower: int, floor_number: int) -> Vector3i:
	return Vector3i(tower, floor_number, PLANS.keys().find(picked[floor_number].plan) + 1 if floor_number in picked else 0) # with the plan, because a floor that breaks away changes twice (freefall.gd)

static func make(tower: int, floor_number: int) -> Dictionary:
	finish()
	return keep(key_of(tower, floor_number), draw(tower, floor_number, area(tower, floor_number), plan_of(tower, floor_number)))

static func keep(key: Vector3i, drawn: Array) -> Dictionary:
	while made.size() > 11:
		var oldest: Vector3i = made.keys()[0]
		for all: Dictionary in [made, roofed, hearts, Rig.laid]:
			all.erase(oldest)
	made[key] = drawn[0]
	Rig.laid[key] = drawn[1]
	roofed[key] = drawn[2]
	hearts[key] = drawn[3]
	return drawn[0]

# Works a map out on another thread, so the map is there when the game asks for the map. Not while that thread is still busy with another map, so ask
# again: Godot fills in how to add or compare things the first time a line runs, and two threads that both fill in the same line crash the game.
static func ahead(tower: int, floor_number: int) -> void:
	var key := key_of(tower, floor_number)
	if drawing and is_free():
		finish()
	if key in made or drawing:
		return
	var answer := []
	var work := draw.bind(tower, floor_number, area(tower, floor_number), plan_of(tower, floor_number))
	drawing[key] = [WorkerThreadPool.add_task(func() -> void: answer.append(work.call()), true), answer]

static func is_free() -> bool:
	return drawing.values().all(func(task: Array) -> bool: return WorkerThreadPool.is_task_completed(task[0]))

static func is_drawn(tower: int, floor_number: int) -> bool:
	ahead(tower, floor_number)
	return key_of(tower, floor_number) in made

# Whatever is still being drawn, now. Leaving while a thread is busy would hang.
static func finish() -> void:
	for key: Vector3i in drawing.keys():
		var task: Array = drawing[key]
		WorkerThreadPool.wait_for_task_completion(task[0])
		drawing.erase(key)
		keep(key, task[1][0])

# On any thread, so the function may use nothing that changes: which cells there are and the plan come from the caller.
# Returns the map, what a rig puts on the map, which cells have a ceiling, and where a heart beats.
static func draw(tower: int, floor_number: int, all: Rect2i, plan: String) -> Array:
	var rng := Arena.seeded(hash("%d/%d" % [tower, floor_number])) # nearby raw seeds give similar numbers
	var laid := {}
	var heart_at := Vector2i.MAX
	var inside := all.grow(-1)
	var map := {}
	for y in range(all.position.y, all.end.y):
		for x in range(all.position.x, all.end.x):
			map[Vector2i(x, y)] = "." if inside.has_point(Vector2i(x, y)) else " "
	if plan == "lift":
		map[inside.get_center()] = "S"
		return [map, laid, {}, Vector2i.MAX]
	match plan:
		"yard", "shaft": yard(rng, map, inside)
		"streets": streets(rng, map, inside)
		"rooms": rooms(rng, map, inside)
		"aisles": aisles(rng, map, inside)
		"maze": maze(rng, map, inside)
		"rings": rings(rng, map, inside)
		"nave": nave(rng, map, inside)
		"islands": islands(rng, map, inside, floor_number)
		"arena": arena(rng, map, inside)
		"crane": deck(rng, map, inside, floor_number)
		"railway": railway(rng, map, inside, floor_number)
		"wards": wards(rng, map, inside)
		"hall": hall(rng, map, inside)
		"studio": studio(rng, map, all)
		"bowels": bowels(rng, map, inside)
		"rift": halves(rng, map, inside, floor_number)
		"gantry", "derrick", "stacks": yard(rng, map, inside)
	var shafts: Array[Rect2i] = []
	if PLANS[plan].shell == "rig":
		shafts = Rig.shafts(rng, map, inside, floor_number, plan)
	elif plan not in ["islands", "crane", "railway", "studio", "bowels", "rift"] and rng.randf() < 0.4: # the same on both sides
		for at: Vector2i in map:
			var other := Vector2i(all.position.x + all.end.x - 1 - at.x, at.y)
			if at.x < other.x:
				map[other] = map[at]
	for s: Dictionary in Arena.STAIRS:
		fill(map, s.cells.grow(1), ".")
	fill(map, landing(floor_number), ".")
	fill(map, lane(floor_number), ".")
	var indoors: bool = PLANS[plan].shell == "inside"
	if floor_number > 1 and plan not in ["islands", "crane", "railway", "studio", "bowels", "rift"] and PLANS[plan].shell != "rig" and rng.randf() < (0.7 if not indoors else 0.25):
		cut_away(rng, map, inside, floor_number)
	if floor_number == 1:
		fill(map, Rect2i(7, Arena.ROWS - 4, 3, 3), ".")
		map[Vector2i(8, Arena.ROWS - 2)] = "P"
	if indoors:
		wall_in(rng, map, floor_number)
	join(map, inside)
	if plan == "rift":
		joins_halves(map, inside, floor_number)
	if plan == "bowels":
		heart_at = walls_up(rng, map, floor_number)
	if indoors:
		hang_doors(rng, map, floor_number)
	elif PLANS[plan].shell == "rig":
		laid = Rig.lay(rng, map, inside, floor_number, plan, shafts)
		join(map, inside)
	bury(rng, map, floor_number, inside if plan == "crane" else Rect2i(), beyond(floor_number, inside) if plan == "railway" else Rect2i(), rift(floor_number).grow(1) if plan == "rift" else Rect2i())
	return [map, laid, roof_of(tower, floor_number, map) if indoors else {}, heart_at]

# Inside, the stairs and the space for the shops are separate rooms, with walls around the rooms and ways out every few metres.
static func wall_in(rng: RandomNumberGenerator, map: Dictionary, floor_number: int) -> void:
	var edge: Array[Vector2i] = []
	for at: Vector2i in map:
		if map[at] != " " and not kept_clear(at, floor_number):
			for x in 3:
				for y in 3:
					if kept_clear(at + Vector2i(x - 1, y - 1), floor_number) and at not in edge:
						edge.append(at)
	for at in edge:
		map[at] = "#"
	var ways_out: Array[Vector2i] = []
	for i in range(edge.size() - 1, 0, -1): # in any order
		var j := rng.randi_range(0, i)
		var kept := edge[i]
		edge[i] = edge[j]
		edge[j] = kept
	for apart: int in [7, 4]:
		for at in edge:
			for way in WAYS:
				if kept_clear(at - way, floor_number) and map.get(at + way, " ") in ".c" and not kept_clear(at + way, floor_number) and ways_out.size() < 9 and ways_out.all(func(o: Vector2i) -> bool: return (o - at).length_squared() >= apart * apart):
					ways_out.append(at)
					map[at] = "."
					map[at + way] = "."
					break

# The cells of an inside floor that have a ceiling: all but the cells over the stairs, and a few places where the ceiling came down long ago.
static func covered(tower: int, floor_number: int) -> Dictionary:
	generate(tower, floor_number)
	return roofed.get(key_of(tower, floor_number), {})

static func roof_of(tower: int, floor_number: int, map: Dictionary) -> Dictionary:
	var all := {}
	var stairs: Rect2i = Arena.stairs_of(floor_number).cells.grow(1)
	for at: Vector2i in map:
		if map[at] != " " and not stairs.has_point(at):
			all[at] = true
	var rng := Arena.seeded(hash("%d/%d/holes" % [tower, floor_number]))
	var open := all.keys().filter(func(at: Vector2i) -> bool: return map[at] not in "#D")
	for i in 3 + all.size() / 130:
		var from: Vector2i = open[rng.randi() % open.size()]
		for x in rng.randi_range(1, 3):
			for y in rng.randi_range(1, 2):
				if map.get(from + Vector2i(x, y), "#") not in "#D":
					all.erase(from + Vector2i(x, y))
	return all

# A door in most of the gaps one cell wide in a wall.
static func hang_doors(rng: RandomNumberGenerator, map: Dictionary, floor_number: int) -> void:
	for at: Vector2i in map:
		if map[at] != "." or kept_clear(at, floor_number) or rng.randf() < 0.15:
			continue
		for way: Vector2i in [Vector2i.UP, Vector2i.LEFT]:
			var side := Vector2i(way.y, way.x)
			var free := func(where: Vector2i) -> bool: return map.get(where, " ") not in "#c D" and (map.get(where + side, " ") != "#" or map.get(where - side, " ") != "#")
			if map.get(at + side, " ") == "#" and map.get(at - side, " ") == "#" and free.call(at + way) and free.call(at - way):
				map[at] = "D"
				break

static func fill(map: Dictionary, where: Rect2i, what: String) -> void:
	for y in range(where.position.y, where.end.y):
		for x in range(where.position.x, where.end.x):
			var was: String = map.get(Vector2i(x, y), " ")
			if was != " ":
				map[Vector2i(x, y)] = what

static func near_stairs(at: Vector2i) -> bool:
	return Arena.STAIRS.any(func(s: Dictionary) -> bool: return s.cells.grow(1).has_point(at))

# Where the coffins come up in front of the stairs once this floor is cleared, with room to walk around behind the coffins.
static func landing(floor_number: int) -> Rect2i:
	return Rect2i(1, 11, 10, 5) if floor_number & 1 else Rect2i(7, 0, 10, 5)

# And in front of the stands beside the stairs, so you can step back and see what's there (the user stood with a wall in the back).
static func lane(floor_number: int) -> Rect2i:
	return Rect2i(5, 4, 3, 8) if floor_number & 1 else Rect2i(10, 4, 3, 8)

static func kept_clear(at: Vector2i, floor_number: int) -> bool:
	return near_stairs(at) or landing(floor_number).has_point(at) or lane(floor_number).has_point(at)

# Opens a way to every place that is walled off. Over a gap that makes a bridge.
static func join(map: Dictionary, inside: Rect2i, from_stairs: Vector2i = Arena.STAIRS[0].cells.position) -> void:
	var reached := {}
	flood(map, reached, from_stairs)
	for start: Vector2i in map:
		if map[start] in "#c /" or start in reached:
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
				if at + way not in from and inside.has_point(at + way) and map[at + way] != "/":
					from[at + way] = at
					queue.append(at + way)
		flood(map, reached, start)

static func flood(map: Dictionary, reached: Dictionary, start: Vector2i) -> void:
	var queue: Array[Vector2i] = [start]
	reached[start] = true
	while queue:
		var at: Vector2i = queue.pop_back()
		for way in WAYS:
			if at + way not in reached and map[at + way] not in "#c /":
				reached[at + way] = true
				queue.append(at + way)

# Graves all over, so there's always one near the player but not too near, and somewhere the one medkit.
# hangs: the floor hangs from chains at the corners, so the corners have to stay clear. most: where three of four graves belong. breaks: what falls down the tower later (rift.gd)
static func bury(rng: RandomNumberGenerator, map: Dictionary, floor_number: int, hangs := Rect2i(), most := Rect2i(), breaks := Rect2i()) -> void:
	var free: Array[Vector2i] = []
	for at: Vector2i in map:
		var corner := mini(at.x - hangs.position.x, hangs.end.x - 1 - at.x) < 3 and mini(at.y - hangs.position.y, hangs.end.y - 1 - at.y) < 3
		if map[at] == "." and not kept_clear(at, floor_number) and not (hangs.has_area() and corner) and not breaks.has_point(at):
			free.append(at)
	var graves: Array[Vector2i] = []
	var want := clampi(free.size() / GRAVES, 8, 20)
	var there: Array[Vector2i] = free.filter(func(at: Vector2i) -> bool: return most.has_point(at))
	for apart: int in [6, 4, 2]:
		for tries in want * 6:
			var from: Array[Vector2i] = there if there and graves.size() % 4 else free
			var at := from[rng.randi_range(0, from.size() - 1)]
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
		fill(map, gap.grow(1), ".") # so the player can walk around the gap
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

# Where things of random lengths go along a line, with gaps between the things: [start, length] of each.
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

# A corridor along the whole length, with rooms on both sides that open to the corridor, and some rooms to the next room.
static func wards(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i) -> void:
	var way := 0 if inside.size.x >= inside.size.y else 1
	var spine := inside
	spine.position[1 - way] = inside.get_center()[1 - way] - 1 + rng.randi_range(-1, 1)
	spine.size[1 - way] = 2
	for k in 2:
		var row := inside
		row.position[1 - way] = inside.position[1 - way] if k == 0 else spine.end[1 - way] + 1
		row.end[1 - way] = spine.position[1 - way] - 1 if k == 0 else inside.end[1 - way]
		row_of_rooms(rng, map, row, way, k == 0)
	for i in spine.size[way] / 7: # crates left standing about in the corridor
		var at := spine.position
		at[way] += rng.randi_range(1, spine.size[way] - 2)
		at[1 - way] += rng.randi() % 2
		map[at] = "c"

# Rooms side by side, 4 to 6 cells long, and a wall with a door for each room along one side of the row (just outside of "row").
static func row_of_rooms(rng: RandomNumberGenerator, map: Dictionary, row: Rect2i, way: int, after: bool) -> void:
	var wall := row
	wall.position[1 - way] = row.end[1 - way] if after else row.position[1 - way] - 1
	wall.size[1 - way] = 1
	fill(map, wall, "#")
	var at := row.position[way]
	while at < row.end[way]:
		var long := rng.randi_range(4, 6)
		if row.end[way] - at - long < 5:
			long = row.end[way] - at
		var room := row
		room.position[way] = at
		room.size[way] = long
		if row.size[1 - way] > 8: # deep enough for a room behind the first
			rooms(rng, map, room)
		else:
			furnish(rng, map, room)
		var door := wall
		door.position[way] = at + rng.randi_range(0, long - 1)
		door.size[way] = 1
		fill(map, door, ".")
		door.position[1 - way] += -1 if after else 1 # nothing right behind the door
		fill(map, door, ".")
		at += long
		if at < row.end[way]:
			room.position[way] = at
			room.size[way] = 1
			fill(map, room, "#")
			if rng.randf() < 0.4:
				room.position[1 - way] += rng.randi_range(0, room.size[1 - way] - 1)
				room.size[1 - way] = 1
				fill(map, room, ".")
			at += 1

# A great hall in the middle, and rooms all around the hall.
static func hall(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i) -> void:
	var middle := inside.grow(-5)
	var deep := 4
	for k in 2:
		row_of_rooms(rng, map, Rect2i(inside.position.x, inside.position.y if k == 0 else inside.end.y - deep, inside.size.x, deep), 0, k == 0)
		row_of_rooms(rng, map, Rect2i(inside.position.x if k == 0 else inside.end.x - deep, inside.position.y + deep + 1, deep, inside.size.y - 2 * deep - 2), 1, k == 0)
	var way := 0 if middle.size.x >= middle.size.y else 1
	for i in range(1, middle.size[way] - 1, 3): # columns, and what's left of the feast between the columns
		for k: int in [1, middle.size[1 - way] - 2]:
			var at := middle.position
			at[way] += i
			at[1 - way] += k
			map[at] = "#"
		if middle.size[1 - way] > 6 and rng.randf() < 0.7:
			var at := middle.position
			at[way] += i + 1
			at[1 - way] += middle.size[1 - way] / 2
			map[at] = "c"

# A round stage in a hall, the seats of the dead audience in a wide arc behind a rope, painted scenery on both sides of the stage, and flight cases by the stairs.
static func studio(rng: RandomNumberGenerator, map: Dictionary, all: Rect2i) -> void:
	var inside := all.grow(-1)
	var room := hall_of(all)
	var middle: Vector2 = stage_of(all)[0]
	var way: int = stage_of(all)[1]
	var gates := room.position.x if way > 0 else room.end.x - 1 # the wall between the hall and the rest
	for y in range(room.position.y, room.end.y):
		map[Vector2i(gates, y)] = "." if absf(y + 0.5 - middle.y) < 1.6 or absf(absf(y + 0.5 - middle.y) - 6.0) < 1.1 else "#"
	for at: Vector2i in map:
		if room.has_point(at) and at.x != gates:
			var off := Vector2(at) + Vector2(0.5, 0.5) - middle
			if absf(Vector2(off.x * way, off.y).angle()) < ARC and off.length() >= SEATS: # nobody walks here, and no window lets an enemy in here
				map[at] = "/" if inside.grow(-1).has_point(at) else "#"
	for side: int in [-1, 1]: # a set for each side: a painted wall with a corner, and what was sat on
		var from := Vector2i(floori(middle.x) - way * rng.randi_range(2, 3), floori(middle.y) + side * 5)
		for k in 4:
			map[from + Vector2i(way * k, 0)] = "#"
		map[from + Vector2i(0, side)] = "#"
		map[from + Vector2i(way * rng.randi_range(1, 2), -side)] = "c"
	var rest := Rect2i(1 if way > 0 else 0, inside.position.y, Arena.COLS - 2, inside.size.y)
	for k in 9:
		var at := rest.position + Vector2i(rng.randi_range(0, rest.size.x - 3), rng.randi_range(0, rest.size.y - 2))
		if k < 4:
			fill(map, Rect2i(at, Vector2i(3, 1) if rng.randf() < 0.5 else Vector2i(1, 2)), "#")
		else:
			map[at] = "c"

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
			door.size[1 - way] = 1 if rng.randf() < 0.75 else 2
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
			if what == "#" and rng.randf() < 0.3: # something left at the end of the row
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
	var way := 1 if inside.size.x < inside.size.y else 0 # the nave runs along the long side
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

# Chambers that grew: each cell belongs to the nearest middle, and walls stand where two chambers meet. From most chambers a throat leads to the next.
static func bowels(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i) -> void:
	var middles: Array[Vector2] = []
	for y in range(inside.position.y, inside.end.y - 2, 7):
		for x in range(inside.position.x, inside.end.x - 2, 7):
			middles.append(Vector2(x + rng.randf_range(1.2, 5.8), y + rng.randf_range(1.2, 5.8)))
	var whose := {}
	for at in Arena.cells_of(inside):
		var near := INF
		for i in middles.size():
			var far := middles[i].distance_squared_to(at)
			if far < near:
				near = far
				whose[at] = i
	for at: Vector2i in whose:
		if [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE].any(func(to: Vector2i) -> bool: return whose.get(at + to, whose[at]) != whose[at]):
			map[at] = "#"
	var throats := {} # two chambers: where a way through is one cell long
	for at: Vector2i in whose:
		for way: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var side := Vector2i(way.y, way.x)
			if map[at] == "#" and map[at + way] == "." and map[at - way] == "." and map[at + side] == "#" and map[at - side] == "#":
				throats.get_or_add(Vector2i(whose[at - way], whose[at + way]), []).append(at)
	for two: Vector2i in throats:
		var all: Array = throats[two]
		if rng.randf() < 0.85:
			map[all[rng.randi() % all.size()]] = "."
	for middle in middles: # what grew in a chamber: organs, or a column
		var at := Vector2i(middle.floor())
		var by := at + WAYS[rng.randi() % 4]
		var kind := rng.randi() % 5
		for c: Vector2i in [[at], [at, by], [at, by], [by], []][kind]:
			if inside.has_point(c):
				map[c] = "#" if kind == 0 else "c"

# Open ground with cover, and nothing on the strip that breaks away or beside the strip: there everybody runs up to jump.
static func halves(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i, floor_number: int) -> void:
	yard(rng, map, inside)
	fill(map, rift(floor_number).grow(1), ".")

# Every place has to be reached without the strip.
static func joins_halves(map: Dictionary, inside: Rect2i, floor_number: int) -> void:
	var strip := rift(floor_number)
	var half := map.duplicate()
	fill(half, strip, " ")
	for side: Rect2i in [Rect2i(inside.position, Vector2i(strip.position.x - inside.position.x, inside.size.y)), Rect2i(strip.end.x, inside.position.y, inside.end.x - strip.end.x, inside.size.y)]:
		join(half, side, STAIRS_IN[int(side.position.x > strip.position.x)])
		for at in Arena.cells_of(side):
			map[at] = half[at]

# Three by three cells of wall for the heart, far from the stairs, where most of that was wall before. Every other place can still be reached.
static func walls_up(rng: RandomNumberGenerator, map: Dictionary, floor_number: int) -> Vector2i:
	var good := []
	for at: Vector2i in map:
		var ring := Arena.cells_of(Rect2i(at - Vector2i.ONE, Vector2i(3, 3)))
		if ring.any(func(c: Vector2i) -> bool: return map.get(c, " ") == " " or kept_clear(c, floor_number)):
			continue
		var full := ring.filter(func(c: Vector2i) -> bool: return map[c] == "#").size()
		good.append([full * 1.5 + minf(Vector2(at - Arena.stairs_of(floor_number).cells.get_center()).length(), 14) * 0.6 + rng.randf() * 2, at])
	good.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for g: Array in good:
		var tries := map.duplicate()
		fill(tries, Rect2i(g[1] - Vector2i.ONE, Vector2i(3, 3)), "#")
		var reached := {}
		flood(tries, reached, Arena.STAIRS[0].cells.position)
		if WAYS.filter(func(way: Vector2i) -> bool: return g[1] + way * 2 in reached).size() < 2 or tries.keys().any(func(c: Vector2i) -> bool: return tries[c] not in "#c " and c not in reached):
			continue
		fill(map, Rect2i(g[1] - Vector2i.ONE, Vector2i(3, 3)), "#")
		return g[1]
	return Vector2i.MAX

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

# What hangs from a crane has to be easy to see across: girders in piles, two or three containers, and nothing else.
static func deck(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i, floor_number: int) -> void:
	var put: Array[Rect2i] = []
	for i in 11:
		for tries in 30:
			var size := Vector2i(2, 1) if i < 3 else Vector2i(rng.randi_range(2, 3), 1)
			if rng.randf() < 0.5:
				size = Vector2i(size.y, size.x)
			var from := inside.position + Vector2i(rng.randi_range(2, inside.size.x - size.x - 2), rng.randi_range(2, inside.size.y - size.y - 2))
			var here := Rect2i(from, size)
			var off := Vector2(from) + Vector2(size) / 2 - Vector2(inside.get_center())
			if i < 3 and absf(absf(off.x) * 2 / inside.size.x - absf(off.y) * 2 / inside.size.y) < 0.4: # the player sees from one corner to the other: all the zombies go that way
				continue
			if put.any(func(r: Rect2i) -> bool: return r.grow(2).intersects(here)) or range(size.x * size.y).any(func(k: int) -> bool: return kept_clear(from + Vector2i(k % size.x, k / size.x), floor_number)):
				continue
			put.append(here)
			fill(map, here, "#" if i < 3 else "c")
			break

# The rows that the tracks take, on the side away from the landing. That far from the middle of the tower an avenue runs between the skyscrapers (city.gd), so the
# tracks go on out there, and the player sees the train come from half a kilometre away.
static func tracks(floor_number: int) -> Rect2i:
	return Rect2i(-60, -4 if floor_number & 1 else Arena.ROWS + 2, 120, 2)

# The part of the floor on the other side of the tracks. Most graves are there, so the crowd has to come across.
static func beyond(floor_number: int, inside: Rect2i) -> Rect2i:
	var rails := tracks(floor_number)
	var on := inside
	if floor_number & 1:
		on.end.y = rails.position.y
	else:
		on.position.y = rails.end.y
		on.end.y = inside.end.y
	return on

# Goods on both sides of the tracks: long piles and containers beside the tracks, with a way across every few metres, and open ground right at the rails.
static func railway(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i, floor_number: int) -> void:
	yard(rng, map, inside)
	var rails := tracks(floor_number).intersection(inside)
	fill(map, rails.grow_individual(0, 1, 0, 1), ".")
	for side: int in [rails.position.y - 2, rails.end.y + 1]:
		fill(map, Rect2i(rails.position.x, side, rails.size.x, 1), ".")
		for piece: Array in cuts(rng, rails.position.x + rng.randi_range(1, 3), rails.end.x - 1, 2, 4, 3):
			fill(map, Rect2i(piece[0], side, piece[1], 1), "#" if rng.randf() < 0.45 else "c")
	fill(map, rails, "T")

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
