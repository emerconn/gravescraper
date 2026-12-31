extends "res://test/test_fps.gd"
# Enemies who struggle off the feet (muscles.gd): on the gallows, in the fall, dying. And that the muscles always end, whatever comes off meanwhile.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_muscles.gd -- struggles    With the name of a function after the suite, only that function.

const Muscles := preload("res://game/muscles.gd")

func _initialize() -> void:
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["gallows", "falls", "dies", "torn", "many", "still_easy"]:
		var a: Node3D = await new_game()
		strip(a)
		a.level.free()
		a.level = a.build_floor(1)
		a.use_map(1)
		a.wave = 1
		a.to_spawn = 5
		a.timer = INF
		clear(a)
		a.player.god = true
		a.player.position = Vector3(18, 0, 14)
		await frames(5)
		await call(part, a)
		a.free()
		await frames(2)
	await finish()

func part_of(e: Node3D, i: int) -> RigidBody3D:
	return e.pieces[i].get("part")

func muscled(e: Node3D) -> int:
	return e.pieces.filter(func(p: Dictionary) -> bool: return p.has("muscle")).size()

# By the neck, from a beam: both hands at the noose, the legs run, and the strength goes with the health.
func gallows(a: Node3D) -> void:
	var e = dummy(a, Vector3(18, 0, 8))
	e.max_health = 300
	e.health = 300
	await frames(2)
	var hands := [0, 0]
	var kicks := [0.0, 0.0]
	var steps := [0, 0]
	a.box(a.level, Vector3(18, 3.8, 7.38), Vector3(0.2, 0.3, 0.2), a.stone) # a small post hangs there
	a.ropes.strings([e, 1], {position = Vector3(18, 3.8, 7.5), normal = Vector3.BACK, collider = a.level}, 0.0)
	var died := -1.0
	for k in 60 * 15:
		await physics_frame
		if e.health <= 0 and died < 0:
			died = k / 60.0
		if k < 90 or not e.parts or not part_of(e, 1):
			continue
		var late := int(e.health < 90)
		if e.health > 0:
			steps[late] += 1
			hands[late] += int(minf(part_of(e, 8).position.distance_to(part_of(e, 1).position), part_of(e, 10).position.distance_to(part_of(e, 1).position)) < 0.5)
			for i: int in [7, 9]:
				kicks[late] += (part_of(e, i).linear_velocity - e.parts[0].linear_velocity).length() / 2
	check(hands[0] > steps[0] * 0.8, "on the gallows a hand is at the noose nearly all the time (%d of %d)" % [hands[0], steps[0]])
	check(kicks[0] / maxi(steps[0], 1) > 1.4 and kicks[1] / maxi(steps[1], 1) < kicks[0] / maxi(steps[0], 1) * 0.75, "the legs run, and get weaker (%.1f m/s, at the end %.1f)" % [kicks[0] / maxi(steps[0], 1), kicks[1] / maxi(steps[1], 1)])
	check(died > 7 and died < 12, "until the enemy hangs there dead (%.1f s)" % died)
	check(e.sinews == null and muscled(e) == 0 and e.joints.size() == 10, "and then the muscles are gone (%d joints)" % e.joints.size())

# Off the tower: the arms go round, then the enemy turns to the wall and claws at the wall.
func falls(a: Node3D) -> void:
	var edge: Array = an_edge(a)
	var turned := []
	for n in 4:
		var e = dummy(a, edge[0])
		e.launch(edge[1], 11)
		var to_wall := -1.0
		var rows := 0
		for k in 100:
			await physics_frame
			if not is_instance_valid(e) or not e.parts:
				break
			rows += int(e.sinews != null and e.sinews.how == "falls")
			to_wall = maxf(to_wall, (-e.parts[0].global_basis.z).dot(-edge[1])) if k > 45 else -1.0
		turned.append(snappedf(to_wall, 0.01))
		check(rows > 40, "an enemy who falls fights all the way (%d steps)" % rows)
		clear(a)
	check(turned.filter(func(t: float) -> bool: return t > 0.6).size() >= 3, "and turns to the wall (%s)" % [turned])

# The body cramps, twitches once more, and lies still for good.
func dies(a: Node3D) -> void:
	var cramps := {}
	for n in 7:
		var e = dummy(a, Vector3(18, 0, 7))
		e.health = 80
		e.max_health = 80
		e.launch(Vector3(1, 0, 0), 4)
		await frames(20)
		if n == 6: # burnt
			a.player.smith.light(e, 9.0, 1)
		e.hurt(90)
		e.sliced = true
		var bends := 0.0
		var ended := -1
		for k in 60 * 6:
			await physics_frame
			if not is_instance_valid(e) or not e.parts:
				break
			if e.sinews and e.sinews.how == "dies":
				cramps[e.sinews.cramp] = true
				if part_of(e, 2) and part_of(e, 6):
					bends = maxf(bends, (part_of(e, 6).global_basis.inverse() * part_of(e, 2).global_basis).get_rotation_quaternion().get_angle())
			elif ended < 0 and e.wracked:
				ended = k
		check(ended > 40 and ended < 60 * 5 and bends > 0.4, "a dying enemy cramps, and the cramp ends (%.1f s, a leg bends by %.1f)" % [ended / 60.0, bends])
		check(is_instance_valid(e) and (e.parts.is_empty() or e.parts.filter(func(b: RigidBody3D) -> bool: return not b.sleeping).size() <= 2 or e.parts[0].linear_velocity.length() < 0.1), "then the body lies still")
		clear(a)
		for b in get_nodes_in_group("bodies"):
			b.free()
	check(cramps.size() >= 3 and cramps.has("boxes"), "not all die the same way, and fire pulls both fists up (%s)" % [cramps.keys()])

# Any part can come off at any time.
func torn(a: Node3D) -> void:
	for i: int in [1, 3, 8, 2, 7, 6]:
		var e = dummy(a, Vector3(18, 0, 7))
		a.Enemy.Ragdoll.grab(e, Vector3(18, 2.2, 7))
		await frames(20)
		var had := muscled(e)
		e.sever(i, Vector3.UP * 3)
		e.lose(i)
		for k in 40:
			if is_instance_valid(e) and e.parts:
				e.held = 1.0
			await physics_frame
		if is_instance_valid(e) and e.health > 0 and e.parts:
			check(had == 10 and muscled(e) < 10 and muscled(e) == e.pieces.filter(func(p: Dictionary) -> bool: return p.has("link")).size(), "without part %d the enemy fights on with what is left (%d muscles)" % [i, muscled(e)])
			e.held = 0
			await frames(60 * 4)
			check(not is_instance_valid(e) or not e.sinews, "and the muscles end")
		clear(a)
		for b in get_nodes_in_group("bodies"):
			b.free()

# Only the nearest eight.
func many(a: Node3D) -> void:
	var all := []
	for k in 20:
		var e = dummy(a, Vector3(8 + k % 10 * 2.0, 0, 5 + k / 10 * 3.0))
		all.append(e)
	await frames(2)
	for e in all:
		a.Enemy.Ragdoll.grab(e, e.position + Vector3.UP * 2)
	var most := 0
	var took := []
	for k in 180:
		for e in all:
			if e.parts:
				e.held = 1.0
		await physics_frame
		most = maxi(most, all.filter(func(e: Node3D) -> bool: return e.sinews != null).size())
	var far := func(e: Node3D) -> float: return e.position.distance_to(a.player.position)
	var fights := all.filter(func(e: Node3D) -> bool: return e.sinews != null)
	check(most == Muscles.most and fights.size() == Muscles.most, "at most eight enemies struggle at once (%d, now %d)" % [most, fights.size()])
	check(fights.map(far).max() < all.map(far).max(), "and never the furthest one")
	for e in all:
		e.held = 0
	await frames(60 * 6)
	check(all.all(func(e: Node3D) -> bool: return is_instance_valid(e) and e.sinews == null and e.parts.is_empty()), "afterwards everybody stands again")

# A throw goes as far with muscles as without.
func still_easy(a: Node3D) -> void:
	var edge: Array = an_edge(a)
	var far := {}
	for on: int in [0, 8]:
		Muscles.most = on
		var out := 0
		var flat := 0.0
		for n in 8:
			seed(n)
			var e = dummy(a, Vector3(12, 0, 12))
			e.launch(Vector3(1, 0, 0), 12)
			await frames(75)
			flat += e.position.x - 12
			clear(a)
			e = dummy(a, edge[0] - edge[1] * 1.2)
			e.launch(edge[1], 11)
			for k in 200:
				await physics_frame
				if not is_instance_valid(e) or e.position.y < -4:
					out += 1
					break
			clear(a)
		far[on] = [flat / 8, out]
	Muscles.most = 8
	check(far[8][1] >= far[0][1] and far[8][1] == 8, "a throw at the edge sends everybody over, with muscles too (%d of 8, limp %d)" % [far[8][1], far[0][1]])
	check(absf(far[8][0] - far[0][0]) < 1.2, "and a throw goes as far (%.1f m, limp %.1f)" % [far[8][0], far[0][0]])
