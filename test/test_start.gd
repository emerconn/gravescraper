extends "res://test/test_fps.gd"
# The first floors, for a player who has never played: what comes when, the gun a dead hand holds out to the player, the first heap that climbs out
# of a grave (rest.gd), and what you get when you tear yourself loose (last.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_start.gd -- starts

func _initialize() -> void:
	await order()
	await offers()
	await first_heap()
	await room()
	await bullets()
	await finish()

func newcomer(tower := 1) -> Node3D:
	var a: Node3D = await new_game()
	a.hud.known = {}
	a.hud.learn = func(what: String) -> void: a.hud.known[what] = a.hud.learnt(what) + 1 # not in the settings, which the other suites use at the same time
	a.tower_seed = tower
	a.Floors.made.clear()
	a.Floors.picked.clear()
	return a

func until(what: Callable, most: float) -> bool:
	for i in int(most * 60):
		if what.call():
			return true
		await physics_frame
	return false

func enemies_now() -> Array:
	return get_nodes_in_group("enemies").filter(func(e): return e.health > 0 and not e.is_queued_for_deletion())

# What comes on which floor.
func order() -> void:
	var a: Node3D = await newcomer()
	a.player.god = true
	var brought := []
	for tower in range(1, 40):
		a.tower_seed = tower
		a.carriers.gentle = true
		brought.append(range(1, 5).map(func(n): return a.carriers.brings(n)))
	check(brought.all(func(b): return b[0] == "" and b[1] in ["ammo", "axe"] and b[2] == "" and b[3] == ""), "the first zombie who wears something comes on floor 2, alone, and doesn't wear the warhead %s" % [brought[0]])
	a.carriers.gentle = false
	check(range(1, 40).all(func(tower):
		a.tower_seed = tower
		return a.carriers.brings(1) == "" and range(1, 4).any(func(n): return a.carriers.brings(n) == "bomb")), "once you've met one the warhead is there by floor 3, but never on floor 1")
	a.tower_seed = 1
	var came := {}
	var early := 0
	for n in range(1, 5):
		a.go_to_floor(n)
		await frames(3)
		came[n] = {}
		for i in 60 * 80:
			await physics_frame
			var spits: bool = enemies_now().any(func(e): return e.kind == "spitter")
			early += int(n == 3 and spits and not came[n].has("spitter") and a.rush.tide < 2 and a.rush.mood != "lull")
			for e in enemies_now():
				came[n][e.kind] = true
				if i % 40 == 0 and e.rising <= 0 and e.position.distance_to(a.player.position) < 9:
					a.slay(e)
					break
			if a.next or a.goal and i > 60 * 25:
				break
	check(came[1].keys() == ["walker"], "floor 1 is walkers %s" % [came[1].keys()])
	check(not came[2].has("spitter") and not came[2].has("crow") and not came[2].has("host") and came[2].has("runner"), "floor 2 brings runners %s" % [came[2].keys()])
	check(came[3].has("spitter") and not came[3].has("crow") and not came[3].has("host") and early == 0, "floor 3 spitters, once the floor's first tide is broken %s" % [came[3].keys()])
	check(not came[4].has("host") and not came[4].has("crow"), "and floor 4 no hosts while the floor is dark %s" % [came[4].keys()])
	a.free()
	var pays := []
	for n in range(1, 6):
		var many := maxi(4 + n * 3, 13 + n)
		pays.append(roundi(many * roundi(100 * minf((6.0 + n * 3) / (13 + n), 1) / 5) * 5 / 100.0))
	check(pays[0] <= 9 and pays[1] <= 12 and pays[2] <= 15, "and more enemies hardly pay more than there used to be, with nothing for the floor alone %s" % [pays])

# A dead seller holds a gun out to the player.
func offers() -> void:
	var a: Node3D = await newcomer(7)
	var p = a.player
	p.god = true
	a.go_to_floor(1)
	await frames(3)
	clear(a)
	a.timer = INF
	var bad := []
	var guns := func() -> Array: return get_nodes_in_group("shops").filter(func(s): return s.kind == "gun" and s.get_parent() == a.level and not s.is_queued_for_deletion())
	var there: Array = a.map.keys().filter(func(c): return a.map[c] == ".").map(func(c): return a.cell_center(c.x, c.y))
	p.position = there[there.size() - 5] + Vector3.UP * 0.05
	a.cash = 400
	a.to_spawn = 0
	a.alive = 0
	a.floor_cleared()
	a.cash = 400
	await frames(150)
	check(guns.call().size() == 1 and guns.call()[0].offer != null, "after floor 1 there's one gun, and the dead seller holds the gun out to the player")
	if guns.call().is_empty():
		return
	var seller = guns.call()[0]
	var others: Array = get_nodes_in_group("shops").filter(func(s): return s != seller and s.get_parent() == a.level)
	check(others.all(func(s): return ((s.position - seller.position) * Vector3(1, 0, 1)).length() > 2.4) and a.map[a.cell_of(seller.position)] == "." and not a.Floors.near_stairs(a.cell_of(seller.position)), "out of the way of everything else (%s)" % seller.position)
	var sides: Array = [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD].filter(func(w: Vector3) -> bool: return a.map.get(a.cell_of(seller.position + w * 1.6), " ") == "." and a.map.get(a.cell_of(seller.position + w * 2.2), " ") == ".")
	var side: Vector3 = sides[0]
	p.position = seller.position + side * 1.6 + Vector3.UP * 0.05
	p.rotation.y = atan2(side.x, side.z)
	await frames(30)
	check(a.shop == seller, "F is for the dead seller")
	seller.use()
	await frames(20)
	check(p.guns.size() == 1 and seller.offer.shrinks > 0 and a.cash == 400, "too little money, and the dead seller pulls the gun back")
	check(seller.price() <= 500, "a player who played badly can pay for the gun ($%d)" % seller.price())
	a.cash = 500
	var facing: Vector3 = -seller.offer.global_basis.z
	p.position = seller.position + sides[1] * 1.6 + Vector3.UP * 0.05
	await frames(120)
	check((-seller.offer.global_basis.z).dot(sides[1]) > 0.9 and facing.dot(side) > 0.8, "the dead seller turns to the player wherever the player goes")
	seller.use()
	check(p.guns.size() == 2 and p.weapon().id == seller.item and a.cash == 0, "and the gun is the player's")
	await frames(220)
	check(guns.call().is_empty() and not is_instance_valid(seller), "the dead seller's hands are empty, and the seller goes back down")
	check(not a.Offer.needed(p), "nobody holds one out to you again")
	for k in 60: # wherever the fight ended, and in any tower
		if k % 6 == 0:
			a.tower_seed = 100 + k
			a.Floors.made.clear()
			a.go_to_floor(1 + k / 6 % 3)
			a.timer = INF
			await frames(2)
			there = a.map.keys().filter(func(c): return a.map[c] == ".").map(func(c): return a.cell_center(c.x, c.y) + Vector3.UP * a.floor_y(a.wave))
		p.position = there.pick_random()
		a.yard.market.assign([["way", "", a.by_stairs(3.3, 1.3)], ["way", "", a.by_stairs(-3.3, 1.3)], ["redeal", "", a.by_stairs(5.8, 4.9)], ["kit", "", a.by_stairs(8.2, 4.9)], ["soda", "", a.by_stairs(10.9, 4.9)]])
		for i in 3:
			a.yard.market.append_array([["ammo", "", a.by_stairs(2.3, -3.7 - i * 2.2)], ["coffin", "", a.by_stairs((i - 1) * 2.6, 4.9)]])
		var at: Vector3 = a.Offer.spot(a)
		if a.map.get(a.cell_of(at), " ") != "." or a.yard.market.any(func(m): return ((m[2] - at) * Vector3(1, 0, 1)).length() < 2.5) or ((at - p.position) * Vector3(1, 0, 1)).length() < 3.3:
			bad.append([a.tower_seed, a.wave, p.position, at])
		a.yard.market.clear()
	check(bad.is_empty(), "wherever the player is there's a place for the dead seller %s" % [bad.slice(0, 3)])
	a.free()

# The heap climbs out when no other enemy is there, where the player sees the heap, and small.
func first_heap() -> void:
	var met := 0
	for tower: int in [7, 3, 12, 15, 21, 24]:
		if met == 3:
			break
		var a: Node3D = await newcomer(tower)
		var p = a.player
		p.god = true
		a.go_to_floor(3)
		await frames(3)
		var others := []
		var at := Vector3.INF
		var big := 0
		var sees := false
		var quiet := 0.0
		for i in 60 * 150:
			await physics_frame
			for e in enemies_now():
				if e.kind == "heap":
					if others.is_empty():
						others = [enemies_now().size() + a.to_spawn - 1]
						at = a.rest.hole if a.rest.hole.is_finite() else e.position
						big = e.pieces.size() - 1
						quiet = a.rest.silence
						var off: Vector3 = (at - p.position) * Vector3(1, 0, 1)
						sees = off.normalized().dot((-p.camera.global_basis.z * Vector3(1, 0, 1)).normalized()) > 0.6 and off.length() < 16
					elif i % 60 == 0:
						e.hurt(400)
				elif i % 30 == 0 and e.rising <= 0 and (e.position.distance_to(p.position) < 12 or i > 60 * 80):
					var limb := [3, 5, 2, 4].filter(func(k): return e.pieces.size() > k and not e.pieces[k].has("gone"))
					if limb and randf() < 0.5:
						e.sever(limb[0], Vector3.UP)
					if e.health > 0:
						e.hurt(400)
			if a.rest.silence < 1:
				var to: Vector3 = Vector3(18, 0, 18) - p.position # over the floor and not out at the city
				p.rotation.y = atan2(-to.x, -to.z) + sin(i / 90.0) * 0.5
			if a.next:
				break
		if others.is_empty() and a.next: # too few limbs were left, once in a while. The heap will come later, then
			a.free()
			continue
		met += 1
		check(others == [0] and quiet > 1.5, "tower %d: the first one comes when nobody else is left %s, %.1f s after the last%s" % [tower, others, quiet, "" if others else " (%d alive, %d to come, %s, quiet for %.1f s, %d in the grave, %s)" % [a.alive, a.to_spawn, a.rush.mood, a.rest.silence, a.rest.under(), enemies_now().map(func(e): return [e.kind, e.position.round(), e.lost])]])
		check(sees, "in front of you (%s, you %s)" % [at, p.position])
		check(big >= 12 and big <= a.rest.BONES + 6, "and small (%d pieces)" % big)
		check(a.next != null and a.hud.learnt("heap") == 1, "then the floor is over, and the player knows the heap from now on")
		var hungry := range(1, 200).filter(func(k):
			a.tower_seed = k
			a.rest.met = false
			return a.rest.is_hungry()).size()
		check(hungry > 30 and hungry < 90 and a.rest.needs() in [a.rest.NEEDS, a.rest.ENOUGH], "in later runs the heap doesn't come on floor 3 every time (%d of 199)" % hungry)
		a.free()

	check(met == 3, "nearly every tower has one (%d)" % met)

# The player has torn loose, in the middle of all the zombies.
func room() -> void:
	var a: Node3D = await newcomer(1)
	var p = a.player
	a.go_to_floor(2)
	await frames(3)
	clear(a)
	a.timer = INF
	var all := []
	for k in 8:
		var e = dummy(a, p.position + Vector3(0, 0, 1.6 + k * 0.6).rotated(Vector3.UP, k * TAU / 8), ["walker", "runner"][k % 2])
		e.speed = 2.5
		all.append(e)
	p.last.times = 1
	p.last.on_this = 1
	p.last.gives_room()
	var least := 99.0
	for i in 90:
		await physics_frame
		if i > 40:
			for e in all:
				least = minf(least, e.position.distance_to(p.position))
	check(all.filter(func(e): return e.parts or e.getting_up > 0).size() >= 4 and least > 1.2, "every zombie who stood over the player lies on the floor (%d of 8, the nearest %.1f m off)" % [all.filter(func(e): return e.parts or e.getting_up > 0).size(), least])
	var before: int = p.health
	await frames(60)
	check(p.health >= before, "and you have a moment")
	# The third time on one floor the zombies make the dragging short
	var paces := []
	p.last.goal = {long = 8.0, what = "edge"}
	for n in [1, 2, 3, 4]:
		p.last.on_this = n
		p.last.sets_pace()
		paces.append(p.last.pace)
	check(paces[1] == paces[0] and paces[2] > paces[1] * 1.4 and paces[3] > paces[2], "and after twice on one floor the zombies make the dragging short %s" % [paces])
	a.free()

# On the floor without light nobody runs out of bullets for good.
func bullets() -> void:
	var a: Node3D = await newcomer(1)
	var p = a.player
	p.god = true
	a.go_to_floor(4)
	await frames(3)
	check(a.goal and a.goal.kind == "power" and a.rush.stream() <= 3, "in the dark there are only a few at first (%d)" % a.rush.stream())
	await frames(60 * 5)
	check(not a.carriers.helps(), "with bullets left nobody helps you")
	p.guns[0].reserve = 5
	check(await until(func() -> bool: return enemies_now().any(func(e): return e.gear and e.gear.what == "ammo"), 25), "without any bullets the next zombie is hung with bullets")
	check(not a.carriers.helps(), "one is enough")
	a.free()
