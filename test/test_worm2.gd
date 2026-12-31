extends "res://test/test_worm.gd"
# The worm, and a player who does everything wrong. After each mistake the world has to add up (`adds_up`) and the floor has to end (`ends`).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_worm2.gd -- mistakes
#   -- mistakes      five towers, and each mistake on one of the towers
#   -- mistakes 23   one tower, all mistakes
#   -- mistakes 23 swallowed_and_jumps    one tower, one mistake
#   -- robot         a bot shoots and climbs through floors on which the worm comes again and again

const TOWERS := [1, 7, 23, 40, 861501]
const MISTAKES := ["dies_beside", "falls_off", "hook_in_the_air", "swallowed_and_jumps", "jumps_while_dying", "bang_in_the_throat", "bell_in_the_throat", "coffin_meanwhile", "empty_guns", "thrown_in", "enemy_thrown_in", "beside_a_wall", "slides_and_jumps", "next_floor_meanwhile", "brute_in_the_way", "on_the_street", "rides_a_brute"]

var a: Node3D
var p
var tower := 0
var what := ""

func mistakes() -> void:
	var args := Array(OS.get_cmdline_user_args())
	for t: int in TOWERS if args.size() < 2 else [int(args[1])]:
		tower = t
		for k in MISTAKES.size() if args.size() < 3 else 1:
			what = MISTAKES[(k + t) % MISTAKES.size()] if args.size() < 3 else args[2]
			if args.size() < 2 and MISTAKES.find(what) % 5 != TOWERS.find(t):
				continue
			seed(t * 100 + k)
			a = await with_worm(t)
			p = a.player
			print("--- tower %d, floor %d (%s): %s" % [t, a.wave, a.Floors.plan_of(t, a.wave), what])
			await call(what)
			await adds_up()
			a.free()
			await frames(2)

func robot() -> void:
	for go in 2:
		a = await new_game()
		p = a.player
		a.tower_seed = TOWERS[go]
		p.guns.assign([a.Guns.make("rifle", 2)])
		p.loadout.equip(0)
		var first: int = a.worm.next_one()
		a.go_to_floor(first)
		var calls := 0
		var gulps := 0
		var downs := 0
		var was := first
		var in_there := false
		for i in 60 * 300:
			await physics_frame
			if p.health < 50 and p.health > 0:
				p.health = 100
			if i % 300 == 0:
				p.loadout.refill() if p.loadout.has_method("refill") else a.hud.console.run("ammo")
				if a.worm.mood == "" and not a.worm.asked and not a.next and a.worm.calls() == "Listen":
					calls += 1
			if a.worm.gullet and a.worm.gullet.how == "swallowed":
				gulps += int(not in_there)
				if i % 25 == 0:
					p.holds.hit()
			in_there = a.worm.gullet != null
			downs += int(a.wave < was)
			was = a.wave
			if a.over or a.wave > first:
				break
			play(a, i)
		release()
		check(a.wave > first and not a.over, "the bot clears and climbs a floor with the worm (tower %d, floor %d to %d, worm asked %d times, swallowed %d times, %d times down, health %d, %d alive, to come %d, worm '%s', stage '%s', at %s, last '%s', edge '%s')" % [a.tower_seed, first, a.wave, calls, gulps, downs, p.health, a.alive, a.to_spawn, a.worm.mood, a.stage.now(), p.position - a.level.position, p.last.how, p.edge.how])
		a.free()
		await frames(2)

func say(ok: bool, text: String) -> void:
	check(ok, "tower %d, %s: %s" % [tower, what, text])

# Nothing of the worm holds the player, the player stands on a floor and in no wall, the count is right, and the floor ends.
func adds_up() -> void:
	for k in 1500: # whatever goes on comes to an end without help
		if a.over or a.worm.mood == "" and not a.worm.gullet and not p.edge.how and not p.flight.how and not p.fall.helpless() and not p.last.how and not p.suit and p.is_on_floor():
			break
		if p.edge.how == "hangs" or p.suit:
			p.edge.ends()
			if p.suit:
				p.suit.get_off()
			p.position = a.by_stairs(0, 1.5) + Vector3.UP * (a.level.position.y + 0.05)
		await frames(1)
	if a.over:
		say(a.worm.gullet == null or a.worm.gullet.over, "the player is dead")
		return
	say(a.worm.mood == "" and a.worm.gullet == null and not p.holds.has("gullet"), "the worm is through (mood '%s', gullet %s)" % [a.worm.mood, a.worm.gullet])
	var high: float = p.position.y - a.level.position.y
	var walkway: bool = a.rig != null and a.rig.holds(p.position) and absf(absf(high) - a.Rig.HIGH) < 0.5 # through a grave onto the floor below, and that floor may be a rig
	say(p.collision_mask == p.MEETS and (absf(high) < 1.5 or walkway), "the player stands on the floor or on a walkway (floor %d, %s, holds %s, mask %d)" % [a.wave, p.position - a.level.position, p.holds.now(), p.collision_mask])
	say(a.map.get(a.cell_of(p.position), " ") not in ["#", " "] or a.worm.Tunnel.mouths(a).any(func(m: Vector3) -> bool: return m.distance_to((p.position - a.level.position) * Vector3(1, 0, 1)) < 3.5), "and in no wall ('%s')" % a.map.get(a.cell_of(p.position), " "))
	say(a.alive == a.get_tree().get_node_count_in_group("enemies"), "%d alive, and as many enemies (%d)" % [a.alive, a.get_tree().get_node_count_in_group("enemies")])
	if a.next or a.goal or a.wave % 5 == 0: # a floor with a job or a boss ends in another way
		return
	var n: int = a.wave
	p.god = true
	a.to_spawn = 0
	a.timer = 0.5
	for k in 3000:
		if a.next or a.wave != n:
			break
		if k % 60 == 0:
			a.slay_all()
		if k % 60 == 30 and p.edge.how == "hangs":
			p.edge.ends()
			p.position = a.by_stairs(0, 1.5) + Vector3.UP * (a.level.position.y + 0.05)
		await frames(1)
	say(a.next != null or a.wave != n, "the floor ends (%d alive, to come %d, timer %.1f, stage '%s', mood '%s', worm '%s')" % [a.alive, a.to_spawn, a.timer, a.stage.now(), a.rush.mood, a.worm.mood])

# Steps the player right before the mouth.
func before_the_mouth(far := 1.2) -> void:
	var at: Vector3 = a.worm.way.at(a.worm.s + far).origin
	if at.y > a.level.position.y:
		p.position = Vector3(at.x, a.level.position.y + 0.05, at.z)
		p.velocity = Vector3.ZERO

func crowd(many: int) -> void:
	for k in many:
		a.spawn_enemy("walker")

# --- The mistakes ---

func dies_beside() -> void:
	await until(a, "signs")
	p.god = false
	p.health = 5
	for i in 900:
		if a.worm.mood == "goes" and not p.down and not p.last.how and not p.edge.how and not a.over:
			var side: Vector3 = a.worm.way.at(a.worm.s - 4) * (Vector3.RIGHT * 1.5)
			if side.y > a.level.position.y:
				p.position = Vector3(side.x, a.level.position.y + 0.05, side.z)
		if a.worm.mood == "" or a.over:
			break
		await frames(1)
	say(p.last.how != "" or p.down or a.over or p.edge.how, "the side of the worm hits the player ('%s', %d health)" % [p.last.how, p.health])

func falls_off() -> void:
	await until(a, "goes")
	a.hud.console.run("fall")
	for i in 300:
		await frames(1)

func hook_in_the_air() -> void:
	p.hook.has = true
	var n: int = a.wave
	await until(a, "goes")
	a.hud.console.run("fall")
	var shot := false
	for i in 500:
		if p.hook.mood == "opens" and not shot:
			shot = true
			Input.action_press("use")
			await frames(2)
			Input.action_release("use")
		await frames(1)
		if shot and not p.edge.how:
			break
	say(shot and a.wave == n, "the zipline hook brings the player back up while the worm is there (floor %d of %d)" % [a.wave, n])

func swallowed_and_jumps() -> void:
	await swallowed(a)
	await frames(30)
	a.hud.console.run("floor %d" % (a.wave + 1))
	await frames(60)
	a.timer = INF
	a.slay_all()
	say(a.worm.gullet == null and a.worm.body == null, "nothing of the worm on the other floor")

func jumps_while_dying() -> void:
	await until(a, "goes")
	for i in 200:
		if a.worm.is_out():
			break
		await frames(1)
	a.worm.hurts(a.worm.full)
	await frames(40)
	say(a.worm.mood == "dying", "the worm dies")
	a.hud.console.run("floor %d" % (a.wave - 1))
	await frames(60)
	a.timer = INF
	a.slay_all()

func bang_in_the_throat() -> void:
	await swallowed(a)
	await frames(20)
	a.kaboom()
	await frames(400)

func bell_in_the_throat() -> void:
	a.timer = 1.0
	await swallowed(a)
	a.hud.console.run("bell")
	a.hud.console.run("horde")
	await frames(400)
	a.slay_all()

func coffin_meanwhile() -> void:
	p.kit.add("mech")
	await until(a, "signs")
	a.hud.console.run("ride")
	for i in 700:
		if a.worm.mood == "goes" and p.suit:
			before_the_mouth(2.4)
		if a.worm.mood == "":
			break
		await frames(1)
	await frames(60)

func empty_guns() -> void:
	p.god = false
	for g in p.guns:
		g.mag = 0
		g.spare = 0
	await swallowed(a)
	for k in 6:
		Input.action_press("melee")
		await frames(4)
		Input.action_release("melee")
		await frames(26)
	say(not a.over and a.worm.gullet == null, "with V alone the player gets out (%d health)" % p.health)

# Open floor beside a hole.
func beside(hole: Vector3) -> Vector3:
	for far: float in [6.0, 5.0, 4.0, 3.0]:
		for w: Vector2i in a.Floors.WAYS:
			var at: Vector3 = hole + Vector3(w.x, 0, w.y) * far + Vector3(0.5, 0, 0.5)
			if a.map.get(a.cell_of(at), " ") == ".":
				return at
	return a.by_stairs(0, 1.5) + Vector3.UP * a.level.position.y

# A brute throws the player down a hole.
func thrown_in() -> void:
	await pass_alone(a)
	var hole: Vector3 = a.worm.Tunnel.mouths(a)[0] + Vector3.UP * a.level.position.y
	p.position = beside(hole) + Vector3.UP * 0.05
	await frames(5)
	var n: int = a.wave
	say(p.flight.lifted(-1, p.position + Vector3.UP * 3.0), "the player is lifted")
	await frames(10)
	p.flight.sent(p.camera.global_position, ((hole + Vector3.DOWN * 3) - p.camera.global_position).normalized())
	await frames(2)
	p.position = hole + Vector3.UP * 1.5
	p.flight.goes_on(Vector3.DOWN * 9)
	for i in 700:
		await frames(1)
	say(p.position.y > a.level.position.y - 0.5 or a.over, "and is not left in the hole (floor %d of %d, %s, flight '%s', last '%s', edge '%s')" % [a.wave, n, p.position - a.level.position, p.flight.how, p.last.how, p.edge.how])

func enemy_thrown_in() -> void:
	await pass_alone(a)
	var hole: Vector3 = a.worm.Tunnel.mouths(a)[0] + Vector3.UP * a.level.position.y
	for kind: String in ["walker", "runner", "brute"]:
		var e = dummy(a, hole + Vector3(0, 1.0, 0), kind)
		a.hurl(e, Vector3.DOWN, 9, 0)
	await frames(600)
	print("   three enemies thrown down: %d alive, %d on the way back up, floor %d" % [a.alive, a.debt.climbing.size(), a.wave])
	# A hole opens under enemies who are too big for the mouth, and nobody stays over the hole.
	var on_top: Array = ["brute", "walker", "spitter"].map(func(kind: String) -> Node3D: return dummy(a, hole + Vector3.UP * 0.05, kind))
	for e in on_top:
		e.speed = 2.0
	await frames(400)
	for e: Variant in on_top:
		if is_instance_valid(e) and e.health > 0:
			say(e.position.distance_to(hole) > 1.6, "a %s who stood over the hole gets away (%s from the hole, '%s')" % [e.kind, e.position - hole, a.map.get(a.cell_of(e.position), " ")])

# The worm goes past while the player stands between the worm and a wall.
func beside_a_wall() -> void:
	var stuck := 0
	for go in 3:
		await until(a, "goes")
		for i in 400:
			if a.worm.mood != "goes":
				break
			if i % 40 == 0:
				for k in range(2, 24, 2):
					var here: Transform3D = a.worm.way.at(a.worm.s - k)
					for side: float in [1.0, -1.0]:
						var at: Vector3 = here * (Vector3.RIGHT * side * 1.7)
						var out: Vector3 = here * (Vector3.RIGHT * side * 3.0)
						if absf(here.origin.y - a.level.position.y - 1.6) < 1 and a.map.get(a.cell_of(at), " ") == "." and a.map.get(a.cell_of(out), " ") in ["#", "c"]:
							p.position = Vector3(at.x, a.level.position.y + 0.05, at.z)
							p.velocity = Vector3.ZERO
							p.safe = 0.0
			await frames(1)
			if a.map.get(a.cell_of(p.position), " ") == "#" and not a.holes.through.has(a.cell_of(p.position)) and p.position.y - a.level.position.y < 2:
				var c: Vector2i = a.cell_of(p.position)
				if not a.ray(p.position + Vector3.UP * 0.9, p.position + Vector3.UP * 0.95 + Vector3.RIGHT * 0.02, 1).is_empty() or c not in a.holes.gone:
					stuck += 1
		if p.edge.how:
			p.edge.ends()
			p.position = a.by_stairs(0, 1.5) + Vector3.UP * (a.level.position.y + 0.05)
		await until(a, "")
	say(stuck == 0, "the player is never inside a wall (%d steps)" % stuck)

func slides_and_jumps() -> void:
	await pass_alone(a)
	p.position = a.worm.Tunnel.mouths(a)[0] + Vector3.UP * (a.level.position.y + 0.2)
	for i in 60:
		if a.worm.gullet:
			break
		await frames(1)
	say(a.worm.gullet != null, "the player slides")
	await frames(30)
	a.hud.console.run("floor %d" % (a.wave + 1))
	await frames(120)
	a.timer = INF
	a.slay_all()

# The floor is cleared while the worm is on the way, and the player walks up the stairs at once.
func next_floor_meanwhile() -> void:
	a.to_spawn = 0
	a.floor_cleared()
	for i in 900:
		if a.next and a.is_up():
			break
		await frames(1)
	a.worm.mood = ""
	var door: Array = a.worm.Tunnel.mouths(a)
	var free: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.worm.Tunnel.may_open(a, c))
	if free.size() > 4:
		a.worm.goes(Vector3(free[0].x, 0, free[0].y) * 2, p.position * Vector3(1, 0, 1), Vector3(free[-1].x, 0, free[-1].y) * 2, Vector3.ZERO)
	await frames(260)
	a.enter_next()
	var stairs: Rect2i = a.stairs_of(a.wave).cells
	p.position = a.cell_center(stairs.position.x, stairs.position.y - 1) + Vector3.UP * (a.level.position.y + 0.05)
	await frames(120)
	a.timer = INF
	a.slay_all()

# The worm eats the brute that the player sits on.
func rides_a_brute() -> void:
	await until(a, "signs") # while the player rides nothing new begins (stage.gd), so the worm is on the way already
	var b = dummy(a, p.position - p.basis.z * 1.7, "brute")
	b.rotation.y = p.rotation.y
	load("res://game/ride.gd").new(p, b)
	await frames(45)
	var rode: bool = p.holds.has("ride")
	for i in 700:
		if a.worm.mood == "goes" and p.holds.has("ride"):
			var at: Vector3 = a.worm.way.at(a.worm.s + 2.0).origin
			if at.y > a.level.position.y + 1:
				for e in a.near(p.position, 4):
					if e.kind == "brute":
						e.position = Vector3(at.x, a.level.position.y, at.z)
		if a.worm.mood == "" and i > 60:
			break
		await frames(1)
	say(rode and not p.holds.has("ride"), "the ride ends (%s)" % [p.holds.now()])

# The worm on floor 1, where no floor is below.
func on_the_street() -> void:
	a.go_to_floor(1)
	await frames(10)
	a.timer = INF
	a.slay_all()
	print("   on floor 1 the console says: %s" % a.worm.calls())
	await frames(700)
	var holes: Array = a.worm.Tunnel.mouths(a)
	if holes:
		p.position = holes[0] + Vector3.UP * (a.level.position.y + 0.2)
	await frames(300)
	say(is_instance_valid(a.level) and a.wave == 1, "nothing breaks on floor 1 (%d holes)" % holes.size())

func brute_in_the_way() -> void:
	await until(a, "signs")
	var kinds := ["brute", "floater", "summoner", "host", "necromancer", "gargoyle", "spitter", "brute"]
	for k in kinds.size():
		var at: Vector3 = a.worm.way.at(lerpf(a.worm.starts + 8, a.worm.ends - 7, k / 7.0)).origin
		dummy(a, Vector3(at.x, a.level.position.y, at.z), kinds[k])
	await until(a, "")
	say(a.worm.eaten > 1, "the worm eats %d of %d kinds of enemies on the way, and %d are alive" % [a.worm.eaten, kinds.size(), a.alive])
