extends "res://test/test_fps.gd"
# Crows, floaters, gargoyles, drones and the Apache.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_fliers.gd -- fliers

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["fliers"]:
			await crows()
			await floaters()
		["drones"]:
			await gargoyles()
			await drones()
			await gunships()
		_: check(false, "pass fliers or drones after --")
	await finish()

# No zombie lives without a head or a chest, however tough the zombie is or whatever drives the zombie on. A brute once walked about with neither.
func doomed(a, p) -> void:
	var walk_on := []
	for kind in ["brute", "walker", "necromancer"]:
		for wild in [0.0, 1.0]:
			for i in 2:
				stand_at(a, p, Vector3(18, 0, 3))
				a.alive = 50
				var e = dummy(a, Vector3(18, 0, 12), kind)
				e.max_health = 9000
				e.health = 9000
				if wild:
					e.excite(1.0)
				await frames(3)
				for k in 90:
					if not is_instance_valid(e) or e.health <= 0 or e.is_lost(i):
						break
					var s: Vector3 = e.pieces[i].size / 2
					e.wound(i, Vector3(randf_range(-s.x, s.x), randf_range(-s.y, s.y), randf_range(-s.z, s.z)), 60)
					await frames(2)
				await frames(4)
				if is_instance_valid(e) and e.health > 0:
					walk_on.append([kind, wild, ["chest", "head"][i], e.health])
	check(walk_on.is_empty(), "nobody lives without a head or a chest %s" % [walk_on])
	clear(a)

# What you carry on 3 and 4.
func drones() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	var kit = p.kit
	a.timer = INF
	stand_at(a, p, Vector3(18, 0, 7))
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	await frames(40)
	var press := func(key: String) -> void:
		Input.action_press(key)
		await frames(2)
		Input.action_release(key)
	await press.call("kit1")
	check(kit.how == "" and p.gun.visible, "with nothing in your pockets 3 does nothing")
	# From the stand
	a.wave = 1
	a.cash = 100000
	a.yard.open_market()
	var sized := []
	for thing: String in a.Shop.Kit.ALL: # on the plinth every pocket item has to have a size, or the item is drawn endlessly big, and nobody sees the item
		var plinth = a.yard.stand("kit", thing, Vector3(18, 0, 18), 0.0, 0.0)
		await frames(2)
		var wrong: Array = plinth.find_children("*", "Node3D", true, false).filter(func(n: Node3D) -> bool: return not n.global_transform.is_finite())
		if wrong:
			sized.append([thing, wrong.size()])
		var box := AABB() # what the player sees: the hidden searchlight of the Apache once made the Apache tiny
		for m: GeometryInstance3D in plinth.shown.find_children("*", "GeometryInstance3D", true, false):
			if m.is_visible_in_tree() and (m is MeshInstance3D or m.has_meta("size")): # copies say how big all copies together are
				var part: AABB = m.global_transform * (m.get_meta("size") if m.has_meta("size") else m.get_aabb())
				box = box.merge(part) if box else part
		var off: Vector3 = (box.get_center() - plinth.global_position) * Vector3(1, 0, 1)
		var big: float = box.size[box.size.max_axis_index()]
		if big < 0.7 or big > 2.1 or off.length() > 0.3:
			sized.append([thing, "%.2f m big, %.2f m off the middle" % [big, off.length()]])
		plinth.free()
	check(sized.is_empty(), "every pocket item floats over the plinth at the right size %s" % [sized])
	var stand = get_nodes_in_group("shops").filter(func(s): return s.kind == "kit")[0]
	for i in 3:
		stand.use()
	check(kit.have.count("drone") == 1 and a.cash == 100000 and stand.blocked() != "", "one free, and then the stand is empty for this floor (%s, $%d)" % [stand.blocked(), a.cash])
	stand.taken.clear() # as on the next floor
	stand.use()
	stand.taken.clear()
	stand.use()
	check(kit.have == ["drone", "drone"] and a.cash == 100000 - kit.ALL.drone.price and stand.blocked() != "", "on another floor the player buys one more, and two are all that fit $%d" % a.cash)
	check(stand.details().size() == 0 and stand.prompt().contains("3 or 4"), "and the stand says which keys (%s)" % stand.prompt())
	clear(a)
	# A parasite on the player's face while the drone comes out: the player still has the drone.
	await press.call("kit1")
	await frames(20)
	var bug = a.Leech.new()
	bug.arena = a
	bug.position = p.position
	a.game.add_child(bug)
	bug.rising = 0
	bug.latch()
	await frames(3)
	check(kit.how == "" and kit.have[0] == "drone" and p.grabbing.size() == 2 and p.leech == bug, "a parasite while the drone comes out, and the player still has the drone")
	bug.free()
	await frames(30)
	clear(a)
	p.god = true
	var longest := 0.0
	await press.call("kit1")
	check(kit.how == "drone" and p.hands_full(), "3 takes the drone out")
	while kit.how:
		await physics_frame
		await process_frame
		for arm in p.limbs.arms:
			if arm[0].visible:
				longest = maxf(longest, arm[0].basis.z.length())
	var q = kit.flying[-1]
	check(is_instance_valid(q) and kit.have == ["", "drone"] and p.grabbing.is_empty() and longest < 1.06, "and throws the drone up (arms %.2f)" % longest)
	await press.call("kit2")
	while kit.how:
		await physics_frame
	await frames(90)
	var two: Array = kit.flying.filter(func(d): return is_instance_valid(d))
	check(two.size() == 2 and two[0].position.distance_to(two[1].position) > 1.2 and kit.have == ["", ""], "and a second drone next to the first (%.1f m apart)" % (two[0].position.distance_to(two[1].position) if two.size() == 2 else -1.0))
	var left = dummy(a, Vector3(13, 0, 14))
	var right = dummy(a, Vector3(23, 0, 14))
	await frames(30)
	check(two[0].foe != two[1].foe and two[0].foe and two[1].foe, "the two drones don't both go for the same zombie")
	left.free()
	right.free()
	two[1].crash(Vector3.ZERO)
	await frames(3)
	var battery: float = q.left
	a.alive = 0
	await frames(60)
	check(q.left == battery and q.position.distance_to(p.position + Vector3.UP * q.HIGH) < 6, "the drone stays with the player, and saves the battery while no enemy is there")
	var waits = dummy(a, Vector3(18, 0, 16)) # upstairs, while the stairs are open
	await frames(60)
	check(q.left < battery - 0.5, "but the battery runs as soon as the drone shoots, whatever the floor is up to (%.1f s)" % (battery - q.left))
	waits.free()
	a.alive = 50 # or the floor would be over when the zombie dies
	var e = dummy(a, Vector3(18, 0, 16))
	e.max_health = 80
	e.health = 80
	var secs := 0.0
	while is_instance_valid(e) and e.health > 0 and secs < 12:
		await physics_frame
		secs += 1 / 60.0
	check(secs < 12, "the drone shoots a zombie dead (%.1f s)" % secs)
	q.left = 0.05
	await frames(10)
	check(not is_instance_valid(q) and kit.flying.filter(func(d): return is_instance_valid(d)).is_empty(), "and comes down when the battery is empty")
	# The other kind of drone: up, around, and into the thickest of the crowd.
	clear(a)
	a.alive = 50
	stand_at(a, p, Vector3(18, 0, 5))
	p.god = true
	var crowd := []
	for i in 7:
		crowd.append(dummy(a, Vector3(17 + i % 3, 0, 20 + i / 3)))
		crowd[i].health = 80
		crowd[i].max_health = 80
	var lone = dummy(a, Vector3(10, 0, 8))
	kit.have[0] = "kamikaze"
	await press.call("kit1")
	while kit.how:
		await physics_frame
	var d = kit.flying[-1]
	var top := 0.0
	var took := 0.0
	var out := 0.0
	var fastest := 0.0
	while is_instance_valid(d) and took < 20:
		top = maxf(top, d.position.y)
		out = maxf(out, Vector2(d.position.x - a.city.middle.x, d.position.z - a.city.middle.z).length())
		fastest = maxf(fastest, d.velocity.length())
		await physics_frame
		took += 1 / 60.0
	await frames(60)
	var dead := crowd.filter(func(e): return not is_instance_valid(e) or e.health <= 0).size()
	check(top > 130 and top < 163 and took < 8 and dead >= 6 and lone.health > 0, "a kamikaze drone climbs into the sky (%d m, friends see the drone up to 163) and comes down on the crowd (%.1f s, %d of 7 dead)" % [top, took, dead])
	check(out < 46 and fastest > 100, "the drone stays clear of the towers (%d m out) and slams down (%d m/s)" % [out, fastest])
	await doomed(a, p)
	# The Apache: a flare, up from below, round the roof, and away. Once until the Apache's time is up, and once until a KABOOM.
	for how in ["leaves", "KABOOM"]:
		clear(a)
		a.alive = 50
		stand_at(a, p, Vector3(18, 0, 12))
		p.god = true
		var prey := []
		for i in 6:
			prey.append(dummy(a, Vector3(14 + i * 1.5, 0, 25)))
			prey[i].health = 80
			prey[i].max_health = 80
		kit.have[1] = "apache"
		await press.call("kit2")
		while kit.how:
			await physics_frame
		var h = kit.flying[-1]
		check(is_instance_valid(h) and h.mood == "called" and not h.visible and is_instance_valid(h.flare), "a flare calls the Apache, and at first there's nothing to see")
		var deepest := 0.0
		var drawn := 0.0 # how hard everything that hangs is pulled towards the place where the Apache comes up
		var early := 0.0
		while h.mood in ["called", "rise"]:
			deepest = minf(deepest, h.position.y)
			var to: Vector3 = (h.place() - p.position) * Vector3(1, 0, 1)
			drawn = maxf(drawn, a.flutter.pull.dot(Vector2(to.x, to.z).normalized()))
			early += float(drawn > 2 and h.position.y < 0) / 60
			await physics_frame
		check(drawn > 2 and early > 0.7 and a.flutter.pull.length() < 0.5 and a.flutter.pushes[0][1] > 2, "everything that hangs is pulled to where the Apache comes up, %.1f s before, and then blown away from the Apache (%.1f)" % [early, drawn])
		check(h.visible and deepest < -15 and h.position.y > 7, "the Apache comes up from below the roof (%d to %.1f m)" % [deepest, h.position.y])
		var hit_wall := false
		var fired := 0
		for i in 60 * 7:
			await physics_frame
			fired = h.shots
			hit_wall = hit_wall or h.position.y < 6 or Vector2(h.position.x - a.city.middle.x, h.position.z - a.city.middle.z).length() > 53
		if how == "leaves": # the Apache's searchlight ends at a wall
			var lit: Vector3 = p.position + Vector3(0, 0, 3)
			var long := func() -> float:
				for i in 60:
					h.light_up(lit)
				return h.spot.position.distance_to(h.cone.global_position)
			var free_way: float = long.call()
			var up: Vector3 = h.cone.global_position - lit
			a.box(what_stands(a), lit + up * 0.4, Vector3(6, 6, 6), null) # wherever the Apache is
			await frames(2)
			var blocked: float = long.call()
			check(blocked < free_way * 0.85 and blocked < up.length() * 0.8 and (-h.cone.global_basis.z).normalized().dot(-up.normalized()) > 0.99, "the Apache's searchlight ends at a wall (%.0f m, and %.0f without a wall)" % [blocked, free_way])
			what_stands(a).free()
			await frames(2)
		var dead_now: int = prey.filter(func(e): return not is_instance_valid(e) or e.health <= 0).size()
		check(dead_now >= 4 and fired > 5 and not hit_wall and h.position.distance_to(p.position) < 45 and h.position.distance_to(p.position) > 18, "the Apache stays near the player but not in the player's face, clear of everything, and tears the zombies up (%d of 6 in 7 s, %d shots)" % [dead_now, fired])
		if how == "leaves": # the floor is cleared in the middle of a burst: the Apache stops shooting and waits for the player, however long the player takes
			clear(a)
			a.next = Node3D.new()
			h.firing = 1.0
			h.salvo = 2
			await frames(20)
			var spent: Array = [h.shots, h.left]
			await frames(60 * 40)
			check(is_instance_valid(h) and h.mood == "hunt" and spent == [h.shots, h.left], "between two floors the Apache doesn't shoot, and the Apache's time stands still")
			a.next.free()
			a.next = null
			h.left = 0.0
		else:
			h.swept(Vector3.BACK)
		var gone := 0.0
		var bars := []
		while is_instance_valid(h) and gone < 25:
			await physics_frame
			gone += 1 / 60.0
			if is_instance_valid(h) and absf(gone - (0.9 if bars.is_empty() else 1.6)) < 0.01:
				bars.append(a.hud.lasting().size())
		check(bars == [1, 0], "a second later the Apache's bar is gone too %s" % [bars])
		check(gone < 22, "%s, and the Apache is gone (%.1f s)" % [how, gone])
	a.free()

# Three in the air at once.
func gunships() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	a.timer = INF
	a.wave = 1
	clear(a)
	p.position = Vector3(18, 0, 16)
	p.god = true
	var all := []
	for k in 3:
		var h = p.kit.Gunship.new()
		h.arena = a
		h.position = p.position + Vector3.UP
		a.game.add_child(h)
		all.append(h)
		await frames(50)
	for k in 6:
		dummy(a, Vector3(10 + k * 2, 0, 12))
	var least := INF
	var most := 0.0
	var leans := 0.0
	for i in 60 * 16:
		await physics_frame
		if all.any(func(h) -> bool: return h.mood != "hunt"):
			continue
		for k in 3:
			least = minf(least, all[k].position.distance_to(all[(k + 1) % 3].position))
			most = maxf(most, ((all[k].position - p.position) * Vector3(1, 0, 1)).length())
			leans = maxf(leans, rad_to_deg(all[k].basis.y.angle_to(Vector3.UP)))
	check(least > 14 and most < 52, "three Apaches keep out of each other's way (%.0f m at least) and near you (%.0f m at most)" % [least, most])
	check(leans > 8 and leans < 52, "and lean into the way the Apaches fly (%.0f degrees)" % leans)
	# A parasite comes at the player out of a crowd: the parasite got to the player's face 38 times out of 40, because the Apaches went on shooting at the nearest zombie
	for h in all.slice(1):
		h.free()
	var h = all[0]
	var got := 0
	for k in 6:
		clear(a)
		h.left = 99
		h.next_rocket = 99
		h.salvo = 0
		a.alive = 50
		for i in 9:
			var w = dummy(a, p.position + Vector3(sin(i * 0.7) * (4 + i % 4), 0, cos(i * 0.7) * (4 + i % 4)))
			w.attack = 99
		await frames(90 + k * 7)
		var bug = a.Leech.new()
		bug.arena = a
		bug.position = p.position + Vector3(k * 2 - 5, 0.1, -9)
		a.game.add_child(bug)
		for i in 60 * 6:
			await physics_frame
			if not is_instance_valid(bug) or bug.health <= 0 or bug.on:
				break
		got += int(not is_instance_valid(bug) or bug.health <= 0)
	check(got >= 4, "an Apache shoots a parasite before any other enemy, before the parasite is on the player's face (%d of 6)" % got)
	# The flare that calls the Apache burns, sputters, and is gone
	clear(a)
	var stick := Node3D.new()
	stick.position = p.position + Vector3(0, 0.1, -4)
	a.game.add_child(stick)
	var flare = p.kit.Gunship.Flare.lit(stick, a, "red")
	var puffs: int = a.bits.smoke.next
	await frames(60)
	check(flare.light.light_energy > 2 and posmod(a.bits.smoke.next - puffs, a.Bits.PUFFS) > 10, "a flare lights up what's around the flare, and smokes (%.1f)" % flare.light.light_energy)
	await frames(int(60 * (flare.BURNS + flare.DIES + flare.AFTER)))
	check(not is_instance_valid(flare), "and burns out")
	stick.free()
	a.free()

func crows() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	a.timer = INF
	a.wave = 3
	stand_at(a, p, Vector3(18, 0, 3))
	a.carriers.came = true
	var all_crows := func() -> Array: return get_nodes_in_group("crows")
	var bird := func(at: Vector3, mood := "circle"): # a crow with the crow's middle there
		a.spawn_enemy("crow")
		var c = all_crows.call()[-1]
		c.position = at + Vector3.DOWN * c.MID
		c.velocity = Vector3.ZERO
		c.rest = 99.0
		c.turn_to(mood)
		return c
	p.god = true
	for i in 6:
		a.spawn_enemy("crow")
	var far: float = all_crows.call().map(func(c): return c.position.distance_to(p.position)).min()
	var behind := []
	var aside := 0.0 # of where the player looks, where the crows hang before a dive
	var dives := 0
	var together := 0
	var was := {}
	for i in 60 * 40:
		await physics_frame
		p.rotation.y += 0.004
		if i > 60 * 30:
			a.flock.gap = 0 # as eager as crows get
		var busy := 0
		for c in all_crows.call():
			busy += int(c.mood in ["hover", "dive", "claw"])
			if c.mood == "hover" and was.get(c) != "hover":
				dives += 1
				if (c.position - p.position).dot(-p.basis.z) <= 0:
					behind.append(c.position - p.position)
			if c.mood == "dive" and was.get(c) == "hover":
				aside = maxf(aside, ((c.position - p.position) * Vector3(1, 0, 1)).angle_to(-p.basis.z))
			was[c] = c.mood
		together = maxi(together, busy)
	check(far > 20 and dives > 7, "crows come in from far away and dive (%d m, %d dives in 40 s)" % [far, dives])
	check(behind.is_empty() and together == 1, "never from behind you, and one at a time on low floors %s" % [behind])
	check(aside < 1, "the crows hang where the player is looking first (%d degrees aside at most)" % rad_to_deg(aside))
	check(all_crows.call().size() == 6 and all_crows.call().all(func(c): return c.position.distance_to(p.position) < 16), "and none gets lost")

	var waited := 0 # until the next one comes, when you've just killed one
	a.flock.gap = 0
	for c in all_crows.call():
		c.turn_to("circle")
	all_crows.call()[0].hurt(100)
	while all_crows.call().all(func(c): return c.mood not in ["hover", "dive"]) and waited < 900:
		waited += 1
		await physics_frame
	check(waited > 60 * 3 and waited < 900, "kill a crow and the next crow takes a while (%.1f s)" % (waited / 60.0))
	var crowd := []
	for n in [3, 7, 9, 11, 21]:
		crowd.append(a.Crow.many(n) * clampi((n - a.RARE.crow.floor) / a.RARE.crow.every + 1, 0, a.RARE.crow.most))
	check(crowd[0] >= 3 and crowd[1] <= 8 and crowd[-1] <= 18, "a few crows on low floors, and never a swarm %s" % [crowd])

	# One dive
	for how in ["stand", "dodge", "wall"]:
		stand_at(a, p, Vector3(18, 0, 3))
		p.god = false
		var c = bird.call(Vector3(18, 3.3, 9.2))
		c.warn()
		var wall: StaticBody3D
		var waits := 0
		while c.mood in ["hover", "dive"] and waits < 300:
			await physics_frame
			waits += 1
			if how == "dodge" and c.mood == "dive" and c.since > 0.25 and p.dodged > 1:
				p.dodge(Vector2.UP) # right through the crow
			if how == "wall" and c.mood == "dive" and not wall:
				a.box(a.game, Vector3(18, 1.5, 5), Vector3(4, 3, 0.4), null)
				wall = a.game.get_node("solid1")
		if how == "stand":
			check(p.health == 100 - c.DAMAGE and c.mood == "claw" and waits > 50, "a diving crow hits the player, a second after the warning (%d health, %.1f s)" % [p.health, waits / 60.0])
			await frames(60)
			check(p.health == 100 - c.DAMAGE and c.mood in ["climb", "circle"], "once, and then the crow leaves")
		elif how == "dodge":
			check(p.health == 100 and c.mood == "climb", "a dodge makes the crow miss")
		else:
			check(p.health == 100 and c.mood in ["tumble", "down"], "a wall stops the crow")
			await frames(40)
			check(c.mood == "down" and c.position.y + c.MID < 0.8, "and the crow lies on the floor (%.1f m high)" % (c.position.y + c.MID))
			wall.free()
			await frames(240)
			check(c.mood == "circle" and c.position.y + c.MID > 4, "then the crow takes off again")

	# Every gun, in the air and overhead
	var hard := []
	var slow := []
	for id in a.Guns.ALL:
		for i in 4: # near and overhead, then forged once and twice
			var at := Vector3(18, 1.7, 6) if i == 0 else Vector3(18, 3.4, 4.6) if id == "scythe" else Vector3(18, 7, 8) # a blade has to reach the crow
			stand_at(a, p, Vector3(18, 0, 3))
			p.guns.assign([a.Guns.make(id, maxi(i - 1, 0))])
			p.loadout.equip(0)
			a.alive = 5
			var c = bird.call(at)
			await frames(2) # until shots find the crow there
			var shots := 0
			while is_instance_valid(c) and c.health > 0 and shots < 12:
				if c.held <= 0 and c.impact == 0:
					c.position = at + Vector3.DOWN * c.MID
					c.velocity = Vector3.ZERO
				aim(p, c.middle())
				p.draw = 1.0
				p.shots.shoot(p.weapon())
				shots += 1
				for k in 70 if id == "gravity" else 40 if id in ["bow", "crossbow"] else 14:
					await physics_frame
					if is_instance_valid(c) and c.held <= 0 and c.impact == 0:
						c.position = at + Vector3.DOWN * c.MID
						c.velocity = Vector3.ZERO
			if is_instance_valid(c) and c.health > 0 or a.alive != 5:
				hard.append([id, i, shots, a.alive])
			elif shots > (2 if id in ["gravity", "freeze", "sawed_off"] else 1): # buckshot can go past the crow
				slow.append([id, i, shots])
	check(hard.is_empty(), "every gun kills a crow, near and overhead, forged or not %s" % [hard])
	check(slow.is_empty(), "with one shot %s" % [slow])
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)

	# What else kills crows
	stand_at(a, p, Vector3(18, 0, 3))
	var c = bird.call(Vector3(18, 1.4, 5))
	p.blows.blow_lands()
	check(not is_instance_valid(c) or c.health <= 0, "so does the butt of a gun")
	for thing in get_nodes_in_group("gibs"):
		thing.remove_from_group("gibs")
		thing.free()
	c = bird.call(Vector3(18, 5, 8))
	c.recent = 30
	c.hurt(30)
	check(get_nodes_in_group("gibs").size() > 0, "what's left of the crow falls (%d parts)" % get_nodes_in_group("gibs").size())
	await frames(150)
	check(get_nodes_in_group("gibs").any(func(g): return g.position.y < 1), "down to the floor") # now and then a wing ends up on a wall
	var gib = get_first_node_in_group("gibs")
	aim(p, gib.position)
	var hit: Array = p.shots.trace((gib.position - p.camera.global_position).normalized(), 0).dead
	check(not hit.is_empty(), "where the player can still shoot the part")
	for k in 3:
		bird.call(Vector3(17 + k, 4, 8))
	a.blast(Vector3(18, 4, 8), 3, 100)
	await frames(10)
	check(all_crows.call().is_empty(), "an explosion kills all the crows")
	c = bird.call(Vector3(18, 1.4, 7))
	c.stagger(Vector3.BACK, 6)
	check(c.mood == "tumble", "shoved, the crow tumbles")
	var summoner = dummy(a, Vector3(18, 0, 14), "summoner")
	summoner.attack = 0.0
	await frames(120)
	check(c.frenzy > 0, "a summoner works on crows")

	# A crow out of everybody's reach comes back alone.
	for at: Vector3 in [Vector3(18, -9, 9), Vector3(300, 40, 9)]:
		stand_at(a, p, Vector3(18, 0, 3))
		c = bird.call(at)
		var stuck := true
		for i in 60 * 14:
			await physics_frame
			stuck = stuck and c.position.distance_to(at) < 5
			if stuck:
				c.position = at
				c.velocity = Vector3.ZERO
		check(c.sees and c.position.distance_to(p.position) < 16 and c.position.y > 3, "a crow lost at %s comes back" % at)

	# Dying with claws in your face
	stand_at(a, p, Vector3(18, 0, 3))
	p.health = 1
	for k in 3:
		bird.call(Vector3(16 + k * 2, 6, 8))
	c = bird.call(Vector3(18, 3.3, 9.2))
	c.warn()
	for i in 200:
		await physics_frame
		if p.down:
			break
	check(p.last.how != "" and p.down and c.mood == "claw", "a crow can be the end of you")
	await frames(20)
	check(c.mood == "climb", "the crow lets go at once")
	await frames(240)
	check(all_crows.call().size() == 4 and all_crows.call().all(func(o): return o.mood == "circle" and o.position.y > 3) and a.flock.parts.body.multimesh.visible_instance_count == 4, "and all the crows circle over the player's body")
	a.free()
	await crows_among_walls()

# Puts the player where the player sees the given place, some eight metres away, unless the player sees the place well already.
func goes_after(a, p, to: Vector3) -> void:
	var eyes := Vector3.UP * 1.6
	if p.position.distance_to(to) < 14 and a.ray(p.position + eyes, to, a.WORLD).is_empty():
		return
	var best := Vector3.INF
	for c: Vector2i in a.map:
		var at: Vector3 = a.cell_center(c.x, c.y) + Vector3.UP * a.floor_y(a.wave)
		if a.map[c] == "." and absf(at.distance_to(to) - 8) < absf(best.distance_to(to) - 8) and a.ray(at + eyes, to, a.WORLD).is_empty():
			best = at
	if best.is_finite():
		p.position = best
		p.velocity = Vector3.ZERO
		await frames(3) # the eyes arrive a frame or two later

# A statue that only moves when you don't look.
func gargoyles() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	a.go_to_floor(range(12, 40).filter(func(n: int) -> bool: # under the sky, as in the game: the freeze ray breaks no ceiling, and never got at a gargoyle above a ceiling
		return n % 5 and a.Floors.shell(1, n) == "open" and a.Floors.plan_of(1, n) != "crane" and a.Floors.generate(1, n).values().count("#") > 20)[0])
	a.timer = INF
	a.carriers.came = true
	await frames(5)
	var home: Vector3 = p.position
	var climbs_up := func() -> void: # the dive throws the player over the edge, and a player who hangs there only hits the wall
		if p.edge.how or p.flight.how:
			p.edge.ends()
			p.flight.ends()
			p.position = home
			p.velocity = Vector3.ZERO
	var fresh := func(sits := true) -> Node3D:
		clear(a)
		climbs_up.call()
		for thing in get_nodes_in_group("bodies") + get_nodes_in_group("gibs"):
			thing.free()
		a.alive = 1 # or the floor would be over
		p.health = 100
		p.safe = 0
		p.dodged = 9.0
		p.velocity = Vector3.ZERO
		a.spawn_enemy("gargoyle")
		var g = get_nodes_in_group("enemies")[-1]
		if sits:
			g.position = g.to_at
			g.be("perch")
			g.since = 0.6
		return g
	var stare := func(g: Node3D) -> void: aim(p, g.chest())
	var away := func(g: Node3D) -> void: aim(p, p.camera.global_position * 2 - g.chest())
	# The gargoyle comes flying, and sits down where the gargoyle can see the player
	var g = await fresh.call(false)
	check(g.mood == "fly" and g.position.distance_to(g.to_at) > 20, "a gargoyle comes from outside")
	for i in 60 * 4:
		await physics_frame
		if g.mood == "perch":
			break
	check(g.mood == "perch" and g.position.y > g.ground + 3.9 and g.can_dive(), "and sits on a wall with you in sight")
	# Look at the gargoyle, and the gargoyle is a statue
	g = await fresh.call()
	var turns := func(e) -> Array: return e.pieces.map(func(piece): return piece.node.transform) + [e.position, e.rotation]
	stare.call(g)
	await frames(3)
	var was: Array = turns.call(g)
	for i in 60 * 5:
		stare.call(g)
		await physics_frame
	check(turns.call(g) == was, "the gargoyle doesn't move while the player looks at the gargoyle")
	var moved := 0
	for i in 60 * 5:
		away.call(g)
		await physics_frame
		if g.mood != "perch" or turns.call(g) != was:
			moved = i
			break
	check(moved > 10, "but the gargoyle does move when the player looks away (after %.1f s)" % (moved / 60.0))
	# The dive: a warning first, whether you look or not
	for how: String in ["stand", "dodge"]:
		g = await fresh.call()
		g.patience = 5
		g.provoked = true
		var warned := 0
		var full: int = g.crust
		for i in 60 * 12:
			away.call(g)
			await physics_frame
			warned += int(g.mood == "wake")
			if how == "dodge" and g.mood == "dive" and g.position.distance_to(p.position) < 4.5 and p.dodged > 1:
				p.stamina = 1.0
				p.dodge(Vector2.RIGHT)
			if g.mood == "stuck":
				break
		check(g.mood == "stuck" and warned > 65, "the gargoyle warns the player for a while and dives (%.1f s)" % (warned / 60.0))
		if how == "stand":
			check(p.health < 75 and p.health > 40 and g.crust == full, "the gargoyle hits hard if the player stands there (%d health)" % p.health)
			for i in 60 * 14:
				p.health = 100
				await physics_frame
				if g.mood == "perch":
					break
			check(g.mood == "perch", "fights on foot, and then flies back up")
		else:
			check(p.health == 100 and g.crust < full * 0.7, "dodge, and the gargoyle breaks the gargoyle's own stone (%d of %d)" % [g.crust, full])
	# Stone first, then flesh
	g = await fresh.call()
	var before: int = g.health
	g.hurt(g.crust_full - 1)
	check(g.health == before and g.crust == 1 and g.seams.all(func(s): return s.visible), "the gargoyle's stone takes everything, and cracks")
	var stone: Mesh = g.pieces[0].mesh.mesh
	g.hurt(500)
	check(g.health == before and g.crust <= 0 and g.pieces[0].mesh.mesh != stone, "until the stone bursts off")
	g.hurt(1)
	check(g.health == before - 1, "then the gargoyle bleeds")
	g.hurt(9999)
	await frames(4)
	check(g.health <= 0 and a.alive == 1 and not g.parts.is_empty() and g.wings.is_empty(), "and falls off the wall, without wings")
	# Every gun works on the gargoyle
	var hard := []
	var again := []
	var todo: Array = a.Guns.ALL.keys()
	while todo: # each gun three times if need be: some guns blow the gargoyle up on top of a wall, where the player can't see the gargoyle
		var id: String = todo.pop_front()
		g = await fresh.call()
		p.guns.assign([a.Guns.make(id, 2)])
		p.loadout.equip(0)
		p.god = true
		var shots := 0
		while is_instance_valid(g) and g.health > 0 and shots < 150: # the nail gun and the minigun have small shots
			climbs_up.call()
			await goes_after(a, p, g.parts[0].position if g.parts else g.chest()) # a shotgun throws the gargoyle 20 metres away, or behind a wall
			if not is_instance_valid(g): # dead on the way there
				break
			if id == "scythe": # that takes one at your feet
				g.be("ground")
				g.stay = 9
				g.position = p.position - p.basis.z * 1.6
				g.position.y = g.ground
			if g.parts:
				aim(p, g.parts[0].position)
			else:
				aim(p, g.chest())
			if id == "gravity" and p.caught: # onto the floor, as any player would. Out over the edge the gargoyle only flies back
				aim(p, p.position - p.basis.z * 5)
			p.draw = 1.0
			p.shots.shoot(p.weapon())
			p.loadout.fill(p.weapon())
			shots += 1
			await frames(50 if id == "gravity" else 14)
		if a.alive != 1 or is_instance_valid(g) and g.health > 0:
			if again.count(id) < 2:
				again.append(id)
				todo.append(id)
			else:
				hard.append([id, shots, a.alive, g.mood if is_instance_valid(g) else "gone", g.position if is_instance_valid(g) else Vector3.ZERO])
		p.god = false
	check(hard.is_empty(), "every gun kills a gargoyle %s" % [hard])
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	g = await fresh.call()
	g.chill(1.0, 1, 100)
	check(g.frozen > 0, "the gargoyle can be frozen")
	g.hurt(1)
	check(g.health <= 0 and a.alive == 1, "and then the gargoyle shatters")
	g = await fresh.call()
	g.swept(Vector3.RIGHT)
	await frames(150)
	check(a.alive == 1, "a KABOOM takes the gargoyle along")
	# The gargoyle never keeps a floor from ending: the gargoyle comes for the player wherever the player stands and looks
	for n: int in [12, 13, 14, 16]:
		a.go_to_floor(n)
		a.timer = INF
		await frames(5)
		g = await fresh.call(false)
		p.god = true
		var dives := 0
		var outside := 0
		var last := ""
		for i in 60 * 60:
			await physics_frame
			if i % 240 < 120:
				stare.call(g)
			dives += int(g.mood == "dive" and last != "dive" or g.mood == "ground" and last != "ground")
			last = g.mood
			outside += int(g.mood in ["ground", "stuck"] and not a.is_roof(g.position))
		check(dives >= 3 and outside < 30, "the gargoyle keeps coming on floor %d (%d times in a minute, %d steps outside)" % [n, dives, outside])
		p.god = false
	a.free()

func floaters() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	a.timer = INF
	a.wave = 9
	a.carriers.came = true
	var rains := func() -> Array: return a.game.get_children().filter(func(n): return n.get_script() == a.Downpour)
	var bag := func(at: Vector3): # a floater already full, with the feet there
		var e = dummy(a, at, "floater")
		e.air = 1.0
		e.health = 170
		e.max_health = 170
		return e
	var dry := func() -> void:
		clear(a)
		for r in rains.call():
			r.free()
		for b in get_nodes_in_group("bodies"):
			b.free()

	# The floater alone: out of the grave, up, over to the player, and then the floater bursts
	for walks in [false, true]:
		dry.call()
		stand_at(a, p, Vector3(18, 0, 3))
		a.spawn_enemy("floater")
		var e = get_nodes_in_group("enemies")[-1]
		e.position = Vector3(18, -a.Enemy.DEPTH, 11)
		var up := 0.0
		var warned := 0
		var waits := 0
		while is_instance_valid(e) and waits < 60 * 25:
			await physics_frame
			waits += 1
			if is_instance_valid(e):
				up = maxf(up, e.position.y)
				warned += int(e.fuse > 0)
				if walks and warned == 30:
					p.position = Vector3(18, 0, 9)
		check(up > 1.6 and warned > 90 and waits < 60 * 22, "a floater rises, comes over you and bursts, with a warning (%.1f m up, %.1f s of %.1f)" % [up, warned / 60.0, waits / 60.0])
		await frames(60)
		check(p.health == 100 if walks else p.health < 75 and p.health > 55, "the player can walk out from under the floater" if walks else "and that hurts (%d health)" % p.health)

	# Over the others
	dry.call()
	stand_at(a, p, Vector3(18, 0, 3))
	var e = bag.call(Vector3(18, 2, 14))
	var under := []
	for k in 3:
		under.append(dummy(a, Vector3(17 + k, 0, 14)))
		under[-1].health = 195
		under[-1].max_health = 195
	var by = dummy(a, Vector3(23, 0, 14))
	var second = bag.call(Vector3(19.5, 2, 15))
	var living: int = a.alive
	e.hurt(1000)
	check(rains.call().size() == 1 and p.health == 100, "shot, the floater bursts")
	await frames(60)
	check(under.all(func(w): return not is_instance_valid(w) or w.health <= 0) and by.health == 100000, "and the acid kills the zombies below, nobody else")
	check(not is_instance_valid(second) and a.alive == living - 5, "another floater next to the first goes too, and all the dead count (%d left of %d)" % [a.alive, living])
	by.position = Vector3(18, 0, 14)
	await frames(60)
	check(by.health < 100000, "the pool goes on burning")
	await frames(60 * 7)
	check(rains.call().is_empty(), "until the pool dries up")

	# Holes
	dry.call()
	stand_at(a, p, Vector3(18, 0, 3))
	e = bag.call(Vector3(18, 2, 9))
	e.health = 100000
	await frames(5)
	aim(p, e.belly())
	var hit: Dictionary = p.shots.trace((e.belly() - p.camera.global_position).normalized(), 0).hits[0]
	check(hit.piece == 0, "the floater's belly is what the shot hits")
	p.shots.deal(hit, p.weapon().stats, -p.camera.global_basis.z, 35)
	check(not e.holes.is_empty(), "a shot makes a hole")
	await frames(60)
	check(e.position.z > 9.7, "and the gas pushes the floater away (%.1f m)" % (e.position.z - 9))
	for i in [2, 4]:
		e.sever(i, Vector3.UP)
		e.lose(i)
	await frames(60)
	check(e.position.y > 1.5 and not e.crawling and e.toppling <= 0, "the floater doesn't need legs")

	# In the head
	dry.call()
	e = bag.call(Vector3(18, 2, 9))
	await frames(5)
	living = a.alive
	e.hurt(200, true)
	check(rains.call().is_empty() and e.leaking and a.alive == living - 1, "a headshot lets the gas out")
	var far := 0.0
	for i in 60 * 4:
		await physics_frame
		if not is_instance_valid(e):
			break
		far = maxf(far, e.belly().distance_to(Vector3(18, 3.7, 9)))
	check(far > 2 and is_instance_valid(e) and not e.parts.is_empty() and rains.call().is_empty(), "the floater whizzes about, and ends up as a body (%.1f m)" % far)
	if is_instance_valid(e) and e.can_rise():
		e.rise_again()
		await frames(120)
		if is_instance_valid(e): # the floater can stagger off the roof
			check(e.empty and e.position.y < 0.5, "raised, the floater only walks")
			e.hurt(1000)
		check(rains.call().is_empty(), "and has nothing left to burst with")
	else:
		check(false, "a necromancer can raise the floater")

	# Ice
	dry.call()
	e = bag.call(Vector3(18, 2, 9))
	await frames(5)
	e.chill(1.0, 1, 100)
	check(e.frozen > 0, "the floater can be frozen")
	await frames(60)
	check(e.health <= 0 and rains.call().is_empty(), "and then the floater falls and shatters")

	# Every gun
	var hard := []
	var todo := [] # each gun twice if need be: some guns throw the floater where the player can't see the floater
	for id in a.Guns.ALL:
		todo.append_array([[id, 0, 2], [id, 1, 2]])
	while todo:
		var one: Array = todo.pop_front()
		var id: String = one[0]
		var level: int = one[1]
		dry.call()
		stand_at(a, p, Vector3(18, 0, 3))
		p.guns.assign([a.Guns.make(id, level)])
		p.loadout.equip(0)
		e = bag.call(Vector3(18, 1.6, 7) if id != "scythe" else Vector3(18, 1.6, 5))
		await frames(3)
		var shots := 0
		while is_instance_valid(e) and e.health > 0 and shots < 40:
			p.health = 100
			p.position = Vector3(18, 0, 3)
			aim(p, e.belly())
			p.draw = 1.0
			p.shots.shoot(p.weapon())
			p.loadout.fill(p.weapon())
			shots += 1
			await frames(60 if id == "gravity" else 16)
		if is_instance_valid(e) and e.health > 0 or a.alive != 1:
			if one[2] > 1:
				todo.append([id, level, 1])
			else:
				hard.append([id, level, shots, a.alive])
	check(hard.is_empty(), "every gun kills a floater %s" % [hard])
	a.free()

	# Straight over walls and gaps
	var crossed := 0
	a = await new_game()
	p = a.player
	for n in [9, 12, 14]:
		a.go_to_floor(n)
		a.timer = INF
		a.alive = 100
		p.god = true
		await frames(5)
		var start: Vector3 = a.spawns.reduce(func(best, s): return s if s.distance_to(p.position) > best.distance_to(p.position) else best, p.position)
		a.spawn_enemy("floater")
		e = get_nodes_in_group("enemies")[-1]
		e.position = start
		var inside := 0
		var steps := 0
		while is_instance_valid(e) and steps < 60 * 60:
			await physics_frame
			steps += 1
			if is_instance_valid(e) and e.rising <= 0:
				var at: Vector3 = e.belly()
				if a.map.get(Vector2i(floori(at.x / a.CELL), floori(at.z / a.CELL)), " ") == "#":
					crossed += 1
					inside += int(at.y < e.ground + a.WALL_H)
		check(not is_instance_valid(e) and inside == 0, "floor %d: the floater gets to the player from %d m away, over everything (%d s, %d in a wall)" % [n, start.distance_to(p.position), steps / 60, inside])

	check(crossed > 60, "right over the walls (%d steps)" % crossed)

	# Stuck somewhere, the floater tries another grave. And the floater can be the end of the player.
	e = null
	a.spawn_enemy("floater")
	e = get_nodes_in_group("enemies")[-1]
	e.rising = 0
	var stuck: Vector3 = p.position + Vector3(0, -4, 0)
	for i in 60 * 22:
		await physics_frame
		if e.rising > 0:
			break
		e.position = stuck
	check(e.rising > 0, "a stuck floater comes out of another grave")
	p.god = false
	p.health = 1
	e.rising = 0
	e.air = 1.0
	e.position = p.position + Vector3.UP * 2
	for i in 60 * 5:
		await physics_frame
	check((a.over or p.last.how != "" or p.edge.how) and not is_instance_valid(e), "the floater can kill the player (%s, %s, %d health, alive %d, gone %s)" % [p.last.how, p.edge.how, p.health, a.alive, not is_instance_valid(e)])
	a.free()

func crows_among_walls() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	for n: int in range(6, 40).filter(func(n: int) -> bool: return a.Floors.shell(a.tower_seed, n) != "inside" and n % 5).slice(0, 3): # crows never come inside
		a.go_to_floor(n)
		a.timer = INF
		a.alive = 100
		p.god = true
		for i in 8:
			a.spawn_enemy("crow")
		var inside := 0
		var lost := 0
		var dives := 0
		for i in 60 * 25:
			await physics_frame
			p.rotation.y += 0.006
			for c in get_nodes_in_group("crows"):
				var at: Vector3 = c.middle()
				inside += int(at.y < c.ground + a.WALL_H - 0.2 and a.map.get(Vector2i(floori(at.x / a.CELL), floori(at.z / a.CELL)), " ") == "#")
				lost += int(i > 60 * 6 and at.distance_to(p.position) > 18)
				dives += int(c.mood == "dive" and c.since < 0.02)
		check(inside == 0 and lost == 0 and dives > 3, "crows stay out of the walls and near you on floor %d (%d and %d steps, %d dives)" % [n, inside, lost, dives])
	a.free()
