extends "res://test/test_fps.gd"
# The basic rules, floor 102, and a bot that clears and climbs three floors.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_rules.gd -- rules

# How many lines the 3D view is drawn with, when the player looks at another app and comes back.
class Watched extends "res://game/lines.gd":
	var seen := true
	func is_seen() -> bool:
		return seen

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["rules"]:
			await away_from_the_game()
			await rules()
			await edges()
		["high"]: await high_up()
		["bot"]: await bot()
		_: check(false, "pass rules or high or bot after --")
	await finish()

func away_from_the_game() -> void:
	await process_frame # there is no window before
	var here := Node3D.new()
	root.add_child(here)
	var l := Watched.new(here)
	l.takes = 12.0
	l.learns(80.0, 120.0)
	check(l.lines < l.most(), "a slow graphics chip gets fewer lines (%d)" % l.lines)
	l.lines = l.most() * l.LEAST
	l.patience = 16
	l.takes = 4.5
	var looks := 0 # three each second
	while l.lines < l.most() and looks < 200:
		l.learns(120.0, 120.0)
		looks += 1
	check(looks < 25, "all lines are back a few seconds after a heavy moment, when the chip has time to spare (%d looks)" % looks)
	l.takes = 6.6
	l.learns(100.0, 120.0)
	l.takes = 6.7
	l.learns(100.0, 120.0)
	var fewer: float = l.lines
	for i in 7:
		l.learns(120.0, 120.0)
	check(fewer < l.most() and l.lines == fewer, "a chip that is nearly busy waits before the next step up (%d lines)" % l.lines)
	l.seen = false
	l.step()
	l.lines = l.most() * l.LEAST
	l.seen = true
	l.step()
	check(l.lines == l.most() and l.since > Time.get_ticks_usec(), "all lines are back at once when the player comes back to the game, and the next second doesn't count")
	here.free()

func rules() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var z: float = p.position.z
	Input.action_press("forward")
	await frames(40)
	Input.action_release("forward")
	check(p.position.z < z - 2, "W moves forward")
	var from: Vector3 = p.position
	a.timer = 999.0 # no zombies yet
	p.position = Vector3(6, 0, 22) # where the stairs go, so nothing is in the way
	p.rotation.y = 0
	Input.action_press("forward")
	await frames(20)
	var walking: float = p.velocity.length()
	Input.action_press("sprint")
	await frames(40)
	check(p.velocity.length() > walking * 1.4 and p.dash == 1, "sprinting is faster and lowers the gun (%.1f to %.1f m/s)" % [walking, p.velocity.length()])
	var loaded: int = p.weapon().ammo
	Input.action_press("shoot")
	await frames(2)
	check(not p.sprinting and p.weapon().ammo == loaded, "shooting ends the sprint, but the gun has to come up first")
	await frames(14)
	check(p.weapon().ammo == loaded - 1, "and then the gun fires")
	Input.action_release("shoot")
	for i in 60 * 8:
		await physics_frame
		p.position.z = 22
		if p.winded:
			break
	check(p.winded and p.stamina <= 0, "you run out of breath")
	await frames(2)
	check(not p.sprinting, "and then you can only walk")
	Input.action_release("forward")
	Input.action_release("sprint")
	await frames(60 * 6)
	check(p.stamina == 1 and not p.winded, "resting gives the breath back")
	p.loadout.fill(p.weapon())
	p.weapon().ammo = 1
	await click()
	Input.action_press("forward")
	Input.action_press("sprint")
	await frames(4)
	check(p.sprinting and p.reloading <= 0, "you can drop a reload to run")
	Input.action_release("forward")
	Input.action_release("sprint")
	p.loadout.fill(p.weapon())
	p.reloading = 0
	await frames(60 * 4)
	p.position = Vector3(6, 0, 16)
	p.velocity = Vector3.ZERO
	await frames(2)
	var stood: Vector3 = p.position
	Input.action_press("right")
	Input.action_press("dodge")
	await frames(2)
	Input.action_release("right")
	Input.action_release("dodge")
	var hp: int = p.health
	p.hurt(50, p.position + Vector3.BACK)
	check(p.health == hp and p.stamina < 0.8, "nothing hits the player in a dodge, and a dodge takes breath (%.2f left)" % p.stamina)
	await frames(30)
	check(p.position.x - stood.x > 1.6, "a dodge takes you a few steps aside (%.1f m)" % (p.position.x - stood.x))
	await frames(60 * 4)
	stood = p.position
	Input.action_press("dodge")
	await frames(20)
	Input.action_release("dodge")
	check(p.position.z - stood.z > 1.6, "and backwards when you stand still (%.1f m)" % (p.position.z - stood.z))
	await frames(60 * 4)
	p.position = from
	a.timer = 2.0
	await frames(40)
	Input.action_press("jump")
	await frames(20)
	Input.action_release("jump")
	check(p.position.y > a.CRATE_H, "jump clears a crate (%.2fm)" % p.position.y)

	var mag: int = p.weapon().stats.mag
	Input.action_press("shoot")
	await frames(60)
	check(p.weapon().ammo == mag - 1, "the pistol fires once per click")
	for i in mag - 1:
		await click()
	await frames(5)
	check(p.reloading > 0 and p.weapon().ammo == 0, "an empty magazine reloads without a key press")
	await frames(int(p.weapon().stats.reload * 60) + 10)
	check(p.weapon().ammo == mag, "reload fills the magazine")

	a.hud.show_fps.button_pressed = true
	await frames(40)
	check(a.hud.fps.visible and "FPS" in a.hud.fps.text, "the FPS counter can be turned on (%s)" % a.hud.fps.text)
	a.hud.show_fps.button_pressed = false
	check(not a.hud.fps.visible, "and off")

	p.hurt(10, p.to_global(Vector3.RIGHT))
	p.hurt(10, p.position)
	check(absf(a.hud.arrow.rotation - PI / 2) < 0.01, "damage arrow points right for a hit from the right")
	check(p.health == p.max_health - 10, "two hits at once only count once")
	var looks := []
	for h: int in [100, 60, 30, 10]:
		p.health = h
		looks.append(a.hud.damage())
	check(looks[0] == 0 and looks[1] < 0.2 and looks[3] > 0.7 and looks[3] - looks[2] > looks[2] - looks[1], "the less health, the faster the blood closes in (%s)" % [looks])
	p.health = p.max_health - 10

	# Several floors, because what lands over the hole is random.
	var floating := 0
	for n in range(2, 12):
		var above: Node3D = a.build_floor(n)
		var hole: Rect2 = a.stairwell(n - 1)
		for thing in above.get_children():
			if thing is MeshInstance3D and thing.visible and thing.position.y < 2.5 and hole.has_point(Vector2(thing.position.x, thing.position.z)): # lamps hang from a ceiling
				floating += 1
		above.free()
	check(floating == 0, "nothing floats over the open stairs (%d things)" % floating)

	# A separate game, so the stairs don't get in the way of the rest.
	var b: Node3D = await new_game()
	b.timer = 99
	b.spawn_enemy("walker") # as the console does
	get_nodes_in_group("enemies")[-1].hurt(100000) # never slay_all, which also kills in the other game
	await frames(10)
	check(b.alive == 0 and b.wave == 0 and not b.next, "an enemy who dies before the first wave ends no floor")
	b.wave = 1
	b.floor_cleared()
	var well: Rect2 = b.stairwell(1)
	var under: Vector3 = Vector3(well.get_center().x, 0, well.position.y + 1) # below the high end
	b.player.position = under
	await frames(100)
	check(b.player.position.y < 0.1, "there's room to stand under the stairs")
	var old: Node3D = b.level
	b.player.position = Vector3(well.get_center().x, b.FLOOR_H, well.position.y - 1.5)
	await frames(5)
	check(b.wave == 2 and is_instance_valid(old), "the old floor stays while the hole closes")
	b.player.position = Vector3(well.get_center().x, b.FLOOR_H + 0.1, well.get_center().y)
	await frames(20)
	check(b.player.position.y > b.FLOOR_H - 0.1, "the closing hole already holds you up")
	await frames(100)
	check(not is_instance_valid(old), "the old floor goes once the hole is shut")
	b.free()

	b = await new_game()
	b.wave = 2
	b.spawn_enemy("walker")
	b.timer = 0
	b.later.append([get_nodes_in_group("enemies")[-1].get_instance_id(), "hurt", [100000]]) # as a blast does
	await frames(3)
	check(b.alive == 0 and b.wave == 2 and b.next, "a blast that kills the last one clears the floor, and doesn't skip to the next (floor %d)" % b.wave)
	b.free()

	var lost = get_first_node_in_group("enemies")
	lost.rising = 0
	lost.position.y = 0
	lost.sees = false
	lost.think = 1
	lost.unseen = lost.LOST
	lost.nearest_way = 0
	await frames(2)
	var buried: bool = lost.position.y < -1
	await frames(int(lost.RISE * 60) + 15)
	check(buried and lost.position.y > -0.1, "a lost zombie comes back out of a grave")

	# Left alone, the player should get killed: proves enemies find and hurt you.
	for i in 60 * 60:
		await physics_frame
		if a.over:
			break
	check(a.over, "enemies kill an idle player (floor %d)" % a.wave)
	a.hud.sensitivity.value = 2
	a.hud.movement.value = 0.3
	a.hud.volume.value = 0.5
	a.hud.brightness.value = 0.8
	a.free()

	a = await new_game()
	check(a.hud.sensitivity.value == 2, "mouse sensitivity is remembered")
	check(is_equal_approx(a.hud.movement.value, 0.3), "and so is how much the view moves")
	check(is_equal_approx(a.hud.brightness.value, 0.8) and is_equal_approx(a.air.tonemap_agx_contrast, a.city.Film.contrast(0.8)), "and how light the dark is")
	a.hud.brightness.value = 0.5
	a.hud.movement.value = 1
	check(is_equal_approx(a.hud.volume.value, 0.5) and absf(AudioServer.get_bus_volume_db(0) + 12) < 0.1, "and how loud the game is")
	a.hud.volume.value = 0
	check(AudioServer.get_bus_volume_db(0) < -90, "all the way down is silent")
	a.hud.volume.value = 1
	check(AudioServer.get_bus_volume_db(0) == 0, "and all the way up is as loud as the sounds were made")
	a.free()
	await grave()

# The menu: you lie in your grave before you start, when you pause and when you're dead.
func grave() -> void:
	var a: Node3D = load("res://game/arena.tscn").instantiate()
	a.tower_seed = 1
	a.Gore.at_once = true
	root.add_child(a)
	await frames(5)
	var g = a.hud.grave
	var p = a.player
	check(paused and g.how == "menu" and g.eye.current, "you start in your grave")
	var point := func(at: Vector2, how := "") -> void:
		var e: InputEvent = InputEventMouseButton.new() if how else InputEventMouseMotion.new()
		if how:
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = how == "press"
		e.position = at
		e.global_position = at
		root.push_input(e, true)
	for k in 3: # your head follows the mouse, so what you point at moves a little
		point.call(g.eye.unproject_position(g.spots[2].grip.global_position))
		await frames(40)
	check(g.over == g.spots[2], "the skull on the wall is under your mouse")
	point.call(g.eye.unproject_position(g.spots[2].grip.global_position), "press")
	for x: float in [300, 200, 100, 0]:
		point.call(Vector2(x, 500))
		await frames(3)
	point.call(Vector2(0, 500), "release")
	check(a.hud.volume.value < 0.3 and not a.playing, "pulling the slider turns the game down, and doesn't start the game (%.2f)" % a.hud.volume.value)
	a.hud.volume.value = 1
	a.playing = true
	await frames(10)
	check(not paused and g.rising > 0 and g.eye.current, "you climb out")
	var through := []
	var was: Vector3 = g.eye.global_position
	for i in int(g.RISES * 60) + 10:
		await physics_frame
		var now: Vector3 = g.eye.global_position
		if g.eye.current and (a.ray(was, now, a.WORLD) or a.is_roof(now) and now.y < 0.5):
			through.append([i, now.snappedf(0.1)])
		was = now
	check(through.is_empty(), "over the edge of the roof, and never through the roof or a wall %s" % [through.slice(0, 4)])
	check(p.camera.current and not g.visible, "and are on the roof")
	a.wave = 3
	a.playing = false
	await frames(3)
	check(g.how == "pause" and g.eye.current and g.engraved[1].get_child(0).text == "3", "pausing puts you back, with the floor on your headstone")
	a.playing = true
	await frames(3)
	check(p.camera.current and not g.visible, "and you're out again at once")
	a.game_over()
	await frames(int(g.FALLS[1] * 60) + 130)
	check(g.how == "death" and g.landed and g.engraved.all(func(l) -> bool: return l.visible), "dead, you fall all the way down, and your headstone comes after you")
	var joins: Dictionary = g.spots.filter(func(s: Dictionary) -> bool: return s.has("use") and s.name.text == "JOIN WITH A COPIED CODE")[0]
	joins.use = a.start_over # what joining does after reading the clipboard
	current_scene = a
	for k in 3:
		point.call(g.eye.unproject_position(joins.name.global_position))
		await frames(40)
	point.call(g.eye.unproject_position(joins.name.global_position), "press")
	var stays: bool = a.is_inside_tree()
	await frames(5)
	check(stays and is_instance_valid(current_scene) and current_scene != a, "a click on JOIN builds the game again, but only after the click is over")
	current_scene.free()

func edges() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var l = p.limbs
	var held := [0, 0, 0]
	var on_air := []
	for n: int in [4, 7, 12, 17]:
		a.go_to_floor(n)
		a.timer = INF
		a.alive = 100
		p.guns.assign([a.Guns.make("pistol")])
		p.loadout.equip(0)
		await frames(5)
		var ground: float = a.floor_y(n)
		for cell: Vector2i in a.map:
			if a.map[cell] != "." or cell in a.level.get_meta("taken", {}): # nobody stands inside a machine
				continue
			for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if a.map.get(cell + way, " ") != " ":
					continue
				var out := Vector3(way.x, 0, way.y)
				for k in 3: # on the floor, in a jump, and on a crate
					p.position = a.cell_center(cell.x, cell.y) + out * 0.5 + Vector3.UP * (ground + [0.0, 0.6, 1.25][k])
					p.rotation.y = atan2(-out.x, -out.z) - 0.5
					p.velocity = Vector3.ZERO
					p.force_update_transform()
					l.quiet = 2.0
					l.tired = 0.0
					l.find()
					if l.on == "rail":
						held[k] += 1
						if l.spot.origin.y > ground + 1.3:
							on_air.append([n, k, l.spot.origin.y - ground])
					elif l.on == "wall" and a.ray(l.spot.origin, l.spot.origin + out * 0.4, a.WORLD).is_empty():
						on_air.append([n, k, "wall"])
	check(held[0] > 100 and on_air.is_empty(), "your free hand never holds on to thin air at an edge (%s held, %d in the air %s)" % [held, on_air.size(), on_air.slice(0, 4)])
	a.free()

# However high up, everybody can be killed with an ordinary gun, and the console's "clear" leaves nobody.
func high_up() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	a.timer = INF
	a.wave = 102
	p.god = true
	p.endless = true
	var hard := {}
	for kind: String in a.Enemy.KINDS.keys() + ["leech", "crow"]:
		if kind in a.Enemy.BOSSES:
			continue
		for legless: bool in [false, true]:
			if legless and kind in ["leech", "crow", "floater"]:
				continue
			clear(a)
			a.alive = 100
			p.guns.assign([a.Guns.make("rifle", 1)])
			p.loadout.equip(0)
			p.position = Vector3(18, 0, 26)
			await frames(30)
			var e = a.make_enemy(kind)
			var spot := Vector3(18 if kind != "leech" else 10, 0, 20) # out of the acid the bloated left there, which killed the parasite before the parasite was out
			e.position = spot
			a.game.add_child(e)
			if kind == "leech": # nothing can hit the parasite before the parasite is out
				await frames(60)
				if not is_instance_valid(e): # what the enemy before left behind killed the new enemy
					continue
			e.rising = 0
			e.position = spot
			e.speed = 0
			if kind == "gargoyle":
				e.be("ground")
				e.stay = 99
			if legless:
				for i: int in [2, 4]:
					e.sever(i, Vector3.UP)
					e.lose(i)
			var n := 0
			Input.action_press("shoot")
			while is_instance_valid(e) and e.health > 0 and n < 60 * 40:
				if n % 10 == 0:
					Input.action_release("shoot") if n % 20 else Input.action_press("shoot")
				var at: Vector3 = e.hull.global_position if kind in ["leech", "crow"] else e.pieces[1].mesh.global_position
				p.position = Vector3(at.x, 0, at.z + 5)
				aim(p, at)
				await physics_frame
				n += 1
			Input.action_release("shoot")
			if n > 60 * 25:
				hard[kind + (" without legs" if legless else "")] = n / 60
	check(hard.is_empty(), "nobody on floor 102 is too hard to kill %s" % [hard])
	clear(a)
	a.alive = 0
	for kind: String in ["walker", "host", "gargoyle", "brute", "necromancer", "floater", "crow", "hurler"]:
		a.spawn_enemy(kind)
	await frames(60 * 4)
	a.hud.console.run("clear")
	await frames(3)
	var left := get_nodes_in_group("enemies").filter(func(e) -> bool: return e.health > 0)
	check(left.is_empty() and a.next != null and a.alive == 0, "\"clear\" leaves nobody up there (%s, %d alive)" % [left.map(func(e) -> String: return e.kind), a.alive])
	a.free()

func bot() -> void:
	var a: Node3D = await new_game()
	a.tower_seed = no_derrick(a, 3) # the bot only shoots and climbs
	var p = a.player
	var low := 100
	var saved := 0 # the bot is no good at dodging, and without help the bot dies in one run of ten
	var early := false
	var came := false
	for i in 60 * 420:
		await physics_frame
		low = mini(low, p.health)
		if p.health < 40 and p.health > 0 and saved < 2:
			saved += 1
			p.health = 100
		if a.next != null and not came: # some zombies may wait upstairs already, and a waiting zombie may fall down to the player later
			early = early or a.alive + a.to_spawn > a.rush.above.waiting()
		came = a.next != null
		if a.over or a.wave > 3:
			break
		play(a, i)
	Input.action_release("shoot")
	Input.action_release("forward")
	check(a.wave > 3 and not a.over, "bot clears and climbs three floors (floor %d, score %d, lowest health %d, saved %d times, zombies left %d)" % [a.wave, a.score, low, saved, a.alive])
	check(absf(p.position.y - 3 * a.FLOOR_H) < 0.2, "each floor is higher than the last (%.1fm up)" % p.position.y)
	check(not early, "the next floor only appears once the wave is cleared")
	check(a.score >= 3000, "kills score points")
	a.free()
