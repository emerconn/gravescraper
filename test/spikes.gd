# Sets off everything big that happens in the game, and says how long its slowest frame took.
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
var watch := func(what: String, secs: float) -> void:
	var all: Array[float] = []
	var t := 0.0
	while t < secs:
		var before := Time.get_ticks_usec()
		await get_tree().process_frame
		all.append((Time.get_ticks_usec() - before) / 1000.0)
		t += all[-1] / 1000
	all.sort()
	print("FILM %s %s: slowest %.1f ms, then %.1f and %.1f" % ["SLOW" if all[-1] > 8.3 else "ok  ", what, all[-1], all[-2], all[-3]])
await get_tree().create_timer(3.0).timeout
await crowd.call(16)
await watch.call("sixteen zombies", 1.0)
power_up("nuke")
await watch.call("kaboom, everyone burning", 9.0)
await watch.call("the wave gets here", 1.5)
await watch.call("the city burning", 1.0)
city.lightning()
await watch.call("lightning", 0.8)
for id: String in ["insta", "double", "ammo"]:
	power_up(id)
await watch.call("the other power-ups", 0.6)
for id: String in ["pistol", "sawed_off", "smg", "revolver", "rifle", "nail_gun", "minigun", "crossbow", "bow", "tesla", "gravity", "scythe", "freeze"]:
	insta = 0
	await crowd.call(6)
	player.guns.assign([Guns.make(id, 1), Guns.make("pistol")])
	player.equip(0)
	player.drawn = 9.0
	for k in 3:
		player.shoot(player.weapon())
		await get_tree().create_timer(0.12).timeout
	await watch.call("firing the " + id, 0.7)
for fit: String in Guns.FITS: # and with everything the gunsmith has
	await crowd.call(12)
	player.guns.assign([Guns.make(Guns.FITS[fit].gun, 0, fit), Guns.make("pistol")])
	player.equip(0)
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
player.camera.rotation.x = 0
player.guns.assign([Guns.make("bow", 2), Guns.make("pistol")])
player.equip(0)
await crowd.call(20)
player.camera.rotation.x = -0.06
player.draw = 1.0
player.shoot(player.weapon())
await watch.call("a chain through twenty", 1.2)
player.camera.rotation.x = 0
player.guns.assign([Guns.make("gravity", 2), Guns.make("pistol")])
player.equip(0)
await crowd.call(16)
player.shoot(player.weapon())
await get_tree().create_timer(1.0).timeout
player.camera.rotation.x = -0.25
await get_tree().process_frame
player.shoot(player.weapon())
await watch.call("%d thrown at the floor" % get_tree().get_nodes_in_group("enemies").size(), 1.5)
player.camera.rotation.x = 0
await crowd.call(6)
player.equip(1)
await watch.call("swapping", 0.4)
explode(from + Vector3(0, 1, -5), 4)
blast(from + Vector3(0, 1, -5), 5, 400)
await watch.call("a big blast", 1.0)
player.melee()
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
await crowd.call(0)
spawn_enemy("boss")
await watch.call("the boss of floor 5 breaks out of the roof", 5.6)
var chief_of: Enemy = get_tree().get_nodes_in_group("enemies")[-1]
chief_of.position = from + Vector3(0, 0, -7)
chief_of.charge = INF
chief_of.begin("quake")
await watch.call("its ring", 2.0)
chief_of.hurt(chief_of.max_health)
await watch.call("its bell and its stone burst", 3.0)
chief_of.chief.lately = 0.0
chief_of.hurt(chief_of.max_health)
await watch.call("it opens its chest", 3.0)
chief_of.begin("leap")
await watch.call("it jumps", 2.5)
chief_of.begin("lob")
await watch.call("it throws a piece of the roof", 2.5)
chief_of.hurt(chief_of.max_health * 9)
await watch.call("and its last charge", 6.0)
await crowd.call(0)
spawn_enemy("hurler")
await watch.call("the one with four arms comes", 5.4)
chief_of = get_tree().get_nodes_in_group("enemies")[-1]
chief_of.position = from + Vector3(0, 0, -7)
chief_of.idle = INF
chief_of.begin("hook")
await watch.call("its hook", 3.0)
chief_of.begin("club")
await watch.call("it beats the floor with somebody", 2.0)
chief_of.hurt(chief_of.max_health)
await watch.call("the sack comes off", 3.0)
chief_of.chief.lately = 0.0
chief_of.hurt(chief_of.max_health)
await watch.call("its belly splits", 3.0)
chief_of.begin("mill")
await watch.call("it spins", 4.0)
chief_of.chief.lately = 0.0
chief_of.hurt(chief_of.max_health * 9)
await watch.call("and comes apart", 5.0)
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
await watch.call("and it shoots", 3.0)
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
await watch.call("and it hunts", 8.0)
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
await watch.call("its cannon in a crowd, walking", 3.0)
Input.action_release("shoot")
Input.action_release("forward")
await crowd.call(16)
put("walker", 0.0, 2.3)
Input.action_press("aim")
await watch.call("somebody crushed in its fist", 1.8)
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
player.equip(0)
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
player.combo = 1
player.slash = 0.3
player.shoot(player.weapon())
await watch.call("a nest of parasites split from above", 1.5)
await crowd.call(8)
var b2 := put("brute", 0.0, 12.0)
b2.speed = 1.8
b2.health = b2.max_health / 4
await watch.call("a brute loses its temper and runs through a crowd", 4.0)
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
var m := stand("pap", "", from + Vector3(0, 0, -3), 0.0, 0.0)
cash = 99999
await get_tree().create_timer(1.2).timeout
m.use()
await watch.call("Pack-a-Punch", 5.4)
m.use()
await watch.call("and taking it back", 0.5)
var b := stand("box", "", from + Vector3(2, 0, -3), 0.0, 0.0)
await get_tree().create_timer(1.2).timeout
b.use()
await watch.call("the mystery box", 2.5)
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
await watch.call("three gargoyles burst out of their stone", 1.5)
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
await watch.call("and all of them shot or blown up at once", 1.0)
alive = 0
to_spawn = 0
wave = 4
floor_cleared()
await watch.call("clearing a floor", 3.0)
hud.lie_down()
need_mouse = true # the first time everything in it is new, which the real game has behind it by then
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
