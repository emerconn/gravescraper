extends "res://test/test_fps.gd"
# "clings": every kind of wall in every theme breaks, and nothing may hang in the air afterwards. "stands": blood at every stand, wall and crate, and no blood in the air (clings.gd). "balls": the mirror balls of the nightclub (disco.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_clings.gd -- clings

const Floors := preload("res://game/floors.gd")
const Shop := preload("res://game/shop.gd")
const Wreck := preload("res://game/wreck.gd")
const Flutter := preload("res://game/flutter.gd")
const Dressing := preload("res://game/dressing.gd")
const Disco := preload("res://game/disco.gd")
const GAP := 0.03 # metres between two boxes that still look joined
const NEAR := 0.075 # metres from what the player sees to where blood may lie

func _initialize() -> void:
	var a: Node3D = await new_game()
	a.player.god = true
	if "together" in OS.get_cmdline_user_args(): # only that, in some seconds
		hangs_together()
	elif "stands" in OS.get_cmdline_user_args():
		await stands(a)
	elif "balls" in OS.get_cmdline_user_args():
		hangs_well()
		await balls(a)
	else:
		hangs_together()
		await many_shells(a)
		await falls_early(a)
		await clings(a)
	a.queue_free()
	await finish()

# Every single box of the scenery hangs from something: from box to box there is a way to the floor, to the wall or to the ceiling. Leaves hung in the air under
# the panes of the greenhouse, and cables, chains and roots a hand below the ceiling, before anything broke (the user, 2026-12-29).
func hangs_together() -> void:
	var kinds := {}
	for look: Dictionary in Floors.THEMES:
		for part: String in ["ceiling", "wall", "landmark", "clutter"]:
			kinds[part + " " + look.wall] = [part, look]
		kinds["crate " + look.crate] = ["crate", look]
	for name: String in kinds:
		var part: String = kinds[name][0]
		var d := Dressing.new(kinds[name][1], 7)
		var many := 0
		var loose := []
		for k in 150:
			d.boxes = []
			match part:
				"ceiling": d.ceiling(Vector3.ZERO, Vector2i(k % 12, k / 5), true)
				"wall": d.wall(Vector3.ZERO, [true, true, true, true])
				_: d.call(part, Vector3.ZERO)
			many += d.boxes.size()
			for b: Array in alone(d.boxes, part == "ceiling"):
				loose.append("%s at %s" % [b[1].snappedf(0.01), b[0].origin.snappedf(0.01)])
		check(loose.is_empty(), "%s: %d of %d boxes hang in the air %s" % [name, loose.size(), many, loose.slice(0, 5)])
	for name: String in kinds: # and what hangs in the wind on a wall, down from the nail as without wind
		if kinds[name][0] != "wall":
			continue
		var d := Dressing.new(kinds[name][1], 7)
		var hangs := Flutter.Hangs.new(7, kinds[name][1])
		var many := 0
		var loose := []
		for k in 150:
			d.boxes = []
			hangs.all = []
			var sides := [true, true, true, true]
			d.wall(Vector3.ZERO, sides)
			hangs.wall(Vector3.ZERO, sides)
			many += hangs.all.size()
			for b: Array in hangs.all:
				var size: Vector3 = b[0].basis.get_scale()
				d.boxes.append([Transform3D(b[0].basis.orthonormalized(), b[0].origin + Vector3.DOWN * (b[2].r + size.y / 2)), size, b])
			for b: Array in alone(d.boxes, false):
				loose.append("%s at %s" % [b[1].snappedf(0.01), b[0].origin.snappedf(0.01)])
		check(many > 200 and loose.is_empty(), "on a %s: %d of %d blocks that hang in the wind hang from nothing %s" % [name, loose.size(), many, loose.slice(0, 5)])

# The boxes that nothing holds. A pane holds nothing: the player looks through the pane.
func alone(all: Array, from_above: bool) -> Array:
	var left := all.filter(func(b: Array) -> bool: return not (b[2] is BaseMaterial3D and b[2].transparency == BaseMaterial3D.TRANSPARENCY_ALPHA))
	var ends := func(b: Array) -> bool:
		var reach: float = (b[0].basis.x * b[1].x).abs().y / 2 + (b[0].basis.y * b[1].y).abs().y / 2 + (b[0].basis.z * b[1].z).abs().y / 2
		return b[0].origin.y + reach > Dressing.H + 0.1 if from_above else b[0].origin.y - reach < GAP
	var next := left.filter(ends)
	left = left.filter(func(b: Array) -> bool: return not ends.call(b))
	while next and left:
		var at: Array = next.pop_back()
		var held := left.filter(func(b: Array) -> bool: return touch(at, b))
		left = left.filter(func(b: Array) -> bool: return b not in held)
		next.append_array(held)
	return left

# Whether two boxes touch, however the boxes are turned: no line keeps the two apart.
func touch(a: Array, b: Array) -> bool:
	var off: Vector3 = b[0].origin - a[0].origin
	if off.length() > (a[1].length() + b[1].length()) / 2 + GAP:
		return false
	var lines := [a[0].basis.x, a[0].basis.y, a[0].basis.z, b[0].basis.x, b[0].basis.y, b[0].basis.z]
	for i in 9:
		lines.append(lines[i / 3].cross(lines[3 + i % 3]))
	for line: Vector3 in lines:
		if line.length() < 0.001:
			continue
		var way := line.normalized()
		var reach := 0.0
		for box: Array in [a, b]:
			for k in 3:
				reach += absf(box[0].basis[k].dot(way)) * box[1][k] / 2
		if absf(off.dot(way)) > reach + GAP:
			return false
	return true

# The first small floor of each theme that has walls enough: [tower, floor].
func themed() -> Dictionary:
	var out := {}
	for tower in range(1, 60):
		for n in range(1, 13):
			var look: Dictionary = Floors.theme(tower, n)
			if look.name in out or n % 5 == 0:
				continue
			var plan := Floors.generate(tower, n)
			if plan.values().count("#") >= 9 and plan.size() < 700:
				out[look.name] = [tower, n]
		if out.size() == Floors.THEMES.size() - 1:
			break
	return out

func goes_to(a, tower: int, n: int) -> void:
	a.tower_seed = tower
	a.go_to_floor(n)
	a.timer = INF
	a.to_spawn = 9
	var tries := 0
	while not a.level.has_meta("dressed") and tries < 900:
		tries += 1
		await physics_frame
	await frames(3)
	clear(a)

# Every single box over the floor, and every light: is there something solid near?
func holds(a, n: Node3D) -> bool:
	var about := PhysicsShapeQueryParameters3D.new()
	about.shape = BoxShape3D.new()
	about.shape.size = (n.mesh.get_aabb().size * n.global_basis.get_scale() if n is MeshInstance3D else Vector3.ZERO) + Vector3.ONE * (0.4 if n is MeshInstance3D else 2.0)
	about.transform.origin = n.global_position
	about.collision_mask = a.WORLD | a.ROOF | a.GRATE | a.RAILS
	return not a.get_world_3d().direct_space_state.intersect_shape(about, 1).is_empty()

func singles(a) -> Array:
	return a.level.get_children().filter(func(n: Node) -> bool: return (n is MeshInstance3D and n.mesh is BoxMesh or n is Light3D and n.is_in_group("candles") or n is OmniLight3D and n.has_meta("shine")) and n.visible and not n.is_queued_for_deletion() and n.position.y > 0.4)

# What hangs in the wind on a wall: whether the wall is still there, block by block.
func adrift(a) -> Array:
	var out := []
	for m: MultiMeshInstance3D in a.clings.hung():
		var on: Dictionary = m.get_meta("on")
		for cell: Vector2i in on:
			for b: Array in on[cell]:
				var nail: Vector3 = b[1].origin
				if b[3].a < 0 and nail.y > 1.4 and (a.map.get(cell) != "#" or a.holes.is_gone(cell, nail + a.level.global_position)): # less than 0: against a wall. Lower, and the nail is in a parapet
					out.append([cell, nail])
	return out

# A player joins, and walls come down while the floor is still being dressed. The walls were drawn all the same, with rags, and everybody walked through (2026-12-30).
func falls_early(a) -> void:
	var on: Array = themed().values().filter(func(f: Array) -> bool: return Floors.generate(f[0], f[1]).values().count("D") > 0)[0]
	a.tower_seed = on[0]
	for k in 600: # before that every floor is dressed at once
		if a.loaded:
			break
		await process_frame
	a.mason.rests = 0 # the mason dresses the floor in the frames to come, and not at once
	a.go_to_floor(on[1], false)
	check(not a.level.has_meta("dressed"), "a player joins, and the floor isn't dressed yet")
	var all: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "#" and a.holes.may_fall(c))
	var door: Vector2i = a.shell.doors.keys()[0]
	all = all.filter(func(c: Vector2i) -> bool: return absi(c.x - door.x) + absi(c.y - door.y) > 1) # the door would fall with the walls beside
	var walls := all.slice(0, -1)
	var blown: Vector2i = all[-1] # by an explosion, which every game works out alone
	a.holes.hits(a.cell_center(blown.x, blown.y) + Vector3.UP * (a.level.global_position.y + 1.2), 0.8)
	for c: Vector2i in walls:
		a.on_floor(a.wave, "holes", "falls_too", [c, Vector3.RIGHT])
	a.holes.hits(a.cell_center(door.x, door.y) + Vector3.UP * (a.level.global_position.y + 1.2), 1.4)
	for k in 600:
		if a.level.has_meta("dressed"):
			break
		await physics_frame
	for k in 600: # one cell in each step
		if a.holes.unsettled.is_empty() and a.holes.later.is_empty():
			break
		await physics_frame
	await frames(20)
	var rags := 0
	for m: MultiMeshInstance3D in a.clings.hung():
		for c: Vector2i in walls:
			rags += m.get_meta("on").get(c, []).filter(func(b: Array) -> bool: return b[3].a < 0).size()
	check(walls.size() > 5 and walls.all(func(c: Vector2i) -> bool: return a.map[c] == "." and c in a.holes.slot), "%d walls fall before the floor is dressed, and are not drawn again" % walls.size())
	check(blown in a.holes.gone and a.holes.gone[blown].count(1) > 20, "an explosion in that moment tears a hole (%d blocks)" % (a.holes.gone[blown].count(1) if blown in a.holes.gone else 0))
	check(a.shell.doors[door].broken, "and breaks a door")
	check(rags == 0, "and nothing hangs where the walls were (%d blocks)" % rags)

func clings(a) -> void:
	var floors := themed()
	check(floors.size() == Floors.THEMES.size() - 1, "a floor of every theme with walls (%d), and on the crane there are none" % floors.size())
	var fell := {} # how much of what came down, in all themes together
	var torn := 0
	for theme: String in floors:
		await goes_to(a, floors[theme][0], floors[theme][1])
		var held := {}
		for n: Node3D in singles(a):
			held[n] = holds(a, n)
		var nails := 0
		for m: MultiMeshInstance3D in a.clings.hung():
			for all: Array in m.get_meta("on").values():
				nails += all.filter(func(b: Array) -> bool: return b[3].a < 0 and b[1].origin.y > 1.4).size()
		check(adrift(a).is_empty(), "%s: %d blocks hang on walls, and %d other things" % [theme, nails, held.size()])
		var walls: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "#")
		var up: Vector3 = a.level.global_position
		for c: Vector2i in walls: # blood on every side
			for way: Vector2i in Floors.WAYS:
				if a.map.get(c + way, " ") in ".SP":
					var out := Vector3(way.x, 0, way.y)
					a.splat(a.cell_center(c.x, c.y) + up + out + Vector3.UP * 2.0, out, 0.4)
		var bloody: int = a.stains.cells.filter(func(c: Vector2i) -> bool: return c in walls).size()
		check(bloody > 5, "and there is blood on the walls (%d)" % bloody)
		var step := 0
		for c: Vector2i in walls: # one wall loses blocks, the next comes down, and the next is blown up
			step += 1
			var middle: Vector3 = a.cell_center(c.x, c.y) + up
			if a.map[c] != "#":
				continue
			if step % 3 == 0 and a.holes.may_fall(c):
				a.holes.falls(c, Vector3(0.7, 0.2, 0.7))
			elif step % 3 == 1:
				for k in 6:
					a.holes.shot(middle + Vector3(sin(k * 2.0) * 0.9, 1.4 + k * 0.45, cos(k * 2.0) * 0.9), 0.55, Vector3.LEFT)
			else:
				a.holes.hits(middle + Vector3(0.6, 0.9, 0.6), 1.7)
			if step % 4 == 0:
				await physics_frame
		await frames(walls.size() + 100)
		var gone: Array = walls.filter(func(c: Vector2i) -> bool: return a.map[c] != "#")
		var hang := adrift(a)
		check(hang.is_empty(), "%s: with %d of %d walls down, nothing hangs in the wind where no wall is %s" % [theme, gone.size(), walls.size(), hang.slice(0, 3)])
		var air := singles(a).filter(func(n: Node3D) -> bool: return held.get(n, false) and not n.is_queued_for_deletion() and not holds(a, n))
		check(air.is_empty(), "no lamp and no light either (%d) %s" % [held.size(), air.slice(0, 4).map(func(n: Node3D) -> Array: return [n.get_class(), n.position])])
		var left: Array = range(mini(a.stains.splat_count, a.stains.SPLATS)).filter(func(i: int) -> bool: return a.stains.marks[i].basis.x.length() > 0.02 and a.stains.cells[i] in gone)
		check(left.is_empty(), "and no blood (%d)" % left.size())
		var lies: int = get_nodes_in_group("heaps").size()
		fell[theme] = lies
		# A piece of the floor, with whatever lies there
		var litter: Dictionary = a.level.get_meta("litter")
		var spots: Array = litter.keys().filter(func(c: Vector2i) -> bool: return litter[c] and Wreck.can_tear(a, c))
		if spots:
			var c: Vector2i = spots[0]
			a.splat(a.cell_center(c.x, c.y) + up, Vector3.UP, 0.4, a.SOOT, 1.0)
			var boxes: Array = litter[c]
			a.holes.pit(a.cell_center(c.x, c.y) + up + Vector3.UP * 0.3)
			await frames(2)
			var lies_on: Array = range(mini(a.stains.splat_count, a.stains.SPLATS)).filter(func(i: int) -> bool: return a.stains.marks[i].basis.x.length() > 0.02 and a.cell_of(a.stains.marks[i].origin) == c and a.stains.cells[i] == Vector2i.MAX)
			check(a.map[c] == " " and boxes.all(func(b: Array) -> bool: return b[1] == Vector3.ZERO) and lies_on.is_empty(), "a piece of the floor takes the litter and the soot along (%d boxes)" % boxes.size())
			torn += 1
		# Crates and the ceiling
		for c: Vector2i in a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "c"):
			a.splat(a.cell_center(c.x, c.y) + up + Vector3.UP * a.CRATE_H, Vector3.UP, 0.4)
			a.smash(c, Vector3.RIGHT)
		if a.shell:
			var up_there: int = a.shell.covered.size()
			for k in 900:
				await physics_frame
				if not a.clings.roof_due and a.clings.falling.is_empty():
					break
			check(a.clings.unheld().is_empty(), "and no piece of ceiling (%d of %d panels are left)" % [a.shell.covered.size(), up_there])
			var ring := range(9).filter(func(k: int) -> bool: return k != 4).map(func(k: int) -> Vector2i: return Vector2i(k % 3 - 1, k / 3 - 1))
			var alone: Array = a.shell.covered.keys().filter(func(c: Vector2i) -> bool: return a.map.get(c, " ") in ".S" and ring.all(func(off: Vector2i) -> bool: return c + off in a.shell.covered and a.map.get(c + off, " ") in ".S"))
			if alone: # one panel in the middle of a hole
				for off: Vector2i in ring:
					a.shell.drop(alone[0] + off, Vector3.UP)
				await frames(40)
				check(alone[0] not in a.shell.covered, "a panel with nothing around comes down after the others")
			a.shell.open_roof(up + Vector3(10, a.WALL_H, 14), 30.0)
			await frames(5)
			var glow: Array = get_nodes_in_group("candles").filter(func(l: Light3D) -> bool: return a.level.is_ancestor_of(l) and l.position.y > 3.3 and l.position.y < 5.0 and not l.is_queued_for_deletion() and not holds(a, l)) # higher up glows only a chimney, which stands on the floor
			check(glow.is_empty(), "no light hangs where the ceiling was (%d)" % glow.size())
		await frames(5)
		left = range(mini(a.stains.splat_count, a.stains.SPLATS)).filter(func(i: int) -> bool: return a.stains.marks[i].basis.x.length() > 0.02 and a.stains.cells[i] != Vector2i.MAX and a.map.get(a.stains.cells[i], " ") not in "#c")
		check(left.is_empty(), "no blood where a crate was (%d)" % left.size())
	check(torn > 2, "on %d floors a piece of the floor went" % torn)
	check(fell.values().max() > 3, "rags, chains and tape lie on the floor %s" % fell)
	await stuck(a, floors.values()[0])
	await rubble(a, floors.values()[0])
	await corner(a)
	await next_floor(a)
	await comes_back(a)

# The blood stains on that wall that the player sees.
# After hundreds of shots the shells that drop take the places of shells that lie there, too (a script error in long runs, 2026-12-29).
func many_shells(a) -> void:
	var brass = a.brass
	var at: Vector3 = a.player.position + Vector3.UP * 0.8
	for i in brass.MOST + 40:
		brass.out("smg", at, Vector3.RIGHT.rotated(Vector3.UP, i), Vector3.ZERO, false)
	var before: int = brass.lie.size()
	for i in 6:
		brass.drops(AABB(at - Vector3(3, 2, 3), Vector3(6, 4, 6)))
		await physics_frame
	check(before > brass.MOST * 0.8 and brass.lie.size() > before * 0.9, "the floor under %d shells goes, and the shells drop (%d lie there again)" % [before, brass.lie.size()])

func on_wall(a, c: Vector2i) -> Array:
	return range(mini(a.stains.splat_count, a.stains.SPLATS)).filter(func(i: int) -> bool: return a.stains.marks[i].basis.x.length() > 0.02 and a.stains.cells[i] == c and a.stains.is_here(a.stains.marks[i].origin))

# Where a wall fell, and then the floor under the rubble goes as well.
func rubble(a, where: Array) -> void:
	await goes_to(a, where[0], where[1])
	a.player.position = a.cell_center(0, 0) + Vector3.UP * 60
	var up: Vector3 = a.level.global_position
	var round_ := func(c: Vector2i) -> bool: return range(9).all(func(k: int) -> bool: return k == 4 or a.map.get(c + Vector2i(k % 3 - 1, k / 3 - 1), " ") in ".#")
	var walls: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "#" and a.holes.may_fall(c) and not Floors.kept_clear(c, a.wave) and round_.call(c))
	check(walls.size() > 0, "a wall in the open")
	var c: Vector2i = walls[0]
	for k in 9:
		var beside := c + Vector2i(k % 3 - 1, k / 3 - 1)
		if a.map[beside] == "#":
			a.holes.falls(beside, Vector3.RIGHT)
	var middle: Vector3 = a.cell_center(c.x, c.y)
	a.flutter.falls([[Transform3D(Basis.from_scale(Vector3(0.1, 0.1, 0.02)), middle + Vector3.UP * 2), Color.WHITE, Color(0, 0.5, 0, -1)]]) # a rag
	await frames(90)
	var lies: Array = a.level.get_meta("litter").get(c, []).duplicate()
	var rags: int = get_nodes_in_group("heaps").filter(func(m: Node3D) -> bool: return a.clings.cell_near(m.custom_aabb.get_center()) == c).size()
	check(lies.size() > 3 and rags > 0, "%d stones and %d rags lie where the wall stood" % [lies.size(), rags])
	a.holes.pit(middle + up + Vector3.UP * 0.3)
	await frames(2)
	var left: int = get_nodes_in_group("heaps").filter(func(m: Node3D) -> bool: return a.clings.cell_near(m.custom_aabb.get_center()) == c).size()
	check(a.map[c] == " " and lies.all(func(b: Array) -> bool: return b[1] == Vector3.ZERO) and left == 0, "and all of that goes with the floor (%d rags are left)" % left)

# The post in the corner of the windows stands on the floor, so blood low down knows the post as well.
func corner(a) -> void:
	await goes_to(a, 861501, 4)
	var up: Vector3 = a.level.global_position
	var posts: Array = a.holes.frames().keys().filter(func(c: Vector2i) -> bool: return a.holes.kind(c) == "W" and a.holes.boxes_of(c).any(func(b: Array) -> bool: return b[0].origin.y - b[1].y / 2 < 0 and minf(b[1].x, b[1].z) > 0.5))
	check(posts.size() > 0, "there are %d posts in the corners" % posts.size())
	var seen := 0
	for c: Vector2i in posts:
		var box: Array = a.holes.boxes_of(c).filter(func(b: Array) -> bool: return b[0].origin.y - b[1].y / 2 < 0)[0]
		for way: Vector2i in Floors.WAYS:
			var out := Vector3(way.x, 0, way.y)
			var at: Vector3 = up + box[0].origin * Vector3(1, 0, 1) + Vector3.UP * 0.7
			var hit: Dictionary = a.clings.shown(at + out * 1.2, at)
			seen += int(hit.get("cell") == c)
	check(seen > 0, "and blood below the windows knows the post (%d sides)" % seen)
	var frames_: Array = a.holes.frames().keys().filter(func(c: Vector2i) -> bool: return a.holes.kind(c) == "W" and c not in posts)
	var at: Vector3 = a.cell_center(frames_[0].x, frames_[0].y) + up + Vector3.UP * 0.6
	check(a.clings.cell_of(at) == Vector2i.MAX, "but the parapet under a window is no window")

# From the stairs: blood on the next floor knows the wall up there, and goes with the blocks. The same place one floor down keeps the blood.
func next_floor(a) -> void:
	await goes_to(a, 861501, 3)
	var low: Vector3 = a.level.global_position
	a.to_spawn = 0
	a.alive = 0
	over_at_once(a)
	await frames(200)
	check(a.next.has_meta("dressed") and a.is_up(), "the next floor hangs over the player")
	var high: Vector3 = a.next.global_position
	var there: Dictionary = a.upper.map
	var both: Array = there.keys().filter(func(c: Vector2i) -> bool: return there[c] == "#" and a.upper.holes.may_fall(c) and a.up_there("holes", "may_fall", [c]))
	var c := Vector2i.MAX
	var out := Vector3.ZERO
	for at: Vector2i in both:
		for way: Vector2i in Floors.WAYS:
			if there.get(at + way, " ") in ".S" and a.map.get(at, " ") == "#" and a.map.get(at + way, " ") in ".SP" and c == Vector2i.MAX:
				c = at
				out = Vector3(way.x, 0, way.y)
	if c == Vector2i.MAX: # no wall stands over a wall
		for at: Vector2i in both:
			for way: Vector2i in Floors.WAYS:
				if there.get(at + way, " ") in ".S":
					c = at
					out = Vector3(way.x, 0, way.y)
	var middle: Vector3 = a.cell_center(c.x, c.y)
	for y: float in [1.0, 1.5, 2.0, 2.5]:
		a.splat(middle + high + out + Vector3.UP * y, out, 0.3)
		if a.map.get(c) == "#":
			a.splat(middle + low + out + Vector3.UP * y, out, 0.3)
	var here: int = on_wall(a, c).size()
	var up_there: Callable = func() -> int: return range(mini(a.stains.splat_count, a.stains.SPLATS)).filter(func(i: int) -> bool: return a.stains.marks[i].basis.x.length() > 0.02 and a.stains.cells[i] == c and a.stains.marks[i].origin.y > high.y).size()
	check(up_there.call() == 4, "blood on the next floor knows the wall up there (%d of 4, and %d on this floor)" % [up_there.call(), here])
	a.holes.shot(middle + high + out * 0.97 + Vector3.UP * 1.25, 0.6, -out)
	await frames(4)
	var left: int = up_there.call()
	check(left < 4, "and goes with the blocks (%d of 4 are left)" % left)
	a.up_there("holes", "falls", [c, -out])
	await frames(2)
	check(up_there.call() == 0 and on_wall(a, c).size() == here, "or with the whole wall, and the blood one floor down stays (%d)" % here)

# What sticks in a wall loses the hold when the blocks go: an arrow, and a zombie nailed there, alive or dead.
func stuck(a, where: Array) -> void:
	await goes_to(a, where[0], where[1])
	var p = a.player
	var up: Vector3 = a.level.global_position
	var walls: Array = a.map.keys().filter(func(at: Vector2i) -> bool: return a.map[at] == "#" and a.holes.may_fall(at) and [1, 2].all(func(k: int) -> bool: return a.map.get(at + Vector2i.LEFT * k, " ") in ".S"))
	check(walls.size() > 0, "a wall with room in front")
	var middle: Vector3 = a.cell_center(walls[0].x, walls[0].y) + up
	p.position = middle + Vector3(-3.4, 0, 0)
	var arrow = p.shots.Arrow.new()
	arrow.arena = a
	arrow.gun = {id = "bow"}
	arrow.stats = a.Guns.make("bow").stats
	a.game.add_child(arrow)
	arrow.stick({position = middle + Vector3(-1, 2.6, 0.5)}, Vector3.RIGHT)
	var pinned := []
	for k in 2:
		var e = dummy(a, middle + Vector3(-1.7, 0, -0.4))
		await frames(2)
		var bolt = p.shots.Arrow.new()
		bolt.arena = a
		bolt.gun = {id = "crossbow"}
		bolt.stats = a.Guns.make("crossbow").stats
		bolt.bolt = true
		a.game.add_child(bolt)
		bolt.Stake.new(bolt, e, bolt.Stake.behind(a, {collider = e}, Vector3.RIGHT), Vector3.RIGHT)
		await frames(20)
		check(e.stake != null, "a zombie is nailed to the wall")
		if k:
			e.health = 10
			e.hurt(20)
			await frames(6)
			check(e.pieces[0].part.freeze, "and stays there dead")
		pinned.append(e)
		for i in 5:
			a.holes.hits(middle + Vector3(-0.85, 0.9 + i * 0.4, -0.4 + 0.1 * i), 0.5, Vector3.RIGHT)
		await frames(8)
		if k:
			check(not e.pieces[0].part.freeze, "until the wall behind the zombie goes")
		else:
			check(e.stake == null, "until the wall behind the zombie goes")
			a.holes.hits(middle + Vector3(-0.9, 2.6, 0.5), 0.6, Vector3.RIGHT)
			await frames(60)
			check(is_instance_valid(arrow) and arrow.global_position.y < up.y + 0.3, "and an arrow falls (%.1f m up)" % (arrow.global_position.y - up.y if is_instance_valid(arrow) else INF))
			clear(a)
			a.holes.moves_in() # the wall is whole again
			walls = [walls[-1]]
			middle = a.cell_center(walls[0].x, walls[0].y) + up
	clear(a)

# Down there again: Black Forge and the steps are gone, and so is the blood that lay there. Blood on a wall and on the parapet is still there.
func comes_back(a) -> void:
	await goes_to(a, 861501, 4)
	var up: Vector3 = a.level.global_position
	var press: Node3D = get_nodes_in_group("shops").filter(func(s: Node3D) -> bool: return s.kind == "pap")[0]
	var out: Vector3 = press.global_basis.z
	a.to_spawn = 0
	a.alive = 0
	a.builder.build_stairs()
	a.builder.open_stairs()
	await frames(3)
	var step: Node3D = a.steps[4]
	var first: int = a.stains.splat_count
	a.splat(press.global_position + out * 0.4 + Vector3.UP * 0.25, out, 0.4) # the machine's base
	a.splat(step.global_position + Vector3.UP * a.STEP_H / 2, Vector3.UP, 0.4)
	check(a.stains.splat_count == first + 2, "blood on the Black Forge and on a step (%d)" % (a.stains.splat_count - first))
	var wall: Vector2i = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "#" and a.map.get(c + Vector2i.LEFT, " ") == ".")[0]
	a.splat(a.cell_center(wall.x, wall.y) + up + Vector3(-1, 2, 0), Vector3.LEFT, 0.4)
	var before: int = a.stains.splat_count - first
	var floor_: Vector2i = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "." and Floors.WAYS.any(func(way: Vector2i) -> bool: return a.map.get(c + way, " ") == " "))[0]
	var side: Vector2i = Floors.WAYS.filter(func(way: Vector2i) -> bool: return a.map.get(floor_ + way, " ") == " ")[0]
	a.splat(a.cell_center(floor_.x, floor_.y) + up + Vector3(side.x, 0.6 / 1.0, side.y), -Vector3(side.x, 0, side.y), 0.3) # low on the parapet
	var all: int = a.stains.splat_count - first
	var kept := 0
	for i in range(first, a.stains.splat_count):
		var at: Transform3D = a.stains.marks[i]
		kept += int(a.stains.cells[i] != Vector2i.MAX or a.memory.stays(at.origin, -at.basis.y.normalized() * 0.2))
	check(before == 3 and all == 4 and kept == 2, "of %d stains the note keeps %d: the stain on the wall and the stain on the parapet" % [all, kept])

# --- Blood lies on what the player sees ---

# Every box that is drawn there: [the box's place turned round, half the size].
func drawn(root: Node3D) -> Array:
	var out := []
	for n: Node3D in root.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree():
			continue
		if n is MeshInstance3D and n.mesh:
			var box: AABB = n.mesh.get_aabb()
			out.append([(n.global_transform * Transform3D(Basis(), box.get_center())).affine_inverse(), box.size / 2])
		elif n is MultiMeshInstance3D and n.has_meta("boxes"):
			for b: Array in n.get_meta("boxes"):
				out.append([(n.global_transform * b[0]).affine_inverse(), b[1].abs() / 2])
	return out

func off_by(boxes: Array, at: Vector3) -> float:
	var best := INF
	for b: Array in boxes:
		var here: Vector3 = b[0] * at
		best = minf(best, (here - here.clamp(-b[1], b[1])).length())
	return best

func stands(a) -> void:
	await goes_to(a, 1, 3) # with an ordinary floor above
	var kinds := {gun = "smg", ammo = "", heal = "", bench = "", box = "", pap = "", soda = "", way = "", redeal = "", kit = "drone", coffin = Shop.PERKS.keys()[0]}
	var clear_spot: Vector3 = a.level.global_position + Vector3(0, 60, 0) # up in the air, where nothing else is
	for kind: String in kinds.keys() + ["shut"]:
		var s := Shop.new()
		s.arena = a
		s.kind = "coffin" if kind == "shut" else kind
		s.item = kinds.get(kind, kinds.coffin)
		s.waits = kind == "shut"
		a.game.add_child(s)
		s.global_position = clear_spot
		await frames(4)
		var boxes := drawn(s)
		var hits := 0
		var worst := [0.0]
		var bad := 0
		for side in 4:
			var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, side * PI / 2)
			for x in range(-12, 13):
				for y in range(1, 28):
					for slant: float in [-0.5, 0.0]:
						var to: Vector3 = clear_spot + out.cross(Vector3.UP) * x * 0.11 + Vector3.UP * y * 0.1
						var hit: Dictionary = a.ray(to + out * 2.5 + out.cross(Vector3.UP) * slant, to - out * 1.0 - out.cross(Vector3.UP) * slant * 0.4, a.WORLD)
						if not hit:
							continue
						hits += 1
						var far := off_by(boxes, hit.position)
						bad += int(far > NEAR)
						if far > worst[0]:
							worst = [far, (hit.position - clear_spot).snappedf(0.01), side]
		check(hits > 60 and bad == 0, "%s: %d drops of blood, %d in the air %s" % [kind, hits, bad, worst])
		s.free()
	# Walls and crates of every theme: the solid box is bigger than the look
	var floors := themed()
	for theme: String in floors:
		await goes_to(a, floors[theme][0], floors[theme][1])
		var up: Vector3 = a.level.global_position
		var worst := 0.0
		var hits := 0
		var through := 0
		var solid := 0.0
		for what: String in ["#", "c"]:
			var spots: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == what)
			for c: Vector2i in spots.slice(0, 6):
				var boxes: Array = a.holes.boxes_of(c).map(func(b: Array) -> Array: return [b[0].affine_inverse(), b[1] / 2])
				for way: Vector2i in Floors.WAYS:
					if a.map.get(c + way, " ") not in ".S":
						continue
					var out := Vector3(way.x, 0, way.y)
					for k in 24:
						var to: Vector3 = a.cell_center(c.x, c.y) + out.cross(Vector3.UP) * (k % 6 - 2.5) * 0.3 + Vector3.UP * (0.15 + k / 6 * (0.95 if what == "#" else 0.3))
						var hit: Dictionary = a.clings.shown(up + to + out * 1.9, up + to - out * 0.9)
						if not hit or hit.get("cell") != c:
							through += 1
							continue
						hits += 1
						worst = maxf(worst, off_by(boxes, hit.position - up))
						var plain: Dictionary = a.ray(up + to + out * 1.9, up + to - out * 0.9, a.WORLD)
						solid = maxf(solid, off_by(boxes, plain.position - up) if plain else 0.0)
		check(hits > 40 and worst < 0.02, "%s: blood lies on walls and crates (%d drops, %.3f m off, and %.2f m on what is solid; %d go through a gap)" % [theme, hits, worst, solid, through])
	# In a hole, on the blocks that are left
	var c: Vector2i = a.map.keys().filter(func(at: Vector2i) -> bool: return a.map[at] == "#" and a.map.get(at + Vector2i.LEFT, " ") in ".S")[0]
	var face: Vector3 = a.cell_center(c.x, c.y) + a.level.global_position + Vector3(-1, 1.6, 0)
	var before: Dictionary = a.clings.shown(face + Vector3.LEFT * 0.5, face + Vector3.RIGHT)
	a.holes.hits(face, 0.6, Vector3.RIGHT)
	await frames(4)
	var after: Dictionary = a.clings.shown(face + Vector3.LEFT * 0.5, face + Vector3.RIGHT)
	check(before and after and after.position.x > before.position.x + 0.2 and after.normal == Vector3.LEFT, "in a hole the blood lies at the back of the hole (%s, %s)" % [before.get("position"), after.get("position")])

# --- Mirror balls ---

# Every nightclub of 70 towers has one to three balls, over open floor and under a ceiling.
func hangs_well() -> void:
	var clubs := 0
	var many := {}
	var wrong := []
	for tower in range(1, 101):
		for n in range(2, 13):
			if Floors.theme(tower, n).wall != "neon" or not Floors.is_inside(tower, n):
				continue
			clubs += 1
			var map := Floors.generate(tower, n)
			var spots := Disco.spots(tower, n)
			many[spots.size()] = many.get(spots.size(), 0) + 1
			if spots.size() not in [1, 2, 3] or spots != Disco.spots(tower, n):
				wrong.append("%d balls in tower %d, floor %d" % [spots.size(), tower, n])
			for at in spots:
				if map[at] not in ".S" or at not in Floors.covered(tower, n) or Floors.WAYS.any(func(way: Vector2i) -> bool: return map.get(at + way, " ") in "#D "):
					wrong.append("%s in tower %d, floor %d" % [at, tower, n])
	check(clubs >= 20 and wrong.is_empty(), "%d nightclubs have mirror balls over open floor, so many each: %s %s" % [clubs, many, wrong.slice(0, 6)])

func balls(a) -> void:
	await goes_to(a, 311, range(6, 40).filter(func(n: int) -> bool: return Floors.theme(311, n).wall == "neon" and Floors.is_inside(311, n))[0])
	var disco: Node3D = a.shell.disco
	var all: Array = disco.balls
	check(not all.is_empty() and all.all(func(b: Dictionary) -> bool: return a.shell.lamps.all(func(l: Dictionary) -> bool: return l.at.distance_to(b.at) > 3)), "%d balls hang in the club, and no lamp close by" % all.size())
	for s: Node3D in get_nodes_in_group("shops"):
		check(not a.level.is_ancestor_of(s) or all.all(func(b: Dictionary) -> bool: return (s.global_position - a.level.global_position).slide(Vector3.UP).distance_to(b.at.slide(Vector3.UP)) > 1.4), "no ball hangs in the stand %s" % s.kind)
	var b: Dictionary = all[0]
	await frames(60)
	var was: float = b.turned
	await frames(120)
	var by := fposmod(b.turned - was, TAU)
	check(b.lit and b.light.visible and b.rays.visible and b.light.light_energy > 0.1, "the lamps on the ball are lit")
	check(by > 0.15 and by < 0.8 and is_equal_approx(fposmod(b.ball.rotation.y, TAU), b.turned), "the ball turns (%.2f in two seconds)" % by)
	check(b.light.position == b.at, "and the light stands still, or all shadows would be drawn anew")
	a.shell.cut_power(true)
	await frames(60)
	check(not b.lit and not b.light.visible and b.spin > 0.5 and b.lenses[0].material_override == a.slate, "a power cut puts the lamps out, and the ball still turns (%.2f)" % b.spin)
	await frames(420)
	was = b.turned
	await frames(30)
	check(b.spin == 0 and b.turned == was, "and then stands still")
	a.shell.restore(a.player.position, [], true)
	await frames(240)
	check(b.lit and b.spin == 1, "with the current back the lamps shine, and the ball turns (%.2f)" % b.spin)
	a.rush.dusk = 0.8
	a.rush.dark = true
	await frames(10)
	a.rush.dark = true
	await frames(40)
	check(not b.lit, "a tide puts the lamps out")
	a.rush.dark = false
	await frames(240)
	check(b.lit, "and after the tide the lamps come back")
	var way := Vector3(1, 0, 0)
	var at: Vector3 = b.ball.global_position
	a.pierce(at + Vector3(-3, 1, 0), at + Vector3(3, 1, 0))
	check(b.hits == 0, "a shot past the ball does nothing")
	for k in disco.HOLDS - 1:
		a.pierce(at - way * 3, at + way * 3)
	check(b.hits == disco.HOLDS - 1 and not b.falls, "the ball holds %d shots" % b.hits)
	var light: Light3D = b.light
	var gibs := get_nodes_in_group("gibs").size()
	var e = a.make_enemy("brute")
	a.game.add_child(e)
	a.alive += 1
	e.position = at * Vector3(1, 0, 1) + Vector3.UP * a.level.global_position.y
	e.rising = 0.0
	e.speed = 0.0
	var health: int = e.health
	a.pierce(at - way * 3, at + way * 3)
	check(b.falls and is_instance_valid(b.ball), "and comes down with the next shot")
	await frames(90)
	check(b.ball == null and not is_instance_valid(light) and get_nodes_in_group("gibs").size() >= gibs + 6, "the ball bursts on the floor, and the light is out (%d pieces)" % (get_nodes_in_group("gibs").size() - gibs))
	check(not is_instance_valid(e) or e.health < health, "and hurts the enemy below")
	check(disco.fallen() == [b.cell] and a.shell.broken()[5] == [b.cell], "a friend who comes later hears of the ball")
	clear(a)
	await goes_to(a, 311, range(6, 40).filter(func(n: int) -> bool: return Floors.theme(311, n).wall == "neon" and Floors.is_inside(311, n))[0])
	disco = a.shell.disco
	b = disco.balls[0]
	await frames(60)
	a.shell.drop(b.cell, Vector3.DOWN)
	check(b.falls and b.lenses.is_empty(), "without the piece of ceiling the ball falls")
	await frames(90)
	var left: Array = a.level.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and n.visible and not n.is_queued_for_deletion() and n.position.distance_to(b.at) < 1.3)
	check(b.ball == null and left.is_empty(), "and nothing of the ball hangs in the air (%d things)" % left.size())
	var other: Dictionary = disco.balls[1]
	a.shell.hear("ball", other.cell, way)
	check(other.hits == 1 and not other.falls, "a friend's shot counts")
	a.shell.catch_up([[], [], [], [], [], [other.cell], []])
	await frames(2)
	check(other.falls and other.ball == null and disco.fallen().size() == 2, "and a ball that fell before the player joined is gone")
