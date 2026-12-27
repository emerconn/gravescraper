extends RefCounted
# Walls break block by block (issue 39, step 5). A wall is made of cells of 2 x 2 x 4 m, and each cell of blocks of a quarter of a metre. Nothing is kept for a cell nobody has hit.
# The first hit takes the cell's boxes out of what is drawn together and draws the boxes with a shader that knows which blocks are gone (`holed` in paint.gd): the
# shader follows the line of sight into the hole until a block stands there, so the player sees broken edges inside the wall, and light and shadows go through the hole.

const Arena := preload("res://game/arena.gd")
const N := Vector3i(8, 16, 8) # blocks to a cell
const SIZE := 0.25 # metres to a block
const SLOTS := 254 # broken cells that the chip can look up at the same time
const ROUGH := Vector3i(4, 8, 4) # the same cell in lumps of 8 blocks, half a metre each: that's what everything solid meets
const FALLS := 0.45 # of the lower two metres gone, and the whole cell comes down
const ACROSS := 16 # cells next to each other in the picture of the blocks, each 64 dots wide and 16 high

static var blocks := Image.create_empty(ACROSS * 64, 256, false, Image.FORMAT_R8) # white: gone
static var plan := Image.create_empty(64, 64, false, Image.FORMAT_R8) # for each cell 0 for nothing, 1 for a whole wall, and from 2 on where the cell's blocks are in the other picture
static var blocks_shown: ImageTexture
static var plan_shown: ImageTexture

var arena: Node3D
var gone := {} # cell: a byte for each block, 1 for gone
var slot := {} # cell: which place in the picture
var lumps := {} # cell: how many blocks of each lump are left, 0 to 8
var shapes := {} # cell: what the cell is made of for everything solid
var unsettled := {} # cells that were hit: {cell: which way the hit went}
var alone := false # every wall of this floor has a shape for each cell
var drawn := {} # material: {copies, all: [transform, colour, cell]}
var holder: Node3D

func _init(from: Node3D) -> void:
	arena = from

# The player is on another floor.
func moves_in() -> void:
	gone.clear()
	slot.clear()
	drawn.clear()
	lumps.clear()
	shapes.clear()
	unsettled.clear()
	alone = false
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
func hits(at: Vector3, big: float, way := Vector3.ZERO) -> int:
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
				var took := carves(cell, here, big)
				out += took
				if took:
					unsettled[cell] = way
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
					lumps[cell][lump_of(block)] -= 1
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
	var whole := PackedByteArray()
	whole.resize(ROUGH.x * ROUGH.y * ROUGH.z)
	whole.fill(8)
	lumps[cell] = whole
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

# --- What is solid ---

static func lump_of(block: Vector3i) -> int:
	return (block.x >> 1) + ROUGH.x * ((block.y >> 1) + ROUGH.y * (block.z >> 1))

# One cell in each step: whatever no longer hangs on anything falls, a cell that has lost too much comes down, and the rest gets new shapes.
func step() -> void:
	if unsettled.is_empty() or not is_instance_valid(arena.level):
		return
	var cell: Vector2i = unsettled.keys()[0]
	var way: Vector3 = unsettled[cell]
	unsettled.erase(cell)
	if arena.map.get(cell) != "#":
		return
	if drops(cell, way):
		shows()
	var low := 0
	for i in lumps[cell].size():
		if i / ROUGH.x % ROUGH.y < 4:
			low += lumps[cell][i]
	if low < 8 * 64 * (1 - FALLS) and may_fall(cell):
		falls(cell, way)
	else:
		solid(cell)

# Lumps that are cut off from the floor and from the walls beside the cell. True if there were any.
func drops(cell: Vector2i, way: Vector3) -> bool:
	var left: PackedByteArray = lumps[cell]
	var holds := PackedByteArray()
	holds.resize(left.size())
	var queue: Array[Vector3i] = []
	for x in ROUGH.x:
		for z in ROUGH.z:
			for y in ROUGH.y:
				var at := Vector3i(x, y, z)
				if left[index(at)] > 2 and (y == 0 or x == 0 and leans(cell + Vector2i.LEFT) or x == 3 and leans(cell + Vector2i.RIGHT) or z == 0 and leans(cell + Vector2i.UP) or z == 3 and leans(cell + Vector2i.DOWN)):
					holds[index(at)] = 1
					queue.append(at)
	while queue:
		var at: Vector3i = queue.pop_back()
		for to: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]:
			var next := at + to
			if next == next.clamp(Vector3i.ZERO, ROUGH - Vector3i.ONE) and not holds[index(next)] and left[index(next)] > 2:
				holds[index(next)] = 1
				queue.append(next)
	var fell := 0
	var s: int = slot[cell]
	for x in ROUGH.x:
		for y in ROUGH.y:
			for z in ROUGH.z:
				var at := Vector3i(x, y, z)
				if holds[index(at)] or not left[index(at)]:
					continue
				lumps[cell][index(at)] = 0
				for k in 8:
					var block := at * 2 + Vector3i(k & 1, k >> 1 & 1, k >> 2)
					gone[cell][block.x + N.x * (block.y + N.y * block.z)] = 1
					blocks.set_pixel(s % ACROSS * 64 + block.x + N.x * block.z, s / ACROSS * 16 + block.y, Color.WHITE)
				if fell < 5:
					lump(cell, (Vector3(at) + Vector3.ONE / 2) * 0.5, 0.42, way)
				fell += 1
	return fell > 0

# A wall that something can hang on.
func leans(cell: Vector2i) -> bool:
	return arena.map.get(cell) == "#" and (cell not in lumps or lumps[cell].count(0) < 60)

static func index(at: Vector3i) -> int:
	return at.x + ROUGH.x * (at.y + ROUGH.y * at.z)

# Boxes around the lumps that are left, as few as a simple rule finds: along, then up, then deep.
func solid(cell: Vector2i) -> void:
	if not alone:
		parts()
	var body: StaticBody3D = arena.level.get_node("solid%d" % Arena.WORLD)
	for s: CollisionShape3D in shapes.get(cell, []):
		s.queue_free()
	var there := PackedByteArray()
	there.resize(lumps[cell].size())
	for i in there.size():
		there[i] = int(lumps[cell][i] > 3)
	var out := []
	for z in ROUGH.z:
		for y in ROUGH.y:
			for x in ROUGH.x:
				if not there[index(Vector3i(x, y, z))]:
					continue
				var big := Vector3i.ONE
				for axis: int in [1, 0, 2]:
					while Vector3i(x, y, z)[axis] + big[axis] < ROUGH[axis] and full(there, Vector3i(x, y, z), big, axis):
						big[axis] += 1
				for k in big.x * big.y * big.z:
					there[index(Vector3i(x, y, z) + Vector3i(k % big.x, k / big.x % big.y, k / (big.x * big.y)))] = 0
				var shape := CollisionShape3D.new()
				shape.shape = BoxShape3D.new()
				shape.shape.size = Vector3(big) * 0.5
				shape.position = Vector3(cell.x, 0, cell.y) * Arena.CELL + (Vector3(x, y, z) + Vector3(big) / 2) * 0.5
				body.add_child(shape)
				out.append(shape)
	shapes[cell] = out

# Whether the next layer along that axis is there as well.
static func full(there: PackedByteArray, at: Vector3i, big: Vector3i, axis: int) -> bool:
	var a := (axis + 1) % 3
	var b := (axis + 2) % 3
	for i in big[a]:
		for j in big[b]:
			var next := at
			next[axis] += big[axis]
			next[a] += i
			next[b] += j
			if not there[index(next)]:
				return false
	return true

# The mason makes one shape for many cells of wall. From the first hole on each cell has a shape alone.
func parts() -> void:
	alone = true
	var body: StaticBody3D = arena.level.get_node("solid%d" % Arena.WORLD)
	for s: CollisionShape3D in body.get_children():
		if not s.shape is BoxShape3D or not is_equal_approx(s.shape.size.y, Arena.WALL_H) or not is_equal_approx(s.position.y, Arena.WALL_H / 2):
			continue
		var from := Vector2i(((Vector2(s.position.x, s.position.z) - Vector2(s.shape.size.x, s.shape.size.z) / 2) / Arena.CELL).round())
		var many := Vector2i((Vector2(s.shape.size.x, s.shape.size.z) / Arena.CELL).round())
		if arena.map.get(from) != "#":
			continue
		s.queue_free()
		for x in many.x:
			for z in many.y:
				var one := CollisionShape3D.new()
				one.shape = BoxShape3D.new()
				one.shape.size = Vector3(Arena.CELL, Arena.WALL_H, Arena.CELL)
				one.position = Vector3((from.x + x + 0.5) * Arena.CELL, Arena.WALL_H / 2, (from.y + z + 0.5) * Arena.CELL)
				body.add_child(one)
				shapes[from + Vector2i(x, z)] = [one]

# --- A wall comes down ---

# Not beside the stairs and not behind a shop: nobody may be cut off, and nothing may hang in the air.
func may_fall(cell: Vector2i) -> bool:
	return not Arena.Floors.near_stairs(cell) and not Arena.Floors.WAYS.any(func(way: Vector2i) -> bool: return cell + way in arena.level.get_meta("taken", {}))

func falls(cell: Vector2i, way: Vector3) -> void:
	arena.map[cell] = "."
	arena.grid.set_point_solid(cell, false)
	if arena.rig:
		arena.rig.open(cell)
	for s: CollisionShape3D in shapes.get(cell, []):
		s.queue_free()
	shapes.erase(cell)
	plan.set_pixel(posmod(cell.x, 64), posmod(cell.y, 64), Color8(0, 0, 0))
	shows()
	for d: Dictionary in drawn.values():
		for i in d.all.size():
			if d.all[i][2] == cell:
				d.all[i][0] = Transform3D(Basis.from_scale(Vector3.ZERO), d.all[i][0].origin)
				puts(d, i)
	var middle: Vector3 = arena.cell_center(cell.x, cell.y)
	var ground: float = arena.level.global_position.y
	var boxes: Array = arena.level.get_meta("walls").get(cell, [])
	arena.batch(arena.level, Arena.Memory.rubble(boxes, middle, 12))
	arena.crumble(boxes, middle + Vector3.UP, way, ground)
	arena.play("splinter", middle + Vector3.UP * (ground + 1))
	arena.let_fall(AABB(middle + Vector3(-1, ground, -1), Vector3(2, Arena.WALL_H, 2)), way)
	for k in 3:
		var dust = arena.burst(middle + Vector3.UP * (ground + 0.6 + k), Color("6a645a"), 16, 0.5)
		dust.smoke = true
		dust.life = 2.2
		dust.slowest = 0.5
		dust.fastest = 3.5
		dust.damping = 2.5
	for to: Vector2i in Arena.Floors.WAYS: # what hung on this cell may fall as well
		if cell + to in lumps and arena.map.get(cell + to) == "#":
			unsettled[cell + to] = way

# A lump of the wall flies off. at: where in the cell.
func lump(cell: Vector2i, at: Vector3, big: float, way: Vector3) -> void:
	var boxes: Array = arena.level.get_meta("walls").get(cell, [])
	var color: Color = Arena.ink(boxes[0][2])[1] if boxes else Color("4d5049")
	var size := Vector3(big, big, big) * randf_range(0.6, 1.0)
	var look: Material = Arena.matte((color * randf_range(0.6, 0.95)).clamp())
	var from: Vector3 = Vector3(cell.x, 0, cell.y) * Arena.CELL + at + Vector3.UP * arena.level.global_position.y
	arena.gib_body(Arena.mesh_box(size, look), Transform3D(Basis(Vector3(randf(), randf(), randf()).normalized(), randf() * TAU), from), AABB(-size / 2, size), way * randf_range(1, 5) + Vector3(randfn(0, 1), randf_range(0.5, 2.5), randfn(0, 1)), look)
