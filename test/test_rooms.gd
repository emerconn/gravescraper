extends "res://test/test_fps.gd"
# Ceilings, windows, doors, getting up, and 2,400 generated floors.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_rooms.gd -- inside

const GetUp := preload("res://game/getup.gd")
# The hand or the shoulder is on a door before the door moves, whatever the player has in hand (threshold.gd).
class Late extends Node: # comes after all that is drawn, so the glove is where the player sees the glove
	signal drawn
	func _process(_delta: float) -> void:
		drawn.emit()

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["inside"]:
			await indoors()
			await through_doors()
			await hinges_and_cloth()
			await gets_up()
		["floors"]:
			await floors()
			await hangings()
		["cloth"]:
			await hinges_and_cloth()
		["vaults"]:
			await vaults()
		_: check(false, "pass inside, cloth, floors or vaults after --")
	await finish()

# How far each point of the cloth is through the doorway, less than 0 on this side.
func strips_off(a: Node3D, at: Vector2i, out: Vector3) -> Array:
	for d in a.flutter.drapes.doors:
		if d.cell == at:
			return range(d.at.size()).map(func(k: int) -> float: return (d.at[k] - d.nails[k / 7]).dot(out))
	return [0.0]

# The user, 2026-12-30: "when i run through this cloth, the cloth just perfectly lays back down, no physics".
func cloth_swings(a: Node3D, at: Vector2i, out: Vector3) -> void:
	var p = a.player
	var was: Vector3 = p.position
	var from: Vector3 = a.cell_center(at.x, at.y) + Vector3.UP * a.floor_y(maxi(a.wave, 1)) - out * 2.0
	p.position = from
	await frames(2)
	for k in 45: # as fast as a runner
		p.position = from + out * k * 0.1
		p.velocity = Vector3.ZERO
		await physics_frame
	var behind: float = strips_off(a, at, out).max()
	p.position = from + out * 9.0
	p.velocity = Vector3.ZERO
	var most := [behind, 0.0] # through the doorway, and back past the middle
	var later := 0.0
	var long := 0.0
	var spent := 0
	for k in 700:
		p.position = was
		p.velocity = Vector3.ZERO
		var began := Time.get_ticks_usec()
		await physics_frame
		spent = maxi(spent, Time.get_ticks_usec() - began)
		var off := strips_off(a, at, out)
		most = [maxf(most[0], off.max()), minf(most[1], off.min())]
		if k == 150:
			later = maxf(off.max(), -off.min())
		for d in a.flutter.drapes.doors:
			for i in 8:
				var far: float = d.nails[i].distance_to(d.at[i * 7])
				for n in range(1, 7):
					far += d.at[i * 7 + n].distance_to(d.at[i * 7 + n - 1])
				long = maxf(long, far)
	var still := strips_off(a, at, out)
	check(most[0] > 0.5 and most[1] < -0.15, "the cloth goes along with a runner, and swings back past the middle (%.2f m, and %.2f m back)" % most)
	check(later > 0.05, "and still swings after two and a half seconds (%.2f m)" % later)
	check(long < 2.95, "no strip gets longer (%.2f m)" % long)
	check(maxf(still.max(), -still.min()) < 0.06, "in the end the cloth hangs still (%.2f m)" % maxf(still.max(), -still.min()))

# Doors that hang crooked, and strips of cloth in a doorway with a lantern behind (issue 86, picked by the user).
func hinges_and_cloth() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	var hangs := 0
	var burst := 0
	for tower: int in [861501, 1, 967332]:
		a.tower_seed = tower
		a.go_to_floor(4 if tower == 967332 else 2)
		a.timer = INF
		clear(a)
		check(await until_dressed(a), "tower %d is dressed" % tower)
		p.position = a.by_stairs(0, 0) + Vector3.UP * (a.level.global_position.y + 0.1)
		var s = a.shell
		for at: Vector2i in s.doors:
			var d: Dictionary = s.doors[at]
			var whole: Transform3D = d.leaves[0].transform
			s.batter(at, s.HOLDS * 0.5, d.along)
			await frames(20)
			var free: Transform3D = d.leaves[d.sag - 1].transform
			if d.sag == 0 or d.broken or free.basis.y.angle_to(Vector3.UP) < 0.05 or (free * Vector3(0.95, 0, 0)).y < -0.03:
				check(false, "a blow leaves the door crooked, and the corner over the floor (%s, %s)" % [d.sag, free])
			s.batter(at, s.HOLDS, d.along)
			burst += int(d.broken)
			await frames(3)
			var stays: int = s.left_hanging(at)
			if d.hangs != stays or d.leaves.map(func(l: Node3D) -> bool: return l.visible) != [stays == 0, stays == 1] or whole == free:
				check(false, "the leaf that stays is the same on every machine (%d, %d)" % [d.hangs, stays])
			hangs += int(stays >= 0)
		await frames(60 * 14)
		var low := 9.0
		for d: Dictionary in s.doors.values().filter(func(o: Dictionary) -> bool: return o.hangs >= 0):
			var leaf: MeshInstance3D = d.leaves[d.hangs]
			for v: Vector3 in leaf.mesh.get_faces():
				low = minf(low, (leaf.transform * v).y)
			check(d.rests and leaf.transform.basis.y.angle_to(Vector3.UP) > 0.1, "a leaf on one hinge comes to rest, crooked (%.2f)" % leaf.transform.basis.y.angle_to(Vector3.UP))
		check(low > 0.3, "and hangs free over the floor (%.2f m)" % low)
		# The cloth
		check(s.veils.size() > 0, "a floor of rooms has cloth in some doorways (%d)" % s.veils.size())
		for at: Vector2i in s.veils:
			var out: Vector3 = s.veils[at].out
			var middle: Vector3 = a.cell_center(at.x, at.y) + Vector3.UP * (a.level.global_position.y + 1.5)
			var here := middle - out * 1.8
			var there := middle + out * 1.8
			var many := func() -> int: return a.clings.hung().reduce(func(sum: int, m: Node) -> int: return sum + m.get_meta("on").get(at, []).size(), 0)
			check(many.call() > 60 and s.hides(here, there) and not s.hides(here, here + out.cross(Vector3.UP)) and a.ray(here, there, a.WORLD).is_empty() and a.map[at] == "D", "%s: cloth hangs in the doorway, no enemy sees through, and everybody walks and shoots through (%d)" % [at, many.call()])
			await cloth_swings(a, at, out)
			a.pierce(here, there)
			await frames(4)
			check(many.call() > 60 and strips_off(a, at, out).max() > 0.03, "a shot only moves the cloth (%.2f m)" % strips_off(a, at, out).max())
			s.shock(middle + out, 3.0) # as every blast does (arena.gd)
			await frames(3)
			check(many.call() == 0 and not s.hides(here, there) and at in s.broken()[2], "an explosion takes the cloth down, and the floor remembers that")
	check(burst > 15 and hangs > burst / 4 and hangs < burst * 3 / 4, "some doors keep a leaf on one hinge, and some go whole (%d of %d)" % [hangs, burst])
	# An explosion in the rain
	var rain = a.city.rain
	rain.visible = true
	rain.blast(Vector3.ZERO, 3.0)
	check(rain.blasts.size() == 1, "an explosion pushes the rain")
	for i in 120:
		await process_frame
	check(rain.blasts.is_empty() and rain.calm, "and then the rain falls as before")
	a.free()

func until_dressed(a: Node3D) -> bool:
	for i in 600:
		await physics_frame
		if a.level.has_meta("dressed") and a.holes.is_ready() and not a.clings.hung().is_empty():
			return true
	return false

# Off the floor again, however the zombie came to lie there.
func gets_up() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	a.timer = INF
	p.god = true
	p.position = Vector3(30, 0, 30)
	var bad := []
	var ways := {}
	for kind: String in ["walker", "runner", "spitter", "host", "brute", "summoner", "floater", "walker without legs"]:
		for lies: String in ["belly", "back", "back", "side", "sits"]: # twice on the back: four of ten roll over all the same, and once in 600 runs all seven did
			clear(a)
			a.alive = 100
			for b in get_nodes_in_group("bodies") + get_nodes_in_group("gibs"):
				b.free()
			var e = dummy(a, Vector3(16, 0, 14), kind.split(" ")[0])
			e.rotation.y = randf() * TAU
			if "without" in kind:
				e.sever(2, Vector3.UP)
				e.lose(2)
			await frames(3)
			e.limp()
			var turned: Basis = {belly = Basis(Vector3.RIGHT, -PI / 2), back = Basis(Vector3.RIGHT, PI / 2), side = Basis(Vector3.BACK, PI / 2), sits = Basis()}[lies].rotated(Vector3.UP, randf() * TAU)
			var stood: Transform3D = e.transform.translated(Vector3.UP * 0.9).affine_inverse() # as the zombie faced, or `back` was the belly half of the time
			for b in e.parts: # the whole zombie, laid down like that
				b.transform = Transform3D(turned, Vector3(16, 0.45, 14)) * (stood * b.transform)
				b.linear_velocity = Vector3.ZERO
			var hull_was := [e.hull.position.y, e.hull.shape.height]
			var health: int = e.health
			var secs := 0.0
			var jumps := 0.0
			var worst := []
			var was := []
			for i in 60 * 9:
				await physics_frame
				if e.rouse:
					ways[e.rouse.keys[0] == GetUp.SUPINE] = true
					secs += 1.0 / 60
					var now := [1, 8, 10, 7, 9].map(func(k: int) -> Vector3: return e.pieces[k].mesh.global_position if not e.pieces[k].has("gone") else Vector3.ZERO)
					if was:
						for k in now.size():
							if now[k].distance_to(was[k]) / e.size > jumps:
								jumps = now[k].distance_to(was[k]) / e.size
								worst = [k, e.rouse.n, snappedf(e.rouse.t, 0.01)]
					was = now
				elif secs > 0:
					break
			await frames(40)
			var ok: bool = e.parts.is_empty() and e.getting_up <= 0 and e.health == health and secs > (0.3 if "without" in kind or kind == "runner" else 1.0) and secs < (6.5 if kind == "brute" else 5.0) and jumps < 0.22 \
				and absf(e.position.y) < 0.2 and Vector2(e.position.x - 16, e.position.z - 14).length() < 2.5
			if "without" not in kind:
				ok = ok and (e.pieces[1].mesh.global_position.y > 1.0 * e.size) and absf(e.hull.position.y - hull_was[0]) < 0.01 and absf(e.hull.shape.height - hull_was[1]) < 0.01
			if not ok:
				bad.append([kind, lies, "%.1f s" % secs, "%.2f m at once" % jumps, worst, e.position, e.pieces[1].mesh.global_position.y, e.hull.position.y, hull_was])
	check(bad.is_empty() and ways.size() == 2, "a zombie on the floor gets up, off the belly or the back, and no part of the zombie jumps %s" % [bad.slice(0, 9)])
	# Hit while the zombie gets up
	clear(a)
	a.alive = 100
	var e = dummy(a, Vector3(16, 0, 14))
	e.limp()
	for i in 300:
		await physics_frame
		if e.rouse and e.rouse.n > 1:
			break
	check(e.rouse != null and e.hull.rotation.x > 1, "what shots meet lies on the floor as well")
	e.launch(Vector3.BACK, 7)
	await frames(3)
	check(e.rouse == null and not e.parts.is_empty() and absf(e.hull.rotation.x) < 0.01, "and the zombie can be thrown halfway up")
	await frames(60 * 7)
	check(e.parts.is_empty() and e.rouse == null and e.getting_up <= 0 and e.pieces[1].mesh.global_position.y > 1.0, "and gets up again")
	for how: String in ["leg", "ice", "butt", "loose"]:
		clear(a)
		a.alive = 100
		e = dummy(a, Vector3(16, 0, 14))
		e.limp()
		for i in 300:
			await physics_frame
			if e.rouse and e.rouse.n > 1:
				break
		match how:
			"leg":
				e.sever(2, Vector3.UP)
				e.lose(2)
				await frames(60)
				check(e.rouse == null and e.crawling and e.hull.rotation.x > 1 and e.getting_up <= 0, "without a leg the zombie stays down there and crawls")
			"ice":
				e.chill(1.0, 1, 100)
				var at: int = e.rouse.n
				await frames(60)
				check(e.frozen > 0 and e.rouse != null and e.rouse.n == at, "ice stops the zombie halfway")
				await frames(60 * 8)
				check(not is_instance_valid(e) or e.health <= 0 or e.rouse == null, "and then the zombie goes on")
			"butt":
				e.stagger(Vector3.BACK, 7)
				await frames(3)
				check(e.rouse == null and not e.parts.is_empty(), "a blow puts the zombie down again")
			"loose":
				e.loose.fill(1.0)
				e.loosened = 0.5
				await frames(60)
				check(e.loose[0] == 0, "what was hit doesn't stay stiff")
	a.free()

# Floors with a ceiling, windows and doors.
# Every church window is a picture of many pieces with lead between the pieces, and no two are alike (the user, about twelve plain squares).
func church_windows(a) -> void:
	var Stained = a.Dressing.Stained
	var bad := []
	var seen := {}
	for k: int in Stained.PICTURES.size():
		var skin: Image = Stained.draw(k)[0]
		var lead := 0
		var many := 0
		var colours := {}
		for y in Stained.TALL:
			for x in Stained.WIDE:
				if absf(x - Stained.WIDE / 2.0 + 0.5) < Stained.half(Stained.TALL - y - 0.5):
					var c := skin.get_pixel(x, y)
					many += 1
					if c.v < 0.09:
						lead += 1
					else:
						colours[int(c.h * 12) * 10 + int(c.s * 3)] = true
		seen[skin.get_data()] = true
		if lead < many * 0.18 or lead > many * 0.6 or colours.size() < 6:
			bad.append([k, lead, many, colours.size()])
	check(bad.is_empty() and seen.size() == Stained.PICTURES.size() and seen.size() >= 8, "every church window is a picture of coloured glass and lead, each another one %s" % [bad])

func through_doors() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	a.go_to_floor(2)
	a.timer = INF
	a.alive = 100
	await frames(90)
	var late := Late.new()
	late.process_priority = 1000
	a.add_child(late)
	var doors: Array = a.shell.doors.values()
	# From three metres before the door to a metre behind the door. Says when the door began to move, how near the glove and the elbow were, and how long all that took.
	var goes := func(d: Dictionary, gun: String, keys: Array, before := Callable(), turned := 0.0) -> Dictionary:
		p.guns.assign([a.Guns.make(gun)] if gun != "pair" else [a.Guns.make("pistol", 1)])
		p.loadout.equip(0)
		p.position = d.node.global_position - d.along * 3.0 + Vector3.UP * 0.05
		p.rotation.y = atan2(-d.along.x, -d.along.z) + turned
		p.camera.rotation = Vector3.ZERO
		p.velocity = Vector3.ZERO
		p.stamina = 1.0
		await frames(50)
		if before:
			await before.call()
		var t = p.threshold
		var said := {how = "", glove = 9.0, elbow = 9.0, steps = 0, on_wood = 0, off_wood = 0, slowest = 99.0, early = false, place = Callable(), back = 0}
		for key: String in keys:
			Input.action_press(key)
		for i in 200:
			await physics_frame
			await late.drawn
			var far: float = (p.position - d.node.global_position).dot(d.along)
			said.steps += int(far > -2.0)
			var glove: float = (p.limbs.palm.global_position - t.glove().origin).length()
			if t.how and is_same(t.d, d) and not t.met:
				said.early = said.early or not d.shut or absf(d.angle) > 0.01
			if t.met and is_same(t.d, d) and not said.how:
				said.how = t.how
				said.glove = glove if p.limbs.palm.visible else 9.0
				said.elbow = absf((p.limbs.arms[1][0].global_transform * Vector3(0, 0, 0.165) - d.node.global_position).dot(d.along))
				said.out = p.limbs.out
				said.place = p.limbs.place
			if said.how and t.how == "hand":
				said.on_wood += int(glove < 0.02)
				said.off_wood += int(glove >= 0.02)
			if said.how:
				said.slowest = minf(said.slowest, p.velocity.dot(d.along))
			if far > 1.0:
				break
		for key: String in keys:
			Input.action_release(key)
		for i in 60:
			await physics_frame
			said.back += int(p.limbs.palm.visible)
		said.open = not d.shut and absf(d.angle) > 1.5
		return said
	var d: Dictionary = doors[0]
	var first: Dictionary = await goes.call(d, "pistol", ["forward"])
	check(first.how == "hand" and first.open and not first.early, "walking, the player's hand opens a door, and the door waits for the hand %s" % first)
	check(first.glove < 0.03 and first.out >= 1, "the glove is on the wood as the door begins to move (%.3f m)" % first.glove)
	check(first.on_wood > 7 and first.off_wood < 3, "and the glove stays on the wood while the door swings away (%d steps, %d off the wood)" % [first.on_wood, first.off_wood])
	check(first.back < 30 and not p.limbs.palm.visible and p.hands[0].get_node("left").visible, "then the hand is back on the gun (%d steps)" % first.back)
	var again: Dictionary = await goes.call(d, "pistol", ["forward"])
	check(again.how == "" and again.steps >= first.steps - 6, "an open door needs no hand, and the way through a shut door takes no longer (%d and %d steps)" % [first.steps, again.steps])
	var runs: Dictionary = await goes.call(doors[1], "pistol", ["forward", "sprint"])
	check(runs.how == "shoulder" and runs.open and not runs.early and runs.elbow < 0.25 and runs.back < 30 and p.hands[0].get_node("left").visible, "running, the player's shoulder is at the door as the door flies open (%.2f m) %s" % [runs.elbow, runs])
	check(runs.slowest > p.SPEED * 0.9, "and the player keeps most of the speed (%.1f m/s)" % runs.slowest)
	var long: Dictionary = await goes.call(doors[2], "rifle", ["forward"])
	check(long.how == "hand" and long.glove < 0.03 and long.back < 30 and p.weapon().id == "rifle", "the right hand holds a rifle alone for that moment")
	# With no hand free the shoulder goes first, and the left hand keeps what the left hand holds
	var n := 3
	for what: String in ["pair", "bow", "minigun", "reload", "aim", "axe", "graft"]:
		var gun: String = what if what in ["pair", "bow", "minigun"] else "pistol"
		var place := [Callable()]
		var got: Dictionary = await goes.call(doors[n], gun, ["forward", "aim"] if what == "aim" else ["forward"], func() -> void:
			match what:
				"reload":
					p.weapon().ammo = 3
					p.reload_time = 2.5
					p.reloading = 2.5
				"axe":
					a.carriers.lays("axe", Transform3D(Basis(), p.position), Vector3.ZERO).taken(true)
					await frames(60)
				"graft":
					p.graft.puts_on_at_once("brute")
					await frames(20)
			place[0] = p.limbs.place)
		check(got.how == "shoulder" and got.open and got.elbow < (0.35 if what != "aim" else 0.5) and got.place == place[0], "with %s in the way the shoulder opens the door, and no hand lets go %s" % [what, got])
		if what == "axe":
			check(p.axe != null and p.holds.has("axe"), "the axe is still in the player's hand")
			p.holds.drop("axe")
			p.axe.gone()
		n += 1
	p.graft.gone()
	var backwards: Dictionary = await goes.call(doors[n], "pistol", ["back"], Callable(), PI)
	check(backwards.how == "back" and backwards.open and backwards.glove > 8, "backwards the player's back opens the door %s" % backwards)
	a.free()

func indoors() -> void:
	var church: Node3D = await new_game()
	church_windows(church)
	church.free()
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	a.go_to_floor(2)
	a.timer = INF
	a.alive = 100
	await frames(90) # until the whole floor is there
	var s = a.shell
	var ground: float = a.floor_y(2)
	check(s and s.covered.size() > 150 and s.panes.size() > 8 and s.doors.size() >= 6, "floor 2 is inside: %d panels, %d windows, %d doors" % [s.covered.size(), s.panes.size(), s.doors.size()])
	check(s.covered.keys().all(func(c: Vector2i) -> bool: return not a.stairs_of(2).cells.has_point(c)), "with the sky open over the stairs")
	var missing: Array = s.covered.keys().filter(func(c: Vector2i) -> bool: return a.level.get_meta("panels").get(c, []).is_empty())
	check(missing.is_empty(), "and something to see everywhere else (%d bare)" % missing.size())
	# Doors: the player pushes doors, doors push back, and zombies break doors.
	var cell: Vector2i = s.doors.keys()[0]
	var d: Dictionary = s.doors[cell]
	var at: Vector3 = a.cell_center(cell.x, cell.y) + Vector3.UP * (ground + 0.05)
	var stand := func(far: float) -> void:
		p.position = at - d.along * far
		p.velocity = Vector3.ZERO
		p.rotation.y = atan2(-d.along.x, -d.along.z)
		p.camera.rotation = Vector3.ZERO
	stand.call(2.0)
	await frames(20)
	check(d.shut and not a.ray(at + Vector3.UP - d.along * 1.5, at + Vector3.UP + d.along * 1.5, a.WORLD).is_empty(), "a door is shut, and hides what's behind the door")
	var lamps: Array = a.bounce.lights.filter(func(l: Variant) -> bool: return is_instance_valid(l) and l.get_parent() == a.level)
	var unseen := func() -> Array: return lamps.filter(func(l: Light3D) -> bool: return l.layers == 0)
	for i in 600: # another thread works out who sees what
		if not a.bounce.asked and unseen.call():
			break
		await physics_frame
	var behind := func(l: Light3D) -> bool: return not a.ray(p.camera.global_position, l.global_position, a.WORLD).is_empty()
	check(unseen.call().size() > 3 and unseen.call().all(behind), "lamps in other rooms aren't drawn (%d of %d), and lamps in sight are" % [unseen.call().size(), lamps.size()])
	var hues := {} # two tubes of different colours close to each other, at a hundred places: the chip pays for one light, and each colour shines at some places
	for i in 100:
		var room := preload("res://game/dressing.gd").new(a.Floors.theme(a.tower_seed, 2), i)
		room.shines(Vector3(i * 2.0, 1.9, i % 7), "2ae8ff", 2.0, 5.0)
		room.shines(Vector3(i * 2.0 + 1.2, 1.9, i % 7), "ffd02a", 2.0, 5.0)
		hues[room.lights[0][1]] = hues.get(room.lights[0][1], 0) + 1
		if room.lights.size() != 1:
			hues.both = 0
	check(hues.size() == 2 and hues.values().min() > 25, "tubes of two colours take turns in lighting the room %s" % hues)
	Input.action_press("forward")
	await frames(60)
	Input.action_release("forward")
	check(unseen.call().all(behind), "and once the door is open, the lamps behind the door are drawn")
	check((p.position - at).dot(d.along) > 1.0 and not d.shut, "the player just walks through the door")
	var swung := func(o: Dictionary, way: Vector3) -> bool: # both halves are on the far side
		return o.leaves.all(func(l: Node3D) -> bool: return (l.global_transform * Vector3(s.DOOR.x / 2, 1, 0) - o.node.global_position).dot(way) > 0.8)
	check(swung.call(d, d.along), "and the door opens the way the player is going")
	for k in 2:
		var o: Dictionary = s.doors.values()[2 + k]
		var way: Vector3 = o.along * (1 - k * 2)
		p.position = o.node.global_position - way * 2.0 + Vector3.UP * 0.05
		p.rotation.y = atan2(-way.x, -way.z)
		p.velocity = Vector3.ZERO
		await frames(10)
		Input.action_press("forward")
		await frames(60)
		Input.action_release("forward")
		check(swung.call(o, way), "from either side (%.2f)" % o.angle)
	p.position = at + d.along * 3
	await frames(60 * 5)
	check(not d.shut and absf(d.angle) > 1.6 and d.shape.disabled, "and the door stays open behind the player (%.2f)" % d.angle)
	var runs = dummy(a, at - d.along * 2.0)
	runs.speed = 2.0
	await frames(100)
	check(not d.broken and (runs.position - at).dot(d.along) > -0.5, "zombies just come through an open door")
	clear(a)
	a.alive = 100
	cell = s.doors.keys()[1]
	d = s.doors[cell]
	at = a.cell_center(cell.x, cell.y) + Vector3.UP * (ground + 0.05)
	var z = dummy(a, at - d.along * 2.0)
	z.speed = 2.0
	p.position = at + d.along * 2.2
	var hits := 0
	for i in 60 * 6:
		await physics_frame
		hits += int(absf(d.speed) > 0.5)
		if d.broken:
			break
	check(d.broken and hits > 5, "a zombie hammers on the door until the door breaks (%d steps)" % hits)
	await frames(60)
	check((z.position - at).dot(d.along) > -0.8, "and comes in")
	# A zombie nailed to a door comes off the door
	var nailed: Vector2i = s.doors.keys()[12]
	var nailed_door: Dictionary = s.doors[nailed]
	var side: Vector3 = nailed_door.along.cross(Vector3.UP) * 0.7
	var hung = dummy(a, nailed_door.node.global_position - nailed_door.along * 0.45 + side)
	hung.limp()
	hung.health = 10
	hung.hurt(10)
	for b in hung.parts:
		b.linear_velocity = Vector3.ZERO
	hung.parts[0].position = nailed_door.node.global_position - nailed_door.along * 0.35 + side + Vector3.UP * 1.3
	hung.parts[0].freeze = true
	await frames(10)
	check(hung.parts[0].freeze, "a zombie hangs on a door")
	s.open_door(nailed, nailed_door.along, 3.0)
	await frames(5)
	check(not is_instance_valid(hung) or not hung.parts or not hung.parts[0].freeze, "and comes down when the door opens, also near the door's edge")
	# Nothing of a broken door stays standing in the frame, where the rest would look like a shut door
	clear(a)
	a.alive = 100
	var stands := []
	for turn in 2:
		for c: Vector2i in s.doors.keys().slice(2 + turn * 4, 6 + turn * 4):
			s.break_door(c, s.doors[c].along * (1 - turn * 2))
		await frames(60 * 4) # the last push against a wedged piece comes after 2.85 s, and then the piece still has to fall
		for g in get_nodes_in_group("gibs"):
			for c: Vector2i in s.doors:
				var off: Vector3 = g.position - s.doors[c].node.global_position
				var far := off.dot(s.doors[c].along)
				if absf(far) < 0.4 and (off - s.doors[c].along * far - Vector3.UP * off.y).length() < 0.8 and off.y > 0.7: # a piece may lean on the wall beside the frame
					stands.append([c, off, g.basis.y.y, g.linear_velocity.length()])
	check(stands.is_empty(), "nothing of a broken door stays up in the frame %s" % [stands.slice(0, 4)])
	# The ceiling
	clear(a)
	a.alive = 100
	var above: Vector2i = s.covered.keys().filter(func(c: Vector2i) -> bool: return s.plan[c] == "." and c.distance_to(cell) > 4)[0]
	var under: Vector3 = a.cell_center(above.x, above.y) + Vector3.UP * ground
	p.position = under + Vector3.UP * 0.05
	await frames(40)
	check(a.cover > 0.3, "the floor is darker and quieter under the ceiling (%.2f)" % a.cover)
	p.guns.assign([a.Guns.make("revolver")])
	p.loadout.equip(0)
	await frames(40)
	p.camera.rotation.x = 1.4
	var many: int = s.covered.size()
	for i in 8:
		p.shots.shoot(p.weapon())
		p.loadout.fill(p.weapon())
		await frames(20)
	check(s.covered.size() < many and s.covered.size() > many - 4, "shots bring a panel down (%d of %d)" % [many - s.covered.size(), many])
	many = s.covered.size()
	var bang: Vector2i = s.covered.keys().filter(func(c: Vector2i) -> bool: return s.plan[c] == "." and c.distance_to(above) > 5)[0]
	a.blast(a.cell_center(bang.x, bang.y) + Vector3.UP * (ground + 2.5), 5.0, 100)
	check(s.covered.size() < many, "and explosions tear the ceiling open (%d)" % (many - s.covered.size()))
	# A zombie that ends up on top of the ceiling comes down with the ceiling
	var on_top: Vector2i = s.covered.keys().filter(func(c: Vector2i) -> bool: return s.plan[c] == "." and s.covered.has(c + Vector2i.RIGHT) and s.covered.has(c + Vector2i.DOWN))[3]
	var high = dummy(a, a.cell_center(on_top.x, on_top.y) + Vector3.UP * (ground + 4.4))
	await frames(2)
	high.limp()
	high.thrown = true
	await frames(60 * 6)
	check(is_instance_valid(high) and high.parts.is_empty() and high.position.y < ground + 0.5, "no zombie stays on top of the ceiling, where the player would never find the zombie (%.1f m up)" % (high.position.y - ground))
	clear(a)
	a.alive = 100
	# Windows: a flying zombie goes through the window, and a window is the way off the tower.
	var pane: Dictionary = s.panes.filter(func(w: Dictionary) -> bool: return not w.broken and a.map.get(a.cell_of(w.at - w.out * 3), " ") in ".S" and a.map.get(a.cell_of(w.at - w.out * 5), " ") in ".S")[0]
	var here: Vector3 = s.to_global(pane.at)
	p.position = here - pane.out * 5
	p.position.y = ground + 0.05
	var flown = dummy(a, here - pane.out * 2.5 - Vector3.UP * (here.y - ground))
	await frames(5)
	var before: int = a.score
	flown.throw_to([here, here + pane.out * 15], 100, false)
	await frames(100)
	check(pane.broken and (not is_instance_valid(flown) or flown.position.y < ground - 3), "a thrown zombie goes through the window, and down")
	# A zombie falls in
	clear(a)
	a.alive = 0
	var came := {}
	p.position = under + Vector3.UP * 0.05
	a.to_spawn = 50
	for i in 40:
		s.warn(p.position)
		s.loosens = 0
		var panels: int = s.covered.size()
		var shut_panes: int = s.panes.filter(func(w: Dictionary) -> bool: return not w.broken).size()
		a.spawn_enemy("walker")
		came.roof = came.get("roof", 0) + int(s.covered.size() < panels)
		came.window = came.get("window", 0) + int(s.panes.filter(func(w: Dictionary) -> bool: return not w.broken).size() < shut_panes)
		await frames(20)
	await frames(60 * 4)
	var astray := []
	for i in 15: # a zombie in a window has to climb down first, past everybody else
		astray = get_nodes_in_group("enemies").filter(func(e) -> bool: return e.health > 0 and (absf(e.position.y - ground) > 0.5 and e.rising <= 0 and not e.parts) and e.position.distance_to(p.position) > 3) # in such a crowd one stands on the windowsill and hits you from there
		if not astray:
			break
		await frames(60)
	check(came.roof > 5 and astray.is_empty(), "zombies come through the ceiling (%s), and get up %s" % [came, astray.map(func(e): return e.position)])
	# A KABOOM takes the roof off
	clear(a)
	a.alive = 100
	many = s.covered.size()
	a.kaboom()
	await frames(60 * 8)
	check(many > 100 and s.covered.is_empty() and s.panes.all(func(w: Dictionary) -> bool: return w.broken), "a KABOOM takes the whole roof off (%d panels)" % many)
	await frames(60 * 5)
	# And the player gets out of the inside floor again
	p.god = true
	clear(a)
	a.to_spawn = 0
	for i in 40:
		a.bleeds.takes(p.position, 1.0)
	a.floor_cleared()
	await frames(60 * 4)
	a.enter_next()
	await frames(10)
	check(a.wave == 3 and (a.shell == null) == not a.Floors.is_inside(a.tower_seed, 3), "and on the next floor you're somewhere else")
	var light := [a.bounce.part, a.bounce.fall.get_shader_parameter("gives")]
	var read: PackedInt64Array = a.bounce.walls # what another thread may be reading right now
	var had := read.duplicate()
	a.bounce.moves_in(3)
	check(read == had and had.size() == a.bounce.CELLS, "and a new floor leaves the old list of walls alone, because another thread may still be reading that list")
	check(light == [a.bounce.part, a.bounce.fall.get_shader_parameter("gives")], "the light that bounces knows that floor, and not the floor below")
	for i in 60 * 20: # until the stairs have closed, and the tower reaches up to under this floor
		if not a.leaving:
			break
		await physics_frame
	var shape: Array = a.ground_plan(a.tower_seed, 3)
	check(a.bleeds.plan == shape and a.bleeds.count > 10, "and the blood of the floor below runs down the tower's wall as the tower is now, not through the air (%d streaks)" % a.bleeds.count)
	a.free()

# Cloth, tape and chains in the wind (flutter.gd): the same for everybody, few things to draw, and an explosion blows everything away and lets everything swing back.
func hangings() -> void:
	var a: Node3D = await new_game()
	var there := []
	var same := true
	for n: int in [1, 2, 3, 7]:
		var twice := []
		for again in 2:
			a.go_to_floor(n)
			while not a.Mason.site_of(a.level).done:
				await physics_frame
			var all: Array = a.level.find_children("*", "MultiMeshInstance3D", true, false).filter(func(m: Node) -> bool: return m.material_override == a.Flutter.look())
			twice.append([all.size(), all.reduce(func(sum: int, m: Node) -> int: return sum + m.multimesh.instance_count, 0), all.map(func(m: Node) -> AABB: return m.custom_aabb)])
		same = same and twice[0] == twice[1]
		there.append([twice[0][0], twice[0][1]])
	check(same and there.all(func(t: Array) -> bool: return t[0] > 0 and t[0] < 24 and t[1] > 40 and t[1] < 5000), "things hang in the wind on every kind of floor, in the same places each time, as few things to draw %s" % [there])
	a.go_to_floor(1)
	await frames(30)
	var calm: float = a.flutter.strong
	a.explode(a.player.position + Vector3(4, 1, 0), 4)
	var pushed := [0.0, 0.0]
	for i in 100:
		await physics_frame
		var now: float = a.flutter.pushes[0][1] if a.flutter.pushes else 0.0
		pushed = [maxf(pushed[0], now), minf(pushed[1], now)]
	check(calm > 0.05 and pushed[0] > 3 and pushed[1] < -0.1 and a.flutter.pushes.is_empty(), "an explosion blows everything away, everything swings back, and then only the wind is left %s" % [pushed])
	var wears := [0, 0, 0]
	for i in 150: # until there was one of each
		if i >= 30 and wears[1] > 5 and wears[2] > 3 and wears[0] > 0:
			break
		var e = dummy(a, Vector3(6 + i % 6 * 2, 0, 24 + i / 6 % 5))
		if not e.rags:
			wears[0] += 1
			continue
		var on: int = 0 if e.rags.get_parent() == e.pieces[0].mesh else 1
		wears[1 + on] += 1
		if on == 1 and wears[2] == 1:
			e.sever(1, Vector3.UP)
			check(not e.rags.is_visible_in_tree(), "the hair goes with the head")
	check(wears[1] > 5 and wears[2] > 3 and wears[0] > 0, "many zombies have rags or hair that hang in the wind, never both %s" % [wears])
	a.free()

func floors() -> void:
	await way_up()
	var a: Node3D = await new_game()
	var bad := []
	var seen := {}
	var themes := {}
	var shells := {}
	var count := 0
	var others := 0
	for tower in range(1, 201):
		a.tower_seed = tower * 2477
		for n: int in [1, 2, 3, 4, 5, 6, 8, 11, 14, 17, 20, 43]:
			count += 1
			a.Floors.picked.clear()
			if tower % 2 and n > 1 and n % 5: # the one you can climb to instead
				a.Floors.picked[n] = a.Floors.other_way(a.tower_seed, n)
				others += int(a.Floors.plan_of(a.tower_seed, n) == a.Floors.picked[n].plan)
			var map: Dictionary = a.Floors.generate(a.tower_seed, n)
			seen["".join(map.values())] = true
			themes[a.Floors.theme(a.tower_seed, n).name] = true
			a.use_map(n)
			var all: Rect2i = a.Floors.area(a.tower_seed, n)
			var ok: bool = map.size() == all.get_area()
			ok = ok and map == a.Floors.make(a.tower_seed, n) and "H" in map.values()
			for x in range(a.Floors.landing(n).position.x, a.Floors.landing(n).end.x):
				for y in range(a.Floors.landing(n).position.y, a.Floors.landing(n).end.y):
					ok = ok and map.get(Vector2i(x, y), " ") in ". P" # the edge may be right behind the landing
			for x in range(a.Floors.lane(n).position.x, a.Floors.lane(n).end.x):
				for y in range(a.Floors.lane(n).position.y, a.Floors.lane(n).end.y):
					ok = ok and map[Vector2i(x, y)] == "."
			for c in 9: # and always room for the coffins too
				ok = ok and map[Vector2i(1 + c, 13) if n % 2 else Vector2i(8 + c, 2)] == "."
			ok = ok and a.Floors.theme(a.tower_seed, n).name != a.Floors.theme(a.tower_seed, n + 1).name
			shells[a.Floors.shell(a.tower_seed, n)] = shells.get(a.Floors.shell(a.tower_seed, n), 0) + 1
			if a.Floors.is_inside(a.tower_seed, n):
				var over: Dictionary = a.Floors.covered(a.tower_seed, n)
				ok = ok and over.size() > 200 and "D" in map.values() and over.keys().all(func(c): return map[c] != " ")
			for st in a.STAIRS:
				for x in st.cells.size.x + 2:
					for y in st.cells.size.y + 2:
						ok = ok and not a.grid.is_point_solid(st.cells.position + Vector2i(x - 1, y - 1))
			for s in a.spawns:
				for g in [stairs_foot(a, n), stairs_foot(a, n + 1)]: # up, and back to where you came in
					ok = ok and a.path(s, g)[-1] == a.cell_of(g)
			for x in range(all.position.x, all.end.x):
				for y in range(all.position.y, all.end.y):
					var here: Vector3 = a.cell_center(x, y) + Vector3.UP * a.floor_y(n)
					ok = ok and a.spawns.any(func(s): return s.distance_to(here) > 10)
			if not ok:
				bad.append([a.tower_seed, n])
	a.Floors.picked.clear()
	check(bad.is_empty() and others == 900, "%d generated floors are all fair and climbable, %d floors the other way %s" % [count, others, bad.slice(0, 5)])
	check(seen.size() > count * 0.99, "floors are different (%d of %d unique)" % [seen.size(), count])
	check(themes.size() == a.Floors.THEMES.size() and shells.size() == 3 and shells.rig > count / 7, "every theme turns up, and no floor looks like the next one (%s)" % [shells])

	var ours := corners(Transform2D(0, Vector2(a.COLS, a.ROWS) * a.CELL / 2), Vector2.ONE * (a.Floors.REACH * a.CELL + 2) * 2)
	var inside := []
	for tower in range(1, 201):
		a.city.list.clear()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["city", tower])
		a.city.skyline(rng)
		for house: Array in a.city.list:
			if absf(house[1].x - a.city.middle.x) < 120 and absf(house[1].z - a.city.middle.z) < 120 \
				and Geometry2D.intersect_polygons(ours, corners(Transform2D(-house[2], Vector2(house[1].x, house[1].z)), Vector2(house[0].x, house[0].z))):
				inside.append([tower, house[0]])
	check(inside.is_empty(), "no neighbour reaches into our tower (%d do) %s" % [inside.size(), inside.slice(0, 3)])
	a.free()

func corners(at: Transform2D, size: Vector2) -> PackedVector2Array:
	return at * PackedVector2Array([-size / 2, Vector2(size.x, -size.y) / 2, size / 2, Vector2(-size.x, size.y) / 2])

# The way up has to be free, from the first step to the head room over the last step: the girders under the crane's floor went right through the stairs (2026-12-29).
# Builds floors of many towers and looks at every box, once for the stairs that come up through the hole in that floor, and once for the stairs that lead up from there.
func way_up() -> void:
	var a: Node3D = await new_game()
	var bad := {}
	var many := 0
	var plans := {}
	for k in 24:
		for n: int in [7, 2 + k]:
			var tower: int = [99695, 1, 861501][k] if k < 3 else k * 2477
			if n == 7 and k > 2:
				continue
			a.tower_seed = tower
			a.Floors.picked.clear()
			if k % 2 and n > 1 and not a.Floors.one_way(n, tower):
				a.Floors.picked[n] = a.Floors.other_way(tower, n)
			var site = a.mason.ask(n)
			site.finish(k % 5 == 0) # the scenery takes long, and stays away from the stairs anyway (kept_clear)
			plans[a.Floors.plan_of(tower, n)] = true
			many += 1
			for of: Array in [[n - 1, -a.FLOOR_H], [n, 0.0]]:
				for what: String in on_the_stairs(a, site.root, of[0], of[1]) if of[0] != a.Floors.LIFT else []: # the stairs are broken there
					bad.get_or_add("%s, %s" % [a.Floors.plan_of(tower, n), what], []).append("%d:%d" % [tower, n])
			site.root.free()
			await process_frame
	for what: String in bad:
		print("WRONG in the way on the stairs: %s, on %s" % [what, bad[what].slice(0, 4)])
	check(bad.is_empty() and plans.size() > 7, "nothing stands or hangs in the way on any stairs (%d floors, %d plans)" % [many, plans.size()])
	a.free()

# Every box and every solid thing of a floor that reaches into the room a player needs on the stairs up from floor n. low: how high floor n is, seen from the floor.
func on_the_stairs(a, root: Node3D, n: int, low: float) -> Array:
	var up: int = a.stairs_of(n).up
	var hole: Rect2 = a.stairwell(n)
	var room: Array[AABB] = []
	for i in a.STEPS + 2: # two more on the floor up there. Behind the two a wall may stand, with a pot of flowers before the wall
		var z: float = (hole.position.y if up > 0 else hole.end.y) + up * i * hole.size.y / a.STEPS
		var high: float = minf(i + 1, a.STEPS) * a.FLOOR_H / a.STEPS + 0.05
		room.append(AABB(Vector3(hole.position.x + 0.15, low + high, minf(z, z + up * hole.size.y / a.STEPS)), Vector3(hole.size.x - 0.3, 2.0, hole.size.y / a.STEPS)))
	var whole := AABB(room[0])
	for r in room:
		whole = whole.merge(r)
	var found := {}
	var looks := func(at: Transform3D, size: Vector3, what: Node) -> void:
		var box := at * AABB(-size / 2, size)
		if not box.intersects(whole):
			return
		var back := at.affine_inverse()
		if room.any(func(r: AABB) -> bool: return box.intersects(r) and (back * r).intersects(AABB(-size / 2, size))):
			var from: Node = what
			while from != root and not from.get_script():
				from = from.get_parent()
			found["%s %s, %.1f m up" % ["solid" if what is CollisionShape3D else "box", from.get_script().resource_path.get_file() if from != root else "of the floor", box.get_center().y - low]] = true
	for m: Node in root.find_children("*", "Node3D", true, false):
		var at := Transform3D()
		var from: Node = m
		while from != root:
			if from is Node3D:
				at = from.transform * at
			from = from.get_parent()
		if m is MultiMeshInstance3D and m.has_meta("boxes"):
			for b: Array in m.get_meta("boxes"):
				looks.call(at * b[0].orthonormalized(), b[1] * b[0].basis.get_scale(), m)
		elif m is MeshInstance3D and m.mesh is BoxMesh:
			looks.call(at.orthonormalized(), m.mesh.size * at.basis.get_scale(), m)
		elif m is CollisionShape3D and m.shape is BoxShape3D and not m.disabled and m.get_parent() is StaticBody3D and m.get_parent().collision_layer & (a.WORLD | a.GRATE):
			looks.call(at.orthonormalized(), m.shape.size, m)
	return found.keys()

# Church windows right through the wall: glass that breaks, light on both sides, and a way through for the player and the enemies. And what else the player vaults over (hurdle.gd).
func vaults() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	a.Floors.picked.clear()
	a.tower_seed = 126785
	a.go_to_floor(4)
	a.timer = INF
	for k in 600:
		if a.level.has_meta("dressed"):
			break
		await physics_frame
	await frames(20)
	clear(a)
	a.alive = 100
	var up: Vector3 = a.level.global_position
	var all: Dictionary = a.shell.saints
	check(all.size() > 9, "a church has %d windows right through the walls, of %d cells of wall" % [all.size(), a.map.values().count("#")])
	var bad := all.keys().filter(func(c: Vector2i) -> bool:
		var pane: Vector3 = a.cell_center(c.x, c.y) + up + Vector3.UP * 2.0
		var out: Vector3 = all[c].out
		return not a.ray(pane - out * 1.6, pane + out * 1.6, a.WORLD).is_empty() or a.ray(pane - out * 1.6 + Vector3.DOWN * 1.2, pane + out * 1.6 + Vector3.DOWN * 1.2, a.WORLD).is_empty() \
			or a.holes.whole(c).count(0) < 16 or all[c].glass.size() < 5)
	check(bad.is_empty(), "each window is open in the middle, solid below, and has glass %s" % [bad.slice(0, 4)])
	var lit := all.values().filter(func(s: Dictionary) -> bool: return s.lights.size() == 2).size()
	check(lit * 3 > all.size(), "and throws colours on the floor on both sides (%d of %d)" % [lit, all.size()])
	var cell: Vector2i = all.keys().filter(func(c: Vector2i) -> bool: return a.shell.saints[c].lights.size() == 2)[0]
	var one: Dictionary = all[cell]
	var pane: Vector3 = a.cell_center(cell.x, cell.y) + up + Vector3.UP * 2.0
	var before := func(far: float, high: float) -> void:
		p.velocity = Vector3.ZERO
		p.position = pane - one.out * far + Vector3.DOWN * 1.95
		p.rotation.y = atan2(-one.out.x, -one.out.z)
		p.camera.rotation.x = high
	before.call(3.0, 0.13)
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	await frames(60)
	check(not one.broken and cell not in a.holes.tunnels, "the glass is whole, and nobody crawls through")
	var looks: Node3D = dummy(a, pane + one.out * 3.0 + Vector3.DOWN * 2.0)
	looks.find_way(p.position)
	check(not looks.sees, "nor sees the player through the picture")
	var lights: Array = one.lights.duplicate()
	Input.action_press("shoot")
	await frames(3)
	Input.action_release("shoot")
	await frames(10)
	check(one.broken and lights.all(func(l: Variant) -> bool: return not is_instance_valid(l)) and a.holes.tunnels.get(cell, [0, 0, 9])[2] == 2, "a shot breaks the glass, the colours on the floor go out, and enemies may crawl through %s" % [a.holes.tunnels.get(cell)])
	check(cell in a.shell.broken()[6], "and a friend who comes later hears of that")
	looks.position = pane + one.out * 3.0 + Vector3.DOWN * 2.0
	looks.find_way(p.position)
	check(looks.sees, "now an enemy sees the player")
	clear(a)
	# Whole glass holds a player who walks, and one who has only just begun to run. A player at full speed goes through, and a blade breaks the glass (the user, 2026-12-31)
	var whole: Array = all.keys().filter(func(c: Vector2i) -> bool: return not all[c].broken)
	for how: String in ["walks", "starts", "runs", "scythe"]:
		var other: Vector2i = whole.pop_back()
		var window: Dictionary = all[other]
		var glass: Vector3 = a.cell_center(other.x, other.y) + up + Vector3.UP * 2.0
		p.velocity = window.out * (7.5 if how == "runs" else 0.0)
		p.position = glass - window.out * (1.9 if how == "runs" else 2.2 if how == "scythe" else 0.5) + Vector3.DOWN * (0.8 if how == "runs" else 1.95 if how == "scythe" else 0.98)
		p.rotation.y = atan2(-window.out.x, -window.out.z)
		p.camera.rotation.x = 0.0
		if how == "scythe":
			p.guns.assign([a.Guns.make("scythe")])
			p.loadout.equip(0)
			await frames(50)
			Input.action_press("shoot")
		else:
			Input.action_press("forward")
			if how != "walks":
				Input.action_press("sprint")
		await frames(40)
		for key: String in ["forward", "sprint", "shoot"]:
			Input.action_release(key)
		var side: float = (p.position - glass).dot(window.out)
		if how == "scythe":
			check(window.broken, "the scythe breaks church glass")
		elif how == "runs":
			check(window.broken and side > 0.4, "a player at full speed goes through the glass (%.2f)" % side)
		else:
			check(not window.broken and side < -0.35, "the glass holds a player who %s (%.2f)" % [how, side])
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	await frames(30)
	# Space, in all the ways
	var goes := func(run: bool, secs: float) -> Dictionary:
		var said := {how = "", onto = false, first = 0.0, both = 9.0}
		var h = p.hurdle
		Input.action_press("forward")
		if run:
			Input.action_press("sprint")
		var pressed := false
		for k in int(secs * 60):
			await physics_frame
			if not pressed and (run and p.velocity.length() > 5 or not run and k > 1):
				var hit: Dictionary = a.ray(p.position + Vector3.UP * 0.6, p.position + Vector3.UP * 0.6 - p.basis.z * 1.1, a.WORLD)
				if hit or not run:
					Input.action_press("jump")
					pressed = true
			elif pressed:
				Input.action_release("jump")
			if h.how:
				said.how = h.how
				said.onto = h.onto
				if not said.onto and h.t / h.long < h.leaves: # one boot goes ahead of the other
					var ahead: float = (p.limbs.feet[0].at - p.limbs.feet[1].at).dot(h.out)
					said.first = maxf(said.first, ahead)
			elif said.how and not run:
				break
		for key: String in ["forward", "sprint", "jump"]:
			Input.action_release(key)
		await frames(30)
		return said
	before.call(1.75, 0.0)
	await frames(10)
	var said: Dictionary = await goes.call(false, 1.6)
	check(said.how == "vault" and (p.position - pane).dot(one.out) > 0.9 or said.onto, "the player gets through the window %s" % [said])
	# Space half a second too early, and beside the middle (the user, 2026-12-31: Space had to be timed very precisely)
	var gets := {}
	for run: bool in [false, true]:
		for early: float in [1.3, 1.7, 2.1, 2.5]:
			for aside: float in [-0.5, 0.0, 0.35]:
				before.call(3.6, 0.0)
				p.position += one.out.cross(Vector3.UP) * aside
				p.stamina = 1.0
				await frames(6)
				Input.action_press("forward")
				if run:
					Input.action_press("sprint")
				var took := 0
				while took < 150 and (p.position - pane).dot(one.out) < 1.2:
					await physics_frame
					took += 1
					if (pane - p.position).dot(one.out) < early + 1:
						Input.action_press("jump")
					if (pane - p.position).dot(one.out) < early + 0.5:
						Input.action_release("jump")
				for key: String in ["forward", "sprint", "jump"]:
					Input.action_release(key)
				if took >= 150:
					gets["%s, Space %.1f m before the wall, %.2f m aside" % ["runs" if run else "walks", early, aside]] = (p.position - pane).snappedf(0.1)
				await frames(20)
	check(gets.is_empty(), "24 jumps at a window, early and beside the middle, all end behind the window %s" % [gets])
	# A window with holes in the sill: the player still gets through, and nothing hangs over nothing (the user, 2026-12-31)
	var cracked: Array = all.keys().filter(func(c: Vector2i) -> bool: return c != cell and a.holes.may_fall(c)).slice(0, 7)
	var stuck := []
	var shelves := 0
	var left_of := []
	for k in cracked.size():
		var s: Dictionary = all[cracked[k]]
		var glass: Vector3 = a.cell_center(cracked[k].x, cracked[k].y) + up + Vector3.UP * 2.0
		a.shell.break_saint(cracked[k], s.out)
		for n in 3 if k % 2 else 2:
			a.holes.hits(glass - s.out * (1.0 - n * 0.55) + s.out.cross(Vector3.UP) * (0.35 * (k % 3 - 1)) + Vector3.DOWN * (1.15 + 0.2 * (n % 2)), 0.3 + 0.05 * k, s.out)
		await frames(20)
		if a.map[cracked[k]] != "#":
			continue
		left_of.append(s.teeth.keys())
		for i in 64:
			var block: int = i % 8 + 8 * (3 + 16 * (i / 8))
			shelves += int(a.holes.gone.has(cracked[k]) and a.holes.gone[cracked[k]][block] == 1 and a.holes.gone[cracked[k]][block + 8] == 2 and a.holes.blocks.get_pixelv(a.holes.dot(cracked[k], block + 8)).r < 0.5)
		for run: bool in [false, true]:
			p.velocity = Vector3.ZERO
			p.stamina = 1.0
			p.position = glass - s.out * 3.0 + Vector3.DOWN * 1.95
			p.rotation.y = atan2(-s.out.x, -s.out.z)
			p.camera.rotation.x = 0.0
			await frames(6)
			Input.action_press("forward")
			if run:
				Input.action_press("sprint")
			var took := 0
			while took < 150 and (p.position - glass).dot(s.out) < 1.2:
				await physics_frame
				took += 1
				if (glass - p.position).dot(s.out) < 2.3:
					Input.action_press("jump")
				if (glass - p.position).dot(s.out) < 1.8:
					Input.action_release("jump")
				if took % 50 == 0: # once more, from the rubble
					Input.action_press("jump")
			for key: String in ["forward", "sprint", "jump"]:
				Input.action_release(key)
			if took >= 150:
				stuck.append([k, run, (p.position - glass).snappedf(0.1)])
			await frames(20)
	check(cracked.size() > 3 and stuck.is_empty(), "%d windows with holes in the sill let the player through %s" % [cracked.size(), stuck])
	check(shelves == 0, "and no top of a sill hangs where the wall below is gone (%d)" % shelves)
	check(left_of.any(func(l: Array) -> bool: return l.size() < 5) and left_of.any(func(l: Array) -> bool: return l.size() > 1), "glass stays in whole stone, and goes with the stone %s" % [left_of])
	var crates: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "c" and [-3, -2, -1, 1, 2, 3].all(func(k: int) -> bool: return a.map.get(c + Vector2i(k, 0)) == "."))
	if crates.is_empty():
		crates = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "c" and [-2, -1, 1, 2].all(func(k: int) -> bool: return a.map.get(c + Vector2i(k, 0)) == "."))
	var top: Vector3 = a.cell_center(crates[0].x, crates[0].y) + up
	for run: bool in [true, false]:
		p.velocity = Vector3.ZERO
		p.position = top + Vector3(-4.4 if run else -1.5, 0.05, 0)
		p.rotation.y = -PI / 2
		p.camera.rotation.x = 0.0
		await frames(20)
		said = await goes.call(run, 1.5)
		if run:
			check(said.how == "vault" and not said.onto and p.position.x > top.x + 1.0 and said.first > 0.35, "out of a run the player goes right over a crate, one leg ahead of the other (%.2f m) %s" % [said.first, said])
		else:
			check(said.how == "vault" and said.onto and absf(p.position.y - top.y - a.CRATE_H) < 0.1 and p.is_on_floor(), "slowly the player gets up onto the crate %s %s" % [said, p.position - top])
	p.position = top + Vector3(-1.5, 0.05, 0)
	await frames(20)
	Input.action_press("jump")
	await frames(4)
	Input.action_release("jump")
	check(p.hurdle.how == "" and p.velocity.y > 1, "and Space alone is a jump, as ever")
	await frames(60)
	# What is left of a broken door never swings through a wall, or through a saint on the wall (the user, 2026-12-31)
	var near_of := func(c: Vector2i) -> Array:
		var all_boxes := []
		for k in 9:
			all_boxes.append_array(a.level.get_meta("walls", {}).get(c + Vector2i(k % 3 - 1, k / 3 - 1), []))
		return all_boxes
	var hinged: Array = a.shell.doors.keys().filter(func(c: Vector2i) -> bool: return not a.shell.doors[c].broken and a.shell.left_hanging(c) >= 0)
	var through := []
	for k in hinged.size():
		a.shell.break_door(hinged[k], a.shell.doors[hinged[k]].along * (1 - k % 2 * 2))
	for step in 60 * 5:
		await physics_frame
		if step % 5 == 0:
			for c: Vector2i in hinged:
				var d: Dictionary = a.shell.doors[c]
				if d.hangs >= 0 and a.Shell.meets_stone(d, d.hangs, d.angle * 0.97, near_of.call(c)):
					through.append([c, step, snappedf(d.angle, 0.01), d.room])
	check(hinged.size() > 1 and through.is_empty(), "%d torn leaves swing and come to rest without going through a wall %s" % [hinged.size(), through.slice(0, 4)])
	# The wall with the window falls
	var other: Vector2i = all.keys().filter(func(c: Vector2i) -> bool: return not all[c].broken and a.holes.may_fall(c))[0]
	a.holes.falls(other, all[other].out)
	await frames(30)
	check(a.map[other] == "." and all[other].broken and a.ray(a.cell_center(other.x, other.y) + up + Vector3(0, 0.6, 0) - all[other].out * 1.4, a.cell_center(other.x, other.y) + up + Vector3(0, 0.6, 0) + all[other].out * 1.4, a.WORLD).is_empty(), "a wall with a window comes down with the glass")
	a.free()
