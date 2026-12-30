extends SceneTree
# "rules" checks the rules, "high" floor 102, "guns" guns, shops, bosses and zombies, "mech" the iron coffin, "fits" what the gunsmith puts on guns, "fliers" crows, floaters and gargoyles, "bow" the chain of the bow, "kaboom" what the KABOOM does to everyone, "topple" the skyscraper that falls,
# "debt" zombies the player threw off and leaning out to look at the climbing zombies, "floors" generated floors, "hoist" the floor that hangs from a crane and leans, and "bot" has a bot fight through three floors. scripts/test.sh runs all suites at once, so give anything long a separate suite:
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_fps.gd -- rules

const Brink := preload("res://game/brink.gd")
const GetUp := preload("res://game/getup.gd")
const Wounds := preload("res://game/wounds.gd")

var failed := false

# Making all the sounds is two thirds of what a suite costs a processor, and all the suites on a machine wait for each other. So only the suites
# that check sounds make sounds. For the rest each sound is a second of nothing: the game plays, stops and counts the empty sound as ever.
const HEARS := ["noises", "threads", "mech"]
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args and args[0] in HEARS or not get_script().resource_path.get_file().begins_with("test_"): # check_sounds.gd builds on this one, too
		return
	deaf()

func deaf() -> void:
	var sfx = load("res://game/sfx.gd")
	var nothing := AudioStreamWAV.new()
	nothing.format = AudioStreamWAV.FORMAT_16_BITS
	nothing.mix_rate = 11025
	var still := PackedByteArray()
	still.resize(22050)
	nothing.data = still
	sfx.started = true
	sfx.setup_buses()
	for n: String in sfx.recipes():
		sfx.all[n] = [nothing]

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["rules"]:
			await away_from_the_game()
			await rules()
			await edges()
		["high"]: await high_up()
		["inside"]:
			await indoors()
			await through_doors()
			await gets_up()
		["rig"]: await rigs()
		["rig2"]: await under_walkways()
		["railings"]: await railings()
		["goals"]:
			await goals()
			await shocks()
		["wages"]: await wages()
		["edge"]:
			await slips()
			await near_misses()
			await over_the_edge()
			await at_the_wall()
		["debt"]: await debts()
		["bot"]: await bot()
		["hoist"]: await hoist()
		["guns"]: await guns()
		["aims"]: await aims()
		["noises"]: await noises()
		["gore"]: await gore()
		["wares"]: await wares()
		["floors"]:
			await floors()
			await hangings()
		["fliers"]:
			await crows()
			await floaters()
		["drones"]:
			await gargoyles()
			await drones()
			await gunships()
		["mech"]:
			await iron_coffin()
			await toys()
		["bow"]:
			var a: Node3D = await new_game(true)
			a.timer = INF
			clear(a)
			await long_goodbye(a, a.player)
			a.free()
		["fits"]:
			var a: Node3D = await new_game(true)
			a.timer = INF
			clear(a)
			await extras(a, a.player)
			clear(a)
			await attachments(a, a.player)
			var had: int = a.player.bought.size()
			a.Guns.made.erase(["pyre alone", 2])
			a.Guns.ready_alone("pyre", 2) # and the game starts over before the other thread is done
			a.free()
			a = await new_game(true)
			check(had > 20 and a.player.bought.is_empty(), "a new run starts without any attachments (%d before)" % had)
			a.Guns.ready_alone("pyre", 2)
			await frames(10)
			check(a.Guns.ready_alone("pyre", 2), "and the wall gets everything that wasn't finished when the last run ended")
			a.free()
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
		_: check(false, "pass rules, high, inside, rig, goals, hoist, edge, debt, guns, aims, noises, gore, wares, bot, floors, fliers, drones, bow, fits, mech or kaboom after --")
	await finish()

func finish() -> void:
	await frames(3)
	var forgotten := Node.get_orphan_node_ids().map(func(id): return instance_from_id(id)).filter(func(n): return n and n != root and not n.get_parent()).map(func(n): return n.get_class() + " " + n.name)
	check(forgotten.is_empty(), "nothing is left behind in memory %s" % [forgotten.slice(0, 6)])
	# Quitting while other threads are still making sounds hangs.
	var sfx = load("res://game/sfx.gd")
	while sfx.started and (sfx.all.is_empty() or sfx.pending > 0):
		OS.delay_msec(20)
		await process_frame
	for i in 200 if sfx.bands_ready else 0: # and the last variants
		OS.delay_msec(5)
		await process_frame
	await load("res://game/gore.gd").line_ends(self)
	quit(1 if failed else 0)

func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	failed = failed or not ok

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func new_game(bare := false) -> Node3D:
	var a: Node3D = load("res://game/arena.tscn").instantiate()
	a.need_mouse = false
	a.Arrival.off = true # no helicopter, unless a test asks for the helicopter
	a.tower_seed = 1
	a.Gore.at_once = true
	if bare:
		strip(a)
		a.holes.pits = 0 # explosions leave the range whole
	root.add_child(a)
	await frames(5)
	return a

# No walls or crates on the first floor, so nothing stands in the way. Only until a few other floors have been made.
func strip(a) -> void:
	var map: Dictionary = a.Floors.make(1, 1)
	for at in map:
		if map[at] in "#c":
			map[at] = "."
	a.Floors.made.clear()
	a.Floors.made[Vector3i(1, 1, 0)] = map

# The first tower without a derrick on floor n. A floor with a derrick has a job, and the derrick falls before the next floor comes (derrick.gd).
func no_derrick(a, n: int) -> int:
	return range(1, 99).filter(func(t: int) -> bool: return a.Floors.usual_plan(t, n) not in a.Rig.DERRICKS)[0]

# The floor is over at once, on a floor with a derrick too.
func over_at_once(a) -> void:
	if a.rig and a.rig.derrick:
		a.rig.derrick.is_over()
	a.floor_cleared()

func aim(p, at: Vector3) -> void:
	var to: Vector3 = at - p.camera.global_position
	var off: Vector3 = p.drift if p.aim < 0.5 else Vector3.ZERO # as anybody would, by the crosshair
	p.rotation.y = atan2(-to.x, -to.z) - off.y
	p.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length()) - off.x

# The cell in front of the bottom step.
func stairs_foot(a, n: int) -> Vector3:
	var st: Dictionary = a.stairs_of(n)
	return a.cell_center(st.cells.position.x, st.cells.position.y - 1 if st.up > 0 else st.cells.end.y)

# How many lines the 3D view is drawn with, when the player looks at another app and comes back.
class Watched extends "res://game/lines.gd":
	var seen := true
	func is_seen() -> bool:
		return seen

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

func click() -> void:
	Input.action_release("shoot")
	await frames(2)
	Input.action_press("shoot")
	await frames(11)
	Input.action_release("shoot")

# A zombie standing still, on open ground in front of the player.
# Picks up this many zombies, aims at a point and throws the zombies. "off": how far from where the shot would go each zombie came down,
# or -1 if the zombie went off the roof. "sunk": how often a body part was in the floor once the zombies lay still.
func hurl_at(a, p, many: int, level: int, at: Vector3, sights := false, from := Vector3(18, 0, 3), dead := false) -> Dictionary:
	stand_at(a, p, from)
	for e in get_nodes_in_group("bodies"):
		e.free()
	p.guns.assign([a.Guns.make("gravity", level)])
	p.loadout.equip(0)
	var held := []
	for i in many:
		held.append(dummy(a, from + Vector3(i % 4 * 1.3 - 2, 0, 4 + i / 4 * 1.3)))
	await frames(35)
	if dead:
		for e in held:
			e.max_health = 80
			e.health = 80
			e.hurt(80)
		await frames(60)
	aim(p, held[many / 2].position + Vector3.UP * (0.3 if dead else 1.0))
	await click()
	await frames(50)
	aim(p, at)
	if sights:
		Input.action_press("aim")
		await frames(30)
	var got: int = p.caught.size()
	var way: Vector3 = p.aim_way()
	var eye: Vector3 = p.camera.global_position
	var target: Vector3 = Plane(Vector3.UP, at).intersects_ray(eye, way) if way.y < -0.02 else at
	p.shots.shoot(p.weapon())
	Input.action_release("aim")
	var off := {}
	var flying := {}
	var sunk := 0
	for k in 200:
		for e in held:
			if not is_instance_valid(e) or e.parts.is_empty():
				continue
			for part in e.parts:
				if k > 120 and part.position.y < -0.06 and a.is_roof(part.position): # a hand may dip in as the zombies land
					sunk += 1
			if e in off:
				continue
			if e in flying and e.impact == 0: # the zombie hit something
				off[e] = snappedf(e.parts[0].position.distance_to(target), 0.1)
			elif e.impact:
				flying[e] = true
		await physics_frame
	return {got = got, sunk = sunk, off = held.map(func(e) -> float: return off.get(e, 99.0 if is_instance_valid(e) and a.is_roof(e.position) else -1.0))}

# The gravity gun throws zombies exactly where the player aims.
func throws(a, p) -> void:
	var there := func(r: Dictionary) -> bool: return r.sunk == 0 and r.off.all(func(d: float) -> bool: return d >= 0 and d < 1)
	for many: int in [1, 3, 14]:
		var level: int = {1: 0, 3: 1, 14: 2}[many]
		for spot: Array in [["your own feet", Vector3(18, 0, 3.8)], ["the floor 6 m away", Vector3(17.5, 0, 9)], ["the far side", Vector3(12, 0, 26)]]:
			var r := await hurl_at(a, p, many, level, spot[1], many == 3)
			check(r.got == many and there.call(r), "%d thrown at %s land there %s, sunk %d" % [r.got, spot[0], r.off, r.sunk])
	a.box(a.level, Vector3(18, 0.6, 14), Vector3(2, 1.2, 2), a.planks)
	var crate: Array = a.level.get_node("solid1").get_children().slice(-1)
	var r := await hurl_at(a, p, 3, 0, Vector3(18, 1.2, 13.7))
	check(r.off.all(func(d: float) -> bool: return d >= 0 and d < 1.8), "three thrown at the top of a crate land there %s" % [r.off])
	crate[0].free()
	r = await hurl_at(a, p, 3, 0, Vector3(17.5, 0, 9), false, Vector3(18, 0, 3), true)
	check(there.call(r), "the dead fly just as well %s, %d caught" % [r.off, r.got])
	r = await hurl_at(a, p, 3, 0, Vector3(18, 1.6, 40), false, Vector3(18, 0, 14))
	check(r.off == [-1.0, -1.0, -1.0], "straight ahead the zombies go over the edge %s" % [r.off])
	for block: Array in [["a corner sticks out into the zombies' way", Vector3(18.95, 1.5, 24), Vector3(1.2, 3, 1.2), Vector3(18, 1.6, 40)], ["the zombies float behind a wall", Vector3(18, 2, 22), Vector3(8, 4, 1), Vector3(18, 12, 40)]]:
		a.box(a.level, block[1], block[2], a.brick)
		var thing: Node = a.level.get_node("solid1").get_children()[-1]
		var off := []
		for go in 4:
			r = await hurl_at(a, p, 3, 0, block[3], false, Vector3(18, 0, 14))
			off += r.off
		check(off.all(func(d: float) -> bool: return d == -1), "also when %s %s" % [block[0], off])
		thing.free()
	r = await hurl_at(a, p, 3, 0, Vector3(18, 1.1, 32.1), true, Vector3(18, 0, 24))
	check(r.off == [-1.0, -1.0, -1.0], "and over the parapet, if the player aims at the top of the parapet %s" % [r.off])

	# Up the stairs
	a.builder.open_stairs()
	var ramp: Node = a.level.get_children()[-1]
	var well: Rect2 = a.stairwell(1)
	var step := Vector3(well.get_center().x, a.FLOOR_H / 2, well.get_center().y)
	r = await hurl_at(a, p, 3, 0, step, false, Vector3(step.x, 0, well.end.y + 5))
	check(there.call(r), "zombies thrown at the middle of the stairs land on the stairs %s" % [r.off])
	ramp.free()

	# Zombies that a thrown zombie hits
	for perk: String in ["", "dominoes"]:
		stand_at(a, p, Vector3(18, 0, 3))
		p.perks.assign([perk] if perk else [])
		var ball = dummy(a, Vector3(18, 0, 6))
		var line := []
		for spot: Vector3 in [Vector3(18, 0, 10), Vector3(20.5, 0, 14), Vector3(17, 0, 17.5)]:
			line.append(dummy(a, spot))
		var ogre = dummy(a, Vector3(19, 0, 11.5) if perk == "" else Vector3(18, 0, 28), "brute")
		await frames(3)
		ball.throw_to([Vector3(18, 0.3, 10.5)], 250)
		await frames(40)
		var hurts: Array = line.map(func(e) -> int: return 100000 - e.health)
		if perk:
			check(hurts.all(func(h: int) -> bool: return h >= 125), "Dominoes: thrown zombies fly on into the next zombie, and so on %s" % [hurts])
		else:
			check(line[0].thrown and hurts == [125, 0, 0], "a zombie that a thrown zombie lands on is hurt once and knocked over %s" % [hurts])
			check(100000 - ogre.health == int(125 * ogre.BRUTE.tough) and not ogre.thrown, "a brute only feels the hit")
		check(100000 - ball.health == 250, "and the thrown zombie is hurt too")
	p.perks.clear()
	stand_at(a, p, Vector3(18, 0, 3))
	var pulp = dummy(a, Vector3(18, 0, 6))
	pulp.health = 80
	pulp.max_health = 80
	pulp.throw_to([Vector3(18, 0.3, 10)], 250)
	await frames(30)
	check(is_instance_valid(pulp) and pulp.burst, "an ordinary one bursts")
	for kind: String in ["leech", "crow"]:
		stand_at(a, p, Vector3(18, 0, 3))
		var small = a.Leech.new() if kind == "leech" else a.make_enemy(kind)
		small.arena = a
		a.game.add_child(small)
		a.alive += 1
		small.rising = 0
		small.position = Vector3(17, 2, 8)
		small.health = 100000
		await frames(3)
		small.throw_to([Vector3(18, 0.1, 5)], 250)
		var closest := 9.0
		for k in 12:
			await physics_frame
			closest = minf(closest, small.position.distance_to(Vector3(18, 0.1, 5)))
		check(closest < 0.7 and 100000 - small.health >= 250, "a %s flies there too (%.1f m)" % [kind, closest])

# Puts you somewhere with nothing going on.
func stand_at(a, p, at: Vector3) -> void:
	clear(a)
	if p.edge.how: # something before this threw you off the roof
		p.edge.ends()
	p.flight.ends()
	p.edge.flung_for = 0.0
	p.edge.left_at = Vector3.ZERO
	p.position = at
	p.velocity = Vector3.ZERO
	p.rotation.y = PI
	p.camera.rotation = Vector3.ZERO
	p.health = 100
	p.safe = 0
	p.dodged = 9.0
	p.god = false

func brute(a, p) -> void:
	stand_at(a, p, Vector3(18, 0, 3))
	var b = dummy(a, Vector3(18, 0, 12), "brute")
	b.hurt(100)
	var body_shot: int = 100000 - b.health
	b.hurt(100, true)
	check(body_shot < 70 and 100000 - b.health - body_shot == 100, "a brute shrugs off body shots, not headshots (%d of 100)" % body_shot)
	b.launch(Vector3.BACK, 15)
	check(b.parts.is_empty(), "a shotgun doesn't throw the brute")
	b.launch(Vector3.BACK, 30)
	check(not b.parts.is_empty(), "the gravity gun does")
	for dodges in [false, true]:
		stand_at(a, p, Vector3(18, 0, 3))
		b = dummy(a, Vector3(18, 0, 4.6), "brute")
		b.sees = true
		b.think = 9.0
		b.attack = 0.0
		b.rotation.y = 0
		await frames(38)
		check(p.health == 100 and p.position.z > 2.9, "the brute takes time to hit")
		p.dodged = 0.0 if dodges else 9.0
		await frames(14)
		if dodges:
			check(p.health == 100, "the player can dodge the brute's blow")
		else:
			check(p.health < 80 and p.position.z < 2.6, "and the blow sends the player flying (%d health, %.1f m)" % [p.health, 3 - p.position.z])
	# The weight of the brute
	for stand in get_nodes_in_group("shops"): # left over from a cleared floor, and in the brute's way
		stand.free()
	stand_at(a, p, Vector3(18, 0, 3))
	b = dummy(a, Vector3(18, 0, 20), "brute")
	b.speed = 1.6
	b.rotation.y = 0
	await frames(8)
	check(b.going.length() < 0.8, "the brute needs time to get going (%.1f m/s)" % b.going.length())
	await frames(80)
	var feet: Array = await footing(b, 150)
	check(feet[0] < 0.045 and feet[1] < 0.09, "the brute's feet stay where the brute puts each foot (usually within %.0f mm, 95%% within %.0f)" % [feet[0] * 1000, feet[1] * 1000])
	p.position = b.position + Vector3(0, 0, 6) # behind the brute
	await frames(15)
	check(angle(b, p) > 1.6 and absf(b.off) > 1.6, "the brute can't turn at once (%.1f radians to go)" % angle(b, p))
	await frames(150)
	check(angle(b, p) < 0.5, "but the brute does turn (%.1f)" % angle(b, p))
	stand_at(a, p, Vector3(18, 0, 3))
	b = dummy(a, Vector3(18, 0, 24), "brute")
	b.speed = 1.35
	b.rotation.y = 0
	await frames(90)
	var slowly: float = b.position.z
	await frames(60)
	slowly -= b.position.z
	b.health = 30000
	await frames(30)
	check(b.pieces[b.HIPS].node.position.y < 0.45, "badly hurt, the brute goes down on one knee (hips at %.2f)" % b.pieces[b.HIPS].node.position.y)
	await frames(int(b.TANTRUM * 60) + 30)
	var from_here: float = b.position.z
	await frames(60)
	check(b.rage > 0 and from_here - b.position.z > slowly * 1.8, "and then the brute charges (%.1f m a second, then %.1f)" % [slowly, from_here - b.position.z])
	feet = await footing(b, 40)
	check(feet[0] < 0.1, "on the brute's knuckles too the feet stay put (within %.0f mm)" % [feet[0] * 1000])
	p.position = b.position + Vector3(-5, 0, -0.6) # the brute's head sticks out of the brute's hull
	await physics_frame
	var side: Vector3 = p.camera.global_position
	var seen: Dictionary = p.shots.trace((b.pieces[1].mesh.global_position - side).normalized(), 0)
	check(seen.hits.size() == 1 and seen.hits[0].has("piece"), "and from the side the player can hit what sticks out of the brute's hull")
	check(p.shots.trace((b.position + Vector3.UP * 2.1 - side).normalized(), 0).hits.is_empty(), "but not the air above the brute's back")
	# Step aside at the last moment
	stand_at(a, p, Vector3(18, 0, 8))
	b = furious(a, Vector3(18, 0, 18), Vector3.FORWARD)
	b.attack = 0.0
	for i in 200:
		await physics_frame
		if b.strike < 9 and b.strike > 0.2:
			break
	p.position.x += 2.2
	p.dodged = 0.0
	var stumbled := false
	for i in 80:
		await physics_frame
		stumbled = stumbled or b.reeling > 0
	check(p.health == 100 and stumbled and b.position.z < 8, "step aside and the brute goes on past the player, and stumbles (%.1f m)" % (8 - b.position.z))
	stand_at(a, p, Vector3(18, 0, 3))
	b = dummy(a, Vector3(18, 0, 12), "brute")
	b.speed = 1.8
	b.rage = 9.0
	b.rotation.y = 0
	var others := [dummy(a, Vector3(17.5, 0, 8)), dummy(a, Vector3(18.6, 0, 7))]
	await frames(110)
	check(others.all(func(e): return e.parts or e.position.distance_to(Vector3(18, 0, 7.5)) > 1.4), "and the brute knocks other zombies aside")
	# An arm up
	stand_at(a, p, Vector3(18, 0, 3))
	b = dummy(a, Vector3(18, 0, 9), "brute")
	b.rotation.y = 0
	await frames(20)
	var eye: Vector3 = p.camera.global_position
	var at_head := func() -> Dictionary: return b.struck(eye, (b.pieces[1].mesh.global_position + Vector3.UP * 0.04 - eye).normalized())
	check(at_head.call().get("piece") == 1, "the player can shoot the brute's head")
	b.hurt(10, true)
	await frames(30)
	check(at_head.call().get("piece") in [3, 5, 8, 10], "until the brute holds an arm in front of the head")
	await frames(110)
	check(at_head.call().get("piece") == 1, "but not for long")
	await charges(a, p)
	await gaits(a, p)
	clear(a)
	var was_wave: int = a.wave
	for n: int in [3, 6, 12]:
		a.wave = n - 1
		a.start_wave()
		a.carriers.came = true # nobody with a warhead: that would spoil the next tests
		var due := {}
		for kind in a.RARE:
			due[kind] = a.rare.count(kind) * a.together(kind) # a flock at a time
		while a.to_spawn > 0:
			a.boss_due = false
			a.spawn_enemy()
			a.to_spawn -= 1
		var came := {}
		for e in get_nodes_in_group("enemies"):
			came[e.kind] = came.get(e.kind, 0) + 1
		check(due.keys().all(func(kind): return came.get(kind, 0) == due[kind]) and (due.brute > 0) == (n >= 6) and (due.crow > 0) == (n >= 6), "floor %d brings every rare zombie the floor should bring %s" % [n, due])
		clear(a)
	for n: int in [2, 5, 10]:
		a.wave = n - 1
		a.start_wave()
		check("crow" not in a.rare, "no crows on floor %d" % n)
	a.wave = was_wave
	a.boss_due = false
	a.carriers.came = true
	a.to_spawn = 0
	a.timer = INF
	stand_at(a, p, Vector3(18, 0, 3))

# How everyone else walks.
func gaits(a, p) -> void:
	for what: Array in [["walker", 1.9], ["runner", 4.2], ["boss", 1.7]]:
		var tries := [] # three times, and the middle one counts: a runner is there in two seconds, and one quick step on the way was too many
		for k in 3 if what[0] == "runner" else 1:
			clear(a)
			stand_at(a, p, Vector3(18, 0, 3))
			p.god = true
			var e = dummy(a, Vector3(18, 0, 12), what[0])
			e.speed = what[1]
			e.attack = INF
			e.charge = INF
			e.trip = -3.0
			e.lame = -1
			e.pacing_left = INF
			e.rotation.y = 0
			await frames(40)
			tries.append(await footing(e, 70 if what[0] == "runner" else 120))
		tries.sort_custom(func(one: Array, other: Array) -> bool: return one[1] < other[1])
		var feet: Array = tries[tries.size() / 2]
		check(feet[0] < 0.05 and feet[1] < (0.25 if what[0] == "runner" else 0.13), "the feet of a %s stay where the zombie puts each foot (usually within %.0f mm, 95%% within %.0f)" % [what[0], feet[0] * 1000, feet[1] * 1000])
	stand_at(a, p, Vector3(18, 0, 3))
	p.god = true
	var e = dummy(a, Vector3(18, 0, 10))
	e.broken = false
	e.jerky = false
	e.tilt = 0.0
	e.rotation.y = 0
	await frames(30)
	p.position = Vector3(23, 0, 10)
	await frames(7)
	var head: Vector3 = -e.pieces[1].node.global_basis.z
	check(absf(angle_difference(atan2(-head.x, -head.z), e.rotation.y)) > 0.25, "the zombie's head turns to the player before the rest does")
	await frames(60)
	p.position = Vector3(18, 0, 3)
	await frames(60)
	var straight: Quaternion = e.pieces[10].node.quaternion
	var other: Quaternion = e.pieces[8].node.quaternion
	e.wound(10, Vector3.ZERO, 40)
	check(straight.angle_to(e.pieces[10].node.quaternion) > 0.6 and other.angle_to(e.pieces[8].node.quaternion) < 0.1, "a shot moves the part that was hit, not the other arm")
	e.wound(2, Vector3.ZERO, 30)
	var hips: float = e.pieces[e.HIPS].node.position.y
	await frames(8)
	check(e.crawling or e.pieces[e.HIPS].node.position.y < hips - 0.06, "a leg that was hit gives way")
	# Over a zombie that lies on the floor
	stand_at(a, p, Vector3(17, 0, 3)) # the middle of a cell, so the zombie comes straight
	p.god = true
	var lying = dummy(a, Vector3(17, 0, 9))
	lying.limp()
	lying.hurt(100000) # just enough, or the zombie would come apart
	await frames(130)
	e = dummy(a, Vector3(17, 0, lying.parts[0].position.z + 2.5))
	e.rotation.y = 0
	e.speed = 1.9
	e.pacing_left = INF
	await frames(5)
	var high: float = e.step_on(lying.parts[0].position * Vector3(1, 0, 1)) # not where the zombie's feet end up: the zombie may stride right over
	var from: float = e.position.z
	await frames(170)
	check(high > 0.1 and e.step_on(Vector3(21, 0, 9)) == 0 and from - e.position.z > 2.5, "the zombie steps on a body in the way, and gets over the body (%.2f m high)" % high)
	stand_at(a, p, Vector3(18, 0, 3))
	p.god = true
	e = dummy(a, Vector3(18, 0, 22))
	e.speed = 1.9
	e.pacing = 0.0
	e.pacing_left = 1.0
	await frames(50)
	var stood: Vector3 = e.position
	await frames(5)
	check(stood.distance_to(e.position) < 0.05, "now and then one stops to listen")
	await frames(80)
	check(stood.distance_to(e.position) > 0.5, "but not for long")
	p.god = false
	clear(a)

# What stops a charge, on a floor with walls. Leaves an empty first floor.
func charges(a, p) -> void:
	a.go_to_floor(2)
	a.timer = 999.0
	await frames(3)
	var wall := lane(a, "#")
	stand_at(a, p, wall[0] - wall[1] * 9)
	var b = furious(a, wall[0] - wall[1] * 7, wall[1])
	b.think = 9.0
	b.sees = true
	b.going = wall[1] * 4.5
	var dazed := false
	for i in 90:
		p.position = wall[0] + wall[1] * 2 # the brute thinks the player can be reached
		p.velocity = Vector3.ZERO
		await physics_frame
		dazed = dazed or b.reeling > 0.8
	check(dazed, "a charge into a wall knocks the brute silly")
	var edge := lane(a, " ")
	stand_at(a, p, edge[0] - edge[1] * 7)
	b = furious(a, edge[0] - edge[1] * 4, edge[1])
	b.think = 9.0
	b.sees = true
	b.going = edge[1] * 5
	b.route.clear()
	for i in 60:
		b.charging = true
		await physics_frame
		if b.teeter > 0:
			break
		b.going = edge[1] * 5
	check(b.teeter > 0, "at an edge the brute hangs over the edge")
	b.stagger(edge[1], 5)
	await frames(170)
	check(not is_instance_valid(b), "and a push sends the brute down")
	# What stands in the brute's way
	var crate := lane(a, "c")
	stand_at(a, p, crate[0] + crate[1] * 3.4)
	b = furious(a, crate[0] - crate[1] * 4.5, crate[1])
	var cell: Vector2i = a.cell_of(crate[0])
	for i in 150:
		await physics_frame
		if a.map[cell] == ".":
			break
	check(a.map[cell] == "." and not a.grid.is_point_solid(cell) and a.ray(crate[0] + Vector3.UP * 3, crate[0] + Vector3.UP * 0.1, a.WORLD).is_empty(), "the brute goes straight through a crate, and leaves the way open")
	clear(a)
	cell = a.map.find_key("c")
	var low: float = a.level.position.y
	var top: Vector3 = a.cell_center(cell.x, cell.y) + Vector3.UP * (low + a.CRATE_H)
	var stone: Vector2i = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "#" and a.map.get(c + Vector2i.RIGHT) == ".")[0]
	var flat: Vector3 = a.cell_center(stone.x, stone.y) + Vector3.UP * (low + a.WALL_H)
	var mark := func(size: float, off: Vector3) -> float: return a.stains.fit(Transform3D(Basis.from_scale(Vector3(size, 1, size)), flat + off))
	check(mark.call(1.5, Vector3.ZERO) == 1 and mark.call(1.5, Vector3(0.6, 0, 0)) < 0.7 and mark.call(1.5, Vector3(0.6, 0, 0)) > 0.2 and mark.call(1.5, Vector3.UP) == 0, "blood and soot never stick out into the air past an edge")
	var lump = a.gib_body(a.mesh_box(Vector3.ONE * 0.2, a.bone), Transform3D(Basis(), top + Vector3.UP * 0.11), AABB(Vector3.ONE * -0.1, Vector3.ONE * 0.2), Vector3.ZERO, a.bone)
	lump.angular_velocity = Vector3.ZERO
	var arrow = p.shots.Arrow.new()
	arrow.arena = a
	arrow.gun = {id = "bow"}
	arrow.stats = a.Guns.make("bow").stats
	a.game.add_child(arrow)
	arrow.stick({position = top + Vector3(0.5, 0, 0.5)}, Vector3(0.3, -1, 0))
	await frames(100)
	var lay: bool = lump.sleeping and lump.position.y > top.y and arrow.global_position.y > top.y - 0.3
	var falls = dummy(a, Vector3(top.x + 1.45, low, top.z)) # a zombie next to the crate dies standing just then
	falls.death = "knees"
	falls.health = 0
	falls.dying = 0.7
	falls.collision_layer = a.DEAD
	await frames(2)
	a.smash(cell, Vector3.BACK)
	falls.free()
	await frames(100)
	check(lay and lump.position.y < low + 0.3 and arrow.global_position.y < low + 0.1, "what lay on a crate asleep or was stuck in the crate falls down when the crate breaks (%.2f and %.2f m)" % [lump.position.y - low, arrow.global_position.y - low])
	strip(a)
	a.go_to_floor(1)
	a.timer = 999.0
	await frames(5)
	a.to_spawn = 0
	clear(a)

# How far off a zombie's planted feet are from where the feet landed: usually, and nearly always.
func footing(b, n: int) -> Array:
	var all := []
	var quick := 0 # in one step of a hundred the foot catches (`stumble_on`), and then the feet slide for some quick steps on purpose
	for i in n * 3:
		await physics_frame
		quick = 30 if b.trip > 0 else quick - 1
		if quick > 0:
			continue
		n -= 1
		if n < 0:
			break
		for k in 2:
			if b.aloft[k]:
				continue
			var shin: Node3D = b.pieces[7 + k * 2].node
			var at: Vector3 = shin.global_transform * Vector3(0, -b.SHIN, b.sole(k))
			var to: Vector3 = b.spots[k] + (shin.global_basis.z * Vector3(1, 0, 1)).normalized() * b.sole(k) * b.size
			all.append(Vector2(at.x - to.x, at.z - to.z).length())
	all.sort()
	return [all[all.size() / 2], all[int(all.size() * 0.95)]]

func angle(b, p) -> float:
	var to: Vector3 = p.position - b.position
	return absf(angle_difference(b.rotation.y, atan2(-to.x, -to.z)))

# A wall, a crate or the edge with nothing in front: the middle of the wall, crate or edge, and the way there.
func lane(a, what: String) -> Array:
	for at: Vector2i in a.map:
		if a.map[at] != what:
			continue
		for way: Vector2i in a.Floors.WAYS:
			if range(1, 6).all(func(k: int) -> bool: return a.map.get(at - way * k) == "." and a.map.get(at + way * k, " ") == " " or what != " " and a.map.get(at - way * k) == ".") and (what != "c" or a.map.get(at + way) == "."):
				return [a.cell_center(at.x, at.y) + Vector3.UP * a.level.position.y, Vector3(way.x, 0, way.y)]
	return []

func furious(a, at: Vector3, way: Vector3):
	var b = dummy(a, at, "brute")
	b.speed = 1.8
	b.rage = 9.0
	b.wind_up = 0.47
	b.rotation.y = atan2(-way.x, -way.z)
	b.attack = 99.0
	b.ground = at.y
	return b

func rites(a, p) -> void:
	# The summoner
	stand_at(a, p, Vector3(18, 0, 3))
	var s = dummy(a, Vector3(18, 0, 14), "summoner")
	var w = dummy(a, Vector3(14, 0, 12))
	var threat: float = w.strength()
	s.attack = 0.2
	await frames(200)
	check(s.casting > 2 and w.frenzy > 0.5 and w.strength() > threat, "a summoner makes the others stronger (%.2f)" % w.frenzy)
	# The summoner's lines go around things
	check(s.bends.get(w, [0]).is_empty(), "the summoner's line goes straight to a zombie in sight")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.4, 4, 4)
	wall.add_child(shape)
	wall.position = Vector3(16, 2, 13)
	a.level.add_child(wall)
	for y in [5, 6, 7]:
		a.grid.set_point_solid(Vector2i(8, y))
	await frames(6)
	var line: Array = [s.mouth() + Vector3.UP * 0.5] + s.bends[w] + [s.heart(w)]
	check(line.size() > 2 and range(1, line.size()).all(func(k: int) -> bool: return a.ray(line[k - 1], line[k], a.WORLD).is_empty()) and line.all(func(v: Vector3) -> bool: return v.y < 3), "and around a wall to a zombie behind the wall %s" % [line])
	wall.free()
	a.use_map(1)
	w.hurt(100)
	check(100000 - w.health < 85, "and tougher (%d of 100)" % (100000 - w.health))
	var early_on: float = w.frenzy
	await frames(60)
	check(w.frenzy > early_on, "more and more")
	s.hurt(1)
	await frames(2)
	check(s.casting < 0 and w.frenzy == 0, "any hit breaks the casting off")
	await frames(120)
	check(s.casting < 0, "for a while")
	s.attack = 0
	await frames(30)
	check(w.frenzy > 0, "then the summoner starts again")
	s.hurt(1000000)
	await frames(2)
	check(w.frenzy == 0, "the summoner's death ends the frenzy")
	stand_at(a, p, Vector3(18, 0, 3))
	s = dummy(a, Vector3(18, 0, 14), "summoner")
	s.attack = 0
	s.speed = 2.0
	await frames(120)
	check(s.casting < 0 and s.position.z < 12.5, "alone, the summoner comes for the player")
	# The necromancer
	stand_at(a, p, Vector3(18, 0, 3))
	get_nodes_in_group("bodies").map(func(e): e.free())
	get_nodes_in_group("gibs").map(func(g): g.free())
	var torn = dummy(a, Vector3(18, 0, 12))
	torn.hurt(10)
	torn.sever(3, Vector3(1, 2, 0))
	torn.skin.emission_energy_multiplier = 1.0 # as when the zombie falls down to the street
	var lost := get_nodes_in_group("gibs")
	var wears = lost[0].find_children("*", "MeshInstance3D", true, false)[0].material_override if lost else null
	check(wears and wears != torn.skin and wears.emission_energy_multiplier == 0 and wears.get_shader_parameter("pale") == torn.skin.get_shader_parameter("pale"), "the torn arm has the same skin as the zombie, and doesn't shine when the zombie does")
	lost.map(func(g): g.free())
	torn.free()
	var fallen := []
	for k in 4:
		var e = dummy(a, Vector3(13 + k * 3, 0, 12))
		e.max_health = 100
		e.health = 1
		e.crawling = k == 3 # goes limp at once, like the rest below
		fallen.append(e)
		e.hurt(1)
		if e.dying > 0:
			e.limp()
	a.Gore.carve(fallen[0].pieces[0], Vector3(0.1, 0, -0.1), 0.16)
	fallen[0].settle(0)
	fallen[1].sever(2, Vector3(1, 2, 0))
	for g in get_nodes_in_group("gibs"):
		if g.has_meta("of") and g.get_meta("of") == fallen[1]: # and a leg that is gone
			g.free()
	fallen[2].blow_apart(0.6)
	await frames(60)
	fallen[0].pop(1) # one head in bits, and one head only torn off
	fallen[1].sever(1, Vector3(0, 2, 1))
	fallen[0].sever(3, Vector3(1, 2, 0)) # an arm, which lies about. Last, because the oldest parts are cleared away
	await frames(20)
	var holes: float = fallen[0].pieces[0].left
	check(not fallen[2].can_rise(), "what you blow apart stays down")
	var n = dummy(a, Vector3(18, 0, 15), "necromancer")
	n.attack = 0
	await frames(100)
	check(n.casting > 1 and fallen[0].health <= 0, "a necromancer takes time")
	n.hurt(1)
	await frames(100)
	check(fallen[0].health <= 0 and fallen[1].health <= 0, "a hit breaks the raising off")
	n.attack = 0
	var counted: int = a.alive
	await frames(120)
	check(fallen[0].joints.is_empty() and fallen[0].parts.any(func(b): return b.position.y > 1.4), "the parts let go of each other and rise")
	await frames(120)
	check(fallen[0].health > 0 and fallen[1].health > 0 and fallen[2].health <= 0 and a.alive == counted + 3, "then the dead get up, and count (%d)" % (a.alive - counted))
	check(not fallen[0].pieces[3].has("gone") and absf(fallen[0].pieces[0].left - holes) < 0.01 and holes < 1, "with the arms back on, and the holes the player made (%s, %.3f to %.3f)" % [not fallen[0].pieces[3].has("gone"), holes, fallen[0].pieces[0].left])
	for e in [fallen[0], fallen[1]]:
		check(not e.pieces[1].has("gone") and not e.is_lost(1) and e.pieces[1].left < 1 and e.pieces[1].mesh.visible, "everyone has a head to aim at again, but not a whole one (%.2f)" % e.pieces[1].left)
	check(fallen[1].crawling and fallen[1].pieces[2].has("gone") and not fallen[0].crawling, "without a leg the raised dead crawl")
	await frames(60)
	check(fallen[0].parts.is_empty() and fallen[0].is_in_group("enemies") and absf(fallen[0].position.y) < 0.3, "and the raised zombie is on both feet")
	check(fallen[0].twins == null and fallen[0].pieces[0].mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "with a shadow that follows every step again")
	var was: int = a.score
	fallen[0].hurt(1000)
	await frames(100)
	check(a.score - was <= 10 and not fallen[0].can_rise(), "raised zombies pay next to nothing, and only get up once")
	var lies = fallen[0]
	var limp = load("res://game/ragdoll.gd")
	for b: RigidBody3D in lies.parts: # a dead body that trembles by a hair, and never sleeps
		b.linear_velocity = Vector3.ZERO
		b.sleeping = false
	limp.lies_calm(lies)
	await frames(2)
	check(lies.twins != null and lies.twins.pairs.size() > 5, "a dead body that trembles no longer keeps the lamps busy: twins throw the shadow")
	lies.parts[0].linear_velocity = Vector3.UP * 5
	limp.lies_calm(lies)
	check(lies.twins == null and lies.pieces[0].mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "and once thrown, the body has a shadow that follows every step again")
	n.free()
	# The necromancer and the summoner keep away while there is something to do, but not if the player comes close.
	for kind: String in ["necromancer", "summoner"]:
		stand_at(a, p, Vector3(18, 0, 26))
		for k in 3:
			var one = dummy(a, Vector3(12 + k * 2, 0, 8))
			if kind == "necromancer":
				one.hurt(100001) # not blown apart
		await frames(150)
		var caster = dummy(a, Vector3(18, 0, 19), kind)
		caster.speed = 1.6
		caster.attack = 99
		await frames(90)
		var shy: float = caster.position.distance_to(p.position)
		var hurt_by: int = p.health
		p.position = caster.position + Vector3(0, 0, 3)
		caster.attack = 0
		await frames(110)
		check(shy > 7.2 and p.health < hurt_by and caster.casting < 0, "a %s keeps away (%.1f m), but come near and the caster goes for the player (%d health left)" % [kind, shy, p.health])
		p.health = 100
		p.position = Vector3(18, 0, 28)
		caster.position = Vector3(18, 0, 14)
		var worked := false
		for i in 60 * 10:
			await physics_frame
			worked = caster.casting > 1
			if worked: # when all the work is done the caster comes for the player again
				break
		check(caster.fierce <= 0 and absf(caster.speed - 1.6) < 0.01 and worked, "and once the player is away the caster is back at work %s" % [[caster.fierce, caster.speed, worked, caster.attack, caster.position]])
	clear(a)
	stand_at(a, p, Vector3(18, 0, 3))

func arrows(a, p) -> void:
	var stuck := func() -> Array: return get_nodes_in_group("arrows")
	stand_at(a, p, Vector3(18, 0, 3))
	p.guns.assign([a.Guns.make("crossbow")])
	p.loadout.equip(0)
	var e = dummy(a, Vector3(18, 0, 12))
	aim(p, Vector3(18, 1.1, 12))
	await frames(30)
	await click()
	check(e.health < 100000 and p.weapon().ammo == 0, "a bolt gets there (%d)" % (100000 - e.health))
	await frames(6)
	check(stuck.call().size() == 1 and stuck.call()[0].get_parent() is MeshInstance3D and stuck.call()[0].stuck_in == e, "and stays stuck in the zombie")
	var spare: int = p.weapon().reserve
	p.position = e.position + Vector3(0, 0, -1.2)
	await frames(30)
	check(stuck.call().size() == 1, "the player can't have the bolt back while the zombie lives")
	e.max_health = 100
	e.health = 1
	e.hurt(1)
	await frames(90)
	for bolt in stuck.call(): # wherever the bolt fell
		p.position = Vector3(bolt.global_position.x, 0, bolt.global_position.z)
	await frames(30)
	check(p.weapon().reserve + p.weapon().ammo > spare and stuck.call().is_empty(), "then you can %s" % [stuck.call().map(func(n): return [n.global_position, p.position, n.stuck_in == e, e.health])])
	# Past the arm, where only the room around the body is: there a bolt was gone for good
	var lost := []
	for k in 4:
		stand_at(a, p, Vector3(18, 0, 3))
		for bolt in stuck.call():
			bolt.free()
		e = dummy(a, Vector3(18, 0, 7))
		await frames(20)
		var eye: Vector3 = p.camera.global_position
		var gap: Vector3 = e.position + Vector3.UP * 1.1
		for n in 50:
			var at: Vector3 = e.position + Vector3((k % 2 * 2 - 1) * (0.1 + n * 0.01), 0.6 + k * 0.25, 0)
			if a.ray(eye, eye + (at - eye) * 1.5, a.ENEMY) and e.struck(eye, (at - eye).normalized()).is_empty():
				gap = at
				break
		aim(p, gap)
		p.weapon().ammo = 1
		p.reloading = 0
		p.cooldown = 0
		await click()
		await frames(6)
		if e.health < 100000 and not (stuck.call().size() == 1 and stuck.call()[0].stuck_in == e):
			lost.append([gap - e.position, 100000 - e.health])
	check(lost.is_empty(), "a bolt that only just gets the zombie stays in the zombie, too %s" % [lost])
	stand_at(a, p, Vector3(18, 0, 3))
	for times in 2: # through none, then a wall
		p.weapon().ammo = 1
		p.reloading = 0
		p.cooldown = 0
		if times:
			var wall := StaticBody3D.new()
			wall.collision_layer = a.WORLD
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = Vector3(4, 4, 0.4)
			wall.add_child(shape)
			wall.position = Vector3(18, 2, 9)
			a.level.add_child(wall)
			await frames(3)
			aim(p, Vector3(18, 1.5, 9))
			await click()
			await frames(10)
			check(stuck.call().size() == 1 and absf(stuck.call()[0].global_position.z - 9) < 0.4, "the bolt sticks in walls")
			var pinned := func(high: float):
				var victim = dummy(a, Vector3(18, 0, 6.4))
				victim.health = 100
				victim.max_health = 100
				p.weapon().ammo = 1
				p.reloading = 0
				p.cooldown = 0
				aim(p, Vector3(18, high, 6.4))
				await click()
				await frames(30)
				return victim
			var e1 = await pinned.call(1.0)
			check(e1.stake and e1.health == 40 and e1.position.y > 0.2 and absf(e1.position.z - 8.6) < 0.15, "a bolt pins a living zombie to a wall, with both feet off the floor (%d health, %s)" % [e1.health, e1.position])
			var whole: float = e1.pieces[0].get("left", 1.0)
			var hung := 0
			while e1.stake and hung < 600:
				hung += 1
				await physics_frame
			await frames(3)
			check(hung > 200 and hung < 400 and e1.health == 40 and e1.pieces[0].left < whole and absf(e1.position.y) < 0.05 and e1.position.z < 8.4, "the zombie breaks the bolt and gets off, with a hole in the chest (%.1f s, %.2f left of the chest)" % [hung / 60.0, e1.pieces[0].left])
			e1.free()
			e1 = await pinned.call(1.0)
			for i in [3, 5]: # no arms to break the bolt with
				e1.sever(i, Vector3.UP)
				e1.lose(i)
			hung = 0
			while e1.stake and hung < 600:
				hung += 1
				await physics_frame
			check(hung < 350 and e1.health > 0, "without arms the zombie tears loose")
			e1.free()
			e1 = await pinned.call(1.0)
			e1.hurt(1000)
			await frames(60)
			check(e1.health <= 0 and not e1.stake and e1.parts.any(func(b): return b.freeze) and e1.pieces[0].mesh.global_position.y > 0.8, "killed up there, the zombie goes on hanging")
			e1.free()
			e1 = await pinned.call(1.0)
			e1.launch(Vector3.FORWARD, 12)
			await frames(5)
			check(e1.health > 0 and e1.thrown and not e1.stake, "a blast tears the zombie off")
			e1.free()
			e1 = await pinned.call(1.6)
			check(e1.health <= 0 and not e1.stake, "in the head the bolt kills as ever")
			e1.free()
			wall.free()
	get_nodes_in_group("arrows").map(func(n): n.free())
	# The bow
	stand_at(a, p, Vector3(18, 0, 3))
	p.guns.assign([a.Guns.make("bow")])
	p.loadout.equip(0)
	var did := []
	for held: int in [14, 70]:
		var target = dummy(a, Vector3(18, 0, 9))
		aim(p, Vector3(18, 0.85, 9)) # well below the head
		await frames(50)
		Input.action_press("shoot")
		await frames(held)
		check(p.weapon().ammo == 1 and p.draw > 0.1, "a bow waits until you let go (%.2f)" % p.draw)
		Input.action_release("shoot")
		await frames(30)
		did.append(100000 - target.health)
		target.free()
	check(did[0] > 0 and did[1] > did[0] * 1.5, "the longer the player draws, the harder the arrow hits %s" % [did]) # a weak arrow drops to the legs, which take half, or goes between the legs
	Input.action_press("shoot")
	await frames(3)
	Input.action_release("shoot")
	await frames(20)
	check(p.weapon().ammo == 1 and p.draw == 0, "barely drawing the bow doesn't waste an arrow")
	get_nodes_in_group("arrows").map(func(n): n.free())
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	stand_at(a, p, Vector3(18, 0, 3))

# Three arrows with a chain between the outer two: the bow's second Pack-a-Punch.
func long_goodbye(a, p) -> void:
	var chains := func() -> Array: return get_nodes_in_group("chains").filter(func(c): return not c.is_queued_for_deletion())
	var arrows_about := func() -> Array: return a.find_children("*", "Node3D", true, false).filter(func(n): return n.get_script() == p.shots.Arrow and not n.is_queued_for_deletion())
	var walls := []
	var wall := func(at: Vector3, size: Vector3) -> void:
		var w := StaticBody3D.new()
		w.collision_layer = a.WORLD
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = size
		w.add_child(shape)
		w.position = at
		a.level.add_child(w)
		walls.append(w)
	var fresh := func() -> void:
		for n in chains.call() + arrows_about.call() + walls + get_nodes_in_group("bodies") + get_nodes_in_group("gibs"):
			if n.is_inside_tree():
				n.free()
		walls.clear()
		a.later.clear()
		stand_at(a, p, Vector3(18, 0, 3))
		p.guns.assign([a.Guns.make("bow", 2)])
		p.loadout.equip(0)
		p.drawn = 9.0
		p.lean = 0.0
		p.head.rotation = Vector3.ZERO
		await frames(3)
	var shoot := func(at: Vector3, power := 1.0) -> void:
		aim(p, at)
		p.draw = power
		p.shots.shoot(p.weapon())
	var row := func(kind := "walker") -> Array: # five abreast, each strong enough for floor 10
		return range(5).map(func(i):
			var e = dummy(a, Vector3(16.4 + i * 0.8, 0, 12), kind)
			e.health = 300
			e.max_health = 300
			return e)
	for level in 2:
		p.guns.assign([a.Guns.make("bow", level)])
		var plain: Node3D = a.Guns.model("bow", level)
		check(p.shots.volley() == 1 and not plain.has_node("links") and p.weapon().ammo == 1, "one arrow at a time at level %d" % level)
		plain.free()
	await fresh.call()
	var all: int = p.weapon().ammo + p.weapon().reserve
	var cut := 0
	var crawl := 0
	var crowd: Array = row.call()
	shoot.call(Vector3(18, 1.05, 12))
	check(p.weapon().ammo == 0 and arrows_about.call().size() == 3 and chains.call().size() == 1, "three arrows go at once, with a chain")
	await frames(40)
	for e in crowd:
		cut += int(is_instance_valid(e) and e.health <= 0 and (e.pieces.size() > 11 or e.pieces[1].get("left", 1.0) < 1))
		crawl += int(is_instance_valid(e) and e.health > 0 and e.crawling)
	check(cut + crawl == 5 and cut > 0, "the chain cuts through all five zombies on the way (%d in half, %d crawl on without the rest)" % [cut, crawl])
	# Every arrow can be had back
	await frames(60 * 16)
	check(chains.call().is_empty(), "the chain doesn't hang there forever")
	for n in arrows_about.call():
		p.position = Vector3(n.global_position.x, 0, n.global_position.z)
		await frames(30)
	check(p.weapon().ammo + p.weapon().reserve == all, "and all three arrows can be picked up (%d of %d)" % [p.weapon().ammo + p.weapon().reserve, all])

	# How far the player draws the bow, and how the player leans
	var wide := []
	for power: float in [0.2, 1.0]:
		await fresh.call()
		shoot.call(Vector3(18, 1.6, 14), power)
		var most := 0.0
		for i in 60:
			await physics_frame
			for c in chains.call():
				if c.drift:
					most = maxf(most, c.at[0].distance_to(c.at[-1]))
		wide.append(most)
	check(wide[0] < 3.6 and wide[1] > 4.5, "drawn further, the chain gets wider %s" % [wide])
	for side: int in [-1, 1]:
		await fresh.call()
		var tilted = dummy(a, Vector3(18, 0, 11))
		tilted.health = 200
		tilted.max_health = 200
		p.lean = side
		await frames(1)
		p.lean = side
		shoot.call(Vector3(18, 1.1, 11))
		var c = chains.call()[0]
		check(c.across.y * side < -0.6, "leaning tilts the chain (%.2f)" % c.across.y)
		p.lean = 0
		await frames(30)
		check(tilted.crawling or tilted.health <= 0, "and the chain still kills zombies, or takes the legs (%d health, %d pieces, %.1f m along)" % [tilted.health, tilted.pieces.size(), tilted.position.z])
	# The strong zombies
	for kind in ["brute", "boss", "hurler"]:
		await fresh.call()
		var strong = dummy(a, Vector3(18, 0, 11), kind)
		strong.health = 9000
		strong.max_health = 9000
		shoot.call(Vector3(18, 1.3, 11))
		strong.attack = 0.0
		await frames(30)
		check(strong.health < 8000 and strong.health > 0 and strong.pieces.size() == strong.own, "a %s is only hurt (%d)" % [kind, 9000 - strong.health])
	# Between two walls the chain hits the end of the hall, or hangs across the hall
	await fresh.call()
	wall.call(Vector3(16.8, 2, 14), Vector3(0.4, 4, 20))
	wall.call(Vector3(19.2, 2, 14), Vector3(0.4, 4, 20))
	await frames(3)
	var queue := range(20).map(func(i): # one behind the other
		var e = dummy(a, Vector3(18 + (i % 2) * 0.3, 0, 5.5 + i * 0.5))
		e.health = 200
		e.max_health = 200
		return e)
	shoot.call(Vector3(18, 1.2, 14))
	await frames(60)
	var survivors: int = queue.filter(func(e): return is_instance_valid(e) and e.health > 0 and not e.crawling).size()
	check(survivors <= 7, "the chain scrapes along the walls of a hall and cuts the zombies in the hall (%d of 20 left)" % survivors)
	await fresh.call()
	wall.call(Vector3(16.8, 2, 14), Vector3(0.4, 4, 20))
	wall.call(Vector3(19.2, 2, 14), Vector3(0.4, 4, 20))
	await frames(3)
	shoot.call(Vector3(18, 0.7, 12), 0.2) # barely drawn, the chain bites at once
	await frames(40)
	var trap = chains.call()[0]
	var middle: Vector3 = trap.at[7]
	check(trap.hung and trap.at[0].distance_to(trap.at[-1]) > 1.2 and middle.z > 4 and middle.y < (trap.at[0].y + trap.at[-1].y) / 2, "the chain hangs between two walls, sagging (%.2f m)" % ((trap.at[0].y + trap.at[-1].y) / 2 - middle.y))
	check(trap.calm > 5 or trap.age < 2, "and comes to rest")
	p.position = Vector3(18, 0, 26)
	var walks = dummy(a, middle + Vector3(0, -middle.y, 2))
	walks.health = 5000
	var runs = dummy(a, middle + Vector3(0.1, -middle.y, -7), "runner")
	runs.health = 100
	runs.max_health = 100
	runs.speed = 4.0
	walks.speed = 0.0
	var tripped := false
	walks.think = 99.0
	for i in 200:
		walks.velocity.z = -1.8 # past the chain
		await physics_frame
		walks.health = maxi(walks.health, 1)
		tripped = tripped or not walks.parts.is_empty()
	check(tripped, "a walker trips over the chain")
	check(not is_instance_valid(runs) or runs.health <= 0 or runs.crawling, "a runner is cut")
	var before_leaving: Array = chains.call()
	check(before_leaving.size() <= 1, "one chain")
	await fresh.call()
	# Everything else the chain can do: a post in the middle, one arrow over the edge, up, down, a wall at the player's nose. The chain always ends.
	var stay := []
	var ways := {
		post = [Vector3(18, 2, 9), Vector3(0.5, 4, 0.5), Vector3(18, 1.4, 9)], half = [Vector3(16, 2, 9), Vector3(3.6, 4, 0.4), Vector3(18, 1.4, 9)],
		nose = [Vector3(18, 2, 3.8), Vector3(6, 4, 0.4), Vector3(18, 1.5, 4)], up = [Vector3.ZERO, Vector3.ONE * 0.1, Vector3(18, 90, 3.1)], down = [Vector3.ZERO, Vector3.ONE * 0.1, Vector3(18, 0, 3.1)],
		away = [Vector3.ZERO, Vector3.ONE * 0.1, Vector3(-60, 9, -60)]}
	for how in ways:
		await fresh.call()
		wall.call(ways[how][0], ways[how][1])
		await frames(2)
		shoot.call(ways[how][2])
		var snagged := false
		for i in 60 * 16:
			await physics_frame
			for c in chains.call():
				snagged = snagged or c.snag >= 0 or how == "half" and c.yanked
				for point in c.at:
					if not point.is_finite() or point.length() > 400:
						stay.append([how, point])
			if chains.call().is_empty():
				break
		if how == "post":
			check(snagged, "a post between the arrows catches the chain")
		if chains.call():
			stay.append(how)
	check(stay.is_empty(), "whatever the chain hits, the chain ends %s" % [stay])
	# One arrow in a living zombie: the zombie is pulled along, and nothing breaks when the zombie dies or goes
	for dies in [false, true]:
		await fresh.call()
		p.weapon().stats.pierce = 0
		var caught = dummy(a, Vector3(16.9, 0, 6.5)) # in the way of the left arrow, or the right arrow as the player sees the chain
		shoot.call(Vector3(18, 1.1, 12))
		await frames(12)
		var stuck: bool = arrows_about.call().any(func(n): return n.stuck_in == caught)
		check(stuck and (caught.parts or caught.position.distance_to(Vector3(16.9, 0, 6.5)) > 0.3), "an arrow stuck in a zombie pulls the zombie along")
		if dies:
			caught.free()
		await frames(60 * 8)
		check(chains.call().is_empty(), "until the chain lets go")
	await fresh.call()
	for c in 8: # many at once
		p.weapon().ammo = 3
		p.rotation.y = PI + c * 0.7
		p.draw = 1.0
		p.shots.shoot(p.weapon())
		await frames(3)
	await frames(30)
	check(chains.call().filter(func(c): return c.broken < 0).size() <= p.shots.Chain.MOST, "no more than %d chains at once" % p.shots.Chain.MOST)
	arrows_about.call().map(func(n): n.free()) # as the arrows are when the player leaves the floor
	await frames(3)
	check(chains.call().is_empty(), "when the walls go, so do the chains")
	p.perks.assign(["deep"])
	p.loadout.stock(p.weapon())
	p.loadout.fill(p.weapon())
	check(p.weapon().ammo == 6, "Deep Pockets holds two volleys (%d)" % p.weapon().ammo)
	p.perks.clear()
	await fresh.call()
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	stand_at(a, p, Vector3(18, 0, 3))

# How you move, and how the gun moves with you.
func weight(a, p) -> void:
	clear(a)
	var fresh := func(id: String) -> void:
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		p.position = Vector3(18, 0, 26)
		p.velocity = Vector3.ZERO
		p.rotation.y = 0
		p.camera.rotation = Vector3.ZERO
		await frames(150)
	var speeds := {}
	for way: String in ["forward", "right", "back"]:
		await fresh.call("pistol")
		p.position.z = 16
		Input.action_press(way)
		await frames(50)
		speeds[way] = p.velocity.length()
		Input.action_release(way)
	check(absf(speeds.forward - 5) < 0.1 and speeds.right < 4.5 and speeds.back < 3.8, "you walk fastest forwards (%s)" % [speeds])
	var slow := []
	var late := []
	for id: String in ["pistol", "minigun"]:
		await fresh.call(id)
		Input.action_press("forward")
		var n := 0
		while p.velocity.length() < 4.5 and n < 200:
			await frames(1)
			n += 1
		await frames(30)
		Input.action_release("forward")
		while p.velocity.length() > 0.1 and n < 200:
			await frames(1)
			n += 1
		slow.append(n)
		await frames(40)
		check(fmod(p.bob, PI) < 0.05, "you don't stop with a foot in the air (%.2f)" % fmod(p.bob, PI))
		# A fast look aside: the gun comes after, swings past and settles.
		await fresh.call(id)
		var looked: Vector3 = p.camera.rotation
		var far := 0.0
		var past := 0.0
		var rest := 0
		for i in 150:
			if i < 8:
				p.turned.x += 0.15
				p.rotate_y(-0.15)
			await frames(1)
			var yaw: float = p.gun.basis.get_euler().y
			far = maxf(far, yaw)
			past = minf(past, yaw)
			rest = i if absf(yaw) > 0.03 else rest
		late.append([snappedf(far, 0.01), snappedf(past, 0.01), rest])
		check(p.camera.rotation == looked and is_equal_approx(wrapf(p.rotation.y + 1.2, -PI, PI), 0), "the player looks where the mouse points, whatever the gun does")
	check(slow[0] > 25 and slow[1] > slow[0] * 1.5, "the view takes a moment to get going and to stop, and longer with a minigun (%s steps)" % [slow])
	check(late[0][0] > 0.09 and late[0][1] < -0.005 and late[1][0] > late[0][0] * 1.3 and late[1][2] > late[0][2] * 1.3, "the gun trails a turn, swings past and settles: %s with a pistol, %s with a minigun" % late)
	# From the hip shots go where the barrel points, with every gun and in the middle of a turn, and the crosshair is there too.
	var off_barrel := []
	var strays := 0.0
	var turn := func(by: float) -> void:
		var e := InputEventMouseMotion.new()
		e.screen_relative = Vector2(by / p.SENSITIVITY / a.hud.sensitivity.value, 0)
		p._unhandled_input(e)
	a.playing = true
	for id: String in a.Guns.ALL:
		if a.Guns.ALL[id].get("mode", "") == "swing":
			continue
		await fresh.call(id)
		for i in 14:
			turn.call(0.08)
			await physics_frame
			p.camera.force_update_transform()
			var barrel: Vector3 = -p.gun.global_basis.z.normalized()
			strays = maxf(strays, barrel.angle_to(-p.camera.global_basis.z))
			if barrel.angle_to(p.aim_way()) > 0.05 and id != "bow": # that one is held across you
				off_barrel.append([id, i, snappedf(barrel.angle_to(p.aim_way()), 0.01)])
	check(off_barrel.is_empty() and strays > 0.12, "from the hip every gun shoots where the barrel points, up to %.2f away from where the player looks %s" % [strays, off_barrel.slice(0, 4)])
	# The player's view has weight too: the view comes after the mouse, goes past the mouse, and ends where the mouse pointed.
	await fresh.call("pistol")
	var behind := 0.0
	var beyond := 0.0
	for i in 80:
		if i < 6:
			turn.call(0.15)
		await process_frame
		behind = maxf(behind, p.carry.at.y)
		beyond = minf(beyond, p.carry.at.y)
	check(behind > 0.03 and beyond < -0.005 and p.carry.at.length() < 0.003, "your view swings a little past where you turn, and back (%.3f, %.3f, %.4f)" % [behind, beyond, p.carry.at.length()])
	a.playing = false
	# Standing still, your feet follow when you've turned far enough, but not when you only aim.
	await fresh.call("pistol")
	var stood: float = p.bob
	p.rotate_y(0.3)
	await frames(30)
	var aimed: bool = p.bob == stood
	p.rotate_y(0.9)
	await frames(60)
	check(aimed and p.bob > stood + 3, "your feet follow when you turn, not when you aim")
	# Every step is another one.
	var dips := [[], []]
	p.rotation.y = 0
	Input.action_press("forward")
	for i in 60 * 8:
		var before := int(p.bob / PI)
		p.position.z = 20
		await frames(1)
		if i > 90 and int(p.bob / PI) != before:
			dips[before % 2].append(-p.body.speed.y)
	Input.action_release("forward")
	var sum := func(all: Array) -> float: return all.reduce(func(x: float, y: float) -> float: return x + y) / all.size()
	check(dips[0].size() > 5 and dips[0].max() > dips[0].min() * 1.15 and absf(sum.call(dips[0]) / sum.call(dips[1]) - 1) > 0.15, "no two steps are the same, and left isn't right (%.2f, %.2f)" % [sum.call(dips[0]), sum.call(dips[1])])
	# What the player sees through the sights is where the shot goes, also in the middle of a turn.
	p.guns.assign([a.Guns.make("smg", 1)])
	p.loadout.equip(0)
	Input.action_press("aim")
	await frames(60)
	var off := 0.0
	var swung := 0.0
	for i in 30:
		if i < 8:
			p.turned.x += 0.05
			p.rotate_y(-0.05)
		await frames(1)
		var lens: MeshInstance3D = p.hands[0].find_child("lens", true, false)
		var lit: Vector2 = lens.material_override.get_shader_parameter("aim") / tan(deg_to_rad(p.camera.fov) / 2)
		off = maxf(off, (Vector2(lit.x, -lit.y) - p.aim_spot()).length())
		swung = maxf(swung, p.aim_spot().length())
	Input.action_release("aim")
	check(off < 0.001 and swung > 0.02 and swung < 0.15, "shots follow the sights through a turn (%.4f off, %.3f from the middle)" % [off, swung])
	await fresh.call("pistol")

# Your own body: feet, wounds, breath, and the hand that isn't on the gun.
func flesh(a, p) -> void:
	stand_at(a, p, Vector3(18, 0, 26))
	p.rotation.y = 0
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	await frames(60)
	var l = p.limbs
	# The player's shadow does what the player does: the shadow is of the player's own arms and gun, and a chest and a head that move.
	var leans := func() -> float: return l.shade.chest.global_basis.y.angle_to(Vector3.UP)
	var upright: float = leans.call()
	var shade: Node3D = p.get_children().filter(func(n: Node) -> bool: return n.get_script() == p.Shade)[0]
	var throws := func(m: Node) -> bool: return shade.pairs.any(func(t: Array) -> bool: return t[0] == m and t[1].visible and t[1].cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and t[1].global_position.distance_to(m.global_position) < 0.02)
	check(p.hands[0].find_children("*", "MeshInstance3D", true, false).any(throws) and throws.call(l.arms[0][0]) and throws.call(l.shade.head), "the player's arms, gun and head are in the player's shadow")
	var moves := [0, 0]
	for walks: int in 2: # every time the shadow moves, all lamps around draw all shadows anew
		if walks:
			Input.action_press("forward")
		var was: Transform3D = shade.pairs[0][1].transform
		for i in 60:
			await physics_frame
			await process_frame
			moves[walks] += int(shade.pairs[0][1].transform != was)
			was = shade.pairs[0][1].transform
		Input.action_release("forward")
	check(moves[0] < 12 and moves[1] > 40, "the player's shadow keeps still while the player only breathes (%d of 60), and walks along (%d of 60)" % moves)
	# Three things that sway, each at another moment, move the shadows at the same moment, so all lamps draw anew in one frame and rest in the frames between (#58).
	var sways := [] # [what sways, the shadow]
	for k in 3:
		var thing := Node3D.new()
		thing.add_child(a.mesh_box(Vector3.ONE * 0.3, a.slate))
		a.add_child(thing)
		thing.global_position = Vector3(14 + k, 1, 26)
		sways.append([thing, p.Shade.new(thing, 0.02)])
		a.add_child(sways[k][1])
	await frames(20)
	var twin := func(k: int) -> float: return sways[k][1].pairs[0][1].global_position.x
	var stirs := 0
	for i in 120:
		var before := range(3).map(twin)
		for k in 3:
			sways[k][0].position.x = 14 + k + 0.06 * sin(i * 0.1 + k * 2)
		await physics_frame
		await process_frame
		stirs += int(range(3).map(twin) != before)
	check(stirs > 5 and stirs <= 21, "three things that sway move the shadows on the same beat (%d of 120 frames)" % stirs)
	sways[0][0].position.x += 1
	await frames(2)
	check(absf(twin.call(0) - sways[0][0].position.x) < 0.01, "and a shadow follows at once when the thing jumps")
	for one: Array in sways:
		one[0].queue_free()
	stand_at(a, p, Vector3(18, 0, 26))
	await frames(40)
	p.camera.rotation.x = -0.8
	await frames(4)
	await process_frame
	check(l.shade.head.global_basis.z.y > 0.6 and l.shade.head.global_position.distance_to(p.camera.global_position) < 0.2, "the shadow's head looks where the player looks")
	p.camera.rotation.x = 0
	p.stamina = 1.0
	Input.action_press("forward")
	Input.action_press("sprint")
	await frames(40)
	await process_frame
	var running: float = leans.call()
	Input.action_release("sprint")
	Input.action_release("forward")
	check(running > upright + 0.1, "and the shadow leans forward when the player runs (%.2f, standing %.2f)" % [running, upright])
	p.stamina = 1.0
	stand_at(a, p, Vector3(18, 0, 26))
	await frames(40)
	# A foot stays where the player put the foot until the next lift, comes down when the step sounds, and stands on the floor.
	var slid := 0.0
	var missed := 0
	var steps := 0
	var over := 0.0
	Input.action_press("forward")
	await frames(40)
	for i in 100:
		var before := int(p.bob / PI)
		var was: Array = l.feet.map(func(f): return [f.at, f.down])
		await frames(1)
		for k in 2:
			if was[k][1] and l.feet[k].down and l.feet[k].at.distance_to(was[k][0]) > 0.001:
				slid += 1
			if l.feet[k].down:
				over = maxf(over, absf(l.feet[k].at.y))
		if int(p.bob / PI) != before:
			steps += 1
			missed += int(not l.feet[0 if int(p.bob / PI) % 2 else 1].down)
	Input.action_release("forward")
	check(steps >= 4 and missed == 0 and slid == 0 and over < 0.01, "the player's feet land when the steps sound, and don't slide (%d steps, %d missed, %d slid)" % [steps, missed, slid])
	await frames(60)
	var apart: float = l.feet[0].at.distance_to(l.feet[1].at)
	check(l.feet[0].down and l.feet[1].down and apart > 0.1 and apart < 0.4, "and stand next to each other when you stop (%.2f m)" % apart)
	# Badly hurt, you hurry off the bad leg.
	var limp := []
	for hp: int in [100, 12]:
		p.health = hp
		await frames(80)
		var times := [[], []]
		var since := 0
		Input.action_press("forward")
		for i in 330:
			var before := int(p.bob / PI)
			p.position.z = 20
			await frames(1)
			since += 1
			if int(p.bob / PI) != before:
				if i > 60:
					times[before % 2].append(since)
				since = 0
		Input.action_release("forward")
		var sum := func(all: Array) -> float: return all.reduce(func(x: float, y: float) -> float: return x + y) / all.size()
		limp.append(sum.call(times[1]) / sum.call(times[0]))
		await frames(60)
	check(absf(limp[0] - 1) < 0.15 and limp[1] > 1.4, "badly hurt, you limp (%.2f as long on the good leg, was %.2f)" % [limp[1], limp[0]])
	p.health = 100
	# Out of breath, your shoulders go up and down.
	var heaved := []
	for left: float in [1.0, 0.0]:
		await frames(120)
		p.stamina = left
		p.winded = left == 0
		var low := 9.0
		var high := -9.0
		for i in 80:
			await frames(1)
			low = minf(low, p.gun.position.y)
			high = maxf(high, p.gun.position.y)
		heaved.append(high - low)
	check(heaved[1] > 0.035 and heaved[1] > heaved[0] * 2.5, "out of breath, you heave (%.3f m, was %.3f)" % [heaved[1], heaved[0]])
	p.stamina = 1
	p.winded = false
	# A blow throws the player the way the blow was going.
	var thrown := []
	for side: float in [-1.0, 1.0]:
		await frames(90)
		p.safe = 0
		p.health = 100
		p.camera.rotation.x = 0
		p.hurt(20, p.to_global(Vector3(side * 1.2, 1, 0)))
		await frames(5)
		thrown.append([p.head.position.x, p.gun.position.x - p.GUN_POS.x, p.camera.rotation.x])
	check(thrown[0][0] > 0.02 and thrown[1][0] < -0.02 and thrown[0][1] > 0.02 and thrown[1][1] < -0.02 and thrown[0][2] == 0, "a blow from the left throws you to the right, and the other way round %s" % [thrown])
	p.health = 100
	# The free hand
	var hands := func() -> Array: return [l.on, l.palm.visible, p.hands[0].get_node("left").visible]
	var at := []
	for id: String in ["pistol", "rifle"]:
		stand_at(a, p, Vector3(18, 0, 16))
		p.rotation.y = 0
		p.god = true
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		var e = dummy(a, Vector3(18, 0, 15.15))
		await frames(60)
		at.append(hands.call())
		if id == "pistol":
			p.reload_time = 1.0
			p.reloading = 1.0
			await frames(20)
			at.append(hands.call())
			p.reloading = 0
			await frames(20)
			e.free()
			await frames(40)
			at.append(hands.call())
	check(at == [["zombie", true, false], ["", false, true], ["", false, true], ["", false, true]], "a free hand keeps a zombie off you, and only one at a time is on the gun %s" % [at])
	clear(a)
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	# The zombie leans on the player's fist with all the zombie's weight. The fist moves with the zombie and never trembles, and a wrist only bends so far.
	stand_at(a, p, Vector3(18, 0, 16))
	p.rotation.y = 0
	p.god = true
	var first = dummy(a, Vector3(18, 0, 14))
	first.speed = 1.8
	first.attack = 999.0
	var bent := 0.0
	var shook := []
	var tips := []
	var folds := []
	var stuck := true
	for i in 300:
		await physics_frame
		await process_frame
		if i == 100: # another one comes nearer than the one you hold
			dummy(a, Vector3(18.7, 0, 15.6)).attack = 999.0
		if not l.landed:
			continue
		stuck = stuck and l.foe == first
		bent = maxf(bent, l.arms[1][1].global_basis.z.angle_to(-l.grip_of(l.palm).global_basis.z))
		folds.append(l.arms[1][0].global_basis.z.angle_to(l.arms[1][1].global_basis.z))
		tips.append(p.camera.to_local(l.palm.global_position))
		if tips.size() > 40:
			shook.append((tips[-1] - 2 * tips[-2] + tips[-3]).length())
	shook.sort()
	check(stuck and tips.size() > 200 and first.position.distance_to(p.position) > 0.6, "your fist stays on the one you hold off (%d of 300 steps, %.2f m away)" % [tips.size(), first.position.distance_to(p.position)])
	check(bent < 0.7 and shook[shook.size() / 2] < 0.003 and folds.max() - folds.min() > 0.1, "the arm gives and pushes back, but doesn't tremble (wrist bent %.2f, %.1f mm a step, elbow %.2f to %.2f)" % [bent, shook[shook.size() / 2] * 1000, folds.min(), folds.max()])
	first.hurt(10000000)
	await frames(40)
	check(l.foe != first, "and lets go when the zombie is dead")
	clear(a)
	await frames(30)
	var found := []
	var looked := []
	for tall: float in [3.0, 1.2]:
		var wall := StaticBody3D.new()
		wall.collision_layer = a.WORLD
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(0.6, tall, 6)
		wall.add_child(shape)
		wall.position = Vector3(17.1, tall / 2, 15)
		a.level.add_child(wall)
		await frames(90)
		found.append([l.on, snappedf(l.held.origin.x, 0.01), snappedf(l.held.origin.y, 0.1)])
		p.position.x = 17.78
		for pitch: float in [0.4, 0.0, -0.5, -1.0, -1.4]:
			p.camera.rotation.x = pitch
			await frames(20)
			looked.append([l.on, l.arms[1][0].basis.z.length() < 1.06 and l.short_of(-1, p.camera.to_local(l.palm.to_global(l.palm.get_child(0).get_meta("wrist")))).length() < 0.02])
		p.position.x = 18
		p.camera.rotation.x = 0
		wall.free()
		await frames(30)
	check(found[0][0] == "wall" and absf(found[0][1] - 17.4) < 0.05 and found[1][0] == "rail" and is_equal_approx(found[1][2], 1.2), "the hand leans on a wall, and lies on top of something low %s" % [found])
	check(looked.all(func(x: Array) -> bool: return x[0] and x[1]), "and the hand stays there wherever the player looks, on an arm no longer than an arm %s" % [looked])
	# Arms: from the shoulder over the elbow to the wrist, whatever you hold, also while reloading.
	var loose := []
	var straight := []
	for id: String in a.Guns.ALL:
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		await frames(40)
		for busy in [false, true]:
			if busy:
				p.reload_time = 1.0
				p.reloading = 1.0
				await frames(25)
			for i in 2:
				var hand: Node3D = l.hand_of(i)
				var grip: Node3D = hand.get_children().filter(func(n): return n.visible)[0]
				var fore: Node3D = l.arms[i][1]
				var upper: Node3D = l.arms[i][0]
				var elbow: Vector3 = fore.transform * Vector3(0, 0, -l.FORE / 2)
				if (fore.transform * Vector3(0, 0, l.FORE / 2)).distance_to(grip.global_transform * grip.get_meta("wrist")) > 0.01 or elbow.distance_to(upper.transform * Vector3(0, 0, l.UPPER / 2)) > 0.02:
					loose.append([id, busy, i])
				if not busy and upper.basis.z.angle_to(fore.basis.z) < 0.2:
					straight.append([id, i])
		p.reloading = 0
	check(loose.is_empty() and straight.is_empty(), "your arms hold on to every gun, and bend at the elbow (loose %s, straight %s)" % [loose, straight])
	p.guns.assign([a.Guns.make("bow")])
	p.loadout.equip(0)
	await frames(40)
	Input.action_press("shoot")
	await frames(70)
	var bow: Node3D = p.hands[0]
	var pulls: Vector3 = p.camera.to_local(bow.get_node("right").global_position)
	var holds: Vector3 = p.camera.to_local(bow.get_node("left").global_position)
	Input.action_release("shoot")
	await frames(4)
	check(pulls.length() < 0.3 and holds.z < -0.55 and bow.get_node("right/busy").visible, "the string comes back to your cheek %s with the bow held out %s, and the hand flies open" % [pulls, holds])
	await frames(60)
	check(not bow.get_node("right/busy").visible, "and hooks on again")
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	await frames(30)
	# The view can be kept still. The gun goes on moving.
	a.hud.movement.value = 0
	Input.action_press("forward")
	var bobbed := 0.0
	var swung := 0.0
	for i in 60:
		p.position.z = 20
		await frames(1)
		bobbed = maxf(bobbed, absf(p.head.position.y - p.EYES))
		swung = maxf(swung, absf(p.gun.position.x - p.GUN_POS.x))
	Input.action_release("forward")
	check(bobbed < 0.02 and swung > 0.02, "the view can be kept still (%.3f m, the gun moves %.3f)" % [bobbed, swung])
	a.hud.movement.value = 1
	p.god = false
	await frames(30)

# The parasite's mouth up close: opens when the parasite leaps, comes off lip by lip, and leaves the player in the dark when the parasite bites.
func mouth(a, p) -> void:
	clear(a)
	p.god = true
	var l = a.Leech.new()
	l.arena = a
	l.position = p.position + p.basis.z * 3 # behind you
	a.game.add_child(l)
	await frames(90)
	l.dazed = 0
	l.leap()
	l.velocity = p.basis.z * 3 + Vector3.UP * 5 # a miss
	await frames(15)
	check(l.maw != null and l.bloom > 0.8 and l.links[0].get_child(0).mesh == l.meshes.bare, "the parasite's head opens when the parasite leaps")
	var smooth: Array = l.maw.find_children("*", "GeometryInstance3D", true, false).filter(func(m) -> bool: return not (m is MultiMeshInstance3D and m.multimesh.mesh is BoxMesh))
	check(smooth.is_empty() and l.maw.get_child_count() > 20, "the parasite's mouth is all blocks")
	await frames(75)
	check(l.maw == null and l.links[0].get_child(0).mesh == l.meshes.link0, "and closes after a miss")
	l.dazed = 0
	l.latch()
	var darkest := 9.0
	var lightest := 0.0
	for i in 60:
		await physics_frame
		darkest = minf(darkest, a.air.adjustment_brightness)
		lightest = maxf(lightest, a.air.adjustment_brightness)
	check(darkest < 0.15 and lightest > 0.95, "the picture goes dark when the parasite bites (%.2f to %.2f)" % [darkest, lightest])
	var off := []
	for pull: float in [0.0, 0.5, 0.95]:
		p.grip = pull
		await frames(2)
		off.append(l.maw.off)
	check(off[0] == 0 and off[1] > 1 and off[1] < 7 and off[2] == 9, "the parasite's lips come off one by one %s" % [off])
	for side: float in [-1, 1]:
		check(l.handle(side).x * side > 0.1 and l.handle(side).z < -0.2, "the player has hold of the parasite on both sides %s" % l.handle(side))
	a.over = true # the player died: the parasite eats on
	await frames(60)
	check(p.leech == l and l.bite > 0, "the parasite goes on eating when the player is dead")
	a.over = false
	p.grip = 2.0
	await frames(3)
	check(p.stab.how == "hold" and a.air.adjustment_brightness == 1 and is_instance_valid(l.stains), "with the parasite torn off, the picture is light again, with blood in the player's eyes")
	await frames(200)
	check(not is_instance_valid(l) or not is_instance_valid(l.stains), "which dries up")
	p.god = false
	clear(a)

# Finishing the parasite off: a stab at the right moment. Too early, too late or anything else, and the parasite is out of the player's hand and alive.
func knife(a, p) -> void:
	var s = p.stab
	var thing = p.leech
	thing.gape(0.1, 0.5, 0)
	for how in ["mouth", "belly", "early", "late", "KABOOM", "you died"]:
		if how != "mouth":
			clear(a)
			p.position = Vector3(18, 0, 3)
			thing = a.Leech.new()
			thing.arena = a
			thing.position = p.position
			a.game.add_child(thing)
			a.alive = 3
			await frames(40)
			thing.flying = false
			thing.latch()
			p.grip = 2.0
			await frames(2)
		var living: int = a.alive
		var full: int = thing.health
		var longest := 0.0
		for g in get_nodes_in_group("gibs"):
			g.remove_from_group("gibs")
		s.press() # still mashing
		var mashed: String = s.how
		p.safe = 0
		p.health = 100
		if how in s.ENDS:
			s.end = how
		if how == "mouth":
			p.hurt(10, p.position + Vector3.BACK)
			check(mashed == "hold" and p.health == 100, "the player holds the parasite, a press too many is forgiven, and nobody can hurt the player")
		while s.how == "hold":
			await physics_frame
			await process_frame
			for arm in p.limbs.arms:
				longest = maxf(longest, arm[0].basis.z.length())
			if how == "belly" and s.t < 0.45 and Engine.get_physics_frames() % 8 == 0: # still mashing, and the extra presses don't count against the player
				s.press()
			if how in s.ENDS and s.t > s.opens + 0.2 or how == "early" and s.t > s.STILL + 0.1:
				Input.action_press("use")
			elif how == "KABOOM" and s.t > 0.4:
				thing.swept(Vector3.BACK)
			elif how == "you died" and s.t > 0.4:
				a.over = true
		Input.action_release("use")
		if how in s.ENDS:
			var hung := 9.0 # how low the parasite's tail hangs from the player's hand
			var cuts := 0
			var before: Vector3 = p.position
			while s.how == "stab":
				await physics_frame
				await process_frame
				for arm in p.limbs.arms:
					longest = maxf(longest, arm[0].basis.z.length())
				if s.t > s.ENDS[how].ins[-1] + 0.02 and s.t < s.ENDS[how].hangs:
					cuts = thing.holes.size()
				if s.t > s.ENDS[how].drops - 0.19 and s.t < s.ENDS[how].drops - 0.12: # both ends of the parasite, if the parasite lies across the player's hand
					hung = maxf(p.camera.to_local(thing.cord[5]).y, p.camera.to_local(thing.cord[0]).y if how == "belly" else -9.0) - p.camera.to_local(thing.cord[1 if how == "mouth" else 2]).y
			var links: Array = get_nodes_in_group("gibs").filter(func(b): return b.has_meta("flesh"))
			check(a.alive == living - 1 and p.leech == null and links.size() == 6 and hung < (-0.14 if how == "mouth" else -0.04) and cuts == (0 if how == "mouth" else 5), "one tap at the right moment kills the parasite in the %s, the parasite hangs limp (%.2f m) and falls in one piece (%d links)" % [how, hung, links.size()])
			await frames(40)
			links = links.filter(func(b): return is_instance_valid(b))
			var apart := 0.0
			for i in range(1, links.size()):
				apart = maxf(apart, links[i].position.distance_to(links[i - 1].position))
			check(links.size() == 6 and apart < 0.2 and (links[0].position - before).dot(-p.basis.z) > 1, "and stays in one piece on the floor in front of you (%.2f m between two links)" % apart)
			check(longest < 1.06 and p.gun.visible and p.stowed == 0, "your arms are never too long (%.2f), and then you have your gun back" % longest)
			continue
		await frames(2)
		var out: bool = p.leech == null and s.how == "slip" and (not is_instance_valid(thing) or not thing.in_hand and thing.body.get_parent() == thing)
		await frames(50)
		var kills: bool = how == "KABOOM"
		check(out and s.how == "" and p.grabbing.is_empty() and a.alive == living - int(kills) and (kills or is_instance_valid(thing) and thing.health > 0), "%s: the parasite is out of the player's hand%s" % [how, "" if kills else ", alive"])
		if not kills:
			check(thing.health <= full - full / 4, "and a little weaker (%d of %d)" % [thing.health, full])
			thing.arena.player.bare = 0.0
		a.over = false
	clear(a)

func parasite(a, p) -> void:
	var parasites := func() -> Array: return get_nodes_in_group("enemies").filter(func(e): return e.kind == "leech")
	clear(a)
	p.god = false
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	p.position = Vector3(18, 0, 3)
	p.rotation.y = PI
	p.camera.rotation = Vector3.ZERO
	p.health = 100
	p.dodged = 9.0
	var carrier = dummy(a, Vector3(18, 0, 9), "host")
	carrier.max_health = 100
	carrier.health = 10
	var living: int = a.alive
	carrier.hurt(10)
	check(a.alive == living and not a.next, "a host's death leaves one more to kill")
	await frames(20)
	check(parasites.call().size() == 1 and not parasites.call()[0].visible, "the parasite squirms in the host first")
	await frames(25)
	check(parasites.call()[0].visible, "then the parasite is out")
	var waits := 0
	while not p.leech and waits < 600:
		waits += 1
		await physics_frame
	check(p.leech != null, "the parasite gets a player who stands still (%.1f s)" % (waits / 60.0))
	var had: int = p.health
	var loaded: int = p.weapon().ammo
	Input.action_press("shoot")
	await frames(70)
	Input.action_release("shoot")
	check(p.health < had and p.weapon().ammo == loaded, "the parasite drains the player, and the player can't shoot (%d)" % (had - p.health))
	p.health = 3
	p.safe = 0
	p.hurt(50, p.position + Vector3.BACK)
	check(p.health == 3, "nobody else can hurt the player with the parasite on the player's face")
	await frames(100)
	check(p.health == 1 and not a.over, "and the parasite alone never kills the player (%d)" % p.health)
	p.health = 100
	var presses := 0
	while p.stab.how == "" and presses < 40:
		presses += 1
		Input.action_press("use")
		await frames(4)
		Input.action_release("use")
		await frames(5)
	check(presses > 5 and presses < 14, "smashing F gets the parasite off (%d presses)" % presses)
	await knife(a, p)
	var kill_with := func(id: String, on_floor := 1) -> int: # how many shots
		clear(a)
		a.alive = 5
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		p.position = Vector3(18, 0, 3)
		var l = a.Leech.new()
		l.arena = a
		l.position = Vector3(18, 0, 5.2)
		a.wave = on_floor
		a.game.add_child(l)
		a.wave = 1
		l.ground = 0
		await frames(50)
		var fired := 0
		while is_instance_valid(l) and l.health > 0 and fired < 60:
			l.position = Vector3(18, 0.05, 5.2) if l.held <= 0 and not l.impact else l.position
			l.velocity = Vector3.ZERO if not l.impact else l.velocity
			l.attack = 9.0
			aim(p, l.position + Vector3.UP * 0.3)
			p.shots.shoot(p.weapon())
			fired += 1
			await frames(12)
			while is_instance_valid(l) and l.flying and l.impact:
				await physics_frame
		return fired
	var unkillable := []
	for id in a.Guns.ALL:
		var fired: int = await kill_with.call(id)
		if fired > 12:
			unkillable.append([id, fired])
		fired = await kill_with.call(id, 100)
		if fired > (45 if id != "scythe" else 2):
			unkillable.append([id, "floor 100", fired])
	check(unkillable.is_empty(), "every gun kills the parasite, on floor 100 too %s" % [unkillable])
	# A blade goes right through the parasite: two halves, whatever the parasite's health is, and also while the parasite is still inside a body.
	for how in ["on the floor", "in a leap", "in the body", "from above"]:
		clear(a)
		p.guns.assign([a.Guns.make("scythe")])
		p.loadout.equip(0)
		p.position = Vector3(18, 0, 3)
		p.bare = 99.0
		var l = a.Leech.new()
		l.arena = a
		l.position = Vector3(18, 0, 5)
		a.game.add_child(l)
		await frames(20 if how == "in the body" else 50)
		var inside: bool = l.rising > 0
		l.max_health = 1000000
		l.health = 1000000
		if not inside:
			l.position = Vector3(18, 0.1, 5)
			l.rotation = Vector3.ZERO
			l.velocity = Vector3.ZERO
			l.flying = false
		if how == "in a leap":
			l.leap()
		for g in get_nodes_in_group("gibs"):
			g.remove_from_group("gibs")
		living = a.alive
		p.blows.combo = 1 if how == "from above" else 0
		p.blows.slash = 0.3
		p.shots.shoot(p.weapon())
		await frames(9)
		var bits: Array = get_nodes_in_group("gibs").filter(func(b): return b.has_meta("strung"))
		var ends := bits.filter(func(b): return b.get_children().all(func(n): return not n is PinJoint3D)).size()
		check(inside == (how == "in the body") and a.alive == living - 1 and ends == 2 and bits.size() == (12 if how == "from above" else 6), "a blade cuts the parasite in two %s (%d pieces in %d halves)" % [how, bits.size(), ends])
		if how == "from above": # and once more
			await frames(30)
			p.camera.rotation.x = 0
			var one: Vector3 = get_nodes_in_group("gibs").filter(func(b): return b.has_meta("strung"))[0].position - p.position # the piece may have flown past the player
			p.rotation.y = atan2(-one.x, -one.z)
			p.blows.combo = 0
			p.blows.slash = 0.3
			p.shots.shoot(p.weapon())
			await frames(9)
			var whole: Array = get_nodes_in_group("gibs").filter(func(b): return is_instance_valid(b) and b.has_meta("strung"))
			check(whole.size() < 12, "and the halves can be cut again")
			p.rotation.y = PI
	clear(a)
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	p.rotation.y = PI
	p.camera.rotation = Vector3.ZERO
	for how in ["killed", "removed"]:
		var l = a.Leech.new()
		l.arena = a
		l.position = p.position
		a.game.add_child(l)
		await frames(40)
		l.flying = false
		l.latch()
		check(p.leech == l and l.body.get_parent() == p.camera, "on your face")
		if how == "killed":
			l.hurt(1000)
		else:
			l.free()
		await frames(3)
		check(p.leech == null and p.grabbing.is_empty() and p.camera.get_children().filter(func(n): return n.get_child_count() >= 6 and n != p.gun).is_empty(), "%s there, the parasite lets go" % how)
	await mouth(a, p)
	# A whole nest: the parasites take turns, with time in between to shoot some.
	clear(a)
	p.position = Vector3(18, 0, 9)
	p.health = 100000
	p.max_health = 100000
	for i in 6:
		var l = a.Leech.new()
		l.arena = a
		l.position = p.position + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 6) * 3
		a.game.add_child(l)
	var gaps := []
	var near_you := 0.0
	var since := -1
	a.carriers.came = true
	for i in 60 * 30:
		await physics_frame
		if p.leech:
			if since > 0:
				gaps.append(since / 60.0)
			since = 0
			p.grip = 2.0 # torn off right away
		elif since >= 0:
			since += 1
			if since > 90 and since < 60 * 6 and parasites.call().any(func(l): return l.dazed <= 0 and l.position.distance_to(p.position) < 2):
				near_you += 1 / 60.0
	check(gaps.size() >= 2 and gaps.min() > 6.5 and gaps.max() < 16, "a nest of parasites leaves the player time between two parasites %s" % [gaps])
	check(near_you < 3, "and the nest keeps away until then (%.1f s too close)" % near_you)
	p.max_health = 100
	p.health = 100
	clear(a)
	var bombed = dummy(a, Vector3(18, 0, 9), "host")
	bombed.max_health = 100
	bombed.health = 100
	bombed.crawling = true # or the host might only lose both legs
	a.blast(bombed.position + Vector3.UP * 0.5, 4, 500)
	await frames(45)
	check(parasites.call().is_empty(), "blow the host up and nothing gets out")
	clear(a)
	p.health = 100

# No zombie lives without a head or a chest, however tough the zombie is or whatever drives the zombie on. A brute once walked about with neither.
func doomed(a, p) -> void:
	var walk_on := []
	for kind in ["brute", "walker", "necromancer"]:
		for wild in [0.0, 1.0]:
			for i in 2:
				stand_at(a, p, Vector3(18, 0, 3))
				a.alive = 50
				var e = dummy(a, Vector3(18, 0, 12), kind)
				e.max_health = 9000
				e.health = 9000
				if wild:
					e.excite(1.0)
				await frames(3)
				for k in 90:
					if not is_instance_valid(e) or e.health <= 0 or e.is_lost(i):
						break
					var s: Vector3 = e.pieces[i].size / 2
					e.wound(i, Vector3(randf_range(-s.x, s.x), randf_range(-s.y, s.y), randf_range(-s.z, s.z)), 60)
					await frames(2)
				await frames(4)
				if is_instance_valid(e) and e.health > 0:
					walk_on.append([kind, wild, ["chest", "head"][i], e.health])
	check(walk_on.is_empty(), "nobody lives without a head or a chest %s" % [walk_on])
	clear(a)

# What you carry on 3 and 4.
func drones() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	var kit = p.kit
	a.timer = INF
	stand_at(a, p, Vector3(18, 0, 7))
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	await frames(40)
	var press := func(key: String) -> void:
		Input.action_press(key)
		await frames(2)
		Input.action_release(key)
	await press.call("kit1")
	check(kit.how == "" and p.gun.visible, "with nothing in your pockets 3 does nothing")
	# From the stand
	a.wave = 1
	a.cash = 100000
	a.yard.open_market()
	var sized := []
	for thing: String in a.Shop.Kit.ALL: # on the plinth every pocket item has to have a size, or the item is drawn endlessly big, and nobody sees the item
		var plinth = a.yard.stand("kit", thing, Vector3(18, 0, 18), 0.0, 0.0)
		await frames(2)
		var wrong: Array = plinth.find_children("*", "Node3D", true, false).filter(func(n: Node3D) -> bool: return not n.global_transform.is_finite())
		if wrong:
			sized.append([thing, wrong.size()])
		plinth.free()
	check(sized.is_empty(), "every pocket item floats over the plinth at the right size %s" % [sized])
	var stand = get_nodes_in_group("shops").filter(func(s): return s.kind == "kit")[0]
	for i in 3:
		stand.use()
	check(kit.have == ["drone", "drone"] and a.cash == 100000 - kit.ALL.drone.price and stand.blocked() != "", "you get one free and buy another, and no more $%d" % a.cash)
	check(stand.details().size() == 0 and stand.prompt().contains("3 or 4"), "and the stand says which keys (%s)" % stand.prompt())
	clear(a)
	# A parasite on the player's face while the drone comes out: the player still has the drone.
	await press.call("kit1")
	await frames(20)
	var bug = a.Leech.new()
	bug.arena = a
	bug.position = p.position
	a.game.add_child(bug)
	bug.rising = 0
	bug.latch()
	await frames(3)
	check(kit.how == "" and kit.have[0] == "drone" and p.grabbing.size() == 2 and p.leech == bug, "a parasite while the drone comes out, and the player still has the drone")
	bug.free()
	await frames(30)
	clear(a)
	p.god = true
	var longest := 0.0
	await press.call("kit1")
	check(kit.how == "drone" and p.hands_full(), "3 takes the drone out")
	while kit.how:
		await physics_frame
		await process_frame
		for arm in p.limbs.arms:
			if arm[0].visible:
				longest = maxf(longest, arm[0].basis.z.length())
	var q = kit.flying[-1]
	check(is_instance_valid(q) and kit.have == ["", "drone"] and p.grabbing.is_empty() and longest < 1.06, "and throws the drone up (arms %.2f)" % longest)
	await press.call("kit2")
	while kit.how:
		await physics_frame
	await frames(90)
	var two: Array = kit.flying.filter(func(d): return is_instance_valid(d))
	check(two.size() == 2 and two[0].position.distance_to(two[1].position) > 1.2 and kit.have == ["", ""], "and a second drone next to the first (%.1f m apart)" % (two[0].position.distance_to(two[1].position) if two.size() == 2 else -1.0))
	var left = dummy(a, Vector3(13, 0, 14))
	var right = dummy(a, Vector3(23, 0, 14))
	await frames(30)
	check(two[0].foe != two[1].foe and two[0].foe and two[1].foe, "the two drones don't both go for the same zombie")
	left.free()
	right.free()
	two[1].crash(Vector3.ZERO)
	await frames(3)
	var battery: float = q.left
	a.alive = 0
	await frames(60)
	check(q.left == battery and q.position.distance_to(p.position + Vector3.UP * q.HIGH) < 6, "the drone stays with the player, and saves the battery while no enemy is there")
	a.alive = 50 # or the floor would be over when the zombie dies
	var e = dummy(a, Vector3(18, 0, 16))
	e.max_health = 80
	e.health = 80
	var secs := 0.0
	while is_instance_valid(e) and e.health > 0 and secs < 12:
		await physics_frame
		secs += 1 / 60.0
	check(secs < 12, "the drone shoots a zombie dead (%.1f s)" % secs)
	q.left = 0.05
	await frames(10)
	check(not is_instance_valid(q) and kit.flying.filter(func(d): return is_instance_valid(d)).is_empty(), "and comes down when the battery is empty")
	# The other kind of drone: up, around, and into the thickest of the crowd.
	clear(a)
	a.alive = 50
	stand_at(a, p, Vector3(18, 0, 5))
	p.god = true
	var crowd := []
	for i in 7:
		crowd.append(dummy(a, Vector3(17 + i % 3, 0, 20 + i / 3)))
		crowd[i].health = 80
		crowd[i].max_health = 80
	var lone = dummy(a, Vector3(10, 0, 8))
	kit.have[0] = "kamikaze"
	await press.call("kit1")
	while kit.how:
		await physics_frame
	var d = kit.flying[-1]
	var top := 0.0
	var took := 0.0
	var out := 0.0
	var fastest := 0.0
	while is_instance_valid(d) and took < 20:
		top = maxf(top, d.position.y)
		out = maxf(out, Vector2(d.position.x - a.city.middle.x, d.position.z - a.city.middle.z).length())
		fastest = maxf(fastest, d.velocity.length())
		await physics_frame
		took += 1 / 60.0
	await frames(60)
	var dead := crowd.filter(func(e): return not is_instance_valid(e) or e.health <= 0).size()
	check(top > 130 and top < 163 and took < 8 and dead >= 6 and lone.health > 0, "a kamikaze drone climbs into the sky (%d m, friends see the drone up to 163) and comes down on the crowd (%.1f s, %d of 7 dead)" % [top, took, dead])
	check(out < 46 and fastest > 100, "the drone stays clear of the towers (%d m out) and slams down (%d m/s)" % [out, fastest])
	await doomed(a, p)
	# The Apache: a flare, up from below, round the roof, and away. Once until the Apache's time is up, and once until a KABOOM.
	for how in ["leaves", "KABOOM"]:
		clear(a)
		a.alive = 50
		stand_at(a, p, Vector3(18, 0, 12))
		p.god = true
		var prey := []
		for i in 6:
			prey.append(dummy(a, Vector3(14 + i * 1.5, 0, 25)))
			prey[i].health = 80
			prey[i].max_health = 80
		kit.have[1] = "apache"
		await press.call("kit2")
		while kit.how:
			await physics_frame
		var h = kit.flying[-1]
		check(is_instance_valid(h) and h.mood == "called" and not h.visible and is_instance_valid(h.flare), "a flare calls the Apache, and at first there's nothing to see")
		var deepest := 0.0
		var drawn := 0.0 # how hard everything that hangs is pulled towards the place where the Apache comes up
		var early := 0.0
		while h.mood in ["called", "rise"]:
			deepest = minf(deepest, h.position.y)
			var to: Vector3 = (h.place() - p.position) * Vector3(1, 0, 1)
			drawn = maxf(drawn, a.flutter.pull.dot(Vector2(to.x, to.z).normalized()))
			early += float(drawn > 2 and h.position.y < 0) / 60
			await physics_frame
		check(drawn > 2 and early > 0.7 and a.flutter.pull.length() < 0.5 and a.flutter.pushes[0][1] > 2, "everything that hangs is pulled to where the Apache comes up, %.1f s before, and then blown away from the Apache (%.1f)" % [early, drawn])
		check(h.visible and deepest < -15 and h.position.y > 7, "the Apache comes up from below the roof (%d to %.1f m)" % [deepest, h.position.y])
		var hit_wall := false
		var fired := 0
		for i in 60 * 7:
			await physics_frame
			fired = h.shots
			hit_wall = hit_wall or h.position.y < 6 or Vector2(h.position.x - a.city.middle.x, h.position.z - a.city.middle.z).length() > 53
		if how == "leaves": # the Apache's searchlight ends at a wall
			var lit: Vector3 = p.position + Vector3(0, 0, 3)
			var long := func() -> float:
				for i in 60:
					h.light_up(lit)
				return h.spot.position.distance_to(h.cone.global_position)
			var free_way: float = long.call()
			var up: Vector3 = h.cone.global_position - lit
			a.box(what_stands(a), lit + up * 0.4, Vector3(6, 6, 6), null) # wherever the Apache is
			await frames(2)
			var blocked: float = long.call()
			check(blocked < free_way * 0.85 and blocked < up.length() * 0.8 and (-h.cone.global_basis.z).normalized().dot(-up.normalized()) > 0.99, "the Apache's searchlight ends at a wall (%.0f m, and %.0f without a wall)" % [blocked, free_way])
			what_stands(a).free()
			await frames(2)
		var dead_now: int = prey.filter(func(e): return not is_instance_valid(e) or e.health <= 0).size()
		check(dead_now >= 4 and fired > 5 and not hit_wall and h.position.distance_to(p.position) < 45 and h.position.distance_to(p.position) > 18, "the Apache stays near the player but not in the player's face, clear of everything, and tears the zombies up (%d of 6 in 7 s, %d shots)" % [dead_now, fired])
		if how == "leaves": # the floor is cleared in the middle of a burst: the Apache stops shooting and waits for the player, however long the player takes
			clear(a)
			a.next = Node3D.new()
			h.firing = 1.0
			h.salvo = 2
			await frames(20)
			var spent: Array = [h.shots, h.left]
			await frames(60 * 40)
			check(is_instance_valid(h) and h.mood == "hunt" and spent == [h.shots, h.left], "between two floors the Apache doesn't shoot, and the Apache's time stands still")
			a.next.free()
			a.next = null
			h.left = 0.0
		else:
			h.swept(Vector3.BACK)
		var gone := 0.0
		var bars := []
		while is_instance_valid(h) and gone < 25:
			await physics_frame
			gone += 1 / 60.0
			if is_instance_valid(h) and absf(gone - (0.9 if bars.is_empty() else 1.6)) < 0.01:
				bars.append(a.hud.lasting().size())
		check(bars == [1, 0], "a second later the Apache's bar is gone too %s" % [bars])
		check(gone < 22, "%s, and the Apache is gone (%.1f s)" % [how, gone])
	a.free()

# The bottomless grave and the pillar of fire, and what's new after which floor.
func toys() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	var kit = p.kit
	a.timer = INF
	clear(a)
	a.alive = 100
	p.god = true
	var fresh := func() -> void:
		clear(a)
		a.alive = 100
		for thing in get_nodes_in_group("bodies") + get_nodes_in_group("gibs"):
			thing.free()
		p.position = Vector3(18, 0, 26)
		p.velocity = Vector3.ZERO
		p.rotation.y = 0
		p.camera.rotation = Vector3(-0.1, 0, 0)
		await frames(30)
	var press := func(key: String) -> void:
		Input.action_press(key)
		await frames(2)
		Input.action_release(key)
	await fresh.call()
	var all := []
	for k in 9:
		all.append(dummy(a, Vector3(12 + k * 1.6, 0, 12 + k % 3 * 2.0)))
	var brute_one = dummy(a, Vector3(18, 0, 10), "brute")
	while not ["beam", "gears", "firefront", "vortex"].all(func(n: String) -> bool: return n in a.Sfx.all): # still being made
		await process_frame
	kit.have[0] = "pit"
	await press.call("kit1")
	while kit.how:
		await physics_frame
	check(kit.have[0] == "" and is_instance_valid(kit.flying[-1]) and p.gun.visible, "you throw the casket and have your gun again")
	var hole = kit.flying[-1]
	for i in 120:
		await physics_frame
		if hole.t >= 0:
			break
	check(hole.global_basis.y.angle_to(Vector3.UP) < 0.01, "flat")
	check(hole.t >= 0 and absf(hole.position.y) < 0.05 and hole.position.distance_to(p.position) > 5, "the grave lands on the floor a good way off (%s)" % hole.position)
	await frames(75)
	check(hole.angle < -1.5 and is_instance_valid(hole.hum) and hole.hum.is_in_group("playing"), "the grave's lid flies open (%.1f)" % hole.angle)
	var walked: Vector3 = p.position
	await frames(int(60 * 4.6))
	var most: int = hole.eaten if is_instance_valid(hole) else -1
	await frames(60)
	check(all.filter(func(e): return is_instance_valid(e) and e.health > 0).size() <= 1 and most >= 6, "and swallows nearly everybody (%d of 9)" % most)
	check(is_instance_valid(brute_one) and brute_one.health < 100000 and not is_instance_valid(hole), "a brute is too big for the grave, but feels the pull")
	var loops: Array = get_nodes_in_group("playing").filter(func(n) -> bool: return n.stream is AudioStreamWAV and n.stream.loop_mode != AudioStreamWAV.LOOP_DISABLED and not n.is_queued_for_deletion())
	check(loops.is_empty(), "and all is quiet when the grave is gone %s" % [loops.map(func(n): return n.get_groups())])
	for sound: String in ["beam", "gears", "firefront"]:
		var one: Node = a.play(sound, p.position)
		if one:
			await create_timer(one.stream.get_length() / one.pitch_scale + 0.4).timeout
			check(not is_instance_valid(one) or not one.is_in_group("playing"), "no loop goes on for ever (%s)" % sound)
	check(a.alive == 100 + 1 + 9 - 9 + all.filter(func(e): return is_instance_valid(e) and e.health > 0).size(), "and all the swallowed zombies count as dead (%d)" % a.alive)
	# Fire from the sky
	await fresh.call()
	all.clear()
	for k in 6:
		all.append(dummy(a, Vector3(12 + k * 2.4, 0, 14)))
		all[k].health = 90
	kit.have[0] = "judge"
	aim(p, Vector3(11, 0, 14))
	await press.call("kit1")
	while kit.how:
		await physics_frame
	var fire = kit.flying[-1]
	check(fire.global_basis.y.angle_to(Vector3.UP) < 0.01, "the pillar of fire stands upright")
	for i in 60 * 6: # drawn along the row
		await physics_frame
		aim(p, Vector3(11 + clampf((i - 70) / 200.0, 0, 1) * 15, 0, 14))
	check(all.filter(func(e): return is_instance_valid(e) and e.health > 0).is_empty(), "the pillar of fire burns the zombies that the player aims at (%d left)" % all.filter(func(e): return is_instance_valid(e) and e.health > 0).size())
	await frames(60 * 5)
	check(not is_instance_valid(fire), "and goes out")
	# A host is swallowed, and the parasite in the host too, before the parasite is even out
	await fresh.call()
	var hosts := []
	for k in 3:
		hosts.append(dummy(a, Vector3(16 + k * 2, 0, 16), "host"))
		hosts[k].health = 90
	a.alive = 3
	a.to_spawn = 7
	var other = kit.Pit.new()
	other.arena = a
	a.game.add_child(other)
	other.position = Vector3(18, 0, 16)
	other.open()
	await frames(60 * 8)
	check(get_nodes_in_group("enemies").is_empty() and a.alive == 0, "the grave swallows hosts with the parasites inside, and no missing zombie is counted (%d alive)" % a.alive)
	a.to_spawn = 0
	# New things
	var got := []
	for n in range(1, 12):
		var rng := RandomNumberGenerator.new()
		rng.seed = n
		got.append(kit.for_floor(n, rng))
	check(got.slice(0, 5) == ["drone", "kamikaze", "pit", "judge", "mech"] and got[6] == "apache", "something new after each of the first floors %s" % [got])
	a.wave = 3
	a.cash = 0
	a.yard.open_market()
	var stand = get_nodes_in_group("shops").filter(func(x): return x.kind == "kit")[0]
	check(stand.price() == 0 and stand.item == "pit", "and the first one is free")
	stand.use()
	check(kit.have.has("pit") and stand.price() == kit.ALL.pit.price, "but only the first ($%d)" % stand.price())
	a.free()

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

# Three in the air at once.
func gunships() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	a.timer = INF
	a.wave = 1
	clear(a)
	p.position = Vector3(18, 0, 16)
	p.god = true
	var all := []
	for k in 3:
		var h = p.kit.Gunship.new()
		h.arena = a
		h.position = p.position + Vector3.UP
		a.game.add_child(h)
		all.append(h)
		await frames(50)
	for k in 6:
		dummy(a, Vector3(10 + k * 2, 0, 12))
	var least := INF
	var most := 0.0
	var leans := 0.0
	for i in 60 * 16:
		await physics_frame
		if all.any(func(h) -> bool: return h.mood != "hunt"):
			continue
		for k in 3:
			least = minf(least, all[k].position.distance_to(all[(k + 1) % 3].position))
			most = maxf(most, ((all[k].position - p.position) * Vector3(1, 0, 1)).length())
			leans = maxf(leans, rad_to_deg(all[k].basis.y.angle_to(Vector3.UP)))
	check(least > 14 and most < 52, "three Apaches keep out of each other's way (%.0f m at least) and near you (%.0f m at most)" % [least, most])
	check(leans > 8 and leans < 52, "and lean into the way the Apaches fly (%.0f degrees)" % leans)
	# A parasite comes at the player out of a crowd: the parasite got to the player's face 38 times out of 40, because the Apaches went on shooting at the nearest zombie
	for h in all.slice(1):
		h.free()
	var h = all[0]
	var got := 0
	for k in 6:
		clear(a)
		h.left = 99
		h.next_rocket = 99
		h.salvo = 0
		a.alive = 50
		for i in 9:
			var w = dummy(a, p.position + Vector3(sin(i * 0.7) * (4 + i % 4), 0, cos(i * 0.7) * (4 + i % 4)))
			w.attack = 99
		await frames(90 + k * 7)
		var bug = a.Leech.new()
		bug.arena = a
		bug.position = p.position + Vector3(k * 2 - 5, 0.1, -9)
		a.game.add_child(bug)
		for i in 60 * 6:
			await physics_frame
			if not is_instance_valid(bug) or bug.health <= 0 or bug.on:
				break
		got += int(not is_instance_valid(bug) or bug.health <= 0)
	check(got >= 4, "an Apache shoots a parasite before any other enemy, before the parasite is on the player's face (%d of 6)" % got)
	# The flare that calls the Apache burns, sputters, and is gone
	clear(a)
	var stick := Node3D.new()
	stick.position = p.position + Vector3(0, 0.1, -4)
	a.game.add_child(stick)
	var flare = p.kit.Gunship.Flare.lit(stick, a, "red")
	var puffs: int = a.bits.smoke.next
	await frames(60)
	check(flare.light.light_energy > 2 and posmod(a.bits.smoke.next - puffs, a.Bits.PUFFS) > 10, "a flare lights up what's around the flare, and smokes (%.1f)" % flare.light.light_energy)
	await frames(int(60 * (flare.BURNS + flare.DIES + flare.AFTER)))
	check(not is_instance_valid(flare), "and burns out")
	stick.free()
	a.free()

# A walking tank from the sky: getting in, what the tank's arms and feet do, what the tank takes, and how the tank ends.
func iron_coffin() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	var kit = p.kit
	a.timer = INF
	clear(a)
	a.alive = 50
	stand_at(a, p, Vector3(18, 0, 24))
	await frames(40)
	var press := func(key: String, n := 2) -> void:
		Input.action_press(key)
		await frames(n)
		Input.action_release(key)
	var living := func(all: Array) -> int: return all.filter(func(e): return is_instance_valid(e) and e.health > 0).size()
	var weak := func(at: Vector3, kind := "walker") -> Node3D:
		var e = dummy(a, at, kind)
		e.health = 80
		e.max_health = 80
		return e
	var ahead := func(far: float, right := 0.0) -> Vector3: return p.position + p.basis * Vector3(right, 0, -far)
	# The iron coffin comes down where the player threw the flare, on any zombie there.
	kit.have[0] = "mech"
	await press.call("kit1")
	while kit.how:
		await physics_frame
	var m = kit.flying[-1]
	check(m.mood == "called" and is_instance_valid(m.flare) and kit.have == ["", ""], "a flare calls the iron coffin")
	while m.mood == "called":
		await physics_frame
	var under = weak.call(m.goal)
	var beside = weak.call(m.goal + Vector3(3.4, 0, 0))
	beside.health = 100000
	check(m.goal.distance_to(p.position) > 2.4 and m.goal.distance_to(p.position) < 9 and a.map[a.cell_of(m.goal)] == "." and is_instance_valid(m.mark), "the coffin picks open floor near the flare (%.1f m from the player), and shows the player where" % m.goal.distance_to(p.position))
	var secs := 0.0
	while m.mood == "comes":
		await physics_frame
		secs += 1 / 60.0
	await frames(20)
	check(secs < 1.2 and living.call([under]) == 0 and beside.position.distance_to(m.goal) > 4, "the coffin slams down (%.1f s) on the zombie there, and knocks the other zombies over (%.1f m away)" % [secs, beside.position.distance_to(m.goal)])
	var tall := 0.0
	var wide := 0.0
	for name in m.look:
		var box: AABB = m.look[name].global_transform * m.look[name].get_aabb()
		if name in ["hull", "thigh0", "thigh1", "foot0", "foot1"]:
			tall = maxf(tall, box.end.y - m.position.y)
			wide = maxf(wide, maxf(absf(box.position.x - m.position.x), absf(box.end.x - m.position.x)))
	check(tall + m.KNEELS < 2.76 and wide < 0.95, "the coffin fits under a catwalk and through a passage (%.2f m tall, %.2f to the side)" % [tall + m.KNEELS, wide])
	clear(a)
	a.alive = 50
	# In
	stand_at(a, p, m.position + Vector3(0, 0, 7).rotated(Vector3.UP, m.facing + PI))
	await frames(70)
	check(m.mood == "open" and m.lid > 1.8 and m.prompt() == "" and p.suit == null, "the coffin stands there open, and the player has to walk up to the coffin")
	stand_at(a, p, m.position + Vector3(0, 0, 1.9).rotated(Vector3.UP, m.facing + PI))
	await frames(5)
	check(m.prompt().contains("[F]") and m.body.collision_layer == m.SUIT, "then the coffin asks for F, and the player can't walk through the coffin")
	var fuel: float = m.left
	await press.call("use")
	p.safe = 0
	p.hurt(30, p.position)
	check(p.suit == m and not p.gun.visible and p.hands_full() and p.health == p.max_health, "the player backs into the coffin, and nobody can stop the player")
	var darkest := 1.0
	secs = 0.0
	while not m.worn():
		await physics_frame
		secs += 1 / 60.0
		if m.t > m.BOARD.shuts + 0.05:
			darkest = minf(darkest, m.gloom.albedo_color.r)
	await frames(30)
	await process_frame
	check(secs < 2.6 and darkest < 0.1 and m.gloom.albedo_color.r > 0.9, "the lid shuts, all is dark, and then the coffin's lamps come on (%.1f s)" % secs)
	check(p.camera.global_position.y - p.position.y > 2.05 and m.shutters.all(func(s): return not s.visible) and p.grabbing.size() == 2 and p.limbs.arms[0][0].visible and not p.limbs.hips.visible, "you look out from %.2f m up, with your hands on the levers" % (p.camera.global_position.y - p.position.y))
	check(m.left == fuel - (m.LASTS - m.left) + m.LASTS - fuel and m.left > m.LASTS - 1.0, "getting in costs no fuel")
	# Walking
	p.rotation.y = 0
	p.position = Vector3(18, 0, 26)
	p.velocity = Vector3.ZERO
	await frames(60)
	var from: Vector3 = p.position
	Input.action_press("forward")
	var slid := 0.0
	var down := 0
	for i in 90:
		var were: Array = m.feet.map(func(f): return [f.at, f.t])
		await physics_frame
		for k in 2:
			if were[k][1] >= 1 and m.feet[k].t >= 1:
				slid = maxf(slid, were[k][0].distance_to(m.feet[k].at))
			down += int(were[k][1] < 1 and m.feet[k].t >= 1)
	Input.action_release("forward")
	check(from.distance_to(p.position) > 4.4 and from.distance_to(p.position) < 6, "the coffin walks (%.1f m in 1.5 s)" % from.distance_to(p.position))
	check(down in [3, 4] and slid < 0.02, "with heavy steps, and each foot stays where the coffin put the foot (%d steps, sliding %.3f m)" % [down, slid])
	await frames(40)
	var crawler = weak.call(ahead.call(1.0, 0.36))
	crawler.crawling = true
	Input.action_press("forward")
	await frames(60)
	Input.action_release("forward")
	check(living.call([crawler]) == 0, "and crushes a zombie that crawls under the feet")
	# What reaches the coffin doesn't reach the player.
	clear(a)
	a.alive = 50
	var hull: float = m.hull
	p.hurt(20, ahead.call(1.0))
	await frames(8)
	p.hurt(20, ahead.call(1.0))
	check(m.hull == hull - 40 and p.health == p.max_health, "the zombies hammer on the hull, not on the player")
	var fists = dummy(a, ahead.call(4.0))
	fists.speed = 2.0
	hull = m.hull
	var jumped := 0.0
	for i in 300:
		await physics_frame
		jumped = maxf(jumped, fists.body.position.y)
		if m.hull < hull:
			break
	var off: float = (fists.position - p.position).length()
	check(jumped > 0.3, "the zombie jumps up at the glass for that (%.2f m)" % jumped)
	fists.attack = 999
	await frames(60)
	check(fists.body.position == Vector3.ZERO and m.climbers.is_empty(), "and stands on the floor again")
	check(m.hull < hull and p.health == p.max_health and off > 1.6 and off < 2.6, "and a zombie that really hits stands before the coffin, where the player sees the zombie (%.1f m)" % off)
	clear(a)
	a.alive = 50
	hull = m.hull + 40
	var bug = a.Leech.new()
	bug.arena = a
	bug.position = ahead.call(2.5) + Vector3.UP * 0.1
	a.game.add_child(bug)
	bug.rising = 0
	bug.dazed = 0
	bug.show()
	bug.leap()
	await frames(40)
	check(p.leech == null and m.pane.many(m.Pane.SLIME) > 60 and m.hull < hull - 40, "a parasite finds a window where your face would be")
	clear(a)
	a.alive = 50
	# The cannon
	p.position = Vector3(18, 0, 26)
	p.rotation.y = 0
	p.camera.rotation.x = -0.12
	await frames(10)
	var row := []
	for i in 5:
		row.append(weak.call(ahead.call(8.0, i * 1.1 - 2.2)))
	Input.action_press("shoot")
	for i in 190:
		p.rotation.y = sin(i / 19.0) * 0.32
		await physics_frame
	check(living.call(row) <= 3, "the coffin's cannon mows the zombies down (%d of 5 left)" % living.call(row))
	p.rotation.y = 0
	secs = 0.0
	while m.jammed <= 0 and secs < 10:
		await physics_frame
		secs += 1 / 60.0
	check(secs > 2 and secs < 6 and m.jammed > 0, "until the cannon is too hot")
	await frames(10)
	var shots: float = m.wait
	await frames(30)
	check(m.wait < shots, "then the cannon stops")
	Input.action_release("shoot")
	await frames(140)
	check(m.jammed <= 0 and m.heat < 0.6, "and cools down")
	# The coffin is heavy: the coffin comes after the player's eyes, goes past where the player looks, and settles there.
	var angle_to := func() -> float: return p.aim_way().signed_angle_to(-p.camera.global_basis.z, Vector3.UP)
	p.rotate_y(0.5)
	p.turned += Vector2(-0.5, 0)
	await frames(2)
	var began: float = angle_to.call()
	var past := 0.0
	secs = 0.0
	for i in 150:
		await physics_frame
		var now: float = angle_to.call()
		past = minf(past, now * signf(began))
		if absf(now) > 0.05:
			secs = i / 60.0
	check(absf(began) > 0.35 and past < -0.02 and secs > 0.2 and secs < 1.1 and absf(angle_to.call()) < 0.01, "the coffin's arms come after the player's eyes (%.2f behind, %.2f past, there after %.1f s)" % [absf(began), -past, secs])
	p.rotate_y(-0.5)
	# The fist
	clear(a)
	a.alive = 50
	p.camera.rotation.x = 0
	var one = weak.call(ahead.call(2.4))
	Input.action_press("aim")
	await frames(26)
	check(m.gripped == one and one.held > 0, "right click, and the claw has hold of a zombie")
	await frames(14)
	var chest: Vector3 = one.parts[0].position
	var looks_at_you: float = (-one.parts[0].global_basis.z).normalized().dot((p.camera.global_position - chest).normalized())
	check(chest.distance_to(m.claw()) < 0.6 and chest.distance_to(p.camera.global_position) < 2.2 and looks_at_you > 0.6, "who hangs right before your eyes, face to face (%.2f m from the claw, %.2f)" % [chest.distance_to(m.claw()), looks_at_you])
	var other = weak.call(ahead.call(9.0))
	aim(p, other.position + Vector3.UP * 1.2)
	Input.action_release("aim")
	var closest := 99.0
	for i in 300: # past the next zombie the thrown zombie may go over the edge, and the fall takes longer
		await physics_frame
		if is_instance_valid(one) and is_instance_valid(other):
			closest = minf(closest, one.position.distance_to(other.position))
		if i > 60 and living.call([one, other]) == 0:
			break
	check(m.gripped == null and closest < 1.6 and living.call([one, other]) == 0, "let go, and the zombie is thrown at the next zombie (%.1f m, %s)" % [closest, [one, other].map(func(e): return e.health if is_instance_valid(e) else "gone")])
	p.camera.rotation.x = 0
	await frames(20)
	one = weak.call(ahead.call(2.4))
	one.health = 100000
	one.max_health = 100000
	Input.action_press("aim")
	await frames(110)
	Input.action_release("aim")
	check(living.call([one]) == 0 and m.gripped == null and m.pane.many() > 150, "keep on, and the zombie is crushed, all over the player's window")
	# Right before the glass, where the player sees every notch of the crushing
	await frames(20)
	one = weak.call(ahead.call(2.4))
	var hung := []
	var shares := []
	Input.action_press("aim")
	for i in 130:
		await physics_frame
		if m.gripped != one:
			if hung:
				break
			continue
		await process_frame
		if m.vise.t > 0.4:
			hung.append(p.camera.global_transform.affine_inverse() * one.pieces[1].mesh.global_position)
		if m.vise.notch > shares.size():
			await process_frame
			shares.append(snappedf(one.pieces[0].left, 0.01))
	Input.action_release("aim")
	check(hung.size() > 40 and hung.all(func(at): return absf(at.x) < 0.45 and at.y > -0.1 and at.y < 0.6 and at.z < -0.7 and at.z > -1.5), "the zombie hangs before the player's eyes all that time (%d steps, the zombie's head at %s)" % [hung.size(), hung[-1] if hung else "?"])
	check(shares.size() == 3 and shares[0] < 1 and shares[1] < shares[0] and shares[2] < shares[1] and shares[2] > 0.36, "and the zombie's chest gives way in three notches %s" % [shares])
	# Let go halfway, and the zombie is thrown and has the old shape back
	await frames(20)
	one = weak.call(ahead.call(2.4))
	one.health = 100000
	one.max_health = 100000
	Input.action_press("aim")
	await frames(60)
	var squeezed: Vector3 = one.pieces[0].mesh.scale
	Input.action_release("aim")
	await frames(20)
	check(squeezed.x < 0.99 and one.pieces[0].mesh.scale == Vector3.ONE and m.gripped == null and one.position.distance_to(p.position) > 4, "let go halfway, and the zombie flies (%.1f m)" % one.position.distance_to(p.position))
	# Every kind of enemy
	var alive := []
	m.left = 1000.0 # all the kinds take a while
	for kind in ["runner", "spitter", "host", "summoner", "necromancer", "floater", "gargoyle", "crow", "leech"]:
		clear(a)
		a.alive = 50
		await frames(20)
		one = dummy(a, ahead.call(2.2) + Vector3.UP * (1.0 if kind == "crow" else 0.0), kind) if kind != "leech" else a.Leech.new()
		if kind == "leech":
			one.arena = a
			one.position = ahead.call(1.8) + Vector3.UP * 0.1
			a.game.add_child(one)
			one.rising = 0
			one.show()
		aim(p, one.position + Vector3.UP * (0.2 if kind in ["crow", "leech"] else 1.1))
		Input.action_press("aim")
		var had := false
		for i in 125:
			await physics_frame
			had = had or m.gripped != null
		Input.action_release("aim")
		if had and is_instance_valid(one) and one.health > 0:
			alive.append(kind)
		if not had:
			alive.append(kind + " got away")
	check(alive.filter(func(k): return " " not in k).is_empty() and alive.size() < 4, "no enemy in the claw survives that %s" % [alive])
	p.camera.rotation.x = 0
	m.hull = m.whole
	# A brute stays standing, and loses what the claw has
	for hurt in [false, true]:
		clear(a)
		a.alive = 50
		await frames(20)
		one = dummy(a, ahead.call(2.8), "brute")
		one.rotation.y = PI
		if hurt:
			one.health = 20000
		Input.action_press("aim")
		var stood := true
		var least := 99.0
		var steps := 0
		for i in 130:
			await physics_frame
			if m.gripped == one:
				steps += 1
				stood = stood and one.parts.is_empty()
				if steps > 30:
					least = minf(least, ((one.position - p.position) * Vector3(1, 0, 1)).length())
			elif steps:
				break
		Input.action_release("aim")
		await frames(3)
		if hurt:
			check(steps > 60 and stood and (not is_instance_valid(one) or one.health <= 0), "a badly hurt brute loses the head to the claw")
		else:
			check(steps > 60 and stood and least > 1.4 and one.health < 80000 and one.parts and (one.pieces[8].has("gone") or one.pieces[10].has("gone")), "any other brute loses an arm, a lot of health and the footing (%.2f m from the player, %d left)" % [least, one.health])
	clear(a)
	a.alive = 50
	await frames(20)
	var big = dummy(a, ahead.call(2.6), "boss")
	var had: int = big.health
	await frames(40)
	await press.call("aim", 30)
	check(m.gripped == null and big.health < had, "a boss only gets punched")
	# Jets, and a ram through a crate
	clear(a)
	a.alive = 50
	p.position = Vector3(18, 0, 26)
	await frames(30)
	var near = weak.call(ahead.call(1.2, 0.5))
	var far = dummy(a, ahead.call(3.4))
	var stood: Vector3 = far.position
	Input.action_press("jump")
	var top := 0.0
	for i in 90:
		await physics_frame
		top = maxf(top, p.position.y)
		if i == 30:
			Input.action_release("jump")
	check(top > 1.6 and top < 3.0, "the coffin jumps (%.1f m), but never over the fence" % top)
	check(living.call([near]) == 0 and far.position.distance_to(stood) > 1, "and comes down on the zombies")
	clear(a)
	a.alive = 50
	p.position = Vector3(18, 0, 26)
	await frames(30)
	var cell: Vector2i = a.cell_of(ahead.call(3.0))
	a.map[cell] = "c"
	var hit = dummy(a, ahead.call(4.5))
	from = p.position
	await press.call("dodge")
	await frames(40)
	check(a.map[cell] == "." and p.position.distance_to(from) > 4 and hit.position.z < 20, "C goes straight through a crate and the zombie behind the crate (%.1f m, the zombie flies %.1f)" % [p.position.distance_to(from), 21.5 - hit.position.z])
	# Out, and in again
	clear(a)
	a.alive = 0
	fuel = m.left
	await frames(60)
	check(m.left == fuel, "nobody there: no fuel burns")
	await press.call("use")
	await frames(50)
	var shape: CollisionShape3D = p.get_child(0)
	check(p.suit == null and p.gun.visible and p.grabbing.is_empty() and shape.shape.radius < 0.5 and m.mood == "open" and p.position.distance_to(m.position) > 1.2 and p.limbs.hips.visible, "F lets you out, with your gun in your hands")
	check(absf(p.camera.global_position.y - p.position.y - p.EYES) < 0.2, "on your own feet (%.2f m)" % (p.camera.global_position.y - p.position.y))
	Input.action_press("back")
	p.rotation.y = m.facing
	await frames(40)
	Input.action_release("back")
	check((p.position - m.position).length() > 0.85, "and the player can't walk through the coffin")
	stand_at(a, p, m.position + Vector3(0, 0, 1.6).rotated(Vector3.UP, m.facing + PI))
	await frames(5)
	await press.call("use")
	while not m.worn():
		await physics_frame
	check(p.suit == m, "and back in")
	# Up the stairs
	a.wave = 1
	a.to_spawn = 0
	a.floor_cleared()
	await frames(150)
	check(kit.have == ["", ""], "nothing in your pockets")
	kit.have[0] = "mech"
	fuel = m.left
	var st: Dictionary = a.stairs_of(1)
	p.position = stairs_foot(a, 1) + Vector3(1, 0, 0)
	p.rotation.y = 0 if st.up < 0 else PI
	await frames(10)
	Input.action_press("forward")
	secs = 0.0
	while a.next and secs < 12:
		await physics_frame
		secs += 1 / 60.0
	Input.action_release("forward")
	check(a.wave == 2 and p.suit == m and fuel - m.left < 0.1, "the coffin climbs the stairs with the player (%.1f s), and climbing costs no fuel (floor %d, %.2f of %.2f)" % [secs, a.wave, m.left, fuel])
	a.timer = INF
	a.to_spawn = 5
	await frames(130)
	# A KABOOM, and the end of the coffin
	clear(a)
	a.alive = 50
	hull = m.hull
	p.fall.struck(Vector3.FORWARD)
	check(p.fall.how == "" and m.hull < hull - 200 and m.dark > 0 and m.cracked >= 2, "a KABOOM rocks the coffin, and costs a third of the hull")
	# What's on the glass: blood runs down and dries, cracks stay
	m.left = 1000.0
	m.pane.wipe()
	m.pane.crack(Vector2(0.3, 0.1))
	await frames(30)
	var broken: int = m.pane.many(m.Pane.CRACK)
	m.runs_down(6)
	await frames(6)
	var fresh: int = m.pane.many()
	await frames(60)
	check(broken > 200 and fresh > 0 and m.pane.many() > fresh * 2, "blood runs down the glass (%d blocks of blood, then %d), beside the cracks (%d)" % [fresh, m.pane.many(), broken])
	m.splash(60)
	await frames(1500)
	check(m.pane.many() == 0 and m.pane.many(m.Pane.CRACK) >= broken, "the blood dries, and the cracks stay (%d and %d)" % [m.pane.many(), m.pane.many(m.Pane.CRACK)])
	m.left = m.LASTS
	await frames(60)
	m.hull = 5
	p.hurt(20, ahead.call(1.0))
	check(m.mood == "critical", "with no hull left there's no way back")
	var round := []
	for i in 6:
		round.append(weak.call(p.position + Vector3(4, 0, 0).rotated(Vector3.UP, i * TAU / 6)))
	var highest := 0.0
	secs = 0.0
	while is_instance_valid(m) and secs < 5:
		await physics_frame
		secs += 1 / 60.0
		highest = maxf(highest, p.position.y - a.floor_y(2))
	await frames(30)
	check(p.suit == null and highest > 2 and p.health == p.max_health and p.gun.visible, "the coffin throws the player out (%.1f m high)" % highest)
	check(living.call(round) == 0 and secs < 3, "and goes up as a bomb (%d of 6 left, after %.1f s)" % [living.call(round), secs])
	await frames(90)
	check(p.is_on_floor() and a.is_roof(p.position), "you come down on the roof")
	# Not with a floor over your head, and what's left behind is gone.
	a.alive = 0
	a.to_spawn = 0
	kit.have[0] = ""
	var parked = kit.Mech.new()
	parked.arena = a
	a.game.add_child(parked)
	kit.flying.append(parked)
	parked.comes_down(parked.lands_at(p.position + Vector3(4, 0, 0)))
	await frames(100)
	check(parked.mood == "open", "another one")
	a.floor_cleared()
	await frames(100)
	kit.have[0] = "mech"
	await press.call("kit1")
	check(kit.how == "" and kit.have[0] == "mech", "you can't call one with a floor over your head")
	p.position = a.stairs_foot() * Vector3(1, 0, 1) + Vector3.UP * (a.floor_y(3) + 0.1) + Vector3(0, 0, 8 if a.stairs_of(2).up > 0 else -8) * 2
	a.enter_next()
	await frames(3)
	check(not is_instance_valid(parked), "a coffin left behind goes with the floor under the coffin")
	var last = kit.Mech.new()
	last.arena = a
	a.game.add_child(last)
	last.build_cabin()
	last.board()
	await frames(80)
	a.free()

func crows() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	a.timer = INF
	a.wave = 3
	stand_at(a, p, Vector3(18, 0, 3))
	a.carriers.came = true
	var all_crows := func() -> Array: return get_nodes_in_group("crows")
	var bird := func(at: Vector3, mood := "circle"): # a crow with the crow's middle there
		a.spawn_enemy("crow")
		var c = all_crows.call()[-1]
		c.position = at + Vector3.DOWN * c.MID
		c.velocity = Vector3.ZERO
		c.rest = 99.0
		c.turn_to(mood)
		return c
	p.god = true
	for i in 6:
		a.spawn_enemy("crow")
	var far: float = all_crows.call().map(func(c): return c.position.distance_to(p.position)).min()
	var behind := []
	var aside := 0.0 # of where the player looks, where the crows hang before a dive
	var dives := 0
	var together := 0
	var was := {}
	for i in 60 * 40:
		await physics_frame
		p.rotation.y += 0.004
		if i > 60 * 30:
			a.flock.gap = 0 # as eager as crows get
		var busy := 0
		for c in all_crows.call():
			busy += int(c.mood in ["hover", "dive", "claw"])
			if c.mood == "hover" and was.get(c) != "hover":
				dives += 1
				if (c.position - p.position).dot(-p.basis.z) <= 0:
					behind.append(c.position - p.position)
			if c.mood == "dive" and was.get(c) == "hover":
				aside = maxf(aside, ((c.position - p.position) * Vector3(1, 0, 1)).angle_to(-p.basis.z))
			was[c] = c.mood
		together = maxi(together, busy)
	check(far > 20 and dives > 7, "crows come in from far away and dive (%d m, %d dives in 40 s)" % [far, dives])
	check(behind.is_empty() and together == 1, "never from behind you, and one at a time on low floors %s" % [behind])
	check(aside < 1, "the crows hang where the player is looking first (%d degrees aside at most)" % rad_to_deg(aside))
	check(all_crows.call().size() == 6 and all_crows.call().all(func(c): return c.position.distance_to(p.position) < 16), "and none gets lost")

	var waited := 0 # until the next one comes, when you've just killed one
	a.flock.gap = 0
	for c in all_crows.call():
		c.turn_to("circle")
	all_crows.call()[0].hurt(100)
	while all_crows.call().all(func(c): return c.mood not in ["hover", "dive"]) and waited < 900:
		waited += 1
		await physics_frame
	check(waited > 60 * 3 and waited < 900, "kill a crow and the next crow takes a while (%.1f s)" % (waited / 60.0))
	var crowd := []
	for n in [3, 7, 9, 11, 21]:
		crowd.append(a.Crow.many(n) * clampi((n - a.RARE.crow.floor) / a.RARE.crow.every + 1, 0, a.RARE.crow.most))
	check(crowd[0] >= 3 and crowd[1] <= 8 and crowd[-1] <= 18, "a few crows on low floors, and never a swarm %s" % [crowd])

	# One dive
	for how in ["stand", "dodge", "wall"]:
		stand_at(a, p, Vector3(18, 0, 3))
		p.god = false
		var c = bird.call(Vector3(18, 3.3, 9.2))
		c.warn()
		var wall: StaticBody3D
		var waits := 0
		while c.mood in ["hover", "dive"] and waits < 300:
			await physics_frame
			waits += 1
			if how == "dodge" and c.mood == "dive" and c.since > 0.25 and p.dodged > 1:
				p.dodge(Vector2.UP) # right through the crow
			if how == "wall" and c.mood == "dive" and not wall:
				a.box(a.game, Vector3(18, 1.5, 5), Vector3(4, 3, 0.4), null)
				wall = a.game.get_node("solid1")
		if how == "stand":
			check(p.health == 100 - c.DAMAGE and c.mood == "claw" and waits > 50, "a diving crow hits the player, a second after the warning (%d health, %.1f s)" % [p.health, waits / 60.0])
			await frames(60)
			check(p.health == 100 - c.DAMAGE and c.mood in ["climb", "circle"], "once, and then the crow leaves")
		elif how == "dodge":
			check(p.health == 100 and c.mood == "climb", "a dodge makes the crow miss")
		else:
			check(p.health == 100 and c.mood in ["tumble", "down"], "a wall stops the crow")
			await frames(40)
			check(c.mood == "down" and c.position.y + c.MID < 0.8, "and the crow lies on the floor (%.1f m high)" % (c.position.y + c.MID))
			wall.free()
			await frames(240)
			check(c.mood == "circle" and c.position.y + c.MID > 4, "then the crow takes off again")

	# Every gun, in the air and overhead
	var hard := []
	var slow := []
	for id in a.Guns.ALL:
		for i in 4: # near and overhead, then Pack-a-Punched once and twice
			var at := Vector3(18, 1.7, 6) if i == 0 else Vector3(18, 3.4, 4.6) if id == "scythe" else Vector3(18, 7, 8) # a blade has to reach the crow
			stand_at(a, p, Vector3(18, 0, 3))
			p.guns.assign([a.Guns.make(id, maxi(i - 1, 0))])
			p.loadout.equip(0)
			a.alive = 5
			var c = bird.call(at)
			await frames(2) # until shots find the crow there
			var shots := 0
			while is_instance_valid(c) and c.health > 0 and shots < 12:
				if c.held <= 0 and c.impact == 0:
					c.position = at + Vector3.DOWN * c.MID
					c.velocity = Vector3.ZERO
				aim(p, c.middle())
				p.draw = 1.0
				p.shots.shoot(p.weapon())
				shots += 1
				for k in 70 if id == "gravity" else 40 if id in ["bow", "crossbow"] else 14:
					await physics_frame
					if is_instance_valid(c) and c.held <= 0 and c.impact == 0:
						c.position = at + Vector3.DOWN * c.MID
						c.velocity = Vector3.ZERO
			if is_instance_valid(c) and c.health > 0 or a.alive != 5:
				hard.append([id, i, shots, a.alive])
			elif shots > (2 if id in ["gravity", "freeze", "sawed_off"] else 1): # buckshot can go past the crow
				slow.append([id, i, shots])
	check(hard.is_empty(), "every gun kills a crow, near and overhead, Pack-a-Punched or not %s" % [hard])
	check(slow.is_empty(), "with one shot %s" % [slow])
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)

	# What else kills crows
	stand_at(a, p, Vector3(18, 0, 3))
	var c = bird.call(Vector3(18, 1.4, 5))
	p.blows.blow_lands()
	check(not is_instance_valid(c) or c.health <= 0, "so does the butt of a gun")
	for thing in get_nodes_in_group("gibs"):
		thing.remove_from_group("gibs")
		thing.free()
	c = bird.call(Vector3(18, 5, 8))
	c.recent = 30
	c.hurt(30)
	check(get_nodes_in_group("gibs").size() > 0, "what's left of the crow falls (%d parts)" % get_nodes_in_group("gibs").size())
	await frames(150)
	check(get_nodes_in_group("gibs").any(func(g): return g.position.y < 1), "down to the floor") # now and then a wing ends up on a wall
	var gib = get_first_node_in_group("gibs")
	aim(p, gib.position)
	var hit: Array = p.shots.trace((gib.position - p.camera.global_position).normalized(), 0).dead
	check(not hit.is_empty(), "where the player can still shoot the part")
	for k in 3:
		bird.call(Vector3(17 + k, 4, 8))
	a.blast(Vector3(18, 4, 8), 3, 100)
	await frames(10)
	check(all_crows.call().is_empty(), "an explosion kills all the crows")
	c = bird.call(Vector3(18, 1.4, 7))
	c.stagger(Vector3.BACK, 6)
	check(c.mood == "tumble", "shoved, the crow tumbles")
	var summoner = dummy(a, Vector3(18, 0, 14), "summoner")
	summoner.attack = 0.0
	await frames(120)
	check(c.frenzy > 0, "a summoner works on crows")

	# A crow out of everybody's reach comes back alone.
	for at: Vector3 in [Vector3(18, -9, 9), Vector3(300, 40, 9)]:
		stand_at(a, p, Vector3(18, 0, 3))
		c = bird.call(at)
		var stuck := true
		for i in 60 * 14:
			await physics_frame
			stuck = stuck and c.position.distance_to(at) < 5
			if stuck:
				c.position = at
				c.velocity = Vector3.ZERO
		check(c.sees and c.position.distance_to(p.position) < 16 and c.position.y > 3, "a crow lost at %s comes back" % at)

	# Dying with claws in your face
	stand_at(a, p, Vector3(18, 0, 3))
	p.health = 1
	for k in 3:
		bird.call(Vector3(16 + k * 2, 6, 8))
	c = bird.call(Vector3(18, 3.3, 9.2))
	c.warn()
	for i in 200:
		await physics_frame
		if p.down:
			break
	check(p.last.how != "" and p.down and c.mood == "claw", "a crow can be the end of you")
	await frames(20)
	check(c.mood == "climb", "the crow lets go at once")
	await frames(240)
	check(all_crows.call().size() == 4 and all_crows.call().all(func(o): return o.mood == "circle" and o.position.y > 3) and a.flock.parts.body.multimesh.visible_instance_count == 4, "and all the crows circle over the player's body")
	a.free()
	await crows_among_walls()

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
	# One hits a lamp, right here
	var zombies := [dummy(a, p.position + Vector3(0, 0, -4)), dummy(a, p.position + Vector3(2, 0, -5), "runner")]
	var lamps: Array = a.level.get_children().filter(func(n): return n is OmniLight3D and n.has_meta("shine"))
	lamps.sort_custom(func(x, y): return x.global_position.distance_to(p.position) < y.global_position.distance_to(p.position))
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
	check(burnt.size() >= mini(victims.size(), 4) / 2 and burnt.all(func(d: Decal) -> bool: return d.basis.y.y > 0 and absf(d.global_position.y - a.floor_y(a.wave)) < 9), "the crowd's shapes are burnt into the floor and the walls (%d of %d)" % [burnt.size(), victims.size()])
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

# Something to hide behind, that can be taken away again.
func what_stands(a) -> Node3D:
	if not a.game.has_node("stands"):
		var stands_root := Node3D.new()
		stands_root.name = "stands"
		a.game.add_child(stands_root)
	return a.game.get_node("stands")

# Puts the player where the player sees the given place, some eight metres away, unless the player sees the place well already.
func goes_after(a, p, to: Vector3) -> void:
	var eyes := Vector3.UP * 1.6
	if p.position.distance_to(to) < 14 and a.ray(p.position + eyes, to, a.WORLD).is_empty():
		return
	var best := Vector3.INF
	for c: Vector2i in a.map:
		var at: Vector3 = a.cell_center(c.x, c.y) + Vector3.UP * a.floor_y(a.wave)
		if a.map[c] == "." and absf(at.distance_to(to) - 8) < absf(best.distance_to(to) - 8) and a.ray(at + eyes, to, a.WORLD).is_empty():
			best = at
	if best.is_finite():
		p.position = best
		p.velocity = Vector3.ZERO
		await frames(3) # the eyes arrive a frame or two later

# A statue that only moves when you don't look.
func gargoyles() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	a.go_to_floor(range(12, 40).filter(func(n: int) -> bool: # under the sky, as in the game: the freeze ray breaks no ceiling, and never got at a gargoyle above a ceiling
		return n % 5 and a.Floors.shell(1, n) == "open" and a.Floors.plan_of(1, n) != "crane" and a.Floors.generate(1, n).values().count("#") > 20)[0])
	a.timer = INF
	a.carriers.came = true
	await frames(5)
	var home: Vector3 = p.position
	var climbs_up := func() -> void: # the dive throws the player over the edge, and a player who hangs there only hits the wall
		if p.edge.how or p.flight.how:
			p.edge.ends()
			p.flight.ends()
			p.position = home
			p.velocity = Vector3.ZERO
	var fresh := func(sits := true) -> Node3D:
		clear(a)
		climbs_up.call()
		for thing in get_nodes_in_group("bodies") + get_nodes_in_group("gibs"):
			thing.free()
		a.alive = 1 # or the floor would be over
		p.health = 100
		p.safe = 0
		p.dodged = 9.0
		p.velocity = Vector3.ZERO
		a.spawn_enemy("gargoyle")
		var g = get_nodes_in_group("enemies")[-1]
		if sits:
			g.position = g.to_at
			g.be("perch")
			g.since = 0.6
		return g
	var stare := func(g: Node3D) -> void: aim(p, g.chest())
	var away := func(g: Node3D) -> void: aim(p, p.camera.global_position * 2 - g.chest())
	# The gargoyle comes flying, and sits down where the gargoyle can see the player
	var g = await fresh.call(false)
	check(g.mood == "fly" and g.position.distance_to(g.to_at) > 20, "a gargoyle comes from outside")
	for i in 60 * 4:
		await physics_frame
		if g.mood == "perch":
			break
	check(g.mood == "perch" and g.position.y > g.ground + 3.9 and g.can_dive(), "and sits on a wall with you in sight")
	# Look at the gargoyle, and the gargoyle is a statue
	g = await fresh.call()
	var turns := func(e) -> Array: return e.pieces.map(func(piece): return piece.node.transform) + [e.position, e.rotation]
	stare.call(g)
	await frames(3)
	var was: Array = turns.call(g)
	for i in 60 * 5:
		stare.call(g)
		await physics_frame
	check(turns.call(g) == was, "the gargoyle doesn't move while the player looks at the gargoyle")
	var moved := 0
	for i in 60 * 5:
		away.call(g)
		await physics_frame
		if g.mood != "perch" or turns.call(g) != was:
			moved = i
			break
	check(moved > 10, "but the gargoyle does move when the player looks away (after %.1f s)" % (moved / 60.0))
	# The dive: a warning first, whether you look or not
	for how: String in ["stand", "dodge"]:
		g = await fresh.call()
		g.patience = 5
		g.provoked = true
		var warned := 0
		var full: int = g.crust
		for i in 60 * 12:
			away.call(g)
			await physics_frame
			warned += int(g.mood == "wake")
			if how == "dodge" and g.mood == "dive" and g.position.distance_to(p.position) < 4.5 and p.dodged > 1:
				p.stamina = 1.0
				p.dodge(Vector2.RIGHT)
			if g.mood == "stuck":
				break
		check(g.mood == "stuck" and warned > 65, "the gargoyle warns the player for a while and dives (%.1f s)" % (warned / 60.0))
		if how == "stand":
			check(p.health < 75 and p.health > 40 and g.crust == full, "the gargoyle hits hard if the player stands there (%d health)" % p.health)
			for i in 60 * 14:
				p.health = 100
				await physics_frame
				if g.mood == "perch":
					break
			check(g.mood == "perch", "fights on foot, and then flies back up")
		else:
			check(p.health == 100 and g.crust < full * 0.7, "dodge, and the gargoyle breaks the gargoyle's own stone (%d of %d)" % [g.crust, full])
	# Stone first, then flesh
	g = await fresh.call()
	var before: int = g.health
	g.hurt(g.crust_full - 1)
	check(g.health == before and g.crust == 1 and g.seams.all(func(s): return s.visible), "the gargoyle's stone takes everything, and cracks")
	var stone: Mesh = g.pieces[0].mesh.mesh
	g.hurt(500)
	check(g.health == before and g.crust <= 0 and g.pieces[0].mesh.mesh != stone, "until the stone bursts off")
	g.hurt(1)
	check(g.health == before - 1, "then the gargoyle bleeds")
	g.hurt(9999)
	await frames(4)
	check(g.health <= 0 and a.alive == 1 and not g.parts.is_empty() and g.wings.is_empty(), "and falls off the wall, without wings")
	# Every gun works on the gargoyle
	var hard := []
	var again := []
	var todo: Array = a.Guns.ALL.keys()
	while todo: # each gun three times if need be: some guns blow the gargoyle up on top of a wall, where the player can't see the gargoyle
		var id: String = todo.pop_front()
		g = await fresh.call()
		p.guns.assign([a.Guns.make(id, 2)])
		p.loadout.equip(0)
		p.god = true
		var shots := 0
		while is_instance_valid(g) and g.health > 0 and shots < 150: # the nail gun and the minigun have small shots
			climbs_up.call()
			await goes_after(a, p, g.parts[0].position if g.parts else g.chest()) # a shotgun throws the gargoyle 20 metres away, or behind a wall
			if not is_instance_valid(g): # dead on the way there
				break
			if id == "scythe": # that takes one at your feet
				g.be("ground")
				g.stay = 9
				g.position = p.position - p.basis.z * 1.6
				g.position.y = g.ground
			if g.parts:
				aim(p, g.parts[0].position)
			else:
				aim(p, g.chest())
			if id == "gravity" and p.caught: # onto the floor, as any player would. Out over the edge the gargoyle only flies back
				aim(p, p.position - p.basis.z * 5)
			p.draw = 1.0
			p.shots.shoot(p.weapon())
			p.loadout.fill(p.weapon())
			shots += 1
			await frames(50 if id == "gravity" else 14)
		if a.alive != 1 or is_instance_valid(g) and g.health > 0:
			if again.count(id) < 2:
				again.append(id)
				todo.append(id)
			else:
				hard.append([id, shots, a.alive, g.mood if is_instance_valid(g) else "gone", g.position if is_instance_valid(g) else Vector3.ZERO])
		p.god = false
	check(hard.is_empty(), "every gun kills a gargoyle %s" % [hard])
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	g = await fresh.call()
	g.chill(1.0, 1, 100)
	check(g.frozen > 0, "the gargoyle can be frozen")
	g.hurt(1)
	check(g.health <= 0 and a.alive == 1, "and then the gargoyle shatters")
	g = await fresh.call()
	g.swept(Vector3.RIGHT)
	await frames(150)
	check(a.alive == 1, "a KABOOM takes the gargoyle along")
	# The gargoyle never keeps a floor from ending: the gargoyle comes for the player wherever the player stands and looks
	for n: int in [12, 13, 14, 16]:
		a.go_to_floor(n)
		a.timer = INF
		await frames(5)
		g = await fresh.call(false)
		p.god = true
		var dives := 0
		var outside := 0
		var last := ""
		for i in 60 * 60:
			await physics_frame
			if i % 240 < 120:
				stare.call(g)
			dives += int(g.mood == "dive" and last != "dive" or g.mood == "ground" and last != "ground")
			last = g.mood
			outside += int(g.mood in ["ground", "stuck"] and not a.is_roof(g.position))
		check(dives >= 3 and outside < 30, "the gargoyle keeps coming on floor %d (%d times in a minute, %d steps outside)" % [n, dives, outside])
		p.god = false
	a.free()

func floaters() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	a.timer = INF
	a.wave = 9
	a.carriers.came = true
	var rains := func() -> Array: return a.game.get_children().filter(func(n): return n.get_script() == a.Downpour)
	var bag := func(at: Vector3): # a floater already full, with the feet there
		var e = dummy(a, at, "floater")
		e.air = 1.0
		e.health = 170
		e.max_health = 170
		return e
	var dry := func() -> void:
		clear(a)
		for r in rains.call():
			r.free()
		for b in get_nodes_in_group("bodies"):
			b.free()

	# The floater alone: out of the grave, up, over to the player, and then the floater bursts
	for walks in [false, true]:
		dry.call()
		stand_at(a, p, Vector3(18, 0, 3))
		a.spawn_enemy("floater")
		var e = get_nodes_in_group("enemies")[-1]
		e.position = Vector3(18, -a.Enemy.DEPTH, 11)
		var up := 0.0
		var warned := 0
		var waits := 0
		while is_instance_valid(e) and waits < 60 * 25:
			await physics_frame
			waits += 1
			if is_instance_valid(e):
				up = maxf(up, e.position.y)
				warned += int(e.fuse > 0)
				if walks and warned == 30:
					p.position = Vector3(18, 0, 9)
		check(up > 1.6 and warned > 90 and waits < 60 * 22, "a floater rises, comes over you and bursts, with a warning (%.1f m up, %.1f s of %.1f)" % [up, warned / 60.0, waits / 60.0])
		await frames(60)
		check(p.health == 100 if walks else p.health < 75 and p.health > 55, "the player can walk out from under the floater" if walks else "and that hurts (%d health)" % p.health)

	# Over the others
	dry.call()
	stand_at(a, p, Vector3(18, 0, 3))
	var e = bag.call(Vector3(18, 2, 14))
	var under := []
	for k in 3:
		under.append(dummy(a, Vector3(17 + k, 0, 14)))
		under[-1].health = 195
		under[-1].max_health = 195
	var by = dummy(a, Vector3(23, 0, 14))
	var second = bag.call(Vector3(19.5, 2, 15))
	var living: int = a.alive
	e.hurt(1000)
	check(rains.call().size() == 1 and p.health == 100, "shot, the floater bursts")
	await frames(60)
	check(under.all(func(w): return not is_instance_valid(w) or w.health <= 0) and by.health == 100000, "and the acid kills the zombies below, nobody else")
	check(not is_instance_valid(second) and a.alive == living - 5, "another floater next to the first goes too, and all the dead count (%d left of %d)" % [a.alive, living])
	by.position = Vector3(18, 0, 14)
	await frames(60)
	check(by.health < 100000, "the pool goes on burning")
	await frames(60 * 7)
	check(rains.call().is_empty(), "until the pool dries up")

	# Holes
	dry.call()
	stand_at(a, p, Vector3(18, 0, 3))
	e = bag.call(Vector3(18, 2, 9))
	e.health = 100000
	await frames(5)
	aim(p, e.belly())
	var hit: Dictionary = p.shots.trace((e.belly() - p.camera.global_position).normalized(), 0).hits[0]
	check(hit.piece == 0, "the floater's belly is what the shot hits")
	p.shots.deal(hit, p.weapon().stats, -p.camera.global_basis.z, 35)
	check(not e.holes.is_empty(), "a shot makes a hole")
	await frames(60)
	check(e.position.z > 9.7, "and the gas pushes the floater away (%.1f m)" % (e.position.z - 9))
	for i in [2, 4]:
		e.sever(i, Vector3.UP)
		e.lose(i)
	await frames(60)
	check(e.position.y > 1.5 and not e.crawling and e.toppling <= 0, "the floater doesn't need legs")

	# In the head
	dry.call()
	e = bag.call(Vector3(18, 2, 9))
	await frames(5)
	living = a.alive
	e.hurt(200, true)
	check(rains.call().is_empty() and e.leaking and a.alive == living - 1, "a headshot lets the gas out")
	var far := 0.0
	for i in 60 * 4:
		await physics_frame
		if not is_instance_valid(e):
			break
		far = maxf(far, e.belly().distance_to(Vector3(18, 3.7, 9)))
	check(far > 2 and is_instance_valid(e) and not e.parts.is_empty() and rains.call().is_empty(), "the floater whizzes about, and ends up as a body (%.1f m)" % far)
	if is_instance_valid(e) and e.can_rise():
		e.rise_again()
		await frames(120)
		if is_instance_valid(e): # the floater can stagger off the roof
			check(e.empty and e.position.y < 0.5, "raised, the floater only walks")
			e.hurt(1000)
		check(rains.call().is_empty(), "and has nothing left to burst with")
	else:
		check(false, "a necromancer can raise the floater")

	# Ice
	dry.call()
	e = bag.call(Vector3(18, 2, 9))
	await frames(5)
	e.chill(1.0, 1, 100)
	check(e.frozen > 0, "the floater can be frozen")
	await frames(60)
	check(e.health <= 0 and rains.call().is_empty(), "and then the floater falls and shatters")

	# Every gun
	var hard := []
	var todo := [] # each gun twice if need be: some guns throw the floater where the player can't see the floater
	for id in a.Guns.ALL:
		todo.append_array([[id, 0, 2], [id, 1, 2]])
	while todo:
		var one: Array = todo.pop_front()
		var id: String = one[0]
		var level: int = one[1]
		dry.call()
		stand_at(a, p, Vector3(18, 0, 3))
		p.guns.assign([a.Guns.make(id, level)])
		p.loadout.equip(0)
		e = bag.call(Vector3(18, 1.6, 7) if id != "scythe" else Vector3(18, 1.6, 5))
		await frames(3)
		var shots := 0
		while is_instance_valid(e) and e.health > 0 and shots < 40:
			p.health = 100
			p.position = Vector3(18, 0, 3)
			aim(p, e.belly())
			p.draw = 1.0
			p.shots.shoot(p.weapon())
			p.loadout.fill(p.weapon())
			shots += 1
			await frames(60 if id == "gravity" else 16)
		if is_instance_valid(e) and e.health > 0 or a.alive != 1:
			if one[2] > 1:
				todo.append([id, level, 1])
			else:
				hard.append([id, level, shots, a.alive])
	check(hard.is_empty(), "every gun kills a floater %s" % [hard])
	a.free()

	# Straight over walls and gaps
	var crossed := 0
	a = await new_game()
	p = a.player
	for n in [9, 12, 14]:
		a.go_to_floor(n)
		a.timer = INF
		a.alive = 100
		p.god = true
		await frames(5)
		var start: Vector3 = a.spawns.reduce(func(best, s): return s if s.distance_to(p.position) > best.distance_to(p.position) else best, p.position)
		a.spawn_enemy("floater")
		e = get_nodes_in_group("enemies")[-1]
		e.position = start
		var inside := 0
		var steps := 0
		while is_instance_valid(e) and steps < 60 * 60:
			await physics_frame
			steps += 1
			if is_instance_valid(e) and e.rising <= 0:
				var at: Vector3 = e.belly()
				if a.map.get(Vector2i(floori(at.x / a.CELL), floori(at.z / a.CELL)), " ") == "#":
					crossed += 1
					inside += int(at.y < e.ground + a.WALL_H)
		check(not is_instance_valid(e) and inside == 0, "floor %d: the floater gets to the player from %d m away, over everything (%d s, %d in a wall)" % [n, start.distance_to(p.position), steps / 60, inside])

	check(crossed > 60, "right over the walls (%d steps)" % crossed)

	# Stuck somewhere, the floater tries another grave. And the floater can be the end of the player.
	e = null
	a.spawn_enemy("floater")
	e = get_nodes_in_group("enemies")[-1]
	e.rising = 0
	var stuck: Vector3 = p.position + Vector3(0, -4, 0)
	for i in 60 * 22:
		await physics_frame
		if e.rising > 0:
			break
		e.position = stuck
	check(e.rising > 0, "a stuck floater comes out of another grave")
	p.god = false
	p.health = 1
	e.rising = 0
	e.air = 1.0
	e.position = p.position + Vector3.UP * 2
	for i in 60 * 5:
		await physics_frame
	check((a.over or p.last.how != "" or p.edge.how) and not is_instance_valid(e), "the floater can kill the player (%s, %s, %d health, alive %d, gone %s)" % [p.last.how, p.edge.how, p.health, a.alive, not is_instance_valid(e)])
	a.free()

func dummy(a, at: Vector3, kind := "walker"):
	var e = a.make_enemy(kind)
	e.position = at
	a.game.add_child(e)
	a.alive += 1
	e.rising = 0
	e.position = at
	e.speed = 0
	e.health = 100000
	e.max_health = 100000
	return e

func clear(a) -> void:
	a.player.last.stops()
	for b in get_nodes_in_group("gibs"):
		for m: Node in b.find_children("*", "MeshInstance3D", true, false):
			if m.material_override in a.Player.Near.usual: # near.gd
				check(false, "nothing that has left the player's hands is seen through walls (%s)" % b.get_path_to(m))
	for e in get_nodes_in_group("enemies"):
		e.remove_from_group("enemies")
		e.free()
	a.alive = 1 # so the floor never counts as cleared

# Pairs of parts with faces in the same place, which flicker as you move.
func flickers(parts: Array) -> Array:
	var bad := []
	for i in parts.size():
		for j in i:
			var a := AABB(parts[i][2] - parts[i][1] / 2, parts[i][1])
			var b := AABB(parts[j][2] - parts[j][1] / 2, parts[j][1])
			if parts[i][0] == parts[j][0]:
				continue # same material, so the overlap can't be seen
			if (parts[i][3] if parts[i].size() > 3 else "") != (parts[j][3] if parts[j].size() > 3 else ""):
				continue # the two parts only touch for a moment
			for axis in 3:
				var u := (axis + 1) % 3
				var v := (axis + 2) % 3
				var overlap: bool = minf(a.end[u], b.end[u]) - maxf(a.position[u], b.position[u]) > 0.001 \
					and minf(a.end[v], b.end[v]) - maxf(a.position[v], b.position[v]) > 0.001
				if overlap and (absf(a.end[axis] - b.end[axis]) < 0.0002 or absf(a.position[axis] - b.position[axis]) < 0.0002):
					bad.append([j, i, "xyz"[axis]])
	return bad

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
			"crowd": check(many == 33 and pays == 100, "FULL HOUSE: half as many again, and the zombies pay double (%d, $%d)" % [many, pays])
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
			"brutes": check(brutes >= 2 and pressed, "HEAVYWEIGHTS: brutes, and Pack-a-Punch")
		if id != "crowd":
			check(many == 22 and pays == 50, "%s: as many as ever, for the usual money" % id)
	a.Floors.picked.clear()
	a.go_to_floor(4)
	a.to_spawn = 0
	a.timer = INF
	a.cash = 5000
	p.guns.assign([a.Guns.make("rifle"), a.Guns.make("pistol")])
	p.loadout.equip(0)
	var machine = a.press_stand()
	check(machine and machine.global_position.distance_to(a.by_stairs(0, 0)) > 4 and not machine.blocked(), "on the floor before the boss, Pack-a-Punch is out there while you fight")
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
	fresh.call(["sendoff"])
	var shell_head = dummy(a, Vector3(18, 0, 7))
	shell_head.health = 50
	var behind = dummy(a, Vector3(18.5, 0, 11))
	await frames(3)
	at_head.call(shell_head)
	p.shots.shoot(p.weapon())
	await frames(40)
	check(shell_head.health <= 0 and (behind.health < 100000 or behind.thrown), "Send-Off: the body knocks down the one behind")
	fresh.call(["chill"])
	var witness = dummy(a, Vector3(20, 0, 8))
	var first_head = dummy(a, Vector3(18, 0, 8))
	first_head.health = 50
	await frames(3)
	at_head.call(first_head)
	p.shots.shoot(p.weapon())
	check(witness.cold > 0.5, "Cold Case: a deadly headshot chills the zombies nearby")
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

# On the first floor, with everything that stood in between cleared away.
func on_the_range() -> Node3D:
	var a: Node3D = await new_game(true)
	a.timer = INF
	a.wave = 1
	a.alive = 1
	a.player.position = Vector3(18, 0, 3)
	# Clear the floor in between.
	for thing in a.level.get_children():
		if thing is StaticBody3D and thing.position.y > 0.3 and Rect2(3, 3, 30, 26).has_point(Vector2(thing.position.x, thing.position.z)):
			thing.free()
	await frames(3)
	return a

# The blocks of a gun that touch nothing which hangs together with the rest, and grips with a slit at the top.
func hangs_alone(parts: Array) -> Array:
	var boxes := parts.map(func(part: Array) -> Array: return [Transform3D(Basis.from_euler(part[4] if part.size() > 4 and part[4] else Vector3.ZERO), part[2]), part[1] / 2, part[0]])
	var inside := func(point: Vector3, box: Array, near: float) -> bool:
		var at: Vector3 = (box[0].affine_inverse() * point).abs() - box[1]
		return maxf(at.x, maxf(at.y, at.z)) < near
	var meets := func(one: Array, other: Array) -> bool:
		for pair: Array in [[one, other], [other, one]]:
			for x in 5:
				for y in 7:
					for z in 13:
						if inside.call(pair[0][0] * (pair[0][1] * Vector3(x / 2.0 - 1, y / 3.0 - 1, z / 6.0 - 1)), pair[1], 0.002):
							return true
		return false
	var held := [0]
	for i: int in held:
		for k in boxes.size():
			if k not in held and meets.call(boxes[i], boxes[k]):
				held.append(k)
	var alone := []
	for k in boxes.size():
		if k not in held:
			alone.append([k, parts[k][0], parts[k][2]])
	for k in boxes.size():
		var half: Vector3 = boxes[k][1]
		var turned: float = parts[k][4].x if parts[k].size() > 4 and parts[k][4] else 0.0
		if half.y > 0.06 and half.z > 0.028 and half.y > half.z and turned < -0.1 and (parts[k].size() < 4 or not parts[k][3]):
			for z: float in [-0.9, 0.0, 0.9]:
				var top: Vector3 = boxes[k][0] * (half * Vector3(0, 1, z)) + Vector3.UP * 0.003
				if not range(boxes.size()).any(func(o: int) -> bool: return o != k and inside.call(top, boxes[o], 0.001)):
					alone.append(["slit over the grip", k, top])
	return alone

func guns() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	var ahead := Vector3(18, 0, 7)

	var sunk := [] # once the sights of half of the guns were inside the guns, because boxes with details on top weren't counted
	for id: String in a.Guns.ALL:
		var about: Dictionary = a.Guns.sights_of(id, 0)
		if not about:
			continue
		var top: float = a.Guns.Armory.MODELS[id].parts.filter(func(part): return (part.size() < 5 or part[4] == Vector3.ZERO) and absf(part[2].x) < 0.03 and part[2].z < 0.05 and part[2].z > about.front).reduce(func(most, part): return maxf(most, part[2].y + part[1].y / 2), -1.0)
		if about.sight.y < top + 0.004:
			sunk.append([id, about.sight.y, top])
	check(sunk.is_empty(), "every gun's sights stand on the gun, and the player sees over the gun %s" % [sunk])
	var flicker := {}
	for id in a.Guns.ALL:
		var bad := flickers(a.Guns.Armory.MODELS[id].parts.filter(func(part): return part.size() < 5))
		if bad:
			flicker[id] = bad
	check(flicker.is_empty(), "no gun has flickering surfaces %s" % flicker)
	# Once the revolver and the shotgun had a hole between frame and grip, and nine other guns had blocks that hung in the air (the user)
	var gaps := {}
	for id: String in a.Guns.ALL:
		var alone := hangs_alone(a.Guns.Armory.MODELS[id].parts.filter(func(part: Array) -> bool: return part.size() < 4 or part[3] != "core")) # the core floats between the claws
		if alone:
			gaps[id] = alone
	check(gaps.is_empty(), "every gun is one piece, and every grip meets the gun %s" % gaps)

	var fires := {}
	var plain := []
	var shoots: Array = a.Guns.ALL.keys().filter(func(id: String) -> bool: return id != "scythe")
	for id: String in shoots:
		for level in 3:
			clear(a)
			p.guns.assign([a.Guns.make(id, level)])
			p.loadout.equip(0)
			p.reloading = 0
			var flew: int = a.brass.swarm.next
			p.shots.shoot(p.weapon())
			if not p.fire.visible:
				plain.append(id)
			if p.weapon().stats.has("shells") and a.brass.swarm.next == flew:
				plain.append(id + " has no shell")
			fires[p.fire.multimesh] = true
			await frames(12)
	check(plain.is_empty() and fires.size() == shoots.size() * 3, "every gun has a muzzle fire of a different shape at every level (%d) %s" % [fires.size(), plain])
	await frames(30)
	check(not p.fire.visible, "and the fire is gone in a moment")
	# A blade leaves a ribbon in the air (trail.gd)
	p.guns.assign([a.Guns.make("scythe")])
	p.loadout.equip(0)
	await frames(60)
	var ribbon: Trail3D = p.gun.find_children("*", "Trail3D", false, false)[0]
	var ribbons := [0, 0] # frames with a ribbon while the player turns round, and in a slash
	for i in 60:
		p.rotation.y += 0.08
		await process_frame
		ribbons[0] += int(ribbon.visible)
	p.shots.shoot(p.weapon())
	for i in 60:
		await process_frame
		ribbons[1] += int(ribbon.visible)
	check(ribbons[0] == 0 and ribbons[1] > 8 and not ribbon.visible, "the scythe leaves a ribbon in a slash, none while the player turns round, and the ribbon is gone in a moment %s" % [ribbons])
	# What flies has a ribbon too, and the ribbon goes to where the player sees the arrow, up to a step behind the true place (notes/glide.md)
	p.guns.assign([a.Guns.make("bow")])
	p.loadout.equip(0)
	await frames(60)
	p.shots.loose(p.weapon())
	var off := [] # metres from the ribbon to the arrow as the player sees the arrow
	for i in 12:
		await process_frame
		for t: Node in a.game.get_children():
			if t is Trail3D and is_instance_valid(t.of) and not t.over:
				t._process(1 / 60.0)
				off.append(snappedf(t.global_position.distance_to(t.of.get_global_transform_interpolated() * t.at), 0.01))
	check(off.size() > 2 and off.max() < 0.05, "an arrow pulls a ribbon that begins at the arrow the player sees %s" % [off])
	# A friend whose line is quiet is out of sight, and so is the friend's drone, but only for a while
	var drone := Node3D.new()
	a.game.add_child(drone)
	var line: Variant = load("res://game/trail.gd").behind(drone, Vector3.ZERO, "fire")
	a.game.add_child(line)
	var seen := []
	for i in 90:
		drone.position += Vector3(0.3, 0, 0)
		drone.visible = i < 30 or i > 60
		await process_frame
		if i in [20, 58, 80]:
			seen.append(is_instance_valid(line) and line.visible)
	drone.queue_free()
	await frames(40)
	check(seen == [true, false, true] and not is_instance_valid(line), "a drone that was out of sight for a while has the ribbon again, and the ribbon goes with the drone %s" % [seen])
	# A hot barrel goes on smoking, and then the barrel is cold
	for of: Array in [["revolver", 1], ["smg", 12], ["tesla", 1]]:
		p.guns.assign([a.Guns.make(of[0])])
		p.loadout.equip(0)
		for k: int in of[1]:
			p.shots.shoot(p.weapon())
			await frames(4)
		var hot: float = p.fire.warm
		await frames(12)
		var smoke: int = a.bits.smoke.next
		await frames(20)
		var wisps: int = posmod(a.bits.smoke.next - smoke, a.Bits.PUFFS)
		check(hot > 0.3 and wisps > 4 if of[0] != "tesla" else hot == 0 and wisps == 0, "%s: %s when you let go (%.2f, %d)" % [of[0], "the barrel smokes" if hot else "nothing burns in the gun, so there's no smoke", hot, wisps])
		await frames(60 * 4)
		check(p.fire.warm == 0, "%s: and then the barrel is cold" % of[0])
	# The gun shows what the gun has been through
	p.guns.assign([a.Guns.make("smg"), a.Guns.make("revolver")])
	p.loadout.equip(0)
	await frames(2)
	check(p.grime.hot < 0.05, "a cold gun doesn't glow")
	for k in 14:
		p.weapon().ammo = 30
		p.shots.shoot(p.weapon())
		await frames(4)
	var glows: float = p.grime.hot
	await frames(120)
	check(glows > 0.5 and p.grime.hot < glows and p.grime.hot > 0.2 and p.fire.warm < 0.2, "the gun's barrel glows after a burst, and longer than the barrel smokes (%.2f, %.2f)" % [glows, p.grime.hot])
	p.loadout.equip(1)
	await frames(2)
	check(p.grime.hot == 0, "the other one is cold")
	a.spray(p.camera.global_position - p.camera.global_basis.z * 9, Vector3.BACK, 1.5)
	var clean: float = p.grime.blood
	a.spray(p.camera.global_position - p.camera.global_basis.z * 1.2, Vector3.BACK, 1.5)
	check(clean == 0 and p.grime.blood > 0.1 and p.grime.old < 0.3, "blood gets on the gun when the player is near enough (%.2f)" % p.grime.blood)
	var most: float = p.grime.blood
	await frames(60 * 6)
	check(p.grime.blood < most and p.grime.old > 0.3, "dries, and wears off (%.2f, %.2f)" % [p.grime.blood, p.grime.old])
	# And on all the player wears, most on what is nearest
	var boot: Dictionary = p.limbs.stains[["boot", 0]]
	for of: Dictionary in p.limbs.stains.values():
		of.blood = 0.0
	a.spray(p.camera.global_position - p.camera.global_basis.z * 9, Vector3.BACK, 1.5)
	var none: bool = p.limbs.stains.values().all(func(s): return s.blood == 0)
	for k in 12:
		a.spray(boot.on.global_position + p.limbs.legs[0][2].global_basis.x * 0.3, Vector3.UP, 0.2)
	var bloody: Array = p.limbs.stains.values().map(func(s): return s.blood)
	check(none and bloody.size() >= 10 and bloody.min() > 0 and boot.blood > p.limbs.stains[["upper", 1]].blood * 1.3, "blood gets on arms, legs and boots, and most where the enemy bleeds %s" % [bloody])
	most = boot.blood
	await frames(60 * 3)
	check(boot.blood < most and boot.look.get_shader_parameter("soiled").x > 0 and p.limbs.legs[0][2].material_override == boot.look, "and wears off there, too (%.3f, %.3f)" % [boot.blood, most])
	# At the last level the muzzle fire shows a picture. A gun that never stops shows the picture now and then, or the picture stands there like a ring
	p.guns.assign([a.Guns.make("smg", 2)])
	p.loadout.equip(0)
	var shown := []
	for k in 40:
		p.weapon().ammo = 30
		p.shots.shoot(p.weapon())
		shown.append(p.fire.has_sign())
		await frames(4)
	check(shown[0] and shown.count(true) < 22 and shown.count(true) > 1, "the first shot of the SMG II is a honeycomb, and only some of the others (%d of 40)" % shown.count(true))
	for how: String in a.Gush.KINDS.slice(0, 3): # each kind of gush thrown, and what friends are told
		var before: int = a.gush.swarm.next
		a.spray(ahead + Vector3.UP, Vector3.BACK, 1.5, how, Vector3.RIGHT)
		await frames(2)
		check(a.gush.swarm.next != before, "blood flies as a %s" % how)
	var mass: int = a.gush.swarm.next
	for k in 10:
		a.spray(ahead + Vector3.UP + Vector3(k * 0.02, 0, 0), Vector3.BACK, 0.5, "sheet")
	await frames(2)
	check(posmod(a.gush.swarm.next - mass, a.Gush.MOST) <= 5, "ten pellets in one place make one big gush (%d)" % (a.gush.swarm.next - mass))

	for id in a.Guns.ALL:
		var before := 0
		for level in 3:
			clear(a)
			p.guns.assign([a.Guns.make(id, level)])
			p.loadout.equip(0)
			p.position = Vector3(18, 0, 3)
			p.velocity = Vector3.ZERO
			p.health = 50
			var near = dummy(a, ahead if id != "scythe" else Vector3(18, 0, 5))
			var by = dummy(a, near.position + Vector3(1.3, 0, 0.6))
			aim(p, near.position + Vector3.UP * (1.45 if id == "revolver" else 1.0))
			await frames(20)
			if id == "gravity": # pull, fling, land
				await click()
				await frames(40)
				await click()
				await frames(160)
			else:
				for i in 12 if id != "bow" else 3: # enough to freeze and nail
					await click()
					if id == "bow": # hold the string, then let go
						Input.action_press("shoot")
						await frames(60)
						Input.action_release("shoot")
						await frames(45)
				await frames(80)
			var dealt := 0
			for e in [near, by]:
				dealt += 100000 - (e.health if is_instance_valid(e) else 0)
			# Total damage says little: better guns kill sooner, or throw the zombies off the roof.
			check(dealt > 0 and p.weapon().stats.damage > before, "%s works and hits harder than before (%d)" % [p.weapon().stats.name, dealt])
			before = p.weapon().stats.damage

	# Guns hang in the middle of the rack, each in two cradles, and nothing hangs before a gun or behind a gun (gunrack.gd).
	var wall = a.Shop.new()
	wall.arena = a
	wall.kind = "gun"
	wall.item = "pistol"
	a.level.add_child(wall)
	var rack = wall.gunrack
	var crooked := []
	var loose := []
	var hidden := []
	for id: String in a.Guns.ALL:
		wall.show_gun(id)
		var span := AABB()
		for m in wall.shown.find_children("*", "MeshInstance3D", true, false):
			var part: AABB = wall.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
			span = span.merge(part) if span else part
		if absf(span.get_center().x) > 0.01 or span.size.x > rack.LONG + 0.01 or absf(span.position.z - rack.FACE - rack.OFF) > 0.02 or span.end.z > 0.45 or not rack.BOARD.encloses(Rect2(span.position.x, span.position.y, span.size.x, span.size.y)):
			crooked.append("%s %s" % [id, span])
		var parts: Array = rack.parts_of(id, wall.shown.transform * wall.shown.get_child(0).transform)
		var rests: Array = rack.rests_of(id, parts)
		if rests.size() != 2 or rests[1][0] - rests[0][0] < 0.25:
			loose.append([id, rests])
		for b: Array in rack.held.get_children().reduce(func(all: Array, m: Node) -> Array: return all + m.get_meta("boxes"), []):
			var box: AABB = b[0] * AABB(-b[1] / 2, b[1])
			if box.end.z > rack.FACE + 0.02 and parts.any(func(part: Array) -> bool: # many blocks of a gun are slanted, so look point by point
				var room: Vector3 = part[1] / 2 - Vector3.ONE * 0.012 / part[0].basis.get_scale().x
				return range(27).any(func(k: int) -> bool:
					var at: Vector3 = part[0].affine_inverse() * (box.position + box.size * Vector3(k % 3, k / 3 % 3, k / 9) / 2)
					return absf(at.x) < room.x and absf(at.y) < room.y and absf(at.z) < room.z)):
				hidden.append([id, box])
	check(crooked.is_empty(), "every gun hangs in the middle of the rack, and close to the board %s" % [crooked])
	check(loose.is_empty(), "every gun lies in two cradles %s" % [loose])
	check(hidden.is_empty(), "and nothing on the rack goes through the gun on sale %s" % [hidden.slice(0, 5)])
	# A gun that the player carries is gone from the rack, and hangs there again as soon as the player has no such gun any more (the user).
	wall.item = "smg"
	wall.show_gun("smg")
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	await frames(2)
	var price: String = rack.tag.text
	check(wall.shown.visible and price == "$%d" % a.Guns.ALL.smg.price, "the rack shows the gun and the price (%s)" % price)
	a.cash = 5000
	wall.use()
	await frames(2)
	check(p.loadout.owned("smg") and not wall.shown.visible and rack.tag.text == "TAKEN" and rack.held.visible, "the gun that the player buys is gone from the rack, and the cradles stay")
	p.loadout.equip(0)
	await frames(2)
	check(not wall.shown.visible, "also while the player holds the other gun")
	p.guns[1] = a.Guns.make("smg", 2)
	await frames(2)
	check(not wall.shown.visible, "also once the gun is Pack-a-Punched")
	p.loadout.equip(1)
	p.loadout.take("rifle")
	await frames(2)
	check(not p.loadout.owned("smg") and wall.shown.visible and rack.tag.text == price, "swapped for another gun, and the gun hangs there again")
	p.loadout.take("smg")
	await frames(2)
	check(not wall.shown.visible, "and is gone again when the player finds such a gun elsewhere")
	wall.free()
	a.free()

func aims() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	# The scythe goes through different slashes, and starts over after a pause.
	p.guns.assign([a.Guns.make("scythe")])
	p.loadout.equip(0)
	await frames(30)
	var slashes := []
	var ways := []
	for i in 5:
		p.shots.shoot(p.weapon())
		slashes.append(p.blows.combo)
		await frames(5)
		var tip: Vector3 = p.gun.position - p.gun.basis.z
		await frames(9)
		ways.append((p.gun.position - p.gun.basis.z - tip).normalized())
		await frames(16)
	await frames(80)
	p.shots.shoot(p.weapon())
	slashes.append(p.blows.combo)
	var alike := 0
	for i in 4:
		for j in i:
			alike += int(ways[i].dot(ways[j]) > 0.9)
	check(slashes == [0, 1, 2, 3, 0, 0] and alike == 0, "scythe slashes differ and combine (%s)" % [slashes])
	await frames(60)

	# A pair of pistols takes turns, and only the one that fired kicks.
	p.guns.assign([a.Guns.make("pistol", 1)])
	p.loadout.equip(0)
	await frames(30)
	var kicked := []
	for i in 2:
		p.shots.shoot(p.weapon())
		await frames(1)
		kicked.append([p.hands[0].position.z > 0.01, p.hands[1].position.z > 0.01])
		await frames(20)
	check(kicked == [[false, true], [true, false]], "of two pistols only the one that fires kicks (%s)" % [kicked])

	await weight(a, p)
	await flesh(a, p)

	# Leaning, and not through walls
	Input.action_press("lean_right")
	await frames(40)
	check(p.to_local(p.camera.global_position).x > 0.35 and p.head.rotation.z < -0.15, "E leans right (%.2f m)" % p.to_local(p.camera.global_position).x)
	a.box(a.level, p.to_global(Vector3(0.75, 1.5, 0)), Vector3(0.4, 3, 0.4), a.brick)
	await frames(40)
	check(p.to_local(p.camera.global_position).x < 0.33, "but not into a wall (%.2f m)" % p.to_local(p.camera.global_position).x)
	a.level.get_child(-1).free()
	Input.action_release("lean_right")
	await frames(40)

	# Down the sights: right in the middle, and back again.
	for id: String in a.Guns.ALL:
		for level in 2:
			p.guns.assign([a.Guns.make(id, level)])
			p.loadout.equip(0)
			if not p.optic():
				continue
			await frames(40)
			Input.action_press("aim")
			await frames(40)
			var seen: Vector3 = p.camera.to_local(p.hands[0].to_global(p.hands[0].get_meta("sight")))
			check(p.aim == 1 and Vector2(seen.x, seen.y).length() < 0.012 and seen.z < -0.05, "%s %d looks through the %s (%.4f off)" % [id, level, p.optic(), Vector2(seen.x, seen.y).length()])
			if p.optic() != "iron":
				var lens: MeshInstance3D = p.hands[0].find_child("lens", true, false)
				var lit: Vector2 = lens.material_override.get_shader_parameter("aim") / tan(deg_to_rad(p.camera.fov) / 2)
				check((Vector2(lit.x, -lit.y) - p.aim_spot()).length() < 0.001, "and what glows in the glass is where shots go")
			Input.action_release("aim")
			await frames(20)
			check(p.aim == 0 and absf(p.camera.fov - p.fov) < 0.01, "and lowers the gun")

	# The dot moves with the gun, and shots follow the dot.
	p.guns.assign([a.Guns.make("smg", 1)])
	p.loadout.equip(0)
	Input.action_press("aim")
	await frames(60)
	var still: Vector2 = p.aim_spot()
	p.shots.shoot(p.weapon())
	var far := 0.0
	for i in 12:
		await frames(1)
		far = maxf(far, (p.aim_spot() - still).length())
	var glass: Vector3 = p.camera.to_local(p.hands[0].to_global(p.hands[0].get_meta("sight")))
	check(far > 0.025 and still.length() < 0.12, "the dot jumps with the recoil (%.3f), and rests near the middle (%.3f)" % [far, still.length()])
	check((p.aim_spot() - Vector2(glass.x, -glass.y) / -glass.z / tan(deg_to_rad(p.camera.fov) / 2)).length() < 0.2, "and stays in the glass")
	Input.action_release("aim")
	await frames(30)

	# Trails stay on the barrel while you move.
	clear(a)
	p.guns.assign([a.Guns.make("rifle")])
	p.loadout.equip(0)
	await frames(20)
	Input.action_press("right")
	Input.action_press("shoot")
	var gap_seen := 0.0
	var trails := 0
	for i in 40:
		await process_frame
		await process_frame
		for t in get_nodes_in_group("tracers"):
			if not t.is_queued_for_deletion() and t.visible:
				trails += 1
				gap_seen = maxf(gap_seen, (t.global_transform * Vector3(0, 0, 0.5)).distance_to(p.flash_mesh.global_position))
	Input.action_release("right")
	Input.action_release("shoot")
	check(trails > 5 and gap_seen < 0.15, "bullet trails stay on the barrel while moving (%.2fm off, %d seen)" % [gap_seen, trails])

	# Off the roof
	clear(a)
	var cash: int = a.cash
	var flier = dummy(a, Vector3(18, 0, 28))
	await frames(2)
	flier.launch(Vector3.BACK, 24)
	await frames(200)
	check(not is_instance_valid(flier) and a.cash == cash + a.per_head(100), "a zombie thrown off the roof dies, and pays like any other")
	var stayer = dummy(a, Vector3(18, 0, 10))
	stayer.launch(Vector3.BACK, 6)
	await frames(240)
	check(is_instance_valid(stayer) and not stayer.thrown and absf(stayer.position.y) < 0.1, "a short throw lands the zombie back on both feet")

	await throws(a, p)

	# The gravity gun next to a wall: nobody goes through the wall, and nobody moves in step.
	clear(a)
	a.box(a.level, Vector3(18, 2, 22), Vector3(8, 4, 1), a.brick)
	var crowd := []
	for i in 8:
		crowd.append(dummy(a, Vector3(15 + i % 4 * 2, 0, 17 + i / 4 * 2)))
	await frames(3)
	for e in crowd:
		e.grab(Vector3(18, 2.2, 20.4))
	var inside := 0
	var spins := {}
	for i in 230:
		await physics_frame
		for e in crowd:
			for part in e.parts:
				if absf(part.position.z - 22) < 0.45 and absf(part.position.x - 18) < 3.9 and part.position.y < 3.9 or part.position.y < -0.05:
					inside += 1
		if i == 100:
			for e in crowd:
				spins[e.parts[0].angular_velocity.snapped(Vector3.ONE * 0.1)] = true
	check(inside == 0, "held zombies don't go through walls or the floor (%d)" % inside)
	check(spins.size() >= crowd.size() - 1, "held zombies all spin differently %s" % [spins.keys() if spins.size() < crowd.size() - 1 else ""])
	for e in crowd:
		e.launch(Vector3.BACK, 30) # straight into the wall
	for i in 60:
		await physics_frame
		for e in crowd:
			for part in e.parts:
				if absf(part.position.z - 22) < 0.4 and absf(part.position.x - 18) < 3.9 and part.position.y < 3.8:
					inside += 1
	check(inside == 0, "thrown zombies don't go through walls (%d)" % inside)
	await frames(200)
	check(crowd.all(func(e): return is_instance_valid(e) == false or e.parts.is_empty()), "zombies that land get back up")
	a.free()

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
	clear(a)
	a.free()

func gore() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	# The floor remembers the blood (pools.gd)
	clear(a)
	var pools = a.pools
	var there := Vector3(18, 0, 16)
	var had: Array = [pools.fell.size(), a.stains.splat_count]
	a.splat(there, Vector3.UP, 0.8)
	check(pools.fell.size() == had[0] + 1 and a.stains.splat_count == had[1], "blood on the floor goes into the picture of the floor")
	a.city.raise_to(a.floor_y(a.wave), a.ground_plan(a.tower_seed, a.wave))
	var hangs: int = a.bleeds.hung.get(a.wave, 0)
	for i in 30:
		a.bleeds.takes(p.position, 1.0)
	check(a.bleeds.hung.get(a.wave, 0) > hangs and a.bleeds.count > 0 and a.bleeds.hung[a.wave] <= a.bleeds.EACH, "and runs down the outside of the tower (%d streaks)" % a.bleeds.hung.get(a.wave, 0))
	a.city.raise_to(a.floor_y(a.wave), a.ground_plan(a.tower_seed, a.wave))
	check(a.bleeds.count >= a.bleeds.hung[a.wave] - 3, "where the streaks still hang when the player comes back (%d of %d)" % [a.bleeds.count, a.bleeds.hung[a.wave]])
	var falls = a.RedRain.new() # a boss is dead
	falls.arena = a
	falls.from = p.position + Vector3.UP * 2
	a.game.add_child(falls)
	await frames(100)
	var wrote: int = pools.fell.size() # of the fountain
	await frames(100)
	check(falls.amount() > 0.9 and pools.fell.size() < wrote + 20, "blood rains when a boss is dead, and the floor writes down none of the drops (%.1f, %d and %d stains)" % [falls.amount(), wrote, pools.fell.size()])
	falls.t = falls.ENDS
	await frames(3)
	check(not is_instance_valid(falls), "and stops")
	had = [pools.fell.size() - 1, a.stains.splat_count]
	a.splat(there, Vector3.UP, 0.8, a.SOOT, 1.0)
	a.splat(there, Vector3.UP, 0.8, Color("5d8a1a"), 1.0)
	a.splat(there + Vector3.UP, Vector3.RIGHT, 0.4)
	a.splat(there + Vector3.UP, Vector3.UP, 0.4)
	check(pools.fell.size() == had[0] + 1 and a.stains.splat_count == had[1] + 2, "soot and acid on the floor are stains as before, and in the air there is no blood (%d and %d)" % [pools.fell.size() - had[0], a.stains.splat_count - had[1]])
	for k in 12:
		a.splat(there + Vector3(randfn(0, 0.4), 0, randfn(0, 0.4)), Vector3.UP, 0.8)
	stand_at(a, p, there + Vector3(0, 0.05, 1.5))
	p.rotation.y = 0
	await frames(20)
	var before: int = pools.fell.size()
	Input.action_press("forward")
	await frames(150) # five metres a second: at least one print more than the test wants, whichever foot goes first
	Input.action_release("forward")
	var prints: Array = pools.fell.slice(before).filter(func(s: Array) -> bool: return absf(s[1] - 0.36) < 0.02)
	check(prints.size() >= 3 and prints.size() < 16 and prints[-1][0].y < there.z - 2.0 and prints[0][4] > prints[-1][4], "out of a pool the player's boots leave prints, fainter and fainter (%d)" % prints.size())
	before = pools.fell.size()
	var legless = zombie_at(a, "walker", there + Vector3(3, 0, -9))
	Wounds.start_legless(legless)
	await frames(240)
	var dragged: Array = pools.fell.slice(before).filter(func(s: Array) -> bool: return s[2] < 0.75 and s[1] > 0.4)
	check(dragged.size() >= 2, "an enemy without legs draws a trail (%d)" % dragged.size())
	# Gore
	clear(a)
	p.guns.assign([a.Guns.make("revolver")])
	p.loadout.equip(0)
	p.position = Vector3(18, 0, 3)
	p.velocity = Vector3.ZERO
	var target = dummy(a, Vector3(18, 0, 7))
	await frames(20)
	var head: Dictionary = target.pieces[1]
	aim(p, head.mesh.global_position)
	var stood: Transform3D = head.mesh.global_transform
	await click()
	await frames(3)
	head.mesh.global_transform = stood # the shot threw the head back
	check(head.has("cells") and head.left < 0.97 and head.left > 0.4 and target.pieces[0].has("cells") == false, "a headshot takes a chunk out of the head only (%.2f left)" % head.get("left", 1))
	var gap = a.Gore.meet(head, p.camera.global_position, -p.camera.global_basis.z)
	check(gap == null or gap.z > -0.15, "the hole is where the shot hit")
	var leg: Dictionary = target.pieces[2]
	var shots := 0
	while not target.crawling and shots < 8:
		aim(p, leg.mesh.global_transform * Vector3(randf_range(-0.08, 0.08), 0.12, 0))
		await frames(20)
		await click()
		shots += 1
	check(target.crawling and target.health > 0, "shooting a leg off makes a crawler (%d shots)" % shots)
	check(get_nodes_in_group("gibs").size() > 0, "the leg falls off as a loose piece")
	target.speed = 3
	target.think = 0
	await frames(200)
	check(target.position.distance_to(p.position) < 2.5 and p.health < p.max_health, "crawlers still come and get you")
	target.launch(Vector3.BACK, 6)
	await frames(260)
	check(target.parts.is_empty() and target.crawling and absf(target.position.y) < 0.2, "a thrown crawler lands and keeps crawling")
	target.health = 100000
	p.god = true
	for i in 20:
		if target.health <= 0:
			break
		target.speed = 0
		aim(p, head.mesh.global_transform * Vector3(randf_range(-0.15, 0.15), randf_range(-0.15, 0.15), randf_range(-0.15, 0.15)))
		await frames(20)
		await click()
	check(target.health <= 0, "shooting the whole head off kills the zombie")
	p.god = false
	p.health = p.max_health
	var tough = dummy(a, Vector3(18, 0, 9), "boss")
	for i in 60:
		tough.wound(2, Vector3(randf_range(-0.1, 0.1), randf_range(-0.3, 0.3), -0.1), 200)
		tough.wound(1, Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), -0.2), 200)
		await frames(1)
	check(not tough.crawling and tough.health > 0 and not tough.pieces[2].has("gone") and not tough.pieces[1].has("gone"), "a boss keeps both legs and the head, however much the player shoots at the legs and the head")
	var hollow = dummy(a, Vector3(14, 0, 9))
	hollow.health = 100000
	var holes := 0
	while hollow.health > 0 and holes < 30:
		hollow.wound(0, Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), -0.1), 520)
		holes += 1
		await frames(1)
	check(hollow.health <= 0, "nothing survives losing the chest (%d big shots)" % holes)
	await frames(60)
	for depth: float in [0.6, 1.3]: # how deep the zombie still is
		clear(a)
		for g in get_nodes_in_group("gibs"):
			g.free()
		var riser = dummy(a, Vector3(18, 0, 14))
		riser.rising = riser.RISE * (0.33 if depth < 1 else 0.55)
		await frames(1)
		riser.hurt(riser.health)
		await frames(2)
		if depth < 1:
			check(riser.parts.size() > 1 and riser.pieces[2].has("gone"), "killed halfway out of the grave, the top half is a ragdoll (%d parts)" % riser.parts.size())
			await frames(60)
			check(riser.position.y > -1.2, "and stays above ground (%.1f)" % riser.position.y)
		else:
			check(riser.parts.is_empty() and get_nodes_in_group("gibs").size() > 1, "killed with only the head out, the head bursts (%d bits)" % get_nodes_in_group("gibs").size())
	clear(a)
	var face: Dictionary = dummy(a, Vector3(18, 0, 14)).pieces[1]
	var one_deep: float = face.size.z / face.dims.z # what lies in one plane with a side of a block shows through the block from afar
	check(face.mesh.get_children().filter(func(n): return n is MeshInstance3D).all(func(eye): return absf(fposmod((eye.position.z - eye.mesh.size.z / 2 + face.size.z / 2) / one_deep + 0.5, 1.0) - 0.5) * one_deep > 0.004), "eyes don't flicker with the sockets")
	# Blades
	clear(a)
	for way: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3(1, 1, 0).normalized()]:
		var cut = dummy(a, Vector3(18, 0, 14))
		cut.hurt(cut.health)
		cut.slice(Plane(way, cut.pieces[0].mesh.global_position), Vector3.RIGHT)
		var halves: Array = cut.pieces.filter(func(x): return x.root == Vector3.ZERO)
		check(halves.size() >= 3 and cut.parts.size() > 6, "a slash along %s cuts a body in two (%d parts)" % [way, cut.parts.size()])
		if way == Vector3.UP:
			check(cut.pieces[6].on == 11 and cut.pieces[2].on == 6 and cut.pieces[1].on == 0, "the legs stay with the lower half, the head with the upper")
		await frames(20)
		cut.slice(Plane(Vector3.FORWARD, cut.pieces[0].mesh.global_position), Vector3.RIGHT)
		cut.slice(Plane(way.cross(Vector3.FORWARD), cut.pieces[0].mesh.global_position), Vector3.RIGHT)
		check(cut.pieces.size() > 8, "and the dead can be cut again (%d pieces)" % cut.pieces.size())
		await frames(30)
		check(cut.parts.all(func(b): return b.position.is_finite() and b.position.y > -0.3), "and nothing falls through the floor")
	clear(a)
	var low = dummy(a, Vector3(18, 0, 14), "spitter")
	Wounds.start_legless(low)
	low.attack = 0.0
	await frames(60)
	check(get_nodes_in_group("playing_orb").is_empty() and a.game.find_children("*", "", false, false).all(func(n): return n.get_script() != a.Orb), "a spitter that crawls doesn't spit")
	clear(a)
	var clinger = dummy(a, Vector3(18, 0, 14))
	check(clinger.clings_on(200000, 1.0, true) and clinger.crawling and clinger.health > 0 and clinger.pieces[2].has("gone") and clinger.pieces[4].has("gone"), "cut off at the waist, some crawl on")
	await frames(5)
	clinger.hurt(clinger.health)
	check(clinger.health <= 0 and not clinger.clings_on(1, 1.0), "but not twice")
	var heads := {}
	for i in 30:
		var h = dummy(a, Vector3(18, 0, 14))
		h.hurt(h.health, true)
		await frames(1)
		heads[h.pieces[1].left if not h.pieces[1].has("gone") else 0.0] = true
		h.free()
	check(heads.size() > 12, "headshots leave different wounds (%d of 30)" % heads.size())
	clear(a)
	var loser = dummy(a, Vector3(18, 0, 14))
	loser.launch(Vector3.FORWARD, 4)
	await frames(5)
	loser.sever(2, Vector3.UP)
	loser.lose(2)
	for i in 300:
		await frames(1)
		if loser.parts.is_empty() and loser.getting_up <= 0:
			break
	await frames(30)
	check(loser.parts.is_empty() and loser.crawling and loser.pieces.all(func(l) -> bool: return is_instance_valid(l.node)), "losing a leg in the air is safe")
	# What is inside (innards.gd)
	clear(a)
	var opened = dummy(a, Vector3(18, 0, 9))
	await frames(5)
	check(not opened.pieces[0].mesh.has_node("innards"), "a body nobody has shot has no organs")
	opened.wound(0, Vector3(0, 0.06, -0.17), 60)
	await frames(8)
	var inside = opened.pieces[0].mesh.get_node_or_null("innards")
	check(inside != null and inside.organs.has("cage") and inside.organs.has("heart") and inside.beats > 0, "a hole in the chest shows ribs and a heart that beats")
	var bones: int = inside.organs.cage.cells.count(1)
	for x: float in [-0.14, 0.14]:
		opened.wound(0, Vector3(x, 0.05, -0.08), 160)
		await frames(5)
	var fewer: int = inside.organs.cage.cells.count(1)
	check(fewer < bones and fewer > bones / 5, "shots break ribs, and not the whole cage at once (%d of %d blocks left)" % [fewer, bones])
	check(inside.sunk.size() > 0, "a torn lung sinks in")
	check(opened.struck(opened.pieces[0].mesh.global_transform * Vector3(0, 0.06, -3), opened.pieces[0].mesh.global_basis.z).has("piece"), "a shot through the hole meets what is behind the hole")
	opened.hurt(opened.health)
	await frames(30)
	check(inside.beats > 4 and opened.health <= 0, "the heart of the dead goes on")
	await frames(900)
	check(not is_instance_valid(inside) or inside.beats == 0 and inside.sunk.values().all(func(t: float) -> bool: return t >= 1), "until the heart stops, and the lungs are empty")
	clear(a)
	var apart = dummy(a, Vector3(18, 0, 12))
	apart.hurt(apart.health)
	apart.slice(Plane(Vector3.UP, apart.pieces[0].mesh.global_position), Vector3.RIGHT)
	await frames(12)
	check(apart.pieces[0].mesh.has_node("innards") and apart.pieces[11].mesh.has_node("innards"), "a blade opens both halves of a chest")
	check(apart.pieces.any(func(x) -> bool: return x.mesh.has_node("innards") and x.mesh.get_node("innards").guts != null), "and guts hang out of the belly")
	for sort: String in a.Enemy.KINDS:
		if sort in a.Enemy.BOSSES or sort == "gargoyle":
			continue
		clear(a)
		var other = dummy(a, Vector3(18, 0, 12), sort)
		await frames(3)
		other.wound(0, Vector3(0, 0.05, -other.pieces[0].size.z / 2 + 0.02), 120)
		other.wound(1, Vector3(0, 0.1, -other.pieces[1].size.z / 2 + 0.02), 10)
		await frames(8)
		check([0, 1].all(func(i: int) -> bool: return other.pieces[i].has("gone") or other.pieces[i].mesh.has_node("innards")), "%s: chest and head have an inside" % sort)
	clear(a)
	var e = dummy(a, Vector3(10, 0, 12))
	var began := Time.get_ticks_usec()
	for i in 20:
		e.wound(0, Vector3(0, 0, -0.17), 35)
		e.settle(0)
	print("INFO one torso wound takes %d us" % ((Time.get_ticks_usec() - began) / 20))
	var opening := 0
	var moving := 0
	for i in 12:
		var fresh = dummy(a, Vector3(4 + i * 2, 0, 12))
		fresh.wound(0, Vector3(0, -0.06, -0.17), 60)
		began = Time.get_ticks_usec()
		fresh.opens_up(fresh.pieces[0])
		opening += Time.get_ticks_usec() - began
		began = Time.get_ticks_usec()
		for k in 10:
			fresh.pieces[0].mesh.get_node("innards")._physics_process(1.0 / 60)
		moving += Time.get_ticks_usec() - began
	print("INFO the first look inside a chest takes %d us, and what moves in there %d us a step" % [opening / 12, moving / 120])
	clear(a)

	# Frozen zombies shatter
	clear(a)
	var ice = dummy(a, Vector3(18, 0, 12))
	ice.chill(1.0, 1, 100)
	ice.hurt(1)
	check(ice.health <= 0, "a frozen zombie shatters in one hit")

	# What's out on the floor
	clear(a)
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	var up: Node3D = a.build_floor(5)
	var shops := {}
	for s in get_nodes_in_group("shops"):
		shops[s.kind] = s
	check(shops.keys().size() == 2 and shops.has("box") and shops.has("ammo"), "only the box and ammo are out while you fight")
	a.cash = 0
	shops.box.use()
	check(not shops.box.paid and p.reach.how == "", "no money, no box")
	a.cash = 100000
	p.weapon().reserve = 0
	shops.ammo.use()
	check(p.loadout.is_full(p.weapon()) and a.cash < 100000, "the crate fills your guns")
	p.reach.got = {what = "steel", id = "tesla", level = 0} # the rest of the box test is in test_box.gd
	p.reach.given = false
	p.reach.give()
	p.reach.got = {}
	check(p.guns.size() == 2 and p.weapon().id == "tesla", "what you drag out of the mystery box fills the second slot")
	up.free()

	# Between floors
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	for n: int in [3, 4, 5]:
		a.wave = n
		a.level.free()
		a.level = a.build_floor(n)
		a.use_map(n)
		p.perks.clear()
		p.guns.assign([a.Guns.make("pistol")])
		p.loadout.equip(0)
		a.yard.open_market()
		var stands := {}
		for s in get_nodes_in_group("shops"):
			if s.get_parent() == a.level:
				stands[s.kind] = stands.get(s.kind, []) + [s]
		var steps: Rect2 = a.stairwell(n).grow(0.2)
		var clear_of := true
		var spots := []
		for kind in stands:
			for s in stands[kind]:
				if kind in ["box", "ammo", "pap"] and s.position.distance_to(a.by_stairs(0, 0)) > 12:
					continue
				clear_of = clear_of and not steps.has_point(Vector2(s.position.x, s.position.z)) and a.map[a.cell_of(s.position)] == "."
				var together: bool = kind in ["coffin", "redeal"] # coffins and the shovel stand close, with the shovel against the last coffin
				clear_of = clear_of and spots.all(func(o): return o[0].distance_to(s.position) > (0.9 if together and o[1] else 1.7))
				spots.append([s.position, together])
		check(clear_of, "floor %d: coffins and stands have room and leave the stairs free" % n)
		check(stands.coffin.size() == 3 and stands.has("gun") and stands.has("redeal") and stands.has("soda") and stands.has("pap") == (n == 4) and stands.has("bench"), "floor %d offers three coffins%s" % [n, ", and Pack-a-Punch is out there before the boss" if n == 4 else ""])
		var foot: Vector3 = a.by_stairs(0, 0)
		var out: Vector3 = a.by_stairs(0, 1) - foot
		var here: Array = get_nodes_in_group("shops").filter(func(s): return s.get_parent() == a.level)
		check(here.all(func(s): return absf(s.position.x - foot.x) > 1.8 or (s.position - foot).dot(out) < 0 or (s.position - foot).dot(out) > 3.5), "and nothing stands on the way to the steps")
		check(here.filter(func(s): return s.kind in ["coffin", "kit", "soda", "redeal"]).all(func(s): return (s.position - foot).dot(out) > 3 and (s.position - foot).dot(out) < 6.5 and s.global_basis.z.dot(out) < -0.6), "coffins, shovel, pocket item and sodas stand in front of the stairs and face the steps (the user)")
		check(here.filter(func(s): return s.kind == "way").all(func(s): return absf(s.position.x - foot.x) < 3.2 and (s.position - foot).dot(out) < 1.2), "and the headstones for the next floor stand right at the corners of the first step")
		var dummy_lid: Node3D = a.level.get_node_or_null("target")
		check(dummy_lid != null and dummy_lid.position.distance_to(stands.bench.position if stands.bench is Node3D else stands.bench[0].position) < 9.2 and here.all(func(s): return s.position.distance_to(dummy_lid.position) > 2), "a target stands opposite the gunsmith")
		var leafy: Array = (here + ([dummy_lid] if dummy_lid else [])).filter(func(s: Node) -> bool: return s.find_children("*", "MultiMeshInstance3D", true, false).any(func(m: Node) -> bool: return m.material_override.get("kind") == "leaves"))
		check(leafy.is_empty(), "green paint on a stand or on the target is paint and not leaves, which have dark gaps %s" % [leafy.map(func(s: Node) -> String: return s.get("kind") if "kind" in s else String(s.name))])
		if dummy_lid:
			await frames(180)
			p.guns.assign([a.Guns.make("rifle")])
			p.loadout.equip(0)
			p.position = dummy_lid.global_position + dummy_lid.global_basis.z * 4
			p.velocity = Vector3.ZERO
			await frames(30)
			var full: int = p.weapon().reserve
			var counts := []
			for height: float in [0.9, 1.68]: # the belly, and the head
				await frames(100)
				p.kick.at = Vector3.ZERO
				aim(p, dummy_lid.global_position + Vector3.UP * height)
				p.weapon().reserve = full - 5
				p.shots.bullets(p.weapon().stats)
				counts.append([dummy_lid.sum, dummy_lid.counter.text, p.weapon().reserve - full + 5])
			check(counts == [[40, "40", 1], [80, "80", 1]] and dummy_lid.speed != 0, "the target counts what a shot does, a hit on the head twice, and gives the round back %s" % [counts])
		var builds: Array = stands.coffin.map(func(s): return a.Perks.ALL[s.item].build).filter(func(b): return b != "")
		check(builds.all(func(b): return builds.count(b) == 1) and stands.coffin.all(func(s): return not a.Perks.ALL[s.item].has("price")), "from different builds, and no sodas")
		a.cash = 0
		var taken := 0
		for c in stands.coffin:
			if c.is_in_group("shops"):
				c.use()
				taken += 1
		check(taken == (2 if n == 5 else 1) and p.perks.size() == taken and a.yard.coffins.is_empty(), "taking %d is free, and the rest go (%d)" % [taken, p.perks.size()])
		if n == 5:
			a.cash = 100000
			stands.gun[0].use()
			check(p.guns.size() == 2 and p.weapon().id == stands.gun[0].item, "the stand sells a gun")
			var machine = a.yard.stand("pap", "", a.by_stairs(-7, 7), 0.0, 0.0)
			var other: String = p.guns[0].id
			for i in 2:
				p.loadout.equip(1)
				p.weapon().ammo = 0
				machine.use()
				check(p.weapon().id == other and p.guns[1].has("away"), "the machine takes your gun, and you still have the other")
				check(a.hud.carried().is_empty(), "and the gun in the machine isn't on the display until the player has the gun back")
				p.loadout.equip(1)
				machine.use()
				check(p.weapon().id == other and p.guns[1].level == i, "the player can't have the gun back early")
				await frames(270)
				check(not machine.press.offering, "the gun isn't done yet")
				await frames(40)
				machine.use()
				check(p.weapon().level == i + 1 and p.weapon().ammo == p.weapon().stats.mag and not p.weapon().has("away"), "after 5 seconds the player takes the gun back, better")
				check(a.hud.carried().map(func(c): return c[1]) == [p.guns[0].stats.name], "and the gun is on the display again")
			machine.use()
			check(p.weapon().level == 2 and machine.press.at < 0, "Pack-a-Punch works exactly twice")
			p.guns.assign([a.Guns.make("rifle")])
			p.loadout.equip(0)
			machine.use()
			check(not p.gun.visible, "with one gun your hands are empty")
			Input.action_press("shoot")
			await frames(20)
			Input.action_release("shoot")
			check(p.guns[0].ammo == 30, "and you can't shoot")
			p.loadout.take("smg")
			check(p.guns.size() == 2 and p.gun.visible, "but you can take another")
			machine.free()
			check(p.guns[0].level == 1 and not p.guns[0].has("away") and p.gun.visible, "if the player leaves without the gun, the gun comes along")
			# The soda machine: the player looks at one of four sodas, and drinks the soda.
			var sodas = stands.soda[0]
			p.perks.clear()
			p.position = sodas.global_position + sodas.global_basis.z * 1.7
			p.camera.rotation.x = 0.0
			var seen := []
			for turn: float in [0.4, 0.13, -0.13, -0.4]:
				p.rotation.y = sodas.global_rotation.y + turn
				await frames(2)
				seen.append(sodas.item)
			check(seen == ["skull", "hands", "feet", "grip"] and a.shop == sodas, "the machine has four sodas, and the player looks at a soda to choose the soda %s" % [seen])
			p.rotation.y = sodas.global_rotation.y + 0.4
			await frames(2)
			a.cash = 2499
			sodas.use()
			check(a.cash == 2499 and p.kit.how == "", "too dear")
			a.cash = 6000
			var shelf: Vector3 = sodas.cans[0].global_position
			sodas.use()
			check(a.cash == 3500 and p.hands_full() and p.perks.is_empty(), "the player pays, and drinks the soda before the soda does anything")
			await frames(12)
			check(p.kit.prop.global_position.distance_to(shelf) < 0.02 and not sodas.cans[0].visible and sodas.cans[1].visible, "the can the hand reaches for is the can on the shelf, and there is no second one (%.2f m off)" % p.kit.prop.global_position.distance_to(shelf))
			await frames(30)
			check(p.grabbing[1].global_position.distance_to(p.kit.prop.global_position) < 0.2 or p.grabbing[0].global_position.distance_to(p.kit.prop.global_position) < 0.2, "and a hand pulls the can out")
			while p.kit.t < 2.24: # the can has given way twice
				await frames(1)
			var can: MeshInstance3D = p.kit.prop
			var ends: Vector3 = can.basis.orthonormalized() * Vector3(0, a.Shop.Soda.long(p.kit.t) / 2 + 0.017, 0)
			check(can.mesh.get_aabb().size.y < 0.075 and p.grabbing.all(func(h): return h.get_node("busy").visible and minf(h.position.distance_to(can.position + ends), h.position.distance_to(can.position - ends)) < 0.02), "both palms press the can together from the two ends (%.0f mm long)" % (can.mesh.get_aabb().size.y * 1000))
			await frames(56)
			check(p.perks == ["skull"] and p.max_health == 175 and p.health == 175 and not p.hands_full() and p.grabbing.is_empty(), "three gulps later the soda works, and the player's hands are free")
			var flat_cans := func() -> Array: return get_nodes_in_group("gibs").filter(func(b): return b is RigidBody3D and a.Shop.Soda.made.values().has(b.get_child(1).mesh))
			await frames(120)
			var litter: Array = flat_cans.call()
			check(litter.size() == 1 and litter[0].position.y - p.position.y < 0.2 and litter[0].linear_velocity.length() < 1 and litter[0].get_child(1).mesh == a.Shop.Soda.look("skull", 3), "and the flat can lies on the floor %s" % [litter.map(func(b): return [b.position, b.linear_velocity.length()])])
			await frames(60 * 9)
			check(flat_cans.call().is_empty(), "until the can is cleared away like other litter")
			sodas.use()
			check(a.cash == 3500, "one of each is enough")
			p.rotation.y = sodas.global_rotation.y - 0.4
			await frames(2)
			sodas.use()
			await frames(20)
			p.kit.cancel()
			check(p.perks == ["skull", "grip"] and a.cash == 500, "whatever stops you, you get what you paid for")
			p.kit.drink("feet")
			while p.kit.t < 2.05:
				await frames(1)
			p.loadout.fill(p.weapon())
			var rounds: int = p.weapon().ammo
			Input.action_press("shoot")
			await frames(2)
			check(p.kit.how == "" and "feet" in p.perks and flat_cans.call().size() == 1, "a shot cuts the toss short: the can flies as crushed as the can is by then, and the drink still counts")
			await frames(45)
			Input.action_release("shoot")
			check(p.weapon().ammo < rounds, "and the shot comes as soon as the gun is up")
			p.perks.clear()
			p.max_health = 100
			p.health = 100
			await frames(2)
			check(not sodas.cans[3].visible and sodas.blocked() == "That can is gone", "a can once taken never comes back into the machine")
			stands.redeal[0].use()
			check(a.yard.deals == 1, "nothing to dig for once you've chosen")
	p.perks.clear()
	a.wave = 3
	a.yard.open_market()
	var first: Array = a.yard.coffins.map(func(c): return c.item)
	a.cash = 1000
	for s in get_nodes_in_group("shops"):
		if s.kind == "redeal" and s.get_parent() == a.level and a.yard.deals == 1:
			s.use()
	check(a.yard.deals == 2 and a.cash == 750 and a.yard.coffins.map(func(c): return c.item) != first, "digging again brings other coffins")
	var rng := RandomNumberGenerator.new()
	var lean := 0
	for i in 400:
		rng.seed = i
		lean += a.Perks.deal(["kin", "steady"], 3, rng).count("words")
	var even := 0
	for i in 400:
		rng.seed = i
		even += a.Perks.deal(["skull", "hands"], 3, rng).count("words")
	check(lean > even * 1.4, "what you've started on turns up more often (%d to %d of 400)" % [lean, even])
	check(a.Perks.deal(a.Perks.ALL.keys(), 3, rng).is_empty(), "nothing is left once the player has every upgrade")
	p.max_health = 100
	p.health = 100
	p.guns.assign([a.Guns.make("pistol"), a.Guns.make("tesla")])
	p.loadout.equip(1)
	a.level.free()
	strip(a)
	a.level = a.build_floor(1)
	a.use_map(1)
	a.wave = 1
	a.next = null

	# Fire out of the grates
	clear(a)
	p.position = Vector3(18, 0, 3)
	p.health = 100
	var vents = a.Vents.new()
	vents.arena = a
	vents.add(Vector3(18, 0, 3))
	vents.add(Vector3(18, 0, 12))
	a.level.add_child(vents)
	vents.due.assign([0.05, 99.0])
	p.safe = 0
	await frames(50)
	check(p.health == 100 and 0 in vents.going, "a grate warns the player before the grate blows")
	await frames(60)
	check(p.health < 100, "and burns you if you stay (%d)" % p.health)
	p.position = Vector3(20.5, 0, 3)
	p.health = 100
	await frames(30)
	check(p.health == 100, "but not from beside the grate")
	var burned = dummy(a, Vector3(18, 0, 12))
	vents.due[1] = 0.05
	await frames(110)
	check(burned.health < 100000, "zombies burn too (%d)" % (100000 - burned.health))
	await frames(130)
	check(vents.going.is_empty() and vents.fires.is_empty(), "then the fire is over, and cleaned up")
	vents.free()

	await parasite(a, p)
	await brute(a, p)
	await rites(a, p)
	await arrows(a, p)

	# Spitters show what the spitters are doing
	clear(a)
	p.position = Vector3(18, 0, 3)
	p.health = 100
	for arm: int in [-1, 1]:
		clear(a) # or the first spitter spits again in the middle of the second round
		var spitter = dummy(a, Vector3(18, 0, 11), "spitter")
		spitter.sees = true
		spitter.casting = 0.0
		spitter.throwing = arm
		var orbs := func() -> Array: return a.game.get_children().filter(func(n): return n.get_script() == a.Orb)
		await frames(40)
		check(orbs.call().is_empty() and spitter.casting > 0, "a spitter takes a while to %s" % ("throw" if arm >= 0 else "spit"))
		check(arm < 0 or is_instance_valid(spitter.lump), "with something in the spitter's hand" if arm >= 0 else "with the spitter's belly full")
		await frames(14)
		check(orbs.call().size() == 1 and orbs.call()[0].flesh == (arm >= 0), "and then out comes the orb")
		for i in 60 * 3:
			await physics_frame
			p.safe = 0
			if orbs.call().is_empty():
				break
		check(p.health < 100, "the orb reaches a player who stands still (%d health)" % p.health)
		p.health = 100
		spitter.casting = 0.2
		spitter.throwing = arm
		spitter.hurt(5)
		await frames(60)
		check(orbs.call().is_empty() and spitter.pieces[0].mesh.scale.is_equal_approx(Vector3.ONE), "a hit spoils the throw (%d in the air, belly %s, casting %.2f)" % [orbs.call().size(), spitter.pieces[0].mesh.scale, spitter.casting])
		# Blood that lands (clots.gd). Without a graphics chip the blocks are only counted
	var clots = a.clots
	a.go_to_floor(3) # a rig, with ramps and railings
	await frames(3)
	var rows := range(clots.boxes.size() / 16).map(func(i: int) -> PackedFloat32Array: return clots.boxes.slice(i * 16, i * 16 + 16))
	check([0.0, 1.0, 2.0].all(func(kind: float) -> bool: return rows.any(func(r) -> bool: return r[3] == kind)) and rows.size() < clots.BOXES, "the chip knows floor, gratings and railings (%d boxes)" % rows.size())
	var ramps := rows.filter(func(r) -> bool: return r[3] == 1.0 and absf(r[9]) < 0.99)
	check(ramps.size() > 0 and ramps.all(func(r) -> bool: return r[9] > 0.8 and r[11] < 0.1 and maxf(r[7], r[15]) > 3.2 and maxf(r[7], r[15]) < 3.6), "and ramps as slanting planks (%d)" % ramps.size())
	a.spray(p.position + Vector3.UP, Vector3.FORWARD, 2.0)
	await frames(2)
	check(clots.next > 200 and clots.used == clots.next and clots.waiting.is_empty() and clots.visible, "a spray leaves hundreds of blocks (%d)" % clots.next)
	var ruined = zombie_at(a, "walker", p.position + Vector3(0, 0, -3))
	for k in clots.SPRAYS + 9:
		clots.pour(p.position + Vector3.UP, Vector3.UP, 10, 0.5)
	await frames(1)
	check(clots.waiting.size() == 9, "too many sprays at once wait for the next frame (%d)" % clots.waiting.size())
	await frames(25)
	check(clots.worn.any(func(w) -> bool: return w and w[0] == ruined) and clots.bodies(Vector3.ZERO).size() == clots.WORN * 16, "an enemy nearby gets bloody")
	ruined.free()
	await frames(25)
	check(not clots.worn.any(func(w) -> bool: return w != null), "and an enemy who is gone takes the blood along")
	a.go_to_floor(1)
	await frames(3)
	var crate: Vector2i = a.map.find_key("c") if a.map.find_key("c") != null else Vector2i.MAX
	var whole: int = clots.boxes.size()
	check(clots.next == 0 and clots.used == 0 and whole > 0, "another floor is clean")
	if crate != Vector2i.MAX:
		a.smash(crate, Vector3.FORWARD)
		await frames(int(clots.LOOKS * 60) + 5)
		check(clots.boxes.size() == whole - 16, "and the blood on a broken crate has nothing left to lie on (%d boxes, %d before)" % [clots.boxes.size() / 16, whole / 16])
	clear(a)
	a.free()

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
	check(p.weapon().fit == "dragon" and p.weapon().level == 1 and p.weapon().stats.pellets == 14 and p.weapon().extras.size() == 1, "Pack-a-Punch leaves the attachment and the parts on")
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
			check(level == 2 or a.Guns.upgrade(id, level)[1] != "", "Pack-a-Punch says what the upgrade does to %s %s" % [a.Guns.make(id, level).stats.name, a.Guns.upgrade(id, level) if level < 2 else ""])
	for line in say:
		if a.hud.plain.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > a.hud.BESIDE:
			long.append(line)
	check(long.is_empty(), "every line fits beside the menu %s" % [long])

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
	check(row.all(func(e): return e.health <= 0), "Next of Kin: one headshot goes down the row")
	check(p.weapon().ammo == p.weapon().stats.mag, "Steady Hands: and costs nothing, with some luck")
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
	var booted = dummy(a, Vector3(18, 0, 4.2))
	p.rotation.y = PI
	p.dash = 1.0
	p.velocity = Vector3.BACK * 7
	p.move_and_slide()
	p.wade()
	check(booted.thrown, "Steel Toes: running into a zombie sends the zombie flying")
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
	check(a.cash == 150, "Grave Goods: half as much money again")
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
	check(p.weapon().level == 1, "console Pack-a-Punches")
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

# At every edge of real floors the player's free hand finds the parapet or the railing, but never the invisible fence above the parapet or railing.
# --- What the gunsmith fits ---

# With this gun in your hands and nobody there, looking ahead over an empty roof.
func with(a, p, fit: String, level := 0) -> void:
	clear(a)
	for e in get_nodes_in_group("bodies"):
		e.free()
	Input.action_release("shoot")
	Input.action_release("aim")
	p.guns.assign([a.Guns.make(a.Guns.FITS[fit].gun, level, fit)])
	p.loadout.equip(0)
	p.drawn = 9.0
	p.cooldown = 0
	p.position = Vector3(18, 0, 3)
	p.velocity = Vector3.ZERO
	p.rotation.y = PI
	p.camera.rotation = Vector3.ZERO
	p.health = p.max_health
	p.stamina = 1.0
	await frames(3)

func attachments(a, p) -> void:
	for id: String in a.Guns.ALL:
		check(a.Guns.FITS.values().any(func(f): return f.gun == id) or id not in ["pistol", "sawed_off", "revolver"], "there's something for the %s" % id)
	for fit: String in a.Guns.FITS: # every attachment on every gun the attachment is for, at every level
		for level in 3:
			var g: Dictionary = a.Guns.make(a.Guns.FITS[fit].gun, level, fit)
			var model: Node3D = a.Guns.model(g.id, level, true, fit)
			check(model.get_child_count() > 2 and g.stats.damage > 0, "%s goes on the %s" % [fit, g.stats.name])
			model.free()
			for line in a.Guns.about(g.id, level, fit):
				var wide: float = a.hud.plain.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
				if wide > a.hud.BESIDE:
					check(false, "'%s' fits beside the menu (%d)" % [line, wide])

	# The switch
	await with(a, p, "switch")
	var before: int = p.weapon().ammo
	Input.action_press("shoot")
	await frames(60)
	Input.action_release("shoot")
	check(before - p.weapon().ammo >= 8, "the switch makes a pistol fire for as long as the player holds the trigger (%d in a second)" % (before - p.weapon().ammo))

	# The bell
	await with(a, p, "bell")
	var near_one = dummy(a, Vector3(18, 0, 9))
	near_one.speed = 2.0
	near_one.attack = 0.0
	await frames(30)
	p.weapon().ammo = 2
	p.shots.shoot(p.weapon())
	await frames(3)
	check(near_one.harks <= 0, "the bell waits for the last round")
	p.shots.shoot(p.weapon())
	await frames(25)
	var stood: Vector3 = near_one.position
	await frames(60)
	check(near_one.harks > 0 and near_one.position.distance_to(stood) < 0.1, "and then the bell stops the zombies on the spot (%.2f m)" % near_one.position.distance_to(stood))
	await frames(150)
	check(near_one.harks <= 0 and near_one.position.distance_to(stood) > 0.3, "for a while")

	# Fanning the hammer
	await with(a, p, "fanning")
	p.weapon().ammo = 6
	Input.action_press("shoot")
	await frames(40)
	Input.action_release("shoot")
	check(p.weapon().ammo <= 1, "you empty a revolver in no time from the hip (%d left)" % p.weapon().ammo)
	check(p.smith.busy(), "with your left hand on the hammer")
	await with(a, p, "fanning")
	Input.action_press("aim")
	await frames(30)
	Input.action_press("shoot")
	await frames(40)
	Input.action_release("shoot")
	Input.action_release("aim")
	check(p.weapon().ammo == 5 and p.shots.scatter(p.weapon().stats) < 0.001, "but down the sights the gun fires one careful shot (%d left)" % p.weapon().ammo)

	# The devil's chamber
	await with(a, p, "cursed")
	check(p.weapon().black in range(1, 7), "one round in the drum is cursed (%d)" % p.weapon().black)
	p.weapon().black = 5
	var hurts := []
	for k in 3:
		clear(a)
		var there = dummy(a, Vector3(18, 0, 8))
		await frames(2)
		aim(p, there.pieces[0].mesh.global_position)
		p.shots.shoot(p.weapon())
		hurts.append(100000 - there.health)
	check(hurts[1] > hurts[0] * 5 and hurts[2] < hurts[0] * 2, "and hits six times as hard, once %s" % [hurts])
	p.weapon().ammo = 0
	await frames(60 * 3)
	check(p.weapon().ammo == 6 and p.weapon().black > 0, "the next drum has another (%d)" % p.weapon().black)

	# Taped magazines
	await with(a, p, "tape")
	var took := []
	for k in 3:
		p.weapon().ammo = 0
		await frames(2)
		took.append(p.reload_time)
		await frames(int(p.reload_time * 60) + 4)
	check(took[0] < 0.9 and took[1] > 1.7 and took[2] < 0.9 and p.weapon().ammo == p.weapon().stats.mag, "with two magazines taped together, every other reload is a flick %s" % [took])

	# The pillow
	await with(a, p, "pillow")
	var hunter = dummy(a, Vector3(18, 0, 10))
	hunter.speed = 2.0
	hunter.attack = 0.0
	await frames(60)
	var came: float = 10.0 - hunter.position.z
	aim(p, hunter.pieces[0].mesh.global_position)
	p.shots.shoot(p.weapon())
	check(came > 0.8 and hunter.lost > 2, "a zombie hit through the pillow loses the player")
	var most := 0.0
	for k in 120:
		await physics_frame
		most = maxf(most, absf(angle_difference(hunter.rotation.y, atan2(hunter.position.x - p.position.x, hunter.position.z - p.position.z))))
	check(most > 0.3 or hunter.position.distance_to(p.position) > 7, "and goes off somewhere else (turned %.1f)" % most)
	await frames(60)
	check(hunter.lost <= 0, "but not for good")

	# The spike
	await with(a, p, "bayonet")
	var first = dummy(a, Vector3(18, 0, 5.8))
	var second = dummy(a, Vector3(18.1, 0, 6.3))
	var beside = dummy(a, Vector3(20, 0, 5))
	await frames(2)
	p.blows.melee()
	await frames(14)
	check(100000 - first.health >= 200 and 100000 - second.health >= 200 and beside.health == 100000, "the spike goes through two, further than a butt reaches (%d, %d)" % [100000 - first.health, 100000 - second.health])
	check(p.weapon().bloody > 0, "and is bloody")
	await with(a, p, "bayonet")
	var in_the_way = dummy(a, Vector3(18, 0, 9))
	Input.action_press("forward")
	Input.action_press("sprint")
	await frames(60)
	Input.action_release("forward")
	Input.action_release("sprint")
	check(in_the_way.health <= 100000 - 200, "the player can run zombies through (%d)" % (100000 - in_the_way.health))

	# The urn
	await with(a, p, "urn")
	p.smith.use(p.weapon())
	await frames(3)
	check(get_nodes_in_group("lobs").is_empty(), "an empty urn goes nowhere")
	for k in 8:
		var one = dummy(a, Vector3(18 + k * 0.4, 0, 9))
		one.hurt(1000000)
	check(p.weapon().ash == 8 and p.smith.gauge()[1] == 1, "eight dead fill the urn")
	clear(a)
	await frames(40)
	var around := range(3).map(func(k): return dummy(a, Vector3(17 + k, 0, 15)))
	aim(p, Vector3(18, 0.8, 15))
	Input.action_press("gadget")
	await frames(2)
	Input.action_release("gadget")
	check(get_nodes_in_group("lobs").size() == 1 and p.weapon().ash == 0, "G fires the urn")
	await frames(60)
	check(around.all(func(e): return e.health < 100000 - 350), "and the urn breaks among the zombies %s" % [around.map(func(e): return 100000 - e.health)])
	check(around.any(func(e): return e.lost > 0 or e.parts), "and the zombies can't see")

	await fire_and_ropes(a, p)

func fire_and_ropes(a, p) -> void:
	# Fire
	await with(a, p, "dragon")
	var burnt = dummy(a, Vector3(18, 0, 7))
	var away = dummy(a, Vector3(26, 0, 12))
	await frames(2)
	aim(p, burnt.pieces[0].mesh.global_position)
	p.shots.shoot(p.weapon())
	await frames(2)
	var at_once: int = 100000 - burnt.health
	await frames(200)
	check(at_once == 100000 or at_once > 0 and 100000 - burnt.health > at_once + 100, "dragon's breath burns on (%d, then %d)" % [at_once, 100000 - burnt.health])
	burnt = dummy(a, Vector3(18, 0, 8)) # a whole one
	var next_to = dummy(a, Vector3(18.8, 0, 8.2))
	p.smith.light(burnt, 5.0, 20)
	await frames(300)
	check(next_to.health < 100000 and away.health == 100000, "and the fire catches on a zombie beside the burning zombie")
	await frames(60 * 10)
	check(p.smith.fires.is_empty(), "until the fire is out")
	await with(a, p, "dragon")
	for k in 5: # weak zombies, to see the zombies die of the fire
		var weak = dummy(a, Vector3(16 + k * 0.9, 0, 7))
		weak.health = 60
		p.smith.light(weak, 4.0, 20)
	await frames(200)
	check(get_nodes_in_group("enemies").is_empty(), "the zombies die of the fire")
	clear(a)
	for kind: String in ["leech", "crow", "floater", "gargoyle", "brute", "hurler"]: # everybody burns
		var any = dummy(a, Vector3(18, 0, 8), kind)
		p.smith.light(any, 1.5, 20)
		await frames(130)
		check(not is_instance_valid(any) or any.health < 100000 or any.get("crust") != null, "a %s burns too" % kind)
		clear(a)
	await with(a, p, "pyre")
	var lit = dummy(a, Vector3(18, 0, 9))
	await frames(2)
	aim(p, lit.pieces[0].mesh.global_position)
	p.draw = 1.0
	p.shots.shoot(p.weapon())
	await frames(20)
	check(p.smith.fires.size() > 0, "burning arrows set zombies on fire")
	await with(a, p, "pyre")
	p.camera.rotation.x = -0.35
	p.draw = 1.0
	p.shots.shoot(p.weapon())
	await frames(20)
	var arrow = get_nodes_in_group("arrows")[-1]
	var walks_in = dummy(a, arrow.global_position * Vector3(1, 0, 1))
	await frames(20)
	check(p.smith.fires.any(func(f): return f[0] == walks_in), "and a burning arrow in the floor burns a zombie that walks into the fire")

	# Crow feathers
	for fit: String in ["feathers", "pyre"]:
		await with(a, p, fit)
		var heads := range(3).map(func(k): return dummy(a, Vector3(18 + [2.0, -1.0, 1.5][k], 0, 12 + k * 5)))
		await frames(2)
		aim(p, Vector3(18, 1.6, 13))
		p.draw = 1.0
		p.weapon().stats.pierce = 5
		p.shots.shoot(p.weapon())
		await frames(50)
		var got: int = heads.filter(func(e): return e.health < 100000).size()
		check(got >= 2 if fit == "feathers" else got <= 1, "%s: %d of three heads in the wrong place" % [fit, got])

	# Dynamite
	await with(a, p, "dynamite")
	var crowd := range(4).map(func(k): return dummy(a, Vector3(17 + k * 0.8, 0, 9)))
	await frames(2)
	aim(p, crowd[1].pieces[0].mesh.global_position)
	p.shots.shoot(p.weapon())
	await frames(20)
	check(p.smith.charges.size() == 1 and crowd[3].health == 100000, "the fuse on a bolt burns down")
	await frames(130)
	check(p.smith.charges.is_empty() and crowd.all(func(e): return e.health < 100000 - 150), "and then the bolt takes every zombie around along %s" % [crowd.map(func(e): return 100000 - e.health)])

	# The winch
	await with(a, p, "winch")
	var far_one = dummy(a, Vector3(18, 0, 15))
	await frames(2)
	aim(p, far_one.pieces[0].mesh.global_position)
	Input.action_press("shoot")
	await frames(90)
	Input.action_release("shoot")
	check(far_one.position.distance_to(p.position) < 4, "the winch pulls zombies to the player (%.1f m)" % far_one.position.distance_to(p.position))
	check(p.smith.rope == null, "and lets go")
	await with(a, p, "winch")
	a.box(a.level, Vector3(18, 2, 19), Vector3(6, 4, 0.5), a.stone)
	await frames(2)
	aim(p, Vector3(18, 2, 19))
	var began: float = p.position.z
	Input.action_press("shoot")
	await frames(80)
	Input.action_release("shoot")
	check(p.position.z > began + 11, "and you to a wall (%.1f m)" % (p.position.z - began))
	await frames(40)
	check(p.is_on_floor() and p.smith.haul == Vector3.ZERO, "where you're on your feet again")
	await with(a, p, "winch")
	aim(p, Vector3(18, 2, 19))
	Input.action_press("shoot")
	await frames(24)
	var pulled: bool = p.smith.haul != Vector3.ZERO
	p.fall.knock_down(Vector3.RIGHT)
	await frames(20)
	var down_at: float = p.position.z
	await frames(40)
	check(pulled and absf(p.position.z - down_at) < 2.5, "the winch lets go when the player is knocked down (%.1f m)" % (p.position.z - down_at))
	Input.action_release("shoot")
	p.fall.helped_up()
	for k in 60 * 12: # until you're on your feet
		await physics_frame
		if p.fall.how == "":
			break
	await with(a, p, "winch")
	aim(p, Vector3(18, 2, 19))
	await click()
	await frames(30)
	check(p.smith.rope == null and p.position.z < 4, "a click only shoots")

	await current_and_saws(a, p)

func current_and_saws(a, p) -> void:
	# The battery
	await with(a, p, "battery")
	var wired := range(2).map(func(k): return dummy(a, Vector3(17 + k * 3, 0, 9)))
	var free_one = dummy(a, Vector3(18.5, 0, 9.5))
	await frames(2)
	aim(p, wired[0].pieces[0].mesh.global_position)
	p.shots.shoot(p.weapon())
	await frames(40)
	var alone: int = wired[0].health
	await frames(30)
	check(wired[0].health == alone, "one live nail does nothing")
	aim(p, wired[1].pieces[0].mesh.global_position)
	p.shots.shoot(p.weapon())
	await frames(90)
	check(wired[0].health < alone - 60 and wired[1].health < 100000 - 100 and free_one.health == 100000, "but with two nailed zombies, current jumps between the two (%d and %d)" % [alone - wired[0].health, 100000 - wired[1].health])
	await frames(60 * 8)
	check(p.smith.live.is_empty(), "until the nails are dead")

	# The lid
	await with(a, p, "lid")
	p.safe = 0
	p.hurt(40, p.position - p.basis.z * 2)
	var ahead: int = p.max_health - p.health
	p.health = p.max_health
	p.safe = 0
	p.hurt(40, p.position + p.basis.z * 2)
	check(ahead < 16 and p.max_health - p.health == 40, "a coffin lid stops most of a blow from ahead (%d), and none from behind" % ahead)

	# The grinder
	await with(a, p, "grinder")
	var close_one = dummy(a, Vector3(18, 0, 4.7))
	var further = dummy(a, Vector3(18, 0, 7))
	p.camera.rotation.x = 1.4 # so no bullet hits the zombies
	Input.action_press("shoot")
	await frames(80)
	check(close_one.health < 100000 - 300 and further.health == 100000, "saw blades tear up who's close (%d)" % (100000 - close_one.health))
	var cut := func() -> bool: return range(2, 6).any(func(i: int) -> bool: return close_one.pieces[i].has("gone"))
	for i in 60 * 3: # the blades pick the part by chance
		if cut.call():
			break
		await physics_frame
	Input.action_release("shoot")
	check(cut.call(), "and take limbs off")
	await with(a, p, "harness")
	check(p.weapon().stats.walk > 0.8 and p.heft < 0.8, "the harness carries the minigun for you")

	await wonders(a, p)

func wonders(a, p) -> void:
	# The weather vane
	await with(a, p, "vane")
	var losses := []
	for k in 4:
		clear(a)
		var under = dummy(a, Vector3(18, 0, 10))
		await frames(2)
		aim(p, under.pieces[0].mesh.global_position)
		p.shots.shoot(p.weapon())
		await frames(20)
		losses.append(100000 - under.health)
	check(losses[3] > losses[0] * 2.5 and losses[2] == losses[0], "every fourth shot of the tesla comes out of the sky %s" % [losses])

	# The jar
	await with(a, p, "jar")
	var target = dummy(a, Vector3(18, 0, 10))
	await frames(2)
	aim(p, target.pieces[0].mesh.global_position)
	await click()
	await frames(10)
	var one: int = 100000 - target.health
	check(p.weapon().ammo == 9 and one > 200, "a click is one shot from the jar (%d, %d left)" % [one, p.weapon().ammo])
	await frames(50)
	Input.action_press("shoot")
	await frames(100)
	check(p.weapon().ammo == 9 and p.smith.jar == 4, "holding on fills the jar")
	Input.action_release("shoot")
	await frames(6)
	check(p.weapon().ammo == 5 and 100000 - target.health - one > one * 5, "and four go off as one (%d)" % (100000 - target.health - one))

	# The mill
	await with(a, p, "teeth")
	var floats := range(3).map(func(k): return dummy(a, Vector3(17 + k, 0, 9)))
	await frames(2)
	aim(p, Vector3(18, 1, 9))
	p.shots.shoot(p.weapon())
	await frames(100)
	check(p.caught.size() >= 2 and floats.all(func(e): return e.health < 100000 - 200), "what floats is ground up %s" % [floats.map(func(e): return 100000 - e.health)])
	p.caught.clear()
	clear(a)
	for e in get_nodes_in_group("bodies"):
		e.free()
	await frames(30)
	var bomb = a.carriers.lays("bomb", Transform3D(Basis(), Vector3(18, 0.4, 9)), Vector3.ZERO)
	await frames(20)
	aim(p, bomb.position)
	p.shots.shoot(p.weapon())
	await frames(40)
	check(p.caught == [bomb] and bomb.mood == "held", "the grinder grinds on a warhead as well (%s, %s)" % [bomb.mood, p.caught])
	await frames(80)
	check(not is_instance_valid(bomb) or bomb.mood == "up", "until that has had enough")
	if is_instance_valid(bomb):
		bomb.queue_free()
	p.caught.clear()

	# The gravestone
	await with(a, p, "stone")
	aim(p, Vector3(18, 1, 11))
	p.shots.shoot(p.weapon())
	await frames(40)
	check(p.smith.stone != null and p.smith.stone.position.distance_to(p.camera.global_position) < 4.5, "with nobody there, the gravity gun has a gravestone")
	var in_line := range(3).map(func(k): return dummy(a, Vector3(18, 0, 9 + k * 2)))
	await frames(2)
	var spent: int = p.weapon().ammo
	p.cooldown = 0
	p.shots.shoot(p.weapon())
	await frames(40)
	check(in_line.all(func(e): return e.health <= 100000 - 500) and p.weapon().ammo == spent, "which goes through all the zombies %s" % [in_line.map(func(e): return 100000 - e.health)])
	await frames(120)
	check(p.smith.stone == null and p.smith.flying.is_empty(), "and breaks")
	p.shots.shoot(p.weapon())
	await frames(10)
	p.guns.append(a.Guns.make("pistol"))
	p.loadout.equip(1)
	await frames(3)
	check(p.smith.stone == null, "the stone drops when the player takes another gun")

	# The scythe on a chain
	await with(a, p, "tether")
	var reached := range(3).map(func(k): return dummy(a, Vector3(17.6 + k * 0.5, 0, 8 + k * 2.5)))
	await frames(40)
	p.drawn = 9.0
	Input.action_press("aim")
	await frames(2)
	Input.action_release("aim")
	check(p.smith.sickle != null, "right click throws the scythe")
	var looks := []
	var mouse := func(by: Vector2) -> void:
		var e := InputEventMouseMotion.new()
		e.screen_relative = by
		p._unhandled_input(e)
	a.playing = true
	for side: int in [1, -1]: # all the way round, first slowly and then in one go
		for k in 30:
			mouse.call(Vector2(side * 40, side * 20))
		mouse.call(Vector2(side * 3000, side * 1500))
		looks.append([absf(angle_difference(p.rotation.y, PI)), absf(p.camera.rotation.x)])
	check(looks.all(func(l): return l[0] > 0.3 and l[0] < 0.75 and l[1] < 0.75), "and the player can't turn away from the scythe while the scythe is out there %s" % [looks])
	p.rotation.y = PI
	p.camera.rotation.x = 0
	Input.action_press("shoot")
	await frames(10)
	check(p.blows.slash > 1, "and the player can't cut with the scythe until the scythe is back")
	Input.action_release("shoot")
	await frames(110)
	check(p.smith.sickle == null and reached.all(func(e): return e.health < 100000 - 300), "the scythe cuts every zombie on the way and comes back %s" % [reached.map(func(e): return 100000 - e.health)])
	mouse.call(Vector2(700, 0))
	check(absf(angle_difference(p.rotation.y, PI)) > 0.8, "and then you turn as you like")

	# Incense
	await with(a, p, "censer")
	p.cooldown = 0
	p.shots.shoot(p.weapon())
	await frames(20)
	var coughs = dummy(a, Vector3(18, 0, 5.2))
	await frames(90)
	check(p.smith.clouds.size() == 1 and coughs.health < 100000 and coughs.lost > 0, "the smoke left behind chokes zombies (%d)" % (100000 - coughs.health))
	await frames(60 * 5)
	check(p.smith.clouds.is_empty(), "and blows away")

	# Snow
	await with(a, p, "snow")
	var cold_zombies := range(4).map(func(k): return dummy(a, Vector3(16.5 + k, 0, 7)))
	var too_far = dummy(a, Vector3(18, 0, 15))
	Input.action_press("shoot")
	await frames(100)
	Input.action_release("shoot")
	check(cold_zombies.all(func(e): return e.frozen > 0 or e.health < 99000) and too_far.cold <= 0, "a blizzard freezes everyone in front of you, close up %s" % [cold_zombies.map(func(e): return snappedf(e.frozen, 0.1))])

	# Ice
	await with(a, p, "ice")
	Input.action_press("shoot")
	for k in 60:
		aim(p, Vector3(18 + sin(k * 0.35) * 1.1, 0, 6.5 + k * 0.03))
		await physics_frame
	Input.action_release("shoot")
	check(p.smith.glazed.size() > 0, "the freeze ray leaves ice on the floor (%d)" % p.smith.glazed.size())
	var skater = dummy(a, Vector3(18, 0, 10.5))
	skater.speed = 3.0
	var fell := false
	for k in 150:
		await physics_frame
		fell = fell or not skater.parts.is_empty()
	check(fell and skater.health > 0, "and zombies slip on the ice")
	clear(a)
	await frames(60 * 15)
	check(p.smith.glazed.is_empty(), "until the ice melts")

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
			if a.map[cell] != ".":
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

# The hand or the shoulder is on a door before the door moves, whatever the player has in hand (threshold.gd).
class Late extends Node: # comes after all that is drawn, so the glove is where the player sees the glove
	signal drawn
	func _process(_delta: float) -> void:
		drawn.emit()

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

# Walkways a storey up and a storey down.
func rigs() -> void:
	var a: Node3D = await new_game()
	var bad := []
	var kinds := {}
	var decks := 0
	for tower in range(1, 121):
		for n: int in [3, 7, 9, 16]:
			a.tower_seed = tower * 977
			if a.Floors.shell(a.tower_seed, n) != "rig":
				continue
			var rig: Dictionary = a.Rig.of(a.tower_seed, n)
			var map: Dictionary = a.Floors.generate(a.tower_seed, n)
			kinds[rig.kind] = kinds.get(rig.kind, 0) + 1
			var high: Array = rig.decks.keys().filter(func(d): return d.y == 1)
			var low: Array = rig.decks.keys().filter(func(d): return d.y == -1)
			decks += high.size()
			var below: bool = rig.holes.size() > int(rig.kind in a.Rig.DERRICKS) # the derrick has a shaft alone
			var ok: bool = high.size() > 15 and rig.ramps.any(func(r): return r.level == 1) and (low.size() > 12 and rig.ramps.any(func(r): return r.level == 0) if below else low.is_empty())
			ok = ok and high.all(func(d): return map[Vector2i(d.x, d.z)] != "#" and not a.Floors.kept_clear(Vector2i(d.x, d.z), n))
			if not ok:
				bad.append([a.tower_seed, n, rig.kind, high.size(), low.size(), rig.ramps.size()])
	check(bad.is_empty() and kinds.size() == 3, "every rig has walkways above, and below in every shaft but the derrick's, and ramps to the walkways: %s, %d %s" % [kinds, decks, bad.slice(0, 4)])
	a.tower_seed = 2477
	a.go_to_floor(3)
	a.timer = INF
	a.alive = 100
	var p = a.player
	p.god = true
	await frames(60)
	var ground: float = a.floor_y(3)
	var r = a.rig
	check(r != null, "floor 3 is one")
	# Everywhere can be reached from everywhere, also from one storey to the other
	var at := func(d: Vector3i) -> Vector3: return a.cell_center(d.x, d.z) + Vector3.UP * (ground + d.y * r.HIGH + 0.05)
	var lost := []
	for d: Vector3i in r.rig.decks:
		if r.nav.is_point_disabled(r.ids[d]): # a valve stands there (valves.gd)
			continue
		var route: Array = a.path(at.call(d), stairs_foot(a, 3))
		if route.is_empty() or route[-1] != a.cell_of(stairs_foot(a, 3)):
			lost.append(d)
		route = a.path(stairs_foot(a, 3), at.call(d))
		if route.is_empty() or route[-1] != Vector2i(d.x, d.z):
			lost.append(d)
	check(lost.is_empty(), "there's a way to and from every walkway %s" % [lost.slice(0, 5)])
	# Zombies come up to you, and go down to you
	for level: int in [1, -1]:
		var ramp: Dictionary = r.rig.ramps.filter(func(x): return x.level == maxi(level, 0))[0]
		var goal: Vector3i = r.rig.decks.keys().filter(func(d): return d.y == level).reduce(func(b, d): return d if Vector2(d.x - ramp.top.x, d.z - ramp.top.y).length() < Vector2(b.x - ramp.top.x, b.z - ramp.top.y).length() else b)
		clear(a)
		a.alive = 100
		p.position = at.call(goal)
		p.velocity = Vector3.ZERO
		var from: Vector2i = ramp.top + ramp.way * 4 if level > 0 else ramp.top - ramp.way
		var z = dummy(a, a.cell_center(from.x, from.y) + Vector3.UP * (ground + 0.05))
		z.speed = 2.2
		z.ground = ground
		var near := 99.0
		for i in 60 * 14:
			await physics_frame
			near = minf(near, z.position.distance_to(p.position))
			if near < 1.8:
				break
		check(near < 1.8 and absf(p.position.y - ground - level * r.HIGH) < 0.2, "a zombie comes %s to you (%.1f m from you, at %.1f)" % ["up" if level > 0 else "down", near, z.position.y - ground])
	# Shots go through the grating
	clear(a)
	a.alive = 100
	var over: Vector3i = r.rig.decks.keys().filter(func(d): return d.y == 1 and r.plan[Vector2i(d.x, d.z)] == ".")[0]
	p.position = at.call(over)
	await frames(10)
	check(p.is_on_floor() and absf(p.position.y - ground - r.HIGH) < 0.1, "the player stands on the walkway")
	var below = dummy(a, a.cell_center(over.x, over.z) + Vector3.UP * ground)
	await frames(5)
	aim(p, below.pieces[0].mesh.global_position)
	p.shots.shoot(p.weapon())
	check(below.health < 100000, "and shoots a zombie under the walkway")
	# Nothing to fall through, nothing to trip over
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var stops := func(from: Vector3, to: Vector3, mask: int) -> bool: return not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask)).is_empty()
	clear(a)
	a.alive = 100
	p.position = stairs_foot(a, 3) + Vector3.UP * (ground + 0.05)
	await frames(3)
	var open := []
	for g: Array in r.rig.gates:
		var out := Vector3(g[1].x, 0, g[1].y) * 2
		var here: Vector3 = a.cell_center(g[0].x, g[0].y) + Vector3.UP * ground
		if not stops.call(here + Vector3.UP * 4, here + out + Vector3.UP * 4, a.FENCE) and not (Vector3i(g[0].x, 1, g[0].y) in r.rig.decks and Vector3i(g[0].x + g[1].x, 1, g[0].y + g[1].y) in r.rig.decks):
			open.append(g)
		if stops.call(here + Vector3.UP * 1.2, here + out + Vector3.UP * 1.2, a.FENCE | a.WORLD):
			open.append(["shut", g])
		if stops.call(here + Vector3.UP * 6.1, here + out + Vector3.UP * 6.1, a.FENCE):
			open.append(["too high", g])
	check(open.is_empty(), "the player can go down where a ramp starts, but not jump over the ramp %s" % [open])
	var curbs := []
	for d: Vector3i in r.rig.decks:
		for way: Vector3i in [Vector3i(1, 0, 0), Vector3i(0, 0, 1)]:
			if d.y == 1 and d + way in r.rig.decks and not r.nav.is_point_disabled(r.ids[d]) and not r.nav.is_point_disabled(r.ids[d + way]) and stops.call(at.call(d) + Vector3.UP * 0.25, at.call(d + way) + Vector3.UP * 0.25, a.FENCE | a.SOLID):
				curbs.append(d)
	check(curbs.is_empty(), "nothing in the way on a walkway %s" % [curbs])
	var shut := []
	var drops := 0
	for d: Vector3i in r.rig.decks:
		for way in a.Floors.WAYS:
			var land := Vector3i(d.x + way.x, 0, d.z + way.y)
			if d.y == 1 and land in r.ids and r.nav.are_points_connected(r.ids[d], r.ids[land], false):
				drops += 1
				if stops.call(at.call(d) + Vector3.UP * 0.8, at.call(land + Vector3i.UP) + Vector3.UP * 0.8, a.FENCE | a.SOLID):
					shut.append(d)
	check(drops > 0 and shut.is_empty(), "where the railing is missing you can jump down (%d) %s" % [drops, shut])
	p.position = at.call(over) + Vector3.UP * -40
	await frames(3)
	check(absf(p.position.y - ground) < 0.5, "nobody falls for ever")
	# From a walkway in a shaft
	var low: Vector3i = r.rig.decks.keys().filter(func(d): return d.y == -1)[0]
	p.position = at.call(low)
	p.velocity = Vector3.ZERO
	var back := []
	for i in 16:
		var dir := Vector3(sin(i * TAU / 16), 0.05, cos(i * TAU / 16)).normalized()
		var eye: Vector3 = p.position + Vector3.UP * p.EYES
		if a.ways.way_out(eye, dir).any(func(g: Vector3) -> bool: return Vector2(g.x - eye.x, g.z - eye.z).dot(Vector2(dir.x, dir.z)) < -0.1):
			back.append(i)
	check(back.is_empty(), "what you throw from down there goes where you look %s" % [back])
	var coffin = load("res://game/mech.gd").new()
	coffin.arena = a
	coffin.position = at.call(low)
	a.game.add_child(coffin)
	coffin.mood = "open"
	await frames(10)
	check(is_instance_valid(coffin) and not coffin.is_queued_for_deletion(), "the iron coffin waits for you down there")
	coffin.free()
	var host = dummy(a, at.call(low) + Vector3.UP * 0.05)
	host.ground = ground
	host.kind = "host"
	host.rising = 0.0
	a.hatch(host)
	var worm = get_nodes_in_group("enemies").filter(func(e): return e.kind == "leech")
	check(worm.size() == 1 and worm[0].ground < ground - 2, "a parasite stays down there too")
	# Big zombies go round where a ramp hangs too low over a walkway
	var squeezed := []
	for ramp: Dictionary in r.rig.ramps:
		if ramp.level == 0:
			var side := Vector2i(ramp.way.y, ramp.way.x)
			var ends: Array = [1, -1].map(func(k: int) -> Vector3i: return Vector3i(ramp.top.x + ramp.way.x + side.x * k, -1, ramp.top.y + ramp.way.y + side.y * k))
			if ends.all(func(d: Vector3i) -> bool: return d in r.ids):
				var short: Array = a.path(at.call(ends[0]), at.call(ends[1]))
				var long: Array = a.path(at.call(ends[0]), at.call(ends[1]), true)
				if short.size() != 3 or long.size() < 5 or long[-1] != Vector2i(ends[1].x, ends[1].z):
					squeezed.append([ramp, short.size(), long.size()])
	check(not r.low.is_empty() and squeezed.is_empty(), "big zombies go round where a ramp hangs too low %s" % [squeezed])
	# The bloated find you up there
	clear(a)
	a.alive = 100
	p.position = at.call(over)
	p.velocity = Vector3.ZERO
	p.god = false
	p.health = 100
	var bag = dummy(a, at.call(over) + Vector3(2.5, -1, 0), "floater")
	bag.ground = ground
	bag.speed = 1.3
	bag.air = 1.0
	for i in 60 * 14:
		await physics_frame
		p.position = at.call(over)
		if p.health < 100:
			break
	check(p.health < 100, "the bloated burst over you on a walkway too (%d health)" % p.health)
	p.god = true
	# One that waits overhead doesn't hang into yours
	var waits: Node3D = a.build_floor(7) if a.Floors.shell(a.tower_seed, 7) == "rig" else a.build_floor(3)
	var waiting_rig = waits.get_node("rig")
	check(not waiting_rig.under.visible and waiting_rig.under.process_mode == Node.PROCESS_MODE_DISABLED and r.under.visible, "one that waits overhead doesn't hang into yours")
	p.position = Vector3(p.position.x, waits.position.y + 0.1, p.position.z)
	await frames(2)
	check(waiting_rig.under.visible and waiting_rig.under.process_mode == Node.PROCESS_MODE_INHERIT, "but the underside is there for the player who is up first")
	waits.free()
	# Over the edge: zombies climb up from outside
	clear(a)
	a.alive = 0
	p.position = stairs_foot(a, 3) + Vector3.UP * (ground + 0.05)
	var climbed := []
	for i in 60:
		var edge: Variant = a.ways.way_over(p.position)
		if edge and climbed.size() < 6:
			var e = a.make_enemy("walker")
			e.position = edge[0]
			a.game.add_child(e)
			a.alive += 1
			e.lands_at = edge[0]
			e.vaults = edge[1]
			climbed.append(e)
	await frames(60 * 6)
	var stood: int = climbed.filter(func(e): return is_instance_valid(e) and e.rising <= 0 and absf(e.position.y - ground) < 0.6 and a.is_roof(e.position)).size()
	check(climbed.size() == 6 and stood >= 5, "zombies climb over the edge and get up (%d of 6)" % stood)
	# On a walkway the player isn't on the way up, however high the walkway is: the whole picture had the colours of the next floor there (the user)
	clear(a)
	a.alive = 0
	a.to_spawn = 0
	a.floor_cleared()
	for i in 300:
		if a.next:
			break
		await physics_frame
	p.position = at.call(over)
	a.city.look_about()
	check(a.next != null and p.position.y - ground > a.FLOOR_H * 0.45 and a.city.place.of[1] == 3 and not a.goes_up(), "on a walkway, with the next floor overhead, the player sees the colours of this floor")
	var well: Vector2 = a.stairwell(3).get_center()
	p.position = Vector3(well.x, ground + 3.0, well.y)
	a.city.look_about()
	check(a.city.place.of[1] == 4 and a.goes_up(), "and halfway up the stairs the colours of the next floor")
	p.position = at.call(over) + Vector3(3, 0, 0)
	a.reflections.left = 0.0
	a.reflections.to_take = 0
	a.reflections.step(0.1)
	check(((a.reflections.eye.position - p.position) * Vector3(1, 0, 1)).length() < 0.1 and absf(a.reflections.eye.position.y - ground - a.reflections.LOW) < 0.1 and a.reflections.eye.cull_mask & a.SEEN == 0, "what the puddles reflect is seen from where the player is, close to the floor, and without enemies")
	check(not a.reflections.eye.is_physics_interpolated(), "and the camera looks straight at each side, not on the way there from the side before") # a viewport glides unless told otherwise, and each puddle reflected another wall
	a.free()

# Space before a railing (hurdle.gd): over the railings of ramps and walkways from both sides, on several towers. Never into steel, never off the tower, and both hands
# keep what the hands held.
func railings() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = CapsuleShape3D.new()
	body.shape.radius = 0.36
	body.shape.height = 1.66
	var fits := func(at: Vector3, mask: int) -> bool:
		body.transform.origin = at + Vector3.UP * 0.95
		body.collision_mask = mask
		return space.intersect_shape(body, 1).is_empty()
	var stand := func(at: Vector3, way: Vector3) -> void:
		p.position = at
		p.velocity = Vector3.ZERO
		p.rotation.y = atan2(-way.x, -way.z)
		p.camera.rotation.x = 0.0
		p.edge.yours()
		a.alive = 100
	# Presses Space, and says how the player got over the railing, or nothing
	var space_bar := func(keys: Array = []) -> String:
		for key: String in keys:
			Input.action_press(key)
		Input.action_press("jump")
		await frames(2)
		var how: String = p.hurdle.how
		Input.action_release("jump")
		for i in 90:
			await physics_frame
			how = how if how else p.hurdle.how
			if how and not p.hurdle.how:
				for key: String in keys:
					Input.action_release(key)
			if i > 5 and p.is_on_floor() and not p.hurdle.how:
				break
		for key: String in keys:
			Input.action_release(key)
		await frames(3)
		for i in 60:
			if p.is_on_floor() or p.edge.how:
				break
			await physics_frame
		return how
	var did := {}
	var wrong := []
	var ways := {}
	for here: Array in [[93745, 6], [2477, 3], [905298, 16]]:
		a.tower_seed = here[0]
		a.go_to_floor(here[1])
		a.timer = INF
		p.god = true
		await frames(30)
		clear(a)
		var ground: float = a.floor_y(here[1])
		var n := 0
		for r: Dictionary in a.rig.rig.ramps:
			var way := Vector3(r.way.x, 0, r.way.y)
			var side := way.cross(Vector3.UP)
			var low: float = ground + (r.level - 1) * a.Rig.HIGH
			for s: float in [-1.0, 1.0]:
				for high: float in [0.1, 0.35, 0.6, 1.3, 2.2]: # of the ramp there
					for far: float in [0.5, 1.0, -0.5, -1.0]: # to the railing, from outside and from on the ramp
						n += 1
						if n % 8 > 3 and high > 1:
							continue
						var rail: Vector3 = a.cell_center(r.top.x, r.top.y) + way * (1 + (a.Rig.HIGH - high) * 2) + side * s * 0.96
						var from: Vector3 = rail + side * s * far + Vector3.UP * (low + 0.06 + (high if far < 0 else 0.0))
						if not fits.call(from, p.MEETS | a.AIR) or not a.ray(from + Vector3.UP * 0.2, from + Vector3.DOWN * 0.6, a.SOLID):
							continue
						stand.call(from, side * s * -signf(far) + way * ([0.0, 0.7, -0.7][n % 3] if high < 1 or far < 0 else 0.0))
						var how: String = await space_bar.call(["forward"] if n % 5 or absf(far) > 0.8 else [])
						var over: bool = (p.position - rail).dot(side * s) * signf(far) < 0
						var what := "%s %s" % ["from the floor" if far > 0 else "from the ramp", "low" if high < 1 else "high"]
						did[what] = did.get(what, Vector2i.ZERO) + Vector2i(int(how != ""), 1)
						if p.edge.how and not how: # a jump over the parapet, as ever
							p.edge.ends()
						if how and (not over or not fits.call(p.position, a.AIR) or not p.is_on_floor() or high > 1 and far > 0) or p.collision_mask != p.MEETS or p.holds.now() or not a.is_roof(p.position) or p.edge.how:
							wrong.append([here, r, s, high, far, how, over, p.position - Vector3.UP * ground])
							p.edge.ends()
		# Off a walkway, a storey down
		var jumps := 0
		var missed := 0
		for d: Vector3i in a.rig.rig.decks:
			for w: Vector2i in a.Floors.WAYS:
				var out := Vector3(w.x, 0, w.y)
				var from: Vector3 = a.cell_center(d.x, d.z) + out * 0.4 + Vector3.UP * (ground + d.y * a.Rig.HIGH + 0.06)
				if hash([d, w]) % 7 or not fits.call(from, p.MEETS | a.AIR) or not a.ray(from + Vector3.UP * 0.5, from + Vector3.UP * 0.5 + out * 0.8, a.RAILS):
					continue
				var lands: bool = d.y == 1 and a.map.get(Vector2i(d.x, d.z) + w, " ") == "." and fits.call(from + out * 1.14 + Vector3.DOWN * a.Rig.HIGH, a.AIR | p.MEETS) and fits.call(from + out * 1.1, a.AIR)
				stand.call(from, out)
				var how: String = await space_bar.call()
				jumps += int(how != "")
				missed += int(lands and how == "") # where a ramp leaves right beside the railing
				if how and absf(p.position.y - from.y) > 3.3 or p.collision_mask != p.MEETS or p.holds.now() or not a.is_roof(p.position) or p.edge.how or how and not fits.call(p.position, a.AIR):
					wrong.append([here, d, w, how, lands, p.position - Vector3.UP * ground])
					p.edge.ends()
		ways[here[0]] = jumps - missed * 5
		# And over the kerb of a shaft, onto the walkway below
		jumps = 0
		for d: Vector3i in a.rig.rig.decks:
			for w: Vector2i in a.Floors.WAYS:
				var c := Vector2i(d.x, d.z) - w
				var out := Vector3(w.x, 0, w.y)
				var from: Vector3 = a.cell_center(c.x, c.y) + out * 0.5 + Vector3.UP * (ground + 0.06)
				if d.y != -1 or a.map.get(c, " ") != "." or [c, w] in a.rig.rig.gates or hash([d, w]) % 5 or not fits.call(from, p.MEETS | a.AIR):
					continue
				stand.call(from, out)
				var how: String = await space_bar.call()
				jumps += int(how != "")
				if how and (absf(p.position.y - ground + a.Rig.HIGH) > 0.2 or not fits.call(p.position, a.AIR)) or p.collision_mask != p.MEETS or p.holds.now() or p.edge.how:
					wrong.append([here, "kerb", c, w, how, p.position - Vector3.UP * ground])
					p.edge.ends()
		if a.rig.rig.holes.size() > int(a.rig.rig.kind in a.Rig.DERRICKS):
			ways[-here[0]] = jumps
	check(did.size() == 4 and did["from the floor low"].x > did["from the floor low"].y * 0.7 and did["from the ramp low"].x > did["from the ramp low"].y * 0.6 and did["from the ramp high"].x > 0 and did["from the floor high"].x == 0, "Space takes the player over the low part of a ramp's railing from both sides, off the high part only downwards %s" % [did])
	check(wrong.is_empty(), "and never into steel, off the tower or halfway %s" % [wrong.slice(0, 4)])
	check(ways.values().all(func(k: int) -> bool: return k > 0), "over the railing of a walkway the player gets down to the floor, and over a kerb onto the walkway below %s" % [ways])
	# The hands, on one ramp with room on both sides
	a.tower_seed = 93745
	a.go_to_floor(6)
	a.timer = INF
	await frames(30)
	clear(a)
	var r: Dictionary = a.rig.rig.ramps.filter(func(x: Dictionary) -> bool: return x.level == 1)[0]
	var way := Vector3(r.way.x, 0, r.way.y)
	var out: Vector3 = Vector3.UP.cross(way) # from the floor onto the ramp
	var rail: Vector3 = a.cell_center(r.top.x, r.top.y) + way * 6.3 - out * 0.96 + Vector3.UP * a.floor_y(6)
	var before := func(guns: Array) -> void:
		p.guns.assign(guns)
		p.loadout.equip(0)
		stand.call(rail - out * 0.55 + Vector3.UP * 0.05, out)
		await frames(50)
	# One vault: how, how far the left hand moves on the railing, how low the boots pass over the railing, how near the player's eyes
	var over := func() -> Dictionary:
		var said := {how = "", slides = 0.0, low = 9.0, near = 9.0, most = 0.0}
		var h = p.hurdle
		var held := []
		Input.action_press("jump")
		for i in 70:
			await physics_frame
			if i == 2:
				Input.action_release("jump")
			said.most = maxf(said.most, p.position.y - a.floor_y(6))
			if not h.how:
				continue
			said.how = h.how
			p.limbs.show_at(p.position, 1.0) # as the next frame draws the player
			var hand: Node3D = p.limbs.palm if h.how == "vault" else p.hands[-1].get_node("right")
			if h.gripped and (h.pressed >= 1 or p.limbs.place.is_valid() and p.limbs.out >= 1):
				held.append(hand.global_position)
			for leg: Array in p.limbs.legs:
				var boot: Vector3 = leg[2].global_position
				said.near = minf(said.near, boot.distance_to(p.camera.global_position))
				if absf((boot - h.bar).dot(h.out)) < 0.12:
					said.low = minf(said.low, boot.y - h.bar.y - h.rises * (boot - h.bar).dot(h.right))
		for at: Vector3 in held:
			said.slides = maxf(said.slides, at.distance_to(held[0]))
		said.held = held.size()
		said.over = (p.position - rail).dot(out) > 0.3
		return said
	p.position = a.stairs_foot() # where the first thing to try puts the player (trials.gd)
	a.hud.console.run("go railing")
	await frames(30)
	var said: Dictionary = await over.call()
	check(said.how == "vault", "`go railing` puts the player where Space is enough %s" % [said])
	await before.call([a.Guns.make("rifle")])
	said = await over.call()
	check(said.how == "vault" and said.over and said.held > 12 and said.slides < 0.05, "the left glove takes the railing, and stays on one place %s" % [said])
	check(said.low > 0.05 and said.near > 0.4, "both boots go over the railing, and not past the player's eyes %s" % [said])
	check(p.hands[0].get_node("left").visible and not p.limbs.palm.visible and p.one.much == 0, "and then the hand is back on the gun")
	await before.call([a.Guns.make("pistol", 1)])
	said = await over.call()
	check(said.how == "hurdle" and said.over and said.held > 8 and said.slides < 0.06 and p.hands.size() == 2 and p.hands[1].visible, "with two pistols the left fist comes down on the railing, pistol and all %s" % [said])
	await before.call([a.Guns.make("rifle")])
	p.weapon().ammo = 3
	Input.action_press("reload")
	await frames(2)
	Input.action_release("reload")
	await frames(20)
	var loads: bool = p.reloading > 0
	said = await over.call()
	await frames(150)
	check(loads and said.how == "hurdle" and said.over and p.weapon().ammo > 20, "a reload goes on over the railing (%d) %s" % [p.weapon().ammo, said])
	await before.call([a.Guns.make("pistol")])
	load("res://game/club.gd").new(p, "arm0", 0, p.global_transform)
	await frames(20)
	var had: bool = p.holds.has("club")
	said = await over.call()
	check(had and said.how == "hurdle" and said.over and p.holds.has("club"), "and the player keeps what the left hand held %s" % [said])
	p.holds.drop("club")
	# Nobody stands in the way of the boots, and Space held down is one vault
	await before.call([a.Guns.make("pistol")])
	var e = dummy(a, rail + out * 0.9 + Vector3.UP * 0.4)
	e.health = 100
	Input.action_press("jump")
	await frames(20)
	check(e.reeling > 0 and e.health == 100, "the boots shove back the zombie behind the railing")
	clear(a)
	await frames(70)
	check((p.position - rail).dot(out) > 0.3 and (p.position - rail).dot(out) < 1.7 and p.is_on_floor(), "and with Space held down the player stays on the ramp")
	Input.action_release("jump")
	# No room behind the railing: a jump, as ever
	await before.call([a.Guns.make("pistol")])
	var block := StaticBody3D.new()
	block.add_child(CollisionShape3D.new())
	block.get_child(0).shape = BoxShape3D.new()
	block.get_child(0).shape.size = Vector3(1, 1, 1)
	block.position = rail + out * 0.8 + Vector3.UP
	a.game.add_child(block)
	await frames(2)
	said = await over.call()
	check(said.how == "" and said.most > 1.0 and not said.over, "with something behind the railing Space is a jump %s" % [said])
	block.free()
	# The stairs to the next floor have no railing, so a jump gets the player onto the side
	clear(a)
	a.alive = 0
	a.to_spawn = 0
	a.floor_cleared()
	for i in 900:
		await physics_frame
		if a.next and a.steps and a.steps[-1].visible:
			break
	await frames(10)
	var well: Rect2 = a.stairwell(6)
	var goes_up: int = a.stairs_of(6).up
	var on := []
	for high: float in [0.3, 0.8, 1.2]:
		for s: float in [-1.0, 1.0]:
			var z: float = (well.position.y if goes_up > 0 else well.end.y) + goes_up * well.size.y * high / a.FLOOR_H
			var from := Vector3(well.get_center().x + s * (well.size.x / 2 + 0.6), a.floor_y(6) + 0.05, z)
			if not fits.call(from, p.MEETS):
				continue
			stand.call(from, Vector3(-s, 0, 0))
			await space_bar.call(["forward"])
			on.append(well.has_point(Vector2(p.position.x, p.position.z)) and p.position.y > from.y + high * 0.6)
	check(on.size() > 2 and not false in on, "a jump gets the player onto the side of the stairs to the next floor %s" % [on])
	a.free()

# Nothing that flies goes through a walkway, a ramp or a railing. (Tower 905298, floor 16: the user stood in the drill's ring, and
# crows dived at the user through the walkway over the ring.)
func under_walkways() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var through := {} # who was doing what
	var was := {}
	var watch := func(who, at: Vector3, what: String) -> void:
		if was.has(who) and a.ray(was[who], at, a.GRATE | a.RAILS):
			through[what] = through.get(what, 0) + 1
		was[who] = at
	var stay := func(at: Vector3) -> void: # nothing ends, whatever happens
		p.position = at
		p.velocity = Vector3.ZERO
		p.rotation.y += 0.004
		a.alive = 100
		if a.goal:
			a.goal.shares.fill(0.0)
	var empty := func() -> void:
		for e in get_nodes_in_group("enemies"):
			e.free()
		p.leech = null
		a.alive = 100
		was.clear()
	for here: Array in [[905298, 16], [2477, 3]]:
		a.tower_seed = here[0]
		a.go_to_floor(here[1])
		a.timer = INF
		p.god = true
		await frames(30)
		var ground: float = a.floor_y(here[1])
		var decks: Dictionary = a.rig.rig.decks
		var under: Array = decks.keys().filter(func(d): return d.y == 1 and a.map[Vector2i(d.x, d.z)] == ".")
		var open: Array = a.map.keys().filter(func(c): return a.map[c] == "." and range(9).all(func(k): return Vector3i(c.x + k % 3 - 1, 1, c.y + k / 3 - 1) not in decks))
		var spots := {"under a walkway": under[under.size() / 3], "under another": under[under.size() * 2 / 3], "in the open": open[open.size() / 2], "on one": under[under.size() / 2]}
		for name: String in spots:
			var s: Variant = spots[name]
			spots[name] = (a.cell_center(s.x, s.y) if s is Vector2i else a.cell_center(s.x, s.z)) + Vector3.UP * (ground + (a.rig.HIGH + 0.05 if name == "on one" else 0.0))
		if a.goal:
			spots["in the drill's ring"] = a.goal.to_global(a.goal.spots[0]) + Vector3(2, 0, 0)
		for name: String in spots:
			empty.call()
			p.position = spots[name]
			await frames(2)
			for i in 6:
				a.spawn_enemy("crow")
			var did := {}
			var before := {}
			var birds := get_nodes_in_group("crows")
			for i in 60 * 24:
				await physics_frame
				stay.call(spots[name])
				if i % 60 == 0:
					a.flock.gap = minf(a.flock.gap, 0.3)
				for c in birds:
					if not is_instance_valid(c): # a burning grate killed the crow
						continue
					watch.call(c, c.middle(), "crow " + c.mood)
					if c.mood != before.get(c):
						did[c.mood] = did.get(c.mood, 0) + 1
					before[c] = c.mood
			check(did.get("claw", 0) > 0, "crows get at you %s, on floor %d %s" % [name, here[1], did])
		check(through.is_empty(), "and never through a walkway on floor %d %s" % [here[1], through])
		# One on the steel right over you
		empty.call()
		var at: Vector3 = spots["under a walkway"]
		p.position = at
		await frames(2)
		var bird := func() -> Node3D:
			a.spawn_enemy("crow")
			var c = get_nodes_in_group("crows")[-1]
			c.position = at + Vector3(0, 5.5, 0)
			return c if c.has_method("lands_over_you") and c.lands_over_you() else null
		var c = bird.call()
		for i in 90:
			await physics_frame
			stay.call(at)
			if c and c.perched and c.since > 0.3:
				break
		check(c and c.perched and absf(c.middle().y - ground - a.rig.HIGH) < 0.5 and Vector2(c.position.x - at.x, c.position.z - at.z).length() < 2.5, "one comes down on the walkway over your head")
		if c:
			await frames(20)
			aim(p, c.middle())
			p.shots.shoot(p.weapon())
			check(not is_instance_valid(c) or c.health <= 0, "where the player can shoot the crow through the grating")
			empty.call()
			c = bird.call()
			var saw := []
			for i in 60 * 9:
				await physics_frame
				stay.call(at)
				p.rotation.y -= 0.004
				if not is_instance_valid(c): # flown away
					saw.append("gone")
					break
				if c.mood not in saw:
					saw.append(c.mood)
			check(saw.size() > 1, "or the crow drops in from the side, or gives up %s" % [saw])
		# The others
		var tries := {floater = 3, gargoyle = 3, leech = 4, quad = 1, dart = 1, mech = 1}
		var near := 99.0 # the floaters
		for kind: String in tries:
			for name: String in ["under a walkway", "under another"]:
				empty.call()
				at = spots[name]
				p.position = at
				await frames(2)
				var things := []
				for k in tries[kind]:
					if kind in ["floater", "gargoyle"]:
						a.spawn_enemy(kind)
						things.append(get_nodes_in_group("enemies")[-1])
						if kind == "floater": # out of a grave below the steel
							things[-1].position = a.cell_center(under[k * 5].x, under[k * 5].z) + Vector3.UP * ground
							things[-1].rising = 0
						continue
					var e = a.Leech.new() if kind == "leech" else load("res://game/%s.gd" % kind).new()
					e.arena = a
					e.position = at + Vector3(k - 1.5, 0.3, 1) if kind == "leech" else p.camera.global_position - p.basis.z * 0.6
					if kind == "dart":
						e.velocity = -p.basis.z * 11 + Vector3.UP * 1.6
						dummy(a, at - p.basis.z)
					a.game.add_child(e)
					if kind == "mech":
						e.comes_down(e.lands_at(at - p.basis.z * 3))
					elif kind == "leech":
						e.rising = 0.0
						e.ground = ground
						a.alive += 1
					things.append(e)
				for i in 60 * (24 if kind in ["floater", "gargoyle"] else 8):
					await physics_frame
					stay.call(at + (Vector3(sin(i * 0.02) * 5, 0, 0) if kind == "quad" else Vector3.ZERO))
					for e in things:
						if not is_instance_valid(e) or e.is_queued_for_deletion():
							continue
						if kind == "leech" and i % 90 == 5 and e.health > 0 and not e.on and not e.in_hand:
							e.launch(Vector3.FORWARD.rotated(Vector3.UP, i + e.get_index()), 16)
						if kind == "floater":
							near = minf(near, Vector2(e.position.x - at.x, e.position.z - at.z).length())
						watch.call(e, e.belly() if kind == "floater" else e.chest() if kind == "gargoyle" else e.position + Vector3.UP * (0.2 if kind == "leech" else 0.0), "%s %s" % [kind, e.get("mood") if e.get("mood") else ""])
				for e in things:
					if is_instance_valid(e):
						e.free()
		check(near < 1.3, "the bloated get out from under the walkway and over the player's head (%.1f m)" % near)
		check(through.is_empty(), "nothing else that flies goes through one on floor %d either %s" % [here[1], through])
	# And the floor still ends, whatever sits up there.
	empty.call()
	a.tower_seed = no_derrick(a, 3)
	a.go_to_floor(3)
	await frames(30)
	var here: Vector3i = a.rig.rig.decks.keys().filter(func(d): return d.y == 1 and a.map[Vector2i(d.x, d.z)] == ".")[0]
	p.position = a.cell_center(here.x, here.z) + Vector3.UP * a.floor_y(3)
	for e in get_nodes_in_group("enemies"):
		e.free()
	a.alive = 0
	for i in 4:
		a.spawn_enemy("crow")
	a.to_spawn = 0
	a.rest.risen = true # what's left of the dead from before stays on the floor
	var shots := 0
	for i in 60 * 60:
		await physics_frame
		a.to_spawn = 0
		var left := get_nodes_in_group("crows")
		if a.is_cleared() or left.is_empty():
			break
		p.rotation.y += 0.01
		if i % 20 == 0:
			left.sort_custom(func(x, y): return x.position.distance_to(p.position) < y.position.distance_to(p.position))
			p.loadout.fill(p.weapon())
			aim(p, left[0].middle())
			p.shots.shoot(p.weapon())
			shots += 1
	await frames(120)
	check(get_nodes_in_group("crows").is_empty() and a.is_cleared(), "the player can shoot all the crows from under there, and the floor is over (%d shots)" % shots)
	a.free()

# Floors that want something else than everybody dead.
func goals() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	var found := {} # kind: [tower, floor]
	var share := 0
	var could := 0
	var in_a_row := 0
	var wrong := []
	for tower in range(1, 60):
		for n in range(1, 16):
			var kind: String = a.Goals.of(tower * 31, n)
			var derrick: bool = a.Floors.usual_plan(tower * 31, n) in a.Rig.DERRICKS
			if derrick != (kind == "blowout"):
				wrong.append([tower * 31, n, kind])
			could += int(n > 5 and n % 5 and not a.Floors.hoisted(tower * 31, n) and not derrick)
			if kind:
				share += int(n > 5 and not derrick and kind != "bridge")
				in_a_row += int(n > 5 and not derrick and kind != "bridge" and a.Goals.of(tower * 31, n - 1) != "")
				if not found.has(kind):
					found[kind] = [tower * 31, n]
	check(wrong.is_empty(), "every floor with a derrick has the job to blow up the rig, and no other floor has that job %s" % [wrong.slice(0, 4)])
	check(found.size() == 5 and share > could * 0.2 and share < could * 0.4 and in_a_row == 0 and a.Goals.of(31, 4) == "power" and range(1, 3).all(func(n: int) -> bool: return a.Goals.of(31, n) == "") and a.Goals.of(31, 5) == "", "about one floor in three wants something else, never two in a row %s (%d of %d)" % [found, share, could])
	for kind: String in found:
		a.tower_seed = found[kind][0]
		var n: int = found[kind][1]
		a.Floors.picked.clear()
		a.go_to_floor(n)
		await frames(60 * 4)
		var g = a.goal
		var ground: float = a.floor_y(n)
		if not g or g.kind != kind:
			check(false, "floor %d is one with a goal (%s)" % [n, kind])
			continue
		await frames(60 * 6)
		check(a.alive > 0 and a.next == null, "%s: the enemies come (%d)" % [kind, a.alive])
		a.slay_all()
		await frames(30)
		var more := false
		for k in 60 * 14:
			await physics_frame
			more = more or a.to_spawn + a.alive > 0
		check(a.next == null and more, "%s: killing all the enemies isn't enough" % kind)
		match kind:
			"power":
				check(a.shell.lamps.all(func(l): return l.light.light_energy == 0), "the floor is dark")
				check(g.spots.size() == 3 and g.spots.all(func(s): return a.path(a.stairs_foot(), g.to_global(s) + Vector3(0, 0.1, 0)).size() > 1), "three generators, and a way to each %s" % [g.spots])
				for i in 3:
					var there: Vector3 = g.to_global(g.spots[i])
					var side: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD].filter(func(w): return a.map.get(a.cell_of(there + w * 1.6), " ") == ".")[0]
					var beside := func() -> void:
						p.velocity = Vector3.ZERO
						p.position = there + side * 1.3 + Vector3.UP * 0.1
						p.rotation.y = atan2(side.x, side.z)
					beside.call()
					await frames(10)
					check(g.prompt() == "[F] PULL THE CORD" and g.at_cord() == i, "you're told what to do with one")
					check(g.next_place()[0].distance_to(there) < 3, "and which is the next")
					if i == 0: # tap F, and the generator needs a few pulls; leave the generator, and the pulls are lost
						await frames(60)
						check(g.shares[0] == 0, "the generator doesn't start alone")
						for k in 2:
							Input.action_press("use")
							await frames(3)
							Input.action_release("use")
							for f in 80:
								beside.call()
								await physics_frame
						check(absf(g.shares[0] - 2.0 / g.PULLS) < 0.02 and p.kit.how == "" and p.gun.visible, "one tap is one pull, and then you have your gun again (%.2f)" % g.shares[0])
						await frames(60 * 6)
						check(g.shares[0] < 2.0 / g.PULLS - 0.03, "the generator loses the pulls")
					Input.action_press("use")
					var pulls := 0
					for k in 60 * 12:
						beside.call()
						await physics_frame
						pulls = k
						if g.shares[i] >= 1:
							break
					Input.action_release("use")
					check(g.shares[i] >= 1 and pulls < 60 * 5, "hold F, and the player pulls until the generator runs (%.1f s)" % (pulls / 60.0))
					await frames(50)
					check(p.kit.how == "" and g.rigs[i].get_node("handle").visible, "and lets go of the cord")
					if i == 0:
						await frames(150)
						var lit: int = a.shell.lamps.filter(func(l): return l.light.light_energy > 0).size()
						check(lit > 0 and lit < a.shell.lamps.size(), "one generator lights a part of the floor (%d of %d)" % [lit, a.shell.lamps.size()])
			"blowout": # by hand in test_derrick.gd
				p.position = a.stairs_foot() - Vector3.UP * 1.5
				for i in 3:
					for k in g.Valves.NOTCHES:
						g.pull(i)
					await frames(60 * 8 if i < 2 else 60 * 10)
			"bridge": # by hand in test_bridge.gd
				p.position = a.stairs_foot() - Vector3.UP * 1.5
				g.bridge.begins()
				g.bridge.t = g.bridge.SLAMS - 0.1
				await frames(20)
				for i in 9:
					g.bridge.strain(i % 3, 0.34, g.bridge.look.pipe_at(i % 3))
				await frames(60 * 14)
			"drill":
				p.position = a.stairs_foot() - Vector3.UP * 1.5
				await frames(120)
				check(g.shares[0] == 0, "nothing happens while nobody is in the ring")
				for k in 60 * 50:
					p.position = g.to_global(g.spots[0]) + Vector3(1.6, 0.1, 0)
					p.velocity = Vector3.ZERO
					await physics_frame
					if g.done:
						break
			"marked":
				var together := 0
				for k in 60 * 150:
					await physics_frame
					together = maxi(together, g.marks.size())
					if k % 60 == 0:
						for e in get_nodes_in_group("enemies"):
							if e.tag in g.marks or randf() < 0.2:
								a.slay(e)
					if g.done:
						check(a.rush.tide >= 3 and together == 1 and g.clock > 30, "each marked zombie comes with a separate tide (%d tides, %d at once, %d s)" % [a.rush.tide, together, g.clock])
						break
		check(g.done, "%s: the goal can be done" % kind)
		var last := 0
		for k in 60 * 25:
			await physics_frame
			if is_instance_valid(a.rush.last_one) and a.rush.last_one.final and a.rush.last_one.health > 0:
				last += 1
				if last == 1:
					check(get_nodes_in_group("enemies").size() == 1, "%s: the rest die when the goal is done, and all the lost strength runs into the last zombie" % kind)
				if last == 120:
					a.slay(a.rush.last_one)
			if a.next:
				break
		check(last >= 120, "%s: the strengthened zombie is the last one" % kind)
		check(a.next != null and get_nodes_in_group("enemies").is_empty(), "%s: and when the last zombie is dead the stairs come" % kind)
	a.free()

# A floor with a job pays for as many enemies as the floor would have without the job, however long the player waits (issue 59).
func wages() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	for kind: String in ["power", "drill", "marked"]:
		var n := 0
		for tower in range(1, 200):
			for floor_number in range(4, 9):
				if not n and a.Goals.of(tower * 31, floor_number) == kind:
					a.tower_seed = tower * 31
					n = floor_number
		a.Floors.picked.clear()
		p.perks.clear()
		a.go_to_floor(n)
		p.position = a.stairs_foot() - Vector3.UP * 1.5
		var g = a.goal
		var usual: int = a.usual(n)
		var pays: int = g.purse
		var kills := 0
		var paid := 0
		var after := 0 # kills since the last one that paid
		var died := {}
		var extra := [a.hatch(dummy(a, p.position + Vector3(2, 0, 3), "host")), dummy(a, p.position + Vector3(-2, 0, 3))] # a parasite and a raised zombie
		extra[1].raised = true
		var first: int = a.score
		for e in extra:
			died[e.tag] = true
			a.slay(e)
		check(a.score > first and g.purse == pays, "%s: a parasite and a raised zombie pay, and take the pay of no other enemy" % kind)
		for k in 60 * 200:
			await physics_frame
			if k % 25 == 0:
				for e in get_nodes_in_group("enemies"):
					if e.tag not in died and e.tag not in g.marks and e.health > 0 and e.rising <= 0:
						died[e.tag] = true
						var had: int = a.score
						var left: int = g.purse
						a.slay(e)
						kills += 1
						paid += int(g.purse < left) # not what comes on top on any floor: a parasite and a raised zombie
						after = after + 1 if a.score == had else 0
						break
			if after > 25:
				break
		check(not g.done and a.next == null and after > 25 and absi(pays - usual) <= 6 and absi(paid - pays) <= 2 and g.purse == 0, "%s: %d enemies die while the player waits, and %d of the enemies pay, as on a floor without a job (%d)" % [kind, kills, paid, usual])
		var rich := [a.score, a.cash]
		var host = dummy(a, p.position + Vector3(0, 0, 3), "host")
		p.perks.append("evict")
		host.hurt(9999, true)
		var leech = a.hatch(dummy(a, p.position + Vector3(2, 0, 3), "host"))
		a.slay(leech)
		a.Deaths.goes_over(dummy(a, p.position + Vector3(-2, 0, 3)))
		await frames(3)
		check([a.score, a.cash] == rich and a.hud.dust_for < 1, "%s: nor does a head, a parasite or a shove over the edge, and the money turns to dust %s" % [kind, [a.score - rich[0], a.cash - rich[1]]])
		for k in 60 * 20:
			await physics_frame
			if get_nodes_in_group("enemies").size() >= 2:
				break
		check(get_nodes_in_group("enemies").size() >= 2, "%s: and enemies still come for the player" % kind)
		a.player.last.writes_down()
		check(a.player.last.owed[n].goal[2] == 0, "%s: a fall and the way back up don't fill the purse" % kind)
		a.player.last.owed.clear()
		if kind == "marked":
			for k in 60 * 60:
				await physics_frame
				if g.marks:
					break
			var marked = get_nodes_in_group("enemies").filter(func(e: Node3D) -> bool: return e.tag in g.marks)
			var had: int = a.score
			if marked:
				a.slay(marked[0])
			check(marked.size() == 1 and a.score > had, "the marked enemy always pays")
			a.rest.level = a.level
			a.rest.hole = p.position + Vector3(3, 0, 3)
			var heap = a.rest.out_of_nothing(15, 4)
			had = a.score
			a.slay(heap)
			check(a.score > had and g.purse == 0, "and so does the heap, which comes once on a floor")
	a.free()

# A generator that catches holds up every enemy nearby (shock.gd), each enemy in a different way, and lets go of all the enemies again.
func shocks() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	a.rest.met = true
	a.rest.rose = 99
	a.go_to_floor(4)
	await frames(60 * 3)
	var g = a.goal
	clear(a)
	a.timer = INF
	a.to_spawn = 0
	# The generator with the most room around, and every enemy at a place in sight of the generator.
	var free := func(i: int, far: float) -> Array:
		var from: Vector3 = g.to_global(g.spots[i]) + Vector3.UP * 1.4
		return a.map.keys().filter(func(c) -> bool:
			var at: Vector3 = a.cell_center(c.x, c.y) + Vector3.UP * a.floor_y(4)
			return a.map[c] == "." and a.cell_of(from) != c and at.distance_to(from) < far and a.ray(from, at + Vector3.UP * 1.1, a.WORLD).is_empty() and a.ray(from, at + Vector3.UP * 0.4, a.WORLD).is_empty()).map(func(c) -> Vector3: return a.cell_center(c.x, c.y) + Vector3.UP * (a.floor_y(4) + 0.02))
	var best := range(3)
	best.sort_custom(func(x: int, y: int) -> bool: return free.call(x, 7.5).size() > free.call(y, 7.5).size())
	var gen: int = best[0]
	var engine: Vector3 = g.to_global(g.spots[gen])
	var places: Array = free.call(gen, 7.5)
	places.sort_custom(func(x: Vector3, y: Vector3) -> bool: return x.distance_to(engine) < y.distance_to(engine))
	var side: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD].filter(func(w): return a.map.get(a.cell_of(engine + w * 1.6), " ") == ".")[0]
	var all := {}
	var who := func(name: String, kind := "walker") -> Node3D:
		var e = a.make_enemy(kind)
		a.game.add_child(e)
		a.alive += 1
		e.unearth()
		e.rising = 0
		e.position = places[(all.size() * 3 + 2) % places.size()] + Vector3(all.size() % 3 * 0.35 - 0.35, 0, all.size() % 4 * 0.3 - 0.45)
		e.ground = a.floor_y(4)
		all[name] = e
		return e
	who.call("a walker")
	who.call("a runner", "runner")
	who.call("a spitter", "spitter").begin_cast()
	who.call("a host", "host")
	who.call("a brute", "brute")
	who.call("a summoner", "summoner")
	who.call("one without an arm").sever(3, Vector3.UP)
	Wounds.start_legless(who.call("a crawler"))
	who.call("a nearly dead zombie").health = 1
	who.call("one in the ground").rising = 1.2
	who.call("one of ice").chill(9.0, 0, 50)
	who.call("a thrown zombie").launch(Vector3.FORWARD, 3)
	who.call("one that gets up").launch(Vector3.BACK, 1)
	who.call("a crow", "crow")
	all["a crow"].position = engine + side * 2.5 + Vector3.UP
	who.call("the bloated", "floater")
	who.call("a gargoyle", "gargoyle").be("ground")
	var bug = who.call("a parasite", "leech")
	bug.rising = 0
	bug.show()
	var away = who.call("one far off")
	var far: Array = a.map.keys().filter(func(c) -> bool: return a.map[c] == "." and (a.cell_center(c.x, c.y) + Vector3.UP * a.floor_y(4)).distance_to(engine) > 17)
	away.position = a.cell_center(far[0].x, far[0].y) + Vector3.UP * (a.floor_y(4) + 0.02)
	await frames(6)
	for i in g.PULLS - 1:
		g.pull(gen)
	p.god = false
	p.health = p.max_health
	p.position = engine + side * 1.3 + Vector3.UP * 0.1
	p.rotation.y = atan2(side.x, side.z)
	p.velocity = Vector3.ZERO
	var cash: int = a.cash
	var stone: int = all["a gargoyle"].crust
	Input.action_press("use")
	for i in 60:
		await physics_frame
		if g.shares[gen] >= 1:
			break
	Input.action_release("use")
	check(g.shares[gen] >= 1 and p.kit.flung > 0 and a.shock.visible, "the last pull, and the current goes through the player's hand as well")
	for e in all.values(): # whatever the engine's start has brought is no part of this
		if is_instance_valid(e) and e.health > 0:
			e.attack = 0.0
	a.to_spawn = 0
	await frames(24)
	var caught := all.keys().filter(func(n: String) -> bool: return is_instance_valid(all[n]) and all[n].volts != null)
	check(caught.size() >= 15 and "one far off" not in caught, "the current jumps to every enemy nearby, from enemy to enemy, and no further (%d of %d, not %s)" % [caught.size(), all.size(), all.keys().filter(func(n: String) -> bool: return n not in caught)])
	check(all["a spitter"].casting < 0 and all["a summoner"].casting < 0, "every enemy that was casting something has stopped")
	check(a.shock.multimesh.instance_count < 900 and a.shock.glare.visible, "there's light")
	var at := {}
	for n: String in caught:
		at[n] = all[n].position
	var rose: float = all["one in the ground"].rising
	var hips := []
	var head := []
	var big = all["a brute"]
	var knelt := 0.0
	var lit := {}
	for k in 100:
		await physics_frame
		knelt = maxf(knelt, big.kneeling)
		lit[all["a gargoyle"].seams.filter(func(seam): return seam.visible).size()] = true
		hips.append(all["a walker"].pieces[6].node.position.y)
		head.append(all["a walker"].pieces[1].node.quaternion.get_euler().x)
	var moved := func(n: String) -> float: return ((all[n].position - at[n]) * Vector3(1, 0, 1)).length() if is_instance_valid(all[n]) else 0.0
	var walks := ["a walker", "a runner", "a spitter", "a host", "a summoner", "one without an arm", "a crawler", "one in the ground", "the bloated", "a brute", "a gargoyle"].filter(func(n: String) -> bool: return n in at and moved.call(n) > 0.35)
	check(walks.is_empty(), "and the enemies can't get away from the spot %s" % [walks.map(func(n: String) -> String: return "%s %.1f m" % [n, moved.call(n)])])
	var shakes := 0.0
	for k in range(1, head.size()):
		shakes += absf(head[k] - head[k - 1]) / head.size()
	check(shakes > 0.03 and hips.max() > 0.62 and head.reduce(func(x: float, y: float) -> float: return x + y) / head.size() > 0.12, "up on the toes with heads thrown back, shaking hard (%.3f a step)" % shakes)
	check(all["one in the ground"].rising == rose and rose > 0, "no zombie climbs out of the grave in the current (%.2f)" % all["one in the ground"].rising)
	check(not is_instance_valid(all["a crow"]) or all["a crow"].mood in ["down", "tumble"], "a crow lies on the floor")
	check(not is_instance_valid(bug) or bug.dazed > 0 or bug.flying, "and a parasite lies on the back")
	check(all["a gargoyle"].crust < stone and all["a gargoyle"].crust > stone / 2 and lit.size() > 2, "the gargoyle's stone cracks, and light comes out of the stone here and there")
	check(knelt > 0.9, "a brute fights the current until the brute's knee gives way")
	check(all["a nearly dead zombie"].health <= 0 and a.cash == cash, "only the nearly dead zombie dies of the current, and the death pays nothing")
	check(["a walker", "a runner", "a host", "a brute", "a crawler"].all(func(n: String) -> bool: return all[n].health > all[n].max_health * 0.85), "the others hardly feel the current")
	check(p.health == p.max_health, "and nobody touches you")
	# A zombie comes near the current, and the player shoots a zombie in the current.
	var late = who.call("one who comes later")
	await frames(20)
	check(late.volts != null, "a zombie that gets there meanwhile is caught as well")
	var stiff = all["one without an arm"]
	stiff.position = engine + side * 3.2 # with nobody and nothing beside the zombie
	var stood: Vector3 = stiff.position
	await frames(2)
	stiff.stagger(side, 6)
	await frames(5)
	check(stiff.parts.is_empty() and stiff.body.rotation.length() > 0.05, "push a zombie, and the zombie goes over in one piece (%s)" % stiff.body.rotation)
	var fell := false
	for k in 60:
		await physics_frame
		if stiff.parts:
			fell = true
			break
	check(fell and (stiff.parts[1].position - stood).dot(side) > 0.9 and stiff.volts != null, "as stiff as a board, and the current still has the zombie (%.2f m that way)" % ((stiff.parts[1].position - stood).dot(side) if fell else 0.0))
	var shot = all["a walker"]
	shot.hurt(shot.health / 2)
	shot.hurt(shot.health)
	check(shot.health <= 0 and a.cash > cash, "the player may use the current, and the kill pays")
	await frames(10)
	check(not shot.parts.is_empty(), "the zombie goes off, and is thrown (%s)" % [shot.kick])
	# The current is over.
	p.god = true # the zombies would drag the player away by now
	var last := 0
	for k in 60 * 6:
		await physics_frame
		if all.values().any(func(e) -> bool: return is_instance_valid(e) and e.volts != null):
			last = k
	check(last > 40 and last < 60 * 5, "then the current lets go of all the enemies (after %.1f s more)" % (last / 60.0))
	for k in 60 * 4: # the knee gives way again when anything else hits the brute meanwhile
		if big.kneeling < 0.1:
			break
		await physics_frame
	check(big.kneeling < 0.1, "a brute gets up again (%.1f)" % big.kneeling)
	var g2 = all["a gargoyle"]
	check(g2.seams.filter(func(seam): return seam.visible).size() <= ceili((1 - float(g2.crust) / g2.crust_full) * g2.seams.size()), "and a gargoyle has only the cracks from the current")
	var before := {}
	for n: String in all:
		if is_instance_valid(all[n]) and all[n].health > 0 and all[n].pieces.size() >= 11:
			before[n] = all[n].position
			check(all[n].body.rotation.length() < 0.1 or all[n].upset or n in ["a gargoyle", "the bloated", "a brute"], "%s stands straight again (%s)" % [n, all[n].body.rotation])
	p.god = true
	p.position += side * 0.5
	await frames(60 * 4)
	var still := before.keys().filter(func(n: String) -> bool: return is_instance_valid(all[n]) and all[n].health > 0 and all[n].position.distance_to(before[n]) < 0.3 and all[n].position.distance_to(p.position) > 3 and n not in ["one far off", "a gargoyle", "a spitter", "a summoner"])
	check(still.is_empty(), "and the enemies come for the player again %s" % [still])
	check(a.shock.held.is_empty() and a.shock.fields.is_empty() and not a.shock.visible and not a.shock.glare.visible, "nothing of the current is left (%d)" % a.shock.held.size())
	# Gone in the middle of the current, with the floor and everybody on the floor.
	a.hud.console.run("shock 2")
	await frames(30)
	check(a.shock.visible, "`shock` in the console shows the current")
	a.go_to_floor(2)
	await frames(60 * 6)
	check(a.shock.held.is_empty() and not a.shock.visible, "and the current is over on another floor as well")
	a.free()

# An edge with nothing below and room in front: [where the player stands right at the edge, which way is out].
func an_edge(a, wide := 2) -> Array:
	a.debt.edges.clear()
	a.debt.survey()
	for e in a.debt.edges:
		var side := Vector2i(e[1].y, e[1].x)
		if range(-wide, wide + 1).all(func(k: int) -> bool: return a.map.get(e[0] + side * k, " ") == "." and a.debt.open_air(e[0] + side * k, e[1])) and range(1, 4).all(func(k: int) -> bool: return a.map.get(e[0] - e[1] * k, " ") == "."):
			var out := Vector3(e[1].x, 0, e[1].y)
			return [e[2] - out * 0.45 + Vector3.UP * 0.02, out]
	return []

func look_along(p, way: Vector3, down := 0.0) -> void:
	p.rotation.y = atan2(-way.x, -way.z)
	p.camera.rotation.x = -down

# As far out as you lean.
func until_out(p) -> void:
	for i in 90:
		if p.ledge.over == 1:
			break
		await frames(1)

# Throwing zombies off is a loan (debt.gd), and so is leaning out to see which zombies climb back up (ledge.gd).
func debts() -> void:
	var a: Node3D = await new_game(true)
	var p = a.player
	var d = a.debt
	a.rest.met = true # nothing climbs out of a grave here (test_heap.gd)
	a.rest.rose = 99
	a.timer = INF
	clear(a)
	a.wave = 1
	p.god = true
	var edge := an_edge(a)
	var at: Vector3 = edge[0]
	var out: Vector3 = edge[1]
	# Leaning out
	p.position = at
	look_along(p, out)
	await frames(5)
	check(p.ledge.over == 0, "standing at the edge you don't lean out by yourself")
	Input.action_press("forward")
	await frames(12)
	check(p.ledge.over == 0, "and not at once when the player walks into the edge")
	await frames(50)
	var eye: Vector3 = p.camera.global_position - p.position
	check(p.ledge.over == 1 and eye.dot(out) > 1.5 and not a.is_roof(p.camera.global_position) and a.is_roof(p.position), "walk on into the edge, and the player's head is out over the street while the player's feet stay (%.2f m)" % eye.dot(out))
	check(p.limbs.on == "rail" and p.limbs.out > 0.9, "with your free hand on the stone")
	Input.action_release("forward")
	await frames(12)
	check(p.ledge.over == 0 and absf(p.head.position.x) < 0.1 and absf(p.head.position.z) < 0.15, "let go, and you're back in a fifth of a second (%.2f)" % p.ledge.over)
	look_along(p, out, 1.2)
	await frames(40)
	check(p.ledge.over == 1, "looking steeply down leans the player out as well")
	var way: Vector3 = -p.camera.global_basis.z
	look_along(p, out, 1.5)
	await frames(10)
	way = -p.camera.global_basis.z
	check(way.dot(out) < -0.2, "and you can look at the wall under you (%.2f)" % way.dot(out))
	Input.action_press("back")
	await frames(8)
	check(p.ledge.over == 0, "a step back and you're in at once")
	Input.action_release("back")
	p.position = at
	await frames(40)
	p.god = false
	p.safe = 0.0
	p.hurt(5, p.position - out)
	check(p.ledge.over < 0.3, "a blow throws you back in")
	await frames(10)
	check(p.ledge.over == 0, "and you can't lean out again right away")
	p.god = true
	p.health = p.max_health
	a.hud.movement.value = 0.0
	await frames(60)
	check(p.ledge.over == 1 and p.camera.fov < 80.5, "without the automatic view movement, too")
	a.hud.movement.value = 1.0
	look_along(p, -out)
	await frames(20)
	check(p.ledge.over == 0, "you don't lean backwards")
	look_along(p, out)
	Input.action_press("lean_left")
	await frames(40)
	check(p.ledge.over == 1 and p.ledge.pipe.visible, "leaning (Q) at an edge in front takes the player out over the edge as well")
	Input.action_release("lean_left")
	await frames(15)
	check(p.ledge.over == 0 and not p.ledge.pipe.visible, "and back")
	p.position = at - out * 4
	look_along(p, out, 1.4)
	await frames(30)
	check(p.ledge.over == 0, "nor in the middle of the roof")

	p.position = at - out.cross(Vector3.UP) * 3
	look_along(p, (out + out.cross(Vector3.UP)).normalized())
	Input.action_press("forward")
	var most_out := 0.0
	for i in 60:
		await physics_frame
		most_out = maxf(most_out, p.ledge.over)
	Input.action_release("forward")
	check(most_out == 0 and p.position.distance_to(at - out.cross(Vector3.UP) * 3) > 2, "running along the parapet the player doesn't lean over the parapet")

	# The wall that the zombies climb is only solid while the player looks, and the wall isn't at the old place for even one step
	d.owe(2, 0)
	p.position = at - out * 4
	await frames(5)
	d.sleep()
	d.wall.position = at
	d.wall.get_child(0).shape.size = Vector3(4, 4, 4)
	d.wall.force_update_transform()
	p.position = at
	p.velocity = Vector3.ZERO
	look_along(p, out, 1.3)
	await frames(60)
	check(d.wall.collision_layer and p.ledge.over == 1 and p.position.distance_to(at) < 0.1, "lean out over the climbing zombies, and nothing pushes the player back in (%.2f m)" % p.position.distance_to(at))
	for r in d.climbing:
		if r.body:
			r.body.queue_free()
	d.climbing.clear()
	d.homes.clear()
	d.crept = 0.0
	d.sleep()
	p.position = at - out * 4
	await frames(30)

	# Who's on the list
	var tags := [0]
	var over := func(kind: String, does: Callable, lives: bool) -> void:
		var e = dummy(a, at + out * 3 + Vector3.DOWN * 5, kind)
		e.ground = a.floor_y(1)
		for i in 5000: # whether a zombie lives is in the zombie's tag
			tags[0] += 1
			e.tag = tags[0]
			if (hash(e.tag) % 100 < d.LIVES.get(kind, 0)) == lives:
				break
		does.call(e)
		await frames(25)
	await over.call("walker", func(e) -> void:
		e.wound(1, Vector3(0.15, 0.15, -0.15), 1)
		e.wound(0, Vector3(0, -0.05, -0.15), 40)
		e.sever(8, Vector3.UP), true)
	check(d.climbing[0].held and d.hanging(d.climbing[0]) and d.berth(d.climbing[0], 0, 1, {s = 0.0, low = -1.0, high = 1.0}).y < 9, "the first one ever has caught a ledge right below you")
	check(d.climbing.size() == 1 and d.lying.is_empty() and d.first == 1 and d.climbing[0].gone == 1 << 8 and d.climbing[0].holes.has(1) and d.climbing[0].holes[0].left < 1, "a zombie that fell off the roof is on the way back up, without the lost hand and with every hole")
	check(a.alive == 1, "and isn't one of this floor any more")
	await over.call("walker", func(_e) -> void: pass, false)
	check(d.climbing.size() == 1 and d.lying.size() == 1, "about half of the fallen zombies stay down there")
	await over.call("runner", func(e) -> void:
		e.sever(3, Vector3.UP)
		e.sever(10, Vector3.UP), true)
	await over.call("runner", func(e) -> void: e.pop(1), true)
	check(d.climbing.size() == 1, "without arms or a head nobody comes back")
	check(d.lying.size() >= 2, "but armless and headless zombies lie down there (%d)" % d.lying.size())
	for kind: String in ["summoner", "gargoyle", "floater"]:
		await over.call(kind, func(_e) -> void: pass, false)
	check(d.climbing.size() == 1, "summoners, gargoyles and floaters don't come back")
	for k in 40:
		d.note({tag = -k - 1, kind = "walker", look = 0, gone = 0, holes = {}, by = 0, wave = 1, lives = true, burnt = false, stuck = ""})
	d.note({tag = -5, kind = "walker", look = 0, gone = 0, holes = {}, by = 0, wave = 1, lives = true, burnt = false, stuck = ""})
	check(d.climbing.size() == d.MOST and d.lying.size() <= d.MOST, "never more than %d climbing zombies, and nobody twice (%d, %d)" % [d.MOST, d.climbing.size(), d.lying.size()])
	var due := []
	for n in range(1, 12):
		if d.due_on(n):
			due.append(n)
	check(1 not in due and 2 not in due and 5 not in due and 10 not in due and due, "the fallen zombies come two floors later or more, never on a boss's floor %s" % [due])
	d.climbing[3].wave = 4
	for r in d.climbing.duplicate():
		if r.wave == 1:
			d.climbing.erase(r)
			if r.body:
				r.body.queue_free()
	d.reckon()
	check(d.first == 4 and not d.due_on(3), "and once the first zombies are gone, two floors after the next (%d)" % d.first)

	# The column
	for r in d.climbing:
		if r.body:
			r.body.queue_free()
	d.climbing.clear()
	d.lying.clear()
	await frames(300) # until the last fallen zombie is down there
	a.wave = 3
	a.hud.known.heap = 1 # or floor 3 would belong to that
	a.tower_seed = no_derrick(a, 3)
	d.owe(12)
	a.wave = 1
	a.alive = 9
	check(d.left == 0 and d.climbing.all(func(r: Dictionary) -> bool: return r.state == "climbs"), "the climbing zombies are due")
	p.position = at
	look_along(p, out, 1.5)
	await frames(70)
	check(p.ledge.over == 1 and d.climbing.all(func(r: Dictionary) -> bool: return r.body and r.body.visible), "lean out and there the zombies are")
	var under: Array = d.climbing.map(func(r: Dictionary) -> float: return absf((r.body.position - at).dot(out.cross(Vector3.UP))))
	check(under.max() < 6 and d.climbing.all(func(r: Dictionary) -> bool: return r.body.position.y < a.floor_y(1) - 1.9 and not a.is_roof(r.body.position)), "on the wall under you, wherever that is (%.1f m aside at most)" % under.max())
	var before: Array = d.climbing.map(func(r: Dictionary) -> float: return r.down)
	await frames(120)
	check(range(12).all(func(k: int) -> bool: return d.climbing[k].down <= before[k] + 0.01) and d.climbing[8].down < before[8] - 0.2, "and the zombies come nearer while the player looks")
	var last: Dictionary = d.climbing[11]
	aim(p, last.body.pieces[0].mesh.global_position)
	var cash: int = a.cash
	d.let_go(last, out)
	check(a.cash == cash and d.climbing.filter(func(r: Dictionary) -> bool: return r.state == "falls").size() == 1, "a zombie that lets go falls, and the player has been paid for the zombie already")
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	p.cooldown = 0.0
	var top: Dictionary = d.climbing[0]
	for again in 8: # your gun wavers
		var there: Vector3 = top.body.pieces[0].mesh.global_position
		p.position += out.cross(Vector3.UP) * (there - p.position).dot(out.cross(Vector3.UP)) # right over the zombie, or the player would have to turn round to the wall, and turning takes the player back in
		look_along(p, out, 1.5)
		await frames(2)
		var to: Vector3 = there - p.camera.global_position
		p.camera.rotation.x = clampf(-PI / 2 - atan2(-to.dot(out), -to.y) - p.drift.x + p.ledge.nod(), -1.5, 1.5) # a little past straight down
		await frames(2)
		p.shots.shoot(p.weapon())
		await frames(1)
		if top.state == "falls":
			break
	check(top.state == "falls" and a.alive == 9, "shoot a zombie and the zombie lets go")
	await frames(60)
	var gone: int = d.climbing.filter(func(r: Dictionary) -> bool: return r.state == "falls").size() + d.lying.size()
	check(gone >= 3, "and takes others along (%d)" % gone)
	await frames(600)
	check(d.climbing.all(func(r: Dictionary) -> bool: return r.state == "climbs") and d.lying.size() == 12 - d.climbing.size(), "all the falling zombies end up in the street, for good (%d of 12)" % d.lying.size())
	p.position = at - out * 6
	look_along(p, out)
	await frames(130)
	check(d.climbing.all(func(r: Dictionary) -> bool: return not r.body or not r.body.visible) and d.wall.collision_layer == 0 and not d.lamp.visible, "when you don't look, nothing is there")

	# What an explosion on the roof does to the climbing zombies: nothing
	for r in d.climbing.duplicate():
		d.climbing.erase(r)
		if r.body:
			r.body.queue_free()
	d.owe(12)
	p.position = at - out * 4
	await frames(70)
	d.follow()
	for far: float in [0.3, 1.0]:
		a.blast(at - out * far + Vector3.UP * 0.4, 5.0, 200)
	await frames(30)
	check(d.climbing.all(func(r: Dictionary) -> bool: return r.state == "climbs") and d.climbing.size() == 12, "a bang on the roof doesn't get through the floor to the climbing zombies")

	# The usual zombies that climb over the edge, while the player is out there
	d.sleep()
	p.position = at
	look_along(p, out, 1.3)
	await frames(60)
	a.spawn_enemy("walker")
	var usual = get_nodes_in_group("enemies")[-1]
	for again in 60:
		if usual.below > 0:
			break
		usual.free()
		a.alive -= 1
		a.spawn_enemy("walker")
		usual = get_nodes_in_group("enemies")[-1]
	check(usual.below > 6 and usual.position.y < a.floor_y(1) - 5 and usual.vaults.dot(out) > 0.9 and usual.position.distance_to(at) < 14, "the usual zombies start far down on the wall under the player, not in thin air")
	var jumps := 0.0
	var last_place: Vector3 = usual.position
	for k in 60 * 9:
		await physics_frame
		jumps = maxf(jumps, usual.position.distance_to(last_place))
		last_place = usual.position
		if usual.rising <= 0:
			break
	check(usual.rising <= 0 and usual.below <= 0 and a.is_roof(usual.position) and jumps < 0.45, "climb up to the edge and over the edge, and never jump (%.2f m in a step at most)" % jumps)
	usual.free()
	a.spawn_enemy("runner")
	usual = get_nodes_in_group("enemies")[-1]
	usual.lands_at = at - out * 0.2
	usual.vaults = out
	usual.ground = a.floor_y(1)
	d.starts_below(usual)
	await frames(20)
	usual.hurt(9999)
	await frames(10)
	check(usual.health <= 0 and not usual.parts.is_empty(), "shoot a zombie down there and the zombie falls")
	look_along(p, out)
	await frames(500)
	for e in get_nodes_in_group("enemies"):
		e.free()
	a.alive = 9

	# Thrown down with the gravity gun a zombie may swing back in and lie on the stone, with the way down right through the stone
	p.position = at
	look_along(p, out, 1.42)
	await until_out(p)
	for off: float in [0.6, 0.75, 0.9]:
		var on_stone = dummy(a, at + out * off + Vector3.UP * 0.55)
		on_stone.throw_to(p.ledge.down(-p.camera.global_basis.z).slice(1), 100, false)
		await frames(300)
		check(not is_instance_valid(on_stone), "a zombie on the stone when the player throws the zombie down goes over the stone (%.2f m out)" % off)
		if is_instance_valid(on_stone):
			on_stone.free()
	look_along(p, out)
	await frames(30)

	# What goes down the side
	for how: String in ["a body", "a bang", "a grenade"]:
		for r in d.climbing.duplicate():
			d.climbing.erase(r)
			if r.body:
				r.body.queue_free()
		d.lying.clear()
		d.owe(12)
		p.position = at
		look_along(p, out)
		await frames(70)
		d.follow()
		d.snap()
		var hung: Vector3 = d.at_wall(d.homes[0], d.homes[0].s, 0)
		match how:
			"a body":
				var e = dummy(a, hung + out * 0.2 + Vector3.UP * 1.0)
				e.launch(Vector3.DOWN, 0)
				await frames(1)
				for b in e.parts:
					b.linear_velocity = Vector3.DOWN * 6
			"a bang":
				a.blast(hung + Vector3.DOWN * 4, 3.0, 200)
			"a grenade":
				var l = load("res://game/lob.gd").new()
				l.arena = a
				l.position = hung + out * 0.2 + Vector3.UP * 1.5
				l.velocity = Vector3.DOWN * 3
				l.lands = func(where: Vector3, _hit: Dictionary) -> void: a.blast(where, 4.0, 200)
				a.game.add_child(l)
		await frames(420)
		check(d.climbing.size() <= 7, "%s down the side clears most of the climbing zombies, unseen (%d of 12 left)" % [how, d.climbing.size()])
	for r in d.climbing.duplicate():
		d.climbing.erase(r)
		if r.body:
			r.body.queue_free()
	d.owe(12)
	d.follow()
	p.guns.assign([a.Guns.make("gravity")])
	p.loadout.equip(0)
	p.position = at
	var ball = dummy(a, at - out * 2.5)
	await frames(60)
	aim(p, ball.position + Vector3.UP)
	await click()
	await frames(20)
	var got: int = p.caught.size()
	look_along(p, out, 1.42)
	await frames(50)
	p.cooldown = 0.0
	p.shots.shoot(p.weapon())
	await frames(420)
	check(got >= 1 and p.ledge.over == 1 and not is_instance_valid(ball) and d.climbing.size() <= 7, "hold a zombie with the gravity gun, lean out and throw the zombie down the wall: the throw clears the wall (%d of 12 left, held %d, out %.1f, gone %s)" % [d.climbing.size(), got, p.ledge.over, not is_instance_valid(ball)])
	look_along(p, out)
	d.owe(12 - d.climbing.size())
	await frames(130)
	d.snap()
	a.city.kaboom.begin()
	await frames(400)
	check(d.climbing.all(func(r: Dictionary) -> bool: return r.state == "falls"), "and a KABOOM clears all the climbing zombies")
	await frames(700)
	check(d.climbing.is_empty() and d.lying.size() >= 12, "which leaves nobody on the wall")
	for e in get_nodes_in_group("enemies") + get_nodes_in_group("bodies"):
		e.free()
	d.lying.clear()

	# The night the fallen zombies arrive: in the open, inside and on a rig
	var floors := {} # one of each kind, that wants nothing else
	for n in range(6, 40):
		var what: String = a.Floors.shell(a.tower_seed, n) if n % 5 else "boss"
		if load("res://game/goals.gd").of(a.tower_seed, n):
			what = "goal"
		elif a.Floors.plan_of(a.tower_seed, n) == "crane": # there's no wall under the crane floor
			what = "crane"
		if not floors.has(what):
			floors[what] = n
	for what: String in ["goal", "boss"]:
		a.go_to_floor(floors[what])
		clear(a)
		d.owe(6)
		a.to_spawn = 0
		check(d.left > 0 and not d.comes(0.0) and d.phase == "", "nobody comes on a floor like %s" % what)
		for r in d.climbing.duplicate():
			d.climbing.erase(r)
			if r.body:
				r.body.queue_free()
	for where: String in ["open", "inside", "rig"]:
		var n: int = floors[where]
		a.go_to_floor(n)
		clear(a)
		a.to_spawn = 0
		a.timer = INF
		var over_shop := []
		for s in get_nodes_in_group("shops"): # you look at what's for sale
			p.position = s.global_position + s.global_basis.z * 0.95 + Vector3.UP * 0.05
			look_along(p, -s.global_basis.z, 0.95)
			await frames(25)
			if p.ledge.over > 0:
				over_shop.append(s.kind)
		check(over_shop.is_empty(), "you don't climb over what's for sale at the edge (%s) %s" % [where, over_shop])
		p.position = a.stairs_foot() - Vector3.UP * 1.55
		look_along(p, Vector3.FORWARD)
		d.owe(23)
		var were := {}
		for r in d.climbing:
			were[[r.kind, r.look, r.gone]] = were.get([r.kind, r.look, r.gone], 0) + 1
		var owed: Array = d.climbing.map(func(r: Dictionary) -> Array: return [r, [r.kind, r.look, r.gone]])
		var e = dummy(a, a.player.position + Vector3(0, 0, 0.5))
		a.alive = 5
		await frames(30)
		check(d.phase == "", "while there's enough to do the climbing zombies wait (%s)" % where)
		a.alive = 1
		await frames(3)
		check(d.phase == "hush" and a.to_spawn == 23 and a.alive == 1, "with one zombie left the floor goes quiet, and the climbing zombies belong to this floor (%s: %d to come)" % [where, a.to_spawn])
		check(e.harks > 2, "nobody moves")
		if where == "open":
			a.Crow.make_models()
			for kind: String in ["crow", "leech"]:
				a.spawn_enemy(kind)
			for restless in get_nodes_in_group("enemies").slice(-2):
				restless.rising = 0
				restless.position = p.position + Vector3(3, 0 if restless.kind == "leech" else 5, 3)
				if restless.kind == "leech":
					restless.show()
					restless.collision_layer = a.ENEMY
			await frames(20)
			var leech = get_nodes_in_group("enemies").filter(func(o) -> bool: return o.kind == "leech")[0]
			var was: Vector3 = leech.position
			await frames(100)
			var crow = get_nodes_in_group("enemies").filter(func(o) -> bool: return o.kind == "crow")[0]
			check(leech.position.distance_to(was) < 0.4 and crow.mood == "sit", "not even a parasite, and the crows sit down on the edge (%s)" % crow.mood)
			leech.free()
			crow.free()
		e.free()
		a.alive = 0
		a.enemy_died(dummy(a, Vector3(0, -50, 0))) # the last zombie, in the middle of the hush
		for left in get_nodes_in_group("enemies"):
			left.free()
		a.alive = 0
		await frames(60)
		check(not a.next, "killing the last zombie doesn't end the floor (%s)" % where)
		var most := 0
		for k in 60 * 25:
			await physics_frame
			most = maxi(most, a.alive)
			if d.climbing.size() == 3 and a.alive == a.CROWD:
				break
		check(d.taken.all(func(s: Array) -> bool: return s[1] != Vector3.ZERO), "all the returning zombies over the edge, and none out of a grave (%s)" % where)
		await frames(60)
		var back := get_nodes_in_group("enemies").filter(func(o) -> bool: return o.came_back)
		check(most == a.CROWD and back.size() == a.CROWD and a.to_spawn == 3 and d.climbing.size() == 3, "then the returning zombies are all there, %d at once, and %d hang on the edge until there's room (%s)" % [most, d.climbing.size(), where])
		var floor_at: float = a.floor_y(n)
		var lost := back.filter(func(o) -> bool: return o.position.y < floor_at - 3.6 or not a.is_roof(o.position) and o.rising <= 0 and not o.parts)
		check(lost.is_empty(), "every returning zombie is on the floor (%s) %s" % [where, lost.map(func(o) -> Vector3: return (o.position - Vector3.UP * floor_at).snappedf(0.1))])
		if where == "open": # the waiting zombies are right in front of the player
			for k in 600:
				if d.climbing.all(func(r: Dictionary) -> bool: return r.state == "waits"):
					break
				await physics_frame
			await frames(60)
			var one: Dictionary = d.climbing[0]
			for o in back:
				o.speed = 0.0
			p.position = one.spot[0] - one.spot[1] * 0.3
			look_along(p, one.spot[1])
			await frames(3)
			p.blow = 9.0
			p.blows.blow_lands()
			check(one.state == "falls" and a.to_spawn == 2, "hit a zombie that hangs on the edge, and the zombie lets go (%d to come)" % a.to_spawn)
			var hung: Array = d.climbing.filter(func(r: Dictionary) -> bool: return r.state == "waits").map(func(r: Dictionary) -> Node3D: return r.body)
			var feet: Array = hung.map(func(b: Node3D) -> float: return b.position.y) # not the head, which the zombie ducks when climbing up
			back.sort_custom(func(x: Node3D, y: Node3D) -> bool: return hung.map(func(b: Node3D) -> float: return b.position.distance_to(x.position)).min() < hung.map(func(b: Node3D) -> float: return b.position.distance_to(y.position)).min())
			var far = back.pop_back() # away from the hanging zombies, or the killed zombie falls over the edge and takes a hanging zombie along
			var who := [far.kind, far.look, a.Coop.gone_of(far)]
			were[who] = were.get(who, 0) - 1
			a.slay(far)
			var drops := 0.0
			for k in 60:
				await physics_frame
				for i in hung.size():
					if is_instance_valid(hung[i]) and hung[i].rising > 0.2:
						drops = maxf(drops, feet[i] - hung[i].position.y)
			check(hung.any(func(b: Node3D) -> bool: return is_instance_valid(b) and b.is_in_group("enemies")) and drops < 0.5, "and the next one just goes on climbing when there's room (%.2f m down at most)" % drops)
			p.position = a.stairs_foot() - Vector3.UP * 1.55
		for k in 25: # on a slow machine the last one needs longer to climb up
			if a.next and d.phase == "" and d.climbing.is_empty():
				break
			for o in get_nodes_in_group("enemies"):
				if o.came_back:
					var key := [o.kind, o.look, a.Coop.gone_of(o)]
					were[key] = were.get(key, 0) - 1
				a.slay(o)
			await frames(80)
		for o: Array in owed: # a body that went over the edge may have taken some hanging zombies along
			if o[0].state == "falls":
				were[o[1]] -= 1
		check(were.values().all(func(many: int) -> bool: return many == 0), "missing what the player had shot off (%s) %s" % [where, were.keys().filter(func(k: Array) -> bool: return were[k] != 0)])
		check(a.next != null and a.alive == 0 and a.to_spawn == 0 and d.climbing.is_empty() and d.phase == "", "and once the returning zombies are dead the floor is done (%s: %d alive, %d to come)" % [where, a.alive, a.to_spawn])

	# The player is leaning out when the zombies come
	a.go_to_floor(floors.open)
	clear(a)
	a.to_spawn = 0
	edge = an_edge(a)
	p.position = edge[0]
	look_along(p, edge[1], 1.3)
	d.owe(12)
	await frames(60)
	a.alive = 0
	while d.phase != "over":
		await physics_frame
	var here: Vector3 = p.position
	var out_for := 0.0
	var vanish := 0
	var shown: Array = d.climbing.map(func(r: Dictionary) -> Node3D: return r.body)
	while p.ledge.over > 0.5 and out_for < 3:
		var places := shown.map(func(b: Node3D) -> Vector3: return b.position)
		await physics_frame
		out_for += 1 / 60.0
		if p.ledge.over > 0.5:
			for k in shown.size():
				vanish += int(shown[k].position.distance_to(places[k]) > 0.6)
	await frames(40)
	check(out_for < 1.2 and p.ledge.over == 0 and p.position.distance_to(here) > 0.5, "leaning out you're thrown back in by a face (after %.1f s, %.1f m)" % [out_for, p.position.distance_to(here)])
	check(vanish == 0, "and no zombie vanishes from the wall while the player looks (%d)" % vanish)
	await frames(200)
	for o in get_nodes_in_group("enemies"):
		a.slay(o)
	await frames(100)
	check(a.next != null, "then the floor is done")

	# A runner whose leg the fall broke
	a.go_to_floor(floors.open)
	clear(a)
	a.to_spawn = 0
	a.timer = INF
	var hops = dummy(a, a.stairs_foot() - Vector3.UP * 1.5, "runner")
	hops.came_back = true
	hops.speed = 4.9
	hops.attack = 9.0
	var went := 0.0
	var top_speed := 0.0
	p.position = hops.position + Vector3(0, 0, 6)
	for k in 60 * 24: # eight seconds once held one rush too many
		p.position = hops.position + (p.position - hops.position).normalized().rotated(Vector3.UP, 0.01) * 6
		p.velocity = Vector3.ZERO
		await physics_frame
		var fast: float = Vector2(hops.velocity.x, hops.velocity.z).length()
		went += fast / 60
		top_speed = maxf(top_speed, fast)
	check(went / 24 < 4.9 and top_speed > 5.5, "a runner that came back comes in rushes, and the player can walk away from the runner (%.1f m/s, %.1f at most)" % [went / 24, top_speed])
	hops.free()

	# Left alone in the middle of the hush
	a.go_to_floor(floors.open)
	clear(a)
	a.to_spawn = 0
	d.owe(8)
	a.alive = 0
	await frames(60)
	check(d.phase == "hush", "the floor is quiet")
	a.go_to_floor(floors.inside)
	await frames(5)
	check(d.phase == "" and d.climbing.size() == 8 and d.unnoticed() == 0, "leave the floor in the middle of the hush, and the zombies are still on the wall")
	clear(a)
	a.to_spawn = 0
	a.alive = 0
	await frames(100)
	for r in d.climbing.duplicate(): # the player leans out, and all the zombies go
		d.let_go(r, Vector3.UP)
	await frames(30)
	check(a.to_spawn == 0 and a.next != null, "shoot every zombie off the wall while the floor is quiet, and the floor is done")
	a.free()

	# Around your grave
	a = load("res://game/arena.tscn").instantiate()
	a.tower_seed = 1
	a.Gore.at_once = true
	root.add_child(a)
	await frames(5)
	var g = a.hud.grave
	check(g.strewn.there.is_empty() and g.leaners[0].zombie.visible, "a new climb starts clean")
	a.wave = 3
	a.debt.owe(9, 2, false)
	a.debt.owe(4)
	a.playing = true
	await frames(5)
	a.playing = false
	await frames(40)
	check(g.how == "pause" and g.strewn.there.size() == 9 and not g.leaners[2].zombie.visible, "pause, and the zombies the player threw off lie around the player (%d)" % g.strewn.there.size())
	check(g.strewn.eyes.multimesh.visible_instance_count == 8, "and the eyes of the rest are on the tower")
	a.playing = true
	await frames(5)
	a.debt.owe(3, 2, false)
	a.game_over()
	await frames(int(g.FALLS[1] * 60) + 30)
	var late: int = g.strewn.there.size()
	await frames(60 * 6)
	check(late == 10 and g.strewn.there.size() == 12 and g.strewn.due.is_empty(), "dead, one or two more still come down (%d, then %d)" % [late, g.strewn.there.size()])
	a.free()

func crows_among_walls() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	for n: int in range(6, 40).filter(func(n: int) -> bool: return a.Floors.shell(a.tower_seed, n) != "inside" and n % 5).slice(0, 3): # crows never come inside
		a.go_to_floor(n)
		a.timer = INF
		a.alive = 100
		p.god = true
		for i in 8:
			a.spawn_enemy("crow")
		var inside := 0
		var lost := 0
		var dives := 0
		for i in 60 * 25:
			await physics_frame
			p.rotation.y += 0.006
			for c in get_nodes_in_group("crows"):
				var at: Vector3 = c.middle()
				inside += int(at.y < c.ground + a.WALL_H - 0.2 and a.map.get(Vector2i(floori(at.x / a.CELL), floori(at.z / a.CELL)), " ") == "#")
				lost += int(i > 60 * 6 and at.distance_to(p.position) > 18)
				dives += int(c.mood == "dive" and c.since < 0.02)
		check(inside == 0 and lost == 0 and dives > 3, "crows stay out of the walls and near you on floor %d (%d and %d steps, %d dives)" % [n, inside, lost, dives])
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

# --- A floor that leans, and the one that hangs from a crane ---

func hoist() -> void:
	await hoist_maps()
	await leaning()
	await hanging()
	await cut_loose()
	await over_the_arm()
	await by_the_leg()
	await wrong_side()
	await hold_tight()
	await down_the_chains()
	await and_home()
	await in_loops()
	await in_mid_reload()
	await weighed_down()

# What a machine shoots at a chain (hits_wall in arena.gd): the iron coffin's cannon counts, a stray shot of a drone doesn't.
func machines_at_chains(a) -> void:
	var c = a.crane
	var k: int = c.chains.find(c.chains.filter(func(x): return x.yours)[0])
	var chain: Dictionary = c.chains[k]
	var shot := {what = chain.body, end = a.level.position + chain.at + chain.line * 0.3, normal = Vector3.UP, wall = true}
	var left: float = chain.left
	a.hits_wall(shot, 60, Vector3.FORWARD)
	check(chain.left == left, "a drone's stray shot leaves the chain alone")
	var mood: String = c.mood
	a.hits_wall(shot, 60, Vector3.FORWARD, true)
	check(chain.left == left or mood == "hangs", "but no hit counts before the floor hangs in place (%s)" % mood)
	check(mood == "hangs" or c.awake < 1, "and until then the chain is no brighter than plain steel (%.2f)" % c.awake)
	c.mood = "hangs"
	a.hits_wall(shot, 60, Vector3.FORWARD, true)
	c.mood = mood
	check(chain.left < left, "the coffin's cannon wears the chain down (%.2f)" % chain.left)
	chain.left = left

func hoist_maps() -> void:
	var a: Node3D = await new_game()
	var F = a.Floors
	F.picked.clear()
	var wrong := []
	var hoisted := 0
	for tower in range(1, 60):
		if F.plan_of(tower, 7) != "crane" or F.shell(tower, 7) != "open" or a.Goals.of(tower, 7) or not F.one_way(7):
			wrong.append(tower)
		for n in range(1, 60):
			if F.plan_of(tower, n) == "crane":
				hoisted += 1
				if n % 5 == 0 or a.Goals.of(tower, n) or F.plan_of(tower, n + 1) == "crane" or F.theme(tower, n).name != "THE HOIST":
					wrong.append([tower, n])
			var way: Dictionary = F.other_way(tower, n + 1)
			if way.plan == "crane" and (n + 1 <= 7 or way.twist == "blackout" or F.plan_of(tower, n) == "crane" or F.plan_of(tower, n + 2) == "crane"):
				wrong.append([tower, n + 1, way])
	check(wrong.is_empty(), "floor 7 hangs from a crane in every tower, and later some more, never with a goal, a boss or two in a row %s" % [wrong.slice(0, 3)])
	check(hoisted > 59 * 3 and hoisted < 59 * 8, "about every other open floor up there (%.1f of 60)" % (hoisted / 59.0))
	for tower in range(1, 25):
		var map: Dictionary = F.make(tower, 7)
		var open: Rect2i = F.area(tower, 7).grow(-1)
		if map.keys().any(func(c): return (map[c] == " ") == open.has_point(c)) or map.values().count("#") > 7:
			wrong.append(tower)
	check(wrong.is_empty(), "the crane floor is one deck without holes, and next to nothing blocks the player's view")
	for tower in [99695] + range(1, 40):
		for n in range(7, 30):
			if F.plan_of(tower, n) == "crane":
				var cells: Rect2i = F.area(tower, n).grow(-1)
				var hole: Rect2 = a.stairwell(n - 1)
				if a.Crane.Look.frame(Rect2(cells.position * a.CELL, cells.size * a.CELL), hole).any(func(b: Array) -> bool: return Rect2(b[0].origin.x - b[1].x / 2, b[0].origin.z - b[1].z / 2, b[1].x, b[1].z).intersects(hole)):
					wrong.append("%d:%d" % [tower, n])
	check(wrong.is_empty(), "no beam under the crane's floor crosses the hole of the stairs %s" % [wrong.slice(0, 4)])
	crane_has_room(a)
	a.free()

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
			if k % 2 and n > 1 and not a.Floors.one_way(n):
				a.Floors.picked[n] = a.Floors.other_way(tower, n)
			var site = a.mason.ask(n)
			site.finish(k % 5 == 0) # the scenery takes long, and stays away from the stairs anyway (kept_clear)
			plans[a.Floors.plan_of(tower, n)] = true
			many += 1
			for of: Array in [[n - 1, -a.FLOOR_H], [n, 0.0]]:
				for what: String in on_the_stairs(a, site.root, of[0], of[1]):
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

func hang(a, k := 0) -> void: # the crane floor is out there already
	a.go_to_floor(7)
	a.to_spawn = 0
	a.timer = INF
	a.alive = 1000
	a.crane.mood = "goes"
	a.crane.t = 9.6
	await frames(20 + k)

func zombie_at(a, kind: String, at: Vector3):
	a.spawn_enemy(kind)
	var e = get_nodes_in_group("enemies")[-1]
	e.vaults = Vector3.ZERO
	e.rising = 0.0
	e.ground = a.level.position.y
	e.position = Vector3(at.x, e.ground, at.z)
	return e

func leaning() -> void:
	var a: Node3D = await new_game(true)
	a.timer = INF
	clear(a)
	var p = a.player
	p.god = true
	p.position = Vector3(18, 0, 16)
	p.rotation.y = 0
	var world: World3D = a.get_world_3d()
	var walker = zombie_at(a, "walker", Vector3(12, 0, 16))
	var runner = zombie_at(a, "runner", Vector3(14, 0, 12))
	var brute = zombie_at(a, "brute", Vector3(22, 0, 12))
	var body = zombie_at(a, "walker", Vector3(20, 0, 20))
	a.slay(body)
	await frames(150)
	for e in [walker, runner, brute]:
		e.speed = 0.0
	var from: float = body.position.x
	var was := [walker.position.x, runner.position.x, brute.position.x, p.position.x]
	a.hud.console.run("tip 14") # where you look
	check(absf(rad_to_deg(a.lean.want.length()) - 14) < 0.1 and a.lean.want.z < 0, "the console leans the floor the way you look")
	a.lean.to(Vector3.RIGHT, 13)
	await frames(60)
	check(a.lean.far > 5 and a.lean.far < 13 and absf(p.position.x - was[3]) < 0.3, "the floor leans slowly (%.1f degrees after a second), and the player's boots hold" % a.lean.far)
	await frames(200)
	var down: Vector3 = PhysicsServer3D.area_get_param(world.space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR)
	check(absf(rad_to_deg(down.angle_to(Vector3.DOWN)) - a.lean.far) < 0.5 and down.x > 0.1, "physics falls that way")
	check(a.city.outside.basis.x.y > 0.1 and absf(a.moonlight.basis.z.angle_to(a.moon_way) - deg_to_rad(a.lean.far)) < 0.15, "and the city and the moon have turned the other way")
	check(walker.position.x > was[0] + 1.5 and runner.position.x < was[1] + 1.0 and absf(brute.position.x - was[2]) < 0.5, "a walker slides, a runner is down on all fours and holds, and so does a brute (%.1f, %.1f and %.1f m)" % [walker.position.x - was[0], runner.position.x - was[1], brute.position.x - was[2]])
	var slid := 0 # a zombie who died on both knees slides more slowly at first
	while body.position.x < from + 1.5 and slid < 60 * 6:
		slid += 1
		await physics_frame
	check(body.position.x > from + 1.5, "a body slides down the floor (%.1f m, %.1f s later)" % [body.position.x - from, slid / 60.0])
	a.lean.to(Vector3.RIGHT, 24)
	await frames(80)
	check(p.position.x > was[3] + 3, "you don't, in the end")
	var before: float = a.lean.pull.length()
	a.hud.movement.value = 0
	await frames(3)
	check(a.city.outside.basis.is_equal_approx(Basis.IDENTITY) and a.lean.pull.length() > before * 0.8, "with the view movement at nothing the city stands straight, and the slope is as steep as before")
	a.hud.movement.value = 1
	a.lean.to(Vector3.ZERO, 0)
	await frames(60 * 12)
	check(a.lean.is_level() and a.lean.far == 0 and walker.slipping.is_empty() and walker.collision_mask & a.FENCE != 0, "and level again the floor is as before")
	a.lean.to(Vector3.RIGHT, 14)
	await frames(60)
	a.go_to_floor(3)
	a.timer = INF
	await frames(3)
	down = PhysicsServer3D.area_get_param(world.space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR)
	check(a.lean.is_level() and down.is_equal_approx(Vector3.DOWN) and a.city.outside.is_equal_approx(Transform3D.IDENTITY), "another floor is level, whatever the last one did")
	await hang(a)
	a.go_to_floor(8)
	a.timer = INF
	await frames(3)
	var straight := true
	for ink in a.city.inks: # our own tower too: only a crane takes a floor off that
		var out: Variant = ink.get_shader_parameter("outside")
		straight = straight and (out == null or Transform3D(out).is_equal_approx(Transform3D.IDENTITY))
	check(straight, "and so is everything out there, when the player is put on another floor while the crane floor hangs")
	a.free()

func hanging() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	a.go_to_floor(7)
	a.to_spawn = 0
	a.timer = INF
	a.alive = 1000
	var c = a.crane
	check(c != null and c.chains.size() == 4 and c.chains.filter(func(x): return x.yours).size() == 2 and c.chains[0].yours == c.chains[2].yours, "four chains, and two at opposite corners are yours")
	check(c.posts.size() >= 8 and c.rails.size() > 60, "plenty to hold on to (%d posts)" % c.posts.size())
	check(a.path(a.stairs_foot(), a.level.position + c.middle).size() > 0, "and you get everywhere")
	await frames(60 * 6)
	machines_at_chains(a)
	check(c.mood == "goes" and a.lean.gone.y > 4, "the crane takes the floor off the tower")
	await frames(60 * 9)
	check(c.mood == "hangs" and a.lean.gone.length() > 50 and a.city.outside.origin.length() > 40, "and swings the floor out, %.0f m from the tower" % a.lean.gone.length())
	var mid: Vector3 = c.middle + a.level.position
	p.position = mid
	var zombies := []
	for k in 10:
		var e = zombie_at(a, "walker", mid + Vector3(12, 0, k * 1.2 - 5))
		e.speed = 0.0
		zombies.append(e)
	await frames(60 * 5)
	check(a.lean.far > 4 and a.lean.way.x > 0.8, "ten zombies on one side and the floor leans there (%.1f degrees)" % a.lean.far)
	for e in zombies:
		e.position.x = mid.x - 12
		e.slipping = {}
	a.lean.reset() # or the zombies would slide back before the floor has come round
	for i in 60 * 12:
		await physics_frame
		if a.lean.want.x < -0.05:
			break
	check(a.lean.want.x < -0.05, "and over to the other side when the zombies go there")
	# Nobody goes over the edge without you.
	for e in zombies:
		e.speed = 2.0
	p.position = mid + Vector3(8, 0, 0)
	var steep := 0.0
	for i in 60 * 25:
		await physics_frame
		steep = maxf(steep, a.lean.far)
	check(zombies.filter(func(e): return is_instance_valid(e) and e.health > 0).size() >= 9, "without the player the floor leans up to %.1f degrees, and nobody goes over the edge" % steep)
	for i in 60 * 25: # the way is uphill
		if zombies.any(func(e): return is_instance_valid(e) and e.position.distance_to(p.position) < 4):
			break
		await physics_frame
	check(zombies.any(func(e): return is_instance_valid(e) and e.position.distance_to(p.position) < 4), "and find the way back to the player")
	for e in zombies.filter(func(x): return is_instance_valid(x)):
		a.slay(e)
	await frames(60 * 4)
	var stay: Array = zombies.filter(func(e): return is_instance_valid(e) and e.is_in_group("bodies"))
	check(stay.size() > 4 and stay.all(func(e): return e.left == e.BODY_TIME), "the dead stay, because the dead count as weight (%d of 10)" % stay.size())
	await frames(60 * 16)
	# And home again
	for e in get_nodes_in_group("enemies"):
		a.slay(e)
	a.alive = 0
	a.timer = 0
	await frames(30)
	check(c.mood == "comes" and a.next == null, "when everybody's dead the crane brings the floor back, before the stairs come")
	var level_at := -1.0
	for i in 60 * 24:
		await physics_frame
		if c.mood == "lands" and c.t > 0.6 and level_at < 0:
			level_at = a.lean.far + a.lean.gone.length()
		if a.next:
			break
	check(level_at == 0 and a.next != null and c.mood == "down", "the floor lands at the old place and level, the crane takes the chains away, and then the next floor comes")
	a.free()

func cut_loose() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	await hang(a)
	var c = a.crane
	check(c.mood == "hangs", "the floor hangs")
	var mid: Vector3 = c.middle + a.level.position
	var hard: Dictionary = c.chains.filter(func(x): return not x.yours)[0]
	var mine: Dictionary = c.chains.filter(func(x): return x.yours)[0]
	p.loadout.equip(0)
	await frames(60)
	# With the pistol, one armoured chain and one of the player's chains
	for chain in [hard, mine]:
		p.position = a.level.position + chain.at * Vector3(1, 0, 1) - chain.way * 6
		p.loadout.fill(p.weapon())
		await frames(20)
		var shots := 0
		while chain.state == "holds" and shots < 12:
			aim(p, a.level.position + chain.at + chain.line.normalized() * 2.2)
			p.shots.shoot(p.weapon())
			p.weapon().ammo = 8
			shots += 1
			await frames(14)
		if chain == hard:
			check(chain.state == "holds" and chain.left == 1.0, "the armoured chains don't care about bullets")
		else:
			check(shots > 3 and shots < 9 and chain.state != "holds", "one of yours gives after %d shots with a pistol" % shots)
	check(mine.state == "groans" and c.falling.is_empty(), "first the chain groans")
	# A crowd below, and you hold on above
	var spots: Array = c.posts.filter(func(q): return (q - c.middle).dot(mine.way) < 2 and absf((q - c.middle).dot(mine.way.cross(Vector3.UP))) < 14)
	spots.sort_custom(func(x, y): return x.distance_to(c.middle) < y.distance_to(c.middle))
	p.position = a.level.position + spots[0] - Vector3.UP * 1.12 - mine.way * 0.6 # above the post, so the player has to swing around the post
	p.velocity = Vector3.ZERO
	var zombies := []
	for k in 16:
		zombies.append(zombie_at(a, ["walker", "walker", "runner", "host"][k % 4], mid + mine.way * (5 + k / 4 * 2) + mine.way.cross(Vector3.UP) * (k % 4 * 2 - 3)))
	await frames(2)
	check(p.grabs.tag() == "[F] Hold on", "the tag tells the player what to do (%s)" % p.grabs.tag())
	Input.action_press("use")
	await frames(2)
	Input.action_release("use")
	check(a.lean.grip != null, "F takes hold of the post while the chain still groans")
	await frames(73)
	check(mine.state == "gone" and not c.falling.is_empty() and a.lean.far > 18, "then the corner drops (%.0f degrees)" % a.lean.far)
	check(a.lean.grip != null, "and you hang on by one hand")
	a.lean.clutched = a.lean.CLUTCHES # nobody takes the player by the leg here, because this player doesn't kick (`by_the_leg` tests that)
	var here: Vector3 = p.position
	var least: Vector3 = p.head.position
	for i in 60 * 5:
		await physics_frame
		if p.head.position.y < least.y:
			least = p.head.position
	check(((p.position - spots[0] - a.level.position) * Vector3(1, 0, 1)).length() < 1.1 and p.position.distance_to(here) < 1.8 and least.y < 1.4 and p.holds.has("rail") and p.limbs.on == "held" and p.limbs.palm.visible, "with your legs out from under you (your eyes at %.1f m) %s" % [least.y, [p.position - spots[0] - a.level.position, p.position.distance_to(here), p.holds.on.keys(), p.limbs.on, p.limbs.palm.visible]])
	a.lean.clutched = 0
	for i in 60 * 4:
		if zombies.filter(func(e): return is_instance_valid(e) and e.health > 0).size() < 5:
			break
		await physics_frame
	var left := zombies.filter(func(e): return is_instance_valid(e) and e.health > 0).size()
	check(left < 5, "and %d of 16 go down into the city" % (16 - left))
	check(c.rails.any(func(r): return r.gone) and c.rails.all(func(r): return not r.gone or r.out.dot(mine.way) > 0), "through the railing on that side and no other")
	clear(a)
	await frames(60 * 9)
	Input.action_press("forward") # you may still be holding on
	await frames(3)
	Input.action_release("forward")
	check(c.falling.is_empty() and a.lean.far < 12, "the winch heaves the floor up again (%.1f degrees)" % a.lean.far)
	check(a.lean.grip == null and c.crooked.length() > 3, "and you're free, on a floor that stays crooked")
	mine = c.chains.filter(func(x): return x.yours)[1]
	a.blast(a.level.position + mine.at + Vector3.UP * 2, 3.0, 100)
	check(mine.state == "groans", "one explosion is enough")
	await frames(60 * 15)
	check(c.chains.filter(func(x): return x.state == "holds").size() == 2 and a.lean.far < 12, "and then the two armoured chains hold the floor")
	a.free()

# How near the gun with the first metre of the shot, and how near the line of sight, comes to the player's left arm, as the arm is drawn (`clears` in limbs.gd).
func off_left_arm(p) -> Array:
	var bones := []
	for k in 2:
		var piece: Node3D = p.limbs.arms[1][k]
		var half: Vector3 = piece.global_basis.z.normalized() * [p.limbs.UPPER, p.limbs.FORE][k] * piece.scale.z / 2
		bones.append([piece.global_position - half, piece.global_position + half])
	bones.append([bones[1][1], p.limbs.palm.global_position])
	var eyes: Vector3 = p.camera.global_position
	var muzzle: Vector3 = p.flash_mesh.global_position
	var near := func(from: Vector3, to: Vector3) -> float:
		return bones.map(func(b): return Geometry3D.get_closest_points_between_segments(from, to, b[0], b[1])).map(func(q): return q[0].distance_to(q[1])).min()
	return [minf(near.call(p.gun.global_position, muzzle), near.call(muzzle, muzzle + (eyes + p.aim_way() * 8 - muzzle).normalized())), near.call(eyes + p.aim_way() * 0.25, eyes + p.aim_way() * 1.3)]

# The left hand holds a post and the player looks all round: neither the gun nor the shot nor the crosshair ever goes through the left arm.
func over_the_arm() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	await hang(a)
	var c = a.crane
	var mine: Dictionary = c.chains.filter(func(x): return x.yours)[0]
	var spots: Array = c.posts.filter(func(q): return absf((q - c.middle).dot(mine.way)) < 8)
	var down := atan2(-mine.way.x, -mine.way.z)
	p.position = a.level.position + spots[0] - Vector3.UP * 1.12 - mine.way * 0.6
	p.rotation.y = down
	c.gives(c.chains.find(mine))
	await frames(5)
	a.lean.take(a.lean.may_grab())
	await frames(140)
	c.set_physics_process(false) # the corner stays down
	var tight := []
	var lifted := 0.0
	var jumps := 0.0
	var back := []
	for id: String in ["pistol", "revolver", "sawed_off"]:
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		await frames(60)
		var hip: Vector3 = p.gun.position
		for deg in range(0, 721, 20): # twice round, to the left, and no slower than a player turns
			for i in 14:
				a.lean.clutch = null
				a.lean.far = 30.0
				p.rotation.y = down + deg_to_rad(deg + 20 * smoothstep(0, 8, i))
				var was: Vector3 = p.gun.position
				await physics_frame
				jumps = maxf(jumps, p.gun.position.distance_to(was))
			await process_frame
			var off := off_left_arm(p)
			lifted = maxf(lifted, p.limbs.lifts)
			if off.min() < 0.08 or a.lean.grip == null:
				tight.append([id, deg, off])
		for i in 60:
			a.lean.far = 30.0
			await physics_frame
		back.append(p.limbs.lifts < 0.01 and p.gun.position.distance_to(hip) < 0.04)
	check(tight.is_empty() and lifted > 0.1, "with the left hand on a post gun, shot and crosshair stay clear of the left arm, wherever the player looks, and the gun goes up over the arm (%.2f) %s" % [lifted, tight.slice(0, 5)])
	check(jumps < 0.04, "the gun never jumps on the way there (%.0f mm in a step)" % (jumps * 1000))
	check(back.all(func(b): return b), "and the gun is back at the hip when the arm is out of the way %s" % [back])
	a.free()

# While the player hangs there, a zombie sliding past may get hold of the player's leg.
func by_the_leg() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	await hang(a)
	var c = a.crane
	var mine: Dictionary = c.chains.filter(func(x): return x.yours)[0]
	var spots: Array = c.posts.filter(func(q): return absf((q - c.middle).dot(mine.way)) < 8)
	for at in a.map: # or a pile of girders gets the zombie off
		if a.map[at] == "c":
			a.map[at] = "."
	for b in c.pipes:
		b.queue_free()
	var ends := []
	for tries in 12:
		clear(a)
		mine.state = "holds"
		mine.left = 1.0
		c.falling = {}
		c.crooked = Vector3.ZERO
		a.lean.reset()
		var post: Vector3 = spots[tries % spots.size()]
		p.position = a.level.position + post - Vector3.UP * 1.12 + mine.way * 0.5
		p.velocity = Vector3.ZERO
		c.gives(c.chains.find(mine))
		await frames(90)
		for k in 6:
			zombie_at(a, "walker", p.position - mine.way * (3 + k * 0.8) + mine.way.cross(Vector3.UP) * (k % 3 * 0.7 - 0.7))
		for i in 120:
			await physics_frame
			if a.lean.clutch:
				break
		var zombie = a.lean.clutch
		if not zombie:
			continue
		var how: String = ["shot", "kicked", "nothing"][ends.size()]
		await frames(40)
		var near: bool = is_instance_valid(zombie) and zombie.position.distance_to(p.position) < 2.4
		if how == "shot":
			zombie.hurt(5)
		elif how == "kicked":
			p.rotation.y = atan2(mine.way.x, mine.way.z) # looking the other way
			p.blows.melee()
		var holds := true
		for i in 40 if how != "nothing" else 170:
			await physics_frame
			holds = holds and a.lean.grip != null
		ends.append([how, near, a.lean.clutch != zombie, holds])
		if ends.size() == 3:
			break
	check(ends.size() == 3 and ends.all(func(e): return e[1] and e[2]) and ends[0][3] and ends[1][3], "a zombie gets hold of the player's leg, and a shot or a kick gets the zombie off (how, near the player, off, and the player still holds on: %s)" % [ends])
	check(ends.size() == 3 and not ends[2][3], "if the player does neither the zombie pulls the player off the post")
	a.free()

func wrong_side() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	await hang(a)
	var c = a.crane
	var mine: Dictionary = c.chains.filter(func(x): return x.yours)[0]
	var worst := 100
	var sat := 0
	for tries in 6: # wherever the player is, and with some zombies coming down on the player
		mine.state = "holds"
		mine.left = 1.0
		c.falling = {}
		c.crooked = Vector3.ZERO
		a.lean.reset()
		if p.edge.how:
			p.edge.ends()
		clear(a)
		p.health = 100
		p.safe = 0
		p.position = c.middle + a.level.position + mine.way * (tries * 3 - 6) + mine.way.cross(Vector3.UP) * (tries % 3 * 5 - 5)
		p.velocity = Vector3.ZERO
		for k in 8:
			zombie_at(a, "walker", p.position - mine.way * (3 + k / 4 * 2) + mine.way.cross(Vector3.UP) * (k % 4 * 1.6 - 2.4))
		c.gives(c.chains.find(mine))
		var fastest := 0.0
		for i in 60 * 8:
			await physics_frame
			fastest = maxf(fastest, p.velocity.length())
			sat = maxi(sat, int(a.lean.grip != null and a.lean.hung > 0.9))
			if p.edge.how: # with nothing to hold on to the player goes over the edge, and hangs there (edge.gd)
				break
		worst = mini(worst, p.health)
		if p.position.y < a.level.position.y - 1 or not a.is_roof(p.position):
			worst = -1
	check(worst > 20, "on the wrong side the player slides, but the slide never kills the player or throws the player off (%d health left at worst)" % worst)
	check(sat == 1, "and catch hold of something on the way")
	a.free()

# F has to hold, whatever else you're pressing.
func hold_tight() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	await hang(a)
	var c = a.crane
	var mine: Dictionary = c.chains.filter(func(x): return x.yours)[0]
	var near: Array = c.posts.filter(func(q): return ((q - mine.at) * Vector3(1, 0, 1)).length() < 11)
	check(near.size() >= 2 and c.chains.filter(func(x): return x.yours).all(func(x): return c.posts.any(func(q): return ((q - x.at) * Vector3(1, 0, 1)).length() < 11)), "there are posts right by both of your chains (%d)" % near.size())
	var cones: Array = c.pipes.filter(func(b): return b.has_meta("small"))
	var stood: Vector3 = cones[0].position
	p.position = a.level.position + near[0] - Vector3.UP * 1.12 - mine.way * 1.6
	p.rotation.y = atan2(-mine.way.x, -mine.way.z) # looking down the slope, and running on
	Input.action_press("forward")
	c.gives(c.chains.find(mine))
	await frames(6)
	Input.action_press("use") # a little too early, as you would
	await frames(3)
	Input.action_release("use")
	for i in 40:
		if a.lean.grip != null:
			break
		await physics_frame
	check(a.lean.grip != null, "the player runs up to a post while the chain groans and takes hold of the post")
	var held := true
	for i in 60 * 5:
		await physics_frame
		held = held and a.lean.grip != null
		if i in [30, 90, 150]: # and in your fright you hit F again
			Input.action_press("use")
		elif i in [33, 93, 153]:
			Input.action_release("use")
	check(held and a.lean.far > 25, "the grip holds the whole time, with W down and F pressed again and again")
	check(((p.position - a.level.position - near[0]) * Vector3(1, 0, 1)).length() < 1.1 and p.head.rotation.x < -0.03, "with the player's arm round the post, looking down the slope")
	check(cones.any(func(b): return not is_instance_valid(b) or b.position.distance_to(stood) > 3), "what nobody tied down slides away")
	Input.action_release("forward")
	await frames(2)
	Input.action_press("jump")
	await frames(3)
	check(a.lean.grip == null, "jump lets go")
	Input.action_release("jump")
	c.falling = {}
	await frames(60 * 6)
	# The railing in your hand breaks
	var i: int = c.rails.find(c.rails.filter(func(r): return not r.gone and r.out.dot(mine.way) < 0)[8])
	p.position = a.level.position + c.rails[i].at - c.rails[i].out * 0.5 - Vector3.UP * 0.5
	p.velocity = Vector3.ZERO
	a.lean.take(a.level.position + c.rails[i].at + Vector3.UP * 1.1)
	a.lean.far = 30.0
	c.burst(i)
	check(a.lean.grip != null and absf((a.lean.grip - a.level.position - c.rails[i].at).dot(c.rails[i].along)) > 0.95, "a railing that breaks in the player's hand leaves the player with the post beside the railing")
	a.lean.drop_hold()
	# The dead one lets go of you
	a.lean.reset()
	mine = c.chains.filter(func(x): return x.yours)[1]
	near = c.posts.filter(func(q): return ((q - mine.at) * Vector3(1, 0, 1)).length() < 11)
	p.position = a.level.position + near[0] - Vector3.UP * 1.12 + mine.way * 0.5
	p.velocity = Vector3.ZERO
	c.gives(c.chains.find(mine))
	await frames(5)
	a.lean.take(a.lean.may_grab())
	await frames(100)
	var zombie = zombie_at(a, "walker", p.position + mine.way)
	a.lean.start(zombie)
	a.lean.has_your_leg(zombie)
	await frames(10)
	check(a.lean.clutch == zombie and p.grabs.tag().contains("leg"), "a zombie has the player's leg, and the tag says so")
	zombie.hurt(1000)
	await frames(2)
	check(a.lean.clutch == null and not p.grabs.tag().contains("leg") and a.lean.grip != null, "shoot the zombie dead and the zombie is off the leg at once")
	check(a.lean.last_grip == zombie and zombie.parts, "though the zombie's hands hang on for a moment")
	await frames(50)
	check(a.lean.last_grip == null, "and then the zombie is gone")
	a.free()

# How zombies get to a floor with nothing around the floor.
func down_the_chains() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	await hang(a)
	var c = a.crane
	var mine: Dictionary = c.chains.filter(func(x): return x.yours)[0]
	var hard: Dictionary = c.chains.filter(func(x): return not x.yours)[0]
	p.position = c.middle + a.level.position
	# Any part of a chain can be hit
	p.loadout.equip(0)
	await frames(60)
	for far in [3.0, 12.0, 20.0]:
		var before: float = mine.left
		p.loadout.fill(p.weapon())
		p.velocity = Vector3.ZERO
		await frames(25)
		aim(p, a.level.position + mine.at + mine.line.normalized() * far)
		p.shots.shoot(p.weapon())
		await frames(2)
		check(mine.left < before, "your chain can be hit %d m up" % far)
	mine.left = 1.0
	# Down a chain
	var e = zombie_at(a, "walker", p.position)
	c.comes_down(e, c.chains.find(hard))
	var high: float = e.position.y
	await frames(120)
	check(e.position.y < high - 3 and e.position.y > a.level.position.y + 3 and e.rising > 0 and not e.parts, "a zombie comes down a chain, hand over hand")
	await frames(60 * 6)
	check(e.rope.is_empty() and e.rising <= 0 and e.position.y < a.level.position.y + 0.5 and e.health > 0, "and jumps off at the foot of the chain")
	e.free()
	e = zombie_at(a, "runner", p.position)
	c.comes_down(e, c.chains.find(hard))
	await frames(60)
	e.hurt(1000)
	await frames(60)
	check(is_instance_valid(e) and e.parts and e.health <= 0, "shot, the zombie falls off")
	var other = zombie_at(a, "walker", p.position)
	c.comes_down(other, c.chains.find(mine))
	await frames(40)
	c.gives(c.chains.find(mine))
	await frames(75)
	check(other.rope.is_empty() and other.parts, "and when the chain goes, a zombie on the chain goes too")
	await frames(60 * 11)
	clear(a)
	var high_up = zombie_at(a, "walker", p.position)
	c.let_fall(high_up)
	check(high_up.parts and high_up.parts[0].position.y > a.level.position.y + 15, "some are dropped from the arm")
	for i in 60 * 25:
		await physics_frame
		if not is_instance_valid(high_up) or not high_up.parts:
			break
	check(is_instance_valid(high_up) and high_up.health > 0 and high_up.position.y < a.level.position.y + 1 and not high_up.parts, "and get up again")
	# Every zombie that comes from now on uses the new ways
	clear(a)
	var ways := {}
	for n in 80:
		a.spawn_enemy()
		var one = get_nodes_in_group("enemies")[-1]
		ways["rope" if one.rope else "arm" if one.parts else "edge" if one.vaults else "hatch"] = true
		one.free()
	check(ways.size() == 3 and not ways.has("edge"), "down a chain, from the arm, or up through a hatch, and never out of thin air %s" % [ways.keys()])
	a.free()

# Everybody's dead, in the middle of something.
func and_home() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	await hang(a)
	var c = a.crane
	var mine: Dictionary = c.chains.filter(func(x): return x.yours)[0]
	var mid: Vector3 = c.middle + a.level.position
	p.position = mid - mine.way * 4
	for k in 6:
		zombie_at(a, "walker", mid + mine.way * (9 + k % 2) + mine.way.cross(Vector3.UP) * (k - 2.5))
	a.alive = 6
	a.timer = 0
	var cash: int = a.cash
	c.gives(c.chains.find(mine))
	var said := ""
	var paid_early := 0 # a crate that slides along may kill a zombie
	for i in 60 * 14:
		await physics_frame
		if c.falling and c.falling.t > 4.0: # every zombie that held on
			for e in get_nodes_in_group("enemies"):
				if e.health > 0 and e.position.y > a.level.position.y - 2:
					a.slay(e)
		if c.falling and c.falling.t < minf(c.falling.ends, 4.0): # zombies that held on are paid for above
			paid_early = maxi(paid_early, a.cash - cash)
		if a.hud.banner.contains("WENT DOWN"):
			said = a.hud.banner
		if c.mood == "comes":
			break
	check(c.mood == "comes" and c.falling.is_empty() and said != "" and not a.next, "when all the zombies go down at once the floor is brought up first, and the banner says how many (%s)" % said)
	var paid: int = a.cash + p.edge.owed - cash # the player may hang at the edge too, and then the money waits for the player
	check(paid_early * 2 < paid, "the player is paid when the fall is over ($%d of $%d before that)" % [paid_early, paid])
	# Too late to shoot anything now
	mine = c.chains.filter(func(x): return x.yours)[1]
	mine.left = 0.05
	c.strain(c.chains.find(mine), 1.0, a.level.position + mine.at)
	check(mine.state == "holds" and a.is_cleared(), "on the way home the other chain holds, and the fight is over")
	var box: Array = get_nodes_in_group("shops").filter(func(s): return s.kind == "box")
	check(box.all(func(s): return s.blocked() != ""), "so the mystery box stays shut")
	var jumped := 0.0
	for i in 60 * 8:
		await physics_frame
		jumped = maxf(jumped, rad_to_deg(a.lean.tip.distance_to(a.lean.tip_was)))
		if c.mood == "lands":
			break
	check(c.mood == "lands" and jumped < 3 and a.mast.winch != null and a.mast.winch.links == c.links, "the floor lands, nothing jumps, and the winch has the chains")
	await winched_away(a)
	check(await gone_with_the_crane(a), "and the crane goes down again with everything on the hook, once a floor needs the room")
	a.free()
	# A chain that groans as the last one dies, and you dying on the way home
	a = await new_game()
	await hang(a)
	c = a.crane
	mine = c.chains.filter(func(x): return x.yours)[0]
	c.gives(c.chains.find(mine))
	a.alive = 0
	a.timer = 0
	await frames(90)
	check(c.mood == "comes" and c.falling.is_empty() and mine.state == "holds", "a chain that was about to go holds after all")
	var score: int = a.score
	a.player.god = false
	a.player.safe = 0
	a.player.health = 1
	a.player.hurt(50, a.player.position + Vector3.RIGHT)
	await frames(60 * 12)
	check(a.over and a.next == null and a.score == score, "and if you die on the way home nobody clears the floor for you")
	a.free()
	# The floor before the crane floor
	a = await new_game()
	a.go_to_floor(6)
	await frames(30)
	check(is_instance_valid(a.mast) and a.mast.number == 7, "the crane waits beside the tower one floor before")
	a.to_spawn = 0
	a.goal = null
	a.slay_all()
	await frames(60 * 8) # until the crane is up
	if not a.next:
		a.floor_cleared()
	await frames(60 * 3)
	c = a.next.get_node("crane")
	var off := 0.0
	var seen := 0
	for i in 60 * 7:
		await physics_frame
		if c.rigging.visible:
			seen += 1
			off = maxf(off, (c.rigging.global_position + c.middle + Vector3.UP * c.HOOK).distance_to(a.mast.ring()))
	check(seen > 60 and off < 0.4 and c.rigging.position == Vector3.ZERO and a.mast.aside == 0, "and the hook comes over to the next floor on the cable of the crane (%d steps, %.2f m off)" % [seen, off])
	a.free()

# What the crane does with the chains, from the blow with which the floor lands (winch.gd). One chain broke in the fight.
func winched_away(a) -> void:
	var m = a.mast
	var w = m.winch
	var p = a.player
	var loose := 0.0 # metres between the end of the cable and the block
	var over := 0.0 # how much higher than allowed the hook was, seen from the arm
	var fastest := 0.0 # metres that a piece of a chain moved in one step
	var stretched := 1.0
	var drags := 0
	var nearest := INF # to the player, who stands in the middle of the floor
	var inside := 0 # steps in which something of the load was in the next floor or over the stairs
	var opened := []
	var cleared_at := 0.0
	var l = w.links
	stand_at(a, p, a.crane.middle + a.level.position + Vector3(3, 0, 2))
	var foot: Vector3 = p.position
	for i in 60 * 45:
		if cleared_at == 0 or w.t < cleared_at + 2:
			await physics_frame
		else: # the rest of the game needn't wait along
			w.step()
		if w.still:
			break
		var top: Vector3 = m.arm.transform * Vector3(0, 0, -m.reach)
		w.show_at(1.0)
		loose = maxf(loose, (m.arm.transform * m.cable.transform * Vector3.DOWN).distance_to(w.carrier.transform * Vector3(0, m.BLOCK, 0)))
		over = maxf(over, w.hook.y - (top.y - 4.0))
		opened.append(l.chains.filter(func(x): return x.free).size())
		var area := Rect2(a.Floors.area(a.tower_seed, 8).grow(-1))
		for x in l.chains:
			drags += int(x.free and l.at[l.foot(x)].y < w.ground + 0.3)
			for k in range(x.first, l.foot(x) + 1):
				var at: Vector3 = l.at[k]
				fastest = maxf(fastest, at.distance_to(l.was[k]))
				if k > x.first and x.free:
					stretched = maxf(stretched, at.distance_to(l.at[k - 1]) / x.piece)
				if at.y < foot.y + 1.8 and at.y > foot.y + 0.6 and x.free and w.t > x.opens + 0.3:
					nearest = minf(nearest, Vector2(at.x - p.position.x, at.z - p.position.z).length())
				if a.next and area.has_point(Vector2(at.x, at.z) / a.CELL):
					inside += 1
		if a.next and cleared_at == 0:
			cleared_at = w.t
	check(opened[0] == 1 and opened.has(2) and opened.has(3) and opened[-1] == 4, "the shackles burst open one after the other")
	check(loose < 0.02 and over <= 0, "the hook always hangs on the cable, and well under the arm (%.3f m apart, %.1f m)" % [loose, -over])
	check(fastest < 0.65 and stretched < 1.9, "no piece of a chain jumps further than a link in a step (%.2f m), and none is torn long (%.2f)" % [fastest, stretched])
	check(drags > 60 and nearest > 0.5, "the ends drag over the floor (%d steps), and round the player (%.1f m)" % [drags, nearest])
	check(cleared_at > 0 and cleared_at < 14 and inside == 0, "the next floor comes once there's room (%.1f s), and no chain is ever in the next floor (%d)" % [cleared_at, inside])
	check(w.still and not w.is_physics_processing() and not w.is_processing(), "after %.0f seconds nothing is worked out any more" % w.t)
	var places := func() -> Array:
		return l.chains.map(func(x): return x.mesh.multimesh.get_instance_transform(9)) + [m.global_transform, m.arm.global_transform, m.cable.global_transform, m.drum.global_transform, w.carrier.global_transform, w.lamp.global_transform]
	var were: Array = places.call()
	await frames(90)
	check(places.call() == were and w.is_visible_in_tree(), "and the load hangs there and doesn't move by a hair")
	var beside: float = m.gap(m.ground(a.tower_seed, 8), w.hook - a.city.middle)
	check(beside > 6 and beside < 40, "beside the tower, where the player sees the load (%.0f m)" % beside)

# Chains that broke in the fight hang from the hook, and the rest lies on the floor in loops (links.gd). Links went through links, and piled up in one spot (the user, 2026-12-29).
func in_loops() -> void:
	var a: Node3D = await new_game()
	await hang(a)
	var c = a.crane
	var l = c.links
	var p = a.player
	p.god = true
	stand_at(a, p, c.middle + a.level.position + Vector3(10, 0, 9))
	c.leans = [Vector3.RIGHT, 0.01]
	# Piles of girders where the chains come down: links lay a quarter of a metre deep in the piles (the user, 2026-12-29)
	var under: Vector2i = a.cell_of(c.middle)
	var piles := []
	for k in 25:
		var cell := under + Vector2i(k % 5 * 2 - 4 + k / 5 % 2, k / 5 * 2 - 4)
		if a.map.get(cell) == ".":
			a.map[cell] = "c"
			piles.append([a.cell_center(cell.x, cell.y) + Vector3.UP * 0.6, Vector3(2, 1.2, 2)])
	a.hard(a.level, piles)
	await frames(2)
	for x in c.chains:
		if x.yours:
			x.state = "gone"
			c.breaks_off(x)
	var secs := 0.0
	var deepest := [0.0]
	while not l.asleep and secs < 15:
		await physics_frame
		secs += 1 / 60.0
		if int(secs * 60) % 20 == 0:
			var now := sinks_in(a, l)
			if now[0] > deepest[0]:
				deepest = now
	check(l.asleep, "two broken chains lie still after %.1f seconds" % secs)
	var rests := sinks_in(a, l)
	var on_piles := Array(l.at).filter(func(at: Vector3) -> bool: return at.y > 1.3 and at.y < 1.6).size()
	check(piles.size() > 12 and on_piles > 2 and rests[0] < 0.05 and deepest[0] < 0.15, "the chains lie on the piles and never in the piles: %d links on top, %.0f cm deep at rest, %.0f cm on the way %s" % [on_piles, rests[0] * 100, deepest[0] * 100, deepest])
	var closest: Array = closest_links(l)
	check(closest[0] > 0.15, "no link lies in another link: the closest two are %.2f m apart %s" % closest)
	var lie: Array = Array(l.at).filter(func(at: Vector3) -> bool: return at.y < 1.6)
	var middle: Vector3 = lie.reduce(func(sum: Vector3, at: Vector3) -> Vector3: return sum + at, Vector3.ZERO) / lie.size()
	var wide: float = lie.map(func(at: Vector3) -> float: return (at - middle).length()).max()
	check(lie.size() > 12 and lie.all(func(at: Vector3) -> bool: return at.y > 0.1) and wide > 1.0, "%d links lie on the floor and on the piles, %.1f m around" % [lie.size(), wide])
	var were: PackedVector3Array = l.at.duplicate()
	await frames(120)
	check(l.asleep and l.at == were, "and the chains cost nothing while the chains lie there")
	var low: int = range(l.at.size()).filter(func(i: int) -> bool: return l.at[i].y > 1.0 and l.at[i].y < 2.0)[0]
	c.shot(null, l.at[low] + a.level.position + (l.at[low] + a.level.position - p.camera.global_position).normalized() * 3, 90)
	check(not l.asleep, "a shot wakes the chains")
	await frames(20)
	check(l.at[low].distance_to(were[low]) > 0.05, "and swings the links away (%.2f m)" % l.at[low].distance_to(were[low]))
	secs = 0
	while not l.asleep and secs < 15:
		await physics_frame
		secs += 1 / 60.0
	closest = closest_links(l)
	check(l.asleep and closest[0] > 0.15, "and the chains come to rest again after %.1f seconds (%.2f m) %s" % ([secs] + closest))
	a.free()

# How deep the chains lie in what stands on the floor: [metres, where]. Every link is looked at in 45 places.
func sinks_in(a, l) -> Array:
	var space: PhysicsDirectSpaceState3D = a.get_world_3d().direct_space_state
	var asks := PhysicsPointQueryParameters3D.new()
	asks.collision_mask = a.SOLID
	var worst := [0.0, Vector3.ZERO]
	for x in l.chains:
		var side: Vector3 = x.side.rotated(Vector3.UP, l.turn)
		for i in x.links if x.free else 0:
			var from: Vector3 = l.at[x.first + i]
			var way: Vector3 = from.direction_to(l.at[x.first + i + 1])
			side = side - way * side.dot(way)
			side = side.normalized() if side.length() > 0.1 else way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
			if from.y > 4.5:
				continue
			var up := way.cross(side)
			var link := Transform3D(Basis(up, -side, way) if i % 2 else Basis(side, up, way), (from + l.at[x.first + i + 1]) / 2 + a.level.position) # as show_at in links.gd draws the link
			for k in 45:
				asks.position = link * (Vector3(k % 3 - 1, k / 3 % 3 - 1, (k / 9 - 2) / 2.0) * Vector3(0.24, 0.07, 0.3))
				if asks.position.y < a.level.position.y + 0.02:
					continue
				for hit: Dictionary in space.intersect_point(asks, 4):
					var on: Node3D = hit.collider.shape_owner_get_owner(hit.collider.shape_find_owner(hit.shape))
					if on.shape is BoxShape3D and on.global_basis.y.y > 0.95: # not the chains that still hold
						var in_box: Vector3 = on.shape.size / 2 - (on.global_transform.affine_inverse() * asks.position).abs()
						var deep: float = in_box[in_box.min_axis_index()]
						if deep > worst[0]:
							worst = [deep, asks.position - a.level.position, on.shape.size, on.global_position - a.level.position]
	return worst

# The two links that lie closest to each other, but for neighbours: [how far apart, which].
func closest_links(l) -> Array:
	var all := []
	for x in l.chains:
		for i in range(x.first, l.foot(x)):
			all.append([(l.at[i] + l.at[i + 1]) / 2, i])
	var best := [INF, []]
	for i in all.size():
		for j in range(i + 2, all.size()):
			var far: float = all[i][0].distance_to(all[j][0])
			if far < best[0] and all[j][1] - all[i][1] > 1:
				best = [far, [all[i][1], all[j][1]]]
	return best

func gone_with_the_crane(a) -> bool:
	var m = a.mast
	var w = m.winch
	var lasts: int = range(8, 11).filter(func(n): return a.Mast.still_up(a.tower_seed, n) == 7).size()
	for n in range(8, 8 + lasts):
		a.wave = n
		a.Mast.looks_ahead(a)
		await frames(20)
		check(a.mast == m and not m.goes and w.visible, "on floor %d the crane and the chains are still there" % n)
	a.wave = 8 + lasts
	a.Mast.looks_ahead(a)
	await frames(60 * 9)
	return not is_instance_valid(m) and not is_instance_valid(w)

# Which side the crane stands on. Every floor reaches out to another side, and the mast went right through some floors (2026-12-29).
func crane_has_room(a) -> void:
	var Mast = a.Mast
	var F = a.Floors
	var bad := []
	var seen := 0
	for tower in range(1, 60):
		for n in range(7, 20):
			if F.plan_of(tower, n) == "crane":
				seen += 1
				var p: Dictionary = Mast.plan(tower, n)
				var load_at: Vector3 = p.at + (-p.at).rotated(Vector3.UP, p.turn)
				if Mast.gap(Mast.ground(tower, n), p.at) < 2 or Mast.grounds(tower, n + 1).any(func(r): return Mast.gap(r, p.at) < 2 or Mast.gap(r, load_at) < 7):
					bad.append([tower, n])
	check(bad.size() * 25 < seen, "mast and chains are clear of the floors around, whichever floor the player takes (%d of %d are not) %s" % [bad.size(), seen, bad.slice(0, 4)])

# The dead keep the floor leaning, without a corner that goes down. An enemy wedged between the railing and the block of a chain stayed there for good, and a brute held on to the
# floor for as long, so the fight never ended (one run in thirty, 2026-12-29).
func weighed_down() -> void:
	var a: Node3D = await new_game()
	a.tower_seed = 31
	var p = a.player
	p.god = true
	await hang(a)
	a.crane.leans = [Vector3(1, 0, 1), 14.5]
	var up: Vector3 = a.cell_center(4, 4) + Vector3.UP * (a.level.position.y + 0.05)
	p.position = up
	var wedged = zombie_at(a, "spitter", Vector3(35.5, 0, 32.4))
	var brute = zombie_at(a, "brute", Vector3(29.0, 0, 28.0))
	var from: Vector3 = brute.position
	var steep := 0.0
	var out := 0.0
	var walked := 0.0
	for i in 60 * 24:
		p.position = up
		p.velocity = Vector3.ZERO
		await physics_frame
		steep = maxf(steep, a.lean.far)
		if is_instance_valid(wedged): # now and then an enemy goes over the edge, and that is out of the corner, too
			out = maxf(out, wedged.position.distance_to(Vector3(35.5, a.level.position.y, 32.4)))
		if is_instance_valid(brute):
			walked = maxf(walked, brute.position.distance_to(from))
	check(steep > 13 and out > 3 and walked > 3, "on a floor that only leans, every enemy comes: out of the corner (%.1f m), and the brute too (%.1f m), at %.1f degrees" % [out, walked, steep])
	a.free()

func in_mid_reload() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	p.god = true
	await hang(a)
	var c = a.crane
	var mine: Array = c.chains.filter(func(x): return x.yours)
	var mid: Vector3 = c.middle + a.level.position
	p.position = mid
	for k in 6:
		zombie_at(a, ["walker", "brute", "spitter", "floater", "gargoyle", "crow"][k], mid + mine[0].way * (3 + k) + Vector3(k % 3, 0, 0))
	var cold = zombie_at(a, "walker", mid + mine[0].way * 2)
	cold.chill(2.0, 0, 50)
	a.hatch(cold) # a parasite
	c.gives(c.chains.find(mine[0]))
	await frames(70)
	a.power_up("nuke")
	await frames(60 * 3)
	c.gives(c.chains.find(mine[1])) # while the other one is still down
	await frames(60 * 14)
	check(c.falling.is_empty() and a.lean.far < 20 and p.fall.how == "", "a KABOOM, a parasite, ice and both chains at once, and the floor comes to rest (%.1f degrees)" % a.lean.far)
	check(a.is_roof(p.position) and absf(p.position.y - a.level.position.y) < 0.3, "with the player on the floor")
	for id in ["mech"]: # the iron coffin
		p.kit.add(id)
	a.lean.to(Vector3.RIGHT, 24, 13.0)
	c.leans = [Vector3.RIGHT, 24]
	await frames(60 * 3)
	stand_at(a, p, mid) # you may hang from the edge by now
	p.health = 1
	p.god = false
	p.safe = 0
	p.hurt(50, p.position + Vector3.RIGHT)
	await frames(5)
	check(p.last.how == "drags" and p.last.goal.what == "edge", "zombies kill the player on the crane floor as well, and drag the player to the edge")
	p.last.stops()
	p.health = 0
	a.game_over()
	await frames(60 * 4)
	check(a.lean.shows == 0 and a.city.outside.is_equal_approx(Transform3D.IDENTITY), "and from your grave the city stands straight")
	a.free()
	await frames(2)
	check(PhysicsServer3D.area_get_param(root.world_3d.space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR).is_equal_approx(Vector3.DOWN), "the next game falls straight down")
	# A friend who comes later sees the floor as the floor is.
	a = await new_game()
	await hang(a)
	c = a.crane
	c.snap(c.chains.find(c.chains.filter(func(x): return x.yours)[0]))
	c.burst(4)
	c.burst(9)
	await frames(60)
	var told: Array = c.about()
	var bytes := var_to_bytes(told)
	a.go_to_floor(7)
	a.crane.catch_up(bytes_to_var(bytes))
	check(a.crane.about().slice(2) == told.slice(2) and a.crane.mood == "hangs", "what a friend is told about the crane is all there is to know")
	a.crane.catch_up([1, 2])
	a.crane.catch_up([2, NAN, [1, 2, "x", 4], 9, 0.0, Vector3.INF, ["a", -4, 900], Vector3.ZERO])
	await frames(30)
	check(a.lean.tip.is_finite(), "and nonsense does nothing")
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

# --- The way down (collapse.gd) ---

func release() -> void:
	for key: String in ["forward", "sprint", "left", "right", "shoot", "dodge", "jump", "melee"]:
		Input.action_release(key)

# Runs like a player who sees the lamps: the way the lamps go, looking where the lamps go.
func run_down(a, p, most := 60 * 150) -> Dictionary:
	var said := {steps = 0, floors = {}, stuck = 0, deepest = 0.0, kinds = {}, wrong = 0, kept = []}
	a.hud.keep_out = func(n: int) -> void: said.kept.append(n) # not in the settings, which the other suites use at the same time
	a.hud.keep_best = func() -> void: pass
	var was: Vector3 = p.position
	var still := 0
	while a.collapse and a.collapse.how in ["run", "slide"] and not a.over and said.steps < most:
		said.steps += 1
		var c = a.collapse
		if c.how == "run" and a.wave in c.plans:
			said.floors[a.wave] = said.floors.get(a.wave, 0) + 1
			var plan: Dictionary = c.plans[a.wave]
			var here: Vector2i = a.cell_of(p.position)
			var goal: Vector3 = p.position
			if here in plan.dist:
				var w: Dictionary = plan.ways[plan.whose[here]]
				said.kinds[w.kind] = said.kinds.get(w.kind, 0) + 1
				var best := here
				for way: Vector2i in a.Floors.WAYS:
					if plan.dist.get(here + way, 999) < plan.dist[best]:
						best = here + way
				goal = a.cell_center(best.x, best.y)
				if best == here:
					goal = w.at + Vector3(0, 0, -1) if w.kind == "out" else a.cell_center(here.x, here.y) + Vector3(c.towards(w, here).x, 0, c.towards(w, here).y) * 6
			elif here in plan.blocked: # on the stairs, or falling
				for w: Dictionary in plan.ways:
					if w.cells.has_point(here):
						goal = p.position + Vector3(w.way.x, 0, w.way.y) * 3
			else:
				for near: Vector2i in a.Collapse.around(Rect2i(here, Vector2i.ONE)):
					if near in plan.dist:
						goal = a.cell_center(near.x, near.y)
			if goal.distance_to(p.position) > 0.1 and p.is_on_floor():
				p.rotation.y = atan2(p.position.x - goal.x, p.position.z - goal.z)
				p.camera.rotation.x = 0
			Input.action_press("forward")
			Input.action_press("sprint")
			still = still + 1 if p.position.distance_to(was) < 0.01 else 0
			if still in range(20, 24) or p.edge.how == "hangs" and still % 20 < 10: # over a crate, or back up over the edge
				Input.action_press("jump")
			else:
				Input.action_release("jump")
			said.stuck = maxi(said.stuck, still)
			if p.edge.how == "hangs" and still % 60 == 30 and a.wave > 1: # the zombies don't let the player up
				Input.action_press("dodge")
			else:
				Input.action_release("dodge")
			if said.floors[a.wave] == 60 * 9: # by now anybody would have been down
				print("SLOW on floor %d at %s, cell %s, wants %s, %s, edge '%s', fall '%s'" % [a.wave, p.position, here, goal, a.Floors.theme(a.tower_seed, a.wave).name, p.edge.how, p.fall.how])
			said.wrong += int(p.position.y < a.floor_y(a.wave) - 9)
		was = p.position
		await physics_frame
	release()
	return said

var on_stairs := false
var searching := 0 # steps since the bot last saw a zombie
var was_at := Vector3.ZERO
var held_up := 0 # steps the bot walked against something, and below 0 the steps the bot still goes aside
var aside := "left"

# One step of a bot that shoots the nearest zombie in sight in the head, and goes up when the stairs are there.
func play(a, i: int) -> void:
	var p = a.player
	for k in 3: # a zombie sent the bot over the edge: up, or the zombie down
		var key: String = ["jump", "use", "melee"][k]
		if p.edge.hangs() and i % 12 == k * 4:
			Input.action_press(key)
		elif Input.is_action_pressed(key):
			Input.action_release(key)
	if p.edge.how:
		Input.action_release("shoot")
		return
	if a.next:
		Input.action_release("shoot")
		var foot := stairs_foot(a, a.wave)
		var up: int = a.stairs_of(a.wave).up
		for c: Vector2i in a.cells_of(a.stairs_of(a.wave).cells): # go around the stairs, not under the stairs. On a rig as well, where the bot once walked under the steps and out again for ever
			a.in_the_way(a.cell_center(c.x, c.y))
		var off := Vector2(p.position.x - foot.x, p.position.z - foot.z).length()
		on_stairs = off < 0.6 or on_stairs and (off < 2.5 or p.position.y > a.floor_y(a.wave) + 0.4) # pushed off the steps, the bot walked to and fro under the steps for ever
		var goal := foot
		var steps: Rect2i = a.stairs_of(a.wave).cells
		var here: Vector2i = a.cell_of(p.position)
		if i % 60 == 0: # what stands around the first step is on no map, and the bot walked against the headstones
			for stand: Node3D in get_nodes_in_group("shops"):
				for corner: Vector3 in [Vector3(0.6, 0, 0.6), Vector3(0.6, 0, -0.6), Vector3(-0.6, 0, 0.6), Vector3(-0.6, 0, -0.6)]:
					if a.cell_of(stand.global_position + corner) not in [a.cell_of(foot), here]:
						a.in_the_way(stand.global_position + corner)
		if on_stairs:
			goal = foot + Vector3(0, 0, up * a.CELL * 8)
		elif steps.has_point(here) and absf(p.position.z - foot.z) > 3 and p.position.y < a.floor_y(a.wave) + 0.4: # the stairs came down over the bot: out at the side first. The way to the foot begins outside, and the bot once walked against the low end of the ramp from below for ever
			var out: int = steps.end.x if here.x * 2 >= steps.position.x + steps.end.x - 1 else steps.position.x - 1
			if a.map.get(Vector2i(out, here.y), " ") != ".":
				out = steps.end.x + steps.position.x - 1 - out
			goal = a.cell_center(out, here.y)
		else:
			var route: Array = a.path(p.position, foot + Vector3.UP * a.floor_y(a.wave), true) # up here, not on a walkway below, and not under the low end of a ramp, where the bot would push on for ever
			if route.size() > 1:
				goal = a.cell_center(route[1].x, route[1].y)
		aim(p, Vector3(goal.x, p.camera.global_position.y, goal.z))
		if held_up >= 0: # the coffins and machines that come up then aren't on any map: the bot walked into a coffin until the bot's time was over
			held_up = held_up + 1 if p.position.distance_to(was_at) < 0.02 else 0
			if held_up > 20:
				held_up = -40
				aside = ["left", "right"].pick_random()
				Input.action_press(aside)
				Input.action_release("forward")
		else:
			held_up += 1
			if held_up == 0:
				Input.action_release(aside)
		was_at = p.position
		if held_up >= 0:
			Input.action_press("forward")
		return
	if held_up < 0:
		Input.action_release(aside)
	held_up = 0
	on_stairs = false
	Input.action_release("forward")
	var target = null
	for e in get_nodes_in_group("enemies"):
		var eye: Vector3 = p.camera.global_position
		if a.ray(eye, e.position + Vector3.UP * (0.4 if e.crawling else 1.45), a.WORLD).is_empty() \
			and (target == null or e.position.distance_to(p.position) < target.position.distance_to(p.position)):
			target = e
	searching = 0 if target else searching + 1
	if searching > 60 * 3: # no zombie comes in here, so the bot goes and looks for zombies
		var nearest = null
		for e in get_nodes_in_group("enemies"):
			if e.rising <= 0 and (nearest == null or e.position.distance_to(p.position) < nearest.position.distance_to(p.position)):
				nearest = e
		var route: Array = a.path(p.position, nearest.position, true) if nearest else []
		if route.size() > 1:
			var next_to: Vector3 = a.cell_center(route[1].x, route[1].y)
			aim(p, Vector3(next_to.x, p.camera.global_position.y, next_to.z))
			Input.action_press("forward")
	if target:
		aim(p, target.position + Vector3.UP * (0.4 if target.crawling else 1.45) if not target.giant else target.middle()) # the head, which shows over crates
		# Clicks, because the pistol needs clicks.
		if i % 12 < 6:
			Input.action_press("shoot")
		else:
			Input.action_release("shoot")
	else:
		Input.action_release("shoot")

# --- Dodging at the last moment, and pushing zombies over the edge ---

# A zombie strikes at the player, and the player dodges that many seconds before the blow lands. Returns the zombie.
func dodge_blow(a, p, kind: String, before: float, move: Vector2, at := Vector3(18, 0, 8), others := []):
	stand_at(a, p, at)
	p.stamina = 1.0
	p.dodging = 0.0
	var e = dummy(a, at + Vector3(0, 0, 1.5 if kind != "brute" else 1.9), kind)
	e.max_health = 100
	e.health = 100
	e.rotation.y = 0
	e.sees = true
	for o in others:
		o.reparent(a.game) # the other zombies have been made after everybody was cleared away
	await frames(2)
	e.attack = 0.0
	for i in 90:
		await physics_frame
		if e.strike < e.wind_up and e.wind_up + 0.06 - e.strike <= before:
			break
	p.dodge(move)
	return e

func slips() -> void:
	var a: Node3D = await new_game(true)
	a.timer = INF
	a.start_wave()
	a.timer = INF
	a.to_spawn = 0
	var p = a.player
	clear(a)
	# Shamblers run on after the shamblers' own hands, and take another zombie along.
	var e = await dodge_blow(a, p, "walker", 0.12, Vector2.RIGHT)
	var from: Vector3 = e.position
	check(e.upset != null, "dodge just before a blow lands, and the zombie goes on without the player")
	var behind = dummy(a, Vector3(18, 0, 5.6))
	behind.max_health = 100
	behind.health = 100
	var flew := false
	for i in 70:
		await physics_frame
		flew = flew or not behind.parts.is_empty()
	check(p.health == 100, "without touching you")
	check(flew and behind.health < 80, "a zombie behind the player takes the blow and goes down (%d left)" % behind.health)
	check(from.z - e.position.z > 1.2, "and the striking zombie lies there too (%.1f m on)" % (from.z - e.position.z))
	e = await dodge_blow(a, p, "walker", 0.12, Vector2.RIGHT)
	from = e.position
	await frames(60)
	check(from.z - e.position.z > 2.2 and from.z - e.position.z < 5.0 and (e.parts or e.rouse), "with nobody in the way the zombie falls face down a few metres on (%.1f m)" % (from.z - e.position.z))
	await frames(240)
	check(is_instance_valid(e) and e.health > 0 and e.parts.is_empty() and not e.upset and e.body.rotation == Vector3.ZERO, "and gets up again")
	e = await dodge_blow(a, p, "walker", 0.4, Vector2.RIGHT)
	check(e.upset == null, "too early is only a dodge")
	await frames(40)
	e = await dodge_blow(a, p, "walker", 0.12, Vector2.DOWN)
	var least := INF
	for i in 60:
		await physics_frame
		least = minf(least, Vector2(e.position.x - p.position.x, e.position.z - p.position.z).length())
	check(least > 0.5 and p.health == 100, "step back, and the zombie goes by beside the player (%.1f m)" % least)
	stand_at(a, p, Vector3(18, 0, 8))
	p.rotation.y = 0 # your back is turned
	p.stamina = 1.0
	e = dummy(a, Vector3(18, 0, 9.4))
	e.sees = true
	await frames(2)
	e.attack = 0.0
	for i in 90:
		await physics_frame
		if e.strike < e.wind_up and e.wind_up + 0.06 - e.strike <= 0.28:
			break
	p.dodge(Vector2.RIGHT)
	check(e.upset != null, "the dodge works against a zombie behind the player, with a little more time, because the player only hears that zombie")
	# Runners leave the floor.
	e = await dodge_blow(a, p, "runner", 0.12, Vector2.RIGHT, Vector3(18, 0, 14))
	from = e.position
	var high := 0.0
	for i in 80:
		await physics_frame
		high = maxf(high, e.position.y)
	check(from.z - e.position.z > 6 and p.health == 100, "a runner dives past you, absurdly far (%.1f m)" % (from.z - e.position.z))
	await frames(200)
	check(is_instance_valid(e) and e.parts.is_empty() and not e.soft and e.ram == 0, "and gets up from that as well")
	e = await dodge_blow(a, p, "runner", 0.12, Vector2.RIGHT, Vector3(18, 0, 14))
	var row := [dummy(a, Vector3(18, 0, 11)), dummy(a, Vector3(18.2, 0, 9))]
	for o in row:
		o.max_health = 100
		o.health = 100
	await frames(70)
	check(row.all(func(o) -> bool: return o.health < 60), "through everybody on the way (%s)" % [row.map(func(o): return o.health)])
	# The upgrades for the dodge
	p.perks.assign(["dance"])
	e = await dodge_blow(a, p, "walker", 0.12, Vector2.RIGHT, Vector3(18, 0, 14))
	from = e.position
	await frames(80)
	check(from.z - e.position.z > 6, "Last Dance: with the player's hand in the back any zombie flies like that (%.1f m)" % (from.z - e.position.z))
	p.perks.clear()
	# Acid
	stand_at(a, p, Vector3(18, 0, 8))
	p.stamina = 1.0
	behind = dummy(a, Vector3(18, 0, 5))
	behind.max_health = 100
	behind.health = 100
	var orb = a.Orb.new()
	orb.arena = a
	orb.position = p.position + Vector3(0, 1.25, 1.3)
	orb.aim(p.position + Vector3.UP * 1.25, 6.5)
	a.game.add_child(orb)
	await frames(2)
	p.dodge(Vector2.RIGHT)
	await frames(60)
	check(p.health == 100 and behind.health < 80, "acid the player slips past burns a zombie behind the player (%d left)" % behind.health)
	# A parasite
	stand_at(a, p, Vector3(18, 0, 8))
	p.stamina = 1.0
	p.bare = 99.0
	behind = dummy(a, Vector3(18.2, 0, 5.4))
	behind.max_health = 100
	behind.health = 100
	var bug = a.Leech.new()
	bug.arena = a
	bug.position = Vector3(18, 0, 10.6)
	a.game.add_child(bug)
	a.alive += 1
	bug.rising = 0
	bug.attack = 0.0
	for i in 200:
		await physics_frame
		if bug.flying and bug.leaping:
			break
	await frames(4)
	p.dodge(Vector2.RIGHT)
	var rode := false
	for i in 260:
		await physics_frame
		rode = rode or is_instance_valid(bug) and bug.eats > 0
		if rode and (not is_instance_valid(behind) or behind.health <= 0):
			break
	check(rode and p.leech == null and p.health == 100, "a parasite that misses the player's face lands on a zombie's face")
	check(not is_instance_valid(behind) or behind.health <= 0, "and eats the zombie")
	await frames(60)
	check(is_instance_valid(bug) and bug.health > 0 and bug.eats == 0 and bug.prey == null, "then the parasite is back for the player")
	clear(a)
	bug = a.Leech.new()
	bug.arena = a
	bug.position = Vector3(18, 0, 10.6)
	a.game.add_child(bug)
	bug.rising = 0
	await frames(3)
	var gone = dummy(a, Vector3(18, 0, 6))
	bug.flying = true
	bug.leaping = true
	bug.velocity = Vector3(0, 2, -7)
	bug.misses()
	check(bug.prey == gone, "a parasite that goes for a zombie")
	gone.position.x += 5
	await frames(90)
	check(bug.prey == null and not bug.missed, "and misses the zombie too goes for anybody again")
	# A brute
	e = await dodge_blow(a, p, "brute", 0.15, Vector2.RIGHT, Vector3(18, 0, 10))
	from = e.position
	behind = dummy(a, Vector3(18, 0, 7.2))
	behind.max_health = 100
	behind.health = 100
	await frames(90)
	check(p.health == 100 and behind.health <= 0, "a brute goes after the brute's own fist, over any zombie there")
	check(from.z - e.position.z > 2.4 and not e.headlong, "further than when the brute only misses (%.1f m)" % (from.z - e.position.z))
	# Crates, walls and the edge, on a real floor
	a.Floors.made.clear() # with the floor's walls again
	a.free()
	a = await new_game()
	a.start_wave()
	a.timer = INF
	a.to_spawn = 0
	p = a.player
	a.go_to_floor(2)
	a.timer = INF
	a.to_spawn = 0
	await frames(5)
	var crate := lane(a, "c")
	e = await strikes_towards(a, p, "runner", crate[0] - crate[1] * 4.4, crate[1])
	await frames(60)
	check(a.map[a.cell_of(crate[0])] == "." and (e.position - crate[0]).dot(crate[1]) > -0.3, "a runner goes straight through a crate")
	crate = lane(a, "c")
	e = await strikes_towards(a, p, "brute", crate[0] - crate[1] * 2.6, crate[1])
	await frames(70)
	check(a.map[a.cell_of(crate[0])] == "." and (e.position - crate[0]).dot(crate[1]) > -1.0, "a brute goes through a crate as well (%.1f m past the crate)" % (e.position - crate[0]).dot(crate[1]))
	var wall := lane(a, "#")
	e = await strikes_towards(a, p, "runner", wall[0] - wall[1] * 4.4, wall[1])
	e.max_health = 100
	e.health = 100
	await frames(60)
	check(not is_instance_valid(e) or e.health < 50, "and head first into a wall")
	a.go_to_floor(1)
	a.timer = INF
	a.to_spawn = 0
	await frames(5)
	var rim := lane(a, " ")
	e = await strikes_towards(a, p, "runner", rim[0] - rim[1] * 3.6, rim[1])
	var cash: int = a.cash
	for i in 200:
		await physics_frame
		if not is_instance_valid(e):
			break
	check(not is_instance_valid(e) and a.cash > cash, "and over the parapet")
	e = await strikes_towards(a, p, "walker", rim[0] - rim[1] * 2.5, rim[1])
	var teetered := false
	for i in 60:
		await physics_frame
		teetered = teetered or is_instance_valid(e) and e.upset is Brink
	check(teetered, "a shambler runs up against the edge and hangs there")
	e = await strikes_towards(a, p, "brute", rim[0] - rim[1] * 2.2, rim[1])
	teetered = false
	for i in 90:
		await physics_frame
		teetered = teetered or e.teeter > 0
	check(teetered, "and so does a brute")
	clear(a)
	a.free()

# How close the zombies really come, whichever way the player goes.
func near_misses() -> void:
	var a: Node3D = await new_game(true)
	a.start_wave()
	a.timer = INF
	a.to_spawn = 0
	var p = a.player
	for kind: String in ["walker", "runner"]:
		for move: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(0.7, -0.7)]:
			var e = await dodge_blow(a, p, kind, 0.12, move, Vector3(18, 0, 14))
			var over: bool = a.Player.Sidestep.under
			var least := INF
			for i in 60:
				await physics_frame
				if not is_instance_valid(e) or not e.upset:
					break
				var eye: Vector3 = p.camera.global_position
				for i_of in 7:
					if e.pieces[i_of].has("gone") or i_of in [3, 5]:
						continue
					least = minf(least, eye.distance_to(e.pieces[i_of].mesh.global_position))
			check(least > 0.42 and p.health == 100 and over == (kind == "runner" and move == Vector2.UP), "%s, dodging %s: the zombie goes by %.2f m from the player's eyes%s" % [kind, move, least, ", over your head" if over else ""])
			await frames(40)
			check(p.peer.shift().length() < 0.02, "and the player's head is back at the old place")
	# With your back to a wall
	a.Floors.made.clear()
	a.free()
	a = await new_game()
	a.start_wave()
	a.timer = INF
	a.to_spawn = 0
	p = a.player
	await frames(5)
	var wall := lane(a, "#")
	for kind: String in ["walker", "runner"]:
		stand_at(a, p, wall[0] - wall[1] * 1.45)
		p.stamina = 1.0
		p.dodging = 0.0
		p.rotation.y = atan2(wall[1].x, wall[1].z)
		var e = dummy(a, p.position - wall[1] * 1.5, kind)
		e.max_health = 1000
		e.health = 1000
		e.rotation.y = atan2(-wall[1].x, -wall[1].z)
		e.sees = true
		await frames(2)
		e.attack = 0.0
		for i in 90:
			await physics_frame
			if e.strike < e.wind_up and e.wind_up + 0.06 - e.strike <= 0.12:
				break
		p.dodge(Vector2(0, 1))
		var least := INF
		for i in 60:
			await physics_frame
			if is_instance_valid(e) and e.health > 0:
				least = minf(least, Vector2(e.middle().x - p.position.x, e.middle().z - p.position.z).length())
		check(least > 0.6 and p.health == 100, "%s, with the player's back to the wall: the zombie hits the wall beside the player (%.2f m)" % [kind, least])
	a.free()

# What the edge does to you.
func at_the_wall() -> void:
	load("res://game/floors.gd").made.clear()
	var a: Node3D = await new_game()
	a.start_wave()
	a.timer = INF
	a.to_spawn = 0
	var p = a.player
	await frames(60)
	var good := rims(a).filter(func(r: Array) -> bool:
		var e = dummy(a, r[0])
		var there: Dictionary = Brink.edge(e, r[1])
		e.free()
		return not there.is_empty() and there.high > 1 and range(1, 4).all(func(k: int) -> bool: return range(-1, 2).all(func(j: int) -> bool: return a.map.get(a.cell_of(r[0] - r[1] * 2 * k + r[1].cross(Vector3.UP) * j * 2)) == "."))) # and some room behind you
	check(good.size() > 5, "there's a wall with room in front (%d)" % good.size())
	# A brute walks about among the zombies, and the player does nothing
	var cash: int = a.cash
	var gone := 0
	var long := good.filter(func(r: Array) -> bool: return range(-5, 6).all(func(k: int) -> bool: return a.is_roof(r[0] + r[1].cross(Vector3.UP) * k)))
	for round_of in 2:
		var r: Array = long[round_of * (long.size() - 1)]
		stand_at(a, p, r[0] - r[1] * 3)
		p.god = true
		var walkers := []
		for k in 8:
			var e = dummy(a, r[0] - r[1] * (0.2 + (k % 2) * 0.7) + r[1].cross(Vector3.UP) * (k - 3.5) * 0.7)
			e.max_health = 100
			e.health = 100
			walkers.append(e)
		var b = dummy(a, r[0] - r[1] * 0.4 + r[1].cross(Vector3.UP) * 5.0, "brute")
		b.speed = 1.35
		for i in 60 * 6:
			p.position = r[0] - r[1] * 0.6 - r[1].cross(Vector3.UP) * 4.0
			await physics_frame
		gone += walkers.filter(func(e) -> bool: return not is_instance_valid(e) or e.upset != null and e.upset.mood == "tips").size()
	check(gone <= 2 and a.cash == cash, "a brute that only walks pushes nobody off the roof for you (%d of 16, $%d)" % [gone, a.cash - cash])
	# A zombie that gets back comes down on the player
	for near: float in [0.75, 1.5]:
		var r: Array = good[4]
		var e = await on_rim(a, p, "walker", r)
		p.position = r[0] + r[1] * 0.7 - r[1] * near
		e.stagger(r[1], 6)
		e.upset.saves = true
		e.upset.time = 0.8
		var least := INF
		var before: Vector3 = p.position
		var went := 0.0
		for i in 130:
			await physics_frame
			if e.upset == null or e.upset.mood == "lands":
				least = minf(least, Vector2(e.position.x - p.position.x, e.position.z - p.position.z).length())
				went = maxf(went, p.position.distance_to(before))
		check(least > 0.6 and p.health < 100 and p.health >= 80 and went > 0.8 and e.upset == null and a.is_roof(e.position), "a zombie that gets back comes down on the player and drives the player back (%.2f m from the player, %d health, %.1f m)" % [least, p.health, went])
	var r: Array = good[4]
	var e = await on_rim(a, p, "walker", r)
	p.position = r[0] - r[1] * 0.5
	e.stagger(r[1], 6)
	e.upset.saves = true
	e.upset.time = 0.8
	for i in 90:
		await physics_frame
		if e.upset.mood == "lands" and a.Player.Sidestep.coming(p):
			break
	p.dodge(Vector2.RIGHT)
	check(e.upset != null and "dives" in e.upset, "dodge the zombie, and the zombie flies on past the player")
	await frames(40)
	check(p.health == 100, "without touching you")
	var room: Array = good[4]
	e = await on_rim(a, p, "walker", room) # nowhere to go
	p.position = room[0] - room[1] * 0.5
	e.stagger(room[1], 6)
	e.upset.saves = true
	e.upset.time = 0.5
	var crate: Vector2i = a.cell_of(room[0] - room[1] * 1.6)
	var block := StaticBody3D.new()
	block.add_child(CollisionShape3D.new())
	block.get_child(0).shape = BoxShape3D.new()
	block.get_child(0).shape.size = Vector3(6, 3, 6)
	block.collision_layer = a.WORLD
	block.position = room[0] - room[1] * 4.2 + Vector3.UP * 1.5
	a.add_child(block)
	var nearest := INF
	for i in 90:
		await physics_frame
		if e.upset == null or e.upset.mood == "lands":
			nearest = minf(nearest, Vector2(e.position.x - p.position.x, e.position.z - p.position.z).length())
	check(nearest > 0.6 and p.health >= 80, "with something behind the player the zombie comes down beside the player (%.2f m, %d health, %s)" % [nearest, p.health, crate])
	block.free()
	# On your arm
	for what: String in ["shot", "butt", "dodge", "death", "face", "gun", "use", "climbs", "blast", "grab"]:
		var w: Array = good[hash(what) % good.size()]
		e = await on_rim(a, p, "walker", w)
		p.position = w[0] - w[1] * 0.5
		p.guns.assign([a.Guns.make("pistol"), a.Guns.make("rifle")])
		p.loadout.equip(0)
		e.stagger(w[1], 6)
		e.upset.time = 20.0
		await frames(40)
		var had: int = a.cash
		e.upset.grabs(p)
		await frames(50)
		var hangs: bool = p.holds.has("sleeve") and e.upset != null and e.upset.mood == "arm" and p.limbs.on == "held" and p.limbs.palm.visible
		check(hangs and e.position.y < -0.2 and (e.position - w[0]).dot(w[1]) > 0.8 and e.health > 0, "the zombie hangs on the player's arm over the street (%s)" % [e.position])
		check((p.position - w[0]).dot(w[1]) > -0.3 and ("arm" in p.grabs.tag()) == (a.hud.learnt("sleeve") < 3), "and you stand right against the wall")
		match what:
			"shot": e.hurt(10)
			"butt":
				p.blow = 9.0
				p.blows.melee()
			"dodge":
				p.dodged = 9.0
				p.stamina = 1.0
				p.dodge(Vector2.DOWN)
			"death":
				p.fall.knock_down(w[1])
			"face":
				var bug = a.Leech.new()
				bug.arena = a
				bug.position = p.position + Vector3.UP
				a.game.add_child(bug)
				bug.rising = 0
				bug.latch()
			"gun": # any gun can be held in one hand
				p.loadout.equip(1)
				await frames(40)
				check(p.holds.has("sleeve"), "with a rifle as well")
				p.one.much = 1.0
				e.hurt(10)
			"use": p.holds.use()
			"blast": a.blast(e.position + Vector3.UP, 4, 60)
			"grab": e.grab(w[0] + w[1] * 3)
			"climbs":
				e.upset.t = e.upset.HANGS_ON - 0.05
		await frames(12)
		check(not p.holds.has("sleeve") and not p.limbs.place.is_valid() and p.dragged == Vector3.ZERO, "%s: the zombie has let go of the player" % what)
		if what == "face":
			check(p.leech != null, "with something on your face")
			p.leech.hurt(9999)
		if what == "climbs":
			await frames(60)
			check(is_instance_valid(e) and e.upset == null and a.is_roof(e.position) and p.health < 100, "left there, the zombie climbs up the arm and is on the player")
		elif what != "grab":
			await frames(150)
			check((not is_instance_valid(e) or e.goes_down) and a.cash >= had + 50, "%s: and down the zombie goes" % what)
		p.fall.how = ""
		p.down = false
	Brink.let_be = 0
	a.hud.known.shove = 9
	var arms := 0
	for k in 40:
		var w: Array = good[k % good.size()]
		e = await on_rim(a, p, "runner", w)
		p.position = w[0] - w[1] * 0.5
		e.stagger(w[1], 6)
		e.upset.mood = "sways"
		arms += int(e.upset.catches(p))
		if e.upset.has_you():
			e.upset.lets_loose()
		Brink.let_be = 0
	check(arms > 4 and arms < 30, "that happens now and then (%d of 40)" % arms)
	# What the player learns from the shove, and what teaches nothing
	a.hud.known.shove = 0
	e = await on_rim(a, p, "walker", r)
	p.position = r[0] - r[1] * 0.9
	e.stagger(r[1], 6)
	e.upset.time = 5.0
	await frames(30)
	p.dodged = 9.0
	p.stamina = 1.0
	p.dodge(Vector2(0, 1).rotated(p.rotation.y))
	await frames(30)
	check(a.hud.known.shove == 0, "a dodge next to the zombie teaches the player nothing (%d)" % a.hud.known.shove)
	e = await on_rim(a, p, "walker", r)
	p.dodged = 9.0
	await frames(30)
	p.blow = 9.0
	p.blows.melee()
	await frames(45)
	p.blow = 9.0
	p.blows.melee()
	await frames(20)
	check(a.hud.known.shove == 1, "V does, once for each zombie (%d)" % a.hud.known.shove)
	# The player looks after the falling zombie
	var far := 0.0
	for i in 40:
		far = maxf(far, (p.camera.global_position - p.position).dot(r[1]))
		await physics_frame
	check(far > 0.9, "the player's head goes over the wall after the zombie (%.1f m)" % far)
	await frames(90)
	check(p.ledge.over == 0, "and comes back")
	# Every zombie that sees the fall steps back
	clear(a)
	e = await on_rim(a, p, "walker", good[6])
	var sees := []
	for k in 6:
		var o = dummy(a, good[6][0] - good[6][1] * 3.4 + good[6][1].cross(Vector3.UP) * (k - 2.5) * 1.3)
		o.speed = 1.9
		o.rotation.y = atan2(-good[6][1].x, -good[6][1].z)
		sees.append([o, o.position])
	p.position = good[6][0] - good[6][1] * 1.3 + good[6][1].cross(Vector3.UP) * 6
	Brink.jaded = 0
	e.stagger(good[6][1], 6)
	check(sees.any(func(s: Array) -> bool: return s[0].awed), "the zombies see the fall")
	sees = sees.filter(func(s: Array) -> bool: return s[0].awed)
	var back := 0.0
	for i in 110: # for about a second, and then the zombies come on again
		await physics_frame
		back = maxf(back, sees.reduce(func(sum: float, s: Array) -> float: return sum + (s[1] - s[0].position).dot(good[6][1]) / sees.size(), 0.0))
	check(back > 0.3, "and draw back from the edge (%.1f m)" % back)
	clear(a)
	a.free()

# The same with the player's back to something: "from" is where the player stands and "way" where the blow goes on to.
func strikes_towards(a, p, kind: String, from: Vector3, way: Vector3):
	stand_at(a, p, from)
	p.stamina = 1.0
	p.dodging = 0.0
	p.rotation.y = atan2(way.x, way.z)
	var e = dummy(a, from - way * 1.5, kind)
	e.max_health = 1000
	e.health = 1000
	e.ground = a.level.position.y
	e.rotation.y = atan2(-way.x, -way.z)
	e.sees = true
	await frames(2)
	e.attack = 0.0
	for i in 90:
		await physics_frame
		if e.strike < e.wind_up and e.wind_up + 0.06 - e.strike <= 0.12:
			break
	p.dodge(Vector2.RIGHT)
	if e.upset: # in a corridor the zombie would go by at an angle
		e.upset.way = way
	return e

# Every place on this floor where a zombie could be pushed over: [where the zombie stands, which way is out].
func rims(a) -> Array:
	var all := []
	for at: Vector2i in a.map:
		if a.map[at] == ".":
			for way: Vector2i in a.Floors.WAYS:
				if a.map.get(at + way, " ") == " " and not a.Floors.kept_clear(at, a.wave):
					all.append([a.cell_center(at.x, at.y) + Vector3(way.x, 0, way.y) * 0.3 + Vector3.UP * (a.level.position.y + 0.02), Vector3(way.x, 0, way.y)])
	return all

func on_rim(a, p, kind: String, rim: Array):
	stand_at(a, p, rim[0] - rim[1] * 1.5)
	p.rotation.y = atan2(-rim[1].x, -rim[1].z)
	p.stamina = 1.0
	p.blow = 9.0
	var e = dummy(a, rim[0], kind)
	while a.debt.survives(e): # or the zombie may catch a ledge, or come back
		e.tag = randi()
	e.max_health = 100
	e.health = 100
	e.ground = a.level.position.y
	e.rotation.y = atan2(rim[1].x, rim[1].z)
	e.attack = 99.0
	await frames(2)
	return e

func over_the_edge() -> void:
	load("res://game/floors.gd").made.clear()
	var a: Node3D = await new_game()
	a.start_wave()
	a.timer = INF
	a.to_spawn = 0
	var p = a.player
	var st = a.city.street
	await frames(60)
	var all := rims(a)
	var good := all.filter(func(r: Array) -> bool:
		var e = dummy(a, r[0])
		var there: Dictionary = Brink.edge(e, r[1])
		e.free()
		return not there.is_empty())
	check(good.size() > all.size() * 0.8, "nearly every bit of the edge will do (%d of %d)" % [good.size(), all.size()])
	var out: Vector3
	a.hud.known.shove = 0
	var taught = await on_rim(a, p, "walker", good[2])
	check("Shove" in Brink.prompt(p) and "[V]" in Brink.prompt(p), "you're told that you can (%s)" % Brink.prompt(p))
	taught.stagger(good[2][1], 6)
	await frames(30)
	check("push" in Brink.prompt(p), "and what's left to do (%s)" % Brink.prompt(p))
	a.hud.known.shove = 99
	Brink.let_be = Engine.get_physics_frames() + 1000000 # nobody gets your arm, which is for at_the_wall
	check(Brink.prompt(p) == "", "until you know")
	var bad := []
	for kind: String in ["walker", "runner", "spitter", "host", "summoner", "necromancer", "floater"]:
		var r: Array = good[hash(kind) % good.size()]
		out = r[1]
		var e = await on_rim(a, p, kind, r)
		if kind == "floater":
			e.empty = true # or the floater only floats away
		p.blows.melee()
		await frames(14)
		if not e.upset is Brink:
			bad.append(kind + " isn't up there")
			continue
		await frames(26)
		if e.upset == null or e.upset.mood != "sways" or (e.position - r[0]).dot(out) < 0.5 or e.health <= 0:
			bad.append(kind + " doesn't stand on the rim")
			continue
		var had: int = a.cash
		var down: int = st.fell
		p.blow = 9.0
		p.blows.melee()
		for i in 160:
			await physics_frame
			if not is_instance_valid(e) or e.goes_down: # the player looks after the zombie
				break
		if is_instance_valid(e) and not e.goes_down or a.cash - had != a.per_head(a.Enemy.KINDS[kind].points) or st.fell != down + 1:
			bad.append("%s doesn't go over: %s, %d, %d" % [kind, is_instance_valid(e), a.cash - had, st.fell - down])
	check(bad.is_empty(), "V sends any zombie up on the parapet, and a second V over the parapet %s" % [bad])
	var broken := 0
	for i in 400:
		await physics_frame
		broken = st.broken().size()
		if st.falling.is_empty() and broken:
			break
	check(broken >= 2 and st.bodies == st.fell, "and the bodies come down on something (%d things hit, %d bodies)" % [broken, st.bodies])
	var lucky = await on_rim(a, p, "walker", good[2]) # one that lives
	while not a.debt.survives(lucky):
		lucky.tag = randi()
	var before: int = st.fell
	lucky.stagger(good[2][1], 6)
	await frames(30)
	lucky.stagger(good[2][1], 8)
	await frames(200)
	check(a.debt.climbing.size() == 1 and a.debt.climbing[0].held and st.fell == before, "one that catches a ledge on the way hits nothing (%d)" % (st.fell - before))
	a.debt.climbing.clear()
	# Left alone
	for survives in [true, false]:
		var e = await on_rim(a, p, "walker", good[3])
		p.position -= good[3][1] * 6
		e.stagger(good[3][1], 6)
		e.upset.saves = survives
		var ends := 0
		for i in 220:
			await physics_frame
			ends = i
			if not is_instance_valid(e) or not e.upset and e.parts.is_empty():
				break
		check(ends > 60 and (is_instance_valid(e) and a.is_roof(e.position) and absf(e.position.y - a.level.position.y) < 0.5 and e.body.rotation == Vector3.ZERO) if survives else not is_instance_valid(e) or e.position.y < -1, "left alone the zombie %s" % ("comes back" if survives else "falls"))
	# Whatever else happens to the zombie up there
	bad.clear()
	for what: String in ["shot", "bump", "freeze", "grab", "blast", "die", "leg", "hold", "throw", "burn", "halve", "dodge", "swept"]:
		var r: Array = good[hash(what) % good.size()]
		var e = await on_rim(a, p, "walker", r)
		e.stagger(r[1], 6)
		await frames(32)
		if not e.upset is Brink:
			bad.append(what + ": isn't there")
			continue
		e.upset.saves = true
		e.upset.time = 2.2
		match what:
			"shot": e.hurt(20)
			"bump":
				var o = dummy(a, r[0] - r[1] * 0.3)
				o.velocity = r[1] * 3
				for i in 5:
					o.velocity = r[1] * 3
					await physics_frame
			"freeze": e.chill(1.5, 1, 100)
			"grab": e.grab(r[0] - r[1] * 3 + Vector3.UP * 2)
			"blast": a.blast(r[0] + Vector3.UP, 4, 60)
			"die": e.hurt(100000, true)
			"leg": e.sever(2, Vector3.UP)
			"hold": e.hark(2.0)
			"throw": e.throw_to([r[0] - r[1] * 6 + Vector3.UP], 10)
			"burn": p.smith.light(e, 3.0, 0)
			"halve": e.halve(Vector3.UP * 1.1, Vector3.UP, r[1], 500, 20)
			"dodge":
				p.position = r[0] - r[1] * 1.9
				p.dodged = 9.0
				p.dodge(Vector2(0, -1))
			"swept": e.swept(-r[1])
		await frames(330)
		if is_instance_valid(e) and (e.upset or e.health > 0 and e.parts.is_empty() and e.rising <= 0 and (not a.is_roof(e.position) or e.position.y > a.level.position.y + 0.6)):
			bad.append("%s: left up there" % what)
		if what in ["shot", "bump", "blast", "freeze", "dodge", "die"] and is_instance_valid(e) and a.is_roof(e.position) and e.position.y > -1:
			bad.append("%s: still on the roof" % what)
	check(bad.is_empty(), "nothing that happens to the zombie leaves the zombie up there %s" % [bad])
	var pair := []
	for x: float in [-0.5, 0.5]: # side by side
		var e = dummy(a, good[3][0] + good[3][1].cross(Vector3.UP) * x)
		e.max_health = 100
		e.health = 100
		e.stagger(good[3][1], 6)
		e.upset.saves = false
		e.upset.time = 1.9
		pair.append(e)
	await frames(70)
	check(pair.all(func(e) -> bool: return e.upset is Brink and e.upset.mood == "sways"), "two side by side don't push each other over")
	pair[0].stagger(good[3][1], 6)
	await frames(24)
	check(pair[1].upset == null or pair[1].upset.mood == "tips", "but one who goes takes the other along")
	clear(a)
	# Who doesn't
	bad.clear()
	for kind: String in ["brute", "gargoyle"]:
		var e = await on_rim(a, p, kind, good[5])
		e.stagger(good[5][1], 7)
		if e.upset:
			bad.append(kind)
	var crawler = await on_rim(a, p, "walker", good[5])
	Wounds.start_legless(crawler)
	crawler.stagger(good[5][1], 7)
	check(bad.is_empty() and crawler.upset == null, "brutes, stone and crawlers stay in place %s" % [bad])
	var far = await on_rim(a, p, "walker", [good[5][0] - good[5][1] * 2.2, good[5][1]])
	far.stagger(good[5][1], 7)
	check(far.upset == null and far.reeling > 0, "and further from the edge a push is only a push")
	# The last zombie goes over, and the floor is over.
	clear(a)
	a.alive = 0
	var last = await on_rim(a, p, "walker", good[7])
	a.alive = 1
	a.timer = 0
	last.stagger(good[7][1], 6)
	last.upset.saves = false
	for i in 400:
		await physics_frame
		if a.next:
			break
	check(a.next != null and a.wave == 1, "when the last one goes over, the floor is done")
	var wrecks: Array = st.broken()
	a.free()
	a = await new_game()
	a.city.street.again(wrecks + ["x", -3, 99999, null]) # as a friend who comes later hears the list
	check(a.city.street.broken() == wrecks and wrecks.size() > 3, "and a friend who joins finds the same wrecks (%d)" % wrecks.size())
	# The player dies, or a KABOOM comes, with some zombies up there
	a.start_wave()
	a.timer = INF
	a.to_spawn = 0
	p = a.player
	for k in 4:
		var e = dummy(a, good[k * 4][0])
		e.max_health = 100
		e.health = 100
		e.stagger(good[k * 4][1], 6)
	p.god = true
	a.power_up("nuke")
	await frames(560)
	check(get_nodes_in_group("enemies").is_empty(), "a KABOOM takes the zombies on the edge as well")
	var hangs = await on_rim(a, p, "walker", good[3])
	hangs.stagger(good[3][1], 6)
	hangs.upset.saves = false
	p.god = false
	p.fall.how = "" # you may still lie there after the KABOOM, where nothing hurts you
	p.safe = 0
	p.hurt(1000, p.position + Vector3.BACK)
	check(p.last.how == "drags", "and when the zombies kill the player (%d health, %s)" % [p.health, p.holds.now()])
	await frames(240)
	check(not is_instance_valid(hangs) or hangs.position.y < -1, "the zombie still falls")
	a.free()
	# Windows, shafts and gaps. Everybody everywhere is pushed about for a while, and nobody ends up standing on the wall.
	var plans: GDScript = load("res://game/floors.gd")
	var islands: int = range(2, 40).filter(func(n: int) -> bool: return plans.plan_of(1, n) == "islands")[0]
	for n: int in [2, 3, 6, 7, islands]:
		a = await new_game()
		a.go_to_floor(n)
		a.timer = INF
		a.to_spawn = 0
		p = a.player
		p.god = true
		await frames(30)
		clear(a)
		a.alive = 100
		var places := rims(a)
		var whole := 0
		if a.shell:
			whole = a.shell.panes.filter(func(w): return not w.broken).size()
		if a.rig: # and off the walkways
			for d: Vector3i in a.rig.rig.decks:
				for way: Vector2i in a.Floors.WAYS:
					if Vector3i(d.x + way.x, d.y, d.z + way.y) not in a.rig.rig.decks:
						places.append([a.cell_center(d.x, d.z) + Vector3(way.x, 0, way.y) * 0.3 + Vector3.UP * (a.level.position.y + d.y * a.Rig.HIGH + 0.05), Vector3(way.x, 0, way.y)])
		var ups := 0
		var stuck := []
		for round_of in 3:
			var zombies := []
			for k in 12:
				var r: Array = places[(k * 7 + round_of * 31) % places.size()]
				var e = dummy(a, r[0], ["walker", "runner", "host"][k % 3])
				e.ground = a.level.position.y
				e.max_health = 100
				e.health = 100
				e.stagger(r[1], 6)
				ups += int(e.upset != null)
				zombies.append([e, r])
			await frames(40)
			for t: Array in zombies:
				if is_instance_valid(t[0]) and randf() < 0.5:
					t[0].stagger(t[1][1], 7)
			await frames(260)
			for t: Array in zombies:
				if is_instance_valid(t[0]) and t[0].health > 0 and t[0].parts.is_empty() and t[0].getting_up <= 0 and not a.is_roof(t[0].position):
					stuck.append([t[1][0].snappedf(0.1), t[0].position.snappedf(0.1), t[0].upset])
			clear(a)
			for b in get_nodes_in_group("bodies"):
				b.free()
		check(ups > 8 and stuck.is_empty(), "floor %d (%s, %s): %d of 36 hang there, and all the zombies come down %s" % [n, a.Floors.shell(1, n), a.Floors.plan_of(1, n), ups, stuck.slice(0, 3)])
		if a.shell:
			check(a.shell.panes.filter(func(w): return not w.broken).size() < whole, "through the glass, first")
		a.free()

# Standard attachments (sets.gd): every weapon has parts of that weapon only, one in each place, and no part ever sits where a special attachment is.
func extras(a, p) -> void:
	var E = a.Guns.Extras
	var wrong := []
	var few := []
	for id: String in a.Guns.ALL:
		var plain: Dictionary = a.Guns.make(id).stats
		var specials: Array = a.Guns.FITS.keys().filter(func(f): return a.Guns.FITS[f].gun == id)
		var set: Array = E.Sets.of(id)
		if specials.size() != 2 or set.size() < 5 or set.size() > 8 or set.map(func(q): return E.ALL[q].name).any(func(n): return set.filter(func(q): return E.ALL[q].name == n).size() > 1):
			few.append([id, specials, set])
		for part: String in set:
			var one: Dictionary = E.ALL[part]
			var stats: Dictionary = a.Guns.make(id, 0, "", {one.place: part}).stats
			var keys: Array = one.get("times", {}).keys() + one.get("sets", {}).keys()
			if not keys and not one.has("light") or keys.any(func(key: String) -> bool: return key != "kick" and (not plain.get(key) or stats[key] == plain[key])):
				wrong.append([part, keys.map(func(key: String) -> Array: return [key, plain.get(key), stats.get(key)])])
			for special: String in specials:
				var both: Dictionary = a.Guns.make(id, 0, special, {one.place: part})
				if both.extras.is_empty() != (one.place in a.Guns.FITS[special].takes):
					wrong.append([part, special])
	check(few.is_empty(), "every weapon has two special attachments and five to eight parts that only this weapon has %s" % [few])
	check(wrong.is_empty(), "every part changes the weapon, and no part shares a place with a special attachment %s" % [wrong])
	# Every part is on the gun, at every level, as a child that friends' machines count in the same order
	var lost := []
	for id: String in a.Guns.ALL:
		for level in 3:
			var all := {}
			for part: String in E.Sets.of(id):
				if E.ALL[part].place not in all:
					all[E.ALL[part].place] = part
			p.guns.assign([a.Guns.make(id, level, "", all)])
			p.loadout.equip(0)
			await frames(2)
			var worn: Dictionary = p.weapon().extras
			if worn.size() != all.size() - int(p.weapon().stats.has("dual") and all.values().any(func(part: String) -> bool: return E.ALL[part].has("hold"))):
				lost.append([id, level, "parts gone", worn])
			for gun: Node3D in p.hands:
				if worn.values().any(func(part: String) -> bool: return not gun.has_node(part)):
					lost.append([id, level])
			if not is_instance_valid(p.extras.lamp) or not p.extras.lamp.is_visible_in_tree():
				lost.append([id, level, "no light"])
	check(lost.is_empty(), "every part is on every weapon, and the flashlight is lit %s" % [lost])
	# Two barrels, so two long barrels and two choke tubes
	for part: String in ["sawed_off_long", "sawed_off_choke"]:
		check(E.ALL[part].boxes.any(func(b): return absf(b[1].x + 0.0265) < 0.001) and E.ALL[part].boxes.any(func(b): return absf(b[1].x - 0.0265) < 0.001), "%s: one for each barrel" % part)
	# A bigger magazine goes on with the slant of the gun's own magazine, right where that magazine ends
	var askew := []
	for part: String in ["pistol_mag", "pistol_quick", "rifle_mag", "rifle_quick", "smg_quick", "minigun_crate"]:
		var foot: Array = E.Sets.foot_of_mag(E.ALL[part].gun)
		var turn: Vector3 = foot[4] if foot.size() > 4 else Vector3.ZERO
		var top: Vector3 = foot[2] - Basis.from_euler(turn).y * foot[1].y / 2
		if E.ALL[part].boxes.any(func(b): return b[4] != turn) or E.ALL[part].boxes.map(func(b): return b[1].distance_to(top)).min() > 0.06:
			askew.append([part, turn, top])
	check(askew.is_empty(), "a bigger magazine follows the slant of the grip %s" % [askew])
	# The left hand holds the foregrip, on every gun, but for the time of a reload
	var loose := []
	for part: String in E.ALL.keys().filter(func(q): return E.ALL[q].has("hold")):
		var id: String = E.ALL[part].gun
		p.guns.assign([a.Guns.make(id, 0, "", {E.ALL[part].place: part})])
		p.loadout.equip(0)
		await frames(50)
		var left: Node3D = p.hands[0].get_node("left")
		if left.position.distance_to(E.ALL[part].hold) > 0.02 or not left.get_node("rest").visible:
			loose.append([id, left.position])
		if id in ["pistol", "smg", "rifle"]:
			p.weapon().ammo = 1
			Input.action_press("reload")
			await frames(2)
			Input.action_release("reload")
			var furthest := 0.0
			for i in int(p.weapon().stats.reload * 60) + 20:
				await physics_frame
				await process_frame
				furthest = maxf(furthest, left.position.distance_to(E.ALL[part].hold))
			if furthest < 0.12 or left.position.distance_to(E.ALL[part].hold) > 0.02:
				loose.append([id, "reload", furthest, left.position])
	check(loose.is_empty(), "the left hand holds the foregrip on every gun, and leaves the foregrip only to reload %s" % [loose])
	# At the bench
	clear(a)
	p.bought.clear()
	p.guns.assign([a.Guns.make("rifle", 0, "urn")])
	p.loadout.equip(0)
	var special: String = p.weapon().fit
	p.position = Vector3(18, 0, 3)
	p.rotation.y = PI
	p.camera.rotation.x = 0
	var bench = a.yard.stand("bench", "", Vector3(18, 0, 4.55), PI, 0.0)
	await frames(60)
	a.cash = 10000
	check(a.shop == bench and "Work on your" in bench.prompt(), "F at the bench is for the gun in your hands (%s)" % bench.prompt())
	bench.use()
	await frames(40)
	var work = p.holds.on.get("bench")
	check(work and is_instance_valid(work.gun) and p.hands_full() and work.marks.size() == 5, "the gun lies on the bench, and five places glow")
	var pick := func(part: String) -> void:
		var r: Dictionary = bench.racks.filter(func(rack): return rack.id == part)[0]
		aim(p, bench.to_global(Vector3(r.at.x, r.at.y, bench.BOARDS + 0.05)))
		await frames(4)
		if bench.item != part:
			wrong.append([part, bench.item])
		p.holds.on.bench.use()
		await frames(90)
	for part: String in ["rifle_laser", "rifle_mag", "rifle_foregrip", "rifle_cheek"]:
		var cash: int = a.cash
		await pick.call(part)
		if a.cash != cash - E.ALL[part].price or p.weapon().extras.get(E.ALL[part].place, "") != part:
			wrong.append([part, a.cash, p.weapon().extras])
	check(wrong.is_empty() and p.weapon().fit == special and p.weapon().extras.size() == 4 and work.marks.keys() == ["muzzle"], "look at a part, F, and your hand puts the part on, beside the special attachment %s" % [wrong])
	await pick.call("rifle_comp")
	check(work.marks.is_empty() and p.weapon().extras.muzzle == "rifle_comp", "and with a part in every place nothing glows any more")
	await pick.call("rifle_comp")
	check(not p.weapon().extras.has("muzzle") and p.bought.has("rifle_comp") and work.marks.has("muzzle"), "F again takes the part off, and the part stays yours")
	var had: int = a.cash
	await pick.call("rifle_long")
	var pulls := []
	var r: Dictionary = bench.racks.filter(func(rack): return rack.id == "rifle_comp")[0]
	aim(p, bench.to_global(Vector3(r.at.x, r.at.y, bench.BOARDS + 0.05)))
	await frames(4)
	work.use()
	for i in 150: # what the hand has, and what is on the gun meanwhile
		var now := [work.job.get("part", ""), work.job.get("off", false), p.weapon().extras.get("muzzle", "")]
		if not pulls or pulls[-1] != now:
			pulls.append(now)
		await physics_frame
	check(pulls == [["rifle_long", true, ""], ["rifle_comp", false, ""], ["", false, "rifle_comp"]], "the hand first takes the old part off, and then puts the new part on: never one part over the other %s" % [pulls])
	check(a.cash == had - E.ALL.rifle_long.price and p.weapon().extras.muzzle == "rifle_comp" and p.bought.has("rifle_long"), "a part you own goes on for nothing, and the other part comes off (%d)" % (had - a.cash))
	a.cash = 10000
	pulls.clear() # the other special attachment goes where the muzzle brake is
	r = bench.racks.filter(func(rack): return rack.id == "bayonet")[0]
	aim(p, bench.to_global(Vector3(r.at.x, r.at.y, bench.BOARDS + 0.05)))
	await frames(4)
	work.use()
	for i in 210:
		if work.job and (not pulls or pulls[-1] != [work.job.part, work.job.off]):
			pulls.append([work.job.part, work.job.off])
		await physics_frame
	check(pulls == [["urn", true], ["rifle_comp", true], ["bayonet", false]] and p.weapon().fit == "bayonet" and not p.weapon().extras.has("muzzle") and p.weapon().extras.size() == 4, "a special attachment comes on once the other special attachment and the part in that place are off %s" % [pulls])
	var hangs := func(part: String) -> bool:
		return bench.racks.filter(func(rack): return rack.id == part)[0].gun.visible
	check(not hangs.call("bayonet") and not hangs.call("rifle_laser") and hangs.call("urn") and hangs.call("rifle_comp"), "a special attachment on the gun leaves the wall like every other part, and what came off hangs there again")
	a.cash = 10
	await pick.call("urn")
	await frames(60)
	check(p.weapon().fit == "urn" and a.cash == 10 and hangs.call("bayonet"), "a special attachment you own goes on again for nothing (%s, $%d)" % [p.weapon().fit, a.cash])
	await pick.call("bayonet")
	await frames(60)
	check(p.weapon().fit == "bayonet" and a.cash == 10, "and so does the other special attachment (%s, $%d)" % [p.weapon().fit, a.cash])
	await pick.call("rifle_torch")
	check(p.weapon().extras.rail == "rifle_laser" and a.cash == 10, "without the money nothing happens")
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	await frames(40)
	check(not p.holds.has("bench") and not p.hands_full() and p.gun.visible and p.grabbing.is_empty(), "Space, and the gun is in your hands again")
	check(p.hands[0].has_node("rifle_laser") and p.hands[0].get_node("mag").has_node("rifle_mag"), "with every part on the gun")
	aim(p, Vector3(18, 1.5, 4.4))
	await frames(20)
	var way: Vector3 = p.aim_way()
	check(p.extras.dot.visible and (p.extras.dot.global_position - p.camera.global_position).normalized().angle_to(way) < 0.02, "the laser's dot lies where the next shot goes %s" % [[p.extras.dot.visible, p.extras.dot.global_position, p.camera.global_position, way, p.reloading, p.stowed, p.gun.visible]])
	Input.action_press("forward")
	Input.action_press("sprint")
	p.rotation.y += PI
	await frames(40)
	var barrel: Vector3 = -p.extras.laser.global_basis.z.normalized()
	var beam: Vector3 = -p.extras.beam.global_basis.z.normalized()
	check(barrel.angle_to(p.aim_way()) > 0.2 and beam.angle_to(barrel) < 0.03, "and while the player sprints, the laser goes where the barrel points (%.2f off the crosshair, %.3f off the barrel)" % [barrel.angle_to(p.aim_way()), beam.angle_to(barrel)])
	Input.action_release("forward")
	Input.action_release("sprint")
	p.guns[0] = a.Guns.make(p.guns[0].id, 1, p.guns[0].fit, p.guns[0].extras)
	p.loadout.equip(0)
	check(p.weapon().stats.mag > a.Guns.make("rifle", 1).stats.mag, "the parts stay on through Pack-a-Punch")
	p.loadout.add_extra("rifle_torch")
	await frames(2)
	check(is_instance_valid(p.extras.lamp) and not is_instance_valid(p.extras.dot), "a flashlight takes the place of the laser")
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	await frames(2)
	check(not is_instance_valid(p.extras.lamp), "and another gun has no light")
	# What the player has paid for in this run costs nothing for the next gun of that kind, however the player lost the first gun
	p.loadout.take("smg")
	p.loadout.take("rifle")
	p.position = Vector3(18, 0, 3)
	p.rotation.y = PI
	p.camera.rotation.x = 0
	await frames(60)
	var tags := func() -> Array: return bench.racks.filter(func(rack): return rack.tick.visible and not rack.price.visible).map(func(rack): return str(rack.id))
	var owned: Array = tags.call()
	owned.sort()
	check(p.weapon().fit == "" and p.weapon().extras.is_empty() and owned == ["bayonet", "rifle_cheek", "rifle_comp", "rifle_foregrip", "rifle_laser", "rifle_long", "rifle_mag", "rifle_torch", "urn"], "a new rifle comes bare, and the wall still knows what is yours %s" % [owned])
	a.cash = 0
	bench.use()
	await frames(40)
	work = p.holds.on.get("bench")
	for part: String in ["bayonet", "rifle_mag"]:
		await pick.call(part)
	check(p.weapon().fit == "bayonet" and p.weapon().extras == {mag = "rifle_mag"} and a.cash == 0, "and everything goes on the new rifle for nothing %s" % [[p.weapon().fit, p.weapon().extras, a.cash]])
	check(not p.bought.has("rifle_quick"), "but what the player has never bought still has a price")
	p.holds.drop("bench")
	await frames(20)
	# A pair of pistols leaves no hand for a foregrip
	p.guns.assign([a.Guns.make("pistol", 1, "", {rail = "pistol_foregrip", mag = "pistol_mag"})])
	p.loadout.equip(0)
	await frames(60)
	check(p.weapon().extras == {mag = "pistol_mag"} and bench.racks.size() == 9 and not bench.racks.any(func(rack): return rack.id == "pistol_foregrip"), "nobody sells a foregrip for a pistol in each hand")
	# Every attachment alone on the wall, with the back on the boards, in the attachment's own place, and as big as the place allows
	var hung := []
	for id: String in a.Guns.ALL:
		p.guns.assign([a.Guns.make(id)])
		p.loadout.equip(0)
		await frames(50)
		if bench.racks.size() != 2 + E.Sets.of(id).size():
			hung.append([id, bench.racks.size()])
		for rack: Dictionary in bench.racks:
			var there: AABB = a.Guns.extent(rack.gun)
			var back: float = rack.gun.position.z + there.position.z
			if absf(back - bench.BOARDS) > 0.03 and rack.id != bench.item or there.size.x > rack.wide + 0.03 or there.size.y > rack.high + 0.03 or maxf(there.size.x / rack.wide, there.size.y / rack.high) < 0.3:
				hung.append([rack.id, back, there.size])
	check(hung.is_empty(), "every attachment hangs on the wall alone, for every gun %s" % [hung])
	check(bench.racks.all(func(rack): return rack.rests), "and what nobody touches hangs still, or every lamp nearby would draw all shadows in every frame")
	# The gun on the bench lies still whatever goes on, touches nothing, and hides no price. For every gun (the user, about the pistol and the rifle)
	var B = bench.Bench
	var bad := []
	for id: String in a.Guns.ALL:
		var bare = a.Guns.make(id)
		var there: Transform3D = B.bed(id, 0).at
		for fit: String in [""] + a.Guns.FITS.keys().filter(func(f): return a.Guns.FITS[f].gun == id):
			var parts := {}
			for part: String in E.Sets.of(id):
				if E.fits_on(bare, part) and not parts.has(E.ALL[part].place):
					parts[E.ALL[part].place] = part
			p.guns.assign([a.Guns.make(id, 0, fit, E.beside(parts, fit))])
			p.loadout.equip(0)
			var one = B.new(bench)
			var takes: AABB = AABB(one.gun.transform * a.Guns.extent(one.gun).get_center(), Vector3.ZERO)
			for m: GeometryInstance3D in one.gun.find_children("*", "GeometryInstance3D", true, false):
				if m is MeshInstance3D and m.mesh is ArrayMesh and m.is_visible_in_tree():
					for v: Vector3 in m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
						takes = takes.expand(bench.global_transform.affine_inverse() * (m.global_transform * v))
			if not one.gun.transform.is_equal_approx(there) or takes.position.y < B.TOP - 0.006 or takes.end.y > 1.24 and fit != "lid" or takes.position.z < -0.13:
				bad.append([id, fit, one.gun.transform.origin - there.origin, takes])
			p.holds.drop("bench")
			await frames(1)
	check(bad.is_empty(), "every gun lies on the bench in one place, with any part, above the wood and below the prices %s" % [bad])
	# Names and prices all come at once, for both guns
	p.guns.assign([a.Guns.make("smg"), a.Guns.make("tesla")])
	p.loadout.equip(0)
	var seen := {}
	for i in 90:
		await physics_frame
		seen[bench.find_children("*", "Label3D", true, false).filter(func(l): return l.is_visible_in_tree()).size()] = true
	var after: int = bench.find_children("*", "Label3D", true, false).filter(func(l): return l.is_visible_in_tree()).size()
	p.loadout.equip(1)
	await frames(2)
	var other: int = bench.find_children("*", "Label3D", true, false).filter(func(l): return l.is_visible_in_tree()).size()
	check(seen.size() <= 3 and after > 8 and other > 8 and bench.racks.size() == 2 + E.Sets.of("tesla").size(), "the wall is empty or full, never half full, and the wall of the other gun is there at once (%s, %d, %d)" % [seen.keys(), after, other])
	# The rag
	p.guns.assign([a.Guns.make("rifle")])
	p.loadout.equip(0)
	await frames(60)
	p.grime.blood = 0.8
	bench.use()
	await frames(40)
	aim(p, bench.to_global(Vector3(-0.1, 0.8, bench.BOARDS)))
	await frames(4)
	var asked: String = p.holds.on.bench.says()
	p.holds.on.bench.use()
	await frames(90)
	var half: float = p.grime.blood
	await frames(150)
	check(asked == "[F] Clean your gun" and half > 0.0 and half < 0.6 and p.grime.blood == 0 and p.weapon().clean == 1.0 and p.holds.on.bench.says() == "Your gun is spotless", "look at the gun, F, and the rag wipes the gun clean, stroke by stroke (%s, %.2f, %.2f, %s)" % [asked, half, p.grime.blood, p.holds.on.bench.says()])
	p.holds.drop("bench")
	await frames(5)
	p.grime.splashed(p.camera.global_position - p.camera.global_basis.z, 1.0)
	check(p.weapon().clean < 1 and p.grime.blood > 0, "and the next enemy makes the gun dirty again")
	# The player sees past a drawn bow with everything on the bow, and the laser's dot lies on the crosshair while the bow hangs aslant (the user)
	p.guns.assign([a.Guns.make("bow", 0, "feathers", {quiver = "bow_quiver", limbs = "bow_limbs", string = "bow_string", front = "bow_rod", rail = "bow_laser"})])
	p.loadout.equip(0)
	p.camera.rotation.x = 0.0
	await frames(50)
	var off_by: float = rad_to_deg((p.extras.dot.global_position - p.camera.global_position).angle_to(p.aim_way()))
	Input.action_press("shoot")
	Input.action_press("aim")
	await frames(110)
	var nearest := 99.0
	var eyes: Transform3D = p.camera.global_transform.affine_inverse()
	for m: MeshInstance3D in p.gun.find_children("*", "MeshInstance3D", true, false):
		if m.is_visible_in_tree() and m.mesh is ArrayMesh:
			for v: Vector3 in m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var to: Vector3 = eyes * (m.global_transform * v)
				if to.z < -0.05:
					nearest = minf(nearest, rad_to_deg(to.angle_to(eyes.basis * p.aim_way())))
	check(off_by < 0.5 and p.draw >= 1 and p.aim >= 1 and nearest > 3.0, "the laser's dot lies on the crosshair of a bow at rest (%.2f degrees), and nothing of a drawn bow stands before the crosshair (%.1f degrees)" % [off_by, nearest])
	Input.action_release("aim")
	Input.action_release("shoot")
	await frames(40)
	# No band of the gun goes across through a part (the user, about the minigun's heavy barrels): in the part's length, and out on both sides
	var across := []
	for id: String in E.ALL:
		var gun: String = E.ALL[id].gun
		for one: Array in E.ALL[id].boxes:
			for of: Array in a.Guns.Armory.MODELS[gun].parts:
				if (of[3] if of.size() > 3 else "") != one[3] or of.size() > 4 and of[4] or one.size() > 4 and one[4] or one[1].is_equal_approx(of[2]): # the same middle: a bigger one instead of the gun's own
					continue
				var low: Vector3 = one[1] - one[0] / 2 - of[2] + of[1] / 2
				var high: Vector3 = of[2] + of[1] / 2 - one[1] - one[0] / 2
				if one[0].z > of[1].z * 2 and low.z < -0.003 and high.z < -0.003 and (low.x > 0.003 and high.x > 0.003 and absf(one[1].y - of[2].y) < (one[0].y + of[1].y) / 2 - 0.003 or low.y > 0.003 and high.y > 0.003 and absf(one[1].x - of[2].x) < (one[0].x + of[1].x) / 2 - 0.003):
					across.append([id, one[1], of[2], of[1]])
	check(across.is_empty(), "no band of a gun goes across through a part %d %s" % [across.size(), across.slice(0, 8)])
	# What a part does is said in plain words and numbers (the user read "heals half as much again" as a loss)
	var riddles := []
	for id: String in E.ALL.keys() + a.Guns.FITS.keys():
		var what: String = B.about(id).what
		if ["again", "half as", "third", "quarter", "fifth"].any(func(word: String) -> bool: return word in what) or what.length() > 46:
			riddles.append([id, what])
	check(riddles.is_empty(), "every part says plainly what the player gets %s" % [riddles])
	# Nothing on a gun stands before the sights (the user, about the air tank)
	var covers := []
	for id: String in a.Guns.ALL:
		for level in 3:
			var line: Vector3 = a.Guns.sights_of(id, level).get("sight", Vector3.INF)
			for part: String in a.Guns.FITS.keys().filter(func(f): return a.Guns.FITS[f].gun == id) + E.Sets.of(id):
				var on_gun: Array = a.Guns.FITS[part].parts.filter(func(b): return b.size() < 4 or b[3] != "gore").map(func(b): return [Transform3D(Basis.from_euler(b[4] if b.size() > 4 else Vector3.ZERO), b[2]), b[1]]) if part in a.Guns.FITS \
					else E.ALL[part].boxes.map(func(b): return [Transform3D(Basis.from_euler(b[4]), b[1]), b[0]])
				for b: Array in on_gun:
					var takes: AABB = b[0] * AABB(-b[1] / 2, b[1])
					if takes.end.y > line.y + 0.002 and takes.position.y < line.y + 0.004 and takes.position.x < 0.012 and takes.end.x > -0.012 and [id, part] not in covers:
						covers.append([id, part, takes.end.y, line.y])
	check(covers.is_empty(), "no part of any gun stands before the sights %s" % [covers])
	# The floor goes while the hand still has a part, for example because a friend went up
	p.guns.assign([a.Guns.make("rifle")])
	p.loadout.equip(0)
	await frames(50)
	bench.use()
	await frames(40)
	r = bench.racks.filter(func(rack): return rack.id == "rifle_laser")[0]
	aim(p, bench.to_global(Vector3(r.at.x, r.at.y, bench.BOARDS + 0.05)))
	await frames(4)
	p.holds.on.bench.use()
	await frames(30)
	var busy: bool = p.holds.has("bench") and not p.holds.on.bench.job.is_empty()
	bench.free()
	await frames(5)
	check(busy and not p.holds.has("bench") and p.weapon().extras == {rail = "rifle_laser"} and p.gun.is_visible_in_tree(), "without the bench the player has the gun again, with the part on the way on the gun %s" % [p.weapon().extras])
