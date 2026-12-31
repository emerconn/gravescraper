extends "res://test/test_fps.gd"
# A dead player who plays on inside an enemy (soul.gd), alone, as `soul` in the console shows. With friends: `souls` in test_coop_events.gd.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_soul.gd -- soul    With the name of a function after `soul`, only that function.

func _initialize() -> void:
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["slips_in", "three_saves", "falls_apart", "gun_and_door", "floor_ends", "dies_inside", "nobody_there"]:
		var a: Node3D = await new_game()
		a.timer = 99999.0
		a.to_spawn = 0
		clear(a)
		a.wave = 1
		await call(part, a, a.player)
		for key: String in ["forward", "shoot", "aim", "use"]:
			Input.action_release(key)
		a.free()
		await frames(2)
	await finish()

# The player lies there, and is inside a walker.
func dead(a, p, kinds := ["walker"]) -> Array:
	stand_at(a, p, Vector3(18, 0, 18))
	var all := []
	for k in kinds.size():
		all.append(dummy(a, Vector3(14 + k * 2.6, 0, 9), kinds[k]))
	for e in all:
		e.speed = 1.9
		e.health = 400
		e.max_health = 400
	await frames(5)
	print(a.hud.console.run("soul"))
	for i in 240:
		await physics_frame
		if a.soul.rides():
			break
	check(a.soul.rides(), "the player slips into an enemy")
	return all

func slips_in(a, p) -> void:
	var before: int = a.alive
	await dead(a, p)
	if not a.soul.rides():
		return
	var e = a.soul.rider.e
	check(e.is_in_group("allies") and a.alive == before, "nobody counts that enemy (%d alive, %d before)" % [a.alive, before])
	await frames(10)
	check(a.soul.eye.current and a.soul.eye.global_position.distance_to(e.position + Vector3.UP * 1.45) < 0.6, "the player looks out of the enemy's eyes (%s)" % (a.soul.eye.global_position - e.position))
	a.soul.yaw = 0.0
	var from: Vector3 = e.position
	Input.action_press("forward")
	await frames(60)
	Input.action_release("forward")
	var went: Vector3 = e.position - from
	check(went.length() > 1.2 and went.z < 0 and p.down, "and walks with the enemy's legs (%s)" % went)
	check(p.position.distance_to(a.level.position + Vector3(18, 0, 18)) < 3, "while the player's own body lies there")

func three_saves(a, p) -> void:
	var all: Array = await dead(a, p, ["walker", "walker", "runner", "walker"])
	for n in 3:
		if a.soul.rides():
			a.soul.rider.life = 9999.0
		var foe = null
		for e in all:
			if is_instance_valid(e) and not a.soul.saved.has(e.tag) and e.is_in_group("enemies") and e.health > 0:
				foe = e
				break
		if not foe or not a.soul.rides():
			check(false, "there is an enemy for save %d (%s)" % [n + 1, a.soul.rides()])
			return
		foe.position = p.position + Vector3(2.0, 0, 0)
		var e = a.soul.rider.e
		e.position = foe.position + Vector3(1.4, 0, 0)
		a.soul.yaw = PI / 2
		if n < 2:
			await frames(2)
			Input.action_press("aim")
			await frames(30)
			check(a.soul.rider.grip != null and foe.feud == a.soul.rider.grip, "the player holds an enemy fast")
			await frames(45)
			Input.action_release("aim")
			await frames(5)
			check(foe.feud == null or foe.feud != a.soul.rider.grip, "and lets go")
		else:
			foe.health = 5
			Input.action_press("shoot")
			await frames(50)
			Input.action_release("shoot")
		check(a.soul.saves == n + 1 or n == 2 and not p.down, "save %d (%d)" % [n + 1, a.soul.saves])
		if n < 2:
			foe.position = p.position + Vector3(9, 0, 9)
	await frames(30)
	check(not p.down and not a.soul.rides() and p.camera.current, "after three saves the player stands again (health %d)" % p.health)

func falls_apart(a, p) -> void:
	await dead(a, p, ["walker", "runner"])
	var e = a.soul.rider.e
	for k in 40:
		if not is_instance_valid(e) or not e.feud:
			break
		e.hurt(200)
		await frames(1)
	await frames(5)
	check(not a.soul.rides(), "a friend's shots tear the body apart")
	for i in 180:
		await physics_frame
		if a.soul.rides():
			break
	check(a.soul.rides() and a.soul.rider.e != e, "and the player slips into the next enemy (waited %.1f s, last '%s', %s)" % [a.soul.waits, p.last.how, get_nodes_in_group("enemies").map(func(o) -> Array: return [o.kind, o.health, o.feud, o.upset, o.parts.size(), o.getting_up, a.soul.fits(o)])])

func gun_and_door(a, p) -> void:
	await dead(a, p)
	var e = a.soul.rider.e
	check(not a.soul.gun.is_empty(), "the player's gun lies there")
	e.position = a.soul.gun.at + Vector3(0.8, 0, 0)
	e.position.y = a.level.position.y
	await frames(3)
	Input.action_press("use")
	await frames(3)
	Input.action_release("use")
	check(a.soul.gun.get("held", false), "the dead hand takes the gun")
	var foe = dummy(a, Vector3(18, 0, 8), "walker")
	e.position = Vector3(18, a.level.position.y, 14)
	a.soul.yaw = 0.0
	foe.position.y = a.level.position.y
	await frames(2)
	var had: int = foe.health
	Input.action_press("shoot")
	await frames(60 * 6)
	Input.action_release("shoot")
	check(not is_instance_valid(foe) or foe.health < had, "and shoots badly, but shoots")
	check(a.soul.gun.is_empty(), "until the gun is empty")

func floor_ends(a, p) -> void:
	a.timer = 40.0
	var all: Array = await dead(a, p, ["walker", "walker"])
	for e in all:
		if is_instance_valid(e) and e.is_in_group("enemies"):
			a.slay(e)
	a.timer = 0.0
	for i in 600:
		await physics_frame
		if a.next:
			break
	check(a.next != null, "the floor ends with the dead player inside an enemy (%d alive)" % a.alive)
	await frames(30)
	check(not p.down and not a.soul.rides(), "and the player stands again")

# No enemy is here for the player, so a zombie digs out of a grave.
func nobody_there(a, p) -> void:
	stand_at(a, p, Vector3(18, 0, 18))
	a.to_spawn = 5
	a.soul.alone = true
	p.down = true
	p.fall.knock_down(p.basis.z)
	var before: int = a.alive
	for i in 60 * 14:
		await physics_frame
		if a.soul.rides():
			break
	check(a.soul.rides() and a.soul.rider.e.rising > 0 and a.alive == before, "without an enemy a zombie digs out of a grave, and nobody counts that zombie (%.1f s, %d alive, %d before)" % [a.soul.waits, a.alive, before])
	await frames(240)
	check(a.soul.rides() and a.soul.rider.e.rising <= 0 and absf(a.soul.rider.e.position.y - a.level.position.y) < 0.3, "and the player walks on")

func dies_inside(a, p) -> void:
	await dead(a, p, ["walker", "walker"])
	a.soul.rider.e.launch(Vector3.RIGHT, 14)
	await frames(200)
	if a.soul.rides():
		a.soul.rider.e.queue_free()
	await frames(200)
	check(a.soul.rides(), "thrown, gone, and in the next one")
	a.game_over()
	await frames(30)
	check(not a.soul.rides(), "the end of the run ends the dead player's walk")
