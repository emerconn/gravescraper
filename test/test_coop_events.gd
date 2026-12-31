extends "res://test/test_coop.gd"
# Big moments with friends, and a friend who comes in the middle of a big moment. test/coop.sh starts the players: SUITES=tides scripts/test.sh

# The tower next door falls for both, both see the same bridge, each player bursts a pipe, and the bridge falls for both.
func bridges() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	a.player.god = true
	var n: int = a.Goals.Bridge.floor_of(a.tower_seed)
	if who == 0:
		a.go_to_floor(n)
	check(await until(func() -> bool: return a.wave == n and a.goal != null and a.goal.bridge != null, 10), "both are on the floor with the bridge")
	var b = a.goal.bridge
	a.timer = INF
	await wait(1)
	a.player.position = b.middle() - b.out * 7 + b.across * who + Vector3.UP * 0.05
	await all_at("before the fall")
	if who == 0:
		b.begins()
	check(await until(func() -> bool: return b.t > 0, 3), "the first crack, for both")
	FileAccess.open(notes + "/%d.t" % who, FileAccess.WRITE).store_string("%f" % (Time.get_unix_time_from_system() - b.t))
	check(await until(func() -> bool: return b.is_open(), 14), "and the tower lies against the floor for both")
	var from_friend := float(FileAccess.get_file_as_string(notes + "/%d.t" % (1 - who)))
	check(absf(from_friend - float(FileAccess.get_file_as_string(notes + "/%d.t" % who))) < 0.7, "at the same moment")
	if who == 0:
		a.timer = 0.5
	check(await until(func() -> bool: return a.coop.roll.size() >= 5, 14), "enemies come over the bridge for both (%d)" % a.coop.roll.size())
	a.timer = INF
	await wait(1.5)
	var tags: Array = a.coop.roll.keys()
	tags.sort()
	check(await agree("on the bridge", tags), "and both know the same enemies")
	b.strain(who, 0.7, b.look.pipe_at(who))
	b.strain(who, 0.7, b.look.pipe_at(who))
	check(await until(func() -> bool: return b.pipes() == 2 and not b.look.pipes[1 - who].flame.visible, 5), "each player bursts a pipe, and both see both")
	check(b.flees < 0, "two pipes are not enough")
	if who == 1:
		b.strain(2, 0.6, b.look.pipe_at(2))
		b.strain(2, 0.6, b.look.pipe_at(2))
	check(await until(func() -> bool: return b.flees >= 0, 5), "the third pipe, and the bridge gives for both")
	check(await until(func() -> bool: return b.torn >= 0 and a.goal.done, 12), "and tears off for both")
	for k in 80:
		if a.next:
			break
		if who == 0:
			a.slay_all()
		await wait(0.5)
	check(a.next != null and b.torn > 4, "and then the next floor comes for both")
	await all_at("the bridge is gone")

# The giant walks past both towers at the same moment, one hand for both, and a friend who comes later finds the giant where the giant is (colossus.gd).
func giants() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	a.player.god = true
	var c = a.city.colossus
	var n: int = range(12, 23).filter(func(f: int) -> bool: return c.fits(a.tower_seed, f, 3))[0]
	if who == 0:
		a.go_to_floor(n)
	check(await until(func() -> bool: return a.wave == n, 10), "both are on the floor of the hand")
	a.timer = INF
	a.to_spawn = 0
	c.visit = 3
	c.makes(true)
	await all_at("before the visit")
	if who == 0:
		check(c.calls(3) == n, "the giant comes on floor %d" % n)
	check(await until(func() -> bool: return c.t >= 0 and c.visit == 3, 5), "for both")
	c.t = c.BLOCKS * c.PACE + 1.0 + c.t
	var clock: float = Time.get_unix_time_from_system() - c.t
	FileAccess.open(notes + "/%d.t" % who, FileAccess.WRITE).store_string("%f" % clock)
	check(await until(func() -> bool: return is_instance_valid(c.hand) and c.hand.act == "feels", 45), "the hand comes over both edges")
	check(absf(clock - float(FileAccess.get_file_as_string(notes + "/%d.t" % (1 - who)))) < 1.6, "at the same moment")
	if who == 1: # the friend's shots hurt the hand of both
		c.hand.hurts(2, 0.5)
		c.hand.hurts(2, 0.6)
	check(await until(func() -> bool: return c.hand.off[2], 5), "a finger comes off for both")
	await wait(1.0)
	if who == 1: # as a friend who comes in the middle
		var told: Array = c.state()
		c.leaves()
		c.stands()
		await wait(0.2)
		c.hear_state(told)
		check(is_instance_valid(c.hand) and c.hand.off[2] and c.rows.size() == told[3].size() and c.stay == c.NEVER, "a friend who comes later finds the hand without the finger")
	await all_at("a finger is off")
	if who == 0:
		for k in [0, 1]:
			c.hand.hurts(k, 1.0)
	check(await until(func() -> bool: return c.falls >= 0, 16), "with three fingers off the giant falls for both")
	check(await until(func() -> bool: return c.falls >= 99, 20), "and leans there for both")
	await all_at("the giant is dead")

# The floor that hangs from a crane leans the same way for everybody, and drops for everybody.
func hoisted() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	a.player.god = true
	if who == 0:
		a.go_to_floor(7)
	check(await until(func() -> bool: return a.wave == 7 and a.crane != null, 10), "both are on the floor with the crane")
	a.timer = INF
	a.to_spawn = 0
	var c = a.crane
	var mid: Vector3 = c.middle + a.level.position
	check(await until(func() -> bool: return "corner_tally" in a.Sfx.all, 30), "the shared payout sound is ready")
	await all_at("the crane")
	c.mood = "goes"
	c.t = 9.4
	check(await until(func() -> bool: return c.mood == "hangs", 5), "and the floor is out there")
	var mine: Dictionary = c.chains.filter(func(x: Dictionary) -> bool: return x.yours)[0]
	var k: int = c.chains.find(mine)
	a.player.position = mid + mine.way.cross(Vector3.UP) * (who * 4 - 2)
	if who == 0:
		for n in 10:
			var e := put(["walker", "runner"][n % 2], mid + mine.way * (6 + n / 5 * 2) + mine.way.cross(Vector3.UP) * (n % 5 * 2 - 4), n % 2, 0.0)
	await wait(4)
	await all_at("the floor leans")
	var cash: int = a.cash
	leans("the floor leans")
	if who == 0:
		var other := friend_leaning(await noted(1, "lean the floor leans"))
		check(a.lean.far > 3 and a.lean.tip.distance_to(other) < 0.03, "the floor leans the same way for both (%.1f degrees, and %.1f apart)" % [a.lean.far, rad_to_deg(a.lean.tip.distance_to(other))])
	if who == 1: # the player who doesn't lead shoots the chain
		for shot in 8:
			if mine.state == "holds":
				c.strain(k, 0.25, a.level.position + mine.at)
				await wait(0.15)
	check(await until(func() -> bool: return mine.state == "gone", 5), "TWO shoots a chain, and the chain goes for both")
	await wait(1.5)
	leans("the floor drops")
	if who == 0:
		var other := friend_leaning(await noted(1, "lean the floor drops"))
		check(a.lean.far > 18 and a.lean.tip.distance_to(other) < 0.12, "the corner drops for both at once (%.0f degrees, and %.1f apart)" % [a.lean.far, rad_to_deg(a.lean.tip.distance_to(other))])
	check(await until(func() -> bool: return c.gone_down >= 4 and c.falling.get("t", 9.0) >= c.falling.get("ends", 0.0) + 2.2, 12), "%d go down, and both of you see that" % c.gone_down)
	check("corner_tally" in a.heard and a.heard.get("shackle_burst", INF) < a.heard.corner_tally, "both players hear the corner break before the payout")
	var paid: int = a.cash - cash + a.player.edge.owed # a zombie may be hanging out there
	FileAccess.open(notes + "/%d.fell" % who, FileAccess.WRITE).store_string("%d %d" % [c.gone_down, paid])
	await all_at("the zombies fell")
	var fell := range(2).map(func(i: int) -> String: return FileAccess.get_file_as_string(notes + "/%d.fell" % i))
	check(fell[0].get_slice(" ", 0) == fell[1].get_slice(" ", 0) and paid >= c.gone_down * 65, "and both are paid for all the zombies, whichever player shot the chain and whichever player the zombies hunted (%s)" % [fell])
	check(await until(func() -> bool: return c.falling.is_empty(), 15), "and the winch brings the floor up again")
	check(a.coop.roll.size() < 7, "the zombies that stood there are gone (%d of 10 left)" % a.coop.roll.size())
	await same("after the drop")
	check(c.rails.any(func(r: Dictionary) -> bool: return r.gone), "through a railing, broken for both")
	if who == 0:
		a.timer = 0
		a.slay_all()
	check(await until(func() -> bool: return c.mood in ["comes", "lands", "down"], 8), "when all the zombies are dead the crane brings the floor back for both")
	check(await until(func() -> bool: return a.next != null and c.mood == "down", 26), "and the next floor comes for both")
	check(a.mast.winch != null and a.mast.winch.is_clear(), "with the chains out of the way for both")
	await wait(2)

# The next floor comes down on both players (slab.gd): ONE stands in the light, and TWO, who shot the locks, doesn't.
func crushed() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	var n: int = a.Floors.slab_floor(a.tower_seed)
	if who == 0:
		a.go_to_floor(n)
	check(await until(func() -> bool: return a.wave == n and a.slab != null and not a.slab.tasks, 20), "both are under the slab")
	a.timer = INF
	a.to_spawn = 5
	var s = a.slab
	s.cheat(0)
	var light := Vector3(s.well.get_center().x, a.floor_y(n) + 0.05, s.well.get_center().y)
	await all_at("the slab hangs")
	if who == 1: # the player who doesn't lead shoots
		for k in 2:
			for shot in 4:
				a.wears_down(s.chains[k].body, s.chains[k].body.global_position, 200)
				await wait(0.15)
	check(await until(func() -> bool: return s.gone == [0, 1], 6), "TWO shoots two locks, and the locks are gone for both (%s)" % [s.gone])
	var free: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "." and not s.in_light(a.cell_center(c.x, c.y), 2.0) and s.in_light(a.cell_center(c.x, c.y), 9.0))
	if who == 0:
		for k in 6:
			put(["walker", "runner"][k % 2], a.cell_center(free[k * 5].x, free[k * 5].y) + Vector3.UP * a.floor_y(n), k % 2)
		put("walker", light + Vector3(0, 0, 3), 0)
		for e in get_nodes_in_group("enemies"): # or the enemies walk into the light
			e.speed = 0.0
	a.player.position = light if who == 0 else a.cell_center(free[-1].x, free[-1].y) + Vector3.UP * (a.floor_y(n) + 0.05)
	a.player.velocity = Vector3.ZERO
	await wait(1.0)
	for e in get_nodes_in_group("enemies"):
		e.speed = 0.0
	await all_at("the enemies stand there")
	a.player.god = false
	a.player.health = a.player.max_health
	var cash: int = a.cash
	if who == 1:
		for shot in 4:
			a.wears_down(s.chains[2].body, s.chains[2].body.global_position, 200)
			await wait(0.1)
	check(await until(func() -> bool: return s.mood == "falls", 4), "the third lock goes for both")
	check(await until(func() -> bool: return s.is_down(), 6), "and the slab comes down for both")
	a.player.god = true
	await wait(1.2)
	check(a.player.down == (who == 1) and not a.over, "ONE stands in the hole, and TWO is down")
	check(who == 0 or absf(a.player.position.y - a.floor_y(n + 1)) < 0.6 and not s.in_light(a.player.position), "TWO lies on top, beside the hole")
	check(await until(func() -> bool: return a.coop.roll.size() == 1, 5), "six enemies are crushed for both, and one enemy lives (%d)" % a.coop.roll.size())
	check(a.cash - cash >= 6 * 20, "and both are paid ($%d)" % (a.cash - cash))
	await same("after the blow")
	if who == 0:
		a.timer = 0.0
		a.slay_all()
	check(await until(func() -> bool: return a.next != null and not a.yard.coffins.is_empty() and not a.player.down, 8), "the floor is cleared for both, with coffins in the hole, and TWO is up again")
	await all_at("the way is open")
	a.player.position = Vector3(light.x + who * 1.5 - 0.7, a.floor_y(n + 1) + 0.1, light.z - 8.0)
	check(await until(func() -> bool: return a.wave == n + 1 and a.slab == null, 12), "and the next floor begins for both")
	await wait(2.5)
	check(get_nodes_in_group("under_floor").is_empty(), "the hole is closed")

# A friend comes while a lock is gone, and when the slab lies there.
func crushed2() -> void:
	await friends_join([
		["a lock is gone", under_slab(), func() -> void:
			a.slab.cheat(1)
			await wait(0.5)],
		["the slab lies there", under_slab(), func() -> void:
			a.slab.cheat(0)
			var e = put("walker", Vector3(a.slab.well.get_center().x, a.floor_y(a.wave), a.slab.well.get_center().y + 2), 0, 0.0)
			a.slab.cheat(3)
			await until(func() -> bool: return a.slab.is_down(), 8)
			await wait(2)]])

# A friend comes while the slab is still on the way, and in the middle of the fall.
func crushed3() -> void:
	await friends_join([
		["the slab arrives", under_slab(), func() -> void:
			while a.slab.tasks:
				await physics_frame
			var waits := func() -> void:
				while a.slab and a.coop.mates.is_empty():
					a.slab.t = 2.0
					await physics_frame
			waits.call()],
		["the slab falls", under_slab(), func() -> void:
			a.slab.cheat(0)
			for i in 3:
				put("walker", Vector3(a.slab.well.get_center().x + 6, a.floor_y(a.wave), a.slab.well.get_center().y - 2 + i * 2), 0, 0.0)
			a.player.position = a.slab.safe_place()
			a.slab.cheat(3)
			var waits := func() -> void:
				while a.slab and a.coop.mates.is_empty():
					a.slab.t = minf(a.slab.t, 0.6)
					await physics_frame
			waits.call()]])

# Nobody gets into the light: all players go down together, and the slab stays behind. The next time ONE leaves in the middle of the fall, and TWO finishes the floor alone.
func crushed4() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	var n := under_slab()
	if who == 0:
		a.go_to_floor(n)
	check(await until(func() -> bool: return a.wave == n and a.slab != null and not a.slab.tasks, 20), "both are under the slab")
	a.timer = INF
	a.slab.cheat(0)
	var light: Vector3 = a.slab.safe_place()
	var free: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "." and not a.slab.in_light(a.cell_center(c.x, c.y), 2.0) and a.slab.in_light(a.cell_center(c.x, c.y), 9.0))
	if who == 0:
		for k in 4:
			put("walker", a.cell_center(free[k * 5].x, free[k * 5].y) + Vector3.UP * a.floor_y(n), k % 2, 0.0)
	await wait(1.0)
	await all_at("the slab hangs")
	a.player.god = true
	a.player.position = light + Vector3(who - 0.5, 0, 0)
	if who == 0:
		a.slab.cheat(3)
	check(await until(func() -> bool: return a.slab.is_falling(), 4), "the slab falls for both")
	if who == 0: # the player who leads is gone
		await wait(1.0)
		a.free()
		a = null
		Coop.Net.leave()
		return
	check(await until(func() -> bool: return a.coop == null, 30), "ONE has left")
	check(await until(func() -> bool: return a.slab and a.slab.is_down(), 6) and not a.over, "TWO stands in the hole, alone")
	a.timer = 0.0
	check(await until(func() -> bool: return a.next != null, 25), "the floor is cleared for the player who is left (%d alive, %d there, doomed %d, unsure %d)" % [a.alive, get_node_count_in_group("enemies"), a.slab.doomed.size(), a.slab.unsure.size()])
	await wait(1.0)
	a.player.position = Vector3(light.x, a.floor_y(n + 1) + 0.1, light.z - 8.0)
	check(await until(func() -> bool: return a.wave == n + 1 and a.slab == null, 12), "and the next floor begins")
	check(a.alive == get_node_count_in_group("enemies"), "with the right number of enemies (%d and %d)" % [a.alive, get_node_count_in_group("enemies")])

# Nobody gets into the light: all players go down, and all fall together or lose together. No slab stays behind.
func crushed5() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	var n := under_slab()
	if who == 0:
		a.go_to_floor(n)
	check(await until(func() -> bool: return a.wave == n and a.slab != null and not a.slab.tasks, 20), "both are under the slab")
	a.timer = INF
	a.slab.cheat(0)
	await all_at("the slab hangs")
	var far: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "." and not a.slab.in_light(a.cell_center(c.x, c.y), 5.0))
	a.player.position = a.cell_center(far[who * 9].x, far[who * 9].y) + Vector3.UP * (a.floor_y(n) + 0.05)
	a.player.god = false
	a.player.health = 100
	if who == 0:
		put("walker", light_there() + Vector3(0, -1.2, 2), 0, 0.0)
		a.slab.cheat(3)
	check(await until(func() -> bool: return a.player.down or a.over, 9), "the slab crushes both")
	check(await until(func() -> bool: return a.over or a.wave < n and a.player.last.how == "", 60), "and the climb is over, or goes on one floor further down (floor %d, over %s, last %s)" % [a.wave, a.over, a.player.last.how])
	check(Engine.time_scale == 1.0 and AudioServer.playback_speed_scale == 1.0 and (a.over or a.slab == null), "and no slab is left")

func light_there() -> Vector3:
	return a.slab.safe_place()

func leans(at: String) -> void:
	var f := FileAccess.open(notes + "/%d.lean %s" % [who, at], FileAccess.WRITE)
	f.store_string(var_to_str({tip = a.lean.tip}))
	f.close()

func friend_leaning(of: Dictionary) -> Vector3:
	return of.get("tip", Vector3.INF)

# A tide is the same for everybody, and so is the last one.
func tides() -> void:
	await in_order([0, 1])
	await enter_room(false)
	var p = a.player
	var c = a.coop
	var R = a.rush
	a.timer = INF
	p.god = true
	if who == 0:
		a.tower_seed = no_derrick(a, 3)
		a.go_to_floor(3)
	check(await until(func() -> bool: return a.wave == 3, 10), "both are on a rig")
	a.timer = INF
	R = a.rush
	await wait(1)
	p.position = a.stairs_foot() - Vector3.UP * 1.5 + Vector3(0, 0, who * 1.5)
	await all_at("there")
	for k in 2: # one zombie for each player
		if who == 0:
			var e = put("walker", p.position + Vector3(4, 0, 2 - k * 3), k, 0.0)
	await wait(0.5)
	if who == 0:
		a.rare.clear()
		a.to_spawn = 12
		R.mood = "lull"
		R.breathe_in(8)
		a.timer = 0.0
	check(await until(func() -> bool: return R.dark, 8), "the floor breathes in for both")
	await wait(1.6)
	check(R.dusk > 0.4 and R.hush > 0.9 and R.lamps.any(func(l): return l.out), "the floor gets dark (%.2f) and still" % R.dusk)
	check(get_nodes_in_group("enemies").filter(func(e): return e.lives_here() and e.rising <= 0).all(func(e): return e.harks > 0), "every zombie that hunts this player listens")
	check(await until(func() -> bool: return R.mood == "tide", 8), "and then the zombies come")
	await wait(4)
	FileAccess.open(notes + "/%d.lamps" % who, FileAccess.WRITE).store_string(var_to_str([R.lamps.map(func(l): return l.out), R.side.snappedf(0.01), c.roll.size()]))
	await all_at("in the dark")
	var other: Array = str_to_var(FileAccess.get_file_as_string(notes + "/%d.lamps" % (1 - who)))
	check(other[0] == R.lamps.map(func(l): return l.out) and other[0].has(true) and other[1] == R.side.snappedf(0.01) and other[2] >= 8, "the same lamps are out, and the zombies come from the same side %s" % [other])
	check(c.roll.values().any(func(e): return c.mine(e)) and c.roll.values().any(func(e): return not c.mine(e)), "zombies for both players")
	if who == 1: # what a player is told who comes now
		var was: Array = R.lamps.map(func(l): return l.out)
		var s: Dictionary = bytes_to_var(var_to_bytes(R.state()))
		R.relight()
		R.settle()
		R.mood = ""
		R.hear_state(s)
		check(R.dark and R.mood == "tide" and R.lamps.map(func(l): return l.out) == was and c.roll.values().any(func(e): return e.storms), "a player who comes in the middle of the tide stands in the same dark")
	if who == 0:
		a.to_spawn = 0
		c.net.tell("wave", [3, 0])
		await wait(0.5)
	# All zombies but one, and the last zombie has all the rage
	await all_at("nearly")
	a.rest.risen = true # what lies about doesn't hold up the end
	if who == 0:
		for e in c.roll.values().slice(1):
			a.slay(e)
	check(await until(func() -> bool: return is_instance_valid(R.last_one) and R.last_one.final, 25), "both see who's last")
	check(await until(func() -> bool: return not R.dark, 5) and is_instance_valid(R.ember), "with a light on the last zombie")
	await wait(2.0)
	if is_instance_valid(R.last_one) and c.mine(R.last_one):
		check(R.last_one.speed > 3 and R.last_one.frenzy > 0, "the machine of the player that the last zombie hunts moves the last zombie (%.1f)" % R.last_one.speed)
	await all_at("last")
	if who == 1 and is_instance_valid(R.last_one):
		a.slay(R.last_one)
	check(await until(func() -> bool: return a.next != null, 8), "the floor is over for both")
	await all_at("over")
	await wait(0.5)

# The bell, rung by the player who didn't make the room, and the zombies over the stairs.
# The floor breaks away under both players (freefall.gd): both fall together, see the same enemies, and land together.
func plunge() -> void:
	await in_order([0, 1])
	await enter_room(false)
	var p = a.player
	var f = a.freefall
	a.timer = INF
	p.god = true
	if who == 0:
		a.go_to_floor(13)
	check(await until(func() -> bool: return a.wave == 13 and not a.next, 10), "both are on floor 13")
	a.timer = INF
	await empty_floor()
	p.position = a.cell_center(9, 8) + Vector3(who * 3 - 1.5, a.floor_y(13) + 0.05, 0)
	p.velocity = Vector3.ZERO
	await wait(0.5)
	if who == 0:
		for n in 10:
			put(["walker", "runner"][n % 2], a.cell_center(9, 8) + Vector3(n % 5 * 1.6 - 3.2, a.floor_y(13), -4.0 - n / 5 * 1.6), n % 2)
		a.to_spawn = 8
	check(await until(func() -> bool: return a.alive == 10, 8), "ten enemies are there (%d)" % a.alive)
	await all_at("the crowd")
	if who == 0:
		check(f.goes(), "the floor cracks")
	check(await until(func() -> bool: return f.how == "falls", 12), "the floor breaks for both")
	await wait(2.5)
	var m: Node3D = a.coop.mates.values()[0]
	check(m.visible and m.aloft == 2 and m.position.distance_to(p.position) < 14 and m.position.y > a.floor_y(13) + 6, "the friend falls beside the player (%.1f m, %s and %s, %d)" % [m.position.distance_to(p.position), (p.position - f.middle).snappedf(0.1), (m.position - f.middle).snappedf(0.1), m.aloft])
	var up: Array = a.coop.roll.values().filter(func(e: Node3D) -> bool: return e.position.y > a.floor_y(13) + 5)
	check(up.size() >= 9, "and the enemies fall for both (%d of %d)" % [up.size(), a.coop.roll.size()])
	check(await until(func() -> bool: return f.clinging().size() > 0, 12), "an enemy gets hold of each player")
	check(await until(func() -> bool: return f.how == "", 24), "both land")
	await all_at("landed")
	await wait(3.0)
	check(a.wave == 13 and p.is_on_floor() and a.is_roof(p.position) and absf(m.position.y - a.floor_y(13)) < 2.5, "and both stand on what is left of the floor")
	check(a.to_spawn == 0 and str(a.map.keys().size()) == str(a.Floors.generate(a.tower_seed, 13).size()), "the same floor for both")
	await same("after the fall")
	a.timer = 0.0
	for k in 15:
		for tag: int in a.coop.roll.keys():
			var e = a.coop.roll[tag]
			if is_instance_valid(e) and a.coop.mine(e):
				e.hurt(99999)
		if await until(func() -> bool: return a.next != null, 2):
			break
	check(a.next != null, "with every enemy dead the next floor comes down for both (%d, %d, %s, %s, %.1f)" % [a.alive, a.to_spawn, a.freefall.how, a.rest.unfinished(), a.awe])

# TWO sits in the iron coffin when the floor breaks, and ONE leaves in the middle of the fall.
func plunge2() -> void:
	await in_order([0, 1])
	await enter_room(false)
	var p = a.player
	var f = a.freefall
	a.timer = INF
	p.god = true
	if who == 0:
		a.go_to_floor(13)
	check(await until(func() -> bool: return a.wave == 13 and not a.next, 10), "both are on floor 13")
	a.timer = INF
	await empty_floor()
	p.position = a.cell_center(9, 8) + Vector3(who * 6 - 3, a.floor_y(13) + 0.05, 0)
	p.velocity = Vector3.ZERO
	if who == 1:
		var coffin = p.Kit.Mech.new()
		coffin.arena = a
		a.game.add_child(coffin)
		p.kit.flying.append(coffin)
		coffin.comes_down(coffin.lands_at(p.position + Vector3(0, 0, -3)))
		check(await until(func() -> bool: return coffin.mood == "open", 9), "an iron coffin stands there")
		coffin.board()
		check(await until(func() -> bool: return p.suit != null and p.suit.worn(), 9), "TWO sits in the iron coffin (%s)" % coffin.mood)
	await all_at("in the coffin")
	if who == 0:
		for n in 8:
			put(["walker", "runner"][n % 2], a.cell_center(9, 8) + Vector3(n % 4 * 1.6 - 3.2, a.floor_y(13), -4.0 - n / 4 * 1.6), n % 2)
		a.to_spawn = 9
		check(f.goes(), "the floor cracks")
	check(await until(func() -> bool: return f.how == "falls", 12), "the floor breaks for both")
	await wait(1.5)
	check(p.suit == null and p.holds.has("airborne") and p.position.y > a.floor_y(13) + 6, "and both fall, without the coffin (%s, %.1f m)" % [p.holds.now(), p.position.y - a.floor_y(13)])
	await all_at("in the air")
	if who == 0:
		a.free()
		a = null
		goes()
		await until(func() -> bool: return FileAccess.file_exists(notes + "/done"), 60)
		return
	check(await until(func() -> bool: return a.coop == null or a.coop.leads(), 20), "TWO is alone now")
	check(await until(func() -> bool: return f.how == "", 26), "and lands")
	await wait(3.0)
	var there := get_nodes_in_group("enemies").filter(func(e: Node) -> bool: return e.health > 0 and not e.is_queued_for_deletion())
	check(a.to_spawn == 0 and a.alive == there.size() and p.is_on_floor() and a.is_roof(p.position), "every enemy counts (%d of %d, %d to come)" % [there.size(), a.alive, a.to_spawn])
	var coffins := get_nodes_in_group("drones").filter(func(d: Node) -> bool: return d.has_method("board"))
	check(coffins.size() == 1 and coffins[0].mood == "open" and a.map.get(a.cell_of(coffins[0].position)) == "." and absf(coffins[0].position.y - a.floor_y(13)) < 0.5, "the iron coffin stands in the crater (%s)" % [coffins.map(func(d: Node) -> String: return "%s %s" % [d.mood, d.position])])
	a.timer = 0.0
	for k in 20:
		for e in get_nodes_in_group("enemies"):
			if e.health > 0:
				e.hurt(99999)
		if await until(func() -> bool: return a.next != null, 1):
			break
	check(a.next != null, "and the next floor comes down (%d, %d, %s, %s)" % [a.alive, a.to_spawn, a.rush.mood, a.rest.unfinished()])
	FileAccess.open(notes + "/done", FileAccess.WRITE).close()

func called() -> void:
	await in_order([0, 1])
	await enter_room(false)
	var p = a.player
	var c = a.coop
	var R = a.rush
	a.timer = INF
	p.god = true
	if who == 0:
		a.tower_seed = no_derrick(a, 3)
		a.go_to_floor(3)
	check(await until(func() -> bool: return a.wave == 3 and not a.next and a.rush.bell != null and not a.rush.bell.rung, 10), "both are on a floor with a bell")
	a.timer = INF
	await wait(1.2)
	if who == 0:
		a.rare.clear()
		a.to_spawn = 12 # with fewer than half the bell would be dumb
		c.net.tell("wave", [3, 12])
		a.timer = 0.0
		R.mood = "calm"
		R.left_in = 0
		R.t = -30.0 # no tide comes without the bell
	await all_at("quiet")
	await wait(0.4)
	if who == 1:
		R.bell.struck(R.bell.middle(), Vector3.RIGHT)
	check(await until(func() -> bool: return R.bell.rung and R.bell.left > 5, 3), "TWO rings the bell, and the bell swings for both (%.1f s)" % R.bell.left)
	check(a.to_spawn > 12, "and both know that there are more now (%d)" % a.to_spawn)
	check(await until(func() -> bool: return a.to_spawn == 0 and c.roll.size() >= 10, 14), "and all the zombies come (%d)" % c.roll.size())
	await wait(1)
	await all_at("called")
	for i in 60:
		if a.next:
			break
		if who == 0:
			for e in c.roll.values():
				if e.rising <= 0:
					a.slay(e)
		await wait(0.1)
	check(await until(func() -> bool: return a.next != null, 5), "the zombies are dead in time")
	await wait(0.5)
	check(R.won and a.yard.picks == 2, "and each may take one more coffin (%d)" % a.yard.picks)
	# And over the stairs. The seed says that zombies walk there; here the test makes sure
	if not R.above.stay:
		R.above.begin(3, 4.5, true)
	p.position = a.by_stairs(0, 3.4 + who) + Vector3.UP * (a.floor_y(3) + 0.05)
	check(await until(func() -> bool: return R.above.waiting() >= 2, 26), "both see the zombies over the stairs (%d)" % R.above.waiting())
	await wait(3)
	check(a.alive == R.above.waiting() and c.roll.values().all(func(e): return e.pieces[1].node.global_position.y < a.floor_y(4) + 1.0 and e.pieces[1].node.global_position.y > a.floor_y(4) - 1.9), "bent over the edge %s" % [c.roll.values().map(func(e): return snappedf(e.pieces[1].node.global_position.y - a.floor_y(4), 0.01))])
	await all_at("under the zombies")
	var many: int = c.roll.size()
	if who == 1:
		a.slay(R.above.there[0].zombie)
	check(await until(func() -> bool: return c.roll.size() == many - 1 and a.next != null, 4), "one shot down is gone for both")
	await all_at("one less")
	a.timer = INF
	p.position = a.cell_center(a.STAIRS[0].cells.position.x + who, a.STAIRS[0].cells.position.y - 1) + Vector3.UP * (a.floor_y(4) + 0.05)
	p.velocity = Vector3.ZERO
	check(await until(func() -> bool: return a.wave == 4, 9), "the players go up together")
	await wait(1)
	check(c.roll.values().all(func(e): return not e.lurks) and c.roll.size() >= many - 1, "and the zombies from over the stairs are the first of the next floor (%d)" % c.roll.size())
	await wait(1)

# ONE rings a dead boss's bell, and the bell counts for everybody. ONE runs, and TWO stays there, and TWO's line breaks meanwhile.
func bells() -> void:
	await in_order([0, 1])
	await enter_room()
	a.timer = INF
	a.player.god = true
	await dead_boss()
	check(await until(func() -> bool: return is_instance_valid(a.toll) and a.toll.up >= 1, 12), "the bell hangs there for both")
	await all_at("hung")
	if who == 1:
		a.toll.struck(Vector3.FORWARD)
	check(await until(func() -> bool: return a.toll.strokes == 1, 5), "both hear the first stroke")
	await all_at("one")
	await wait(1.2)
	if who == 0:
		a.toll.struck(Vector3.FORWARD)
	check(await until(func() -> bool: return a.collapse != null, 5), "and the second blow ends the tower for both")
	var c = a.collapse
	if who == 0:
		var said: Dictionary = await run_down(a, a.player)
		check(c.how == "out", "ONE gets out (%s, floor %d, %.0f s)" % [c.how, a.wave, said.steps / 60.0])
		check(await until(func() -> bool: return c.fates.get(1) == false, 60), "and hears that TWO is buried")
		check(await until(func() -> bool: return c.settled(), 10), "then the players can climb again")
	else:
		a.player.god = false
		await wait(2)
		a.coop.net.line.close()
		check(await until(func() -> bool: return a.coop.frozen(), 5), "TWO's line breaks, and the game stands still")
		check(await until(func() -> bool: return a.coop.net.is_in() and not a.coop.frozen(), 25), "the line is back, and the tower goes on coming down")
		check(await until(func() -> bool: return c.how == "buried", 90), "TWO stayed, and is buried")
		check(await until(func() -> bool: return c.fates.get(0) == true, 90), "and hears that ONE got out")
	await all_at("over")

func dead_boss() -> void:
	if who == 0:
		a.go_to_floor(5)
	check(await until(func() -> bool: return a.wave == 5, 10), "on floor 5")
	a.timer = INF
	a.to_spawn = 0
	a.boss_due = false
	await wait(1.0)
	if who == 0:
		for e in a.coop.roll.values():
			e.free()
		a.coop.roll.clear()
		a.floor_cleared()

# TWO opens the link while ONE is on the way down: nobody waits for TWO, who comes along to the next tower.
func late() -> void:
	if who == 0:
		a = load("res://game/arena.tscn").instantiate()
		a.need_mouse = false
		a.tower_seed = 77
		a.Gore.at_once = true
		root.add_child(a)
		current_scene = a
		await frames(3)
		await until(func() -> bool: return a.coop.leads(), 10)
		a.player.god = true
		await dead_boss()
		check(await until(func() -> bool: return is_instance_valid(a.toll) and a.toll.up >= 1, 12), "the bell hangs there")
		a.toll.struck(Vector3.FORWARD)
		await wait(1.0)
		a.toll.struck(Vector3.FORWARD)
		check(a.collapse != null, "ONE rings the bell")
		FileAccess.open(notes + "/rung", FileAccess.WRITE).close()
		var c = a.collapse
		await run_down(a, a.player)
		check(c.how == "out", "and gets out (%s)" % c.how)
		check(await until(func() -> bool: return a.coop.net.others().size() == 1, 30), "TWO has come meanwhile")
		check(await until(func() -> bool: return c.settled(), 10), "ONE needn't wait for a player who never ran")
		a.coop.start_again()
		await wait(1)
	else:
		await until(func() -> bool: return FileAccess.file_exists(notes + "/rung"), 100)
		await wait(1)
		a = await new_game(false)
		current_scene = a
		check(await until(func() -> bool: return a.coop.net.is_in(), 20) and a.coop.waiting, "TWO waits for the next tower")
	check(await until(func() -> bool: return is_instance_valid(current_scene) and current_scene.coop and not current_scene.coop.waiting and not current_scene.over and not current_scene.collapse, 90), "and both players are in the next tower")
	a = current_scene
	await all_at("the next one")

# TWO comes in the middle of each event, and has all of the event, as far as the event is: [what the event is called, on which floor, how ONE gets there].
func amid() -> void:
	await friends_join([
		["the first tide", 1, func() -> void:
			await until(func() -> bool: return a.rush.mood == "calm", 5)
			a.timer = 0.0
			a.rush.cheat("tide")
			await until(func() -> bool: return a.rush.mood == "tide", 8)],
		["the first breath", 1, func() -> void:
			a.timer = 0.0
			a.rush.cheat("tide")
			await until(func() -> bool: return a.rush.dark, 8)
			a.timer = INF],
		["the bell", plain(6), func() -> void:
			a.timer = 0.0
			a.rush.cheat("bell")
			await wait(1.0)],
		["a won bell", plain(6), func() -> void:
			a.timer = 0.0
			a.to_spawn = 2
			a.rush.cheat("bell")
			for i in 300:
				if a.next:
					break
				a.slay_all()
				await wait(0.1)],
		["over the stairs", plain(6), func() -> void:
			a.floor_cleared()
			if not a.rush.above.stay:
				a.rush.above.begin(3, 4.5, true)
			await until(func() -> bool: return a.rush.above.waiting() > 0, 15)],
		["the last one", plain(6), func() -> void:
			a.to_spawn = 0
			put("walker", a.player.position + Vector3(0, 0, 4), 0)
			await wait(0.3)
			a.rush.cheat("last")],
		["zombies thrown off the edge", plain(6), func() -> void:
			a.debt.owe(8)
			a.debt.forecast()
			a.to_spawn = 0
			put("walker", a.player.position + Vector3(0, 0, 4), 0, 0.0)
			a.timer = 0.0
			a.debt.left = 0
			check(await until(func() -> bool: return a.debt.phase == "hush", 6), "the zombies are on the way")],
		["lamps that lightning has hit", 3, func() -> void:
			var hung: Array = a.level.get_children().filter(func(l: Node) -> bool: return l is OmniLight3D and l.has_meta("shine"))
			for l: OmniLight3D in hung.slice(0, 2):
				a.city.bolt.smash(l)
			await wait(0.3)
			check(hung.size() > 1 and a.city.bolt.smashed.size() == 2, "lightning has hit 2 of %d lamps" % hung.size())],
		["friendly zombies", plain(6), func() -> void:
			var me = a.player
			a.Feud.raises(a, func() -> Vector3: return me.position + Vector3.UP * 2)
			check(await until(func() -> bool: return a.coop.pals.size() == 3 and a.coop.pals.values().all(func(e) -> bool: return e.rising <= 0), 12), "three friendly zombies are up")
			a.coop.pals.values()[0].sever(3, Vector3.UP)
			await wait(0.4)],
	])

func amid2() -> void:
	await friends_join([
		["one generator runs", 4, func() -> void:
			a.goal.shares[1] = 1.0
			a.goal.runs(1)
			await wait(1)],
		["the current is back", 4, func() -> void:
			for k in 24:
				put("walker", a.player.position + Vector3(k % 6 - 3, 0, 4 + k / 6), 0)
			for i in 3:
				a.goal.shares[i] = 1.0
				a.goal.runs(i)
			a.goal.finish()
			await wait(0.7)
			a.goal.next_kill = INF], # the friend needs more than four seconds to come, and then one enemy died after another while both games were compared
		["the drill", with_goal("drill"), func() -> void:
			a.goal.shares[0] = 0.5
			await wait(0.5)],
		["the marked", with_goal("marked"), func() -> void:
			for k in 2:
				var e = put("walker", a.player.position + Vector3(k, 0, 4), 0)
				a.goal.mark(e)
			await wait(0.3)
			a.slay(a.coop.roll.values()[0])
			await wait(0.3)],
		["valves on a rig", with_goal("blowout"), func() -> void:
			for i in 2:
				for k in a.goal.Valves.NOTCHES:
					a.goal.pull(i)
			await wait(0.5)],
		["a derrick that falls", with_goal("blowout", "vent"), func() -> void: # with crates that don't burn, or the fire goes on while both games are compared
			a.goal.shares.fill(1.0)
			await wait(1.5)
			a.goal.next_kill = INF],
		["the crane goes", 7, func() -> void:
			await until(func() -> bool: return a.crane.mood == "goes" and a.crane.t > 2, 9)],
		["a corner is down", 7, func() -> void:
			await until(func() -> bool: return a.crane.mood == "goes", 9)
			a.crane.t = 9.7
			await until(func() -> bool: return a.crane.mood == "hangs", 3)
			var k: int = range(4).filter(func(i: int) -> bool: return a.crane.chains[i].yours)[0]
			a.crane.strain(k, 1.0, a.level.position + a.crane.chains[k].at)
			await until(func() -> bool: return not a.crane.falling.is_empty(), 4)],
		["the crane comes home", 7, func() -> void:
			await until(func() -> bool: return a.crane.mood == "goes", 9)
			a.crane.t = 9.7
			await until(func() -> bool: return a.crane.mood == "hangs", 3)
			a.crane.home()],
		["a blackout", 2, func() -> void: await wait(0.3)],
		["holes in the walls", 2, func() -> void:
			await until(func() -> bool: return a.level.has_meta("dressed"), 9)
			var walls: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "#" and a.holes.may_fall(c))
			var at: Vector3 = a.cell_center(walls[0].x, walls[0].y) + Vector3.UP * (a.level.global_position.y + 1.2)
			a.holes.shot(at + Vector3.RIGHT, 0.6, Vector3.LEFT)
			a.holes.falls(walls[-1], Vector3.LEFT)
			await wait(0.4)
			check(a.holes.gone.size() > 0 and a.map[walls[-1]] == ".", "a wall has holes, and another wall is down")],
		["a fire", 2, func() -> void:
			await until(func() -> bool: return a.level.has_meta("dressed"), 9)
			var pews: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "c" and a.blaze.what(c) != "")
			check(pews.size() > 1 and a.blaze.catches(pews[0], a.blaze.spot(pews[0]) + Vector3.UP, 99), "a pew burns (%d pews)" % pews.size())
			await wait(3.0)
			a.blaze.catches(pews[-1], a.blaze.spot(pews[-1]) + Vector3.UP, 99)
			await wait(0.4)],
		["the horde", 16, func() -> void:
			a.horde.prepare()
			await until(func() -> bool: return a.horde.is_ready() and a.level.has_meta("dressed"), 20)
			a.goal = null
			a.rush.tides = 2
			a.rush.tide = 1
			a.timer = 0.0
			var said: String = a.rush.cheat("horde")
			check(a.horde.is_there(), "the horde comes (%s)" % said)
			await wait(1.0)
			a.timer = INF], # and the tide waits
		["the grave for the limbs", plain(6), func() -> void:
			var e = put("walker", a.player.position + Vector3(0, 0, 4), 0)
			await wait(0.2)
			for i in [3, 5, 7]:
				e.sever(i, Vector3.UP * 2)
			a.slay(e)
			await wait(1)
			a.rest.find_hole(a.player.position)
			check(a.rest.hole.is_finite(), "a grave opens for the limbs")
			await wait(1)],
		["holes in the next floor", 3, func() -> void:
			a.to_spawn = 0
			a.slay_all()
			await wait(0.3)
			a.floor_cleared()
			await until(func() -> bool: return a.next and a.is_up() and a.next.has_meta("dressed"), 12)
			break_upstairs(0)
			await wait(0.4)
			check(broken_upstairs()[0].size() > 0, "the next floor has holes")]
	])

# What came in the night to 2026-12-29, for a friend who comes in the middle of the event.
func amid3() -> void:
	await friends_join([
		["the helicopter", 0, func() -> void:
			a.timer = 2.0
			a.wants_arrival = true
			check(a.arrives() and a.arrival.joins(), "ONE climbs out")
			await until(func() -> bool: return a.arrival.t > a.Arrival.LIFTS + 4, 25)],
		["doorways and windows down", 4, func() -> void:
			await until(func() -> bool: return a.level.has_meta("dressed"), 9)
			var frames: Array = a.holes.frames().keys()
			frames.sort()
			for cell: Vector2i in [frames[0], frames[-1]]:
				a.holes.falls(cell, Vector3.LEFT)
			var walls: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "#" and a.holes.may_fall(c))
			for k in 5:
				for i in 12:
					a.holes.bullet(a.cell_center(walls[k * 4].x, walls[k * 4].y) + Vector3(0.9, a.level.global_position.y + 1.4 + i * 0.05, 0), 2.0, Vector3.LEFT)
			await wait(0.8)
			check(a.holes.fallen.size() >= 2, "doorways and windows are down (%d)" % a.holes.fallen.size())],
		["the floor breaks", 12, func() -> void:
			await until(func() -> bool: return a.level.has_meta("dressed"), 9)
			for k in 6:
				put("walker", a.player.position + Vector3(k % 3 - 1, 0, 3 + k / 3), 0)
			check(a.freefall.goes(), "the floor cracks")
			check(await until(func() -> bool: return a.freefall.how == "falls", 12), "and ONE falls")],
		["ONE on a brute", plain(6), func() -> void:
			var me = a.player
			var b = put("brute", me.position - me.basis.z * 1.5, 0)
			b.health = 5000
			b.max_health = 5000
			b.rotation.y = me.rotation.y
			me.grabs.Ride.new(me, b)
			await wait(0.9)
			check(me.holds.has("ride"), "ONE sits on the brute")
			me.set_physics_process(false)], # and the brute stands still while both games are compared
		["the Climber's lightning", 10, func() -> void:
			a.boss_due = false
			a.spawn_enemy("climber")
			var b = a.boss
			await until(func() -> bool: return b.act == "hangs", 12)
			b.draws_lightning()
			await until(func() -> bool: return b.antenna.rounds >= 1 and not b.antenna.loaded, 12)
			b.antenna.wears(0.5 * b.antenna.LASTS)
			calm_down(b)
			await wait(0.5)
			check(b.antenna.rounds >= 1 and b.antenna.stage >= 1, "lightning has struck, and the antenna is bent (%d, %d)" % [b.antenna.rounds, b.antenna.stage])],
		["the fallen skyscraper", with_goal("bridge"), func() -> void:
			var b = a.goal.bridge
			b.begins()
			b.t = b.SLAMS - 0.1
			await wait(1)
			b.strain(0, 1.0, b.look.pipe_at(0))
			await wait(0.5)
			a.goal.shares[b.HOLD] = 0.5
			b.process_mode = Node.PROCESS_MODE_DISABLED # or the clock runs on while both games are compared
			check(b.is_open(), "the tower lies there")],
		["half of the shops bought", plain(6), func() -> void:
			a.to_spawn = 0
			a.slay_all()
			await wait(0.3)
			a.floor_cleared()
			await until(func() -> bool: return a.next and a.is_up() and a.next.has_meta("dressed") and a.yard.coffins.size() > 0, 15)
			a.cash = 90000
			a.player.loadout.take("rifle")
			var part: String = a.Guns.Extras.Sets.of("rifle")[0]
			a.player.loadout.add_extra(part)
			await wait(0.5)],
	])

# And the worm.
func amid4() -> void:
	await friends_join([
		["the tunnels of the worm", with_room(6), func() -> void:
			await until(func() -> bool: return a.level.has_meta("dressed"), 9)
			a.worm.calls()
			await until(func() -> bool: return a.worm.mood == "goes", 15)
			await until(func() -> bool: return a.worm.mood == "", 25)
			if a.player.edge.how:
				a.player.edge.ends()
			check(a.Worm.Tunnel.mouths(a).size() > 0, "the worm has left holes")],
		["the worm on the way", with_room(6), func() -> void:
			await until(func() -> bool: return a.level.has_meta("dressed"), 9)
			for tries in 4: # until the worm has found a way
				if a.worm.mood == "":
					a.worm.calls()
					await until(func() -> bool: return a.worm.mood == "signs" or not a.worm.asked, 9)
			check(await until(func() -> bool: return a.worm.mood == "goes", 9), "the worm comes")],
		["the night train", 3, func() -> void:
			await until(func() -> bool: return a.level.has_meta("dressed"), 9)
			if a.train.t < INF:
				a.train.ends()
			a.train.taken = 3
			a.train.gore.slice(0, 3).map(func(m: Node3D) -> void: m.show())
			a.train.comes(-1)
			await wait(0.5)],
		["the heart is still", range(1, 40).filter(func(k: int) -> bool: return load("res://game/floors.gd").lives(1, k))[0], func() -> void:
			await until(func() -> bool: return a.level.has_meta("dressed"), 9)
			a.bowels.tears_out(a.bowels.mouths.keys()[0])
			a.bowels.tells("dies", Vector2i.MAX, 0)
			await until(func() -> bool: return a.bowels.told, 9)],
		["the lift on the way", with_lift(5), func() -> void:
			a.boss_due = false
			a.to_spawn = 0
			a.slay_all()
			await until(func() -> bool: return a.level.has_meta("dressed"), 9)
			a.floor_cleared()
			await until(func() -> bool: return a.lift != null and a.lift.mood == "waits" and a.next != null, 25)
			a.player.position = a.lift.at(a.lift.middle) + Vector3.UP * 0.05
			a.lift.pulls()
			await until(func() -> bool: return a.lift.high > 3, 20)
			a.lift.due.values().map(func(d: Dictionary) -> void: d.merge({jumps = 0, drops = 0}, true)) # nobody comes aboard while both games are compared
			a.to_spawn = 0
			a.slay_all()],
		["the halves sway", range(1, 40).filter(func(k: int) -> bool: return load("res://game/floors.gd").splits(1, k))[0], func() -> void:
			await until(func() -> bool: return a.level.has_meta("dressed"), 9)
			a.rift.goes()
			await until(func() -> bool: return a.rift.mood == "sways", 14)],
	])

# The first boss's floor from there on beside which a lift has room.
func with_lift(n: int) -> int:
	while not load("res://game/lift.gd").place(1, n):
		n += 5
	return n

# Both ride the same lift: the same height, the same enemies, the same floor at the top. TWO goes over the railing on the way and is back on the deck, and nobody is left behind.
func aboard() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.player.god = true
	var n := with_lift(5)
	await all_go_to(n)
	await empty_floor()
	a.boss_due = false
	a.to_spawn = 0
	if who == 0:
		await wait(0.5)
		a.floor_cleared()
	check(await until(func() -> bool: return a.lift != null and a.lift.mood == "waits" and a.next != null, 25), "the lift waits for both")
	var l = a.lift
	if who == 0:
		a.player.position = l.gear.global_position - l.out * 1.6
		a.player.rotation.y = atan2(-l.out.x, -l.out.z)
		await wait(0.6)
		check(l.prompt() == "The lift waits for everybody", "ONE can't leave without TWO ('%s')" % l.prompt())
	await all_at("ONE is aboard")
	if who == 1:
		a.player.position = l.at(l.middle - l.out * 2) + Vector3.UP * 0.05
	await wait(1.0)
	if who == 0:
		check(l.prompt().begins_with("[F]"), "with both aboard the lever works ('%s')" % l.prompt())
		l.pulls()
	check(await until(func() -> bool: return l.rides(), 5), "both go up")
	check(await until(func() -> bool: return l.high > 7, 30), "past the first storey (%.1f m)" % l.high)
	await all_at("past the first storey")
	a.slay_all()
	if who == 1:
		a.player.god = false
		a.player.health = 100
		a.player.position = l.at(l.middle + l.out * 3.2) + Vector3.UP * 0.05
		await wait(0.2)
		a.hud.console.run("edge")
		await until(func() -> bool: return a.player.edge.hangs(), 4)
		a.player.health = 100
		a.player.edge.lets_go()
		var up: bool = await until(func() -> bool:
			a.slay_all() # nobody beats TWO meanwhile
			return a.player.edge.how == "" and a.player.fall.how == "", 12)
		check(up and l.on_deck(a.player.position) and l.rides(), "TWO falls off and is back on the deck (%.1f m up, %s, edge '%s', fall '%s', last '%s', %d health, %s)" % [l.high, l.mood, a.player.edge.how, a.player.fall.how, a.player.last.how, a.player.health, l.turn.inverse() * (a.player.position - l.at(l.middle))])
		a.player.god = true
	while l.mood == "rides" and is_instance_valid(l):
		a.slay_all()
		await wait(0.5)
	check(l.mood == "top" and a.wave == n + 5, "%d metres up, on floor %d" % [l.high, a.wave])
	check(await until(func() -> bool: return a.lift == null, 20) and a.is_roof(a.player.position), "both are off the lift, and the lift has fallen")
	await all_at("the top")
	await wait(1.0)
	check(a.coop.mates.values().all(func(m) -> bool: return absf(m.position.y - a.floor_y(a.wave)) < 1.5), "each sees the other on the same floor")
	await all_at("done")

# The first floor from there on that a worm could have.
func with_room(n: int) -> int:
	while not load("res://game/worm.gd").may_have(1, n):
		n += 1
	return n

# An ordinary floor, from this one on.
func plain(n: int) -> int:
	while a_goal(n) or n % 5 == 0 or load("res://game/floors.gd").plan_of(1, n) in ["crane", "bowels", "rift"] or load("res://game/floors.gd").slabbed(1, n):
		n += 1
	return n

func with_goal(what: String, crate := "") -> int:
	var n := 6
	while a_goal(n) != what or crate and load("res://game/floors.gd").theme(1, n).crate != crate:
		n += 1
	return n

func under_slab() -> int:
	return load("res://game/floors.gd").slab_floor(1)

func a_goal(n: int) -> String:
	return load("res://game/goals.gd").of(1, n)

func friends_join(scenes: Array) -> void:
	for s: Array in scenes:
		var name: String = s[0]
		if who == 0:
			if not a:
				a = await new_game(false)
				current_scene = a
				if s[1] == 0: # the first floor hasn't begun yet
					a.timer = INF
				await until(func() -> bool: return a.coop.leads(), 20)
				a.player.god = true
			check(await until(func() -> bool: return a.coop.mates.is_empty(), 30), "%s: ONE is alone" % name)
			if name == "a blackout":
				a.Floors.picked[2] = {plan = "yard" if a.Floors.NAMES.has("yard") else a.Floors.NAMES.keys()[1], twist = "blackout"}
			if name == "the night train":
				a.Floors.picked[3] = {plan = "railway", twist = "crowd"}
			if name not in ["the first tide", "the helicopter"]:
				a.go_to_floor(s[1])
			a.rare.clear()
			await until(func() -> bool: return a.wave == s[1], 9)
			if s[1] > 0:
				a.timer = INF
			await wait(0.6)
			await s[2].call()
			if a.next:
				FileAccess.open(notes + "/stairs " + name, FileAccess.WRITE).close()
			FileAccess.open(notes + "/ready " + name, FileAccess.WRITE).close()
		else:
			check(await until(func() -> bool: return FileAccess.file_exists(notes + "/ready " + name), 60), "%s: time to join" % name)
			Coop.Net.join(code)
			a = await new_game(false)
			current_scene = a
		check(await until(func() -> bool: return a.coop.net.is_in() and a.coop.mates.size() == 1 and a.wave > 0 and not a.coop.waiting, 25), "%s: a player joins" % name)
		a.player.god = true
		a.coop.think = INF
		if who == 0:
			a.timer = maxf(a.timer, 9.0)
		await wait(0.9)
		if a.next or FileAccess.file_exists(notes + "/stairs " + name): # still on the way down for the friend, or not even begun
			check(await until(func() -> bool: return a.next and a.is_up() and a.next.has_meta("dressed") and a.up_due.is_empty() and a.upper.holes.was.is_empty(), 12), "the next floor is there")
		if name == "the first breath": # the clock of the first breath has been stopped, so the lamps of ONE are all out by now, and the lamps of TWO still go out one after another
			await until(func() -> bool: return a.rush.lamps.all(func(l: Dictionary) -> bool: return l.turns == INF), 6)
		if name == "the floor breaks": # the friend came in the middle of the fall, and waits on the floor below
			check(await until(func() -> bool: return a.freefall.how == "" and a.level.visible, 26), "everybody is on the same floor")
			await wait(1.5)
		if name == "ONE on a brute" and who == 1:
			var b = of_kind("brute")[0]
			var off: Vector3 = a.coop.mates.values()[0].parts[-1].global_position - b.position
			check(b.ridden == 0 and off.y > 1.3 and Vector2(off.x, off.z).length() < 1.6, "a player who comes then sees the friend on the brute's back (%s)" % off)
		if name == "the worm on the way": # the friend sees the rest of the pass, and the same walls and the same floor are gone in the end
			check(who == 0 or a.worm.way != null, "TWO sees the worm on the way ('%s', %.1f of %.1f m)" % [a.worm.mood, a.worm.s, a.worm.ends])
			check(await until(func() -> bool: return a.worm.mood == "", 26), "until the worm is gone")
			await wait(1.5)
		check(await until(func() -> bool: return a.level.has_meta("dressed") or s[1] == 0, 12), "%s: the floor is dressed" % name)
		if name == "a won bell": # the friend's bell begins to swing later
			await until(func() -> bool: return a.rush.bell.left <= 0, 12)
		await all_at("in " + name)
		await wait(0.2)
		var sees := {}
		for k in 3: # something may just be on the way
			sees = whole_game()
			FileAccess.open(notes + "/%d.%s %d" % [who, name, k], FileAccess.WRITE).store_string(var_to_str(sees))
			await wait(0.4)
		await all_at("seen " + name)
		if who == 0:
			var least: Array = []
			for k in 3:
				var mine: Dictionary = str_to_var(FileAccess.get_file_as_string(notes + "/0.%s %d" % [name, k]))
				var from_friend: Dictionary = str_to_var(FileAccess.get_file_as_string(notes + "/1.%s %d" % [name, k]))
				var off := mine.keys().filter(func(key: String) -> bool: return not is_same_there(key, mine[key], from_friend[key])).map(func(key: String) -> String: return "\n     %s: %s and %s" % [key, str(mine[key]).left(300), str(from_friend[key]).left(300)])
				if k == 0 or off.size() < least.size():
					least = off
			check(least.is_empty(), "%s: a player who comes then has all of the event%s" % [name, "".join(least)])
			print("     ", str(sees).left(700))
			a.player.set_physics_process(true)
		if name == "the first breath": # which has never been wrong but on this floor
			if who == 1:
				a.rush.bell.struck(a.rush.bell.middle(), Vector3.RIGHT)
			check(await until(func() -> bool: return a.rush.bell.rung and a.rush.bell.left > 0, 4), "%s: a player who has just come can ring the bell, for both" % name)
			check(await until(func() -> bool: return "fire_bell" in a.heard or "ship_bell" in a.heard or "gallows_bell" in a.heard, 3), "both players hear the bell after joining")
		if name == "one generator runs":
			check(await until(func() -> bool: return get_node_count_in_group("playing_idle_motor") == 1, 20), "one generator hum on each machine")
		if name == "the current is back":
			check(await until(func() -> bool: return get_node_count_in_group("playing_idle_motor") == 3, 4), "all three generators hum on each machine")
		if name == "a won bell":
			check(a.yard.picks == 2 and a.yard.coffins.size() == 3, "%s: one more coffin for each (%d)" % [name, a.yard.picks])
		await all_at("done " + name)
		if who == 1:
			a.free()
			a = null
			Coop.Net.leave()
			await wait(0.3)

# Steps over the player's head go on while both games are written down, and the clock of a friend who has just come begins once the friend's floor is built: up to three seconds behind.
func is_same_there(key: String, mine: Variant, from_friend: Variant) -> bool:
	if key == "steps":
		return mine.size() == from_friend.size() and range(mine.size()).all(func(k: int) -> bool: return absi(mine[k] - from_friend[k]) <= 6)
	if key == "train" and mine and from_friend: # when the nose reaches the floor, by the clock on the wall
		return mine.slice(1) == from_friend.slice(1) and absf(mine[0] - from_friend[0]) < 0.4
	return str(mine) == str(from_friend)

func whole_game() -> Dictionary:
	var R = a.rush
	var c = a.coop
	var tags: Array = c.roll.keys()
	tags.sort()
	var broken: Array = a.holes.gone.keys().filter(func(c: Vector2i) -> bool: return a.holes.kind(c) != "") # of a wall that is down only one player knows which blocks went first
	broken.sort()
	var burnt: Array = a.blaze.black.keys()
	burnt.sort()
	var pals: Array = c.pals.keys()
	pals.sort()
	return {
		up_there = broken_upstairs() if a.next and a.is_up() else [], pals = pals.map(func(t: int) -> Array: return [t, c.pals[t].kind, c.pals[t].whose, c.gone_of(c.pals[t]), c.pals[t].is_in_group("enemies"), c.pals[t].is_in_group("allies"), c.pals[t].feud.friend]), hung = a.level.get_children().filter(func(l: Node) -> bool: return l is OmniLight3D and l.has_meta("shine")).size(),
		horde = [a.horde.place.cell, a.horde.place.out, a.horde.gone >= 0] if a.horde.is_there() else [],
		burnt = burnt.map(func(c: Vector2i) -> Array: return [c, c in a.blaze.cells]),
		holes = broken.filter(func(c: Vector2i) -> bool: return c not in burnt).map(func(c: Vector2i) -> Array: return [c, a.map[c], hash(a.holes.gone[c])]), walls = a.map.values().count("#"),
		rags = a.clings.hung().reduce(func(sum: int, m: Node) -> int: return m.get_meta("on").values().reduce(func(n: int, all: Array) -> int: return n + all.size(), sum), 0), # what still hangs on the walls
		wave = a.wave, alive = a.alive, to_spawn = a.to_spawn, who = tags.map(func(t: int) -> String: return c.roll[t].kind), last = is_instance_valid(R.last_one) and R.last_one.final, storms = tags.map(func(t: int) -> bool: return c.roll[t].storms),
		bell = [R.bell.rung, R.bell.dumb, R.bell.left > 0, R.bell.is_visible_in_tree()] if R.bell else [], won = R.won, lamps = R.lamps.map(func(l: Dictionary) -> bool: return l.out), mood = R.mood, dark = R.dark, tides = [R.tides, R.tide],
		over = [R.above.waiting(), R.above.many], steps = R.above.stepped.duplicate(), night = [a.debt.phase, a.debt.coming.size(), a.debt.climbing.size()],
		derrick = [a.rig.derrick.is_down(), a.level.get_meta("wrecks", []).size()] if a.rig and a.rig.derrick else [],
		worm = [a.Worm.Tunnel.mouths(a), a.level.get_meta("wrecks", []).filter(func(w: Array) -> bool: return w[0] == "arch").size(), a.worm.left],
		rift = [a.rift.mood, a.rift.cells.filter(func(c: Vector2i) -> bool: return a.map[c] == " ").size()] if a.rift else [],
		bowels = [a.bowels.health, a.bowels.dead >= 0, a.bowels.mouths.values().map(func(m: Dictionary) -> String: return m.state)] if a.bowels else [],
		goal = [a.goal.kind, a.goal.done, a.goal.gone, a.goal.shares.map(func(x: float) -> float: return snappedf(x, 0.25)), a.goal.marks.size(), a.goal.bites if not a.coop.leads() or a.goal.kind != "drill" else a.goal.bites] if a.goal else [],
		cut = a.shell.lamps.map(func(l: Dictionary) -> bool: return l.get("cut", false)) if a.shell else [],
		train = [Time.get_unix_time_from_system() - a.train.t, a.train.way, a.train.taken, a.train.gore.filter(func(m: Node3D) -> bool: return m.visible).size()] if a.train and a.train.t < INF else [],
		lift = [a.lift.mood, a.lift.on_deck(a.player.position), a.lift.storeys.size()] if a.lift else [],
		slab = [a.slab.mood, a.slab.gone, a.slab.chains.map(func(x: Dictionary) -> bool: return x.left > 0)] if a.slab else [],
		crane = [a.crane.mood, snappedf(a.crane.out, 0.34), a.crane.chains.map(func(x: Dictionary) -> String: return x.state), a.crane.falling.get("k", -1), a.crane.homeward] if a.crane else [],
		wrecked = broken_on(a.holes, a.map, a.shell).slice(1), antennas = tags.filter(func(t: int) -> bool: return c.roll[t].kind == "climber").map(func(t: int) -> Array: return [c.roll[t].antenna.stage, c.roll[t].antenna.rounds]),
		twist = a.twist(), brought = a.carriers.came, boss = a.boss_due, grave = a.rest.hole.snappedf(0.1) if a.rest.hole.is_finite() else null, strays = a.rest.strays.filter(func(s) -> bool: return s.mood in ["crawls", "squeezes"]).size(), next = a.next != null, picks = a.yard.picks if a.next else 0,
	}

# Both see the same worm eat the same walls. TWO is swallowed and beats a way out, both hurt the worm, and the worm bursts for both.
func eaten() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.player.god = true
	var n := with_room(6)
	await all_go_to(n - 1) # so that both know the floor below
	await wait(0.5)
	await all_go_to(n)
	a.timer = INF
	await wait(1.0)
	await empty_floor()
	await comes_for_both("first")
	check(await until(func() -> bool: return a.worm.mood == "", 25), "the worm has gone")
	check(a.Worm.Tunnel.mouths(a).size() > 0, "and left %d holes" % a.Worm.Tunnel.mouths(a).size())
	if a.player.edge.how:
		a.player.edge.ends()
	await same_world("after the worm")
	await comes_for_both("second")
	if who == 1:
		await until(func() -> bool: return a.worm.mood == "goes", 9)
		for i in 400:
			if a.worm.gullet or a.worm.mood != "goes":
				break
			var at: Vector3 = a.worm.way.at(a.worm.s + 1.2).origin
			if at.y > a.level.position.y:
				a.player.edge.ends()
				a.player.position = Vector3(at.x, a.level.position.y + 0.05, at.z)
				a.player.velocity = Vector3.ZERO
			await frames(1)
		check(a.worm.gullet != null, "TWO is swallowed")
		for k in 7:
			a.player.holds.hit()
			await wait(0.2)
		check(await until(func() -> bool: return a.worm.gullet == null and a.player.is_on_floor() and a.player.position.y > a.level.position.y - 0.1, 5), "and beats a way out")
	check(await until(func() -> bool: return a.worm.mood == "", 25), "the worm has gone again")
	await all_at("the worm has gone again")
	check(await until(func() -> bool: return a.worm.health < a.worm.full * 0.7, 3), "both know how badly the worm is hurt (%d of %d)" % [a.worm.health, a.worm.full])
	await comes_for_both("third")
	await until(func() -> bool: return a.worm.mood == "goes" and a.worm.is_out(), 15)
	if who == 0: # as if an iron coffin held the worm
		a.coop.net.tell("worm", ["held", a.wave, a.worm.s, true])
		a.worm.held = a.worm.GRIP
	check(await until(func() -> bool: return a.worm.held > 0, 3), "the worm stands still for both")
	if who == 1:
		a.worm.hurts(a.worm.full)
	check(await until(func() -> bool: return a.worm.mood == "dying", 6), "the worm dies for both")
	check(await until(func() -> bool: return a.carriers.loose.values().any(func(l: Variant) -> bool: return is_instance_valid(l) and l.get("swallowed") == true), 6), "and what was in the worm lies there for both")
	check(await until(func() -> bool: return a.worm.mood == "" and a.worm.body == null, 25), "until the worm is gone")
	await all_at("the end of the worm")
	# Down a tunnel: the first player hangs there and waits for the friend.
	var hole: Vector3 = a.Worm.Tunnel.mouths(a)[0]
	if a.player.edge.how:
		a.player.edge.ends()
	if who == 1:
		check(await until(func() -> bool: return a.worm.inside.get(a.coop.net.here.keys().filter(func(id: int) -> bool: return id != a.coop.net.me)[0], false), 9), "TWO knows that ONE hangs in the tunnel")
		await wait(1.5) # until ONE hangs deep enough
		check(a.wave == n, "and ONE waits")
	a.player.position = hole + Vector3(0.3 * who, 0.2, 0) + Vector3.UP * a.level.position.y
	a.player.velocity = Vector3.ZERO
	check(await until(func() -> bool: return a.wave == n - 1, 12), "both slide down to the floor below ")
	check(await until(func() -> bool: return a.player.is_on_floor() and not a.player.holds.has("gullet"), 5), "and stand there")
	await all_at("down the tunnel")
	await wait(1.0)
	a.free()

func comes_for_both(which: String) -> void:
	await all_at(which + " worm")
	if who == 0:
		a.worm.calls()
	check(await until(func() -> bool: return a.worm.mood == "signs", 12), "the %s worm comes for both" % which)
	FileAccess.open(notes + "/%d.way %s" % [who, which], FileAccess.WRITE).store_string(str([a.worm.from, a.worm.to, a.worm.over, a.worm.meal]))
	await all_at("the way of the %s worm" % which)
	check(FileAccess.get_file_as_string(notes + "/0.way " + which) == FileAccess.get_file_as_string(notes + "/1.way " + which), "the same way, and the same walls to eat")

# LIVE ON AIR: one audience for both players. What ONE does moves the needle for TWO as well, and a gun from the seats is there once.
func studio() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	a.player.god = true
	a.Horde.prepare()
	var n: int = range(6, 40).filter(func(k: int) -> bool: return a.Floors.on_air(a.tower_seed, k))[0]
	if who == 0:
		a.go_to_floor(n)
	check(await until(func() -> bool: return a.wave == n and a.studio != null and a.studio.live != null and a.studio.crowd.size() > 0, 20), "both are in the studio")
	a.timer = INF
	var s = a.studio
	a.player.position = s.to_global(s.middle) + Vector3(who * 2.0, 0.1, 0)
	check(await until(func() -> bool: return s.live.on, 12), "the show begins for both")
	await all_at("on air")
	var pot: float = s.live.pot
	if who == 0:
		s.live.judges(["over", "head"])
	check(await until(func() -> bool: return s.live.pot > pot + 5, 5) and s.screens[0].says.text == "OUT OF THE WINDOW", "ONE throws an enemy out, and both see the verdict (%s)" % s.screens[0].says.text)
	await all_at("verdict")
	if who == 0:
		var head: Vector3 = s.to_global(s.seats[3].at) + Vector3.UP * 1.32
		var eye: Vector3 = a.player.camera.global_position
		s.live.shot(eye + (head - eye) * 1.4)
		s.live.throws("gun", s.to_global(s.middle) + Vector3(0, 0, 3), "sawed_off")
	check(await until(func() -> bool: return s.seats.filter(func(x: Dictionary) -> bool: return x.gone >= 0).size() == 1, 5), "ONE shoots a spectator, and the spectator falls forward for both")
	var gun := func() -> Array: return s.live.tossed.values().filter(func(x: Variant) -> bool: return is_instance_valid(x) and x.what == "gun" and x.lies)
	check(await until(func() -> bool: return gun.call().size() == 1, 8), "one gun lies there for both")
	await all_at("gun")
	if who == 1:
		gun.call()[0].taken()
		check(not a.player.loadout.owned("sawed_off").is_empty(), "TWO takes the gun")
	check(await until(func() -> bool: return gun.call().size() == 0, 5), "and the gun is gone for both")
	FileAccess.open(notes + "/%d.mood" % who, FileAccess.WRITE).store_string("%f" % s.live.mood)
	await all_at("the end")
	var other := float(FileAccess.get_file_as_string(notes + "/%d.mood" % (1 - who)))
	check(absf(other - s.live.mood) < 0.08, "and the needle stands at the same place for both (%.2f and %.2f)" % [s.live.mood, other])
