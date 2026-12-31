extends "res://test/test_bosses.gd"
# The way down: a dead boss's bell ("ring"), and a bot that runs down from different floors of different towers ("down1" to "down3").
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_waydown.gd -- ring

const Collapse := preload("res://game/collapse.gd")

func trip(a, p, tower: int, from: int, god := true, real := false, again := false) -> void:
	a.tower_seed = tower
	a.Floors.finish() # another thread may still be drawing one
	a.Floors.picked.clear()
	p.god = god
	p.health = 100
	p.max_health = 100
	a.over = false
	a.over_time = 0.0
	if real: # with everything that stands there after a boss
		await cleared_boss(a, p, from)
		a.toll.struck(-p.basis.z)
		await frames(60)
		a.toll.struck(-p.basis.z)
	else:
		a.Toll.from_here(a, from)
	var c = a.collapse
	var said: Dictionary = await run_down(a, p)
	if c.how == "buried" and not again: # one run in twenty the bot loses some seconds in a crowd. A player would run better, so only twice in a row counts
		print("  tower %d from %d: buried once on floor %d at %s, each floor %s s" % [tower, from, a.wave, p.position, said.floors.values().map(func(n: int) -> float: return snappedf(n / 60.0, 0.1))])
		await frames(30)
		up_again(a, p)
		await trip(a, p, tower, from, god, real, true)
		return
	if real:
		print("  tower %d from %d: the bell %s, ways %s" % [tower, from, "fell through" if c.plans[from].ways.any(func(w: Dictionary) -> bool: return w.has("bell")) else "stayed", c.plans[from].ways.map(func(w: Dictionary) -> String: return w.kind)])
	check(c.how == "out", "tower %d from floor %d: out (%s) in %.0f s, health %d, floor %d at %s, each floor %s s" % [tower, from, c.how, said.steps / 60.0, p.health, a.wave, str(p.position.snapped(Vector3.ONE * 0.1)), str(said.floors.values().map(func(n: int) -> float: return snappedf(n / 60.0, 0.1)))])
	check(said.wrong == 0 and said.stuck < 60 * 4, "never out of the world, and never stuck for long (%d, %.1f s), by %s" % [said.wrong, said.stuck / 60.0, str(said.kinds.keys())])
	await frames(30)
	check(a.over and a.collapse.how == "out" and said.kept == ([] if not real else [from]), "and the run is over, and there'll only be a stone for the run if the player rang the bell %s" % [said.kept])
	for i in 60 * 5:
		if c.wayout.quiet:
			break
		await frames(1)
	check(c.wayout.quiet and not a.bleeds.visible, "in the morning no blood hangs where the tower was")
	up_again(a, p)

func down1(a, p) -> void:
	for tower: int in [1, 7, 23]:
		await trip(a, p, tower, 5)

func down2(a, p) -> void:
	for tower: int in [3, 11]:
		await trip(a, p, tower, 10, tower == 11)

func down3(a, p) -> void:
	await trip(a, p, 5, 25)

# Rung for real, with coffins and machines all around. Nobody may run into one, or stand on a hole that opens.
func real(a, p) -> void:
	for tower in range(1, 11):
		await trip(a, p, tower, 5 if tower % 3 else 10, true, true)

# Everything as before, for the next run.
func up_again(a, p) -> void:
	if is_instance_valid(a.collapse):
		a.collapse.free()
	a.collapse = null
	a.over = false
	a.over_time = 0.0
	a.city.shaft.show()
	a.city.shaft.position.y = 0
	a.city.sky.show()
	a.lean.reset()
	for system: Node in [a.debt, a.rest]:
		system.process_mode = Node.PROCESS_MODE_INHERIT
		system.show()
	a.level.show()
	p.collision_mask = a.SOLID | a.FENCE
	p.dragged = Vector3.ZERO
	p.health = p.max_health
	p.fall.how = ""

func cleared_boss(a, p, n := 5) -> void:
	await on_floor(a, n)
	a.floor_cleared()
	await frames(150)
	p.position = a.toll.global_position + a.toll.global_basis.z * 2.3 + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	p.rotation.y = a.toll.global_rotation.y
	p.camera.rotation.x = 0
	await frames(4)

func ring(a, p) -> void:
	await on_floor(a, 4)
	a.floor_cleared()
	await frames(20)
	check(not is_instance_valid(a.toll), "no bell on an ordinary floor")
	await cleared_boss(a, p)
	check(is_instance_valid(a.toll) and a.next != null, "a dead boss's bell hangs there, next to the stairs up")
	check(p.grabs.tag().begins_with("[V]"), "and the bell's tag says what the bell does: %s" % p.grabs.tag())
	check(a.path(p.position, a.stairs_foot()).size() > 1 and a.path(p.position, a.yard.coffins[1].global_position + a.yard.coffins[1].global_basis.z * 2).size() > 0, "nothing is cut off by the bell")
	Input.action_press("melee")
	await frames(3)
	Input.action_release("melee")
	await frames(30)
	check(a.toll.strokes == 1 and not a.collapse and a.next, "V rings the bell, and nothing has happened yet (%d)" % a.toll.strokes)
	for i in 40: # the player holds the trigger
		a.toll.struck(Vector3.FORWARD)
		await frames(6)
	check(a.toll.strokes == 1 and not a.collapse, "shooting on and on is still the first stroke")
	await frames(60)
	p.loadout.equip(0)
	await frames(40)
	aim(p, a.toll.global_position + Vector3.UP * 1.7)
	Input.action_press("shoot")
	await frames(3)
	Input.action_release("shoot")
	await frames(5)
	check(a.toll.strokes == 2 and a.collapse != null, "a shot is the second (%d)" % a.toll.strokes)
	check(a.next == null and get_nodes_in_group("shops").is_empty(), "no way up any more, and nothing for sale")
	await frames(60 * 9)
	var c = a.collapse
	check(c.front > 0.1 and a.wave == 5, "the collapse comes (%.1f floors)" % c.front)
	var took := 0
	while c.how == "run" and took < 60 * 30:
		await physics_frame
		took += 1
	check(c.how == "buried" and a.over, "a player who stays is buried (%d s)" % (took / 60))
	check(not a.city.shaft.visible and not a.level.visible, "and there's no tower any more")
	up_again(a, p)
	await rung(a, p)

# What else can happen on the way.
func trouble(a, p) -> void:
	for what: String in ["leech", "hurt", "kaboom", "edge", "suit", "knocked"]:
		a.tower_seed = 1
		a.Floors.finish()
		a.Floors.picked.clear()
		p.god = false
		p.health = 100
		a.Toll.from_here(a, 5)
		var c = a.collapse
		var seen := [false]
		var upset := func() -> void:
			while c.how == "run" and not (a.wave == 3 and p.is_on_floor()):
				await physics_frame
			seen[0] = true
			match what:
				"leech":
					var l = a.Leech.new()
					l.arena = a
					l.position = p.position + Vector3.UP * 1.5
					a.game.add_child(l)
					l.latch()
				"hurt":
					for i in 12:
						p.hurt(60, p.position + Vector3(1, 0, 1))
						await frames(20)
				"kaboom": a.kaboom()
				"edge":
					var there: Array = p.edge.nearest()
					p.position = there[0]
					p.edge.goes(there[1], "blow")
				"suit": # a friend gives the player an iron coffin on the way (the coffin can't come down there without help)
					p.kit.have[0] = "mech"
					Input.action_press("kit1")
					await frames(3)
					Input.action_release("kit1")
				"knocked": p.fall.knocked(Vector3.RIGHT)
		upset.call()
		var said: Dictionary = await run_down(a, p, 60 * 100)
		check(c.how in ["out", "buried"] and seen[0], "%s: the way down ends (%s, %.0f s, health %d, floor %d, %s)" % [what, c.how, said.steps / 60.0, p.health, a.wave, str(p.holds.now())])
		check(p.health > 0, "and nobody dies of anything but the tower")
		await frames(20)
		check(p.holds.now().filter(func(h: String) -> bool: return h != "face").is_empty(), "%s: nothing has hold of you in the end (%s)" % [what, p.holds.now()])
		up_again(a, p)
		if p.leech:
			p.leech.queue_free()
			p.leech = null
		p.stab.how = ""
		clear(a)
		await frames(10)
	await treads(a, p)

# Some zombies stand over the player while the floor under the zombies goes, and the display goes on looking at the zombies.
func treads(a, p) -> void:
	a.tower_seed = 1
	a.Floors.finish()
	a.Floors.picked.clear()
	p.god = false
	p.health = 100
	a.Toll.from_here(a, 5)
	var c = a.collapse
	while not (4 in c.sites and c.sites[4].has_meta("ways")):
		await physics_frame
	var w: Dictionary = c.plans[5].ways[-1]
	p.position = Vector3((w.lands.x + 0.5) * 2, a.floor_y(4) + 0.1, (w.lands.y + 0.5) * 2)
	await frames(30)
	clear(a)
	var there: Array = p.edge.nearest()
	p.position = there[0]
	p.edge.goes(there[1], "blow")
	await frames(55)
	c.t = 9.0
	c.front = c.top - 4.0 + 0.02
	for k in 3:
		var e = dummy(a, p.edge.inside((k - 1) * 0.6) - p.edge.off * 0.7, "walker")
		e.health = 100000
		e.speed = 1.5
	for i in 200:
		await physics_frame
		p.edge.grip = 1.0
		if p.edge.above.size() > 1:
			break
	var up: int = p.edge.above.size()
	c.front = c.top - 4 + 0.99
	for i in 60:
		a.hud.slate.queue_redraw() # the engine paints the display in every frame, not only when the display is due
		await process_frame
		p.edge.says()
	check(up > 0 and p.edge.above.is_empty(), "the zombies that stood over the player are gone, and nothing looks at the zombies any more (%d, %d)" % [up, p.edge.above.size()])
	up_again(a, p)
	p.edge.let_go()
	clear(a)

# Floors you've been on, with what you left there.
func again(a, p) -> void:
	a.tower_seed = 9
	for n in range(1, 6):
		a.go_to_floor(n)
		a.timer = INF
		a.to_spawn = 0
		a.boss_due = false
		await frames(4)
		clear(a)
		for k in 6:
			var c: Vector2i = a.map.keys().filter(func(at: Vector2i) -> bool: return a.map[at] == ".")[k * 31 % 200]
			var e = dummy(a, a.cell_center(c.x, c.y) + Vector3.UP * a.floor_y(n), "walker")
			e.kick = Vector3.UP # no last moments
			a.slay(e)
		for at: Vector2i in a.map.keys():
			if a.map[at] == "c" and (at.x + at.y) % 3 == 0:
				a.smash(at, Vector3.FORWARD)
		await frames(120)
	check(a.memory.notes.size() >= 4, "%d floors remembered" % a.memory.notes.size())
	a.memory.leave()
	p.god = true
	a.Toll.from_here(a, 5)
	var c = a.collapse
	var woke := [0]
	var watch := func() -> void:
		while c.how == "run":
			await physics_frame
			woke[0] = maxi(woke[0], a.level.get_meta("woken", 0))
	watch.call()
	var said: Dictionary = await run_down(a, p)
	check(c.how == "out" and said.wrong == 0, "out through floors you've been on (%s, %.0f s, floor %d at %s)" % [c.how, said.steps / 60.0, a.wave, str(p.position)])
	check(woke[0] > 0, "and your dead got up (%d on one floor)" % woke[0])
	up_again(a, p)

# Whatever you hold, one shot or blow is one stroke.
func rung(a, p) -> void:
	await cleared_boss(a, p)
	for id: String in a.Guns.ALL:
		p.endless = true
		p.guns.assign([a.Guns.make(id, 0)])
		p.loadout.equip(0)
		p.drawn = 9.0
		a.toll.strokes = 0
		a.toll.quiet_for = 9.0
		p.position = a.toll.global_position + a.toll.global_basis.z * 2.4 + Vector3.UP * 0.05
		p.velocity = Vector3.ZERO
		await frames(30)
		aim(p, a.toll.global_position + Vector3.UP * 1.7)
		Input.action_press("shoot")
		var draws: bool = a.Guns.ALL[id].get("mode", "") == "draw"
		await frames(70 if draws else 12)
		Input.action_release("shoot")
		await frames(40)
		check(a.toll.strokes == 1 and not a.collapse, "%s rings the bell once (%d)" % [a.Guns.ALL[id].name, a.toll.strokes])
		for e in get_nodes_in_group("arrows"):
			e.queue_free()
	a.toll.strokes = 0
	a.toll.quiet_for = 9.0
	p.guns.assign([a.Guns.make("scythe", 0)])
	p.loadout.equip(0)
	p.drawn = 9.0
	await frames(30)
	Input.action_press("melee")
	await frames(3)
	Input.action_release("melee")
	await frames(40)
	check(a.toll.strokes == 1, "and so does the scythe with V (%d)" % a.toll.strokes)
	p.endless = false
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
