extends "res://test/test_fps.gd"
# A dead gargoyle's wings on the player's back (wings.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_wings.gd -- glides    With the name of a function after `glides`, only that function.

const Wings := preload("res://game/wings.gd")

func _initialize() -> void:
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["falling", "donning", "gliding", "over_the_street", "out_of_a_fall", "rotting", "between", "wild"]:
		var a: Node3D = await new_game(part not in ["wild", "between"])
		a.timer = INF
		a.wave = 1
		clear(a)
		stand_at(a, a.player, Vector3(18, 0, 18))
		await frames(10)
		await call(part, a, a.player)
		release_all()
		a.free()
	await finish()

func release_all() -> void:
	for key: String in ["use", "jump", "dodge", "forward", "back", "left", "right"]:
		Input.action_release(key)

func lying() -> Array:
	return get_nodes_in_group("lost_wings").filter(func(b: Node) -> bool: return not b.is_queued_for_deletion())

func tap(key: String, n := 2) -> void:
	Input.action_press(key)
	await frames(n)
	Input.action_release(key)
	await frames(2)

func given(a, p, life := 1.0) -> void:
	p.wings.life = 0.0
	if is_instance_valid(p.wings.look):
		p.wings.look.free()
	for b in get_nodes_in_group("lost_wings"):
		b.free()
	p.god = true
	p.wings.takes(Wings.lies(a, Transform3D(p.basis, p.position - p.basis.z * 1.5 + Vector3.UP * 0.5), Vector3.ZERO, 0, life))
	await frames(int(Wings.DONS * 60) + 8)

func up_there(p) -> void:
	await tap("jump")
	await frames(12)
	await tap("jump")

func falling(a, _p) -> void:
	for stone: bool in [false, true]:
		for b in get_nodes_in_group("lost_wings"):
			b.free()
		var e = dummy(a, Vector3(18, 0, 10), "gargoyle")
		await frames(5)
		e.be("ground")
		if not stone:
			e.crust = 1
			e.hurt(5)
		await frames(3)
		e.crust = 0 if not stone else e.crust
		if stone:
			e.crust = 100000
			e.doomed = true
			e.die()
		else:
			e.hurt(10000000)
		await frames(8)
		check(lying().size() == int(not stone), "%s: a pair of wings falls (%d)" % ["stone" if stone else "flesh", lying().size()])

func donning(a, p) -> void:
	Wings.lies(a, Transform3D(p.basis, p.position - p.basis.z * 1.5 + Vector3.UP * 0.6), Vector3.ZERO)
	await frames(60)
	check(p.grabs.what == "wings" and "wings" in p.grabs.said()[0], "F would take the wings %s" % [p.grabs.said()])
	await tap("use")
	check(p.wings.donning >= 0 and p.holds.has("strap") and p.grabbing.size() == 2 and lying().is_empty(), "and does, with both hands")
	p.holds.drop("strap")
	await frames(5)
	check(not p.wings.worn() and lying().size() == 1 and p.grabbing.is_empty(), "torn out of the hands the wings lie there again")
	await given(a, p)
	check(p.wings.worn() and p.wings.donning < 0 and not p.holds.has("strap") and p.gun.visible, "then the wings are on the back, and both hands are free")
	check(p.wings.look.global_position.distance_to(p.position + Vector3.UP * 1.3) < 0.5, "right behind the shoulders")

func gliding(a, p) -> void:
	await given(a, p)
	await tap("jump")
	await frames(12)
	check(not p.wings.open, "one jump is only a jump")
	await tap("jump")
	check(p.wings.open and p.flight.how == "leaps" and p.holds.can_you(p.Holds.SHOOT), "SPACE in the air opens the wings, and the player can shoot")
	var most := 0.0
	for i in 40:
		most = maxf(most, p.position.y)
		await physics_frame
	check(most > 2.0, "the first beat lifts the player (%.1f m)" % most)
	await frames(50)
	check(p.velocity.y < -1.4 and p.velocity.y > -3.0 or p.is_on_floor(), "then the player glides down slowly (%.1f m/s)" % p.velocity.y)
	var i := 0
	while p.wings.open and i < 600:
		i += 1
		await physics_frame
	check(i < 600 and p.is_on_floor() and p.flight.how == "" and p.collision_mask == p.MEETS, "and stands on the floor again (%.1f s)" % (i / 60.0))
	await up_there(p)
	for k in 14:
		p.wings.beat = 9.0
		await tap("jump", 3)
		await frames(26)
	check(p.position.y < Wings.HIGH + 3.5, "nobody beats up into the clouds (%.1f m)" % p.position.y)
	await tap("dodge")
	check(not p.wings.open, "C folds the wings")
	await frames(240)
	check(p.is_on_floor() and p.position.y < 0.3, "and the player comes down")

func over_the_street(a, p) -> void:
	await given(a, p)
	var rim := an_edge(a)
	p.position = rim[0] - rim[1] * 3
	look_along(p, rim[1])
	await frames(10)
	await up_there(p)
	Input.action_press("forward")
	var far := 0.0
	for i in 150:
		if i % 40 == 20:
			p.wings.beat = 9.0
			p.wings.beats()
		await physics_frame
		far = maxf(far, (p.position - rim[0]).dot(rim[1]))
	check(p.wings.open and far > 6, "the player glides out over the street (%.1f m)" % far)
	look_along(p, -rim[1])
	for i in 400:
		if i % 40 == 20 and p.position.y < 2.5 and p.wings.open:
			p.wings.beat = 9.0
			p.wings.beats()
		await physics_frame
		if (p.position - rim[0]).dot(rim[1]) < -3 and p.wings.open: # over the roof again
			await tap("dodge")
			break
	Input.action_release("forward")
	await frames(90)
	check(p.edge.how == "" and a.is_roof(p.position) and absf(p.position.y) < 0.5, "and comes back to the roof (%s %s)" % [p.edge.how, p.position])
	# Folded out there the player falls as ever
	p.position = rim[0] - rim[1] * 3
	look_along(p, rim[1])
	await frames(10)
	await up_there(p)
	Input.action_press("forward")
	for i in 110:
		if i % 40 == 20:
			p.wings.beat = 9.0
			p.wings.beats()
		await physics_frame
	Input.action_release("forward")
	p.god = false
	await tap("dodge")
	var i := 0
	while p.edge.how != "falls" and i < 300:
		i += 1
		await physics_frame
	check(p.edge.how == "falls", "folded out there, the player falls past the tower (%s)" % p.edge.how)

func out_of_a_fall(a, p) -> void:
	await given(a, p)
	var rim := an_edge(a)
	p.position = rim[0]
	look_along(p, rim[1])
	await frames(5)
	check(p.edge.goes(p.edge.find(p.position, rim[1]), "thrown"), "over the edge")
	await frames(60)
	p.edge.lets_go()
	await frames(45)
	check(p.edge.how == "falls" and p.wings.can_open(), "a fall with wings on the back (%s)" % p.edge.how)
	p.last.doomed = true
	check(not p.wings.can_open(), "but not when enemies threw the player off")
	p.last.doomed = false
	var deep: float = p.last.fell() if p.last.how == "falls" else 0.0
	await tap("jump")
	check(p.wings.open and p.edge.how == "" and p.last.how == "", "SPACE opens the wings in the fall (%.1f m down)" % deep)
	look_along(p, -rim[1])
	var i := 0
	while i < 1500 and (p.wings.open or p.edge.how):
		i += 1
		if p.wings.open and p.position.y < 2.0 and p.wings.beat > 0.55:
			p.wings.life = 1.0
			p.wings.beats()
		if p.position.y > 1.3 and p.wings.open:
			Input.action_press("forward")
		if p.wings.open and (p.position - rim[0]).dot(rim[1]) < -2:
			await tap("dodge")
		if p.edge.how == "hangs":
			Input.action_press("jump")
		await physics_frame
	release_all()
	await frames(150)
	check(i < 1500 and absf(p.position.y) < 0.6 and p.edge.how == "", "and the wings bring the player back up (%.1f s, %s)" % [i / 60.0, p.position])

func rotting(a, p) -> void:
	await given(a, p)
	var life: float = p.wings.life
	p.god = false
	p.safe = 0
	p.hurt(5, p.position + Vector3.FORWARD)
	check(p.wings.life < life - 0.05, "a blow tears the skin")
	p.god = true
	p.wings.life = 0.4
	await frames(2)
	check(p.wings.look.torn == 2, "and the player sees how much is gone (%d)" % p.wings.look.torn)
	await up_there(p)
	await frames(15)
	p.wings.life = 0.01
	await frames(90)
	check(not p.wings.worn() and not p.wings.open and not is_instance_valid(p.wings.look), "rotten through, the wings tear off in the air")
	await frames(120)
	check(p.is_on_floor() and p.flight.how == "" and lying().is_empty(), "and the player comes down")

# What comes in between, on a real floor.
func between(a, p) -> void:
	for what: String in ["another floor", "player down", "parasite", "coffin"]:
		stand_at(a, p, Vector3(p.position.x, a.floor_y(a.wave), p.position.z))
		p.position = a.by_stairs(0, 4) + Vector3.UP * a.floor_y(a.wave)
		await given(a, p)
		await up_there(p)
		match what:
			"another floor":
				a.go_to_floor(3)
				a.timer = INF
				a.alive = 1
			"player down": p.fall.knocked(Vector3.RIGHT)
			"parasite": p.holds.drop("lifted")
			"coffin": p.wings.drops()
		await frames(300)
		check(not p.wings.open and p.collision_mask == p.MEETS and p.is_on_floor(), "%s: the player is on the floor, and the wings are folded" % what)
		p.fall.how = ""

# A bot with wings, from everywhere on real floors, with any key.
func wild(a, p) -> void:
	seed(5)
	for n: int in [1, 2, 4, 6, 12]:
		a.go_to_floor(n)
		a.timer = INF
		a.alive = 1
		await frames(20)
		await given(a, p)
		for k in 3:
			release_all()
			p.wings.life = 1.0
			p.position = a.flight_start() if a.has_method("flight_start") else a.by_stairs(randf_range(-3, 3), randf_range(2, 9)) + Vector3.UP * (a.floor_y(n) + 0.1)
			p.velocity = Vector3.ZERO
			p.rotation.y = randf() * TAU
			await frames(20)
			await up_there(p)
			for i in 30:
				if randf() < 0.5:
					p.wings.beats() if p.wings.open else null
				release_all()
				Input.action_press(["forward", "forward", "left", "right", "back"].pick_random())
				p.rotation.y += randf_range(-0.6, 0.6)
				p.camera.rotation.x = randf_range(-0.8, 0.4)
				await frames(12)
			release_all()
			p.wings.folds()
			var i := 0
			while i < 60 * 14 and (p.flight.how or p.edge.how in ["over", "up"]):
				i += 1
				await physics_frame
			var low: float = p.position.y - a.floor_y(a.wave)
			check(i < 60 * 14, "floor %d, flight %d: the flight ends (%s %s %s, %.1f m)" % [n, k, p.flight.how, p.edge.how, p.last.how, low])
			p.last.stops()
			if p.edge.how:
				p.edge.ends()
			if a.wave != n:
				a.go_to_floor(n)
				a.timer = INF
				a.alive = 1
				await frames(10)
