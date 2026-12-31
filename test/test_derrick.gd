extends "res://test/test_fps.gd"
# The derrick of an oil rig, and the job on every floor with a derrick. "headroom": nothing of any floor stands so high that the next floor comes down through the thing
# (the user, 2026-12-29: "the oil rig phases through the next floor").
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_derrick.gd -- headroom

func _initialize() -> void:
	await call(OS.get_cmdline_user_args()[0])
	await finish()

# Every box, lamp and solid thing of a floor that reaches higher than the next floor's underside: what, and how high.
func too_high(a, root: Node3D) -> Dictionary:
	var most: float = a.FLOOR_H - a.SLAB_H
	var found := {}
	var stairs := [] # which have to get up there
	stairs.append_array(a.steps)
	var looks := func(at: Transform3D, size: Vector3, what: Node) -> void:
		var box := at * AABB(-size / 2, size)
		if box.end.y <= most + 0.02:
			return
		var from: Node = what
		while from != root and not from.get_script():
			from = from.get_parent()
		var name := "%s %s" % ["solid" if what is CollisionShape3D else "box", from.get_script().resource_path.get_file() if from != root else "of the floor"]
		found[name] = maxf(found.get(name, 0.0), box.end.y)
	for m: Node in root.find_children("*", "Node3D", true, false):
		var at := Transform3D()
		var from: Node = m
		var seen := true
		while from != root:
			if from is Node3D:
				at = from.transform * at
				seen = seen and from.visible
			from = from.get_parent()
		if m is CollisionShape3D and m.shape is BoxShape3D and not m.disabled and m.get_parent() is StaticBody3D and m.get_parent().collision_layer & (a.WORLD | a.GRATE):
			looks.call(at.orthonormalized(), m.shape.size, m)
		if not seen or m in stairs or m.get_parent() in stairs:
			continue
		if m is MultiMeshInstance3D and m.has_meta("boxes"):
			for b: Array in m.get_meta("boxes"):
				looks.call(at * b[0].orthonormalized(), b[1] * b[0].basis.get_scale(), m)
		elif m is MultiMeshInstance3D and m.multimesh:
			for i in m.multimesh.instance_count:
				looks.call(at * m.multimesh.get_instance_transform(i).orthonormalized(), m.multimesh.get_instance_transform(i).basis.get_scale(), m)
		elif m is MeshInstance3D and m.mesh is BoxMesh:
			looks.call(at.orthonormalized(), m.mesh.size * at.basis.get_scale(), m)
	return found

func headroom() -> void:
	var a: Node3D = await new_game()
	var bad := {}
	var plans := {}
	var many := 0
	for k in 60:
		var tower: int = [99695, 1, 861501][k] if k < 3 else k * 2477
		for n: int in [2 + k % 22, 3 + k * 3 % 20]:
			a.tower_seed = tower
			a.Floors.picked.clear()
			if k % 2 and not a.Floors.one_way(n, tower):
				a.Floors.picked[n] = a.Floors.other_way(tower, n)
			var site = a.mason.ask(n)
			site.finish()
			var plan: String = a.Floors.plan_of(tower, n)
			if plan == "crane": # the crane has flown away by then (is_down in crane.gd),
				site.root.get_node("crane").is_over()
			elif plan in a.Rig.DERRICKS: # and the derrick has fallen
				site.root.get_node("rig").derrick.is_over()
			plans[plan] = plans.get(plan, 0) + 1
			many += 1
			var all := too_high(a, site.root)
			for what: String in all:
				bad.get_or_add("%s, %s" % [plan, what], []).append("%d:%d %.1f m" % [tower, n, all[what]])
			site.root.free()
			await process_frame
	for what: String in bad:
		print("WRONG too high for the next floor: %s, on %s" % [what, bad[what].slice(0, 4)])
	check(bad.is_empty(), "nothing on any floor reaches the floor above (%d floors, %s)" % [many, plans])
	a.free()

# The derrick and the drill have a shaft alone: no walkway, no ramp and no platform there, below the floor or above. The player walked through the drill on a ramp. And no cloth
# hangs through a walkway: a banner came down through the grating beside a wall (both the user, 2026-12-29).
func shaft() -> void:
	var a: Node3D = await new_game()
	var inside := []
	var through := []
	var poles := []
	var shut := []
	var many := 0
	var built := 0
	var walkways := 0
	for tower in [93745] + range(1, 400):
		for n: int in [3, 11, 16] if tower < 9999 else [6]:
			a.Floors.picked.clear()
			var rig: Dictionary = a.Rig.of(tower, n)
			if not rig:
				continue
			many += 1
			walkways += int(rig.decks.keys().any(func(d: Vector3i) -> bool: return d.y == 1)) # and there are still walkways to go up to
			for r: Dictionary in rig.ramps:
				if r.level == 1 and a.Floors.generate(tower, n)[r.top] in "#c":
					shut.append([tower, n, r.top])
			if rig.kind in a.Rig.DERRICKS and rig.holes:
				var hole: Rect2i = rig.holes[0]
				for d: Vector3i in rig.decks:
					if hole.has_point(Vector2i(d.x, d.z)):
						inside.append([tower, n, d])
				for r: Dictionary in rig.ramps:
					if range(0, a.Rig.LONG + 2).any(func(k: int) -> bool: return hole.has_point(r.top + r.way * k)):
						inside.append([tower, n, r])
			if built < 15 and tower > 20:
				built += 1
				a.tower_seed = tower
				var site = a.mason.ask(n)
				site.finish()
				for m: Node3D in site.root.find_children("*", "MultiMeshInstance3D", true, false):
					for one: Array in m.get_meta("on", {}).values().reduce(func(sum: Array, some: Array) -> Array: return sum + some, []):
						var nail: Vector3 = one[1].origin # the walkways' own rags hang on the railings, a metre higher, or below the grating
						if nail.y > a.Rig.HIGH and nail.y < a.Rig.HIGH + 0.95 and Vector3i(floori(nail.x / a.CELL), 1, floori(nail.z / a.CELL)) in rig.decks:
							through.append([tower, n, nail])
				for m: Node3D in site.root.find_children("*", "MultiMeshInstance3D", true, false):
					for b: Array in m.get_meta("boxes", []): # a floodlight stood up through a walkway (the user, tower 93745, floor 6)
						if absf(b[1].y - 3.8) < 0.01 and b[1].x < 0.12 and range(9).any(func(i: int) -> bool: return Vector3i(floori(b[0].origin.x / a.CELL) + i % 3 - 1, 1, floori(b[0].origin.z / a.CELL) + i / 3 - 1) in rig.decks):
							poles.append([tower, n, b[0].origin])
				site.root.free()
				await process_frame
	check(poles.is_empty(), "no floodlight stands up through a walkway (%d) %s" % [poles.size(), poles.slice(0, 3)])
	check(many > 60 and inside.is_empty(), "no walkway and no ramp goes through a derrick, on %d floors %s" % [many, inside.slice(0, 3)])
	check(shut.is_empty(), "nothing shuts the way out from under a ramp %s" % [shut.slice(0, 3)])
	check(walkways == many, "and every rig still has walkways (%d of %d)" % [walkways, many])
	check(built > 10 and through.is_empty(), "no banner hangs through a walkway, on %d floors: %d %s" % [built, through.size(), through.slice(0, 3)])
	a.free()

# A floor with a derrick, and nobody on the floor who isn't needed here.
func up_to(a, tower: int, n: int) -> void:
	a.Floors.picked.clear()
	a.tower_seed = tower
	a.go_to_floor(n)
	await frames(3)

# In front of a valve, with the eyes on the wheel.
func at_valve(a, p, i: int) -> void:
	var v = a.goal.valves
	p.velocity = Vector3.ZERO
	p.position = a.goal.to_global(a.goal.spots[i]) + v.fronts[i] * 1.2 + Vector3.UP * 0.05
	p.rotation.y = atan2(v.fronts[i].x, v.fronts[i].z)
	p.camera.rotation.x = -0.2

# Every floor with a derrick has the job, and the player gets to all three valves.
func valves() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	var bad := []
	var tight := []
	var many := 0
	var least := INF
	for k in 300:
		if many >= 40:
			break
		var tower: int = 3 + k * 2477
		var n: int = [3, 6, 8, 9, 11, 13, 16, 21][k % 8]
		if a.Floors.usual_plan(tower, n) not in a.Rig.DERRICKS:
			continue
		many += 1
		await up_to(a, tower, n)
		a.timer = INF
		a.to_spawn = 0
		var g = a.goal
		var what := "%d:%d" % [tower, n]
		if not g or g.kind != "blowout" or g.spots.size() != 3 or not a.rig.derrick or g.spots.filter(func(s: Vector3) -> bool: return s.y > 1).size() != 1:
			bad.append([what, "no job", g.spots if g else null])
			continue
		for i in 3:
			var s: Vector3 = g.spots[i]
			var cell: Vector2i = a.cell_of(s)
			var front: Vector3 = g.to_global(s) + g.valves.fronts[i] * a.CELL
			var way: Array = a.path(a.stairs_foot() + Vector3.UP * a.floor_y(n), front)
			if way.is_empty() or way[-1] != a.cell_of(front) or cell in way and s.y < 1:
				bad.append([what, i, "no way", way.size()])
			if s.y < 1 and (a.map[cell] != "." or a.Floors.kept_clear(cell, n) or a.spawns.any(func(o: Vector3) -> bool: return a.cell_of(o) == cell)):
				bad.append([what, i, "stands in something", a.map[cell]])
			if g.valves.jets.filter(func(j: Dictionary) -> bool: return j.valve == i).size() < 2:
				bad.append([what, i, "hardly any pipes"])
			for other in i:
				least = minf(least, s.distance_to(g.spots[other]))
			at_valve(a, p, i)
			await frames(12)
			if g.at_cord() != i or g.prompt() != "[F] TURN THE VALVE" or absf(p.position.y - g.to_global(s).y) > 0.4:
				tight.append([what, i, g.at_cord(), p.position - g.to_global(s)])
			for turn: int in [-60, 60, -80, 80, 120, 180]: # in front and a little from the side, and never from behind
				var off: Vector3 = Vector3(g.valves.WHEEL.x, 0.05, g.valves.WHEEL.z) + Vector3.BACK.rotated(Vector3.UP, deg_to_rad(turn)) * 0.9
				p.global_position = g.rigs[i].to_global(off)
				p.rotation.y = g.rigs[i].global_rotation.y + atan2(off.x, off.z)
				if (g.at_cord() == i) != (absi(turn) < 70):
					tight.append([what, i, "from %d degrees" % turn, g.at_cord()])
		var graves: Array = a.spawns.filter(func(s: Vector3) -> bool: return a.path(s, a.stairs_foot() + Vector3.UP * a.floor_y(n)).size() < 2)
		if graves:
			bad.append([what, "a grave is cut off", graves.size()])
	check(bad.is_empty() and many == 40, "%d floors with a derrick have three valves each, one up on the walkways, with a way to each %s" % [many, bad.slice(0, 5)])
	check(tight.is_empty(), "and the player can stand there and turn every wheel %s" % [tight.slice(0, 5)])
	check(least > 6, "the valves are spread over the floor (%.0f m at least)" % least)
	a.free()

# From the first valve to the next floor.
func job() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	for of: Array in [[5, 3], [1, range(6, 60).filter(func(n: int) -> bool: return a.Goals.of(1, n) == "blowout")[0]]]:
		await up_to(a, of[0], of[1])
		var g = a.goal
		var d = a.rig.derrick
		var most := 0
		await frames(60)
		for i in 3:
			var secs := 0.0
			at_valve(a, p, i)
			await frames(5)
			Input.action_press("use")
			for k in 60 * 12:
				at_valve(a, p, i)
				await physics_frame
				secs += 1.0 / 60
				if i == 0 and k == 60 * 1: # let go, and the wheel stays where the wheel is
					Input.action_release("use")
					await frames(60)
					check(g.shares[0] > 0.1 and g.shares[0] < 0.7 and p.kit.how == "" and p.gun.visible, "the player lets go of the wheel, and the valve stays as far shut (%.2f)" % g.shares[0])
					Input.action_press("use")
				if g.shares[i] >= 1:
					break
			Input.action_release("use")
			check(g.shares[i] >= 1 and secs > 2 and secs < 5.5, "valve %d is shut after %.1f s" % [i + 1, secs])
			await frames(40)
			check(p.kit.how == "", "and the player has both hands back")
			most = maxi(most, a.alive)
			check(a.rig.speed > 1 + 2 * i and d.pressure > 0.2 * (i + 1), "the rig gets angrier (drill %.1f, pressure %.2f)" % [a.rig.speed, d.pressure])
		check("GET AWAY" in g.line() and a.next == null and not g.done and d.t < 0, "after the third valve there's time to get away (%s)" % g.line())
		var jets: Array = g.valves.jets
		check(jets.size() >= 6, "pipes have burst (%d)" % jets.size())
		p.position = a.stairs_foot() + Vector3.UP * (a.floor_y(of[1]) + 0.05)
		var hit: Variant = dummy(a, d.to_global(d.c + d.way * (d.wide.x + 1.0)) + Vector3.UP * 0.1)
		for k in 60 * 14:
			await physics_frame
			most = maxi(most, a.alive)
			if g.done:
				break
		check(g.done and d.t >= 0 and most >= 5, "enemies came with every valve (%d at once), and then the derrick blows" % most)
		var came := false # the next floor while there's still something in the way
		var secs := 0.0
		for k in 60 * 60:
			await physics_frame
			secs += 1.0 / 60
			if a.next and not d.is_down():
				came = true
			if a.next:
				break
			if secs > 9 and k % 60 == 0:
				a.slay_all()
		check(not is_instance_valid(hit) or hit.health <= 0 or hit.parts, "an enemy who stands by the derrick flies")
		check(a.next != null and not came and d.is_down(), "the derrick is over the edge before the next floor comes down (%.1f s)" % secs)
		await frames(60 * 8)
		check(d.gone and not d.mast.visible, "in the street there is nothing left of the derrick")
		var high := too_high(a, a.level)
		check(high.is_empty(), "nothing of the floor reaches the next floor %s" % [high])
		check(a.path(a.stairs_foot() + Vector3.UP * a.floor_y(of[1]), a.goal.to_global(a.goal.spots[1]) + a.goal.valves.fronts[1] * 2).size() > 1, "and the ways are free")
		check(a.level.get_meta("wrecks", []).size() > 0, "a piece of the parapet went with the derrick")
	a.free()

# However else the floor ends, the derrick falls first.
func skipped() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	await up_to(a, 5, 3)
	await frames(60)
	a.slay_all()
	a.floor_cleared()
	var d = a.rig.derrick
	check(a.next == null and d.t >= 0, "a floor that is over in another way lets the derrick fall first")
	var secs := 0.0
	while not a.next and secs < 20:
		await physics_frame
		secs += 1.0 / 60
	var left := get_nodes_in_group("enemies").filter(func(e: Node3D) -> bool: return e.position.y < a.floor_y(4) - 1 and a.rush.above.there.all(func(o: Dictionary) -> bool: return e not in o.values())).map(func(e: Node3D) -> Array: return [e.kind, e.position, e.health, e.rising])
	check(a.next != null and d.is_down() and secs < 5 and left.is_empty(), "and then the next floor comes (%.1f s, %s)" % [secs, left])
	await frames(200)
	check(too_high(a, a.level).is_empty(), "with nothing in the way")
	p.position = a.stairs_foot()
	a.enter_next()
	await frames(150)
	check(a.wave == 4 and a.level.get_node_or_null("rig") == null, "the player is on floor 4")
	a.go_back(3)
	await frames(120)
	check(a.rig and a.rig.derrick.gone and a.goal == null and too_high(a, a.level).is_empty(), "back on that floor only the stump of the derrick is there")
	# The player falls while two valves are shut, and comes back up
	await up_to(a, 5, 3)
	await frames(40)
	a.goal.shares[0] = 1.0
	a.goal.shares[1] = 0.5
	p.last.writes_down()
	check(p.last.owed[3].goal[0][0] >= 1.0, "the player falls, and the tower remembers the valves")
	p.last.owed.clear()
	var under = a.mason.ask(3, {high = 60.0, holes = [Rect2i(6, 6, 2, 2)]})
	under.finish()
	check(under.root.get_node("rig").derrick.gone and too_high(a, under.root).is_empty(), "on the way down through the tower no derrick stands")
	under.root.free()
	await process_frame
	a.free()
