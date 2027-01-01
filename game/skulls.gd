extends "res://game/job.gd"
# THE WALL OF BONES, the objective of the catacombs: three skulls are missing from a wall of skulls. One lies on a shrine, one on a pile of bones, and one sits over the head of an enemy, who
# loses the skull with the head or the life. The skulls are things like any other (`relic` in loose.gd), so F takes a skull and V throws a skull, also right into a hole of the wall. With each
# skull the eyes of the wall light up further, and with the third the wall laughs and throws everybody around off the feet.

const Loose := preload("res://game/loose.gd")
const KIND := "relic"
const MANY := 3
const HIGH := 1.5 # the holes, over the floor
const OUT := 0.36 # how far the bones stand out of the wall
const ROWS := 8
const ROW := 0.36
const PITCH := 0.29 # from one skull to the next
const SNAPS := 0.62 # metres from a hole in which a thrown skull goes in
const LAUGHS := 3.4 # seconds
const GONE := 3.0 # seconds that a skull is nowhere, or where nobody can go, until the skull lies in the old place again
const EMBER := "ff7a28"

var wall := Node3D.new() # z points out of the wall
var wide := 1.8
var along: Array[float] = [] # where the holes are, sideways
var cells: Array[Vector2i] = [] # before the wall
var filled: Array[bool] = [false, false, false]
var lies: Array[Vector3] = [] # where the first two skulls lie at first,
var looks: Array[float] = [] # and which way the two skulls look
var set_in: Array[Node3D] = [] # the skulls in the holes
var spots := [] # where the eyes of all skulls are
var eyes: MultiMesh
var seen := 0.0 # how many eyes are lit
var jaws := Node3D.new()
var lamp: OmniLight3D
var stolen := true # a skull is still with an enemy
var thief := 0 # the tag of that enemy
var mask: Node3D
var mask_at := Vector3.ZERO
var gone := 0.0

func builds(plan: Dictionary, taken: Dictionary, b: Arena.Mason.Site) -> void:
	var back := stretch(plan, taken)
	var middle: Vector3 = (arena.cell_center(cells[0].x, cells[0].y) + arena.cell_center(cells[-1].x, cells[-1].y)) / 2
	var out := -Vector3(back.x, 0, back.y) if back else Vector3.BACK
	wall.position = middle - out * (Arena.CELL / 2 if back else 0.0)
	wall.rotation.y = atan2(out.x, out.z)
	add_child(wall)
	wide = cells.size() * Arena.CELL - 0.2
	along.assign([-1.45, 0.0, 1.45] if wide > 4 else [-0.56, 0.0, 0.56])
	bones()
	if b.tired(): await b.go
	var shrine_at := away(plan, taken, true)
	var side := wall_by(plan, shrine_at)
	var front := -Vector3(side.x, 0, side.y) if side else Vector3.BACK
	shrine(arena.cell_center(shrine_at.x, shrine_at.y) - front * (0.55 if side else 0.0), front)
	if b.tired(): await b.go
	var pile_at := away(plan, taken, false)
	pile(arena.cell_center(pile_at.x, pile_at.y))

# A place far from the wall of bones and from the other places.
func away(plan: Dictionary, taken: Dictionary, by_wall: bool) -> Vector2i:
	var all := places(plan, taken, 5, by_wall)
	var room := func(at: Vector2i) -> float: return (cells + solid).reduce(func(least: float, other: Vector2i) -> float: return minf(least, Vector2(other - at).length()), 99.0)
	var best: Vector2i = all.reduce(func(a: Vector2i, b: Vector2i) -> Vector2i: return a if room.call(a) >= room.call(b) else b)
	for at in all:
		if at != best:
			taken.erase(at)
	solid.append(best)
	return best

# Three cells in a row along a straight wall, or as many as there are. Says which way the wall is.
func stretch(plan: Dictionary, taken: Dictionary) -> Vector2i:
	for many in [3, 1]:
		var found := []
		for at: Vector2i in plan:
			for way: Vector2i in Floors.WAYS:
				var side := Vector2i(way.y, way.x)
				if range(many).all(func(k: int) -> bool:
					var c: Vector2i = at + side * (k - many / 2)
					return plan.get(c, " ") == "." and plan.get(c + way, " ") == "#" and c not in taken and not Floors.kept_clear(c, number) and plan.get(c - way, " ") in ".S"):
					found.append([at, way, side])
		if found:
			var one: Array = found[rng.randi() % found.size()]
			for k in many:
				cells.append(one[0] + one[2] * (k - many / 2))
				taken[cells[-1]] = one[1] # nothing else hangs on the wall there
			return one[1]
	cells.assign(places(plan, taken, 1, true))
	return wall_by(plan, cells[0])

func bones() -> void:
	var d := Arena.Dressing.new({}, rng.randi())
	d.edge = 0.012
	var half := wide / 2
	for box: Array in [[Vector3(wide, 3.5, 0.1), Vector3(0, 1.75, 0.05), "17130e"], [Vector3(wide, 0.34, OUT + 0.1), Vector3(0, 0.17, OUT / 2 + 0.05), "4c483c"], [Vector3(wide, 0.24, OUT + 0.14), Vector3(0, 3.5, OUT / 2 + 0.07), "4c483c"],
			[Vector3(0.24, 3.4, OUT + 0.12), Vector3(-half + 0.12, 1.7, OUT / 2 + 0.06), "5b5648"], [Vector3(0.24, 3.4, OUT + 0.12), Vector3(half - 0.12, 1.7, OUT / 2 + 0.06), "5b5648"]]:
		d.add(box[0], box[1], d.paint(box[2]))
	var ivory := ["82765a", "74694e", "8c8064", "665b42"]
	var jaw := Arena.Dressing.new({}, 1)
	jaw.edge = 0.012
	var across := floori((wide - 0.56) / PITCH)
	for row in ROWS:
		var y := 0.34 + ROW * (row + 0.5) + 0.02
		for k in across:
			var x := (k - (across - 1) / 2.0) * PITCH + (0.07 if row % 2 else -0.07)
			if along.any(func(hole: float) -> bool: return absf(x - hole) < 0.34 and absf(y - HIGH) < 0.36):
				continue
			var at := Vector3(x + rng.randf_range(-0.015, 0.015), y, OUT - rng.randf_range(0.0, 0.05))
			var turn := Vector3(0, rng.randf_range(-0.22, 0.22), rng.randf_range(-0.12, 0.12))
			var way := Basis.from_euler(turn)
			var color: String = ivory[rng.randi() % 4]
			for box: Array in [[Vector3(0.225, 0.17, 0.2), Vector3(0, 0.04, -0.06), color], [Vector3(0.17, 0.06, 0.16), Vector3(0, -0.06, -0.05), color], [Vector3(0.064, 0.06, 0.02), Vector3(-0.055, 0.015, 0.035), "0e0a08"],
					[Vector3(0.064, 0.06, 0.02), Vector3(0.055, 0.015, 0.035), "0e0a08"], [Vector3(0.028, 0.036, 0.02), Vector3(0, -0.035, 0.035), "0e0a08"]]:
				d.add(box[0], at + way * box[1], d.paint(box[2]), turn)
			jaw.add(Vector3(0.135, 0.05, 0.14), at + way * Vector3(0, -0.115, -0.035), jaw.paint(ivory[(k + row) % 4]), turn)
			for side: float in [-0.055, 0.055]:
				spots.append(Transform3D(way, at + way * Vector3(side, 0.015, 0.047)))
		for k in int(wide * 5.5): # the ends of long bones between two rows
			if along.any(func(hole: float) -> bool: return absf(-half + 0.3 + (wide - 0.6) * k / (wide * 5.5) - hole) < 0.34 and absf(y + ROW / 2 - HIGH) < 0.3):
				continue
			d.add(Vector3.ONE * rng.randf_range(0.07, 0.11), Vector3(-half + 0.3 + (wide - 0.6) * k / (wide * 5.5), y + ROW / 2 + rng.randf_range(-0.012, 0.012), OUT - rng.randf_range(0.02, 0.1)), d.paint(ivory[rng.randi() % 4]),
				Vector3(0, 0, rng.randf() * 1.5))
	for hole in along:
		for box: Array in [[Vector3(0.5, 0.5, 0.06), Vector3(0, 0, 0.13), "0a0705"], [Vector3(0.62, 0.07, 0.24), Vector3(0, -0.27, OUT - 0.08), "5b5648"], [Vector3(0.62, 0.07, 0.24), Vector3(0, 0.27, OUT - 0.08), "5b5648"],
				[Vector3(0.07, 0.5, 0.24), Vector3(-0.275, 0, OUT - 0.08), "5b5648"], [Vector3(0.07, 0.5, 0.24), Vector3(0.275, 0, OUT - 0.08), "5b5648"],
				[Vector3(0.5, 0.025, 0.03), Vector3(0, -0.24, OUT + 0.04), "b08a3a"], [Vector3(0.5, 0.025, 0.03), Vector3(0, 0.24, OUT + 0.04), "b08a3a"]]:
			d.add(box[0], box[1] + Vector3(hole, HIGH, 0), d.paint(box[2], 0.7 if box[2] == "b08a3a" else 0.0))
		var skull := Loose.look(KIND)
		skull.position = Vector3(hole, HIGH - 0.03, OUT - 0.12)
		skull.rotation.y = PI # a skull looks along -z
		skull.scale = Vector3.ONE * 1.35
		skull.hide()
		wall.add_child(skull)
		set_in.append(skull)
	for side: float in [-1.0, 1.0]: # a candle on each pillar
		for k in 3:
			var at := Vector3(side * (half - 0.12) + (k - 1) * 0.07, 0.34 + 0.06 + 0.05 * (k % 2), OUT + 0.02)
			d.add(Vector3(0.05, 0.12 + 0.1 * (k % 2), 0.05), at, d.paint("d8cfb4"))
			d.add(Vector3(0.026, 0.06, 0.026), at + Vector3.UP * (0.1 + 0.05 * (k % 2)), d.lit("ffb040", 3.0))
	Arena.batch(wall, d.boxes)
	wall.add_child(jaws)
	Arena.batch(jaws, jaw.boxes)
	Arena.hard(wall, [[Vector3(0, 1.75, OUT / 2), Vector3(wide, 3.5, OUT)]])
	eyes = Arena.many_of(Arena.box_mesh(Vector3(0.05, 0.045, 0.02)), spots.size(), "", 0)
	wall.add_child(Arena.drawn(eyes, Arena.glow(Color(EMBER), 4.0)))
	lamp = Arena.lamp_of(Color(EMBER), 7.5, 0.5, Vector3(0, 1.7, 1.5))
	wall.add_child(lamp)

# A block of stone with an arch, a cloth and candles, and the skull in the middle.
func shrine(here: Vector3, front: Vector3) -> void:
	var root := Node3D.new()
	root.position = here
	root.rotation.y = atan2(front.x, front.z)
	add_child(root)
	var d := Arena.Dressing.new({}, rng.randi())
	for box: Array in [[Vector3(1.3, 0.14, 0.8), Vector3(0, 0.07, 0), "4c483c"], [Vector3(1.0, 0.84, 0.56), Vector3(0, 0.56, 0), "5b5648"], [Vector3(1.14, 0.1, 0.68), Vector3(0, 1.0, 0), "6a6454"], [Vector3(0.44, 0.012, 0.7), Vector3(0, 1.056, 0), "5a1620"],
			[Vector3(0.44, 0.42, 0.012), Vector3(0, 0.84, 0.346), "5a1620"], [Vector3(0.14, 1.0, 0.3), Vector3(-0.48, 1.55, -0.16), "5b5648"], [Vector3(0.14, 1.0, 0.3), Vector3(0.48, 1.55, -0.16), "5b5648"],
			[Vector3(1.1, 0.16, 0.34), Vector3(0, 2.1, -0.16), "6a6454"], [Vector3(0.7, 0.14, 0.3), Vector3(0, 2.24, -0.16), "6a6454"], [Vector3(0.84, 1.0, 0.06), Vector3(0, 1.55, -0.28), "17130e"]]:
		d.add(box[0], box[1], d.paint(box[2]))
	for k in 6:
		var tall := rng.randf_range(0.08, 0.24)
		var at := Vector3([-0.4, -0.32, -0.27, 0.27, 0.34, 0.42][k], 1.05 + tall / 2, rng.randf_range(0.05, 0.24))
		d.add(Vector3(0.055, tall, 0.055), at, d.paint("d8cfb4"))
		d.add(Vector3(0.028, 0.065, 0.028), at + Vector3.UP * (tall / 2 + 0.04), d.lit("ffb040", 3.0))
	Arena.batch(root, d.boxes)
	Arena.hard(root, [[Vector3(0, 0.53, 0), Vector3(1.1, 1.06, 0.66)], [Vector3(0, 1.6, -0.2), Vector3(1.1, 1.2, 0.3)]])
	lies.append(root.transform * Vector3(0, 1.065, 0.06))
	looks.append(root.rotation.y + PI)

# A heap of bones and skulls in the middle of the way, and the skull on top.
func pile(here: Vector3) -> void:
	var root := Node3D.new()
	root.position = here
	root.rotation.y = rng.randf() * TAU
	add_child(root)
	var d := Arena.Dressing.new({}, rng.randi())
	d.edge = 0.012
	for k in 90: # bones from the outside in
		var far := 0.95 * sqrt(1 - k / 90.0)
		var way := k * 2.4
		var high := 0.72 * (1 - far / 0.95)
		d.add(Vector3(rng.randf_range(0.05, 0.08), rng.randf_range(0.05, 0.08), rng.randf_range(0.3, 0.5)), Vector3(cos(way) * far, high + 0.05, sin(way) * far), d.paint(["a89a78", "9a8c6a", "8a7c5c", "6e6248"][k % 4]),
			Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, 0))
	d.add(Vector3(1.0, 0.36, 1.0), Vector3(0, 0.18, 0), d.paint("3a3324"), Vector3(0, 0.6, 0))
	d.add(Vector3(0.56, 0.36, 0.56), Vector3(0, 0.5, 0), d.paint("4a4230"), Vector3(0, 0.2, 0))
	for k in 11:
		var way := TAU * k / 11
		var far := 0.34 if k % 2 else 0.62
		d.skull(Vector3(cos(way) * far, 0.44 if k % 2 else 0.2, sin(way) * far), Vector3(rng.randf_range(-0.3, 0.3), -way - PI / 2 + rng.randf_range(-0.4, 0.4), rng.randf_range(-0.3, 0.3)))
	Arena.batch(root, d.boxes)
	Arena.hard(root, [[Vector3(0, 0.2, 0), Vector3(1.3, 0.4, 1.3)], [Vector3(0, 0.38, 0), Vector3(0.6, 0.76, 0.6)]])
	lies.append(here + Vector3.UP * 0.77)
	var way: Vector3 = arena.cell_center(Arena.stairs_of(number).cells.get_center().x, Arena.stairs_of(number).cells.get_center().y) - here # towards the player who comes up
	looks.append(atan2(-way.x, -way.z))

func block() -> void:
	super()
	for at in cells:
		arena.half_full(arena.cell_center(at.x, at.y))

# --- Where the skulls are ---

func begins() -> void:
	for i in lies.size():
		if not arena.loose.things.has(900 + i):
			puts(i)

# number: the same on every machine.
func puts(i: int) -> void:
	var b: RigidBody3D = arena.loose.made(KIND)
	b.freeze = true
	b.set_meta("number", 900 + i)
	add_child(b)
	b.position = lies[i] + Vector3.UP * (Loose.size_of(KIND).y / 2 + 0.004)
	b.rotation.y = looks[i]
	arena.loose.things[900 + i] = b

func lying() -> Array:
	return arena.loose.things.values().filter(func(b: Variant) -> bool: return is_instance_valid(b) and not b.is_queued_for_deletion() and b.get_meta("thing") == KIND)

func holding() -> bool:
	return arena.player.lug.kind == KIND

func placed() -> int:
	return filled.count(true)

func hole(i: int) -> Vector3:
	return wall.global_transform * Vector3(along[i], HIGH, OUT)

# --- What the player has to do ---

func line() -> String:
	return "PUT THE SKULLS BACK  %d OF %d" % [placed(), MANY]

func share() -> float:
	return placed() / float(MANY)

func next_place() -> Variant:
	if holding():
		return [wall.global_transform * Vector3(0, 2.3, 0.5), "WALL OF BONES", 2.5]
	var all := lying().map(func(b: Node3D) -> Array: return [b.global_position + Vector3.UP * 0.5, "MISSING SKULL", 2.5])
	if is_instance_valid(mask) and mask.is_inside_tree():
		all.append([mask.global_position + Vector3.UP * 0.5, "STOLEN SKULL", 3.0])
	var best: Variant = null
	for one: Array in all:
		if best == null or one[0].distance_to(arena.player.position) < best[0].distance_to(arena.player.position):
			best = one
	return best

func at_hole() -> int:
	var best := -1
	for i in MANY if holding() else 0:
		if not filled[i] and is_at(hole(i), 2.1, 0.35) and (best < 0 or hole(i).distance_to(arena.player.position) < hole(best).distance_to(arena.player.position)):
			best = i
	return best

func prompt() -> String:
	return "[F] PUT THE SKULL BACK" if at_hole() >= 0 else ""

func use() -> void:
	var i := at_hole()
	if i >= 0:
		arena.player.lug.empties()
		arena.player.body.speed += Vector3(0, 0.1, -0.8)
		acts([i])

func does(v: Array) -> void:
	if arena.Coop.fits(v, [TYPE_INT]) and v[0] in range(MANY) and not filled[v[0]]:
		goes_in(v[0])

func runs(delta: float) -> void:
	lights(delta)
	if is_instance_valid(mask) and mask.is_inside_tree():
		mask_at = mask.global_position
	if not leads():
		return
	if stolen:
		steals()
	for b: RigidBody3D in lying(): # thrown at the wall, or out of the world
		for i in MANY:
			if not filled[i] and not b.freeze and b.global_position.distance_to(hole(i)) < SNAPS:
				arena.loose.takes(b)
				goes_in(i)
				break
		if b.is_queued_for_deletion() or b.freeze:
			continue
		var cell: Vector2i = arena.cell_of(b.global_position) # on a sill, in a wall, or next to no free floor
		var lost: bool = arena.map.get(cell, " ") in " #" or not Floors.WAYS.any(func(way: Vector2i) -> bool: return arena.map.get(cell + way, " ") in ".S")
		b.set_meta("lost", b.get_meta("lost", 0.0) + delta if lost else 0.0)
		if b.global_position.y < to_global(Vector3.ZERO).y - 2 or b.get_meta("lost") > GONE:
			arena.loose.takes(b)
	var held := people().filter(func(p: Node3D) -> bool: return p.lug.kind == KIND if p == arena.player else p.loose.has(p.LOOSE.find("thing"))).size()
	gone = gone + delta if placed() + lying().size() + held + int(stolen) < MANY else 0.0
	if gone > GONE: # no skull is ever lost
		gone = 0.0
		arena.loose.sends(randi_range(1000, 1 << 30), KIND, 0, Transform3D(Basis(), to_global(lies[randi() % lies.size()]) + Vector3.UP * 0.25), Vector3.ZERO, Vector3.ZERO)
	if placed() == MANY and clock > 1:
		finish()

# One enemy wears the skull over the head. When the enemy is dead, or the head is gone, the skull falls down there.
func steals() -> void:
	if thief == 0:
		var all: Array = get_tree().get_nodes_in_group("enemies").filter(func(e: Node3D) -> bool:
			return e.kind in ["walker", "runner", "brute"] and e.health > 0 and not e.parts and e.pieces.size() > 1 and not e.pieces[1].has("gone") and not e.gear and e.rising < 1.0)
		if all:
			wears(all.pick_random())
		return
	var e: Variant = arena.coop.anyone(thief) if arena.coop else by_tag(thief)
	if not e or not is_instance_valid(e) or e.health <= 0 or not is_instance_valid(mask) or not mask.is_inside_tree():
		Arena.rid(mask)
		mask = null
		thief = 0
		stolen = false
		arena.loose.sends(randi_range(1000, 1 << 30), KIND, 0, Transform3D(Basis(), Vector3(mask_at.x, maxf(mask_at.y, global_position.y + 0.3), mask_at.z)), Vector3(randf_range(-1, 1), 3.2, randf_range(-1, 1)), Vector3(4, 2, 3))
		arena.play_for_all("bare_bone", mask_at, 0.8, 2)

func by_tag(tag: int) -> Variant:
	for e: Node3D in get_tree().get_nodes_in_group("enemies"):
		if e.tag == tag:
			return e
	return null

func wears(e: Node3D) -> void:
	thief = e.tag
	mask = Loose.look(KIND)
	mask.scale = Vector3.ONE * 1.75 # over the whole head
	mask.position = Vector3(0, 0.03, -0.02)
	e.pieces[1].mesh.add_child(mask)
	mask_at = mask.global_position
	arena.play("stone_teeth", mask_at, 0.9, 2, e)

# --- The wall ---

func goes_in(i: int) -> void:
	filled[i] = true
	set_in[i].show()
	var here := hole(i)
	sorts(here)
	arena.play_for_all("stone_socket", here, 0.85, 3)
	arena.play_for_all("hold_bone", here, 0.7, 4)
	arena.play("eyes_open", here, 0.85, 3)
	arena.play("crowd_gasp", here, 0.6, 2)
	arena.play("car_whispers", here, 0.72, 4)
	arena.player.rattle(0.55)
	arena.only_here(func() -> void:
		for k in 7: # dust falls out of the wall and from the ceiling
			var at := wall.global_transform * Vector3((k - 3) * wide / 7, 3.7 if k % 2 else 2.0, OUT + 0.15 + 0.4 * (k % 2))
			var dust = arena.burst(at, Color("7a705a"), 14, 0.07 if k % 2 else 0.045)
			dust.direction = Vector3.DOWN
			dust.fastest = 1.6
			dust.life = 1.2
		var sparks = arena.burst(here, Color("ffb060"), 30, 0.04)
		sparks.fastest = 5)

# The eyes that are lit stay, and of the others the nearest to that hole come next.
func sorts(here: Vector3) -> void:
	var from := wall.to_local(here)
	var lit := mini(roundi(seen), spots.size())
	var rest := spots.slice(lit)
	rest.sort_custom(func(a: Transform3D, b: Transform3D) -> bool: return a.origin.distance_squared_to(from) < b.origin.distance_squared_to(from))
	spots = spots.slice(0, lit) + rest
	for k in spots.size():
		eyes.set_instance_transform(k, spots[k])

func lights(delta: float) -> void:
	var want := spots.size() * placed() / float(MANY)
	seen = move_toward(seen, want, delta * spots.size() / MANY / 1.3)
	eyes.visible_instance_count = roundi(seen)
	lamp.light_energy = lerpf(0.5, 1.7, seen / maxf(spots.size(), 1)) * (0.95 + 0.05 * sin(clock * 13))

# --- The end ---

func ends() -> void:
	arena.hud.announce("THE WALL LAUGHS")
	arena.play("tower_laugh", hole(1), 0.8, 6)
	arena.play("stone_scream", hole(1), 0.75, 4)
	arena.play("reckoning", null, 0.85)
	arena.player.rattle(1.1)
	for i in MANY:
		filled[i] = true
		set_in[i].show()
	var here := wall.global_transform * Vector3(0, 1.5, OUT + 0.3)
	var out := wall.global_basis.z
	arena.only_here(func() -> void:
		for big in [true, false]:
			var wave = arena.burst(here, Color("8a7c5c") if big else Color("ffb060"), 80, 0.11 if big else 0.05)
			wave.direction = out
			wave.spread = 75
			wave.fastest = 14
			wave.life = 1.0)
	if leads():
		for e: Node3D in arena.near(here, 15.0):
			if e.health > 0 and not e.boss and not e.giant and e.rising <= 0:
				arena.hurl(e, ((e.position - here) * Vector3(1, 0, 1)).normalized() + Vector3.UP * 0.35, 12 - minf(e.position.distance_to(here) * 0.4, 6), 70)

func after(delta: float) -> void:
	lights(delta)
	var much := clampf(1 - since / LAUGHS, 0, 1)
	jaws.position.y = -0.055 * absf(sin(since * 15)) * (0.35 + 0.65 * much) if much > 0 else 0.0 # every jaw in the wall goes up and down
	if much > 0:
		lamp.light_energy *= 1 + 0.5 * absf(sin(since * 15))
		if fmod(since, 0.42) < delta:
			arena.play("stone_teeth", hole(randi() % MANY), randf_range(0.8, 1.2), 0)

func about() -> Array:
	return [Array(filled), thief, stolen, arena.loose.things.keys().filter(func(n: int) -> bool: return n in [900, 901])]

func catch_up(v: Array) -> void:
	if not arena.Coop.fits(v, [TYPE_ARRAY, TYPE_INT, TYPE_BOOL, TYPE_ARRAY]) or v[0].size() != MANY or not v[0].all(func(on: Variant) -> bool: return on is bool):
		return
	for i in MANY:
		if v[0][i] and not filled[i]:
			goes_in(i)
	stolen = v[2]
	if leads():
		return
	for n: int in [900, 901]: # a skull that another player took before this player came
		if n not in v[3]:
			arena.loose.goes(n)
	if v[1] != thief or v[1] and not is_instance_valid(mask):
		Arena.rid(mask)
		mask = null
		thief = 0
		var e: Variant = by_tag(v[1]) if v[1] else null
		if e and e.pieces.size() > 1 and not e.pieces[1].has("gone"):
			wears(e)

func is_over() -> void:
	filled.fill(true)
	for skull in set_in:
		skull.show()
	sorts(wall.to_global(Vector3(0, HIGH, 0)))
	seen = spots.size()
	eyes.visible_instance_count = 0
	lamp.light_energy = 0.5
	Arena.rid(mask)
	if arena.job == self:
		for b: RigidBody3D in lying():
			arena.loose.goes(b.get_meta("number", -1))
