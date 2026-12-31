extends "res://test/test_fps.gd"
# The floor that hangs from a crane and leans.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_hoist.gd -- hoist

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["hoist"]: await hoist()
		_: check(false, "pass hoist after --")
	await finish()

func hoist() -> void:
	await hoist_maps()
	await leaning()
	await hanging()
	await cut_loose()
	await over_the_arm()
	await by_the_leg()
	await wrong_side()
	await hold_tight()
	await down_the_chains()
	await and_home()
	await in_loops()
	await in_mid_reload()
	await weighed_down()

# What a machine shoots at a chain (hits_wall in arena.gd): the iron coffin's cannon counts, a stray shot of a drone doesn't.
func machines_at_chains(a) -> void:
	var c = a.crane
	var k: int = c.chains.find(c.chains.filter(func(x): return x.yours)[0])
	var chain: Dictionary = c.chains[k]
	var shot := {what = chain.body, end = a.level.position + chain.at + chain.line * 0.3, normal = Vector3.UP, wall = true}
	var left: float = chain.left
	a.hits_wall(shot, 60, Vector3.FORWARD)
	check(chain.left == left, "a drone's stray shot leaves the chain alone")
	var mood: String = c.mood
	a.hits_wall(shot, 60, Vector3.FORWARD, true)
	check(chain.left == left or mood == "hangs", "but no hit counts before the floor hangs in place (%s)" % mood)
	check(mood == "hangs" or c.awake < 1, "and until then the chain is no brighter than plain steel (%.2f)" % c.awake)
	c.mood = "hangs"
	a.hits_wall(shot, 60, Vector3.FORWARD, true)
	c.mood = mood
	check(chain.left < left, "the coffin's cannon wears the chain down (%.2f)" % chain.left)
	chain.left = left

func hoist_maps() -> void:
	var a: Node3D = await new_game()
	var F = a.Floors
	F.picked.clear()
	var wrong := []
	var hoisted := 0
	for tower in range(1, 60):
		if F.plan_of(tower, 7) != "crane" or F.shell(tower, 7) != "open" or a.Goals.of(tower, 7) or not F.one_way(7, tower):
			wrong.append(tower)
		for n in range(1, 60):
			if F.plan_of(tower, n) == "crane":
				hoisted += 1
				if n % 5 == 0 or a.Goals.of(tower, n) or F.plan_of(tower, n + 1) == "crane" or F.theme(tower, n).name != "THE HOIST":
					wrong.append([tower, n])
			var way: Dictionary = F.other_way(tower, n + 1)
			if way.plan == "crane" and (n + 1 <= 7 or way.twist == "blackout" or F.plan_of(tower, n) == "crane" or F.plan_of(tower, n + 2) == "crane"):
				wrong.append([tower, n + 1, way])
	check(wrong.is_empty(), "floor 7 hangs from a crane in every tower, and later some more, never with a goal, a boss or two in a row %s" % [wrong.slice(0, 3)])
	check(hoisted > 59 * 3 and hoisted < 59 * 8, "about every other open floor up there (%.1f of 60)" % (hoisted / 59.0))
	for tower in range(1, 25):
		var map: Dictionary = F.make(tower, 7)
		var open: Rect2i = F.area(tower, 7).grow(-1)
		if map.keys().any(func(c): return (map[c] == " ") == open.has_point(c)) or map.values().count("#") > 7:
			wrong.append(tower)
	check(wrong.is_empty(), "the crane floor is one deck without holes, and next to nothing blocks the player's view")
	for tower in [99695] + range(1, 40):
		for n in range(7, 30):
			if F.plan_of(tower, n) == "crane":
				var cells: Rect2i = F.area(tower, n).grow(-1)
				var hole: Rect2 = a.stairwell(n - 1)
				if a.Crane.Look.frame(Rect2(cells.position * a.CELL, cells.size * a.CELL), hole).any(func(b: Array) -> bool: return Rect2(b[0].origin.x - b[1].x / 2, b[0].origin.z - b[1].z / 2, b[1].x, b[1].z).intersects(hole)):
					wrong.append("%d:%d" % [tower, n])
	check(wrong.is_empty(), "no beam under the crane's floor crosses the hole of the stairs %s" % [wrong.slice(0, 4)])
	crane_has_room(a)
	a.free()

func leaning() -> void:
	var a: Node3D = await new_game(true)
	a.timer = INF
	clear(a)
	var p = a.player
	p.god = true
	p.position = Vector3(18, 0, 16)
	p.rotation.y = 0
	var world: World3D = a.get_world_3d()
	var walker = zombie_at(a, "walker", Vector3(12, 0, 16))
	var runner = zombie_at(a, "runner", Vector3(14, 0, 12))
	var brute = zombie_at(a, "brute", Vector3(22, 0, 12))
	var body = zombie_at(a, "walker", Vector3(20, 0, 20))
	a.slay(body)
	await frames(150)
	for e in [walker, runner, brute]:
		e.speed = 0.0
	var from: float = body.position.x
	var was := [walker.position.x, runner.position.x, brute.position.x, p.position.x]
	a.hud.console.run("tip 14") # where you look
	check(absf(rad_to_deg(a.lean.want.length()) - 14) < 0.1 and a.lean.want.z < 0, "the console leans the floor the way you look")
	a.lean.to(Vector3.RIGHT, 13)
	await frames(60)
	check(a.lean.far > 5 and a.lean.far < 13 and absf(p.position.x - was[3]) < 0.3, "the floor leans slowly (%.1f degrees after a second), and the player's boots hold" % a.lean.far)
	await frames(200)
	var down: Vector3 = PhysicsServer3D.area_get_param(world.space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR)
	check(absf(rad_to_deg(down.angle_to(Vector3.DOWN)) - a.lean.far) < 0.5 and down.x > 0.1, "physics falls that way")
	check(a.city.outside.basis.x.y > 0.1 and absf(a.moonlight.basis.z.angle_to(a.moon_way) - deg_to_rad(a.lean.far)) < 0.15, "and the city and the moon have turned the other way")
	check(walker.position.x > was[0] + 1.5 and runner.position.x < was[1] + 1.0 and absf(brute.position.x - was[2]) < 0.5, "a walker slides, a runner is down on all fours and holds, and so does a brute (%.1f, %.1f and %.1f m)" % [walker.position.x - was[0], runner.position.x - was[1], brute.position.x - was[2]])
	var slid := 0 # a zombie who died on both knees slides more slowly at first
	while body.position.x < from + 1.5 and slid < 60 * 6:
		slid += 1
		await physics_frame
	check(body.position.x > from + 1.5, "a body slides down the floor (%.1f m, %.1f s later)" % [body.position.x - from, slid / 60.0])
	a.lean.to(Vector3.RIGHT, 24)
	await frames(80)
	check(p.position.x > was[3] + 3, "you don't, in the end")
	var before: float = a.lean.pull.length()
	a.hud.movement.value = 0
	await frames(3)
	check(a.city.outside.basis.is_equal_approx(Basis.IDENTITY) and a.lean.pull.length() > before * 0.8, "with the view movement at nothing the city stands straight, and the slope is as steep as before")
	a.hud.movement.value = 1
	a.lean.to(Vector3.ZERO, 0)
	await frames(60 * 12)
	check(a.lean.is_level() and a.lean.far == 0 and walker.slipping.is_empty() and walker.collision_mask & a.FENCE != 0, "and level again the floor is as before")
	a.lean.to(Vector3.RIGHT, 14)
	await frames(60)
	a.go_to_floor(3)
	a.timer = INF
	await frames(3)
	down = PhysicsServer3D.area_get_param(world.space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR)
	check(a.lean.is_level() and down.is_equal_approx(Vector3.DOWN) and a.city.outside.is_equal_approx(Transform3D.IDENTITY), "another floor is level, whatever the last one did")
	await hang(a)
	a.go_to_floor(8)
	a.timer = INF
	await frames(3)
	var straight := true
	for ink in a.city.inks: # our own tower too: only a crane takes a floor off that
		var out: Variant = ink.get_shader_parameter("outside")
		straight = straight and (out == null or Transform3D(out).is_equal_approx(Transform3D.IDENTITY))
	check(straight, "and so is everything out there, when the player is put on another floor while the crane floor hangs")
	a.free()

func hanging() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	a.go_to_floor(7)
	a.to_spawn = 0
	a.timer = INF
	a.alive = 1000
	var c = a.crane
	check(c != null and c.chains.size() == 4 and c.chains.filter(func(x): return x.yours).size() == 2 and c.chains[0].yours == c.chains[2].yours, "four chains, and two at opposite corners are yours")
	check(c.posts.size() >= 8 and c.rails.size() > 60, "plenty to hold on to (%d posts)" % c.posts.size())
	check(a.path(a.stairs_foot(), a.level.position + c.middle).size() > 0, "and you get everywhere")
	await frames(60 * 6)
	machines_at_chains(a)
	check(c.mood == "goes" and a.lean.gone.y > 4, "the crane takes the floor off the tower")
	await frames(60 * 9)
	check(c.mood == "hangs" and a.lean.gone.length() > 50 and a.city.outside.origin.length() > 40, "and swings the floor out, %.0f m from the tower" % a.lean.gone.length())
	var mid: Vector3 = c.middle + a.level.position
	p.position = mid
	var zombies := []
	for k in 10:
		var e = zombie_at(a, "walker", mid + Vector3(12, 0, k * 1.2 - 5))
		e.speed = 0.0
		zombies.append(e)
	await frames(60 * 5)
	check(a.lean.far > 4 and a.lean.way.x > 0.8, "ten zombies on one side and the floor leans there (%.1f degrees)" % a.lean.far)
	for e in zombies:
		e.position.x = mid.x - 12
		e.slipping = {}
	a.lean.reset() # or the zombies would slide back before the floor has come round
	for i in 60 * 12:
		await physics_frame
		if a.lean.want.x < -0.05:
			break
	check(a.lean.want.x < -0.05, "and over to the other side when the zombies go there")
	# Nobody goes over the edge without you.
	for e in zombies:
		e.speed = 2.0
	p.position = mid + Vector3(8, 0, 0)
	var steep := 0.0
	for i in 60 * 25:
		await physics_frame
		steep = maxf(steep, a.lean.far)
	check(zombies.filter(func(e): return is_instance_valid(e) and e.health > 0).size() >= 9, "without the player the floor leans up to %.1f degrees, and nobody goes over the edge" % steep)
	for i in 60 * 25: # the way is uphill
		if zombies.any(func(e): return is_instance_valid(e) and e.position.distance_to(p.position) < 4):
			break
		await physics_frame
	check(zombies.any(func(e): return is_instance_valid(e) and e.position.distance_to(p.position) < 4), "and find the way back to the player")
	for e in zombies.filter(func(x): return is_instance_valid(x)):
		a.slay(e)
	await frames(60 * 4)
	var stay: Array = zombies.filter(func(e): return is_instance_valid(e) and e.is_in_group("bodies"))
	check(stay.size() > 4 and stay.all(func(e): return e.left == e.BODY_TIME), "the dead stay, because the dead count as weight (%d of 10)" % stay.size())
	await frames(60 * 16)
	# And home again
	for e in get_nodes_in_group("enemies"):
		a.slay(e)
	a.alive = 0
	a.timer = 0
	await frames(30)
	check(c.mood == "comes" and a.next == null, "when everybody's dead the crane brings the floor back, before the stairs come")
	var level_at := -1.0
	for i in 60 * 24:
		await physics_frame
		if c.mood == "lands" and c.t > 0.6 and level_at < 0:
			level_at = a.lean.far + a.lean.gone.length()
		if a.next:
			break
	check(level_at == 0 and a.next != null and c.mood == "down", "the floor lands at the old place and level, the crane takes the chains away, and then the next floor comes")
	a.free()

func cut_loose() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	await hang(a)
	var c = a.crane
	check(c.mood == "hangs", "the floor hangs")
	var mid: Vector3 = c.middle + a.level.position
	var hard: Dictionary = c.chains.filter(func(x): return not x.yours)[0]
	var mine: Dictionary = c.chains.filter(func(x): return x.yours)[0]
	p.loadout.equip(0)
	await frames(60)
	# With the pistol, one armoured chain and one of the player's chains
	for chain in [hard, mine]:
		p.position = a.level.position + chain.at * Vector3(1, 0, 1) - chain.way * 6
		p.loadout.fill(p.weapon())
		await frames(20)
		var shots := 0
		while chain.state == "holds" and shots < 12:
			aim(p, a.level.position + chain.at + chain.line.normalized() * 2.2)
			p.shots.shoot(p.weapon())
			p.weapon().ammo = 8
			shots += 1
			await frames(14)
		if chain == hard:
			check(chain.state == "holds" and chain.left == 1.0, "the armoured chains don't care about bullets")
		else:
			check(shots > 3 and shots < 9 and chain.state != "holds", "one of yours gives after %d shots with a pistol" % shots)
	check(mine.state == "groans" and c.falling.is_empty(), "first the chain groans")
	# A crowd below, and you hold on above
	var spots: Array = c.posts.filter(func(q): return (q - c.middle).dot(mine.way) < 2 and absf((q - c.middle).dot(mine.way.cross(Vector3.UP))) < 14)
	spots.sort_custom(func(x, y): return x.distance_to(c.middle) < y.distance_to(c.middle))
	p.position = a.level.position + spots[0] - Vector3.UP * 1.12 - mine.way * 0.6 # above the post, so the player has to swing around the post
	p.velocity = Vector3.ZERO
	var zombies := []
	for k in 16:
		zombies.append(zombie_at(a, ["walker", "walker", "runner", "host"][k % 4], mid + mine.way * (5 + k / 4 * 2) + mine.way.cross(Vector3.UP) * (k % 4 * 2 - 3)))
	await frames(2)
	check(p.grabs.tag() == "[F] Hold on", "the tag tells the player what to do (%s)" % p.grabs.tag())
	Input.action_press("use")
	await frames(2)
	Input.action_release("use")
	check(a.lean.grip != null, "F takes hold of the post while the chain still groans")
	await frames(73)
	check(mine.state == "gone" and not c.falling.is_empty() and a.lean.far > 18, "then the corner drops (%.0f degrees)" % a.lean.far)
	check(a.lean.grip != null, "and you hang on by one hand")
	a.lean.clutched = a.lean.CLUTCHES # nobody takes the player by the leg here, because this player doesn't kick (`by_the_leg` tests that)
	var here: Vector3 = p.position
	var least: Vector3 = p.head.position
	for i in 60 * 5:
		await physics_frame
		if p.head.position.y < least.y:
			least = p.head.position
	check(((p.position - spots[0] - a.level.position) * Vector3(1, 0, 1)).length() < 1.1 and p.position.distance_to(here) < 1.8 and least.y < 1.4 and p.holds.has("rail") and p.limbs.on == "held" and p.limbs.palm.visible, "with your legs out from under you (your eyes at %.1f m) %s" % [least.y, [p.position - spots[0] - a.level.position, p.position.distance_to(here), p.holds.on.keys(), p.limbs.on, p.limbs.palm.visible]])
	a.lean.clutched = 0
	for i in 60 * 4:
		if zombies.filter(func(e): return is_instance_valid(e) and e.health > 0).size() < 5:
			break
		await physics_frame
	var left := zombies.filter(func(e): return is_instance_valid(e) and e.health > 0).size()
	check(left < 5, "and %d of 16 go down into the city" % (16 - left))
	check(c.rails.any(func(r): return r.gone) and c.rails.all(func(r): return not r.gone or r.out.dot(mine.way) > 0), "through the railing on that side and no other")
	clear(a)
	await frames(60 * 9)
	Input.action_press("forward") # you may still be holding on
	await frames(3)
	Input.action_release("forward")
	check(c.falling.is_empty() and a.lean.far < 12, "the winch heaves the floor up again (%.1f degrees)" % a.lean.far)
	check(a.lean.grip == null and c.crooked.length() > 3, "and you're free, on a floor that stays crooked")
	mine = c.chains.filter(func(x): return x.yours)[1]
	a.blast(a.level.position + mine.at + Vector3.UP * 2, 3.0, 100)
	check(mine.state == "groans", "one explosion is enough")
	await frames(60 * 15)
	check(c.chains.filter(func(x): return x.state == "holds").size() == 2 and a.lean.far < 12, "and then the two armoured chains hold the floor")
	a.free()

# How near the gun with the first metre of the shot, and how near the line of sight, comes to the player's left arm, as the arm is drawn (`clears` in limbs.gd).
func off_left_arm(p) -> Array:
	var bones := []
	for k in 2:
		var piece: Node3D = p.limbs.arms[1][k]
		var half: Vector3 = piece.global_basis.z.normalized() * [p.limbs.UPPER, p.limbs.FORE][k] * piece.scale.z / 2
		bones.append([piece.global_position - half, piece.global_position + half])
	bones.append([bones[1][1], p.limbs.palm.global_position])
	var eyes: Vector3 = p.camera.global_position
	var muzzle: Vector3 = p.flash_mesh.global_position
	var near := func(from: Vector3, to: Vector3) -> float:
		return bones.map(func(b): return Geometry3D.get_closest_points_between_segments(from, to, b[0], b[1])).map(func(q): return q[0].distance_to(q[1])).min()
	return [minf(near.call(p.gun.global_position, muzzle), near.call(muzzle, muzzle + (eyes + p.aim_way() * 8 - muzzle).normalized())), near.call(eyes + p.aim_way() * 0.25, eyes + p.aim_way() * 1.3)]

# The left hand holds a post and the player looks all round: neither the gun nor the shot nor the crosshair ever goes through the left arm.
func over_the_arm() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	await hang(a)
	var c = a.crane
	var mine: Dictionary = c.chains.filter(func(x): return x.yours)[0]
	var spots: Array = c.posts.filter(func(q): return absf((q - c.middle).dot(mine.way)) < 8)
	var down := atan2(-mine.way.x, -mine.way.z)
	p.position = a.level.position + spots[0] - Vector3.UP * 1.12 - mine.way * 0.6
	p.rotation.y = down
	c.gives(c.chains.find(mine))
	await frames(5)
	a.lean.take(a.lean.may_grab())
	await frames(140)
	c.set_physics_process(false) # the corner stays down
	var tight := []
	var lifted := 0.0
	var jumps := 0.0
	var back := []
	for id: String in ["pistol", "revolver", "sawed_off"]:
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		await frames(60)
		var hip: Vector3 = p.gun.position
		for deg in range(0, 721, 20): # twice round, to the left, and no slower than a player turns
			for i in 14:
				a.lean.clutch = null
				a.lean.far = 30.0
				p.rotation.y = down + deg_to_rad(deg + 20 * smoothstep(0, 8, i))
				var was: Vector3 = p.gun.position
				await physics_frame
				jumps = maxf(jumps, p.gun.position.distance_to(was))
			await process_frame
			var off := off_left_arm(p)
			lifted = maxf(lifted, p.limbs.lifts)
			if off.min() < 0.08 or a.lean.grip == null:
				tight.append([id, deg, off])
		for i in 60:
			a.lean.far = 30.0
			await physics_frame
		back.append(p.limbs.lifts < 0.01 and p.gun.position.distance_to(hip) < 0.04)
	check(tight.is_empty() and lifted > 0.1, "with the left hand on a post gun, shot and crosshair stay clear of the left arm, wherever the player looks, and the gun goes up over the arm (%.2f) %s" % [lifted, tight.slice(0, 5)])
	check(jumps < 0.04, "the gun never jumps on the way there (%.0f mm in a step)" % (jumps * 1000))
	check(back.all(func(b): return b), "and the gun is back at the hip when the arm is out of the way %s" % [back])
	a.free()

# While the player hangs there, a zombie sliding past may get hold of the player's leg.
func by_the_leg() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	await hang(a)
	var c = a.crane
	var mine: Dictionary = c.chains.filter(func(x): return x.yours)[0]
	var spots: Array = c.posts.filter(func(q): return absf((q - c.middle).dot(mine.way)) < 8)
	for at in a.map: # or a pile of girders gets the zombie off
		if a.map[at] == "c":
			a.map[at] = "."
	for b in c.pipes:
		b.queue_free()
	var ends := []
	for tries in 12:
		clear(a)
		mine.state = "holds"
		mine.left = 1.0
		c.falling = {}
		c.crooked = Vector3.ZERO
		a.lean.reset()
		var post: Vector3 = spots[tries % spots.size()]
		p.position = a.level.position + post - Vector3.UP * 1.12 + mine.way * 0.5
		p.velocity = Vector3.ZERO
		c.gives(c.chains.find(mine))
		await frames(90)
		for k in 6:
			zombie_at(a, "walker", p.position - mine.way * (3 + k * 0.8) + mine.way.cross(Vector3.UP) * (k % 3 * 0.7 - 0.7))
		for i in 120:
			await physics_frame
			if a.lean.clutch:
				break
		var zombie = a.lean.clutch
		if not zombie:
			continue
		var how: String = ["shot", "kicked", "nothing"][ends.size()]
		await frames(40)
		var near: bool = is_instance_valid(zombie) and zombie.position.distance_to(p.position) < 2.4
		if how == "shot":
			zombie.hurt(5)
		elif how == "kicked":
			p.rotation.y = atan2(mine.way.x, mine.way.z) # looking the other way
			p.blows.melee()
		var holds := true
		for i in 40 if how != "nothing" else 170:
			await physics_frame
			holds = holds and a.lean.grip != null
		ends.append([how, near, a.lean.clutch != zombie, holds])
		if ends.size() == 3:
			break
	check(ends.size() == 3 and ends.all(func(e): return e[1] and e[2]) and ends[0][3] and ends[1][3], "a zombie gets hold of the player's leg, and a shot or a kick gets the zombie off (how, near the player, off, and the player still holds on: %s)" % [ends])
	check(ends.size() == 3 and not ends[2][3], "if the player does neither the zombie pulls the player off the post")
	a.free()

func wrong_side() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	await hang(a)
	var c = a.crane
	var mine: Dictionary = c.chains.filter(func(x): return x.yours)[0]
	var worst := 100
	var sat := 0
	for tries in 6: # wherever the player is, and with some zombies coming down on the player
		mine.state = "holds"
		mine.left = 1.0
		c.falling = {}
		c.crooked = Vector3.ZERO
		a.lean.reset()
		if p.edge.how:
			p.edge.ends()
		clear(a)
		p.health = 100
		p.safe = 0
		p.position = c.middle + a.level.position + mine.way * (tries * 3 - 6) + mine.way.cross(Vector3.UP) * (tries % 3 * 5 - 5)
		p.velocity = Vector3.ZERO
		for k in 8:
			zombie_at(a, "walker", p.position - mine.way * (3 + k / 4 * 2) + mine.way.cross(Vector3.UP) * (k % 4 * 1.6 - 2.4))
		c.gives(c.chains.find(mine))
		var fastest := 0.0
		for i in 60 * 8:
			await physics_frame
			fastest = maxf(fastest, p.velocity.length())
			sat = maxi(sat, int(a.lean.grip != null and a.lean.hung > 0.9))
			if p.edge.how: # with nothing to hold on to the player goes over the edge, and hangs there (edge.gd)
				break
		worst = mini(worst, p.health)
		if p.position.y < a.level.position.y - 1 or not a.is_roof(p.position):
			worst = -1
	check(worst > 20, "on the wrong side the player slides, but the slide never kills the player or throws the player off (%d health left at worst)" % worst)
	check(sat == 1, "and catch hold of something on the way")
	a.free()

# F has to hold, whatever else you're pressing.
func hold_tight() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	await hang(a)
	var c = a.crane
	var mine: Dictionary = c.chains.filter(func(x): return x.yours)[0]
	var near: Array = c.posts.filter(func(q): return ((q - mine.at) * Vector3(1, 0, 1)).length() < 11)
	check(near.size() >= 2 and c.chains.filter(func(x): return x.yours).all(func(x): return c.posts.any(func(q): return ((q - x.at) * Vector3(1, 0, 1)).length() < 11)), "there are posts right by both of your chains (%d)" % near.size())
	var cones: Array = c.pipes.filter(func(b): return b.has_meta("small"))
	var stood: Vector3 = cones[0].position
	p.position = a.level.position + near[0] - Vector3.UP * 1.12 - mine.way * 1.6
	p.rotation.y = atan2(-mine.way.x, -mine.way.z) # looking down the slope, and running on
	Input.action_press("forward")
	c.gives(c.chains.find(mine))
	await frames(6)
	Input.action_press("use") # a little too early, as you would
	await frames(3)
	Input.action_release("use")
	for i in 40:
		if a.lean.grip != null:
			break
		await physics_frame
	check(a.lean.grip != null, "the player runs up to a post while the chain groans and takes hold of the post")
	var held := true
	for i in 60 * 5:
		await physics_frame
		held = held and a.lean.grip != null
		if i in [30, 90, 150]: # and in your fright you hit F again
			Input.action_press("use")
		elif i in [33, 93, 153]:
			Input.action_release("use")
	check(held and a.lean.far > 25, "the grip holds the whole time, with W down and F pressed again and again")
	check(((p.position - a.level.position - near[0]) * Vector3(1, 0, 1)).length() < 1.1 and p.head.rotation.x < -0.03, "with the player's arm round the post, looking down the slope")
	check(cones.any(func(b): return not is_instance_valid(b) or b.position.distance_to(stood) > 3), "what nobody tied down slides away")
	Input.action_release("forward")
	await frames(2)
	Input.action_press("jump")
	await frames(3)
	check(a.lean.grip == null, "jump lets go")
	Input.action_release("jump")
	c.falling = {}
	await frames(60 * 6)
	# The railing in your hand breaks
	var i: int = c.rails.find(c.rails.filter(func(r): return not r.gone and r.out.dot(mine.way) < 0)[8])
	p.position = a.level.position + c.rails[i].at - c.rails[i].out * 0.5 - Vector3.UP * 0.5
	p.velocity = Vector3.ZERO
	a.lean.take(a.level.position + c.rails[i].at + Vector3.UP * 1.1)
	a.lean.far = 30.0
	c.burst(i)
	check(a.lean.grip != null and absf((a.lean.grip - a.level.position - c.rails[i].at).dot(c.rails[i].along)) > 0.95, "a railing that breaks in the player's hand leaves the player with the post beside the railing")
	a.lean.drop_hold()
	# The dead one lets go of you
	a.lean.reset()
	mine = c.chains.filter(func(x): return x.yours)[1]
	near = c.posts.filter(func(q): return ((q - mine.at) * Vector3(1, 0, 1)).length() < 11)
	p.position = a.level.position + near[0] - Vector3.UP * 1.12 + mine.way * 0.5
	p.velocity = Vector3.ZERO
	c.gives(c.chains.find(mine))
	await frames(5)
	a.lean.take(a.lean.may_grab())
	await frames(100)
	var zombie = zombie_at(a, "walker", p.position + mine.way)
	a.lean.start(zombie)
	a.lean.has_your_leg(zombie)
	await frames(10)
	check(a.lean.clutch == zombie and p.grabs.tag().contains("leg"), "a zombie has the player's leg, and the tag says so")
	zombie.hurt(1000)
	await frames(2)
	check(a.lean.clutch == null and not p.grabs.tag().contains("leg") and a.lean.grip != null, "shoot the zombie dead and the zombie is off the leg at once")
	check(a.lean.last_grip == zombie and zombie.parts, "though the zombie's hands hang on for a moment")
	await frames(50)
	check(a.lean.last_grip == null, "and then the zombie is gone")
	a.free()

# How zombies get to a floor with nothing around the floor.
func down_the_chains() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	await hang(a)
	var c = a.crane
	var mine: Dictionary = c.chains.filter(func(x): return x.yours)[0]
	var hard: Dictionary = c.chains.filter(func(x): return not x.yours)[0]
	p.position = c.middle + a.level.position
	# Any part of a chain can be hit
	p.loadout.equip(0)
	await frames(60)
	for far in [3.0, 12.0, 20.0]:
		var before: float = mine.left
		p.loadout.fill(p.weapon())
		p.velocity = Vector3.ZERO
		await frames(25)
		aim(p, a.level.position + mine.at + mine.line.normalized() * far)
		p.shots.shoot(p.weapon())
		await frames(2)
		check(mine.left < before, "your chain can be hit %d m up" % far)
	mine.left = 1.0
	# Down a chain
	var e = zombie_at(a, "walker", p.position)
	c.comes_down(e, c.chains.find(hard))
	var high: float = e.position.y
	await frames(120)
	check(e.position.y < high - 3 and e.position.y > a.level.position.y + 3 and e.rising > 0 and not e.parts, "a zombie comes down a chain, hand over hand")
	await frames(60 * 6)
	check(e.rope.is_empty() and e.rising <= 0 and e.position.y < a.level.position.y + 0.5 and e.health > 0, "and jumps off at the foot of the chain")
	e.free()
	e = zombie_at(a, "runner", p.position)
	c.comes_down(e, c.chains.find(hard))
	await frames(60)
	e.hurt(1000)
	await frames(60)
	check(is_instance_valid(e) and e.parts and e.health <= 0, "shot, the zombie falls off")
	var other = zombie_at(a, "walker", p.position)
	c.comes_down(other, c.chains.find(mine))
	await frames(40)
	c.gives(c.chains.find(mine))
	await frames(75)
	check(other.rope.is_empty() and other.parts, "and when the chain goes, a zombie on the chain goes too")
	await frames(60 * 11)
	clear(a)
	var high_up = zombie_at(a, "walker", p.position)
	c.let_fall(high_up)
	check(high_up.parts and high_up.parts[0].position.y > a.level.position.y + 15, "some are dropped from the arm")
	for i in 60 * 25:
		await physics_frame
		if not is_instance_valid(high_up) or not high_up.parts:
			break
	check(is_instance_valid(high_up) and high_up.health > 0 and high_up.position.y < a.level.position.y + 1 and not high_up.parts, "and get up again")
	# Every zombie that comes from now on uses the new ways
	clear(a)
	var ways := {}
	for n in 80:
		a.spawn_enemy()
		var one = get_nodes_in_group("enemies")[-1]
		ways["rope" if one.rope else "arm" if one.parts else "edge" if one.vaults else "hatch"] = true
		one.free()
	check(ways.size() == 3 and not ways.has("edge"), "down a chain, from the arm, or up through a hatch, and never out of thin air %s" % [ways.keys()])
	a.free()

# Everybody's dead, in the middle of something.
func and_home() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	await hang(a)
	var c = a.crane
	var mine: Dictionary = c.chains.filter(func(x): return x.yours)[0]
	var mid: Vector3 = c.middle + a.level.position
	p.position = mid - mine.way * 4
	for k in 6:
		zombie_at(a, "walker", mid + mine.way * (9 + k % 2) + mine.way.cross(Vector3.UP) * (k - 2.5))
	a.alive = 6
	a.timer = 0
	var cash: int = a.cash
	c.gives(c.chains.find(mine))
	var said := ""
	var paid_early := 0 # a crate that slides along may kill a zombie
	for i in 60 * 14:
		await physics_frame
		if c.falling and c.falling.t > 4.0: # every zombie that held on
			for e in get_nodes_in_group("enemies"):
				if e.health > 0 and e.position.y > a.level.position.y - 2:
					a.slay(e)
		if c.falling and c.falling.t < minf(c.falling.ends, 4.0): # zombies that held on are paid for above
			paid_early = maxi(paid_early, a.cash - cash)
		if a.hud.banner.contains("WENT DOWN"):
			said = a.hud.banner
		if c.mood == "comes":
			break
	check(c.mood == "comes" and c.falling.is_empty() and said != "" and not a.next, "when all the zombies go down at once the floor is brought up first, and the banner says how many (%s)" % said)
	var paid: int = a.cash + p.edge.owed - cash # the player may hang at the edge too, and then the money waits for the player
	check(paid_early * 2 < paid, "the player is paid when the fall is over ($%d of $%d before that)" % [paid_early, paid])
	# Too late to shoot anything now
	mine = c.chains.filter(func(x): return x.yours)[1]
	mine.left = 0.05
	c.strain(c.chains.find(mine), 1.0, a.level.position + mine.at)
	check(mine.state == "holds" and a.is_cleared(), "on the way home the other chain holds, and the fight is over")
	var box: Array = get_nodes_in_group("shops").filter(func(s): return s.kind == "box")
	check(box.all(func(s): return s.blocked() != ""), "so the mystery box stays shut")
	var jumped := 0.0
	for i in 60 * 8:
		await physics_frame
		jumped = maxf(jumped, rad_to_deg(a.lean.tip.distance_to(a.lean.tip_was)))
		if c.mood == "lands":
			break
	check(c.mood == "lands" and jumped < 3 and a.mast.winch != null and a.mast.winch.links == c.links, "the floor lands, nothing jumps, and the winch has the chains")
	await winched_away(a)
	check(await gone_with_the_crane(a), "and the crane goes down again with everything on the hook, once a floor needs the room")
	a.free()
	# A chain that groans as the last one dies, and you dying on the way home
	a = await new_game()
	await hang(a)
	c = a.crane
	mine = c.chains.filter(func(x): return x.yours)[0]
	c.gives(c.chains.find(mine))
	a.alive = 0
	a.timer = 0
	await frames(90)
	check(c.mood == "comes" and c.falling.is_empty() and mine.state == "holds", "a chain that was about to go holds after all")
	var score: int = a.score
	a.player.god = false
	a.player.safe = 0
	a.player.health = 1
	a.player.hurt(50, a.player.position + Vector3.RIGHT)
	await frames(60 * 12)
	check(a.over and a.next == null and a.score == score, "and if you die on the way home nobody clears the floor for you")
	a.free()
	# The floor before the crane floor
	a = await new_game()
	a.go_to_floor(6)
	await frames(30)
	check(is_instance_valid(a.mast) and a.mast.number == 7, "the crane waits beside the tower one floor before")
	a.to_spawn = 0
	a.goal = null
	a.slay_all()
	await frames(60 * 8) # until the crane is up
	if not a.next:
		a.floor_cleared()
	await frames(60 * 3)
	c = a.next.get_node("crane")
	var off := 0.0
	var seen := 0
	for i in 60 * 7:
		await physics_frame
		if c.rigging.visible:
			seen += 1
			off = maxf(off, (c.rigging.global_position + c.middle + Vector3.UP * c.HOOK).distance_to(a.mast.ring()))
	check(seen > 60 and off < 0.4 and c.rigging.position == Vector3.ZERO and a.mast.aside == 0, "and the hook comes over to the next floor on the cable of the crane (%d steps, %.2f m off)" % [seen, off])
	a.free()

# What the crane does with the chains, from the blow with which the floor lands (winch.gd). One chain broke in the fight.
func winched_away(a) -> void:
	var m = a.mast
	var w = m.winch
	var p = a.player
	var loose := 0.0 # metres between the end of the cable and the block
	var over := 0.0 # how much higher than allowed the hook was, seen from the arm
	var fastest := 0.0 # metres that a piece of a chain moved in one step
	var stretched := 1.0
	var drags := 0
	var nearest := INF # to the player, who stands in the middle of the floor
	var inside := 0 # steps in which something of the load was in the next floor or over the stairs
	var opened := []
	var cleared_at := 0.0
	var l = w.links
	stand_at(a, p, a.crane.middle + a.level.position + Vector3(3, 0, 2))
	var foot: Vector3 = p.position
	for i in 60 * 45:
		if cleared_at == 0 or w.t < cleared_at + 2:
			await physics_frame
		else: # the rest of the game needn't wait along
			w.step()
		if w.still:
			break
		var top: Vector3 = m.arm.transform * Vector3(0, 0, -m.reach)
		w.show_at(1.0)
		loose = maxf(loose, (m.arm.transform * m.cable.transform * Vector3.DOWN).distance_to(w.carrier.transform * Vector3(0, m.BLOCK, 0)))
		over = maxf(over, w.hook.y - (top.y - 4.0))
		opened.append(l.chains.filter(func(x): return x.free).size())
		var area := Rect2(a.Floors.area(a.tower_seed, 8).grow(-1))
		for x in l.chains:
			drags += int(x.free and l.at[l.foot(x)].y < w.ground + 0.3)
			for k in range(x.first, l.foot(x) + 1):
				var at: Vector3 = l.at[k]
				fastest = maxf(fastest, at.distance_to(l.was[k]))
				if k > x.first and x.free:
					stretched = maxf(stretched, at.distance_to(l.at[k - 1]) / x.piece)
				if at.y < foot.y + 1.8 and at.y > foot.y + 0.6 and x.free and w.t > x.opens + 0.3:
					nearest = minf(nearest, Vector2(at.x - p.position.x, at.z - p.position.z).length())
				if a.next and area.has_point(Vector2(at.x, at.z) / a.CELL):
					inside += 1
		if a.next and cleared_at == 0:
			cleared_at = w.t
	check(opened[0] == 1 and opened.has(2) and opened.has(3) and opened[-1] == 4, "the shackles burst open one after the other")
	check(loose < 0.02 and over <= 0, "the hook always hangs on the cable, and well under the arm (%.3f m apart, %.1f m)" % [loose, -over])
	check(fastest < 0.65 and stretched < 1.9, "no piece of a chain jumps further than a link in a step (%.2f m), and none is torn long (%.2f)" % [fastest, stretched])
	check(drags > 60 and nearest > 0.5, "the ends drag over the floor (%d steps), and round the player (%.1f m)" % [drags, nearest])
	check(cleared_at > 0 and cleared_at < 14 and inside == 0, "the next floor comes once there's room (%.1f s), and no chain is ever in the next floor (%d)" % [cleared_at, inside])
	check(w.still and not w.is_physics_processing() and not w.is_processing(), "after %.0f seconds nothing is worked out any more" % w.t)
	var places := func() -> Array:
		return l.chains.map(func(x): return x.mesh.multimesh.get_instance_transform(9)) + [m.global_transform, m.arm.global_transform, m.cable.global_transform, m.drum.global_transform, w.carrier.global_transform, w.lamp.global_transform]
	var were: Array = places.call()
	await frames(90)
	check(places.call() == were and w.is_visible_in_tree(), "and the load hangs there and doesn't move by a hair")
	var beside: float = m.gap(m.ground(a.tower_seed, 8), w.hook - a.city.middle)
	check(beside > 6 and beside < 40, "beside the tower, where the player sees the load (%.0f m)" % beside)

# Chains that broke in the fight hang from the hook, and the rest lies on the floor in loops (links.gd). Links went through links, and piled up in one spot (the user, 2026-12-29).
func in_loops() -> void:
	var a: Node3D = await new_game()
	await hang(a)
	var c = a.crane
	var l = c.links
	var p = a.player
	p.god = true
	stand_at(a, p, c.middle + a.level.position + Vector3(10, 0, 9))
	c.leans = [Vector3.RIGHT, 0.01]
	# Piles of girders where the chains come down: links lay a quarter of a metre deep in the piles (the user, 2026-12-29)
	var under: Vector2i = a.cell_of(c.middle)
	var piles := []
	for k in 25:
		var cell := under + Vector2i(k % 5 * 2 - 4 + k / 5 % 2, k / 5 * 2 - 4)
		if a.map.get(cell) == ".":
			a.map[cell] = "c"
			piles.append([a.cell_center(cell.x, cell.y) + Vector3.UP * 0.6, Vector3(2, 1.2, 2)])
	a.hard(a.level, piles)
	await frames(2)
	for x in c.chains:
		if x.yours:
			x.state = "gone"
			c.breaks_off(x)
	var secs := 0.0
	var deepest := [0.0]
	while not l.asleep and secs < 15:
		await physics_frame
		secs += 1 / 60.0
		if int(secs * 60) % 20 == 0:
			var now := sinks_in(a, l)
			if now[0] > deepest[0]:
				deepest = now
	check(l.asleep, "two broken chains lie still after %.1f seconds" % secs)
	var rests := sinks_in(a, l)
	var on_piles := Array(l.at).filter(func(at: Vector3) -> bool: return at.y > 1.3 and at.y < 1.6).size()
	check(piles.size() > 12 and on_piles > 2 and rests[0] < 0.05 and deepest[0] < 0.15, "the chains lie on the piles and never in the piles: %d links on top, %.0f cm deep at rest, %.0f cm on the way %s" % [on_piles, rests[0] * 100, deepest[0] * 100, deepest])
	var closest: Array = closest_links(l)
	check(closest[0] > 0.15, "no link lies in another link: the closest two are %.2f m apart %s" % closest)
	var lie: Array = Array(l.at).filter(func(at: Vector3) -> bool: return at.y < 1.6)
	var middle: Vector3 = lie.reduce(func(sum: Vector3, at: Vector3) -> Vector3: return sum + at, Vector3.ZERO) / lie.size()
	var wide: float = lie.map(func(at: Vector3) -> float: return (at - middle).length()).max()
	check(lie.size() > 12 and lie.all(func(at: Vector3) -> bool: return at.y > 0.1) and wide > 1.0, "%d links lie on the floor and on the piles, %.1f m around" % [lie.size(), wide])
	var were: PackedVector3Array = l.at.duplicate()
	await frames(120)
	check(l.asleep and l.at == were, "and the chains cost nothing while the chains lie there")
	var low: int = range(l.at.size()).filter(func(i: int) -> bool: return l.at[i].y > 1.0 and l.at[i].y < 2.0)[0]
	c.shot(null, l.at[low] + a.level.position + (l.at[low] + a.level.position - p.camera.global_position).normalized() * 3, 90)
	check(not l.asleep, "a shot wakes the chains")
	await frames(20)
	check(l.at[low].distance_to(were[low]) > 0.05, "and swings the links away (%.2f m)" % l.at[low].distance_to(were[low]))
	secs = 0
	while not l.asleep and secs < 15:
		await physics_frame
		secs += 1 / 60.0
	closest = closest_links(l)
	check(l.asleep and closest[0] > 0.15, "and the chains come to rest again after %.1f seconds (%.2f m) %s" % ([secs] + closest))
	# A post right where the chains hang: all links of a chain pass on one side, or the chain is threaded round the post and hangs there (the user, 2026-12-30)
	var foot: Vector2i = Vector2i(roundi(l.at[low].x), roundi(l.at[low].z))
	l.posts[foot] = l.ground + 3.8
	l.asleep = false
	l.alone = 0.0
	await frames(90)
	var split := 0
	for x in l.chains:
		var by: Array = range(x.first + 1, x.first + x.links + 1).map(func(i: int) -> Vector2: return Vector2(l.at[i].x - foot.x, l.at[i].z - foot.y) if l.at[i].y < l.ground + 3.6 and l.at[i].y > l.ground + 0.6 else Vector2.INF).filter(func(v: Vector2) -> bool: return v != Vector2.INF and v.length() < 0.55)
		for i in by.size():
			for j in i:
				split += int(by[i].normalized().dot(by[j].normalized()) < -0.5)
	check(split == 0, "a chain passes a post on one side (%d pairs of links on both)" % split)
	a.free()

# How deep the chains lie in what stands on the floor: [metres, where]. Every link is looked at in 45 places.
func sinks_in(a, l) -> Array:
	var space: PhysicsDirectSpaceState3D = a.get_world_3d().direct_space_state
	var asks := PhysicsPointQueryParameters3D.new()
	asks.collision_mask = a.SOLID
	var worst := [0.0, Vector3.ZERO]
	for x in l.chains:
		var side: Vector3 = x.side.rotated(Vector3.UP, l.turn)
		for i in x.links if x.free else 0:
			var from: Vector3 = l.at[x.first + i]
			var way: Vector3 = from.direction_to(l.at[x.first + i + 1])
			side = side - way * side.dot(way)
			side = side.normalized() if side.length() > 0.1 else way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
			if from.y > 4.5:
				continue
			var up := way.cross(side)
			var link := Transform3D(Basis(up, -side, way) if i % 2 else Basis(side, up, way), (from + l.at[x.first + i + 1]) / 2 + a.level.position) # as show_at in links.gd draws the link
			for k in 45:
				asks.position = link * (Vector3(k % 3 - 1, k / 3 % 3 - 1, (k / 9 - 2) / 2.0) * Vector3(0.24, 0.07, 0.3))
				if asks.position.y < a.level.position.y + 0.02:
					continue
				for hit: Dictionary in space.intersect_point(asks, 4):
					var on: Node3D = hit.collider.shape_owner_get_owner(hit.collider.shape_find_owner(hit.shape))
					if on.shape is BoxShape3D and on.global_basis.y.y > 0.95: # not the chains that still hold
						var in_box: Vector3 = on.shape.size / 2 - (on.global_transform.affine_inverse() * asks.position).abs()
						var deep: float = in_box[in_box.min_axis_index()]
						if deep > worst[0]:
							worst = [deep, asks.position - a.level.position, on.shape.size, on.global_position - a.level.position]
	return worst

# The two links that lie closest to each other, but for neighbours: [how far apart, which].
func closest_links(l) -> Array:
	var all := []
	for x in l.chains:
		for i in range(x.first, l.foot(x)):
			all.append([(l.at[i] + l.at[i + 1]) / 2, i])
	var best := [INF, []]
	for i in all.size():
		for j in range(i + 2, all.size()):
			var far: float = all[i][0].distance_to(all[j][0])
			if far < best[0] and all[j][1] - all[i][1] > 1:
				best = [far, [all[i][1], all[j][1]]]
	return best

func gone_with_the_crane(a) -> bool:
	var m = a.mast
	var w = m.winch
	var lasts: int = range(8, 11).filter(func(n): return a.Mast.still_up(a.tower_seed, n) == 7).size()
	for n in range(8, 8 + lasts):
		a.wave = n
		a.Mast.looks_ahead(a)
		await frames(20)
		check(a.mast == m and not m.goes and w.visible, "on floor %d the crane and the chains are still there" % n)
	a.wave = 8 + lasts
	a.Mast.looks_ahead(a)
	await frames(60 * 9)
	return not is_instance_valid(m) and not is_instance_valid(w)

# Which side the crane stands on. Every floor reaches out to another side, and the mast went right through some floors (2026-12-29).
func crane_has_room(a) -> void:
	var Mast = a.Mast
	var F = a.Floors
	var bad := []
	var seen := 0
	for tower in range(1, 60):
		for n in range(7, 20):
			if F.plan_of(tower, n) == "crane":
				seen += 1
				var p: Dictionary = Mast.plan(tower, n)
				var load_at: Vector3 = p.at + (-p.at).rotated(Vector3.UP, p.turn)
				if Mast.gap(Mast.ground(tower, n), p.at) < 2 or Mast.grounds(tower, n + 1).any(func(r): return Mast.gap(r, p.at) < 2 or Mast.gap(r, load_at) < 7):
					bad.append([tower, n])
	check(bad.size() * 25 < seen, "mast and chains are clear of the floors around, whichever floor the player takes (%d of %d are not) %s" % [bad.size(), seen, bad.slice(0, 4)])

# The dead keep the floor leaning, without a corner that goes down. An enemy wedged between the railing and the block of a chain stayed there for good, and a brute held on to the
# floor for as long, so the fight never ended (one run in thirty, 2026-12-29).
func weighed_down() -> void:
	var a: Node3D = await new_game()
	a.tower_seed = 31
	var p = a.player
	p.god = true
	await hang(a)
	a.crane.leans = [Vector3(1, 0, 1), 14.5]
	var up: Vector3 = a.cell_center(4, 4) + Vector3.UP * (a.level.position.y + 0.05)
	p.position = up
	var wedged = zombie_at(a, "spitter", Vector3(35.5, 0, 32.4))
	var brute = zombie_at(a, "brute", Vector3(29.0, 0, 28.0))
	var from: Vector3 = brute.position
	var steep := 0.0
	var out := 0.0
	var walked := 0.0
	for i in 60 * 24:
		p.position = up
		p.velocity = Vector3.ZERO
		await physics_frame
		steep = maxf(steep, a.lean.far)
		if is_instance_valid(wedged): # now and then an enemy goes over the edge, and that is out of the corner, too
			out = maxf(out, wedged.position.distance_to(Vector3(35.5, a.level.position.y, 32.4)))
		if is_instance_valid(brute):
			walked = maxf(walked, brute.position.distance_to(from))
	check(steep > 13 and out > 3 and walked > 3, "on a floor that only leans, every enemy comes: out of the corner (%.1f m), and the brute too (%.1f m), at %.1f degrees" % [out, walked, steep])
	a.free()

func in_mid_reload() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	await hang(a)
	var c = a.crane
	var mine: Array = c.chains.filter(func(x): return x.yours)
	var mid: Vector3 = c.middle + a.level.position
	p.position = mid
	for k in 6:
		zombie_at(a, ["walker", "brute", "spitter", "floater", "gargoyle", "crow"][k], mid + mine[0].way * (3 + k) + Vector3(k % 3, 0, 0))
	var cold = zombie_at(a, "walker", mid + mine[0].way * 2)
	cold.chill(2.0, 0, 50)
	a.hatch(cold) # a parasite
	c.gives(c.chains.find(mine[0]))
	await frames(70)
	a.power_up("nuke")
	await frames(60 * 3)
	c.gives(c.chains.find(mine[1])) # while the other one is still down
	await frames(60 * 14)
	check(c.falling.is_empty() and a.lean.far < 20 and p.fall.how == "", "a KABOOM, a parasite, ice and both chains at once, and the floor comes to rest (%.1f degrees)" % a.lean.far)
	check(a.is_roof(p.position) and absf(p.position.y - a.level.position.y) < 0.3, "with the player on the floor")
	for id in ["mech"]: # the iron coffin
		p.kit.add(id)
	a.lean.to(Vector3.RIGHT, 24, 13.0)
	c.leans = [Vector3.RIGHT, 24]
	await frames(60 * 3)
	stand_at(a, p, mid) # you may hang from the edge by now
	p.health = 1
	p.god = false
	p.safe = 0
	p.hurt(50, p.position + Vector3.RIGHT)
	await frames(5)
	check(p.last.how == "drags" and p.last.goal.what == "edge", "zombies kill the player on the crane floor as well, and drag the player to the edge")
	p.last.stops()
	p.health = 0
	a.game_over()
	await frames(60 * 4)
	check(a.lean.shows == 0 and a.city.outside.is_equal_approx(Transform3D.IDENTITY), "and from your grave the city stands straight")
	a.free()
	await frames(2)
	check(PhysicsServer3D.area_get_param(root.world_3d.space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR).is_equal_approx(Vector3.DOWN), "the next game falls straight down")
	# A friend who comes later sees the floor as the floor is.
	a = await new_game()
	await hang(a)
	c = a.crane
	c.snap(c.chains.find(c.chains.filter(func(x): return x.yours)[0]))
	c.burst(4)
	c.burst(9)
	await frames(60)
	var told: Array = c.about()
	var bytes := var_to_bytes(told)
	a.go_to_floor(7)
	a.crane.catch_up(bytes_to_var(bytes))
	check(a.crane.about().slice(2) == told.slice(2) and a.crane.mood == "hangs", "what a friend is told about the crane is all there is to know")
	a.crane.catch_up([1, 2])
	a.crane.catch_up([2, NAN, [1, 2, "x", 4], 9, 0.0, Vector3.INF, ["a", -4, 900], Vector3.ZERO])
	await frames(30)
	check(a.lean.tip.is_finite(), "and nonsense does nothing")
	a.free()
