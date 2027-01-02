extends "res://test/test_fps.gd"
# The objectives of the floors (jobs.gd, job.gd). Every objective goes through `whole`, and brings a function `plays_<script>` that does the objective as a player would.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_jobs.gd -- altars     altars, or `which` for the floors

func _initialize() -> void:
	for part: String in OS.get_cmdline_user_args():
		if part == "which":
			await which()
		else:
			await whole(part)
	await finish()

# The first tower and floor with that objective.
static func found(a: Node3D, key: String, from := 2, first := 1) -> Array:
	for tower in range(first, 400):
		for n in range(from, 30):
			if a.Jobs.of(tower, n) == key:
				return [tower, n]
	return []

func which() -> void:
	var a: Node3D = await new_game()
	a.Jobs.off = false
	var none := {}
	var bad := []
	for tower in range(1, 60):
		for n in range(1, 31):
			var key: String = a.Jobs.of(tower, n)
			var has: bool = key != "" or a.Goals.of(tower, n) != ""
			if n == 1 and has or n % 5 == 0 and has or key and a.Goals.of(tower, n) != "":
				bad.append([tower, n, key])
			elif not has and n > 1 and n % 5:
				var what: String = a.Floors.theme(tower, n).name if a.Floors.plan_of(tower, n) not in a.Jobs.OWN and not a.Floors.falls(tower, n) else "own"
				none[what] = none.get(what, 0) + 1
	check(bad.is_empty(), "no objective on floor 1, beside an old goal, or beside a boss %s" % [bad.slice(0, 4)])
	none.erase("own")
	print("  floors without an objective so far: %s" % [none])
	a.free()
	a = null

func whole(script: String) -> void:
	var a: Node3D = await new_game()
	a.Jobs.off = false
	var key: String = a.Jobs.ALL.keys().filter(func(k: String) -> bool: return a.Jobs.ALL[k][0] == script)[0]
	var p = a.player
	p.god = true
	a.Floors.picked.clear()
	for go in 2: # two towers, so that two different maps are tried
		var there := found(a, key, 2 if go == 0 else 8, 1 + go * 30)
		a.tower_seed = there[0]
		var n: int = there[1]
		a.go_to_floor(n)
		a.worm.left = 0 # the worm swallowed the player before a boiler
		await frames(60 * 4)
		var job = a.job
		check(job != null and job.key == key and job.number == n and job.line() != "" and not job.done, "tower %d, floor %d: %s (%s)" % [there[0], n, a.Jobs.ALL[key][1], job.line() if job else "nothing"])
		check(job.solid.all(func(c: Vector2i) -> bool: return a.grid.is_point_solid(c)) and walks_all(a, n), "enemies still get everywhere")
		# Killing everybody is not enough
		a.rest.risen = true # no heap of limbs (heap.gd): the heap comes up as soon as the floor is empty, counts as an enemy, and the extra enemies wait for the heap
		a.to_spawn = mini(a.to_spawn, 3) # floor 29 has over fifty enemies, and the tides of fifty take minutes
		for k in 60 * 40:
			await physics_frame
			if k % 20 == 0:
				a.slay_all()
			if a.to_spawn <= 0 and a.alive <= 0:
				break
		if not is_instance_valid(job):
			check(false, "the floor went away: floor %d, next %s, player at %s" % [a.wave, a.next, p.position])
			break
		var more := false
		for k in 60 * 16:
			await physics_frame
			more = more or a.worthless > 0 or a.alive > 0 # the morgue has more enemies in the drawers
		check(a.next == null and not job.done and more, "with every enemy dead the way up stays shut, and a few more come")
		# What friends and a player who falls down hear
		var said: Array = job.about()
		var was: float = job.share()
		job.catch_up(str_to_var(var_to_str(said)))
		job.catch_up([])
		job.catch_up([1, "x", null])
		job.does(["nonsense", -5, null])
		check(absf(job.share() - was) < 0.01, "what friends hear changes nothing here, and nonsense neither")
		var secs := Engine.get_physics_frames()
		# Each crowd is bigger than the crowd before (the user, 2026-12-31). Then no more crowds, or the test never gets anywhere
		var came := []
		for k in 3:
			var still: int = a.to_spawn
			job.crowd(true)
			came.append(a.to_spawn - still)
		check(came[0] >= 2 and (came[2] > came[0] or came[0] >= int(job.by_floor(job.FULL))), "crowds grow with the objective %s" % [came])
		# And with the floor: floor 2 was "insane" (the user, 2026-12-31)
		var at: int = job.number
		var had: int = job.crowds
		var sizes := {}
		for high: int in [2, 5, 12]:
			job.number = high
			sizes[high] = range(8).map(func(k: int) -> int:
				job.crowds = k
				return job.next_crowd())
		job.number = at
		job.crowds = had
		check(sizes[2][0] <= 3 and sizes[2].max() <= 5 and sizes[5].max() > sizes[2].max() and sizes[12].max() == 14, "a crowd on floor 2 is small, and grows from floor to floor %s" % [sizes])
		a.to_spawn = 0
		a.waking = 0
		job.quarter = 9
		job.alone = -1e6 if script not in ["railway", "applause"] else 0.0 # the horn and the audience need enemies
		for k in 60 * 8: # an enemy of the crowds may have the player in hand, or on the floor, where F does nothing, or has thrown the player over the edge, where no scaffold hurts the player
			await physics_frame
			if k % 10 == 0:
				a.slay_all()
				p.last.stops()
				if p.edge.how:
					p.edge.ends()
				if k >= 40 and p.fall.how == "":
					break
		p.position = Vector3(p.position.x, a.floor_y(n) + 0.05, p.position.z)
		await call("plays_" + script, a, p, job)
		check(job.done, "the player does the objective in %.0f s" % ((Engine.get_physics_frames() - secs) / 60.0))
		for k in 60 * 90: # the crane alone takes half a minute to put the floor back
			await physics_frame
			if k % 20 == 0:
				a.slay_all()
			if a.next:
				break
		check(a.next != null and a.hud.goal_text == "", "and once the enemies are dead the next floor comes%s" % ("" if a.next else " (%d alive, %d to come, strays %s, falls back %s)" % [a.alive, a.still_to_come(), a.rest.unfinished(), a.debt.phase]))
	# The player falls down in the middle of the objective, and comes back: nothing is forgotten (last.gd)
	var place := found(a, key, 3)
	a.tower_seed = place[0]
	a.go_to_floor(place[1])
	await frames(60 * 3)
	a.hud.console.run("clear")
	for k in 60 * 40: # a crane takes a while
		await physics_frame
		if a.next and k > 60 * 8:
			break
	check(a.job.done and a.next != null, "the console clears the floor, objective and all")
	if a.crane and not a.next:
		print("  the crane: %s %.1f, falling %s, home %s, enemies %d + %d, winch clear %s" % [a.crane.mood, a.crane.t, a.crane.falling, a.crane.homeward, a.alive, a.to_spawn, a.crane.mast.winch.is_clear() if is_instance_valid(a.crane.mast) and a.crane.mast.winch else null])
	a.free()
	a = null
	await frames(2)

# Whether every open cell of the floor can still be reached from the stairs.
func walks_all(a: Node3D, n: int) -> bool:
	var from: Vector2i = a.cell_of(a.by_stairs(0, 3.0) + a.level.position)
	var all: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "." and not a.grid.is_point_solid(c))
	var seen := {}
	var queue := [all.reduce(func(best: Vector2i, c: Vector2i) -> Vector2i: return c if (c - from).length() < (best - from).length() else best, all[0])]
	seen[queue[0]] = true
	while queue:
		var c: Vector2i = queue.pop_back()
		for way: Vector2i in a.Floors.WAYS:
			if c + way not in seen and a.map.get(c + way, " ") in ".SDPT" and not a.grid.is_point_solid(c + way):
				seen[c + way] = true
				queue.append(c + way)
	var lost := all.filter(func(c: Vector2i) -> bool: return c not in seen)
	if lost.size() > 2:
		print("  cut off on floor %d: %d of %d cells, %s" % [n, lost.size(), all.size(), lost.slice(0, 5)])
	return lost.size() <= 2

func stands_before(p: Node3D, there: Vector3, from: Vector3) -> void:
	if p.holds.has("edge"): # nobody was at the keys for a minute, and an enemy or the lean sent the player over the edge
		p.holds.drop("edge")
	p.velocity = Vector3.ZERO
	p.position = from
	var off := there - from
	p.rotation.y = atan2(-off.x, -off.z)
	p.camera.rotation.x = -0.2

# Which way out of a place is free for so many metres.
func free_side(a: Node3D, there: Vector3, far := 3.6, from := 1.3) -> Vector3:
	for k in 16:
		var way := Vector3.BACK.rotated(Vector3.UP, k * TAU / 16)
		if not a.ray(there + Vector3.UP * 1.3 + way * from, there + Vector3.UP * 1.3 + way * far, a.SOLID) and a.map.get(a.cell_of(there + way * far), " ") in ".S":
			return way
	return Vector3.BACK

# --- What a player does for each objective ---

# The wall comes down, and the heart is shot.
func plays_beats(a: Node3D, _p: Node3D, job: Node3D) -> void:
	var b: Node3D = a.bowels
	job.clock = job.FINDS + 1
	check(b != null and b.dead < 0 and job.next_place() != null, "the heart beats, and after a while an arrow shows the way")
	b.stabbed(b.to_global(b.middle), b.most / 2, Vector3.LEFT)
	await frames(10)
	check(not job.done and job.share() > 0.4 and "%" in job.line(), "half dead: %s" % job.line())
	b.stabbed(b.to_global(b.middle), b.most, Vector3.LEFT)
	for k in 60 * 4:
		await physics_frame
		if job.done:
			break

# One kill after the other, in every way the audience knows.
func plays_applause(a: Node3D, _p: Node3D, job: Node3D) -> void:
	var l: Node = a.studio.live
	for k in 60 * 60: # three, two, one
		await physics_frame
		if l.on:
			break
	check(l.on and job.share() < 0.5, "on air, and the audience has seen nothing yet (%.2f)" % job.share())
	for k in 60 * 120:
		await physics_frame
		if k % 30 == 0:
			for e in get_nodes_in_group("enemies"):
				if e.rising <= 0 and e.health > 0:
					e.hurt(e.health)
		if job.done:
			break

# The crack comes, also with hardly anybody left, and enemies fall in.
func plays_chasm(a: Node3D, p: Node3D, job: Node3D) -> void:
	var r: Node3D = a.rift
	p.position = a.by_stairs(0, 2.0) + Vector3.UP * (a.level.position.y + 0.05)
	a.to_spawn = 0
	for k in 60 * 40:
		await physics_frame
		if r.mood == "sways":
			break
	check(r.mood == "sways" and "OF" in job.line(), "the floor cracks also when nobody is left: %s" % job.line())
	for k in job.WANTS:
		var e = dummy(a, Vector3((r.x0 + r.x1) / 2, a.level.position.y - 0.5, lerpf(r.from_z, r.to_z, 0.3 + 0.08 * k)))
		await frames(90)
	check(job.fed >= job.WANTS, "%d enemies lie in the gap" % job.fed)

func plays_altars(a: Node3D, p: Node3D, job: Node3D) -> void:
	for i in job.at.size():
		var here: Vector3 = job.to_global(job.at[i])
		stands_before(p, here, here + job.fronts[i] * 1.35 + Vector3.UP * 0.05)
		await frames(5)
		check(job.prompt() != "" and job.next_place() != null, "altar %d: %s" % [i, job.prompt()])
		Input.action_press("use")
		for k in 60 * 5:
			await physics_frame
			p.velocity = Vector3.ZERO
			if k % 10 == 0:
				a.slay_all()
			if job.lit[i] >= 1:
				break
		Input.action_release("use")
		await frames(3)
		if i == 0: # an enemy beside the altar puts the candles out
			var e = dummy(a, here + job.fronts[i] * 1.2)
			await frames(60)
			check(job.lit[0] < 0.95 and job.burning() == 0, "an enemy at the altar puts candles out (%.2f)" % job.lit[0])
			if is_instance_valid(e):
				e.queue_free()
			Input.action_press("use")
			for k in 90:
				await physics_frame
			Input.action_release("use")
			await frames(3)
		check(job.burning() == i + 1 or job.done, "%d altars burn" % job.burning())

# Shoots at a place from there, a little way off, until `until` says so.
func shoots_at(a: Node3D, job: Node3D, there: Vector3, damage: float, until: Callable, most := 60) -> void:
	for k in most:
		if until.call():
			return
		var from := there + Vector3(0, 1, 3)
		var found: Dictionary = a.player.shots.trace((there - from).normalized(), 0, from, 6.0)
		if found.wall:
			a.worm.shot(found.what, found.end, damage, (there - from).normalized())
		await frames(3)

func plays_roots(a: Node3D, p: Node3D, job: Node3D) -> void:
	a.slay_all()
	var b: Vector3 = job.to_global(job.at[0])
	a.blaze.heat(b, 2.0) # fire alone does nothing to a wet root
	await frames(30)
	check(job.burnt[0] == 0 and job.whole(0) > 0.8 and job.line().begins_with("TOO WET"), "a wet root doesn't burn: %s" % job.line())
	for k in 60 * 9: # and grows back
		await physics_frame
	check(job.whole(0) == 1, "the arms are whole again (%.2f)" % job.whole(0))
	for i in job.at.size():
		var here: Vector3 = job.to_global(job.at[i])
		var drum: Vector3 = job.to_global(job.drums[i])
		stands_before(p, drum, drum + Vector3(0, 0.05, 1.3))
		await frames(5)
		check(job.prompt() != "", "a torch at drum %d: %s" % [i, job.prompt()])
		for tries in 4:
			if p.lug.kind != "brand":
				a.slay_all()
				Input.action_press("use")
				await frames(4)
				Input.action_release("use")
				await frames(10)
		check(p.lug.kind == "brand", "the torch is in the player's hand (%s, %s)" % [p.grabs.what, p.holds.on.keys()])
		await frames(30)
		for arm in job.ARMS:
			if i == 1 and arm < 6: # by hand
				continue
			await shoots_at(a, job, here + job.hulls[i].get_child(arm).position, 45.0, func() -> bool: return job.left[i][arm] <= 0.05, 20)
		if i == 1:
			for k in 14:
				stands_before(p, here, here + free_side(a, here) * 1.6 + Vector3.UP * 0.05)
				job.struck(2.5, k % 2 == 0)
				await frames(4)
		check(job.whole(i) < 0.3, "the arms of root %d are off (%.2f)" % [i, job.whole(i)])
		stands_before(p, here, here + free_side(a, here) * 3.2 + Vector3.UP * 0.05)
		p.camera.rotation.x = -0.35
		await frames(2)
		p.lug.winds()
		await frames(60)
		check(job.burnt[i] > 0, "the torch burns the stump")
		await frames(int(60 * 7.8))
		a.slay_all()

func plays_flytrap(a: Node3D, p: Node3D, job: Node3D) -> void:
	var here: Vector3 = job.to_global(job.at)
	var open: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "." and not a.grid.is_point_solid(c) and absf(a.cell_center(c.x, c.y).distance_to(job.at) - 7.0) < 1.6)
	p.position = job.to_global(a.cell_center(open[0].x, open[0].y)) + Vector3.UP * 0.05
	a.slay_all()
	await frames(60 * 8) # the plant clears the floor around the plant
	for i in 4:
		job.hp[i] = 1.0
		job.turns(i, job.RESTS)
	job.does(["hit", 0, 100.0])
	check(job.hp[0] > 0.9, "a shut head hardly feels a shot (%.2f)" % job.hp[0])
	for i in 4:
		job.hurts(i, 0.5)
	var before: int = job.eaten
	var e = dummy(a, here + free_side(a, here, 3.4, 1.2) * 2.9) # an enemy too near, or a body, goes down
	for k in 60 * 25:
		await physics_frame
		if job.eaten > before and not is_instance_valid(e):
			break
	check(job.eaten > before and (not is_instance_valid(e) or e.is_queued_for_deletion()), "the plant eats an enemy")
	check(job.hp[0] > 0.55, "and heals (%.2f)" % job.hp[0])
	check(a.loose.things.has(job.BOTTLE), "gas bottles stand at the heaters")
	job.turns(1, job.GAPES)
	await frames(30)
	var b = a.loose.throws(job.BOTTLE + 50, "propane", 0, Transform3D(Basis(), job.mouth(1) + Vector3(0, 0.3, 0)), Vector3.DOWN, Vector3.ZERO, true)
	await frames(6)
	check(not is_instance_valid(b) or b.is_queued_for_deletion(), "an open mouth swallows a gas bottle")
	await frames(90)
	check(job.hp[1] == 0, "and the bottle goes off inside")
	for i in job.HEADS:
		for k in 60 * 20:
			if job.hp[i] <= 0:
				break
			if k % 10 == 0:
				a.slay_all()
			if job.mood[i] in job.OPEN and k % 6 == 0:
				job.shot(job.hulls[i], job.mouth(i), 60.0, Vector3.DOWN)
			await physics_frame
		check(job.hp[i] <= 0, "head %d is dead" % i)
	await frames(10)

func plays_drawers(a: Node3D, p: Node3D, job: Node3D) -> void:
	a.slay_all()
	var was: int = a.alive + a.to_spawn
	for i in job.mood.size(): # no other drawer opens meanwhile
		if job.mood[i] != job.SEALED:
			job.turns(i, job.SHUT)
	job.next_in = 999.0
	job.turns(0, job.KNOCKS) # nobody comes to shut this one
	for k in 60 * 9:
		await physics_frame
		if job.mood[0] == job.EMPTY:
			break
	check(a.alive > 0 and job.mood[0] == job.EMPTY, "a body climbs out and is an enemy (%d before, %d now)" % [was, a.alive])
	var near: Array = a.near(job.front_of(0), 2.4)
	check(near.any(func(e: Node3D) -> bool: return e.points == 0 and e.rising <= 0 and e.health > 0), "the enemy stands before the drawer and pays nothing (%d there)" % near.size())
	a.slay_all()
	for i in job.mood.size():
		if job.mood[i] == job.SHUT:
			job.turns(i, job.KNOCKS)
		for k in 60 * 6:
			if job.mood[i] in [job.SITS, job.EMPTY]:
				break
			await physics_frame
		var out: Vector3 = job.roots[job.of[i]].global_basis.z
		var there: Vector3 = job.front_of(i) * Vector3(1, 0, 1) + Vector3.UP * job.to_global(Vector3.ZERO).y
		stands_before(p, there, there + out * 1.0 + Vector3.UP * 0.05)
		p.camera.rotation.x = (job.front_of(i).y - p.camera.global_position.y) * 0.5
		await frames(3)
		if i % 2:
			job.struck(2.5, false) # V
		else:
			check(job.prompt() == "[F] SLAM THE DRAWER", "drawer %d: %s" % [i, job.prompt()])
			Input.action_press("use")
			await frames(3)
			Input.action_release("use")
		await frames(20)
		check(job.mood[i] == job.LOOSE, "the drawer is shut, and the handle still has to be turned (%d)" % job.mood[i])
		there = job.front_of(i) * Vector3(1, 0, 1) + Vector3.UP * job.to_global(Vector3.ZERO).y
		stands_before(p, there, there + out * 1.0 + Vector3.UP * 0.05)
		if i == 2: # too late
			await frames(60 * 4)
			check(job.mood[i] in [job.KNOCKS, job.OPENS], "a drawer whose handle nobody turns opens again")
			for k in 60 * 6:
				await physics_frame
				if job.mood[i] == job.SITS:
					break
			job.does(["slam", i])
			await frames(20)
			stands_before(p, there, there + out * 1.0 + Vector3.UP * 0.05)
		await frames(3)
		for tries in 4:
			if tries: # an enemy has pushed the player away, and the drawer may be open again
				a.slay_all()
				for k in 60 * 6:
					if job.mood[i] in job.OUT + [job.LOOSE]:
						break
					await physics_frame
				job.does(["slam", i])
				await frames(20)
				stands_before(p, there, there + out * 1.0 + Vector3.UP * 0.05)
				await frames(3)
			Input.action_press("use")
			for k in 90:
				await physics_frame
				p.velocity = Vector3.ZERO
				if job.mood[i] == job.SEALED:
					break
			Input.action_release("use")
			await frames(3)
			if job.mood[i] == job.SEALED:
				break
		check(job.mood[i] == job.SEALED and job.tags[i].visible or job.done, "a red tag on drawer %d" % i)
		a.slay_all()
func plays_graves(a: Node3D, p: Node3D, job: Node3D) -> void:
	for i in job.at.size():
		var here: Vector3 = job.to_global(job.at[i])
		check(not a.ray(here + Vector3.UP, here + Vector3.DOWN * (job.DEEP - 0.05), a.SOLID), "grave %d is a real hole" % i)
		stands_before(p, here, here + job.roots[i].basis * Vector3(-2.7, 0.05, 0))
		var e = dummy(a, here + job.roots[i].basis * Vector3(-1.6, 0, 0))
		await frames(2)
		if i == 0: # a dead body, and F
			a.slay(e)
			for k in 60 * 8:
				await physics_frame
				if not is_instance_valid(e) or k % 90 == 89: # the body burst, rotted away or slid too far: another one
					e = dummy(a, here + job.roots[i].basis * Vector3(-1.6, 0, 0))
					a.slay(e)
				stands_before(p, e.position, here + ((e.position - here) * Vector3(1, 0, 1)).normalized() * 2.7 + Vector3.UP * 0.05)
				if job.prompt():
					break
			check(job.prompt() != "", "a body beside the grave: %s" % job.prompt())
			Input.action_press("use")
			await frames(4)
			Input.action_release("use")
		elif i == 1: # the player shoves, and the enemy stumbles over the rim
			e.position = here + job.roots[i].basis * Vector3(-1.3, 0, 0)
			e.stagger(job.roots[i].basis.x, 8)
		else: # thrown across the grave
			e.launch(job.roots[i].basis.x, 11)
		for k in 60 * 9:
			await physics_frame
			if job.full[i] >= 1:
				break
		check(job.full[i] >= 1 and job.names[i].modulate.r > 1, "grave %d is shut (%.2f), and the name burns" % [i, job.full[i]])
		await frames(50)
		check(not is_instance_valid(e) or e.is_queued_for_deletion() or e.health <= 0, "and nobody gets out of grave %d alive" % i)

func plays_skulls(a: Node3D, p: Node3D, job: Node3D) -> void:
	check(job.lying().size() == 2 + int(not job.stolen), "two skulls lie there, and a third once the thief is dead")
	if job.stolen:
		var e = dummy(a, p.position - p.basis.z * 4)
		e.health = 100
		for k in 60 * 5: # an enemy has the third
			await physics_frame
			if job.thief:
				break
		var thief: Variant = job.by_tag(job.thief)
		check(thief != null and is_instance_valid(job.mask), "an enemy wears the third skull")
		a.slay(thief)
		await frames(90)
	check(job.lying().size() == 3 and not job.stolen, "the dead enemy drops the skull")
	for i in 3:
		p.holds.drop("lug")
		var b: Node3D = null
		for k in 60 * 12: # the skull may still roll, or lie where nobody can go and come back
			await physics_frame
			a.slay_all()
			if not job.lying():
				continue
			b = job.lying()[0]
			var way := Vector3.FORWARD.rotated(Vector3.UP, k * 0.7)
			var stand := Vector3(b.global_position.x, job.global_position.y + 0.05, b.global_position.z) + way * 1.25
			if a.map.get(a.cell_of(stand), " ") not in ".S" or a.ray(stand + Vector3.UP * 1.5, b.global_position, a.WORLD).get("position", b.global_position).distance_to(b.global_position) > 0.3:
				continue
			stands_before(p, b.global_position, stand)
			p.camera.rotation.x = -atan2(p.camera.global_position.y - b.global_position.y, 1.25)
			await physics_frame
			if p.grabs.what == "thing" and a.loose.finds(p, 1.9) == b:
				break
		var before := "F takes '%s', the hands hold %s, near is %s, %s" % [p.grabs.what, p.holds.on.keys(), a.loose.finds(p, 1.9), p.edge.how]
		Input.action_press("use")
		await frames(2)
		Input.action_release("use")
		await frames(30)
		check(p.lug.kind == job.KIND, "the left hand takes skull %d (%s)" % [i, "%s, on '%s', before: %s, now: the hands hold %s, '%s'" % [b.global_position - p.position, a.map.get(a.cell_of(b.global_position), " "), before, p.holds.on.keys(), p.lug.kind] if is_instance_valid(b) else "gone"])
		var there: Vector3 = job.hole(i)
		var out: Vector3 = job.wall.global_basis.z
		stands_before(p, there, Vector3(there.x, job.global_position.y + 0.05, there.z) + out * (1.3 if i != 1 else 2.6))
		await frames(3)
		if i == 1: # thrown into the hole
			p.camera.rotation.x = -atan2(p.camera.global_position.y - there.y, 2.6)
			Input.action_press("melee")
			await frames(2)
			Input.action_release("melee")
		else:
			check(job.prompt() != "" and p.lug.says() == job.prompt(), "before the wall: %s" % job.prompt())
			Input.action_press("use")
			await frames(2)
			Input.action_release("use")
		for k in 60:
			await physics_frame
			if job.placed() > i:
				break
		check(job.placed() == i + 1 and not p.lug.holds(), "%d skulls are back" % job.placed())
		await frames(90)
	check(job.seen >= job.spots.size() - 1, "every eye in the wall is lit")

func plays_nooses(a: Node3D, p: Node3D, job: Node3D) -> void:
	check(job.at.size() >= 2, "%d gallows stand there" % job.at.size())
	var stand := func(i: int) -> Vector3: return job.roots[i].global_transform * Vector3(1.05, 0.05, 1.75)
	stands_before(p, job.lever_at(0), stand.call(0))
	await frames(4)
	Input.action_press("use")
	await frames(3)
	Input.action_release("use")
	check(job.t[0] >= 0 and job.plates[0].disabled, "the lever opens the trapdoor")
	for k in 60 * 5:
		await physics_frame
		if job.t[0] < 0:
			break
	check(job.t[0] < 0 and job.hung == 0 and not job.plates[0].disabled, "nobody stood there, so nobody counts, and the trapdoor shuts again")
	for n in 5:
		var i: int = n % job.at.size()
		for k in 60 * 12:
			await physics_frame
			a.slay_all()
			if job.t[i] < 0:
				break
		var here: Vector3 = job.to_global(job.at[i])
		var e = dummy(a, here)
		stands_before(p, job.lever_at(i), stand.call(i))
		await frames(4)
		check(job.prompt() == "[F] HANG THE ENEMY", "an enemy on trapdoor %d: %s" % [i, job.prompt()])
		if n == 1:
			p.camera.rotation.x = -atan2(p.camera.global_position.y - job.lever_at(i).y, 1.15)
			Input.action_press("shoot")
			await frames(3)
			Input.action_release("shoot")
		else:
			Input.action_press("use")
			await frames(3)
			Input.action_release("use")
		await frames(100)
		check(is_instance_valid(e) and e.health > 0 and e.parts and e.parts[0].global_position.y > here.y + 0.75 and e.sinews and e.sinews.how == "hangs", "the enemy hangs and kicks, %.2f over the floor, %s" % [e.parts[0].global_position.y - here.y if is_instance_valid(e) and e.parts else 0.0, e.sinews.how if is_instance_valid(e) and e.sinews else "nothing"])
		check(job.hung == n + 1, "%d enemies hanged" % job.hung)
	for i in job.at.size(): # after the end every trapdoor shuts again
		for k in 60 * 12:
			await physics_frame
			if job.t[i] < 0:
				break
	check(job.t.all(func(s: float) -> bool: return s < 0), "and every trapdoor is shut again")
# Two supports with a blow and shots, and the last one when enemies stand below. The player stands aside.
func plays_scaffold(a: Node3D, p: Node3D, job: Node3D) -> void:
	var before: float = job.share()
	p.position = job.to_global(job.foot) + job.falls * 1.0 + Vector3.UP * 0.05
	a.shakes(job.props[0].root.global_position + job.falls * 0.3 + Vector3.UP, 1.0, 0.12)
	await frames(3)
	check(job.share() > before and job.broken[0] < 0.3, "a blow bends a support (%.2f)" % job.broken[0])
	a.blast(job.props[0].root.global_position + job.falls + Vector3.UP, 2.5, 200)
	await frames(5)
	check(job.broken[0] >= 1, "an explosion breaks the support")
	for i in range(1, job.bays):
		var body: Node = job.props[i].root.find_children("*", "StaticBody3D", true, false)[0]
		for k in 40:
			a.wears_down(body, body.global_position, 60)
			if job.broken[i] >= 1:
				break
		await frames(5)
	check(job.gone() == job.bays and not job.done, "with one support left the scaffold stands")
	await frames(60)
	check(job.lean > 0.05, "and leans (%.2f)" % job.lean)
	a.slay_all()
	await frames(5)
	var e = dummy(a, job.to_global(job.foot) + job.falls * 3 + job.along * 1.5)
	var aside: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "." and not job.is_under(job.to_global(a.cell_center(c.x, c.y)), 2.0))
	var far = dummy(a, job.to_global(a.cell_center(aside[0].x, aside[0].y)))
	await frames(12)
	check(job.below >= 1 and "BELOW" in job.line(), "the display counts who stands below: %s" % job.line())
	p.position = job.to_global(job.foot) + job.falls * 5 + job.along * 2 + Vector3.UP * 0.05
	a.blast(job.props[job.bays].root.global_position + job.falls + Vector3.UP, 2.2, 200)
	await frames(60)
	check(job.done and not job.shown() and is_instance_valid(e) and e.health > 0, "the last support is gone, and there is time to get away")
	while job.t < job.FALLS - 0.2:
		await physics_frame
	var since := Time.get_ticks_usec()
	for k in 20:
		job.settle()
	print("  a step of the fall takes %d us for %d poles and planks" % [(Time.get_ticks_usec() - since) / 20, job.parts.size()])
	p.god = false
	p.health = 100
	p.velocity = Vector3.ZERO
	p.position = job.to_global(job.foot) + job.falls * 5 + job.along * 2 + Vector3.UP * 0.05
	while job.t < job.FALLS + 0.6:
		await physics_frame
	check(p.health < 100 and p.health > 0, "the steel hurts the player, and never kills the player (%d, at %s, held by %s)" % [p.health, p.position - job.to_global(job.foot), p.holds.on.keys()])
	p.god = true
	await frames(60)
	check((not is_instance_valid(e) or e.health <= 0) and is_instance_valid(far) and far.health > 0, "the scaffold kills who stands below (%s), and nobody else (%s)" % [e.health if is_instance_valid(e) else 0, far.health if is_instance_valid(far) else "gone"])

# One boiler after the other: the valve with F, then away. Enemies beside the boiler die.
func plays_boilers(a: Node3D, p: Node3D, job: Node3D) -> void:
	for i in job.MANY:
		var here: Vector3 = job.to_global(job.at[i])
		for k in 60 * 6: # the last burst knocked the player down
			await physics_frame
			if p.fall.how == "":
				break
		stands_before(p, here, here + job.fronts[i] * 1.6 + Vector3.UP * 0.05)
		await frames(5)
		check(job.prompt() != "" and job.next_place() != null, "boiler %d: %s" % [i, job.prompt() if job.prompt() else "the player %s, %s, %s, %s from the boiler" % [p.holds.now(), p.last.how, p.fall.how, p.position - here]])
		Input.action_press("use")
		for k in 60 * 8:
			await physics_frame
			p.velocity = Vector3.ZERO
			if k % 10 == 0:
				a.slay_all()
			if i == 0 and k == 60: # a player who lets go loses pressure
				Input.action_release("use")
				await frames(70)
				var was: float = job.heat[0]
				await frames(60)
				check(was > 0.1 and job.heat[0] < was and job.heat[0] > 0, "an open valve that nobody holds lets the boiler cool down (%.2f to %.2f)" % [was, job.heat[0]])
				Input.action_press("use")
			if job.heat[i] >= 1:
				break
		Input.action_release("use")
		await frames(3)
		check(job.heat[i] >= 1 and job.heat[i] < 1.1 and "GET AWAY" in job.line(), "the needle is in the red: %s" % job.line())
		a.slay_all()
		var e = dummy(a, here + job.fronts[i] * 2.2)
		await frames(60 * 3)
		check(not job.all[i].gone, "and there are some seconds to get away")
		p.god = false
		p.health = 100
		e.position = here + job.fronts[i] * 2.2
		for k in 60 * 4:
			await physics_frame
			if job.all[i].gone:
				break
		await frames(2)
		check(p.health < 100 and p.health > 0, "the burst hurts a player who stays, and never kills the player (%d)" % p.health)
		p.god = true
		await frames(20)
		check(job.gone() == i + 1 and (not is_instance_valid(e) or e.health <= 0), "%d boilers are gone, and the enemy beside the boiler is dead (health %s, %s m away)" % [job.gone(), e.health if is_instance_valid(e) else 0, snappedf(e.position.distance_to(here), 0.1) if is_instance_valid(e) else "-"])

# Two gas wheels with F, a shot at the burner that does nothing without gas, and the shot that lights the flare.
func plays_flarestack(a: Node3D, p: Node3D, job: Node3D) -> void:
	var target: Node = job.mast.find_children("*", "StaticBody3D", true, false).filter(func(b: Node) -> bool: return b.has_meta("burner"))[0]
	check(a.cell_of(job.to_global(job.foot) + job.out * 2) not in a.map or a.map[a.cell_of(job.to_global(job.foot) + job.out * 2)] == " ", "the stack stands at the edge of the floor")
	for i in job.MANY:
		var here: Vector3 = job.to_global(job.spots[i])
		stands_before(p, here, here + job.fronts[i] * 1.35 + Vector3.UP * 0.05)
		a.wears_down(target, job.burner(), 40)
		await frames(5)
		check(job.prompt() != "" and job.next_place() != null and not job.done, "gas wheel %d: %s, and without gas no shot lights the flare" % [i, job.prompt()])
		Input.action_press("use")
		for k in 60 * 5:
			await physics_frame
			p.velocity = Vector3.ZERO
			if k % 10 == 0:
				a.slay_all()
			if job.open[i] >= 1:
				break
		Input.action_release("use")
		await frames(3)
		check(job.open[i] >= 1, "the wheel is open (%.2f, the player %s from the wheel, held by %s, fall \"%s\")" % [job.open[i], p.position - here, p.holds.on.keys(), p.fall.how])
	check(job.has_gas() and "BURNER" in job.line() and job.next_place()[1] == "BURNER", "the player has to light the flare now: %s" % job.line())
	a.slay_all()
	await frames(5)
	var e = dummy(a, job.to_global(job.foot) - job.out * 9)
	# A real shot: the player looks at the burner from the floor, and the line of fire has to meet the burner
	p.position = job.to_global(job.foot) - job.out * 8 + Vector3.UP * 0.05
	var eye: Vector3 = p.position + Vector3.UP * 1.6
	var met: Dictionary = a.ray(eye, job.burner() - Vector3.UP * 0.5, a.WORLD)
	check(met and met.collider == target, "the player sees the burner from the floor")
	a.wears_down(target, job.burner(), 40)
	var most := 0 # the last enemy goes mad, and has more health than before (MAD in rush.gd)
	for k in 60 * 4:
		await physics_frame
		most = maxi(most, e.health if is_instance_valid(e) else most)
	check(job.done and not job.shown() and job.mast.visible, "a shot lights the flare")
	check(not is_instance_valid(e) or e.health <= 0 or e.health < most, "burning drops rain on the enemy (%d of %d)" % [e.health if is_instance_valid(e) else 0, most])
	for k in 60 * 8:
		await physics_frame
		if job.shown():
			break
	check(job.shown() and not job.mast.visible, "the stack is gone before the next floor comes (%.1f s)" % job.since)
# Shots from close by until every cone is torn.
func plays_speakers(a: Node3D, p: Node3D, job: Node3D) -> void:
	for i in job.stacks.size():
		var s: Dictionary = job.stacks[i]
		for shots in 200:
			if s.dead:
				break
			var k := range(4).filter(func(n: int) -> bool: return s.left[n] > 0)[0] as int
			var at: Vector3 = job.spot(s, k)
			stands_before(p, at, s.root.global_position + s.front * 1.7 + Vector3.UP * 0.05)
			aim(p, at)
			p.shots.bullets(p.weapon().stats)
			await frames(6)
			if shots % 5 == 0:
				a.slay_all()
		check(s.dead and job.playing() == job.stacks.size() - i - 1, "stack %d is dead, %d still play" % [i, job.playing()])

# Every box from the shelf to the machine. A phone is picked up, one is shot, and one box gets lost.
func plays_shredder(a: Node3D, p: Node3D, job: Node3D) -> void:
	p.holds.drop("lug")
	var press := func(secs: float) -> void:
		Input.action_press("use")
		for k in int(60 * secs):
			await physics_frame
			p.velocity = Vector3.ZERO
			if k % 10 == 0:
				a.slay_all()
		Input.action_release("use")
		await frames(3)
	job.quiet = 0.0
	for k in 60 * 5:
		await physics_frame
		if job.rings >= 0:
			break
	check(job.rings >= 0, "a phone rings")
	if job.rings >= 0:
		var there: Vector3 = job.phones[job.rings].calls.global_position
		var free: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == ".").map(func(c: Vector2i) -> Vector3: return a.cell_center(c.x, c.y) + Vector3.UP * (a.level.position.y + 0.05))
		free.sort_custom(func(one: Vector3, other: Vector3) -> bool: return one.distance_to(there) < other.distance_to(there))
		stands_before(p, there, free[-1])
		var e = dummy(a, there + Vector3(2, 0, 0))
		e.tag = 2 # only every other enemy cares
		job.rung = 0.0
		await frames(70)
		check(e.called != Vector3.INF, "an enemy goes to the phone")
		var clear := free.filter(func(at: Vector3) -> bool: return at.distance_to(e.position) > 4 and at.distance_to(e.position) < 10 and a.ray(e.position + Vector3.UP * 1.5, at + Vector3.UP * 1.4, a.WORLD).is_empty())
		if clear: # not every phone stands where anybody sees far
			stands_before(p, e.position, clear[0])
			await frames(40)
			check(e.called == Vector3.INF, "and forgets the phone with the player in sight, %.1f m away" % e.position.distance_to(p.position))
		e.queue_free()
		await frames(2)
		if job.rings < 0: # the phone gave up
			job.quiet = 0.0
			await frames(3)
		job.rung = 0.0
		var first: int = job.rings
		var phone: Dictionary = job.phones[first]
		stands_before(p, phone.root.global_position, phone.root.global_position + phone.front * 1.2 + Vector3.UP * 0.05)
		await frames(4)
		check("PHONE" in job.prompt(), "beside the phone: %s" % job.prompt())
		await press.call(0.1)
		check(job.rings < 0 and not phone.gone, "the phone is silent")
		aim(p, phone.body.global_position + Vector3.UP * 0.1)
		for shots in 12:
			if not phone.gone:
				p.shots.bullets(p.weapon().stats)
				await frames(4)
		check(phone.gone, "and a shot breaks the phone")
	var lost := false
	for i in job.MANY + 1:
		if job.done:
			break
		var left: Array = job.shelves.filter(func(s: Dictionary) -> bool: return not s.out)
		var s: Dictionary = left[0]
		var shelf: Vector3 = job.to_global(s.at)
		stands_before(p, shelf, shelf + s.front * 1.2 + Vector3.UP * 0.05)
		await frames(4)
		check("FILES" in job.prompt(), "at the shelf: %s" % job.prompt())
		await press.call(0.1)
		check(job.carries() and s.out, "a box is under the arm")
		if not lost: # over the edge
			lost = true
			await frames(20)
			p.lug.puts_down(Vector3.ZERO)
			await frames(3)
			for b in a.loose.things.values():
				if is_instance_valid(b) and b.get_meta("thing", "") == "files":
					b.global_position += Vector3.DOWN * 40
			await frames(60 * 5)
			check(not s.out and not job.carries(), "a box that fell off the tower stands on the shelf again")
			continue
		await frames(20)
		var here: Vector3 = job.to_global(job.at)
		stands_before(p, here, here + job.front * 1.45 + Vector3.UP * 0.05)
		await frames(4)
		check("SHREDDER" in job.prompt(), "at the machine: %s" % job.prompt())
		var was: int = job.eaten
		await press.call(3.6)
		check(job.eaten == was + 1 and not job.carries(), "%d boxes are eaten" % job.eaten)

# The lever calls the train, the horn calls real enemies onto the rails, and a crowd on the rails counts.
func plays_railway(a: Node3D, p: Node3D, job: Node3D) -> void:
	var gone := func(secs: float) -> void: # until no train is there and the lever moves again
		for k in int(60 * secs):
			await physics_frame
			if job.can_call() or job.done:
				return
	for go in 4:
		await gone.call(60.0)
		if job.done:
			break
		a.slay_all()
		a.to_spawn = 0
		var post: Vector3 = job.to_global(job.signal_at)
		stands_before(p, post, post + Vector3(0, 0.05, job.side * 1.3))
		await frames(3)
		check("CALL" in job.prompt(), "at the signal: %s%s" % [job.prompt(), "" if job.prompt() else " %s from the signal, %s, %s, %s" % [p.position - post, p.last.how, p.holds.now(), job.rested]])
		Input.action_press("use")
		await frames(4)
		Input.action_release("use")
		check(job.on_way() and a.train.t > -job.EARLY - 0.1, "the lever calls the train")
		if go == 0: # enemies hear the horn, and want to stand on the rails
			job.brings(4)
			await frames(60 * 4)
			var horn: Vector3 = job.to_global(job.horn_at)
			stands_before(p, horn, horn + Vector3(0, 0.05, job.side * 1.3))
			await frames(3)
			check("HORN" in job.prompt(), "at the horn: %s" % job.prompt())
			Input.action_press("use")
			for k in 60 * 2:
				await physics_frame
				p.velocity = Vector3.ZERO
			var coming := get_nodes_in_group("enemies").filter(func(e) -> bool: return e.called != Vector3.INF and a.map[a.cell_of(e.called)] == "T")
			check(job.air < 0.9 and coming.size() > 0, "%d enemies run onto the rails, and the tank has %.1f left" % [coming.size(), job.air])
			for k in 60 * 7:
				await physics_frame
				p.velocity = Vector3.ZERO
			check(job.air < 0.15 or a.train.t > 0, "the tank runs empty")
			Input.action_release("use")
			p.position.z += job.side * 4
			continue
		for k in 9:
			dummy(a, Vector3(job.to_global(job.horn_at).x + k - 4, a.level.position.y + 0.05, a.train.global_position.z + 0.3 * (k % 3 - 1))).health = 50
		var was: int = job.eaten
		await gone.call(40.0)
		check(job.eaten >= was + 7 or job.done, "the train has run over %d" % job.eaten)
	check(job.done and job.eaten >= job.MANY, "the train is fed")

# The winch lets down the corner with the crowd, the player holds on, and an enemy thrown off the edge counts as well.
func plays_tipper(a: Node3D, p: Node3D, job: Node3D) -> void:
	for k in 60 * 20:
		await physics_frame
		if a.crane.is_out():
			break
	check(a.crane.is_out() and job.is_ready(), "the floor hangs out there, and the winch is ready")
	for go in 5:
		if job.done:
			break
		var ahead: Array = range(4).filter(func(k: int) -> bool: return a.crane.chains[k].way.dot(-job.front) > 0.25) # only corners that lie ahead of a player at the lever
		var c: Dictionary = a.crane.chains[ahead[go % ahead.size()]]
		var corner: Vector3 = a.level.position + c.at - c.way * 3.0
		for k in 7:
			zombie_at(a, "walker", corner + Vector3(k % 3 - 1, 0, k / 3 - 1) * 1.1)
		var here: Vector3 = job.to_global(job.at)
		stands_before(p, here + c.way * 6, here + job.front * 1.25 + Vector3.UP * 0.05)
		await frames(3)
		check("CORNER" in job.prompt(), "at the winch: %s" % job.prompt())
		var was: int = job.gone
		Input.action_press("use")
		await frames(4)
		Input.action_release("use")
		check(job.goes == ahead[go % ahead.size()] and a.crane.is_groaning() and a.lean.grip != null, "the corner that the player looks at is about to go (%d), and the player holds on (%s)" % [job.goes, p.holds.now()])
		await frames(60 * 3)
		check(not a.crane.falling.is_empty() and a.lean.far > 20, "the corner is down (%.0f degrees)" % a.lean.far)
		for k in 60 * 22:
			await physics_frame
			if job.is_ready() or job.done:
				break
		check(job.gone > was + 2 or job.done, "%d enemies are over the edge" % job.gone)
		check(p.position.y > a.level.position.y - 1, "and the player is still on the floor")
