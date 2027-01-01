extends RefCounted
# The standard attachments of every weapon (issue 43). No part goes on every gun: each weapon has parts that make sense on that weapon, drawn for that
# weapon (the user, 2026-12-27: one long barrel between the two barrels of the sawed-off was nonsense). extras.gd puts the parts on and says what the parts do.
# A weapon has one part in each place, and a special attachment (fits.gd) takes a place, too.

const Armory := preload("res://game/armory.gd")
const Bones := preload("res://game/bones.gd")
const DARK := "23282c"
const STEEL := "5a636a"
const BRIGHT := "c8d2d6"
const BRASS := "b8892f"
const COPPER := "a8582c"
const LEATHER := "4c3524"
const RED := "8c1d12"
const RUBBER := "17181a"
const BONE := "cfc4a4"
const HOLE := "050506"

# part: {gun, place, name, what, price, times: numbers of the gun that the part multiplies, sets: numbers that the part replaces, longer: metres that the
# muzzle comes further out, light: "torch" or "laser", lens: where the light comes out, hold: where the player's left hand goes,
# boxes: [size, middle, colour ("!" is a light), group of the gun that the box moves with, turn], all as the gun sees the boxes}
static var ALL: Dictionary = build()

static func of(gun: String) -> Array:
	return ALL.keys().filter(func(part: String) -> bool: return ALL[part].gun == gun and not ALL[part].has("grown")) # nobody sells the bones of the bone gun (bones.gd)

# --- Shapes that several weapons use, each time in other sizes ---

static func box(size: Vector3, middle: Vector3, colour: String, group := "", turn := Vector3.ZERO) -> Array:
	return [size, middle, colour, group, turn]

# A lamp with a clamp to the gun. side: which side the gun is on, seen from the lamp.
static func torch(at: Vector3, clamp: Vector3, group := "") -> Array:
	return [box(Vector3(0.03, 0.03, 0.1), at, DARK, group), box(Vector3(0.038, 0.038, 0.03), at + Vector3(0, 0, -0.055), STEEL, group), box(Vector3(0.028, 0.028, 0.006), at + Vector3(0, 0, -0.072), "!fff2d0", group),
		box(Vector3(0.012, 0.012, 0.02), at + Vector3(0, 0.02, 0.02), RED, group), box(Vector3(0.034, 0.034, 0.01), at + Vector3(0, 0, 0.03), STEEL, group), box(Vector3(0.02, 0.02, 0.03) + clamp.abs(), at + clamp, DARK, group)]

static func laser(at: Vector3, clamp: Vector3, group := "") -> Array:
	return [box(Vector3(0.026, 0.03, 0.07), at, DARK, group), box(Vector3(0.03, 0.01, 0.05), at + Vector3(0, 0.016, 0), STEEL, group), box(Vector3(0.012, 0.012, 0.008), at + Vector3(0, 0, -0.038), "!ff2a1a", group),
		box(Vector3(0.008, 0.008, 0.012), at + Vector3(0, 0.022, 0.012), "!ff2a1a", group), box(Vector3(0.016, 0.018, 0.026) + clamp.abs(), at + clamp, DARK, group)]

static func foregrip(at: Vector3) -> Array:
	var turn := Vector3(-0.22, 0, 0)
	return [box(Vector3(0.034, 0.018, 0.075), at, STEEL), box(Vector3(0.03, 0.095, 0.036), at + Vector3(0, -0.052, 0.006), DARK, "", turn), box(Vector3(0.034, 0.014, 0.04), at + Vector3(0, -0.075, 0.011), RUBBER, "", turn),
		box(Vector3(0.034, 0.014, 0.04), at + Vector3(0, -0.045, 0.004), RUBBER, "", turn), box(Vector3(0.034, 0.014, 0.044), at + Vector3(0, -0.1, 0.017), STEEL, "", turn)]

# A longer barrel, from there on.
static func barrel(at: Vector3, long: float, wide: float, group := "") -> Array:
	return [box(Vector3(wide, wide, long), at + Vector3(0, 0, -long / 2), DARK, group), box(Vector3(wide + 0.008, wide + 0.008, 0.018), at + Vector3(0, 0, -0.005), STEEL, group),
		box(Vector3(wide + 0.008, wide + 0.008, 0.022), at + Vector3(0, 0, 0.012 - long), STEEL, group), box(Vector3(wide * 0.6, wide * 0.6, 0.004), at + Vector3(0, 0, -long - 0.001), HOLE, group)]

# A block with two ports on each side that throw the fire aside (`vents`), and a bright plate before, between and behind the ports.
static func brake(at: Vector3, long: float, wide: float) -> Array:
	var all := [box(Vector3(wide, wide, long), at + Vector3(0, 0, -long / 2), DARK), box(Vector3(wide * 0.55, wide * 0.55, 0.004), at + Vector3(0, 0, -long - 0.001), HOLE)]
	for p: float in [0.3, 0.7]:
		all.append(box(Vector3(wide + 0.004, wide * 0.5, long * 0.22), at + Vector3(0, wide * 0.05, -long * p), HOLE))
	for p: float in [0.07, 0.5, 0.93]:
		all.append(box(Vector3(wide + 0.01, wide * 0.94, long * 0.13), at + Vector3(0, 0, -long * p), BRIGHT))
	return all

# Where the fire leaves the gun on both sides, seen from the muzzle: the middle between the two ports of each pair. [] for a gun without a brake.
static func vents(extras: Dictionary, muzzle: float) -> Array:
	var on: String = extras.get("muzzle", "")
	if not on.ends_with("_comp"):
		return []
	return ALL[on].boxes.slice(2, 4).map(func(b: Array) -> Vector3: return Vector3(b[0].x / 2, b[1].y - 0.02, b[1].z - muzzle))

# Bands of leather or tape round something slanted. size: of what is wrapped.
static func bands_round(middle: Vector3, size: Vector3, slant: float, colour: String) -> Array:
	var all := []
	var turn := Basis(Vector3.RIGHT, slant)
	for k in 5:
		var high := size.y / 5
		all.append(box(Vector3(size.x + (0.006 if k % 2 else 0.002), high * 0.92, size.z + (0.006 if k % 2 else 0.002)), middle + turn * Vector3(0, size.y / 2 - high * (k + 0.5), 0), colour if k % 2 else Color(colour).darkened(0.25).to_html(false), "", Vector3(slant, 0, 0)))
	return all

# A ring of so many slabs round the way the gun points.
static func ring(at: Vector3, wide: float, deep: float, colour: String, group := "", slabs := 4) -> Array:
	var all := []
	for k in slabs:
		all.append(box(Vector3(wide, wide * 0.414, deep), at, colour, group, Vector3(0, 0, k * PI / slabs)))
	return all

# On each claw of the gravity gun a steel sleeve and a longer point, exactly as the claw's own pieces lie: at another angle the prongs went across through the claws (the user).
static func prongs() -> Array:
	var all := []
	for k in 3:
		var claw: Array = Armory.MODELS.gravity.parts.filter(func(p: Array) -> bool: return p.size() > 4 and p[3] == "prong%d" % k)
		var finger: Array = claw[1]
		var tip: Array = claw[2]
		all.append(box(finger[1] + Vector3(0.012, 0.012, -0.05), finger[2], STEEL, finger[3], finger[4]))
		var end: Vector3 = tip[2] + Basis.from_euler(tip[4]) * Vector3.FORWARD * tip[1].z / 2
		var on := Basis.from_euler(tip[4] * 0.25) * Vector3.FORWARD # hardly inwards any more, or the three points would meet
		all.append(box(tip[1] + Vector3(0.01, 0.01, -0.02), tip[2], STEEL, tip[3], tip[4]))
		all.append(box(Vector3(0.018, 0.018, 0.12), end + on * 0.05, DARK, tip[3], tip[4] * 0.25))
		all.append(box(Vector3(0.024, 0.024, 0.03), end + on * 0.115, "!b06bff", tip[3], tip[4] * 0.25))
	return all

# The lowest block of the gun's magazine, or an empty list.
static func foot_of_mag(id: String) -> Array:
	var foot := []
	for p: Array in Armory.MODELS[id].parts:
		if p.size() > 3 and p[3] == "mag" and (not foot or p[2].y - p[1].y / 2 < foot[2].y - foot[1].y / 2):
			foot = p
	return foot

# More magazine where the gun's magazine ends, with the same slant and as thick as that magazine (the user: straight down from the slanted grip of the pistol
# looked wrong).
static func more_mag(id: String, look: Array) -> Array:
	var foot := foot_of_mag(id)
	var turn: Vector3 = foot[4] if foot.size() > 4 else Vector3.ZERO
	var body: Array = foot
	for p: Array in Armory.MODELS[id].parts: # the longest block with that slant
		if p.size() > 3 and p[3] == "mag" and p[1].y > body[1].y and (p[4] if p.size() > 4 else Vector3.ZERO) == turn:
			body = p
	var thick := Vector3((body[1].x + 0.004) / 0.04, 1, (body[1].z + 0.004) / 0.062)
	var slant := Basis.from_euler(turn)
	var top: Vector3 = foot[2] + slant * Vector3(0, 0.012 - foot[1].y / 2, 0)
	return look.map(func(b: Array) -> Array: return box(b[0] * thick, top + slant * (b[1] * thick), b[2], "mag", turn))

const LONG_MAG := [[Vector3(0.04, 0.11, 0.062), Vector3(0, -0.05, 0), DARK], [Vector3(0.044, 0.014, 0.066), Vector3(0, -0.02, 0), STEEL], [Vector3(0.044, 0.014, 0.066), Vector3(0, -0.06, 0), STEEL], [Vector3(0.046, 0.018, 0.068), Vector3(0, -0.105, 0), "8a6a2c"]]
const PULL_TAB := [[Vector3(0.042, 0.02, 0.06), Vector3(0, -0.006, 0), RED], [Vector3(0.012, 0.05, 0.05), Vector3(0, -0.035, 0), RED], [Vector3(0.036, 0.012, 0.05), Vector3(0, -0.062, 0), STEEL]]

# --- Weapon by weapon ---

static func build() -> Dictionary:
	var all := {}
	var add := func(gun: String, id: String, place: String, name: String, what: String, price: int, boxes: Array, more := {}) -> void:
		all["%s_%s" % [gun, id]] = {gun = gun, place = place, name = name, what = what, price = price, boxes = boxes}.merged(more)
	var lit := func(gun: String, place: String, at: Vector3, clamp: Vector3, group := "", tighter := {spread = 0.65}) -> void: # a flashlight or a laser
		add.call(gun, "torch", place, "FLASHLIGHT", "lights up the dark where you point", 600, torch(at, clamp, group), {light = "torch", lens = at + Vector3(0, 0, -0.08)})
		add.call(gun, "laser", place, "LASER", "a red dot where shots land" + {spread = ", 35% tighter spread", delay = ", fires 5% faster", draw = ", draws 5% faster"}.get(tighter.keys()[0] if tighter else "", ""), 800, laser(at, clamp, group), {light = "laser", lens = at + Vector3(0, 0, -0.045), times = tighter})

	# The pistol has one rail, under the barrel: a light, a laser or a grip.
	lit.call("pistol", "rail", Vector3(0, -0.076, -0.185), Vector3(0, 0.018, 0), "", {})
	add.call("pistol", "foregrip", "rail", "FOREGRIP", "a handle for your left hand, 35% less recoil", 700, foregrip(Vector3(0, -0.062, -0.185)), {times = {kick = 0.65}, hold = Vector3(0, -0.117, -0.177)})
	add.call("pistol", "comp", "muzzle", "COMPENSATOR", "25% less recoil", 700, brake(Vector3(0, 0.021, -0.288), 0.06, 0.046), {times = {kick = 0.75}, longer = 0.06})
	add.call("pistol", "long", "muzzle", "LONG BARREL", "20% more damage", 1000, barrel(Vector3(0, 0.02, -0.285), 0.12, 0.03), {times = {damage = 1.2}, longer = 0.12})
	add.call("pistol", "mag", "mag", "LONG MAGAZINE", "50% more rounds, but reloads 20% slower", 900, more_mag("pistol", LONG_MAG), {times = {mag = 1.5, reload = 1.2}})
	add.call("pistol", "quick", "mag", "PULL TAB", "reloads 33% faster", 800, more_mag("pistol", PULL_TAB), {times = {reload = 0.67}})
	add.call("pistol", "wrap", "grip", "LEATHER WRAP", "15% less recoil", 500, bands_round(Vector3(0, -0.1, 0.042), Vector3(0.056, 0.115, 0.066), -0.2, LEATHER), {times = {kick = 0.85}})

	# Two barrels, so everything at the muzzle comes twice.
	lit.call("sawed_off", "side", Vector3(-0.074, 0.02, -0.3), Vector3(0.016, 0, 0), "barrels", {spread = 0.85})
	add.call("sawed_off", "choke", "muzzle", "CHOKE TUBES", "buckshot stays together, and hits further away", 1200, ring(Vector3(-0.0265, 0.022, -0.53), 0.052, 0.07, STEEL, "barrels") + ring(Vector3(0.0265, 0.022, -0.53), 0.052, 0.07, STEEL, "barrels")
		+ ring(Vector3(-0.0265, 0.022, -0.505), 0.058, 0.016, BRASS, "barrels") + ring(Vector3(0.0265, 0.022, -0.505), 0.058, 0.016, BRASS, "barrels") + [box(Vector3(0.024, 0.024, 0.004), Vector3(-0.0265, 0.022, -0.566), HOLE, "barrels"), box(Vector3(0.024, 0.024, 0.004), Vector3(0.0265, 0.022, -0.566), HOLE, "barrels")],
		{sets = {spread = 0.055, choke = 0.35, fade = [8.0, 24.0, 0.12]}, longer = 0.07})
	add.call("sawed_off", "long", "muzzle", "LONG BARRELS", "hits further away, 15% tighter spread", 1100, barrel(Vector3(-0.0265, 0.022, -0.495), 0.2, 0.05, "barrels") + barrel(Vector3(0.0265, 0.022, -0.495), 0.2, 0.05, "barrels")
		+ [box(Vector3(0.012, 0.012, 0.2), Vector3(0, 0.05, -0.595), STEEL, "barrels"), box(Vector3(0.112, 0.058, 0.02), Vector3(0, 0.022, -0.6), BRASS, "barrels")], {sets = {fade = [9.0, 26.0, 0.12]}, times = {spread = 0.85}, longer = 0.2})
	var shells := [box(Vector3(0.008, 0.052, 0.088), Vector3(-0.055, 0.004, 0.036), LEATHER)]
	for k in 4:
		shells.append(box(Vector3(0.018, 0.044, 0.018), Vector3(-0.067, 0.008, 0.007 + k * 0.02), RED))
		shells.append(box(Vector3(0.019, 0.014, 0.019), Vector3(-0.067, -0.02, 0.007 + k * 0.02), BRASS))
	add.call("sawed_off", "shells", "shells", "SHELL HOLDER", "reloads 33% faster", 900, shells, {times = {reload = 0.67}})
	add.call("sawed_off", "weight", "under", "LEAD WEIGHT", "35% less recoil", 600, [box(Vector3(0.07, 0.03, 0.17), Vector3(0, -0.062, -0.4), "3a3f42", "barrels"), box(Vector3(0.118, 0.07, 0.012), Vector3(0, -0.005, -0.44), STEEL, "barrels"), box(Vector3(0.118, 0.07, 0.012), Vector3(0, -0.005, -0.36), STEEL, "barrels")], {times = {kick = 0.65}})
	add.call("sawed_off", "wrap", "grip", "TAPED GRIP", "15% less recoil", 500, bands_round(Vector3(0, -0.1, 0.16), Vector3(0.056, 0.11, 0.07), -0.4, "2a2c2e"), {times = {kick = 0.85}})

	lit.call("smg", "rail", Vector3(-0.047, 0.026, -0.3), Vector3(0.014, 0, 0))
	add.call("smg", "foregrip", "grip", "FOREGRIP", "35% less recoil", 700, foregrip(Vector3(0, -0.045, -0.31)), {times = {kick = 0.65}, hold = Vector3(0, -0.1, -0.302)})
	add.call("smg", "comp", "muzzle", "COMPENSATOR", "40% tighter spread, 15% less recoil", 800, brake(Vector3(0, 0.024, -0.445), 0.075, 0.042), {times = {spread = 0.6, kick = 0.85}, longer = 0.07})
	add.call("smg", "long", "muzzle", "LONG BARREL", "20% more damage", 1200, barrel(Vector3(0, 0.024, -0.44), 0.16, 0.028), {times = {damage = 1.2}, longer = 0.15})
	add.call("smg", "drum", "mag", "DRUM MAGAZINE", "100% more rounds, but reloads 30% slower", 1400, ring(Vector3(0, -0.21, -0.11), 0.2, 0.052, DARK, "mag") + ring(Vector3(0, -0.21, -0.11), 0.13, 0.06, STEEL, "mag") + ring(Vector3(0, -0.21, -0.11), 0.05, 0.068, BRASS, "mag"), {times = {mag = 2.0, reload = 1.3}})
	add.call("smg", "quick", "mag", "PULL TAB", "reloads 33% faster", 900, more_mag("smg", PULL_TAB), {times = {reload = 0.67}})
	add.call("smg", "pad", "stock", "SHOULDER PAD", "25% tighter spread, 15% less recoil", 600, [box(Vector3(0.1, 0.105, 0.022), Vector3(0, -0.02, 0.328), RUBBER), box(Vector3(0.106, 0.018, 0.03), Vector3(0, 0.008, 0.322), LEATHER), box(Vector3(0.106, 0.018, 0.03), Vector3(0, -0.048, 0.322), LEATHER)], {times = {spread = 0.75, kick = 0.85}})

	lit.call("revolver", "rail", Vector3(0, -0.052, -0.31), Vector3(0, 0.018, 0), "", {})
	add.call("revolver", "comp", "muzzle", "PORTED MUZZLE", "30% less recoil", 900, brake(Vector3(0, 0.026, -0.478), 0.07, 0.056), {times = {kick = 0.7}, longer = 0.07})
	add.call("revolver", "long", "muzzle", "LONG BARREL", "20% more damage", 1300, barrel(Vector3(0, 0.026, -0.475), 0.17, 0.042) + [box(Vector3(0.012, 0.014, 0.17), Vector3(0, 0.054, -0.56), STEEL), box(Vector3(0.008, 0.024, 0.012), Vector3(0, 0.068, -0.635), BRASS)], {times = {damage = 1.2}, longer = 0.17})
	var loader := ring(Vector3(-0.044, 0.024, -0.2), 0.046, 0.012, STEEL) + [box(Vector3(0.012, 0.012, 0.03), Vector3(-0.044, 0.024, -0.178), RED), box(Vector3(0.05, 0.06, 0.012), Vector3(-0.01, 0.024, -0.2), LEATHER)]
	for k in 6:
		var off := Vector3(cos(k * TAU / 6), sin(k * TAU / 6), 0) * 0.016
		loader.append(box(Vector3(0.011, 0.011, 0.034), Vector3(-0.044, 0.024, -0.222) + off, BRASS))
	add.call("revolver", "loader", "loader", "SPEED LOADER", "six rounds at once, reloads 45% faster", 1100, loader, {times = {reload = 0.55}})
	add.call("revolver", "wrap", "grip", "LEATHER WRAP", "15% less recoil", 500, bands_round(Vector3(0, -0.1, 0.095), Vector3(0.05, 0.12, 0.066), -0.35, LEATHER), {times = {kick = 0.85}})

	lit.call("rifle", "rail", Vector3(0.048, 0.018, -0.31), Vector3(-0.012, 0, 0))
	add.call("rifle", "foregrip", "grip", "FOREGRIP", "35% less recoil", 700, foregrip(Vector3(0, -0.028, -0.365)), {times = {kick = 0.65}, hold = Vector3(0, -0.083, -0.357)})
	add.call("rifle", "comp", "muzzle", "MUZZLE BRAKE", "40% tighter spread, 20% less recoil", 900, brake(Vector3(0, 0.006, -0.588), 0.09, 0.044), {times = {spread = 0.6, kick = 0.8}, longer = 0.09})
	add.call("rifle", "long", "muzzle", "LONG BARREL", "20% more damage", 1300, barrel(Vector3(0, 0.006, -0.616), 0.17, 0.03), {times = {damage = 1.2}, longer = 0.2})
	add.call("rifle", "mag", "mag", "BIG MAGAZINE", "50% more rounds, but reloads 20% slower", 1000, more_mag("rifle", LONG_MAG), {times = {mag = 1.5, reload = 1.2}})
	add.call("rifle", "quick", "mag", "PULL TAB", "reloads 33% faster", 900, more_mag("rifle", PULL_TAB), {times = {reload = 0.67}})
	var cheek := [box(Vector3(0.056, 0.03, 0.12), Vector3(0, 0.036, 0.22), LEATHER)]
	for k in 3:
		cheek.append(box(Vector3(0.054, 0.09, 0.014), Vector3(0, -0.006, 0.175 + k * 0.045), "2a1b10"))
	add.call("rifle", "cheek", "stock", "CHEEK REST", "30% tighter spread, 15% less recoil", 600, cheek, {times = {spread = 0.7, kick = 0.85}})

	lit.call("nail_gun", "rail", Vector3(0.044, 0.004, -0.27), Vector3(-0.014, 0, 0), "", {delay = 0.95})
	add.call("nail_gun", "long", "muzzle", "LONG NOSE", "25% more damage", 1200, barrel(Vector3(0, 0, -0.36), 0.14, 0.032), {times = {damage = 1.25}, longer = 0.14})
	add.call("nail_gun", "foregrip", "grip", "SIDE HANDLE", "35% less recoil", 600, foregrip(Vector3(0, -0.036, -0.3)), {times = {kick = 0.65}, hold = Vector3(0, -0.091, -0.292)})
	var nails := []
	for k in 4:
		nails.append(box(Vector3(0.05, 0.21, 0.087), Vector3(0, -0.105, -0.15), DARK, "drum", Vector3(k * PI / 4, 0, 0)))
		nails.append(box(Vector3(0.056, 0.05, 0.021), Vector3(0, -0.105, -0.15), BRASS, "drum", Vector3(k * PI / 4, 0, 0)))
	add.call("nail_gun", "drum", "mag", "BIG NAIL DRUM", "50% more nails, but reloads 20% slower", 1000, nails, {times = {mag = 1.5, reload = 1.2}})
	add.call("nail_gun", "quick", "mag", "RED LATCH", "reloads 33% faster", 900, [box(Vector3(0.012, 0.034, 0.07), Vector3(-0.045, -0.05, -0.15), RED), box(Vector3(0.02, 0.012, 0.03), Vector3(-0.05, -0.034, -0.12), STEEL), box(Vector3(0.012, 0.03, 0.02), Vector3(-0.045, -0.08, -0.15), RED)], {times = {reload = 0.67}})
	add.call("nail_gun", "tank", "tank", "AIR TANK", "fires 18% faster", 1500, [box(Vector3(0.13, 0.05, 0.05), Vector3(0.006, 0.012, 0.166), RED), box(Vector3(0.13, 0.036, 0.058), Vector3(0.006, 0.012, 0.166), RED), box(Vector3(0.13, 0.058, 0.036), Vector3(0.006, 0.012, 0.166), RED), box(Vector3(0.012, 0.064, 0.064), Vector3(0.036, 0.012, 0.166), STEEL), box(Vector3(0.03, 0.03, 0.03), Vector3(-0.072, 0.012, 0.166), BRASS),
		box(Vector3(0.014, 0.014, 0.06), Vector3(-0.08, 0.012, 0.132), COPPER), box(Vector3(0.05, 0.014, 0.014), Vector3(-0.056, 0.012, 0.106), COPPER)], {times = {delay = 0.82}}) # across, behind the gun: on top the tank hid the sights (the user)

	lit.call("minigun", "rail", Vector3(-0.1, 0.03, -0.01), Vector3(0.018, 0, 0), "", {spread = 0.75})
	add.call("minigun", "clamp", "muzzle", "BARREL CLAMPS", "long bursts spread 50% less", 1300, ring(Vector3(0, -0.01, -0.6), 0.156, 0.03, STEEL, "barrels") + ring(Vector3(0, -0.01, -0.42), 0.156, 0.026, STEEL, "barrels") + ring(Vector3(0, -0.01, -0.6), 0.162, 0.012, BRASS, "barrels"), {times = {bloom = 0.5}})
	var heavy := []
	for at: Vector2 in [Vector2(0.05, -0.01), Vector2(-0.05, -0.01), Vector2(0.025, 0.033), Vector2(-0.025, 0.033), Vector2(0.025, -0.053), Vector2(-0.025, -0.053)]:
		heavy.append(box(Vector3(0.036, 0.036, 0.206), Vector3(at.x, at.y, -0.459), DARK, "barrels")) # between the gun's two bands, which went through the thick barrels (the user)
		heavy.append(box(Vector3(0.04, 0.04, 0.07), Vector3(at.x, at.y, -0.633), STEEL, "barrels")) # and before the band in front
	add.call("minigun", "heavy", "muzzle", "HEAVY BARRELS", "20% more damage", 1800, heavy, {times = {damage = 1.2}, longer = 0.03})
	add.call("minigun", "motor", "body", "BIG MOTOR", "fires 15% faster", 2000, ring(Vector3(0, 0.085, 0.175), 0.08, 0.09, COPPER) + ring(Vector3(0, 0.085, 0.222), 0.086, 0.016, STEEL) + ring(Vector3(0, 0.085, 0.128), 0.086, 0.016, STEEL), {times = {delay = 0.85}})
	add.call("minigun", "crate", "mag", "AMMO CRATE", "50% more rounds, but reloads 20% slower", 1500, more_mag("minigun", LONG_MAG), {times = {mag = 1.5, reload = 1.2}})
	add.call("minigun", "quick", "mag", "QUICK LATCHES", "reloads 33% faster", 1300, [box(Vector3(0.13, 0.02, 0.05), Vector3(0.17, -0.002, 0.07), RED, "mag"), box(Vector3(0.012, 0.06, 0.04), Vector3(0.238, -0.04, 0.02), RED, "mag"), box(Vector3(0.012, 0.06, 0.04), Vector3(0.238, -0.04, 0.12), RED, "mag"), box(Vector3(0.016, 0.014, 0.046), Vector3(0.24, -0.066, 0.02), STEEL, "mag"), box(Vector3(0.016, 0.014, 0.046), Vector3(0.24, -0.066, 0.12), STEEL, "mag")], {times = {reload = 0.67}})
	add.call("minigun", "strap", "strap", "SHOULDER STRAP", "walk 30% faster while firing", 1200, [box(Vector3(0.012, 0.04, 0.24), Vector3(-0.084, -0.02, 0.09), LEATHER), box(Vector3(0.02, 0.05, 0.026), Vector3(-0.084, -0.02, -0.02), BRASS), box(Vector3(0.02, 0.05, 0.026), Vector3(-0.084, -0.02, 0.19), BRASS)], {times = {walk = 1.3}})

	lit.call("crossbow", "rail", Vector3(0.046, -0.008, -0.31), Vector3(-0.012, 0, 0), "", {})
	add.call("crossbow", "limbs", "limbs", "STEEL LIMBS", "bolts fly 20% faster, 20% more damage", 1500, [box(Vector3(0.16, 0.046, 0.012), Vector3(-0.1, 0.004, -0.456), BRIGHT, "limb0", Vector3(0, 0.22, 0)), box(Vector3(0.16, 0.046, 0.012), Vector3(0.1, 0.004, -0.456), BRIGHT, "limb1", Vector3(0, -0.22, 0)),
		box(Vector3(0.024, 0.054, 0.034), Vector3(-0.06, 0.004, -0.444), DARK, "limb0", Vector3(0, 0.22, 0)), box(Vector3(0.024, 0.054, 0.034), Vector3(0.06, 0.004, -0.444), DARK, "limb1", Vector3(0, -0.22, 0))], {times = {damage = 1.2, flies = 1.2}})
	add.call("crossbow", "crank", "side", "CRANK", "reloads 33% faster", 1300, ring(Vector3(-0.046, -0.01, 0.0), 0.06, 0.022, STEEL).map(func(b: Array) -> Array: return box(Vector3(b[0].z, b[0].x, b[0].y), b[1], b[2], "", Vector3(b[4].z, 0, 0)))
		+ [box(Vector3(0.012, 0.014, 0.075), Vector3(-0.062, -0.01, 0.03), DARK), box(Vector3(0.04, 0.02, 0.02), Vector3(-0.08, -0.01, 0.064), LEATHER), box(Vector3(0.03, 0.02, 0.02), Vector3(-0.034, -0.01, 0.0), BRASS)], {times = {reload = 0.67}})
	var bolts := [box(Vector3(0.03, 0.064, 0.02), Vector3(-0.036, -0.014, 0.12), LEATHER), box(Vector3(0.03, 0.064, 0.02), Vector3(-0.036, -0.014, 0.24), LEATHER)]
	for k in 3:
		bolts.append(box(Vector3(0.01, 0.01, 0.28), Vector3(-0.044, 0.008 - k * 0.02, 0.17), "6a4a2a"))
		bolts.append(box(Vector3(0.014, 0.014, 0.03), Vector3(-0.044, 0.008 - k * 0.02, 0.02), BRIGHT))
	add.call("crossbow", "quiver", "quiver", "BOLT QUIVER", "carry 50% more bolts", 900, bolts, {times = {reserve = 1.5}})
	add.call("crossbow", "pad", "stock", "SHOULDER PAD", "35% less recoil", 500, [box(Vector3(0.062, 0.165, 0.02), Vector3(0, -0.052, 0.366), RUBBER), box(Vector3(0.056, 0.02, 0.03), Vector3(0, -0.06, 0.345), LEATHER)], {times = {kick = 0.65}})

	lit.call("hangman", "rail", Vector3(0.05, 0.0, -0.31), Vector3(-0.018, 0, 0), "", {delay = 0.95})
	add.call("hangman", "long", "muzzle", "WHALER'S BARREL", "25% more damage from the harpoon", 1000, [box(Vector3(0.07, 0.07, 0.07), Vector3(0, 0.022, -0.52), BRASS), box(Vector3(0.086, 0.086, 0.018), Vector3(0, 0.022, -0.556), DARK), box(Vector3(0.086, 0.086, 0.014), Vector3(0, 0.022, -0.498), DARK)], {times = {damage = 1.25}, longer = 0.07})
	add.call("hangman", "gears", "gear", "BRASS GEARS", "the knot pulls 25% harder", 1500, ring(Vector3(0.036, 0.004, -0.1), 0.07, 0.014, BRASS).map(func(b: Array) -> Array: return box(Vector3(b[0].z, b[0].x, b[0].y), b[1], b[2], "", Vector3(b[4].z + 0.39, 0, 0)))
		+ ring(Vector3(0.038, 0.004, -0.044), 0.044, 0.016, STEEL).map(func(b: Array) -> Array: return box(Vector3(b[0].z, b[0].x, b[0].y), b[1], b[2], "", Vector3(b[4].z + 0.39, 0, 0))) + [box(Vector3(0.02, 0.018, 0.018), Vector3(0.044, 0.004, -0.1), STEEL)], {times = {haul = 1.25}})
	add.call("hangman", "drum", "drum", "BIG DRUM", "50% more ropes, but reloads 20% slower", 1200, ring(Vector3(-0.088, 0.004, -0.1), 0.19, 0.008, "6a4a2a").map(func(b: Array) -> Array: return box(Vector3(b[0].z, b[0].x, b[0].y), b[1] + Vector3(0.036, 0, 0), b[2], "mag", Vector3(b[4].z + 0.39, 0, 0)))
		+ ring(Vector3(-0.088, 0.004, -0.1), 0.19, 0.008, "6a4a2a").map(func(b: Array) -> Array: return box(Vector3(b[0].z, b[0].x, b[0].y), b[1] - Vector3(0.036, 0, 0), b[2], "mag", Vector3(b[4].z + 0.39, 0, 0))) + ring(Vector3(-0.088, 0.004, -0.1), 0.15, 0.048, "a8854e").map(func(b: Array) -> Array: return box(Vector3(b[0].z, b[0].x, b[0].y), b[1], b[2], "mag", Vector3(b[4].z + 0.39, 0, 0))), {times = {mag = 1.5, reload = 1.2}})
	add.call("hangman", "quick", "drum", "GREASED AXLE", "reloads 33% faster", 1100, [box(Vector3(0.012, 0.04, 0.04), Vector3(-0.139, 0.004, -0.1), RED, "mag"), box(Vector3(0.012, 0.018, 0.09), Vector3(-0.141, 0.004, -0.1), STEEL, "mag"), box(Vector3(0.026, 0.026, 0.026), Vector3(-0.152, 0.004, -0.06), LEATHER, "mag")], {times = {reload = 0.67}})
	add.call("hangman", "coil", "stock", "SPARE COIL", "carry 50% more ropes", 900, ring(Vector3(-0.034, -0.034, 0.23), 0.095, 0.02, "a8854e").map(func(b: Array) -> Array: return box(Vector3(b[0].z, b[0].x, b[0].y), b[1], b[2], "", Vector3(b[4].z + 0.39, 0, 0)))
		+ [box(Vector3(0.026, 0.02, 0.11), Vector3(-0.036, -0.034, 0.23), LEATHER), box(Vector3(0.012, 0.03, 0.03), Vector3(-0.05, -0.034, 0.23), BRASS)], {times = {reserve = 1.5}})
	add.call("hangman", "pad", "butt", "SHOULDER PAD", "35% less recoil", 500, [box(Vector3(0.056, 0.15, 0.02), Vector3(0, -0.056, 0.39), RUBBER), box(Vector3(0.054, 0.02, 0.03), Vector3(0, -0.02, 0.366), LEATHER)], {times = {kick = 0.65}})

	lit.call("bow", "rail", Vector3(0.036, -0.09, -0.42), Vector3(-0.012, 0, 0), "", {draw = 0.95})
	add.call("bow", "limbs", "limbs", "HEAVY LIMBS", "20% more damage", 1700, [box(Vector3(0.028, 0.19, 0.014), Vector3(0, 0.2, -0.438), STEEL, "limb0", Vector3(-0.06, 0, 0)), box(Vector3(0.028, 0.19, 0.014), Vector3(0, -0.2, -0.438), STEEL, "limb1", Vector3(0.06, 0, 0)),
		box(Vector3(0.026, 0.17, 0.012), Vector3(0, 0.374, -0.399), STEEL, "limb0", Vector3(0.42, 0, 0)), box(Vector3(0.026, 0.17, 0.012), Vector3(0, -0.374, -0.399), STEEL, "limb1", Vector3(-0.42, 0, 0)), box(Vector3(0.04, 0.02, 0.044), Vector3(0, 0.12, -0.418), BRASS, "limb0"), box(Vector3(0.04, 0.02, 0.044), Vector3(0, -0.12, -0.418), BRASS, "limb1")], {times = {damage = 1.2}})
	add.call("bow", "string", "string", "WAXED STRING", "draws 25% faster", 1400, [box(Vector3(0.026, 0.05, 0.03), Vector3(0, 0.55, -0.285), "d8a848", "limb0", Vector3(0.8, 0, 0)), box(Vector3(0.026, 0.05, 0.03), Vector3(0, -0.55, -0.285), "d8a848", "limb1", Vector3(-0.8, 0, 0))], {times = {draw = 0.75}})
	add.call("bow", "rod", "front", "STABILIZER", "walk 25% faster with the bow drawn", 1000, [box(Vector3(0.014, 0.014, 0.3), Vector3(0, -0.05, -0.57), DARK), box(Vector3(0.034, 0.034, 0.05), Vector3(0, -0.05, -0.74), STEEL), box(Vector3(0.026, 0.026, 0.03), Vector3(0, -0.05, -0.435), BRASS), box(Vector3(0.04, 0.04, 0.014), Vector3(0, -0.05, -0.71), RUBBER)], {times = {walk = 1.25}})
	var arrows := [box(Vector3(0.05, 0.02, 0.05), Vector3(0.044, 0.1, -0.385), LEATHER), box(Vector3(0.05, 0.02, 0.05), Vector3(0.044, -0.04, -0.385), LEATHER)]
	for k in 4:
		var at := Vector3(0.04 + 0.018 * (k % 2), 0.05, -0.394 + 0.018 * (k / 2))
		arrows.append(box(Vector3(0.008, 0.5, 0.008), at, BONE))
		arrows.append(box(Vector3(0.016, 0.06, 0.016), at + Vector3(0, -0.23, 0), RED))
		arrows.append(box(Vector3(0.014, 0.03, 0.014), at + Vector3(0, 0.26, 0), BRIGHT))
	add.call("bow", "quiver", "quiver", "BOW QUIVER", "carry 50% more arrows", 900, arrows, {times = {reserve = 1.5}})

	lit.call("tesla", "rail", Vector3(0.06, 0.0, -0.05), Vector3(-0.014, 0, 0), "", {delay = 0.95})
	var coils := []
	for z: float in [-0.23, -0.29, -0.35, -0.41]:
		coils += ring(Vector3(0, 0, z), 0.09, 0.016, COPPER)
	add.call("tesla", "coils", "coil", "MORE COPPER", "lightning jumps to 50% more enemies", 1800, coils, {times = {chain = 1.5}})
	add.call("tesla", "battery", "mag", "BIG BATTERY", "50% more charges, but reloads 20% slower", 1500, [box(Vector3(0.05, 0.075, 0.15), Vector3(-0.076, -0.045, 0.03), DARK, "mag"), box(Vector3(0.054, 0.016, 0.154), Vector3(-0.076, -0.03, 0.03), BRASS, "mag"), box(Vector3(0.054, 0.012, 0.1), Vector3(-0.076, -0.06, 0.03), "!7ab8ff", "mag")], {times = {mag = 1.5, reload = 1.2}})
	add.call("tesla", "quick", "mag", "RED CLIPS", "reloads 33% faster", 1300, [box(Vector3(0.05, 0.05, 0.016), Vector3(-0.07, 0.012, -0.036), RED, "mag"), box(Vector3(0.05, 0.05, 0.016), Vector3(-0.07, 0.012, 0.096), RED, "mag"), box(Vector3(0.016, 0.02, 0.12), Vector3(-0.092, 0.03, 0.03), STEEL, "mag")], {times = {reload = 0.67}})
	var claws := []
	for k in 4:
		var turn := Basis(Vector3.BACK, PI / 4 + k * PI / 2)
		claws.append(box(Vector3(0.012, 0.012, 0.12), turn * Vector3(0.05, 0, 0) + Vector3(0, 0, -0.52), COPPER, "", Vector3(0, 0, PI / 4 + k * PI / 2)))
		claws.append(box(Vector3(0.03, 0.012, 0.012), turn * Vector3(0.04, 0, 0) + Vector3(0, 0, -0.575), COPPER, "", Vector3(0, 0, PI / 4 + k * PI / 2)))
	add.call("tesla", "claws", "muzzle", "COPPER CLAWS", "20% more damage", 1800, claws, {times = {damage = 1.2}})
	add.call("tesla", "fan", "fan", "COOLING FINS", "fires 20% faster", 1500, range(5).map(func(k: int) -> Array: return box(Vector3(0.1, 0.05, 0.008), Vector3(0, -0.075, -0.04 + k * 0.024), BRIGHT)) + [box(Vector3(0.05, 0.02, 0.12), Vector3(0, -0.062, 0.008), DARK)], {times = {delay = 0.8}})

	lit.call("gravity", "rail", Vector3(0, 0.086, 0.0), Vector3(0, -0.016, 0), "", {delay = 0.9})
	add.call("gravity", "prongs", "muzzle", "LONG PRONGS", "pulls in everything in a 25% wider circle", 1800, prongs(), {times = {radius = 1.25}})
	add.call("gravity", "cell", "cell", "BIG CELL", "50% more charges, but reloads 20% slower", 1500, [box(Vector3(0.09, 0.05, 0.1), Vector3(0, -0.085, 0.003), DARK), box(Vector3(0.094, 0.012, 0.08), Vector3(0, -0.08, 0.003), "!b06bff"), box(Vector3(0.094, 0.054, 0.014), Vector3(0, -0.085, -0.038), STEEL), box(Vector3(0.094, 0.054, 0.014), Vector3(0, -0.085, 0.043), STEEL)], {times = {mag = 1.5, reload = 1.2}})
	add.call("gravity", "quick", "cell", "QUICK CELL", "reloads 33% faster", 1300, [box(Vector3(0.07, 0.03, 0.08), Vector3(0, -0.075, 0.01), RED), box(Vector3(0.03, 0.03, 0.02), Vector3(0, -0.095, 0.034), STEEL), box(Vector3(0.074, 0.008, 0.06), Vector3(0, -0.07, 0.01), "!b06bff")], {times = {reload = 0.67}})
	add.call("gravity", "lead", "body", "LEAD RINGS", "what you throw does 30% more damage", 1700, ring(Vector3(0, 0, -0.03), 0.15, 0.03, "3a3f42") + ring(Vector3(0, 0, 0.06), 0.15, 0.03, "3a3f42") + ring(Vector3(0, 0, 0.06), 0.156, 0.01, BRASS), {times = {damage = 1.3}})

	lit.call("glutton", "rail", Vector3(0.064, 0.004, -0.2), Vector3(-0.014, 0, 0), "", {delay = 0.95})
	var gold := []
	for x: float in [-0.026, -0.009, 0.009, 0.026]:
		var fang: bool = absf(x) > 0.02
		gold.append(box(Vector3(0.014, 0.024 if fang else 0.018, 0.014), Vector3(x, -0.022 if fang else -0.017, -0.392), BRASS))
	for side: float in [-1.0, 1.0]:
		for k: int in [1, 3]:
			gold.append(box(Vector3(0.0135, 0.022, 0.0135), Vector3(side * 0.0375, -0.02, -0.262 - 0.029 * k), BRASS))
	add.call("glutton", "gold", "muzzle", "GOLD TEETH", "20% more damage", 1900, gold, {times = {damage = 1.2}})
	var spikes := ring(Vector3(0, 0, -0.168), 0.092, 0.014, LEATHER)
	for k in 7:
		var turn := Basis(Vector3.BACK, k * PI / 6)
		spikes.append(box(Vector3(0.026, 0.01, 0.01), turn * Vector3(0.058, 0, 0) + Vector3(0, 0, -0.168), BRIGHT, "", Vector3(0, 0, k * PI / 6)))
	add.call("glutton", "collar", "collar", "SPIKED COLLAR", "kicks 35% less", 1400, spikes, {times = {kick = 0.65}, sets = {}})
	add.call("glutton", "belly", "belly", "STRETCHED BELLY", "50% more in the stomach, but eats 20% slower", 1600, [box(Vector3(0.1, 0.03, 0.11), Vector3(0, -0.064, -0.02), "8a4238", "belly"), box(Vector3(0.012, 0.012, 0.1), Vector3(-0.03, -0.076, -0.02), BONE, "belly"), box(Vector3(0.012, 0.012, 0.1), Vector3(0.03, -0.076, -0.02), BONE, "belly"),
		box(Vector3(0.084, 0.008, 0.012), Vector3(0, -0.08, -0.05), DARK, "belly"), box(Vector3(0.084, 0.008, 0.012), Vector3(0, -0.08, -0.02), DARK, "belly"), box(Vector3(0.084, 0.008, 0.012), Vector3(0, -0.08, 0.01), DARK, "belly")], {times = {mag = 1.5, reload = 1.2}})
	add.call("glutton", "tongue", "tongue", "TONGUE RING", "eats 33% faster", 1300, [box(Vector3(0.05, 0.026, 0.012), Vector3(0, -0.036, -0.34), BRASS, "tongue"), box(Vector3(0.05, 0.026, 0.0115), Vector3(0, -0.036, -0.322), BRIGHT, "tongue"), box(Vector3(0.018, 0.018, 0.034), Vector3(0, -0.027, -0.331), RED, "tongue")], {times = {reload = 0.67}})
	add.call("glutton", "sinew", "trigger", "RAW NERVE", "shoots 15% faster", 1700, [box(Vector3(0.008, 0.008, 0.14), Vector3(-0.03, -0.044, -0.0), "!d8241c"), box(Vector3(0.016, 0.03, 0.014), Vector3(-0.012, -0.066, 0.05), "a01812"), box(Vector3(0.03, 0.01, 0.014), Vector3(-0.02, -0.05, 0.05), "a01812")], {times = {delay = 0.85}})

	lit.call("bone", "rail", Vector3(0.058, 0.02, -0.08), Vector3(-0.016, 0, 0), "", {spread = 0.5})
	add.call("bone", "tendon", "wrap", "TENDON WRAP", "kicks 30% less", 900, ring(Vector3(0, 0.008, -0.1), 0.064, 0.016, "9a3a2c") + ring(Vector3(0, 0.008, -0.078), 0.062, 0.012, "7a2a20"), {times = {kick = 0.7}})
	add.call("bone", "fangs", "teeth", "SHARP TEETH", "20% more damage", 1700, [box(Vector3(0.011, 0.011, 0.044), Vector3(0.034, 0.03, -0.18), "f4ecd4"), box(Vector3(0.011, 0.011, 0.044), Vector3(-0.034, 0.03, -0.18), "f4ecd4"), box(Vector3(0.011, 0.011, 0.034), Vector3(0.034, -0.012, -0.176), "f4ecd4"), box(Vector3(0.011, 0.011, 0.034), Vector3(-0.034, -0.012, -0.176), "f4ecd4")], {times = {damage = 1.2}})
	add.call("bone", "grease", "joints", "BONE GREASE", "reloads 33% faster", 1200, [box(Vector3(0.05, 0.01, 0.05), Vector3(0, 0.032, 0.0), "d0b050"), box(Vector3(0.012, 0.024, 0.012), Vector3(0.03, 0.02, 0.012), "e0c468"), box(Vector3(0.012, 0.018, 0.012), Vector3(-0.031, 0.022, -0.01), "e0c468")], {times = {reload = 0.67}})

	add.call("scythe", "torch", "hook", "LANTERN", "lights up the dark ahead of the blade", 700, [box(Vector3(0.012, 0.05, 0.012), Vector3(0, -0.04, -0.78), DARK), box(Vector3(0.06, 0.012, 0.06), Vector3(0, -0.07, -0.78), DARK), box(Vector3(0.044, 0.06, 0.044), Vector3(0, -0.105, -0.78), "!ffd890"), box(Vector3(0.06, 0.014, 0.06), Vector3(0, -0.14, -0.78), DARK),
		box(Vector3(0.008, 0.06, 0.008), Vector3(0.026, -0.105, -0.754), DARK), box(Vector3(0.008, 0.06, 0.008), Vector3(-0.026, -0.105, -0.754), DARK), box(Vector3(0.05, 0.05, 0.02), Vector3(0, 0, -0.78), BRASS)], {light = "torch", lens = Vector3(0, -0.105, -0.83)})
	add.call("scythe", "edge", "blade", "WHETTED EDGE", "20% more damage", 1600, Armory.MODELS.scythe.parts.filter(func(p: Array) -> bool: return p[0] == "s").slice(0, -2).map(func(p: Array) -> Array: return box(p[1] + Vector3(0, 0.002, 0.001), p[2], "e8f2f4", "", p[4])), {times = {damage = 1.2}})
	add.call("scythe", "long", "blade", "LONG BLADE", "reaches 20% further", 1800, [box(Vector3(0.0642, 0.0192, 0.0541), Vector3(-0.6302, 0, -0.777), STEEL, "", Vector3(0, 0.9458, 0)), box(Vector3(0.0635, 0.0182, 0.0481), Vector3(-0.6603, 0, -0.7236), STEEL, "", Vector3(0, 1.069, 0)), box(Vector3(0.0628, 0.0172, 0.0416), Vector3(-0.6833, 0, -0.6671), STEEL, "", Vector3(0, 1.1938, 0)), box(Vector3(0.062, 0.0162, 0.0435), Vector3(-0.6943, 0, -0.6073), STEEL, "", Vector3(0, 1.3199, 0)), box(Vector3(0.0611, 0.0152, 0.0356), Vector3(-0.7015, 0, -0.5481), STEEL, "", Vector3(0, 1.4474, 0)), box(Vector3(0.06, 0.0142, 0.0262), Vector3(-0.7003, 0, -0.4889), STEEL, "", Vector3(0, 1.5761, 0)), box(Vector3(0.0586, 0.0132, 0.0135), Vector3(-0.6899, 0, -0.4313), STEEL, "", Vector3(0, 1.706, 0)), box(Vector3(0.0609, 0.0124, 0.0075), Vector3(-0.6616, 0, -0.6585), "!", "", Vector3(0, 1.1938, 0)), box(Vector3(0.0601, 0.0117, 0.0075), Vector3(-0.6708, 0, -0.6013), "!", "", Vector3(0, 1.3199, 0)), box(Vector3(0.0593, 0.0109, 0.0075), Vector3(-0.6814, 0, -0.5456), "!", "", Vector3(0, 1.4474, 0)), box(Vector3(0.0582, 0.0102, 0.0075), Vector3(-0.6847, 0, -0.4890), "!", "", Vector3(0, 1.5761, 0)), box(Vector3(0.0568, 0.0095, 0.0060), Vector3(-0.6807, 0, -0.4325), "!", "", Vector3(0, 1.7060, 0)), box(Vector3(0.03, 0.028, 0.066), Vector3(-0.5978, 0, -0.8305), BRASS, "", Vector3(0, 0.8241, 0))], {times = {reach = 1.2}})
	var bones := []
	for k in 5:
		bones += ring(Vector3(0, 0, -0.32 - k * 0.045), 0.05, 0.016, BONE if k % 2 == 0 else DARK)
	add.call("scythe", "shaft", "shaft", "BONE SHAFT", "swings 15% faster", 1500, bones, {times = {delay = 0.85}})
	add.call("scythe", "charm", "charm", "FINGER BONES", "heals 50% more", 1700, range(4).map(func(k: int) -> Array: return box(Vector3(0.014, 0.05 + 0.014 * (k % 2), 0.014), Vector3(0.026 - 0.018 * k, -0.05 - 0.006 * (k % 2), -0.62), BONE)) + [box(Vector3(0.046, 0.046, 0.02), Vector3(0, 0, -0.62), LEATHER)], {times = {heal = 1.5}})

	lit.call("freeze", "rail", Vector3(0.05, 0.01, -0.24), Vector3(-0.014, 0, 0), "", {delay = 0.95})
	add.call("freeze", "nozzle", "muzzle", "LONG NOZZLE", "the ray does 50% more damage", 1500, barrel(Vector3(0, 0.005, -0.385), 0.12, 0.05) + ring(Vector3(0, 0.005, -0.44), 0.07, 0.014, "!a8f0ff"), {times = {damage = 1.5}, longer = 0.12})
	var tank := []
	for k in 4:
		tank.append(box(Vector3(0.08, 0.033, 0.2), Vector3(0, -0.16, -0.12), "4a6a7c", "mag", Vector3(0, 0, k * PI / 4)))
	add.call("freeze", "tank", "mag", "SECOND TANK", "50% more in the tank, but reloads 20% slower", 1500, tank + [box(Vector3(0.086, 0.036, 0.02), Vector3(0, -0.16, -0.04), STEEL, "mag"), box(Vector3(0.086, 0.036, 0.02), Vector3(0, -0.16, -0.2), STEEL, "mag"), box(Vector3(0.036, 0.086, 0.02), Vector3(0, -0.16, -0.2), STEEL, "mag"), box(Vector3(0.03, 0.03, 0.02), Vector3(0, -0.16, -0.226), "!a8f0ff", "mag")], {times = {mag = 1.5, reload = 1.2}})
	add.call("freeze", "quick", "mag", "RED VALVE", "reloads 33% faster", 1300, ring(Vector3(0, -0.09, 0.0), 0.06, 0.014, RED, "mag") + [box(Vector3(0.016, 0.016, 0.04), Vector3(0, -0.09, -0.01), STEEL, "mag")], {times = {reload = 0.67}})
	var cold := []
	for z: float in [-0.14, -0.19, -0.24, -0.29]:
		cold += ring(Vector3(0, 0.005, z), 0.078, 0.014, "!5cc8ff" if z < -0.2 else STEEL)
	add.call("freeze", "coil", "coil", "COLD COIL", "freezes enemies 35% faster", 1700, cold, {times = {chill = 1.35}})
	return all.merged(Bones.parts())
