extends Node3D
# The dead tree behind the player's grave: the player climbs out, turns round and stands before the tree. On the branches hangs what the player can nail there
# with coffin nails (nails.gd): one branch for each build, one for guns, coffins, sodas and ways up, and the kits stand at the foot. Around the tree stands a
# gravestone for each climb. What the player owns has a colour and a flame, everything else hangs there pale in the moonlight with the price in nails.
# grave.gd opens the place (the tab THE DEAD TREE) and asks `step` in every frame. The tree is only built and drawn while the player is here.

const Arena := preload("res://game/arena.gd")
const Nails := preload("res://game/nails.gd")
const Dressing := preload("res://game/dressing.gd")
const Letters := preload("res://game/letters.gd")
const Soda := preload("res://game/soda.gd")
const Guns := preload("res://game/guns.gd")
const Epitaph := preload("res://game/epitaph.gd")
const TAB := "THE DEAD TREE"
const STANDS := Vector3(0, 0, 6.4) # where the tree is, from the middle of the grave: behind the player's head. The player looks back at the tree from the far side, so the tower, the sky and the moon stand behind the tree
const AWAY := 9.4 # metres from the tree to the player,
const TALL := 1.65 # and how high the player's eyes are
const SEES := 60.0 # degrees from top to bottom
const WALKS := 2.6 # seconds from the grave to the tree
const LOOKS_AT := 4.2 # metres over the ground
const NEAR := 0.62 # metres from the thing the mouse is on
const HITS := 0.14 # seconds from nail to nail
const WORDS := 300.0 # how wide the words on the display may be
# [where, colour, reach, how bright]: the moon behind the crown draws a cold edge around the wood and whatever hangs there, a little light comes from the front, and the lantern stands by the nails.
const LIGHTS := [[Vector3(-4.0, 6.6, -1.6), "9cc4ff", 8.0, 7.0], [Vector3(4.2, 6.6, -1.6), "9cc4ff", 8.0, 7.0], [Vector3(-3.6, 2.9, -1.6), "8fb8ff", 5.5, 4.5], [Vector3(4.4, 3.0, -1.6), "8fb8ff", 5.5, 4.5], [Vector3(-3.6, 4.4, 4.4), "8fb0f0", 8.0, 1.8], [Vector3(3.8, 4.4, 4.4), "8fb0f0", 8.0, 1.8], [Vector3(-1.4, 8.3, 3.4), "b8ccf4", 6.0, 3.0], [Vector3(3.0, 8.3, 3.4), "b8ccf4", 6.0, 3.0], [Vector3(1.32, 0.62, 2.25), "ff9a40", 2.6, 1.6]]
const CHOPS := 3 # blows with the axe until the tree is bare
# Where everything hangs, as the player sees the tree: metres to the right of the trunk, and over the ground.
const HANGS := {
	digger = Vector2(-4.6, 0.42), bearer = Vector2(-3.9, 0.42), barman = Vector2(-3.2, 0.42), hanged = Vector2(-2.5, 0.42), will = Vector2(-1.8, 0.42),
	penalty = Vector2(-2.7, 2.1), trip = Vector2(-4.0, 2.0), arms = Vector2(-5.35, 1.95),
	slam = Vector2(-2.5, 3.4), chute = Vector2(-3.9, 3.45), missile = Vector2(-5.3, 3.25),
	shovel = Vector2(-1.95, 4.65), peace = Vector2(-3.3, 4.8), fourth = Vector2(-4.65, 4.65),
	silence = Vector2(-0.95, 5.75), rites = Vector2(-2.3, 6.15),
	shoulder = Vector2(0.95, 6.02), ice = Vector2(2.3, 6.15), pick = Vector2(3.6, 5.9),
	heir = Vector2(1.95, 4.65), trade = Vector2(3.3, 4.75), surprise = Vector2(4.65, 4.6),
	happy = Vector2(2.1, 3.3), encore = Vector2(3.1, 3.4), breather = Vector2(4.1, 3.4), stubborn = Vector2(5.1, 3.3), sleight = Vector2(6.1, 3.1),
	march = Vector2(2.4, 2.1), charity = Vector2(3.5, 2.0), glass = Vector2(4.6, 2.05), gas = Vector2(5.7, 1.9),
	battery = Vector2(-2.55, 7.35), bombs = Vector2(-2.75, 8.5), powder = Vector2(-1.45, 7.5), hydra = Vector2(-1.55, 8.65), deeper = Vector2(-0.35, 7.6), spines = Vector2(-0.35, 8.72), verdict = Vector2(0.75, 7.6), second = Vector2(0.8, 8.72),
	plate = Vector2(1.85, 7.5), steam = Vector2(1.95, 8.65), claw = Vector2(2.95, 7.4), comet = Vector2(3.1, 8.55), pods = Vector2(4.05, 7.3), gunner = Vector2(4.25, 8.45),
	flap = Vector2(4.5, 5.95), flap2 = Vector2(5.55, 5.95), gust = Vector2(6.35, 5.2), dive = Vector2(5.3, 4.7),
}
const SIGN := {pockets = Vector2(5.35, 7.75), wings = Vector2(5.55, 6.75), butcher = Vector2(-1.3, 2.72), evictor = Vector2(-1.3, 4.02), coffins = Vector2(-0.95, 5.2), undertaker = Vector2(-0.95, 6.75), cold = Vector2(0.95, 6.75), guns = Vector2(0.95, 5.2), sodas = Vector2(1.15, 3.9), ways = Vector2(1.4, 1.62), kits = Vector2(-3.2, 1.0)}
const CORD := 0.5
const BIG := 1.28 # how much bigger than life the things on the tree are
const CANS := {breather = ["feet"], stubborn = ["skull"], sleight = ["hands"], encore = ["grip"], happy = ["skull", "feet"]}
const GUNS := {heir = "revolver", trade = "sawed_off", surprise = "smg"}
const AXE := Vector2(1.75, 0.45)
const TIN := Vector2(0.95, 0.2)

var grave: Node3D
var arena: Node3D
var hud: CanvasLayer
var wants := false # whether the player wants to be here
var up := 0.0 # 0 in the grave, 1 before the tree
var clock := 0.0
var planks := {} # the names of the branches: the wood. Nothing that hangs there may be behind a plank
var things := {} # id: {on: what swings, own: in colour, dark: the shape in moonlight, tag: the price, swing, speed, warm, at}
var stones: Array[Dictionary] = [] # {on, of: the climb, at, rises}
var over := "" # what the mouse is on: an id, "axe", "stone 3", or nothing
var lamp: OmniLight3D # goes to what the mouse is on
var hammers: Array = [] # [id, nails still to come, seconds until the next]
var bits: MultiMeshInstance3D # splinters, sparks and nails in the air
var flies: Array[Dictionary] = []
var chops := 0
var chopped := 0.0 # seconds until a tree that nobody hits any more is whole again
var axe: Node3D
var words: Control
var counted := 0.0 # the number of nails the player reads
var tells := 0.0 # seconds that the display says what the last climb has brought
var greets := false # the player has never been here

func _init(on: Node3D) -> void:
	grave = on
	arena = on.arena
	hud = on.hud
	hide()

func opens() -> void:
	if wants or grave.how not in ["menu", "death", "out"] or not grave.landed:
		return
	if not things:
		builds()
	wants = true
	show()
	grave.reveal()
	grave.noise("damp_boot", 0.86)
	grave.crumble(20, 0.8)
	greets = hud.learnt("dead tree") == 0
	hud.learn.call("dead tree")
	plants_stones()
	freshens()
	counted = Nails.nails - (total() if Nails.gain else 0)
	tells = 7.0 if Nails.gain else 0.0
	hud.add_child(words)
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func closes() -> void:
	if not wants:
		return
	wants = false
	over = ""
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	grave.noise("damp_boot", 0.91)

func total() -> int:
	return Nails.gain.reduce(func(sum: int, g: Array) -> int: return sum + g[1], 0)

func _exit_tree() -> void:
	Arena.rid(words)

# --- What the tree is made of ---

func builds() -> void:
	position = STANDS + Vector3.UP * grave.DEEP
	var rng := Arena.seeded(77)
	var d := Dressing.new({}, 77)
	d.stuff = "worn"
	bough(d, rng, [Vector3(0, -0.2, 0), Vector3(0.12, 1.3, 0), Vector3(-0.1, 2.7, -0.05), Vector3(0.05, 4.0, 0), Vector3(0, 5.0, 0)], 1.0, 0.45)
	for k in 8: # roots
		var a := k * TAU / 8 + rng.randf_range(-0.2, 0.2)
		bough(d, rng, [Vector3(cos(a) * 0.3, 0.45, sin(a) * 0.3), Vector3(cos(a) * 0.95, 0.1, sin(a) * 0.95), Vector3(cos(a) * 1.6, -0.12, sin(a) * 1.6)], 0.34, 0.12)
	for branch: String in Nails.BRANCHES:
		if branch != "kits":
			grows(d, rng, branch)
	for of: Array in [[Vector3(0, 4.9, 0), Vector3(-0.15, 1, -0.3), 1.3], [Vector3(0.1, 4.7, 0), Vector3(0.3, 1, -0.5), 1.2]]: # the crown
		grave.limb(d, rng, of[0], of[1], of[2], 0.24, 3)
	Arena.batch(self, d.boxes)
	for id: String in Nails.ALL:
		hangs(id)
	stands_there()
	lamp = OmniLight3D.new()
	lamp.omni_range = 3.4
	lamp.light_color = Color("dfe8ff")
	lamp.add_to_group("bare")
	add_child(lamp)
	for of: Array in LIGHTS:
		var light := Arena.lamp_of(Color(of[1]), of[2], of[3], of[0])
		light.add_to_group("bare")
		add_child(light)
	bits = MultiMeshInstance3D.new()
	bits.multimesh = Arena.many_of(Arena.box_mesh(Vector3.ONE), 90, "colors", 0)
	bits.material_override = Arena.coat
	bits.custom_aabb = AABB(Vector3(-9, -1, -5), Vector3(18, 12, 14))
	add_child(bits)
	words = Control.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.draw.connect(paint)

# Wood along a line of points, thinner and thinner, never quite straight.
func bough(d: Dressing, rng: RandomNumberGenerator, points: Array, from: float, to: float) -> void:
	var line: Array[Vector3] = [points[0]]
	for k in points.size() - 1:
		var parts := maxi(roundi(points[k].distance_to(points[k + 1]) / 0.55), 1)
		for n in range(1, parts + 1):
			line.append(points[k].lerp(points[k + 1], float(n) / parts) + (Vector3(rng.randfn(0, 0.05), rng.randfn(0, 0.05), rng.randfn(0, 0.06)) if n < parts else Vector3.ZERO))
	for k in line.size() - 1:
		var way := line[k + 1] - line[k]
		var thick := lerpf(from, to, float(k) / maxi(line.size() - 2, 1))
		d.add(Vector3(thick, way.length() + thick * 0.35, thick), (line[k] + line[k + 1]) / 2, d.paint(["241b14", "2a2018", "1e1711"][rng.randi() % 3]), Basis(Quaternion(Vector3.UP, way.normalized())).get_euler())

# One branch, over everything that hangs there.
func grows(d: Dressing, rng: RandomNumberGenerator, branch: String) -> void:
	var points: Array = Nails.ALL.keys().filter(func(id: String) -> bool: return Nails.ALL[id].on == branch).map(func(id: String) -> Vector3: return holds(id))
	points.sort_custom(func(a: Vector3, b: Vector3) -> bool: return absf(a.x) < absf(b.x))
	var side: float = signf(points[-1].x)
	var low: float = points[0].y - 0.75 if branch not in ["undertaker", "cold"] else 4.4
	if branch == "pockets": # the crown: one bough to each side, and a fork for each pair
		var lower := points.filter(func(at: Vector3) -> bool: return at.y < 8.7)
		for out: float in [-1.0, 1.0]:
			bough(d, rng, [Vector3(0, 4.9, -0.1), Vector3(out * 0.25, 6.9, -0.35)] + lower.filter(func(at: Vector3) -> bool: return at.x * out > 0), 0.26, 0.09)
		for pair: Array in [["battery", "bombs"], ["powder", "hydra"], ["deeper", "spines"], ["verdict", "second"], ["plate", "steam"], ["claw", "comet"], ["pods", "gunner"]]:
			var from := holds(pair[0]) + Vector3(0, 0, -0.1)
			var to := holds(pair[1])
			bough(d, rng, [from, from.lerp(to, 0.5) + Vector3(0.42 * signf(to.x), 0, -0.2), to], 0.1, 0.06)
	elif branch == "wings": # high up on the right, where another branch ends. On the left the words on the display would cover the wings
		points.assign(["flap", "flap2", "gust"].map(holds))
		bough(d, rng, [holds("pick")] + points, 0.16, 0.09)
		bough(d, rng, [holds("flap"), holds("dive")], 0.11, 0.08)
	else:
		bough(d, rng, [Vector3(side * 0.2, low, 0), Vector3(side * 0.7, lerpf(low, points[0].y, 0.7), 0)] + points, 0.32, 0.1)
	var tip: Vector3 = points[-1]
	grave.limb(d, rng, tip, Vector3(side, rng.randf_range(0.1, 0.5), rng.randf_range(-0.5, 0.0)), 0.55, 0.1, 2)
	for at: Vector3 in points: # twigs that point up and back, never over what hangs there
		grave.limb(d, rng, at, Vector3(side * rng.randf_range(0.1, 0.6), 0.9, -0.6), 0.4, 0.08, 1)
	var of: Dictionary = Nails.BRANCHES[branch]
	plank(Vector3(SIGN[branch].x, SIGN[branch].y, 0.42), of.name, Color(of.color))

# Where the wood holds that thing.
func holds(id: String) -> Vector3:
	var at: Vector2 = HANGS[id]
	return Vector3(at.x, at.y + (CORD + 0.28 if Nails.ALL[id].on != "ways" else -0.3), 0.12 * sin(at.x * 5))

func plank(at: Vector3, text: String, color: Color) -> void:
	var name: Label3D = grave.written(text, 0.135, Arena.Shop.vivid(color), Letters.heavy)
	name.position = at + Vector3(0, 0, 0.035)
	add_child(name)
	var wide: float = Letters.heavy.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x * name.pixel_size + 0.18
	planks[text] = Arena.mesh_box(Vector3(wide, 0.24, 0.05), Arena.matte(Color("3a2a1c")), at)
	add_child(planks[text])
	for x: float in [-wide * 0.42, wide * 0.42]:
		add_child(Arena.mesh_box(Vector3(0.03, 0.03, 0.02), Arena.matte(Color("8a8f92")), at + Vector3(x, 0.07, 0.03)))
	add_child(Arena.mesh_box(Vector3(0.08, 0.3 if text != "KITS" else 1.0, 0.34 if text != "KITS" else 0.06), Arena.matte(Color("241b14")), at - Vector3(0, 0.0 if text != "KITS" else 0.5, 0.19 if text != "KITS" else 0.05))) # what holds the plank

# One thing on the tree, twice: in colour with a flame, and grey with a price.
func hangs(id: String) -> void:
	var of: Dictionary = Nails.ALL[id]
	var color := Color(Nails.BRANCHES[of.on].color)
	var on := Node3D.new()
	on.position = holds(id) if of.on != "kits" else Vector3(HANGS[id].x, 0, 0.9)
	add_child(on)
	var free: bool = of.on not in ["ways", "kits"]
	if free:
		on.add_child(Arena.mesh_box(Vector3(0.022, CORD, 0.022), Arena.matte(Color("8a7550")), Vector3(0, -CORD / 2, 0)))
	var own := shape(id)
	own.scale = Vector3.ONE * (BIG if of.on != "kits" else 1.0)
	own.position.y = -CORD - 0.28 if free else 0.3 if of.on == "ways" else 0.0
	on.add_child(own)
	var dark := own.duplicate()
	for part: GeometryInstance3D in dark.find_children("*", "GeometryInstance3D", true, false):
		part.material_override = Arena.matte(Color("5b6578"))
	on.add_child(dark)
	if free: # a little flame where the cord ends
		own.add_child(Arena.mesh_box(Vector3(0.05, 0.09, 0.05), Arena.glow(Color("ffb050"), 4.0), Vector3(0, 0.32, 0.04)))
	var flame := Node3D.new() # on the coffin of the kit that the next climb starts with
	flame.hide()
	on.add_child(flame)
	if of.on == "kits":
		flame.position = Vector3(0, 0.86, 0)
		flame.add_child(Arena.mesh_box(Vector3(0.1, 0.1, 0.1), Arena.matte(Color("d9ccb0"))))
		flame.add_child(Arena.mesh_box(Vector3(0.05, 0.1, 0.05), Arena.glow(Color("ffb050"), 5.0), Vector3(0, 0.1, 0)))
	var held := Node3D.new() # what is not bigger than life
	on.add_child(held)
	held.position = own.position
	for k: int in of.price: # the nails that hold the thing
		var a: float = k * 2.4
		held.add_child(Arena.mesh_box(Vector3(0.035, 0.035, 0.05), Arena.matte(Color("aab0b4")), Vector3(0.05 * sin(a) * (1 + k * 0.4), (CORD + 0.28 if free else 0.73 if of.on == "kits" else -0.3) + 0.04 * cos(a), 0.12 if of.on != "kits" else 0.11)))
	var tag := Node3D.new()
	tag.position = own.position + Vector3(0.33 if of.on != "kits" else 0.2, -0.24 if of.on != "kits" else 0.16, 0.26)
	tag.rotation.z = -0.12
	tag.add_child(Arena.mesh_box(Vector3(0.21, 0.22, 0.015), Arena.glow(Color("cdbf98"), 0.35)))
	var price: Label3D = grave.written(str(of.price), 0.15, grave.INK, Letters.heavy)
	price.position = Vector3(0, 0, 0.012)
	tag.add_child(price)
	on.add_child(tag)
	things[id] = {held = held, flame = flame, on = on, own = own, dark = dark, tag = tag, swing = 0.0, speed = 0.0, warm = 0.0, at = Vector3(HANGS[id].x, HANGS[id].y, 0.2 if of.on != "kits" else 0.9), color = color, phase = HANGS[id].x * 1.7}

# What hangs there, about half a metre tall, around the middle. Kits stand on the ground.
func shape(id: String) -> Node3D:
	var root := Node3D.new()
	var on: String = Nails.ALL[id].on
	if id in Arena.Perks.ALL: # the signs of the coffins, one above the other for two builds
		var perk: Dictionary = Arena.Perks.ALL[id]
		boxes(root, Arena.Perks.SIGNS[perk.build], 0.95 if not perk.has("also") else 0.75, Vector3.ZERO if not perk.has("also") else Vector3(-0.1, 0.09, 0))
		if perk.has("also"):
			boxes(root, Arena.Perks.SIGNS[perk.also], 0.55, Vector3(0.14, -0.15, 0.1))
	elif id in CANS:
		for k: int in CANS[id].size():
			var can := Soda.can(CANS[id][k])
			can.scale = Vector3.ONE * (4.2 if CANS[id].size() == 1 else 3.4)
			can.position = Vector3((k - (CANS[id].size() - 1) / 2.0) * 0.26, 0, 0)
			can.rotation.y = 0.3 - k * 0.5
			root.add_child(can)
	elif id in GUNS:
		root.add_child(Guns.displayed(GUNS[id], 0, 0.8))
	elif on == "ways":
		crow(root, Color(Arena.Floors.TWISTS[id].color))
	elif on == "kits":
		chest(root, id)
	elif on == "wings":
		wings(root, id)
	elif on == "pockets":
		pocket(root, id)
	elif id == "arms": # two big fists, side by side
		for side: float in [-1.0, 1.0]:
			boxes(root, [[Vector3(side * 0.15, 0.14, 0), Vector3(0.16, 0.3, 0.16), "6f7a55", side * 0.18], [Vector3(side * 0.13, -0.12, 0.02), Vector3(0.24, 0.22, 0.22), "7f8a60"], [Vector3(side * 0.13, -0.24, 0.05), Vector3(0.22, 0.05, 0.18), "5c6446"], [Vector3(side * 0.19, 0.3, 0), Vector3(0.18, 0.07, 0.18), "7a1410", side * 0.18]])
	else:
		coffin_things(root, id)
	return root

# parts: [where, size, colour, turn around z], as in perks.gd.
func boxes(root: Node3D, parts: Array, big := 1.0, at := Vector3.ZERO) -> void:
	var d := Dressing.new({}, 0)
	for p: Array in parts:
		d.add(p[1] * big, at + p[0] * big, d.coated(p[2]), Vector3(0, 0, p[3] if p.size() > 3 else 0.0))
	Arena.batch(root, d.boxes)

func coffin_things(root: Node3D, id: String) -> void:
	var small := func(at: Vector3, big: float) -> Array:
		return [[at + Vector3(0, 0.09, 0) * big, Vector3(0.34, 0.24, 0.16) * big, "7a5c36"], [at + Vector3(0, -0.15, 0) * big, Vector3(0.26, 0.26, 0.16) * big, "6e502e"], [at + Vector3(0, 0.02, 0.09) * big, Vector3(0.05, 0.3, 0.02) * big, "d8b45a"], [at + Vector3(0, 0.08, 0.09) * big, Vector3(0.18, 0.05, 0.02) * big, "d8b45a"]]
	match id:
		"shovel": boxes(root, [[Vector3(0, -0.17, 0), Vector3(0.22, 0.24, 0.04), "9aa2a8"], [Vector3(0, 0.1, 0), Vector3(0.045, 0.4, 0.045), "8a5a30"], [Vector3(0, 0.29, 0), Vector3(0.18, 0.045, 0.045), "8a5a30"]])
		"peace": boxes(root, small.call(Vector3.ZERO, 1.0) + [[Vector3(0, 0.1, 0.12), Vector3(0.46, 0.07, 0.03), "a8875a", 0.25], [Vector3(0, -0.12, 0.12), Vector3(0.42, 0.07, 0.03), "a8875a", -0.2]])
		"fourth": boxes(root, [0, 1, 2, 3].reduce(func(all: Array, k: int) -> Array: return all + small.call(Vector3((k - 1.5) * 0.19, 0.02 * (k % 2), 0.0), 0.5), []))

# A crow on the branch. The crows of what the player owns have bright eyes.
func crow(root: Node3D, color: Color) -> void:
	boxes(root, [[Vector3(0, 0.02, 0), Vector3(0.2, 0.3, 0.2), "4a5064", 0.12], [Vector3(0.1, -0.05, 0.02), Vector3(0.08, 0.3, 0.18), "383d4e", 0.3], [Vector3(-0.03, 0.22, 0.03), Vector3(0.17, 0.16, 0.17), "4a5064"], [Vector3(-0.15, 0.2, 0.05), Vector3(0.12, 0.05, 0.05), "8a7a58"],
		[Vector3(0.14, -0.2, -0.02), Vector3(0.1, 0.2, 0.12), "383d4e", 0.35], [Vector3(-0.03, -0.17, 0.05), Vector3(0.03, 0.12, 0.03), "8a7a58"], [Vector3(0.05, -0.17, 0.05), Vector3(0.03, 0.12, 0.03), "8a7a58"]])
	root.add_child(Arena.mesh_box(Vector3(0.05, 0.05, 0.03), Arena.glow(color, 3.5), Vector3(-0.05, 0.24, 0.12)))

# A gargoyle's wings: one pair, two pairs, tucked in over a broken floor, and in a storm.
func wings(root: Node3D, id: String) -> void:
	var pair := func(at: Vector3, big: float, lift: float, bend: float) -> Array:
		var all := [[at, Vector3(0.07, 0.2, 0.07) * big, "d8cdb0"], [at + Vector3(0, 0, -0.03), Vector3(0.13, 0.15, 0.06) * big, "4a2420"]]
		for side: float in [-1.0, 1.0]:
			var from := at + Vector3(side * 0.05, 0.05, 0) * big
			for half: float in [lift, lift - bend]:
				var way := Vector3(side * cos(half), sin(half), 0) * 0.21 * big
				all.append([from + way / 2, Vector3(0.23, 0.035, 0.045) * big, "a08e68", side * half])
				for k in 3:
					var long := [0.17, 0.24, 0.15][k] * big as float
					all.append([from + way * (k + 0.5) / 3 + Vector3(0, -long / 2, 0.004 * k), Vector3(0.062 * big, long, 0.02), ["8a3a30", "74302a", "983f34"][k]])
				from += way
		return all
	match id:
		"flap": boxes(root, pair.call(Vector3(0, 0.03, 0), 1.0, 0.75, 1.0))
		"flap2": boxes(root, pair.call(Vector3(0, 0.17, -0.03), 0.8, 0.8, 1.0) + pair.call(Vector3(0, -0.14, 0.05), 0.8, 0.8, 1.0))
		"dive": boxes(root, pair.call(Vector3(0, 0.12, 0), 0.9, 1.2, 2.5) + [[Vector3(-0.13, -0.24, 0.02), Vector3(0.22, 0.07, 0.16), "8d8a80", 0.42], [Vector3(0.13, -0.24, 0.02), Vector3(0.22, 0.07, 0.16), "9a968a", -0.42], [Vector3(0, -0.13, 0.04), Vector3(0.05, 0.14, 0.05), "d8cdb0"]])
		"gust": boxes(root, pair.call(Vector3(0, 0.1, 0), 0.85, 0.35, 0.5) + [[Vector3(-0.17, -0.17, 0.05), Vector3(0.3, 0.03, 0.03), "d6dcd6", 0.12], [Vector3(-0.22, -0.25, 0.05), Vector3(0.18, 0.03, 0.03), "aeb8b4", 0.12], [Vector3(0.17, -0.17, 0.05), Vector3(0.3, 0.03, 0.03), "d6dcd6", -0.12], [Vector3(0.22, -0.25, 0.05), Vector3(0.18, 0.03, 0.03), "aeb8b4", -0.12]])

# What the player carries on 3 and 4: the thing as the thing is in the game, and beside the thing what the dead tree adds.
func pocket(root: Node3D, id: String) -> void:
	var what: String = {battery = "drone", bombs = "drone", powder = "kamikaze", hydra = "kamikaze", deeper = "pit", spines = "pit", verdict = "judge", second = "judge", plate = "mech", steam = "mech", claw = "hook", comet = "hook", pods = "apache", gunner = "apache"}[id]
	var turn: Vector3 = {drone = Vector3(0.95, 0.5, 0), kamikaze = Vector3(0.8, 0.9, 0), pit = Vector3(0.75, 0.6, 0), judge = Vector3(0.15, 0.4, 0), mech = Vector3(0.1, 0.45, 0), hook = Vector3(0.25, 1.1, 0), apache = Vector3(0.45, 0.95, 0)}[what]
	var many: int = {hydra = 3, claw = 2}.get(id, 1)
	for k in many:
		var thing: Node3D = Arena.Shop.Kit.model(what)
		for hidden: Node in thing.find_children("*", "Light3D", true, false) + thing.find_children("star*", "", true, false) + thing.find_children("cone", "", true, false): # a searchlight is 60 metres long
			hidden.free()
		var box := AABB()
		for m: GeometryInstance3D in thing.find_children("*", "GeometryInstance3D", true, false):
			var at := Transform3D()
			var n: Node3D = m
			while n != thing:
				at = n.transform * at
				n = n.get_parent()
			box = box.merge(at * m.get_aabb()) if box.size else at * m.get_aabb()
		var on := Node3D.new()
		on.scale = Vector3.ONE * (0.44 if many > 1 else 0.54 if what in ["mech", "judge"] else 0.7) / maxf(box.get_longest_axis_size(), 0.05)
		on.rotation = turn
		on.position = Vector3((k - (many - 1) / 2.0) * 0.26, 0.05 - 0.16 * (k % 2), 0.1 * (k % 2))
		thing.position = -box.get_center()
		on.add_child(thing)
		root.add_child(on)
	var adds: Array = {
		battery = [[Vector3(0, -0.2, 0.08), Vector3(0.2, 0.12, 0.12), "c9a227"], [Vector3(0.12, -0.2, 0.08), Vector3(0.05, 0.06, 0.06), "c8ced2"]],
		bombs = [[Vector3(-0.1, -0.2, 0.08), Vector3(0.1, 0.15, 0.1), "4f5a34"], [Vector3(0.1, -0.25, 0.08), Vector3(0.1, 0.15, 0.1), "4f5a34"], [Vector3(-0.1, -0.2, 0.08), Vector3(0.11, 0.03, 0.11), "ffb040"], [Vector3(0.1, -0.25, 0.08), Vector3(0.11, 0.03, 0.11), "ffb040"]],
		powder = [[Vector3(0, -0.21, 0.08), Vector3(0.24, 0.16, 0.16), "7a4a2c"], [Vector3(0, -0.21, 0.08), Vector3(0.25, 0.04, 0.17), "ff5a2a"]],
		deeper = [[Vector3(0, -0.24, 0.08), Vector3(0.05, 0.16, 0.05), "b06bff"], [Vector3(-0.05, -0.28, 0.08), Vector3(0.14, 0.04, 0.05), "b06bff", -0.8], [Vector3(0.05, -0.28, 0.08), Vector3(0.14, 0.04, 0.05), "b06bff", 0.8]],
		spines = [[Vector3(-0.17, 0.18, 0.1), Vector3(0.05, 0.22, 0.05), "efe4c4", 0.6], [Vector3(0.0, 0.24, 0.1), Vector3(0.05, 0.22, 0.05), "efe4c4"], [Vector3(0.17, 0.18, 0.1), Vector3(0.05, 0.22, 0.05), "efe4c4", -0.6]],
		verdict = [[Vector3(0, -0.24, 0.05), Vector3(0.36, 0.08, 0.1), "fff0b0"], [Vector3(0, -0.3, 0.05), Vector3(0.22, 0.05, 0.1), "ffb040"]],
		second = [[Vector3(-0.1, -0.26, 0.05), Vector3(0.12, 0.2, 0.1), "fff0b0"], [Vector3(0.12, -0.26, 0.05), Vector3(0.06, 0.2, 0.06), "ffb040"]],
		plate = [[Vector3(-0.2, 0.02, 0.1), Vector3(0.12, 0.3, 0.05), "8a9094", 0.1], [Vector3(0.2, 0.02, 0.1), Vector3(0.12, 0.3, 0.05), "8a9094", -0.1]],
		steam = [[Vector3(-0.25, 0.1, 0.05), Vector3(0.18, 0.06, 0.06), "dfe4e0", -0.3], [Vector3(0.25, 0.1, 0.05), Vector3(0.18, 0.06, 0.06), "dfe4e0", 0.3], [Vector3(-0.25, -0.08, 0.05), Vector3(0.14, 0.06, 0.06), "b4bab4", 0.3], [Vector3(0.25, -0.08, 0.05), Vector3(0.14, 0.06, 0.06), "b4bab4", -0.3]],
		comet = [[Vector3(-0.2, 0.22, 0.02), Vector3(0.26, 0.05, 0.05), "ffb040", -0.8], [Vector3(-0.08, 0.26, 0.02), Vector3(0.2, 0.04, 0.04), "ff6a2a", -0.8], [Vector3(-0.24, 0.1, 0.02), Vector3(0.2, 0.04, 0.04), "ff6a2a", -0.8]],
		pods = [[Vector3(-0.16, -0.18, 0.1), Vector3(0.06, 0.06, 0.24), "d8dcd8"], [Vector3(-0.06, -0.22, 0.1), Vector3(0.06, 0.06, 0.24), "d8dcd8"], [Vector3(0.06, -0.22, 0.1), Vector3(0.06, 0.06, 0.24), "d8dcd8"], [Vector3(0.16, -0.18, 0.1), Vector3(0.06, 0.06, 0.24), "d8dcd8"], [Vector3(0, -0.2, 0.23), Vector3(0.4, 0.05, 0.03), "ff4a3a"]],
		gunner = [[Vector3(0, -0.14, 0.14), Vector3(0.16, 0.15, 0.14), "e8dcc0"], [Vector3(-0.04, -0.13, 0.215), Vector3(0.04, 0.04, 0.02), "1c140e"], [Vector3(0.04, -0.13, 0.215), Vector3(0.04, 0.04, 0.02), "1c140e"], [Vector3(0, -0.06, 0.14), Vector3(0.19, 0.08, 0.17), "4f5a3c"]],
	}.get(id, [])
	boxes(root, adds, 1.15, Vector3(0, -0.02, 0.2))

# A child's coffin with the kit's things: open for the kit the player takes along.
func chest(root: Node3D, id: String) -> void:
	boxes(root, [[Vector3(0, 0.42, 0), Vector3(0.52, 0.44, 0.2), "6e4c28"], [Vector3(0, 0.1, 0), Vector3(0.42, 0.24, 0.2), "5f4022"], [Vector3(0, 0.72, 0), Vector3(0.42, 0.18, 0.2), "5f4022"], [Vector3(0, 0.42, 0.095), Vector3(0.42, 0.56, 0.02), "1c140e"]])
	var inside: Dictionary = {digger = [[Vector3(0, 0.4, 0.13), Vector3(0.05, 0.46, 0.05), "8a5a30"], [Vector3(0, 0.62, 0.13), Vector3(0.09, 0.22, 0.06), "9aa2a8"]], bearer = [[Vector3(0, 0.42, 0.14), Vector3(0.16, 0.12, 0.1), "4a5a66"], [Vector3(0, 0.5, 0.14), Vector3(0.36, 0.03, 0.05), "7adfff"], [Vector3(0, 0.34, 0.14), Vector3(0.28, 0.03, 0.05), "ffd36b"]],
		barman = [[Vector3(0, 0.4, 0.14), Vector3(0.18, 0.3, 0.1), "ffc83a"], [Vector3(0, 0.57, 0.14), Vector3(0.14, 0.04, 0.09), "b8bcc0"]], hanged = [[Vector3(0, 0.62, 0.14), Vector3(0.04, 0.24, 0.04), "b59a62"], [Vector3(-0.09, 0.4, 0.14), Vector3(0.04, 0.22, 0.04), "b59a62"], [Vector3(0.09, 0.4, 0.14), Vector3(0.04, 0.22, 0.04), "b59a62"], [Vector3(0, 0.3, 0.14), Vector3(0.2, 0.04, 0.04), "b59a62"], [Vector3(0, 0.5, 0.14), Vector3(0.2, 0.04, 0.04), "b59a62"]],
		will = [[Vector3(0, 0.44, 0.13), Vector3(0.26, 0.36, 0.03), "e6d8b4"], [Vector3(0, 0.52, 0.15), Vector3(0.18, 0.02, 0.01), "4a3a2a"], [Vector3(0, 0.46, 0.15), Vector3(0.18, 0.02, 0.01), "4a3a2a"], [Vector3(0.05, 0.33, 0.155), Vector3(0.08, 0.08, 0.02), "a81a12"]]}
	boxes(root, inside[id])

# The tin with the coffin nails, and the axe in a block of wood.
func stands_there() -> void:
	var d := Dressing.new({}, 78)
	d.add(Vector3(0.34, 0.26, 0.34), Vector3(TIN.x, 0.13, 1.9), d.paint("7a4a2c"))
	d.add(Vector3(0.37, 0.03, 0.37), Vector3(TIN.x, 0.25, 1.9), d.paint("9a9ea0"))
	for k in 14:
		var a := k * 2.4
		d.add(Vector3(0.018, 0.2, 0.018), Vector3(TIN.x + cos(a) * 0.012 * k, 0.32, 1.9 + sin(a) * 0.012 * k), d.paint("a4aaae"), Vector3(sin(a) * 0.35, 0, cos(a) * 0.35))
	d.add(Vector3(0.6, 0.42, 0.6), Vector3(AXE.x + 0.05, 0.2, 1.5), d.paint("3a2a1c"), Vector3(0, 0.3, 0))
	d.add(Vector3(0.52, 0.03, 0.52), Vector3(AXE.x + 0.05, 0.42, 1.5), d.paint("8a6a44"), Vector3(0, 0.3, 0))
	for part: Array in [[Vector3(0.2, 0.05, 0.2), Vector3(0, 0.03, 0)], [Vector3(0.2, 0.04, 0.2), Vector3(0, 0.3, 0)], [Vector3(0.1, 0.07, 0.1), Vector3(0, 0.355, 0)], [Vector3(0.02, 0.24, 0.02), Vector3(-0.085, 0.165, -0.085)], [Vector3(0.02, 0.24, 0.02), Vector3(0.085, 0.165, -0.085)], [Vector3(0.02, 0.24, 0.02), Vector3(-0.085, 0.165, 0.085)], [Vector3(0.02, 0.24, 0.02), Vector3(0.085, 0.165, 0.085)]]:
		d.add(part[0], Vector3(1.34, 0, 2.2) + part[1], d.paint("2b2620"))
	Arena.batch(self, d.boxes)
	add_child(Arena.mesh_box(Vector3(0.08, 0.13, 0.08), Arena.glow(Color("ffb050"), 4.0), Vector3(1.34, 0.13, 2.2)))
	axe = Node3D.new()
	axe.position = Vector3(AXE.x, 0.44, 1.5)
	boxes(axe, [[Vector3(0, 0.06, 0), Vector3(0.24, 0.16, 0.05), "9aa2a8"], [Vector3(-0.13, 0.06, 0), Vector3(0.05, 0.2, 0.03), "d3d8d8"], [Vector3(0.3, 0.26, 0), Vector3(0.05, 0.7, 0.05), "7a5230", 0.95]])
	add_child(axe)

# A gravestone for each climb, the last climb nearest. Far climbs are higher stones, and a climb that ended down in the street is a pale stone.
func plants_stones() -> void:
	for s in stones:
		s.on.queue_free()
	stones.clear()
	for k in Nails.stones.size():
		var of: Array = Nails.stones[-1 - k]
		var row := k / 7
		var column := k % 7
		var rng := Arena.seeded(100 + Nails.stones.size() - k)
		var at := Vector3((3.0 + column * 1.3 if column < 4 else -5.6 - (column - 4) * 1.3) + rng.randf_range(-0.15, 0.15), 0, 2.5 - row * 1.5 + rng.randf_range(-0.2, 0.2))
		var tall := 0.62 + 0.055 * mini(of[0], 16)
		var on := Node3D.new()
		on.position = at
		on.rotation = Vector3(rng.randfn(0, 0.05), rng.randfn(0, 0.1) - at.x * 0.04, rng.randfn(0, 0.06))
		var pale: Array = ["8a938d", "7f8a84", "959e98"] if not of[5] else ["cfc6ae", "bdb399", "ddd5c0"]
		var d := Dressing.new({}, 100 + k)
		d.stuff = "worn"
		d.add(Vector3(0.74, tall * 0.8, 0.17), Vector3(0, tall * 0.4, 0), d.paint(pale[k % 3]))
		d.add(Vector3(0.54, tall * 0.2, 0.17), Vector3(0, tall * 0.88, 0), d.paint(pale[(k + 1) % 3]))
		d.add(Vector3(0.8, 0.12, 0.3), Vector3(0, 0.04, 0.05), d.paint("4e6038"))
		Arena.batch(on, d.boxes)
		var number: Label3D = grave.written(str(of[0]), 0.26, Color("2a0d0a"), Letters.heavy)
		number.position = Vector3(0, tall * 0.55, 0.09)
		on.add_child(number)
		add_child(on)
		stones.append({on = on, of = of, at = at + Vector3.UP * tall * 0.6, rises = -0.6 if k == 0 and Nails.gain and not greets else 9.0, y = 0.0})

# --- Every frame ---

func step(delta: float) -> void:
	if Engine.get_process_frames() % 30 == 0: # the tab glows while the player can pay for something
		for s: Dictionary in grave.spots:
			if s.get("tab", "") == TAB:
				s.ink = Color("ffc24a") if Nails.ALL.keys().any(Nails.can_buy) else grave.CLAY
	if not wants and up <= 0:
		return
	if grave.how == "" or grave.lobby and grave.lobby.wakes >= 0: # the climb begins
		wants = false
		up = 0.0
	clock += delta
	var was := up
	up = float(wants) if grave.still() else move_toward(up, float(wants), delta / WALKS)
	grave.lifted = 26 * smoothstep(0.0, 0.45, up) # the name of the game goes up into the dark on the ropes, or the letters would hang in the crown
	if up <= 0:
		over = ""
		arena.city.goes_down(0.0)
		hide()
		if words.get_parent():
			words.get_parent().remove_child(words)
		grave.reveal()
		return
	if int(was * 6) != int(up * 6) and up > 0.3 and up < 0.98:
		grave.noise("damp_boot", randf_range(0.96, 1.13), -4)
	looks()
	arena.city.goes_down(up)
	points()
	hammer(delta)
	for id: String in things:
		sways(things[id], id, delta)
	for s in stones:
		if s.rises < 2:
			rises(s, delta)
	chopped -= delta
	if chopped < 0:
		chops = 0
	axe.rotation.z = lerpf(axe.rotation.z, -0.35 * float(over == "axe"), 1 - exp(-delta * 9))
	var spot: Vector3 = things[over].at if over in things else stones[int(over)].at if over.is_valid_int() else Vector3(0, 2.6, 0.6)
	lamp.position = lamp.position.lerp(spot + Vector3(0, 0.35, 0.95), 1 - exp(-delta * 10))
	lamp.light_energy = lerpf(lamp.light_energy, 1.8 * float(over != ""), 0.2)
	grave.lamp.light_energy *= 1 - up
	if up > 0.9:
		counts(delta)
	falls(delta)
	words.queue_redraw()

# Out of the grave, round, and some steps to the tree.
func looks() -> void:
	var eye: Camera3D = grave.eye
	var s := smoothstep(0, 1, up)
	var u := smoothstep(0.12, 1.0, up)
	var high: float = grave.DEEP + TALL
	var at := Vector3(0, high, 1.2).bezier_interpolate(Vector3(-9.0, high, 1.5), Vector3(-10.0, high, STANDS.z + AWAY), Vector3(0, high, STANDS.z + AWAY), u) # around the tree, past the outer branches
	at.y += sin(up * TAU * 3) * 0.035 * smoothstep(0.3, 0.5, up) * smoothstep(1.0, 0.85, up) * hud.movement.value
	var pitch: float = lerpf(grave.UP, atan2(LOOKS_AT - TALL, AWAY), smoothstep(0.1, 0.75, up)) - grave.look.y * 0.035
	var yaw: float = -1.75 * smoothstep(0.08, 0.5, up) * (1 - smoothstep(0.5, 1.0, up)) - grave.look.x * 0.045 # with the eyes on the tree
	var shock: float = grave.shock * hud.Settings.now.shaking
	var there := Transform3D(Basis.from_euler(Vector3(pitch + shock * sin(clock * 60) * 0.02, yaw, shock * sin(clock * 47) * 0.02)), at)
	eye.transform = eye.transform.interpolate_with(there, smoothstep(0, 0.3, up))
	var size := get_viewport().get_visible_rect().size
	eye.fov = lerpf(eye.fov, clampf(SEES * clampf(1.62 / (size.x / size.y), 1, 1.5), SEES, 95), s)

# What the mouse is on.
func points() -> void:
	var before := over
	over = ""
	if up < 0.95 or not wants or hud.asks() or hud.console.visible:
		return
	var from := to_local(grave.eye.project_ray_origin(grave.pointer))
	var way: Vector3 = global_basis.inverse() * grave.eye.project_ray_normal(grave.pointer)
	var all := {axe = [Vector3(AXE.x + 0.12, 0.62, 1.5), 0.85]} # [where, how big]
	for id: String in things:
		all[id] = [things[id].at, 1.0]
	for k in stones.size():
		all[str(k)] = [stones[k].at, 0.7]
	var least := NEAR
	for what: String in all:
		var off: float = (all[what][0] - from).cross(way).length() / all[what][1]
		if off < least:
			least = off
			over = what
	if over != before:
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if over in things or over == "axe" else Input.CURSOR_ARROW)
		if over:
			grave.noise("etch", 0.94, -11)
			if over in things:
				things[over].speed += 0.5

func sways(th: Dictionary, id: String, delta: float) -> void:
	th.warm = move_toward(th.warm, float(id == over), delta * 6)
	th.speed += (-th.swing * 13 - th.speed * 1.1 + sin(clock * 0.9 + th.phase) * 0.22) * delta
	th.swing += th.speed * delta
	th.on.scale = Vector3.ONE * (1 + 0.13 * th.warm)
	match Nails.ALL[id].on:
		"ways": th.own.rotation.y = sin(clock * 0.7 + th.phase) * 0.5 + th.swing
		"kits": th.flame.visible = Nails.kit == id
		_: th.on.rotation = Vector3(sin(clock * 0.6 + th.phase) * 0.03, sin(clock * 0.4 + th.phase) * 0.16, th.swing)
	th.tag.scale = Vector3.ONE * (1 + 0.07 * sin(clock * 5) * float(Nails.can_buy(id)))

# The stone of the last climb comes up out of the ground, and throws the climb's nails into the tin.
func rises(s: Dictionary, delta: float) -> void:
	var before: float = s.rises
	s.rises += delta * float(up > 0.7)
	if before < 0 and s.rises >= 0:
		grave.noise("root_lift")
		grave.shock = 0.5
		sparks(s.on.position + Vector3.UP * 0.1, 26, ["3a2a1c", "553b26", "2c2016"], 3.2)
	var t := clampf(s.rises / 0.45, 0, 1)
	s.on.position.y = -1.7 * pow(1 - t, 2)
	if t >= 1:
		s.rises = 9.0
		grave.noise("root_set")
		sparks(s.on.position + Vector3.UP * 1.0, mini(int(s.of[4]) * 2, 24), ["aab0b4", "8a9094"], 3.6, Vector3(TIN.x - s.on.position.x, 0, 1.9 - s.on.position.z))

# The number the player reads goes up or down nail by nail.
func counts(delta: float) -> void:
	var goal: float = Nails.nails + hammers.reduce(func(sum: int, h: Array) -> int: return sum + h[1], 0)
	var before := roundi(counted)
	counted = move_toward(counted, goal, delta * maxf(absf(goal - counted) * 2.2, 5.0))
	if roundi(counted) > before:
		grave.noise("nail_tin", randf_range(0.82, 1.16) + minf(0.19, counted * 0.009))
	tells -= delta

# --- What the player does ---

# Whether the event is for the tree, and for nobody else.
func takes(event: InputEvent) -> bool:
	if not wants or hud.console.visible or hud.asks():
		return false
	if event is InputEventMouseButton:
		if event.pressed and up > 0.95:
			if event.button_index == MOUSE_BUTTON_LEFT:
				points()
				uses(over)
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				closes()
		return true
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER]:
		closes()
		return true
	return event is InputEventKey and (grave.lobby != null or event.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER]) # F would ring the bell of the lobby

func uses(what: String) -> void:
	if what == "axe":
		hits()
	elif what not in things:
		return
	elif Nails.has(what):
		if Nails.ALL[what].on == "kits":
			Nails.takes(what, arena)
			grave.noise("lid", 1.2, -6)
			sparks(things[what].at + Vector3.UP * 0.6, 8, ["ffb050", "e0902a"], 1.6)
		else:
			things[what].speed += 2.2
			grave.noise("etch", 1.2, -8)
	elif Nails.buys(what):
		hammers.append([what, Nails.ALL[what].price, 0.0])
		greets = false
	else:
		things[what].speed += 1.2
		grave.noise("bough_cost")

# Nail after nail goes into the wood, and with the last nail the thing is the player's.
func hammer(delta: float) -> void:
	for h in hammers.duplicate():
		h[2] -= delta
		if h[2] > 0:
			continue
		h[1] -= 1
		h[2] = HITS
		var th: Dictionary = things[h[0]]
		var at: Vector3 = holds(h[0]) if Nails.ALL[h[0]].on != "kits" else th.at + Vector3.UP * 0.4
		grave.noise("nail_home" if h[1] == 0 else "nail_drive", 0.83 + 0.073 * (Nails.ALL[h[0]].price - h[1]))
		grave.shock = maxf(grave.shock, 0.22)
		sparks(at + Vector3(0, 0, 0.15), 7, ["ffd890", "ffb050", "6a5236"], 2.4)
		for other: Dictionary in things.values(): # the whole tree shakes
			other.speed += randfn(0, 0.35)
		if h[1] > 0:
			continue
		hammers.erase(h)
		freshens()
		th.speed += 2.5
		grave.shock = 0.5
		grave.noise("wick_yew")
		grave.noise("taut_yew")
		sparks(th.at, 30, [Color(th.color).to_html(false), "ffd890", "fff0c8"], 3.4)

func freshens() -> void:
	var busy: Array = hammers.map(func(h: Array) -> String: return h[0])
	for id: String in things:
		var mine: bool = Nails.has(id) and id not in busy
		things[id].own.visible = mine
		things[id].held.visible = mine
		things[id].dark.visible = not mine
		things[id].tag.visible = not mine and id not in busy and Nails.in_reach(id)

# Everything begins anew, but only after the third blow with the axe.
func hits() -> void:
	chops += 1
	chopped = 5.0
	axe.rotation.z = -1.1
	grave.noise("axe_yew", 1.04 - 0.06 * chops)
	grave.shock = 0.35 + 0.2 * chops
	sparks(Vector3(0.35, 1.0, 0.5), 16, ["8a6a44", "6a4c2c", "b8925c"], 3.4)
	for other: Dictionary in things.values():
		other.speed += randfn(0, 1.1)
	if chops < CHOPS:
		return
	chops = 0
	for id: String in things:
		if Nails.has(id):
			sparks(things[id].at, 8, [Color(things[id].color).to_html(false), "3a2a1c"], 1.8)
	Nails.starts_over()
	Nails.gain = []
	hammers.clear()
	plants_stones()
	freshens()
	grave.noise("bare_yew")

# colors: of the pieces. to: which way most of the pieces fly.
func sparks(at: Vector3, many: int, colors: Array, fast: float, to := Vector3.ZERO) -> void:
	for k in many:
		if flies.size() >= 90:
			return
		var way := Vector3(randfn(0, 0.5), randf_range(0.2, 1.0), randfn(0.2, 0.4)) * fast * randf_range(0.4, 1.0)
		flies.append({at = at, speed = way if not to else to / 0.9 + Vector3(randfn(0, 0.2), 4.4 + randfn(0, 0.3), randfn(0, 0.2)), size = randf_range(0.025, 0.06), color = Color(colors.pick_random()), turn = Vector3(randf(), randf(), randf()) * 6})

func falls(delta: float) -> void:
	for f in flies:
		f.speed.y -= 9.8 * delta
		f.at += f.speed * delta
	flies = flies.filter(func(f: Dictionary) -> bool: return f.at.y > 0)
	bits.multimesh.visible_instance_count = flies.size()
	for i in flies.size():
		bits.multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(flies[i].turn + flies[i].at * 3).scaled_local(Vector3(0.5, 1.6, 0.5) * flies[i].size), flies[i].at))
		bits.multimesh.set_instance_color(i, flies[i].color)

# --- What the player reads ---

# The nails up on the left, the way back on the right, and a few words about what the mouse is on.
func paint() -> void:
	if up < 0.9 or not wants:
		return
	var before: Control = hud.ink
	hud.ink = words
	var size := words.size
	var bone: Color = hud.BONE
	nail(Vector2(38, 34), 1.0)
	var wide: float = hud.text(Vector2(62, 62), str(roundi(counted)), 48, bone)
	hud.text(Vector2(72 + wide, 60), "COFFIN NAILS" if roundi(counted) != 1 else "COFFIN NAIL", 20, Color(bone, 0.75), -1, hud.plain)
	var back: float = hud.key(Vector2(size.x - 190, 32), hud.Keys.cap("ESC"), 17)
	hud.text(Vector2(size.x - 182 + back, 50), "into the grave", 17, Color(bone, 0.8), -1, hud.plain)
	var y := 92.0
	for line: Array in says(): # under the number, where no branch reaches
		for part: String in hud.folded(line[0], line[1], WORDS * (0.72 if line[3] == hud.heavy else 1.0)):
			y += line[1] * 1.2
			hud.text(Vector2(40, y), part, line[1], line[2], -1, line[3])
		y += 5
	if tells > 0 and not over:
		for k in Nails.gain.size():
			hud.text(Vector2(62, 88 + k * 23), "+%d  %s" % [Nails.gain[k][1], Nails.gain[k][0]], 17, Color(Color("ffc24a"), minf(tells, 1)), -1, hud.plain)
	hud.ink = before

# [text, size, colour, font], from the top down.
func says() -> Array:
	var bone: Color = hud.BONE
	var gold := Color("ffc24a")
	if over in things:
		var of: Dictionary = Nails.ALL[over]
		var what := Nails.what_of(over)
		if over in Arena.Perks.ALL:
			what = "in the coffins: " + what
		var state := ""
		var color := gold
		if Nails.has(over):
			state = "YOURS" if of.on != "kits" else "THE NEXT CLIMB STARTS LIKE THAT. CLICK: NO KIT" if Nails.kit == over else "CLICK: START THE NEXT CLIMB LIKE THAT"
			if over == "will" and Nails.perk in Arena.Perks.ALL:
				what += " (%s)" % Arena.Perks.ALL[Nails.perk].name
			elif over == "heir" and Nails.gun in Guns.ALL:
				what += " (%s)" % Guns.ALL[Nails.gun].name
		elif not Nails.in_reach(over):
			state = "FIRST: " + Nails.name_of(of.after)
			color = Color(bone, 0.6)
		elif Nails.can_buy(over):
			state = "CLICK: %d NAILS" % of.price
		else:
			state = "%d NAILS. %d MORE TO GO" % [of.price, of.price - Nails.nails]
			color = Color("e0563a")
		return [[Nails.name_of(over), 30, Arena.Shop.vivid(things[over].color), hud.heavy], [what, 20, bone, hud.plain], [state, 17, color, hud.plain]]
	if over == "axe":
		return [["CUT THE TREE DOWN", 30, Color("e0301c"), hud.heavy], ["nails, gravestones and everything on the tree are gone for good", 20, bone, hud.plain], ["CLICK %s" % ["THREE TIMES", "TWICE MORE", "ONCE MORE"][chops], 17, Color("e0563a"), hud.plain]]
	if over.is_valid_int() and int(over) < stones.size():
		var of: Array = stones[int(over)].of
		var about: Array = [Epitaph.DEATHS[clampi(of[2], 0, Epitaph.DEATHS.size() - 1)] if not of[5] else "GOT OUT ALIVE", of[3], "BEST SHOT %d M" % roundi(of[1] / 10.0) if of[1] > 0 else ""].filter(func(line: String) -> bool: return line != "")
		return [["FLOOR %d" % of[0], 30, bone, hud.heavy]] + about.map(func(line: String) -> Array: return [line, 20, Color(bone, 0.85), hud.plain]) + [["%d NAILS" % of[4] if of[4] != 1 else "1 NAIL", 17, gold, hud.plain]]
	if greets and tells <= 0:
		return [["EACH DEATH BRINGS COFFIN NAILS", 24, bone, hud.heavy], ["Nail something to the tree, and the next climb has more to choose from", 20, Color(bone, 0.85), hud.plain]]
	return []

func nail(at: Vector2, big: float) -> void:
	words.draw_rect(Rect2(at - Vector2(9, 0) * big, Vector2(18, 5) * big), Color("c8ced2"))
	words.draw_colored_polygon(PackedVector2Array([at + Vector2(-3.5, 5) * big, at + Vector2(3.5, 5) * big, at + Vector2(0, 30) * big]), Color("aab0b4"))
