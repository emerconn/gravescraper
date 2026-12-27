extends "res://test/test_fps.gd"
# "holes": walls that break block by block (holes.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_holes.gd -- holes

const Floors := preload("res://game/floors.gd")
const Wreck := preload("res://game/wreck.gd")

func _initialize() -> void:
	await holes()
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
	var began := Time.get_ticks_usec()
	h.solid(c)
	print("     new shapes for one cell: ", h.shapes[c].size(), " boxes in ", Time.get_ticks_usec() - began, " us")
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
	h.hits(there + Vector3(0.9, 0, 0), 0.3, Vector3.LEFT)
	await frames(4)
	check(h.gone.has(box) and a.map[box] == "c" and h.shapes[box].size() > 0, "a shot takes blocks out of a crate")
	var highest: float = h.shapes[box].map(func(s: CollisionShape3D) -> float: return s.position.y + s.shape.size.y / 2).max()
	check(absf(highest - a.CRATE_H) < 0.01, "and the crate stays as high as the crate was (%.2f m)" % highest)
	for k in 7:
		h.hits(there + Vector3(0.75 - k * 0.25, 0, 0), 0.6, Vector3.LEFT)
	await frames(6)
	check(a.map[box] == "." and not h.shapes.has(box), "enough shots, and the crate falls apart")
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
	# A big blast tears a cell out of the floor, but only where everybody still gets past
	var opened := 0
	for at: Vector2i in a.map.keys():
		if opened < 3 and Wreck.can_tear(a, at):
			var before_: int = Wreck.list(a).size()
			a.explode(a.cell_center(at.x, at.y) + Vector3.UP * (a.level.global_position.y + 0.3), 4.0)
			opened += int(Wreck.list(a).size() > before_)
			await frames(5)
	check(opened > 0, "a big blast tears a hole into the floor (%d)" % opened)
	a.queue_free()
	await frames(3)
