extends "res://test/test_fps.gd"
# "crowds": a crowd from every grave and from the parapets goes to a player who stands still on the far side of the floor, or up on a walkway. How long each
# enemy needs for the way, and who doesn't come any nearer for a while, and where. More floors than the suite has:
# docker run --rm -v "$PWD":/game godot-arm --headless --fixed-fps 60 --script test/test_crowds.gd -- crowds 967332:9 861501:3 1:2-30
# "narrow" sends a crowd through every passage that is one cell wide instead, from one side to the player on the other side.
# "alone" sends the enemies one after the other, so what a crowd does and what the way does can be told apart. "maps" draws each place where an enemy stood.

const FLOORS := ["967332:9", "861501:3", "1:7"] # where the user saw enemies struggle. On 967332:3 brutes walked off the walkways
const STEPS := ["13:3", "1:4", "2:7", "967332:9"] # floors where every single step is checked: a rig with a ramp that ends over a shaft, rooms with doors, a crane's floor with a post right beside a chain, and the floor with the narrow strip
const MANY := 20 # like CROWD in arena.gd
const LONGEST := 25.0 # seconds that everybody gets, and more for a long way (LAZY)
const LAZY := 0.45 # share of the speed that a crawler makes
const STANDS := 3.0 # seconds without getting any nearer
const KINDS := ["walker", "runner", "walker", "host", "walker", "runner", "brute", "crawler"]

var a: Node3D
var p
var maps := false
var alone := false
var narrow := false
var trace := "" # a kind: says every second what enemies of the kind who stand still want and touch
var all := [] # everybody who has walked: {kind, way, secs, still, where, how}

func _initialize() -> void:
	var args := Array(OS.get_cmdline_user_args()).slice(1)
	maps = "maps" in args
	alone = "alone" in args
	narrow = "narrow" in args
	for arg: String in args:
		if arg.begins_with("trace="):
			trace = arg.get_slice("=", 1)
	a = await new_game()
	p = a.player
	p.god = true
	var given := args.filter(func(s: String) -> bool: return ":" in s)
	var todo := floors_in(given if given else FLOORS)
	if not given:
		var walls := []
		var drops := []
		for at: Array in floors_in(STEPS):
			await comes_to(at[0], at[1])
			if a.rig and drops.size() < 4:
				drops.append_array(await jumps())
			walls.append_array(blocked().map(func(what: String) -> String: return "%d:%d %s" % [at[0], at[1], what]))
		check(walls.is_empty(), "no step of the way leads into anything solid %s" % [walls.slice(0, 6)])
		var hangs := drops.filter(func(w: Dictionary) -> bool: return w.how != "came" or w.still > STANDS * 2)
		check(drops.size() > 0 and hangs.is_empty(), "a crawler gets down over the side of a walkway without turning back (%d crawlers) %s" % [drops.size(), hangs.slice(0, 2)])
	for at: Array in todo:
		await floor_of(at[0], at[1])
	if "steps" in args:
		a.free()
		await finish()
		return
	summary()
	var never := all.filter(func(w: Dictionary) -> bool: return w.how in ["never", "went under"])
	check(all.size() > 0 and never.is_empty(), "everybody who walks to the player arrives (%d walked) %s" % [all.size(), never.slice(0, 4)])
	var slow := all.filter(func(w: Dictionary) -> bool: return w.still > STANDS * 2)
	check(slow.size() * 50 <= all.size(), "and hardly anybody stands still or has to begin again (%d for more than %.0f s) %s" % [slow.size(), STANDS * 2, slow.slice(0, 4)])
	a.free()
	await finish()

# ["1:2-8"]: [[1, 2], [1, 3] ...]
func floors_in(list: Array) -> Array:
	var found := []
	for one: String in list:
		var ends: PackedStringArray = one.get_slice(":", 1).split("-")
		for n in range(int(ends[0]), int(ends[-1]) + 1):
			found.append([int(one.get_slice(":", 0)), n])
	return found

func comes_to(tower: int, n: int) -> void:
	a.tower_seed = tower
	a.Floors.picked.clear()
	seed(hash([tower, n]))
	a.go_to_floor(n)
	a.timer = INF
	a.to_spawn = 0
	a.alive = 100
	a.boss_due = false
	await frames(3)
	if a.crane: # while a corner of the floor goes down enemies hold on and wait, and that is no jam
		a.crane.process_mode = Node.PROCESS_MODE_DISABLED
		a.lean.reset()

func floor_of(tower: int, n: int) -> void:
	await comes_to(tower, n)
	if "steps" in OS.get_cmdline_user_args():
		var walls := blocked()
		print("STEPS %d:%d %s: %d steps lead into something solid %s" % [tower, n, a.Floors.plan_of(tower, n), walls.size(), walls.slice(0, 6)])
		return
	var began := Time.get_ticks_msec()
	var here := []
	for goal: Vector3 in far_ends() if not narrow else []:
		here.append_array(await sends(goal))
	if a.press_stand():
		here.append_array(await passes_by(a.press_stand()))
	for gap: Array in passages() if narrow else []:
		here.append_array(await squeezes(gap))
	var bad := here.filter(func(w: Dictionary) -> bool: return w.how in ["never", "went under"] or w.still > STANDS)
	var lost := here.filter(func(w: Dictionary) -> bool: return w.how in ["fell", "died"])
	print("FLOOR %d:%d %s: %d walked, %d stood still for more than %.0f s or never came, %d fell or died, slowest %.2f m/s of the way, %d s" % [tower, n, a.Floors.plan_of(tower, n), here.size(), bad.size(), STANDS, lost.size(),
		here.map(func(w: Dictionary) -> float: return w.way / w.secs).min(), (Time.get_ticks_msec() - began) / 1000])
	places(bad)
	all.append_array(here)

func ground() -> float:
	return a.floor_y(a.wave)

# Metres from here to there on foot. tall: big enemies go round where a ramp hangs too low.
func way_from(from: Vector3, to: Vector3, tall := false) -> float:
	if a.rig:
		a.rig.path(from, to, tall) # sets what the low places cost
		var points: PackedVector3Array = a.rig.nav.get_point_path(a.rig.point_at(from), a.rig.point_at(to))
		if not points:
			return INF
		points[0] = from - Vector3.UP * ground()
		var far := 0.0
		if points.size() > 1 and points[0].distance_to(points[1]) > 3.2:
			far += 2.0
		for i in points.size() - 1:
			far += points[i].distance_to(points[i + 1])
		return far
	var cells: Array = a.path(from, to)
	if not cells or cells[-1] != a.cell_of(to):
		return INF
	var far := 0.0
	for i in cells.size() - 1:
		far += Vector2(cells[i] - cells[i + 1]).length() * a.CELL if i else ((a.cell_center(cells[1].x, cells[1].y) - from) * Vector3(1, 0, 1)).length()
	return far

# Where the player stands: as far from the graves as there is, then as far from there as there is, and on a rig on the furthest walkway up there and down there.
func far_ends() -> Array:
	var cells: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] in ".S" and not a.grid.is_point_solid(c) and not a.Floors.near_stairs(c)).map(func(c: Vector2i) -> Vector3: return a.cell_center(c.x, c.y) + Vector3.UP * (ground() + 0.05))
	var most := func(from: Array, spots: Array) -> Vector3:
		var best := Vector3.INF
		var far := -1.0
		for spot: Vector3 in spots:
			var sum := 0.0
			for f: Vector3 in from:
				var way := way_from(f, spot)
				sum += way if way < INF else -1000.0
			if sum > far:
				far = sum
				best = spot
		return best
	cells = cells.filter(func(c: Vector3) -> bool: return hash(c) % 3 == 0)
	var found := []
	if a.rig:
		for level: int in [1, -1]:
			var decks: Array = a.rig.rig.decks.keys().filter(func(d: Vector3i) -> bool: return d.y == level).map(func(d: Vector3i) -> Vector3: return a.cell_center(d.x, d.z) + Vector3.UP * (ground() + level * 3.0 + 0.05))
			found.append(most.call(a.spawns.slice(0, 5), decks.filter(func(c: Vector3) -> bool: return decks.size() < 40 or hash(c) % 2 == 0)))
	found.append(most.call(a.spawns.slice(0, 5), cells))
	if not a.rig:
		found.append(most.call([found[0]], cells))
	return found.filter(func(v: Vector3) -> bool: return v != Vector3.INF)

# Every step from one cell to the next, as the way for enemies takes the step: which steps lead a body into something solid. Doors break.
func blocked() -> Array:
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = CapsuleShape3D.new()
	body.shape.radius = 0.42
	body.shape.height = 1.7
	body.collision_mask = a.SOLID | a.FENCE
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var up := Vector3.UP * (ground() + 1.0)
	var bad := []
	if a.rig: # on the walkways and ramps, too. An invisible fence stood across the upper end of some ramps, and nobody came up there, not even the player
		var nav: AStar3D = a.rig.nav
		body.shape.height = 1.1 # over the bend where a ramp meets a walkway
		body.shape.radius = 0.36 # the parapet's fence takes some of a walkway beside the parapet
		for id: int in nav.get_point_ids():
			for to: int in nav.get_point_connections(id):
				if nav.is_point_disabled(id) or nav.is_point_disabled(to): # a valve stands there
					continue
				var from_at := nav.get_point_position(id)
				var way := nav.get_point_position(to) - from_at
				if absf(way.y) > 1.1 or absf(from_at.y) < 0.1 and absf(way.y) < 0.1 or id in a.rig.crates.values() or id > to and nav.are_points_connected(to, id, false): # a drop, a step on the floor (below), or done already
					continue
				body.transform.origin = from_at + Vector3.UP * (ground() + 1.3)
				body.motion = way
				if space.cast_motion(body)[0] < 1:
					bad.append("%s up to %s" % [from_at, from_at + way])
		body.shape.height = 1.7
		body.shape.radius = 0.42
	for c: Vector2i in a.map:
		for way: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
			if not is_free(c) or not is_free(c + way) or not is_free(c + Vector2i(way.x, 0)) or not is_free(c + Vector2i(0, way.y)) or a.map[c] == "D" or a.map[c + way] == "D" or c in a.dear or c + way in a.dear:
				continue
			var steps: Array = a.path(a.cell_center(c.x, c.y) + up, a.cell_center(c.x + way.x, c.y + way.y) + up)
			for i in steps.size() - 1:
				body.transform.origin = a.cell_center(steps[i].x, steps[i].y) + up
				body.motion = a.cell_center(steps[i + 1].x, steps[i + 1].y) + up - body.transform.origin
				if space.cast_motion(body)[0] < 1 or space.intersect_shape(body, 1):
					var hits := space.intersect_ray(PhysicsRayQueryParameters3D.create(body.transform.origin, body.transform.origin + body.motion, body.collision_mask))
					bad.append("%s to %s%s" % [steps[i], steps[i + 1], " into %s" % hits.collider.name if hits else ""])
	return bad

# One crawler after the other on a walkway, with the player on the floor beyond a side without a railing.
func jumps() -> Array:
	var walked := []
	for d: Vector3i in a.rig.rig.decks:
		for way: Vector2i in a.Floors.WAYS:
			var land := Vector3i(d.x + way.x, 0, d.z + way.y)
			if walked.size() >= 4 or d.y < 1 or land not in a.rig.ids or land + Vector3i.UP in a.rig.rig.decks or not a.rig.nav.are_points_connected(a.rig.ids[d], a.rig.ids[land], false):
				continue
			var up := Vector3.UP * (ground() + 0.05)
			var far: Vector2i = beside(Vector2i(d.x, d.z), Vector2i(land.x, land.z), 14)[-1]
			var from: Vector3 = a.cell_center(d.x, d.z) + up + Vector3.UP * 3
			var goal: Vector3 = a.cell_center(far.x, far.y) + up
			if a.path(from, goal).slice(1, 2) == [Vector2i(land.x, land.z)]:
				walked.append_array(await walks(goal, [from], ["crawler"]))
	return walked

func is_free(c: Vector2i) -> bool:
	return a.map.get(c, " ") not in "#c /" and not a.grid.is_point_solid(c)

# Every passage one cell wide: [cell, which way the passage leads]. Of cells in a row only the first counts.
func passages() -> Array:
	var found := []
	for c: Vector2i in a.map:
		for way: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var side := Vector2i(way.y, way.x)
			var tight := func(at: Vector2i) -> bool: return is_free(at) and not is_free(at + side) and not is_free(at - side)
			if tight.call(c) and is_free(c + way) and is_free(c - way) and not tight.call(c - way):
				found.append([c, way])
	return found

# The cells on one side of a passage, the nearest first, without going through the passage.
func beside(gap: Vector2i, first: Vector2i, many: int) -> Array:
	var been := {gap: true, first: true}
	var queue: Array = [first]
	var i := 0
	while i < queue.size() and queue.size() < many:
		for way: Vector2i in a.Floors.WAYS:
			var to: Vector2i = queue[i] + way
			if to not in been and is_free(to):
				been[to] = true
				queue.append(to)
		i += 1
	return queue

func squeezes(gap: Array) -> Array:
	var at := func(c: Vector2i) -> Vector3: return a.cell_center(c.x, c.y) + Vector3.UP * (ground() + 0.05)
	var there := beside(gap[0], gap[0] + gap[1], 26)
	var goal: Vector3 = at.call(there[-1])
	var from := []
	for c: Vector2i in beside(gap[0], gap[0] - gap[1], 16).slice(2):
		if gap[0] in a.path(at.call(c), goal): # else there's a shorter way round
			from.append(at.call(c))
	if from.size() < 6 or there.size() < 12:
		return []
	var walked := await walks(goal, from)
	var worst: Dictionary = walked.reduce(func(b: Dictionary, w: Dictionary) -> Dictionary: return w if w.still > b.still else b) if walked else {}
	if worst:
		print("PASSAGE %s %s: %d walked, the last after %.0f s, longest stood %.1f s (%s, %s), map %s" % [gap[0], "across" if gap[1].x else "down", walked.size(), walked.map(func(w: Dictionary) -> float: return w.secs).max(), worst.still, worst.kind, worst.how, a.map[gap[0]]])
	return walked

# Along the wall that the Black Forge stands against, from one side of the machine to the player on the other side. The machine is solid, takes most of the
# cell and isn't on the map: in a strip two cells wide everybody ran into the front of the machine.
func passes_by(shop: Node3D) -> Array:
	var c: Vector2i = a.cell_of(shop.position)
	var along := Vector2i(1, 0) if absf(shop.basis.z.z) > 0.5 else Vector2i(0, 1)
	var at := func(to: Vector2i) -> Vector3: return a.cell_center(to.x, to.y) + Vector3.UP * (ground() + 0.05)
	var ends := [1, -1].map(func(k: int) -> int: return range(1, 7).filter(func(n: int) -> bool: return range(1, n + 1).all(func(i: int) -> bool: return is_free(c + along * k * i))).size() * k)
	if absi(ends[0]) < 2 or absi(ends[1]) < 2:
		return []
	var from := []
	for k in 10:
		from.append(at.call(c + along * int(ends[0])) + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)))
	var walked := await walks(at.call(c + along * int(ends[1])), from)
	print("BLACK FORGE at %s: %d walked past, the last after %.1f s, longest stood %.1f s" % [c, walked.size(), walked.map(func(w: Dictionary) -> float: return w.secs).max(), walked.map(func(w: Dictionary) -> float: return w.still).max()])
	return walked

func puts(at: Vector3, kind: String) -> Node3D:
	var e = a.make_enemy(kind if kind != "crawler" else "walker")
	e.position = at
	a.game.add_child(e)
	a.alive += 1
	if kind == "crawler":
		a.Wounds.start_legless(e)
	e.rising = 0
	e.position = at + Vector3.UP * 0.02
	e.attack = 999
	e.pacing = 1.0 # no stopping to listen
	e.pacing_left = INF
	return e

func sends(goal: Vector3) -> Array:
	clear(a)
	a.alive = 100
	p.set_physics_process(false)
	p.velocity = Vector3.ZERO
	p.position = goal
	var from: Array = a.spawns.filter(func(s: Vector3) -> bool: return s.distance_to(goal) > 8)
	var graves: Array = from.duplicate() if from else a.spawns
	while from.size() < MANY: # beside a grave, never beside a place at the edge: there the enemy began inside the parapet, and stood there for good
		var edge: Variant = a.ways.way_over(a.spawns.pick_random()) if from.size() % 2 or not from else null
		from.append(edge[0] if edge else graves.pick_random() + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)))
	return await walks(goal, from)

func walks(goal: Vector3, from: Array, kinds := KINDS) -> Array:
	clear(a)
	a.alive = 100
	p.set_physics_process(false)
	p.velocity = Vector3.ZERO
	p.position = goal
	var walk := []
	var lots := 1 if not alone else from.size()
	for lot in lots:
		var on := []
		for k in mini(from.size(), MANY):
			if alone and k != lot:
				continue
			var at: Vector3 = from[k]
			var kind: String = kinds[k % kinds.size()]
			var way := way_from(at, goal, kind == "brute")
			if way == INF or way < 4:
				continue
			var e = puts(at, kind)
			on.append({e = e, kind = kind, way = way, left = way, secs = 0.0, since = 0.0, still = 0.0, where = at, how = "", speed = e.speed, from = at})
		var secs := 0.0
		var most: float = on.map(func(w: Dictionary) -> float: return LONGEST + w.way / w.speed / LAZY).max() if on else 0.0
		while secs < most and on.any(func(w: Dictionary) -> bool: return w.how == ""):
			for i in 15:
				p.position = goal
				await physics_frame
			secs += 0.25
			for w: Dictionary in on:
				if w.how == "":
					looks(w, goal, secs)
					if w.how == "" and secs > LONGEST + w.way / w.speed / LAZY:
						w.how = "never"
						w.where = w.at
						w.e.free()
		for w: Dictionary in on:
			if w.how == "":
				w.how = "never"
				w.where = w.e.position
				w.secs = secs
				w.e.free()
			w.erase("e")
		walk.append_array(on)
	return walk

func looks(w: Dictionary, goal: Vector3, secs: float) -> void:
	w.secs = secs
	if not is_instance_valid(w.e) or w.e.is_queued_for_deletion() or w.e.health <= 0:
		w.how = "fell" if w.get("tips", false) or w.get("at", w.from).y < ground() - 3.6 else "died"
		w.where = w.get("at", w.from)
		return
	var e = w.e
	if e.rising > 0:
		w.how = "went under"
		w.where = w.at
		w.e.free()
		return
	w.at = e.position if not e.parts else e.parts[0].position
	w.tips = e.upset != null or w.get("tips", false) # another enemy pushed the enemy at an edge (brink.gd)
	var to: Vector3 = goal - w.at
	if absf(to.y) < 1.7 and Vector2(to.x, to.z).length() < 2.3:
		w.how = "came"
		w.e.free()
		return
	if e.parts or e.upset or e.getting_up > 0: # knocked over in the crowd, which is no jam
		w.since += 0.25
		return
	var left := way_from(w.at, goal, w.kind == "brute")
	if left < w.left - 0.5:
		w.left = left
		w.since = secs
	elif secs - w.since > w.still:
		w.still = secs - w.since
		w.where = w.at
		if w.still > STANDS * 2: # what holds the enemy
			w.held = "on the way %s, goes %s, touches %s" % [e.route.slice(0, 3), e.velocity.snappedf(0.01), range(e.get_slide_collision_count()).map(func(i: int) -> String: return touched(e.get_slide_collision(i)))]
		if (trace == w.kind or trace == "all") and w.still > 2 and w.still < 8:
			print("TRACE %s %.2f s at %s goal %s left %.1f of %.1f route %s goes %s sees %s wall %s touches %s" % [w.kind, secs, (w.at - Vector3.UP * ground()).snappedf(0.01), (goal - Vector3.UP * ground()).snappedf(0.01), left, w.left, e.route.slice(0, 6), e.velocity.snappedf(0.01), e.sees, e.is_on_wall(),
				range(e.get_slide_collision_count()).map(func(i: int) -> Array: return [e.get_slide_collision(i).get_collider().name, e.get_slide_collision(i).get_position().snappedf(0.01), e.get_slide_collision(i).get_normal().snappedf(0.01)])])

func touched(hit: KinematicCollision3D) -> String:
	var shape: Node3D = hit.get_collider_shape()
	return "%s %s from %s" % [hit.get_collider().name, shape.shape.size.snappedf(0.01) if shape.shape is BoxShape3D else "slanted", hit.get_normal().snappedf(0.01)]

# Where enemies stood, the worst places first.
func places(bad: Array) -> void:
	var by := {}
	for w: Dictionary in bad:
		var c := Vector3i(floori(w.where.x / 2), roundi((w.where.y - ground()) / 1.5), floori(w.where.z / 2))
		var place: Variant = null
		for k: Vector3i in by:
			if (k - c).length_squared() <= 2:
				place = k
		if place == null:
			place = c
			by[place] = []
		by[place].append(w)
	var order := by.keys()
	order.sort_custom(func(x: Vector3i, y: Vector3i) -> bool: return by[x].size() > by[y].size())
	for c: Vector3i in order:
		print("   at %s: %s" % [c, ", ".join(by[c].map(func(w: Dictionary) -> String: return "%s %s after %.0f s, stood %.0f s at (%.1f, %.1f, %.1f)" % [w.kind, w.how, w.secs, w.still, w.where.x, w.where.y - ground(), w.where.z]))])
		if maps:
			print(around(Vector2i(c.x, c.z)))

# The map around a cell: = is a walkway over the floor, ~ a walkway under the floor, x something that isn't on the map.
func around(c: Vector2i, far := 6) -> String:
	var text := ""
	for y in range(c.y - far, c.y + far + 1):
		text += "      %4d " % y
		for x in range(c.x - far, c.x + far + 1):
			var at := Vector2i(x, y)
			var sign: String = a.map.get(at, " ")
			if a.rig and Vector3i(x, 1, y) in a.rig.rig.decks:
				sign = "=" if sign in "." else {"c": "€", "/": "%", " ": "-"}.get(sign, sign.to_lower())
			elif a.rig and Vector3i(x, -1, y) in a.rig.rig.decks:
				sign = "~"
			elif sign in "." and a.grid.is_in_boundsv(at) and a.grid.is_point_solid(at):
				sign = "x"
			text += sign + ("<" if at == c else " ")
		text += "\n"
	return text

func summary() -> void:
	for kind: String in ["walker", "runner", "host", "brute", "crawler"]:
		var some := all.filter(func(w: Dictionary) -> bool: return w.kind == kind)
		if not some:
			continue
		var fast := some.map(func(w: Dictionary) -> float: return w.way / w.secs / w.speed)
		fast.sort()
		var still := some.map(func(w: Dictionary) -> float: return w.still)
		still.sort()
		print("%s: %d, %d came, share of the speed: middle %.2f, slowest tenth %.2f; stood: middle %.1f s, longest tenth %.1f s, longest %.1f s" % [kind, some.size(), some.filter(func(w: Dictionary) -> bool: return w.how == "came").size(),
			fast[fast.size() / 2], fast[fast.size() / 10], still[still.size() / 2], still[still.size() * 9 / 10], still[-1]])
