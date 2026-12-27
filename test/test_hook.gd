extends "res://test/test_edge.gd"
# The zipline hook (hook.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_hook.gd -- hook    With the name of a function after the suite, only that function.

func _initialize() -> void:
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["on_the_roof", "back_up", "into_a_crowd", "too_deep", "last_chance", "clinging", "every_side"]:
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

func press_hook(n := 2) -> void:
	Input.action_press("kit1")
	await frames(n)
	Input.action_release("kit1")

# The player loses the grip and falls. side: which edge, counted from the nearest.
func falls(a, p, e := {}) -> Dictionary:
	p.kit.have[0] = "hook"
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

func on_the_roof(a, p) -> void:
	p.kit.have[0] = "hook"
	await press_hook()
	await frames(10)
	check(p.kit.have[0] == "hook" and p.kit.how == "" and p.hook.mood == "", "on the roof the hook stays in the pocket")

func back_up(a, p) -> void:
	await falls(a, p)
	check(p.edge.how == "falls" and p.edge.says() == "", "in the first moment no tag says anything")
	await frames(40)
	check("[3] Shoot the hook" in p.edge.says(), "then the tag says the key (%s)" % p.edge.says())
	var deepest: float = p.last.fell()
	await press_hook()
	check(p.hook.mood == "flies" and p.kit.have[0] == "", "3 shoots the hook, and the hook is used up")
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

func into_a_crowd(a, p) -> void:
	var e := await falls(a, p)
	var crowd := []
	for k in 5:
		crowd.append(dummy(a, p.edge.inside((k - 2) * 0.8) - e.off * (0.9 + k % 2)))
	await frames(40)
	await press_hook()
	var down := 0
	for i in 60 * 4:
		await physics_frame
		down = maxi(down, crowd.filter(func(enemy: Variant): return not is_instance_valid(enemy) or not enemy.parts.is_empty()).size())
	check(down >= 3 and a.is_roof(p.position), "coming down knocks over the enemies who wait there (%d of 5)" % down)

func too_deep(a, p) -> void:
	await falls(a, p)
	while p.edge.how == "falls" and not p.last.enters and a.floor_y(4) - p.edge.eyes.y < p.hook.ROPE + 1 and not a.over:
		await physics_frame
	var said: bool = "hook" in p.edge.says()
	await press_hook()
	check(not said and p.hook.mood == "" and p.kit.have[0] == "hook", "too far down the hook doesn't reach the ledge any more")

# With no window left the hook is the only way.
func last_chance(a, p) -> void:
	p.last.fallen = 2
	await falls(a, p)
	await frames(60)
	await press_hook()
	await frames(20)
	await lands_again(p)
	check(not a.over and a.wave == 4 and p.health == 100, "with no window left the hook still saves the player")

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
		check(not p.hook.can() and "Kick" in p.edge.says(), "with an enemy on the arm the player has to kick the enemy off first (%s)" % p.edge.says())
	p.last.partner = null
	await frames(2)
	await press_hook()
	await frames(20)
	await lands_again(p)
	check(a.wave == 4 and p.health > 0, "and then the hook works")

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
		await frames(35 + k * 4)
		await press_hook()
		await frames(10)
		await lands_again(p)
		if a.wave != 4 or not a.is_roof(p.position) or absf(p.position.y - a.floor_y(4)) > 0.4 or p.health < 100:
			bad.append([k, p.position, p.health, p.edge.how, a.wave])
			break
	check(bad.is_empty(), "from eight sides of the tower the hook brings the player back %s" % [bad])
