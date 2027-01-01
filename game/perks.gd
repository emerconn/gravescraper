extends RefCounted
# Every upgrade there is. Upgrades with a price are sodas from the machine (soda.gd), and coffins hold the rest. Upgrades without a build help anybody. The rest belong to one build, and feed other upgrades of that build: the upgrades
# should change what the player does, not only make a number bigger. What each upgrade does is where the effect happens: search for the upgrade's id in quotes.

const Nails := preload("res://game/nails.gd")
const ALL := {
	skull = {name = "THICK SKULL", what = "75 more health", build = "", color = "ff5a4a", price = 2500},
	hands = {name = "QUICK HANDS", what = "reload twice as fast", build = "", color = "ffc83a", price = 2000},
	feet = {name = "FAST FEET", what = "20% faster, and longer sprints", build = "", color = "5dff8f", price = 1500},
	grip = {name = "DEAD MAN'S GRIP", what = "dying: hold on longer, wake up stronger", build = "", color = "6ab8ff", price = 3000},
	deep = {name = "DEEP POCKETS", what = "50% bigger magazines", build = "", color = "e8e0c8"},
	goods = {name = "GRAVE GOODS", what = "50% more money", build = "", color = "e8e0c8"},
	rob = {name = "GRAVE ROBBER", what = "1 in 5 kills puts rounds in your gun", build = "", color = "e8e0c8"},
	# The Evictor: get enemies off the player's roof.
	heavy = {name = "HEAVY HANDS", what = "every fifth hit throws a zombie", build = "evictor", color = "ffb040"},
	dominoes = {name = "DOMINOES", what = "thrown zombies throw the next", build = "evictor", color = "ffb040"},
	evict = {name = "EVICTION BONUS", what = "off the roof: $150 and 15 health", build = "evictor", color = "ffb040"},
	boots = {name = "STEEL TOES", what = "sprint to send zombies flying", build = "evictor", color = "ffb040"},
	dance = {name = "LAST DANCE", what = "each dodge hurls enemies away", build = "evictor", color = "ffb040"},
	# The Butcher: in pieces, please.
	saw = {name = "BONE SAW", what = "limbs come off twice as easily", build = "butcher", color = "ff4a4a"},
	drinker = {name = "BLOOD DRINKER", what = "heals you for every limb you shoot off", build = "butcher", color = "ff4a4a"},
	splash = {name = "SPLASH ZONE", what = "crawlers explode when killed", build = "butcher", color = "ff4a4a"},
	# The Undertaker: one shot each.
	kin = {name = "NEXT OF KIN", what = "1 in 5 headshot kills goes on to others", build = "undertaker", color = "b06bff"},
	steady = {name = "STEADY HANDS", what = "1 in 5 headshots costs no ammo", build = "undertaker", color = "b06bff"},
	words = {name = "LAST WORDS", what = "the last round does 4x the damage", build = "undertaker", color = "b06bff"},
	# Cold Storage: keep enemies on ice.
	frost = {name = "COLD HANDS", what = "your shots slowly freeze enemies", build = "cold", color = "7adfff"},
	shards = {name = "SHARDS", what = "frozen enemies burst wide and chill", build = "cold", color = "7adfff"},
	# The upgrades here belong to two builds, and are worth most to a player who has some of both.
	punt = {name = "PUNT", what = "V kicks crawlers off the roof", build = "evictor", also = "butcher", color = "ff8a3a"},
	curling = {name = "CURLING", what = "V slides frozen enemies into others", build = "evictor", also = "cold", color = "b8d8a8"},
	sendoff = {name = "SEND-OFF", what = "1 in 5 headshot kills hurls the body", build = "undertaker", also = "evictor", color = "e07ac0"},
	chill = {name = "COLD CASE", what = "1 in 5 headshot kills freezes others", build = "undertaker", also = "cold", color = "8a9aff"},
	trophies = {name = "TROPHY HUNTER", what = "+5% damage a head, until hurt", build = "butcher", also = "undertaker", color = "e05ac8"},
	locker = {name = "MEAT LOCKER", what = "cold enemies lose a limb every hit", build = "cold", also = "butcher", color = "ff9ab0"},
	# Only in the coffins once the player has nailed the upgrade to the dead tree (nails.gd). What each does is in knacks.gd.
	slam = {name = "HARD LANDING", what = "jump off something: enemies near fall", build = "evictor", color = "ffb040", grown = true},
	chute = {name = "GOLDEN PARACHUTE", what = "each enemy off the roof loads your gun", build = "evictor", also = "undertaker", color = "e07ac0", grown = true},
	missile = {name = "MEAT MISSILE", what = "crawlers you throw explode on landing", build = "evictor", also = "butcher", color = "ff8a3a", grown = true},
	penalty = {name = "PENALTY KICK", what = "V shoots loose limbs at enemies", build = "butcher", color = "ff4a4a", grown = true},
	trip = {name = "TRIP HAZARD", what = "limbs you shoot off trip an enemy", build = "butcher", also = "evictor", color = "ff8a3a", grown = true},
	silence = {name = "MOMENT OF SILENCE", what = "stand 2 seconds: the next shot does 3x", build = "undertaker", color = "b06bff", grown = true},
	rites = {name = "LAST RITES", what = "a kill with the last round loads your gun", build = "undertaker", color = "b06bff", grown = true},
	shoulder = {name = "COLD SHOULDER", what = "an enemy that hits you freezes", build = "cold", color = "7adfff", grown = true},
	ice = {name = "THIN ICE", what = "each dodge leaves ice, and enemies slip", build = "cold", color = "7adfff", grown = true},
	pick = {name = "ICE PICK", what = "cold heads cost no ammo", build = "cold", also = "undertaker", color = "8a9aff", grown = true},
}
const LUCK := 0.2 # how often a perk gives you ammo back, and how often NEXT OF KIN, SEND-OFF and COLD CASE do something to others. Always was too much: you never ran out (the user)
const LEANING := 1.3 # how much likelier each upgrade of a build makes the others

# What hangs in the coffin: boxes as [where, size, colour, turn around z].
const SIGNS := {
	"" = [[Vector3(0, 0, 0), Vector3(0.12, 0.44, 0.1), "e8e0c8", 0.0], [Vector3(0, 0.08, 0), Vector3(0.36, 0.12, 0.1), "e8e0c8", 0.0]], # a cross
	evictor = [[Vector3(-0.04, 0.08, 0), Vector3(0.18, 0.34, 0.16), "8a5a2a", 0.0], [Vector3(0.05, -0.12, 0), Vector3(0.36, 0.14, 0.17), "8a5a2a", 0.0], [Vector3(0.18, -0.12, 0), Vector3(0.12, 0.15, 0.18), "c8c8c8", 0.0], [Vector3(-0.08, -0.22, 0), Vector3(0.11, 0.08, 0.17), "3a2818", 0.0], [Vector3(0.14, -0.21, 0), Vector3(0.2, 0.05, 0.17), "3a2818", 0.0]], # a boot
	butcher = [[Vector3(0.04, 0.08, 0), Vector3(0.36, 0.22, 0.04), "d8dce0", 0.0], [Vector3(0.04, -0.01, 0), Vector3(0.36, 0.05, 0.03), "b01818", 0.0], [Vector3(-0.1, -0.16, 0), Vector3(0.07, 0.26, 0.07), "4a2c18", 0.0]], # a cleaver
	undertaker = [[Vector3(0, 0.07, 0), Vector3(0.32, 0.28, 0.26), "e8e0c8", 0.0], [Vector3(0, -0.13, 0.02), Vector3(0.22, 0.12, 0.2), "e8e0c8", 0.0], [Vector3(-0.08, 0.06, 0.12), Vector3(0.08, 0.09, 0.05), "0a0705", 0.0], [Vector3(0.08, 0.06, 0.12), Vector3(0.08, 0.09, 0.05), "0a0705", 0.0]], # a skull
	cold = [[Vector3(0, 0, 0), Vector3(0.09, 0.5, 0.09), "58ccff", 0.0], [Vector3(0, 0, 0), Vector3(0.09, 0.5, 0.09), "58ccff", 1.047], [Vector3(0, 0, 0), Vector3(0.09, 0.5, 0.09), "58ccff", 2.094]], # a snowflake
}

static func builds(id: String) -> Array:
	return [ALL[id].build, ALL[id].get("also", "")].filter(func(build: String) -> bool: return build != "")

# Which upgrades the coffins hold: none you have, no two of one build, and more of what you've started on.
static func deal(owned: Array, many: int, rng: RandomNumberGenerator) -> Array[String]:
	var dealt: Array[String] = []
	var started := {}
	for id: String in owned:
		for build in builds(id):
			started[build] = started.get(build, 0) + 1
	while dealt.size() < many:
		var pool := ALL.keys().filter(func(id: String) -> bool: return id not in owned and id not in dealt and not ALL[id].has("price") and (not ALL[id].has("grown") or Nails.has(id)))
		var other := pool.filter(func(id: String) -> bool:
			return ALL[id].build == "" or not dealt.any(func(d: String) -> bool: return ALL[d].build == ALL[id].build))
		if other:
			pool = other
		if not pool:
			break
		var chances := pool.map(func(id: String) -> float: return builds(id).reduce(func(sum: float, build: String) -> float: return sum + LEANING * started.get(build, 0), 1.0))
		dealt.append(pool[rng.rand_weighted(PackedFloat32Array(chances))])
	return dealt
