extends "res://test/test_fps.gd"
# "ride": the player on a brute's back (ride.gd): getting on, the ears, the crowd, walls, the arm over the shoulder, the edge, and every way off.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_ride.gd -- ride    With the name of a function at the end, only that function.

const Ride := preload("res://game/ride.gd")
const KEYS := ["forward", "back", "left", "right", "shoot", "jump", "dodge", "use", "melee"]
const PARTS := ["gets_on", "ears", "crowd", "arm", "off_again", "at_the_edge", "last_moment", "around_a_hole", "hook_saves", "dead_brute", "in_the_middle", "real_floors", "walkways", "storm", "costs"]

func _initialize() -> void:
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else PARTS:
		await call(part)
		print("TIME ", part, " ", Time.get_ticks_msec() / 1000)
	await finish()

func tap(key: String, n := 2) -> void:
	Input.action_press(key)
	await frames(n)
	Input.action_release(key)

func let_all_go() -> void:
	for key: String in KEYS:
		Input.action_release(key)

# A bare floor with a brute right in front of the player, who sees the brute's back.
func before_a_brute(a, at := Vector3(18, 0, 22)):
	var p = a.player
	let_all_go()
	p.holds.drop("ride")
	stand_at(a, p, at)
	a.alive = 50
	p.fall.how = ""
	p.stamina = 1.0
	p.rotation.y = 0
	await frames(12)
	var b = dummy(a, p.position - p.basis.z * 1.7, "brute")
	b.health = 4000
	b.max_health = 4000
	b.rotation.y = 0
	b.speed = 1.35
	await physics_frame
	return b

func on(p) -> bool:
	return p.holds.has("ride")

# Up on the brute, and the climb is over.
func rides(a, at := Vector3(18, 0, 22)):
	var b = await before_a_brute(a, at)
	Ride.new(a.player, b)
	await frames(45)
	return b

# Waits until the player stands on both feet somewhere, and says whether that happened.
func stands(p, most := 400) -> bool:
	for i in most:
		await physics_frame
		if not on(p) and p.is_on_floor() and p.flight.how == "" and not p.fall.helpless():
			return true
	return false

func gets_on() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	var b = await before_a_brute(a)
	check(p.grabs.what == "ride" and "brute" in p.grabs.said()[0], "behind a brute the tag offers the brute's back")
	await tap("use")
	check(on(p) and b.clutch != null and b.rider != null, "F gets the player up")
	await frames(60)
	var eyes: Vector3 = p.camera.global_position
	check(on(p) and eyes.y - b.position.y > 1.6 and eyes.y - b.position.y < 3.1 and ((eyes - b.position) * Vector3(1, 0, 1)).length() < 1.1, "and there the player sits, %.1f m over the floor" % (eyes.y - b.position.y))
	check(b.velocity.length() > 2, "and the brute runs (%.1f m/s)" % b.velocity.length())
	check(p.one.alone() and p.limbs.on == "held", "one hand has the ear, and the other hand the gun")
	var before: int = p.weapon().ammo
	await tap("shoot", 3)
	check(p.weapon().ammo < before, "and the gun shoots")
	b = await before_a_brute(a)
	b.rotation.y = PI
	b.attack = 99
	await frames(3)
	check(p.grabs.what != "ride", "not from the front")
	b.winded = 2.0
	await frames(3)
	check(p.grabs.what == "ride", "unless the brute is down on a knee")
	# From above
	b = await before_a_brute(a)
	p.position = b.position + Vector3(0, 3.4, 0.4)
	p.velocity = Vector3.ZERO
	await frames(40)
	check(on(p), "a player who falls onto the shoulders holds on")
	a.free()

func ears() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	for key: String in ["left", "right"]:
		var b = await rides(a)
		var yaw: float = b.rotation.y
		Input.action_press(key)
		await frames(45)
		var turned := angle_difference(yaw, b.rotation.y) * (1 if key == "left" else -1)
		check(turned > 0.5, "%s turns the brute (%.2f)" % [key, turned])
		check(absf(angle_difference(p.rotation.y, b.rotation.y)) < 0.5, "and the player with the brute")
		let_all_go()
	var b = await rides(a)
	var slow: float = b.going.length()
	Input.action_press("forward")
	await frames(40)
	check(b.going.length() > slow + 1.5 and b.wild > 0.7, "W drives the brute on: %.1f to %.1f m/s, on the knuckles" % [slow, b.going.length()])
	let_all_go()
	b = await rides(a)
	await tap("melee")
	await frames(30)
	check(b.going.length() > PACE_OF.runs + 0.6, "and so does V (%.1f m/s)" % b.going.length())
	a.free()

const PACE_OF := Ride.PACE

func crowd() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	var b = await before_a_brute(a, Vector3(18, 0, 26))
	var all := []
	for k in 8:
		var e = dummy(a, p.position + Vector3((k % 3 - 1) * 0.6, 0, -6.0 - k), ["walker", "runner", "spitter"][k % 3])
		e.health = 200
		e.max_health = 200
		all.append(e)
	Ride.new(p, b)
	var least := 99.0
	for i in 200:
		await physics_frame
		if on(p):
			least = minf(least, b.going.length() if i > 60 else 99.0)
	var dead := all.filter(func(e: Variant) -> bool: return not is_instance_valid(e) or e.health <= 0).size()
	check(dead >= 5, "the brute tramples every enemy in the way: %d of 8" % dead)
	a.free()
	# A wall on a real floor
	a = await new_game()
	p = a.player
	a.go_to_floor(4)
	await frames(30)
	a.timer = INF
	p.god = true
	clear(a)
	a.alive = 50
	var walls: Array = a.map.keys().filter(func(c: Vector2i) -> bool:
		return a.map[c] == "#" and a.holes.may_fall(c) and [1, 2, 3].all(func(k: int) -> bool: return a.map.get(c + Vector2i(0, k), " ") == ".") and a.map.get(c + Vector2i(0, -1), " ") == ".")
	check(not walls.is_empty(), "there is a wall to break")
	if walls:
		var c: Vector2i = walls[0]
		b = await before_a_brute(a, a.cell_center(c.x, c.y + 3) + Vector3.UP * (a.floor_y(4) + 0.05))
		b.position = p.position - p.basis.z * 0.8
		Ride.new(p, b)
		Input.action_press("forward")
		await frames(80)
		let_all_go()
		check(a.map[c] == ".", "and runs through a wall, which leaves a real hole")
	a.free()

func arm() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	for ducks: bool in [true, false]:
		p.god = false
		var b = await rides(a)
		p.health = 100
		var r = p.holds.on.ride
		r.next_buck = 99.0
		r.next_fist = 0.0
		var grip := 0.0
		for i in 90:
			await physics_frame
			if not on(p):
				break
			r.veer_for = 1.0 # round and round, away from the edge
			r.veer = 1.0
			if r.fist > 0 and r.fist < 0.5:
				grip = r.grip
			if ducks and r.fist > Ride.FIST.comes - 0.3 and r.fist < Ride.FIST.comes - 0.2:
				Input.action_press("dodge")
			elif r.fist > Ride.FIST.comes:
				Input.action_release("dodge")
			if r.fist > Ride.FIST.comes + 0.05:
				break
		check(on(p) and (r.grip > grip if ducks else r.grip < grip - 0.2), "the fist %s (%.2f to %.2f)" % ["goes over a player who ducks" if ducks else "gets a player who doesn't", grip, r.grip])
		check(p.health == 100 if ducks else p.health < 100, "and that shows in the player's health (%d)" % p.health)
		let_all_go()
		check(b.health < b.max_health == ducks, "and the brute hits the brute's own skull")
	a.free()

func off_again() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	p.god = true
	var b = await rides(a)
	await tap("jump")
	check(not on(p) and b.clutch == null and b.rider == null, "SPACE jumps off")
	check(await stands(p), "and the player lands on both feet")
	check(not Ride.can(b), "the brute lets nobody up again at once")
	p.god = false
	b = await rides(a)
	p.holds.on.ride.loses(1.1)
	await physics_frame
	check(not on(p) and p.flight.how == "leaps", "no ear left, and the player flies")
	check(await stands(p) and p.health > 0, "and comes down alive")
	check(is_instance_valid(b) and b.clutch == null and b.health > 0, "and the brute is a brute again")
	await frames(120)
	check(p.collision_mask == p.MEETS and p.collision_layer == a.PLAYER, "the player is solid again")
	a.free()

# A place on this floor from which the way straight to an edge is free: [where, which way].
func way_out(a) -> Array:
	var p = a.player
	var ground: float = a.floor_y(a.wave)
	for c: Vector2i in a.map:
		for w: Vector2i in a.Floors.WAYS:
			if range(6).all(func(k: int) -> bool: return a.map.get(c - w * k, " ") == ".") and a.map.get(c + w, " ") == " ":
				var out := Vector3(w.x, 0, w.y)
				if p.edge.find(a.cell_center(c.x, c.y) + Vector3.UP * (ground + 0.05) + out * 0.4, out, 1.0):
					return [a.cell_center(c.x - w.x * 5, c.y - w.y * 5) + Vector3.UP * (ground + 0.05), out]
	return []

func floor_with_an_edge(n: int) -> Node3D:
	var a: Node3D = await new_game()
	a.go_to_floor(n)
	a.timer = INF
	await frames(20)
	clear(a)
	a.alive = 50
	return a

# The brute runs at an edge, with the player on the back, who drives the brute on.
func runs_at_the_edge(a):
	var p = a.player
	var there := way_out(a)
	check(not there.is_empty(), "there is an edge to run at")
	var b = await before_a_brute(a, there[0])
	p.rotation.y = atan2(-there[1].x, -there[1].z)
	b.rotation.y = p.rotation.y
	b.position = p.position + there[1] * 0.8
	Ride.new(p, b)
	p.holds.on.ride.next_fist = 99.0
	p.holds.on.ride.next_buck = 99.0
	Input.action_press("forward")
	return b

# While the brute hangs over the edge the player sits out over the parapet. Whatever ends the ride then: a hand on the stone, the fall, or both feet on the roof, and never down through nothing.
func last_moment() -> void:
	for what: String in ["dies", "vanishes", "freezes", "blown", "wave", "leg", "drop", "over", "floor"]:
		var a: Node3D = await floor_with_an_edge(2)
		var p = a.player
		p.god = what != "over"
		var b = await runs_at_the_edge(a)
		for i in 300:
			await physics_frame
			if on(p) and p.holds.on.ride.how == "tips" and p.holds.on.ride.t > 0.3:
				break
		let_all_go()
		check(on(p) and p.holds.on.ride.how == "tips", "%s: the brute hangs over the edge" % what)
		match what:
			"dies":
				b.health = 10
				b.hurt(500, true)
			"vanishes": b.queue_free()
			"freezes": b.frozen = 3.0
			"blown": a.blast(b.position, 4.0, 100000)
			"wave": p.fall.hit("down", p.basis.z)
			"leg": b.sever(2, Vector3.UP)
			"drop": p.holds.drop("ride")
			"over":
				p.health = 1
				p.hurt(50, b.position)
			"floor": a.go_to_floor(3)
		var lowest := 99.0
		var ends := ""
		for i in 700:
			await physics_frame
			lowest = minf(lowest, p.position.y - a.level.position.y)
			if p.edge.how or p.last.how:
				ends = "at the edge (%s%s)" % [p.edge.how, p.last.how]
			elif i > 30 and not on(p) and p.is_on_floor() and p.flight.how == "" and not p.fall.helpless():
				ends = "on both feet"
			if ends:
				break
		check(ends != "" and lowest > -1.5, "%s in the last moment: %s, never lower than %.1f m" % [what, ends, lowest])
		a.free()

# A tunnel of the worm lies in the way: a hole in the middle of the floor is no edge of the tower, and the brute goes around.
func around_a_hole() -> void:
	var a: Node3D = await floor_with_an_edge(2)
	var p = a.player
	p.god = true
	var room: Array = a.map.keys().filter(func(c: Vector2i) -> bool:
		return range(-2, 3).all(func(x: int) -> bool: return range(-3, 7).all(func(y: int) -> bool: return a.map.get(c + Vector2i(x, y), " ") == ".")))
	check(not room.is_empty(), "there is room for a tunnel")
	var c: Vector2i = room[0]
	a.Worm.Tunnel.mouth(a, a.cell_center(c.x, c.y) - Vector3(1, 0, 1))
	var b = await before_a_brute(a, a.cell_center(c.x, c.y + 5) + Vector3(-1, a.floor_y(2) + 0.05, 0))
	b.position = p.position - Vector3(0, 0, 0.8)
	Ride.new(p, b)
	p.holds.on.ride.next_fist = 99.0
	Input.action_press("forward")
	var near := 99.0
	for i in 150:
		await physics_frame
		if on(p):
			near = minf(near, p.holds.on.ride.ahead.far if p.holds.on.ride.ahead.what == "wall" else 99.0)
	let_all_go()
	check(near < 3.0 and p.edge.how == "" and p.last.how == "", "the brute runs up to a tunnel and never takes the player over the rim (%.1f m)" % near)
	a.free()

# Over the edge with the brute, and the zipline hook brings the player back up.
func hook_saves() -> void:
	var a: Node3D = await floor_with_an_edge(4)
	var p = a.player
	p.hook.has = true
	await runs_at_the_edge(a)
	for i in 300:
		await physics_frame
		if p.edge.how == "falls":
			break
	let_all_go()
	check(p.edge.how == "falls", "the player falls with the brute")
	for i in 300:
		if p.hook.mood == "opens":
			break
		await physics_frame
	await frames(12)
	await tap("use")
	check(p.hook.mood == "flies", "F shoots the hook")
	check(await stands(p, 600) and a.is_roof(p.position) and absf(p.position.y - a.level.position.y) < 0.5, "and the player stands on the roof again")
	a.free()

func at_the_edge() -> void:
	for when: String in ["early", "late", "never"]:
		var jumps := when != "never"
		var a: Node3D = await floor_with_an_edge(2 if jumps else 1)
		var p = a.player
		var b = await runs_at_the_edge(a)
		var said := ""
		for i in 240:
			await physics_frame
			if not on(p):
				break
			if "Jump" in p.holds.on.ride.says():
				said = p.holds.on.ride.says()
				if jumps and p.holds.on.ride.how == ("tips" if when == "late" else "rides"):
					Input.action_press("jump")
		let_all_go()
		check(said != "", "the tag says when to jump")
		if jumps:
			check(await stands(p), "a jump in time (%s) ends on both feet" % when)
			check(a.is_roof(p.position) and absf(p.position.y - a.floor_y(2)) < 0.5, "and on the roof")
			await frames(150)
			check(not is_instance_valid(b) or b.health <= 0 or b.position.y < a.floor_y(2) - 3, "and the brute runs on over the side")
		else:
			await frames(30)
			check(p.edge.how == "falls" or p.last.how != "", "too late: the player goes over with the brute")
		a.free()

func dead_brute() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	p.god = true
	var b = await rides(a)
	var there: Vector3 = b.position
	b.health = 40
	b.hurt(30, true)
	await frames(3)
	check(on(p) and p.holds.on.ride.how == "slides", "a brute shot dead slides on with the player")
	await frames(40)
	check(p.position.distance_to(there) > 1.5, "a good way (%.1f m)" % p.position.distance_to(there))
	check(await stands(p), "and then the player stands up")
	a.free()

func in_the_middle() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	p.god = true
	# The brute vanishes
	var b = await rides(a)
	b.remove_from_group("enemies")
	b.free()
	check(await stands(p), "the brute is gone, and the player stands")
	# The brute freezes, a friend's gravity gun, a parasite: whatever is stronger ends the ride
	b = await rides(a)
	b.frozen = 3.0
	await frames(3)
	check(not on(p) and b.clutch == null, "nobody rides ice")
	check(await stands(p), "and that ends well")
	b = await rides(a)
	p.flight.kept_out = 0.0
	p.flight.lifted(-1, p.position + Vector3.UP * 3)
	await frames(3)
	check(not on(p) and b.clutch == null, "a friend's gravity gun takes the player off")
	p.flight.dropped()
	check(await stands(p), "and that ends well, too")
	b = await rides(a)
	p.fall.hit("down", p.basis.z)
	await frames(3)
	check(not on(p) and b.clutch == null and p.collision_mask == p.MEETS, "a KABOOM throws the player off")
	p.fall.how = ""
	check(await stands(p), "and the player gets up")
	# Whatever another script asks of an enemy in a hold (`clutch`)
	b = await rides(a)
	var before: int = b.health
	b.clutch.smarts()
	check(on(p) and b.health < before and p.holds.on.ride.spur > 0, "fire under the feet hurts the brute and drives the brute on")
	var holds := []
	for name: String in ["throat", "hauler", "tread", "ride"]: # what other scripts call on any `clutch`
		var script: GDScript = load("res://game/%s.gd" % name)
		var can: Array = script.get_script_method_list().map(func(m: Dictionary) -> String: return m.name)
		if not ["step", "let_go", "smarts", "catches", "still"].all(func(m: String) -> bool: return m in can):
			holds.append(name)
	check(holds.is_empty(), "every hold on an enemy can do what other scripts ask %s" % [holds])
	# Dying
	p.god = false
	b = await rides(a)
	p.health = 1
	p.hurt(50, b.position)
	await frames(5)
	check(not on(p) and b.rider == null and (b.clutch == null or b.lugs == b.clutch) and p.collision_mask != 0, "a player who dies lets go, and the brute may drag the player away")
	a.free()
	# Another floor
	a = await new_game()
	p = a.player
	p.god = true
	a.timer = INF
	b = await rides(a, p.position)
	a.go_to_floor(3)
	await frames(20)
	check(not on(p) and p.collision_mask == p.MEETS, "another floor ends the ride")
	check(await stands(p), "and the player stands there")
	a.free()

# Nobody pulls at anything, on real floors: the ride always ends, and the player is somewhere on both feet or has gone over.
func real_floors() -> void:
	for n: int in [1, 3, 4, 7, 11]:
		var a: Node3D = await new_game()
		var p = a.player
		a.go_to_floor(n)
		await frames(40)
		a.timer = INF
		p.god = true
		clear(a)
		a.alive = 50
		if a.crane:
			for i in 1500:
				await physics_frame
				if a.lean.far < 1 and i > 60:
					break
		clear(a)
		a.alive = 50
		var b = dummy(a, p.position + Vector3.UP * 0.05, "brute")
		b.health = 100000
		b.max_health = 100000
		Ride.new(p, b)
		check(on(p), "floor %d: the player is up" % n)
		var steps := 0
		var far := 0.0
		var was: Vector3 = b.position
		while on(p) and steps < 60 * 50:
			await physics_frame
			steps += 1
			if is_instance_valid(b):
				far += b.position.distance_to(was)
				was = b.position
		check(not on(p) and steps > 60 * (8 if not a.crane else 2), "floor %d: the ride ends after %d s and %d m" % [n, steps / 60, far])
		check(far / maxf(steps / 60.0, 1) > 2.0, "floor %d: the brute never stands still (%.1f m/s)" % [n, far / (steps / 60.0)])
		var ends := false
		for i in 900:
			await physics_frame
			if p.edge.how or p.last.how or p.is_on_floor() and p.flight.how == "" and not p.fall.helpless():
				ends = true
				break
		check(ends, "floor %d: and the player is off" % n)
		a.free()

# Up on the walkways of a rig, and down below: the brute runs along the steel, and the ride ends there as well.
func walkways() -> void:
	for level: int in [1, -1]:
		var a: Node3D = await new_game()
		var p = a.player
		a.go_to_floor(3)
		await frames(40)
		a.timer = INF
		p.god = true
		clear(a)
		a.alive = 50
		var decks: Array = a.rig.rig.decks.keys().filter(func(c: Vector3i) -> bool: return c.y == level)
		var c: Vector3i = decks[decks.size() / 2]
		p.position = a.cell_center(c.x, c.z) + Vector3.UP * (a.floor_y(3) + level * a.Rig.HIGH + 0.1)
		await frames(20)
		var b = dummy(a, p.position, "brute")
		Ride.new(p, b)
		var steps := 0
		var far := 0.0
		var was: Vector3 = b.position
		var lowest := 99.0
		while on(p) and steps < 60 * 50:
			await physics_frame
			steps += 1
			if on(p) and is_instance_valid(b):
				far += b.position.distance_to(was)
				was = b.position
				lowest = minf(lowest, b.position.y - a.floor_y(3))
		check(not on(p) and steps > 60, "level %d: the ride ends after %d s and %d m, never lower than %.1f m" % [level, steps / 60, far, lowest])
		check(await stands(p, 900) or p.edge.how != "" or p.last.how != "", "level %d: and the player is off" % level)
		a.free()

# Many rides with random keys, and something random in the middle of each ride. Afterwards nobody holds anybody, and the player is somewhere the game knows.
func storm() -> void:
	var said := OS.get_environment("SEED")
	seed(int(said) if said else randi())
	var a: Node3D = await new_game()
	var p = a.player
	a.go_to_floor([1, 2, 3, 4, 6, 9].pick_random())
	await frames(40)
	var bad := []
	var how := {}
	for i in int(OS.get_environment("RIDES")) if OS.get_environment("RIDES") else 6:
		p.god = randf() < 0.6
		if not p.god:
			p.health = 100
		a.timer = INF
		let_all_go()
		for k in 900: # until the player is on both feet again
			await physics_frame
			if not a.over and not p.holds.now() and p.is_on_floor() and p.last.how == "" and p.edge.how == "" and a.next == null and not a.collapse:
				break
		if a.over or a.next or a.collapse or p.holds.now():
			a.free()
			a = await new_game()
			p = a.player
			a.go_to_floor([1, 2, 3, 4, 6, 9].pick_random())
			await frames(40)
			continue
		a.to_spawn = 5
		if not Ride.brings(p):
			continue
		await frames(3)
		await tap("use")
		if not on(p):
			continue
		var r = p.holds.on.ride
		var b = r.beast
		var what: String = ["nothing", "nothing", "edge", "tide", "bell", "nuke", "die", "freeze", "kill", "floor", "bomb", "leg", "topple", "throw", "parasite", "crush", "clear"].pick_random()
		var when := randi_range(10, 300)
		how[what] = how.get(what, 0) + 1
		for k in 1600:
			if k % 12 == 0:
				let_all_go()
				Input.action_press(["forward", "forward", "left", "right", "back", "dodge", "melee", "shoot", "jump" if randf() < 0.25 else "shoot"].pick_random())
			if k == when and is_instance_valid(b):
				match what:
					"edge": r.goes_mad()
					"tide", "bell", "nuke", "die", "topple", "throw", "clear": a.hud.console.run({nuke = "drop nuke"}.get(what, what))
					"freeze": b.chill(2.0, 0, 5)
					"kill": b.hurt(b.max_health * 3, true)
					"floor": a.go_to_floor(a.wave + 1)
					"bomb": a.explode(b.position, 4) if a.has_method("explode") else a.blast(b.position, 4.0, 300)
					"leg": b.sever(2, Vector3.UP)
					"parasite":
						a.spawn_enemy("host")
					"crush": b.queue_free()
			await physics_frame
			if not on(p):
				break
		let_all_go()
		if on(p):
			bad.append("%s: a ride without an end" % what)
		if is_instance_valid(b) and r.how != "alone" and (b.rider != null or b.clutch == r):
			bad.append("%s: the brute still has a rider" % what)
		if not on(p) and p.collision_mask == 0 and p.edge.how == "" and p.last.how == "" and not a.over:
			bad.append("%s: the player falls through everything" % what)
		await frames(120)
		if is_instance_valid(b) and b.clutch == r:
			bad.append("%s: the brute runs on for ever" % what)
	check(bad.is_empty(), "whatever happens in the middle of a ride, the ride ends well %s %s" % [bad, how])
	a.free()

# How long the scripts of the ride take, in a crowd.
func costs() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	p.god = true
	var b = await rides(a, Vector3(18, 0, 26))
	var r = p.holds.on.ride
	var all := []
	for i in 400:
		if i % 20 == 0:
			for k in 3:
				var e = dummy(a, b.position + b.basis * Vector3(k - 1.0, 0, -5), "walker")
				e.health = 100
				e.max_health = 100
		if not on(p):
			break
		r.veer_for = 1.0
		r.veer = 0.6
		r.t = minf(r.t, 5.0)
		p.set_physics_process(false)
		await physics_frame
		p.set_physics_process(true)
		var from := Time.get_ticks_usec()
		r.carries(1 / 60.0)
		all.append(Time.get_ticks_usec() - from)
		if not on(p):
			break
	all.sort()
	print("COSTS middle %.2f ms, 95%% %.2f ms, most %.2f ms, %d steps" % [all[all.size() / 2] / 1000.0, all[int(all.size() * 0.95)] / 1000.0, all[-1] / 1000.0, all.size()])
	check(all[all.size() / 2] < 1500, "the ride costs less than 1.5 ms a step")
	a.free()
