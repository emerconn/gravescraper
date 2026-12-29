# The floor that hangs from a crane, with a crowd on the floor: how long the slowest frame of everything the crane did took.
#   SIZE=1728x1080x2 node test/film.mjs test/spikes_crane.gd
player.god = true
var watch := func(what: String, secs: float) -> void:
	var all: Array[float] = []
	var t := 0.0
	while t < secs:
		var before := Time.get_ticks_usec()
		await get_tree().process_frame
		all.append((Time.get_ticks_usec() - before) / 1000.0)
		t += all[-1] / 1000
	all.sort()
	print("FILM %s %s: slowest %.1f ms, then %.1f and %.1f. %d of %d late" % ["SLOW" if all[-1] > 8.3 else "ok  ", what, all[-1], all[-2], all[-3], all.filter(func(ms: float) -> bool: return ms > 8.3).size(), all.size()])
await get_tree().create_timer(3.0).timeout
go_to_floor(7)
to_spawn = 0
timer = 1e9
alive = 1000
await get_tree().create_timer(2.0).timeout
var mine: Dictionary = crane.chains.filter(func(c: Dictionary) -> bool: return c.yours)[0]
player.position = level.position + crane.middle + mine.way.cross(Vector3.UP) * 2
player.rotation.y = atan2(-mine.way.x, -mine.way.z)
var crowd := func(living: int, dead: int) -> void:
	for i in living + dead:
		var e := put(["walker", "walker", "runner", "walker", "host", "walker", "brute"][i % 7], -6.0 + i % 7 * 1.9, 3.0 + i / 7 * 2.2)
		e.speed = 1.0
		if i >= living:
			slay(e)
		await get_tree().physics_frame
crane.t = crane.TIMES.waits
await watch.call("the crane takes the floor off the tower", 4.0)
await watch.call("and swings the floor out", 7.0)
await crowd.call(20, 0)
await get_tree().create_timer(1.0).timeout
await measure("twenty enemies", 2.0)
await crowd.call(0, 12)
await get_tree().create_timer(3.0).timeout
await measure("and twelve bodies, %.0f degrees" % lean.far, 2.0)
crane.gives(crane.chains.find(mine))
await watch.call("a chain groans and goes", 1.4)
for k in 5:
	await watch.call("the enemies slide, %.0f degrees" % lean.far, 1.0)
await watch.call("the winch brings the floor up", 5.0)
for e in get_tree().get_nodes_in_group("enemies"):
	slay(e)
await get_tree().create_timer(1.0).timeout
alive = 0
floor_cleared()
await watch.call("back to the tower", 5.3)
await watch.call("the blow, and the shackles burst", 1.3)
await watch.call("the winch pulls up the chains", 4.5)
await watch.call("the arm turns", 5.0)
await watch.call("the next floor", 3.0)
await watch.call("the chains swing to rest", 6.0)
