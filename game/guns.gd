extends RefCounted
# Every gun: its numbers, what makes it special, its looks and its sound.
# "pap" holds what the first Pack-a-Punch changes. The second one just makes that stronger.
#
# mode: bullet (default), arc (lightning that jumps), well (pulls zombies in, then flings them),
#       swing (melee), frost (freezes)
# Specials for bullets: pellets, spread, pierce (extra zombies per shot), knock (throws zombies back),
#       shove (radius that gets knocked too), ricochet, blast (radius of explosive bullets), pop (radius of
#       exploding heads), nail (slows, and pins to walls), fuse (nails explode), ramp (fires faster when held),
#       heat (per shot, instead of reloading), walk and run (speed while shooting and always)

const Arena := preload("res://game/arena.gd")
const MAX_LEVEL := 2
# What you look through once a gun is Pack-a-Punched. fov: how far it zooms. eye: how close you hold it.
const OPTICS := {smg = "holo", rifle = "acog", revolver = "acog", nail_gun = "dot", tesla = "holo", freeze = "dot"}
const SIGHTS := {iron = {fov = 60.0, eye = 0.3}, dot = {fov = 54.0, eye = 0.2}, holo = {fov = 52.0, eye = 0.19}, acog = {fov = 27.0, eye = 0.105}}
const LEVEL_COLORS := ["", "c04dff", "ff4d2e"]

const ALL := {
	pistol = {
		shells = true, name = "PISTOL", floor = 0, price = 200, damage = 35, delay = 0.15, mag = 8, reserve = 96, reload = 0.9, glow = "38d6ff",
		muzzle = -0.36,
		parts = [["m", Vector3(0.06, 0.08, 0.32), Vector3(0, 0, -0.1)], ["m", Vector3(0.05, 0.17, 0.08), Vector3(0, -0.11, 0.03)], ["g", Vector3(0.065, 0.012, 0.2), Vector3(0, 0.03, -0.1)]],
		pap = {name = "LAST RITES", damage = 70, delay = 0.1, mag = 20, reserve = 200, blast = 2.2, dual = true},
	},
	sawed_off = {
		name = "SAWED-OFF", floor = 2, price = 500, damage = 24, pellets = 10, spread = 0.08, delay = 0.3, mag = 2, reserve = 48, reload = 1.2, knock = 15.0, glow = "ff9a40",
		muzzle = -0.5,
		parts = [["m", Vector3(0.05, 0.05, 0.5), Vector3(-0.028, 0.02, -0.25)], ["m", Vector3(0.05, 0.05, 0.5), Vector3(0.028, 0.02, -0.25)], ["w", Vector3(0.09, 0.07, 0.2), Vector3(0, -0.03, -0.2)], ["w", Vector3(0.06, 0.12, 0.24), Vector3(0, -0.06, 0.1)], ["g", Vector3(0.12, 0.015, 0.03), Vector3(0, 0.05, -0.47)]],
		pap = {name = "EVICTION NOTICE", damage = 50, pellets = 14, mag = 4, reserve = 80, knock = 24.0, shove = 4.0},
	},
	smg = {
		shells = true, name = "SMG", floor = 3, price = 1000, damage = 22, spread = 0.02, delay = 0.07, auto = true, mag = 32, reserve = 224, reload = 1.1, run = 1.15, glow = "5dff8f",
		muzzle = -0.42,
		parts = [["m", Vector3(0.07, 0.09, 0.32), Vector3(0, 0, -0.05)], ["m", Vector3(0.03, 0.03, 0.2), Vector3(0, 0.01, -0.3)], ["m", Vector3(0.04, 0.24, 0.05), Vector3(0, -0.15, -0.12)], ["m", Vector3(0.05, 0.14, 0.06), Vector3(0, -0.1, 0.08)], ["g", Vector3(0.075, 0.015, 0.2), Vector3(0, 0.03, -0.05)]],
		pap = {name = "BUZZKILL", damage = 44, mag = 50, reserve = 350, ricochet = 1},
	},
	revolver = {
		name = "REVOLVER", floor = 4, price = 1200, damage = 130, pierce = 3, delay = 0.45, mag = 6, reserve = 60, reload = 1.6, glow = "ffd84a",
		muzzle = -0.5,
		parts = [["m", Vector3(0.045, 0.06, 0.45), Vector3(0, 0.02, -0.25)], ["m", Vector3(0.1, 0.1, 0.12), Vector3(0, 0, -0.02)], ["w", Vector3(0.05, 0.18, 0.08), Vector3(0, -0.13, 0.08)], ["g", Vector3(0.105, 0.02, 0.05), Vector3(0, 0.02, -0.02)]],
		pap = {name = "JUDGE & JURY", damage = 260, pierce = 6, mag = 8, reserve = 96, pop = 3.5},
	},
	rifle = {
		shells = true, name = "ASSAULT RIFLE", floor = 5, price = 1500, damage = 40, spread = 0.008, delay = 0.11, auto = true, mag = 30, reserve = 210, reload = 1.3, glow = "38d6ff",
		muzzle = -0.55,
		parts = [["m", Vector3(0.07, 0.1, 0.4), Vector3.ZERO], ["m", Vector3(0.035, 0.035, 0.32), Vector3(0, 0.02, -0.35)], ["m", Vector3(0.045, 0.2, 0.08), Vector3(0, -0.13, -0.08)], ["m", Vector3(0.05, 0.16, 0.07), Vector3(0, -0.12, 0.12)], ["g", Vector3(0.075, 0.015, 0.3), Vector3(0, 0.03, 0)]],
		pap = {name = "OVERTIME", damage = 75, mag = 50, reserve = 350, ramp = true},
	},
	nail_gun = {
		name = "NAIL GUN", floor = 6, price = 1750, damage = 65, delay = 0.17, auto = true, mag = 24, reserve = 168, reload = 1.4, nail = true, glow = "d8d8e0",
		sound = {rate = 32000, drive = 2.0, loud = 0.8, n = [[0, 0.02, 1.0, 9000, 3500, 800, 0.0005, 160], [0.01, 0.13, 0.6, 8000, 2500, 1800, 0.004, 26]], m = [[0, 0.1, 0.3, 1900, 40]], t = [[0, 0.07, 0.9, 240, 90, 0.001, 45]]}, muzzle = -0.36,
		parts = [["y", Vector3(0.09, 0.13, 0.3), Vector3(0, 0, -0.05)], ["m", Vector3(0.04, 0.09, 0.14), Vector3(0, -0.02, -0.27)], ["m", Vector3(0.06, 0.09, 0.26), Vector3(0, -0.13, -0.08)], ["y", Vector3(0.05, 0.18, 0.07), Vector3(0, -0.12, 0.11)], ["g", Vector3(0.095, 0.02, 0.1), Vector3(0, 0.05, 0)]],
		pap = {name = "COFFIN MAKER", damage = 110, mag = 40, reserve = 280, fuse = 3.0},
	},
	minigun = {
		shells = true, name = "MINIGUN", floor = 8, price = 3000, damage = 45, spread = 0.03, delay = 0.045, auto = true, mag = 150, reserve = 600, reload = 3.0, walk = 0.45, glow = "ff5a4a",
		muzzle = -0.7,
		parts = [["m", Vector3(0.16, 0.16, 0.3), Vector3(0, -0.02, 0.05)], ["m", Vector3(0.035, 0.035, 0.55), Vector3(-0.04, 0.02, -0.38)], ["m", Vector3(0.035, 0.035, 0.55), Vector3(0.04, 0.02, -0.38)], ["m", Vector3(0.035, 0.035, 0.55), Vector3(0, -0.055, -0.38)], ["m", Vector3(0.13, 0.12, 0.03), Vector3(0, 0, -0.55)], ["g", Vector3(0.17, 0.02, 0.2), Vector3(0, 0.06, 0.05)]],
		pap = {name = "GRAVEDIGGER", damage = 80, mag = 999, reserve = 0, heat = 0.011},
	},
	# Wonder weapons: mystery box only.
	tesla = {
		name = "TESLA COIL", wonder = true, mode = "arc", damage = 260, chain = 8, delay = 0.6, mag = 10, reserve = 60, reload = 1.6, glow = "7ab8ff",
		sound = {rate = 32000, drive = 4.0, loud = 0.95, n = [[0, 0.02, 1.0, 14000, 8000, 1500, 0.0003, 170], [0.03, 0.02, 0.9, 13000, 6000, 1800, 0.0003, 190], [0.07, 0.02, 0.8, 13000, 6000, 1800, 0.0003, 190], [0.12, 0.03, 0.7, 12000, 5000, 1500, 0.0003, 150], [0, 0.8, 0.6, 3000, 200, 60, 0.002, 6]], t = [[0, 0.4, 0.9, 120, 50, 0.001, 9], [0, 0.35, 0.35, 118, 122, 0.001, 9]], echo = [[0.15, 0.25], [0.33, 0.14]]}, muzzle = -0.5,
		parts = [["m", Vector3(0.1, 0.12, 0.3), Vector3(0, 0, 0.05)], ["w", Vector3(0.05, 0.05, 0.4), Vector3(0, 0, -0.3)], ["g", Vector3(0.12, 0.12, 0.03), Vector3(0, 0, -0.2)], ["g", Vector3(0.1, 0.1, 0.03), Vector3(0, 0, -0.3)], ["g", Vector3(0.08, 0.08, 0.03), Vector3(0, 0, -0.4)], ["m", Vector3(0.05, 0.16, 0.07), Vector3(0, -0.13, 0.12)]],
		pap = {name = "THE LAST VOLT", damage = 600, chain = 14, mag = 16, reserve = 96},
	},
	gravity = {
		name = "GRAVITY GUN", wonder = true, mode = "well", damage = 250, radius = 7.0, delay = 0.35, mag = 4, reserve = 24, reload = 1.6, glow = "b06bff",
		sound = {rate = 22050, drive = 2.5, loud = 0.95, n = [[0, 0.6, 0.6, 200, 1800, 60, 0.3, 4]], t = [[0, 0.9, 1.0, 34, 72, 0.12, 3.5], [0.02, 0.8, 0.5, 51, 110, 0.15, 4]]}, muzzle = -0.45,
		parts = [["m", Vector3(0.12, 0.12, 0.3), Vector3(0, 0, 0.05)], ["m", Vector3(0.03, 0.03, 0.3), Vector3(-0.09, 0.03, -0.25)], ["m", Vector3(0.03, 0.03, 0.3), Vector3(0.09, 0.03, -0.25)], ["m", Vector3(0.03, 0.03, 0.3), Vector3(0, -0.09, -0.25)], ["g", Vector3(0.09, 0.09, 0.09), Vector3(0, 0, -0.2)], ["m", Vector3(0.05, 0.16, 0.07), Vector3(0, -0.13, 0.12)]],
		pap = {name = "EVENT HORIZON", damage = 800, radius = 11.0, mag = 8, reserve = 40},
	},
	scythe = {
		name = "SOUL SCYTHE", wonder = true, mode = "swing", damage = 350, reach = 3.8, heal = 8, delay = 0.5, auto = true, mag = 0, reserve = 0, reload = 1.0, run = 1.1, glow = "6bffd0",
		sound = {rate = 32000, drive = 1.3, loud = 0.8, n = [[0, 0.34, 1.0, 900, 5200, 400, 0.12, 12]], m = [[0.1, 0.6, 0.22, 1650, 7]]}, muzzle = -0.6,
		parts = [["w", Vector3(0.035, 0.035, 1.5), Vector3(0, 0, -0.3)], ["w", Vector3(0.12, 0.03, 0.03), Vector3(0.06, 0, 0.1)], ["m", Vector3(0.06, 0.05, 0.12), Vector3(0, 0, -1.02)],
			["m", Vector3(0.2, 0.02, 0.13), Vector3(-0.12, 0, -1.03)], ["m", Vector3(0.18, 0.018, 0.105), Vector3(-0.3, 0, -1.0)], ["m", Vector3(0.16, 0.016, 0.08), Vector3(-0.46, 0, -0.95)], ["m", Vector3(0.13, 0.014, 0.05), Vector3(-0.59, 0, -0.885)],
			["g", Vector3(0.19, 0.026, 0.02), Vector3(-0.121, 0, -0.96)], ["g", Vector3(0.17, 0.024, 0.02), Vector3(-0.3, 0, -0.94)], ["g", Vector3(0.15, 0.022, 0.02), Vector3(-0.46, 0, -0.905)], ["g", Vector3(0.13, 0.02, 0.016), Vector3(-0.595, 0, -0.855)]],
		pap = {name = "THE HARVEST", damage = 900, reach = 5.5, heal = 15},
	},
	freeze = {
		name = "FREEZE RAY", wonder = true, mode = "frost", damage = 6, chill = 0.2, pierce = 1, delay = 0.08, auto = true, mag = 60, reserve = 300, reload = 1.5, glow = "a8f0ff", shatter = 150,
		sound = {rate = 32000, drive = 1.2, loud = 0.45, n = [[0, 0.14, 1.0, 9000, 6000, 2500, 0.01, 18]], t = [[0, 0.12, 0.3, 95, 85, 0.005, 20]]}, muzzle = -0.5,
		parts = [["m", Vector3(0.1, 0.11, 0.32), Vector3.ZERO], ["g", Vector3(0.06, 0.06, 0.22), Vector3(0, 0.09, 0.02)], ["m", Vector3(0.06, 0.06, 0.2), Vector3(0, 0, -0.26)], ["g", Vector3(0.09, 0.09, 0.04), Vector3(0, 0, -0.38)], ["m", Vector3(0.05, 0.16, 0.07), Vector3(0, -0.13, 0.1)]],
		pap = {name = "ABSOLUTE ZERO", damage = 14, chill = 0.4, pierce = 5, mag = 100, reserve = 500, shatter = 500},
	},
}

# A gun you can hold. "stats" is what it can do at its Pack-a-Punch level.
static func make(id: String, level := 0) -> Dictionary:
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
	return {id = id, level = level, stats = stats, ammo = stats.mag, reserve = stats.reserve}

# The wall gun for a floor: each new one as it unlocks, then a random one.
static func for_floor(n: int, rng: RandomNumberGenerator) -> String:
	var open: Array[String] = []
	for id: String in ALL:
		if not ALL[id].has("wonder") and ALL[id].floor > 0 and ALL[id].floor <= n:
			if ALL[id].floor == n:
				return id
			open.append(id)
	return open[rng.randi_range(0, open.size() - 1)]

static func model(id: String, level := 0) -> Node3D:
	var root := Node3D.new()
	var stats: Dictionary = make(id, level).stats
	var metal: StandardMaterial3D = Arena.matte(Color("3a4258")).duplicate()
	metal.metallic = 0.3
	metal.roughness = 0.4
	var mats := {m = metal, w = Arena.matte(Color("5a3a20")), y = Arena.matte(Color("c79a1e")), g = Arena.glow(Color(stats.glow))}
	if level > 0: # Pack-a-Punched guns are dark with a tint
		metal.albedo_color = Color(stats.glow).darkened(0.65)
		mats.w = metal
		mats.y = metal
	for part: Array in stats.parts:
		var m := Arena.mesh_box(part[1], mats[part[0]], part[2])
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m)
	if stats.get("mode") != "swing" and not stats.has("dual"):
		add_sight(root, stats, OPTICS.get(id, "iron") if level else "iron", mats)
	return root

# How high the gun is at some point along it.
static func top_at(stats: Dictionary, z: float) -> float:
	var top := -1.0
	for part: Array in stats.parts:
		if absf(part[2].z - z) <= part[1].z / 2 + 0.01 and absf(part[2].x) < 0.05:
			top = maxf(top, part[2].y + part[1].y / 2)
	return top

# Leaves "sight" on the model: the point you look through, and "optic": what kind it is.
static func add_sight(root: Node3D, stats: Dictionary, kind: String, mats: Dictionary) -> void:
	var add := func(size: Vector3, at: Vector3, mat: Material) -> void:
		var m := Arena.mesh_box(size, mat, at)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m)
	var front: float = stats.muzzle + 0.03
	var back := 0.02
	var line := -1.0
	for i in 12: # clear of everything between the sights
		line = maxf(line, top_at(stats, lerpf(front, back, i / 11.0)))
	var deck := maxf(top_at(stats, back), 0)
	var black := Arena.matte(Color("14161a"))
	if kind == "iron":
		line += 0.022
		var foot := maxf(top_at(stats, front), -0.02)
		add.call(Vector3(0.007, line - foot + 0.004, 0.012), Vector3(0, (line + foot) / 2 + 0.002, front), black)
		add.call(Vector3(0.005, 0.005, 0.013), Vector3(0, line + 0.002, front), mats.g) # a dot of light on the post
		for side: float in [-1, 1]:
			add.call(Vector3(0.013, line - deck + 0.008, 0.014), Vector3(side * 0.0165, (line + deck) / 2 + 0.002, back), black)
		add.call(Vector3(0.046, maxf(line - deck - 0.012, 0.004), 0.014), Vector3(0, (line - 0.012 + deck) / 2, back), black)
	else:
		var half: float = {dot = 0.034, holo = 0.042, acog = 0.05}[kind]
		var long: float = {dot = 0.03, holo = 0.07, acog = 0.075}[kind]
		var rim := 0.01 if kind == "acog" else 0.007
		back = -0.06
		line = maxf(line, deck) + half + 0.02
		add.call(Vector3(0.036, line - half - deck, minf(long, 0.09)), Vector3(0, (line - half + deck) / 2, back), black)
		for side: float in [-1, 1]:
			add.call(Vector3(rim, half * 2, long), Vector3(side * (half + rim / 2), line, back), black)
			add.call(Vector3(half * 2 + rim * 2, rim, long), Vector3(0, line + side * (half + rim / 2), back), black)
			if kind == "acog": # corners, so it looks round
				for up: float in [-1, 1]:
					add.call(Vector3(half * 0.3, half * 0.3, long), Vector3(side * half * 0.86, line + up * half * 0.86, back), black)
		if kind == "acog":
			add.call(Vector3(0.022, 0.03, 0.03), Vector3(0, line + half + rim + 0.012, back), black)
			add.call(Vector3(0.012, 0.004, 0.12), Vector3(0, line + half + rim + 0.002, back - 0.01), mats.g)
		elif kind == "holo":
			add.call(Vector3(0.05, 0.022, 0.1), Vector3(0, line - half - 0.012, back + 0.01), black)
		if kind != "acog":
			add.call(Vector3(half * 2, half * 2, 0.001), Vector3(0, line, back - long / 2 + 0.002), glass())
	root.set_meta("sight", Vector3(0, line, back))
	root.set_meta("optic", kind)

static var pane: StandardMaterial3D
static func glass() -> StandardMaterial3D:
	if not pane:
		pane = StandardMaterial3D.new()
		pane.albedo_color = Color(0.45, 0.75, 0.85, 0.1)
		pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pane.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return pane
