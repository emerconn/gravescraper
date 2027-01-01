extends "res://test/test_fps.gd"
# The shape of a fight: tides, the last enemy, the bell, and the zombies who wait over the stairs. scripts/test.sh runs each part as a suite:
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_rush.gd -- rush

func _initialize() -> void:
	match OS.get_cmdline_user_args()[0]:
		"hang":
			await at_the_edge()
		"rush":
			await tides()
		"lies":
			await at_the_edge()
			await where_you_go()
			await lies()
		"ends":
			await in_the_middle()
			await last_zombies()
		"turns":
			await one_at_a_time()
			await not_for_ever()
			await quiet_ends()
			await reward()
			await on_the_crane()
		"bell":
			await where_bells_hang()
			await bells()
			await overhead()
		"buried":
			await rooted()
	await finish()

func alive_zombies(all := false) -> Array:
	return get_nodes_in_group("enemies").filter(func(e): return e.health > 0 and not e.is_queued_for_deletion() and (all or e.rising <= 0))

# Goes to a floor where nobody has come yet.
func begin(a, n: int) -> void:
	clear(a)
	a.to_spawn = 0
	if n > 1 or a.wave > 0:
		a.go_to_floor(n)
	else:
		a.alive = 0
		a.wave = 0
		a.timer = 0.0
	await frames(2)

# Fights a floor by killing the nearest enemy every so often, and writes down what happened.
func fight(a, every: float, secs := 200.0) -> Dictionary:
	var R = a.rush
	var seen := {moods = [], came = {}, most = 0, sides = [], sizes = [], early = 0, breaths = 0, stood = [], out = [], last = "", took = 0.0, carried = [], known = []}
	var next := 0.0
	var left: int = a.to_spawn
	var alone := 0.0
	for i in int(secs * 60):
		if a.next:
			break
		await physics_frame
		seen.took += 1 / 60.0
		seen.most = maxi(seen.most, a.alive)
		for e in get_nodes_in_group("enemies"):
			if e.brings and e not in seen.known:
				seen.known.append(e)
				seen.carried.append(R.mood)
		if not seen.moods or seen.moods[-1] != R.mood:
			seen.moods.append(R.mood)
			if R.mood == "breath":
				seen.sides.append(R.side.dot((-a.player.camera.global_basis.z * Vector3(1, 0, 1)).normalized()))
				seen.sizes.append(R.left_in + R.climbers.size())
				left = a.to_spawn + R.climbers.size()
		if R.mood == "breath": # the first of the tide hang at the edge already (`sends_up`)
			seen.early += left - a.to_spawn - R.climbers.size()
			left = a.to_spawn + R.climbers.size()
			if R.t > R.breath - 0.1 and seen.out.size() < R.tide + 1:
				var there: Array = R.lamps.filter(func(l): return R.lies_there(l.at))
				seen.out.append([there.size(), there.filter(func(l): return burns(l)).size(), R.lamps.filter(func(l): return not R.lies_there(l.at) and burns(l)).size()])
				seen.stood.append_array(alive_zombies().filter(func(e): return e.kind in ["walker", "runner"] and not e.parts and e.getting_up <= 0 and e.reeling <= 0).map(func(e): return Vector2(e.velocity.x, e.velocity.z).length()))
		if is_instance_valid(R.last_one) and R.last_one.health > 0 and (R.last_one.final or R.last_one.kind not in R.PLAIN):
			seen.last = R.last_one.kind
		next -= 1 / 60.0
		if a.alive == 1 and a.to_spawn == 0 and not seen.last and alone < 15: # no player is quicker than the last enemy's moment
			alone += 1 / 60.0
			continue
		if next <= 0 and R.mood != "breath":
			var all := alive_zombies()
			all.sort_custom(func(x, y): return x.position.distance_to(a.player.position) < y.position.distance_to(a.player.position))
			if all and all[0].position.distance_to(a.player.position) < 16 or all and seen.took > 90:
				a.slay(all[0])
				next = every
	return seen

func burns(l: Dictionary) -> bool:
	return (l.inside.light if l.has("inside") else l.light).light_energy > 0.5

func tides() -> void:
	var a: Node3D = await new_game()
	var R = a.rush
	a.player.god = true
	for of: Array in [[1, 1], [1, 2], [2, 3], [2, 8], [1, 16]]:
		a.tower_seed = of[0]
		a.Floors.made.clear()
		a.Floors.picked.clear()
		await begin(a, of[1])
		a.freefall.done = true # the floor stays whole, or the last tide never comes
		var n: int = a.wave
		var many: int = a.to_spawn + a.alive
		check(many >= maxi(4 + n * 3, 13 + n), "floor %d of tower %d has as many as ever (%d)" % [n, of[0], many])
		var s := await fight(a, 0.5)
		check(a.next != null and s.moods[0] == "calm" and s.moods.has("end"), "floor %d: the floor ends (%d s, %s)" % [n, s.took, s.moods])
		var want := 2 if n < 4 else 3 if n < 10 else 4
		check(s.sizes.size() == want and s.sizes[0] >= R.FEW and range(1, want).all(func(k: int) -> bool: return s.sizes[k] >= s.sizes[k - 1]) and s.sizes[-1] > s.sizes[0], "floor %d: %d tides, each bigger than the one before %s" % [n, want, s.sizes])
		check(s.early == 0 and s.most <= a.CROWD + 4, "floor %d: no enemy comes while the floor breathes in, and never too many (%d at once)" % [n, s.most]) # a flock counts as one
		check(s.carried.size() == int(a.carriers.brings(n) != "") and s.carried.all(func(m: String) -> bool: return m in ["tide", "bell"]), "floor %d: a zombie who wears something the player wants comes with a tide %s" % [n, s.carried])
		check(s.sides.all(func(d: float) -> bool: return d > -0.3), "floor %d: never from behind %s" % [n, s.sides])
		check(s.out.all(func(o: Array) -> bool: return o[1] <= maxi(o[0] / 5, 1)) and s.out.any(func(o: Array) -> bool: return o[0] > 0), "floor %d: the lamps on that side are out by then %s" % [n, s.out])
		check(s.stood.filter(func(v: float) -> bool: return v >= 0.7).size() < 2, "floor %d: and everybody stands still %s" % [n, s.stood])
		await frames(60 * 5)
		check(R.lamps.all(func(l): return not l.out) and R.dusk == 0 and R.hush == 0, "floor %d: then there's light again" % n)
	# A floor with a goal: enemies never stop coming, and everything the player does there brings a tide
	a.tower_seed = 1
	a.Floors.made.clear()
	await begin(a, 4)
	await frames(60 * 8)
	check(R.mood == "stream" and a.alive > 1 and R.bell == null, "on a floor with a goal enemies come one after another (%d), and there's no bell" % a.alive)
	for i in a.goal.PULLS:
		a.goal.pull(0)
	var before: int = a.alive
	var top := 0
	var breathed := false
	for i in 60 * 14:
		await physics_frame
		breathed = breathed or R.mood == "breath"
		top = maxi(top, a.alive)
	check(breathed and top >= 7 and top <= 14, "a generator that runs brings a tide, but not on top of everybody else (%d, then %d)" % [before, top])
	for k in range(1, 3):
		for i in a.goal.PULLS:
			a.goal.pull(k)
	for i in 60 * 30:
		await physics_frame
		if i % 60 == 0 and is_instance_valid(R.last_one) and R.last_one.health > 0 and R.last_one.swallows <= 0:
			a.slay(R.last_one)
		if a.next:
			break
	check(a.next != null and not R.dark, "and the floor ends as always")
	for of: Array in [["", 12, "drill"], ["", 17, "marked"]]:
		a.tower_seed = a_tower(a, of[2], of[1])
		a.Floors.made.clear()
		await begin(a, of[1])
		var g = a.goal
		var breaths := 0
		var most := 0
		var was := ""
		var kept: Vector3 = a.player.position
		for i in 60 * 110:
			if g.kind == "drill":
				a.player.position = g.to_global(g.spots[0]) + Vector3(1.6, 0.1, 0)
				a.player.velocity = Vector3.ZERO
			await physics_frame
			breaths += int(R.mood == "breath" and was != "breath")
			was = R.mood
			if i % 60 == 0 and i > 60 * 12:
				for e in alive_zombies():
					if e.tag in g.marks or R.mood == "tide" and randf() < 0.4:
						a.slay(e)
			most = maxi(most, R.crowd)
			if g.done:
				break
		a.player.position = kept
		check(g.kind == of[2] and breaths >= (2 if of[2] == "drill" else 3) and most >= 8, "%s: every step of the goal brings a tide (%d, %d in the biggest)" % [of[2], breaths, most])
	# A boss has the floor without tides
	clear(a)
	a.go_to_floor(5)
	await frames(60 * 14)
	check(R.mood == "" and is_instance_valid(a.boss) and a.alive > 1, "a boss's floor is as before the tides (%d)" % a.alive)
	clear(a)
	# And the clock can still be stopped
	a.tower_seed = no_derrick(a, 3)
	a.go_to_floor(3)
	a.timer = INF
	await frames(60 * 12)
	check(a.alive == 0 and R.mood == "calm" and not R.dark, "nothing happens while a test has stopped the clock")
	# A hand that came out of a grave goes back into the earth, and is never just gone (the user)
	var grave: Vector3 = a.spawns[0]
	R.dark = true
	R.breath = 1.0
	R.breathing = 1.0
	R.began = R.clock
	R.spots.clear()
	R.reach_up([["grave", grave, Vector3.RIGHT]])
	var highest := -INF
	var left_from := []
	# Nobody ever sees where an arm ends: the arm goes on into the earth, and over the parapet down the outside (the user saw a forearm that stood on the grave)
	var ends := func(h: Dictionary) -> float:
		var lowest := INF
		for bone: Node in h.claw.get_children().slice(0, 4): # and not the clods
			var m: MeshInstance3D = bone.get_child(0)
			var box: AABB = m.mesh.get_aabb()
			lowest = minf(lowest, range(8).map(func(k: int) -> float: return (m.global_transform * box.get_endpoint(k)).y).min())
		return lowest
	var short := []
	for i in 260:
		var were: Array = R.hands.map(func(h: Dictionary) -> Array: return [h.claw, h.claw.get_child(0).global_position.y, h.there])
		await physics_frame
		if i == 60:
			R.dark = false
		for h: Dictionary in R.hands:
			highest = maxf(highest, h.claw.get_child(0).global_position.y - grave.y)
			if h.there and ends.call(h) > grave.y - 0.15:
				short.append(ends.call(h) - grave.y)
		for was: Array in were:
			if was[2] and (not is_instance_valid(was[0]) or was[0].is_queued_for_deletion()):
				left_from.append(was[1] - grave.y)
	check(short.is_empty(), "every arm out of a grave goes on into the earth %s" % [short.slice(0, 3)])
	R.let_go(true)
	R.dark = false
	check(highest > 0.3 and not left_from.is_empty() and R.hands.is_empty() and left_from.all(func(y: float) -> bool: return y < -0.2), "a hand comes up %.2f m out of the grave, and goes back into the earth before the hand is gone %s" % [highest, left_from])
	a.free()

# A tower whose floor n wants that of you.
func a_tower(a, kind: String, n: int) -> int:
	return range(1, 400).filter(func(t: int) -> bool: return a.Goals.of(t, n) == kind)[0]

# Kills all enemies who come until the floor is in this mood.
func comes_to(a, mood: String) -> bool:
	for i in 60 * 70:
		await physics_frame
		if a.rush.mood == mood:
			return true
		if i % 40 == 0:
			for e in alive_zombies().slice(int(mood == "end" and a.to_spawn == 0)): # with nobody left there's no end, only the next floor
				a.slay(e)
	return false

# The enemies who come with this tide: [how far from the player when the enemy came, how far off to the side].
func watch_tide(a, moves: Callable, secs := 9.0) -> Array:
	var all := []
	var known := get_nodes_in_group("enemies")
	for i in int(secs * 60):
		moves.call()
		await physics_frame
		for e in get_nodes_in_group("enemies"):
			if e not in known:
				known.append(e)
				if e.kind in ["crow", "gargoyle"] or e.brings: # crows, gargoyles and carriers have special ways to come in
					continue
				var off: Vector3 = (e.position - a.player.position) * Vector3(1, 0, 1)
				all.append([off.length(), minf(off.angle_to(a.rush.side), off.angle_to(a.rush.other_side) if a.rush.other_side else 9.0), e])
		if a.rush.mood not in ["breath", "feint", "tide"] or a.rush.mood == "tide" and a.rush.left_in <= 0:
			break
	return all

# So far from you, and with nothing in between.
func in_sight(a, far: float) -> Vector3:
	var me: Vector3 = a.player.position
	var best := me
	var least := INF
	for c: Vector2i in a.map:
		var at: Vector3 = a.cell_center(c.x, c.y) + Vector3.UP * a.floor_y(a.wave)
		var off := absf(Vector2(at.x - me.x, at.z - me.z).length() - far)
		if a.map[c] == "." and off < least and a.ray(me + Vector3.UP, at + Vector3.UP, a.WORLD).is_empty() and a.path(at, me).size() * a.CELL < far + 6:
			least = off
			best = at
	return best

# The player doesn't stand still while the floor breathes in.
func where_you_go() -> void:
	var a: Node3D = await new_game()
	var R = a.rush
	var p = a.player
	p.god = true
	for of: Array in [[1, 1, 1], [1, 2, 1], [1, 16, 1], [2, 3, 1], [2, 8, -1], [2, 1, -1]]:
		a.tower_seed = of[0]
		a.Floors.made.clear()
		a.Floors.picked.clear()
		await begin(a, of[1])
		await comes_to(a, "breath")
		R.other_side = Vector3.ZERO
		var walked := 0.0
		var came := await watch_tide(a, func() -> void:
			var way: Vector3 = R.side * of[2]
			var to: Vector3 = p.position + way * 5.0 / 60
			if a.ray(p.position + Vector3.UP, p.position + Vector3.UP + way * 0.8, a.WORLD | a.FENCE).is_empty() and a.is_roof(to):
				p.position = to)
		# the player walks on while an enemy climbs out, so the angle grows a little
		check(came.size() >= R.FEW - 2 and came.all(func(c: Array) -> bool: return c[0] > R.TOO_NEAR - 0.5) and came.filter(func(c: Array) -> bool: return c[1] > R.BESIDE + 0.3 and c[0] < 13).size() < 2, "%d/%d: the player walks %s the tide, and still no enemy comes in behind the player or beside the player %s" % [of[0], of[1], "towards" if of[2] > 0 else "away from", came.map(func(c: Array) -> String: return "%.0f m %d" % [c[0], rad_to_deg(c[1])])])
	# What hangs about doesn't keep the lamps out
	a.tower_seed = 4
	a.Floors.made.clear()
	await begin(a, 6)
	await comes_to(a, "tide")
	await frames(60 * 4)
	for e in alive_zombies(true):
		a.slay(e)
	var s = dummy(a, p.position + R.side * 10, "summoner")
	a.alive += 1
	R.came(s)
	await frames(30)
	check(R.mood == "lull" and not R.dark, "one that keeps away from you doesn't keep a tide going")
	# And a spitter comes at the player with the rest of the tide
	await comes_to(a, "tide")
	var spits = dummy(a, p.position + R.side * 10, "spitter")
	a.alive += 1
	R.came(spits)
	check(spits.storms and not spits.keeps_back(10) and spits.fights(), "a spitter goes for the player as long as the floor is dark")
	R.breaks()
	check(not spits.storms and spits.keeps_back(10), "and then the spitter keeps back again")
	# Listening is over at some point, also for enemies who have no moods
	a.slay(spits) # who has no speed, and would stand in the necromancer's way if the tide came from that side
	await frames(2)
	var hears = dummy(a, in_sight(a, 12), "necromancer")
	var began: float = hears.position.distance_to(p.position)
	hears.speed = 2.0
	hears.storms = true
	hears.hark(1.0)
	for k in 60 * 15: # the way to the player may begin with a detour
		if hears.position.distance_to(p.position) < began - 2:
			break
		await physics_frame
	check(hears.position.distance_to(p.position) < began - 2, "a necromancer who has listened walks on (%.1f of %.1f m)" % [hears.position.distance_to(p.position), began])
	# No enemy is left to come: enemies who keep away from the player stop keeping away
	a.slay_all()
	await frames(5)
	a.to_spawn = 0
	R.mood = "tide"
	for k in 2:
		var far = dummy(a, in_sight(a, 9 + k), ["summoner", "necromancer"][k])
		far.speed = 2.5
		a.alive += 1
		R.came(far)
		far.begin_cast()
	await frames(20)
	R.breaks()
	await frames(60 * 6)
	check(R.mood == "end" and alive_zombies().any(func(e): return e.kind in ["summoner", "necromancer"] and (e.position.distance_to(p.position) < 5 or e.final)), "at the end nobody stands about any more %s" % [alive_zombies().map(func(e): return [e.kind, e.position.distance_to(p.position)])])
	a.free()

# A breath doesn't always mean the same.
# An ordinary floor without walls and platforms, so the parapet goes all around.
func open_floor(a, n: int) -> void:
	a.tower_seed = range(1, 400).filter(func(t: int) -> bool: return a.Goals.of(t, n) == "" and not a.Floors.hoisted(t, n) and a.Floors.shell(t, n) == "open" and a.Floors.plan_of(t, n) in ["yard", "streets", "rings"])[0]
	a.Floors.made.clear()
	a.Floors.picked.clear()
	await begin(a, n)

# Before a tide whole enemies hang at the edge, and no arms without a body (the user).
func at_the_edge() -> void:
	var a: Node3D = await new_game()
	var R = a.rush
	var p = a.player
	p.god = true
	await open_floor(a, 8)
	a.slay_all()
	a.to_spawn = 30
	a.timer = 0.01
	R.tide = 1
	R.flavour = ""
	p.position = a.cell_center(a.area.get_center().x, a.area.get_center().y) + Vector3.UP * (a.floor_y(8) + 0.1)
	R.breathe_in(12, 6.0)
	await frames(60 * 4)
	var hang: Array = R.climbers.duplicate()
	check(hang.size() >= 2 and R.hands.all(func(h: Dictionary) -> bool: return h.how != "edge") and R.left_in + hang.size() == 12 and a.to_spawn + hang.size() == 30 and a.alive == hang.size(), "%d enemies of the next tide hang at the edge, and count" % hang.size())
	if hang.size() < 2:
		a.free()
		return
	var off := hang.map(func(e) -> Array:
		var tops: Array = [3, 5].map(func(i: int) -> Vector3: return e.pieces[i + e.LOWER].node.global_transform * Vector3(0, -0.2, 0) - e.lands_at)
		return [snappedf(e.position.y - e.ground, 0.01), tops.map(func(v: Vector3) -> float: return snappedf(v.y - e.lip, 0.01)), tops.map(func(v: Vector3) -> float: return snappedf(v.dot(e.vaults), 0.01))])
	check(hang.all(func(e) -> bool: return e.vaults and e.below <= 0 and e.pieces.size() > 6 and e.position.y < e.ground + 0.1), "with the whole body outside, below the edge %s" % [off])
	check(off.all(func(o: Array) -> bool: return o[1].all(func(y: float) -> bool: return absf(y) < 0.3) and o[2].all(func(x: float) -> bool: return x > 0.8 and x < 1.42)), "and both hands on the stone")
	hang[0].hurt(20)
	hang[0].loses_hold(Vector3.ZERO)
	await frames(60)
	check(not is_instance_valid(hang[0]) or hang[0].position.y < a.floor_y(8) - 3, "pushed off, the enemy falls")
	R.t = R.breath
	await frames(60 * 4)
	check(R.mood == "tide" and hang.slice(1).all(func(e) -> bool: return is_instance_valid(e) and e.health > 0 and e.position.y > a.floor_y(8) - 1), "and the others come over when the tide begins %s" % [[R.mood] + hang.map(func(e: Variant) -> Variant: return [e.health, e.rising, e.vaults, e.peeks, e.below] if is_instance_valid(e) else "gone")])
	# A breath that ends in nothing: all slip off, and still come later
	await open_floor(a, 8)
	a.slay_all()
	a.to_spawn = 30
	a.timer = 0.01
	R.tide = 1
	R.flavour = ""
	R.breathe_in(12, 3.0)
	R.feint = true
	await frames(60 * 2)
	var many: int = R.climbers.size()
	await frames(60 * 4)
	check(many > 1 and R.mood == "feint" and a.to_spawn == 30 and R.left_in == 12, "after a feint nobody hangs there any more, and nobody is lost (%d hung, %d to come)" % [many, a.to_spawn])
	a.free()

func lies() -> void:
	var a: Node3D = await new_game()
	var R = a.rush
	var p = a.player
	p.god = true
	a.tower_seed = 4
	a.Floors.made.clear()
	await begin(a, 6)
	await comes_to(a, "lull")
	a.slay_all()
	R.cheat("feint")
	var want: int = a.to_spawn + a.alive
	check(R.mood == "breath" and R.feint, "the floor breathes in")
	await frames(int(R.breath * 60) + 10)
	check(R.mood == "feint" and not R.dark and a.to_spawn + a.alive == want, "and nothing comes")
	var had: int = a.alive
	await frames(int(R.LIES[0] * 60) - 14)
	check(R.lamps.all(func(l): return not l.out) and a.alive <= had, "the lamps are back, and nobody has come (%d)" % a.alive)
	for i in 60 * 4:
		await physics_frame
		if R.mood == "tide":
			break
	await frames(40)
	check(R.dark and R.lamps.filter(func(l): return R.lies_there(l.at)).all(func(l): return l.out), "and then all the lamps go out at once")
	await frames(60 * 2)
	check(a.alive >= R.FEW, "and the enemies are there (%d)" % a.alive)
	var s := await fight(a, 0.4, 150)
	check(a.next != null and s.moods.count("feint") == 0, "only once a floor, and the floor ends")
	# All of one kind
	for flavour: String in ["runners", "crawlers", "brute"]:
		a.tower_seed = 2
		a.Floors.made.clear()
		await begin(a, 8)
		a.rare.clear()
		await comes_to(a, "lull")
		a.slay_all()
		await frames(60)
		R.cheat(flavour)
		R.feint = false
		var came := await watch_tide(a, func() -> void: pass, 14)
		var arrivals := came.map(func(c: Array): return c[2]).filter(func(e): return is_instance_valid(e))
		check(came.size() >= R.FEW and arrivals.filter(func(e): return e.kind == {runners = "runner", crawlers = "walker", brute = "brute"}[flavour]).size() == (arrivals.size() if flavour != "brute" else 1) and arrivals.all(func(e): return e.crawling == (flavour == "crawlers")), "a tide of %s (%s)" % [flavour, arrivals.map(func(e): return e.kind)])
		check(came.all(func(c: Array) -> bool: return c[1] < R.BESIDE + 0.15 or c[0] > 13), "in front of you as well %s" % [came.map(func(c: Array) -> String: return "%.0f m %d" % [c[0], rad_to_deg(c[1])])])
		s = await fight(a, 0.35, 150)
		check(a.next != null, "and the floor ends %s" % [s.moods])
	a.free()

# Whatever can happen in the middle of a tide.
func in_the_middle() -> void:
	var a: Node3D = await new_game()
	var R = a.rush
	var p = a.player
	p.god = true
	# A KABOOM
	a.tower_seed = no_derrick(a, 3)
	await begin(a, 3)
	check(await comes_to(a, "breath"), "the floor breathes in")
	await frames(90)
	a.kaboom()
	await frames(20)
	check(not R.dark and R.mood == "lull", "a KABOOM breaks a tide before the tide comes")
	await frames(60 * 12)
	check(a.to_spawn > 0 and R.mood == "lull", "nobody new comes until you're on your feet")
	var s := await fight(a, 0.4, 150)
	check(a.next != null, "and then the floor goes on, and ends %s" % [s.moods])
	# Leaving the floor in the dark
	a.free()
	a = await new_game()
	R = a.rush
	p = a.player
	p.god = true
	a.tower_seed = no_derrick(a, 3)
	await begin(a, 3)
	await comes_to(a, "breath")
	await frames(100)
	a.go_to_floor(2)
	await frames(60 * 2)
	check(R.dusk < 0.1 and R.lamps.all(func(l): return not l.out) and R.mood == "calm", "another floor begins with all lamps on")
	# Dying
	await comes_to(a, "breath")
	await frames(60)
	p.god = false
	p.safe = 0
	p.hurt(100000, p.position + Vector3.RIGHT)
	await frames(60)
	check(p.last.how != "", "enemies can kill the player in the middle of a tide (%s)" % p.last.how)
	p.last.stops()
	p.health = 0
	a.game_over()
	await frames(60 * 2)
	await frames(60 * 2)
	check(R.dusk < 0.05 and not R.dark, "and there's a moon over your grave (%.2f)" % R.dusk)
	R.dusk = 1.0 # as dark as when dying could still leave the sky dark
	R.dim_candles()
	a.free()
	a = await new_game()
	check(a.Dressing.candles.size() > 0 and a.Dressing.candles.keys().all(func(of: Array) -> bool: return is_equal_approx(a.Dressing.candles[of].emission_energy_multiplier, of[1])), "and all the candles burn when you start again")
	a.free()
	# More enemies than the floor would have had, in every mood
	a = await new_game()
	R = a.rush
	p = a.player
	p.god = true
	for mood: String in ["breath", "tide", "lull", "end"]:
		await begin(a, 2)
		if not await comes_to(a, mood):
			check(false, "the floor never came to \"%s\"" % mood)
			continue
		var many: int = a.alive + a.to_spawn
		a.wake(3)
		await frames(60 * 2)
		check(a.waking == 0, "the enemies the mystery box wakes come at once, in the middle of \"%s\"" % mood)
		await fight(a, 0.3, 120)
		check(a.next != null, "and the floor still ends")
	# Everybody dies at once
	await begin(a, 6 if a.Goals.of(1, 6) == "" and not a.Floors.lives(1, 6) else 2)
	await comes_to(a, "tide")
	await frames(100)
	a.slay_all()
	a.to_spawn = 0
	await frames(60 * 2)
	a.slay_all()
	await frames(60)
	check(a.next != null and not R.dark, "killing all enemies at once ends the floor too")
	a.free()

func last_zombies() -> void:
	var a: Node3D = await new_game(true)
	var R = a.rush
	var p = a.player
	a.timer = INF
	var one := func(kind: String, far := 12.0):
		clear(a)
		p.position = Vector3(18, 0, 3)
		p.rotation.y = PI
		p.velocity = Vector3.ZERO
		p.god = true
		var e = dummy(a, Vector3(18, 0, 3 + far), kind)
		e.speed = 1.9
		e.health = 200
		e.max_health = 200
		return e
	for kind: String in R.PLAIN:
		var e = one.call(kind)
		R.turn_last(e)
		await frames(20)
		check(e.swallows > 0 and e.velocity.length() < 1 and is_instance_valid(R.ember), "%s: the last one screams first" % kind)
		check(e.health > 250, "and gets what the others had (%d)" % e.health)
		var from: float = e.position.distance_to(p.position)
		await frames(int(R.REARS * 60))
		var fast := 0.0
		for i in 60 * 5:
			await physics_frame
			fast = maxf(fast, Vector2(e.velocity.x, e.velocity.z).length())
			if e.position.distance_to(p.position) < 2.5:
				break
		check(fast > 5 and e.position.distance_to(p.position) < 2.6, "%s: then the last enemy is on the player (%.1f m/s from %.1f m)" % [kind, fast, from])
		p.god = false
		p.safe = 0
		p.health = 100
		await frames(60 * 2)
		check(p.health < 100, "and the last enemy hits (%d health)" % p.health)
		e.hurt(100000)
		await frames(5)
		check(not is_instance_valid(R.ember) or R.ember.is_queued_for_deletion(), "the last enemy's light goes out with the last enemy")
		check(e.burst, "and everything the last enemy took comes out")
	# One without legs
	var c = one.call("walker")
	Wounds.start_legless(c)
	R.turn_last(c)
	await frames(int(R.REARS * 60) + 100)
	check(c.position.distance_to(p.position) < 7.5, "a crawler is no leftover either (%.1f m left of 12)" % c.position.distance_to(p.position))
	# In the middle of the last enemy's scream
	for what: String in ["frozen", "thrown", "held", "staggered", "burning"]:
		var e = one.call("walker")
		R.turn_last(e)
		await frames(25)
		match what:
			"frozen": e.chill(2, 0, 50)
			"thrown": e.launch(Vector3.BACK, 12)
			"held": e.grab(e.position + Vector3.UP * 1.5)
			"staggered": e.stagger(Vector3.BACK, 7)
			"burning": p.smith.light(e, 3.0, 5)
		await frames(60 * 14) # the enemy may have flown some way, and lain there
		check(not is_instance_valid(e) or e.health <= 0 or e.position.distance_to(p.position) < 3, "%s during the scream, the last enemy still comes" % what)
	# Who can't do any of that only gets angry
	for kind: String in ["brute", "crow", "leech", "floater", "gargoyle"]:
		var e = one.call(kind)
		R.turn_last(e)
		await frames(60 * 4)
		check(is_instance_valid(e) and not e.final, "%s stays as before" % kind)
	# The blood goes around walls
	for w in 7: # a wall across the way, open at one end
		a.box(a.level, Vector3(14.0 + w, 1.2, 9.0), Vector3(1.0, 2.4, 0.6), a.stone)
		a.grid.set_point_solid(a.cell_of(Vector3(14.0 + w, 0, 9.0)))
	var drinker = one.call("walker")
	drinker.position = Vector3(17, 0, 12)
	var dead := []
	for k in 4:
		var body = dummy(a, Vector3(15.5 + k, 0, 6.5))
		body.health = 1
		body.hurt(1000)
		dead.append(body)
	await frames(60)
	R.turn_last(drinker)
	await frames(30)
	var ways: Array = R.ways_to_last(drinker.middle())
	var bent := 0
	var through := []
	for way: PackedVector3Array in ways:
		bent += int(way.size() > 2)
		for k in way.size() - 1:
			if a.ray(way[k], way[k + 1], a.WORLD):
				through.append([way[k], way[k + 1]])
	check(ways.size() >= 4 and bent > 0 and through.is_empty(), "the blood runs around walls into the last zombie, and never through a wall (%d ways, %d with corners) %s" % [ways.size(), bent, through.slice(0, 2)])
	clear(a)
	a.free()

# --- The bell ---

func where_bells_hang() -> void:
	var a: Node3D = await new_game()
	a.timer = INF
	var none := []
	var wrong := []
	var far := 0
	var floors := 0
	for of: Array in [[1, 1], [2, 1], [3, 2], [1, 3], [2, 3], [3, 3], [4, 6], [4, 7], [2, 8], [3, 8], [4, 9], [2, 9], [3, 9], [3, 11], [5, 13], [5, 16], [3, 13], [2, 17], [6, 16], [7, 16], [8, 17], [1, 16], [3, 16], [6, 7], [7, 8], [8, 9], [9, 11], [2, 6], [4, 11], [6, 11], [7, 13], [9, 14], [8, 12], [5, 17]]:
		a.tower_seed = of[0]
		a.Floors.made.clear()
		a.Floors.picked.clear()
		if of[1] % 5 == 0 or a.Goals.of(of[0], of[1]) or a.Floors.plan_of(of[0], of[1]) in ["crane", "bowels", "rift", "shaft"] or a.Floors.slabbed(of[0], of[1]):
			continue
		clear(a)
		a.go_to_floor(of[1])
		a.timer = INF
		await frames(2)
		floors += 1
		var b = a.rush.bell
		if not b:
			none.append(of)
			continue
		var at: Vector3 = b.under()
		if a.rig and Vector3i(a.cell_of(at).x, 1, a.cell_of(at).y) in a.rig.rig.decks: # the bell would hang in a walkway
			wrong.append([of, "in a walkway"])
		if a.map.get(a.cell_of(at), " ") not in ".S" or a.path(a.player.position, at).is_empty() or a.ray(at + Vector3.UP, b.middle(), a.WORLD):
			wrong.append([of, b.look])
		far = maxi(far, int(at.distance_to(a.player.position)))
	check(none.is_empty() and wrong.is_empty() and floors > 12, "a bell on every ordinary floor, where the player can get at the bell: %d floors %s %s, %d m away at most" % [floors, none, wrong, far])
	a.free()

func bells() -> void:
	var a: Node3D = await new_game()
	var R = a.rush
	var p = a.player
	var tower: int = range(1, 400).filter(func(t: int) -> bool: return a.Floors.shell(t, 16) == "open" and a.Rush.Bell.hangs(t, 16))[0]
	p.god = true
	var fresh := func() -> void:
		clear(a)
		a.tower_seed = tower
		a.Floors.made.clear()
		a.go_to_floor(16)
		a.timer = INF
		a.rest.risen = true # what lies about doesn't hold up the end
		await frames(3)
	var before := func(far: float) -> void: # in front of the bell
		var b = R.bell
		p.position = b.under() + b.global_basis.z * far
		p.position.y = a.floor_y(a.wave) + 0.05
		p.velocity = Vector3.ZERO
		await frames(3)
		aim(p, b.middle())
	await fresh.call()
	a.hud.known.erase("bell")
	await before.call(2.4)
	check("SHOOT THE BELL" in R.bell.prompt() and R.bell.details().size() == 1, "a tag says what the bell does")
	# Whatever you shoot with
	var deaf := []
	for id: String in a.Guns.ALL:
		for level in 3:
			await before.call(5.0 if a.Guns.make(id, level).stats.get("mode") != "swing" else 2.0)
			R.bell.rung = false
			R.bell.dumb = false
			R.bell.left = 0.0
			a.to_spawn = 20
			a.timer = INF
			p.guns.assign([a.Guns.make(id, level)])
			p.loadout.equip(0)
			await frames(40)
			for i in 90:
				if i % 30 < 24:
					Input.action_press("shoot")
				else:
					Input.action_release("shoot")
				p.position = R.bell.under() + R.bell.global_basis.z * (5.0 if p.weapon().stats.get("mode") != "swing" else 2.0)
				p.position.y = a.floor_y(a.wave) + 0.05
				aim(p, R.bell.middle())
				await physics_frame
				if R.bell.rung:
					break
			Input.action_release("shoot")
			await frames(4)
			if not R.bell.rung:
				deaf.append([id, level])
			for e in get_nodes_in_group("enemies"):
				e.free()
			a.alive = 0
	check(deaf.is_empty(), "every gun rings the bell %s" % [deaf])
	await fresh.call()
	a.to_spawn = 20
	await before.call(1.6)
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	await frames(30)
	p.blows.melee()
	await frames(20)
	check(R.bell.rung, "and so does the butt of a gun")
	await fresh.call()
	a.to_spawn = 20
	var near: Vector3 = R.bell.under() + R.bell.global_basis.z * 2
	p.position = near + R.bell.global_basis.z * 6
	a.blast(near + Vector3.UP, 4.0, 200)
	check(R.bell.rung, "and an explosion")
	await fresh.call()
	a.to_spawn = 20
	p.position = near + R.bell.global_basis.z * 6
	var flung = dummy(a, near + R.bell.global_basis.z * 3)
	await frames(5)
	flung.throw_to([R.bell.middle(), R.bell.middle() - R.bell.global_basis.z * 15], 10, false)
	await frames(60)
	check(R.bell.rung, "and a zombie the player throws at the bell")
	# The enemies come, to the bell first
	await fresh.call()
	a.rare.clear()
	a.timer = 0.0
	a.to_spawn = 12
	R.whole = 12
	p.position = a.cell_center(8, 8) + Vector3.UP * (a.floor_y(a.wave) + 0.05)
	for at: Vector2i in a.map: # some way off
		var here: Vector3 = a.cell_center(at.x, at.y) + Vector3.UP * (a.floor_y(a.wave) + 0.05)
		if a.map[at] == "." and here.distance_to(R.bell.under()) > 14 and here.distance_to(R.bell.under()) < 20:
			p.position = here
	R.bell.struck(R.bell.middle(), Vector3.RIGHT)
	check(R.mood == "bell" and a.to_spawn == 18 and absf(R.bell.left - (R.Bell.LONG + R.Bell.EACH * 18)) < 0.2, "50%% more hear the bell, and the bell swings for %.1f s" % R.bell.left)
	await frames(60)
	check(a.alive == 0, "the enemies listen first")
	var there := {} # who has been at the bell, and who came to you instead
	var straight := {}
	var high := 0.0
	for i in 60 * 15: # after 11 seconds some were still on the way, in one try only one enemy had reached the player
		await physics_frame
		for e in alive_zombies():
			if e.at_bell > 0:
				there[e.tag] = true
				high = maxf(high, e.position.y - a.floor_y(a.wave))
			elif e.tag not in there and e.position.distance_to(p.position) < 4:
				straight[e.tag] = true
	# In 36 tries 4 to 13 of the 18 enemies went to the bell, and 4 to 13 to the player. When nearly all 18 stood at the bell, ringing the bell was no risk
	check(a.to_spawn == 0 and there.size() >= 2 and straight.size() >= 3, "all the enemies come at once, some to the bell first (%d, up to %.1f m high) and the others straight for the player (%d)" % [there.size(), high, straight.size()])
	var off := func(low: float, high_up: float) -> Array: # who isn't on the floor. An enemy on the edge of the floor or over the edge, pushed there by other enemies, is another matter
		return alive_zombies().filter(func(e): return not e.upset and not e.parts and a.is_roof(e.position) and (e.position.y < a.floor_y(a.wave) + low or e.position.y > a.floor_y(a.wave) + high_up)).map(func(e): return [e.kind, (e.position - Vector3.UP * a.floor_y(a.wave)).snappedf(0.1), e.vaults, e.is_on_floor()])
	var sank: Array = off.call(-0.3, INF)
	await frames(60 * 6)
	var close := alive_zombies().filter(func(e): return e.position.distance_to(p.position) < 5).size()
	check(close >= 4 and not sank and not off.call(-INF, 0.5), "and then for you (%d, not on the floor: %s, then %s)" % [close, sank, off.call(-0.3, 0.5)])
	# In time
	a.slay_all()
	await frames(90)
	a.slay_all()
	await frames(90)
	check(a.next != null and R.won and a.yard.picks == 2, "all dead before the bell hangs still: one more coffin (%s, %d)" % [R.won, a.yard.picks])
	# Too late
	await fresh.call()
	a.rare.clear()
	a.timer = 0.0
	a.to_spawn = 10
	R.bell.struck(R.bell.middle(), Vector3.RIGHT)
	await frames(60 * 26)
	check(R.bell.left == 0 and a.next == null, "the bell hangs still (%.1f of %.1f)" % [R.bell.left, R.bell.total])
	for i in 60: # the one that went over the edge a moment ago may come back first
		a.slay_all()
		await frames(30)
		if a.next:
			break
	await frames(30)
	check(a.next != null and not R.won and a.yard.picks == 1, "too late: nothing lost, and nothing gained (%d, %s, %s, %d left, %.1f)" % [a.yard.picks, a.next != null, R.won, a.alive, R.bell.left])
	# On the first floors the bell waits for the player
	a.tower_seed = 1
	a.Floors.made.clear()
	await begin(a, 1)
	a.hud.known.erase("bell")
	R.told = false
	await comes_to(a, "lull")
	check(R.tide == 1 and not R.bell.dumb and R.bell.wants_you(), "on floor 1 the bell can be rung until the last tide comes")
	await comes_to(a, "tide")
	await frames(3)
	check(R.bell.dumb and a.to_spawn + a.alive > 0, "and then ringing the bell is too late (%s, %d to come, %d there)" % [R.bell.dumb, a.to_spawn, a.alive]) # the whole tide may hang at the edge already
	p.position = R.bell.under() + R.bell.global_basis.z * 1.5
	check("TOO LATE" in R.bell.prompt() and R.bell.details().is_empty(), "the tag tells the player so, and nothing about coffins yet")
	# With a KABOOM on the way
	await fresh.call()
	a.timer = 0.0
	a.to_spawn = 20
	R.whole = 20
	a.kaboom()
	await frames(30)
	R.bell.struck(R.bell.middle(), Vector3.RIGHT)
	var full: float = R.bell.left
	await frames(60 * 11)
	check(R.bell.rung and a.alive == 0 and R.bell.left > full - 0.5, "no enemy comes while a KABOOM has the player on the ground, and the bell's clock doesn't count (%d, %.1f of %.1f)" % [a.alive, R.bell.left, full])
	await frames(60 * 8)
	check(a.alive > 5, "and then the enemies come (%d)" % a.alive)
	# Too few left to call
	await fresh.call()
	a.timer = 0.0
	R.whole = 40
	a.to_spawn = 10
	await frames(4)
	check(R.bell.dumb, "with hardly any enemies left to come the bell is dumb")
	R.bell.struck(R.bell.middle(), Vector3.RIGHT)
	await frames(2)
	check(not R.bell.rung, "and calls nobody")
	# A machine that shoots for the player leaves the bell alone
	await fresh.call()
	a.to_spawn = 20
	p.shots.trace((R.bell.middle() - (R.bell.middle() + Vector3.UP * 5)).normalized(), 0, R.bell.middle() + Vector3.UP * 5, 60.0, R.deaf())
	a.rush.deafened(a.blast.bind(R.bell.middle(), 4.0, 200))
	check(not R.bell.rung, "neither a drone nor an Apache nor acid rings the bell for the player")
	# A KABOOM while the bell swings
	a.timer = 0.0
	R.bell.struck(R.bell.middle(), Vector3.RIGHT)
	await frames(60 * 5)
	var swung: float = R.bell.left
	a.kaboom()
	await frames(60 * 6)
	check(R.bell.left > swung - 5, "a KABOOM gives the bell a new push (%.1f, then %.1f)" % [swung, R.bell.left])
	a.free()

# --- The zombies who wait over the stairs ---

func overhead() -> void:
	var a: Node3D = await new_game()
	var R = a.rush
	var U = R.above
	var p = a.player
	p.god = true
	# How often, and never before a boss
	var waits := 0
	var boss := 0
	var floors := 0
	a.timer = INF
	for tower in range(1, 60):
		for n: int in [2, 3, 6, 7, 8, 4, 9]:
			a.tower_seed = tower
			a.wave = n
			a.next = a.level
			U.begin()
			if n in [4, 9]:
				boss += int(U.on)
			else:
				floors += 1
				waits += int(U.on and U.stay)
			U.forget()
	a.next = null
	check(boss == 0 and waits > floors * 0.4 and waits < floors * 0.8, "zombies wait after about half of the floors (%d of %d), and never before a boss (%d)" % [waits, floors, boss])
	a.wave = 0
	for of: Array in [[1, 2], [3, 2], [2, 2]]:
		a.tower_seed = of[0]
		a.Floors.made.clear()
		a.Floors.picked.clear()
		clear(a)
		a.go_to_floor(of[1])
		a.timer = INF
		a.to_spawn = 0
		await frames(2)
		a.alive = 0
		a.floor_cleared()
		p.position = a.by_stairs(0, 3.4) + Vector3.UP * (a.floor_y(a.wave) + 0.05)
		p.velocity = Vector3.ZERO
		var up: float = a.floor_y(a.wave + 1)
		var early := false
		for i in 60 * 24: # the zombies' steps come first
			await physics_frame
			early = early or range(U.there.size()).any(func(k: int) -> bool: return U.stepped[k] < U.WALKS)
		var many: int = U.there.size()
		check(many in [2, 3] and many == U.many and a.alive == many, "%d zombies hang over the edge of the hole" % many)
		check(not early, "each zombie when the zombie's steps have got there")
		p.rotation.y = 0
		await frames(60 * 20)
		check(U.waiting() == many and alive_zombies().all(func(e): return absf(e.position.y - up) < 0.3), "the zombies stay up there for as long as the player likes")
		check(a.next != null and p.health == 100, "and you can shop")
		for w in U.there:
			var head: Vector3 = w.zombie.pieces[1].mesh.global_position
			check(a.stairwell(a.wave).grow(0.25).has_point(Vector2(head.x, head.z)) and head.y < up + 0.7, "one looks down at you from %s" % [(head - Vector3.UP * up).snappedf(0.01)])
		# Shoot one from below
		p.guns.assign([a.Guns.make("pistol")])
		p.endless = true
		p.loadout.equip(0)
		await frames(40)
		var zombie_above = U.there[1].zombie
		var well: Rect2 = a.stairwell(a.wave)
		for i in 60 * 8:
			p.position = Vector3(well.get_center().x, a.floor_y(a.wave) + 0.05, (well.position.y if a.stairs_of(a.wave).up > 0 else well.end.y) - a.stairs_of(a.wave).up * 1.0)
			p.velocity = Vector3.ZERO
			aim(p, zombie_above.pieces[1].mesh.global_position if is_instance_valid(zombie_above) and not zombie_above.pieces[1].has("gone") else zombie_above.middle())
			if i % 20 < 10:
				Input.action_press("shoot")
			else:
				Input.action_release("shoot")
			await physics_frame
			p.loadout.fill(p.weapon())
			if not is_instance_valid(zombie_above) or zombie_above.health <= 0:
				break
		Input.action_release("shoot")
		check(not is_instance_valid(zombie_above) or zombie_above.health <= 0, "the player can shoot the zombies from below")
		await frames(60 * 2)
		check(a.next != null and a.alive == many - 1, "and the floor has one enemy less (%d)" % a.alive)
		check(not is_instance_valid(zombie_above) or zombie_above.parts and zombie_above.parts[0].position.y < up - 0.6, "the dead zombie comes down through the hole (%.1f m)" % (zombie_above.parts[0].position.y - up if is_instance_valid(zombie_above) and zombie_above.parts else -9.0))
		# Going up
		var foot: float = well.position.y if a.stairs_of(a.wave).up > 0 else well.end.y
		var way: int = a.stairs_of(a.wave).up
		p.position = Vector3(well.get_center().x, a.floor_y(a.wave) + 0.1, foot - way * 0.5)
		p.rotation.y = 0.0 if way < 0 else PI
		p.camera.rotation.x = 0
		var least := INF
		Input.action_press("forward")
		Input.action_press("sprint")
		var usual: int = maxi(4 + (a.wave + 1) * 3, 14 + a.wave)
		for i in 60 * 8:
			await physics_frame
			if a.next == null:
				break
			if p.position.y > up - 1.7: # your eyes are over the edge
				for e in alive_zombies():
					least = minf(least, e.position.distance_to(p.position))
		Input.action_release("forward")
		Input.action_release("sprint")
		check(a.next == null and least > 2.4, "as the player comes up the zombies are in the dark in front of the player (%.1f m at least)" % least)
		check(a.to_spawn + a.alive == usual - 1, "and the zombies are the first of the new floor (%d of %d)" % [a.to_spawn + a.alive, usual])
		a.timer = INF
		p.position = Vector3(p.position.x, up + 0.05, p.position.z)
		var met := false
		for i in 60 * 9:
			await physics_frame
			met = met or alive_zombies().any(func(e): return e.position.distance_to(p.position) < 2.4)
		check(met and U.there.is_empty(), "and then the zombies come %s" % [alive_zombies().map(func(e): return "%s %s, %.1f m off, going %.1f m/s%s%s" % [e.kind, (e.position - p.position).snappedf(0.1), e.position.distance_to(p.position), e.velocity.length(), " crawling" if e.crawling else "", " can't see" if not e.sees else ""])])
		check(alive_zombies().all(func(e): return not e.lurks and (e.crawling or absf(e.hull.rotation.x) < 0.1)), "like anybody else")
	# The other floor comes down instead
	a.tower_seed = 1
	a.Floors.made.clear()
	clear(a)
	a.go_to_floor(2)
	a.timer = INF
	a.to_spawn = 0
	await frames(2)
	a.alive = 0
	a.floor_cleared()
	p.position = a.by_stairs(0, 3.4) + Vector3.UP * (a.floor_y(a.wave) + 0.05)
	await frames(60 * 22)
	var were: int = U.waiting()
	var gone: Array = U.there.map(func(w: Dictionary): return w.zombie)
	a.choose_way(a.Floors.other_way(a.tower_seed, 3))
	await frames(5)
	check(were > 1 and a.alive == 0, "the zombies fly off with the floor the zombies wait on (%d)" % were)
	for e in gone:
		check(a.near(e.position, 1.0).is_empty() and a.ray(e.position + Vector3(0, 0.9, -2), e.position + Vector3(0, 0.9, 2), e.collision_layer).is_empty(), "and no shot can hit the zombies any more")
	await frames(60 * 22)
	check(U.waiting() == were and a.alive == were, "and as many wait on the other one (%d)" % U.waiting())
	# Pulled down here, one is like anybody else
	var pulled = U.there[0].zombie
	pulled.grab(p.position + Vector3(0, 2, 0))
	await frames(60)
	pulled.held = 0.01
	await frames(60 * 8)
	check(not pulled.lurks and is_instance_valid(pulled) and pulled.health > 0 and absf(pulled.position.y - a.floor_y(a.wave)) < 0.6, "one you pull down comes for you down here (%.1f m)" % (pulled.position.y - a.floor_y(a.wave)))
	a.kaboom()
	await frames(60 * 14)
	check(a.next != null and U.waiting() == 0, "a KABOOM gets the zombies up there as well")
	# The player doesn't wait for the zombies
	clear(a)
	a.go_to_floor(2)
	a.timer = INF
	a.to_spawn = 0
	await frames(2)
	a.alive = 0
	a.floor_cleared()
	p.position = a.by_stairs(0, 3.4) + Vector3.UP * (a.floor_y(a.wave) + 0.05)
	await frames(int((U.BEGINS + 2.6) * 60))
	check(U.there.is_empty() and U.stepped[0] > 2 and U.stepped[0] < U.WALKS, "one zombie is on the way")
	var hole: Rect2 = a.stairwell(a.wave)
	p.position = Vector3(hole.get_center().x, a.floor_y(a.wave) + a.FLOOR_H * 0.6, hole.get_center().y)
	await frames(3)
	check(U.there.size() == 1 and U.there[0].zombie.position.distance_to(U.walks[0][1]) > 1.2, "the player goes up, and the zombie is where the player last heard steps")
	a.free()

# --- Which big moment has the turn (stage.gd) ---

func floor_of(a, n: int) -> void: # an ordinary one
	a.tower_seed = range(1, 400).filter(func(t: int) -> bool: return a.Goals.of(t, n) == "" and not a.Floors.hoisted(t, n))[0]
	a.Floors.made.clear()
	a.Floors.picked.clear()
	await begin(a, n)

func one_at_a_time() -> void:
	var a: Node3D = await new_game()
	var R = a.rush
	var p = a.player
	p.god = true
	a.rest.met = true
	await floor_of(a, 8)
	a.rest.inside = a.rest.scraps(16) # enough scraps, and half of the floor is dead
	a.rest.find_hole(p.position)
	check(await comes_to(a, "breath"), "the floor breathes in")
	a.rest.killed = 200
	var heap := func() -> Array: return get_nodes_in_group("enemies").filter(func(e): return e.kind == "heap")
	var too_soon := false
	var both := false
	var rose := 0.0
	var held := 0.0
	var giant: Node3D
	for i in 60 * 90:
		await physics_frame
		if heap.call():
			if not giant:
				giant = heap.call()[0]
				too_soon = R.mood != "lull"
			rose += 1 / 60.0
			both = both or R.mood in ["breath", "tide", "feint"]
			if rose > 20:
				break
		elif i % 20 == 0:
			var all := alive_zombies()
			if all:
				a.slay(all.pick_random())
	check(giant != null and not too_soon and a.stage.now() == "heap", "the heap waits for the lull (%s)" % R.mood)
	check(not both, "and no tide comes on top of the heap for as long as the player fights the heap")
	a.slay(giant)
	for i in 60 * 30:
		await physics_frame
		held += 1 / 60.0
		if R.mood in ["breath", "tide"]:
			break
	check(held > 3 and held < 25, "then there's a moment, and the next tide (%.1f s)" % held)
	# The enemies the player threw off
	await floor_of(a, 9)
	clear(a)
	a.to_spawn = 0
	a.timer = INF
	a.debt.owe(6, 3)
	a.debt.reckon()
	a.rest.inside = a.rest.scraps(16)
	a.rest.find_hole(p.position)
	giant = a.rest.rise()
	check(a.debt.left == 0 and not a.debt.comes(0.0) and a.debt.phase == "", "with a giant about the enemies the player threw off don't come")
	a.slay(giant)
	var waited := 0
	while not a.debt.phase and waited < 60 * 12:
		await frames(1)
		a.debt.comes(0.0)
		waited += 1
	check(a.debt.phase == "hush", "but once the giant has fallen to pieces (%.1f s)" % (waited / 60.0))
	var late = dummy(a, p.position + Vector3(4, 0, 0)) # an enemy the hush had missed
	late.speed = 3.0
	var before: Vector3 = late.position
	await frames(90)
	check(late.harks > 0 and late.position.distance_to(before) < 1.0, "and during the hush no enemy at all comes at the player (%.2f m)" % late.position.distance_to(before))
	a.free()

# On a floor with a goal a tide waits for the giant as well, but not for ever.
func not_for_ever() -> void:
	var a: Node3D = await new_game()
	var R = a.rush
	a.player.god = true
	a.tower_seed = a_tower(a, "marked", 17)
	a.Floors.made.clear()
	a.Floors.picked.clear()
	await begin(a, 17)
	a.rest.inside = a.rest.scraps(16)
	a.rest.find_hole(a.player.position)
	var giant = a.rest.rise()
	var took := 0.0
	for i in 60 * 90:
		await physics_frame
		took += 1 / 60.0
		if not is_instance_valid(giant): # a fall, a worm
			giant = a.rest.rise()
		giant.health = giant.max_health
		if R.mood == "breath":
			break
	check(took > R.ALONE and took < R.ALONE + 20, "a tide waits for the giant, but not for ever (%.0f s)" % took)
	a.free()

# After the last enemy something follows at once: either the heap made of the dead, or the stairs.
func quiet_ends() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	for enough: bool in [false, true]:
		await floor_of(a, 8)
		clear(a)
		a.rare.clear()
		a.rest.met = true
		a.rest.rose = 0
		a.to_spawn = 0
		a.timer = 0.0
		a.debt.climbing.clear()
		a.rest.inside = a.rest.scraps(9 if enough else 3)
		var far: Vector3 = a.spawns.reduce(func(best: Vector3, s: Vector3) -> Vector3: return s if s.distance_to(p.position) > best.distance_to(p.position) else best, a.spawns[0])
		a.rest.open_up(far)
		for k in 3: # the dead enemies' arms and legs lie about, as far away as possible
			var e = dummy(a, p.position + Vector3(1.5 * k - 1.5, 0, 0))
			for i in [3, 5]:
				e.sever(i, Vector3.UP * 2)
			e.hurt(99999)
		var took := 0.0
		var came := false
		a.alive = 0
		for i in 60 * 20:
			await physics_frame
			took += 1 / 60.0
			came = get_nodes_in_group("enemies").any(func(e): return e.kind == "heap")
			if came or a.next:
				break
		check(took < 7.5 and came == enough, "%s: %.1f s after the last one %s" % ["enough limbs crawl" if enough else "too few", took, "the heap climbs out" if came else "the stairs come"])
	a.free()

func reward() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	await floor_of(a, 10 - 1)
	a.timer = INF
	clear(a)
	var paid := []
	for n in [5, 10, 16]:
		a.wave = n
		a.cash = 0
		a.score = 0
		a.earn(a.per_head(100))
		paid.append([a.cash, a.score])
	check(paid == [[100, 100], [50, 100], [31, 100]], "the higher you are the less there is for each, and your score doesn't care %s" % [paid])
	a.wave = 9
	# The floor alone pays nothing
	a.cash = 0
	a.to_spawn = 0
	a.alive = 0
	a.rest.risen = true
	a.floor_cleared()
	await frames(20)
	check(a.cash == 0, "a cleared floor alone pays nothing ($%d)" % a.cash)
	a.free()
	# Eviction: once each, and only your own doing
	a = await new_game(true)
	p = a.player
	p.god = true
	p.add_perk("evict")
	var falls := func(back: bool) -> int:
		a.cash = 0
		var e = dummy(a, Vector3(18, 0, 7))
		e.points = 1 # which is rounded away here, so only the bonus counts. An enemy worth nothing gets no bonus either
		e.came_back = back
		e.launch(Vector3.BACK, 1)
		for b in e.parts:
			b.global_position.y -= 20
		await frames(3)
		return snappedi(a.cash, 10)
	check(await falls.call(false) == 150 and await falls.call(true) == 0, "EVICTION BONUS pays once for each enemy, not again when the enemy has climbed back")
	# The enemies the box wakes
	a.wave = 6
	a.worthless = 0
	a.to_spawn = 0
	a.wake(2)
	for i in 3:
		a.spawn_enemy()
	var worth := get_nodes_in_group("enemies").filter(func(e): return e.health > 0 and e.kind != "crow").map(func(e): return e.points)
	check(worth.count(0) >= 2 and a.worthless == 0, "an enemy the mystery box wakes is worth nothing %s" % [worth])
	a.free()

# A tide on the floor that hangs from a crane comes down where the weight does most.
func on_the_crane() -> void:
	var a: Node3D = await new_game()
	var R = a.rush
	var p = a.player
	p.god = true
	await begin(a, 7)
	check(a.crane != null and R.mood == "calm" and R.tides == 3, "the crane's floor breathes, too")
	check(await comes_to(a, "breath") and a.crane.is_out(), "once the floor hangs out there")
	var over: bool = a.crane.drops_there(R.side)
	check(await comes_to(a, "tide"), "a tide comes")
	var most := 0.0
	var many := 0
	for i in 60 * 12:
		await physics_frame
		most = maxf(most, a.lean.far)
		many = maxi(many, alive_zombies().size())
	check(many >= 5 and (most > 3 or not over), "and the floor leans with all the enemies (%d, %.1f degrees, a chain of the player's there: %s)" % [many, most, over])
	var s := await fight(a, 0.4, 200)
	check(a.next != null and s.last != "", "the floor ends with the last enemy (%d s, %s, %s)" % [s.took, s.last, s.moods])
	a.free()

# --- Arms out of the earth ---

# Where the middle of a bone goes through the ground, or INF. A bone hangs down from the joint, or lies along the z of the bone: then a node is as long as the bone (stretch_out).
func goes_through(bone: Node3D, y: float) -> Vector3:
	var box: AABB = bone.get_aabb() if bone is MeshInstance3D else AABB(-Vector3.ONE / 2, Vector3.ONE)
	var way := Vector3.UP if bone is MeshInstance3D and box.size.y > box.size.z else Vector3.BACK
	var low: Vector3 = bone.global_transform * (way * box.position)
	var high: Vector3 = bone.global_transform * (way * box.end)
	return low.lerp(high, (y - low.y) / (high.y - low.y)) if (low.y - y) * (high.y - y) < 0 else Vector3.INF

# Watches arms for so many steps: how far from the middle the place goes in which each arm leaves the ground, and how far the hand gets around.
# arms.call() gives {name: [bones from the hand on, height of the ground]}.
func watches(what: String, steps: int, arms: Callable, moves := 0.15) -> void:
	var been := {}
	for i in steps:
		await physics_frame
		await process_frame
		var all: Dictionary = arms.call()
		for id: Variant in all:
			var bones: Array = all[id][0].filter(func(b: Node3D) -> bool: return b.is_visible_in_tree())
			var y: float = all[id][1]
			var at: Array = bones.map(goes_through.bind(y)).filter(func(v: Vector3) -> bool: return v.is_finite())
			if at:
				var seen: Dictionary = been.get_or_add(id, {ground = AABB(at[0], Vector3.ZERO), hand = AABB(bones[0].global_position, Vector3.ZERO)})
				for v: Vector3 in at:
					seen.ground = seen.ground.expand(v)
				if bones[0].global_position.y > y + 0.1:
					seen.hand = seen.hand.expand(bones[0].global_position)
	var wide := func(box: AABB) -> float: return Vector2(box.size.x, box.size.z).length()
	var far: Array = been.values().map(func(s: Dictionary) -> float: return snappedf(wide.call(s.ground) * 100, 0.1))
	var hands: Array = been.values().map(func(s: Dictionary) -> float: return snappedf(wide.call(s.hand) * 100, 0.1))
	check(been and far.max() < 3, "%s: each arm stays where the arm leaves the earth (%s cm)" % [what, far])
	check(been and hands.max() > moves * 100, "%s: and the hand moves about (%s cm)" % [what, hands])

func rooted() -> void:
	var a: Node3D = await on_the_range()
	var R = a.rush
	var ground := Vector3(18, a.floor_y(1), 12)
	a.player.god = true
	R.inhale(ground, Vector3.FORWARD, Vector3.ZERO, 5.0, "", range(4).map(func(k: int) -> Array: return ["grave", ground + Vector3.RIGHT * k * 2, Vector3.ZERO]))
	await watches("before a tide", 60 * 5, func() -> Dictionary:
		var all := {}
		for h: Dictionary in R.hands:
			if h.there:
				all[h.at] = [h.claw.get_children().slice(0, 4).map(func(b: Node) -> Node: return b.get_child(0)), h.at.y]
		return all)
	R.exhale()
	await frames(60)
	check(R.hands.is_empty(), "and every arm is under the earth again")
	a.wave = 3 # the grave of the limbs that crawl (rest.gd)
	var rest = a.rest
	rest.open_up(ground)
	for k in 6:
		rest.inside.append({id = 900 + k, worth = 1, bones = [rest.scrap("walker", k % 4, "arm%d" % (k % 2)), rest.scrap("walker", k % 4, "hand%d" % (k % 2))]})
		rest.show_some(rest.inside[-1])
	await frames(200)
	var meshes := func(limb: Object) -> Array:
		var all: Array = limb.bones.map(func(b: Dictionary) -> Node3D: return b.mesh)
		all.reverse()
		return all
	await watches("in the grave of the limbs", 60 * 6, func() -> Dictionary:
		var all := {}
		for g: Dictionary in rest.gropes:
			all[g.at] = [meshes.call(g.limb), g.root.y]
		return all)
	rest.close_up()
	rest.open_up(ground)
	rest.cave_in(0)
	await watches("the hand with a gift", 60 * 8, func() -> Dictionary:
		if rest.gift and rest.gift.taken < 0 and rest.gift.t > 4:
			rest.gift.taken = 0.0
		return {gift = [meshes.call(rest.gift.limb), ground.y + 0.03]} if rest.gift else {}, 0.05)
	a.wave = 1
	var stand = a.Shop.new() # the dead hand that bets (bets.gd)
	stand.arena = a
	stand.kind = "bet"
	stand.item = "dry"
	stand.position = ground
	a.level.add_child(stand)
	var arm = stand.shown
	a.player.position = ground + Vector3(0, 0, 1.5)
	a.player.rotation.y = 0
	var bones := func() -> Dictionary: return {bet = [[arm.fist if arm.fist.visible else arm.open, arm.fore, arm.upper], ground.y + 0.001]}
	await frames(30)
	await watches("the dead hand waits", 60 * 4, bones, 0.0)
	a.bets.shaking = {stand = stand, t = 0.0, given = false}
	await watches("and shakes", 60 * 3, bones)
	a.bets.shows("lost", ground + Vector3(4, 0, 0), 0.0)
	var scene = a.game.get_children().filter(func(n: Node) -> bool: return "distant_catch" in n)[-1]
	await watches("the hand that shows the lost money", 110, func() -> Dictionary:
		return {lost = [[scene.arm.fist, scene.arm.fore, scene.arm.upper], ground.y + 0.001]} if is_instance_valid(scene) else {})
	var friend = load("res://game/sitter.gd").new(1, false) # a friend in the lobby, buried up to the cap (sitter.gd)
	a.game.add_child(friend)
	friend.up = 1.0
	friend.buried = 1.0
	await watches("the friend who waves for help", 120, func() -> Dictionary:
		friend.step(1 / 60.0)
		return {friend = [[friend.hands[0], friend.limbs.arms[0][1], friend.limbs.arms[0][0]], friend.global_position.y + friend.eyes().origin.y - 0.12]})
	friend.free()
	for kind: String in ["walker", "runner", "spitter", "host", "summoner", "brute"]: # and the hands of an enemy who climbs out (enemy.gd). The bloated comes with the head first
		clear(a)
		a.player.position = ground + Vector3(0, 0, 6)
		for look in 2:
			var e: Node3D = a.make_enemy(kind)
			e.look = look
			a.game.add_child(e)
			e.goes_under(ground + Vector3.RIGHT * look * 4)
			e.attack = 999.0
		await watches("each hand of a " + kind, 60, func() -> Dictionary:
			var all := {}
			for e in get_nodes_in_group("enemies"):
				var t: float = 1 - e.rising / e.RISE
				var k: int = e.look % 2 if t < 0.26 else 1 - e.look % 2 # one hand, and then the other hand
				if t < 0.26 or t > 0.27 and t < 0.34 and kind != "brute": # by then the shoulder of a brute is out of the earth
					all[[e, k]] = [[e.pieces[e.lower_of(3 + k * 2)].mesh, e.pieces[3 + k * 2].mesh], ground.y]
			return all, 0.1)
	# No enemy stands there with the back to the player: three bosses did for five seconds. The player walks half around the grave meanwhile
	for kind: String in ["walker", "brute", "boss", "hurler", "tailor"]:
		clear(a)
		a.player.position = ground + Vector3(0, 0, 9)
		var e: Node3D = a.make_enemy(kind)
		e.position = ground
		a.game.add_child(e)
		e.ground = ground.y
		e.attack = 999.0
		var past := func() -> float: return rad_to_deg(absf(angle_difference(e.rotation.y, atan2(e.position.x - a.player.position.x, e.position.z - a.player.position.z))))
		var secs: float = e.rising
		await frames(6)
		check(past.call() < 5, "%s: looks at the player before the first hand is out (%d degrees past the player)" % [kind, past.call()])
		while e.rising > 0:
			await physics_frame
			a.player.position = ground + Vector3(0, 0, 9).rotated(Vector3.UP, (1 - e.rising / secs) * PI / 2)
		check(past.call() < 75, "%s: and turns on the way up, while the player walks a quarter of a circle (%d degrees past)" % [kind, past.call()])
	a.free()
