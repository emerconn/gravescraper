extends "res://test/test_fps.gd"
# The dead tree and what lasts from climb to climb (nails.gd, yew.gd), and what the upgrades from the tree do (knacks.gd).
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_graveyard.gd -- graveyard

const Nails := preload("res://game/nails.gd")
const Settings := preload("res://game/settings.gd")
const FILE := "user://graveyard_of_the_suite.cfg"

func _initialize() -> void:
	for part: String in Array(OS.get_cmdline_user_args()).filter(has_method) if OS.get_cmdline_user_args().size() > 1 else ["table", "nothing_saved", "climbs", "ends_the_run", "place", "kits", "stands", "ways_up", "throws", "shots_and_ice", "sodas", "pockets_in_the_air", "pockets_on_the_ground"]:
		Nails.path = Nails.FILE
		Nails.tries = false
		await call(part)
	DirAccess.remove_absolute(FILE)
	await finish()

# The tree as after some climbs, and nothing of that is saved.
func grown(ids: Array, nails := 0) -> void:
	Nails.tries = true
	Nails.real = false
	Nails.nails = nails
	Nails.open.assign(ids)
	Nails.kit = ""
	Nails.stones = []
	Nails.deepest = 0

# Everything on the tree can be reached and paid for, and says what the thing does in few words.
func table() -> void:
	var a: Node3D = await new_game()
	var cost := 0
	var lost := []
	var long := []
	for id: String in Nails.ALL:
		var of: Dictionary = Nails.ALL[id]
		cost += of.price
		if of.on not in Nails.BRANCHES or of.has("after") and Nails.ALL[of.after].on != of.on:
			lost.append(id)
		if Nails.name_of(id).length() > 24 or Nails.what_of(id).length() > 88 or id in a.Perks.ALL and Nails.what_of(id).length() > 42:
			long.append(id)
	check(Nails.ALL.size() == 49 and lost.is_empty(), "forty-nine things hang on the tree, each on a branch %s" % [lost])
	check(Nails.ALL.keys().filter(func(id: String) -> bool: return Nails.ALL[id].on == "pockets").size() == 2 * a.Shop.Kit.ALL.size(), "two things for everything the player can carry on 3 and 4, and for the hook")
	for id: String in ["flap", "flap2", "dive", "gust"]:
		check(Nails.ALL[id].on == "wings" and Nails.in_reach(id) == (id == "flap"), "%s hangs on the branch of the wings" % Nails.name_of(id))
	check(long.is_empty(), "and each says in few words what the thing does %s" % [long])
	check(cost > 180 and cost < 220, "the whole tree costs %d nails" % cost)
	var hidden: Array = a.Perks.ALL.keys().filter(func(id: String) -> bool: return a.Perks.ALL[id].has("grown")) + a.Floors.TWISTS.keys().filter(func(id: String) -> bool: return a.Floors.TWISTS[id].has("grown"))
	check(hidden.size() == 14 and hidden.all(func(id: String) -> bool: return id in Nails.ALL), "whatever is hidden at first hangs on the tree")
	var rng := RandomNumberGenerator.new()
	var dealt := {}
	for i in 300:
		rng.seed = i
		for id: String in a.Perks.deal([], 3, rng):
			dealt[id] = true
	check(dealt.size() == 22 and dealt.keys().all(func(id: String) -> bool: return not a.Perks.ALL[id].has("grown")), "a new player finds every old upgrade in the coffins, and none from the tree (%d)" % dealt.size())
	Nails.open.assign(Nails.ALL.keys())
	for i in 600:
		rng.seed = i
		for id: String in a.Perks.deal([], 3, rng):
			dealt[id] = true
	check(dealt.size() == 32, "and later the new upgrades as well (%d)" % dealt.size())
	Nails.open.clear()
	a.free()

func nothing_saved() -> void:
	var a: Node3D = await new_game()
	check(not Nails.real and Nails.open.is_empty() and Nails.nails == 0, "in a test the tree is bare, and nothing is saved")
	a.hud.console.run("tree 7")
	a.hud.console.run("tree march")
	check(Nails.tries and not Nails.real and Nails.nails == 7 and Nails.has("march") and "march" in a.Floors.grown, "the console gives nails and hangs things up")
	a.free()
	a = await new_game()
	check(Nails.nails == 7 and Nails.has("march"), "which is still there after a death")
	a.hud.console.run("tree real")
	check(Nails.nails == 0 and not Nails.has("march"), "until the player wants the player's own tree back")
	a.free()

# A player climbs, dies, and finds the nails again in the next game.
# END THE RUN in the pause (the user, 2026-12-31): two clicks, the nails so far, and the headstone of the start. And with friends only the player leaves.
func ends_the_run() -> void:
	for friends: bool in [false, true]:
		DirAccess.remove_absolute(FILE)
		Nails.path = FILE
		var a: Node3D = await new_game()
		current_scene = a
		a.hud.lie_down()
		var g = a.hud.grave
		a.need_mouse = true # or nothing is ever paused
		var says := func() -> Array: return g.spots.filter(func(s: Dictionary) -> bool: return s.use == g.ends_run if s.has("use") else false).map(func(s: Dictionary) -> String: return s.name.text)
		await frames(4)
		check(g.how == "menu" and says.call() == [""], "before a run there is nothing to end %s" % [says.call()])
		a.go_to_floor(3)
		if friends:
			a.Net.Host.Meet.Post.at = "" # no suite asks the internet for anything
			check(a.Net.host(), "a room for friends is open")
			a.coop = a.Coop.new(a, a.Net.us)
		await frames(4)
		check(g.how == "pause" and says.call() == ["LEAVE THE FRIENDS" if friends else "END THE RUN"], "in the middle of a run there is a way out %s" % [says.call()])
		g.ends_run()
		await frames(2)
		check(says.call() == ["SURE? CLICK AGAIN"] and current_scene == a, "the first click only asks %s" % [says.call()])
		g.clock += 4
		await frames(2)
		g.ends_run()
		await frames(2)
		check(current_scene == a, "and much later the next click asks again")
		g.ends_run()
		await frames(8)
		var b: Node3D = current_scene
		check(not is_instance_valid(a) and b and b.wave == 0 and not b.playing and not b.coop and not b.Net.us, "the second click leads back to the start")
		check(Nails.nails > 0 and Nails.stones.size() == 1, "and the nails so far are paid (%d)" % Nails.nails)
		b.queue_free()
		await frames(3)

func climbs() -> void:
	DirAccess.remove_absolute(FILE)
	Nails.path = FILE
	var a: Node3D = await new_game()
	check(Nails.real and Nails.nails == 0, "a new player has no nails")
	a.go_to_floor(1)
	a.wave = 1
	a.Epitaph.death = 3
	a.game_over()
	check(Nails.nails == Nails.PAYS.first and Nails.stones.size() == 1 and Nails.stones[0][0] == 1, "the first death brings %d nails and a stone, even on floor 1" % Nails.nails)
	a.free()
	a = await new_game()
	check(Nails.nails == Nails.PAYS.first and Nails.stones.size() == 1 and Nails.deepest == 1, "the next game knows that")
	a.wave = 1
	Nails.since = 1
	a.game_over()
	check(Nails.nails == Nails.PAYS.first and Nails.stones.size() == 2, "a second death on floor 1 brings a stone and no nails")
	a.free()
	a = await new_game()
	Nails.since = 1
	a.wave = 6
	for n in range(1, 6):
		a.player.last.settled[n] = 0
	a.player.guns.assign([a.Guns.make("pistol"), a.Guns.make("smg")])
	a.player.perks.assign(["feet", "kin"])
	var jobs := range(1, 6).filter(func(n: int) -> bool: return a.Goals.of(1, n) != "").size()
	a.game_over()
	var due: int = 4 * Nails.PAYS.floor + 5 * Nails.PAYS.record + Nails.PAYS.boss + jobs * Nails.PAYS.job
	check(Nails.nails == Nails.PAYS.first + due and Nails.gain.size() >= 3, "five floors, a boss and a record bring %d nails (%s)" % [due, Nails.gain])
	check(Nails.gun == "smg" and Nails.perk == "kin" and Nails.deepest == 6, "and the tree remembers the gun, an upgrade and the floor")
	a.game_over()
	check(Nails.stones.size() == 3, "one climb is one stone")
	var before: int = Nails.nails
	check(Nails.buys("slam") and not Nails.buys("slam") and not Nails.buys("trip") and Nails.nails == before - Nails.ALL.slam.price, "a thing is paid once, and never before the thing that has to hang there first")
	a.free()
	a = await new_game()
	check(Nails.has("slam") and Nails.nails == before - Nails.ALL.slam.price, "and hangs there in the next game")
	a.hud.console.run("money 5")
	a.wave = 9
	a.game_over()
	check(Nails.stones.size() == 3, "a climb with help from the console brings nothing")
	a.free()
	a = await new_game()
	Nails.since = 5 # a friend who came in later
	a.wave = 6
	for n in range(1, 6):
		a.player.last.settled[n] = 0
	before = Nails.nails
	a.game_over()
	check(Nails.nails - before == Nails.PAYS.floor + Nails.PAYS.boss, "a friend who joins on floor 5 is only paid from there on (%d)" % (Nails.nails - before))
	Nails.starts_over()
	a.free()
	a = await new_game()
	check(Nails.nails == 0 and Nails.open.is_empty() and Nails.stones.is_empty(), "a player can start over")
	a.free()
	var broken := ConfigFile.new()
	for key: String in ["nails", "open", "stones", "kit", "gun"]:
		broken.set_value("tree", key, {nails = "many", open = [3, "slam", "nonsense"], stones = [[1], "x", [2, 3, 4, "", 5, true]], kit = "will", gun = 9}[key])
	broken.save(FILE)
	a = await new_game()
	check(Nails.nails == 0 and Nails.open == ["slam"] and Nails.stones.size() == 1 and Nails.kit == "" and Nails.gun == "", "a broken file never stops the game")
	a.free()
	DirAccess.remove_absolute(FILE)

# The player goes to the tree with a click on the tab, nails something up, and comes back.
func place() -> void:
	var a: Node3D = await new_game()
	grown(["slam"], 5)
	Nails.stones = [[3, 120, 4, "FOUR AT ONCE", 5, false], [6, 0, 3, "", 2, true]]
	a.need_mouse = true # or the grave shuts at once
	a.playing = false
	a.hud.lie_down()
	var grave: Node3D = a.hud.grave
	grave.open("menu")
	await frames(5)
	var tab: Array = grave.spots.filter(func(s: Dictionary) -> bool: return s.get("tab", "") == grave.Yew.TAB)
	check(tab.size() == 1, "a tab leads to the tree")
	tab[0].use.call()
	var yew: Node3D = grave.yew
	for i in 300:
		await frames(1)
		if yew.up >= 1:
			break
	check(yew.up >= 1 and yew.visible and yew.things.size() == 49 and yew.stones.size() == 2 and grave.pages.page == "MENU", "the player stands before the tree, with a stone for each climb")
	check(not grave.writing.any(func(n: Node3D) -> bool: return n.visible), "no writing of the grave is in the way")
	# First the whole tree: the mouse finds each branch, and a click leads up to the branch. There the mouse finds everything that hangs there (the user, 2026-12-31: "hard to see the upgrades, read the text")
	var size: Vector2 = root.get_visible_rect().size
	var on_screen := func(of: Node3D) -> Rect2:
		var all := Rect2()
		for m: GeometryInstance3D in ([of] if of is GeometryInstance3D else []) + of.find_children("*", "GeometryInstance3D", true, false):
			var box: AABB = m.get_meta("size", m.get_aabb()) # many boxes in one have no size without a display
			if not box.has_surface():
				continue
			for k in 8:
				var dot: Vector2 = grave.eye.unproject_position(m.global_transform * box.get_endpoint(k))
				all = all.expand(dot) if all.has_area() or k else Rect2(dot, Vector2.ZERO)
		return all
	var lost := []
	var covered := []
	var small := []
	check(yew.spans.size() == Nails.BRANCHES.size() and yew.order().size() == Nails.BRANCHES.size(), "every branch of the tree has a place and a sign (%d)" % yew.spans.size())
	for branch: String in yew.order():
		var middle: Vector2 = yew.spans[branch].get_center()
		grave.pointer = grave.eye.unproject_position(yew.to_global(Vector3(middle.x, middle.y, yew.FRONT if branch != "kits" else yew.KITS.z)))
		await frames(1)
		if yew.over != branch or not Rect2(Vector2.ZERO, size).has_point(grave.pointer):
			lost.append([branch, yew.over, grave.pointer])
		yew.uses(branch)
		await frames(110)
		var tags := {}
		for id: String in yew.things:
			if Nails.ALL[id].on != branch:
				continue
			grave.pointer = grave.eye.unproject_position(yew.to_global(yew.things[id].at))
			await frames(1)
			if yew.over != id or not yew.things[id].tag.is_visible_in_tree():
				lost.append([id, yew.over, grave.pointer])
			tags[id] = on_screen.call(yew.things[id].paper)
			if not Rect2(Vector2.ZERO, size).grow(1).encloses(tags[id]):
				lost.append([id, "tag off the screen", tags[id]])
			if tags[id].size.y < size.y * 0.03 or yew.things[id].price.text == "":
				small.append([id, tags[id].size])
		for id: String in tags:
			for other: String in tags:
				if id < other and tags[id].intersection(tags[other]).get_area() > tags[id].get_area() * 0.12:
					covered.append([id, other])
		if not on_screen.call(yew.planks[branch].name).intersects(Rect2(Vector2.ZERO, size)):
			lost.append([branch, "no sign"])
		yew.steps_back()
		await frames(110)
	check(lost.is_empty(), "the mouse finds every branch, and close up everything on the branch %s" % [lost])
	check(small.is_empty() and covered.is_empty(), "each thing has a tag that is big enough to read, and no tag covers another tag %s %s" % [small, covered])
	# No sign hangs in the air (POCKETS did): behind each sign there is wood
	var wood: Array = []
	for m: Node in yew.get_children():
		wood.append_array(m.get_meta("boxes") if m.has_meta("boxes") else [])
	var loose: Array = yew.LIMBS.reduce(func(all: Array, l: Array) -> Array: return all + l[2], []).filter(func(branch: String) -> bool:
		var back: Vector3 = yew.planks[branch].at
		return not wood.any(func(b: Array) -> bool:
			var in_box: Vector3 = (b[0].affine_inverse() * Vector3(back.x, yew.spans[branch].end.y - 0.62, 0.0)).abs() * 2
			return in_box.x < b[1].x + 0.3 and in_box.y < b[1].y + 0.3 and in_box.z < b[1].z + 0.3))
	check(loose.is_empty(), "every sign is nailed to the wood %s" % [loose])
	# What something else has to come before hangs on a chain under a padlock, and the lock goes with the last nail
	yew.freshens()
	var locks: Array = yew.things.keys().filter(func(id: String) -> bool: return yew.things[id].lock.visible != (Nails.ALL[id].has("after") and not Nails.in_reach(id)))
	check(locks.is_empty() and yew.things.rites.lock.visible and not yew.things.chute.lock.visible, "a padlock hangs on everything that needs another thing first %s" % [locks])
	yew.goes_to("evictor")
	yew.over = "trip"
	yew.uses("trip")
	yew.uses("chute")
	check(Nails.has("chute") and not Nails.has("trip") and Nails.nails == 1, "a click pays for what the branch has grown to, and for nothing else")
	check(not yew.things.chute.fire.visible and yew.things.chute.price.text != "YOURS", "the nails go in one by one")
	await frames(90)
	check(yew.things.chute.fire.visible and yew.things.chute.price.text == "YOURS" and yew.things.missile.price.text == "5 NAILS" and yew.things.rites.price.text == "LOCKED", "then the thing is the player's, and a candle burns")
	yew.hits()
	yew.hits()
	await frames(320)
	check(yew.chops == 0 and Nails.has("chute"), "two blows with the axe do nothing for good")
	for i in 3:
		yew.hits()
	check(Nails.open.is_empty() and yew.stones.is_empty(), "three blows cut everything down")
	yew.steps_back()
	check(yew.near == "" and yew.wants, "Esc leads back from a branch to the whole tree")
	yew.steps_back()
	check(not yew.wants, "and from there into the grave")
	for i in 300:
		await frames(1)
		if yew.up <= 0:
			break
	check(not yew.visible and grave.writing.any(func(n: Node3D) -> bool: return n.visible), "and the player lies in the grave again, with the writing on the walls")
	# Never in the middle of a climb (the user)
	var tabs := func() -> int: return grave.spots.filter(func(s: Dictionary) -> bool: return s.get("tab", "") == grave.Yew.TAB).size()
	grave.open("pause")
	yew.opens()
	check(tabs.call() == 0 and not yew.wants, "in the pause of a climb no tab leads to the tree")
	grave.open("menu")
	check(tabs.call() == 1, "and after the climb the tab is back")
	a.free()

func kits() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	grown(Nails.KITS)
	Nails.perk = "kin"
	var ids := func() -> Array: return p.guns.map(func(g: Dictionary) -> String: return g.id)
	Nails.takes("digger", a)
	await frames(2)
	check(ids.call() == ["pistol", "sawed_off"] and p.max_health == 75 and p.health == 75, "GRAVEDIGGER: a sawed-off, and less health %s" % [ids.call()])
	p.add_perk("skull")
	check(p.max_health == 150, "THICK SKULL counts from there")
	Nails.takes("hanged", a)
	check(ids.call() == ["hangman"] and p.max_health == 100 and p.perks.is_empty(), "THE HANGED MAN: only the rope")
	Nails.takes("bearer", a)
	check(p.kit.have[0] == "drone" and p.hook.has and ids.call() == ["pistol"], "PALLBEARER: a drone and the hook")
	a.wave = 1
	a.cash = 0
	a.earn(100)
	check(a.cash == 0 and a.score == 100, "and floor 1 pays nothing")
	a.wave = 0
	Nails.takes("barman", a)
	check(p.perks == ["hands"] and Nails.soda(2000) == 3000, "BARTENDER: QUICK HANDS, and dear sodas")
	Nails.takes("will", a)
	check(p.perks == ["kin"] and p.max_health == 75, "LAST WILL: an upgrade of the last climb")
	Nails.takes("will", a)
	check(Nails.kit == "" and ids.call() == ["pistol"] and p.max_health == 100 and p.perks.is_empty(), "a second click takes the kit away again")
	a.wave = 2
	Nails.takes("digger", a)
	check(ids.call() == ["pistol"], "during a climb nothing changes")
	a.free()
	Nails.kit = "digger"
	a = await new_game()
	check(a.player.guns.size() == 2, "and the next climb begins with the kit")
	a.free()

func stands() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	grown(["shovel", "peace", "fourth", "heir", "trade", "surprise", "happy"])
	Nails.gun = "minigun"
	var market := func(n: int) -> Dictionary:
		a.go_to_floor(n)
		a.timer = INF
		a.to_spawn = 0
		p.perks.clear()
		over_at_once(a)
		await frames(60)
		var all := {}
		for s in get_nodes_in_group("shops"):
			if s.get_parent() == a.level:
				all[s.kind] = s
		return all
	var there: Dictionary = await market.call(1)
	check(there.gun.item == "minigun" and there.gun.price() == Nails.HEIR_PRICE, "HEIRLOOM: floor 1 sells the gun the player died with")
	check(a.yard.coffins.size() == 4 and there.redeal.price() == 0, "FOURTH COFFIN and FREE SHOVEL")
	var close := []
	for c: Node3D in a.yard.coffins + [there.redeal]:
		for other: Node3D in a.yard.coffins + [there.redeal, there.kit] + ([there.bet] if there.has("bet") else []):
			if c != other and Vector2(c.position.x - other.position.x, c.position.z - other.position.z).length() < 0.85:
				close.append([c.item, other.kind])
	check(close.is_empty(), "and no coffin stands in another stand %s" % [close])
	there.redeal.use()
	check(a.yard.deals == 2 and there.redeal.price() == 250, "only the first DIG AGAIN is free")
	await frames(30)
	var left: Array = a.yard.coffins.slice(1).map(func(c: Node3D) -> String: return c.item)
	a.yard.coffins[0].use()
	check(Nails.buried == left, "REST IN PEACE: the others stay buried %s" % [left])
	var rng := RandomNumberGenerator.new()
	var back := 0
	for i in 100:
		rng.seed = i
		back += a.Perks.deal(Nails.buried, 4, rng).filter(func(id: String) -> bool: return id in left).size()
	check(back == 0, "for the whole climb")
	there = await market.call(2)
	check(there.soda.can_price("skull") == 0, "HAPPY HOUR: the first can is free")
	Nails.drunk = true
	check(there.soda.can_price("skull") == 2500, "and the second is not")
	p.guns.assign([a.Guns.make("pistol"), a.Guns.make("rifle")])
	p.loadout.equip(1)
	there.gun.item = "revolver"
	check(there.gun.price() == 1200 - 750, "TRADE-IN: the old gun pays half of what a new one costs")
	a.cash = 5000
	there.gun.use()
	check(p.weapon().id == "revolver" and p.weapon().get("fit", "") != "" and a.cash == 5000 - 450, "SURPRISE INSIDE: a special part is on the new gun (%s)" % p.weapon().get("fit", ""))
	a.free()

# A choice of floors that the leader's tree brings.
func ways_up() -> void:
	var a: Node3D = await new_game()
	grown([])
	var twists := func() -> Dictionary:
		var found := {}
		for tower in range(1, 60):
			for n in [3, 4, 6, 9]:
				found[a.Floors.other_way(tower, n).twist] = true
		return found
	a.Floors.grown.clear()
	check(twists.call().keys().all(func(id: String) -> bool: return not a.Floors.TWISTS[id].has("grown")), "no twist of the tree comes before the tree has the twist")
	a.Floors.grown.assign(["march", "gas"])
	var now: Dictionary = twists.call()
	check(now.has("march") and now.has("gas") and not now.has("glass"), "and later only what the leader has nailed up %s" % [now.keys()])
	var p = a.player
	a.Floors.picked = {6: {plan = "yard", twist = "glass"}}
	a.go_to_floor(6)
	a.timer = INF
	p.health = 100
	p.safe = -1.0
	p.hurt(20, p.position + Vector3.FORWARD)
	check(p.health == 60 and p.knacks.harder() == 2.0, "GLASS BONES: blows and shots do twice as much (%d)" % p.health)
	a.Floors.picked = {6: {plan = "yard", twist = "gas"}}
	a.go_to_floor(6)
	a.timer = INF
	a.alive = 9
	var spot: Vector3 = p.position + Vector3(4, 0, 0)
	var one = dummy(a, spot)
	var beside := []
	for k in 5: # a hit enemy sometimes clings to life for a moment, but hardly ever all of five
		beside.append(dummy(a, spot + Vector3(1.4, 0, k * 0.8 - 1.6)))
		beside[k].health = 40
	one.hurt(200000)
	check(beside.all(func(e) -> bool: return e.health > 0), "BAD GAS: there is a moment to get away")
	check(p.knacks.bloats.size() == 1 and p.knacks.bloats[0][3], "in which the body swells")
	await frames(110)
	check(p.knacks.bloats.all(func(b: Array) -> bool: return b[0] != one), "then the body bursts, wherever the body lies by then")
	p.knacks.bursts(spot + Vector3(1.4, 1.0, 0), true) # one body in twenty is hurled out of reach of the neighbours before the body bursts
	await frames(20)
	check(beside.any(func(e: Variant) -> bool: return not is_instance_valid(e) or e.health <= 0), "and a burst takes along the enemies around")
	a.free()

func range_with(perks: Array) -> Array:
	var a: Node3D = await on_the_range()
	var p = a.player
	for id: String in perks:
		p.add_perk(id)
	p.guns.assign([a.Guns.make("revolver")])
	p.loadout.equip(0)
	p.position = Vector3(18, 0, 3)
	p.rotation.y = PI
	clear(a)
	await frames(30)
	return [a, p]

# HARD LANDING, GOLDEN PARACHUTE, MEAT MISSILE, PENALTY KICK and TRIP HAZARD.
func throws() -> void:
	var on: Array = await range_with(["slam", "chute", "missile", "penalty", "trip"])
	var a: Node3D = on[0]
	var p = on[1]
	var near = dummy(a, Vector3(18, 0, 5))
	p.velocity.y = p.JUMP
	await frames(70)
	check(not near.thrown and near.health == 100000, "a jump on level ground does nothing")
	p.position.y = 1.6
	p.velocity = Vector3.UP * p.JUMP
	await frames(60)
	check(near.thrown or near.health < 100000, "HARD LANDING: a jump from higher up floors enemies")
	clear(a)
	p.weapon().ammo = 1
	var rounds: int = p.weapon().reserve
	p.knacks.loads()
	check(p.weapon().ammo == p.weapon().stats.mag and p.weapon().reserve == rounds - p.weapon().stats.mag + 1, "GOLDEN PARACHUTE: the rounds come out of the player's reserve")
	var crawler = dummy(a, Vector3(18, 0, 5))
	Wounds.start_legless(crawler)
	var target = dummy(a, Vector3(18, 0, 11))
	target.health = 60
	await frames(3)
	crawler.launch(Vector3.BACK, 14)
	check(p.knacks.flung.size() == 1, "MEAT MISSILE: the crawler is on the way")
	await frames(150)
	check(p.knacks.flung.is_empty() and (not is_instance_valid(crawler) or crawler.health <= 0), "and explodes")
	clear(a)
	var tripped = dummy(a, Vector3(20, 0, 6))
	var victim = dummy(a, Vector3(18, 0, 6))
	victim.sever(3, Vector3.UP * 3)
	victim.lose(3)
	await frames(2)
	check(tripped.thrown and not victim.thrown, "TRIP HAZARD: the lost arm trips the next enemy")
	clear(a)
	await frames(30)
	var goal = dummy(a, Vector3(18, 0, 10))
	var way: Vector3 = p.knacks.shoots(Vector3(18, 0.2, 4))
	check(way.z > 18 and absf(way.x) < 2, "PENALTY KICK: the limb flies at the enemy (%.0f m/s)" % way.length())
	var ball: RigidBody3D = a.gib_body(a.mesh_box(Vector3.ONE * 0.2, a.bone), Transform3D(Basis(), Vector3(18, 0.4, 4)), AABB(Vector3.ONE * -0.1, Vector3.ONE * 0.2), way)
	p.knacks.kicked.append([ball, 0.0])
	await frames(40)
	check(goal.health < 100000, "and hurts the enemy")
	a.free()

# MOMENT OF SILENCE, LAST RITES, ICE PICK, COLD SHOULDER and THIN ICE.
func shots_and_ice() -> void:
	var on: Array = await range_with(["silence"])
	var a: Node3D = on[0]
	var p = on[1]
	var hit := func(e, piece := 0) -> int:
		await frames(3)
		p.camera.rotation = Vector3.ZERO
		aim(p, e.pieces[piece].mesh.global_position)
		p.shots.shoot(p.weapon())
		return 100000 - e.health
	p.knacks.still = 0.0
	var plain: int = await hit.call(dummy(a, Vector3(18, 0, 8)))
	clear(a)
	await frames(150)
	check(p.knacks.hushed(), "MOMENT OF SILENCE: two seconds without a step")
	var loud: int = await hit.call(dummy(a, Vector3(18, 0, 8)))
	check(loud > plain * 2.7 and not p.knacks.hushed(), "the next shot does three times as much, and only that shot (%d to %d)" % [loud, plain])
	clear(a)
	p.perks.assign(["rites"])
	p.weapon().ammo = 1
	var last = dummy(a, Vector3(18, 0, 8))
	last.health = 10
	await hit.call(last, 1) # in the head: an enemy who is hit in the body sometimes clings to life for a moment
	check(p.weapon().ammo >= p.weapon().stats.mag - 1, "LAST RITES: a kill with the last round loads the gun (%d)" % p.weapon().ammo)
	clear(a)
	p.perks.assign(["pick"])
	var cold = dummy(a, Vector3(18, 0, 8))
	cold.chill(0.6, 0, 100)
	await frames(4)
	p.weapon().ammo = 4
	p.camera.rotation = Vector3.ZERO
	aim(p, cold.pieces[1].mesh.global_position)
	p.shots.shoot(p.weapon())
	check(p.weapon().ammo == 4, "ICE PICK: a cold head costs no round (%d)" % p.weapon().ammo)
	clear(a)
	p.perks.assign(["shoulder"])
	var bully = dummy(a, Vector3(18, 0, 4.4))
	await frames(2)
	p.safe = -1.0
	p.hurt(5, bully.position)
	check(bully.frozen > 0, "COLD SHOULDER: the enemy who hits freezes")
	clear(a)
	p.perks.assign(["ice"])
	p.stamina = 1.0
	p.dodge(Vector2(0, -1))
	await frames(40)
	check(p.smith.glazed.size() >= 2, "THIN ICE: a dodge leaves ice (%d)" % p.smith.glazed.size())
	a.free()

func sodas() -> void:
	var on: Array = await range_with(["feet", "skull", "hands", "grip"])
	var a: Node3D = on[0]
	var p = on[1]
	grown(["breather", "stubborn", "sleight", "encore"])
	p.stamina = 0.2
	dummy(a, Vector3(18, 0, 9)).hurt(200000)
	check(p.stamina > 0.5, "RUNNER'S HIGH: a kill gives breath")
	p.health = 20
	p.knacks.calm = 0.0
	await frames(120)
	var early: int = p.health
	await frames(400)
	check(early == 20 and p.health > 25 and p.health <= 50, "STUBBORN: after some quiet seconds the player heals (%d)" % p.health)
	await frames(900)
	check(p.health == 50, "and no further than 50 (%d)" % p.health)
	p.guns.assign([a.Guns.make("revolver"), a.Guns.make("smg")])
	p.loadout.equip(0)
	p.guns[1].ammo = 3
	await frames(180)
	check(p.guns[1].ammo == p.guns[1].stats.mag, "SLEIGHT OF HAND: the gun the player put away is loaded")
	p.lose_sodas()
	check(p.perks.size() == 4 and p.max_health == 175, "ENCORE: the first time no soda is lost")
	p.lose_sodas()
	check(p.perks.is_empty() and p.max_health == 100, "and the second time every soda")
	a.free()

# --- What the tree adds to the things on 3 and 4 ---

func crowd(a: Node3D, at: Vector3, many: int, strong := 5000) -> Array:
	var all := []
	for k in many:
		var e = dummy(a, at + Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * 0.8 * sqrt(k))
		e.health = strong
		e.max_health = strong
		all.append(e)
	return all

func hurt_of(all: Array, strong := 5000) -> int:
	return all.filter(func(e: Variant) -> bool: return not is_instance_valid(e) or e.health < strong).size()

func throws_out(a: Node3D, what: GDScript, called: String, at: Vector3, speed := Vector3.ZERO) -> Node3D:
	var d: Node3D = what.new()
	d.arena = a
	d.velocity = speed
	d.position = at
	a.game.add_child(d)
	d.name = called
	a.player.kit.flying.append(d)
	return d

func pockets_in_the_air() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var Kit = a.Shop.Kit
	stand_at(a, p, Vector3(18, 0, 20))
	a.wave = 1
	a.timer = INF
	p.god = true
	grown([])
	var plain: Node3D = throws_out(a, Kit.Quad, "drone", p.position + Vector3(0, 2.6, 0))
	grown(["battery", "bombs"])
	var q: Node3D = throws_out(a, Kit.Quad, "drone", p.position + Vector3(0, 2.6, -2))
	check(plain.lasts == Kit.Quad.LASTS and q.lasts == Kit.Quad.LASTS * 1.5 and q.left == q.lasts, "SPARE BATTERY: %d seconds, not %d" % [q.lasts, plain.lasts])
	plain.queue_free()
	var all := crowd(a, p.position + Vector3(0, 0, -9), 7)
	var bombs := 0
	var was := 0
	for k in 60 * 9:
		await frames(1)
		var now: int = get_nodes_in_group("rockets").size()
		bombs += maxi(now - was, 0)
		was = now
	check(bombs >= 2 and hurt_of(all) >= 4, "BOMB BAY: %d grenades, and %d of 7 enemies are hurt" % [bombs, hurt_of(all)])
	clear(a)
	await frames(1)
	for b in get_nodes_in_group("rockets"): # still on the way down
		b.queue_free()
	all = crowd(a, p.position + Vector3(0, 0, -2), 5)
	await frames(2)
	bombs = 0
	for k in 60 * 5:
		await frames(1)
		bombs += get_nodes_in_group("rockets").size()
	check(bombs == 0, "and no grenade comes down beside the player")
	q.queue_free()
	clear(a)
	# Three crowds, three heads
	grown(["powder", "hydra"])
	for at: Vector3 in [Vector3(-10, 0, -8), Vector3(2, 0, -16), Vector3(-12, 0, 6)]:
		crowd(a, p.position + at, 4)
	var dart: Node3D = throws_out(a, Kit.Dart, "kamikaze", p.position + Vector3(0, 90, -5), Vector3(4, 0, -18))
	dart.mood = "circle"
	var heads := []
	var goals := []
	for k in 200:
		await frames(1)
		heads = get_nodes_in_group("drones").filter(func(d: Node) -> bool: return "hatched" in d and is_instance_valid(d.mark))
		if heads.size() == 3:
			goals = heads.map(func(d: Node3D) -> Vector3: return d.goal)
			break
	check(heads.size() == 3 and dart.wide == Kit.Dart.WIDER, "HYDRA: the drone splits into three, and MORE POWDER is in each")
	check(goals.size() == 3 and range(3).all(func(i: int) -> bool: return goals[i].distance_to(goals[(i + 1) % 3]) > 5), "each head takes another crowd %s" % [goals])
	await frames(60 * 8)
	check(get_nodes_in_group("drones").is_empty() and a.alive < 50, "and all three come down")
	clear(a)
	# The Apache
	grown(["pods", "gunner"])
	all = crowd(a, p.position + Vector3(-4, 0, -6), 9, 90000)
	var big: Node3D = throws_out(a, Kit.Gunship, "apache", p.position + Vector3.UP)
	var two := 0
	var most := 0
	var shots := 0
	for k in 60 * 16:
		await frames(1)
		most = maxi(most, big.salvo)
		if big.mood == "hunt" and big.door_shots > 0 and is_instance_valid(big.foe) and is_instance_valid(big.prey):
			shots += 1
			two += int(big.foe != big.prey)
	check(most >= 3, "FULL PODS: a salvo of four or eight rockets (%d still to come)" % most)
	check(shots > 30 and two > shots * 0.7, "DOOR GUNNER: the gunner shoots at another enemy than the big gun (%d of %d steps)" % [two, shots])
	big.queue_free()
	grown([])
	a.free()

func pockets_on_the_ground() -> void:
	var a: Node3D = await new_game()
	var p = a.player
	var Kit = a.Shop.Kit
	stand_at(a, p, Vector3(18, 0, 20))
	a.wave = 1
	a.timer = INF
	p.god = true
	grown([])
	var plain: Node3D = throws_out(a, Kit.Pit, "pit", p.position + Vector3(0, 1, -9))
	grown(["deeper", "spines"])
	var pit: Node3D = throws_out(a, Kit.Pit, "pit", p.position + Vector3(0, 1, -9), Vector3(0, -4, 0))
	check(pit.lasts > plain.lasts * 1.5, "DEEPER GRAVE: open for %.1f seconds, not %.1f" % [pit.lasts, plain.lasts])
	pit.t = pit.OPENS + pit.lasts
	plain.t = pit.t
	check(pit.reach() > plain.reach() + 3, "and pulls from %.1f m, not %.1f" % [pit.reach(), plain.reach()])
	plain.queue_free()
	pit.queue_free()
	var mouth: Vector3 = p.position + Vector3(0, 1.2, -5)
	var all := []
	for k in 16: # only where no wall is between
		var at := mouth + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 16) * 5
		if all.size() < 6 and a.ray(mouth, at, a.WORLD).is_empty() and a.is_roof(at):
			all += crowd(a, at - Vector3.UP * 1.2, 1)
	await frames(3)
	Kit.Pit.spits(a, mouth, 24)
	await frames(50)
	check(hurt_of(all) >= 5, "BONES TO SPARE: the bones go through %d of 6 enemies" % hurt_of(all))
	clear(a)
	# Judgement
	grown(["verdict", "second"])
	var near := crowd(a, p.position + Vector3(0, 0, -7), 4, 90000)
	var far := crowd(a, p.position + Vector3(-11, 0, -7), 4, 90000)
	p.camera.look_at(p.position + Vector3(0, 0, -7))
	var fire: Node3D = throws_out(a, Kit.Judge, "judge", p.position)
	await frames(60 * 2)
	var both: Array = get_nodes_in_group("drones").filter(func(d: Node) -> bool: return "hunts" in d)
	check(fire.wide == 1.5 and both.size() == 2 and both[1].hunts and both[1].wide < 1, "HARSH VERDICT and SECOND PILLAR: one pillar %.1f times as wide, and a thin one (%d)" % [fire.wide, both.size()])
	await frames(60 * 4)
	check(hurt_of(near, 90000) >= 3 and hurt_of(far, 90000) >= 2, "the player burns the near crowd, and the second pillar goes for the other crowd (%d, %d)" % [hurt_of(near, 90000), hurt_of(far, 90000)])
	await frames(60 * 4)
	clear(a)
	# The iron coffin
	grown([])
	var thin: Node3D = throws_out(a, Kit.Mech, "mech", p.position + Vector3(0, 1, -3))
	grown(["plate", "steam"])
	var thick: Node3D = throws_out(a, Kit.Mech, "mech", p.position + Vector3(0, 1, -3))
	check(is_equal_approx(thick.whole, thin.whole * 1.5), "THICK PLATE: %d, not %d" % [thick.whole, thin.whole])
	thin.queue_free()
	thick.comes_down(thick.lands_at(p.position + Vector3(0, 0, -4)))
	for k in 400:
		await frames(1)
		if thick.mood == "open":
			break
	thick.board()
	for k in 300:
		await frames(1)
		if thick.worn():
			break
	# None in front: the coffin sometimes tears an enemy apart, and two enemies are too few for the steam
	all = crowd(a, p.position + Vector3(0, 0, 2.2), 1) + crowd(a, p.position + Vector3(2.2, 0, 0), 1) + crowd(a, p.position + Vector3(-2.2, 0, 0), 1)
	await frames(4)
	var stood: Array = all.map(func(e: Node3D) -> Vector3: return e.position)
	thick.last_hit = 9.0
	thick.hit(5, p.position + Vector3(0, 0, -2))
	await frames(50)
	var flew: int = range(3).filter(func(i: int) -> bool: return not is_instance_valid(all[i]) or all[i].position.distance_to(stood[i]) > 2 or not all[i].parts.is_empty()).size()
	check(thick.boiler > 0 and flew == 3, "BOILING OVER: %d of 3 enemies fly" % flew)
	thick.queue_free()
	p.suit = null
	grown([])
	a.free()
