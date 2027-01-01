extends "res://test/test_coop.gd"
# What players do to each other and to enemies with the hands. test/coop.sh starts the players: SUITES=grip scripts/test.sh

# F, F, F, F, as anybody does who sees a friend hang there.
var hammers := false

# Zombies thrown off the edge (debt.gd): both players know who's on the way back up and what's missing, both see one zombie let go, and when the zombies arrive
# each zombie hunts the player who threw that zombie.
func owed() -> void:
	await in_order([0, 1])
	await enter_room()
	a.timer = INF
	a.player.god = true
	var n := 6
	while a.Floors.shell(a.tower_seed, n) != "open" or a.Goals.of(a.tower_seed, n) or n % 5 == 0 or a.Floors.plan_of(a.tower_seed, n) == "crane":
		n += 1
	if who == 0:
		a.go_to_floor(n)
	check(await until(func() -> bool: return a.wave == n, 10), "both are on a floor in the open")
	a.timer = INF
	await wait(0.5)
	a.to_spawn = 1 # or the floor would be done when the first zombie falls
	var d = a.debt
	var edge := an_edge(a)
	a.player.position = edge[0] - edge[1] * 4 + edge[1].cross(Vector3.UP) * (who * 2.0 - 1)
	await wait(0.5)
	await all_at("there")
	# Four zombies go over: three that ONE threw, one that TWO threw. One more zombie doesn't survive the fall.
	for k in 4:
		if who == (1 if k == 3 else 0):
			var e := put("walker", edge[0] - edge[1] * (6 + k), who)
			var ours: int = who
			await until(func() -> bool: return a.coop.roll.values().filter(func(o) -> bool: return o.whose == ours).size() > 0, 3)
			e = a.coop.roll.values().filter(func(o) -> bool: return o.whose == ours)[0]
			if k < 2:
				e.sever([8, 10][k], Vector3.UP)
				e.lose([8, 10][k])
			await wait(0.4)
			e.position = edge[0] + edge[1] * 4 + Vector3.DOWN * 5.5
			e.rising = 0
			e.set_meta("lives", true)
		check(await until(func() -> bool: return d.climbing.size() + d.lying.size() == k + 1, 6), "both know that a zombie went over (%d)" % (k + 1))
		await all_at("over %d" % k)
	for r in d.lying.duplicate(): # whether one lives is chance, but the same chance for both
		r.lives = true
		d.lying.erase(r)
		d.note(r)
	var list: Array = d.climbing.map(func(r: Dictionary) -> Array: return [r.tag, r.gone, r.by, r.stuck, r.lives])
	list.sort()
	check(await agree("who", list), "both have the same list %s" % [list])
	check(list.map(func(l: Array) -> int: return l[2]).count(0) == 3 and list.any(func(l: Array) -> bool: return l[1] == 1 << 8), "with who threw each zombie, and what's missing")
	await until(func() -> bool: return get_nodes_in_group("bodies").all(func(e) -> bool: return e.position.y > a.floor_y(n) - 3), 20) # or the falling bodies would take some climbing zombies along
	await all_at("all down")
	# ONE looks down, and shoots a climbing zombie.
	if who == 0:
		a.player.position = edge[0]
		look_along(a.player, edge[1], 1.3)
		check(await until(func() -> bool: return a.player.ledge.over == 1, 10), "leans out")
		await wait(0.5)
		var one: Dictionary = d.climbing.filter(func(r: Dictionary) -> bool: return r.by == 1)[0]
		one.from_friend = true # and no other zombie falls along
		d.let_go(one, edge[1] * 2)
	check(await until(func() -> bool: return d.climbing.size() < 4, 20), "a climbing zombie lets go, for both")
	check(await until(func() -> bool: return d.homes.has(0) and absf(d.homes[0].at.distance_to(edge[0])) < 9, 3), "and both know where on the wall the zombies are")
	await until(func() -> bool: return d.climbing.all(func(r: Dictionary) -> bool: return r.state != "falls"), 12)
	await all_at("shot")
	list = d.climbing.map(func(r: Dictionary) -> int: return r.tag)
	list.sort()
	check(await agree("left", list) and list, "both have the same zombies left (%d)" % list.size())
	a.player.position = edge[0] - edge[1] * 5
	a.player.camera.rotation.x = 0
	var sorted: Array = d.climbing.duplicate()
	sorted.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.tag < y.tag)
	for r: Dictionary in sorted: # so there's one zombie for each player
		r.by = 0 if r != sorted[0] else 1
		r.wave = n - 2
	d.first = n - 2
	d.forecast()
	await all_at("due")
	var many_left: int = d.climbing.size()
	a.to_spawn = 0
	check(await until(func() -> bool: return d.phase == "hush" and d.still > 0.5, 12), "the floor goes quiet for both")
	check(await until(func() -> bool: return a.coop.roll.values().filter(func(e) -> bool: return e.came_back).size() == many_left, 16), "and the zombies come over the edge for both")
	var back: Array = a.coop.roll.values().filter(func(e) -> bool: return e.came_back)
	check(back.filter(func(e) -> bool: return e.whose == 1).size() == 1 and back.map(func(e) -> int: return a.coop.gone_of(e)).count(1 << 8) == 1, "one zombie after TWO, the rest after ONE")
	await wait(5)
	await same("the zombies are back")
	check(d.climbing.is_empty() and a.to_spawn == 0 and d.phase == "", "and nobody is left on the wall")
	# TWO leans out when the next zombies come, so the zombies come up right there, for ONE as well.
	for e in a.coop.roll.values():
		e.speed = 0.0
	if who == 1:
		a.player.position = edge[0]
		look_along(a.player, edge[1], 1.3)
		check(await until(func() -> bool: return a.player.ledge.over == 1, 10), "leans out, too")
	await all_at("out there")
	for k in 3:
		d.note({tag = 900 + k, kind = "walker", look = k, gone = 0, holes = {}, by = 1, wave = n - 2, lives = true, burnt = false, stuck = "", held = false}, true)
	check(await until(func() -> bool: return d.phase == "over", 25), "the floor goes quiet again")
	if who == 1:
		check(await until(func() -> bool: return a.player.ledge.over < 0.3, 4), "and a face throws you back in")
	check(await until(func() -> bool: return a.coop.roll.values().filter(func(e) -> bool: return e.came_back).size() == many_left + 3, 10), "the zombies are all there")
	var stood: Vector3 = edge[0]
	var beside: Array = a.coop.roll.values().filter(func(e) -> bool: return e.came_back and Vector2(e.position.x - stood.x, e.position.z - stood.z).length() < 6)
	check(beside.size() >= 2, "right beside TWO, as many as there's room for (%d)" % beside.size())
	await wait(4)
	await same("all the zombies")

func grip() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	if "drop_due" in a: # a KABOOM right where a zombie died would have everybody lying on the floor later
		a.drop_due = false
	p.position = Vector3(18, 0, 16 + who * 5)
	p.rotation.y = 0
	var tap := func(key: String) -> void:
		Input.action_press(key)
		await frames(2)
		Input.action_release(key)
	var mate := func(): return a.coop.mates.values()[0]
	var held := func() -> bool: return p.holds.has("throat")
	await all_at("begin")
	for k in 3: # zombies that had come before the other player was there
		for e in a.coop.roll.values():
			e.hurt(99999)
		await wait(0.5)
	await all_at("empty")
	for round in 3:
		var e = null
		if who == 0: # a zombie belongs to the player that the zombie is after, but a player may still grab a friend's zombie
			e = put("walker", p.position + Vector3(0, 0, -1.4), round % 2, 0.0)
			e.health = 100000
			e.max_health = 100000
		check(await until(func() -> bool: return a.coop.roll.size() == 1, 5), "there's one zombie")
		await all_at("there %d" % round)
		if who == 0:
			await wait(0.3)
			e.position = p.position + Vector3(0, 0, -1.4)
			await tap.call("use")
			check(await until(func() -> bool: return held.call() and p.limbs.out >= 1, 3) and a.coop.mine(e), "ONE has the zombie by the throat, whichever player the zombie was after")
			await wait(0.8)
			await all_at("held %d" % round)
		else:
			await all_at("held %d" % round)
			await wait(0.4)
			if not a.coop.roll:
				check(false, "TWO has lost the zombie, %d mates, floor %d" % [a.coop.mates.size(), a.wave])
				return
			e = a.coop.roll.values()[0]
			var fist: Node3D = mate.call().loose.get(2)
			var off: float = fist.global_position.distance_to(e.pieces[1].node.global_position) if fist and fist.visible else 9.0
			check(off < 0.28 and not mate.call().guns[0].get_child(-1).get_node("left").visible, "TWO sees the zombie in the fist of ONE (%.2f m from the neck), and only one hand on the gun" % off)
		await all_at("seen %d" % round)
		match round:
			0: # shot there
				if who == 1:
					e.hurt(999999, true)
				else:
					check(await until(func() -> bool: return not held.call(), 4), "TWO shoots the zombie, and the zombie is out of the hand of ONE")
			1: # taken away
				if who == 1:
					p.position = Vector3(e.position.x, 0, e.position.z - 1.2)
					p.rotation.y = PI
					await wait(0.3)
					await tap.call("use")
					check(await until(func() -> bool: return held.call() and a.coop.mine(e), 3), "TWO takes the zombie")
				else:
					check(await until(func() -> bool: return not held.call(), 5) and p.one.much < 1.01, "and ONE has the zombie no longer")
				await all_at("taken")
				await wait(1.0)
				check(held.call() == (who == 1) and a.coop.roll.size() == 1, "only one player holds the zombie (%s, %s)" % [p.holds.now(), a.coop.roll.values().map(func(z) -> String: return "%s of %d" % [z.kind, z.whose])])
				await all_at("only one holds the zombie")
				if who == 1:
					e.hurt(999999)
				p.position = Vector3(18, 0, 16 + who * 5)
				p.rotation.y = 0
			2: # kicked off
				if who == 0:
					await tap.call("melee")
					await wait(0.5)
					check(not held.call(), "ONE kicks the zombie off")
				else:
					var from: Vector3 = e.position
					check(await until(func() -> bool: return e.position.distance_to(from) > 2.5, 5), "and TWO sees the zombie fly")
				await all_at("kicked")
				if who == 0:
					e.hurt(999999)
		await until(func() -> bool: return a.coop.roll.is_empty(), 6)
		check(a.coop.roll.is_empty(), "the zombie is dead for both")
		await all_at("over %d" % round)
	# What's left in a hand
	var Club: GDScript = load("res://game/club.gd")
	var club: RefCounted
	for part: String in ["arm1", "head"]:
		if who == 0:
			club = Club.new(p, part, (4 * 4 + 2) * 8 + 4 + 1, p.camera.global_transform)
			await wait(0.8)
		await all_at("a club " + part)
		var m: Node3D = mate.call()
		var which: int = m.LOOSE.find(part.rstrip("1"))
		if who == 1:
			check(await until(func() -> bool: return m.loose.has(which) and m.loose[which].visible and m.loose[which].get_meta("code") == 149, 3), "TWO sees the %s in the hand of ONE" % part)
			var fist: Node3D = m.loose.get(2)
			check(fist and fist.visible and fist.global_position.distance_to(m.loose[which].global_position) < 0.4, "and the hand is on the limb")
		await all_at("seen " + part)
		if who == 0:
			club.code += 1
			club.dress(club.upper, part.rstrip("1"), club.code)
		else:
			check(await until(func() -> bool: return m.loose[which].get_meta("code") == 150, 3), "and that there's less of the limb now")
		await all_at("less " + part)
		if who == 0:
			p.holds.drop("club")
		else:
			check(await until(func() -> bool: return not m.loose[which].visible, 3), "and the limb is gone when ONE drops the limb")
		await all_at("gone " + part)
	# A brute's arm, that ONE shoots off and nails on
	var lying := func() -> Array: return get_nodes_in_group("arms").filter(func(b: Node) -> bool: return b.get_meta("arm").kind == "brute" and not b.is_queued_for_deletion())
	if who == 0:
		var big = put("brute", p.position + Vector3(0, 0, -7.0), 0, 0.0)
	check(await until(func() -> bool: return a.coop.roll.size() == 1, 5), "there's a brute")
	await all_at("a brute")
	if who == 0:
		await wait(0.3)
		var big = a.coop.roll.values()[0]
		big.sever(3, Vector3.UP * 2)
		big.lose(3)
	check(await until(func() -> bool: return lying.call().size() == 1, 5), "the brute's arm lies there for both")
	await all_at("the arm lies there")
	if who == 0:
		lying.call()[0].position = p.position + Vector3(0, 0.4, -1.2)
		await wait(0.2)
		var before := [lying.call().size(), p.holds.now(), p.fall.how, p.health]
		p.graft.takes(lying.call()[0])
		var began: String = p.graft.how
		check(await until(func() -> bool: return p.graft.how == "on", 6), "ONE nails the arm on (%s: %s, and %s, %s, %d)" % [before, began, p.holds.now(), p.fall.how, p.health])
		p.graft.wakes = 60
	else:
		check(await until(func() -> bool: return lying.call().is_empty() and mate.call().arm.has("upper"), 9), "and TWO can't have the arm any more")
	await all_at("the arm is on")
	await wait(0.6)
	if who == 1:
		var fist: Node3D = mate.call().loose.get(mate.call().LOOSE.find("graft lower"))
		check(fist != null and fist.visible and fist.get_child(0).mesh and fist.global_position.distance_to(mate.call().global_position + Vector3.UP) < 1.8, "TWO sees the arm on ONE")
	await all_at("seen on")
	if who == 0:
		for k in 3:
			p.graft.wear(Vector3.UP)
		await all_at("worn")
		await wait(0.5)
		p.graft.gone()
		a.coop.roll.values()[0].hurt(999999)
	else:
		var had: int = mate.call().arm.lower.cells.count(1) if mate.call().arm else 0
		await all_at("worn")
		check(await until(func() -> bool: return mate.call().arm.is_empty() or mate.call().arm.lower.cells.count(1) < had, 4), "with less of the arm after some blows")
		check(await until(func() -> bool: return mate.call().arm.is_empty(), 5), "and then the arm is gone")
	await all_at("no arm")
	# Shot at the shoulder: whatever is left up there, what falls is one arm, and the same one for both
	var same := 0
	var seen := []
	for round in 5:
		await until(func() -> bool: return a.coop.roll.is_empty(), 6)
		for b in get_nodes_in_group("arms"):
			b.remove_from_group("arms")
			b.queue_free()
		await all_at("nobody %d" % round)
		if who == 0:
			var e = put("runner", p.position + Vector3(0, 0, -7.0), 0, 0.0)
			e.health = 5000
			e.max_health = 5000
		await until(func() -> bool: return a.coop.roll.size() == 1, 5)
		var tag: int = a.coop.roll.keys()[0] if a.coop.roll else 0
		await all_at("a runner %d" % round)
		await wait(0.3)
		if who == 0:
			var e = a.coop.roll.values()[0]
			for k in 12:
				if e.pieces[8].has("gone"):
					break
				e.wound(3, Vector3(randf_range(-0.08, 0.08), e.pieces[3].size.y * randf_range(0.1, 0.4), randf_range(-0.08, 0.08)), 30)
				await wait(0.1)
		await wait(1.0)
		var all := get_nodes_in_group("arms").filter(func(b: Node) -> bool: return b.get_meta("arm").who == tag and b.get_meta("arm").i == 3)
		var fist: int = all[0].get_meta("arm").lower.cells.count(1) if all else -1
		if who == 0:
			for e in a.coop.roll.values():
				e.hurt(999999)
		same += int(all.size() == 1 and fist > 0)
		seen.append([all.size(), fist])
		await all_at("counted %d" % round)
	check(same >= 4, "an arm shot off at the shoulder lies there whole for both (%d of 5) %s" % [same, seen])
	# One that comes off you lies there for the other one too
	if who == 0:
		p.graft.puts_on_at_once("brute")
		await all_at("on again")
		await wait(0.4)
		p.graft.falls_off(Vector3.UP * 2)
		p.graft2.puts_on_at_once("brute")
		p.graft.puts_on_at_once("brute")
		p.graft2.tells()
	else:
		await all_at("on again")
	check(await until(func() -> bool: return lying.call().size() == 1, 5), "one that ONE tears off lies there for both")
	if who == 1:
		check(await until(func() -> bool: return mate.call().loose.has(mate.call().LOOSE.find("graft lower right")) and mate.call().loose[mate.call().LOOSE.find("graft lower right")].get_child_count() > 0, 5), "TWO sees a second brute's arm on ONE, on the right")
	await all_at("two arms")
	if who == 0:
		p.graft2.gone()
		p.graft.gone()
	await all_at("torn off")

func hammer(tap: Callable) -> void:
	while hammers:
		await tap.call("use")
		await wait(0.12)

# ONE hangs from the edge, and TWO sees that, takes ONE by the wrist, pulls ONE up, or lets go.
func hangs() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	p.position = Vector3(18, 0, 20 + who)
	var mate := func(): return a.coop.mates.values()[0]
	var tap := func(key: String) -> void:
		Input.action_press(key)
		await frames(3)
		Input.action_release(key)
	var there: Array = p.edge.nearest()
	await wait(0.5)
	await all_at("begin")
	# Down with friends, a zombie still drags the player: first a friend has to get the zombie off the player.
	if who == 1:
		p.position = Vector3(26, 0, 20)
	await wait(0.5)
	if who == 0:
		a.spawn_enemy("walker")
		var e = a.coop.roll.values()[0]
		e.rising = 0.0
		e.position = p.position + Vector3(0, 0.05, -1.4)
		await wait(0.4)
		p.god = false
		p.health = 5
		p.safe = -1
		p.hurt(50, e.position)
		check(p.down and p.last.how == "drags", "ONE lies on the floor")
		check(await until(func() -> bool: return p.last.lead() != null, 6), "and a zombie has ONE by the ankle")
		var at: Vector3 = p.position
		check(await until(func() -> bool: return p.last.lead() == null, 20) and p.position.distance_to(at) > 0.3, "a zombie drags ONE, until TWO has shot the zombie (%.1f m)" % p.position.distance_to(at))
		check(await until(func() -> bool: return not p.down, 15) and p.last.how == "" and p.health == 40, "TWO gets ONE up")
		p.fall.how = ""
		p.god = true
	else:
		check(await until(func() -> bool: return mate.call().down, 12), "TWO sees ONE go down")
		var from: Vector3 = mate.call().global_position
		check(await until(func() -> bool: return mate.call().global_position.distance_to(from) > 0.8, 12), "and being dragged off")
		p.position = mate.call().global_position + Vector3(0, 0.05, 1.2)
		await wait(0.5)
		check(a.coop.helping == 0 and a.coop.words() and "DRAGGED" in a.coop.words()[0], "standing beside ONE doesn't help as long as the zombie has ONE, and TWO is told so (%.1f, %s)" % [a.coop.helping, a.coop.words()])
		for e in a.coop.roll.values():
			e.hurt(9999)
		await until(func() -> bool:
			p.position = mate.call().global_position + Vector3(0, 0.05, 1.2)
			return not mate.call().down, 15)
	await all_at("dragged")
	for round in 3:
		if who == 0:
			p.position = there[0]
			await wait(0.3)
			p.edge.grip = 1.0
			p.edge.goes(there[1], "blow")
			await wait(1.4)
			check(p.edge.hangs(), "ONE hangs there")
		else:
			p.position = there[0] - there[1].off * 1.0 + there[1].off.cross(Vector3.UP) * 0.2
			p.rotation.y = atan2(-there[1].off.x, -there[1].off.z)
			check(await until(func() -> bool: return mate.call().hanging, 5), "TWO knows")
			await wait(1.2)
			var m = mate.call()
			var head: Vector3 = m.parts[-1].global_position
			var out: float = (head - there[1].foot).dot(there[1].off)
			check(out > 0.4 and head.y < there[1].foot.y + there[1].high + 0.3 and m.parts[3].global_position.y < head.y - 0.7, "TWO sees ONE hanging outside the wall (%.2f m out)" % out)
			check("wrist" in p.grabs.tag(), "and what F does: %s" % p.grabs.tag())
		await all_at("hangs %d" % round)
		match round:
			0: # up you come
				if who == 1:
					await tap.call("use")
					check(await until(func() -> bool: return p.edge.helping != null, 2), "TWO takes the wrist of ONE")
					hammers = true
					hammer(tap)
					var off := 9.0
					for k in 90:
						await physics_frame
						off = minf(off, p.limbs.palm.global_position.distance_to(p.edge.helping.from_friend()) if p.edge.helping else 9.0)
						if off < 0.2:
							break
					check(off < 0.25 and p.holds.one_hand() and p.holds.can_you(p.holds.SHOOT), "and really has the wrist, with the other hand free (%.2f m)" % off)
					check(await until(func() -> bool: return p.edge.helping == null or p.edge.helping.gone >= 0, 5) and p.edge.helping == null and not mate.call().hanging, "until ONE is up, however much TWO hammers F")
					hammers = false
					check("wrist_lock" in a.heard and "friend_heave" in a.heard, "the grip closes and TWO strains to lift ONE")
				else:
					check(await until(func() -> bool: return p.edge.by >= 0, 5), "ONE feels the hand")
					check(await until(func() -> bool: return p.edge.how == "", 4) and p.is_on_floor(), "and is on the roof again")
			1: # or down you go
				if who == 1:
					await tap.call("use")
					await wait(0.3)
					Input.action_press("use")
					await wait(0.6)
					check(p.edge.helping != null and p.edge.helping.gone < 0 and p.limbs.grips, "TWO still has ONE while F is only down for a moment")
					check(await until(func() -> bool: return p.edge.helping == null or p.edge.helping.gone >= 0, 1.2) and p.edge.helping != null and not p.limbs.grips, "keep F down, and TWO opens that hand")
					Input.action_release("use")
					check("grip_opens" in a.heard and "wrist_gone" in a.heard and a.heard.grip_opens < a.heard.wrist_gone, "TWO hears the warning before releasing ONE")
					var high: float = mate.call().parts[-1].global_position.y
					await wait(1.0)
					check(mate.call().parts[-1].global_position.y < high - 2 and p.camera.rotation.x < -0.5, "and looks after ONE, on the way down (%.1f m, %.2f, %s)" % [high - mate.call().parts[-1].global_position.y, p.camera.rotation.x, p.edge.helping])
					check(await until(func() -> bool: return p.edge.helping == null, 2), "and gets up again")
					check(await until(func() -> bool: return mate.call().parts[-1].global_position.y < there[1].foot.y - 3, 5) and get_nodes_in_group("cradles").size() == 1, "and sees ONE hanging from what's left of a cradle, far below")
					await wait(0.8)
					var m2 = mate.call()
					var said := "%s, %s, %s from you, before you %.1f" % [p.grabs.tag(), m2.hanging, (m2.global_position - p.global_position).snappedf(0.1), (m2.global_position - p.global_position).dot(-p.basis.z)]
					hammers = true
					hammer(tap)
					check(await until(func() -> bool: return p.edge.helping != null, 2) and p.limbs.palm.global_position.y > there[1].foot.y - 1, "TWO has the rope (%s, hand %.1f)" % [said, p.limbs.palm.global_position.y - there[1].foot.y])
					check(await until(func() -> bool: return p.edge.helping == null or p.edge.helping.gone >= 0, 12) and p.edge.helping == null and not mate.call().hanging, "and hauls until ONE is up, hammering F all the while")
					hammers = false
				else:
					check(await until(func() -> bool: return p.last.sunk > 4, 5) and p.edge.hangs(), "ONE falls onto a cradle, and hangs from the cradle's rope")
					check(await until(func() -> bool: return p.last.pullers.size() == 1, 6), "a friend has the other end")
					check(await until(func() -> bool: return p.edge.how == "", 12) and a.is_roof(p.position) and p.last.sunk == 0, "and ONE is up")
					p.edge.grip = 1.0
					p.edge.goes(there[1], "blow") # and once more, with nobody there
					await wait(1.4)
					p.god = false
					p.health = 100
					p.edge.grip = 0.0
					check(await until(func() -> bool: return p.last.sunk > 4, 5), "down there again")
					p.edge.grip = 0.0
					check(await until(func() -> bool: return p.down, 6) and p.last.how == "" and not a.over and p.edge.how == "", "nobody comes, and you're down until the next floor, but nobody drags you")
					p.get_up(100)
					p.fall.how = ""
					p.god = true
			2: # torn away
				if who == 1:
					await tap.call("use")
					await wait(0.5)
					p.fall.how = ""
					p.holds.take("rope", RefCounted.new())
					p.holds.on.clear()
					check(p.edge.helping == null, "something tears TWO away")
				else:
					check(await until(func() -> bool: return p.edge.by >= 0, 5), "ONE is held")
					await until(func() -> bool: return p.edge.by < 0, 5)
					check(p.edge.hangs() and p.edge.grip > 0.2, "and has the stone in time")
					await wait(0.3)
					p.edge.ends()
					p.position = there[0] - there[1].off * 2
		await all_at("over %d" % round)
	# F while ONE is still on the way over: TWO's hand is there when ONE lands
	if who == 1:
		await until(func() -> bool: return not mate.call().hanging, 5)
	await all_at("again")
	if who == 0:
		p.position = there[0]
		p.edge.steady = 0.0
		p.edge.grip = 1.0
		await wait(0.6)
		p.edge.goes(there[1], "push")
		check(await until(func() -> bool: return p.edge.by >= 0, 4), "a friend has ONE as soon as ONE hangs there")
		check(await until(func() -> bool: return p.edge.how == "", 4) and p.is_on_floor(), "and pulls ONE up")
	else:
		p.position = there[0] - there[1].off * 1.0
		check(await until(func() -> bool: return mate.call().hanging, 6), "TWO sees ONE go over")
		var next := [0] # by the clock: a busy machine makes two physics steps for each picture, and may skip every step with a round number
		await until(func() -> bool: # again and again, as a player would, because ONE may still be out of reach
			if p.edge.helping == null and Time.get_ticks_msec() >= next[0]:
				next[0] = Time.get_ticks_msec() + 170
				p.position = there[0] - there[1].off * 1.0
				p.rotation.y = atan2(-there[1].off.x, -there[1].off.z) # what happened before leaves TWO turned any way, and F only takes what's in front
				tap.call("use")
			return p.edge.helping != null, 2)
		check(p.edge.helping != null and await until(func() -> bool: return p.edge.helping == null or p.edge.helping.sure, 2) and p.edge.helping != null, "and ONE knows about that hand (%s, ONE hangs: %s, %.1f m away, %s)" % ["a hand" if p.edge.helping else "no hand", mate.call().hanging, mate.call().global_position.distance_to(p.position), [p.holds.on.keys(), p.fall.how, p.edge.how, p.is_on_floor(), a.hud.signs.kind]])
		check(await until(func() -> bool: return p.edge.helping == null, 6), "until ONE is up again")
	await all_at("caught")
	# Nobody hunts you while you're in the menu
	if who == 0:
		p.god = false
		p.health = 100
		p.position = there[0]
		await wait(0.3)
		p.edge.goes(there[1], "blow")
		await wait(1.0)
		var e = put("walker", p.edge.inside(0.3) - there[1].off * 0.8, 0)
		await until(func() -> bool: return p.edge.above.any(func(w) -> bool: return w.mood == "looms"), 8)
		var grip: float = p.edge.grip
		var health: int = p.health
		a.hud.console.show()
		await wait(3)
		check(p.edge.hangs() and p.edge.grip > grip - 0.01 and p.health >= health and p.edge.above.is_empty(), "in the menu you hang there and nothing happens to you (%.2f, %.2f, %d, %d, %d)" % [grip, p.edge.grip, health, p.health, p.edge.above.size()])
		a.hud.console.hide()
		p.god = true
		p.edge.ends()
		e.hurt(9999)
	await all_at("menu")
	# Nobody left standing: everybody falls, and one window is enough for all of you.
	if who == 0:
		a.go_to_floor(2)
	check(await until(func() -> bool: return a.wave == 2, 8), "on the second floor")
	a.timer = INF
	await wait(1.0)
	await all_at("second")
	for e in a.coop.roll.values():
		e.hurt(9999)
	p.god = false
	a.to_spawn = 5
	p.last.lies_there()
	check(await until(func() -> bool: return p.last.together, 10) and p.last.how == "swept" and p.last.lies(), "nobody is left standing, and the zombies have both players")
	check(await until(func() -> bool: return p.last.how == "falls", 6) and not a.over and not p.down, "and fall")
	await wait(0.8)
	var other = mate.call()
	var apart: Vector3 = other.parts[-1].global_position - p.edge.eyes
	check(other.aloft == 2 and absf(apart.dot(p.last.along)) > 1.2 and apart.length() < 5, "side by side: near enough to see each other, and not inside each other %s" % [apart.snappedf(0.1)])
	if who == 0: # the other one only watches
		await wait(0.5)
		p.rotation.y = atan2(p.last.off.x, p.last.off.z)
		p.edge.turned = 1.0
		Input.action_press("forward")
		Input.action_press("use")
	check(await until(func() -> bool: return a.wave == 1 or a.over, 12) and not a.over, "one player gets in, and the other player too")
	Input.action_release("forward")
	Input.action_release("use")
	await wait(1.0)
	check(a.is_dark() and a.next == null and p.edge.how == "" and p.health > 0 and not p.last.together and a.is_roof(p.position), "one floor down, in the dark, both of you (%s, %d health)" % [p.edge.how, p.health])
	check(a.coop.mates.values()[0].global_position.distance_to(p.position) < 14, "together")
	await all_at("below")
	p.god = true
	await until(func() -> bool: return p.fall.how == "" and a.next and absf(a.next.position.y - 6) < 0.1 and a.steps.size() > 0 and a.steps[-1].visible, 26)
	check(a.next != null, "the stairs come down for both")
	var up: Rect2 = a.stairwell(1)
	p.position = Vector3(up.get_center().x + who - 0.5, 6.05, up.end.y + 1.4 if a.stairs_of(1).up > 0 else up.position.y - 1.4)
	check(await until(func() -> bool: return a.wave == 2, 12) and a.level.position.y > 5, "and up again")
	a.timer = INF
	a.to_spawn = 5
	await wait(1.5)
	check(a.coop.roll.values().all(func(e) -> bool: return e.position.y > 3), "with nobody from down there")
	for e in a.coop.roll.values():
		e.hurt(9999)
	await all_at("up again")
	there = p.edge.nearest()
	# A player who's gone leaves nobody hanging by the hand
	if who == 0:
		p.position = there[0]
		await wait(0.3)
		p.edge.goes(there[1], "blow")
		check(await until(func() -> bool: return p.edge.by >= 0, 8), "once more")
		a.coop.mates.values()[0].hide()
		a.coop.end()
		check(await until(func() -> bool: return p.edge.by < 0, 3) and p.edge.how != "falls", "and if the line breaks you have the stone")
	else:
		await until(func() -> bool: return mate.call().hanging, 5)
		await wait(1.6)
		p.position = there[0] - there[1].off * 1.0
		await wait(0.2)
		await tap.call("use")
		check(p.edge.helping != null, "TWO has ONE again: %s, %s, %.1f m" % [p.holds.now(), p.grabs.tag(), mate.call().global_position.distance_to(p.position)])
		await wait(1.0)
	await all_at("end")

# ONE has an arm in the mystery box: TWO sees that, sees what moves in there, can't use the box, and pulls ONE out by the collar.
func reach() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	# At the gunsmith's, the wall of each player is about that player's gun, and about what that player has paid for
	var smith: Node3D = a.yard.stand("bench", "", Vector3(18, 0, 12), 0.0, 0.0)
	p.guns.assign([a.Guns.make("rifle", 0, ["bayonet", ""][who])])
	p.loadout.equip(0)
	check(await until(func() -> bool: return smith.racks.size() == 10 and a.coop.mates.values()[0].held.contains("rifle"), 8), "both have a rifle, and a wall full of parts")
	await all_at("at the wall")
	await wait(0.4)
	var spike: Dictionary = smith.racks.filter(func(r: Dictionary) -> bool: return r.id == "bayonet")[0]
	check([spike.gun.visible, spike.price.visible, spike.tick.visible] == [[false, false, true], [true, true, false]][who], "what ONE has bought is gone from the wall of ONE, and still hangs on the wall of TWO, with a price")
	await all_at("seen the wall")
	smith.free()
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	var box: Node3D = a.yard.stand("box", "", Vector3(18, 0, 12), 0.0, 0.0)
	p.position = Vector3(18.1, 0, 13.5 + who * 6)
	p.rotation.y = 0
	var mate := func(): return a.coop.mates.values()[0]
	await wait(1.4)
	await until(func() -> bool: return box.position.y > -0.01, 5) # the box comes up out of the floor
	await all_at("begin")
	a.cash = 2000
	for round in 2:
		if who == 0:
			for k in 4: # until the game notices the key
				Input.action_press("use")
				if await until(func() -> bool: return p.reach.how == "in", 1):
					break
				Input.action_release("use")
				await wait(0.3)
			a.timer = INF
			p.reach.dark.wait = 1e6
			p.reach.dark.wakes = 1e6
			await wait(0.6)
			p.reach.deep = 0.5
			await wait(0.6)
		await all_at("in %d" % round)
		if who == 1:
			var fist: Node3D = mate.call().loose.get(2)
			check(await until(func() -> bool: return mate.call().reaches, 3) and fist and fist.visible and box.to_local(fist.global_position).z < 0.4 and absf(box.to_local(fist.global_position).x - 0.21) < 0.25, "TWO sees the arm of ONE in the box")
			check(not box.prompt().begins_with("[F]"), "and can't put another one in there (%s)" % box.prompt())
		await all_at("seen %d" % round)
		if round == 0:
			if who == 0:
				p.reach.dark.chased = {what = "steel", id = "tesla", level = 0}
				p.reach.dark.chase_at = 0.0
				p.reach.dark.wait = 0.0
				await frames(3)
				p.reach.dark.left = 1e6
			check(await until(func() -> bool: return box.hole.what == "steel" and box.hole.glow != Color.BLACK, 3), "both see the light in the cracks")
			await all_at("light")
			var hands: int = Coop.Mate.out_of_the_box({what = "steel", id = "tesla", level = 0})
			if who == 1:
				p.position = Vector3(18.4, 0, 14.1)
				p.rotation.y = 0
				await wait(0.4)
				check(p.grabs.what == "collar", "TWO could take ONE by the collar (%s)" % p.grabs.what)
				Input.action_press("use")
				await frames(2)
				Input.action_release("use")
				check(await until(func() -> bool: return mate.call().loose.has(hands) and mate.call().loose[hands].visible, 4), "and out comes the arm, with what ONE had in there")
				check(await until(func() -> bool: return mate.call().held.begins_with("tesla"), 5) and p.guns.all(func(g) -> bool: return g.id != "tesla"), "and the gun belongs to ONE")
				check(await until(func() -> bool: return p.holds.now().is_empty() and p.reach.collar == null, 2), "and TWO has both hands again")
				p.position = Vector3(18.1, 0, 19.5)
			else:
				check(await until(func() -> bool: return p.weapon().id == "tesla", 6), "ONE has the gun")
				Input.action_release("use")
				p.position = Vector3(18.1, 0, 13.5)
			await all_at("out")
			await wait(0.5)
			continue
		if who == 0: # the thing in the box holds a breath
			p.reach.dark.chased = {what = "steel", id = "tesla", level = 0}
			p.reach.dark.chase_at = 0.0
			p.reach.dark.wait = 0.0
			p.reach.dark.holds_on = true
			await frames(3)
			p.reach.dark.wakes = 0.0
			await frames(3)
			p.reach.dark.breath = 1e6
		check(await until(func() -> bool: return box.hole.hushed, 3), "both see the thing in the box hold a breath")
		await all_at("hushed")
		if who == 0: # and then ONE is gone, just like that
			a.coop.end()
			await wait(0.5)
			check(p.reach.how == "in" and a.coop == null, "ONE goes on alone")
			Input.action_release("use")
		else:
			check(await until(func() -> bool: return a.coop == null, 12), "ONE is gone, and as ONE was the host, TWO goes on alone")
			check(box.prompt().begins_with("[F]"), "and the box doesn't think there's still an arm inside (%s)" % box.prompt())
			check(await until(func() -> bool: return not box.hole.hushed and box.hole.what == "", 3), "and doesn't go on as if there were")
	await all_at("end")

# Up on the edge, pushed by a friend, and all the way down: both of you see the same car blink.
func over() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	p.position = Vector3(16 + who * 4, 0, 14)
	var st = a.city.street
	check(await until(func() -> bool: return a.coop.roll.is_empty(), 8), "nobody's there yet")
	var rims := []
	for at: Vector2i in a.map:
		if a.map[at] == "." and a.map.get(at + Vector2i.UP, " ") == " " and not a.Floors.kept_clear(at, 1):
			rims.append(a.cell_center(at.x, at.y) + Vector3(0, 0, -0.3))
	check(rims.size() > 5, "there's an edge")
	a.coop.think = INF # nobody hands a zombie over, or the wrong machine pushes the zombie
	await all_at("begin")
	for k in 5: # whose zombie, and who sends the zombie over: 0 the same player, 1 a friend's push, 2 a friend's shot, 3 nobody, 4 the zombie is on the arm of ONE and TWO shoots the zombie off the arm
		var whose := k % 2
		if who == 0:
			var e = put("walker", rims[k + 1], whose, 0.0)
		await until(func() -> bool: return a.coop.roll.size() == 1, 5)
		var e = a.coop.roll.values()[0]
		e.speed = 0
		e.attack = 99
		e.max_health = 100
		e.health = 100
		e.told = 100
		await all_at("put %d" % k)
		await wait(0.3)
		var gone: int = st.fell
		var zombie_tag: int = e.tag
		if who == whose:
			e.rotation.y = PI if k != 1 else 0.0 # backwards, or belly down
			e.stagger(Vector3.FORWARD, 6)
			check(e.upset != null, "the zombie is up on the edge")
			e.upset.saves = false
			e.upset.time = 2.5 if k == 3 else 5.0 # nobody helps the third zombie over: long enough for both players to see that zombie first
		await wait(0.9)
		await until(func() -> bool: return is_instance_valid(e) and e.position.y > (0.8 if k != 1 else 0.5), 1)
		check(is_instance_valid(e) and e.position.y > (0.8 if k != 1 else 0.5), "both see the zombie up there (zombie %d of player %d, %s)" % [k, whose + 1, "%.1f m, %s, %s" % [e.position.y, e.upset.mood if e.upset else "not on the edge", "%d health" % e.health] if is_instance_valid(e) else "gone, %d fell" % (st.fell - gone)])
		await all_at("up %d" % k)
		var cash: int = a.cash
		if k == 0 and who == 0 or k == 1 and who == 0:
			var had: float = e.position.y
			e.stagger(Vector3.FORWARD, 8)
			await physics_frame
			check(e.upset != null and absf(e.position.y - had) < 0.3, "the zombie goes from where the zombie hangs (%.1f and %.1f m)" % [had, e.position.y])
		elif k == 2 and who == 1:
			e.hurt(10)
			await physics_frame
			check(e.upset != null and e.upset.mood == "tips", "a friend's shot is enough (%s)" % (e.upset.mood if e.upset else "not up there"))
		elif k == 4 and who == 0:
			p.position = rims[k + 1] + Vector3(0, 0, 0.9)
			e.upset.grabs(p)
			await wait(0.8)
			check(p.holds.has("sleeve"), "the zombie has hold of ONE")
			await all_at("arm")
			check(await until(func() -> bool: return not p.holds.has("sleeve"), 4) and p.dragged == Vector3.ZERO and not p.limbs.place.is_valid(), "and lets go when TWO shoots the zombie")
		elif k == 4:
			await all_at("arm")
			await wait(0.4)
			check(e.position.y < 0.2, "TWO sees the zombie hang from the arm of ONE (%.1f m)" % e.position.y)
			e.hurt(10)
		check(await until(func() -> bool: return a.coop.roll.is_empty(), 8), "and the zombie is gone for both")
		await wait(0.3)
		var ledge: bool = a.debt.climbing.any(func(r) -> bool: return r.tag == zombie_tag and r.held) # the zombie caught a ledge on the way
		check(st.fell == gone + int(not ledge), "both see the zombie fall, once (%d%s)" % [st.fell - gone, ", the zombie holds on to a ledge" if ledge else ""])
		if k == 1:
			check((a.cash > cash) == (who == 0), "the player who pushed the zombie is paid for the zombie (%d)" % (a.cash - cash))
		await until(func() -> bool: return st.falling.is_empty(), 12)
		await wait(0.3)
		await all_at("down %d" % k)
	FileAccess.open(notes + "/%d.street" % who, FileAccess.WRITE).store_string(var_to_str(st.broken()))
	await all_at("street")
	var one: Array = str_to_var(FileAccess.get_file_as_string(notes + "/0.street"))
	var two: Array = str_to_var(FileAccess.get_file_as_string(notes + "/1.street"))
	check(one == two and one.size() > 0, "and the same cars blink for both (%s and %s)" % [one, two])
	# A blow that goes on without the player, on the other player's screen
	if who == 0:
		var e = put("runner", Vector3(16, 0, 15.6), 0)
		e.max_health = 1000
		e.health = 1000
		p.position = Vector3(16, 0, 14)
		p.velocity = Vector3.ZERO
		e.rotation.y = 0
		e.sees = true
		await wait(0.1)
		e.attack = 0
		await until(func() -> bool: return e.strike < e.wind_up and e.wind_up + 0.06 - e.strike < 0.15, 4)
		p.dodge(Vector2.RIGHT)
		check(e.upset != null, "ONE slips past a runner")
	else:
		var flew := func() -> bool: return not a.coop.roll.is_empty() and a.coop.roll.values()[0].position.z < 11
		check(await until(flew, 12), "and TWO sees the runner fly by")
	await wait(3)
	await same("after that")

# ONE has fallen, and is one floor down in the dark when TWO comes.
func fallen() -> void:
	if who == 0:
		a = load("res://game/arena.tscn").instantiate()
		a.need_mouse = false
		a.tower_seed = 77
		a.Gore.at_once = true
		root.add_child(a)
		current_scene = a
		await frames(3)
		await until(func() -> bool: return a.coop.leads(), 10)
		a.go_to_floor(3)
		a.timer = INF
		for i in 4:
			var e = put("walker", a.by_stairs(i * 1.2, 6), 0)
			await wait(0.2)
			e.hurt(9999)
		await wait(2.5)
		a.go_to_floor(4)
		a.timer = INF
		var p = a.player
		var there: Array = p.edge.nearest()
		p.position = there[0]
		p.god = false
		p.health = 90
		p.edge.goes(there[1], "blow")
		await until(func() -> bool: return p.edge.how == "hangs", 4)
		p.edge.lets_go()
		Input.action_press("forward")
		Input.action_press("use")
		check(await until(func() -> bool: return a.wave == 3 or a.over, 9) and not a.over and a.is_dark(), "ONE falls, alone, and is one floor down")
		FileAccess.open(notes + "/0.down", FileAccess.WRITE).close()
		Input.action_release("forward")
		Input.action_release("use")
		p.god = true
		check(await until(func() -> bool: return a.coop.mates.size() == 1, 25), "a friend comes")
	else:
		await until(func() -> bool: return FileAccess.file_exists(notes + "/0.down"), 40) # never by the clock: on a busy machine ONE was still on the fourth floor after 14 seconds
		await enter_room(false)
		a.player.god = true
	await all_at("in the dark")
	check(a.wave == 3 and a.is_dark() and a.level.position.y == 12, "both are down there, and the floor is dark for both (%d, %s)" % [a.wave, a.is_dark()])
	check(get_nodes_in_group("shops").all(func(s) -> bool: return s.waits or not a.level.is_ancestor_of(s)) and a.yard.coffins.is_empty(), "with nothing for sale and nothing to win for the player who came")
	check(a.Mason.site_of(a.level).note.size() > 0 and a.player.last.fallen <= 1, "the floor is the floor ONE had left")
	check(await until(func() -> bool: return a.next != null, 24), "the stairs come down for both")
	await wait(2.5)
	check(absf(a.next.position.y - 18) < 0.1, "from where the stairs belong")
	await all_at("the stairs")

func down() -> void:
	await in_order([0, 1])
	await enter_room()
	var p = a.player
	var c = a.coop
	await empty_floor()
	p.position = Vector3(12 + who * 8, 0, 14)
	await wait(0.5)
	a.to_spawn = 0 # with no zombie left who could drag the player off (the part "hangs" tests that)
	a.alive = 0
	if who == 0:
		p.add_perk("feet")
		p.add_perk("deep")
		p.hurt(500, p.position + Vector3.FORWARD)
		check(p.down and not a.over and p.perks == ["deep"], "without health you're down, and the game isn't over, but your sodas are gone %s" % [p.perks])
		await wait(4)
		check(p.fall.armed() and p.camera.global_position.y < 0.6, "you lie on your back, with your gun up (%.2f m)" % p.camera.global_position.y)
		p.hurt(50, p.position)
		await wait(1)
		check(p.down and c.helped == 0, "nobody helps you from far away")
	else:
		check(await until(func() -> bool: return c.mates.has(0) and c.mates[0].down, 5), "you see that your friend is down")
		await wait(4)
		check(c.mates[0].parts[-1].global_position.y < 0.7, "lying on the floor (%.2f m)" % c.mates[0].parts[-1].global_position.y)
	await all_at("lying")
	if who == 1:
		p.position = c.mates[0].global_position + Vector3(1.2, 0, 0)
	check(await until(func() -> bool: return c.helped > 0.5 if who == 0 else c.helping > 0.5, 5), "a friend helps")
	check(await until(func() -> bool: return not p.down if who == 0 else not c.mates[0].down, 5), "and the player gets up")
	check(p.health > 0, "with some health (%d)" % p.health)
	await wait(4)
	check(absf(p.camera.global_position.y - 1.6) < 0.15, "and stand (%.2f m)" % p.camera.global_position.y)
	await all_at("up again")
	# A player can't walk through a friend, and sprinting into a friend knocks the friend over
	p.god = false
	p.health = 100
	p.safe = 0
	for sprints in [false, true]:
		p.position = Vector3(12, 0, 14) if who == 0 else Vector3(12, 0, 20)
		p.velocity = Vector3.ZERO
		p.rotation.y = 0 # TWO looks at ONE
		p.camera.rotation = Vector3.ZERO
		p.stamina = 1.0
		await wait(0.7)
		await all_at("ready, %s" % sprints)
		if who == 1:
			Input.action_press("forward")
			if sprints:
				Input.action_press("sprint")
		var nearest := INF
		var fell := false
		var fired: int = p.weapon().ammo
		var low := INF
		for i in 60 * 3:
			await physics_frame
			if who == 1:
				nearest = minf(nearest, p.position.distance_to(c.mates[0].global_position))
				low = minf(low, c.mates[0].parts[-1].global_position.y)
				if c.ran_into:
					Input.action_release("forward")
					Input.action_release("sprint")
			else:
				fell = fell or p.fall.how == "knocked"
				if p.fall.how == "knocked" and p.fall.t < 1.8:
					Input.action_press("shoot")
				else:
					Input.action_release("shoot")
		Input.action_release("forward")
		Input.action_release("sprint")
		Input.action_release("shoot")
		if who == 1 and sprints:
			check(low < 0.7, "TWO sees ONE on the floor (%.2f m)" % low)
		elif who == 1:
			check(nearest > 0.5 and nearest < 1.2 and low > 1.2, "TWO walks into ONE and gets no further (%.2f m)" % nearest)
			check(p.near.wearing.size() > 0, "and TWO's gun stays whole before ONE (%d)" % p.near.wearing.size()) # near.gd
		else:
			check(fell == sprints, "ONE is knocked over" if sprints else "that doesn't knock ONE over")
			check(p.weapon().ammo == fired and p.health == 100 and not p.down, "can't shoot meanwhile, and isn't hurt")
		await wait(1.0)
		check(p.fall.how == "" and absf(p.camera.global_position.y - 1.6) < 0.15, "and both stand (%.2f m)" % p.camera.global_position.y)
		await all_at("bumped, %s" % sprints)
	# With the other one in the menu, who gets some time to come back
	if who == 1:
		a.need_mouse = true
		a.playing = false
		await wait(0.3)
		check(c.busy and not paused, "the game goes on while you're in the menu")
	await wait(0.4)
	await all_at("in the menu")
	if who == 0:
		p.safe = 0
		p.hurt(500, p.position + Vector3.FORWARD)
		await wait(2)
		check(p.down and not a.over and "in the menu" in c.words()[1], "the game isn't over while your friend is in the menu: %s" % [c.words()])
	await all_at("waiting for the friend")
	if who == 1:
		a.need_mouse = false
		await wait(0.3)
		p.position = c.mates[0].global_position + Vector3(1.2, 0, 0)
	check(await until(func() -> bool: return not p.down if who == 0 else not c.mates[0].down, 6), "the friend comes back and helps")
	await wait(4)
	await all_at("both up")
	# All players down
	var tower: int = a.tower_seed
	p.safe = 0
	p.hurt(500, p.position + Vector3.FORWARD)
	check(await until(func() -> bool: return a.over, 6), "the game is over when everybody is down")
	await all_at("over")
	if who == 1:
		a.over_time = 2
		c.net.tell("want_again")
	var old := a.get_instance_id()
	check(await until(func() -> bool: return current_scene and current_scene.get_instance_id() != old, 8), "the players start again")
	a = current_scene
	a.need_mouse = false
	check(await until(func() -> bool: return a.wave == 1 and a.coop.mates.size() == 1 and not a.over, 10), "together, on the first floor")
	check(a.tower_seed != tower and a.player.health == 100, "of another tower (%d)" % a.tower_seed)
	await wait(4)
	await havoc(3)
	a.player.god = true
	check(await until(func() -> bool: return a.coop.roll.size() >= 5 and a.coop.roll.values().all(func(e) -> bool: return e.rising <= 0), 20), "the first tide has come for both (%d)" % a.coop.roll.size())
	await same("the next game")

# The gravity gun of ONE picks TWO up, and throws TWO: through a zombie, over the edge, and catches TWO out of the air (flight.gd).
func lifts() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	p.max_health = 100
	var mate := func(): return a.coop.mates.values()[0]
	# What the other player's process says about that player, through a file
	var says := func(what: String, v: Vector3) -> void:
		var f := FileAccess.open(notes + "/%s.tmp" % what, FileAccess.WRITE)
		f.store_string(var_to_str(v))
		f.close()
		DirAccess.rename_absolute(notes + "/%s.tmp" % what, notes + "/" + what)
	var asked := func(what: String) -> Vector3:
		await until(func() -> bool: return FileAccess.file_exists(notes + "/" + what), 10)
		return str_to_var(FileAccess.get_file_as_string(notes + "/" + what)) if FileAccess.file_exists(notes + "/" + what) else Vector3.INF
	var at := Vector3(18, 0, 14)
	var fire := func() -> void:
		p.click = 0.2
		await frames(3)
	var look := func(to: Vector3) -> void:
		var off: Vector3 = to - p.camera.global_position
		p.rotation.y = atan2(-off.x, -off.z)
		p.camera.rotation.x = atan2(off.y, Vector2(off.x, off.z).length())
		await frames(25)
	var there: Array = p.edge.nearest()
	if who == 0:
		p.guns.assign([a.Guns.make("gravity")])
		p.loadout.equip(0)
		p.position = at
	else:
		p.guns.assign([a.Guns.make("smg")])
		p.loadout.equip(0)
		p.position = at + Vector3(0, 0, 6)
	p.rotation.y = PI if who == 0 else 0.0
	await wait(1.0)
	await all_at("lifts")
	for round in 6:
		p.fall.how = ""
		p.flight.kept_out = 0.0
		if p.flight.how:
			p.flight.ends()
		if p.edge.how:
			p.edge.ends()
		p.position = (at if who == 0 else at + Vector3(0, 0, 6)) + Vector3.UP * 0.02
		p.velocity = Vector3.ZERO
		if who == 0:
			p.weapon().ammo = 4
			p.cooldown = 0
		await wait(0.7)
		await all_at("ready %d" % round)
		if round == 4: # a zombie in between is what the player means, and nobody hangs there for ever
			if who == 0:
				var took := []
				for far: float in [6.5, 9.0]:
					p.position = at + Vector3(0, 0.02, 6 - far)
					for high: float in [1.55, 1.15, 0.75]:
						var e: Node3D = put("walker", p.position + Vector3(0.05, 0, 3.4), 0, 0.0)
						e.attack = 999.0
						await look.call(e.position + Vector3.UP * high)
						p.weapon().ammo = 4
						p.cooldown = 0
						await fire.call()
						took.append(p.flight.holding < 0 and e in p.caught)
						p.caught = []
						e.hurt(9999)
						await wait(0.2)
				check(took.all(func(ok: bool) -> bool: return ok), "the gun takes the zombie you point at, not the friend behind the zombie %s" % [took])
				p.position = at + Vector3.UP * 0.02
				await all_at("nobody between")
				await look.call(mate.call().parts[11].global_position)
				p.weapon().ammo = 4
				p.cooldown = 0
				await fire.call()
				check(p.flight.holding >= 0, "with nobody there the gun takes the friend")
				var from := Time.get_ticks_msec()
				check(await until(func() -> bool: return p.flight.holding < 0, 12), "and the rope wears out without help")
				check(Time.get_ticks_msec() - from > 5000, "after a while (%d ms)" % (Time.get_ticks_msec() - from))
			else:
				await all_at("nobody between")
				check(await until(func() -> bool: return p.flight.how == "lifted", 8), "now TWO is lifted")
				p.god = false
				await wait(1.0)
				p.safe = -1.0
				p.hurt(10, p.position + Vector3.RIGHT)
				check(p.health == 90 and p.flight.how == "lifted", "up there the zombies can still hurt TWO")
				p.god = true
				p.health = 100
				check(await until(func() -> bool: return p.flight.how != "lifted", 12), "and TWO drops when the rope breaks")
			await all_at("broke")
			check(await until(func() -> bool: return not get_node_count_in_group("playing_lift_field"), 2), "the hum stops on both sides after the break")
			continue
		if round == 5: # already on the way down
			if who == 1:
				p.position = there[0]
				p.edge.goes(there[1], "blow")
				await wait(1.2)
				p.edge.lets_go()
				check(await until(func() -> bool: return p.flight.how == "lifted", 2), "a gravity gun has TWO out of the air (%.1f m down)" % (there[0].y - p.edge.eyes.y))
				await wait(1.2)
				check(p.edge.how == "" and p.position.y > 0.5, "and back up here")
				p.flight.shakes_loose()
			else:
				p.position = there[0] + there[1].off.cross(Vector3.UP) * 1.4
				var m = mate.call()
				await until(func() -> bool: return m.hanging, 5)
				for k in 400: # with an eye on TWO, until TWO falls
					var off: Vector3 = m.parts[11].global_position - p.camera.global_position
					p.rotation.y = atan2(-off.x, -off.z)
					p.camera.rotation.x = atan2(off.y, Vector2(off.x, off.z).length())
					if m.aloft == 2:
						p.click = 0.2
					await physics_frame
					if p.flight.holding >= 0:
						break
				check(p.flight.holding >= 0, "ONE catches TWO")
				await wait(0.4)
				p.rotation.y = atan2(there[1].off.x, there[1].off.z) # and brings TWO in
				p.camera.rotation.x = 0.1
			await all_at("caught")
			break
		if who == 0:
			await look.call(mate.call().parts[11].global_position)
			check("throw" in p.grabs.tag().to_lower(), "looking at a friend with the gravity gun, the tag says so: %s" % p.grabs.tag())
			await fire.call()
			check(p.flight.holding >= 0 and p.weapon().ammo == 3, "ONE has TWO in the gravity gun, for one charge")
			check(await until(func() -> bool: return mate.call().aloft == 1, 10), "and TWO is off the floor")
			check(await until(func() -> bool: return mate.call().global_position.y > 0.7 and p.flight.holding >= 0, 5), "%.1f m up" % mate.call().global_position.y)
			check(p.flight.beams.size() == 1 and p.flight.beams.values()[0][0].is_visible_in_tree(), "on a rope of light")
		else:
			check(await until(func() -> bool: return p.flight.how == "lifted", 5), "TWO is lifted")
			check(p.grabs.tag().contains("has you"), "and told who has TWO: %s" % p.grabs.tag())
			await wait(0.9)
			check(p.flight.beams.size() == 1 and p.holds.can_you(p.holds.SHOOT), "on the same rope, and can shoot")
		check(get_node_count_in_group("playing_lift_field") == 1, "a single hum follows the lifted player on each side")
		await all_at("up %d" % round)
		match round:
			0: # turned, and thrown
				if who == 0:
					p.rotation.y += 0.7
					await wait(1.0)
					var m = mate.call()
					var off: Vector3 = m.global_position - p.position
					check(absf(angle_difference(atan2(-off.x, -off.z), p.rotation.y)) < 0.35, "TWO goes where ONE turns")
					var to: Vector3 = p.position + Vector3(0, 0, 13)
					await look.call(Vector3(to.x, 0, to.z))
					await wait(0.8)
					await fire.call()
					check(p.flight.holding < 0, "and off TWO goes")
					check(await until(func() -> bool: return m.aloft == 2, 2), "through the air")
					await until(func() -> bool: return m.aloft == 0, 5)
					await wait(0.5)
					var lies: Vector3 = await asked.call("lands")
					check(m.global_position.distance_to(lies) < 0.4 and lies.distance_to(to) < 4.0, "and both see TWO come down in the same place, where ONE aimed (%.1f m off)" % lies.distance_to(to))
				else:
					check(await until(func() -> bool: return p.flight.how == "flies", 8), "TWO flies")
					await until(func() -> bool: return p.flight.how == "", 5)
					check(p.fall.how == "lands" and p.health == 100, "and lands on a knee")
					await wait(0.5)
					says.call("lands", p.position)
			1: # TWO doesn't want to
				if who == 1:
					Input.action_press("left")
					check(await until(func() -> bool: return p.flight.how != "lifted", 3), "TWO kicks free")
					Input.action_release("left")
				else:
					check(await until(func() -> bool: return p.flight.holding < 0, 4), "and the gun of ONE is empty")
					await wait(0.3)
					check(p.flight.beams.is_empty() or p.flight.ropes.is_empty(), "with no rope left")
			2: # missed
				if who == 0:
					p.position = there[0] - there[1].off * 5.5
					p.rotation.y = atan2(-there[1].off.x, -there[1].off.z)
					p.camera.rotation.x = 0.02
					await wait(1.4)
					await fire.call()
					check(await until(func() -> bool: return mate.call().hanging, 4), "over the edge, and ONE sees TWO hang there")
				else:
					check(await until(func() -> bool: return p.edge.how == "hangs", 8), "TWO gets a hand on the stone")
					await wait(0.4)
			3: # and you can put your gun away
				if who == 0:
					p.guns.append(a.Guns.make("pistol"))
					p.loadout.equip(1)
					await wait(0.3)
					check(p.flight.holding < 0, "TWO drops when ONE takes another gun")
					p.guns.pop_back()
					p.loadout.equip(0)
				else:
					check(await until(func() -> bool: return p.flight.how == "", 4) and p.is_on_floor(), "TWO comes down where TWO hung")
		await all_at("over %d" % round)

# HANGMAN'S ROPE among three (ropes.gd): ONE and TWO each tie two enemies together, and THREE comes later and sees both ropes. Then both enemies of ONE are gone in the
# same step, and TWO leaves with a rope still tied.
func roped() -> void:
	var pair := []
	if who == 2:
		await until(func() -> bool: return FileAccess.file_exists(notes + "/0.tied") and FileAccess.file_exists(notes + "/1.tied"), 60)
		await enter_room()
	else:
		await in_order([0, 1])
		await enter_room()
		a.player.god = true
		a.timer = INF
		await all_at("both", 2)
		a.player.position = Vector3(8 + who * 12, 0, 24)
		for k in 2:
			var one := put("walker", Vector3(6 + who * 12 + k * 4, 0, 14), who)
			one.max_health = 9000
			one.health = 9000
			pair.append(one)
		await wait(0.5)
		var rope = a.ropes.strings([pair[0], 0], [pair[1], 0], 2.3)
		check(rope.tied >= 0 and not rope.going, "a rope between two enemies")
		FileAccess.open(notes + "/%d.tied" % who, FileAccess.WRITE).close()
	a.player.god = true
	a.timer = INF
	var others := func(from: int) -> Array: return a.ropes.all.filter(func(r) -> bool: return r.from_friend and not r.going and is_instance_valid(r.by) and r.by == a.coop.mates.get(from))
	var sees := func(from: int) -> bool: return who == from or others.call(from).any(func(r) -> bool: return r.enemy(0) != null and r.enemy(1) != null)
	check(await until(func() -> bool: return a.coop.mates.size() == 2, 25), "three play")
	check(await until(sees.bind(0), 12), "the rope of ONE is there")
	check(await until(sees.bind(1), 12), "and the rope of TWO")
	await all_at("two ropes")
	if who == 0:
		for one in pair:
			one.free()
		check(await until(func() -> bool: return a.ropes.all.all(func(r) -> bool: return r.from_friend), 9), "both enemies are gone at once, and the rope falls")
	else:
		check(await until(func() -> bool: return others.call(0).is_empty(), 9), "both enemies of ONE are gone at once, and the rope with the enemies")
	await all_at("one rope")
	if who == 1:
		goes()
		await wait(0.5)
		a.free()
		a = null
		return
	check(await until(func() -> bool: return a.coop.mates.size() == 1, 25), "TWO leaves")
	check(await until(func() -> bool: return a.ropes.all.is_empty() and not a.ropes.lines.visible, 9), "and the rope of TWO doesn't hang there for ever (%d)" % a.ropes.all.size())
	await all_at("no rope", 1)

# ONE rides a brute that hunts TWO (ride.gd), and TWO sees the rider on the brute's back, enemies who fly, and the hole in the parapet.
func rides() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	var Ride = p.grabs.Ride
	var at := Vector3(18, 0, 22)
	p.position = at if who == 0 else at + Vector3(9, 0, -8)
	p.rotation.y = 0.0
	await wait(1.0)
	await all_at("ready to ride")
	if who == 0:
		var b: Node3D = put("brute", at + Vector3(0, 0, -1.6), 1, 0.0)
		b.health = 5000
		b.max_health = 5000
		b.attack = 999.0
		for k in 4:
			put("walker", at + Vector3((k % 2) * 0.8 - 0.4, 0, -8.0 - k), 0, 0.0)
	check(await until(func() -> bool: return a.coop.roll.size() == 5, 6), "everybody knows the enemies")
	var brute: Node3D = of_kind("brute")[0]
	await all_at("the brute is there")
	if who == 0:
		Ride.new(p, brute)
		check(p.holds.has("ride") and a.coop.mine(brute), "sits on the brute, and the brute belongs to the rider")
	else:
		var mate = a.coop.mates.values()[0]
		var up := func() -> bool: # head over the brute's shoulders, and right behind the neck
			var off: Vector3 = mate.parts[-1].global_position - brute.position
			return off.y > 1.3 and (off * Vector3(1, 0, 1)).length() < 1.6
		check(await until(up, 6), "sees the friend on the brute's back")
		check(not Ride.can(brute), "and can't climb up as well")
		check(await until(func() -> bool: return brute.velocity.length() > 0 or brute.position.distance_to(at) > 5, 6), "sees the brute run")
		var far := 0.0
		for i in 40:
			await create_timer(0.0).timeout # after `run` in mate.gd has put the friend there, as the screen shows both
			if brute.ridden >= 0:
				far = maxf(far, mate.parts[-1].global_position.distance_to(Ride.seat(brute))) # never from the feet: at full speed the brute bends so far forward that the head is 1.5 m ahead
		check(far < 0.9, "with the friend always on the back (%.2f m at most)" % far)
	check(await until(func() -> bool: return a.coop.roll.values().filter(func(e: Node3D) -> bool: return e.kind == "walker").size() <= 2, 10), "enemies die under the feet")
	await all_at("run over")
	if who == 0 and p.holds.has("ride"):
		var ride = p.holds.on.ride
		ride.jumps()
		check(not p.holds.has("ride") and (brute.clutch == null or ride.how == "alone"), "jumps off") # right at the edge the brute runs on alone, over the edge
	await wait(3.0)
	await same("the brute without the rider")
	# The parapet
	var there: Array = p.edge.nearest()
	if who == 0:
		Ride.tears_out(a, there[1].foot + there[1].off * 0.2)
	check(await until(func() -> bool: return a.Enemy.Boss.Wreck.list(a).size() == 1, 6), "the piece of parapet is gone for everybody")
	await all_at("the end")

# ONE has a summoner's doll with the face of an enemy who hunts TWO. TWO sees the doll in the fist of ONE, the enemy in the air, and the arm that ONE tears off.
# Before that TWO comes late: a doll with two faces left and a rotten pair of wings lie there already, TWO sees both and takes the wings.
func dolls() -> void:
	await in_order([0, 1])
	var Wings := preload("res://game/wings.gd")
	if who == 1:
		check(await until(func() -> bool: return FileAccess.file_exists(notes + "/0.lies"), 40), "TWO only begins when both things lie there")
	else:
		(func() -> void:
			await until(func() -> bool: return a != null and a.coop != null and a.coop.net.is_in() and a.wave > 0, 20)
			preload("res://game/doll.gd").lies(a, 2, Vector3(14, 0.6, 16), Vector3.ZERO)
			Wings.lies(a, Transform3D(Basis(), Vector3(11, 0.6, 16)), Vector3.ZERO, 0, 0.4)
			await wait(1.0)
			check(a.coop.mates.is_empty(), "ONE is alone when both things lie there")
			FileAccess.open(notes + "/0.lies", FileAccess.WRITE).close()).call()
	await enter_room()
	await empty_floor()
	var p = a.player
	var there := func(group: String) -> Array: return get_nodes_in_group(group).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	await wait(1.0)
	var mine: Array = a.coop.laid().map(func(v: Array) -> Array: return [v[0], v[1], v[2], snappedf(v[4], 0.1)])
	mine.sort()
	FileAccess.open(notes + "/%d.laid" % who, FileAccess.WRITE).store_string(var_to_str(mine))
	await all_at("laid there")
	var others: Array = str_to_var(FileAccess.get_file_as_string(notes + "/%d.laid" % (1 - who)))
	check(mine.size() == 2 and others.size() == 2 and range(2).all(func(k: int) -> bool: return mine[k][0] == others[k][0] and mine[k][1] == others[k][1] and mine[k][3] == others[k][3] and mine[k][2].distance_to(others[k][2]) < 0.6), "a player who comes late sees the doll and the wings that lie there: %s, the friend %s" % [mine, others])
	if who == 1:
		check(there.call("lost_wings")[0].look.torn == 2 and there.call("dolls")[0].left == 2, "as worn as for ONE")
		p.god = true
		p.wings.takes(there.call("lost_wings")[0])
		await wait(1.8)
		check(p.wings.worn(), "TWO takes the wings")
	check(await until(func() -> bool: return there.call("lost_wings").is_empty() and there.call("dolls").size() == 1, 5), "and the wings are gone for both, and the doll is not")
	await all_at("wings taken")
	if who == 1: # down again, and ONE sees the wings there
		p.wings.drops()
	check(await until(func() -> bool: return there.call("lost_wings").size() == 1, 5), "TWO lays the wings down, and both see the wings")
	await all_at("wings down")
	p.god = true
	p.wings.takes(there.call("lost_wings")[0]) # both in the same moment
	await wait(2.4)
	check(p.wings.worn() == (who == 0) and there.call("lost_wings").is_empty(), "both take the wings at once, and only ONE, who was here first, has the wings")
	p.wings.loses()
	await all_at("one pair")
	for n in there.call("lost_wings") + there.call("dolls"):
		n.free()
	p.god = true
	p.position = Vector3(18 + who * 3, 0, 18)
	p.rotation.y = 0
	var Doll := preload("res://game/doll.gd")
	var mate := func(): return a.coop.mates.values()[0]
	await all_at("begin")
	var b = Doll.lies(a, 3, Vector3(18, 0.6, 16.6), Vector3.ZERO, 7)
	await wait(0.6)
	if who == 0:
		var e = put("walker", Vector3(18, 0, 10), 1)
		e.health = 100000
		e.max_health = 100000
	check(await until(func() -> bool: return a.coop.roll.size() == 1, 5), "there's one enemy")
	await all_at("there")
	if a.coop.roll.is_empty():
		return
	var enemy = a.coop.roll.values()[0]
	if who == 0:
		Doll.takes(p, b)
		await wait(0.5)
		p.holds.on.doll.meets(enemy)
		await all_at("a face")
		p.holds.on.doll.hit()
		await wait(1.0)
		await all_at("torn")
		Input.action_press("melee")
		await wait(1.2)
		check(p.holds.on.doll.shaking and a.coop.mine(enemy), "ONE shakes the doll, and the enemy is on the machine of ONE")
		await all_at("shaken")
		await all_at("seen shaken")
		Input.action_release("melee")
	else:
		await all_at("a face")
		var LOOSE: Array = mate.call().LOOSE
		var seen := func(): return mate.call().loose.get(LOOSE.find("doll"))
		check(await until(func() -> bool: return seen.call() != null and seen.call().visible and seen.call().face == Doll.Look.face_of(enemy), 3), "TWO sees the doll with the enemy's face")
		check(get_nodes_in_group("dolls").is_empty(), "and the doll on the floor is gone for TWO, too")
		await all_at("torn")
		check(await until(func() -> bool: return enemy.pieces[3].has("gone") and seen.call().has_lost(0), 3), "the enemy and the doll have lost the same arm")
		await all_at("shaken")
		check(await until(func() -> bool: return enemy.position.y > 0.5, 3), "and the enemy hangs in the air (%.1f)" % enemy.position.y)
		await all_at("seen shaken")
	await wait(4.0)
	await same("after the doll")

# ONE rides the warhead down to the street, and the floor is won for both (rodeo.gd).
func bombed() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = false
	p.health = 100
	p.position = Vector3(18, 0, 8 if who == 0 else 14)
	await wait(1.0)
	if who == 0:
		put("walker", Vector3(12, 0, 20), 0, 0.0)
		check(p.grabs.Rodeo.brings(p), "a warhead lies at the edge")
	var bombs := func() -> Array: return get_nodes_in_group("warheads").filter(func(w: Node3D) -> bool: return not w.is_queued_for_deletion())
	check(await until(func() -> bool: return bombs.call().size() == 1, 6), "both see the warhead")
	await all_at("the warhead is there")
	var bomb: Node3D = bombs.call()[0]
	if who == 0:
		check(p.grabs.Rodeo.begins(p, bomb), "sits on the warhead")
	else:
		var mate = a.coop.mates.values()[0]
		bomb.goes = {} # nothing left of the way over the roof
		check(await until(func() -> bool: return bomb.mood == "ridden", 6), "knows that a friend sits on the warhead")
		check(await until(func() -> bool: return is_instance_valid(bomb) and bomb.position.y < a.level.position.y - 20, 12), "sees the warhead fall")
		var far := 0.0
		var hat := false
		var level := 0.0
		for i in 40:
			await create_timer(0.0).timeout
			if is_instance_valid(bomb) and bomb.mood == "ridden":
				far = maxf(far, mate.parts[-1].global_position.distance_to(bomb.global_position))
				hat = hat or mate.loose.has(mate.LOOSE.find("hat"))
				level = maxf(level, bomb.global_basis.y.dot(Vector3.DOWN))
		check(far < 2.2 and far > 0.5, "with the friend on top all the way (%.2f m at most)" % far)
		check(hat, "and the friend waves a hat")
		check(level > 0.4, "the nose of the warhead points down (%.2f)" % level)
	check(await until(func() -> bool: return a.city.kaboom.since < 2.0, 25), "the warhead goes off in the street")
	check(bombs.call().is_empty(), "and is gone")
	if who == 0:
		check(await until(func() -> bool: return p.down, 8), "the rider lies by the stairs, with no health left")
	check(await until(func() -> bool: return a.next != null, 60), "the floor is cleared for both")
	check(await until(func() -> bool: return not p.down and p.health > 0, 6), "and both stand again")
	await all_at("the end")

# The hand of ONE goes bad: TWO sees the veins, the stump, and the hand that crawls along beside ONE.
func hands() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	p.position = Vector3(18 + who * 3, 0, 18)
	p.rotation.y = 0
	var mate := func(): return a.coop.mates.values()[0]
	var arm := func(): return mate.call().body.get_meta("rot", 0)
	await all_at("begin")
	if who == 0:
		p.rot.goes_bad()
		p.rot.t = 70.0
		p.rot.quiet = 1000.0
	else:
		check(await until(func() -> bool: return arm.call() == 3, 4), "TWO sees black veins up to the shoulder of ONE (%d)" % arm.call())
	await all_at("veins")
	if who == 0:
		p.rot.falls_off(p.position + Vector3(0, 1.2, -1), Vector3.UP)
		await wait(4.0)
	await all_at("off")
	if who == 0:
		await all_at("seen")
		p.rot.heals()
	else:
		check(await until(func() -> bool: return arm.call() == p.rot.OFF, 4), "TWO sees the stump (%d)" % arm.call())
		var crawls := func() -> Array: return mate.call().drones.values().filter(func(d: Array) -> bool: return d[1] == "hand" and d[0].visible)
		check(await until(func() -> bool: return crawls.call().size() == 1 and crawls.call()[0][0].global_position.distance_to(mate.call().global_position) < 5, 4), "and the hand that crawls beside ONE")
		var gloves: Array = [0, 2].filter(func(k: int) -> bool: return mate.call().loose.has(k) and mate.call().loose[k].visible)
		check(gloves.is_empty(), "and no glove on the stump %s" % [gloves])
		await all_at("seen")
		check(await until(func() -> bool: return arm.call() == 6 and crawls.call().is_empty(), 4), "medicine: the hand is on the arm again, with a seam")
	await all_at("healed")
	await same("after the hand")

# ONE takes a dead gargoyle's wings and flies. TWO sees the wings on the back of ONE, folded and open, ONE in the air, and the gust of ONE.
func winged() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	p.position = Vector3(18 + who * 3, 0, 18)
	p.rotation.y = 0
	var Wings := preload("res://game/wings.gd")
	var mate := func(): return a.coop.mates.values()[0]
	a.timer = INF # no enemy comes, however long the flight takes
	await all_at("begin")
	var b = Wings.lies(a, Transform3D(Basis(), Vector3(18, 0.6, 16.4)), Vector3.ZERO, 7)
	await wait(0.6)
	await all_at("there")
	if who == 0:
		p.wings.takes(b)
		await wait(2.0)
		check(p.wings.worn() and p.wings.donning < 0, "ONE has the wings on")
		await all_at("worn")
		await all_at("seen worn")
		p.velocity.y = 6.0
		p.position.y += 0.3
		await wait(0.25)
		p.wings.opens()
		for k in 6:
			await wait(0.5)
			p.wings.beats(p.wings.BEATS.up)
		await all_at("up")
		await all_at("seen up")
		p.wings.folds()
		check(await until(func() -> bool: return p.is_on_floor() and not p.wings.flew, 8), "ONE is down again")
		await wait(1.5)
		p.wings.Nails.open.assign(["flap", "dive", "gust"])
		await all_at("before the gust")
		await wait(0.4)
		check(p.wings.gusts(), "ONE blows")
		await all_at("gust seen")
		p.wings.life = 0.0
	else:
		await all_at("worn")
		var pair := func(): return mate.call().loose.get(mate.call().LOOSE.find("wings"))
		check(await until(func() -> bool: return pair.call() != null and pair.call().visible and pair.call().global_position.distance_to(mate.call().global_position + Vector3.UP * 1.3) < 0.6, 3), "TWO sees the wings on the back of ONE")
		check(get_nodes_in_group("lost_wings").is_empty(), "and no wings on the floor any more")
		await all_at("seen worn")
		check(await until(func() -> bool: return mate.call().global_position.y > 1.5 and pair.call().get_meta("spread", 0.0) > 0.9, 6), "and sees ONE fly with open wings (%.1f m)" % mate.call().global_position.y)
		await all_at("up")
		await all_at("seen up")
		await all_at("before the gust")
		check(await until(func() -> bool: return pair.call().get_meta("spread", 0.0) > 0.8 and mate.call().global_position.y < 0.5, 5), "and TWO sees the wings of ONE thrown open on the floor, for the gust")
		await all_at("gust seen")
		check(await until(func() -> bool: return get_nodes_in_group("torn_wings").size() == 2 and (pair.call() == null or not pair.call().visible), 5), "and the rotten wings fall off the back of ONE")
	await wait(3.0)
	await same("after the flight")
