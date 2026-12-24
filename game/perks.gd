extends RefCounted
# Every upgrade a coffin can hold. Those without a build help anybody. The rest belong to one, and feed each other: they
# should change what you do, not only make a number bigger. What each does is where it happens: search for its id in quotes.

const ALL := {
	skull = {name = "THICK SKULL", what = "75 more health", build = "", color = "e8e0c8"},
	hands = {name = "QUICK HANDS", what = "reload twice as fast", build = "", color = "e8e0c8"},
	feet = {name = "FAST FEET", what = "20% faster, and sprint for longer", build = "", color = "e8e0c8"},
	wind = {name = "SECOND WIND", what = "get back up once", build = "", color = "e8e0c8"},
	deep = {name = "DEEP POCKETS", what = "magazines hold half as much again", build = "", color = "e8e0c8"},
	goods = {name = "GRAVE GOODS", what = "half as much money again", build = "", color = "e8e0c8"},
	# The Evictor: get them off your roof.
	heavy = {name = "HEAVY HANDS", what = "every fifth hit throws a zombie", build = "evictor", color = "ffb040"},
	dominoes = {name = "DOMINOES", what = "thrown zombies take others with them", build = "evictor", color = "ffb040"},
	evict = {name = "EVICTION BONUS", what = "$300 and 15 health for each one off the roof", build = "evictor", color = "ffb040"},
	boots = {name = "STEEL TOES", what = "sprint into zombies to send them flying", build = "evictor", color = "ffb040"},
	# The Butcher: in pieces, please.
	saw = {name = "BONE SAW", what = "arms and legs come off twice as easily, and it kills", build = "butcher", color = "ff4a4a"},
	drinker = {name = "BLOOD DRINKER", what = "every limb they lose heals you", build = "butcher", color = "ff4a4a"},
	splash = {name = "SPLASH ZONE", what = "crawlers explode when they die", build = "butcher", color = "ff4a4a"},
	# The Undertaker: one shot each.
	kin = {name = "NEXT OF KIN", what = "a deadly headshot jumps to the nearest zombie", build = "undertaker", color = "b06bff"},
	steady = {name = "STEADY HANDS", what = "headshots cost no ammo", build = "undertaker", color = "b06bff"},
	words = {name = "LAST WORDS", what = "the last round in a magazine hits four times as hard", build = "undertaker", color = "b06bff"},
	# Cold Storage: keep them on ice.
	frost = {name = "COLD HANDS", what = "your shots slowly freeze them solid", build = "cold", color = "7adfff"},
	shards = {name = "SHARDS", what = "frozen zombies burst twice as wide and chill the rest", build = "cold", color = "7adfff"},
}
const LEANING := 1.3 # how much likelier each upgrade of a build makes the others

# What hangs in the coffin: boxes as [where, size, colour, turn around z].
const SIGNS := {
	"" = [[Vector3(0, 0, 0), Vector3(0.12, 0.44, 0.1), "e8e0c8", 0.0], [Vector3(0, 0.08, 0), Vector3(0.36, 0.12, 0.1), "e8e0c8", 0.0]], # a cross
	evictor = [[Vector3(-0.04, 0.08, 0), Vector3(0.18, 0.34, 0.16), "8a5a2a", 0.0], [Vector3(0.05, -0.12, 0), Vector3(0.36, 0.14, 0.17), "8a5a2a", 0.0], [Vector3(0.18, -0.12, 0), Vector3(0.12, 0.15, 0.18), "c8c8c8", 0.0]], # a boot
	butcher = [[Vector3(0.04, 0.08, 0), Vector3(0.36, 0.22, 0.04), "d8dce0", 0.0], [Vector3(0.04, -0.01, 0), Vector3(0.36, 0.05, 0.03), "b01818", 0.0], [Vector3(-0.1, -0.16, 0), Vector3(0.07, 0.26, 0.07), "4a2c18", 0.0]], # a cleaver
	undertaker = [[Vector3(0, 0.07, 0), Vector3(0.32, 0.28, 0.26), "e8e0c8", 0.0], [Vector3(0, -0.13, 0.02), Vector3(0.22, 0.12, 0.2), "e8e0c8", 0.0], [Vector3(-0.08, 0.06, 0.12), Vector3(0.08, 0.09, 0.05), "0a0705", 0.0], [Vector3(0.08, 0.06, 0.12), Vector3(0.08, 0.09, 0.05), "0a0705", 0.0]], # a skull
	cold = [[Vector3(0, 0, 0), Vector3(0.09, 0.5, 0.09), "a8f0ff", 0.0], [Vector3(0, 0, 0), Vector3(0.09, 0.5, 0.09), "a8f0ff", 1.047], [Vector3(0, 0, 0), Vector3(0.09, 0.5, 0.09), "a8f0ff", 2.094]], # a snowflake
}

# Which upgrades the coffins hold: none you have, no two of one build, and more of what you've started on.
static func deal(owned: Array, many: int, rng: RandomNumberGenerator) -> Array[String]:
	var dealt: Array[String] = []
	var started := {}
	for id: String in owned:
		started[ALL[id].build] = started.get(ALL[id].build, 0) + 1
	while dealt.size() < many:
		var pool := ALL.keys().filter(func(id: String) -> bool: return id not in owned and id not in dealt)
		var other := pool.filter(func(id: String) -> bool:
			return ALL[id].build == "" or not dealt.any(func(d: String) -> bool: return ALL[d].build == ALL[id].build))
		if other:
			pool = other
		if not pool:
			break
		var chances := pool.map(func(id: String) -> float: return 1 + (LEANING * started.get(ALL[id].build, 0) if ALL[id].build else 0.0))
		dealt.append(pool[rng.rand_weighted(PackedFloat32Array(chances))])
	return dealt
