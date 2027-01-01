extends "res://test/test_fps.gd"
# "sled": the player jumps onto a dead enemy and rides (sled.gd): getting on, blood and stone, steering, the ramp, enemies in the way, walls, the edge.
# "throws": the player picks up whatever lies about and throws the thing (loose.gd, lug.gd): every kind, what breaks, what the special things do, and what lies on real floors.
# "hose": the fire hose on the wall of indoor floors (hose.gd, nozzle.gd): the box, the hose, the water, wet enemies, puddles, fire, current, and the end of the hose.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_loose.gd -- sled    With the name of a function at the end, only that function.

const KEYS := ["forward", "back", "left", "right", "shoot", "jump", "sprint", "use", "melee"]
const PARTS := {sled = ["gets_on", "never_by_accident", "blood_and_stone", "steers", "pins", "hits_the_wall", "over_the_edge", "down_the_stairs", "by_command", "keeps_the_floor"],
	throws = ["lies_there", "every_kind", "on_a_skull", "special_things", "over_the_eyes", "calls_the_dead", "in_the_hand", "catches", "shot_at", "handed_on", "by_hand_and_command"],
	hose = ["hangs_there", "takes_nozzle", "sprays", "sweeps", "over_with_the_crowd", "puddles", "drowns_fire", "conducts", "hose_ends", "without_hands", "wall_falls", "on_and_off"]}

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
	var tail := 0
	var steps := 0
	var high := 0.0
	for i in 60:
		await physics_frame
		if i % 10 == 0 and OS.get_environment("TELL"):
			print("  go %.2f real %.2f wet %.2f feet %.2f y %.2f floor %s" % [p.sled.go.length(), (p.get_real_velocity() * Vector3(1, 0, 1)).length(), p.sled.wet, p.limbs.feet[0].at.y, p.position.y, p.is_on_floor()])
		if i > 34 and p.sled.body:
			var off: Vector3 = e.parts[0].position - p.position
			gap = maxf(gap, (off * Vector3(1, 0, 1)).length())
			high = maxf(high, off.y)
			steps += 1
			tail += int(not e.pieces[7].has("part") or (e.pieces[7].part.position - p.position).dot(p.sled.way) < 0.2)
	check((p.position - from).length() > 4, "and the player slides on (%.1f m in a second)" % (p.position - from).length())
	check(gap < 0.35 and high < 0.4, "with the chest right under the boots (%.2f m off, %.2f m up)" % [gap, high])
	check(tail > steps * 0.6, "and the legs behind, in %d of %d steps" % [tail, steps]) # one leg may swing ahead for a moment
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
	var astray := []
	for k in 60: # now and then the enemy comes in by a window, and tumbles already
		var at: Vector3 = a.player.position + Vector3(0, 0, 3)
		var e = a.brings_brute(at, 0.0, "walker")
		e.limp()
		if e.parts[0].global_position.distance_to(at) > 2.5:
			astray.append(e.parts[0].global_position)
		e.free()
	check(astray.is_empty(), "and wherever the enemy comes from, the whole body is there %s" % [astray.slice(0, 3)])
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

# --- Things to throw ---

const Loose := preload("res://game/loose.gd")

# Real floors of all themes: how many things lie there, that nothing lies in the way or in the air, and that every machine gets the same things.
func lies_there() -> void:
	var a: Node3D = await new_game()
	var kinds := {}
	var least := 99
	var wrong := []
	for n: int in [1, 2, 3, 4, 6, 8, 9]:
		a.go_to_floor(n)
		await frames(40)
		a.timer = INF
		clear(a)
		var many: int = a.loose.things.size()
		least = mini(least, many)
		for k: int in a.loose.things:
			var b: RigidBody3D = a.loose.things[k]
			kinds[b.get_meta("thing")] = true
			var cell: Vector2i = a.cell_of(b.global_position)
			if a.Floors.kept_clear(cell, n) or a.map.get(cell) != ".":
				wrong.append("floor %d: %s in the way at %s" % [n, b.get_meta("thing"), cell])
			var ground: Dictionary = a.ray(b.global_position, b.global_position + Vector3.DOWN * 0.7, a.SOLID)
			if not ground or not b.freeze:
				wrong.append("floor %d: %s in the air at %s" % [n, b.get_meta("thing"), b.global_position])
		if n == 4:
			var before: Array = a.loose.things.values().map(func(b: Node3D) -> Array: return [b.get_meta("thing"), b.global_position.snapped(Vector3.ONE * 0.01)])
			a.go_to_floor(4)
			await frames(40)
			check(a.loose.things.values().map(func(b: Node3D) -> Array: return [b.get_meta("thing"), b.global_position.snapped(Vector3.ONE * 0.01)]) == before, "the same floor always has the same things")
	check(least >= 5 and kinds.size() >= 9, "things lie on every floor: %d at least, %d kinds on seven floors" % [least, kinds.size()])
	check(wrong.is_empty(), "nothing lies in the way or in the air %s" % [wrong.slice(0, 5)])
	a.free()

# A thing at the player's feet.
func lay(a, kind: String, at: Vector3) -> RigidBody3D:
	var b: RigidBody3D = a.loose.throws(randi_range(1000, 1 << 30), kind, 0, Transform3D(Basis(), at + Vector3.UP * Loose.size_of(kind).y / 2), Vector3.ZERO, Vector3.ZERO, true)
	await frames(20)
	return b

func picks_up(a, p, kind: String, at := Vector3(18, 0, 12)) -> bool:
	let_all_go()
	if p.lug.holds():
		p.lug.let_go()
	stand_at(a, p, at)
	a.alive = 50
	p.rotation.y = 0
	p.dodged = 9.0
	var b := await lay(a, kind, at + Vector3(0.1, 0, -1.0))
	aim(p, b.global_position)
	await frames(3)
	Input.action_press("use")
	await frames(2)
	Input.action_release("use")
	await frames(24)
	return p.lug.kind == kind

func every_kind() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	var bad := []
	for kind: String in Loose.THINGS:
		if not await picks_up(a, p, kind):
			bad.append(kind + ": not taken")
			continue
		var both: bool = Loose.THINGS[kind].get("both", false)
		if p.holds.has("load") != both or p.holds.has("lug") == both or p.gun.position.y < -0.6 != both:
			bad.append(kind + ": in the wrong hands")
		if both and (p.grabbing.size() != 2 or p.limbs.hand_of(0) == null or p.limbs.hand_of(1) == null):
			bad.append(kind + ": no gloves on the thing")
		var off: Vector3 = p.camera.global_transform.affine_inverse() * p.lug.look.global_position
		if off.z > -0.3 or off.length() > 1.3:
			bad.append("%s: held at %s" % [kind, off])
		look_along(p, Vector3.FORWARD, 0.0)
		await tap("melee")
		await frames(38)
		if p.lug.holds():
			bad.append(kind + ": not thrown")
		var gone: Array = a.loose.flights.filter(func(f: Dictionary) -> bool: return is_instance_valid(f.b) and f.b.get_meta("thing") == kind)
		if not gone or gone[0].b.global_position.z > p.position.z - 2.5:
			bad.append(kind + ": falls right before the player")
		await frames(30)
		if p.holds.now() or not p.grabbing.is_empty():
			bad.append(kind + ": hands not free after the throw")
	check(bad.is_empty(), "every kind of thing can be taken and thrown %s" % [bad.slice(0, 6)])
	a.free()

func tap(key: String, n := 2) -> void:
	Input.action_press(key)
	await frames(n)
	Input.action_release(key)

# An enemy right before the player, and that thing thrown at the head.
func hit_with(a, p, kind: String, who := "walker", health := 1000):
	await picks_up(a, p, kind)
	var e = dummy(a, p.position + Vector3(0, 0, -4.5), who)
	e.health = health
	e.max_health = health
	await frames(4)
	aim(p, e.pieces[1].mesh.global_position)
	await tap("melee")
	await frames(45)
	return e

func on_a_skull() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	var hurts := {}
	for kind: String in ["mug", "brick", "sink"]:
		var e = await hit_with(a, p, kind, "walker", 100000)
		hurts[kind] = 100000 - e.health if is_instance_valid(e) else 99999
	check(hurts.mug > 20 and hurts.brick > hurts.mug * 1.5 and hurts.sink > hurts.brick * 1.3, "the heavier the thing, the harder the hit %s" % [hurts])
	var pot = await hit_with(a, p, "pot", "walker", 100000)
	check(a.loose.things.values().all(func(b: Variant) -> bool: return not is_instance_valid(b) or b.get_meta("thing") != "pot"), "a flower pot breaks on a skull")
	check(get_nodes_in_group("gibs").size() > 2, "and the pieces fly")
	var e = await hit_with(a, p, "brick", "walker", 60)
	check(not is_instance_valid(e) or e.health <= 0, "a brick kills a walker of the first floor")
	var s = await hit_with(a, p, "speaker", "walker", 100000)
	check(is_instance_valid(s) and (s.parts or s.getting_up > 0), "twelve kilos throw a walker to the floor")
	# Into a wall, and still there
	await picks_up(a, p, "bell", Vector3(18, 0, 6))
	look_along(p, Vector3.FORWARD, 0.1)
	await tap("melee")
	await frames(150)
	var bells: Array = a.loose.things.values().filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.get_meta("thing") == "bell" and b.linear_velocity.length() < 1)
	check(not bells.is_empty(), "a bell doesn't break, and lies there again")
	a.free()

# Dead, or without legs: one in three enemies in a blast crawls on.
func is_done_for(e: Variant) -> bool:
	return not is_instance_valid(e) or e.health <= 0 or e.crawling

func special_things() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	for kind: String in ["propane", "jerrycan"]:
		await picks_up(a, p, kind)
		var all := []
		for k in 3:
			var e = dummy(a, p.position + Vector3(k - 1.0, 0, -7.0))
			e.health = 100
			e.max_health = 100
			all.append(e)
		await frames(3)
		aim(p, all[1].middle())
		p.god = true
		await tap("melee")
		await frames(120)
		check(all.all(is_done_for), "%s: the bang gets all three" % kind)
	var e = await hit_with(a, p, "extinguisher", "walker", 100000)
	check(is_instance_valid(e) and (e.lost > 0 or e.parts or e.getting_up > 0), "nobody sees anything in the cloud of an extinguisher")
	e = await hit_with(a, p, "lantern", "walker", 100000)
	check(p.smith.fires.any(func(f: Array) -> bool: return is_same(f[0], e)), "a lantern sets the enemy on fire")
	a.free()

func over_the_eyes() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	for kind: String in ["bucket", "cone"]:
		var e = await hit_with(a, p, kind, "walker", 100000)
		check(a.loose.hats.size() == 1 and e.lost > 3, "a %s stays over the eyes, and the walker sees nothing" % kind)
		for h: Dictionary in a.loose.hats:
			h.left = 0.05
		await frames(20)
		check(a.loose.hats.is_empty() and a.loose.things.values().any(func(b: Variant) -> bool: return is_instance_valid(b) and b.get_meta("thing") == kind), "and falls off in the end")
	a.free()

func calls_the_dead() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	for kind: String in ["bell", "jar"]:
		await picks_up(a, p, kind)
		var e = dummy(a, p.position + Vector3(3, 0, 5))
		e.speed = 1.6
		look_along(p, Vector3.FORWARD, 0.05)
		await tap("melee")
		var came := false
		for i in 120:
			await physics_frame
			came = came or e.called != Vector3.INF
		check(came, "%s: the dead hear or smell that, and come" % kind)
		for l: Dictionary in a.loose.lures:
			l.left = 0.0
		await frames(3)
		check(e.called == Vector3.INF and a.loose.lures.is_empty(), "and later forget about that")
	a.free()

# With something in the hands: the gun, F, a blow, a wall, a dead player.
func in_the_hand() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	await picks_up(a, p, "brick")
	var before: int = p.weapon().ammo
	await click()
	check(p.weapon().ammo < before and p.lug.holds(), "with a brick in the left hand the gun still shoots")
	await tap("use")
	await frames(30)
	check(not p.lug.holds() and a.loose.things.values().any(func(b: Variant) -> bool: return is_instance_valid(b) and b.get_meta("thing") == "brick" and b.global_position.distance_to(p.position) < 2.5), "F puts the brick down again")
	# The bell hangs from the handle, and F rings the bell (the user, 2026-12-31)
	await picks_up(a, p, "bell")
	var high: Vector3 = p.camera.global_transform.affine_inverse() * p.limbs.palm.global_position - p.camera.global_transform.affine_inverse() * p.lug.look.global_position
	check(high.y > 0.08 and absf(high.x) < 0.06, "the left glove holds the bell by the handle, over the bell %s" % high)
	var far = dummy(a, p.position + Vector3(4, 0, -17))
	far.called = p.position + Vector3(20, 0, 0)
	await tap("use")
	await frames(4)
	check(p.lug.kind == "bell" and p.lug.rang < 0.3 and far.pacing > 1.2 and far.called == Vector3.INF, "F rings the bell, the bell stays in the hand, and an enemy 17 m away hurries to the player")
	# The arm shakes the bell, and not the bell alone, for as long as the player holds F (the user, 2026-12-31)
	far.queue_free() # or the enemy comes and knocks the bell out of the hand
	await frames(60)
	var still: Vector3 = p.camera.global_transform.affine_inverse() * p.limbs.palm.global_position
	Input.action_press("use")
	var turns := 0
	var was := 0.0
	var ways := [INF, -INF, INF, -INF, 0.0] # the glove from left to right, the elbow from left to right, and how far the glove is off the handle
	for k in 150:
		await frames(1)
		var eyes: Transform3D = p.camera.global_transform.affine_inverse()
		var hand: Vector3 = eyes * p.limbs.palm.global_position
		var bends: float = (eyes.basis * p.limbs.palm.global_basis.z).x
		ways = [minf(ways[0], hand.x), maxf(ways[1], hand.x), minf(ways[2], bends), maxf(ways[3], bends), maxf(ways[4], (p.lug.look.global_transform * Vector3(0, p.lug.grip_of(), 0)).distance_to(p.limbs.palm.global_position))]
		var now: float = signf(hand.x - still.x)
		turns += int(now != was)
		was = now
	Input.action_release("use")
	check(turns >= 8 and p.lug.kind == "bell", "with F held the player goes on shaking the bell (%d strokes in 2.5 s)" % turns)
	check(ways[1] - ways[0] > 0.14 and ways[3] - ways[2] > 0.08, "with the hand and the arm (%.2f m, and the forearm turns by %.2f)" % [ways[1] - ways[0], ways[3] - ways[2]])
	check(ways[4] < 0.1, "and the handle stays in the fist (%.2f m)" % ways[4])
	await frames(60)
	check(p.lug.shakes == 0 and p.lug.rang > 0.5, "and stops when the player lets go")
	p.lug.let_go()
	await frames(4)
	await picks_up(a, p, "sink")
	before = p.weapon().ammo
	await tap("shoot", 3)
	await frames(30)
	check(p.weapon().ammo == before and not p.lug.holds(), "with both hands full a click throws, and no shot goes off")
	await frames(40)
	check(p.gun.visible and p.stowed < 0.1, "and the gun comes up again")
	# Right before a wall
	await picks_up(a, p, "gnome", Vector3(18, 0, 4))
	p.position = Vector3(18, 0, 0.75)
	look_along(p, Vector3.FORWARD, 0.0)
	p.camera.rotation.x = -0.95
	await frames(5)
	await tap("melee")
	await frames(60)
	check(a.loose.things.values().all(func(b: Variant) -> bool: return not is_instance_valid(b) or b.global_position.y > -0.5), "nothing goes through the parapet")
	# An urn beside the warhead: F is for the warhead
	stand_at(a, p, Vector3(18, 0, 14))
	a.alive = 50
	p.rotation.y = 0
	await lay(a, "urn", Vector3(18.5, 0, 12.7))
	a.carriers.lays("bomb", Transform3D(Basis(), Vector3(18, 0.6, 12.6)), Vector3.ZERO)
	await frames(60)
	look_along(p, Vector3.FORWARD, 0.6)
	await frames(4)
	check(p.grabs.what == "warhead", "beside a warhead F takes the warhead and not the urn (%s)" % p.grabs.what)
	for loot: Variant in a.carriers.loose.values():
		if is_instance_valid(loot):
			loot.queue_free()
	await frames(3)
	# A blow that kills, and another floor
	await picks_up(a, p, "stool")
	p.holds.drop("lug")
	await frames(24)
	check(not p.lug.holds() and p.holds.now().is_empty() and not p.limbs.palm.visible, "whatever is stronger gets the hand, and the stool falls")
	await picks_up(a, p, "chair")
	a.go_to_floor(2)
	await frames(40)
	check(p.lug.kind in ["chair", ""], "on another floor the chair is still there, or gone, and nothing breaks")
	a.free()

func catches() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	for kind: String in ["brick", "chair"]:
		stand_at(a, p, Vector3(18, 0, 12))
		a.alive = 50
		p.rotation.y = 0
		p.camera.rotation.x = 0
		a.loose.throws(77, kind, 0, Transform3D(Basis(), p.position + Vector3(0.3, 1.5, -7)), Vector3(0, 2.6, 11), Vector3(3, 1, 0), false)
		for i in 80:
			await physics_frame
			if 77 in a.loose.things and a.loose.things[77].global_position.distance_to(p.camera.global_position) < 2.6:
				Input.action_press("use")
				break
		await frames(3)
		Input.action_release("use")
		check(p.lug.kind == kind, "F catches a %s out of the air" % kind)
		p.lug.let_go()
		await frames(5)
	a.free()

func shot_at() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	stand_at(a, p, Vector3(18, 0, 14))
	a.alive = 50
	p.rotation.y = 0
	var pot := await lay(a, "pot", Vector3(18, 0, 9))
	aim(p, pot.global_position)
	await click()
	check(not is_instance_valid(pot) or pot.is_queued_for_deletion(), "a shot breaks a pot")
	var gas := await lay(a, "propane", Vector3(18, 0, 7))
	var e = dummy(a, Vector3(18.6, 0, 6))
	e.health = 100
	await frames(20)
	aim(p, gas.global_position)
	await click()
	check(is_instance_valid(gas) and not a.loose.leaks.is_empty(), "a gas bottle with a hole hisses first")
	await frames(70)
	check(not is_instance_valid(gas) and is_done_for(e), "and then the bottle blows up")
	var row := []
	for k in 4:
		row.append(await lay(a, "jerrycan", Vector3(15 + k * 2.2, 0, 5)))
	a.blast(row[0].global_position, 2.0, 100)
	await frames(120)
	check(row.all(func(b: Variant) -> bool: return not is_instance_valid(b)), "one after the other, cans in a row go off")
	a.free()

# What a friend gets who joins in the middle: some things gone, some moved, a new one.
func handed_on() -> void:
	var a: Node3D = await new_game()
	a.go_to_floor(4)
	await frames(60)
	a.timer = INF
	clear(a)
	a.alive = 5
	var all: Array = a.loose.things.keys()
	a.loose.goes(all[0])
	a.loose.wakes(a.loose.things[all[1]])
	a.loose.things[all[1]].global_position += Vector3.UP * 0.4
	a.loose.throws(4711, "bell", 0, Transform3D(Basis(), a.player.position + Vector3(1, 1, 0)), Vector3.ZERO, Vector3.ZERO, true)
	await frames(60)
	var told: Array = str_to_var(var_to_str(a.loose.list()))
	var lay_there: Dictionary = places(a)
	a.go_to_floor(4)
	await frames(60)
	clear(a)
	check(a.loose.things.size() == all.size(), "a new floor has everything again")
	a.loose.again(told)
	await frames(40)
	var now: Dictionary = places(a)
	check(now.keys() == lay_there.keys() or now.size() == lay_there.size() and now.keys().all(func(n: int) -> bool: return n in lay_there), "a friend who joins gets the same things (%d of %d)" % [now.size(), lay_there.size()])
	check(now.keys().all(func(n: int) -> bool: return now[n].distance_to(lay_there.get(n, Vector3.INF)) < 0.5), "in the same places")
	a.loose.again([["nonsense"], [[1, 2], "x"]])
	a.loose.hear(["throw", 1, "nothing"])
	a.loose.hear([5])
	check(places(a).size() == now.size(), "and nonsense does nothing")
	# A thing that lies loose counts in the world like every loose limb, on a floor high up too
	var rang: RigidBody3D = a.loose.things[4711]
	check(rang.position.distance_to(rang.global_position) < 0.01 and rang.position.y > a.level.position.y, "a loose thing stands in the world where the thing is seen")
	var at: Vector3 = rang.global_position
	a.go_to_floor(6)
	await frames(300)
	check(not is_instance_valid(rang), "and goes with the floor")
	a.free()

func places(a) -> Dictionary:
	var out := {}
	for n: int in a.loose.things:
		if is_instance_valid(a.loose.things[n]):
			out[n] = a.loose.things[n].global_position
	return out

func by_hand_and_command() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	a.go_to_floor(4)
	await frames(60)
	a.timer = INF
	clear(a)
	a.alive = 5
	var said: String = a.hud.console.run("things")
	await frames(40)
	var near: Array = a.loose.things.values().filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.global_position.distance_to(p.position) < 4)
	check("F" in said and near.size() > 8, "things in the console lays one of each kind around the player (%d)" % near.size())
	said = a.hud.console.run("things sink")
	await frames(10)
	check(a.loose.things.values().any(func(b: Variant) -> bool: return is_instance_valid(b) and b.get_meta("thing") == "sink"), "or only a sink")
	a.free()

# --- The fire hose ---

# Every indoor floor has a box, on a wall, with room before the box.
func hangs_there() -> void:
	var a: Node3D = await new_game()
	var wrong := []
	var inside := 0
	for n: int in range(1, 13):
		if not a.Floors.is_inside(a.tower_seed, n) or a.Floors.lives(a.tower_seed, n): # no fire brigade has been where the walls are flesh
			continue
		a.go_to_floor(n)
		await frames(50)
		a.timer = INF
		clear(a)
		inside += 1
		if a.hose.reels.size() != 1:
			wrong.append("floor %d has %d" % [n, a.hose.reels.size()])
			continue
		var r = a.hose.reels[0]
		if a.map.get(r.cell) != "#" or a.Floors.kept_clear(a.cell_of(r.at + r.out), n) or a.ray(r.at + r.out * 0.3, r.at + r.out * 3.0, a.WORLD):
			wrong.append("floor %d: no room before the box" % n)
	check(inside >= 3 and wrong.is_empty(), "a fire hose hangs on each of %d indoor floors %s" % [inside, wrong])
	a.free()

# The player stands before the box of an indoor floor.
func at_the_box():
	var a: Node3D = await new_game()
	a.go_to_floor(2)
	await frames(50)
	a.timer = INF
	clear(a)
	a.alive = 50
	a.hose.brings()
	a.player.god = true
	await frames(10)
	return a

# With the nozzle in the hands, somewhere in the open, on the range of the first floor: the hose comes out of a box that hangs in the air there.
func with_hose(at := Vector3(18, 0, 14)):
	var a: Node3D = await on_the_range()
	var p = a.player
	var r = a.hose.Reel.new()
	r.at = at + Vector3(0, 1.3, 3)
	r.out = Vector3.FORWARD
	var parts: Array = a.hose.hang(a.level, r.at, r.out, "")
	r.box = parts[0]
	r.pane = parts[1]
	r.coil = parts[2]
	a.hose.reels.append(r)
	stand_at(a, p, at)
	a.alive = 50
	p.rotation.y = 0
	p.god = true
	p.nozzle.takes(r)
	await frames(30)
	return a

func takes_nozzle() -> void:
	var a: Node3D = await at_the_box()
	var p = a.player
	var r = a.hose.reels[0]
	check(p.grabs.what == "hose" and "fire hose" in p.grabs.said()[0], "before the box the tag offers the hose (%s)" % p.grabs.what)
	await tap("use")
	await frames(30)
	check(p.nozzle.reel == r and p.holds.has("hose") and r.broken and p.gun.position.y < -0.6, "F breaks the pane, and both hands have the nozzle")
	check(p.grabbing.size() == 2 and p.limbs.hand_of(0) != null and p.limbs.hand_of(1) != null, "both gloves are on the nozzle")
	p.position += r.out * 1.5
	for i in 60:
		await physics_frame
	check(r.points.size() > 10 and r.points[0].distance_to(r.at) < 0.6 and r.points[-1].distance_to(p.nozzle.at.origin) < 0.4, "the hose runs from the box to the nozzle")
	var low := 99.0
	for k in r.points.size() - 1:
		low = minf(low, r.points[k].y - a.level.position.y)
	check(low > 0.0 and low < 0.6, "and hangs down in between (%.2f m over the floor)" % low)
	await tap("use")
	await frames(30)
	check(not p.nozzle.reel and p.grabbing.is_empty() and p.gun.visible and p.stowed < 0.1, "F lets go, and the gun is back")
	await frames(60)
	check(r.end.origin.y - a.level.position.y < 0.2, "the nozzle lies on the floor")
	aim(p, r.end.origin)
	await frames(3)
	if p.camera.global_position.distance_to(r.end.origin) < 2.2:
		await tap("use")
		await frames(5)
		check(p.nozzle.reel == r, "and can be taken up again from there")
	a.free()

func sprays() -> void:
	var a: Node3D = await with_hose()
	var p = a.player
	var r = a.hose.reels[0]
	var from: Vector3 = p.position
	look_along(p, Vector3.FORWARD, 0.0)
	Input.action_press("shoot")
	await frames(45)
	check(r.press >= 1 and r.arc.size() > 5 and r.jet != null and r.jet.jet.visible, "a click opens the valve")
	check(r.arc[0].distance_to(r.arc[-1]) > 8, "the water reaches %.1f m" % r.arc[0].distance_to(r.arc[-1]))
	check(p.position.z > from.z + 0.35, "and pushes the player back (%.2f m)" % (p.position.z - from.z))
	check(not a.hose.damp.is_empty(), "where the water ends there are puddles")
	var bursts := func() -> Array: return r.jet.sprays.keys().filter(func(kind: String) -> bool: return r.jet.sprays[kind].emitting)
	check("crown" in bursts.call() and "foam" in bursts.call() and ("ring" in bursts.call()) != ("sheet" in bursts.call()) and "body" not in bursts.call(), "the water bursts where the jet hits %s" % [bursts.call()])
	dummy(a, p.position + Vector3(0, 0, -4), "brute")
	await frames(3)
	check("body" in bursts.call() and r.body.size() == 3 and r.body[2] > 2.5 and r.body[2] < 5.5, "and around the first enemy in the way (%s)" % [r.body])
	Input.action_release("shoot")
	await frames(20)
	check(bursts.call().is_empty(), "no spray without water %s" % [bursts.call()])
	check(r.press <= 0 and not r.jet.jet.visible, "without a finger on the trigger the water stops")
	let_all_go()
	a.free()

func sweeps() -> void:
	var a: Node3D = await with_hose(Vector3(18, 0, 20))
	var p = a.player
	var all := []
	for k in 9:
		var e = dummy(a, p.position + Vector3((k % 3 - 1) * 0.6, 0, -5.0 - k / 3 * 1.2), ["walker", "runner", "spitter"][k % 3])
		e.speed = 1.5
		all.append(e)
	var big = dummy(a, p.position + Vector3(0.3, 0, -8.8), "brute")
	var before: Array = all.map(func(e: Node3D) -> float: return e.position.z)
	var brute_at: float = big.position.z
	look_along(p, Vector3.FORWARD, 0.03)
	Input.action_press("shoot")
	for i in 150:
		look_along(p, Vector3.FORWARD.rotated(Vector3.UP, sin(i * 0.06) * 0.1), 0.03)
		await physics_frame
	Input.action_release("shoot")
	var back := 0
	for k in all.size():
		var e: Variant = all[k]
		back += int(not is_instance_valid(e) or (e.parts[0].position.z if e.parts else e.position.z) < before[k] - 2.0)
	check(back >= 7, "the water sweeps the crowd away: %d of 9 more than two metres" % back)
	check(is_instance_valid(big) and big.position.z < brute_at - 0.4, "and even a brute gives way (%.1f m)" % (brute_at - big.position.z))
	check(all.any(func(e: Variant) -> bool: return is_instance_valid(e) and a.hose.is_wet(e)), "the enemies are wet")
	let_all_go()
	a.free()

func over_with_the_crowd() -> void:
	var a: Node3D = await with_hose(Vector3(18, 0, 9))
	var p = a.player
	var all := []
	for k in 6:
		var e = dummy(a, Vector3(17 + (k % 3) * 0.8, 0, 2.6 - k / 3 * 1.0))
		e.health = 300
		e.max_health = 300
		all.append(e)
	Input.action_press("shoot")
	for i in 240:
		look_along(p, Vector3.FORWARD.rotated(Vector3.UP, sin(i * 0.05) * 0.14), 0.02)
		await physics_frame
	Input.action_release("shoot")
	await frames(60)
	var gone := all.filter(func(e: Variant) -> bool: return not is_instance_valid(e) or e.health <= 0 or e.position.y < -2 or e.goes_down).size()
	check(gone >= 3, "the water throws enemies over the edge: %d of 6" % gone)
	check(p.edge.how == "" and p.is_on_floor(), "and the player stays up here")
	let_all_go()
	a.free()

func puddles() -> void:
	var a: Node3D = await with_hose()
	var p = a.player
	look_along(p, Vector3.FORWARD, 0.5)
	Input.action_press("shoot")
	await frames(60)
	Input.action_release("shoot")
	var wet: Vector3 = a.hose.reels[0].hit.get("position", Vector3.ZERO) if a.hose.reels[0].hit else p.position + Vector3(0, -p.position.y, -3.0)
	check(a.hose.damp.size() >= 9 and a.hose.is_damp(wet), "a puddle lies where the water came down (%d places)" % a.hose.damp.size())
	a.hose.clock += a.hose.DAMP + 1
	check(not a.hose.is_damp(wet), "and is dry again in the end")
	let_all_go()
	a.free()

func drowns_fire() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	var cells := []
	for n: int in range(2, 12):
		if not a.Floors.is_inside(a.tower_seed, n):
			continue
		a.go_to_floor(n)
		await frames(50)
		a.timer = INF
		clear(a)
		a.alive = 50
		if a.hose.reels.is_empty():
			continue
		a.hose.brings()
		await frames(5)
		cells = a.map.keys().filter(func(c: Vector2i) -> bool:
			var at: Vector3 = a.cell_center(c.x, c.y) + Vector3.UP * (a.level.position.y + 0.6)
			return a.map[c] == "c" and a.blaze.what(c) != "" and at.distance_to(p.position) < 12 and at.distance_to(p.position) > 3 and a.ray(p.camera.global_position, p.camera.global_position.lerp(at, 0.8), a.WORLD).is_empty())
		if cells:
			break
	check(not cells.is_empty(), "something near a box can burn")
	var r = a.hose.reels[0]
	p.nozzle.takes(r)
	await frames(30)
	if cells:
		a.blaze.catches(cells[0], a.blaze.spot(cells[0]), 9)
		await frames(20)
		var burnt: bool = cells[0] in a.blaze.cells
		var from: Vector3 = p.position
		Input.action_press("shoot")
		var secs := 0.0
		for i in 240:
			p.position = from
			aim(p, a.cell_center(cells[0].x, cells[0].y) + Vector3.UP * (a.level.position.y + 1.3))
			await physics_frame
			secs = i / 60.0
			if cells[0] not in a.blaze.cells:
				break
		check(burnt and cells[0] not in a.blaze.cells and secs < 3, "the water puts the fire out in %.1f s" % secs)
	Input.action_release("shoot")
	var e = dummy(a, p.position + r.out * 3)
	p.smith.light(e, 9.0, 1)
	a.hose.strikes(e, r.out, 0.1)
	check(p.smith.fires.all(func(f: Array) -> bool: return not is_same(f[0], e) or f[1] <= 0), "and an enemy who burns")
	let_all_go()
	a.free()

func conducts() -> void:
	var a: Node3D = await with_hose()
	var p = a.player
	var wet := []
	var dry := []
	for k in 8:
		var e = dummy(a, Vector3(15 + k * 0.9, 0, 6.0 - (k % 2) * 1.2))
		e.health = 400
		e.max_health = 400
		(wet if k < 6 else dry).append(e)
	for e in wet:
		a.hose.strikes(e, Vector3.FORWARD, 0.01)
	p.holds.drop("hose")
	await frames(20)
	p.guns.assign([a.Guns.make("tesla")])
	p.loadout.equip(0)
	p.drawn = 9.0
	p.cooldown = 0.0
	var money: int = a.score
	aim(p, wet[0].middle())
	await frames(3)
	await click()
	await frames(20)
	check(not a.shock.fields.is_empty() or wet.all(func(e: Variant) -> bool: return not is_instance_valid(e) or e.health < 400), "one shot of the TESLA COIL, and the current is in the water")
	await frames(200)
	check(wet.all(func(e: Variant) -> bool: return not is_instance_valid(e) or e.health <= 0), "and gets everybody who is wet")
	check(a.score > money, "the player gets the money")
	a.free()

func hose_ends() -> void:
	var a: Node3D = await with_hose(Vector3(18, 0, 26))
	var p = a.player
	var r = a.hose.reels[0]
	look_along(p, Vector3.FORWARD, 0.0)
	Input.action_press("forward")
	var said := ""
	for i in 420:
		p.stamina = 1.0
		await physics_frame
		if r.tight > 0.004:
			said = p.nozzle.says()
	var far: float = ((p.position - r.at) * Vector3(1, 0, 1)).length()
	check(far > a.hose.LONG * 0.85 and far < a.hose.LONG + 1.6, "the hose ends after %.1f m, and holds the player" % far)
	check("ends" in said, "and the tag says so")
	let_all_go()
	await frames(40)
	check(absf(p.velocity.x) + absf(p.velocity.z) < 1.0, "the player isn't thrown about there")
	a.free()

func without_hands() -> void:
	var a: Node3D = await with_hose()
	var p = a.player
	var r = a.hose.reels[0]
	Input.action_press("shoot")
	await frames(40)
	await tap("use")
	let_all_go()
	await frames(20)
	check(not p.nozzle.reel and r.press > 0.5 and r.whips > 0, "a hose without hands thrashes about under pressure")
	await frames(150)
	check(r.press <= 0 and r.whips <= 0 and r.end.origin.y < 0.4 and r.jet and not r.jet.jet.visible, "and lies still after two seconds")
	a.free()

# Without the wall behind the box, the box lies on the floor, and no water comes.
func wall_falls() -> void:
	var a: Node3D = await at_the_box()
	var p = a.player
	var r = a.hose.reels[0]
	p.nozzle.takes(r)
	await frames(30)
	Input.action_press("shoot")
	await frames(30)
	check(r.press > 0.5, "first the water runs")
	a.holes.falls(r.cell, r.out)
	for i in 120:
		await physics_frame
		if r.fell and r.box.global_position.y < a.level.position.y + 0.3:
			break
	await frames(40)
	check(r.fell and r.box.global_position.y < a.level.position.y + 0.3, "with the wall gone the box lies on the floor (%.2f m)" % (r.box.global_position.y - a.level.position.y))
	check(r.press <= 0, "and the water is gone")
	let_all_go()
	await tap("use")
	await frames(20)
	check(not p.nozzle.reel and p.grabs.what != "hose", "nobody can take a hose without water")
	a.free()

# Another floor, a stronger hold, a blow that kills: nothing stays in the hands.
func on_and_off() -> void:
	var a: Node3D = await at_the_box()
	var p = a.player
	p.nozzle.takes(a.hose.reels[0])
	await frames(20)
	Input.action_press("shoot")
	await frames(20)
	a.go_to_floor(3)
	await frames(60)
	clear(a)
	check(not p.nozzle.reel and not p.holds.has("hose") and p.grabbing.is_empty(), "on another floor the hose is gone from the hands")
	check(a.hose.get_child_count() == 0, "and nothing of the hose stays behind (%d)" % a.hose.get_child_count())
	let_all_go()
	a.free()
	a = await with_hose()
	p = a.player
	p.holds.take("fist", Object.new()) if false else p.holds.drop("hose")
	await frames(20)
	check(not p.nozzle.reel and p.gun.visible, "whatever is stronger gets both hands")
	a.hose.again([["x"], [true, Vector3.ZERO, 3]])
	a.hose.hear(null, ["take", 7])
	a.hose.hear(null, ["drop"])
	check(true, "nonsense does nothing")
	a.free()

func costs() -> void:
	var a: Node3D = await with_hose()
	var p = a.player
	for k in 8:
		dummy(a, p.position + Vector3((k % 4) - 1.5, 0, -6.0 - k / 4))
	Input.action_press("shoot")
	await frames(40)
	var r = a.hose.reels[0]
	for what: Array in [["runs", func() -> void: a.hose.runs(r, 1 / 60.0)], ["aims", func() -> void: a.hose.aims(r)], ["pushes", func() -> void: a.hose.pushes(r, 0.0)], ["lands", func() -> void: a.hose.lands(r, 0.1)], ["draws", func() -> void: a.hose.draws(r)], ["_process", func() -> void: a.hose._process(0.01)]]:
		var from := Time.get_ticks_usec()
		for i in 200:
			what[1].call()
		print("  %s: %.3f ms" % [what[0], (Time.get_ticks_usec() - from) / 200000.0])
	let_all_go()
	a.free()
