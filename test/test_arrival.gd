extends "res://test/test_fps.gd"
# How a run begins (arrival.gd): the helicopter, the rope, the pistol, the salute.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_arrival.gd -- arrives    With the name of a function after the suite, only that function.
# The suite `title` is about the ropes of the title: no view of the menu ever shows where a rope ends, and all ropes come down before the helicopter comes.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for part: String in args.slice(1) if args.size() > 1 else ["highest", "sways", "to_the_tree", "all_down"] if args and args[0] == "title" else ["whole", "rope", "menu", "lets_go", "lowest", "skips", "interrupted", "leaves_alone", "every_tower", "apart", "flies_well"]:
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

# Tells when everything has been put in place for the picture: hands and rope move in _process, and the player already in the step before.
class Last extends Node:
	signal shown
	func _init() -> void:
		process_priority = 1000
	func _process(_delta: float) -> void:
		shown.emit()

# The user, 2026-12-30, about the rope and the hands on the rope: "perfectly up and down, looks unnatural", "two pieces of blocks phasing through each other", "a perfectly straight line".
func rope() -> void:
	var a: Node3D = await arrives()
	var last := Last.new()
	a.add_child(last)
	var s = a.arrival
	var p = a.player
	await until(a, s.LIFTS + 1.6)
	var bent := [] # metres that the rope is out of the straight line, at each moment
	var kinks := [0.0, 0.0] # degrees between two pieces, over the hand and under the hand
	var beside := 0.0 # from the rope to the middle of a fist
	var wrists := 0.0 # degrees that a wrist bends
	var slants := [99.0, 0.0] # and that a fist is tipped against the rope
	while s.t < s.ROOF - 1:
		p.rotation.y += 0.02 # the player looks all round
		p.camera.rotation.x = sin(s.t * 0.9) * 0.9
		await last.shown
		var points: PackedVector3Array = s.ropes[0].at
		var hand := points.size() - 9 # the point in the upper hand
		var most := 0.0
		for k in range(1, hand):
			most = maxf(most, points[k].distance_to(Geometry3D.get_closest_point_to_segment_uncapped(points[k], points[0], points[hand])))
		bent.append(most)
		for k in range(2, points.size()):
			kinks[int(k > hand)] = maxf(kinks[int(k > hand)], rad_to_deg((points[k] - points[k - 1]).angle_to(points[k - 1] - points[k - 2])))
		for i in 2:
			var fist: Node3D = p.grabbing[i]
			var near := INF
			for k in range(1, points.size()):
				near = minf(near, fist.global_position.distance_to(Geometry3D.get_closest_point_to_segment(fist.global_position, points[k - 1], points[k])))
			beside = maxf(beside, near)
			wrists = maxf(wrists, rad_to_deg(fist.global_basis.z.angle_to(-p.limbs.arms[i][1].global_basis.z)))
			var slant := rad_to_deg(fist.global_basis.y.angle_to(points[hand - 1] - points[hand]))
			slants = [minf(slants[0], slant), maxf(slants[1], slant)]
	bent.sort()
	check(bent[bent.size() / 2] > 0.12 and bent[-1] < 1.0, "the rope is hardly ever straight, and never flies about (%.2f m out of the line, at most %.2f)" % [bent[bent.size() / 2], bent[-1]])
	check(kinks[0] < 9 and kinks[1] < 45, "no kink between two pieces of the rope (%d degrees, and %d at the loose end)" % kinks)
	check(beside < 0.03, "the rope runs through both fists (%.3f m)" % beside)
	check(slants[1] > 25, "a fist tips along the arm (%d to %d degrees)" % slants)
	check(wrists < 15, "and no wrist bends (%d degrees)" % wrists)
	await process_frame
	a.free()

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
	check(jumps < 0.95, "and the player never jumps from one place to another (%.2f m in a step)" % jumps)
	check(a.wave == 0, "the first floor waits")
	var turned := [0.0, p.rotation.y, p.rotation.y] # in all, at the start, and a step ago
	while s.t < s.SIDE + 0.2:
		await physics_frame
		turned[0] += absf(angle_difference(turned[2], p.rotation.y))
		turned[2] = p.rotation.y
	var short := absf(angle_difference(turned[1], turned[2]))
	var door: Vector3 = (s.now * Vector3(1.2, 0.4, 0) - p.camera.global_position) * s.FLAT
	check(turned[0] < short + 0.1, "from the rope to the open door the player turns the short way (%d degrees, the short way is %d)" % [rad_to_deg(turned[0]), rad_to_deg(short)])
	check((-p.basis.z).angle_to(door) < 0.2, "and looks at the open door (%d degrees off)" % rad_to_deg((-p.basis.z).angle_to(door)))
	check(s.stage == "waits" and p.is_on_floor() and a.is_roof(p.position) and p.position.distance_to(s.spot) < 2.5, "after a while the player lets go without a key, and stands on the roof (%s from %s)" % [p.position, s.spot])
	await until(a, s.SIDE + 0.2)
	var hull: MeshInstance3D = s.look.get_child(0)
	var least_gap := 99.0 # from the lowest boxes of the helicopter to the parapet
	var inside := 0
	for v: Vector3 in hull.mesh.get_faces():
		var at: Vector3 = hull.global_transform * v
		if at.y < a.floor_y(1) + a.PARAPET_H + 0.05:
			var gap := 0.0
			while gap < 3 and a.map.get(a.cell_of(at - s.out * (gap + a.PARAPET_W)), " ") == " ":
				gap += 0.05
			least_gap = minf(least_gap, gap)
			inside += int(gap < 0.05)
	check(inside == 0 and least_gap < 1.0, "the helicopter stands right outside the parapet, and no box is in the stone (%.2f m, %d inside)" % [least_gap, inside])
	var faces: Vector3 = -s.look.soldier.global_basis.z.normalized()
	var to_you: Vector3 = ((p.position - s.look.soldier.global_position) * Vector3(1, 0, 1)).normalized()
	check(faces.dot(to_you) > 0.8, "the soldier stands in the door on the player's side, and looks at the player (%.2f)" % faces.dot(to_you))
	var grip: Vector3 = s.look.to_local(s.look.arms[1][2].global_position)
	check(Vector2(grip.x - s.Copter.POLE.x, grip.z - s.Copter.POLE.z).length() < 0.12, "and the left hand holds the pole (%s)" % grip)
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
	check(a.wave == 0 and s.t < 36, "the scene is short (%.1f s)" % s.LEAVES)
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
	var grave = a.hud.grave
	var was: Transform3D = grave.eye.global_transform
	var wide: float = grave.eye.fov
	var mouse := InputEventMouseMotion.new()
	mouse.screen_relative = Vector2(300, 0)
	a._unhandled_input(click)
	await frames(5)
	var moved := [0.0, 0.0] # metres, and radians
	check(a.air.adjustment_color_correction == a.city.film.stock[a.city.Film.YOURS], "and the colours stay as in the menu")
	var early := false # the helicopter shows before the letters are down
	while a.arrival.t < 0.0:
		if a.arrival.t < -0.7:
			p._unhandled_input(mouse)
		await physics_frame
		await process_frame
		moved = [maxf(moved[0], was.origin.distance_to(p.camera.global_position)), maxf(moved[1], was.basis.get_rotation_quaternion().angle_to(p.camera.global_basis.get_rotation_quaternion()))]
		early = early or a.arrival.t < 0 and a.arrival.look.visible
	check(moved[0] < 0.01 and moved[1] < 0.01 and is_equal_approx(p.camera.fov, wide) and p.fall.lids == 1, "the player clicks, and the view doesn't move while the letters fall (%.3f m, %.2f degrees)" % [moved[0], rad_to_deg(moved[1])])
	check(not early and grave.letters.all(func(l: Dictionary) -> bool: return l.get("lies", false)), "first the letters come down, all of the letters, and then the helicopter comes")
	await until(a, 2.0)
	check(a.arrival.look.visible and was.basis.get_rotation_quaternion().angle_to(p.camera.global_basis.get_rotation_quaternion()) < 0.01, "nothing but the mouse turns the view in the grave")
	var before: float = p.rotation.y
	p._unhandled_input(mouse)
	check(absf(angle_difference(before, p.rotation.y)) > 0.1, "and the mouse does, so the player can look for the helicopter")
	check(a.arrival != null and a.arrival.stage == "lies" and p.camera.current and a.hud.grave.staged and a.hud.grave.visible, "CLIMB OUT, and the helicopter is on the way")
	check(a.hud.grave.writing.all(func(n: Variant) -> bool: return not is_instance_valid(n) or not n.visible), "with nothing left to read on the walls")
	for when: float in [3.0, 11.5, 19.0]:
		await until(a, when)
		a.playing = false
		await frames(5)
		var at: float = a.arrival.t
		await frames(30)
		check(a.arrival.t == at and a.hud.grave.eye.current and a.hud.grave.how == "menu", "%.0f s: the scene waits while the player is in the menu" % when)
		# The user, 2026-12-31: Esc on the rope "just freezes my game", and the dead tree never came
		check(grave.eye.position.distance_to(grave.EYE) < 0.3 and grave.spots.any(func(s: Dictionary) -> bool: return s.name.text == "QUIT" and s.name.is_visible_in_tree()), "%.0f s: and the player sees the menu in the grave (%.2f m off)" % [when, grave.eye.position.distance_to(grave.EYE)])
		grave.pages.opens(grave.Yew.TAB)
		await frames(200)
		check(grave.yew.up == 1, "%.0f s: and can go to the dead tree (%.2f of the way)" % [when, grave.yew.up])
		grave.yew.closes()
		await frames(200)
		a.playing = true
		await frames(5)
		check(a.arrival.t > at and p.camera.current and a.hud.grave.visible == (when < 15), "%.0f s: and goes on where the scene was" % when)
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
	for when: float in [1.0, 10.0, 16.0, 30.0]:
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
	await until(a, 18.5)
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
	for when: float in [3.0, 14.0, 31.0]:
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

# Points on the outside of the helicopter: the cabin, the tail, the skids and the rotor.
func outside(s) -> PackedVector3Array:
	var all := PackedVector3Array()
	for x: float in [-1.35, 1.35]:
		all.append_array([Vector3(x, -2.1, -2.6), Vector3(x, -2.1, 2.0), Vector3(x, 1.9, -2.6), Vector3(x, 1.9, 2.4), Vector3(x * 0.3, -0.1, 8.9), Vector3(x * 0.3, 2.9, 8.9), Vector3(x * 0.6, -0.9, -3.8)])
	for i in 12:
		all.append(s.look.rotor.position + Vector3(cos(i * TAU / 12), 0, sin(i * TAU / 12)) * s.Copter.BLADE)
	return all

func scene_of(a, tower: int):
	a.tower_seed = tower
	a.Floors.made.clear()
	a.Floors.picked.clear()
	a.use_map(1)
	a.city.lay_out()
	var s = a.Arrival.new(a)
	s.middle = a.city.middle * Vector3(1, 0, 1) + Vector3.UP * a.City.STREET
	s.finds_spot()
	s.plans()
	return s

# The way is free, whatever the city looks like: no part of the helicopter is ever in the player's tower (the user: "this helicopter should never clip through the tower")
# or in a tower of the city, and the player on the rope neither.
func every_tower() -> void:
	var a: Node3D = await new_game()
	var bad := []
	for tower in [93745] + range(1, 60):
		var s = scene_of(a, tower)
		s.look = s.Copter.new()
		s.sorts_city()
		var all := outside(s)
		var where := {}
		var t := 0.0
		while t < s.GONE:
			var at: Transform3D = s.pilot.stands(t, t, 1.0)
			var points := Array(all).map(func(p: Vector3) -> Vector3: return at * p)
			if t > s.LIFTS + 1.5 and t < s.OFF:
				points.append(at.origin + Vector3.DOWN * (lerpf(s.ROPE, s.TAKEN_IN, smoothstep(s.ROOF - 5, s.ROOF - 2.2, t)) + 2.6)) # the player's boots
			for p: Vector3 in points:
				if p.y < a.floor_y(1) + a.PARAPET_H and [Vector3.ZERO, Vector3(0.6, 0, 0), Vector3(-0.6, 0, 0), Vector3(0, 0, 0.6), Vector3(0, 0, -0.6)].any(func(o: Vector3) -> bool: return a.map.get(a.cell_of(p + o), " ") != " ") and (p.y < a.floor_y(1) + 0.1 or t > s.OFF):
					where["tower"] = snappedf(t, 0.1)
				for b: Array in s.near.get(Vector2i(floori(p.x / s.CELL), floori(p.z / s.CELL)), []):
					var off: Vector3 = (p - b[1]).rotated(Vector3.UP, -b[2]).abs() - b[0] / 2
					if off.x < 0 and off.y < 0 and off.z < 0:
						where["city"] = snappedf(t, 0.1)
			t += 0.1
		if where or a.map.get(a.cell_of(s.spot), " ") != ".":
			bad.append([tower, where, s.spot])
		s.look.free()
		s.free()
	check(bad.is_empty(), "the helicopter flies through no wall, %d wrong %s" % [bad.size(), bad.slice(0, 6)])
	a.free()

# Friends hang and land beside each other, and nobody swings through a friend on the way: with two players the hands once came to 0.9 m (2026-12-29).
func apart() -> void:
	var a: Node3D = await new_game()
	for many in [2, 3, 4]:
		var nearest := [99.0, 0, 0.0]
		var lands := 99.0
		for tower in [93745] + range(1, 25):
			var s = scene_of(a, tower)
			s.order = range(many)
			s.takes_turns()
			var t: float = s.LIFTS + 1.0
			while t < s.OFF:
				s.t = t
				s.now = s.pilot.stands(t, t, 1.0)
				s.was = s.now
				for i in many:
					for j in i:
						var far: float = s.hold(i, 1.0).distance_to(s.hold(j, 1.0))
						if far < nearest[0]:
							nearest = [far, tower, t]
				t += 0.1
			for i in many:
				for j in i:
					lands = minf(lands, s.lands_at(i).distance_to(s.lands_at(j)))
			s.free()
		check(nearest[0] > 1.5 and lands > 1.6, "%d players never come near each other on the ropes (%.2f m in tower %d at %.1f s), and land %.2f m apart" % ([many] + nearest + [lands]))
	a.free()

# Like a real helicopter: no push harder than a pilot could take, no jerk, no spinning on the spot (the user: "very jerky, needs to move like a real chopper does").
func flies_well() -> void:
	var a: Node3D = await new_game()
	var worst := [0.0, 0.0, 0.0, 0.0]
	for tower: int in [93745, 1, 2, 3, 5, 8, 13, 21]:
		var s = scene_of(a, tower)
		var before := Vector3.ZERO
		var was: Transform3D = s.pilot.stands(0.5, 0.5, 1.0)
		var t := 0.5
		while t < s.GONE - 1:
			t += 1 / 60.0
			var push: Vector3 = s.pilot.push(t)
			var now: Transform3D = s.pilot.stands(t, t, 1.0)
			worst[0] = maxf(worst[0], push.length())
			worst[1] = maxf(worst[1], (push - before).length() * 60 if before else 0.0)
			worst[2] = maxf(worst[2], (now.basis * was.basis.inverse()).get_rotation_quaternion().get_angle() * 60)
			worst[3] = maxf(worst[3], now.basis.y.angle_to(Vector3.UP))
			before = push
			was = now
		s.free()
	check(worst[0] < 16, "no push over 16 m/s2 (%.1f)" % worst[0])
	check(worst[1] < 45, "and no jerk (%.0f m/s3)" % worst[1])
	check(worst[2] < 2.4, "the body turns slowly (%.1f radians a second)" % worst[2])
	check(worst[3] > 0.35 and worst[3] < 1.05, "and leans hard into the turns (%.0f degrees)" % rad_to_deg(worst[3]))
	a.free()

# --- The ropes of the title (gallows.gd) ---

const SHAPES: Array[Vector2i] = [Vector2i(3440, 1440), Vector2i(1728, 1080), Vector2i(1280, 800), Vector2i(1200, 1000), Vector2i(1000, 1400), Vector2i(600, 1300)] # of the window

func lies_in_menu() -> Node3D:
	var a: Node3D = await new_game()
	a.hud.movement.set_value_no_signal(1.0)
	a.hud.lie_down()
	a.need_mouse = true
	a.playing = false
	await frames(5)
	return a

# Whether that point is in the picture, and how high the picture and the point are, in degrees over the horizon behind the headstone. More than 90 is behind the player's head.
func in_picture(eye: Camera3D, at: Vector3) -> bool:
	var size := eye.get_viewport().get_visible_rect().size
	var seen := eye.transform.affine_inverse() * at
	var high := tan(deg_to_rad(eye.fov) / 2)
	return seen.z < 0 and absf(seen.y) < -seen.z * high and absf(seen.x) < -seen.z * high * size.x / size.y

func reaches_up_to(eye: Camera3D) -> float:
	var size := eye.get_viewport().get_visible_rect().size
	var high := tan(deg_to_rad(eye.fov) / 2)
	var most := 0.0
	for side: float in [-1.0, 0.0, 1.0]:
		var way := eye.basis * Vector3(side * high * size.x / size.y, high, -1)
		most = maxf(most, rad_to_deg(atan2(way.y, -way.z)))
	return most

# The user, 2026-12-31, for the second time: the player sees where the ropes end. Every place of the mouse, every shape of the window, the breath, and the shake after the hardest blow.
func highest() -> void:
	var a: Node3D = await lies_in_menu()
	var g = a.hud.grave
	var ropes: Array = g.gallows.lines
	var was: Vector2i = a.get_window().size
	check(ropes.size() == 20 and ropes.all(func(l) -> bool: return l.at.size() > 8 and l.at[0].distance_to(g.to_local(l.letter.to_global(l.hook))) < 0.03), "every letter hangs on one rope or two (%d)" % ropes.size())
	var most := 0.0
	var least := 999.0
	var ends := {}
	for shape in SHAPES:
		a.get_window().size = shape
		var here := 0.0
		for across in 5:
			for down in 5:
				for k in 24:
					g.pointer = a.get_window().get_visible_rect().size * Vector2(across, down) / 4
					g.clock = k * 0.41 + across * 0.013 + down * 0.017
					g.shock = [0.0, 0.7, 1.4][k % 3]
					g.face(1.0)
					here = maxf(here, reaches_up_to(g.eye))
					for l in ropes:
						var top: Vector3 = l.at[-1]
						least = minf(least, rad_to_deg(atan2(top.y - g.eye.position.y, g.eye.position.z - top.z)))
						if in_picture(g.eye, top):
							ends[shape] = ends.get(shape, 0) + 1
		print("     %s: the view reaches %.1f degrees up" % [shape, here])
		most = maxf(most, here)
	a.get_window().size = was
	check(ends.is_empty() and least > most, "no rope of the title ends in the picture: the menu's view reaches %.1f degrees up at most, and the lowest end is at %.1f %s" % [most, least, ends])
	check(is_equal_approx(g.gallows.strand.surface_get_material(0).get_shader_parameter("lost"), g.to_global(ropes[0].top).y), "and up there the rope gets as thin as nothing, for a player who stands and looks straight up")
	for how: String in ["pause", "death", "menu"]:
		g.open(how)
		check(g.gallows.is_visible_in_tree() == (how == "menu") and g.letters[0].node.is_visible_in_tree() == (how == "menu"), "%s: letters and ropes are there together or not at all" % how)
	a.free()

# A long rope sways in the wind like a rope and never like a stick.
func sways() -> void:
	var a: Node3D = await lies_in_menu()
	var g = a.hud.grave
	var bent := []
	var moved := 0.0
	var before: Vector3 = g.gallows.lines[6].at[5]
	for i in 600:
		await process_frame
		var at: PackedVector3Array = g.gallows.lines[6].at
		var most := 0.0
		for p in at:
			most = maxf(most, p.distance_to(Geometry3D.get_closest_point_to_segment_uncapped(p, at[0], at[-1])))
		bent.append(most)
		moved = maxf(moved, at[5].distance_to(before))
	bent.sort()
	check(bent[0] > 0.05 and bent[-1] < 0.5 and moved > 0.08, "the ropes sway and bend (%.2f to %.2f m out of the straight line, and %.2f m from side to side)" % [bent[0], bent[-1], moved])
	a.free()

# The player walks to the dead tree, and the title goes up into the dark.
func to_the_tree() -> void:
	var a: Node3D = await lies_in_menu()
	var g = a.hud.grave
	var was: Vector2i = a.get_window().size
	var bad := {}
	for shape in SHAPES:
		a.get_window().size = shape
		for wants: bool in [true, false]:
			g.yew.call("opens" if wants else "closes")
			for i in 400:
				await process_frame
				for l in g.gallows.lines:
					if in_picture(g.eye, l.at[-1]):
						bad[shape] = "%.2f of the way" % g.yew.up
				if g.yew.up == float(wants):
					break
		if g.lifted > 0 or g.letters[0].node.get_parent().position.distance_to(g.letters[0].home) > 0.01:
			bad[shape] = "the title stays up there"
	a.get_window().size = was
	check(bad.is_empty(), "and no rope ends in the picture on the way to the dead tree and back %s" % bad)
	a.free()

# From the click until the helicopter has pulled the player out of the grave.
func all_down() -> void:
	var a: Node3D = await lies_in_menu()
	var g = a.hud.grave
	a.Arrival.off = false
	a.loaded = true
	a.need_mouse = true
	a.playing = true
	await process_frame
	await process_frame
	var s = a.arrival
	check(s != null and s.t < -3 and g.title.visible, "the player clicks, and the title is still there")
	var ropes: Array = g.gallows.lines
	var were: Array = ropes.map(func(l) -> Vector3: return l.at[-1])
	var still := {} # rope: seconds that the upper end has hung in the picture and not moved
	var hung := 0.0
	var jumped := 0.0
	var last := -99.0 # when the last rope was down
	var fell_in := 0
	var looked_in := false
	while s.t < s.LIFTS + 1.0:
		await process_frame
		if s.t > 3 and not looked_in: # the player looks into the menu in the middle of the scene
			looked_in = true
			a.playing = false
			await frames(20)
			check(g.how == "menu" and g.letters.all(func(l: Dictionary) -> bool: return l.lies) and ropes.all(func(l) -> bool: return l.rests), "in the menu in the middle of the scene the title still lies behind the headstone")
			a.playing = true
			await frames(3)
		var view := Transform3D(g.global_transform.affine_inverse() * a.player.camera.global_transform)
		g.eye.transform = view
		g.eye.fov = a.player.camera.fov
		for i in ropes.size():
			var end: Vector3 = ropes[i].at[-1]
			var far: float = end.distance_to(were[i])
			jumped = maxf(jumped, far)
			still[i] = still.get(i, 0.0) + 1 / 60.0 if far < 0.015 and end.y > g.DEEP + 1 and in_picture(g.eye, end) else 0.0
			hung = maxf(hung, still[i])
			were[i] = end
			for p: Vector3 in ropes[i].at.slice(1): # the lowest point is tied to the letter, and goes where the letter goes
				if p.y > g.DEEP + 1:
					last = s.t
				elif p.z > -2.4 and p.y < g.DEEP + 1.5:
					fell_in += 1
	check(hung < 0.1, "no loose end of a rope hangs still in the picture (%.2f s at most)" % hung)
	check(jumped < 0.7, "and no end appears out of nowhere (%.2f m in one frame at most)" % jumped)
	check(last < -0.1, "all ropes lie on the grass before the player may look around (at %.2f s)" % last)
	check(fell_in == 0 and ropes.all(func(l) -> bool: return Array(l.at).slice(1).all(func(p: Vector3) -> bool: return p.z < -2.4 and p.y < g.DEEP + 0.6)), "behind the headstone, and not in the grave (%d)" % fell_in)
	a.free()
