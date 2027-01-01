extends "res://test/test_fps.gd"
# Wounds, the brute, rituals, arrows, the knife and the parasite.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_gore.gd -- gore

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["gore"]: await gore()
		_: check(false, "pass gore after --")
	await finish()

func brute(a, p) -> void:
	stand_at(a, p, Vector3(18, 0, 3))
	var b = dummy(a, Vector3(18, 0, 12), "brute")
	b.hurt(100)
	var body_shot: int = 100000 - b.health
	b.hurt(100, true)
	check(body_shot < 70 and 100000 - b.health - body_shot == 100, "a brute shrugs off body shots, not headshots (%d of 100)" % body_shot)
	b.launch(Vector3.BACK, 15)
	check(b.parts.is_empty(), "a shotgun doesn't throw the brute")
	b.launch(Vector3.BACK, 30)
	check(not b.parts.is_empty(), "the gravity gun does")
	for dodges in [false, true]:
		stand_at(a, p, Vector3(18, 0, 3))
		b = dummy(a, Vector3(18, 0, 4.6), "brute")
		b.sees = true
		b.think = 9.0
		b.attack = 0.0
		b.rotation.y = 0
		await frames(38)
		check(p.health == 100 and p.position.z > 2.9, "the brute takes time to hit")
		p.dodged = 0.0 if dodges else 9.0
		await frames(14)
		if dodges:
			check(p.health == 100, "the player can dodge the brute's blow")
		else:
			check(p.health < 80 and p.position.z < 2.6, "and the blow sends the player flying (%d health, %.1f m)" % [p.health, 3 - p.position.z])
	# The weight of the brute
	for stand in get_nodes_in_group("shops"): # left over from a cleared floor, and in the brute's way
		stand.free()
	stand_at(a, p, Vector3(18, 0, 3))
	b = dummy(a, Vector3(18, 0, 20), "brute")
	b.speed = 1.6
	b.rotation.y = 0
	await frames(8)
	check(b.going.length() < 0.8, "the brute needs time to get going (%.1f m/s)" % b.going.length())
	await frames(80)
	var feet: Array = await footing(b, 150)
	check(feet[0] < 0.045 and feet[1] < 0.09, "the brute's feet stay where the brute puts each foot (usually within %.0f mm, 95%% within %.0f)" % [feet[0] * 1000, feet[1] * 1000])
	p.position = b.position + Vector3(0, 0, 6) # behind the brute
	await frames(15)
	check(angle(b, p) > 1.6 and absf(b.off) > 1.6, "the brute can't turn at once (%.1f radians to go)" % angle(b, p))
	await frames(150)
	check(angle(b, p) < 0.5, "but the brute does turn (%.1f)" % angle(b, p))
	stand_at(a, p, Vector3(18, 0, 3))
	b = dummy(a, Vector3(18, 0, 24), "brute")
	b.speed = 1.35
	b.rotation.y = 0
	await frames(90)
	var slowly: float = b.position.z
	await frames(60)
	slowly -= b.position.z
	b.health = 30000
	await frames(30)
	check(b.pieces[b.HIPS].node.position.y < 0.45, "badly hurt, the brute goes down on one knee (hips at %.2f)" % b.pieces[b.HIPS].node.position.y)
	await frames(int(b.TANTRUM * 60) + 30)
	var from_here: float = b.position.z
	await frames(60)
	check(b.rage > 0 and from_here - b.position.z > slowly * 1.8, "and then the brute charges (%.1f m a second, then %.1f)" % [slowly, from_here - b.position.z])
	feet = await footing(b, 40)
	check(feet[0] < 0.1, "on the brute's knuckles too the feet stay put (within %.0f mm)" % [feet[0] * 1000])
	p.position = b.position + Vector3(-5, 0, -0.6) # the brute's head sticks out of the brute's hull
	await physics_frame
	var side: Vector3 = p.camera.global_position
	var seen: Dictionary = p.shots.trace((b.pieces[1].mesh.global_position - side).normalized(), 0)
	check(seen.hits.size() == 1 and seen.hits[0].has("piece"), "and from the side the player can hit what sticks out of the brute's hull")
	check(p.shots.trace((b.position + Vector3.UP * 2.1 - side).normalized(), 0).hits.is_empty(), "but not the air above the brute's back")
	# Step aside at the last moment
	stand_at(a, p, Vector3(18, 0, 8))
	b = furious(a, Vector3(18, 0, 18), Vector3.FORWARD)
	b.attack = 0.0
	for i in 200:
		await physics_frame
		if b.strike < 9 and b.strike > 0.2:
			break
	p.position.x += 2.2
	p.dodged = 0.0
	var stumbled := false
	for i in 80:
		await physics_frame
		stumbled = stumbled or b.reeling > 0
	check(p.health == 100 and stumbled and b.position.z < 8, "step aside and the brute goes on past the player, and stumbles (%.1f m)" % (8 - b.position.z))
	stand_at(a, p, Vector3(18, 0, 3))
	b = dummy(a, Vector3(18, 0, 12), "brute")
	b.speed = 1.8
	b.rage = 9.0
	b.rotation.y = 0
	var others := [dummy(a, Vector3(17.5, 0, 8)), dummy(a, Vector3(18.6, 0, 7))]
	await frames(110)
	check(others.all(func(e): return e.parts or e.position.distance_to(Vector3(18, 0, 7.5)) > 1.4), "and the brute knocks other zombies aside")
	# An arm up
	stand_at(a, p, Vector3(18, 0, 3))
	b = dummy(a, Vector3(18, 0, 9), "brute")
	b.rotation.y = 0
	await frames(20)
	var eye: Vector3 = p.camera.global_position
	var at_head := func() -> Dictionary: return b.struck(eye, (b.pieces[1].mesh.global_position + Vector3.UP * 0.04 - eye).normalized())
	check(at_head.call().get("piece") == 1, "the player can shoot the brute's head")
	b.hurt(10, true)
	await frames(30)
	check(at_head.call().get("piece") in [3, 5, 8, 10], "until the brute holds an arm in front of the head")
	await frames(110)
	check(at_head.call().get("piece") == 1, "but not for long")
	await charges(a, p)
	await gaits(a, p)
	clear(a)
	var was_wave: int = a.wave
	for n: int in [3, 6, 12]:
		a.wave = n - 1
		a.start_wave()
		a.carriers.came = true # nobody with a warhead: that would spoil the next tests
		var due := {}
		for kind in a.RARE:
			due[kind] = a.rare.count(kind) * a.together(kind) # a flock at a time
		while a.to_spawn > 0:
			a.boss_due = false
			a.spawn_enemy()
			a.to_spawn -= 1
		var came := {}
		for e in get_nodes_in_group("enemies"):
			came[e.kind] = came.get(e.kind, 0) + 1
		check(due.keys().all(func(kind): return came.get(kind, 0) == due[kind]) and (due.brute > 0) == (n >= 6) and (due.crow > 0) == (n >= 6), "floor %d brings every rare zombie the floor should bring %s" % [n, due])
		clear(a)
	for n: int in [2, 5, 10]:
		a.wave = n - 1
		a.start_wave()
		check("crow" not in a.rare, "no crows on floor %d" % n)
	a.wave = was_wave
	a.boss_due = false
	a.carriers.came = true
	a.to_spawn = 0
	a.timer = INF
	stand_at(a, p, Vector3(18, 0, 3))

# How everyone else walks.
func gaits(a, p) -> void:
	for what: Array in [["walker", 1.9], ["runner", 4.2], ["boss", 1.7]]:
		var tries := [] # three times, and the middle one counts: a runner is there in two seconds, and one quick step on the way was too many
		for k in 3 if what[0] == "runner" else 1:
			clear(a)
			stand_at(a, p, Vector3(18, 0, 3))
			p.god = true
			var e = dummy(a, Vector3(18, 0, 12), what[0])
			e.speed = what[1]
			e.attack = INF
			e.charge = INF
			e.trip = -3.0
			e.lame = -1
			e.pacing_left = INF
			e.rotation.y = 0
			await frames(40)
			tries.append(await footing(e, 70 if what[0] == "runner" else 120))
		tries.sort_custom(func(one: Array, other: Array) -> bool: return one[1] < other[1])
		var feet: Array = tries[tries.size() / 2]
		check(feet[0] < 0.05 and feet[1] < (0.25 if what[0] == "runner" else 0.13), "the feet of a %s stay where the zombie puts each foot (usually within %.0f mm, 95%% within %.0f)" % [what[0], feet[0] * 1000, feet[1] * 1000])
	stand_at(a, p, Vector3(18, 0, 3))
	p.god = true
	var e = dummy(a, Vector3(18, 0, 10))
	e.broken = false
	e.jerky = false
	e.tilt = 0.0
	e.rotation.y = 0
	await frames(30)
	p.position = Vector3(23, 0, 10)
	await frames(7)
	var head: Vector3 = -e.pieces[1].node.global_basis.z
	check(absf(angle_difference(atan2(-head.x, -head.z), e.rotation.y)) > 0.25, "the zombie's head turns to the player before the rest does")
	await frames(60)
	p.position = Vector3(18, 0, 3)
	await frames(60)
	var straight: Quaternion = e.pieces[10].node.quaternion
	var other: Quaternion = e.pieces[8].node.quaternion
	e.wound(10, Vector3.ZERO, 40)
	check(straight.angle_to(e.pieces[10].node.quaternion) > 0.6 and other.angle_to(e.pieces[8].node.quaternion) < 0.1, "a shot moves the part that was hit, not the other arm")
	e.wound(2, Vector3.ZERO, 30)
	var hips: float = e.pieces[e.HIPS].node.position.y
	await frames(8)
	check(e.crawling or e.pieces[e.HIPS].node.position.y < hips - 0.06, "a leg that was hit gives way")
	# Over a zombie that lies on the floor
	stand_at(a, p, Vector3(17, 0, 3)) # the middle of a cell, so the zombie comes straight
	p.god = true
	var lying = dummy(a, Vector3(17, 0, 9))
	lying.limp()
	lying.hurt(100000) # just enough, or the zombie would come apart
	await frames(130)
	e = dummy(a, Vector3(17, 0, lying.parts[0].position.z + 2.5))
	e.rotation.y = 0
	e.speed = 1.9
	e.pacing_left = INF
	await frames(5)
	var high: float = e.step_on(lying.parts[0].position * Vector3(1, 0, 1)) # not where the zombie's feet end up: the zombie may stride right over
	var from: float = e.position.z
	await frames(170)
	check(high > 0.1 and e.step_on(Vector3(21, 0, 9)) == 0 and from - e.position.z > 2.5, "the zombie steps on a body in the way, and gets over the body (%.2f m high)" % high)
	stand_at(a, p, Vector3(18, 0, 3))
	p.god = true
	e = dummy(a, Vector3(18, 0, 22))
	e.speed = 1.9
	e.pacing = 0.0
	e.pacing_left = 1.0
	await frames(50)
	var stood: Vector3 = e.position
	await frames(5)
	check(stood.distance_to(e.position) < 0.05, "now and then one stops to listen")
	await frames(80)
	check(stood.distance_to(e.position) > 0.5, "but not for long")
	p.god = false
	clear(a)

# What stops a charge, on a floor with walls. Leaves an empty first floor.
func charges(a, p) -> void:
	a.go_to_floor(2)
	a.timer = 999.0
	await frames(3)
	var wall := lane(a, "#")
	stand_at(a, p, wall[0] - wall[1] * 9)
	var b = furious(a, wall[0] - wall[1] * 7, wall[1])
	b.think = 9.0
	b.sees = true
	b.going = wall[1] * 4.5
	var dazed := false
	for i in 90:
		p.position = wall[0] + wall[1] * 2 # the brute thinks the player can be reached
		p.velocity = Vector3.ZERO
		await physics_frame
		dazed = dazed or b.reeling > 0.8
	check(dazed, "a charge into a wall knocks the brute silly")
	var edge := lane(a, " ")
	stand_at(a, p, edge[0] - edge[1] * 7)
	b = furious(a, edge[0] - edge[1] * 4, edge[1])
	b.think = 9.0
	b.sees = true
	b.going = edge[1] * 5
	b.route.clear()
	for i in 60:
		b.charging = true
		await physics_frame
		if b.teeter > 0:
			break
		b.going = edge[1] * 5
	check(b.teeter > 0, "at an edge the brute hangs over the edge")
	b.stagger(edge[1], 5)
	await frames(170)
	check(not is_instance_valid(b), "and a push sends the brute down")
	# What stands in the brute's way
	var crate := lane(a, "c")
	stand_at(a, p, crate[0] + crate[1] * 3.4)
	b = furious(a, crate[0] - crate[1] * 4.5, crate[1])
	var cell: Vector2i = a.cell_of(crate[0])
	for i in 150:
		await physics_frame
		if a.map[cell] == ".":
			break
	check(a.map[cell] == "." and not a.grid.is_point_solid(cell) and a.ray(crate[0] + Vector3.UP * 3, crate[0] + Vector3.UP * 0.1, a.WORLD).is_empty(), "the brute goes straight through a crate, and leaves the way open")
	clear(a)
	cell = a.map.find_key("c")
	var low: float = a.level.position.y
	var top: Vector3 = a.cell_center(cell.x, cell.y) + Vector3.UP * (low + a.CRATE_H)
	var stone: Vector2i = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "#" and a.map.get(c + Vector2i.RIGHT) == ".")[0]
	var flat: Vector3 = a.cell_center(stone.x, stone.y) + Vector3.UP * (low + a.WALL_H)
	var mark := func(size: float, off: Vector3) -> float: return a.stains.fit(Transform3D(Basis.from_scale(Vector3(size, 1, size)), flat + off))
	check(mark.call(1.5, Vector3.ZERO) == 1 and mark.call(1.5, Vector3(0.6, 0, 0)) < 0.7 and mark.call(1.5, Vector3(0.6, 0, 0)) > 0.2 and mark.call(1.5, Vector3.UP) == 0, "blood and soot never stick out into the air past an edge")
	var lump = a.gib_body(a.mesh_box(Vector3.ONE * 0.2, a.bone), Transform3D(Basis(), top + Vector3.UP * 0.11), AABB(Vector3.ONE * -0.1, Vector3.ONE * 0.2), Vector3.ZERO, a.bone)
	lump.angular_velocity = Vector3.ZERO
	var arrow = p.shots.Arrow.new()
	arrow.arena = a
	arrow.gun = {id = "bow"}
	arrow.stats = a.Guns.make("bow").stats
	a.game.add_child(arrow)
	arrow.stick({position = top + Vector3(0.5, 0, 0.5)}, Vector3(0.3, -1, 0))
	await frames(100)
	var lay: bool = lump.sleeping and lump.position.y > top.y and arrow.global_position.y > top.y - 0.3
	var falls = dummy(a, Vector3(top.x + 1.45, low, top.z)) # a zombie next to the crate dies standing just then
	falls.death = "knees"
	falls.health = 0
	falls.dying = 0.7
	falls.collision_layer = a.DEAD
	await frames(2)
	a.smash(cell, Vector3.BACK)
	falls.free()
	await frames(100)
	check(lay and lump.position.y < low + 0.3 and arrow.global_position.y < low + 0.1, "what lay on a crate asleep or was stuck in the crate falls down when the crate breaks (%.2f and %.2f m)" % [lump.position.y - low, arrow.global_position.y - low])
	strip(a)
	a.go_to_floor(1)
	a.timer = 999.0
	await frames(5)
	a.to_spawn = 0
	clear(a)

# How far off a zombie's planted feet are from where the feet landed: usually, and nearly always.
func footing(b, n: int) -> Array:
	var all := []
	var quick := 0 # in one step of a hundred the foot catches (`stumble_on`), and then the feet slide for some quick steps on purpose
	for i in n * 3:
		await physics_frame
		quick = 30 if b.trip > 0 else quick - 1
		if quick > 0:
			continue
		n -= 1
		if n < 0:
			break
		for k in 2:
			if b.aloft[k]:
				continue
			var shin: Node3D = b.pieces[7 + k * 2].node
			var at: Vector3 = shin.global_transform * Vector3(0, -b.SHIN, b.sole(k))
			var to: Vector3 = b.spots[k] + (shin.global_basis.z * Vector3(1, 0, 1)).normalized() * b.sole(k) * b.size
			all.append(Vector2(at.x - to.x, at.z - to.z).length())
	all.sort()
	return [all[all.size() / 2], all[int(all.size() * 0.95)]]

func angle(b, p) -> float:
	var to: Vector3 = p.position - b.position
	return absf(angle_difference(b.rotation.y, atan2(-to.x, -to.z)))

func furious(a, at: Vector3, way: Vector3):
	var b = dummy(a, at, "brute")
	b.speed = 1.8
	b.rage = 9.0
	b.wind_up = 0.47
	b.rotation.y = atan2(-way.x, -way.z)
	b.attack = 99.0
	b.ground = at.y
	return b

func rites(a, p) -> void:
	# The summoner
	stand_at(a, p, Vector3(18, 0, 3))
	var s = dummy(a, Vector3(18, 0, 14), "summoner")
	var w = dummy(a, Vector3(14, 0, 12))
	var threat: float = w.strength()
	s.attack = 0.2
	await frames(200)
	check(s.casting > 2 and w.frenzy > 0.5 and w.strength() > threat, "a summoner makes the others stronger (%.2f)" % w.frenzy)
	# The summoner's lines go around things
	check(s.bends.get(w, [0]).is_empty(), "the summoner's line goes straight to a zombie in sight")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.4, 4, 4)
	wall.add_child(shape)
	wall.position = Vector3(16, 2, 13)
	a.level.add_child(wall)
	for y in [5, 6, 7]:
		a.grid.set_point_solid(Vector2i(8, y))
	await frames(6)
	var line: Array = [s.mouth() + Vector3.UP * 0.5] + s.bends[w] + [s.heart(w)]
	check(line.size() > 2 and range(1, line.size()).all(func(k: int) -> bool: return a.ray(line[k - 1], line[k], a.WORLD).is_empty()) and line.all(func(v: Vector3) -> bool: return v.y < 3), "and around a wall to a zombie behind the wall %s" % [line])
	wall.free()
	a.use_map(1)
	w.hurt(100)
	check(100000 - w.health < 85, "and tougher (%d of 100)" % (100000 - w.health))
	var early_on: float = w.frenzy
	await frames(60)
	check(w.frenzy > early_on, "more and more")
	s.hurt(1)
	await frames(2)
	check(s.casting < 0 and w.frenzy == 0, "any hit breaks the casting off")
	await frames(120)
	check(s.casting < 0, "for a while")
	s.attack = 0
	await frames(30)
	check(w.frenzy > 0, "then the summoner starts again")
	s.hurt(1000000)
	await frames(2)
	check(w.frenzy == 0, "the summoner's death ends the frenzy")
	stand_at(a, p, Vector3(18, 0, 3))
	s = dummy(a, Vector3(18, 0, 14), "summoner")
	s.attack = 0
	s.speed = 2.0
	await frames(120)
	check(s.casting < 0 and s.position.z < 12.5, "alone, the summoner comes for the player")
	# The necromancer
	stand_at(a, p, Vector3(18, 0, 3))
	get_nodes_in_group("bodies").map(func(e): e.free())
	get_nodes_in_group("gibs").map(func(g): g.free())
	var torn = dummy(a, Vector3(18, 0, 12))
	torn.hurt(10)
	torn.sever(3, Vector3(1, 2, 0))
	torn.skin.emission_energy_multiplier = 1.0 # as when the zombie falls down to the street
	var lost := get_nodes_in_group("gibs")
	var wears = lost[0].find_children("*", "MeshInstance3D", true, false)[0].material_override if lost else null
	check(wears and wears != torn.skin and wears.emission_energy_multiplier == 0 and wears.get_shader_parameter("pale") == torn.skin.get_shader_parameter("pale"), "the torn arm has the same skin as the zombie, and doesn't shine when the zombie does")
	lost.map(func(g): g.free())
	torn.free()
	var fallen := []
	for k in 4:
		var e = dummy(a, Vector3(13 + k * 3, 0, 12))
		e.max_health = 100
		e.health = 1
		e.crawling = k == 3 # goes limp at once, like the rest below
		fallen.append(e)
		e.hurt(1)
		if e.dying > 0:
			e.limp()
	a.Gore.carve(fallen[0].pieces[0], Vector3(0.1, 0, -0.1), 0.16)
	fallen[0].settle(0)
	fallen[1].sever(2, Vector3(1, 2, 0))
	for g in get_nodes_in_group("gibs"):
		if g.has_meta("of") and g.get_meta("of") == fallen[1]: # and a leg that is gone
			g.free()
	fallen[2].blow_apart(0.6)
	await frames(60)
	fallen[0].pop(1) # one head in bits, and one head only torn off
	fallen[1].sever(1, Vector3(0, 2, 1))
	fallen[0].sever(3, Vector3(1, 2, 0)) # an arm, which lies about. Last, because the oldest parts are cleared away
	await frames(20)
	var holes: float = fallen[0].pieces[0].left
	check(not fallen[2].can_rise(), "what you blow apart stays down")
	var n = dummy(a, Vector3(18, 0, 15), "necromancer")
	n.attack = 0
	await frames(100)
	check(n.casting > 1 and fallen[0].health <= 0, "a necromancer takes time")
	n.hurt(1)
	await frames(100)
	check(fallen[0].health <= 0 and fallen[1].health <= 0, "a hit breaks the raising off")
	n.attack = 0
	var counted: int = a.alive
	await frames(120)
	check(fallen[0].joints.is_empty() and fallen[0].parts.any(func(b): return b.position.y > 1.4), "the parts let go of each other and rise")
	await frames(120)
	check(fallen[0].health > 0 and fallen[1].health > 0 and fallen[2].health <= 0 and a.alive == counted + 3, "then the dead get up, and count (%d)" % (a.alive - counted))
	check(not fallen[0].pieces[3].has("gone") and absf(fallen[0].pieces[0].left - holes) < 0.01 and holes < 1, "with the arms back on, and the holes the player made (%s, %.3f to %.3f)" % [not fallen[0].pieces[3].has("gone"), holes, fallen[0].pieces[0].left])
	for e in [fallen[0], fallen[1]]:
		check(not e.pieces[1].has("gone") and not e.is_lost(1) and e.pieces[1].left < 1 and e.pieces[1].mesh.visible, "everyone has a head to aim at again, but not a whole one (%.2f)" % e.pieces[1].left)
	check(fallen[1].crawling and fallen[1].pieces[2].has("gone") and not fallen[0].crawling, "without a leg the raised dead crawl")
	await frames(60)
	check(fallen[0].parts.is_empty() and fallen[0].is_in_group("enemies") and absf(fallen[0].position.y) < 0.3, "and the raised zombie is on both feet")
	check(fallen[0].twins == null and fallen[0].pieces[0].mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "with a shadow that follows every step again")
	var was: int = a.score
	fallen[0].hurt(1000)
	await frames(100)
	check(a.score - was <= 10 and not fallen[0].can_rise(), "raised zombies pay next to nothing, and only get up once")
	var lies = fallen[0]
	var limp = load("res://game/ragdoll.gd")
	for b: RigidBody3D in lies.parts: # a dead body that trembles by a hair, and never sleeps
		b.linear_velocity = Vector3.ZERO
		b.sleeping = false
	limp.lies_calm(lies)
	await frames(2)
	check(lies.twins != null and lies.twins.pairs.size() > 5, "a dead body that trembles no longer keeps the lamps busy: twins throw the shadow")
	lies.parts[0].linear_velocity = Vector3.UP * 5
	limp.lies_calm(lies)
	check(lies.twins == null and lies.pieces[0].mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "and once thrown, the body has a shadow that follows every step again")
	n.free()
	# The necromancer and the summoner keep away while there is something to do, but not if the player comes close.
	for kind: String in ["necromancer", "summoner"]:
		stand_at(a, p, Vector3(18, 0, 26))
		for k in 3:
			var one = dummy(a, Vector3(12 + k * 2, 0, 8))
			if kind == "necromancer":
				one.hurt(100001) # not blown apart
		await frames(150)
		var caster = dummy(a, Vector3(18, 0, 19), kind)
		caster.speed = 1.6
		caster.attack = 99
		await frames(90)
		var shy: float = caster.position.distance_to(p.position)
		var hurt_by: int = p.health
		p.position = caster.position + Vector3(0, 0, 3)
		caster.attack = 0
		await frames(110)
		check(shy > 7.2 and p.health < hurt_by and caster.casting < 0, "a %s keeps away (%.1f m), but come near and the caster goes for the player (%d health left)" % [kind, shy, p.health])
		p.health = 100
		p.position = Vector3(18, 0, 28)
		caster.position = Vector3(18, 0, 14)
		var worked := false
		for i in 60 * 10:
			await physics_frame
			worked = caster.casting > 1
			if worked: # when all the work is done the caster comes for the player again
				break
		check(caster.fierce <= 0 and absf(caster.speed - 1.6) < 0.01 and worked, "and once the player is away the caster is back at work %s" % [[caster.fierce, caster.speed, worked, caster.attack, caster.position]])
	clear(a)
	stand_at(a, p, Vector3(18, 0, 3))

func arrows(a, p) -> void:
	var stuck := func() -> Array: return get_nodes_in_group("arrows")
	stand_at(a, p, Vector3(18, 0, 3))
	p.guns.assign([a.Guns.make("crossbow")])
	p.loadout.equip(0)
	var e = dummy(a, Vector3(18, 0, 12))
	aim(p, Vector3(18, 1.1, 12))
	await frames(30)
	await click()
	check(e.health < 100000 and p.weapon().ammo == 0, "a bolt gets there (%d)" % (100000 - e.health))
	await frames(6)
	check(stuck.call().size() == 1 and stuck.call()[0].get_parent() is MeshInstance3D and stuck.call()[0].stuck_in == e, "and stays stuck in the zombie")
	var spare: int = p.weapon().reserve
	p.position = e.position + Vector3(0, 0, -1.2)
	await frames(30)
	check(stuck.call().size() == 1, "the player can't have the bolt back while the zombie lives")
	e.max_health = 100
	e.health = 1
	e.hurt(1)
	await frames(90)
	for bolt in stuck.call(): # wherever the bolt fell
		p.position = Vector3(bolt.global_position.x, 0, bolt.global_position.z)
	await frames(30)
	check(p.weapon().reserve + p.weapon().ammo > spare and stuck.call().is_empty(), "then you can %s" % [stuck.call().map(func(n): return [n.global_position, p.position, n.stuck_in == e, e.health])])
	# Past the arm, where only the room around the body is: there a bolt was gone for good
	var lost := []
	for k in 4:
		stand_at(a, p, Vector3(18, 0, 3))
		for bolt in stuck.call():
			bolt.free()
		e = dummy(a, Vector3(18, 0, 7))
		await frames(20)
		var eye: Vector3 = p.camera.global_position
		var gap: Vector3 = e.position + Vector3.UP * 1.1
		for n in 50:
			var at: Vector3 = e.position + Vector3((k % 2 * 2 - 1) * (0.1 + n * 0.01), 0.6 + k * 0.25, 0)
			if a.ray(eye, eye + (at - eye) * 1.5, a.ENEMY) and e.struck(eye, (at - eye).normalized()).is_empty():
				gap = at
				break
		aim(p, gap)
		p.weapon().ammo = 1
		p.reloading = 0
		p.cooldown = 0
		await click()
		await frames(6)
		if e.health < 100000 and not (stuck.call().size() == 1 and stuck.call()[0].stuck_in == e):
			lost.append([gap - e.position, 100000 - e.health])
	check(lost.is_empty(), "a bolt that only just gets the zombie stays in the zombie, too %s" % [lost])
	stand_at(a, p, Vector3(18, 0, 3))
	for times in 2: # through none, then a wall
		p.weapon().ammo = 1
		p.reloading = 0
		p.cooldown = 0
		if times:
			var wall := StaticBody3D.new()
			wall.collision_layer = a.WORLD
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = Vector3(4, 4, 0.4)
			wall.add_child(shape)
			wall.position = Vector3(18, 2, 9)
			a.level.add_child(wall)
			await frames(3)
			aim(p, Vector3(18, 1.5, 9))
			await click()
			await frames(10)
			check(stuck.call().size() == 1 and absf(stuck.call()[0].global_position.z - 9) < 0.4, "the bolt sticks in walls")
			var pinned := func(high: float):
				var victim = dummy(a, Vector3(18, 0, 6.4))
				victim.health = 100
				victim.max_health = 100
				p.weapon().ammo = 1
				p.reloading = 0
				p.cooldown = 0
				aim(p, Vector3(18, high, 6.4))
				await click()
				await frames(30)
				return victim
			var e1 = await pinned.call(1.0)
			check(e1.stake and e1.health == 40 and e1.position.y > 0.2 and absf(e1.position.z - 8.6) < 0.15, "a bolt pins a living zombie to a wall, with both feet off the floor (%d health, %s)" % [e1.health, e1.position])
			var whole: float = e1.pieces[0].get("left", 1.0)
			var hung := 0
			while e1.stake and hung < 600:
				hung += 1
				await physics_frame
			await frames(3)
			check(hung > 200 and hung < 400 and e1.health == 40 and e1.pieces[0].left < whole and absf(e1.position.y) < 0.05 and e1.position.z < 8.4, "the zombie breaks the bolt and gets off, with a hole in the chest (%.1f s, %.2f left of the chest)" % [hung / 60.0, e1.pieces[0].left])
			e1.free()
			e1 = await pinned.call(1.0)
			for i in [3, 5]: # no arms to break the bolt with
				e1.sever(i, Vector3.UP)
				e1.lose(i)
			hung = 0
			while e1.stake and hung < 600:
				hung += 1
				await physics_frame
			check(hung < 350 and e1.health > 0, "without arms the zombie tears loose")
			e1.free()
			e1 = await pinned.call(1.0)
			e1.hurt(1000)
			await frames(60)
			check(e1.health <= 0 and not e1.stake and e1.parts.any(func(b): return b.freeze) and e1.pieces[0].mesh.global_position.y > 0.8, "killed up there, the zombie goes on hanging")
			e1.free()
			e1 = await pinned.call(1.0)
			e1.launch(Vector3.FORWARD, 12)
			await frames(5)
			check(e1.health > 0 and e1.thrown and not e1.stake, "a blast tears the zombie off")
			e1.free()
			e1 = await pinned.call(1.6)
			check(e1.health <= 0 and not e1.stake, "in the head the bolt kills as ever")
			e1.free()
			wall.free()
	get_nodes_in_group("arrows").map(func(n): n.free())
	# The bow
	stand_at(a, p, Vector3(18, 0, 3))
	p.guns.assign([a.Guns.make("bow")])
	p.loadout.equip(0)
	var did := []
	for held: int in [14, 70]:
		var target = dummy(a, Vector3(18, 0, 9))
		aim(p, Vector3(18, 0.85, 9)) # well below the head
		await frames(50)
		Input.action_press("shoot")
		await frames(held)
		check(p.weapon().ammo == 1 and p.draw > 0.1, "a bow waits until you let go (%.2f)" % p.draw)
		Input.action_release("shoot")
		await frames(30)
		did.append(100000 - target.health)
		target.free()
	check(did[0] > 0 and did[1] > did[0] * 1.5, "the longer the player draws, the harder the arrow hits %s" % [did]) # a weak arrow drops to the legs, which take half, or goes between the legs
	Input.action_press("shoot")
	await frames(3)
	Input.action_release("shoot")
	await frames(20)
	check(p.weapon().ammo == 1 and p.draw == 0, "barely drawing the bow doesn't waste an arrow")
	get_nodes_in_group("arrows").map(func(n): n.free())
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	stand_at(a, p, Vector3(18, 0, 3))

# The parasite's mouth up close: opens when the parasite leaps, comes off lip by lip, and leaves the player in the dark when the parasite bites.
func mouth(a, p) -> void:
	clear(a)
	p.god = true
	var l = a.Leech.new()
	l.arena = a
	l.position = p.position + p.basis.z * 3 # behind you
	a.game.add_child(l)
	await frames(90)
	l.dazed = 0
	l.leap()
	l.velocity = p.basis.z * 3 + Vector3.UP * 5 # a miss
	await frames(15)
	check(l.maw != null and l.bloom > 0.8 and l.links[0].get_child(0).mesh == l.meshes.bare, "the parasite's head opens when the parasite leaps")
	var smooth: Array = l.maw.find_children("*", "GeometryInstance3D", true, false).filter(func(m) -> bool: return not (m is MultiMeshInstance3D and m.multimesh.mesh is BoxMesh))
	check(smooth.is_empty() and l.maw.get_child_count() > 20, "the parasite's mouth is all blocks")
	await frames(75)
	check(l.maw == null and l.links[0].get_child(0).mesh == l.meshes.link0, "and closes after a miss")
	l.dazed = 0
	l.latch()
	var darkest := 9.0
	var lightest := 0.0
	for i in 60:
		await physics_frame
		darkest = minf(darkest, a.air.adjustment_brightness)
		lightest = maxf(lightest, a.air.adjustment_brightness)
	check(darkest < 0.15 and lightest > 0.95, "the picture goes dark when the parasite bites (%.2f to %.2f)" % [darkest, lightest])
	var off := []
	for pull: float in [0.0, 0.5, 0.95]:
		p.grip = pull
		await frames(2)
		off.append(l.maw.off)
	check(off[0] == 0 and off[1] > 1 and off[1] < 7 and off[2] == 9, "the parasite's lips come off one by one %s" % [off])
	for side: float in [-1, 1]:
		check(l.handle(side).x * side > 0.1 and l.handle(side).z < -0.2, "the player has hold of the parasite on both sides %s" % l.handle(side))
	a.over = true # the player died: the parasite eats on
	await frames(60)
	check(p.leech == l and l.bite > 0, "the parasite goes on eating when the player is dead")
	a.over = false
	p.grip = 2.0
	await frames(3)
	check(p.stab.how == "hold" and a.air.adjustment_brightness == 1 and is_instance_valid(l.stains), "with the parasite torn off, the picture is light again, with blood in the player's eyes")
	await frames(200)
	check(not is_instance_valid(l) or not is_instance_valid(l.stains), "which dries up")
	p.god = false
	clear(a)

# Finishing the parasite off: a stab at the right moment. Too early, too late or anything else, and the parasite is out of the player's hand and alive.
func knife(a, p) -> void:
	var s = p.stab
	var thing = p.leech
	thing.gape(0.1, 0.5, 0)
	for how in ["mouth", "belly", "early", "late", "KABOOM", "you died"]:
		if how != "mouth":
			clear(a)
			p.position = Vector3(18, 0, 3)
			thing = a.Leech.new()
			thing.arena = a
			thing.position = p.position
			a.game.add_child(thing)
			a.alive = 3
			await frames(40)
			thing.flying = false
			thing.latch()
			p.grip = 2.0
			await frames(2)
		var living: int = a.alive
		var full: int = thing.health
		var longest := 0.0
		for g in get_nodes_in_group("gibs"):
			g.remove_from_group("gibs")
		s.press() # still mashing
		var mashed: String = s.how
		p.safe = 0
		p.health = 100
		if how in s.ENDS:
			s.end = how
		if how == "mouth":
			p.hurt(10, p.position + Vector3.BACK)
			check(mashed == "hold" and p.health == 100, "the player holds the parasite, a press too many is forgiven, and nobody can hurt the player")
		while s.how == "hold":
			await physics_frame
			await process_frame
			for arm in p.limbs.arms:
				longest = maxf(longest, arm[0].basis.z.length())
			if how == "belly" and s.t < 0.45 and Engine.get_physics_frames() % 8 == 0: # still mashing, and the extra presses don't count against the player
				s.press()
			if how in s.ENDS and s.t > s.opens + 0.2 or how == "early" and s.t > s.STILL + 0.1:
				Input.action_press("use")
			elif how == "KABOOM" and s.t > 0.4:
				thing.swept(Vector3.BACK)
			elif how == "you died" and s.t > 0.4:
				a.over = true
		Input.action_release("use")
		if how in s.ENDS:
			var hung := 9.0 # how low the parasite's tail hangs from the player's hand
			var cuts := 0
			var before: Vector3 = p.position
			while s.how == "stab":
				await physics_frame
				await process_frame
				for arm in p.limbs.arms:
					longest = maxf(longest, arm[0].basis.z.length())
				if s.t > s.ENDS[how].ins[-1] + 0.02 and s.t < s.ENDS[how].hangs:
					cuts = thing.holes.size()
				if s.t > s.ENDS[how].drops - 0.19 and s.t < s.ENDS[how].drops - 0.12: # both ends of the parasite, if the parasite lies across the player's hand
					hung = maxf(p.camera.to_local(thing.cord[5]).y, p.camera.to_local(thing.cord[0]).y if how == "belly" else -9.0) - p.camera.to_local(thing.cord[1 if how == "mouth" else 2]).y
			var links: Array = get_nodes_in_group("gibs").filter(func(b): return b.has_meta("flesh"))
			check(a.alive == living - 1 and p.leech == null and links.size() == 6 and hung < (-0.14 if how == "mouth" else -0.04) and cuts == (0 if how == "mouth" else 5), "one tap at the right moment kills the parasite in the %s, the parasite hangs limp (%.2f m) and falls in one piece (%d links)" % [how, hung, links.size()])
			await frames(40)
			links = links.filter(func(b): return is_instance_valid(b))
			var apart := 0.0
			for i in range(1, links.size()):
				apart = maxf(apart, links[i].position.distance_to(links[i - 1].position))
			check(links.size() == 6 and apart < 0.2 and (links[0].position - before).dot(-p.basis.z) > 1, "and stays in one piece on the floor in front of you (%.2f m between two links)" % apart)
			check(longest < 1.06 and p.gun.visible and p.stowed == 0, "your arms are never too long (%.2f), and then you have your gun back" % longest)
			continue
		await frames(2)
		var out: bool = p.leech == null and s.how == "slip" and (not is_instance_valid(thing) or not thing.in_hand and thing.body.get_parent() == thing)
		await frames(50)
		var kills: bool = how == "KABOOM"
		check(out and s.how == "" and p.grabbing.is_empty() and a.alive == living - int(kills) and (kills or is_instance_valid(thing) and thing.health > 0), "%s: the parasite is out of the player's hand%s" % [how, "" if kills else ", alive"])
		if not kills:
			check(thing.health <= full - full / 4, "and a little weaker (%d of %d)" % [thing.health, full])
			thing.arena.player.bare = 0.0
		a.over = false
	clear(a)

func parasite(a, p) -> void:
	var parasites := func() -> Array: return get_nodes_in_group("enemies").filter(func(e): return e.kind == "leech")
	clear(a)
	p.god = false
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	p.position = Vector3(18, 0, 3)
	p.rotation.y = PI
	p.camera.rotation = Vector3.ZERO
	p.health = 100
	p.dodged = 9.0
	var carrier = dummy(a, Vector3(18, 0, 9), "host")
	carrier.max_health = 100
	carrier.health = 10
	var living: int = a.alive
	carrier.hurt(10)
	check(a.alive == living and not a.next, "a host's death leaves one more to kill")
	await frames(20)
	check(parasites.call().size() == 1 and not parasites.call()[0].visible, "the parasite squirms in the host first")
	await frames(25)
	check(parasites.call()[0].visible, "then the parasite is out")
	var waits := 0
	while not p.leech and waits < 600:
		waits += 1
		await physics_frame
	check(p.leech != null, "the parasite gets a player who stands still (%.1f s)" % (waits / 60.0))
	var had: int = p.health
	var loaded: int = p.weapon().ammo
	Input.action_press("shoot")
	await frames(70)
	Input.action_release("shoot")
	check(p.health < had and p.weapon().ammo == loaded, "the parasite drains the player, and the player can't shoot (%d)" % (had - p.health))
	p.health = 3
	p.safe = 0
	p.hurt(50, p.position + Vector3.BACK)
	check(p.health == 3, "nobody else can hurt the player with the parasite on the player's face")
	await frames(100)
	check(p.health == 1 and not a.over, "and the parasite alone never kills the player (%d)" % p.health)
	p.health = 100
	var presses := 0
	while p.stab.how == "" and presses < 40:
		presses += 1
		Input.action_press("use")
		await frames(4)
		Input.action_release("use")
		await frames(5)
	check(presses > 5 and presses < 14, "smashing F gets the parasite off (%d presses)" % presses)
	await knife(a, p)
	var kill_with := func(id: String, on_floor := 1) -> int: # how many shots
		clear(a)
		a.alive = 5
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		p.position = Vector3(18, 0, 3)
		var l = a.Leech.new()
		l.arena = a
		l.position = Vector3(18, 0, 5.2)
		a.wave = on_floor
		a.game.add_child(l)
		a.wave = 1
		l.ground = 0
		await frames(50)
		var fired := 0
		while is_instance_valid(l) and l.health > 0 and fired < 60:
			l.position = Vector3(18, 0.05, 5.2) if l.held <= 0 and not l.impact else l.position
			l.velocity = Vector3.ZERO if not l.impact else l.velocity
			l.attack = 9.0
			aim(p, l.position + Vector3.UP * 0.3)
			p.shots.shoot(p.weapon())
			fired += 1
			await frames(12)
			while is_instance_valid(l) and l.flying and l.impact:
				await physics_frame
		return fired
	var unkillable := []
	for id in a.Guns.ALL:
		var fired: int = await kill_with.call(id)
		if fired > 12:
			unkillable.append([id, fired])
		fired = await kill_with.call(id, 100)
		if fired > (45 if id != "scythe" else 2):
			unkillable.append([id, "floor 100", fired])
	check(unkillable.is_empty(), "every gun kills the parasite, on floor 100 too %s" % [unkillable])
	# A blade goes right through the parasite: two halves, whatever the parasite's health is, and also while the parasite is still inside a body.
	for how in ["on the floor", "in a leap", "in the body", "from above"]:
		clear(a)
		p.guns.assign([a.Guns.make("scythe")])
		p.loadout.equip(0)
		p.position = Vector3(18, 0, 3)
		p.bare = 99.0
		var l = a.Leech.new()
		l.arena = a
		l.position = Vector3(18, 0, 5)
		a.game.add_child(l)
		await frames(20 if how == "in the body" else 50)
		var inside: bool = l.rising > 0
		l.max_health = 1000000
		l.health = 1000000
		if not inside:
			l.position = Vector3(18, 0.1, 5)
			l.rotation = Vector3.ZERO
			l.velocity = Vector3.ZERO
			l.flying = false
		if how == "in a leap":
			l.leap()
		for g in get_nodes_in_group("gibs"):
			g.remove_from_group("gibs")
		living = a.alive
		p.blows.combo = 1 if how == "from above" else 0
		p.blows.slash = 0.3
		p.shots.shoot(p.weapon())
		await frames(9)
		var bits: Array = get_nodes_in_group("gibs").filter(func(b): return b.has_meta("strung"))
		var ends := bits.filter(func(b): return b.get_children().all(func(n): return not n is PinJoint3D)).size()
		check(inside == (how == "in the body") and a.alive == living - 1 and ends == 2 and bits.size() == (12 if how == "from above" else 6), "a blade cuts the parasite in two %s (%d pieces in %d halves)" % [how, bits.size(), ends])
		if how == "from above": # and once more
			await frames(30)
			p.camera.rotation.x = 0
			var one: Vector3 = get_nodes_in_group("gibs").filter(func(b): return b.has_meta("strung"))[0].position - p.position # the piece may have flown past the player
			p.rotation.y = atan2(-one.x, -one.z)
			p.blows.combo = 0
			p.blows.slash = 0.3
			p.shots.shoot(p.weapon())
			await frames(9)
			var whole: Array = get_nodes_in_group("gibs").filter(func(b): return is_instance_valid(b) and b.has_meta("strung"))
			check(whole.size() < 12, "and the halves can be cut again")
			p.rotation.y = PI
	clear(a)
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	p.rotation.y = PI
	p.camera.rotation = Vector3.ZERO
	for how in ["killed", "removed"]:
		var l = a.Leech.new()
		l.arena = a
		l.position = p.position
		a.game.add_child(l)
		await frames(40)
		l.flying = false
		l.latch()
		check(p.leech == l and l.body.get_parent() == p.camera, "on your face")
		if how == "killed":
			l.hurt(1000)
		else:
			l.free()
		await frames(3)
		check(p.leech == null and p.grabbing.is_empty() and p.camera.get_children().filter(func(n): return n.get_child_count() >= 6 and n != p.gun).is_empty(), "%s there, the parasite lets go" % how)
	await mouth(a, p)
	# A whole nest: the parasites take turns, with time in between to shoot some.
	clear(a)
	p.position = Vector3(18, 0, 9)
	p.health = 100000
	p.max_health = 100000
	for i in 6:
		var l = a.Leech.new()
		l.arena = a
		l.position = p.position + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 6) * 3
		a.game.add_child(l)
	var gaps := []
	var near_you := 0.0
	var since := -1
	a.carriers.came = true
	for i in 60 * 30:
		await physics_frame
		if p.leech:
			if since > 0:
				gaps.append(since / 60.0)
			since = 0
			p.grip = 2.0 # torn off right away
		elif since >= 0:
			since += 1
			if since > 90 and since < 60 * 6 and parasites.call().any(func(l): return l.dazed <= 0 and l.position.distance_to(p.position) < 2):
				near_you += 1 / 60.0
	check(gaps.size() >= 2 and gaps.min() > 6.5 and gaps.max() < 16, "a nest of parasites leaves the player time between two parasites %s" % [gaps])
	check(near_you < 3, "and the nest keeps away until then (%.1f s too close)" % near_you)
	p.max_health = 100
	p.health = 100
	clear(a)
	var bombed = dummy(a, Vector3(18, 0, 9), "host")
	bombed.max_health = 100
	bombed.health = 100
	bombed.crawling = true # or the host might only lose both legs
	a.blast(bombed.position + Vector3.UP * 0.5, 4, 500)
	await frames(45)
	check(parasites.call().is_empty(), "blow the host up and nothing gets out")
	clear(a)
	p.health = 100

func gore() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	# The floor remembers the blood (pools.gd)
	clear(a)
	var pools = a.pools
	var there := Vector3(18, 0, 16)
	var had: Array = [pools.fell.size(), a.stains.splat_count]
	a.splat(there, Vector3.UP, 0.8)
	check(pools.fell.size() == had[0] + 1 and a.stains.splat_count == had[1], "blood on the floor goes into the picture of the floor")
	a.city.raise_to(a.floor_y(a.wave), a.ground_plan(a.tower_seed, a.wave))
	var hangs: int = a.bleeds.hung.get(a.wave, 0)
	for i in 30:
		a.bleeds.takes(p.position, 1.0)
	check(a.bleeds.hung.get(a.wave, 0) > hangs and a.bleeds.count > 0 and a.bleeds.hung[a.wave] <= a.bleeds.EACH, "and runs down the outside of the tower (%d streaks)" % a.bleeds.hung.get(a.wave, 0))
	a.city.raise_to(a.floor_y(a.wave), a.ground_plan(a.tower_seed, a.wave))
	check(a.bleeds.count >= a.bleeds.hung[a.wave] - 3, "where the streaks still hang when the player comes back (%d of %d)" % [a.bleeds.count, a.bleeds.hung[a.wave]])
	var falls = a.RedRain.new() # a boss is dead
	falls.arena = a
	falls.from = p.position + Vector3.UP * 2
	a.game.add_child(falls)
	await frames(100)
	var wrote: int = pools.fell.size() # of the fountain
	await frames(100)
	check(falls.amount() > 0.9 and pools.fell.size() < wrote + 20, "blood rains when a boss is dead, and the floor writes down none of the drops (%.1f, %d and %d stains)" % [falls.amount(), wrote, pools.fell.size()])
	falls.t = falls.ENDS
	await frames(3)
	check(not is_instance_valid(falls), "and stops")
	had = [pools.fell.size() - 1, a.stains.splat_count]
	a.splat(there, Vector3.UP, 0.8, a.SOOT, 1.0)
	a.splat(there, Vector3.UP, 0.8, Color("5d8a1a"), 1.0)
	a.splat(there + Vector3.UP, Vector3.RIGHT, 0.4)
	a.splat(there + Vector3.UP, Vector3.UP, 0.4)
	check(pools.fell.size() == had[0] + 1 and a.stains.splat_count == had[1] + 2, "soot and acid on the floor are stains as before, and in the air there is no blood (%d and %d)" % [pools.fell.size() - had[0], a.stains.splat_count - had[1]])
	for k in 12:
		a.splat(there + Vector3(randfn(0, 0.4), 0, randfn(0, 0.4)), Vector3.UP, 0.8)
	stand_at(a, p, there + Vector3(0, 0.05, 1.5))
	p.rotation.y = 0
	await frames(20)
	var before: int = pools.fell.size()
	Input.action_press("forward")
	await frames(150) # five metres a second: at least one print more than the test wants, whichever foot goes first
	Input.action_release("forward")
	var prints: Array = pools.fell.slice(before).filter(func(s: Array) -> bool: return absf(s[1] - 0.36) < 0.02)
	check(prints.size() >= 3 and prints.size() < 16 and prints[-1][0].y < there.z - 2.0 and prints[0][4] > prints[-1][4], "out of a pool the player's boots leave prints, fainter and fainter (%d)" % prints.size())
	before = pools.fell.size()
	var legless = zombie_at(a, "walker", there + Vector3(3, 0, -9))
	Wounds.start_legless(legless)
	await frames(240)
	var dragged: Array = pools.fell.slice(before).filter(func(s: Array) -> bool: return s[2] < 0.75 and s[1] > 0.4)
	check(dragged.size() >= 2, "an enemy without legs draws a trail (%d)" % dragged.size())
	# Gore
	clear(a)
	p.guns.assign([a.Guns.make("revolver")])
	p.loadout.equip(0)
	p.position = Vector3(18, 0, 3)
	p.velocity = Vector3.ZERO
	var target = dummy(a, Vector3(18, 0, 7))
	await frames(20)
	var head: Dictionary = target.pieces[1]
	aim(p, head.mesh.global_position)
	var stood: Transform3D = head.mesh.global_transform
	await click()
	await frames(3)
	head.mesh.global_transform = stood # the shot threw the head back
	check(head.has("cells") and head.left < 0.97 and head.left > 0.4 and target.pieces[0].has("cells") == false, "a headshot takes a chunk out of the head only (%.2f left)" % head.get("left", 1))
	var gap = a.Gore.meet(head, p.camera.global_position, -p.camera.global_basis.z)
	check(gap == null or gap.z > -0.15, "the hole is where the shot hit")
	var leg: Dictionary = target.pieces[2]
	var shots := 0
	while not target.crawling and shots < 8:
		aim(p, leg.mesh.global_transform * Vector3(randf_range(-0.08, 0.08), 0.12, 0))
		await frames(20)
		await click()
		shots += 1
	check(target.crawling and target.health > 0, "shooting a leg off makes a crawler (%d shots)" % shots)
	check(get_nodes_in_group("gibs").size() > 0, "the leg falls off as a loose piece")
	target.speed = 3
	target.think = 0
	await frames(200)
	check(target.position.distance_to(p.position) < 2.5 and p.health < p.max_health, "crawlers still come and get you")
	target.launch(Vector3.BACK, 6)
	await frames(260)
	check(target.parts.is_empty() and target.crawling and absf(target.position.y) < 0.2, "a thrown crawler lands and keeps crawling")
	target.health = 100000
	p.god = true
	for i in 20:
		if target.health <= 0:
			break
		target.speed = 0
		aim(p, head.mesh.global_transform * Vector3(randf_range(-0.15, 0.15), randf_range(-0.15, 0.15), randf_range(-0.15, 0.15)))
		await frames(20)
		await click()
	check(target.health <= 0, "shooting the whole head off kills the zombie")
	p.god = false
	p.health = p.max_health
	var tough = dummy(a, Vector3(18, 0, 9), "boss")
	for i in 60:
		tough.wound(2, Vector3(randf_range(-0.1, 0.1), randf_range(-0.3, 0.3), -0.1), 200)
		tough.wound(1, Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), -0.2), 200)
		await frames(1)
	check(not tough.crawling and tough.health > 0 and not tough.pieces[2].has("gone") and not tough.pieces[1].has("gone"), "a boss keeps both legs and the head, however much the player shoots at the legs and the head")
	var hollow = dummy(a, Vector3(14, 0, 9))
	hollow.health = 100000
	var holes := 0
	while hollow.health > 0 and holes < 30:
		hollow.wound(0, Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), -0.1), 520)
		holes += 1
		await frames(1)
	check(hollow.health <= 0, "nothing survives losing the chest (%d big shots)" % holes)
	await frames(60)
	for depth: float in [0.6, 1.3]: # how deep the zombie still is
		clear(a)
		for g in get_nodes_in_group("gibs"):
			g.free()
		var riser = dummy(a, Vector3(18, 0, 14))
		riser.rising = riser.RISE * (0.33 if depth < 1 else 0.55)
		await frames(1)
		riser.hurt(riser.health)
		await frames(2)
		if depth < 1:
			check(riser.parts.size() > 1 and riser.pieces[2].has("gone"), "killed halfway out of the grave, the top half is a ragdoll (%d parts)" % riser.parts.size())
			await frames(60)
			check(riser.position.y > -1.2, "and stays above ground (%.1f)" % riser.position.y)
		else:
			check(riser.parts.is_empty() and get_nodes_in_group("gibs").size() > 1, "killed with only the head out, the head bursts (%d bits)" % get_nodes_in_group("gibs").size())
	clear(a)
	var face: Dictionary = dummy(a, Vector3(18, 0, 14)).pieces[1]
	var one_deep: float = face.size.z / face.dims.z # what lies in one plane with a side of a block shows through the block from afar
	check(face.mesh.get_children().filter(func(n): return n is MeshInstance3D).all(func(eye): return absf(fposmod((eye.position.z - eye.mesh.size.z / 2 + face.size.z / 2) / one_deep + 0.5, 1.0) - 0.5) * one_deep > 0.004), "eyes don't flicker with the sockets")
	# Blades
	clear(a)
	for way: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3(1, 1, 0).normalized()]:
		var cut = dummy(a, Vector3(18, 0, 14))
		cut.hurt(cut.health)
		cut.slice(Plane(way, cut.pieces[0].mesh.global_position), Vector3.RIGHT)
		var halves: Array = cut.pieces.filter(func(x): return x.root == Vector3.ZERO)
		check(halves.size() >= 3 and cut.parts.size() > 6, "a slash along %s cuts a body in two (%d parts)" % [way, cut.parts.size()])
		if way == Vector3.UP:
			check(cut.pieces[6].on == 11 and cut.pieces[2].on == 6 and cut.pieces[1].on == 0, "the legs stay with the lower half, the head with the upper")
		await frames(20)
		cut.slice(Plane(Vector3.FORWARD, cut.pieces[0].mesh.global_position), Vector3.RIGHT)
		cut.slice(Plane(way.cross(Vector3.FORWARD), cut.pieces[0].mesh.global_position), Vector3.RIGHT)
		check(cut.pieces.size() > 8, "and the dead can be cut again (%d pieces)" % cut.pieces.size())
		await frames(30)
		check(cut.parts.all(func(b): return b.position.is_finite() and b.position.y > -0.3), "and nothing falls through the floor")
	clear(a)
	var low = dummy(a, Vector3(18, 0, 14), "spitter")
	Wounds.start_legless(low)
	low.attack = 0.0
	await frames(60)
	check(get_nodes_in_group("playing_orb").is_empty() and a.game.find_children("*", "", false, false).all(func(n): return n.get_script() != a.Orb), "a spitter that crawls doesn't spit")
	clear(a)
	var clinger = dummy(a, Vector3(18, 0, 14))
	check(clinger.clings_on(200000, 1.0, true) and clinger.crawling and clinger.health > 0 and clinger.pieces[2].has("gone") and clinger.pieces[4].has("gone"), "cut off at the waist, some crawl on")
	await frames(5)
	clinger.hurt(clinger.health)
	check(clinger.health <= 0 and not clinger.clings_on(1, 1.0), "but not twice")
	var heads := {}
	for i in 30:
		var h = dummy(a, Vector3(18, 0, 14))
		h.hurt(h.health, true)
		await frames(1)
		heads[h.pieces[1].left if not h.pieces[1].has("gone") else 0.0] = true
		h.free()
	check(heads.size() > 12, "headshots leave different wounds (%d of 30)" % heads.size())
	clear(a)
	var loser = dummy(a, Vector3(18, 0, 14))
	loser.launch(Vector3.FORWARD, 4)
	await frames(5)
	loser.sever(2, Vector3.UP)
	loser.lose(2)
	for i in 300:
		await frames(1)
		if loser.parts.is_empty() and loser.getting_up <= 0:
			break
	await frames(30)
	check(loser.parts.is_empty() and loser.crawling and loser.pieces.all(func(l) -> bool: return is_instance_valid(l.node)), "losing a leg in the air is safe")
	# What is inside (innards.gd)
	clear(a)
	var opened = dummy(a, Vector3(18, 0, 9))
	await frames(5)
	check(not opened.pieces[0].mesh.has_node("innards"), "a body nobody has shot has no organs")
	opened.wound(0, Vector3(0, 0.06, -0.17), 60)
	await frames(8)
	var inside = opened.pieces[0].mesh.get_node_or_null("innards")
	check(inside != null and inside.organs.has("cage") and inside.organs.has("heart") and inside.beats > 0, "a hole in the chest shows ribs and a heart that beats")
	var bones: int = inside.organs.cage.cells.count(1)
	for x: float in [-0.14, 0.14]:
		opened.wound(0, Vector3(x, 0.05, -0.08), 160)
		await frames(5)
	var fewer: int = inside.organs.cage.cells.count(1)
	check(fewer < bones and fewer > bones / 5, "shots break ribs, and not the whole cage at once (%d of %d blocks left)" % [fewer, bones])
	check(inside.sunk.size() > 0, "a torn lung sinks in")
	check(opened.struck(opened.pieces[0].mesh.global_transform * Vector3(0, 0.06, -3), opened.pieces[0].mesh.global_basis.z).has("piece"), "a shot through the hole meets what is behind the hole")
	opened.hurt(opened.health)
	await frames(30)
	check(inside.beats > 4 and opened.health <= 0, "the heart of the dead goes on")
	await frames(900)
	check(not is_instance_valid(inside) or inside.beats == 0 and inside.sunk.values().all(func(t: float) -> bool: return t >= 1), "until the heart stops, and the lungs are empty")
	clear(a)
	var apart = dummy(a, Vector3(18, 0, 12))
	apart.hurt(apart.health)
	apart.slice(Plane(Vector3.UP, apart.pieces[0].mesh.global_position), Vector3.RIGHT)
	await frames(12)
	check(apart.pieces[0].mesh.has_node("innards") and apart.pieces[11].mesh.has_node("innards"), "a blade opens both halves of a chest")
	check(apart.pieces.any(func(x) -> bool: return x.mesh.has_node("innards") and x.mesh.get_node("innards").guts != null), "and guts hang out of the belly")
	for sort: String in a.Enemy.KINDS:
		if sort in a.Enemy.BOSSES or sort == "gargoyle":
			continue
		clear(a)
		var other = dummy(a, Vector3(18, 0, 12), sort)
		await frames(3)
		other.wound(0, Vector3(0, 0.05, -other.pieces[0].size.z / 2 + 0.02), 120)
		other.wound(1, Vector3(0, 0.1, -other.pieces[1].size.z / 2 + 0.02), 10)
		await frames(8)
		check([0, 1].all(func(i: int) -> bool: return other.pieces[i].has("gone") or other.pieces[i].mesh.has_node("innards")), "%s: chest and head have an inside" % sort)
	clear(a)
	var e = dummy(a, Vector3(10, 0, 12))
	var began := Time.get_ticks_usec()
	for i in 20:
		e.wound(0, Vector3(0, 0, -0.17), 35)
		e.settle(0)
	print("INFO one torso wound takes %d us" % ((Time.get_ticks_usec() - began) / 20))
	var opening := 0
	var moving := 0
	for i in 12:
		var fresh = dummy(a, Vector3(4 + i * 2, 0, 12))
		fresh.wound(0, Vector3(0, -0.06, -0.17), 60)
		began = Time.get_ticks_usec()
		fresh.opens_up(fresh.pieces[0])
		opening += Time.get_ticks_usec() - began
		began = Time.get_ticks_usec()
		for k in 10:
			fresh.pieces[0].mesh.get_node("innards")._physics_process(1.0 / 60)
		moving += Time.get_ticks_usec() - began
	print("INFO the first look inside a chest takes %d us, and what moves in there %d us a step" % [opening / 12, moving / 120])
	clear(a)

	# Frozen zombies shatter
	clear(a)
	var ice = dummy(a, Vector3(18, 0, 12))
	ice.chill(1.0, 1, 100)
	ice.hurt(1)
	check(ice.health <= 0, "a frozen zombie shatters in one hit")

	# What's out on the floor
	clear(a)
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	var up: Node3D = a.build_floor(5)
	var shops := {}
	for s in get_nodes_in_group("shops"):
		shops[s.kind] = s
	check(shops.keys().size() == 2 and shops.has("box") and shops.has("ammo"), "only the box and ammo are out while you fight")
	a.cash = 0
	shops.box.use()
	check(not shops.box.paid and p.reach.how == "", "no money, no box")
	a.cash = 100000
	p.weapon().reserve = 0
	shops.ammo.use()
	check(p.loadout.is_full(p.weapon()) and a.cash < 100000, "the crate fills your guns")
	p.reach.got = {what = "steel", id = "tesla", level = 0} # the rest of the box test is in test_box.gd
	p.reach.given = false
	p.reach.give()
	p.reach.got = {}
	check(p.guns.size() == 2 and p.weapon().id == "tesla", "what you drag out of the mystery box fills the second slot")
	up.free()

	# Between floors
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	for n: int in [3, 4, 5]:
		a.wave = n
		a.level.free()
		a.level = a.build_floor(n)
		a.use_map(n)
		p.perks.clear()
		p.guns.assign([a.Guns.make("pistol")])
		p.loadout.equip(0)
		a.yard.open_market()
		var stands := {}
		for s in get_nodes_in_group("shops"):
			if s.get_parent() == a.level:
				stands[s.kind] = stands.get(s.kind, []) + [s]
		var steps: Rect2 = a.stairwell(n).grow(0.2)
		var clear_of := true
		var spots := []
		for kind in stands:
			for s in stands[kind]:
				if kind in ["box", "ammo", "pap"] and s.position.distance_to(a.by_stairs(0, 0)) > 12:
					continue
				clear_of = clear_of and not steps.has_point(Vector2(s.position.x, s.position.z)) and a.map[a.cell_of(s.position)] == "."
				var together: bool = kind in ["coffin", "redeal"] # coffins and the shovel stand close, with the shovel against the last coffin
				clear_of = clear_of and spots.all(func(o): return o[0].distance_to(s.position) > (0.9 if together and o[1] else 1.7))
				spots.append([s.position, together])
		check(clear_of, "floor %d: coffins and stands have room and leave the stairs free" % n)
		var blood = a.RedRain.new() # a boss died just before the next floor came down
		blood.arena = a
		var none: bool = not blood.roof().has_area() # no floor hangs there yet
		a.next = Node3D.new()
		check(none and blood.roof().has_point(Vector2(p.position.x, p.position.z)), "and no blood rains through the floor that hangs over the player")
		a.next.free()
		a.next = null
		blood.free()
		check(stands.coffin.size() == 3 and stands.has("gun") and stands.has("redeal") and stands.has("soda") and stands.has("pap") == (n == 4) and stands.has("bench"), "floor %d offers three coffins%s" % [n, ", and Black Forge is out there before the boss" if n == 4 else ""])
		var foot: Vector3 = a.by_stairs(0, 0)
		var out: Vector3 = a.by_stairs(0, 1) - foot
		var here: Array = get_nodes_in_group("shops").filter(func(s): return s.get_parent() == a.level)
		check(here.all(func(s): return absf(s.position.x - foot.x) > 1.8 or (s.position - foot).dot(out) < 0 or (s.position - foot).dot(out) > 3.5), "and nothing stands on the way to the steps")
		check(here.filter(func(s): return s.kind in ["coffin", "kit", "soda", "redeal"]).all(func(s): return (s.position - foot).dot(out) > 3 and (s.position - foot).dot(out) < 6.5 and s.global_basis.z.dot(out) < -0.6), "coffins, shovel, pocket item and sodas stand in front of the stairs and face the steps (the user)")
		check(here.filter(func(s): return s.kind == "way").all(func(s): return absf(s.position.x - foot.x) < 3.2 and (s.position - foot).dot(out) < 1.2), "and the headstones for the next floor stand right at the corners of the first step")
		var dummy_lid: Node3D = a.level.get_node_or_null("target")
		check(dummy_lid != null and dummy_lid.position.distance_to(stands.bench.position if stands.bench is Node3D else stands.bench[0].position) < 9.2 and here.all(func(s): return s.position.distance_to(dummy_lid.position) > 2), "a target stands opposite the gunsmith")
		var leafy: Array = (here + ([dummy_lid] if dummy_lid else [])).filter(func(s: Node) -> bool: return s.find_children("*", "MultiMeshInstance3D", true, false).any(func(m: Node) -> bool: return m.material_override and m.material_override.get("kind") == "leaves"))
		check(leafy.is_empty(), "green paint on a stand or on the target is paint and not leaves, which have dark gaps %s" % [leafy.map(func(s: Node) -> String: return s.get("kind") if "kind" in s else String(s.name))])
		if dummy_lid:
			await frames(180)
			p.guns.assign([a.Guns.make("rifle")])
			p.loadout.equip(0)
			p.position = dummy_lid.global_position + dummy_lid.global_basis.z * 4
			p.velocity = Vector3.ZERO
			await frames(30)
			var full: int = p.weapon().reserve
			var counts := []
			for height: float in [0.9, 1.68]: # the belly, and the head
				await frames(100)
				p.kick.at = Vector3.ZERO
				aim(p, dummy_lid.global_position + Vector3.UP * height)
				p.weapon().reserve = full - 5
				p.shots.bullets(p.weapon().stats)
				counts.append([dummy_lid.sum, dummy_lid.counter.text, p.weapon().reserve - full + 5])
			check(counts == [[40, "40", 1], [80, "80", 1]] and dummy_lid.speed != 0, "the target counts what a shot does, a hit on the head twice, and gives the round back %s" % [counts])
		var builds: Array = stands.coffin.map(func(s): return a.Perks.ALL[s.item].build).filter(func(b): return b != "")
		check(builds.all(func(b): return builds.count(b) == 1) and stands.coffin.all(func(s): return not a.Perks.ALL[s.item].has("price")), "from different builds, and no sodas")
		a.cash = 0
		var taken := 0
		for c in stands.coffin:
			if c.is_in_group("shops"):
				c.use()
				taken += 1
		check(taken == (2 if n == 5 else 1) and p.perks.size() == taken and a.yard.coffins.is_empty(), "taking %d is free, and the rest go (%d)" % [taken, p.perks.size()])
		if n == 5:
			a.cash = 100000
			stands.gun[0].use()
			check(p.guns.size() == 2 and p.weapon().id == stands.gun[0].item, "the stand sells a gun")
			var machine = a.yard.stand("pap", "", a.by_stairs(-7, 7), 0.0, 0.0)
			var other: String = p.guns[0].id
			for i in 2:
				p.loadout.equip(1)
				p.weapon().ammo = 0
				machine.use()
				check(p.weapon().id == other and p.guns[1].has("away"), "the machine takes your gun, and you still have the other")
				check(a.hud.carried().is_empty(), "and the gun in the machine isn't on the display until the player has the gun back")
				p.loadout.equip(1)
				machine.use()
				check(p.weapon().id == other and p.guns[1].level == i, "the player can't have the gun back early")
				await frames(270)
				check(not machine.press.offering, "the gun isn't done yet")
				await frames(40)
				machine.use()
				check(p.weapon().level == i + 1 and p.weapon().ammo == p.weapon().stats.mag and not p.weapon().has("away"), "after 5 seconds the player takes the gun back, better")
				check(a.hud.carried().map(func(c): return c[1]) == [p.guns[0].stats.name], "and the gun is on the display again")
			machine.use()
			check(p.weapon().level == 2 and machine.press.at < 0, "Black Forge works exactly twice")
			p.guns.assign([a.Guns.make("rifle")])
			p.loadout.equip(0)
			machine.use()
			check(not p.gun.visible, "with one gun your hands are empty")
			Input.action_press("shoot")
			await frames(20)
			Input.action_release("shoot")
			check(p.guns[0].ammo == 30, "and you can't shoot")
			p.loadout.take("smg")
			check(p.guns.size() == 2 and p.gun.visible, "but you can take another")
			machine.free()
			check(p.guns[0].level == 1 and not p.guns[0].has("away") and p.gun.visible, "if the player leaves without the gun, the gun comes along")
			# The soda machine: the player looks at one of four sodas, and drinks the soda.
			var sodas = stands.soda[0]
			p.perks.clear()
			p.position = sodas.global_position + sodas.global_basis.z * 1.7
			p.camera.rotation.x = 0.0
			var seen := []
			for turn: float in [0.4, 0.13, -0.13, -0.4]:
				p.rotation.y = sodas.global_rotation.y + turn
				await frames(2)
				seen.append(sodas.item)
			check(seen == ["skull", "hands", "feet", "grip"] and a.shop == sodas, "the machine has four sodas, and the player looks at a soda to choose the soda %s" % [seen])
			p.rotation.y = sodas.global_rotation.y + 0.4
			await frames(2)
			a.cash = 2499
			sodas.use()
			check(a.cash == 2499 and p.kit.how == "", "too dear")
			a.cash = 6000
			var shelf: Vector3 = sodas.cans[0].global_position
			sodas.use()
			check(a.cash == 3500 and p.hands_full() and p.perks.is_empty(), "the player pays, and drinks the soda before the soda does anything")
			await frames(12)
			check(p.kit.prop.global_position.distance_to(shelf) < 0.02 and not sodas.cans[0].visible and sodas.cans[1].visible, "the can the hand reaches for is the can on the shelf, and there is no second one (%.2f m off)" % p.kit.prop.global_position.distance_to(shelf))
			await frames(30)
			check(p.grabbing[1].global_position.distance_to(p.kit.prop.global_position) < 0.2 or p.grabbing[0].global_position.distance_to(p.kit.prop.global_position) < 0.2, "and a hand pulls the can out")
			while p.kit.t < 2.24: # the can has given way twice
				await frames(1)
			var can: MeshInstance3D = p.kit.prop
			var ends: Vector3 = can.basis.orthonormalized() * Vector3(0, a.Shop.Soda.long(p.kit.t) / 2 + 0.017, 0)
			check(can.mesh.get_aabb().size.y < 0.075 and p.grabbing.all(func(h): return h.get_node("busy").visible and minf(h.position.distance_to(can.position + ends), h.position.distance_to(can.position - ends)) < 0.02), "both palms press the can together from the two ends (%.0f mm long)" % (can.mesh.get_aabb().size.y * 1000))
			await frames(56)
			check(p.perks == ["skull"] and p.max_health == 175 and p.health == 175 and not p.hands_full() and p.grabbing.is_empty(), "three gulps later the soda works, and the player's hands are free")
			var flat_cans := func() -> Array: return get_nodes_in_group("gibs").filter(func(b): return b is RigidBody3D and a.Shop.Soda.made.values().has(b.get_child(1).mesh))
			await frames(120)
			var litter: Array = flat_cans.call()
			check(litter.size() == 1 and litter[0].position.y - p.position.y < 0.2 and litter[0].linear_velocity.length() < 1 and litter[0].get_child(1).mesh == a.Shop.Soda.look("skull", 3), "and the flat can lies on the floor %s" % [litter.map(func(b): return [b.position, b.linear_velocity.length()])])
			await frames(60 * 9)
			check(flat_cans.call().is_empty(), "until the can is cleared away like other litter")
			sodas.use()
			check(a.cash == 3500, "one of each is enough")
			p.rotation.y = sodas.global_rotation.y - 0.4
			await frames(2)
			sodas.use()
			await frames(20)
			p.kit.cancel()
			check(p.perks == ["skull", "grip"] and a.cash == 500, "whatever stops you, you get what you paid for")
			p.kit.drink("feet")
			while p.kit.t < 2.05:
				await frames(1)
			p.loadout.fill(p.weapon())
			var rounds: int = p.weapon().ammo
			Input.action_press("shoot")
			await frames(2)
			check(p.kit.how == "" and "feet" in p.perks and flat_cans.call().size() == 1, "a shot cuts the toss short: the can flies as crushed as the can is by then, and the drink still counts")
			await frames(45)
			Input.action_release("shoot")
			check(p.weapon().ammo < rounds, "and the shot comes as soon as the gun is up")
			p.perks.clear()
			p.max_health = 100
			p.health = 100
			await frames(2)
			check(not sodas.cans[3].visible and sodas.blocked() == "That can is gone", "a can once taken never comes back into the machine")
			stands.redeal[0].use()
			check(a.yard.deals == 1, "nothing to dig for once you've chosen")
	p.perks.clear()
	a.wave = 3
	a.yard.open_market()
	var first: Array = a.yard.coffins.map(func(c): return c.item)
	a.cash = 1000
	for s in get_nodes_in_group("shops"):
		if s.kind == "redeal" and s.get_parent() == a.level and a.yard.deals == 1:
			s.use()
	check(a.yard.deals == 2 and a.cash == 750 and a.yard.coffins.map(func(c): return c.item) != first, "digging again brings other coffins")
	var rng := RandomNumberGenerator.new()
	var lean := 0
	for i in 400:
		rng.seed = i
		lean += a.Perks.deal(["kin", "steady"], 3, rng).count("words")
	var even := 0
	for i in 400:
		rng.seed = i
		even += a.Perks.deal(["skull", "hands"], 3, rng).count("words")
	check(lean > even * 1.4, "what you've started on turns up more often (%d to %d of 400)" % [lean, even])
	check(a.Perks.deal(a.Perks.ALL.keys(), 3, rng).is_empty(), "nothing is left once the player has every upgrade")
	p.max_health = 100
	p.health = 100
	p.guns.assign([a.Guns.make("pistol"), a.Guns.make("tesla")])
	p.loadout.equip(1)
	a.level.free()
	strip(a)
	a.level = a.build_floor(1)
	a.use_map(1)
	a.wave = 1
	a.next = null

	# Fire out of the grates
	clear(a)
	p.position = Vector3(18, 0, 3)
	p.health = 100
	var vents = a.Vents.new()
	vents.arena = a
	vents.add(Vector3(18, 0, 3))
	vents.add(Vector3(18, 0, 12))
	a.level.add_child(vents)
	vents.due.assign([0.05, 99.0])
	p.safe = 0
	await frames(50)
	check(p.health == 100 and 0 in vents.going, "a grate warns the player before the grate blows")
	await frames(60)
	check(p.health < 100, "and burns you if you stay (%d)" % p.health)
	p.position = Vector3(20.5, 0, 3)
	p.health = 100
	await frames(30)
	check(p.health == 100, "but not from beside the grate")
	var burned = dummy(a, Vector3(18, 0, 12))
	vents.due[1] = 0.05
	await frames(110)
	check(burned.health < 100000, "zombies burn too (%d)" % (100000 - burned.health))
	await frames(130)
	check(vents.going.is_empty() and vents.fires.is_empty(), "then the fire is over, and cleaned up")
	var both := [dummy(a, Vector3(18, 0, 3)), dummy(a, Vector3(18, 0, 12))]
	vents.due.assign([0.05, 0.05])
	await frames(160)
	var lost := both.map(func(e: Node3D) -> int: return 100000 - e.health)
	check(lost.min() > 0 and lost.max() < lost.min() * 1.5, "two grates that burn at once both hurt (%s)" % [lost])
	vents.free()

	await parasite(a, p)
	await brute(a, p)
	await rites(a, p)
	await arrows(a, p)

	# Spitters show what the spitters are doing
	clear(a)
	p.position = Vector3(18, 0, 3)
	p.health = 100
	for arm: int in [-1, 1]:
		clear(a) # or the first spitter spits again in the middle of the second round
		var spitter = dummy(a, Vector3(18, 0, 11), "spitter")
		spitter.sees = true
		spitter.casting = 0.0
		spitter.throwing = arm
		var orbs := func() -> Array: return a.game.get_children().filter(func(n): return n.get_script() == a.Orb)
		await frames(40)
		check(orbs.call().is_empty() and spitter.casting > 0, "a spitter takes a while to %s" % ("throw" if arm >= 0 else "spit"))
		check(arm < 0 or is_instance_valid(spitter.lump), "with something in the spitter's hand" if arm >= 0 else "with the spitter's belly full")
		await frames(14)
		check(orbs.call().size() == 1 and orbs.call()[0].flesh == (arm >= 0), "and then out comes the orb")
		for i in 60 * 3:
			await physics_frame
			p.safe = 0
			if orbs.call().is_empty():
				break
		check(p.health < 100, "the orb reaches a player who stands still (%d health)" % p.health)
		p.health = 100
		spitter.casting = 0.2
		spitter.throwing = arm
		spitter.hurt(5)
		await frames(60)
		check(orbs.call().is_empty() and spitter.pieces[0].mesh.scale.is_equal_approx(Vector3.ONE), "a hit spoils the throw (%d in the air, belly %s, casting %.2f)" % [orbs.call().size(), spitter.pieces[0].mesh.scale, spitter.casting])
		# Blood that lands (clots.gd). Without a graphics chip the blocks are only counted
	var clots = a.clots
	a.go_to_floor(3) # a rig, with ramps and railings
	await frames(3)
	var rows := range(clots.boxes.size() / 16).map(func(i: int) -> PackedFloat32Array: return clots.boxes.slice(i * 16, i * 16 + 16))
	check([0.0, 1.0, 2.0].all(func(kind: float) -> bool: return rows.any(func(r) -> bool: return r[3] == kind)) and rows.size() < clots.BOXES, "the chip knows floor, gratings and railings (%d boxes)" % rows.size())
	var ramps := rows.filter(func(r) -> bool: return r[3] == 1.0 and absf(r[9]) < 0.99)
	check(ramps.size() > 0 and ramps.all(func(r) -> bool: return r[9] > 0.8 and r[11] < 0.1 and maxf(r[7], r[15]) > 3.2 and maxf(r[7], r[15]) < 3.6), "and ramps as slanting planks (%d)" % ramps.size())
	a.spray(p.position + Vector3.UP, Vector3.FORWARD, 2.0)
	await frames(2)
	check(clots.next > 200 and clots.used == clots.next and clots.waiting.is_empty() and clots.visible, "a spray leaves hundreds of blocks (%d)" % clots.next)
	var ruined = zombie_at(a, "walker", p.position + Vector3(0, 0, -3))
	for k in clots.SPRAYS + 9:
		clots.pour(p.position + Vector3.UP, Vector3.UP, 10, 0.5)
	await frames(1)
	check(clots.waiting.size() == 9, "too many sprays at once wait for the next frame (%d)" % clots.waiting.size())
	await frames(25)
	check(clots.worn.any(func(w) -> bool: return w and w[0] == ruined) and clots.bodies(Vector3.ZERO).size() == clots.WORN * 16, "an enemy nearby gets bloody")
	ruined.free()
	await frames(25)
	check(not clots.worn.any(func(w) -> bool: return w != null), "and an enemy who is gone takes the blood along")
	a.go_to_floor(1)
	await frames(3)
	var crate: Vector2i = a.map.find_key("c") if a.map.find_key("c") != null else Vector2i.MAX
	var whole: int = clots.boxes.size()
	check(clots.next == 0 and clots.used == 0 and whole > 0, "another floor is clean")
	if crate != Vector2i.MAX:
		a.smash(crate, Vector3.FORWARD)
		await frames(int(clots.LOOKS * 60) + 5)
		check(clots.boxes.size() == whole - 16, "and the blood on a broken crate has nothing left to lie on (%d boxes, %d before)" % [clots.boxes.size() / 16, whole / 16])
	clear(a)
	a.free()
