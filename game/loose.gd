extends Node3D
# Loose things: chairs, bricks, sinks, skulls, bells and bottles lie on every floor, and the player picks a thing up with F and throws the thing with V (lug.gd). A thing flies by
# real rules, breaks on a skull or a wall, and hurts by weight and speed. Heads of the dead count, too.
# The mason lays the things out from the tower's seed, so every friend has the same things with the same numbers (`lays`). A thing is frozen until a hand, a boot, a bullet or a blast
# touches the thing, so things that nobody touches cost nothing.
# The machine of the player who throws decides what the thing hits. Friends see the same flight, and hear how the flight ends (`tell`, `hear`).

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Dressing := preload("res://game/dressing.gd")
const Club := preload("res://game/club.gd")
const FLAT := Vector3(1, 0, 1)
const BARE := ["yard", "wall"]
const EACH := 13 # free cells for each thing on a floor,
const MOST := 22 # and things on a floor
const BY_WALL := 0.75 # share of the things that stand against a wall or a crate, where people put things
const FAST := 7.0 # metres a second: any slower, and a thing in flight only bumps
const RESTS := 1.2 # seconds after the last bump until friends hear where the thing lies
const CALLS := {reach = 24.0, bell = 9.0, brain = 6.5} # metres that a bell or a brain is noticed, and for how many seconds enemies come
const HATS := 8.0 # seconds an enemy stumbles about with a bucket over the eyes

# kg: the weight. hurts: what a hit does at full speed. tough: metres a second that break the thing, 99 for never. both: takes both hands. does: what happens when the thing breaks,
# or hits (`does_`). bits: the colour of the splinters. sounds: [picked up or put down, hits, breaks]. lies: in which themes (`wall` in floors.gd), and how often.
# boxes: [width, height, depth, x, y, z, colour, shine, turned round y, z], from the floor up.
const THINGS := {
	skull = {name = "the skull", kg = 1.0, hurts = 70, tough = 8.0, bits = "a89a78", sounds = ["hold_bone", "tap_bone", "split_bone"], lies = {crypt = 3, arch = 1, bowels = 5}, boxes = [[0.2, 0.15, 0.22, 0, 0.16, 0.02, "a89a78"], [0.16, 0.08, 0.17, 0, 0.08, -0.015, "9a8c6a"], [0.12, 0.05, 0.13, 0, 0.025, -0.02, "8a7c5c"],
		[0.058, 0.055, 0.02, -0.05, 0.125, -0.092, "0e0a08"], [0.058, 0.055, 0.02, 0.05, 0.125, -0.092, "0e0a08"], [0.026, 0.035, 0.02, 0, 0.078, -0.094, "0e0a08"]]},
	relic = {name = "the skull of the wall", kg = 1.4, hurts = 110, tough = 99, bits = "c8b88c", sounds = ["hold_bone", "tap_bone", "split_bone"], lit = "ff7a28", lies = {}, boxes = [[0.23, 0.17, 0.25, 0, 0.185, 0.02, "cbbb90"], [0.19, 0.09, 0.2, 0, 0.09, -0.01, "bba97c"],
		[0.14, 0.055, 0.15, 0, 0.028, -0.02, "a8986e"], [0.07, 0.065, 0.02, -0.057, 0.145, -0.106, "0e0a08"], [0.07, 0.065, 0.02, 0.057, 0.145, -0.106, "0e0a08"], [0.044, 0.04, 0.02, -0.057, 0.145, -0.112, "*ff7a28"],
		[0.044, 0.04, 0.02, 0.057, 0.145, -0.112, "*ff7a28"], [0.03, 0.04, 0.02, 0, 0.09, -0.106, "0e0a08"], [0.24, 0.035, 0.26, 0, 0.235, 0.02, "c8a040", 0.8]]}, # missing from the wall of bones (skulls.gd)
	urn = {name = "the urn", kg = 3.0, hurts = 120, tough = 6.0, bits = "6d6a60", sounds = ["hold_china", "tap_china", "split_china"], does = "ashes", lies = {crypt = 2, arch = 1}, boxes = [[0.16, 0.05, 0.16, 0, 0.025, 0, "3a3c38"], [0.24, 0.2, 0.24, 0, 0.15, 0, "5d6058"], [0.18, 0.06, 0.18, 0, 0.28, 0, "4c4f48"],
		[0.22, 0.04, 0.22, 0, 0.33, 0, "a88642", 0.7], [0.07, 0.05, 0.07, 0, 0.375, 0, "a88642", 0.7]]},
	candle = {name = "the candlestick", kg = 2.0, hurts = 130, tough = 99, bits = "a88642", sounds = ["hold_sheet", "tap_sheet", "split_sheet"], lies = {crypt = 1, arch = 3}, boxes = [[0.2, 0.035, 0.2, 0, 0.018, 0, "a88642", 0.8], [0.045, 0.34, 0.045, 0, 0.2, 0, "a88642", 0.8], [0.12, 0.03, 0.12, 0, 0.38, 0, "a88642", 0.8],
		[0.055, 0.14, 0.055, 0, 0.46, 0, "d8cfb4"]]},
	lantern = {name = "the lantern", kg = 1.6, hurts = 60, tough = 5.0, bits = "c8a060", sounds = ["hold_bottle", "tap_bottle", "split_bottle"], does = "oil", lit = "ff9a40", lies = {crypt = 2, tank = 2, hedge = 1, bowels = 1}, grip = 0.3, boxes = [[0.18, 0.05, 0.18, 0, 0.025, 0, "26221c", 0.6], [0.13, 0.17, 0.13, 0, 0.135, 0, "*ff9a40"],
		[0.022, 0.18, 0.022, 0.075, 0.135, 0.075, "26221c", 0.6], [0.022, 0.18, 0.022, -0.075, 0.135, 0.075, "26221c", 0.6], [0.022, 0.18, 0.022, 0.075, 0.135, -0.075, "26221c", 0.6], [0.022, 0.18, 0.022, -0.075, 0.135, -0.075, "26221c", 0.6],
		[0.18, 0.04, 0.18, 0, 0.24, 0, "26221c", 0.6], [0.08, 0.06, 0.08, 0, 0.285, 0, "26221c", 0.6]]},
	bell = {name = "the bell", kg = 4.0, hurts = 150, tough = 99, bits = "c89a3c", sounds = ["hold_sheet", "tap_sheet", "split_sheet"], does = "rings", grip = 0.35, lies = {arch = 3, crypt = 1}, boxes = [[0.28, 0.06, 0.28, 0, 0.03, 0, "a88642", 0.9], [0.23, 0.08, 0.23, 0, 0.1, 0, "b8924a", 0.9], [0.18, 0.1, 0.18, 0, 0.19, 0, "a88642", 0.9],
		[0.1, 0.03, 0.1, 0, 0.255, 0, "b8924a", 0.9], [0.045, 0.16, 0.045, 0, 0.35, 0, "4a2e18"]]},
	cone = {name = "the cone", kg = 1.6, hurts = 40, tough = 99, bits = "c8501a", sounds = ["hold_rubber", "tap_rubber", "split_rubber"], does = "hat", lies = {container = 4}, boxes = [[0.34, 0.04, 0.34, 0, 0.02, 0, "26282c"], [0.24, 0.14, 0.24, 0, 0.11, 0, "c8501a"], [0.19, 0.1, 0.19, 0, 0.23, 0, "d8d4c4"], [0.13, 0.14, 0.13, 0, 0.35, 0, "c8501a"]]},
	brick = {name = "the brick", kg = 3.2, hurts = 160, tough = 12.0, bits = "7a4030", sounds = ["hold_block", "tap_block", "split_block"], lies = {container = 3, tank = 2, crypt = 1}, boxes = [[0.24, 0.11, 0.13, 0, 0.055, 0, "7a4634"]]},
	bucket = {name = "the bucket", kg = 1.4, hurts = 50, tough = 99, bits = "8b9599", sounds = ["hold_sheet", "tap_sheet", "split_sheet"], does = "hat", lies = {container = 2, tank = 2, hedge = 1, tile = 1, bowels = 1}, boxes = [[0.22, 0.03, 0.22, 0, 0.015, 0, "5f686c", 0.7], [0.27, 0.26, 0.025, 0, 0.15, 0.125, "8b9599", 0.7], [0.27, 0.26, 0.025, 0, 0.15, -0.125, "8b9599", 0.7],
		[0.025, 0.26, 0.225, 0.123, 0.15, 0, "7c868a", 0.7], [0.025, 0.26, 0.225, -0.123, 0.15, 0, "7c868a", 0.7], [0.3, 0.02, 0.02, 0, 0.29, 0.13, "4a5054", 0.7], [0.3, 0.02, 0.02, 0, 0.29, -0.13, "4a5054", 0.7]]},
	propane = {name = "the gas bottle", kg = 13.0, hurts = 220, tough = 6.5, both = true, bits = "c03a2a", sounds = ["hold_sheet", "tap_sheet", "split_sheet"], does = "bursts", lies = {container = 2, tank = 2}, boxes = [[0.28, 0.05, 0.28, 0, 0.025, 0, "7a2018", 0.5], [0.32, 0.4, 0.24, 0, 0.25, 0, "b8362a", 0.5], [0.24, 0.4, 0.32, 0, 0.25, 0, "b8362a", 0.5],
		[0.324, 0.09, 0.244, 0, 0.29, 0, "d8d4c4"], [0.244, 0.09, 0.324, 0, 0.29, 0, "d8d4c4"], [0.22, 0.05, 0.22, 0, 0.475, 0, "b8362a", 0.5], [0.06, 0.07, 0.06, 0, 0.53, 0, "a88642", 0.8], [0.15, 0.03, 0.03, 0, 0.57, 0, "26282c", 0.6]]},
	jerrycan = {name = "the can of petrol", kg = 9.0, hurts = 150, tough = 7.5, bits = "4a5a3a", sounds = ["hold_sheet", "tap_sheet", "split_sheet"], does = "petrol", lies = {container = 2, tank = 1}, boxes = [[0.34, 0.4, 0.15, 0, 0.2, 0, "5a6a42", 0.3], [0.26, 0.05, 0.156, 0, 0.13, 0, "4a5a36", 0.3], [0.26, 0.05, 0.156, 0, 0.27, 0, "4a5a36", 0.3],
		[0.22, 0.03, 0.05, 0.03, 0.44, 0, "46542f", 0.3], [0.07, 0.06, 0.08, -0.13, 0.43, 0, "26282c", 0.5]]},
	brand = {name = "the torch", kg = 1.2, hurts = 50, tough = 3.0, bits = "ffa040", sounds = ["hold_timber", "tap_timber", "split_timber"], does = "oil", lit = "ff9a40", lies = {}, boxes = [[0.05, 0.62, 0.05, 0, 0.31, 0, "5a3c20"], [0.09, 0.05, 0.09, 0, 0.57, 0, "3a2c20"], # out of the drum (roots.gd)
		[0.11, 0.15, 0.11, 0, 0.67, 0, "*ff7a18"], [0.07, 0.13, 0.07, 0, 0.79, 0, "*ffc060", 0, 0.6, 0]]},
	pot = {name = "the flower pot", kg = 4.0, hurts = 140, tough = 5.5, bits = "9a5a34", sounds = ["hold_china", "tap_china", "split_china"], lies = {hedge = 4}, boxes = [[0.2, 0.18, 0.2, 0, 0.09, 0, "9a5a34"], [0.27, 0.07, 0.27, 0, 0.215, 0, "a8643c"], [0.22, 0.02, 0.22, 0, 0.255, 0, "2c1f14"], [0.03, 0.24, 0.03, 0, 0.37, 0, "4a5a2a", 0, 0.3, 0.1],
		[0.16, 0.1, 0.15, 0.02, 0.46, 0, "35592c", 0, 0.5, 0.2], [0.11, 0.1, 0.11, -0.01, 0.54, 0.02, "8a1424", 0, 0.7, 0]]},
	gnome = {name = "the gnome", kg = 6.0, hurts = 200, tough = 13.0, bits = "b04030", sounds = ["hold_block", "tap_block", "split_block"], lies = {hedge = 2}, boxes = [[0.24, 0.07, 0.24, 0, 0.035, 0, "2a2622"], [0.22, 0.17, 0.17, 0, 0.155, 0, "2f5a8a"], [0.226, 0.03, 0.176, 0, 0.13, 0, "26221c"], [0.16, 0.13, 0.15, 0, 0.3, 0, "c89a7c"],
		[0.17, 0.13, 0.06, 0, 0.235, -0.09, "d8d4c8"], [0.035, 0.035, 0.03, -0.04, 0.33, -0.08, "0e0a08"], [0.035, 0.035, 0.03, 0.04, 0.33, -0.08, "0e0a08"], [0.045, 0.045, 0.05, 0, 0.3, -0.095, "d8806a"], [0.18, 0.07, 0.17, 0, 0.395, 0.005, "b02a20"], [0.13, 0.08, 0.13, 0, 0.465, 0.015, "b02a20"], [0.07, 0.09, 0.07, 0, 0.545, 0.03, "b02a20"]]},
	chair = {name = "the chair", kg = 7.0, hurts = 170, tough = 6.5, both = true, bits = "5a4a34", sounds = ["hold_timber", "tap_timber", "split_timber"], lies = {office = 4, tile = 1, bowels = 2}, boxes = [[0.44, 0.06, 0.42, 0, 0.45, 0, "3a4a5a"], [0.42, 0.4, 0.05, 0, 0.78, 0.2, "3a4a5a"], [0.04, 0.45, 0.04, 0.19, 0.225, 0.18, "8b9094", 0.8], [0.04, 0.45, 0.04, -0.19, 0.225, 0.18, "8b9094", 0.8],
		[0.04, 0.45, 0.04, 0.19, 0.225, -0.18, "8b9094", 0.8], [0.04, 0.45, 0.04, -0.19, 0.225, -0.18, "8b9094", 0.8], [0.04, 0.2, 0.04, 0.15, 0.55, 0.21, "8b9094", 0.8], [0.04, 0.2, 0.04, -0.15, 0.55, 0.21, "8b9094", 0.8]]},
	monitor = {name = "the screen", kg = 8.0, hurts = 190, tough = 6.0, both = true, bits = "9ab8c8", sounds = ["hold_bottle", "tap_bottle", "split_bottle"], lies = {office = 2}, boxes = [[0.24, 0.04, 0.24, 0, 0.02, 0, "9a978c"], [0.1, 0.05, 0.1, 0, 0.06, 0, "8a877c"], [0.42, 0.34, 0.2, 0, 0.25, -0.06, "b0ada0"], [0.32, 0.26, 0.18, 0, 0.25, 0.12, "a09d90"],
		[0.35, 0.27, 0.02, 0, 0.26, -0.165, "101a20", 0.9]]},
	mug = {name = "the mug", kg = 0.4, hurts = 45, tough = 5.0, bits = "c8c4b4", sounds = ["hold_china", "tap_china", "split_china"], lies = {office = 3}, boxes = [[0.1, 0.11, 0.1, 0, 0.055, 0, "c8c0ac"], [0.102, 0.03, 0.102, 0, 0.06, 0, "b01818"], [0.075, 0.006, 0.075, 0, 0.112, 0, "2a1810"], [0.04, 0.07, 0.02, 0.07, 0.055, 0, "c8c0ac"]]},
	extinguisher = {name = "the extinguisher", kg = 9.0, hurts = 200, tough = 7.0, both = true, bits = "b02a20", sounds = ["hold_sheet", "tap_sheet", "split_sheet"], does = "foam", lies = {office = 2, tile = 1, neon = 1, tank = 1}, boxes = [[0.17, 0.46, 0.13, 0, 0.23, 0, "b8241c", 0.4], [0.13, 0.46, 0.17, 0, 0.23, 0, "b8241c", 0.4], [0.174, 0.12, 0.134, 0, 0.26, 0, "d8d4c4"],
		[0.08, 0.05, 0.08, 0, 0.485, 0, "26282c", 0.5], [0.04, 0.04, 0.2, 0, 0.53, 0.03, "26282c", 0.5], [0.03, 0.3, 0.03, 0.1, 0.36, 0, "16181c"]]},
	sink = {name = "the sink", kg = 15.0, hurts = 300, tough = 5.5, both = true, bits = "c8d0cc", sounds = ["hold_china", "tap_china", "split_china"], lies = {tile = 2}, boxes = [[0.56, 0.06, 0.4, 0, 0.03, 0, "c0c8c4", 0.4], [0.56, 0.16, 0.06, 0, 0.13, 0.17, "ccd4d0", 0.4], [0.56, 0.16, 0.06, 0, 0.13, -0.17, "ccd4d0", 0.4], [0.06, 0.16, 0.28, 0.25, 0.13, 0, "ccd4d0", 0.4], [0.06, 0.16, 0.28, -0.25, 0.13, 0, "ccd4d0", 0.4],
		[0.05, 0.14, 0.05, 0, 0.27, 0.16, "8b9599", 0.9], [0.05, 0.04, 0.14, 0, 0.33, 0.1, "8b9599", 0.9]]},
	stool = {name = "the stool", kg = 5.0, hurts = 150, tough = 8.5, bits = "6a4c2c", sounds = ["hold_timber", "tap_timber", "split_timber"], lies = {tile = 2, arch = 2, neon = 2}, boxes = [[0.34, 0.06, 0.34, 0, 0.52, 0, "6a4c2c"], [0.045, 0.5, 0.045, 0.12, 0.25, 0.12, "4a3420"], [0.045, 0.5, 0.045, -0.12, 0.25, 0.12, "4a3420"], [0.045, 0.5, 0.045, 0.12, 0.25, -0.12, "4a3420"], [0.045, 0.5, 0.045, -0.12, 0.25, -0.12, "4a3420"],
		[0.24, 0.035, 0.035, 0, 0.18, 0.12, "4a3420"], [0.24, 0.035, 0.035, 0, 0.18, -0.12, "4a3420"]]},
	bedpan = {name = "the bedpan", kg = 1.2, hurts = 60, tough = 99, bits = "8b9599", sounds = ["hold_sheet", "tap_sheet", "split_sheet"], lies = {tile = 3}, boxes = [[0.28, 0.03, 0.26, 0, 0.015, 0, "9aa4a8", 0.9], [0.3, 0.07, 0.03, 0, 0.06, 0.125, "a8b2b6", 0.9], [0.3, 0.07, 0.03, 0, 0.06, -0.125, "a8b2b6", 0.9], [0.03, 0.07, 0.22, 0.135, 0.06, 0, "a8b2b6", 0.9], [0.03, 0.07, 0.22, -0.135, 0.06, 0, "a8b2b6", 0.9],
		[0.2, 0.03, 0.05, 0.22, 0.08, 0, "8b9599", 0.9]]},
	jar = {name = "the brain in a jar", kg = 2.4, hurts = 60, tough = 4.5, bits = "a8d8c8", sounds = ["hold_bottle", "tap_bottle", "split_bottle"], does = "brain", lies = {tile = 2, crypt = 1, bowels = 2}, boxes = [[0.2, 0.03, 0.2, 0, 0.015, 0, "3a3c38"], [0.17, 0.2, 0.17, 0, 0.13, 0, "~9ad8b8"], [0.12, 0.09, 0.14, 0, 0.12, 0, "c87a80"], [0.09, 0.03, 0.12, 0.012, 0.175, 0.005, "d88a90"], [0.18, 0.04, 0.18, 0, 0.25, 0, "3a3c38", 0.5]]},
	bottle = {name = "the bottle", kg = 0.8, hurts = 75, tough = 4.0, bits = "3a7a4a", sounds = ["hold_bottle", "tap_bottle", "split_bottle"], lies = {neon = 6, office = 1, container = 1, bowels = 1}, boxes = [[0.085, 0.19, 0.085, 0, 0.095, 0, "2f6a3c", 0.9], [0.055, 0.04, 0.055, 0, 0.21, 0, "2f6a3c", 0.9], [0.035, 0.1, 0.035, 0, 0.275, 0, "2f6a3c", 0.9], [0.088, 0.08, 0.088, 0, 0.09, 0, "d8c890"], [0.04, 0.02, 0.04, 0, 0.33, 0, "a88642", 0.8]]},
	speaker = {name = "the speaker", kg = 12.0, hurts = 230, tough = 7.0, both = true, bits = "2a2632", sounds = ["hold_timber", "tap_timber", "split_timber"], lies = {neon = 2}, boxes = [[0.36, 0.56, 0.32, 0, 0.28, 0, "17141c"], [0.26, 0.26, 0.02, 0, 0.2, -0.165, "3a3642", 0.6], [0.1, 0.1, 0.02, 0, 0.2, -0.18, "0e0c12"], [0.14, 0.14, 0.02, 0, 0.44, -0.165, "3a3642", 0.6], [0.05, 0.05, 0.02, 0, 0.44, -0.18, "0e0c12"]]},
	# Only the offices have such boxes, and the floor's objective puts the boxes there (shredder.gd).
	files = {name = "the box of files", kg = 6.0, hurts = 120, tough = 99, bits = "e8e4d4", sounds = ["hold_timber", "tap_timber", "split_timber"], lies = {}, boxes = [[0.4, 0.25, 0.32, 0, 0.125, 0, "a8834e"], [0.41, 0.07, 0.33, 0, 0.13, 0, "b01c18"], [0.12, 0.05, 0.325, 0, 0.215, 0, "3a2a18"],
		[0.34, 0.07, 0.02, 0, 0.275, -0.11, "e8e4d4", 0, 0.03], [0.34, 0.1, 0.02, 0.01, 0.27, -0.06, "d8c890", 0, -0.04], [0.33, 0.08, 0.02, -0.01, 0.28, 0, "e8e4d4", 0, 0.02], [0.34, 0.11, 0.02, 0, 0.27, 0.05, "c8a858", 0, 0.05], [0.33, 0.07, 0.02, 0.01, 0.275, 0.1, "e8e4d4", 0, -0.03]]},
}
const HEAD := {name = "the head", kg = 4.5, hurts = 110, tough = 9.0, bits = "8a1410", sounds = ["hold_scalp", "tap_scalp", "split_scalp"]} # of a dead enemy. `code` says whose (club.gd)

static var models := {} # kind: {boxes, size, copies: [the copies of a box, what the copies are made of]}

var arena: Node3D
var things := {} # number: what lies there or flies
var flights := [] # what flies: {b, mine, at, fast, t, quiet, met}
var lures := [] # what enemies run to: {b or at, who, left}
var hats := [] # who has a bucket over the eyes: {e, look, kind, left}
var leaks := {} # number: seconds until a gas bottle with a hole blows up
var turn := 0

func _init() -> void:
	name = "loose"

static func about(kind: String) -> Dictionary:
	return THINGS.get(kind, HEAD)

# --- What a thing looks like ---

static func model(kind: String) -> Dictionary:
	if kind in models:
		return models[kind]
	var d := Dressing.new({}, 1)
	d.edge = 0.012
	var size := AABB()
	for b: Array in THINGS[kind].boxes:
		var color: String = b[6]
		var mat: Material = d.lit(color.substr(1), 2.4) if color[0] == "*" else d.glass(color.substr(1), 0.34) if color[0] == "~" else d.paint(color, b[7] if b.size() > 7 else 0.0, "worn" if b.size() < 8 or b[7] == 0 else "")
		d.add(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5]), mat, Vector3(0, b[8], b[9]) if b.size() > 9 else Vector3.ZERO)
		var one: AABB = d.boxes[-1][0] * AABB(-d.boxes[-1][1] / 2, d.boxes[-1][1])
		size = size.merge(one) if d.boxes.size() > 1 else one
	var copies := []
	var kinds := Arena.by_ink(d.boxes)
	for mat: Material in kinds:
		var many := Arena.box_copies(kinds[mat].size())
		for i in kinds[mat].size():
			Arena.put_box(many, i, kinds[mat][i])
		copies.append([many, mat])
	models[kind] = {boxes = d.boxes, size = size, copies = copies}
	return models[kind]

# The thing alone, with the middle at zero: for the floor, for the player's hands and for a friend's. code: whose head.
static func look(kind: String, code := 0) -> Node3D:
	var root := Node3D.new()
	if kind == "head":
		return Club.dress(root, "head", code)
	var m := model(kind)
	for c: Array in m.copies:
		var part := Arena.drawn(c[0], c[1])
		part.position = -m.size.get_center()
		root.add_child(part)
	if about(kind).has("lit"): # a small light without shadows, that goes where the lantern goes
		var light := Arena.lamp_of(Color(about(kind).lit), 3.4, 1.3)
		light.add_to_group("bare")
		root.add_child(light)
	return root

static func size_of(kind: String) -> Vector3:
	return model(kind).size.size if kind != "head" else Vector3(0.3, 0.38, 0.32)

static func full_speed(kind: String) -> float:
	return clampf(18.5 - about(kind).kg * 0.55, 9.5, 18.0)

func made(kind: String, code := 0) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.physics_interpolation_mode = Arena.GLIDES
	b.collision_layer = Arena.DEAD
	b.collision_mask = Arena.SOLID
	b.continuous_cd = true
	b.mass = about(kind).kg
	b.angular_damp = 0.8
	b.add_child(Arena.box_shape(size_of(kind)))
	b.add_child(look(kind, code))
	b.set_meta("thing", kind)
	b.set_meta("code", code)
	return b

# --- What lies on a floor ---

# The mason puts the things of a floor down, from the tower's seed.
func lays(root: Node3D, plan: Dictionary, wall: String, number: int, taken: Dictionary, site: Node) -> void:
	var breaks: Rect2i = Floors.rift(number) if Floors.plan_of(arena.tower_seed, number) == "rift" else Rect2i() # that strip falls later (rift.gd)
	var all := []
	root.set_meta("loose", all)
	var kinds := []
	for kind: String in THINGS:
		for n: int in THINGS[kind].lies.get(wall, 0):
			kinds.append(kind)
	if not kinds or Floors.plan_of(arena.tower_seed, number) == "crane": # what lies about up there slides (crane.gd)
		return
	var rng := Arena.seeded(hash([arena.tower_seed, number, "loose"]))
	var by_wall := []
	var open := []
	for at: Vector2i in plan:
		if plan[at] != "." or Floors.kept_clear(at, number) or at in taken or breaks.has_point(at):
			continue
		var walls := Floors.WAYS.filter(func(way: Vector2i) -> bool: return plan.get(at + way, " ") in ["#", "c"])
		(by_wall if walls else open).append([at, walls])
	for k in mini(MOST, (by_wall.size() + open.size()) / EACH):
		if site.tired(): await site.go
		var from := by_wall if by_wall and (not open or rng.randf() < BY_WALL) else open
		var spot: Array = from.pop_at(rng.randi() % from.size())
		var kind: String = kinds[rng.randi() % kinds.size()]
		var size := size_of(kind)
		var at: Vector3 = arena.cell_center(spot[0].x, spot[0].y) + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
		if spot[1]:
			var way: Vector2i = spot[1][rng.randi() % spot[1].size()]
			var out := Vector3(way.x, 0, way.y)
			at += out * (Arena.CELL / 2 - 0.26 - maxf(size.x, size.z) / 2 - (at - arena.cell_center(spot[0].x, spot[0].y)).dot(out))
		var b := made(kind)
		b.freeze = true
		var lies := rng.randf() < 0.22 # knocked over long ago
		b.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * (Basis(Vector3.BACK, PI / 2) if lies else Basis()), at + Vector3.UP * ((size.x if lies else size.y) / 2 + 0.004))
		root.add_child(b)
		all.append(b)
	if arena.level == root: # the player was quicker than the mason
		owns()

# The player is on another floor.
func moves_in() -> void:
	for b: Variant in things.values(): # what was thrown about on the old floor goes with that floor
		if is_instance_valid(b) and b.get_parent() == arena.game:
			var goes_soon: Tween = b.create_tween()
			goes_soon.tween_callback(b.queue_free).set_delay(4.0)
	things.clear()
	flights.clear()
	leaks.clear()
	calls_off()
	for h: Dictionary in hats:
		Arena.rid(h.look)
	hats.clear()
	owns()

func owns() -> void:
	var all: Array = arena.level.get_meta("loose", [])
	for k in all.size():
		if is_instance_valid(all[k]):
			things[k] = all[k]
			all[k].set_meta("number", k)

# --- Every step ---

func _physics_process(delta: float) -> void:
	if not is_instance_valid(arena.level) or things.is_empty() and flights.is_empty() and lures.is_empty() and hats.is_empty():
		return
	looks_at_one()
	boots()
	for f: Dictionary in flights.duplicate():
		if not is_instance_valid(f.b) or not f.b.is_inside_tree():
			flights.erase(f)
		else:
			flies(f, delta)
	for n: int in leaks.keys():
		leaks[n] -= delta
		if not is_instance_valid(things.get(n)):
			leaks.erase(n)
		elif leaks[n] <= 0:
			leaks.erase(n)
			breaks(n, things[n].global_position, Vector3.UP)
		elif randf() < 0.7:
			var jet = arena.burst(things[n].global_transform * Vector3(0, 0.24, 0), Color("ffb060"), 6, 0.06)
			jet.direction = things[n].global_basis.y
			jet.spread = 14
			jet.fastest = 7
			jet.life = 0.3
	calls(delta)
	wears_out(delta)

# One thing in each step: has the thing still something to stand on, and does an enemy walk into the thing?
func looks_at_one() -> void:
	var all := things.keys()
	if all.is_empty():
		return
	turn = (turn + 1) % all.size()
	var b: Variant = things[all[turn]]
	if not is_instance_valid(b):
		things.erase(all[turn])
		return
	if not b.freeze:
		return
	var size := size_of(b.get_meta("thing"))
	var at: Vector3 = b.global_position
	if not arena.ray(at, at + Vector3.DOWN * (maxf(size.x, size.y) / 2 + 0.25), Arena.SOLID):
		wakes(b)
		return
	for e: Node3D in arena.near(at, 0.75):
		if e.velocity.length() > 0.8 and e.rising <= 0:
			wakes(b)
			b.apply_central_impulse((e.velocity * 0.7 + Vector3.UP * 0.8) * b.mass)
			arena.play(about(b.get_meta("thing")).sounds[0], at, randf_range(0.9, 1.1), -6)
			return

# The player walks through a thing, and the boot sends the thing off.
func boots() -> void:
	var me: CharacterBody3D = arena.player
	var speed := me.velocity * FLAT
	if speed.length() < 2.2 or me.suit or not me.is_on_floor():
		return
	for n: int in things:
		var b: Variant = things[n]
		if not is_instance_valid(b) or b.linear_velocity.length() > speed.length() * 0.6 or n == me.lug.dropped:
			continue
		var off: Vector3 = b.global_position - me.position
		if off.y > 0.9 or off.y < -0.3 or (off * FLAT).length() > 0.42 + size_of(b.get_meta("thing")).x * 0.35 or off.dot(speed) < 0:
			continue
		wakes(b)
		b.apply_impulse((speed * minf(5.0 / b.mass, 1.0) * 0.8 + Vector3.UP) * b.mass, Vector3.UP * 0.08)
		arena.play(about(b.get_meta("thing")).sounds[0], b.global_position, randf_range(0.85, 1.05), -4)

# From now on the thing falls, rolls and is thrown about like everything loose.
func wakes(b: RigidBody3D) -> void:
	if not b.freeze:
		b.sleeping = false
		return
	b.reparent(arena.game) # where all loose things are: every blast and every stamp compares `position` with a place in the world, and on the floor's own node the place was a storey off for each floor
	b.freeze = false
	b.set_meta("worth", true) # no loose limb pushes the thing out (gib_body in arena.gd)
	b.add_to_group("gibs") # what every blast, wind and boot of a brute throws about

# --- In the air ---

# number: the same for all friends. mine: this machine says what the thing hits.
func throws(number: int, kind: String, code: int, from: Transform3D, speed: Vector3, spin: Vector3, mine: bool) -> RigidBody3D:
	var b := made(kind, code)
	b.set_meta("number", number)
	arena.game.add_child(b)
	b.global_transform = from.orthonormalized()
	b.reset_physics_interpolation()
	b.freeze = true # `wakes` does the rest
	wakes(b)
	b.linear_velocity = speed
	b.angular_velocity = spin
	things[number] = b
	flights.append({b = b, mine = mine, at = arena.player.camera.global_position if mine else from.origin, fast = speed, t = 0.0, quiet = 0.0, met = [], number = number})
	return b

func flies(f: Dictionary, delta: float) -> void:
	var b: RigidBody3D = f.b
	var now := b.global_position
	var speed := b.linear_velocity
	var went: Vector3 = now - f.at
	f.t += delta
	if f.mine and f.fast.length() > 3.0 and went.length() > 0.005:
		var way := went.normalized()
		var skip: Array[RID] = [b.get_rid()]
		var found: Dictionary = arena.player.shots.trace(way, 0, f.at, went.length() + 0.1, skip)
		if found.hits and found.hits[0].collider not in f.met:
			f.met.append(found.hits[0].collider)
			meets(f, found.hits[0], f.fast)
			if not is_instance_valid(b) or b.is_queued_for_deletion():
				return
			speed = b.linear_velocity
		elif found.wall:
			f.wall = [found.what, found.end]
	var bump: float = (speed - f.fast + Vector3.UP * 9.8 * delta).length()
	if bump > 1.6 and f.t > 0.03:
		lands(f, bump, f.fast)
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			return
	f.fast = b.linear_velocity
	f.at = now
	f.quiet = f.quiet + delta if speed.length() < 0.5 else 0.0
	if f.quiet > RESTS or f.t > 9.0:
		flights.erase(f)
		if f.mine:
			tell(["rests", f.number, now, b.global_basis.get_euler()])

# Off a wall, the floor or a crate.
func lands(f: Dictionary, bump: float, before: Vector3) -> void:
	var b: RigidBody3D = f.b
	var kind: String = b.get_meta("thing")
	var t := about(kind)
	var at := b.global_position
	if f.mine and bump > t.tough:
		if f.has("wall") and is_instance_valid(f.wall[0]):
			arena.wears_down(f.wall[0], f.wall[1], int(t.hurts * 0.8))
		breaks(f.number, at, before.normalized() * 0.3 + Vector3.UP * 0.4)
		return
	if f.mine and t.kg > 5 and bump > 7:
		arena.holes.bullet(at + before.normalized() * 0.2, 0.12, before.normalized())
	if f.get("said", -1.0) + 0.09 < f.t:
		f.said = f.t
		arena.play(t.sounds[1], at, randf_range(0.92, 1.08), clampf(-14 + bump * 1.8, -14, 2))
		if kind == "head":
			arena.splat(at - Vector3.UP * 0.1, Vector3.UP, 0.5, Arena.BLOOD)
	if t.get("does") == "rings" and bump > 3.0:
		does_rings(b, at, f.mine)

# The thing hits an enemy: by weight, by speed, and twice as hard on the head.
func meets(f: Dictionary, hit: Dictionary, speed: Vector3) -> void:
	var b: RigidBody3D = f.b
	var kind: String = b.get_meta("thing")
	var t := about(kind)
	var e: Node3D = hit.collider
	var way := speed.normalized()
	var share := clampf(speed.length() / full_speed(kind), 0.15, 1.2)
	var head: bool = hit.head
	if t.get("does") == "hat" and head and share > 0.4 and can_wear(e):
		puts_on(e, kind, f.number)
		return
	var hurts := int(t.hurts * share * sqrt(Arena.Enemy.toughness(arena.wave)) * (2.0 if head else 1.0))
	if hit.has("piece"):
		e.wound(hit.piece, hit.on_piece, int(t.hurts * share * 0.6))
	e.hurt(hurts, head)
	arena.hud.hit_marker(head)
	arena.play("headshot" if head else "hit", null, 0.8, 1)
	arena.play_for_all(t.sounds[1], hit.position, randf_range(0.9, 1.05), 2)
	arena.spray(hit.position, (way + Vector3.UP * 0.3).normalized(), 1.0 + share * float(head))
	if is_instance_valid(e) and e.health > 0 and not e.giant and e.kind != "crow":
		if t.kg * share > 4.5 and not e.slams and not e.boss:
			arena.hurl(e, way, 5.0 + t.kg * share * 0.6)
		else:
			e.stagger(way, 6.0 + t.kg * share)
	elif is_instance_valid(e) and e.health <= 0 and t.kg * share > 4.5 and e.rising <= 0 and not e.giant:
		arena.hurl(e, way, 5.0 + t.kg * share * 0.5)
	if speed.length() > t.tough or t.get("does", "") in ["bursts", "petrol", "foam", "oil", "ashes", "brain"] and share > 0.4:
		breaks(f.number, hit.position, way)
		return
	b.global_position = hit.position - way * (size_of(kind).length() * 0.4)
	b.linear_velocity = -way * speed.length() * randf_range(0.08, 0.2) + Vector3.UP * randf_range(1.5, 3.0) + way.cross(Vector3.UP) * randf_range(-1.5, 1.5)
	b.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-5, 5), randf_range(-9, 9))
	f.fast = b.linear_velocity
	if t.get("does") == "rings":
		does_rings(b, hit.position, f.mine)

# In pieces, for everybody.
func breaks(number: int, at: Vector3, way: Vector3, told := false) -> void:
	var b: Variant = things.get(number)
	if not is_instance_valid(b):
		return
	if not told:
		tell(["breaks", number, at, way])
	var kind: String = b.get_meta("thing")
	var t := about(kind)
	var from: Transform3D = b.global_transform
	goes(number)
	if kind == "head":
		arena.only_here(func() -> void:
			arena.spray(at, (way + Vector3.UP).normalized(), 2.4)
			for i in 3:
				arena.splat(Vector3(at.x, arena.level.position.y, at.z) + way * i * 0.4, Vector3.UP, 1.0, Arena.BLOOD))
		arena.play(t.sounds[2], at)
		return
	var m := model(kind)
	var pieces := []
	for one: Array in m.boxes:
		pieces.append([from * Transform3D(Basis(), -m.size.get_center()) * one[0], one[1] * randf_range(0.6, 0.95), one[2]])
	arena.only_here(func() -> void:
		pieces.sort_custom(func(a: Array, c: Array) -> bool: return a[1].x * a[1].y * a[1].z > c[1].x * c[1].y * c[1].z)
		for one: Array in pieces.slice(0, 7):
			var size: Vector3 = one[1].max(Vector3.ONE * 0.025)
			arena.gib_body(Arena.mesh_box(size, one[2]), one[0].orthonormalized(), AABB(-size / 2, size), way * randf_range(0.5, 4) + (one[0].origin - from.origin) * randf_range(4, 14) + Vector3.UP * randf_range(0.5, 3), one[2])
		for big: bool in [false, true]:
			var chips = arena.burst(at, Color(t.bits), 12 if big else 34, 0.07 if big else 0.03)
			chips.direction = way + Vector3.UP * 0.5
			chips.spread = 80
			chips.slowest = 1.0
			chips.fastest = 7.5
			chips.life = 0.9
			chips.smallest = 0.35)
	arena.play(t.sounds[2], at, randf_range(0.93, 1.12) * clampf(1.12 - t.kg * 0.03, 0.67, 1.1), 3)
	if t.has("does") and has_method("does_" + t.does):
		call("does_" + t.does, null, at, not told)

# The thing isn't there any more: in a hand, or in pieces.
func goes(number: int) -> void:
	var b: Variant = things.get(number)
	things.erase(number)
	flights = flights.filter(func(f: Dictionary) -> bool: return f.number != number)
	leaks.erase(number)
	if is_instance_valid(b):
		b.remove_from_group("gibs")
		b.queue_free()

# --- What some things do. ours: this machine decides what happens to enemies ---

# Enemies in the cloud see nothing for a while.
func blinds(at: Vector3, reach: float, secs: float) -> void:
	for e: Node3D in arena.near(at + Vector3.DOWN * 0.9, reach):
		if e.health > 0 and e.rising <= 0 and not e.boss:
			e.lose_track(secs)
			e.stagger((e.position - at).normalized(), 4)

func cloud(at: Vector3, color: String, many: int, wide: float, lasts: float) -> void:
	arena.only_here(func() -> void:
		var puff = arena.burst(at, Color(color), many, 0.42 * wide)
		puff.smoke = true
		puff.direction = Vector3.UP
		puff.spread = 180
		puff.slowest = 0.6 * wide
		puff.fastest = 3.4 * wide
		puff.damping = 2.6
		puff.gravity = 0.15
		puff.life = lasts
		puff.smallest = 0.4)

func does_ashes(_b: Variant, at: Vector3, ours: bool) -> void:
	cloud(at, "8a867c", 34, 1.0, 2.6)
	if ours:
		blinds(at, 2.8, 3.0)

func does_oil(_b: Variant, at: Vector3, ours: bool) -> void:
	arena.play("wood_flare", at)
	arena.city.kaboom.flame(at, 0.5, 10)
	if ours:
		arena.blaze.heat(at, 2.2, 1.0)
		for e: Node3D in arena.near(at + Vector3.DOWN * 0.6, 1.9):
			if e.health > 0 and not e.giant:
				arena.player.smith.light(e, 3.5, int(26 * sqrt(Arena.Enemy.toughness(arena.wave))))

func does_petrol(_b: Variant, at: Vector3, ours: bool) -> void:
	does_oil(null, at, ours)
	if ours:
		arena.blast(at, 3.6, int(150 * sqrt(Arena.Enemy.toughness(arena.wave))))
		arena.blaze.heat(at, 3.6, 0.9)

func does_bursts(_b: Variant, at: Vector3, ours: bool) -> void:
	if ours:
		arena.blast(at, 5.2, int(330 * sqrt(Arena.Enemy.toughness(arena.wave))))

# Cold white powder: puts out every fire around, and nobody in the cloud sees anything.
func does_foam(_b: Variant, at: Vector3, ours: bool) -> void:
	arena.play("foam_burst", at)
	cloud(at, "dfe6e8", 60, 1.5, 3.6)
	cloud(at + Vector3.UP * 0.4, "c8d2d6", 30, 1.0, 4.6)
	for cell: Vector2i in arena.blaze.cells.keys(): # on every machine
		if arena.blaze.spot(cell).distance_to(at) < 5.0:
			arena.blaze.ends(cell, true)
	if ours:
		blinds(at, 4.2, 5.0)
		for e: Node3D in arena.near(at + Vector3.DOWN * 0.9, 3.0):
			e.chill(0.35, 0, 100)

# A brain lies there, and the enemies come and want the brain.
func does_brain(_b: Variant, at: Vector3, ours: bool) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Arena.box_mesh(Vector3(0.12, 0.1, 0.15))
	var b: RigidBody3D = arena.gib_body(m, Transform3D(Basis(), at), AABB(-Vector3(0.06, 0.05, 0.075), Vector3(0.12, 0.1, 0.15)), Vector3.UP * 1.5, Arena.matte(Color("c87a80")))
	b.set_meta("flesh", true)
	if ours:
		call_to(b, CALLS.brain)

# The bell rings with every bump, and the dead come to a bell.
func does_rings(b: Variant, at: Vector3, ours: bool) -> void:
	arena.play("hand_bell", at, randf_range(0.96, 1.05), clampf(b.linear_velocity.length() * 1.5 - 13, -14, 1) if is_instance_valid(b) else -6)
	if ours and b:
		call_to(b, CALLS.bell)

# Enemies nearby run to that thing for so many seconds, and forget the player.
func call_to(b: Node3D, secs: float) -> void:
	for l: Dictionary in lures:
		if is_same(l.b, b):
			l.left = secs
			return
	var who := []
	for e: Node3D in arena.near(b.global_position, CALLS.reach):
		if e.health > 0 and not e.boss and not e.giant and e.rising <= 0 and not e.parts and e.called == Vector3.INF and e.lives_here() and e.kind not in ["crow", "leech", "gargoyle", "floater"]:
			who.append(e)
			e.hark(randf_range(0.3, 0.8))
	if who:
		lures.append({b = b, who = who, left = secs})

func calls(delta: float) -> void:
	for l: Dictionary in lures.duplicate():
		l.left -= delta
		var there: bool = is_instance_valid(l.b) and l.b.is_inside_tree()
		for e: Variant in l.who:
			if is_instance_valid(e):
				e.called = l.b.global_position * FLAT + Vector3.UP * e.position.y if there and l.left > 0 and not e.minds(arena.player.position) else Vector3.INF
		if not there or l.left <= 0:
			lures.erase(l)

func calls_off() -> void:
	for l: Dictionary in lures:
		for e: Variant in l.who:
			if is_instance_valid(e):
				e.called = Vector3.INF
	lures.clear()

# --- A bucket over the eyes ---

func can_wear(e: Node3D) -> bool:
	return e.health > 0 and e.kind in Arena.Enemy.PEOPLE and not e.parts and e.pieces.size() > 1 and not e.pieces[1].has("gone") and hats.all(func(h: Dictionary) -> bool: return not is_same(h.e, e))

# Down over the face, and the enemy stumbles about and hits at nothing.
func puts_on(e: Node3D, kind: String, number: int, told := false) -> void:
	goes(number)
	if not told:
		tell(["hat", number, e.tag, kind])
		e.stagger(e.position - arena.player.position, 7)
		e.lose_track(HATS)
	var on := look(kind)
	on.position = Vector3(0, 0.12, 0) if kind == "bucket" else Vector3(0, 0.3, 0)
	on.basis = Basis.from_euler(Vector3(PI if kind == "bucket" else 0.1, randf() * TAU, randf_range(-0.12, 0.12)))
	on.scale = Vector3.ONE * (1.32 if kind == "bucket" else 1.15)
	e.pieces[1].mesh.add_child(on)
	hats.append({e = e, look = on, kind = kind, left = HATS, number = number, mine = not told})
	arena.play("pail_head", e.position + Vector3.UP * 1.6, 1.0 if kind == "bucket" else 0.74)

# The hands get the bucket off in the end.
func wears_out(delta: float) -> void:
	for h: Dictionary in hats.duplicate():
		h.left -= delta
		var worn: bool = is_instance_valid(h.look) and is_instance_valid(h.e) and h.e.health > 0
		if worn and h.left > 0:
			continue
		hats.erase(h)
		if not is_instance_valid(h.look) or not h.look.is_inside_tree():
			continue
		var from: Transform3D = h.look.global_transform.orthonormalized()
		h.look.queue_free()
		if h.mine:
			sends(h.number, h.kind, 0, from, Vector3(randf_range(-2, 2), 2.5, randf_range(-2, 2)), Vector3(4, 2, 3))

# --- Shots and blasts ---

# A bullet meets a thing. Pots and bottles break, and a gas bottle hisses for a moment before the bang.
func shot(b: RigidBody3D, at: Vector3, dir: Vector3, force: float) -> void:
	var t := about(b.get_meta("thing"))
	var number: int = b.get_meta("number", -1)
	if number not in things:
		return
	if t.get("does") in ["bursts", "petrol"]:
		if number not in leaks:
			leaks[number] = 0.9
			arena.play_for_all("gas_whistle", at)
			wakes(b)
			b.apply_impulse((dir * 1.5 + Vector3.UP * 2.0) * b.mass, at - b.global_position)
		return
	if t.tough < 9.0:
		breaks(number, b.global_position, dir * 0.8)
		return
	wakes(b)
	b.apply_impulse((dir * force * 1.6 + Vector3.UP * 2) * minf(b.mass, 4.0), (at - b.global_position) * 0.5)
	arena.play_for_all(t.sounds[1], at)
	if t.get("does") == "rings":
		does_rings(b, at, true)

# Every machine hears of every blast, but only the machine that made the blast breaks things.
func blasted(at: Vector3, reach: float, damage: int) -> void:
	for n: int in things.keys():
		var b: Variant = things[n]
		if not is_instance_valid(b) or b.global_position.distance_to(at) > reach:
			continue
		var t := about(b.get_meta("thing"))
		if t.get("does") in ["bursts", "petrol"]:
			leaks[n] = minf(leaks.get(n, 9.0), randf_range(0.12, 0.3))
		elif t.tough < 9.0 and damage >= 50:
			breaks(n, b.global_position, (b.global_position - at).normalized())
			continue
		wakes(b)
		b.apply_central_impulse(((b.global_position - at).normalized() * 6 + Vector3.UP * 4) * b.mass)

# --- Hands ---

# The nearest thing right before the player that the player looks at, or that flies by. Heads of the dead are things, too.
func finds(me: CharacterBody3D, near: float) -> Node3D:
	var eyes: Vector3 = me.camera.global_position
	var out: Vector3 = -me.camera.global_basis.z
	var best: Node3D
	var least := 0.42
	for b: Variant in things.values() + get_tree().get_nodes_in_group("gibs").filter(is_head):
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			continue
		var to: Vector3 = b.global_position - eyes
		var flying: bool = not b.freeze and b.linear_velocity.length() > 4
		if to.length() > near + 0.9 * float(flying) or absf(b.global_position.y - me.position.y - 0.9) > 1.4:
			continue
		var off := out.angle_to(to) - 0.12 - 0.35 * float(flying)
		if off < least:
			least = off
			best = b
	return best

static func is_head(b: Node3D) -> bool:
	return b.has_meta("pieces") and b.get_meta("pieces")[0] == 1 and b.has_meta("of_kind") and b.get_meta("of_kind")[0] in Club.KINDS and not b.has_meta("thing") and (not b.has_meta("stray") or b.get_meta("stray").mood == "lies")

# The thing is in the player's hands now, and nowhere else: [what, whose head, where].
func takes(b: RigidBody3D) -> Array:
	var from := b.global_transform.orthonormalized()
	if not b.has_meta("thing"):
		var of: Array = b.get_meta("of_kind")
		b.remove_from_group("gibs")
		b.queue_free()
		tell(["head", from.origin])
		return ["head", Club.code_for(of[0], of[1], 0), from]
	var number: int = b.get_meta("number")
	tell(["take", number])
	var got := [b.get_meta("thing"), b.get_meta("code"), from]
	goes(number)
	return got

# The thing leaves the player's hands. Friends see the same flight.
func sends(number: int, kind: String, code: int, from: Transform3D, speed: Vector3, spin: Vector3) -> RigidBody3D:
	tell(["throw", number, kind, code, from.origin, from.basis.get_euler(), speed, spin])
	return throws(number, kind, code, from, speed, spin, true)

# --- Friends ---

func tell(v: Array) -> void:
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("thing", v)

const SAYS := {take = [TYPE_INT], head = [TYPE_VECTOR3], breaks = [TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3], rests = [TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3], hat = [TYPE_INT, TYPE_INT, TYPE_STRING],
	throw = [TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_VECTOR3]}

func hear(v: Array) -> void:
	if v.is_empty() or not v[0] is String or v[0] not in SAYS or not arena.Coop.fits(v.slice(1), SAYS[v[0]]):
		return
	match v[0]:
		"take": goes(v[1])
		"head":
			var heads := get_tree().get_nodes_in_group("gibs").filter(func(b: Node3D) -> bool: return is_head(b) and b.global_position.distance_to(v[1]) < 2.0)
			if heads:
				heads[0].remove_from_group("gibs")
				heads[0].queue_free()
		"breaks": breaks(v[1], v[2], v[3].limit_length(2), true)
		"rests":
			var b: Variant = things.get(v[1])
			if is_instance_valid(b) and b.global_position.distance_to(v[2]) > 0.3:
				b.global_transform = Transform3D(Basis.from_euler(v[3]), v[2])
				b.linear_velocity = Vector3.ZERO
				b.reset_physics_interpolation()
			flights = flights.filter(func(f: Dictionary) -> bool: return f.number != v[1])
		"hat":
			var e: Variant = arena.coop.anyone(v[2])
			if e and is_instance_valid(e) and THINGS.get(v[3], {}).get("does") == "hat" and can_wear(e):
				puts_on(e, v[3], v[1], true)
		"throw":
			if v[2] in THINGS or v[2] == "head":
				goes(v[1])
				throws(v[1], v[2], clampi(v[3], 0, 255), Transform3D(Basis.from_euler(v[5]), v[4]), v[6].limit_length(30), v[7].limit_length(40), false)

# For a friend who comes in the middle: which things of the floor are gone, and where the rest lies that has moved.
func list() -> Array:
	var laid: Array = arena.level.get_meta("loose", [])
	var gone := range(laid.size()).filter(func(k: int) -> bool: return not is_instance_valid(things.get(k)))
	var moved := []
	for n: int in things:
		var b: Variant = things[n]
		if is_instance_valid(b) and not b.freeze:
			moved.append([n, b.get_meta("thing"), b.get_meta("code"), b.global_position, b.global_basis.get_euler()])
	return [gone, moved]

func again(v: Variant) -> void:
	if not v is Array or v.size() != 2 or not v[0] is Array or not v[1] is Array:
		return
	for n: Variant in v[0]:
		if n is int:
			goes(n)
	for m: Variant in v[1].slice(0, 80):
		if m is Array and arena.Coop.fits(m, [TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3]) and (m[1] in THINGS or m[1] == "head"):
			goes(m[0])
			throws(m[0], m[1], clampi(m[2], 0, 255), Transform3D(Basis.from_euler(m[4]), m[3]), Vector3.ZERO, Vector3.ZERO, false)

# For the console: one of each kind around the player, or only what the player asks for.
func brings(what: String) -> String:
	if not is_instance_valid(arena.level) or arena.wave < 1:
		return "Not now"
	var kinds := THINGS.keys().filter(func(kind: String) -> bool: return what == "" or kind.begins_with(what) or what in THINGS[kind].name)
	if not kinds:
		return "Which thing? " + ", ".join(THINGS.keys())
	var me: CharacterBody3D = arena.player
	var laid := 0
	for k in kinds.size():
		for far: float in [2.2, 3.0, 1.5]:
			var at: Vector3 = me.position + (-me.basis.z).rotated(Vector3.UP, k * TAU / kinds.size()) * (far + 0.7 * (k % 2))
			if arena.map.get(arena.cell_of(at), " ") == "." and not arena.ray(me.position + Vector3.UP, at + Vector3.UP * 0.6, Arena.WORLD):
				throws(randi_range(1000, 1 << 30), kinds[k], 0, Transform3D(Basis(Vector3.UP, randf() * TAU), at + Vector3.UP * (size_of(kinds[k]).y / 2 + 0.05)), Vector3.ZERO, Vector3.ZERO, true)
				laid += 1
				break
	return "F takes, V throws, F puts down again" if laid else "No room here"
