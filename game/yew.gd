extends Node3D
# The dead tree behind the player's grave: the player climbs out, turns round and stands before the tree. On the branches hangs what the player can nail there
# with coffin nails (nails.gd): a branch for each build, for guns, coffins, sodas and more, and the kits stand at the foot. Around the tree stands a gravestone for each climb.
# Two steps (the user, 2026-12-31: "hard to see the tree, see the upgrades, read the text"): first the whole tree with a big sign on each branch, and with a click the player goes up to
# one branch (`near`), where everything hangs large, in the light of a lantern, with name and price on a tag. What needs something else first hangs on the chain of that other thing, with a padlock.
# Where a thing hangs comes from nails.gd alone (`lays_out`), so a new thing is only a line there.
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
const AWAY := 11.5 # metres from the tree to the player,
const TALL := 1.65 # and how high the player's eyes are
const SEES := 60.0 # degrees from top to bottom
const WALKS := 2.6 # seconds from the grave to the tree
const LOOKS_AT := 5.95 # metres over the ground
const NEAR := 0.66 # metres from the thing the mouse is on
const HITS := 0.14 # seconds from nail to nail
const WORDS := 330.0 # how wide the words on the display may be
# [where, colour, reach, how bright]: the moon behind the crown draws a cold edge around the wood and whatever hangs there, light comes from the front so that everything has a colour, and the lantern stands by the nails.
const LIGHTS := [[Vector3(-5.5, 11.6, -2.0), "9cc4ff", 9.0, 7.0], [Vector3(5.5, 11.6, -2.0), "9cc4ff", 9.0, 7.0], [Vector3(-6.5, 6.0, -1.8), "8fb8ff", 7.0, 5.0], [Vector3(6.5, 6.0, -1.8), "8fb8ff", 7.0, 5.0],
	[Vector3(-5.0, 7.0, 6.5), "c0ccec", 14.0, 5.2], [Vector3(5.0, 7.0, 6.5), "c0ccec", 14.0, 5.2], [Vector3(0.0, 11.5, 5.0), "c4d2f4", 9.0, 3.6], [Vector3(0.0, 2.6, 6.0), "ffd9a8", 9.0, 1.8], [Vector3(1.32, 0.62, 2.25), "ff9a40", 2.6, 1.6]]
const CHOPS := 3 # blows with the axe until the tree is bare
# The wood: on which side, how high, and which branches from the trunk outwards. The branches of the crown hang over the trunk.
const LIMBS := [[-1, 5.1, ["butcher", "coffins"]], [1, 5.1, ["ways", "wings"]], [-1, 8.25, ["undertaker", "evictor", "cold"]], [1, 8.25, ["guns", "sodas"]], [0, 11.35, ["pockets"]]]
const CELL := Vector2(1.22, 1.5) # metres from one thing to the next: to the side, and down to what hangs on the thing
const HIGH := 0.66 # metres from the wood, or from the end of the chain, down to the middle of a thing
const FRONT := 0.24 # how far before the middle of the trunk everything hangs
const KITS := Vector3(-7.2, 0.42, 1.7) # the first of the kits on the ground
const GAP := 0.45 # metres between two branches on the same wood
const TAG := 0.55 # metres from the middle of a thing down to the tag,
const OUT := 0.48 # and how far before the thing the tag hangs: before everything that belongs to the thing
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
var planks := {} # branch: {wood, count}, the sign of each
var spans := {} # branch: where everything of the branch is, as a Rect2, from the sign down to the lowest tag
var at := {} # id: the middle of each thing
var near := "" # the branch before the player, or "" for the whole tree
var stand := Transform3D() # where the player's eyes are, seen from the tree
var lanterns := {} # branch: the light on that branch
var twigs := {} # branch: a node with everything that belongs to the branch, but for the wood. Close up the player sees only that one branch
var turned := 9.0 # seconds since the player went to another branch
var soft := CameraAttributesPractical.new() # the city behind the branch is out of focus
var things := {} # id: {on: what swings, body, own: in colour, dark: the same in iron, fire, tag, paper, price, chain, lock, swing, speed, warm, at}
var stones: Array[Dictionary] = [] # {on, of: the climb, at, rises}
var over := "" # what the mouse is on: an id, a branch, "axe", "stone 3", or nothing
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

# The branches, from the kits on the ground up to the crown, left before right.
static func order() -> Array:
	return ["kits"] + LIMBS.reduce(func(all: Array, l: Array) -> Array:
		var some: Array = l[2].duplicate()
		if l[0] < 0:
			some.reverse()
		return all + some, [])

func opens() -> void:
	if wants or grave.how not in ["menu", "death", "out"] or not grave.landed:
		return
	if not things:
		builds()
	wants = true
	near = ""
	turned = 9.0
	stand = view()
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
	near = ""
	over = ""
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	grave.noise("damp_boot", 0.91)

# Up to that branch, or back to where the whole tree is in view.
func goes_to(branch: String) -> void:
	if near == branch:
		return
	near = branch
	over = ""
	turned = 0.0
	grave.noise("bough_cost" if branch else "damp_boot", randf_range(0.94, 1.06), -3)
	for id: String in things:
		things[id].speed += randfn(0, 0.25)

func total() -> int:
	return Nails.gain.reduce(func(sum: int, g: Array) -> int: return sum + g[1], 0)

func _exit_tree() -> void:
	Arena.rid(words)

# --- What the tree is made of ---

func builds() -> void:
	position = STANDS + Vector3.UP * grave.DEEP
	lays_out()
	var rng := Arena.seeded(77)
	var d := Dressing.new({}, 77)
	d.stuff = "worn"
	bough(d, rng, [Vector3(0, -0.2, 0), Vector3(0.12, 1.6, 0), Vector3(-0.12, 3.4, -0.05), Vector3(0.08, 5.4, 0), Vector3(-0.05, 7.6, 0), Vector3(0, LIMBS[-1][1], 0)], 1.15, 0.34)
	for k in 9: # roots
		var a := k * TAU / 9 + rng.randf_range(-0.2, 0.2)
		bough(d, rng, [Vector3(cos(a) * 0.3, 0.5, sin(a) * 0.3), Vector3(cos(a) * 1.1, 0.1, sin(a) * 1.1), Vector3(cos(a) * 1.95, -0.12, sin(a) * 1.95)], 0.38, 0.12)
	for l: Array in LIMBS:
		grows(d, rng, l)
	for of: Array in [[Vector3(0, LIMBS[-1][1], 0), Vector3(-0.3, 1, -0.4), 1.0], [Vector3(0.1, LIMBS[-1][1] - 0.2, 0), Vector3(0.4, 1, -0.5), 0.9]]: # the crown
		grave.limb(d, rng, of[0], of[1], of[2], 0.2, 3)
	Arena.batch(self, d.boxes)
	for branch: String in spans:
		twigs[branch] = Node3D.new()
		add_child(twigs[branch])
		signs(branch)
	for id: String in Nails.ALL:
		hangs(id)
	stands_there()
	mist()
	lamp = OmniLight3D.new()
	lamp.omni_range = 2.6
	lamp.light_color = Color("fff0d8")
	lamp.add_to_group("bare")
	add_child(lamp)
	for of: Array in LIGHTS:
		var light := Arena.lamp_of(Color(of[1]), of[2], of[3], of[0])
		light.add_to_group("bare")
		add_child(light)
	bits = MultiMeshInstance3D.new()
	bits.multimesh = Arena.many_of(Arena.box_mesh(Vector3.ONE), 90, "colors", 0)
	bits.material_override = Arena.coat
	bits.custom_aabb = AABB(Vector3(-9, -1, -5), Vector3(18, 14, 14))
	add_child(bits)
	words = Control.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.draw.connect(paint)
	soft.dof_blur_far_transition = 3.0

static func kids(id: String) -> Array:
	return Nails.ALL.keys().filter(func(one: String) -> bool: return Nails.ALL[one].get("after", "") == id)

static func roots(branch: String) -> Array:
	return Nails.ALL.keys().filter(func(one: String) -> bool: return Nails.ALL[one].on == branch and not Nails.ALL[one].has("after"))

# How many things hang beside each other under that one, in the end.
static func wide(id: String) -> int:
	return maxi(kids(id).reduce(func(sum: int, one: String) -> int: return sum + wide(one), 0), 1)

# Every thing hangs over the middle of what the thing leads to, and beside each other what leads nowhere.
func places(id: String, left: float, y: float) -> void:
	at[id] = Vector3(left + wide(id) * CELL.x / 2, y, FRONT)
	for one: String in kids(id):
		places(one, left, y - CELL.y)
		left += wide(one) * CELL.x

func lays_out() -> void:
	for l: Array in LIMBS:
		var rooms: Array = l[2].map(func(branch: String) -> float: return maxf(roots(branch).reduce(func(sum: int, id: String) -> int: return sum + wide(id), 0) * CELL.x, sign_long(branch)))
		var x: float = 0.75 if l[0] else -rooms[0] / 2 # from the trunk outwards
		for k: int in l[2].size():
			var branch: String = l[2][k]
			var left: float = x if l[0] >= 0 else -x - rooms[k]
			var all: float = roots(branch).reduce(func(sum: int, id: String) -> int: return sum + wide(id), 0) * CELL.x
			var from: float = left + (rooms[k] - all) / 2
			for id: String in roots(branch):
				places(id, from, l[1] - HIGH)
				from += wide(id) * CELL.x
			var low: float = Nails.ALL.keys().filter(func(id: String) -> bool: return Nails.ALL[id].on == branch).reduce(func(least: float, id: String) -> float: return minf(least, at[id].y), INF)
			spans[branch] = Rect2(left, low - TAG - 0.2, rooms[k], l[1] + 0.66 - low + TAG + 0.2)
			x += rooms[k] + GAP
	for k: int in Nails.KITS.size():
		at[Nails.KITS[k]] = KITS + Vector3(k * 1.06, 0, 0)
	spans.kits = Rect2(KITS.x - 0.75, -0.1, 1.06 * (Nails.KITS.size() - 1) + 1.5, 1.3)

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
		d.add(Vector3(thick, way.length() + thick * 0.35, thick), (line[k] + line[k + 1]) / 2, d.paint(["4a3a2c", "54422f", "3f3126"][rng.randi() % 3]), Basis(Quaternion(Vector3.UP, way.normalized())).get_euler())

# One limb, from the trunk out over everything that hangs there.
func grows(d: Dressing, rng: RandomNumberGenerator, l: Array) -> void:
	var high: float = l[1]
	for side: float in [l[0]] if l[0] else [-1.0, 1.0]:
		var holds: Array = []
		for branch: String in l[2]:
			for id: String in roots(branch):
				if at[id].x * side > 0.3:
					holds.append(Vector3(at[id].x, high + 0.07, 0))
		holds.sort_custom(func(a: Vector3, b: Vector3) -> bool: return absf(a.x) < absf(b.x))
		var ends: float = l[2].reduce(func(most: float, branch: String) -> float: return maxf(most, maxf(spans[branch].position.x * side, spans[branch].end.x * side)), 0.0)
		bough(d, rng, [Vector3(side * 0.15, high - (1.5 if l[0] else 2.4), 0), Vector3(side * 0.55, high - (0.55 if l[0] else 0.9), 0)] + holds + [Vector3(side * ends, high + 0.12, -0.05)], 0.46, 0.13)
		grave.limb(d, rng, Vector3(side * ends, high + 0.12, -0.05), Vector3(side, rng.randf_range(0.2, 0.6), rng.randf_range(-0.5, -0.1)), 0.7, 0.11, 2)
		for from: Vector3 in holds: # twigs that point up and back, never over what hangs there
			grave.limb(d, rng, from + Vector3(0, 0, -0.06), Vector3(side * rng.randf_range(0.2, 0.9), 0.9, -0.8), 0.45, 0.08, 1)
	if not l[0]: # and right over the trunk
		bough(d, rng, [Vector3(-0.9, high + 0.05, 0), Vector3(0.9, high + 0.07, 0)], 0.26, 0.26)

static func sign_long(branch: String) -> float:
	return maxf(2.0, Letters.heavy.get_string_size(Nails.BRANCHES[branch].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x * 0.3 / (96 * 0.714) + 0.36)

# The sign of a branch: nailed to the wood right behind the sign, with how much of the branch the player has. And a lantern, which burns brighter under the mouse.
func signs(branch: String) -> void:
	var of: Dictionary = Nails.BRANCHES[branch]
	var r: Rect2 = spans[branch]
	var on_ground := branch == "kits"
	var middle := Vector3(r.get_center().x, r.end.y - 0.32, FRONT + 0.06) if not on_ground else Vector3(KITS.x + 0.1, 1.42, KITS.z - 0.45) # the kits have room for a sign only at the end, or the sign stands before the coffins on the branch
	var long := sign_long(branch)
	var d := Dressing.new({}, hash(branch) % 99)
	d.stuff = "worn"
	for k in 2: # two boards
		d.add(Vector3(long + 0.03 * (k * 2 - 1), 0.27, 0.05), middle + Vector3(0.02 * (k * 2 - 1), 0.135 - 0.275 * k, -0.01), d.paint(["4a3522", "3e2c1b"][k]), Vector3(0, 0, 0.012 * (k * 2 - 1)))
	for side: float in [-1.0, 1.0]:
		var x: float = side * (long / 2 - 0.16)
		if on_ground: # two posts in the earth
			d.add(Vector3(0.09, 1.9, 0.07), Vector3(middle.x + x, 0.8, middle.z - 0.07), d.paint("2e2115"))
		else: # from the boards back into the wood
			d.add(Vector3(0.1, 0.5, FRONT + 0.1), middle + Vector3(x, -0.02, -FRONT / 2 - 0.07), d.paint("2a1e13"))
		for y: float in [0.11, -0.12]:
			d.add(Vector3(0.035, 0.035, 0.02), middle + Vector3(x, y, 0.025), d.paint("9aa0a4", 0.6))
	Arena.batch(twigs[branch], d.boxes)
	var name: Label3D = grave.written(of.name, 0.3, Arena.Shop.vivid(Color(of.color)).lightened(0.12), Letters.heavy)
	name.position = middle + Vector3(0, 0.1, 0.03)
	twigs[branch].add_child(name)
	var count: Label3D = grave.written("", 0.17, Color("e6d3a8"), Letters.signs)
	count.position = middle + Vector3(0, -0.155, 0.03)
	twigs[branch].add_child(count)
	planks[branch] = {name = name, count = count, at = middle}
	var hook := Vector3(middle.x - long / 2 - 0.16, middle.y - 0.42, FRONT + 0.05)
	lantern(twigs[branch], hook if not on_ground else Vector3(KITS.x - 0.75, 0.3, KITS.z + 0.1), 0.0 if on_ground else 0.3)
	var light := Arena.lamp_of(Color("ffc890"), maxf(r.size.x * 0.75, 3.2), 1.0, Vector3(r.get_center().x, r.get_center().y + 0.35, FRONT + 1.7))
	light.add_to_group("bare")
	twigs[branch].add_child(light)
	lanterns[branch] = light

func lantern(on: Node3D, hook: Vector3, cord: float) -> void:
	var d := Dressing.new({}, 3)
	var low := hook - Vector3(0, cord + 0.3, 0)
	if cord:
		d.add(Vector3(0.02, cord, 0.02), hook - Vector3(0, cord / 2, 0), d.paint("5a4a30"))
	for part: Array in [[Vector3(0.2, 0.05, 0.2), Vector3(0, 0.02, 0)], [Vector3(0.2, 0.04, 0.2), Vector3(0, 0.25, 0)], [Vector3(0.1, 0.07, 0.1), Vector3(0, 0.3, 0)], [Vector3(0.02, 0.22, 0.02), Vector3(-0.085, 0.14, -0.085)], [Vector3(0.02, 0.22, 0.02), Vector3(0.085, 0.14, -0.085)], [Vector3(0.02, 0.22, 0.02), Vector3(-0.085, 0.14, 0.085)], [Vector3(0.02, 0.22, 0.02), Vector3(0.085, 0.14, 0.085)]]:
		d.add(part[0], low + part[1], d.paint("2b2620"))
	Arena.batch(on, d.boxes)
	on.add_child(Arena.mesh_box(Vector3(0.08, 0.13, 0.08), Arena.glow(Color("ffb050"), 4.0), low + Vector3(0, 0.12, 0)))

# Mist stands behind the tree, so that no lit window of the city shines between the things.
func mist() -> void:
	var fades := Gradient.new()
	fades.set_color(0, Color(0.035, 0.05, 0.075, 0.93))
	fades.add_point(0.55, Color(0.035, 0.05, 0.075, 0.86))
	fades.set_color(fades.get_point_count() - 1, Color(0.035, 0.05, 0.075, 0.0))
	var picture := GradientTexture2D.new()
	picture.gradient = fades
	picture.fill = GradientTexture2D.FILL_RADIAL
	picture.fill_from = Vector2(0.5, 0.5)
	picture.fill_to = Vector2(1.0, 0.5)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_texture = picture
	look.disable_fog = true
	var sheet := MeshInstance3D.new()
	sheet.mesh = QuadMesh.new()
	sheet.mesh.size = Vector2(46, 27)
	sheet.material_override = look
	sheet.position = Vector3(0, 7.6, -1.9)
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)

# One thing: in colour, and in iron while the thing before is missing. What needs another thing hangs on that thing's chain and swings along.
func hangs(id: String) -> void:
	var of: Dictionary = Nails.ALL[id]
	var color := Color(Nails.BRANCHES[of.on].color)
	var on_ground: bool = of.on == "kits"
	var after: String = of.get("after", "")
	var from: Vector3 = at[id] + Vector3.UP * HIGH if not on_ground else at[id] * Vector3(1, 0, 1)
	var on := Node3D.new()
	(things[after].on if after else twigs[of.on]).add_child(on)
	on.position = from - (at[after] + Vector3.UP * HIGH if after else Vector3.ZERO)
	var chain := Node3D.new() # a cord from the wood, or the chain of the thing above
	on.add_child(chain)
	var lock := Node3D.new()
	on.add_child(lock)
	if after:
		links(chain, Vector3(0, 0.06, 0), Vector3(0, -HIGH + 0.3, 0))
		lock.position = Vector3(0, -0.2, 0.12)
		boxes(lock, [[Vector3(0, -0.05, 0), Vector3(0.24, 0.19, 0.08), "b8862e"], [Vector3(0, -0.05, 0.042), Vector3(0.05, 0.09, 0.01), "1c140e"], [Vector3(-0.075, 0.09, 0), Vector3(0.035, 0.12, 0.04), "9aa2a8"], [Vector3(0.075, 0.09, 0), Vector3(0.035, 0.12, 0.04), "9aa2a8"], [Vector3(0, 0.15, 0), Vector3(0.185, 0.035, 0.04), "9aa2a8"]])
	elif not on_ground: # from a peg in the wood
		chain.add_child(Arena.mesh_box(Vector3(0.05, 0.05, FRONT + 0.04), Arena.matte(Color("7a5a34")), Vector3(0, 0.0, -FRONT / 2)))
		chain.add_child(Arena.mesh_box(Vector3(0.024, HIGH - 0.28, 0.024), Arena.matte(Color("a88f5e")), Vector3(0, -(HIGH - 0.28) / 2, 0)))
	var some := kids(id)
	if some.size() > 1: # a bar under the thing, and what comes next hangs on the bar
		var low: float = -CELL.y + 0.04
		var ends: Array = [at[some[0]].x - at[id].x, at[some[-1]].x - at[id].x]
		boxes(on, [[Vector3((ends[0] + ends[1]) / 2, low, 0), Vector3(ends[1] - ends[0] + 0.1, 0.05, 0.05), "6a7278"]])
	if some:
		links(on, Vector3(0, -HIGH - 0.3, 0), Vector3(0, -CELL.y + 0.03, 0))
	var body := Node3D.new()
	body.position.y = -HIGH if not on_ground else 0.0
	on.add_child(body)
	var own := shape(id)
	own.scale = Vector3.ONE * (BIG if not on_ground else 1.0)
	body.add_child(own)
	var dark := own.duplicate()
	for part: GeometryInstance3D in dark.find_children("*", "GeometryInstance3D", true, false):
		part.material_override = Arena.matte(Color("78828e"))
		if part is MultiMeshInstance3D and part.multimesh.use_colors: # the colours are in the copies
			part.multimesh = part.multimesh.duplicate()
			for i: int in part.multimesh.instance_count:
				part.multimesh.set_instance_color(i, Color.WHITE)
	body.add_child(dark)
	var fire := Node3D.new() # of what the player has: a candle, and the nails in the tag
	body.add_child(fire)
	fire.add_child(Arena.mesh_box(Vector3(0.1, 0.07, 0.1), Arena.matte(Color("d9ccb0")), Vector3(0.36, -0.2, 0.1) if not on_ground else Vector3(0.0, 0.84, 0.05)))
	fire.add_child(Arena.mesh_box(Vector3(0.06, 0.12, 0.06), Arena.glow(Color("ffb050"), 4.5), Vector3(0.36, -0.1, 0.1) if not on_ground else Vector3(0.0, 0.94, 0.05)))
	var flame := Node3D.new() # a ring of light around the kit that the next climb starts with
	flame.hide()
	body.add_child(flame)
	if on_ground:
		for side: float in [-1.0, 1.0]:
			flame.add_child(Arena.mesh_box(Vector3(0.05, 0.86, 0.05), Arena.glow(Color("ffc24a"), 2.5), Vector3(side * 0.32, 0.43, 0.02)))
	# The tag: the name, and what the thing costs.
	var tag := Node3D.new()
	tag.position = Vector3(0, -TAG, OUT) if not on_ground else Vector3(0, 0.17, 0.3)
	tag.rotation.z = 0.02 * sin(from.x * 9)
	if not on_ground: # on a string
		body.add_child(Arena.mesh_box(Vector3(0.016, TAG - 0.2, 0.016), Arena.matte(Color("a88f5e")), Vector3(0.0, -0.08 - TAG / 2, OUT - 0.04)))
	body.add_child(tag)
	var paper := Arena.mesh_box(Vector3(CELL.x * 0.94, 0.3, 0.018), Arena.glow(Color("cdbf98"), 0.35))
	if on_ground:
		paper.scale.x = 0.88
	tag.add_child(paper)
	var room: float = CELL.x * 0.88 * (0.88 if on_ground else 1.0)
	var name: Label3D = grave.written(Nails.name_of(id), 0.1, grave.INK, Letters.heavy)
	name.pixel_size = minf(name.pixel_size, room / Letters.heavy.get_string_size(name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x)
	name.position = Vector3(0, 0.06, 0.012)
	tag.add_child(name)
	var price: Label3D = grave.written("", 0.08, grave.INK, Letters.signs)
	price.position = Vector3(0, -0.075, 0.012)
	tag.add_child(price)
	var nailed := Node3D.new()
	tag.add_child(nailed)
	for k: int in of.price:
		nailed.add_child(Arena.mesh_box(Vector3(0.03, 0.03, 0.03), Arena.matte(Color("d4dade")), Vector3((k - (of.price - 1) / 2.0) * 0.11, 0.13, 0.015)))
	things[id] = {on = on, body = body, own = own, dark = dark, fire = fire, flame = flame, tag = tag, paper = paper, price = price, nailed = nailed, chain = chain, lock = lock, swing = 0.0, speed = 0.0, warm = 0.0, at = at[id] + Vector3(0, 0.0 if not on_ground else 0.02, 0.1), color = color, phase = from.x * 1.7}

# An iron chain between two places.
func links(root: Node3D, from: Vector3, to: Vector3) -> void:
	var many := maxi(roundi(from.distance_to(to) / 0.062), 1)
	var all := []
	for k in many:
		all.append([from.lerp(to, (k + 0.5) / many), Vector3(0.042 if k % 2 else 0.014, from.distance_to(to) / many * 1.3, 0.014 if k % 2 else 0.042), "767d84"])
	boxes(root, all)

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

# A crow. The crows of what the player owns have bright eyes.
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
	Arena.batch(self, d.boxes)
	lantern(self, Vector3(1.34, 0.3, 2.2), 0.0)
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
		var place := Vector3((3.0 + column * 1.3 if column < 4 else -7.9 - (column - 4) * 1.3) + rng.randf_range(-0.15, 0.15), 0, 2.5 - row * 1.5 + rng.randf_range(-0.2, 0.2))
		var tall := 0.5 + 0.028 * mini(of[0], 16) # low, or the stones hide what hangs on the lowest branches
		var on := Node3D.new()
		on.position = place
		on.rotation = Vector3(rng.randfn(0, 0.05), rng.randfn(0, 0.1) - place.x * 0.04, rng.randfn(0, 0.06))
		var pale: Array = ["8a938d", "7f8a84", "959e98"] if not of[5] else ["cfc6ae", "bdb399", "ddd5c0"]
		var d := Dressing.new({}, 100 + k)
		d.stuff = "worn"
		d.add(Vector3(0.74, tall * 0.8, 0.17), Vector3(0, tall * 0.4, 0), d.paint(pale[k % 3]))
		d.add(Vector3(0.54, tall * 0.2, 0.17), Vector3(0, tall * 0.88, 0), d.paint(pale[(k + 1) % 3]))
		d.add(Vector3(0.8, 0.12, 0.3), Vector3(0, 0.04, 0.05), d.paint("4e6038"))
		Arena.batch(on, d.boxes)
		var number: Label3D = grave.written(str(of[0]), 0.24, Color("2a0d0a"), Letters.heavy)
		number.position = Vector3(0, tall * 0.58, 0.09)
		on.add_child(number)
		add_child(on)
		stones.append({on = on, of = of, at = place + Vector3.UP * tall * 0.6, rises = -0.6 if k == 0 and Nails.gain and not greets else 9.0, y = 0.0})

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
		grave.eye.attributes = null
		hide()
		if words.get_parent():
			words.get_parent().remove_child(words)
		grave.reveal()
		return
	if int(was * 6) != int(up * 6) and up > 0.3 and up < 0.98:
		grave.noise("damp_boot", randf_range(0.96, 1.13), -4)
	looks(delta)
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
	lamp.position = lamp.position.lerp(spot + Vector3(-0.25, 0.3, 0.9), 1 - exp(-delta * 10))
	lamp.light_energy = lerpf(lamp.light_energy, 1.1 * float(over in things or over.is_valid_int()), 0.2)
	for branch: String in lanterns:
		var bright := 1.1 if near == "" else 0.25
		if branch == near:
			bright = 2.3
		elif branch == over:
			bright = 2.8
		lanterns[branch].light_energy = lerpf(lanterns[branch].light_energy, bright * (1 + 0.05 * sin(clock * 11 + lanterns[branch].position.x)), 1 - exp(-delta * 6))
		planks[branch].name.scale = planks[branch].name.scale.lerp(Vector3.ONE * (1.08 if branch == over else 1.0), 1 - exp(-delta * 12))
	grave.lamp.light_energy *= 1 - up
	turned += delta
	for branch: String in twigs: # the others go while the player is on the way
		twigs[branch].visible = near == "" or branch == near or turned < 0.22
	if up > 0.9:
		counts(delta)
	falls(delta)
	words.queue_redraw()

# Whether the words stand under the branch, and not beside: a wide branch leaves no room at the side.
func is_wide(branch: String) -> bool:
	var size := get_viewport().get_visible_rect().size
	return spans[branch].size.x / spans[branch].size.y > size.x / size.y * 0.72

# Where the player's eyes go, seen from the tree: back where the whole tree is in view, or right before a branch. The words of the display get a third of the width, or a quarter of the height.
func view() -> Transform3D:
	var size := get_viewport().get_visible_rect().size
	if near == "":
		return Transform3D(Basis.from_euler(Vector3(atan2(LOOKS_AT - TALL, AWAY), 0, 0)), Vector3(0, TALL, AWAY))
	var r: Rect2 = spans[near]
	var high := 2 * tan(deg_to_rad(sees(size)) / 2) # metres in view for each metre away
	var broad := high * size.x / size.y
	var middle := r.get_center()
	var away: float
	if is_wide(near):
		away = maxf(r.size.x * 1.06 / broad, r.size.y * 1.08 / (high * 0.74))
		middle.y -= high * away * 0.12
	else:
		away = maxf(r.size.y * 1.1 / high, r.size.x * 1.05 / (broad * 0.62))
		middle.x -= broad * away * 0.17
	return Transform3D(Basis(), Vector3(middle.x, middle.y, away + (FRONT + OUT if near != "kits" else KITS.z + 0.3))) # the tags are what has to fit

func sees(size: Vector2) -> float:
	return clampf(SEES * clampf(1.62 / (size.x / size.y), 1, 1.5), SEES, 95)

# Out of the grave, round, and some steps to the tree. Then up to the branches.
func looks(delta: float) -> void:
	var eye: Camera3D = grave.eye
	var s := smoothstep(0, 1, up)
	var u := smoothstep(0.12, 1.0, up)
	var high: float = grave.DEEP + TALL
	var from := Vector3(0, high, 1.2).bezier_interpolate(Vector3(-9.0, high, 1.5), Vector3(-10.0, high, STANDS.z + AWAY), Vector3(0, high, STANDS.z + AWAY), u) # around the tree, past the outer branches
	from.y += sin(up * TAU * 3) * 0.035 * smoothstep(0.3, 0.5, up) * smoothstep(1.0, 0.85, up) * hud.movement.value
	var pitch: float = lerpf(grave.UP, atan2(LOOKS_AT - TALL, AWAY), smoothstep(0.1, 0.75, up))
	var yaw: float = -1.75 * smoothstep(0.08, 0.5, up) * (1 - smoothstep(0.5, 1.0, up)) # with the eyes on the tree
	var there := Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), from)
	stand = stand.interpolate_with(view(), 1 - exp(-delta * 4.5) if not grave.still() else 1.0)
	there = there.interpolate_with(Transform3D(stand.basis, stand.origin + position), smoothstep(0.85, 1.0, up))
	var shock: float = grave.shock * hud.Settings.now.shaking
	there.basis = there.basis * Basis.from_euler(Vector3(-grave.look.y * 0.03 + shock * sin(clock * 60) * 0.02, -grave.look.x * 0.035, shock * sin(clock * 47) * 0.02))
	eye.transform = eye.transform.interpolate_with(there, smoothstep(0, 0.3, up))
	eye.fov = lerpf(eye.fov, sees(get_viewport().get_visible_rect().size), s)
	eye.attributes = soft
	soft.dof_blur_far_enabled = near != ""
	soft.dof_blur_far_distance = stand.origin.z + 0.9
	soft.dof_blur_amount = 0.09

# What the mouse is on: a branch, as long as the player looks at the whole tree, and then the things on that branch.
func points() -> void:
	var before := over
	over = ""
	if up < 0.95 or not wants or hud.asks() or hud.console.visible:
		return
	var from := to_local(grave.eye.project_ray_origin(grave.pointer))
	var way: Vector3 = global_basis.inverse() * grave.eye.project_ray_normal(grave.pointer)
	var all := {} # [where, how big]
	if near:
		for id: String in things:
			if Nails.ALL[id].on == near:
				all[id] = [things[id].at - Vector3(0, 0.14, 0), 1.0]
	else:
		all.axe = [Vector3(AXE.x + 0.12, 0.62, 1.5), 0.85]
		for k in stones.size():
			all[str(k)] = [stones[k].at, 0.7]
	var least := NEAR
	for what: String in all:
		var off: float = (all[what][0] - from).cross(way).length() / all[what][1]
		if off < least:
			least = off
			over = what
	if not near and not over:
		for branch: String in spans:
			var hit := from + way * ((KITS.z if branch == "kits" else FRONT) - from.z) / way.z
			if spans[branch].grow(0.12).has_point(Vector2(hit.x, hit.y)):
				over = branch
	if over != before:
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if over in things or over in spans or over == "axe" else Input.CURSOR_ARROW)
		if over:
			grave.noise("etch", 0.94, -11)
			if over in things:
				things[over].speed += 0.5

func sways(th: Dictionary, id: String, delta: float) -> void:
	var needed := false # whether the thing under the mouse waits for this thing
	var next: String = over if over in things and not Nails.in_reach(over) else ""
	while next:
		next = Nails.ALL[next].get("after", "")
		if next == id and not Nails.has(id):
			needed = true
	th.warm = move_toward(th.warm, float(id == over or needed), delta * 6)
	th.speed += (-th.swing * 13 - th.speed * 1.1 + sin(clock * 0.9 + th.phase) * 0.16) * delta
	th.swing += th.speed * delta
	th.body.scale = Vector3.ONE * (1 + 0.1 * th.warm * (1.0 if not needed else 0.75 + 0.45 * sin(clock * 7)))
	match Nails.ALL[id].on:
		"kits": th.flame.visible = Nails.kit == id
		_: th.on.rotation = Vector3(0, 0, th.swing * (0.55 if not Nails.ALL[id].has("after") else 0.25))
	if Nails.ALL[id].on != "kits":
		th.own.rotation.y = sin(clock * 0.5 + th.phase) * 0.2
		th.dark.rotation.y = th.own.rotation.y
	th.tag.visible = near == Nails.ALL[id].on
	th.paper.material_override = Arena.glow(Color("f08a24") if needed else Color("d8b45c") if Nails.can_buy(id) else Color("9cbf70") if Nails.has(id) else Color("b8ab88") if Nails.in_reach(id) else Color("858074"), 0.22)
	th.lock.rotation.z = 0.25 * sin(clock * 22) * maxf(th.lock.get_meta("shakes", 0.0), 0.0)
	th.lock.set_meta("shakes", th.lock.get_meta("shakes", 0.0) - delta * 2.5)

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
			match event.button_index:
				MOUSE_BUTTON_LEFT:
					points()
					uses(over)
				MOUSE_BUTTON_RIGHT: steps_back()
				MOUSE_BUTTON_WHEEL_UP when near: beside(1)
				MOUSE_BUTTON_WHEEL_DOWN when near: beside(-1)
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER]:
			steps_back()
			return true
		if near and event.keycode in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]:
			beside(1 if event.keycode in [KEY_RIGHT, KEY_D] else -1)
			return true
	return event is InputEventKey and (grave.lobby != null or event.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER]) # F would ring the bell of the lobby

func steps_back() -> void:
	if near:
		goes_to("")
	else:
		closes()

# The branch beside this one.
func beside(way: int) -> void:
	var all := order()
	goes_to(all[posmod(all.find(near) + way, all.size())])

func uses(what: String) -> void:
	if what == "axe":
		hits()
	elif what in spans:
		goes_to(what)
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
		things[what].lock.set_meta("shakes", 1.0)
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
		var place: Vector3 = th.tag.global_position - global_position
		grave.noise("nail_home" if h[1] == 0 else "nail_drive", 0.83 + 0.073 * (Nails.ALL[h[0]].price - h[1]))
		grave.shock = maxf(grave.shock, 0.22)
		sparks(place + Vector3(0, 0, 0.15), 7, ["ffd890", "ffb050", "6a5236"], 2.4)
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
		for next: String in kids(h[0]): # the padlocks of what comes next spring open
			sparks(at[next] + Vector3(0, HIGH - 0.2, 0.2), 14, ["ffd890", "b8862e", "9aa2a8"], 2.6)
			things[next].speed += 1.4
			grave.noise("nail_home", 1.4, -4)

func freshens() -> void:
	var busy: Array = hammers.map(func(h: Array) -> String: return h[0])
	for id: String in things:
		var th: Dictionary = things[id]
		var mine: bool = Nails.has(id) and id not in busy
		var open: bool = Nails.in_reach(id) and Nails.ALL[id].get("after", "") not in busy
		th.fire.visible = mine
		th.nailed.visible = mine
		th.own.visible = open
		th.dark.visible = not open
		th.lock.visible = Nails.ALL[id].has("after") and not open
		for part: GeometryInstance3D in th.chain.find_children("*", "GeometryInstance3D", true, false) if Nails.ALL[id].has("after") else []:
			part.material_override = Arena.glow(Color("e8a040"), 0.55) if open else Arena.matte(Color("5c636a"))
		th.price.text = "YOURS" if mine else "LOCKED" if not open else "%d NAILS" % Nails.ALL[id].price
	for branch: String in planks:
		var all: Array = Nails.ALL.keys().filter(func(id: String) -> bool: return Nails.ALL[id].on == branch)
		var can: int = all.filter(Nails.can_buy).size()
		planks[branch].count.text = "%d OF %d" % [all.filter(Nails.has).size(), all.size()] + ("   %d TO BUY" % can if can else "")
		planks[branch].count.modulate = Color("ffc24a") if can else Color("b3a68a")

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
	var across: float = hud.text(Vector2(62, 62), str(roundi(counted)), 48, bone)
	hud.text(Vector2(72 + across, 60), "COFFIN NAILS" if roundi(counted) != 1 else "COFFIN NAIL", 20, Color(bone, 0.75), -1, hud.plain)
	# The keys: at the top right, and close to a branch in one row at the bottom, where no sign hangs.
	var keys := Vector2(size.x - 190, 32) if not near else Vector2(190, size.y - 38)
	var back: float = hud.key(keys, hud.Keys.cap("ESC"), 17)
	hud.text(keys + Vector2(8 + back, 18), "the whole tree" if near else "into the grave", 17, Color(bone, 0.8), -1, hud.plain)
	if near:
		var one: float = hud.key(keys - Vector2(150, 0), "A", 17)
		var two: float = hud.key(keys + Vector2(one - 146, 0), "D", 17)
		hud.text(keys + Vector2(one + two - 138, 18), "next branch", 17, Color(bone, 0.8), -1, hud.plain)
	var under := near != "" and is_wide(near) # the words stand below a wide branch, and beside the others
	var big := 1.25 if near else 1.0
	var room := WORDS * big if not under else size.x * 0.8
	var lines := says()
	var y := 92.0 if not near else size.y * 0.3
	if under:
		y = size.y * 0.76
	for line: Array in lines:
		for part: String in hud.folded(line[0], roundi(line[1] * big), room * (0.72 if line[3] == hud.heavy else 1.0)):
			y += line[1] * big * 1.2
			hud.text(Vector2(40 if not under else size.x / 2, y), part, roundi(line[1] * big), line[2], -1 if not under else 0, line[3])
		y += 5 * big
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
			state = "LOCKED. FIRST NAIL UP " + Nails.name_of(of.after)
			color = Color("ffb347")
		elif Nails.can_buy(over):
			state = "CLICK: %d NAILS" % of.price
		else:
			state = "%d NAILS. %d MORE TO GO" % [of.price, of.price - Nails.nails]
			color = Color("e0563a")
		return [[Nails.name_of(over), 30, Arena.Shop.vivid(things[over].color), hud.heavy], [what, 20, bone, hud.plain], [state, 17, color, hud.plain]]
	if over in spans:
		var all: Array = Nails.ALL.keys().filter(func(id: String) -> bool: return Nails.ALL[id].on == over)
		return [[Nails.BRANCHES[over].name, 30, Arena.Shop.vivid(Color(Nails.BRANCHES[over].color)), hud.heavy], ["%d of %d are yours" % [all.filter(Nails.has).size(), all.size()], 20, bone, hud.plain], ["CLICK: GO UP TO THIS BRANCH", 17, gold, hud.plain]]
	if near and not over:
		return [[Nails.BRANCHES[near].name, 30, Arena.Shop.vivid(Color(Nails.BRANCHES[near].color)), hud.heavy], ["Point at a thing to read what the thing does", 20, Color(bone, 0.8), hud.plain]]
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
