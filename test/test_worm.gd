extends "res://test/test_fps.gd"
# The worm (worm.gd) and the tunnels of the worm (tunnel.gd, gullet.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_worm.gd -- worm
#   -- ways    how often there is a way for the worm, for every plan
#   -- slow    which steps of the worm take long
#   -- table   how much of the worm's health each gun takes in one pass

func _initialize() -> void:
	await call(OS.get_cmdline_user_args()[0])
	await finish()

# On a floor with a worm, and no enemy comes.
func with_worm(tower := 0) -> Node3D:
	var a: Node3D = await new_game()
	a.tower_seed = tower if tower else 1
	a.player.god = true
	a.go_to_floor(a.worm.next_one())
	await frames(20)
	a.timer = INF
	a.rest.met = true # nothing climbs out of a grave here (test_heap.gd)
	a.rest.rose = 99
	a.slay_all()
	return a

# The worm comes, and the floor is as the floor is when the worm is gone. Returns the longest steps of the worm in milliseconds, or [] if the worm never came.
func pass_by(a, each := Callable()) -> Array:
	a.worm.calls()
	a.worm.set_physics_process(false) # the test takes each step, to measure the step
	var times := []
	for i in 1200:
		var from := Time.get_ticks_usec()
		a.worm._physics_process(1 / 60.0)
		times.append((Time.get_ticks_usec() - from) / 1000.0)
		if each.is_valid():
			each.call()
		await frames(1)
		if i > 60 and a.worm.mood == "" and not a.worm.asked:
			a.worm.set_physics_process(true)
			times.sort()
			times.reverse()
			return times.slice(0, 4) + [times[times.size() / 2]]
	var p = a.player
	print("the worm waits: mood '%s', asked %s, left %d, stage '%s', gullet %s, player at %s, holds %s, edge '%s', last '%s', fall '%s', flight '%s', search %s" % [a.worm.mood, a.worm.asked, a.worm.left, a.stage.now(), a.worm.gullet, p.position, p.holds.now(), p.edge.how, p.last.how, p.fall.how, p.flight.how, a.worm.search.get("steps")])
	a.worm.set_physics_process(true)
	return []

# Until the worm is that far. The worm is asked again when there was no way.
func until(a, mood: String) -> void:
	for i in 3000:
		if a.worm.mood == mood:
			return
		if mood and a.worm.mood == "" and not a.worm.asked:
			a.worm.calls()
		await frames(1)
	check(false, "the worm gets as far as '%s' (now '%s')" % [mood, a.worm.mood])

# The same while the player hangs far over the floor, where no worm shoves the player into a hole. Then the player stands by the stairs again.
func pass_alone(a) -> Array:
	var p = a.player
	var spot: Vector3 = a.by_stairs(0, 1.5) + Vector3.UP * (a.level.position.y + 0.05)
	var took := await pass_by(a, func() -> void:
		p.position = spot + Vector3.UP * 30
		p.velocity = Vector3.ZERO)
	p.position = spot
	p.velocity = Vector3.ZERO
	await frames(5)
	return took

# A whole fight without the console: the worm comes without being called, and the floor ends.
func meal() -> void:
	for tower: int in [861501, 40]:
		var a: Node3D = await new_game()
		var p = a.player
		a.tower_seed = tower
		p.god = true
		a.go_to_floor(a.worm.next_one())
		a.rest.met = true
		a.rest.rose = 99
		var n: int = a.wave
		var due: int = a.worm.left
		var came := 0
		var ate := 0
		var was := ""
		var with := []
		var secs := 0.0
		var spot: Vector3 = p.position
		while secs < 400 and not a.next and a.wave == n:
			await frames(1)
			secs += 1 / 60.0
			if p.edge.how: # thrown over by the worm
				p.edge.ends()
				p.position = spot
			if a.worm.mood == "signs" and was != "signs":
				came += 1
				with.append("%s, %d enemies, %d s" % [a.rush.mood, a.alive, secs])
			ate = maxi(ate, a.worm.eaten)
			was = a.worm.mood
			if Engine.get_physics_frames() % 100 == 0 and not a.worm.comes():
				var all: Array = a.get_tree().get_nodes_in_group("enemies").filter(func(e) -> bool: return e.rising <= 0 and e.health > 0)
				if all:
					a.slay(all.pick_random())
		check(a.next != null or a.wave != n, "tower %d, floor %d ends after %d s" % [tower, n, secs])
		check(came >= mini(due, 2), "and the worm came %d of %d times (%s), and ate %d" % [came, due, with, ate])
		a.free()
		await frames(2)

# How often there is a way for the worm, on many floors and from many places of the player.
func ways() -> void:
	var a: Node3D = await new_game()
	a.player.god = true
	var none := {}
	var many := 0
	for k in 24:
		a.tower_seed = 5 + k * 2477 if k else 1
		a.Floors.picked.clear()
		a.wave = 1
		a.go_to_floor(a.worm.next_one())
		await frames(5)
		a.timer = INF
		var open: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == ".")
		for t in 6:
			var c: Vector2i = open.pick_random()
			if t: # the first time where the player begins
				a.player.position = a.cell_center(c.x, c.y) + Vector3.UP * a.level.position.y
			a.worm.search = {}
			a.worm.mood = ""
			a.worm.left = 9
			a.worm.asked = true
			a.worm.gullet = null
			var doors := 0
			for i in 80:
				a.worm.seeks()
				if a.worm.search.is_empty():
					break
				doors = a.worm.search.doors.size()
			many += 1
			if a.worm.mood == "":
				none.get_or_add(a.Floors.plan_of(a.tower_seed, a.wave), []).append(doors)
			else:
				print("%s %s: %d walls, %s" % [a.Floors.plan_of(a.tower_seed, a.wave), "over the parapet" if a.worm.outside else "out of the floor", a.worm.arches.size(), "%.0f m" % (a.worm.ends - a.worm.starts)])
	print("no way: %s of %d" % [none, many])
	a.free()

# From every open place to the foot of the stairs, unless the place is closed off anyway.
func cut_off(a) -> int:
	var foot: Vector3 = a.stairs_foot()
	return a.spawns.filter(func(s: Vector3) -> bool: return a.path(s, foot).size() < 2).size()

func worm() -> void:
	var due := []
	var a: Node3D = await new_game()
	for tower in range(1, 60):
		for n in range(1, 40):
			if a.Worm.is_due(tower, n):
				due.append(n)
				if n < 9 or n % 5 == 0 or not a.Worm.may_have(tower, n):
					due.append(-1)
	check(due.size() in range(200, 320) and -1 not in due, "about every sixth floor from floor 9 on has a worm, never with another big thing (%d on 59 x 31 floors)" % due.size())
	a.free()
	for tower: int in [1, 7, 861501, 23]:
		a = await with_worm(tower)
		var walls: int = a.map.values().count("#")
		var closed := cut_off(a)
		check(a.worm.left in [2, 3, 4], "tower %d, floor %d (%s): the worm comes %d times" % [tower, a.wave, a.Floors.plan_of(tower, a.wave), a.worm.left])
		for k in 3:
			var took := await pass_alone(a)
			check(took.size() > 0, "pass %d comes and ends, longest steps %s ms" % [k + 1, took.map(func(ms: float) -> String: return "%.2f" % ms)])
		check(a.Worm.Tunnel.mouths(a).size() > 0, "the worm left %d holes in the floor, and %d of %d cells of wall are gone" % [a.Worm.Tunnel.mouths(a).size(), walls - a.map.values().count("#"), walls])
		check(cut_off(a) <= closed, "nobody is cut off")
		a.free()
		await frames(2)

# The player before the mouth, the way down a tunnel, and the end of the worm.
func throat() -> void:
	var a: Node3D = await with_worm(7)
	var p = a.player
	p.god = false
	# Swallowed, and out again with the fists.
	await swallowed(a)
	check(p.holds.has("gullet") and p.position.y < a.level.position.y - 3, "the worm swallows the player who stands in the way")
	var from: int = p.health
	for k in 6:
		p.holds.hit()
		await frames(20)
	check(not p.holds.has("gullet") and a.worm.gullet == null, "and with the fists the player gets out")
	await frames(90)
	check(p.position.y > a.level.position.y - 0.1 and p.is_on_floor() and p.collision_mask == p.MEETS and p.health > 0, "and stands on the floor again (%s, %d of %d health)" % [p.position - a.level.position, p.health, from])
	# A shot out of the throat counts too.
	await until(a, "")
	await swallowed(a)
	p.guns.assign([a.Guns.make("rifle")])
	p.loadout.equip(0)
	await frames(40)
	var cut: float = a.worm.gullet.cut
	p.shots.shoot(p.weapon())
	await frames(2)
	check(a.worm.gullet and a.worm.gullet.cut > cut, "a shot in the throat opens the worm (%.0f of %.0f)" % [a.worm.gullet.cut, a.worm.gullet.needs])
	await frames(320)
	check(a.over and p.health == 0, "and the player who does nothing dies there")
	a.free()

	a = await with_worm(7)
	p = a.player
	await pass_alone(a)
	p.god = false
	var n: int = a.wave
	var hole: Vector3 = a.Worm.Tunnel.mouths(a)[0]
	p.health = 80
	p.position = hole + Vector3.UP * (a.level.position.y + 0.3)
	p.velocity = Vector3.ZERO
	var seen := 0
	var there := 0
	for k in 240:
		await frames(1)
		if a.wave == n - 1:
			break
		var below: Variant = p.last.site
		if p.holds.has("gullet") and is_instance_valid(below) and below.root.is_inside_tree():
			there += 1
			seen += int(below.root.is_visible_in_tree())
	check(a.wave == n - 1, "a step into the hole, and the player slides down to the floor below")
	check(there > 5 and seen == 0 and a.level.is_visible_in_tree(), "on the way down nothing of that floor shows in the tube, and then all of the floor (%d of %d steps)" % [seen, there])
	await frames(60)
	check(p.is_on_floor() and p.health in range(60, 81) and not p.holds.has("gullet") and p.collision_mask == p.MEETS and p.last.fallen == 0, "awake, armed and nearly unhurt (%d of 80 health)" % p.health)
	a.lower_next()
	for k in 600:
		await frames(1)
		if a.is_up():
			break
	p.position = a.next.position + a.by_stairs(0, 3.0) + Vector3.UP * 0.1
	a.enter_next()
	await frames(120)
	check(a.wave == n and hole in a.Worm.Tunnel.mouths(a) and a.map.get(a.cell_of(hole)) == " ", "back up there the hole is still in the floor")
	a.free()
	await frames(2)
	await rare()

# The worm comes, and the player stands in the way until the player is swallowed.
func swallowed(a) -> void:
	var p = a.player
	for tries in 4:
		a.worm.calls()
		for i in 700:
			await frames(1)
			if a.worm.gullet:
				return
			if a.worm.mood == "goes":
				if p.edge.how:
					p.edge.ends()
				var at: Vector3 = a.worm.way.at(a.worm.s + 1.2).origin
				if at.y > a.level.position.y:
					p.position = Vector3(at.x, a.level.position.y + 0.05, at.z)
					p.velocity = Vector3.ZERO
			elif i > 60 and a.worm.mood == "" and not a.worm.asked:
				break

# Enough damage, and the worm bursts: what the worm has eaten comes out, and the floor can still end. Then a tunnel goes up to the next floor.
func burst() -> void:
	var a: Node3D = await with_worm(861501)
	var p = a.player
	await until(a, "goes")
	for i in 300:
		if a.worm.is_out():
			break
		await frames(1)
	for k in 5: # some enemies in the way
		var e = a.make_enemy("walker")
		var at: Vector3 = a.worm.way.at(a.worm.s + 1.5 + k * 0.5).origin
		e.position = Vector3(at.x, a.level.position.y, at.z)
		a.game.add_child(e)
		e.rising = 0.0
		a.alive += 1
	var cash: int = a.cash
	await frames(24)
	var ate: int = a.worm.eaten
	check(ate > 0 and a.alive == a.get_tree().get_node_count_in_group("enemies"), "the worm eats the enemies on the way (%d of 5), and the count is right" % ate)
	var from: Vector3 = a.worm.body.parts[20].origin + a.worm.body.parts[20].basis.x * 6
	var hits: Dictionary = a.ray(from, a.worm.body.parts[20].origin, a.ENEMY)
	var before: int = a.worm.health
	check(hits and a.worm.shot(hits.collider, hits.position, 100.0, (hits.position - from).normalized()) and a.worm.health < before, "shots meet the worm and hurt the worm (%d of %d)" % [before - a.worm.health, 100])
	a.worm.hurts(a.worm.health)
	await frames(2)
	check(a.worm.mood == "dying" and a.stage.now() == "worm", "enough of that, and the worm dies")
	await frames(100)
	check(a.carriers.loose.values().any(func(l: Variant) -> bool: return is_instance_valid(l) and l.get("swallowed") == true) and a.cash > cash, "bullets and money come out ($%d)" % (a.cash - cash))
	check(a.alive == a.get_tree().get_node_count_in_group("enemies") and a.alive >= ate, "and some of the eaten, half digested, and all are counted (%d)" % a.alive)
	for k in 700:
		await frames(1)
		if a.worm.mood == "":
			break
	check(a.worm.mood == "" and a.worm.body == null and a.worm.left == 0, "the worm is gone for good")
	await out_of_the_hole(a)
	a.timer = 1.0
	a.to_spawn = 0
	a.slay_all()
	for k in 900:
		await frames(1)
		if a.next:
			break
	check(a.next != null, "and the floor ends (%d alive, to come %d, rest %s, awed %s, timer %.1f, stage '%s', mood '%s', bowing %d)" % [a.alive, a.to_spawn, a.rest.unfinished(), a.is_awed(), a.timer, a.stage.now(), a.rush.mood, a.get_tree().get_node_count_in_group("bowing")])
	a.free()
	await frames(2)
	await climb()

# Enemies climb out of a hole, over the rim and not over a parapet, and stand on the floor.
func out_of_the_hole(a) -> void:
	a.slay_all()
	a.Worm.Tunnel.goes_on(a, a.player.position) # if the worm burst before the worm could dive
	await frames(5)
	var way: Dictionary = {}
	for w: Dictionary in a.Worm.Tunnel.rims(a):
		if not way or w.at.distance_to(a.player.position) > way.at.distance_to(a.player.position):
			way = w
	check(not way.is_empty() and a.Worm.Tunnel.is_rim(a, way.at, way.out), "a hole has a rim for enemies")
	a.rush.ways.assign([way])
	a.rush.mood = "tide"
	a.rush.from = a.player.position
	a.rush.side = ((way.at - a.player.position) * Vector3(1, 0, 1)).normalized()
	a.spawn_enemy("walker")
	var e = a.get_tree().get_nodes_in_group("enemies")[0]
	check(e.vaults == way.out and e.lip < 0.1, "a tide sends an enemy up there")
	for k in 400:
		await frames(1)
		if e.rising <= 0 and not e.parts:
			break
	await frames(30)
	check(is_instance_valid(e) and absf(e.position.y - a.level.position.y) < 0.3 and a.map.get(a.cell_of(e.position)) != " ", "and the enemy stands on the floor (%s)" % (e.position - a.level.position))
	a.rush.mood = ""

func climb() -> void:
	var many := 0
	for tower: int in [40, 42, 861501, 46, 47, 48]:
		if many:
			break
		var a: Node3D = await with_worm(tower)
		var p = a.player
		await pass_alone(a)
		var n: int = a.wave
		a.to_spawn = 0
		a.floor_cleared()
		for k in 900:
			await frames(1)
			if a.worm.climb_of:
				break
		if a.next and not is_instance_valid(a.worm.column):
			print("no way up from floor %d of tower %d: %s, %d of %d places looked at" % [n, tower, a.Floors.plan_of(tower, n + 1), a.worm.looked_up, a.area.get_area()])
			a.free()
			await frames(2)
			continue
		check(is_instance_valid(a.worm.column), "tower %d: on the cleared floor a tunnel of the worm goes up" % tower)
		many += 1
		var open: float = a.Worm.Tunnel.door_of(a, a.worm.climb)
		var door := Vector3(sin(open), 0, cos(open))
		p.position = a.worm.climb + door * 3.4 + Vector3.UP * (a.level.position.y + 0.05)
		p.velocity = Vector3.ZERO
		p.rotation.y = atan2(door.x, door.z)
		Input.action_press("forward")
		for k in 420:
			await frames(1)
			if a.wave > n:
				break
		Input.action_release("forward")
		check(a.wave == n + 1 and p.position.y > a.level.position.y - 0.1, "the player walks in, and comes out on the next floor (%s, floor %d)" % [p.position - a.level.position, a.wave])
		await frames(150)
		check(a.Worm.Tunnel.mouths(a).size() == 1 and p.collision_mask == p.MEETS and not p.holds.has("gullet"), "the hole is in that floor, too")
		a.free()
		await frames(2)
	check(many > 0, "a way up on %d floors" % many)

# What can come between.
func rare() -> void:
	var a: Node3D = await with_worm(861501)
	var p = a.player
	var n: int = a.wave
	# A KABOOM.
	await until(a, "goes")
	a.kaboom()
	await until(a, "")
	check(a.worm.mood == "", "a KABOOM in the middle, and the worm still goes away")
	for k in 900:
		if not p.fall.helpless() and a.stage.now() == "":
			break
		await frames(1)
	# The worm bursts with the player inside.
	await swallowed(a)
	a.worm.hurts(a.worm.full * 2)
	for k in 400:
		await frames(1)
		if a.worm.mood == "dying" and a.worm.gullet == null:
			break
	check(a.worm.mood == "dying" and a.worm.gullet == null and p.position.y > a.level.position.y - 0.1, "a worm that bursts sets the player free (%s, '%s')" % [p.position - a.level.position, a.worm.mood])
	await until(a, "")
	# Another floor while the player is in the throat.
	await swallowed(a)
	check(a.worm.gullet != null, "swallowed again")
	a.go_to_floor(n)
	await frames(5)
	check(a.worm.gullet == null and a.worm.body == null and p.collision_mask == p.MEETS and not p.holds.has("gullet") and p.position.y > a.level.position.y - 0.1, "another floor in the middle, and nothing of the worm is left")
	a.timer = INF
	a.slay_all()
	# The last enemy is eaten, and the floor is cleared while the player is in the throat.
	await swallowed(a)
	a.to_spawn = 0
	a.timer = 0.5
	for k in 7:
		if a.worm.gullet:
			p.holds.hit()
		await frames(15)
	for k in 900:
		await frames(1)
		if a.next and a.is_up():
			break
	check(a.next != null and a.worm.gullet == null and p.position.y > a.level.position.y - 0.1, "the floor is cleared while the worm has the player, and the player gets out (%s)" % (p.position - a.level.position))
	# The iron coffin in the way.
	a.go_to_floor(n)
	await frames(10)
	a.timer = INF
	a.slay_all()
	p.kit.add("mech")
	a.hud.console.run("ride")
	for k in 900:
		if p.suit and p.suit.worn():
			break
		await frames(1)
	check(p.suit != null, "the player is in the iron coffin")
	await until(a, "goes")
	for k in 200:
		var at: Vector3 = a.worm.way.at(a.worm.s + 2.6).origin
		if at.y > a.level.position.y + 1.2:
			p.position = Vector3(at.x, a.level.position.y + 0.05, at.z)
			break
		await frames(1)
	var s: float = a.worm.s
	await frames(60)
	check(a.worm.s - s < 60 / 60.0 * a.Worm.FAST - 3, "the iron coffin holds the worm for a moment (%.1f m in a second)" % (a.worm.s - s))
	await until(a, "")
	check(a.worm.gullet == null, "and is not swallowed")
	# The iron coffin at a hole (overboard.gd).
	a.Worm.Tunnel.goes_on(a, p.position)
	await frames(2)
	var hole: Vector3 = a.Worm.Tunnel.mouths(a)[0] + Vector3.UP * a.level.position.y
	var beside: Vector3 = a.Floors.WAYS.map(func(w: Vector2i) -> Vector3: return hole + Vector3(w.x, 0, w.y) * 4.0).filter(func(at: Vector3) -> bool: return a.map.get(a.cell_of(at), " ") == ".")[0]
	p.position = beside + Vector3.UP * 0.05
	for k in 400:
		if k < 90:
			p.velocity = (hole - beside).normalized() * 5
		await frames(1)
		if a.wave == n - 1:
			break
	check(a.wave == n - 1, "the iron coffin falls down a hole to the floor below")
	a.go_to_floor(n)
	await frames(10)
	a.timer = INF
	a.slay_all()
	# The player dies meanwhile.
	await until(a, "goes")
	a.game_over()
	await frames(400)
	check(a.over, "the player dies while the worm is there")
	a.free()
	await frames(2)

# Which steps of the worm take long, and what the worm does then. As in the game: other threads work, too.
func slow() -> void:
	var a: Node3D = await new_game()
	a.Gore.at_once = false
	for tower: int in [7, 23, 861501]:
		a.tower_seed = tower
		a.wave = 1
		a.player.god = true
		a.go_to_floor(a.worm.next_one())
		await frames(200)
		a.timer = INF
		a.slay_all()
		var spot: Vector3 = a.player.position + Vector3.UP * 30
		for k in 2:
			a.worm.calls()
			a.worm.set_physics_process(false)
			var all := []
			for i in 1200:
				a.player.position = spot
				a.player.velocity = Vector3.ZERO
				var was: String = a.worm.mood
				var from := Time.get_ticks_usec()
				a.worm._physics_process(1 / 60.0)
				var ms := (Time.get_ticks_usec() - from) / 1000.0
				all.append([ms, "%s to %s, t %.2f, at %.1f of %.1f" % [was, a.worm.mood, a.worm.t, a.worm.s - a.worm.starts, a.worm.ends - a.worm.starts]])
				if k == 1 and a.worm.mood == "goes" and a.worm.is_out() and a.worm.health > 0:
					a.worm.hurts(a.worm.full)
				await frames(1)
				if i > 60 and a.worm.mood == "" and not a.worm.asked:
					break
			a.worm.set_physics_process(true)
			all.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
			print("tower %d, half of the steps under %.2f ms: %s" % [tower, all[all.size() / 2][0], all.slice(0, 7).map(func(x: Array) -> String: return "\n   %.2f ms %s" % x)])
	a.Gore.at_once = true
	a.free()

# What the guns do to the worm in a pass of five seconds, if a third of the shots meet soft skin.
func table() -> void:
	var a: Node3D = await new_game()
	for n: int in [9, 12, 16, 23]:
		var line := "floor %d, health %d:" % [n, int(a.Worm.HEALTH * minf(a.Enemy.toughness(n), 4.0))]
		for id: String in ["pistol", "smg", "sawed_off", "rifle", "minigun", "revolver", "crossbow"]:
			for level: int in [0, 2]:
				var s: Dictionary = a.Guns.make(id, level).stats
				var hurts: float = s.damage * s.get("pellets", 1) * minf(5.0 / s.delay, s.mag * 1.5) * (0.33 + 0.67 * a.Worm.PLATE)
				line += "  %s %d: %d" % [id, level, hurts]
		print(line)
	a.free()
