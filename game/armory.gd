extends RefCounted
# What the guns look like and how the guns move: coffin wood, girder steel, bone, brass and gravestone. The numbers are in guns.gd.
#
# parts: [what the part is made of (STUFF in forge.gd), size, middle, group, turn, what's cut into the part (forge.gd)]. Groups move separately (slide, mag, drum ...); "" doesn't. The muzzle is towards -z.
# pivots: what a group turns around. grip and fore: where the right and left hand hold the gun, and hands: how (see shape).
# swap: for a gun whose new magazine is out before the old one is gone. from: in your hand. out: the old one leaves. home: the new one
# is in. by: where the player holds the magazine.
# second: more parts, only after the second Black Forge.
# reload: for each group, "gun" for the whole thing and "left" for that hand: [when 0-1, moved by, turned by] ...
# events: [when, what, sound, pitch, louder by]: "drop" throws the old magazine away, "shells" throws out empties one by one, "seat" and "rack" jolt
# your hands, "" is only a sound. Every sound belongs to something you see move at that moment.

const Arena := preload("res://game/arena.gd")
const Forge := preload("res://game/forge.gd")
const Gore := preload("res://game/gore.gd")
const Paint := preload("res://game/paint.gd")
const MID := Forge.MID
const NOCK := Vector3(-0.026, 0.022, -0.24) # where the tail of an arrow is on the bow, before the player draws the bow
const HANDS := ["fist", "cup", "cup"] # right, left, and left while the hand is busy reloading
const MODELS := {
	pistol = {
		hands = ["fist", "support", "cup"], pivots = {hammer = Vector3(0, 0.015, 0.085)}, grip = Vector3(0, -0.105, 0.045), fore = Vector3(-0.004, -0.13, 0.035),
		parts = [
			["s", Vector3(0.03, 0.026, 0.022), Vector3(0, 0.004, 0.083)], # what the hammer turns in
			["d", Vector3(0.054, 0.046, 0.35), Vector3(0, 0.024, -0.1), "slide", Vector3.ZERO, [["x", 28, 1, "#.#.#.#.#/#.#.#.#.#/#.#.#.#.#"], ["t", 2, 19, "####/####/####/####/####/####/####"], ["r", 19, 0, "#######/#######"], ["x", 3, 1, ".-./---/.-.", 4, 4], ["t", 1, 28, "k..k", 9, Vector2i(0, 1)], ["f", 1, 0, "kkkk"], ["b", 1, 1, "S..S"]]],
			["s", Vector3(0.036, 0.024, 0.062), Vector3(0.007, 0.03, -0.07), "slide", Vector3.ZERO, [["t", 1, 1, "##/.."]]], # the chamber, down in there
			["s", Vector3(0.03, 0.03, 0.06), Vector3(0, 0.02, -0.26), "slide", Vector3.ZERO, ["round", ["f", 1, 1, "@"]]],
			["g", Vector3(0.058, 0.006, 0.05), Vector3(0, 0.006, -0.17), "slide"],
			["s", Vector3(0.048, 0.036, 0.3), Vector3(0, -0.019, -0.09), "", Vector3.ZERO, [["l", 21, 0, "DDDDDDD/......D"], ["x", 24, 2, "D"], ["x", 4, 1, "#", 5, 3], ["x", 30, 1, "K"]]],
			["k", Vector3(0.032, 0.02, 0.1), Vector3(0, -0.044, -0.18), "", Vector3.ZERO, [["x", 1, 1, "#", 5, 2]]],
			["d", Vector3(0.014, 0.009, 0.084), Vector3(0, -0.082, -0.042)], ["d", Vector3(0.014, 0.048, 0.009), Vector3(0, -0.058, -0.085)], ["d", Vector3(0.014, 0.012, 0.012), Vector3(0, -0.076, -0.078)],
			["b", Vector3(0.012, 0.018, 0.012), Vector3(0, -0.045, -0.032)], ["b", Vector3(0.012, 0.018, 0.009), Vector3(0, -0.061, -0.039)],
			["s", Vector3(0.036, 0.02, 0.036), Vector3(0, -0.016, 0.074)], # over the player's hand, so the slide doesn't bite the hand
			["k", Vector3(0.044, 0.155, 0.078), Vector3(0, -0.105, 0.042), "", Vector3(-0.2, 0, 0), [["b", 1, 3, "+++", 6, Vector2i(0, 2)], ["f", 1, 3, "+++", 6, Vector2i(0, 2)]]],
			["w", Vector3(0.056, 0.128, 0.064), Vector3(0, -0.1, 0.042), "", Vector3(-0.2, 0, 0), [["x", 1, 3, "..B../..B../BBBBB/..B../..B../..B../..B.."], ["x", MID, 1, "S"], ["x", MID, -2, "S"]]],
			["s", Vector3(0.014, 0.034, 0.016), Vector3(0, 0.03, 0.088), "hammer"], ["s", Vector3(0.014, 0.012, 0.016), Vector3(0, 0.05, 0.097), "hammer"],
			["s", Vector3(0.03, 0.14, 0.05), Vector3(0, -0.11, 0.043), "mag", Vector3(-0.2, 0, 0), [["x", 2, 2, "b", 5, Vector2i(0, 2)]]], ["b", Vector3(0.046, 0.018, 0.084), Vector3(0, -0.19, 0.06), "mag", Vector3(-0.2, 0, 0), [["u", 1, 2, "#.#/.#./#.#"]]]],
		reload = {
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3(-0.05, 0.05, 0.02), Vector3(0.42, 0.35, -0.55)], [0.48, Vector3(-0.05, 0.03, 0.03), Vector3(0.36, 0.3, -0.5)], [0.56, Vector3(-0.05, 0.075, 0.02), Vector3(0.48, 0.32, -0.5)], [0.72, Vector3(-0.03, 0.02, 0.04), Vector3(0.2, 0.15, 0.2)], [0.84, Vector3(-0.02, 0.01, 0.0), Vector3(-0.05, 0.1, 0.12)], [1, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.2, Vector3(-0.08, -0.4, 0.2), Vector3(0.3, 0, 0)], [0.4, Vector3(-0.03, -0.34, 0.14), Vector3(0.3, 0, 0)], [0.53, Vector3(0, -0.09, 0.02), Vector3.ZERO], [0.6, Vector3(0, -0.09, 0.02), Vector3.ZERO], [0.72, Vector3(0, 0.18, 0.02), Vector3(0, 0, -0.4)], [0.8, Vector3(0, 0.18, 0.09), Vector3(0, 0, -0.4)], [0.86, Vector3(-0.05, 0.14, 0.12), Vector3(0, 0, -0.4)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.13, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3(-0.03, -0.5, 0.2), Vector3.ZERO], [0.4, Vector3(-0.03, -0.26, 0.1), Vector3(0.3, 0, 0)], [0.53, Vector3.ZERO, Vector3.ZERO]],
			slide = [[0, Vector3(0, 0, 0.06), Vector3.ZERO], [0.74, Vector3(0, 0, 0.06), Vector3.ZERO], [0.8, Vector3(0, 0, 0.085), Vector3.ZERO], [0.83, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.13, "drop", "mag_out", 1.0], [0.49, "", "mag_in", 0.98], [0.54, "seat"], [0.74, "", "slide_back", 1.0], [0.83, "rack", "rack", 0.93]],
	},
	sawed_off = {
		pivots = {barrels = Vector3(0, -0.03, -0.02), mag = Vector3(0, -0.03, -0.02), hammer = Vector3(0, 0.02, 0.04)}, grip = Vector3(0, -0.085, 0.1), fore = Vector3(0, -0.055, -0.24),
		parts = [
			["s", Vector3(0.068, 0.05, 0.096), Vector3(0, 0.014, 0.118), "", Vector3.ZERO, [["r", 3, 1, "D"], ["l", 3, 1, "D"]]], ["w", Vector3(0.058, 0.03, 0.09), Vector3(0, -0.024, 0.106), "", Vector3(-0.2, 0, 0), ["round"]], ["s", Vector3(0.072, 0.032, 0.07), Vector3(0, -0.021, -0.036)], # the tang, from the frame to the stock, and the flat the barrels lie on
			["d", Vector3(0.05, 0.05, 0.46), Vector3(-0.0265, 0.022, -0.27), "barrels", Vector3.ZERO, ["round", ["f", 1, 1, ".@./@@@/.@."], ["l", 8, 2, "--.-.--.", 5, 7], ["t", 2, 8, "-/./-/-", 6, Vector2i(0, 7)]]],
			["d", Vector3(0.05, 0.05, 0.46), Vector3(0.0265, 0.022, -0.27), "barrels", Vector3.ZERO, ["round", ["f", 1, 1, ".@./@@@/.@."], ["r", 8, 2, "--.-.--.", 5, 7], ["t", 2, 8, "-/./-/-", 6, Vector2i(0, 7)]]],
			["s", Vector3(0.014, 0.014, 0.44), Vector3(0, 0.049, -0.27), "barrels"],
			["b", Vector3(0.112, 0.058, 0.02), Vector3(0, 0.022, -0.46), "barrels", Vector3.ZERO, ["round"]], ["b", Vector3(0.112, 0.058, 0.02), Vector3(0, 0.022, -0.32), "barrels", Vector3.ZERO, ["round"]],
			["w", Vector3(0.088, 0.05, 0.22), Vector3(0, -0.024, -0.23), "barrels", Vector3.ZERO, ["round", ["x", 1, 2, "#", 3, 2], ["x", -2, 2, "S"], ["u", MID, 3, "S"], ["u", MID, -4, "S"]]],
			["c", Vector3(0.096, 0.058, 0.05), Vector3(0, -0.024, -0.2), "barrels", Vector3.ZERO, ["round"]], ["c", Vector3(0.094, 0.056, 0.03), Vector3(0, -0.024, -0.27), "barrels", Vector3.ZERO, ["round"]],
			["g", Vector3(0.114, 0.012, 0.016), Vector3(0, 0.022, -0.39), "barrels"],
			["r", Vector3(0.036, 0.036, 0.05), Vector3(-0.0265, 0.022, -0.045), "mag", Vector3.ZERO, ["round"]], ["r", Vector3(0.036, 0.036, 0.05), Vector3(0.0265, 0.022, -0.045), "mag", Vector3.ZERO, ["round"]],
			["b", Vector3(0.042, 0.042, 0.014), Vector3(-0.0265, 0.022, -0.02), "mag", Vector3.ZERO, ["round", ["b", 1, 1, ".s/s."]]], ["b", Vector3(0.042, 0.042, 0.014), Vector3(0.0265, 0.022, -0.02), "mag", Vector3.ZERO, ["round", ["b", 1, 1, ".s/s."]]],
			["s", Vector3(0.1, 0.085, 0.096), Vector3(0, 0.002, 0.033), "", Vector3.ZERO, [["x", 3, 1, ".BBB./BB#BB/B###B/BB#BB/BB#BB/.B#B./.BBB."], ["x", 1, 1, "D"], ["x", 1, 7, "D"], ["x", 9, 7, "D"], ["t", 1, 1, "#..-..-..#/.#.------.#/#..-..-..#"], ["b", 1, 3, "#.......#/.#.....#./#.......#"]]], # a coffin on each side
			["s", Vector3(0.016, 0.036, 0.018), Vector3(-0.024, 0.055, 0.07), "hammer"], ["s", Vector3(0.016, 0.036, 0.018), Vector3(0.024, 0.055, 0.07), "hammer"], ["s", Vector3(0.018, 0.012, 0.02), Vector3(-0.024, 0.074, 0.084), "hammer"], ["s", Vector3(0.018, 0.012, 0.02), Vector3(0.024, 0.074, 0.084), "hammer"],
			["b", Vector3(0.016, 0.01, 0.06), Vector3(0, 0.048, 0.066)], ["b", Vector3(0.026, 0.01, 0.018), Vector3(0, 0.05, 0.098)], # the lever that opens the gun
			["w", Vector3(0.06, 0.08, 0.13), Vector3(0, -0.03, 0.13), "", Vector3(-0.5, 0, 0), ["round", ["x", 2, 5, "S"]]], ["w", Vector3(0.056, 0.12, 0.07), Vector3(0, -0.1, 0.16), "", Vector3(-0.4, 0, 0), [["x", 1, 6, ".OOOO./OOOOOO/O##O##/OOOOOO/.OOOO./.O.O.O"], ["b", 1, 4, "#.#.#/.#.#./#.#.#/.#.#./#.#.#"]]], # a skull on the grip
			["o", Vector3(0.062, 0.018, 0.08), Vector3(0, -0.16, 0.185), "", Vector3(-0.4, 0, 0), [["u", MID, MID, "k"]]],
			["d", Vector3(0.014, 0.009, 0.09), Vector3(0, -0.085, 0.04)], ["d", Vector3(0.014, 0.05, 0.009), Vector3(0, -0.062, -0.006)], ["b", Vector3(0.012, 0.018, 0.012), Vector3(0, -0.047, 0.034)], ["b", Vector3(0.012, 0.016, 0.009), Vector3(0, -0.063, 0.028)], ["b", Vector3(0.012, 0.018, 0.012), Vector3(0, -0.047, 0.056)], ["b", Vector3(0.012, 0.016, 0.009), Vector3(0, -0.063, 0.05)]],
		reload = { # breaks open, throws both out, thumbs two in, flicks shut
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(-0.04, 0.04, 0.0), Vector3(0.35, 0.2, 0.25)], [0.18, Vector3(-0.05, 0.08, 0.06), Vector3(0.75, 0.25, 0.3)], [0.3, Vector3(-0.05, 0.05, 0.03), Vector3(0.55, 0.3, 0.2)], [0.74, Vector3(-0.05, 0.04, 0.03), Vector3(0.5, 0.3, 0.15)], [0.82, Vector3(-0.02, -0.04, 0.0), Vector3(0.1, 0.1, -0.3)], [0.87, Vector3(0, 0.06, 0.02), Vector3(0.45, 0, 0.1)], [1, Vector3.ZERO, Vector3.ZERO]],
			barrels = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3.ZERO, Vector3.ZERO], [0.17, Vector3.ZERO, Vector3(-1.05, 0, 0)], [0.22, Vector3.ZERO, Vector3(-0.9, 0, 0)], [0.8, Vector3.ZERO, Vector3(-0.9, 0, 0)], [0.86, Vector3.ZERO, Vector3.ZERO]],
			# the shells share the barrels' hinge, so (0, 0.78, 0.62) is straight out of the open breech
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3.ZERO, Vector3.ZERO], [0.17, Vector3.ZERO, Vector3(-1.05, 0, 0)], [0.18, Vector3(-0.2, -0.5, 0.5), Vector3(-0.9, 0, 0)], [0.36, Vector3(-0.12, -0.02, 0.3), Vector3(-0.9, 0.3, 0)], [0.48, Vector3(0, 0.102, 0.081), Vector3(-0.9, 0, 0)], [0.6, Vector3.ZERO, Vector3(-0.9, 0, 0)], [0.8, Vector3.ZERO, Vector3(-0.9, 0, 0)], [0.86, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3.ZERO, Vector3.ZERO], [0.17, Vector3(0, -0.17, 0.11), Vector3(-1.0, 0, 0)], [0.27, Vector3(-0.22, -0.35, 0.4), Vector3(0, 0, -0.8)], [0.36, Vector3(-0.19, 0.07, 0.5), Vector3(0.1, 0, -0.9)], [0.48, Vector3(-0.06, 0.16, 0.28), Vector3(0.1, 0, -1.0)], [0.6, Vector3(-0.06, 0.06, 0.2), Vector3(0.1, 0, -1.0)], [0.67, Vector3(-0.15, 0.06, 0.22), Vector3(0.1, 0, -0.8)], [0.77, Vector3(0, -0.17, 0.1), Vector3(-0.9, 0, 0)], [0.86, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.1, "seat", "hinge", 1.1, -2], [0.16, "shells", "eject", 1.3, -4], [0.55, "", "shell_in", 1.0], [0.61, "seat", "shell_in", 0.9], [0.86, "rack", "clack", 0.8, 1]],
	},
	smg = {
		grip = Vector3(0, -0.1, 0.075), fore = Vector3(0, -0.05, -0.24),
		parts = [
			["k", Vector3(0.047, 0.02, 0.066), Vector3(0, -0.04, 0.0635)], ["b", Vector3(0.022, 0.006, 0.012), Vector3(-0.038, -0.0165, 0.03)], # the grip meets the body, and the ring the charm hangs on
			["d", Vector3(0.062, 0.072, 0.34), Vector3(0, 0, -0.05), "", Vector3.ZERO, [["l", 14, 1, "###############"], ["r", 14, 1, "@@@@@@/@@@@@@/bbbb.."], ["x", 1, 2, ">o713"], ["x", 26, 4, ".-.-.-.-./-.-.-.-.-/.-.-.-.-."], ["x", 34, 1, "S"], ["x", 34, 6, "S"], ["b", 0, 0, "......./.SSSSS./.S###S./.S#d#S./.S###S./.SSSSS."]]],
			["k", Vector3(0.046, 0.03, 0.3), Vector3(0, 0.044, -0.05), "", Vector3.ZERO, [["t", 0, 1, "#####", 15, Vector2i(0, 2)]]],
			["w", Vector3(0.056, 0.05, 0.16), Vector3(0, -0.012, -0.29), "", Vector3.ZERO, [["x", 2, 1, "##.##.##.##.##/##.##.##.##.##"], ["u", 1, 2, "#.../..#.", 3, Vector2i(0, 4)]]], ["b", Vector3(0.062, 0.056, 0.012), Vector3(0, -0.012, -0.225)], ["b", Vector3(0.062, 0.056, 0.012), Vector3(0, -0.012, -0.355)],
			["s", Vector3(0.026, 0.026, 0.235), Vector3(0, 0.024, -0.33), "", Vector3.ZERO, ["round"]],
			["d", Vector3(0.046, 0.034, 0.18), Vector3(0, 0.03, -0.315), "", Vector3.ZERO, [["t", 1, 1, "@.@/@.@/...", 6, Vector2i(0, 3)], ["x", 1, 1, "@@.", 6, 3]]], # full of holes, so the barrel inside can breathe
			["d", Vector3(0.038, 0.038, 0.05), Vector3(0, 0.024, -0.43), "", Vector3.ZERO, [["f", 1, 1, "@@/@@"], ["t", 1, 1, "##/../##"], ["x", 1, 1, "#.#/#.#"]]],
			["d", Vector3(0.052, 0.07, 0.064), Vector3(0, -0.066, -0.11), "", Vector3.ZERO, [["x", 1, 2, "+.+.+/+.+.+/+.+.+/+.+.+"]]],
			["s", Vector3(0.036, 0.25, 0.046), Vector3(0, -0.18, -0.11), "mag", Vector3.ZERO, [["x", 1, 9, "###/.../...", 6, Vector2i(0, 3)], ["b", 1, 9, "bb/../..", 6, Vector2i(0, 3)]]], ["b", Vector3(0.046, 0.018, 0.058), Vector3(0, -0.308, -0.11), "mag"],
			["k", Vector3(0.044, 0.135, 0.062), Vector3(0, -0.1, 0.075), "", Vector3(-0.2, 0, 0), [["b", 1, 3, "+++", 5, Vector2i(0, 2)]]], ["c", Vector3(0.052, 0.056, 0.07), Vector3(0, -0.1, 0.075), "", Vector3(-0.2, 0, 0), ["round"]],
			["d", Vector3(0.014, 0.009, 0.09), Vector3(0, -0.082, 0.0)], ["d", Vector3(0.014, 0.05, 0.009), Vector3(0, -0.06, -0.046)], ["b", Vector3(0.012, 0.018, 0.012), Vector3(0, -0.045, 0.016)], ["b", Vector3(0.012, 0.018, 0.009), Vector3(0, -0.061, 0.009)],
			["s", Vector3(0.014, 0.014, 0.2), Vector3(-0.036, 0.0, 0.2)], ["s", Vector3(0.014, 0.014, 0.2), Vector3(0.036, 0.0, 0.2)], ["d", Vector3(0.076, 0.012, 0.012), Vector3(0, 0, 0.24)],
			["d", Vector3(0.09, 0.09, 0.012), Vector3(0, -0.02, 0.298)], ["k", Vector3(0.09, 0.09, 0.014), Vector3(0, -0.02, 0.309), "", Vector3.ZERO, [["b", 1, 1, "S......S/......../.######./......../.######./......../.######./S......S"]]],
			["s", Vector3(0.05, 0.014, 0.018), Vector3(-0.05, 0.022, -0.07), "bolt"], ["o", Vector3(0.028, 0.036, 0.036), Vector3(-0.082, 0.022, -0.07), "bolt", Vector3.ZERO, [["l", 0, 0, ".../k.k/.../k.k"], ["b", 0, 1, "k.k/.k./kkk"]]], ["b", Vector3(0.01, 0.026, 0.03), Vector3(-0.065, 0.022, -0.07), "bolt"], # a knuckle
			["o", Vector3(0.028, 0.028, 0.026), Vector3(-0.045, -0.055, 0.03), "", Vector3.ZERO, [["l", 0, 1, "#.#/.k."]]], ["s", Vector3(0.005, 0.03, 0.005), Vector3(-0.045, -0.03, 0.03)],
			["g", Vector3(0.0645, 0.008, 0.05), Vector3(0, -0.02, -0.02)]],
		reload = { # tears the old one out sideways, slaps the next one in, slaps the bolt
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(-0.05, 0.05, 0.04), Vector3(0.3, 0.45, 0.5)], [0.2, Vector3(-0.03, 0.04, 0.05), Vector3(0.25, 0.5, 0.65)], [0.45, Vector3(-0.05, 0.03, 0.04), Vector3(0.35, 0.4, 0.45)], [0.52, Vector3(-0.05, 0.09, 0.03), Vector3(0.5, 0.4, 0.4)], [0.68, Vector3(-0.02, 0.02, 0.03), Vector3(0.15, 0.3, -0.5)], [0.78, Vector3(-0.02, 0.02, 0.07), Vector3(0.12, 0.22, -0.55)], [0.82, Vector3(-0.02, 0.03, 0.0), Vector3(0.05, 0.2, -0.4)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3.ZERO, Vector3.ZERO], [0.16, Vector3(-0.02, -0.1, 0.0), Vector3(0, 0, -0.2)], [0.17, Vector3(-0.1, -0.6, 0.1), Vector3.ZERO], [0.36, Vector3(-0.06, -0.3, 0.05), Vector3(0.2, 0, 0.2)], [0.5, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.11, Vector3(0, -0.13, 0.13), Vector3(0.3, 0, 0)], [0.17, Vector3(-0.16, -0.24, 0.12), Vector3(0.3, 0, -0.5)], [0.27, Vector3(-0.2, -0.6, 0.2), Vector3.ZERO], [0.36, Vector3(-0.06, -0.46, 0.18), Vector3(0.2, 0, 0)], [0.5, Vector3(0, -0.24, 0.13), Vector3(0.2, 0, 0)], [0.57, Vector3(0, -0.27, 0.13), Vector3(0.2, 0, 0)], [0.67, Vector3(-0.1, 0.02, 0.16), Vector3(0, 0, 0.3)], [0.7, Vector3(-0.09, 0.05, 0.165), Vector3(0, 0, 0.3)], [0.78, Vector3(-0.09, 0.05, 0.28), Vector3(0, 0, 0.3)], [0.84, Vector3(-0.14, -0.02, 0.27), Vector3(0, 0, 0.2)], [1, Vector3.ZERO, Vector3.ZERO]],
			bolt = [[0, Vector3.ZERO, Vector3.ZERO], [0.7, Vector3.ZERO, Vector3.ZERO], [0.78, Vector3(0, 0, 0.115), Vector3.ZERO], [0.805, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.12, "", "mag_out", 1.0], [0.16, "drop"], [0.51, "seat", "mag_in", 1.0], [0.7, "", "slide_back"], [0.76, "rack"], [0.805, "", "rack", 1.05]],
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
			["s", Vector3(0.0425, 0.056, 0.054), Vector3(0, -0.015, 0.07)], ["s", Vector3(0.041, 0.036, 0.034), Vector3(0, 0.014, 0.058), "", Vector3(0.6, 0, 0)], # the frame goes on to the grip: a triangle was missing there (the user)
			["o", Vector3(0.046, 0.15, 0.062), Vector3(0, -0.1, 0.095), "", Vector3(-0.35, 0, 0)], ["w", Vector3(0.05, 0.06, 0.066), Vector3(0, -0.13, 0.106), "", Vector3(-0.35, 0, 0)], ["b", Vector3(0.054, 0.014, 0.074), Vector3(0, -0.174, 0.122), "", Vector3(-0.35, 0, 0)],
			["d", Vector3(0.014, 0.008, 0.08), Vector3(0, -0.105, 0.0)], ["d", Vector3(0.014, 0.04, 0.008), Vector3(0, -0.086, -0.036)], ["b", Vector3(0.009, 0.034, 0.009), Vector3(0, -0.078, 0.006)]],
		reload = { # the drum swings out, empties pour down, six at once go in, and the drum is spun before the drum is snapped shut
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(-0.05, 0.03, 0.02), Vector3(0.2, 0.15, 0.5)], [0.22, Vector3(-0.07, 0.1, 0.05), Vector3(1.1, 0.2, 0.3)], [0.32, Vector3(-0.06, 0.08, 0.05), Vector3(0.9, 0.2, 0.3)], [0.42, Vector3(-0.06, 0.02, 0.05), Vector3(-0.3, 0.35, 0.4)], [0.62, Vector3(-0.06, 0.02, 0.05), Vector3(-0.25, 0.35, 0.35)], [0.8, Vector3(-0.04, 0.03, 0.03), Vector3(0.15, 0.2, 0.45)], [0.87, Vector3(-0.01, 0.02, 0.0), Vector3(0.05, 0, -0.45)], [1, Vector3.ZERO, Vector3.ZERO]],
			drum = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3.ZERO, Vector3.ZERO], [0.16, Vector3(-0.085, -0.02, 0), Vector3(0, 0, 0.9)], [0.62, Vector3(-0.085, -0.02, 0), Vector3(0, 0, 0.9)], [0.82, Vector3(-0.085, -0.02, 0), Vector3(0, 0, 19.75)], [0.88, Vector3.ZERO, Vector3(0, 0, 25.13)]],
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3.ZERO, Vector3.ZERO], [0.16, Vector3(-0.085, -0.02, 0), Vector3.ZERO], [0.24, Vector3(-0.085, -0.02, 0.05), Vector3.ZERO], [0.25, Vector3(-0.1, -0.5, 0.3), Vector3.ZERO], [0.44, Vector3(-0.09, 0.02, 0.2), Vector3.ZERO], [0.54, Vector3(-0.085, -0.02, 0.09), Vector3.ZERO], [0.6, Vector3(-0.085, -0.02, 0), Vector3.ZERO], [0.82, Vector3(-0.085, -0.02, 0), Vector3.ZERO], [0.88, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3(-0.09, 0.05, -0.1), Vector3(0, 0, 0.4)], [0.24, Vector3(-0.1, 0.09, -0.19), Vector3(0, 0, 0.4)], [0.34, Vector3(-0.2, -0.4, 0.1), Vector3.ZERO], [0.44, Vector3(-0.1, 0.09, 0.14), Vector3(-0.3, 0, 0)], [0.58, Vector3(-0.09, 0.07, -0.02), Vector3(-0.3, 0, 0)], [0.66, Vector3(-0.13, 0.03, -0.1), Vector3(0, 0, 0.6)], [0.72, Vector3(-0.13, 0.17, -0.1), Vector3(0, 0, 0.2)], [0.86, Vector3(-0.09, 0.0, 0), Vector3.ZERO], [1, Vector3.ZERO, Vector3.ZERO]],
			hammer = [[0, Vector3.ZERO, Vector3.ZERO], [0.9, Vector3.ZERO, Vector3.ZERO], [0.95, Vector3.ZERO, Vector3(0.7, 0, 0)], [1, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.13, "", "clack", 1.35, -3], [0.23, "shells", "brass", 0.9, 3], [0.45, "", "shell_in", 1.2, -3], [0.59, "seat", "shell_in", 1.05], [0.66, "", "cylinder"], [0.88, "rack", "clack", 1.1, 1], [0.95, "", "click", 0.8]],
	},
	rifle = {
		pivots = {mag = Vector3(0, -0.05, -0.115)}, grip = Vector3(0, -0.115, 0.11), fore = Vector3(0, -0.05, -0.29),
		swap = {from = 0.1, out = 0.335, home = 0.53, by = Vector3(0, -0.13, 0.012)},
		parts = [
			["k", Vector3(0.047, 0.022, 0.068), Vector3(0, -0.055, 0.096)], ["s", Vector3(0.04, 0.05, 0.05), Vector3(0, 0.004, 0.14)], ["d", Vector3(0.0135, 0.052, 0.009), Vector3(0, -0.0705, -0.006)], # the grip meets the body, the tube to the stock, and the front of the trigger guard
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
		events = [[0.302, "strike", "mag_strike", 1.0, 2], [0.334, "knock", "fling_mag", 0.85, 1], [0.53, "seat", "mag_in", 0.85, 1], [0.62, "slap", "mag_slap", 1.25], [0.74, "", "slide_back", 0.81], [0.8, "rack"], [0.845, "", "rack", 0.85, 1]],
	},
	nail_gun = {
		pivots = {drum = Vector3(0, -0.105, -0.15)}, grip = Vector3(0, -0.11, 0.1), fore = Vector3(0, -0.03, -0.32),
		parts = [
			["k", Vector3(0.049, 0.018, 0.07), Vector3(0, -0.042, 0.094)], ["d", Vector3(0.0135, 0.062, 0.009), Vector3(0, -0.0655, -0.011)], # the grip meets the body, and the front of the trigger guard
			["y", Vector3(0.088, 0.1, 0.26), Vector3(0, 0.012, -0.03)], ["k", Vector3(0.074, 0.02, 0.22), Vector3(0, 0.066, -0.03)], ["d", Vector3(0.076, 0.086, 0.05), Vector3(0, 0.01, -0.18)], ["y", Vector3(0.07, 0.076, 0.04), Vector3(0, 0.01, 0.115)],
			["k", Vector3(0.0895, 0.106, 0.016), Vector3(0, 0.012, 0.03), "", Vector3(0.6, 0, 0)], ["k", Vector3(0.0895, 0.106, 0.016), Vector3(0, 0.012, -0.02), "", Vector3(0.6, 0, 0)], ["k", Vector3(0.0895, 0.106, 0.016), Vector3(0, 0.012, -0.07), "", Vector3(0.6, 0, 0)],
			["s", Vector3(0.034, 0.056, 0.17), Vector3(0, 0.0, -0.28)], ["d", Vector3(0.044, 0.024, 0.13), Vector3(0, -0.02, -0.27)], ["s", Vector3(0.016, 0.016, 0.07), Vector3(0, 0.01, -0.39)], ["r", Vector3(0.026, 0.03, 0.02), Vector3(0, 0.005, -0.37)],
			["d", Vector3(0.076, 0.15, 0.09), Vector3(0, -0.105, -0.15), "drum"], ["d", Vector3(0.0755, 0.09, 0.15), Vector3(0, -0.105, -0.15), "drum"], ["d", Vector3(0.075, 0.122, 0.122), Vector3(0, -0.105, -0.15), "drum", Vector3(0.785, 0, 0)], ["y", Vector3(0.082, 0.04, 0.04), Vector3(0, -0.105, -0.15), "drum"], ["s", Vector3(0.079, 0.012, 0.13), Vector3(0, -0.105, -0.15), "drum"], ["s", Vector3(0.0788, 0.13, 0.012), Vector3(0, -0.105, -0.15), "drum"],
			["k", Vector3(0.046, 0.15, 0.066), Vector3(0, -0.11, 0.105), "", Vector3(-0.15, 0, 0)], ["y", Vector3(0.05, 0.03, 0.09), Vector3(0, -0.19, 0.12)], ["d", Vector3(0.014, 0.008, 0.09), Vector3(0, -0.092, 0.035)], ["r", Vector3(0.012, 0.036, 0.014), Vector3(0, -0.06, 0.05)],
			["r", Vector3(0.022, 0.022, 0.12), Vector3(0, -0.2, 0.21), "", Vector3(0.5, 0, 0)], ["b", Vector3(0.03, 0.03, 0.02), Vector3(0, -0.193, 0.17)], ["b", Vector3(0.012, 0.044, 0.044), Vector3(-0.049, 0.02, 0.06)], ["g", Vector3(0.012, 0.03, 0.03), Vector3(-0.0525, 0.02, 0.06)]],
		reload = { # twists the drum off and lets the drum roll, twists a full drum on
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3(-0.06, 0.06, 0.04), Vector3(0.45, 0.3, -0.7)], [0.25, Vector3(-0.06, 0.08, 0.04), Vector3(0.5, 0.3, -0.5)], [0.46, Vector3(-0.06, 0.05, 0.04), Vector3(0.4, 0.3, -0.7)], [0.56, Vector3(-0.06, 0.1, 0.03), Vector3(0.55, 0.3, -0.65)], [0.7, Vector3(-0.05, 0.05, 0.04), Vector3(0.35, 0.3, -0.4)], [0.82, Vector3(0, 0.07, 0.02), Vector3(0.5, 0, 0.1)], [1, Vector3.ZERO, Vector3.ZERO]],
			drum = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3.ZERO, Vector3.ZERO], [0.21, Vector3(0, -0.02, 0), Vector3(-1.57, 0, 0)], [0.22, Vector3(-0.1, -0.6, 0.1), Vector3.ZERO], [0.42, Vector3(-0.04, -0.22, 0.03), Vector3(1.57, 0, 0)], [0.55, Vector3(0, -0.02, 0), Vector3(1.57, 0, 0)], [0.7, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(0, -0.12, 0.17), Vector3.ZERO], [0.21, Vector3(0, -0.14, 0.17), Vector3(0.6, 0, 0.6)], [0.31, Vector3(-0.2, -0.6, 0.3), Vector3.ZERO], [0.42, Vector3(-0.04, -0.36, 0.2), Vector3(0.3, 0, 0)], [0.55, Vector3(0, -0.15, 0.17), Vector3(0.6, 0, 0.5)], [0.7, Vector3(0, -0.13, 0.17), Vector3(-0.2, 0, -0.3)], [0.82, Vector3(-0.05, -0.1, 0.05), Vector3.ZERO], [1, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.12, "", "drum", 1.2, -2], [0.21, "drop", "mag_out", 0.8], [0.56, "seat", "mag_in", 0.8], [0.62, "", "drum", 1.1, -2], [0.7, "rack", "clack", 0.85]],
	},
	minigun = {
		pivots = {barrels = Vector3(0, -0.01, -0.3)}, grip = Vector3(0, -0.13, 0.17), fore = Vector3(-0.02, 0.085, -0.02),
		parts = [
			["d", Vector3(0.15, 0.13, 0.2), Vector3(0, -0.01, 0.07)], ["d", Vector3(0.12, 0.16, 0.18), Vector3(0, -0.01, 0.07)], ["s", Vector3(0.156, 0.05, 0.03), Vector3(0, -0.01, 0.1)], ["b", Vector3(0.158, 0.02, 0.05), Vector3(0, -0.055, 0.05)], ["t", Vector3(0.11, 0.11, 0.06), Vector3(0, -0.01, 0.19)], ["r", Vector3(0.06, 0.06, 0.03), Vector3(0, -0.01, 0.235)],
			["s", Vector3(0.026, 0.026, 0.62), Vector3(0.05, -0.01, -0.33), "barrels"], ["s", Vector3(0.026, 0.026, 0.62), Vector3(-0.05, -0.01, -0.33), "barrels"], ["s", Vector3(0.026, 0.026, 0.62), Vector3(0.025, 0.033, -0.33), "barrels"], ["s", Vector3(0.026, 0.026, 0.62), Vector3(-0.025, 0.033, -0.33), "barrels"], ["s", Vector3(0.026, 0.026, 0.62), Vector3(0.025, -0.053, -0.33), "barrels"], ["s", Vector3(0.026, 0.026, 0.62), Vector3(-0.025, -0.053, -0.33), "barrels"],
			["k", Vector3(0.14, 0.08, 0.024), Vector3(0, -0.01, -0.12), "barrels"], ["k", Vector3(0.08, 0.14, 0.023), Vector3(0, -0.01, -0.12), "barrels"], ["d", Vector3(0.14, 0.08, 0.024), Vector3(0, -0.01, -0.34), "barrels"], ["d", Vector3(0.08, 0.14, 0.023), Vector3(0, -0.01, -0.34), "barrels"], ["b", Vector3(0.145, 0.084, 0.03), Vector3(0, -0.01, -0.58), "barrels"], ["b", Vector3(0.084, 0.145, 0.029), Vector3(0, -0.01, -0.58), "barrels"], ["d", Vector3(0.03, 0.03, 0.6), Vector3(0, -0.01, -0.31), "barrels"],
			["s", Vector3(0.018, 0.06, 0.018), Vector3(-0.02, 0.09, 0.07)], ["s", Vector3(0.018, 0.06, 0.018), Vector3(-0.02, 0.09, -0.02)], ["w", Vector3(0.03, 0.03, 0.14), Vector3(-0.02, 0.125, 0.025)],
			["k", Vector3(0.046, 0.14, 0.064), Vector3(0, -0.14, 0.175), "", Vector3(-0.2, 0, 0)], ["r", Vector3(0.012, 0.042, 0.014), Vector3(0, -0.107, 0.12)], ["s", Vector3(0.05, 0.02, 0.1), Vector3(0.092, -0.052, 0.07)],
			["t", Vector3(0.12, 0.15, 0.19), Vector3(0.17, -0.09, 0.07), "mag"], ["d", Vector3(0.126, 0.02, 0.196), Vector3(0.17, -0.02, 0.07), "mag"], ["o", Vector3(0.05, 0.05, 0.02), Vector3(0.17, -0.09, -0.032), "mag"], ["k", Vector3(0.044, 0.012, 0.012), Vector3(0.17, -0.083, -0.04), "mag"],
			["b", Vector3(0.03, 0.016, 0.06), Vector3(0.082, 0.012, 0.07), "belt"], ["b", Vector3(0.026, 0.016, 0.056), Vector3(0.108, 0.018, 0.07), "belt", Vector3(0, 0, -0.2)], ["b", Vector3(0.026, 0.016, 0.056), Vector3(0.134, 0.01, 0.07), "belt", Vector3(0, 0, -0.5)],
			["g", Vector3(0.158, 0.012, 0.012), Vector3(0, 0.02, 0.0)], ["g", Vector3(0.158, 0.012, 0.012), Vector3(0, 0.02, 0.14)]],
		reload = { # heaves the box off, hangs a new box, feeds the belt and spins the barrels up
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(-0.04, -0.03, 0.05), Vector3(0.15, 0.2, 0.35)], [0.2, Vector3(-0.08, 0.02, 0.06), Vector3(0.1, 0.25, 0.55)], [0.4, Vector3(-0.08, -0.02, 0.06), Vector3(0.12, 0.25, 0.4)], [0.47, Vector3(-0.08, -0.07, 0.06), Vector3(0.05, 0.25, 0.3)], [0.65, Vector3(-0.08, -0.03, 0.06), Vector3(0.15, 0.3, 0.35)], [0.82, Vector3(-0.02, 0.03, 0.02), Vector3(0.3, 0.05, -0.1)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3.ZERO, Vector3.ZERO], [0.19, Vector3(0.08, 0.02, 0), Vector3(0, 0, -0.4)], [0.2, Vector3(0.1, -0.7, 0), Vector3.ZERO], [0.34, Vector3(0.06, -0.25, 0), Vector3(0, 0, 0.3)], [0.46, Vector3.ZERO, Vector3.ZERO]],
			belt = [[0, Vector3(0, -5, 0), Vector3.ZERO], [0.52, Vector3(0, -5, 0), Vector3.ZERO], [0.521, Vector3(0.05, -0.04, 0), Vector3(0, 0, -0.5)], [0.65, Vector3.ZERO, Vector3.ZERO]],
			barrels = [[0, Vector3.ZERO, Vector3.ZERO], [0.7, Vector3.ZERO, Vector3.ZERO], [1, Vector3.ZERO, Vector3(0, 0, 25.13)]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3(0.12, -0.05, 0.08), Vector3(0, 0, -0.6)], [0.2, Vector3(0.3, -0.2, 0.08), Vector3(0, 0, -1.0)], [0.28, Vector3(0.2, -0.7, 0.1), Vector3.ZERO], [0.46, Vector3(0.17, -0.25, 0.08), Vector3(0, 0, -0.5)], [0.54, Vector3(0.15, -0.03, 0.08), Vector3(0, 0, -0.9)], [0.65, Vector3(0.09, -0.04, 0.08), Vector3(0, 0, -0.9)], [0.74, Vector3(0.05, 0.0, 0.1), Vector3.ZERO], [0.85, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.12, "", "clack", 0.7], [0.19, "drop", "mag_out", 0.6, 2], [0.46, "seat", "mag_in", 0.55, 3], [0.6, "", "feed", 0.8], [0.66, "rack", "clack", 0.7, 1], [0.74, "", "spin", 0.7, 2], [0.86, "", "spin", 1.1, 2]],
	},
	crossbow = { # coffin wood, girder steel limbs, and a stirrup to put your foot in
		pivots = {limb0 = Vector3(-0.03, 0.0, -0.44), limb1 = Vector3(0.03, 0.0, -0.44)}, grip = Vector3(0, -0.12, 0.1), fore = Vector3(0, -0.075, -0.24),
		string = {tips = [Vector3(-0.3, 0.012, -0.335), Vector3(0.3, 0.012, -0.335)], rest = Vector3(0, 0.03, -0.32), back = Vector3(0, 0.03, -0.07), bend = Vector3(0, 0.3, 0), limbs = [-1, 1]},
		parts = [
			["k", Vector3(0.045, 0.028, 0.066), Vector3(0, -0.055, 0.083)], ["d", Vector3(0.0115, 0.056, 0.009), Vector3(0, -0.0625, -0.021)], # the grip meets the stock, and the front of the trigger guard
			["w", Vector3(0.056, 0.05, 0.5), Vector3(0, -0.008, -0.2)], ["w", Vector3(0.05, 0.05, 0.22), Vector3(0, -0.02, 0.15)], ["w", Vector3(0.046, 0.13, 0.12), Vector3(0, -0.05, 0.28)], ["k", Vector3(0.052, 0.15, 0.02), Vector3(0, -0.052, 0.348)], ["b", Vector3(0.05, 0.02, 0.1), Vector3(0, -0.125, 0.28)],
			["s", Vector3(0.012, 0.01, 0.39), Vector3(-0.014, 0.021, -0.25)], ["s", Vector3(0.012, 0.01, 0.39), Vector3(0.014, 0.021, -0.25)], ["d", Vector3(0.062, 0.06, 0.07), Vector3(0, 0.0, -0.045)], ["b", Vector3(0.026, 0.024, 0.024), Vector3(0, 0.034, -0.052)],
			["b", Vector3(0.06, 0.054, 0.016), Vector3(0, -0.008, -0.16)], ["b", Vector3(0.06, 0.054, 0.016), Vector3(0, -0.008, -0.33)], ["d", Vector3(0.1, 0.056, 0.05), Vector3(0, -0.004, -0.455)],
			["d", Vector3(0.012, 0.012, 0.1), Vector3(-0.05, -0.006, -0.52)], ["d", Vector3(0.012, 0.012, 0.1), Vector3(0.05, -0.006, -0.52)], ["d", Vector3(0.112, 0.012, 0.012), Vector3(0, -0.006, -0.57)],
			["s", Vector3(0.15, 0.034, 0.024), Vector3(-0.1, 0.004, -0.435), "limb0", Vector3(0, 0.22, 0)], ["s", Vector3(0.15, 0.026, 0.018), Vector3(-0.236, 0.008, -0.385), "limb0", Vector3(0, 0.5, 0)], ["r", Vector3(0.05, 0.038, 0.026), Vector3(-0.155, 0.006, -0.42), "limb0", Vector3(0, 0.3, 0)],
			["s", Vector3(0.15, 0.034, 0.024), Vector3(0.1, 0.004, -0.435), "limb1", Vector3(0, -0.22, 0)], ["s", Vector3(0.15, 0.026, 0.018), Vector3(0.236, 0.008, -0.385), "limb1", Vector3(0, -0.5, 0)], ["r", Vector3(0.05, 0.038, 0.026), Vector3(0.155, 0.006, -0.42), "limb1", Vector3(0, -0.3, 0)],
			["w", Vector3(0.016, 0.016, 0.4), Vector3(0, 0.036, -0.28), "mag"], ["s", Vector3(0.03, 0.03, 0.05), Vector3(0, 0.036, -0.49), "mag"], ["g", Vector3(0.05, 0.004, 0.07), Vector3(0, 0.036, -0.12), "mag"], ["g", Vector3(0.004, 0.03, 0.07), Vector3(0, 0.05, -0.12), "mag"],
			["k", Vector3(0.042, 0.13, 0.06), Vector3(0, -0.115, 0.1), "", Vector3(-0.3, 0, 0)], ["o", Vector3(0.048, 0.04, 0.064), Vector3(0, -0.125, 0.104), "", Vector3(-0.3, 0, 0)], ["d", Vector3(0.012, 0.008, 0.1), Vector3(0, -0.085, 0.03)], ["g", Vector3(0.0585, 0.008, 0.14), Vector3(0, 0.004, -0.245)]],
		reload = { # nose down, the string hauled back in two pulls until the string locks, then a fresh bolt laid in the groove
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.13, Vector3(-0.09, 0.0, 0.05), Vector3(-0.62, 0.25, 0.12)], [0.28, Vector3(-0.09, -0.01, 0.02), Vector3(-0.74, 0.25, 0.14)], [0.34, Vector3(-0.09, -0.01, 0.03), Vector3(-0.68, 0.25, 0.12)], [0.46, Vector3(-0.09, -0.04, 0.04), Vector3(-0.82, 0.24, 0.16)], [0.5, Vector3(-0.09, 0.02, 0.05), Vector3(-0.55, 0.25, 0.1)], [0.66, Vector3(-0.07, 0.03, 0.06), Vector3(0.12, 0.32, 0.4)], [0.82, Vector3(-0.07, 0.02, 0.06), Vector3(0.14, 0.32, 0.4)], [0.86, Vector3(-0.05, 0.01, 0.07), Vector3(0.05, 0.2, 0.3)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3(-0.1, -0.6, 0.3), Vector3.ZERO], [0.56, Vector3(-0.1, -0.6, 0.3), Vector3.ZERO], [0.68, Vector3(-0.05, 0.09, -0.03), Vector3(0.25, 0.2, 0)], [0.76, Vector3(0, 0.022, -0.05), Vector3(0.06, 0, 0)], [0.84, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.13, Vector3(0.0, 0.135, -0.075), Vector3(0.4, 0, 0)], [0.29, Vector3(0, 0.135, 0.06), Vector3(0.4, 0, 0)], [0.34, Vector3(0, 0.135, 0.055), Vector3(0.4, 0, 0)], [0.47, Vector3(0, 0.135, 0.175), Vector3(0.4, 0, 0)], [0.56, Vector3(-0.12, -0.45, 0.3), Vector3.ZERO], [0.68, Vector3(-0.05, 0.19, 0.07), Vector3(0.2, 0.2, 0)], [0.76, Vector3(0, 0.122, 0.05), Vector3(0.1, 0, 0)], [0.84, Vector3(0, 0.1, 0.1), Vector3(0.1, 0, 0)], [0.91, Vector3(-0.1, 0.05, 0.05), Vector3(0, 0, 0.3)], [1, Vector3.ZERO, Vector3.ZERO]],
			pull = [[0, Vector3.ZERO, Vector3.ZERO], [0.13, Vector3.ZERO, Vector3.ZERO], [0.29, Vector3(0.54, 0, 0), Vector3.ZERO], [0.34, Vector3(0.52, 0, 0), Vector3.ZERO], [0.47, Vector3(1.0, 0, 0), Vector3.ZERO]]},
		events = [[0.17, "", "span", 1.0, -2], [0.29, "", "click", 0.7, 2], [0.47, "rack", "bolt", 0.74, 3], [0.68, "", "quiver", 0.87, -2], [0.84, "seat", "bolt", 1.1]],
	},
	bow = { # bone, bound with leather. The left hand holds the bow, the right hand draws
		hands = ["hook", "fist", "fist", "let_go"], ways = {left = Vector3(-0.6, -0.25, 1)}, pivots = {limb0 = Vector3(0, 0.09, -0.4), limb1 = Vector3(0, -0.09, -0.4)}, grip = Vector3(-0.012, 0.009, -0.24), fore = Vector3(0, -0.012, -0.4),
		string = {tips = [Vector3(0, 0.55, -0.245), Vector3(0, -0.55, -0.245)], rest = Vector3(0, 0.0, -0.245), back = Vector3(0, 0.0, 0.33), bend = Vector3(0.52, 0, 0), limbs = [1, -1]},
		parts = [
			["k", Vector3(0.036, 0.13, 0.044), Vector3(0, 0, -0.4)], ["w", Vector3(0.034, 0.05, 0.05), Vector3(0, 0.085, -0.402)], ["w", Vector3(0.034, 0.05, 0.05), Vector3(0, -0.085, -0.402)], ["b", Vector3(0.042, 0.012, 0.05), Vector3(0, 0.062, -0.4)], ["b", Vector3(0.042, 0.012, 0.05), Vector3(0, -0.062, -0.4)],
			["o", Vector3(0.034, 0.2, 0.034), Vector3(0, 0.2, -0.415), "limb0", Vector3(-0.06, 0, 0)], ["o", Vector3(0.03, 0.18, 0.028), Vector3(0, 0.37, -0.38), "limb0", Vector3(0.42, 0, 0)], ["o", Vector3(0.024, 0.14, 0.022), Vector3(0, 0.497, -0.292), "limb0", Vector3(0.8, 0, 0)], ["r", Vector3(0.036, 0.03, 0.036), Vector3(0, 0.29, -0.411), "limb0", Vector3(0.2, 0, 0)], ["g", Vector3(0.0365, 0.05, 0.008), Vector3(0, 0.16, -0.4), "limb0"],
			["o", Vector3(0.034, 0.2, 0.034), Vector3(0, -0.2, -0.415), "limb1", Vector3(0.06, 0, 0)], ["o", Vector3(0.03, 0.18, 0.028), Vector3(0, -0.37, -0.38), "limb1", Vector3(-0.42, 0, 0)], ["o", Vector3(0.024, 0.14, 0.022), Vector3(0, -0.497, -0.292), "limb1", Vector3(-0.8, 0, 0)], ["r", Vector3(0.036, 0.03, 0.036), Vector3(0, -0.29, -0.411), "limb1", Vector3(-0.2, 0, 0)], ["g", Vector3(0.0365, 0.05, 0.008), Vector3(0, -0.16, -0.4), "limb1"],
			["o", Vector3(0.015, 0.015, 0.86), Vector3(-0.026, 0.022, -0.67), "mag"], ["s", Vector3(0.036, 0.024, 0.07), Vector3(-0.026, 0.022, -1.12), "mag"], ["g", Vector3(0.003, 0.05, 0.08), Vector3(-0.026, 0.046, -0.31), "mag"], ["g", Vector3(0.05, 0.003, 0.08), Vector3(-0.046, 0.022, -0.31), "mag"]],
		second = [ # the chain's wound around the bow's limbs, and coffin nails stick out of the ends
			["g", Vector3(0.056, 0.016, 0.056), Vector3(0, 0.13, -0.412), "limb0", Vector3(0.4, 0, 0)], ["d", Vector3(0.05, 0.02, 0.06), Vector3(0, 0.158, -0.413), "limb0", Vector3(-0.4, 0, 0)], ["g", Vector3(0.056, 0.016, 0.056), Vector3(0, 0.186, -0.414), "limb0", Vector3(0.4, 0, 0)], ["d", Vector3(0.05, 0.02, 0.06), Vector3(0, 0.214, -0.416), "limb0", Vector3(-0.4, 0, 0)], ["g", Vector3(0.056, 0.016, 0.056), Vector3(0, 0.242, -0.415), "limb0", Vector3(0.4, 0, 0)],
			["g", Vector3(0.056, 0.016, 0.056), Vector3(0, -0.13, -0.412), "limb1", Vector3(-0.4, 0, 0)], ["d", Vector3(0.05, 0.02, 0.06), Vector3(0, -0.158, -0.413), "limb1", Vector3(0.4, 0, 0)], ["g", Vector3(0.056, 0.016, 0.056), Vector3(0, -0.186, -0.414), "limb1", Vector3(-0.4, 0, 0)], ["d", Vector3(0.05, 0.02, 0.06), Vector3(0, -0.214, -0.416), "limb1", Vector3(0.4, 0, 0)], ["g", Vector3(0.056, 0.016, 0.056), Vector3(0, -0.242, -0.415), "limb1", Vector3(-0.4, 0, 0)],
			["d", Vector3(0.016, 0.016, 0.15), Vector3(0, 0.44, -0.42), "limb0", Vector3(-0.5, 0, 0)], ["d", Vector3(0.036, 0.036, 0.014), Vector3(0, 0.405, -0.355), "limb0", Vector3(-0.5, 0, 0)], ["d", Vector3(0.016, 0.016, 0.15), Vector3(0, -0.44, -0.42), "limb1", Vector3(0.5, 0, 0)], ["d", Vector3(0.036, 0.036, 0.014), Vector3(0, -0.405, -0.355), "limb1", Vector3(0.5, 0, 0)]],
		reload = { # over the shoulder for another arrow, and onto the string
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.3, Vector3(0.02, -0.03, 0.02), Vector3(-0.1, 0.12, 0.12)], [0.75, Vector3(0.0, 0.01, 0.02), Vector3(0.05, 0.06, 0.06)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3(0.5, 0.3, 1.2), Vector3.ZERO], [0.34, Vector3(0.5, 0.3, 1.2), Vector3(-0.9, 0.5, 0)], [0.66, Vector3(0.06, 0.02, 0.24), Vector3(0.12, 0.16, 0)], [0.85, Vector3.ZERO, Vector3.ZERO]],
			right = [[0, Vector3.ZERO, Vector3.ZERO], [0.09, Vector3(0.26, 0.12, -0.04), Vector3(0.2, -0.5, -0.3)], [0.32, Vector3(0.42, 0.3, 0.75), Vector3(-0.9, -0.3, 0)], [0.66, Vector3(0.06, 0.02, 0.24), Vector3(0.12, 0.16, 0)], [0.85, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.32, "", "quiver", 1.0, 1], [0.84, "", "nock", 1.0, 1]],
	},
	hangman = { # an old line thrower: coffin wood, a brass barrel, and a drum of thick rope with a crank on the left side, where the player sees the drum
		pivots = {mag = Vector3(-0.088, 0.004, -0.1)}, grip = Vector3(0, -0.115, 0.122), fore = Vector3(0, -0.055, -0.26),
		parts = [
			["w", Vector3(0.056, 0.062, 0.3), Vector3(0, -0.018, 0.06), "", Vector3.ZERO, ["round", ["l", 17, 1, "BBBBB/..k.B/..k.B/.kkkB/..k.B"], ["x", 2, MID, "S"], ["x", -2, MID, "S"]]], ["w", Vector3(0.05, 0.05, 0.16), Vector3(0, -0.034, 0.26)], ["w", Vector3(0.048, 0.125, 0.09), Vector3(0, -0.056, 0.32), "", Vector3.ZERO, [["x", 3, 4, "O.O/.O./O.O"]]], ["b", Vector3(0.052, 0.14, 0.018), Vector3(0, -0.056, 0.372)], # worn wood, with a small gallows of brass on the side
			["b", Vector3(0.064, 0.064, 0.36), Vector3(0, 0.022, -0.27), "", Vector3.ZERO, ["round", ["l", 22, 2, "-.-.-.-"], ["t", 2, 14, "-/./-"]]], ["d", Vector3(0.084, 0.084, 0.024), Vector3(0, 0.022, -0.45), "", Vector3.ZERO, ["round", ["f", MID, MID, "@@@/@@@/@@@"]]], ["b", Vector3(0.076, 0.076, 0.03), Vector3(0, 0.022, -0.476), "", Vector3.ZERO, ["round", ["f", MID, MID, "%%%/%%%/%%%"]]], ["d", Vector3(0.074, 0.074, 0.022), Vector3(0, 0.022, -0.3), "", Vector3.ZERO, ["round"]], ["d", Vector3(0.074, 0.08, 0.03), Vector3(0, 0.014, -0.1)],
			["w", Vector3(0.052, 0.034, 0.2), Vector3(0, -0.026, -0.25), "", Vector3.ZERO, ["round", ["u", 1, 3, "#.#", 4, Vector2i(0, 4)]]], ["c", Vector3(0.058, 0.04, 0.05), Vector3(0, -0.025, -0.23), "", Vector3.ZERO, ["round"]],
			["d", Vector3(0.05, 0.026, 0.03), Vector3(-0.046, 0.004, -0.1)], ["d", Vector3(0.02, 0.036, 0.036), Vector3(-0.052, 0.034, -0.34)], ["p", Vector3(0.016, 0.016, 0.24), Vector3(-0.056, 0.036, -0.22)], ["p", Vector3(0.0155, 0.0155, 0.11), Vector3(-0.0545, 0.034, -0.41), "", Vector3(0, -0.12, 0)], # the axle, the eye that guides the rope, and the rope on the way from the drum to the muzzle
			["w", Vector3(0.01, 0.15, 0.069), Vector3(-0.058, 0.004, -0.1), "mag"], ["w", Vector3(0.01, 0.069, 0.15), Vector3(-0.058, 0.004, -0.1), "mag"], ["w", Vector3(0.0097, 0.108, 0.108), Vector3(-0.058, 0.004, -0.1), "mag", Vector3(0.785, 0, 0)], ["w", Vector3(0.01, 0.15, 0.069), Vector3(-0.118, 0.004, -0.1), "mag"], ["w", Vector3(0.01, 0.069, 0.15), Vector3(-0.118, 0.004, -0.1), "mag"], ["w", Vector3(0.0097, 0.108, 0.108), Vector3(-0.118, 0.004, -0.1), "mag", Vector3(0.785, 0, 0)],
			["p", Vector3(0.05, 0.112, 0.0515), Vector3(-0.088, 0.004, -0.1), "mag"], ["p", Vector3(0.05, 0.0515, 0.112), Vector3(-0.088, 0.004, -0.1), "mag"], ["p", Vector3(0.0485, 0.0806, 0.0806), Vector3(-0.088, 0.004, -0.1), "mag", Vector3(0.785, 0, 0)], ["c", Vector3(0.014, 0.117, 0.0538), Vector3(-0.088, 0.004, -0.1), "mag"], ["c", Vector3(0.014, 0.0538, 0.117), Vector3(-0.088, 0.004, -0.1), "mag"], ["c", Vector3(0.0136, 0.0842, 0.0842), Vector3(-0.088, 0.004, -0.1), "mag", Vector3(0.785, 0, 0)], # the drum with the rope
			["b", Vector3(0.076, 0.03, 0.03), Vector3(-0.092, 0.004, -0.1), "mag"], ["b", Vector3(0.01, 0.074, 0.018), Vector3(-0.129, 0.032, -0.1), "mag"], ["w", Vector3(0.04, 0.022, 0.022), Vector3(-0.15, 0.06, -0.1), "mag"], ["g", Vector3(0.006, 0.024, 0.024), Vector3(-0.1335, 0.004, -0.1), "mag"], # the crank
			["s", Vector3(0.024, 0.024, 0.16), Vector3(0, 0.022, -0.545), "hook"], ["s", Vector3(0.016, 0.046, 0.07), Vector3(0, 0.022, -0.655), "hook"], ["s", Vector3(0.014, 0.016, 0.074), Vector3(-0.026, 0.022, -0.625), "hook", Vector3(0, 0.5, 0)], ["s", Vector3(0.014, 0.016, 0.074), Vector3(0.026, 0.022, -0.625), "hook", Vector3(0, -0.5, 0)], ["b", Vector3(0.036, 0.036, 0.022), Vector3(0, 0.022, -0.5), "hook"], ["c", Vector3(0.04, 0.04, 0.024), Vector3(0, 0.022, -0.524), "hook", Vector3(0, 0, 0.6)],
			["k", Vector3(0.044, 0.024, 0.066), Vector3(0, -0.052, 0.1)], ["w", Vector3(0.044, 0.14, 0.06), Vector3(0, -0.115, 0.122), "", Vector3(-0.3, 0, 0)], ["c", Vector3(0.05, 0.05, 0.066), Vector3(0, -0.12, 0.124), "", Vector3(-0.3, 0, 0), ["round"]], ["d", Vector3(0.012, 0.008, 0.1), Vector3(0, -0.088, 0.05)], ["d", Vector3(0.0115, 0.048, 0.009), Vector3(0, -0.068, 0.0)], ["b", Vector3(0.012, 0.03, 0.01), Vector3(0, -0.062, 0.046)],
			["c", Vector3(0.01, 0.05, 0.01), Vector3(-0.03, -0.062, -0.04)], ["c", Vector3(0.012, 0.026, 0.014), Vector3(-0.03, -0.092, -0.04)], ["c", Vector3(0.01, 0.036, 0.01), Vector3(-0.03, -0.118, -0.052)], ["c", Vector3(0.01, 0.036, 0.01), Vector3(-0.03, -0.118, -0.028)], ["c", Vector3(0.01, 0.01, 0.034), Vector3(-0.03, -0.138, -0.04)], # a small noose under the gun
			["g", Vector3(0.0665, 0.008, 0.05), Vector3(0, 0.022, -0.385)]],
		reload = { # the empty drum is pulled off and thrown away, a full drum goes on the axle, and two turns of the crank draw the next harpoon into the muzzle
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3(-0.03, 0.05, 0.04), Vector3(0.2, 0.3, -0.5)], [0.2, Vector3(-0.03, 0.06, 0.05), Vector3(0.24, 0.28, -0.62)], [0.44, Vector3(-0.03, 0.04, 0.04), Vector3(0.2, 0.3, -0.5)], [0.49, Vector3(0.0, 0.04, 0.03), Vector3(0.16, 0.24, -0.4)], [0.62, Vector3(-0.03, 0.055, 0.04), Vector3(0.26, 0.3, -0.36)], [0.74, Vector3(-0.03, 0.035, 0.03), Vector3(0.18, 0.28, -0.4)], [0.86, Vector3(-0.02, 0.04, 0.05), Vector3(0.24, 0.2, -0.24)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.13, Vector3.ZERO, Vector3.ZERO], [0.2, Vector3(-0.09, 0.0, 0.0), Vector3.ZERO], [0.21, Vector3(-0.2, -0.55, 0.2), Vector3.ZERO], [0.38, Vector3(-0.12, -0.06, 0.06), Vector3(0, 0.4, 0)], [0.46, Vector3.ZERO, Vector3.ZERO], [0.52, Vector3.ZERO, Vector3(-0, 0, 0)], [0.56, Vector3.ZERO, Vector3(-1.571, 0, 0)], [0.6, Vector3.ZERO, Vector3(-3.142, 0, 0)], [0.64, Vector3.ZERO, Vector3(-4.712, 0, 0)], [0.68, Vector3.ZERO, Vector3(-6.283, 0, 0)], [0.72, Vector3.ZERO, Vector3(-7.854, 0, 0)], [0.76, Vector3.ZERO, Vector3(-9.425, 0, 0)], [0.8, Vector3.ZERO, Vector3(-10.996, 0, 0)], [0.84, Vector3.ZERO, Vector3(-12.566, 0, 0)]],
			hook = [[0, Vector3(0, 0, 0.3), Vector3.ZERO], [0.56, Vector3(0, 0, 0.3), Vector3.ZERO], [0.84, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3(-0.13, 0.05, 0.16), Vector3(0, 0, 0.35)], [0.2, Vector3(-0.22, 0.05, 0.16), Vector3(0, 0, 0.5)], [0.28, Vector3(-0.3, -0.5, 0.3), Vector3.ZERO], [0.38, Vector3(-0.25, -0.02, 0.22), Vector3(0, 0, 0.4)], [0.46, Vector3(-0.13, 0.05, 0.16), Vector3(0, 0, 0.35)], [0.52, Vector3(-0.152, 0.103, 0.17), Vector3(0, 0, 0.35)], [0.56, Vector3(-0.152, 0.047, 0.114), Vector3(0, 0, 0.35)], [0.6, Vector3(-0.152, -0.009, 0.17), Vector3(0, 0, 0.35)], [0.64, Vector3(-0.152, 0.047, 0.226), Vector3(0, 0, 0.35)], [0.68, Vector3(-0.152, 0.103, 0.17), Vector3(0, 0, 0.35)], [0.72, Vector3(-0.152, 0.047, 0.114), Vector3(0, 0, 0.35)], [0.76, Vector3(-0.152, -0.009, 0.17), Vector3(0, 0, 0.35)], [0.8, Vector3(-0.152, 0.047, 0.226), Vector3(0, 0, 0.35)], [0.84, Vector3(-0.152, 0.103, 0.17), Vector3(0, 0, 0.35)], [0.92, Vector3(-0.1, 0.0, 0.08), Vector3(0, 0, 0.2)], [1, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.13, "", "clack", 0.8, -2], [0.2, "drop", "mag_out", 0.8], [0.46, "seat", "mag_in", 0.75, 2], [0.56, "", "hauling", 0.85], [0.68, "", "hauling", 0.95], [0.8, "", "hauling", 1.05], [0.85, "rack", "bolt", 0.8, 2]],
	},
	tesla = {
		pivots = {orb = Vector3(0, 0, -0.5)}, grip = Vector3(0, -0.12, 0.13), fore = Vector3(0, -0.045, -0.12),
		parts = [
			["k", Vector3(0.049, 0.024, 0.07), Vector3(0, -0.06, 0.12)], ["d", Vector3(0.0135, 0.05, 0.009), Vector3(0, -0.0755, 0.029)], # the grip meets the body, and the front of the trigger guard
			["w", Vector3(0.08, 0.09, 0.28), Vector3(0, -0.01, 0.05)], ["b", Vector3(0.086, 0.096, 0.016), Vector3(0, -0.01, -0.07)], ["b", Vector3(0.086, 0.096, 0.016), Vector3(0, -0.01, 0.17)], ["k", Vector3(0.05, 0.016, 0.24), Vector3(0, 0.042, 0.05)], ["b", Vector3(0.084, 0.04, 0.05), Vector3(0, -0.01, 0.09)],
			["d", Vector3(0.034, 0.034, 0.44), Vector3(0, 0, -0.28)], ["u", Vector3(0.1, 0.05, 0.022), Vector3(0, 0, -0.16)], ["u", Vector3(0.05, 0.1, 0.021), Vector3(0, 0, -0.16)], ["u", Vector3(0.09, 0.046, 0.022), Vector3(0, 0, -0.22)], ["u", Vector3(0.046, 0.09, 0.021), Vector3(0, 0, -0.22)], ["u", Vector3(0.08, 0.042, 0.022), Vector3(0, 0, -0.28)], ["u", Vector3(0.042, 0.08, 0.021), Vector3(0, 0, -0.28)], ["u", Vector3(0.07, 0.038, 0.022), Vector3(0, 0, -0.34)], ["u", Vector3(0.038, 0.07, 0.021), Vector3(0, 0, -0.34)],
			["g", Vector3(0.06, 0.06, 0.012), Vector3(0, 0, -0.19)], ["g", Vector3(0.054, 0.054, 0.012), Vector3(0, 0, -0.25)], ["g", Vector3(0.048, 0.048, 0.012), Vector3(0, 0, -0.31)], ["g", Vector3(0.05, 0.05, 0.05), Vector3(0, 0, -0.5), "orb", Vector3(0.6, 0.78, 0)], ["b", Vector3(0.012, 0.06, 0.05), Vector3(0.034, 0, -0.47)], ["b", Vector3(0.012, 0.06, 0.05), Vector3(-0.034, 0, -0.47)], ["b", Vector3(0.08, 0.07, 0.014), Vector3(0, 0, -0.44)],
			["g", Vector3(0.036, 0.036, 0.12), Vector3(-0.066, 0.012, 0.03), "mag"], ["b", Vector3(0.046, 0.046, 0.018), Vector3(-0.066, 0.012, -0.036), "mag"], ["b", Vector3(0.046, 0.046, 0.018), Vector3(-0.066, 0.012, 0.096), "mag"], ["d", Vector3(0.02, 0.02, 0.16), Vector3(-0.066, 0.043, 0.03)],
			["k", Vector3(0.046, 0.14, 0.064), Vector3(0, -0.125, 0.135), "", Vector3(-0.25, 0, 0)], ["o", Vector3(0.05, 0.05, 0.068), Vector3(0, -0.13, 0.137), "", Vector3(-0.25, 0, 0)], ["d", Vector3(0.014, 0.008, 0.08), Vector3(0, -0.095, 0.07)], ["b", Vector3(0.009, 0.034, 0.009), Vector3(0, -0.07, 0.075)]],
		reload = { # the dead cell is flung away, a live cell shoved in, and the gun wakes with a shudder
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3(-0.02, 0.03, 0.04), Vector3(0.25, 0.1, -0.75)], [0.26, Vector3(-0.02, 0.05, 0.04), Vector3(0.3, 0.05, -0.65)], [0.5, Vector3(-0.02, 0.03, 0.04), Vector3(0.25, 0.1, -0.75)], [0.6, Vector3(0.01, 0.03, 0.03), Vector3(0.2, 0.0, -0.55)], [0.7, Vector3(-0.02, 0.03, 0.05), Vector3(0.35, 0.05, -0.2)], [0.74, Vector3(0.01, 0.02, 0.05), Vector3(0.3, -0.08, 0.05)], [0.78, Vector3(-0.015, 0.03, 0.05), Vector3(0.33, 0.06, -0.1)], [0.82, Vector3(0.01, 0.02, 0.04), Vector3(0.25, -0.05, 0.05)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3.ZERO, Vector3.ZERO], [0.21, Vector3(-0.09, 0.0, 0), Vector3.ZERO], [0.22, Vector3(-0.2, -0.6, 0.1), Vector3.ZERO], [0.44, Vector3(-0.14, -0.05, 0.06), Vector3(0, 0.5, 0)], [0.56, Vector3.ZERO, Vector3.ZERO]],
			orb = [[0, Vector3.ZERO, Vector3.ZERO], [0.6, Vector3.ZERO, Vector3.ZERO], [1, Vector3.ZERO, Vector3(0, 12.57, 0)]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3(-0.07, 0.02, 0.15), Vector3(0, 0, 0.35)], [0.22, Vector3(-0.17, 0.02, 0.15), Vector3(0, 0, 0.5)], [0.33, Vector3(-0.3, -0.5, 0.3), Vector3.ZERO], [0.44, Vector3(-0.21, -0.03, 0.21), Vector3(0, 0, 0.4)], [0.57, Vector3(-0.07, 0.02, 0.15), Vector3(0, 0, 0.35)], [0.66, Vector3(-0.08, 0.0, 0.12), Vector3(0, 0, 0.3)], [0.85, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.14, "", "clack", 1.3, -3], [0.21, "drop", "mag_out", 1.2], [0.56, "seat", "mag_in", 1.2], [0.7, "rack", "cell", 1.13, 0]],
	},
	gravity = {
		pivots = {core = Vector3(0, 0, -0.22), prong0 = Vector3(-0.06, 0.035, -0.08), prong1 = Vector3(0.06, 0.035, -0.08), prong2 = Vector3(0, -0.065, -0.08)}, grip = Vector3(0, -0.13, 0.13), fore = Vector3(0, -0.075, -0.02),
		parts = [
			["k", Vector3(0.049, 0.03, 0.07), Vector3(0, -0.068, 0.12)], ["d", Vector3(0.0135, 0.056, 0.009), Vector3(0, -0.0825, 0.0605)], ["s", Vector3(0.166, 0.036, 0.03), Vector3(0, 0.054, -0.086)], ["s", Vector3(0.044, 0.05, 0.026), Vector3(0, -0.078, -0.083)], # the grip meets the body, the front of the trigger guard, and what the claws hang on
			["t", Vector3(0.12, 0.12, 0.24), Vector3(0, 0, 0.05)], ["d", Vector3(0.126, 0.06, 0.05), Vector3(0, 0, 0.12)], ["d", Vector3(0.06, 0.126, 0.05), Vector3(0, 0, 0.12)], ["s", Vector3(0.13, 0.08, 0.024), Vector3(0, 0, -0.07)], ["s", Vector3(0.08, 0.13, 0.023), Vector3(0, 0, -0.07)], ["g", Vector3(0.123, 0.01, 0.13), Vector3(0, 0.03, 0.02)], ["g", Vector3(0.123, 0.01, 0.13), Vector3(0, -0.03, 0.02)], ["o", Vector3(0.05, 0.02, 0.05), Vector3(0, 0.066, 0.02)],
			["d", Vector3(0.028, 0.03, 0.17), Vector3(-0.09, 0.05, -0.17), "prong0", Vector3(-0.1, 0.25, 0)], ["o", Vector3(0.022, 0.024, 0.13), Vector3(-0.09, 0.05, -0.31), "prong0", Vector3(0.1, -0.3, 0)], ["o", Vector3(0.014, 0.016, 0.07), Vector3(-0.0545, 0.0495, -0.402), "prong0", Vector3(-0.2, -0.5, 0)],
			["d", Vector3(0.028, 0.03, 0.17), Vector3(0.09, 0.05, -0.17), "prong1", Vector3(-0.1, -0.25, 0)], ["o", Vector3(0.022, 0.024, 0.13), Vector3(0.09, 0.05, -0.31), "prong1", Vector3(0.1, 0.3, 0)], ["o", Vector3(0.014, 0.016, 0.07), Vector3(0.0545, 0.0495, -0.402), "prong1", Vector3(-0.2, 0.5, 0)],
			["d", Vector3(0.03, 0.028, 0.17), Vector3(0, -0.1, -0.17), "prong2", Vector3(-0.25, 0, 0)], ["o", Vector3(0.024, 0.022, 0.13), Vector3(0, -0.1, -0.31), "prong2", Vector3(0.3, 0, 0)], ["o", Vector3(0.016, 0.014, 0.07), Vector3(0, -0.064, -0.4025), "prong2", Vector3(0.5, 0, 0)],
			["g", Vector3(0.07, 0.07, 0.07), Vector3(0, 0, -0.22), "core", Vector3(0.6, 0.78, 0)], ["k", Vector3(0.045, 0.1, 0.02), Vector3(0, 0, -0.22), "core", Vector3(0, 0, 0.4)],
			["k", Vector3(0.046, 0.14, 0.064), Vector3(0, -0.135, 0.135), "", Vector3(-0.25, 0, 0)], ["c", Vector3(0.05, 0.06, 0.068), Vector3(0, -0.135, 0.137), "", Vector3(-0.25, 0, 0)], ["d", Vector3(0.014, 0.008, 0.06), Vector3(0, -0.105, 0.086)], ["b", Vector3(0.009, 0.04, 0.009), Vector3(0, -0.077, 0.084)]],
		reload = { # the claws open, the hand feeds the claws something, and the claws close
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.15, Vector3(-0.07, 0.03, 0.0), Vector3(0.35, 0.4, 0.1)], [0.45, Vector3(-0.07, 0.02, 0.01), Vector3(0.3, 0.45, 0.15)], [0.58, Vector3(-0.06, 0.03, 0.05), Vector3(0.4, 0.4, 0.05)], [0.66, Vector3(-0.05, 0.0, -0.02), Vector3(0.1, 0.3, 0.2)], [0.72, Vector3(-0.04, 0.03, 0.02), Vector3(0.25, 0.2, -0.05)], [1, Vector3.ZERO, Vector3.ZERO]],
			prong0 = [[0, Vector3.ZERO, Vector3.ZERO], [0.18, Vector3.ZERO, Vector3(0.3, 0.6, 0)], [0.56, Vector3.ZERO, Vector3(0.35, 0.65, 0)], [0.64, Vector3.ZERO, Vector3(-0.08, -0.12, 0)], [0.72, Vector3.ZERO, Vector3.ZERO]],
			prong1 = [[0, Vector3.ZERO, Vector3.ZERO], [0.18, Vector3.ZERO, Vector3(0.3, -0.6, 0)], [0.56, Vector3.ZERO, Vector3(0.35, -0.65, 0)], [0.64, Vector3.ZERO, Vector3(-0.08, 0.12, 0)], [0.72, Vector3.ZERO, Vector3.ZERO]],
			prong2 = [[0, Vector3.ZERO, Vector3.ZERO], [0.18, Vector3.ZERO, Vector3(-0.6, 0, 0)], [0.56, Vector3.ZERO, Vector3(-0.65, 0, 0)], [0.64, Vector3.ZERO, Vector3(0.12, 0, 0)], [0.72, Vector3.ZERO, Vector3.ZERO]],
			core = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(0, 0, 0.12), Vector3(2, 1, 0)], [0.28, Vector3(-0.2, -0.5, -0.1), Vector3.ZERO], [0.45, Vector3(-0.08, -0.04, -0.2), Vector3(1, 2, 0)], [0.56, Vector3.ZERO, Vector3(3, 4, 0)], [1, Vector3.ZERO, Vector3(6.28, 12.57, 0)]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.2, Vector3(-0.2, -0.45, 0), Vector3.ZERO], [0.3, Vector3(-0.2, -0.4, -0.2), Vector3.ZERO], [0.45, Vector3(-0.08, -0.02, -0.4), Vector3(0, 0.3, 0)], [0.56, Vector3(-0.02, 0.01, -0.22), Vector3(0, 0.3, 0)], [0.62, Vector3(-0.14, -0.08, -0.3), Vector3.ZERO], [0.85, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.1, "", "clack", 0.7, -2], [0.45, "", "cell", 0.63, -2], [0.57, "seat", "mag_in", 0.7], [0.65, "rack", "clack", 0.65, 1]],
	},
	glutton = { # a living gun (glutton.gd): a stomach behind ribs, a snout with teeth, an eye, and a spine on top
		pivots = {jaw = Vector3(0, -0.03, -0.215), tongue = Vector3(0, -0.036, -0.245), eye = Vector3(-0.062, 0.09, -0.128), lid = Vector3(-0.062, 0.09, -0.128), belly = Vector3(0, -0.004, -0.02)}, grip = Vector3(0, -0.11, 0.105), fore = Vector3(0, -0.075, -0.14),
		parts = [
			["h", Vector3(0.112, 0.108, 0.2), Vector3(0, -0.004, -0.02), "belly", Vector3.ZERO, ["round", ["x", 3, 3, "v..v./.v..v/..v..", 3, 6]]], ["h", Vector3(0.092, 0.12, 0.15), Vector3(0, -0.006, -0.02), "belly", Vector3.ZERO, ["round"]], ["h", Vector3(0.13, 0.084, 0.13), Vector3(0, -0.008, -0.015), "belly", Vector3.ZERO, ["round", ["x", 2, 2, "v.v/.v."]]], ["h", Vector3(0.084, 0.088, 0.226), Vector3(0, -0.008, -0.018), "belly", Vector3.ZERO, ["round"]], # the stomach, with veins
			["h", Vector3(0.076, 0.088, 0.335), Vector3(0, 0.005, -0.043)], ["h", Vector3(0.084, 0.082, 0.1), Vector3(0, 0, -0.19), "", Vector3.ZERO, ["round"]], # the flesh that everything grows on, and the neck
			["o", Vector3(0.03, 0.026, 0.026), Vector3(0, 0.058, 0.115)], ["o", Vector3(0.03, 0.026, 0.026), Vector3(0, 0.058, 0.075)], ["o", Vector3(0.03, 0.026, 0.026), Vector3(0, 0.058, 0.035)], ["o", Vector3(0.03, 0.026, 0.026), Vector3(0, 0.058, -0.005)], ["o", Vector3(0.03, 0.026, 0.026), Vector3(0, 0.058, -0.045)], ["o", Vector3(0.03, 0.026, 0.026), Vector3(0, 0.058, -0.085)], ["o", Vector3(0.03, 0.026, 0.026), Vector3(0, 0.058, -0.125)], ["o", Vector3(0.03, 0.026, 0.026), Vector3(0, 0.058, -0.165)], # the spine
			["o", Vector3(0.012, 0.018, 0.014), Vector3(0, 0.074, 0.115), "", Vector3(-0.4, 0, 0)], ["o", Vector3(0.012, 0.018, 0.014), Vector3(0, 0.074, 0.075), "", Vector3(-0.4, 0, 0)], ["o", Vector3(0.012, 0.018, 0.014), Vector3(0, 0.074, 0.035), "", Vector3(-0.4, 0, 0)], ["o", Vector3(0.012, 0.018, 0.014), Vector3(0, 0.074, -0.005), "", Vector3(-0.4, 0, 0)],
			["o", Vector3(0.012, 0.02, 0.016), Vector3(-0.03, 0.054, 0.045), "", Vector3(0, 0, 0.5)], ["o", Vector3(0.012, 0.02, 0.016), Vector3(0.03, 0.054, 0.045), "", Vector3(0, 0, -0.5)], ["o", Vector3(0.0095, 0.09, 0.016), Vector3(-0.0655, 0.006, 0.045)], ["o", Vector3(0.0095, 0.09, 0.016), Vector3(0.0655, 0.006, 0.045)], ["o", Vector3(0.04, 0.0095, 0.016), Vector3(-0.049, -0.043, 0.045), "", Vector3(0, 0, -0.35)], ["o", Vector3(0.04, 0.0095, 0.016), Vector3(0.049, -0.043, 0.045), "", Vector3(0, 0, 0.35)], ["o", Vector3(0.036, 0.0095, 0.016), Vector3(-0.051, 0.052, 0.045), "", Vector3(0, 0, 0.3)], ["o", Vector3(0.036, 0.0095, 0.016), Vector3(0.051, 0.052, 0.045), "", Vector3(0, 0, -0.3)], # ribs around the stomach
			["o", Vector3(0.012, 0.02, 0.016), Vector3(-0.03, 0.054, -0.015), "", Vector3(0, 0, 0.5)], ["o", Vector3(0.012, 0.02, 0.016), Vector3(0.03, 0.054, -0.015), "", Vector3(0, 0, -0.5)], ["o", Vector3(0.0095, 0.09, 0.016), Vector3(-0.0655, 0.006, -0.015)], ["o", Vector3(0.0095, 0.09, 0.016), Vector3(0.0655, 0.006, -0.015)], ["o", Vector3(0.04, 0.0095, 0.016), Vector3(-0.049, -0.043, -0.015), "", Vector3(0, 0, -0.35)], ["o", Vector3(0.04, 0.0095, 0.016), Vector3(0.049, -0.043, -0.015), "", Vector3(0, 0, 0.35)], ["o", Vector3(0.036, 0.0095, 0.016), Vector3(-0.051, 0.052, -0.015), "", Vector3(0, 0, 0.3)], ["o", Vector3(0.036, 0.0095, 0.016), Vector3(0.051, 0.052, -0.015), "", Vector3(0, 0, -0.3)],
			["o", Vector3(0.012, 0.02, 0.016), Vector3(-0.03, 0.054, -0.075), "", Vector3(0, 0, 0.5)], ["o", Vector3(0.012, 0.02, 0.016), Vector3(0.03, 0.054, -0.075), "", Vector3(0, 0, -0.5)], ["o", Vector3(0.0095, 0.09, 0.016), Vector3(-0.0655, 0.006, -0.075)], ["o", Vector3(0.0095, 0.09, 0.016), Vector3(0.0655, 0.006, -0.075)], ["o", Vector3(0.04, 0.0095, 0.016), Vector3(-0.049, -0.043, -0.075), "", Vector3(0, 0, -0.35)], ["o", Vector3(0.04, 0.0095, 0.016), Vector3(0.049, -0.043, -0.075), "", Vector3(0, 0, 0.35)], ["o", Vector3(0.036, 0.0095, 0.016), Vector3(-0.051, 0.052, -0.075), "", Vector3(0, 0, 0.3)], ["o", Vector3(0.036, 0.0095, 0.016), Vector3(0.051, 0.052, -0.075), "", Vector3(0, 0, -0.3)],
			["o", Vector3(0.074, 0.062, 0.036), Vector3(0, 0, 0.122), "", Vector3.ZERO, [["b", 1, 1, "#.....#/.##.##./...#.../.##.##."]]], ["o", Vector3(0.04, 0.036, 0.03), Vector3(0, 0, 0.15)], ["o", Vector3(0.026, 0.022, 0.026), Vector3(0, -0.008, 0.174)], # the end of the spine
			["h", Vector3(0.092, 0.04, 0.165), Vector3(0, 0.022, -0.318), "", Vector3.ZERO, ["round", ["t", 2, 2, "..v../.v.v./..v..", 2, Vector2i(0, 7)]]], ["h", Vector3(0.07, 0.03, 0.05), Vector3(0, 0.036, -0.375), "", Vector3.ZERO, ["round", ["f", 1, 1, "%..%"]]], ["v", Vector3(0.086, 0.014, 0.156), Vector3(0, -0.003, -0.319)], # the snout with two holes, and the gums
			["o", Vector3(0.0115, 0.022, 0.0115), Vector3(-0.0395, -0.018, -0.262)], ["o", Vector3(0.0115, 0.03, 0.0115), Vector3(-0.0395, -0.022, -0.291)], ["o", Vector3(0.0115, 0.022, 0.0115), Vector3(-0.0395, -0.018, -0.32)], ["o", Vector3(0.0115, 0.03, 0.0115), Vector3(-0.0395, -0.022, -0.349)], ["o", Vector3(0.0115, 0.022, 0.0115), Vector3(-0.0395, -0.018, -0.378)], ["o", Vector3(0.0115, 0.022, 0.0115), Vector3(0.0395, -0.018, -0.262)], ["o", Vector3(0.0115, 0.03, 0.0115), Vector3(0.0395, -0.022, -0.291)], ["o", Vector3(0.0115, 0.022, 0.0115), Vector3(0.0395, -0.018, -0.32)], ["o", Vector3(0.0115, 0.03, 0.0115), Vector3(0.0395, -0.022, -0.349)], ["o", Vector3(0.0115, 0.022, 0.0115), Vector3(0.0395, -0.018, -0.378)],
			["o", Vector3(0.012, 0.034, 0.012), Vector3(-0.026, -0.024, -0.3935)], ["o", Vector3(0.012, 0.02, 0.012), Vector3(-0.009, -0.017, -0.3935)], ["o", Vector3(0.012, 0.02, 0.012), Vector3(0.009, -0.017, -0.3935)], ["o", Vector3(0.012, 0.034, 0.012), Vector3(0.026, -0.024, -0.3935)], # the front teeth
			["h", Vector3(0.084, 0.026, 0.17), Vector3(0, -0.062, -0.305), "jaw", Vector3.ZERO, ["round"]], ["v", Vector3(0.076, 0.012, 0.16), Vector3(0, -0.046, -0.306), "jaw"], ["h", Vector3(0.03, 0.05, 0.04), Vector3(-0.034, -0.036, -0.226), "jaw"], ["h", Vector3(0.03, 0.05, 0.04), Vector3(0.034, -0.036, -0.226), "jaw"],
			["o", Vector3(0.0115, 0.03, 0.0115), Vector3(-0.035, -0.031, -0.276), "jaw"], ["o", Vector3(0.0115, 0.024, 0.0115), Vector3(-0.035, -0.034, -0.305), "jaw"], ["o", Vector3(0.0115, 0.03, 0.0115), Vector3(-0.035, -0.031, -0.334), "jaw"], ["o", Vector3(0.0115, 0.024, 0.0115), Vector3(-0.035, -0.034, -0.363), "jaw"], ["o", Vector3(0.0115, 0.03, 0.0115), Vector3(0.035, -0.031, -0.276), "jaw"], ["o", Vector3(0.0115, 0.024, 0.0115), Vector3(0.035, -0.034, -0.305), "jaw"], ["o", Vector3(0.0115, 0.03, 0.0115), Vector3(0.035, -0.031, -0.334), "jaw"], ["o", Vector3(0.0115, 0.024, 0.0115), Vector3(0.035, -0.034, -0.363), "jaw"], ["o", Vector3(0.012, 0.026, 0.012), Vector3(-0.018, -0.033, -0.382), "jaw"], ["o", Vector3(0.012, 0.026, 0.012), Vector3(0, -0.033, -0.382), "jaw"], ["o", Vector3(0.012, 0.026, 0.012), Vector3(0.018, -0.033, -0.382), "jaw"],
			["v", Vector3(0.036, 0.012, 0.13), Vector3(0, -0.036, -0.3), "tongue", Vector3.ZERO, ["round"]], ["v", Vector3(0.026, 0.0095, 0.03), Vector3(0, -0.036, -0.37), "tongue"], ["k", Vector3(0.05, 0.03, 0.012), Vector3(0, -0.022, -0.246)], ["g", Vector3(0.03, 0.018, 0.012), Vector3(0, -0.022, -0.252)], # the tongue, and the throat with a glow far down
			["h", Vector3(0.046, 0.05, 0.046), Vector3(-0.052, 0.05, -0.128), "", Vector3.ZERO, ["round"]], ["h", Vector3(0.03, 0.03, 0.05), Vector3(-0.034, 0.036, -0.17)], ["p", Vector3(0.05, 0.05, 0.05), Vector3(-0.062, 0.09, -0.128), "eye", Vector3.ZERO, ["round", ["l", 0, 1, "v...v/..v../.v..."], ["x", 1, 3, "v"]]], ["g", Vector3(0.03, 0.03, 0.0095), Vector3(-0.062, 0.09, -0.1545), "eye"], ["k", Vector3(0.0115, 0.022, 0.0095), Vector3(-0.062, 0.09, -0.1595), "eye"], ["h", Vector3(0.058, 0.02, 0.058), Vector3(-0.062, 0.112, -0.128), "lid", Vector3.ZERO, ["round"]], # the eye on a stalk, on the side of the player and over the ribs
			["v", Vector3(0.044, 0.038, 0.06), Vector3(0, -0.004, -0.18), "mag", Vector3.ZERO, ["round"]], ["o", Vector3(0.016, 0.016, 0.075), Vector3(0, 0, -0.18), "mag"], # meat with a bone in the meat. Inside the neck, until the hand brings the next piece
			["o", Vector3(0.046, 0.024, 0.066), Vector3(0, -0.044, 0.088)], ["o", Vector3(0.042, 0.14, 0.058), Vector3(0, -0.11, 0.105), "", Vector3(-0.3, 0, 0)], ["c", Vector3(0.05, 0.075, 0.064), Vector3(0, -0.115, 0.107), "", Vector3(-0.3, 0, 0), ["round"]], ["o", Vector3(0.056, 0.022, 0.07), Vector3(0, -0.182, 0.128), "", Vector3(-0.3, 0, 0)], # the grip is a bone in a rag
			["o", Vector3(0.012, 0.036, 0.012), Vector3(0, -0.066, 0.04), "", Vector3(0.3, 0, 0)], ["v", Vector3(0.012, 0.0095, 0.08), Vector3(0, -0.093, 0.036)], ["v", Vector3(0.0105, 0.055, 0.0095), Vector3(0, -0.069, -0.004)], # the trigger is a tooth
			["c", Vector3(0.09, 0.086, 0.022), Vector3(0, 0, -0.15), "", Vector3.ZERO, ["round"]], ["o", Vector3(0.05, 0.036, 0.1), Vector3(0, -0.058, -0.14), "", Vector3.ZERO, ["round"]]], # where the left hand holds the neck
		reload = { # the left hand holds a piece of meat before the snout, and the gun takes the meat out of the glove. Two bites, and all of the meat goes down
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3(-0.06, 0.03, 0.03), Vector3(0.3, 0.35, 0.12)], [0.4, Vector3(-0.06, 0.02, 0.04), Vector3(0.22, 0.42, 0.18)], [0.5, Vector3(-0.07, 0.03, -0.05), Vector3(0.3, 0.45, 0.1)], [0.58, Vector3(-0.05, 0.05, 0.04), Vector3(0.5, 0.3, -0.12)], [0.7, Vector3(-0.05, 0.03, 0.03), Vector3(0.36, 0.3, 0.2)], [0.84, Vector3(-0.03, 0.04, 0.03), Vector3(0.6, 0.15, 0.0)], [1, Vector3.ZERO, Vector3.ZERO]],
			jaw = [[0, Vector3.ZERO, Vector3.ZERO], [0.2, Vector3.ZERO, Vector3(-0.15, 0, 0)], [0.44, Vector3.ZERO, Vector3(-0.8, 0, 0)], [0.52, Vector3.ZERO, Vector3.ZERO], [0.6, Vector3.ZERO, Vector3(-0.45, 0, 0)], [0.66, Vector3.ZERO, Vector3.ZERO], [0.73, Vector3.ZERO, Vector3(-0.3, 0, 0)], [0.78, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.04, Vector3(-0.2, -0.6, 0.1), Vector3.ZERO], [0.24, Vector3(-0.22, -0.5, -0.1), Vector3(0.4, 0.6, 0)], [0.4, Vector3(-0.06, -0.05, -0.3), Vector3(0.3, 0.5, 0.2)], [0.5, Vector3(-0.02, -0.03, -0.17), Vector3(0.1, 0.2, 0)], [0.66, Vector3(0, -0.016, -0.09), Vector3(0.4, 0, 0)], [0.8, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(-0.12, -0.3, 0.12), Vector3(0.2, 0, 0)], [0.24, Vector3(-0.22, -0.47, 0.0), Vector3(0.2, 0, 0)], [0.4, Vector3(-0.06, -0.03, -0.31), Vector3(0.1, 0.3, 0)], [0.49, Vector3(-0.04, -0.02, -0.2), Vector3(0.1, 0.3, 0)], [0.55, Vector3(-0.2, -0.12, -0.1), Vector3(0, 0.2, 0.4)], [0.8, Vector3(-0.08, -0.06, 0.03), Vector3.ZERO], [0.9, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.12, "", "pocket_meat", 1.1, -3], [0.51, "chomp", "snout_snap", 1.0], [0.65, "chomp", "snout_snap", 1.12, -3], [0.8, "gulps"]],
	},
	bone = { # the bare frame of the bone gun: two forearm bones, a stump and a handle. Barrel, ribs, jaw, skull and arm come from the dead (bones.gd)
		pivots = {jaw = Vector3(0, -0.05, 0.07), hammer = Vector3(0, 0.03, 0.085)}, grip = Vector3(0, -0.11, 0.105), fore = Vector3(0, -0.03, -0.15),
		parts = [
			["o", Vector3(0.027, 0.027, 0.26), Vector3(-0.0145, 0.012, -0.03), "", Vector3.ZERO, ["round"]], ["o", Vector3(0.023, 0.023, 0.25), Vector3(0.0165, 0.006, -0.028), "", Vector3.ZERO, ["round"]], # two bones of a forearm
			["o", Vector3(0.068, 0.046, 0.036), Vector3(0, 0.008, -0.152), "", Vector3.ZERO, ["round"]], ["o", Vector3(0.05, 0.056, 0.024), Vector3(0, 0.008, -0.13)], # the wrist, which every barrel sits on
			["v", Vector3(0.064, 0.054, 0.036), Vector3(0, 0.004, 0.112), "", Vector3.ZERO, ["round"]], ["c", Vector3(0.072, 0.062, 0.03), Vector3(0, 0.004, 0.078), "", Vector3.ZERO, ["round"]], ["c", Vector3(0.066, 0.056, 0.016), Vector3(0, 0.006, 0.05), "", Vector3.ZERO, ["round"]], # the stump, in a rag
			["o", Vector3(0.03, 0.03, 0.13), Vector3(0, 0.012, -0.228), "", Vector3.ZERO, ["round", ["f", 1, 1, "%"]]], # a single finger bone for a barrel, until the player finds a better bone
			["v", Vector3(0.036, 0.05, 0.05), Vector3(0, -0.028, -0.05), "mag", Vector3.ZERO, ["round"]], ["c", Vector3(0.042, 0.012, 0.056), Vector3(0, -0.02, -0.05), "mag"], ["o", Vector3(0.014, 0.024, 0.014), Vector3(-0.008, -0.056, -0.05), "mag", Vector3(0.3, 0, 0.2)], # a pouch of teeth
			["o", Vector3(0.012, 0.054, 0.012), Vector3(0, -0.044, 0.044), "jaw", Vector3(0.3, 0, 0)], ["v", Vector3(0.012, 0.0095, 0.08), Vector3(0, -0.084, 0.036)], ["v", Vector3(0.0105, 0.07, 0.0095), Vector3(0, -0.051, -0.004)], # a tooth for a trigger
			["o", Vector3(0.016, 0.044, 0.018), Vector3(0, 0.046, 0.094), "hammer", Vector3(-0.3, 0, 0)], ["o", Vector3(0.0145, 0.014, 0.024), Vector3(0, 0.066, 0.106), "hammer"], # a claw for a hammer
			["o", Vector3(0.044, 0.024, 0.06), Vector3(0, -0.028, 0.088)], ["o", Vector3(0.04, 0.146, 0.056), Vector3(0, -0.1, 0.105), "", Vector3(-0.3, 0, 0)], ["c", Vector3(0.048, 0.07, 0.062), Vector3(0, -0.112, 0.109), "", Vector3(-0.3, 0, 0), ["round"]], ["o", Vector3(0.054, 0.022, 0.068), Vector3(0, -0.176, 0.128), "", Vector3(-0.3, 0, 0)]], # the handle
		reload = { # the left hand tears the ribs out, stuffs a fist full of teeth in, and slams the ribs home
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3(-0.05, 0.05, 0.03), Vector3(0.35, 0.35, 0.45)], [0.24, Vector3(-0.04, 0.04, 0.05), Vector3(0.3, 0.45, 0.6)], [0.5, Vector3(-0.05, 0.03, 0.04), Vector3(0.36, 0.4, 0.5)], [0.62, Vector3(-0.05, 0.1, 0.02), Vector3(0.55, 0.35, 0.35)], [0.76, Vector3(-0.03, 0.02, 0.05), Vector3(0.2, 0.15, -0.25)], [0.86, Vector3(-0.02, 0.03, 0.0), Vector3(0.3, 0.1, 0.0)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3.ZERO, Vector3.ZERO], [0.24, Vector3(-0.05, -0.2, 0.05), Vector3(0.3, 0, -0.4)], [0.36, Vector3(-0.12, -0.42, 0.12), Vector3(0.7, 0.3, -0.6)], [0.48, Vector3(-0.08, -0.26, 0.06), Vector3(0.3, 0, -0.2)], [0.6, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.13, Vector3(0, -0.07, 0.1), Vector3(0.3, 0, 0)], [0.24, Vector3(-0.05, -0.27, 0.15), Vector3(0.3, 0, -0.3)], [0.36, Vector3(-0.12, -0.49, 0.22), Vector3(0.3, 0, -0.3)], [0.48, Vector3(-0.08, -0.33, 0.16), Vector3(0.3, 0, 0)], [0.6, Vector3(0, -0.07, 0.1), Vector3(0.3, 0, 0)], [0.74, Vector3(-0.05, 0.05, 0.2), Vector3(0, 0, 0.4)], [0.9, Vector3.ZERO, Vector3.ZERO]],
			hammer = [[0, Vector3.ZERO, Vector3.ZERO], [0.74, Vector3.ZERO, Vector3.ZERO], [0.82, Vector3.ZERO, Vector3(0.7, 0, 0)], [0.86, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.15, "", "ribs_open"], [0.4, "", "teeth_pour"], [0.6, "seat", "teeth_seat"], [0.84, "rack", "ribs_shut"]],
	},
	scythe = {
		hands = ["shaft", "shaft", "shaft"], grip = Vector3(0, 0, 0.32), fore = Vector3(0, 0, -0.12),
		parts = [
			["w", Vector3(0.036, 0.036, 0.5), Vector3(0, 0, 0.2)], ["w", Vector3(0.033, 0.033, 0.5), Vector3(0.004, 0.003, -0.28)], ["w", Vector3(0.037, 0.035, 0.52), Vector3(0, 0, -0.77)], ["w", Vector3(0.12, 0.03, 0.03), Vector3(0.06, 0, 0.1)], ["w", Vector3(0.03, 0.036, 0.036), Vector3(0.12, 0.008, 0.1)],
			["c", Vector3(0.043, 0.043, 0.12), Vector3(0, 0, 0.3)], ["c", Vector3(0.041, 0.041, 0.03), Vector3(0.003, 0.002, -0.06)], ["c", Vector3(0.041, 0.041, 0.09), Vector3(0.003, 0.002, -0.14)], ["b", Vector3(0.044, 0.044, 0.02), Vector3(0, 0, 0.455)], ["b", Vector3(0.043, 0.042, 0.016), Vector3(0, 0, -0.5)], ["b", Vector3(0.043, 0.042, 0.016), Vector3(0, 0, -0.9)],
			["d", Vector3(0.064, 0.054, 0.12), Vector3(0, 0, -1.02)], ["o", Vector3(0.075, 0.07, 0.07), Vector3(0.012, 0.012, -1.002)], ["o", Vector3(0.05, 0.03, 0.05), Vector3(0.012, -0.025, -0.965)], ["k", Vector3(0.018, 0.018, 0.012), Vector3(-0.006, 0.02, -0.962)], ["k", Vector3(0.018, 0.018, 0.012), Vector3(0.03, 0.02, -0.962)],
			# The blade: short blocks, each turned a little further than the block before, and narrower, down to a point. The bright edge and the light on the edge go along the same bend
			["d", Vector3(0.0752, 0.0233, 0.1328), Vector3(-0.0167, 0, -1.031), "", Vector3(0, -0.2449, 0)], ["d", Vector3(0.0743, 0.0226, 0.1262), Vector3(-0.0811, 0, -1.04), "", Vector3(0, -0.1612, 0)], ["d", Vector3(0.0735, 0.0219, 0.1194), Vector3(-0.1465, 0, -1.0431), "", Vector3(0, -0.0672, 0)], ["d", Vector3(0.0726, 0.0212, 0.1123), Vector3(-0.212, 0, -1.0398), "", Vector3(0, 0.0328, 0)], ["d", Vector3(0.0716, 0.0205, 0.1049), Vector3(-0.2768, 0, -1.0296), "", Vector3(0, 0.1373, 0)], ["d", Vector3(0.0707, 0.0199, 0.0972), Vector3(-0.3398, 0, -1.0125), "", Vector3(0, 0.2454, 0)], ["d", Vector3(0.0697, 0.0192, 0.0891), Vector3(-0.4002, 0, -0.9886), "", Vector3(0, 0.3564, 0)],
			["d", Vector3(0.0686, 0.0185, 0.0805), Vector3(-0.4571, 0, -0.958), "", Vector3(0, 0.4701, 0)], ["d", Vector3(0.0675, 0.0178, 0.0713), Vector3(-0.5095, 0, -0.921), "", Vector3(0, 0.5861, 0)], ["d", Vector3(0.0663, 0.0172, 0.0615), Vector3(-0.5566, 0, -0.8782), "", Vector3(0, 0.7041, 0)], ["d", Vector3(0.0649, 0.0165, 0.0506), Vector3(-0.5975, 0, -0.8302), "", Vector3(0, 0.8241, 0)], ["d", Vector3(0.0635, 0.0158, 0.0384), Vector3(-0.6313, 0, -0.7778), "", Vector3(0, 0.9458, 0)], ["d", Vector3(0.0617, 0.0151, 0.0239), Vector3(-0.6571, 0, -0.7218), "", Vector3(0, 1.069, 0)],
			["s", Vector3(0.0609, 0.0127, 0.0245), Vector3(-0.0344, 0, -0.96), "", Vector3(0, -0.2449, 0)], ["s", Vector3(0.0609, 0.0125, 0.0246), Vector3(-0.0921, 0, -0.9719), "", Vector3(0, -0.1612, 0)], ["s", Vector3(0.0609, 0.0123, 0.0247), Vector3(-0.1508, 0, -0.9785), "", Vector3(0, -0.0672, 0)], ["s", Vector3(0.0609, 0.012, 0.0249), Vector3(-0.2101, 0, -0.9795), "", Vector3(0, 0.0328, 0)], ["s", Vector3(0.0609, 0.0118, 0.0251), Vector3(-0.2691, 0, -0.9743), "", Vector3(0, 0.1373, 0)], ["s", Vector3(0.0609, 0.0116, 0.0254), Vector3(-0.3273, 0, -0.9629), "", Vector3(0, 0.2454, 0)], ["s", Vector3(0.0609, 0.0114, 0.0258), Vector3(-0.384, 0, -0.9451), "", Vector3(0, 0.3564, 0)], ["s", Vector3(0.0609, 0.0112, 0.0262), Vector3(-0.4383, 0, -0.921), "", Vector3(0, 0.4701, 0)],
			["s", Vector3(0.0609, 0.011, 0.0267), Vector3(-0.4895, 0, -0.8909), "", Vector3(0, 0.5861, 0)], ["s", Vector3(0.0609, 0.0108, 0.0273), Vector3(-0.5368, 0, -0.8549), "", Vector3(0, 0.7041, 0)], ["s", Vector3(0.0609, 0.0106, 0.0279), Vector3(-0.5795, 0, -0.8136), "", Vector3(0, 0.8241, 0)], ["s", Vector3(0.0609, 0.0103, 0.0285), Vector3(-0.6169, 0, -0.7674), "", Vector3(0, 0.9458, 0)], ["s", Vector3(0.0609, 0.0101, 0.0293), Vector3(-0.6483, 0, -0.717), "", Vector3(0, 1.069, 0)], ["s", Vector3(0.0316, 0.01, 0.0228), Vector3(-0.665, 0, -0.6757), "", Vector3(0, 1.1624, 0)], ["s", Vector3(0.0301, 0.0099, 0.0099), Vector3(-0.6694, 0, -0.6459), "", Vector3(0, 1.2252, 0)],
			["g", Vector3(0.0584, 0.0147, 0.0115), Vector3(-0.0383, 0, -0.9445), "", Vector3(0, -0.2449, 0)], ["g", Vector3(0.0584, 0.0144, 0.0114), Vector3(-0.0947, 0, -0.9561), "", Vector3(0, -0.1612, 0)], ["g", Vector3(0.0584, 0.0141, 0.0113), Vector3(-0.1519, 0, -0.9626), "", Vector3(0, -0.0672, 0)], ["g", Vector3(0.0584, 0.0138, 0.0111), Vector3(-0.2095, 0, -0.9635), "", Vector3(0, 0.0328, 0)], ["g", Vector3(0.0583, 0.0135, 0.0109), Vector3(-0.2669, 0, -0.9585), "", Vector3(0, 0.1373, 0)], ["g", Vector3(0.0583, 0.0132, 0.0106), Vector3(-0.3235, 0, -0.9474), "", Vector3(0, 0.2454, 0)], ["g", Vector3(0.0583, 0.0129, 0.0102), Vector3(-0.3784, 0, -0.9301), "", Vector3(0, 0.3564, 0)], ["g", Vector3(0.0582, 0.0127, 0.0098), Vector3(-0.4311, 0, -0.9068), "", Vector3(0, 0.4701, 0)],
			["g", Vector3(0.0582, 0.0124, 0.0093), Vector3(-0.4807, 0, -0.8776), "", Vector3(0, 0.5861, 0)], ["g", Vector3(0.0581, 0.0121, 0.0087), Vector3(-0.5265, 0, -0.8427), "", Vector3(0, 0.7041, 0)], ["g", Vector3(0.058, 0.0118, 0.0081), Vector3(-0.5678, 0, -0.8027), "", Vector3(0, 0.8241, 0)], ["g", Vector3(0.0579, 0.0115, 0.0075), Vector3(-0.6039, 0, -0.758), "", Vector3(0, 0.9458, 0)], ["g", Vector3(0.0579, 0.0112, 0.0067), Vector3(-0.6343, 0, -0.7093), "", Vector3(0, 1.069, 0)], ["g", Vector3(0.0293, 0.011, 0.0061), Vector3(-0.6536, 0, -0.6707), "", Vector3(0, 1.1624, 0)], ["g", Vector3(0.0292, 0.0109, 0.0057), Vector3(-0.664, 0, -0.644), "", Vector3(0, 1.2252, 0)],
			["g", Vector3(0.0115, 0.0266, 0.0575), Vector3(-0.0805, 0, -1.0431), "", Vector3(0, -0.1612, 0)], ["g", Vector3(0.0115, 0.0259, 0.0538), Vector3(-0.1463, 0, -1.0468), "", Vector3(0, -0.0672, 0)], ["g", Vector3(0.0115, 0.0245, 0.046), Vector3(-0.2774, 0, -1.0342), "", Vector3(0, 0.1373, 0)], ["g", Vector3(0.0115, 0.0239, 0.0418), Vector3(-0.341, 0, -1.0175), "", Vector3(0, 0.2454, 0)], ["g", Vector3(0.0115, 0.0225, 0.0329), Vector3(-0.4598, 0, -0.9633), "", Vector3(0, 0.4701, 0)], ["g", Vector3(0.0115, 0.0218, 0.0281), Vector3(-0.5131, 0, -0.9264), "", Vector3(0, 0.5861, 0)]],
	},
	freeze = {
		pivots = {mag = Vector3(0, -0.085, -0.12)}, grip = Vector3(0, -0.12, 0.12), fore = Vector3(0, -0.06, -0.3),
		parts = [
			["k", Vector3(0.049, 0.026, 0.07), Vector3(0, -0.053, 0.112)], ["d", Vector3(0.0135, 0.058, 0.009), Vector3(0, -0.0685, 0.019)], # the grip meets the body, and the front of the trigger guard
			["d", Vector3(0.08, 0.09, 0.26), Vector3(0, 0, 0.03)], ["s", Vector3(0.086, 0.03, 0.2), Vector3(0, 0.02, 0.03)], ["k", Vector3(0.05, 0.016, 0.24), Vector3(0, 0.05, 0.03)], ["d", Vector3(0.05, 0.05, 0.22), Vector3(0, 0.005, -0.2)],
			["s", Vector3(0.066, 0.036, 0.016), Vector3(0, 0.005, -0.16)], ["s", Vector3(0.066, 0.036, 0.016), Vector3(0, 0.005, -0.2)], ["s", Vector3(0.066, 0.036, 0.016), Vector3(0, 0.005, -0.24)], ["k", Vector3(0.076, 0.06, 0.05), Vector3(0, 0.005, -0.33)], ["d", Vector3(0.092, 0.076, 0.04), Vector3(0, 0.005, -0.37)], ["g", Vector3(0.07, 0.054, 0.03), Vector3(0, 0.005, -0.382)],
			["e", Vector3(0.05, 0.02, 0.03), Vector3(0.014, 0.046, -0.36)], ["e", Vector3(0.03, 0.03, 0.03), Vector3(-0.036, 0.034, -0.342)], ["e", Vector3(0.012, 0.05, 0.012), Vector3(0.03, -0.05, -0.37)], ["e", Vector3(0.012, 0.034, 0.012), Vector3(-0.01, -0.043, -0.375)], ["e", Vector3(0.012, 0.044, 0.012), Vector3(-0.034, -0.046, -0.365)],
			["s", Vector3(0.08, 0.05, 0.2), Vector3(0, -0.085, -0.12), "mag"], ["s", Vector3(0.05, 0.08, 0.199), Vector3(0, -0.085, -0.12), "mag"], ["g", Vector3(0.083, 0.02, 0.13), Vector3(0, -0.085, -0.12), "mag"], ["b", Vector3(0.06, 0.06, 0.024), Vector3(0, -0.085, -0.228), "mag"], ["r", Vector3(0.05, 0.016, 0.016), Vector3(0, -0.085, -0.247), "mag"], ["e", Vector3(0.056, 0.014, 0.1), Vector3(0, -0.123, -0.12), "mag"],
			["u", Vector3(0.014, 0.05, 0.014), Vector3(0.036, -0.05, -0.0)], ["u", Vector3(0.014, 0.014, 0.12), Vector3(0.046, -0.03, -0.05)],
			["k", Vector3(0.046, 0.14, 0.064), Vector3(0, -0.12, 0.125), "", Vector3(-0.2, 0, 0)], ["c", Vector3(0.05, 0.05, 0.068), Vector3(0, -0.13, 0.127), "", Vector3(-0.2, 0, 0)], ["d", Vector3(0.014, 0.008, 0.08), Vector3(0, -0.092, 0.06)], ["b", Vector3(0.009, 0.04, 0.009), Vector3(0, -0.062, 0.065)]],
		reload = { # unscrews the bottle, steam and all, screws in the next
			gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3(-0.05, 0.05, 0.05), Vector3(0.3, 0.3, -0.6)], [0.3, Vector3(-0.05, 0.05, 0.05), Vector3(0.4, 0.3, -0.7)], [0.5, Vector3(-0.05, 0.03, 0.05), Vector3(0.3, 0.3, -0.6)], [0.75, Vector3(-0.05, 0.05, 0.04), Vector3(0.35, 0.3, -0.5)], [0.85, Vector3(0.0, 0.05, 0.02), Vector3(0.35, 0.0, 0.15)], [1, Vector3.ZERO, Vector3.ZERO]],
			mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3.ZERO, Vector3.ZERO], [0.26, Vector3(0, 0, -0.07), Vector3(0, 0, 4.7)], [0.27, Vector3(-0.1, -0.6, -0.1), Vector3.ZERO], [0.44, Vector3(-0.03, -0.12, -0.14), Vector3(0, 0, -4.7)], [0.54, Vector3(0, 0, -0.07), Vector3(0, 0, -4.7)], [0.74, Vector3.ZERO, Vector3.ZERO]],
			left = [[0, Vector3.ZERO, Vector3.ZERO], [0.1, Vector3(0, -0.08, 0.13), Vector3.ZERO], [0.17, Vector3(0, -0.08, 0.1), Vector3(0, 0, 0.9)], [0.21, Vector3(0, -0.08, 0.08), Vector3(0, 0, -0.5)], [0.27, Vector3(0, -0.09, 0.06), Vector3(0, 0, 0.8)], [0.36, Vector3(-0.2, -0.5, 0.2), Vector3.ZERO], [0.44, Vector3(-0.03, -0.24, 0.02), Vector3.ZERO], [0.54, Vector3(0, -0.09, 0.06), Vector3(0, 0, -0.6)], [0.62, Vector3(0, -0.08, 0.09), Vector3(0, 0, 0.8)], [0.65, Vector3(0, -0.08, 0.1), Vector3(0, 0, -0.5)], [0.74, Vector3(0, -0.08, 0.13), Vector3(0, 0, 0.8)], [0.88, Vector3.ZERO, Vector3.ZERO]]},
		events = [[0.11, "", "valve", 0.9, -2], [0.2, "", "valve", 1.0, -2], [0.265, "drop", "purge", 1.1, -3], [0.55, "seat", "mag_in", 0.9], [0.6, "", "valve", 1.0, -2], [0.75, "rack", "clack", 0.95]],
	},
}

static var forged: Paint # what every gun and glove is made of (forge.gd)
static var clean_forged: Paint

static func paint() -> Paint:
	if not forged:
		forged = Paint.new()
		forged.sets({forged = 1.0, still = 0.0})
	return forged

# The same for what hangs on a wall: never any blood.
static func spotless() -> Paint:
	if not clean_forged:
		clean_forged = Paint.new()
		clean_forged.sets({forged = 1.0, still = 0.0})
	return clean_forged

# Arrays from forge.gd as meshes, and the main thread has no more to do than this.
static func meshes(all: Dictionary) -> Dictionary:
	var made := {}
	for n: String in all:
		made[n] = ArrayMesh.new()
		made[n].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all[n])
		made[n].surface_set_material(0, paint())
	return made

static func shown(mesh: Mesh) -> MeshInstance3D:
	var m := Arena.shown(mesh, paint())
	return m

# The whole gun. Children named after the groups move; "right" and "left" are hands. gun and more: the meshes of the gun's groups and of what's
# fitted to the gun (guns.gd). fitted: the attachment, from fits.gd.
static func model(id: String, gun: Dictionary, more := {}, fitted := {}) -> Node3D:
	var look: Dictionary = MODELS[id]
	var root := Node3D.new()
	var own_pivots: Dictionary = look.get("pivots", {})
	var pivots: Dictionary = own_pivots.merged(fitted.get("pivots", {}), true)
	for n: String in gun.keys() + more.keys().filter(func(n: String) -> bool: return n not in gun):
		if n.begins_with("empty") or n in ["sights", "link"]:
			continue
		var g := Node3D.new()
		g.name = n
		g.position = pivots.get(n, Vector3.ZERO)
		var whole := shown(gun[n] if n in gun else more[n])
		if n in gun and n in more: # inside the gun's own part, so the fitted part goes wherever the gun's part is thrown
			whole.add_child(shown(more[n]))
		if n in gun:
			whole.position = own_pivots.get(n, Vector3.ZERO) - g.position
		g.add_child(whole)
		g.set_meta("rest", g.position)
		root.add_child(g)
	if "link" in gun: # two more arrows, and a chain that hangs from the arrowheads: from here to a metre to the right
		for i in 2:
			var fan: Node3D = root.get_node("mag").duplicate()
			fan.name = "fan%d" % i
			root.add_child(fan)
		var links := Node3D.new()
		links.name = "links"
		links.add_child(shown(gun.link))
		root.add_child(links)
		fan_out(root, 0.12, Vector3.RIGHT)
	for side: int in [1, -1]:
		var hand := Node3D.new()
		hand.name = "right" if side > 0 else "left"
		hand.position = look.grip if side > 0 else look.fore
		for how: Array in grips(id):
			if how[1] == side:
				shape(hand, how[0], side, how[2], how[3]).visible = how[3] == "rest"
		for grip: Node3D in hand.get_children():
			if String(hand.name) in look.get("ways", {}):
				grip.set_meta("way", look.ways[String(hand.name)].normalized())
		hand.set_meta("rest", hand.position)
		root.add_child(hand)
	if look.has("string"):
		for i in 2:
			var half := Node3D.new()
			half.name = "string%d" % i
			half.add_child(Arena.mesh_box(Vector3(0.006, 0.006, 1), Arena.matte(Color("d8d0b4")), Vector3(0, 0, -0.5)))
			root.add_child(half)
		pull(root, id, 0.0 if id == "bow" else 1.0)
	if look.has("swap"): # the new magazine, in your hand
		var fresh: Node3D = root.get_node("mag").duplicate()
		fresh.name = "fresh"
		fresh.hide()
		root.add_child(fresh)
	return root

# How the hands hold the gun: [kind, which hand, around what, and when]
static func grips(id: String) -> Array:
	var look: Dictionary = MODELS[id]
	var kinds: Array = look.get("hands", HANDS)
	var all := [[kinds[0], 1, Vector2(0.026, 0), "rest"], [kinds[1], -1, fit(look.parts, look.fore), "rest"], [kinds[2], -1, Vector2(0.024, 0), "busy"]]
	if kinds.size() > 3:
		all.append([kinds[3], 1, Vector2.ZERO, "busy"])
	return all

# The empty shells or cartridges in a gun, each a separate group, as the empties lie in the gun's "mag".
static func empties_of(id: String) -> Array:
	var lines := []
	var all := []
	for part: Array in MODELS[id].parts:
		if part.size() > 3 and part[3] == "mag": # the parts that lie in one line are one cartridge
			var line := Vector2(part[2].x, part[2].y).snappedf(0.01)
			if line not in lines:
				lines.append(line)
			var one := part.duplicate()
			one[2] = part[2] - MODELS[id].pivots.get("mag", Vector3.ZERO)
			one[3] = "empty%d" % lines.find(line)
			all.append(one)
	return all

# The bow's chain at level II, from here to a metre to the right.
static func links() -> Array:
	var all := []
	for i in 9:
		var u := (i + 0.5) / 9
		var turn := Vector3(PI / 2 * (i & 1), 0, (u * 2 - 1) * 0.9)
		var at := Vector3(u, -0.16 * (1 - pow(u * 2 - 1, 2)), 0)
		for side: int in [-1, 1]:
			all.append(["g", Vector3(0.24, 0.01, 0.01), at + Basis.from_euler(turn) * Vector3(0, side * 0.014, 0), "link", turn])
			all.append(["d", Vector3(0.05, 0.036, 0.011), at + Basis.from_euler(turn) * Vector3(side * 0.1, 0, 0), "link", turn])
	return all

# --- Hands ---
# Plain blocks, big enough to close around what the hands hold. NO FINGERS and no thumbs, ever: the user has said so twice.
# Drawn for the right hand; the left hand is the mirror image.
# "wrist" is where the arm joins and "way" the direction the arm would rather come from: limbs.gd does the arms.

static var gloves := {} # by the glove's name (glove): the mesh of each glove there is

static func glove(kind: String, side: int, round: Vector2) -> String:
	return "glove %s %d %.3f %.3f" % [kind, side, round.x, round.y]

# The glove's arrays, on any thread.
static func sew(kind: String, side: int, round: Vector2) -> Array:
	var s := hand_of(kind, round)
	var parts := [["glove", s[0], s[1] * Vector3(side, 1, 1), "", s[2] * Vector3(1, side, side)]]
	if kind == "open": # the glove's strap
		parts.append(["b", Vector3(0.094, 0.008, 0.03), Vector3(0, 0.019, 0.026)])
	return Forge.build(parts, {}, Color.WHITE, 0).body

# How wide a gun is where the left hand holds the gun, and how far under `at` the gun ends.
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
# other hand. hook, around a string. let_go, the moment the string has left the hand. open, with an empty hand.
# round: half as wide as what the hand holds, and how low that ends.
static func shape(on: Node3D, kind: String, side: int, round := Vector2(0.026, 0), called := "rest") -> Node3D:
	var root := Node3D.new()
	root.name = called
	var name := glove(kind, side, round)
	if name not in gloves:
		gloves[name] = meshes({glove = Gore.alone(sew.bind(kind, side, round))}).glove
	root.add_child(shown(gloves[name]))
	var s := hand_of(kind, round)
	root.set_meta("wrist", s[3] * Vector3(side, 1, 1))
	root.set_meta("way", (s[4] * Vector3(side, 1, 1)).normalized())
	on.add_child(root)
	return root

# How big the hand is, where, how the hand is turned, where the wrist is, and where the arm comes from.
static func hand_of(kind: String, round: Vector2) -> Array:
	var w := round.x
	var y := round.y
	return {
		fist = [Vector3(w * 2 + 0.034, 0.1, 0.092), Vector3(0.002, -0.004, 0.003), Vector3(-0.2, 0, 0), Vector3(0.012, -0.018, 0.078), Vector3(0.36, -0.42, 1)],
		shaft = [Vector3(w * 2 + 0.044, w * 2 + 0.044, 0.092), Vector3(0.004, 0, 0), Vector3.ZERO, Vector3(0.03, 0.012, 0.05), Vector3(0.75, 0.1, 0.65)],
		cup = [Vector3(w * 2 + 0.034, 0.068, 0.092), Vector3(0, y + 0.004, 0), Vector3.ZERO, Vector3(0.008, y - 0.026, 0.07), Vector3(0.42, -0.5, 0.85)],
		support = [Vector3(w * 2 + 0.05, 0.084, 0.1), Vector3(0.016, -0.012, -0.012), Vector3(0, 0.1, 0), Vector3(w + 0.022, -0.02, 0.066), Vector3(0.6, -0.45, 0.75)],
		hook = [Vector3(0.052, 0.088, 0.078), Vector3(0.018, -0.004, 0.032), Vector3(0, 0.15, 0), Vector3(0.046, -0.006, 0.09), Vector3(0.75, 0.32, 0.6)],
		let_go = [Vector3(0.04, 0.094, 0.1), Vector3(0.026, 0.002, 0.014), Vector3(0.2, 0.25, 0), Vector3(0.046, -0.006, 0.09), Vector3(0.75, 0.75, 0.6)],
		open = [Vector3(0.09, 0.036, 0.126), Vector3(0, 0, -0.008), Vector3.ZERO, Vector3(0, 0.01, 0.058), Vector3(0, -0.1, 1)],
	}[kind]

# Which of the hand's shapes shows.
static func grasp(hand: Node3D, busy: bool) -> void:
	if hand.has_node("busy"):
		hand.get_node("busy").visible = busy
		hand.get_node("rest").visible = not busy

# The end the player would hit an enemy with: the middle of whatever sticks out furthest at the back.
static func butt(id: String) -> Vector3:
	var end := Vector3.ZERO
	for part: Array in MODELS[id].parts:
		if part[2].z + part[1].z / 2 > end.z:
			end = Vector3(0, part[2].y, part[2].z + part[1].z / 2)
	return end

# Two fists before the player's eyes, for whatever takes both hands. The right one first.
static func fists(me: CharacterBody3D, at := Vector3(0.3, -0.8, -0.3)) -> void:
	for side: int in [1, -1]:
		var h := Node3D.new()
		shape(h, "fist", side, Vector2(0.018, 0))
		h.position = at * Vector3(side, 1, 1)
		me.camera.add_child(h)
		me.grabbing.append(h)

# Where a part is along the part's track: [moved by, turned by].
static func along(track: Array, t: float) -> Array:
	for i in range(1, track.size()):
		if t <= track[i][0]:
			var a: Array = track[i - 1]
			var b: Array = track[i]
			var u := smoothstep(0, 1, (t - a[0]) / maxf(b[0] - a[0], 0.0001))
			return [a[1].lerp(b[1], u), a[2].lerp(b[2], u)]
	return [track[-1][1], track[-1][2]]

# How far a string is drawn, 0-1: the limbs bend, and the string runs from the tips of the limbs to whatever holds the string.
static func pull(gun: Node3D, id: String, much: float) -> void:
	var string: Dictionary = MODELS[id].string
	var nock: Vector3 = string.rest.lerp(string.back, much)
	for i in 2:
		var limb: Node3D = gun.get_node("limb%d" % i)
		limb.rotation = string.bend * string.limbs[i] * much
		var tip: Vector3 = limb.position + limb.basis * (string.tips[i] - limb.position)
		var half: Node3D = gun.get_node("string%d" % i)
		half.transform = Transform3D(Basis.looking_at(nock - tip, Vector3.UP if id == "crossbow" else Vector3.RIGHT) * Basis.from_scale(Vector3(1, 1, tip.distance_to(nock))), tip)

# Puts the outer two of three arrows beside the middle arrow, this far apart (in radians), and the chain between the arrowheads.
static func fan_out(gun: Node3D, wide: float, up: Vector3, swings := 0.0) -> void:
	var heads := []
	for i in 2:
		var fan: Node3D = gun.get_node("fan%d" % i)
		var turned := Basis(Vector3.RIGHT, (i * 2 - 1) * wide)
		fan.transform = gun.get_node("mag").transform * Transform3D(turned, NOCK - turned * NOCK)
		heads.append(fan.transform * (NOCK + Vector3.FORWARD * 0.76))
	var across: Vector3 = heads[1] - heads[0]
	up = up.rotated(across.normalized(), swings)
	if up.cross(across).length() > 0.01: # or the chain would hang along the line between the heads
		gun.get_node("links").transform = Transform3D(Basis.looking_at(up.cross(across), up) * Basis.from_scale(Vector3(across.length(), 1, 1)), heads[0])

# Moves a gun's parts to a moment of the reload (0-1, or below 0 when the gun isn't reloading). Returns how the whole gun moves.
# tracks: if the gun is reloaded in another way than usual.
static func pose(gun: Node3D, id: String, t: float, tracks: Dictionary = MODELS[id].get("reload", {})) -> Array:
	for g: Node3D in gun.get_children():
		if not g.has_meta("rest"):
			continue
		var by: Array = along(tracks[String(g.name)], t) if t >= 0 and String(g.name) in tracks else [Vector3.ZERO, Vector3.ZERO]
		g.position = g.get_meta("rest") + by[0]
		if g.has_meta("foregrip"): # the hand rests there (extras.gd), and does everything else from where the hand usually is
			g.position = g.get_meta("foregrip").lerp(g.position, smoothstep(0.0, 0.08, by[0].length()))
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

# No hand is free, so each gun is flicked outwards to throw the magazine out, the left gun first, and then both guns are
# pushed down onto fresh magazines at the player's belt.
const FLICK := [0.36, 0.2] # when the right gun is flicked, and the left gun
const SEAT := [0.7, 0.64] # and when the gun's new magazine is in
const PAIR_EVENTS := [[0.2, "fling_left", "fling_mag", 1.15], [0.36, "fling_right", "fling_mag", 1.05], [0.64, "seat", "seat_pair", 1.15], [0.7, "seat", "seat_pair", 1.05], [0.86, "rack", "rack", 1.15]]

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
		[home, Vector3(-0.09, -0.12, 0.03), Vector3(0.2, 0.1, -0.5)], # and down on the magazine
		[home + 0.05, Vector3(-0.07, -0.05, 0.03), Vector3(0.32, 0.1, -0.45)],
		[0.84, Vector3(0, 0.02, 0.02), Vector3(0.14, 0, -0.05)],
		[0.89, Vector3(0, 0.0, 0.05), Vector3(-0.06, 0, 0.03)],
		[1, Vector3.ZERO, Vector3.ZERO]], t)
	gun.position += by[0] * side
	gun.basis = Basis.from_euler(by[1] * Vector3(1, side.x, side.x)) * gun.basis
	var mag: Node3D = gun.get_node("mag")
	mag.visible = t < out or t > 0.46
	# The fresh magazine stands still at the player's belt while the gun comes down over the magazine.
	mag.position = mag.get_meta("rest") + along([[0.46, Vector3(0, -0.5, 0.1), Vector3.ZERO], [0.56, Vector3(0, -0.22, 0.045), Vector3.ZERO], [home, Vector3.ZERO, Vector3.ZERO]], maxf(t, 0.461))[0] * float(t > 0.46)
	gun.get_node("slide").position.z += 0.06 * (1 - smoothstep(0.84, 0.87, t))
