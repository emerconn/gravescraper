extends "res://test/test_fps.gd"
# "holes": walls that break block by block (holes.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_holes.gd -- holes
# "doorways": doorways and window frames break like walls, and a lintel with nothing left underneath falls.
# "upstairs": the next floor breaks from the stairs, and stays broken when the player arrives.
# "dashes": the iron coffin goes through a wall in one dash.
# "-- table" is no suite: how much every gun takes out of a wall, for each shot and until the wall comes down. Look at the table after changing a gun.

const Floors := preload("res://game/floors.gd")
const Wreck := preload("res://game/wreck.gd")

func _initialize() -> void:
	await call(["holes", "table", "doorways", "upstairs", "dashes"].filter(func(what: String) -> bool: return what in OS.get_cmdline_user_args())[0])
	finish()

# Not every floor has walls that stand free, or crates: the first tower that has both.
func tower() -> int:
	for tower_seed in range(1, 200):
		var first: Dictionary = Floors.generate(tower_seed, 1)
		var free := first.keys().filter(func(c: Vector2i) -> bool: return first[c] == "#" and first.get(c + Vector2i.LEFT) == "." and first.get(c + Vector2i.RIGHT) == ".")
		if free.size() >= 8 and Floors.generate(tower_seed, 3).values().count("c") >= 4:
			return tower_seed
	return 1

func holes() -> void:
	var a: Node3D = load("res://game/arena.tscn").instantiate()
	a.tower_seed = tower()
	root.add_child(a)
	while not a.loaded:
		await process_frame
	a.player.god = true
	a.need_mouse = false
	a.timer = INF
	a.to_spawn = 9
	await frames(150) # until the floor is dressed
	var h = a.holes
	var W: int = a.WORLD
	# A wall cell with open floor on both sides, far from the stairs
	var cells: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "#" and h.may_fall(c) and a.map.get(c + Vector2i.LEFT) in [".", "S"] and a.map.get(c + Vector2i.RIGHT) in [".", "S"])
	check(cells.size() > 0, "there is a wall to shoot at")
	var c: Vector2i = cells[0]
	var middle: Vector3 = a.cell_center(c.x, c.y) + Vector3.UP * (a.level.global_position.y + 1.25)
	var from := middle - Vector3(2.5, 0, 0)
	var hit: Dictionary = a.ray(from, from + Vector3(5, 0, 0), W)
	check(hit and absf(hit.position.x - (middle.x - 1)) < 0.05, "a whole wall stops a shot at the front")
	var took: int = h.hits(hit.position + Vector3(0.04, 0, 0), 0.2, Vector3.RIGHT)
	check(took >= 1 and took < 9 and h.gone.size() == 1, "a shot takes some blocks out (%d)" % took)
	var before := []
	for cell: Vector2i in h.gone:
		before.append(h.gone[cell].duplicate())
	h.hits(hit.position + Vector3(0.04, 0, 0), 0.2, Vector3.RIGHT)
	check(h.gone.values() == before, "the same hit takes the same blocks out, on every machine")
	await frames(5)
	for k in 9: # through the wall, in the same place
		for y: float in [-0.25, 0.0, 0.25]:
			for z: float in [-0.25, 0.0, 0.25]:
				h.hits(middle + Vector3(-1 + k * 0.25, y, z), 0.3, Vector3.RIGHT)
	await frames(8)
	check(a.map[c] == "#" and a.ray(from, from + Vector3(5, 0, 0), W).is_empty(), "a shot flies through a hole (%s)" % [a.ray(from, from + Vector3(5, 0, 0), W).get("position")])
	check(not a.ray(from + Vector3(0, 1.6, 0), from + Vector3(5, 1.6, 0), W).is_empty(), "and still not through the wall above the hole")
	check(a.grid.is_point_solid(c), "nobody walks through a hole that small")
	h.stood.erase(c)
	var began := Time.get_ticks_usec()
	h.solid(c)
	print("     new shapes for one cell: ", h.bodies[c].get_child_count(), " boxes in ", Time.get_ticks_usec() - began, " us")
	began = Time.get_ticks_usec()
	h.drops(c, Vector3.RIGHT)
	print("     what no longer hangs on anything: ", Time.get_ticks_usec() - began, " us")
	began = Time.get_ticks_usec()
	a.explode(middle - Vector3(1.2, 0.4, 0), 4)
	print("     a blast: ", Time.get_ticks_usec() - began, " us")
	await frames(30)
	check(a.map[c] == "." and not a.grid.is_point_solid(c), "a blast brings the wall down, and the way is open")
	check(a.ray(from + Vector3(0, 1.6, 0), from + Vector3(5, 1.6, 0), W).is_empty(), "with nothing left in the way")
	check(a.path(from, from + Vector3(5, 0, 0)).size() < 8, "enemies walk through")
	# Two hundred blasts all over the floor: the stairs and the shops can always be reached.
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var walls: Array = a.map.keys().filter(func(at: Vector2i) -> bool: return a.map[at] == "#")
	for k in 60:
		var at: Vector2i = walls[dice.randi() % walls.size()]
		h.hits(a.cell_center(at.x, at.y) + Vector3(dice.randf_range(-1, 1), a.level.global_position.y + dice.randf_range(0.3, 2), dice.randf_range(-1, 1)), 1.6, Vector3.RIGHT)
		await frames(3)
	await frames(60)
	var left: Array = walls.filter(func(at: Vector2i) -> bool: return a.map[at] == "#")
	check(left.size() < walls.size() * 0.8, "most walls can be blown away (%d of %d stand)" % [left.size(), walls.size()])
	check(left.filter(func(at: Vector2i) -> bool: return not h.may_fall(at)).size() == walls.filter(func(at: Vector2i) -> bool: return not h.may_fall(at)).size(), "but not beside the stairs and behind the shops")
	# A crate breaks in blocks too
	a.go_to_floor(3)
	await frames(200)
	var crates: Array = a.map.keys().filter(func(at: Vector2i) -> bool: return a.map[at] == "c")
	check(crates.size() > 1, "there are crates")
	var box: Vector2i = crates[0]
	var there: Vector3 = a.cell_center(box.x, box.y) + Vector3.UP * (a.level.global_position.y + 0.6)
	h.hits(there + Vector3(0.95, 0, 0), 0.16, Vector3.LEFT)
	await frames(4)
	check(h.gone.has(box) and not h.bodies.has(box), "a scratch in a crate makes no new body")
	h.hits(there + Vector3(0.9, 0, 0), 0.45, Vector3.LEFT)
	await frames(4)
	check(a.map[box] == "c" and h.bodies.has(box), "a shot takes blocks out of a crate")
	var highest: float = h.bodies[box].get_children().map(func(s: CollisionShape3D) -> float: return s.position.y + s.shape.size.y / 2).max()
	check(absf(highest - a.CRATE_H) < 0.01, "and the crate stays as high as the crate was (%.2f m)" % highest)
	for k in 7:
		h.hits(there + Vector3(0.75 - k * 0.25, 0, 0), 0.66, Vector3.LEFT) # with 0.6 exactly as much went as a crate can lose (FALLS), and only a rounding error broke the crate
	await frames(6)
	check(a.map[box] == "." and not h.bodies.has(box), "enough shots, and the crate falls apart")
	# A crate with a hole that slides away takes everything solid along
	a.go_to_floor(7)
	await frames(60)
	check(a.crane != null, "floor 7 hangs from the crane")
	box = a.map.keys().filter(func(at: Vector2i) -> bool: return a.map[at] == "c")[0]
	there = a.cell_center(box.x, box.y) + Vector3.UP * (a.level.global_position.y + 0.4)
	h.hits(there + Vector3(0.9, 0, 0), 0.5, Vector3.LEFT)
	await frames(6)
	check(h.bodies.has(box), "the crate has a hole")
	a.crane.set_loose(box)
	await frames(150)
	var stays: Dictionary = a.ray(there + Vector3(-0.9, 0, 0), there + Vector3(0.9, 0, 0), a.WORLD)
	check(not h.bodies.has(box) and (not stays or stays.collider is RigidBody3D), "and leaves nothing solid behind when the crate slides away")
	a.go_to_floor(3)
	await frames(200)
	# The floor remembers
	var stands: Array = a.map.keys().filter(func(at: Vector2i) -> bool: return a.map[at] == "#" and h.may_fall(at))
	if stands.size() > 1:
		h.hits(a.cell_center(stands[0].x, stands[0].y) + Vector3(0, a.level.global_position.y + 3, 0), 0.4, Vector3.LEFT)
		a.quiet = true
		h.falls(stands[1], Vector3.LEFT)
		a.quiet = false
		await frames(4)
		var kept: PackedByteArray = h.about()
		var had: PackedByteArray = h.gone[stands[0]].duplicate()
		print("     what is gone, packed: ", kept.size(), " bytes")
		a.go_to_floor(3)
		await frames(200)
		check(a.map[stands[1]] == "#" and h.gone.is_empty(), "a new floor is whole")
		h.was = a.Memory.unpack(kept)
		await frames(5)
		check(a.map[stands[1]] == "." and h.gone.get(stands[0], PackedByteArray()) == had, "and the same holes come back, on another machine or when the player comes back")
	# Small bullets need long, a shotgun up close doesn't
	for how: Array in [["pistol", 0, 120, 400], ["pistol", 1, 60, 200], ["pistol", 2, 45, 150], ["sawed_off", 0, 4, 16], ["tesla", 1, 2, 14]]:
		var many: Array = await shoots_down(a, a.Guns.make(how[0], how[1]), 400)
		check(many[1] >= how[2] and many[1] <= how[3], "a wall stands %d shots of %s %d (%d to %d)" % [many[1], how[0], how[1], how[2], how[3]])
	await crawls(a)
	# A big blast tears a cell out of the floor, but only where everybody still gets past
	var opened := 0
	for at: Vector2i in a.map.keys():
		if opened < 3 and Wreck.can_tear(a, at):
			var before_: int = Wreck.list(a).size()
			a.explode(a.cell_center(at.x, at.y) + Vector3.UP * (a.level.global_position.y + 0.3), 4.0)
			opened += int(Wreck.list(a).size() > before_)
			await frames(5)
	check(opened > 0, "a big blast tears a hole into the floor (%d)" % opened)
	# And the player sees the floor below through the hole, not a black plate (the user, 2026-12-31)
	var rooms: Array = a.level.get_meta("opened", [])
	var torn: Array = Wreck.list(a).filter(func(w: Array) -> bool: return w[0] == "hole")
	var blind := torn.filter(func(w: Array) -> bool: return not rooms.any(func(r: Rect2) -> bool: return r.has_point(Vector2(w[1].x, w[1].z))))
	await frames(3)
	check(rooms.size() > 0 and blind.is_empty() and a.level.has_node("below"), "under each of %d holes lies a room (%d)" % [torn.size(), rooms.size()])
	check(a.Worm.Tunnel.around(a, a.level.position.y, a.city.stands_under).all(func(r: Rect2) -> bool: return not rooms.any(func(o: Rect2) -> bool: return r.grow(-0.05).intersects(o.grow(-0.05)))), "and the tower is cut open there")
	a.queue_free()
	await frames(3)

# Enemies come through a hole that saves a long way round (burrow.gd).
func crawls(a) -> void:
	a.go_to_floor(1)
	await frames(200)
	clear(a)
	var h = a.holes
	var up: float = a.level.global_position.y
	var best := []
	for c: Vector2i in a.map:
		for to: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			if a.map[c] == "#" and a.map.get(c + to) == "." and a.map.get(c - to) == "." and h.may_fall(c):
				var long: int = a.path(a.cell_center(c.x + to.x, c.y + to.y), a.cell_center(c.x - to.x, c.y - to.y)).size()
				if not best or long > best[0]:
					best = [long, c, to]
	check(best and best[0] >= 7, "a wall with a long way round (%s)" % [best])
	var c: Vector2i = best[1]
	var way := Vector3(best[2].x, 0, best[2].y)
	var across := Vector3(way.z, 0, way.x)
	var middle: Vector3 = a.cell_center(c.x, c.y) + Vector3.UP * up
	var p = a.player
	var slow := 0
	var clawed := 0
	for high: float in [0.0, 0.5, 1.0]:
		h.gone.erase(c) # the wall is whole again
		h.lumps.erase(c)
		h.slot.erase(c)
		for k in 9:
			for y: float in [0.25, 0.75]:
				for z: float in [-0.25, 0.25]:
					h.hits(middle + way * (k * 0.25 - 1) + across * z + Vector3.UP * (high + y), 0.2, way)
		for k in 9: # what is left of the edges
			h.hits(middle + way * (k * 0.25 - 1) + Vector3.UP * (high + 0.5), 0.56, way)
		await frames(6)
		check(a.map[c] == "#" and h.tunnels.has(c), "a hole a metre wide, %.1f m up, is a way through (%s)" % [high, h.tunnels.get(c)])
		for kind: String in ["walker", "runner", "spitter"]:
			p.position = middle + way * 2.1 # at the mouth of the hole
			p.velocity = Vector3.ZERO
			p.god = kind != "walker"
			p.health = 100
			var e = comes(a, kind, middle - way * 2.6)
			var tall: float = e.hull.shape.height
			var went := 0
			var stays := 0
			var worst := 0.0
			for k in 60 * 25:
				await physics_frame
				if not is_instance_valid(e):
					break
				if e.burrow and e.burrow.inside:
					went += 1
					worst = maxf(worst, absf((e.position - middle).dot(across)))
				elif went and e.parts.is_empty() and not e.rouse and e.getting_up <= 0:
					break
			stays = int(is_instance_valid(e) and not e.burrow and e.stooped.is_empty() and not e.crawling and (e.position - middle).dot(way) > 0.5 and absf(e.position.y - up) < 0.6 and is_equal_approx(e.hull.shape.height, tall) and is_zero_approx(e.hull.rotation.x))
			check(went > 60 and stays, "a %s comes through and stands up on the other side (%d steps in the wall, %s)" % [kind, went, [e.position - middle, e.burrow, e.crawling, e.hull.shape.height] if is_instance_valid(e) else "gone"])
			slow = maxi(slow, went)
			if kind == "walker" and p.health < 100:
				clawed += 1
			clear(a)
			await frames(3)
	check(slow < 60 * 14, "nobody stays in a wall (%.1f s)" % (slow / 60.0))
	check(clawed >= 2, "hands come out of the hole and hurt a player who stands there (%d of 3)" % clawed)
	# Shot in the hole
	p.god = true
	var e = comes(a, "walker", middle - way * 2.6)
	for k in 600:
		await physics_frame
		if e.burrow and e.burrow.inside and e.burrow.far > 0:
			break
	check(e.crawling and e.stooped, "on both hands in the hole")
	e.hurt(999999)
	await frames(40)
	check(not is_instance_valid(e) or e.burrow == null and e.dying <= 0, "an enemy shot in the hole lies in the hole")
	check(h.taken.is_empty(), "and the hole is free for the next enemy")
	clear(a)

func comes(a, kind: String, at: Vector3):
	var e = dummy(a, at, kind)
	e.speed = e.KINDS[kind].speed
	return e

# --- Doorways and windows ---

func doorways() -> void:
	var a: Node3D = load("res://game/arena.tscn").instantiate()
	a.tower_seed = 861501
	root.add_child(a)
	while not a.loaded:
		await process_frame
	a.player.god = true
	a.need_mouse = false
	a.timer = INF
	a.go_to_floor(4)
	await frames(240)
	clear(a)
	var h = a.holes
	var up: float = a.level.global_position.y
	var W: int = a.WORLD
	var kinds: Array = h.frames().keys().map(h.kind)
	check(kinds.count("D") == a.shell.doors.size() + a.shell.veils.size() and kinds.count("W") > 20 and a.shell.doors.size() >= 3, "the floor has door frames and window frames (%d and %d)" % [kinds.count("D"), kinds.count("W")])
	# Bullets chip the lintel, and nothing else happens
	var doors: Array = a.shell.doors.keys().filter(func(c: Vector2i) -> bool: return [1, -1].all(func(k: int) -> bool: return h.may_fall(beside(a, c, k))))
	var c: Vector2i = doors[0]
	var d: Dictionary = a.shell.doors[c]
	var middle: Vector3 = a.cell_center(c.x, c.y) + Vector3.UP * up
	var out: Vector3 = d.along
	var hit: Dictionary = a.ray(middle + out * 1.8 + Vector3.UP * 3.4, middle + Vector3.UP * 3.4, W)
	check(hit and absf((hit.position - middle).dot(out) - 0.5) < 0.05, "a whole lintel stops a shot")
	for k in 4:
		h.bullet(hit.position - out * 0.04, 1.0, -out)
	await frames(4)
	check(c in h.gone and h.gone[c].count(1) == 4 and h.kind(c) == "D" and not d.broken, "bullets take blocks out of the lintel, and the door stands (%d)" % (h.gone[c].count(1) if c in h.gone else 0))
	var chipped: int = h.gone[c].count(1)
	h.bullet(middle + Vector3.UP * 1.2 + out * 0.02, 5.0, -out)
	check(h.gone[c].count(1) == chipped, "a shot at the leaf of the door takes nothing out of the frame")
	var post_at: Vector3 = middle + out.cross(Vector3.UP) * 0.95
	for k in 6:
		h.bullet(post_at + Vector3.UP * (0.6 + k * 0.4) + out * 0.5, 1.0, -out)
	await frames(8)
	check(h.gone[c].count(1) > chipped + 3 and not d.broken, "some bullets in a post leave the door in the frame (%d)" % (h.gone[c].count(1) - chipped))
	check(way_through(a, middle, out), "and the way through is as wide as before")
	# One wall beside falls, and the lintel has nothing to lie on any more
	h.falls(beside(a, c, 1), out)
	await frames(8)
	check(d.broken and h.kind(c) == "" and a.map[c] == "." and a.map[beside(a, c, -1)] == "#", "when a wall beside falls the doorway falls, with the door")
	check(a.ray(middle + out * 1.8 + Vector3.UP * 3.4, middle - out * 1.8 + Vector3.UP * 3.4, W).is_empty(), "and nothing stays in the air")
	check(way_through(a, middle, out) and not a.grid.is_point_solid(c), "and the way is open")
	# A lintel shot to pieces
	c = doors[1]
	middle = a.cell_center(c.x, c.y) + Vector3.UP * up
	d = a.shell.doors[c]
	a.explode(middle + Vector3.UP * 3.4, 3.0)
	await frames(8)
	check(h.kind(c) == "" and d.broken and a.map[c] == ".", "an explosion under the lintel takes the whole doorway")
	# A window: the post goes, the lintel over the post goes, the glass goes, and the pieces of lintel further on stay
	var panes: Array = a.shell.panes.filter(func(p: Dictionary) -> bool: return not p.broken and p.wide > 2.5)
	var p: Dictionary = panes[panes.size() / 2]
	var side: Vector3 = p.out.cross(Vector3.UP)
	var post: Vector3 = p.at + side * (p.wide / 2 + 0.2) + Vector3.UP * up
	var cells: Array = [-0.1, 0.1].map(func(k: float) -> Vector2i: return h.cell_at(post + side * k))
	hit = a.ray(post - p.out * 1.5, post + p.out, W)
	check(hit and absf((hit.position - post).dot(p.out) + 0.25) < 0.03, "a post stops a shot at the front (%s)" % [hit.get("position", post) - post])
	h.bullet(hit.position + p.out * 0.04, 1.0, p.out)
	await frames(4)
	check(cells.all(func(at: Vector2i) -> bool: return h.kind(at) == "W") and not p.broken, "one bullet leaves the window standing")
	var many := 1
	while h.kind(cells[0]) == "W" and many < 60:
		hit = a.ray(post - p.out * 1.5 + side * (many % 2 * 0.2 - 0.1) + Vector3.UP * (many % 4 * 0.12), post + p.out + side * (many % 2 * 0.2 - 0.1) + Vector3.UP * (many % 4 * 0.12), W)
		if hit:
			h.bullet(hit.position + p.out * 0.04, 1.0, p.out)
		many += 1
		await frames(2)
	await frames(10)
	check(h.kind(cells[0]) == "" and many >= 5 and p.broken, "some %d shots bring a post down, with the lintel over the post and the glass (%s)" % [many, [h.kind(cells[0]), p.broken, p.wide, cells, h.cell_at(p.at)]])
	check(a.ray(post - p.out * 1.5 + Vector3.UP * 1.4, post + p.out * 2 + Vector3.UP * 1.4, W).is_empty() or h.kind(cells[1]) == "W", "and nothing solid stays there")
	await stands_on_something(a, "after the post")
	# The floor remembers, and friends who come later see the same
	var kept: PackedByteArray = h.about()
	var there: Array = h.frames().keys()
	a.go_to_floor(4)
	await frames(240)
	h.was = a.Memory.unpack(kept)
	await frames(6)
	var now: Array = h.frames().keys()
	check(there.size() == now.size() and there.all(func(at: Vector2i) -> bool: return at in now) and h.kind(c) == "" and a.map[c] == ".", "the same frames are gone on another machine, or when the player comes back (%d and %d)" % [there.size(), now.size()])
	# Bosses tear pieces out of the parapet, and a window may not stay in the air over such a piece
	p = a.shell.panes.filter(func(q: Dictionary) -> bool: return not q.broken and q.wide > 2.5)[0]
	Wreck.gap(a, p.at + Vector3.UP * (up - p.at.y + 0.6), 3.0)
	await frames(8)
	check(p.broken and h.kind(h.cell_at(p.at)) == "", "a window falls with the parapet")
	# Explosions all around
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for k in 70:
		var all: Array = h.frames().keys()
		var at: Vector2i = all[dice.randi() % all.size()]
		h.hits(a.cell_center(at.x, at.y) + Vector3(dice.randf_range(-1, 1), up + dice.randf_range(1.4, 3.6), dice.randf_range(-1, 1)), 1.3, Vector3.RIGHT)
		await frames(3)
	for at: Vector2i in a.map.keys(): # and many walls and crates with ragged holes
		if a.map[at] in "#c" and dice.randf() < 0.4:
			for k in 3:
				h.hits(a.cell_center(at.x, at.y) + Vector3(dice.randf_range(-1.1, 1.1), up + dice.randf_range(0.2, 3.9), dice.randf_range(-1.1, 1.1)), dice.randf_range(0.3, 0.9), Vector3.RIGHT)
			await frames(1)
	await frames(60)
	check(h.frames().size() < now.size() * 0.75, "most frames can be blown away (%d of %d stand)" % [h.frames().size(), now.size()])
	await stands_on_something(a, "after seventy explosions")
	a.queue_free()
	await frames(3)

func beside(a, c: Vector2i, k: int) -> Vector2i:
	var side: Vector3 = a.shell.doors[c].along.cross(Vector3.UP)
	return c + Vector2i(roundi(side.x), roundi(side.z)) * k

# Whether an enemy fits through the doorway: open once the leaves are gone, and as wide as the cell.
func way_through(a, middle: Vector3, out: Vector3) -> bool:
	var side := out.cross(Vector3.UP)
	return [-0.85, 0.0, 0.85].all(func(u: float) -> bool:
		return [0.3, 1.4, 2.6].all(func(y: float) -> bool:
			var hit: Dictionary = a.ray(middle + out * 1.4 + side * u + Vector3.UP * y, middle - out * 1.4 + side * u + Vector3.UP * y, a.WORLD)
			return not hit or hit.collider.has_meta("door") or hit.collider is RigidBody3D))

# No block of a wall, a crate or a frame hangs in the air: from each block a way of blocks that touch goes down to the floor or the parapet, or on to a whole wall.
func stands_on_something(a, when: String) -> void:
	var h = a.holes
	for k in 400: # one cell in each step
		if h.unsettled.is_empty():
			break
		await physics_frame
	var left := {}
	for c: Vector2i in h.gone:
		for i in 1024 if h.kind(c) else 0:
			if not h.gone[c][i] and (i >> 3 & 15) * h.SIZE < h.top(c):
				left[Vector3i(c.x * 8 + (i & 7), i >> 3 & 15, c.y * 8 + (i >> 7))] = 0
	var queue := []
	for b: Vector3i in left:
		var c := Vector2i(floori(b.x / 8.0), floori(b.z / 8.0))
		var holds: bool = b.y == 0 or b.y == 4 and h.kind(c) == "W"
		for way: Vector2i in a.Floors.WAYS:
			var o := Vector2i(floori((b.x + way.x) / 8.0), floori((b.z + way.y) / 8.0))
			holds = holds or o != c and h.kind(o) != "" and o not in h.gone and b.y * h.SIZE < h.top(o) and not h.air(o)[posmod(b.x + way.x, 8) + 8 * (b.y + 16 * posmod(b.z + way.y, 8))]
		if holds:
			left[b] = 1
			queue.append(b)
	while queue:
		var b: Vector3i = queue.pop_back()
		for way: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]:
			if left.get(b + way, 1) == 0:
				left[b + way] = 1
				queue.append(b + way)
	var loose := {}
	for b: Vector3i in left:
		if not left[b]:
			var c := Vector2i(floori(b.x / 8.0), floori(b.z / 8.0))
			loose[c] = loose.get(c, 0) + 1
	check(loose.is_empty(), "no block hangs in the air %s, of %d in %d cells with holes (%s)" % [when, left.size(), h.gone.size(), loose])

# --- The next floor, from the stairs ---

func upstairs() -> void:
	var a: Node3D = load("res://game/arena.tscn").instantiate()
	a.tower_seed = 861501
	root.add_child(a)
	while not a.loaded:
		await process_frame
	var p = a.player
	p.god = true
	a.need_mouse = false
	a.wave = 3
	a.go_to_floor(3)
	a.timer = INF
	a.to_spawn = 0
	await frames(30)
	clear(a)
	a.alive = 0
	over_at_once(a)
	await frames(200) # the floor has come down and is dressed
	var up: Node3D = a.next
	var site: Node = a.Mason.site_of(up)
	check(site.rests and up.has_meta("dressed") and a.is_up(), "floor 4 hangs over the player")
	var h = a.holes
	var there = a.upper.holes
	var s = a.upper.shell
	var y: float = up.global_position.y
	p.guns.assign([a.Guns.make("rifle")])
	p.loadout.equip(0)
	await frames(3)
	# Near the top of the stairs, with the eyes over the next floor
	var well: Rect2 = a.stairwell(3)
	var stand := Vector3(well.get_center().x, y - 0.4, well.get_center().y)
	var pane: Vector3 = s.panes[0].at - s.panes[0].out * 2
	a.blast(pane + Vector3.UP * (y - a.FLOOR_H - pane.y + 1.0), 6.5, 100)
	check(s.panes.all(func(q: Dictionary) -> bool: return not q.broken) and s.doors.values().all(func(q: Dictionary) -> bool: return not q.broken), "an explosion down here breaks no glass and no door through the stone")
	var shoots := func(at: Vector3, most: int, done: Callable) -> int:
		for k in most:
			p.position = stand
			p.velocity = Vector3.ZERO
			p.drift = Vector3.ZERO
			p.aim = 0.0
			aim(p, at + Vector3(randf_range(-0.1, 0.1), randf_range(-0.1, 0.1), randf_range(-0.1, 0.1)))
			p.camera.force_update_transform()
			p.weapon().ammo = 20
			p.cooldown = 0
			p.shots.shoot(p.weapon())
			await frames(2)
			if done.call():
				return k + 1
		return 0
	var eye: Vector3 = stand + Vector3.UP * (p.camera.global_position.y - p.position.y)
	var sees := func(at: Vector3, near: float) -> bool: # nothing in the way
		var hit: Dictionary = a.ray(eye, at, a.WORLD)
		return not hit or hit.position.distance_to(at) < near
	# Any glass that the player sees
	var panes: Array = s.panes.filter(func(q: Dictionary) -> bool: return not q.broken and sees.call(q.at + Vector3.UP * y, 0.1))
	print("     the player sees %d of %d windows from the stairs" % [panes.size(), s.panes.size()])
	if not panes: # doors and walls hide the windows
		panes = [s.panes[0]]
		eye = panes[0].at + Vector3.UP * y - panes[0].out * 3
		a.pierce(eye, panes[0].at + Vector3.UP * y + panes[0].out)
	else:
		await shoots.call(panes[0].at + Vector3.UP * y, 6, func() -> bool: return panes[0].broken)
	check(panes[0].broken, "a window of the next floor breaks from the stairs")
	# A wall loses blocks, and falls
	eye = stand + Vector3.UP * 1.6
	var walls: Array = site.map.keys().filter(func(c: Vector2i) -> bool: return site.map[c] == "#" and sees.call(a.cell_center(c.x, c.y) + Vector3.UP * (y + 1.4), 1.45))
	check(walls.size() > 2, "the player sees walls up there (%d)" % walls.size())
	var c: Vector2i = walls[0]
	await shoots.call(a.cell_center(c.x, c.y) + Vector3.UP * (y + 1.4), 12, func() -> bool: return there.gone.get(c, PackedByteArray()).count(1) > 6)
	check(there.gone.get(c, PackedByteArray()).count(1) > 6 and h.gone.is_empty(), "bullets take blocks out of a wall up there, and out of no wall down here (%d)" % there.gone.get(c, PackedByteArray()).count(1))
	var falling: Array = site.map.keys().filter(func(at: Vector2i) -> bool: return site.map[at] == "#" and at != c and a.up_there("holes", "may_fall", [at]))
	var wall: Vector2i = falling[0]
	a.explode(a.cell_center(wall.x, wall.y) + Vector3(0, y + 0.9, 0), 4.0)
	a.blast(a.cell_center(wall.x, wall.y) + Vector3(0, y + 0.9, 0), 4.0, 100)
	await frames(20)
	check(site.map[wall] == "." and a.map.get(wall) == a.Floors.generate(a.tower_seed, 3).get(wall), "an explosion brings a wall down up there, and the map of this floor stays")
	# What hangs on a wall falls with the wall, and the lamps there go out
	var hung := {} # wall: how many things
	for m: MultiMeshInstance3D in a.up_there("clings", "hung"):
		for at: Vector2i in m.get_meta("on"):
			if at in falling and at != wall:
				hung[at] = hung.get(at, 0) + m.get_meta("on")[at].filter(func(b: Array) -> bool: return b[3].a < 0).size() # less than 0: against a wall
	var shines: Dictionary = up.get_meta("clings", {})
	for at: Vector2i in falling:
		if at != wall and shines.get(Vector3i(at.x, 0, at.y), []):
			hung[at] = hung.get(at, 0) + 1000
	var both: Array = hung.keys()
	both.sort_custom(func(b: Vector2i, d_: Vector2i) -> bool: return hung[b] > hung[d_])
	both = both.filter(func(at: Vector2i) -> bool: return hung[at] < 1000).slice(0, 2) + both.slice(0, 1)
	var heaps: int = get_nodes_in_group("heaps").size()
	for at: Vector2i in both:
		a.explode(a.cell_center(at.x, at.y) + Vector3(0, y + 0.9, 0), 4.0)
		await frames(12)
	await frames(90)
	check(both.size() == 3 and both.all(func(at: Vector2i) -> bool: return site.map[at] == "."), "three more walls fall up there, with things on the walls %s" % [both.map(func(at: Vector2i) -> int: return hung[at])])
	check(both.all(func(at: Vector2i) -> bool: return shines.get(Vector3i(at.x, 0, at.y), []).is_empty() and a.up_there("clings", "hung").all(func(m: MultiMeshInstance3D) -> bool: return m.get_meta("on").get(at, []).all(func(b: Array) -> bool: return b[3].a >= 0))), "no rag, no chain and no lamp hangs on where the walls were")
	var lies: Array = get_nodes_in_group("heaps").filter(func(m: Node3D) -> bool: return up.is_ancestor_of(m))
	check(lies.size() > heaps and lies.all(func(m: MultiMeshInstance3D) -> bool: return m.position.y < -0.3 and m.get_instance_shader_parameter("going").x > 0.99), "and the rags lie on the floor up there (%d)" % lies.size())
	# A door, a crate and the ceiling
	var door: Vector2i = s.doors.keys().filter(func(at: Vector2i) -> bool: return not s.doors[at].broken)[0]
	var d: Dictionary = s.doors[door]
	var from: Vector3 = d.node.global_position + Vector3.UP * 1.4 + d.along * 1.5
	var hit: Dictionary = a.ray(from, from - d.along * 3, a.WORLD)
	for k in 12:
		a.hits_wall({end = hit.position, what = hit.collider, wall = true}, 60.0, -d.along)
	check(d.broken, "shots break a door up there")
	var crates: Array = site.map.keys().filter(func(at: Vector2i) -> bool: return site.map[at] == "c")
	if crates:
		for k in 9:
			h.shot(a.cell_center(crates[0].x, crates[0].y) + Vector3(0.9 - k * 0.22, y + 0.6, 0), 0.7, Vector3.LEFT)
			await frames(2)
		await frames(6)
	check(crates.is_empty() or site.map[crates[0]] == ".", "a crate falls apart up there (%d crates)" % crates.size())
	var panel: Vector2i = s.covered.keys()[s.covered.size() / 2]
	for k in 5:
		a.wears({end = a.cell_center(panel.x, panel.y) + Vector3.UP * (y + a.WALL_H), what = s.roof}, {damage = 60}, Vector3.UP)
	check(panel not in s.covered, "a panel of the ceiling comes down up there")
	check(a.level != up and a.holes == h and a.wave == 3 and a.next == up and a.shell == a.level.get_node_or_null("shell"), "and the player is still on this floor")
	await frames(30)
	# The player arrives
	var gone: PackedByteArray = there.gone[c].duplicate()
	var many: int = there.gone.size()
	p.position = a.by_stairs(0, 0) + Vector3.UP * (y + 0.1)
	a.enter_next()
	a.timer = INF
	await frames(30)
	clear(a)
	check(a.holes == there and a.holes.gone.get(c) == gone and a.holes.gone.size() == many and a.upper.is_empty(), "the holes are still there when the player arrives (%d cells)" % many)
	check(a.map[wall] == "." and not a.grid.is_point_solid(wall) and a.map[c] == "#", "the wall that fell stays down, and the way is open")
	check((crates.is_empty() or a.map[crates[0]] == "." and not a.grid.is_point_solid(crates[0])) and d.broken and panes[0].broken and panel not in a.shell.covered, "so do the crate, the door, the window and the ceiling")
	var before: int = a.holes.gone.values().reduce(func(all: int, one: PackedByteArray) -> int: return all + one.count(1), 0)
	a.holes.hits(a.cell_center(c.x, c.y) + Vector3.UP * (y + 2.0) , 1.0, Vector3.RIGHT)
	check(a.holes.gone.values().reduce(func(all: int, one: PackedByteArray) -> int: return all + one.count(1), 0) > before, "and more breaks where the player broke something before")
	await stands_on_something(a, "after the climb")
	check(lies.all(func(m: Variant) -> bool: return is_instance_valid(m) and a.level.is_ancestor_of(m)), "and the rags still lie there")
	# The floor after that is whole
	a.to_spawn = 0
	clear(a)
	a.alive = 0
	if a.goal:
		a.goal.finish(true)
	a.floor_cleared()
	await frames(200)
	check(a.next and a.is_up() and a.upper.holes != a.holes and a.upper.holes.gone.is_empty(), "and the floor after that has no holes")
	# The player shoots at the floor after that, falls down a floor and comes back
	y = a.next.global_position.y
	var next_map: Dictionary = a.upper.map
	falling = next_map.keys().filter(func(at: Vector2i) -> bool: return next_map[at] == "#" and a.up_there("holes", "may_fall", [at]))
	wall = falling[0]
	a.explode(a.cell_center(wall.x, wall.y) + Vector3(0, y + 0.9, 0), 4.0)
	await frames(30)
	var had: int = a.upper.holes.gone.size()
	check(next_map[wall] == ".", "a wall falls on floor 5")
	var old: Array = [a.next]
	var dark: Node = a.mason.ask(3, {remembered = true, dark = true})
	old.append(a.come_to(dark))
	a.next = null
	for floor_of: Node3D in old:
		a.mason.clear_away(floor_of)
	await frames(60)
	check(a.wave == 3 and a.upper.is_empty(), "the player is a floor down")
	a.go_to_floor(4)
	a.timer = INF
	a.to_spawn = 0
	await frames(30)
	clear(a)
	a.alive = 0
	if a.goal:
		a.goal.finish(true)
	a.floor_cleared()
	await frames(260)
	check(a.is_up() and a.wave == 4 and a.upper.map[wall] == "." and a.upper.holes.gone.size() >= had - 1, "and the wall on floor 5 is still down when the player comes back (%d of %d cells with holes)" % [a.upper.holes.gone.size(), had])
	a.queue_free()
	await frames(3)

# One dash of the iron coffin goes through a wall (the user), and through the wall of a doorway, but never out of the tower.
func dashes() -> void:
	var a: Node3D = load("res://game/arena.tscn").instantiate()
	a.tower_seed = tower()
	root.add_child(a)
	while not a.loaded:
		await process_frame
	a.need_mouse = false
	a.timer = INF
	var c: Vector2i = await fresh_wall(a)
	var p = a.player
	p.god = true
	var m = p.Kit.Mech.new()
	m.arena = a
	a.game.add_child(m)
	m.comes_down(m.lands_at(p.position + Vector3(-1, 0, 0)))
	p.kit.flying.append(m)
	while m.mood != "open":
		await physics_frame
	await frames(30)
	m.board()
	while not m.worn():
		await physics_frame
	var wall: Vector3 = a.cell_center(c.x, c.y)
	p.position = Vector3(wall.x - 3.2, p.position.y, wall.z)
	p.rotation.y = -PI / 2
	await frames(20)
	var before: bool = a.map[c] == "#"
	m.ram(Vector2(0, -1))
	await frames(60)
	check(before and a.map[c] == "." and p.position.x > wall.x + 0.8 and p.suit == m, "one dash, and the coffin is through the wall (from %.1f to %.1f, the wall at %.1f)" % [wall.x - 3.2, p.position.x, wall.x])
	# And out over the edge of the tower (test_overboard.gd)
	var edge: Array = a.map.keys().filter(func(at: Vector2i) -> bool: return a.map[at] == "." and a.map.get(at + Vector2i.LEFT, " ") == " " and [1, 2].all(func(k: int) -> bool: return a.map.get(at + Vector2i.RIGHT * k) == "."))
	if edge:
		var at: Vector3 = a.cell_center(edge[0].x, edge[0].y)
		p.position = Vector3(at.x + 2.5, p.position.y, at.z)
		p.rotation.y = PI / 2
		await frames(int(m.RAM.again * 60) + 20)
		m.ram(Vector2(0, -1))
		await frames(60)
		check(m.over.falls() and a.is_roof(p.position), "and at the edge of the tower the dash carries the coffin out (%s)" % m.over.how)
	a.queue_free()
	await frames(3)

# --- How long a wall stands ---

# A wall with open floor on the left and on the right, whole again, and the player three metres in front of the wall.
func fresh_wall(a) -> Vector2i:
	a.go_to_floor(1)
	await frames(30)
	while not a.level.has_meta("dressed"):
		await frames(1)
	clear(a)
	a.timer = INF
	var h = a.holes
	var cells: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "#" and h.may_fall(c) and [1, 2].all(func(k: int) -> bool: return a.map.get(c + Vector2i.LEFT * k) in [".", "S"]))
	var c: Vector2i = cells[0]
	a.player.position = a.cell_center(c.x, c.y) + Vector3(-4, a.level.global_position.y, 0)
	a.player.velocity = Vector3.ZERO
	return c

# Shoots at what is left of the lower two metres until the wall comes down, like a player who wants to get through. Returns [blocks for each of the first five shots, shots until the wall is down].
func shoots_down(a, g: Dictionary, most := 700) -> Array:
	var c: Vector2i = await fresh_wall(a)
	var p = a.player
	var h = a.holes
	p.guns.assign([g])
	p.loadout.equip(0)
	await frames(3)
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	var stand: Vector3 = p.position
	var corner: Vector3 = Vector3(c.x, 0, c.y) * a.CELL + Vector3.UP * a.level.global_position.y
	var first := 0
	var shots := 0
	var missed := 0
	while a.map[c] == "#" and shots < most:
		var left := []
		for k in 64:
			var lump := Vector3i(k & 3, k >> 2 & 3, k >> 4)
			if h.lumps.get(c, h.whole(c))[h.index(lump)] > 3: # what a bullet meets
				left.append(corner + (Vector3(lump) + Vector3.ONE / 2) * 0.5)
		p.position = stand # a big gun pushes the player back
		p.velocity = Vector3.ZERO
		p.drift = Vector3.ZERO
		p.aim = 0.0 # from the hip: with the sights up a shot goes where the gun still points after the last kick, and guns that kick hard miss the wall
		for k in 30: # a lump that a bullet reaches from here
			if not left:
				break
			var at: Vector3 = left.pop_at(dice.randi() % left.size())
			var hit: Dictionary = a.ray(p.camera.global_position, at, a.WORLD)
			if hit and a.cell_of(hit.position + (at - hit.position).normalized() * 0.04) == c:
				aim(p, at)
				break
		p.camera.force_update_transform()
		var ends: Dictionary = p.shots.trace(p.aim_way(), 0)
		if a.cell_of(ends.end + p.aim_way() * 0.04) != c:
			missed += 1
		g.ammo = maxi(g.stats.mag, 1) - shots % maxi(g.stats.mag, 1)
		p.cooldown = 0
		p.shots.shoot(g)
		shots += 1
		if shots == 5:
			await frames(1)
			first = h.gone[c].count(1) if c in h.gone else 0
		await frames(3 if g.stats.get("mode", "bullet") == "bullet" and not g.stats.has("nail") else 25)
	if missed > shots / 10:
		print("     %d of %d shots didn't go into the wall" % [missed, shots])
	return [first / 5.0 if shots >= 5 else -1.0, shots if a.map[c] != "#" else -1]

func table() -> void:
	var a: Node3D = load("res://game/arena.tscn").instantiate()
	a.tower_seed = tower()
	root.add_child(a)
	while not a.loaded:
		await process_frame
	a.player.god = true
	a.need_mouse = false
	var only: PackedStringArray = OS.get_cmdline_user_args().slice(1)
	print("ROW | gun | damage | blocks a shot | blocks a second | shots until the wall is down | seconds, with reloading | rounds the gun has")
	for id: String in a.Guns.ALL:
		if only and id not in only:
			continue
		for fit: String in [""] + ["switch", "slug", "dragon", "cursed", "fanning", "pillow", "dynamite", "jar", "stone"].filter(func(f: String) -> bool: return a.Guns.FITS[f].gun == id):
			for level in 3 if not fit else 2:
				var g: Dictionary = a.Guns.make(id, level, fit)
				var s: Dictionary = g.stats
				var many: Array = await shoots_down(a, g, 700 if s.get("mode", "bullet") == "bullet" else 40)
				var delay: float = s.get("fan", s.delay) * (0.5 if s.has("ramp") else 1.0)
				var secs: float = many[1] * delay + ceili(float(many[1]) / maxi(s.mag, 1) - 1) * s.reload
				print("ROW | %s%s %d | %d%s%s | %s | %s | %s | %s | %d" % [id, " " + fit if fit else "", level, s.damage, " x %d" % s.pellets if s.has("pellets") else "", ", blast %.1f" % s.blast if s.has("blast") else "",
					"%.1f" % many[0] if many[0] >= 0 else "-", "%.0f" % (many[0] / delay) if many[0] >= 0 else "-", many[1] if many[1] > 0 else "stands", "%.1f" % secs if many[1] > 0 else "-", s.mag + s.reserve])
	for blast: Array in [["blast 1.2", 1.2], ["blast 2.5", 2.5], ["grenade, 3.5", 3.5], ["dynamite 4.4", 4.4], ["blast 6", 6.0]]:
		var c: Vector2i = await fresh_wall(a)
		var many := 0
		while a.map[c] == "#" and many < 60:
			a.explode(a.cell_center(c.x, c.y) + Vector3(-1.05, a.level.global_position.y + 0.9, [0.0, 0.6, -0.6][many % 3]), blast[1])
			many += 1
			await frames(6)
		print("ROW | %s | | | | %s" % [blast[0], many if a.map[c] != "#" else "stands"])
	a.queue_free()
	await frames(3)
