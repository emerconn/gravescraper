extends RefCounted
# Every gun: the gun's numbers, what makes the gun special, the gun's looks and sound.
# "pap" holds what the first Black Forge changes. The second Black Forge makes the change stronger, and "again" is what else the second changes.
#
# mode: bullet (default), arc (lightning that jumps), well (pulls zombies in, then flings the zombies),
#       swing (melee), frost (freezes), rope (ties two things together)
# Specials for bullets: pellets, spread, choke (how much of the spread aiming takes away), bloom (how much more spread the gun gets while the player keeps firing; guns with bloom also kick harder from the hip), pierce (extra zombies per shot), knock (throws zombies back),
#       shove (radius that gets knocked too), ricochet, blast (radius of explosive bullets), pop (radius of
#       exploding heads), nail (slows, and pins to walls), fuse (nails explode), ramp (fires faster when held),
#       fade (full damage up to here, from here on only this share of the damage), heat (per shot, instead of reloading), walk and run (speed while shooting and always),
#       wall (how much harder on walls than the bullet's damage says: holes.gd), heavy (one slug pushes like a whole load), volley (this many arrows at once, each arrow uses ammo, with a chain between the outer arrows: chain.gd)
# weight: in kilos. How far the gun lags and swings in the player's hands, and how long the player takes to get going with the gun.

const Armory := preload("res://game/armory.gd")
const Lens := preload("res://game/lens.gd")
const Fits := preload("res://game/fits.gd")
const Extras := preload("res://game/extras.gd")
const Rack := preload("res://game/rack.gd")
const Gore := preload("res://game/gore.gd")
const MAX_LEVEL := 2
# What the player looks through once a gun is forged. fov: how far the optic zooms. eye: how close the player holds the optic.
const OPTICS := {smg = "holo", rifle = "acog", revolver = "acog", nail_gun = "dot", crossbow = "dot", tesla = "holo", freeze = "dot"}
const SIGHTS := {iron = {fov = 68.0, eye = 0.3}, dot = {fov = 66.0, eye = 0.24}, holo = {fov = 65.0, eye = 0.23}, acog = {fov = 62.0, eye = 0.2}} # little, so you still see what comes from the sides
# Before that, irons that suit the gun (add_irons). The rest have a post and a notch.
const IRONS := {sawed_off = "bead", smg = "hood", revolver = "ramp", rifle = "ring", nail_gun = "frame", crossbow = "bead", hangman = "ring", minigun = "web", tesla = "loop", glutton = "tusks", bone = "tusks", gravity = "claws", freeze = "fangs"}
const LEVEL_COLORS := ["", "c04dff", "ff4d2e"]

const ALL := {
	pistol = {
		shells = true, weight = 1.0, name = "PISTOL", floor = 0, price = 200, damage = 35, delay = 0.2, mag = 8, reserve = 96, reload = 1.4, glow = "38d6ff",
		muzzle = -0.36,
		pap = {name = "LAST RITES", what = "a pair, and bullets explode", damage = 70, delay = 0.14, mag = 20, reserve = 200, blast = 2.2, wall = 1.4, dual = true, weight = 2.2},
	},
	sawed_off = {
		weight = 2.6, name = "SAWED-OFF", what = "strong up close, weak far away", floor = 2, price = 500, damage = 26, pellets = 10, spread = 0.11, choke = 0.3, delay = 0.45, mag = 2, reserve = 48, reload = 2.2, knock = 15.0, wall = 3.4, fade = [5.0, 16.0, 0.08], glow = "ff9a40",
		muzzle = -0.5,
		pap = {name = "EVICTION NOTICE", what = "throws nearby enemies too", damage = 54, pellets = 14, mag = 4, reserve = 80, knock = 24.0, shove = 4.0},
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
		pap = {name = "OVERTIME", what = "fires faster the longer you hold the trigger", damage = 75, mag = 50, reserve = 350, ramp = true},
	},
	nail_gun = {
		weight = 3.4, name = "NAIL GUN", what = "slows and pins enemies to walls", floor = 6, price = 1750, damage = 65, delay = 0.17, auto = true, mag = 24, reserve = 168, reload = 2.2, nail = true, glow = "d8d8e0",
		muzzle = -0.36,
		pap = {name = "COFFIN MAKER", what = "nails explode a second later", damage = 110, mag = 40, reserve = 280, fuse = 3.0},
	},
	minigun = {
		shells = true, weight = 18.0, name = "MINIGUN", what = "you barely walk while firing", floor = 8, price = 3000, damage = 45, spread = 0.035, bloom = 1.3, delay = 0.045, auto = true, mag = 150, reserve = 600, reload = 4.2, walk = 0.45, glow = "ff5a4a",
		muzzle = -0.7,
		pap = {name = "GRAVEDIGGER", what = "never reloads, but the barrels can overheat", damage = 80, mag = 999, reserve = 0, heat = 0.011},
	},
	# Sold on stands from the floor in `floor` on, and in the mystery box.
	crossbow = { # flies: how fast the crossbow's bolts go, in m/s.
		weight = 4.5, name = "CROSSBOW", what = "bolts pin enemies to walls", floor = 7, price = 2000, mode = "arrow", bolt = true, flies = 62.0, damage = 330, nail = true, delay = 0.4, mag = 1, reserve = 24, reload = 2.0, glow = "ff6a3a",
		muzzle = -0.55,
		pap = {name = "HEARTSTOPPER", what = "three bolts at once, through two", damage = 420, pellets = 3, spread = 0.045, pierce = 1, reserve = 36},
	},
	bow = { # draw: seconds to draw the bow all the way
		weight = 1.3, name = "GRAVE BOW", what = "hold to draw, let go to shoot", floor = 9, price = 2500, mode = "draw", flies = 54.0, damage = 300, draw = 0.85, delay = 0.15, mag = 1, reserve = 30, reload = 0.6, walk = 0.75, glow = "9dff6a",
		muzzle = -0.4,
		pap = {name = "LONG GOODBYE", what = "quick to draw, goes through six", damage = 650, draw = 0.45, pierce = 5, flies = 80.0, reserve = 48},
		again = {what = "a chain that cuts, lean to tilt the chain", volley = 3, mag = 3, reserve = 96},
	},
	hangman = { # one shot is a rope with two ends (ropes.gd). slams: what the two ends do to each other. haul: how hard the knot pulls
		weight = 6.5, name = "HANGMAN'S ROPE", what = "ties two enemies together, or one to a wall", floor = 4, price = 1600, mode = "rope", report = "hangman", damage = 45, slams = 95, haul = 1.0, delay = 0.28, mag = 2, reserve = 20, reload = 2.6, glow = "e8b04a",
		muzzle = -0.5,
		pap = {name = "THE LONG DROP", what = "pulls harder, breaks more bones", damage = 90, slams = 220, haul = 1.35, mag = 4, reserve = 36},
		again = {what = "barbed rope that cuts the crowd", slams = 520, haul = 1.6, barbs = true},
	},
	# Wonder weapons: mystery box only.
	tesla = {
		weight = 9.0, name = "TESLA COIL", what = "lightning that jumps to 8 zombies", wonder = true, mode = "arc", damage = 260, chain = 8, delay = 0.6, mag = 10, reserve = 60, reload = 2.4, glow = "7ab8ff",
		muzzle = -0.5,
		pap = {name = "THE LAST VOLT", what = "lightning jumps to 14 zombies", damage = 600, chain = 14, mag = 16, reserve = 96},
	},
	gravity = {
		weight = 7.5, name = "GRAVITY GUN", what = "hurls enemies, a friend, or yourself", wonder = true, mode = "well", damage = 250, radius = 7.0, delay = 0.35, mag = 4, reserve = 24, reload = 2.4, glow = "b06bff",
		muzzle = -0.45,
		pap = {name = "EVENT HORIZON", what = "pulls from much further away", damage = 800, radius = 11.0, mag = 8, reserve = 40},
	},
	scythe = {
		weight = 5.0, name = "SOUL SCYTHE", what = "cuts all in front of you, and heals", wonder = true, mode = "swing", damage = 350, reach = 3.8, heal = 8, delay = 0.62, auto = true, mag = 0, reserve = 0, reload = 1.0, run = 1.1, glow = "6bffd0",
		muzzle = -0.6,
		pap = {name = "THE HARVEST", what = "longer reach, twice the healing", damage = 900, reach = 5.5, heal = 15},
	},
	glutton = { # a living gun (glutton.gd): how much of the damage a shot does depends on how full the gun is. bursts: radius of what a full shot blows apart. heals: with each meal
		weight = 4.6, name = "HUNGRY GUN", what = "kills feed the gun. No kills, and the gun bites", wonder = true, report = "sawed_off", damage = 120, pierce = 0, knock = 9.0, delay = 0.44, mag = 6, reserve = 42, reload = 2.0, glow = "ff3a2a",
		muzzle = -0.4,
		pap = {name = "GLUTTONY", what = "full, each shot bursts in the crowd", damage = 210, mag = 8, reserve = 64, bursts = 2.6},
		again = {what = "bursts, and each meal heals you", heals = 5},
	},
	bone = { # a bare frame. What the gun does comes from the bones of the dead (bones.gd). heads: how much more a head takes. melts, grows, returns, heals: in bones.gd
		weight = 3.0, name = "BONE GUN", what = "put the bones of the dead on the gun with F", wonder = true, bones = true, report = "nail_gun", damage = 62, delay = 0.3, spread = 0.006, mag = 10, reserve = 120, reload = 1.7, glow = "ffcf7a",
		muzzle = -0.295,
		pap = {name = "FAMILY TOMB", what = "every bone does more", damage = 125, mag = 16, reserve = 200},
	},
	freeze = {
		weight = 6.0, name = "FREEZE RAY", what = "freezes and shatters enemies", wonder = true, mode = "frost", damage = 6, chill = 0.2, pierce = 1, delay = 0.08, auto = true, mag = 60, reserve = 300, reload = 2.3, glow = "a8f0ff", shatter = 150,
		muzzle = -0.5,
		pap = {name = "ABSOLUTE ZERO", what = "freezes twice as fast, through six", damage = 14, chill = 0.4, pierce = 5, mag = 100, reserve = 500, shatter = 500},
	},
}

const FITS := Fits.ALL # what the gunsmith can put on guns

# One number of a gun, that many times as big. Everything has a type, because the other thread makes guns as well (`Gore.later`). whole: a whole number stays whole.
static func grows(stats: Dictionary, key: String, by: float, whole := true) -> void:
	var was: float = stats[key]
	var now := was * by
	if whole and stats[key] is int:
		stats[key] = int(now)
	else:
		stats[key] = now

# A gun the player can hold. "stats" is what the gun can do at the gun's Black Forge level.
static func make(id: String, level := 0, fit := "", extras := {}) -> Dictionary:
	extras = Extras.beside(extras, fit)
	var stats: Dictionary = ALL[id].duplicate()
	if level > 0:
		stats.merge(ALL[id].pap, true)
		stats.glow = LEVEL_COLORS[level]
	if level > 1:
		var plain: String = stats.name
		stats.name = plain + " II"
		grows(stats, "damage", 2.0)
		grows(stats, "reserve", 1.5)
		if stats.has("heat"):
			grows(stats, "heat", 0.6, false)
		else:
			grows(stats, "mag", 1.5)
		for key: String in ["blast", "shove", "pop", "fuse", "radius"]:
			if stats.has(key):
				grows(stats, key, 1.3, false)
		for key: String in ["chain", "ricochet", "shatter"]:
			if stats.has(key):
				grows(stats, key, 2.0)
		stats.merge(ALL[id].get("again", {}), true)
	if fit:
		Fits.alter(stats, fit)
	if stats.has("dual"):
		extras = Extras.in_one_hand(extras)
	if extras:
		Extras.alter(stats, extras)
	return {id = id, level = level, stats = stats, ammo = stats.mag, reserve = stats.reserve, fit = fit, extras = extras}

# The wall gun for a floor: each new gun as the gun unlocks, then a random gun.
static func for_floor(n: int, rng: RandomNumberGenerator) -> String:
	var open: Array[String] = []
	for id: String in ALL:
		if not ALL[id].has("wonder") and ALL[id].floor > 0 and ALL[id].floor <= n:
			if ALL[id].floor == n:
				return id
			open.append(id)
	return open[rng.randi_range(0, open.size() - 1)]

# A gun lying on one side, this long and centred, for showing off.
static func displayed(id: String, level: int, long: float, most := 1.8, fit := "") -> Node3D:
	var gun := model(id, level, false, fit)
	var size := extent(gun)
	var flat := Basis(Vector3.BACK, PI / 2) if size.size.x > size.size.y else Basis.IDENTITY # a crossbow lies with the back to the wall
	var turned := Transform3D(flat, Vector3.ZERO) * size
	var big := minf(minf(most, long / turned.size.z), long * 0.75 / turned.size.y)
	gun.basis = (Basis(Vector3.UP, PI / 2) * flat).scaled(Vector3.ONE * big)
	gun.position = -(gun.basis * size.get_center())
	var root := Node3D.new()
	root.add_child(gun)
	root.set_meta("thick", turned.size.x * big)
	return root

# What a gun does, for the pause menu and before the player buys: what's special about the gun, then the gun's numbers.
static func about(id: String, level: int, fit := "") -> Array[String]:
	var stats: Dictionary = make(id, level, fit).stats
	var lines: Array[String] = []
	if stats.has("what"):
		lines.append(stats.what)
	if fit and stats.get("what") != FITS[fit].what:
		lines.append(FITS[fit].what)
	var numbers: Array[String] = ["damage %d%s" % [stats.damage, " x %d" % stats.get("pellets", stats.get("volley")) if stats.has("pellets") or stats.has("volley") else ""]]
	if stats.mag:
		numbers.append("magazine %d" % stats.mag)
	lines.append(", ".join(numbers))
	return lines

# What the next Black Forge does to the gun: the new name and what's special, then each number that changes.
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

static var built := {} # [gun, level, hands, attachment]: one of each, for copying
static var made := {} # [gun or attachment, level]: the meshes of the gun's groups. Cutting the meshes out of small blocks (forge.gd) takes longer than a frame
static var coming := {} # what the other thread is making for the gunsmith's wall

static func model(id: String, level := 0, hands := true, fit := "") -> Node3D:
	var key := [id, level, hands, fit]
	if key not in built and hands:
		built[key] = assemble(id, level, fit)
	elif key not in built: # the same one, let go of
		built[key] = model(id, level, true, fit)
		for hand: String in ["left", "right", "fresh"]:
			if built[key].has_node(hand):
				built[key].get_node(hand).free()
	return built[key].duplicate()

static func assemble(id: String, level: int, fit := "") -> Node3D:
	var gun := meshes(id, level)
	var root := Armory.model(id, gun, meshes(fit, level) if fit else {}, FITS[fit] if fit else {})
	if make(id, level).stats.has("glow"):
		root.set_meta("glow", Color(make(id, level).stats.glow))
	if "sights" in gun:
		var about := sights_of(id, level)
		var sights := Node3D.new()
		sights.name = "sights"
		sights.add_child(Armory.shown(gun.sights))
		sights.get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if about.has("lens"):
			sights.add_child(glass(about.optic, about.lens[0], about.lens[1]))
		root.add_child(sights)
		root.set_meta("sight", about.sight)
		root.set_meta("optic", about.optic)
		if about.has("front"):
			root.set_meta("front", about.front)
	return root

# The meshes of a gun or an attachment. A mesh that wasn't made ahead is made now, and making a mesh now costs a late frame.
static func meshes(id: String, level: int) -> Dictionary:
	if [id, level] not in made:
		keep(Gore.alone(work_for(id, level)), [id, level])
	return made[[id, level]]

# Makes the meshes of a special attachment without the gun (rack.gd) on the other thread. True once the meshes are there.
static func ready_alone(fit: String, level: int) -> bool:
	var key := [fit + " alone", level]
	if key in made:
		return true
	if key not in coming:
		coming[key] = true
		Gore.later(work_for(key[0], level), keep.bind(key))
	return false

# The work that makes the meshes. The pieces of a special attachment without the gun are worked out here, on the main thread, and only the cutting is left.
static func work_for(id: String, level: int) -> Callable:
	if not id.ends_with(" alone"):
		return forge.bind(id, level)
	var fit := id.trim_suffix(" alone")
	var own := []
	var all := Rack.pieces(fit)
	for i in all.size():
		for b: Array in all[i]:
			var part: Array = b[2].duplicate()
			part.resize(maxi(part.size(), 4))
			part[3] = "piece%d" % i
			own.append(part)
	return Armory.Forge.build.bind(own, {}, Color(make(FITS[fit].gun, level).stats.glow), level, FITS[fit].get("cell", Armory.Forge.CELL))

static func keep(all: Dictionary, key: Array) -> void:
	coming.erase(key)
	if key in made:
		return
	made[key] = Armory.meshes(all)
	for n: String in all:
		if n.begins_with("glove"):
			Armory.gloves[n] = made[key][n]
			made[key].erase(n)

# Everything there is to cut, on another thread: only looks things up, and touches nothing.
static func forge(id: String, level: int) -> Dictionary:
	if id in FITS:
		var gun: String = FITS[id].gun
		var pivots: Dictionary = FITS[id].get("pivots", {}).duplicate()
		for part: Array in Armory.MODELS[gun].parts: # what the gun has as well lies where the gun's own is
			var n: String = part[3] if part.size() > 3 and part[3] else "body"
			pivots[n] = Armory.MODELS[gun].get("pivots", {}).get(n, Vector3.ZERO)
		return Armory.Forge.build(FITS[id].parts, pivots, Color(make(gun, level).stats.glow), level, FITS[id].get("cell", Armory.Forge.CELL))
	var look: Dictionary = Armory.MODELS[id]
	var parts: Array = look.parts + (look.get("second", []) if level > 1 else [])
	parts += sights_of(id, level).get("parts", [])
	if look.get("reload", {}).has("mag") and look.get("events", []).any(func(e: Array) -> bool: return e[1] == "shells"):
		parts += Armory.empties_of(id)
	if id == "bow" and level > 1:
		parts += Armory.links()
	var all: Dictionary = Armory.Forge.build(parts, look.get("pivots", {}), Color(make(id, level).stats.glow), level, look.get("cell", Armory.Forge.CELL))
	for how: Array in Armory.grips(id) if level == 0 else []: # and the hands that hold the gun
		all[Armory.glove(how[0], how[1], how[2])] = Armory.sew(how[0], how[1], how[2])
	return all

# Makes the rest while nothing waits for the meshes, one after another on the other thread: guns of the first floors first. Not in the
# tests, which would do nothing else for a second each.
static func make_ahead() -> void:
	if Gore.at_once or DisplayServer.get_name() == "headless":
		return
	var todo := []
	for level in MAX_LEVEL + 1:
		for id: String in ALL.keys() + FITS.keys():
			if [id, level] not in made:
				todo.append([id, level])
	next_of(todo)

static func next_of(todo: Array) -> void:
	while todo and todo[0] in made:
		todo.pop_front()
	if todo:
		var key: Array = todo.pop_front()
		Gore.later(forge.bind(key[0], key[1]), func(all: Dictionary) -> void:
			keep(all, key)
			next_of(todo))

# The empties a gun throws out, each a mesh.
static func empties(id: String, level: int) -> Array:
	var gun := meshes(id, level)
	return gun.keys().filter(func(n: String) -> bool: return n.begins_with("empty")).map(func(n: String) -> Mesh: return gun[n])

# How big a node is, with everything inside.
static func extent(of: Node3D) -> AABB:
	var size := AABB()
	for m: GeometryInstance3D in of.find_children("*", "GeometryInstance3D", true, false):
		if not m is MeshInstance3D and not m.has_meta("size"): # copies say how big all copies together are (batch in boxes.gd)
			continue
		var at := Transform3D.IDENTITY
		var up: Node3D = m
		while up != of:
			at = up.transform * at
			up = up.get_parent()
		var box: AABB = at * (m.get_meta("size") if m.has_meta("size") else m.get_aabb())
		size = size.merge(box) if size else box
	return size

# How much of the gun's damage is left this far away. The damage drops quickly at first.
static func at_range(stats: Dictionary, far: float) -> float:
	if not stats.has("fade"):
		return 1.0
	return lerpf(1, stats.fade[2], pow(clampf(inverse_lerp(stats.fade[0], stats.fade[1], far), 0, 1), 0.55))

# How high the gun is at some point along the gun.
static func top_at(id: String, z: float) -> float:
	var top := -1.0
	for part: Array in Armory.MODELS[id].parts:
		var size: Vector3 = part[1]
		var at: Vector3 = part[2]
		var turned: Vector3 = part[4] if part.size() > 4 else Vector3.ZERO
		if turned == Vector3.ZERO and absf(at.z - z) <= size.z / 2 + 0.01 and absf(at.x) < 0.05:
			top = maxf(top, at.y + size.y / 2)
	return top

# What the player aims with: the boxes the sights are made of, "sight": the point the player looks through, "optic": what kind the optic is, and the optic's glass if there is one.
static func sights_of(id: String, level: int) -> Dictionary:
	var stats: Dictionary = make(id, level).stats
	var mode: String = stats.get("mode", "")
	if mode == "swing" or mode == "draw" or stats.has("dual"):
		return {}
	var kind: String = OPTICS.get(id, "iron") if level else "iron"
	var made_of := []
	var add := func(size: Vector3, at: Vector3, code: String, turn := 0.0) -> void:
		made_of.append([code, size, at, "sights", Vector3(0, 0, turn)])
	var front: float = stats.muzzle
	front += 0.03 if id != "pistol" else 0.11
	var back := 0.02 if id != "gravity" else 0.13
	while top_at(id, front) < -0.5: # some guns have nothing in the middle at the front, and the sight has to stand on something
		front += 0.01
	var line := -1.0
	for i in 12: # clear of everything between the sights
		line = maxf(line, top_at(id, lerpf(front, back, i / 11.0)))
	var deck := maxf(top_at(id, back), 0)
	var all := {parts = made_of, optic = kind}
	if kind == "iron":
		line = add_irons(add, IRONS.get(id, "post"), line, front, back, top_at(id, front), deck)
		all.front = front
	else:
		back = -0.06
		line = add_optic(add, all, kind, maxf(line, deck), deck, back)
	all.sight = Vector3(0, line, back)
	return all

# line: how high the gun is between the irons, so nothing is in the way. foot and deck: what the irons stand on, front and back.
# Returns the height you look along.
static func add_irons(add: Callable, kind: String, line: float, front: float, back: float, foot: float, deck: float) -> float:
	var black := "k"
	var steel := "d"
	var lit := "g"
	var stem := func(x: float, z: float, from: float, to: float, wide: float, mat: String) -> void:
		add.call(Vector3(wide, to - from + 0.004, 0.012), Vector3(x, (from + to) / 2 - 0.002, z), mat)
	var ring := func(y: float, z: float, radius: float, thick: float, mat: String) -> void:
		for k in 8:
			var way := Vector2.from_angle(TAU * k / 8)
			add.call(Vector3(thick, radius * 0.83 + thick * 0.4, 0.01), Vector3(way.x * radius, y + way.y * radius, z), mat, TAU * k / 8)
	var notch := func(high: float, wide: float, mat: String) -> void:
		for side: float in [-1, 1]:
			add.call(Vector3(0.013, high - deck + 0.008, 0.014), Vector3(side * wide, (high + deck) / 2 + 0.002, back), mat)
		add.call(Vector3(wide * 2 + 0.013, maxf(high - deck - 0.012, 0.004), 0.014), Vector3(0, (high - 0.012 + deck) / 2, back), mat)
	match kind:
		"bead": # brass, and nothing at the back but a groove
			line += 0.01
			stem.call(0, front, foot, line, 0.005, "b")
			add.call(Vector3(0.012, 0.012, 0.012), Vector3(0, line, front), "b")
			for side: float in [-1, 1]:
				add.call(Vector3(0.01, 0.01, 0.06), Vector3(side * 0.015, deck + 0.003, back), "s")
		"ramp": # up to a red blade
			line += 0.02
			for k in 5:
				add.call(Vector3(0.012, (line - foot) * (5 - k) / 6.0, 0.016), Vector3(0, foot + (line - foot) * (5 - k) / 12.0, front + k * 0.015), "s")
			add.call(Vector3(0.007, 0.012, 0.018), Vector3(0, line - 0.005, front), "!ff3a2a 1.6")
			for side: float in [-1, 1]:
				add.call(Vector3(0.02, line - deck + 0.004, 0.022), Vector3(side * 0.0165, (line + deck) / 2, back), "s")
			add.call(Vector3(0.05, line - deck - 0.01, 0.022), Vector3(0, (line + deck) / 2 - 0.006, back), "s")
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
			stem.call(0, front, foot, line - 0.02, 0.014, "y")
			for side: float in [-1, 1]:
				add.call(Vector3(0.006, 0.05, 0.012), Vector3(side * 0.024, line, front), "y")
				add.call(Vector3(0.054, 0.006, 0.012), Vector3(0, line + side * 0.024, front), "y")
				add.call(Vector3(0.014, 0.003, 0.01), Vector3(side * 0.015, line, front), black)
			notch.call(line - 0.012, 0.024, black)
			add.call(Vector3(0.036, 0.009, 0.012), Vector3(0, line - 0.02, back), "!8dff3a 0.9")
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
		"loop": # a turn of copper with a hot wire across the loop
			line += 0.03
			stem.call(0, front, foot, line - 0.024, 0.01, "b")
			ring.call(line, front, 0.027, 0.006, "u")
			add.call(Vector3(0.05, 0.002, 0.004), Vector3(0, line, front), lit)
			add.call(Vector3(0.002, 0.024, 0.004), Vector3(0, line - 0.014, front), lit)
			for side: float in [-1, 1]:
				stem.call(side * 0.02, back, deck, line - 0.004, 0.006, "u")
				add.call(Vector3(0.012, 0.012, 0.012), Vector3(side * 0.02, line, back), "b")
		"claws": # two at each end, and you aim between the tips
			line += 0.04
			for end: Array in [[front, foot, 0.013, 1.0], [back, deck, 0.021, 0.8]]:
				var z: float = end[0]
				var low: float = end[1]
				var wide: float = end[2]
				for side: float in [-1, 1]:
					var high := line - low
					add.call(Vector3(0.01, high * 0.62, 0.016), Vector3(side * (wide + 0.012), low + high * 0.3, z), "o", side * -0.35)
					add.call(Vector3(0.008, high * 0.5, 0.012), Vector3(side * (wide + 0.009), low + high * 0.76, z), "o", side * 0.45)
					add.call(Vector3(0.007, 0.007, 0.012), Vector3(side * wide, line, z), lit)
				add.call(Vector3(wide * 2 + 0.03, 0.008, 0.02), Vector3(0, low + 0.002, z), "d")
		"fangs", "tusks": # a peak of ice seen through a gap, or the same of bone
			var tooth := "e" if kind == "fangs" else "o"
			line += 0.024
			for side: float in [-1, 1]:
				add.call(Vector3(0.008, line - foot + 0.01, 0.012), Vector3(side * 0.011, (line + foot) / 2 - 0.002, front), tooth, side * 0.42)
				add.call(Vector3(0.01, line - deck + 0.014, 0.014), Vector3(side * 0.023, (line + deck) / 2 + 0.002, back), tooth, side * -0.3)
			add.call(Vector3(0.005, 0.006, 0.013), Vector3(0, line - 0.001, front), lit)
			add.call(Vector3(0.036, 0.008, 0.014), Vector3(0, deck + 0.003, back), steel)
		_:
			line += 0.022
			stem.call(0, front, foot, line, 0.007, black)
			add.call(Vector3(0.005, 0.005, 0.013), Vector3(0, line + 0.002, front), lit) # a dot of light on the post
			notch.call(line, 0.0165, black)
			for side: float in [-1, 1]: # and a dot on each side of the notch, to line the dots up
				add.call(Vector3(0.005, 0.005, 0.003), Vector3(side * 0.0165, line - 0.006, back + 0.0075), "!e8e6da 0.8")
	return line

# What an optic is built of, with the glass (lens.gd) apart so that the glass can glow. line: how high the gun is there, back: where the player looks
# through. Returns the height of the middle.
static func add_optic(add: Callable, all: Dictionary, kind: String, line: float, deck: float, back: float) -> float:
	var black := "k"
	var steel := "d"
	var lit := "g"
	var tube := func(y: float, radius: float, thick: float, long: float, z: float, mat: String) -> void: # round, or nearly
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
			add.call(Vector3(0.018, 0.026, 0.026), Vector3(0.05, line, back), black) # the battery, and the knob that sets the optic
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
			for way: Vector2 in [Vector2.UP, Vector2.LEFT]: # caps over the screws that set the optic
				add.call(Vector3(0.024, 0.024, 0.024), Vector3(-way.x * 0.053, line - way.y * 0.053, back - 0.012), black)
				add.call(Vector3(0.018, 0.018, 0.018), Vector3(-way.x * 0.062, line - way.y * 0.062, back - 0.012), steel)
			add.call(Vector3(0.007, 0.005, 0.03), Vector3(0, line + 0.054, back - 0.042), lit)
			add.call(Vector3(0.007, 0.005, 0.016), Vector3(0, line + 0.054, back + 0.012), lit)
			foot.call(line - 0.04, 0.034, 0.07)
			at = back + 0.036
	all.lens = [size, Vector3(0, line, at)]
	return line

static func glass(kind: String, size: Vector2, at: Vector3) -> MeshInstance3D:
	var pane := MeshInstance3D.new()
	pane.name = "lens"
	pane.mesh = QuadMesh.new()
	pane.mesh.size = size * 2
	pane.material_override = Lens.look(kind, false)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pane.position = at
	return pane
