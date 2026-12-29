extends "res://test/test_fps.gd"
# The slab: the next floor hangs over the fight on chains, and crushes the whole floor when the player breaks three locks (slab.gd).
# docker run --rm -v "$PWD":/game godot-arm --headless --fixed-fps 60 --script test/test_slab.gd -- slab

func _initialize() -> void:
	await call(OS.get_cmdline_user_args()[0])
	await finish()

func slab2() -> void:
	await rests()
	await kills()
	await suit()

func slab3() -> void:
	await rare()
	await towers()

# A floor under a slab, with the slab in place and nobody on the way. Floor 8 of a tower that has a slab there, if nothing else is said.
func under(a, tower := 0, n := 8) -> void:
	a.Floors.picked.clear()
	a.tower_seed = tower if tower else range(1, 99).filter(func(t: int) -> bool: return a.Floors.has_slab(t))[0]
	a.go_to_floor(n)
	await frames(3)
	a.timer = 9999.0
	a.slab.cheat(0)
	await frames(2)

func light(a) -> Vector3:
	return Vector3(a.slab.well.get_center().x, a.floor_y(a.wave) + 0.05, a.slab.well.get_center().y)

# A place on open floor, that far from the light.
func away(a, least: float) -> Vector3:
	for at: Vector2i in a.map:
		var spot: Vector3 = a.cell_center(at.x, at.y) + Vector3.UP * (a.floor_y(a.wave) + 0.05)
		if a.map[at] == "." and not a.slab.in_light(spot, least) and not a.path(spot, light(a)).is_empty():
			return spot
	return Vector3.ZERO

# Until the slab has come down, and the time the longest step of slab.gd took.
func falls(a) -> int:
	var most := 0
	for i in 900:
		await physics_frame
		most = maxi(most, a.slab.spent if a.slab else 0)
		if not a.slab or a.slab.is_down():
			break
	return most

func slab() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	await under(a)
	var s = a.slab
	check(s != null and a.goal == null and a.rush.bell == null and a.crane == null, "a slab hangs over floor 8, and nothing else that is big is there")
	check(s.chains.size() == 4 and s.mood == "hangs" and absf(s.here.origin.y - s.HIGH) < 0.5, "four chains hold the slab %.1f m up" % s.here.origin.y)
	# The player shoots a lock.
	p.loadout.take("rifle")
	p.god = true
	p.endless = true
	p.position = Vector3(light(a).x, light(a).y, light(a).z)
	var target: Vector3 = s.chains[0].body.global_position
	await frames(2)
	a.wears_down(s.chains[0].body, target, 200)
	check(s.chains[0].left < 1 and s.chains[0].left > 0.3, "a shot wears a lock down to %.2f" % s.chains[0].left)
	a.hits_wall({what = s.chains[0].body, end = target}, 999.0, Vector3.UP)
	check(s.gone.is_empty(), "a stray shot does nothing to a lock")
	a.wears_down(s.chains[0].body, target, 900)
	a.wears_down(s.chains[0].body, target, 900)
	await frames(60)
	check(s.gone == [0] and s.mood == "hangs" and s.here.origin.y < s.HIGH - 0.2 and s.lean.length() > 0.01, "the first lock goes, the slab drops a little and leans (%.2f m, %.3f)" % [s.here.origin.y, s.lean.length()])
	# Nine enemies on the floor, one of the enemies with the player in the light.
	var others := []
	for i in 9:
		var e = a.make_enemy(["walker", "runner", "brute"][i % 3])
		e.position = away(a, 2.0 + i)
		a.game.add_child(e)
		e.unearth()
		a.alive += 1
		others.append(e)
	var close = a.make_enemy("walker")
	close.position = light(a) + Vector3(0, 0, 3)
	a.game.add_child(close)
	close.unearth()
	a.alive += 1
	var paid: int = a.made
	a.slab.cheat(2)
	check(s.mood == "falls" and a.stage.now() == "slab", "the third lock lets the slab fall")
	await frames(30)
	check(others.all(func(e) -> bool: return not is_instance_valid(e) or e.harks > 0 or e.health <= 0), "every enemy stops and looks up")
	p.position = light(a)
	var most: int = await falls(a)
	check(a.slab == s and s.mood == "down" and p.health > 0, "the player in the light lives")
	check(absf(p.position.y - a.floor_y(9) + 1.7) < 0.2, "and stands in the hole, %.2f m under the next floor" % (a.floor_y(9) - p.position.y))
	check(Engine.time_scale == 1.0, "the time runs as always")
	await frames(60)
	check(s.crushed == 9 and a.made > paid, "nine enemies are crushed and paid ($%d)" % (a.made - paid))
	check(is_instance_valid(close) and close.health > 0 and a.alive == 1 and a.next == null, "the enemy in the light lives, and the floor waits for that enemy (%d alive)" % a.alive)
	check(close.position.y > a.floor_y(9) - 2.0, "and stands beside the player")
	close.hurt(9999)
	for i in 400:
		await physics_frame
		if a.next and a.yard.coffins:
			break
	check(a.next != null and not a.yard.coffins.is_empty(), "then the floor is cleared, and %d coffins stand in the hole" % a.yard.coffins.size())
	await frames(120)
	check(a.yard.coffins.all(func(c) -> bool: return s.in_light(c.global_position) and absf(c.global_position.y - a.floor_y(9) + 1.7) < 0.1), "all of the coffins in the hole, on the ground")
	# Out of the hole, on the player's own feet.
	var up: int = a.stairs_of(8).up
	p.position = light(a) + Vector3(1.0, a.floor_y(9) - 1.65 - light(a).y, 0)
	p.rotation.y = 0.0 if up < 0 else PI
	Input.action_press("forward")
	for i in 400:
		await physics_frame
		if a.wave == 9:
			break
	Input.action_release("forward")
	check(a.wave == 9 and a.slab == null, "the player walks out of the hole, and floor 9 begins (floor %d)" % a.wave)
	await frames(400)
	check(not is_instance_valid(s) and a.to_spawn + a.alive > 0 and a.next == null, "the hole is closed, and %d enemies come" % (a.to_spawn + a.alive))
	check(p.is_on_floor() and absf(p.position.y - a.floor_y(9)) < 0.1, "the player stands on floor 9")
	print("TIME longest step of the slab: %d us" % most)
	a.free()

# Nobody touches the locks: the same slab comes down as the next floor.
func rests() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	await under(a)
	p.god = true
	var s = a.slab
	a.to_spawn = 0
	a.timer = 0.0
	for i in 600:
		await physics_frame
		if a.next:
			break
	check(a.next != null and s.mood == "lowers", "the fight is over, and the slab comes down slowly")
	await frames(300)
	check(a.slab == null and absf(a.next.position.y - a.floor_y(9)) < 0.01 and a.Mason.site_of(a.next).rests, "the next floor lies in the right place")
	check(a.get_tree().get_node_count_in_group("shops") > 5, "the stands are there as always")
	p.position = Vector3(light_of(a).x, a.floor_y(9) + 0.1, light_of(a).z - 8.5 * -a.stairs_of(8).up)
	await frames(200)
	check(a.wave == 9 and a.get_tree().get_node_count_in_group("under_floor") == 0, "and the player goes up as always")
	a.free()

func light_of(a) -> Vector3:
	var c: Vector2 = a.stairwell(a.wave).get_center()
	return Vector3(c.x, 0, c.y)

# A player outside the light is dead, wherever the player stands.
func kills() -> void:
	for how: String in ["far", "near", "god"]:
		var a: Node3D = await new_game()
		var p = a.player
		await under(a)
		p.god = how == "god"
		p.position = away(a, 4.0) if how != "near" else light(a) + Vector3(2.6, 0, 0)
		a.slab.cheat(3)
		await falls(a)
		await frames(5)
		check(a.over == (how == "far"), "%s from the light: the player is %s" % [how, "dead" if a.over else "alive"])
		check(Engine.time_scale == 1.0, "and the time runs as always")
		a.free()

# What can come between: the player hangs over the edge, falls, or comes back with the hook, a warhead lies there, the floor is left in the middle.
func rare() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	# The player falls from the floor with one lock gone, and climbs back up.
	await under(a)
	p.god = true
	a.slab.cheat(1)
	var first: Array = a.slab.gone.duplicate()
	a.player.last.writes_down()
	a.wave = 7
	a.slab.ends()
	a.start_wave()
	a.timer = 9999.0
	await frames(20)
	check(a.slab != null and a.slab.gone == first and a.slab.chains[first[0]].state == "gone", "the broken lock is still broken when the player comes back (%s)" % [a.slab.gone if a.slab else null])
	# Another floor in the middle of the fall, by the console.
	a.slab.cheat(3)
	await frames(100)
	a.go_to_floor(3)
	await frames(60)
	check(a.slab == null and a.wave == 3 and Engine.time_scale == 1.0 and a.game.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("slab")).is_empty(), "leaving the floor in the middle of the fall leaves nothing behind")
	# The player is past the edge when the slab hits, and the hook brings the player back.
	await under(a)
	p.last.stops()
	p.god = false
	p.kit.add("hook")
	p.position = away(a, 4.0)
	var e = a.make_enemy("walker") # in the light, so the floor isn't over at once
	e.position = light(a)
	e.speed = 0.0
	a.game.add_child(e)
	e.unearth()
	a.alive += 1
	a.slab.cheat(3)
	while a.slab.t < 2.4:
		await physics_frame
	var said: String = a.hud.console.run("fall")
	var hooked := false
	for i in 900:
		await physics_frame
		if p.hook.mood == "opens" and not hooked:
			hooked = true
			Input.action_press("use")
			await frames(3)
			Input.action_release("use")
		if a.over or a.slab.is_down() and hooked and not p.edge.how and not p.last.how and p.is_on_floor():
			break
	check(not a.over and a.slab.is_down() and hooked, "the slab doesn't crush a player who falls past the windows, and the player shoots the hook (%s)" % said)
	await frames(60)
	check(not a.over and absf(p.position.y - a.floor_y(9)) < 0.3 and a.wave == 8, "the hook brings the player onto the slab (%.1f m)" % (p.position.y - a.floor_y(9)))
	# An enemy digs down in the hole, and another one climbs onto the old floor.
	var s = a.slab
	e.goes_under(light(a))
	var other = a.make_enemy("walker")
	other.position = away(a, 5.0)
	a.game.add_child(other)
	other.unearth()
	a.alive += 1
	await frames(60)
	check(is_instance_valid(e) and e.position.y > a.floor_y(9) - 2.0 and e.rising <= 0, "an enemy that dug down in the hole is back in the hole")
	check(not is_instance_valid(other) or other.health <= 0, "an enemy that climbed onto the old floor is crushed")
	e.hurt(9999)
	a.timer = 0.0
	for i in 600:
		await physics_frame
		if a.wave == 9:
			break
	check(a.wave == 9, "and the game goes on (floor %d)" % a.wave)
	a.free()

# The slab on many towers: every slab covers the whole floor but the light, and nothing hangs in the light.
func towers() -> void:
	var a: Node3D = await new_game()
	var many := 0
	var bad := []
	var later := 0
	for k in 40:
		var tower: int = 3 + k * 2477
		a.Floors.picked.clear()
		for n in range(5, 40):
			if a.Floors.slabbed(tower, n):
				later += int(n > 8)
				if a.Floors.shell(tower, n) != "open" or a.Goals.of(tower, n) or a.Rush.Bell.hangs(tower, n) or a.Floors.plan_of(tower, n + 1) in ["arena", "crane"]:
					bad.append([tower, n])
		if a.Floors.slabbed(tower, 8) != a.Floors.has_slab(tower) or a.Floors.plan_of(tower, 7) != "crane":
			bad.append([tower, "no slab on floor 8"])
		if k >= 12:
			continue
		var slabs: Array = range(8, 40).filter(func(i: int) -> bool: return a.Floors.slabbed(tower, i))
		if not slabs:
			continue
		var n: int = slabs[k % slabs.size()]
		await under(a, tower, n)
		many += 1
		var s = a.slab
		for at: Vector2i in a.map:
			var spot: Vector3 = a.cell_center(at.x, at.y)
			if a.map[at] != " " and s.cells.has(at) == s.in_light(spot):
				bad.append([tower, n, at])
				break
		for c: Dictionary in s.chains:
			var seen: Dictionary = a.ray(light(a) + Vector3.UP * 1.6, c.body.global_position, a.WORLD)
			if not seen or not seen.collider.has_meta("lock"):
				bad.append([tower, n, "no shot from the light hits the lock", s.chains.find(c), c.body.global_position, seen.get("position"), seen.get("collider")])
	print("     %d slabs above floor 8 in 40 towers" % later)
	check(bad.is_empty(), "%d slabs cover the whole floor, and every lock can be shot from the light %s" % [many, bad.slice(0, 6)])
	a.free()

# In the iron coffin: inside the light the player lives and walks out, and an empty coffin outside the light is scrap.
func suit() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	await under(a)
	p.god = true
	print("     ", a.hud.console.run("ride"))
	for i in 600:
		await physics_frame
		if p.suit and p.suit.worn():
			break
	check(p.suit != null and p.suit.worn(), "the player sits in the iron coffin")
	p.position = light(a)
	p.velocity = Vector3.ZERO
	a.slab.cheat(3)
	await falls(a)
	await frames(30)
	check(not a.over and p.suit != null and absf(p.position.y - a.floor_y(9) + 1.7) < 0.3, "the coffin stands in the hole (%.2f m)" % (p.position.y - a.floor_y(9)))
	a.timer = 0.0
	for i in 400:
		await physics_frame
		if a.next:
			break
	await frames(120)
	p.rotation.y = 0.0 if a.stairs_of(8).up < 0 else PI
	Input.action_press("forward")
	for i in 700:
		await physics_frame
		if a.wave == 9:
			break
	Input.action_release("forward")
	check(a.wave == 9 and p.suit != null, "and walks out of the hole (floor %d, %s)" % [a.wave, p.position])
	a.free()

# By hand, not a suite: thirty slabs in the middle of a real fight, with everything that comes to a bot's mind. Prints what happened, and stops at a floor that never ends.
func mad() -> void:
	var turn := int(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else 0
	seed(turn)
	var a: Node3D = await new_game()
	var p = a.player
	p.loadout.take("rifle")
	for k in range(turn * 7, turn * 7 + 18):
		if OS.get_cmdline_user_args().size() > 2 and k != int(OS.get_cmdline_user_args()[2]): # one alone
			continue
		a.Floors.picked.clear()
		a.tower_seed = 3 + k * 2477
		p.last.stops()
		p.edge.ends()
		p.god = true
		var floors := range(8, 25).filter(func(i: int) -> bool: return a.Floors.slabbed(a.tower_seed, i))
		var n: int = floors[k % floors.size()] if floors else a.Floors.slab_floor(a.tower_seed)
		a.go_to_floor(n)
		await frames(randi_range(30, 900)) # the fight as the fight comes
		if not a.slab:
			print("MAD %d: no slab on floor %d any more" % [k, a.wave])
			continue
		var odd: String = ["", "kaboom", "fall", "die", "spawn heap", "last", "breath", "thrown 4", "carry bomb", "ride", "back"][k % 11]
		if odd == "kaboom":
			a.kaboom()
		elif odd == "breath":
			a.rush.cheat("tide")
		elif odd:
			print("     ", a.hud.console.run(odd).left(60))
		await frames(randi_range(0, 120))
		if a.slab:
			a.slab.cheat(3)
			await frames(randi_range(0, 100))
			if randf() < 0.6 and a.slab and p.is_on_floor():
				p.position = light(a)
		var from: int = a.wave
		var secs := 0
		while secs < 90 and not a.over and a.wave == from:
			await frames(60)
			secs += 1
			if secs > 8:
				for e in get_nodes_in_group("enemies"):
					if a.is_ours(e) and secs % 3 == 0:
						e.hurt(400)
			if secs in [20, 60]:
				print("     %d s: slab %s, last %s, edge %s, at %s, down %s, next %s, timer %.1f, doomed %d, bowing %d, awed %s, rest %s, hook %s" % [secs, a.slab.mood if a.slab else "none", p.last.how, p.edge.how, p.position, p.down, a.next, a.timer, a.slab.doomed.size() if a.slab else 0, get_node_count_in_group("bowing"), a.is_awed(), a.rest.unfinished(), p.hook.mood])
			if a.next and a.is_up() and p.is_on_floor():
				p.position = a.by_stairs(0, -13.5) + Vector3.UP * (a.floor_y(from + 1) + 0.1)
				p.velocity = Vector3.ZERO
		print("MAD %d, floor %d, %s: floor %d after %d s%s%s, %d alive, %d to come, scale %.1f" % [k, n, odd, a.wave, secs, ", dead" if a.over else "", ", STUCK" if secs >= 90 else "", a.alive, a.to_spawn, Engine.time_scale])
		if a.over:
			a.free()
			a = await new_game()
			p = a.player
	a.free()
