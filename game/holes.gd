extends RefCounted
# Walls break block by block (issue 39, step 5). A wall is made of cells of 2 x 2 x 4 m, and each cell of blocks of a quarter of a metre. Nothing is kept for a cell nobody has hit.
# A box that a hole has reached is taken out of what is drawn together and drawn by a shader that leaves out the blocks that are gone (`holed` in paint.gd). What the player
# sees in the hole is drawn on top of that, only where the hole is (`hollow`): that second shader follows the line of sight into the hole until a block stands there, so
# the player sees broken edges inside the wall, and light and shadows go through the hole. A shader that moves a point back is slow, so nothing else is drawn that way.

const Arena := preload("res://game/arena.gd")
const Wreck := preload("res://game/wreck.gd")
const Shell := preload("res://game/shell.gd")
const N := Vector3i(8, 16, 8) # blocks to a cell
const SIZE := 0.25 # metres to a block
const SLOTS := 254 # broken cells that the chip can look up at the same time
const ROUGH := Vector3i(4, 8, 4) # the same cell in lumps of 8 blocks, half a metre each, for everything solid
const FALLS := 0.45 # of the lower two metres gone, and the whole cell comes down. A crate breaks when so much of the crate is gone
const WORM := {wide = 1.62, middle = 1.6} # how far from the middle of the way the worm reaches, and how high over the floor the round part begins
const CALM := 60 # steps without a hit, and a broken cell is compared with the friends' cell
const ACROSS := 16 # cells next to each other in the picture of the blocks, each 64 dots wide and 16 high

var blocks := Image.create_empty(ACROSS * 64, 256, false, Image.FORMAT_RG8) # red: gone. green: burnt (blaze.gd), up to a half while the block glows, and more than a half once the block is cold
var plan := Image.create_empty(64, 64, false, Image.FORMAT_R8) # for each cell 0 for nothing, 1 for a whole wall, and from 2 on where the cell's blocks are in the other picture
var blocks_shown: ImageTexture
var plan_shown: ImageTexture

var arena: Node3D
var root: Node3D # the floor that all of this belongs to. The floor the player climbs to has a separate one of this script (up_there in arena.gd)
var pits := 5 # cells of the floor that explosions tear out at most, on one floor
var gone := {} # cell: a byte for each block, 1 for gone
var slot := {} # cell: which place in the picture
var lumps := {} # cell: how many blocks of each lump are left, 0 to 8
var bits := {} # cell: which blocks of each lump are left, a bit for each block (`bit_of`), so that `drops` sees whether two lumps really touch
var unsettled := {} # cells that were hit: {cell: which way the hit went}
var bodies := {} # cell: the body that has the cell's shapes. Any change in the body of the whole floor makes physics put the floor together again, which takes milliseconds
var stood := {} # cell: which lumps the body is made of, so that no body is made again for nothing
var tunnels := {} # cell: a hole that an enemy fits through, a metre wide and high: [0 along x or 1 along z, how many lumps across, how many up]
var taken := {} # cell: which enemy is in the tunnel (burrow.gd)
var was := {} # what the player had broken here before, until the floor is dressed
var compares := {} # cell: the step in which the friends hear which blocks are gone
var later := [] # and what breaks until then: [the call, whether friends are told]
var uncut := {} # cell: the boxes that no hole has reached yet, drawn like everything else
var reach := {} # cell: the box around all the blocks that are gone, in blocks
var wider := {} # cells where that box has grown since the last `shows`
var drawn := {} # material: {copies, look, all: [transform, colour, cell]}. And under null what the player sees in all the holes
var insides := {} # cell: which places the cell has under null
var airy := {} # cell of a frame: 2 for each block where nothing ever was
var full_of := {} # and how many blocks of each lump there were
var feet := {} # cell of a frame: whether a post or a column stands there
var stirred := {} # cells that only lost hold, and nothing hit the cell
var full_bits := {} # and the same bits of whole cells: of each frame, and of all walls and crates by the height
var firm := {} # cell: which blocks at the four sides of the cell held on to something at the last look (`rims`)
var fallen := {} # frames that came down
var through := {} # cells of wall that the worm has gone through (worm.gd): everybody walks there, and what is left of the wall stays over the way
var late := false # there's something new to show at the end of this frame
var owed := 0.0 # what bullets have left over of a block. A small bullet takes a block only now and then
var dusty := 0 # bullets that raised dust in this step, and
var dusty_at := 0 # which step that is
var holder: Node3D

func _init(from: Node3D) -> void:
	arena = from

# The player is on another floor.
func moves_in() -> void:
	root = arena.level
	gone.clear()
	slot.clear()
	uncut.clear()
	reach.clear()
	wider.clear()
	drawn.clear()
	insides.clear()
	lumps.clear()
	bits.clear()
	full_bits.clear()
	unsettled.clear()
	tunnels.clear()
	taken.clear()
	bodies.clear()
	stood.clear()
	airy.clear()
	full_of.clear()
	firm.clear()
	feet.clear()
	stirred.clear()
	fallen.clear()
	through.clear()
	later.clear()
	compares.clear()
	holder = null
	var site: Node = Arena.Mason.site_of(arena.level)
	was = Arena.Memory.unpack(site.note.get("holes", PackedByteArray())) if site else {}
	blocks.fill(Color.BLACK)
	plan.fill(Color.BLACK)
	for at: Vector2i in arena.map:
		if arena.map[at] in ["#", "c"]:
			plan.set_pixel(posmod(at.x, 64), posmod(at.y, 64), Color8(1, 0, 0))
	for at: Vector2i in frames():
		plan.set_pixel(posmod(at.x, 64), posmod(at.y, 64), Color8(1, 0, 0))
	if not blocks_shown:
		blocks_shown = ImageTexture.create_from_image(blocks)
		plan_shown = ImageTexture.create_from_image(plan)
	shows()

# Blood knows the holes of one floor only: of the floor that the player is on.
func looks() -> void:
	arena.stains.looks(blocks_shown, plan_shown, root.global_position.y)

# A sawed-off hits ten times in one step, and the pictures go to the graphics chip only once.
func shows_soon() -> void:
	if not late:
		shows.call_deferred()
	late = true

func shows() -> void:
	late = false
	if not is_instance_valid(root):
		return
	for cell: Vector2i in wider:
		cuts(cell)
	wider.clear()
	blocks_shown.update(blocks)
	plan_shown.update(plan)
	for mat: Arena.Paint in drawn: # lamps draw shadows again only when something has moved, and light falls through the new hole
		puts(mat, 0)

# --- What there is ---

# What breaks there: "#" is a wall, "c" a crate, "D" a doorway, "W" a piece of the window frames, which stand outside of the map, and "" nothing.
func kind(cell: Vector2i) -> String:
	if arena.bowels and cell == arena.bowels.heart: # a wall on the map, but the heart is no stone
		return ""
	var what: String = arena.map.get(cell, " ") if cell not in through else "#"
	return what if what in ["#", "c"] else "" if cell not in frames() else "D" if what == "D" else "W"

func is_frame(cell: Vector2i) -> bool:
	return kind(cell) in ["D", "W"]

# A wall with a window right through the wall (saints in shell.gd): solid, but with an opening.
func has_window(cell: Vector2i) -> bool:
	return cell in arena.level.get_meta("saints", {}) and kind(cell) == "#"

# The glass is broken, so enemies may crawl through, too (burrow.gd).
func looks_through(cell: Vector2i) -> void:
	if has_window(cell) and not waits(looks_through.bind(cell)) and (cell in gone or opens(cell)):
		bores(cell)

func frames() -> Dictionary: # shell.gd
	return arena.level.get_meta("frames", {})

static func cell_at(here: Vector3) -> Vector2i: # also outside of the map
	return Arena.cell_at(here)

# The blocks that aren't there although nobody took the blocks: most of a frame's cell is air.
func air(cell: Vector2i) -> PackedByteArray:
	if cell in airy:
		return airy[cell]
	var all := PackedByteArray()
	all.resize(N.x * N.y * N.z)
	if is_frame(cell) or has_window(cell):
		all.fill(2)
		var corner := Vector3(cell.x, 0, cell.y) * Arena.CELL - Vector3.ONE * 0.03
		for b: Array in boxes_of(cell):
			var from := Vector3i(((b[0].origin - b[1] / 2 - corner) / SIZE).floor()).clamp(Vector3i.ZERO, N - Vector3i.ONE)
			var to := Vector3i(((b[0].origin + b[1] / 2 - corner - Vector3.ONE * 0.06) / SIZE).floor()).clamp(Vector3i.ZERO, N - Vector3i.ONE)
			for x in range(from.x, to.x + 1):
				for y in range(from.y, to.y + 1):
					for z in range(from.z, to.z + 1):
						all[x + N.x * (y + N.y * z)] = 0
	airy[cell] = all
	return all

# --- What a hit does ---

# at: in the world. big: how far the hole reaches, in metres. The same hit takes the same blocks out on every machine.
func hits(at: Vector3, big: float, way := Vector3.ZERO) -> int:
	if arena.upstairs(at): # the next floor, from the stairs
		return arena.up_there("holes", "hits", [at, big, way])
	if not is_instance_valid(arena.level) or waits(hits.bind(at, big, way)):
		return 0
	var here: Vector3 = at - Vector3.UP * arena.level.global_position.y
	big *= pow(soft(cell_at(here + way.normalized() * 0.3)), 1 / 3.0)
	var low := cell_at(here - Vector3(big, 0, big))
	var high := cell_at(here + Vector3(big, 0, big))
	var out := 0
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			var cell := Vector2i(x, z)
			if kind(cell):
				var took := carves(cell, here, big)
				if took and not out:
					arena.sounds.chips(at, took, kind(cell) == "c")
				out += took
				if took: # an explosion throws every wall away from the middle of the explosion
					stirred.erase(cell)
					unsettled[cell] = way if way else ((arena.cell_center(x, z) - here) * Vector3(1, 0, 1)).normalized() + Vector3.UP * 0.2
	if out:
		shows_soon()
	return out

# How much more of the wall every hit takes: leaves are no stone, and a hedge has half the health of other walls (the user).
func soft(cell: Vector2i) -> float:
	return 2.0 if kind(cell) == "#" and Arena.Floors.theme(arena.tower_seed, arena.wave).wall == "hedge" else 1.0

# A bullet takes the blocks nearest to the place that the bullet hit, so many and no more. A bullet that meets a lump without a front half still finds a block that way.
func picks(at: Vector3, most: int, way := Vector3.ZERO) -> int:
	if arena.upstairs(at): # the next floor, from the stairs
		return arena.up_there("holes", "picks", [at, most, way])
	if not is_instance_valid(arena.level) or waits(picks.bind(at, most, way)):
		return 0
	var here: Vector3 = at - Vector3.UP * arena.level.global_position.y
	var cells: Array[Vector2i] = []
	var found := PackedVector2Array() # how far, and which block
	for far: float in [0.32, 0.65]: # mostly there are enough blocks close by
		cells.clear()
		found.clear()
		var low := cell_at(here - Vector3(far, 0, far))
		var high := cell_at(here + Vector3(far, 0, far))
		for x in range(low.x, high.x + 1):
			for z in range(low.y, high.y + 1):
				if kind(Vector2i(x, z)):
					cells.append(Vector2i(x, z))
					lists(cells, here, far, found)
		if found.size() >= most:
			break
	found.sort()
	var out := 0
	for k in mini(most, found.size()):
		var i := int(found[k].y)
		var cell := cells[i >> 10]
		if cell not in gone and not opens(cell):
			continue
		breaks_out(cell, i & 1023)
		unsettled[cell] = way
		stirred.erase(cell)
		out += 1
	if out:
		arena.sounds.chips(at, out, kind(cells[int(found[0].y) >> 10]) == "c")
		shows_soon()
	return out

# The blocks of the last cell that are still there and near enough.
func lists(cells: Array[Vector2i], here: Vector3, far: float, found: PackedVector2Array) -> void:
	var cell := cells[-1]
	var corner: Vector3 = Vector3(cell.x, 0, cell.y) * Arena.CELL
	var from := Vector3i(((here - corner - Vector3.ONE * far) / SIZE).floor()).clamp(Vector3i.ZERO, N - Vector3i.ONE)
	var to := Vector3i(((here - corner + Vector3.ONE * far) / SIZE).floor()).clamp(Vector3i.ZERO, N - Vector3i.ONE)
	var high := top(cell)
	var been: PackedByteArray = gone.get(cell, air(cell))
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			for z in range(from.z, to.z + 1):
				var i := x + N.x * (y + N.y * z)
				if y * SIZE >= high or been[i]:
					continue
				var off := (corner + (Vector3(x, y, z) + Vector3.ONE / 2) * SIZE).distance_to(here)
				if off < far + SIZE / 2:
					found.append(Vector2(off * (0.8 + 0.4 * rough(cell, Vector3i(x, y, z))), (cells.size() - 1 << 10) + i))

# Between 0 and 1, the same for a block on every machine, so that no hole is round.
static func rough(cell: Vector2i, block: Vector3i) -> float:
	return float(hash(block + Vector3i(cell.x, 0, cell.y) * 16) & 255) / 255.0

func carves(cell: Vector2i, here: Vector3, big: float) -> int:
	var corner: Vector3 = Vector3(cell.x, 0, cell.y) * Arena.CELL
	var from := Vector3i(((here - corner - Vector3.ONE * big * 1.2) / SIZE).floor()).clamp(Vector3i.ZERO, N - Vector3i.ONE)
	var to := Vector3i(((here - corner + Vector3.ONE * big * 1.2) / SIZE).floor()).clamp(Vector3i.ZERO, N - Vector3i.ONE)
	var been: PackedByteArray = gone.get(cell, air(cell))
	var out := 0
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			for z in range(from.z, to.z + 1):
				var block := Vector3i(x, y, z)
				var far := (corner + (Vector3(block) + Vector3.ONE / 2) * SIZE).distance_to(here)
				if far > big * (0.75 + 0.45 * rough(cell, block)) and far > SIZE * 0.72:
					continue
				if y * SIZE >= top(cell):
					continue
				var i := x + N.x * (y + N.y * z)
				if been[i]:
					continue
				if cell not in gone and not opens(cell):
					return 0
				breaks_out(cell, i)
				out += 1
	return out

func breaks_out(cell: Vector2i, i: int) -> void:
	takes(cell, i)
	lumps[cell][lump_of(Vector3i(i % N.x, i / N.x % N.y, i / (N.x * N.y)))] -= 1

func takes(cell: Vector2i, i: int) -> void:
	gone[cell][i] = 1
	if arena.coop: # one after the other, so that the others mostly have nothing to add
		compares[cell] = Engine.get_physics_frames() + CALM + arena.coop.net.me * 20
	bits[cell][i >> 1 & 3 | i >> 4 << 2 & 28 | i >> 8 << 5] &= ~(1 << bit_of(i))
	marks(cell, i, Color.WHITE)
	var corner := Vector3(i % N.x, i / N.x % N.y, i / (N.x * N.y))
	if cell not in reach or not reach[cell].has_point(corner + Vector3.ONE / 2):
		var block := AABB(corner, Vector3.ONE)
		reach[cell] = reach.get(cell, block).merge(block)
		wider[cell] = true

# A sill is a little higher than the wall below. What reaches into the air over a block or under a block goes with that block: else the top of a sill hung over nothing like a shelf (the user, 2026-12-31).
func marks(cell: Vector2i, i: int, as_: Color) -> void:
	blocks.set_pixelv(dot(cell, i), as_)
	for to: int in [N.x, -N.x]:
		if clampi(i / N.x % N.y + signi(to), 0, N.y - 1) != i / N.x % N.y and gone[cell][i + to] == 2:
			blocks.set_pixelv(dot(cell, i + to), as_)

# Flesh grows together again (bowels.gd): one block is back.
func mends(cell: Vector2i, i: int) -> void:
	var l := lump_of(Vector3i(i % N.x, i / N.x % N.y, i / (N.x * N.y)))
	gone[cell][i] = 0
	lumps[cell][l] += 1
	bits[cell][l] |= 1 << bit_of(i)
	marks(cell, i, Color.BLACK)
	firm.erase(cell)
	solid(cell)
	bores(cell)
	shows_soon()

func boxes_of(cell: Vector2i) -> Array:
	return arena.level.get_meta({"#": "walls", "c": "crates"}.get(arena.map.get(cell) if cell not in through else "#", "frames"), {}).get(cell, [])

# Whether the block of that cell nearest to this place is gone.
func is_gone(cell: Vector2i, at: Vector3) -> bool:
	if cell not in gone:
		return false
	return gone[cell][number_of(cell, at - Vector3.UP * arena.level.global_position.y)] == 1

# Which of the cell's blocks is nearest to there, over the floor.
static func number_of(cell: Vector2i, here: Vector3) -> int:
	var block := Vector3i(((here - Vector3(cell.x, 0, cell.y) * Arena.CELL) / SIZE).floor()).clamp(Vector3i.ZERO, N - Vector3i.ONE)
	return block.x + N.x * (block.y + N.y * block.z)

func top(cell: Vector2i) -> float:
	return Arena.CRATE_H if arena.map.get(cell) == "c" else Arena.WALL_H

# The first hit.
func opens(cell: Vector2i) -> bool:
	if slot.size() >= SLOTS or not arena.level.has_meta("dressed"):
		return false
	gone[cell] = air(cell).duplicate()
	lumps[cell] = whole(cell).duplicate()
	bits[cell] = whole_bits(cell).duplicate()
	slot[cell] = slot.size()
	plan.set_pixel(posmod(cell.x, 64), posmod(cell.y, 64), Color8(slot[cell] + 2, 0, 0))
	uncut[cell] = boxes_of(cell).duplicate()
	reach.erase(cell)
	return true

# Around everything that is gone in that cell, and a block further. What sticks out of the cell goes with the nearest block (`block_at` in paint.gd).
func hollow(cell: Vector2i) -> AABB:
	var from: Vector3 = reach[cell].position - Vector3.ONE
	var to: Vector3 = reach[cell].end + Vector3.ONE
	for k in 3:
		from[k] = from[k] if from[k] >= 0 else -8.0
		to[k] = to[k] if to[k] <= N[k] else N[k] + 8.0
	return AABB(Vector3(cell.x, 0, cell.y) * Arena.CELL + from * SIZE, (to - from) * SIZE)

# The boxes that the hole has reached, or all boxes if the cell burns, are drawn apart from now on.
func cuts(cell: Vector2i, all := false) -> void:
	var left := []
	for b: Array in uncut[cell]:
		if all or (b[0] * AABB(-b[1] / 2, b[1])).intersects(hollow(cell)):
			hides(b)
			var use: Array = Arena.ink(b[2])
			draws(use[0], [b[0].scaled_local(b[1]), use[1], cell])
			draws(null, [b[0].scaled_local(b[1]), use[1] * use[0].albedo_color, cell])
		else:
			left.append(b)
	uncut[cell] = left
	for i: int in insides.get(cell, []):
		puts(null, i)

static func hides(b: Array) -> void:
	if b.size() > 3: # else the box hasn't been drawn yet
		b[3].set_instance_transform(b[4], Transform3D(Basis.from_scale(Vector3.ZERO), b[0].origin))

func hold() -> Node3D:
	if not holder:
		holder = Node3D.new()
		holder.name = "holed"
		root.add_child(holder)
	return holder

func draws(mat: Arena.Paint, box: Array) -> void:
	if mat not in drawn:
		var copies := Arena.many_of(Arena.box_mesh(Vector3.ONE), 32, "colors custom", 0)
		var look := mat.holed() if mat else Arena.Paint.hollow()
		look.set_shader_parameter("gone", blocks_shown)
		look.set_shader_parameter("slots", plan_shown)
		look.set_shader_parameter("ground", root.global_position.y)
		if not mat:
			look.set_shader_parameter("living", float(root.has_node("bowels")))
		drawn[mat] = {copies = copies, look = look, all = []}
		hold().add_child(Arena.drawn(copies, look))
	var d: Dictionary = drawn[mat]
	d.all.append(box)
	if not mat:
		insides.get_or_add(box[2], []).append(d.all.size() - 1)
	if d.all.size() > d.copies.instance_count:
		d.copies.instance_count *= 2
		for i in d.all.size():
			puts(mat, i)
	else:
		puts(mat, d.all.size() - 1)
	d.copies.visible_instance_count = d.all.size()

func puts(mat: Arena.Paint, i: int) -> void:
	var d: Dictionary = drawn[mat]
	var at: Transform3D = d.all[i][0]
	var cell: Vector2i = d.all[i][2]
	if not mat: # only as much of the box as the hole has reached
		var part := AABB()
		if cell in reach and not at.basis.get_scale().is_zero_approx():
			part = (at.affine_inverse() * hollow(cell)).intersection(AABB(-Vector3.ONE / 2, Vector3.ONE))
		at = at * Transform3D(Basis.from_scale(part.size), part.get_center())
	var middle: Vector3 = arena.cell_center(cell.x, cell.y)
	d.copies.set_instance_transform(i, at)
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
	takes(cell, i)
	var l := lump_of(Vector3i(i % N.x, i / N.x % N.y, i / (N.x * N.y)))
	lumps[cell][l] -= 1
	if lumps[cell][l] == 1:
		unsettled[cell] = Vector3.ZERO
		stirred.erase(cell)
	return lumps[cell][l] == 1

func singes(cell: Vector2i, i: int, much: float) -> void:
	if not gone[cell][i]:
		blocks.set_pixelv(dot(cell, i), Color(0, much, 0))

# --- What is solid ---

# How many blocks a lump has in a whole cell: a crate ends in the middle of a lump.
func in_lump(cell: Vector2i, i: int) -> int:
	return clampi(ceili((top(cell) - i / ROUGH.x % ROUGH.y * 0.5) / SIZE), 0, 2) * 4

# All lumps of a whole wall or a whole crate.
static var wholes := {}
func whole(cell: Vector2i) -> PackedByteArray:
	if cell in full_of:
		return full_of[cell]
	if is_frame(cell) or has_window(cell):
		var some := PackedByteArray()
		some.resize(ROUGH.x * ROUGH.y * ROUGH.z)
		var none := air(cell)
		for i in none.size():
			some[lump_of(Vector3i(i % N.x, i / N.x % N.y, i / (N.x * N.y)))] += int(none[i] == 0)
		full_of[cell] = some
		return some
	var high := top(cell)
	if high not in wholes:
		var all := PackedByteArray()
		all.resize(ROUGH.x * ROUGH.y * ROUGH.z)
		for i in all.size():
			all[i] = in_lump(cell, i)
		wholes[high] = all
	return wholes[high]

# Which bit of a lump a block is: 1 for left or right, 2 for low or high, 4 for the front or the back half.
static func bit_of(i: int) -> int:
	return i & 1 | i >> 3 << 1 & 2 | i >> 7 << 2 & 4

# The bits of all lumps of a whole wall, a whole crate or a whole frame.
func whole_bits(cell: Vector2i) -> PackedByteArray:
	var key: Variant = cell if is_frame(cell) or has_window(cell) else top(cell)
	if key not in full_bits:
		var all := PackedByteArray()
		all.resize(ROUGH.x * ROUGH.y * ROUGH.z)
		var none := air(cell)
		for i in none.size():
			if not none[i] and (i >> 3 & 15) * SIZE < top(cell):
				all[lump_of(Vector3i(i & 7, i >> 3 & 15, i >> 7))] |= 1 << bit_of(i)
		full_bits[key] = all
	return full_bits[key]

# For each lump: the lumps beside in six ways (left, right, up, down, forward, back, or -1), and which sides of the cell the lump is at (1 left, 2 right, 4 up on the map, 8 down on the map, 16 on the floor).
static var beside := PackedInt32Array()
static var sides := PackedInt32Array()
static var edges: Array[PackedInt32Array] = [[], [], [], []] # which lumps are at each of the four sides
static var across: Array[PackedByteArray] = [] # for each of the six ways and each set of blocks in a lump: which blocks of the lump beside touch the set
static var next_to := PackedByteArray() # for each set of blocks in a lump: which blocks of the same lump touch the set
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN] # in this order
const ACROSS_TO := [3, -3, 96, -96] # from a lump at that side to the lump beside, in the next cell
const OUT := [0, 1, 4, 5] # which of the six ways leads out of the cell at that side
const LOW := 51 # the four lower blocks of a lump
static func learns() -> void:
	for i in ROUGH.x * ROUGH.y * ROUGH.z:
		var at := Vector3i(i % ROUGH.x, i / ROUGH.x % ROUGH.y, i / (ROUGH.x * ROUGH.y))
		for to: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]:
			beside.append(index(at + to) if at + to == (at + to).clamp(Vector3i.ZERO, ROUGH - Vector3i.ONE) else -1)
		sides.append(int(at.x == 0) | int(at.x == ROUGH.x - 1) << 1 | int(at.z == 0) << 2 | int(at.z == ROUGH.z - 1) << 3 | int(at.y == 0) << 4)
		for k in 4:
			if sides[i] >> k & 1:
				edges[k].append(i)
	for way in 6: # 85: the left blocks, 170: the right, 204: the high, 51: the low, 15: the front, 240: the back
		across.append(PackedByteArray(range(256).map(func(b: int) -> int: return [(b & 85) << 1, (b & 170) >> 1, (b & 204) >> 2, (b & 51) << 2, (b & 15) << 4, (b & 240) >> 4][way])))
	for b in 256:
		next_to.append(across.reduce(func(all: int, to: PackedByteArray) -> int: return all | to[b], 0))

# From some blocks of a lump (`on`) to all blocks of the lump that hang together with the first blocks.
static func grows(on: int, there: int) -> int:
	while true:
		var more := on | next_to[on] & there
		if more == on:
			break
		on = more
	return on

static func lump_of(block: Vector3i) -> int:
	return (block.x >> 1) + ROUGH.x * ((block.y >> 1) + ROUGH.y * (block.z >> 1))

# One cell in each step: whatever no longer hangs on anything falls, a cell that has lost too much comes down, and the rest gets new shapes.
func step() -> void:
	if not is_instance_valid(arena.level):
		return
	if (was or later) and arena.level.has_meta("dressed"):
		catches_up()
	if unsettled.is_empty():
		return
	var cell: Vector2i = unsettled.keys()[0]
	var way: Vector3 = unsettled[cell] if unsettled[cell] else Vector3.UP * 0.2 # fire pushes nowhere, and no way at all means long ago
	unsettled.erase(cell)
	var what := kind(cell)
	if not what or cell not in lumps and not opens(cell):
		return
	var fell := drops(cell, way)
	if stirred.erase(cell) and not fell and (what != "D" or rests_on_both(cell)): # everything still holds
		return
	if fell:
		shows()
	arena.clings.lets_go(cell, way, false)
	if what in ["D", "W"]:
		if what == "D" and share(cell, 0, 24) < 0.7: # the door hangs on the posts
			arena.shell.break_door(cell, way, false)
		if share(cell, 24 if what == "D" else 0, 32) > 1 - FALLS and (what == "W" or rests_on_both(cell)):
			solid(cell)
		else:
			falls(cell, way)
		return
	var low := 0
	var most := 0
	var left: PackedByteArray = lumps[cell]
	var full_ := whole(cell)
	for z in ROUGH.z:
		for i in range(index(Vector3i(0, 0, z)), index(Vector3i(0, 4, z))): # the lower two metres
			low += left[i]
			most += full_[i]
	if cell in through: # only beside a wall that stands on the floor, or two pieces overhead would hold each other in the air
		if left.count(0) > left.size() * 0.9 or not SIDES.any(func(to: Vector2i) -> bool: return kind(cell + to) == "#" and cell + to not in through):
			falls(cell, way)
		else:
			solid(cell)
	elif low < most * (1 - FALLS) and arena.map[cell] == "c":
		arena.smash(cell, way)
	elif low < most * (1 - FALLS) and may_fall(cell):
		falls(cell, way)
	else:
		solid(cell)
		bores(cell)

# How much of a frame is left, from one lump to another: in a doorway the lintel begins at lump 24, and the thin posts are below.
func share(cell: Vector2i, from: int, to: int) -> float:
	var there: PackedByteArray = lumps[cell]
	var full_ := whole(cell)
	var left := 0
	var most := 0
	for i in 64:
		if i & 31 >= from and i & 31 < to:
			left += there[i]
			most += full_[i]
	return left / maxf(most, 1)

# A lintel over a door lies on both walls. Held by one wall alone the lintel would stick out into the air.
func rests_on_both(cell: Vector2i) -> bool:
	var there: PackedByteArray = bits[cell]
	var on := 0
	for k in 4:
		var by := leans(cell, SIDES[k], "D")
		for i in range(24, 128) if by else []:
			if i & 31 >= 24 and sides[i] >> k & 1 and across[OUT[k]][there[i]] & by[i + ACROSS_TO[k]]:
				on += 1
				break
	return on > 1

# Is there a way through for an enemy on both hands (burrow.gd)?
func bores(cell: Vector2i) -> void:
	tunnels.erase(cell)
	if arena.map[cell] != "#" or has_window(cell) and arena.shell and not arena.shell.saints[cell].broken: # through glass goes nobody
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

# Whatever holds on to nothing falls, block by block: a wall stands on the floor, and any block holds on to the blocks that the block touches, also in the walls next to the cell. True if any fell.
# In a frame nothing hangs: a doorway holds on to the walls on both sides (`rests_on_both`), and a window's posts stand on the parapet and carry the lintel. A piece of lintel without a post
# holds on to the pieces beside. So a lintel falls when nothing is left underneath (issue 61).
func drops(cell: Vector2i, way: Vector3) -> bool:
	if across.is_empty():
		learns()
	var left: PackedByteArray = lumps[cell]
	var full_ := whole(cell)
	var there: PackedByteArray = bits[cell].duplicate()
	var what := kind(cell)
	var frame := what in ["D", "W"]
	var by := []
	for to in SIDES:
		by.append(leans(cell, to, what))
	var holds := PackedByteArray() # which blocks of each lump hold on to something
	holds.resize(there.size())
	var queue := PackedInt32Array()
	for i in there.size():
		if left[i] * 4 <= full_[i]: # too little to stay
			there[i] = 0
			continue
		var side := sides[i]
		var on := there[i] & LOW if side & 16 and what != "D" or what == "W" and is_foot(full_, i) else 0
		if side & 15:
			for k in 4:
				if side >> k & 1 and by[k]:
					on |= across[OUT[k] ^ 1][by[k][i + ACROSS_TO[k]]] & there[i]
		if on:
			holds[i] = grows(on, there[i])
			queue.append(i)
	while queue:
		var at := queue[-1]
		queue.resize(queue.size() - 1)
		for k in 6:
			var next := beside[at * 6 + k]
			if next < 0 or holds[next] == there[next] or frame and k == 3:
				continue
			var more := across[k][holds[at]] & there[next] & ~holds[next]
			if more:
				holds[next] = grows(holds[next] | more, there[next])
				queue.append(next)
	var fell := 0
	for i in holds.size():
		var off: int = bits[cell][i] & ~holds[i]
		if not off:
			continue
		var at := Vector3i(i % ROUGH.x, i / ROUGH.x % ROUGH.y, i / (ROUGH.x * ROUGH.y))
		for k in 8:
			if off >> k & 1:
				var block := at * 2 + Vector3i(k & 1, k >> 1 & 1, k >> 2)
				breaks_out(cell, block.x + N.x * (block.y + N.y * block.z))
		if fell < 5:
			lump(cell, (Vector3(at) + Vector3.ONE / 2) * 0.5, 0.42 if not holds[i] else 0.24, way)
		fell += 1
	if fell and way:
		arena.play("wood_bite" if what == "c" else "blocks_drop", arena.cell_center(cell.x, cell.y) + Vector3.UP * (arena.level.global_position.y + 1), randf_range(0.77, 1.04), clampf(fell - 4, -3, 4))
	stirs(cell, way, rims(holds))
	return fell > 0

# The blocks at each of the four sides of the cell.
static func rims(there: PackedByteArray) -> Array[PackedByteArray]:
	var all: Array[PackedByteArray] = []
	for k in 4:
		var rim := PackedByteArray()
		for i in edges[k]:
			rim.append(across[OUT[k]][there[i]])
		all.append(rim)
	return all

# What held on to that cell has to be looked at again, where the side of the cell has changed.
func stirs(cell: Vector2i, way: Vector3, rim: Array[PackedByteArray] = []) -> void:
	for k in 4:
		var to := SIDES[k]
		if (cell + to in lumps and kind(cell + to) == "#" or is_frame(cell + to)) and cell + to not in unsettled:
			if rim and rim[k] == (firm[cell][k] if cell in firm else rims(whole_bits(cell))[k]):
				continue
			unsettled[cell + to] = way
			stirred[cell + to] = true
	if rim:
		firm[cell] = rim

# Where a window's post begins, on the parapet.
static func is_foot(full_: PackedByteArray, i: int) -> bool:
	return i / ROUGH.x % ROUGH.y == 2 and full_[i] > 0 and not full_[i - ROUGH.x]

func has_foot(cell: Vector2i) -> bool:
	if cell not in feet:
		var full_ := whole(cell)
		feet[cell] = range(full_.size()).any(func(i: int) -> bool: return full_[i] > 0 and (is_foot(full_, i) or i / ROUGH.x % ROUGH.y == 0))
	return feet[cell]

# What the cell can hold on to there: the bits of the cell beside, or nothing.
func leans(cell: Vector2i, to: Vector2i, what: String) -> PackedByteArray:
	var other := cell + to
	var there := kind(other)
	if there == "#" and other not in through or there == "W" and what == "W" and not has_foot(cell) and has_foot(other):
		return bits.get(other, whole_bits(other))
	return PackedByteArray()

static func index(at: Vector3i) -> int:
	return at.x + ROUGH.x * (at.y + ROUGH.y * at.z)

# Boxes around the lumps that are left, as few as a simple rule finds: along, then up, then deep.
func solid(cell: Vector2i) -> void:
	var there := PackedByteArray()
	var left: PackedByteArray = lumps[cell]
	var most := whole(cell)
	var frame := is_frame(cell)
	var thick := boxes_of(cell).filter(Shell.is_thick) if frame else []
	there.resize(left.size())
	for i in there.size():
		there[i] = int(left[i] * 2 >= maxi(most[i], 1) or frame and left[i] * 4 > most[i]) # a post is thin, so a lump of a post is solid as long as the lump holds anything up (`drops`)
	if has_window(cell): # the opening stays as wide and as high as in a whole wall (SOLID_ROUND in shell.gd). The stones of the arch filled the lumps, and nobody fitted through a damaged window
		var along_z: bool = arena.level.get_meta("saints")[cell].out.x != 0
		for i in there.size():
			var l := Vector3i(i % ROUGH.x, i / ROUGH.x % ROUGH.y, i / (ROUGH.x * ROUGH.y))
			if (l.z if along_z else l.x) in [1, 2] and l.y > 1 and l.y < 6:
				there[i] = 0
	if cell in stood and stood[cell] == there or cell not in stood and there.count(1) == most.size() - most.count(0): # most shots take some blocks, but not half a lump
		return
	stood[cell] = there.duplicate()
	parts(cell)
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
				var room := AABB(Vector3(cell.x, 0, cell.y) * Arena.CELL + Vector3(x, y, z) * 0.5, Vector3(big.x * 0.5, minf(big.y * 0.5, top(cell) - y * 0.5), big.z * 0.5))
				if frame: # a post is thinner than a lump
					room.size.y += Shell.THICK * float(y + big.y == ROUGH.y) # and a lintel ends a little over the cell
					for b: Array in thick:
						out.append(room.intersection(AABB(b[0].origin - b[1] / 2, b[1])))
				else:
					out.append(room)
	out = out.filter(func(room: AABB) -> bool: return room.size[room.size.min_axis_index()] > 0.02).map(func(room: AABB) -> CollisionShape3D:
		var shape := Arena.box_shape(room.size, room.get_center())
		return shape)
	stands(cell, out)

func stands(cell: Vector2i, all: Array) -> void:
	if cell in bodies:
		bodies[cell].queue_free()
	var body := StaticBody3D.new()
	body.collision_layer = Arena.WORLD
	for s: CollisionShape3D in all:
		body.add_child(s)
	(hold() if not is_frame(cell) else arena.level).add_child(body) # flying blood knows the blocks of walls and crates, and of anything else only what is solid (clots.gd)
	bodies[cell] = body
	if is_frame(cell):
		arena.clots.soon()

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

# Whether a shape of the whole floor is a piece of wall or a crate.
static func is_wall(s: CollisionShape3D) -> bool:
	return s.shape is BoxShape3D and [Arena.WALL_H, Arena.CRATE_H].any(func(high: float) -> bool: return is_equal_approx(s.shape.size.y, high) and is_equal_approx(s.position.y, high / 2))

# The mason makes one shape for many cells of wall. From the first hole on each cell of that piece of wall has a separate body, and a crate too.
func parts(cell: Vector2i) -> void:
	if cell in bodies:
		return
	if is_frame(cell) or cell in arena.level.get_meta("saints", {}): # also once the wall is gone from the map
		bodies[cell] = arena.level.get_meta("frame_bodies")[cell]
		return
	var high := Arena.CRATE_H if arena.map[cell] == "c" else Arena.WALL_H
	for s: CollisionShape3D in arena.level.get_node("solid%d" % Arena.WORLD).get_children():
		if s.disabled or not s.shape is BoxShape3D or not is_equal_approx(s.shape.size.y, high) or not is_equal_approx(s.position.y, high / 2):
			continue
		var from := Vector2i(((Vector2(s.position.x, s.position.z) - Vector2(s.shape.size.x, s.shape.size.z) / 2) / Arena.CELL).round())
		var many := Vector2i((Vector2(s.shape.size.x, s.shape.size.z) / Arena.CELL).round())
		if not Rect2i(from, many).has_point(cell):
			continue
		s.disabled = true
		for x in many.x:
			for z in many.y:
				var one := Arena.box_shape(Vector3(Arena.CELL, high, Arena.CELL), Vector3((from.x + x + 0.5) * Arena.CELL, high / 2, (from.y + z + 0.5) * Arena.CELL))
				stands(from + Vector2i(x, z), [one])
		return

# --- The worm goes through (worm.gd) ---

# Takes everything out of a wall within the worm's reach: straight sides, and round overhead. spots: places on the way of the worm. walks: whether the way for everybody leads through the cell.
func pierces(cell: Vector2i, spots: Array[Vector3], way: Vector3, walks: bool) -> void:
	if cell not in gone and not opens(cell):
		return
	var took := 0
	for k in N.x * N.z:
		var x := k % N.x
		var z := k / N.x
		var at := Vector2(cell.x * Arena.CELL + (x + 0.5) * SIZE, cell.y * Arena.CELL + (z + 0.5) * SIZE)
		var far := INF
		for p in spots:
			far = minf(far, at.distance_squared_to(Vector2(p.x, p.z)))
		for y in N.y:
			var high := maxf((y + 0.5) * SIZE - WORM.middle, 0)
			var reach := WORM.wide + 0.32 * rough(cell, Vector3i(x, y, z))
			if far + high * high > reach * reach:
				break
			var i := x + N.x * (y + N.y * z)
			if not gone[cell][i]:
				breaks_out(cell, i)
				took += 1
	if walks:
		walks_through(cell)
	if took:
		unsettled[cell] = way
		stirred.erase(cell)
		shows_soon()

func walks_through(cell: Vector2i) -> void:
	through[cell] = true
	arena.map[cell] = "."
	arena.grid.set_point_solid(cell, false)

# --- A wall comes down ---

# Not beside the stairs and not behind a shop: nobody may be cut off, and nothing may hang in the air. A frame may always fall: no way depends on a frame.
func may_fall(cell: Vector2i) -> bool:
	return is_frame(cell) or not Arena.Floors.near_stairs(cell) and not Arena.Floors.WAYS.any(func(way: Vector2i) -> bool: return cell + way in arena.level.get_meta("taken", {}))

# A friend says so, unless the same hits have done the same here already.
func falls_too(cell: Vector2i, way: Vector3) -> void:
	if kind(cell) not in ["", "c"]:
		falls(cell, way)

func falls(cell: Vector2i, way: Vector3) -> void:
	if kind(cell) == "#" and waits(falls_too.bind(cell, way)): # doors and windows are drawn already
		return
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("fell", [arena.wave, cell, way])
	var boxes := boxes_of(cell)
	var what := kind(cell)
	if cell not in slot: # the wall came down in one go
		opens(cell)
	if what != "W":
		arena.map[cell] = "."
		arena.grid.set_point_solid(cell, false)
		if arena.rig:
			arena.rig.open(cell)
	tunnels.erase(cell)
	through.erase(cell)
	clears(cell, way)
	var middle: Vector3 = arena.cell_center(cell.x, cell.y)
	var ground: float = arena.level.global_position.y
	boxes.map(hides)
	if what != "#":
		frames().erase(cell)
		fallen[cell] = true
		arena.shell.loses(cell, way)
	elif arena.shell and cell in arena.shell.saints:
		arena.shell.loses(cell, way)
	if what != "W": # there's no floor under a window
		var lies: Array = Arena.Memory.rubble(boxes, middle, 12)
		arena.batch(arena.level, lies)
		arena.level.get_meta("litter", {}).get_or_add(cell, []).append_array(lies)
	if not way: # the wall came down long ago
		return
	var around := AABB(middle + Vector3(-1, 0, -1), Vector3(2, Arena.WALL_H, 2))
	if what != "#":
		around = boxes.map(func(b: Array) -> AABB: return AABB(b[0].origin - b[1] / 2, b[1])).reduce(func(all: AABB, b: AABB) -> AABB: return all.merge(b))
		boxes = chunks(boxes)
	arena.breaks.crumble(boxes, middle + Vector3.UP, way, ground, arena.blaze.dark(cell))
	arena.play("wall_sinks", middle + Vector3.UP * (ground + 1))
	around.position.y += ground
	arena.breaks.let_fall(around, way)
	for k in 3:
		var dust = arena.burst(middle + Vector3.UP * (ground + 0.6 + k), Color("6a645a"), 16, 0.5)
		dust.smoke = true
		dust.rough = true
		dust.life = 2.2
		dust.slowest = 0.5
		dust.fastest = 3.5
		dust.damping = 2.5
	stirs(cell, way) # what hung on this cell may fall as well

# A lintel breaks in the middle, and a post too.
static func chunks(boxes: Array) -> Array:
	var out := []
	for b: Array in boxes:
		var long: int = b[1].max_axis_index()
		var many := maxi(roundi(b[1][long] / 0.7), 1)
		for k in many:
			var part := [b[0], b[1], b[2]]
			part[1][long] /= many
			part[0] = b[0].translated(Vector3.ZERO)
			part[0].origin[long] += (k + 0.5 - many / 2.0) * part[1][long]
			out.append(part)
	return out

# Nothing is left of that cell.
func clears(cell: Vector2i, way := Vector3.UP) -> void:
	arena.clings.lets_go(cell, way)
	arena.bounce.due = 0.0 # the lamps behind light the room at once
	if arena.map.get(cell) != "c":
		parts(cell)
	if cell in bodies:
		bodies[cell].collision_layer = 0 # at once, or blood that lands in this step still finds a wall
		bodies[cell].queue_free()
	bodies.erase(cell)
	stood.erase(cell)
	unsettled.erase(cell)
	plan.set_pixel(posmod(cell.x, 64), posmod(cell.y, 64), Color8(0, 0, 0))
	if cell not in slot:
		shows_soon() # the blood on a crate falls at once
		return
	shows()
	for mat: Arena.Paint in drawn:
		for i in drawn[mat].all.size():
			if drawn[mat].all[i][2] == cell:
				drawn[mat].all[i][0] = Transform3D(Basis.from_scale(Vector3.ZERO), drawn[mat].all[i][0].origin)
				puts(mat, i)

# A lump of the wall flies off. at: where in the cell.
func lump(cell: Vector2i, at: Vector3, big: float, way: Vector3) -> void:
	var boxes := boxes_of(cell)
	var color: Color = Arena.ink(boxes[0][2])[1] if boxes else Color("4d5049")
	var size := Vector3(big, big, big) * randf_range(0.6, 1.0)
	var look: Material = Arena.matte((color * randf_range(0.6, 0.95) * arena.blaze.dark(cell)).clamp())
	var from: Vector3 = Vector3(cell.x, 0, cell.y) * Arena.CELL + at + Vector3.UP * arena.level.global_position.y
	arena.gib_body(Arena.mesh_box(size, look), Transform3D(Basis(Vector3(randf(), randf(), randf()).normalized(), randf() * TAU), from), AABB(-size / 2, size), way * randf_range(1, 5) + Vector3(randfn(0, 1), randf_range(0.5, 2.5), randfn(0, 1)), look)

# --- Friends, and floors the player comes back to ---

# Something heavy meets a wall or a crate: a fist, a body, a slug of lightning. big: how far the hole reaches.
func shot(at: Vector3, big: float, way: Vector3) -> void:
	if arena.upstairs(at): # the next floor, from the stairs
		arena.up_there("holes", "shot", [at, big, way])
		return
	if waits(shot.bind(at, big, way)):
		return
	arena.blaze.knocks(at)
	if hits(at, big, way) and arena.coop and not arena.quiet:
		arena.coop.net.tell("hole", [arena.wave, at, big, way, 0])

# How many blocks a bullet takes out of a wall that hurts an enemy so much. A pistol's bullet takes one, and a wall comes down after some 230 blocks.
static func bite(damage: float) -> float:
	return sqrt(damage / 35.0)

# A bullet meets a wall or a crate, and takes so many blocks. Every bullet raises dust and chips, also a bullet that leaves all blocks in place.
func bullet(at: Vector3, much: float, way: Vector3) -> void:
	if arena.upstairs(at): # the next floor, from the stairs
		arena.up_there("holes", "bullet", [at, much, way])
		return
	if at.y > arena.level.global_position.y + Arena.FLOOR_H or waits(bullet.bind(at, much, way)): # what hangs over the player (slab.gd)
		return
	arena.blaze.knocks(at)
	var here: Vector3 = at - Vector3.UP * arena.level.global_position.y
	var cell := cell_at(here)
	if not kind(cell) or is_frame(cell) and air(cell)[number_of(cell, here)]: # the leaf of the door, or the parapet
		return
	owed += much * soft(cell)
	var most := int(owed)
	owed -= most
	var out := picks(at, most, way) if most else 0
	if out and arena.coop and not arena.quiet:
		arena.coop.net.tell("hole", [arena.wave, at, 0.0, way, most])
	chips(cell, at, way, out)

# What flies out of the wall where a bullet hits.
func chips(cell: Vector2i, at: Vector3, way: Vector3, out: int) -> void:
	if arena.bowels: # flesh bleeds, and gives no dust
		return
	var now := Engine.get_physics_frames()
	dusty = dusty + 1 if dusty_at == now else 1
	dusty_at = now
	if dusty > 4: # a shotgun has up to fourteen pellets
		return
	var boxes := boxes_of(cell)
	var color: Color = (Arena.ink(boxes[0][2])[1] if boxes else Color("4d5049")) * arena.blaze.dark(cell)
	for big: bool in [false, true]:
		var bits: Arena.Bits.Burst = arena.burst(at - way * 0.12, (color * randf_range(0.7, 1.1)).clamp(), 3 + mini(out, 5) * 2 if big else 9, randf_range(0.09, 0.15) if big else 0.045)
		bits.shine = 0.0
		bits.direction = -way + Vector3.UP * 0.5
		bits.spread = 48
		bits.slowest = 0.8
		bits.fastest = 5.5 if big else 7.5
		bits.life = 1.2
		bits.smallest = 0.4
	var dust: Arena.Bits.Burst = arena.burst(at - way * 0.2, Color("8a8278").lerp(color, 0.4), 3 if out else 2, 0.26)
	dust.smoke = true
	dust.rough = true
	dust.life = 0.9
	dust.direction = -way
	dust.spread = 40
	dust.slowest = 0.4
	dust.fastest = 2.6
	dust.damping = 3.0
	dust.gravity = 0.3

# An explosion on the floor tears a cell of the floor out, if nobody needs that cell (wreck.gd).
func tears(at: Vector3, reach: float) -> void:
	if arena.upstairs(at): # the next floor, from the stairs
		arena.up_there("holes", "tears", [at, reach])
		return
	if reach < 3.5 or arena.quiet or arena.boss_due or arena.crane or at.y - arena.level.global_position.y > 1.6 or arena.is_dark():
		return
	var cell: Vector2i = arena.cell_of(at)
	if Wreck.list(arena).size() < pits and Wreck.can_tear(arena, cell):
		pit(at)
		if arena.coop:
			arena.coop.net.tell("torn", [arena.wave, at])

func pit(at: Vector3) -> void:
	if arena.upstairs(at): # the next floor, from the stairs
		arena.up_there("holes", "pit", [at])
		return
	var stone: Node3D = Wreck.hole(arena, at)
	if stone:
		var down: Tween = stone.create_tween()
		down.tween_property(stone, "position:y", stone.position.y - 60, 3.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		down.parallel().tween_property(stone, "rotation", Vector3(randfn(0, 2), randfn(0, 2), randfn(0, 2)), 3.4)
		down.tween_callback(stone.queue_free)
		arena.play("floor_void", at)

# Everything that is broken on the floor: [crates, holes, glass and doors, what was torn out of the floor and the parapet]. For a friend who comes later, and for the next floor
# when the player falls down before the player has been up there (`keeps_upper` in arena.gd).
func all_broken() -> Array:
	var whole_: Dictionary = Arena.Floors.generate(arena.tower_seed, maxi(arena.wave, 1))
	return [whole_.keys().filter(func(at: Vector2i) -> bool: return whole_[at] == "c" and arena.map.get(at) == "."), about(), arena.shell.broken() if arena.shell else [], Wreck.list(arena).slice(0, 60)]

func breaks_again(all: Variant) -> void:
	if not all is Array or all.size() != 4 or not all[0] is Array or not all[1] is PackedByteArray or not all[2] is Array or not all[3] is Array:
		return
	var quiet: bool = arena.quiet
	arena.quiet = true
	for at: Variant in all[0]:
		if at is Vector2i:
			arena.smash(at, Vector3.UP)
	if all[1].size() in range(1, 60000):
		was = Arena.Memory.unpack(all[1]) # as soon as the floor is dressed
	if arena.shell and all[2].size() == 7 and all[2].all(func(w: Variant) -> bool: return w is Array):
		arena.shell.catch_up(all[2])
	var there: Array = Wreck.list(arena).duplicate()
	Wreck.again(arena, all[3].filter(func(w: Variant) -> bool: return w is Array and w.size() == 3 and w[1] is Vector3 and not there.any(func(o: Array) -> bool: return o[0] == w[0] and o[1].distance_to(w[1]) < 0.5)))
	arena.quiet = quiet

# For friends who have been here all the time: everything broken, but not which doors are open. A door that a friend has shut since then would open again.
func lately_broken() -> Array:
	var all := all_broken()
	for k: int in [3, 4]:
		if all[2]:
			all[2][k] = []
	return all

# What a friend has broken while the friend's line was bad.
func adds_broken(all: Array) -> void:
	if not waits(adds_broken.bind(all)):
		breaks_again(all)

# While the floor is being dressed the walls are only about to be drawn. A wall that fell in that moment was drawn all the same, with rags on the wall, and everybody walked through.
# So whatever breaks waits until the floor is dressed, and until everything is broken that was broken before. True if that is still to come.
func waits(what: Callable) -> bool:
	if is_ready():
		return false
	later.append([what, arena.quiet])
	return true

func is_ready() -> bool:
	return is_instance_valid(arena.level) and arena.level.has_meta("dressed") and not was

func catches_up() -> void:
	if was:
		var all := was
		was = {}
		recalls(all)
	var quiet: bool = arena.quiet
	for l: Array in later:
		arena.quiet = l[1]
		l[0].call()
	later.clear()
	arena.quiet = quiet

# Everything that is gone, small enough to send and to keep.
func about() -> PackedByteArray:
	var all := {fell = fallen.keys(), gone = {}, through = through.keys()}
	var whole: Dictionary = Arena.Floors.generate(arena.tower_seed, maxi(arena.wave, 1))
	for cell: Vector2i in whole:
		if whole[cell] == "#" and arena.map.get(cell) != "#" and cell not in through:
			all.fell.append(cell)
	for cell: Vector2i in gone:
		if kind(cell):
			var bits := PackedByteArray()
			bits.resize(gone[cell].size() / 8)
			for i in gone[cell].size():
				if gone[cell][i] == 1:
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
		if cell is Vector2i:
			falls_too(cell, Vector3.ZERO)
	for cell: Variant in all.get("through") if all.get("through") is Array else []:
		if cell is Vector2i and arena.map.get(cell) == "#":
			walks_through(cell)
	for cell: Variant in all.gone:
		var bits: Variant = all.gone[cell]
		if not cell is Vector2i or not kind(cell) or not bits is PackedByteArray or bits.size() != N.x * N.y * N.z / 8 or cell not in gone and not opens(cell):
			continue
		for i in N.x * N.y * N.z:
			if bits[i >> 3] >> (i & 7) & 1 and not gone[cell][i]:
				var l := lump_of(Vector3i(i % N.x, i / N.x % N.y, i / (N.x * N.y)))
				takes(cell, i)
				if lumps[cell][l]:
					lumps[cell][l] -= 1
		solid(cell)
		arena.clings.lets_go(cell, Vector3.ZERO, false)
		unsettled[cell] = Vector3.ZERO # at a friend's a piece may have been about to fall, and nobody says so
		compares.erase(cell)
	shows()
	arena.quiet = quiet

# Shots at one place at the same moment arrive in another order on every machine, and take other blocks. But blocks only ever go. So once a wall is calm the friends hear which
# blocks are gone, and everybody takes out what is gone for any of the players.
func agrees() -> void:
	var now := Engine.get_physics_frames()
	var calm := {}
	for cell: Vector2i in compares.keys():
		if compares[cell] <= now and calm.size() < 6:
			compares.erase(cell)
			if kind(cell):
				calm[cell] = gone[cell]
	if calm:
		arena.coop.net.tell("blocks", [arena.wave, Arena.Memory.pack(calm)])

func joins(all: Dictionary) -> void:
	if waits(joins.bind(all)):
		return
	for cell: Variant in all.keys().slice(0, 6):
		var there: Variant = all[cell]
		if not cell is Vector2i or not there is PackedByteArray or there.size() != N.x * N.y * N.z or not kind(cell) or cell not in gone and not opens(cell):
			continue
		var here: PackedByteArray = gone[cell].duplicate()
		var more := false # is something gone here that the friend still has?
		for i in here.size() if here != there else 0:
			if there[i] == 1 and not here[i]:
				breaks_out(cell, i)
				unsettled.get_or_add(cell, Vector3.ZERO)
				stirred.erase(cell)
				shows_soon()
			elif here[i] == 1 and there[i] != 1:
				more = true
		if not more:
			compares.erase(cell)

# Drawn once while the game loads (warmup.gd), or the first shot at a wall would wait for the shader.
static func sample(mat: ShaderMaterial) -> MultiMeshInstance3D:
	var copies := Arena.many_of(Arena.box_mesh(Vector3.ONE), 1, "colors custom")
	copies.set_instance_transform(0, Transform3D())
	return Arena.drawn(copies, mat)
