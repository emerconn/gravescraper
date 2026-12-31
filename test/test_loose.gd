extends "res://test/test_fps.gd"
# "sled": the player jumps onto a dead enemy and rides (sled.gd): getting on, blood and stone, steering, the ramp, enemies in the way, walls, the edge.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_loose.gd -- sled    With the name of a function at the end, only that function.

const KEYS := ["forward", "back", "left", "right", "shoot", "jump", "sprint", "use", "melee"]
const PARTS := {sled = ["gets_on", "never_by_accident", "blood_and_stone", "steers", "pins", "hits_the_wall", "over_the_edge", "down_the_stairs", "by_command", "keeps_the_floor"]}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for part: String in args.slice(1) if args.size() > 1 else PARTS[args[0]]:
		await call(part)
		print("TIME ", part, " ", Time.get_ticks_msec() / 1000)
	await finish()

func let_all_go() -> void:
	for key: String in KEYS:
		Input.action_release(key)

# A dead enemy that lies there, and has come to rest.
func lies(a, at: Vector3, kind := "walker"):
	var e = dummy(a, at, kind)
	e.limp()
	e.max_health = 100
	e.health = 100
	e.hurt(100)
	e.shove(Vector3(0, 0, -1.5))
	await frames(70)
	return e

# The player runs from there along -Z, jumps, and comes down on the body.
func jumps_on(a, from := Vector3(18, 0, 27), kind := "walker", far := 9.5):
	var p = a.player
	let_all_go()
	stand_at(a, p, from)
	a.alive = 50
	p.rotation.y = 0
	p.stamina = 1.0
	p.fall.how = ""
	var e = await lies(a, from - Vector3(0, 0, far), kind)
	Input.action_press("forward")
	Input.action_press("sprint")
	for i in 200:
		await physics_frame
		if (e.parts[0].position - p.position).length() < 5.6:
			break
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	for i in 70:
		await physics_frame
		if i % 6 == 0 and OS.get_environment("TELL"):
			print("  air %s %s to %s sprint %s" % [p.velocity, p.position, e.parts[0].position, p.sprinting])
		if p.sled.body:
			break
	return e

func gets_on() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	var e = await jumps_on(a)
	check(p.sled.body == e and p.holds.has("sled"), "a jump out of a run onto a body gets the player on the body")
	var from: Vector3 = p.position
	Input.action_release("sprint")
	var gap := 0.0
	var tail := 0.0
	var high := 0.0
	for i in 60:
		await physics_frame
		if i % 10 == 0 and OS.get_environment("TELL"):
			print("  go %.2f real %.2f wet %.2f feet %.2f y %.2f floor %s" % [p.sled.go.length(), (p.get_real_velocity() * Vector3(1, 0, 1)).length(), p.sled.wet, p.limbs.feet[0].at.y, p.position.y, p.is_on_floor()])
		if i > 25 and p.sled.body:
			var off: Vector3 = e.parts[0].position - p.position
			gap = maxf(gap, (off * Vector3(1, 0, 1)).length())
			high = maxf(high, off.y)
			tail = maxf(tail, (e.pieces[7].part.position - p.position).dot(p.sled.way) if e.pieces[7].has("part") else 0.0)
	check((p.position - from).length() > 4, "and the player slides on (%.1f m in a second)" % (p.position - from).length())
	check(gap < 0.35 and high < 0.4, "with the chest right under the boots (%.2f m off, %.2f m up)" % [gap, high])
	check(tail < 0.2, "and the legs behind (%.2f)" % tail)
	check(p.limbs.feet[0].at.y > p.position.y + 0.15, "both boots stand on the body")
	var before: int = p.weapon().ammo
	await click()
	check(p.weapon().ammo < before, "and the gun shoots")
	for i in 400:
		await physics_frame
		if not p.sled.body:
			break
	check(not p.sled.body and not p.holds.has("sled") and p.floor_snap_length < 0.2, "on dry stone the ride ends alone")
	check(e.parts[0].gravity_scale == 1 and e.parts[0].collision_mask != 0, "and the body is an ordinary body again")
	let_all_go()
	# SPACE
	e = await jumps_on(a)
	await frames(20)
	var fast: float = p.velocity.length()
	Input.action_press("jump")
	await frames(3)
	check(not p.sled.body and p.velocity.y > 4 and (p.velocity * Vector3(1, 0, 1)).length() > fast * 0.7, "SPACE jumps off, as fast as the sled was")
	let_all_go()
	a.free()

func never_by_accident() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	stand_at(a, p, Vector3(18, 0, 27))
	p.rotation.y = 0
	await lies(a, Vector3(18, 0, 22))
	Input.action_press("forward")
	Input.action_press("jump")
	await frames(90)
	check(not p.sled.body, "a jump without a run is only a jump")
	let_all_go()
	stand_at(a, p, Vector3(18, 0, 27))
	p.rotation.y = 0
	Input.action_press("forward")
	Input.action_press("sprint")
	await frames(80)
	check(not p.sled.body, "and a run over a body is only a run")
	let_all_go()
	a.free()

# On the sled, at that speed, along -Z.
func rides(a, fast := 8.0, from := Vector3(18, 0, 27), kind := "walker"):
	var p = a.player
	let_all_go()
	stand_at(a, p, from)
	a.alive = 50
	p.rotation.y = 0
	p.fall.how = ""
	var e = await lies(a, from - Vector3(0, 0, 0.6), kind)
	p.velocity = Vector3(0, 0, -fast / p.sled.KICK)
	p.sled.ran = fast / p.sled.KICK
	p.sled.arena = a
	p.sled.mounts(e)
	return e

# How many metres the sled goes in so many steps.
func goes_on(p, n: int) -> float:
	var from: Vector3 = p.position
	for i in n:
		await physics_frame
		if not p.sled.body:
			break
	return ((p.position - from) * Vector3(1, 0, 1)).length()

func blood_and_stone() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	await rides(a)
	var dry: float = await goes_on(p, 90)
	var slow: float = p.sled.go.length()
	p.holds.drop("sled")
	for z in range(4, 27):
		a.splat(Vector3(18 + sin(z) * 0.3, 0, z), Vector3.UP, 2.4, a.BLOOD)
	await rides(a)
	var red: float = await goes_on(p, 90)
	check(red > dry + 2 and p.sled.go.length() > slow + 3, "blood is slippery: %.1f m and still %.1f m/s, on dry stone %.1f m and %.1f m/s" % [red, p.sled.go.length(), dry, slow])
	p.holds.drop("sled")
	await rides(a)
	Input.action_press("back")
	var short: float = await goes_on(p, 90)
	check(short < dry - 2 and not p.sled.body, "S brakes, and the player steps off (%.1f m)" % short)
	let_all_go()
	# The trail
	a.pools.wet.clear()
	await rides(a, 9.0, Vector3(12, 0, 27))
	await goes_on(p, 60)
	check(a.pools.wet.size() > 12, "the sled leaves a red trail (%d places)" % a.pools.wet.size())
	a.free()

func steers() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	await rides(a)
	p.rotation.y = PI
	p.guns.assign([a.Guns.make("sawed_off", 0)])
	p.loadout.equip(0)
	p.drawn = 9.0
	p.cooldown = 0.0
	await frames(5)
	var slow: float = p.sled.go.length()
	await click()
	check(p.sled.go.length() > slow + 0.6, "a shot backwards pushes the sled on: %.1f to %.1f m/s" % [slow, p.sled.go.length()])
	for key: String in ["left", "right"]:
		await rides(a)
		Input.action_press(key)
		await goes_on(p, 40)
		var turned: float = p.sled.way.x * (-1 if key == "left" else 1)
		check(p.sled.body != null and turned > 0.45, "%s bends the way (%.2f)" % [key, turned])
		check(absf(angle_difference(p.rotation.y, 0)) < 0.01, "and the view stays where the player looks")
		let_all_go()
	a.free()

func pins() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	await rides(a, 9.0)
	var all := []
	for k in 5:
		var e = dummy(a, Vector3(17.4 + 0.6 * (k % 3), 0, 23.5 - k * 1.1), "walker")
		e.health = 400
		e.max_health = 400
		all.append(e)
	await goes_on(p, 50)
	var down := all.filter(func(e: Variant) -> bool: return not is_instance_valid(e) or e.parts or e.health <= 0).size()
	check(down >= 4 and p.sled.body != null, "the sled bowls enemies over, and goes on: %d of 5, still %.1f m/s" % [down, p.sled.go.length()])
	p.holds.drop("sled")
	await rides(a, 9.0)
	var b = dummy(a, Vector3(18, 0, 22), "brute")
	await goes_on(p, 60)
	check(not p.sled.body and b.health < 100000, "a brute is a wall")
	a.free()

func hits_the_wall() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	var e = await rides(a, 8.0, Vector3(18, 0, 8.5))
	var warned := false
	for i in 120:
		await physics_frame
		warned = warned or p.sled.body != null and "wall" in p.sled.says()
		if not p.sled.body:
			break
	check(warned, "the tag warns of the wall")
	check(not p.sled.body and p.position.z > 0.2 and p.velocity.z > -1, "the parapet ends the ride, and the player stays on the roof")
	check(e.parts and not p.edge.how, "nobody goes over a parapet by accident")
	await frames(90)
	check(p.is_on_floor() and not p.fall.helpless(), "and the player stands again")
	# Along a wall the body only scrapes
	await rides(a, 8.0, Vector3(18, 0, 5))
	p.sled.go = Vector3(7, 0, -2.5)
	var far: float = await goes_on(p, 80)
	check(far > 4, "at a flat angle the body scrapes along the wall (%.1f m)" % far)
	a.free()

# An edge of the tower with six metres of floor to get going: [where, which way, which floor]. From that floor on.
func edge_on(a, first: int) -> Array:
	for n in range(first, 13):
		if a.Floors.plan_of(a.tower_seed, n) == "arena":
			continue
		a.go_to_floor(n)
		await frames(20)
		a.timer = INF
		clear(a)
		if a.rig:
			continue
		for c: Vector2i in a.map:
			for way: Vector2i in a.Floors.WAYS:
				if a.map.get(c + way, " ") != " " or not [0, 1, 2, 3].all(func(k: int) -> bool: return a.map.get(c - way * k) == "."):
					continue
				var out := Vector3(way.x, 0, way.y)
				var e: Dictionary = a.player.edge.find(a.cell_center(c.x, c.y) + out * 0.5 + Vector3.UP * a.level.position.y, out)
				var here: Vector3 = a.cell_center(c.x, c.y) + Vector3.UP * (a.level.position.y + 0.5)
				if e and [-0.5, 0.0, 0.5].all(func(side: float) -> bool: return a.ray(here - out * 6 + out.cross(Vector3.UP) * side, here + out * 0.5 + out.cross(Vector3.UP) * side, a.WORLD | a.FENCE).is_empty()):
					return [a.cell_center(c.x, c.y) + Vector3.UP * (a.level.position.y + 0.02), out, n]
	return []

func over_the_edge() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	for first: int in [1, 2, 6, 7]: # a roof, windows, a rig, and what hangs from the crane
		await rides_over(a, p, first)
	let_all_go()
	a.free()

func rides_over(a, p, first: int) -> void:
	var found: Array = await edge_on(a, first)
	check(not found.is_empty(), "there is an edge")
	if found:
		a.alive = 50
		var out: Vector3 = found[1]
		var ride := func():
			let_all_go()
			stand_at(a, p, found[0] - out * 5.5)
			a.alive = 50
			p.fall.how = ""
			p.rotation.y = atan2(-out.x, -out.z)
			var e = await lies(a, p.position + out * 0.5)
			p.velocity = out * 9.0
			p.sled.ran = 9.0
			p.sled.arena = a
			p.sled.mounts(e)
			return e
		var e = await ride.call()
		var warned := 0
		for i in 120:
			await physics_frame
			warned += int(p.sled.body != null and "edge" in p.sled.says())
			if i % 60 == 0 and OS.get_environment("TELL"):
				print("  at %s go %s ahead %.2f over %s says %s, edge at %s wall %s" % [p.position, p.sled.go, p.sled.ahead, p.sled.over, p.sled.says(), found[0], p.is_on_wall()])
			if not p.sled.body:
				break
		check(warned > 24, "floor %d: the tag warns before the edge, for %.2f s" % [found[2], warned / 60.0])
		check(p.edge.how != "", "the sled goes over the edge, and the player catches the edge")
		await frames(130)
		check(not is_instance_valid(e) or e.position.y < a.level.position.y - 1, "and the body falls")
		p.edge.ends()
		await ride.call()
		for i in 120:
			await physics_frame
			if "edge" in p.sled.says():
				break
		Input.action_press("back")
		Input.action_press("jump")
		await frames(4)
		check(not p.sled.body and p.edge.how == "", "there is time to jump off")
		let_all_go()
		await frames(30)

func down_the_stairs() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	a.go_to_floor(2)
	await frames(20)
	a.timer = INF
	clear(a)
	a.floor_cleared()
	for i in 1200:
		await physics_frame
		if a.next and p.is_on_floor() and a.mason.site_of(a.next) and a.mason.site_of(a.next).solid and i > 300:
			break
	var st: Dictionary = a.stairs_of(2)
	var foot: Vector3 = stairs_foot(a, 2) * Vector3(1, 0, 1)
	var up := Vector3(0, 0, st.up)
	var top: Vector3 = foot + up * 7.0
	var ground: Dictionary = a.ray(top + Vector3.UP * (a.level.position.y + 7), top + Vector3.UP * a.level.position.y, a.SOLID)
	check(not ground.is_empty() and ground.position.y > a.level.position.y + 2.5, "the stairs are there")
	p.position = ground.position + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	await frames(5)
	var e = dummy(a, p.position - up * 0.5 + Vector3.UP * 0.1)
	e.limp()
	e.health = 1
	e.hurt(1)
	await frames(3)
	p.velocity = -up * 4.0
	p.sled.ran = 4.0
	p.sled.arena = a
	p.sled.mounts(e)
	check(p.sled.body == e, "the player rides from halfway up")
	var fastest := 0.0
	var gap := 0.0
	for i in 150:
		await physics_frame
		if not p.sled.body:
			break
		fastest = maxf(fastest, p.sled.go.length())
		if i > 25:
			gap = maxf(gap, e.parts[0].position.distance_to(p.position + Vector3.UP * 0.16))
	check(fastest > 7.5, "down the stairs the sled gets faster and faster (%.1f m/s)" % fastest)
	check(gap < 0.6, "and the body stays under the boots (%.2f m)" % gap)
	check(p.position.y < a.level.position.y + 0.3, "down to the floor")
	a.free()

func by_command() -> void:
	var a: Node3D = await new_game()
	a.go_to_floor(2)
	await frames(20)
	a.timer = INF
	clear(a)
	a.alive = 5
	var said: String = a.hud.console.run("sled")
	check("SHIFT" in said, "sled in the console says how: %s" % said)
	await frames(200)
	check(get_nodes_in_group("bodies").size() >= 1 and get_nodes_in_group("bodies").all(func(e) -> bool: return e.parts and e.parts[0].position.y < a.level.position.y + 0.5), "and a body lies there")
	a.free()

# The body dies away, comes back to life, or the floor goes: the player simply stands again.
func keeps_the_floor() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	var e = await rides(a)
	await frames(10)
	e.free()
	await frames(3)
	check(not p.sled.body and not p.holds.has("sled") and p.is_on_floor(), "a body that is gone lets the player go")
	e = await rides(a)
	await frames(10)
	e.blow_apart(1.0)
	await frames(6)
	check(is_instance_valid(p) and not a.over, "a body blown to pieces does no harm")
	await rides(a)
	await frames(10)
	p.hurt(20, p.position + Vector3(2, 0, 0))
	await frames(3)
	check(p.sled.body != null, "a blow doesn't throw the player off")
	p.holds.drop("sled")
	await frames(30)
	check(p.is_on_floor() and p.gun.visible, "and the player stands with the gun")
	a.free()
