extends SceneTree
# "rules" checks the rules, "bot" has a bot fight through three waves. ./test.sh runs both at once:
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test_fps.gd -- rules

var failed := false

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["rules"]: await rules()
		["bot"]: await bot()
		_: check(false, "pass rules or bot after --")
	quit(1 if failed else 0)

func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	failed = failed or not ok

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func new_game() -> Node3D:
	var a: Node3D = load("res://arena.tscn").instantiate()
	a.need_mouse = false
	root.add_child(a)
	await frames(5)
	return a

func aim(p, at: Vector3) -> void:
	var to: Vector3 = at - p.camera.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	p.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())

func rules() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var w: int = a.MAP[0].length()
	check(a.MAP.all(func(r): return r.length() == w), "map rows are equal length")
	check(a.spawns.all(func(s): return a.path(s, p.position)[-1] == a.cell_of(p.position)), "every spawn can reach the player")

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

	# Left alone, the player should get killed: proves enemies find and hurt you.
	for i in 60 * 60:
		await physics_frame
		if a.over:
			break
	check(a.over, "enemies kill an idle player (wave %d)" % a.wave)
	a.hud.sensitivity.value = 2
	a.free()

	a = await new_game()
	check(a.hud.sensitivity.value == 2, "mouse sensitivity is remembered")
	a.free()

func bot() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var low := 100
	for i in 60 * 150:
		await physics_frame
		low = mini(low, p.health)
		if a.over or a.wave > 3:
			break
		var target = null
		for e in get_nodes_in_group("enemies"):
			var eye: Vector3 = p.camera.global_position
			if e.health > 0 and a.ray(eye, e.position + Vector3.UP, a.WORLD).is_empty() \
				and (target == null or e.position.distance_to(p.position) < target.position.distance_to(p.position)):
				target = e
		if target:
			aim(p, target.position + Vector3.UP)
			Input.action_press("shoot")
		else:
			Input.action_release("shoot")
	Input.action_release("shoot")
	check(a.wave > 3 and not a.over, "bot clears three waves (wave %d, score %d, lowest health %d, enemies left %d)" % [a.wave, a.score, low, a.alive])
	check(a.score >= 2100, "kills score points")
	a.free()
