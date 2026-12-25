extends RefCounted
# Every gun: its numbers, what makes it special, its looks and its sound.
# "pap" holds what the first Pack-a-Punch changes. The second one makes that stronger, and "again" is what else it changes.
#
# mode: bullet (default), arc (lightning that jumps), well (pulls zombies in, then flings them),
#       swing (melee), frost (freezes)
# Specials for bullets: pellets, spread, choke (how much of the spread aiming takes away), bloom (how much more it gets while you keep firing; those also kick harder from the hip), pierce (extra zombies per shot), knock (throws zombies back),
#       shove (radius that gets knocked too), ricochet, blast (radius of explosive bullets), pop (radius of
#       exploding heads), nail (slows, and pins to walls), fuse (nails explode), ramp (fires faster when held),
#       fade (full damage up to here, from here on only this share of it), heat (per shot, instead of reloading), walk and run (speed while shooting and always),
#       heavy (one slug pushes like a whole load), volley (this many arrows at once, each of them ammo, with a chain between the outer ones: chain.gd)
# weight: in kilos. How far it lags and swings in your hands, and how long you take to get going with it.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const Lens := preload("res://game/lens.gd")
const MAX_LEVEL := 2
# What you look through once a gun is Pack-a-Punched. fov: how far it zooms. eye: how close you hold it.
const OPTICS := {smg = "holo", rifle = "acog", revolver = "acog", nail_gun = "dot", crossbow = "dot", tesla = "holo", freeze = "dot"}
const SIGHTS := {iron = {fov = 68.0, eye = 0.3}, dot = {fov = 66.0, eye = 0.24}, holo = {fov = 65.0, eye = 0.23}, acog = {fov = 62.0, eye = 0.2}} # little, so you still see what comes from the sides
# Before that, irons that suit the gun (add_irons). The rest have a post and a notch.
const IRONS := {sawed_off = "bead", smg = "hood", revolver = "ramp", rifle = "ring", nail_gun = "frame", crossbow = "bead", minigun = "web", tesla = "loop", gravity = "claws", freeze = "fangs"}
const LEVEL_COLORS := ["", "c04dff", "ff4d2e"]

const ALL := {
	pistol = {
		shells = true, weight = 1.0, name = "PISTOL", floor = 0, price = 200, damage = 35, delay = 0.2, mag = 8, reserve = 96, reload = 1.4, glow = "38d6ff",
		muzzle = -0.36,
		pap = {name = "LAST RITES", what = "a pair, and bullets explode", damage = 70, delay = 0.14, mag = 20, reserve = 200, blast = 2.2, dual = true, weight = 2.2},
	},
	sawed_off = {
		weight = 2.6, name = "SAWED-OFF", what = "strong up close, weak far away", floor = 2, price = 500, damage = 26, pellets = 10, spread = 0.11, choke = 0.3, delay = 0.45, mag = 2, reserve = 48, reload = 2.2, knock = 15.0, fade = [5.0, 16.0, 0.08], glow = "ff9a40",
		muzzle = -0.5,
		pap = {name = "EVICTION NOTICE", what = "throws everyone near them too", damage = 54, pellets = 14, mag = 4, reserve = 80, knock = 24.0, shove = 4.0},
	},
	smg = {
		shells = true, weight = 2.4, name = "SMG", what = "light, so you run faster", floor = 3, price = 1000, damage = 22, spread = 0.02, delay = 0.07, auto = true, mag = 32, reserve = 224, reload = 1.8, run = 1.15, glow = "5dff8f",
		muzzle = -0.42,
		pap = {name = "BUZZKILL", what = "bullets bounce to another zombie", damage = 44, mag = 50, reserve = 350, ricochet = 1},
	},
	revolver = {
		weight = 1.4, name = "REVOLVER", what = "goes through four zombies", floor = 4, price = 1200, damage = 130, pierce = 3, delay = 0.62, mag = 6, reserve = 60, reload = 2.7, glow = "ffd84a",
		muzzle = -0.5,
		pap = {name = "JUDGE & JURY", what = "pierces seven, and heads explode", damage = 260, pierce = 6, mag = 8, reserve = 96, pop = 3.5},
	},
	rifle = {
		shells = true, weight = 4.0, name = "ASSAULT RIFLE", floor = 5, price = 1500, damage = 40, spread = 0.008, delay = 0.12, auto = true, mag = 30, reserve = 210, reload = 2.1, glow = "38d6ff",
		muzzle = -0.55,
		pap = {name = "OVERTIME", what = "fires faster the longer you hold it", damage = 75, mag = 50, reserve = 350, ramp = true},
	},
	nail_gun = {
		weight = 3.4, name = "NAIL GUN", what = "slows them and pins them to walls", floor = 6, price = 1750, damage = 65, delay = 0.17, auto = true, mag = 24, reserve = 168, reload = 2.2, nail = true, glow = "d8d8e0",
		muzzle = -0.36,
		pap = {name = "COFFIN MAKER", what = "nails explode a second later", damage = 110, mag = 40, reserve = 280, fuse = 3.0},
	},
	minigun = {
		shells = true, weight = 18.0, name = "MINIGUN", what = "you barely walk while firing", floor = 8, price = 3000, damage = 45, spread = 0.035, bloom = 1.3, delay = 0.045, auto = true, mag = 150, reserve = 600, reload = 4.2, walk = 0.45, glow = "ff5a4a",
		muzzle = -0.7,
		pap = {name = "GRAVEDIGGER", what = "never reloads, but it can overheat", damage = 80, mag = 999, reserve = 0, heat = 0.011},
	},
	# Wonder weapons: mystery box only.
	crossbow = { # flies: how fast its bolts go, in m/s. borrow: sounds of others, until it has its own
		weight = 4.5, name = "CROSSBOW", what = "bolts pin them to walls", floor = 7, price = 2000, mode = "arrow", bolt = true, flies = 62.0, damage = 330, nail = true, delay = 0.4, mag = 1, reserve = 24, reload = 2.0, glow = "ff6a3a",
		borrow = [["clack", 0.75, 4], ["swing", 1.3, 5]], muzzle = -0.55,
		pap = {name = "HEARTSTOPPER", what = "three bolts at once, through two", damage = 420, pellets = 3, spread = 0.045, pierce = 1, reserve = 36},
	},
	bow = { # draw: seconds to draw it all the way
		weight = 1.3, name = "GRAVE BOW", what = "hold to draw, let go to shoot", floor = 9, price = 2500, mode = "draw", flies = 54.0, damage = 300, draw = 0.85, delay = 0.15, mag = 1, reserve = 30, reload = 0.6, walk = 0.75, glow = "9dff6a",
		borrow = [["swing", 1.7, 6], ["clack", 1.6, -2]], muzzle = -0.4,
		pap = {name = "LONG GOODBYE", what = "quick to draw, goes through six", damage = 650, draw = 0.45, pierce = 5, flies = 80.0, reserve = 48},
		again = {what = "a chain that cuts, lean to tilt it", volley = 3, mag = 3, reserve = 96},
	},
	tesla = {
		weight = 9.0, name = "TESLA COIL", what = "lightning that jumps to 8 zombies", wonder = true, mode = "arc", damage = 260, chain = 8, delay = 0.6, mag = 10, reserve = 60, reload = 2.4, glow = "7ab8ff",
		sound = {rate = 32000, drive = 4.0, loud = 0.95, n = [[0, 0.02, 1.0, 14000, 8000, 1500, 0.0003, 170], [0.03, 0.02, 0.9, 13000, 6000, 1800, 0.0003, 190], [0.07, 0.02, 0.8, 13000, 6000, 1800, 0.0003, 190], [0.12, 0.03, 0.7, 12000, 5000, 1500, 0.0003, 150], [0, 0.8, 0.6, 3000, 200, 60, 0.002, 6]], t = [[0, 0.4, 0.9, 120, 50, 0.001, 9], [0, 0.35, 0.35, 118, 122, 0.001, 9]], echo = [[0.15, 0.25], [0.33, 0.14]]}, muzzle = -0.5,
		pap = {name = "THE LAST VOLT", what = "lightning jumps to 14 zombies", damage = 600, chain = 14, mag = 16, reserve = 96},
	},
	gravity = {
		weight = 7.5, name = "GRAVITY GUN", what = "pulls them in, then hurls them", wonder = true, mode = "well", damage = 250, radius = 7.0, delay = 0.35, mag = 4, reserve = 24, reload = 2.4, glow = "b06bff",
		sound = {rate = 22050, drive = 2.5, loud = 0.95, n = [[0, 0.6, 0.6, 200, 1800, 60, 0.3, 4]], t = [[0, 0.9, 1.0, 34, 72, 0.12, 3.5], [0.02, 0.8, 0.5, 51, 110, 0.15, 4]]}, muzzle = -0.45,
		pap = {name = "EVENT HORIZON", what = "pulls from much further away", damage = 800, radius = 11.0, mag = 8, reserve = 40},
	},
	scythe = {
		weight = 5.0, name = "SOUL SCYTHE", what = "cuts all in front of you, and heals", wonder = true, mode = "swing", damage = 350, reach = 3.8, heal = 8, delay = 0.62, auto = true, mag = 0, reserve = 0, reload = 1.0, run = 1.1, glow = "6bffd0",
		sound = {rate = 32000, drive = 2.6, loud = 0.95, n = [[0, 0.3, 1.1, 320, 1900, 70, 0.1, 9], [0.02, 0.3, 0.9, 1100, 6500, 500, 0.1, 11], [0.09, 0.1, 0.5, 9000, 3000, 2500, 0.01, 30]], t = [[0.05, 0.22, 0.5, 150, 70, 0.05, 12]], m = [[0.1, 0.7, 0.2, 1650, 6]]}, muzzle = -0.6,
		pap = {name = "THE HARVEST", what = "longer reach, twice the healing", damage = 900, reach = 5.5, heal = 15},
	},
	freeze = {
		weight = 6.0, name = "FREEZE RAY", what = "freezes them, then they shatter", wonder = true, mode = "frost", damage = 6, chill = 0.2, pierce = 1, delay = 0.08, auto = true, mag = 60, reserve = 300, reload = 2.3, glow = "a8f0ff", shatter = 150,
		muzzle = -0.5,
		pap = {name = "ABSOLUTE ZERO", what = "freezes twice as fast, through six", damage = 14, chill = 0.4, pierce = 5, mag = 100, reserve = 500, shatter = 500},
	},
}

# A gun you can hold. "stats" is what it can do at its Pack-a-Punch level.
# What the gunsmith can fit to a gun, one at a time. It stays on through Pack-a-Punch. parts: what you see of it, as [moving
# group, material, size, where].
const FITS := {
	slug = {gun = "sawed_off", name = "SLUGS", tag = "SLUG", what = "one heavy slug, straight and far", price = 1500, parts = [
		["barrels", "s", Vector3(0.118, 0.064, 0.05), Vector3(0, 0.022, -0.455)], ["barrels", "g", Vector3(0.012, 0.007, 0.32), Vector3(0, 0.059, -0.27)], # a sleeve that spins it, and spare ones on the side
		["body", "k", Vector3(0.012, 0.05, 0.098), Vector3(-0.057, 0.002, 0.034)], ["body", "r", Vector3(0.024, 0.05, 0.024), Vector3(-0.071, 0.008, 0.002)], ["body", "r", Vector3(0.024, 0.05, 0.024), Vector3(-0.071, 0.008, 0.034)], ["body", "r", Vector3(0.024, 0.05, 0.024), Vector3(-0.071, 0.008, 0.066)],
		["body", "b", Vector3(0.026, 0.014, 0.026), Vector3(-0.071, -0.022, 0.002)], ["body", "b", Vector3(0.026, 0.014, 0.026), Vector3(-0.071, -0.022, 0.034)], ["body", "b", Vector3(0.026, 0.014, 0.026), Vector3(-0.071, -0.022, 0.066)]]},
	choke = {gun = "sawed_off", name = "CHOKE", tag = "CHOKE", what = "buckshot stays together for longer", price = 1200, parts = [
		["barrels", "s", Vector3(0.118, 0.066, 0.12), Vector3(0, 0.022, -0.545)], ["barrels", "k", Vector3(0.122, 0.07, 0.016), Vector3(0, 0.022, -0.515)], ["barrels", "k", Vector3(0.122, 0.07, 0.016), Vector3(0, 0.022, -0.56)], ["barrels", "g", Vector3(0.124, 0.02, 0.01), Vector3(0, 0.022, -0.538)],
		["barrels", "k", Vector3(0.026, 0.026, 0.012), Vector3(-0.0265, 0.022, -0.603)], ["barrels", "k", Vector3(0.026, 0.026, 0.012), Vector3(0.0265, 0.022, -0.603)]]},
}

static func make(id: String, level := 0, fit := "") -> Dictionary:
	var stats: Dictionary = ALL[id].duplicate()
	if level > 0:
		stats.merge(ALL[id].pap, true)
		stats.glow = LEVEL_COLORS[level]
	if level > 1:
		stats.name += " II"
		stats.damage *= 2
		stats.reserve = int(stats.reserve * 1.5)
		if stats.has("heat"):
			stats.heat *= 0.6
		else:
			stats.mag = int(stats.mag * 1.5)
		for key: String in ["blast", "shove", "pop", "fuse", "radius"]:
			if stats.has(key):
				stats[key] *= 1.3
		for key: String in ["chain", "ricochet", "shatter"]:
			if stats.has(key):
				stats[key] *= 2
		stats.merge(ALL[id].get("again", {}), true)
	match fit:
		"slug":
			stats.damage = int(stats.damage * stats.pellets * 0.7)
			stats.erase("pellets")
			stats.merge({spread = 0.012, choke = 0.65, pierce = 1, heavy = true, fade = [22.0, 50.0, 0.4]}, true)
		"choke":
			stats.merge({spread = 0.055, choke = 0.35, fade = [8.0, 24.0, 0.12], muzzle = stats.muzzle - 0.1}, true)
	if fit:
		stats.what = FITS[fit].what
	return {id = id, level = level, stats = stats, ammo = stats.mag, reserve = stats.reserve, fit = fit}

# The wall gun for a floor: each new one as it unlocks, then a random one.
static func for_floor(n: int, rng: RandomNumberGenerator) -> String:
	var open: Array[String] = []
	for id: String in ALL:
		if not ALL[id].has("wonder") and ALL[id].floor > 0 and ALL[id].floor <= n:
			if ALL[id].floor == n:
				return id
			open.append(id)
	return open[rng.randi_range(0, open.size() - 1)]

# A gun lying on its side, this long and centred, for showing off.
static func displayed(id: String, level: int, long: float, most := 1.8, fit := "") -> Node3D:
	var gun := model(id, level, false, fit)
	var size := AABB()
	for m: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		var at: AABB = m.get_parent().transform * m.transform * m.get_aabb()
		size = size.merge(at) if size else at
	var flat := Basis(Vector3.BACK, PI / 2) if size.size.x > size.size.y else Basis.IDENTITY # a crossbow lies with its back to the wall
	var turned := Transform3D(flat, Vector3.ZERO) * size
	var big := minf(minf(most, long / turned.size.z), long * 0.75 / turned.size.y)
	gun.basis = (Basis(Vector3.UP, PI / 2) * flat).scaled(Vector3.ONE * big)
	gun.position = -(gun.basis * size.get_center())
	var root := Node3D.new()
	root.add_child(gun)
	root.set_meta("thick", turned.size.x * big)
	return root

# What a gun does, for the pause menu and before you buy: what's special about it, then its numbers.
static func about(id: String, level: int, fit := "") -> Array[String]:
	var stats: Dictionary = make(id, level, fit).stats
	var lines: Array[String] = []
	if stats.has("what"):
		lines.append(stats.what)
	var numbers: Array[String] = ["damage %d%s" % [stats.damage, " x %d" % stats.get("pellets", stats.get("volley")) if stats.has("pellets") or stats.has("volley") else ""]]
	if stats.mag:
		numbers.append("magazine %d" % stats.mag)
	lines.append(", ".join(numbers))
	return lines

# What the next Pack-a-Punch does to it: the new name and what's special, then each number that changes.
static func upgrade(id: String, level: int) -> Array[String]:
	var now: Dictionary = make(id, level).stats
	var then: Dictionary = make(id, level + 1).stats
	var lines: Array[String] = ["%s: %s" % [then.name, then.what if then.what != now.get("what") else "the same again, only stronger"]]
	var changes: Array[String] = []
	for key: String in ["damage", "pellets", "mag", "reserve", "reach", "heal"]:
		if then.get(key, 0) and then[key] != now.get(key, 0) and (key != "mag" or then[key] < 900): # 999 is one that never runs out
			changes.append("%s %s to %s" % [{mag = "magazine", reserve = "spare ammo"}.get(key, key), str(now.get(key, 1)), str(then[key])])
	lines.append(", ".join(changes))
	return lines

static var built := {} # one of each, for copying. Making one from its parts takes as long as a whole frame

static func model(id: String, level := 0, hands := true, fit := "") -> Node3D:
	var key := [id, level, hands, fit]
	if key not in built and hands:
		built[key] = assemble(id, level, true, fit)
	elif key not in built: # the same one, let go of
		built[key] = model(id, level, true, fit)
		for hand: String in ["left", "right", "fresh"]:
			if built[key].has_node(hand):
				built[key].get_node(hand).free()
	return built[key].duplicate()

static func assemble(id: String, level: int, hands: bool, fit := "") -> Node3D:
	var stats: Dictionary = make(id, level).stats
	var glow := Color(stats.glow)
	var root := Armory.model(id, glow, level, hands)
	for b: Array in FITS[fit].parts if fit else []:
		var on: Node3D = root.get_node(b[0])
		on.add_child(Arena.mesh_box(b[2], Armory.material(b[1], glow, level), b[3] - on.position))
	if stats.get("mode") not in ["swing", "draw"] and not stats.has("dual"):
		var sights := Node3D.new()
		sights.name = "sights"
		root.add_child(sights)
		add_sight(root, sights, id, stats, OPTICS.get(id, "iron") if level else "iron", glow, level)
		Arena.merge(sights).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if sights.has_meta("lens"):
			sights.add_child(sights.get_meta("lens"))
			sights.remove_meta("lens")
	return root

# How much of its damage is left this far away. It drops quickly at first.
static func at_range(stats: Dictionary, far: float) -> float:
	if not stats.has("fade"):
		return 1.0
	return lerpf(1, stats.fade[2], pow(clampf(inverse_lerp(stats.fade[0], stats.fade[1], far), 0, 1), 0.55))

# How high the gun is at some point along it.
static func top_at(id: String, z: float) -> float:
	var top := -1.0
	for part: Array in Armory.MODELS[id].parts:
		if part.size() < 5 and absf(part[2].z - z) <= part[1].z / 2 + 0.01 and absf(part[2].x) < 0.05:
			top = maxf(top, part[2].y + part[1].y / 2)
	return top

# Leaves "sight" on the model: the point you look through, and "optic": what kind it is.
static func add_sight(root: Node3D, on: Node3D, id: String, stats: Dictionary, kind: String, glow: Color, level: int) -> void:
	var add := func(size: Vector3, at: Vector3, mat: Material, turn := 0.0) -> void:
		var m := Arena.mesh_box(size, mat, at)
		m.rotation.z = turn
		on.add_child(m)
	var front: float = stats.muzzle + (0.03 if id != "pistol" else 0.11)
	var back := 0.02 if id != "gravity" else 0.13
	while top_at(id, front) < -0.5: # some have nothing in the middle at the front, and it has to stand on something
		front += 0.01
	var line := -1.0
	for i in 12: # clear of everything between the sights
		line = maxf(line, top_at(id, lerpf(front, back, i / 11.0)))
	var deck := maxf(top_at(id, back), 0)
	var black := Armory.material("k", glow, 0)
	var lit := Armory.material("g", glow, level)
	var steel := Armory.material("d", glow, 0)
	if kind == "iron":
		line = add_irons(add, IRONS.get(id, "post"), line, front, back, top_at(id, front), deck, glow, level)
		root.set_meta("front", front)
	else:
		back = -0.06
		line = add_optic(add, on, kind, maxf(line, deck), deck, back, glow, level)
	root.set_meta("sight", Vector3(0, line, back))
	root.set_meta("optic", kind)

# line: how high the gun is between them, so nothing is in the way. foot and deck: what they stand on, front and back.
# Returns the height you look along.
static func add_irons(add: Callable, kind: String, line: float, front: float, back: float, foot: float, deck: float, glow: Color, level: int) -> float:
	var look := func(code: String) -> Material: return Armory.material(code, glow, level if code == "g" else 0)
	var black: Material = look.call("k")
	var steel: Material = look.call("d")
	var lit: Material = look.call("g")
	var stem := func(x: float, z: float, from: float, to: float, wide: float, mat: Material) -> void:
		add.call(Vector3(wide, to - from + 0.004, 0.012), Vector3(x, (from + to) / 2 - 0.002, z), mat)
	var ring := func(y: float, z: float, radius: float, thick: float, mat: Material) -> void:
		for k in 8:
			var way := Vector2.from_angle(TAU * k / 8)
			add.call(Vector3(thick, radius * 0.83 + thick * 0.4, 0.01), Vector3(way.x * radius, y + way.y * radius, z), mat, TAU * k / 8)
	var notch := func(high: float, wide: float, mat: Material) -> void:
		for side: float in [-1, 1]:
			add.call(Vector3(0.013, high - deck + 0.008, 0.014), Vector3(side * wide, (high + deck) / 2 + 0.002, back), mat)
		add.call(Vector3(wide * 2 + 0.013, maxf(high - deck - 0.012, 0.004), 0.014), Vector3(0, (high - 0.012 + deck) / 2, back), mat)
	match kind:
		"bead": # brass, and nothing at the back but a groove
			line += 0.01
			stem.call(0, front, foot, line, 0.005, look.call("b"))
			add.call(Vector3(0.012, 0.012, 0.012), Vector3(0, line, front), look.call("b"))
			for side: float in [-1, 1]:
				add.call(Vector3(0.01, 0.01, 0.06), Vector3(side * 0.015, deck + 0.003, back), look.call("s"))
		"ramp": # up to a red blade
			line += 0.02
			for k in 5:
				add.call(Vector3(0.012, (line - foot) * (5 - k) / 6.0, 0.016), Vector3(0, foot + (line - foot) * (5 - k) / 12.0, front + k * 0.015), look.call("s"))
			add.call(Vector3(0.007, 0.012, 0.018), Vector3(0, line - 0.005, front), Arena.glow(Color("ff3a2a"), 1.6))
			for side: float in [-1, 1]:
				add.call(Vector3(0.02, line - deck + 0.004, 0.022), Vector3(side * 0.0165, (line + deck) / 2, back), look.call("s"))
			add.call(Vector3(0.05, line - deck - 0.01, 0.022), Vector3(0, (line + deck) / 2 - 0.006, back), look.call("s"))
		"ring": # a post between two ears, through a peephole
			line += 0.032
			stem.call(0, front, foot, line, 0.006, black)
			add.call(Vector3(0.005, 0.006, 0.013), Vector3(0, line - 0.003, front), lit)
			for side: float in [-1, 1]:
				add.call(Vector3(0.006, 0.034, 0.014), Vector3(side * 0.022, line - 0.004, front), black, side * -0.25)
				stem.call(side * 0.016, front, foot, line - 0.02, 0.006, black)
			add.call(Vector3(0.04, 0.006, 0.014), Vector3(0, foot + 0.003, front), black)
			ring.call(line, back, 0.019, 0.006, black)
			stem.call(0, back, deck, line - 0.018, 0.024, black)
		"hood": # a post in a square hood, and a small ring
			line += 0.03
			stem.call(0, front, foot, line - 0.018, 0.012, steel)
			stem.call(0, front, line - 0.02, line, 0.005, lit)
			for side: float in [-1, 1]:
				add.call(Vector3(0.005, 0.046, 0.022), Vector3(side * 0.021, line, front), black)
				add.call(Vector3(0.046, 0.005, 0.022), Vector3(0, line + side * 0.021, front), black)
			ring.call(line, back, 0.014, 0.005, black)
			stem.call(0, back, deck, line - 0.013, 0.016, black)
		"frame": # for hanging doors straight: a yellow frame, and a spirit level
			line += 0.03
			stem.call(0, front, foot, line - 0.02, 0.014, look.call("y"))
			for side: float in [-1, 1]:
				add.call(Vector3(0.006, 0.05, 0.012), Vector3(side * 0.024, line, front), look.call("y"))
				add.call(Vector3(0.054, 0.006, 0.012), Vector3(0, line + side * 0.024, front), look.call("y"))
				add.call(Vector3(0.014, 0.003, 0.01), Vector3(side * 0.015, line, front), black)
			notch.call(line - 0.012, 0.024, black)
			add.call(Vector3(0.036, 0.009, 0.012), Vector3(0, line - 0.02, back), Arena.glow(Color("8dff3a"), 0.9))
			for side: float in [-1, 1]:
				add.call(Vector3(0.0015, 0.011, 0.013), Vector3(side * 0.006, line - 0.02, back), black)
		"web": # off an anti-aircraft gun
			line += 0.05
			stem.call(0, front, foot, line - 0.05, 0.01, steel)
			ring.call(line, front, 0.052, 0.005, black)
			ring.call(line, front, 0.022, 0.004, black)
			for k in 4:
				var way := Vector2.from_angle(TAU * k / 4 + PI / 4)
				add.call(Vector3(0.044, 0.003, 0.008), Vector3(way.x * 0.03, line + way.y * 0.03, front), black, TAU * k / 4 + PI / 4)
			stem.call(0, back, deck, line - 0.008, 0.006, steel)
			add.call(Vector3(0.009, 0.009, 0.009), Vector3(0, line - 0.006, back), lit)
		"loop": # a turn of copper with a hot wire across it
			line += 0.03
			stem.call(0, front, foot, line - 0.024, 0.01, look.call("b"))
			ring.call(line, front, 0.027, 0.006, look.call("u"))
			add.call(Vector3(0.05, 0.002, 0.004), Vector3(0, line, front), lit)
			add.call(Vector3(0.002, 0.024, 0.004), Vector3(0, line - 0.014, front), lit)
			for side: float in [-1, 1]:
				stem.call(side * 0.02, back, deck, line - 0.004, 0.006, look.call("u"))
				add.call(Vector3(0.012, 0.012, 0.012), Vector3(side * 0.02, line, back), look.call("b"))
		"claws": # two at each end, and you aim between the tips
			line += 0.04
			for end: Array in [[front, foot, 0.013, 1.0], [back, deck, 0.021, 0.8]]:
				for side: float in [-1, 1]:
					var high: float = line - end[1]
					add.call(Vector3(0.01, high * 0.62, 0.016), Vector3(side * (end[2] + 0.012), end[1] + high * 0.3, end[0]), look.call("o"), side * -0.35)
					add.call(Vector3(0.008, high * 0.5, 0.012), Vector3(side * (end[2] + 0.009), end[1] + high * 0.76, end[0]), look.call("o"), side * 0.45)
					add.call(Vector3(0.007, 0.007, 0.012), Vector3(side * end[2], line, end[0]), lit)
				add.call(Vector3(end[2] * 2 + 0.03, 0.008, 0.02), Vector3(0, end[1] + 0.002, end[0]), look.call("d"))
		"fangs": # a peak of ice seen through a gap
			line += 0.024
			for side: float in [-1, 1]:
				add.call(Vector3(0.008, line - foot + 0.01, 0.012), Vector3(side * 0.011, (line + foot) / 2 - 0.002, front), look.call("e"), side * 0.42)
				add.call(Vector3(0.01, line - deck + 0.014, 0.014), Vector3(side * 0.023, (line + deck) / 2 + 0.002, back), look.call("e"), side * -0.3)
			add.call(Vector3(0.005, 0.006, 0.013), Vector3(0, line - 0.001, front), lit)
			add.call(Vector3(0.036, 0.008, 0.014), Vector3(0, deck + 0.003, back), steel)
		_:
			line += 0.022
			stem.call(0, front, foot, line, 0.007, black)
			add.call(Vector3(0.005, 0.005, 0.013), Vector3(0, line + 0.002, front), lit) # a dot of light on the post
			notch.call(line, 0.0165, black)
	return line

# What an optic is built of, with its glass (lens.gd) apart so that can glow. line: how high the gun is there, back: where you look
# through. Returns the height of the middle.
static func add_optic(add: Callable, on: Node3D, kind: String, line: float, deck: float, back: float, glow: Color, level: int) -> float:
	var black := Armory.material("k", glow, 0)
	var steel := Armory.material("d", glow, 0)
	var lit := Armory.material("g", glow, level)
	var tube := func(y: float, radius: float, thick: float, long: float, z: float, mat: Material) -> void: # round, or nearly
		for k in 12:
			var way := Vector2.from_angle(TAU * k / 12)
			add.call(Vector3(thick, (radius + thick) * 0.537, long), Vector3(way.x * (radius + thick / 2), y + way.y * (radius + thick / 2), z), mat, TAU * k / 12)
	var foot := func(top: float, wide: float, long: float) -> void: # clamped to the gun, with a screw on each side
		add.call(Vector3(wide, maxf(top - deck, 0.004), long), Vector3(0, (top + deck) / 2, back), black)
		add.call(Vector3(wide + 0.014, 0.009, long * 0.8), Vector3(0, deck + 0.005, back), steel)
		for side: float in [-1, 1]:
			add.call(Vector3(0.008, 0.012, 0.012), Vector3(side * (wide / 2 + 0.01), deck + 0.007, back - long * 0.2), steel)
	var size := Vector2(0.034, 0.034)
	var at := back
	match kind:
		"dot": # a short tube
			line += 0.062
			tube.call(line, 0.034, 0.005, 0.056, back, black)
			tube.call(line, 0.035, 0.0075, 0.01, back - 0.026, steel)
			tube.call(line, 0.035, 0.0075, 0.01, back + 0.026, steel)
			add.call(Vector3(0.018, 0.026, 0.026), Vector3(0.05, line, back), black) # the battery, and what you turn to set it
			add.call(Vector3(0.008, 0.02, 0.02), Vector3(0.062, line, back), steel)
			add.call(Vector3(0.022, 0.012, 0.022), Vector3(0, line + 0.045, back), steel)
			foot.call(line - 0.036, 0.036, 0.044)
			at = back - 0.022
		"holo": # a window under a hood, on a box of electronics
			size = Vector2(0.046, 0.036)
			line += 0.076
			for side: float in [-1, 1]:
				add.call(Vector3(0.008, 0.062, 0.062), Vector3(side * 0.05, line - 0.005, back - 0.012), black)
				add.call(Vector3(0.008, 0.02, 0.062), Vector3(side * 0.046, line + 0.0325, back - 0.012), black, side * 0.7)
				add.call(Vector3(0.004, 0.05, 0.03), Vector3(side * 0.0555, line - 0.008, back - 0.012), steel)
				add.call(Vector3(0.018, 0.008, 0.006), Vector3(side * 0.02, line - 0.053, back + 0.046), steel) # buttons
				add.call(Vector3(0.003, 0.004, 0.07), Vector3(side * 0.0485, line - 0.052, back), lit)
			add.call(Vector3(0.084, 0.008, 0.062), Vector3(0, line + 0.0395, back - 0.012), black)
			add.call(Vector3(0.06, 0.005, 0.044), Vector3(0, line + 0.045, back - 0.012), steel)
			add.call(Vector3(0.096, 0.03, 0.09), Vector3(0, line - 0.051, back), black)
			add.call(Vector3(0.07, 0.006, 0.02), Vector3(0, line - 0.038, back + 0.032), steel)
			foot.call(line - 0.064, 0.06, 0.07)
			at = back - 0.036
		"acog": # a stubby scope, wider at both ends, with a rod along the top that gathers light
			size = Vector2(0.046, 0.046)
			line += 0.074
			tube.call(line, 0.046, 0.009, 0.02, back + 0.034, black)
			tube.call(line, 0.046, 0.0055, 0.012, back + 0.018, steel)
			tube.call(line, 0.038, 0.008, 0.07, back - 0.02, black)
			tube.call(line, 0.041, 0.009, 0.026, back - 0.062, steel)
			tube.call(line, 0.041, 0.0105, 0.006, back - 0.076, black)
			for way: Vector2 in [Vector2.UP, Vector2.LEFT]: # caps over the screws that set it
				add.call(Vector3(0.024, 0.024, 0.024), Vector3(-way.x * 0.053, line - way.y * 0.053, back - 0.012), black)
				add.call(Vector3(0.018, 0.018, 0.018), Vector3(-way.x * 0.062, line - way.y * 0.062, back - 0.012), steel)
			add.call(Vector3(0.007, 0.005, 0.03), Vector3(0, line + 0.054, back - 0.042), lit)
			add.call(Vector3(0.007, 0.005, 0.016), Vector3(0, line + 0.054, back + 0.012), lit)
			foot.call(line - 0.04, 0.034, 0.07)
			at = back + 0.036
	var glass := MeshInstance3D.new()
	glass.name = "lens"
	glass.mesh = QuadMesh.new()
	glass.mesh.size = size * 2
	glass.material_override = Lens.look(kind, false)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.position = Vector3(0, line, at)
	on.set_meta("lens", glass)
	return line
