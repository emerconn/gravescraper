extends Node3D
# Things the player walks up to and uses. Coffins, each with an upgrade, and the stands beside the coffins come up by the stairs when a floor is
# cleared. The mystery box and a crate of ammo are out on the floor while you fight, and Black Forge on the floor before the first boss and on every floor from 6 on.

const Arena := preload("res://game/arena.gd")
const Guns := preload("res://game/guns.gd")
const Perks := preload("res://game/perks.gd")
const Nails := preload("res://game/nails.gd")
const Dressing := preload("res://game/dressing.gd")
const Floors := preload("res://game/floors.gd")
const Press := preload("res://game/press.gd")
const Kit := preload("res://game/kit.gd")
const Soda := preload("res://game/soda.gd")
const Hole := preload("res://game/hole.gd")
const Bench := preload("res://game/bench.gd")
const Rack := preload("res://game/rack.gd")
const GunRack := preload("res://game/gunrack.gd")
const NEAR := 1.35 # metres from the front of the shop, for F to be about the shop at all (`before_you`)
const ASIDE := 0.3 # and so far past the shop's sides the player may stand and look
# Half as wide as each shop is, how far the shop's front is from the shop's middle, and how high the shop is.
const FRONTS := {gun = [0.9, 0.27, 2.4], heal = [0.9, 0.27, 2.4], redeal = [0.5, 0.3, 1.9], ammo = [0.9, 0.27, 1.3], bench = [1.15, 0.42, 2.7], box = [0.98, 0.32, 1.3], pap = [0.98, 0.39, 2.6], soda = [1.18, 0.42, 2.7], way = [0.77, 0.16, 2.2], kit = [0.62, 0.68, 2.0], bet = [0.58, 0.34, 1.9], coffin = [0.48, 0.25, 2.1]}
const BOX_PRICE := 950
const PAP_PRICES := [5000, 10000]

const PERKS := Perks.ALL
const COLORS := {gun = "e8e0c8", ammo = "5dff8f", heal = "ff4a5a", box = "ffb040", pap = "c04dff", redeal = "ffd84a", kit = "7adfff", soda = "ff8a5a", way = "e8e0c8", bench = "ffb46a", bet = "a8ff62"}
const TITLES := {pap = "BLACK FORGE", redeal = "DIG AGAIN"} # ammunition, bandages and the gunsmith need no name (the user, 2026-12-30)
const RACK := 2.1 # how wide the gunsmith's wall is
const BOARDS := -0.143 # and where the front of the boards is
const RAG_LIES := Vector3(0.56, 0.955, 0.3)
const UP := 0.06 # how much higher everything on the gunsmith's wall hangs than at first, so the gun on the bench hides nothing
const GUN_BELOW := 1.0 # metres. A player who looks lower than that at the wall looks at the gun on the bench
const TICK := [Vector2(-3, 0), Vector2(-2, -1), Vector2(-1, -2), Vector2(0, -1), Vector2(1, 0), Vector2(2, 1), Vector2(3, 2), Vector2(-3, 1), Vector2(-2, 0), Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1), Vector2(2, 2), Vector2(3, 3)] # in blocks
const FLOATS := 1.34 # how high above the plinth a thing for the pockets turns
const DEPTH := 2.8 # how far under the floor the shops start
const READS := 6.4 # metres from which you can read what a coffin does,
const PAST := 5.8 # and what a way up is like: only once you're past the coffins, or both are written on top of each other
# A coffin's outline from the feet up: [height of each part, how wide the part is].
const COFFIN := [[0.3, 0.6], [0.35, 0.72], [0.4, 0.86], [0.42, 0.98], [0.3, 0.84], [0.28, 0.64]]

var arena: Node3D
var kind := "" # gun, ammo, heal, box, pap, redeal, kit, soda, way, bench or coffin
var item := "" # which gun, upgrade or thing for your pockets
var shown: Node3D # the gun on display, or what floats in the coffin
var priced: Label3D # what the plaque of a consumable says about the price
var lid: Node3D
var press: Press # Black Forge
var offers := {} # the other floor, or nothing for the usual one
var cans: Array[MeshInstance3D] = [] # in the soda machine, and the light behind each
var lamps: Array[MeshInstance3D] = []
var tags: Array[Label3D] = [] # and what each can costs
var taken: Array[String] = [] # sodas that the player has pulled out of this machine
var hole: Hole # in the mystery box
var paid := false # the box is the player's until the player has got something out of the box, or the box has got the player
var dark: RefCounted # and what's in there then (dark.gd)
var gunrack: GunRack # that sells a gun
var gifted := false # one usable is free after a blackout
var walls := {} # the gunsmith's wall for each gun the player carries: {root, racks, to_come}
var rag: Node3D # on the gunsmith's bench. Pale, until the rag has wiped a gun
var racks: Array[Dictionary] = [] # on the gunsmith's wall, for each attachment: {id, at, laid: how the attachment hangs (rack.gd), gun: what turns, part: the attachment in there, shape: on the boards behind, rests: whether the attachment hangs still, price, tick, lamp}
var to_rack: Array[Dictionary] = [] # still to come, one after another
var waits := false # the shop has stood here since the player left, on a floor the player has come back to: the player can't use the shop any more (memory.gd)
var says: Label3D # what a coffin does, while the player looks at the coffin
var boards: Node3D # nailed over the lid of a coffin you turned down
var shut: StaticBody3D # and what is solid about that lid
var gaping := false # and a zombie broke out of the coffin (vigil.gd)
var seeps: Node3D # the light through the coffin's back

func _ready() -> void:
	add_to_group("shops")
	build()
	if waits:
		remove_from_group("shops")
		for part: Node3D in find_children("*", "Label3D", false, false) + find_children("*", "OmniLight3D", false, false):
			part.hide()
		for m: MeshInstance3D in find_children("*", "MeshInstance3D", false, false): # the shop's edges ran on the same power
			if m.material_override is Arena.Paint and m.material_override.emission != Color.BLACK:
				m.material_override = arena.slate
		if lid:
			nail_shut()
			seeps.hide()
		if hole:
			hole.sleeps()

# The player turned the coffin down, so the coffin is shut for good: three boards across the lid, big nails, and what was in the coffin only as a mark on the lid.
func nail_shut() -> void:
	shown.reparent(lid, false)
	shown.position = Vector3(0.49, 1.56, 0.05)
	shown.scale = Vector3(0.62, 0.62, 0.2)
	boards = Node3D.new()
	boards.position = Vector3(0, 0, 0.31)
	add_child(boards)
	var parts := []
	for b: Array in [[0.52, 0.16, "6e5232"], [1.12, -0.13, "7d5f3a"], [1.74, 0.21, "64492c"]]:
		var along := Vector2.from_angle(b[1])
		parts.append([Vector3(0, b[0], 0), Vector3(1.24, 0.17, 0.05), b[2], b[1]])
		for side: float in [-0.5, -0.4, 0.42, 0.51]:
			parts.append([Vector3(along.x * side, b[0] + along.y * side + 0.03 * signf(fmod(side * 10, 2) - 0.5), 0.035), Vector3(0.045, 0.045, 0.03), "26282a"])
	show_boxes(parts, boards)

# A zombie hits the lid from inside.
func jolt(hard: float) -> void:
	if not is_instance_valid(boards) or gaping:
		return
	var give := create_tween().set_parallel()
	lid.rotation.y = -0.16 * hard
	boards.rotation = Vector3(0.07 * hard, 0, randf_range(-0.09, 0.09) * hard)
	boards.position.z = 0.31 + 0.11 * hard
	rotation.x = 0.055 * hard
	give.tween_property(lid, "rotation:y", 0.0, 0.16)
	give.tween_property(boards, "position:z", 0.31 + 0.03 * hard, 0.16)
	give.tween_property(self, "rotation:x", 0.0, 0.2)

# And is out.
func burst_open() -> void:
	gaping = true
	var out := global_basis.z
	for k in 13: # the lid in planks, and the boards
		var size := Vector3(randf_range(0.12, 0.3), randf_range(0.35, 1.0), 0.06) if k < 7 else Vector3(randf_range(0.3, 0.7), 0.17, 0.05) if k < 11 else Vector3(0.1, 0.12, 0.05)
		var look := Arena.matte(Color(["7a5c36", "6e502e", "84683e"][k % 3]).darkened(randf() * 0.3))
		arena.gib_body(Arena.mesh_box(size, look), Transform3D(global_basis * Basis(Vector3.BACK, randfn(0, 0.5)), to_global(Vector3(randf_range(-0.35, 0.35), randf_range(0.4, 1.9), 0.4))), AABB(-size / 2, size),
			out * randf_range(3, 9) + global_basis.x * randfn(0, 2.4) + Vector3.UP * randf_range(1, 4), look)
	for big: bool in [false, true]:
		var chips = arena.burst(global_position + Vector3.UP * 1.2 + out * 0.3, Color("6a4c30"), 26 if big else 46, 0.2 if big else 0.07)
		chips.direction = out + Vector3.UP * 0.3
		chips.spread = 60
		chips.slowest = 2
		chips.fastest = 11
		chips.life = 1.1
	lid.hide()
	shut.queue_free()
	boards.hide()
	arena.stains.sheds(global_transform * AABB(Vector3(-0.55, 0, 0.17), Vector3(1.1, 2.2, 0.3)), out)
	arena.clots.soon()

func build() -> void:
	if kind == "coffin":
		build_coffin()
		return
	var color := Color(COLORS[kind])
	if kind == "pap":
		build_press(color)
		return
	if kind == "soda":
		build_machine(color)
		return
	if kind == "way":
		build_way()
		return
	if kind == "bet":
		arena.bets.builds(self)
		return
	if kind == "kit":
		build_plinth(color)
		return
	if kind == "box":
		Arena.hard(self, Hole.solid())
		hole = Hole.new(arena)
		add_child(hole)
		return
	if kind == "redeal":
		build_shovel()
		return
	if kind == "heal":
		build_cabinet(color)
		return
	if kind == "bench":
		build_bench(color)
		return
	if kind == "ammo":
		build_ammo(color)
		return
	gunrack = GunRack.new(self)
	add_child(gunrack)
	label(Guns.ALL[item].name, color, Vector3(0, 2.22, 0.18))
	show_gun(item)

# --- Ammo ---

# Crates off a truck (the user: stacked ammo crates with loose ammo and belts, realistic): a pallet with two long crates, a crate across the crates, an
# open crate full of cartridges with a belt that runs out over the edge and down to the floor, steel cans, and loose rounds everywhere.
func build_ammo(color: Color) -> void:
	Arena.hard(self, [[Vector3(0, 0.05, 0), Vector3(1.86, 0.1, 0.66)], [Vector3(-0.45, 0.3, 0), Vector3(0.84, 0.4, 0.52), 0.03], [Vector3(0.46, 0.3, -0.01), Vector3(0.8, 0.4, 0.5), -0.05], [Vector3(-0.42, 0.66, -0.04), Vector3(0.74, 0.32, 0.44), 0.14], [Vector3(0.44, 0.65, -0.02), Vector3(0.72, 0.3, 0.44), -0.1]])
	var rng := Arena.seeded(7)
	var pallet := []
	for k in 5:
		pallet.append([Vector3(0, 0.085, -0.28 + k * 0.14), Vector3(1.86, 0.03, 0.11), ["6e5636", "5f4a2e", "7a6040"][k % 3]])
	for x: float in [-0.8, 0.0, 0.8]:
		pallet.append([Vector3(x, 0.035, 0), Vector3(0.1, 0.07, 0.66), "4f3d26"])
	show_boxes(pallet, self)
	crate(Vector3(-0.45, 0.1, 0.0), Vector3(0.84, 0.4, 0.52), 0.03, "7.62", rng)
	crate(Vector3(0.46, 0.1, -0.01), Vector3(0.8, 0.4, 0.5), -0.05, "12 GA", rng)
	crate(Vector3(-0.42, 0.5, -0.04), Vector3(0.74, 0.32, 0.44), 0.14, "9 MM", rng)
	var open := crate(Vector3(0.44, 0.5, -0.02), Vector3(0.72, 0.3, 0.44), -0.1, "", rng)
	var brass := []
	for x in 9: # upright cartridges, row by row, and some are gone
		for z in 5:
			if rng.randf() > 0.1:
				standing(brass, Transform3D(Basis(Vector3(rng.randf_range(-0.08, 0.08), 0, rng.randf_range(-0.08, 0.08)).normalized(), 0.06), Vector3(-0.29 + x * 0.072, 0.2 + rng.randf_range(-0.01, 0.01), -0.15 + z * 0.072)), 1.5)
	Arena.batch(open, brass)
	show_boxes([[Vector3(0.0, 0.17, -0.27), Vector3(0.74, 0.44, 0.03), "7a6040", 0.04], [Vector3(-0.2, 0.17, -0.25), Vector3(0.06, 0.4, 0.02), "5f4a2e", 0.04], [Vector3(0.2, 0.17, -0.25), Vector3(0.06, 0.4, 0.02), "5f4a2e", 0.04]], open) # the lid leans behind the crate
	can(Vector3(-0.5, 0.82, 0.0), 0.3)
	can(Vector3(-0.24, 0.82, -0.08), -0.12)
	can(Vector3(-0.74, 0.0, 0.47), 0.5)
	# The belt: out of the open crate, over the edge, down the front, and in a curl on the floor.
	var way := PackedVector3Array([Vector3(0.2, 0.78, -0.05), Vector3(0.2, 0.84, 0.1), Vector3(0.19, 0.83, 0.23), Vector3(0.18, 0.72, 0.29), Vector3(0.16, 0.45, 0.3), Vector3(0.17, 0.2, 0.33), Vector3(0.2, 0.05, 0.4), Vector3(0.34, 0.025, 0.52), Vector3(0.56, 0.025, 0.56), Vector3(0.72, 0.03, 0.46), Vector3(0.66, 0.035, 0.36)])
	var second := PackedVector3Array([Vector3(-0.08, 0.85, 0.12), Vector3(-0.06, 0.84, 0.22), Vector3(-0.06, 0.74, 0.27), Vector3(-0.08, 0.55, 0.285), Vector3(-0.05, 0.42, 0.29)])
	var links := []
	for line: PackedVector3Array in [way, second]:
		belt(links, line)
	for k in 34: # loose rounds: on the floor before the crates, and on top of the crates
		var low := k < 22
		var at := Vector3(rng.randf_range(-0.85, 0.85), 0.014, rng.randf_range(0.36, 0.62)) if low else Vector3(rng.randf_range(-0.75, 0.05), 0.836, rng.randf_range(-0.2, 0.15))
		standing(links, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2), at), 1.35)
	for k in 7: # and shells for the sawed-off
		var lies := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(0.3 + rng.randf_range(-0.2, 0.5), 0.0235 + k * 0.0004, rng.randf_range(0.36, 0.64)))
		links.append([lies, Vector3(0.036, 0.036, 0.08), Arena.matte(Color("a3201a"))])
		links.append([lies * Transform3D(Basis(), Vector3(0, 0, 0.045)), Vector3(0.039, 0.039, 0.022), metal("c89a3c")])
	Arena.batch(self, links)
	light(color.lerp(Color("ffe6b8"), 0.75), Vector3(0.1, 1.5, 0.9))
	get_child(-1).omni_range = 3.6

static func metal(color: String) -> Material:
	return Arena.matte(Color(color))

# A crate of planks: battens on the corners, rope handles, black iron corners, and what's in the crate stencilled on the front. at: the middle of the bottom.
func crate(at: Vector3, size: Vector3, turn: float, says_front: String, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = turn
	add_child(root)
	var parts := []
	var open := says_front == ""
	var woods := ["6b6a3c", "5e5d34", "757444", "62603a"] # army green over pale wood
	var rows := roundi(size.y / 0.1)
	for k in rows:
		var y := (k + 0.5) * size.y / rows
		for side: float in [-1.0, 1.0]:
			parts.append([Vector3(0, y, side * (size.z / 2 - 0.012)), Vector3(size.x, size.y / rows - 0.008, 0.024), woods[rng.randi() % 4]])
			parts.append([Vector3(side * (size.x / 2 - 0.012), y, 0), Vector3(0.024, size.y / rows - 0.008, size.z - 0.04), woods[rng.randi() % 4]])
	parts.append([Vector3(0, 0.03, 0), Vector3(size.x - 0.03, 0.05, size.z - 0.03), "2e2c1c"])
	if open:
		parts.append([Vector3(0, size.y * 0.35, 0), Vector3(size.x - 0.05, 0.04, size.z - 0.05), "3a2d1c"])
	else:
		for k in 4:
			parts.append([Vector3(0, size.y - 0.01, (k - 1.5) * size.z / 4), Vector3(size.x - 0.004, 0.026, size.z / 4 - 0.008), woods[rng.randi() % 4]])
	for x: float in [-1.0, 1.0]:
		parts.append([Vector3(x * size.x * 0.32, size.y / 2, size.z / 2 + 0.008), Vector3(0.06, size.y, 0.022), "4c4a2a"]) # battens
		parts.append([Vector3(x * size.x * 0.32, size.y - 0.03, size.z / 2 + 0.024), Vector3(0.05, 0.05, 0.014), "23262a"]) # and clasps
		for z: float in [-1.0, 1.0]:
			for y: float in [0.03, size.y - 0.03]:
				parts.append([Vector3(x * (size.x / 2 - 0.02), y, z * (size.z / 2 - 0.02)), Vector3(0.056, 0.062, 0.056), "23262a"])
		for k in 3: # rope handles
			parts.append([Vector3(x * (size.x / 2 + 0.02), size.y * 0.55 - 0.03 * float(k == 1), (k - 1) * 0.06), Vector3(0.024, 0.024, 0.07), "b59a62"])
	show_boxes(parts, root)
	if not open:
		var stencil := label(says_front, Color("e6dfc4"), Vector3.ZERO, true)
		remove_child(stencil)
		stencil.position = Vector3(0, size.y * 0.5, size.z / 2 + 0.003)
		stencil.pixel_size = 0.0034
		stencil.outline_size = 0
		root.add_child(stencil)
	return root

# A steel can with a lid, a latch and a handle.
func can(at: Vector3, turn: float) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = turn
	add_child(root)
	show_boxes([[Vector3(0, 0.09, 0), Vector3(0.13, 0.17, 0.28), "3e4a30"], [Vector3(0, 0.185, 0), Vector3(0.142, 0.03, 0.292), "4a5838"], [Vector3(0, 0.205, 0), Vector3(0.02, 0.014, 0.16), "2a2e28"], [Vector3(0, 0.16, 0.147), Vector3(0.05, 0.06, 0.014), "8a8f86"], [Vector3(0.067, 0.1, 0.0), Vector3(0.004, 0.05, 0.16), "d8b23a"], [Vector3(-0.067, 0.1, 0.0), Vector3(0.004, 0.05, 0.16), "d8b23a"]], root)

# One cartridge that stands on the end: brass, neck, and a copper bullet.
static func standing(all: Array, at: Transform3D, big := 1.0) -> void:
	all.append([at * Transform3D(Basis(), Vector3(0, 0, 0)), Vector3(0.018, 0.05, 0.018) * big, metal("c89a3c")])
	all.append([at * Transform3D(Basis(), Vector3(0, -0.024, 0) * big), Vector3(0.0205, 0.005, 0.0205) * big, metal("9a7226")])
	all.append([at * Transform3D(Basis(), Vector3(0, 0.033, 0) * big), Vector3(0.0125, 0.02, 0.0125) * big, metal("b5663a")])

# Cartridges side by side along a line, each lying across the line, held by black links.
static func belt(all: Array, line: PackedVector3Array) -> void:
	var left := 0.0
	for k in line.size() - 1:
		var from := line[k]
		var to := line[k + 1]
		var far := from.distance_to(to)
		var way := (to - from) / far
		var out := Vector3.RIGHT.slide(way).normalized() if absf(way.x) < 0.8 else Vector3.BACK.slide(way).normalized() # which way each cartridge points
		var turned := Basis(way.cross(out).normalized(), out, Vector3.ZERO)
		turned.z = turned.x.cross(turned.y)
		while left < far:
			var at := Transform3D(turned, from + way * left)
			standing(all, at, 1.45)
			all.append([at * Transform3D(Basis(), Vector3(0, -0.006, 0)), Vector3(0.034, 0.016, 0.033), metal("1f2224")])
			left += 0.034
		left -= far

# A gravedigger's shovel that leans against the last coffin, the blade in the dug-up earth, the gravedigger's lantern on the shovel, and a tag on the grip.
func build_shovel() -> void:
	var heap := []
	for k in 16:
		var a := k * 2.4
		var far := 0.1 + 0.035 * k
		heap.append([Vector3(cos(a) * far, 0.05 + 0.2 * (1 - far / 0.7), sin(a) * far * 0.8), Vector3(0.24, 0.16 + 0.03 * (k % 3), 0.22), ["2e2419", "3a2d1f", "251d14"][k % 3], a])
	show_boxes(heap, self)
	shown = Node3D.new()
	shown.position = Vector3(-0.1, 0.1, 0.05)
	shown.rotation = Vector3(-0.1, -0.3, -0.3) # onto the coffin beside the shovel
	add_child(shown)
	Arena.hard(shown, [[Vector3(0, 0.02, 0), Vector3(0.3, 0.42, 0.04)], [Vector3(0, 0.96, 0), Vector3(0.06, 1.7, 0.06)]])
	var parts := [[Vector3(0, 0.02, 0), Vector3(0.3, 0.34, 0.035), "8a9096"], [Vector3(0, -0.17, 0), Vector3(0.22, 0.08, 0.035), "a4aab0"], [Vector3(0, 0.2, 0), Vector3(0.32, 0.035, 0.07), "6b7176"], [Vector3(0, 0.27, 0), Vector3(0.07, 0.16, 0.06), "6b7176"]]
	for k in 7: # an old handle, worn pale where hands have been
		parts.append([Vector3(0, 0.42 + k * 0.17, 0), Vector3(0.052, 0.172, 0.052), ["6a4a2a", "5c3f23", "7a5732"][k % 3]])
	parts.append_array([[Vector3(0, 1.58, 0), Vector3(0.26, 0.055, 0.06), "7a5732"], [Vector3(-0.12, 1.68, 0), Vector3(0.035, 0.18, 0.045), "5c3f23"], [Vector3(0.12, 1.68, 0), Vector3(0.035, 0.18, 0.045), "5c3f23"], [Vector3(0, 1.77, 0), Vector3(0.28, 0.05, 0.05), "7a5732"]])
	show_boxes(parts, shown)
	var lantern := Node3D.new()
	lantern.position = Vector3(-0.42, 0.12, 0.3)
	lantern.rotation.y = -0.5
	add_child(lantern)
	show_boxes([[Vector3(0, 0.03, 0), Vector3(0.2, 0.05, 0.2), "2b2620"], [Vector3(0, 0.3, 0), Vector3(0.2, 0.04, 0.2), "2b2620"], [Vector3(0, 0.36, 0), Vector3(0.1, 0.08, 0.1), "3b342b"], [Vector3(0, 0.46, 0), Vector3(0.14, 0.02, 0.02), "3b342b"],
		[Vector3(-0.085, 0.165, -0.085), Vector3(0.02, 0.24, 0.02), "2b2620"], [Vector3(0.085, 0.165, -0.085), Vector3(0.02, 0.24, 0.02), "2b2620"], [Vector3(-0.085, 0.165, 0.085), Vector3(0.02, 0.24, 0.02), "2b2620"], [Vector3(0.085, 0.165, 0.085), Vector3(0.02, 0.24, 0.02), "2b2620"]], lantern)
	lantern.add_child(Arena.mesh_box(Vector3(0.09, 0.14, 0.09), Arena.glow(Color(COLORS.redeal), 4), Vector3(0, 0.13, 0)))
	label(TITLES.redeal, Color(COLORS.redeal), Vector3(-0.1, 2.12, 0.1), true).billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	light(Color("ffb850"), Vector3(-0.42, 0.6, 0.6))
	get_child(-1).omni_range = 3.5

# Out of a morgue: drawers of cold steel, bottles behind glass, a red cross that glows, and a dead man's blood on a stand.
func build_cabinet(color: Color) -> void:
	Arena.hard(self, [[Vector3(0, 0.44, 0), Vector3(1.8, 0.88, 0.5)], [Vector3(0, 0.91, 0.02), Vector3(1.88, 0.06, 0.54)], [Vector3(0, 1.5, -0.2), Vector3(1.8, 1.14, 0.06)], [Vector3(-0.88, 1.5, 0), Vector3(0.05, 1.14, 0.42)], [Vector3(0.88, 1.5, 0), Vector3(0.05, 1.14, 0.42)], [Vector3(0, 2.1, 0), Vector3(1.84, 0.08, 0.46)], [Vector3(0, 1.52, 0), Vector3(1.72, 0.03, 0.36)], [Vector3(0, 2.48, 0.02), Vector3(0.64, 0.64, 0.08)]])
	var parts := [[Vector3(0, 0.44, 0), Vector3(1.8, 0.88, 0.48), "b9c0bd"], [Vector3(0, 0.05, 0.01), Vector3(1.72, 0.1, 0.48), "3b4143"], [Vector3(0, 0.91, 0.02), Vector3(1.88, 0.06, 0.54), "dfe5e2"], # the drawers, and what lies on top
		[Vector3(0, 1.5, -0.2), Vector3(1.8, 1.14, 0.06), "8f9896"], [Vector3(-0.88, 1.5, 0), Vector3(0.05, 1.14, 0.42), "cfd6d3"], [Vector3(0.88, 1.5, 0), Vector3(0.05, 1.14, 0.42), "cfd6d3"], [Vector3(0, 2.1, 0), Vector3(1.84, 0.08, 0.46), "dfe5e2"], [Vector3(0, 1.52, 0), Vector3(1.72, 0.03, 0.36), "aab2af"]]
	for row in 3:
		for side in 2:
			var at := Vector3(side * 0.88 - 0.44, 0.22 + row * 0.26, 0.245)
			parts.append_array([[at, Vector3(0.82, 0.22, 0.02), ["a7afac", "c3cac7"][(row + side) % 2]], [at + Vector3(0, 0.02, 0.025), Vector3(0.24, 0.03, 0.03), "4a5254"]])
	parts.append([Vector3(-0.3, 0.2, 0.262), Vector3(0.07, 0.3, 0.006), "5e0c0a"]) # blood ran out of there
	for k in 13: # bottles
		var high: float = [0.2, 0.3, 0.16, 0.26][k % 4]
		var at := Vector3(-0.72 + (k % 7) * 0.24, (0.94 if k < 7 else 1.535) + high / 2, -0.04 + 0.05 * (k % 2))
		parts.append_array([[at, Vector3(0.1, high, 0.1), ["7a1410", "2d5a4a", "c9b27a", "35506e", "8a8f8c"][k % 5]], [at + Vector3(0, high / 2 + 0.025, 0), Vector3(0.05, 0.05, 0.05), "e8e0c8"]])
	for k in 3: # bandages
		parts.append([Vector3(0.52 + k * 0.12, 1.6, 0.08), Vector3(0.1, 0.11, 0.1), "efe9da"])
	parts.append_array([[Vector3(-0.5, 0.95, 0.12), Vector3(0.4, 0.015, 0.05), "c9d2d6"], [Vector3(-0.72, 0.955, 0.12), Vector3(0.12, 0.03, 0.05), "5c3f23"]]) # a bone saw
	parts.append_array([[Vector3(-1.1, 1.05, 0.1), Vector3(0.04, 2.1, 0.04), "aab2af"], [Vector3(-1.1, 0.03, 0.1), Vector3(0.42, 0.04, 0.06), "4a5254"], [Vector3(-1.1, 0.03, 0.1), Vector3(0.06, 0.04, 0.42), "4a5254"], [Vector3(-1.1, 2.1, 0.1), Vector3(0.34, 0.03, 0.03), "aab2af"],
		[Vector3(-1.23, 1.88, 0.1), Vector3(0.2, 0.3, 0.07), "7c0e0c"], [Vector3(-1.23, 1.76, 0.1), Vector3(0.16, 0.08, 0.075), "a01612"], [Vector3(-1.23, 1.45, 0.1), Vector3(0.018, 0.56, 0.018), "8a1210"]])
	show_boxes(parts, self)
	add_child(Arena.mesh_box(Vector3(0.64, 0.64, 0.08), Arena.matte(Color("c9c4b6")), Vector3(0, 2.48, 0.02)))
	for size: Vector3 in [Vector3(0.17, 0.5, 0.05), Vector3(0.5, 0.17, 0.051)]:
		add_child(Arena.mesh_box(size, Arena.glow(Color("e01208"), 1.5), Vector3(0, 2.48, 0.08)))
	light(color.lerp(Color("fff0e6"), 0.45), Vector3(0, 2.1, 1.2))

# A bench of thick planks with a vice, a board for the tools over the bench, a work lamp, and the standard attachments (extras.gd) in two rows on the
# board, each with a name and a price. The player buys the part the player looks at, for the gun in the player's hands.
func build_bench(color: Color) -> void:
	Arena.hard(self, [[Vector3(0, 0.9, 0.0625), Vector3(2.2, 0.07, 0.695)], [Vector3(0, 0.22, 0.06), Vector3(1.95, 0.05, 0.5)], [Vector3(0.01, 0.35, 0.04), Vector3(1.82, 0.24, 0.3)], [Vector3(-1, 0.43, 0.32), Vector3(0.12, 0.87, 0.12)], [Vector3(1, 0.43, 0.32), Vector3(0.12, 0.87, 0.12)], [Vector3(-1, 0.43, -0.18), Vector3(0.12, 0.87, 0.12)], [Vector3(1, 0.43, -0.18), Vector3(0.12, 0.87, 0.12)], [Vector3(0, 1.77, -0.19), Vector3(2.3, 1.72, 0.09)]])
	var parts := []
	for k in 4: # planks, worn and stained with oil
		parts.append([Vector3(0, 0.9, -0.2 + k * 0.175), Vector3(2.2, 0.07, 0.17), ["6a4a2a", "5c3f23", "72502e", "604426"][k]])
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.18, 0.32]:
			parts.append([Vector3(x, 0.43, z), Vector3(0.12, 0.87, 0.12), "4a321c"])
	parts.append([Vector3(0, 0.22, 0.06), Vector3(1.95, 0.05, 0.5), "3f2b18"])
	for k in 5: # crates and tins under the bench
		parts.append([Vector3(-0.75 + k * 0.38, 0.35, 0.02 + 0.06 * (k % 2)), Vector3(0.3, 0.2 + 0.05 * (k % 3), 0.32), ["3b4a3a", "5a2a1c", "44484c", "6e5a2e", "2f3a44"][k]])
	parts.append([Vector3(0, 1.77, -0.2), Vector3(2.3, 1.72, 0.08), "2e2a24"])
	parts.append([Vector3(0, 1.965 + UP, -0.14), Vector3(2.2, 0.018, 0.03), "8a6a2c"]) # over this line hangs what only the gun in the player's hands has
	for k in 8: # the board is planks, too
		parts.append([Vector3(0, 0.99 + k * 0.21, -0.155), Vector3(2.22, 0.195, 0.02), ["453726", "3d3021", "4b3c29"][k % 3]])
	parts.append_array([[Vector3(0.82, 1.0, 0.24), Vector3(0.2, 0.14, 0.1), "3c5a66"], [Vector3(0.82, 1.0, 0.38), Vector3(0.2, 0.14, 0.05), "3c5a66"], [Vector3(0.82, 0.98, 0.31), Vector3(0.05, 0.05, 0.3), "9aa4aa"], [Vector3(0.82, 0.98, 0.47), Vector3(0.24, 0.022, 0.022), "9aa4aa"]]) # the vice
	parts.append_array([[Vector3(-1.02, 0.955, 0.17), Vector3(0.04, 0.03, 0.34), "7a5732"], [Vector3(-1.02, 0.96, -0.02), Vector3(0.12, 0.05, 0.07), "7d8488"], [Vector3(0.53, 0.95, 0.02), Vector3(0.03, 0.02, 0.24), "9aa4aa"]]) # a hammer and a file. The middle is free, because the player's gun lies there (bench.gd)
	for k in 7:
		parts.append([Vector3(0.62 + 0.024 * (k % 3), 0.95, 0.0 + k * 0.021), Vector3(0.016, 0.03, 0.016), "c89a3c"])
	parts.append_array([[Vector3(0, 2.68, 0.16), Vector3(0.05, 0.05, 0.75), "2b2f33"], [Vector3(0, 2.62, 0.46), Vector3(1.1, 0.05, 0.16), "2b2f33"]]) # an arm with the lamp
	show_boxes(parts, self)
	rag = Node3D.new()
	rag.position = RAG_LIES
	add_child(rag)
	for n in 4: # the same rag, more and more bloody
		var look := Node3D.new()
		look.visible = n == 0
		rag.add_child(look)
		var folds := []
		for k in 12:
			var bloody: bool = (k * 7 + 3) % 12 < n * 3.4
			folds.append([Vector3((k % 4 - 1.5) * 0.036, 0.004 * ((k * 5) % 3), (k / 4 - 1) * 0.038), Vector3(0.04, 0.018 + 0.008 * ((k * 5) % 3), 0.042), ["6e0c0a", "8a120e"][k % 2] if bloody else ["cfc6ae", "bdb399", "ddd5c0"][k % 3]])
		show_boxes(folds, look)
	add_child(Arena.mesh_box(Vector3(1.0, 0.02, 0.1), Arena.glow(color, 3), Vector3(0, 2.59, 0.46)))
	light(color.lerp(Color("fff0d8"), 0.5), Vector3(0, 2.1, 0.8))

# Which part the player looks at, and what hangs there: an attachment on the gun or in the player's hand leaves only a painted shape, and what the
# player has paid for has a tick instead of a price.
func pick_part(delta: float) -> void:
	var look := looked_at(BOARDS + 0.05)
	var best := INF
	for r in racks:
		var off := (r.at - Vector2(0, 0.08) - look) as Vector2
		if off.length() < best:
			best = off.length()
			item = r.id
	var g: Dictionary = arena.player.weapon()
	var bench: Variant = arena.player.holds.on.get("bench")
	if bench and bench.shop != self:
		bench = null
	if bench and look.y < GUN_BELOW:
		item = Bench.RAG
	for r in racks:
		var chosen: bool = bench != null and not bench.job and r.id == item
		r.lamp.visible = chosen
		r.gun.visible = not Bench.worn(g, r.id) and not (bench and bench.has_in_hand(r.id))
		r.tick.visible = r.id in arena.player.bought
		r.price.visible = not r.tick.visible
		if r.rests and not chosen: # setting the same place again counts as moving, and every lamp nearby would draw all shadows anew (Arena.shadeless)
			continue
		var back: float = BOARDS + r.laid.size.z / 2
		r.gun.position.z = lerpf(r.gun.position.z, back + (0.05 + r.laid.size.x / 2 if chosen else 0.0), 1 - exp(-delta * 12)) # off the pegs, with room to turn
		r.gun.rotation.y = r.gun.rotation.y + delta * 1.6 if chosen else lerp_angle(r.gun.rotation.y, 0.0, 1 - exp(-delta * 12))
		r.rests = not chosen and absf(r.gun.position.z - back) < 0.001 and absf(angle_difference(r.gun.rotation.y, 0.0)) < 0.004
		if r.rests:
			r.gun.position.z = back
			r.gun.rotation.y = 0.0

# A thing for the pockets, as in a museum: a stepped plinth with a plaque, a rope behind the plinth, and the thing floating over the plinth in
# the light that comes out of the stone. The player can walk all around the plinth.
func build_plinth(color: Color) -> void:
	color = Color(Kit.ALL[item].color)
	arena.box(self, Vector3(0, 0.33, 0), Vector3(1.16, 0.66, 1.16), null)
	var parts := [[Vector3(0, 0.05, 0), Vector3(1.7, 0.1, 1.7), "3b413e"], [Vector3(0, 0.14, 0), Vector3(1.42, 0.1, 1.42), "4b5350"], [Vector3(0, 0.38, 0), Vector3(1.08, 0.42, 1.08), "2a2f2d"], [Vector3(0, 0.62, 0), Vector3(1.22, 0.08, 1.22), "565d58"], [Vector3(0, 0.215, 0), Vector3(1.14, 0.05, 1.14), "b8892f"], [Vector3(0, 0.565, 0), Vector3(1.14, 0.03, 1.14), "b8892f"]]
	for x: float in [-0.88, 0.88]: # brass posts
		for z: float in [-0.88, 0.5]:
			parts.append_array([[Vector3(x, 0.02, z), Vector3(0.24, 0.05, 0.24), "8a6420"], [Vector3(x, 0.46, z), Vector3(0.055, 0.88, 0.055), "b8892f"], [Vector3(x, 0.93, z), Vector3(0.12, 0.1, 0.12), "d8a848"]])
	show_boxes(parts, self)
	var rope := Dressing.new({}, 0)
	var ends := [Vector3(-0.88, 0.84, 0.5), Vector3(-0.88, 0.84, -0.88), Vector3(0.88, 0.84, -0.88), Vector3(0.88, 0.84, 0.5)]
	for i in 3:
		var hang := func(t: float) -> Vector3: return ends[i].lerp(ends[i + 1], t) + Vector3.DOWN * 0.24 * sin(PI * t) ** 0.8
		for k in 8:
			var from: Vector3 = hang.call(k / 8.0)
			var to: Vector3 = hang.call((k + 1) / 8.0)
			rope.boxes.append([Transform3D(Basis.looking_at(to - from), (from + to) / 2), Vector3(0.06, 0.06, from.distance_to(to) + 0.02), rope.paint("7a1420")])
	Arena.batch(self, rope.boxes)
	for side: float in [-1, 1]: # light runs around the edge of the top
		add_child(Arena.mesh_box(Vector3(1.0, 0.02, 0.03), Arena.glow(color), Vector3(0, 0.665, side * 0.49)))
		add_child(Arena.mesh_box(Vector3(0.03, 0.02, 1.0), Arena.glow(color), Vector3(side * 0.49, 0.665, 0)))
	var plaque := Node3D.new() # leans back, so the player reads the plaque looking down
	plaque.position = Vector3(0, 0.6, 0.66)
	plaque.rotation.x = -0.85
	add_child(plaque)
	show_boxes([[Vector3(0, 0, -0.02), Vector3(1.24, 0.36, 0.04), "b8892f"], [Vector3(0, 0, 0), Vector3(1.18, 0.3, 0.03), "15181a"]], plaque)
	for text: Label3D in [label(Kit.ALL[item].name, color, Vector3(0, 0.05, 0.03)), label("$%d" % price() if price() else "NEW, AND FREE", Color("ffc860"), Vector3(0, -0.08, 0.03))]:
		text.reparent(plaque, false)
		priced = text # the last one
		text.pixel_size = minf(0.0034, 1.1 / (text.text.length() * 27.0)) if text.position.y > 0 else 0.0026
	light(color.lerp(Color("fff2dc"), 0.6), Vector3(0, 2.05, 0.75))
	get_child(-1).light_energy = 2.2
	shown = Node3D.new() # turns, and the thing hangs tilted in `shown` by the thing's middle
	shown.position = Vector3(0, FLOATS, 0)
	add_child(shown)
	var thing := Kit.model(item)
	if thing.has_node("cone"): # the searchlight of the Apache is off here, but 60 metres long: measured with the light, the Apache was tiny and hung beside the stand
		thing.get_node("cone").free()
	var size := Guns.extent(thing)
	var tilt := Node3D.new()
	tilt.rotation.x = 0.22
	tilt.scale = Vector3.ONE * 1.5 / maxf(maxf(size.size.x, size.size.z), size.size.y * 1.1)
	shown.add_child(tilt)
	thing.position = -size.get_center()
	thing.name = "thing"
	tilt.add_child(thing)
	Arena.shadeless(shown)

func build_press(color: Color) -> void:
	var solid := [[Vector3(0, 0.25, 0), Vector3(1.96, 0.5, 0.78)], [Vector3(0, 2.16, 0), Vector3(1.96, 0.42, 0.78)], [Vector3(0, 1.22, -0.29), Vector3(1.4, 1.5, 0.12)], [Vector3(0, 2.46, -0.04), Vector3(1.0, 0.22, 0.5)], [Vector3(0, 2.63, -0.04), Vector3(0.72, 0.14, 0.46)],
		[Vector3(0, 0.56, 0.04), Vector3(1.1, 0.13, 0.6)], [Vector3(0, 0.76, 0.04), Vector3(0.6, 0.3, 0.34)], [Vector3(0, 0.94, 0.04), Vector3(0.84, 0.1, 0.42)]] # open in front: blood once hung there as on a pane of glass
	var parts := [[Vector3(0, 0.25, 0), Vector3(1.96, 0.5, 0.78), "474d4a"], [Vector3(0, 2.16, 0), Vector3(1.96, 0.42, 0.78), "474d4a"], [Vector3(0, 1.22, -0.29), Vector3(1.4, 1.5, 0.12), "1c1a22"],
		[Vector3(0, 2.46, -0.04), Vector3(1.0, 0.22, 0.5), "565d58"], [Vector3(0, 2.63, -0.04), Vector3(0.72, 0.14, 0.46), "565d58"], [Vector3(0, 0.56, 0.04), Vector3(1.1, 0.13, 0.6), "2c3036"], [Vector3(0, 0.76, 0.04), Vector3(0.6, 0.3, 0.34), "3a4046"], [Vector3(0, 0.94, 0.04), Vector3(0.84, 0.1, 0.42), "4d5358"]]
	for side: float in [-1, 1]:
		parts.append([Vector3(side * 0.84, 1.22, 0), Vector3(0.28, 1.46, 0.7), "3f4542"])
		solid.append(parts[-1])
		for y: float in [0.62, 1.82]:
			parts.append([Vector3(side * 0.84, y, 0), Vector3(0.32, 0.08, 0.74), "b8892f"])
		add_child(Arena.mesh_box(Vector3(0.045, 0.95, 0.02), Arena.glow(color), Vector3(side * 0.84, 1.22, 0.355)))
		for k in 3:
			add_child(Arena.mesh_box(Vector3(0.15, 0.035, 0.02), Arena.glow(color), Vector3(side * 0.84, 0.95 + k * 0.27, 0.354)))
	show_boxes(parts, self)
	Arena.hard(self, solid.map(func(b: Array) -> Array: return b.slice(0, 2)))
	label(TITLES.pap, color, Vector3(0, 2.16, 0.41))
	press = Press.new()
	press.arena = arena
	add_child(press)

# Four windows with shelves full of cans, a price under each window, and a sign that never quite stays on.
func build_machine(color: Color) -> void:
	var solid := [[Vector3(0, 0.12, 0), Vector3(2.3, 0.24, 0.76)], [Vector3(0, 0.55, 0), Vector3(2.36, 0.62, 0.84)], [Vector3(0, 0.86, 0.1), Vector3(2.2, 0.05, 0.62)], [Vector3(0, 1.4, -0.24), Vector3(2.2, 1.1, 0.34)], [Vector3(0, 2.22, 0), Vector3(2.36, 0.56, 0.84)], [Vector3(0, 2.56, -0.03), Vector3(2.0, 0.13, 0.74)], [Vector3(0, 2.67, -0.05), Vector3(1.5, 0.11, 0.66)]]
	var parts := [[Vector3(0, 0.12, 0), Vector3(2.3, 0.24, 0.76), "1c1a1a"], [Vector3(0, 0.55, 0), Vector3(2.36, 0.62, 0.84), "1f5248"], [Vector3(0, 2.22, 0), Vector3(2.36, 0.56, 0.84), "1f5248"], [Vector3(0, 1.4, -0.24), Vector3(2.2, 1.1, 0.34), "241c1c"],
		[Vector3(0, 2.56, -0.03), Vector3(2.0, 0.13, 0.74), "1a463d"], [Vector3(0, 2.67, -0.05), Vector3(1.5, 0.11, 0.66), "163b34"], # rounded like a gravestone
		[Vector3(0, 0.5, 0.41), Vector3(0.9, 0.26, 0.06), "0c0a0a"], [Vector3(0, 0.66, 0.44), Vector3(0.98, 0.05, 0.1), "8a8e92"], [Vector3(0, 0.35, 0.44), Vector3(0.98, 0.05, 0.12), "8a8e92"],
		[Vector3(0.6, 0.6, 0.425), Vector3(0.34, 0.12, 0.02), "a8482c"], [Vector3(-0.86, 0.42, 0.425), Vector3(0.22, 0.3, 0.02), "5a3020"], [Vector3(-0.7, 0.32, 0.425), Vector3(0.16, 0.14, 0.02), "4a2a1c"], [Vector3(0.98, 0.36, 0.425), Vector3(0.2, 0.2, 0.02), "5a3020"], # rust
		[Vector3(0, 0.86, 0.1), Vector3(2.2, 0.05, 0.612), "8a8e92"]] # the shelf ends behind the front of the posts
	for k in 5: # what holds the glass
		parts.append([Vector3((k - 2) * (Soda.WIDE + 0.03), 1.4, 0.36), Vector3(0.07, 1.1, 0.1) if k % 4 else Vector3(0.18, 1.1, 0.12), "1f5248"])
		solid.append(parts[-1].slice(0, 2))
	Arena.hard(self, solid)
	show_boxes(parts, self)
	var sold := Soda.sold()
	for k in sold.size():
		var perk: Dictionary = PERKS[sold[k]]
		var x := (k - 1.5) * (Soda.WIDE + 0.03)
		var lamp := Arena.mesh_box(Vector3(Soda.WIDE - 0.04, 1.04, 0.02), Arena.glow(Color(perk.color).darkened(0.55), 0.6), Vector3(x, 1.4, -0.06))
		lamps.append(lamp)
		add_child(lamp)
		var one := Soda.can(sold[k])
		one.position = Vector3(x, 0, 0) + Soda.place(Soda.TAKES, Soda.IN_ROW / 2)
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # set in place anew in every step (Arena.shadeless says why)
		cans.append(one)
		add_child(one)
		var others := Soda.stock(sold[k])
		others.position.x = x
		add_child(others)
		for y: float in Soda.ROWS.slice(1):
			add_child(Arena.mesh_box(Vector3(Soda.WIDE - 0.04, 0.012, 0.26), Arena.matte(Color("8a8e92")), Vector3(x, y - 0.006, 0.13)))
		var name_tag := label(perk.name, Color(perk.color), Vector3(x, 2.02, 0.43), true)
		name_tag.pixel_size = 0.0018
		var tag := label("", Color("fff4dc"), Vector3(x, 0.78, 0.43), true)
		tag.pixel_size = 0.0026
		tags.append(tag)
	for y: float in [2.12, 2.48]:
		add_child(Arena.mesh_box(Vector3(2.1, 0.025, 0.02), Arena.glow(color), Vector3(0, y, 0.425)))
	light(color, Vector3(0, 1.6, 1.3))

# A gravestone with a carved floor, as the player would see the floor from above: up on the stone is the way the player is looking.
func build_way() -> void:
	var number: int = arena.wave + 1
	if item:
		offers = Floors.other_way(arena.tower_seed, number)
	var twist: Dictionary = Floors.TWISTS[offers.twist] if offers else {}
	var plan := Floors.preview(arena.tower_seed, number, offers)
	Arena.hard(self, [[Vector3(0, 0.95, 0), Vector3(1.5, 1.9, 0.28)], [Vector3(0, 1.96, 0), Vector3(1.26, 0.14, 0.26)], [Vector3(0, 2.08, 0), Vector3(0.9, 0.12, 0.26)], [Vector3(0, 0.08, 0.02), Vector3(1.7, 0.16, 0.44)]])
	var parts := [[Vector3(0, 0.95, 0), Vector3(1.5, 1.9, 0.26), "6b726c"], [Vector3(0, 1.96, 0), Vector3(1.26, 0.14, 0.26), "6b726c"], [Vector3(0, 2.08, 0), Vector3(0.9, 0.12, 0.26), "6b726c"], [Vector3(0, 0.08, 0.02), Vector3(1.7, 0.16, 0.44), "565d58"],
		[Vector3(0, 1.0, 0.13), Vector3(1.34, 1.3, 0.02), "14171a"]]
	var ends := Rect2i(plan.keys()[0], Vector2i.ONE)
	for at: Vector2i in plan:
		if plan[at] != " ":
			ends = ends.expand(at)
	ends.size += Vector2i.ONE
	var cell := minf(1.24 / ends.size.x, 1.2 / ends.size.y)
	var turned := -1.0 if arena.stairs_of(arena.wave).up > 0 else 1.0
	var steps: Rect2i = arena.stairs_of(number).cells
	for layer: Array in [[".cPSHDT", 0.03, "6c7871", 0.0], ["T", 0.06, "d8a23c", 0.003], ["#", 0.07, "dfe4da", 0.004], ["c", 0.05, "c08038", 0.002]]:
		for r: Rect2i in Arena.pieces(plan, layer[0], 99):
			var mid := (Vector2(r.position) + Vector2(r.size) / 2 - Vector2(ends.position) - Vector2(ends.size) / 2) * cell * turned
			parts.append([Vector3(mid.x, 1.0 - mid.y, 0.13 + layer[1] / 2), Vector3(r.size.x * cell + layer[3], r.size.y * cell + layer[3], layer[1]), layer[2]])
	show_boxes(parts, self)
	var up := (Vector2(steps.position) + Vector2(steps.size) / 2 - Vector2(ends.position) - Vector2(ends.size) / 2) * cell * turned # the floor's stairs
	add_child(Arena.mesh_box(Vector3(steps.size.x * cell, steps.size.y * cell, 0.05), Arena.glow(Color("ffb040"), 1.5), Vector3(up.x, 1.0 - up.y, 0.16)))
	var color := Color(twist.get("color", "e8e0c8"))
	for side: float in [-1, 1]: # which one is over you now
		var edge := Arena.mesh_box(Vector3(0.05, 1.912, 0.3), Arena.glow(color), Vector3(side * 0.77, 0.956, 0))
		lamps.append(edge)
		add_child(edge)
	label(Floors.NAMES[Floors.plan_of(arena.tower_seed, number) if not offers else offers.plan], Color("e8e0c8"), Vector3(0, 1.78, 0.15), true).pixel_size = 0.0036
	if twist:
		label(twist.name, vivid(color), Vector3(0, 2.84, 0)).visibility_range_end = PAST
		label("%s, but %s" % [twist.bad, twist.good], Color("e8e0c8"), Vector3(0, 2.46, 0), true).visibility_range_end = PAST
	else:
		label("AN ORDINARY NIGHT", color, Vector3(0, 2.4, 0), true).visibility_range_end = PAST
	light(color.lerp(Color("fff0d8"), 0.8), Vector3(0, 1.4, 1.2))

# Which can you're looking at.
func choose() -> void:
	item = Soda.sold()[clampi(floori(looked_at().x / (Soda.WIDE + 0.03) + 2), 0, 3)]

# Where on the shop the player is looking: how far to the side of the shop's middle, and how high. deep: how far in front of the shop's middle the things hang.
func looked_at(deep := 0.42) -> Vector2:
	var eyes: Camera3D = arena.player.camera
	var from := to_local(eyes.global_position)
	var way := global_basis.inverse() * -eyes.global_basis.z
	return Vector2(from.x, from.y) + (Vector2(way.x, way.y) / way.z * (deep - from.z) if way.z < -0.2 else Vector2.ZERO)

# --- The gunsmith ---

# The attachments for each gun the player carries: the two special attachments on top, and the standard parts below in two rows, four at most in a row. Each gun has a separate wall,
# and the player sees a wall only once the wall is full: names and prices came one after the other, and again after every change of the gun (the user).
func restock() -> void:
	var now: Dictionary = arena.player.weapon()
	var carried: Array = [now] + arena.player.guns
	for key: Array in walls.keys():
		if not carried.any(func(g: Dictionary) -> bool: return g.id == key[0] and g.level == key[1]):
			walls[key].root.queue_free()
			walls.erase(key)
	for g: Dictionary in carried:
		if [g.id, g.level] not in walls:
			walls[[g.id, g.level]] = planned(g)
	racks = walls[[now.id, now.level]].racks
	to_rack = walls[[now.id, now.level]].to_come
	if Engine.get_physics_frames() % 3 == 0:
		for g: Dictionary in carried: # the gun in the player's hands first
			var wall: Dictionary = walls[[g.id, g.level]]
			if wall.to_come:
				var r: Dictionary = wall.to_come.pop_front()
				if Bench.special(r.id) and not Guns.ready_alone(r.id, g.level): # the other thread still cuts the blocks
					wall.to_come.append(r)
				else:
					hang(r, g.level)
				break
	for key: Array in walls:
		walls[key].root.visible = key == [now.id, now.level] and walls[key].to_come.is_empty()

func planned(g: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.hide()
	add_child(root)
	var racks_: Array[Dictionary] = []
	var to_come: Array[Dictionary] = []
	var all := Bench.all_for(g)
	var special := all.filter(Bench.special)
	var parts := all.filter(func(part: String) -> bool: return not Bench.special(part))
	for k in special.size():
		to_come.append({id = special[k], wide = 0.8, high = 0.32, at = Vector2((k + 0.5 - special.size() / 2.0) * RACK / special.size(), 2.345 + UP)})
		Guns.ready_alone(special[k], g.level)
	for k in parts.size():
		var row := int(k >= 4)
		var many := mini(parts.size() - row * 4, 4)
		to_come.append({id = parts[k], wide = 0.42, high = 0.22, at = Vector2((k % 4 - (many - 1) / 2.0) * 0.52, 1.81 + UP - row * 0.44)})
	return {root = root, racks = racks_, to_come = to_come}

# Whatever is still missing for the gun in the player's hands, at once.
func fills() -> void:
	restock()
	while to_rack:
		hang(to_rack.pop_front(), arena.player.weapon().level)
	restock()

func hang(r: Dictionary, level: int) -> void:
	var one := Bench.about(r.id)
	var wall: Dictionary = walls[[Bench.gun_of(r.id), level]]
	r.laid = Rack.lay(r.id, r.wide, r.high)
	r.part = Rack.put(Rack.loose(r.id, level), r.laid)
	r.gun = Node3D.new()
	r.gun.add_child(r.part)
	r.gun.position = Vector3(r.at.x, r.at.y, BOARDS + r.laid.size.z / 2)
	r.rests = true
	r.shape = Rack.shape(r.id, r.laid)
	r.shape.position = Vector3(r.at.x, r.at.y, BOARDS + 0.0023)
	var pegs := Node3D.new()
	pegs.position = r.gun.position
	show_boxes(Rack.pegs(r.id, r.laid), pegs)
	var name_tag := label(one.name, Color("ffd36b" if Bench.special(r.id) else "e8e0c8"), Vector3(r.at.x, r.at.y - (0.175 if Bench.special(r.id) else 0.145), -0.12), true)
	name_tag.pixel_size = 0.0019 if Bench.special(r.id) else 0.0017
	name_tag.width = 330
	name_tag.line_spacing = -8
	name_tag.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	r.price = label("$%d" % one.price, Color("ffc860"), Vector3(r.at.x, r.at.y - (0.3 if Bench.special(r.id) else 0.28), -0.12), true)
	r.price.pixel_size = 0.0021
	r.tick = Node3D.new()
	r.tick.position = Vector3(r.at.x, r.at.y - (0.305 if Bench.special(r.id) else 0.285), -0.135)
	Arena.batch(r.tick, TICK.map(func(at: Vector2) -> Array: return [Transform3D(Basis(), Vector3(at.x, at.y, 0) * 0.013), Vector3.ONE * 0.0135, Arena.glow(Color("3fc86a"), 0.9)]))
	r.lamp = Arena.mesh_box(Vector3(r.wide, 0.012, 0.012), Arena.glow(Color(COLORS.bench), 1.1), Vector3(r.at.x, r.at.y - (0.352 if Bench.special(r.id) else 0.33), -0.137))
	for node: Node3D in [r.gun, r.shape, pegs, r.tick, r.lamp]:
		wall.root.add_child(node)
	for text: Label3D in [name_tag, r.price]:
		text.reparent(wall.root, false)
	wall.racks.append(r)

# The rag on the bench. bloody: how much of the blood the rag has taken, 0 to 1.
func stain(bloody: float) -> void:
	for n in 4:
		rag.get_child(n).visible = n == clampi(ceili(bloody * 3), 0, 3)

# The player left without the gun. The gun is the player's, so the gun comes along.
func _exit_tree() -> void:
	if press and press.at >= 0 and press.whose < 0 and is_instance_valid(arena.player) and arena.player.is_inside_tree():
		arena.player.loadout.take_back()

func label(text: String, color: Color, at: Vector3, small := false) -> Label3D:
	var s := Label3D.new()
	s.text = text
	s.font_size = 40
	s.outline_size = 12
	s.double_sided = false # or the player reads the names mirrored from behind
	s.modulate = color
	s.position = at
	if small: # the same letters, only smaller, because each new size has to be made first
		s.pixel_size = 0.0042
		s.autowrap_mode = TextServer.AUTOWRAP_WORD
		s.width = 540
	s.add_to_group("writing") # an arrow and an announcement never lie on that (signs.gd)
	add_child(s)
	return s

# The film look (film.gd) takes most of the colour out of what's blue or green and bright, so such a colour goes in with more.
static func vivid(color: Color) -> Color:
	return Color.from_hsv(color.h, minf(color.s * 1.6, 1), color.v) if color.h > 0.2 and color.h < 0.95 and color.s > 0.2 else color

func light(color: Color, at: Vector3) -> void:
	var lamp := Arena.lamp_of(color, 4.5, 1.0, at) # throws no shadow (shade in arena.gd). With shadows the lamps of the coffins round the foot of the stairs cost more than a fire of 22 cells (#58)
	add_child(lamp)

# parts: [where, size, colour, turn around z]
func show_boxes(parts: Array, on: Node3D) -> void:
	var paint := Dressing.new({}, 0)
	for p: Array in parts:
		paint.add(p[1], p[0], paint.coated(p[2]), Vector3(0, 0, p[3] if p.size() > 3 else 0.0))
	Arena.batch(on, paint.boxes)

# Standing up, open, lit from inside, with a sign of the upgrade's build floating in the coffin.
func build_coffin() -> void:
	var color := Color(PERKS[item].color)
	lid = Node3D.new()
	lid.position = Vector3(-0.49, 0, 0.24)
	add_child(lid)
	var shell := []
	var cover := []
	# From behind, where the player comes from, the player sees what's in the coffin by the light through the boards, and the sign cut into the boards.
	var through := []
	var shines := Arena.glow(vivid(color), 0.8)
	for build: String in [PERKS[item].build] + ([PERKS[item].also] if PERKS[item].has("also") else []):
		var low := -0.27 if build != PERKS[item].build else 0.2 if PERKS[item].has("also") else 0.0
		for p: Array in Perks.SIGNS[build]:
			var eye: bool = p[0].z > 0.02 and p[2] == "0a0705"
			if eye or p[0].z <= 0.02:
				through.append([Transform3D(Basis(Vector3.BACK, -p[3]), Vector3(-p[0].x, 1.28 + low + p[0].y, -0.247)), Vector3(p[1].x, p[1].y, 0.02 if eye else 0.014), Arena.matte(Color("0a0705")) if eye else shines])
	var y := 0.0
	var was := 0.0
	for row: Array in COFFIN:
		var high: float = row[0]
		var wide: float = row[1]
		shell.append([Vector3(0, y + high / 2, -0.21), Vector3(wide, high, 0.07), "6e502e"])
		for side: float in [-1, 1]:
			shell.append([Vector3(side * (wide / 2 - 0.035), y + high / 2, 0.01), Vector3(0.07, high, 0.44), "7a5c36"])
		cover.append([Vector3(0.49, y + high / 2, 0), Vector3(wide + 0.04, high, 0.07), "7a5c36"])
		var panel := Arena.mesh_box(Vector3(wide - 0.14, high - 0.02, 0.02), Arena.glow(color.darkened([0.62, 0.7][int(y * 10) % 2]), 0.55), Vector3(0, y + high / 2, -0.165))
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # flat against the back wall, where nobody sees the shadow, and half of all the pieces that the lamps on a cleared floor had to draw
		add_child(panel)
		if y > 0:
			through.append([Transform3D(Basis(), Vector3(0, y, -0.247)), Vector3(minf(wide, was) - 0.12, 0.026, 0.012), shines])
		was = wide
		y += high
	Arena.hard(self, shell.map(func(b: Array) -> Array: return b.slice(0, 2)))
	if waits: # shut for good
		shut = Arena.hard(lid, cover.map(func(b: Array) -> Array: return b.slice(0, 2)))
	shell.append([Vector3(0, 0.03, 0.01), Vector3(0.56, 0.06, 0.44), "6e502e"])
	shell.append([Vector3(0, y - 0.03, 0.01), Vector3(0.62, 0.06, 0.44), "6e502e"])
	cover.append([Vector3(0.49, 1.25, 0.045), Vector3(0.09, 0.8, 0.03), "c09a4a"])
	cover.append([Vector3(0.49, 1.42, 0.045), Vector3(0.42, 0.09, 0.03), "c09a4a"])
	show_boxes(shell, self)
	show_boxes(cover, lid)
	seeps = Node3D.new()
	Arena.batch(seeps, through)
	Arena.shadeless(seeps)
	add_child(seeps)
	shown = Node3D.new()
	shown.position = Vector3(0, 1.28, 0.1)
	shown.scale = Vector3.ONE * 1.35
	add_child(shown)
	show_boxes(Perks.SIGNS[PERKS[item].build], shown)
	if PERKS[item].has("also"): # one above the other
		var second := Node3D.new()
		shown.add_child(second)
		show_boxes(Perks.SIGNS[PERKS[item].also], second)
		second.position.y = -0.27
		second.scale = Vector3.ONE * 0.75
		shown.get_child(0).position.y = 0.2
		shown.get_child(0).scale = Vector3.ONE * 0.75
	Arena.shadeless(shown)
	light(color, Vector3(0, 1.4, 0.9))
	var name_of := label(PERKS[item].name, vivid(color), Vector3(0, 2.36, 0.12)) # no wider than the coffin is, or the name would lie on the next coffin's name
	name_of.pixel_size = minf(0.0062, (1.24 if not Nails.has("fourth") else 1.08) / (name_of.text.length() * 23.0))
	says = label(PERKS[item].what, Color("e8e0c8"), Vector3(0, 2.72, 0.3), true) # only the one you look at
	says.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	for text: Label3D in [name_of, says]:
		text.outline_size = 24
	says.hide()
	for k in 5: # candles at the coffin's foot, burnt down to different heights
		var high: float = [0.2, 0.11, 0.16, 0.08, 0.24][(k + hash(item)) % 5]
		var at := Vector3([-0.46, -0.3, 0.02, 0.27, 0.48][k], 0, 0.5 + 0.13 * (k * 3 % 4) / 3.0)
		show_boxes([[at + Vector3(0, high / 2, 0), Vector3(0.065, high, 0.065), "d9ccb0"], [at + Vector3(0, 0.012, 0), Vector3(0.13, 0.024, 0.12), "c4b698"]], self)
		add_child(Arena.mesh_box(Vector3(0.028, 0.06, 0.028), Arena.glow(Color("ffb050"), 5), at + Vector3(0, high + 0.035, 0)))

# Comes up out of the floor, throwing earth about.
func rise(delay: float) -> void:
	var to := position.y
	position.y = to - DEPTH
	var up := create_tween()
	up.tween_interval(delay)
	up.tween_callback(func() -> void: arena.only_here(arena.dig.bind(global_position + Vector3.UP * (DEPTH + 0.1), 0.8))) # every player's machine digs separately
	up.tween_property(self, "position:y", to, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if lid:
		up.tween_callback(func() -> void: arena.play("coffin_open", global_position, randf_range(0.83, 1.12)))
		up.tween_property(lid, "position:y", -2.3, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN) # into the floor: an open lid hid the next coffin

# Everybody's dead, and Black Forge goes. If the player's gun is in there, the player gets the gun back, finished.
func close_down() -> void:
	if press.at >= 0 and press.whose < 0:
		hand_back()
	press.give_back()
	sink(0.6)

func hand_back() -> void:
	var p = arena.player
	p.loadout.take_back()
	arena.play("return_gun")
	arena.burst(global_position + Vector3.UP * 1.5, Color(p.weapon().stats.glow), 40)
	arena.hud.announce(p.weapon().stats.name)

func sink(delay := 0.0) -> void:
	remove_from_group("shops")
	var down := create_tween()
	if lid:
		down.tween_property(lid, "position:y", 0.0, 0.25).set_delay(delay)
		down.tween_callback(func() -> void: arena.play("coffin_shut", global_position, randf_range(0.86, 1.09)))
	down.tween_callback(func() -> void:
		for body: StaticBody3D in find_children("*", "StaticBody3D", true, false): # the blood on the stand drops in the same moment, and doesn't keep the stand's shape in the air
			body.collision_layer = 0
		arena.stains.sheds(global_transform * AABB(Vector3(-1.2, 0, -0.45), Vector3(2.4, 2.9, 0.95)), Vector3.ZERO)
		arena.clots.soon()
		arena.only_here(arena.dig.bind(global_position + Vector3.UP * 0.1, 0.5)))
	down.tween_property(self, "position:y", position.y - DEPTH, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	down.tween_callback(queue_free)

func show_gun(id: String) -> void:
	shown = gunrack.holds(id)

func _physics_process(delta: float) -> void:
	if kind == "kit":
		shown.rotation.y += delta * (0.9 if arena.shop != self else 1.6)
		shown.position.y = FLOATS + sin(Time.get_ticks_msec() / 620.0) * 0.06
		if item == "drone":
			Kit.Quad.turn_rotors(shown.get_child(0).get_child(0), delta * 7)
	if kind == "way":
		for edge in lamps:
			edge.visible = offers.get("twist", "") == Floors.twist_of(arena.wave + 1)
	if kind == "soda":
		choose()
		var sold := Soda.sold()
		for k in cans.size():
			var mine: bool = arena.shop == self and item == sold[k]
			cans[k].rotation.y = cans[k].rotation.y + delta * 2.4 if mine else lerp_angle(cans[k].rotation.y, 0.25 * (1.5 - k), 0.1)
			cans[k].position.z = lerpf(cans[k].position.z, Soda.place(0, 0).z + 0.07 * float(mine), 0.2) # the can comes forward, and turns
			cans[k].visible = sold[k] not in arena.player.perks and sold[k] not in taken
			lamps[k].visible = cans[k].visible and (mine or randf() > 0.015)
			var costs := "TAKEN" if not cans[k].visible else "$%d" % can_price(sold[k]) if can_price(sold[k]) else "FREE"
			if tags[k].text != costs:
				tags[k].text = costs
	if kind == "bench":
		restock()
		pick_part(delta)
	if kind == "coffin" and not waits:
		shown.rotation.y = sin(Time.get_ticks_msec() / 900.0 + position.x) * 0.5 # the sign turns to the player and away, and never shows the player only an edge
		shown.position.y = 1.28 + sin(Time.get_ticks_msec() / 500.0) * 0.04
		says.visible = is_looked_at()
	if paid and (arena.is_cleared() or hole.wrecked) and not arena.player.reach.how: # the player never got anything out of the box
		paid = false
		if not dark or dark.snaps == 0: # and never woke the box either, so the box had nothing from the player
			arena.cash += BOX_PRICE

# Whether this coffin is the coffin nearest to the middle of the player's view, and near enough to read.
func is_looked_at() -> bool:
	var eye: Transform3D = arena.player.camera.global_transform
	var off := func(c: Node3D) -> float: return (c.global_position + Vector3.UP * 1.5 - eye.origin).angle_to(-eye.basis.z)
	return eye.origin.distance_to(global_position) < READS and off.call(self) < 0.7 and arena.yard.coffins.all(func(c: Variant) -> bool: return not is_instance_valid(c) or c == self or off.call(c) >= off.call(self))

# The player's hand is in the hole. From now on the box is the player's, and everybody knows. False if the player can't pay.
func opens() -> bool:
	if arena.cash < BOX_PRICE:
		arena.play("lot", global_position, 1.4)
		return false
	arena.cash -= BOX_PRICE
	paid = true
	arena.wake(2 + mini(arena.wave / 4, 4))
	hole.says("opens")
	return true

func price() -> int:
	match kind:
		"coffin": return 0
		"box": return 0 if paid else BOX_PRICE
		"pap": return 0 if press.at >= 0 else PAP_PRICES[mini(arena.player.weapon().level, 1)] / (2 if arena.twist() == "brutes" else 1)
		"ammo": return 200 + 50 * arena.wave if arena.twist() != "gas" else 0
		"heal": return 300 + 50 * arena.wave if arena.twist() != "gas" else 0
		"soda": return can_price(item)
		"way", "bet": return 0
		"bench": return 0 # each part has a price (bench.gd)
		"redeal": return 250 << mini(arena.yard.deals - 1 - int(Nails.has("shovel")), 6) if arena.yard.deals > int(Nails.has("shovel")) else 0 # twice as much each time
	return Nails.gun_price(arena, item) if kind == "gun" else Kit.ALL[item].price if gifted or arena.twist() != "blackout" and Kit.UNLOCKS.get(arena.wave) != item else 0

func can_price(id: String) -> int:
	return Nails.soda(PERKS[id].price / (2 if arena.twist() == "infested" else 1))

# Why the shop can't be used right now, or "" if the shop can.
func blocked() -> String:
	var p = arena.player
	match kind:
		"box":
			if hole.wrecked:
				return "Nobody's in there any more"
			if arena.is_cleared():
				return "The box only opens while enemies are after you"
			if arena.coop and arena.coop.arm_in(global_position):
				return "%s has an arm in there" % arena.coop.arm_in(global_position)
		"pap":
			if press.whose >= 0:
				return "%s's gun is in there" % arena.coop.name_of(press.whose)
			if press.offering:
				return ""
			if press.at >= 0:
				return "The machine is working on the gun"
			if p.weapon().level >= Guns.MAX_LEVEL:
				return "%s can't be upgraded any more" % p.weapon().stats.name
		"ammo":
			if p.guns.all(p.loadout.is_full):
				return "Your guns are full"
		"heal":
			if p.health >= p.max_health and p.rot.how == "":
				return "You're not hurt"
		"bet": return arena.bets.refuses()
		"redeal":
			if arena.yard.picks == 0:
				return "You took what was yours"
		"way":
			if offers.get("twist", "") == Floors.twist_of(arena.wave + 1):
				return "This floor is waiting over you"
			if arena.goes_up(0.5) or not arena.next:
				return "Not from up here"
			if arena.coop and arena.coop.anyone_up():
				return "A friend is up there already"
		"soda":
			if item in p.perks:
				return "You've had a %s" % PERKS[item].name
			if item in taken:
				return "That can is gone"
		"bench":
			var held: Dictionary = p.weapon()
			if held.has("away"):
				return "Your gun is in the machine"
			if not Bench.all_for(held):
				return "No part here goes on your %s" % held.stats.name
		"kit":
			if item in taken:
				return "You took the only one"
			if p.kit.full(item):
				return "You have the hook" if item == "hook" else "You can't carry more. Use one with 3 or 4"
		"gun":
			if p.loadout.owned(item):
				return "You have the %s" % p.loadout.owned(item).stats.name
	return ""

func prompt() -> String:
	var why := blocked()
	if why:
		return why
	var what := ""
	match kind:
		"coffin": what = "%s: %s" % [PERKS[item].name, PERKS[item].what]
		"box": what = "Hold F to reach in"
		"pap": what = "Take %s" % Guns.make(press.id, press.level + 1).stats.name if press.offering else "Forge your %s (%d of %d)" % [arena.player.weapon().stats.name, arena.player.weapon().level + 1, Guns.MAX_LEVEL]
		"ammo": what = "Ammo for all your guns"
		"heal": what = {bad = "Cure your hand", off = "Have a hand sewn on"}.get(arena.player.rot.how, "Back to full health")
		"redeal": what = "Three other coffins"
		"bet": what = "Shake hands on the bet"
		"kit": what = Kit.ALL[item].name
		"bench": what = "Work on your %s" % arena.player.weapon().stats.name
		"soda": what = PERKS[item].name
		"way": what = "Climb to %s instead" % (Floors.TWISTS[offers.twist].name if offers else "an ordinary floor")
		"gun": what = Guns.ALL[item].name
	return "[F] " + what + ("  $%d" % price() if price() else "")

# More about the shop, under the prompt.
func details() -> Array[String]:
	var g: Dictionary = arena.player.weapon()
	if kind == "pap" and press.at < 0 and g.level < Guns.MAX_LEVEL:
		return Guns.upgrade(g.id, g.level)
	if kind == "gun" and not blocked():
		return Guns.about(item, 0)
	if kind == "box" and not blocked():
		if not paid:
			return ["feel what's against your hand. Let go of F, and out comes your hand", "the box wakes the dead, and you get no money for killing the dead the box wakes. And something lives in there"]
		return ["one more try, and you've paid already" if dark and dark.heads else "once more, and the thing in there comes out" if dark and dark.snaps >= dark.PATIENCE else "the thing in there sleeps less deeply now" if dark and dark.snaps else "you've paid already"]
	if kind == "way" and offers and not blocked():
		return [Floors.TWISTS[offers.twist].bad + ", but " + Floors.TWISTS[offers.twist].good]
	if kind == "bet" and not blocked():
		return ["the dead hold the money. Win, and the money comes back with one more coffin"]
	if kind == "soda" and not blocked():
		return [PERKS[item].what]
	if kind == "bench" and not blocked():
		return ["put the gun down, and fit the parts by hand"]
	if kind == "kit" and not blocked():
		return [Kit.ALL[item].what, Kit.ALL[item].get("news", "press %s to use" % ("3" if p_has_room(0) else "4"))]
	return []

func p_has_room(i: int) -> bool:
	return arena.player.kit.have[i] == ""

# How far the player is from the front of the shop, if the shop is right before the player: the player stands in front of the shop, close, and looks at the shop. INF if
# not. Never from behind or from the side, or F buys something while you want something else (the user).
func before_you() -> float:
	var p = arena.player
	var at: Vector3 = to_local(p.global_position)
	var eyes: Transform3D = p.camera.global_transform
	if absf(at.y) > 1.6:
		return INF
	var front: Array = FRONTS[kind]
	var far: float = at.z - front[1]
	var way: Vector3 = global_basis.inverse() * -eyes.basis.z
	if far < 0 or far > NEAR or absf(at.x) > front[0] + ASIDE or Vector2(way.x, way.z).normalized().y > -0.35: # up against the box the player looks nearly straight down at the hole
		return INF
	var from: Vector3 = to_local(eyes.origin)
	var looks: Vector3 = from + way * ((from.z - front[1]) / maxf(-way.z, 0.01))
	return far if absf(looks.x) < front[0] + ASIDE and looks.y > -0.2 and looks.y < front[2] + 0.7 else INF

func use() -> void:
	var cost := price()
	if blocked() or arena.cash < cost:
		arena.play("lot", global_position, 1.4)
		return
	if kind == "box": # that costs you nothing until your hand is in there
		arena.player.reach.begin(self)
		return
	if kind == "bench":
		Bench.new(self)
		return
	arena.cash -= cost
	arena.hud.did({pap = "forge", gun = "rack"}.get(kind, kind)) # coffin, ammo, heal, soda, way, kit
	var p = arena.player
	match kind:
		"coffin":
			p.add_perk(item)
			arena.burst(global_position + Vector3.UP * 1.3, Color(PERKS[item].color), 50)
			arena.hud.announce(PERKS[item].name)
			arena.play("blessing")
			arena.yard.coffin_taken(self)
		"redeal":
			arena.yard.deal_coffins()
			arena.play("redeal")
		"ammo":
			p.guns.map(p.loadout.fill)
			arena.play("bandolier")
		"heal":
			p.health = p.max_health
			p.rot.heals()
			arena.play("bandage")
		"pap":
			if press.offering:
				hand_back()
				press.give_back()
				if arena.coop:
					arena.coop.net.tell("unpress", [arena.wave])
			else:
				var g: Dictionary = p.weapon()
				press.take(g.id, g.level, p.gun.global_transform)
				p.loadout.hand_over()
				if arena.coop:
					arena.coop.net.tell("press", [arena.wave, g.id, g.level])
		"gun":
			p.loadout.take(item)
			Nails.surprises(p)
			arena.play("buy_gun")
		"soda":
			var k: int = Soda.sold().find(item)
			taken.append(item)
			Nails.drunk = true
			p.kit.drink(item, cans[k].global_transform)
			cans[k].hide()
		"way":
			arena.choose_way(offers)
		"bet":
			arena.bets.takes(self)
		"kit":
			gifted = true
			taken.append(item) # one for each floor, and the stand is empty then (the user)
			shown.hide()
			if priced:
				priced.text = "TAKEN"
			p.kit.add(item)
			arena.play("case_latch")
			arena.hud.announce(Kit.news(item))
