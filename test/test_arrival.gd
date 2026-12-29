extends "res://test/test_fps.gd"
# How a run begins (arrival.gd): the helicopter, the rope, the pistol, the salute.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_arrival.gd -- arrives    With the name of a function after the suite, only that function.

func _initialize() -> void:
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["whole", "menu", "lets_go", "lowest", "skips", "interrupted", "leaves_alone", "every_tower"]:
		await call(part)
	await finish()

func arrives(tower := 1) -> Node3D:
	var a: Node3D = await new_game()
	a.tower_seed = tower
	a.hud.console.run("arrive")
	await frames(2)
	return a

func until(a: Node3D, when: float) -> void:
	while is_instance_valid(a.arrival) and a.arrival.t < when:
		await physics_frame

# Nobody touches a key.
func whole() -> void:
	var a: Node3D = await arrives()
	var s = a.arrival
	var p = a.player
	check(s.stage == "lies" and p.position.y < -100 and not p.gun.visible and a.hud.is_quiet(), "the player lies in the grave without a gun (%s, %.0f m)" % [s.stage, p.position.y])
	await until(a, s.LIFTS + 1.2)
	check(s.stage == "hangs" and p.grabbing.size() == 2 and p.limbs.hips.visible, "the rope pulls the player out")
	var least := 99.0
	var jumps := 0.0
	var before: Vector3 = p.camera.global_position
	while s.t < s.ROOF:
		await physics_frame
		var hand: Vector3 = p.grabbing[0].global_position
		least = minf(least, 1.0 if minf(hand.distance_to(s.hold(0, 0.0)), hand.distance_to(s.hold(0, 1.0))) < 0.35 else 0.0)
		jumps = maxf(jumps, before.distance_to(p.camera.global_position))
		before = p.camera.global_position
	check(least > 0, "the player's hands stay on the rope")
	check(jumps < 1.1, "and the player never jumps from one place to another (%.2f m in a step)" % jumps)
	check(a.wave == 0, "the first floor waits")
	await until(a, s.OFF + 1.4)
	check(s.stage == "waits" and p.is_on_floor() and a.is_roof(p.position) and p.position.distance_to(s.spot) < 2.5, "after a while the player lets go without a key, and stands on the roof (%s from %s)" % [p.position, s.spot])
	await until(a, s.SIDE + 0.2)
	var near := 99.0 # the boxes of the helicopter that are lower than the parapet, from the outside of the parapet
	var hull: MeshInstance3D = s.look.get_child(0)
	for v: Vector3 in hull.mesh.get_faces():
		var off: Vector3 = hull.global_transform * v - s.spot
		if off.y < a.PARAPET_H + 0.05:
			near = minf(near, off.dot(s.out) - s.EDGE - a.PARAPET_W)
	check(near > 0.0 and near < 0.8, "the helicopter stands right outside the parapet (%.2f m)" % near)
	var top := 0.0 # of the helmet, from the floor of the cabin
	for m: MeshInstance3D in s.look.head.find_children("*", "MeshInstance3D", true, false):
		for k in 8:
			top = maxf(top, (s.look.global_transform.affine_inverse() * m.global_transform * m.get_aabb().get_endpoint(k)).y)
	check(top < 1.1, "the soldier's helmet stays under the roof of the cabin (%.2f m)" % top)
	await until(a, s.THROWS + 0.7)
	check(s.tossed.size() == 1, "a pistol is in the air")
	await until(a, s.THROWS + s.LEAVES_HAND + s.FLIES + 0.1)
	check(s.stage == "looks" and p.gun.visible and not p.weapon().has("away") and s.tossed.is_empty(), "the player catches the pistol")
	await until(a, s.LEAVES - 0.1)
	check(a.wave == 0 and s.t < 35, "the scene is short (%.1f s)" % s.LEAVES)
	await until(a, s.LEAVES + 4.0)
	check(a.wave == 1 and s.stage == "over" and p.grabbing.is_empty() and not a.hud.is_quiet(), "then the first floor begins")
	await until(a, 99.0)
	await frames(3)
	check(a.arrival == null and a.find_children("*", "SpotLight3D", true, false).filter(func(l: Node) -> bool: return l.spot_range > 50).is_empty(), "and nothing of the scene is left")
	Input.action_press("shoot")
	await frames(3)
	Input.action_release("shoot")
	check(p.weapon().ammo < p.weapon().stats.mag, "the pistol shoots")
	a.free()

# Out of the real menu, and back into the menu in the middle of the scene.
func menu() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	a.hud.movement.set_value_no_signal(1.0) # other suites change the settings at the same time, and without view movement nobody flies
	a.hud.lie_down()
	a.need_mouse = true
	a.loaded = false
	a.Arrival.off = false
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	a._unhandled_input(click)
	check(not a.playing, "a click while the game still loads does nothing, or the player would miss the helicopter")
	a.loaded = true
	await frames(5)
	check(a.hud.grave.how == "menu" and a.get_tree().paused and a.arrival == null and a.hud.grave.spots[0].name.text != "", "first there's the menu, with something to read")
	a._unhandled_input(click)
	await frames(5)
	check(a.arrival != null and a.arrival.stage == "lies" and p.camera.current and a.hud.grave.staged and a.hud.grave.visible, "CLIMB OUT, and the helicopter is on the way")
	check(a.hud.grave.writing.all(func(n: Variant) -> bool: return not is_instance_valid(n) or not n.visible), "with nothing left to read on the walls")
	for when: float in [3.0, 14.0]:
		await until(a, when)
		a.playing = false
		await frames(5)
		var at: float = a.arrival.t
		await frames(30)
		check(a.arrival.t == at and a.hud.grave.eye.current and a.hud.grave.how == "menu", "%.0f s: the scene waits while the player is in the menu" % when)
		a.playing = true
		await frames(5)
		check(a.arrival.t > at and p.camera.current and a.hud.grave.visible == (when < 9), "%.0f s: and goes on where the scene was" % when)
	await until(a, a.arrival.LEAVES + 4)
	check(a.wave == 1 and p.is_on_floor() and p.gun.visible, "and the player gets up there with a pistol")
	a.free()

func lets_go() -> void:
	var a: Node3D = await arrives(3)
	var s = a.arrival
	await until(a, s.ROOF + 0.3)
	Input.action_press("use")
	await frames(2)
	Input.action_release("use")
	check(s.stage == "waits" and s.t >= s.OFF, "F opens the hands, and the helicopter doesn't wait any longer")
	await frames(70)
	check(a.player.is_on_floor() and a.is_roof(a.player.position), "and the player lands")
	a.free()

func skips() -> void:
	for when: float in [1.0, 9.0, 15.0, 27.0]:
		var a: Node3D = await arrives(5)
		var s = a.arrival
		await until(a, when)
		Input.action_press("jump")
		await frames(int(s.HOLDS * 60) + 4)
		Input.action_release("jump")
		check(s.stage == "over" and s.t >= s.LEAVES and a.player.gun.visible and a.player.grabbing.is_empty(), "%.0f s: a key held down skips the scene at once" % when)
		await frames(100)
		check(a.player.is_on_floor() and a.is_roof(a.player.position) and a.wave == 1, "%.0f s: the player stands on the roof and the floor begins (%s, floor %d)" % [when, a.player.position, a.wave])
		a.free()

# The lowest of four players hangs over the roof too, and not in the roof.
func lowest() -> void:
	var a: Node3D = await arrives(4)
	var s = a.arrival
	await until(a, s.DROPS + 0.2)
	s.order = [7, 8, 9, 0]
	while s.ropes.size() < 4:
		s.ropes.append(s.new_rope())
	s.clinger = s.Clinger.new(s)
	s.add_child(s.clinger)
	s.takes_turns()
	await until(a, 17.0)
	check(s.stage == "hangs" and s.now.origin.y - a.player.position.y > 12.5, "the lowest player hangs far down (%.1f m)" % (s.now.origin.y - a.player.position.y))
	check(s.slowest == 0 and s.clinger.zombie != null, "a player who never took the rope has a zombie on the leg (%d)" % s.slowest)
	await until(a, s.ROOF + 0.2)
	check(s.clinger.falls or s.clinger.zombie == null, "and the edge of the roof takes the zombie")
	check(a.player.position.y > 0.8 and a.player.position.y < 2.5, "the helicopter takes the rope in before the roof (boots at %.1f m)" % a.player.position.y)
	Input.action_press("jump")
	await frames(70)
	check(s.stage == "waits" and a.player.position.y > -0.1, "Space lets go, and a Space that stays down doesn't skip the pistol")
	Input.action_release("jump")
	await until(a, s.THROWS + s.NEXT * 3 + s.LEAVES_HAND + s.FLIES + 0.2)
	check(a.player.gun.visible and s.stage == "looks" and a.is_roof(a.player.position) and a.player.is_on_floor(), "and the fourth pistol comes to the fourth player")
	a.free()

# Straight to another floor, from the middle of the scene.
func interrupted() -> void:
	for when: float in [3.0, 13.0, 28.0]:
		var a: Node3D = await arrives(2)
		await until(a, when)
		a.hud.console.run("floor 3")
		await frames(30)
		check(a.arrival == null and a.wave == 3 and a.player.gun.visible and a.player.grabbing.is_empty() and absf(a.player.position.y - a.floor_y(3)) < 1 and not a.hud.is_quiet(), "%.0f s: another floor ends the scene (%s)" % [when, a.player.position])
		a.free()

# Tests, seeds and the command line begin without the helicopter.
func leaves_alone() -> void:
	var a: Node3D = await new_game()
	a.hud.movement.set_value_no_signal(1.0)
	a.loaded = true
	a.Arrival.off = true
	check(not a.arrives() and a.arrival == null, "never when a test has switched the helicopter off")
	a.Arrival.off = false
	a.wave = 1
	check(not a.arrives() and a.arrival == null, "never in the middle of a run")
	a.wave = 0
	a.hud.lie_down()
	a.hud.movement.set_value_no_signal(0.0)
	check(not a.arrives() and a.arrival == null, "never with View movement at 0")
	a.hud.movement.set_value_no_signal(1.0)
	check(a.arrives() and a.arrival != null, "and otherwise always by air")
	a.free()
	# Dead, and CLIMB AGAIN: the new game loads, and then the helicopter comes once more (the user)
	var next: Node3D = load("res://game/arena.tscn").instantiate()
	next.goes_on = true
	root.add_child(next)
	await frames(3)
	check(next.climbs_again and not next.playing and next.arrival == null, "after a death the player lies in the grave until the next game has loaded")
	next.hud.movement.set_value_no_signal(1.0)
	next.loaded = true
	next.climbs_again = false
	next.playing = true
	await frames(5)
	check(next.arrival != null and next.arrival.stage == "lies" and next.hud.grave.staged, "and then the helicopter comes again")
	next.free()

# The way is free, whatever the city looks like.
func every_tower() -> void:
	var a: Node3D = await new_game()
	var bad := []
	for tower in range(1, 60):
		a.tower_seed = tower
		a.Floors.made.clear()
		a.Floors.picked.clear()
		a.use_map(1)
		a.city.lay_out()
		var s = a.Arrival.new(a)
		s.middle = a.city.middle * Vector3(1, 0, 1) + Vector3.UP * a.City.STREET
		s.finds_spot()
		s.plans()
		s.sorts_city()
		var room: float = s.clear(s.keys)
		if room < -0.5 or a.map.get(a.cell_of(s.spot), " ") != ".":
			bad.append([tower, snappedf(room, 0.1), s.spot])
		s.free()
	check(bad.is_empty(), "the helicopter flies through no wall %s" % [bad])
	a.free()
