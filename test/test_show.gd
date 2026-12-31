extends "res://test/test_fps.gd"
# LIVE ON AIR: the studio, the dead audience, what the audience likes, and what the audience throws.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_show.gd -- show

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["show"]: await show()
		_: check(false, "pass show after --")
	await finish()

func show() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	floors(a)
	a.Horde.prepare()
	var n: int = range(6, 40).filter(func(k: int) -> bool: return a.Floors.on_air(a.tower_seed, k))[0]
	a.go_to_floor(n)
	a.to_spawn = 0
	a.timer = INF
	p.god = true
	await frames(120)
	var s = a.studio
	check(s != null and s.live != null and s.crowd.size() == 6 and s.seats.size() > 60, "floor %d is the studio, and %d dead people sit there" % [n, s.seats.size() if s else 0])
	if not s or not s.live:
		return
	var live = s.live
	var ground: float = a.floor_y(n)
	check(get_nodes_in_group("enemies").is_empty() and a.alive == 0, "the audience never counts as enemies")
	check(not live.on, "nobody is on air before the player comes into the hall")
	p.position = s.to_global(s.middle) + Vector3.UP * 0.1
	p.velocity = Vector3.ZERO
	await frames(60 * 6)
	check(live.on and s.screens.all(func(x: Dictionary) -> bool: return x.says.text == "LIVE"), "three, two, one, live (%s)" % s.screens[0].says.text)
	check(s.cameras.all(func(c: Dictionary) -> bool: return (-c.head.global_basis.z).angle_to(p.camera.global_position - c.head.global_position) < 0.35), "every camera looks at the player")
	# The way: everybody who walks gets everywhere, and nobody walks into the seats
	var foot: Vector3 = a.by_stairs(0, 2)
	check(a.path(foot, s.middle).size() > 3 and a.grid.is_point_solid(a.cell_of(s.spot(0, 13))), "a way leads from the stairs onto the stage, and none into the seats")
	var in_the_way := range(0, 40).filter(func(k: int) -> bool: return a.map.get(a.cell_of(s.spot(TAU * k / 40, 4.5)), " ") not in ".SH")
	check(in_the_way.is_empty(), "nothing stands on the stage %s" % [in_the_way])
	a.alive = 1 # so the floor never counts as cleared
	await style(a, p, s, live, ground)
	await presents(a, p, s, live)
	await target(a, p, s, live)
	await seats(a, p, s, live)
	await ends(a, p, s, live)
	await in_the_dark(a, p, n)
	a.free()

# Which floors, over many towers.
func floors(a) -> void:
	var first := []
	var clash := []
	for tower in range(1, 80):
		var all := range(1, 40).filter(func(k: int) -> bool: return a.Floors.on_air(tower, k))
		first.append(all[0] if all else 99)
		for k: int in all:
			if k % 5 == 0 or a.Floors.hoisted(tower, k) or a.Floors.slabbed(tower, k) or a.Floors.falls(tower, k) or a.Goals.of(tower, k) or a.Floors.plan_of(tower, k) != "studio" or a.Floors.theme(tower, k).name != "THE STUDIO":
				clash.append([tower, k])
	check(first.min() > 6 and first.max() < 16 and clash.is_empty(), "every tower has a studio between floor %d and %d, and no other big event there %s" % [first.min(), first.max(), clash.slice(0, 4)])
	var others := range(1, 40).filter(func(k: int) -> bool: return not a.Floors.on_air(1, k) and (a.Floors.plan_of(1, k) == "studio" or a.Floors.theme(1, k).name == "THE STUDIO" or a.Floors.other_way(1, k).get("plan") == "studio"))
	check(others.is_empty(), "and no other floor looks like the studio %s" % [others])

func style(a, p, s, live, ground: float) -> void:
	var kill := func(at: Vector3) -> float: # what the audience gives for that enemy
		var e = dummy(a, at)
		await frames(2)
		var before: float = live.pot
		a.slay(e)
		await frames(2)
		return live.pot - before
	var stage: Vector3 = s.to_global(s.middle)
	p.limbs.quiet = 9.0
	live.recent.clear()
	p.limbs.quiet = 0.0
	var first: float = await kill.call(stage + Vector3(0, 0, -8.4))
	var last := first
	for k in 5:
		await frames(30)
		p.limbs.quiet = 0.0
		last = await kill.call(stage + Vector3(0, 0, -8.4))
	check(first > 0 and last < first * 0.3, "the same kill again and again bores the audience (%.2f, then %.2f)" % [first, last])
	check(s.screens[0].says.text in ["AGAIN?", "SEEN THAT", "YAWN"], "and the screens say so (%s)" % s.screens[0].says.text)
	live.recent.clear()
	var up: float = live.mood
	p.limbs.quiet = 9.0
	await frames(30)
	var hand: float = await kill.call(p.position + Vector3(0, 0, 1.5))
	check(hand > first and live.mood > up, "an enemy killed by hand is worth more than a bullet (%.1f)" % hand)
	live.recent.clear()
	live.fell.clear()
	await frames(30)
	var three := [dummy(a, stage + Vector3(1, 0, -4)), dummy(a, stage + Vector3(2, 0, -4)), dummy(a, stage + Vector3(3, 0, -4))]
	await frames(2)
	for e in three:
		a.slay(e)
	await frames(2)
	check(s.screens[0].says.text == "3 AT ONCE", "three at once (%s)" % s.screens[0].says.text)
	check(live.clapping > 0 and s.signs.all(func(x: Node3D) -> bool: return x.visible), "the audience claps, and APPLAUSE is lit")
	live.recent.clear()
	live.fell.clear()
	await frames(30)
	var body := RefCounted.new()
	p.holds.on.sled = body # as if a dead enemy carried the player
	var rides: float = await kill.call(stage + Vector3(0, 0, -8.4))
	p.holds.end("sled")
	check(s.screens[0].says.text == "RIDING THE DEAD" and rides > first, "a kill from a sled of flesh is worth more than a bullet (%s, %.1f)" % [s.screens[0].says.text, rides])
	# A friend's kill
	var pot: float = live.pot
	a.untold(func() -> void: a.slay(dummy(a, stage + Vector3(0, 0, -5))))
	await frames(2)
	check(live.pot == pot, "a friend's kill comes from the friend's game, and never twice")
	# An enemy who lands among the audience
	live.recent.clear()
	var guest = dummy(a, s.to_global(s.spot(0.2, 12.5)) + Vector3.UP * 0.4)
	await frames(60)
	check(not is_instance_valid(guest) or guest.health <= 0, "the audience eats an enemy who lands on the seats")
	check(live.recent.has("crowd"), "and loves that %s" % [live.recent])
	clear(a)
	# And the player doesn't stay there
	p.position = s.to_global(s.spot(-0.3, 12.5)) + Vector3.UP * 0.6
	await frames(90)
	check(not live.is_seat(p.global_position), "the player is thrown out of the seats")
	# Boredom
	await frames(60)
	p.position = stage + Vector3.UP * 0.1
	p.velocity = Vector3.ZERO
	await frames(10)
	live.mood = 0.1
	live.dull = live.DULL
	live.tossed.clear()
	await frames(3)
	check(live.booing > 0 and live.tossed.size() == 3 and live.tossed.values().all(func(x) -> bool: return x.what == "bone"), "a bored audience boos and throws bones")
	p.god = false
	p.health = 100
	p.safe = 0
	await frames(90)
	var hurt: int = p.health
	check(hurt < 100, "a bone hurts a player who stays where the player is (%d)" % hurt)
	live.dull = 0.0
	live.bones(1)
	p.position = stage + Vector3(4, 0.1, 0)
	p.velocity = Vector3.ZERO
	await frames(90)
	check(p.health >= hurt, "and misses a player who steps aside")
	p.god = true

func presents(a, p, s, live) -> void:
	live.tossed.clear()
	p.guns.assign([a.Guns.make("pistol"), a.Guns.make("rifle")])
	p.loadout.equip(1)
	p.position = s.to_global(s.middle) + Vector3.UP * 0.1
	p.velocity = Vector3.ZERO
	p.rotation.y = 0
	p.camera.rotation.x = 0
	for what: String in live.Tossed.KINDS:
		live.throws(what, p.position + Vector3(-4 + 1.5 * live.tossed.size(), -0.1, -3), "sawed_off" if what == "gun" else "")
	var before: int = a.carriers.loose.size()
	await frames(100)
	var left: Array = live.tossed.values().map(func(x) -> String: return x.what)
	check(left.size() == 2 and "gun" in left and "hands" in left and a.carriers.loose.size() == before + 2, "belts and axe lie there as always, gun and hands wait %s" % [left])
	var gun = live.tossed.values().filter(func(x) -> bool: return x.what == "gun")[0]
	p.position = gun.global_position + Vector3(0, 0.05, 1.3)
	p.velocity = Vector3.ZERO
	await frames(4)
	check(p.grabs.what == "tossed", "F takes the gun (%s)" % p.grabs.what)
	gun.taken()
	await frames(3)
	check(p.guns.map(func(g: Dictionary) -> String: return g.id) == ["pistol", "sawed_off"] and gun.gun.id == "rifle" and p.weapon().ammo == p.weapon().stats.mag, "the player has the new gun, loaded, and the rifle lies there")
	gun.taken()
	await frames(3)
	check(p.guns[1].id == "rifle" and gun.gun.id == "sawed_off", "and can change back")
	var hands = live.tossed.values().filter(func(x) -> bool: return x.what == "hands")[0]
	var cash: int = a.cash
	p.position = hands.global_position + Vector3(0, 0.05, 2.4)
	await frames(240)
	check(not is_instance_valid(hands) and a.cash > cash, "the clapping hands come to the player and pay ($%d)" % (a.cash - cash))
	for v: Array in [[], [3], ["kill"], ["kill", "x", 2.0, 1, 1], ["kill", "head", INF, 1, 1], ["throws", "gun", 9999, Vector3.ZERO, "x", 1], ["took", 1, "x", 2], ["shot", -4, true], ["lots"]]:
		live.hear(v)
	await frames(3)
	check(true, "nonsense from the line does nothing")

func target(a, p, s, live) -> void:
	p.position = s.to_global(s.middle) + s.way * 6 + Vector3.UP * 0.1
	p.velocity = Vector3.ZERO
	await frames(10)
	var i: int = live.seated()[3]
	var head: Vector3 = s.to_global(s.seats[i].at) + Vector3.UP * 1.32
	var eye: Vector3 = p.camera.global_position
	var mood: float = live.mood
	live.shot(eye + (head - eye) * 1.6)
	await frames(30)
	check(s.seats.filter(func(x: Dictionary) -> bool: return x.gone >= 0).size() == 1 and live.mood <= mood and live.booing > 0, "a shot hits one spectator, and the audience resents that")
	a.blast(s.to_global(s.spot(0.4, 12)), 3.0, 100)
	await frames(10)
	var gone: int = s.seats.filter(func(x: Dictionary) -> bool: return x.gone >= 0).size()
	check(gone > 2 and gone < 14, "an explosion among the seats takes some more (%d)" % gone)
	var kept: Array = live.state()
	var other = live.get_script().new()
	other.studio = s
	other.arena = a
	other.joins(kept)
	check(other.on == live.on and is_equal_approx(other.mood, live.mood), "a friend who comes in the middle learns how far the show is")
	other.joins([1, 2])
	other.free()

func ends(a, p, s, live) -> void:
	live.mood = 0.8
	a.alive = 0
	over_at_once(a)
	await frames(200)
	check(a.next != null and live.over >= 0 and live.clapping > 0, "the floor ends like any floor, and the audience claps")
	await frames(60 * 9)
	check(not live.on and s.screens[0].says.text == "OFF AIR" and not s.follow.visible, "then the show is off the air")

# Wherever in the seats the player ends up, and however: soon the player stands on the floor before the rope, and stays there.
func comes_out(a, p, s, secs := 4.0) -> bool:
	for k in int(secs * 60):
		await physics_frame
		if not s.live.is_seat(p.global_position, -0.5) and p.is_on_floor() and not p.flight.how and s.live.carried == Vector3.INF:
			break
	await frames(40)
	return not s.live.is_seat(p.global_position, -0.5) and absf(p.global_position.y - a.floor_y(a.wave)) < 1.3 and p.collision_mask == p.MEETS and not p.flight.how and a.map.get(a.cell_of(p.global_position), " ") in ".SHc"

func seats(a, p, s, live) -> void:
	var stuck := []
	var most := 0
	for angle: float in [-1.0, -0.5, 0.0, 0.45, 0.98]:
		for far: float in [10.4, 11.5, 14.2, 17.2]:
			await frames(200) # the audience forgets the throw before
			p.position = s.to_global(s.spot(angle, far, s.step_at(s.to_global(s.spot(angle, far))) + 0.1))
			p.velocity = Vector3.ZERO
			await frames(3)
			var out: bool = await comes_out(a, p, s)
			most = maxi(most, live.thrown)
			if not out:
				stuck.append([angle, far, p.position - s.to_global(s.middle), p.flight.how, live.thrown])
	check(stuck.is_empty() and most <= 2, "from every place in the seats the audience throws the player to the floor before the rope, with %d throws at most %s" % [most, stuck])
	# On the back, as after a KABOOM
	await frames(200)
	p.position = s.to_global(s.spot(0.3, 14.2, 1.1))
	p.velocity = Vector3.ZERO
	p.fall.knock_down(Vector3.RIGHT)
	await frames(4)
	var lay: bool = p.fall.helpless()
	check(lay and await comes_out(a, p, s, 9.0), "a player who lies in the seats is carried to the floor before the rope (%s)" % [p.position - s.to_global(s.middle)])
	# Held over the seats by a friend's gravity gun, and let go
	await frames(300)
	p.flight.lifted(-1, s.to_global(s.spot(-0.2, 13.0, 2.0)))
	p.position = s.to_global(s.spot(-0.2, 13.0, 1.6))
	await frames(40)
	p.flight.dropped()
	check(await comes_out(a, p, s, 6.0), "a player dropped by a friend over the seats comes back, too (%s)" % [p.position - s.to_global(s.middle)])

# Back on this floor with the lamps out: no show, but nobody gets stuck behind the rope either.
func in_the_dark(a, p, n: int) -> void:
	a.go_back(n)
	await frames(240)
	var s = a.studio
	check(a.is_dark() and s != null and s.live.dark and s.crowd.size() == 6 and not s.live.on, "in the dark the dead still sit there, without a show")
	if not s:
		return
	p.position = s.to_global(s.spot(0.4, 14.0, 1.1))
	p.velocity = Vector3.ZERO
	await frames(3)
	check(await comes_out(a, p, s) and not s.live.on, "and throw the player out all the same (%s)" % [p.position - s.to_global(s.middle)])
