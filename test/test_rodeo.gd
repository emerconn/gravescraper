extends "res://test/test_bosses.gd"
# "rodeo": the player rides the warhead down to the street (rodeo.gd): getting on, getting off again, steering, walls, the street, the photograph, and the won floor.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_rodeo.gd -- rodeo    With the name of a function at the end, only that function.

func rodeo(a, p) -> void:
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["offers", "off_again", "leaps", "steers", "wins", "ends_the_run"]:
		await call(part, a, p)

func tap(key: String, n := 2) -> void:
	Input.action_press(key)
	await frames(n)
	Input.action_release(key)

func bombs() -> Array:
	return get_nodes_in_group("warheads").filter(func(w): return not w.is_queued_for_deletion())

func on(p):
	return p.holds.on.rodeo if p.holds.has("rodeo") else null

func fresh(a, p) -> void:
	p.holds.drop("rodeo")
	for w in bombs():
		w.free()
	a.carriers.loose.clear()
	a.city.kaboom.since = 999.0
	a.city.kaboom.fire = 0.0
	a.awe = 0.0
	p.last.stops()
	p.fall.how = ""
	p.down = false
	p.health = 100
	p.god = false
	a.wave = 1
	stand_at(a, p, Vector3(18, 0, 3))
	await frames(4)

func offers(a, p) -> void:
	await fresh(a, p)
	a.carriers.lays("bomb", Transform3D(Basis(Vector3.BACK, PI / 2), p.position - p.basis.z * 1.3 + Vector3.UP * 0.5), Vector3.ZERO)
	await frames(30)
	check(p.grabs.what == "warhead", "in the middle of the roof F rolls the warhead (%s)" % p.grabs.what)
	await fresh(a, p)
	check(p.grabs.Rodeo.brings(p), "the console puts a warhead at the edge")
	await frames(30)
	check(p.grabs.what == "rodeo" and "Ride" in p.grabs.said()[0], "at the edge F rides the warhead (%s)" % [p.grabs.said()])
	await tap("use")
	check(on(p) != null and p.hands_full() and bombs()[0].mood == "ridden", "F takes the player up, and the gun is put away")
	await frames(60)
	check(on(p) and on(p).how == "tips" and on(p).says().begins_with("[SPACE]"), "the warhead hangs over the edge, and the tag says the way back")

func off_again(a, p) -> void:
	var stood: Vector3 = p.position
	await tap("jump")
	await frames(60)
	check(on(p) == null and p.grabbing.is_empty() and p.position.distance_to(stood) < 0.5, "SPACE takes the player back onto the roof")
	check(bombs().size() == 1 and bombs()[0].mood == "lies" and a.is_roof(bombs()[0].position) and p.health == 100, "and the warhead lies on the roof again")

func leaps(a, p) -> void:
	await fresh(a, p)
	p.grabs.Rodeo.brings(p)
	await frames(30)
	await tap("melee", 4)
	var offered := false
	for i in 60:
		await physics_frame
		if p.grabs.what == "rodeo" and not a.is_roof(bombs()[0].position):
			offered = true
			await tap("use")
			break
	check(offered and on(p) != null and on(p).how == "leaps", "a boot sends the warhead over, and F jumps after the warhead")
	await frames(60)
	check(on(p) and on(p).how == "dives" and on(p).eyes.distance_to(on(p).at) < 1.6, "and the player sits on top")

# Over the edge, and clear of the tower.
func dives(a, p):
	await fresh(a, p)
	p.grabs.Rodeo.brings(p)
	await frames(20)
	p.grabs.Rodeo.begins(p, bombs()[0])
	await until(func(): return on(p) and on(p).how == "dives" and on(p).t > 1.3, 6)
	return on(p)

func steers(a, p) -> void:
	var r = await dives(a, p)
	p.god = true # or the run is over at the wall
	var yaw: float = r.yaw
	var before: Vector3 = r.at
	p.rotate_y(0.8)
	await frames(60)
	check(on(p) == r and angle_difference(yaw, r.yaw) > 0.4 and r.at.distance_to(before) > 15, "the warhead turns to where the player looks (%.2f of 0.80, %.0f m/s)" % [angle_difference(yaw, r.yaw), r.fast])
	var fast: float = r.fast
	await tap("melee")
	await frames(20)
	check(r.fast > fast + 1.5 and p.health == 100, "a slap makes the warhead faster (%.0f to %.0f m/s)" % [fast, r.fast])
	# Along a wall, and straight into a wall
	r.towers = [[Vector3(40, 900, 200), r.at + Vector3(0, 0, 0) + (r.turn * Vector3.RIGHT * Vector3(1, 0, 1)).normalized() * 23, r.yaw]]
	r.close = r.towers
	r.t = 5.0
	p.rotation.y = r.yaw - 0.4
	var scrapes := 0
	for i in 45:
		r.steered = 1.0 # as with a hand on the mouse
		await physics_frame
		if on(p) and r.scraped > 0:
			scrapes += 1
	check(scrapes > 0 and on(p) == r and r.how == "dives", "the warhead scrapes along a wall, and flies on (%d steps)" % scrapes)
	r.towers = [[Vector3(400, 900, 40), r.at + r.nose() * Vector3(1, 0, 1) * 30, r.yaw]]
	r.close = r.towers
	for i in 60:
		r.steered = 1.0
		await physics_frame
	check(not on(p) or r.how == "white", "and straight into a wall the warhead goes off")
	await frames(120)

func wins(a, p) -> void:
	var r = await dives(a, p)
	p.god = true
	var low := INF
	var e = dummy(a, Vector3(18, 0, 14))
	a.alive = 1
	a.to_spawn = 5
	var kabooms: int = a.city.kaboom.count
	var photos: int = a.album.photos.size()
	var ended := false
	for i in 60 * 30:
		if not is_instance_valid(r) or r.how == "white":
			ended = true
			break
		low = r.at.y
		await physics_frame
	check(ended and low < a.City.STREET + 12, "a rider who does nothing gets all the way down to the street (%.0f m over the street)" % (low - a.City.STREET))
	check(a.city.kaboom.count == kabooms + 1, "with a KABOOM")
	check(a.album.photos.any(func(x): return x.what == "ride") and a.album.photos.size() >= photos, "and there is a photograph")
	await frames(120)
	check(on(p) == null and p.is_on_floor() and p.grabbing.is_empty() and p.health > 0, "a player who can't die wakes up by the stairs")
	check(await until(func(): return a.next != null, 60), "and the floor is cleared, though five were still to come")
	check(not is_instance_valid(e) or e.health <= 0, "nobody is left")

func ends_the_run(a, p) -> void:
	a.go_to_floor(3)
	await frames(200) # the floor before is taken apart, and with that floor whatever lay there
	clear(a)
	a.timer = INF
	a.city.kaboom.since = 999.0
	a.awe = 0.0
	p.god = false
	p.health = 100
	p.grabs.Rodeo.brings(p)
	await frames(20)
	a.to_spawn = 7
	var before: int = a.score
	p.grabs.Rodeo.begins(p, bombs()[0])
	check(on(p) != null, "on floor 3 the player rides again")
	var dead: bool = await until(func(): return a.over, 40)
	check(dead, "a player alone dies in the street")
	check(a.score == before + 700, "everybody who was still to come counts for the score (%d)" % (a.score - before))
	check(p.last.settled.has(3), "the floor counts as cleared")
	check(p.last.buried and load("res://game/epitaph.gd").death == 18, "and the headstone says how the player died")
