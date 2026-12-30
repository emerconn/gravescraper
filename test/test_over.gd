extends "res://test/test_fps.gd"
# Late dodges, and enemies over the edge.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_over.gd -- edge

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["edge"]:
			await slips()
			await near_misses()
			await over_the_edge()
			await at_the_wall()
		_: check(false, "pass edge after --")
	await finish()

func slips() -> void:
	var a: Node3D = await new_game(true)
	a.timer = INF
	a.start_wave()
	a.timer = INF
	a.to_spawn = 0
	var p = a.player
	clear(a)
	# Shamblers run on after the shamblers' own hands, and take another zombie along.
	var e = await dodge_blow(a, p, "walker", 0.12, Vector2.RIGHT)
	var from: Vector3 = e.position
	check(e.upset != null, "dodge just before a blow lands, and the zombie goes on without the player")
	var behind = dummy(a, Vector3(18, 0, 5.6))
	behind.max_health = 100
	behind.health = 100
	var flew := false
	for i in 70:
		await physics_frame
		flew = flew or not behind.parts.is_empty()
	check(p.health == 100, "without touching you")
	check(flew and behind.health < 80, "a zombie behind the player takes the blow and goes down (%d left)" % behind.health)
	check(from.z - e.position.z > 1.2, "and the striking zombie lies there too (%.1f m on)" % (from.z - e.position.z))
	e = await dodge_blow(a, p, "walker", 0.12, Vector2.RIGHT)
	from = e.position
	await frames(60)
	check(from.z - e.position.z > 2.2 and from.z - e.position.z < 5.0 and (e.parts or e.rouse), "with nobody in the way the zombie falls face down a few metres on (%.1f m)" % (from.z - e.position.z))
	await frames(240)
	check(is_instance_valid(e) and e.health > 0 and e.parts.is_empty() and not e.upset and e.body.rotation == Vector3.ZERO, "and gets up again")
	e = await dodge_blow(a, p, "walker", 0.4, Vector2.RIGHT)
	check(e.upset == null, "too early is only a dodge")
	await frames(40)
	e = await dodge_blow(a, p, "walker", 0.12, Vector2.DOWN)
	var least := INF
	for i in 60:
		await physics_frame
		least = minf(least, Vector2(e.position.x - p.position.x, e.position.z - p.position.z).length())
	check(least > 0.5 and p.health == 100, "step back, and the zombie goes by beside the player (%.1f m)" % least)
	stand_at(a, p, Vector3(18, 0, 8))
	p.rotation.y = 0 # your back is turned
	p.stamina = 1.0
	e = dummy(a, Vector3(18, 0, 9.4))
	e.sees = true
	await frames(2)
	e.attack = 0.0
	for i in 90:
		await physics_frame
		if e.strike < e.wind_up and e.wind_up + 0.06 - e.strike <= 0.28:
			break
	p.dodge(Vector2.RIGHT)
	check(e.upset != null, "the dodge works against a zombie behind the player, with a little more time, because the player only hears that zombie")
	# Runners leave the floor.
	e = await dodge_blow(a, p, "runner", 0.12, Vector2.RIGHT, Vector3(18, 0, 14))
	from = e.position
	var high := 0.0
	for i in 80:
		await physics_frame
		high = maxf(high, e.position.y)
	check(from.z - e.position.z > 6 and p.health == 100, "a runner dives past you, absurdly far (%.1f m)" % (from.z - e.position.z))
	await frames(200)
	check(is_instance_valid(e) and e.parts.is_empty() and not e.soft and e.ram == 0, "and gets up from that as well")
	e = await dodge_blow(a, p, "runner", 0.12, Vector2.RIGHT, Vector3(18, 0, 14))
	var row := [dummy(a, Vector3(18, 0, 11)), dummy(a, Vector3(18.2, 0, 9))]
	for o in row:
		o.max_health = 100
		o.health = 100
	await frames(70)
	check(row.all(func(o) -> bool: return o.health < 60), "through everybody on the way (%s)" % [row.map(func(o): return o.health)])
	# The upgrades for the dodge
	p.perks.assign(["dance"])
	e = await dodge_blow(a, p, "walker", 0.12, Vector2.RIGHT, Vector3(18, 0, 14))
	from = e.position
	await frames(80)
	check(from.z - e.position.z > 6, "Last Dance: with the player's hand in the back any zombie flies like that (%.1f m)" % (from.z - e.position.z))
	p.perks.clear()
	# Acid
	stand_at(a, p, Vector3(18, 0, 8))
	p.stamina = 1.0
	behind = dummy(a, Vector3(18, 0, 5))
	behind.max_health = 100
	behind.health = 100
	var orb = a.Orb.new()
	orb.arena = a
	orb.position = p.position + Vector3(0, 1.25, 1.3)
	orb.aim(p.position + Vector3.UP * 1.25, 6.5)
	a.game.add_child(orb)
	await frames(2)
	p.dodge(Vector2.RIGHT)
	await frames(60)
	check(p.health == 100 and behind.health < 80, "acid the player slips past burns a zombie behind the player (%d left)" % behind.health)
	# A parasite
	stand_at(a, p, Vector3(18, 0, 8))
	p.stamina = 1.0
	p.bare = 99.0
	behind = dummy(a, Vector3(18.2, 0, 5.4))
	behind.max_health = 100
	behind.health = 100
	var bug = a.Leech.new()
	bug.arena = a
	bug.position = Vector3(18, 0, 10.6)
	a.game.add_child(bug)
	a.alive += 1
	bug.rising = 0
	bug.attack = 0.0
	for i in 200:
		await physics_frame
		if bug.flying and bug.leaping:
			break
	await frames(4)
	p.dodge(Vector2.RIGHT)
	var rode := false
	for i in 260:
		await physics_frame
		rode = rode or is_instance_valid(bug) and bug.eats > 0
		if rode and (not is_instance_valid(behind) or behind.health <= 0):
			break
	check(rode and p.leech == null and p.health == 100, "a parasite that misses the player's face lands on a zombie's face")
	check(not is_instance_valid(behind) or behind.health <= 0, "and eats the zombie")
	await frames(60)
	check(is_instance_valid(bug) and bug.health > 0 and bug.eats == 0 and bug.prey == null, "then the parasite is back for the player")
	clear(a)
	bug = a.Leech.new()
	bug.arena = a
	bug.position = Vector3(18, 0, 10.6)
	a.game.add_child(bug)
	bug.rising = 0
	await frames(3)
	var gone = dummy(a, Vector3(18, 0, 6))
	bug.flying = true
	bug.leaping = true
	bug.velocity = Vector3(0, 2, -7)
	bug.misses()
	check(bug.prey == gone, "a parasite that goes for a zombie")
	gone.position.x += 5
	await frames(90)
	check(bug.prey == null and not bug.missed, "and misses the zombie too goes for anybody again")
	# A brute
	e = await dodge_blow(a, p, "brute", 0.15, Vector2.RIGHT, Vector3(18, 0, 10))
	from = e.position
	behind = dummy(a, Vector3(18, 0, 7.2))
	behind.max_health = 100
	behind.health = 100
	await frames(90)
	check(p.health == 100 and behind.health <= 0, "a brute goes after the brute's own fist, over any zombie there")
	check(from.z - e.position.z > 2.4 and not e.headlong, "further than when the brute only misses (%.1f m)" % (from.z - e.position.z))
	# Crates, walls and the edge, on a real floor
	a.Floors.made.clear() # with the floor's walls again
	a.free()
	a = await new_game()
	a.start_wave()
	a.timer = INF
	a.to_spawn = 0
	p = a.player
	a.go_to_floor(2)
	a.timer = INF
	a.to_spawn = 0
	await frames(5)
	var crate := lane(a, "c")
	e = await strikes_towards(a, p, "runner", crate[0] - crate[1] * 4.4, crate[1])
	await frames(60)
	check(a.map[a.cell_of(crate[0])] == "." and (e.position - crate[0]).dot(crate[1]) > -0.3, "a runner goes straight through a crate")
	crate = lane(a, "c")
	e = await strikes_towards(a, p, "brute", crate[0] - crate[1] * 2.6, crate[1])
	await frames(70)
	check(a.map[a.cell_of(crate[0])] == "." and (e.position - crate[0]).dot(crate[1]) > -1.0, "a brute goes through a crate as well (%.1f m past the crate)" % (e.position - crate[0]).dot(crate[1]))
	var wall := lane(a, "#")
	e = await strikes_towards(a, p, "runner", wall[0] - wall[1] * 4.4, wall[1])
	e.max_health = 100
	e.health = 100
	await frames(60)
	check(not is_instance_valid(e) or e.health < 50, "and head first into a wall")
	a.go_to_floor(1)
	a.timer = INF
	a.to_spawn = 0
	await frames(5)
	var rim := lane(a, " ")
	e = await strikes_towards(a, p, "runner", rim[0] - rim[1] * 3.6, rim[1])
	var cash: int = a.cash
	for i in 200:
		await physics_frame
		if not is_instance_valid(e):
			break
	check(not is_instance_valid(e) and a.cash > cash, "and over the parapet")
	e = await strikes_towards(a, p, "walker", rim[0] - rim[1] * 2.5, rim[1])
	var teetered := false
	for i in 60:
		await physics_frame
		teetered = teetered or is_instance_valid(e) and e.upset is Brink
	check(teetered, "a shambler runs up against the edge and hangs there")
	e = await strikes_towards(a, p, "brute", rim[0] - rim[1] * 2.2, rim[1])
	teetered = false
	for i in 90:
		await physics_frame
		teetered = teetered or e.teeter > 0
	check(teetered, "and so does a brute")
	clear(a)
	a.free()

# How close the zombies really come, whichever way the player goes.
func near_misses() -> void:
	var a: Node3D = await new_game(true)
	a.start_wave()
	a.timer = INF
	a.to_spawn = 0
	var p = a.player
	for kind: String in ["walker", "runner"]:
		for move: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(0.7, -0.7)]:
			var e = await dodge_blow(a, p, kind, 0.12, move, Vector3(18, 0, 14))
			var over: bool = a.Player.Sidestep.under
			var least := INF
			for i in 60:
				await physics_frame
				if not is_instance_valid(e) or not e.upset:
					break
				var eye: Vector3 = p.camera.global_position
				for i_of in 7:
					if e.pieces[i_of].has("gone") or i_of in [3, 5]:
						continue
					least = minf(least, eye.distance_to(e.pieces[i_of].mesh.global_position))
			check(least > 0.42 and p.health == 100 and over == (kind == "runner" and move == Vector2.UP), "%s, dodging %s: the zombie goes by %.2f m from the player's eyes%s" % [kind, move, least, ", over your head" if over else ""])
			await frames(40)
			check(p.peer.shift().length() < 0.02, "and the player's head is back at the old place")
	# With your back to a wall
	a.Floors.made.clear()
	a.free()
	a = await new_game()
	a.start_wave()
	a.timer = INF
	a.to_spawn = 0
	p = a.player
	await frames(5)
	var wall := lane(a, "#")
	for kind: String in ["walker", "runner"]:
		stand_at(a, p, wall[0] - wall[1] * 1.45)
		p.stamina = 1.0
		p.dodging = 0.0
		p.rotation.y = atan2(wall[1].x, wall[1].z)
		var e = dummy(a, p.position - wall[1] * 1.5, kind)
		e.max_health = 1000
		e.health = 1000
		e.rotation.y = atan2(-wall[1].x, -wall[1].z)
		e.sees = true
		await frames(2)
		e.attack = 0.0
		for i in 90:
			await physics_frame
			if e.strike < e.wind_up and e.wind_up + 0.06 - e.strike <= 0.12:
				break
		p.dodge(Vector2(0, 1))
		var least := INF
		for i in 60:
			await physics_frame
			if is_instance_valid(e) and e.health > 0:
				least = minf(least, Vector2(e.middle().x - p.position.x, e.middle().z - p.position.z).length())
		check(least > 0.6 and p.health == 100, "%s, with the player's back to the wall: the zombie hits the wall beside the player (%.2f m)" % [kind, least])
	a.free()

# What the edge does to you.
func at_the_wall() -> void:
	load("res://game/floors.gd").made.clear()
	var a: Node3D = await new_game()
	a.start_wave()
	a.timer = INF
	a.to_spawn = 0
	var p = a.player
	await frames(60)
	var good := rims(a).filter(func(r: Array) -> bool:
		var e = dummy(a, r[0])
		var there: Dictionary = Brink.edge(e, r[1])
		e.free()
		return not there.is_empty() and there.high > 1 and range(1, 4).all(func(k: int) -> bool: return range(-1, 2).all(func(j: int) -> bool: return a.map.get(a.cell_of(r[0] - r[1] * 2 * k + r[1].cross(Vector3.UP) * j * 2)) == "."))) # and some room behind you
	check(good.size() > 5, "there's a wall with room in front (%d)" % good.size())
	# A brute walks about among the zombies, and the player does nothing
	var cash: int = a.cash
	var gone := 0
	var long := good.filter(func(r: Array) -> bool: return range(-5, 6).all(func(k: int) -> bool: return a.is_roof(r[0] + r[1].cross(Vector3.UP) * k)))
	for round_of in 2:
		var r: Array = long[round_of * (long.size() - 1)]
		stand_at(a, p, r[0] - r[1] * 3)
		p.god = true
		var walkers := []
		for k in 8:
			var e = dummy(a, r[0] - r[1] * (0.2 + (k % 2) * 0.7) + r[1].cross(Vector3.UP) * (k - 3.5) * 0.7)
			e.max_health = 100
			e.health = 100
			walkers.append(e)
		var b = dummy(a, r[0] - r[1] * 0.4 + r[1].cross(Vector3.UP) * 5.0, "brute")
		b.speed = 1.35
		for i in 60 * 6:
			p.position = r[0] - r[1] * 0.6 - r[1].cross(Vector3.UP) * 4.0
			await physics_frame
		gone += walkers.filter(func(e) -> bool: return not is_instance_valid(e) or e.upset != null and e.upset.mood == "tips").size()
	check(gone <= 2 and a.cash == cash, "a brute that only walks pushes nobody off the roof for you (%d of 16, $%d)" % [gone, a.cash - cash])
	# A zombie that gets back comes down on the player
	for near: float in [0.75, 1.5]:
		var r: Array = good[4]
		var e = await on_rim(a, p, "walker", r)
		p.position = r[0] + r[1] * 0.7 - r[1] * near
		e.stagger(r[1], 6)
		e.upset.saves = true
		e.upset.time = 0.8
		var least := INF
		var before: Vector3 = p.position
		var went := 0.0
		for i in 130:
			await physics_frame
			if e.upset == null or e.upset.mood == "lands":
				least = minf(least, Vector2(e.position.x - p.position.x, e.position.z - p.position.z).length())
				went = maxf(went, p.position.distance_to(before))
		check(least > 0.6 and p.health < 100 and p.health >= 80 and went > 0.8 and e.upset == null and a.is_roof(e.position), "a zombie that gets back comes down on the player and drives the player back (%.2f m from the player, %d health, %.1f m)" % [least, p.health, went])
	var r: Array = good[4]
	var e = await on_rim(a, p, "walker", r)
	p.position = r[0] - r[1] * 0.5
	e.stagger(r[1], 6)
	e.upset.saves = true
	e.upset.time = 0.8
	for i in 90:
		await physics_frame
		if e.upset.mood == "lands" and a.Player.Sidestep.coming(p):
			break
	p.dodge(Vector2.RIGHT)
	check(e.upset != null and "dives" in e.upset, "dodge the zombie, and the zombie flies on past the player")
	await frames(40)
	check(p.health == 100, "without touching you")
	var room: Array = good[4]
	e = await on_rim(a, p, "walker", room) # nowhere to go
	p.position = room[0] - room[1] * 0.5
	e.stagger(room[1], 6)
	e.upset.saves = true
	e.upset.time = 0.5
	var crate: Vector2i = a.cell_of(room[0] - room[1] * 1.6)
	var block := StaticBody3D.new()
	block.add_child(CollisionShape3D.new())
	block.get_child(0).shape = BoxShape3D.new()
	block.get_child(0).shape.size = Vector3(6, 3, 6)
	block.collision_layer = a.WORLD
	block.position = room[0] - room[1] * 4.2 + Vector3.UP * 1.5
	a.add_child(block)
	var nearest := INF
	for i in 90:
		await physics_frame
		if e.upset == null or e.upset.mood == "lands":
			nearest = minf(nearest, Vector2(e.position.x - p.position.x, e.position.z - p.position.z).length())
	check(nearest > 0.6 and p.health >= 80, "with something behind the player the zombie comes down beside the player (%.2f m, %d health, %s)" % [nearest, p.health, crate])
	block.free()
	# On your arm
	for what: String in ["shot", "butt", "dodge", "death", "face", "gun", "use", "climbs", "blast", "grab"]:
		var w: Array = good[hash(what) % good.size()]
		e = await on_rim(a, p, "walker", w)
		p.position = w[0] - w[1] * 0.5
		p.guns.assign([a.Guns.make("pistol"), a.Guns.make("rifle")])
		p.loadout.equip(0)
		e.stagger(w[1], 6)
		e.upset.time = 20.0
		await frames(40)
		var had: int = a.cash
		e.upset.grabs(p)
		await frames(50)
		var hangs: bool = p.holds.has("sleeve") and e.upset != null and e.upset.mood == "arm" and p.limbs.on == "held" and p.limbs.palm.visible
		check(hangs and e.position.y < -0.2 and (e.position - w[0]).dot(w[1]) > 0.8 and e.health > 0, "the zombie hangs on the player's arm over the street (%s)" % [e.position])
		check((p.position - w[0]).dot(w[1]) > -0.3 and ("arm" in p.grabs.tag()) == (a.hud.learnt("sleeve") < 3), "and you stand right against the wall")
		match what:
			"shot": e.hurt(10)
			"butt":
				p.blow = 9.0
				p.blows.melee()
			"dodge":
				p.dodged = 9.0
				p.stamina = 1.0
				p.dodge(Vector2.DOWN)
			"death":
				p.fall.knock_down(w[1])
			"face":
				var bug = a.Leech.new()
				bug.arena = a
				bug.position = p.position + Vector3.UP
				a.game.add_child(bug)
				bug.rising = 0
				bug.latch()
			"gun": # any gun can be held in one hand
				p.loadout.equip(1)
				await frames(40)
				check(p.holds.has("sleeve"), "with a rifle as well")
				p.one.much = 1.0
				e.hurt(10)
			"use": p.holds.use()
			"blast": a.blast(e.position + Vector3.UP, 4, 60)
			"grab": e.grab(w[0] + w[1] * 3)
			"climbs":
				e.upset.t = e.upset.HANGS_ON - 0.05
		await frames(12)
		check(not p.holds.has("sleeve") and not p.limbs.place.is_valid() and p.dragged == Vector3.ZERO, "%s: the zombie has let go of the player" % what)
		if what == "face":
			check(p.leech != null, "with something on your face")
			p.leech.hurt(9999)
		if what == "climbs":
			await frames(60)
			check(is_instance_valid(e) and e.upset == null and a.is_roof(e.position) and p.health < 100, "left there, the zombie climbs up the arm and is on the player")
		elif what != "grab":
			await frames(150)
			check((not is_instance_valid(e) or e.goes_down) and a.cash >= had + 50, "%s: and down the zombie goes" % what)
		p.fall.how = ""
		p.down = false
	Brink.let_be = 0
	a.hud.known.shove = 9
	var arms := 0
	for k in 40:
		var w: Array = good[k % good.size()]
		e = await on_rim(a, p, "runner", w)
		p.position = w[0] - w[1] * 0.5
		e.stagger(w[1], 6)
		e.upset.mood = "sways"
		arms += int(e.upset.catches(p))
		if e.upset.has_you():
			e.upset.lets_loose()
		Brink.let_be = 0
	check(arms > 4 and arms < 30, "that happens now and then (%d of 40)" % arms)
	# What the player learns from the shove, and what teaches nothing
	a.hud.known.shove = 0
	e = await on_rim(a, p, "walker", r)
	p.position = r[0] - r[1] * 0.9
	e.stagger(r[1], 6)
	e.upset.time = 5.0
	await frames(30)
	p.dodged = 9.0
	p.stamina = 1.0
	p.dodge(Vector2(0, 1).rotated(p.rotation.y))
	await frames(30)
	check(a.hud.known.shove == 0, "a dodge next to the zombie teaches the player nothing (%d)" % a.hud.known.shove)
	e = await on_rim(a, p, "walker", r)
	p.dodged = 9.0
	await frames(30)
	p.blow = 9.0
	p.blows.melee()
	await frames(45)
	p.blow = 9.0
	p.blows.melee()
	await frames(20)
	check(a.hud.known.shove == 1, "V does, once for each zombie (%d)" % a.hud.known.shove)
	# The player looks after the falling zombie
	var far := 0.0
	for i in 40:
		far = maxf(far, (p.camera.global_position - p.position).dot(r[1]))
		await physics_frame
	check(far > 0.9, "the player's head goes over the wall after the zombie (%.1f m)" % far)
	await frames(90)
	check(p.ledge.over == 0, "and comes back")
	# Every zombie that sees the fall steps back
	clear(a)
	e = await on_rim(a, p, "walker", good[6])
	var sees := []
	for k in 6:
		var o = dummy(a, good[6][0] - good[6][1] * 3.4 + good[6][1].cross(Vector3.UP) * (k - 2.5) * 1.3)
		o.speed = 1.9
		o.rotation.y = atan2(-good[6][1].x, -good[6][1].z)
		sees.append([o, o.position])
	p.position = good[6][0] - good[6][1] * 1.3 + good[6][1].cross(Vector3.UP) * 6
	Brink.jaded = 0
	e.stagger(good[6][1], 6)
	check(sees.any(func(s: Array) -> bool: return s[0].awed), "the zombies see the fall")
	sees = sees.filter(func(s: Array) -> bool: return s[0].awed)
	var back := 0.0
	for i in 110: # for about a second, and then the zombies come on again
		await physics_frame
		back = maxf(back, sees.reduce(func(sum: float, s: Array) -> float: return sum + (s[1] - s[0].position).dot(good[6][1]) / sees.size(), 0.0))
	check(back > 0.3, "and draw back from the edge (%.1f m)" % back)
	clear(a)
	a.free()

# The same with the player's back to something: "from" is where the player stands and "way" where the blow goes on to.
func strikes_towards(a, p, kind: String, from: Vector3, way: Vector3):
	stand_at(a, p, from)
	p.stamina = 1.0
	p.dodging = 0.0
	p.rotation.y = atan2(way.x, way.z)
	var e = dummy(a, from - way * 1.5, kind)
	e.max_health = 1000
	e.health = 1000
	e.ground = a.level.position.y
	e.rotation.y = atan2(-way.x, -way.z)
	e.sees = true
	await frames(2)
	e.attack = 0.0
	for i in 90:
		await physics_frame
		if e.strike < e.wind_up and e.wind_up + 0.06 - e.strike <= 0.12:
			break
	p.dodge(Vector2.RIGHT)
	if e.upset: # in a corridor the zombie would go by at an angle
		e.upset.way = way
	return e

func over_the_edge() -> void:
	load("res://game/floors.gd").made.clear()
	var a: Node3D = await new_game()
	a.start_wave()
	a.timer = INF
	a.to_spawn = 0
	var p = a.player
	var st = a.city.street
	await frames(60)
	var all := rims(a)
	var good := all.filter(func(r: Array) -> bool:
		var e = dummy(a, r[0])
		var there: Dictionary = Brink.edge(e, r[1])
		e.free()
		return not there.is_empty())
	check(good.size() > all.size() * 0.8, "nearly every bit of the edge will do (%d of %d)" % [good.size(), all.size()])
	var out: Vector3
	a.hud.known.shove = 0
	var taught = await on_rim(a, p, "walker", good[2])
	check("Shove" in Brink.prompt(p) and "[V]" in Brink.prompt(p), "you're told that you can (%s)" % Brink.prompt(p))
	taught.stagger(good[2][1], 6)
	await frames(30)
	check("push" in Brink.prompt(p), "and what's left to do (%s)" % Brink.prompt(p))
	a.hud.known.shove = 99
	Brink.let_be = Engine.get_physics_frames() + 1000000 # nobody gets your arm, which is for at_the_wall
	check(Brink.prompt(p) == "", "until you know")
	var bad := []
	for kind: String in ["walker", "runner", "spitter", "host", "summoner", "necromancer", "floater"]:
		var r: Array = good[hash(kind) % good.size()]
		out = r[1]
		var e = await on_rim(a, p, kind, r)
		if kind == "floater":
			e.empty = true # or the floater only floats away
		p.blows.melee()
		await frames(14)
		if not e.upset is Brink:
			bad.append(kind + " isn't up there")
			continue
		await frames(26)
		if e.upset == null or e.upset.mood != "sways" or (e.position - r[0]).dot(out) < 0.5 or e.health <= 0:
			bad.append(kind + " doesn't stand on the rim")
			continue
		var had: int = a.cash
		var down: int = st.fell
		p.blow = 9.0
		p.blows.melee()
		for i in 160:
			await physics_frame
			if not is_instance_valid(e) or e.goes_down: # the player looks after the zombie
				break
		if is_instance_valid(e) and not e.goes_down or a.cash - had != a.per_head(a.Enemy.KINDS[kind].points) or st.fell != down + 1:
			bad.append("%s doesn't go over: %s, %d, %d" % [kind, is_instance_valid(e), a.cash - had, st.fell - down])
	check(bad.is_empty(), "V sends any zombie up on the parapet, and a second V over the parapet %s" % [bad])
	var broken := 0
	for i in 400:
		await physics_frame
		broken = st.broken().size()
		if st.falling.is_empty() and broken:
			break
	check(broken >= 2 and st.bodies == st.fell, "and the bodies come down on something (%d things hit, %d bodies)" % [broken, st.bodies])
	var lucky = await on_rim(a, p, "walker", good[2]) # one that lives
	while not a.debt.survives(lucky):
		lucky.tag = randi()
	var before: int = st.fell
	lucky.stagger(good[2][1], 6)
	await frames(30)
	lucky.stagger(good[2][1], 8)
	await frames(200)
	check(a.debt.climbing.size() == 1 and a.debt.climbing[0].held and st.fell == before, "one that catches a ledge on the way hits nothing (%d)" % (st.fell - before))
	a.debt.climbing.clear()
	# Left alone
	for survives in [true, false]:
		var e = await on_rim(a, p, "walker", good[3])
		p.position -= good[3][1] * 6
		e.stagger(good[3][1], 6)
		e.upset.saves = survives
		var ends := 0
		for i in 220:
			await physics_frame
			ends = i
			if not is_instance_valid(e) or not e.upset and e.parts.is_empty():
				break
		check(ends > 60 and (is_instance_valid(e) and a.is_roof(e.position) and absf(e.position.y - a.level.position.y) < 0.5 and e.body.rotation == Vector3.ZERO) if survives else not is_instance_valid(e) or e.position.y < -1, "left alone the zombie %s" % ("comes back" if survives else "falls"))
	# Whatever else happens to the zombie up there
	bad.clear()
	for what: String in ["shot", "bump", "freeze", "grab", "blast", "die", "leg", "hold", "throw", "burn", "halve", "dodge", "swept"]:
		var r: Array = good[hash(what) % good.size()]
		var e = await on_rim(a, p, "walker", r)
		e.stagger(r[1], 6)
		await frames(32)
		if not e.upset is Brink:
			bad.append(what + ": isn't there")
			continue
		e.upset.saves = true
		e.upset.time = 2.2
		match what:
			"shot": e.hurt(20)
			"bump":
				var o = dummy(a, r[0] - r[1] * 0.3)
				o.velocity = r[1] * 3
				for i in 5:
					o.velocity = r[1] * 3
					await physics_frame
			"freeze": e.chill(1.5, 1, 100)
			"grab": e.grab(r[0] - r[1] * 3 + Vector3.UP * 2)
			"blast": a.blast(r[0] + Vector3.UP, 4, 60)
			"die": e.hurt(100000, true)
			"leg": e.sever(2, Vector3.UP)
			"hold": e.hark(2.0)
			"throw": e.throw_to([r[0] - r[1] * 6 + Vector3.UP], 10)
			"burn": p.smith.light(e, 3.0, 0)
			"halve": e.halve(Vector3.UP * 1.1, Vector3.UP, r[1], 500, 20)
			"dodge":
				p.position = r[0] - r[1] * 1.9
				p.dodged = 9.0
				p.dodge(Vector2(0, -1))
			"swept": e.swept(-r[1])
		await frames(330)
		if is_instance_valid(e) and (e.upset or e.health > 0 and e.parts.is_empty() and e.rising <= 0 and (not a.is_roof(e.position) or e.position.y > a.level.position.y + 0.6)):
			bad.append("%s: left up there" % what)
		if what in ["shot", "bump", "blast", "freeze", "dodge", "die"] and is_instance_valid(e) and a.is_roof(e.position) and e.position.y > -1:
			bad.append("%s: still on the roof" % what)
	check(bad.is_empty(), "nothing that happens to the zombie leaves the zombie up there %s" % [bad])
	var pair := []
	for x: float in [-0.5, 0.5]: # side by side
		var e = dummy(a, good[3][0] + good[3][1].cross(Vector3.UP) * x)
		e.max_health = 100
		e.health = 100
		e.stagger(good[3][1], 6)
		e.upset.saves = false
		e.upset.time = 1.9
		pair.append(e)
	await frames(70)
	check(pair.all(func(e) -> bool: return e.upset is Brink and e.upset.mood == "sways"), "two side by side don't push each other over")
	pair[0].stagger(good[3][1], 6)
	await frames(24)
	check(pair[1].upset == null or pair[1].upset.mood == "tips", "but one who goes takes the other along")
	clear(a)
	# Who doesn't
	bad.clear()
	for kind: String in ["brute", "gargoyle"]:
		var e = await on_rim(a, p, kind, good[5])
		e.stagger(good[5][1], 7)
		if e.upset:
			bad.append(kind)
	var crawler = await on_rim(a, p, "walker", good[5])
	Wounds.start_legless(crawler)
	crawler.stagger(good[5][1], 7)
	check(bad.is_empty() and crawler.upset == null, "brutes, stone and crawlers stay in place %s" % [bad])
	var far = await on_rim(a, p, "walker", [good[5][0] - good[5][1] * 2.2, good[5][1]])
	far.stagger(good[5][1], 7)
	check(far.upset == null and far.reeling > 0, "and further from the edge a push is only a push")
	# The last zombie goes over, and the floor is over.
	clear(a)
	a.alive = 0
	var last = await on_rim(a, p, "walker", good[7])
	a.alive = 1
	a.timer = 0
	last.stagger(good[7][1], 6)
	last.upset.saves = false
	for i in 400:
		await physics_frame
		if a.next:
			break
	check(a.next != null and a.wave == 1, "when the last one goes over, the floor is done")
	var wrecks: Array = st.broken()
	a.free()
	a = await new_game()
	a.city.street.again(wrecks + ["x", -3, 99999, null]) # as a friend who comes later hears the list
	check(a.city.street.broken() == wrecks and wrecks.size() > 3, "and a friend who joins finds the same wrecks (%d)" % wrecks.size())
	# The player dies, or a KABOOM comes, with some zombies up there
	a.start_wave()
	a.timer = INF
	a.to_spawn = 0
	p = a.player
	for k in 4:
		var e = dummy(a, good[k * 4][0])
		e.max_health = 100
		e.health = 100
		e.stagger(good[k * 4][1], 6)
	p.god = true
	a.power_up("nuke")
	await frames(560)
	check(get_nodes_in_group("enemies").is_empty(), "a KABOOM takes the zombies on the edge as well")
	var hangs = await on_rim(a, p, "walker", good[3])
	hangs.stagger(good[3][1], 6)
	hangs.upset.saves = false
	p.god = false
	p.fall.how = "" # you may still lie there after the KABOOM, where nothing hurts you
	p.safe = 0
	p.hurt(1000, p.position + Vector3.BACK)
	check(p.last.how == "drags", "and when the zombies kill the player (%d health, %s)" % [p.health, p.holds.now()])
	await frames(240)
	check(not is_instance_valid(hangs) or hangs.position.y < -1, "the zombie still falls")
	a.free()
	# Windows, shafts and gaps. Everybody everywhere is pushed about for a while, and nobody ends up standing on the wall.
	var plans: GDScript = load("res://game/floors.gd")
	var islands: int = range(2, 40).filter(func(n: int) -> bool: return plans.plan_of(1, n) == "islands")[0]
	for n: int in [2, 3, 6, 7, islands]:
		a = await new_game()
		a.go_to_floor(n)
		a.timer = INF
		a.to_spawn = 0
		p = a.player
		p.god = true
		await frames(30)
		clear(a)
		a.alive = 100
		var places := rims(a)
		var whole := 0
		if a.shell:
			whole = a.shell.panes.filter(func(w): return not w.broken).size()
		if a.rig: # and off the walkways
			for d: Vector3i in a.rig.rig.decks:
				for way: Vector2i in a.Floors.WAYS:
					if Vector3i(d.x + way.x, d.y, d.z + way.y) not in a.rig.rig.decks:
						places.append([a.cell_center(d.x, d.z) + Vector3(way.x, 0, way.y) * 0.3 + Vector3.UP * (a.level.position.y + d.y * a.Rig.HIGH + 0.05), Vector3(way.x, 0, way.y)])
		var ups := 0
		var stuck := []
		for round_of in 3:
			var zombies := []
			for k in 12:
				var r: Array = places[(k * 7 + round_of * 31) % places.size()]
				var e = dummy(a, r[0], ["walker", "runner", "host"][k % 3])
				e.ground = a.level.position.y
				e.max_health = 100
				e.health = 100
				e.stagger(r[1], 6)
				ups += int(e.upset != null)
				zombies.append([e, r])
			await frames(40)
			for t: Array in zombies:
				if is_instance_valid(t[0]) and randf() < 0.5:
					t[0].stagger(t[1][1], 7)
			await frames(260)
			for t: Array in zombies:
				if is_instance_valid(t[0]) and t[0].health > 0 and t[0].parts.is_empty() and t[0].getting_up <= 0 and not a.is_roof(t[0].position):
					stuck.append([t[1][0].snappedf(0.1), t[0].position.snappedf(0.1), t[0].upset])
			clear(a)
			for b in get_nodes_in_group("bodies"):
				b.free()
		check(ups > 8 and stuck.is_empty(), "floor %d (%s, %s): %d of 36 hang there, and all the zombies come down %s" % [n, a.Floors.shell(1, n), a.Floors.plan_of(1, n), ups, stuck.slice(0, 3)])
		if a.shell:
			check(a.shell.panes.filter(func(w): return not w.broken).size() < whole, "through the glass, first")
		a.free()
