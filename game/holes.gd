extends RefCounted
# Walls break block by block (issue 39, step 5). A wall is made of cells of 2 x 2 x 4 m, and each cell of blocks of a quarter of a metre. Nothing is kept for a cell nobody has hit.
# The first hit takes the cell's boxes out of what is drawn together and draws the boxes with a shader that knows which blocks are gone (`holed` in paint.gd): the
# shader follows the line of sight into the hole until a block stands there, so the player sees broken edges inside the wall, and light and shadows go through the hole.

const Arena := preload("res://game/arena.gd")
const N := Vector3i(8, 16, 8) # blocks to a cell
const SIZE := 0.25 # metres to a block
const SLOTS := 254 # broken cells that the chip can look up at the same time
const ACROSS := 16 # cells next to each other in the picture of the blocks, each 64 dots wide and 16 high

static var blocks := Image.create_empty(ACROSS * 64, 256, false, Image.FORMAT_R8) # white: gone
static var plan := Image.create_empty(64, 64, false, Image.FORMAT_R8) # for each cell 0 for nothing, 1 for a whole wall, and from 2 on where the cell's blocks are in the other picture
static var blocks_shown: ImageTexture
static var plan_shown: ImageTexture

var arena: Node3D
var gone := {} # cell: a byte for each block, 1 for gone
var slot := {} # cell: which place in the picture
var drawn := {} # material: {copies, all: [transform, colour, cell]}
var holder: Node3D

func _init(from: Node3D) -> void:
	arena = from

# The player is on another floor.
func moves_in() -> void:
	gone.clear()
	slot.clear()
	drawn.clear()
	holder = null
	blocks.fill(Color.BLACK)
	plan.fill(Color.BLACK)
	for at: Vector2i in arena.map:
		if arena.map[at] == "#":
			plan.set_pixel(posmod(at.x, 64), posmod(at.y, 64), Color8(1, 0, 0))
	if not blocks_shown:
		blocks_shown = ImageTexture.create_from_image(blocks)
		plan_shown = ImageTexture.create_from_image(plan)
	shows()

func shows() -> void:
	blocks_shown.update(blocks)
	plan_shown.update(plan)

# --- What a hit does ---

# at: in the world. big: how far the hole reaches, in metres. The same hit takes the same blocks out on every machine.
func hits(at: Vector3, big: float) -> int:
	if not is_instance_valid(arena.level):
		return 0
	var here: Vector3 = at - Vector3.UP * arena.level.global_position.y
	var low: Vector2i = arena.cell_of(here - Vector3(big, 0, big))
	var high: Vector2i = arena.cell_of(here + Vector3(big, 0, big))
	var out := 0
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			var cell := Vector2i(x, z)
			if arena.map.get(cell) == "#":
				out += carves(cell, here, big)
	if out:
		shows()
	return out

func carves(cell: Vector2i, here: Vector3, big: float) -> int:
	var corner: Vector3 = Vector3(cell.x, 0, cell.y) * Arena.CELL
	var from := Vector3i(((here - corner - Vector3.ONE * big * 1.2) / SIZE).floor()).clamp(Vector3i.ZERO, N - Vector3i.ONE)
	var to := Vector3i(((here - corner + Vector3.ONE * big * 1.2) / SIZE).floor()).clamp(Vector3i.ZERO, N - Vector3i.ONE)
	var out := 0
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			for z in range(from.z, to.z + 1):
				var block := Vector3i(x, y, z)
				var far := (corner + (Vector3(block) + Vector3.ONE / 2) * SIZE).distance_to(here)
				var rough := float(hash(block + Vector3i(cell.x, 0, cell.y) * 16) & 255) / 255.0
				if far > big * (0.75 + 0.45 * rough) and far > SIZE * 0.72:
					continue
				var i := x + N.x * (y + N.y * z)
				if cell not in gone:
					if not opens(cell):
						return 0
				if not gone[cell][i]:
					gone[cell][i] = 1
					out += 1
					var s: int = slot[cell]
					blocks.set_pixel(s % ACROSS * 64 + x + N.x * z, s / ACROSS * 16 + y, Color.WHITE)
	return out

# The first hit: from now on the cell is drawn apart from the others.
func opens(cell: Vector2i) -> bool:
	if slot.size() >= SLOTS or not arena.level.has_meta("walls"):
		return false
	var all := PackedByteArray()
	all.resize(N.x * N.y * N.z)
	gone[cell] = all
	slot[cell] = slot.size()
	plan.set_pixel(posmod(cell.x, 64), posmod(cell.y, 64), Color8(slot[cell] + 2, 0, 0))
	var boxes: Array = arena.level.get_meta("walls").get(cell, [])
	for b: Array in boxes:
		if b.size() > 3: # else the box hasn't been drawn yet
			b[3].set_instance_transform(b[4], Transform3D(Basis.from_scale(Vector3.ZERO), b[0].origin))
		draws(b, cell)
	return true

func draws(b: Array, cell: Vector2i) -> void:
	if not holder:
		holder = Node3D.new()
		holder.name = "holed"
		arena.level.add_child(holder)
	var use: Array = Arena.ink(b[2])
	if use[0] not in drawn:
		var copies := MultiMesh.new()
		copies.transform_format = MultiMesh.TRANSFORM_3D
		copies.use_colors = true
		copies.use_custom_data = true
		copies.mesh = Arena.box_mesh(Vector3.ONE)
		copies.instance_count = 32
		copies.visible_instance_count = 0
		var mat: ShaderMaterial = use[0].holed()
		mat.set_shader_parameter("gone", blocks_shown)
		mat.set_shader_parameter("slots", plan_shown)
		mat.set_shader_parameter("ground", arena.level.global_position.y)
		drawn[use[0]] = {copies = copies, all = []}
		holder.add_child(Arena.drawn(copies, mat))
	var d: Dictionary = drawn[use[0]]
	d.all.append([b[0].scaled_local(b[1]), use[1], cell])
	if d.all.size() > d.copies.instance_count:
		d.copies.instance_count *= 2
		for i in d.all.size():
			puts(d, i)
	else:
		puts(d, d.all.size() - 1)
	d.copies.visible_instance_count = d.all.size()

func puts(d: Dictionary, i: int) -> void:
	var middle: Vector3 = arena.cell_center(d.all[i][2].x, d.all[i][2].y)
	d.copies.set_instance_transform(i, d.all[i][0])
	d.copies.set_instance_color(i, d.all[i][1])
	d.copies.set_instance_custom_data(i, Color(middle.x, middle.z, 0))
