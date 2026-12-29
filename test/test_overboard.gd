extends "res://test/test_edge.gd"
# The iron coffin goes over the edge of the tower (overboard.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_overboard.gd -- overboard    With the name of a function after the suite, only that function.

const ALL := ["parapet_holds", "teeters_back", "walks_off", "jumps_over", "dashes_out", "pushed_off", "hook_saves", "hook_moments", "ends_the_run", "god_wakes", "empty_one", "down_the_shaft", "into_the_rig", "off_the_crane", "next_floor_comes"]

func _initialize() -> void:
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ALL:
		var a: Node3D = await new_game(true)
		a.go_to_floor(7 if part == "off_the_crane" else 4)
		a.timer = INF
		a.to_spawn = 0
		clear(a)
		a.alive = 50
		await frames(5)
		await call(part, a, a.player)
		print("PART ", part)
		a.free()
	await finish()

# The player sits in the coffin, right inside the nearest edge, and looks out over the edge.
func in_coffin(a, p, far := 0.4, torn := false) -> Dictionary:
	p.health = 100
	p.god = false
	p.hook.has = false
	p.fall.how = ""
	var there: Array = p.edge.nearest()
	var e: Dictionary = there[1]
	if torn:
		check(Wreck.gap(a, e.foot + e.off * 0.3, 4.6, false), "a piece of the parapet is gone")
	var m = p.Kit.Mech.new()
	m.arena = a
	a.game.add_child(m)
	m.comes_down(e.foot - e.off * 3)
	p.kit.flying.append(m)
	while m.mood != "open":
		await physics_frame
	m.board()
	while not m.worn():
		await physics_frame
	clear(a)
	a.alive = 50
	put_at(p, m, e, far)
	await frames(8)
	return e

func put_at(p, m, e: Dictionary, far: float, looks := 1.0) -> void:
	p.position = e.foot - e.off * (0.85 + far) + Vector3.UP * 0.03
	p.velocity = Vector3.ZERO
	p.rotation.y = atan2(-e.off.x * looks, -e.off.z * looks)
	p.camera.rotation.x = 0.0
	m.left = m.LASTS

func holds(key: String, on: bool) -> void:
	if on:
		Input.action_press(key)
	else:
		Input.action_release(key)

# Steps until the coffin does that. The seconds that took, or -1.
func until_how(m, what: String, secs := 3.0) -> float:
	for k in int(secs * 60):
		if not is_instance_valid(m) or m.over.how == what:
			return k / 60.0
		await physics_frame
	return -1.0

func whole_again(a, p, what: String) -> void:
	check(p.suit == null and p.edge.how == "" and p.last.how == "" and p.collision_mask == p.MEETS and p.collision_layer == a.PLAYER and p.fall.lids >= 1 and p.gun.visible, "%s: the player is out of the coffin and whole again (%s, %s, %s)" % [what, p.edge.how, p.last.how, p.holds.now()])
	check(p.holds.can_you(p.Holds.MOVE) and p.holds.can_you(p.Holds.SHOOT) and not p.last.cast_off and p.girth == 0, "%s: and can walk and shoot" % what)

func parapet_holds(a, p) -> void:
	var e := await in_coffin(a, p)
	var m = p.suit
	holds("forward", true)
	await frames(120)
	holds("forward", false)
	check(p.suit == m and m.over.how == "" and (e.foot - p.position).dot(e.off) > 0.7, "the coffin walks against the parapet, and the parapet holds (%.2f m)" % (e.foot - p.position).dot(e.off))

func teeters_back(a, p) -> void:
	var e := await in_coffin(a, p, 0.4, true)
	var m = p.suit
	holds("forward", true)
	var secs := await until_how(m, "teeters")
	await frames(20)
	holds("forward", false)
	check(secs >= 0 and m.over.tips > 0.2 and "[S]" in a.hud.signs.tag_coffin()[0], "where the parapet is gone the coffin teeters, and the tag says the way back (after %.1f s, %.2f, %s)" % [secs, m.over.tips, a.hud.signs.tag_coffin()])
	check(p.head.rotation.x < -0.05, "the view tips over the edge (%.2f)" % p.head.rotation.x)
	holds("back", true)
	secs = await until_how(m, "")
	await frames(30)
	holds("back", false)
	check(secs >= 0 and p.suit == m and m.worn() and p.collision_mask == p.MEETS and (e.foot - p.position).dot(e.off) > 0.8 and p.is_on_floor(), "S saves the player (%.1f s, %.1f m from the edge)" % [secs, (e.foot - p.position).dot(e.off)])

func walks_off(a, p) -> void:
	await in_coffin(a, p, 0.4, true)
	var m = p.suit
	holds("forward", true)
	await until_how(m, "teeters")
	var secs := await until_how(m, "falls")
	holds("forward", false)
	check(secs > 0.4 and secs < 1.1 and p.suit == m and m.mood == "falls", "on the coffin goes, and off the tower (%.1f s)" % secs)
	await frames(90)
	check(a.is_roof(p.position) and p.camera.global_position.y < a.floor_y(4) - 5, "the player's eyes fall with the coffin (%.0f m), and the player's place waits at the edge" % (p.camera.global_position.y - a.floor_y(4)))
	check(m.look.hull.global_position.distance_to(p.camera.global_position) < 2.5, "and the coffin is around the player (%.1f m)" % m.look.hull.global_position.distance_to(p.camera.global_position))

func jumps_over(a, p) -> void:
	var e := await in_coffin(a, p, 1.6)
	var m = p.suit
	holds("forward", true)
	await frames(6)
	holds("jump", true)
	var secs := await until_how(m, "falls", 1.6)
	holds("jump", false)
	holds("forward", false)
	check(secs > 0 and m.over.start.y > a.floor_y(4) + 1.1, "on the jets the coffin goes over the parapet (%.1f s, %.1f m up)" % [secs, m.over.start.y - a.floor_y(4)])
	check(e.high > 1 and m.over.flung, "the parapet is still there, and the coffin flies clear of the wall")

func dashes_out(a, p) -> void:
	var e := await in_coffin(a, p, 2.0)
	var m = p.suit
	m.ram(Vector2(0, -1))
	var secs := await until_how(m, "falls", 1.0)
	check(secs >= 0 and a.level.get_meta("wrecks").size() == 1, "a dash breaks the parapet and carries the coffin out (%.2f s, %s)" % [secs, a.level.get_meta("wrecks")])
	m.over.stops()
	await frames(5)
	whole_again(a, p, "after a stop")
	# Sideways: the parapet breaks, and the coffin stops with one foot over the edge
	e = await in_coffin(a, p, 2.0)
	m = p.suit
	p.position += e.off.cross(Vector3.UP) * 5
	p.rotation.y += PI / 2
	await frames(5)
	m.ram(Vector2((p.basis.inverse() * e.off).x, (p.basis.inverse() * e.off).z))
	secs = await until_how(m, "teeters", 1.0)
	check(secs >= 0 and p.suit == m, "a dash to the side stops with one foot over the edge (%.2f s, %s)" % [secs, m.over.how])

func pushed_off(a, p) -> void:
	var e := await in_coffin(a, p, 0.3, true)
	var m = p.suit
	p.rotation.y += PI
	await frames(3)
	m.last_hit = 9.0
	m.hit(12, p.position - e.off)
	await frames(20)
	check(m.over.how == "", "a walker's blow doesn't push the coffin")
	m.last_hit = 9.0
	m.hit(45, p.position - e.off * 1.5)
	var secs := await until_how(m, "teeters", 1.0)
	check(secs >= 0 and m.over.tips > 0.2, "a brute's blow does (%.1f s)" % secs)
	holds("forward", true)
	secs = await until_how(m, "", 1.5)
	holds("forward", false)
	check(secs > 0 and p.suit == m, "and the player walks back in")
	# A KABOOM, with the parapet in the way
	e = p.edge.nearest(0, a.cell_center(9, 9) + Vector3.UP * a.level.position.y)[1] if p.edge.nearest()[1].high < 1 else p.edge.nearest()[1]
	put_at(p, m, e, 0.4, -1.0)
	await frames(8)
	m.hull = m.whole
	p.fall.struck(-e.off)
	check(m.over.falls(), "a KABOOM throws the coffin through the parapet (%s)" % m.over.how)
	# And a crowd at an open edge
	m.over.stops()
	await frames(5)
	e = await in_coffin(a, p, 0.7)
	m = p.suit
	check(m.over.is_open(e), "the KABOOM has left a gap")
	p.rotation.y += PI
	var crowd := []
	for k in 6:
		crowd.append(dummy(a, p.position - e.off * 1.3 + e.off.cross(Vector3.UP) * (k - 2.5) * 0.35))
		crowd[-1].health = 100000
	secs = -1.0
	for i in 60 * 5:
		if m.over.how == "teeters":
			secs = i / 60.0
			break
		for k in 6: # the enemies keep after the coffin
			crowd[k].position = p.position - e.off * 1.3 + e.off.cross(Vector3.UP) * (k - 2.5) * 0.35
		await physics_frame
	check(secs >= 0, "a crowd leans on the coffin until the coffin teeters (%.1f s, %.1f m from the edge)" % [secs, (e.foot - p.position).dot(e.off)])

# With the hook: F for the door, and F when the claw glints.
func hook_saves(a, p) -> void:
	var e := await in_coffin(a, p, 0.4, true)
	var m = p.suit
	p.hook.has = true
	m.over.goes(e.merged({high = 0.0, deep = 0.0}, true), e.off * 2.4)
	await frames(40)
	check("[F]" in m.over.says(), "in the cabin the tag says F (%s)" % m.over.says())
	await tap("use")
	check(m.over.how == "kicks", "F kicks at the door")
	var secs := await until_how(m, "empty", 1.0)
	check(p.suit == null and p.edge.how == "falls" and p.last.how == "falls" and p.last.no_window() and p.camera.global_position.distance_to(m.position) < 4, "and the player is out in the air beside the coffin (%.1f s, %.1f m)" % [secs, p.camera.global_position.distance_to(m.position)])
	for k in 240:
		if p.hook.mood == "opens":
			break
		await physics_frame
	check(p.hook.mood == "opens", "the hook's moment comes (%.1f s)" % p.edge.t)
	await frames(10)
	await tap("use")
	for k in 60 * 6:
		await physics_frame
		if k > 40 and p.edge.how == "" and p.flight.how == "" and p.is_on_floor() and p.fall.how == "":
			break
	check(a.wave == 4 and a.is_roof(p.position) and absf(p.position.y - a.floor_y(4)) < 0.3 and p.health == 100 and not p.hook.has, "the player stands on the same floor again (%.1f m high, %d health)" % [p.position.y - a.floor_y(4), p.health])
	whole_again(a, p, "after the hook")
	for k in 60 * 5:
		if not is_instance_valid(m):
			break
		await physics_frame
	await frames(3)
	check(not is_instance_valid(m) and not is_instance_valid(p.last.wall) and p.kit.flying.filter(func(d: Variant) -> bool: return is_instance_valid(d)).is_empty(), "and the coffin is gone")

# However late the player kicks, there are two chances, and without F the fall ends the run.
func hook_moments(a, p) -> void:
	for late: float in [0.6, 1.6, 2.4]:
		var e := await in_coffin(a, p, 0.4)
		var m = p.suit
		p.hook.has = true
		p.god = true # or the last fall ends the test
		m.over.goes(e, e.off * 2.4)
		while m.over.t < late:
			await physics_frame
		check(m.over.can_kick(), "the player can still kick after %.1f s" % late)
		await tap("use")
		await until_how(m, "empty", 1.0)
		var many := 0
		var was := ""
		while p.hook.helped and p.edge.how == "falls":
			await physics_frame
			many += int(p.hook.mood == "opens" and was != "opens")
			was = p.hook.mood
		check(many >= 2, "and then there are %d moments" % many)
		p.last.stops()
		if is_instance_valid(m):
			m.queue_free()
		await frames(5)

func ends_the_run(a, p) -> void:
	var e := await in_coffin(a, p, 0.4)
	var m = p.suit
	m.over.goes(e, e.off * 2.4)
	await frames(50)
	check(m.over.says() == "", "without a hook there's nothing to press")
	await tap("use")
	check(m.over.how == "falls", "and F does nothing")
	var secs := 0.8 + await until_how(m, "lies", 6.0)
	check(secs > 3 and secs < 5.2 and absf(p.camera.global_position.y - a.City.STREET) < 3, "the coffin hits the street (%.1f s, %.1f m over the street)" % [secs, p.camera.global_position.y - a.City.STREET])
	for k in 60 * 5:
		if a.over:
			break
		await physics_frame
	check(a.over and p.last.buried and p.health == 0, "and the run is over (%.1f s after that)" % m.over.t)
	for k in 60:
		await process_frame
	check(a.hud.grave == null or a.hud.grave.landed, "the player's eyes open in the grave")

func god_wakes(a, p) -> void:
	for hook: bool in [false, true]:
		var e := await in_coffin(a, p, 0.4)
		var m = p.suit
		p.god = true
		p.hook.has = hook
		m.over.goes(e, e.off * 2.4)
		if hook:
			await frames(40)
			await tap("use")
		for k in 60 * 20:
			await physics_frame
			if k > 60 and p.suit == null and p.edge.how == "" and p.fall.how == "" and p.holds.now().is_empty() and p.is_on_floor():
				break
		check(not a.over and a.is_roof(p.position) and p.health == 100, "with god mode the player wakes by the stairs%s" % (" after missing the hook" if hook else ""))
		whole_again(a, p, "with god mode")
		await frames(200)
		check(not is_instance_valid(m), "and the coffin is gone")
	p.god = false

func empty_one(a, p) -> void:
	var e := await in_coffin(a, p, 0.4)
	var m = p.suit
	p.rotation.y += PI
	m.leave()
	while p.suit:
		await physics_frame
	p.position = m.position - e.off * 6
	await frames(5)
	m.swept(e.off)
	check(m.mood == "fall" and m.over.how == "empty", "a KABOOM throws the parked coffin off the tower (%s)" % m.over.how)
	await frames(60)
	check(m.position.y < a.floor_y(4) - 2 and p.suit == null and p.edge.how == "", "and the player stays")
	for k in 60 * 6:
		if not is_instance_valid(m):
			break
		await physics_frame
	await frames(2)
	check(not is_instance_valid(m), "until the coffin hits the street")

# A hole in the floor: the coffin comes down on the floor below with the player inside.
func down_the_shaft(a, p) -> void:
	await in_coffin(a, p, 3.0)
	var m = p.suit
	var holes: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return Wreck.can_tear(a, c) and a.cell_center(c.x, c.y).distance_to(p.position * Vector3(1, 0, 1)) > 5)
	check(not holes.is_empty(), "there's room for a hole")
	var c: Vector2i = holes[holes.size() / 2]
	var lump = Wreck.hole(a, a.cell_center(c.x, c.y) + a.level.position)
	if lump:
		lump.queue_free()
	await frames(3)
	var middle: Vector3 = a.cell_center(c.x, c.y) + Vector3.UP * a.level.position.y
	put_at(p, m, {foot = middle + Vector3(0, 0, 1), off = Vector3(0, 0, -1)}, 0.6)
	await frames(5)
	holds("forward", true)
	var secs := await until_how(m, "shaft", 3.0)
	check(secs >= 0, "the coffin walks into the hole (%.1f s, %s)" % [secs, m.over.how])
	for k in 60 * 12:
		await physics_frame
		if a.wave == 3 and p.is_on_floor():
			break
	holds("forward", false)
	await frames(30)
	check(a.wave == 3 and p.suit == m and m.worn() and a.is_roof(p.position) and p.collision_mask == p.MEETS and p.fall.lids >= 1 and not a.over, "and stands on the floor below with the player inside (floor %d, %s, %.1f m)" % [a.wave, m.mood, p.position.y - a.floor_y(3)])
	m.leave()
	for k in 90:
		await physics_frame
	whole_again(a, p, "down there")

# The shafts of a rig have a railing: the coffin has to jump, and lands on a walkway or on the floor below.
func into_the_rig(a, p) -> void:
	for n in range(2, 12):
		a.go_to_floor(n)
		await frames(3)
		if a.rig and a.rig.rig.holes.any(func(h: Rect2i) -> bool: return not a.rig.is_well(h.position)):
			break
	a.timer = INF
	a.to_spawn = 0
	var number: int = a.wave
	await in_coffin(a, p, 2.0)
	var m = p.suit
	var found := {}
	for c: Vector2i in a.map:
		for way: Vector2i in a.Floors.WAYS:
			if not found and a.map[c] == "." and a.map.get(c + way, " ") == " " and p.edge.in_shaft(c + way) and a.map.get(c - way) == "." and a.map.get(c - way * 2) == ".":
				found = p.edge.find(a.cell_center(c.x, c.y) + Vector3(way.x, 0, way.y) * 0.6 + Vector3.UP * a.level.position.y, Vector3(way.x, 0, way.y))
	check(a.rig != null and not found.is_empty(), "floor %d is a rig with a shaft" % number)
	if not found:
		return
	put_at(p, m, found, 0.1)
	await frames(5)
	holds("forward", true)
	await frames(60)
	check(m.over.how == "" and absf(p.position.y - a.floor_y(number)) < 0.2, "the railing holds the coffin")
	put_at(p, m, found, 1.6)
	await frames(5)
	var under: bool = p.test_move(p.global_transform, Vector3.UP * 1.4) # with a walkway overhead there's no room to jump
	if under:
		m.ram(Vector2(0, -1))
	else:
		holds("jump", true)
	var secs := await until_how(m, "shaft", 2.0)
	holds("jump", false)
	check(secs > 0, "%s the coffin goes over the railing (%.1f s)" % ["in a dash" if under else "on the jets", secs])
	for k in 60 * 6:
		await physics_frame
		if p.is_on_floor() and m.over.how == "":
			break
	holds("forward", false)
	check(p.suit == m and m.worn() and m.over.how == "" and p.is_on_floor() and p.position.y < a.floor_y(number) - 1 and p.collision_mask == p.MEETS and not a.over, "and stands further down with the player inside (floor %d, %.1f m under floor %d)" % [a.wave, a.floor_y(number) - p.position.y, number])

func off_the_crane(a, p) -> void:
	check(a.crane != null, "floor 7 hangs from a crane")
	a.crane.mood = "goes"
	a.crane.t = 9.6
	await frames(60)
	var e := await in_coffin(a, p, 0.4)
	var m = p.suit
	check(p.last.adrift(), "the floor hangs beside the tower (%s)" % a.crane.mood)
	var there: Array = p.edge.nearest()
	put_at(p, m, there[1], 0.2)
	await frames(5)
	holds("forward", true)
	await frames(90)
	check(m.over.how == "", "the railing holds the coffin")
	holds("forward", false)
	for r: Dictionary in a.crane.rails:
		if (r.at + a.level.position).distance_to(there[1].foot) < 5:
			a.crane.burst(a.crane.rails.find(r))
	await frames(5)
	p.hook.has = true
	holds("forward", true)
	var secs := await until_how(m, "falls", 3.0)
	holds("forward", false)
	check(secs > 0 and m.over.wall == null, "where the railing is gone the coffin goes, and no wall flies past (%.1f s)" % secs)
	await frames(45)
	await tap("use")
	await until_how(m, "empty", 1.0)
	for k in 240:
		if p.hook.mood == "opens":
			break
		await physics_frame
	await frames(6)
	await tap("use")
	for k in 60 * 6:
		await physics_frame
		if k > 40 and p.edge.how == "" and p.flight.how == "" and p.is_on_floor() and p.fall.how == "":
			break
	check(a.wave == 7 and absf(p.position.y - a.floor_y(7)) < 0.4 and p.health > 0 and a.crane != null, "the hook brings the player back onto the crane's floor (%.1f m, %d health)" % [p.position.y - a.floor_y(7), p.health])
	whole_again(a, p, "on the crane's floor")

# The way down, or another floor, in the middle of the fall.
func next_floor_comes(a, p) -> void:
	var e := await in_coffin(a, p, 0.4)
	var m = p.suit
	m.over.goes(e, e.off * 2.4)
	await frames(60)
	a.alive = 0
	a.to_spawn = 0
	await frames(30)
	check(m.over.falls(), "a floor that is over doesn't stop the fall")
	a.go_to_floor(5)
	await frames(30)
	whole_again(a, p, "on another floor")
	check(a.wave == 5 and p.position.y > a.floor_y(5) - 1 and not a.over, "and the run goes on")
	await frames(5)
	check(not is_instance_valid(m), "without the coffin")
