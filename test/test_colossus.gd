extends "res://test/test_fps.gd"
# The giant on the horizon: three visits, the hand on the floor, and how the giant ends.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_colossus.gd -- giant

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["giant"]:
			await visits()
		["palm"]:
			await palm()
		_: check(false, "pass giant or palm after --")
	await finish()

# Without waiting for every step: so many seconds of the giant's clock.
func passes(c, secs: float) -> void:
	for i in int(secs * 20):
		if c.t < 0:
			return
		c.step(1.0 / 20)
		if i % 40 == 0:
			await physics_frame

func visits() -> void:
	var a: Node3D = await new_game(true)
	var c = a.city.colossus
	var p = a.player
	a.tower_seed = 43
	for n in 60:
		var at: Array = range(4).map(func(k: int) -> int: return range(c.VISITS[k].floor, 40).filter(func(f: int) -> bool: return c.fits(n + 1, f, k))[0])
		if at[0] > 4 or at[3] > c.LAST or range(4).any(func(k: int) -> bool: return at[k] % 5 == 0):
			check(false, "tower %d has a fitting floor for every visit %s" % [n + 1, at])
	for which in 3:
		var n: int = c.calls(which)
		a.timer = INF
		p.god = false
		var health: int = p.health
		check(n >= c.VISITS[which].floor and c.t >= 0 and c.visit == which, "visit %d begins on floor %d" % [which + 1, n])
		var standing: Array = a.city.tops.map(func(o: Dictionary) -> float: return o.foot.y)
		var feet := [c.foot_at(0, 4.0), c.foot_at(0, 4.6)]
		check(feet[0].distance_to(feet[1]) < 0.01 or c.foot_at(1, 4.0).distance_to(c.foot_at(1, 4.6)) < 0.01, "one foot stands while the other foot goes")
		await passes(c, c.BLOCKS * c.PACE + 5.5)
		if c.VISITS[which].looks:
			var head: Vector3 = c.joints.head.global_position
			var looks: Vector3 = -c.joints.head.global_basis.z.normalized()
			check(looks.dot((a.city.middle + Vector3.UP * a.floor_y(n) - head).normalized()) > 0.9, "the giant stands still and looks at the player's floor")
			check(which < 2 or absf(head.y - a.floor_y(n) - 8) < 26, "and beside the tower the head is as high as the floor (%.0f and %.0f)" % [head.y, a.floor_y(n)])
			check(head.distance_to(a.city.middle * Vector3(1, 0, 1) + Vector3.UP * head.y) > 60, "but never in the floor")
		var step_was: int = c.dusts
		await passes(c, c.ends() - c.t + 0.5)
		var flat: int = range(standing.size()).filter(func(k: int) -> bool: return a.city.tops[k].foot.y < standing[k] - 5).size()
		check(c.dusts > step_was and c.t < 0 and c.joints.is_empty(), "and goes, and nothing of the giant stays")
		check(flat > 12, "%d towers are flat after visit %d" % [flat, which + 1])
		check(p.health == health, "nobody is hurt")
	check(not c.wants(), "no visit twice on one floor")
	a.free()

# On the floor of the hand, with the hand there at once.
func reaches(a) -> void:
	var c = a.city.colossus
	c.calls(3)
	a.timer = INF
	clear(a)
	c.t = c.BLOCKS * c.PACE + 3.0
	c.gaze = 1.0
	for i in 200:
		await physics_frame
		if is_instance_valid(c.hand):
			return
	check(false, "the hand comes on floor %d" % a.wave)

func gone(hand: int) -> bool:
	return not is_instance_id_valid(hand)

func until(what: Callable, secs: float) -> bool:
	for i in int(secs * 60):
		if what.call():
			return true
		await physics_frame
	return false

func palm() -> void:
	var a: Node3D = await new_game()
	var c = a.city.colossus
	var p = a.player
	a.tower_seed = 25
	await reaches(a)
	var hand = c.hand
	check(hand.site.out == c.SIDE, "the hand comes over the edge on the giant's side")
	check(await until(func() -> bool: return hand.act == "feels", 8), "the hand feels around")
	check(a.level.get_meta("wrecks", []).any(func(w: Array) -> bool: return w[0] == "gap"), "the parapet is broken")
	# A crowd under the hand is crushed, and one who stands aside isn't
	p.god = true
	var spot: Vector3 = hand.within(hand.spot(7, 0, 0))
	p.position = hand.spot(12, 12, 0.1)
	var crowd := []
	for k in 3:
		crowd.append(dummy(a, spot + Vector3(k - 1, 0, 0.5)))
	var aside = dummy(a, hand.spot(7, 11, 0))
	hand.picks("hears", spot)
	hand.t = 1.2
	check(await until(func() -> bool: return hand.act == "takes", 3), "the hand snaps shut")
	await frames(30)
	check(crowd.all(func(e: Variant) -> bool: return not is_instance_valid(e) or e.health <= 0), "and crushes who stands under the hand")
	check(is_instance_valid(aside) and aside.health > 0, "and nobody else")
	# The player is taken, squeezed and let go again
	clear(a)
	p.god = false
	p.health = p.max_health
	p.position = spot + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	p.dodged = 9.0
	hand.picks("hears", spot)
	hand.t = 1.4
	check(await until(func() -> bool: return hand.has_you, 2), "a player who stays under the hand is taken")
	await frames(90)
	check(p.position.y > a.floor_y(a.wave) + 2.5 and p.health < p.max_health, "lifted and squeezed (%.1f m, %d)" % [p.position.y - a.floor_y(a.wave), p.health])
	var health: int = p.health
	hand.hurts(1, 0.4)
	await frames(10)
	check(not hand.has_you and not p.holds.has("fist"), "a hurt hand lets go")
	await until(func() -> bool: return p.is_on_floor(), 4)
	check(p.is_on_floor() and p.health > 0 and p.health >= health - 30, "and the player is back on the floor")
	# Shots at the fingers
	p.god = true
	hand.picks("feels", hand.spot(8, 0, 0))
	await frames(60)
	var finger: Vector3 = hand.shapes[9][0].global_position
	var had: float = hand.taken()
	a.worm.shot(hand.shapes[9][0], finger, 200, Vector3.FORWARD)
	check(hand.taken() > had, "a shot hurts the finger")
	a.blast(hand.shapes[12][0].global_position, 3.0, 200)
	check(hand.taken() > had + 0.02, "and so does an explosion")
	for n in 3:
		hand.hurts(n, 1.0)
		await frames(20)
	check(hand.beaten_off and hand.off.count(true) == 3, "three fingers are off")
	check(await until(gone.bind(hand.get_instance_id()), 12), "the hand goes")
	check(c.falls >= 0, "and the giant falls")
	check(await until(func() -> bool: return c.falls >= 99, 20), "against the skyscraper")
	var head: Vector3 = c.joints.head.global_position
	check(head.y > a.City.Clouds.LEVEL + 15 and head.x > 200, "where the dead giant stays, over the clouds %s" % head)
	check(not c.wants() and a.city.tops.any(func(o: Dictionary) -> bool: return absf(o.at.x - head.x) < 60 and absf(o.at.z - a.city.middle.z) < 5 and o.foot.y > 150), "and something holds the giant up")
	# On other floors the hand gives up when the floor is over
	await reaches(a)
	hand = c.hand
	await until(func() -> bool: return hand.act == "feels", 8)
	a.alive = 0
	a.to_spawn = 0
	over_at_once(a)
	check(await until(gone.bind(hand.get_instance_id()), 15), "the hand goes when the floor is over")
	check(c.falls < 0 and c.visit == 3 and a.next != null, "and comes again another time, and the next floor didn't wait")
	a.free()
