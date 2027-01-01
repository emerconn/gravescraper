extends "res://test/test_fps.gd"
# The summoner's doll (doll.gd): what the player does to the doll happens to the enemy whose face the doll wears.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_doll.gd -- doll    With the name of a function after `doll`, only that function.

const Doll := preload("res://game/doll.gd")

func _initialize() -> void:
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["falling", "carrying", "faces", "one_shot", "tearing", "shaking", "crowd", "letting", "bosses", "others"]:
		var a: Node3D = await new_game(true)
		a.timer = INF
		a.wave = 1
		clear(a)
		stand_at(a, a.player, Vector3(18, 0, 18))
		await call(part, a, a.player)
		Input.action_release("melee")
		a.free()
	await finish()

func lying() -> Array:
	return get_nodes_in_group("dolls").filter(func(b: Node) -> bool: return not b.is_queued_for_deletion())

func tap(key: String, n := 2) -> void:
	Input.action_press(key)
	await frames(n)
	Input.action_release(key)
	await frames(2)

func given(a, p, faces := 3) -> RefCounted:
	p.holds.drop("doll")
	for b in get_nodes_in_group("dolls"):
		b.free()
	p.god = true
	Doll.takes(p, Doll.lies(a, faces, p.position - p.basis.z * 1.2 + Vector3.UP * 0.6, Vector3.ZERO))
	await frames(25)
	return p.holds.on.doll

func walker(a, at: Vector3, kind := "walker") -> Node3D:
	var e = dummy(a, at, kind)
	e.max_health = 100
	e.health = 100
	return e

func falling(a, p) -> void:
	for how: String in ["shot", "without that arm", "without a doll"]:
		for b in get_nodes_in_group("dolls"):
			b.free()
		var e = a.make_enemy("summoner")
		e.tag = 1 if how != "without a doll" else 3
		e.position = Vector3(18, 0, 12)
		a.game.add_child(e)
		a.alive += 1
		e.rising = 0
		e.position = Vector3(18, 0, 12)
		await frames(4)
		check(is_instance_valid(e.doll) == (how != "without a doll") and lying().is_empty(), "%s: two summoners in three have a doll in the hand" % how)
		if how == "without that arm":
			e.sever(5, Vector3.UP * 2)
		else:
			e.hurt(1000000)
		await frames(8)
		check(lying().size() == int(how != "without a doll"), "%s: the doll falls, once (%d)" % [how, lying().size()])
		if is_instance_valid(e) and e.health > 0:
			e.hurt(1000000)
			await frames(5)
			check(lying().size() == 1, "and there's no second doll when the summoner dies")
	var b := Doll.lies(a, 3, p.position + Vector3(1, 0.8, 0), Vector3.ZERO)
	await frames(120)
	check(absf(b.position.y) < 0.4 and b.look.body.global_position.distance_to(b.position) < 0.3, "the doll lies on the floor (%.2f)" % b.position.y)
	b.t = Doll.LASTS
	await frames(3)
	check(not is_instance_valid(b), "and is gone after a minute")

func carrying(a, p) -> void:
	Doll.lies(a, 3, p.position - p.basis.z * 1.3 + Vector3.UP * 0.4, Vector3.ZERO)
	await frames(50)
	check(p.grabs.what == "doll" and "Take the doll" in p.grabs.said()[0], "F would take the doll %s" % [p.grabs.said()])
	await tap("use")
	check(p.holds.has("doll") and lying().is_empty(), "and does")
	await frames(30)
	var doll = p.holds.on.doll
	check(p.holds.can_you(p.Holds.SHOOT) and p.holds.one_hand(), "the gun is in the other hand")
	var body: Vector3 = p.camera.global_transform.affine_inverse() * doll.look.body.global_position
	check(body.x < -0.15 and body.z < -0.4 and absf(body.y) < 0.4, "the doll hangs on the left of the view %s" % body)
	check(doll.look.body.global_basis.y.y > 0.9, "and hangs straight down (%.2f)" % doll.look.body.global_basis.y.y)
	await tap("melee")
	check(p.holds.has("doll") and doll.refused > 0 and "Shoot" in doll.says(), "V without a face: the tag says what the doll wants (%s)" % doll.says())
	await tap("melee", 30)
	check(not p.holds.has("doll") and lying().size() == 1, "V kept down puts a doll without a face down")
	await given(a, p)
	p.one.fumbles()
	check(not p.holds.has("doll") and lying().size() == 1, "and so does R")

func faces(a, p) -> void:
	var doll = await given(a, p)
	var one = walker(a, Vector3(18, 0, 12))
	var two = walker(a, Vector3(15, 0, 12), "runner")
	one.max_health = 1000
	one.health = 1000
	p.shots.deal({collider = one, head = false, piece = 0, on_piece = Vector3(0, 0, -0.15), position = one.middle()}, p.weapon().stats, Vector3.FORWARD, 10)
	await frames(3)
	check(doll.alive() and doll.victim == one and doll.look.face == Doll.Look.face_of(one), "a shot gives the doll the enemy's face")
	doll.meets(two)
	check(doll.victim == two, "another shot gives the doll another face")
	two.sever(3, Vector3.UP)
	await frames(3)
	check(doll.look.has_lost(0) and not doll.look.limbs[0].visible, "the doll loses what the enemy loses")
	two.hurt(40)
	await frames(3)
	check(doll.look.code >> 6 > 0, "and bleeds when the enemy bleeds")
	two.hurt(100000)
	await frames(5)
	check(p.holds.has("doll") and doll.victim == one and doll.left == 3, "an enemy that dies of shots costs no straw, and the doll takes the next face")
	for k in 3:
		var e = walker(a, Vector3(18, 0, 10))
		doll.meets(e)
		doll.hit()
		await frames(50)
		check(doll.done and e.pieces[3].has("gone"), "%d: V tears an arm off" % k)
		doll.meets(one)
		check(doll.victim == e, "and now the doll stays with that enemy")
		e.hurt(100000)
		await frames(5)
	check(not p.holds.has("doll") and lying().is_empty(), "after three faces the straw is worn out")

# A gun that kills with one shot (the user): the face of the nearest living enemy, and of the next when that enemy dies as well.
func one_shot(a, p) -> void:
	var doll = await given(a, p)
	var row := range(4).map(func(k: int) -> Node3D: return walker(a, Vector3(18, 0, 14 - 2 * k), "runner" if k % 2 else "walker"))
	await frames(3)
	row[0].crawling = true # or one shot in four only takes the legs (CLING in enemy.gd), and the enemy that was shot lives on
	p.shots.deal({collider = row[0], head = false, piece = 0, on_piece = Vector3(0, 0, -0.15), position = row[0].middle()}, p.weapon().stats, Vector3.FORWARD, 99999)
	check(row[0].health <= 0 and doll.alive() and doll.victim == row[1] and doll.look.face == Doll.Look.face_of(row[1]), "a shot that kills gives the doll the face of the nearest living enemy")
	row[1].hurt(99999)
	await frames(3)
	check(doll.alive() and doll.victim == row[2] and doll.left == 3, "and when that enemy dies too, the face of the next, for no straw")
	doll.done = true
	row[2].hurt(99999)
	await frames(3)
	check(not doll.alive() and doll.left == 2, "a face that the player has used is not handed on")

func tearing(a, p) -> void:
	for kind: String in ["walker", "brute", "floater", "gargoyle", "necromancer"]:
		var doll = await given(a, p)
		var e = walker(a, Vector3(18, 0, 8), kind)
		await frames(3)
		doll.meets(e)
		check(doll.victim == e, "%s: the doll takes the face" % kind)
		var pulls := 0
		while is_instance_valid(e) and e.health > 0 and pulls < 8:
			pulls += 1
			e.health = maxi(e.health, 60)
			doll.hit()
			await frames(45)
		check(pulls == 5, "%s: two arms, two legs, and then the head (%d)" % [kind, pulls])
		await frames(20)
		check(p.holds.has("doll") and doll.left == 2 and doll.look.face == Doll.Look.NOBODY, "%s: the straw is thinner, and the doll is sackcloth again" % kind)
	check(a.alive == 1, "and the count is right (%d)" % a.alive)

# V kept down: the mouse moves the doll and not the view, and the enemy flies against the walls.
func shaking(a, p) -> void:
	var wall := StaticBody3D.new()
	wall.add_child(a.box_shape(Vector3(0.6, 6, 12)))
	wall.collision_layer = a.WORLD
	wall.position = Vector3(12, 3, 10)
	a.level.add_child(wall)
	var doll = await given(a, p)
	var e = walker(a, Vector3(16, 0, 10))
	await frames(3)
	doll.meets(e)
	Input.action_press("melee")
	await frames(20)
	check(doll.shaking and not e.parts.is_empty(), "V kept down lifts the enemy")
	await frames(30)
	check(e.parts[0].position.y > 1.3, "off the floor (%.1f)" % e.parts[0].position.y)
	var turned: float = p.rotation.y
	var ammo: int = p.weapon().ammo
	var fastest := 0.0
	for k in 4: # to the wall and back
		for i in 24:
			var by := Vector2(0.05 if k % 2 == 0 else -0.05, 0)
			check(doll.shakes(by) == Vector2.ZERO, "the view stays still") if i == 0 and k == 0 else doll.shakes(by)
			await physics_frame
			if is_instance_valid(e) and e.parts:
				fastest = maxf(fastest, e.parts[0].linear_velocity.length())
	check(fastest > 14, "the enemy flies as the mouse goes (%.1f m/s)" % fastest)
	check(not is_instance_valid(e) or e.health < 100, "and the wall hurts")
	check(p.rotation.y == turned and p.weapon().ammo == ammo, "without a turn or a shot of the player")
	var f = walker(a, Vector3(18, 0, 8))
	Input.action_release("melee")
	await frames(10)
	if doll.alive():
		doll.victim.hurt(100000)
	await frames(5)
	doll.meets(f)
	Input.action_press("melee")
	await frames(20)
	Input.action_press("shoot")
	await frames(3)
	Input.action_release("shoot")
	check(f.health < 80 and p.weapon().ammo == ammo and doll.look.pins[0].visible, "a click drives a pin in, and the gun doesn't shoot (%d)" % f.health)
	Input.action_release("melee")
	await frames(3)
	check(not doll.shaking and f.held <= 0, "V up lets the enemy go")
	await frames(240)
	check(f.parts.is_empty() and absf(f.position.y) < 0.4, "and the enemy gets up again")

func crowd(a, p) -> void:
	var doll = await given(a, p)
	var e = walker(a, Vector3(18, 0, 10))
	var others := range(4).map(func(k: int): return walker(a, Vector3(14 - k * 0.8, 0, 10)))
	await frames(3)
	doll.meets(e)
	Input.action_press("melee")
	await frames(25)
	doll.base.y = 1.2
	for i in 40:
		doll.shakes(Vector2(0.06, 0)) # looking along +z, right is -x
		await physics_frame
	Input.action_release("melee")
	await frames(20)
	check(others.any(func(o) -> bool: return not is_instance_valid(o) or o.health < 100 or not o.parts.is_empty()), "the enemy knocks over the crowd")

func letting(a, p) -> void:
	var rim := an_edge(a)
	p.position = rim[0] - rim[1] * 0.3
	look_along(p, rim[1])
	await frames(5)
	var doll = await given(a, p)
	check(doll.brink() != Vector3.ZERO, "at an edge the doll can fall")
	var e = walker(a, a.cell_center(8, 8))
	await frames(3)
	doll.meets(e)
	check("fall" in doll.says(), "and the tag says so: %s" % doll.says())
	await tap("melee")
	await frames(45)
	check(not p.holds.has("doll") and lying().size() == 1, "V lets the doll go")
	var i := 0
	while is_instance_valid(e) and e.health > 0 and i < 400:
		i += 1
		await physics_frame
	check(i < 400, "and the enemy goes over the edge (%d steps)" % i)
	await frames(200)
	check(lying().is_empty() and a.alive == 1, "the doll is gone, and the count is right (%d)" % a.alive)

func bosses(a, p) -> void:
	for kind: String in ["boss", "hurler", "climber"]:
		stand_at(a, p, Vector3(18, 0, 18))
		p.fall.how = ""
		var doll = await given(a, p)
		var e = dummy(a, Vector3(18, 0, 8), kind)
		await frames(3)
		doll.meets(e)
		check(doll.victim == e and doll.look.face != Doll.Look.NOBODY, "%s: the doll takes the face" % kind)
		var full: int = e.health
		for k in 3:
			doll.hit()
			await frames(45)
		check(e.health < full and doll.look.lost() == 3 and not e.pieces[3].has("gone"), "%s: each time costs the doll a limb and the boss some health (%.3f)" % [kind, float(e.health) / full])
		Input.action_press("melee")
		await frames(20)
		for i in 160:
			if doll.over:
				break
			doll.shakes(Vector2(0.06 if i % 20 < 10 else -0.06, 0))
			await physics_frame
		Input.action_release("melee")
		check(not p.holds.has("doll") and float(e.health) / full > 0.7, "%s: and then the doll falls apart (%.3f)" % [kind, float(e.health) / full])
		clear(a)
		await frames(5)

# Whatever happens meanwhile, nobody is left in the air.
func others(a, p) -> void:
	for what: String in ["parasite", "floor", "enemy freed", "player down"]:
		stand_at(a, p, Vector3(18, a.floor_y(a.wave), 18))
		var doll = await given(a, p)
		var e = walker(a, p.position + Vector3(0, 0, -8))
		await frames(3)
		doll.meets(e)
		Input.action_press("melee")
		await frames(30)
		check(doll.shaking, "%s: the player shakes the doll" % what)
		match what:
			"parasite": p.holds.drop("doll")
			"floor":
				a.go_to_floor(2)
				a.timer = INF
				a.alive = 1
			"enemy freed": e.free()
			"player down":
				p.god = false
				p.fall.knocked(Vector3.RIGHT)
		await frames(40)
		Input.action_release("melee")
		check(not p.holds.has("doll") or not p.holds.on.doll.shaking, "%s: and the shaking is over" % what)
		await frames(120)
		check(not is_instance_valid(e) or e.held <= 0, "%s: nothing holds the enemy" % what)
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			clear(a)
