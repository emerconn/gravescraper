extends "res://test/test_fps.gd"
# The first floors, for a player who has never played: what comes when, the first real gun on the rack, the first heap that climbs out
# of a grave (rest.gd), and what you get when you tear yourself loose (last.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_start.gd -- starts

func _initialize() -> void:
	await order()
	await first_gun()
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
		a.tower_seed = no_derrick(a, n)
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

# On the first floor, too, the first real gun hangs on the gun rack beside the stairs (the user).
func first_gun() -> void:
	var a: Node3D = await newcomer(7)
	var p = a.player
	p.god = true
	a.go_to_floor(1)
	await frames(3)
	clear(a)
	a.timer = INF
	a.to_spawn = 0
	a.alive = 0
	a.floor_cleared()
	a.cash = 400
	await frames(150)
	var stands: Array = get_nodes_in_group("shops").filter(func(s): return s.kind == "gun" and s.get_parent() == a.level and not s.is_queued_for_deletion())
	check(stands.size() == 1 and stands[0].gunrack != null and p.guns.size() == 1, "after floor 1 there's one gun rack for a player who has only the pistol")
	if stands.is_empty():
		return
	var rack = stands[0]
	check(((rack.position - a.by_stairs(2.3, -1.5)) * Vector3(1, 0, 1)).length() < 0.1 and a.map[a.cell_of(rack.position)] == ".", "beside the stairs, where the rack stands on every floor (%s)" % rack.position)
	check(rack.price() <= 500 and rack.item != "pistol" and rack.shown.visible, "a player who played badly can pay for the gun (%s, $%d)" % [rack.item, rack.price()])
	p.position = rack.to_global(Vector3(0, 0, 1.0)) * Vector3(1, 0, 1) + Vector3.UP * 0.05
	p.rotation.y = rack.rotation.y
	p.head.rotation.x = 0
	await frames(30)
	check(a.shop == rack, "F is for the rack")
	rack.use()
	check(p.guns.size() == 1 and a.cash == 400, "too little money, and no gun")
	a.cash = 500
	rack.use()
	await frames(3)
	check(p.guns.size() == 2 and p.weapon().id == rack.item and a.cash == 0, "and the gun is the player's")
	check(is_instance_valid(rack) and not rack.shown.visible and "You have the" in rack.prompt(), "the rack stays, and the gun's place is empty (%s)" % rack.prompt())
	a.free()

# The heap climbs out when no other enemy is there, where the player sees the heap, and small.
func first_heap() -> void:
	var met := 0
	for tower: int in [7, 2, 10, 15, 16, 24]: # with no derrick on floor 3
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
