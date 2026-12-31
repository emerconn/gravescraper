extends "res://test/test_fps.gd"
# The player's left hand goes bad (rot.gd), is sawn off, and crawls along (lefty.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_rot.gd -- rot    With the name of a function after `rot`, only that function.

func _initialize() -> void:
	load("res://game/rot.gd").chance = 1.0
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["biting", "deeds", "sawing", "one_hand", "medicine", "crawling", "upstairs"]:
		var a: Node3D = await new_game(true)
		a.timer = INF
		a.wave = 1
		clear(a)
		stand_at(a, a.player, Vector3(18, 0, 18))
		await frames(10)
		await call(part, a, a.player)
		for key: String in ["use", "melee", "shoot"]:
			Input.action_release(key)
		a.free()
	await finish()

func biting(a, p) -> void:
	var rot = p.rot
	for k in 200:
		p.safe = 0
		p.health = 100
		p.hurt(1, p.position + Vector3.FORWARD)
	check(rot.how == "", "an ordinary blow never makes the hand bad")
	p.limbs.on = "zombie"
	p.limbs.landed = true
	for k in 200:
		rot.bitten()
	check(rot.how == "", "nor does a bite on the first floors")
	a.wave = 6
	var bites := 0
	while rot.how == "" and bites < 300:
		bites += 1
		rot.bitten()
	check(rot.how == "bad" and bites < 100, "from floor 4 on a bite into the hand sometimes goes deep (after %d)" % bites)
	check(p.limbs.arms[1][1].get_children().any(func(n: Node) -> bool: return n.has_meta("rot")), "and black veins show on the arm")
	rot.t = 70.0
	await frames(3)
	check(p.limbs.arms[1][0].get_children().any(func(n: Node) -> bool: return n.has_meta("rot")), "later up to the shoulder")

func deeds(a, p) -> void:
	var rot = p.rot
	rot.goes_bad()
	for what: String in rot.DEEDS:
		p.god = true
		p.health = 100
		p.weapon().ammo = 8
		var ammo := 8
		rot.begins(what)
		check(rot.deed == what and p.holds.has("bad"), "%s: the hand begins" % what)
		check(p.holds.can_you(p.Holds.SHOOT) and p.holds.can_you(p.Holds.MOVE) and p.holds.can_you(p.Holds.LOOK), "%s: and the player still moves, looks and shoots" % what)
		await frames(int(rot.DEEDS[what] * 60) + 10)
		check(rot.deed == "" and not p.holds.has("bad") and not p.limbs.place.is_valid(), "%s: and is done soon" % what)
		check((p.weapon().ammo < ammo) == (what == "trigger"), "%s: only the trigger costs a bullet or three (%d)" % [what, p.weapon().ammo])
		check(p.health > 80, "%s: nobody dies of that (%d)" % [what, p.health])
		await frames(20)
	rot.begins("choke")
	await frames(20)
	Input.action_press("melee")
	await frames(3)
	Input.action_release("melee")
	check(rot.deed == "", "V slaps the hand down")
	await frames(60)
	rot.quiet = 0.5
	await frames(120)
	check(rot.quiet > 1, "the hand begins without being asked")

func saw(p) -> void:
	Input.action_press("use")
	await frames(60 * 5)
	Input.action_release("use")
	await frames(3)

func sawing(a, p) -> void:
	var rot = p.rot
	await saw(p)
	check(rot.how == "" and not p.holds.has("sawing"), "nobody saws off a good hand")
	rot.goes_bad()
	rot.quiet = 1000
	p.health = 60
	Input.action_press("use")
	await frames(100)
	check(rot.sawing and p.holds.has("sawing") and p.grabbing.size() == 2 and is_instance_valid(rot.knife), "F kept down: the knife goes to the wrist")
	Input.action_release("use")
	await frames(5)
	var cut: float = rot.cut
	check(not rot.sawing and cut > 0.05 and cut < 1 and p.grabbing.is_empty() and rot.how == "bad", "let go, and the player stops (%.2f)" % cut)
	await saw(p)
	check(rot.how == "off" and is_instance_valid(rot.hand) and p.health > 5 and p.health < 60, "and then the hand is off, and that hurts (%d left)" % p.health)
	check(p.holds.has("handless") and p.holds.one_hand() and not p.holds.has("sawing"), "the player has one hand")
	await frames(10)
	var gloves: Array = p.limbs.palm.find_children("*", "MeshInstance3D", true, false)
	check(gloves.all(func(m: Node3D) -> bool: return not m.is_visible_in_tree()), "and no glove on the stump")
	p.health = 6
	rot.how = "bad"
	rot.cut = 0
	rot.hand.free()
	await saw(p)
	check(p.health >= 5, "the saw never kills (%d)" % p.health)

func one_hand(a, p) -> void:
	p.rot.goes_bad()
	p.rot.falls_off(p.position + Vector3(0, 1, -1), Vector3.UP)
	await frames(20)
	for id: String in ["rifle", "sawed_off", "pistol", "crossbow", "minigun"]:
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		p.loadout.draw_gun()
		p.drawn = 9.0
		await frames(20)
		check(p.one.alone(), "%s: in one hand" % id)
		var g: Dictionary = p.weapon()
		g.ammo = 0
		if g.stats.has("heat"):
			continue
		Input.action_press("reload")
		await frames(3)
		Input.action_release("reload")
		check(p.reloading > 0, "%s: across the stump the player can reload" % id)
		await frames(int(p.reloading * 60) + 20)
		check(g.ammo > 0 and p.reloading <= 0, "%s: and has (%d)" % [id, g.ammo])
	var e = dummy(a, p.position - p.basis.z * 1.3)
	await frames(5)
	check(p.grabs.what != "throat", "no throat without a hand (%s)" % p.grabs.what)
	e.free()
	p.holds.take("edge", self) # something that needs the arm, and then the hold of the stump comes back
	check(not p.holds.has("handless"), "a stronger hold gets the arm")
	p.holds.end("edge")
	await frames(3)
	check(p.holds.has("handless"), "and afterwards the player still has one hand")

func let_go() -> void:
	pass

func medicine(a, p) -> void:
	var rot = p.rot
	a.cash = 100000
	var stand: Node3D = a.yard.stand("heal", "", Vector3(18, 0, 16.2), 0.0, 0.0)
	await frames(5)
	for how: String in ["bad", "off"]:
		p.health = p.max_health
		check("not hurt" in stand.blocked() if stand.has_method("blocked") else true, "%s: a healthy player needs nothing" % how)
		rot.goes_bad()
		if how == "off":
			rot.falls_off(p.position + Vector3(1, 1, 0), Vector3.UP)
		await frames(3)
		stand.use()
		await frames(10)
		check(rot.how == "" and rot.hand == null and not p.holds.has("handless"), "%s: medicine helps, also with full health" % how)
		check(rot.stage() == (6 if how == "off" else 0), "%s: and the seam shows (%d)" % [how, rot.stage()])
		await frames(20)
	check(not p.one.alone() and p.gun.visible, "both hands are on the gun")
	check(p.hands[0].get_node("left").visible and p.hands[0].get_node("left").find_children("*", "MeshInstance3D", true, false).any(func(m: Node3D) -> bool: return m.is_visible_in_tree()), "and the left glove is there again")

func crawling(a, p) -> void:
	p.god = true
	p.rot.goes_bad()
	p.rot.falls_off(p.position + Vector3(0, 1.2, -1), Vector3(0, 1, -1))
	var hand = p.rot.hand
	await frames(60 * 5)
	check(hand.position.distance_to(p.position) < 4 and absf(hand.position.y) < 0.3, "the hand is up and beside the player (%.1f m)" % hand.position.distance_to(p.position))
	p.position = Vector3(18, 0, 6)
	await frames(60 * 5)
	check(hand.position.distance_to(p.position) < 4, "and comes along (%.1f m)" % hand.position.distance_to(p.position))
	# A crawler
	var e = dummy(a, p.position + Vector3(4, 0, 4))
	e.max_health = 100
	e.health = 100
	Wounds.start_legless(e)
	await frames(60 * 9)
	check(not is_instance_valid(e) or e.health <= 0, "the hand strangles a crawler")
	check(a.alive == 1, "and the count is right (%d)" % a.alive)
	# Ammunition
	var body = dummy(a, p.position + Vector3(-3, 0, 5))
	body.hurt(1000000)
	hand.fetched = 0
	hand.tripped = 1000
	p.weapon().reserve = 0
	var i := 0
	while p.weapon().reserve == 0 and i < 60 * 20:
		i += 1
		await physics_frame
	check(p.weapon().reserve > 0, "the hand brings ammunition (%d after %.0f s)" % [p.weapon().reserve, i / 60.0])
	# A walker by the ankle
	var w = dummy(a, p.position + Vector3(0, 0, 4))
	hand.tripped = 0
	i = 0
	while is_instance_valid(w) and w.parts.is_empty() and i < 60 * 8:
		i += 1
		await physics_frame
	check(i < 60 * 8, "and trips a walker up")

func upstairs(a, p) -> void:
	p.god = true
	p.rot.goes_bad()
	p.rot.falls_off(p.position + Vector3(0, 1.2, -1), Vector3(0, 1, -1))
	var hand = p.rot.hand
	await frames(60 * 3)
	a.go_to_floor(4)
	a.timer = INF
	a.alive = 1
	await frames(60 * 6)
	check(is_instance_valid(hand) and absf(hand.position.y - p.position.y) < 1.5 and hand.position.distance_to(p.position) < 8, "the hand comes along to another floor")
	hand.position += Vector3.DOWN * 30
	await frames(60 * 4)
	check(absf(hand.position.y - p.position.y) < 1.5, "and climbs out of the ground after a fall")
	p.rot.heals()
	await frames(3)
	check(not is_instance_valid(hand), "medicine ends the friendship")
