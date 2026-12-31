extends RefCounted
# What the gunsmith can fit to a gun, one attachment at a time: exactly two for every weapon (the user), and everything else is a standard part (sets.gd). The attachment stays on through Black Forge. What each does while the player plays is in smith.gd.
#
# takes: the places on the gun that the attachment takes up, so no standard part can be there (sets.gd). tag: beside the gun's name on the screen. times: numbers of the gun that the attachment multiplies. sets: what the attachment adds, or replaces.
# parts and pivots: what the player sees of the attachment, as in armory.gd: [material, size, middle, group, turn]. "!ff2a1a" is a light of that colour.
# reload and events: a separate way to reload, if the attachment has a reload.
# wall: how the attachment differs on the gunsmith's wall (rack.gd), where no gun holds the attachment together. hides: groups that aren't there. adds: more parts, for example the arrow.

const ALL := {
	switch = {gun = "pistol", takes = ["mag", "muzzle"], name = "THE SWITCH", tag = "SWITCH", what = "hold the trigger, and hold on tight", price = 700,
		times = {damage = 0.75, delay = 0.5, mag = 2.0, reserve = 1.6}, sets = {auto = true, spread = 0.022, bloom = 1.7, kick = 0.42, switch = true},
		parts = [
			["s", Vector3(0.034, 0.034, 0.012), Vector3(0, 0.024, 0.081), "slide"], ["!ff3a2a", Vector3(0.036, 0.01, 0.014), Vector3(0, 0.036, 0.0815), "slide"], # what makes the pistol automatic, on the back
			["d", Vector3(0.05, 0.05, 0.05), Vector3(0, 0.02, -0.31)], ["k", Vector3(0.052, 0.024, 0.009), Vector3(0, 0.032, -0.3)], ["k", Vector3(0.052, 0.024, 0.009), Vector3(0, 0.032, -0.32)], ["k", Vector3(0.026, 0.026, 0.008), Vector3(0, 0.02, -0.334)],
			["s", Vector3(0.03, 0.11, 0.05), Vector3(0, -0.245, 0.072), "mag", Vector3(-0.2, 0, 0)], ["b", Vector3(0.034, 0.01, 0.054), Vector3(0, -0.228, 0.069), "mag", Vector3(-0.2, 0, 0)], ["b", Vector3(0.034, 0.01, 0.054), Vector3(0, -0.26, 0.075), "mag", Vector3(-0.2, 0, 0)], ["b", Vector3(0.042, 0.016, 0.066), Vector3(0, -0.303, 0.084), "mag", Vector3(-0.2, 0, 0)]]},
	bell = {gun = "pistol", takes = ["rail"], name = "COFFIN BELL", tag = "BELL", what = "the last round stops enemies", price = 900,
		sets = {tolls = 2.6}, pivots = {bell = Vector3(0, -0.058, -0.2)},
		parts = [
			["d", Vector3(0.05, 0.012, 0.03), Vector3(0, -0.05, -0.2)], ["d", Vector3(0.012, 0.018, 0.012), Vector3(0, -0.062, -0.2)], ["d", Vector3(0.05, 0.05, 0.014), Vector3(0, -0.022, -0.2)],
			["d", Vector3(0.008, 0.026, 0.008), Vector3(0, -0.07, -0.2), "bell"], ["b", Vector3(0.024, 0.014, 0.024), Vector3(0, -0.086, -0.2), "bell"], ["b", Vector3(0.044, 0.026, 0.044), Vector3(0, -0.104, -0.2), "bell"], ["b", Vector3(0.054, 0.02, 0.054), Vector3(0, -0.124, -0.2), "bell"],
			["u", Vector3(0.068, 0.01, 0.068), Vector3(0, -0.137, -0.2), "bell"], ["g", Vector3(0.056, 0.004, 0.056), Vector3(0, -0.114, -0.2), "bell"], ["k", Vector3(0.016, 0.02, 0.016), Vector3(0, -0.148, -0.2), "bell"]]},
	slug = {gun = "sawed_off", takes = ["shells", "muzzle"], name = "SLUGS", tag = "SLUG", what = "one heavy slug, straight and far", price = 1500, parts = [
		["s", Vector3(0.118, 0.064, 0.05), Vector3(0, 0.022, -0.455), "barrels"], ["g", Vector3(0.012, 0.007, 0.32), Vector3(0, 0.059, -0.27), "barrels"], # a sleeve that spins the slug, and spare slugs on the side
		["k", Vector3(0.012, 0.05, 0.098), Vector3(-0.057, 0.002, 0.034)], ["r", Vector3(0.024, 0.05, 0.024), Vector3(-0.071, 0.008, 0.002)], ["r", Vector3(0.024, 0.05, 0.024), Vector3(-0.071, 0.008, 0.034)], ["r", Vector3(0.024, 0.05, 0.024), Vector3(-0.071, 0.008, 0.066)],
		["b", Vector3(0.026, 0.014, 0.026), Vector3(-0.071, -0.022, 0.002)], ["b", Vector3(0.026, 0.014, 0.026), Vector3(-0.071, -0.022, 0.034)], ["b", Vector3(0.026, 0.014, 0.026), Vector3(-0.071, -0.022, 0.066)]]},
	fanning = {gun = "revolver", takes = ["grip"], name = "FANNING SPUR", tag = "FANNING", what = "fans the hammer from the hip", price = 1100,
		sets = {fan = 0.14, spread = 0.075, choke = 1.0},
		parts = [
			["s", Vector3(0.052, 0.014, 0.034), Vector3(0, 0.072, 0.07), "hammer"], ["s", Vector3(0.015, 0.024, 0.012), Vector3(-0.0215, 0.084, 0.083), "hammer"], ["s", Vector3(0.015, 0.024, 0.0125), Vector3(0.0215, 0.084, 0.083), "hammer"], ["g", Vector3(0.054, 0.005, 0.01), Vector3(0, 0.0795, 0.068), "hammer"], # wide enough for a glove, with a gap in the middle to aim through
			["c", Vector3(0.026, 0.03, 0.03), Vector3(0, -0.082, 0.004)], ["c", Vector3(0.05, 0.016, 0.07), Vector3(0, -0.066, 0.05), "", Vector3(-0.35, 0, 0)], ["c", Vector3(0.0525, 0.018, 0.072), Vector3(0, -0.1, 0.095), "", Vector3(-0.35, 0, 0)], # the trigger, tied back with a strip of cloth
			["c", Vector3(0.006, 0.07, 0.02), Vector3(-0.03, -0.135, 0.075), "", Vector3(0.2, 0, -0.25)]]},
	cursed = {gun = "revolver", takes = ["muzzle"], name = "DEVIL'S CHAMBER", tag = "CURSED", what = "one round of six does 6 times the damage", price = 1600,
		sets = {cursed = 6}, pivots = {black = Vector3(0, -0.002, -0.045)},
		parts = [
			["k", Vector3(0.026, 0.026, 0.102), Vector3(0, 0.03, -0.045), "black"], ["!ff2412", Vector3(0.018, 0.018, 0.106), Vector3(0, 0.03, -0.045), "black"], ["!ff2412", Vector3(0.028, 0.01, 0.01), Vector3(0, 0.04, -0.07), "black"], ["!ff2412", Vector3(0.028, 0.01, 0.01), Vector3(0, 0.04, -0.02), "black"],
			["o", Vector3(0.034, 0.034, 0.03), Vector3(0, 0.012, -0.482)], ["k", Vector3(0.0345, 0.01, 0.008), Vector3(0, 0.02, -0.4972)], ["o", Vector3(0.05, 0.012, 0.012), Vector3(0, 0.04, -0.475), "", Vector3(0, 0, 0.3)], ["o", Vector3(0.05, 0.012, 0.012), Vector3(0, 0.04, -0.475), "", Vector3(0, 0, -0.3)], # a small skull with horns around the muzzle
			["!ff2412", Vector3(0.008, 0.008, 0.004), Vector3(-0.01, 0.022, -0.5)], ["!ff2412", Vector3(0.008, 0.008, 0.004), Vector3(0.01, 0.022, -0.5)],
			["!ff2412", Vector3(0.047, 0.006, 0.03), Vector3(0, -0.075, 0.087), "", Vector3(-0.35, 0, 0)], ["!ff2412", Vector3(0.047, 0.03, 0.006), Vector3(0, -0.075, 0.087), "", Vector3(-0.35, 0, 0)]]},
	tape = {gun = "smg", takes = ["mag"], name = "GRAVE TAPE", tag = "TAPED", what = "every second reload is very quick", price = 1000,
		sets = {taped = true}, pivots = {mag = Vector3(-0.0205, -0.2105, -0.11)},
		parts = [ # the second magazine upside down beside the first, so half a turn swaps the two magazines
			["s", Vector3(0.034, 0.25, 0.046), Vector3(-0.041, -0.241, -0.11), "mag"], ["k", Vector3(0.036, 0.008, 0.048), Vector3(-0.041, -0.261, -0.11), "mag"], ["k", Vector3(0.036, 0.008, 0.048), Vector3(-0.041, -0.221, -0.11), "mag"], ["k", Vector3(0.036, 0.008, 0.048), Vector3(-0.041, -0.181, -0.11), "mag"], ["b", Vector3(0.044, 0.016, 0.058), Vector3(-0.041, -0.113, -0.11), "mag"],
			["b", Vector3(0.012, 0.018, 0.034), Vector3(-0.041, -0.372, -0.108), "mag"], ["b", Vector3(0.012, 0.018, 0.034), Vector3(0, -0.049, -0.112), "mag"],
			["c", Vector3(0.082, 0.034, 0.054), Vector3(-0.0205, -0.176, -0.11), "mag", Vector3(0, 0, 0.09)], ["c", Vector3(0.082, 0.034, 0.054), Vector3(-0.0205, -0.245, -0.11), "mag", Vector3(0, 0, 0.09)], ["c", Vector3(0.03, 0.012, 0.03), Vector3(-0.07, -0.21, -0.1), "mag", Vector3(0, 0, 0.8)]],
		quick = 0.42,
		reload = { # pulls the magazine out, turns the magazine over in the air and slaps the magazine back in
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.15, Vector3(-0.05, 0.05, 0.03), Vector3(0.3, 0.4, 0.42)], [0.55, Vector3(-0.05, 0.06, 0.03), Vector3(0.34, 0.45, 0.36)], [0.7, Vector3(-0.04, 0.12, 0.02), Vector3(0.52, 0.38, 0.3)], [0.84, Vector3(-0.02, 0.02, 0.05), Vector3(0.1, 0.2, -0.35)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3.ZERO, Vector3.ZERO], [0.3, Vector3(-0.02, -0.17, 0.0), Vector3(0, 0, -0.5)], [0.52, Vector3(-0.01, -0.18, 0.0), Vector3(0, 0, -PI)], [0.68, Vector3.ZERO, Vector3(0, 0, -PI)]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3(-0.04, -0.18, 0.13), Vector3.ZERO], [0.3, Vector3(-0.06, -0.33, 0.13), Vector3(0, 0, -0.5)], [0.52, Vector3(-0.05, -0.36, 0.13), Vector3(0, 0, -1.5)], [0.68, Vector3(-0.02, -0.25, 0.13), Vector3(0, 0, -0.6)], [0.78, Vector3(-0.09, 0.05, 0.165), Vector3(0, 0, 0.3)], [0.85, Vector3(-0.09, 0.05, 0.28), Vector3(0, 0, 0.3)], [1, Vector3.ZERO, Vector3.ZERO]],
			bolt = [[0, Vector3.ZERO, Vector3.ZERO], [0.78, Vector3.ZERO, Vector3.ZERO], [0.85, Vector3(0, 0, 0.115), Vector3.ZERO], [0.875, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.14, "", "mag_out", 1.2], [0.36, "", "flip", 1.12, -1], [0.68, "seat", "mag_in", 1.15, 1], [0.78, "", "slide_back", 1.15], [0.84, "rack"], [0.875, "", "rack", 1.2]]},
	pillow = {gun = "smg", takes = ["muzzle"], name = "DEAD MAN'S PILLOW", tag = "PILLOW", what = "enemies you hit lose track of you", price = 1300,
		times = {damage = 0.9}, sets = {smothers = 2.4, hushed = -9.0}, pivots = {pillow = Vector3(0, 0.0, -0.42)},
		parts = [
			["p", Vector3(0.12, 0.09, 0.19), Vector3(0, 0.0, -0.46), "pillow"], ["p", Vector3(0.09, 0.115, 0.15), Vector3(0, -0.004, -0.46), "pillow"], ["p", Vector3(0.14, 0.06, 0.14), Vector3(0, -0.002, -0.462), "pillow"], ["p", Vector3(0.09, 0.07, 0.225), Vector3(0, 0.0, -0.462), "pillow"],
			["p", Vector3(0.028, 0.02, 0.028), Vector3(-0.062, 0.03, -0.55), "pillow", Vector3(0, 0.7, 0)], ["p", Vector3(0.028, 0.02, 0.028), Vector3(0.062, 0.03, -0.55), "pillow", Vector3(0, 0.7, 0)], ["p", Vector3(0.028, 0.02, 0.028), Vector3(-0.062, -0.03, -0.55), "pillow", Vector3(0, 0.7, 0)], ["p", Vector3(0.028, 0.02, 0.028), Vector3(0.062, -0.03, -0.55), "pillow", Vector3(0, 0.7, 0)], # the pillow's corners
			["v", Vector3(0.05, 0.004, 0.07), Vector3(-0.02, 0.055, -0.47), "pillow", Vector3(0, 0.3, 0)], ["v", Vector3(0.0045, 0.045, 0.08), Vector3(-0.0695, 0.0, -0.45), "pillow"], ["k", Vector3(0.05, 0.05, 0.006), Vector3(0, 0.012, -0.574), "pillow"], ["c", Vector3(0.03, 0.03, 0.008), Vector3(0, 0.012, -0.575), "pillow"], # a dead man's blood, and burnt around the hole
			["k", Vector3(0.143, 0.118, 0.02), Vector3(0, -0.003, -0.41), "pillow"], ["k", Vector3(0.143, 0.118, 0.02), Vector3(0, -0.003, -0.5), "pillow", Vector3(0, 0, 0.05)]]}, # tape
	bayonet = {gun = "rifle", takes = ["muzzle"], name = "RAILING SPIKE", tag = "BAYONET", what = "stab with V, or run enemies through", price = 1400,
		sets = {bayonet = 270},
		parts = [ # off a graveyard fence, and on the side where the player sees the spike
			["d", Vector3(0.05, 0.05, 0.05), Vector3(-0.004, 0.006, -0.575)], ["u", Vector3(0.053, 0.053, 0.014), Vector3(-0.004, 0.006, -0.55)], ["d", Vector3(0.05, 0.03, 0.05), Vector3(-0.036, 0.008, -0.58)],
			["s", Vector3(0.026, 0.026, 0.3), Vector3(-0.052, 0.01, -0.72)], ["b", Vector3(0.036, 0.036, 0.018), Vector3(-0.052, 0.01, -0.68)], ["b", Vector3(0.036, 0.036, 0.018), Vector3(-0.052, 0.01, -0.8)], ["s", Vector3(0.016, 0.09, 0.022), Vector3(-0.052, 0.01, -0.78)], ["s", Vector3(0.016, 0.022, 0.05), Vector3(-0.052, 0.052, -0.795)], ["s", Vector3(0.016, 0.022, 0.05), Vector3(-0.052, -0.032, -0.795)],
			["s", Vector3(0.016, 0.066, 0.066), Vector3(-0.052, 0.01, -0.87), "", Vector3(0.785, 0, 0)], ["s", Vector3(0.014, 0.036, 0.09), Vector3(-0.052, 0.01, -0.93)], ["s", Vector3(0.012, 0.016, 0.08), Vector3(-0.052, 0.01, -1.0)],
			["v", Vector3(0.019, 0.068, 0.068), Vector3(-0.052, 0.01, -0.872), "gore", Vector3(0.785, 0, 0)], ["v", Vector3(0.017, 0.038, 0.092), Vector3(-0.052, 0.01, -0.93), "gore"], ["v", Vector3(0.015, 0.018, 0.082), Vector3(-0.052, 0.01, -1.0), "gore"], ["v", Vector3(0.029, 0.029, 0.08), Vector3(-0.052, 0.01, -0.75), "gore"],
			["v", Vector3(0.007, 0.07, 0.007), Vector3(-0.062, -0.03, -0.87), "gore"], ["v", Vector3(0.007, 0.04, 0.007), Vector3(-0.056, -0.02, -0.94), "gore"]]},
	urn = {gun = "rifle", takes = ["side"], name = "URN LAUNCHER", tag = "URN", what = "filled with 8 dead, fired with G", price = 2000,
		sets = {urn = 8}, pivots = {urn = Vector3(-0.08, 0.006, -0.46), ash = Vector3(-0.08, 0.006, -0.46)},
		parts = [ # in a cradle on the left
			["d", Vector3(0.05, 0.014, 0.014), Vector3(-0.04, 0.03, -0.4)], ["d", Vector3(0.05, 0.014, 0.014), Vector3(-0.04, -0.02, -0.4)], ["d", Vector3(0.012, 0.074, 0.014), Vector3(-0.08, 0.006, -0.388)], ["d", Vector3(0.012, 0.012, 0.2), Vector3(-0.08, -0.05, -0.47)], ["d", Vector3(0.012, 0.012, 0.2), Vector3(-0.024, 0.006, -0.47)], ["d", Vector3(0.012, 0.05, 0.012), Vector3(-0.08, -0.03, -0.394)],
			["o", Vector3(0.066, 0.066, 0.036), Vector3(-0.08, 0.006, -0.412), "urn"], ["o", Vector3(0.094, 0.094, 0.066), Vector3(-0.08, 0.006, -0.46), "urn"], ["o", Vector3(0.076, 0.076, 0.03), Vector3(-0.08, 0.006, -0.508), "urn"], ["o", Vector3(0.048, 0.048, 0.024), Vector3(-0.08, 0.006, -0.534), "urn"],
			["b", Vector3(0.066, 0.066, 0.016), Vector3(-0.08, 0.006, -0.553), "urn"], ["b", Vector3(0.026, 0.026, 0.018), Vector3(-0.08, 0.006, -0.57), "urn"], ["r", Vector3(0.097, 0.097, 0.012), Vector3(-0.08, 0.006, -0.482), "urn"], ["k", Vector3(0.03, 0.008, 0.02), Vector3(-0.08, 0.054, -0.455), "urn"], ["k", Vector3(0.008, 0.008, 0.044), Vector3(-0.08, 0.054, -0.455), "urn"],
			["!ff8a2a", Vector3(0.099, 0.099, 0.022), Vector3(-0.08, 0.006, -0.45), "ash"], ["!ff8a2a", Vector3(0.058, 0.058, 0.007), Vector3(-0.08, 0.006, -0.542), "ash"]]},
	dragon = {gun = "sawed_off", takes = ["shells", "muzzle"], name = "DRAGON'S BREATH", tag = "DRAGON", what = "burns enemies, and fire spreads", price = 1400,
		times = {damage = 0.6, spread = 1.35}, sets = {burns = 4.5, dragon = true, fade = [4.0, 13.0, 0.15]},
		parts = [ # a jaw around the muzzles, and shells with orange tips
			["o", Vector3(0.126, 0.022, 0.12), Vector3(0, 0.05, -0.46), "barrels"], ["o", Vector3(0.03, 0.03, 0.07), Vector3(-0.036, 0.074, -0.43), "barrels"], ["o", Vector3(0.03, 0.03, 0.0705), Vector3(0.036, 0.074, -0.43), "barrels"], ["o", Vector3(0.126, 0.018, 0.1), Vector3(0, -0.014, -0.465), "barrels", Vector3(0.12, 0, 0)], ["o", Vector3(0.014, 0.08, 0.04), Vector3(-0.062, 0.02, -0.42), "barrels"], ["o", Vector3(0.014, 0.08, 0.04), Vector3(0.062, 0.02, -0.42), "barrels"],
			["o", Vector3(0.012, 0.024, 0.012), Vector3(-0.054, 0.042, -0.513), "barrels"], ["o", Vector3(0.012, 0.018, 0.012), Vector3(-0.026, 0.045, -0.516), "barrels"], ["o", Vector3(0.012, 0.018, 0.012), Vector3(0.026, 0.045, -0.516), "barrels"], ["o", Vector3(0.012, 0.024, 0.012), Vector3(0.054, 0.042, -0.513), "barrels"], ["o", Vector3(0.012, 0.018, 0.012), Vector3(-0.044, 0.0, -0.508), "barrels"], ["o", Vector3(0.012, 0.018, 0.012), Vector3(0.044, 0.0, -0.508), "barrels"],
			["!ff7a1a", Vector3(0.018, 0.012, 0.014), Vector3(-0.036, 0.094, -0.456), "barrels"], ["!ff7a1a", Vector3(0.018, 0.012, 0.014), Vector3(0.036, 0.094, -0.456), "barrels"], ["o", Vector3(0.014, 0.05, 0.014), Vector3(-0.04, 0.108, -0.4), "barrels", Vector3(0.7, 0, 0)], ["o", Vector3(0.014, 0.05, 0.014), Vector3(0.04, 0.108, -0.4), "barrels", Vector3(0.7, 0, 0)],
			["!ff5a14", Vector3(0.1, 0.006, 0.05), Vector3(0, -0.002, -0.47), "barrels"],
			["k", Vector3(0.012, 0.05, 0.098), Vector3(-0.057, 0.002, 0.034)], ["x", Vector3(0.024, 0.044, 0.024), Vector3(-0.071, 0.005, 0.002)], ["x", Vector3(0.024, 0.044, 0.024), Vector3(-0.071, 0.005, 0.034)], ["x", Vector3(0.024, 0.044, 0.024), Vector3(-0.071, 0.005, 0.066)], ["!ff7a1a", Vector3(0.025, 0.01, 0.025), Vector3(-0.071, 0.03, 0.002)], ["!ff7a1a", Vector3(0.025, 0.01, 0.025), Vector3(-0.071, 0.03, 0.034)], ["!ff7a1a", Vector3(0.025, 0.01, 0.025), Vector3(-0.071, 0.03, 0.066)]]},
	dynamite = {gun = "crossbow", takes = ["load", "quiver"], name = "DYNAMITE", tag = "DYNAMITE", what = "bolts that blow up on a short fuse", price = 1800,
		times = {reserve = 1.5}, sets = {tnt = 4.4},
		parts = [
			["x", Vector3(0.034, 0.034, 0.13), Vector3(-0.026, 0.044, -0.4), "mag"], ["x", Vector3(0.034, 0.034, 0.13), Vector3(0.026, 0.044, -0.4), "mag"], ["x", Vector3(0.034, 0.034, 0.13), Vector3(0, 0.012, -0.4), "mag"], ["k", Vector3(0.09, 0.074, 0.014), Vector3(0, 0.028, -0.37), "mag"], ["k", Vector3(0.09, 0.074, 0.014), Vector3(0, 0.028, -0.43), "mag"], ["c", Vector3(0.006, 0.006, 0.07), Vector3(-0.034, 0.072, -0.31), "mag", Vector3(0.5, 0, 0)], ["!ffb040", Vector3(0.012, 0.012, 0.012), Vector3(-0.034, 0.09, -0.278), "mag"],
			["k", Vector3(0.012, 0.07, 0.13), Vector3(-0.036, -0.02, 0.17)], ["x", Vector3(0.026, 0.1, 0.026), Vector3(-0.054, -0.01, 0.13)], ["x", Vector3(0.026, 0.1, 0.026), Vector3(-0.054, -0.01, 0.17)], ["x", Vector3(0.026, 0.1, 0.026), Vector3(-0.054, -0.01, 0.21)], ["c", Vector3(0.005, 0.03, 0.005), Vector3(-0.054, 0.055, 0.13), "", Vector3(0, 0, 0.3)], ["c", Vector3(0.005, 0.03, 0.005), Vector3(-0.054, 0.055, 0.17), "", Vector3(0, 0, -0.2)], ["c", Vector3(0.005, 0.03, 0.005), Vector3(-0.054, 0.055, 0.21), "", Vector3(0, 0, 0.2)]]},
	winch = {gun = "crossbow", takes = ["side"], name = "HEARSE WINCH", tag = "WINCH", what = "hold on: the winch reels enemies in, or you", price = 2200,
		sets = {winch = true}, pivots = {reel = Vector3(-0.066, 0.004, -0.13)},
		parts = [
			["d", Vector3(0.05, 0.02, 0.05), Vector3(-0.04, 0.004, -0.13)], ["d", Vector3(0.08, 0.014, 0.014), Vector3(-0.066, 0.004, -0.13)], ["d", Vector3(0.012, 0.012, 0.3), Vector3(-0.046, 0.016, -0.29)], ["s", Vector3(0.024, 0.024, 0.02), Vector3(-0.046, 0.022, -0.44)],
			["s", Vector3(0.008, 0.1, 0.05), Vector3(-0.09, 0.004, -0.13), "reel"], ["s", Vector3(0.008, 0.05, 0.1), Vector3(-0.09, 0.004, -0.13), "reel"], ["s", Vector3(0.0078, 0.078, 0.078), Vector3(-0.09, 0.004, -0.13), "reel", Vector3(0.785, 0, 0)], ["s", Vector3(0.008, 0.1, 0.05), Vector3(-0.044, 0.004, -0.13), "reel"], ["s", Vector3(0.008, 0.05, 0.1), Vector3(-0.044, 0.004, -0.13), "reel"], ["s", Vector3(0.0078, 0.078, 0.078), Vector3(-0.044, 0.004, -0.13), "reel", Vector3(0.785, 0, 0)],
			["k", Vector3(0.04, 0.066, 0.036), Vector3(-0.067, 0.004, -0.13), "reel"], ["k", Vector3(0.04, 0.036, 0.066), Vector3(-0.067, 0.004, -0.13), "reel"], ["g", Vector3(0.009, 0.014, 0.014), Vector3(-0.092, 0.036, -0.13), "reel"],
			["b", Vector3(0.01, 0.075, 0.014), Vector3(-0.1, 0.034, -0.13), "reel"], ["w", Vector3(0.036, 0.02, 0.02), Vector3(-0.118, 0.066, -0.13), "reel"]]},
	pyre = {gun = "bow", takes = ["load"], name = "PYRE", tag = "PYRE", what = "burning arrows, and fire spreads", price = 1900,
		times = {damage = 0.8}, sets = {burns = 6.0},
		wall = {hides = ["limb0", "limb1"], adds = [["o", Vector3(0.016, 0.016, 0.42), Vector3(-0.026, 0.022, -0.87), "mag"], ["s", Vector3(0.036, 0.024, 0.07), Vector3(-0.026, 0.022, -1.12), "mag"], ["r", Vector3(0.006, 0.05, 0.08), Vector3(-0.026, 0.046, -0.69), "mag"], ["r", Vector3(0.05, 0.006, 0.08), Vector3(-0.046, 0.022, -0.69), "mag"],
			["!ff6a14", Vector3(0.044, 0.044, 0.08), Vector3(-0.026, 0.056, -1.02), "mag", Vector3(0, 0, 0.3)], ["!ffa030", Vector3(0.03, 0.036, 0.07), Vector3(-0.026, 0.084, -0.975), "mag", Vector3(0.3, 0, 0)], ["!ff5210", Vector3(0.02, 0.026, 0.06), Vector3(-0.026, 0.11, -0.93), "mag", Vector3(0.5, 0, 0)], ["!ff6a14", Vector3(0.05, 0.02, 0.06), Vector3(-0.026, 0.0, -1.0), "mag"]]}, # with flames, that blow back
		parts = [
			["c", Vector3(0.04, 0.04, 0.1), Vector3(-0.026, 0.022, -1.03), "mag"], ["c", Vector3(0.046, 0.046, 0.03), Vector3(-0.026, 0.022, -1.05), "mag", Vector3(0, 0, 0.6)], ["!ff7a1a", Vector3(0.03, 0.05, 0.05), Vector3(-0.026, 0.026, -1.04), "mag", Vector3(0, 0, 0.3)],
			["c", Vector3(0.05, 0.03, 0.06), Vector3(0, 0.105, -0.402), "limb0"], ["c", Vector3(0.05, 0.03, 0.06), Vector3(0, -0.105, -0.402), "limb1"], ["c", Vector3(0.012, 0.09, 0.03), Vector3(-0.024, -0.15, -0.38), "limb1", Vector3(0.2, 0, -0.15)],
			["!ff5a14", Vector3(0.036, 0.012, 0.012), Vector3(0, 0.33, -0.402), "limb0"], ["!ff5a14", Vector3(0.036, 0.012, 0.012), Vector3(0, -0.33, -0.402), "limb1"], ["k", Vector3(0.036, 0.07, 0.036), Vector3(0, 0.34, -0.396), "limb0", Vector3(0.36, 0, 0)], ["k", Vector3(0.036, 0.07, 0.036), Vector3(0, -0.34, -0.396), "limb1", Vector3(-0.36, 0, 0)]]}, # charred
	feathers = {gun = "bow", takes = ["load"], name = "CROW FEATHERS", tag = "CROW", what = "arrows turn towards enemy heads", price = 2400,
		times = {flies = 0.85}, sets = {seeks = 7.0},
		wall = {hides = ["limb0", "limb1"], adds = [["o", Vector3(0.016, 0.016, 0.44), Vector3(-0.026, 0.022, -0.49), "mag"], ["s", Vector3(0.036, 0.024, 0.07), Vector3(-0.026, 0.022, -0.74), "mag"], ["k", Vector3(0.006, 0.06, 0.16), Vector3(-0.026, -0.004, -0.33), "mag", Vector3(0.2, 0, 0)]]},
		parts = [
			["k", Vector3(0.005, 0.05, 0.13), Vector3(-0.026, 0.05, -0.34), "mag", Vector3(-0.2, 0, 0)], ["k", Vector3(0.05, 0.005, 0.13), Vector3(-0.054, 0.022, -0.34), "mag", Vector3(0, 0.2, 0)], ["k", Vector3(0.004, 0.03, 0.06), Vector3(-0.026, 0.05, -0.25), "mag", Vector3(-0.35, 0, 0)],
			["k", Vector3(0.05, 0.006, 0.2), Vector3(-0.03, 0.26, -0.34), "limb0", Vector3(0.9, 0.3, 0.4)], ["k", Vector3(0.04, 0.006, 0.17), Vector3(0.028, 0.23, -0.35), "limb0", Vector3(1.1, -0.3, -0.4)], ["k", Vector3(0.04, 0.006, 0.15), Vector3(-0.03, 0.33, -0.32), "limb0", Vector3(0.7, 0.4, 0.5)],
			["k", Vector3(0.05, 0.006, 0.2), Vector3(-0.03, -0.3, -0.34), "limb1", Vector3(1.3, 0.3, 0.4)], ["k", Vector3(0.04, 0.006, 0.17), Vector3(0.028, -0.33, -0.34), "limb1", Vector3(1.1, -0.3, -0.4)],
			["o", Vector3(0.05, 0.05, 0.06), Vector3(0, 0.07, -0.425)], ["o", Vector3(0.02, 0.024, 0.07), Vector3(0, 0.062, -0.48)], ["k", Vector3(0.052, 0.014, 0.014), Vector3(0, 0.08, -0.435)], ["g", Vector3(0.0525, 0.008, 0.008), Vector3(0, 0.08, -0.435)]]}, # and the crow's skull looks where the player does
	gallows = {gun = "hangman", takes = ["rail", "gear"], name = "GALLOWS WHEEL", tag = "WHEEL", what = "G pulls every rope tight once more", price = 1900,
		sets = {wheel = true}, pivots = {wheel = Vector3(-0.085, 0.088, -0.275)},
		parts = [
			["w", Vector3(0.026, 0.12, 0.034), Vector3(-0.044, 0.05, -0.275)], ["w", Vector3(0.024, 0.024, 0.13), Vector3(-0.036, 0.0, -0.275)], ["b", Vector3(0.07, 0.018, 0.018), Vector3(-0.066, 0.088, -0.275)],
			["d", Vector3(0.018, 0.0459, 0.02), Vector3(-0.085, 0.088, -0.35), "wheel", Vector3(0, 0, 0)], ["d", Vector3(0.0178, 0.0459, 0.02), Vector3(-0.085, 0.1255, -0.34), "wheel", Vector3(0.524, 0, 0)], ["d", Vector3(0.018, 0.0459, 0.02), Vector3(-0.085, 0.153, -0.3125), "wheel", Vector3(1.047, 0, 0)], ["d", Vector3(0.0178, 0.0459, 0.02), Vector3(-0.085, 0.163, -0.275), "wheel", Vector3(1.571, 0, 0)], ["d", Vector3(0.018, 0.0459, 0.02), Vector3(-0.085, 0.153, -0.2375), "wheel", Vector3(2.094, 0, 0)], ["d", Vector3(0.0178, 0.0459, 0.02), Vector3(-0.085, 0.1255, -0.21), "wheel", Vector3(2.618, 0, 0)], ["d", Vector3(0.018, 0.0459, 0.02), Vector3(-0.085, 0.088, -0.2), "wheel", Vector3(3.142, 0, 0)], ["d", Vector3(0.0178, 0.0459, 0.02), Vector3(-0.085, 0.0505, -0.21), "wheel", Vector3(3.665, 0, 0)], ["d", Vector3(0.018, 0.0459, 0.02), Vector3(-0.085, 0.023, -0.2375), "wheel", Vector3(4.189, 0, 0)], ["d", Vector3(0.0178, 0.0459, 0.02), Vector3(-0.085, 0.013, -0.275), "wheel", Vector3(4.712, 0, 0)], ["d", Vector3(0.018, 0.0459, 0.02), Vector3(-0.085, 0.023, -0.3125), "wheel", Vector3(5.236, 0, 0)], ["d", Vector3(0.0178, 0.0459, 0.02), Vector3(-0.085, 0.0505, -0.34), "wheel", Vector3(5.76, 0, 0)],
			["w", Vector3(0.012, 0.15, 0.014), Vector3(-0.085, 0.088, -0.275), "wheel", Vector3(0, 0, 0)], ["w", Vector3(0.0117, 0.15, 0.014), Vector3(-0.085, 0.088, -0.275), "wheel", Vector3(1.047, 0, 0)], ["w", Vector3(0.0114, 0.15, 0.014), Vector3(-0.085, 0.088, -0.275), "wheel", Vector3(2.094, 0, 0)],
			["b", Vector3(0.026, 0.036, 0.036), Vector3(-0.085, 0.088, -0.275), "wheel"], ["!ffb040 1.2", Vector3(0.022, 0.014, 0.014), Vector3(-0.085, 0.163, -0.275), "wheel"], ["!ffb040 1.2", Vector3(0.022, 0.014, 0.014), Vector3(-0.085, 0.013, -0.275), "wheel"]]},
	fuse = {gun = "hangman", takes = ["stock", "muzzle"], name = "FUSE ROPE", tag = "FUSE", what = "the rope burns, and both ends blow up", price = 2100,
		sets = {fuse = 1.1, dyed = Color("7a2c1c")},
		parts = [
			["r", Vector3(0.034, 0.034, 0.12), Vector3(-0.046, -0.02, 0.24)], ["r", Vector3(0.034, 0.034, 0.12), Vector3(-0.046, -0.056, 0.24)], ["k", Vector3(0.042, 0.082, 0.016), Vector3(-0.044, -0.038, 0.21)], ["k", Vector3(0.042, 0.082, 0.016), Vector3(-0.044, -0.038, 0.27)],
			["c", Vector3(0.008, 0.008, 0.05), Vector3(-0.046, -0.02, 0.158)], ["!ff8a2a", Vector3(0.014, 0.014, 0.014), Vector3(-0.046, -0.02, 0.13)], # two sticks of dynamite on the stock, and a pan of embers under the muzzle that lights the rope
			["d", Vector3(0.05, 0.024, 0.06), Vector3(0, -0.028, -0.44)], ["!ff6a14 1.6", Vector3(0.036, 0.008, 0.044), Vector3(0, -0.013, -0.462)], ["d", Vector3(0.012, 0.05, 0.03), Vector3(-0.03, -0.012, -0.44)]]},
	battery = {gun = "nail_gun", takes = ["side", "muzzle"], name = "CAR BATTERY", tag = "LIVE", what = "current jumps from nail to nail", price = 1900,
		sets = {live = true},
		parts = [
			["k", Vector3(0.075, 0.085, 0.13), Vector3(-0.086, 0.012, -0.02)], ["y", Vector3(0.078, 0.02, 0.133), Vector3(-0.086, 0.034, -0.02)], ["o", Vector3(0.002, 0.03, 0.06), Vector3(-0.1245, 0.0, -0.02)], ["x", Vector3(0.018, 0.016, 0.018), Vector3(-0.1, 0.062, 0.02)], ["d", Vector3(0.018, 0.016, 0.018), Vector3(-0.1, 0.062, -0.06)], ["c", Vector3(0.082, 0.09, 0.014), Vector3(-0.084, 0.012, 0.03)], ["c", Vector3(0.082, 0.09, 0.014), Vector3(-0.084, 0.012, -0.07)],
			["x", Vector3(0.011, 0.011, 0.13), Vector3(-0.09, 0.085, -0.03), "", Vector3(0.35, 0, 0)], ["x", Vector3(0.011, 0.011, 0.2), Vector3(-0.066, 0.092, -0.17), "", Vector3(-0.2, -0.3, 0)], ["x", Vector3(0.011, 0.011, 0.14), Vector3(-0.034, 0.056, -0.31), "", Vector3(-0.35, -0.1, 0)],
			["k", Vector3(0.011, 0.011, 0.1), Vector3(-0.096, 0.076, -0.1), "", Vector3(0.2, 0, 0)], ["k", Vector3(0.011, 0.011, 0.2), Vector3(-0.076, 0.06, -0.23), "", Vector3(-0.25, -0.25, 0)], ["k", Vector3(0.011, 0.011, 0.07), Vector3(-0.04, 0.03, -0.345), "", Vector3(-0.2, -0.5, 0)],
			["u", Vector3(0.014, 0.034, 0.05), Vector3(-0.016, 0.03, -0.385), "", Vector3(0.3, 0, 0)], ["u", Vector3(0.014, 0.034, 0.05), Vector3(-0.024, 0.0, -0.385), "", Vector3(-0.3, 0.2, 0)], ["!7ad8ff", Vector3(0.024, 0.024, 0.014), Vector3(0, 0.01, -0.424)], ["!7ad8ff", Vector3(0.018, 0.006, 0.006), Vector3(-0.016, 0.03, -0.41)]]},
	lid = {gun = "nail_gun", takes = ["front"], name = "COFFIN LID", tag = "LID", what = "blocks 65% of the damage from ahead", price = 1600,
		times = {weight = 1.5}, sets = {shield = 0.35}, pivots = {lid = Vector3(-0.08, 0.0, -0.3)},
		parts = [
			["d", Vector3(0.1, 0.02, 0.02), Vector3(-0.08, 0.0, -0.3)], ["d", Vector3(0.1, 0.02, 0.02), Vector3(-0.08, -0.05, -0.27)],
			["w", Vector3(0.11, 0.4, 0.022), Vector3(-0.17, -0.09, -0.32), "lid"], ["w", Vector3(0.11, 0.46, 0.022), Vector3(-0.284, -0.08, -0.324), "lid"], ["w", Vector3(0.1, 0.38, 0.022), Vector3(-0.392, -0.1, -0.32), "lid"], ["w", Vector3(0.05, 0.24, 0.022), Vector3(-0.468, -0.07, -0.318), "lid"],
			["d", Vector3(0.36, 0.026, 0.014), Vector3(-0.29, 0.05, -0.302), "lid"], ["d", Vector3(0.36, 0.026, 0.014), Vector3(-0.29, -0.2, -0.302), "lid"], ["b", Vector3(0.018, 0.018, 0.012), Vector3(-0.13, 0.05, -0.292), "lid"], ["b", Vector3(0.018, 0.018, 0.012), Vector3(-0.284, 0.05, -0.292), "lid"], ["b", Vector3(0.018, 0.018, 0.012), Vector3(-0.44, 0.05, -0.292), "lid"],
			["b", Vector3(0.03, 0.26, 0.014), Vector3(-0.284, -0.07, -0.342), "lid"], ["b", Vector3(0.14, 0.03, 0.014), Vector3(-0.284, 0.01, -0.342), "lid"], # the cross is on the enemies' side
			["v", Vector3(0.09, 0.05, 0.004), Vector3(-0.37, 0.0, -0.307), "lid", Vector3(0, 0, 0.4)], ["k", Vector3(0.012, 0.09, 0.004), Vector3(-0.21, -0.06, -0.3075), "lid", Vector3(0, 0, 0.3)], ["k", Vector3(0.012, 0.07, 0.004), Vector3(-0.235, -0.07, -0.3075), "lid", Vector3(0, 0, 0.25)]]}, # scratched from inside by the dead
	grinder = {gun = "minigun", takes = ["muzzle"], name = "MEAT GRINDER", tag = "GRINDER", what = "saws shred enemies that get close", price = 2600,
		times = {weight = 1.1}, sets = {grinds = true},
		parts = [ # two saw blades, on the barrels
			["s", Vector3(0.27, 0.11, 0.01), Vector3(0.0000, -0.0100, -0.63), "barrels", Vector3(0, 0, 0.000)], ["s", Vector3(0.27, 0.11, 0.01), Vector3(0.0000, -0.0100, -0.63), "barrels", Vector3(0, 0, 1.571)], ["s", Vector3(0.27, 0.11, 0.01), Vector3(0.0000, -0.0100, -0.63), "barrels", Vector3(0, 0, 3.142)], ["s", Vector3(0.27, 0.11, 0.01), Vector3(0.0000, -0.0100, -0.63), "barrels", Vector3(0, 0, 4.712)],
			["d", Vector3(0.05, 0.026, 0.012), Vector3(0.1420, -0.0100, -0.63), "barrels", Vector3(0, 0, 0.600)], ["d", Vector3(0.05, 0.026, 0.012), Vector3(0.1149, 0.0735, -0.63), "barrels", Vector3(0, 0, 1.228)], ["d", Vector3(0.05, 0.026, 0.012), Vector3(0.0439, 0.1251, -0.63), "barrels", Vector3(0, 0, 1.857)], ["d", Vector3(0.05, 0.026, 0.012), Vector3(-0.0439, 0.1251, -0.63), "barrels", Vector3(0, 0, 2.485)], ["d", Vector3(0.05, 0.026, 0.012), Vector3(-0.1149, 0.0735, -0.63), "barrels", Vector3(0, 0, 3.113)], ["d", Vector3(0.05, 0.026, 0.012), Vector3(-0.1420, -0.0100, -0.63), "barrels", Vector3(0, 0, 3.742)], ["d", Vector3(0.05, 0.026, 0.012), Vector3(-0.1149, -0.0935, -0.63), "barrels", Vector3(0, 0, 4.370)], ["d", Vector3(0.05, 0.026, 0.012), Vector3(-0.0439, -0.1451, -0.63), "barrels", Vector3(0, 0, 4.998)], ["d", Vector3(0.05, 0.026, 0.012), Vector3(0.0439, -0.1451, -0.63), "barrels", Vector3(0, 0, 5.627)], ["d", Vector3(0.05, 0.026, 0.012), Vector3(0.1149, -0.0935, -0.63), "barrels", Vector3(0, 0, 6.255)],
			["s", Vector3(0.2, 0.08, 0.01), Vector3(0.0000, -0.0100, -0.47), "barrels", Vector3(0, 0, 0.400)], ["s", Vector3(0.2, 0.08, 0.01), Vector3(0.0000, -0.0100, -0.47), "barrels", Vector3(0, 0, 1.971)], ["s", Vector3(0.2, 0.08, 0.01), Vector3(0.0000, -0.0100, -0.47), "barrels", Vector3(0, 0, 3.542)], ["s", Vector3(0.2, 0.08, 0.01), Vector3(0.0000, -0.0100, -0.47), "barrels", Vector3(0, 0, 5.112)],
			["d", Vector3(0.042, 0.022, 0.012), Vector3(0.1060, -0.0100, -0.47), "barrels", Vector3(0, 0, 0.600)], ["d", Vector3(0.042, 0.022, 0.012), Vector3(0.0750, 0.0650, -0.47), "barrels", Vector3(0, 0, 1.385)], ["d", Vector3(0.042, 0.022, 0.012), Vector3(0.0000, 0.0960, -0.47), "barrels", Vector3(0, 0, 2.171)], ["d", Vector3(0.042, 0.022, 0.012), Vector3(-0.0750, 0.0650, -0.47), "barrels", Vector3(0, 0, 2.956)], ["d", Vector3(0.042, 0.022, 0.012), Vector3(-0.1060, -0.0100, -0.47), "barrels", Vector3(0, 0, 3.742)], ["d", Vector3(0.042, 0.022, 0.012), Vector3(-0.0750, -0.0850, -0.47), "barrels", Vector3(0, 0, 4.527)], ["d", Vector3(0.042, 0.022, 0.012), Vector3(-0.0000, -0.1160, -0.47), "barrels", Vector3(0, 0, 5.312)], ["d", Vector3(0.042, 0.022, 0.012), Vector3(0.0750, -0.0850, -0.47), "barrels", Vector3(0, 0, 6.098)],
			["g", Vector3(0.05, 0.05, 0.014), Vector3(0, -0.01, -0.64), "barrels"], ["v", Vector3(0.12, 0.03, 0.0125), Vector3(0.05, 0.04, -0.63), "barrels", Vector3(0, 0, 0.6)], ["v", Vector3(0.08, 0.04, 0.0125), Vector3(-0.07, -0.05, -0.63), "barrels", Vector3(0, 0, 0.8)]]},
	harness = {gun = "minigun", takes = ["body", "strap"], name = "PALLBEARER", tag = "HARNESS", what = "walk while you fire, and shoot straighter", price = 2200,
		times = {weight = 0.5, bloom = 0.3, spread = 0.7}, sets = {walk = 0.9, kick = 0.5}, pivots = {arm = Vector3(-0.1, -0.06, 0.08)},
		parts = [ # an arm with springs, from your chest
			["b", Vector3(0.05, 0.05, 0.05), Vector3(-0.1, -0.05, 0.07)], ["d", Vector3(0.02, 0.17, 0.02), Vector3(-0.086, 0.03, 0.07)], ["d", Vector3(0.17, 0.02, 0.03), Vector3(-0.01, 0.112, 0.12)], ["d", Vector3(0.02, 0.1, 0.02), Vector3(0.086, 0.06, 0.12)],
			["d", Vector3(0.022, 0.022, 0.24), Vector3(-0.13, -0.05, 0.19), "arm", Vector3(0.1, -0.3, 0)], ["d", Vector3(0.022, 0.022, 0.24), Vector3(-0.13, -0.1, 0.19), "arm", Vector3(0.1, -0.3, 0)], ["u", Vector3(0.03, 0.03, 0.02), Vector3(-0.118, -0.075, 0.13), "arm", Vector3(0.4, -0.3, 0)], ["u", Vector3(0.03, 0.03, 0.02), Vector3(-0.127, -0.075, 0.16), "arm", Vector3(0.4, -0.3, 0)], ["u", Vector3(0.03, 0.03, 0.02), Vector3(-0.136, -0.075, 0.19), "arm", Vector3(0.4, -0.3, 0)], ["u", Vector3(0.03, 0.03, 0.02), Vector3(-0.145, -0.075, 0.22), "arm", Vector3(0.4, -0.3, 0)], ["u", Vector3(0.03, 0.03, 0.02), Vector3(-0.154, -0.075, 0.25), "arm", Vector3(0.4, -0.3, 0)],
			["b", Vector3(0.05, 0.09, 0.05), Vector3(-0.165, -0.08, 0.31), "arm"], ["c", Vector3(0.16, 0.05, 0.03), Vector3(-0.12, -0.12, 0.36), "arm", Vector3(0, 0, 0.3)]]},
	vane = {gun = "tesla", takes = ["top"], name = "WEATHER VANE", tag = "VANE", what = "every 4th shot comes from the sky", price = 2800,
		sets = {storms = 4}, pivots = {vane = Vector3(-0.064, 0.13, 0.0)},
		parts = [
			["b", Vector3(0.03, 0.03, 0.03), Vector3(-0.054, 0.03, 0.0)], ["d", Vector3(0.012, 0.11, 0.012), Vector3(-0.064, 0.08, 0.0)], ["u", Vector3(0.018, 0.014, 0.018), Vector3(-0.064, 0.07, 0.0)], ["u", Vector3(0.018, 0.014, 0.018), Vector3(-0.064, 0.095, 0.0)], ["u", Vector3(0.01, 0.01, 0.2), Vector3(-0.054, 0.034, -0.12)],
			["d", Vector3(0.008, 0.008, 0.2), Vector3(-0.064, 0.138, 0.0), "vane"], ["b", Vector3(0.008, 0.034, 0.034), Vector3(-0.064, 0.138, -0.11), "vane", Vector3(0.785, 0, 0)], ["b", Vector3(0.007, 0.05, 0.04), Vector3(-0.064, 0.138, 0.095), "vane"],
			["k", Vector3(0.012, 0.04, 0.075), Vector3(-0.064, 0.17, 0.0), "vane", Vector3(0.2, 0, 0)], ["k", Vector3(0.012, 0.028, 0.03), Vector3(-0.064, 0.198, -0.034), "vane"], ["b", Vector3(0.007, 0.01, 0.026), Vector3(-0.064, 0.196, -0.06), "vane"], ["k", Vector3(0.01, 0.018, 0.05), Vector3(-0.064, 0.166, 0.054), "vane", Vector3(-0.25, 0, 0)], ["k", Vector3(0.022, 0.026, 0.05), Vector3(-0.064, 0.176, 0.008), "vane"], ["g", Vector3(0.0135, 0.006, 0.006), Vector3(-0.064, 0.2, -0.04), "vane"]]}, # a crow
	jar = {gun = "tesla", takes = ["side"], name = "LEYDEN JAR", tag = "JAR", what = "hold to pack four shots into one", price = 2600,
		sets = {jar = 4}, pivots = {spark = Vector3(-0.092, 0.03, -0.11)},
		parts = [
			["b", Vector3(0.09, 0.014, 0.09), Vector3(-0.092, -0.04, -0.11)], ["b", Vector3(0.09, 0.014, 0.09), Vector3(-0.092, 0.1, -0.11)], ["b", Vector3(0.05, 0.02, 0.05), Vector3(-0.092, 0.115, -0.11)], ["u", Vector3(0.012, 0.04, 0.012), Vector3(-0.092, 0.14, -0.11)], ["u", Vector3(0.022, 0.022, 0.022), Vector3(-0.092, 0.165, -0.11)],
			["e", Vector3(0.01, 0.13, 0.01), Vector3(-0.13, 0.03, -0.148)], ["e", Vector3(0.01, 0.13, 0.01), Vector3(-0.054, 0.03, -0.148)], ["e", Vector3(0.01, 0.13, 0.01), Vector3(-0.13, 0.03, -0.072)], ["e", Vector3(0.01, 0.13, 0.01), Vector3(-0.054, 0.03, -0.072)],
			["d", Vector3(0.05, 0.02, 0.03), Vector3(-0.045, -0.02, -0.08)], ["u", Vector3(0.012, 0.012, 0.09), Vector3(-0.05, 0.1, -0.17), "", Vector3(0.7, 0.5, 0)], ["g", Vector3(0.06, 0.11, 0.06), Vector3(-0.092, 0.03, -0.11), "spark"]]},
	# The ring is so wide that the player aims through the ring
	teeth = {gun = "gravity", takes = ["muzzle"], name = "BONE MILL", tag = "MILL", what = "grinds floating enemies to pieces", price = 2800,
		sets = {mills = true}, pivots = {ring = Vector3(0, 0, -0.17)},
		parts = [
			["d", Vector3(0.014, 0.1088, 0.03), Vector3(0.204, 0, -0.17), "ring", Vector3(0, 0, 0.000)], ["d", Vector3(0.014, 0.1088, 0.03), Vector3(0.1767, 0.102, -0.17), "ring", Vector3(0, 0, 0.524)], ["d", Vector3(0.014, 0.1088, 0.03), Vector3(0.102, 0.1767, -0.17), "ring", Vector3(0, 0, 1.047)], ["d", Vector3(0.014, 0.1088, 0.03), Vector3(0, 0.204, -0.17), "ring", Vector3(0, 0, 1.571)], ["d", Vector3(0.014, 0.1088, 0.03), Vector3(-0.102, 0.1767, -0.17), "ring", Vector3(0, 0, 2.094)], ["d", Vector3(0.014, 0.1088, 0.03), Vector3(-0.1767, 0.102, -0.17), "ring", Vector3(0, 0, 2.618)], ["d", Vector3(0.014, 0.1088, 0.03), Vector3(-0.204, 0, -0.17), "ring", Vector3(0, 0, 3.142)], ["d", Vector3(0.014, 0.1088, 0.03), Vector3(-0.1767, -0.102, -0.17), "ring", Vector3(0, 0, 3.665)], ["d", Vector3(0.014, 0.1088, 0.03), Vector3(-0.102, -0.1767, -0.17), "ring", Vector3(0, 0, 4.189)], ["d", Vector3(0.014, 0.1088, 0.03), Vector3(-0, -0.204, -0.17), "ring", Vector3(0, 0, 4.712)], ["d", Vector3(0.014, 0.1088, 0.03), Vector3(0.102, -0.1767, -0.17), "ring", Vector3(0, 0, 5.236)], ["d", Vector3(0.014, 0.1088, 0.03), Vector3(0.1767, -0.102, -0.17), "ring", Vector3(0, 0, 5.760)],
			["o", Vector3(0.0575, 0.022, 0.02), Vector3(0.1659, 0, -0.18), "ring", Vector3(0, 0, 0.000)], ["o", Vector3(0.0575, 0.022, 0.02), Vector3(0.1272, 0.1066, -0.18), "ring", Vector3(0, 0, 0.698)], ["o", Vector3(0.0575, 0.022, 0.02), Vector3(0.0288, 0.1633, -0.18), "ring", Vector3(0, 0, 1.396)], ["o", Vector3(0.0575, 0.022, 0.02), Vector3(-0.083, 0.1438, -0.18), "ring", Vector3(0, 0, 2.094)], ["o", Vector3(0.0575, 0.022, 0.02), Vector3(-0.1559, 0.0567, -0.18), "ring", Vector3(0, 0, 2.793)], ["o", Vector3(0.0575, 0.022, 0.02), Vector3(-0.1559, -0.0567, -0.18), "ring", Vector3(0, 0, 3.491)], ["o", Vector3(0.0575, 0.022, 0.02), Vector3(-0.083, -0.1438, -0.18), "ring", Vector3(0, 0, 4.189)], ["o", Vector3(0.0575, 0.022, 0.02), Vector3(0.0288, -0.1633, -0.18), "ring", Vector3(0, 0, 4.887)], ["o", Vector3(0.0575, 0.022, 0.02), Vector3(0.1272, -0.1066, -0.18), "ring", Vector3(0, 0, 5.585)],
			["g", Vector3(0.012, 0.012, 0.034), Vector3(0.2149, 0, -0.17), "ring"], ["g", Vector3(0.012, 0.012, 0.034), Vector3(-0.2149, 0, -0.17), "ring"], ["v", Vector3(0.0575, 0.024, 0.021), Vector3(0.1272, 0.1066, -0.181), "ring", Vector3(0, 0, 0.698)], ["v", Vector3(0.0575, 0.024, 0.021), Vector3(-0.083, -0.1438, -0.181), "ring", Vector3(0, 0, 4.189)]]},
	stone = {gun = "gravity", takes = ["side"], name = "HEADSTONE", tag = "STONE", what = "no one there? throws a gravestone", price = 2400,
		sets = {stone = true}, wall = {hides = ["clamps"]},
		parts = [
			["t", Vector3(0.024, 0.1, 0.09), Vector3(-0.078, 0.01, 0.05)], ["t", Vector3(0.024, 0.024, 0.066), Vector3(-0.078, 0.07, 0.05)], ["k", Vector3(0.004, 0.05, 0.01), Vector3(-0.0915, 0.024, 0.05)], ["k", Vector3(0.004, 0.01, 0.034), Vector3(-0.0915, 0.034, 0.05)], ["k", Vector3(0.004, 0.006, 0.05), Vector3(-0.0915, -0.014, 0.05)], ["c", Vector3(0.034, 0.018, 0.1), Vector3(-0.078, -0.042, 0.05)],
			["d", Vector3(0.13, 0.012, 0.012), Vector3(-0.01, 0.03, 0.09), "clamps"], ["d", Vector3(0.13, 0.012, 0.012), Vector3(-0.01, 0.03, 0.01), "clamps"], ["d", Vector3(0.012, 0.012, 0.16), Vector3(-0.07, -0.05, -0.06), "", Vector3(0, 0.1, 0)], ["s", Vector3(0.09, 0.012, 0.09), Vector3(-0.078, -0.055, -0.17), "", Vector3(0.25, 0, 0)], ["s", Vector3(0.05, 0.011, 0.04), Vector3(-0.078, -0.072, -0.225), "", Vector3(0.25, 0, 0)], ["c", Vector3(0.07, 0.014, 0.04), Vector3(-0.078, -0.046, -0.18), "", Vector3(0.3, 0.2, 0)]]}, # and the shovel the gun digs with
	wick = {gun = "bone", takes = ["teeth"], name = "MARROW CANDLE", tag = "CANDLE", what = "shots set enemies on fire", price = 1900,
		times = {damage = 0.9}, sets = {burns = 4.0},
		parts = [ # burns on the left, on a plate of bone, with wax down the side
			["o", Vector3(0.05, 0.0095, 0.05), Vector3(-0.056, 0.01, 0.01)], ["o", Vector3(0.03, 0.014, 0.022), Vector3(-0.032, 0.0, 0.01)], ["p", Vector3(0.028, 0.05, 0.028), Vector3(-0.056, 0.038, 0.01), "", Vector3.ZERO, ["round"]], ["p", Vector3(0.0095, 0.03, 0.0095), Vector3(-0.072, 0.03, 0.006)],
			["!ffb040 2.4", Vector3(0.0125, 0.02, 0.0125), Vector3(-0.056, 0.074, 0.01), "flame"], ["!ff6a1a 1.8", Vector3(0.0095, 0.014, 0.0095), Vector3(-0.056, 0.09, 0.01), "flame"]], pivots = {flame = Vector3(-0.056, 0.064, 0.01)}},
	knuckles = {gun = "bone", takes = ["joints"], name = "KNUCKLEBONES", tag = "BONES", what = "after 8 kills G rolls five new bones", price = 2200,
		sets = {rolls = true}, pivots = {dice = Vector3(-0.06, 0.02, 0.02)},
		parts = [ # a leather cup with four small bones
			["c", Vector3(0.05, 0.036, 0.05), Vector3(-0.06, 0.0, 0.02), "", Vector3.ZERO, ["round"]], ["w", Vector3(0.056, 0.0095, 0.056), Vector3(-0.06, 0.016, 0.02), "", Vector3.ZERO, ["round"]], ["c", Vector3(0.03, 0.016, 0.02), Vector3(-0.032, 0.0, 0.02)],
			["o", Vector3(0.018, 0.016, 0.018), Vector3(-0.07, 0.026, 0.01), "dice", Vector3(0.3, 0.4, 0)], ["o", Vector3(0.018, 0.016, 0.018), Vector3(-0.05, 0.027, 0.014), "dice", Vector3(0, 0.9, 0.4)], ["o", Vector3(0.018, 0.016, 0.018), Vector3(-0.062, 0.028, 0.034), "dice", Vector3(0.5, 0.1, 0.2)], ["o", Vector3(0.016, 0.014, 0.016), Vector3(-0.06, 0.04, 0.02), "dice", Vector3(0.2, 0.6, 0.6)]]},
	cage = {gun = "glutton", takes = ["muzzle"], name = "DOG MUZZLE", tag = "MUZZLE", what = "never bites, but eats only half", price = 1800,
		sets = {muzzled = true},
		parts = [ # an iron basket round the snout, off a big dog
			["d", Vector3(0.1, 0.0095, 0.0095), Vector3(0, 0.05, -0.27)], ["d", Vector3(0.1, 0.0095, 0.0095), Vector3(0, 0.05, -0.33)], ["d", Vector3(0.1, 0.0095, 0.0095), Vector3(0, 0.05, -0.39)], ["d", Vector3(0.0095, 0.06, 0.0095), Vector3(-0.052, 0.022, -0.27)], ["d", Vector3(0.0095, 0.06, 0.0095), Vector3(0.052, 0.022, -0.27)], ["d", Vector3(0.0095, 0.06, 0.0095), Vector3(-0.052, 0.022, -0.33)], ["d", Vector3(0.0095, 0.06, 0.0095), Vector3(0.052, 0.022, -0.33)],
			["d", Vector3(0.0095, 0.06, 0.0095), Vector3(-0.052, 0.022, -0.39)], ["d", Vector3(0.0095, 0.06, 0.0095), Vector3(0.052, 0.022, -0.39)], ["d", Vector3(0.0095, 0.0095, 0.13), Vector3(-0.03, 0.054, -0.33)], ["d", Vector3(0.0095, 0.0095, 0.13), Vector3(0, 0.054, -0.33)], ["d", Vector3(0.0095, 0.0095, 0.13), Vector3(0.03, 0.054, -0.33)], ["d", Vector3(0.0095, 0.0095, 0.13), Vector3(-0.054, 0, -0.33)], ["d", Vector3(0.0095, 0.0095, 0.13), Vector3(0.054, 0, -0.33)],
			["d", Vector3(0.0095, 0.09, 0.0095), Vector3(-0.03, -0.004, -0.405)], ["d", Vector3(0.0095, 0.09, 0.0095), Vector3(-0.01, -0.004, -0.405)], ["d", Vector3(0.0095, 0.09, 0.0095), Vector3(0.01, -0.004, -0.405)], ["d", Vector3(0.0095, 0.09, 0.0095), Vector3(0.03, -0.004, -0.405)], ["d", Vector3(0.074, 0.0095, 0.0095), Vector3(0, 0.04, -0.405)],
			["d", Vector3(0.1, 0.0095, 0.0095), Vector3(0, -0.079, -0.27), "jaw"], ["d", Vector3(0.1, 0.0095, 0.0095), Vector3(0, -0.079, -0.35), "jaw"], ["d", Vector3(0.0095, 0.0095, 0.13), Vector3(-0.03, -0.082, -0.31), "jaw"], ["d", Vector3(0.0095, 0.0095, 0.13), Vector3(0.03, -0.082, -0.31), "jaw"],
			["c", Vector3(0.012, 0.02, 0.09), Vector3(-0.05, 0.012, -0.225)], ["c", Vector3(0.012, 0.02, 0.09), Vector3(0.05, 0.012, -0.225)], ["b", Vector3(0.014, 0.026, 0.018), Vector3(-0.052, 0.012, -0.2)]]},
	stomach = {gun = "glutton", takes = ["belly"], name = "SECOND STOMACH", tag = "STOMACH", what = "full for longer, and G throws up", price = 2800,
		sets = {stomach = 2.0}, pivots = {sack = Vector3(-0.105, -0.012, -0.02)},
		parts = [ # on the left, where the player sees the stomach fill, with a gut to the neck
			["h", Vector3(0.07, 0.09, 0.12), Vector3(-0.105, -0.012, -0.02), "sack"], ["h", Vector3(0.052, 0.112, 0.09), Vector3(-0.105, -0.014, -0.02), "sack"], ["h", Vector3(0.086, 0.06, 0.084), Vector3(-0.105, -0.016, -0.02), "sack"], ["v", Vector3(0.089, 0.01, 0.05), Vector3(-0.105, -0.004, -0.03), "sack", Vector3(0, 0.3, 0)], ["v", Vector3(0.073, 0.01, 0.07), Vector3(-0.106, -0.034, -0.01), "sack", Vector3(0, -0.4, 0)], ["!9ab02a 0.8", Vector3(0.009, 0.05, 0.012), Vector3(-0.1455, -0.012, -0.04), "sack", Vector3(0.5, 0, 0)], ["!9ab02a 0.8", Vector3(0.009, 0.034, 0.012), Vector3(-0.1455, -0.02, 0.0), "sack", Vector3(-0.6, 0, 0)], ["v", Vector3(0.022, 0.022, 0.09), Vector3(-0.075, 0.03, -0.115), "", Vector3(0, 0.5, 0)],
			["v", Vector3(0.026, 0.024, 0.024), Vector3(-0.05, 0.024, -0.16)], ["c", Vector3(0.05, 0.014, 0.02), Vector3(-0.07, 0.04, -0.05)], ["c", Vector3(0.05, 0.014, 0.02), Vector3(-0.07, 0.04, 0.02)]]},
	tether = {gun = "scythe", takes = ["end"], name = "GRAVE CHAIN", tag = "CHAIN", what = "right click throws the scythe, on a chain", price = 3000,
		sets = {thrown = 15.0},
		wall = {adds = [["g", Vector3(0.014, 0.03, 0.05), Vector3(0.03, 0, -0.985)], ["d", Vector3(0.03, 0.014, 0.05), Vector3(0.03, 0, -0.947)], ["g", Vector3(0.014, 0.03, 0.05), Vector3(0.03, 0, -0.909)], ["d", Vector3(0.03, 0.014, 0.05), Vector3(0.03, 0, -0.871)], ["g", Vector3(0.014, 0.03, 0.05), Vector3(0.03, 0, -0.833)], ["d", Vector3(0.03, 0.014, 0.05), Vector3(0.03, 0, -0.795)], ["g", Vector3(0.014, 0.03, 0.05), Vector3(0.03, 0, -0.757)], ["d", Vector3(0.03, 0.014, 0.05), Vector3(0.03, 0, -0.719)]]}, # the chain on the hook
		parts = [
			["d", Vector3(0.05, 0.05, 0.016), Vector3(0, 0, 0.42), "", Vector3(0.3, 0, 0)], ["g", Vector3(0.048, 0.048, 0.014), Vector3(0, 0, 0.395), "", Vector3(-0.3, 0, 0)], ["d", Vector3(0.05, 0.05, 0.016), Vector3(0, 0, 0.37), "", Vector3(0.3, 0, 0)], ["d", Vector3(0.05, 0.05, 0.016), Vector3(0, 0, 0.02), "", Vector3(0.3, 0, 0)], ["g", Vector3(0.048, 0.048, 0.014), Vector3(0, 0, -0.005), "", Vector3(-0.3, 0, 0)], ["d", Vector3(0.05, 0.05, 0.016), Vector3(0, 0, -0.03), "", Vector3(0.3, 0, 0)],
			["d", Vector3(0.024, 0.05, 0.024), Vector3(0.0, -0.05, 0.47)], ["g", Vector3(0.012, 0.05, 0.026), Vector3(0.0, -0.09, 0.47)], ["d", Vector3(0.024, 0.05, 0.024), Vector3(0.0, -0.13, 0.465)], ["g", Vector3(0.012, 0.05, 0.026), Vector3(0.0, -0.17, 0.455)],
			["s", Vector3(0.05, 0.02, 0.05), Vector3(0.05, 0, -1.06), "", Vector3(0, 0.785, 0)], ["s", Vector3(0.09, 0.016, 0.03), Vector3(0.09, 0, -1.03), "", Vector3(0, -0.3, 0)], ["s", Vector3(0.06, 0.012, 0.018), Vector3(0.15, 0, -1.01), "", Vector3(0, -0.5, 0)]]}, # a hook at the back of the blade
	censer = {gun = "scythe", takes = ["hook"], name = "CENSER", tag = "CENSER", what = "each cut leaves choking smoke", price = 2600,
		sets = {incense = 5.0}, pivots = {censer = Vector3(0.02, -0.025, -0.82)},
		parts = [
			["b", Vector3(0.048, 0.048, 0.02), Vector3(0, 0, -0.82)], ["b", Vector3(0.006, 0.09, 0.006), Vector3(0.02, -0.07, -0.82), "censer"], ["b", Vector3(0.03, 0.012, 0.03), Vector3(0.02, -0.12, -0.82), "censer"], ["b", Vector3(0.07, 0.026, 0.07), Vector3(0.02, -0.138, -0.82), "censer"], ["g", Vector3(0.074, 0.012, 0.074), Vector3(0.02, -0.156, -0.82), "censer"], ["b", Vector3(0.082, 0.034, 0.082), Vector3(0.02, -0.178, -0.82), "censer"], ["b", Vector3(0.05, 0.014, 0.05), Vector3(0.02, -0.201, -0.82), "censer"], ["b", Vector3(0.012, 0.024, 0.012), Vector3(0.02, -0.215, -0.82), "censer"]]},
	snow = {gun = "freeze", takes = ["muzzle"], name = "SNOW CANNON", tag = "BLIZZARD", what = "a blizzard: short, but wide", price = 2500,
		sets = {cone = 9.0},
		parts = [
			["d", Vector3(0.15, 0.014, 0.13), Vector3(0, 0.029, -0.45), "", Vector3(0.42, 0, 0)], ["d", Vector3(0.15, 0.014, 0.13), Vector3(0, -0.109, -0.45), "", Vector3(-0.42, 0, 0)], ["d", Vector3(0.014, 0.13, 0.13), Vector3(0.082, -0.04, -0.45), "", Vector3(0, -0.42, 0)], ["d", Vector3(0.014, 0.13, 0.13), Vector3(-0.082, -0.04, -0.45), "", Vector3(0, 0.42, 0)],
			["s", Vector3(0.23, 0.02, 0.016), Vector3(0, 0.062, -0.512)], ["s", Vector3(0.23, 0.02, 0.016), Vector3(0, -0.142, -0.512)], ["s", Vector3(0.02, 0.2, 0.016), Vector3(0.115, -0.04, -0.512)], ["s", Vector3(0.02, 0.2, 0.016), Vector3(-0.115, -0.04, -0.512)], ["g", Vector3(0.12, 0.1, 0.01), Vector3(0, -0.04, -0.41)],
			["e", Vector3(0.09, 0.02, 0.03), Vector3(-0.05, 0.067, -0.5)], ["e", Vector3(0.05, 0.03, 0.026), Vector3(0.07, 0.069, -0.505)], ["e", Vector3(0.014, 0.07, 0.014), Vector3(-0.08, -0.175, -0.51)], ["e", Vector3(0.014, 0.05, 0.014), Vector3(-0.03, -0.165, -0.51)], ["e", Vector3(0.014, 0.08, 0.014), Vector3(0.05, -0.18, -0.51)], ["e", Vector3(0.026, 0.05, 0.026), Vector3(-0.125, 0.005, -0.5)]]},
	ice = {gun = "freeze", takes = ["side", "muzzle"], name = "BLACK ICE", tag = "ICE", what = "spray the floor, and enemies slip", price = 2300,
		sets = {glazes = 15.0},
		parts = [
			["s", Vector3(0.06, 0.06, 0.16), Vector3(-0.08, 0.0, 0.01)], ["s", Vector3(0.05, 0.07, 0.15), Vector3(-0.08, 0.0, 0.01)], ["g", Vector3(0.0635, 0.0635, 0.02), Vector3(-0.08, 0.0, -0.03)], ["b", Vector3(0.03, 0.03, 0.03), Vector3(-0.08, 0.0, -0.08)], ["u", Vector3(0.014, 0.014, 0.2), Vector3(-0.07, 0.0, -0.19), "", Vector3(0, -0.12, 0)], ["u", Vector3(0.014, 0.05, 0.014), Vector3(-0.058, -0.02, -0.29)],
			["d", Vector3(0.09, 0.02, 0.05), Vector3(-0.02, -0.052, -0.4), "", Vector3(0.6, 0, 0)], ["d", Vector3(0.11, 0.014, 0.03), Vector3(-0.02, -0.068, -0.424), "", Vector3(0.6, 0, 0)], ["g", Vector3(0.09, 0.008, 0.02), Vector3(-0.02, -0.074, -0.43), "", Vector3(0.6, 0, 0)], ["e", Vector3(0.05, 0.03, 0.05), Vector3(-0.085, 0.036, 0.03)], ["e", Vector3(0.03, 0.02, 0.06), Vector3(-0.07, 0.034, -0.03)], ["e", Vector3(0.012, 0.04, 0.012), Vector3(-0.06, -0.1, -0.42)], ["e", Vector3(0.012, 0.03, 0.012), Vector3(0.01, -0.095, -0.42)]]},
}

# What an attachment does to a gun's numbers.
static func alter(stats: Dictionary, fit: String) -> void:
	var times: Dictionary = ALL[fit].get("times", {})
	for key: String in times:
		if stats.get(key, 0):
			var by: float = times[key] # with types, because the other thread makes guns as well
			var was: float = stats[key]
			if stats[key] is int:
				stats[key] = int(was * by)
			else:
				stats[key] = was * by
	stats.merge(ALL[fit].get("sets", {}), true)
	match fit:
		"slug":
			stats.what = ALL.slug.what
			var damage: float = stats.damage
			var pellets: float = stats.pellets
			stats.damage = int(damage * pellets * 0.7)
			stats.erase("pellets")
			stats.merge({spread = 0.012, choke = 0.65, pierce = 1, heavy = true, fade = [22.0, 50.0, 0.4]}, true)
		"feathers": # so the arrow has a next head to turn to
			var pierce: int = stats.get("pierce", 0)
			stats.pierce = pierce + 1
		"dragon": # enemies stay on the feet, and come at the player burning
			stats.erase("knock")
			stats.erase("shove")
