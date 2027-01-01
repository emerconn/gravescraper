extends "res://test/test_bosses.gd"
# Floors that are built a little each frame ("pieces"), floors that come back as the player left the floors ("past"), and what happens on a
# floor with the lamps out ("dark").
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_mason.gd -- pieces

const Mason := preload("res://game/mason.gd")
const Memory := preload("res://game/memory.gd")

# Everything solid on a floor, in some order that doesn't depend on how the floor was built.
func solids(root: Node3D) -> Array:
	var all := []
	for s: CollisionShape3D in root.find_children("*", "CollisionShape3D", true, false):
		var at := s.transform
		var up: Node = s.get_parent()
		while up != root:
			at = up.transform * at
			up = up.get_parent()
		var body: CollisionObject3D = s.get_parent()
		if body.has_meta("bell") or body.has_meta("thing"): # the bell swings, and what lies about to be thrown (loose.gd) comes with the dressing
			continue
		all.append("%s %s %d %s" % [at.origin.snappedf(0.01), s.shape.size.snappedf(0.01) if s.shape is BoxShape3D else s.shape.points.size() if s.shape is ConvexPolygonShape3D else snappedf(s.shape.radius, 0.01), body.collision_layer, s.disabled])
	all.sort()
	return all

func boxes(root: Node3D) -> int:
	var n := 0
	for m: MultiMeshInstance3D in root.find_children("*", "MultiMeshInstance3D", true, false):
		n += m.multimesh.instance_count
	return n

func whole(site) -> bool:
	return site.done and site.solid

func pieces(a, p) -> void:
	# The same floor, whether the floor is built at once or not.
	for n: int in [2, 3, 5, 6, 8]:
		var once: Node3D = a.build_floor(n)
		Mason.site_of(once).finish()
		var site = a.mason.ask(n, {high = 60.0})
		var took := 0
		var fell := 0.0
		while not whole(site) and took < 2000:
			took += 1
			await process_frame
			if site.solid and not fell:
				fell = took
		check(whole(site) and took > 3 and fell > 0 and fell < took, "floor %d, %s, is built over %d frames, and the player can stand on the floor after %d" % [n, a.Floors.plan_of(1, n), took, fell])
		var one := solids(once)
		var other := solids(site.root)
		check(one == other and one.size() > 20, "and is the same as the one built at once (%d solid things and %d)" % [one.size(), other.size()])
		check(boxes(once) == boxes(site.root) and once.get_child_count() == site.root.get_child_count(), "and looks the same (%d boxes and %d)" % [boxes(once), boxes(site.root)])
		var middle: Vector3 = a.cell_center(5, 3) + Vector3.UP * (a.floor_y(n) + 60)
		await physics_frame
		check(not a.ray(middle + Vector3.UP, middle + Vector3.DOWN, a.WORLD).is_empty(), "there's something to stand on")
		once.free()
		a.mason.clear_away(site.root)
		check(a.ray(middle + Vector3.UP, middle + Vector3.DOWN, a.WORLD).is_empty() or not site.root.visible, "a floor thrown away is gone at once")
		took = 0
		while a.mason.rubble and took < 2000:
			took += 1
			await process_frame
		check(took > 1 and took < 2000, "but taken apart bit by bit (%d frames)" % took)
	# While enemies fight up here.
	a.Gore.at_once = false # by the clock, as a player would play
	var all := []
	for i in 14:
		var e = dummy(a, p.position + Vector3(i % 7 - 3.0, 0, -4.0 - i / 7 * 1.5), ["walker", "runner", "spitter"][i % 3])
		e.speed = 1.5
	p.god = true
	a.alive = 50
	for n: int in [1, 2, 3]:
		var under = a.mason.ask(n, {high = -a.floor_y(n) - 6.0, soon = 3.0})
		while not whole(under):
			Input.action_press("shoot")
			await process_frame
			all.append(a.mason.spent / 1000.0)
		a.mason.clear_away(under.root)
		while a.mason.rubble:
			await process_frame
			all.append(a.mason.spent / 1000.0)
	Input.action_release("shoot")
	all.sort()
	# on a machine that runs five other games, too, the same work takes three times as long. All at once a floor would take 100 ms and more
	check(all[all.size() / 2] < 12.0 and all.size() > 40, "three floors come and go under a fight, a little in each frame (half %.1f, the slowest %.1f, %d frames)" % [all[all.size() / 2], all[-1], all.size()])
	a.Gore.at_once = true
	p.god = false
	clear(a)
	# The player is about to land on the floor.
	var hurry = a.mason.ask(6, {high = 60.0, soon = 0.05})
	OS.delay_msec(80)
	await process_frame
	await process_frame
	check(hurry.solid, "when the floor has to be there, the floor is there")
	hurry.root.free()
	# Thrown away half built, in whatever state.
	for k in 12:
		var half = a.mason.ask(2 + k % 5, {high = 60.0} if k % 2 else {ready = true})
		for i in k:
			await process_frame
		if k % 3:
			a.mason.clear_away(half.root)
		else:
			half.root.free()
	await frames(120)
	check(a.mason.rubble.is_empty() and a.mason.sites.is_empty(), "half a floor can go as well (%d, %d left)" % [a.mason.rubble.size(), a.mason.sites.size()])
	# The next one is ready before you've cleared this one, and comes down when you have.
	a.go_to_floor(3)
	a.timer = INF
	a.to_spawn = 0
	await frames(140)
	clear(a)
	check(a.next == null and a.mason.sites.any(func(s): return s.number == 4 and not s.wanted), "the next floor is being made ready while you fight")
	await frames(120)
	over_at_once(a)
	check(a.next and not a.next.visible, "the next floor doesn't hang there half built")
	await frames(8)
	check(a.next.visible and a.next.position.y > a.floor_y(4) + 10, "a moment later the floor is on the way down (%.0f m up)" % (a.next.position.y - a.floor_y(4)))
	await frames(100)
	check(absf(a.next.position.y - a.floor_y(4)) < 0.01, "and there")
	await frames(140)
	check(a.mason.sites.any(func(s): return s.number == 4 and s.way == a.Floors.other_way(1, 4)), "the other one you could take is ready too")
	# You change your mind, again and again, and quickly.
	var other: Dictionary = a.Floors.other_way(1, 4)
	for i in 5:
		a.choose_way(other if i % 2 == 0 else {})
		await frames([3, 40, 1, 0, 0][i])
	await frames(130)
	check(a.Floors.picked[4] == other and Mason.site_of(a.next).way == other and absf(a.next.position.y - a.floor_y(4)) < 0.01, "you get the last one you chose")
	check(a.Floors.generate(1, 4) == Mason.site_of(a.next).plan, "with the map of the chosen floor")
	# With friends the player goes when the friends go, however far the player's floor has come.
	a.enter_next()
	await frames(2)
	a.timer = INF
	a.to_spawn = 0
	clear(a)
	a.mason.forget()
	a.floor_cleared()
	a.enter_next()
	var s: Dictionary = a.stairs_of(4)
	stand_at(a, p, a.cell_center(s.cells.position.x, s.cells.position.y - 1 if s.up < 0 else s.cells.end.y) + Vector3.UP * (a.floor_y(5) + 0.1))
	await frames(30)
	check(a.wave == 5 and p.is_on_floor() and absf(p.position.y - a.floor_y(5)) < 0.1 and a.level.visible, "going up the moment the floor is cleared: the next floor is there (%.2f)" % (p.position.y - a.floor_y(5)))
	# And the whole game ends in the middle of the building.
	a.mason.ask(6, {high = 60.0})
	a.mason.ask(7, {ready = true})
	await frames(2)

# One entry for each body: which zombie the body is and what the zombie has lost.
func lost(e) -> Array:
	return [e.kind, e.look, range(e.pieces.size()).filter(func(i: int) -> bool: return e.pieces[i].has("gone"))]

func past(a, p) -> void:
	# Blood goes in small and comes out the same. Without a graphics chip nobody remembers where the real stains are.
	var stain := Transform3D(Basis.from_euler(Vector3(0.3, 1.2, 0.1)) * Basis.from_scale(Vector3(1.4, 1, 0.6)), Vector3(31.2, 1.5, -22.7))
	var from_note := StreamPeerBuffer.new()
	from_note.data_array = Memory.pack_blood([[1.0, stain, Color("6e0606")]])
	var out := Memory.place(from_note, 400)
	out = out.scaled_local(Vector3(from_note.get_u8() / 50.0, 1, from_note.get_u8() / 50.0))
	check(out.origin.distance_to(stain.origin) < 0.005 and out.basis.x.distance_to(stain.basis.x) < 0.02 and out.basis.z.distance_to(stain.basis.z) < 0.02 and Color.hex(from_note.get_u32()).is_equal_approx(Color("6e0606")), "a stain is 20 bytes, and comes back where the stain was (%s)" % out)
	await on_floor(a, 2)
	var home: Vector3 = p.position
	# A fight: who lay where, without what.
	var fighters := []
	var spots := []
	for c: Vector2i in a.map:
		if a.map[c] == "." and Vector2(c - a.cell_of(home)).length() > 2 and range(9).all(func(k: int) -> bool: return a.map.get(c + Vector2i(k % 3 - 1, k / 3 - 1), " ") in ".S"):
			spots.append(c)
	for i in 6:
		var c: Vector2i = spots[i * spots.size() / 6]
		var e = dummy(a, a.cell_center(c.x, c.y) + Vector3.UP * a.floor_y(2), ["walker", "runner", "spitter", "brute", "host", "walker"][i])
		fighters.append(e)
		if i in [0, 2]:
			e.sever([3, 0, 4][i], Vector3.UP * 2)
		e.wound(0, e.pieces[0].mesh.to_global(Vector3(0.1, 0.1, -0.1)), 60)
		e.show_wound(0, Vector3(0.1, 0.1, -0.1), 60, p.position)
		e.brood = null if not e.brood else e.brood
		e.crawling = false
		e.kick = Vector3.UP # no last moments
		a.slay(e)
		if i == 5:
			await frames(2)
			e.slice(Plane(Vector3.UP, e.pieces[0].mesh.global_position), Vector3.RIGHT)
		a.spray(e.position + Vector3.UP, Vector3.DOWN, 3)
	for l in get_nodes_in_group("enemies"): # what got out of the host
		l.free()
	await frames(200)
	# What's broken.
	var crate: Vector2i = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "c")[0]
	a.smash(crate, Vector3.RIGHT)
	var s = a.shell
	s.break_pane(2, Vector3.RIGHT)
	s.break_door(s.doors.keys()[0], Vector3.RIGHT)
	s.open_door(s.doors.keys()[1], s.doors[s.doors.keys()[1]].along, 2.0)
	var panel: Vector2i = s.covered.keys().filter(func(c: Vector2i) -> bool: return s.plan[c] == ".")[9]
	s.drop(panel, Vector3.DOWN)
	for k in get_nodes_in_group("pickups"):
		if a.level.is_ancestor_of(k):
			k.queue_free()
	fighters[1].left = 0.01 # and one body has already sunk into the floor when the player leaves
	await frames(100)
	check(not is_instance_valid(fighters[1]) and a.memory.gone.size() == 1, "who has rotted away is remembered (%d)" % a.memory.gone.size())
	var lay := {}
	for e in fighters:
		if is_instance_valid(e):
			lay[e.tag] = [lost(e), e.pieces.map(func(q: Dictionary) -> Variant: return q.mesh.global_transform if not q.has("gone") else null), e.pieces.map(func(q: Dictionary) -> Variant: return q.get("cells"))]
	var broken: Array = s.broken()
	var was: Dictionary = a.map.duplicate()
	# Up the stairs.
	a.floor_cleared()
	await frames(150)
	var left: int = a.yard.coffins.size() - 1
	a.yard.coffin_taken(a.yard.coffins[1]) # the others sink
	await frames(30)
	for e in fighters: # where the bodies lie by now
		if is_instance_valid(e):
			lay[e.tag][1] = e.pieces.map(func(q: Dictionary) -> Variant: return q.mesh.global_transform if not q.has("gone") else null)
	var soaked: int = a.pools.fell.size()
	a.enter_next()
	check(soaked > 20 and a.pools.fell.is_empty(), "the floor has soaked up the blood of the fight (%d stains), and the next floor is clean" % soaked)
	a.timer = INF
	a.to_spawn = 0
	a.Gore.catch_up()
	var bytes: int = a.memory.notes[2].size()
	check(bytes > 1000 and bytes < 9000, "floor 2 is a note of %d bytes" % bytes)
	await frames(150)
	check(a.wave == 3 and get_nodes_in_group("shops").all(func(x): return a.level.is_ancestor_of(x)), "you're on floor 3")
	# And there floor 2 is again, under the player, while enemies fight up here.
	stand_at(a, p, a.by_stairs(4, 5) + Vector3.UP * a.floor_y(3))
	for i in 6:
		dummy(a, p.position + Vector3(i % 3 - 1.0, 0, 3), "walker")
	var site = a.mason.ask(2, {remembered = true, dark = true})
	var took := 0
	while not whole(site) and took < 3000:
		took += 1
		await process_frame
	check(whole(site) and took > 5 and absf(site.root.position.y - a.floor_y(2)) < 0.01 and a.wave == 3, "floor 2 comes back under the player in %d frames" % took)
	check(site.map == was and site.map[crate] == ".", "the same map, and the crate is still broken")
	var shell: Node3D = site.root.get_node("shell")
	check(shell.broken() == broken and broken.all(func(all: Array) -> bool: return not all.is_empty() or all == broken[4]), "the same window, panel and doors are gone (%s)" % [broken.map(func(all: Array) -> int: return all.size())])
	var over: Vector3 = a.cell_center(panel.x, panel.y) + Vector3.UP * (a.floor_y(2) + 3)
	await physics_frame
	check(a.ray(over, over + Vector3.UP * 1.4, a.ROOF).is_empty(), "you can see up through the hole in the ceiling")
	check(site.dead.size() == 6, "and there the bodies lie (%s)" % [site.dead.map(func(e) -> String: return e.kind)])
	var far := 0.0
	var turned := 0.0
	for e in site.dead:
		if e.tag not in lay:
			check(e.kind == "runner", "also the one that had sunk into the floor")
			continue
		var of: Array = lay[e.tag]
		check(lost(e) == of[0], "%s, the same one, without %s" % [e.kind, of[0][2]])
		for i in e.pieces.size():
			if of[1][i] != null:
				far = maxf(far, e.pieces[i].mesh.global_position.distance_to(of[1][i].origin))
				turned = maxf(turned, e.pieces[i].mesh.global_basis.orthonormalized().get_rotation_quaternion().angle_to(of[1][i].basis.orthonormalized().get_rotation_quaternion()))
				if of[2][i] != null and of[2][i] != e.pieces[i].solid:
					check(e.pieces[i].cells == of[2][i], "with the same hole in the piece")
	check(far < 0.02 and turned < 0.05, "exactly as the bodies lay (%.3f m and %.2f off at most)" % [far, turned])
	check(get_nodes_in_group("bodies").all(func(e) -> bool: return e not in site.dead) and get_nodes_in_group("enemies").size() == 6, "but nobody up here has anything to do with the bodies")
	var twice: Array = get_nodes_in_group("bodies").filter(func(e) -> bool: return e.position.y < a.floor_y(3) - 2)
	check(twice.is_empty(), "and none of the bodies lies there twice (%d)" % twice.size())
	check(site.coffins.size() == left and left == 2 and site.coffins.all(func(c): return not c.is_in_group("shops")), "the coffins the player didn't take stand there, and the player can't have the coffins now (%d)" % site.coffins.size())
	check(not get_nodes_in_group("pickups").any(func(k): return site.root.is_ancestor_of(k)) and not get_nodes_in_group("shops").any(func(k): return site.root.is_ancestor_of(k)), "no medkit, because the player took the medkit, and nothing for sale")
	var burning: int = shell.lamps.filter(func(l: Dictionary) -> bool: return l.light.light_energy > 0).size()
	check(burning == 0 and site.root.get_children().any(func(c): return c is Memory.LastLamp), "the floor's lamps are out, but for one lamp that won't die")
	for i in 60:
		await physics_frame
	check(a.alive >= 0 and site.dead.all(func(e): return e.parts[0].freeze), "the bodies stay as the bodies are")
	# Down there.
	clear(a)
	check(site.blood.size() > 20, "the floor remembers the blood (%d stains)" % site.blood.size())
	var old_blood: int = site.blood.size()
	var up: Node3D = a.come_to(site)
	check(a.pools.fell.size() == old_blood and site.blood.is_empty(), "and the blood is there again when the player arrives (%d)" % a.pools.fell.size())
	check(a.wave == 2 and a.level == site.root and a.map == was and a.shell == shell and not a.grid.is_point_solid(crate) and up != a.level, "now the player is on floor 2, and zombies can walk where the crate was")
	a.mason.clear_away(up)
	stand_at(a, p, home)
	await frames(60)
	check(site.dead.all(func(e): return e.is_in_group("bodies") and not e.parts[0].freeze and e.parts[0].linear_velocity.length() < 0.5 and e.health <= 0), "the dead are bodies like any other, and lie still")
	var one = site.dead.filter(func(e): return e.kind == "spitter")[0]
	var from: Vector3 = one.parts[0].position
	one.shove(Vector3.UP * 5)
	await frames(10)
	check(one.parts[0].position.distance_to(from) > 0.4, "the player can throw the bodies about (%.2f m)" % one.parts[0].position.distance_to(from))
	await frames(16 * 60)
	check(site.dead.all(func(e): return is_instance_valid(e) and e.is_in_group("bodies")), "and the bodies don't rot away")
	# The dead hear the player.
	a.alive = 0
	a.timer = INF
	p.god = true
	var can: int = site.dead.filter(func(e): return e.can_rise()).size()
	a.memory.stir(site, 0.2)
	await frames(60)
	check(can >= 4 and a.vigil.left() == can and a.vigil.busy(), "the display counts the dead that will get up, before the dead do (%d)" % a.vigil.left())
	var risen := []
	for i in 60 * 40:
		await physics_frame
		for e in get_nodes_in_group("enemies"):
			if e not in risen:
				risen.append(e)
		if risen.size() == can:
			break
	await frames(100)
	check(risen.size() == can and a.alive == can and not a.vigil.busy(), "the dead get up again (%d of %d, %d alive)" % [risen.size(), can, a.alive])
	check(risen.any(func(e): return e.kind == "walker" and e.pieces[3].has("gone")) and risen.any(func(e): return e.kind == "spitter" and e.crawling), "still without what you took, and the one without a leg crawls")
	check(risen.all(func(e): return e.position.y > a.floor_y(2) - 0.3 and e.health > 0), "and stand on the floor (%s)" % [risen.map(func(e): return [e.kind, e.position.y - a.floor_y(2), e.health, e.parts.size(), e.getting_up])])
	var money: int = a.score
	a.slay_all()
	await frames(5)
	check(a.score - money <= can * 10 and a.yard.market.is_empty() and a.yard.coffins.is_empty(), "the dead pay next to nothing, and there's nothing to be had (%d)" % (a.score - money))
	check(a.next != null, "when the zombies are dead again, the next floor comes")
	check(Mason.site_of(a.next).note.get("number", 0) == 3, "and that one remembers you too")
	await frames(200)
	var well: Rect2 = a.stairwell(2)
	var under := Vector3(well.get_center().x, a.floor_y(3) - 1, well.get_center().y)
	check(a.ray(under, under + Vector3.UP * 2, a.WORLD).is_empty(), "with the hole you came up through")
	a.enter_next()
	await frames(5)
	check(a.wave == 3, "so you can climb back")
	a.Gore.catch_up()
	check(a.memory.note(2).coffins.size() in [1, 2] and a.memory.note(2).dead.size() >= 5, "and what you left down there is remembered a second time (%d coffins, %d dead)" % [a.memory.note(2).coffins.size(), a.memory.note(2).dead.size()])
	# A roof that a boss tore up.
	await on_floor(a, 5)
	var Wreck = load("res://game/wreck.gd")
	var hole: Vector2i = a.map.keys().filter(func(c: Vector2i) -> bool: return Wreck.can_tear(a, c))[4]
	var down: Vector3 = a.cell_center(hole.x, hole.y) + a.level.position
	Wreck.hole(a, down).queue_free()
	var edge: Node = a.level.get_node("solid1").get_children().filter(func(k): return absf(k.shape.size.y - a.PARAPET_H - a.SLAB_H) < 0.01 and k.shape.size.x > 6)[0]
	Wreck.gap(a, edge.position + a.level.position, 3.0, false)
	Wreck.pit(a, down + Vector3(8, 0, 0), 2.0)
	was = a.map.duplicate()
	var things := solids(a.level)
	a.memory.leave()
	a.go_to_floor(6)
	a.timer = INF
	a.to_spawn = 0
	clear(a)
	site = a.mason.ask(5, {remembered = true})
	site.finish()
	await physics_frame
	check(site.map == was and site.map[hole] == " " and a.ray(down + Vector3.UP, down + Vector3.DOWN, a.WORLD).is_empty(), "the hole a boss made is still there")
	check(site.root.get_meta("wrecks").size() == 3 and a.level.get_meta("wrecks", []).is_empty() and a.wave == 6, "and so is the rest, on that floor and not on this one")
	var again := solids(site.root)
	check(things == again, "just as solid (%d and %d things) %s and %s" % [things.size(), again.size(), things.filter(func(t: String) -> bool: return t not in again), again.filter(func(t: String) -> bool: return t not in things)])
	a.mason.clear_away(site.root)
	# After a KABOOM there's no roof at all.
	await on_floor(a, 2)
	for c: Vector2i in a.shell.covered.keys():
		a.shell.take_off(c)
	a.memory.leave()
	site = a.mason.ask(2, {remembered = true, dark = true, high = 100.0})
	site.finish()
	check(site.root.get_node("shell").covered.is_empty() and a.memory.notes[2].size() < 9000, "a floor without a roof comes back without a roof (%d bytes)" % a.memory.notes[2].size())
	site.root.free()
	# The player climbs back up there: nothing of the ceiling lies in the open hole over the stairs, or the pieces would hang in the air (the user, 2026-12-31).
	site = a.mason.ask(2, {remembered = true, open = true, high = 100.0})
	site.finish()
	var open_hole: Rect2 = a.stairwell(1)
	var lies: Array = site.root.get_meta("litter").values().reduce(func(all: Array, some: Array) -> Array: return all + some, [])
	check(lies.size() > 100 and not lies.any(func(b: Array) -> bool: return open_hole.has_point(Vector2(b[0].origin.x, b[0].origin.z))), "of %d pieces on the floor none lies over the hole of the stairs" % lies.size())
	site.root.free()
	# Only so many.
	for n in range(1, Memory.MOST + 4):
		a.wave = n
		a.level.remove_meta("noted")
		a.memory.leave()
	check(a.memory.notes.size() == Memory.MOST and Memory.MOST + 3 in a.memory.notes and 3 not in a.memory.notes, "the tower only remembers the last %d" % a.memory.notes.size())
	check(a.memory.note(3).is_empty() and a.memory.note(99).is_empty(), "and nothing of floors you've never seen")
	site = a.mason.ask(3, {remembered = true, dark = true, high = 100.0})
	site.finish()
	check(whole(site) and site.dead.is_empty(), "which can be built all the same")
	a.wave = 6
	# The console: straight back.
	a.go_to_floor(2)
	a.timer = INF
	a.hud.console.run("floor 4")
	await frames(5)
	a.hud.console.run("back 2")
	await frames(30)
	check(a.wave == 2 and absf(p.position.y - a.floor_y(2)) < 0.3 and a.level.visible and a.gloom > 0.3, "\"back 2\" in the console")
	await frames(60)

# Leaves a floor with bodies of `kinds` lying there, and two coffins the player turned down, and comes back to the floor in the dark.
func leaves(a, p, n: int, kinds: Array, gone := {}) -> Node:
	await on_floor(a, n)
	var free := []
	var stairs := Vector2(a.stairs_foot().x, a.stairs_foot().z)
	for c: Vector2i in a.map:
		if a.map[c] == "." and range(9).all(func(k: int) -> bool: return a.map.get(c + Vector2i(k % 3 - 1, k / 3 - 1), " ") in ".S") and Vector2(a.cell_center(c.x, c.y).x, a.cell_center(c.x, c.y).z).distance_to(stairs) > 9:
			free.append(c)
	for i in kinds.size():
		var c: Vector2i = free[i * free.size() / kinds.size()]
		var e = dummy(a, a.cell_center(c.x, c.y) + Vector3.UP * a.floor_y(n), kinds[i])
		e.crawling = false
		if i in gone:
			e.sever(gone[i], Vector3.UP * 2)
		e.kick = Vector3.UP
		a.slay(e)
	await frames(150)
	for l in get_nodes_in_group("enemies"):
		l.free()
	for i in 2:
		a.memory.turned_down.append([a.Shop.PERKS.keys()[i], a.by_stairs((i * 2 - 1) * 2.6, 4.9), 0.0 if a.stairs_of(n).up > 0 else PI])
	a.go_to_floor(n + 1)
	a.timer = INF
	a.to_spawn = 0
	clear(a)
	var site = a.mason.ask(n, {remembered = true, dark = true})
	while not whole(site):
		await process_frame
	a.mason.clear_away(a.come_to(site))
	stand_at(a, p, a.by_stairs(0, 7) + Vector3.UP * (a.floor_y(n) + 0.05))
	p.god = true
	a.alive = 0
	a.timer = INF
	return site

# In seconds, how long until this has happened.
func waits(most: float, what: Callable) -> float:
	for i in int(most * 60):
		if what.call():
			return i / 60.0
		await physics_frame
	return INF

func dark(a, p) -> void:
	# One after another, and the player shoots each zombie as soon as the zombie stands. The fight isn't over until the last zombie is down.
	var site = await leaves(a, p, 3, ["walker", "walker", "walker", "runner", "walker", "spitter", "walker", "walker"], {2: 3})
	check(site.dead.size() == 8 and site.boxed != null and not site.boxed.visible and site.box in site.coffins, "one of the eight lies in a coffin")
	check(site.coffins.all(func(c): return c.boards and not c.is_in_group("shops") and c.lid.rotation.y == 0), "which is nailed shut")
	check(site.coffins.all(func(c): return a.grid.is_point_solid(a.cell_of(c.position))), "and walkers go around both")
	a.memory.stir(site, 0.5)
	var early := 0
	var up := {}
	var eyes := {}
	var least := INF
	for i in 60 * 60:
		await physics_frame
		for w in a.vigil.awake:
			if w.e not in eyes:
				eyes[w.e] = i
		for e in get_nodes_in_group("enemies"):
			if e not in up:
				up[e] = i
				if e in eyes:
					least = minf(least, (i - eyes[e]) / 60.0)
			elif i - up[e] == 30:
				a.slay(e)
		if a.next:
			early += int(up.size() < 8)
			break
	check(up.size() == 8 and early == 0 and a.next != null, "shot half a second after each has moved, the fight is over when all eight are down (%d)" % up.size())
	check(least > 2.6, "and between the zombies' eyes and feet were at least %.1f seconds" % least)
	check(site.box.gaping and not site.box.lid.visible, "one zombie out of the coffin")
	await frames(60)
	check(a.yard.market.is_empty() and a.yard.coffins.is_empty() and get_nodes_in_group("shops").all(func(s): return not a.level.is_ancestor_of(s)), "there are only the stairs, nothing to buy and no coffins")
	await frames(120)
	a.enter_next()
	a.timer = INF
	a.to_spawn = 0
	check(a.memory.note(3).coffins.size() == 1, "the coffin the zombie broke stays gone")
	# Straight down again, a second after you came up.
	await frames(30)
	var again = a.mason.ask(3, {remembered = true, dark = true})
	again.finish()
	a.mason.clear_away(a.come_to(again))
	await frames(200)
	var floors: Array = a.game.get_children().filter(func(n): return n is Node3D and n.has_node("site") and n.visible)
	check(floors == [again.root] and a.mason.rubble.is_empty(), "there's one floor 3 and nothing else (%d)" % floors.size())
	# A body that lies there goes with the floor, a piece at a time, and may not move meanwhile: half of the body is gone already.
	var gone = a.mason.ask(2, {remembered = true, dark = true}) if a.memory.note(2) else a.mason.ask(3, {remembered = true, dark = true})
	gone.finish()
	for i in 200:
		if gone.dead.size() > 2:
			break
		await process_frame
	var lay: Array = gone.dead.duplicate()
	a.mason.clear_away(gone.root)
	check(lay.size() > 2 and lay.all(func(e): return not e.can_process()), "a body on a floor that goes doesn't move any more (%d)" % lay.size())
	a.later.append([lay[0].get_instance_id(), "blow_apart", [0.5]])
	await frames(120)
	check(lay.all(func(e): return not is_instance_valid(e)) and a.mason.rubble.is_empty(), "and is gone with the floor")
	# The player leaves while two zombies are on the feet, and clears the next floor.
	a.alive = 0
	a.memory.stir(again, 0.2)
	await waits(20, func(): return a.alive >= 2)
	check(a.alive >= 2, "two are up")
	a.lower_next()
	a.builder.build_stairs()
	await frames(140)
	a.enter_next()
	a.timer = 0.0
	a.to_spawn = 0
	a.wake(0)
	await waits(12, func(): return a.alive == 0 and a.next != null)
	check(a.next != null, "a zombie left behind down there doesn't keep the next floor from being cleared (%d alive)" % a.alive)
	# Quick: nobody has come yet when you land.
	await on_floor(a, 4)
	a.mason.forget()
	var fast = a.mason.ask(3, {remembered = true, dark = true})
	a.mason.clear_away(a.come_to(fast))
	stand_at(a, p, a.by_stairs(0, 7) + Vector3.UP * (a.floor_y(3) + 0.05))
	p.god = true
	a.alive = 0
	var there: int = fast.dead.size()
	a.memory.stir(fast, 0.1)
	await waits(20, func(): return a.alive >= 1)
	check(there == 0 and a.alive >= 1 and not a.next, "the player lands before the dead are there, and the dead get up all the same")
	# While the zombies' eyes are on and the zombies still lie there, the player can shoot the heads off.
	site = await leaves(a, p, 2, ["walker", "walker", "walker", "walker", "walker"])
	a.memory.stir(site, 0.2)
	await waits(10, func(): return not a.vigil.awake.is_empty())
	var one = a.vigil.awake[0].e
	var left: int = a.vigil.left()
	a.player.flash_time = 0.0
	one.sever(1, Vector3.UP)
	await frames(3)
	check(a.vigil.left() == left - 1 and one.raised and not one.can_rise(), "without the head the zombie stays down for good (%d left of %d)" % [a.vigil.left(), left])
	# Noise.
	var wait: float = a.vigil.next
	for i in 3:
		p.flash_time = 0.04
		await frames(6)
	check(wait - a.vigil.next > 1.5, "every shot wakes the next zombies sooner (%.1f s for three)" % (wait - a.vigil.next))
	# Nearer in the dark, never too near.
	a.vigil.lots = maxi(a.vigil.lots, 1)
	var far := {}
	for e in a.vigil.asleep:
		far[e] = e.parts[0].position
	for e in far:
		for w: Vector2i in a.Floors.WAYS:
			if range(1, 5).all(func(k: int) -> bool: return a.map.get(a.cell_of(far[e]) + w * k, " ") == "."):
				p.position = a.cell_center(a.cell_of(far[e]).x + w.x * 4, a.cell_of(far[e]).y + w.y * 4) + Vector3.UP * (a.floor_y(2) + 0.05)
	for i in 12:
		a.vigil.steal(2)
		await physics_frame
	var stole: Array = far.keys().filter(func(e): return e.parts and e.parts[0].position.distance_to(far[e]) > 1)
	check(stole.size() > 0 and stole.all(func(e): return e.position.distance_to(p.position) > 3.9 and absf(e.parts[0].position.y - far[e].y) < 0.4), "in the dark the dead come nearer, but not to the player's feet (%d of %d)" % [stole.size(), far.size()])
	# The last lamp.
	var lamp = get_nodes_in_group("last_lamps")[0]
	check(lamp.inside == a.shell and lamp.cell in a.shell.covered, "one lamp is left, and hangs from the ceiling")
	a.shell.drop(lamp.cell, Vector3.DOWN)
	await frames(5)
	check(lamp.dead and get_nodes_in_group("last_lamps").is_empty(), "with the lamp's bit of ceiling the lamp goes out")
	await frames(300)
	check(lamp.light_energy < 0.01, "for good (%.2f)" % lamp.light_energy)
	# And out in the open the player can shoot the lamp.
	site = await leaves(a, p, 3, ["walker", "walker", "walker"])
	lamp = get_nodes_in_group("last_lamps")[0]
	var glass: Vector3 = lamp.get_child(0).global_position
	p.camera.global_position = glass + Vector3(0, 0, 0)
	var shots := 0
	for way: Vector3 in [Vector3(3, 1, 0), Vector3(-3, 1, 0), Vector3(0, 1, 3), Vector3(0, 1, -3)]:
		var hit: Dictionary = a.ray(glass + way, glass - way, a.WORLD | a.ROOF)
		shots += int(not hit.is_empty() and hit.collider.has_meta("lamp"))
	check(shots >= 3, "a shot at the lamp hits the lamp (from %d sides)" % shots)
	a.explode(glass + Vector3.UP, 3.0)
	check(lamp.dead, "and an explosion takes the lamp as well")
	# Floor 4: the generators. Nobody walks into the generators, and there's a last cough in each.
	site = await leaves(a, p, 4, ["walker", "walker", "walker"])
	check(a.relic and not a.goal and a.relic.spots.all(func(s): return a.grid.is_point_solid(a.cell_of(s))), "walkers go around the generators")
	var engine: Vector3 = a.relic.to_global(a.relic.spots[0])
	var side: Vector3 = Vector3.ZERO
	for w: Vector2i in a.Floors.WAYS:
		if a.map.get(a.cell_of(engine) + w, " ") == ".":
			side = Vector3(w.x, 0, w.y)
	stand_at(a, p, engine + side * 1.4)
	p.god = true
	p.look_at(Vector3(engine.x, p.position.y, engine.z))
	await frames(3)
	check(a.relic.prompt() != "", "you can still pull the cord")
	for i in 3:
		a.relic.pull(0)
		await frames(20)
	check(a.relic.burns[0] > 0 and a.relic.lights[0].visible, "and there's light")
	await frames(60 * 8)
	check(a.relic.burns[0] <= 0 and not a.relic.lights[0].visible and a.relic.prompt() != "", "for some seconds, and then the player can pull again")
	var shocks: Array[float] = []
	for k in 2:
		for i in 3:
			a.relic.pull(0)
			await frames(20)
		shocks.append(a.shock.fields[0].lasts if a.shock.fields else 0.0)
		await frames(60 * 7)
	check(a.relic.spent[0] == 3 and shocks[0] > 1.5 and shocks[1] > 0.7 and shocks[1] < shocks[0] * 0.7 and not a.shock.visible, "what jumps out of the generator gets weaker each time (%s)" % [shocks])
	# Limbs of enemies whose bodies don't stay.
	await on_floor(a, 6)
	var mid: Vector3 = a.by_stairs(0, 8) + Vector3.UP * a.floor_y(6)
	for kind: String in ["floater", "boss", "hurler", "gargoyle", "brute"]:
		var e = dummy(a, mid, kind)
		if kind == "gargoyle":
			e.shed()
		for i: int in [3, 8, 11, 13]:
			if i < e.own and not e.pieces[i].has("gone"):
				e.sever(i, Vector3.UP)
		e.free()
	a.boss = null
	var flies := func() -> bool: return a.game.find_children("*", "RigidBody3D", true, false).any(func(g: RigidBody3D) -> bool: return g.has_meta("of_kind") and g.linear_velocity.length() > 0.3)
	await frames(30)
	for i in 40: # what still flies has no place on the floor yet, and one or two of the seven come down on something that goes
		if flies.call():
			await frames(10)
	a.memory.leave()
	a.go_to_floor(7)
	a.timer = INF
	a.to_spawn = 0
	clear(a)
	var limbs: int = a.memory.note(6).limbs.size()
	site = a.mason.ask(6, {remembered = true, dark = true, high = 90.0})
	site.finish()
	check(limbs >= 5 and whole(site), "the limbs of the bloated, a gargoyle and the bosses lie there again (%d)" % limbs)
	site.root.free()
	# The player climbs to a floor the player knows, and chooses the other floor. The dead of the known floor don't hang in the air.
	site = await leaves(a, p, 3, ["walker", "walker", "walker", "walker"])
	clear(a)
	a.memory.leave()
	a.go_to_floor(2)
	a.timer = INF
	a.to_spawn = 0
	clear(a)
	a.floor_cleared()
	await frames(150)
	var above = Mason.site_of(a.next)
	var hang: Array = above.dead.duplicate()
	check(hang.size() in [3, 4] and hang.all(func(e): return e.parts[0].position.y > a.floor_y(3) - 0.5), "the dead lie up there")
	a.choose_way(a.Floors.other_way(1, 3))
	await frames(150)
	check(hang.filter(func(e): return is_instance_valid(e) and e.position.y > a.floor_y(3) - 0.9).size() < 2, "and come down when the player sends the bodies' floor away, or fall past this floor, and at most one lies on the stairs (%s)" % [hang.map(func(e): return snappedf(e.position.y - a.floor_y(2), 0.1) if is_instance_valid(e) else "gone")])
	check(a.memory.note(3).dead.is_empty(), "so the bodies don't lie up there any more")
	await frames(60)
