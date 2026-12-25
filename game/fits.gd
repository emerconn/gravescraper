extends RefCounted
# What the gunsmith can fit to a gun, one at a time. It stays on through Pack-a-Punch. What each does while you play is in smith.gd.
#
# tag: beside the gun's name on the screen. times: numbers of the gun this multiplies. sets: what it adds, or replaces.
# parts and pivots: what you see of it, as in armory.gd: [material, size, middle, group, turn]. "!ff2a1a" is a light of that colour.
# reload and events: its own way to reload, if it has one.

const ALL := {
	switch = {gun = "pistol", name = "THE SWITCH", tag = "SWITCH", what = "hold the trigger, and hold on tight", price = 700,
		times = {damage = 0.75, delay = 0.5, mag = 2.0, reserve = 1.6}, sets = {auto = true, spread = 0.022, bloom = 1.7, kick = 0.42, switch = true},
		parts = [
			["s", Vector3(0.034, 0.034, 0.012), Vector3(0, 0.024, 0.081), "slide"], ["!ff3a2a", Vector3(0.036, 0.01, 0.014), Vector3(0, 0.036, 0.0815), "slide"], # what makes it automatic, on the back
			["d", Vector3(0.05, 0.05, 0.05), Vector3(0, 0.02, -0.31)], ["k", Vector3(0.052, 0.024, 0.009), Vector3(0, 0.032, -0.3)], ["k", Vector3(0.052, 0.024, 0.009), Vector3(0, 0.032, -0.32)], ["k", Vector3(0.026, 0.026, 0.008), Vector3(0, 0.02, -0.334)],
			["s", Vector3(0.03, 0.11, 0.05), Vector3(0, -0.245, 0.072), "mag", Vector3(-0.2, 0, 0)], ["b", Vector3(0.034, 0.01, 0.054), Vector3(0, -0.228, 0.069), "mag", Vector3(-0.2, 0, 0)], ["b", Vector3(0.034, 0.01, 0.054), Vector3(0, -0.26, 0.075), "mag", Vector3(-0.2, 0, 0)], ["b", Vector3(0.042, 0.016, 0.066), Vector3(0, -0.303, 0.084), "mag", Vector3(-0.2, 0, 0)]]},
	bell = {gun = "pistol", name = "COFFIN BELL", tag = "BELL", what = "the last round tolls, and they stop to listen", price = 900,
		sets = {tolls = 2.6}, pivots = {bell = Vector3(0, -0.058, -0.2)},
		parts = [
			["d", Vector3(0.05, 0.012, 0.03), Vector3(0, -0.05, -0.2)], ["d", Vector3(0.012, 0.018, 0.012), Vector3(0, -0.062, -0.2)], ["d", Vector3(0.05, 0.05, 0.014), Vector3(0, -0.022, -0.2)],
			["d", Vector3(0.008, 0.026, 0.008), Vector3(0, -0.07, -0.2), "bell"], ["b", Vector3(0.024, 0.014, 0.024), Vector3(0, -0.086, -0.2), "bell"], ["b", Vector3(0.044, 0.026, 0.044), Vector3(0, -0.104, -0.2), "bell"], ["b", Vector3(0.054, 0.02, 0.054), Vector3(0, -0.124, -0.2), "bell"],
			["u", Vector3(0.068, 0.01, 0.068), Vector3(0, -0.137, -0.2), "bell"], ["g", Vector3(0.056, 0.004, 0.056), Vector3(0, -0.114, -0.2), "bell"], ["k", Vector3(0.016, 0.02, 0.016), Vector3(0, -0.148, -0.2), "bell"]]},
	slug = {gun = "sawed_off", name = "SLUGS", tag = "SLUG", what = "one heavy slug, straight and far", price = 1500, parts = [
		["s", Vector3(0.118, 0.064, 0.05), Vector3(0, 0.022, -0.455), "barrels"], ["g", Vector3(0.012, 0.007, 0.32), Vector3(0, 0.059, -0.27), "barrels"], # a sleeve that spins it, and spare ones on the side
		["k", Vector3(0.012, 0.05, 0.098), Vector3(-0.057, 0.002, 0.034)], ["r", Vector3(0.024, 0.05, 0.024), Vector3(-0.071, 0.008, 0.002)], ["r", Vector3(0.024, 0.05, 0.024), Vector3(-0.071, 0.008, 0.034)], ["r", Vector3(0.024, 0.05, 0.024), Vector3(-0.071, 0.008, 0.066)],
		["b", Vector3(0.026, 0.014, 0.026), Vector3(-0.071, -0.022, 0.002)], ["b", Vector3(0.026, 0.014, 0.026), Vector3(-0.071, -0.022, 0.034)], ["b", Vector3(0.026, 0.014, 0.026), Vector3(-0.071, -0.022, 0.066)]]},
	choke = {gun = "sawed_off", name = "CHOKE", tag = "CHOKE", what = "buckshot stays together for longer", price = 1200, parts = [
		["s", Vector3(0.118, 0.066, 0.12), Vector3(0, 0.022, -0.545), "barrels"], ["k", Vector3(0.122, 0.07, 0.016), Vector3(0, 0.022, -0.515), "barrels"], ["k", Vector3(0.122, 0.07, 0.016), Vector3(0, 0.022, -0.56), "barrels"], ["g", Vector3(0.124, 0.02, 0.01), Vector3(0, 0.022, -0.538), "barrels"],
		["k", Vector3(0.026, 0.026, 0.012), Vector3(-0.0265, 0.022, -0.603), "barrels"], ["k", Vector3(0.026, 0.026, 0.012), Vector3(0.0265, 0.022, -0.603), "barrels"]]},
	fanning = {gun = "revolver", name = "FANNING SPUR", tag = "FANNING", what = "from the hip, hold to fan the hammer", price = 1100,
		sets = {fan = 0.14, spread = 0.075, choke = 1.0},
		parts = [
			["s", Vector3(0.052, 0.014, 0.034), Vector3(0, 0.076, 0.07), "hammer"], ["s", Vector3(0.052, 0.022, 0.012), Vector3(0, 0.084, 0.083), "hammer"], ["g", Vector3(0.054, 0.005, 0.01), Vector3(0, 0.0845, 0.068), "hammer"], # wide enough for a glove
			["c", Vector3(0.026, 0.03, 0.03), Vector3(0, -0.082, 0.004)], ["c", Vector3(0.05, 0.016, 0.07), Vector3(0, -0.066, 0.05), "", Vector3(-0.35, 0, 0)], ["c", Vector3(0.0525, 0.018, 0.072), Vector3(0, -0.1, 0.095), "", Vector3(-0.35, 0, 0)], # the trigger, tied back with a strip of cloth
			["c", Vector3(0.006, 0.07, 0.02), Vector3(-0.03, -0.135, 0.075), "", Vector3(0.2, 0, -0.25)]]},
	cursed = {gun = "revolver", name = "DEVIL'S CHAMBER", tag = "CURSED", what = "one round in the drum hits six times as hard", price = 1600,
		sets = {cursed = 6}, pivots = {black = Vector3(0, -0.002, -0.045)},
		parts = [
			["k", Vector3(0.026, 0.026, 0.102), Vector3(0, 0.03, -0.045), "black"], ["!ff2412", Vector3(0.018, 0.018, 0.106), Vector3(0, 0.03, -0.045), "black"], ["!ff2412", Vector3(0.028, 0.01, 0.01), Vector3(0, 0.04, -0.07), "black"], ["!ff2412", Vector3(0.028, 0.01, 0.01), Vector3(0, 0.04, -0.02), "black"],
			["o", Vector3(0.034, 0.034, 0.03), Vector3(0, 0.012, -0.482)], ["k", Vector3(0.0345, 0.01, 0.008), Vector3(0, 0.02, -0.4972)], ["o", Vector3(0.05, 0.012, 0.012), Vector3(0, 0.04, -0.475), "", Vector3(0, 0, 0.3)], ["o", Vector3(0.05, 0.012, 0.012), Vector3(0, 0.04, -0.475), "", Vector3(0, 0, -0.3)], # a small skull with horns around the muzzle
			["!ff2412", Vector3(0.008, 0.008, 0.004), Vector3(-0.01, 0.022, -0.5)], ["!ff2412", Vector3(0.008, 0.008, 0.004), Vector3(0.01, 0.022, -0.5)],
			["!ff2412", Vector3(0.047, 0.006, 0.03), Vector3(0, -0.075, 0.087), "", Vector3(-0.35, 0, 0)], ["!ff2412", Vector3(0.047, 0.03, 0.006), Vector3(0, -0.075, 0.087), "", Vector3(-0.35, 0, 0)]]},
}

# What one of them does to a gun's numbers.
static func alter(stats: Dictionary, fit: String) -> void:
	for key: String in ALL[fit].get("times", {}):
		if stats.get(key, 0):
			stats[key] = int(stats[key] * ALL[fit].times[key]) if stats[key] is int else stats[key] * ALL[fit].times[key]
	stats.merge(ALL[fit].get("sets", {}), true)
	match fit:
		"slug":
			stats.what = ALL.slug.what
			stats.damage = int(stats.damage * stats.pellets * 0.7)
			stats.erase("pellets")
			stats.merge({spread = 0.012, choke = 0.65, pierce = 1, heavy = true, fade = [22.0, 50.0, 0.4]}, true)
		"choke":
			stats.what = ALL.choke.what
			stats.merge({spread = 0.055, choke = 0.35, fade = [8.0, 24.0, 0.12], muzzle = stats.muzzle - 0.1}, true)
