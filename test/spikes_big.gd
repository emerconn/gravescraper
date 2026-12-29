# The same as spikes.gd for the biggest moments: twenty floors one after another, a wall that breaks, a fire on a whole floor, the horde, the view when nearly dead, and the grave with the photographs.
#   SIZE=1728x1080x2 node test/film.mjs test/spikes_big.gd
# Nothing here should take over 8.3 ms, except going to another floor, which only the console does.
player.god = true
horde.prepare()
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
for n in range(1, 21):
	go_to_floor(n)
	timer = 1e9
	to_spawn = 9
	await watch.call("floor %d, %s" % [n, Floors.theme(tower_seed, n)], 1.4)
go_to_floor(2)
timer = 1e9
to_spawn = 9
await get_tree().create_timer(1.0).timeout
var walls: Array = map.keys().filter(func(c: Vector2i) -> bool: return map[c] == "#")
walls.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return cell_center(x.x, x.y).distance_to(player.position) < cell_center(y.x, y.y).distance_to(player.position))
var face := func(at: Vector3) -> void:
	var to: Vector3 = at - player.camera.global_position
	player.rotation.y = atan2(-to.x, -to.z)
for k in 3:
	var c: Vector2i = walls[k]
	var at := cell_center(c.x, c.y) + Vector3.UP * (1.0 + level.position.y)
	face.call(at)
	holes.hits(at, 0.3, (at - player.position).normalized())
	await watch.call("a shot into a wall", 0.7)
	explode(at, 4)
	blast(at, 4, 300)
	await watch.call("an explosion at the wall", 1.6)
blaze.heat(player.position, 14.0)
await watch.call("a fire on the whole floor", 12.0)
player.god = false
player.health = 8
await watch.call("nearly dead, the heart lights the room", 3.0)
player.health = 100
player.god = true
go_to_floor(16)
timer = 1e9
to_spawn = 9
await get_tree().create_timer(3.0).timeout
print("FILM ", rush.cheat("horde"))
if horde.place:
	face.call(level.to_global(cell_center(horde.place.cell.x, horde.place.cell.y)))
await watch.call("the horde comes", 14.0)
go_to_floor(worm.next_one())
timer = 1e9
await get_tree().create_timer(3.0).timeout
print("FILM ", worm.calls())
await watch.call("the worm comes", 13.0)
player.god = false
player.health = 0
game_over()
await watch.call("the grave, with the photographs", 7.0)
