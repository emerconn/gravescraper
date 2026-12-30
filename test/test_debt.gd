extends "res://test/test_fps.gd"
# Enemies who climb back, and leaning out to look.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_debt.gd -- debt

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["debt"]: await debts()
		_: check(false, "pass debt after --")
	await finish()

# As far out as you lean.
func until_out(p) -> void:
	for i in 90:
		if p.ledge.over == 1:
			break
		await frames(1)

# Throwing zombies off is a loan (debt.gd), and so is leaning out to see which zombies climb back up (ledge.gd).
func debts() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	var d = a.debt
	a.rest.met = true # nothing climbs out of a grave here (test_heap.gd)
	a.rest.rose = 99
	a.timer = INF
	clear(a)
	a.wave = 1
	p.god = true
	var edge := an_edge(a)
	var at: Vector3 = edge[0]
	var out: Vector3 = edge[1]
	# Leaning out
	p.position = at
	look_along(p, out)
	await frames(5)
	check(p.ledge.over == 0, "standing at the edge you don't lean out by yourself")
	Input.action_press("forward")
	await frames(12)
	check(p.ledge.over == 0, "and not at once when the player walks into the edge")
	await frames(50)
	var eye: Vector3 = p.camera.global_position - p.position
	check(p.ledge.over == 1 and eye.dot(out) > 1.5 and not a.is_roof(p.camera.global_position) and a.is_roof(p.position), "walk on into the edge, and the player's head is out over the street while the player's feet stay (%.2f m)" % eye.dot(out))
	check(p.limbs.on == "rail" and p.limbs.out > 0.9, "with your free hand on the stone")
	Input.action_release("forward")
	await frames(12)
	check(p.ledge.over == 0 and absf(p.head.position.x) < 0.1 and absf(p.head.position.z) < 0.15, "let go, and you're back in a fifth of a second (%.2f)" % p.ledge.over)
	look_along(p, out, 1.2)
	await frames(40)
	check(p.ledge.over == 1, "looking steeply down leans the player out as well")
	var way: Vector3 = -p.camera.global_basis.z
	look_along(p, out, 1.5)
	await frames(10)
	way = -p.camera.global_basis.z
	check(way.dot(out) < -0.2, "and you can look at the wall under you (%.2f)" % way.dot(out))
	Input.action_press("back")
	await frames(8)
	check(p.ledge.over == 0, "a step back and you're in at once")
	Input.action_release("back")
	p.position = at
	await frames(40)
	p.god = false
	p.safe = 0.0
	p.hurt(5, p.position - out)
	check(p.ledge.over < 0.3, "a blow throws you back in")
	await frames(10)
	check(p.ledge.over == 0, "and you can't lean out again right away")
	p.god = true
	p.health = p.max_health
	a.hud.movement.value = 0.0
	await frames(60)
	check(p.ledge.over == 1 and p.camera.fov < 80.5, "without the automatic view movement, too")
	a.hud.movement.value = 1.0
	look_along(p, -out)
	await frames(20)
	check(p.ledge.over == 0, "you don't lean backwards")
	look_along(p, out)
	Input.action_press("lean_left")
	await frames(40)
	check(p.ledge.over == 1 and p.ledge.pipe.visible, "leaning (Q) at an edge in front takes the player out over the edge as well")
	Input.action_release("lean_left")
	await frames(15)
	check(p.ledge.over == 0 and not p.ledge.pipe.visible, "and back")
	p.position = at - out * 4
	look_along(p, out, 1.4)
	await frames(30)
	check(p.ledge.over == 0, "nor in the middle of the roof")

	p.position = at - out.cross(Vector3.UP) * 3
	look_along(p, (out + out.cross(Vector3.UP)).normalized())
	Input.action_press("forward")
	var most_out := 0.0
	for i in 60:
		await physics_frame
		most_out = maxf(most_out, p.ledge.over)
	Input.action_release("forward")
	check(most_out == 0 and p.position.distance_to(at - out.cross(Vector3.UP) * 3) > 2, "running along the parapet the player doesn't lean over the parapet")

	# The wall that the zombies climb is only solid while the player looks, and the wall isn't at the old place for even one step
	d.owe(2, 0)
	p.position = at - out * 4
	await frames(5)
	d.sleep()
	d.wall.position = at
	d.wall.get_child(0).shape.size = Vector3(4, 4, 4)
	d.wall.force_update_transform()
	p.position = at
	p.velocity = Vector3.ZERO
	look_along(p, out, 1.3)
	await frames(60)
	check(d.wall.collision_layer and p.ledge.over == 1 and p.position.distance_to(at) < 0.1, "lean out over the climbing zombies, and nothing pushes the player back in (%.2f m)" % p.position.distance_to(at))
	for r in d.climbing:
		if r.body:
			r.body.queue_free()
	d.climbing.clear()
	d.homes.clear()
	d.crept = 0.0
	d.sleep()
	p.position = at - out * 4
	await frames(30)

	# Who's on the list
	var tags := [0]
	var over := func(kind: String, does: Callable, lives: bool) -> void:
		var e = dummy(a, at + out * 3 + Vector3.DOWN * 5, kind)
		e.ground = a.floor_y(1)
		for i in 5000: # whether a zombie lives is in the zombie's tag
			tags[0] += 1
			e.tag = tags[0]
			if (hash(e.tag) % 100 < d.LIVES.get(kind, 0)) == lives:
				break
		does.call(e)
		await frames(25)
	await over.call("walker", func(e) -> void:
		e.wound(1, Vector3(0.15, 0.15, -0.15), 1)
		e.wound(0, Vector3(0, -0.05, -0.15), 40)
		e.sever(8, Vector3.UP), true)
	check(d.climbing[0].held and d.hanging(d.climbing[0]) and d.berth(d.climbing[0], 0, 1, {s = 0.0, low = -1.0, high = 1.0}).y < 9, "the first one ever has caught a ledge right below you")
	check(d.climbing.size() == 1 and d.lying.is_empty() and d.first == 1 and d.climbing[0].gone == 1 << 8 and d.climbing[0].holes.has(1) and d.climbing[0].holes[0].left < 1, "a zombie that fell off the roof is on the way back up, without the lost hand and with every hole")
	check(a.alive == 1, "and isn't one of this floor any more")
	await over.call("walker", func(_e) -> void: pass, false)
	check(d.climbing.size() == 1 and d.lying.size() == 1, "about half of the fallen zombies stay down there")
	await over.call("runner", func(e) -> void:
		e.sever(3, Vector3.UP)
		e.sever(10, Vector3.UP), true)
	await over.call("runner", func(e) -> void: e.pop(1), true)
	check(d.climbing.size() == 1, "without arms or a head nobody comes back")
	check(d.lying.size() >= 2, "but armless and headless zombies lie down there (%d)" % d.lying.size())
	for kind: String in ["summoner", "gargoyle", "floater"]:
		await over.call(kind, func(_e) -> void: pass, false)
	check(d.climbing.size() == 1, "summoners, gargoyles and floaters don't come back")
	for k in 40:
		d.note({tag = -k - 1, kind = "walker", look = 0, gone = 0, holes = {}, by = 0, wave = 1, lives = true, burnt = false, stuck = ""})
	d.note({tag = -5, kind = "walker", look = 0, gone = 0, holes = {}, by = 0, wave = 1, lives = true, burnt = false, stuck = ""})
	check(d.climbing.size() == d.MOST and d.lying.size() <= d.MOST, "never more than %d climbing zombies, and nobody twice (%d, %d)" % [d.MOST, d.climbing.size(), d.lying.size()])
	var due := []
	for n in range(1, 12):
		if d.due_on(n):
			due.append(n)
	check(1 not in due and 2 not in due and 5 not in due and 10 not in due and due, "the fallen zombies come two floors later or more, never on a boss's floor %s" % [due])
	d.climbing[3].wave = 4
	for r in d.climbing.duplicate():
		if r.wave == 1:
			d.climbing.erase(r)
			if r.body:
				r.body.queue_free()
	d.reckon()
	check(d.first == 4 and not d.due_on(3), "and once the first zombies are gone, two floors after the next (%d)" % d.first)

	# The column
	for r in d.climbing:
		if r.body:
			r.body.queue_free()
	d.climbing.clear()
	d.lying.clear()
	await frames(300) # until the last fallen zombie is down there
	a.wave = 3
	a.hud.known.heap = 1 # or floor 3 would belong to that
	a.tower_seed = no_derrick(a, 3)
	d.owe(12)
	a.wave = 1
	a.alive = 9
	check(d.left == 0 and d.climbing.all(func(r: Dictionary) -> bool: return r.state == "climbs"), "the climbing zombies are due")
	p.position = at
	look_along(p, out, 1.5)
	await frames(70)
	check(p.ledge.over == 1 and d.climbing.all(func(r: Dictionary) -> bool: return r.body and r.body.visible), "lean out and there the zombies are")
	var under: Array = d.climbing.map(func(r: Dictionary) -> float: return absf((r.body.position - at).dot(out.cross(Vector3.UP))))
	check(under.max() < 6 and d.climbing.all(func(r: Dictionary) -> bool: return r.body.position.y < a.floor_y(1) - 1.9 and not a.is_roof(r.body.position)), "on the wall under you, wherever that is (%.1f m aside at most)" % under.max())
	var before: Array = d.climbing.map(func(r: Dictionary) -> float: return r.down)
	await frames(120)
	check(range(12).all(func(k: int) -> bool: return d.climbing[k].down <= before[k] + 0.01) and d.climbing[8].down < before[8] - 0.2, "and the zombies come nearer while the player looks")
	var last: Dictionary = d.climbing[11]
	aim(p, last.body.pieces[0].mesh.global_position)
	var cash: int = a.cash
	d.let_go(last, out)
	check(a.cash == cash and d.climbing.filter(func(r: Dictionary) -> bool: return r.state == "falls").size() == 1, "a zombie that lets go falls, and the player has been paid for the zombie already")
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	p.cooldown = 0.0
	var top: Dictionary = d.climbing[0]
	for again in 8: # your gun wavers
		var there: Vector3 = top.body.pieces[0].mesh.global_position
		p.position += out.cross(Vector3.UP) * (there - p.position).dot(out.cross(Vector3.UP)) # right over the zombie, or the player would have to turn round to the wall, and turning takes the player back in
		look_along(p, out, 1.5)
		await frames(2)
		var to: Vector3 = there - p.camera.global_position
		p.camera.rotation.x = clampf(-PI / 2 - atan2(-to.dot(out), -to.y) - p.drift.x + p.ledge.nod(), -1.5, 1.5) # a little past straight down
		await frames(2)
		p.shots.shoot(p.weapon())
		await frames(1)
		if top.state == "falls":
			break
	check(top.state == "falls" and a.alive == 9, "shoot a zombie and the zombie lets go")
	await frames(60)
	var gone: int = d.climbing.filter(func(r: Dictionary) -> bool: return r.state == "falls").size() + d.lying.size()
	check(gone >= 3, "and takes others along (%d)" % gone)
	await frames(600)
	check(d.climbing.all(func(r: Dictionary) -> bool: return r.state == "climbs") and d.lying.size() == 12 - d.climbing.size(), "all the falling zombies end up in the street, for good (%d of 12)" % d.lying.size())
	p.position = at - out * 6
	look_along(p, out)
	await frames(130)
	check(d.climbing.all(func(r: Dictionary) -> bool: return not r.body or not r.body.visible) and d.wall.collision_layer == 0 and not d.lamp.visible, "when you don't look, nothing is there")

	# What an explosion on the roof does to the climbing zombies: nothing
	for r in d.climbing.duplicate():
		d.climbing.erase(r)
		if r.body:
			r.body.queue_free()
	d.owe(12)
	p.position = at - out * 4
	await frames(70)
	d.follow()
	for far: float in [0.3, 1.0]:
		a.blast(at - out * far + Vector3.UP * 0.4, 5.0, 200)
	await frames(30)
	check(d.climbing.all(func(r: Dictionary) -> bool: return r.state == "climbs") and d.climbing.size() == 12, "a bang on the roof doesn't get through the floor to the climbing zombies")

	# The usual zombies that climb over the edge, while the player is out there
	d.sleep()
	p.position = at
	look_along(p, out, 1.3)
	await frames(60)
	a.spawn_enemy("walker")
	var usual = get_nodes_in_group("enemies")[-1]
	for again in 60:
		if usual.below > 0:
			break
		usual.free()
		a.alive -= 1
		a.spawn_enemy("walker")
		usual = get_nodes_in_group("enemies")[-1]
	check(usual.below > 6 and usual.position.y < a.floor_y(1) - 5 and usual.vaults.dot(out) > 0.9 and usual.position.distance_to(at) < 14, "the usual zombies start far down on the wall under the player, not in thin air")
	var jumps := 0.0
	var last_place: Vector3 = usual.position
	for k in 60 * 9:
		await physics_frame
		jumps = maxf(jumps, usual.position.distance_to(last_place))
		last_place = usual.position
		if usual.rising <= 0:
			break
	check(usual.rising <= 0 and usual.below <= 0 and a.is_roof(usual.position) and jumps < 0.45, "climb up to the edge and over the edge, and never jump (%.2f m in a step at most)" % jumps)
	usual.free()
	a.spawn_enemy("runner")
	usual = get_nodes_in_group("enemies")[-1]
	usual.lands_at = at - out * 0.2
	usual.vaults = out
	usual.ground = a.floor_y(1)
	d.starts_below(usual)
	await frames(20)
	usual.hurt(9999)
	await frames(10)
	check(usual.health <= 0 and not usual.parts.is_empty(), "shoot a zombie down there and the zombie falls")
	look_along(p, out)
	await frames(500)
	for e in get_nodes_in_group("enemies"):
		e.free()
	a.alive = 9

	# Thrown down with the gravity gun a zombie may swing back in and lie on the stone, with the way down right through the stone
	p.position = at
	look_along(p, out, 1.42)
	await until_out(p)
	for off: float in [0.6, 0.75, 0.9]:
		var on_stone = dummy(a, at + out * off + Vector3.UP * 0.55)
		on_stone.throw_to(p.ledge.down(-p.camera.global_basis.z).slice(1), 100, false)
		await frames(300)
		check(not is_instance_valid(on_stone), "a zombie on the stone when the player throws the zombie down goes over the stone (%.2f m out)" % off)
		if is_instance_valid(on_stone):
			on_stone.free()
	look_along(p, out)
	await frames(30)

	# What goes down the side
	for how: String in ["a body", "a bang", "a grenade"]:
		for r in d.climbing.duplicate():
			d.climbing.erase(r)
			if r.body:
				r.body.queue_free()
		d.lying.clear()
		d.owe(12)
		p.position = at
		look_along(p, out)
		await frames(70)
		d.follow()
		d.snap()
		var hung: Vector3 = d.at_wall(d.homes[0], d.homes[0].s, 0)
		match how:
			"a body":
				var e = dummy(a, hung + out * 0.2 + Vector3.UP * 1.0)
				e.launch(Vector3.DOWN, 0)
				await frames(1)
				for b in e.parts:
					b.linear_velocity = Vector3.DOWN * 6
			"a bang":
				a.blast(hung + Vector3.DOWN * 4, 3.0, 200)
			"a grenade":
				var l = load("res://game/lob.gd").new()
				l.arena = a
				l.position = hung + out * 0.2 + Vector3.UP * 1.5
				l.velocity = Vector3.DOWN * 3
				l.lands = func(where: Vector3, _hit: Dictionary) -> void: a.blast(where, 4.0, 200)
				a.game.add_child(l)
		await frames(420)
		check(d.climbing.size() <= 7, "%s down the side clears most of the climbing zombies, unseen (%d of 12 left)" % [how, d.climbing.size()])
	for r in d.climbing.duplicate():
		d.climbing.erase(r)
		if r.body:
			r.body.queue_free()
	d.owe(12)
	d.follow()
	p.guns.assign([a.Guns.make("gravity")])
	p.loadout.equip(0)
	p.position = at
	var ball = dummy(a, at - out * 2.5)
	await frames(60)
	aim(p, ball.position + Vector3.UP)
	await click()
	await frames(20)
	var got: int = p.caught.size()
	look_along(p, out, 1.42)
	await frames(50)
	p.cooldown = 0.0
	p.shots.shoot(p.weapon())
	await frames(420)
	check(got >= 1 and p.ledge.over == 1 and not is_instance_valid(ball) and d.climbing.size() <= 7, "hold a zombie with the gravity gun, lean out and throw the zombie down the wall: the throw clears the wall (%d of 12 left, held %d, out %.1f, gone %s)" % [d.climbing.size(), got, p.ledge.over, not is_instance_valid(ball)])
	look_along(p, out)
	d.owe(12 - d.climbing.size())
	await frames(130)
	d.snap()
	a.city.kaboom.begin()
	await frames(400)
	check(d.climbing.all(func(r: Dictionary) -> bool: return r.state == "falls"), "and a KABOOM clears all the climbing zombies")
	await frames(700)
	check(d.climbing.is_empty() and d.lying.size() >= 12, "which leaves nobody on the wall")
	for e in get_nodes_in_group("enemies") + get_nodes_in_group("bodies"):
		e.free()
	d.lying.clear()

	# The night the fallen zombies arrive: in the open, inside and on a rig
	var floors := {} # one of each kind, that wants nothing else
	for n in range(6, 40):
		var what: String = a.Floors.shell(a.tower_seed, n) if n % 5 else "boss"
		if load("res://game/goals.gd").of(a.tower_seed, n):
			what = "goal"
		elif a.Floors.plan_of(a.tower_seed, n) == "crane": # there's no wall under the crane floor
			what = "crane"
		if not floors.has(what):
			floors[what] = n
	for what: String in ["goal", "boss"]:
		a.go_to_floor(floors[what])
		clear(a)
		d.owe(6)
		a.to_spawn = 0
		check(d.left > 0 and not d.comes(0.0) and d.phase == "", "nobody comes on a floor like %s" % what)
		for r in d.climbing.duplicate():
			d.climbing.erase(r)
			if r.body:
				r.body.queue_free()
	for where: String in ["open", "inside", "rig"]:
		var n: int = floors[where]
		a.go_to_floor(n)
		clear(a)
		a.to_spawn = 0
		a.timer = INF
		var over_shop := []
		for s in get_nodes_in_group("shops"): # you look at what's for sale
			p.position = s.global_position + s.global_basis.z * 0.95 + Vector3.UP * 0.05
			look_along(p, -s.global_basis.z, 0.95)
			await frames(25)
			if p.ledge.over > 0:
				over_shop.append(s.kind)
		check(over_shop.is_empty(), "you don't climb over what's for sale at the edge (%s) %s" % [where, over_shop])
		p.position = a.stairs_foot() - Vector3.UP * 1.55
		look_along(p, Vector3.FORWARD)
		d.owe(23)
		var were := {}
		for r in d.climbing:
			were[[r.kind, r.look, r.gone]] = were.get([r.kind, r.look, r.gone], 0) + 1
		var owed: Array = d.climbing.map(func(r: Dictionary) -> Array: return [r, [r.kind, r.look, r.gone]])
		var e = dummy(a, a.player.position + Vector3(0, 0, 0.5))
		a.alive = 5
		await frames(30)
		check(d.phase == "", "while there's enough to do the climbing zombies wait (%s)" % where)
		a.alive = 1
		await frames(3)
		check(d.phase == "hush" and a.to_spawn == 23 and a.alive == 1, "with one zombie left the floor goes quiet, and the climbing zombies belong to this floor (%s: %d to come)" % [where, a.to_spawn])
		check(e.harks > 2, "nobody moves")
		if where == "open":
			a.Crow.make_models()
			for kind: String in ["crow", "leech"]:
				a.spawn_enemy(kind)
			for restless in get_nodes_in_group("enemies").slice(-2):
				restless.rising = 0
				restless.position = p.position + Vector3(3, 0 if restless.kind == "leech" else 5, 3)
				if restless.kind == "leech":
					restless.show()
					restless.collision_layer = a.ENEMY
			await frames(20)
			var leech = get_nodes_in_group("enemies").filter(func(o) -> bool: return o.kind == "leech")[0]
			var was: Vector3 = leech.position
			await frames(100)
			var crow = get_nodes_in_group("enemies").filter(func(o) -> bool: return o.kind == "crow")[0]
			check(leech.position.distance_to(was) < 0.4 and crow.mood == "sit", "not even a parasite, and the crows sit down on the edge (%s)" % crow.mood)
			leech.free()
			crow.free()
		e.free()
		a.alive = 0
		a.enemy_died(dummy(a, Vector3(0, -50, 0))) # the last zombie, in the middle of the hush
		for left in get_nodes_in_group("enemies"):
			left.free()
		a.alive = 0
		await frames(60)
		check(not a.next, "killing the last zombie doesn't end the floor (%s)" % where)
		var most := 0
		for k in 60 * 25:
			await physics_frame
			most = maxi(most, a.alive)
			if d.climbing.size() == 3 and a.alive == a.CROWD:
				break
		check(d.taken.all(func(s: Array) -> bool: return s[1] != Vector3.ZERO), "all the returning zombies over the edge, and none out of a grave (%s)" % where)
		await frames(60)
		var back := get_nodes_in_group("enemies").filter(func(o) -> bool: return o.came_back)
		check(most == a.CROWD and back.size() == a.CROWD and a.to_spawn == 3 and d.climbing.size() == 3, "then the returning zombies are all there, %d at once, and %d hang on the edge until there's room (%s)" % [most, d.climbing.size(), where])
		var floor_at: float = a.floor_y(n)
		var lost := back.filter(func(o) -> bool: return o.position.y < floor_at - 3.6 or not a.is_roof(o.position) and o.rising <= 0 and not o.parts)
		check(lost.is_empty(), "every returning zombie is on the floor (%s) %s" % [where, lost.map(func(o) -> Vector3: return (o.position - Vector3.UP * floor_at).snappedf(0.1))])
		if where == "open": # the waiting zombies are right in front of the player
			for k in 600:
				if d.climbing.all(func(r: Dictionary) -> bool: return r.state == "waits"):
					break
				await physics_frame
			await frames(60)
			var one: Dictionary = d.climbing[0]
			for o in back:
				o.speed = 0.0
			p.position = one.spot[0] - one.spot[1] * 0.3
			look_along(p, one.spot[1])
			await frames(3)
			p.blow = 9.0
			p.blows.blow_lands()
			check(one.state == "falls" and a.to_spawn == 2, "hit a zombie that hangs on the edge, and the zombie lets go (%d to come)" % a.to_spawn)
			var hung: Array = d.climbing.filter(func(r: Dictionary) -> bool: return r.state == "waits").map(func(r: Dictionary) -> Node3D: return r.body)
			var feet: Array = hung.map(func(b: Node3D) -> float: return b.position.y) # not the head, which the zombie ducks when climbing up
			back.sort_custom(func(x: Node3D, y: Node3D) -> bool: return hung.map(func(b: Node3D) -> float: return b.position.distance_to(x.position)).min() < hung.map(func(b: Node3D) -> float: return b.position.distance_to(y.position)).min())
			var far = back.pop_back() # away from the hanging zombies, or the killed zombie falls over the edge and takes a hanging zombie along
			var who := [far.kind, far.look, a.Coop.gone_of(far)]
			were[who] = were.get(who, 0) - 1
			a.slay(far)
			var drops := 0.0
			for k in 60:
				await physics_frame
				for i in hung.size():
					if is_instance_valid(hung[i]) and hung[i].rising > 0.2:
						drops = maxf(drops, feet[i] - hung[i].position.y)
			check(hung.any(func(b: Node3D) -> bool: return is_instance_valid(b) and b.is_in_group("enemies")) and drops < 0.5, "and the next one just goes on climbing when there's room (%.2f m down at most)" % drops)
			p.position = a.stairs_foot() - Vector3.UP * 1.55
		for k in 25: # on a slow machine the last one needs longer to climb up
			if a.next and d.phase == "" and d.climbing.is_empty():
				break
			for o in get_nodes_in_group("enemies"):
				if o.came_back:
					var key := [o.kind, o.look, a.Coop.gone_of(o)]
					were[key] = were.get(key, 0) - 1
				a.slay(o)
			await frames(80)
		for o: Array in owed: # a body that went over the edge may have taken some hanging zombies along
			if o[0].state == "falls":
				were[o[1]] -= 1
		check(were.values().all(func(many: int) -> bool: return many == 0), "missing what the player had shot off (%s) %s" % [where, were.keys().filter(func(k: Array) -> bool: return were[k] != 0)])
		check(a.next != null and a.alive == 0 and a.to_spawn == 0 and d.climbing.is_empty() and d.phase == "", "and once the returning zombies are dead the floor is done (%s: %d alive, %d to come)" % [where, a.alive, a.to_spawn])

	# The player is leaning out when the zombies come
	a.go_to_floor(floors.open)
	clear(a)
	a.to_spawn = 0
	edge = an_edge(a)
	p.position = edge[0]
	look_along(p, edge[1], 1.3)
	d.owe(12)
	await frames(60)
	a.alive = 0
	while d.phase != "over":
		await physics_frame
	var here: Vector3 = p.position
	var out_for := 0.0
	var vanish := 0
	var shown: Array = d.climbing.map(func(r: Dictionary) -> Node3D: return r.body)
	while p.ledge.over > 0.5 and out_for < 3:
		var places := shown.map(func(b: Node3D) -> Vector3: return b.position)
		await physics_frame
		out_for += 1 / 60.0
		if p.ledge.over > 0.5:
			for k in shown.size():
				vanish += int(shown[k].position.distance_to(places[k]) > 0.6)
	await frames(40)
	check(out_for < 1.2 and p.ledge.over == 0 and p.position.distance_to(here) > 0.5, "leaning out you're thrown back in by a face (after %.1f s, %.1f m)" % [out_for, p.position.distance_to(here)])
	check(vanish == 0, "and no zombie vanishes from the wall while the player looks (%d)" % vanish)
	await frames(200)
	for o in get_nodes_in_group("enemies"):
		a.slay(o)
	await frames(100)
	check(a.next != null, "then the floor is done")

	# A runner whose leg the fall broke
	a.go_to_floor(floors.open)
	clear(a)
	a.to_spawn = 0
	a.timer = INF
	var hops = dummy(a, a.stairs_foot() - Vector3.UP * 1.5, "runner")
	hops.came_back = true
	hops.speed = 4.9
	hops.attack = 9.0
	var went := 0.0
	var top_speed := 0.0
	p.position = hops.position + Vector3(0, 0, 6)
	for k in 60 * 24: # eight seconds once held one rush too many
		p.position = hops.position + (p.position - hops.position).normalized().rotated(Vector3.UP, 0.01) * 6
		p.velocity = Vector3.ZERO
		await physics_frame
		var fast: float = Vector2(hops.velocity.x, hops.velocity.z).length()
		went += fast / 60
		top_speed = maxf(top_speed, fast)
	check(went / 24 < 4.9 and top_speed > 5.5, "a runner that came back comes in rushes, and the player can walk away from the runner (%.1f m/s, %.1f at most)" % [went / 24, top_speed])
	hops.free()

	# Left alone in the middle of the hush
	a.go_to_floor(floors.open)
	clear(a)
	a.to_spawn = 0
	d.owe(8)
	a.alive = 0
	await frames(60)
	check(d.phase == "hush", "the floor is quiet")
	a.go_to_floor(floors.inside)
	await frames(5)
	check(d.phase == "" and d.climbing.size() == 8 and d.unnoticed() == 0, "leave the floor in the middle of the hush, and the zombies are still on the wall")
	clear(a)
	a.to_spawn = 0
	a.alive = 0
	await frames(100)
	for r in d.climbing.duplicate(): # the player leans out, and all the zombies go
		d.let_go(r, Vector3.UP)
	await frames(30)
	check(a.to_spawn == 0 and a.next != null, "shoot every zombie off the wall while the floor is quiet, and the floor is done")
	a.free()

	# Around your grave
	a = load("res://game/arena.tscn").instantiate()
	a.tower_seed = 1
	a.Gore.at_once = true
	root.add_child(a)
	await frames(5)
	var g = a.hud.grave
	check(g.strewn.there.is_empty() and g.leaners[0].zombie.visible, "a new climb starts clean")
	a.wave = 3
	a.debt.owe(9, 2, false)
	a.debt.owe(4)
	a.playing = true
	await frames(5)
	a.playing = false
	await frames(40)
	check(g.how == "pause" and g.strewn.there.size() == 9 and not g.leaners[2].zombie.visible, "pause, and the zombies the player threw off lie around the player (%d)" % g.strewn.there.size())
	check(g.strewn.eyes.multimesh.visible_instance_count == 8, "and the eyes of the rest are on the tower")
	a.playing = true
	await frames(5)
	a.debt.owe(3, 2, false)
	a.game_over()
	await frames(int(g.FALLS[1] * 60) + 30)
	var late: int = g.strewn.there.size()
	await frames(60 * 6)
	check(late == 10 and g.strewn.there.size() == 12 and g.strewn.due.is_empty(), "dead, one or two more still come down (%d, then %d)" % [late, g.strewn.there.size()])
	a.free()
