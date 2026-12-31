extends "res://test/test_bosses.gd"
# "glutton": the hungry gun (glutton.gd): meals, hunger, the bite, the holster, feeding by hand and from bodies, both special attachments, and what a full gun does.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_glutton.gd -- glutton    With the name of a function at the end, only that function.

func glutton(a, p) -> void:
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["meals", "strength", "bites", "holster", "feeding", "muzzle", "stomach", "forged"]:
		await call(part, a, p)

func tap(key: String, n := 2) -> void:
	Input.action_press(key)
	await frames(n)
	Input.action_release(key)

# The gun in the player's hands on a bare floor, with one enemy far off who does nothing, so that there is still an enemy to eat.
func fresh(a, p, level := 0, fit := "", extras := {}) -> Dictionary:
	you(a, p, Vector3(18, 0, 3), 100)
	p.god = false
	p.endless = false
	a.wave = 1
	for b in get_nodes_in_group("bodies"):
		b.free()
	p.guns.assign([a.Guns.make("glutton", level, fit, extras), a.Guns.make("rifle")])
	p.slot = 1
	p.loadout.equip(0)
	dummy(a, Vector3(6, 0, 27))
	a.alive = 5
	await frames(50)
	var g: Dictionary = p.weapon()
	g.fed = 0.3
	g.since = 0.0
	return g

func meals(a, p) -> void:
	var g := await fresh(a, p)
	g.since = 12.0
	var e = dummy(a, p.position - p.basis.z * 5)
	e.health = 10
	e.hurt(100)
	await frames(8)
	check(p.glutton.snack.size() > 0, "a dead enemy sends meat on the way to the gun")
	await frames(50)
	check(g.fed > 0.5 and g.since < 1.5 and p.glutton.snack.is_empty(), "the gun swallows the meat, and the hunger is gone (%.2f full, %.1f s)" % [g.fed, g.since])
	var b = dummy(a, p.position - p.basis.z * 5, "brute")
	b.health = 10
	b.hurt(100)
	await frames(60)
	check(g.fed > 0.95, "a brute fills the gun (%.2f)" % g.fed)
	var belly: Vector3 = p.hands[0].get_node("belly").scale
	g.fed = 0.0
	await frames(30)
	check(belly.x > p.hands[0].get_node("belly").scale.x * 1.3, "and a full belly is much wider than an empty one (%.2f and %.2f)" % [belly.x, p.hands[0].get_node("belly").scale.x])

func strength(a, p) -> void:
	var g := await fresh(a, p)
	var hurts := []
	for fed: float in [0.0, 1.0]:
		g.fed = fed
		hurts.append(p.glutton.loads(g, g.stats))
	check(hurts[1].damage > hurts[0].damage * 10 and hurts[1].damage > 550 and hurts[1].pierce >= 4, "a full gun shoots much harder than a hungry gun (%d and %d, through %d)" % [hurts[1].damage, hurts[0].damage, hurts[1].pierce])
	check(g.stats.damage == a.Guns.make("glutton").stats.damage, "and the numbers of the gun stay the same")
	g.fed = 1.0
	var row := []
	for k in 4:
		row.append(dummy(a, p.position - p.basis.z * (5 + k * 1.6)))
	aim(p, row[0].middle())
	await frames(3)
	p.shots.shoot(g)
	await frames(4)
	check(row.all(func(e): return is_instance_valid(e) and e.health < 100000), "one shot of a full gun goes through four enemies")

func bites(a, p) -> void:
	var g := await fresh(a, p)
	g.since = 15.0
	await frames(30)
	check(p.glutton.hunger(g) > 0.4 and p.health == 100, "before the bite the gun trembles, and that is all (%.2f)" % p.glutton.hunger(g))
	g.since = 19.95
	await frames(12)
	check(p.glutton.bite >= 0 and p.health == 100, "the gun turns round first, so the player sees the bite come")
	await frames(60)
	check(p.health < 100 and p.health >= 90 and p.glutton.bite < 0, "a bite costs a little health (%d left)" % p.health)
	check(g.since < 16, "and then the gun gives some seconds of peace")
	p.health = 16
	for k in 6:
		g.since = 21.0
		await frames(70)
	check(p.health == 15 and not p.down and not a.over, "six bites never kill (%d left)" % p.health)
	g.since = 21.0
	await frames(5)
	var e = dummy(a, p.position - p.basis.z * 4)
	e.health = 1
	e.hurt(100)
	await frames(3)
	check(p.glutton.bite < 0 and g.since < 1, "a kill in the last moment stops the bite")
	for x in get_nodes_in_group("enemies"):
		x.free()
	a.alive = 0
	a.to_spawn = 0
	g.since = 19.9
	var had: int = p.health
	await frames(120)
	check(p.glutton.sleeps() and p.health == had and g.since < 20, "with nobody left to eat the gun sleeps, and never bites")
	a.alive = 1

func holster(a, p) -> void:
	var g := await fresh(a, p)
	p.loadout.equip(1)
	await frames(40)
	var rifle: Dictionary = p.weapon()
	var before: int = rifle.reserve
	g.since = 20.1
	await frames(60)
	check(rifle.id == "rifle" and rifle.reserve == before - 5 and p.health == 100, "in the holster the gun eats five cartridges of the rifle (%d to %d)" % [before, rifle.reserve])
	rifle.reserve = 0
	g.since = 20.1
	await frames(10)
	check(rifle.reserve == 0 and p.health == 100, "and nothing when there is nothing")

func feeding(a, p) -> void:
	var g := await fresh(a, p)
	g.ammo = 2
	g.since = 17.0
	var before: int = g.reserve
	await tap("reload")
	await frames(140)
	check(g.ammo == g.stats.mag and g.reserve == before - (g.stats.mag - 2), "R feeds the gun out of the pocket (%d, %d)" % [g.ammo, g.reserve])
	check(g.since < 12 and g.fed > 0.3, "and the hunger is smaller for a while (%.1f s)" % g.since)
	# From a body on the floor
	var e = dummy(a, p.position - p.basis.z * 1.8)
	e.health = 1
	e.hurt(200)
	await frames(100)
	p.position = Vector3(e.parts[0].global_position.x, 0, e.parts[0].global_position.z) + p.basis.z * 1.7
	await frames(20)
	check(p.glutton.body_near() == e, "a body lies before the player")
	var whole: int = e.pieces.reduce(func(sum: int, piece: Dictionary) -> int: return sum + (piece.solid as PackedByteArray).count(1) if piece.has("solid") and not piece.has("gone") else sum, 0)
	g.ammo = 1
	g.reserve = 0
	g.since = 17.0
	g.fed = 0.2
	await tap("reload")
	await frames(140)
	check(g.ammo == g.stats.mag and g.reserve == 0, "with empty pockets the gun eats from the floor (%d, %d)" % [g.ammo, g.reserve])
	check(g.since < 3 and g.fed > 0.4, "and that is a meal (%.2f full)" % g.fed)
	var left: int = e.pieces.reduce(func(sum: int, piece: Dictionary) -> int: return sum + (piece.solid as PackedByteArray).count(1) if piece.has("solid") and not piece.has("gone") else sum, 0) if is_instance_valid(e) else 0
	check(left < whole, "the body is not whole any more (%d of %d blocks)" % [left, whole])
	for b in get_nodes_in_group("bodies"):
		b.free()
	g.ammo = 1
	await tap("reload")
	await frames(20)
	check(p.reloading <= 0 and g.ammo == 1, "without a body and without meat there is nothing to reload with")

func muzzle(a, p) -> void:
	var g := await fresh(a, p, 0, "cage")
	g.since = 19.9
	await frames(200)
	check(p.health == 100, "behind the DOG MUZZLE the gun never bites")
	g.fed = 0.0
	g.since = 0.0
	var e = dummy(a, p.position - p.basis.z * 5)
	e.health = 1
	e.hurt(100)
	await frames(60)
	check(g.fed > 0.1 and g.fed < 0.2, "and eats only half (%.2f)" % g.fed)

func stomach(a, p) -> void:
	var g := await fresh(a, p, 0, "stomach")
	g.fed = 1.0
	await frames(120)
	check(g.fed > 0.97, "the SECOND STOMACH stays full for longer (%.3f)" % g.fed)
	var ahead = dummy(a, p.position - p.basis.z * 5)
	var behind = dummy(a, p.position + p.basis.z * 4)
	aim(p, ahead.middle())
	await frames(3)
	await tap("gadget")
	await frames(6)
	check(ahead.health < 100000 - 300 and behind.health == 100000, "G throws everything up over the enemies before the player (%d)" % (100000 - ahead.health))
	check(g.fed < 0.05 and g.since >= 9, "and then the gun starves")
	var left: int = ahead.health
	await frames(60)
	await tap("gadget")
	await frames(6)
	check(ahead.health == left, "an empty stomach has nothing to give")

func forged(a, p) -> void:
	for level in [1, 2]:
		var g := await fresh(a, p, level)
		g.fed = 1.0
		var s: Dictionary = p.glutton.loads(g, g.stats)
		g.fed = 0.1
		check(s.has("blast") and not p.glutton.loads(g, g.stats).has("blast"), "%s: a full shot bursts, a hungry shot doesn't (%.1f m)" % [g.stats.name, s.get("blast", 0)])
		p.health = 50
		var e = dummy(a, p.position - p.basis.z * 5)
		e.health = 1
		e.hurt(100)
		await frames(5)
		check(p.health == (55 if level == 2 else 50), "%s: a meal heals %d" % [g.stats.name, p.health - 50])
	# Out of the hands in the middle of everything
	var g := await fresh(a, p, 2, "stomach")
	g.ammo = 1
	await tap("reload")
	await frames(20)
	p.loadout.equip(1)
	await frames(10)
	p.loadout.equip(0)
	g.since = 21.0
	await frames(8)
	p.loadout.equip(1)
	await frames(90)
	check(p.weapon().id == "rifle" and p.glutton.bite < 0 and p.hands[0].rotation.length() < 0.01, "another gun in the middle of a reload or a bite, and nothing of the hungry gun is left")
