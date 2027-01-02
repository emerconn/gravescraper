extends "res://test/test_fps.gd"
# The necromancer's staff (staff.gd) and the three friendly zombies the staff raises (feud.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_staff.gd -- staff    With the name of a function after `staff`, only that function.

const Staff := preload("res://game/staff.gd")

func _initialize() -> void:
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["falling", "carrying", "lifting", "shot_at", "whole_floor", "cleared", "another_floor", "below", "bombed", "dying"]:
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

# --- The staff falls ---

func falling(a, p) -> void:
	var ways := {
		shot = func(n) -> void: n.hurt(1000000),
		"blown up" = func(n) -> void:
			for k in 20: # now and then the necromancer clings on
				if n.health > 0:
					n.health = 10
					n.blasted(n.position + Vector3.RIGHT, 5000),
		cut = func(n) -> void: n.slice(Plane(Vector3.UP, n.position + Vector3.UP * 1.1), Vector3.RIGHT),
		"without that arm" = func(n) -> void: n.sever(5, Vector3.UP * 2),
		"without that hand" = func(n) -> void: n.sever(10, Vector3.UP * 2),
		"with that hand shot to bits" = func(n) -> void: Wounds.remove_piece(n, 10),
		"in the ground" = func(n) -> void:
			n.rising = 1.0
			n.hurt(1000000),
	}
	for how: String in ways:
		swept()
		var n = dummy(a, Vector3(18, 0, 12), "necromancer")
		await frames(4)
		check(is_instance_valid(n.staff) and lying().is_empty(), "%s: until then the staff is in the necromancer's hand" % how)
		ways[how].call(n)
		await frames(6)
		var there := lying()
		check(there.size() == 1 and there[0].position.y > -0.3, "%s: the necromancer's hand falls with the staff, once (%d)" % [how, there.size()])
		if is_instance_valid(n) and n.health > 0:
			check(n.unarmed() and n.alone() and n.fights(), "and the necromancer raises nobody any more, and comes for the player")
			n.attack = 0
			n.begin_cast()
			check(n.casting < 0, "whatever happens")
			n.hurt(1000000)
			await frames(4)
			check(lying().size() == 1, "and there's no second staff when the necromancer dies")
	for k in 90:
		await physics_frame
	var b: Node3D = lying()[0]
	check(b.position.y > -0.2 and b.position.y < 0.7, "the staff lies on the floor %s" % b.position)
	b.t = Staff.LASTS - 1
	await frames(30)
	check(b.look.bright < 0.3, "after a minute the staff's light goes out")
	await frames(45)
	check(lying().is_empty(), "and the staff is gone")

# --- In the player's hand ---

func carrying(a, p) -> void:
	Staff.out_of_nothing(a, p.position - p.basis.z * 1.3 + Vector3.UP * 0.4)
	await frames(50)
	check(p.grabs.what == "staff" and "Take the staff" in p.grabs.said()[0], "F would take the staff: %s" % [p.grabs.said()])
	await tap("use")
	check(p.holds.has("staff") and lying().is_empty(), "and does")
	await frames(30)
	var held_staff = p.holds.on.staff
	var eyes: Transform3D = p.camera.global_transform.affine_inverse()
	var light: Vector3 = eyes * held_staff.light
	check(light.x < -0.2 and light.y > 0 and light.z < -0.8, "the staff's light is in the upper left of the view %s" % light)
	check(p.holds.can_you(p.Holds.SHOOT) and p.holds.one_hand(), "and the gun is in the other hand")
	a.hud.known.raised = 9
	check("V" in held_staff.says(), "the tag says what V does, also after nine staffs: %s" % held_staff.says())
	# V kept down puts the staff down, and the staff can be taken again
	await tap("melee", 30)
	check(not p.holds.has("staff") and lying().size() == 1 and allies().is_empty(), "V kept down drops the staff")
	await given(a, p)
	check(p.holds.has("staff"), "the staff can be taken again")
	p.one.fumbles()
	check(not p.holds.has("staff") and lying().size() == 1, "R drops the staff as well")
	await given(a, p)
	# Nobody to raise anybody against
	a.alive = 0
	a.to_spawn = 0
	check(p.holds.on.staff.idle() == "Save the staff for enemies", "with no enemies the tag says so")
	p.holds.on.staff.hit()
	await frames(40)
	check(p.holds.has("staff") and allies().is_empty(), "and V doesn't waste the staff")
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
			e.health = 80 # a walker of floor 1
			e.max_health = 80
			e.speed = 1.6
		var before: int = a.alive
		await tap("melee")
		await frames(10)
		p.hurt(5, p.position + Vector3.FORWARD)
		check(p.holds.has("staff") and p.holds.on.staff.lifting > 0, "V lifts the staff, and a hit doesn't stop the lifting")
		p.holds.on.staff.put_down()
		check(p.holds.has("staff"), "nor does V again")
		await frames(170)
		check(allies().size() == 3, "%d bodies lie about: three friendly zombies get up (%d)" % [lie, allies().size()])
		check(not p.holds.has("staff") and lying().is_empty(), "and the staff is gone")
		check(a.alive <= before and allies().all(func(e) -> bool: return not e.is_in_group("enemies")), "no friendly zombie counts as an enemy (%d, before %d)" % [a.alive, before])
		var full := get_node_count_in_group("enemies")
		await frames(60 * 14)
		var left := get_node_count_in_group("enemies")
		check(left < full, "the friendly zombies kill enemies (%d of %d are left)" % [left, full])
		check(a.alive == 1 + left, "and the count is right (%d)" % a.alive)
		for e in allies():
			e.feud.falls()
		await frames(5)
	# Torn out of the player's hand in the middle: the ritual goes on
	await given(a, p)
	p.holds.on.staff.hit()
	await frames(60)
	p.holds.drop("staff")
	check(lying().is_empty() and not p.holds.has("staff"), "dropped in the middle the staff bursts")
	await frames(140)
	check(allies().size() == 3, "and three get up all the same (%d)" % allies().size())

# The player's shots hurt a friendly zombie, half as much as an enemy (the user).
func shot_at(a, p) -> void:
	await three(a, p)
	p.loadout.equip(0)
	var e = allies()[0]
	var foe = a.make_enemy(e.kind)
	a.game.add_child(foe)
	foe.position = p.position + Vector3(6, 0, 6)
	await frames(3)
	var hit := {collider = e, head = false, piece = 0, on_piece = Vector3(0, 0, -0.15), position = e.middle()}
	var life: float = e.feud.life
	p.shots.deal(hit, p.weapon().stats, Vector3.FORWARD, 20)
	var lost: float = (life - e.feud.life) / e.feud.LIFE
	check(absf(lost - 0.5 * 20 / foe.max_health) < 0.02 and e.health > 0, "a shot takes half as much from a friendly zombie as from an enemy (%.2f, %.2f)" % [lost, 20.0 / foe.max_health])
	var meets := func(way: Vector3) -> bool: return a.ray(e.middle() + way * 2, e.middle(), a.ENEMY).get("collider") == e
	check([Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK].any(meets), "and shots meet the friendly zombie") # another one may stand in the way
	var shots := 0
	while is_instance_valid(e) and e in allies() and shots < 40:
		shots += 1
		p.shots.deal(hit, p.weapon().stats, Vector3.FORWARD, 20)
		await frames(3)
	check(shots > 2 and shots < 14, "%d more shots, and the friendly zombie falls apart" % shots)
	check(a.alive >= 0 and allies().size() == 2, "the other two stay")

# --- How the friendly zombies end ---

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

# A real floor, with every enemy that comes there: the floor ends as ever, and the friendly zombies go upstairs with the player.
func whole_floor(a, p) -> void:
	await three(a, p)
	clear(a)
	a.alive = 0
	a.to_spawn = 9
	a.waking = 9
	a.timer = 0.0
	var most := 0
	var i := 0
	while i < 60 * 100 and not a.next:
		i += 1
		await physics_frame
		most = maxi(most, a.alive)
		p.health = 100
		for e in allies(): # so there are some left to go upstairs with
			e.feud.life = maxf(e.feud.life, 200)
		if i % 240 == 0: # the player kills one now and then
			for e in get_nodes_in_group("enemies"):
				if e.rising <= 0 and e.health > 0:
					e.hurt(1000000)
					break
	check(most > 3 and a.next != null and a.alive == 0, "with friendly zombies there a floor still ends (%d s, %d at once, %d alive, %d to come)" % [i / 60, most, a.alive, a.to_spawn])

func cleared(a, p) -> void:
	await three(a, p)
	a.to_spawn = 0
	a.alive = 0
	a.floor_cleared()
	check(a.next != null, "with the friendly zombies there the floor still ends")
	var lives: Array = allies().map(func(e): return e.feud.life)
	await frames(60 * 6)
	check(allies().size() == 3, "and the friendly zombies stay with the player (%d)" % allies().size())
	# Up the stairs, as the player goes
	var well: Rect2 = a.stairwell(1)
	var up: float = a.stairs_of(1).up
	p.position = a.by_stairs(0, 1.5) + Vector3.UP * 0.1
	await frames(60 * 4)
	for k in 90:
		p.position = a.by_stairs(0, -well.size.y * k / 90.0) + Vector3.UP * (a.FLOOR_H * k / 90.0 + 0.1)
		p.velocity = Vector3.ZERO
		await physics_frame
	p.position = a.by_stairs(0, -well.size.y - 0.3) + Vector3.UP * (a.FLOOR_H + 0.1)
	await frames(170)
	var climbed: Array = allies().map(func(e): return snappedf(e.position.y, 0.1))
	check(climbed.all(func(y): return y > a.FLOOR_H - 0.6), "the friendly zombies climb the stairs behind the player %s" % [climbed])
	allies()[0].position = a.by_stairs(0, 3) # one was left behind, and one is still on the steps
	allies()[1].position = a.by_stairs(0, -well.size.y * 0.6) + Vector3.UP * a.FLOOR_H * 0.62
	p.position = a.by_stairs(0, -well.size.y - 3) + Vector3.UP * (a.FLOOR_H + 0.1)
	await frames(3)
	if a.wave == 1:
		a.enter_next()
	a.timer = INF
	await frames(5)
	check(allies().filter(func(e): return e.rising > 0).size() == 1 and allies().any(func(e): return e.feud.lifts), "a friendly zombie left behind digs out up there, and the steps lift the friendly zombie on the steps %s" % [allies().map(func(e): return [snapped(e.position, Vector3.ONE * 0.1), snappedf(e.rising, 0.1), e.feud.lifts, e.feud.wave])])
	await frames(60 * 5)
	check(a.wave == 2 and allies().size() == 3 and allies().all(func(e): return absf(e.position.y - a.floor_y(2)) < 0.3 and e.rising <= 0), "and all three are on the next floor %s" % [allies().map(func(e): return [snapped(e.position, Vector3.ONE * 0.1), e.rising])])
	check(allies().map(func(e): return e.feud.life) == lives, "as torn up as before")
	var foe = dummy(a, p.position + Vector3(0, 0, 4 * up), "walker")
	foe.health = 150
	await frames(60 * 6)
	check(not is_instance_valid(foe) or foe.health <= 0, "and the friendly zombies fight there")

func another_floor(a, p) -> void:
	await three(a, p)
	a.go_to_floor(3)
	a.timer = INF
	a.alive = 50
	await frames(60 * 5)
	check(allies().size() == 3 and allies().all(func(e): return e.position.distance_to(p.position) < 14 and e.rising <= 0 and e.position.y > a.floor_y(3) - 0.5), "the player goes to another floor, and the friendly zombies come along %s" % [allies().map(func(e): return snapped(e.position - p.position, Vector3.ONE * 0.1))])

# One that falls off, or through the floor, isn't lost, and isn't counted.
func below(a, p) -> void:
	await three(a, p)
	var alive: int = a.alive
	allies()[0].position.y -= 30
	await frames(60 * 5)
	check(allies().size() == 3 and allies().all(func(e): return absf(e.position.y) < 0.3) and a.alive == alive, "one that falls comes back (%d alive)" % a.alive)

func bombed(a, p) -> void:
	await three(a, p)
	a.kaboom(Vector3.FORWARD)
	await over("a KABOOM")

func dying(a, p) -> void:
	await three(a, p)
	p.god = false
	p.health = 1
	p.hurt(100000, p.position + Vector3.FORWARD)
	await over("the player dies")
