extends RefCounted
# What lasts from one climb to the next: the coffin nails that every death brings, what the player has nailed to the dead tree with the nails, and a
# gravestone for each climb. yew.gd is the place in the cemetery where the player sees and buys all of that.
#
# The tree gives more to choose from and hardly any strength: new upgrades for the coffins (perks.gd, `grown`), new twists for the choice between two floors
# (floors.gd, `grown`), deeper sodas, more to do with a gargoyle's wings (wings.gd) and with what the player carries on 3 and 4 (kit.gd), and kits that start a climb in another way, for a price. Everything that was in the game before the tree is open from the
# first climb. What the new upgrades do is in knacks.gd.
# With friends every player has a tree alone. Coffins, sodas and kits belong to one player anyway, and the twists are the leader's (Floors.grown).

const Arena := preload("res://game/arena.gd")
const Perks := preload("res://game/perks.gd")
const Floors := preload("res://game/floors.gd")
const Guns := preload("res://game/guns.gd")
const Settings := preload("res://game/settings.gd")
const Epitaph := preload("res://game/epitaph.gd")

const FILE := "user://graveyard.cfg"
const STONES := 40 # gravestones the file keeps
const HEIR_PRICE := 950 # what floor 1 asks at most for the gun the player died with: as much as the mystery box
const FRAIL := 25 # health that some kits cost
# What a climb pays, in nails. Floor 1 alone pays nothing, so nobody gets rich by dying there again and again.
const PAYS := {floor = 1, record = 2, job = 1, boss = 3, out = 5, first = 2}

# The branches of the tree, from left to right as the player sees the tree, with the colour of each.
const BRANCHES := {
	kits = {name = "KITS", color = "e0b46a"},
	butcher = {name = "THE BUTCHER", color = "ff4a4a"},
	evictor = {name = "THE EVICTOR", color = "ffb040"},
	coffins = {name = "COFFINS", color = "e8e0c8"},
	undertaker = {name = "THE UNDERTAKER", color = "b06bff"},
	cold = {name = "COLD STORAGE", color = "7adfff"},
	guns = {name = "GUNS", color = "c8d0d8"},
	sodas = {name = "SODAS", color = "ff8a5a"},
	ways = {name = "WAYS UP", color = "a8e05a"},
	wings = {name = "WINGS", color = "e0785a"},
	pockets = {name = "POCKETS", color = "6ad0c0"},
}
# Everything that hangs on the tree. on: which branch. price: in nails. after: what has to hang there first. Upgrades and twists have the name in the script of each.
const ALL := {
	digger = {on = "kits", price = 2, name = "GRAVEDIGGER", what = "start with a sawed-off, but with 25 less health"},
	bearer = {on = "kits", price = 3, name = "PALLBEARER", what = "start with a drone and the zipline hook, but floor 1 pays nothing"},
	barman = {on = "kits", price = 4, name = "BARTENDER", what = "start with QUICK HANDS, but sodas cost half as much again"},
	hanged = {on = "kits", price = 4, name = "THE HANGED MAN", what = "start with HANGMAN'S ROPE, and with no other gun"},
	will = {on = "kits", price = 6, name = "LAST WILL", what = "start with an upgrade of the last climb, but with 25 less health"},
	penalty = {on = "butcher", price = 3},
	trip = {on = "butcher", price = 4, after = "penalty"},
	arms = {on = "butcher", price = 7, after = "trip", name = "TWO ARMS", what = "a second brute's arm goes on your right arm: no gun, two fists, and a slam with both"},
	slam = {on = "evictor", price = 3},
	chute = {on = "evictor", price = 4, after = "slam"},
	missile = {on = "evictor", price = 5, after = "slam"},
	shovel = {on = "coffins", price = 3, name = "FREE SHOVEL", what = "the first DIG AGAIN on each floor is free"},
	peace = {on = "coffins", price = 4, after = "shovel", name = "REST IN PEACE", what = "an upgrade you turn down stays buried for the climb"},
	fourth = {on = "coffins", price = 7, after = "peace", name = "FOURTH COFFIN", what = "four coffins to choose from"},
	silence = {on = "undertaker", price = 3},
	rites = {on = "undertaker", price = 4, after = "silence"},
	shoulder = {on = "cold", price = 3},
	ice = {on = "cold", price = 4, after = "shoulder"},
	pick = {on = "cold", price = 5, after = "shoulder"},
	heir = {on = "guns", price = 3, name = "HEIRLOOM", what = "floor 1 sells the gun you died with"},
	trade = {on = "guns", price = 4, after = "heir", name = "TRADE-IN", what = "the gun you give up pays half of what a new one costs there"},
	surprise = {on = "guns", price = 5, after = "heir", name = "SURPRISE INSIDE", what = "each gun you buy comes with a special part"},
	breather = {on = "sodas", price = 3, name = "RUNNER'S HIGH", what = "with FAST FEET, each kill gives you breath"},
	stubborn = {on = "sodas", price = 4, after = "breather", name = "STUBBORN", what = "with THICK SKULL, you heal slowly up to 50"},
	sleight = {on = "sodas", price = 4, after = "breather", name = "SLEIGHT OF HAND", what = "with QUICK HANDS, the gun you put away reloads alone"},
	happy = {on = "sodas", price = 4, name = "HAPPY HOUR", what = "the first can of each climb is free"},
	encore = {on = "sodas", price = 6, after = "happy", name = "ENCORE", what = "DEAD MAN'S GRIP works twice, and the first time you keep every soda"},
	march = {on = "ways", price = 3},
	charity = {on = "ways", price = 4, after = "march"},
	glass = {on = "ways", price = 5, after = "march"},
	gas = {on = "ways", price = 6, after = "charity"},
	flap = {on = "wings", price = 3, name = "SECOND WIND", what = "with a gargoyle's wings: SPACE in the air beats the wings once more, and you rise"},
	flap2 = {on = "wings", price = 5, after = "flap", name = "THIRD WIND", what = "with a gargoyle's wings: two more beats in each flight, not one"},
	dive = {on = "wings", price = 4, after = "flap", name = "FALLEN ANGEL", what = "with a gargoyle's wings: C in the air tucks the wings in, and you slam the floor"},
	battery = {on = "pockets", price = 2, name = "SPARE BATTERY", what = "the GUN DRONE flies half as long again"},
	bombs = {on = "pockets", price = 5, after = "battery", name = "BOMB BAY", what = "the GUN DRONE also drops grenades on the thickest crowd"},
	powder = {on = "pockets", price = 3, name = "MORE POWDER", what = "the KAMIKAZE DRONE goes off in a bigger bang, a third wider"},
	hydra = {on = "pockets", price = 5, after = "powder", name = "HYDRA", what = "up there the KAMIKAZE DRONE splits into three, and each drone takes a crowd"},
	deeper = {on = "pockets", price = 3, name = "DEEPER GRAVE", what = "the BOTTOMLESS GRAVE stays open longer, and pulls from further away"},
	spines = {on = "pockets", price = 5, after = "deeper", name = "BONES TO SPARE", what = "the BOTTOMLESS GRAVE spits the bones of the dead through the enemies who are left"},
	verdict = {on = "pockets", price = 4, name = "HARSH VERDICT", what = "the pillar of JUDGEMENT is half as wide again"},
	second = {on = "pockets", price = 6, after = "verdict", name = "SECOND PILLAR", what = "with JUDGEMENT a second, thinner pillar hunts enemies alone"},
	plate = {on = "pockets", price = 3, name = "THICK PLATE", what = "the IRON COFFIN wears more iron, and takes half as much again"},
	steam = {on = "pockets", price = 5, after = "plate", name = "BOILING OVER", what = "with enemies all around, the IRON COFFIN blows hot steam and throws every enemy off"},
	claw = {on = "pockets", price = 3, name = "SPARE CLAW", what = "the ZIPLINE HOOK works twice"},
	comet = {on = "pockets", price = 5, after = "claw", name = "LIKE A COMET", what = "the ZIPLINE HOOK throws you higher, and where you land, enemies fly"},
	pods = {on = "pockets", price = 4, name = "FULL PODS", what = "the APACHE fires twice as many rockets"},
	gunner = {on = "pockets", price = 6, after = "pods", name = "DOOR GUNNER", what = "a dead gunner in the APACHE's door shoots at a second enemy"},
	gust = {on = "wings", price = 5, after = "dive", name = "FOUL WIND", what = "with a gargoyle's wings: keep V down, and one beat blows all enemies near you away"},
}
const KITS := ["digger", "bearer", "barman", "hanged", "will"]

static var path := FILE # the suite has a separate file
static var file := ConfigFile.new()
static var nails := 0 # to spend
static var open: Array[String] = [] # what hangs on the tree
static var kit := "" # which kit the next climb starts with
static var deepest := 0 # the highest floor of all climbs
static var stones: Array = [] # of each climb: [floor, best shot, death, best moment, nails, whether the player got out], the last climb at the end
static var gun := "" # what the player died with, for the HEIRLOOM
static var perk := "" # and an upgrade of that climb, for the LAST WILL
static var real := false # whether anything is saved: never for tests, pictures and things to try
static var tries := false # the console has changed the tree, so nothing is saved until the app starts again
# This climb:
static var helped := false # the console has helped, so the climb brings nothing
static var since := 0 # the floor the player came in on: a friend who joins later isn't paid for the floors before
static var buried: Array[String] = [] # upgrades the player has turned down (REST IN PEACE)
static var drunk := false # the free can of the HAPPY HOUR is gone
static var gain: Array = [] # what the climb has brought: [what for, how many nails]
static var over := false

# A new game. Before anything asks what is open.
static func begins(arena: Node3D) -> void:
	helped = false
	since = 0
	buried.clear()
	drunk = false
	gain = []
	over = false
	if arena.Trials.helps():
		tries = false
	if not tries:
		real = not arena.Trials.helps() and (path != FILE or arena.need_mouse and DisplayServer.get_name() != "headless")
		reads()
	Floors.grown.assign(open)

# Whatever is broken in the file counts as missing.
static func reads() -> void:
	file.clear()
	if real:
		Settings.mends(path)
		file.load(path)
	var said := func(key: String, start: Variant) -> Variant:
		var v: Variant = file.get_value("tree", key, start)
		return v if typeof(v) == typeof(start) else start
	nails = maxi(said.call("nails", 0), 0)
	deepest = maxi(said.call("deepest", 0), 0)
	kit = said.call("kit", "")
	gun = said.call("gun", "")
	perk = said.call("perk", "")
	open.assign(said.call("open", []).filter(func(id: Variant) -> bool: return id is String and id in ALL))
	stones = said.call("stones", []).filter(func(s: Variant) -> bool: return s is Array and s.size() == 6 and s[0] is int and s[1] is int and s[2] is int and s[3] is String and s[4] is int and s[5] is bool)
	if kit not in open:
		kit = ""

static func saves() -> void:
	if not real:
		return
	for key: String in ["nails", "deepest", "kit", "gun", "perk", "open", "stones"]:
		file.set_value("tree", key, {nails = nails, deepest = deepest, kit = kit, gun = gun, perk = perk, open = open, stones = stones}[key])
	Settings.saves(file, path)

# --- The tree ---

static func has(id: String) -> bool:
	return id in open

static func name_of(id: String) -> String:
	return about(id).name

static func what_of(id: String) -> String:
	var of := about(id)
	return of.what if of.has("what") else "a floor to choose: %s, but %s" % [of.bad, of.good]

static func about(id: String) -> Dictionary:
	return ALL[id] if ALL[id].has("name") else Perks.ALL[id] if id in Perks.ALL else Floors.TWISTS[id]

# Whether the branch is grown that far.
static func in_reach(id: String) -> bool:
	return not ALL[id].has("after") or has(ALL[id].after)

static func can_buy(id: String) -> bool:
	return not has(id) and in_reach(id) and nails >= ALL[id].price

static func buys(id: String) -> bool:
	if not can_buy(id):
		return false
	nails -= ALL[id].price
	open.append(id)
	if id in Floors.TWISTS and since == 0: # in the middle of a climb the leader's twists stay
		Floors.grown.append(id)
	saves()
	return true

static func starts_over() -> void:
	nails = 0
	deepest = 0
	kit = ""
	gun = ""
	perk = ""
	open.clear()
	stones.clear()
	saves()

# --- The end of a climb ---

# The player is dead, has got out, or leaves the game in the middle of a climb.
static func ends(arena: Node3D) -> void:
	if over or arena.wave < 1 or helped and real:
		return
	over = true
	var p = arena.player
	var top := maxi(arena.wave, Epitaph.floor_now)
	var out: bool = arena.collapse != null and arena.collapse.how == "out"
	var cleared: Array = p.last.settled.keys().filter(func(n: int) -> bool: return n >= since)
	gain = pays(top, cleared, arena.tower_seed, out)
	var many: int = gain.reduce(func(sum: int, g: Array) -> int: return sum + g[1], 0)
	nails += many
	if since <= deepest + 1: # nobody is carried past floors by joining a friend
		deepest = maxi(deepest, top)
	var best := ""
	var worth := 0.0
	for photo: Dictionary in arena.album.photos:
		if photo.worth > worth and photo.worth < arena.album.LAST:
			worth = photo.worth
			best = photo.line
	stones.append([top, Epitaph.far, Epitaph.death, best, many, out])
	stones = stones.slice(-STONES)
	var carried: Array = p.guns.map(func(g: Dictionary) -> String: return g.id).filter(func(id: String) -> bool: return id != "pistol" and not Guns.ALL[id].has("wonder"))
	gun = carried[-1] if carried else gun
	var had: Array = p.perks.filter(func(id: String) -> bool: return not Perks.ALL[id].has("price"))
	perk = had.pick_random() if had else perk
	saves()

# [what for, how many nails] for each reason.
static func pays(top: int, cleared: Array, tower: int, out: bool) -> Array:
	var said := []
	var floors := cleared.filter(func(n: int) -> bool: return n > 1).size()
	var bosses := cleared.filter(func(n: int) -> bool: return n % Arena.BOSS_EVERY == 0).size()
	var jobs := cleared.filter(func(n: int) -> bool: return Arena.Goals.of(tower, n) != "" or Arena.Jobs.of(tower, n) != "").size()
	var records := maxi(top - maxi(deepest, maxi(since, 1)), 0)
	for of: Array in [["THE FIRST FUNERAL", int(stones.is_empty()), PAYS.first], ["FLOORS CLEARED", floors, PAYS.floor], ["NEW FLOORS", records, PAYS.record], ["JOBS DONE", jobs, PAYS.job], ["BOSSES DEAD", bosses, PAYS.boss], ["GOT OUT", int(out), PAYS.out]]:
		if of[1]:
			said.append([of[0] if of[0] in ["THE FIRST FUNERAL", "GOT OUT"] else "%d %s" % [of[1], of[0] if of[1] > 1 else {"FLOORS CLEARED": "FLOOR CLEARED", "NEW FLOORS": "NEW FLOOR", "JOBS DONE": "JOB DONE", "BOSSES DEAD": "BOSS DEAD"}[of[0]]], of[1] * of[2]])
	return said

# --- Kits, guns and prices ---

static var worn := "" # the kit this climb began with

# The next climb starts with that kit, or with none again.
static func takes(id: String, arena: Node3D) -> void:
	kit = "" if kit == id else id
	saves()
	packs(arena)

# What the player starts with. Only before the first floor: a kit that the player chooses during a climb is for the next climb.
static func packs(arena: Node3D) -> void:
	if arena.wave > 0:
		return
	var p = arena.player
	worn = kit if kit != "will" or perk in Perks.ALL else ""
	p.guns.assign([Guns.make("pistol" if worn != "hanged" else "hangman")])
	p.perks.clear()
	p.kit.have.assign(["", ""])
	p.hook.has = false
	p.born = p.BASE_HEALTH - (FRAIL if worn in ["digger", "will"] else 0)
	p.max_health = p.born
	p.health = p.born
	p.loadout.equip(0)
	match worn:
		"digger": p.loadout.take("sawed_off")
		"bearer":
			p.kit.add("drone")
			p.kit.add("hook")
		"barman": p.add_perk("hands")
		"will": p.add_perk(perk)

static func soda(price: int) -> int:
	return 0 if has("happy") and not drunk else price * 3 / 2 if worn == "barman" else price

# What the gun rack takes off the price for the gun that goes out of the player's hands.
static func trade(p: Node3D) -> int:
	return Guns.ALL[p.weapon().id].get("price", HEIR_PRICE) / 2 if has("trade") and p.guns.size() == p.loadout.SLOTS else 0

# The gun on the rack: on floor 1 the gun the player died with.
static func inherits(floor_number: int, usual: String) -> String:
	return gun if floor_number == 1 and has("heir") and gun in Guns.ALL and not Guns.ALL[gun].has("wonder") else usual

static func gun_price(arena: Node3D, id: String) -> int:
	var price: int = Guns.ALL[id].price
	if arena.wave == 1 and has("heir") and id == gun:
		price = mini(price, HEIR_PRICE)
	return maxi(price - trade(arena.player), 0)

# A special part that is on the new gun already.
static func surprises(p: Node3D) -> void:
	var parts: Array = Arena.Shop.Bench.all_for(p.weapon()).filter(Arena.Shop.Bench.special) if has("surprise") else []
	if parts:
		p.loadout.fit(parts.pick_random())
		p.loadout.fill(p.weapon())
