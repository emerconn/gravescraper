# Films eight frames in a row while the player's view turns a little, close to everything that is matt: doors, walls with pipes and beams, crates, ceilings, the headstone and the iron
# coffin, and on a shiny floor. Says FAULT where the picture jumps more than such a place does when nothing is wrong. The pictures show the frames, and where the picture jumps.
#   SIZE=1728x1080x1 SEED=861501 node test/film.mjs test/flicker.gd          two minutes
# Two faces in one place made a door frame jump by 1.26 on average, a pattern that swaps by about as much, and a calm door stays under 0.6 (#56).
if still:
	await again(1)
var sways := func(i: int) -> Vector2: return Vector2((i - 3.5) * 0.006, 0.0)
var looks_at := func(what: String, at: Vector3, out: Vector3, far: float, most: float, high := 1.6) -> void: # from so many metres away. most: how much is still calm
	player.position = Vector3(at.x, floor_y(wave) + 0.02, at.z) + out * far
	player.velocity = Vector3.ZERO
	player.rotation.y = atan2(out.x, out.z)
	player.camera.rotation.x = atan2(at.y + high - floor_y(wave) - 1.6, far) if high != 1.6 else 0.0
	await get_tree().create_timer(0.3).timeout
	var much: float = await row(what, 8, sways)
	print("FILM %s: %s, %.2f of %.2f" % ["FAULT" if much > most else "calm", what, much, most])
var arrives := func(n: int) -> void:
	go_to_floor(n)
	timer = 1e9
	to_spawn = 9
	hud.waiting.clear()
	hud.banner = ""
	await get_tree().create_timer(1.0).timeout
for n: int in [2, 4]:
	await arrives.call(n)
	var k := 0
	for at: Vector2i in shell.doors.keys().slice(0, 4):
		k += 1
		await looks_at.call("%dd%d door" % [n, k], cell_center(at.x, at.y), shell.doors[at].along, 2.2, 0.6)
	k = 0
	for at: Vector2i in map.keys(): # walls and crates with room in front
		var kind: String = map[at]
		if kind in "#c" and k < 4 and map.get(at + Vector2i.DOWN, " ") == "." and map.get(at + Vector2i.DOWN * 2, " ") == "." and hash(at) % 7 == 0:
			k += 1
			await looks_at.call("%dw%d %s" % [n, k, "wall" if kind == "#" else "crate"], cell_center(at.x, at.y) + Vector3(0, 0, 1), Vector3.BACK, 2.0, 0.6, 1.6 if kind == "#" else 0.7)
	player.camera.rotation.x = 0.7
	var much: float = await row("%dc ceiling" % n, 8, sways)
	print("FILM %s: %dc ceiling, %.2f of 0.60" % ["FAULT" if much > 0.6 else "calm", n, much])
# The iron coffin, and then what comes up on a cleared floor
await arrives.call(2)
player.kit.have[0] = "mech"
Input.action_press("kit1")
await get_tree().create_timer(0.2).timeout
Input.action_release("kit1")
for i in 60:
	await get_tree().create_timer(0.25).timeout
	if player.kit.flying and player.kit.flying[-1].mood not in ["called", "comes"]:
		break
if player.kit.flying:
	await get_tree().create_timer(2.0).timeout
	var stands: Vector3 = player.kit.flying[-1].global_position
	var out := ((player.position - stands) * Vector3(1, 0, 1)).normalized()
	await looks_at.call("2i the iron coffin", stands, out, 3.4, 1.0)
to_spawn = 0
slay_all()
if not next:
	floor_cleared()
await get_tree().create_timer(6.0).timeout
var seen_ := {}
for s: Node3D in get_tree().get_nodes_in_group("shops"):
	if s.is_inside_tree() and s.get_parent() == level and s.kind in ["way", "coffin", "bench", "press"] and s.kind not in seen_:
		seen_[s.kind] = true
		await looks_at.call("2%s the stand" % s.kind, s.global_position, s.global_basis.z, 2.6, 1.5) # glowing steps, letters and candles in the view jump a little on the edges
