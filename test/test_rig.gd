extends "res://test/test_fps.gd"
# Rigs: walkways, railings, vents.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_rig.gd -- rig

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["rig"]: await rigs()
		["rig2"]:
			await under_walkways()
			await no_jams()
		["railings"]: await railings()
		_: check(false, "pass rig or rig2 or railings after --")
	await finish()

# Walkways a storey up and a storey down.
func rigs() -> void:
	var a: Node3D = await new_game()
	var bad := []
	var kinds := {}
	var decks := 0
	for tower in range(1, 121):
		for n: int in [3, 7, 9, 16]:
			a.tower_seed = tower * 977
			if a.Floors.shell(a.tower_seed, n) != "rig":
				continue
			var rig: Dictionary = a.Rig.of(a.tower_seed, n)
			var map: Dictionary = a.Floors.generate(a.tower_seed, n)
			kinds[rig.kind] = kinds.get(rig.kind, 0) + 1
			var high: Array = rig.decks.keys().filter(func(d): return d.y == 1)
			var low: Array = rig.decks.keys().filter(func(d): return d.y == -1)
			decks += high.size()
			var below: bool = rig.holes.size() > int(rig.kind in a.Rig.DERRICKS) # the derrick has a shaft alone
			var ok: bool = high.size() > 15 and rig.ramps.any(func(r): return r.level == 1) and (low.size() > 12 and rig.ramps.any(func(r): return r.level == 0) if below else low.is_empty())
			ok = ok and high.all(func(d): return map[Vector2i(d.x, d.z)] != "#" and not a.Floors.kept_clear(Vector2i(d.x, d.z), n))
			if not ok:
				bad.append([a.tower_seed, n, rig.kind, high.size(), low.size(), rig.ramps.size()])
	check(bad.is_empty() and kinds.size() == 3, "every rig has walkways above, and below in every shaft but the derrick's, and ramps to the walkways: %s, %d %s" % [kinds, decks, bad.slice(0, 4)])
	a.tower_seed = 2477
	a.go_to_floor(3)
	a.timer = INF
	a.alive = 100
	var p = a.player
	p.god = true
	await frames(60)
	var ground: float = a.floor_y(3)
	var r = a.rig
	check(r != null, "floor 3 is one")
	# Everywhere can be reached from everywhere, also from one storey to the other
	var at := func(d: Vector3i) -> Vector3: return a.cell_center(d.x, d.z) + Vector3.UP * (ground + d.y * r.HIGH + 0.05)
	var lost := []
	for d: Vector3i in r.rig.decks:
		if r.nav.is_point_disabled(r.ids[d]): # a valve stands there (valves.gd)
			continue
		var route: Array = a.path(at.call(d), stairs_foot(a, 3))
		if route.is_empty() or route[-1] != a.cell_of(stairs_foot(a, 3)):
			lost.append(d)
		route = a.path(stairs_foot(a, 3), at.call(d))
		if route.is_empty() or route[-1] != Vector2i(d.x, d.z):
			lost.append(d)
	check(lost.is_empty(), "there's a way to and from every walkway %s" % [lost.slice(0, 5)])
	# Zombies come up to you, and go down to you
	for level: int in [1, -1]:
		var ramp: Dictionary = r.rig.ramps.filter(func(x): return x.level == maxi(level, 0))[0]
		var goal: Vector3i = r.rig.decks.keys().filter(func(d): return d.y == level).reduce(func(b, d): return d if Vector2(d.x - ramp.top.x, d.z - ramp.top.y).length() < Vector2(b.x - ramp.top.x, b.z - ramp.top.y).length() else b)
		clear(a)
		a.alive = 100
		p.position = at.call(goal)
		p.velocity = Vector3.ZERO
		var from: Vector2i = ramp.top + ramp.way * 4 if level > 0 else ramp.top - ramp.way
		var z = dummy(a, a.cell_center(from.x, from.y) + Vector3.UP * (ground + 0.05))
		z.speed = 2.2
		z.ground = ground
		var near := 99.0
		for i in 60 * 14:
			await physics_frame
			near = minf(near, z.position.distance_to(p.position))
			if near < 1.8:
				break
		check(near < 1.8 and absf(p.position.y - ground - level * r.HIGH) < 0.2, "a zombie comes %s to you (%.1f m from you, at %.1f)" % ["up" if level > 0 else "down", near, z.position.y - ground])
	# Shots go through the grating
	clear(a)
	a.alive = 100
	var over: Vector3i = r.rig.decks.keys().filter(func(d): return d.y == 1 and r.plan[Vector2i(d.x, d.z)] == ".")[0]
	p.position = at.call(over)
	await frames(10)
	check(p.is_on_floor() and absf(p.position.y - ground - r.HIGH) < 0.1, "the player stands on the walkway")
	var below = dummy(a, a.cell_center(over.x, over.z) + Vector3.UP * ground)
	await frames(5)
	aim(p, below.pieces[0].mesh.global_position)
	p.shots.shoot(p.weapon())
	check(below.health < 100000, "and shoots a zombie under the walkway")
	# Nothing to fall through, nothing to trip over
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var stops := func(from: Vector3, to: Vector3, mask: int) -> bool: return not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask)).is_empty()
	clear(a)
	a.alive = 100
	p.position = stairs_foot(a, 3) + Vector3.UP * (ground + 0.05)
	await frames(3)
	var open := []
	for g: Array in r.rig.gates:
		var out := Vector3(g[1].x, 0, g[1].y) * 2
		var here: Vector3 = a.cell_center(g[0].x, g[0].y) + Vector3.UP * ground
		if not stops.call(here + Vector3.UP * 4, here + out + Vector3.UP * 4, a.FENCE) and not (Vector3i(g[0].x, 1, g[0].y) in r.rig.decks and Vector3i(g[0].x + g[1].x, 1, g[0].y + g[1].y) in r.rig.decks):
			open.append(g)
		if stops.call(here + Vector3.UP * 1.2, here + out + Vector3.UP * 1.2, a.FENCE | a.WORLD):
			open.append(["shut", g])
		if stops.call(here + Vector3.UP * 6.1, here + out + Vector3.UP * 6.1, a.FENCE):
			open.append(["too high", g])
	check(open.is_empty(), "the player can go down where a ramp starts, but not jump over the ramp %s" % [open])
	var curbs := []
	for d: Vector3i in r.rig.decks:
		for way: Vector3i in [Vector3i(1, 0, 0), Vector3i(0, 0, 1)]:
			if d.y == 1 and d + way in r.rig.decks and not r.nav.is_point_disabled(r.ids[d]) and not r.nav.is_point_disabled(r.ids[d + way]) and stops.call(at.call(d) + Vector3.UP * 0.25, at.call(d + way) + Vector3.UP * 0.25, a.FENCE | a.SOLID):
				curbs.append(d)
	check(curbs.is_empty(), "nothing in the way on a walkway %s" % [curbs])
	var shut := []
	var drops := 0
	for d: Vector3i in r.rig.decks:
		for way in a.Floors.WAYS:
			var land := Vector3i(d.x + way.x, 0, d.z + way.y)
			if d.y == 1 and land in r.ids and r.nav.are_points_connected(r.ids[d], r.ids[land], false):
				drops += 1
				if stops.call(at.call(d) + Vector3.UP * 0.8, at.call(land + Vector3i.UP) + Vector3.UP * 0.8, a.FENCE | a.SOLID):
					shut.append(d)
	check(drops > 0 and shut.is_empty(), "where the railing is missing you can jump down (%d) %s" % [drops, shut])
	p.position = at.call(over) + Vector3.UP * -40
	await frames(3)
	check(absf(p.position.y - ground) < 0.5, "nobody falls for ever")
	# From a walkway in a shaft
	var low: Vector3i = r.rig.decks.keys().filter(func(d): return d.y == -1)[0]
	p.position = at.call(low)
	p.velocity = Vector3.ZERO
	var back := []
	for i in 16:
		var dir := Vector3(sin(i * TAU / 16), 0.05, cos(i * TAU / 16)).normalized()
		var eye: Vector3 = p.position + Vector3.UP * p.EYES
		if a.ways.way_out(eye, dir).any(func(g: Vector3) -> bool: return Vector2(g.x - eye.x, g.z - eye.z).dot(Vector2(dir.x, dir.z)) < -0.1):
			back.append(i)
	check(back.is_empty(), "what you throw from down there goes where you look %s" % [back])
	var coffin = load("res://game/mech.gd").new()
	coffin.arena = a
	coffin.position = at.call(low)
	a.game.add_child(coffin)
	coffin.mood = "open"
	await frames(10)
	check(is_instance_valid(coffin) and not coffin.is_queued_for_deletion(), "the iron coffin waits for you down there")
	coffin.free()
	var host = dummy(a, at.call(low) + Vector3.UP * 0.05)
	host.ground = ground
	host.kind = "host"
	host.rising = 0.0
	a.hatch(host)
	var worm = get_nodes_in_group("enemies").filter(func(e): return e.kind == "leech")
	check(worm.size() == 1 and worm[0].ground < ground - 2, "a parasite stays down there too")
	# Big zombies go round where a ramp hangs too low over a walkway
	var squeezed := []
	for ramp: Dictionary in r.rig.ramps:
		if ramp.level == 0:
			var side := Vector2i(ramp.way.y, ramp.way.x)
			var ends: Array = [1, -1].map(func(k: int) -> Vector3i: return Vector3i(ramp.top.x + ramp.way.x + side.x * k, -1, ramp.top.y + ramp.way.y + side.y * k))
			if ends.all(func(d: Vector3i) -> bool: return d in r.ids):
				var short: Array = a.path(at.call(ends[0]), at.call(ends[1]))
				var long: Array = a.path(at.call(ends[0]), at.call(ends[1]), true)
				if short.size() != 3 or long.size() < 5 or long[-1] != Vector2i(ends[1].x, ends[1].z):
					squeezed.append([ramp, short.size(), long.size()])
	check(not r.low.is_empty() and squeezed.is_empty(), "big zombies go round where a ramp hangs too low %s" % [squeezed])
	# The bloated find you up there
	clear(a)
	a.alive = 100
	p.position = at.call(over)
	p.velocity = Vector3.ZERO
	p.god = false
	p.health = 100
	var bag = dummy(a, at.call(over) + Vector3(2.5, -1, 0), "floater")
	bag.ground = ground
	bag.speed = 1.3
	bag.air = 1.0
	for i in 60 * 14:
		await physics_frame
		p.position = at.call(over)
		if p.health < 100:
			break
	check(p.health < 100, "the bloated burst over you on a walkway too (%d health)" % p.health)
	p.god = true
	# One that waits overhead doesn't hang into yours
	var waits: Node3D = a.build_floor(7) if a.Floors.shell(a.tower_seed, 7) == "rig" else a.build_floor(3)
	var waiting_rig = waits.get_node("rig")
	check(not waiting_rig.under.visible and waiting_rig.under.process_mode == Node.PROCESS_MODE_DISABLED and r.under.visible, "one that waits overhead doesn't hang into yours")
	p.position = Vector3(p.position.x, waits.position.y + 0.1, p.position.z)
	await frames(2)
	check(waiting_rig.under.visible and waiting_rig.under.process_mode == Node.PROCESS_MODE_INHERIT, "but the underside is there for the player who is up first")
	waits.free()
	# Over the edge: zombies climb up from outside
	clear(a)
	a.alive = 0
	p.position = stairs_foot(a, 3) + Vector3.UP * (ground + 0.05)
	var climbed := []
	for i in 60:
		var edge: Variant = a.ways.way_over(p.position)
		if edge and climbed.size() < 6:
			var e = a.make_enemy("walker")
			e.position = edge[0]
			a.game.add_child(e)
			a.alive += 1
			e.lands_at = edge[0]
			e.vaults = edge[1]
			climbed.append(e)
	await frames(60 * 6)
	var stood: int = climbed.filter(func(e): return is_instance_valid(e) and e.rising <= 0 and absf(e.position.y - ground) < 0.6 and a.is_roof(e.position)).size()
	check(climbed.size() == 6 and stood >= 5, "zombies climb over the edge and get up (%d of 6)" % stood)
	# On a walkway the player isn't on the way up, however high the walkway is: the whole picture had the colours of the next floor there (the user)
	clear(a)
	a.alive = 0
	a.to_spawn = 0
	a.floor_cleared()
	for i in 300:
		if a.next:
			break
		await physics_frame
	p.position = at.call(over)
	a.city.look_about()
	check(a.next != null and p.position.y - ground > a.FLOOR_H * 0.45 and a.city.place.of[1] == 3 and not a.goes_up(), "on a walkway, with the next floor overhead, the player sees the colours of this floor")
	var well: Vector2 = a.stairwell(3).get_center()
	p.position = Vector3(well.x, ground + 3.0, well.y)
	a.city.look_about()
	check(a.city.place.of[1] == 4 and a.goes_up(), "and halfway up the stairs the colours of the next floor")
	p.position = at.call(over) + Vector3(3, 0, 0)
	a.reflections.left = 0.0
	a.reflections.to_take = 0
	a.reflections.step(0.1)
	check(((a.reflections.eye.position - p.position) * Vector3(1, 0, 1)).length() < 0.1 and absf(a.reflections.eye.position.y - ground - a.reflections.LOW) < 0.1 and a.reflections.eye.cull_mask & a.SEEN == 0, "what the puddles reflect is seen from where the player is, close to the floor, and without enemies")
	check(not a.reflections.eye.is_physics_interpolated(), "and the camera looks straight at each side, not on the way there from the side before") # a viewport glides unless told otherwise, and each puddle reflected another wall
	a.free()

# Space before a railing (hurdle.gd): over the railings of ramps and walkways from both sides, on several towers. Never into steel, never off the tower, and both hands
# keep what the hands held.
func railings() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = CapsuleShape3D.new()
	body.shape.radius = 0.36
	body.shape.height = 1.66
	var fits := func(at: Vector3, mask: int) -> bool:
		body.transform.origin = at + Vector3.UP * 0.95
		body.collision_mask = mask
		return space.intersect_shape(body, 1).is_empty()
	var stand := func(at: Vector3, way: Vector3) -> void:
		p.position = at
		p.velocity = Vector3.ZERO
		p.rotation.y = atan2(-way.x, -way.z)
		p.camera.rotation.x = 0.0
		p.edge.yours()
		a.alive = 100
	# Presses Space, and says how the player got over the railing, or nothing
	var space_bar := func(keys: Array = []) -> String:
		for key: String in keys:
			Input.action_press(key)
		Input.action_press("jump")
		await frames(2)
		var how: String = p.hurdle.how
		Input.action_release("jump")
		for i in 90:
			await physics_frame
			how = how if how else p.hurdle.how
			if how and not p.hurdle.how:
				for key: String in keys:
					Input.action_release(key)
			if i > 5 and p.is_on_floor() and not p.hurdle.how:
				break
		for key: String in keys:
			Input.action_release(key)
		await frames(3)
		for i in 60:
			if p.is_on_floor() or p.edge.how:
				break
			await physics_frame
		return how
	var did := {}
	var wrong := []
	var ways := {}
	for here: Array in [[93745, 6], [2477, 3], [905298, 16]]:
		a.tower_seed = here[0]
		a.go_to_floor(here[1])
		a.timer = INF
		p.god = true
		await frames(30)
		clear(a)
		var ground: float = a.floor_y(here[1])
		var n := 0
		for r: Dictionary in a.rig.rig.ramps:
			var way := Vector3(r.way.x, 0, r.way.y)
			var side := way.cross(Vector3.UP)
			var low: float = ground + (r.level - 1) * a.Rig.HIGH
			for s: float in [-1.0, 1.0]:
				for high: float in [0.1, 0.35, 0.6, 1.3, 2.2]: # of the ramp there
					for far: float in [0.5, 1.0, -0.5, -1.0]: # to the railing, from outside and from on the ramp
						n += 1
						if n % 8 > 3 and high > 1:
							continue
						var rail: Vector3 = a.cell_center(r.top.x, r.top.y) + way * (1 + (a.Rig.HIGH - high) * 2) + side * s * 0.96
						var from: Vector3 = rail + side * s * far + Vector3.UP * (low + 0.06 + (high if far < 0 else 0.0))
						if not fits.call(from, p.MEETS | a.AIR) or not a.ray(from + Vector3.UP * 0.2, from + Vector3.DOWN * 0.6, a.SOLID):
							continue
						stand.call(from, side * s * -signf(far) + way * ([0.0, 0.7, -0.7][n % 3] if high < 1 or far < 0 else 0.0))
						var how: String = await space_bar.call(["forward"] if n % 5 or absf(far) > 0.8 else [])
						var over: bool = (p.position - rail).dot(side * s) * signf(far) < 0
						var what := "%s %s" % ["from the floor" if far > 0 else "from the ramp", "low" if high < 1 else "high"]
						did[what] = did.get(what, Vector2i.ZERO) + Vector2i(int(how != ""), 1)
						if p.edge.how and not how: # a jump over the parapet, as ever
							p.edge.ends()
						if how and (not over or not fits.call(p.position, a.AIR) or not p.is_on_floor() or high > 2 and far > 0) or p.collision_mask != p.MEETS or p.holds.now() or not a.is_roof(p.position) or p.edge.how:
							wrong.append([here, r, s, high, far, how, over, p.position - Vector3.UP * ground])
							p.edge.ends()
		# Off a walkway, a storey down
		var jumps := 0
		var missed := 0
		for d: Vector3i in a.rig.rig.decks:
			for w: Vector2i in a.Floors.WAYS:
				var out := Vector3(w.x, 0, w.y)
				var from: Vector3 = a.cell_center(d.x, d.z) + out * 0.4 + Vector3.UP * (ground + d.y * a.Rig.HIGH + 0.06)
				if hash([d, w]) % 7 or not fits.call(from, p.MEETS | a.AIR) or not a.ray(from + Vector3.UP * 0.5, from + Vector3.UP * 0.5 + out * 0.8, a.RAILS):
					continue
				var lands: bool = d.y == 1 and a.map.get(Vector2i(d.x, d.z) + w, " ") == "." and fits.call(from + out * 1.14 + Vector3.DOWN * a.Rig.HIGH, a.AIR | p.MEETS) and fits.call(from + out * 1.1, a.AIR)
				stand.call(from, out)
				var how: String = await space_bar.call()
				jumps += int(how != "")
				missed += int(lands and how == "") # where a ramp leaves right beside the railing
				if how and absf(p.position.y - from.y) > 3.3 or p.collision_mask != p.MEETS or p.holds.now() or not a.is_roof(p.position) or p.edge.how or how and not fits.call(p.position, a.AIR):
					wrong.append([here, d, w, how, lands, p.position - Vector3.UP * ground])
					p.edge.ends()
		ways[here[0]] = jumps - missed * 5
		# And over the kerb of a shaft, onto the walkway below
		jumps = 0
		for d: Vector3i in a.rig.rig.decks:
			for w: Vector2i in a.Floors.WAYS:
				var c := Vector2i(d.x, d.z) - w
				var out := Vector3(w.x, 0, w.y)
				var from: Vector3 = a.cell_center(c.x, c.y) + out * 0.5 + Vector3.UP * (ground + 0.06)
				if d.y != -1 or a.map.get(c, " ") != "." or [c, w] in a.rig.rig.gates or hash([d, w]) % 5 or not fits.call(from, p.MEETS | a.AIR):
					continue
				stand.call(from, out)
				var how: String = await space_bar.call()
				jumps += int(how != "")
				if how and (absf(p.position.y - ground + a.Rig.HIGH) > 0.2 or not fits.call(p.position, a.AIR)) or p.collision_mask != p.MEETS or p.holds.now() or p.edge.how:
					wrong.append([here, "kerb", c, w, how, p.position - Vector3.UP * ground])
					p.edge.ends()
		if a.rig.rig.holes.size() > int(a.rig.rig.kind in a.Rig.DERRICKS):
			ways[-here[0]] = jumps
	check(did.size() == 4 and did["from the floor low"].x > did["from the floor low"].y * 0.7 and did["from the ramp low"].x > did["from the ramp low"].y * 0.6 and did["from the ramp high"].x > 0 and did["from the floor high"].x > 0, "Space takes the player over the low part of a ramp's railing from both sides, and from the floor as high as the arms reach %s" % [did])
	check(wrong.is_empty(), "and never into steel, off the tower or halfway %s" % [wrong.slice(0, 4)])
	check(ways.values().all(func(k: int) -> bool: return k > 0), "over the railing of a walkway the player gets down to the floor, and over a kerb onto the walkway below %s" % [ways])
	# The hands, on one ramp with room on both sides
	a.tower_seed = 93745
	a.go_to_floor(6)
	a.timer = INF
	await frames(30)
	clear(a)
	var r: Dictionary = a.rig.rig.ramps.filter(func(x: Dictionary) -> bool: return x.level == 1)[0]
	var way := Vector3(r.way.x, 0, r.way.y)
	var out: Vector3 = Vector3.UP.cross(way) # from the floor onto the ramp
	var rail: Vector3 = a.cell_center(r.top.x, r.top.y) + way * 6.3 - out * 0.96 + Vector3.UP * a.floor_y(6)
	var before := func(guns: Array) -> void:
		p.guns.assign(guns)
		p.loadout.equip(0)
		stand.call(rail - out * 0.55 + Vector3.UP * 0.05, out)
		await frames(50)
	# One vault: how, how far the left hand moves on the railing, how low the boots pass over the railing, how near the player's eyes
	var over := func() -> Dictionary:
		var said := {how = "", slides = 0.0, low = 9.0, near = 9.0, most = 0.0}
		var h = p.hurdle
		var held := []
		Input.action_press("jump")
		for i in 70:
			await physics_frame
			if i == 2:
				Input.action_release("jump")
			said.most = maxf(said.most, p.position.y - a.floor_y(6))
			if not h.how:
				continue
			said.how = h.how
			p.limbs.show_at(p.position, 1.0) # as the next frame draws the player
			var hand: Node3D = p.limbs.palm if h.how == "vault" else p.hands[-1].get_node("right")
			if h.gripped and (h.pressed >= 1 or p.limbs.place.is_valid() and p.limbs.out >= 1):
				held.append(hand.global_position)
			for leg: Array in p.limbs.legs:
				var boot: Vector3 = leg[2].global_position
				said.near = minf(said.near, boot.distance_to(p.camera.global_position))
				if absf((boot - h.bar).dot(h.out)) < 0.12:
					said.low = minf(said.low, boot.y - h.bar.y - h.rises * (boot - h.bar).dot(h.right))
		for at: Vector3 in held:
			said.slides = maxf(said.slides, at.distance_to(held[0]))
		said.held = held.size()
		said.over = (p.position - rail).dot(out) > 0.3
		return said
	p.position = a.stairs_foot() # where the first thing to try puts the player (trials.gd)
	a.hud.console.run("go railing")
	await frames(30)
	var said: Dictionary = await over.call()
	check(said.how == "vault", "`go railing` puts the player where Space is enough %s" % [said])
	await before.call([a.Guns.make("rifle")])
	said = await over.call()
	check(said.how == "vault" and said.over and said.held > 12 and said.slides < 0.05, "the left glove takes the railing, and stays on one place %s" % [said])
	check(said.low > 0.05 and said.near > 0.4, "both boots go over the railing, and not past the player's eyes %s" % [said])
	check(p.hands[0].get_node("left").visible and not p.limbs.palm.visible and p.one.much == 0, "and then the hand is back on the gun")
	await before.call([a.Guns.make("pistol", 1)])
	said = await over.call()
	check(said.how == "hurdle" and said.over and said.held > 8 and said.slides < 0.06 and p.hands.size() == 2 and p.hands[1].visible, "with two pistols the left fist comes down on the railing, pistol and all %s" % [said])
	await before.call([a.Guns.make("rifle")])
	p.weapon().ammo = 3
	Input.action_press("reload")
	await frames(2)
	Input.action_release("reload")
	await frames(20)
	var loads: bool = p.reloading > 0
	said = await over.call()
	await frames(150)
	check(loads and said.how == "hurdle" and said.over and p.weapon().ammo > 20, "a reload goes on over the railing (%d) %s" % [p.weapon().ammo, said])
	await before.call([a.Guns.make("pistol")])
	load("res://game/club.gd").new(p, "arm0", 0, p.global_transform)
	await frames(20)
	var had: bool = p.holds.has("club")
	said = await over.call()
	check(had and said.how == "hurdle" and said.over and p.holds.has("club"), "and the player keeps what the left hand held %s" % [said])
	p.holds.drop("club")
	# Nobody stands in the way of the boots, and Space held down is one vault
	await before.call([a.Guns.make("pistol")])
	var e = dummy(a, rail + out * 0.9 + Vector3.UP * 0.4)
	e.health = 100
	Input.action_press("jump")
	await frames(20)
	check(e.reeling > 0 and e.health == 100, "the boots shove back the zombie behind the railing")
	clear(a)
	await frames(70)
	check((p.position - rail).dot(out) > 0.3 and (p.position - rail).dot(out) < 1.7 and p.is_on_floor(), "and with Space held down the player stays on the ramp")
	Input.action_release("jump")
	# No room behind the railing: a jump, as ever
	await before.call([a.Guns.make("pistol")])
	var block := StaticBody3D.new()
	block.add_child(CollisionShape3D.new())
	block.get_child(0).shape = BoxShape3D.new()
	block.get_child(0).shape.size = Vector3(1, 1, 1)
	block.position = rail + out * 0.8 + Vector3.UP
	a.game.add_child(block)
	await frames(2)
	said = await over.call()
	check(said.how == "" and said.most > 1.0 and not said.over, "with something behind the railing Space is a jump %s" % [said])
	block.free()
	# The stairs to the next floor have no railing, so a jump gets the player onto the side
	clear(a)
	a.alive = 0
	a.to_spawn = 0
	a.floor_cleared()
	for i in 900:
		await physics_frame
		if a.next and a.steps and a.steps[-1].visible:
			break
	await frames(10)
	var well: Rect2 = a.stairwell(6)
	var goes_up: int = a.stairs_of(6).up
	var on := []
	for high: float in [0.3, 0.8, 1.2]:
		for s: float in [-1.0, 1.0]:
			var z: float = (well.position.y if goes_up > 0 else well.end.y) + goes_up * well.size.y * high / a.FLOOR_H
			var from := Vector3(well.get_center().x + s * (well.size.x / 2 + 0.6), a.floor_y(6) + 0.05, z)
			if not fits.call(from, p.MEETS):
				continue
			stand.call(from, Vector3(-s, 0, 0))
			await space_bar.call(["forward"])
			on.append(well.has_point(Vector2(p.position.x, p.position.z)) and p.position.y > from.y + high * 0.6)
	check(on.size() > 2 and not false in on, "a jump gets the player onto the side of the stairs to the next floor %s" % [on])
	a.free()

# Nothing that flies goes through a walkway, a ramp or a railing. (Tower 905298, floor 16: the user stood in the drill's ring, and
# crows dived at the user through the walkway over the ring.)
func under_walkways() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var through := {} # who was doing what
	var was := {}
	var watch := func(who, at: Vector3, what: String) -> void:
		if was.has(who) and a.ray(was[who], at, a.GRATE | a.RAILS):
			through[what] = through.get(what, 0) + 1
		was[who] = at
	var stay := func(at: Vector3) -> void: # nothing ends, whatever happens
		p.position = at
		p.velocity = Vector3.ZERO
		p.rotation.y += 0.004
		a.alive = 100
		if a.goal:
			a.goal.shares.fill(0.0)
	var empty := func() -> void:
		for e in get_nodes_in_group("enemies"):
			e.free()
		p.leech = null
		a.alive = 100
		was.clear()
	for here: Array in [[905298, 16], [2477, 3]]:
		a.tower_seed = here[0]
		a.go_to_floor(here[1])
		a.timer = INF
		p.god = true
		await frames(30)
		var ground: float = a.floor_y(here[1])
		var decks: Dictionary = a.rig.rig.decks
		var under: Array = decks.keys().filter(func(d): return d.y == 1 and a.map[Vector2i(d.x, d.z)] == ".")
		var open: Array = a.map.keys().filter(func(c): return a.map[c] == "." and range(9).all(func(k): return Vector3i(c.x + k % 3 - 1, 1, c.y + k / 3 - 1) not in decks))
		var spots := {"under a walkway": under[under.size() / 3], "under another": under[under.size() * 2 / 3], "in the open": open[open.size() / 2], "on one": under[under.size() / 2]}
		for name: String in spots:
			var s: Variant = spots[name]
			spots[name] = (a.cell_center(s.x, s.y) if s is Vector2i else a.cell_center(s.x, s.z)) + Vector3.UP * (ground + (a.rig.HIGH + 0.05 if name == "on one" else 0.0))
		if a.goal:
			spots["in the drill's ring"] = a.goal.to_global(a.goal.spots[0]) + Vector3(2, 0, 0)
		for name: String in spots:
			empty.call()
			p.position = spots[name]
			await frames(2)
			for i in 6:
				a.spawn_enemy("crow")
			var did := {}
			var before := {}
			var birds := get_nodes_in_group("crows")
			for i in 60 * 24:
				await physics_frame
				stay.call(spots[name])
				if i % 60 == 0:
					a.flock.gap = minf(a.flock.gap, 0.3)
				for c in birds:
					if not is_instance_valid(c): # a burning grate killed the crow
						continue
					watch.call(c, c.middle(), "crow " + c.mood)
					if c.mood != before.get(c):
						did[c.mood] = did.get(c.mood, 0) + 1
					before[c] = c.mood
			check(did.get("claw", 0) > 0, "crows get at you %s, on floor %d %s" % [name, here[1], did])
		check(through.is_empty(), "and never through a walkway on floor %d %s" % [here[1], through])
		# An explosion tears a hole into the floor below a walkway. Nobody falls in, and nothing stands in the way up on the walkway (the user, 2026-12-30)
		var torn: Array = under.filter(func(d: Vector3i) -> bool: return a.map[Vector2i(d.x, d.z)] == "." and Vector3i(d.x + 1, 1, d.z) in decks)
		var hole: Vector3i = torn[torn.size() / 2]
		var below: Vector3 = a.cell_center(hole.x, hole.z) + Vector3.UP * ground
		var lump: Node3D = a.Holes.Wreck.hole(a, below + Vector3.UP * 0.1)
		await frames(3)
		var blocked := func(high: float) -> bool: return not a.ray(below + Vector3(2, high, 0), below + Vector3.UP * high, a.FENCE).is_empty()
		check(lump and blocked.call(1.0) and not range(8).any(func(k: int) -> bool: return blocked.call(a.rig.HIGH + 0.1 + k * 0.25)), "a hole in the floor has a fence down there, and none on the walkway above")
		lump.queue_free()
		# One on the steel right over you
		empty.call()
		var at: Vector3 = spots["under a walkway"]
		p.position = at
		await frames(2)
		var bird := func() -> Node3D:
			a.spawn_enemy("crow")
			var c = get_nodes_in_group("crows")[-1]
			c.position = at + Vector3(0, 5.5, 0)
			return c if c.has_method("lands_over_you") and c.lands_over_you() else null
		var c = bird.call()
		for i in 90:
			await physics_frame
			stay.call(at)
			if c and c.perched and c.since > 0.3:
				break
		check(c and c.perched and absf(c.middle().y - ground - a.rig.HIGH) < 0.5 and Vector2(c.position.x - at.x, c.position.z - at.z).length() < 2.5, "one comes down on the walkway over your head")
		if c:
			await frames(20)
			aim(p, c.middle())
			p.shots.shoot(p.weapon())
			check(not is_instance_valid(c) or c.health <= 0, "where the player can shoot the crow through the grating")
			empty.call()
			c = bird.call()
			var saw := []
			for i in 60 * 9:
				await physics_frame
				stay.call(at)
				p.rotation.y -= 0.004
				if not is_instance_valid(c): # flown away
					saw.append("gone")
					break
				if c.mood not in saw:
					saw.append(c.mood)
			check(saw.size() > 1, "or the crow drops in from the side, or gives up %s" % [saw])
		# The others
		var tries := {floater = 3, gargoyle = 3, leech = 4, quad = 1, dart = 1, mech = 1}
		var near := 99.0 # the floaters
		for kind: String in tries:
			for name: String in ["under a walkway", "under another"]:
				empty.call()
				at = spots[name]
				p.position = at
				await frames(2)
				var things := []
				for k in tries[kind]:
					if kind in ["floater", "gargoyle"]:
						a.spawn_enemy(kind)
						things.append(get_nodes_in_group("enemies")[-1])
						if kind == "floater": # out of a grave below the steel
							things[-1].position = a.cell_center(under[k * 5].x, under[k * 5].z) + Vector3.UP * ground
							things[-1].rising = 0
						continue
					var e = a.Leech.new() if kind == "leech" else load("res://game/%s.gd" % kind).new()
					e.arena = a
					e.position = at + Vector3(k - 1.5, 0.3, 1) if kind == "leech" else p.camera.global_position - p.basis.z * 0.6
					if kind == "dart":
						e.velocity = -p.basis.z * 11 + Vector3.UP * 1.6
						dummy(a, at - p.basis.z)
					a.game.add_child(e)
					if kind == "mech":
						e.comes_down(e.lands_at(at - p.basis.z * 3))
					elif kind == "leech":
						e.rising = 0.0
						e.ground = ground
						a.alive += 1
					things.append(e)
				for i in 60 * (24 if kind in ["floater", "gargoyle"] else 8):
					await physics_frame
					stay.call(at + (Vector3(sin(i * 0.02) * 5, 0, 0) if kind == "quad" else Vector3.ZERO))
					for e in things:
						if not is_instance_valid(e) or e.is_queued_for_deletion():
							continue
						if kind == "leech" and i % 90 == 5 and e.health > 0 and not e.on and not e.in_hand:
							e.launch(Vector3.FORWARD.rotated(Vector3.UP, i + e.get_index()), 16)
						if kind == "floater":
							near = minf(near, Vector2(e.position.x - at.x, e.position.z - at.z).length())
						watch.call(e, e.belly() if kind == "floater" else e.chest() if kind == "gargoyle" else e.position + Vector3.UP * (0.2 if kind == "leech" else 0.0), "%s %s" % [kind, e.get("mood") if e.get("mood") else ""])
				for e in things:
					if is_instance_valid(e):
						e.free()
		check(near < 1.3, "the bloated get out from under the walkway and over the player's head (%.1f m)" % near)
		check(through.is_empty(), "nothing else that flies goes through one on floor %d either %s" % [here[1], through])
	# And the floor still ends, whatever sits up there.
	empty.call()
	a.tower_seed = no_derrick(a, 3)
	a.go_to_floor(3)
	await frames(30)
	var here: Vector3i = a.rig.rig.decks.keys().filter(func(d): return d.y == 1 and a.map[Vector2i(d.x, d.z)] == ".")[0]
	p.position = a.cell_center(here.x, here.z) + Vector3.UP * a.floor_y(3)
	for e in get_nodes_in_group("enemies"):
		e.free()
	a.alive = 0
	for i in 4:
		a.spawn_enemy("crow")
	a.to_spawn = 0
	a.rest.risen = true # what's left of the dead from before stays on the floor
	var shots := 0
	for i in 60 * 60:
		await physics_frame
		a.to_spawn = 0
		var left := get_nodes_in_group("crows")
		if a.is_cleared() or left.is_empty():
			break
		p.rotation.y += 0.01
		if i % 20 == 0:
			left.sort_custom(func(x, y): return x.position.distance_to(p.position) < y.position.distance_to(p.position))
			p.loadout.fill(p.weapon())
			aim(p, left[0].middle())
			p.shots.shoot(p.weapon())
			shots += 1
	await frames(120)
	check(get_nodes_in_group("crows").is_empty() and a.is_cleared(), "the player can shoot all the crows from under there, and the floor is over (%d shots)" % shots)
	a.free()

# Nobody stands still for good on a rig: a crawler gets out from under a ramp, and a walker gets past the end of a railing. Both jams were rare, and one enemy of a crowd stood there until the
# player came (2027-01-02).
func no_jams() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	var never := []
	var many := 0
	for here: Array in [[861501, 3], [2477, 3], [905298, 16]]:
		a.tower_seed = here[0]
		a.go_to_floor(here[1])
		a.timer = INF
		a.alive = 100
		await frames(10)
		p.set_physics_process(false)
		for r: Dictionary in a.rig.rig.ramps:
			if r.level == 0: # nobody gets under a ramp down a shaft
				continue
			var c: Vector2i = r.top + r.way * 2
			var at: Vector3 = a.cell_center(c.x, c.y) + Vector3.UP * (a.floor_y(here[1]) + 0.02) - Vector3(r.way.x, 0, r.way.y) * 0.3
			var foot: Vector2i = r.top + r.way * 5 # the player stands beyond the low end
			p.position = a.cell_center(foot.x, foot.y) + Vector3.UP * (a.floor_y(here[1]) + 0.05)
			var e = a.make_enemy("walker")
			e.position = at
			a.game.add_child(e)
			a.Wounds.start_legless(e)
			e.rising = 0
			e.position = at
			e.rotation.y = atan2(-r.way.x, -r.way.y)
			e.attack = 999
			many += 1
			for k in 60 * 8:
				await physics_frame
				if a.cell_of(e.position) != c and a.cell_of(e.position) != r.top + r.way:
					break
			if a.cell_of(e.position) in [c, r.top + r.way]:
				never.append([here, r.top, e.position, e.route.slice(0, 3)])
			e.free()
	check(many > 5 and never.is_empty(), "a crawler gets out from under every ramp (%d) %s" % [many, never.slice(0, 3)])
	# The end of an invisible fence on a walkway: thousands of ways past, as the engine moves a body, because only one in hundreds stood still
	a.tower_seed = 861501
	a.go_to_floor(3)
	a.timer = INF
	a.alive = 100
	await frames(10)
	var ground: float = a.floor_y(3) + a.rig.HIGH
	for kind: String in ["walker", "player"]:
		var e: CharacterBody3D = p if kind == "player" else dummy(a, Vector3(23, ground, 5))
		e.set_physics_process(false)
		await physics_frame
		var dice := RandomNumberGenerator.new()
		dice.seed = 7
		var still := {false: 0, true: 0}
		for cured: bool in [false, true]:
			for k in 2000:
				e.position = Vector3(dice.randf_range(22.47, 22.6), ground + 0.0009, dice.randf_range(5.05, 5.9))
				e.velocity = Vector3.ZERO
				e.floor_block_on_wall = true
				var stands := 0
				for n in 240:
					var way := (Vector3(21, 0, 5) - e.position) * Vector3(1, 0, 1)
					if way.length() < 0.7 or stands > 40:
						break
					if cured:
						a.Ways.unsticks(e)
					var want := way.normalized() * (2.1 if e != p else 5.0)
					var was := e.position
					e.velocity = Vector3(move_toward(e.velocity.x, want.x, 0.2167 if e != p else 0.7), e.velocity.y - 0.3, move_toward(e.velocity.z, want.z, 0.2167 if e != p else 0.7))
					e.move_and_slide()
					stands = stands + 1 if e.position.distance_to(was) < 0.0002 else 0
				still[cured] += int(stands > 40)
		check(still[true] == 0, "the %s never stands still for good at the end of a railing (%d of 2000, and %d without the cure)" % [kind, still[true], still[false]])
	a.free()
	await frames(2)
