extends "res://test/test_edge.gd"
# The zipline hook (hook.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_hook.gd -- hook    With the name of a function after the suite, only that function.

func _initialize() -> void:
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["own_place", "bought_once", "back_up", "too_early", "too_late", "glove_first", "sooner_or_later", "into_a_crowd", "too_deep", "last_chance", "short_fall", "clinging", "every_side"]:
		var a: Node3D = await new_game(true)
		a.go_to_floor(4)
		a.timer = INF
		a.to_spawn = 0
		clear(a)
		a.alive = 50
		await frames(5)
		await call(part, a, a.player)
		a.free()
	await finish()

func taps(key := "use", n := 2) -> void:
	Input.action_press(key)
	await frames(n)
	Input.action_release(key)

# Steps until the hook is in that mood. False if the fall is over, or the hook has gone down.
func until_hook(p, mood: String, most := 300) -> bool:
	for k in most:
		if p.hook.mood == mood:
			return true
		if p.edge.how != "falls" or p.hook.tries == 0:
			return false
		await physics_frame
	return false

# The right moment, a fifth of a second late, as people are.
func right_shot(p) -> bool:
	if not await until_hook(p, "opens"):
		return false
	await frames(12)
	await taps()
	return p.hook.mood == "flies"

# The player loses the grip and falls. side: which edge, counted from the nearest.
func falls(a, p, e := {}) -> Dictionary:
	p.hook.has = true
	p.health = 100
	p.god = false
	p.fall.how = ""
	var there: Array = p.edge.nearest()
	if not e:
		e = there[1]
		p.position = there[0]
	p.edge.ends()
	p.edge.goes(e, "blow")
	await frames(50)
	p.edge.scene = -1.0
	p.edge.grip = 0.0
	await frames(4)
	return e

# Steps until the player stands on the roof again, or the time is over.
func lands_again(p, most := 6.0) -> float:
	var steps := 0
	while steps < most * 60:
		await physics_frame
		steps += 1
		if steps > 40 and p.edge.how == "" and p.flight.how == "" and p.is_on_floor() and p.fall.how == "":
			break
	return steps / 60.0

func own_place(a, p) -> void:
	check(not p.hook.has, "a new run begins without a hook")
	p.kit.add("hook")
	check(p.hook.has and p.kit.have == ["", ""] and not p.kit.full() and p.kit.full("hook"), "the hook takes no pocket")
	p.kit.add("drone")
	p.kit.add("pit")
	check(p.kit.have == ["drone", "pit"] and p.hook.has, "and both pockets carry something else")
	p.kit.have.assign(["", ""])
	for key: String in ["kit1", "kit2", "use"]:
		await taps(key)
		await frames(6)
	check(p.hook.has and p.kit.how == "" and p.hook.mood == "", "on the roof 3, 4 and F leave the hook alone")

func bought_once(a, p) -> void:
	a.cash = 9000
	var stand = a.yard.stand("kit", "hook", Vector3(18, 0, 18), 0.0, 0.0)
	await frames(2)
	check(stand.blocked() == "" and "[F]" in stand.prompt() and "tap F" in stand.details()[1], "the stand sells the hook and says the key (%s)" % [stand.details()])
	stand.gifted = true
	var price: int = stand.price()
	stand.use()
	stand.use()
	check(p.hook.has and a.cash == 9000 - price and stand.blocked() == "You have the hook" and p.kit.have == ["", ""], "the player buys one hook and no second ($%d left, %s)" % [a.cash, stand.blocked()])

func back_up(a, p) -> void:
	await falls(a, p)
	check(p.edge.how == "falls" and p.edge.says() == "" and p.hook.mood == "", "in the first moment there is no hook and no tag")
	check(await until_hook(p, "waits", 30) and is_instance_valid(p.hook.launcher), "then the launcher comes up into the fist")
	await frames(24)
	check(p.edge.says() == "" and p.limbs.place == Callable(p.hook, "fist"), "and no tag says anything before the moment")
	check(await until_hook(p, "opens") and p.edge.says() == "[F] Shoot the hook at the ledge", "at the moment the tag says the key (%s, %.1f s)" % [p.edge.says(), p.edge.t])
	await physics_frame
	await process_frame
	check(p.hook.glint.visible, "and the claw glints")
	await frames(12)
	var deepest: float = p.last.fell()
	await taps()
	check(p.hook.mood == "flies" and not p.hook.has, "F shoots the hook, and the hook is used up")
	var highest := -INF
	for i in 60 * 4:
		await physics_frame
		deepest = maxf(deepest, a.floor_y(4) - p.camera.global_position.y)
		highest = maxf(highest, p.camera.global_position.y - a.floor_y(4))
		if p.edge.how == "" and p.is_on_floor():
			break
	check(highest > 3.6, "the rope yanks the player up and over the edge (%.0f m down, then %.1f m over the floor)" % [deepest, highest])
	var secs := await lands_again(p)
	check(a.wave == 4 and a.is_roof(p.position) and absf(p.position.y - a.floor_y(4)) < 0.3 and p.health == 100, "and the player stands on the same floor again (%.1f s, %d health)" % [secs, p.health])
	check(p.last.how == "" and p.last.fallen == 0 and not is_instance_valid(p.last.wall) and p.hook.launcher == null, "nothing of the fall is left")
	check(p.holds.now().is_empty() and p.holds.can_you(p.Holds.MOVE) and p.holds.can_you(p.Holds.SHOOT), "and the player can walk and shoot %s" % [p.holds.now()])

func too_early(a, p) -> void:
	await falls(a, p)
	await until_hook(p, "waits")
	await taps()
	check(p.hook.mood == "waits" and p.hook.tries == 2, "F while the hand still comes off the stone does nothing")
	while p.edge.t < p.hook.WAITS + 0.1:
		await physics_frame
	await taps()
	check(p.hook.mood == "scrapes" and "Too early" in p.edge.says() and p.hook.has, "F too early: the claw scrapes off the wall (%s)" % p.edge.says())
	await frames(10)
	check(p.hook.tip.distance_to(p.hook.graze) < 3 and absf((p.hook.tip - p.edge.top(p.edge.s)).dot(p.edge.off)) < 0.9, "the claw is at the wall (%.1f m)" % p.hook.tip.distance_to(p.hook.graze))
	await taps()
	check(p.hook.mood == "scrapes" and p.edge.how == "falls", "F does nothing while the player reels the rope in")
	check(await until_hook(p, "waits") and await until_hook(p, "opens") and p.hook.lasts() < p.hook.LASTS[0], "the moment comes once more, a little shorter (%.1f s)" % p.edge.t)
	await frames(12)
	await taps()
	check(p.hook.mood == "flies" and not p.hook.has, "and the second shot counts")
	await lands_again(p)
	check(a.wave == 4 and a.is_roof(p.position), "and brings the player back up")
	# Twice too early
	await falls(a, p)
	for k in 2:
		await until_hook(p, "waits")
		while p.edge.t < p.hook.WAITS + 0.1:
			await physics_frame
		await taps()
	await until_hook(p, "opens")
	check(p.edge.how == "falls" and p.hook.mood == "" and p.hook.launcher == null and p.hook.has and p.limbs.place == Callable(p.edge, "glove"), "twice too early: the fall goes on as without a hook, and the player keeps the hook")

func too_late(a, p) -> void:
	await falls(a, p)
	await until_hook(p, "opens")
	await frames(int(p.hook.LASTS[0] * 60) + 4)
	check(p.hook.mood == "" and p.hook.launcher == null and p.edge.says() != "[F] Shoot the hook at the ledge", "after half a second the moment is gone")
	await taps()
	check(p.hook.mood == "" and p.edge.how == "falls" and p.hook.has, "F too late shoots nothing, and the player keeps the hook")

# F at the wall is the glove's, also with a hook, and the player comes in through a window with the hook still there.
func glove_first(a, p) -> void:
	await falls(a, p)
	Input.action_press("forward")
	for k in 200:
		if p.hook.at_wall():
			break
		if p.hook.mood == "opens": # this fall's moment came first
			p.hook.turn_to("waits")
			p.hook.left = 1.0
		await physics_frame
	p.hook.left = maxf(p.hook.left, 0.2)
	Input.action_press("use")
	await frames(3)
	check(p.last.grinding > 0.5 and p.hook.mood == "" and p.hook.launcher == null, "F at the wall lays the glove on the wall, and the launcher goes down (%s)" % p.hook.mood)
	var shot := false
	for k in 60 * 8:
		shot = shot or p.hook.mood != ""
		if p.edge.how != "falls":
			break
		await physics_frame
	Input.action_release("use")
	Input.action_release("forward")
	check(not shot and a.wave == 3 and not a.over and p.hook.has, "holding F brakes all the way into a window, and the hook is still there (floor %d)" % a.wave)

# When the moment comes, over many falls.
func sooner_or_later(a, p) -> void:
	var at := []
	for k in 8:
		await falls(a, p)
		if await until_hook(p, "opens"):
			at.append(snappedf(p.edge.t, 0.01))
		p.edge.ends()
		p.last.stops()
		await frames(5)
	check(at.size() == 8 and at.min() > 0.9 and at.max() < 1.75 and at.max() - at.min() > 0.08, "the moment comes sooner or later, never in the first moment %s" % [at])

func into_a_crowd(a, p) -> void:
	var e := await falls(a, p)
	var crowd := []
	for k in 5:
		crowd.append(dummy(a, p.edge.inside((k - 2) * 0.8) - e.off * (0.9 + k % 2)))
	await right_shot(p)
	var down := 0
	for i in 60 * 4:
		await physics_frame
		down = maxi(down, crowd.filter(func(enemy: Variant): return not is_instance_valid(enemy) or not enemy.parts.is_empty()).size())
	check(down >= 3 and a.is_roof(p.position), "coming down knocks over the enemies who wait there (%d of 5)" % down)

func too_deep(a, p) -> void:
	await falls(a, p)
	p.hook.tries = 0
	while p.edge.how == "falls" and not p.last.enters and a.floor_y(4) - p.edge.eyes.y < p.hook.ROPE - 8 and not a.over:
		await physics_frame
	p.hook.tries = 2
	var came: bool = await until_hook(p, "opens")
	await taps()
	check(not came and not p.edge.says().contains("hook") and p.hook.mood == "" and p.hook.has, "too far down the moment doesn't come any more")

# With no window left the hook is the only way.
func last_chance(a, p) -> void:
	p.last.fallen = 2
	await falls(a, p)
	await frames(40)
	await taps() # too early, and the player gets the second shot before the ground comes
	var second: bool = await right_shot(p)
	await frames(20)
	await lands_again(p)
	check(second and not a.over and a.wave == 4 and p.health == 100, "with no window left the hook still saves the player, also with the second shot")

# With friends the player falls only a moment, and comes to by the stairs.
func short_fall(a, p) -> void:
	var brief := func() -> void:
		await falls(a, p)
		p.last.hauled_out()
		p.edge.t = 0.0
		p.edge.from = p.edge.eyes
		p.hook.begins()
	var never := 0
	for k in 20: # one moment in fifteen came a step too late
		await brief.call()
		never += int(not await until_hook(p, "opens"))
		p.edge.ends()
	check(never == 0, "however late the moment, there is one in every short fall (%d without)" % never)
	for second in [false, true]:
		await brief.call()
		if second: # and without the shot the fall ends as ever
			var came: bool = await until_hook(p, "opens")
			await until(func() -> bool: return p.edge.how == "", 3.0)
			check(came and p.hook.has and p.hook.launcher == null and a.is_roof(p.position), "without a shot the short fall ends by the stairs, with the hook")
			continue
		var shot: bool = await right_shot(p)
		await lands_again(p)
		check(shot and p.health == 100 and p.edge.how == "" and a.is_roof(p.position), "the moment also comes in the short fall with friends (%d health)" % p.health)

func clinging(a, p) -> void:
	await falls(a, p)
	var enemy = dummy(a, p.position)
	p.last.partner = null
	if p.last.Hauler.can_fall(enemy):
		p.last.partner = p.last.Hauler.new(p.last, enemy, 0)
		p.last.partner.over_with_you(p.edge.eyes)
		p.last.partner.turn_to("clings")
	await frames(int(p.last.LOST * 60) + 10)
	if p.last.partner and p.last.partner.mood == "clings":
		check(p.hook.mood == "" and "Kick" in p.edge.says(), "with an enemy on the arm the player has to kick the enemy off first (%s)" % p.edge.says())
	p.last.partner = null
	var shot: bool = await right_shot(p)
	await frames(20)
	await lands_again(p)
	check(shot and a.wave == 4 and p.health > 0, "and then the launcher comes up and the hook works")

# Many edges of the floor, also beside lamps and stones.
func every_side(a, p) -> void:
	var edges := []
	for c: Vector2i in a.map:
		if p.edge.stands(c, 0):
			for way: Vector2i in a.Floors.WAYS:
				if a.map.get(c + way, " ") == " ":
					var out := Vector3(way.x, 0, way.y)
					var at: Vector3 = a.cell_center(c.x, c.y) + out * 0.5 + Vector3.UP * a.level.position.y
					var e: Dictionary = p.edge.find(at, out)
					if e and not p.edge.in_shaft(c + way):
						edges.append([at, e])
	var bad := []
	for k in 8:
		var edge: Array = edges[(k * edges.size() + 3) / 8]
		p.position = edge[0]
		await falls(a, p, edge[1])
		await right_shot(p)
		await frames(10)
		await lands_again(p)
		if a.wave != 4 or not a.is_roof(p.position) or absf(p.position.y - a.floor_y(4)) > 0.4 or p.health < 100:
			bad.append([k, p.position, p.health, p.edge.how, a.wave])
			break
	check(bad.is_empty(), "from eight sides of the tower the hook brings the player back %s" % [bad])
