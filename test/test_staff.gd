extends "res://test/test_fps.gd"
# The necromancer's staff (staff.gd) and the three friendly zombies it raises (feud.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_staff.gd -- staff    With the name of a function after it, only that.

const Staff := preload("res://game/staff.gd")

func _initialize() -> void:
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["falling", "carrying", "lifting", "cleared", "another_floor", "dying"]:
		var a: Node3D = await new_game(true)
		a.timer = INF
		a.wave = 1
		clear(a)
		stand_at(a, a.player, Vector3(18, 0, 18))
		await call(part, a, a.player)
		a.free()
	await finish()

func lying() -> Array:
	return get_nodes_in_group("staffs").filter(func(b: Node) -> bool: return not b.is_queued_for_deletion())

func allies() -> Array:
	return get_nodes_in_group("allies")

func tap(key: String, n := 2) -> void:
	Input.action_press(key)
	await frames(n)
	Input.action_release(key)
	await frames(2)

func swept() -> void:
	for b in get_nodes_in_group("staffs"):
		b.free()

func given(a, p) -> void:
	p.holds.drop("staff")
	swept()
	Staff.takes(p, Staff.out_of_nothing(a, p.position - p.basis.z * 1.4 + Vector3.UP * 0.6))
	await frames(25)

# --- It falls ---

func falling(a, p) -> void:
	var ways := {
		shot = func(n) -> void: n.hurt(1000000),
		"blown up" = func(n) -> void:
			for k in 20: # now and then he clings on
				if n.health > 0:
					n.health = 10
					n.blasted(n.position + Vector3.RIGHT, 5000),
		cut = func(n) -> void: n.slice(Plane(Vector3.UP, n.position + Vector3.UP * 1.1), Vector3.RIGHT),
		"without that arm" = func(n) -> void: n.sever(5, Vector3.UP * 2),
		"without that hand" = func(n) -> void: n.sever(10, Vector3.UP * 2),
		"with that hand shot to bits" = func(n) -> void: n.remove_piece(10),
		"in the ground" = func(n) -> void:
			n.rising = 1.0
			n.hurt(1000000),
	}
	for how: String in ways:
		swept()
		var n = dummy(a, Vector3(18, 0, 12), "necromancer")
		await frames(4)
		check(is_instance_valid(n.staff) and lying().is_empty(), "%s: until then it's in his hand" % how)
		ways[how].call(n)
		await frames(6)
		var there := lying()
		check(there.size() == 1 and there[0].position.y > -0.3, "%s: his hand falls with the staff, once (%d)" % [how, there.size()])
		if is_instance_valid(n) and n.health > 0:
			check(n.unarmed() and n.alone() and n.fights(), "and he raises nobody any more, and comes for the player")
			n.attack = 0
			n.begin_cast()
			check(n.casting < 0, "whatever happens")
			n.hurt(1000000)
			await frames(4)
			check(lying().size() == 1, "and there's no second one when he dies")
	for k in 90:
		await physics_frame
	var b: Node3D = lying()[0]
	check(b.position.y > -0.2 and b.position.y < 0.7, "it lies on the floor %s" % b.position)
	b.t = Staff.LASTS - 1
	await frames(30)
	check(b.look.bright < 0.3, "after a minute its light goes out")
	await frames(45)
	check(lying().is_empty(), "and it's gone")

# --- In the player's hand ---

func carrying(a, p) -> void:
	Staff.out_of_nothing(a, p.position - p.basis.z * 1.3 + Vector3.UP * 0.4)
	await frames(50)
	check(p.grabs.what == "staff" and "Take the staff" in p.grabs.said()[0], "F would take it: %s" % [p.grabs.said()])
	await tap("use")
	check(p.holds.has("staff") and lying().is_empty(), "and does")
	await frames(30)
	var it = p.holds.on.staff
	var eyes: Transform3D = p.camera.global_transform.affine_inverse()
	var light: Vector3 = eyes * it.light
	check(light.x < -0.2 and light.y > 0 and light.z < -0.8, "its light is in the upper left of the view %s" % light)
	check(p.holds.can_you(p.Holds.SHOOT) and p.holds.one_hand(), "and the gun is in the other hand")
	check("V" in it.says(), "the tag says what V does: %s" % it.says())
	# V kept down puts it down, and it can be taken again
	await tap("melee", 30)
	check(not p.holds.has("staff") and lying().size() == 1 and allies().is_empty(), "V kept down drops it")
	await given(a, p)
	check(p.holds.has("staff"), "it can be taken again")
	p.one.fumbles()
	check(not p.holds.has("staff") and lying().size() == 1, "R drops it as well")
	await given(a, p)
	# Nobody to raise anybody against
	a.alive = 0
	a.to_spawn = 0
	check(p.holds.on.staff.idle() == "Save it for enemies", "with no enemies it says so")
	p.holds.on.staff.hit()
	await frames(40)
	check(p.holds.has("staff") and allies().is_empty(), "and V doesn't waste it")
	a.alive = 1
	p.holds.drop("staff")

# --- V ---

func lifting(a, p) -> void:
	for lie: int in [0, 2, 5]:
		p.god = true
		clear(a)
		for b in get_nodes_in_group("bodies"):
			b.free()
		for k in lie:
			dummy(a, Vector3(14 + k * 2, 0, 13)).hurt(200000)
		await frames(200)
		await given(a, p)
		for k in 6:
			var e = dummy(a, Vector3(10 + k * 2.6, 0, 6 + k % 3))
			e.health = 180
			e.max_health = 180
			e.speed = 1.6
		var before: int = a.alive
		await tap("melee")
		await frames(10)
		p.hurt(5, p.position + Vector3.FORWARD)
		check(p.holds.has("staff") and p.holds.on.staff.lifting > 0, "V lifts it, and a hit doesn't stop that")
		p.holds.on.staff.put_down()
		check(p.holds.has("staff"), "nor does V again")
		await frames(170)
		check(allies().size() == 3, "%d bodies lie about: three friendly zombies get up (%d)" % [lie, allies().size()])
		check(not p.holds.has("staff") and lying().is_empty(), "and the staff is gone")
		check(a.alive <= before and allies().all(func(e) -> bool: return not e.is_in_group("enemies")), "none of them counts as an enemy (%d, before %d)" % [a.alive, before])
		var full := get_node_count_in_group("enemies")
		await frames(60 * 14)
		var left := get_node_count_in_group("enemies")
		check(left < full, "they kill enemies (%d of %d are left)" % [left, full])
		check(a.alive == 1 + left, "and the count is right (%d)" % a.alive)
		for e in allies():
			e.feud.falls()
		await frames(5)
	# Torn out of the player's hand in the middle: the ritual goes on
	await given(a, p)
	p.holds.on.staff.hit()
	await frames(60)
	p.holds.drop("staff")
	check(lying().is_empty() and not p.holds.has("staff"), "dropped in the middle it bursts")
	await frames(140)
	check(allies().size() == 3, "and three get up all the same (%d)" % allies().size())

# --- How it ends ---

func three(a, p) -> void:
	p.god = true
	a.alive = 50
	a.Feud.raises(a, func() -> Vector3: return p.position + Vector3.UP * 2)
	await frames(240)
	check(allies().size() == 3, "three are there")

func over(how: String) -> void:
	for k in 60 * 40: # dying takes a while (last.gd)
		if allies().is_empty():
			break
		await physics_frame
	check(allies().is_empty(), "%s: the friendly zombies fall apart (%d left)" % [how, allies().size()])

func cleared(a, p) -> void:
	await three(a, p)
	a.to_spawn = 0
	a.alive = 0
	a.floor_cleared()
	check(a.next != null, "with them there the floor still ends")
	await over("the floor is cleared")

func another_floor(a, p) -> void:
	await three(a, p)
	a.go_to_floor(3)
	await frames(5)
	for e in get_nodes_in_group("enemies"):
		e.free()
	a.alive = 50
	a.timer = INF
	await over("the player goes to another floor")

func dying(a, p) -> void:
	await three(a, p)
	p.god = false
	p.health = 1
	p.hurt(100000, p.position + Vector3.FORWARD)
	await over("the player dies")
