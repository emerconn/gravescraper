extends RefCounted
# Walls break block by block (issue 39, step 5). A wall is made of cells of 2 x 2 x 4 m, and each cell of blocks of a quarter of a metre. Nothing is kept for a cell nobody has hit.
# The first hit takes the cell's boxes out of what is drawn together and draws the boxes with a shader that knows which blocks are gone (`holed` in paint.gd): the
# shader follows the line of sight into the hole until a block stands there, so the player sees broken edges inside the wall, and light and shadows go through the hole.

const Arena := preload("res://game/arena.gd")
const Wreck := preload("res://game/wreck.gd")
const N := Vector3i(8, 16, 8) # blocks to a cell
const SIZE := 0.25 # metres to a block
const SLOTS := 254 # broken cells that the chip can look up at the same time
const ROUGH := Vector3i(4, 8, 4) # the same cell in lumps of 8 blocks, half a metre each, for everything solid
const FALLS := 0.45 # of the lower two metres gone, and the whole cell comes down. A crate breaks when so much of the crate is gone
const ACROSS := 16 # cells next to each other in the picture of the blocks, each 64 dots wide and 16 high

static var blocks := Image.create_empty(ACROSS * 64, 256, false, Image.FORMAT_RG8) # red: gone. green: burnt (blaze.gd), up to a half while the block glows, and more than a half once the block is cold
static var plan := Image.create_empty(64, 64, false, Image.FORMAT_R8) # for each cell 0 for nothing, 1 for a whole wall, and from 2 on where the cell's blocks are in the other picture
static var blocks_shown: ImageTexture
static var plan_shown: ImageTexture

var arena: Node3D
var pits := 5 # cells of the floor that explosions tear out at most, on one floor
var gone := {} # cell: a byte for each block, 1 for gone
var slot := {} # cell: which place in the picture
var lumps := {} # cell: how many blocks of each lump are left, 0 to 8
var shapes := {} # cell: what the cell is made of for everything solid
var unsettled := {} # cells that were hit: {cell: which way the hit went}
var alone := false # every wall of this floor has a shape for each cell
var nails := {} # cell: what hangs there in the wind, [copies, which copy, which block the nail is in]
var tunnels := {} # cell: a hole that an enemy fits through, a metre wide and high: [0 along x or 1 along z, how many lumps across, how many up]
var taken := {} # cell: which enemy is in the tunnel (burrow.gd)
var was := {} # what the player had broken here before, until the floor is dressed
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
	nails.clear()
	tunnels.clear()
	taken.clear()
	alone = false
	holder = null
	var site: Node = Arena.Mason.site_of(arena.level)
	was = Arena.Memory.unpack(site.note.get("holes", PackedByteArray())) if site else {}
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
			if arena.map.get(cell) in ["#", "c"]:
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
				if y * SIZE >= top(cell):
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

func boxes_of(cell: Vector2i) -> Array:
	return arena.level.get_meta("walls" if arena.map[cell] == "#" else "crates").get(cell, [])

func top(cell: Vector2i) -> float:
	return Arena.WALL_H if arena.map[cell] == "#" else Arena.CRATE_H

# The first hit: from now on the cell is drawn apart from the others.
func opens(cell: Vector2i) -> bool:
	if slot.size() >= SLOTS or not arena.level.has_meta("walls"):
		return false
	var all := PackedByteArray()
	all.resize(N.x * N.y * N.z)
	gone[cell] = all
	var whole := PackedByteArray()
	whole.resize(ROUGH.x * ROUGH.y * ROUGH.z)
	for i in whole.size():
		whole[i] = in_lump(cell, i)
	lumps[cell] = whole
	slot[cell] = slot.size()
	plan.set_pixel(posmod(cell.x, 64), posmod(cell.y, 64), Color8(slot[cell] + 2, 0, 0))
	var boxes := boxes_of(cell)
	nails[cell] = []
	var here := AABB(Vector3(cell.x, 0, cell.y) * Arena.CELL, Vector3(Arena.CELL, Arena.WALL_H + 0.3, Arena.CELL)).grow(0.12)
	for m: Node in arena.get_tree().get_nodes_in_group("hangs"):
		if m.get_parent() == arena.level and m.custom_aabb.intersects(here):
			for i: int in m.multimesh.instance_count:
				var nail: Vector3 = m.multimesh.get_instance_transform(i).origin
				if here.has_point(nail):
					var block := Vector3i(((nail - here.position - Vector3.ONE * 0.12) / SIZE).floor()).clamp(Vector3i.ZERO, N - Vector3i.ONE)
					nails[cell].append([m.multimesh, i, block.x + N.x * (block.y + N.y * block.z)])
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

# --- What burns (blaze.gd) ---

func dot(cell: Vector2i, i: int) -> Vector2i:
	var s: int = slot[cell]
	return Vector2i(s % ACROSS * 64 + i % N.x + N.x * (i / (N.x * N.y)), s / ACROSS * 16 + i / N.x % N.y)

# Fire has eaten a block. True if a lump of half a metre is gone with the block, so that what is solid has to be worked out again.
func eats(cell: Vector2i, i: int) -> bool:
	if gone[cell][i]:
		return false
	gone[cell][i] = 1
	blocks.set_pixelv(dot(cell, i), Color.WHITE)
	var l := lump_of(Vector3i(i % N.x, i / N.x % N.y, i / (N.x * N.y)))
	lumps[cell][l] -= 1
	if lumps[cell][l] == 1:
		unsettled[cell] = Vector3.ZERO
	return lumps[cell][l] == 1

func singes(cell: Vector2i, i: int, much: float) -> void:
	if not gone[cell][i]:
		blocks.set_pixelv(dot(cell, i), Color(0, much, 0))

# --- What is solid ---

# How many blocks a lump has in a whole cell: a crate ends in the middle of a lump.
func in_lump(cell: Vector2i, i: int) -> int:
	return clampi(ceili((top(cell) - i / ROUGH.x % ROUGH.y * 0.5) / SIZE), 0, 2) * 4

static func lump_of(block: Vector3i) -> int:
	return (block.x >> 1) + ROUGH.x * ((block.y >> 1) + ROUGH.y * (block.z >> 1))

# One cell in each step: whatever no longer hangs on anything falls, a cell that has lost too much comes down, and the rest gets new shapes.
func step() -> void:
	if was and arena.level.has_meta("dressed"):
		recalls(was)
		was = {}
	if unsettled.is_empty() or not is_instance_valid(arena.level):
		return
	var cell: Vector2i = unsettled.keys()[0]
	var way: Vector3 = unsettled[cell]
	unsettled.erase(cell)
	if arena.map.get(cell) not in ["#", "c"]:
		return
	if drops(cell, way):
		shows()
	unhangs(cell)
	var low := 0
	var most := 0
	for i in lumps[cell].size():
		if i / ROUGH.x % ROUGH.y < 4:
			low += lumps[cell][i]
			most += in_lump(cell, i)
	if low < most * (1 - FALLS) and arena.map[cell] == "c":
		arena.smash(cell, way)
	elif low < most * (1 - FALLS) and may_fall(cell):
		falls(cell, way)
	else:
		solid(cell)
		bores(cell)

# Is there a way through for an enemy on both hands (burrow.gd)?
func bores(cell: Vector2i) -> void:
	tunnels.erase(cell)
	if arena.map[cell] != "#":
		return
	for up in 3: # the lowest hole is the best
		for across: int in [1, 0, 2]:
			for axis in 2:
				var free := true
				for i in 16:
					var at := Vector3i(i & 3, up + (i >> 3), across + (i >> 2 & 1))
					if axis:
						at = Vector3i(at.z, at.y, at.x)
					if lumps[cell][index(at)] > 2:
						free = false
						break
				if free:
					tunnels[cell] = [axis, across, up]
					return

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
	if arena.map[cell] == "c" and cell not in shapes:
		for s: CollisionShape3D in body.get_children():
			if s.position.is_equal_approx(arena.cell_center(cell.x, cell.y) + Vector3.UP * Arena.CRATE_H / 2):
				s.disabled = true
	var there := PackedByteArray()
	there.resize(lumps[cell].size())
	for i in there.size():
		there[i] = int(lumps[cell][i] * 2 >= maxi(in_lump(cell, i), 1))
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
				shape.shape.size = Vector3(big.x * 0.5, minf(big.y * 0.5, top(cell) - y * 0.5), big.z * 0.5)
				shape.position = Vector3(cell.x, 0, cell.y) * Arena.CELL + Vector3(x, y, z) * 0.5 + shape.shape.size / 2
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
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("fell", [arena.wave, cell, way])
	var boxes := boxes_of(cell)
	arena.map[cell] = "."
	arena.grid.set_point_solid(cell, false)
	if arena.rig:
		arena.rig.open(cell)
	if cell not in slot: # the wall came down in one go
		arena.map[cell] = "#"
		opens(cell)
		arena.map[cell] = "."
	tunnels.erase(cell)
	clears(cell)
	var middle: Vector3 = arena.cell_center(cell.x, cell.y)
	var ground: float = arena.level.global_position.y
	for l: Node in arena.level.get_children(): # candles, torches and window light on that wall
		if l is Light3D and l.is_in_group("candles") and AABB(middle - Vector3(1, 0, 1), Vector3(2, Arena.WALL_H, 2)).grow(0.65).has_point(l.position):
			l.queue_free()
	arena.batch(arena.level, Arena.Memory.rubble(boxes, middle, 12))
	if not way: # the wall came down long ago
		return
	arena.breaks.crumble(boxes, middle + Vector3.UP, way, ground, arena.blaze.dark(cell))
	arena.play("splinter", middle + Vector3.UP * (ground + 1))
	arena.breaks.let_fall(AABB(middle + Vector3(-1, ground, -1), Vector3(2, Arena.WALL_H, 2)), way)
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

# What hung on a block that is gone. all: on the whole cell.
func unhangs(cell: Vector2i, all := false) -> void:
	for n: Array in nails.get(cell, []):
		if all or gone[cell][n[2]]:
			n[0].set_instance_transform(n[1], Transform3D(Basis.from_scale(Vector3.ZERO), n[0].get_instance_transform(n[1]).origin))

# Nothing is left of that cell.
func clears(cell: Vector2i) -> void:
	if not alone and arena.map[cell] != "c":
		parts()
	for s: CollisionShape3D in shapes.get(cell, []):
		s.queue_free()
	shapes.erase(cell)
	unsettled.erase(cell)
	plan.set_pixel(posmod(cell.x, 64), posmod(cell.y, 64), Color8(0, 0, 0))
	if cell not in slot:
		return
	unhangs(cell, true)
	shows()
	for d: Dictionary in drawn.values():
		for i in d.all.size():
			if d.all[i][2] == cell:
				d.all[i][0] = Transform3D(Basis.from_scale(Vector3.ZERO), d.all[i][0].origin)
				puts(d, i)

# A lump of the wall flies off. at: where in the cell.
func lump(cell: Vector2i, at: Vector3, big: float, way: Vector3) -> void:
	var boxes := boxes_of(cell)
	var color: Color = Arena.ink(boxes[0][2])[1] if boxes else Color("4d5049")
	var size := Vector3(big, big, big) * randf_range(0.6, 1.0)
	var look: Material = Arena.matte((color * randf_range(0.6, 0.95) * arena.blaze.dark(cell)).clamp())
	var from: Vector3 = Vector3(cell.x, 0, cell.y) * Arena.CELL + at + Vector3.UP * arena.level.global_position.y
	arena.gib_body(Arena.mesh_box(size, look), Transform3D(Basis(Vector3(randf(), randf(), randf()).normalized(), randf() * TAU), from), AABB(-size / 2, size), way * randf_range(1, 5) + Vector3(randfn(0, 1), randf_range(0.5, 2.5), randfn(0, 1)), look)

# --- Friends, and floors the player comes back to ---

# A shot meets a wall or a crate.
func shot(at: Vector3, big: float, way: Vector3) -> void:
	arena.blaze.knocks(at)
	if hits(at, big, way) and arena.coop and not arena.quiet:
		arena.coop.net.tell("hole", [arena.wave, at, big, way])

# An explosion on the floor tears a cell of the floor out, if nobody needs that cell (wreck.gd).
func tears(at: Vector3, reach: float) -> void:
	if reach < 3.5 or arena.quiet or arena.boss_due or arena.crane or at.y - arena.level.global_position.y > 1.6 or arena.is_dark():
		return
	var cell: Vector2i = arena.cell_of(at)
	if Wreck.list(arena).size() < pits and Wreck.can_tear(arena, cell):
		pit(at)
		if arena.coop:
			arena.coop.net.tell("torn", [arena.wave, at])

func pit(at: Vector3) -> void:
	var stone: Node3D = Wreck.hole(arena, at)
	if stone:
		var down: Tween = stone.create_tween()
		down.tween_property(stone, "position:y", stone.position.y - 60, 3.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		down.parallel().tween_property(stone, "rotation", Vector3(randfn(0, 2), randfn(0, 2), randfn(0, 2)), 3.4)
		down.tween_callback(stone.queue_free)
		arena.play("splinter", at)

# Everything that is gone, small enough to send and to keep.
func about() -> PackedByteArray:
	var all := {fell = [], gone = {}}
	var whole: Dictionary = Arena.Floors.generate(arena.tower_seed, maxi(arena.wave, 1))
	for cell: Vector2i in whole:
		if whole[cell] == "#" and arena.map.get(cell) != "#":
			all.fell.append(cell)
	for cell: Vector2i in gone:
		if arena.map.get(cell) in ["#", "c"]:
			var bits := PackedByteArray()
			bits.resize(gone[cell].size() / 8)
			for i in gone[cell].size():
				if gone[cell][i]:
					bits[i >> 3] |= 1 << (i & 7)
			all.gone[cell] = bits
	return Arena.Memory.pack(all) if all.fell or all.gone else PackedByteArray()

# The same on another machine, or when the player comes back.
func recalls(all: Dictionary) -> void:
	if not all.get("fell") is Array or not all.get("gone") is Dictionary:
		return
	var quiet: bool = arena.quiet
	arena.quiet = true
	for cell: Variant in all.fell:
		if cell is Vector2i and arena.map.get(cell) == "#":
			falls(cell, Vector3.ZERO)
	for cell: Variant in all.gone:
		var bits: Variant = all.gone[cell]
		if not cell is Vector2i or arena.map.get(cell) not in ["#", "c"] or not bits is PackedByteArray or bits.size() != N.x * N.y * N.z / 8 or cell not in gone and not opens(cell):
			continue
		for i in N.x * N.y * N.z:
			if bits[i >> 3] >> (i & 7) & 1 and not gone[cell][i]:
				var block := Vector3i(i % N.x, i / N.x % N.y, i / (N.x * N.y))
				gone[cell][i] = 1
				if lumps[cell][lump_of(block)]:
					lumps[cell][lump_of(block)] -= 1
				blocks.set_pixel(slot[cell] % ACROSS * 64 + block.x + N.x * block.z, slot[cell] / ACROSS * 16 + block.y, Color.WHITE)
		solid(cell)
	shows()
	arena.quiet = quiet

# Drawn once while the game loads (warmup.gd), or the first shot at a wall would wait for the shader.
static func sample(mat: ShaderMaterial) -> MultiMeshInstance3D:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true
	copies.use_custom_data = true
	copies.mesh = Arena.box_mesh(Vector3.ONE)
	copies.instance_count = 1
	copies.set_instance_transform(0, Transform3D())
	return Arena.drawn(copies, mat.holed())
