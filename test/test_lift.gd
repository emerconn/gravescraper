extends "res://test/test_fps.gd"
# The lift on the outside of the tower (lift.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_lift.gd -- lift
#   -- falls_off   only over the railing on the way up
#   -- lift2   whatever else a player can do: the stairs instead, the bell, the console, the iron coffin, death
#   -- robot   a bot with a rifle rides up: how long, and how much health the ride takes
#   -- sides   on how many floors of how many towers there is room for the lift

func _initialize() -> void:
	await call(OS.get_cmdline_user_args()[0])
	await finish()

func sides() -> void:
	var Lift = load("res://game/lift.gd")
	var Floors = load("res://game/floors.gd")
	var none := []
	var far := {}
	for tower in range(1, 61):
		for n: int in [5, 10, 15, 20]:
			var spot: Dictionary = Lift.place(tower, n)
			if not spot:
				none.append([tower, n])
				continue
			var apart: int = 2 * spot.wall - spot.here - spot.there
			far[apart] = far.get(apart, 0) + 1
			var deck: Rect2i = spot.deck
			for k: int in [n, n + 1, n + 5]:
				var map: Dictionary = Floors.generate(tower, k)
				if Rect2i(deck.position, deck.size).grow(1).size != deck.size + Vector2i(2, 2) or range(deck.get_area()).any(func(i: int) -> bool: return map.get(deck.position + Vector2i(i % deck.size.x, i / deck.size.x), " ") != " "):
					none.append([tower, n, k, "in the way"])
	print("no room: %d of 240 %s, cells apart: %s" % [none.size(), none.slice(0, 8), far])

# On the deck of the lift beside the floor of a dead boss.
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
		check(a.lift != null and a.lift.mood == "waits" and a.next != null, "tower %d: after the boss the lift waits beside floor %d" % [tower, a.wave])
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
		check(l.mood == "top" and a.wave == n + 5 and a.lift == l, "tower %d: after %d seconds the lift is at floor %d" % [tower, i / 60, a.wave])
		check(early == "", "no next floor comes down and no coffin rises on the way up, also when nobody is left aboard (%s)" % early)
		check(most > 1.5 and least < 1.0, "alone the lift goes fast (%.1f m/s), and slowly with a crowd (%.1f)" % [most, least])
		check(l.on_deck(p.position) and a.city.outside.origin == Vector3.ZERO and a.floor_y(a.wave) - p.position.y < 0.2, "the player is on the deck, 30 metres higher")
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
	await falls_off()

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
			check(a.wave == 5 and l.rides(), "and the lift goes on")
	a.queue_free()
	await frames(3)

# A bot with a rifle rides up without help: how long, and how much health the ride takes.
func robot() -> void:
	for tower: int in [5, 2, 3, 861501]:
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
	for what: String in ["stairs", "other way", "bell", "another floor", "the same floor", "back", "coffin", "dies"]:
		var a: Node3D = await with_lift(5)
		var p = a.player
		var l = a.lift
		var n: int = a.wave
		var aboard: Vector3 = l.at(l.middle + l.out) + Vector3.UP * 0.05
		match what:
			"stairs":
				a.enter_next()
				await frames(120)
				check(a.wave == n + 1 and a.lift == null, "by the stairs instead: floor %d, and the lift is gone" % a.wave)
			"other way":
				a.choose_way(a.Floors.other_way(a.tower_seed, n + 1))
				await frames(90)
				check(a.lift == l and l.mood == "waits" and a.next != null, "the lift still waits when the player has chosen the other floor")
				p.position = aboard
				l.pulls()
				await frames(90)
				check(l.rides() and l.high > 0.5, "and goes up all the same")
			"bell":
				for k in 2:
					a.toll.quiet_for = 9.0
					a.toll.struck(Vector3.FORWARD)
					await frames(60)
				await frames(200)
				check(a.collapse != null and not (a.lift and a.lift.rides()), "the tower comes down as always")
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
				await until_(func() -> bool: return a.lift == null and a.level.visible and a.Floors.area(a.tower_seed, n).size.x > 8, 300)
				await frames(30)
				check(a.wave == n and a.lift == null and a.area.size.x > 8 and a.is_roof(p.position), "%s: floor %d is the whole floor again and no deck (%s)" % [what, n, a.area])
			"coffin":
				a.hud.console.run("ride")
				await until_(func() -> bool: return p.suit != null and p.suit.worn(), 900)
				p.position = aboard
				l.pulls()
				await until_(func() -> bool: return l.mood == "top", 60 * 150)
				check(a.wave == n + 5 and l.mood == "top", "the iron coffin rides up as well (%s, floor %d, coffin %s)" % [l.mood, a.wave, p.suit != null])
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
		if what in ["stairs", "another floor", "the same floor", "back"]:
			check(a.city.outside == Transform3D() and a.bleeds.visible and a.Floors.plan_of(a.tower_seed, n) == "arena", "%s: the city and floor %d are as before" % [what, n])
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
