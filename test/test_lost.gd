extends "res://test/test_fps.gd"
# No enemy may keep a floor from ending because the player can't find that enemy. scripts/test.sh runs the whole file as the suite `lost`, and one part goes like this:
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_lost.gd -- lost swung_over
const Throat := preload("res://game/throat.gd")
const TIPS := 30 # the enemy got stuck 1 time in 400
const TOWER := 811471 # where the user looked for one on floor 2

var a
var p

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	a = await new_game()
	p = a.player
	a.tower_seed = TOWER
	p.god = true
	for part: String in Array(args).filter(has_method) if args.size() > 1 else ["swung_over", "let_go_of", "hit_on_the_way_in", "tipped_at_a_corner", "stuck_anywhere", "long_ways", "under_ramps", "nobody_is_lost", "slow_climber"]:
		var began := Time.get_ticks_msec()
		await call(part)
		print("TIME ", part, " ", (Time.get_ticks_msec() - began) / 1000)
	a.free()
	await finish()

# rig: with walkways and ramps, whatever the tower has there.
func floor_of(n: int, rig := false) -> void:
	ready_again()
	a.Floors.picked.clear()
	if rig:
		a.Floors.picked[n] = {plan = "gantry", twist = "crowd"}
	a.go_to_floor(n)
	a.timer = INF
	a.to_spawn = 0
	a.alive = 50
	await frames(3)

func ready_again() -> void:
	if p.edge.how:
		p.edge.ends()
	p.flight.ends()
	p.fall.how = ""
	p.fall.steady = 0.0
	p.down = false
	p.stamina = 1.0
	p.velocity = Vector3.ZERO
	p.edge.grip = 1.0
	p.edge.steady = 0.0
	a.debt.climbing.clear()

func puts(at: Vector3, kind := "walker"):
	var wears: bool = a.Carrier.WHO.has(kind)
	var e = a.make_enemy(kind if not wears else a.Carrier.WHO[kind].kind)
	if wears:
		e.look = a.Carrier.look_of(kind)
		e.brings = true
	e.position = Vector3(at.x, a.floor_y(a.wave), at.z)
	a.game.add_child(e)
	a.alive += 1
	e.rising = 0
	e.position = at
	e.max_health = 94
	e.health = 94
	return e

# Everywhere the floor ends: [the middle of that side of the cell, which way is out].
func brinks() -> Array:
	var all := []
	for c: Vector2i in a.map:
		for way: Vector2i in a.Floors.WAYS:
			if a.map[c] in ".S" and a.map.get(c + way, " ") == " ":
				var out := Vector3(way.x, 0, way.y)
				all.append([a.cell_center(c.x, c.y) + out + Vector3.UP * a.floor_y(a.wave), out])
	all.shuffle()
	return all

func hangs_at(brink: Array) -> bool:
	ready_again()
	p.position = brink[0] - brink[1] * 0.5 + Vector3.UP * 0.02
	p.rotation.y = atan2(-brink[1].x, -brink[1].z)
	await frames(3)
	var e: Dictionary = p.edge.find(p.position, brink[1])
	if not e or not p.edge.goes(e, "blow"):
		return false
	await frames(50)
	return p.edge.hangs() and p.edge.room() != Vector3.INF

# Alive, and neither standing nor on the way down.
func hung(all: Array) -> Array:
	return all.filter(func(e) -> bool: return is_instance_valid(e) and not e.is_queued_for_deletion() and e.health > 0 and not e.goes_down and not e.parts.is_empty())

func where(all: Array) -> String:
	return ", ".join(all.slice(0, 4).map(func(e) -> String: return "%s %.2f m up, limp for %.0f s" % [(e.parts[0].position - Vector3.UP * a.floor_y(a.wave)).snappedf(0.01), e.parts[0].position.y - a.floor_y(a.wave), e.resting]))

func settles(all: Array, secs: float) -> void:
	for i in int(secs * 6):
		await frames(10)
		if hung(all).is_empty():
			return

# --- What put the stuck zombies there ---

# The player swings up, and a zombie is only just on the last steps to the edge. The zombie went through the parapet and stayed in the stone.
func swung_over() -> void:
	for n: int in [1, 2, 3]:
		await floor_of(n)
		var all := []
		var met := 0
		var ends := brinks()
		for brink: Array in ends.slice(0, 16):
			if met >= 4 or not await hangs_at(brink):
				continue
			var e = puts(p.edge.inside(p.edge.s + randf_range(-0.6, 0.6)) - brink[1] * randf_range(0.7, 1.3))
			for i in 90:
				await frames(1)
				if e.clutch and e.clutch.mood in ["goes", "hops"]:
					break
			if not e.clutch:
				continue
			met += 1
			all.append(e)
			await frames(randi_range(0, 12))
			p.edge.goes_over_enemies()
			for i in 90:
				await frames(1)
				if not p.edge.how and not p.flight.how:
					break
		ready_again()
		await settles(all, 8)
		check(met > 2 and hung(all).is_empty(), "floor %d: the player swings up over %d who are only just coming, and none stays in the wall (%d did: %s)" % [n, met, hung(all).size(), where(hung(all))])

# The player gets up while a zombie is on the way past, or on the player's leg.
func let_go_of() -> void:
	await floor_of(2)
	var all := []
	var moods := {}
	for brink: Array in brinks().slice(0, 30):
		if all.size() >= 18 or not await hangs_at(brink):
			continue
		var e = puts(p.edge.inside(p.edge.s + 0.3) - brink[1] * 0.3)
		var w = p.edge.Tread.new(p.edge, e, p.edge.s + 0.3, true)
		var mood: String = ["pulled", "falls", "clings"][all.size() % 3]
		all.append(e)
		p.edge.above.append(w)
		w.turn_to("looms")
		await frames(20)
		match mood:
			"pulled": w.pulled()
			"falls": w.goes_over()
			"clings":
				p.edge.above.clear()
				p.edge.below.append(w)
				w.takes_your_leg()
		await frames(8 + all.size() * 2)
		if mood == "clings": # the player's legs come in over the stone, and the zombie with the legs
			for i in 14:
				w.pivot = w.pivot.lerp(p.edge.inside(w.x) + Vector3.DOWN * 0.9, 0.12)
				w.place(w.pivot, 0.1)
		moods[w.mood] = moods.get(w.mood, 0) + 1
		p.edge.let_go()
		await frames(5)
	ready_again()
	await settles(all, 8)
	check(all.size() > 8 and hung(all).is_empty(), "the player gets up while zombies pass or cling (%s), and nobody stays in the wall (%d of %d did: %s)" % [moods, hung(all).size(), all.size(), where(hung(all))])

# A zombie comes in over the edge and is thrown, shot down or lifted half way.
func hit_on_the_way_in() -> void:
	for other: bool in [true, false]:
		var all := []
		var stuck := 0
		var many := 0
		for round in 3:
			await floor_of(2 if other else 1, other)
			all = []
			var when := {}
			for brink: Array in brinks().slice(0, 45):
				var e = puts(brink[0], ["walker", "walker", "runner"].pick_random())
				e.lands_at = brink[0] - brink[1] * 0.65
				e.ground = brink[0].y
				e.position = e.lands_at + Vector3.DOWN * e.DEPTH
				e.vaults = brink[1]
				e.rising = e.RISE
				when[e] = randi_range(118, 156)
				all.append(e)
			many += all.size()
			for i in 160:
				for e: Variant in when:
					if is_instance_valid(e) and i == when[e] and e.health > 0:
						if i % 5 == 0:
							e.grab(e.position + Vector3.UP * 2)
							e.held = 0.3
						else:
							e.launch((e.vaults if randf() < 0.5 else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)) + Vector3.ONE * 0.01, randf_range(3, 14))
				await frames(1)
			await settles(all, 10)
			stuck += hung(all).size()
			if hung(all):
				print("NOTE ", where(hung(all)))
		check(many > 60 and stuck == 0, "%s: %d are hit while the zombies climb over the edge, and none hangs in the edge for good (%d did)" % ["a rig" if other else "a roof", many, stuck])

# Held by the throat and tipped over the edge right beside a corner, whose post is as high as the window.
func tipped_at_a_corner() -> void:
	await floor_of(2)
	var all := []
	var corners := brinks().filter(func(brink: Array) -> bool:
		var side: Vector3 = brink[1].cross(Vector3.UP) * 2
		return not a.is_roof(brink[0] - brink[1] + side) or not a.is_roof(brink[0] - brink[1] - side))
	for k in TIPS:
		var brink: Array = corners[k % corners.size()]
		var side: Vector3 = brink[1].cross(Vector3.UP)
		if a.is_roof(brink[0] - brink[1] + side * 2):
			side = -side
		ready_again()
		p.holds.drop("throat")
		var facing: Vector3 = brink[1].rotated(Vector3.UP, randf_range(-0.9, 0.9))
		p.position = brink[0] - brink[1] * randf_range(0.42, 1.2) + side * randf_range(0.2, 0.75)
		p.rotation.y = atan2(-facing.x, -facing.z)
		var e = puts(p.position + facing * minf(0.9, maxf((brink[0] - p.position).dot(brink[1]) - 0.3, 0.35)), ["walker", "runner"].pick_random())
		await frames(2)
		var held := Throat.new(p, e)
		await frames(randi_range(22, 60))
		if is_instance_valid(e) and e.clutch:
			held.drop()
			all.append(e)
		await frames(4)
	ready_again()
	await settles(all, 12)
	check(all.size() > TIPS / 2 and hung(all).is_empty(), "%d are tipped over the edge right beside a corner, and none hangs in the corner post (%d did: %s)" % [all.size(), hung(all).size(), where(hung(all))])

# However a zombie got there: across a parapet, under the edge of the floor, over a window, in a corner.
func stuck_anywhere() -> void:
	for n: int in [2, 1]:
		await floor_of(n)
		var all := []
		var puts_in := brinks()
		for k in mini(puts_in.size(), 40):
			var brink: Array = puts_in[k]
			var side: Vector3 = brink[1].cross(Vector3.UP) * [randf_range(-0.8, 0.8), 1.0, -1.0].pick_random()
			var e = puts(brink[0] + side)
			e.rotation.y = randf() * TAU
			e.position += [brink[1] * 0.2 + Vector3.DOWN * randf_range(0.2, 1.7), brink[1] * -0.4 + Vector3.DOWN * randf_range(1.2, 1.7), brink[1] * 0.2 + Vector3.UP * randf_range(1.8, 3.0), brink[1] * 0.2 + Vector3.DOWN * 0.4][k % 4]
			e.body.rotation.x = randf_range(-1.6, 1.6) if k % 4 != 1 else 0.0
			e.limp()
			e.thrown = true
			all.append(e)
		await settles(all, 14)
		check(hung(all).is_empty(), "floor %d: %d zombies half in the stone, and after a while all the zombies are up or gone (%d weren't: %s)" % [n, all.size(), hung(all).size(), where(hung(all))])

# --- Zombies who have lost the player ---

# The last zombie has a long way round. The zombie mustn't go under again and again on the way, but has to when the zombie gets nowhere.
func long_ways() -> void:
	await floor_of(2)
	p.position = a.by_stairs(0, 3.0) + Vector3.UP * (a.floor_y(2) + 0.05)
	var far: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == ".").map(func(c: Vector2i) -> Array: return [a.path(p.position, a.cell_center(c.x, c.y)).size(), c])
	far = far.filter(func(f: Array) -> bool: return f[0] > 14)
	far.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	check(far.size() > 6, "there are long ways here (%d cells)" % far[0][0])
	var under := 0
	var late := 0
	for k in 4:
		var c: Vector2i = far[k * far.size() / 4][1]
		var e = puts(a.cell_center(c.x, c.y) + Vector3.UP * a.floor_y(2))
		e.final = true
		e.speed = 3.6
		var was := false
		var took := 0.0
		while took < 45 and e.position.distance_to(p.position) > 2.5:
			await frames(6)
			took += 0.1
			under += int(e.rising > 0 and not was)
			was = e.rising > 0
		late += int(took >= 45)
		e.remove_from_group("enemies")
		e.free()
	check(under == 0 and late == 0, "the last one comes all the way on foot (%d times back into a grave, %d too late)" % [under, late])
	var stands = puts(a.cell_center(far[0][1].x, far[0][1].y) + Vector3.UP * a.floor_y(2))
	stands.final = true
	stands.speed = 0.0
	var secs := 0.0
	while secs < 40 and stands.rising <= 0:
		await frames(6)
		secs += 0.1
	check(secs > 15 and secs < 26, "but one who gets nowhere goes under (%.0f s)" % secs)
	var way: Array = a.path(stands.position, p.position)
	check(way.size() < far[0][0], "and comes out nearer (%d cells to go instead of %d)" % [way.size(), far[0][0]])

# The last zombie grows. Under the low end of a ramp the zombie couldn't get away any more.
func under_ramps() -> void:
	await floor_of(2, true)
	p.position = a.by_stairs(0, 3.0) + Vector3.UP * (a.floor_y(2) + 0.05)
	var all := []
	var from := {}
	for c: Vector2i in a.map:
		if a.map[c] not in ".S/":
			continue
		var low: Dictionary = a.ray(a.cell_center(c.x, c.y) + Vector3.UP * (a.floor_y(2) + 0.3), a.cell_center(c.x, c.y) + Vector3.UP * (a.floor_y(2) + 2.4), a.SOLID)
		if low and low.position.y > a.floor_y(2) + 1.85 or a.map[c] != "/" and a.Floors.WAYS.any(func(w: Vector2i) -> bool: return a.map.get(c + w, " ") == "/"):
			all.append(c)
	all.shuffle()
	var stuck := []
	for c: Vector2i in all.slice(0, 60):
		var e = puts(a.cell_center(c.x, c.y) + Vector3.UP * a.floor_y(2))
		await frames(4)
		if e.position.distance_to(p.position) < 5:
			e.remove_from_group("enemies")
			e.free()
			continue
		a.rush.turn_last(e)
		var at: Vector3 = e.position
		var gone := false
		for i in 60 * 9:
			await frames(1)
			if not is_instance_valid(e) or e.position.distance_to(at) > 3 or e.rising > 0:
				gone = true
				break
		if not gone:
			stuck.append([c, e.size, e.position])
		e.remove_from_group("enemies")
		e.free()
		if is_instance_valid(a.rush.ember):
			a.rush.ember.queue_free()
	a.rush.last_one = null
	check(all.size() > 4 and stuck.is_empty(), "the last zombie gets out from under a ramp, however much the zombie grows there (%d places, stuck: %s)" % [mini(all.size(), 60), stuck])

# --- And whatever nobody has thought of ---

class Never extends RefCounted: # has hold of a zombie and never lets go
	func step(_delta: float) -> bool:
		return true
	func let_go(_falls := true) -> void: pass
	func lets_go() -> void: pass
	func given_up() -> void: pass
	func went_limp() -> void: pass
	func goes_off() -> void: pass

# Two enemies, as far away as possible, each held there in every step by a function in `keeps` until astray.gd comes for the two. for_ever: also after that.
func two_left(kinds: Array, keeps: Array, for_ever := false, n := 2) -> Dictionary:
	await floor_of(n)
	p.position = a.by_stairs(0, 3.0) + Vector3.UP * (a.floor_y(n) + 0.05)
	p.camera.rotation = Vector3.ZERO
	a.rush.mood = "end"
	a.rest.risen = true
	a.debt.phase = ""
	a.timer = 0.0
	a.rare.clear()
	var zombies := []
	var far: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "." and a.cell_center(c.x, c.y).distance_to(p.position * Vector3(1, 0, 1)) > (24 if n == 2 else 15))
	a.alive = 0
	for k in 2:
		var c: Vector2i = far[k * (far.size() - 1)]
		zombies.append(puts(a.cell_center(c.x, c.y) + Vector3.UP * a.floor_y(n), kinds[k]))
	var at: Array = zombies.map(func(e) -> Vector3: return e.position + Vector3.DOWN * 2.4) # under the floor
	var astray = a.get("astray") # not there before 2026-12-26
	if astray:
		astray.met()
		astray.alone = astray.LONG - 2
	var sent := -1.0
	var there := -1.0
	var seen := []
	var secs := 0.0
	while secs < 60 and not a.next:
		for k in 2:
			var e: Variant = zombies[k]
			if is_instance_valid(e) and not e.is_queued_for_deletion() and (for_ever or sent < 0):
				keeps[k].call(e, at[k])
		await frames(1)
		secs += 1 / 60.0
		if sent < 0 and astray and astray.sent.size() == 2:
			sent = secs
		if sent > 0 and there < 0 and not for_ever and Engine.get_physics_frames() % 10 == 0:
			p.rotation.y += 0.3 # the player looks round for the enemies
			for e: Variant in zombies:
				if is_instance_valid(e) and e not in seen and astray.is_met(e):
					seen.append(e)
			if seen.size() == 2:
				there = secs
		if there > 0:
			for e in get_nodes_in_group("enemies"): # a host has a parasite inside
				if "crust" in e:
					e.crust = 0
				a.slay(e)
	return {sent = snappedf(sent, 0.1), there = snappedf(there, 0.1), ended = a.next != null, secs = snappedf(secs, 0.1), left = a.alive}

func nobody_is_lost() -> void:
	var never := Never.new()
	var fixed := func(e, at: Vector3) -> void:
		e.position = at
		e.velocity = Vector3.ZERO
	var with := func(what: String, value: Variant) -> Callable:
		return func(e, at: Vector3) -> void:
			fixed.call(e, at)
			e.set(what, value)
	var states := {
		"under the floor and sees the player": func(e, at: Vector3) -> void:
			fixed.call(e, at)
			e.sees = true
			e.unseen = 0.0,
		"limp in the stone": func(e, at: Vector3) -> void:
			e.limp()
			e.set("limp_for", 0.0)
			e.resting = 0.0
			for b: RigidBody3D in e.parts:
				b.freeze = true
			e.parts[0].position = at,
		"coming out of the ground": func(e, _at: Vector3) -> void:
			e.rising = e.RISE,
		"half way over an edge": func(e, at: Vector3) -> void:
			e.vaults = Vector3.RIGHT
			e.lands_at = at
			e.peeks = 99.0
			e.rising = e.RISE * 0.5,
		"off without physics": func(e, _at: Vector3) -> void:
			e.set_physics_process(false),
		"frozen": with.call("frozen", 99.0), "getting up": with.call("getting_up", 99.0), "pinned": with.call("pinned", 99.0), "listening": with.call("harks", 99.0), "called by a bell": with.call("called", Vector3(9, 0, 9)),
		"on an edge": with.call("upset", never), "in a player's fist": with.call("clutch", never), "nailed to a wall": with.call("stake", never), "in a current": with.call("volts", never),
	}
	var names := states.keys()
	for k in range(0, names.size(), 2):
		var got := await two_left(["walker", "runner"], [states[names[k]], states[names[k + 1]]])
		check(got.sent > 0 and got.there > 0 and got.ended, "one is %s, the other %s: both come to the player, and the floor ends (%s)" % [names[k], names[k + 1], got])
	for two: Array in [["spitter", "host"], ["brute", "leech"], ["summoner", "necromancer"], ["crow", "floater"], ["gargoyle", "walker"]] + ([a.Carrier.WHO.keys().slice(0, 2)] if a.Carrier.WHO.size() > 1 else []):
		var got := await two_left(two, [states[names[0]], states[names[0]]], false, 1 if two[0] in ["crow", "gargoyle"] else 2) # crows and gargoyles only come where there's a sky
		check(got.sent > 0 and got.there > 0 and got.ended, "a %s and a %s under the floor: both come to the player, and the floor ends (%s)" % (two + [got]))
	var got := await two_left(["walker", "walker"], [states[names[0]], states[names[1]]], true)
	check(got.sent > 0 and got.ended and got.secs < 32, "an enemy who can't come, whatever anybody does, is gone, and the floor ends (%s)" % got)
	# Nobody lets in who's still to come
	await floor_of(2)
	a.timer = 0.0
	a.alive = 0
	a.to_spawn = 2
	a.rush.mood = "lull"
	a.rush.left_in = 0
	if a.get("astray"):
		a.astray.alone = a.astray.LONG - 1
	var came := 0.0
	for i in 60 * 8:
		a.rush.t = 0.0
		a.rush.lasts = 99.0
		await frames(1)
		if a.alive > 0:
			came = i / 60.0
			break
	check(came > 0, "an enemy who is still to come and never does comes now (%.1f s)" % came)

# What astray.gd has to leave alone.
func slow_climber() -> void:
	if not a.get("astray"):
		return
	for what: String in ["nothing", "the clock is stopped", "three are left", "more are to come", "a boss", "the heap", "the last one screams", "the zombie is in the player's fist", "the player sees the zombie", "the zombie is right behind the player", "the zombie was just hit", "a job to do", "a dark floor", "zombies climb back", "the player hangs from the edge", "the crane has the floor"]:
		await floor_of({"the crane has the floor": 7, "a job to do": 4}.get(what, 2))
		p.position = a.by_stairs(0, 3.0) + Vector3.UP * (a.floor_y(a.wave) + 0.05)
		a.timer = 0.0
		a.rush.mood = "calm"
		a.rush.lasts = 99.0
		a.rush.t = 0.0
		a.rush.left_in = 0
		a.rest.risen = true
		a.alive = 0
		var c: Vector2i = a.map.keys().filter(func(at: Vector2i) -> bool: return a.map[at] == "." and a.cell_center(at.x, at.y).distance_to(p.position * Vector3(1, 0, 1)) > 12)[0]
		var at: Vector3 = a.cell_center(c.x, c.y) + Vector3.UP * a.floor_y(a.wave)
		var all := []
		for k in 3 if what == "three are left" else 2:
			all.append(puts(at, "walker" if what != "a boss" or k else "boss"))
		match what:
			"the clock is stopped": a.timer = INF
			"more are to come": a.to_spawn = 3
			"the heap": all[0].giant = true
			"a dark floor": a.Mason.site_of(a.level).how.dark = true
		a.astray.met()
		await frames(16)
		a.astray.alone = a.astray.LONG - 0.5
		var fist = null
		for i in 60 * 2:
			for e in all:
				e.sees = true
				e.velocity = Vector3.ZERO
				match what:
					"the player sees the zombie":
						e.position = p.position - p.basis.z * 9
						e.position = p.position + (p.position.direction_to(e.position)) * 5
						aim(p, e.position + Vector3.UP)
					"the zombie is right behind the player": e.position = p.position + p.basis.z * 2.5
					_:
						e.position = at + Vector3.DOWN * 2.4
			match what:
				"the last one screams": all[0].swallows = 1.0
				"the zombie was just hit":
					if i == 5: all[0].health -= 5
				"the zombie is in the player's fist":
					fist = fist if fist else Never.new()
					all[0].clutch = fist
					p.holds.on["test"] = fist
				"the player hangs from the edge": p.edge.how = "hangs"
				"zombies climb back": a.debt.phase = "over"
			await physics_frame
		p.holds.on.erase("test")
		if what == "the player hangs from the edge":
			p.edge.how = ""
		check(a.astray.sent.is_empty() == (what != "nothing"), "%s: %s" % [what, "the zombies come" if what == "nothing" else "nobody is fetched"])
		a.debt.phase = ""
		clear(a)
