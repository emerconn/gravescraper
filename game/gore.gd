extends RefCounted
# Body parts that can be shot to pieces. A part is a sculpture of small painted blocks (bodies.gd): hits remove
# blocks, and blocks no longer joined to the body fall off.
#
# A piece is a dictionary: everything in the piece's model, plus node (the joint the piece turns on), mesh (the MeshInstance3D),
# home (the joint the piece hangs from), hinge (where the piece joins, in the mesh's space) and on (which piece the piece hangs from; the chest has none).
# root is zero for the chest and hips, which hold together around the middle, and otherwise points to the attached end.
# Once damaged a piece also has cells (1 for each block still there), left (share remaining), box (bounds of what's left),
# torn (blocks the last hits knocked out) and cuts (planes, in the mesh's space, that slice the blocks; what's under the planes stays).
# A boss's piece has more (scars.gd): separate paint, and under (what some blocks look like inside, where the inside was painted by hand).

const Tint := preload("res://game/tint.gd")
const BLOCK := 0.055 # about how big the blocks are
const SIDES := [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]
const INSIDES := [Color(0.5, 0.055, 0.06, Tint.WET), Color(0.66, 0.59, 0.44, Tint.BONE), Color(0.6, 0.26, 0.28, Tint.WET), Color(0.54, 0.55, 0.52, Tint.DRY), Color(0.17, 0.125, 0.08, Tint.DRY), Color(0.5, 0.2, 0.0, Tint.GLOWS)] # flesh, bone, brain, stone, linen, and what's in an eye, which shines
const LINEN := 4 # for `stuff`
const JELLY := 5
const DARK := [0.45, 0.62, 0.8, 1.0, 1.25, 0.55, 0.9, 0.7, 1.1, 0.5, 0.85] # and flesh isn't the same all the way through
const STAIN := Color(0.27, 0.025, 0.035, Tint.WET) # what's left of the skin around a hole

# --- Working things out on other threads, because a body coming apart needs dozens of meshes at once ---
#
# Two threads must never run the same line for the first time at once. On the first run Godot looks up how to add or compare the values
# there, and notes the answer in the script, in two steps. A thread that comes by in between calls a function that isn't there, and the
# game freezes for good ("null function"). So `later` works through the given jobs one after another, on one other thread, and
# a caller that does the same work here goes through `alone`.
# Nobody has tried yet whether more threads would be faster. What runs on several threads at once after all (the sounds) must be typed throughout, and nothing
# there may divide whole numbers (`/`, `%`): Godot always looks up a division. A bit or `posmod` does the same.

static var jobs: Array[Array] = [] # [where the answer goes, what to do with the answer], in the order of the line
static var line: Array[Array] = [] # what's done one after another: [work, where the answer goes]
static var lane := -1 # the task that does the line
static var in_lane := false
static var gate := Mutex.new() # for `jobs`, `line` and `lane`, and the answers. Never for long work: the main thread asks in every frame
static var turn := Mutex.new() # the thread that has this mutex is the only thread that works on something out of the line
static var door := Mutex.new() # and the thread that has this mutex gets `turn` next
static var sums := Mutex.new() # for `grids`: a big one takes 20 ms, and with `gate` the main thread waited that long for the answers of other jobs
static var grids := {}

# What never changes about a grid of blocks this big, worked out once: at (each block's place), mid (each block's middle, for a part
# of size 1), near (the six blocks around each, in the order of SIDES, or -1) and core (1 where the bone is).
static func grid(d: Vector3i) -> Dictionary:
	sums.lock()
	if d not in grids:
		var g := {at = [] as Array[Vector3i], mid = PackedVector3Array(), near = PackedInt32Array(), core = PackedByteArray()}
		var layer := d.x * d.y
		var many := layer * d.z
		var at: Array[Vector3i] = g.at
		var mid := PackedVector3Array()
		var near := PackedInt32Array()
		var core := PackedByteArray()
		at.resize(many)
		mid.resize(many)
		near.resize(many * 6)
		core.resize(many)
		var i := 0
		for z in d.z:
			for y in d.y:
				for x in d.x:
					var c := Vector3i(x, y, z)
					at[i] = c
					mid[i] = (Vector3(c) + Vector3.ONE / 2) / Vector3(d) - Vector3.ONE / 2
					core[i] = int(is_core(d, c))
					var k := i * 6
					near[k] = i + 1 if x + 1 < d.x else -1
					near[k + 1] = i - 1 if x > 0 else -1
					near[k + 2] = i + d.x if y + 1 < d.y else -1
					near[k + 3] = i - d.x if y > 0 else -1
					near[k + 4] = i + layer if z + 1 < d.z else -1
					near[k + 5] = i - layer if z > 0 else -1
					i += 1
		g.mid = mid
		g.near = near
		g.core = core
		grids[d] = g
	var known: Dictionary = grids[d]
	sums.unlock()
	return known

# Everything a mesh is made from, copied, so the piece can go on changing.
static func snapshot(piece: Dictionary, cells: PackedByteArray) -> Dictionary:
	return {dims = piece.dims, size = piece.size, solid = piece.solid, paint = piece.paint if not piece.has("sore") else piece.paint.duplicate(), root = piece.root, brain = piece.has("brain"), stuff = piece.get("stuff", -1), cuts = piece.get("cuts", []).duplicate(), under = piece.get("under", {}), cells = cells.duplicate(), grid = grid(piece.dims)}

static var at_once := false # for the tests, which count frames, and would depend on how fast the computer is

static func later(work: Callable, then: Callable) -> void:
	var answer := []
	if at_once:
		jobs.append([[alone(work)], then])
	else:
		jobs.append([answer, then])
		gate.lock()
		line.append([work, answer])
		var idle := not in_lane
		in_lane = true
		gate.unlock()
		if idle:
			if lane >= 0:
				WorkerThreadPool.wait_for_task_completion(lane)
			lane = WorkerThreadPool.add_task(work_off, true)

# The other thread, until nobody is left in the line.
static func work_off() -> void:
	while true:
		gate.lock()
		var job: Array = line.pop_front() if line else []
		in_lane = not job.is_empty()
		gate.unlock()
		if not job:
			return
		var made: Variant = alone(job[0])
		gate.lock()
		job[1].append(made)
		gate.unlock()

# Does something here and now that is otherwise done in the line. Waits for the job in progress, but not for the rest.
static func alone(work: Callable) -> Variant:
	door.lock()
	turn.lock()
	door.unlock()
	var made: Variant = work.call()
	turn.unlock()
	return made

static func is_done(job: Array) -> bool:
	gate.lock()
	var done: bool = not job[0].is_empty()
	gate.unlock()
	return done

# Hands over what's finished, for as long as there's time. The arena calls this every frame.
static func deliver(most: int) -> void:
	var from := Time.get_ticks_usec()
	while jobs and is_done(jobs[0]): # the jobs behind an open job can't be done either
		var job: Array = jobs.pop_front()
		job[1].call(job[0][0])
		if Time.get_ticks_usec() - from > most and not at_once:
			return

static func wait() -> void:
	if lane >= 0:
		WorkerThreadPool.wait_for_task_completion(lane) # the task stops when the line is empty
		lane = -1

# Everything still being worked out, now.
static func catch_up() -> void:
	while jobs:
		var job: Array = jobs.pop_front()
		if not is_done(job):
			wait()
		job[1].call(job[0][0])

# Leaving while the threads are busy would hang.
static func finish() -> void:
	gate.lock()
	line.clear()
	gate.unlock()
	wait()
	jobs.clear()

# Before the game quits. Work of low priority that still waits in line then freezes Godot 4.8 for good (#126038): the shaders that the graphics chip needs for the first
# time, and the sounds. On four processors two pieces of work in line are enough. The line goes in order, so once this last piece is done, nothing before the last piece waits any more.
static func line_ends(tree: SceneTree) -> void:
	RenderingServer.render_loop_enabled = false # or the next picture needs new shaders
	var last := WorkerThreadPool.add_task(func() -> void: pass)
	while not WorkerThreadPool.is_task_completed(last):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(last)

static func mesh_of(arrays: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if arrays:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

# Gives a MeshInstance3D the look of the given blocks, a frame or so from now.
static func dress(m: MeshInstance3D, piece: Dictionary, cells: PackedByteArray) -> void:
	var id := m.get_instance_id()
	later(arrays.bind(snapshot(piece, cells)), func(made: Array) -> void:
		var mesh_node: MeshInstance3D = instance_from_id(id)
		if mesh_node:
			mesh_node.mesh = mesh_of(made))

# --- Blocks ---

static func bounds(piece: Dictionary) -> AABB:
	return piece.get("box", AABB(-piece.size / 2, piece.size))

static func split(piece: Dictionary) -> void:
	if piece.has("cells"):
		return
	piece.cells = piece.solid.duplicate()
	piece.cuts = []

# Whether there's anything left near a spot for another piece to hang from.
static func holds(piece: Dictionary, at: Vector3) -> bool:
	if not piece.has("cells"):
		return true
	var d: Vector3i = piece.dims
	for i in piece.cells.size():
		if piece.cells[i] and center(piece, Vector3i(i % d.x, i / d.x % d.y, i / (d.x * d.y))).distance_to(at) < 0.17:
			return true
	return false

# Keeps one lump of blocks that hang together and drops the rest: the lump at a place, where the next piece of a limb hangs, or else the biggest lump. Returns whether there is one.
static func clump(piece: Dictionary, near: Variant = null) -> bool:
	if not piece.has("cells"):
		return true
	var cells: PackedByteArray = piece.cells
	var g := grid(piece.dims)
	var seen := PackedByteArray()
	seen.resize(cells.size())
	var best := PackedInt32Array()
	var closest := 0.12
	var i := cells.find(1)
	while i >= 0:
		if not seen[i]:
			var lump := PackedInt32Array([i])
			seen[i] = 1
			var far := INF
			var done := 0
			while done < lump.size():
				var at := lump[done]
				done += 1
				if near != null:
					far = minf(far, center(piece, g.at[at]).distance_to(near))
				for side in 6:
					var next: int = g.near[at * 6 + side]
					if next >= 0 and cells[next] and not seen[next]:
						seen[next] = 1
						lump.append(next)
			if near != null and far < closest or near == null and lump.size() > best.size():
				closest = far
				best = lump
		i = cells.find(1, i + 1) if i + 1 < cells.size() else -1
	if best.is_empty():
		return false
	var left := PackedByteArray()
	left.resize(cells.size())
	for k in best:
		left[k] = 1
	if left != cells:
		piece.cells = left
		measure(piece)
	return true

# Whether something is still held there: an eye lies in the socket, or hangs before the face, where there's no block.
static func around(piece: Dictionary, cells: PackedByteArray, at: Vector3) -> bool:
	var c := cell_at(piece, at)
	var d: Vector3i = piece.dims
	if not piece.has("eyes"):
		return cells[index(piece.dims, c)]
	for k in 5: # what's behind the eye
		if c.z + k < d.z and cells[index(d, c + Vector3i(0, 0, k))]:
			return true
	return false

# How many blocks are left, if the blocks were as big as anywhere else: the blocks of a face are smaller.
static func many(piece: Dictionary, cells: PackedByteArray) -> int:
	return cells.count(1) / int(piece.get("fine", 1))

static func index(d: Vector3i, c: Vector3i) -> int:
	return c.x + d.x * (c.y + d.y * c.z)

static func cell_at(piece: Dictionary, at: Vector3) -> Vector3i:
	var size: Vector3 = piece.size
	var d: Vector3i = piece.dims
	return Vector3i(((at / size + Vector3.ONE / 2) * Vector3(d)).floor()).clamp(Vector3i.ZERO, d - Vector3i.ONE)

static func center(piece: Dictionary, c: Vector3i) -> Vector3:
	return ((Vector3(c) + Vector3.ONE / 2) / Vector3(piece.dims) - Vector3.ONE / 2) * piece.size

# Where a line first meets what's left of the piece, in the mesh's space, or null.
static func meet(piece: Dictionary, from: Vector3, dir: Vector3) -> Variant:
	if piece.mesh.global_basis.determinant() == 0: # folded away to nothing
		return null
	var back: Transform3D = piece.mesh.global_transform.affine_inverse()
	var a := back * from
	var d := (back.basis * dir).normalized()
	var at: Variant = AABB(-piece.size / 2, piece.size).intersects_ray(a, d)
	if at == null:
		return at
	var cells: PackedByteArray = piece.get("cells", piece.solid)
	var inside := AABB(-piece.size / 2, piece.size).grow(0.01)
	var step := minf(BLOCK * 0.4, piece.size.x / piece.dims.x * 0.6)
	at += d * 0.005
	while inside.has_point(at):
		if cells[index(piece.dims, cell_at(piece, at))]:
			return at
		at += d * step
	return null # straight through a hole

# Knocks out an uneven lump around a point. Returns how many blocks.
static func carve(piece: Dictionary, at: Vector3, radius: float) -> int:
	split(piece)
	if piece.has("what") and piece.root.y <= 0: # what is behind the hole hears of the hole too (innards.gd)
		piece.get_or_add("holes", []).append(Vector4(at.x, at.y, at.z, radius))
	if not piece.has("torn"):
		piece.torn = PackedByteArray()
		piece.torn.resize(piece.cells.size())
	var shape := Vector3(randf_range(0.8, 1.35), randf_range(0.8, 1.35), randf_range(0.8, 1.35))
	var d: Vector3i = piece.dims
	var low := cell_at(piece, at - shape * radius * 1.1)
	var high := cell_at(piece, at + shape * radius * 1.1)
	var cells: PackedByteArray = piece.cells # changed in here and handed back, because each lookup in the dictionary costs time
	var torn: PackedByteArray = piece.torn
	piece.erase("cells")
	piece.erase("torn")
	var block: Vector3 = piece.size / Vector3(d)
	var step := block / shape / radius
	var from: Vector3 = (block / 2 - piece.size / 2 - at) / shape / radius # the first block, as seen from the middle of the hole, 1 is the hole's edge
	var hit := index(d, cell_at(piece, at))
	var gone := 0
	for z in range(low.z, high.z + 1):
		var far_z := from.z + z * step.z
		for y in range(low.y, high.y + 1):
			var far_y := from.y + y * step.y
			var off := far_z * far_z + far_y * far_y
			if off > 1.21:
				continue
			var row := d.x * (y + d.y * z)
			var last := row + high.x
			var i := cells.find(1, row + low.x)
			while i >= 0 and i <= last:
				var far_x := from.x + (i - row) * step.x
				var far := off + far_x * far_x
				if far < 0.64 or far < 1.21 and far < pow(randf_range(0.8, 1.1), 2): # rough edges
					cells[i] = 0
					torn[i] = 1
					gone += 1
				i = cells.find(1, i + 1)
	if cells[hit]:
		cells[hit] = 0
		torn[hit] = 1
		gone += 1
	piece.cells = cells
	piece.torn = torn
	for extra in piece.mesh.get_children(): # eyes, mouth
		if extra is MeshInstance3D and extra.position.distance_to(at) < radius + 0.04:
			extra.hide()
	return gone

# Slices a piece with a plane in world space. The piece keeps what's under the plane; the rest comes back as a separate
# piece, without a mesh. Empty if there's nothing worth cutting off.
static func cut(piece: Dictionary, world_plane: Plane) -> Dictionary:
	var plane: Plane = piece.mesh.global_transform.affine_inverse() * world_plane
	var reach: float = (piece.size / 2).dot(plane.normal.abs())
	if absf(plane.d) > reach - 0.02:
		return {}
	split(piece)
	var d: Vector3i = piece.dims
	var half: float = (piece.size / Vector3(d) / 2).dot(plane.normal.abs())
	var under: PackedByteArray = piece.cells.duplicate()
	var over: PackedByteArray = piece.cells.duplicate()
	var most := [0, 0] # blocks mostly on each side
	var middles: PackedVector3Array = grid(d).mid
	var way: Vector3 = plane.normal * piece.size
	var i: int = under.find(1)
	while i >= 0:
		var high := way.dot(middles[i]) - plane.d
		if high >= half:
			under[i] = 0
		if high <= -half:
			over[i] = 0
		most[int(high > 0)] += 1
		i = under.find(1, i + 1)
	if most.min() < 3:
		return {}
	var off := piece.duplicate()
	for key in ["dirty", "torn", "stale", "holes"]:
		off.erase(key)
	off.cells = over
	off.cuts = piece.cuts + [-plane]
	measure(off)
	piece.cells = under
	piece.cuts = piece.cuts + [plane]
	measure(piece)
	return off

# Whether a spot is on a side that has been cut away.
static func is_cut(piece: Dictionary, at: Vector3) -> bool:
	return piece.get("cuts", []).any(func(p: Plane) -> bool: return p.distance_to(at) > 0)

static func measure(piece: Dictionary) -> void:
	var count: int = piece.cells.count(1)
	var full: float = piece.full
	piece.left = count / full
	if count:
		piece.box = extent(piece, piece.cells)

# The box around the given blocks. No size at all if there are none.
static func extent(piece: Dictionary, cells: PackedByteArray) -> AABB:
	return extent_of(grid(piece.dims), piece.size, piece.dims, cells)

static func extent_of(g: Dictionary, size: Vector3, d: Vector3i, cells: PackedByteArray) -> AABB:
	var low := d
	var high := -Vector3i.ONE
	var i := cells.find(1)
	while i >= 0: # a row at a time
		var at: Vector3i = g.at[i]
		var row := i - at.x
		low = low.min(at)
		at.x = cells.rfind(1, row + d.x - 1) - row
		high = high.max(at)
		i = cells.find(1, row + d.x) if row + d.x < cells.size() else -1
	if high.x < 0:
		return AABB()
	var block := size / Vector3(d)
	return AABB(Vector3(low) * block - size / 2, Vector3(high - low + Vector3i.ONE) * block)

# Splits off everything no longer joined to the body and returns the loose blocks (empty if none). Works with whole rows of blocks at a
# time (`runs`), because a head has two thousand.
static func loose(piece: Dictionary) -> PackedByteArray:
	var d: Vector3i = piece.dims
	var core: PackedByteArray = grid(d).core
	var cells: PackedByteArray = piece.cells
	var root: Vector3 = piece.root
	var middle := root == Vector3.ZERO
	var axis := root.abs().max_axis_index()
	var end := d[axis] - 1 if root[axis] > 0 else 0
	var firsts := PackedInt32Array() # where each run begins,
	var lasts := PackedInt32Array() # and ends
	var rows := PackedInt32Array() # the first run of each row, and the run after the row's last
	rows.resize(d.y * d.z + 1)
	var kept := PackedByteArray() # 1 for a run joined to the body
	var queue := PackedInt32Array()
	var row := 0
	var i := cells.find(1)
	while i >= 0:
		var of := int(float(i) / d.x) # never `/` or `%` between whole numbers here, see the top
		while row < of:
			row += 1
			rows[row] = firsts.size()
		var to := cells.find(0, i)
		to = (of + 1) * d.x - 1 if to < 0 or to >= (of + 1) * d.x else to - 1
		var holds_on := false
		if middle:
			var k := core.find(1, i)
			holds_on = k >= 0 and k <= to
		elif axis == 1:
			holds_on = posmod(of, d.y) == end
		elif axis == 2:
			holds_on = int(float(of) / d.y) == end
		else:
			holds_on = posmod(i, d.x) <= end and posmod(to, d.x) >= end
		if holds_on:
			queue.append(firsts.size())
		kept.append(int(holds_on))
		firsts.append(i)
		lasts.append(to)
		i = cells.find(1, to + 1) if to + 1 < cells.size() else -1
	while row < d.y * d.z:
		row += 1
		rows[row] = firsts.size()
	if queue.is_empty() and piece.cuts and middle and firsts: # a slab from beside the spine
		kept[0] = 1
		queue.append(0)
	var done := 0
	while done < queue.size():
		var run := queue[done]
		done += 1
		var from := firsts[run]
		var to := lasts[run]
		var of := int(float(from) / d.x)
		var y := posmod(of, d.y)
		for side in 4:
			if side == 0 and y == 0 or side == 1 and y == d.y - 1:
				continue
			var by: int = [-1, 1, -d.y, d.y][side]
			if of + by < 0 or of + by >= d.y * d.z:
				continue
			for other in range(rows[of + by], rows[of + by + 1]):
				if not kept[other] and firsts[other] - by * d.x <= to and lasts[other] - by * d.x >= from:
					kept[other] = 1
					queue.append(other)
	var fell := PackedByteArray()
	var left := cells.duplicate() # a caller that remembers the array from before may keep that array
	if queue.size() < firsts.size():
		fell.resize(cells.size())
		var run := kept.find(0)
		while run >= 0:
			for k in range(firsts[run], lasts[run] + 1):
				fell[k] = 1
				left[k] = 0
			run = kept.find(0, run + 1)
	piece.cells = left
	measure(piece)
	return fell

# Down the middle of a part, where the bone is.
static func is_core(d: Vector3i, c: Vector3i) -> bool:
	return absf((c.x + 0.5) / d.x - 0.5) < 0.2 and absf((c.z + 0.5) / d.z - 0.5) < 0.2

# What a block looks like inside: flesh, bone or brain.
static func inside(piece: Dictionary, i: int, c: Vector3i) -> int:
	var d: Vector3i = piece.dims
	var stuff: int = piece.stuff
	if stuff >= 0:
		return stuff
	if piece.brain: # scalp, skull, brain
		var out: Vector3 = piece.grid.mid[i]
		var far := maxf(maxf(absf(out.x), absf(out.z)), out.y)
		if out.y < -0.14:
			return 1 if far > 0.22 and far < 0.36 else 0 # the jaw
		return 0 if far > 0.41 else 1 if far > 0.3 else 2
	var root: Vector3 = piece.root
	if root == Vector3.ZERO: # ribs and a spine
		var rim := c.x == 0 or c.z == 0 or c.x == d.x - 1 or c.z == d.z - 1
		return 1 if rim and c.y & 1 and c.y > 1 or absf((c.x + 0.5) / d.x - 0.5) < 0.2 and c.z == d.z >> 1 else 0
	var core: PackedByteArray = piece.grid.core
	return core[i]

static func raw_of(piece: Dictionary, i: int, c: Vector3i) -> Color:
	var what := inside(piece, i, c)
	var some: int = posmod(i * 37, 11)
	var much: float = DARK[some] if what == 0 or what == 2 else 0.82 + some * 0.03
	return Tint.dim(INSIDES[what], much if what != 2 else 0.5 + much * 0.5)

# A block with the cut-off side missing: [points, way the face looks, layer] for each face.
static func sliced(faces: Array, cuts: Array) -> Array:
	for plane: Plane in cuts:
		var kept := []
		var rim := PackedVector3Array()
		for face: Array in faces:
			var points: PackedVector3Array = face[0]
			var now := PackedVector3Array()
			for i in points.size():
				var a := points[i]
				var b := points[i + 1 if i + 1 < points.size() else 0]
				var high_a := plane.distance_to(a)
				var high_b := plane.distance_to(b)
				if high_a <= 0:
					now.append(a)
				if (high_a <= 0) != (high_b <= 0):
					var on := a.lerp(b, high_a / (high_a - high_b))
					now.append(on)
					rim.append(on)
			if now.size() > 2:
				kept.append([now, face[1], face[2]])
		if rim.size() > 2:
			var mid := Vector3.ZERO
			for p: Vector3 in rim:
				mid += p / float(rim.size())
			var x := plane.normal.cross(Vector3.UP if absf(plane.normal.y) < 0.9 else Vector3.RIGHT).normalized()
			var y := plane.normal.cross(x)
			var around := Array(rim)
			around.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2((a - mid).dot(y), (a - mid).dot(x)) < atan2((b - mid).dot(y), (b - mid).dot(x)))
			kept.append([PackedVector3Array(around), plane.normal, 1])
		faces = kept
	return faces

static func build(piece: Dictionary, cells: PackedByteArray) -> ArrayMesh:
	return mesh_of(arrays(snapshot(piece, cells)))

# The outside keeps the paint; anything newly exposed shows what's inside. Works on a snapshot, on any thread.
static func arrays(piece: Dictionary) -> Array:
	var d: Vector3i = piece.dims
	var solid: PackedByteArray = piece.solid
	var cells: PackedByteArray = piece.cells
	var paint: PackedColorArray = piece.paint
	var near: PackedInt32Array = piece.grid.near
	var middles: PackedVector3Array = piece.grid.mid
	var places: Array[Vector3i] = piece.grid.at
	var size: Vector3 = piece.size
	var half := size / Vector3(d) / 2.0
	var all_cuts: Array = piece.cuts
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var outs := PackedVector3Array()
	var corners := PackedVector3Array() # four for each side
	for side: Vector3i in SIDES:
		var u := Vector3(side.abs().z, side.abs().x, side.abs().y) * half
		var v := Vector3(side.abs().y, side.abs().z, side.abs().x) * half
		if side.x + side.y + side.z < 0:
			u = -u
		var m := Vector3(side) * half
		outs.append(Vector3(side))
		corners.append_array([m - u - v, m + u - v, m + u + v, m - u + v])
	var stuff: int = piece.stuff
	var bleeds := stuff < 1 or stuff == JELLY
	var under: Dictionary = piece.under
	var order := PackedInt32Array()
	var at := cells.find(1)
	while at >= 0:
		var mid := middles[at] * size
		var cuts: Array = all_cuts.filter(func(p: Plane) -> bool: return p.distance_to(mid) > -half.dot(p.normal.abs())) if all_cuts else []
		var faces := []
		var raw := Color(0, 0, 0, 0)
		var open := 0 # a bit for each side you see
		var wound := 0 # and for the sides that were inside
		for k in 6:
			var other := near[at * 6 + k]
			if other < 0:
				open |= 1 << k
			elif not cells[other]:
				open |= 1 << k
				if solid[other]:
					wound |= 1 << k
		var skin: Color = paint[at]
		if wound and bleeds: # the wound bleeds over what's left of the skin around the wound
			skin = Color(skin.lerp(STAIN, 0.45 + 0.4 * float(at & 1)), Tint.WET)
		for k in 6 if open or cuts else 0:
			var hidden: bool = not open >> k & 1
			if hidden and not cuts:
				continue
			var layer: int = -1 if hidden else wound >> k & 1 # 0 is painted
			var q := k * 4
			if cuts:
				faces.append([PackedVector3Array([mid + corners[q], mid + corners[q + 1], mid + corners[q + 2], mid + corners[q + 3]]), outs[k], layer])
				continue
			if layer and raw.a == 0:
				raw = raw_of(piece, at, places[at]) if at not in under else under[at]
			var color: Color = raw if layer else skin
			var out := outs[k]
			var first := points.size()
			for j in 4:
				points.append(mid + corners[q + j])
				normals.append(out)
				colors.append(color)
			order.append_array([first, first + 2, first + 1, first, first + 3, first + 2])
		if cuts:
			raw = raw_of(piece, at, places[at]) if at not in under else under[at]
			for face: Array in sliced(faces, cuts):
				var layer: int = face[2]
				if layer < 0:
					continue
				var around: PackedVector3Array = face[0]
				var out: Vector3 = face[1]
				var color: Color = raw if layer else skin
				var first := points.size()
				var turn := 0.0
				for i in range(2, around.size()):
					turn += (around[i - 1] - around[0]).cross(around[i] - around[0]).dot(out)
				points.append_array(around)
				for i in around.size():
					normals.append(out)
					colors.append(color)
				for i in range(2, around.size()):
					order.append_array([first, first + i - 1, first + i] if turn < 0 else [first, first + i, first + i - 1])
		at = cells.find(1, at + 1)
	if points.is_empty():
		return []
	var made := []
	made.resize(Mesh.ARRAY_MAX)
	made[Mesh.ARRAY_VERTEX] = points
	made[Mesh.ARRAY_NORMAL] = normals
	made[Mesh.ARRAY_COLOR] = colors
	made[Mesh.ARRAY_INDEX] = order
	return made

# Breaks a snapshot into a few uneven lumps, never the same lumps twice: [mesh arrays, box around the lump, where the lump was (-0.5 to 0.5)]
static func shatter(piece: Dictionary, lumps: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var middles: PackedVector3Array = piece.grid.mid
	var seeds := PackedVector3Array()
	var bits: Array[PackedByteArray] = []
	for n in lumps:
		seeds.append(Vector3(rng.randf(), rng.randf(), rng.randf()) - Vector3.ONE / 2)
		var bit := PackedByteArray()
		bit.resize(piece.cells.size())
		bits.append(bit)
	var i: int = piece.cells.find(1)
	while i >= 0:
		var best := 0
		var least := INF
		for k in lumps:
			var far := middles[i].distance_squared_to(seeds[k])
			if far < least:
				least = far
				best = k
		bits[best][i] = 1
		i = piece.cells.find(1, i + 1)
	var all := []
	for n in lumps:
		piece.cells = bits[n]
		var made := arrays(piece)
		if made:
			all.append([made, extent_of(piece.grid, piece.size, piece.dims, bits[n]), seeds[n] if lumps > 1 else Vector3.ZERO])
	return all
