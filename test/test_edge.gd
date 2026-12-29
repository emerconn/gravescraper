extends "res://test/test_fps.gd"
# Going over the edge and hanging there (edge.gd), and the zombies that come for the player (tread.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_edge.gd -- ledge    With the name of a function at the end, only that function.

const Wreck := preload("res://game/wreck.gd")

const PARTS := { # the suite was the longest of all, so there are two
	false: ["not_by_walking", "past_lamps", "over_edge", "how_long", "in_every_hand", "enemy_boots", "by_the_ankle", "up_over_enemies", "whole_crowd", "the_brute", "from_below", "on_your_leg", "caught", "holes"],
	true: ["short_scene", "letting_go", "in_the_middle", "the_fall", "everywhere"]}
func _initialize() -> void:
	var a: Node3D = await new_game(true)
	a.timer = INF
	clear(a)
	var began := Time.get_ticks_msec()
	for part: String in Array(OS.get_cmdline_user_args()).filter(has_method) if OS.get_cmdline_user_args().size() > 1 else PARTS[OS.get_cmdline_user_args() == PackedStringArray(["ledge2"])]:
		await call(part, again if again else a, (again if again else a).player)
		print("TIME ", part, " ", (Time.get_ticks_msec() - began) / 1000)
	if again:
		again.free()
	else:
		a.free()
	await finish()

func you(a, p, at := Vector3(18, 0, 20)) -> void:
	if p.edge.how:
		p.edge.ends()
	stand_at(a, p, at)
	a.alive = 50
	p.fall.how = ""
	p.fall.steady = 0.0
	p.down = false
	p.stamina = 1.0
	p.winded = false
	p.safe = -1.0
	p.max_health = 100
	p.edge.grip = 1.0
	p.edge.flung_for = 0.0
	p.edge.left_at = Vector3.ZERO
	p.edge.steady = 0.0
	p.edge.pinned = 0.0
	p.edge.owed = 0
	a.hud.known = {swung = 9} # that hint comes before all the others
	if p.guns[0].id != "pistol" or p.guns.size() > 1:
		p.guns.assign([a.Guns.make("pistol")])
		p.loadout.equip(0)

func tap(key: String, n := 2) -> void:
	Input.action_press(key)
	await frames(n)
	Input.action_release(key)

# At the nearest edge, looking out over the edge.
func at_edge(a, p, far := 0.3) -> Dictionary:
	you(a, p)
	await frames(2)
	var there: Array = p.edge.nearest()
	p.position = there[0] - there[1].off * far
	p.rotation.y = atan2(-there[1].off.x, -there[1].off.z)
	await frames(3)
	return there[1]

func hang_there(a, p) -> Dictionary:
	var e := await at_edge(a, p)
	p.edge.goes(e, "blow")
	await frames(50)
	p.safe = -1.0
	p.edge.looks = 0.0
	p.edge.scene = -1.0
	return e

func one(a, p, x: float, kind := "walker", health := 100000):
	var e = dummy(a, p.edge.inside(x) - p.edge.off * 0.8, kind)
	e.health = health
	e.max_health = health
	e.speed = 1.5
	return e

# Steps don't take you over, whichever way you face and however fast you go.
func not_by_walking(a, p) -> void:
	var tried := 0
	var over := []
	for n: int in [1, 3, 4, 8]:
		if n > 1:
			a.go_to_floor(n)
			a.timer = INF
			a.to_spawn = 0
			await frames(4)
		var all := []
		for c: Vector2i in a.map:
			for way: Vector2i in a.Floors.WAYS:
				if a.map[c] in ".S" and a.map.get(c + way, " ") == " ":
					all.append([c, way])
		for k in 8:
			var rim: Array = all[k * all.size() / 8]
			var out := Vector3(rim[1].x, 0, rim[1].y)
			clear(a)
			a.alive = 50
			p.god = true
			p.position = a.cell_center(rim[0].x, rim[0].y) - out * 0.6 + Vector3.UP * a.level.position.y
			p.velocity = Vector3.ZERO
			p.stamina = 1.0
			p.winded = false
			p.rotation.y = atan2(-out.x, -out.z) + PI * (k % 2)
			await frames(2)
			var key: String = "back" if k % 2 else "forward"
			Input.action_press(key)
			if k % 2 == 0:
				Input.action_press("sprint")
			await frames(50)
			Input.action_release(key)
			Input.action_release("sprint")
			tried += 1
			if p.edge.how or p.position.y < a.level.position.y - 0.5:
				over.append([n, rim])
				if p.edge.how:
					p.edge.ends()
	check(over.is_empty() and tried == 32, "walking, sprinting and backing into %d edges never takes you over %s" % [tried, over])
	a.go_to_floor(1)
	a.timer = INF
	a.to_spawn = 0
	await frames(4)

# There are lamps on the parapet: the player goes over beside a lamp, never through the lamp, and no zombie stands there with the lamp's post through the chest.
func past_lamps(a, p) -> void:
	var asked := 0
	var found := 0
	var through := []
	for n: int in [1, 3]:
		if n > 1:
			a.go_to_floor(n)
			a.timer = INF
			a.to_spawn = 0
			await frames(4)
		clear(a)
		a.alive = 50
		for post: Vector3 in a.level.get_meta("posts", []):
			for way: Vector2i in a.Floors.WAYS:
				var out := Vector3(way.x, 0, way.y)
				var foot: Vector3 = (a.level.position + post) * Vector3(1, 0, 1) + Vector3.UP * a.level.position.y - out * 0.3
				var c := Vector2i(floori((foot.x - out.x * 0.5) / a.CELL), floori((foot.z - out.z * 0.5) / a.CELL))
				if not p.edge.stands(c, 0) or a.map.get(c + way, " ") != " ":
					continue
				for off: float in [-0.5, 0.0, 0.3]:
					asked += 1
					var e: Dictionary = p.edge.find(foot - out * 0.3 + out.cross(Vector3.UP) * off, out)
					if e:
						found += 1
						if absf(a.builder.post_by(e.foot, out)) < p.edge.POST - 0.01:
							through.append([n, post, off])
	check(asked > 10 and found > asked / 2 and through.is_empty(), "beside a lamp there's still a way over the edge (%d of %d), and never through the lamp %s" % [found, asked, through])
	a.go_to_floor(1)
	a.timer = INF
	a.to_spawn = 0
	await frames(4)

# What does.
func over_edge(a, p) -> void:
	var e := await at_edge(a, p)
	p.hurt(20, p.position - e.off)
	await frames(30)
	check(p.edge.how == "", "an ordinary blow doesn't take you over")
	e = await at_edge(a, p, 1.2)
	p.velocity += e.off * 10 + Vector3.UP * 3.6
	await frames(40)
	check(p.edge.how == "over" or p.edge.hangs(), "the fist of a brute does, from more than a metre away")
	await frames(50)
	check(p.edge.hangs() and p.limbs.out >= 1 and p.holds.one_hand(), "and you hang there by your left hand")
	var here: Vector3 = p.camera.global_position
	check((here - p.edge.top(p.edge.s)).dot(e.off) > 0.15 and here.y < p.edge.top(p.edge.s).y and a.is_roof(p.position), "your eyes are outside and under the rim, and the rest of the game finds you on the roof")
	check(p.collision_layer == 0 and a.path(Vector3(18, 0, 20), p.position).size() > 1, "nothing bumps into you there, and there's a way to you")
	var arm: float = p.camera.global_position.distance_to(p.limbs.palm.global_position)
	check(arm < 0.95 and p.limbs.arms[1][0].visible, "your hand is on the end of your arm (%.2f m from your eyes)" % arm)

	e = await at_edge(a, p, 0.9)
	await tap("dodge")
	await frames(30)
	check(p.edge.how == "", "C goes backwards, away from the edge")
	var fell := []
	var stopped := 0
	for far: float in [0.6, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5]:
		for turn: float in [PI, PI / 2]: # with the player's back to the edge, and along the edge
			e = await at_edge(a, p, far)
			p.rotation.y += turn
			Input.action_press("back" if turn == PI else "right")
			await tap("dodge")
			await frames(4)
			Input.action_release("back")
			Input.action_release("right")
			for i in 30:
				await frames(1)
				stopped += int(p.edge.stopped and turn == PI and i > 3 and p.dodging <= 0.06 and p.dodging > 0.03)
			if p.edge.how:
				fell.append([far, turn])
	check(fell.is_empty(), "a dodge backwards or sideways never does %s" % [fell])
	check(stopped > 2, "the stone holds you, and you feel how close that was (%d)" % stopped)
	# Cornered, with the player's back to the edge, or right in front of the edge: Space
	a.debt.climbing.clear()
	for turn: float in [0.0, PI]:
		e = await at_edge(a, p, 0.1)
		p.rotation.y += turn
		var key := "forward" if turn == 0 else "back"
		Input.action_press(key)
		await frames(50)
		check(p.edge.how == "" and p.grabs.tag() == "", "%s, against the parapet, and with no enemy after the player no tag sends the player over the edge: %s" % [key, p.grabs.tag()])
		dummy(a, p.position - e.off * 4)
		await frames(2)
		check(p.edge.how == "" and p.grabs.tag().begins_with("[SPACE] Over the edge"), "but when zombies have the player cornered there, the tag says there's a way out: %s" % p.grabs.tag())
		clear(a)
		await tap("jump")
		await frames(30)
		Input.action_release(key)
		check(p.edge.how != "" and p.edge.why == "jump", "and Space takes the player over the edge")
	e = await at_edge(a, p, 1.0)
	Input.action_press("forward")
	await tap("dodge")
	await frames(26)
	Input.action_release("forward")
	check(p.edge.how != "" and p.edge.why == "dodge", "a dodge at the edge takes the player over")
	e = await at_edge(a, p, -0.05)
	Input.action_press("forward")
	await tap("dodge")
	await frames(26)
	Input.action_release("forward")
	check(p.edge.how == "", "but not if you stand against the parapet already")
	e = await at_edge(a, p, 0.4)
	Input.action_press("forward")
	await frames(6)
	await tap("jump")
	await frames(30)
	Input.action_release("forward")
	check(p.edge.how != "" and p.edge.why == "jump", "a jump at the edge takes the player over")
	e = await at_edge(a, p, 0.0)
	await tap("jump")
	await frames(40)
	check(p.edge.how == "", "jumping on the spot doesn't")
	e = await at_edge(a, p, 0.2)
	p.fall.knocked(e.off * 8)
	check(p.edge.how == "over" and p.edge.why == "push" and p.fall.how == "", "a friend runs into you")
	e = await at_edge(a, p, 0.2)
	a.explode(p.position - e.off * 1.5 + Vector3.UP, 4.0)
	check(p.edge.how == "over", "so does a blast beside you")
	e = await at_edge(a, p, 0.2)
	a.explode(p.position - e.off * 1.0 + Vector3.UP, 2.6)
	check(p.edge.how == "", "but not what a small gun does")
	p.edge.steady = 1.0
	p.velocity += e.off * 10 + Vector3.UP * 3.6
	await frames(40)
	check(p.edge.how == "", "and nothing does right after you've climbed up")
	e = await at_edge(a, p, 3.5)
	a.explode(p.position - e.off * 1.5 + Vector3.UP, 4.0)
	check(p.edge.how == "", "but not in the middle of the roof")
	e = await at_edge(a, p, 0.8)
	p.fall.struck(-e.off)
	check(p.edge.how == "over" and p.edge.why == "gale" and p.fall.how == "", "and the wind of a KABOOM")
	await frames(60)
	p.fall.struck(-e.off)
	check(p.edge.hangs() and p.fall.how == "", "whose fire then rolls over your head")
	e = await at_edge(a, p, 0.2)
	p.suit = null
	p.safe = 0

# How long you can, going along, and up again.
func how_long(a, p) -> void:
	var e := await hang_there(a, p)
	var secs := 0
	while p.edge.hangs() and secs < 60 * 40:
		await frames(1)
		secs += 1
	check(secs > 60 * 18 and secs < 60 * 26, "you can hang still for some 20 seconds (%.1f)" % (secs / 60.0))
	e = await hang_there(a, p)
	p.endless = true
	secs = 0
	p.camera.rotation.x = 1.2
	Input.action_press("shoot")
	while p.edge.hangs() and secs < 60 * 40:
		if secs % 20 == 0:
			Input.action_release("shoot")
		elif secs % 20 == 2:
			Input.action_press("shoot")
		p.weapon().ammo = 8
		await frames(1)
		secs += 1
	Input.action_release("shoot")
	p.endless = false
	check(secs > 60 * 13 and secs < 60 * 20, "somewhat shorter if you keep shooting a pistol (%.1f)" % (secs / 60.0))
	e = await hang_there(a, p)
	p.guns.assign([a.Guns.make("minigun")])
	p.loadout.equip(0)
	p.endless = true
	secs = 0
	Input.action_press("shoot")
	while p.edge.hangs() and secs < 60 * 40:
		p.weapon().ammo = 100
		await frames(1)
		secs += 1
	Input.action_release("shoot")
	p.endless = false
	check(secs > 60 * 5 and secs < 60 * 12, "and hardly half as long with a minigun (%.1f)" % (secs / 60.0))
	e = await hang_there(a, p)
	var high: float = p.edge.eyes.y
	var near: float = p.limbs.palm.global_position.distance_to(p.edge.foot)
	p.edge.grip = 0.05
	await frames(60)
	check(p.edge.eyes.y < high - 0.1 and p.edge.worn() > 0.8, "as the grip goes, the player's hand slides, the player sinks and the player's heart pounds")
	e = await hang_there(a, p)
	p.rotation.y = atan2(e.off.x, e.off.z)
	var from: float = p.edge.s
	var at: Vector3 = p.position
	Input.action_press("right")
	await frames(100)
	Input.action_release("right")
	await frames(30)
	check(p.edge.s > from + 0.9 and (p.position - at).dot(p.basis.x) > 0.5, "D takes you along to the right (%.1f m)" % (p.edge.s - from))
	p.rotation.y += PI
	from = p.edge.s
	Input.action_press("right")
	await frames(40)
	Input.action_release("right")
	await frames(30)
	check(p.edge.s < from - 0.3, "and with the player's back to the wall the keys go the other way")
	for k in 40: # to the end of the edge
		p.edge.grip = 1.0
		Input.action_press("left")
		await frames(26)
	Input.action_release("left")
	await frames(30)
	check(p.edge.hangs() and p.edge.goes_on(p.edge.cell_at(p.edge.s), 0), "you can't go along any further than the stone does")
	p.edge.grip = 1.0
	for keys: Array in [["left"], ["right", "forward"], ["left", "back"], ["left", "right"]]: # Space counts whatever else the player holds down (the user)
		for after: int in [3, 14]: # also in the middle of a hold to the side
			e = await hang_there(a, p)
			for key: String in keys:
				Input.action_press(key)
			await frames(after)
			await tap("jump")
			await frames(28)
			check(p.edge.how == "up", "Space pulls the player up while the player holds %s (%d)" % [" and ".join(keys), after])
			for key: String in keys:
				Input.action_release(key)
			await frames(80)
	e = await hang_there(a, p)
	p.edge.grip = 0.5
	check(p.grabs.tag().begins_with("[SPACE]"), "the tag says how you get up: %s" % p.grabs.tag())
	await tap("jump")
	await frames(20)
	check(p.edge.how == "up", "Space pulls you up")
	await frames(70)
	check(p.edge.how == "" and p.is_on_floor() and absf(p.position.y - a.level.position.y) < 0.1 and p.collision_layer == a.PLAYER and p.collision_mask == p.MEETS and not p.holds.has("edge") and a.is_roof(p.position), "and there you stand")
	await frames(30)
	check(absf(p.head.position.y - p.EYES) < 0.25 and Vector2(p.head.position.x, p.head.position.z).length() < 0.3 and not p.limbs.place.is_valid(), "with the player's head and both hands back in place")
	check(p.edge.grip < 0.8, "your arm needs a while to rest")

func in_every_hand(a, p) -> void:
	var bad := []
	for id: String in a.Guns.ALL:
		if id == "bow" or id == "scythe":
			continue
		var e := await hang_there(a, p)
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		p.loadout.fill(p.weapon())
		p.camera.rotation.x = 1.2
		await frames(50)
		var ammo: int = p.weapon().ammo
		await tap("shoot", 4)
		await frames(20)
		if p.weapon().ammo >= ammo or not p.edge.hangs():
			bad.append(id)
	check(bad.is_empty(), "every gun fires in one hand while you hang %s" % [bad])
	await hang_there(a, p)
	var had: Array = p.kit.have.duplicate()
	p.kit.have[0] = "drone"
	await tap("kit1")
	await frames(3)
	check(p.kit.how == "" and p.edge.hangs(), "what's in your pockets stays there")
	p.kit.have.assign(had)
	await tap("dodge")
	check(p.dodging <= 0, "and there's nothing to dodge with")

func until(what: Callable, secs: float) -> bool:
	for i in int(secs * 60):
		if what.call():
			return true
		await frames(1)
	return false

func enemy_boots(a, p) -> void:
	await hang_there(a, p)
	var health: int = p.health
	var e = one(a, p, 0.3)
	check(await until(func() -> bool: return p.edge.above.size() == 1, 3), "the zombies come to the player at the edge")
	var w = p.edge.above[0]
	w.stands = true
	check(await until(func() -> bool: return w.mood == "lifts", 5) and e.position.y > p.edge.foot.y + p.edge.high - 0.15, "a zombie climbs onto the stone and lifts a boot")
	var warned := 0
	while w.mood == "lifts" and warned < 200:
		await frames(1)
		warned += 1
	check(warned >= 36, "the player sees the boot for %.2f seconds" % (warned / 60.0))
	var grip: float = p.edge.grip
	await frames(12)
	check(p.health < health and p.edge.grip < grip - 0.1, "the boot lands on the player's hand, and the stamp costs grip and health")
	check(p.edge.stood_on() and p.edge.blocked() and not p.edge.pull_up(), "and the player can't get up while the zombie is there")
	p.health = 100
	check(await until(func() -> bool: return w.mood == "lifts" and w.t > 0.25, 6), "again")
	health = p.health
	p.rotation.y = atan2(p.edge.off.x, p.edge.off.z)
	await tap("left" if w.x > p.edge.s else "right", 3)
	check(await until(func() -> bool: return w.mood == "looms", 2) and p.health == health, "take the hand away and the zombie stamps on stone")
	check(await until(func() -> bool: return w.mood == "lifts" and w.t > 0.2, 8), "the zombie comes after the player")
	e.wound(7, Vector3.ZERO, 40)
	e.hurt(30000)
	await frames(3)
	check(w.mood == "falls", "a shot while the zombie stands on one leg, and the zombie goes over the player")
	var tag: int = e.get_instance_id()
	check(await until(func() -> bool: return not is_instance_id_valid(tag) or p.edge.below.size() > 0, 6), "and down into the street")
	if p.edge.below:
		p.edge.below[0].drops()
	await frames(90)
	# Bent over the edge
	await hang_there(a, p)
	e = one(a, p, 0.24)
	w = p.edge.Tread.new(p.edge, e, 0.24, false)
	p.edge.above.append(w)
	health = p.health
	check(await until(func() -> bool: return p.health < health, 7) and w.mood in ["draws", "leans"], "one who lies over the stone claws at your face")
	e.max_health = 100
	e.health = 100
	w.was = 100
	e.hurt(200, true)
	await frames(2)
	check(e.parts.size() > 0 and w not in p.edge.above.filter(func(o) -> bool: return o.still()), "shot there, the zombie is a body")
	tag = e.get_instance_id()
	check(await until(func() -> bool: return not is_instance_id_valid(tag) or instance_from_id(tag).position.y < p.edge.foot.y - 3, 4), "that slides over the edge and falls past you")
	# Zombies that only stand near the edge
	await hang_there(a, p)
	health = p.health
	for k in 5:
		one(a, p, -2.0 + k * 0.4)
	p.max_health = 100000
	p.health = 100000
	p.edge.grip = 1.0
	var most := 0
	for i in 60 * 6:
		await frames(1)
		p.edge.grip = maxf(p.edge.grip, 0.6)
		most = maxi(most, p.edge.above.filter(func(o) -> bool: return o.stands).size())
	check(p.edge.above.size() <= 5 and most <= 2 and p.edge.hangs(), "never more than two up on the stone (%d there in all)" % p.edge.above.size())
	clear(a)
	await frames(2)
	var near_brute = dummy(a, p.position - p.edge.off * 1.2, "brute")
	p.safe = 0
	health = p.health
	p.edge.grip = 1.0
	p.hurt(40, near_brute.position)
	check(p.edge.hangs() and p.edge.grip < 0.95 and health == p.health, "a fist out of the player's sight makes the stone jump under the player's hand, and does nothing else")
	p.edge.ends()

func by_the_ankle(a, p) -> void:
	await hang_there(a, p)
	var cash: int = a.cash
	var e = one(a, p, 0.3, "walker", 100)
	await until(func() -> bool: return p.edge.above.size() == 1, 3)
	var w = p.edge.above[0]
	w.stands = true
	await until(func() -> bool: return w.mood == "looms", 4)
	var grip: float = p.edge.grip
	check("ankle" not in p.grabs.tag(), "while the zombie stands on both feet the tag doesn't promise an ankle: %s" % p.grabs.tag())
	await tap("use")
	check(p.edge.taken == w and w.mood == "tugged", "F only makes the zombie sway")
	await frames(40)
	check(p.edge.taken == null and w.mood == "looms" and p.edge.grip < grip - 0.04, "and your hand has been off the stone for nothing")
	check(await until(func() -> bool: return w.mood == "lifts" and w.t > 0.2, 5) and "ankle" in p.grabs.tag(), "with a boot in the air the tag offers the ankle: %s" % p.grabs.tag())
	grip = p.edge.grip
	await tap("use")
	check(p.edge.taken == w and w.mood == "pulled" and p.edge.grip < grip - 0.06, "F takes the zombie's ankle, and the zombie's whole weight hangs on the player's arm")
	w.hangs_on = false
	var nearest := 9.0
	var hand := 9.0
	for i in 50:
		await frames(1)
		if is_instance_valid(e) and e.pieces[1].node:
			nearest = minf(nearest, e.pieces[1].mesh.global_position.distance_to(p.camera.global_position))
			if p.edge.taken and w.t > 0.15 and w.t < 0.3:
				hand = minf(hand, p.limbs.palm.global_position.distance_to(e.pieces[7 + w.foot * 2].node.global_transform * Vector3(0, -0.2, 0)))
	check(hand < 0.25, "the player's hand is really on the ankle (%.2f m)" % hand)
	check(nearest < 0.75, "the zombie's face goes past the player's face (%.2f m)" % nearest)
	check(p.edge.hangs() and p.edge.taken == null, "and your hand is back on the stone")
	var tag: int = e.get_instance_id()
	check(await until(func() -> bool: return not is_instance_id_valid(tag), 5) and a.cash == cash and p.edge.owed >= 50 and p.edge.owed <= 200, "off the roof the zombie goes, and the player is paid for the zombie once ($%d)" % p.edge.owed)
	p.edge.pull_up()
	await frames(80)
	check(p.edge.how == "" and a.cash >= cash + 50 and p.edge.owed == 0, "when you're on your feet again")
	await hang_there(a, p)
	e = one(a, p, 0.24, "walker", 100)
	w = p.edge.Tread.new(p.edge, e, 0.24, false)
	p.edge.above.append(w)
	await until(func() -> bool: return w.mood == "leans" and w.t > 0.6, 4)
	await tap("use")
	w.hangs_on = false
	check(p.edge.taken == w, "and a zombie that lies over the stone goes by the arm")
	tag = e.get_instance_id()
	check(await until(func() -> bool: return not is_instance_id_valid(tag), 6) and p.edge.hangs(), "the same way")

# With a crowd waiting up there Space swings the player up over the zombies, boots first, and the zombies give the player room (the user couldn't get back up).
func up_over_enemies(a, p) -> void:
	await hang_there(a, p)
	check(not p.edge.expected(), "nobody there")
	await tap("jump")
	check(p.edge.how == "up" and not p.edge.vaults, "and you climb, as always")
	check(await until(func() -> bool: return p.edge.how == "", 2) and p.safe > 1.2, "with a moment before anybody can hurt you (%.1f)" % p.safe)
	for how: String in ["crowd", "leg", "boot"]:
		clear(a)
		await hang_there(a, p)
		a.hud.known = {}
		p.health = 100
		var all := []
		for k in 9:
			var e = dummy(a, p.edge.inside(-1.8 + k % 5 * 0.9) - p.edge.off * (0.7 + k / 5 * 1.0))
			e.health = 300
			e.max_health = 300
			e.speed = 1.7
			e.set_physics_process(true)
			all.append(e)
		await until(func() -> bool: return p.edge.above.size() >= 2, 4)
		if how == "leg":
			p.edge.below.append(p.edge.Tread.new(p.edge, all[8], p.edge.s, false))
			p.edge.below[0].takes_your_leg()
			await frames(10)
		elif how == "boot":
			await until(func() -> bool: return p.edge.stood_on(), 8)
		check(p.edge.expected() and p.edge.hangs(), "%s: the zombies wait for the player" % how)
		p.edge.looks = 0.0
		p.edge.scene = -1.0
		p.health = 100
		check(p.edge.says() == "[SPACE] Swing up over the enemies" or how != "crowd", "and the tag says what to do (%s)" % p.edge.says())
		var faces: float = {crowd = atan2(-p.edge.off.x, -p.edge.off.z) + 0.3, leg = atan2(p.edge.off.x, p.edge.off.z) + 0.8, boot = atan2(p.edge.off.x, p.edge.off.z) - 0.5}[how] # looking out over the city, or in, aside
		p.rotation.y = faces
		var in_there: Vector3 = -p.edge.off
		var edge_at: Vector3 = p.edge.top(p.edge.s)
		var grip: float = p.edge.grip
		await tap("jump")
		var longest := 0.0
		var out := 0.0
		var secs := 0.0
		while secs < 4 and (p.edge.how or p.flight.how):
			await frames(1)
			secs += 1.0 / 60
			if p.edge.swung >= 0:
				longest = maxf(longest, p.camera.global_position.distance_to(p.limbs.palm.global_position))
				out = maxf(out, (p.camera.global_position - edge_at).dot(-in_there))
		check(secs < 2.4 and p.edge.how == "" and p.flight.how == "", "%s: %.1f s, and you're up there" % [how, secs])
		await frames(8) # the zombies are thrown one after another
		check(longest < 1.05 and out > 0.5, "out over the street on the end of your arm (%.2f m out, %.2f m of arm)" % [out, longest])
		check((p.position - edge_at).dot(in_there) > 1.2 and a.is_roof(p.position), "well away from the edge (%.1f m)" % (p.position - edge_at).dot(in_there))
		check(absf(angle_difference(p.rotation.y, faces)) < 0.03, "and you still look where you looked (%.0f degrees off)" % rad_to_deg(angle_difference(p.rotation.y, faces)))
		if how != "crowd":
			var went: Vector3 = (p.position - edge_at) * Vector3(1, 0, 1)
			var side: float = went.dot(p.edge.off.cross(Vector3.UP).normalized()) * signf((-p.basis.z).dot(p.edge.off.cross(Vector3.UP)))
			check(side > 0.2, "and went that way (%.1f m aside)" % side)
		check(grip - p.edge.grip < 0.4, "the swing costs the player some grip")
		var near: int = a.near(p.position, 2.0).filter(func(e) -> bool: return e.health > 0 and not e.thrown and not e.parts and not e.clutch).size()
		var down: int = all.filter(func(e) -> bool: return not is_instance_valid(e) or e.thrown or e.parts or e.health <= 0 or e.position.y < -1).size()
		check(near == 0 and down >= 3, "nobody within two metres, %d zombies down" % down)
		await frames(120)
		check(p.health == 100, "and for two seconds nobody touches you (%d)" % p.health)
		check(a.hud.learnt("swung") == 1, "learnt")
	# From everywhere: you always end up on your feet, on a floor
	var bad := []
	var tried := 0
	var plain: Dictionary = a.Floors.generate(a.tower_seed, 1) # the tests' own (new_game), which only the last eleven floors remember
	for n: int in [1, 3, 8, 16]:
		clear(a)
		a.go_to_floor(n)
		a.timer = INF
		a.to_spawn = 0
		await frames(4)
		clear(a)
		a.alive = 50
		var edges := []
		for c: Vector2i in a.map:
			for way: Vector2i in a.Floors.WAYS:
				if a.map[c] == "." and a.map.get(c + way, " ") == " ":
					edges.append([c, way])
		for k in 9:
			var rim: Array = edges[k * edges.size() / 9]
			var out := Vector3(rim[1].x, 0, rim[1].y)
			you(a, p, a.cell_center(rim[0].x, rim[0].y) + out * 0.5 + Vector3.UP * a.level.position.y)
			await frames(2)
			var e: Dictionary = p.edge.find(p.position, out)
			if not e or not p.edge.goes(e, "blow"):
				continue
			await frames(50)
			p.edge.looks = 0.0
			p.edge.scene = -1.0
			if p.edge.room() == Vector3.INF or not p.edge.hangs():
				continue
			tried += 1
			var zombie = dummy(a, p.edge.inside(p.edge.s) - out * 1.2)
			await frames(2)
			p.edge.swings_up()
			if not await until(func() -> bool: return p.edge.how == "" and p.flight.how == "" and p.is_on_floor(), 5) or not a.is_roof(p.position) or absf(p.position.y - a.level.position.y) > 3.4:
				bad.append([n, rim, p.edge.how, p.flight.how, p.position])
			zombie.free()
	check(tried > 14 and bad.is_empty(), "from %d edges you always get back on your feet %s" % [tried, bad])
	a.Floors.made[a.Floors.key_of(a.tower_seed, 1)] = plain
	a.go_to_floor(1)
	a.timer = INF
	a.to_spawn = 0
	await frames(4)

# Zombies that can't stand on the stone, or that spit.
func whole_crowd(a, p) -> void:
	await hang_there(a, p)
	var e = one(a, p, 0.4)
	e.sever(2, Vector3.DOWN)
	e.lose(2)
	e.toppling = 0.0
	e.crawling = true
	p.health = 100
	check(await until(func() -> bool: p.edge.grip = 1.0; return p.health < 100, 12) and e.crawling and p.edge.above.size() == 1 and not p.edge.above[0].stands, "a zombie without a leg crawls over the stone, and claws at the player")
	p.edge.pull_up()
	p.edge.ends()
	await frames(60)
	check(e.clutch == null and e.position.y < p.edge.foot.y + 0.3 and e.crawling, "and crawls on when you're gone")
	await hang_there(a, p)
	e = one(a, p, 0.3, "spitter")
	check(await until(func() -> bool: p.edge.grip = 1.0; return p.edge.above.size() == 1 and p.edge.above[0].mood == "brews", 9), "a spitter comes over the edge and brews something")
	var w = p.edge.above[0]
	p.health = 100
	check("[A / D]" in p.grabs.tag() or "[F]" in p.grabs.tag(), "and the tag says what to do: %s" % p.grabs.tag())
	check(await until(func() -> bool: return w.mood == "runs" and w.t > 0.6, 3) and p.health < 100, "the acid runs down on the player (%d)" % p.health)
	check(await until(func() -> bool: p.edge.grip = 1.0; return w.mood == "brews" and w.t > w.ACID.brews * 0.6, 8), "again")
	p.health = 100
	p.rotation.y = atan2(p.edge.off.x, p.edge.off.z)
	await tap("left", 3)
	await until(func() -> bool: return w.mood == "leans", 3)
	check(p.health == 100, "and past you, if you move (%d)" % p.health)
	# A zombie that lies too far away crawls along the edge
	await hang_there(a, p)
	e = one(a, p, 0.95)
	w = p.edge.Tread.new(p.edge, e, 0.95, false)
	p.edge.above.append(w)
	check(await until(func() -> bool: p.edge.grip = 1.0; return absf(w.x - p.edge.s) < 0.65, 9), "a zombie that lies too far away crawls along the stone (%.2f m)" % absf(w.x - p.edge.s))
	p.edge.ends()

# Leaning out (ledge.gd) with a zombie behind the player, and the zombies that climb up the outside of the tower (debt.gd).
func from_below(a, p) -> void:
	a.debt.climbing.clear() # nobody you threw off before this hangs there
	var e := await at_edge(a, p, 0.1)
	Input.action_press("forward")
	await frames(70)
	check(p.ledge.over > 0.9 and p.grabs.tag() == "", "you lean out, and nothing tells you to go on: %s" % p.grabs.tag())
	await frames(300)
	check(p.ledge.over > 0.9 and p.grabs.tag().begins_with("[SPACE] Over the edge"), "until you've looked down there for a while: %s" % p.grabs.tag())
	p.safe = -1
	p.hurt(5, p.position - e.off)
	Input.action_release("forward")
	await frames(60)
	check(p.edge.hangs(), "a zombie hits the player who leans out, and over the player goes")
	e = await at_edge(a, p, 0.1)
	Input.action_press("forward")
	await frames(70)
	await tap("jump")
	await frames(60)
	Input.action_release("forward")
	check(p.edge.hangs() and p.edge.why == "jump" and p.edge.eyes.y < p.edge.top(0).y, "Space out there takes you over as well")
	var z = one(a, p, 0.2)
	z.lands_at = p.edge.way_up()[0]
	z.ground = z.lands_at.y
	z.rising = z.RISE
	z.vaults = p.edge.off
	a.debt.starts_below(z)
	check(await until(func() -> bool: p.edge.grip = 1.0; return p.edge.below.size() == 1, 12) and p.edge.below[0].e == z and z.below == 0, "one who climbs up the wall under you takes hold of your boot")
	await frames(30)
	check(z.position.y < p.edge.eyes.y - 1 and z.position.is_finite() and z.vaults == Vector3.ZERO, "and hangs there")
	for k in 4:
		await tap("melee")
		await frames(40)
	check(p.edge.below.is_empty() and p.edge.hangs(), "until the player kicks the zombie off")
	# And any zombie that comes to the floor meanwhile
	clear(a)
	a.wave = 6
	var from_wall := 0
	var strange := []
	for i in 24:
		a.spawn_enemy(["walker", "runner", "spitter", "host", "brute", "crow", "floater", "summoner"][i % 8])
		z = get_nodes_in_group("enemies")[-1]
		from_wall += int(z.below > 0)
		if z.below > 0 and z.kind not in ["walker", "runner", "spitter", "host"]:
			strange.append(z.kind)
	p.edge.grip = 1.0
	await frames(120)
	check(from_wall > 1 and strange.is_empty() and p.edge.how != "", "some new zombies climb up to the player, and only the plain kinds (%d of 24, %s)" % [from_wall, strange])
	clear(a)
	a.wave = 1
	p.edge.sent_off()
	await frames(4)
	# Zombies the player threw off, on the wall under the player
	a.debt.owe(6)
	p.edge.grip = 1.0
	await frames(90)
	check(a.debt.climbing.size() >= 5 and a.debt.climbing.any(func(r) -> bool: return r.body and r.body.visible), "the player sees the thrown-off zombies, on the way up")
	p.edge.pull_up()
	await frames(100)
	check(p.edge.how == "" and p.is_on_floor(), "and up")
	a.debt.climbing.map(func(r): if r.body: r.body.queue_free())
	a.debt.climbing.clear()

func the_brute(a, p) -> void:
	await hang_there(a, p)
	var first = one(a, p, 0.3)
	await until(func() -> bool: return p.edge.above.size() == 1 and p.edge.above[0].mood == "looms", 5)
	var e = one(a, p, 0.2, "brute")
	check(await until(func() -> bool: p.edge.grip = 1.0; return p.edge.above.any(func(w) -> bool: return w.heavy), 8), "a brute comes to the edge")
	var w = p.edge.above.filter(func(o) -> bool: return o.heavy)[0]
	check(await until(func() -> bool: return w.mood == "hulks", 4) and not p.edge.above.any(func(o) -> bool: return o.e == first and o.mood != "falls"), "the brute leans over the stone on both fists, and a zombie that stood there goes over")
	if p.edge.below:
		p.edge.below[0].drops()
	var head: Vector3 = e.pieces[1].mesh.global_position
	check(head.y > p.edge.top(0).y and (head - p.edge.top(0)).dot(p.edge.off) > -0.5, "the player sees the brute's head (%.2f m over the stone)" % (head.y - p.edge.top(0).y))
	p.health = 100
	p.safe = -1
	check(await until(func() -> bool: p.edge.grip = 1.0; return w.mood == "raises", 5), "the brute lifts a fist")
	var warned := 0
	while w.mood == "raises" and warned < 200:
		await frames(1)
		warned += 1
	await frames(10)
	check(warned > 45 and p.health < 90 and p.edge.grip < 0.9, "the player sees the fist for %.2f seconds, and the fist lands on the player's hand" % (warned / 60.0))
	check(await until(func() -> bool: p.edge.grip = 1.0; return w.mood == "raises" and w.t > 0.5, 6), "again")
	p.health = 100
	p.rotation.y = atan2(p.edge.off.x, p.edge.off.z)
	await tap("left", 3)
	check(await until(func() -> bool: return w.mood == "hangs", 2) and p.health == 100, "take the hand away, and all the brute's weight goes after the fist")
	for o in p.edge.below:
		o.drops()
	await frames(10)
	check("[F]" in p.grabs.tag(), "the tag: %s" % p.grabs.tag())
	await tap("use")
	check(w.mood == "pulled", "and F drags the brute over")
	var tag: int = e.get_instance_id()
	check(await until(func() -> bool: return not is_instance_id_valid(tag), 6) and p.edge.hangs(), "300 kilos, past you, into the street")
	p.edge.ends()

# Acid that a friend's spitter spits hits a zombie standing over the player, and fire from a grate.
func caught(a, p) -> void:
	await hang_there(a, p)
	var e = one(a, p, 0.3)
	await until(func() -> bool: return p.edge.above.size() == 1 and p.edge.above[0].mood == "looms", 6)
	var o = a.Enemy.Orb.new()
	o.arena = a
	o.at_enemies = true
	o.ours = false
	o.position = e.position + Vector3.UP - p.edge.off * 3
	o.velocity = p.edge.off * 12
	a.game.add_child(o)
	await frames(40)
	check(not is_instance_valid(o) and p.edge.hangs(), "acid hits a zombie standing over the player")
	await hang_there(a, p)
	e = one(a, p, 0.3)
	await until(func() -> bool: return p.edge.above.size() == 1 and p.edge.above[0].mood == "looms", 6)
	p.edge.above[0].smarts()
	check(e.health < 100000, "and so does fire")
	p.edge.ends()

func on_your_leg(a, p) -> void:
	await hang_there(a, p)
	var all := []
	for k in 2:
		var e = one(a, p, 0.3)
		var w = p.edge.Tread.new(p.edge, e, 0.3, true)
		w.mood = "looms"
		w.pivot = p.edge.top(0.3) + Vector3.UP * 0.7
		w.goes_over()
		w.hangs_on = true
		all.append(w)
		check(await until(func() -> bool: return p.edge.below.size() == k + 1, 3), "one gets hold of %s" % ["your leg", "the legs of the first"][k])
	var grip: float = p.edge.grip
	await frames(60)
	check(grip - p.edge.grip > 0.09, "with two zombies on the leg the player's arm gives out three times as fast (%.2f a second)" % (grip - p.edge.grip))
	check(not p.edge.pull_up() and "[V]" in p.grabs.tag(), "you can't get up like that, and the tag says V")
	p.health = 100
	p.edge.grip = 1.0
	check(await until(func() -> bool: p.edge.grip = 1.0; return all[0].rung > 1.9, 12), "the zombie climbs up the player's leg")
	check(await until(func() -> bool: p.edge.grip = 1.0; return p.health < 100, 4), "and bites")
	check(all[0].e.position.y < p.edge.eyes.y - 1.0 and all[1].e.position.y < all[0].e.position.y - 0.7, "the zombies hang under the player, one below the other")
	var heads := all.map(func(w) -> Array: return [w.e, w.e.pieces[1].get("cells", w.e.pieces[1].solid).count(1)])
	for k in 4:
		await tap("melee")
		await frames(40)
	check(p.edge.below.is_empty() and p.edge.hangs(), "the player's boot in the zombie's face, and both zombies are gone")
	check(heads.all(func(h: Array) -> bool: return not is_instance_valid(h[0]) or h[0].pieces[1].has("gone") or h[0].pieces[1].get("cells", h[0].pieces[1].solid).count(1) == h[1]), "and the boot took no block out of a head")
	# Shot off
	await hang_there(a, p)
	var e = one(a, p, 0.3)
	var w = p.edge.Tread.new(p.edge, e, 0.3, true)
	w.mood = "looms"
	w.pivot = p.edge.top(0.3) + Vector3.UP * 0.7
	w.goes_over()
	w.hangs_on = true
	await until(func() -> bool: return p.edge.below.size() == 1, 3)
	for i in [3, 5]:
		e.sever(i, Vector3.DOWN)
		e.lose(i)
	await frames(4)
	check(p.edge.below.is_empty() or not p.edge.below[0].still(), "without arms the zombie can't hold on")
	p.edge.ends()

# All that can come between.
func in_the_middle(a, p) -> void:
	p.edge.owed = 0
	for when: String in ["over", "hangs", "up", "pulled"]:
		for what: String in (["dead", "floor", "cleared", "kaboom", "over", "parasite", "suit", "frozen"] if OS.get_cmdline_user_args().size() < 3 else Array(OS.get_cmdline_user_args().slice(2))):
			if when != "hangs" and what in ["suit", "frozen", "floor"] or what == "over" and when in ["over", "up"]: # the same as there
				continue
			var e := await hang_there(a, p)
			var z = one(a, p, 0.3)
			match when:
				"over":
					await at_edge(a, p)
					p.edge.goes(e, "blow")
					z = one(a, p, 0.3)
					await frames(12)
				"hangs": await frames(70)
				"up":
					z.queue_free()
					await frames(2)
					p.edge.pull_up()
					await frames(20)
				"pulled":
					await until(func() -> bool: return p.edge.in_reach() != null, 5)
					p.edge.use()
					await frames(8)
			p.safe = -1
			match what:
				"dead":
					p.health = 1
					p.hurt(5, p.camera.global_position + e.off, true)
				"floor":
					a.go_to_floor(4)
				"cleared":
					clear(a)
					a.alive = 0
					a.to_spawn = 0
					a.wave = 1
					a.goal = null
					a.floor_cleared()
				"kaboom":
					a.kaboom(-e.off)
				"over":
					a.game_over()
				"parasite":
					var l = a.make_enemy("leech") if "leech" in a.Enemy.KINDS else a.Leech.new()
					l.arena = a
					l.position = p.position
					a.game.add_child(l)
					l.rising = 0
					l.latch()
				"suit":
					check(not p.edge.how or not p.holds.free_for("pocket"), "no pockets %s" % when)
				"frozen":
					if is_instance_valid(z):
						z.chill(1.5, 0, 0)
			await frames(60)
			if what == "parasite" and p.leech:
				for k in 60:
					await tap("use")
					await frames(2)
			await frames(90)
			var ok: bool = p.position.is_finite() and p.camera.global_position.is_finite()
			if what in ["floor"]:
				ok = ok and p.edge.how == "" and p.collision_layer == a.PLAYER
			if what == "cleared":
				ok = ok and a.next != null
			if what == "dead" and not a.over: # dying takes a while (last.gd)
				ok = ok and p.last.how != ""
			if what == "over":
				ok = ok and a.over
			if what == "parasite":
				ok = ok and p.leech == null and p.stab.how == ""
			check(ok, "%s while you're %s (%s)" % [what, when, p.edge.how])
			if what in ["dead", "over"]:
				a.free()
				a = await new_game(true)
				p = a.player
			else: # everything as before
				clear(a)
				a.go_to_floor(1)
				a.city.kaboom.since = 999.0
				p.kit.cancel()
				await frames(3)
			a.timer = INF
			a.to_spawn = 0
			clear(a)
	again = a

var again: Node3D

func the_fall(a, p) -> void:
	await hang_there(a, p)
	p.health = 90
	p.edge.grip = 0.0
	await frames(3)
	check(p.edge.how == "falls", "your hand comes off the stone")
	await frames(60)
	check(p.edge.eyes.y < p.edge.foot.y - 5, "and you fall")
	check(p.last.how == "falls", "which is the last thing you do (last.gd)")
	check(await until(func() -> bool: return a.over, 8), "from the first floor, all the way down")
	await frames(60)

# A hole a boss tore: the player sways at the hole, and the same push sends the player over.
func holes(a, p) -> void:
	you(a, p)
	var at := Vector3.INF
	for c: Vector2i in a.map:
		if at == Vector3.INF and Wreck.can_tear(a, c) and range(25).all(func(k: int) -> bool: return a.map.get(c + Vector2i(k % 5 - 2, k / 5 - 2), " ") == "."):
			at = a.cell_center(c.x, c.y) + a.level.position
	Wreck.hole(a, at).free()
	await frames(4)
	p.position = at + Vector3(0, 0.02, 3.2)
	p.rotation.y = 0
	p.velocity = Vector3.ZERO
	p.edge.left_at = Vector3.ZERO
	await frames(2)
	Input.action_press("forward")
	await frames(70)
	Input.action_release("forward")
	check(p.edge.how == "" and p.position.y > -0.1 and p.edge.swayed < 1.2, "at a hole your foot finds the edge and you sway")
	p.velocity += Vector3(0, 3.6, -10)
	await frames(60)
	check(p.edge.hangs() and p.edge.high == 0, "a blow sends the player into the hole, and the player hangs from the bare floor")
	p.edge.pull_up()
	await frames(100)
	check(p.edge.how == "" and p.is_on_floor() and a.is_roof(p.position), "and climb out")

# On all kinds of floors: over the edge, and up again, and the player always ends up standing on the roof.
func everywhere(before, _p) -> void:
	before.free()
	var a: Node3D = await new_game()
	again = a
	var p = a.player
	var tried := 0
	var bad := []
	var none := []
	for n in range(2, 16):
		a.go_to_floor(n)
		a.timer = INF
		a.to_spawn = 0
		clear(a)
		a.alive = 50
		p.god = true
		await frames(4)
		var all := []
		for no: int in [-1, 0, 1] if a.rig else [0]:
			var cells: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return p.edge.stands(c, no)) if no == 0 else a.rig.rig.decks.keys().filter(func(d: Vector3i) -> bool: return d.y == no).map(func(d: Vector3i) -> Vector2i: return Vector2i(d.x, d.z))
			for c: Vector2i in cells:
				for way: Vector2i in a.Floors.WAYS:
					var out := Vector3(way.x, 0, way.y)
					var e: Dictionary = p.edge.find(a.cell_center(c.x, c.y) + out * 0.5 + Vector3.UP * (a.level.position.y + no * a.Rig.HIGH), out)
					if e:
						all.append([a.cell_center(c.x, c.y) + out * 0.5 + Vector3.UP * (a.level.position.y + no * a.Rig.HIGH), e, no])
		if all.size() < 8:
			none.append([n, all.size()])
		for k in 4:
			var ledge: Array = all[(k * 2 + 1) * all.size() / 8]
			p.position = ledge[0]
			p.velocity = Vector3.ZERO
			p.edge.left_at = Vector3.ZERO
			p.fall.how = ""
			await frames(1)
			p.edge.grip = 1.0
			if not p.edge.goes(ledge[1], "blow"):
				bad.append([n, ledge[0], "no hold"])
				continue
			await frames(50)
			var stuck: bool = p.edge.room() == Vector3.INF
			for along in 6:
				if p.edge.room() != Vector3.INF:
					break
				p.edge.shuffle(1.0 if along % 2 else -1.0)
				await frames(28)
			p.edge.pull_up()
			await frames(85)
			await frames(25)
			tried += 1
			var high: float = p.position.y - a.level.position.y - ledge[2] * a.Rig.HIGH
			if p.edge.how or absf(high) > 0.35 or not a.is_roof(p.position):
				bad.append([n, ledge[0], ledge[1].off, p.edge.how, high, stuck])
				if p.edge.how:
					p.edge.ends()
	check(none.is_empty(), "every floor has edges to go over %s" % [none])
	check(tried > 50 and bad.is_empty(), "over %d edges on 14 floors and up again %s" % [tried, bad.slice(0, 5)])

# Inside the tower the player lets go of a ledge with C: onto a walkway below, or down the shaft to the next floor. Never on the outside.
func letting_go(a, p) -> void:
	var seen := {deck = 0, floor = 0, well = 0, "" = 0}
	var wrong := []
	var tested := {}
	for n: int in [3, 7, 11, 13]:
		a.go_to_floor(n)
		a.timer = INF
		a.to_spawn = 0
		clear(a)
		await frames(4)
		if not a.rig:
			continue
		for d: Vector3i in a.rig.rig.decks.keys().filter(func(d: Vector3i) -> bool: return d.y == 1) + a.map.keys().filter(func(c: Vector2i) -> bool: return p.edge.stands(c, 0)).map(func(c: Vector2i) -> Vector3i: return Vector3i(c.x, 0, c.y)):
			for way: Vector2i in a.Floors.WAYS:
				if a.map.get(Vector2i(d.x, d.z) + way, " ") != " " or p.edge.stands(Vector2i(d.x, d.z) + way, d.y):
					continue
				var out := Vector3(way.x, 0, way.y)
				var at: Vector3 = a.cell_center(d.x, d.z) + out * 0.5 + Vector3.UP * (a.floor_y(n) + a.Rig.HIGH * d.y)
				var e: Dictionary = p.edge.find(at, out)
				if not e:
					continue
				p.edge.ends()
				p.position = at
				p.edge.goes(e, "jump")
				var what: String = p.edge.below_hand()
				seen[what] += 1
				var hole: bool = a.rig.rig.holes.any(func(h: Rect2i) -> bool: return h.has_point(Vector2i(d.x, d.z) + way))
				if hole != (what != ""):
					wrong.append([n, d, way, what])
				if tested.get(what, 0) < 2 and not tested.has([n, what]):
					tested[what] = tested.get(what, 0) + 1
					tested[[n, what]] = true
					await drops_from(a, p, n, what)
					if a.wave != n:
						a.go_to_floor(n)
						a.timer = INF
						a.to_spawn = 0
						clear(a)
						await frames(4)
	p.edge.ends()
	check(wrong.is_empty() and seen.floor + seen.well > 5 and seen[""] > 5, "C is offered over every shaft and never over the street %s %s" % [seen, wrong.slice(0, 4)])

func drops_from(a, p, n: int, what: String) -> void:
	p.health = 100
	p.god = false
	p.last.fallen = 0
	a.alive = 50
	await frames(80)
	var tag: String = " ".join([p.edge.says()] + p.edge.more())
	var high: float = p.position.y
	Input.action_press("dodge")
	await frames(2)
	Input.action_release("dodge")
	if what == "":
		check(p.edge.hangs() and "Let go" not in tag, "floor %d: over the street C does nothing, and no tag says so (%s)" % [n, tag])
		return
	if what == "well": # the drill goes down through the whole tower, and so does the player (the user)
		check("no bottom" in tag and p.edge.how == "falls" and p.last.well and not p.last.through and p.last.no_window(), "floor %d: C over the drill is the last fall (%s)" % [n, tag])
		var from: float = p.edge.eyes.y
		var out_of := 0.0
		for i in 60 * 2:
			await physics_frame
			var off: Vector3 = (p.edge.eyes - a.rig.derrick.to_global(a.rig.derrick.c)).abs()
			out_of = maxf(out_of, maxf(off.x - a.rig.derrick.wide.x, off.z - a.rig.derrick.wide.y))
		check(from - p.edge.eyes.y > 20 and out_of < 0.4 and a.wave == n and p.edge.how == "falls", "%.0f m down in two seconds, inside the walls of the shaft (%.1f m)" % [from - p.edge.eyes.y, out_of])
		p.last.stops()
		await frames(10)
		return
	for i in 60 * 5:
		await physics_frame
		if i > 40 and p.edge.how == "" and p.is_on_floor() and not p.edge.lands: # right after a ledge the player's body still remembers the floor
			break
	await frames(5)
	check("[C] Let go" in tag, "floor %d: the tag says so (%s)" % [n, tag])
	if what == "deck":
		check(a.wave == n and p.edge.how == "" and p.is_on_floor() and p.position.y < high - 2 and p.health == 100, "and C drops the player onto the walkway below (%.1f m, %d health)" % [high - p.position.y, p.health])
	else:
		check(a.wave == n - 1 and p.edge.how == "" and p.is_on_floor() and p.health == 100 - p.last.DROP and p.last.fallen == 0 and p.fall.how in ["", "lands"], "and C drops the player down the shaft, onto the next floor, on one knee (floor %d, %d health, %s, %.1f)" % [a.wave, p.health, p.fall.how, p.position.y - a.floor_y(a.wave)])
	await frames(80)
	check(p.fall.how == "" and p.holds.can_you(p.Holds.MOVE) and p.holds.can_you(p.Holds.SHOOT), "and the player can walk and shoot again")

# Issue 41: the player's hand grabs the stone, the view goes down to the street and up again, and nothing can happen to the player meanwhile.
func short_scene(a, p) -> void:
	p.edge.scenes = 0
	var secs := []
	for how: String in ["first", "again", "crowd", "shoots", "mouse"]:
		var e := await at_edge(a, p)
		a.hud.known = {swung = 9, climb = 9}
		p.health = 100
		p.god = false
		p.edge.goes(e, "blow")
		if how == "crowd":
			for k in 3:
				one(a, p, (k - 1) * 0.7).attack = 0.0
		var lowest := 0.0
		var steps := 0
		var began := -1
		var grip := 1.0
		while steps < 60 * 4:
			steps += 1
			await physics_frame
			if p.edge.scene >= 0:
				if began < 0:
					began = steps
					grip = p.edge.grip
				lowest = minf(lowest, p.camera.rotation.x)
				if steps - began == 30 and how == "shoots":
					Input.action_press("shoot")
				if steps - began == 30 and how == "mouse":
					var m := InputEventMouseMotion.new()
					m.screen_relative = Vector2(60, 0)
					a.playing = true
					p._unhandled_input(m)
			elif began >= 0:
				break
		Input.action_release("shoot")
		var lasted := (steps - began) / 60.0
		secs.append(snappedf(lasted, 0.01))
		if how in ["first", "again", "crowd"]:
			check(began > 0 and lowest < -1.0 and p.camera.rotation.x > 0.2, "%s: the view goes down to the street and up again (%.2f, then %.2f)" % [how, lowest, p.camera.rotation.x])
			check(p.edge.hangs() and p.edge.grip >= grip - 0.001 and p.health == 100 and p.edge.below.is_empty(), "%s: and nothing happens to the player meanwhile (grip %.2f, %d health)" % [how, p.edge.grip, p.health])
			await frames(3)
			check(("Swing up" if how == "crowd" else "Pull yourself up") in p.edge.says(), "%s: then the tag says the way up (%s)" % [how, p.edge.says()])
		else:
			check(lasted < 0.6, "%s: and the scene is over at once (%.2f s)" % [how, lasted])
		clear(a)
		a.alive = 50
	check(secs[0] > 1.4 and secs[0] < 1.9 and secs[1] < 1.2, "the scene is short, and shorter the second time %s" % [secs])
