extends "res://test/test_fps.gd"
# Pickups, stairs, fire, reloads, upgrades, console, boss, and every sound.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_wares.gd -- wares

# A stand of the next floor, which hangs over the player already.
class Aloft extends Node3D:
	var kind := "pap"

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["wares"]: await wares()
		["noises"]: await noises()
		_: check(false, "pass wares or noises after --")
	await finish()

# Two floors to choose from, one floor with a twist.
func two_ways(a, p) -> void:
	var stones := func() -> Array:
		var all := get_nodes_in_group("shops").filter(func(s): return s.kind == "way" and s.get_parent() == a.level)
		all.sort_custom(func(x, y): return x.item < y.item)
		return all
	a.Floors.picked.clear()
	a.go_to_floor(3)
	p.perks.clear()
	a.to_spawn = 0
	a.timer = INF
	over_at_once(a)
	await frames(150)
	# An empty case that rolls off the parapet falls, and hangs in the air no longer (the user, 2026-12-31)
	var rim: Array = p.edge.nearest()
	var out: Vector3 = (rim[0] - a.cell_center(a.cell_of(rim[0]).x, a.cell_of(rim[0]).y)) * Vector3(2, 0, 2)
	var tops: Array = range(20).map(func(k: int) -> Dictionary: return a.ray(rim[0] + out * (k * 0.05) + Vector3.UP * 2, rim[0] + out * (k * 0.05), a.SOLID)).filter(func(hit: Dictionary) -> bool: return hit and hit.position.y > rim[0].y + 1)
	var stone: Vector3 = tops[tops.size() / 2].position
	var bare: int = range(40).filter(func(k: int) -> bool: return a.brass.rolls_off(stone, out.rotated(Vector3.UP, k * 0.02 - 0.4) * 1.2, 1.5, stone.y) > 0).size()
	check(bare == 40 and a.brass.rolls_off(stone, out * 0.01, 1.5, stone.y) == 0, "an empty case that rolls off the parapet falls down, and a case that stays on the stone lies there (%d of 40)" % bare)
	# The floor over the player's head keeps the rain off, except through the gaps in the floor and the hole over the stairs
	var above: Dictionary = a.Floors.generate(a.tower_seed, 4)
	var hole: Rect2i = a.stairs_of(3).cells
	var leaks := []
	for x in range(-32, 32):
		for y in range(-32, 32):
			var c := Vector2i(x, y)
			if a.is_under_next(a.cell_center(x, y) + Vector3.UP * (a.floor_y(3) + 1)) != (above.get(c, " ") != " " and not hole.has_point(c)):
				leaks.append(c)
	var rain: GPUParticles3D = a.city.rain
	var sky: Dictionary = a.city.want
	a.city.want = a.city.WEATHER.storm
	a.city.now.rain = 1.0
	a.city.pours = 1.0
	await frames(6)
	check(leaks.is_empty() and rain.visible and rain.field.global_position.y + rain.FIELD.y / 2 > a.floor_y(4) + 4.3, "the rain sees the floor over the player's head as a roof %s" % [leaks.slice(0, 4)])
	a.city.want = sky
	check(not a.is_under_next(a.cell_center(5, 12) + Vector3.UP * (a.floor_y(4) + 1)), "but rain falls on top of the floor")
	p.position = a.by_stairs(0, 4.0) + Vector3.UP * (a.floor_y(3) + 0.05)
	await frames(60)
	check(a.dry > 0.9, "and the rain doesn't wash the player or make the player slip there")
	check(rain.wet > 0.2 and rain.roofed > 0.95, "and coffins and stands under that floor don't look rained on (%.2f, %.2f)" % [rain.wet, rain.roofed])
	# The hole over the stairs is lit wherever the player looks from, and the light never pops on.
	var beside := func() -> Array: return a.bounce.lights.filter(func(l: Variant) -> bool: return is_instance_valid(l) and l.get_parent() == a.next and l.layers == 1)
	var lit := []
	for far: float in [20.0, 12.0, 6.0, 1.0]:
		p.position = a.by_stairs(0, far) + Vector3.UP * (a.floor_y(3) + 0.05)
		p.velocity = Vector3.ZERO
		await frames(3)
		lit.append(beside.call().size())
	var all_up: int = a.bounce.lights.filter(func(l: Variant) -> bool: return is_instance_valid(l) and l.get_parent() == a.next).size()
	check(lit[0] > 0 and lit.min() == lit.max() and lit[0] < all_up and beside.call().all(func(l: Light3D) -> bool: return l.distance_fade_begin <= a.bounce.LOOKS_UP), "the same lamps upstairs light the hole from everywhere, and fade with the distance %s of %d" % [lit, all_up])
	var both: Array = stones.call()
	var plan: String = a.Floors.plan_of(a.tower_seed, 4)
	check(both.size() == 2 and both[0].blocked() and not both[1].blocked() and both[1].offers.plan not in [plan, a.Floors.plan_of(a.tower_seed, 5)], "two gravestones to choose a floor from")
	var turned: float = p.rotation.y
	var chosen := []
	for at: Array in [[1.2, 0.0], [1.2, PI], [2.1, 0.0]]: # in front of the gravestone, with the player's back to the gravestone, and a step away
		p.position = both[1].global_position + both[1].global_basis.z * at[0]
		p.velocity = Vector3.ZERO
		p.rotation.y = both[1].global_rotation.y + at[1]
		await frames(2)
		chosen.append(a.shop == both[1])
	p.rotation.y = turned
	check(chosen == [true, false, false], "the player only chooses a gravestone from up close, looking at the gravestone %s" % [chosen])
	p.position = both[1].global_position + both[1].global_basis.z * 1.5
	var old: Node3D = a.next
	var usual: Dictionary = a.Floors.generate(a.tower_seed, 4)
	both[1].use()
	check(a.next != old and a.Floors.twist_of(4) == both[1].offers.twist and a.Floors.plan_of(a.tower_seed, 4) == both[1].offers.plan and both[1].blocked() and not both[0].blocked(), "the other floor takes the first floor's place")
	await frames(100)
	check(not is_instance_valid(old) and absf(a.next.position.y - a.floor_y(4)) < 0.1, "and the first is gone")
	both[0].use()
	check(a.Floors.twist_of(4) == "" and a.Floors.generate(a.tower_seed, 4) == usual, "you can change your mind")
	await frames(100)
	both[1].use()
	await frames(100)
	a.enter_next()
	check(a.wave == 4 and a.twist() == both[1].offers.twist and a.map == a.Floors.generate(a.tower_seed, 4) and a.map != usual, "you climb to the one you chose")
	await frames(150)
	# What each twist does, and what the player gets for the twist.
	for id: String in a.Floors.TWISTS:
		a.Floors.picked = {6: {plan = "maze", twist = id}}
		a.go_to_floor(6)
		a.timer = INF
		var many: int = a.to_spawn
		var brutes: int = a.rare.count("brute")
		var lamps: int = a.level.find_children("*", "OmniLight3D", true, false).filter(func(l): return l.omni_range == a.Builder.LAMP_REACH).size()
		var pressed: bool = a.press_stand() != null
		var kinds := {}
		a.rare.clear()
		for i in 80:
			a.spawn_enemy()
			var e = get_nodes_in_group("enemies")[-1]
			kinds[e.kind] = kinds.get(e.kind, 0) + 1
			e.free()
		a.alive = 0
		a.cash = 0
		a.earn(60) # which is 50 up here
		var pays: int = a.cash
		a.to_spawn = 0
		p.perks.clear()
		a.floor_cleared()
		await frames(60)
		var stands := {}
		for s in get_nodes_in_group("shops"):
			if s.get_parent() == a.level:
				stands[s.kind] = s
		match id:
			"crowd": check(many == 33 and pays == 100, "FULL HOUSE: 50%% more enemies, and the zombies pay double (%d, $%d)" % [many, pays])
			"restless": check(kinds.get("runner", 0) > 40 and a.yard.picks == 2, "THE RESTLESS: most run, and you take two coffins (%d of 80)" % kinds.get("runner", 0))
			"blackout":
				a.cash = 0
				var free: int = stands.kit.price()
				stands.kit.use()
				check(lamps == 0 and free == 0 and (p.hook.has if stands.kit.item == "hook" else "" in p.kit.have and p.kit.have != ["", ""]) and stands.kit.price() > 0, "BLACKOUT: no lamps, and the thing on the plinth is free")
				p.kit.have.assign(["", ""])
				p.hook.has = false
			"infested":
				stands.soda.item = "skull"
				check(kinds.get("host", 0) > 14 and stands.soda.price() == 1250, "INFESTED: parasites in many, and sodas are cheap (%d of 80, $%d)" % [kinds.get("host", 0), stands.soda.price()])
			"brutes": check(brutes >= 2 and pressed, "HEAVYWEIGHTS: brutes, and Black Forge")
			"march": check(many == 44 and pays == 50 and not kinds.has("runner"), "SLOW MARCH: twice as many, and no enemy runs (%d, %s)" % [many, kinds])
			"charity": check(many == 22 and pays == 0 and a.yard.picks == 3, "CHARITY NIGHT: no money, and two more coffins ($%d, %d)" % [pays, a.yard.picks])
			"gas": check(stands.ammo.price() == 0 and stands.heal.price() == 0, "BAD GAS: ammo and bandages are free")
		if id not in ["crowd", "march", "charity"]:
			check(many == 22 and pays == 50, "%s: as many as ever, for the usual money" % id)
	a.Floors.picked.clear()
	a.go_to_floor(4)
	a.to_spawn = 0
	a.timer = INF
	a.cash = 5000
	p.guns.assign([a.Guns.make("rifle"), a.Guns.make("pistol")])
	p.loadout.equip(0)
	var machine = a.press_stand()
	check(machine and machine.global_position.distance_to(a.by_stairs(0, 0)) > 4 and not machine.blocked(), "on the floor before the boss, Black Forge is out there while you fight")
	machine.use()
	await frames(30)
	a.floor_cleared()
	check(p.guns[0].level == 1 and not p.guns[0].has("away") and a.press_stand() == null, "when everybody's dead the machine goes, and the player gets the gun back, finished")
	await frames(130)
	check(not is_instance_valid(machine), "and the machine is gone")
	a.go_to_floor(4)
	a.to_spawn = 0
	a.timer = INF
	a.floor_cleared()
	await frames(60)
	check(stones.call().is_empty(), "there's only one way to a boss")
	a.go_to_floor(1)
	a.timer = INF
	a.to_spawn = 0
	await frames(5)

# The upgrades that link two builds.
func more_upgrades(a, p, fresh: Callable, at_head: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	fresh.call(["rob"])
	p.weapon().ammo = 1
	p.shots.luck = 0.0
	dummy(a, Vector3(18, 0, 8)).hurt(200000)
	var unlucky: int = p.weapon().ammo
	p.shots.luck = 1.0
	dummy(a, Vector3(18, 0, 8)).hurt(200000)
	p.shots.luck = a.Perks.LUCK
	check(unlucky == 1 and p.weapon().ammo == 2 and p.shots.luck < 0.3, "Grave Robber: a kill gives a round back, with some luck")
	fresh.call(["dance"])
	var partner = dummy(a, Vector3(18, 0, 5))
	p.rotation.y = PI
	p.stamina = 1.0
	await frames(30)
	p.dodge(Vector2(0, -1))
	await frames(20)
	check(partner.thrown and partner.health > 0, "Last Dance: dodging into a zombie floors the zombie")
	await frames(40)
	fresh.call(["punt"])
	p.rotation.y = PI
	var ball_two = dummy(a, Vector3(18, 0, 4.6))
	Wounds.start_legless(ball_two)
	await frames(3)
	p.blows.blow_lands()
	await frames(50)
	check(ball_two.position.distance_to(p.position) > 9, "Punt: a crawler flies (%.0f m)" % ball_two.position.distance_to(p.position))
	fresh.call(["curling"])
	p.rotation.y = PI
	var stone = dummy(a, Vector3(18, 0, 4.8))
	var pins := [dummy(a, Vector3(18, 0, 9)), dummy(a, Vector3(18.3, 0, 13)), dummy(a, Vector3(23.5, 0, 9))]
	stone.chill(1.0, 1, 100)
	await frames(2)
	p.blows.blow_lands()
	check(stone.health > 0 and stone.sliding, "Curling: hit a frozen zombie, and off the zombie goes")
	await frames(110)
	check(pins[0].health <= 0 and pins[1].health <= 0 and pins[2].health > 0 and (not is_instance_valid(stone) or stone.health <= 0), "and takes along every zombie in the way, and nobody else")
	# Both only with some luck, 1 in 5 (the user, 2026-12-31)
	for luck: float in [1.0, 0.0]:
		p.shots.luck = luck
		fresh.call(["sendoff"])
		p.shots.luck = luck
		var shell_head = dummy(a, Vector3(18, 0, 7))
		shell_head.health = 50
		var behind = dummy(a, Vector3(20, 0, 11)) # out of the line of fire
		await frames(3)
		at_head.call(shell_head)
		p.shots.shoot(p.weapon())
		await frames(40)
		check((not is_instance_valid(shell_head) or shell_head.health <= 0) and (behind.health < 100000 or behind.thrown) == (luck > 0), "Send-Off: the body knocks down the one behind%s" % ("" if luck else ", but not without luck"))
		fresh.call(["chill"])
		p.shots.luck = luck
		var witness = dummy(a, Vector3(20, 0, 8))
		var first_head = dummy(a, Vector3(18, 0, 8))
		first_head.health = 50
		await frames(3)
		at_head.call(first_head)
		p.shots.shoot(p.weapon())
		check((witness.cold > 0.5) == (luck > 0), "Cold Case: a deadly headshot chills the zombies nearby%s" % ("" if luck else ", but not without luck"))
	p.shots.luck = a.Perks.LUCK
	fresh.call(["trophies"])
	var bigger = dummy(a, Vector3(18, 0, 7))
	for i in 3:
		p.shots.took_head(bigger)
	await frames(3)
	at_head.call(bigger)
	p.shots.shoot(p.weapon())
	check(p.shots.trophies == 3 and 100000 - bigger.health == int(130 * 1.15) * 2, "Trophy Hunter: three heads, 15%% more damage (%d)" % (100000 - bigger.health))
	p.god = false
	p.safe = 0
	p.hurt(5, p.position + Vector3.BACK)
	check(p.shots.trophies == 0, "until you're hurt")
	fresh.call(["locker"])
	var stiff = dummy(a, Vector3(18, 0, 7))
	stiff.chill(0.5, 0, 100)
	await frames(8)
	at_head.call(stiff)
	aim(p, stiff.pieces[0].mesh.global_position)
	p.shots.shoot(p.weapon())
	check([2, 3, 4, 5].filter(func(i): return stiff.pieces[i].has("gone")).size() == 1, "Meat Locker: a hit costs a cold one a limb")
	var both := 0
	for i in 400:
		rng.seed = i
		both += int("curling" in a.Perks.deal(["heavy", "frost"], 3, rng))
	var neither := 0
	for i in 400:
		rng.seed = i
		neither += int("curling" in a.Perks.deal([], 3, rng))
	check(both > neither * 1.5, "what links two builds turns up when you have some of both (%d to %d of 400)" % [both, neither])
	for id in a.Perks.ALL:
		for build in a.Perks.builds(id):
			check(build in a.Perks.SIGNS, "%s has a sign for %s" % [id, build])

func noises() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	# Every sound the code asks for exists.
	var sfx = load("res://game/sfx.gd")
	# CI shares two cores between several games. Give the workers time and avoid
	# rebuilding hundreds of randomized recipes on every frame while we wait.
	var expected: Dictionary = sfx.recipes()
	var deadline := Time.get_ticks_msec() + 90000
	while (sfx.all.is_empty() or sfx.pending > 0) and Time.get_ticks_msec() < deadline:
		await process_frame
		OS.delay_msec(10)
	check(sfx.pending == 0 and expected.keys().all(func(n): return n in sfx.all), "every sound finished rendering")
	var missing := []
	var asks := RegEx.create_from_string('play\\("(\\w+)"')
	for file in ["arena", "enemy", "player", "shop"]:
		for m in asks.search_all(FileAccess.get_file_as_string("res://game/%s.gd" % file)):
			if m.get_string(1) != "gun_" and m.get_string(1) not in sfx.all:
				missing.append(m.get_string(1))
	check(missing.is_empty() and sfx.all.size() > 35, "%d sounds, none missing %s" % [sfx.all.size(), missing])

	# The old suppressor hiss filled the gap between the pop and the bolt.
	# Differences between samples pick out hiss and clicks above the thump.
	check(sfx.all.gun_pillow.size() == 8, "eight suppressed SMG shots")
	for shot: AudioStreamWAV in sfx.all.gun_pillow:
		var data := shot.data
		var edge := func(start: float, finish: float) -> float:
			var first := maxi(1, roundi(start * shot.mix_rate))
			var end := mini(data.size() >> 1, roundi(finish * shot.mix_rate))
			var power := 0.0
			for i in range(first, end):
				var change := data.decode_s16(i * 2) - data.decode_s16(i * 2 - 2)
				power += change * change
			return power / maxi(end - first, 1)
		var gap: float = edge.call(0.018, 0.027)
		check(gap < 0.1 * minf(edge.call(0, 0.01), edge.call(0.028, 0.043)), "the suppressor clears before the bolt snaps shut")

	# Every reload follows the player's hearing, even with one hand or taped magazines.
	var events := [p.Armory.PAIR_EVENTS, p.one.EVENTS, a.Guns.FITS.tape.events]
	for gun: Dictionary in p.Armory.MODELS.values():
		events.append(gun.get("events", []))
	for sequence: Array in events:
		for event: Array in sequence:
			if event.size() > 2:
				check(sfx.bus(event[2]) in ["World", "Reload"], "%s follows hearing" % event[2])
	var reload_bus := AudioServer.get_bus_index("Reload")
	check(reload_bus > 0 and AudioServer.get_bus_send(reload_bus) == "Contact" and AudioServer.get_bus_effect(reload_bus, 0) == AudioServer.get_bus_effect(1, 1), "reloads share the hearing filter without room echoes")

	# Layers have to fade, also with whole numbers. The layers once droned on until the sound was cut off.
	for layer: Dictionary in [{t = [[0, 0.2, 1, 100, 100, 0, 40]]}, {n = [[0, 0.2, 1, 3000, 3000, 100, 0, 40]]}, {m = [[0, 0.2, 1, 900, 40]]}]:
		var x: PackedFloat32Array = sfx.layers(layer.merged({rate = 22050, drive = 0.1}))
		var ends := []
		for part: PackedFloat32Array in [x.slice(0, 1000), x.slice(-1100, -100)]:
			var top := 0.0
			for v in part:
				top = maxf(top, absf(v))
			ends.append(top)
		check(ends[1] < ends[0] * 0.05, "%s sounds fade away (%.4f to %.4f)" % [layer.keys()[0], ends[0], ends[1]])
	# And nothing stops short, which clicks. This layer hardly fades without help.
	var held: PackedFloat32Array = sfx.layers({rate = 22050, drive = 0.1, t = [[0, 0.2, 1, 300, 300, 0, 1]]})
	var last := 0.0
	for v in held.slice(-30, -1):
		last = maxf(last, absf(v))
	check(last < 0.005, "layers end in silence (%.4f)" % last)
	p.health = 50
	var pack: Node3D = get_first_node_in_group("pickups")
	pack.global_position = p.position + Vector3.UP * 0.8
	await frames(3)
	check(p.health > 50 and get_node_count_in_group("playing_heal") == 1, "health packs make the healing sound")

	for n in get_nodes_in_group("playing"): # the test runs faster than sounds play, so the sounds pile up
		n.free()
	var bleeder = dummy(a, Vector3(18, 0, 9))
	bleeder.wound(0, Vector3(0, 0, -0.17), 35)
	await frames(8)
	var picks := range(20).map(func(_i) -> AudioStreamWAV: return sfx.pick("gore"))
	check(get_node_count_in_group("playing_gore") == 1 and range(19).all(func(i) -> bool: return picks[i] != picks[i + 1]), "hits sound wet, and never the same twice in a row")
	a.sounds.listen_room(1.0, true)
	var room: AudioEffectReverb = AudioServer.get_bus_effect(1, 0)
	check(room.wet > 0.02 and room.wet < 0.05 and room.room_size < 0.3 and sfx.shelter == 1.0, "the fallen offices have a short, quiet echo with outdoor reflections turned down")
	clear(a)
	await close_thunder(a)
	await window_echo(a, 1, "arch", 0.103)
	await window_echo(a, 11, "tile", 0.0785)
	await window_echo(a, 264315, "crypt", 0.056)
	await drone_echo(a)
	a.free()

func close_thunder(a: Node3D) -> void:
	var guns := AudioServer.get_bus_index("Rooftop guns")
	var crowd := AudioServer.get_bus_index("World enemies")
	var thunder := AudioServer.get_bus_index("Thunder")
	var base := AudioServer.get_bus_volume_db(guns)
	a.heard.erase("city_crack")
	a.city.bolt.home(a.player.position + Vector3.RIGHT * 6)
	var lowest := 0.0
	for i in 20:
		await physics_frame
		lowest = minf(lowest, a.Sfx.blackout.volume_db)
	check(is_zero_approx(lowest), "the mix stays on through the flash and the clap")
	for cue in ["roof_bolt", "city_crack"]:
		var voice = get_first_node_in_group("playing_" + cue)
		check(cue in a.heard and voice and voice.bus == "Thunder", cue + " still reaches the player over the fight")
	check(is_zero_approx(AudioServer.get_bus_volume_db(thunder)), "the bolt and the clap stay at full level")
	for bus in [guns, crowd]:
		check(is_equal_approx(AudioServer.get_bus_volume_db(bus), base - 12), "a close strike lowers the fight without silence")
	await frames(40)
	var rising := AudioServer.get_bus_volume_db(guns)
	await frames(55)
	check(rising > base - 12 and rising < base and is_equal_approx(AudioServer.get_bus_volume_db(guns), base), "the fight returns under the rumble")

func window_echo(a: Node3D, tower: int, wall: String, wet: float) -> void:
	var p = a.player
	var sfx = a.Sfx
	var room: AudioEffectReverb = AudioServer.get_bus_effect(1, 0)
	a.tower_seed = tower
	a.go_to_floor(2)
	a.timer = INF
	a.alive = 100
	await frames(90)
	var phones: bool = sfx.headphones
	for output in [false, true]:
		sfx.output(output)
		var expected := wet * 0.72 * (1.375 if output else 1.0)
		check(a.shell.look.wall == wall and absf(room.wet - expected) < 0.003, "%s by the stairs, headphones %s, echo %.4f" % [wall, output, room.wet])
	sfx.output(phones)
	a.hud.console.run("edge")
	await frames(100)
	check(p.edge.hangs() and room.wet == 0, "no room echo while hanging outside tower %d" % tower)
	sfx.output(not phones)
	check(room.wet == 0, "changing output keeps the ledge dry")
	sfx.output(phones)
	for bus in [2, 4]:
		var taps: AudioEffectDelay = AudioServer.get_bus_effect(bus, 0)
		check(not taps.tap1_active and not taps.tap2_active, "no delayed shots outside on %s" % AudioServer.get_bus_name(bus))
	p.edge.pull_up()
	await frames(145)
	check(p.edge.how == "" and room.wet > 0.02 and room.wet < 0.15, "the echo returns after climbing back into tower %d" % tower)
	for bus in [2, 4]:
		var taps: AudioEffectDelay = AudioServer.get_bus_effect(bus, 0)
		var open_air: bool = sfx.shelter < 1.0
		check(taps.tap1_active == open_air and taps.tap2_active == open_air, "after the climb only open air carries %s" % AudioServer.get_bus_name(bus))

func drone_echo(a: Node3D) -> void:
	var p = a.player
	for cell: Vector2i in a.shell.covered:
		if a.map.get(cell) == ".":
			p.position = a.cell_center(cell.x, cell.y) + a.level.position
			break
	p.kit.add("drone")
	p.kit.begin(0)
	await frames(120)
	var room: AudioEffectReverb = AudioServer.get_bus_effect(1, 0)
	check(a.cover == 1 and room.room_size < 0.45 and room.wet > 0.05 and room.wet < 0.08, "short stone reflections under the catacomb ceiling")
	check(a.sounds.ambience.volume_db <= a.Sfx.LEVELS.wind + a.city.now.wind * 5 - 13, "the wind recedes under the ceiling")
	for index in [2, 4]:
		var taps: AudioEffectDelay = AudioServer.get_bus_effect(index, 0)
		check(not taps.tap1_active and not taps.tap2_active, "no outdoor repeats under the ceiling")
	var motor = get_first_node_in_group("playing_quad")
	check(is_instance_valid(motor), "the gun drone starts indoors")
	if not is_instance_valid(motor):
		return
	motor.get_parent().fire(-p.basis.z)
	a.play("gun_pistol")
	for cue in ["quad", "burst_fire", "gun_pistol", "step"]:
		var sound = a.play(cue, p.position) if cue == "step" else get_first_node_in_group("playing_" + cue)
		var index := AudioServer.get_bus_index(sound.bus) if sound else -1
		while index > 1:
			index = AudioServer.get_bus_index(AudioServer.get_bus_send(index))
		check(index == 1, cue + " reaches the same World reverb")

func wares() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	# Empty shells, each shell alone, and in view although the player is walking
	clear(a)
	for id: String in ["sawed_off", "revolver"]:
		stand_at(a, p, Vector3(18, 0, 3))
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		await frames(40)
		var loose := func() -> Array: return a.game.get_children().filter(func(n): return n is RigidBody3D and not n.has_meta("zombie") and not n.is_in_group("gibs"))
		var had: Array = loose.call()
		p.weapon().ammo = 0
		Input.action_press("forward")
		var out := []
		for i in 120:
			await physics_frame
			out = loose.call().filter(func(b): return b not in had)
			if out:
				break
		await frames(24)
		Input.action_release("forward")
		var seen: int = out.filter(func(b): return p.camera.is_position_in_frustum(b.global_position)).size()
		check(out.size() == (2 if id == "sawed_off" else 6) and (seen == 2 or id != "sawed_off"), "a %s throws the empty shells out one by one (%d, %d still in view)" % [id, out.size(), seen])

	# Wherever you look, and whatever you do, you never see where your arms end
	var ends := []
	var longest := 0.0
	for id: String in ["pistol", "sawed_off", "rifle", "minigun", "crossbow", "bow", "scythe", "tesla"]:
		for doing: String in ["", "aim", "reload", "melee", "shoot", "sprint"]:
			stand_at(a, p, Vector3(18, 0, 12))
			p.guns.assign([a.Guns.make(id)])
			p.loadout.equip(0)
			await frames(30)
			p.stamina = 1.0
			p.blow = 9.0
			if doing == "reload":
				p.weapon().ammo = 0
			elif doing == "melee":
				p.blows.melee()
			elif doing == "sprint":
				Input.action_press("forward")
			if doing in ["aim", "shoot", "sprint"]:
				Input.action_press(doing)
			for i in 24:
				p.camera.rotation.x = lerpf(-1.55, 1.55, (i * 7 % 24) / 23.0)
				await frames(2)
				for arm in p.limbs.arms:
					var m: MeshInstance3D = arm[0]
					if not m.visible:
						continue
					longest = maxf(longest, m.basis.z.length())
					var size: Vector3 = m.mesh.get_aabb().size / 2
					for corner in 4: # of the upper end of the arm
						var at: Vector3 = m.global_transform * (m.mesh.get_aabb().get_center() + Vector3(size.x * (corner % 2 * 2 - 1), size.y * (corner / 2 * 2 - 1), -size.z))
						if p.camera.is_position_in_frustum(at):
							ends.append([id, doing, snappedf(p.camera.rotation.x, 0.1)])
			for action: String in ["forward", "aim", "shoot", "sprint"]:
				Input.action_release(action)
	check(ends.is_empty(), "you never see where your arms end %s" % [ends.slice(0, 6)])
	check(longest < 1.1, "and the arms never stretch, whatever the player does with whatever gun (%.2f times as long at most)" % longest)

	# A dodge is one long, low stride
	stand_at(a, p, Vector3(18, 0, 12))
	await frames(30)
	p.stamina = 1.0
	var started: Vector3 = p.position
	var lowest := 9.0
	p.dodge(Vector2.RIGHT)
	for i in 60:
		await physics_frame
		lowest = minf(lowest, p.head.position.y)
	check(p.position.distance_to(started) > 3.8 and p.position.distance_to(started) < 5, "a dodge takes you a few metres (%.1f)" % p.position.distance_to(started))
	check(lowest < 1.52 and p.head.position.y > 1.57 and absf(p.head.rotation.z) < 0.03, "low, and back up again (%.2f, %.2f m)" % [lowest, p.head.position.y])

	# Hitting with the gun
	clear(a)
	p.guns.assign([a.Guns.make("rifle")])
	p.loadout.equip(0)
	p.position = Vector3(18, 0, 3)
	p.rotation.y = PI
	p.camera.rotation = Vector3.ZERO
	p.blow = 9.0
	p.stamina = 1.0
	p.winded = false
	var hit_one
	for tries in 3: # one blow in a hundred takes the head off
		if hit_one:
			hit_one.free()
		hit_one = dummy(a, Vector3(18, 0, 4.8))
		hit_one.strike = 0.1
		p.blow = 9.0
		p.weapon().ammo = 5
		p.reloading = 1.0
		p.blows.melee()
		check(hit_one.health == 100000 and p.reloading == 0, "a blow drops the reload, and takes a moment to land")
		await frames(16)
		if hit_one.health > 0:
			break
		await frames(60)
	check(hit_one.health < 100000 and hit_one.reeling > 0 and hit_one.strike > 1, "the blow hurts, and spoils the zombie's own blow (%d)" % (100000 - hit_one.health))
	await frames(30)
	check(hit_one.position.z > 5.3, "and knocks the zombie back (%.1f m)" % (hit_one.position.z - 4.8))
	var down = dummy(a, p.position + Vector3(0, 0, 1.3))
	down.crawling = true
	p.blow = 9.0
	p.winded = false
	p.blows.melee()
	await frames(16)
	check(100000 - down.health >= 170, "a crawler gets stamped on (%d)" % (100000 - down.health))
	p.rotation.y = 0

	# Pistols hit one-handed, long guns butt first
	var wrong_blows := []
	for id in a.Guns.ALL:
		if id == "scythe":
			continue
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		p.blow = 0.12
		await frames(3)
		var g: Node3D = p.hands[0]
		var other: Node3D = g.get_node("left" if id != "bow" else "right")
		var letting_go: float = g.to_global(other.get_meta("rest")).distance_to(other.global_position)
		var butt_ahead: float = p.camera.to_local(g.global_position).z - p.camera.to_local(g.to_global(a.Guns.Armory.butt(id))).z
		if (letting_go < 0.1 or butt_ahead > 0) if id in p.blows.WHIPS else (letting_go > 0.01 or butt_ahead < 0.02):
			wrong_blows.append([id, letting_go, butt_ahead])
	check(wrong_blows.is_empty(), "pistols hit one-handed and long guns with the butt %s" % [wrong_blows])
	p.blow = 9.0
	await frames(2)
	check(p.hands[0].get_node("left").position.distance_to(p.hands[0].get_node("left").get_meta("rest")) < 0.01, "and the hands go back")
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)

	# A pair throws the magazines out to either side
	p.guns.assign([a.Guns.make("pistol", 1)])
	p.loadout.equip(0)
	p.weapon().ammo = 3
	get_nodes_in_group("gibs").map(func(g): g.free())
	p.reload_time = p.weapon().stats.reload
	p.reloading = p.reload_time
	var flung := {} # magazine: which way the magazine goes, to the right of the player
	while p.reloading > 0:
		await physics_frame
		for g in get_nodes_in_group("gibs"):
			if g not in flung:
				flung[g] = g.linear_velocity.dot(p.basis.x)
	check(flung.size() == 2 and flung.values()[0] < -1.5 and flung.values()[1] > 1.5, "a pair flings one magazine left, then one right %s" % [flung.values()])
	await frames(3)
	check(p.weapon().ammo == 20 and p.hands.all(func(h): return h.get_node("mag").visible and h.get_node("mag").position.distance_to(h.get_node("mag").get_meta("rest")) < 0.001 and absf(h.rotation.z) < 0.01), "and has two fresh magazines in")
	# The rifle's new magazine knocks out the old one
	p.guns.assign([a.Guns.make("rifle")])
	p.loadout.equip(0)
	p.weapon().ammo = 0
	get_nodes_in_group("gibs").map(func(g): g.free())
	p.reload_time = p.weapon().stats.reload
	p.reloading = p.reload_time
	var both_there := false
	var knocked := 0.0
	while p.reloading > 0:
		await physics_frame
		var rifle: Node3D = p.hands[0]
		both_there = both_there or rifle.get_node("mag").visible and rifle.get_node("fresh").visible
		for g in get_nodes_in_group("gibs"):
			knocked = maxf(knocked, -g.linear_velocity.dot(p.basis.z))
	await frames(3)
	check(both_there and knocked > 2, "the rifle's new magazine knocks the old one out (%.1f m/s)" % knocked)
	check(p.hands[0].get_node("mag").visible and not p.hands[0].get_node("fresh").visible and p.weapon().ammo == 30, "and is in")
	check(a.Guns.SIGHTS.values().all(func(s): return s.fov >= 50), "no sight takes away what's beside you")
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)

	# Iron sights stand on the gun, and not all guns have the same
	var floating_sights := []
	for id in a.Guns.ALL:
		var g: Node3D = a.Guns.model(id)
		if g.has_meta("front") and a.Guns.top_at(id, g.get_meta("front")) < -0.5:
			floating_sights.append(id)
		g.free()
	check(floating_sights.is_empty(), "no iron sight floats %s" % [floating_sights])

	# The sawed-off is for up close
	var sawn: Dictionary = a.Guns.make("sawed_off").stats
	check(a.Guns.at_range(sawn, 5) == 1 and a.Guns.at_range(sawn, 12) < 0.35 and a.Guns.at_range(sawn, 30) < 0.1, "the sawed-off loses damage over distance")
	check(a.Guns.at_range(a.Guns.make("rifle").stats, 60) == 1, "the rifle doesn't")
	var took := []
	for metres: float in [4.0, 16.0]:
		clear(a)
		p.guns.assign([a.Guns.make("sawed_off")])
		p.loadout.equip(0)
		p.position = Vector3(18, 0, 3)
		var target_there = dummy(a, Vector3(18, 0, 3 + metres))
		await frames(2)
		p.camera.rotation = Vector3.ZERO
		p.head.rotation = Vector3.ZERO
		aim(p, target_there.pieces[0].mesh.global_position)
		p.shots.shoot(p.weapon())
		took.append(100000 - target_there.health)
	check(took[1] < took[0] / 3, "so a far shot does far less (%d at 4 m, %d at 16 m)" % took)
	clear(a)
	var across = dummy(a, Vector3(18, 0, 3 + 12))
	await frames(2)
	p.camera.rotation = Vector3.ZERO
	Input.action_press("aim") # shots go where the raised gun points
	await frames(50)
	for k in 3: # the gun settles on where the player looks
		aim(p, across.pieces[1].mesh.global_position)
		await frames(12)
	for k in 20:
		p.shots.bullets(sawn)
	check(across.health < 100000 and 100000 - across.health < 20 * 60, "aiming at a head 12 m away doesn't kill with the shotgun (%d a shot)" % ((100000 - across.health) / 20))
	Input.action_release("aim")
	clear(a)
	await frames(40)

	# What the gunsmith fits to the sawed-off
	var far_zombies := {}
	for fit: String in ["", "slug", "choke"]:
		for metres: float in [3.0, 9.0, 20.0]:
			p.guns.assign([a.Guns.make("sawed_off", 0, fit) if fit != "choke" else a.Guns.make("sawed_off", 0, "", {muzzle = "sawed_off_choke"})])
			p.loadout.equip(0)
			var total := 0
			for k in 6: # a new zombie each time, or the shot goes through the holes
				clear(a)
				var there = dummy(a, Vector3(18, 0, 3 + metres))
				await frames(2)
				p.kick.at = Vector3.ZERO
				p.camera.rotation = Vector3.ZERO
				p.head.rotation = Vector3.ZERO
				aim(p, there.pieces[0].mesh.global_position)
				p.shots.bullets(p.weapon().stats)
				total += 100000 - there.health
			far_zombies["%s %d" % [fit, metres]] = total / 6
	check(far_zombies["slug 20"] > 120 and far_zombies[" 20"] < 20, "a slug hits hard from far away %s" % [far_zombies])
	check(far_zombies["choke 9"] > far_zombies[" 9"] * 1.7 and far_zombies["choke 20"] < 40, "a choke holds buckshot together, up to a point")
	check(far_zombies[" 3"] > far_zombies["slug 3"] * 0.8, "up close buckshot is still worth having")
	clear(a)
	p.guns.assign([a.Guns.make("sawed_off"), a.Guns.make("pistol")])
	p.loadout.equip(1)
	p.guns[0].ammo = 1
	p.guns[0].reserve = 7
	p.loadout.equip(0)
	var smith = a.yard.stand("bench", "", p.position + Vector3(0, 0, 1.55), PI, 0.0)
	a.cash = 5000
	p.rotation.y = PI
	await frames(60)
	var on_top := func() -> Array: return smith.racks.map(func(r): return r.id).filter(func(id): return id in a.Guns.FITS)
	check(on_top.call().size() == 2 and smith.racks.size() == 2 + a.Guns.Extras.Sets.of("sawed_off").size() and smith.racks.all(func(r): return smith.Bench.goes_on(p.weapon(), r.id)), "the gunsmith has two special attachments and the parts for your gun, and nothing for other guns %s" % [smith.racks.map(func(r): return r.id)])
	smith.use()
	await frames(40)
	var offered := []
	for want: String in ["slug", "dragon"]:
		var r: Dictionary = smith.racks.filter(func(rack): return rack.id == want)[0]
		aim(p, smith.to_global(Vector3(r.at.x, r.at.y, smith.BOARDS + 0.05)))
		await frames(4)
		offered.append(smith.item)
	check(offered == ["slug", "dragon"], "you look at what you want %s" % [offered])
	p.holds.on.bench.use()
	await frames(90)
	check(p.guns[0].fit == "dragon" and p.guns[0].ammo == 1 and p.guns[0].reserve == 7 and a.cash == 5000 - a.Guns.FITS.dragon.price, "and the dragon's breath is on the player's gun, with the shells still in the gun")
	p.holds.drop("bench")
	await frames(20)
	p.guns[0].extras = {rail = "sawed_off_torch"}
	p.loadout.hand_over()
	p.loadout.take_back()
	check(p.weapon().fit == "dragon" and p.weapon().level == 1 and p.weapon().stats.pellets == 14 and p.weapon().extras.size() == 1, "Black Forge leaves the attachment and the parts on")
	smith.free()

	# The minigun runs away with you from the hip
	p.guns.assign([a.Guns.make("minigun")])
	p.loadout.equip(0)
	var wild := [p.shots.scatter(p.weapon().stats)]
	p.shots.bloom = 1.0
	wild.append(p.shots.scatter(p.weapon().stats))
	p.aim = 1.0
	wild.append(p.shots.scatter(p.weapon().stats))
	p.aim = 0.0
	p.shots.bloom = 0.0
	check(wild[1] > wild[0] * 2 and wild[2] < wild[1] * 0.5, "the longer the player fires a minigun the wilder the minigun gets, less so when the player aims %s" % [wild])

	# Your heart only pounds when you're hurt or out of breath, whatever goes on around you
	var had := [p.health, p.stamina, p.god]
	var pounds := func(health: float, stamina: float) -> bool:
		p.health = int(p.max_health * health)
		p.stamina = stamina
		a.danger.beat = 0.0
		a.danger.level = 1.0
		a.heard.erase("heart")
		a.danger.listen(a, 0.016, 0.0)
		return a.heard.has("heart")
	check(not pounds.call(1.0, 1.0) and pounds.call(0.3, 1.0) and pounds.call(1.0, 0.1), "your heart pounds from wounds and running, never from a fight")
	p.health = had[0]
	p.stamina = had[1]

	# Every gun, soda and attachment says what the player gets, and fits beside the menu
	var long := []
	var say: Array[String] = []
	for id in a.Perks.ALL:
		say.append(a.Perks.ALL[id].what)
	for id in a.Guns.ALL:
		for level in 3:
			say.append_array(a.Guns.about(id, level))
			for fit in a.Guns.FITS:
				if a.Guns.FITS[fit].gun == id:
					say.append_array(a.Guns.about(id, level, fit))
			check(level == 2 or a.Guns.upgrade(id, level)[1] != "", "Black Forge says what the upgrade does to %s %s" % [a.Guns.make(id, level).stats.name, a.Guns.upgrade(id, level) if level < 2 else ""])
	for line in say:
		if a.hud.plain.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > a.hud.BESIDE:
			long.append(line)
	check(long.is_empty(), "every line fits beside the menu %s" % [long])
	var crossed := []
	for size: Vector2 in [Vector2(1192, 770), Vector2(1280, 720), Vector2(1280, 800)]:
		for many in range(1, a.Shop.PERKS.size() + 1):
			var spots: Array = a.hud.tag_spots(many, size)
			for k in spots.size():
				if spots[k].position.x < size.x / 2 + 105 or spots[k].end.y > size.y * 0.55 or range(k).any(func(o: int) -> bool: return spots[o].grow(-0.5).intersects(spots[k])):
					crossed.append([size, many, spots[k]])
	check(crossed.is_empty(), "however many upgrades the player has, no tag hangs over another, the FPS counter or the writing on the wall %s" % [crossed.slice(0, 4)])

	# What the upgrades do
	clear(a)
	var fresh := func(perks: Array) -> void:
		p.perks.clear()
		for id in perks:
			p.add_perk(id)
		p.guns.assign([a.Guns.make("revolver")])
		p.loadout.equip(0)
		p.loadout.stock(p.weapon())
		p.position = Vector3(18, 0, 3)
		clear(a)
	var at_head := func(e) -> void:
		p.camera.rotation = Vector3.ZERO
		p.head.rotation = Vector3.ZERO
		p.kick.at = Vector3.ZERO
		aim(p, e.pieces[1].mesh.global_position)
	# A golden skull: every kill pays double, for a while (the user, 2026-12-31)
	fresh.call([])
	a.carriers.luck = 1.0
	a.carriers.gilded = -INF
	var rich = dummy(a, Vector3(18, 0, 9))
	rich.health = 10
	await frames(3)
	rich.hurt(50)
	await frames(90)
	var golden: Array = a.carriers.loose.values().filter(func(l: Variant) -> bool: return is_instance_valid(l) and l is Node3D and l.has_method("bursts"))
	check(golden.size() == 1 and golden[0].still and absf(golden[0].position.y - a.level.position.y) < 0.4, "a dead enemy leaves a golden skull, and the skull lies on the floor")
	a.carriers.luck = 0.0
	var purse: int = a.cash
	a.earn(100)
	var once: int = a.cash - purse
	p.position = golden[0].position * Vector3(1, 0, 1) + Vector3.UP * (a.level.position.y + 0.05)
	await frames(5)
	check(a.carriers.double > 29 and a.carriers.loose.is_empty(), "the player walks over the skull: double money for %.0f seconds" % a.carriers.double)
	purse = a.cash
	a.earn(100)
	check(a.cash - purse == once * 2, "and everything pays twice (%d instead of %d)" % [a.cash - purse, once])
	a.carriers.double = 0.02
	await frames(5)
	purse = a.cash
	a.earn(100)
	check(a.cash - purse == once, "and later as before")
	a.carriers.luck = 1 / a.Carrier.ONE_IN
	fresh.call(["kin", "steady"])
	var row := []
	for i in 4:
		row.append(dummy(a, Vector3(17 + i, 0, 8 + i)))
		row[i].health = 50
	await frames(3)
	at_head.call(row[0])
	p.shots.luck = 1.0
	p.shots.shoot(p.weapon())
	p.shots.luck = a.Perks.LUCK
	check(p.weapon().ammo == p.weapon().stats.mag, "Steady Hands: and costs nothing, with some luck")
	check(row.all(func(e): return e.health <= 0), "Next of Kin: one headshot goes down the row, with some luck")
	var others := 0 # and without luck only the enemy who was hit
	for go in 2:
		clear(a)
		var pair := [dummy(a, Vector3(17, 0, 8)), dummy(a, Vector3(18, 0, 9))]
		pair[0].health = 50
		pair[1].health = 50
		await frames(3)
		at_head.call(pair[0])
		p.shots.luck = 0.0
		p.weapon().ammo = 5
		p.shots.shoot(p.weapon())
		others += int(pair[1].health <= 0)
	p.shots.luck = a.Perks.LUCK
	check(others == 0 and a.Perks.LUCK <= 0.2, "and without luck nobody else dies")
	p.loadout.stock(p.weapon())
	fresh.call(["words"])
	var last_one = dummy(a, Vector3(18, 0, 7))
	await frames(3)
	at_head.call(last_one)
	p.weapon().ammo = 1
	p.shots.shoot(p.weapon())
	check(100000 - last_one.health == 130 * 8, "Last Words: the last round hits four times as hard (%d)" % (100000 - last_one.health))
	fresh.call(["heavy"])
	var shoved = dummy(a, Vector3(18, 0, 7))
	await frames(3)
	p.shots.hits = 4
	at_head.call(shoved)
	p.shots.shoot(p.weapon())
	check(shoved.thrown, "Heavy Hands: the fifth hit throws the zombie")
	fresh.call(["dominoes"])
	var pin = dummy(a, Vector3(18, 0, 10))
	var ball = dummy(a, Vector3(18, 0, 7))
	ball.launch(Vector3.BACK, 16)
	await frames(30)
	check(pin.thrown, "Dominoes: thrown zombies knock other zombies over")
	fresh.call(["boots"])
	var booted = dummy(a, p.position + Vector3(0, 0, 1.7))
	p.rotation.y = PI
	p.dash = 1.0
	p.velocity = Vector3.BACK * 7
	p.move_and_slide()
	p.wade()
	check(not booted.thrown, "Steel Toes: a zombie further than an arm away stays (the user)")
	booted.position = p.position + Vector3(0, 0, 0.9)
	p.velocity = Vector3.BACK * 7
	p.wade()
	check(booted.thrown and p.velocity.length() < 5, "and running into the zombie sends the zombie flying")
	fresh.call(["evict"])
	p.health = 50
	a.cash = 0
	var faller = dummy(a, Vector3(18, 0, 7))
	faller.launch(Vector3.BACK, 1)
	for b in faller.parts:
		b.global_position.y -= 20
	await frames(3)
	check(a.cash >= 150 and p.health == 65, "Eviction Bonus: pays and heals ($%d, %d health)" % [a.cash, p.health])
	fresh.call(["drinker"])
	p.health = 50
	var armed = dummy(a, Vector3(18, 0, 7))
	armed.sever(3, Vector3.UP)
	armed.lose(3)
	check(p.health == 58, "Blood Drinker: a lost arm heals you (%d)" % p.health)
	fresh.call(["splash"])
	var bomb = dummy(a, Vector3(18, 0, 8))
	var beside = dummy(a, Vector3(19.5, 0, 8))
	bomb.crawling = true
	bomb.hurt(200000)
	await frames(3)
	check(beside.health < 100000, "Splash Zone: a dead crawler goes off")
	fresh.call(["frost"])
	p.guns.assign([a.Guns.make("smg")]) # a revolver might kill the zombie first
	p.loadout.equip(0)
	p.weapon().stats.damage = 1 # or the zombie has no chest left before the zombie is cold
	var chilly = dummy(a, Vector3(18, 0, 7))
	for i in 60: # the zombie moves when hit, so some shots miss
		at_head.call(chilly)
		aim(p, chilly.pieces[0].mesh.global_position)
		if chilly.frozen <= 0:
			p.shots.shoot(p.weapon())
		await physics_frame
	check(chilly.frozen > 0, "Cold Hands: enough shots freeze the zombie")
	await frames(20)
	check(chilly.frozen <= 0 or chilly.skin.emission.b > 0.8 and chilly.skin.emission_energy_multiplier > 0.4, "and the player can see the ice")
	fresh.call(["shards"])
	var block = dummy(a, Vector3(18, 0, 8))
	var far_off = dummy(a, Vector3(22.5, 0, 8))
	block.chill(1.0, 1, 100)
	block.hurt(1)
	await frames(5)
	check(far_off.health < 100000 and far_off.cold > 0.3, "Shards: a frozen one bursts wide and chills the rest")
	fresh.call(["deep"])
	check(p.weapon().stats.mag == 9, "Deep Pockets: bigger magazines")
	fresh.call(["goods"])
	a.cash = 0
	a.earn(100)
	check(a.cash == 150, "Grave Goods: 50% more money")
	await more_upgrades(a, p, fresh, at_head)
	await two_ways(a, p)
	p.perks.clear()
	p.health = p.max_health
	p.rotation.y = 0
	p.guns.assign([a.Guns.make("pistol"), a.Guns.make("tesla")])
	p.loadout.equip(1)
	clear(a)

	# Perks
	# Sodas are gone when you die, but not what's from a coffin.
	p.perks.clear()
	for id: String in ["skull", "hands", "feet", "grip", "deep"]:
		p.add_perk(id)
	var strong: int = p.max_health
	p.lose_sodas()
	check(strong == 175 and p.max_health == 100 and p.perks == ["deep"], "you lose every soda you had, but nothing from the coffins (%s)" % [p.perks])
	p.health = 50

	# Console
	var con = a.hud.console
	con.run("give grav 2")
	check(p.weapon().id == "gravity" and p.weapon().level == 2, "console gives a gun by part of the gun's name")
	con.run("give smg")
	con.run("pap")
	check(p.weapon().level == 1, "console forges")
	a.cash = 0
	con.run("money 1234")
	check(a.cash == 1234, "console gives money")
	con.run("health 5000")
	var much: int = p.health
	p.health = 10
	con.run("health")
	check(much > 5000 and p.health == much, "console gives health, and heals")
	con.run("god")
	p.safe = 0
	p.hurt(1000, p.position)
	check(p.health > 0 and not a.over, "console god mode")
	con.run("god")
	for what: String in ["ammo", "axe", "nuke"]:
		con.run("drop " + what)
	await frames(8)
	var put: Array = a.carriers.loose.values()
	check(put.size() == 3 and put.all(func(d): return is_instance_valid(d) and d.global_position.distance_to(p.position) < 5.5), "console puts what carriers wear in front of the player")
	for d in put:
		d.free()
	a.carriers.loose.clear()
	con.run("carry bomb")
	check(get_nodes_in_group("enemies").any(func(e): return e.gear and e.gear.what == "bomb"), "and sends the player a carrier with the warhead on")
	clear(a)
	con.run("perk all")
	check(p.perks.size() == a.Perks.ALL.size(), "console gives perks")
	var aloft := Aloft.new()
	aloft.position = Vector3(-40, 5.5, -40)
	a.game.add_child(aloft)
	aloft.add_to_group("shops")
	var stood: Vector3 = p.position
	var says: String = con.run("go press")
	check(p.position == stood or a.map.get(a.cell_of(p.position), " ") != " ", "`go` never goes to a stand of the next floor (%s, %s)" % [says, p.position])
	p.position = stood
	aloft.free()
	con.run("see") # the one that nobody can find
	var lost = dummy(a, p.position + p.basis.z * 6 + Vector3.DOWN * 3)
	con.run("spawn walker 2")
	await frames(6)
	var seen: Array = con.seer.everybody()
	check(lost in seen and seen.size() >= 3 and " m down" in con.seer.doing(lost) and "%d here" % get_nodes_in_group("enemies").size() in con.seer.waits_for(), "console shows everybody through walls (%s, %s)" % [con.seer.doing(lost), con.seer.waits_for()])
	lost.free()
	con.run("see")
	await frames(2)
	check(con.seer == null, "and stops when the player types the command again")
	var target: Node3D = dummy(a, p.position - p.basis.z * 3)
	con.run("boxes")
	await frames(4)
	var lines: Array = con.solids.get_children().filter(func(l: MeshInstance3D) -> bool: return l.visible)
	var colors := {}
	for l: MeshInstance3D in lines:
		var c: String = l.get_surface_override_material(0).albedo_color.to_html(false)
		colors[c] = colors.get(c, 0) + 1
	check(colors.get("ff4a3a", 0) > 0 and colors.get("5aff6a", 0) > 3 and colors.get("4aa8ff", 0) > 0 and lines.all(func(l: MeshInstance3D) -> bool: return l.mesh.get_surface_count() > 0), "console shows the bodies that bullets and boots meet: enemies, walls and fences %s" % [colors])
	con.run("boxes 2")
	await frames(3)
	check(con.solids.get_children().filter(func(l: MeshInstance3D) -> bool: return l.visible).size() < lines.size(), "or only the bodies close by")
	target.free()
	await frames(2)
	con.run("boxes")
	check(con.solids == null, "and no lines when the player types the command again")
	p.perks.clear()
	clear(a)
	con.run("floor 10")
	await frames(30)
	check(a.wave == 10 and p.position.y > a.floor_y(10) - 0.1 and p.is_on_floor(), "console goes to a floor")
	con.run("spawn runner 3")
	check(get_nodes_in_group("enemies").size() >= 3, "console spawns zombies")
	con.run("kill")
	check(con.run("nonsense").begins_with("No such"), "console explains what went wrong")
	con.suggest("gi")
	con.entry.text = "gi"
	con.complete()
	check(con.entry.text == "give " and "minigun" in con.hint.text, "Tab finishes a command and lists the names")
	con.suggest("give mini")
	con.complete()
	check(con.entry.text == "give minigun", "Tab finishes a name")
	con.suggest("spawn ")
	con.complete()
	var choice: String = con.entry.text
	con.complete()
	check(choice == "spawn walker" and con.entry.text == "spawn runner", "Tab again goes to the next one")
	for slip: Array in [["flor", "floor"], ["folor", "floor"], ["spwan", "spawn"], ["reprot", "report"], ["give rifel", "give rifle"], ["give pistl", "give pistol"], ["spawn runer", "spawn runner"]]:
		con.suggest(slip[0])
		check(con.cycle and con.cycle[0] == slip[1], "%s means %s %s" % [slip[0], slip[1], con.cycle])
	con.suggest("fal")
	check(con.cycle.slice(0, 2) == ["fall", "freefall"], "what begins like that still comes first %s" % [con.cycle])
	con.suggest("cras")
	check(con.cycle == ["crash"], "and nothing else is listed while a name has the letters %s" % [con.cycle])
	con.suggest("zzz")
	check(not con.hint.visible, "no suggestions for nonsense")
	strip(a)
	con.run("floor 1")
	await frames(5)

	# Boss
	clear(a)
	p.position = Vector3(18, 0, 3)
	p.loadout.take("rifle")
	var corpse = dummy(a, Vector3(18, 0, 8))
	corpse.health = 1
	corpse.max_health = 80
	corpse.hurt(5)
	await frames(100)
	var behind = dummy(a, Vector3(18, 0, 14))
	var chest: RigidBody3D = corpse.parts[0]
	aim(p, chest.global_position)
	var whole: float = corpse.pieces.reduce(func(sum, piece): return sum + piece.get("left", 1.0), 0.0)
	var points: int = a.score
	p.aim = 0.0 # down the sights the shot goes where the barrel points, which takes a frame
	p.shots.shoot(p.weapon())
	var fastest := 0.0
	for i in 4:
		await physics_frame
		for b in corpse.parts:
			fastest = maxf(fastest, b.linear_velocity.length())
	var after: float = corpse.pieces.reduce(func(sum, piece): return sum + piece.get("left", 1.0), 0.0)
	check(after < whole and (fastest > 0.4 or corpse.parts.size() < 11), "a body still bleeds and moves when the player shoots the body (%.2f to %.2f, %.1f m/s)" % [whole, after, fastest])
	check(a.score == points, "but pays nothing")
	aim(p, Vector3(18, 0.35, 8))
	behind.position = Vector3(18, 0, 9.2)
	var unhurt: int = behind.health
	for i in 6:
		p.cooldown = 0
		aim(p, behind.position + Vector3.UP * 0.9)
		p.shots.shoot(p.weapon())
	await frames(3)
	check(behind.health < unhurt, "and doesn't shield the living")
	behind.position = Vector3(8, 0, 26) # the living zombie would shield the dead
	for i in 12:
		if is_instance_valid(corpse) and corpse.parts:
			var dir: Vector3 = (corpse.parts[i % corpse.parts.size()].global_position - p.camera.global_position).normalized()
			p.shots.maul(p.shots.trace(dir, 0).dead, p.weapon().stats, dir) # not shoot(), whose recoil spoils the aim
			await physics_frame
	await frames(3)
	check(corpse.burst or corpse.parts.size() < 8, "enough shots tear the body apart (%d parts left)" % corpse.parts.size())
	a.blast(corpse.position + Vector3.UP, 4, 200)
	await frames(30)
	check(is_instance_valid(p), "blowing up what's left is fine")
	clear(a)
	a.wave = 4
	a.start_wave()
	a.to_spawn = 0
	a.spawn_enemy()
	var boss = a.boss
	check(boss.kind == "boss" and boss.health > 1500, "floor 5 has a boss (%d health)" % boss.health)
	boss.launch(Vector3.BACK, 30)
	check(not boss.thrown, "bosses can't be thrown")
	p.position = Vector3(18, 0, 16)
	p.health = 100
	p.safe = 0
	for i in 60 * 40:
		await physics_frame
		if p.health < 100:
			break
	check(p.health < 80, "the boss reaches you and hits hard (%d left)" % p.health)
	a.free()
