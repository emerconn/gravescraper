# Sets off everything big that happens in the game, and says how long the slowest frame of each event took.
#   SIZE=1728x1080x2 node test/film.mjs test/spikes.gd
# Nothing here should take over 8.3 ms, except going to another floor, which only the console does.
player.god = true
var from := Vector3(8, 0, 22)
var crowd := func(n: int) -> void:
	for e in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("bodies"):
		e.free()
	player.position = from
	player.velocity = Vector3.ZERO
	player.rotation.y = 0
	for k in n:
		put(["walker", "runner", "spitter", "walker", "host"][k % 5], -4.5 + k % 8 * 1.2, 5.0 + k / 8 * 1.6)
	await get_tree().create_timer(0.6).timeout
# Programs the graphics chip had to compile. Each one is a standstill on the first evening with a new version, 0.6 seconds for a new shader: draw the new thing in warmup.gd
var compiled := func() -> int:
	return [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW].reduce(func(sum: int, m: int) -> int: return sum + int(Performance.get_monitor(m)), 0)
var watch := func(what: String, secs: float) -> void:
	var all: Array[float] = []
	var t := 0.0
	var had: int = compiled.call()
	while t < secs:
		var before := Time.get_ticks_usec()
		await get_tree().process_frame
		all.append((Time.get_ticks_usec() - before) / 1000.0)
		t += all[-1] / 1000
	all.sort()
	print("FILM %s %s: slowest %.1f ms, then %.1f and %.1f%s" % ["SLOW" if all[-1] > 8.3 else "ok  ", what, all[-1], all[-2], all[-3], ", NOT IN THE WARM-UP: %d programs" % (compiled.call() - had) if compiled.call() > had else ""])
await get_tree().create_timer(18.0).timeout # macOS holds a new app at 120 frames a second for a while
await crowd.call(16)
await watch.call("sixteen zombies", 1.0)
power_up("nuke")
await watch.call("kaboom, everyone burning", 9.0)
await watch.call("the wave gets here", 1.5)
await watch.call("the city burning", 1.0)
city.kaboom.since = 99.0 # one light at a time
city.kaboom.fire = 0.0
await crowd.call(16)
city.lightning()
await watch.call("lightning", 0.8)
await watch.call("and the tower goes dark", 1.6)
city.bolt.home(from + Vector3(1, 3, -9))
await watch.call("lightning on your own roof", 1.2)
await crowd.call(14)
city.topple.goes()
await watch.call("the first crack in the skyscraper", 1.0)
await watch.call("the skyscraper leans", 11.0)
await watch.call("the skyscraper falls past", 2.8)
await watch.call("the skyscraper hits the street", 2.4)
await watch.call("the dust comes up here", 4.0)
await crowd.call(14)
shock.discharge(from + Vector3(0, 1.4, -6))
await watch.call("a generator catches", 0.6)
await watch.call("fourteen zombies in the generator's current", 3.2)
await watch.call("and the generator lets go of the zombies", 2.5)
var carry := func(what: String) -> Enemy: # zombies that wear what the player wants
	carriers.asked = what
	spawn_enemy()
	var e: Enemy = get_tree().get_nodes_in_group("enemies")[-1]
	e.rising = 0.0
	e.ground = from.y
	e.position = from + Vector3(0.3, 0, -4.4)
	return e
for what: String in Carrier.ALL:
	await crowd.call(10)
	var e: Enemy = carry.call(what)
	await watch.call("a carrier comes with the " + what, 0.5)
	e.hurt(e.health)
	await watch.call("and drops the gear", 1.6)
await crowd.call(10)
carry.call("ammo").wound(11, Vector3(0, 0, -0.2), 30)
await watch.call("belts going off", 2.8)
await crowd.call(10)
carry.call("bomb").position = from + Vector3(0, 0, -2)
await watch.call("beaten on the floor until the warhead cracks", 3.0)
await crowd.call(16)
for e in get_tree().get_nodes_in_group("enemies"):
	e.position = from + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.6, -2.8))
carriers.lays("axe", Transform3D(Basis(), from + Vector3(0, 1, -1)), Vector3.ZERO).taken(true)
await get_tree().create_timer(0.6).timeout
player.blows.melee()
await watch.call("an axe through sixteen", 1.5)
player.axe.drops()
city.kaboom.since = 99.0
city.kaboom.fire = 0.0
await crowd.call(10)
carry.call("bomb").wound(11, Vector3.ZERO, 30)
await watch.call("a warhead takes off", 1.4)
await get_tree().create_timer(16.0).timeout
city.kaboom.since = 99.0
city.kaboom.fire = 0.0
Carrier.Warhead.plume(self, [from + Vector3(8, 0, 0)], Vector3.RIGHT, 1.3)
await watch.call("the warhead goes off in the street", 1.5)
carriers.below()
await watch.call("and in the floor below", 1.8)
for id: String in ["pistol", "sawed_off", "smg", "revolver", "rifle", "nail_gun", "minigun", "crossbow", "bow", "tesla", "gravity", "scythe", "freeze"]:
	await crowd.call(6)
	player.guns.assign([Guns.make(id, 1), Guns.make("pistol")])
	player.loadout.equip(0)
	player.drawn = 9.0
	for k in 3:
		player.shots.shoot(player.weapon())
		await get_tree().create_timer(0.12).timeout
	await watch.call("firing the " + id, 0.7)
await crowd.call(16) # the player gets thrown: off the floor and down among the zombies, and by a friend, through all the zombies
player.camera.rotation.x = -1.35
player.shots.shoot(player.guns[0])
await watch.call("kicking yourself off the floor", 0.5)
player.velocity = -player.basis.z * 9 + Vector3.DOWN * 9
await watch.call("and down among the zombies", 1.6)
await crowd.call(16)
player.flight.lifted(-1, player.position + Vector3.UP * 3)
await watch.call("a friend's gun has you", 1.0)
player.flight.thrown([player.position * Vector3(1, 0, 1) + Vector3(0, 0.95, -11)], true, player.position + player.basis.z * 4)
await watch.call("through all the zombies", 1.6)
player.camera.rotation.x = 0
for fit: String in Guns.FITS: # and with everything the gunsmith has
	await crowd.call(12)
	player.guns.assign([Guns.make(Guns.FITS[fit].gun, 0, fit), Guns.make("pistol")])
	player.loadout.equip(0)
	player.drawn = 9.0
	player.weapon().ash = 8
	player.weapon().volts = 3
	player.weapon().black = player.weapon().ammo
	player.smith.jar = 4.0 if fit == "jar" else 0.0
	Input.action_press("shoot")
	Input.action_press("gadget")
	if fit == "tether":
		Input.action_press("aim")
	await watch.call("the " + fit, 0.8)
	for key: String in ["shoot", "gadget", "aim"]:
		Input.action_release(key)
	await get_tree().create_timer(0.1).timeout
player.guns.assign([Guns.make("sawed_off"), Guns.make("pistol")])
player.loadout.equip(0)
var seize := func(kind: String) -> Enemy: # a zombie by the throat, with the rest right behind the zombie
	await crowd.call(16)
	var e = put(kind, 0.0, 1.4)
	if kind == "floater":
		e.air = 1.0
		e.position.y += 1.9
	await get_tree().create_timer(0.1).timeout
	player.grabs.take_throat(e)
	await watch.call("a %s by the throat" % kind, 0.7)
	return e
await seize.call("walker")
for k in 12:
	player.god = false
	player.safe = 0
	player.hurt(12, player.position + Vector3(0, 0, -2))
	player.god = true
	if k < 7:
		await get_tree().create_timer(0.1).timeout
await watch.call("torn apart in your fist", 0.6)
for k in 4:
	player.blows.melee()
	await watch.call("slapping zombies with what's left of the body", 0.5)
await seize.call("host")
for k in 3:
	player.god = false
	player.safe = 0
	player.hurt(12, player.position + Vector3(0, 0, -2))
	player.god = true
await watch.call("a host opens in your fist", 2.2)
if player.leech:
	player.leech.hurt(9999)
await seize.call("runner")
Input.action_press("aim")
await get_tree().create_timer(0.3).timeout
player.shots.shoot(player.weapon())
Input.action_release("aim")
await watch.call("your gun under the zombie's chin", 0.7)
for kind: String in ["walker", "host", "floater"]:
	await seize.call(kind)
	player.blows.melee()
	await watch.call("a %s kicked off" % kind, 1.4)
await seize.call("spitter")
await watch.call("a spitter pointed at the crowd", 1.6)
player.holds.drop("throat")
for kind: String in ["brute"]: # a zombie's arm (graft.gd)
	await crowd.call(16)
	var arm: RigidBody3D = Graft.out_of_nothing(self, kind, player.position + Vector3(0, 0.4, -1.4))
	await get_tree().create_timer(0.4).timeout
	player.graft.takes(arm)
	await watch.call("a %s's arm, put on" % kind, 2.0)
	for hold: bool in [false, true] if kind == "brute" else [false]:
		for e in get_tree().get_nodes_in_group("enemies"):
			e.position = player.position + (e.position - player.position).limit_length(2.7)
		Input.action_press("melee")
		if not hold:
			await get_tree().process_frame
			await get_tree().physics_frame
			Input.action_release("melee")
		await watch.call("%s, and among sixteen zombies" % ("jumping with the arm" if hold else "swinging the arm"), 1.6)
		Input.action_release("melee")
	player.graft.gone()
player.camera.rotation.x = 0
player.guns.assign([Guns.make("bow", 2), Guns.make("pistol")])
player.loadout.equip(0)
await crowd.call(20)
player.camera.rotation.x = -0.06
player.draw = 1.0
player.shots.shoot(player.weapon())
await watch.call("a chain through twenty", 1.2)
player.camera.rotation.x = 0
player.guns.assign([Guns.make("gravity", 2), Guns.make("pistol")])
player.loadout.equip(0)
await crowd.call(16)
player.shots.shoot(player.weapon())
await get_tree().create_timer(1.0).timeout
player.camera.rotation.x = -0.25
await get_tree().process_frame
player.shots.shoot(player.weapon())
await watch.call("%d thrown at the floor" % get_tree().get_nodes_in_group("enemies").size(), 1.5)
player.camera.rotation.x = 0
await crowd.call(6)
player.loadout.equip(1)
await watch.call("swapping", 0.4)
explode(from + Vector3(0, 1, -5), 4)
blast(from + Vector3(0, 1, -5), 5, 400)
await watch.call("a big blast", 1.0)
player.blows.melee()
await watch.call("melee", 0.6)
for kind: String in ["brute", "summoner", "necromancer", "hurler", "boss", "host"]:
	await crowd.call(0)
	spawn_enemy(kind)
	await watch.call("a %s climbs out" % kind, 0.6)
	var e: Enemy = get_tree().get_nodes_in_group("enemies")[-1]
	e.unearth()
	e.position = from + Vector3(0, 0, -5)
	await get_tree().create_timer(0.2).timeout
	e.hurt(e.health)
	await watch.call("and dies", 1.4)
await crowd.call(6)
var bug := Leech.new()
bug.arena = self
bug.position = from + Vector3(0, 0.3, -2.5)
game.add_child(bug)
await watch.call("a parasite hatches", 1.8)
bug.dazed = 0.0
player.bare = 99.0
bug.leap()
await watch.call("and leaps", 0.6)
if not bug.on:
	bug.latch()
await watch.call("on your face", 1.5)
for k in 9:
	player.grip = 0.1 + k * 0.1
	await get_tree().create_timer(0.05).timeout
await watch.call("nearly off", 0.3)
player.grip = 2.0
await watch.call("torn off", 0.5)
player.stab.opens = player.stab.t
player.stab.press()
await watch.call("and finished with a knife", 2.4)
player.kit.have[0] = "drone"
player.kit.begin(0)
await watch.call("throwing a gun drone", 1.6)
await crowd.call(8)
await watch.call("and the drone shoots", 3.0)
player.kit.flying[-1].crash(Vector3.ZERO)
await watch.call("and crashes", 0.6)
await crowd.call(12)
player.kit.have[0] = "kamikaze"
player.kit.begin(0)
await watch.call("a kamikaze drone, up and down again", 7.0)
await crowd.call(16)
player.kit.have[0] = "apache"
player.kit.begin(0)
await watch.call("calling the Apache", 5.8)
await watch.call("and the Apache hunts", 8.0)
player.kit.flying[-1].left = 0.0
await watch.call("and leaves", 4.0)
await crowd.call(12)
player.kit.have[0] = "mech"
player.kit.begin(0)
await watch.call("the iron coffin comes down on twelve", 3.6)
var tank = player.kit.flying[-1]
player.position = tank.position + Vector3(0, 0, 1.8).rotated(Vector3.UP, tank.facing + PI)
await get_tree().create_timer(0.2).timeout
tank.board()
await watch.call("getting in", 3.0)
await crowd.call(16)
Input.action_press("shoot")
Input.action_press("forward")
await watch.call("the coffin's cannon in a crowd, walking", 3.0)
Input.action_release("shoot")
Input.action_release("forward")
await crowd.call(16)
put("walker", 0.0, 2.3)
Input.action_press("aim")
await watch.call("a zombie crushed in the coffin's fist", 1.8)
Input.action_release("aim")
await crowd.call(16)
Input.action_press("jump")
await get_tree().create_timer(0.3).timeout
Input.action_release("jump")
await watch.call("coming down on sixteen", 1.5)
await crowd.call(16)
player.position.z -= 5
tank.go_critical()
await watch.call("blowing up among sixteen", 4.0)
player.guns.assign([Guns.make("scythe")])
player.loadout.equip(0)
player.bare = 0.0
for i in 6:
	var one := Leech.new()
	one.arena = self
	one.position = player.position + Vector3((i - 2.5) * 0.5, 0.1, -2.0)
	game.add_child(one)
	one.rising = 0.0
	one.dazed = 9.0
	one.show()
await get_tree().create_timer(0.6).timeout
player.blows.combo = 1
player.blows.slash = 0.3
player.shots.shoot(player.weapon())
await watch.call("a nest of parasites split from above", 1.5)
await crowd.call(8)
var b2 := put("brute", 0.0, 12.0)
b2.speed = 1.8
b2.health = b2.max_health / 4
await watch.call("a brute gets furious and runs through a crowd", 4.0)
for at: Vector2i in map:
	if map[at] == "c":
		smash(at, Vector3.BACK)
		break
await watch.call("a crate breaks", 0.8)
await crowd.call(5)
for e in get_tree().get_nodes_in_group("enemies"):
	e.hurt(e.health)
await get_tree().create_timer(1.0).timeout
var n := put("necromancer", 0.0, 9.0)
n.attack = 0.0
await watch.call("raising the dead", 4.5)
await crowd.call(0)
var m := yard.stand("pap", "", from + Vector3(0, 0, -3), 0.0, 0.0)
cash = 99999
await get_tree().create_timer(1.2).timeout
m.use()
await watch.call("Pack-a-Punch", 5.4)
m.use()
await watch.call("and taking the gun back", 0.5)
var b := yard.stand("box", "", from + Vector3(0, 0, -1.4), 0.0, 0.0)
await get_tree().create_timer(1.2).timeout
await crowd.call(8)
Input.action_press("use")
await watch.call("reaching into the mystery box", 1.2)
player.reach.dark.wait = INF
player.reach.dark.wakes = INF
for what: Dictionary in [{what = "rag", id = ""}, {what = "rounds"}, {what = "steel", id = "tesla", level = 0}, {what = "lure", id = "freeze", level = 0}, {what = "hair"}, {what = "wet"}, {what = "warm"}]:
	player.reach.dark.chased = what
	player.reach.dark.chase_at = 0.0
	player.reach.dark.wait = 0.0
	await watch.call("something against your hand: " + what.what, 0.6)
	player.reach.dark.thing = {}
	player.reach.dark.wait = INF
player.reach.dark.wakes = 0.0
await watch.call("the box holds a breath", 0.7)
for by: String in ["wet", "warm"]:
	if player.reach.how != "in":
		b.dark = player.reach.Dark.new(self)
		player.reach.begin(b)
		await get_tree().create_timer(0.6).timeout
	player.reach.bitten(by)
	await watch.call("the box bites", 0.9)
	player.reach.tears_loose()
	await watch.call("and out comes " + by, 1.0)
	player.holds.drop("haul")
	await get_tree().create_timer(0.3).timeout
for loot: Dictionary in [{what = "steel", id = "freeze", level = 1}, {what = "rounds"}, {what = "rag", id = "drone"}, {what = "hair"}]:
	b.dark = player.reach.Dark.new(self)
	player.reach.begin(b)
	await get_tree().create_timer(0.6).timeout
	player.reach.got = loot
	player.reach.leave()
	await watch.call("dragging out " + loot.what, 1.8)
b.dark = player.reach.Dark.new(self)
player.reach.begin(b)
await get_tree().create_timer(0.6).timeout
player.reach.got = {what = "steel", id = "tesla", level = 0}
player.reach.leave()
await get_tree().create_timer(0.2).timeout
player.reach.caught()
await watch.call("the dark has the other end", 0.9)
player.reach.grip = 2.0
await watch.call("and you win", 1.0)
player.holds.drop("haul")
b.dark = player.reach.Dark.new(self)
player.reach.begin(b)
await get_tree().create_timer(0.6).timeout
player.reach.leave()
player.reach.caught()
await watch.call("the box nips your hand", 0.7)
Input.action_release("use")
player.holds.drop("box")
b.dark = player.reach.Dark.new(self)
player.reach.begin(b)
await get_tree().create_timer(0.6).timeout
player.reach.bitten("warm")
await get_tree().create_timer(0.4).timeout
player.reach.dare = "whole"
player.reach.tears_loose()
await watch.call("a zombie comes through the lid, by the throat", 1.2)
player.holds.drop("throat")
await crowd.call(8)
var bag := put("floater", -1.0, 6.0)
bag.air = 1.0
bag.position.y = 2.0
await get_tree().create_timer(0.3).timeout
bag.hurt(1000)
await watch.call("a floater bursts over eight zombies", 1.6)
await crowd.call(8)
for i in 3:
	var stone := put("gargoyle", i * 2.0 - 2.0, 5.0)
	stone.be("ground")
await get_tree().create_timer(0.5).timeout
for e in get_tree().get_nodes_in_group("enemies"):
	if e is Gargoyle:
		e.shed()
await watch.call("three gargoyles burst out of the stone", 1.5)
await crowd.call(0)
for i in 12:
	spawn_enemy("crow")
await watch.call("twelve crows", 2.5)
for e in get_tree().get_nodes_in_group("crows"):
	if e.get_index() % 2:
		e.recent = 30
		e.hurt(30)
	else:
		e.blasted(e.position, 100)
await watch.call("and all the crows shot or blown up at once", 1.0)
# Slipping past zombies at the last moment, and over the edge.
var rim_at := func(k: int) -> Array:
	var all := []
	for at: Vector2i in map:
		for w in Floors.WAYS:
			if map[at] == "." and map.get(at + w, " ") == " ":
				all.append([cell_center(at.x, at.y), Vector3(w.x, 0, w.y)])
	return all[k % all.size()]
await crowd.call(16)
for e in get_tree().get_nodes_in_group("enemies").slice(0, 8):
	Enemy.Headlong.new(e, Vector3.BACK, e.kind == "runner")
await watch.call("eight zombies going on after a blow that met nobody", 1.5)
await crowd.call(20)
var zombies := get_tree().get_nodes_in_group("enemies")
for k in 4: # into the zombies behind the player, all at once
	zombies[k].position = from + Vector3((k - 1.5) * 1.2, 0, 2.0)
	for side in 3:
		zombies[4 + k * 3 + side].position = from + Vector3((k - 1.5) * 1.2 + (side - 1) * 0.5, 0, 4.4 + side * 0.6)
	Enemy.Headlong.new(zombies[k], Vector3.BACK, k % 2 == 1)
await watch.call("four zombies going into a crowd", 1.5)
await crowd.call(12)
for k in 12:
	var e: Enemy = get_tree().get_nodes_in_group("enemies")[k]
	var r: Array = rim_at.call(k * 3)
	e.position = r[0] + r[1] * 0.3
	e.stagger(r[1], 6)
await watch.call("twelve zombies up on the edge", 0.6)
for e in get_tree().get_nodes_in_group("enemies"):
	e.stagger(e.upset.out if e.upset else Vector3.BACK, 8)
await watch.call("and all the zombies over the edge", 1.2)
var above := Camera3D.new()
above.far = 4000
above.near = 0.03
game.add_child(above)
var rim: Array = rim_at.call(3)
above.position = rim[0] + rim[1] * 2.4 + Vector3.UP * 1.9
above.look_at(above.position + rim[1] * 5 + Vector3.DOWN * 20, rim[1])
above.make_current()
await watch.call("looking down at the falling zombies", 2.0)
await watch.call("and landing", 4.0)
player.camera.make_current()
above.free()
for e in get_tree().get_nodes_in_group("enemies"):
	e.free()
await crowd.call(10)
wave = 3
for e in get_tree().get_nodes_in_group("enemies"):
	for i in [3, 4, 5]:
		e.sever(i, Vector3.UP * 2)
await watch.call("thirty arms and legs come off, and crawl", 5.0)
for k in 60:
	await get_tree().create_timer(0.5).timeout
	if rest.under() > 17:
		break
var heap = rest.rise()
await watch.call("the rest of the dead climb out", 4.0)
if heap and heap.links.size() > 2: # with fewer than three remains nothing climbs out
	heap.wound(heap.links[2].i, Vector3.ZERO, 90)
	heap.hurt(ceili(heap.links[2].strength) + 1)
	await watch.call("and are cut in two", 0.8)
	heap.hurt(9999)
	await watch.call("and come apart", 2.0)
await crowd.call(0)
debt.owe(24, 2, false) # zombies that the player threw off
debt.owe(24)
var made := func() -> void: # the bodies are made one each second, long before a player looks
	for r in debt.climbing:
		if not r.body:
			r.body = debt.build(r, debt)
			r.body.hide()
			await get_tree().process_frame
made.call()
await watch.call("the zombies you threw off are made, one by one", 1.0)
debt.follow()
player.position = debt.homes[0].at - debt.homes[0].out * 0.45 + Vector3.UP * 0.02
player.rotation.y = atan2(-debt.homes[0].out.x, -debt.homes[0].out.z)
player.camera.rotation.x = -1.4
await watch.call("leaning out over the zombies", 2.5)
debt.blast(debt.climbing[2].body.position, 2.5)
await watch.call("and half of the zombies fall", 4.0)
player.camera.rotation.x = 0
player.position -= debt.homes[0].out * 6
debt.owe(20)
await made.call()
await get_tree().create_timer(0.5).timeout
alive = 1
to_spawn = 0
await watch.call("the floor goes quiet", 3.4)
await watch.call("and the zombies are there", 4.5)
await crowd.call(0)
var wave_was := wave # the player who is the tower only does anything on a floor that has begun
wave = 1
Haunt.of(self)
for deed: String in ["lamp", "rise", "sky", "slap", "hold", "dark", "knock"]:
	await crowd.call(8)
	alive = 8
	to_spawn = 3
	haunt.try_out(deed)
	await watch.call("the tower: " + deed, 3.4)
haunt.leaves()
wave = wave_was
await crowd.call(0)
var was_at := player.position
var ledge: Array = player.edge.nearest()
player.position = ledge[0]
player.rotation.y = atan2(ledge[1].off.x, ledge[1].off.z)
await get_tree().create_timer(0.4).timeout
player.edge.goes(ledge[1], "blow")
await watch.call("over the edge", 1.4)
for i in 6:
	var e := put("walker", 0.0, 1.0)
	e.position = player.edge.inside(i * 0.6 - 1.5) - player.edge.off * 1.2
	e.speed = 1.7
await watch.call("six zombies at the edge, with boots and claws", 4.0)
for i in 3:
	if player.edge.in_reach():
		player.edge.in_reach().hangs_on = i < 2
		player.edge.use()
	await watch.call("one pulled past you", 1.3)
player.edge.hit()
await watch.call("and off your leg", 0.8)
player.edge.grip = 1.0
var huge := put("brute", 0.0, 1.0)
huge.position = player.edge.inside(0.2) - player.edge.off * 1.0
huge.speed = 1.7
await watch.call("a brute comes over the stone, and the brute's fist", 5.0)
player.edge.grip = 1.0
var spits := put("spitter", 0.0, 1.0)
huge.hurt(99999)
spits.position = player.edge.inside(0.2) - player.edge.off * 1.0
spits.speed = 1.7
await watch.call("a spitter lets acid run down on you", 5.0)
player.edge.lets_go()
await watch.call("and down", 3.0)
player.position = was_at
player.fall.how = ""
go_to_floor(2)
timer = 1e9
alive = 1000
from = by_stairs(0, 7) + Vector3.UP * floor_y(2)
await watch.call("making the next floor ready while you fight", 5.0)
await crowd.call(12)
for e in get_tree().get_nodes_in_group("enemies"):
	e.hurt(e.health)
await get_tree().create_timer(2.0).timeout
alive = 0
to_spawn = 0
floor_cleared()
await watch.call("clearing a floor", 3.0)
await watch.call("a zombie walks over your head", 7.0)
choose_way(Floors.other_way(tower_seed, 3))
await watch.call("taking the other way", 3.0)
enter_next()
timer = 1e9
alive = 1000
await watch.call("leaving a floor", 4.0)
from = by_stairs(0, 7) + Vector3.UP * floor_y(3)
await crowd.call(12)
var below := mason.ask(2, {remembered = true, dark = true})
await watch.call("the last floor comes back under a fight", 2.0)
await crowd.call(0)
mason.clear_away(come_to(below))
player.position = by_stairs(0, 7) + Vector3.UP * floor_y(2)
await watch.call("being on the old floor, in the dark", 3.0)
memory.stir(below, 0.2)
await watch.call("and the dead get up", 6.0)
for tower: Array in [[3, 16], [1, 2]]: # tides in the open and inside
	Floors.made.clear()
	tower_seed = tower[0]
	go_to_floor(tower[1])
	timer = 1e9
	alive = 0
	await get_tree().create_timer(2.5).timeout
	to_spawn = 40
	rush.breathe_in(14)
	await watch.call("floor %d breathes in" % wave, 2.8)
	timer = 0.0
	await watch.call("and fourteen come", 5.0)
	for e in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("bodies"):
		e.free()
	alive = 0
	to_spawn = 20
	rush.whole = 20
	rush.bell.dumb = false
	rush.bell.struck(rush.bell.middle(), Vector3.RIGHT)
	await watch.call("the bell", 2.0)
	await watch.call("and twenty who climb over each other", 9.0)
	for e in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("bodies"):
		e.free()
	timer = 1e9
	alive = 1
	rush.turn_last(put("walker", 0, 8))
	await watch.call("the last one", 3.0)
	slay(rush.last_one)
	await watch.call("and what comes out of the last zombie", 1.0)
go_to_floor(1)
timer = 1e9
await get_tree().create_timer(2.0).timeout
hud.lie_down()
need_mouse = true # the first time everything in the grave is new, which the real game has done by then
playing = false
await get_tree().create_timer(1.0).timeout
playing = true
await get_tree().create_timer(1.0).timeout
playing = false
await watch.call("back into your grave", 0.6)
playing = true
await watch.call("and out again", 0.6)
hud.grave.climb()
await watch.call("up along the tower", 1.6)
# The way down, last, because there's nothing left after the way down. A player jumps down the first hole on each floor.
Toll.from_here(self, 10)
await watch.call("the bell, and the floor breaking open", 6.5)
while collapse.how == "run" and wave > 1:
	var under := wave - 1
	while under not in collapse.sites or not collapse.sites[under].has_meta("ways"):
		await get_tree().process_frame
	var w: Dictionary = collapse.plans[wave].ways[-1]
	player.position = Vector3((w.lands.x + 0.5) * CELL, floor_y(under) + 0.1, (w.lands.y + 0.5) * CELL)
	player.velocity = Vector3.ZERO
	collapse.front = maxf(collapse.front, 10 - under - 0.6)
	await watch.call("coming down on floor %d" % under, 2.5)
player.position = collapse.wayout.from + Vector3(0, 0.05, 0.9)
await watch.call("down the front of the tower", 7.0)
await watch.call("and out", 4.0)
