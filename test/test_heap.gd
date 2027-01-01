extends "res://test/test_fps.gd"
# No part the player shoots off is gone: what crawls to the grave (rest.gd), and the heap that climbs out of the grave (heap.gd). scripts/test.sh runs each part as a
# separate suite:
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_heap.gd -- rest

const Rest := preload("res://game/rest.gd")
const MID := Vector3(18, 0, 18)

func _initialize() -> void:
	var part: String = OS.get_cmdline_user_args()[0]
	var a: Node3D = await new_game(true)
	a.timer = INF
	clear(a)
	await call(part, a, a.player)
	a.free()
	await finish()

func until(what: Callable, most: float) -> bool:
	for i in int(most * 60):
		if what.call():
			return true
		await physics_frame
	return false

# A heap made of the given parts: so many chests, legs, arms and heads, already out of the grave and facing the player.
func made_of(a, chests: int, legs: int, arms: int, heads: int, at := Vector3(18, 0, 8), out := true):
	var all := []
	for what: Array in [["chest"], ["thigh0", "shin0"], ["arm1", "hand1"], ["head"]]:
		for k: int in [chests, legs, arms, heads][[["chest"], ["thigh0", "shin0"], ["arm1", "hand1"], ["head"]].find(what)]:
			all.append({id = all.size(), worth = 1, bones = what.map(func(p: String) -> Dictionary: return Rest.scrap("walker", k % 4, p))})
	var e = a.make_enemy("heap")
	e.plan = Rest.arrange(all)
	e.position = at
	a.game.add_child(e)
	a.alive += 1
	if out:
		e.t = e.COMES.slams - 0.02
		await frames(4)
	return e

func you(a, p, at: Vector3, health := 100000) -> void:
	stand_at(a, p, at)
	p.max_health = health
	p.health = health
	p.safe = -1.0

# Straight at you, to strike, without going round you or running at you first.
func comes_in(e) -> void:
	e.next_run = 99.0
	e.goes_in = 99.0

func heap(a, p) -> void:
	a.wave = 3
	a.rest.met = true
	# How the heap comes
	you(a, p, MID)
	var before: int = a.alive
	a.rest.level = a.level
	a.rest.hole = Vector3(18, 0, 9)
	var e = a.rest.out_of_nothing(15, 4)
	check(a.alive == before + 1 and e.is_in_group("enemies"), "the heap counts as an enemy from the moment the heap begins to rise")
	e.hurt(500)
	check(e.health == e.max_health, "you can't hurt what's still in the ground")
	check(await until(func() -> bool: return e.act != "rises", 5) and e.lifted == Vector3.ZERO and e.position.distance_to(Vector3(18, 0, 9)) > 1.2, "the heap climbs out and comes down beside the grave (%s, %.1f m)" % [e.act, e.position.distance_to(Vector3(18, 0, 9))])
	check(await until(func() -> bool: return p.health < p.max_health, 12), "and then the heap gets you")
	check(e.links.size() >= 4 and e.pieces.size() < 62, "%d links, %d limbs and %d heads, in %d pieces" % [e.links.size(), e.limbs.size(), e.skulls.size(), e.pieces.size()])

	# What the heap can do depends on the heap's parts
	var speeds := {}
	for legs: int in [11, 5, 1]:
		you(a, p, Vector3(18, 0, 34))
		e = await made_of(a, 5, legs, 2, 1, Vector3(18, 0, 4))
		await frames(90)
		var from: Vector3 = e.position
		await frames(120)
		speeds[legs] = e.position.distance_to(from) / 2
	check(speeds[11] > 3.6 and speeds[11] < 5.6 and speeds[5] < speeds[11] * 0.8 and speeds[1] < speeds[5] * 0.75, "the more legs the faster %s m/s" % [speeds])
	var reaches := []
	for arms: int in [0, 1, 4]:
		e = await made_of(a, 4, 4, arms, 1)
		reaches.append(e.reach_out())
	check(reaches[0] < reaches[1] and reaches[1] < reaches[2], "more arms reach further %s" % [reaches])

	# The heap's feet don't slide
	you(a, p, Vector3(18, 0, 34))
	e = await made_of(a, 5, 9, 3, 1, Vector3(18, 0, 4))
	await frames(60)
	var slid := 0.0
	var steps := 0
	var stood := 0
	var was := {}
	for i in 150:
		await physics_frame
		for g in e.limbs:
			var foot: Vector3 = g.limb.bones[-1].mesh.global_transform * (g.limb.bones[-1].hinge - Vector3.UP * g.limb.second)
			if g.limb.u >= 1:
				stood += 1
				if was.has(g):
					slid += foot.distance_to(was[g])
				was[g] = foot
			else:
				steps += int(was.erase(g))
	check(slid / stood < 0.012 and steps > 25, "the heap's feet stay where the heap puts the feet (%.1f cm a second, %d steps)" % [slid / stood * 6000, steps])
	check(float(stood) / (150 * e.limbs.size()) > 0.4, "and enough of the heap's feet are always on the ground (%.0f%%)" % [100.0 * stood / (150 * e.limbs.size())])

	# Cut in two
	you(a, p, MID)
	e = await made_of(a, 6, 8, 2, 2)
	e.set_physics_process(false)
	var middle = e.links[3]
	var had: int = e.health
	var left: float = e.sum()
	e.wound(middle.i, Vector3.ZERO, 60)
	e.hurt(ceili(middle.strength))
	check(e.links.size() == 3 and e.health > 0 and e.health < had, "shot through in the middle, the heap's back half is gone (%d of 6 links, %d of %d)" % [e.links.size(), e.health, had])
	check(absf(e.health - e.sum()) < 8 and e.sum() < left * 0.8, "and the heap's health is the sum of the parts left (%d, %.0f)" % [e.health, e.sum()])
	await frames(30)
	check(a.rest.strays.is_empty(), "what drops off the heap stays dead")
	e.set_physics_process(true)
	var front = e.links[0]
	e.wound(front.i, Vector3.ZERO, 60)
	e.hurt(ceili(front.strength))
	check(e.links.size() == 2 and e.links[0] != front and e.health > 0, "without the heap's front, what was behind the front goes on")
	await frames(40)
	check(e.position.distance_to(e.links[0].base) < 0.6 and e.links[0].at.distance_to(e.links[1].at) < 1.2, "in one piece")
	var limb = e.limbs[0]
	var many: int = e.limbs.size()
	e.wound(limb.i, Vector3.ZERO, 40)
	e.hurt(ceili(limb.strength))
	check(e.limbs.size() == many - 1 and limb not in e.limbs, "a limb comes off")
	# A friend who joins now is told what the heap was made of, and what's gone
	var said: Array = a.rest.cooked(Rest.recipe(e.plan))
	var twin = a.make_enemy("heap")
	twin.plan = said
	twin.position = MID + Vector3(8, 0, 0)
	a.game.add_child(twin)
	a.alive += 1
	for i in range(1, e.pieces.size()):
		if e.pieces[i].has("gone"):
			twin.vanish(twin.pieces[i])
	await frames(3)
	check(twin.pieces.size() == e.pieces.size() and twin.links.size() == e.links.size() and twin.limbs.size() == e.limbs.size() and twin.skulls.size() == e.skulls.size(), "a friend who comes in late sees the same (%d links, %d limbs)" % [twin.links.size(), twin.limbs.size()])
	check(a.rest.cooked([]).is_empty() and a.rest.cooked([["back", [[[1, 2, "nobody", 0, "chest", 1.0]]]], ["leg", []], ["arm", []], ["head", []]]).is_empty() and a.rest.cooked([["back", 7], ["leg", []], ["arm", []], ["head", []]]).is_empty(), "and nonsense about the heap is thrown away")
	a.slay(twin)
	while e.health > 0:
		e.wound(0, Vector3.ZERO, 60)
		e.hurt(60)
	check(not e.is_in_group("enemies") and get_nodes_in_group("bowing").has(e), "and in the end the heap dies")
	await frames(130)
	check(not is_instance_valid(e) and get_nodes_in_group("bowing").is_empty() and a.rest.strays.is_empty(), "of which nothing gets up again")

	# From in front you don't get at the thin places
	you(a, p, MID)
	e = await made_of(a, 6, 6, 2, 1, Vector3(18, 0, 12))
	e.way = Vector3.BACK
	e.rear = 0.6
	e.place(1 / 60.0)
	var neck = e.links[1]
	var arms: int = e.hands_left()
	var strong: float = neck.strength
	for k in 40:
		if e.hands_left() == arms:
			e.wound(neck.i, Vector3.ZERO, 40)
			e.hurt(40)
	check(neck.strength == strong and e.hands_left() < arms, "from in front the heap's arms take what's meant for the place behind the arms (%d arms left of %d)" % [e.hands_left(), arms])
	e.way = Vector3.RIGHT
	e.wound(neck.i, Vector3.ZERO, 40)
	e.hurt(40)
	check(neck.strength == strong - 40, "from the heap's side you get at the neck")
	e.begin("heaves")
	e.wound(neck.i, Vector3.ZERO, 40)
	e.hurt(40)
	check(neck.strength < strong - 90, "and out of breath the heap feels more (%.0f of %.0f)" % [neck.strength, strong])
	a.slay(e)
	await frames(110)
	# A heap made of nothing can't be there for ever
	e = a.make_enemy("heap")
	e.plan = [["back", []], ["leg", []], ["arm", []], ["head", []]]
	e.position = MID + Vector3(4, 0, 0)
	a.game.add_child(e)
	a.alive += 1
	before = a.alive
	await frames(140)
	check(not is_instance_valid(e) and a.alive == before - 1, "a heap made of nothing dies without a shot")

	# Whatever parts the player left, a heap comes of the parts
	for of: Array in [[0, 0, 0, 8], [0, 0, 9, 0], [0, 10, 0, 0], [1, 0, 0, 7], [0, 1, 1, 6], [8, 0, 0, 0], [12, 14, 14, 9]]:
		you(a, p, MID)
		e = await made_of(a, of[0], of[1], of[2], of[3], Vector3(18, 0, 13))
		p.position = Vector3(18, 0, 17)
		if of[0] == 8:
			comes_in(e)
		var hurts: bool = await until(func() -> bool:
			if e.is_blind():
				e.notices(p.position)
			return p.health < p.max_health, 20)
		check(hurts and e.links.size() >= 2 and e.pieces.size() < 62, "%s chests, legs, arms and heads: %d links, %d limbs, %d heads in %d pieces, and the heap gets you" % [of, e.links.size(), e.limbs.size(), e.skulls.size(), e.pieces.size()])
		e.hurt(e.max_health * 40)
		await frames(100)
		check(not is_instance_valid(e), "and the heap can be killed")

	# Every gun
	for id: String in a.Guns.ALL:
		for level: int in [0, 1]:
			you(a, p, Vector3(18, 0, 20))
			p.endless = true
			p.guns.assign([a.Guns.make(id, level)])
			p.loadout.equip(0)
			p.drawn = 9.0
			p.god = true
			e = await made_of(a, 5, 6, 3, 2, Vector3(18, 0, 14))
			var full: int = e.health
			var links: int = e.links.size()
			var i := 0
			while is_instance_valid(e) and e.health > 0 and i < 60 * 30:
				p.velocity = Vector3.ZERO
				if e.position.distance_to(p.position) < 2.4 and id != "scythe": # with a blade the player has to stay near, and lost half of the time on the way back
					p.position = Vector3(18, 0, 20) if e.position.distance_to(Vector3(18, 0, 20)) > 5 else Vector3(10, 0, 28)
				aim(p, e.links[0].at if e.links else e.position)
				var rests: bool = p.draw >= 1 or e.frozen > 0 and i % 20 < 10 or not a.Guns.ALL[id].has("auto") and a.Guns.ALL[id].get("mode", "") != "draw" and i % 3 == 2
				if rests:
					Input.action_release("shoot")
				else:
					Input.action_press("shoot")
				if id == "scythe":
					p.position = p.position.move_toward(e.position, 0.1)
				i += 1
				await physics_frame
			Input.action_release("shoot")
			check(not is_instance_valid(e) or e.health <= 0, "%s kills the heap in %.1f s (%d links, %d)" % [p.weapon().stats.name, i / 60.0, links, full])
	p.endless = false
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)

func fights(a, p) -> void:
	a.wave = 3
	a.rest.met = true
	# The heap goes round the player, and then the heap runs at the player. Step aside, or the heap runs the player over
	for how: String in ["stands", "steps aside"]:
		you(a, p, MID)
		var e = await made_of(a, 6, 8, 2, 1, Vector3(18, 0, 10))
		var seen := {up = 0.0, round = 0.0}
		var from: Vector3 = (e.position - p.position).normalized()
		check(await until(func() -> bool:
			seen.up = maxf(seen.up, e.pieces[1].mesh.global_position.y)
			seen.round = maxf(seen.round, from.angle_to((e.position - p.position).normalized()))
			e.goes_in = -1.0
			return e.act == "paws", 25), "%s: the heap draws together and drums with the feet" % how)
		check(seen.up > 1.6 and seen.round > 0.2, "after the heap has stood up and gone round you (%.1f m up, %.0f degrees)" % [seen.up, rad_to_deg(seen.round)])
		p.health = p.max_health
		var fastest := 0.0
		var was: Vector3 = e.position
		var hit := false
		for i in 60 * 5:
			await physics_frame
			fastest = maxf(fastest, e.position.distance_to(was) * 60) if e.act == "gallops" else fastest
			was = e.position
			if how == "steps aside" and e.act == "gallops" and e.position.distance_to(p.position) < 4.5:
				p.position += e.way.cross(Vector3.UP) * 5 / 60.0
			hit = hit or p.health < p.max_health
			if e.act == "heaves":
				break
		check(fastest > 7 and fastest < 9, "the heap is faster than you are (%.1f m/s)" % fastest)
		check(hit == (how == "stands"), "%s: %s" % [how, "the heap runs you over (%d)" % (p.max_health - p.health) if hit else "the heap misses you"])
		check(await until(func() -> bool: return e.act == "heaves", 3), "and then the heap has to catch a breath")
		a.slay(e)
		await frames(100)
	# Into a wall
	you(a, p, Vector3(18, 0, 30))
	var wall := StaticBody3D.new()
	wall.collision_layer = a.WORLD
	wall.add_child(CollisionShape3D.new())
	wall.get_child(0).shape = BoxShape3D.new()
	wall.get_child(0).shape.size = Vector3(6, 3, 0.5)
	wall.position = Vector3(18, 1.5, 16)
	a.game.add_child(wall)
	var runs = await made_of(a, 5, 8, 2, 1, Vector3(18, 0, 12))
	runs.way = Vector3.BACK
	runs.begin("gallops")
	check(await until(func() -> bool: return runs.act == "heaves", 3) and runs.t < 0 and runs.position.z < 16, "into a wall the heap goes at full force, and the rest takes longer")
	wall.free()
	a.slay(runs)
	await frames(100)
	# The player sees the heap coming, and there's an answer
	for how: String in ["stands", "steps back", "dodges"]:
		you(a, p, MID)
		var e = await made_of(a, 4, 6, 1, 1, Vector3(18, 0, 12))
		comes_in(e)
		check(await until(func() -> bool: return e.act == "rears", 9), "%s: the heap rears up first" % how)
		var hit := false
		for i in 70:
			if how == "steps back":
				p.velocity = Vector3(0, 0, 5)
				p.position.z += 5 / 60.0
			elif how == "dodges" and e.act == "strikes" and e.t < 0.02:
				p.dodged = 0.0
			p.dodged += 1 / 60.0
			await physics_frame
			hit = hit or p.health < p.max_health
			if e.act == "recovers":
				break
		check(hit == (how == "stands"), "%s: and then the heap comes down on you (%d)" % [how, p.max_health - p.health])
	# With arms the heap holds the player, once
	for how: String in ["waits", "hits the heap", "hits the heap with your back turned", "cuts at the heap with your back turned", "tears away", "shoots the heap's arms", "kills the heap", "is thrown", "the heap is gone", "a generator catches", "a parasite comes"]:
		you(a, p, MID)
		var e = await made_of(a, 4, 4, 2, 1, Vector3(18, 0, 13))
		comes_in(e)
		e.again = -1.0
		if "back turned" in how:
			a.hud.movement.value = 0.0 # or the heap would turn the player round
			p.rotation.y = PI
		var got: bool = await until(func() -> bool:
			p.safe = -1.0
			return e.act == "holds", 8)
		check(got and p.dragged != Vector3.ZERO or got and await until(func() -> bool: return p.dragged != Vector3.ZERO, 0.2), "%s: the heap's arms take hold of you" % how)
		check(p.grabs.tag().begins_with("[V]") and p.holds.has("sewn"), "and the tag says what to do about the heap")
		var health: int = p.health
		var secs := 0
		match how:
			"hits the heap":
				for k in 2:
					aim(p, e.links[0].at)
					p.blows.melee()
					check(p.blow == 0, "with your gun")
					await frames(42)
			"hits the heap with your back turned":
				check(absf(angle_difference(p.rotation.y, PI)) < 0.1, "with the view kept still nobody turns you round")
				for k in 2:
					p.blows.melee()
					await frames(42)
			"cuts at the heap with your back turned":
				p.guns.assign([a.Guns.make("scythe")])
				p.loadout.equip(0)
				for k in 2:
					p.blows.reap(p.weapon().stats, 0)
					await frames(4)
				p.guns.assign([a.Guns.make("pistol")])
				p.loadout.equip(0)
			"a parasite comes":
				var worm = a.make_enemy("leech")
				worm.position = p.position + Vector3(2, 0, 0)
				a.game.add_child(worm)
				a.alive += 1
				worm.rising = 0.0
				worm.attack = -1.0
				p.bare = 99.0
				await frames(60)
				check(e.act == "holds" and not p.leech and not worm.leaping, "one that has you is enough: the parasite waits")
				check(p.holds.take("face") and e.act != "holds", "but a parasite that was in the air already gets you, and the heap lets go")
				worm.free()
				a.alive -= 1
			"tears away": p.dodging = 0.3
			"shoots the heap's arms":
				for g in e.limbs.filter(func(g) -> bool: return g.front):
					e.wound(g.i, Vector3.ZERO, 40)
					e.hurt(500)
			"kills the heap": e.hurt(100000)
			"is thrown": p.fall.knock_down(Vector3.BACK)
			"the heap is gone": e.free()
			"a generator catches":
				a.shock.discharge(e.links[0].at + Vector3(1.5, 1, 1.5), 2.0)
				await frames(20)
				var stood: Vector3 = e.position
				var stays := true
				for k in 80:
					await physics_frame
					stays = stays and e.act in ["recovers", "hunts"] and e.position.distance_to(stood) < 0.7
				check(e.volts != null and stays, "%s: and the heap stands there in the current (%.2f m)" % [how, e.position.distance_to(stood)])
			_:
				while e.act == "holds" and secs < 400:
					await physics_frame
					secs += 1
		await frames(3)
		check(p.dragged == Vector3.ZERO, "%s: the heap lets go" % how)
		a.hud.movement.value = 1.0
		if how == "waits":
			check(secs < 200 and p.health < health, "after a few bites (%.1f s, %d)" % [secs / 60.0, health - p.health])
			check(e.again > 6, "and not again and again")
		await frames(2)
		p.fall.how = ""
		p.fall.steady = 0.0
		p.safe = -1.0

	# The heap turns the player round to the heap
	you(a, p, MID)
	var behind = await made_of(a, 4, 4, 2, 1, Vector3(18, 0, 14))
	comes_in(behind)
	behind.again = -1.0
	p.rotation.y = PI
	await until(func() -> bool:
		p.safe = -1.0
		return behind.act == "holds", 8)
	await frames(36)
	check(p.basis.z.dot((p.position - behind.position).normalized()) > 0.85, "whichever way you looked, now you look at what has you")
	a.slay(behind)
	await frames(100)

	# Blind
	you(a, p, Vector3(18, 0, 30))
	var e = await made_of(a, 4, 6, 2, 0, Vector3(18, 0, 10))
	await frames(60 * 6)
	check(e.is_blind() and e.position.distance_to(p.position) > 9 and not e.heard.is_finite(), "without a head the heap doesn't know where you are if you keep still (%.1f m)" % e.position.distance_to(p.position))
	Input.action_press("shoot")
	await frames(3)
	Input.action_release("shoot")
	check(e.heard.is_finite() and e.heard.distance_to(p.position) < 1, "but the heap hears a shot")
	p.position = Vector3(10, 0, 32)
	await frames(60 * 4)
	check(e.position.distance_to(Vector3(18, 0, 30)) < 5 or e.position.distance_to(Vector3(18, 0, 30)) < e.position.distance_to(p.position), "and goes where that was, not where you are now")
	you(a, p, MID)
	e = await made_of(a, 4, 5, 1, 1, Vector3(18, 0, 6))
	e.wound(1, Vector3.ZERO, 40)
	e.hurt(400)
	check(e.is_blind() and e.health > 0, "shoot off the heap's head and the heap is blind")

	# Without legs
	you(a, p, MID)
	e = await made_of(a, 5, 0, 2, 1, Vector3(18, 0, 11))
	check(await until(func() -> bool: return e.act == "gathers", 8), "without legs the heap draws together")
	check(await until(func() -> bool: return e.act == "flies", 2), "and leaps")
	check(await until(func() -> bool: return e.act == "lies", 2) and p.health < p.max_health, "at you (%d)" % (p.max_health - p.health))
	you(a, p, MID)
	e = await made_of(a, 5, 0, 0, 1, Vector3(18, 0, 11))
	check(await until(func() -> bool: return p.health < p.max_health, 25), "even with nothing but a spine (%.1f m)" % e.position.distance_to(p.position))
	var lowest := 9.0
	for i in 200:
		await physics_frame
		for l in e.links:
			lowest = minf(lowest, l.at.y)
	check(lowest > 0.02, "and no part of the heap goes through the floor (%.2f)" % lowest)

	# What else hurts the heap
	var ways := {
		"a blast": func(h) -> void: a.blast(h.links[1].at, 4.0, 300),
		"the cold": func(h) -> void: h.chill(3.0, 0, 120),
		"a nail that explodes": func(h) -> void: h.nail(Vector3.FORWARD, 3.0, 200),
		"fire": func(h) -> void: p.smith.light(h, 5.0, 40),
		"a fist of steel": func(h) -> void: h.bash(p.position); h.hurt(90),
		"a chain": func(h) -> void: h.halve(h.links[2].at - h.position, Vector3.UP, Vector3.FORWARD, 100, 20.0),
		"a bell": func(h) -> void: h.hark(2.0); h.hurt(1),
		"smoke": func(h) -> void: h.lose_track(2.0); h.hurt(1),
		"a parasite's knife": func(h) -> void: h.gash(Plane(Vector3.RIGHT, h.position + Vector3.RIGHT * 0.45), Vector3.FORWARD); h.hurt(5),
	}
	for what: String in ways:
		you(a, p, MID)
		p.position = Vector3(18, 0, 26)
		e = await made_of(a, 5, 6, 2, 1, Vector3(18, 0, 13))
		var full: int = e.health
		ways[what].call(e)
		await frames(120)
		if what == "the cold":
			check(e.health == full and e.frozen > 0 or e.frozen <= 0, "the heap freezes")
			e.frozen = 2.0
			e.hurt(1)
		check(not is_instance_valid(e) or e.health < full, "%s hurts the heap (%s of %d)" % [what, e.health if is_instance_valid(e) else 0, full])
	var hole = p.kit.Pit.new()
	hole.arena = a
	you(a, p, Vector3(18, 0, 30))
	e = await made_of(a, 5, 6, 2, 1, Vector3(18, 0, 13))
	var all: int = e.health
	a.game.add_child(hole)
	hole.position = e.position + Vector3.UP
	await frames(60 * 6)
	check(e == null or not is_instance_valid(e) or e.health < all, "the bottomless grave can't have all of the heap, but some")
	if is_instance_valid(hole):
		hole.free()
	you(a, p, Vector3(18, 0, 30))
	e = await made_of(a, 5, 6, 2, 1, Vector3(18, 0, 13))
	a.kaboom(Vector3.FORWARD)
	check(await until(func() -> bool: return not is_instance_valid(e) or e.health <= 0, 9), "a KABOOM is too much for the heap")
	await frames(60 * 9)
	a.city.kaboom.since = 99.0
	p.fall.how = ""

	# The heap can't keep a floor from ending
	you(a, p, MID)
	e = await made_of(a, 5, 6, 2, 1, Vector3(18, 0, 13))
	e.unseen = 100.0
	e.think = 9.0
	e.sees = false
	await frames(2)
	check(e.act == "rises" and e.position.distance_to(e.from_hole) < 0.1 and e.links.size() == 5, "one that can't find you goes into the ground and comes out of another grave")
	check(await until(func() -> bool: return e.act == "hunts", 5), "whole")
	e.position = Vector3(18, -9, -30)
	await frames(100)
	check(not is_instance_valid(e), "and over the edge the heap is dead")
	you(a, p, MID)
	e = a.rest.out_of_nothing(14, 3)
	await frames(5)
	a.slay(e)
	check(e.health <= 0, "and whatever ends a floor ends the heap as well, even while the heap is still in the ground")
	await frames(120)

# --- What crawls ---

# An arm, a leg, a head or whatever else, lying there.
func loose(a, at: Vector3, which := 3, kind := "walker"):
	var e = dummy(a, at, kind)
	e.sever(which, Vector3.UP)
	var s = a.rest.strays[-1] if a.rest.strays else null
	e.remove_from_group("enemies")
	e.queue_free()
	if s:
		s.b.position = at + Vector3.UP * 0.2
		s.waits = 0.1
	await frames(2)
	return s

func fresh(a, hole := Vector3(18, 0, 8)) -> void:
	for e in get_nodes_in_group("bodies"): # or the bodies would give something up as well
		e.free()
	a.rest.inside.clear()
	a.rest.met = false
	a.hud.known.erase("heap") # nor in any other run
	a.rest.rose = 0
	a.rest.level = null
	await frames(2)
	a.spawns.assign([hole])

# On to another floor, as the game changes floors.
func fresh_floor(a) -> void:
	a.rest.level = null
	await frames(2)

# A shin on a thigh whose middle is shot out hung in the air, with bits beside the shin (the user, 2026-12-31).
func in_one_piece(a) -> void:
	var guts := func(piece: Dictionary) -> void: # nothing left in the middle
		if not piece.has("cells"):
			a.Gore.split(piece)
		piece.cells = piece.cells.duplicate()
		var d: Vector3i = piece.dims
		for i in piece.cells.size():
			var y: int = i / d.x % d.y
			if y > d.y * 0.15 and y < d.y * 0.7:
				piece.cells[i] = 0
		a.Gore.measure(piece)
	var lumps := func(piece: Dictionary) -> bool:
		if not piece.has("cells"): # nobody has shot the piece
			return true
		var was: PackedByteArray = piece.cells
		var one: Dictionary = piece.duplicate()
		a.Gore.clump(one)
		return one.cells == was
	var e = dummy(a, MID, "walker")
	var thigh: int = range(e.own).filter(func(i: int) -> bool: return e.pieces[i].what[2].begins_with("thigh"))[0]
	guts.call(e.pieces[thigh])
	e.sever(thigh, Vector3.UP)
	check(a.rest.strays.size() > 0 and a.rest.strays.all(func(x) -> bool: return x.bones.all(lumps)), "a leg shot through comes off in lumps that hang together (%s)" % [a.rest.strays.map(func(x) -> int: return x.bones.size())])
	var stray = await loose(a, MID, thigh)
	check(stray.bones.size() == 2, "a whole leg crawls with thigh and shin")
	a.Gore.split(stray.bones[1]) # a shot at the shin alone
	stray.falls_apart()
	check(stray.bones.size() == 2, "and stays whole when a shot only meets the shin")
	guts.call(stray.bones[0])
	stray.bones[0].cells.fill(0)
	var d: Vector3i = stray.bones[0].dims
	for x in d.x: # only the hip is left
		stray.bones[0].cells[x + d.x * (d.y - 1)] = 1
	a.Gore.measure(stray.bones[0])
	stray.falls_apart()
	check(stray.bones.size() == 1 and stray.limbs.size() == 1, "and a shin that hangs on nothing any more falls off")
	await frames(30)
	for x in a.rest.strays:
		if is_instance_valid(x.b):
			x.b.queue_free()
	a.rest.strays.clear()
	await frames(2)

func rest(a, p) -> void:
	you(a, p, Vector3(26, 0, 30))
	a.wave = 2
	var s = await loose(a, MID)
	check(s == null and a.rest.strays.is_empty(), "on the first floors what's off is off")
	a.wave = 3
	await in_one_piece(a)
	for floor_now: int in [5, 10]:
		a.wave = floor_now
		check(not a.rest.is_open(), "and not where a boss is (%d)" % floor_now)
	a.wave = 3

	# Each part crawls in a different way
	var gaits := {}
	for part: Array in [["an arm", 3], ["a hand", 8], ["a leg", 4], ["a foot", 9], ["a head", 1]]:
		await fresh(a)
		s = await loose(a, Vector3(18, 0, 14), part[1])
		var wet: int = a.pools.fell.size()
		var began: bool = await until(func() -> bool: return s.mood == "crawls", 6)
		var from: Vector3 = s.at()
		await frames(180)
		gaits[part[0]] = "%s %.2f m/s" % [s.gait, from.distance_to(s.at()) / 3 if is_instance_valid(s.b) else -1.0]
		check(began and is_instance_valid(s.b) and s.at().distance_to(a.rest.hole) < from.distance_to(a.rest.hole) - 0.7, "%s crawls to the grave (%s)" % [part[0], gaits[part[0]]])
		check(a.pools.fell.size() - wet > 2 and s.at().y < 0.3, "and leaves a trail (%d)" % (a.pools.fell.size() - wet))
		check(await until(func() -> bool: return a.rest.under() == 1, 20) and a.rest.strays.is_empty(), "until the part is in the grave")
	await fresh(a)
	s = await loose(a, Vector3(18, 0, 14), 3)
	await until(func() -> bool: return s.mood == "crawls", 6)
	var slid := 0.0
	var stood := 0
	var was := Vector3.INF
	for i in 240:
		await physics_frame
		if s.mood != "crawls":
			break
		var l = s.limbs[0]
		var hand: Vector3 = l.bones[1].mesh.global_transform * (l.bones[1].hinge - Vector3.UP * l.second)
		if l.u >= 1 and s.t > 0.6:
			stood += 1
			slid += hand.distance_to(was) if was.is_finite() else 0.0
			was = hand
		else:
			was = Vector3.INF
	check(slid / stood < 0.004, "an arm's hand stays where the hand took hold (%.1f cm a second)" % (slid / stood * 6000))

	# Halves
	await fresh(a)
	var e = dummy(a, Vector3(18, 0, 15))
	e.health = 1
	e.hurt(5)
	e.limp()
	e.slice(Plane(Vector3.UP, e.position + Vector3.UP * 0.95), Vector3.RIGHT)
	check(e.pieces.size() > 11, "a zombie cut in half")
	var halves := func() -> Array: return a.rest.strays.filter(func(x) -> bool: return x.gait == "trunk")
	check(await until(func() -> bool: return halves.call().size() == 2, 8) and not is_instance_valid(e), "comes apart into both halves (%s)" % [a.rest.strays.map(func(x) -> String: return "%s %d" % [x.gait, x.worth()])])
	check(await until(func() -> bool: return halves.call().size() == 2 and halves.call().all(func(x) -> bool: return x.mood == "crawls"), 6), "and both crawl")
	await frames(90)
	check(await until(func() -> bool: return a.rest.under() >= 5, 25), "into the grave, with all that hangs on the halves (%d)" % a.rest.under())

	# How the player stops the crawling parts
	await fresh(a)
	for how: String in ["kick", "stamp", "shoot", "blast", "burn", "blade", "gravity", "foot of steel", "fire next to the part"]:
		p.position = MID
		p.rotation.y = 0
		p.camera.rotation.x = 0
		p.velocity = Vector3.ZERO
		s = await loose(a, MID + Vector3(0, 0, -1.2))
		await until(func() -> bool: return s.mood == "crawls", 6)
		p.position = s.at() * Vector3(1, 0, 1) + Vector3(0, 0, 1.1)
		var at: Vector3 = s.at()
		match how:
			"kick":
				check(a.rest.prompt().begins_with("[V]"), "a tag says what V does")
				p.blow = 9.0
				p.weapon().ammo = 8
				p.blows.melee()
				check(p.limbs.kicked == 0.0 and not p.limbs.stamps, "with your boot")
				await frames(38)
				check(s.mood == "flies" and s.at().distance_to(at) > 2.5, "V kicks one away (%.1f m)" % s.at().distance_to(at))
				check(await until(func() -> bool: return s.mood == "crawls", 9), "but the part comes back")
				s.b.position = Vector3(18, 0.3, -6)
				var fell = s.b
				check(await until(func() -> bool: return s not in a.rest.strays, 9) and not (is_instance_valid(fell) and not fell.is_queued_for_deletion()), "unless the part went over the edge")
			"stamp":
				p.camera.rotation.x = -0.9
				p.blows.blow_lands()
			"shoot":
				for k in 6:
					if is_instance_valid(s.b):
						a.knock_about(s.b, s.at(), Vector3.FORWARD, 9.0)
						await frames(2)
			"blast": a.blast(s.at(), 3.0, 120)
			"burn": a.rest.scorched(s.at(), 1.0)
			"blade":
				p.guns.assign([a.Guns.make("scythe")])
				p.loadout.equip(0)
				p.blows.reap(p.weapon().stats, 0)
				p.guns.assign([a.Guns.make("pistol")])
				p.loadout.equip(0)
			"gravity":
				var up: Vector3 = s.at() + Vector3.UP * 1.5
				var lifted := func() -> bool: # the gun pulls all the time, each time to another place near there
					a.rest.pulled(up, 4.0)
					return a.rest.holds_some() and s.at().y > 0.6
				check(await until(lifted, 4), "the gravity gun lifts the part")
				a.rest.hurled(Vector3(18, 1.5, -20))
				await frames(4)
				check(s.b.linear_velocity.length() > 15, "and hurls the part")
			"foot of steel": a.rest.crushed(s.at(), 0.8)
			"fire next to the part":
				var torch = dummy(a, s.at())
				p.smith.light(torch, 4.0, 10)
				await frames(60)
				torch.free()
		await frames(10)
		check(s not in a.rest.strays or not is_instance_valid(s.b) or s.mood == "burnt" or how in ["gravity"], "%s: the part never crawls again" % how)
		for x in a.rest.strays:
			if is_instance_valid(x.b):
				x.b.free()
		a.rest.strays.clear()
		a.rest.inside.clear()

	# On the grave
	await fresh(a)
	for k in 3:
		s = await loose(a, Vector3(17 + k, 0, 10), [3, 5, 1][k])
	check(await until(func() -> bool: return a.rest.under() == 3, 20) and a.rest.gropes.size() == 2 and a.rest.stares.size() == 1, "three parts are in the grave, and you see all three")
	p.position = a.rest.hole + Vector3(0, 0, 0.3)
	s = await loose(a, a.rest.hole + Vector3(0, 0, 2.5))
	await frames(60 * 6)
	check(a.rest.under() == 3 and s.mood == "crawls", "as long as you stand on the grave nothing gets in")
	check(a.rest.prompt().begins_with("[V]"), "and your boot goes for the rest")
	for k in 3:
		p.blows.blow_lands()
		await frames(5)
	check(a.rest.under() == 0 and a.rest.gropes.is_empty() and a.rest.stares.is_empty(), "until there's nothing in there")
	p.position = Vector3(26, 0, 30)
	check(await until(func() -> bool: return a.rest.under() == 1, 9), "step off the grave, and in the part goes")

	# Too few parts in the grave, and the dead give something up
	await fresh(a)
	a.rest.killed = 6
	a.alive = 6
	for k in 3:
		e = dummy(a, Vector3(16 + k * 2, 0, 16))
		e.health = 1
		e.shattered = false
		e.hurt(1)
	a.alive = 6
	check(await until(func() -> bool: return not a.rest.tearing.is_empty(), 9), "an arm or a leg of a dead zombie starts to jerk")
	check(await until(func() -> bool: return a.rest.strays.any(func(x) -> bool: return x.mood == "crawls"), 9), "tears loose, and crawls away")
	await fresh(a)
	e = dummy(a, MID)
	e.health = 10
	e.max_health = 10
	for k in 3:
		a.blast(e.position + Vector3.UP, 4.0, 400)
		await frames(3)
	await frames(60)
	check(e.health <= 0 and a.rest.strays.is_empty(), "explosions leave nothing that crawls (%d health, %s)" % [e.health, a.rest.strays.map(func(x) -> String: return "%s %s %d" % [x.gait, x.mood, x.id & 63])])

	await fresh(a)
	a.rest.met = true
	e = dummy(a, MID)
	e.health = 30
	e.max_health = 30
	e.recent = 500
	e.hurt(500)
	e.blow_apart(1)
	await frames(60)
	check(a.rest.strays.is_empty(), "nor does a gun that bursts the bodies (%d)" % a.rest.strays.size())

	# The player's arrows ride along, and stay when the part is gone
	await fresh(a)
	a.rest.met = true
	p.position = Vector3(26, 0, 30)
	e = dummy(a, MID)
	e.health = 1
	e.hurt(1)
	e.limp()
	for i: int in [2, 3, 4]:
		e.sever(i, Vector3.UP)
	var arrow = p.shots.Arrow.new()
	arrow.arena = a
	arrow.gun = a.Guns.make("bow")
	arrow.stats = arrow.gun.stats
	a.game.add_child(arrow)
	arrow.stick({position = e.pieces[0].mesh.global_position, collider = e, piece = 0}, Vector3.FORWARD)
	check(await until(func() -> bool: return a.rest.strays.any(func(x) -> bool: return x.gait == "trunk"), 9), "a body with one arm left crawls as a half")
	await frames(4)
	check(is_instance_valid(arrow) and arrow.is_inside_tree(), "with your arrow still in the half")
	for x in a.rest.strays.duplicate():
		if x.gait == "trunk":
			x.burst(Vector3.UP)
	await frames(5)
	check(is_instance_valid(arrow) and arrow.global_position.y < 0.4 and a.level.is_ancestor_of(arrow), "and there the arrow lies for you when you've stopped the half")
	arrow.free()

	# A necromancer borrows one
	await fresh(a)
	s = await loose(a, Vector3(18, 0, 14))
	await until(func() -> bool: return s.mood == "crawls", 6)
	s.b.freeze = true
	await frames(20)
	check(s.mood == "borrowed" and not s.b.lock_rotation, "a necromancer may have the part")
	s.b.freeze = false
	check(await until(func() -> bool: return s.mood == "crawls", 9), "and if the necromancer fails, the part crawls on")

	# Stamped to pulp, every part
	await fresh(a)
	a.rest.met = true
	a.rest.inside = Rest.scraps(6)
	a.rest.open_up(Vector3(18, 0, 8))
	a.alive = 10
	s = await loose(a, Vector3(18, 0, 16))
	await until(func() -> bool: return s.mood == "crawls", 6)
	p.position = Vector3(18, 0, 9)
	p.guns[0].reserve = 0
	for k in 6:
		check(not a.rest.caved, "not yet")
		p.blows.blow_lands()
		await frames(4)
	check(a.rest.caved and not a.rest.is_open() and s.mood == "lies", "stamp on all of the parts, and the grave falls in: whatever still crawls drops")
	check(await until(func() -> bool: return p.grabs.what == "gift", 4) and p.grabs.tag() == "[F] Take the gift out of the hand", "and a hand comes up with a gift")
	Input.action_press("use")
	await frames(3)
	Input.action_release("use")
	check(p.guns[0].reserve > 30 and not a.rest.can_take(), "ammo (%d)" % p.guns[0].reserve)
	await frames(150)
	check(a.rest.gift.is_empty() and a.rest.next_place() == null, "and that was that")

	# What you let get away goes up with you
	await fresh(a)
	a.rest.met = true
	a.rest.rose = 1
	a.rest.inside = Rest.scraps(9)
	p.position = MID
	await fresh_floor(a)
	check(a.rest.inside.size() == 9 and not a.rest.hole.is_finite(), "what's in the grave comes along to the next floor")
	check(await until(func() -> bool: return a.rest.hole.is_finite(), 8) and a.rest.gropes.size() + a.rest.stares.size() > 1, "and there the parts are, in a grave up here (%d in sight)" % (a.rest.gropes.size() + a.rest.stares.size()))
	a.alive = 5
	a.rest.killed = 50
	await frames(60 * 12)
	check(not a.rest.risen, "nine aren't enough once you've met the heap")
	a.rest.inside.append_array(Rest.scraps(8))
	a.rest.rose = 2
	await frames(60 * 12)
	check(not a.rest.risen, "and the heap doesn't come on the very next floor")
	a.rest.rose = 0
	check(await until(func() -> bool: return a.rest.risen, 14), "but then the heap does")
	clear(a)

	# A friend who comes in now is told everything about the grave
	await fresh(a)
	a.rest.inside = Rest.scraps(5)
	a.rest.open_up(Vector3(18, 0, 8))
	s = await loose(a, Vector3(18, 0, 26))
	await until(func() -> bool: return s.mood == "crawls", 6)
	var told: Dictionary = bytes_to_var(var_to_bytes(a.rest.state()))
	var size: int = var_to_bytes(told).size()
	s.b.free()
	a.rest.strays.clear()
	a.rest.inside.clear()
	a.rest.close_up()
	a.rest.catch_up(told)
	check(a.rest.inside.size() == 5 and a.rest.inside.all(func(buried: Dictionary) -> bool: return not buried.bones.is_empty()) and a.rest.strays.size() == 1 and a.rest.strays[0].id == s.id and a.rest.hole == Vector3(18, 0, 8), "a friend who comes in late sees what's in the grave and what's on the way (%d bytes)" % size)
	check(await until(func() -> bool: return a.rest.strays[0].mood == "crawls", 5), "and there the part crawls")
	told.inside = [[1, 1, [["nobody", 0, "chest", 1.0]]], 7]
	told.crawl = [3]
	a.rest.catch_up(told)
	check(a.rest.inside.is_empty(), "nonsense about the grave is thrown away")

	# And when there's enough
	await fresh(a)
	a.rest.inside = Rest.scraps(9)
	a.rest.open_up(Vector3(18, 0, 8))
	a.alive = 10
	a.rest.killed = 5
	await frames(60)
	check(not a.rest.risen, "the heap doesn't come before the fight is well under way")
	a.rest.killed = 16
	s = await loose(a, Vector3(10, 0, 26))
	await until(func() -> bool: return a.rest.risen, 10)
	check(not a.rest.risen, "nor, the first time ever, as long as anybody else is left")
	a.alive = 0
	await until(func() -> bool: return a.rest.risen, 14)
	var heaps = get_nodes_in_group("enemies").filter(func(x) -> bool: return x.kind == "heap")
	check(a.rest.risen and heaps.size() == 1 and a.alive == 1, "then the heap does, and the heap is one more enemy (%d left)" % a.alive)
	await frames(60)
	var lying: int = a.rest.strays.size()
	await loose(a, MID)
	check(not a.rest.is_open() and a.rest.crawling() == 0 and a.rest.strays.size() <= lying, "and nothing else moves on this floor any more")
	await until(func() -> bool: return heaps[0].act != "rises", 5)
	check(heaps[0].pieces.filter(func(q: Dictionary) -> bool: return q.has("from")).size() > 9, "the heap is made of just the parts in the grave")

	# A scythe in a crowd: more lie there than may, and some of the oldest are gone already
	await fresh(a)
	for k in a.rest.LYING:
		s = await loose(a, Vector3(14 + k % 6, 0, 10 + k / 6), 3)
		s.waits = 98.0
	for k in 3: # and in the very step the next part comes off, the oldest part's body is gone
		var next = dummy(a, Vector3(20, 0, 16 + k))
		a.rest.strays.filter(func(o): return o.mood == "lies")[0].b.free()
		next.sever(3, Vector3.UP)
		next.sever(5, Vector3.UP)
		next.free()
	await frames(5)
	check(a.rest.strays.size() <= a.rest.LYING + 3 and a.rest.strays.all(func(o): return is_instance_valid(o.b)), "only so many parts lie there and wait, also when some parts are gone already (%d)" % a.rest.strays.size())
	# The parts came up along with the player, and the parts' grave isn't there yet
	await fresh(a)
	for old in get_nodes_in_group("enemies").filter(func(z): return z.kind == "heap"):
		old.free()
	a.rest.risen = false
	a.rest.hole = Vector3.INF
	a.rest.inside = a.rest.scraps(9)
	a.rest.follows = 1.0
	a.alive = 2
	a.to_spawn = 0
	await frames(40)
	var out := get_nodes_in_group("enemies").filter(func(z): return z.kind == "heap")
	check(out.is_empty() or a.rest.hole.is_finite(), "as long as the parts have no grave no heap climbs out of a grave")
	check(await until(func() -> bool: return a.rest.hole.is_finite(), 3), "then the parts find a grave")
	await until(func() -> bool: return get_nodes_in_group("enemies").any(func(z): return z.kind == "heap"), 40)
	out = get_nodes_in_group("enemies").filter(func(z): return z.kind == "heap")
	check(out.all(func(z): return z.position.is_finite() and z.position.length() < 200) and p.position.is_finite(), "and the heap that climbs out of the grave is somewhere (%s)" % [out.map(func(z): return z.position)])
	for climber in out:
		a.slay(climber)
	a.alive = 0

	# No more than so many
	await fresh(a, Vector3(4, 0, 4))
	clear(a)
	for k in 34:
		s = await loose(a, Vector3(12 + k % 8 * 1.5, 0, 14 + k / 8 * 2), [3, 5, 2, 4, 1][k % 5])
	var most := 0
	for i in 60 * 7:
		await physics_frame
		most = maxi(most, a.rest.crawling())
	check(most <= Rest.MOST and most > 12, "never more than two dozen crawling parts at once (%d of 34)" % most)
	a.go_to_floor(2)
	a.timer = INF
	await frames(4)
	check(a.rest.strays.is_empty() and a.rest.smears.multimesh.visible_instance_count == 0, "and nothing that still crawled comes along to another floor")
	await behind_doors(a, p)

# Indoors most of a floor lies behind doors that are shut.

func behind_doors(a, p) -> void:
	for many: int in [1, 5]:
		a.rest.inside.clear()
		clear(a)
		a.tower_seed = 8
		a.go_to_floor(range(8, 30).filter(func(n: int) -> bool: return a.Floors.is_inside(8, n) and not a.Floors.lives(8, n))[0])
		a.timer = INF
		a.to_spawn = 0
		await frames(3)
		clear(a)
		a.alive = 50
		var at: Vector2i = a.shell.doors.keys().filter(func(c: Vector2i) -> bool: return a.shell.doors[c].shut)[0]
		var d: Dictionary = a.shell.doors[at]
		var here: Vector3 = d.node.global_position
		p.position = here + Vector3(30, 0, 0)
		p.god = true
		a.rest.open_up(here + d.along * 2.2)
		var went := []
		for k in many:
			went.append(await loose(a, here - d.along * (1.6 + k * 0.4), [3, 1, 5, 4, 1][k]))
		var opened: bool = await until(func() -> bool: return not d.shut or a.rest.under() >= many, 30)
		if many == 1:
			check(opened and d.shut, "one arm squeezes through under a shut door")
		else:
			check(opened and not d.shut, "five arms get the door open")
		check(await until(func() -> bool: return a.rest.under() >= many, 20), "and in the arms go (%d of %d, %s)" % [a.rest.under(), many, a.rest.strays.map(func(x) -> String: return "%s %s" % [x.gait, x.mood])])
	# One that can't get there keeps nobody waiting
	a.rest.inside.clear()
	a.rest.met = false
	await fresh(a, a.rest.hole)
	var s = await loose(a, p.position)
	await until(func() -> bool: return s.mood == "crawls", 6)
	s.idle = 9.0
	check(not s.hopeful() and a.rest.coming() == 0, "one that gets no nearer keeps nobody waiting")
	a.rest.met = true
	p.god = false

# On real floors, with walls, doors, ramps and gaps, the heap gets to the player anywhere.
func hunts(a, p) -> void:
	# Under a rig the heap is far below the grave, and comes apart there like anywhere else
	var low := []
	var rigged := 0
	for k in range(6, 60):
		if low.is_empty() and a.Floors.shell(a.tower_seed, k) == "rig":
			rigged = k
			a.go_to_floor(k)
			a.timer = INF
			a.to_spawn = 0
			await frames(3)
			low = a.rig.rig.decks.keys().filter(func(c: Vector3i) -> bool: return c.y == -1)
	clear(a)
	a.alive = 50
	var down: Vector3 = a.cell_center(low[0].x, low[0].z) + Vector3.UP * (a.floor_y(rigged) - 2.95)
	p.position = down + Vector3(12, 3, 0)
	p.god = true
	var under = await made_of(a, 6, 6, 2, 1, a.cell_center(low[0].x, low[0].z) + Vector3.UP * a.floor_y(rigged), false)
	under.t = under.COMES.slams - 0.02
	await frames(4)
	under.position = down
	under.coil_up()
	for k in under.trail.size():
		under.trail[k] = down - under.way * 0.1 * k
		under.under[k] = down.y
	under.place(1 / 60.0)
	var loose_parts: int = a.get_tree().get_node_count_in_group("gibs")
	var whole: int = under.health
	a.blast(under.links[-1].at, 1.5, 60)
	await frames(2)
	check(under.health < whole, "a blast down there finds the heap (%d of %d)" % [under.health, whole])
	under.wound(under.links[3].i, Vector3.ZERO, 60)
	under.hurt(ceili(under.links[3].strength) + 1)
	var short: bool = under.links.size() == 3
	await frames(12)
	check(short and a.get_tree().get_node_count_in_group("gibs") > loose_parts + 1, "and what's cut off the heap falls down there (%d pieces)" % (a.get_tree().get_node_count_in_group("gibs") - loose_parts))
	a.slay(under)
	await frames(110)
	await finds_you(a, p, [3, 6, rigged])

func hunts2(a, p) -> void:
	await finds_you(a, p, [8, 9, 12])

func finds_you(a, p, on: Array) -> void:
	for n: int in on:
		clear(a)
		a.go_to_floor(n)
		a.timer = INF
		a.to_spawn = 0
		await frames(3)
		clear(a)
		p.god = false
		p.max_health = 1000000
		p.health = 1000000
		a.alive = 50
		var open: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] in ".SH")
		var e = a.rest.out_of_nothing(16, 5)
		var got := 0
		var slowest := 0.0
		var last := ""
		var fell := 0
		for round_of in 8:
			if not is_instance_valid(e) or e.health <= 0: # the heap ran too far
				fell += 1
				a.rest.hole = Vector3.INF
				e = a.rest.out_of_nothing(16, 5)
			var c: Vector2i = open.pick_random()
			p.position = a.cell_center(c.x, c.y) + Vector3.UP * (a.floor_y(n) + 0.02)
			p.velocity = Vector3.ZERO
			p.safe = -1.0
			var before: int = p.health
			for i in 60 * 30:
				await physics_frame
				if p.edge.how: # the heap threw the player off, and last.gd takes over from there
					p.edge.ends()
				if is_instance_valid(e):
					last = "%s at %.0v, %d health" % [e.act, e.position, e.health]
				if p.health < before or not is_instance_valid(e):
					got += int(is_instance_valid(e))
					slowest = maxf(slowest, i / 60.0)
					break
			await frames(60)
		check(fell < 3 and got >= 6 - fell, "floor %d, %s: the heap finds you wherever you are (%d of 8 times, in %.0f s at most, over the edge %d times, last %s)" % [n, a.Floors.plan_of(a.tower_seed, n), got, slowest, fell, last])
