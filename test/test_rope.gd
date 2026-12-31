extends "res://test/test_fps.gd"
# HANGMAN'S ROPE (ropes.gd, rope.gd, ballast.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_rope.gd -- rope    With the name of a function after the suite, only that function.

const RopeOf := preload("res://game/rope.gd")

func _initialize() -> void:
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["two_enemies", "anywhere", "survivors", "to_a_wall", "tripwire", "pulled_over", "whole_chain", "kicked", "by_hand", "crate_on_rope", "brutes", "hanged", "lifelines", "with_fits", "torn_off", "cut_up", "warhead", "cost", "bosses_too", "trouble", "in_free_fall", "left_over", "on_the_crane", "ends_well"]:
		var a: Node3D = await new_game(true)
		a.timer = INF
		a.to_spawn = 0
		a.wave = 1
		clear(a)
		a.alive = 50
		a.player.god = true
		a.player.guns.assign([a.Guns.make("hangman")])
		a.player.loadout.equip(0)
		stand_at(a, a.player, Vector3(18, 0, 20))
		await frames(30)
		var began := Time.get_ticks_msec()
		await call(part, a, a.player)
		print("TIME ", part, " ", (Time.get_ticks_msec() - began) / 1000)
		a.free()
	await finish()

# Presses the trigger for a moment.
func taps(p, at: Vector3) -> void:
	aim(p, at)
	await frames(24)
	aim(p, at)
	Input.action_press("shoot")
	await frames(3)
	Input.action_release("shoot")
	await frames(3)

func chest(e) -> Vector3:
	return e.pieces[0].mesh.global_position

# Ties two things together: from where the player stands, one shot each.
func ties(a, p, one: Vector3, two: Vector3) -> RopeOf:
	await taps(p, one)
	for k in 60:
		if a.ropes.held and a.ropes.held.ends[0].kind not in ["flies", "gun"]:
			break
		await physics_frame
	await taps(p, two)
	for k in 60:
		if a.ropes.all and a.ropes.all[-1].tied >= 0:
			return a.ropes.all[-1]
		await physics_frame
	return a.ropes.all[-1] if a.ropes.all else null

# On floor 4 a walker lives through the knot, or the rope would only ever hold dead bodies.
func survivors(a, p) -> void:
	a.wave = 4
	var lives := 0
	for k in 4:
		clear(a)
		a.alive = 50
		var pair := [a.make_enemy("walker"), a.make_enemy("walker")]
		for i in 2:
			pair[i].position = p.position + Vector3(i * 5 - 2.5, 0, -8)
			a.game.add_child(pair[i])
			pair[i].rising = 0
			pair[i].position = p.position + Vector3(i * 5 - 2.5, 0, -8)
			pair[i].ground = p.position.y
			pair[i].speed = 0
			pair[i].health -= 45
		await frames(2)
		var rope := strung(a, [pair[0], 0], [pair[1], 0])
		rope.floor_no = 4
		await frames(80)
		lives += pair.filter(func(e) -> bool: return is_instance_valid(e) and e.health > 0).size()
	check(lives >= 5, "walkers of floor 4 live through the first blow of the knot (%d of 8)" % lives)
	a.wave = 1

# Wherever the harpoon hits an enemy, the harpoon stays there.
func anywhere(a, p) -> void:
	var lost := []
	for part: int in [0, 1, 2, 3, 4, 5, 7, 8, 9, 10]:
		clear(a)
		a.alive = 50
		var one = dummy(a, p.position + Vector3(0, 0, -5))
		one.rotation.y = 0.0
		p.weapon().ammo = 2
		await frames(3)
		await taps(p, one.pieces[part].mesh.global_position)
		await frames(40)
		if a.ropes.held == null and one.max_health > one.health:
			lost.append(part)
		a.ropes.drops()
		await frames(3)
	check(lost.is_empty(), "the harpoon stays in every part of a body %s" % [lost])
	# A dead body on the floor
	clear(a)
	a.alive = 50
	var dead = dummy(a, p.position + Vector3(0, 0, -5))
	dead.sliced = true
	dead.hurt(900000)
	await frames(150)
	p.weapon().ammo = 2
	if is_instance_valid(dead) and dead.parts:
		await taps(p, dead.parts[0].position)
		await frames(30)
		check(a.ropes.held != null and a.ropes.held.ends[0].kind in ["enemy", "thing", "fixed"], "and in a dead body, or in the floor beside the body (%s)" % who_is(a.ropes.held, 0))
	a.ropes.drops()
	clear(a)

func who_is(rope, i: int) -> String:
	return rope.ends[i].kind if rope else "no rope"

func two_enemies(a, p) -> void:
	var one = dummy(a, p.position + Vector3(-2.5, 0, -8))
	var two = dummy(a, p.position + Vector3(2.5, 0, -8))
	await frames(2)
	await taps(p, chest(one))
	await frames(20)
	check(a.ropes.held != null and a.ropes.held.ends[0].kind == "enemy" and p.weapon().ammo == 1, "the first shot sticks in the enemy, and the rope is still in the gun (%s, %d left)" % [who_is(a.ropes.held, 0), p.weapon().ammo])
	var hurt_by: int = one.max_health - one.health
	await taps(p, chest(two))
	var nearest := INF
	var fastest := 0.0
	for k in 70:
		await physics_frame
		if is_instance_valid(one) and is_instance_valid(two):
			nearest = minf(nearest, one.position.distance_to(two.position))
			for e in [one, two]:
				fastest = maxf(fastest, e.parts[0].linear_velocity.length() if e.parts else 0.0)
	check(p.weapon().ammo == 1 and a.ropes.held == null, "the second end costs no second rope")
	check(nearest < 1.2 and fastest > 6, "both enemies fly together (%.1f m, %.0f m/s)" % [nearest, fastest])
	check(not is_instance_valid(one) or one.health <= 0 or one.max_health - one.health > hurt_by + 30, "and break bones (%s)" % [one.health if is_instance_valid(one) else "gone"])

# A rope between two places, without the gun.
func strung(a, one, two, level := 0, fit := "") -> RopeOf:
	var rope: RopeOf = a.ropes.add(a.Guns.make("hangman", level, fit).stats, level)
	for i in 2:
		var to = [one, two][i]
		var e = rope.ends[i]
		if to is Vector3: # a small post stands there
			a.box(a.level, to - Vector3(0, 0, 0.12), Vector3(0.2, 0.3, 0.2), a.stone)
			e.kind = "fixed"
			e.who = a.level
			e.spot = to
			e.at = a.level.to_local(to)
			e.normal = Vector3.BACK
		else:
			e.kind = "enemy"
			e.who = to[0]
			e.piece = to[1]
			e.at = Vector3.ZERO
	rope.lay(rope.spot(0), rope.spot(1))
	rope.long = rope.at[0].distance_to(rope.at[-1])
	a.ropes.ties(rope)
	return rope

func to_a_wall(a, p) -> void:
	var one = dummy(a, p.position + Vector3(0, 0, -7))
	one.max_health = 400
	one.health = 400
	await frames(2)
	var rope := strung(a, [one, 0], Vector3(p.position.x + 3, 0.7, p.position.z - 13))
	var nearest := INF
	for k in 90:
		await physics_frame
		nearest = minf(nearest, rope.at[0].distance_to(rope.at[-1]))
	check(nearest < 1.3 and not rope.winds, "the knot pulls the enemy to the wall (%.1f m)" % nearest)
	var furthest := 0.0
	one.speed = 3.0
	var torn := 0.0
	for k in 60 * 22:
		await physics_frame
		if rope.going:
			torn = rope.age
			break
		if k > 60:
			furthest = maxf(furthest, rope.at[0].distance_to(rope.at[-1]))
	check(furthest < RopeOf.LEASH.wall + 1.5, "the enemy gets no further than the rope reaches (%.1f m)" % furthest)
	check(torn > 5 and torn < 20, "and works loose in the end (after %.0f s)" % torn)

	# An enemy that goes under and comes up in another place isn't pulled through half the floor
	clear(a)
	a.alive = 50
	one = dummy(a, p.position + Vector3(0, 0, -7))
	await frames(2)
	rope = strung(a, [one, 0], p.position + Vector3(0, 0.7, -9))
	await frames(100)
	one.position = p.position + Vector3(-9, 0, 9) if not one.parts else one.position
	for b in one.parts:
		b.position += Vector3(-9, 0, 9)
	await frames(6)
	check(rope.going, "an enemy that comes up in another place tears the rope")

func tripwire(a, p) -> void:
	var rope := strung(a, p.position + Vector3(-4, 0.5, -5), p.position + Vector3(4, 0.5, -5))
	var fell := []
	var crowd := []
	for k in 5:
		var e = dummy(a, p.position + Vector3(k - 2.0, 0, -8), "runner" if k % 2 else "walker")
		e.speed = 3.0
		crowd.append(e)
	for k in 200:
		await physics_frame
		for e in crowd:
			if (e.parts or e.toppling > 0 or e.getting_up > 0) and e not in fell:
				fell.append(e)
	check(fell.size() >= 4, "a tight rope trips the crowd (%d of 5)" % fell.size())
	check(not rope.going and rope.tight > 1, "and the rope holds")

# One is thrown over the edge, and the rope pulls the other end along.
func pulled_over(a, p) -> void:
	p.god = true
	var edge: Array = p.edge.nearest()
	var out: Vector3 = edge[1].off
	var here: Vector3 = edge[0]
	var one = dummy(a, here - out * 0.5)
	var two = dummy(a, here - out * 2.5)
	p.position = here - out * 9
	await frames(2)
	var rope := strung(a, [one, 0], [two, 0])
	rope.winds = false
	rope.long = 2.3
	one.launch(out, 12)
	var gone := {}
	for k in 60 * 8:
		await physics_frame
		if k % 150 == 149 and true not in gone and is_instance_valid(one) and one.position.y > -1:
			one.launch(out, 14)
		for e in [one, two]:
			if not is_instance_valid(e) or e.position.y < -3:
				gone[e == one] = k / 60.0 if (e == one) not in gone else gone[e == one]
	check(true in gone, "the first goes over the edge (%s)" % [gone])
	check(false in gone, "and pulls the second over the parapet (%s)" % [two.position if is_instance_valid(two) else "gone"])

func whole_chain(a, p) -> void:
	var edge: Array = p.edge.nearest()
	var out: Vector3 = edge[1].off
	var here: Vector3 = edge[0]
	var all := []
	for k in 4:
		all.append(dummy(a, here - out * (0.5 + k * 2.0)))
	p.position = here - out * 14
	await frames(2)
	for k in 3:
		var rope := strung(a, [all[k], 0], [all[k + 1], 0])
		rope.winds = false
		rope.long = 2.3
	all[0].launch(out, 12)
	var when := [0.0, 0.0, 0.0, 0.0]
	for k in 60 * 10:
		await physics_frame
		if k % 150 == 149 and when[0] == 0 and is_instance_valid(all[0]) and all[0].position.y > -1: # one kick in ten ends at the stone
			all[0].launch(out, 14)
		for i in 4:
			if when[i] == 0 and (not is_instance_valid(all[i]) or all[i].position.y < -2.5):
				when[i] = k / 60.0
	check(when.all(func(t: float) -> bool: return t > 0), "four enemies go over, one after another (%s)" % [when])

# The thing to try "A chain of enemies over the edge", as the player does that: `rope edge`, and V until the first enemy is gone.
func kicked(a, p) -> void:
	var over := []
	for n: int in [1, 1, 4, 4]: # twice at most: now and then the first enemy of the row gets hold of the parapet and stands again
		if over.size() > int(n == 4) and over[-1] >= 2:
			continue
		if over.size() > int(n == 4):
			over.pop_back()
		a.go_to_floor(n)
		a.timer = INF
		a.to_spawn = 0
		await frames(20)
		clear(a)
		a.alive = 50
		var said: String = a.hud.console.run("rope edge")
		var row := get_nodes_in_group("enemies")
		if row.size() < 4:
			check(false, "floor %d has no edge for a row (%s)" % [n, said])
			continue
		var out: Vector3 = (row[0].position - row[1].position).normalized()
		var gone := {}
		for k in 60 * 14:
			await physics_frame
			for i in 4:
				if not is_instance_valid(row[i]) or row[i].position.y < a.floor_y(n) - 2:
					gone[i] = true
			if k % 50 == 0 and is_instance_valid(row[0]) and not row[0].parts:
				p.position = row[0].position * Vector3(1, 0, 1) + Vector3.UP * a.floor_y(n) - out * 1.2 + out.cross(Vector3.UP) * 0.6
				aim(p, row[0].position + Vector3.UP * 1.1)
				Input.action_press("melee")
			elif k % 50 == 3:
				Input.action_release("melee")
			if gone.size() == 4:
				break
		over.append(gone.size())
	check(over.size() == 2 and over.max() == 4 and over.min() >= 2, "a kick or two, and the whole row goes over the edge (%s of 4)" % [over])

func by_hand(a, p) -> void:
	var one = dummy(a, p.position + Vector3(0, 0, -11))
	await frames(2)
	await taps(p, chest(one))
	await frames(15)
	Input.action_press("shoot")
	await frames(70)
	var far: float = one.position.distance_to(p.position)
	Input.action_release("shoot")
	await frames(3)
	check(far < 6.5 and a.ropes.held != null, "with the trigger held the enemy comes to the player (%.1f m)" % far)
	await tap_key("reload")
	await frames(4)
	check(a.ropes.held == null, "R lets go of the rope")

func tap_key(key: String) -> void:
	Input.action_press(key)
	await frames(2)
	Input.action_release(key)

func crate_on_rope(a, p) -> void:
	a.go_to_floor(2)
	a.timer = INF
	a.to_spawn = 0
	await frames(10)
	clear(a)
	a.alive = 50
	var up: float = a.floor_y(2)
	var spot := Vector2i(-1, -1)
	var beside := Vector2i.ZERO
	for at: Vector2i in a.map: # a crate with a free way on one side
		for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if spot.x < 0 and a.map[at] == "c" and range(1, 5).all(func(k: int) -> bool: return a.map.get(at + way * k, " ") == "."):
				spot = at
				beside = way
	check(spot.x >= 0, "floor 2 has a crate with room beside the crate")
	var way := Vector3(beside.x, 0, beside.y)
	var here: Vector3 = a.cell_center(spot.x, spot.y) + Vector3.UP * up
	var one = dummy(a, here + way * 7)
	one.ground = up
	p.position = here + way * 5 + way.cross(Vector3.UP) * 1.0
	await frames(3)
	var rope := strung(a, [one, 0], here + way * 1.0 + Vector3.UP * 0.7)
	rope.ends[1].crate = spot
	rope.winds = true
	var boxes := 0
	var furthest := 0.0
	for k in 90:
		await physics_frame
		for box in get_nodes_in_group("ballast"):
			boxes = 1
			furthest = maxf(furthest, box.position.distance_to(here))
	check(boxes == 1 and a.map[spot] == ".", "the rope pulls the crate out of the crate's place")
	check(furthest > 1.0, "and the crate slides to the enemy (%.1f m)" % furthest)
	check(rope.at[0].distance_to(rope.at[-1]) < 3.5, "the enemy and the crate meet (%.1f m)" % rope.at[0].distance_to(rope.at[-1]))

	# The crate breaks while the crate hangs on a rope
	rope.long = 3.0
	get_nodes_in_group("ballast")[0].breaks()
	await frames(5)
	check(rope.going and rope.ends[1].kind == "loose", "a crate that breaks lets go of the rope")
	a.map[spot] = "c"
	a.Ropes.Ballast.take(a, spot)
	await frames(2)
	# From high up the crate hangs at the height of heads, and swings into the crowd
	a.ropes.all.clear()
	var box: Node3D = get_nodes_in_group("ballast")[0]
	clear(a)
	a.alive = 50
	box.position = here + way * 3 + Vector3.UP * 0.7
	rope = strung(a, here + way * 3 + Vector3.UP * 4.2, here + way * 3 + Vector3.UP * 0.7)
	rope.winds = false
	rope.ends[1].kind = "fixed"
	a.ropes.on_ballast(rope, 1, box, Vector3.UP)
	a.ropes.ties(rope)
	await frames(120)
	check(rope.hung and box.position.y > up + 0.8 and box.position.y < up + 2.4, "a crate on a rope from above hangs in the air (%.1f m)" % (box.position.y - up))
	one = dummy(a, here + way * 5)
	one.ground = up
	p.position = here + way * 0.5
	aim(p, here + way * 6 + Vector3.UP * 1.6)
	var before: int = one.health
	a.ropes.yanks()
	await frames(50)
	check(not is_instance_valid(one) or one.health < before and (one.parts or one.getting_up > 0 or one.reeling > 0), "and knocks an enemy over (%d of %d)" % [one.health if is_instance_valid(one) else 0, before])

	# A brute at the other end is so heavy that only the crate flies
	a.ropes.all.clear()
	for left in get_nodes_in_group("ballast"):
		left.free()
	clear(a)
	a.alive = 50
	a.map[spot] = "c"
	one = dummy(a, here + way * 8, "brute")
	one.ground = up
	await frames(3)
	rope = strung(a, [one, 0], here + way * 1.0 + Vector3.UP * 0.7)
	rope.ends[1].crate = spot
	furthest = 0.0
	for k in 120:
		await physics_frame
		for left in get_nodes_in_group("ballast"):
			furthest = maxf(furthest, left.position.distance_to(here))
	check(furthest > 4 and get_node_count_in_group("ballast") == 1, "a crate flies to the brute and stays whole (%.1f m, %d)" % [furthest, get_node_count_in_group("ballast")])

# A brute runs, and drags the enemy that is tied to the brute.
func brutes(a, p) -> void:
	var big = dummy(a, p.position + Vector3(-6, 0, -6), "brute")
	var small = dummy(a, p.position + Vector3(-8, 0, -6))
	await frames(2)
	var rope := strung(a, [big, 0], [small, 0])
	for k in 80:
		await physics_frame
	check(is_instance_valid(big) and not big.parts, "the brute stays up")
	big.speed = 4.5
	var from: Vector3 = small.position
	var moved := 0.0
	for k in 60 * 4:
		await physics_frame
		if is_instance_valid(small):
			moved = maxf(moved, small.position.distance_to(from))
	check(moved > 2.5 or rope.going, "and drags the enemy along (%.1f m)" % moved)

# The player falls with the rope in the gun, hangs on the rope, and climbs up.
func lifelines(a, p) -> void:
	a.go_to_floor(4)
	a.timer = INF
	a.to_spawn = 0
	await frames(10)
	for climbs: bool in [true, false]:
		clear(a)
		a.alive = 50
		var there: Array = p.edge.nearest()
		var e: Dictionary = there[1]
		p.god = false
		p.health = 100
		p.position = there[0] - e.off * 3
		p.rotation.y = atan2(e.off.x, e.off.z)
		p.camera.rotation.x = -0.5
		await frames(20)
		p.weapon().ammo = 2
		await taps(p, there[0] - e.off * 6 + Vector3.UP * 0.02)
		await frames(20)
		check(a.ropes.held != null and a.ropes.held.ends[0].kind == "fixed", "the first end sticks in the floor (%s)" % who_is(a.ropes.held, 0))
		p.position = there[0]
		p.edge.ends()
		p.edge.goes(e, "blow")
		await frames(50)
		p.edge.scene = -1.0
		p.edge.grip = 0.0
		var hung := false
		for k in 200:
			await physics_frame
			hung = hung or a.ropes.line.mood == "hangs"
			if hung:
				break
		check(hung and p.edge.says() == "[SPACE] Climb up the rope", "the rope holds the player who falls (%s, %s)" % [a.ropes.line.mood, p.edge.says()])
		if climbs:
			await frames(20)
			await tap_key("jump")
			var back := 0.0
			for k in 60 * 8:
				await physics_frame
				if p.edge.how == "" and p.flight.how == "" and p.is_on_floor():
					back = k / 60.0
					break
			check(back > 0 and p.position.y > a.floor_y(4) - 0.5 and a.ropes.held == null, "Space brings the player up again (%.1f s)" % back)
			await frames(30)
		else:
			for k in 60 * 14:
				await physics_frame
				if a.ropes.held == null:
					break
			await frames(30)
			check(a.ropes.held == null and (p.edge.how == "falls" or p.last.how != ""), "without Space the rope gives way, and the fall goes on (%s %s)" % [p.edge.how, p.last.how])
			p.last.stops()

func hanged(a, p) -> void:
	var one = dummy(a, p.position + Vector3(0, 0, -7))
	one.max_health = 300
	one.health = 300
	await frames(2)
	var rope := strung(a, [one, 1], p.position + Vector3(0, 3.8, -7.5))
	var highest := 0.0
	var died := -1.0
	for k in 60 * 14:
		await physics_frame
		if not is_instance_valid(one):
			break
		highest = maxf(highest, one.position.y)
		if one.health <= 0 and died < 0:
			died = k / 60.0
		if k == 120 and one.parts:
			var head: Vector3 = one.pieces[1].mesh.global_position
			check(head.y > chest(one).y + 0.1 and chest(one).y > one.pieces[6].mesh.global_position.y and head.distance_to(chest(one)) < 0.8, "and the body hangs down from the neck")
	check(highest > 1.0, "a rope to a beam lifts the enemy off the floor (%.1f m)" % highest)
	check(died > 7 and died < 12, "and the noose strangles the enemy, slowly (%.1f s)" % died)

func with_fits(a, p) -> void:
	var pair := [dummy(a, p.position + Vector3(-2, 0, -8)), dummy(a, p.position + Vector3(2, 0, -8))]
	await frames(2)
	var rope := strung(a, [pair[0], 0], [pair[1], 0], 0, "fuse")
	var before: int = pair[0].health
	await frames(60)
	check(rope.burns > 0, "the fuse burns once the ends have met (%.2f)" % rope.burns)
	await frames(90)
	check(rope.going and (not is_instance_valid(pair[0]) or pair[0].health < before - 200), "and both ends blow up")
	clear(a)
	a.alive = 50
	a.player.guns.assign([a.Guns.make("hangman", 0, "gallows")])
	a.player.loadout.equip(0)
	await frames(10)
	check(p.smith.gauge() == ["WHEEL", 1.0, "G"], "the gallows wheel says the key (%s)" % [p.smith.gauge()])
	pair = [dummy(a, p.position + Vector3(-2, 0, -8)), dummy(a, p.position + Vector3(2, 0, -8))]
	await frames(2)
	rope = strung(a, [pair[0], 0], [pair[1], 0])
	await frames(60 * 4)
	check(not rope.winds, "the knot is done")
	before = pair[0].health
	p.smith.use(p.weapon())
	check(rope.winds and p.smith.gauge()[1] < 0.1, "G pulls the rope tight once more")
	await frames(60)
	check(not is_instance_valid(pair[0]) or pair[0].health < before, "and that hurts (%d of %d)" % [pair[0].health if is_instance_valid(pair[0]) else 0, before])
	clear(a) # the pair stands in the runner's way
	a.alive = 50
	a.ropes.all.clear()
	rope = strung(a, p.position + Vector3(-4, 0.9, -5), p.position + Vector3(4, 0.9, -5), 2)
	var runners := []
	for k in 3:
		var one = dummy(a, p.position + Vector3(k * 1.6 - 1.6, 0, -8), "runner")
		one.max_health = 200
		one.health = 200
		one.speed = 4.0
		runners.append(one)
	var cut := false
	for k in 300:
		await physics_frame
		cut = cut or runners.any(func(e) -> bool: return not is_instance_valid(e) or e.health <= 0)
	check(cut, "barbed rope cuts runners")

# A long fall into the rope tears off the head, or an arm.
func torn_off(a, p) -> void:
	var off := {1: 0, 9: 0}
	for part: int in off:
		for k in 8:
			var one = dummy(a, p.position + Vector3(0, 0, -7))
			await frames(2)
			var rope := strung(a, [one, part], p.position + Vector3(0, 6.2, -7.5))
			rope.winds = false
			rope.hung = true
			rope.long = 4.4
			one.limp()
			one.thrown = true
			for b in one.parts:
				b.position.y += 6.0
				b.linear_velocity = Vector3.ZERO
			await frames(80)
			if is_instance_valid(one) and one.pieces[part].has("gone"):
				off[part] += 1
				if rope.ends[0].kind != "loose" or part == 1 and one.health > 0:
					check(false, "the rope lets go of what came off, and nobody lives without a head (%s, %d)" % [rope.ends[0].kind, one.health])
			clear(a)
			a.alive = 50
			a.ropes.all.clear()
	check(off[1] >= 3 and off[9] >= 1 and off[9] < 8, "a long fall into the rope tears off heads and limbs, but not always (%s of 8)" % [off])

func cut_up(a, p) -> void:
	var rope := strung(a, p.position + Vector3(-3, 1.4, -2), p.position + Vector3(3, 1.4, -2))
	await frames(10)
	aim(p, p.position + Vector3(0, 1.4, -2))
	p.guns.assign([a.Guns.make("scythe")])
	p.loadout.equip(0)
	await frames(30)
	aim(p, p.position + Vector3(0, 1.4, -2))
	p.shots.shoot(p.weapon())
	await frames(20)
	check(rope.going and rope.cut_at >= 0, "the scythe cuts a rope")
	await frames(60 * 4)
	check(a.ropes.all.is_empty() and not a.ropes.lines.visible, "and the pieces are gone soon")

# An enemy tied to a warhead that lies about.
func warhead(a, p) -> void:
	a.hud.console.run("drop nuke")
	await frames(60)
	var bomb = get_nodes_in_group("warheads")
	check(bomb.size() == 1, "a warhead lies there")
	if not bomb:
		return
	var one = dummy(a, bomb[0].position + Vector3(6, 0.2, 0))
	one.position.y = 0
	await frames(2)
	var rope: RopeOf = a.ropes.add(a.Guns.make("hangman").stats)
	rope.ends[0].kind = "enemy"
	rope.ends[0].who = one
	rope.ends[0].piece = 0
	rope.ends[1].kind = "gun"
	a.ropes.on_thing(rope, 1, bomb[0], bomb[0].position, Vector3.FORWARD)
	rope.lay(rope.spot(0), rope.spot(1))
	var nearest := INF
	for k in 90:
		await physics_frame
		if is_instance_valid(bomb[0]) and is_instance_valid(one):
			nearest = minf(nearest, bomb[0].position.distance_to(one.position + Vector3.UP * 0.9))
	check(nearest < 1.6, "an enemy and a warhead on one rope meet (%.1f m)" % nearest)

# Six ropes with twelve enemies, from the first pull until everybody lies still.
func cost(a, p) -> void:
	for k in 6:
		var z: float = -5.0 - k * 1.6
		var pair := [dummy(a, p.position + Vector3(-3.5, 0, z)), dummy(a, p.position + Vector3(3.5, 0, z))]
		await frames(1)
		strung(a, [pair[0], 0], [pair[1], 0])
	a.ropes.set_physics_process(false)
	var times := []
	for k in 60 * 5:
		var began := Time.get_ticks_usec()
		a.ropes._physics_process(1 / 60.0)
		times.append(Time.get_ticks_usec() - began)
		await physics_frame
	a.ropes.set_physics_process(true)
	var all: int = times.reduce(func(sum: int, t: int) -> int: return sum + t, 0)
	times.sort()
	print("COST six ropes: %.2f ms a step on average, 99%% under %.2f ms, the longest %.2f ms" % [all / 1000.0 / times.size(), times[int(times.size() * 0.99)] / 1000.0, times[-1] / 1000.0])
	check(all / 1000.0 / times.size() < 3.0, "six ropes cost little")

func bosses_too(a, p) -> void:
	a.go_to_floor(6) # far from the middle of the world
	a.timer = INF
	a.to_spawn = 0
	await frames(10)
	for kind: String in ["boss", "hurler"]:
		clear(a)
		a.alive = 50
		a.spawn_enemy(kind)
		var b = get_nodes_in_group("enemies")[-1]
		b.rising = 0.0
		b.position = p.position + Vector3(0, 0, -7)
		b.speed = 0.0
		p.weapon().ammo = 2
		await frames(20)
		await taps(p, b.position + Vector3.UP * 2.0)
		await frames(12)
		check(b.health < b.max_health and a.ropes.held != null and a.ropes.held.ends[0].kind == "enemy", "a harpoon hurts and holds the %s" % kind)
		a.ropes.drops()
		await frames(5)

# What can come between: another floor, a KABOOM, the player's death, and an enemy that hangs outside as the last of the floor.
func trouble(a, p) -> void:
	var one = dummy(a, p.position + Vector3(0, 0, -8))
	await frames(2)
	await taps(p, chest(one))
	await frames(12)
	check(a.ropes.held != null, "a rope is in the gun")
	a.go_to_floor(2)
	a.timer = INF
	a.to_spawn = 0
	await frames(10)
	check(a.ropes.held == null and a.ropes.all.is_empty(), "another floor takes the rope away")
	clear(a)
	a.alive = 50
	var here: Vector3 = p.position
	one = dummy(a, here + p.basis.x * 2 - p.basis.z * 3)
	var two = dummy(a, here - p.basis.x * 2 - p.basis.z * 3)
	for e in [one, two]:
		e.ground = here.y
	await frames(2)
	strung(a, [one, 0], [two, 0])
	await frames(30)
	a.kaboom()
	await frames(60 * 9)
	check(a.ropes.all.is_empty(), "the KABOOM burns every rope (%d)" % a.ropes.all.size())

	# An enemy on a post near the edge goes over, hangs there, dies there, and the floor is over
	a.go_to_floor(1)
	a.timer = INF
	a.to_spawn = 0
	await frames(20)
	clear(a)
	a.alive = 0
	var place: Array = a.ropes.free_edge()
	check(not place.is_empty(), "floor 1 has an edge with room")
	p.position = place[0] - place[1] * 8
	p.fall.how = ""
	one = dummy(a, place[0] + place[1] * 1.9 + Vector3.UP * 0.6) # in the air right outside the parapet
	one.ground = 0.0
	one.health = 300
	one.max_health = 300
	await frames(2)
	var rope := strung(a, [one, 0], place[0] - place[1] * 1.5 + Vector3.UP * 0.4)
	rope.winds = false
	rope.long = 4.8
	one.limp()
	one.thrown = true
	var lowest := 0.0
	var lasted := 0.0
	a.timer = 1.0
	for k in 60 * 40:
		await physics_frame
		if is_instance_valid(one) and one.health > 0:
			lasted = k / 60.0
			lowest = minf(lowest, one.position.y)
		if a.next:
			break
	check(lowest < -0.8 and lowest > -5.5, "the rope holds an enemy outside (%.1f m under the floor)" % -lowest)
	check(lasted > 0.5 and lasted < 16, "and the enemy dies there (after %.1f s)" % lasted)
	check(a.next != null, "and the next floor comes")

	# The player dies with a rope in the gun
	a.go_to_floor(2)
	a.timer = INF
	a.to_spawn = 0
	await frames(10)
	clear(a)
	a.alive = 50
	one = dummy(a, p.position - p.basis.z * 5)
	one.ground = p.position.y
	p.weapon().ammo = 2
	await frames(2)
	await taps(p, chest(one))
	await frames(12)
	p.god = false
	p.health = 1
	p.safe = -1
	p.hurt(50, one.position)
	await frames(60 * 3)
	check(a.ropes.held == null, "a player who dies lets go of the rope")

# The floor breaks away with ropes on enemies and one rope in the gun (freefall.gd).
func in_free_fall(a, p) -> void:
	a.go_to_floor(3)
	a.timer = INF
	a.to_spawn = 0
	await frames(10)
	clear(a)
	a.alive = 50
	var here: Vector3 = p.position
	var pair := [dummy(a, here - p.basis.z * 4), dummy(a, here - p.basis.z * 4 + p.basis.x * 2)]
	for e in pair:
		e.ground = here.y
	await frames(2)
	strung(a, [pair[0], 0], [pair[1], 0])
	a.hud.console.run("freefall")
	for k in 60 * 12:
		await physics_frame
		if a.freefall.how == "falls":
			break
	var how: String = a.freefall.how
	await frames(30)
	p.weapon().ammo = 2
	await taps(p, p.camera.global_position - p.camera.global_basis.z * 5)
	await frames(60 * 3)
	check(how == "falls" and a.ropes.all.filter(func(r) -> bool: return not r.going).is_empty(), "no rope holds while everybody falls (%s, %d)" % [how, a.ropes.all.size()])
	for k in 60 * 40:
		await physics_frame
		if a.freefall.how == "":
			break
	check(a.freefall.how == "" and not p.edge.how, "and the fall ends as ever")

# What stays behind when something else has the player.
func left_over(a, p) -> void:
	var one = dummy(a, p.position + Vector3(0, 0, -11))
	await frames(2)
	await taps(p, chest(one))
	await frames(15)
	Input.action_press("shoot")
	await frames(30)
	check(a.ropes.is_hauling(), "the player pulls")
	p.fall.knocked(Vector3.RIGHT)
	await frames(8)
	check(not a.ropes.is_hauling(), "and pulls no longer once a blast has thrown the player down, with the trigger still held")
	Input.action_release("shoot")
	await frames(60 * 6)
	a.ropes.drops()
	# The first end is in the floor: a long press shoots the second end at once
	stand_at(a, p, Vector3(18, 0, 20))
	p.weapon().ammo = 2
	await frames(30)
	await taps(p, p.position + Vector3(0, 0.0, -4))
	await frames(20)
	check(a.ropes.held != null and a.ropes.held.ends[0].kind == "fixed", "one end is in the floor (%s)" % who_is(a.ropes.held, 0))
	aim(p, p.position + Vector3(2, 0.0, -5))
	Input.action_press("shoot")
	await frames(30)
	Input.action_release("shoot")
	check(a.ropes.held == null and a.ropes.all and a.ropes.all[-1].tied > 0, "a long press shoots the second end, because nobody can pull a wall")
	a.ropes.all.clear()
	# A parasite is too small for a rope
	clear(a)
	a.alive = 50
	var small = dummy(a, p.position + Vector3(0, 0, -5), "leech")
	await frames(2)
	var rope: RopeOf = a.ropes.add(p.weapon().stats)
	check(not a.ropes.bites(rope, 0, {collider = small, position = small.position}, Vector3.FORWARD) and rope.ends[0].kind != "enemy", "no rope holds a parasite")
	a.ropes.all.clear()
	# A friend's rope had the player, and then the game put the player on another floor
	a.go_to_floor(3)
	a.timer = INF
	await frames(10)
	clear(a)
	a.alive = 50
	a.ropes.line.mood = "hangs"
	a.ropes.line.by_friend = true
	var there: Array = p.edge.nearest()
	p.position = there[0]
	p.edge.goes(there[1], "blow")
	await frames(50)
	p.edge.scene = -1.0
	p.edge.grip = 0.0
	var held := false
	var falls := 0
	for k in 60 * 3:
		await physics_frame
		falls += int(p.edge.how == "falls")
		held = held or falls > 2 and a.ropes.line.mood != ""
	check(p.edge.how == "falls" and not held, "no rope of an earlier fall holds the player (%s)" % p.edge.how)
	p.last.stops()

# The floor hangs from the crane: an enemy tied to a chain of the crane, and the player falls with a rope in the gun.
func on_the_crane(a, p) -> void:
	a.go_to_floor(7)
	a.to_spawn = 0
	a.timer = INF
	a.alive = 1000
	a.crane.mood = "goes"
	a.crane.t = 9.6
	await frames(30)
	var c = a.crane
	var up: float = a.floor_y(7)
	check(c.is_out() and p.last.adrift(), "the floor hangs beside the tower")
	p.position = c.middle + a.level.position + Vector3.UP * 0.1
	var k: int = range(4).filter(func(i: int) -> bool: return c.chains[i].yours)[0]
	var ring: Vector3 = a.level.position + c.chains[k].at + c.chains[k].line.normalized() * 2.0
	var from: Vector3 = p.position + Vector3.UP * 1.6
	var hit: Dictionary = a.ray(from, from + (ring - from) * 1.2, a.AIR)
	check(not hit.is_empty(), "a ray meets the chain of the crane")
	var one = dummy(a, p.position.lerp(Vector3(ring.x, up, ring.z), 0.6))
	one.position.y = up
	one.ground = up
	await frames(3)
	if hit:
		var rope = a.ropes.strings([one, 0], hit, 0.0)
		await frames(120)
		check(not is_instance_valid(one) or rope.going or rope.at[0].distance_to(rope.at[-1]) < 6, "the knot pulls the enemy to the chain (%.1f m)" % rope.at[0].distance_to(rope.at[-1]))
		c.strain(k, 9.0, ring)
		await frames(60 * 8)
		check(c.chains[k].state != "holds" and rope.at[0].is_finite(), "the chain gives, with an enemy on the chain (%s)" % c.chains[k].state)
	await frames(60 * 8) # the winch heaves the corner up again
	a.ropes.all.clear()
	clear(a)
	a.alive = 1000
	var there: Array = p.edge.nearest()
	p.position = there[0]
	p.weapon().ammo = 2
	await taps(p, there[0] - there[1].off * 3 + Vector3.UP * 0.02)
	await frames(20)
	check(a.ropes.held != null and a.ropes.held.ends[0].kind == "fixed", "one end is in the floor of the crane (%s)" % who_is(a.ropes.held, 0))
	p.edge.goes(there[1], "blow")
	await frames(50)
	p.edge.scene = -1.0
	p.edge.grip = 0.0
	for i in 200:
		await physics_frame
		if a.ropes.line.mood == "hangs":
			break
	await frames(10)
	await tap_key("jump")
	for i in 60 * 8:
		await physics_frame
		if p.edge.how == "" and p.flight.how == "" and p.is_on_floor():
			break
	check(p.edge.how == "" and a.wave == 7 and a.crane == c and a.is_roof(p.position) and absf(p.position.y - up) < 1.5, "and the rope brings the player back up onto the floor of the crane (%s, %s)" % [p.edge.how, p.position])

func ends_well(a, p) -> void:
	for k in 8:
		strung(a, p.position + Vector3(-4, 0.5, -5 - k), p.position + Vector3(4, 0.5, -5 - k))
	await frames(4)
	check(a.ropes.all.filter(func(r) -> bool: return not r.going).size() <= 6, "at most six ropes hold")
	await frames(60 * 4)
	var began := Time.get_ticks_usec()
	for k in 60:
		a.ropes._physics_process(1 / 60.0)
	print("SLEEP %.3f ms a step for %d ropes" % [(Time.get_ticks_usec() - began) / 60000.0, a.ropes.all.size()])
	a.go_to_floor(2)
	await frames(5)
	check(a.ropes.all.is_empty(), "no rope comes along to another floor")
