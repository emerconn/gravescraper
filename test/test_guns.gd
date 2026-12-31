extends "res://test/test_fps.gd"
# Every gun, sights, shots, wounds from shots, and the chain of the bow.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_guns.gd -- guns

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["guns"]: await guns()
		["aims"]: await aims()
		["bow"]:
			var a: Node3D = await new_game(true)
			a.timer = INF
			clear(a)
			await long_goodbye(a, a.player)
			a.free()
		_: check(false, "pass guns or aims or bow after --")
	await finish()

# A zombie standing still, on open ground in front of the player.
# Picks up this many zombies, aims at a point and throws the zombies. "off": how far from where the shot would go each zombie came down,
# or -1 if the zombie went off the roof. "sunk": how often a body part was in the floor once the zombies lay still.
func hurl_at(a, p, many: int, level: int, at: Vector3, sights := false, from := Vector3(18, 0, 3), dead := false) -> Dictionary:
	stand_at(a, p, from)
	for e in get_nodes_in_group("bodies"):
		e.free()
	p.guns.assign([a.Guns.make("gravity", level)])
	p.loadout.equip(0)
	var held := []
	for i in many:
		held.append(dummy(a, from + Vector3(i % 4 * 1.3 - 2, 0, 4 + i / 4 * 1.3)))
	await frames(35)
	if dead:
		for e in held:
			e.max_health = 80
			e.health = 80
			e.hurt(80)
		await frames(60)
	aim(p, held[many / 2].position + Vector3.UP * (0.3 if dead else 1.0))
	await click()
	await frames(50)
	aim(p, at)
	if sights:
		Input.action_press("aim")
		await frames(30)
	var got: int = p.caught.size()
	var way: Vector3 = p.aim_way()
	var eye: Vector3 = p.camera.global_position
	var target: Vector3 = Plane(Vector3.UP, at).intersects_ray(eye, way) if way.y < -0.02 else at
	p.shots.shoot(p.weapon())
	Input.action_release("aim")
	var off := {}
	var flying := {}
	var sunk := 0
	for k in 200:
		for e in held:
			if not is_instance_valid(e) or e.parts.is_empty():
				continue
			for part in e.parts:
				if k > 120 and part.position.y < -0.06 and a.is_roof(part.position): # a hand may dip in as the zombies land
					sunk += 1
			if e in off:
				continue
			if e in flying and e.impact == 0: # the zombie hit something
				off[e] = snappedf(e.parts[0].position.distance_to(target), 0.1)
			elif e.impact:
				flying[e] = true
		await physics_frame
	return {got = got, sunk = sunk, off = held.map(func(e) -> float: return off.get(e, 99.0 if is_instance_valid(e) and a.is_roof(e.position) else -1.0))}

# The gravity gun throws zombies exactly where the player aims.
func throws(a, p) -> void:
	var there := func(r: Dictionary) -> bool: return r.sunk == 0 and r.off.all(func(d: float) -> bool: return d >= 0 and d < 1)
	for many: int in [1, 3, 14]:
		var level: int = {1: 0, 3: 1, 14: 2}[many]
		for spot: Array in [["your own feet", Vector3(18, 0, 3.8)], ["the floor 6 m away", Vector3(17.5, 0, 9)], ["the far side", Vector3(12, 0, 26)]]:
			var r := await hurl_at(a, p, many, level, spot[1], many == 3)
			check(r.got == many and there.call(r), "%d thrown at %s land there %s, sunk %d" % [r.got, spot[0], r.off, r.sunk])
	a.box(a.level, Vector3(18, 0.6, 14), Vector3(2, 1.2, 2), a.planks)
	var crate: Array = a.level.get_node("solid1").get_children().slice(-1)
	var r := await hurl_at(a, p, 3, 0, Vector3(18, 1.2, 13.7))
	check(r.off.all(func(d: float) -> bool: return d >= 0 and d < 1.8), "three thrown at the top of a crate land there %s" % [r.off])
	crate[0].free()
	r = await hurl_at(a, p, 3, 0, Vector3(17.5, 0, 9), false, Vector3(18, 0, 3), true)
	check(there.call(r), "the dead fly just as well %s, %d caught" % [r.off, r.got])
	r = await hurl_at(a, p, 3, 0, Vector3(18, 1.6, 40), false, Vector3(18, 0, 14))
	check(r.off == [-1.0, -1.0, -1.0], "straight ahead the zombies go over the edge %s" % [r.off])
	for block: Array in [["a corner sticks out into the zombies' way", Vector3(18.95, 1.5, 24), Vector3(1.2, 3, 1.2), Vector3(18, 1.6, 40)], ["the zombies float behind a wall", Vector3(18, 2, 22), Vector3(8, 4, 1), Vector3(18, 12, 40)]]:
		a.box(a.level, block[1], block[2], a.brick)
		var thing: Node = a.level.get_node("solid1").get_children()[-1]
		var off := []
		for go in 4:
			r = await hurl_at(a, p, 3, 0, block[3], false, Vector3(18, 0, 14))
			off += r.off
		check(off.all(func(d: float) -> bool: return d == -1), "also when %s %s" % [block[0], off])
		thing.free()
	r = await hurl_at(a, p, 3, 0, Vector3(18, 1.1, 32.1), true, Vector3(18, 0, 24))
	check(r.off == [-1.0, -1.0, -1.0], "and over the parapet, if the player aims at the top of the parapet %s" % [r.off])

	# Up the stairs
	a.builder.open_stairs()
	var ramp: Node = a.level.get_children()[-1]
	var well: Rect2 = a.stairwell(1)
	var step := Vector3(well.get_center().x, a.FLOOR_H / 2, well.get_center().y)
	r = await hurl_at(a, p, 3, 0, step, false, Vector3(step.x, 0, well.end.y + 5))
	check(there.call(r), "zombies thrown at the middle of the stairs land on the stairs %s" % [r.off])
	ramp.free()

	# Zombies that a thrown zombie hits
	for perk: String in ["", "dominoes"]:
		stand_at(a, p, Vector3(18, 0, 3))
		p.perks.assign([perk] if perk else [])
		var ball = dummy(a, Vector3(18, 0, 6))
		var line := []
		for spot: Vector3 in [Vector3(18, 0, 10), Vector3(20.5, 0, 14), Vector3(17, 0, 17.5)]:
			line.append(dummy(a, spot))
		var ogre = dummy(a, Vector3(19, 0, 11.5) if perk == "" else Vector3(18, 0, 28), "brute")
		await frames(3)
		ball.throw_to([Vector3(18, 0.3, 10.5)], 250)
		await frames(40)
		var hurts: Array = line.map(func(e) -> int: return 100000 - e.health)
		if perk:
			check(hurts.all(func(h: int) -> bool: return h >= 125), "Dominoes: thrown zombies fly on into the next zombie, and so on %s" % [hurts])
		else:
			check(line[0].thrown and hurts == [125, 0, 0], "a zombie that a thrown zombie lands on is hurt once and knocked over %s" % [hurts])
			check(100000 - ogre.health == int(125 * ogre.BRUTE.tough) and not ogre.thrown, "a brute only feels the hit")
		check(100000 - ball.health == 250, "and the thrown zombie is hurt too")
	p.perks.clear()
	stand_at(a, p, Vector3(18, 0, 3))
	var pulp = dummy(a, Vector3(18, 0, 6))
	pulp.health = 80
	pulp.max_health = 80
	pulp.throw_to([Vector3(18, 0.3, 10)], 250)
	await frames(30)
	check(is_instance_valid(pulp) and pulp.burst, "an ordinary one bursts")
	for kind: String in ["leech", "crow"]:
		stand_at(a, p, Vector3(18, 0, 3))
		var small = a.Leech.new() if kind == "leech" else a.make_enemy(kind)
		small.arena = a
		a.game.add_child(small)
		a.alive += 1
		small.rising = 0
		small.position = Vector3(17, 2, 8)
		small.health = 100000
		await frames(3)
		small.throw_to([Vector3(18, 0.1, 5)], 250)
		var closest := 9.0
		for k in 12:
			await physics_frame
			closest = minf(closest, small.position.distance_to(Vector3(18, 0.1, 5)))
		check(closest < 0.7 and 100000 - small.health >= 250, "a %s flies there too (%.1f m)" % [kind, closest])

# Three arrows with a chain between the outer two: the bow's second Black Forge.
func long_goodbye(a, p) -> void:
	var chains := func() -> Array: return get_nodes_in_group("chains").filter(func(c): return not c.is_queued_for_deletion())
	var arrows_about := func() -> Array: return a.find_children("*", "Node3D", true, false).filter(func(n): return n.get_script() == p.shots.Arrow and not n.is_queued_for_deletion())
	var walls := []
	var wall := func(at: Vector3, size: Vector3) -> void:
		var w := StaticBody3D.new()
		w.collision_layer = a.WORLD
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = size
		w.add_child(shape)
		w.position = at
		a.level.add_child(w)
		walls.append(w)
	var fresh := func() -> void:
		for n in chains.call() + arrows_about.call() + walls + get_nodes_in_group("bodies") + get_nodes_in_group("gibs"):
			if n.is_inside_tree():
				n.free()
		walls.clear()
		a.later.clear()
		stand_at(a, p, Vector3(18, 0, 3))
		p.guns.assign([a.Guns.make("bow", 2)])
		p.loadout.equip(0)
		p.drawn = 9.0
		p.lean = 0.0
		p.head.rotation = Vector3.ZERO
		await frames(3)
	var shoot := func(at: Vector3, power := 1.0) -> void:
		aim(p, at)
		p.draw = power
		p.shots.shoot(p.weapon())
	var row := func(kind := "walker") -> Array: # five abreast, each strong enough for floor 10
		return range(5).map(func(i):
			var e = dummy(a, Vector3(16.4 + i * 0.8, 0, 12), kind)
			e.health = 300
			e.max_health = 300
			return e)
	for level in 2:
		p.guns.assign([a.Guns.make("bow", level)])
		var plain: Node3D = a.Guns.model("bow", level)
		check(p.shots.volley() == 1 and not plain.has_node("links") and p.weapon().ammo == 1, "one arrow at a time at level %d" % level)
		plain.free()
	await fresh.call()
	var all: int = p.weapon().ammo + p.weapon().reserve
	var cut := 0
	var crawl := 0
	var crowd: Array = row.call()
	shoot.call(Vector3(18, 1.05, 12))
	check(p.weapon().ammo == 0 and arrows_about.call().size() == 3 and chains.call().size() == 1, "three arrows go at once, with a chain")
	await frames(40)
	for e in crowd:
		cut += int(is_instance_valid(e) and e.health <= 0 and (e.pieces.size() > 11 or e.pieces[1].get("left", 1.0) < 1))
		crawl += int(is_instance_valid(e) and e.health > 0 and e.crawling)
	check(cut + crawl == 5 and cut > 0, "the chain cuts through all five zombies on the way (%d in half, %d crawl on without the rest)" % [cut, crawl])
	# Every arrow can be had back
	await frames(60 * 16)
	check(chains.call().is_empty(), "the chain doesn't hang there forever")
	for n in arrows_about.call():
		p.position = Vector3(n.global_position.x, 0, n.global_position.z)
		await frames(30)
	check(p.weapon().ammo + p.weapon().reserve == all, "and all three arrows can be picked up (%d of %d)" % [p.weapon().ammo + p.weapon().reserve, all])

	# How far the player draws the bow, and how the player leans
	var wide := []
	for power: float in [0.2, 1.0]:
		await fresh.call()
		shoot.call(Vector3(18, 1.6, 14), power)
		var most := 0.0
		for i in 60:
			await physics_frame
			for c in chains.call():
				if c.drift:
					most = maxf(most, c.at[0].distance_to(c.at[-1]))
		wide.append(most)
	check(wide[0] < 3.6 and wide[1] > 4.5, "drawn further, the chain gets wider %s" % [wide])
	for side: int in [-1, 1]:
		await fresh.call()
		var tilted = dummy(a, Vector3(18, 0, 11))
		tilted.health = 200
		tilted.max_health = 200
		p.lean = side
		await frames(1)
		p.lean = side
		shoot.call(Vector3(18, 1.1, 11))
		var c = chains.call()[0]
		check(c.across.y * side < -0.6, "leaning tilts the chain (%.2f)" % c.across.y)
		p.lean = 0
		await frames(30)
		check(tilted.crawling or tilted.health <= 0, "and the chain still kills zombies, or takes the legs (%d health, %d pieces, %.1f m along)" % [tilted.health, tilted.pieces.size(), tilted.position.z])
	# The strong zombies
	for kind in ["brute", "boss", "hurler"]:
		await fresh.call()
		var strong = dummy(a, Vector3(18, 0, 11), kind)
		strong.health = 9000
		strong.max_health = 9000
		shoot.call(Vector3(18, 1.3, 11))
		strong.attack = 0.0
		await frames(30)
		check(strong.health < 8000 and strong.health > 0 and strong.pieces.size() == strong.own, "a %s is only hurt (%d)" % [kind, 9000 - strong.health])
	# Between two walls the chain hits the end of the hall, or hangs across the hall
	await fresh.call()
	wall.call(Vector3(16.8, 2, 14), Vector3(0.4, 4, 20))
	wall.call(Vector3(19.2, 2, 14), Vector3(0.4, 4, 20))
	await frames(3)
	var queue := range(20).map(func(i): # one behind the other
		var e = dummy(a, Vector3(18 + (i % 2) * 0.3, 0, 5.5 + i * 0.5))
		e.health = 200
		e.max_health = 200
		return e)
	shoot.call(Vector3(18, 1.2, 14))
	await frames(60)
	var survivors: int = queue.filter(func(e): return is_instance_valid(e) and e.health > 0 and not e.crawling).size()
	check(survivors <= 7, "the chain scrapes along the walls of a hall and cuts the zombies in the hall (%d of 20 left)" % survivors)
	await fresh.call()
	wall.call(Vector3(16.8, 2, 14), Vector3(0.4, 4, 20))
	wall.call(Vector3(19.2, 2, 14), Vector3(0.4, 4, 20))
	await frames(3)
	shoot.call(Vector3(18, 0.7, 12), 0.2) # barely drawn, the chain bites at once
	await frames(40)
	var trap = chains.call()[0]
	var middle: Vector3 = trap.at[7]
	check(trap.hung and trap.at[0].distance_to(trap.at[-1]) > 1.2 and middle.z > 4 and middle.y < (trap.at[0].y + trap.at[-1].y) / 2, "the chain hangs between two walls, sagging (%.2f m)" % ((trap.at[0].y + trap.at[-1].y) / 2 - middle.y))
	check(trap.calm > 5 or trap.age < 2, "and comes to rest")
	p.position = Vector3(18, 0, 26)
	var walks = dummy(a, middle + Vector3(0, -middle.y, 2))
	walks.health = 5000
	var runs = dummy(a, middle + Vector3(0.1, -middle.y, -7), "runner")
	runs.health = 100
	runs.max_health = 100
	runs.speed = 4.0
	walks.speed = 0.0
	var tripped := false
	walks.think = 99.0
	for i in 200:
		walks.velocity.z = -1.8 # past the chain
		await physics_frame
		walks.health = maxi(walks.health, 1)
		tripped = tripped or not walks.parts.is_empty()
	check(tripped, "a walker trips over the chain")
	check(not is_instance_valid(runs) or runs.health <= 0 or runs.crawling, "a runner is cut")
	var before_leaving: Array = chains.call()
	check(before_leaving.size() <= 1, "one chain")
	await fresh.call()
	# Everything else the chain can do: a post in the middle, one arrow over the edge, up, down, a wall at the player's nose. The chain always ends.
	var stay := []
	var ways := {
		post = [Vector3(18, 2, 9), Vector3(0.5, 4, 0.5), Vector3(18, 1.4, 9)], half = [Vector3(16, 2, 9), Vector3(3.6, 4, 0.4), Vector3(18, 1.4, 9)],
		nose = [Vector3(18, 2, 3.8), Vector3(6, 4, 0.4), Vector3(18, 1.5, 4)], up = [Vector3.ZERO, Vector3.ONE * 0.1, Vector3(18, 90, 3.1)], down = [Vector3.ZERO, Vector3.ONE * 0.1, Vector3(18, 0, 3.1)],
		away = [Vector3.ZERO, Vector3.ONE * 0.1, Vector3(-60, 9, -60)]}
	for how in ways:
		await fresh.call()
		wall.call(ways[how][0], ways[how][1])
		await frames(2)
		shoot.call(ways[how][2])
		var snagged := false
		for i in 60 * 16:
			await physics_frame
			for c in chains.call():
				snagged = snagged or c.snag >= 0 or how == "half" and c.yanked
				for point in c.at:
					if not point.is_finite() or point.length() > 400:
						stay.append([how, point])
			if chains.call().is_empty():
				break
		if how == "post":
			check(snagged, "a post between the arrows catches the chain")
		if chains.call():
			stay.append(how)
	check(stay.is_empty(), "whatever the chain hits, the chain ends %s" % [stay])
	# One arrow in a living zombie: the zombie is pulled along, and nothing breaks when the zombie dies or goes
	for dies in [false, true]:
		await fresh.call()
		p.weapon().stats.pierce = 0
		var caught = dummy(a, Vector3(16.9, 0, 6.5)) # in the way of the left arrow, or the right arrow as the player sees the chain
		shoot.call(Vector3(18, 1.1, 12))
		await frames(12)
		var stuck: bool = arrows_about.call().any(func(n): return n.stuck_in == caught)
		check(stuck and (caught.parts or caught.position.distance_to(Vector3(16.9, 0, 6.5)) > 0.3), "an arrow stuck in a zombie pulls the zombie along")
		if dies:
			caught.free()
		await frames(60 * 8)
		check(chains.call().is_empty(), "until the chain lets go")
	await fresh.call()
	for c in 8: # many at once
		p.weapon().ammo = 3
		p.rotation.y = PI + c * 0.7
		p.draw = 1.0
		p.shots.shoot(p.weapon())
		await frames(3)
	await frames(30)
	check(chains.call().filter(func(c): return c.broken < 0).size() <= p.shots.Chain.MOST, "no more than %d chains at once" % p.shots.Chain.MOST)
	arrows_about.call().map(func(n): n.free()) # as the arrows are when the player leaves the floor
	await frames(3)
	check(chains.call().is_empty(), "when the walls go, so do the chains")
	p.perks.assign(["deep"])
	p.loadout.stock(p.weapon())
	p.loadout.fill(p.weapon())
	check(p.weapon().ammo == 6, "Deep Pockets holds two volleys (%d)" % p.weapon().ammo)
	p.perks.clear()
	await fresh.call()
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	stand_at(a, p, Vector3(18, 0, 3))

# How you move, and how the gun moves with you.
func weight(a, p) -> void:
	clear(a)
	var fresh := func(id: String) -> void:
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		p.position = Vector3(18, 0, 26)
		p.velocity = Vector3.ZERO
		p.rotation.y = 0
		p.camera.rotation = Vector3.ZERO
		await frames(150)
	var speeds := {}
	for way: String in ["forward", "right", "back"]:
		await fresh.call("pistol")
		p.position.z = 16
		Input.action_press(way)
		await frames(50)
		speeds[way] = p.velocity.length()
		Input.action_release(way)
	check(absf(speeds.forward - 5) < 0.1 and speeds.right < 4.5 and speeds.back < 3.8, "you walk fastest forwards (%s)" % [speeds])
	var slow := []
	var late := []
	for id: String in ["pistol", "minigun"]:
		await fresh.call(id)
		Input.action_press("forward")
		var n := 0
		while p.velocity.length() < 4.5 and n < 200:
			await frames(1)
			n += 1
		await frames(30)
		Input.action_release("forward")
		while p.velocity.length() > 0.1 and n < 200:
			await frames(1)
			n += 1
		slow.append(n)
		await frames(40)
		check(fmod(p.bob, PI) < 0.05, "you don't stop with a foot in the air (%.2f)" % fmod(p.bob, PI))
		# A fast look aside: the gun comes after, swings past and settles.
		await fresh.call(id)
		var looked: Vector3 = p.camera.rotation
		var far := 0.0
		var past := 0.0
		var rest := 0
		for i in 150:
			if i < 8:
				p.turned.x += 0.15
				p.rotate_y(-0.15)
			await frames(1)
			var yaw: float = p.gun.basis.get_euler().y
			far = maxf(far, yaw)
			past = minf(past, yaw)
			rest = i if absf(yaw) > 0.03 else rest
		late.append([snappedf(far, 0.01), snappedf(past, 0.01), rest])
		check(p.camera.rotation == looked and is_equal_approx(wrapf(p.rotation.y + 1.2, -PI, PI), 0), "the player looks where the mouse points, whatever the gun does")
	check(slow[0] > 25 and slow[1] > slow[0] * 1.5, "the view takes a moment to get going and to stop, and longer with a minigun (%s steps)" % [slow])
	check(late[0][0] > 0.09 and late[0][1] < -0.005 and late[1][0] > late[0][0] * 1.3 and late[1][2] > late[0][2] * 1.3, "the gun trails a turn, swings past and settles: %s with a pistol, %s with a minigun" % late)
	# From the hip shots go where the barrel points, with every gun and in the middle of a turn, and the crosshair is there too.
	var off_barrel := []
	var strays := 0.0
	var turn := func(by: float) -> void:
		var e := InputEventMouseMotion.new()
		e.screen_relative = Vector2(by / p.SENSITIVITY / a.hud.sensitivity.value, 0)
		p._unhandled_input(e)
	a.playing = true
	for id: String in a.Guns.ALL:
		if a.Guns.ALL[id].get("mode", "") == "swing":
			continue
		await fresh.call(id)
		for i in 14:
			turn.call(0.08)
			await physics_frame
			p.camera.force_update_transform()
			var barrel: Vector3 = -p.gun.global_basis.z.normalized()
			strays = maxf(strays, barrel.angle_to(-p.camera.global_basis.z))
			if barrel.angle_to(p.aim_way()) > 0.05 and id != "bow": # that one is held across you
				off_barrel.append([id, i, snappedf(barrel.angle_to(p.aim_way()), 0.01)])
	check(off_barrel.is_empty() and strays > 0.12, "from the hip every gun shoots where the barrel points, up to %.2f away from where the player looks %s" % [strays, off_barrel.slice(0, 4)])
	# The player's view has weight too: the view comes after the mouse, goes past the mouse, and ends where the mouse pointed.
	await fresh.call("pistol")
	var behind := 0.0
	var beyond := 0.0
	for i in 80:
		if i < 6:
			turn.call(0.15)
		await process_frame
		behind = maxf(behind, p.carry.at.y)
		beyond = minf(beyond, p.carry.at.y)
	check(behind > 0.03 and beyond < -0.005 and p.carry.at.length() < 0.003, "your view swings a little past where you turn, and back (%.3f, %.3f, %.4f)" % [behind, beyond, p.carry.at.length()])
	a.playing = false
	# Standing still, your feet follow when you've turned far enough, but not when you only aim.
	await fresh.call("pistol")
	var stood: float = p.bob
	p.rotate_y(0.3)
	await frames(30)
	var aimed: bool = p.bob == stood
	p.rotate_y(0.9)
	await frames(60)
	check(aimed and p.bob > stood + 3, "your feet follow when you turn, not when you aim")
	# Every step is another one.
	var dips := [[], []]
	p.rotation.y = 0
	Input.action_press("forward")
	for i in 60 * 8:
		var before := int(p.bob / PI)
		p.position.z = 20
		await frames(1)
		if i > 90 and int(p.bob / PI) != before:
			dips[before % 2].append(-p.body.speed.y)
	Input.action_release("forward")
	var sum := func(all: Array) -> float: return all.reduce(func(x: float, y: float) -> float: return x + y) / all.size()
	check(dips[0].size() > 5 and dips[0].max() > dips[0].min() * 1.15 and absf(sum.call(dips[0]) / sum.call(dips[1]) - 1) > 0.15, "no two steps are the same, and left isn't right (%.2f, %.2f)" % [sum.call(dips[0]), sum.call(dips[1])])
	# What the player sees through the sights is where the shot goes, also in the middle of a turn.
	p.guns.assign([a.Guns.make("smg", 1)])
	p.loadout.equip(0)
	Input.action_press("aim")
	await frames(60)
	var off := 0.0
	var swung := 0.0
	for i in 30:
		if i < 8:
			p.turned.x += 0.05
			p.rotate_y(-0.05)
		await frames(1)
		var lens: MeshInstance3D = p.hands[0].find_child("lens", true, false)
		var lit: Vector2 = lens.material_override.get_shader_parameter("aim") / tan(deg_to_rad(p.camera.fov) / 2)
		off = maxf(off, (Vector2(lit.x, -lit.y) - p.aim_spot()).length())
		swung = maxf(swung, p.aim_spot().length())
	Input.action_release("aim")
	check(off < 0.001 and swung > 0.02 and swung < 0.15, "shots follow the sights through a turn (%.4f off, %.3f from the middle)" % [off, swung])
	await fresh.call("pistol")

# Your own body: feet, wounds, breath, and the hand that isn't on the gun.
func flesh(a, p) -> void:
	stand_at(a, p, Vector3(18, 0, 26))
	p.rotation.y = 0
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	await frames(60)
	var l = p.limbs
	# The player's shadow does what the player does: the shadow is of the player's own arms and gun, and a chest and a head that move.
	var leans := func() -> float: return l.shade.chest.global_basis.y.angle_to(Vector3.UP)
	var upright: float = leans.call()
	var shade: Node3D = p.get_children().filter(func(n: Node) -> bool: return n.get_script() == p.Shade)[0]
	var throws := func(m: Node) -> bool: return shade.pairs.any(func(t: Array) -> bool: return t[0] == m and t[1].visible and t[1].cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and t[1].global_position.distance_to(m.global_position) < 0.02)
	check(p.hands[0].find_children("*", "MeshInstance3D", true, false).any(throws) and throws.call(l.arms[0][0]) and throws.call(l.shade.head), "the player's arms, gun and head are in the player's shadow")
	var moves := [0, 0]
	for walks: int in 2: # every time the shadow moves, all lamps around draw all shadows anew
		if walks:
			Input.action_press("forward")
		var was: Transform3D = shade.pairs[0][1].transform
		for i in 60:
			await physics_frame
			await process_frame
			moves[walks] += int(shade.pairs[0][1].transform != was)
			was = shade.pairs[0][1].transform
		Input.action_release("forward")
	check(moves[0] < 12 and moves[1] > 40, "the player's shadow keeps still while the player only breathes (%d of 60), and walks along (%d of 60)" % moves)
	# Three things that sway, each at another moment, move the shadows at the same moment, so all lamps draw anew in one frame and rest in the frames between (#58).
	var sways := [] # [what sways, the shadow]
	for k in 3:
		var thing := Node3D.new()
		thing.add_child(a.mesh_box(Vector3.ONE * 0.3, a.slate))
		a.add_child(thing)
		thing.global_position = Vector3(14 + k, 1, 26)
		sways.append([thing, p.Shade.new(thing, 0.02)])
		a.add_child(sways[k][1])
	await frames(20)
	var twin := func(k: int) -> float: return sways[k][1].pairs[0][1].global_position.x
	var stirs := 0
	for i in 120:
		var before := range(3).map(twin)
		for k in 3:
			sways[k][0].position.x = 14 + k + 0.06 * sin(i * 0.1 + k * 2)
		await physics_frame
		await process_frame
		stirs += int(range(3).map(twin) != before)
	check(stirs > 5 and stirs <= 21, "three things that sway move the shadows on the same beat (%d of 120 frames)" % stirs)
	sways[0][0].position.x += 1
	await frames(2)
	check(absf(twin.call(0) - sways[0][0].position.x) < 0.01, "and a shadow follows at once when the thing jumps")
	for one: Array in sways:
		one[0].queue_free()
	stand_at(a, p, Vector3(18, 0, 26))
	await frames(40)
	p.camera.rotation.x = -0.8
	await frames(4)
	await process_frame
	check(l.shade.head.global_basis.z.y > 0.6 and l.shade.head.global_position.distance_to(p.camera.global_position) < 0.2, "the shadow's head looks where the player looks")
	p.camera.rotation.x = 0
	p.stamina = 1.0
	Input.action_press("forward")
	Input.action_press("sprint")
	await frames(40)
	await process_frame
	var running: float = leans.call()
	Input.action_release("sprint")
	Input.action_release("forward")
	check(running > upright + 0.1, "and the shadow leans forward when the player runs (%.2f, standing %.2f)" % [running, upright])
	p.stamina = 1.0
	stand_at(a, p, Vector3(18, 0, 26))
	await frames(40)
	# A foot stays where the player put the foot until the next lift, comes down when the step sounds, and stands on the floor.
	var slid := 0.0
	var missed := 0
	var steps := 0
	var over := 0.0
	Input.action_press("forward")
	await frames(40)
	for i in 100:
		var before := int(p.bob / PI)
		var was: Array = l.feet.map(func(f): return [f.at, f.down])
		await frames(1)
		for k in 2:
			if was[k][1] and l.feet[k].down and l.feet[k].at.distance_to(was[k][0]) > 0.001:
				slid += 1
			if l.feet[k].down:
				over = maxf(over, absf(l.feet[k].at.y))
		if int(p.bob / PI) != before:
			steps += 1
			missed += int(not l.feet[0 if int(p.bob / PI) % 2 else 1].down)
	Input.action_release("forward")
	check(steps >= 4 and missed == 0 and slid == 0 and over < 0.01, "the player's feet land when the steps sound, and don't slide (%d steps, %d missed, %d slid)" % [steps, missed, slid])
	await frames(60)
	var apart: float = l.feet[0].at.distance_to(l.feet[1].at)
	check(l.feet[0].down and l.feet[1].down and apart > 0.1 and apart < 0.4, "and stand next to each other when you stop (%.2f m)" % apart)
	# Badly hurt, you hurry off the bad leg.
	var limp := []
	for hp: int in [100, 12]:
		p.health = hp
		await frames(80)
		var times := [[], []]
		var since := 0
		Input.action_press("forward")
		for i in 330:
			var before := int(p.bob / PI)
			p.position.z = 20
			await frames(1)
			since += 1
			if int(p.bob / PI) != before:
				if i > 60:
					times[before % 2].append(since)
				since = 0
		Input.action_release("forward")
		var sum := func(all: Array) -> float: return all.reduce(func(x: float, y: float) -> float: return x + y) / all.size()
		limp.append(sum.call(times[1]) / sum.call(times[0]))
		await frames(60)
	check(absf(limp[0] - 1) < 0.15 and limp[1] > 1.4, "badly hurt, you limp (%.2f as long on the good leg, was %.2f)" % [limp[1], limp[0]])
	p.health = 100
	# Out of breath, your shoulders go up and down.
	var heaved := []
	for left: float in [1.0, 0.0]:
		await frames(120)
		p.stamina = left
		p.winded = left == 0
		var low := 9.0
		var high := -9.0
		for i in 80:
			await frames(1)
			low = minf(low, p.gun.position.y)
			high = maxf(high, p.gun.position.y)
		heaved.append(high - low)
	check(heaved[1] > 0.035 and heaved[1] > heaved[0] * 2.5, "out of breath, you heave (%.3f m, was %.3f)" % [heaved[1], heaved[0]])
	p.stamina = 1
	p.winded = false
	# A blow throws the player the way the blow was going.
	var thrown := []
	for side: float in [-1.0, 1.0]:
		await frames(90)
		p.safe = 0
		p.health = 100
		p.camera.rotation.x = 0
		p.hurt(20, p.to_global(Vector3(side * 1.2, 1, 0)))
		await frames(5)
		thrown.append([p.head.position.x, p.gun.position.x - p.GUN_POS.x, p.camera.rotation.x])
	check(thrown[0][0] > 0.02 and thrown[1][0] < -0.02 and thrown[0][1] > 0.02 and thrown[1][1] < -0.02 and thrown[0][2] == 0, "a blow from the left throws you to the right, and the other way round %s" % [thrown])
	p.health = 100
	# The free hand
	var hands := func() -> Array: return [l.on, l.palm.visible, p.hands[0].get_node("left").visible]
	var at := []
	for id: String in ["pistol", "rifle"]:
		stand_at(a, p, Vector3(18, 0, 16))
		p.rotation.y = 0
		p.god = true
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		var e = dummy(a, Vector3(18, 0, 15.15))
		await frames(60)
		at.append(hands.call())
		if id == "pistol":
			p.reload_time = 1.0
			p.reloading = 1.0
			await frames(20)
			at.append(hands.call())
			p.reloading = 0
			await frames(20)
			e.free()
			await frames(40)
			at.append(hands.call())
	check(at == [["zombie", true, false], ["", false, true], ["", false, true], ["", false, true]], "a free hand keeps a zombie off you, and only one at a time is on the gun %s" % [at])
	clear(a)
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	# The zombie leans on the player's fist with all the zombie's weight. The fist moves with the zombie and never trembles, and a wrist only bends so far.
	stand_at(a, p, Vector3(18, 0, 16))
	p.rotation.y = 0
	p.god = true
	var first = dummy(a, Vector3(18, 0, 14))
	first.speed = 1.8
	first.attack = 999.0
	var bent := 0.0
	var shook := []
	var tips := []
	var folds := []
	var stuck := true
	for i in 300:
		await physics_frame
		await process_frame
		if i == 100: # another one comes nearer than the one you hold
			dummy(a, Vector3(18.7, 0, 15.6)).attack = 999.0
		if not l.landed:
			continue
		stuck = stuck and l.foe == first
		bent = maxf(bent, l.arms[1][1].global_basis.z.angle_to(-l.grip_of(l.palm).global_basis.z))
		folds.append(l.arms[1][0].global_basis.z.angle_to(l.arms[1][1].global_basis.z))
		tips.append(p.camera.to_local(l.palm.global_position))
		if tips.size() > 40:
			shook.append((tips[-1] - 2 * tips[-2] + tips[-3]).length())
	shook.sort()
	check(stuck and tips.size() > 200 and first.position.distance_to(p.position) > 0.6, "your fist stays on the one you hold off (%d of 300 steps, %.2f m away)" % [tips.size(), first.position.distance_to(p.position)])
	check(bent < 0.7 and shook[shook.size() / 2] < 0.003 and folds.max() - folds.min() > 0.1, "the arm gives and pushes back, but doesn't tremble (wrist bent %.2f, %.1f mm a step, elbow %.2f to %.2f)" % [bent, shook[shook.size() / 2] * 1000, folds.min(), folds.max()])
	first.hurt(10000000)
	await frames(40)
	check(l.foe != first, "and lets go when the zombie is dead")
	clear(a)
	await frames(30)
	var found := []
	var looked := []
	for tall: float in [3.0, 1.2]:
		var wall := StaticBody3D.new()
		wall.collision_layer = a.WORLD
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(0.6, tall, 6)
		wall.add_child(shape)
		wall.position = Vector3(17.1, tall / 2, 15)
		a.level.add_child(wall)
		await frames(90)
		found.append([l.on, snappedf(l.held.origin.x, 0.01), snappedf(l.held.origin.y, 0.1)])
		p.position.x = 17.78
		for pitch: float in [0.4, 0.0, -0.5, -1.0, -1.4]:
			p.camera.rotation.x = pitch
			await frames(20)
			looked.append([l.on, l.arms[1][0].basis.z.length() < 1.06 and l.short_of(-1, p.camera.to_local(l.palm.to_global(l.palm.get_child(0).get_meta("wrist")))).length() < 0.02])
		p.position.x = 18
		p.camera.rotation.x = 0
		wall.free()
		await frames(30)
	check(found[0][0] == "wall" and absf(found[0][1] - 17.4) < 0.05 and found[1][0] == "rail" and is_equal_approx(found[1][2], 1.2), "the hand leans on a wall, and lies on top of something low %s" % [found])
	check(looked.all(func(x: Array) -> bool: return x[0] and x[1]), "and the hand stays there wherever the player looks, on an arm no longer than an arm %s" % [looked])
	# Arms: from the shoulder over the elbow to the wrist, whatever you hold, also while reloading.
	var loose := []
	var straight := []
	for id: String in a.Guns.ALL:
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		await frames(40)
		for busy in [false, true]:
			if busy:
				p.reload_time = 1.0
				p.reloading = 1.0
				await frames(25)
			for i in 2:
				var hand: Node3D = l.hand_of(i)
				var grip: Node3D = hand.get_children().filter(func(n): return n.visible)[0]
				var fore: Node3D = l.arms[i][1]
				var upper: Node3D = l.arms[i][0]
				var elbow: Vector3 = fore.transform * Vector3(0, 0, -l.FORE / 2)
				if (fore.transform * Vector3(0, 0, l.FORE / 2)).distance_to(grip.global_transform * grip.get_meta("wrist")) > 0.01 or elbow.distance_to(upper.transform * Vector3(0, 0, l.UPPER / 2)) > 0.02:
					loose.append([id, busy, i])
				if not busy and upper.basis.z.angle_to(fore.basis.z) < 0.2:
					straight.append([id, i])
		p.reloading = 0
	check(loose.is_empty() and straight.is_empty(), "your arms hold on to every gun, and bend at the elbow (loose %s, straight %s)" % [loose, straight])
	p.guns.assign([a.Guns.make("bow")])
	p.loadout.equip(0)
	await frames(40)
	Input.action_press("shoot")
	await frames(70)
	var bow: Node3D = p.hands[0]
	var pulls: Vector3 = p.camera.to_local(bow.get_node("right").global_position)
	var holds: Vector3 = p.camera.to_local(bow.get_node("left").global_position)
	Input.action_release("shoot")
	await frames(4)
	check(pulls.length() < 0.3 and holds.z < -0.55 and bow.get_node("right/busy").visible, "the string comes back to your cheek %s with the bow held out %s, and the hand flies open" % [pulls, holds])
	await frames(60)
	check(not bow.get_node("right/busy").visible, "and hooks on again")
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	await frames(30)
	# The view can be kept still. The gun goes on moving.
	a.hud.movement.value = 0
	Input.action_press("forward")
	var bobbed := 0.0
	var swung := 0.0
	for i in 60:
		p.position.z = 20
		await frames(1)
		bobbed = maxf(bobbed, absf(p.head.position.y - p.EYES))
		swung = maxf(swung, absf(p.gun.position.x - p.GUN_POS.x))
	Input.action_release("forward")
	check(bobbed < 0.02 and swung > 0.02, "the view can be kept still (%.3f m, the gun moves %.3f)" % [bobbed, swung])
	a.hud.movement.value = 1
	p.god = false
	await frames(30)

# Pairs of parts with faces in the same place, which flicker as you move.
func flickers(parts: Array) -> Array:
	var bad := []
	for i in parts.size():
		for j in i:
			var a := AABB(parts[i][2] - parts[i][1] / 2, parts[i][1])
			var b := AABB(parts[j][2] - parts[j][1] / 2, parts[j][1])
			if parts[i][0] == parts[j][0]:
				continue # same material, so the overlap can't be seen
			if (parts[i][3] if parts[i].size() > 3 else "") != (parts[j][3] if parts[j].size() > 3 else ""):
				continue # the two parts only touch for a moment
			for axis in 3:
				var u := (axis + 1) % 3
				var v := (axis + 2) % 3
				var overlap: bool = minf(a.end[u], b.end[u]) - maxf(a.position[u], b.position[u]) > 0.001 \
					and minf(a.end[v], b.end[v]) - maxf(a.position[v], b.position[v]) > 0.001
				if overlap and (absf(a.end[axis] - b.end[axis]) < 0.0002 or absf(a.position[axis] - b.position[axis]) < 0.0002):
					bad.append([j, i, "xyz"[axis]])
	return bad

# The blocks of a gun that touch nothing which hangs together with the rest, and grips with a slit at the top.
func hangs_alone(parts: Array) -> Array:
	var boxes := parts.map(func(part: Array) -> Array: return [Transform3D(Basis.from_euler(part[4] if part.size() > 4 and part[4] else Vector3.ZERO), part[2]), part[1] / 2, part[0]])
	var inside := func(point: Vector3, box: Array, near: float) -> bool:
		var at: Vector3 = (box[0].affine_inverse() * point).abs() - box[1]
		return maxf(at.x, maxf(at.y, at.z)) < near
	var meets := func(one: Array, other: Array) -> bool:
		for pair: Array in [[one, other], [other, one]]:
			for x in 5:
				for y in 7:
					for z in 13:
						if inside.call(pair[0][0] * (pair[0][1] * Vector3(x / 2.0 - 1, y / 3.0 - 1, z / 6.0 - 1)), pair[1], 0.002):
							return true
		return false
	var held := [0]
	for i: int in held:
		for k in boxes.size():
			if k not in held and meets.call(boxes[i], boxes[k]):
				held.append(k)
	var alone := []
	for k in boxes.size():
		if k not in held:
			alone.append([k, parts[k][0], parts[k][2]])
	for k in boxes.size():
		var half: Vector3 = boxes[k][1]
		var turned: float = parts[k][4].x if parts[k].size() > 4 and parts[k][4] else 0.0
		if half.y > 0.06 and half.z > 0.028 and half.y > half.z and turned < -0.1 and (parts[k].size() < 4 or not parts[k][3]):
			for z: float in [-0.9, 0.0, 0.9]:
				var top: Vector3 = boxes[k][0] * (half * Vector3(0, 1, z)) + Vector3.UP * 0.003
				if not range(boxes.size()).any(func(o: int) -> bool: return o != k and inside.call(top, boxes[o], 0.001)):
					alone.append(["slit over the grip", k, top])
	return alone

func guns() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	var ahead := Vector3(18, 0, 7)

	var sunk := [] # once the sights of half of the guns were inside the guns, because boxes with details on top weren't counted
	for id: String in a.Guns.ALL:
		var about: Dictionary = a.Guns.sights_of(id, 0)
		if not about:
			continue
		var top: float = a.Guns.Armory.MODELS[id].parts.filter(func(part): return (part.size() < 5 or part[4] == Vector3.ZERO) and absf(part[2].x) < 0.03 and part[2].z < 0.05 and part[2].z > about.front).reduce(func(most, part): return maxf(most, part[2].y + part[1].y / 2), -1.0)
		if about.sight.y < top + 0.004:
			sunk.append([id, about.sight.y, top])
	check(sunk.is_empty(), "every gun's sights stand on the gun, and the player sees over the gun %s" % [sunk])
	var flicker := {}
	for id in a.Guns.ALL:
		var bad := flickers(a.Guns.Armory.MODELS[id].parts.filter(func(part): return part.size() < 5))
		if bad:
			flicker[id] = bad
	check(flicker.is_empty(), "no gun has flickering surfaces %s" % flicker)
	# Once the revolver and the shotgun had a hole between frame and grip, and nine other guns had blocks that hung in the air (the user)
	var gaps := {}
	for id: String in a.Guns.ALL:
		var alone := hangs_alone(a.Guns.Armory.MODELS[id].parts.filter(func(part: Array) -> bool: return part.size() < 4 or part[3] != "core")) # the core floats between the claws
		if alone:
			gaps[id] = alone
	check(gaps.is_empty(), "every gun is one piece, and every grip meets the gun %s" % gaps)

	var fires := {}
	var plain := []
	var shoots: Array = a.Guns.ALL.keys().filter(func(id: String) -> bool: return id != "scythe")
	for id: String in shoots:
		for level in 3:
			clear(a)
			p.guns.assign([a.Guns.make(id, level)])
			p.loadout.equip(0)
			p.reloading = 0
			var flew: int = a.brass.swarm.next
			p.shots.shoot(p.weapon())
			if not p.fire.visible:
				plain.append(id)
			if p.weapon().stats.has("shells") and a.brass.swarm.next == flew:
				plain.append(id + " has no shell")
			fires[p.fire.multimesh] = true
			await frames(12)
	check(plain.is_empty() and fires.size() == shoots.size() * 3, "every gun has a muzzle fire of a different shape at every level (%d) %s" % [fires.size(), plain])
	await frames(30)
	check(not p.fire.visible, "and the fire is gone in a moment")
	# The blade of the scythe is one curve down to a point (issue 98): each block of the light on the edge begins where the block before ends, and is turned further
	var edge: Array = a.Guns.Armory.MODELS.scythe.parts.filter(func(part: Array) -> bool: return part[0] == "g" and part[1].x > part[1].z)
	var bend := []
	var slits := []
	var tip := Vector3.ZERO
	for part: Array in edge:
		var half: Vector3 = Basis.from_euler(part[4]).x * part[1].x / 2
		if bend:
			slits.append((part[2] + half).distance_to(tip) if part[4].y > bend[-1] else 9.0)
		bend.append(part[4].y)
		tip = part[2] - half
	check(edge.size() >= 14 and bend[-1] - bend[0] > 1.2 and slits.max() < 0.005, "the edge of the scythe is one bent line (%d blocks, %.1f radians, slits of %.4f)" % [edge.size(), bend[-1] - bend[0], slits.max()])
	# A blade leaves a ribbon in the air (trail.gd)
	p.guns.assign([a.Guns.make("scythe")])
	p.loadout.equip(0)
	await frames(60)
	var ribbon: Trail3D = p.gun.find_children("*", "Trail3D", false, false)[0]
	var ribbons := [0, 0] # frames with a ribbon while the player turns round, and in a slash
	for i in 60:
		p.rotation.y += 0.08
		await process_frame
		ribbons[0] += int(ribbon.visible)
	p.shots.shoot(p.weapon())
	for i in 60:
		await process_frame
		ribbons[1] += int(ribbon.visible)
	check(ribbons[0] == 0 and ribbons[1] > 8 and not ribbon.visible, "the scythe leaves a ribbon in a slash, none while the player turns round, and the ribbon is gone in a moment %s" % [ribbons])
	# What flies has a ribbon too, and the ribbon goes to where the player sees the arrow, up to a step behind the true place (notes/glide.md)
	p.guns.assign([a.Guns.make("bow")])
	p.loadout.equip(0)
	await frames(60)
	p.shots.loose(p.weapon())
	var off := [] # metres from the ribbon to the arrow as the player sees the arrow
	for i in 12:
		await process_frame
		for t: Node in a.game.get_children():
			if t is Trail3D and is_instance_valid(t.of) and not t.over:
				t._process(1 / 60.0)
				off.append(snappedf(t.global_position.distance_to(t.of.get_global_transform_interpolated() * t.at), 0.01))
	check(off.size() > 2 and off.max() < 0.05, "an arrow pulls a ribbon that begins at the arrow the player sees %s" % [off])
	# A friend whose line is quiet is out of sight, and so is the friend's drone, but only for a while
	var drone := Node3D.new()
	a.game.add_child(drone)
	var line: Variant = load("res://game/trail.gd").behind(drone, Vector3.ZERO, "fire")
	a.game.add_child(line)
	var seen := []
	for i in 90:
		drone.position += Vector3(0.3, 0, 0)
		drone.visible = i < 30 or i > 60
		await process_frame
		if i in [20, 58, 80]:
			seen.append(is_instance_valid(line) and line.visible)
	drone.queue_free()
	await frames(40)
	check(seen == [true, false, true] and not is_instance_valid(line), "a drone that was out of sight for a while has the ribbon again, and the ribbon goes with the drone %s" % [seen])
	# A hot barrel goes on smoking, and then the barrel is cold
	for of: Array in [["revolver", 1], ["smg", 12], ["tesla", 1]]:
		p.guns.assign([a.Guns.make(of[0])])
		p.loadout.equip(0)
		for k: int in of[1]:
			p.shots.shoot(p.weapon())
			await frames(4)
		var hot: float = p.fire.warm
		await frames(12)
		var smoke: int = a.bits.smoke.next
		await frames(20)
		var wisps: int = posmod(a.bits.smoke.next - smoke, a.Bits.PUFFS)
		check(hot > 0.3 and wisps > 4 if of[0] != "tesla" else hot == 0 and wisps == 0, "%s: %s when you let go (%.2f, %d)" % [of[0], "the barrel smokes" if hot else "nothing burns in the gun, so there's no smoke", hot, wisps])
		await frames(60 * 4)
		check(p.fire.warm == 0, "%s: and then the barrel is cold" % of[0])
	# Smoke is soft, and dust of broken stone is still made of blocks
	for stone: bool in [false, true]:
		var were := [a.bits.smoke.next, a.bits.dust.next]
		var cloud = a.burst(p.position + Vector3(0, 1, -3), Color("8a8278"), 3, 0.2)
		cloud.smoke = true
		cloud.rough = stone
		await frames(2)
		check((a.bits.dust.next != were[1]) == stone and (a.bits.smoke.next != were[0]) != stone, "%s" % ["dust of stone is made of blocks" if stone else "smoke is made of soft clouds"])
	# The gun shows what the gun has been through
	p.guns.assign([a.Guns.make("smg"), a.Guns.make("revolver")])
	p.loadout.equip(0)
	await frames(2)
	check(p.grime.hot < 0.05, "a cold gun doesn't glow")
	for k in 14:
		p.weapon().ammo = 30
		p.shots.shoot(p.weapon())
		await frames(4)
	var glows: float = p.grime.hot
	await frames(120)
	check(glows > 0.5 and p.grime.hot < glows and p.grime.hot > 0.2 and p.fire.warm < 0.2, "the gun's barrel glows after a burst, and longer than the barrel smokes (%.2f, %.2f)" % [glows, p.grime.hot])
	p.loadout.equip(1)
	await frames(2)
	check(p.grime.hot == 0, "the other one is cold")
	a.spray(p.camera.global_position - p.camera.global_basis.z * 9, Vector3.BACK, 1.5)
	var clean: float = p.grime.blood
	a.spray(p.camera.global_position - p.camera.global_basis.z * 1.2, Vector3.BACK, 1.5)
	check(clean == 0 and p.grime.blood > 0.1 and p.grime.old < 0.3, "blood gets on the gun when the player is near enough (%.2f)" % p.grime.blood)
	var most: float = p.grime.blood
	await frames(60 * 6)
	check(p.grime.blood < most and p.grime.old > 0.3, "dries, and wears off (%.2f, %.2f)" % [p.grime.blood, p.grime.old])
	# And on all the player wears, most on what is nearest
	var boot: Dictionary = p.limbs.stains[["boot", 0]]
	for of: Dictionary in p.limbs.stains.values():
		of.blood = 0.0
	a.spray(p.camera.global_position - p.camera.global_basis.z * 9, Vector3.BACK, 1.5)
	var none: bool = p.limbs.stains.values().all(func(s): return s.blood == 0)
	for k in 12:
		a.spray(boot.on.global_position + p.limbs.legs[0][2].global_basis.x * 0.3, Vector3.UP, 0.2)
	var bloody: Array = p.limbs.stains.values().map(func(s): return s.blood)
	check(none and bloody.size() >= 10 and bloody.min() > 0 and boot.blood > p.limbs.stains[["upper", 1]].blood * 1.3, "blood gets on arms, legs and boots, and most where the enemy bleeds %s" % [bloody])
	most = boot.blood
	await frames(60 * 3)
	check(boot.blood < most and boot.look.get_shader_parameter("soiled").x > 0 and p.limbs.legs[0][2].material_override == boot.look, "and wears off there, too (%.3f, %.3f)" % [boot.blood, most])
	# At the last level the muzzle fire shows a picture. A gun that never stops shows the picture now and then, or the picture stands there like a ring
	p.guns.assign([a.Guns.make("smg", 2)])
	p.loadout.equip(0)
	var shown := []
	for k in 40:
		p.weapon().ammo = 30
		p.shots.shoot(p.weapon())
		shown.append(p.fire.has_sign())
		await frames(4)
	check(shown[0] and shown.count(true) < 22 and shown.count(true) > 1, "the first shot of the SMG II is a honeycomb, and only some of the others (%d of 40)" % shown.count(true))
	for how: String in a.Gush.KINDS.slice(0, 3): # each kind of gush thrown, and what friends are told
		var before: int = a.gush.swarm.next
		a.spray(ahead + Vector3.UP, Vector3.BACK, 1.5, how, Vector3.RIGHT)
		await frames(2)
		check(a.gush.swarm.next != before, "blood flies as a %s" % how)
	var mass: int = a.gush.swarm.next
	for k in 10:
		a.spray(ahead + Vector3.UP + Vector3(k * 0.02, 0, 0), Vector3.BACK, 0.5, "sheet")
	await frames(2)
	check(posmod(a.gush.swarm.next - mass, a.Gush.MOST) <= 5, "ten pellets in one place make one big gush (%d)" % (a.gush.swarm.next - mass))

	for id in a.Guns.ALL:
		var before := 0
		for level in 3:
			clear(a)
			p.guns.assign([a.Guns.make(id, level)])
			p.loadout.equip(0)
			p.position = Vector3(18, 0, 3)
			p.velocity = Vector3.ZERO
			p.health = 50
			var near = dummy(a, ahead if id != "scythe" else Vector3(18, 0, 5))
			var by = dummy(a, near.position + Vector3(1.3, 0, 0.6))
			aim(p, near.position + Vector3.UP * (1.45 if id == "revolver" else 1.0))
			await frames(20)
			if id == "gravity": # pull, fling, land
				await click()
				await frames(40)
				await click()
				await frames(160)
			else:
				for i in 12 if id != "bow" else 3: # enough to freeze and nail
					await click()
					if id == "bow": # hold the string, then let go
						Input.action_press("shoot")
						await frames(60)
						Input.action_release("shoot")
						await frames(45)
				await frames(80)
			var dealt := 0
			for e in [near, by]:
				dealt += 100000 - (e.health if is_instance_valid(e) else 0)
			# Total damage says little: better guns kill sooner, or throw the zombies off the roof.
			check(dealt > 0 and p.weapon().stats.damage > before, "%s works and hits harder than before (%d)" % [p.weapon().stats.name, dealt])
			before = p.weapon().stats.damage

	# Guns hang in the middle of the rack, each in two cradles, and nothing hangs before a gun or behind a gun (gunrack.gd).
	var wall = a.Shop.new()
	wall.arena = a
	wall.kind = "gun"
	wall.item = "pistol"
	a.level.add_child(wall)
	var rack = wall.gunrack
	var crooked := []
	var loose := []
	var hidden := []
	for id: String in a.Guns.ALL:
		wall.show_gun(id)
		var span := AABB()
		for m in wall.shown.find_children("*", "MeshInstance3D", true, false):
			var part: AABB = wall.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
			span = span.merge(part) if span else part
		if absf(span.get_center().x) > 0.01 or span.size.x > rack.LONG + 0.01 or absf(span.position.z - rack.FACE - rack.OFF) > 0.02 or span.end.z > 0.45 or not rack.BOARD.encloses(Rect2(span.position.x, span.position.y, span.size.x, span.size.y)):
			crooked.append("%s %s" % [id, span])
		var parts: Array = rack.parts_of(id, wall.shown.transform * wall.shown.get_child(0).transform)
		var rests: Array = rack.rests_of(id, parts)
		if rests.size() != 2 or rests[1][0] - rests[0][0] < 0.25:
			loose.append([id, rests])
		for b: Array in rack.held.get_children().reduce(func(all: Array, m: Node) -> Array: return all + m.get_meta("boxes"), []):
			var box: AABB = b[0] * AABB(-b[1] / 2, b[1])
			if box.end.z > rack.FACE + 0.02 and parts.any(func(part: Array) -> bool: # many blocks of a gun are slanted, so look point by point
				var room: Vector3 = part[1] / 2 - Vector3.ONE * 0.012 / part[0].basis.get_scale().x
				return range(27).any(func(k: int) -> bool:
					var at: Vector3 = part[0].affine_inverse() * (box.position + box.size * Vector3(k % 3, k / 3 % 3, k / 9) / 2)
					return absf(at.x) < room.x and absf(at.y) < room.y and absf(at.z) < room.z)):
				hidden.append([id, box])
	check(crooked.is_empty(), "every gun hangs in the middle of the rack, and close to the board %s" % [crooked])
	check(loose.is_empty(), "every gun lies in two cradles %s" % [loose])
	check(hidden.is_empty(), "and nothing on the rack goes through the gun on sale %s" % [hidden.slice(0, 5)])
	# A gun that the player carries is gone from the rack, and hangs there again as soon as the player has no such gun any more (the user).
	wall.item = "smg"
	wall.show_gun("smg")
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	await frames(2)
	var price: String = rack.tag.text
	check(wall.shown.visible and price == "$%d" % a.Guns.ALL.smg.price, "the rack shows the gun and the price (%s)" % price)
	a.cash = 5000
	wall.use()
	await frames(2)
	check(p.loadout.owned("smg") and not wall.shown.visible and rack.tag.text == "TAKEN" and rack.held.visible, "the gun that the player buys is gone from the rack, and the cradles stay")
	p.loadout.equip(0)
	await frames(2)
	check(not wall.shown.visible, "also while the player holds the other gun")
	p.guns[1] = a.Guns.make("smg", 2)
	await frames(2)
	check(not wall.shown.visible, "also once the gun is forged")
	p.loadout.equip(1)
	p.loadout.take("rifle")
	await frames(2)
	check(not p.loadout.owned("smg") and wall.shown.visible and rack.tag.text == price, "swapped for another gun, and the gun hangs there again")
	p.loadout.take("smg")
	await frames(2)
	check(not wall.shown.visible, "and is gone again when the player finds such a gun elsewhere")
	wall.free()
	a.free()

func aims() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	# The scythe goes through different slashes, and starts over after a pause.
	p.guns.assign([a.Guns.make("scythe")])
	p.loadout.equip(0)
	await frames(30)
	var slashes := []
	var ways := []
	for i in 5:
		p.shots.shoot(p.weapon())
		slashes.append(p.blows.combo)
		await frames(5)
		var tip: Vector3 = p.gun.position - p.gun.basis.z
		await frames(9)
		ways.append((p.gun.position - p.gun.basis.z - tip).normalized())
		await frames(16)
	await frames(80)
	p.shots.shoot(p.weapon())
	slashes.append(p.blows.combo)
	var alike := 0
	for i in 4:
		for j in i:
			alike += int(ways[i].dot(ways[j]) > 0.9)
	check(slashes == [0, 1, 2, 3, 0, 0] and alike == 0, "scythe slashes differ and combine (%s)" % [slashes])
	await frames(60)

	# A pair of pistols takes turns, and only the one that fired kicks.
	p.guns.assign([a.Guns.make("pistol", 1)])
	p.loadout.equip(0)
	await frames(30)
	var kicked := []
	for i in 2:
		p.shots.shoot(p.weapon())
		await frames(1)
		kicked.append([p.hands[0].position.z > 0.01, p.hands[1].position.z > 0.01])
		await frames(20)
	check(kicked == [[false, true], [true, false]], "of two pistols only the one that fires kicks (%s)" % [kicked])

	await weight(a, p)
	await flesh(a, p)

	# Leaning, and not through walls
	Input.action_press("lean_right")
	await frames(40)
	check(p.to_local(p.camera.global_position).x > 0.35 and p.head.rotation.z < -0.15, "E leans right (%.2f m)" % p.to_local(p.camera.global_position).x)
	a.box(a.level, p.to_global(Vector3(0.75, 1.5, 0)), Vector3(0.4, 3, 0.4), a.brick)
	await frames(40)
	check(p.to_local(p.camera.global_position).x < 0.33, "but not into a wall (%.2f m)" % p.to_local(p.camera.global_position).x)
	a.level.get_child(-1).free()
	Input.action_release("lean_right")
	await frames(40)

	# Down the sights: right in the middle, and back again.
	for id: String in a.Guns.ALL:
		for level in 2:
			p.guns.assign([a.Guns.make(id, level)])
			p.loadout.equip(0)
			if not p.optic():
				continue
			await frames(40)
			Input.action_press("aim")
			await frames(40)
			var seen: Vector3 = p.camera.to_local(p.hands[0].to_global(p.hands[0].get_meta("sight")))
			check(p.aim == 1 and Vector2(seen.x, seen.y).length() < 0.012 and seen.z < -0.05, "%s %d looks through the %s (%.4f off)" % [id, level, p.optic(), Vector2(seen.x, seen.y).length()])
			if p.optic() != "iron":
				var lens: MeshInstance3D = p.hands[0].find_child("lens", true, false)
				var lit: Vector2 = lens.material_override.get_shader_parameter("aim") / tan(deg_to_rad(p.camera.fov) / 2)
				check((Vector2(lit.x, -lit.y) - p.aim_spot()).length() < 0.001, "and what glows in the glass is where shots go")
			Input.action_release("aim")
			await frames(20)
			check(p.aim == 0 and absf(p.camera.fov - p.fov) < 0.01, "and lowers the gun")

	# The dot moves with the gun, and shots follow the dot.
	p.guns.assign([a.Guns.make("smg", 1)])
	p.loadout.equip(0)
	Input.action_press("aim")
	await frames(60)
	var still: Vector2 = p.aim_spot()
	p.shots.shoot(p.weapon())
	var far := 0.0
	for i in 12:
		await frames(1)
		far = maxf(far, (p.aim_spot() - still).length())
	var glass: Vector3 = p.camera.to_local(p.hands[0].to_global(p.hands[0].get_meta("sight")))
	check(far > 0.025 and still.length() < 0.12, "the dot jumps with the recoil (%.3f), and rests near the middle (%.3f)" % [far, still.length()])
	check((p.aim_spot() - Vector2(glass.x, -glass.y) / -glass.z / tan(deg_to_rad(p.camera.fov) / 2)).length() < 0.2, "and stays in the glass")
	Input.action_release("aim")
	await frames(30)

	# Trails stay on the barrel while you move.
	clear(a)
	p.guns.assign([a.Guns.make("rifle")])
	p.loadout.equip(0)
	await frames(20)
	Input.action_press("right")
	Input.action_press("shoot")
	var gap_seen := 0.0
	var trails := 0
	for i in 40:
		await process_frame
		await process_frame
		for t in get_nodes_in_group("tracers"):
			if not t.is_queued_for_deletion() and t.visible:
				trails += 1
				gap_seen = maxf(gap_seen, (t.global_transform * Vector3(0, 0, 0.5)).distance_to(p.flash_mesh.global_position))
	Input.action_release("right")
	Input.action_release("shoot")
	check(trails > 5 and gap_seen < 0.15, "bullet trails stay on the barrel while moving (%.2fm off, %d seen)" % [gap_seen, trails])

	# Off the roof
	clear(a)
	var cash: int = a.cash
	var flier = dummy(a, Vector3(18, 0, 28))
	await frames(2)
	flier.launch(Vector3.BACK, 24)
	await frames(200)
	check(not is_instance_valid(flier) and a.cash == cash + a.per_head(100), "a zombie thrown off the roof dies, and pays like any other")
	var stayer = dummy(a, Vector3(18, 0, 10))
	stayer.launch(Vector3.BACK, 6)
	await frames(240)
	check(is_instance_valid(stayer) and not stayer.thrown and absf(stayer.position.y) < 0.1, "a short throw lands the zombie back on both feet")

	await throws(a, p)

	# The gravity gun next to a wall: nobody goes through the wall, and nobody moves in step.
	clear(a)
	a.box(a.level, Vector3(18, 2, 22), Vector3(8, 4, 1), a.brick)
	var crowd := []
	for i in 8:
		crowd.append(dummy(a, Vector3(15 + i % 4 * 2, 0, 17 + i / 4 * 2)))
	await frames(3)
	for e in crowd:
		e.grab(Vector3(18, 2.2, 20.4))
	var inside := 0
	var spins := {}
	for i in 230:
		await physics_frame
		for e in crowd:
			for part in e.parts:
				if absf(part.position.z - 22) < 0.45 and absf(part.position.x - 18) < 3.9 and part.position.y < 3.9 or part.position.y < -0.05:
					inside += 1
		if i == 100:
			for e in crowd:
				spins[e.parts[0].angular_velocity.snapped(Vector3.ONE * 0.1)] = true
	check(inside == 0, "held zombies don't go through walls or the floor (%d)" % inside)
	check(spins.size() >= crowd.size() - 1, "held zombies all spin differently %s" % [spins.keys() if spins.size() < crowd.size() - 1 else ""])
	for e in crowd:
		e.launch(Vector3.BACK, 30) # straight into the wall
	for i in 60:
		await physics_frame
		for e in crowd:
			for part in e.parts:
				if absf(part.position.z - 22) < 0.4 and absf(part.position.x - 18) < 3.9 and part.position.y < 3.8:
					inside += 1
	check(inside == 0, "thrown zombies don't go through walls (%d)" % inside)
	await frames(200)
	check(crowd.all(func(e): return is_instance_valid(e) == false or e.parts.is_empty()), "zombies that land get back up")
	a.free()
