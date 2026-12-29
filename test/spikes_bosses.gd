# The same as spikes.gd for everything the bosses do, because all the bosses' moves take longer than film.mjs waits.
#   SIZE=1728x1080x2 node test/film.mjs test/spikes_bosses.gd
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
await crowd.call(0)
spawn_enemy("boss")
await watch.call("the boss of floor 5 breaks out of the roof", 5.6)
var chief_of: Enemy = get_tree().get_nodes_in_group("enemies")[-1]
chief_of.position = from + Vector3(0, 0, -7)
chief_of.charge = INF
chief_of.begin("quake")
await watch.call("the ram's ring", 2.0)
chief_of.hurt(chief_of.max_health)
await watch.call("the ram's bell and stone burst", 3.0)
chief_of.chief.lately = 0.0
chief_of.hurt(chief_of.max_health)
await watch.call("the ram opens the chest", 3.0)
chief_of.begin("leap")
await watch.call("the ram jumps", 2.5)
chief_of.begin("lob")
await watch.call("the ram throws a piece of the roof", 2.5)
chief_of.hurt(chief_of.max_health * 9)
await watch.call("and the ram's last charge", 6.0)
await crowd.call(0)
spawn_enemy("hurler")
await watch.call("the one with four arms comes", 5.4)
chief_of = get_tree().get_nodes_in_group("enemies")[-1]
chief_of.position = from + Vector3(0, 0, -7)
chief_of.idle = INF
chief_of.begin("hook")
await watch.call("the hurler's hook", 3.0)
chief_of.begin("club")
await watch.call("the hurler beats the floor with a zombie", 2.0)
chief_of.hurt(chief_of.max_health)
await watch.call("the sack comes off", 3.0)
chief_of.chief.lately = 0.0
chief_of.hurt(chief_of.max_health)
await watch.call("the hurler's belly splits", 3.0)
chief_of.begin("mill")
await watch.call("the hurler spins", 4.0)
chief_of.chief.lately = 0.0
chief_of.hurt(chief_of.max_health * 9)
await watch.call("and comes apart", 5.0)
await crowd.call(4)
spawn_enemy("climber")
await watch.call("the Climber comes over the edge", 8.5)
var titan: Climber = get_tree().get_nodes_in_group("enemies").filter(func(e: Enemy) -> bool: return e is Climber)[0]
for what: String in ["slap", "sweep", "grab", "toss", "feed"]:
	titan.rest = INF
	titan.here_for = -INF
	player.position = titan.spot(7.0, 0.0, 0.05)
	titan.begin(what)
	await watch.call("the climber does: " + what, 3.2)
	titan.let_go()
	titan.begin("hangs")
titan.wear_out(0, 0.2)
titan.wear_out(1, 0.2)
await watch.call("the climber falls, and comes again", 9.0)
titan.rest = INF
titan.here_for = -INF
player.position = titan.spot(7.0, 0.0, 0.05)
titan.begin("storm")
await watch.call("lightning out of the antenna", 4.0)
titan.antenna.rounds = 3
titan.antenna.wears(1.0)
await watch.call("the antenna comes off", 3.0)
titan.hurt(2000000)
await watch.call("and falls to the street", 6.0)
await crowd.call(4)
spawn_enemy("wheel")
await watch.call("the wheel comes", 8.0)
var ring: Wheel = get_tree().get_nodes_in_group("enemies").filter(func(e: Enemy) -> bool: return e is Wheel)[0]
for what: String in ["warns", "gazes", "rains", "falls"]:
	ring.begin(what)
	ring.rest = INF
	await watch.call("the wheel does: " + what, 4.5 if what != "falls" else 12.0)
	ring.rest = INF
ring.chief.sure = true
ring.hurt(ring.max_health * 7 / 10)
ring.chief.sure = false
await watch.call("the ring breaks", 5.0)
ring.begin("coils")
await watch.call("the wheel closes round the player", 4.5)
ring.hurt(2000000)
await watch.call("and the wheel rains people", 7.0)
