extends SceneTree
# "rules" checks the rules, "floors" checks generated floors, "bot" has a bot fight through three floors. ./test.sh runs them all at once:
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_fps.gd -- rules

var failed := false

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["rules"]: await rules()
		["bot"]: await bot()
		["floors"]: await floors()
		_: check(false, "pass rules, bot or floors after --")
	quit(1 if failed else 0)

func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	failed = failed or not ok

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func new_game() -> Node3D:
	var a: Node3D = load("res://game/arena.tscn").instantiate()
	a.need_mouse = false
	a.tower_seed = 1
	root.add_child(a)
	await frames(5)
	return a

func aim(p, at: Vector3) -> void:
	var to: Vector3 = at - p.camera.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	p.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())

# The cell in front of the bottom step.
func stairs_foot(a, n: int) -> Vector3:
	var st: Dictionary = a.stairs_of(n)
	return a.cell_center(st.cells.position.x, st.cells.position.y - 1 if st.up > 0 else st.cells.end.y)

func rules() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var z: float = p.position.z
	Input.action_press("forward")
	await frames(30)
	Input.action_release("forward")
	check(p.position.z < z - 2, "W moves forward")
	Input.action_press("jump")
	await frames(20)
	Input.action_release("jump")
	check(p.position.y > a.CRATE_H, "jump clears a crate (%.2fm)" % p.position.y)

	Input.action_press("shoot")
	await frames(60 * 4)
	check(p.reloading > 0 and p.ammo == 0, "empty magazine reloads by itself")
	Input.action_release("shoot")
	await frames(70)
	check(p.ammo == p.MAG, "reload fills the magazine")

	p.hurt(10, p.to_global(Vector3.RIGHT))
	p.hurt(10, p.position)
	check(absf(a.hud.arrow.rotation - PI / 2) < 0.01, "damage arrow points right for a hit from the right")
	check(p.health == p.MAX_HEALTH - 10, "two hits at once only count once")

	# Several floors, because what lands over the hole is random.
	var floating := 0
	for n in range(2, 12):
		var above: Node3D = a.build_floor(n)
		var hole: Rect2 = a.stairwell(n - 1)
		for thing in above.get_children():
			if thing is MeshInstance3D and thing.visible and hole.has_point(Vector2(thing.position.x, thing.position.z)):
				floating += 1
		above.free()
	check(floating == 0, "nothing floats over the open stairs (%d things)" % floating)

	# A separate game, so the stairs don't get in the way of the rest.
	var b: Node3D = await new_game()
	b.wave = 1
	b.floor_cleared()
	var well: Rect2 = b.stairwell(1)
	var under: Vector3 = Vector3(well.get_center().x, 0, well.position.y + 1) # below the high end
	b.player.position = under
	await frames(100)
	check(b.player.position.y < 0.1, "there's room to stand under the stairs")
	var old: Node3D = b.level
	b.player.position = Vector3(well.get_center().x, b.FLOOR_H, well.position.y - 1.5)
	await frames(5)
	check(b.wave == 2 and is_instance_valid(old), "the old floor stays while the hole closes")
	b.player.position = Vector3(well.get_center().x, b.FLOOR_H + 0.1, well.get_center().y)
	await frames(20)
	check(b.player.position.y > b.FLOOR_H - 0.1, "the closing hole already holds you up")
	await frames(100)
	check(not is_instance_valid(old), "the old floor goes once the hole is shut")
	b.free()

	var lost = get_first_node_in_group("enemies")
	lost.position.y = -100
	lost.sees = false
	lost.think = 1
	lost.unseen = lost.LOST
	await frames(120)
	check(lost.position.y > -0.1, "a lost zombie comes back out of a grave")

	# Left alone, the player should get killed: proves enemies find and hurt you.
	for i in 60 * 60:
		await physics_frame
		if a.over:
			break
	check(a.over, "enemies kill an idle player (floor %d)" % a.wave)
	a.hud.sensitivity.value = 2
	a.free()

	a = await new_game()
	check(a.hud.sensitivity.value == 2, "mouse sensitivity is remembered")
	a.free()

func floors() -> void:
	var a: Node3D = await new_game()
	var bad := []
	var seen := {}
	var themes := {}
	var count := 0
	for tower in range(1, 401):
		a.tower_seed = tower * 2477
		for n in range(1, 7):
			count += 1
			var map: Array = a.Floors.generate(a.tower_seed, n)
			seen["".join(map)] = true
			themes[a.Floors.theme(a.tower_seed, n).name] = true
			a.use_map(n)
			var ok: bool = map.size() == a.ROWS and map.all(func(r): return r.length() == a.COLS)
			ok = ok and map == a.Floors.generate(a.tower_seed, n) and "H" in "".join(map)
			ok = ok and a.Floors.theme(a.tower_seed, n) != a.Floors.theme(a.tower_seed, n + 1)
			for st in a.STAIRS:
				for x in st.cells.size.x + 2:
					for y in st.cells.size.y + 2:
						ok = ok and not a.grid.is_point_solid(st.cells.position + Vector2i(x - 1, y - 1))
			for s in a.spawns:
				for g in [stairs_foot(a, n), stairs_foot(a, n + 1)]: # up, and back to where you came in
					ok = ok and a.path(s, g)[-1] == a.cell_of(g)
			for x in a.COLS:
				for y in a.ROWS:
					var here: Vector3 = a.cell_center(x, y) + Vector3.UP * a.floor_y(n)
					ok = ok and a.spawns.any(func(s): return s.distance_to(here) > 10)
			if not ok:
				bad.append([a.tower_seed, n])
	check(bad.is_empty(), "%d generated floors are all fair and climbable %s" % [count, bad.slice(0, 5)])
	check(seen.size() > count * 0.99, "floors are different (%d of %d unique)" % [seen.size(), count])
	check(themes.size() == a.Floors.THEMES.size(), "every theme turns up")
	a.free()

func bot() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var low := 100
	var early := false
	var on_stairs := false
	for i in 60 * 240:
		await physics_frame
		low = mini(low, p.health)
		early = early or (a.next != null and a.alive + a.to_spawn > 0)
		if a.over or a.wave > 3:
			break
		if a.next:
			Input.action_release("shoot")
			var foot := stairs_foot(a, a.wave)
			var up: int = a.stairs_of(a.wave).up
			a.grid.fill_solid_region(a.stairs_of(a.wave).cells) # go around the stairs, not under them
			on_stairs = on_stairs or Vector2(p.position.x - foot.x, p.position.z - foot.z).length() < 0.6
			var goal := foot
			if on_stairs:
				goal = foot + Vector3(0, 0, up * a.CELL * 8)
			else:
				var route: Array = a.path(p.position, foot)
				if route.size() > 1:
					goal = a.cell_center(route[1].x, route[1].y)
			aim(p, Vector3(goal.x, p.camera.global_position.y, goal.z))
			Input.action_press("forward")
			continue
		on_stairs = false
		Input.action_release("forward")
		var target = null
		for e in get_nodes_in_group("enemies"):
			var eye: Vector3 = p.camera.global_position
			if a.ray(eye, e.position + Vector3.UP * 1.45, a.WORLD).is_empty() \
				and (target == null or e.position.distance_to(p.position) < target.position.distance_to(p.position)):
				target = e
		if target:
			aim(p, target.position + Vector3.UP * 1.45) # the head, which shows over crates
			Input.action_press("shoot")
		else:
			Input.action_release("shoot")
	Input.action_release("shoot")
	Input.action_release("forward")
	check(a.wave > 3 and not a.over, "bot clears and climbs three floors (floor %d, score %d, lowest health %d, zombies left %d)" % [a.wave, a.score, low, a.alive])
	check(absf(p.position.y - 3 * a.FLOOR_H) < 0.2, "each floor is higher than the last (%.1fm up)" % p.position.y)
	check(not early, "the next floor only appears once the wave is cleared")
	check(a.score >= 3000, "kills score points")
	a.free()
