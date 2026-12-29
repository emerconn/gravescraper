extends Node3D
# The stand that sells a gun (shop.gd): what is left of an armoury's wall. A pegboard in a frame of heavy timber, with a caged lamp over the board and a caged
# chest full of ammunition below. The gun on sale lies in two padded cradles in the middle. Around that gun hang what the looters didn't want, and the
# painted outlines of the guns the looters took. Where everything goes depends on the gun on sale: nothing ever hangs before or behind the gun.

const Arena := preload("res://game/arena.gd")
const Guns := preload("res://game/guns.gd")
const Dressing := preload("res://game/dressing.gd")
const LONG := 1.4 # metres, the gun on sale
const MIDDLE := 1.38 # and how high the gun's middle is,
const ROW := 1.66 # unless the gun would reach over this line: over the line hang other guns
const FACE := -0.14 # the front of the pegboard
const OFF := 0.035 # and how far before the board the gun lies
const BOARD := Rect2(-0.74, 0.74, 1.48, 1.28) # the pegboard, seen from the front
const STEP := 0.07 # from one hole of the board to the next
# How far each layer of paint and dirt stands out before the board, in metres. The board and all layers are drawn up to a millimetre bigger (`hair` in boxes.gd).
const DIRT := 0.002
const LINES := 0.0044
const INSIDE := 0.0068
const HOLES := 0.0095
const DRY := 0.0108 # blood
const PAD := 0.055 # how wide a cradle is
const STRIP := 0.02 # the undersides of guns are measured in strips as wide as that
const STRIPS := 75
const PALE := ["8d8672", "837c69", "918a75"] # the board's paint, sheet by sheet
const LINE := "332c22" # the outline of the gun on sale,
const FAINT := "554c3c" # and of the other guns
const WOODS := ["4a321c", "553a21", "432c18", "5c4026"]
const STEEL := "6a7076"
const IRON := "35393d"
const BLOOD := "5e0c0a"

var shop: Node3D
var sells := "" # which gun
var gun: Node3D # that gun, in the cradles
var tag: Label3D # what the gun costs, on a tag from a dead man's toe
var held: Node3D # the cradles, and everything else that depends on the gun on sale
var paint := Dressing.new({}, 0) # what has been added so far

func _init(of: Node3D) -> void:
	shop = of
	frame()
	board()
	chest()
	bench()
	posts()
	lamp()
	toe_tag()
	Arena.batch(self, paint.boxes)
	paint.boxes = []
	Arena.hard(shop, [[Vector3(-0.97, 1.09, -0.05), Vector3(0.14, 2.18, 0.4)], [Vector3(0.97, 1.09, -0.05), Vector3(0.14, 2.18, 0.4)], [Vector3(0, 2.22, -0.04), Vector3(2.18, 0.29, 0.42)], [Vector3(0, 2.385, -0.03), Vector3(2.24, 0.05, 0.47)],
		[Vector3(0, 1.38, -0.21), Vector3(1.84, 1.46, 0.07)], [Vector3(0, 1.38, -0.16), Vector3(1.52, 1.32, 0.045)], [Vector3(0, 0.63, 0.005), Vector3(2.14, 0.06, 0.525)], [Vector3(0, 0.3, -0.03), Vector3(1.8, 0.6, 0.4)], [Vector3(0, 2.475, 0.4), Vector3(1.36, 0.09, 0.15)]])

func _physics_process(_delta: float) -> void:
	shows()

# A gun that the player carries is gone from the rack, and only the cradles and the outline are left, until the player has no such gun any more (the user). Only set when
# the answer changes, or every lamp nearby would draw all shadows anew.
func shows() -> void:
	var there: bool = shop.arena.player.loadout.owned(sells).is_empty()
	var says: String = "$%s" % Guns.ALL[sells].get("price", "?") if there else "TAKEN"
	if gun.visible != there or tag.text != says:
		gun.visible = there
		tag.text = says

# --- One block after another ---

func wood(at: Vector3, size: Vector3, color: String, turn := Vector3.ZERO) -> void:
	paint.add(size, at, paint.coated(color), turn)

func steel(at: Vector3, size: Vector3, color := STEEL, turn := Vector3.ZERO) -> void:
	paint.add(size, at, paint.paint(color, 0.4), turn)

func frame() -> void:
	for x: float in [-0.97, 0.97]:
		wood(Vector3(x, 1.09, -0.05), Vector3(0.14, 2.18, 0.4), WOODS[0])
		for y: float in [0.12, 0.8, 1.94]: # straps of iron round the posts, with a bolt each
			steel(Vector3(x, y, -0.05), Vector3(0.156, 0.07, 0.416), IRON)
			steel(Vector3(x, y, 0.163), Vector3(0.028, 0.028, 0.014), STEEL)
	wood(Vector3(0, 2.22, -0.04), Vector3(2.18, 0.29, 0.42), WOODS[2]) # the beam that the name is on
	wood(Vector3(0, 2.385, -0.03), Vector3(2.24, 0.05, 0.47), WOODS[3])
	for x: float in [-1.02, 1.02]:
		steel(Vector3(x, 2.22, -0.04), Vector3(0.09, 0.3, 0.434), IRON)
		for y: float in [2.14, 2.3]:
			steel(Vector3(x, y, 0.183), Vector3(0.028, 0.028, 0.014), STEEL)
	wood(Vector3(0, 1.38, -0.235), Vector3(1.84, 1.46, 0.02), "1f1811")
	for k in 7: # planks behind the board, with gaps
		wood(Vector3(0.004 * (k % 3 - 1), 0.765 + k * 0.206, -0.2), Vector3(1.82, 0.196, 0.045), WOODS[(k * 3 + 1) % 4])

func board() -> void:
	var wide := BOARD.size.x / 3
	for k in 3:
		steel_sheet(Vector3(BOARD.position.x + wide * (k + 0.5), BOARD.get_center().y, FACE - 0.015), Vector3(wide - 0.004, BOARD.size.y, 0.03), PALE[k])
	for side: float in [-1.0, 1.0]: # angle iron round the board
		steel(Vector3(side * (BOARD.size.x / 2 + 0.008), BOARD.get_center().y, FACE - 0.012), Vector3(0.03, BOARD.size.y + 0.046, 0.05), IRON)
		steel(Vector3(0, BOARD.get_center().y + side * (BOARD.size.y / 2 + 0.008), FACE - 0.013), Vector3(BOARD.size.x - 0.016, 0.03, 0.05), IRON)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for x in int(BOARD.size.x / STEP) - 1: # holes for the pegs
		for y in int(BOARD.size.y / STEP) - 1:
			on_board(BOARD.position + Vector2(0.075 + x * STEP, 0.08 + y * STEP), Vector2(0.014, 0.014), HOLES, "2b271f")
	for k in 26: # the paint has come off, and rust runs down from there
		var at := Vector2(rng.randf_range(-0.7, 0.7), rng.randf_range(0.8, 1.98))
		var size := Vector2(rng.randf_range(0.015, 0.07), rng.randf_range(0.015, 0.05))
		on_board(at, size, DIRT + 0.0006 + 0.00002 * k, ["7a6a50", "5a4632", "8a7a5c"][k % 3])
		if k % 3 == 0:
			var runs := rng.randf_range(0.05, 0.16)
			on_board(at + Vector2(0.004, -size.y / 2 - runs / 2), Vector2(0.012, runs), DIRT + 0.00002 * k, "7d6040")
	for hit: Vector2 in [Vector2(-0.66, 1.62), Vector2(0.31, 1.95), Vector2(0.69, 1.2), Vector2(-0.17, 0.79), Vector2(0.6, 0.86)]: # and a looter has shot at the board
		on_board(hit, Vector2(0.05, 0.046), DRY + 0.0014, "d8d2c0")
		on_board(hit + Vector2(0.002, 0), Vector2(0.026, 0.026), DRY + 0.003, "0c0b09")
	for k in 22: # dirt from below and from the corners
		var x := -0.7 + (k * 5 % 22) * 0.0667
		var high := 0.05 + 0.09 * absf(x) + rng.randf() * 0.09
		on_board(Vector2(x, BOARD.position.y + high / 2), Vector2(0.066, high), DIRT + 0.0015 + 0.00002 * k, ["5e5545", "6b6150", "544b3c"][k % 3])
	smear(Vector2(0.55, 1.13), rng)
	for k in 30: # and blood flew over the board from the left, long ago
		var far := rng.randf()
		var drop := lerpf(0.05, 0.012, far) * rng.randf_range(0.6, 1.3)
		on_board(Vector2(-0.68 + far * 0.7, 1.52 + rng.randf_range(-0.1, 0.16) + far * 0.16), Vector2(drop * 1.5, drop), DRY + 0.00003 * k, BLOOD if k % 3 else "46100c")

# A bloody hand held on to the board, and slid down.
func smear(at: Vector2, rng: RandomNumberGenerator) -> void:
	on_board(at, Vector2(0.09, 0.08), DRY + 0.0005, BLOOD)
	for k in 4:
		on_board(at + Vector2(-0.036 + k * 0.024, 0.07 - 0.012 * absf(1.5 - k)), Vector2(0.017, 0.07), DRY + 0.0003, BLOOD)
		var runs := rng.randf_range(0.12, 0.3)
		on_board(at + Vector2(-0.034 + k * 0.022, -0.03 - runs / 2), Vector2(0.016, runs), DRY + 0.00003 * k, "46100c" if k % 2 else BLOOD)

# Something flat on the board: how far the front stands out before the board.
func on_board(at: Vector2, size: Vector2, out: float, color: String, turn := 0.0) -> void:
	paint.add(Vector3(size.x, size.y, out), Vector3(at.x, at.y, FACE + out / 2), paint.paint(color, 0.0, "worn"), Vector3(0, 0, turn))

# Painted or bare, but dull: a surface that shines would be black wherever no lamp shines on the surface.
func steel_sheet(at: Vector3, size: Vector3, color: String) -> void:
	paint.add(size, at, paint.paint(color, 0.0, "worn"))

# Under the bench: cans, crates and cartridges behind bars, with a chain and a padlock. A looter has tried to bend the bars apart.
func chest() -> void:
	wood(Vector3(0, 0.05, 0.0), Vector3(1.8, 0.1, 0.42), WOODS[2])
	wood(Vector3(0, 0.34, -0.215), Vector3(1.8, 0.52, 0.03), "241b12")
	wood(Vector3(0, 0.335, -0.02), Vector3(1.8, 0.022, 0.34), WOODS[1])
	for k in 6: # what is in there: cans below, and boxes of cartridges on the shelf
		var x := -0.74 + k * 0.29
		var high: float = [0.17, 0.2, 0.15][k % 3]
		wood(Vector3(x, 0.1 + high / 2, -0.03 + 0.03 * (k % 2)), Vector3(0.2, high, 0.24), ["3e4a30", "5a2a1c", "44503a"][k % 3], Vector3(0, 0.12 * (k % 3 - 1), 0))
		wood(Vector3(x, 0.112 + high, -0.03 + 0.03 * (k % 2)), Vector3(0.212, 0.024, 0.252), ["4a5838", "6e3524", "525e46"][k % 3], Vector3(0, 0.12 * (k % 3 - 1), 0))
		steel(Vector3(x, 0.13 + high, -0.03 + 0.03 * (k % 2)), Vector3(0.09, 0.014, 0.02), IRON)
		if k != 3: # one is missing
			for y in 1 + k % 2:
				wood(Vector3(x + 0.03, 0.387 + y * 0.083, -0.02), Vector3(0.19, 0.08, 0.13), ["8a2a1c", "a8843c", "3c5a66"][(k + y) % 3], Vector3(0, 0.2 * (y - 0.5), 0))
				wood(Vector3(x + 0.03, 0.387 + y * 0.083, 0.0), Vector3(0.1, 0.05, 0.102), "d6c9a4", Vector3(0, 0.2 * (y - 0.5), 0)) # the label
	for k in 19: # the bars
		var x := -0.855 + k * 0.095
		var bent := 0.16 if k == 13 else -0.13 if k == 12 else 0.0
		steel(Vector3(x, 0.35, 0.16), Vector3(0.014, 0.52, 0.014), STEEL if k % 4 else IRON, Vector3(0, 0, bent))
	for y: float in [0.115, 0.36, 0.585]:
		steel(Vector3(0, y, 0.166), Vector3(1.8, 0.026, 0.02), IRON)
	for x: float in [-0.045, 0.045]: # the two doors meet here
		steel(Vector3(x, 0.35, 0.169), Vector3(0.03, 0.5, 0.022), IRON)
	for k in 9: # the chain goes through both doors, and hangs down
		var at := Vector3(-0.12 + k * 0.03, 0.44 - 0.055 * sin(k / 8.0 * PI), 0.19)
		steel(at, Vector3(0.034, 0.016, 0.012) if k % 2 else Vector3(0.028, 0.012, 0.022), STEEL, Vector3(0, 0, -0.35 + k * 0.09))
	steel(Vector3(0, 0.355, 0.192), Vector3(0.05, 0.04, 0.012), STEEL)
	wood(Vector3(0, 0.305, 0.195), Vector3(0.085, 0.075, 0.032), "b8892f") # the padlock
	wood(Vector3(0, 0.302, 0.2125), Vector3(0.014, 0.026, 0.004), "14110c")

# On the bench lies what a gunsmith left when the dead came in.
func bench() -> void:
	for k in 3:
		wood(Vector3(0.004 * (k - 1), 0.63, -0.17 + k * 0.176), Vector3(2.14, 0.06, 0.172), WOODS[[1, 3, 0][k]])
	steel(Vector3(0, 0.625, 0.271), Vector3(2.12, 0.036, 0.008), IRON) # the front edge is shod with iron
	for k in 5: # boxes of cartridges in a pile, and one that lies open
		var at := Vector3(-0.77 + (k % 3) * 0.13 + 0.05 * (k / 3), 0.7 + (k / 3) * 0.084, 0.03 + 0.02 * (k % 2))
		wood(at, Vector3(0.12, 0.08, 0.17), ["8a2a1c", "a8843c", "3c5a66"][k % 3], Vector3(0, 0.1 * (k % 3 - 1), 0))
		wood(at + Vector3(0, 0, 0.004), Vector3(0.07, 0.046, 0.17), "d6c9a4", Vector3(0, 0.1 * (k % 3 - 1), 0))
	wood(Vector3(-0.3, 0.68, 0.12), Vector3(0.18, 0.04, 0.12), "a8843c", Vector3(0, 0.25, 0))
	for k in 10:
		wood(Vector3(-0.3, 0.7, 0.12) + Vector3((k % 5 - 2) * 0.032, 0.004 * (k % 3), (k / 5) * 0.045 - 0.022).rotated(Vector3.UP, 0.25), Vector3(0.018, 0.03, 0.018), "c89a3c", Vector3(0, 0.25, 0))
	for k in 7: # and some rolled away
		wood(Vector3(-0.14 + 0.055 * k + 0.02 * (k % 2), 0.669, 0.2 - 0.03 * (k * 3 % 4)), Vector3(0.05, 0.017, 0.017), "c89a3c" if k % 3 else "a3201a", Vector3(0, k * 1.3, 0))
	for k in 3: # magazines lean on the board, with the first cartridge on top
		var lean := Vector3(-0.22, 0.12 * (k - 1), 0)
		var at := Vector3(0.27 + k * 0.1, 0.75, -0.06)
		steel(at, Vector3(0.036, 0.18, 0.075), [IRON, "4a5058", IRON][k], lean)
		steel(at + Vector3(0, -0.082, 0.018), Vector3(0.044, 0.018, 0.084), STEEL, lean)
		wood(at + Vector3(0, 0.094, -0.022), Vector3(0.016, 0.018, 0.06), "c89a3c", lean)
	wood(Vector3(0.24, 0.664, 0.15), Vector3(0.24, 0.01, 0.17), "8a8068", Vector3(0, 0.4, 0)) # a rag, and what was wiped off with the rag
	wood(Vector3(0.21, 0.668, 0.16), Vector3(0.13, 0.008, 0.09), BLOOD, Vector3(0, 0.7, 0))
	steel(Vector3(-0.08, 0.725, -0.04), Vector3(0.07, 0.13, 0.05), "7a2a1c") # oil
	steel(Vector3(-0.08, 0.81, -0.04), Vector3(0.018, 0.05, 0.018), STEEL)
	skull(Vector3(0.74, 0.66, 0.05), -0.35)

# A gunsmith who stayed, with the hole between the eyes.
func skull(at: Vector3, turn: float) -> void:
	var on := Transform3D(Basis(Vector3.UP, turn), at)
	for b: Array in [[Vector3(0, 0.115, -0.01), Vector3(0.15, 0.12, 0.17), "a89c7a"], [Vector3(0, 0.178, -0.015), Vector3(0.12, 0.02, 0.13), "b0a482"], [Vector3(0, 0.045, 0.012), Vector3(0.105, 0.05, 0.12), "988c6c"], [Vector3(0, 0.012, 0.02), Vector3(0.11, 0.024, 0.11), "8c8062"],
			[Vector3(-0.036, 0.105, 0.0712), Vector3(0.042, 0.042, 0.01), "100c08"], [Vector3(0.036, 0.105, 0.0712), Vector3(0.042, 0.042, 0.01), "100c08"], [Vector3(0, 0.068, 0.0706), Vector3(0.02, 0.026, 0.01), "100c08"], [Vector3(0.012, 0.155, 0.0718), Vector3(0.022, 0.022, 0.01), "100c08"], [Vector3(0.012, 0.134, 0.0722), Vector3(0.01, 0.026, 0.008), BLOOD],
			[Vector3(-0.03, 0.032, 0.073), Vector3(0.018, 0.02, 0.008), "b8ac8a"], [Vector3(-0.004, 0.032, 0.0734), Vector3(0.018, 0.02, 0.008), "b8ac8a"], [Vector3(0.036, 0.032, 0.0727), Vector3(0.018, 0.02, 0.008), "b8ac8a"]]:
		paint.boxes.append([on * Transform3D(Basis(), b[0]), b[1], paint.coated(b[2])])

# On the left post hang a bandolier and a sling. On the right post is a handcuff, and in the handcuff is what is left of a looter.
func posts() -> void:
	steel(Vector3(-0.97, 1.8, 0.19), Vector3(0.022, 0.022, 0.09), STEEL)
	steel(Vector3(-0.97, 1.815, 0.232), Vector3(0.022, 0.05, 0.014), STEEL)
	for side: float in [-1.0, 1.0]:
		wood(Vector3(-0.97 + side * 0.035, 1.44, 0.172), Vector3(0.05, 0.7, 0.016), ["3a2414", "46301c"][int(side > 0)], Vector3(0, 0, side * 0.05))
	wood(Vector3(-0.97, 1.09, 0.173), Vector3(0.12, 0.05, 0.018), "3a2414")
	for k in 9: # shells in loops
		var at := Vector3(-0.932 + 0.0035 * (4 - k), 1.72 - k * 0.07, 0.19)
		wood(at, Vector3(0.066, 0.032, 0.032), "a3201a", Vector3(0, 0, 0.05))
		wood(at + Vector3(-0.04, -0.002, 0), Vector3(0.02, 0.0345, 0.0345), "c89a3c", Vector3(0, 0, 0.05))
	steel(Vector3(0.97, 1.7, 0.158), Vector3(0.06, 0.06, 0.02), STEEL)
	for k in 6:
		steel(Vector3(0.97 + 0.004 * (k % 2), 1.66 - k * 0.034, 0.18), Vector3(0.014, 0.04, 0.026) if k % 2 else Vector3(0.028, 0.04, 0.012), STEEL)
	for y: float in [1.44, 1.458]:
		steel(Vector3(0.97, y, 0.2), Vector3(0.088, 0.012, 0.088), "8a9096")
	for b: Array in [[Vector3(0, 0.055, 0), Vector3(0.075, 0.07, 0.05), "5f6b48"], [Vector3(-0.024, 0.11, 0.008), Vector3(0.022, 0.05, 0.03), "5f6b48"], [Vector3(0.008, 0.115, 0.012), Vector3(0.028, 0.06, 0.03), "566240"], # a hand that still holds on to the chain,
			[Vector3(0, -0.03, 0), Vector3(0.056, 0.13, 0.05), "5f6b48"], [Vector3(0.004, -0.13, 0.002), Vector3(0.064, 0.1, 0.056), "4c5438"], [Vector3(0, -0.2, 0), Vector3(0.072, 0.06, 0.062), "6e1410"], [Vector3(-0.02, -0.25, 0.012), Vector3(0.03, 0.06, 0.02), "7c1610"], # skin and torn flesh,
			[Vector3(0.012, -0.265, -0.004), Vector3(0.022, 0.13, 0.022), "d8ceae"], [Vector3(-0.012, -0.245, -0.01), Vector3(0.018, 0.08, 0.018), "c9bd9a"]]: # and two bones
		paint.add(b[1], Vector3(0.97, 1.45, 0.2) + b[0], paint.paint(b[2], 0.0, "worn"), Vector3(0, 0.3, 0.04))
	for run: Array in [[-0.012, 0.34, 0.03], [0.02, 0.24, 0.018], [0.041, 0.12, 0.014]]: # which bled down the post
		wood(Vector3(0.97 + run[0], 1.18 - run[1] / 2, 0.151), Vector3(run[2], run[1], 0.004), BLOOD)
	wood(Vector3(0.93, 0.664, 0.17), Vector3(0.16, 0.009, 0.12), BLOOD)
	steel(Vector3(-0.82, 1.98, -0.155), Vector3(0.016, 0.016, 0.06), STEEL) # cleaning rods beside the board
	for k in 2:
		steel(Vector3(-0.83 + k * 0.03, 1.42 + 0.06 * k, -0.152 + 0.004 * k), Vector3(0.009, 1.1, 0.009), ["a8843c", STEEL][k], Vector3(0, 0, 0.012 * (1 - k * 2)))
		wood(Vector3(-0.83 + k * 0.03 + 0.007 * (1 - 2 * k), 0.85 + 0.06 * k, -0.152), Vector3(0.024, 0.09, 0.024), ["6e5a2e", "1c1a18"][k])

# The light that says from afar what is sold here: a tube in a cage, on two arms over the beam.
func lamp() -> void:
	for x: float in [-0.5, 0.5]:
		steel(Vector3(x, 2.45, 0.0), Vector3(0.035, 0.1, 0.035), IRON)
		steel(Vector3(x, 2.5, 0.19), Vector3(0.034, 0.03, 0.44), IRON)
	steel(Vector3(0, 2.49, 0.4), Vector3(1.36, 0.04, 0.15), IRON)
	for x: float in [-0.665, 0.665]:
		steel(Vector3(x, 2.452, 0.4), Vector3(0.034, 0.07, 0.13), IRON)
	for k in 12: # the cage
		var x := -0.605 + k * 0.11
		steel(Vector3(x, 2.405, 0.4), Vector3(0.009, 0.009, 0.12), STEEL)
		for z: float in [-0.056, 0.056]:
			steel(Vector3(x, 2.436, 0.4 + z), Vector3(0.009, 0.07, 0.009), STEEL)
	var color := Color(shop.COLORS.gun)
	shop.add_child(Arena.mesh_box(Vector3(1.28, 0.05, 0.07), Arena.glow(color, 4), Vector3(0, 2.443, 0.4)))
	shop.light(color.lerp(Color("ffe2b0"), 0.2), Vector3(0, 2.0, 0.95))
	shop.get_child(-1).light_energy = 1.7 # brighter than the other stands: the wood is dark, and from ten metres the rack was only a shadow beside the medicine cabinet

# Hangs from the beam on a string, high enough that the tag never hides the gun.
func toe_tag() -> void:
	steel(Vector3(0.66, 2.09, 0.18), Vector3(0.018, 0.018, 0.03), STEEL)
	for side: float in [-1.0, 1.0]:
		wood(Vector3(0.66 + side * 0.012, 2.052, 0.187), Vector3(0.005, 0.08, 0.005), "b59a62", Vector3(0, 0, side * 0.3))
	wood(Vector3(0.66, 1.965, 0.188), Vector3(0.25, 0.115, 0.007), "b8a67c", Vector3(0, 0, -0.06))
	wood(Vector3(0.761, 1.925, 0.1885), Vector3(0.05, 0.03, 0.007), BLOOD, Vector3(0, 0, -0.06))
	steel(Vector3(0.66, 2.012, 0.1885), Vector3(0.022, 0.016, 0.009), IRON)
	tag = shop.label("", Color("2a1610"), Vector3(0.66, 1.957, 0.194))
	tag.rotation.z = -0.06
	tag.pixel_size = 0.0019
	tag.outline_size = 0

# --- The gun on sale, and what hangs around that gun ---

# The gun lies in the cradles from now on. Everything around the gun is made anew, too.
func holds(id: String) -> Node3D:
	sells = id
	if gun:
		gun.queue_free()
		held.queue_free()
	gun = Guns.displayed(id, 0, LONG)
	var high := Guns.extent(gun).size.y
	gun.position = Vector3(0, minf(MIDDLE, ROW - high / 2) if high < 0.8 else MIDDLE, FACE + OFF + gun.get_meta("thick") / 2)
	shop.add_child(gun)
	var on: Transform3D = gun.transform * gun.get_child(0).transform
	var mine := parts_of(id, on)
	outline(mine, LINE)
	cradles(id, mine)
	leftovers(id, mine)
	held = Node3D.new()
	add_child(held)
	Arena.batch(held, paint.boxes)
	paint.boxes = []
	shows()
	return gun

# Each block of a gun on the wall: [where, size, the block's line in armory.gd].
static func parts_of(id: String, on: Transform3D) -> Array:
	return Guns.Armory.MODELS[id].parts.map(func(b: Array) -> Array: return [on * Transform3D(Basis.from_euler(b[4] if b.size() > 4 else Vector3.ZERO), b[2]), b[1], b])

static func room_of(parts: Array) -> AABB:
	var all := AABB()
	for k in parts.size():
		var scaled_: Vector3 = parts[k][1]
		var one: AABB = parts[k][0] * AABB(-scaled_ / 2, scaled_)
		all = all.merge(one) if k else one
	return all

# The underside of a gun, from left to right: how low the gun reaches in each strip of the board.
static func undersides(parts: Array) -> PackedFloat32Array:
	var low := PackedFloat32Array()
	low.resize(STRIPS)
	low.fill(INF)
	for b: Array in parts:
		var corners := range(8).map(func(k: int) -> Vector3: return b[0] * AABB(-b[1] / 2, b[1]).get_endpoint(k))
		for edge: Array in Guns.Rack.EDGES:
			var from: Vector3 = corners[edge[0]]
			var to: Vector3 = corners[edge[1]]
			if from.x > to.x:
				from = corners[edge[1]]
				to = corners[edge[0]]
			for k in range(maxi(ceili((from.x + BOARD.size.x / 2) / STRIP), 0), mini(floori((to.x + BOARD.size.x / 2) / STRIP), STRIPS - 1) + 1):
				var x := k * STRIP - BOARD.size.x / 2
				low[k] = minf(low[k], lerpf(from.y, to.y, clampf((x - from.x) / maxf(to.x - from.x, 0.0001), 0, 1)))
	return low

# Where a gun can lie on something, between two places: as level as can be, and close under the barrel. [x, y], or nothing.
static func rest(low: PackedFloat32Array, from: float, to: float) -> Array:
	var best := []
	var most := -INF
	for k in range(maxi(ceili((from + BOARD.size.x / 2) / STRIP), 1), mini(floori((to + BOARD.size.x / 2) / STRIP), STRIPS - 2) + 1):
		var least := minf(low[k - 1], minf(low[k], low[k + 1]))
		var uneven := maxf(low[k - 1], maxf(low[k], low[k + 1])) - least
		var score := least - 3 * uneven - 0.15 * absf(k * STRIP - BOARD.size.x / 2 - (from + to) / 2)
		if uneven < 1 and score > most: # nothing there is INF
			most = score
			best = [k * STRIP - BOARD.size.x / 2, least]
	return best

# Where a gun lies: before and behind the middle of the gun. The bow hangs by the upper limb, and a second peg holds the arrow.
static func rests_of(id: String, parts: Array) -> Array:
	var room := room_of(parts)
	var at := func(share: float) -> float: return room.position.x + room.size.x * share
	if id == "bow":
		var only := func(group: String) -> Array: return parts.filter(func(b: Array) -> bool: return b[2].size() > 3 and b[2][3] == group)
		return [rest(undersides(only.call("mag")), at.call(0.05), at.call(0.4)), rest(undersides(only.call("limb0")), at.call(0.5), at.call(1.0))].filter(func(r: Array) -> bool: return not r.is_empty())
	var low := undersides(parts)
	return [rest(low, at.call(0.12), at.call(0.4)), rest(low, at.call(0.6), at.call(0.88))].filter(func(r: Array) -> bool: return not r.is_empty())

# How far out the gun reaches where the gun lies on something.
static func front_at(parts: Array, at: Array) -> float:
	var out := FACE + OFF
	for b: Array in parts:
		var room: AABB = b[0] * AABB(-b[1] / 2, b[1])
		if room.position.x < at[0] + PAD / 2 and room.end.x > at[0] - PAD / 2 and room.position.y < at[1] + 0.03:
			out = maxf(out, room.end.z)
	return out

# An arm of steel on a plate, leather on the arm, and a lip so the gun can't slide off.
func cradles(id: String, parts: Array) -> void:
	for at: Array in rests_of(id, parts):
		var out := front_at(parts, at)
		var long := out - FACE
		steel(Vector3(at[0], at[1] - 0.05, FACE + 0.006), Vector3(PAD + 0.012, 0.12, 0.014), IRON)
		for y: float in [-0.095, -0.02]:
			steel(Vector3(at[0], at[1] + y, FACE + 0.014), Vector3(0.014, 0.014, 0.008), STEEL)
		steel(Vector3(at[0], at[1] - 0.025, FACE + long / 2 + 0.008), Vector3(0.026, 0.02, long + 0.016), STEEL)
		steel_sheet(Vector3(at[0], at[1] - 0.008, FACE + OFF / 2 + long / 2 + 0.002), Vector3(PAD, 0.0155, long - OFF + 0.012), "5a3a22")
		steel_sheet(Vector3(at[0], at[1] + 0.006, out + 0.012), Vector3(PAD, 0.044, 0.011), "5a3a22")
		steel(Vector3(at[0], at[1] - 0.002, out + 0.021), Vector3(0.026, 0.066, 0.009), STEEL)

# The shape of a gun, painted round with a brush: first everything a little bigger and dark, then the board's own paint inside.
func outline(parts: Array, line := FAINT) -> void:
	var flats := [] # each block as the player sees the block from the front: [where, how big, how turned]
	for b: Array in parts:
		var turned: Basis = b[0].basis
		var size: Vector3 = b[1] * turned.get_scale()
		var axes := [0, 1, 2]
		axes.sort_custom(func(k: int, n: int) -> bool: return absf(turned[k].normalized().z) < absf(turned[n].normalized().z))
		flats.append([Vector2(b[0].origin.x, b[0].origin.y), Vector2(size[axes[0]], size[axes[1]]), atan2(turned[axes[0]].y, turned[axes[0]].x)])
	flats.sort_custom(func(a: Array, b: Array) -> bool: return a[1].x * a[1].y > b[1].x * b[1].y)
	var seen := []
	for f: Array in flats: # what lies behind a larger block, like the second barrel of the sawed-off, isn't painted twice
		if not seen.any(func(o: Array) -> bool: return absf(angle_difference(o[2], f[2])) < 0.01 and Rect2(-o[1] / 2, o[1]).grow(0.002).encloses(Rect2((f[0] - o[0]).rotated(-o[2]) - f[1] / 2, f[1]))):
			seen.append(f)
	for layer in 2:
		for i in seen.size(): # the largest blocks stand out by a clear step each, or two of the same colour over each other would flicker
			on_board(seen[i][0], seen[i][1] + Vector2.ONE * (0.026 if layer == 0 else 0.0), (LINES if layer == 0 else INSIDE) + 0.0003 * maxi(6 - i, 0) + 0.00002 * (i % 9), line if layer == 0 else "7e7764", seen[i][2])

# --- What hangs around the gun on sale ---

# Above and below the gun on sale: a rusty gun that nobody wanted, and the places of guns that are gone. Whatever has no room beside the gun on sale isn't there.
func leftovers(id: String, mine: Array) -> void:
	var filled := mine.map(func(b: Array) -> Rect2: return flat(b).grow(0.03))
	var long: Array = ["sawed_off", "rifle"] if id == "rifle" or id != "sawed_off" and hash(id) % 2 else ["rifle", "sawed_off"]
	var small: Array = ["revolver", "pistol"] if id == "pistol" else ["pistol", "revolver"]
	if not hang(long[0], 0.86, Vector2(-0.27, 1.845), 0.0, true, filled):
		hang(small[0], 0.38, Vector2(-0.5, 1.83), 0.0, true, filled)
	hang(small[1], 0.38, Vector2(0.48, 1.84), 0.0, false, filled)
	hang(small[0], 0.36, Vector2(-0.5, 0.95), -0.3, true, filled)
	if not hang(long[1], 0.86, Vector2(0.24, 0.95), 0.0, false, filled):
		hang(small[1], 0.38, Vector2(0.5, 0.96), 0.0, false, filled)

static func flat(b: Array) -> Rect2:
	var room: AABB = b[0] * AABB(-b[1] / 2, b[1])
	return Rect2(room.position.x, room.position.y, room.size.x, room.size.y)

# there: the rusty gun, or only the outline and two empty pegs. False if there is no room.
func hang(id: String, long: float, at: Vector2, tilt: float, there: bool, filled: Array) -> bool:
	var plain := parts_of(id, Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO)).filter(func(b: Array) -> bool: return b[2][0] != "g" and (not there or b[2].size() < 4 or b[2][3] != "mag")) # the magazine is gone
	var room := room_of(plain)
	var big := long / room.size.x
	var on := Transform3D(Basis(Vector3.BACK, tilt) * Basis.from_scale(Vector3.ONE * big), Vector3(at.x, at.y, FACE + OFF * 0.6 + room.size.z * big / 2)) * Transform3D(Basis.IDENTITY, -room.get_center())
	var parts := plain.map(func(b: Array) -> Array: return [on * b[0], b[1], b[2]])
	for b: Array in parts:
		var place := flat(b)
		if not BOARD.grow(-0.012).encloses(place) or filled.any(func(r: Rect2) -> bool: return r.intersects(place)):
			return false
	filled.append_array(parts.map(func(b: Array) -> Rect2: return flat(b).grow(0.02)))
	outline(parts)
	for rests: Array in rests_of(id, parts):
		var out := front_at(parts, rests) - FACE if there else 0.075
		steel(Vector3(rests[0], rests[1] - 0.009, FACE + out / 2 + 0.006), Vector3(0.017, 0.017, out + 0.012), IRON)
		steel(Vector3(rests[0], rests[1] + 0.004, FACE + out + 0.012), Vector3(0.0165, 0.042, 0.012), IRON)
	if there:
		for b: Array in parts:
			var stuff: Dictionary = Guns.Armory.Forge.STUFF[b[2][0]]
			var color := Color(stuff.color)
			color = color.lerp(Color("5c3420"), 0.62).darkened(0.25) if stuff.metal > 0.05 else color.darkened(0.35)
			paint.boxes.append([b[0], b[1], paint.paint(color.to_html(false), 0.0, "worn")])
	return true
