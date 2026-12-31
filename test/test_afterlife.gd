extends "res://test/test_fps.gd"
# THE COLLECTOR (collector.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_afterlife.gd -- collector    With the name of a function after `collector`, only that function.

func _initialize() -> void:
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["comes_late", "shrugs", "takes", "over", "lured", "thrown", "left_behind", "every_plan"]:
		var a: Node3D = await new_game()
		await call(part, a, a.player)
		a.free()
		await frames(2)
	await finish()

# On floor 4, with nobody else there, and the Collector 5 m from the player.
func brings(a, p, floor_number := 6) -> void:
	a.go_to_floor(floor_number)
	a.timer = 40.0
	a.to_spawn = 0
	await frames(5)
	a.collector.calls()
	a.collector.t = a.collector.KNOCKS - 0.1 # the knocks are tested once
	for i in 60 * 40:
		await physics_frame
		if a.collector.stage == "here":
			break
	check(a.collector.stage == "here", "the Collector comes up (%s, %.1f s)" % [a.collector.stage, a.collector.t])
	a.timer = 40.0

func comes_late(a, p) -> void:
	p.god = true
	for n: int in [1, 2, 5, 10]:
		a.go_to_floor(n)
		check(a.collector.left == INF, "nobody comes on floor %d" % n)
	a.go_to_floor(6)
	var secs: float = a.collector.left
	check(secs > 180 and secs < 500, "a fight on floor 6 has %.0f seconds" % secs)
	a.timer = 40.0
	a.collector.left = 1.0
	a.to_spawn = 0
	await frames(90)
	a.timer = 40.0
	check(a.collector.stage == "knocks", "three knocks first (%s)" % a.collector.stage)
	await frames(60 * 9)
	check(a.collector.stage == "opens" and a.collector.hole.root != null, "and then the stones open (%s)" % a.collector.stage)
	a.go_to_floor(6)
	a.hud.console.run("clear")
	await frames(30)
	check(a.next != null and absf(a.collector.left - a.collector.AFTER) < 3, "a cleared floor belongs to the player for two minutes (%.0f)" % a.collector.left)
	check(a.alive == 0 and get_nodes_in_group("collectors").is_empty(), "and nobody counts the Collector")

func shrugs(a, p) -> void:
	p.god = true
	await brings(a, p)
	var c = a.collector.figure
	check(a.alive == 0 and not c.is_in_group("enemies"), "nobody counts the Collector (%d alive)" % a.alive)
	for k in 30:
		c.hurt(500)
		c.blasted(c.position + Vector3.RIGHT, 300)
		c.chill(2.0, 50, 100)
		await frames(3)
	check(is_instance_valid(c) and c.mode in ["walks", "reaches", "leans", "tips", "falls"], "bullets, blasts and ice do nothing")
	# The same pace, whatever happens.
	if c.mode == "walks":
		p.position = c.position + Vector3(0, 0, 0) + (a.level.position + Vector3(18, 0, 16) - c.position).normalized() * 9
		p.position.y = a.level.position.y + 0.05
		await frames(60)
		var from: Vector3 = c.position
		await frames(120)
		var fast: float = c.position.distance_to(from) / 2
		check(fast > 0.7 and fast < 1.3 or c.mode != "walks", "the Collector walks at %.2f m/s" % fast)

func takes(a, p) -> void:
	a.cash = 1000
	await brings(a, p)
	a.cash = 1000
	p.add_perk("deep")
	p.guns.assign([a.Guns.make("pistol"), a.Guns.make("rifle")])
	p.loadout.equip(1)
	var c = a.collector.figure
	for what: Array in [["money", func() -> bool: return a.cash == 500], ["upgrade", func() -> bool: return p.perks.is_empty()], ["gun", func() -> bool: return p.guns.size() == 1 and p.weapon().id == "pistol"]]:
		check(a.collector.wants() == what[0], "next is the %s (%s)" % [what[0], a.collector.wants()])
		a.collector.takes(c.position)
		await frames(5)
		check(what[1].call(), "the Collector takes the %s" % what[0])
	check(a.collector.wants() == "life", "and at last the player")
	a.collector.gives_back()
	check(a.cash == 1000 and p.perks == ["deep"] and p.guns.size() == 2, "everything comes back ($%d, %s, %d guns)" % [a.cash, p.perks, p.guns.size()])
	a.collector.touches = 3
	a.collector.takes(c.position)
	await frames(3)
	check(a.over or p.last.how != "", "the last touch ends the run (%s)" % p.last.how)

# A place at the parapet with nothing in the way, and which way is out.
func rim_of(a) -> Array:
	return an_edge(a)

func over(a, p) -> void:
	p.god = true
	await brings(a, p)
	var c = a.collector.figure
	var edge: Array = rim_of(a)
	c.position = edge[0] - edge[1] * 0.3
	p.position = edge[0] - edge[1] * 1.6
	c.rests_for = 60.0
	a.collector.touches = 0
	a.cash = 800
	a.collector.takes(c.position)
	for k in 6: # V
		c.stagger(edge[1], 7.5)
		await frames(20)
		if c.mode == "tips":
			break
	check(c.mode in ["tips", "falls"], "some kicks at the edge send the Collector over (%s, %.1f)" % [c.mode, c.pressed])
	await frames(90)
	check(a.collector.stage == "" and a.cash == 800, "and the money falls out of the coat (%s, $%d)" % [a.collector.stage, a.cash])
	check(a.collector.left > 100, "two quiet minutes (%.0f)" % a.collector.left)
	await frames(60 * 6)
	check(not is_instance_valid(a.collector.figure), "nothing is left of the Collector")
	a.collector.left = 0.1
	a.timer = 40.0
	for i in 60 * 30:
		await physics_frame
		a.timer = 40.0
		if a.collector.stage == "here":
			break
	check(a.collector.stage == "here" and a.collector.dusty > 0.9, "the Collector comes back, dusty (%s)" % a.collector.stage)

# With the back to the edge, and out of the way in the last moment.
func lured(a, p) -> void:
	p.god = true
	await brings(a, p)
	var c = a.collector.figure
	var edge: Array = rim_of(a)
	p.position = edge[0] + edge[1] * 0.1 + Vector3.UP * 0.05
	c.position = edge[0] - edge[1] * 2.6
	c.rests_for = 0.0
	for i in 60 * 8:
		await physics_frame
		if c.mode == "reaches":
			if c.t > 0.7:
				p.position += edge[1].cross(Vector3.UP) * 2.5
				break
	check(c.mode == "reaches", "the arm comes up (%s)" % c.mode)
	for i in 120:
		await physics_frame
		if c.mode == "leans":
			break
	check(c.mode == "leans" and a.collector.touches == 0, "the hand goes over the stone (%s)" % c.mode)
	await frames(30)
	c.hurt(35)
	check(c.mode == "tips", "and one bullet is enough (%s)" % c.mode)

func thrown(a, p) -> void:
	p.god = true
	await brings(a, p)
	var c = a.collector.figure
	c.grab(c.position + Vector3.UP * 2)
	await frames(30)
	check(c.mode == "lifted" and c.position.y > a.level.position.y + 0.3, "the gravity gun lifts the Collector (%s)" % c.mode)
	c.throw_to([a.level.position + Vector3(18, 1.5, 16)], 100)
	for i in 240:
		await physics_frame
		if c.mode == "walks":
			break
	check(c.mode == "walks" and absf(c.position.y - a.level.position.y) < 0.5, "thrown on the floor, the Collector stands there again (%s, %s)" % [c.mode, c.position])
	c.grab(c.position + Vector3.UP * 2)
	await frames(30)
	var edge: Array = rim_of(a)
	c.throw_to([edge[0] + Vector3.UP * 2.2, edge[0] + edge[1] * 6 + Vector3.DOWN * 4, edge[0] + edge[1] * 12 + Vector3.DOWN * 20], 100)
	for i in 240:
		await physics_frame
		if not is_instance_valid(c) or c.mode == "falls":
			break
	await frames(3)
	check(a.collector.stage == "", "thrown over the edge, the Collector is gone (%s)" % a.collector.stage)

func left_behind(a, p) -> void:
	p.god = true
	await brings(a, p)
	a.hud.console.run("clear")
	for i in 60 * 6:
		await physics_frame
		if a.next and a.is_up():
			break
	check(a.next != null, "the floor ends while the Collector is here")
	await frames(120)
	var well: Rect2 = a.stairwell(a.wave)
	p.position = Vector3(well.get_center().x, a.floor_y(a.wave) + 3.2, well.get_center().y)
	var on := 0
	for i in 60 * 14:
		await physics_frame
		p.velocity = Vector3.ZERO
		p.position = Vector3(well.get_center().x, maxf(p.position.y, a.floor_y(a.wave) + 3.0), well.get_center().y)
		on += int(well.has_point(Vector2(a.collector.figure.position.x, a.collector.figure.position.z)))
	check(on == 0, "the Collector never stands on the stairs (%d steps)" % on)
	var n: int = a.wave
	p.position = a.by_stairs(0, 0) + Vector3.UP * (a.floor_y(n + 1) + 0.1)
	p.position.z = well.position.y - 1.5 if a.stairs_of(n).up < 0 else well.end.y + 1.5
	await frames(20)
	if a.wave == n:
		a.enter_next()
	check(a.wave == n + 1 and a.collector.figure == null, "the player goes up, and the Collector stays behind")
	await frames(60 * 4)
	check(get_nodes_in_group("collectors").is_empty(), "and is gone")

# The Collector gets out of the hole on all kinds of floors, and to the player.
func every_plan(a, p) -> void:
	p.god = true
	for n: int in [4, 8, 9, 12]:
		a.go_to_floor(n)
		if a.crane:
			continue
		a.timer = 40.0
		a.to_spawn = 0
		await frames(5)
		a.collector.calls()
		a.collector.t = a.collector.KNOCKS - 0.1
		var secs := 0.0
		while secs < 75:
			await physics_frame
			secs += 1 / 60.0
			a.timer = 40.0
			if a.collector.stage == "here" and a.collector.figure.mode == "reaches":
				break
		var c = a.collector.figure
		check(is_instance_valid(c) and c.mode == "reaches", "floor %d (%s): the Collector gets to the player in %.0f s (%s, %s)" % [n, a.Floors.plan_of(a.tower_seed, n), secs, a.collector.stage, str(c.position - p.position) if is_instance_valid(c) else ""])
