extends "res://test/test_fps.gd"
# The floor with the broken stairs, and the lift (lift.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_lift.gd -- lift
#   -- falls_off   only over the railing on the way up
#   -- lift2   whatever else a player can do: the console, the iron coffin, death, a fall back down to the floor with the lift
#   -- robot   a bot with a rifle rides up: how long, and how much health the ride takes
#   -- sides   the place for the lift on both floors of many towers

func _initialize() -> void:
	await call(OS.get_cmdline_user_args()[0])
	await finish()

func sides() -> void:
	var Lift = load("res://game/lift.gd")
	var Floors = load("res://game/floors.gd")
	var n: int = Floors.LIFT
	var wrong := []
	for tower in range(1, 121):
		if Floors.plan_of(tower, n) != "shaft" or range(1, 40).any(func(k: int) -> bool: return k != n and Floors.plan_of(tower, k) in ["shaft", "lift"]) or not Floors.one_way(n):
			wrong.append([tower, "not that floor, or another floor too"])
		for k: int in [n, n + 1]:
			var map: Dictionary = Floors.generate(tower, k)
			for gate: Array in Lift.gates(): # floor before the plate, and nothing behind
				if map.get(gate[0], " ") != "." or map.get(gate[0] - gate[1], " ") not in ".S" or map.get(gate[0] + gate[1], " ") != " ":
					wrong.append([tower, k, gate])
			for at: Vector2i in map:
				if map[at] != " " and Lift.DECK.grow(1).has_point(at):
					wrong.append([tower, k, at, "under the deck"])
	check(wrong.is_empty(), "in 120 towers floor %d has the broken stairs, and the lift has room beside the stairs on both floors %s" % [n, wrong.slice(0, 5)])

# Before the lift, with the floor cleared.
func with_lift(tower := 1) -> Node3D:
	var a: Node3D = await new_game()
	a.tower_seed = tower
	a.player.god = true
	a.hud.console.run("lift")
	for i in 60 * 30:
		if a.lift and a.lift.mood == "waits" and not a.lift.asked:
			break
		await frames(1)
	return a

func lift() -> void:
	for tower: int in [1, 5]:
		var a: Node3D = await with_lift(tower)
		var p = a.player
		check(a.lift != null and a.lift.mood == "waits" and a.next != null and a.wave == a.Floors.LIFT, "tower %d: beside the broken stairs of floor %d waits the lift" % [tower, a.wave])
		if not a.lift:
			a.queue_free()
			await frames(3)
			continue
		var l = a.lift
		check(absf(p.position.y - a.floor_y(a.wave)) < 0.3 and a.is_roof(p.position) and l.prompt() == "", "the player stands before the plate, and there is no lever out here")
		Input.action_press("forward")
		p.rotation.y = atan2(-l.out.x, -l.out.z)
		await frames(150)
		Input.action_release("forward")
		check(l.on_deck(p.position) and absf(p.position.y - a.floor_y(a.wave)) < 0.2, "the player walks over the plate onto the deck (%s)" % [l.turn.inverse() * (p.position - l.at(l.middle))])
		var n: int = a.wave
		l.pulls()
		await frames(30)
		check(l.rides() and a.wave == n and a.next == null and a.to_spawn > 20, "the lift goes up, and %d enemies want to come aboard" % a.to_spawn)
		var most := 0.0
		var least := INF
		var said := []
		var i := 0
		var early := ""
		while l.mood == "rides" and i < 60 * 260:
			if early == "" and (a.next != null or not a.yard.coffins.is_empty()):
				early = "%.1f m, next %s, %d coffins" % [l.high, a.next, a.yard.coffins.size()]
			if i % 240 == 239: # the player clears the deck now and then
				a.slay_all()
			if l.load > 1 and i % 60 == 0:
				said.append("%.0f m: %d aboard, %.1f m/s" % [l.high, a.alive, l.pace])
			most = maxf(most, l.pace)
			least = minf(least, l.pace if i > 120 else INF)
			i += 1
			await frames(1)
		print("  ", said.slice(0, 40))
		check(l.mood == "top" and a.wave == n + 1 and a.lift == l, "tower %d: after %d seconds the lift is at floor %d" % [tower, i / 60, a.wave])
		check(early == "", "no next floor comes down and no coffin rises on the way up, also when nobody is left aboard (%s)" % early)
		check(most > 1.5 and least < 1.0, "alone the lift goes fast (%.1f m/s), and slowly with a crowd (%.1f)" % [most, least])
		check(l.on_deck(p.position) and a.city.outside.origin == Vector3.ZERO and a.floor_y(a.wave) - p.position.y < 0.2, "the player is on the deck, one floor higher")
		a.slay_all() # nobody who came aboard stands in the way
		await frames(20)
		p.rotation.y = atan2(l.out.x, l.out.z)
		Input.action_press("forward")
		await frames(200)
		Input.action_release("forward")
		check(a.is_roof(p.position) and absf(p.position.y - a.floor_y(a.wave)) < 0.2, "and walks onto the floor (%s)" % p.position)
		await frames(60 * 8)
		check(a.lift == null and not is_instance_valid(l), "the lift has fallen into the street")
		check(a.boss != null or a.boss_due or a.to_spawn > 0, "and the boss comes")
		check(a.Floors.picked.is_empty(), "no floor has changed for good")
		a.queue_free()
		await frames(3)
	await fights()
	await falls_off()

# The whole floor as in a run: the lift hangs out of reach while the enemies come, no stairs grow, and the lift comes when the last enemy is dead.
func fights() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	a.go_to_floor(a.Floors.LIFT)
	await frames(200)
	var l = a.lift
	var stairs: Node3D = a.level.get_node_or_null("broken_stairs")
	check(l != null and l.mood == "hangs" and l.site == null and l.masts == null and stairs != null and not stairs.visible and a.grid.is_point_solid(l.BROKEN.position) == false, "during the fight nothing shows of the lift or of the broken stairs (the user)")
	p.position = a.cell_center(l.BROKEN.position.x, l.BROKEN.position.y + 2) + Vector3.UP * (a.floor_y(a.wave) + 0.1)
	await frames(20)
	check(a.is_roof(p.position) and absf(p.position.y - a.floor_y(a.wave)) < 0.2, "the player walks where the stairs will be")
	check(a.to_spawn + a.alive > 10 and a.to_spawn + a.alive < a.usual(a.wave), "%d enemies, fewer than on other floors" % [a.to_spawn + a.alive])
	check(a.level.has_node("bars"), "the parapet goes on where the lift will be")
	p.position = Vector3(l.MOUTH.x - 1.5, a.floor_y(a.wave) + 0.05, l.MOUTH.z)
	p.rotation.y = -PI / 2
	Input.action_press("forward")
	await frames(90)
	Input.action_release("forward")
	check(a.is_roof(p.position), "nobody walks through the parapet there (%s)" % p.position)
	check(a.path(a.by_stairs(0, 3) + Vector3.UP * a.floor_y(a.wave), a.stairs_foot()).size() > 1, "a way leads around the broken stairs")
	for i in 60 * 120:
		if a.next:
			break
		if i % 30 == 0:
			a.timer = minf(a.timer, 0.1)
			a.slay_all()
		await frames(1)
	p.position = a.cell_center(l.BROKEN.position.x, l.BROKEN.position.y + 2) + Vector3.UP * (a.floor_y(a.wave) + 0.1) # right where the stairs grow
	check(a.next != null and l.mood == "comes" and a.steps.is_empty(), "with the floor cleared the stairs and the lift come (%s)" % l.mood)
	await until_(func() -> bool: return l.t > l.GROWS + 0.2, 300)
	check(stairs.visible and absf(stairs.position.y) < 0.01 and stairs.get_node("upper").transform.is_equal_approx(l.Look.stood()) and l.up == 0 and l.masts.position.y + l.Look.LONG < a.floor_y(a.wave), "the stairs stand there whole, and the frame is still below the edge")
	check(a.is_roof(p.position) and not Rect2(l.BROKEN.position * 2, l.BROKEN.size * 2).has_point(Vector2(p.position.x, p.position.z)), "a player who stood there was pushed aside (%s)" % p.position)
	await until_(func() -> bool: return l.t > l.CRASHES + 0.1, 300)
	check(stairs.get_node("upper").transform.is_equal_approx(l.Look.fell()) and l.up == 0, "then the upper half lies on the floor")
	check(a.path(a.by_stairs(0, 3) + Vector3.UP * a.floor_y(a.wave), a.stairs_foot()).size() > 1, "and the way leads around the broken stairs")
	await until_(func() -> bool: return l.t > l.FRAME[1] + 0.1, 400)
	check(l.masts.position.y + l.Look.LONG > a.floor_y(a.wave) + 40 and l.up < 0.2, "the frame is up before the lift comes")
	await until_(func() -> bool: return l.mood == "waits", 600)
	check(l.mood == "waits" and not a.level.has_node("bars") and absf(l.site.root.position.y - a.floor_y(a.wave)) < 0.01, "the plate lies on the floor and the parapet there is gone")
	await until_(func() -> bool: return not a.yard.coffins.is_empty(), 200)
	check(not a.yard.coffins.is_empty() and not a.reached_next(), "the coffins stand there as on every floor")
	await until_(func() -> bool: return l.storeys.size() == l.STOREYS - 1 and l.storeys.all(func(s: Dictionary) -> bool: return s.windows.all(func(w: Dictionary) -> bool: return w.has("next"))), 900)
	var behind: Array = l.storeys.reduce(func(all: Array, s: Dictionary) -> Array: return all + s.windows.map(func(w: Dictionary) -> Node3D: return w.who) + s.windows.map(func(w: Dictionary) -> Node3D: return w.next), [])
	check(behind.size() == 40 and behind.all(func(e: Node3D) -> bool: return e != null and e.pieces.size() > 10 and not e.is_in_group("enemies")) and not l.wall.visible and a.is_cleared(), "%d whole enemies wait behind the windows, out of sight and out of the count" % behind.size())
	p.position = l.at(l.middle) + Vector3.UP * 0.05
	l.pulls()
	await frames(20)
	var falls: Array = l.storeys.map(func(s: Dictionary) -> float: return snappedf(s.node.position.y - s.k * a.FLOOR_H, 0.01))
	check(l.wall.visible and falls.size() == 4 and falls.all(func(y: float) -> bool: return y == falls[0] and y > 5) and l.high == 0, "all storeys come down in one piece, before the lift moves %s" % [falls])
	await until_(func() -> bool: return l.high > 2, 900)
	check(l.block <= 0 and l.storeys.all(func(s: Dictionary) -> bool: return s.node.position.y == s.k * a.FLOOR_H) and l.there.root.visible, "and none comes later")
	var was: Array = l.storeys[0].windows.map(func(w: Dictionary) -> Array: return [w.who.kind, w.who.look] if is_instance_valid(w.who) else [])
	await until_(func() -> bool: return l.storeys[0].jumped > 0, 900)
	var jumped: Array = get_nodes_in_group("enemies").filter(func(e: Node) -> bool: return e.health > 0)
	check(not jumped.is_empty() and [jumped[0].kind, jumped[0].look] in was, "the enemy who jumps is the enemy who stood behind the glass %s" % [was])
	a.queue_free()
	await frames(3)

# Over the railing: the player hangs by one hand, falls, and comes to on the deck again, badly hurt. With too little health left the fall is the end.
func falls_off() -> void:
	var a: Node3D = await with_lift(5)
	var p = a.player
	var l = a.lift
	p.position = l.at(l.middle) + Vector3.UP * 0.05
	l.pulls()
	await frames(60 * 6)
	a.slay_all()
	for end: bool in [false, true]:
		p.god = false
		p.max_health = 100
		p.health = 100 if not end else 30
		p.position = l.at(l.middle + l.out * 3.2) + Vector3.UP * 0.05
		p.rotation.y = atan2(-l.out.x, -l.out.z)
		await frames(10)
		a.hud.console.run("edge")
		var hung := false
		for i in 60 * 3:
			hung = hung or p.edge.hangs()
			await frames(1)
			a.slay_all()
		check(hung, "the player hangs from the edge of the deck by one hand")
		p.edge.lets_go()
		for i in 60 * 8:
			if a.over or p.edge.how == "" and p.fall.how == "":
				break
			await frames(1)
		if end:
			check(a.over, "with 30 health the fall is the end")
		else:
			check(not a.over and l.on_deck(p.position) and p.health < 100 and p.health > 0, "then the player falls, and comes to on the deck with %d health" % p.health)
			check(a.wave == a.Floors.LIFT and l.rides(), "and the lift goes on")
	a.queue_free()
	await frames(3)

# A bot with a rifle rides up without help: how long, and how much health the ride takes.
func robot() -> void:
	for tower: int in [5, 2, 3, 7]:
		var a: Node3D = await with_lift(tower)
		var p = a.player
		var l = a.lift
		p.loadout.take("rifle")
		p.endless = true
		p.god = false
		p.max_health = 100
		p.health = 100
		p.position = l.at(l.middle + l.out * 2) + Vector3.UP * 0.05
		l.pulls()
		var i := 0
		var least := 100
		var falls := 0
		var hung := false
		var loads := 0.0
		while l.mood == "rides" and not a.over and i < 60 * 260:
			play(a, i)
			await frames(1)
			i += 1
			least = mini(least, p.health)
			loads += l.load
			if p.edge.how == "falls" and not hung:
				falls += 1
			hung = p.edge.how == "falls"
		for key: String in ["shoot", "forward", "jump", "use", "melee"]:
			Input.action_release(key)
		print("tower %d, floor %d: %s after %d s, %.0f m, health %d at least, %d falls, load %.1f on average, money %d" % [tower, l.number, "dead" if a.over else l.mood, i / 60, l.high, least, falls, loads / maxi(i, 1), a.cash])
		a.queue_free()
		await frames(3)
		load("res://game/floors.gd").picked = {}

# Whatever a player can do instead, or in the middle: nothing of the lift is left, the city stands where the city belongs, and the climb goes on.
func lift2() -> void:
	for what: String in ["another floor", "the same floor", "back", "coffin", "dies", "falls back"]:
		var a: Node3D = await with_lift(5)
		var p = a.player
		var l = a.lift
		var n: int = a.wave
		var aboard: Vector3 = l.at(l.middle + l.out) + Vector3.UP * 0.05
		match what:
			"another floor":
				p.position = aboard
				l.pulls()
				await frames(400)
				a.hud.console.run("floor 3")
				await frames(60)
				check(a.wave == 3 and a.lift == null, "the console leads to floor 3 out of the middle of the ride")
			"the same floor", "back":
				p.position = aboard
				l.pulls()
				await frames(400)
				a.hud.console.run("floor %d" % n if what == "the same floor" else "back %d" % n)
				await until_(func() -> bool: return a.lift != l and a.level.visible and a.Floors.area(a.tower_seed, n).size.x > 8, 300)
				await frames(30)
				check(a.wave == n and a.lift != null and a.lift.is_way() and a.area.size.x > 8 and a.is_roof(p.position), "%s: floor %d is the whole floor again, with the lift over the player's head (%s)" % [what, n, a.area])
			"coffin":
				a.hud.console.run("ride")
				await until_(func() -> bool: return p.suit != null and p.suit.worn(), 900)
				p.position = aboard
				l.pulls()
				await until_(func() -> bool: return l.mood == "top", 60 * 150)
				check(a.wave == n + 1 and l.mood == "top", "the iron coffin rides up as well (%s, floor %d, coffin %s)" % [l.mood, a.wave, p.suit != null])
				await frames(60 * 14)
				check(a.lift == null and a.is_roof(p.position), "and is off the lift before the lift falls")
			"dies":
				p.position = aboard
				l.pulls()
				await frames(500)
				p.god = false
				p.health = 1
				p.safe = 0
				p.hurt(50, p.position + Vector3.RIGHT)
				await until_(func() -> bool: return a.over, 900)
				check(a.over, "with no health left on the way up the climb is over")
				await frames(200)
			"falls back": # from the floor at the top down to the floor with the lift, in the dark: the lift takes the player up again, and nobody jumps on
				p.position = aboard
				l.pulls()
				await until_(func() -> bool:
					a.slay_all()
					return a.lift == null, 60 * 150)
				check(a.wave == n + 1, "up on floor %d" % a.wave)
				p.god = true
				a.go_back(n)
				await until_(func() -> bool: return a.wave == n and a.is_dark() and a.lift != null, 900)
				check(a.is_dark() and a.lift != null and a.lift.mood == "hangs", "back on floor %d in the dark, and the lift comes again once the floor is cleared" % a.wave)
				for i in 60 * 40:
					if a.next:
						break
					a.slay_all()
					await frames(1)
				await until_(func() -> bool: return a.lift.mood == "waits", 900)
				p.position = a.lift.at(a.lift.middle) + Vector3.UP * 0.05
				await frames(5)
				a.lift.pulls()
				await frames(60)
				check(a.lift.rides() and a.to_spawn == 0 and a.lift.due.is_empty(), "nobody waits in the windows now")
				await until_(func() -> bool: return a.wave == n + 1, 60 * 60)
				check(a.wave == n + 1 and a.is_roof(p.position) or a.lift != null and a.lift.on_deck(p.position), "and the player is up on floor %d again" % a.wave)
				await until_(func() -> bool: return a.lift == null, 60 * 25)
				var well: Rect2 = a.stairwell(n)
				check(a.ray(Vector3(well.get_center().x, a.floor_y(a.wave) + 1, well.get_center().y), Vector3(well.get_center().x, a.floor_y(a.wave) - 1, well.get_center().y), 1).size() > 0, "the floor has no hole over the broken stairs")
		if what in ["another floor", "the same floor", "back"]:
			check(a.city.outside == Transform3D() and a.bleeds.visible and a.Floors.plan_of(a.tower_seed, n) == "shaft", "%s: the city and floor %d are as before" % [what, n])
			a.timer = minf(a.timer, 1.0)
			await frames(300)
			check(a.is_dark() or a.alive > 0 or a.next != null or a.to_spawn > 0, "%s: and the fight goes on" % what)
		a.queue_free()
		await frames(3)
		a_floors().picked = {}

func a_floors() -> Variant:
	return load("res://game/floors.gd")

func until_(ok: Callable, most: int) -> void:
	for i in most:
		if ok.call():
			return
		await frames(1)
