extends "res://test/test_fps.gd"
# What the KABOOM does to everybody, and the skyscraper that falls.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_kaboom.gd -- kaboom

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["kaboom"]:
			var a: Node3D = await new_game(true)
			clear(a)
			reds(a.city.Film)
			await lightning(a, a.player)
			await kaboom(a, a.player)
			a.free()
			await thrown_down()
		["topple"]:
			await topples()
		_: check(false, "pass kaboom or topple after --")
	await finish()

# The lightning strikes a tower, so the light is at the tower. Then the tower goes dark, and the moon is back at the old place.
# The colours here are what the tone mapping makes of the reds.
func reds(film) -> void:
	for c: String in ["921000", "db4e32", "fd8a6d"]: # in the dark, at a lamp, next to an explosion
		var was := Color(c)
		var is_now: Color = film.grade(was.r, was.g, was.b, Color.WHITE, Color.WHITE, 1.0, 0.5)
		check(film.spilled(was.r, was.g, was.b) > 0.8 and is_now.r > is_now.g * 2.8 and is_now.r > is_now.b * 2.8, "blood is red in any light (%s: %s)" % [c, is_now.to_html(false)])
	for c: String in ["c9774a", "d38466", "c66516", "d66693"]:
		var was := Color(c)
		check(film.spilled(was.r, was.g, was.b) < 0.2, "and rust, brick, fire and roses are not blood (%s)" % c)
	for ends: Array in [[0.8, ["621e15", "903529", "d35d4c", "ff9a82"], ["a45b39", "e39165", "975834"]], [1.6, ["410000", "970000", "f54b00"], ["bf3b00", "f9a663", "ac3400"]]]: # both ends of the slider
		for c: String in ends[1] + ends[2]:
			var was := Color(c)
			var is_now: Color = film.grade(was.r, was.g, was.b, Color.WHITE, Color.WHITE, 1.0, 0.5, ends[0])
			check((is_now.r > is_now.g * 2.8 and is_now.r > is_now.b * 2.8) == (c in ends[1]), "blood is red and rust is not with a contrast of %.1f (%s: %s)" % [ends[0], c, is_now.to_html(false)])

func lightning(a, p) -> void:
	stand_at(a, p, Vector3(18, 0, 18))
	a.city.strike = INF
	var timer = a.timer
	a.timer = INF # nobody else comes meanwhile
	var bolt = a.city.bolt
	await frames(90)
	var moon: Array = [a.moonlight.basis, a.moonlight.light_energy, a.air.ambient_light_energy]
	var flashes := []
	var was := 0.0
	var dimmest := INF
	var coloured := true
	var white := 0
	for n in 6: # as if a player can't get enough
		a.city.lightning()
		for i in 12:
			await process_frame
			if a.city.bolt.level > was + 0.1:
				flashes.append(n * 12 + i)
			was = a.city.bolt.level
			if was > 0:
				dimmest = minf(dimmest, a.air.ambient_light_energy)
				coloured = coloured and a.moonlight.basis.is_equal_approx(moon[0])
				white += int(was > 0.95)
	check(flashes.size() > 0 and flashes.size() <= 4 and bolt.pulses.size() <= 3, "never more than three flashes a second, however many are asked for %s" % [flashes])
	check(dimmest >= moon[2] - 0.001 and coloured and white < 7 * flashes.size(), "a bolt out in the city never makes the picture darker, or black and white (%.2f, before %.2f)" % [dimmest, moon[2]])
	check(bolt.dark.size() > 0 and bolt.dark.all(func(d): return a.city.tops.any(func(t): return t.at == d.at)), "towers go dark")
	await frames(60 * 3)
	check(a.moonlight.basis.is_equal_approx(moon[0]) and is_equal_approx(a.moonlight.light_energy, moon[1]) and is_equal_approx(a.air.ambient_light_energy, moon[2]) and not bolt.visible, "and then the night is back %s" % [[a.moonlight.light_energy, moon[1], a.air.ambient_light_energy, moon[2]]])
	await frames(60 * 45)
	check(bolt.dark.is_empty(), "and the towers have light again")
	bolt.glow(1.0, Vector3(18, 0, 10))
	await process_frame
	await process_frame
	check(a.city.flash > 0.2 and not bolt.visible, "some flashes have no bolt")
	a.city.now.clouds = 0.2
	a.city.wish = 0.0
	await frames(5)
	check(a.city.flight > 0 and a.city.wish > 10, "a shooting star crosses the sky now and then")
	await frames(60 * 3)
	check(a.city.flight < 0, "and goes out")
	await frames(120)
	# A lamp that gets the current back: weak strikes, dropouts that get rarer, too bright for an instant, and steady
	var glow := func(dice: int) -> Array: return range(102).map(func(i: int) -> float: return bolt.wakes(dice, i / 60.0))
	for dice: int in [3, 77, 1234]:
		var all: Array = glow.call(dice)
		var gaps := func(from: int, to: int) -> int: return all.slice(from, to).filter(func(much: float) -> bool: return much < 0.1).size()
		check(all.slice(0, 30).max() < 0.75 and gaps.call(0, 40) > gaps.call(48, 88) and gaps.call(0, 40) > 8 and all.max() > 1.1 and bolt.wakes(dice, 1.7) == 1.0, "a lamp stutters before the lamp is steady (dark for %d steps of 40, then %d)" % [gaps.call(0, 40), gaps.call(48, 88)])
	check(glow.call(3) != glow.call(77), "and no two lamps in the same way")
	# One hits a lamp, right here
	var zombies := [dummy(a, p.position + Vector3(0, 0, -4)), dummy(a, p.position + Vector3(2, 0, -5), "runner")]
	var lamps: Array = a.level.get_children().filter(func(n): return n is OmniLight3D and n.has_meta("shine"))
	lamps.sort_custom(func(x, y): return x.global_position.distance_to(p.position) < y.global_position.distance_to(p.position))
	var top := func(lamp: OmniLight3D) -> Vector3: return lamp.get_meta("shine").global_position + Vector3.UP * 0.2
	var floor_was: int = a.wave
	while not bolt.breaks_for_good(top.call(lamps[0])): # another floor number is another throw of the dice
		a.wave += 1
	var l: OmniLight3D = lamps[0]
	var shine: MeshInstance3D = l.get_meta("shine")
	bolt.home(shine.global_position + Vector3.UP * 0.2)
	check(zombies.all(func(e): return e.flinch > 0.5) and p.health == 100, "one on your own roof makes everybody flinch, and hurts nobody %s" % [[zombies.map(func(e): return e.flinch), p.health]])
	var near_you: bool = shine.global_position.distance_to(p.position) < bolt.NEAR
	var black := false
	var others := -1
	for i in 16:
		await process_frame
		if i == 5:
			others = bolt.doused.size() if bolt.doused.all(func(o): return not o[0].visible) else -2
		black = black or not a.moonlight.basis.is_equal_approx(moon[0]) # then the bolt has the moon's light, and the film is black and white
	check(black == near_you, "a bolt near you turns the picture black and white (%s, %.0f m)" % [black, shine.global_position.distance_to(p.position)])
	await frames(5)
	check(not is_instance_valid(l) and shine.material_override == a.slate, "and the lamp the lightning hits is done for")
	check(others == lamps.size() - 1, "the others go out for a moment (%d of %d)" % [others, lamps.size() - 1])
	a.rush.settle()
	await frames(60)
	check(a.rush.lamps.size() == lamps.size() - 1, "for good")
	await frames(150)
	check(bolt.doused.is_empty() and lamps.slice(1).all(func(o): return o.visible and o.get_meta("shine").material_override != a.slate), "and come back")
	bolt.crawl()
	await frames(3)
	check(bolt.visible and a.city.flash == 0 or a.city.flash > 0.2, "one bolt runs across the sky before the sky lights up")
	await frames(60)
	check(bolt.dark.is_empty(), "and hits nothing")
	var rods := range(60).map(func(_i): return bolt.rod()).filter(func(r): return r != null)
	check(rods.all(func(r): return r.distance_to(p.position) > bolt.REACH.x - 1), "never right on top of you (%d)" % rods.size())
	a.wave = floor_was
	await frames(240)
	a.timer = timer
	clear(a)

# A nuke at the edge of the city. Nobody minds the light, but the wave takes everyone along.
func kaboom(a, p) -> void:
	var sfx = load("res://game/sfx.gd")
	while sfx.started and "nuke" not in sfx.all: # sounds are still being made
		OS.delay_msec(10)
		await process_frame
	var k = a.city.kaboom
	stand_at(a, p, Vector3(18, 0, 3))
	p.god = false
	a.city.flash = 0.0 # no lightning in between
	a.city.strike = INF
	await frames(3)
	var moon: Array = [a.moonlight.basis, a.moonlight.light_energy, a.air.ambient_light_energy]
	var victims := []
	for kind in ["walker", "runner", "spitter", "host", "brute", "summoner", "necromancer"]:
		victims.append(dummy(a, Vector3(18 + randf_range(-2, 2), 0, 6 + victims.size()), kind))
	victims[0].position = p.position + Vector3(1.2, 0, 0.6) # close enough to hit
	victims[1].speed = 4.0
	victims[1].position = Vector3(18, 0, 13)
	victims[5].begin_cast()
	victims.append(dummy(a, Vector3(16, 0, 5)))
	Wounds.start_legless(victims[-1])
	victims.append(dummy(a, Vector3(20, 0, 5)))
	victims[-1].launch(Vector3.RIGHT, 4)
	victims.append(dummy(a, Vector3(21, 0, 5)))
	victims[-1].cold = 0.9
	victims[-1].chill(0.5, 0, 50)
	victims.append(dummy(a, Vector3(22, 0, 5)))
	victims[-1].rising = 2.5 # still in the grave
	var l = a.Leech.new()
	l.arena = a
	l.position = p.position
	a.game.add_child(l)
	a.alive += 1
	await frames(40)
	l.latch()
	victims.append(l)
	a.spawn_enemy("crow")
	victims.append(get_nodes_in_group("crows")[-1])
	victims.append(dummy(a, Vector3(12, 2, 9), "floater"))
	victims[-1].air = 1.0
	var chief = dummy(a, Vector3(18, 0, 15), "boss")
	chief.charge = INF # the boss just stands there
	var strong: int = chief.health
	var health: int = p.health
	a.to_spawn = 5
	a.timer = 0.0
	var before := get_node_count_in_group("enemies")
	var ran: Vector3 = victims[1].position
	a.power_up("nuke")
	k.point(Vector3.BACK)
	var steady := true
	var was: float = k.fire
	var turned: float = p.rotation.y
	var blind := []
	for i in int(k.ARRIVES * 60) - 6:
		if i in [20, 30]: # to the light, and away from the light
			p.rotation.y = atan2(-k.way.x, -k.way.z) + (PI if i == 30 else 0.0)
		elif i in [28, 38]:
			blind.append(a.air.tonemap_exposure)
			p.rotation.y = turned
		await physics_frame
		steady = steady and absf(k.fire - was) < 0.05
		was = k.fire
	check(get_node_count_in_group("enemies") == before and victims.all(func(e): return is_instance_valid(e) and e.health > 0), "in the light of a KABOOM nobody dies yet, and nobody new comes")
	check(p.health < health and victims[1].position.distance_to(ran) > 3 and victims[5].casting > 0, "the enemies go on hunting the player (%d health, %.1f m)" % [p.health, victims[1].position.distance_to(ran)])
	check(steady and victims.slice(0, 7).all(func(e): return e.skin.albedo_color == Color.WHITE), "and don't burn yet")
	check(blind[0] > 30 and blind[1] > 2 and blind[1] < 6 and a.air.tonemap_exposure < 1.1, "who looks at the flash sees nothing but white, who looks away sees the roof, and then the eyes are as before (%.0f, %.1f and %.2f times the light)" % [blind[0], blind[1], a.air.tonemap_exposure])
	p.health = 100
	var from := {}
	var gone := {} # who died when
	for e in victims:
		from[e] = e.position
	var chief_was: Vector3 = chief.position
	var banged := [] # when, and how far the wave still was from you
	for i in 60 * 3:
		await physics_frame
		if banged.is_empty() and get_node_count_in_group("playing_nuke"):
			banged = [k.since, k.due(p.position)]
		for e in from.keys():
			if e not in gone and (not is_instance_valid(e) or e.health <= 0):
				gone[e] = k.since
	check(banged and absf(banged[1]) < 0.06, "the bang comes with the shockwave, not before %s" % [banged])
	var left := get_nodes_in_group("enemies").filter(func(e): return e in victims or e.wave or e.rising < 2) # not who only just came
	check(left == [chief] and p.leech == null, "the wave kills all enemies, also the parasite on the player's face, and nothing gets out of a host %s" % [left.map(func(e): return [e.kind, e.health, e.rising, e.wave])])
	var late := []
	for e in gone:
		var due: float = k.ARRIVES + (k.gap(from[e]) - k.starts) / (k.ends - k.starts) * k.CROSSES
		if gone[e] < due - 0.35 or gone[e] > due + 0.5:
			late.append([from[e], due, gone[e]])
	check(gone.size() == victims.size() and late.is_empty(), "each enemy when the wave gets there %s" % [late])
	var burnt: Array = a.level.get_children().filter(func(c: Node) -> bool: return c is Decal)
	var astray: Array = burnt.filter(func(d: Decal) -> bool: return d.basis.y.y <= 0 or absf(d.global_position.y - a.floor_y(a.wave)) > 9)
	check(burnt.size() >= mini(victims.size(), 4) / 2 and astray.is_empty(), "the crowd's shapes are burnt into the floor and the walls (%d of %d) %s" % [burnt.size(), victims.size(), astray.map(func(d: Decal) -> Array: return [d.basis.y, d.global_position, d.size])])
	var glows: Array = burnt.map(func(d: Decal) -> float: return d.emission_energy)
	check(glows.all(func(much: float) -> bool: return much > 0.5) and burnt.all(func(d: Decal) -> bool: return d.texture_emission != null), "and the shapes still glow %s" % [glows])
	check(a.sight.sunk == 0 or p.health < 36, "the player sees as ever")
	var well: int = p.health
	p.health = 10
	await frames(100)
	check(a.sight.sunk > 0.95 or p.last.how != "" or p.down, "nearly dead, everything sinks into the dark (%.2f)" % a.sight.sunk)
	a.hud.pulse = 0.0
	await process_frame
	a.hud.pulse = 1.0
	await frames(20)
	check(a.sight.rings.any(func(r: Array) -> bool: return r[0] > 2 and r[0] < 9) or a.sight.sunk == 0, "and a ring of light runs out with every heartbeat (%.1f m)" % a.sight.rings[0][0])
	p.health = well
	await frames(80)
	check(a.sight.sunk == 0 and not a.sight.visible, "and with more life the light comes back")
	check(chief.health < strong * 3 / 4 and chief.health >= strong - strong / 3 and chief.position.z < chief_was.z - 1.5, "a boss loses a third and is thrown back (%d of %d, %.1f m)" % [strong - chief.health, strong, chief_was.z - chief.position.z])
	check(k.fire == 1 and k.power == 0 and a.moonlight.basis != moon[0], "the horizon burns, and the city is dark")
	await frames(60 * 11)
	check(k.fire < 0.9 and k.power > 0, "the lights come back while the fire fades")
	var worst := 0.0
	var values := func() -> Array: return [k.fire, k.power, k.dust, k.murk, a.air.volumetric_fog_density, a.air.ambient_light_energy]
	var now: Array = values.call()
	a.power_up("nuke") # in the middle of that
	check(k.since == 0, "another one starts again")
	for i in 60 * 3:
		await process_frame
		if k.since > k.SWELL or k.since < k.SWELL - 0.05: # what jumps does so when the player can't see the jump
			for n in [0, 5]:
				worst = maxf(worst, absf(values.call()[n] - now[n]))
		now = values.call()
	check(worst < 0.13, "without a jump (%.2f)" % worst)
	await frames(60 * 34)
	check(burnt.all(func(d: Variant) -> bool: return is_instance_valid(d) and d.emission_energy < 0.05), "the first burnt shapes have gone dark, and are still there")
	var night := func() -> bool: return a.moonlight.basis.is_equal_approx(moon[0]) and is_equal_approx(a.moonlight.light_energy, moon[1]) and is_equal_approx(a.air.ambient_light_energy, moon[2]) and k.power == 1 and k.glare == 0 and k.fire == 0
	for i in 200: # unless there's lightning right now
		if night.call():
			break
		await physics_frame
	check(night.call(), "and half a minute later the night is back %s" % [[a.moonlight.light_energy, moon[1], a.air.ambient_light_energy, moon[2], k.power, k.glare, k.fire]])
	check(is_equal_approx(k.scars, k.SCARRED * 2), "with a few more burnt-out towers")
	p.health = 100

	# The enemies end in different ways, and black.
	var ends := {torch = 0, apart = 0, roof = 0, flew = 0, floor = 0}
	for turn in 2:
		stand_at(a, p, Vector3(18, 0, 3))
		p.god = true
		a.to_spawn = 0
		var crowd := []
		for i in 16:
			crowd.append(dummy(a, Vector3(12 + i % 8 * 1.6, 0, 8 + i / 8 * 3), ["walker", "runner", "spitter"][i % 3]))
		a.box(what_stands(a), Vector3(22.8, 2, 14), Vector3(5, 4, 1), null) # with a wall behind a few zombies
		await frames(5)
		k.since = 999.0
		k.fire = 0
		a.power_up("nuke")
		k.point(Vector3.BACK)
		k.since = k.ARRIVES - 0.05
		var start := {}
		for e in crowd:
			start[e] = e.position
		await frames(100)
		var moved := {}
		for e in crowd:
			moved[e] = e.position.distance_to(start[e])
			ends.torch += int(e.torch)
			ends.apart += int(e.shattered)
			ends.floor += int(moved[e] < 5)
		await frames(90)
		for e in crowd:
			if not is_instance_valid(e) or e.position.y < -1:
				ends.roof += 1
			elif moved[e] > 5:
				ends.flew += 1
		check(crowd.all(func(e): return not is_instance_valid(e) or e.health <= 0 and e.dying <= 0 and e.skin.albedo_color.get_luminance() < 0.2), "three seconds later the zombies are all down, and burnt black")
		what_stands(a).free()
	check(ends.torch > 0 and ends.roof > 3 and ends.roof + ends.flew > 9 and ends.apart > 0 and ends.floor > 1, "the zombies are hurled, off the roof too, knocked down behind walls, or run about on fire %s" % ends)
	p.god = false
	a.city.strike = 6.0
	a.to_spawn = 0
	clear(a)

# The skyscraper beside the player's tower falls past the floor, once, and the gap stays.
func topples() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	var fall = a.city.topple
	var n := 9 # out in the open and without a job, and no slab hangs over the player
	a.tower_seed = range(1, 400).filter(func(t: int) -> bool: return not a.Floors.is_inside(t, n) and not a.Floors.hoisted(t, n) and a.Goals.of(t, n) == "")[0]
	a.go_to_floor(n)
	p.god = false
	a.timer = INF
	a.to_spawn = 3
	await frames(5)
	stand_at(a, p, a.cell_center(9, 8) + Vector3.UP * a.floor_y(n))
	fall.due = n
	check(not fall.wants(), "the skyscraper beside the tower stands as long as nobody comes")
	var health: int = p.health
	var zombie = dummy(a, p.position + Vector3(0, 0, -3))
	zombie.attack = INF # only the tower could hurt the player
	a.rush.mood = "lull"
	a.rush.t = 2.0
	a.rush.lasts = 5.0
	a.timer = 1.0
	a.alive = 1
	a.city.kaboom.since = 10.0
	check(not fall.wants(), "never during a KABOOM")
	a.city.kaboom.since = 999.0
	check(fall.wants(), "but between two crowds on floor %d the skyscraper falls %s" % [n, [a.rush.mood, a.stage.now(), a.timer, a.shell, a.goal, a.crane]])
	# An old crane with chains sinks away before the tower comes down, and the tower waits while a crane stands there for the next floor
	var old: Node3D = a.mast if is_instance_valid(a.mast) else a.Mast.of(a, n - 1)
	old.keeps_chains()
	var came_for: int = old.number
	old.number = n + 1
	check(not fall.wants(), "the skyscraper waits while a crane has come for the next floor")
	old.number = came_for
	fall.goes()
	a.timer = INF
	check(a.rush.lasts > fall.hits, "and the next crowd waits for the fall")
	while fall.t < 9:
		await physics_frame
	check(not is_instance_valid(old) and not is_instance_valid(a.mast), "an old crane has sunk away before the tower falls past the floor")
	var plan: Array = a.ground_plan(a.tower_seed, n)
	var close := INF
	var slowest := 0.0
	var fell := 0.0
	while fall.t < fall.swallows + 3:
		await physics_frame
		for part: Dictionary in fall.parts:
			var at: Transform3D = fall.place(part)
			for corner in 8:
				var q: Vector3 = at * (part.middle + Vector3(13.5 if corner & 1 else -13.5, part.long / 2 if corner & 2 else -part.long / 2, 10.5 if corner & 4 else -10.5))
				if q.y > a.floor_y(n) - 8 and q.y < a.floor_y(n) + 8:
					for r: Rect2 in plan:
						close = minf(close, Vector2(maxf(maxf(r.position.x - q.x, q.x - r.end.x), 0), maxf(maxf(r.position.y - q.z, q.z - r.end.y), 0)).length())
	check(close > 2 and close < 40, "the parts fall past the floor, %.1f m from the edge, and never onto the floor" % close)
	check(a.city.topple.veil > 0.8 and p.health == health and zombie.health > 0, "the dust swallows the city, and nobody is hurt")
	check(fall.used > 60 and a.city.tops[a.city.falls_one].foot.y < a.floor_y(n) + 30, "what's left is a stump")
	check(not fall.goes() and not fall.wants(), "and the tower falls once in a run")
	while fall.t < fall.swallows + 34:
		await frames(20)
	check(fall.veil == 0 and fall.opens > 0.5, "the dust settles, and the clouds stay open over the gap")
	zombie.free()
	a.rush.mood = "end"
	a.timer = 0.0
	a.to_spawn = 0
	a.alive = 0
	for i in 60 * 12:
		await physics_frame
		if a.next:
			break
	check(a.next != null, "and the floor can be cleared")
	var stump: float = fall.foot.y
	a.go_to_floor(n + 3)
	await frames(10)
	check(fall.t > 0 and fall.foot.y == stump, "the gap in the skyline is still there three floors up")
	fall.stands()
	fall.begin(n, 99.0)
	check(fall.foot.y == stump and fall.used > 60 and fall.veil == 0 and fall.t > fall.swallows + 30, "a friend who comes later gets the same stump")
	a.free()

# What the wave does to the player: the harm depends on what stands between the wave and the player.
func thrown_down() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	var k = a.city.kaboom
	a.timer = INF
	a.wave = 1
	clear(a)
	var at := Vector3(18, 0, 14)
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	var wave := func(way: Vector3, what := "", far := 2.0) -> void: # the wave is about to get here, and the box stands in the wave's way
		stand_at(a, p, at)
		p.god = false
		p.safe = 0
		p.fall.how = ""
		a.carriers.came = true
		if what:
			a.box(what_stands(a), p.position + way * far + Vector3.UP * (2.0 if what == "wall" else 0.6), Vector3(3, 4 if what == "wall" else 1.2, 3), null)
		k.since = 999.0
		k.fire = 0
		await frames(20)
		a.power_up("nuke")
		k.point(way)
		k.since = k.ARRIVES - 0.05
		while p.fall.how == "":
			await physics_frame
	var north := Vector3.FORWARD
	# The player's hand comes up against the light, late and slowly, and stays there. The hand moves as the player does, but the hand never shakes.
	stand_at(a, p, at)
	a.carriers.came = true
	a.power_up("nuke")
	k.point(north)
	var held_up := []
	for secs: float in [0.75, 1.5, 2.2, k.due(p.position) - 0.1]:
		while k.since < secs:
			await physics_frame
		held_up.append(p.fall.raised)
		if held_up.size() == 3:
			await frames(20)
			var jerks := 0.0
			var spot: Vector3 = p.fall.held.origin
			var went := Vector3.ZERO
			var from: Vector3 = spot
			for i in 40:
				await physics_frame
				jerks = maxf(jerks, (p.fall.held.origin - spot - went).length())
				went = p.fall.held.origin - spot
				spot = p.fall.held.origin
			var still: float = spot.distance_to(from)
			p.turned += Vector2(0.25, 0)
			await frames(5)
			check(jerks < 0.0006 and still > 0.0005 and p.fall.held.origin.distance_to(spot) > 0.008, "the hand sways with the player's breath (%.1f mm) and trails when the player turns (%.0f mm), and never shakes (%.2f mm)" % [still * 1000, p.fall.held.origin.distance_to(spot) * 1000, jerks * 1000])
	check(held_up[0] == 0 and held_up[1] > 0.3 and held_up[1] < 0.8 and held_up[2] == 1 and held_up[3] == 1, "your hand comes up against the light, late and slowly %s" % [held_up])
	# And whatever the left hand has got: an arm comes up all the same, with what is in the fist
	for what: String in ["two pistols", "axe", "club", "post", "reload"]:
		k.since = 999.0
		await frames(100)
		stand_at(a, p, at)
		p.guns.assign([a.Guns.make("pistol", int(what == "two pistols"))])
		p.loadout.equip(0)
		await frames(40)
		var post: Vector3 = p.position + p.basis * Vector3(-0.35, 1.1, -0.45)
		match what:
			"axe": a.carriers.lays("axe", Transform3D(Basis(), p.position + Vector3(0, 1, -1)), Vector3.ZERO).taken(true)
			"club": load("res://game/club.gd").new(p, "arm0", 0, p.global_transform)
			"post":
				p.holds.take("rail", RefCounted.new())
				p.holds.on.rail = p # stays as long as the player
				p.limbs.hold_on(func() -> Transform3D: return p.limbs.clenched(post, -p.basis.z))
		await frames(80)
		a.power_up("nuke")
		k.point(north)
		k.since = 0.5
		var most := 0.0
		for i in 130:
			if what == "reload" and i == 5:
				p.guns[0].ammo = 2
				p.reload_time = 5.0
				p.reloading = 5.0
			most = maxf(most, p.fall.raised)
			await physics_frame
		p._process(0.0) # the left pistol is only put in place when a frame is drawn
		var gun: Node3D = p.hands[int(what == "two pistols")]
		var fist: Node3D = p.limbs.palm if what in ["axe", "club"] else gun.get_node("right")
		var seen: Vector3 = p.camera.to_local(fist.global_position)
		var up: float = -gun.global_basis.z.normalized().y
		var muzzle: Vector3 = p.camera.to_local(gun.to_global(Vector3(0, 0, p.weapon().stats.muzzle)))
		if what == "reload":
			check(p.fall.by == "gun" and absf(p.fall.raised - 0.4) < 0.01 and p.reloading > 0, "reload: the hands go on with the reload, nearer to the eyes (%.2f)" % p.fall.raised)
		else:
			check(p.fall.raised == 1 and p.fall.by == {"two pistols": "left", "axe": "fist", "club": "fist", "post": "gun"}[what] and absf(seen.x) < 0.3 and seen.y > -0.12 and seen.z < -0.2 and seen.z > -0.5, "%s: an arm comes up against the light (%s, %s)" % [what, p.fall.by, seen])
		if what in ["two pistols", "post"]:
			check(up > 0.75 and muzzle.y > 0.15 and muzzle.length() > 0.25, "%s: and the muzzle points up and away, past the player's eyes %s" % [what, muzzle])
		if what == "two pistols":
			Input.action_press("shoot")
			await frames(4)
			Input.action_release("shoot")
			check(p.hand == 0 and p.fall.raised == 1 and (p.gun.global_basis * Vector3.FORWARD).normalized().dot(-p.camera.global_basis.z) > 0.9, "the right pistol shoots meanwhile")
		if what == "post":
			check(p.limbs.palm.global_position.distance_to(post) < 0.15, "the left hand stays on the post")
			Input.action_press("shoot")
			await frames(20)
			Input.action_release("shoot")
			check(p.fall.raised < 0.1, "and the right hand has the gun down again to shoot")
			p.limbs.lets_go()
			p.holds.end("rail")
		p.holds.drop("club")
		if p.axe:
			p.holds.drop("axe")
			p.axe.gone()
		p.reloading = 0.0
	stand_at(a, p, at)
	k.since = 999.0
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	while k.since < k.LEAVES or p.fall.how:
		await physics_frame
	await frames(60)
	await wave.call(north, "wall")
	Input.action_press("dodge")
	await frames(8)
	Input.action_release("dodge")
	check(p.fall.how == "stand" and not p.fall.helpless() and p.head.position.y > 1.2, "behind a wall you stay on your feet (%.2f m)" % p.head.position.y)
	what_stands(a).free()
	await wave.call(north, "crate")
	await frames(20)
	var lowest: float = p.head.position.y
	check(p.fall.how == "stagger" and lowest < 1.15 and lowest > 0.7, "behind a crate the wave brings the player to the knees (%.2f m)" % lowest)
	await frames(160)
	check(p.fall.how == "" or p.head.position.y > 1.5, "and you're up again three seconds later")
	what_stands(a).free()
	await wave.call(north, "wall", 13.0)
	check(p.fall.how == "stagger", "a wall far away only covers half of you")
	what_stands(a).free()
	p.guns.assign([a.Guns.make("smg")]) # goes on firing
	p.loadout.equip(0)

	# In the open. A dodge doesn't help, and nobody can hurt you on the ground.
	for side: float in [0.0, 1.5, 3.1, -1.5]:
		await wave.call(north.rotated(Vector3.UP, side))
		p.dodge(Vector2.RIGHT)
		var was: Vector3 = p.position
		var boss = dummy(a, p.position + Vector3(1.5, 0, 1.5), "hurler")
		var biter = a.Leech.new()
		biter.arena = a
		biter.position = p.position + Vector3(-1, 0, 1)
		a.game.add_child(biter)
		biter.rising = 0.0
		biter.dazed = 0.0
		var lowest_eyes := 9.0
		var health: int = p.health
		var still := true
		var looked := false
		Input.action_press("forward")
		Input.action_press("shoot")
		p.loadout.fill(p.weapon())
		var ammo: int = p.weapon().ammo
		var fired := 0.0
		var up := 0.0
		var stretched := 0.0
		var on_floor := 9.0
		var bent := []
		while p.fall.how == "down":
			await physics_frame
			var arm: Array = p.limbs.arms[int(p.fall.side() < 0)]
			stretched = maxf(stretched, arm[0].scale.z)
			if p.fall.planted != null and p.fall.raised == 1:
				on_floor = minf(on_floor, p.fall.hand.global_position.distance_to(p.fall.planted))
				if p.fall.t > p.fall.FOURS[0] + 0.4 and p.fall.t < p.fall.FOURS[1]: # on hand and knees
					bent.append(rad_to_deg(arm[0].global_basis.z.angle_to(arm[1].global_basis.z)))
			p.hurt(500, p.position + Vector3.BACK)
			boss.reeling = 0.0
			boss.attack = 0.0
			lowest_eyes = minf(lowest_eyes, p.head.position.y)
			still = still and (not p.fall.helpless() or p.position.distance_to(was) < 5.0)
			if p.fall.t > 0.5 and not looked:
				looked = true
				p.rotation.y += 1.0
				p.camera.rotation.x = 1.4
				await frames(2)
				check(p.camera.global_basis.y.y > 0, "you can look up without going over")
				p.camera.rotation.x = 0.0
			if fired == 0 and p.weapon().ammo < ammo:
				fired = p.fall.t
			if p.head.position.y > 1.5 and p.fall.t > 1:
				up = p.fall.t if up == 0 else up
		Input.action_release("forward")
		Input.action_release("shoot")
		check(p.health == health and not a.over and p.leech == null, "nothing hurts you while you're down (from %.1f)" % side)
		check(lowest_eyes < 0.45 and still, "the wave throws the player on the back (eyes at %.2f m)" % lowest_eyes)
		check(fired > 4.8 and fired < 5.4 and up > 9.2 and up < 10.5, "you can shoot after %.1f s and stand after %.1f" % [fired, up])
		check(on_floor < 0.03 and stretched < 1.06, "you push yourself up with a hand on the floor (%.3f m) and an arm no longer than an arm (%.2f)" % [on_floor, stretched])
		check(bent.size() > 30 and bent.min() > 45, "and the elbow is bent all the while (%.0f degrees at least)" % (bent.min() if bent else 0))
		clear(a)
		await frames(30)
		check(absf(p.head.position.y - 1.6) < 0.1 and p.fall.hand == null and p.hands[0].get_node("left").visible, "then you stand as before, with both hands on the gun")

	# Every weapon, and whatever the weapon was doing
	for id in a.Guns.ALL:
		await wave.call(north)
		p.fall.how = ""
		k.since = 999.0
		p.guns.assign([a.Guns.make(id), a.Guns.make("pistol")])
		p.loadout.equip(0)
		p.weapon().ammo = 1
		await frames(40)
		Input.action_press("shoot")
		await frames(20)
		k.since = k.ARRIVES - 0.5
		k.over_you = false
		await frames(100)
		Input.action_release("shoot")
		var fell: String = p.fall.how
		await frames(620)
		var hands_on: Array = ["left", "right"].filter(func(h: String) -> bool: return p.hands[0].has_node(h) and not p.hands[0].get_node(h).visible)
		check(fell == "down" and p.fall.how == "" and p.fall.hand == null and hands_on.is_empty(), "%s: down and up again" % id)

	# On real floors the wave never throws the player into, over or through anything, and rubble doesn't fly through walls.
	var bad := []
	var through := 0
	var flew := 0
	var hidden := [0, 0]
	var touched := 0
	p.god = true
	for n in [2, 3, 5, 7, 8, 9, 11, 13]:
		a.go_to_floor(n)
		a.timer = INF
		a.alive = 1
		await frames(3)
		var open: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] in ".SPH")
		for i in 14:
			var c: Vector2i = open.pick_random()
			p.position = a.cell_center(c.x, c.y) + Vector3(randf_range(-0.5, 0.5), a.floor_y(n) + 0.02, randf_range(-0.5, 0.5))
			p.velocity = Vector3.ZERO
			p.rotation.y = randf() * TAU
			k.since = 999.0
			k.fire = 0
			await frames(3)
			k.begin()
			hidden[int(a.ways.within(p.position, 9.0).any(func(s: Array) -> bool: return not a.ways.shelter(s[1], k.way, false).is_empty()))] += 1
			a.bits.waiting.clear()
			k.gale()
			for b in a.bits.waiting:
				if b.gravity == 0: # what flies, not what's knocked out of a wall
					flew += 1
					var wall: Dictionary = a.ray(b.at, b.at + b.direction * b.fastest * b.life * 0.97, a.WORLD)
					through += int(not wall.is_empty())
			p.fall.how = ""
			p.fall.struck(k.way)
			k.since = 999.0
			if p.edge.how: # over the edge right behind you, where you hang while the fire goes over your head (test_edge.gd)
				p.edge.ends()
				continue
			var from: Vector3 = p.position
			var hit := false
			for step in 45:
				await physics_frame
				for s in p.get_slide_collision_count() if p.fall.far > 0 else 0:
					hit = hit or p.get_slide_collision(s).get_normal().y < 0.7
			var cell: Vector2i = a.cell_of(p.position)
			touched += int(hit)
			if a.map[cell] in "#c " or absf(p.position.y - from.y) > 0.15 or p.position.distance_to(from) > 4.3 or p.fall.far > 0.5 and p.position.distance_to(from) < p.fall.far - 0.9:
				bad.append([n, from, p.position, p.fall.how])
	a.go_to_floor(3)
	a.timer = INF
	a.alive = 1
	await frames(3)
	var crates := func() -> int: return a.map.values().count("c")
	var stood: int = crates.call()
	k.since = 999.0
	k.begin()
	k.since = k.ARRIVES - 0.05
	await frames(120)
	check(stood > 0 and crates.call() == maxi(stood - k.BREAKS, 0), "the wave breaks crates (%d, then %d)" % [stood, crates.call()])
	check(bad.is_empty(), "the wave never throws the player into or over anything %s" % [bad])
	check(touched < 3, "and hardly ever against anything, not even with a shoulder (%d of 112)" % touched) # 5 in 100 while the way was measured along one line, and 1 in 2,000 with the whole body
	check(through == 0 and flew > 900, "rubble flies past walls, not through walls (%d of %d)" % [through, flew])
	check(hidden[1] > hidden[0] * 3, "there's nearly always a wall to run to (%d of %d times)" % [hidden[1], hidden[0] + hidden[1]])
	a.free()
