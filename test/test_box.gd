extends "res://test/test_fps.gd"
# The mystery box: the player's arm in a dark hole (reach.gd), what's in there (dark.gd) and what shows of the inside (hole.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_box.gd -- box    With the name of a function after box, only that function.

const Dark := preload("res://game/dark.gd")
const Reach := preload("res://game/reach.gd")
const Holds := preload("res://game/holds.gd")

# Something that has hold of you, and nothing else.
class Holder extends RefCounted:
	func let_go() -> void: pass

func _initialize() -> void:
	var a: Node3D = await new_game(true)
	a.timer = INF
	clear(a)
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["odds", "what_you_get", "no_room", "out_empty", "arm_lies", "box_bites", "too_slow", "on_your_sleeve", "left_alone", "in_the_middle", "at_the_end", "by_console"]:
		await call(part, a, a.player)
	a.free()
	await finish()

# You, in front of a new box, with nobody else there.
func fresh(a, p, wave := 6) -> Node3D:
	p.rot.healed = 999 # no bite of the box makes the hand go bad here (rot.gd)
	Input.action_release("use")
	Input.action_release("back")
	Input.action_release("aim")
	for s in get_nodes_in_group("shops"):
		if s.kind == "box":
			s.free()
	p.holds.drop("box")
	p.holds.drop("jaws")
	p.holds.drop("haul")
	p.holds.drop("club")
	clear(a)
	a.next = null
	a.wave = wave
	a.to_spawn = 0
	a.timer = INF
	a.cash = 1000
	a.alive = 50
	p.guns.assign([a.Guns.make("pistol"), a.Guns.make("smg")])
	p.loadout.equip(0)
	p.kit.have.assign(["", ""])
	p.max_health = 100
	p.health = 100
	p.god = false
	p.safe = -1.0
	p.bare = 99.0
	p.stamina = 1.0
	p.fall.how = ""
	p.dodging = 0.0
	p.down = false
	var box: Node3D = a.yard.stand("box", "", Vector3(18, 0, 16), 0.0, 0.0)
	stand_at(a, p, Vector3(18.1, 0, 17.5))
	p.rotation.y = 0 # looking at the box
	await frames(70)
	return box

# F held, and the player's arm that deep. Nothing in there moves unless the test says so.
func reach_in(a, p, deep := 0.4) -> void:
	Input.action_press("use")
	await frames(3)
	if not p.reach.dark:
		return
	p.reach.dark.wait = 1e6
	p.reach.dark.noise = 1e6
	p.reach.dark.wakes = 1e6
	await frames(30)
	a.to_spawn = 0
	a.timer = INF
	p.reach.deep = deep
	await frames(2)

func put_there(p, loot: Dictionary) -> void:
	p.reach.dark.chased = loot
	p.reach.dark.chase_at = 0.0
	p.reach.dark.wait = 0.0
	await frames(2)
	p.reach.dark.left = 1e6

func free_again(p) -> bool:
	return p.reach.how == "" and p.reach.arena.city.dim > 0.99 and p.holds.now().is_empty() and not p.limbs.place.is_valid() and p.holds.can_you(Holds.MOVE | Holds.SHOOT | Holds.USE) and p.reach.prop == null

# --- What's in there ---

func odds(a, p) -> void:
	a.wave = 6
	var got := {}
	var first := []
	var bitten := {0.25: 0, 0.5: 0, 0.75: 0, 1.0: 0}
	var met := bitten.duplicate()
	var best := bitten.duplicate()
	var secs := bitten.duplicate()
	const MANY := 1500
	for far: float in bitten: # a player who goes that deep, and takes the first good find there
		for i in MANY:
			var d := Dark.new(a)
			var deep := 0.0
			var t := 0.0
			var over := false
			while not over and t < 40:
				t += 1.0 / 60
				deep = minf(deep + 1.0 / 60 / Reach.FULL * (0.35 if d.thing else 1.1), far)
				match d.step(1.0 / 60, deep):
					"touch":
						if far == 1.0:
							first.append(snappedf(t, 0.1))
						if deep >= far and d.thing.what in ["steel", "rag", "rounds"]:
							best[far] += int(d.thing.what == "steel" and (d.thing.level > 0 or a.Guns.ALL[d.thing.id].has("wonder")))
							got[d.thing.what] = got.get(d.thing.what, 0) + 1
							over = true
					"holds":
						met[far] += 1
						over = true
			secs[far] += t
	print("ODDS the box holds a breath first: ", met, " a wonder or a gun from the machine: ", best, " seconds: ", secs, " of ", MANY, " ", got)
	check(met[1.0] > met[0.5] * 1.3 and met[0.5] > met[0.25] * 1.3, "the deeper, the likelier the find is alive %s" % [met])
	check(best[1.0] > best[0.5] * 2 and best[0.25] < MANY * 0.05, "and the better what you find %s" % [best])
	check(met[0.25] > MANY * 0.02 and met[1.0] < MANY * 0.85, "never safe and never certain")
	# And a player who wants the best there is, and goes in again until the player has the best find, a creature has the player, or the player has lost the nerve.
	# slow: seconds until the player sees that the box holds a breath. asleep: how often the player doesn't. fooled: how often the player falls for a light that lies.
	a.hud.known.light = 1
	for who: Dictionary in [{name = "quick", slow = 0.3, asleep = 0.04, fooled = 0.1, far = 1.0}, {name = "usual", slow = 0.42, asleep = 0.1, fooled = 0.35, far = 0.8}, {name = "greedy", slow = 0.42, asleep = 0.1, fooled = 1.0, far = 1.0}]:
		var ends := {best = 0, bitten = 0, nerve = 0}
		var nips := 0
		var takes := []
		var woken := 0
		const TRIES := 600
		for i in TRIES:
			var d := Dark.new(a)
			var deep := 0.0
			var t := 0.0
			var end := ""
			while not end:
				t += 1.0 / 60
				deep = minf(deep + 1.0 / 60 / Reach.FULL * (0.35 if d.thing else 1.1), who.far)
				var what: String = d.step(1.0 / 60, deep)
				if what == "touch" and Dark.glow(d.thing) != Color.BLACK:
					end = "best" if d.thing.what == "steel" else "bitten" if randf() < who.fooled else ""
				elif what == "holds":
					if randf() < who.asleep:
						end = "bitten"
						continue
					nips += int(who.slow + randf_range(-0.08, 0.15) + lerpf(Reach.WAY_OUT[0], Reach.WAY_OUT[1], deep) > d.breath)
					d.missed()
					d.out()
					woken += mini(d.snaps, 4)
					deep = 0.0
					t += 1.6
					if d.snaps >= 4:
						end = "nerve"
			ends[end] += 1
			takes.append(t)
		takes.sort()
		print("ODDS %s: %s of %d, nipped %.1f times, wakes %.1f, %.0f s (%.0f to %.0f)" % [who.name, ends, TRIES, float(nips) / TRIES, float(woken) / TRIES, takes[TRIES / 2], takes[TRIES / 10], takes[TRIES * 9 / 10]])
		check(ends.best > TRIES * 0.15 and ends.best < TRIES * 0.65 and ends.bitten > TRIES * 0.08, "nobody always gets the best there is, and nobody never (%s %s)" % [who.name, ends])
	first.sort()
	check(first[int(first.size() * 0.9)] - first[int(first.size() * 0.1)] > 5, "and nothing in there goes by the clock")
	# The box always holds a breath before the box bites, and long enough
	var least := 9.0
	var bites := 0
	for i in 400:
		var d := Dark.new(a)
		var since := -1.0
		for k in 60 * 40:
			var what: String = d.step(1.0 / 60, 0.9)
			since += 1.0 / 60 if since >= 0 else 0.0
			if what == "holds":
				since = 0.0
			elif what == "bites":
				bites += 1
				least = minf(least, since)
				break
	check(bites == 400 and least > 0.8, "the box never bites without holding a breath for %.2f s" % least)

func what_you_get(a, p) -> void:
	var box: Node3D = await fresh(a, p)
	check(a.mystery() == box and p.grabs.what == "shop" and p.grabs.tag().begins_with("[F]"), "there the box is (%s)" % p.grabs.tag())
	a.cash = 100
	await tap_f(6)
	check(p.reach.how == "" and a.to_spawn == 0, "no money, no box")
	a.cash = 1000
	Input.action_press("use")
	await frames(20)
	check(a.cash == 1000 and p.holds.has("box") and p.reach.deep == 0, "your hand finds the hole, and that costs nothing yet")
	await frames(8)
	check(a.cash == 50 and a.to_spawn == 3 and p.holds.has("box") and box.paid, "reaching in costs money, and wakes the dead (%d)" % a.to_spawn)
	a.to_spawn = 0
	a.timer = INF
	var at: Vector3 = p.position
	await reach_in(a, p, 0.1)
	var shallow: float = p.reach.deep
	var eyes: float = p.head.position.y
	Input.action_press("left")
	await frames(60)
	Input.action_release("left")
	check(p.reach.deep > shallow + 0.05 and eyes < 1.35 and p.position.distance_to(at) < 0.8, "the player kneels there, and the player's arm goes deeper for as long as the key is held")
	var wrist: Vector3 = box.to_local(p.limbs.held.origin)
	check(wrist.z < Reach.Hole.RIM.z - 0.02 and Vector2(wrist.x - Reach.Hole.RIM.x, wrist.y - Reach.Hole.RIM.y).length() < 0.2, "your hand is in the hole %s" % wrist)
	# Your other hand shoots, and a blow doesn't throw you out
	var e = dummy(a, p.position + Vector3(4, 0, 4))
	p.rotation.y = -PI * 0.75
	await frames(20)
	aim(p, e.pieces[0].mesh.global_position)
	await click()
	check(p.weapon().ammo == 7 and p.one.alone(), "your right hand shoots")
	p.hurt(20, p.position + Vector3(1, 0, 1))
	await frames(3)
	check(p.health == 80 and p.reach.how == "in" and p.limbs.out > 0.9, "a blow doesn't get your arm out of there")
	e.hurt(1000000)
	# Each find, and what the find is
	for loot: Dictionary in [{what = "rounds"}, {what = "steel", id = "rifle", level = 0}, {what = "steel", id = "tesla", level = 0}, {what = "steel", id = "revolver", level = 1}, {what = "rag", id = "drone"}, {what = "rag", id = ""}]:
		box = await fresh(a, p)
		p.weapon().reserve = 0
		p.health = 30
		await reach_in(a, p)
		await put_there(p, loot)
		check(box.hole.what == loot.what and (box.hole.glow != Color.BLACK) == (loot.what == "steel" and (loot.id == "tesla" or loot.level > 0)), "%s: the player feels the find, and only the best finds shine" % [loot.values()])
		Input.action_release("use")
		await frames(40)
		if loot.what == "steel": # the gun is heavy
			await frames(20)
		var seen: bool = is_instance_valid(p.reach.prop) and p.reach.prop.visible
		if loot.what == "steel" and loot.id == "rifle":
			await frames(10)
			check(p.reach.offers() and not p.reach.worse() and p.grabs.tag().begins_with("[V]") and p.grabs.more()[0].contains(p.weapon().stats.name), "  with no room for the gun, the tag says which gun goes (%s, %s)" % [p.grabs.tag(), p.grabs.more()])
			await frames(120)
			check(p.weapon().id == "pistol", "  and leaves the player time to throw the gun away")
			await frames(90)
		elif loot.what == "steel":
			await frames(10)
			await tap_f(2)
			await frames(60)
		else:
			await frames(100)
		var mine := false
		match loot.what:
			"rounds": mine = p.loadout.is_full(p.guns[0]) and p.guns[0].hot == 16 and p.guns[1].hot == Reach.HOT
			"steel": mine = p.weapon().id == loot.id and p.weapon().level == loot.level and p.guns.size() == 2 and p.guns[1].id == "smg"
			"rag": mine = p.kit.have[0] == loot.id and p.health == (30 if loot.id else 100 + Reach.BANDAGE) and p.max_health == (100 if loot.id else 100 + Reach.BANDAGE)
		check(seen and mine and free_again(p) and not box.paid and a.cash == 50, "  let go of F, the find comes out in the player's fist, and belongs to the player (%s %s %s)" % [seen, mine, p.reach.how])

	# What's in your guns then burns
	box = await fresh(a, p)
	p.guns[0].hot = 2
	var burns = dummy(a, p.position + Vector3(4, 0, 4))
	p.rotation.y = -PI * 0.75
	await frames(30)
	for k in 3:
		aim(p, burns.pieces[0].mesh.global_position)
		await click()
		await frames(20)
		if k == 0:
			check(p.smith.fires.any(func(f: Array) -> bool: return is_same(f[0], burns)) and p.guns[0].hot == 1, "cartridges out of there set enemies on fire")
	check(p.guns[0].hot == 0 and not p.guns[0].burning, "until the player has shot all the hot cartridges")
	burns.hurt(1000000)

# Both your hands are full, and out comes another gun.
func no_room(a, p) -> void:
	for how: String in ["better", "yes", "dropped", "thrown", "third"]:
		await fresh(a, p)
		p.guns.assign([a.Guns.make("tesla", 1), a.Guns.make("smg")] if how != "third" else [a.Guns.make("tesla", 1)])
		p.loadout.equip(0)
		await reach_in(a, p)
		await put_there(p, {what = "steel", id = "sawed_off", level = 0})
		Input.action_release("use")
		await frames(75)
		if how == "third":
			await frames(60)
			check(p.guns.size() == 2 and p.weapon().id == "sawed_off" and free_again(p), "with a hand free the gun just belongs to the player")
			continue
		check(p.reach.worse() and p.grabs.tag().begins_with("[F]") and p.grabs.tag().contains(p.guns[0].stats.name), "nobody takes your best gun away without asking (%s)" % p.grabs.tag())
		match how:
			"better":
				await frames(300)
				check(p.guns[0].id == "tesla" and p.guns.size() == 2 and free_again(p), "say nothing, and the player keeps the gun")
			"yes":
				await tap_f(2)
				await frames(60)
				check(p.guns[0].id == "sawed_off" and free_again(p), "say yes, and the gun is gone")
			"dropped":
				p.holds.drop("haul")
				await frames(3)
				check(p.guns[0].id == "tesla" and free_again(p), "whatever interrupts the player, the player keeps the gun")
			"thrown":
				var e = dummy(a, p.position + Vector3(0.6, 0, 4.2))
				await frames(3)
				aim(p, e.pieces[0].mesh.global_position)
				await frames(40) # the gun comes after you
				aim(p, e.pieces[0].mesh.global_position)
				await frames(3)
				var before: int = e.health
				var lying := get_nodes_in_group("gibs").size()
				await tap_key("melee")
				check(free_again(p) and get_nodes_in_group("gibs").size() == lying + 1, "V, and the player throws the gun at the enemies")
				await frames(40)
				check(e.health < before, "and the thrown gun hurts (%d of %d, %.1f m)" % [e.health, before, e.position.distance_to(p.position)])
				e.hurt(1000000)

# A light without a knock.
func arm_lies(a, p) -> void:
	var box: Node3D = await fresh(a, p)
	a.hud.known.erase("light")
	await reach_in(a, p, 0.8)
	check(p.reach.dark.weigh(0.9).lure == 0, "before the player has ever seen a real light, no light lies")
	a.hud.known.light = 1
	check(p.reach.dark.weigh(0.9).lure > 0, "but then lights do lie")
	var down := {}
	for what: String in ["steel", "lure"]:
		await put_there(p, {what = what, id = "tesla", level = 0})
		var low := 9.0
		var lit := 0.0
		var dark := 9.0
		for k in 200:
			await frames(1)
			low = minf(low, p.reach.moves.at.y)
			if k > 20:
				lit = maxf(lit, box.hole.lamp.light_energy)
				dark = minf(dark, box.hole.lamp.light_energy)
		down[what] = low
		check(box.hole.glow != Color.BLACK and lit > 1.5 and (dark < 0.8) == (what == "lure"), "%s: the light %s (%.1f to %.1f)" % [what, "swells and fades" if what == "lure" else "shines", dark, lit])
		p.reach.dark.thing = {}
		p.reach.dark.wait = 1e6
		box.hole.says("")
		await frames(90)
	check(down.steel < -0.08 and down.lure > -0.03, "a real one yanks you down, and one that lies has no weight %s" % down)
	await put_there(p, p.reach.dark.lie())
	Input.action_release("use")
	await frames(3)
	check(p.reach.how == "bitten", "close the hand on that light, and the player knows what held up the light")
	p.reach.let_go()

# The box holds a breath, and the player's hand is still on the way out.
func too_slow(a, p) -> void:
	var times := {}
	for deep: float in [0.15, 1.0]:
		var box: Node3D = await fresh(a, p)
		await reach_in(a, p, deep)
		p.reach.dark.wakes = 0.0
		await frames(2)
		p.reach.dark.breath = 0.45
		Input.action_release("use")
		var n := 0
		while p.reach.how != "" and n < 200:
			await frames(1)
			n += 1
		times[deep] = n
		await frames(3)
		check(p.health == (100 if deep < 0.5 else 90) and free_again(p) and box.paid and not box.hole.hushed, "%s, with the same time left" % ["from the rim the player is out before the box bites" if deep < 0.5 else "from the bottom you aren't"])
	check(times[1.0] > times[0.15] * 1.6, "the way out is long %s" % times)
	# The creature gets hold of what the player is dragging out
	for how: String in ["won", "lost", "left", "shot", "interrupted"]:
		var box: Node3D = await fresh(a, p)
		p.guns.resize(1)
		await reach_in(a, p, 0.9)
		await put_there(p, {what = "steel", id = "tesla", level = 0})
		p.reach.dark.holds_on = true
		p.reach.dark.wakes = 0.0
		await frames(3)
		check(p.reach.dark.thing.get("id", "") == "tesla", "the box holds a breath, and the gun is still there") if how == "won" else null
		p.reach.dark.breath = 0.3
		Input.action_release("use")
		await frames(30)
		check(p.reach.how == "tug" and p.reach.prop.visible and p.holds.has("jaws"), "the creature has the other end")
		match how:
			"won":
				for k in 12:
					if p.reach.how == "tug":
						await tap_f(2)
						await frames(5)
				await frames(120)
			"lost": await frames(150)
			"left": await tap_key("back")
			"shot":
				p.reach.shot_at(p.reach.rim())
				p.reach.grip += 0.7
				await frames(120)
			"interrupted": p.fall.knocked(p.basis.z)
		await frames(50 if how != "interrupted" else 180)
		var mine: bool = p.guns.any(func(g): return g.id == "tesla")
		check(mine == (how in ["won", "shot"]) and box.paid != mine and p.reach.how == "" and p.health == 100, "%s: %s" % [how, "the gun belongs to the player" if mine else "the box kept the gun, and the player may go in again"])
		p.fall.how = ""

func tap_f(n: int) -> void:
	Input.action_press("use")
	await frames(n)
	Input.action_release("use")
	await frames(2)

func out_empty(a, p) -> void:
	var box: Node3D = await fresh(a, p)
	await tap_f(4)
	await frames(60)
	check(free_again(p) and not box.paid and a.cash == 1000 and a.to_spawn == 0, "one tap of F, and nothing has happened")
	await reach_in(a, p, 0.1)
	await tap_key("back")
	Input.action_release("use")
	await frames(50)
	check(free_again(p) and box.paid and box.price() == 0, "stepping back takes the arm out as well, and the player may go in again for nothing")
	await reach_in(a, p)
	await put_there(p, {what = "steel", id = "tesla", level = 0})
	await tap_key("back")
	Input.action_release("use")
	await frames(60)
	check(free_again(p) and p.guns.all(func(g): return g.id != "tesla") and box.paid, "also with something against your hand")
	await reach_in(a, p)
	Input.action_release("use")
	p.reach.stepped -= 60 # as if the game had stood still for a second
	await frames(60)
	check(free_again(p) and box.paid and p.reach.dark.heads == 0, "pausing the game doesn't close your hand")
	a.hud.known.clear()
	for again in 4:
		await reach_in(a, p)
		check(p.reach.says() == "[F] Hold on: deeper", "the tag says what F does") if again == 0 else null
		Input.action_release("use")
		await frames(50)
	check(free_again(p) and box.paid and a.cash == 50 and p.reach.dark.snaps == 0, "let go with nothing there, and the hand comes out empty, as often as the player likes")
	for again in 2:
		await reach_in(a, p)
		await put_there(p, {what = "hair"})
		check(p.reach.says() == "[F] Hold on until the hand is empty", "with a head there the tag says hold on") if again == 0 else null
		Input.action_release("use")
		await frames(140)
		check(free_again(p) and box.paid == (again == 0), "%d heads" % (again + 1))
	# One key is enough: with something alive there the player holds on, and when the box holds a breath the player lets go
	for what: String in ["warm", "wet", "lure"]:
		box = await fresh(a, p)
		a.hud.known.clear()
		await reach_in(a, p)
		await put_there(p, {what = what, id = "tesla", level = 0})
		check(p.reach.says() == "[F] Hold on until the hand is empty" and p.reach.more().size() == 1, "%s: the tag says hold on" % what)
		p.reach.dark.left = 0.2
		await until_frames(func() -> bool: return p.reach.dark.thing.get("what", "") != what, 40)
		check(p.reach.how == "in" and p.reach.dark.thing.get("what", "") != what and a.hud.learnt("held out") == 1, "%s: hold on, and the creature goes" % what)
		await put_there(p, {what = "steel", id = "tesla", level = 0})
		check(p.reach.says() == "[F] Let go, and keep the find", "then something good, and the tag says let go")
		await put_there(p, {what = what, id = "tesla", level = 0})
		p.reach.dark.thing = {what = what, id = "tesla", level = 0}
		p.reach.dark.breath = 1.0
		check(p.reach.says() == "[F] Let go, now!", "the box holds a breath: let go")
		Input.action_release("use")
		await frames(90)
		check(free_again(p) and p.health == 100 and box.paid and a.hud.learnt("got out") == 1, "%s: and the player has the arm back, with nothing on the arm" % what)
	box = await fresh(a, p)
	await reach_in(a, p)
	p.dodge(Vector2(1, 0))
	await frames(2)
	check(free_again(p) and p.dodging > 0, "a dodge gets you out at once")
	Input.action_release("use")

func tap_key(key: String) -> void:
	Input.action_press(key)
	await frames(2)
	Input.action_release(key)

# --- What lives in there ---

func box_bites(a, p) -> void:
	# In time
	var box: Node3D = await fresh(a, p)
	await reach_in(a, p, 0.7)
	p.reach.dark.wakes = 0.0
	await frames(2)
	check(box.hole.hushed and p.reach.dark.breath > 0.8, "the box holds a breath")
	await frames(20)
	check(box.hole.burns < 0.2 and box.hole.breath < -0.8 and a.city.dim < 0.6, "and you see that: the candles, the rags, and the light")
	p.reach.dark.breath = 1.0
	Input.action_release("use")
	while p.reach.how != "":
		await frames(1)
	await frames(1)
	var heard: int = a.to_spawn + get_nodes_in_group("enemies").size()
	a.to_spawn = 0
	a.timer = INF
	await frames(30)
	check(free_again(p) and p.health == 100 and box.paid and not box.hole.hushed and p.reach.dark.heads == 0, "let go then, and you have your arm back")
	check(heard == 1 and p.reach.dark.snaps == 1, "but one more zombie heard the box snap shut, and the box sleeps less deeply now")
	clear(a)
	a.alive = 50
	# A clever player, who only ever pulls out in time: pulling out never pays, and doesn't go on for ever
	for full: bool in [false, true]: # with something in your fist the last time, or without
		box = await fresh(a, p)
		var woken := 0
		for again in 4:
			check(not box.hole.wrecked and box.price() == (0 if again else 950), "%d times out in time, and you may go in again" % again)
			await reach_in(a, p, 0.7)
			if again == 3:
				check("the thing in there comes out" in box.details()[0], "the last time the box warns the player")
				if full:
					await put_there(p, {what = "rounds"})
			p.reach.dark.wakes = 0.0
			await frames(2)
			p.reach.dark.breath = 1.0
			if again == 3 and full:
				p.reach.dark.thing = {what = "rounds"}
			a.to_spawn = 0
			Input.action_release("use")
			for i in 120:
				await frames(1)
				if p.reach.how == "" or box.hole.wrecked:
					break
			await frames(2)
			woken += a.to_spawn
		await frames(5)
		check(box.hole.wrecked and not box.paid and a.cash == 50 and p.reach.how == ("" if not full else p.reach.how), "the fourth time a zombie comes out of the box unasked, and the player's money is gone ($%d)" % a.cash)
		check(woken == 6 and a.worthless >= 6, "the box woke %d zombies on the way, and nobody pays the player for the woken zombies" % woken)
		check(p.holds.has("throat") != full, "and the zombie is in the player's hand, if there's nothing else in that hand")
		await frames(200)
		clear(a)
		a.alive = 50
		p.holds.drop("throat")
		await frames(20)
	box = await fresh(a, p)
	# With friends the game goes on while you're in the menu, and there you hold no key
	await reach_in(a, p)
	await put_there(p, {what = "warm"})
	p.listen(false)
	p.deaf = true
	await frames(60)
	check(p.reach.how == "" and box.paid and p.reach.dark.heads == 0, "opening the menu takes your arm out")
	p.deaf = false
	p.listen(true)
	# Too late, for each creature
	for lives: String in ["wet", "warm"]:
		box = await fresh(a, p, 6 if lives == "wet" else 2) # down there nobody comes out in one piece
		await reach_in(a, p, 0.7)
		p.reach.dark.lives = lives
		p.reach.dark.wakes = 0.0
		var living: int = a.alive
		await frames(130)
		check(p.reach.how == "bitten" and a.cash == 1000 and not box.paid and p.health < 100, "too late: the creature has the player's hand, and the player gets the money back")
		await tap_key("back")
		await frames(5)
		await tap_key("dodge")
		check(p.reach.how == "bitten" and p.dodging <= 0, "there's no way out but tearing yourself loose")
		var before: int = p.weapon().ammo
		p.rotation.y = -PI * 0.75
		await click()
		check(p.weapon().ammo == before - 1, "and you can still shoot")
		p.health = 6
		await frames(130)
		check(p.health == 1, "the bite alone never kills the player")
		p.health = 100
		seed(4 if lives == "wet" else 5)
		for k in 9:
			await tap_f(2)
			await frames(6)
			if p.reach.how != "bitten":
				break
		check(p.reach.how == "out", "you tear yourself loose")
		Input.action_release("use")
		await frames(40)
		if lives == "wet":
			var bugs: Array = get_nodes_in_group("enemies").filter(func(e): return e.kind == "leech")
			check(bugs.size() == 1 and a.alive == living + 1 and bugs[0].in_hand, "and the parasite hangs on the player's hand")
			await frames(60)
			check(not bugs.is_empty() and is_instance_valid(bugs[0]) and not bugs[0].in_hand and bugs[0].is_visible_in_tree() and free_again(p), "until the player flings the parasite off")
			bugs[0].hurt(100000)
	# Friends pull twice as fast
	box = await fresh(a, p, 2)
	await reach_in(a, p, 0.7)
	p.reach.bitten("warm")
	await frames(3)
	p.reach.pulled()
	await frames(40)
	p.reach.pulled()
	await frames(50)
	check(p.reach.how == "out", "a friend pulls the player out by the collar")
	p.holds.drop("haul")
	# Grab what's alive, and the creature grabs the player
	box = await fresh(a, p)
	await reach_in(a, p, 0.7)
	await put_there(p, {what = "warm"})
	Input.action_release("use")
	await frames(3)
	check(p.reach.how == "bitten", "close the hand on something that breathes, and the creature's hand closes too")
	# A zombie comes out after the player
	var out := false
	for n in 40:
		box = await fresh(a, p)
		await reach_in(a, p, 0.5)
		p.reach.bitten("warm")
		await frames(2)
		var living: int = a.alive
		p.reach.tears_loose()
		if box.hole.wrecked:
			out = true
			var who: Array = get_nodes_in_group("enemies").filter(func(e): return e.health > 0)
			check(who.size() == 1 and a.alive == living + 1 and p.holds.has("throat") and who[0].clutch != null and p.reach.how == "", "once in a while you pull out a whole one, by the throat")
			await frames(40)
			check(who[0].clutch and who[0].mouth().distance_to(p.camera.global_position) < 1.0 and (p.camera.global_transform.affine_inverse() * who[0].mouth()).z < 0, "right in front of your face")
			p.holds.drop("throat")
			await frames(200)
			check(is_instance_valid(who[0]) and who[0].rising <= 0 and absf(who[0].position.y) < 1.2 and free_again(p), "let the zombie go, and the zombie is after the player")
			who[0].hurt(1000000)
			await frames(20)
			p.grabs.step(0.016)
			check(not box.prompt().begins_with("[F]"), "nobody's left in there (%s)" % box.prompt())
			break
	check(out, "a zombie did come out")

func on_your_sleeve(a, p) -> void:
	for how: String in ["melee", "shot"]:
		var box: Node3D = await fresh(a, p)
		await reach_in(a, p, 0.5)
		p.reach.got = {what = "arm"}
		p.reach.leave()
		Input.action_release("use")
		await frames(45)
		check(p.reach.clings() and p.holds.has("haul") and p.holds.can_you(Holds.MOVE | Holds.SHOOT) and p.one.alone(), "an arm has your sleeve, and you can walk and shoot")
		await frames(120)
		var up: float = p.reach.climbs
		check(up > 0.1, "the arm climbs (%.2f)" % up)
		if how == "melee":
			p.blows.melee()
			await frames(45)
			check(p.reach.climbs < up and p.reach.clings(), "one blow sends the arm back down")
			p.blows.melee()
			await frames(15)
		else:
			await frames(500)
			var worn: int = p.health
			check(p.reach.climbs >= 1 and worn < 100, "the arm gets to the player's throat (%d)" % worn)
			p.health = 100
			Input.action_press("aim")
			await frames(20)
			check(p.reach.ready(), "the player's gun is on the arm")
			await click()
			Input.action_release("aim")
		await frames(2)
		if how == "melee":
			check(p.holds.has("club"), "and then the player has the arm, and not the other way round")
			p.holds.drop("club")
			await frames(2)
		check(free_again(p) and p.reach.prop == null, "and off the arm is, with a %s" % how)
	# Whatever you have in your other hand
	var stays := []
	for id: String in a.Guns.ALL.keys() + ["nothing"]:
		for with: String in ["melee", "aim", "shoot"]:
			if with == "aim" and id in ["scythe", "bow", "nothing"] or with == "shoot" and id not in ["scythe", "bow"]:
				continue
			await fresh(a, p)
			p.guns.assign([a.Guns.make(id if id != "nothing" else "rifle")])
			p.loadout.equip(0)
			if id == "nothing":
				p.weapon().away = true
				p.loadout.equip(0)
			await reach_in(a, p, 0.5)
			p.reach.got = {what = "arm"}
			p.reach.leave()
			Input.action_release("use")
			await frames(70)
			var told: String = p.grabs.tag() + ", ".join(p.grabs.more())
			for k in 3:
				if not p.reach.clings():
					break
				if with == "aim":
					Input.action_press("aim")
					await frames(20)
					await click()
					Input.action_release("aim")
				elif with == "shoot":
					await click()
				else:
					await tap_key("melee")
				await frames(50)
			if p.reach.clings() or not told.begins_with("[V]") or told.contains("mouse") != (id not in ["scythe", "bow", "nothing"]):
				stays.append([id, with, told])
	check(stays.is_empty(), "every gun gets the arm off, and the tag says how %s" % [stays])

# A friend who had an arm in there closed the tab, or the arm is a friend's, on the other side of the roof.
func left_alone(a, p) -> void:
	var box: Node3D = await fresh(a, p)
	for what: String in ["steel", "holds", "bites", "tugs"]:
		box.hole.shows("steel", Color.CYAN)
		box.hole.shows(what)
		await frames(20)
		check(box.hole.what != "" or box.hole.hushed or box.hole.bites > 1, "a friend has an arm in there (%s)" % what)
		await frames(90)
		check(box.hole.what == "" and not box.hole.hushed and box.hole.bites <= 0, "nobody has, and the box is as before")
	p.position = Vector3(8, 0, 2)
	a.hud.eyes.soaked = 0.0
	box.hole.shows("chews")
	check(a.hud.eyes.soaked == 0.0, "a friend's hand bleeds over there, and not on your eyes")
	p.position = Vector3(18.1, 0, 16.9)
	await frames(3)
	box.hole.shows("chews")
	check(a.hud.eyes.soaked > 0, "unless the player stands right beside the box")

# --- In the middle of the reach ---

func in_the_middle(a, p) -> void:
	var wrong := []
	for when: String in ["in", "bitten", "out", "sleeve", "bug", "tug", "flees"]:
		for what: String in ["face", "kaboom", "knocked", "rope", "dead", "gone", "drop"]:
			var box: Node3D = await fresh(a, p)
			await reach_in(a, p, 0.6)
			match when:
				"bitten": p.reach.bitten("wet")
				"out":
					await put_there(p, {what = "steel", id = "tesla", level = 0})
					Input.action_release("use")
					await frames(20)
				"tug", "flees":
					await put_there(p, {what = "steel", id = "tesla", level = 0})
					p.reach.dark.breath = 0.2 if when == "tug" else 9.0
					Input.action_release("use")
					await frames(22)
				"sleeve":
					p.reach.got = {what = "arm"}
					p.reach.leave()
					await frames(60)
				"bug":
					p.reach.bitten("wet")
					p.reach.tears_loose()
					await frames(45)
			await frames(1)
			var there := when != "bug" or is_instance_valid(p.reach.bug)
			match what:
				"face":
					var l = a.Leech.new()
					l.arena = a
					l.position = p.position + Vector3(0, 0, 2)
					a.game.add_child(l)
					l.rising = 0
					if l.can_latch():
						l.latch()
				"kaboom": p.fall.hit("down", p.basis.z)
				"knocked": p.fall.knocked(p.basis.z)
				"rope": p.holds.take("rope", Holder.new())
				"dead": p.hurt(1000, p.position + Vector3.RIGHT, true)
				"gone": box.free()
				"drop":
					for h: String in ["box", "jaws", "haul"]:
						p.holds.drop(h)
			Input.action_release("use")
			var dies := what == "dead"
			await frames(100 if when != "sleeve" or what != "gone" else 5)
			var let: bool = p.reach.how == "" and not p.limbs.place.is_valid() or when == "sleeve" and what in ["gone", "rope"] or when in ["out", "bug", "flees"] and what == "rope"
			var paid: bool = when not in ["out", "flees"] or dies or p.guns.any(func(g): return g.id == "tesla")
			if not let or not paid or not there or dies != (a.over or p.last.how != ""):
				wrong.append("%s, then %s: how %s, holds %s, %s %s %s" % [when, what, p.reach.how, p.holds.now(), paid, there, a.over])
			a.over = false
			p.last.stops()
			p.last.times = 0
			p.camera.position.y = 0
			p.camera.rotation.z = 0
			p.fall.how = ""
			p.holds.drop("rope")
			if p.stab.how:
				p.stab.finish()
			for l in get_nodes_in_group("enemies"):
				if l.kind == "leech":
					if l.on or l.in_hand:
						l.let_go()
					l.free()
			p.leech = null
			await frames(5)
	check(wrong.is_empty(), "whatever happens in the middle of the reach, the player gets the arm back, and what was in the player's fist belongs to the player %s" % [wrong.slice(0, 6)])

# The console puts the player in front of the box, and what the player names is what comes.
func by_console(a, p) -> void:
	await fresh(a, p)
	p.guns.resize(1)
	a.cash = 0
	p.position = Vector3(8, 0, 8)
	var con = a.hud.console
	con.run("box wonder")
	check(p.position.distance_to(a.mystery().position) < 2.2 and a.cash == 950, "the console takes you to the box")
	Input.action_press("use")
	await until_frames(func() -> bool: return p.reach.dark and p.reach.dark.thing.get("what", "") == "steel", 300)
	check(p.reach.how == "in" and a.Guns.ALL[p.reach.dark.thing.id].has("wonder"), "and there's what you wanted")
	Input.action_release("use")
	await frames(150)
	con.run("box tug")
	a.hud.known.breath = 9
	Input.action_press("use")
	await until_frames(func() -> bool: return p.reach.dark.breath > 0, 600)
	check(p.reach.dark.thing.get("what", "") == "steel", "or the box holds a breath with that find still in the player's hand")
	p.reach.dark.breath = 0.2
	Input.action_release("use")
	await frames(30)
	check(p.reach.how == "tug", "and wants the find back")
	p.holds.drop("jaws")
	con.run("box lure")
	Input.action_press("use")
	await until_frames(func() -> bool: return p.reach.dark.thing.get("what", "") == "lure", 300)
	check(p.reach.how == "in" and box_glows(a), "or something that only looks like the find")
	p.holds.drop("box")
	Input.action_release("use")
	await frames(10)
	con.run("box whole")
	Input.action_press("use")
	await until_frames(func() -> bool: return p.reach.how == "bitten", 600)
	p.reach.grip = 1.5
	await frames(3)
	check(a.mystery().hole.wrecked, "or the zombie the player asked for")
	p.holds.drop("throat")
	Input.action_release("use")
	await frames(60)

func box_glows(a) -> bool:
	return a.mystery().hole.glow != Color.BLACK

func until_frames(what: Callable, most: int) -> void:
	for i in most:
		if what.call():
			return
		await physics_frame

func at_the_end(a, p) -> void:
	var box: Node3D = await fresh(a, p)
	await reach_in(a, p, 0.6)
	a.next = Node3D.new()
	await frames(120)
	Input.action_release("use")
	check(p.guns.any(func(g): return g.id not in ["pistol", "smg"]) and free_again(p) and not box.paid, "everybody's dead while your arm is in there: you get what's nearest")
	a.cash = 1000
	await tap_f(5)
	check(a.cash == 1000 and p.reach.how == "", "and once the floor is cleared the box stays shut (%s)" % box.prompt())
	a.next.free()
	a.next = null
	box = await fresh(a, p)
	await reach_in(a, p, 0.3)
	await tap_key("back")
	Input.action_release("use")
	await frames(50)
	check(a.cash == 50 and box.paid, "paid, and nothing to show for the money")
	a.next = Node3D.new()
	await frames(5)
	check(a.cash == 1000 and not box.paid, "then you get your money back")
	a.next.free()
	a.next = null
