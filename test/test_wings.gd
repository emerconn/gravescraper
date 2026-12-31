extends "res://test/test_fps.gd"
# A dead gargoyle's wings on the player's back (wings.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_wings.gd -- glides    With the name of a function after `glides`, only that function.

const Wings := preload("res://game/wings.gd")
const Nails := preload("res://game/nails.gd")

func _initialize() -> void:
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["falling", "donning", "gliding", "more_beats", "speed_into_height", "over_the_street", "to_the_window", "down_to_the_street", "out_of_a_fall", "down_a_shaft", "diving", "gusting", "on_top", "rotting", "between", "wild"]:
		var a: Node3D = await new_game(part not in ["wild", "between", "on_top", "down_a_shaft"])
		Nails.tries = true
		Nails.real = false
		Nails.open.clear()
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
	for key: String in ["use", "jump", "dodge", "forward", "back", "left", "right", "melee"]:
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
	await frames(45)
	var high: float = p.position.y
	p.wings.beat = 9.0
	await tap("jump")
	await frames(10)
	check(p.velocity.y < 0 and p.position.y < high, "without the dead tree a second tap of SPACE lifts nobody (%.1f m/s)" % p.velocity.y)
	await tap("dodge")
	check(not p.wings.open and p.wings.stoop < 0, "C folds the wings")
	await frames(240)
	check(p.is_on_floor() and p.position.y < 0.3, "and the player comes down")

func more_beats(a, p) -> void:
	await given(a, p)
	for many: int in [1, 2]:
		Nails.open.assign(["flap", "flap2"].slice(0, many))
		stand_at(a, p, Vector3(18, 0, 14))
		await frames(20)
		await up_there(p)
		for k in many + 1:
			while p.velocity.y > -1.0:
				await physics_frame
			var from: float = p.position.y
			var most := 0.0
			await tap("jump")
			for i in 40:
				await physics_frame
				most = maxf(most, p.position.y - from)
			check(most > 2.0 if k < many else most < 0.2, "%d more, beat %d: %.1f m up" % [many, k + 1, most])
			check(p.position.y < Wings.HIGH + 0.6, "never up into the clouds (%.1f m)" % p.position.y)
		var i := 0
		while not p.is_on_floor() and i < 900:
			i += 1
			await physics_frame
		await frames(60)
		check(p.wings.left() == many and not p.wings.flew, "with the boots on the floor every beat is there again")

func speed_into_height(a, p) -> void:
	await given(a, p)
	await up_there(p)
	await frames(30)
	p.position = Vector3(18, 6, 24)
	p.velocity = Vector3.ZERO
	look_along(p, Vector3.FORWARD, 0.6)
	p.wings.swoops = 0.0
	Input.action_press("forward")
	await frames(24)
	var low: float = p.position.y
	p.camera.rotation.x = 0.5
	var most := low
	for i in 60:
		await physics_frame
		most = maxf(most, p.position.y)
	check(low < 5.6 and most > low + 0.3 and most < 6.0, "down for speed and up again, and never as high as before (%.1f, %.1f m)" % [low, most])

# Steps until the player is somewhere else, and the longest way that the player's eyes went in one step.
func follows(a, p, most: int, each: Callable) -> Array:
	var was: Vector3 = p.camera.global_position
	var longest := 0.0
	var wave: int = a.wave
	for i in most:
		each.call(i)
		await physics_frame
		if a.over or a.wave != wave or p.fall.lids < 0.1:
			return [i, longest]
		var now: Vector3 = p.camera.global_position
		longest = maxf(longest, now.distance_to(was))
		was = now
	return [most, longest]

func off_the_roof(a, p) -> Array:
	var rim := an_edge(a)
	p.position = rim[0] - rim[1] * 3
	look_along(p, rim[1])
	await frames(10)
	await up_there(p)
	Input.action_press("forward")
	return rim

func over_the_street(a, p) -> void:
	await given(a, p)
	for many: int in [0, 1]:
		Nails.open.assign(["flap"].slice(0, many))
		stand_at(a, p, Vector3(18, 0, 18))
		p.god = true
		var rim: Array = await off_the_roof(a, p)
		var far := 0.0
		var low := 9.0
		for k in [62, 130][many]:
			await physics_frame
			far = maxf(far, (p.position - rim[0]).dot(rim[1]))
		check(p.wings.open and far > [3, 11][many], "the player glides out over the street (%.1f m)" % far)
		look_along(p, -rim[1])
		var i := 0
		while i < 400 and (p.position - rim[0]).dot(rim[1]) > -3 and p.edge.how == "":
			i += 1
			await physics_frame
			low = minf(low, p.position.y)
			if many and i == 12:
				await tap("jump")
			p.camera.rotation.x = 0.4 if p.position.y < 1.0 else -0.2
		Input.action_release("forward")
		if p.wings.open:
			await tap("dodge")
		await frames(120)
		check(p.edge.how == "hangs" or a.is_roof(p.position) and absf(p.position.y) < 0.5, "and is back, %s (lowest %.1f m, %s %s)" % [["without the dead tree", "with one more beat"][many], low, p.edge.how, p.position])
		if p.edge.how:
			p.edge.ends()
	stand_at(a, p, Vector3(18, 0, 18))
	await frames(30)
	# Folded out there the player falls as ever
	Nails.open.clear()
	await off_the_roof(a, p)
	await frames(80)
	Input.action_release("forward")
	p.god = false
	await tap("dodge")
	var i := 0
	while p.edge.how != "falls" and i < 300:
		i += 1
		await physics_frame
	check(p.edge.how == "falls", "folded out there, the player falls past the tower (%s)" % p.edge.how)

# Over the edge on wings, a turn, and in through a lit window: that is the floor below, and never the roof again.
func to_the_window(a, p) -> void:
	for n: int in [3, 5, 8]:
		p.fall.how = "" # up again after the last window
		p.last.fallen = 0
		a.go_to_floor(n)
		a.timer = INF
		a.alive = 1
		await frames(20)
		clear(a)
		a.alive = 1
		await given(a, p)
		p.god = false
		p.health = p.max_health
		var rim: Array = await off_the_roof(a, p)
		var out: Array = await follows(a, p, 60 * 20, func(i: int) -> void:
			if i == 170:
				look_along(p, -rim[1]))
		check(a.wave == n - 1 or p.last.enters, "floor %d: the player flies in through a window (%s, %s, %.1f s)" % [n, p.edge.how, p.last.how, out[0] / 60.0])
		check(out[1] < 0.8, "without a jump on the way (%.2f m in one step)" % out[1])
		Input.action_release("forward")
		await frames(90)
		check(a.wave == n - 1 and p.edge.how == "" and p.is_on_floor() and p.health < p.max_health and not a.over, "and is on the floor below, hurt as after any fall (floor %d, %d health)" % [a.wave, p.health])
		check(not p.wings.flew and p.wings.walls.is_empty(), "and the flight is over")
		p.last.stops()

# Away from the tower, further and further: the air falls, a storm stands against the player, and the street is the end.
func down_to_the_street(a, p) -> void:
	await given(a, p)
	p.god = false
	await off_the_roof(a, p)
	var far := [0.0, 0.0]
	var out: Array = await follows(a, p, 60 * 60, func(_i: int) -> void:
		far[0] = maxf(far[0], p.wings.from_tower().length() if p.wings.open else 0.0)
		far[1] = minf(far[1], p.velocity.y))
	check(a.over and p.health == 0, "far from the tower and too low, the player dies in the street (%.1f s)" % (out[0] / 60.0))
	check(out[1] < 0.8, "without a jump on the way (%.2f m in one step)" % out[1])
	check(far[0] > 20 and far[0] < 40 and far[1] < -7, "the storm holds the player %.0f m from the tower, and the air falls (%.1f m/s)" % far)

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
	await frames(40)
	check(p.velocity.y > -6, "and the wings brake the fall (%.1f m/s)" % p.velocity.y)
	Nails.open.assign(["flap", "flap2"])
	look_along(p, -rim[1])
	var low: float = p.position.y
	await tap("jump")
	await frames(25)
	check(p.position.y > low + 1.5, "with more beats from the dead tree the player rises again (%.1f m)" % (p.position.y - low))

# Wings in the shaft of a derrick: no wall with windows is in there, and the player falls down the shaft as ever.
func down_a_shaft(a, p) -> void:
	a.tower_seed = range(1, 99).filter(func(t: int) -> bool: return a.Floors.usual_plan(t, 3) in a.Rig.DERRICKS)[0]
	a.go_to_floor(3)
	a.timer = INF
	a.alive = 1
	await frames(20)
	var wells: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.rig != null and a.rig.is_well(c))
	check(not wells.is_empty(), "tower %d has a derrick on floor 3 (%d cells)" % [a.tower_seed, wells.size()])
	if wells.is_empty():
		return
	await given(a, p)
	p.god = false
	p.position = a.cell_center(wells[0].x, wells[0].y) + Vector3.UP * (a.level.position.y + 1.0)
	p.velocity = Vector3.ZERO
	p.in_air = 1.0
	p.flight.begins("leaps")
	p.wings.opens()
	p.velocity = Vector3.DOWN
	var walls := [0]
	var out: Array = await follows(a, p, 60 * 12, func(_i: int) -> void: walls[0] = maxi(walls[0], p.wings.walls.size()))
	check(walls[0] == 0 and out[1] < 1.0 and (a.over or a.wave == 2 or p.last.how == "falls"), "the wings don't save the player in a shaft (%d walls, %.2f m in one step, floor %d, %s, %s)" % [walls[0], out[1], a.wave, p.last.how, p.position])

func diving(a, p) -> void:
	await given(a, p)
	Nails.open.assign(["flap", "dive"])
	p.god = false
	p.health = p.max_health
	var crate: Vector2i = a.cell_of(Vector3(18, 0, 14))
	var all := range(5).map(func(k: int): return dummy(a, Vector3(16 + k * 1.1, 0, 15.5)))
	look_along(p, Vector3.FORWARD, 1.4)
	await up_there(p)
	while p.velocity.y > 0:
		await physics_frame
	await tap("jump")
	while p.velocity.y > 0:
		await physics_frame
	var high: float = p.position.y
	var from: float = p.velocity.y
	await tap("dodge")
	check(p.wings.stoop >= 0 and not p.wings.open, "C tucks the wings in")
	var fastest := 0.0
	var i := 0
	while p.wings.stoop >= 0 and i < 200:
		i += 1
		fastest = minf(fastest, p.velocity.y)
		await physics_frame
	check(i < 60 and fastest < -15, "from %.1f m up the player goes down at %.0f m/s" % [high, -fastest])
	await frames(12)
	check(p.health == p.max_health and p.is_on_floor(), "and takes no harm")
	check(all.filter(func(e: Variant) -> bool: return is_instance_valid(e) and not e.parts and e.health >= e.max_health).is_empty(), "every enemy near flies")
	await frames(60)
	check(not p.wings.flew and p.wings.worn() and crate != Vector2i.ZERO, "and the wings are still on the back")
	# Over the edge a dive is the player's own risk
	stand_at(a, p, Vector3(18, 0, 18))
	var rim: Array = await off_the_roof(a, p)
	await frames(75)
	Input.action_release("forward")
	await tap("dodge")
	i = 0
	while p.edge.how != "falls" and i < 200:
		i += 1
		await physics_frame
	check(p.edge.how == "falls" and p.last.speed.y < -10, "past the edge the dive goes on down (%s)" % p.edge.how)
	check(rim.size() > 0 and p.camera.global_position.y < 0, "and no hand catches the edge")

func gusting(a, p) -> void:
	await given(a, p)
	var rim := an_edge(a)
	p.position = rim[0] - rim[1] * 3.5
	look_along(p, rim[1])
	await frames(5)
	var before: float = p.wings.tired
	Input.action_press("melee")
	await frames(30)
	Input.action_release("melee")
	check(p.wings.tired <= 0 and before <= 0, "without the dead tree V is only a blow")
	Nails.open.assign(["flap", "dive", "gust"])
	await frames(60)
	var all := [dummy(a, p.position + rim[1] * 1.8), dummy(a, p.position - rim[1] * 3), dummy(a, p.position + rim[1].cross(Vector3.UP) * 4), dummy(a, p.position + rim[1] * 1.8 + rim[1].cross(Vector3.UP) * 1.2)]
	var was: Array = all.map(func(e) -> Vector3: return e.position)
	Input.action_press("melee")
	await frames(24)
	Input.action_release("melee")
	check(p.wings.tired > 5 and p.wings.beat >= -0.2, "V kept down is a gust")
	await frames(24)
	check(all.all(func(e: Variant) -> bool: return not is_instance_valid(e) or e.parts or e.thrown), "every enemy near is off the feet")
	var hangs: float = p.wings.spread
	Input.action_press("melee")
	await frames(24)
	Input.action_release("melee")
	check(p.wings.tired < Wings.GUST.rests - 0.6, "not again before the wings are rested")
	await frames(70)
	check(p.wings.spread > 0.8 and p.wings.spread < 0.9 and hangs > 0, "and meanwhile the wings hang down beside the view (%.2f)" % p.wings.spread)
	var flew := range(4).filter(func(k: int) -> bool: return not is_instance_valid(all[k]) or all[k].position.distance_to(was[k]) > 2.5).size()
	check(flew >= 3, "and flies some metres, but for an enemy who meets another enemy on the way (%d of 4)" % flew)
	check(not is_instance_valid(all[0]) or not a.is_roof(all[0].position) or not is_instance_valid(all[3]) or not a.is_roof(all[3].position), "and at the edge over the edge")
	await frames(60 * 6)
	check(p.wings.tired <= 0 and p.wings.spread < 0.1, "then the wings go back behind the player")

# On top of a container on the user's refinery floor, and of walls and crates of other floors: the boots stay, and the next flight begins there.
func on_top(a, p) -> void:
	for of: Array in [[564421, 19], [1, 3], [1, 8]]:
		a.tower_seed = of[0]
		a.go_to_floor(of[1])
		a.timer = INF
		a.alive = 1
		await frames(30)
		clear(a)
		a.alive = 1
		var where := "floor %d of tower %d" % [of[1], of[0]]
		var tops: Array = []
		for c: Vector2i in a.map: # a block with nothing over the block
			var at: Vector3 = a.cell_center(c.x, c.y) + Vector3.UP * a.level.position.y
			if a.map[c] == "#" and not a.ray(at + Vector3.UP * 12, at + Vector3.UP * 4.2, a.SOLID | a.ROOF) and a.ray(at + Vector3.UP * 4.2, at + Vector3.UP * 3.5, a.SOLID):
				tops.append(at)
		if tops.is_empty():
			check(false, "%s has a wall in the open" % where)
			continue
		var top: Vector3 = tops[tops.size() / 2]
		await given(a, p)
		Nails.open.assign(["flap", "dive"])
		for dives: bool in [false, true]:
			var below = dummy(a, a.level.position + Vector3(0, 0.1, 0) + (p.flight.nearest_floor() - a.level.position)) if dives else null
			p.position = top + Vector3.UP * 7
			p.velocity = Vector3.ZERO
			p.camera.rotation.x = -1.5
			p.in_air = 1.0
			p.flight.begins("leaps")
			p.wings.opens()
			p.velocity = Vector3.ZERO
			if dives:
				p.flight.level = a.level
				below.position = p.flight.nearest_floor()
				await tap("dodge")
			var i := 0
			while p.flight.how and i < 500:
				i += 1
				await physics_frame
			await frames(70)
			check(p.is_on_floor() and absf(p.position.y - a.level.position.y - 4.0) < 0.2 and p.flight.how == "" and not p.wings.open, "%s: %s, the player stands on top (%.1f m, %s)" % [where, "after a dive" if dives else "on wings", p.position.y - a.level.position.y, p.flight.how])
			if dives:
				check(not is_instance_valid(below) or below.health < below.max_health or below.parts, "and the blow reaches the enemy below")
		var from: Vector3 = p.position
		p.rotation.y = 0.0
		Input.action_press("forward")
		await frames(12)
		Input.action_release("forward")
		check(p.position.distance_to(from) > 0.3 and p.holds.can_you(p.Holds.SHOOT) and p.holds.can_you(p.Holds.MOVE), "and walks and shoots up there")
		p.position = from
		p.velocity = Vector3.ZERO
		await frames(10)
		await up_there(p)
		check(p.wings.open and p.position.y > from.y + 0.5, "and takes off again")
		await tap("dodge")
		await frames(150)
		p.flight.let_go()
		p.flight.ends()
		p.position = from + Vector3.UP * 0.05
		p.velocity = Vector3.ZERO
		await frames(30)
		over_at_once(a)
		await frames(60 * 8)
		check(p.is_on_floor() and p.position.y < a.level.position.y + 3.5 and p.edge.how == "" or not a.next, "the next floor comes down, and the player has jumped down in time, to the floor or to a walkway (%.1f m)" % (p.position.y - a.level.position.y))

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
	var torn := get_nodes_in_group("torn_wings")
	check(torn.size() == 2 and "WINGS ARE GONE" in a.hud.banner, "two loose wings fall, and the player is told (%d, %s)" % [torn.size(), a.hud.banner.replace("\n", " ")])
	await frames(120)
	check(p.is_on_floor() and p.flight.how == "" and lying().is_empty(), "and the player comes down")
	check(torn.all(func(b: Variant) -> bool: return is_instance_valid(b) and absf(b.position.y) < 0.8 and b.linear_velocity.length() < 1.0), "and both wings lie on the floor %s" % [torn.map(func(b: Variant) -> Vector3: return b.position)])
	check(not p.wings.can_open() and p.wings.says() == "", "and nothing opens any more")
	for b in torn:
		b.free()
	# Over the street: the wings give out, and the player falls from there like in any fall
	await given(a, p)
	p.god = false
	await off_the_roof(a, p)
	await frames(100)
	p.wings.life = 0.05
	p.wings.hit() # the last of the skin goes with a blow, and not with time
	var seen := [0, false]
	var out: Array = await follows(a, p, 400, func(_i: int) -> void:
		seen[0] = maxi(seen[0], get_nodes_in_group("torn_wings").size())
		seen[1] = seen[1] or p.edge.how == "falls")
	check(seen[0] == 2 and seen[1] and out[1] < 0.8 and a.over, "torn off over the street, the wings and the player fall, and floor 1 has no window (%s, %.2f m in one step, %s)" % [seen, out[1], p.camera.global_position])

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
	Nails.open.assign(["flap", "flap2", "dive", "gust"])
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
					p.wings.flaps() if p.wings.open else null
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
