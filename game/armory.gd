extends RefCounted
# What the guns look like and how they move: coffin wood, girder steel, bone, brass and gravestone. The numbers are in guns.gd.
#
# parts: [material, size, middle, group, turn]. Groups move on their own (slide, mag, drum ...); "" doesn't. The muzzle is towards -z.
# pivots: what a group turns around. grip and fore: where the right and left hand hold it, and hands: how (see shape).
# swap: for a gun whose new magazine is out before the old one is gone. from: in your hand. out: the old one leaves. home: the new one
# is in. by: where you hold it.
# reload: for each group, "gun" for the whole thing and "left" for that hand: [when 0-1, moved by, turned by] ...
# events: [when, what, sound, pitch, louder by]: "drop" throws the old magazine away, "shells" throws out empties one by one, "seat" and "rack" jolt
# your hands, "" is only a sound. Every sound belongs to something you see move at that moment.

const Arena := preload("res://game/arena.gd")
const LOOKS := { # colour, how metallic, how rough
	d = ["31363f", 0.55, 0.42], s = ["8d949c", 0.7, 0.32], k = ["17181b", 0.1, 0.7], w = ["5e3a1f", 0.0, 0.75], b = ["b98b3c", 0.75, 0.3], o = ["d3c7a3", 0.0, 0.7],
	c = ["6b6250", 0.0, 0.95], y = ["c3921b", 0.15, 0.55], t = ["5b605b", 0.0, 0.95], u = ["a8562c", 0.75, 0.32], r = ["6e2018", 0.1, 0.6], e = ["d4ecf2", 0.0, 0.4],
	glove = ["211c19", 0.0, 0.85], sleeve = ["3b3a2e", 0.0, 0.95], skin = ["b98a6c", 0.0, 0.8]}

const MODELS := {
	pistol = {
		hands = ["fist", "support", "cup"], pivots = {hammer = Vector3(0, 0.015, 0.085)}, grip = Vector3(0, -0.105, 0.045), fore = Vector3(-0.004, -0.13, 0.035),
		parts = [
			["d", Vector3(0.054, 0.046, 0.35), Vector3(0, 0.024, -0.1), "slide"], ["s", Vector3(0.056, 0.02, 0.066), Vector3(0, 0.034, -0.07), "slide"], ["s", Vector3(0.03, 0.03, 0.02), Vector3(0, 0.018, -0.278), "slide"],
			["k", Vector3(0.057, 0.036, 0.006), Vector3(0, 0.024, 0.028), "slide"], ["k", Vector3(0.057, 0.036, 0.006), Vector3(0, 0.024, 0.042), "slide"], ["k", Vector3(0.057, 0.036, 0.006), Vector3(0, 0.024, 0.056), "slide"],
			["g", Vector3(0.058, 0.006, 0.13), Vector3(0, 0.006, -0.17), "slide"],
			["s", Vector3(0.048, 0.036, 0.3), Vector3(0, -0.019, -0.09)], ["k", Vector3(0.032, 0.02, 0.1), Vector3(0, -0.044, -0.18)],
			["d", Vector3(0.014, 0.008, 0.084), Vector3(0, -0.082, -0.042)], ["d", Vector3(0.014, 0.048, 0.009), Vector3(0, -0.058, -0.085)], ["b", Vector3(0.009, 0.03, 0.009), Vector3(0, -0.052, -0.038)],
			["k", Vector3(0.044, 0.155, 0.078), Vector3(0, -0.105, 0.042), "", Vector3(-0.2, 0, 0)], ["w", Vector3(0.052, 0.118, 0.056), Vector3(0, -0.102, 0.042), "", Vector3(-0.2, 0, 0)],
			["b", Vector3(0.056, 0.064, 0.009), Vector3(0, -0.1, 0.042), "", Vector3(-0.2, 0, 0)], ["b", Vector3(0.056, 0.009, 0.034), Vector3(0, -0.088, 0.04), "", Vector3(-0.2, 0, 0)],
			["s", Vector3(0.014, 0.034, 0.016), Vector3(0, 0.03, 0.088), "hammer"],
			["s", Vector3(0.03, 0.14, 0.05), Vector3(0, -0.11, 0.043), "mag", Vector3(-0.2, 0, 0)], ["b", Vector3(0.046, 0.016, 0.084), Vector3(0, -0.19, 0.06), "mag", Vector3(-0.2, 0, 0)]],
		reload = {
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3(-0.05, 0.05, 0.02), Vector3(0.42, 0.35, -0.55)], [0.48, Vector3(-0.05, 0.03, 0.03), Vector3(0.36, 0.3, -0.5)], [0.56, Vector3(-0.05, 0.075, 0.02), Vector3(0.48, 0.32, -0.5)], [0.72, Vector3(-0.03, 0.02, 0.04), Vector3(0.2, 0.15, 0.2)], [0.84, Vector3(-0.02, 0.01, 0.0), Vector3(-0.05, 0.1, 0.12)], [1, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.2, Vector3(-0.08, -0.4, 0.2), Vector3(0.3, 0, 0)], [0.4, Vector3(-0.03, -0.34, 0.14), Vector3(0.3, 0, 0)], [0.53, Vector3(0, -0.09, 0.02), Vector3.ZERO], [0.6, Vector3(0, -0.09, 0.02), Vector3.ZERO], [0.72, Vector3(0, 0.18, 0.02), Vector3(0, 0, -0.4)], [0.8, Vector3(0, 0.18, 0.09), Vector3(0, 0, -0.4)], [0.86, Vector3(-0.05, 0.14, 0.12), Vector3(0, 0, -0.4)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.13, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3(-0.03, -0.5, 0.2), Vector3.ZERO], [0.4, Vector3(-0.03, -0.26, 0.1), Vector3(0.3, 0, 0)], [0.53, Vector3.ZERO, Vector3.ZERO]],
			slide = [[0, Vector3(0, 0, 0.06), Vector3.ZERO], [0.74, Vector3(0, 0, 0.06), Vector3.ZERO], [0.8, Vector3(0, 0, 0.085), Vector3.ZERO], [0.83, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.13, "drop", "mag_out", 1.1], [0.54, "seat", "mag_in", 1.1], [0.83, "rack", "rack", 1.15]],
	},
	sawed_off = {
		pivots = {barrels = Vector3(0, -0.03, -0.02), mag = Vector3(0, -0.03, -0.02), hammer = Vector3(0, 0.02, 0.04)}, grip = Vector3(0, -0.085, 0.1), fore = Vector3(0, -0.055, -0.24),
		parts = [
			["d", Vector3(0.05, 0.05, 0.46), Vector3(-0.0265, 0.022, -0.27), "barrels"], ["d", Vector3(0.05, 0.05, 0.46), Vector3(0.0265, 0.022, -0.27), "barrels"], ["k", Vector3(0.032, 0.032, 0.012), Vector3(-0.0265, 0.022, -0.498), "barrels"], ["k", Vector3(0.032, 0.032, 0.012), Vector3(0.0265, 0.022, -0.498), "barrels"],
			["s", Vector3(0.012, 0.012, 0.44), Vector3(0, 0.05, -0.27), "barrels"], ["b", Vector3(0.112, 0.056, 0.018), Vector3(0, 0.022, -0.46), "barrels"], ["b", Vector3(0.112, 0.056, 0.014), Vector3(0, 0.022, -0.32), "barrels"],
			["w", Vector3(0.088, 0.05, 0.22), Vector3(0, -0.024, -0.23), "barrels"], ["c", Vector3(0.094, 0.056, 0.05), Vector3(0, -0.024, -0.2), "barrels"], ["c", Vector3(0.093, 0.055, 0.03), Vector3(0, -0.024, -0.27), "barrels"],
			["g", Vector3(0.114, 0.012, 0.016), Vector3(0, 0.022, -0.39), "barrels"],
			["r", Vector3(0.036, 0.036, 0.05), Vector3(-0.0265, 0.022, -0.045), "mag"], ["r", Vector3(0.036, 0.036, 0.05), Vector3(0.0265, 0.022, -0.045), "mag"], ["b", Vector3(0.04, 0.04, 0.012), Vector3(-0.0265, 0.022, -0.02), "mag"], ["b", Vector3(0.04, 0.04, 0.012), Vector3(0.0265, 0.022, -0.02), "mag"],
			["s", Vector3(0.1, 0.085, 0.09), Vector3(0, 0.002, 0.036)], ["b", Vector3(0.104, 0.03, 0.05), Vector3(0, 0.0, 0.036)], ["s", Vector3(0.016, 0.034, 0.016), Vector3(-0.024, 0.055, 0.07), "hammer"], ["s", Vector3(0.016, 0.034, 0.016), Vector3(0.024, 0.055, 0.07), "hammer"],
			["w", Vector3(0.06, 0.08, 0.13), Vector3(0, -0.03, 0.13), "", Vector3(-0.5, 0, 0)], ["w", Vector3(0.056, 0.12, 0.07), Vector3(0, -0.1, 0.16), "", Vector3(-0.4, 0, 0)], ["o", Vector3(0.06, 0.016, 0.08), Vector3(0, -0.16, 0.185), "", Vector3(-0.4, 0, 0)],
			["o", Vector3(0.063, 0.036, 0.03), Vector3(0, -0.075, 0.15), "", Vector3(-0.4, 0, 0)], ["k", Vector3(0.0645, 0.01, 0.008), Vector3(0, -0.072, 0.142), "", Vector3(-0.4, 0, 0)],
			["d", Vector3(0.014, 0.008, 0.09), Vector3(0, -0.085, 0.04)], ["b", Vector3(0.009, 0.03, 0.009), Vector3(0, -0.055, 0.03)], ["b", Vector3(0.009, 0.03, 0.009), Vector3(0, -0.055, 0.05)]],
		reload = { # breaks open, throws both out, thumbs two in, flicks shut
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(-0.04, 0.04, 0.0), Vector3(0.35, 0.2, 0.25)], [0.18, Vector3(-0.05, 0.08, 0.06), Vector3(0.75, 0.25, 0.3)], [0.3, Vector3(-0.05, 0.05, 0.03), Vector3(0.55, 0.3, 0.2)], [0.74, Vector3(-0.05, 0.04, 0.03), Vector3(0.5, 0.3, 0.15)], [0.82, Vector3(-0.02, -0.04, 0.0), Vector3(0.1, 0.1, -0.3)], [0.87, Vector3(0, 0.06, 0.02), Vector3(0.45, 0, 0.1)], [1, Vector3.ZERO, Vector3.ZERO]],
			barrels = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3.ZERO, Vector3.ZERO], [0.17, Vector3.ZERO, Vector3(-1.05, 0, 0)], [0.22, Vector3.ZERO, Vector3(-0.9, 0, 0)], [0.8, Vector3.ZERO, Vector3(-0.9, 0, 0)], [0.86, Vector3.ZERO, Vector3.ZERO]],
			# the shells share the barrels' hinge, so (0, 0.78, 0.62) is straight out of the open breech
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3.ZERO, Vector3.ZERO], [0.17, Vector3.ZERO, Vector3(-1.05, 0, 0)], [0.18, Vector3(-0.2, -0.5, 0.5), Vector3(-0.9, 0, 0)], [0.36, Vector3(-0.12, -0.02, 0.3), Vector3(-0.9, 0.3, 0)], [0.48, Vector3(0, 0.102, 0.081), Vector3(-0.9, 0, 0)], [0.6, Vector3.ZERO, Vector3(-0.9, 0, 0)], [0.8, Vector3.ZERO, Vector3(-0.9, 0, 0)], [0.86, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3.ZERO, Vector3.ZERO], [0.17, Vector3(0, -0.17, 0.11), Vector3(-1.0, 0, 0)], [0.27, Vector3(-0.22, -0.35, 0.4), Vector3(0, 0, -0.8)], [0.36, Vector3(-0.19, 0.07, 0.5), Vector3(0.1, 0, -0.9)], [0.48, Vector3(-0.06, 0.16, 0.28), Vector3(0.1, 0, -1.0)], [0.6, Vector3(-0.06, 0.06, 0.2), Vector3(0.1, 0, -1.0)], [0.67, Vector3(-0.15, 0.06, 0.22), Vector3(0.1, 0, -0.8)], [0.77, Vector3(0, -0.17, 0.1), Vector3(-0.9, 0, 0)], [0.86, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.1, "seat", "clack", 1.1, -2], [0.16, "shells", "mag_out", 1.3, -4], [0.55, "", "shell_in", 1.0], [0.61, "seat", "shell_in", 0.9], [0.86, "rack", "clack", 0.8, 1]],
	},
	smg = {
		grip = Vector3(0, -0.1, 0.075), fore = Vector3(0, -0.05, -0.24),
		parts = [
			["d", Vector3(0.062, 0.072, 0.34), Vector3(0, 0, -0.05)], ["k", Vector3(0.046, 0.02, 0.3), Vector3(0, 0.044, -0.05)], ["s", Vector3(0.012, 0.008, 0.28), Vector3(0, 0.056, -0.05)],
			["w", Vector3(0.056, 0.05, 0.16), Vector3(0, -0.012, -0.29)], ["b", Vector3(0.06, 0.054, 0.012), Vector3(0, -0.012, -0.225)], ["b", Vector3(0.06, 0.054, 0.012), Vector3(0, -0.012, -0.355)], ["k", Vector3(0.0585, 0.008, 0.1), Vector3(0, -0.005, -0.29)],
			["s", Vector3(0.026, 0.026, 0.235), Vector3(0, 0.024, -0.33)], ["d", Vector3(0.036, 0.036, 0.05), Vector3(0, 0.024, -0.43)], ["k", Vector3(0.038, 0.01, 0.008), Vector3(0, 0.024, -0.42)], ["k", Vector3(0.038, 0.01, 0.008), Vector3(0, 0.024, -0.44)],
			["k", Vector3(0.052, 0.07, 0.064), Vector3(0, -0.066, -0.11)], ["s", Vector3(0.034, 0.25, 0.046), Vector3(0, -0.18, -0.11), "mag"], ["k", Vector3(0.036, 0.008, 0.048), Vector3(0, -0.16, -0.11), "mag"], ["k", Vector3(0.036, 0.008, 0.048), Vector3(0, -0.2, -0.11), "mag"], ["k", Vector3(0.036, 0.008, 0.048), Vector3(0, -0.24, -0.11), "mag"], ["b", Vector3(0.044, 0.016, 0.058), Vector3(0, -0.308, -0.11), "mag"],
			["k", Vector3(0.044, 0.135, 0.062), Vector3(0, -0.1, 0.075), "", Vector3(-0.2, 0, 0)], ["c", Vector3(0.05, 0.05, 0.068), Vector3(0, -0.1, 0.075), "", Vector3(-0.2, 0, 0)],
			["d", Vector3(0.014, 0.008, 0.09), Vector3(0, -0.082, 0.0)], ["b", Vector3(0.009, 0.03, 0.009), Vector3(0, -0.052, 0.01)],
			["s", Vector3(0.012, 0.012, 0.2), Vector3(-0.036, 0.0, 0.2)], ["s", Vector3(0.012, 0.012, 0.2), Vector3(0.036, 0.0, 0.2)], ["k", Vector3(0.09, 0.09, 0.018), Vector3(0, -0.02, 0.305)],
			["s", Vector3(0.05, 0.014, 0.018), Vector3(-0.05, 0.022, -0.07), "bolt"], ["o", Vector3(0.026, 0.036, 0.036), Vector3(-0.082, 0.022, -0.07), "bolt"], ["b", Vector3(0.01, 0.026, 0.03), Vector3(-0.065, 0.022, -0.07), "bolt"], ["k", Vector3(0.0635, 0.018, 0.17), Vector3(0, 0.022, -0.02)],
			["o", Vector3(0.024, 0.028, 0.024), Vector3(-0.045, -0.055, 0.03)], ["k", Vector3(0.026, 0.007, 0.018), Vector3(-0.045, -0.052, 0.029)], ["s", Vector3(0.004, 0.03, 0.004), Vector3(-0.045, -0.03, 0.03)],
			["g", Vector3(0.0645, 0.008, 0.12), Vector3(0, -0.016, -0.12)]],
		reload = { # tears the old one out sideways, slaps the next one in, slaps the bolt
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(-0.05, 0.05, 0.04), Vector3(0.3, 0.45, 0.5)], [0.2, Vector3(-0.03, 0.04, 0.05), Vector3(0.25, 0.5, 0.65)], [0.45, Vector3(-0.05, 0.03, 0.04), Vector3(0.35, 0.4, 0.45)], [0.52, Vector3(-0.05, 0.09, 0.03), Vector3(0.5, 0.4, 0.4)], [0.68, Vector3(-0.02, 0.02, 0.03), Vector3(0.15, 0.3, -0.5)], [0.78, Vector3(-0.02, 0.02, 0.07), Vector3(0.12, 0.22, -0.55)], [0.82, Vector3(-0.02, 0.03, 0.0), Vector3(0.05, 0.2, -0.4)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3.ZERO, Vector3.ZERO], [0.16, Vector3(-0.02, -0.1, 0.0), Vector3(0, 0, -0.2)], [0.17, Vector3(-0.1, -0.6, 0.1), Vector3.ZERO], [0.36, Vector3(-0.06, -0.3, 0.05), Vector3(0.2, 0, 0.2)], [0.5, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.11, Vector3(0, -0.13, 0.13), Vector3(0.3, 0, 0)], [0.17, Vector3(-0.16, -0.24, 0.12), Vector3(0.3, 0, -0.5)], [0.27, Vector3(-0.2, -0.6, 0.2), Vector3.ZERO], [0.36, Vector3(-0.06, -0.46, 0.18), Vector3(0.2, 0, 0)], [0.5, Vector3(0, -0.24, 0.13), Vector3(0.2, 0, 0)], [0.57, Vector3(0, -0.27, 0.13), Vector3(0.2, 0, 0)], [0.67, Vector3(-0.1, 0.02, 0.16), Vector3(0, 0, 0.3)], [0.7, Vector3(-0.09, 0.05, 0.165), Vector3(0, 0, 0.3)], [0.78, Vector3(-0.09, 0.05, 0.28), Vector3(0, 0, 0.3)], [0.84, Vector3(-0.14, -0.02, 0.27), Vector3(0, 0, 0.2)], [1, Vector3.ZERO, Vector3.ZERO]],
			bolt = [[0, Vector3.ZERO, Vector3.ZERO], [0.7, Vector3.ZERO, Vector3.ZERO], [0.78, Vector3(0, 0, 0.115), Vector3.ZERO], [0.805, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.12, "", "mag_out", 1.0], [0.16, "drop"], [0.51, "seat", "mag_in", 1.0], [0.76, "rack", "rack", 1.05]],
	},
	revolver = {
		hands = ["fist", "support", "cup"], pivots = {drum = Vector3(0, -0.002, -0.045), hammer = Vector3(0, 0.01, 0.05)}, grip = Vector3(0, -0.1, 0.09), fore = Vector3(-0.004, -0.13, 0.075),
		parts = [
			["s", Vector3(0.036, 0.022, 0.15), Vector3(0, 0.049, -0.035)], ["s", Vector3(0.044, 0.1, 0.034), Vector3(0, -0.004, 0.03)], ["s", Vector3(0.036, 0.022, 0.13), Vector3(0, -0.055, -0.04)], ["s", Vector3(0.043, 0.1, 0.024), Vector3(0, -0.004, -0.115)],
			["d", Vector3(0.04, 0.046, 0.36), Vector3(0, 0.026, -0.3)], ["d", Vector3(0.03, 0.034, 0.27), Vector3(0, -0.012, -0.26)], ["k", Vector3(0.024, 0.024, 0.014), Vector3(0, 0.026, -0.485)],
			["s", Vector3(0.014, 0.014, 0.34), Vector3(0, 0.055, -0.3)], ["k", Vector3(0.042, 0.007, 0.034), Vector3(0, 0.042, -0.2)], ["k", Vector3(0.042, 0.007, 0.034), Vector3(0, 0.042, -0.26)], ["k", Vector3(0.042, 0.007, 0.034), Vector3(0, 0.042, -0.32)], ["k", Vector3(0.042, 0.007, 0.034), Vector3(0, 0.042, -0.38)],
			["s", Vector3(0.092, 0.05, 0.096), Vector3(0, -0.002, -0.045), "drum"], ["s", Vector3(0.05, 0.092, 0.094), Vector3(0, -0.002, -0.045), "drum"], ["s", Vector3(0.075, 0.075, 0.092), Vector3(0, -0.002, -0.045), "drum", Vector3(0, 0, 0.785)],
			["b", Vector3(0.018, 0.018, 0.1), Vector3(0.03, -0.002, -0.045), "mag"], ["b", Vector3(0.018, 0.018, 0.1), Vector3(-0.03, -0.002, -0.045), "mag"], ["b", Vector3(0.018, 0.018, 0.1), Vector3(0.015, 0.024, -0.045), "mag"], ["b", Vector3(0.018, 0.018, 0.1), Vector3(-0.015, 0.024, -0.045), "mag"], ["b", Vector3(0.018, 0.018, 0.1), Vector3(0.015, -0.028, -0.045), "mag"], ["b", Vector3(0.018, 0.018, 0.1), Vector3(-0.015, -0.028, -0.045), "mag"],
			["g", Vector3(0.0945, 0.012, 0.018), Vector3(0, -0.002, -0.07), "drum"], ["g", Vector3(0.012, 0.0945, 0.018), Vector3(0, -0.002, -0.07), "drum"],
			["s", Vector3(0.016, 0.04, 0.02), Vector3(0, 0.05, 0.06), "hammer"],
			["o", Vector3(0.046, 0.15, 0.062), Vector3(0, -0.1, 0.095), "", Vector3(-0.35, 0, 0)], ["w", Vector3(0.05, 0.06, 0.066), Vector3(0, -0.13, 0.106), "", Vector3(-0.35, 0, 0)], ["b", Vector3(0.054, 0.014, 0.074), Vector3(0, -0.174, 0.122), "", Vector3(-0.35, 0, 0)],
			["d", Vector3(0.014, 0.008, 0.08), Vector3(0, -0.105, 0.0)], ["d", Vector3(0.014, 0.04, 0.008), Vector3(0, -0.086, -0.036)], ["b", Vector3(0.009, 0.034, 0.009), Vector3(0, -0.078, 0.006)]],
		reload = { # the drum swings out, empties pour down, six at once go in, and it's spun before it's snapped shut
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(-0.05, 0.03, 0.02), Vector3(0.2, 0.15, 0.5)], [0.22, Vector3(-0.07, 0.1, 0.05), Vector3(1.1, 0.2, 0.3)], [0.32, Vector3(-0.06, 0.08, 0.05), Vector3(0.9, 0.2, 0.3)], [0.42, Vector3(-0.06, 0.02, 0.05), Vector3(-0.3, 0.35, 0.4)], [0.62, Vector3(-0.06, 0.02, 0.05), Vector3(-0.25, 0.35, 0.35)], [0.8, Vector3(-0.04, 0.03, 0.03), Vector3(0.15, 0.2, 0.45)], [0.87, Vector3(-0.01, 0.02, 0.0), Vector3(0.05, 0, -0.45)], [1, Vector3.ZERO, Vector3.ZERO]],
			drum = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3.ZERO, Vector3.ZERO], [0.16, Vector3(-0.085, -0.02, 0), Vector3(0, 0, 0.9)], [0.62, Vector3(-0.085, -0.02, 0), Vector3(0, 0, 0.9)], [0.82, Vector3(-0.085, -0.02, 0), Vector3(0, 0, 19.75)], [0.88, Vector3.ZERO, Vector3(0, 0, 25.13)]],
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3.ZERO, Vector3.ZERO], [0.16, Vector3(-0.085, -0.02, 0), Vector3.ZERO], [0.24, Vector3(-0.085, -0.02, 0.05), Vector3.ZERO], [0.25, Vector3(-0.1, -0.5, 0.3), Vector3.ZERO], [0.44, Vector3(-0.09, 0.02, 0.2), Vector3.ZERO], [0.54, Vector3(-0.085, -0.02, 0.09), Vector3.ZERO], [0.6, Vector3(-0.085, -0.02, 0), Vector3.ZERO], [0.82, Vector3(-0.085, -0.02, 0), Vector3.ZERO], [0.88, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3(-0.09, 0.05, -0.1), Vector3(0, 0, 0.4)], [0.24, Vector3(-0.1, 0.09, -0.19), Vector3(0, 0, 0.4)], [0.34, Vector3(-0.2, -0.4, 0.1), Vector3.ZERO], [0.44, Vector3(-0.1, 0.09, 0.14), Vector3(-0.3, 0, 0)], [0.58, Vector3(-0.09, 0.07, -0.02), Vector3(-0.3, 0, 0)], [0.66, Vector3(-0.13, 0.03, -0.1), Vector3(0, 0, 0.6)], [0.72, Vector3(-0.13, 0.17, -0.1), Vector3(0, 0, 0.2)], [0.86, Vector3(-0.09, 0.0, 0), Vector3.ZERO], [1, Vector3.ZERO, Vector3.ZERO]],
			hammer = [[0, Vector3.ZERO, Vector3.ZERO], [0.9, Vector3.ZERO, Vector3.ZERO], [0.95, Vector3.ZERO, Vector3(0.7, 0, 0)], [1, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.13, "", "clack", 1.35, -3], [0.23, "shells", "casing", 0.9, 3], [0.45, "", "shell_in", 1.2, -3], [0.59, "seat", "shell_in", 1.05], [0.66, "", "spin"], [0.88, "rack", "clack", 1.1, 1], [0.95, "", "click", 0.8]],
	},
	rifle = {
		pivots = {mag = Vector3(0, -0.05, -0.115)}, grip = Vector3(0, -0.115, 0.11), fore = Vector3(0, -0.05, -0.29),
		swap = {from = 0.1, out = 0.335, home = 0.53, by = Vector3(0, -0.13, 0.012)},
		parts = [
			["d", Vector3(0.062, 0.05, 0.3), Vector3(0, 0.018, -0.02)], ["s", Vector3(0.056, 0.046, 0.255), Vector3(0, -0.028, 0.0)], ["k", Vector3(0.034, 0.012, 0.42), Vector3(0, 0.048, -0.09)],
			["s", Vector3(0.04, 0.008, 0.012), Vector3(0, 0.057, 0.09)], ["s", Vector3(0.04, 0.008, 0.012), Vector3(0, 0.057, 0.05)], ["s", Vector3(0.04, 0.008, 0.012), Vector3(0, 0.057, 0.01)], ["s", Vector3(0.04, 0.008, 0.012), Vector3(0, 0.057, -0.03)], ["s", Vector3(0.04, 0.008, 0.012), Vector3(0, 0.057, -0.07)], ["s", Vector3(0.04, 0.008, 0.012), Vector3(0, 0.057, -0.11)], ["s", Vector3(0.04, 0.008, 0.012), Vector3(0, 0.057, -0.15)], ["s", Vector3(0.04, 0.008, 0.012), Vector3(0, 0.057, -0.19)], ["s", Vector3(0.04, 0.008, 0.012), Vector3(0, 0.057, -0.23)], ["s", Vector3(0.04, 0.008, 0.012), Vector3(0, 0.057, -0.27)],
			# a girder for a handguard
			["r", Vector3(0.058, 0.012, 0.24), Vector3(0, 0.03, -0.29)], ["r", Vector3(0.058, 0.012, 0.24), Vector3(0, -0.03, -0.29)], ["r", Vector3(0.05, 0.075, 0.01), Vector3(0, 0, -0.22), "", Vector3(0.7, 0, 0)], ["r", Vector3(0.05, 0.075, 0.01), Vector3(0, 0, -0.27), "", Vector3(-0.7, 0, 0)], ["r", Vector3(0.05, 0.075, 0.01), Vector3(0, 0, -0.32), "", Vector3(0.7, 0, 0)], ["r", Vector3(0.05, 0.075, 0.01), Vector3(0, 0, -0.37), "", Vector3(-0.7, 0, 0)], ["r", Vector3(0.06, 0.074, 0.014), Vector3(0, 0, -0.415)],
			["s", Vector3(0.022, 0.022, 0.42), Vector3(0, 0.006, -0.38)], ["d", Vector3(0.036, 0.036, 0.06), Vector3(0, 0.006, -0.6)], ["k", Vector3(0.038, 0.012, 0.01), Vector3(0, 0.006, -0.59)], ["k", Vector3(0.038, 0.012, 0.01), Vector3(0, 0.006, -0.61)],
			["d", Vector3(0.036, 0.09, 0.07), Vector3(0, -0.09, -0.08), "mag"], ["d", Vector3(0.0355, 0.1, 0.069), Vector3(0, -0.165, -0.095), "mag", Vector3(0.22, 0, 0)], ["b", Vector3(0.042, 0.014, 0.078), Vector3(0, -0.216, -0.108), "mag", Vector3(0.22, 0, 0)], ["b", Vector3(0.039, 0.05, 0.01), Vector3(0, -0.15, -0.092), "mag", Vector3(0.22, 0, 0)],
			["k", Vector3(0.044, 0.135, 0.062), Vector3(0, -0.115, 0.115), "", Vector3(-0.3, 0, 0)], ["c", Vector3(0.049, 0.04, 0.067), Vector3(0, -0.125, 0.118), "", Vector3(-0.3, 0, 0)],
			["d", Vector3(0.014, 0.008, 0.09), Vector3(0, -0.092, 0.04)], ["b", Vector3(0.009, 0.032, 0.009), Vector3(0, -0.065, 0.045)],
			["w", Vector3(0.046, 0.08, 0.16), Vector3(0, -0.012, 0.22)], ["w", Vector3(0.044, 0.05, 0.12), Vector3(0, -0.055, 0.25), "", Vector3(-0.3, 0, 0)], ["k", Vector3(0.05, 0.13, 0.02), Vector3(0, -0.03, 0.31)], ["b", Vector3(0.05, 0.084, 0.012), Vector3(0, -0.012, 0.155)],
			["s", Vector3(0.052, 0.016, 0.022), Vector3(-0.05, 0.026, -0.08), "bolt"], ["r", Vector3(0.028, 0.03, 0.05), Vector3(-0.085, 0.026, -0.076), "bolt"], ["s", Vector3(0.012, 0.022, 0.032), Vector3(-0.067, 0.026, -0.08), "bolt"], ["k", Vector3(0.0635, 0.02, 0.18), Vector3(0, 0.026, -0.03)], ["g", Vector3(0.0645, 0.007, 0.1), Vector3(0, 0.003, -0.02)]],
		reload = { # like an AK: the new magazine knocks the catch forward, the old one flies out, the new one hooks in at the front, rocks home and gets a slap
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.13, Vector3(-0.07, 0.07, 0.03), Vector3(0.38, 0.5, -0.62)], [0.27, Vector3(-0.07, 0.07, 0.05), Vector3(0.34, 0.55, -0.7)], [0.31, Vector3(-0.07, 0.085, -0.01), Vector3(0.46, 0.45, -0.6)], [0.42, Vector3(-0.07, 0.07, 0.03), Vector3(0.36, 0.52, -0.68)], [0.53, Vector3(-0.07, 0.09, 0.04), Vector3(0.46, 0.5, -0.62)], [0.59, Vector3(-0.07, 0.06, 0.03), Vector3(0.36, 0.5, -0.64)], [0.63, Vector3(-0.07, 0.11, 0.02), Vector3(0.46, 0.47, -0.58)], [0.74, Vector3(-0.03, 0.02, 0.04), Vector3(0.15, 0.28, -0.45)], [0.82, Vector3(-0.02, 0.01, 0.09), Vector3(0.12, 0.22, -0.5)], [0.86, Vector3(-0.02, 0.03, -0.01), Vector3(-0.02, 0.15, -0.35)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.3, Vector3.ZERO, Vector3.ZERO], [0.335, Vector3(0, -0.02, -0.03), Vector3(0.6, 0, 0)], [0.36, Vector3.ZERO, Vector3.ZERO]],
			fresh = [[0.1, Vector3(-0.12, -0.5, 0.25), Vector3(0.3, 0, 0.3)], [0.24, Vector3(-0.01, -0.1, 0.21), Vector3(-0.12, 0, 0.05)], [0.27, Vector3(-0.01, -0.095, 0.22), Vector3(-0.15, 0, 0.05)], [0.302, Vector3(0, -0.075, 0.08), Vector3(0.05, 0, 0)], [0.335, Vector3(0, -0.08, 0.03), Vector3(0.15, 0, 0)], [0.41, Vector3(0, -0.12, -0.035), Vector3(0.6, 0, 0)], [0.47, Vector3(0, -0.008, -0.006), Vector3(0.6, 0, 0)], [0.53, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(-0.12, -0.64, 0.45), Vector3.ZERO], [0.53, Vector3(0, -0.13, 0.187), Vector3.ZERO], [0.585, Vector3(-0.01, -0.27, 0.2), Vector3(0.3, 0, 0)], [0.62, Vector3(0, -0.145, 0.187), Vector3(0.1, 0, 0)], [0.65, Vector3(0, -0.16, 0.19), Vector3(0.1, 0, 0)], [0.71, Vector3(-0.105, 0.02, 0.2), Vector3(0, 0, 0.3)], [0.74, Vector3(-0.092, 0.054, 0.21), Vector3(0, 0, 0.3)], [0.82, Vector3(-0.092, 0.054, 0.325), Vector3(0, 0, 0.3)], [0.87, Vector3(-0.15, -0.02, 0.31), Vector3(0, 0, 0.2)], [1, Vector3.ZERO, Vector3.ZERO]],
			bolt = [[0, Vector3.ZERO, Vector3.ZERO], [0.74, Vector3.ZERO, Vector3.ZERO], [0.82, Vector3(0, 0, 0.115), Vector3.ZERO], [0.845, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.302, "strike", "clack", 1.0, 2], [0.334, "knock", "mag_out", 0.85, 1], [0.53, "seat", "mag_in", 0.85, 1], [0.62, "slap", "mag_in", 1.25], [0.8, "rack", "rack", 0.85, 1]],
	},
	nail_gun = {
		pivots = {drum = Vector3(0, -0.105, -0.15)}, grip = Vector3(0, -0.11, 0.1), fore = Vector3(0, -0.03, -0.32),
		parts = [
			["y", Vector3(0.088, 0.1, 0.26), Vector3(0, 0.012, -0.03)], ["k", Vector3(0.074, 0.02, 0.22), Vector3(0, 0.066, -0.03)], ["d", Vector3(0.076, 0.086, 0.05), Vector3(0, 0.01, -0.18)], ["y", Vector3(0.07, 0.076, 0.04), Vector3(0, 0.01, 0.115)],
			["k", Vector3(0.0895, 0.106, 0.016), Vector3(0, 0.012, 0.03), "", Vector3(0.6, 0, 0)], ["k", Vector3(0.0895, 0.106, 0.016), Vector3(0, 0.012, -0.02), "", Vector3(0.6, 0, 0)], ["k", Vector3(0.0895, 0.106, 0.016), Vector3(0, 0.012, -0.07), "", Vector3(0.6, 0, 0)],
			["s", Vector3(0.034, 0.056, 0.17), Vector3(0, 0.0, -0.28)], ["d", Vector3(0.044, 0.024, 0.13), Vector3(0, -0.02, -0.27)], ["s", Vector3(0.016, 0.016, 0.07), Vector3(0, 0.01, -0.39)], ["r", Vector3(0.026, 0.03, 0.02), Vector3(0, 0.005, -0.37)],
			["d", Vector3(0.076, 0.15, 0.09), Vector3(0, -0.105, -0.15), "drum"], ["d", Vector3(0.0755, 0.09, 0.15), Vector3(0, -0.105, -0.15), "drum"], ["d", Vector3(0.075, 0.122, 0.122), Vector3(0, -0.105, -0.15), "drum", Vector3(0.785, 0, 0)], ["y", Vector3(0.082, 0.04, 0.04), Vector3(0, -0.105, -0.15), "drum"], ["s", Vector3(0.079, 0.012, 0.13), Vector3(0, -0.105, -0.15), "drum"], ["s", Vector3(0.0788, 0.13, 0.012), Vector3(0, -0.105, -0.15), "drum"],
			["k", Vector3(0.046, 0.15, 0.066), Vector3(0, -0.11, 0.105), "", Vector3(-0.15, 0, 0)], ["y", Vector3(0.05, 0.03, 0.09), Vector3(0, -0.19, 0.12)], ["d", Vector3(0.014, 0.008, 0.09), Vector3(0, -0.092, 0.035)], ["r", Vector3(0.012, 0.036, 0.014), Vector3(0, -0.06, 0.05)],
			["r", Vector3(0.022, 0.022, 0.12), Vector3(0, -0.2, 0.21), "", Vector3(0.5, 0, 0)], ["b", Vector3(0.03, 0.03, 0.02), Vector3(0, -0.193, 0.17)], ["b", Vector3(0.012, 0.044, 0.044), Vector3(-0.049, 0.02, 0.06)], ["g", Vector3(0.012, 0.03, 0.03), Vector3(-0.0525, 0.02, 0.06)]],
		reload = { # twists the drum off and lets it roll, twists a full one on
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3(-0.06, 0.06, 0.04), Vector3(0.45, 0.3, -0.7)], [0.25, Vector3(-0.06, 0.08, 0.04), Vector3(0.5, 0.3, -0.5)], [0.46, Vector3(-0.06, 0.05, 0.04), Vector3(0.4, 0.3, -0.7)], [0.56, Vector3(-0.06, 0.1, 0.03), Vector3(0.55, 0.3, -0.65)], [0.7, Vector3(-0.05, 0.05, 0.04), Vector3(0.35, 0.3, -0.4)], [0.82, Vector3(0, 0.07, 0.02), Vector3(0.5, 0, 0.1)], [1, Vector3.ZERO, Vector3.ZERO]],
			drum = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3.ZERO, Vector3.ZERO], [0.21, Vector3(0, -0.02, 0), Vector3(-1.57, 0, 0)], [0.22, Vector3(-0.1, -0.6, 0.1), Vector3.ZERO], [0.42, Vector3(-0.04, -0.22, 0.03), Vector3(1.57, 0, 0)], [0.55, Vector3(0, -0.02, 0), Vector3(1.57, 0, 0)], [0.7, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(0, -0.12, 0.17), Vector3.ZERO], [0.21, Vector3(0, -0.14, 0.17), Vector3(0.6, 0, 0.6)], [0.31, Vector3(-0.2, -0.6, 0.3), Vector3.ZERO], [0.42, Vector3(-0.04, -0.36, 0.2), Vector3(0.3, 0, 0)], [0.55, Vector3(0, -0.15, 0.17), Vector3(0.6, 0, 0.5)], [0.7, Vector3(0, -0.13, 0.17), Vector3(-0.2, 0, -0.3)], [0.82, Vector3(-0.05, -0.1, 0.05), Vector3.ZERO], [1, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.12, "", "spin", 1.2, -2], [0.21, "drop", "mag_out", 0.8], [0.56, "seat", "mag_in", 0.8], [0.62, "", "spin", 1.1, -2], [0.7, "rack", "clack", 0.85]],
	},
	minigun = {
		pivots = {barrels = Vector3(0, -0.01, -0.3)}, grip = Vector3(0, -0.13, 0.17), fore = Vector3(-0.02, 0.085, -0.02),
		parts = [
			["d", Vector3(0.15, 0.13, 0.2), Vector3(0, -0.01, 0.07)], ["d", Vector3(0.12, 0.16, 0.18), Vector3(0, -0.01, 0.07)], ["s", Vector3(0.156, 0.05, 0.03), Vector3(0, -0.01, 0.1)], ["b", Vector3(0.158, 0.02, 0.05), Vector3(0, -0.055, 0.05)], ["t", Vector3(0.11, 0.11, 0.06), Vector3(0, -0.01, 0.19)], ["r", Vector3(0.06, 0.06, 0.03), Vector3(0, -0.01, 0.235)],
			["s", Vector3(0.026, 0.026, 0.62), Vector3(0.05, -0.01, -0.33), "barrels"], ["s", Vector3(0.026, 0.026, 0.62), Vector3(-0.05, -0.01, -0.33), "barrels"], ["s", Vector3(0.026, 0.026, 0.62), Vector3(0.025, 0.033, -0.33), "barrels"], ["s", Vector3(0.026, 0.026, 0.62), Vector3(-0.025, 0.033, -0.33), "barrels"], ["s", Vector3(0.026, 0.026, 0.62), Vector3(0.025, -0.053, -0.33), "barrels"], ["s", Vector3(0.026, 0.026, 0.62), Vector3(-0.025, -0.053, -0.33), "barrels"],
			["k", Vector3(0.14, 0.08, 0.024), Vector3(0, -0.01, -0.12), "barrels"], ["k", Vector3(0.08, 0.14, 0.023), Vector3(0, -0.01, -0.12), "barrels"], ["d", Vector3(0.14, 0.08, 0.024), Vector3(0, -0.01, -0.34), "barrels"], ["d", Vector3(0.08, 0.14, 0.023), Vector3(0, -0.01, -0.34), "barrels"], ["b", Vector3(0.145, 0.084, 0.03), Vector3(0, -0.01, -0.58), "barrels"], ["b", Vector3(0.084, 0.145, 0.029), Vector3(0, -0.01, -0.58), "barrels"], ["d", Vector3(0.03, 0.03, 0.6), Vector3(0, -0.01, -0.31), "barrels"],
			["s", Vector3(0.018, 0.06, 0.018), Vector3(-0.02, 0.09, 0.07)], ["s", Vector3(0.018, 0.06, 0.018), Vector3(-0.02, 0.09, -0.02)], ["w", Vector3(0.03, 0.03, 0.14), Vector3(-0.02, 0.125, 0.025)],
			["k", Vector3(0.046, 0.14, 0.064), Vector3(0, -0.14, 0.175), "", Vector3(-0.2, 0, 0)], ["r", Vector3(0.012, 0.036, 0.014), Vector3(0, -0.11, 0.12)],
			["t", Vector3(0.12, 0.15, 0.19), Vector3(0.17, -0.09, 0.07), "mag"], ["d", Vector3(0.126, 0.02, 0.196), Vector3(0.17, -0.02, 0.07), "mag"], ["o", Vector3(0.05, 0.05, 0.02), Vector3(0.17, -0.09, -0.032), "mag"], ["k", Vector3(0.044, 0.012, 0.012), Vector3(0.17, -0.083, -0.04), "mag"],
			["b", Vector3(0.03, 0.016, 0.06), Vector3(0.082, 0.012, 0.07), "belt"], ["b", Vector3(0.026, 0.016, 0.056), Vector3(0.108, 0.018, 0.07), "belt", Vector3(0, 0, -0.2)], ["b", Vector3(0.026, 0.016, 0.056), Vector3(0.134, 0.01, 0.07), "belt", Vector3(0, 0, -0.5)],
			["g", Vector3(0.158, 0.012, 0.012), Vector3(0, 0.02, 0.0)], ["g", Vector3(0.158, 0.012, 0.012), Vector3(0, 0.02, 0.14)]],
		reload = { # heaves the box off, hangs a new one, feeds the belt and spins it up
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(-0.04, -0.03, 0.05), Vector3(0.15, 0.2, 0.35)], [0.2, Vector3(-0.08, 0.02, 0.06), Vector3(0.1, 0.25, 0.55)], [0.4, Vector3(-0.08, -0.02, 0.06), Vector3(0.12, 0.25, 0.4)], [0.47, Vector3(-0.08, -0.07, 0.06), Vector3(0.05, 0.25, 0.3)], [0.65, Vector3(-0.08, -0.03, 0.06), Vector3(0.15, 0.3, 0.35)], [0.82, Vector3(-0.02, 0.03, 0.02), Vector3(0.3, 0.05, -0.1)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3.ZERO, Vector3.ZERO], [0.19, Vector3(0.08, 0.02, 0), Vector3(0, 0, -0.4)], [0.2, Vector3(0.1, -0.7, 0), Vector3.ZERO], [0.34, Vector3(0.06, -0.25, 0), Vector3(0, 0, 0.3)], [0.46, Vector3.ZERO, Vector3.ZERO]],
			belt = [[0, Vector3(0, -5, 0), Vector3.ZERO], [0.52, Vector3(0, -5, 0), Vector3.ZERO], [0.521, Vector3(0.05, -0.04, 0), Vector3(0, 0, -0.5)], [0.65, Vector3.ZERO, Vector3.ZERO]],
			barrels = [[0, Vector3.ZERO, Vector3.ZERO], [0.7, Vector3.ZERO, Vector3.ZERO], [1, Vector3.ZERO, Vector3(0, 0, 25.13)]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3(0.12, -0.05, 0.08), Vector3(0, 0, -0.6)], [0.2, Vector3(0.3, -0.2, 0.08), Vector3(0, 0, -1.0)], [0.28, Vector3(0.2, -0.7, 0.1), Vector3.ZERO], [0.46, Vector3(0.17, -0.25, 0.08), Vector3(0, 0, -0.5)], [0.54, Vector3(0.15, -0.03, 0.08), Vector3(0, 0, -0.9)], [0.65, Vector3(0.09, -0.04, 0.08), Vector3(0, 0, -0.9)], [0.74, Vector3(0.05, 0.0, 0.1), Vector3.ZERO], [0.85, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.12, "", "clack", 0.7], [0.19, "drop", "mag_out", 0.6, 2], [0.46, "seat", "mag_in", 0.55, 3], [0.6, "", "shell_in", 0.8], [0.66, "rack", "clack", 0.7, 1], [0.74, "", "spin", 0.7, 2], [0.86, "", "spin", 1.1, 2]],
	},
	crossbow = { # coffin wood, girder steel limbs, and a stirrup to put your foot in
		pivots = {limb0 = Vector3(-0.03, 0.0, -0.44), limb1 = Vector3(0.03, 0.0, -0.44)}, grip = Vector3(0, -0.12, 0.1), fore = Vector3(0, -0.075, -0.24),
		string = {tips = [Vector3(-0.3, 0.012, -0.335), Vector3(0.3, 0.012, -0.335)], rest = Vector3(0, 0.03, -0.32), back = Vector3(0, 0.03, -0.07), bend = Vector3(0, 0.3, 0), limbs = [-1, 1]},
		parts = [
			["w", Vector3(0.056, 0.05, 0.5), Vector3(0, -0.008, -0.2)], ["w", Vector3(0.05, 0.05, 0.22), Vector3(0, -0.02, 0.15)], ["w", Vector3(0.046, 0.13, 0.12), Vector3(0, -0.05, 0.28)], ["k", Vector3(0.052, 0.15, 0.02), Vector3(0, -0.052, 0.348)], ["b", Vector3(0.05, 0.02, 0.1), Vector3(0, -0.125, 0.28)],
			["s", Vector3(0.012, 0.01, 0.39), Vector3(-0.014, 0.021, -0.25)], ["s", Vector3(0.012, 0.01, 0.39), Vector3(0.014, 0.021, -0.25)], ["d", Vector3(0.062, 0.06, 0.07), Vector3(0, 0.0, -0.045)], ["b", Vector3(0.026, 0.024, 0.024), Vector3(0, 0.034, -0.052)],
			["b", Vector3(0.06, 0.054, 0.016), Vector3(0, -0.008, -0.16)], ["b", Vector3(0.06, 0.054, 0.016), Vector3(0, -0.008, -0.33)], ["d", Vector3(0.1, 0.056, 0.05), Vector3(0, -0.004, -0.455)],
			["d", Vector3(0.012, 0.012, 0.1), Vector3(-0.05, -0.006, -0.52)], ["d", Vector3(0.012, 0.012, 0.1), Vector3(0.05, -0.006, -0.52)], ["d", Vector3(0.112, 0.012, 0.012), Vector3(0, -0.006, -0.57)],
			["s", Vector3(0.15, 0.034, 0.024), Vector3(-0.1, 0.004, -0.435), "limb0", Vector3(0, 0.22, 0)], ["s", Vector3(0.15, 0.026, 0.018), Vector3(-0.236, 0.008, -0.385), "limb0", Vector3(0, 0.5, 0)], ["r", Vector3(0.05, 0.038, 0.026), Vector3(-0.155, 0.006, -0.42), "limb0", Vector3(0, 0.3, 0)],
			["s", Vector3(0.15, 0.034, 0.024), Vector3(0.1, 0.004, -0.435), "limb1", Vector3(0, -0.22, 0)], ["s", Vector3(0.15, 0.026, 0.018), Vector3(0.236, 0.008, -0.385), "limb1", Vector3(0, -0.5, 0)], ["r", Vector3(0.05, 0.038, 0.026), Vector3(0.155, 0.006, -0.42), "limb1", Vector3(0, -0.3, 0)],
			["w", Vector3(0.016, 0.016, 0.4), Vector3(0, 0.036, -0.28), "mag"], ["s", Vector3(0.03, 0.03, 0.05), Vector3(0, 0.036, -0.49), "mag"], ["g", Vector3(0.05, 0.004, 0.07), Vector3(0, 0.036, -0.12), "mag"], ["g", Vector3(0.004, 0.03, 0.07), Vector3(0, 0.05, -0.12), "mag"],
			["k", Vector3(0.042, 0.13, 0.06), Vector3(0, -0.115, 0.1), "", Vector3(-0.3, 0, 0)], ["o", Vector3(0.048, 0.04, 0.064), Vector3(0, -0.125, 0.104), "", Vector3(-0.3, 0, 0)], ["d", Vector3(0.012, 0.008, 0.1), Vector3(0, -0.085, 0.03)], ["g", Vector3(0.0585, 0.008, 0.14), Vector3(0, 0.004, -0.245)]],
		reload = { # nose down, the string hauled back in two pulls until it locks, then a fresh bolt laid in the groove
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.13, Vector3(-0.09, 0.0, 0.05), Vector3(-0.62, 0.25, 0.12)], [0.28, Vector3(-0.09, -0.01, 0.02), Vector3(-0.74, 0.25, 0.14)], [0.34, Vector3(-0.09, -0.01, 0.03), Vector3(-0.68, 0.25, 0.12)], [0.46, Vector3(-0.09, -0.04, 0.04), Vector3(-0.82, 0.24, 0.16)], [0.5, Vector3(-0.09, 0.02, 0.05), Vector3(-0.55, 0.25, 0.1)], [0.66, Vector3(-0.07, 0.03, 0.06), Vector3(0.12, 0.32, 0.4)], [0.82, Vector3(-0.07, 0.02, 0.06), Vector3(0.14, 0.32, 0.4)], [0.86, Vector3(-0.05, 0.01, 0.07), Vector3(0.05, 0.2, 0.3)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3(-0.1, -0.6, 0.3), Vector3.ZERO], [0.56, Vector3(-0.1, -0.6, 0.3), Vector3.ZERO], [0.68, Vector3(-0.05, 0.09, -0.03), Vector3(0.25, 0.2, 0)], [0.76, Vector3(0, 0.022, -0.05), Vector3(0.06, 0, 0)], [0.84, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.13, Vector3(0.0, 0.135, -0.075), Vector3(0.4, 0, 0)], [0.29, Vector3(0, 0.135, 0.06), Vector3(0.4, 0, 0)], [0.34, Vector3(0, 0.135, 0.055), Vector3(0.4, 0, 0)], [0.47, Vector3(0, 0.135, 0.175), Vector3(0.4, 0, 0)], [0.56, Vector3(-0.12, -0.45, 0.3), Vector3.ZERO], [0.68, Vector3(-0.05, 0.19, 0.07), Vector3(0.2, 0.2, 0)], [0.76, Vector3(0, 0.122, 0.05), Vector3(0.1, 0, 0)], [0.84, Vector3(0, 0.1, 0.1), Vector3(0.1, 0, 0)], [0.91, Vector3(-0.1, 0.05, 0.05), Vector3(0, 0, 0.3)], [1, Vector3.ZERO, Vector3.ZERO]],
			pull = [[0, Vector3.ZERO, Vector3.ZERO], [0.13, Vector3.ZERO, Vector3.ZERO], [0.29, Vector3(0.54, 0, 0), Vector3.ZERO], [0.34, Vector3(0.52, 0, 0), Vector3.ZERO], [0.47, Vector3(1.0, 0, 0), Vector3.ZERO]]},
		events = [[0.17, "", "strain", 2.0, -2], [0.29, "", "click", 0.7, 2], [0.47, "rack", "lock", 0.7, 4], [0.68, "", "shell_in", 0.7, -2], [0.84, "seat", "mag_in", 1.3]],
	},
	bow = { # bone, bound with leather. The left hand holds it, the right one draws
		hands = ["hook", "fist", "fist", "let_go"], ways = {left = Vector3(-0.6, -0.25, 1)}, pivots = {limb0 = Vector3(0, 0.09, -0.4), limb1 = Vector3(0, -0.09, -0.4)}, grip = Vector3(-0.012, 0.009, -0.24), fore = Vector3(0, -0.012, -0.4),
		string = {tips = [Vector3(0, 0.55, -0.245), Vector3(0, -0.55, -0.245)], rest = Vector3(0, 0.0, -0.245), back = Vector3(0, 0.0, 0.33), bend = Vector3(0.52, 0, 0), limbs = [1, -1]},
		parts = [
			["k", Vector3(0.036, 0.13, 0.044), Vector3(0, 0, -0.4)], ["w", Vector3(0.034, 0.05, 0.05), Vector3(0, 0.085, -0.402)], ["w", Vector3(0.034, 0.05, 0.05), Vector3(0, -0.085, -0.402)], ["b", Vector3(0.042, 0.012, 0.05), Vector3(0, 0.062, -0.4)], ["b", Vector3(0.042, 0.012, 0.05), Vector3(0, -0.062, -0.4)],
			["o", Vector3(0.034, 0.2, 0.034), Vector3(0, 0.2, -0.415), "limb0", Vector3(-0.06, 0, 0)], ["o", Vector3(0.03, 0.18, 0.028), Vector3(0, 0.37, -0.38), "limb0", Vector3(0.42, 0, 0)], ["o", Vector3(0.024, 0.14, 0.022), Vector3(0, 0.497, -0.292), "limb0", Vector3(0.8, 0, 0)], ["r", Vector3(0.036, 0.03, 0.036), Vector3(0, 0.29, -0.411), "limb0", Vector3(0.2, 0, 0)], ["g", Vector3(0.0365, 0.05, 0.008), Vector3(0, 0.16, -0.4), "limb0"],
			["o", Vector3(0.034, 0.2, 0.034), Vector3(0, -0.2, -0.415), "limb1", Vector3(0.06, 0, 0)], ["o", Vector3(0.03, 0.18, 0.028), Vector3(0, -0.37, -0.38), "limb1", Vector3(-0.42, 0, 0)], ["o", Vector3(0.024, 0.14, 0.022), Vector3(0, -0.497, -0.292), "limb1", Vector3(-0.8, 0, 0)], ["r", Vector3(0.036, 0.03, 0.036), Vector3(0, -0.29, -0.411), "limb1", Vector3(-0.2, 0, 0)], ["g", Vector3(0.0365, 0.05, 0.008), Vector3(0, -0.16, -0.4), "limb1"],
			["o", Vector3(0.015, 0.015, 0.86), Vector3(-0.026, 0.022, -0.67), "mag"], ["s", Vector3(0.036, 0.024, 0.07), Vector3(-0.026, 0.022, -1.12), "mag"], ["g", Vector3(0.003, 0.05, 0.08), Vector3(-0.026, 0.046, -0.31), "mag"], ["g", Vector3(0.05, 0.003, 0.08), Vector3(-0.046, 0.022, -0.31), "mag"]],
		reload = { # over the shoulder for another arrow, and onto the string
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.3, Vector3(0.02, -0.03, 0.02), Vector3(-0.1, 0.12, 0.12)], [0.75, Vector3(0.0, 0.01, 0.02), Vector3(0.05, 0.06, 0.06)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3(0.5, 0.3, 1.2), Vector3.ZERO], [0.34, Vector3(0.5, 0.3, 1.2), Vector3(-0.9, 0.5, 0)], [0.66, Vector3(0.06, 0.02, 0.24), Vector3(0.12, 0.16, 0)], [0.85, Vector3.ZERO, Vector3.ZERO]],
			right = [[0, Vector3.ZERO, Vector3.ZERO], [0.09, Vector3(0.26, 0.12, -0.04), Vector3(0.2, -0.5, -0.3)], [0.32, Vector3(0.42, 0.3, 0.75), Vector3(-0.9, -0.3, 0)], [0.66, Vector3(0.06, 0.02, 0.24), Vector3(0.12, 0.16, 0)], [0.85, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.32, "", "shuffle", 1.6, 2], [0.84, "", "click", 1.3, 1]],
	},
	tesla = {
		pivots = {orb = Vector3(0, 0, -0.5)}, grip = Vector3(0, -0.12, 0.13), fore = Vector3(0, -0.045, -0.12),
		parts = [
			["w", Vector3(0.08, 0.09, 0.28), Vector3(0, -0.01, 0.05)], ["b", Vector3(0.086, 0.096, 0.016), Vector3(0, -0.01, -0.07)], ["b", Vector3(0.086, 0.096, 0.016), Vector3(0, -0.01, 0.17)], ["k", Vector3(0.05, 0.016, 0.24), Vector3(0, 0.042, 0.05)], ["b", Vector3(0.084, 0.04, 0.05), Vector3(0, -0.01, 0.09)],
			["d", Vector3(0.034, 0.034, 0.44), Vector3(0, 0, -0.28)], ["u", Vector3(0.1, 0.05, 0.022), Vector3(0, 0, -0.16)], ["u", Vector3(0.05, 0.1, 0.021), Vector3(0, 0, -0.16)], ["u", Vector3(0.09, 0.046, 0.022), Vector3(0, 0, -0.22)], ["u", Vector3(0.046, 0.09, 0.021), Vector3(0, 0, -0.22)], ["u", Vector3(0.08, 0.042, 0.022), Vector3(0, 0, -0.28)], ["u", Vector3(0.042, 0.08, 0.021), Vector3(0, 0, -0.28)], ["u", Vector3(0.07, 0.038, 0.022), Vector3(0, 0, -0.34)], ["u", Vector3(0.038, 0.07, 0.021), Vector3(0, 0, -0.34)],
			["g", Vector3(0.06, 0.06, 0.012), Vector3(0, 0, -0.19)], ["g", Vector3(0.054, 0.054, 0.012), Vector3(0, 0, -0.25)], ["g", Vector3(0.048, 0.048, 0.012), Vector3(0, 0, -0.31)], ["g", Vector3(0.05, 0.05, 0.05), Vector3(0, 0, -0.5), "orb", Vector3(0.6, 0.78, 0)], ["b", Vector3(0.012, 0.06, 0.05), Vector3(0.034, 0, -0.47)], ["b", Vector3(0.012, 0.06, 0.05), Vector3(-0.034, 0, -0.47)], ["b", Vector3(0.08, 0.07, 0.014), Vector3(0, 0, -0.44)],
			["g", Vector3(0.036, 0.036, 0.12), Vector3(-0.066, 0.012, 0.03), "mag"], ["b", Vector3(0.046, 0.046, 0.018), Vector3(-0.066, 0.012, -0.036), "mag"], ["b", Vector3(0.046, 0.046, 0.018), Vector3(-0.066, 0.012, 0.096), "mag"], ["d", Vector3(0.02, 0.02, 0.16), Vector3(-0.066, 0.043, 0.03)],
			["k", Vector3(0.046, 0.14, 0.064), Vector3(0, -0.125, 0.135), "", Vector3(-0.25, 0, 0)], ["o", Vector3(0.05, 0.05, 0.068), Vector3(0, -0.13, 0.137), "", Vector3(-0.25, 0, 0)], ["d", Vector3(0.014, 0.008, 0.08), Vector3(0, -0.095, 0.07)], ["b", Vector3(0.009, 0.034, 0.009), Vector3(0, -0.07, 0.075)]],
		reload = { # the dead cell is flung away, a live one shoved in, and it wakes with a shudder
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3(-0.02, 0.03, 0.04), Vector3(0.25, 0.1, -0.75)], [0.26, Vector3(-0.02, 0.05, 0.04), Vector3(0.3, 0.05, -0.65)], [0.5, Vector3(-0.02, 0.03, 0.04), Vector3(0.25, 0.1, -0.75)], [0.6, Vector3(0.01, 0.03, 0.03), Vector3(0.2, 0.0, -0.55)], [0.7, Vector3(-0.02, 0.03, 0.05), Vector3(0.35, 0.05, -0.2)], [0.74, Vector3(0.01, 0.02, 0.05), Vector3(0.3, -0.08, 0.05)], [0.78, Vector3(-0.015, 0.03, 0.05), Vector3(0.33, 0.06, -0.1)], [0.82, Vector3(0.01, 0.02, 0.04), Vector3(0.25, -0.05, 0.05)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3.ZERO, Vector3.ZERO], [0.21, Vector3(-0.09, 0.0, 0), Vector3.ZERO], [0.22, Vector3(-0.2, -0.6, 0.1), Vector3.ZERO], [0.44, Vector3(-0.14, -0.05, 0.06), Vector3(0, 0.5, 0)], [0.56, Vector3.ZERO, Vector3.ZERO]],
			orb = [[0, Vector3.ZERO, Vector3.ZERO], [0.6, Vector3.ZERO, Vector3.ZERO], [1, Vector3.ZERO, Vector3(0, 12.57, 0)]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3(-0.07, 0.02, 0.15), Vector3(0, 0, 0.35)], [0.22, Vector3(-0.17, 0.02, 0.15), Vector3(0, 0, 0.5)], [0.33, Vector3(-0.3, -0.5, 0.3), Vector3.ZERO], [0.44, Vector3(-0.21, -0.03, 0.21), Vector3(0, 0, 0.4)], [0.57, Vector3(-0.07, 0.02, 0.15), Vector3(0, 0, 0.35)], [0.66, Vector3(-0.08, 0.0, 0.12), Vector3(0, 0, 0.3)], [0.85, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.14, "", "clack", 1.3, -3], [0.21, "drop", "mag_out", 1.2], [0.56, "seat", "mag_in", 1.2], [0.7, "rack", "gun_tesla", 1.6, -9]],
	},
	gravity = {
		pivots = {core = Vector3(0, 0, -0.22), prong0 = Vector3(-0.06, 0.035, -0.08), prong1 = Vector3(0.06, 0.035, -0.08), prong2 = Vector3(0, -0.065, -0.08)}, grip = Vector3(0, -0.13, 0.13), fore = Vector3(0, -0.075, -0.02),
		parts = [
			["t", Vector3(0.12, 0.12, 0.24), Vector3(0, 0, 0.05)], ["d", Vector3(0.126, 0.06, 0.05), Vector3(0, 0, 0.12)], ["d", Vector3(0.06, 0.126, 0.05), Vector3(0, 0, 0.12)], ["s", Vector3(0.13, 0.08, 0.024), Vector3(0, 0, -0.07)], ["s", Vector3(0.08, 0.13, 0.023), Vector3(0, 0, -0.07)], ["g", Vector3(0.123, 0.01, 0.13), Vector3(0, 0.03, 0.02)], ["g", Vector3(0.123, 0.01, 0.13), Vector3(0, -0.03, 0.02)], ["o", Vector3(0.05, 0.02, 0.05), Vector3(0, 0.066, 0.02)],
			["d", Vector3(0.028, 0.03, 0.17), Vector3(-0.09, 0.05, -0.17), "prong0", Vector3(-0.1, 0.25, 0)], ["o", Vector3(0.022, 0.024, 0.13), Vector3(-0.09, 0.05, -0.31), "prong0", Vector3(0.1, -0.3, 0)], ["o", Vector3(0.014, 0.016, 0.07), Vector3(-0.062, 0.04, -0.4), "prong0", Vector3(0.2, -0.5, 0)],
			["d", Vector3(0.028, 0.03, 0.17), Vector3(0.09, 0.05, -0.17), "prong1", Vector3(-0.1, -0.25, 0)], ["o", Vector3(0.022, 0.024, 0.13), Vector3(0.09, 0.05, -0.31), "prong1", Vector3(0.1, 0.3, 0)], ["o", Vector3(0.014, 0.016, 0.07), Vector3(0.062, 0.04, -0.4), "prong1", Vector3(0.2, 0.5, 0)],
			["d", Vector3(0.03, 0.028, 0.17), Vector3(0, -0.1, -0.17), "prong2", Vector3(0.25, 0, 0)], ["o", Vector3(0.024, 0.022, 0.13), Vector3(0, -0.1, -0.31), "prong2", Vector3(-0.3, 0, 0)], ["o", Vector3(0.016, 0.014, 0.07), Vector3(0, -0.07, -0.4), "prong2", Vector3(-0.5, 0, 0)],
			["g", Vector3(0.07, 0.07, 0.07), Vector3(0, 0, -0.22), "core", Vector3(0.6, 0.78, 0)], ["k", Vector3(0.045, 0.1, 0.02), Vector3(0, 0, -0.22), "core", Vector3(0, 0, 0.4)],
			["k", Vector3(0.046, 0.14, 0.064), Vector3(0, -0.135, 0.135), "", Vector3(-0.25, 0, 0)], ["c", Vector3(0.05, 0.06, 0.068), Vector3(0, -0.135, 0.137), "", Vector3(-0.25, 0, 0)], ["d", Vector3(0.014, 0.008, 0.08), Vector3(0, -0.105, 0.07)], ["b", Vector3(0.009, 0.034, 0.009), Vector3(0, -0.08, 0.075)]],
		reload = { # the claws open, the hand feeds it something, and they close on it
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.15, Vector3(-0.07, 0.03, 0.0), Vector3(0.35, 0.4, 0.1)], [0.45, Vector3(-0.07, 0.02, 0.01), Vector3(0.3, 0.45, 0.15)], [0.58, Vector3(-0.06, 0.03, 0.05), Vector3(0.4, 0.4, 0.05)], [0.66, Vector3(-0.05, 0.0, -0.02), Vector3(0.1, 0.3, 0.2)], [0.72, Vector3(-0.04, 0.03, 0.02), Vector3(0.25, 0.2, -0.05)], [1, Vector3.ZERO, Vector3.ZERO]],
			prong0 = [[0, Vector3.ZERO, Vector3.ZERO], [0.18, Vector3.ZERO, Vector3(0.3, 0.6, 0)], [0.56, Vector3.ZERO, Vector3(0.35, 0.65, 0)], [0.64, Vector3.ZERO, Vector3(-0.08, -0.12, 0)], [0.72, Vector3.ZERO, Vector3.ZERO]],
			prong1 = [[0, Vector3.ZERO, Vector3.ZERO], [0.18, Vector3.ZERO, Vector3(0.3, -0.6, 0)], [0.56, Vector3.ZERO, Vector3(0.35, -0.65, 0)], [0.64, Vector3.ZERO, Vector3(-0.08, 0.12, 0)], [0.72, Vector3.ZERO, Vector3.ZERO]],
			prong2 = [[0, Vector3.ZERO, Vector3.ZERO], [0.18, Vector3.ZERO, Vector3(-0.6, 0, 0)], [0.56, Vector3.ZERO, Vector3(-0.65, 0, 0)], [0.64, Vector3.ZERO, Vector3(0.12, 0, 0)], [0.72, Vector3.ZERO, Vector3.ZERO]],
			core = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(0, 0, 0.12), Vector3(2, 1, 0)], [0.28, Vector3(-0.2, -0.5, -0.1), Vector3.ZERO], [0.45, Vector3(-0.08, -0.04, -0.2), Vector3(1, 2, 0)], [0.56, Vector3.ZERO, Vector3(3, 4, 0)], [1, Vector3.ZERO, Vector3(6.28, 12.57, 0)]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.2, Vector3(-0.2, -0.45, 0), Vector3.ZERO], [0.3, Vector3(-0.2, -0.4, -0.2), Vector3.ZERO], [0.45, Vector3(-0.08, -0.02, -0.4), Vector3(0, 0.3, 0)], [0.56, Vector3(-0.02, 0.01, -0.22), Vector3(0, 0.3, 0)], [0.62, Vector3(-0.14, -0.08, -0.3), Vector3.ZERO], [0.85, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.1, "", "clack", 0.7, -2], [0.45, "", "orb", 0.6, -4], [0.57, "seat", "mag_in", 0.7], [0.65, "rack", "clack", 0.65, 1]],
	},
	scythe = {
		hands = ["shaft", "shaft", "shaft"], grip = Vector3(0, 0, 0.32), fore = Vector3(0, 0, -0.12),
		parts = [
			["w", Vector3(0.036, 0.036, 0.5), Vector3(0, 0, 0.2)], ["w", Vector3(0.033, 0.033, 0.5), Vector3(0.004, 0.003, -0.28)], ["w", Vector3(0.037, 0.035, 0.52), Vector3(0, 0, -0.77)], ["w", Vector3(0.12, 0.03, 0.03), Vector3(0.06, 0, 0.1)], ["w", Vector3(0.03, 0.036, 0.036), Vector3(0.12, 0.008, 0.1)],
			["c", Vector3(0.043, 0.043, 0.12), Vector3(0, 0, 0.3)], ["c", Vector3(0.041, 0.041, 0.03), Vector3(0.003, 0.002, -0.06)], ["c", Vector3(0.041, 0.041, 0.09), Vector3(0.003, 0.002, -0.14)], ["b", Vector3(0.044, 0.044, 0.02), Vector3(0, 0, 0.455)], ["b", Vector3(0.043, 0.042, 0.016), Vector3(0, 0, -0.5)], ["b", Vector3(0.043, 0.042, 0.016), Vector3(0, 0, -0.9)],
			["d", Vector3(0.064, 0.054, 0.12), Vector3(0, 0, -1.02)], ["o", Vector3(0.075, 0.07, 0.07), Vector3(0.012, 0.012, -1.002)], ["o", Vector3(0.05, 0.03, 0.05), Vector3(0.012, -0.025, -0.965)], ["k", Vector3(0.018, 0.018, 0.012), Vector3(-0.006, 0.02, -0.962)], ["k", Vector3(0.018, 0.018, 0.012), Vector3(0.03, 0.02, -0.962)],
			["d", Vector3(0.2, 0.022, 0.13), Vector3(-0.12, 0, -1.03)], ["d", Vector3(0.18, 0.019, 0.105), Vector3(-0.3, 0, -1.0)], ["d", Vector3(0.16, 0.016, 0.08), Vector3(-0.46, 0, -0.95)], ["d", Vector3(0.13, 0.014, 0.05), Vector3(-0.59, 0, -0.885)],
			["s", Vector3(0.19, 0.012, 0.03), Vector3(-0.123, 0, -0.955)], ["s", Vector3(0.17, 0.011, 0.028), Vector3(-0.301, 0, -0.936)], ["s", Vector3(0.15, 0.01, 0.026), Vector3(-0.461, 0, -0.9)], ["s", Vector3(0.13, 0.009, 0.022), Vector3(-0.596, 0, -0.852)],
			["g", Vector3(0.188, 0.0145, 0.012), Vector3(-0.121, 0, -0.937)], ["g", Vector3(0.164, 0.0135, 0.012), Vector3(-0.3, 0, -0.919)], ["g", Vector3(0.144, 0.0125, 0.012), Vector3(-0.46, 0, -0.884)], ["g", Vector3(0.123, 0.0115, 0.01), Vector3(-0.595, 0, -0.839)],
			["g", Vector3(0.012, 0.026, 0.05), Vector3(-0.09, 0, -1.04)], ["g", Vector3(0.012, 0.026, 0.05), Vector3(-0.14, 0, -1.04)], ["g", Vector3(0.012, 0.023, 0.04), Vector3(-0.26, 0, -1.01)], ["g", Vector3(0.012, 0.023, 0.04), Vector3(-0.32, 0, -1.01)]],
	},
	freeze = {
		pivots = {mag = Vector3(0, -0.085, -0.12)}, grip = Vector3(0, -0.12, 0.12), fore = Vector3(0, -0.06, -0.3),
		parts = [
			["d", Vector3(0.08, 0.09, 0.26), Vector3(0, 0, 0.03)], ["s", Vector3(0.086, 0.03, 0.2), Vector3(0, 0.02, 0.03)], ["k", Vector3(0.05, 0.016, 0.24), Vector3(0, 0.05, 0.03)], ["d", Vector3(0.05, 0.05, 0.22), Vector3(0, 0.005, -0.2)],
			["s", Vector3(0.066, 0.036, 0.016), Vector3(0, 0.005, -0.16)], ["s", Vector3(0.066, 0.036, 0.016), Vector3(0, 0.005, -0.2)], ["s", Vector3(0.066, 0.036, 0.016), Vector3(0, 0.005, -0.24)], ["k", Vector3(0.076, 0.06, 0.05), Vector3(0, 0.005, -0.33)], ["d", Vector3(0.092, 0.076, 0.04), Vector3(0, 0.005, -0.37)], ["g", Vector3(0.07, 0.054, 0.03), Vector3(0, 0.005, -0.382)],
			["e", Vector3(0.05, 0.02, 0.03), Vector3(0.014, 0.046, -0.36)], ["e", Vector3(0.03, 0.03, 0.03), Vector3(-0.036, 0.034, -0.342)], ["e", Vector3(0.012, 0.05, 0.012), Vector3(0.03, -0.05, -0.37)], ["e", Vector3(0.012, 0.034, 0.012), Vector3(-0.01, -0.043, -0.375)], ["e", Vector3(0.012, 0.044, 0.012), Vector3(-0.034, -0.046, -0.365)],
			["s", Vector3(0.08, 0.05, 0.2), Vector3(0, -0.085, -0.12), "mag"], ["s", Vector3(0.05, 0.08, 0.199), Vector3(0, -0.085, -0.12), "mag"], ["g", Vector3(0.083, 0.02, 0.13), Vector3(0, -0.085, -0.12), "mag"], ["b", Vector3(0.06, 0.06, 0.024), Vector3(0, -0.085, -0.228), "mag"], ["r", Vector3(0.05, 0.016, 0.016), Vector3(0, -0.085, -0.247), "mag"], ["e", Vector3(0.056, 0.014, 0.1), Vector3(0, -0.123, -0.12), "mag"],
			["u", Vector3(0.014, 0.05, 0.014), Vector3(0.036, -0.05, -0.0)], ["u", Vector3(0.014, 0.014, 0.12), Vector3(0.046, -0.03, -0.05)],
			["k", Vector3(0.046, 0.14, 0.064), Vector3(0, -0.12, 0.125), "", Vector3(-0.2, 0, 0)], ["c", Vector3(0.05, 0.05, 0.068), Vector3(0, -0.13, 0.127), "", Vector3(-0.2, 0, 0)], ["d", Vector3(0.014, 0.008, 0.08), Vector3(0, -0.092, 0.06)], ["b", Vector3(0.009, 0.034, 0.009), Vector3(0, -0.065, 0.065)]],
		reload = { # unscrews the bottle, steam and all, screws in the next
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3(-0.05, 0.05, 0.05), Vector3(0.3, 0.3, -0.6)], [0.3, Vector3(-0.05, 0.05, 0.05), Vector3(0.4, 0.3, -0.7)], [0.5, Vector3(-0.05, 0.03, 0.05), Vector3(0.3, 0.3, -0.6)], [0.75, Vector3(-0.05, 0.05, 0.04), Vector3(0.35, 0.3, -0.5)], [0.85, Vector3(0.0, 0.05, 0.02), Vector3(0.35, 0.0, 0.15)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3.ZERO, Vector3.ZERO], [0.26, Vector3(0, 0, -0.07), Vector3(0, 0, 4.7)], [0.27, Vector3(-0.1, -0.6, -0.1), Vector3.ZERO], [0.44, Vector3(-0.03, -0.12, -0.14), Vector3(0, 0, -4.7)], [0.54, Vector3(0, 0, -0.07), Vector3(0, 0, -4.7)], [0.74, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(0, -0.08, 0.13), Vector3.ZERO], [0.17, Vector3(0, -0.08, 0.1), Vector3(0, 0, 0.9)], [0.21, Vector3(0, -0.08, 0.08), Vector3(0, 0, -0.5)], [0.27, Vector3(0, -0.09, 0.06), Vector3(0, 0, 0.8)], [0.36, Vector3(-0.2, -0.5, 0.2), Vector3.ZERO], [0.44, Vector3(-0.03, -0.24, 0.02), Vector3.ZERO], [0.54, Vector3(0, -0.09, 0.06), Vector3(0, 0, -0.6)], [0.62, Vector3(0, -0.08, 0.09), Vector3(0, 0, 0.8)], [0.65, Vector3(0, -0.08, 0.1), Vector3(0, 0, -0.5)], [0.74, Vector3(0, -0.08, 0.13), Vector3(0, 0, 0.8)], [0.88, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.11, "", "spin", 0.9, -2], [0.2, "", "spin", 1.0, -2], [0.265, "drop", "freeze", 1.5, -9], [0.55, "seat", "mag_in", 0.9], [0.6, "", "spin", 1.0, -2], [0.75, "rack", "clack", 0.95]],
	},
}

static var mats := {}
static var grain: ImageTexture

# Every material has the same worn, blocky grain as the zombies. A Pack-a-Punched gun is stained with its own light.
static func material(code: String, glow: Color, level: int) -> Material:
	if code == "g":
		return Arena.glow(glow, 2.0 + level * 0.6)
	var stained := level > 0 and code not in ["glove", "sleeve", "skin", "o"]
	var key := [code, glow if stained else Color.BLACK]
	if key not in mats:
		if not grain:
			var img := Image.create(32, 32, true, Image.FORMAT_RGB8)
			for x in 32:
				for y in 32:
					img.set_pixel(x, y, Color.WHITE * randf_range(0.66, 1.0) * (0.82 if randf() < 0.06 else 1.0))
			img.generate_mipmaps()
			grain = ImageTexture.create_from_image(img)
		var m := StandardMaterial3D.new()
		var color := Color(LOOKS[code][0]) * 1.15
		m.albedo_color = color.lerp(glow.darkened(0.55), 0.62) if stained else color
		m.metallic = LOOKS[code][1] * 0.6
		m.roughness = LOOKS[code][2]
		m.albedo_texture = grain
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 2.4 # blocks of about 1.3 cm
		mats[key] = m
	return mats[key]

static func box(on: Node3D, code: String, size: Vector3, at: Vector3, turn: Vector3, glow: Color, level: int) -> void:
	var m := Arena.mesh_box(size, material(code, glow, level), at)
	m.rotation = turn
	on.add_child(m)

# The whole gun. Children named after the groups move; "right" and "left" are hands.
static func model(id: String, glow: Color, level: int, hands := true) -> Node3D:
	var look: Dictionary = MODELS[id]
	var root := Node3D.new()
	var groups := {}
	for part: Array in look.parts:
		var n: String = part[3] if part.size() > 3 and part[3] else "body"
		if n not in groups:
			groups[n] = Node3D.new()
			groups[n].name = n
			groups[n].position = look.get("pivots", {}).get(n, Vector3.ZERO)
			root.add_child(groups[n])
		box(groups[n], part[0], part[1], part[2] - groups[n].position, part[4] if part.size() > 4 else Vector3.ZERO, glow, level)
	if hands:
		var kinds: Array = look.get("hands", ["fist", "cup", "cup"]) # right, left, and left while it's busy reloading
		for side: int in [1, -1]:
			var hand := Node3D.new()
			hand.name = "right" if side > 0 else "left"
			hand.position = look.grip if side > 0 else look.fore
			shape(hand, kinds[0 if side > 0 else 1], side, fit(look.parts, look.fore) if side < 0 else Vector2(0.026, 0))
			if side < 0:
				shape(hand, kinds[2], side, Vector2(0.024, 0), "busy").hide()
			elif kinds.size() > 3:
				shape(hand, kinds[3], side, Vector2.ZERO, "busy").hide()
			for grip: Node3D in hand.get_children():
				if String(hand.name) in look.get("ways", {}):
					grip.set_meta("way", look.ways[String(hand.name)].normalized())
			hand.set_meta("rest", hand.position)
			root.add_child(hand)
	for g in root.get_children():
		if g.name in ["right", "left"]:
			continue
		Arena.merge(g).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.set_meta("rest", g.position)
	if look.has("string"):
		for i in 2:
			var half := Node3D.new()
			half.name = "string%d" % i
			half.add_child(Arena.mesh_box(Vector3(0.006, 0.006, 1), Arena.matte(Color("d8d0b4")), Vector3(0, 0, -0.5)))
			root.add_child(half)
		pull(root, id, 0.0 if id == "bow" else 1.0)
	if hands and look.has("swap"): # the new magazine, in your hand
		var fresh: Node3D = groups.mag.duplicate()
		fresh.name = "fresh"
		fresh.hide()
		root.add_child(fresh)
	return root

# The empty shells or cartridges in a gun, each one by itself, as they lie in its "mag".
static var spent := {}
static func empties(id: String, glow: Color, level: int) -> Array:
	var key := [id, level]
	if key not in spent:
		var roots := {}
		for part: Array in MODELS[id].parts:
			if part.size() > 3 and part[3] == "mag": # what lies in one line is one of them
				var line := Vector2(part[2].x, part[2].y).snappedf(0.01)
				if line not in roots:
					roots[line] = Node3D.new()
				box(roots[line], part[0], part[1], part[2] - MODELS[id].pivots.get("mag", Vector3.ZERO), part[4] if part.size() > 4 else Vector3.ZERO, glow, level)
		spent[key] = []
		for root: Node3D in roots.values():
			spent[key].append(Arena.merge(root).mesh)
			root.free()
	return spent[key]

# --- Hands ---
# Gloves without fingertips, closed around whatever they hold. Drawn for the right hand; the left one is its mirror image.
# "wrist" is where the arm joins and "way" the direction it would rather come from: limbs.gd does the arms.

# How wide a gun is where the left hand holds it, and how far under `at` it ends.
static func fit(parts: Array, at: Vector3) -> Vector2:
	var wide := 0.02
	var low := 1.0
	for part: Array in parts:
		var size: Vector3 = part[1]
		var mid: Vector3 = part[2]
		if absf(mid.z - at.z) < size.z / 2 + 0.03 and absf(mid.y - at.y) < size.y / 2 + 0.045 and absf(mid.x) < 0.05:
			wide = maxf(wide, absf(mid.x) + size.x / 2)
			low = minf(low, mid.y - size.y / 2)
	return Vector2(minf(wide, 0.066), clampf(low - at.y, -0.04, 0.03) if low < 1 else 0.0)

# kind: fist, around something upright. shaft, around something that points ahead. cup, under something. support, around the
# other hand. hook, two fingers around a string. open, with nothing in it. round: half as wide as what it holds, and how low that ends.
static func shape(on: Node3D, kind: String, side: int, round := Vector2(0.026, 0), called := "rest") -> Node3D:
	var root := Node3D.new()
	root.name = called
	var part := func(code: String, size: Vector3, at: Vector3, turn := Vector3.ZERO) -> void:
		box(root, code, size, at * Vector3(side, 1, 1), turn * Vector3(1, side, side), Color.WHITE, 0)
	var wrist := Vector3(0.012, -0.018, 0.078)
	var way := Vector3(0.36, -0.42, 1)
	var w := round.x
	match kind:
		"fist":
			part.call("glove", Vector3(0.024, 0.09, 0.074), Vector3(w + 0.012, -0.004, 0.02)) # the back of the hand
			part.call("glove", Vector3(0.07, 0.034, 0.03), Vector3(0.008, 0.032, 0.052), Vector3(-0.3, 0, 0)) # between thumb and finger
			part.call("glove", Vector3(0.05, 0.05, 0.03), Vector3(0.014, -0.014, 0.056))
			for i in 4:
				var y := 0.03 - i * 0.0235
				part.call("glove", Vector3(0.028, 0.0215, 0.032), Vector3(w + 0.006, y, -0.03), Vector3(0, 0.35, 0))
				part.call("glove", Vector3(w * 2 - 0.004, 0.021, 0.022), Vector3(0, y - 0.001, -0.047))
				part.call("skin", Vector3(0.017, 0.0195, 0.034), Vector3(-w - 0.006, y - 0.002, -0.03), Vector3(0, -0.25, 0))
			part.call("glove", Vector3(0.02, 0.024, 0.05), Vector3(-w - 0.007, 0.038, 0.026), Vector3(0.2, 0.15, 0))
			part.call("skin", Vector3(0.018, 0.02, 0.03), Vector3(-w - 0.004, 0.044, -0.012), Vector3(0.1, -0.1, 0))
		"shaft":
			part.call("glove", Vector3(0.05, 0.026, 0.09), Vector3(0.012, w + 0.008, 0), Vector3(0, 0, -0.35))
			part.call("glove", Vector3(0.026, 0.04, 0.088), Vector3(w + 0.01, 0.004, 0))
			for i in 4:
				var z := -0.034 + i * 0.0228
				part.call("glove", Vector3(0.034, 0.024, 0.021), Vector3(0.01, -w - 0.008, z))
				part.call("skin", Vector3(0.018, 0.032, 0.0195), Vector3(-w - 0.004, -0.008, z), Vector3(0, 0, 0.2))
			part.call("glove", Vector3(0.036, 0.022, 0.03), Vector3(-0.012, w + 0.012, -0.034), Vector3(0, 0, 0.35))
			part.call("skin", Vector3(0.02, 0.03, 0.024), Vector3(-w - 0.006, w * 0.4, -0.04), Vector3(0, 0, 0.1))
			wrist = Vector3(0.03, 0.012, 0.05)
			way = Vector3(0.75, 0.1, 0.65)
		"cup":
			var y := round.y
			part.call("glove", Vector3(w * 2 + 0.01, 0.024, 0.09), Vector3(0, y - 0.01, 0))
			part.call("glove", Vector3(0.05, 0.034, 0.03), Vector3(0.006, y - 0.018, 0.05), Vector3(-0.3, 0, 0))
			for i in 4: # up the far side
				var z := -0.036 + i * 0.0232
				part.call("glove", Vector3(0.022, 0.034, 0.0212), Vector3(-w - 0.009, y + 0.006, z), Vector3(0, 0, 0.12))
				part.call("skin", Vector3(0.019, 0.026, 0.0195), Vector3(-w - 0.003, y + 0.033, z), Vector3(0, 0, -0.3))
			part.call("glove", Vector3(0.022, 0.044, 0.03), Vector3(w + 0.009, y + 0.01, 0.014), Vector3(0.35, 0, -0.1))
			part.call("skin", Vector3(0.019, 0.03, 0.024), Vector3(w + 0.004, y + 0.04, -0.004), Vector3(0.5, 0, 0.2))
			wrist = Vector3(0.008, y - 0.026, 0.07)
			way = Vector3(0.42, -0.5, 0.85)
		"support":
			part.call("glove", Vector3(0.024, 0.086, 0.08), Vector3(w + 0.03, 0.0, 0.014), Vector3(0, -0.12, 0))
			for i in 4:
				var y := 0.022 - i * 0.0235
				part.call("glove", Vector3(0.026, 0.0215, 0.034), Vector3(w + 0.026, y, -0.042), Vector3(0, 0.5, 0))
				part.call("glove", Vector3(w * 2 + 0.01, 0.021, 0.02), Vector3(-0.004, y - 0.001, -0.066))
				part.call("skin", Vector3(0.022, 0.0195, 0.024), Vector3(-w - 0.012, y - 0.002, -0.06), Vector3(0, -0.5, 0))
			part.call("glove", Vector3(0.02, 0.024, 0.05), Vector3(w + 0.016, 0.052, 0.0), Vector3(0.12, 0.1, 0))
			part.call("skin", Vector3(0.018, 0.02, 0.034), Vector3(w + 0.013, 0.056, -0.04))
			wrist = Vector3(w + 0.022, -0.02, 0.066)
			way = Vector3(0.6, -0.45, 0.75)
		"hook": # one finger over the arrow and two under it. The string runs through at 0
			part.call("glove", Vector3(0.03, 0.082, 0.07), Vector3(0.028, -0.006, 0.05), Vector3(0, 0.25, 0))
			for i in 4:
				var y := 0.028 - i * 0.024 - 0.006 * float(i > 0)
				var curled := i == 3
				part.call("glove", Vector3(0.024, 0.0215, 0.044), Vector3(0.02, y, 0.018), Vector3(0, 0.45, 0))
				part.call("skin", Vector3(0.036, 0.0195, 0.02), Vector3(-0.004, y, -0.006 if not curled else 0.012), Vector3(0, -0.15, 0))
			part.call("glove", Vector3(0.026, 0.026, 0.04), Vector3(0.0, 0.026, 0.056), Vector3(0.1, 0.7, 0))
			part.call("skin", Vector3(0.022, 0.022, 0.03), Vector3(-0.024, 0.024, 0.034), Vector3(0.1, 0.5, 0))
			wrist = Vector3(0.046, -0.006, 0.09)
			way = Vector3(0.75, 0.32, 0.6)
		"let_go": # and those fingers, the moment the string has left them
			part.call("glove", Vector3(0.03, 0.082, 0.07), Vector3(0.028, -0.006, 0.05), Vector3(0, 0.25, 0))
			for i in 4:
				var y := 0.034 - i * 0.027
				var turn := Vector3(0.24 - i * 0.16, 0.2 + i * 0.1, 0)
				part.call("glove", Vector3(0.024, 0.0215, 0.044), Vector3(0.022, y, 0.004), turn)
				part.call("skin", Vector3(0.02, 0.0195, 0.036), Vector3(0.022, y, 0.004) + Basis.from_euler(turn) * Vector3(0, 0, -0.038), turn)
			part.call("glove", Vector3(0.026, 0.026, 0.04), Vector3(0.0, 0.034, 0.05), Vector3(0.4, 0.9, 0))
			part.call("skin", Vector3(0.022, 0.022, 0.034), Vector3(-0.028, 0.044, 0.024), Vector3(0.4, 0.8, 0))
			wrist = Vector3(0.046, -0.006, 0.09)
			way = Vector3(0.75, 0.75, 0.6)
		"open": # the palm down, the fingers ahead
			part.call("glove", Vector3(0.088, 0.03, 0.086), Vector3(0, 0, 0.012))
			part.call("b", Vector3(0.09, 0.008, 0.05), Vector3(0, 0.017, 0.014))
			part.call("glove", Vector3(0.03, 0.028, 0.066), Vector3(-0.058, -0.004, -0.004), Vector3(0, 0.6, 0))
			for i in 4: # spread, and a little bent
				var turn := Vector3(-0.16, 0.13 - i * 0.09, 0)
				var at := Vector3(-0.033 + i * 0.022, 0, -0.03)
				var long: float = [0.06, 0.07, 0.066, 0.054][i]
				part.call("glove", Vector3(0.0195, 0.024, long * 0.6), at + Basis.from_euler(turn) * Vector3(0, 0, -long * 0.3), turn)
				part.call("skin", Vector3(0.017, 0.02, long * 0.5), at + Basis.from_euler(turn) * Vector3(0, 0, -long * 0.82), turn)
			wrist = Vector3(0, 0.01, 0.058)
			way = Vector3(0, -0.1, 1)
	Arena.merge(root).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.set_meta("wrist", wrist * Vector3(side, 1, 1))
	root.set_meta("way", (way * Vector3(side, 1, 1)).normalized())
	on.add_child(root)
	return root

# A hand with a straight arm of its own, for what limbs.gd doesn't draw the arms of.
static func hold(on: Node3D, side: int, glow: Color) -> void:
	var turn := Vector3(0.42, side * 0.4, 0)
	var way := Basis.from_euler(turn) * Vector3.BACK
	var wrist := Vector3(side * 0.014, -0.03, 0.07)
	box(on, "glove", Vector3(0.076, 0.1, 0.092), Vector3(side * 0.003, -0.004, 0.003), Vector3(-0.2, 0, 0), glow, 0)
	box(on, "skin", Vector3(0.06, 0.056, 0.08), wrist + way * 0.03, turn, glow, 0)
	box(on, "sleeve", Vector3(0.082, 0.078, 0.95), wrist + way * 0.55, turn, glow, 0)

# Which of its shapes a hand has.
static func grasp(hand: Node3D, busy: bool) -> void:
	if hand.has_node("busy"):
		hand.get_node("busy").visible = busy
		hand.get_node("rest").visible = not busy

# The end you'd hit somebody with: the middle of whatever sticks out furthest at the back.
static func butt(id: String) -> Vector3:
	var end := Vector3.ZERO
	for part: Array in MODELS[id].parts:
		if part[2].z + part[1].z / 2 > end.z:
			end = Vector3(0, part[2].y, part[2].z + part[1].z / 2)
	return end

# Where something is along its track: [moved by, turned by].
static func along(track: Array, t: float) -> Array:
	for i in range(1, track.size()):
		if t <= track[i][0]:
			var a: Array = track[i - 1]
			var b: Array = track[i]
			var u := smoothstep(0, 1, (t - a[0]) / maxf(b[0] - a[0], 0.0001))
			return [a[1].lerp(b[1], u), a[2].lerp(b[2], u)]
	return [track[-1][1], track[-1][2]]

# How far a string is drawn, 0-1: the limbs bend, and the string runs from their tips to whatever holds it.
static func pull(gun: Node3D, id: String, much: float) -> void:
	var string: Dictionary = MODELS[id].string
	var nock: Vector3 = string.rest.lerp(string.back, much)
	for i in 2:
		var limb: Node3D = gun.get_node("limb%d" % i)
		limb.rotation = string.bend * string.limbs[i] * much
		var tip: Vector3 = limb.position + limb.basis * (string.tips[i] - limb.position)
		var half: Node3D = gun.get_node("string%d" % i)
		half.transform = Transform3D(Basis.looking_at(nock - tip, Vector3.UP if id == "crossbow" else Vector3.RIGHT) * Basis.from_scale(Vector3(1, 1, tip.distance_to(nock))), tip)

# Moves a gun's parts to a moment of its reload (0-1, or below 0 when it isn't reloading). Returns how the whole gun moves.
static func pose(gun: Node3D, id: String, t: float) -> Array:
	var tracks: Dictionary = MODELS[id].get("reload", {})
	for g: Node3D in gun.get_children():
		if not g.has_meta("rest"):
			continue
		var by: Array = along(tracks[String(g.name)], t) if t >= 0 and String(g.name) in tracks else [Vector3.ZERO, Vector3.ZERO]
		g.position = g.get_meta("rest") + by[0]
		g.rotation = by[1]
		if g.name == "left":
			grasp(g, by[0].length() > 0.02 or by[1].length() > 0.15)
	if "swap" in MODELS[id] and gun.has_node("fresh"):
		var swap: Dictionary = MODELS[id].swap
		var fresh: Node3D = gun.get_node("fresh")
		fresh.visible = t > swap.from and t < swap.home
		gun.get_node("mag").visible = t < swap.out or t >= swap.home
		if fresh.visible: # the hand goes wherever the magazine does
			gun.get_node("left").transform = fresh.transform * Transform3D(Basis.IDENTITY, swap.by)
			grasp(gun.get_node("left"), true)
	return along(tracks.gun, t) if t >= 0 and "gun" in tracks else [Vector3.ZERO, Vector3.ZERO]

# --- A pistol in each hand ---

# No hand is free, so each gun is flicked outwards to throw its magazine out, the left one first, and then both are
# pushed down onto fresh ones at your belt.
const FLICK := [0.36, 0.2] # when the right gun does it, and the left one
const SEAT := [0.7, 0.64] # and when its new magazine is in
const PAIR_EVENTS := [[0.2, "fling_left", "mag_out", 1.15], [0.36, "fling_right", "mag_out", 1.05], [0.64, "seat", "mag_in", 1.15], [0.7, "seat", "mag_in", 1.05], [0.86, "rack", "rack", 1.15]]

static func pose_pair(gun: Node3D, i: int, t: float) -> void:
	var out: float = FLICK[i]
	var home: float = SEAT[i]
	var side := Vector3(-1, 1, 1) if i else Vector3.ONE # drawn for the right hand, and mirrored
	var by := along([
		[0, Vector3.ZERO, Vector3.ZERO],
		[0.1, Vector3(-0.02, 0.13, 0.02), Vector3(0.28, 0, -0.12)], # both come up
		[out - 0.07, Vector3(-0.1, 0.2, 0.0), Vector3(0.4, 0.1, -0.5)], # winds up inwards
		[out, Vector3(0.06, 0.06, -0.1), Vector3(0.25, -0.3, 1.2)], # down and out
		[out + 0.06, Vector3(0.12, 0.0, -0.08), Vector3(0.12, -0.35, 1.4)],
		[0.54, Vector3(-0.05, 0.07, 0.0), Vector3(0.3, 0.1, -0.62)], # over the belt, grips to the middle
		[home, Vector3(-0.09, -0.12, 0.03), Vector3(0.2, 0.1, -0.5)], # and down on it
		[home + 0.05, Vector3(-0.07, -0.05, 0.03), Vector3(0.32, 0.1, -0.45)],
		[0.84, Vector3(0, 0.02, 0.02), Vector3(0.14, 0, -0.05)],
		[0.89, Vector3(0, 0.0, 0.05), Vector3(-0.06, 0, 0.03)],
		[1, Vector3.ZERO, Vector3.ZERO]], t)
	gun.position += by[0] * side
	gun.basis = Basis.from_euler(by[1] * Vector3(1, side.x, side.x)) * gun.basis
	var mag: Node3D = gun.get_node("mag")
	mag.visible = t < out or t > 0.46
	# The fresh one stands still at your belt while the gun comes down over it.
	mag.position = mag.get_meta("rest") + along([[0.46, Vector3(0, -0.5, 0.1), Vector3.ZERO], [0.56, Vector3(0, -0.22, 0.045), Vector3.ZERO], [home, Vector3.ZERO, Vector3.ZERO]], maxf(t, 0.461))[0] * float(t > 0.46)
	gun.get_node("slide").position.z += 0.06 * (1 - smoothstep(0.84, 0.87, t))
