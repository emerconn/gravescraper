extends "res://test/test_fps.gd"
# The slab: the next floor hangs over the fight on chains, and crushes the whole floor when the player breaks three locks (slab.gd).
# docker run --rm -v "$PWD":/game godot-arm --headless --fixed-fps 60 --script test/test_slab.gd -- slab

func _initialize() -> void:
	await call(OS.get_cmdline_user_args()[0])
	await finish()

func slab2() -> void:
	await rests()
	await kills()
	await gives_back()
	await suit()

func slab3() -> void:
	await rare()
	await towers()

func slab4() -> void:
	await odd(0, 8)

func slab5() -> void:
	await odd(8, 14)

func slab6() -> void:
	await odd(14, ODD.size())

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

# Whether time and sound run as always. Every way out of the slow motion has to give back both.
func as_always() -> bool:
	return Engine.time_scale == 1.0 and AudioServer.playback_speed_scale == 1.0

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
	check(as_always(), "the time runs as always")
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
		check(as_always(), "and the time runs as always")
		a.free()

# In the middle of the slow motion the player dies, goes to another floor, or the whole game is taken apart, as when the player starts again.
func gives_back() -> void:
	for how: String in ["dead", "another floor", "a new game"]:
		var a: Node3D = await new_game()
		await under(a)
		a.player.god = true
		a.player.position = light(a)
		a.slab.cheat(3)
		for i in 600:
			await process_frame
			if AudioServer.playback_speed_scale < 0.7:
				break
		var slow := Engine.time_scale < 1 and AudioServer.playback_speed_scale < 0.7
		match how:
			"dead": a.game_over()
			"another floor": a.go_to_floor(3)
			"a new game": a.free()
		await frames(3)
		check(slow and as_always(), "%s in the middle of the slow motion: time and sound run as always" % how)
		if how != "a new game":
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
	check(a.slab == null and a.wave == 3 and as_always() and a.game.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("slab")).is_empty(), "leaving the floor in the middle of the fall leaves nothing behind")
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

# --- What a player can do wrong in the middle, each on another tower and floor ---

const ODD := ["press", "early", "awe", "flown", "gripped", "ridden", "out", "jumped", "left", "dies", "blast", "shot_late", "empty", "falls_down", "stops", "tied", "in_suit", "pockets"]

func odd(from: int, to: int) -> void:
	var asked := OS.get_cmdline_user_args().slice(1)
	var k := 0
	for what: String in asked if asked else ODD.slice(from, to):
		k = ODD.find(what)
		var a: Node3D = await new_game()
		var tower := 0
		for i in 99: # another tower, and as high as that tower allows
			tower = 7 + (k * 31 + i) * 1009
			if range(9, 20).any(func(n: int) -> bool: return a.Floors.slabbed(tower, n)) or a.Floors.has_slab(tower) and k % 3 == 0:
				break
		var floors := range(8 if k % 3 == 0 else 9, 20).filter(func(n: int) -> bool: return a.Floors.slabbed(tower, n))
		a.player.last.stops()
		a.player.god = true
		await under(a, tower, floors[0])
		print("--- %s, tower %d, floor %d under %s" % [what, tower, floors[0], a.Floors.plan_of(tower, floors[0] + 1)])
		await call(what, a, a.player, a.slab, floors[0])
		Input.action_release("forward")
		Input.action_release("use")
		a.free()

func comes_in(a, kind: String, at: Vector3):
	var e = a.make_enemy(kind)
	e.position = at
	a.game.add_child(e)
	e.unearth()
	a.alive += 1
	return e

# From the blow to a while after the next floor began. The player walks up the steps, and nobody is killed by the test.
func goes_up(a, p, from: int, said: String) -> void:
	var s = a.slab
	a.timer = minf(a.timer, 3.0)
	for i in 60 * 40:
		await physics_frame
		if a.next and a.is_up():
			break
	check(a.next != null, "%s: the floor is cleared (%d alive, %d to come, doomed %s, last %s, how %s)" % [said, a.alive, a.to_spawn, s.doomed.size() if is_instance_valid(s) else 0, p.last.how, p.flight.how])
	await frames(100)
	if not a.next:
		return
	for i in 400: # on both feet
		if p.is_on_floor() and not p.fall.helpless():
			break
		await physics_frame
	var up: int = a.stairs_of(from).up
	var middle_of: Vector2 = a.stairwell(from).get_center()
	if p.position.y < a.floor_y(from + 1) - 0.3:
		p.position = Vector3(middle_of.x + 1.0, a.floor_y(from) + s.LIFT + 0.03, middle_of.y - up * 3.0) if is_instance_valid(s) else a.by_stairs(0, 1.0) + Vector3.UP * (a.floor_y(from) + 0.05)
	p.rotation.y = 0.0 if up < 0 else PI
	Input.action_press("forward")
	for i in 500:
		await physics_frame
		if a.wave > from:
			break
	Input.action_release("forward")
	check(a.wave == from + 1, "%s: the player walks up to floor %d (floor %d, %.1f m)" % [said, from + 1, a.wave, p.position.y - a.floor_y(from + 1)])
	a.timer = 9999.0
	await frames(420)
	settled_in(a, p, said)

# Nothing of the slab is left, and the count of the enemies is right.
func settled_in(a, p, said: String) -> void:
	var left: Array = a.game.get_children().filter(func(n: Node) -> bool: return n.get_script() == a.Slab or n.is_in_group("under_floor"))
	var under_: Array = get_nodes_in_group("enemies").filter(func(e) -> bool: return e.position.y < a.floor_y(a.wave) - 1.5 and e.rising <= 0 and not e.climbs)
	check(left.is_empty() and get_nodes_in_group("under_floor").is_empty() and as_always(), "%s: nothing is left of the slab %s" % [said, left])
	check(a.alive == get_node_count_in_group("enemies") and under_.is_empty(), "%s: %d enemies are counted, %d are there, %s below the floor" % [said, a.alive, get_node_count_in_group("enemies"), under_.map(func(e) -> String: return "%s %s" % [e.kind, e.position])])
	check(p.is_on_floor() and absf(p.position.y - a.floor_y(a.wave)) < 0.3 and not p.holds.now(), "%s: the player stands on floor %d with free hands (%.2f m, %s)" % [said, a.wave, p.position.y - a.floor_y(a.wave), p.holds.now()])

# The player's gun is in the Black Forge when the slab lands on the machine.
func press(a, p, s, n: int) -> void:
	if a.press_stand(): # the floor has one already
		a.press_stand().free()
	var machine = a.yard.stand("pap", "", away(a, 5.0), 0.0, 0.0)
	await frames(5)
	p.loadout.take("rifle")
	p.position = machine.position + Vector3(0, 0.1, 1.2)
	a.cash = 99999
	await frames(40)
	var guns: int = p.guns.size()
	machine.use()
	await frames(20)
	check(machine.press.at >= 0, "press: the machine has the gun")
	p.position = light(a)
	s.cheat(3)
	await falls(a)
	await frames(30)
	check(p.guns.size() == guns and p.guns.all(func(g) -> bool: return not g.has("away")), "press: the slab crushes the machine, and the player has the gun back (%d of %d guns)" % [p.guns.size(), guns])
	await goes_up(a, p, n, "press")

# The floor is cleared before the slab is even built.
func early(a, p, _s, n: int) -> void:
	a.go_to_floor(n)
	a.timer = 9999.0
	print("     ", a.hud.console.run("clear"))
	await frames(500)
	check(a.next != null and (a.slab == null or a.slab.mood != "hangs"), "early: the next floor is there, and no second floor hangs over that floor (%s)" % [a.slab.mood if a.slab else "no slab"])
	p.position = Vector3(light_of(a).x, a.floor_y(n + 1) + 0.1, light_of(a).z - 8.5 * -a.stairs_of(n).up)
	await frames(420)
	check(a.wave == n + 1, "early: the player goes up")
	settled_in(a, p, "early")

# A KABOOM in the middle of the fall, with the player in the light.
func awe(a, p, s, n: int) -> void:
	for i in 6:
		comes_in(a, "walker", away(a, 2.0 + i))
	p.position = light(a)
	s.cheat(3)
	await frames(40)
	a.kaboom()
	await falls(a)
	await goes_up(a, p, n, "KABOOM")

# Something has thrown the player into the air right when the slab hits.
func flown(a, p, s, n: int) -> void:
	comes_in(a, "runner", away(a, 3.0))
	p.position = light(a)
	s.cheat(3)
	while s.t < s.FALLS - 1.2:
		await physics_frame
	a.hud.console.run("throw")
	await frames(20)
	p.camera.rotation.x = 1.4
	a.hud.console.run("throw")
	check(p.flight.how == "flies", "flown: the player is in the air")
	await falls(a)
	for i in 60 * 14: # out over the edge, a hand on the stone, and back up: that ends on the slab
		await physics_frame
		if p.edge.how == "hangs" and i % 20 == 0:
			Input.action_press("jump")
		elif i % 20 == 10:
			Input.action_release("jump")
		if i > 60 and p.flight.how == "" and p.edge.how == "" and p.is_on_floor():
			break
	Input.action_release("jump")
	await frames(30)
	check(p.position.y > a.floor_y(n) + s.LIFT - 0.2, "flown: nobody stays on the floor under the slab (%s)" % (p.position - Vector3.UP * a.floor_y(n)))
	check(not a.over, "flown: the player lives")
	await goes_up(a, p, n, "flown")

# An enemy in the player's left hand, and another one under the slab.
func gripped(a, p, s, n: int) -> void:
	p.position = light(a)
	p.rotation.y = 0
	p.loadout.take("rifle")
	await frames(10)
	var e = comes_in(a, "walker", p.position - p.basis.z * 1.3)
	e.health = 9999
	await frames(3)
	Input.action_press("use")
	await frames(3)
	Input.action_release("use")
	await frames(30)
	check(p.holds.has("throat"), "gripped: the player has an enemy by the throat")
	s.cheat(3)
	await falls(a)
	await frames(60)
	check(is_instance_valid(e) and e.position.y > a.floor_y(n + 1) - 2.2 and e.position.distance_to(p.position) < 2.5, "gripped: the enemy comes along into the hole")
	p.holds.drop("throat")
	await frames(60)
	e.hurt(99999)
	await goes_up(a, p, n, "gripped")

# On the back of a brute, into the light at the last moment.
func ridden(a, p, s, n: int) -> void:
	p.position = light(a)
	p.rotation.y = 0
	await frames(5)
	var b = comes_in(a, "brute", p.position - p.basis.z * 1.7)
	b.rotation.y = 0
	b.health = 3000
	b.speed = 0.0
	await frames(2)
	a.player.grabs.Ride.new(p, b)
	await frames(45)
	check(p.holds.has("ride"), "ridden: the player sits on a brute")
	s.cheat(3)
	for i in 400:
		await physics_frame
		if not s.is_falling():
			break
		if s.t > s.FALLS - 0.4 and is_instance_valid(b) and p.holds.has("ride"):
			b.position = light(a)
	await frames(90)
	check(not a.over and p.position.y > a.floor_y(n + 1) - 2.2, "ridden: the player is in the hole or on the slab (%.1f m)" % (p.position.y - a.floor_y(n + 1)))
	for i in 600:
		await physics_frame
		if not p.holds.has("ride") and p.is_on_floor():
			break
	if is_instance_valid(b) and b.health > 0:
		b.hurt(99999)
	await goes_up(a, p, n, "ridden")

# The player kicks an enemy out of the hole onto the slab. The enemy has to come back or die, or the floor never ends.
func out(a, p, s, n: int) -> void:
	p.position = light(a)
	var e = comes_in(a, "walker", light(a) + Vector3(0, 0, 3))
	e.speed = 0.0
	s.cheat(3)
	await falls(a)
	await frames(30)
	check(is_instance_valid(e) and e.health > 0, "out: an enemy is in the hole")
	var up: int = a.stairs_of(n).up
	e.position = Vector3(light(a).x, a.floor_y(n + 1) + 0.4, light(a).z - up * 9.0)
	e.speed = 1.6
	p.god = true
	var gone := false
	for i in 60 * 30:
		await physics_frame
		if not is_instance_valid(e) or e.health <= 0:
			gone = true
			break
		if s.in_light(e.position) and e.position.y < a.floor_y(n + 1) - 1.0:
			break
	check(gone or s.in_light(e.position), "out: the enemy comes back into the hole, or is dead (%s)" % [e.position - light(a) if not gone else "dead"])
	if not gone:
		e.hurt(99999)
	await goes_up(a, p, n, "out")

# The player gets out of the hole before the fight is over, and walks about on the slab.
func jumped(a, p, s, n: int) -> void:
	p.position = light(a)
	var e = comes_in(a, "walker", light(a) + Vector3(0, 0, 3))
	e.speed = 0.0
	s.cheat(3)
	await falls(a)
	await frames(30)
	var up: int = a.stairs_of(n).up
	p.position = Vector3(light(a).x, a.floor_y(n + 1) + 0.1, light(a).z - up * 9.0)
	p.velocity = Vector3.ZERO
	await frames(240)
	check(not a.over and absf(p.position.y - a.floor_y(n + 1)) < 0.3 and a.wave == n, "jumped: the player stands on the slab while the fight goes on (%.1f m)" % (p.position.y - a.floor_y(n + 1)))
	e.hurt(99999)
	a.timer = 0.0
	await frames(400)
	check(a.wave == n + 1, "jumped: and the next floor begins as soon as the enemy in the hole is dead (floor %d)" % a.wave)
	a.timer = 9999.0
	await frames(300)
	settled_in(a, p, "jumped")

# Other floors by the console, in every mood of the slab.
func left(a, p, _s, n: int) -> void:
	for how: Array in [["arrives", 0, 30], ["one lock", 1, 30], ["falls", 3, 60], ["slow", 3, 205], ["the blow", 3, 222], ["down", 3, 330]]:
		a.go_to_floor(n)
		a.timer = 9999.0
		p.position = light(a)
		for i in 5:
			comes_in(a, "walker", away(a, 2.0 + i))
		if how[0] != "arrives":
			a.slab.cheat(how[1])
		await frames(how[2])
		a.hud.console.run("floor %d" % (n - 1 if how[0] != "down" else n))
		a.timer = 9999.0
		await frames(300)
		if how[0] == "down":
			check(a.slab != null and a.slab.mood in ["arrives", "hangs"] and a.slab.gone.is_empty() and a.level.visible, "left: the same floor again has a new slab")
			a.go_to_floor(2)
			a.timer = 9999.0
			await frames(200)
		p.position = a.by_stairs(0, 3.0) + Vector3.UP * (a.floor_y(a.wave) + 0.05)
		await frames(60)
		settled_in(a, p, "left at " + how[0])

# Crushed, and alone: the run is over at once, and a new run begins as always.
func dies(a, p, s, _n: int) -> void:
	p.god = false
	p.position = away(a, 6.0)
	for i in 5:
		comes_in(a, "walker", away(a, 2.0 + i)).speed = 0.0
	s.cheat(3)
	await falls(a)
	await frames(200)
	check(a.over and as_always(), "dies: the run is over, and the time runs as always")
	check(a.wave == s.number, "dies: nobody clears the floor for a dead player")

# Grenades and a warhead in the hole, with enemies there.
func blast(a, p, s, n: int) -> void:
	p.position = light(a) + Vector3(0, 0, -4)
	for i in 3:
		comes_in(a, ["walker", "runner", "brute"][i], light(a) + Vector3(0, 0, 1 + i * 1.5)).speed = 0.0
	s.cheat(3)
	await falls(a)
	await frames(40)
	for i in 3:
		a.blast(p.position + Vector3(0, 1, 2 + i), 4.0, 300)
		await frames(20)
	a.kaboom()
	await goes_up(a, p, n, "blast")

# The player goes on shooting at the locks when the floor is cleared, and the slab comes down in peace.
func shot_late(a, p, s, n: int) -> void:
	s.cheat(2)
	a.to_spawn = 0
	a.timer = 0.0
	for i in 300:
		await physics_frame
		for c: Dictionary in s.chains if is_instance_valid(s) else []:
			a.wears_down(c.body, c.body.global_position, 500)
	check(a.next != null and not a.over and a.slab == null, "shot_late: the slab comes down in peace all the same")
	await goes_up(a, p, n, "shot_late")

# Nobody has a bullet left: no lock goes, and the fight goes on as on any floor.
func empty(a, p, s, n: int) -> void:
	p.loadout.take("rifle")
	for g: Dictionary in p.guns:
		g.ammo = 0
		g.reserve = 0
	p.position = light(a)
	p.camera.look_at(s.chains[0].body.global_position)
	Input.action_press("shoot")
	await frames(120)
	Input.action_release("shoot")
	p.camera.rotation = Vector3.ZERO
	check(s.gone.is_empty() and s.mood == "hangs", "empty: an empty gun breaks no lock")
	a.to_spawn = 0
	a.timer = 0.0
	await frames(300)
	await goes_up(a, p, n, "empty")

# Off the tower in the middle of the fall, without a hook: one floor down, and back up. The slab is there again, with two broken locks.
func falls_down(a, p, s, n: int) -> void:
	p.god = false
	p.health = p.max_health
	for i in 5:
		comes_in(a, "walker", away(a, 2.0 + i)).speed = 0.0
	p.position = away(a, 4.0)
	s.cheat(3)
	await frames(100)
	a.hud.console.run("fall")
	p.god = true
	for i in 60 * 40: # past the windows and in, or into the grave
		await physics_frame
		if a.over or a.wave < n and not p.last.how and p.is_on_floor():
			break
	print("     floor %d, over %s, %s" % [a.wave, a.over, p.last.how])
	check(as_always() and (a.slab == null or a.over), "falls_down: no slab is left on the floor below")

# The menu in the middle of the slow motion: the menu is as fast as ever, and the fall goes on afterwards.
func stops(a, p, s, n: int) -> void:
	p.position = light(a)
	s.cheat(3)
	for i in 400:
		await physics_frame
		if s.slowed:
			break
	for i in 30:
		await process_frame
	check(Engine.time_scale < 1 and absf(AudioServer.playback_speed_scale - s.SLOW.deep) < 0.01, "stops: the last metres are slow, and all sound has sunk (%.2f)" % AudioServer.playback_speed_scale)
	a.hud.console.show()
	await process_frame
	await process_frame
	await process_frame
	check(paused and as_always(), "stops: the menu is not")
	a.hud.console.hide()
	for i in 20:
		await process_frame
	check(s.slowed and AudioServer.playback_speed_scale < 1, "stops: after the menu the fall is as slow as before")
	s.slowed -= s.SLOW.most + 1
	await process_frame
	await process_frame
	var again := 0
	while s.mood == "falls":
		await process_frame
		again += int(not as_always())
	check(again == 0, "stops: once the slow motion has lasted long enough, time and sound run as always until the blow (%d frames)" % again)
	await goes_up(a, p, n, "stops")

# Ropes from the light to the floor under the slab, and from an enemy to the slab.
func tied(a, p, s, n: int) -> void:
	p.position = light(a) + Vector3(0, 0, -3)
	var here = comes_in(a, "walker", light(a) + Vector3(0, 0, 2))
	var there = comes_in(a, "walker", away(a, 3.0))
	here.speed = 0.0
	there.speed = 0.0
	await frames(3)
	a.ropes.strings([here, 0], [there, 0], 9.0)
	s.cheat(3)
	await falls(a)
	await frames(120)
	check(not is_instance_valid(there) or there.health <= 0, "tied: the enemy under the slab is dead")
	if is_instance_valid(here):
		check(here.position.y > a.floor_y(n + 1) - 2.2, "tied: the rope doesn't drag the enemy in the hole into the ground (%.1f m)" % (here.position.y - a.floor_y(n + 1)))
		here.hurt(99999)
	await goes_up(a, p, n, "tied")

# In the iron coffin, but not in the light.
func in_suit(a, p, s, _n: int) -> void:
	a.hud.console.run("ride")
	for i in 600:
		await physics_frame
		if p.suit and p.suit.worn():
			break
	p.god = false
	p.position = away(a, 5.0)
	s.cheat(3)
	await falls(a)
	await frames(100)
	check(a.over and as_always(), "in_suit: the iron coffin saves nobody outside the light")

# Everything that comes out of a pocket, right before the slab hits.
func pockets(a, p, _s, n: int) -> void:
	for kit: String in ["drone", "kamikaze", "pit", "judge", "apache"]:
		await under(a, a.tower_seed, n)
		p.position = light(a)
		p.velocity = Vector3.ZERO
		for i in 4:
			comes_in(a, "walker", away(a, 2.0 + i)).speed = 0.0
		p.kit.have[0] = kit
		await frames(30)
		a.slab.cheat(3)
		await frames(40)
		Input.action_press("kit1")
		await frames(2)
		Input.action_release("kit1")
		await falls(a)
		await goes_up(a, p, n, kit)

# --- A bot plays ---

func slab7() -> void:
	for turn: int in range(3) if OS.get_cmdline_user_args().size() < 2 else [int(OS.get_cmdline_user_args()[1])]:
		await bot_on(turn)

# A bot fights on a floor under a slab, and gets to the floor after that. On every other tower the bot drops the slab on the crowd, and runs into the light on the bot's own feet.
func bot_on(turn: int) -> void:
	var a: Node3D = await new_game()
	var p = a.player
	a.Floors.picked.clear()
	a.tower_seed = 0
	var from := 8
	for k in range(turn * 40 + 5, 9999):
		var floors := range(8, 14).filter(func(n: int) -> bool: return a.Floors.slabbed(k, n))
		if floors:
			a.tower_seed = k
			from = floors[-1]
			break
	a.go_to_floor(from)
	p.loadout.take("rifle")
	p.endless = true
	p.max_health = 600 # the bot is no good at dodging
	p.health = 600
	var fell := false
	var helped := 0
	for i in 60 * 400:
		await physics_frame
		if p.health < 250 and not a.over:
			p.health = 600
			helped += 1
		if a.over or a.wave > from:
			break
		var s = a.slab
		if s and turn % 2 == 0 and s.mood == "hangs" and s.t > 14 and a.alive > (4 if s.t < 30 else 0):
			s.cheat(3)
			fell = true
		if s and s.is_falling():
			release()
			runs_to(a, p, light(a))
		elif s and s.is_down() and a.next: # up the steps, past the coffins
			Input.action_release("sprint")
			Input.action_release("shoot")
			aim(p, Vector3(light(a).x + 1.0, p.camera.global_position.y, light(a).z + 30.0 * a.stairs_of(a.wave).up))
			Input.action_press("forward")
		else:
			Input.action_release("sprint")
			play(a, i)
		if i % 3600 == 3599:
			print("     minute %d: floor %d, slab %s, next %s, %d alive, %d to come, at %s, edge %s, %s, last %s" % [i / 3600, a.wave, s.mood if is_instance_valid(s) else "none", a.next, a.alive, a.to_spawn, p.position, p.edge.how, a.rush.mood, p.last.how])
			for e in get_nodes_in_group("enemies"):
				print("       %s at %s, ground %.1f, rising %.1f, sees %s, crawls %s, %d steps away" % [e.kind, e.position, e.ground, e.rising, e.sees, e.crawling, a.path(e.position, p.position).size()])
	release()
	check(a.wave == from + 1 and not a.over, "a bot gets through floor %d of tower %d, %s (floor %d, %d alive, %d to come, helped %d times%s)" % [from, a.tower_seed, "under the slab" if fell else "in peace", a.wave, a.alive, a.to_spawn, helped, ", dead" if a.over else ""])
	check(turn % 2 == 1 or fell, "and used the slab")
	if not a.over:
		await frames(300)
		settled_in(a, p, "the bot")
	a.free()

func runs_to(a, p, to: Vector3) -> void:
	var route: Array = a.path(p.position, to, true)
	var next_to: Vector3 = a.cell_center(route[1].x, route[1].y) if route.size() > 2 else to
	aim(p, Vector3(next_to.x, p.camera.global_position.y, next_to.z))
	if Vector2(p.position.x - to.x, p.position.z - to.z).length() > 0.8:
		Input.action_press("forward")
		Input.action_press("sprint")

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
		if OS.get_cmdline_user_args().size() > 3: # with other dice
			seed(int(OS.get_cmdline_user_args()[3]))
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
		var odd: String = ["", "kaboom", "fall", "die", "spawn heap", "last", "breath", "thrown 4", "carry bomb", "ride", "back", "throw", "saddle", "tide", "horde", "raise", "spawn crow 3", "spawn gargoyle 2", "spawn host 3", "spawn leech 2", "spawn necromancer", "spawn brute 3", "edge", "clear", "kill", "burn", "rope crowd", "rope hang", "spawn floater 3", "spawn spitter 4", "spawn climber", "crawlers", "runners"][(k * 7 + turn) % 33]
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
		check(secs < 90 and as_always(), "MAD %d of tower %d, floor %d, %s: nothing hangs" % [k, a.tower_seed, n, odd])
		if not a.over:
			await frames(60)
			check(absi(a.alive - get_node_count_in_group("enemies")) < 2, "MAD %d, %s: the count is right (%d and %d)" % [k, odd, a.alive, get_node_count_in_group("enemies")])
		if a.over:
			a.free()
			a = await new_game()
			p = a.player
	a.free()
