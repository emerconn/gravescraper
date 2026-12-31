extends "res://test/test_coop.gd"
# Friends meet in the cemetery, and friends who come later. test/coop.sh starts the players: SUITES=flown scripts/test.sh

class Afterwards extends Node: # after everything else in a frame
	var what: Callable

	func _init() -> void:
		process_priority = 1000

	func _process(_delta: float) -> void:
		what.call()

# A game with the real menu, as the player finds the menu after the start.
func enter_menu() -> void:
	a = await new_game()
	current_scene = a
	a.hud.movement.set_value_no_signal(1.0) # without view movement nobody flies
	a.need_mouse = true
	a.playing = false
	a.loaded = true
	a.hud.lie_down()
	check(await until(func() -> bool: return a.coop.net.is_in() and not a.coop.waiting, 20), "is in the room")
	FileAccess.open(notes + "/%d.in" % who, FileAccess.WRITE).close()

func lobby() -> Node3D:
	return a.hud.grave.lobby if a and a.hud.grave else null

func sees_ready(id: int, on := true) -> bool:
	return lobby() != null and lobby().people.has(id) and lobby().people[id].ready == on

# Three friends gather, ring, take a word back, climb together, die, and climb again with one pull.
func gathers() -> void:
	await in_order([0, 1, 2])
	await enter_menu()
	check(await until(func() -> bool: return lobby() != null and lobby().is_open() and lobby().friends().size() == 2, 15), "everybody lies in the cemetery, and sees two friends")
	check(await until(func() -> bool: return lobby().plots.size() == 3 and not paused, 3), "with a grave for each player, and the world goes on")
	await all_at("the graves")
	await wait(a.Mason.AHEAD + 2.5) # long enough for the mason to look ahead: on floor 1 that ended every app on Windows and Linux
	check(a.wave == 0 and lobby().is_open() and a.Floors.other_way(1, 1) == {}, "no fight begins while friends wait, and nobody plans a second floor 1")
	if who == 0: # what a changed game could send
		var bytes := RandomNumberGenerator.new()
		bytes.seed = 82
		var odd := 0
		for i in 2000:
			var block := PackedByteArray(range(lobby().BLOCK).map(func(_k: int) -> int: return bytes.randi() % 256))
			var says: Dictionary = lobby().read(block)
			odd += int(absf(says.pitch) > 1.5 or absf(says.yaw) > 3.3 or says.up > 1 or says.earth > 1 or says.act >= 6 or says.holds > 2 or says.tower[1] > 999999 or lobby().Epitaph.says(says.climb).size() != 3)
		for nonsense: Array in [[], ["go"], ["go", 5], ["go", [true, 1]], ["toss", [9, Vector3.ZERO, Vector3.ZERO]], ["toss", [0, Vector3.ONE * 900, Vector3.ZERO]], ["toss", [0, Vector3(NAN, 0, 0), Vector3.ZERO]], ["load", [Vector3.ZERO, Vector3.ONE * 9000, 1]], ["struck", [77, Vector3.UP, 1, true, false]], ["struck", [0, Vector3.ONE * 50, 1, true, false]], ["crow", [-3]], ["crow", [4000]], ["crow", ["x"]], [4, 4], ["toss", {}]]:
			lobby().hear(2, nonsense)
		check(odd == 0 and lobby().pelt.flights.is_empty() and lobby().wakes < 0 and lobby().pelt.crows.all(func(c: Dictionary) -> bool: return c.gone < 0), "nonsense from a friend's computer does nothing in the cemetery (%d odd blocks)" % odd)
	lobby().stands(true)
	check(await until(func() -> bool: return lobby().people.values().all(func(p: Dictionary) -> bool: return p.up > 0.9), 6), "all stand up, and everybody sees that")
	check(await until(func() -> bool: return lobby().plots.values().all(func(p: Node3D) -> bool: return p.visible and p.body.visible), 4), "with a body in every grave")
	var own: Node3D = lobby().plots.values().filter(func(p: Node3D) -> bool: return p.mine)[0]
	var hangs: Vector3 = own.handle.position - own.bell.position
	check(hangs.y < -0.6 and Vector2(hangs.x, hangs.z).length() < 0.25, "the cord hangs straight down from the player's own bell (%s)" % hangs)
	await all_at("standing")
	if who == 1:
		lobby().pulls()
	check(await until(func() -> bool: return lobby().is_ready if who == 1 else sees_ready(1), 5), "the bell of TWO rings")
	await all_at("one bell")
	check(lobby().wakes < 0, "one bell isn't enough")
	if who == 1:
		await wait(1.0)
		lobby().pulls()
	check(await until(func() -> bool: return not lobby().is_ready if who == 1 else sees_ready(1, false), 6), "TWO takes the word back")
	await all_at("no bell")
	await wait(1.0 + who * 0.4)
	lobby().pulls()
	check(await until(func() -> bool: return own.body.act == own.body.PULLS and own.handle.position.distance_to(own.body.transform * own.body.cord()) < 0.1, 2), "the handle of the cord comes to the hand that pulls")
	check(await until(func() -> bool: return lobby() == null or lobby().wakes >= 0, 8), "all bells ring, and the dead wake up")
	check(await until(func() -> bool: return a.wave == 1, 15), "all climb, and the first floor begins")
	check(a.playing and a.coop.mates.size() == 2 and await until(func() -> bool: return a.coop.mates.values().all(func(m: Node3D) -> bool: return not m.away), 5), "everybody is up there")
	await all_at("the first floor")
	if who == 0: # and all die
		a.coop.net.tell("over", [a.wave])
		a.game_over()
	check(await until(func() -> bool: return a.over and lobby() != null and lobby().friends().size() == 2, 12), "after the climb everybody lies in the same cemetery again")
	var before: int = a.tower_seed
	await all_at("dead")
	lobby().pulls()
	check(await until(func() -> bool: return is_instance_valid(current_scene) and current_scene != a and current_scene.is_node_ready() and current_scene.coop and not current_scene.coop.waiting, 20), "one pull each, and the next climb begins")
	a = current_scene
	check(a.playing and a.tower_seed != before and a.hud.grave.how == "", "at once, up another tower")
	FileAccess.open(notes + "/%d.tower" % who, FileAccess.WRITE).store_string(str(a.tower_seed))
	await all_at("the next tower")
	check(FileAccess.get_file_as_string(notes + "/0.tower") == str(a.tower_seed), "and the same for all")

# What friends do to each other in the cemetery, a friend who leaves, a friend who comes when the climb has begun, and a host who leaves.
func parts() -> void:
	if who == 2: # comes late
		await until(func() -> bool: return FileAccess.file_exists(notes + "/0.at.the climb"), 80)
		await enter_menu()
		check(await until(func() -> bool: return a.wave == 1, 10), "a late friend finds the climb that has begun")
		check(await until(func() -> bool: return a.hud.grave.how == "pause", 4) and (lobby() == null or not lobby().is_open()), "and lies in the grave without a lobby")
		a.playing = true
		check(await until(func() -> bool: return a.hud.grave.how == "", 3), "one click, and the friend is up there")
		await wait(1.0)
		return
	await in_order([0, 1])
	await enter_menu()
	check(await until(func() -> bool: return lobby() != null and lobby().is_open() and lobby().friends().size() == 1, 15), "both lie in the cemetery")
	lobby().stands(true)
	check(await until(func() -> bool: return lobby().people.values().all(func(f: Dictionary) -> bool: return f.up > 0.9) and lobby().plots[1 - who].opened > 2, 8), "both stand")
	await all_at("both stand", 2)
	var friend: Node3D = lobby().plots[1 - who]
	if who == 0: # throws a bone at the friend's head
		var to: Vector3 = friend.where() * friend.body.eyes().origin - lobby().body.eyes().origin
		lobby().body.yaw = atan2(-to.x, -to.z)
		lobby().body.pitch = atan2(to.y, Vector2(to.x, to.z).length())
		lobby().body.holds = 0
		lobby().does(lobby().Sitter.THROWS)
		check(await until(func() -> bool: return not lobby().people[1].hat, 5), "the bone of ONE takes the cap off TWO")
	else:
		var near := [99.0, 99.0] # how near the bone comes to the eyes of TWO, and how far the eyes of ONE look past TWO. The machine of ONE says when the cap goes, and on a fast line the bone here is still a metre away then
		check(await until(func() -> bool:
			var eyes: Vector3 = lobby().body.eyes().origin
			for f: Dictionary in lobby().pelt.flights:
				if f.by == 0 and f.kind == 0:
					near[0] = minf(near[0], f.at.distance_to(eyes))
			var from: Transform3D = friend.where() * friend.body.eyes()
			near[1] = minf(near[1], (-from.basis.z).angle_to(eyes - from.origin))
			return not lobby().body.hat, 8), "TWO loses the cap")
		check(near[0] < 1.5 and near[1] < 0.12, "the bone flies into the face of TWO, and ONE is seen to look at TWO (%.2f m, %.2f)" % near)
		check(await until(func() -> bool: return lobby().body.hat, 8), "and finds the cap again")
	await all_at("the cap", 2)
	if who == 0:
		for i in 24: # on a slow machine a shovel comes while the last one is still in the air, and counts for nothing
			lobby().does(lobby().Sitter.SHOVELS)
			await wait(1.05)
			if lobby().people[1].earth > 0.9:
				break
		check(lobby().people[1].earth > 0.9, "ONE buries TWO (%.2f)" % lobby().people[1].earth)
	else:
		check(await until(func() -> bool: return lobby().is_buried(), 15), "TWO is buried (%.2f)" % lobby().plots[1].earth)
	await all_at("buried", 2)
	if who == 1:
		for i in 14:
			lobby().digs()
			await wait(0.05)
		check(not lobby().is_buried() and lobby().plots[1].earth < 0.1, "and digs out again")
	check(await until(func() -> bool: return (lobby().plots[1].earth if who == 1 else lobby().people[1].earth) < 0.1, 4), "which both see")
	await all_at("dug out", 2)
	if who == 1: # goes home
		goes()
		return
	check(await until(func() -> bool: return lobby().friends().is_empty() and lobby().plots.size() == 1, 12), "TWO leaves, and the grave falls in")
	check(lobby().is_open() and a.wave == 0, "ONE waits for friends again")
	lobby().stands(false)
	await wait(1.0)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = a.get_viewport().get_visible_rect().size * Vector2(0.5, 0.05)
	root.push_input(click, true)
	check(await until(func() -> bool: return a.playing, 2), "alone one click begins the climb, as ever")
	check(await until(func() -> bool: return a.wave == 1, 15), "and the first floor begins")
	await wait(1.0)
	FileAccess.open(notes + "/0.at.the climb", FileAccess.WRITE).close()
	check(await until(func() -> bool: return a.coop.mates.size() == 1 and not a.coop.mates.values()[0].away, 40), "the late friend comes up")

# The leader chooses the tower, over a line that is slow, stops now and then and loses packets.
func picks() -> void:
	delay = 0.15
	bad_line = true
	await in_order([0, 1])
	await enter_menu()
	check(await until(func() -> bool: return lobby() != null and lobby().is_open() and lobby().friends().size() == 1, 15), "both lie in the cemetery")
	lobby().stands(true)
	check(await until(func() -> bool: return lobby().people.values().all(func(f: Dictionary) -> bool: return f.up > 0.9), 8), "both stand")
	await all_at("both stand")
	await wait(1.0)
	var first := a
	if who == 0:
		for digit in "77":
			var key := InputEventKey.new()
			key.pressed = true
			key.unicode = digit.unicode_at(0)
			key.physical_keycode = KEY_7
			check(lobby().takes(key), "ONE types a 7")
	check(await until(func() -> bool: return is_instance_valid(current_scene) and current_scene != first and current_scene.is_node_ready() and current_scene.coop and not current_scene.coop.waiting, 25), "everybody goes to the tower that ONE has typed")
	a = current_scene
	check(a.tower_seed == 77 and not a.playing, "tower 77, and nobody climbs yet (%d)" % a.tower_seed)
	a.loaded = true
	a.hud.movement.set_value_no_signal(1.0)
	check(await until(func() -> bool: return lobby() != null and lobby().is_open() and lobby().friends().size() == 1 and lobby().body.up > 0.9 and lobby().people.values()[0].up > 0.9, 12), "and both stand in the graves as before")
	check(await until(func() -> bool: return lobby().sign_post.big.text == "TOWER 77" and lobby().sign_post.small.text == lobby().sign_post.SAYS[2], 5), "with the number on the sign (%s, %s)" % [lobby().sign_post.big.text, lobby().sign_post.small.text])
	await all_at("the sign")
	if who == 1:
		check(not lobby().sign_post.takes(InputEventKey.new()), "only the leader chooses")
	lobby().pulls()
	check(await until(func() -> bool: return a.wave == 1, 20), "both ring, and climb")
	await all_at("up")
	if who == 0:
		a.coop.net.tell("over", [a.wave])
		a.game_over()
	check(await until(func() -> bool: return a.over and lobby() != null and lobby().is_open() and lobby().friends().size() == 1, 15), "both die")
	await all_at("dead")
	if who == 0:
		lobby().sign_post.picks_last()
	check(await until(func() -> bool: return lobby().sign_post.big.text == "TOWER 77" and lobby().sign_post.small.text == lobby().sign_post.SAYS[1], 5), "both read that the same tower comes again (%s)" % lobby().sign_post.big.text)
	await all_at("the same again")
	first = a
	lobby().ready_for[1] = 0.0
	if who == 1: # the leader sleeps
		lobby().hear(0, ["hurry", []])
		lobby().pulls()
		await wait(1.5)
		lobby().holding = true
		await wait(2.5)
		check(lobby().wakes < 0 and lobby().is_ready, "a friend who has only just rung has to wait for the leader")
		lobby().ready_for[1] = lobby().PATIENCE + 6
	else:
		check(await until(sees_ready.bind(1), 8), "the bell of TWO rings")
		lobby().ready_for[1] = lobby().PATIENCE + 6
	check(await until(func() -> bool: return is_instance_valid(current_scene) and current_scene != first and current_scene.is_node_ready() and current_scene.coop, 25), "but not for long: the next climb begins")
	a = current_scene
	check(a.tower_seed == 77 and a.playing, "up the same tower (%d)" % a.tower_seed)
	bad_line = false
	await all_at("the end")

# Four friends on a line that is slow, stops and loses packets, who do everything at the same moment: ring, take the word back, die, and leave in the middle.
# ROUNDS says how often all die and gather again.
func restless() -> void:
	delay = 0.15
	bad_line = true
	await in_order([0, 1, 2, 3])
	await enter_menu()
	a.Arrival.off = false # this time the helicopter comes
	var here := func(most: int) -> bool: return lobby() != null and lobby().is_open() and lobby().friends().size() == most
	check(await until(here.bind(3), 25), "four lie in the cemetery")
	lobby().stands(true)
	await all_at("four")
	lobby().pulls() # all at once, and THREE takes the word back when the last bell has only just rung
	if who == 2:
		check(await until(func() -> bool: return lobby().is_ready and sees_ready(0) and sees_ready(1) and sees_ready(3), 5), "all four bells ring, also when the players are only just standing up")
		await until(func() -> bool: return lobby().body.t > lobby().AGAIN, 1)
		if lobby().wakes < 0:
			lobby().pulls()
	await wait(3.0)
	FileAccess.open(notes + "/%d.woke" % who, FileAccess.WRITE).store_string(str(lobby() == null or lobby().wakes >= 0 or a.arrival != null))
	await all_at("the last moment")
	var woke: Array = range(4).map(func(i: int) -> String: return FileAccess.get_file_as_string(notes + "/%d.woke" % i))
	check(woke.count(woke[0]) == 4, "taking a word back at the last moment counts for everybody or for nobody (%s)" % [woke])
	if woke[0] == "false":
		if who == 2:
			lobby().pulls()
		check(await until(func() -> bool: return lobby() == null or lobby().wakes >= 0, 8), "and then the dead wake up all the same (%s)" % [lobby().people.values().map(func(f: Dictionary) -> bool: return f.ready) + [lobby().is_ready] if lobby() else []])
	check(await until(func() -> bool: return a.arrival != null and a.arrival.t > 11, 20), "the helicopter comes for all")
	check(a.arrival.order.size() == 4 and a.arrival.stage == "hangs", "with four ropes (%s, %s)" % [a.arrival.order, a.arrival.stage])
	await all_at("on the ropes")
	if who == 3: # falls off the line
		goes()
		return
	await wait(1.0)
	a.arrival.skip()
	check(await until(func() -> bool: return a.wave == 1, 20), "one friend is gone, and the first floor begins for the others")
	check(await until(func() -> bool: return a.coop.mates.size() == 2, 25), "who see each other")
	for k in int(OS.get_environment("ROUNDS")) if OS.get_environment("ROUNDS") else 1:
		check(await until(func() -> bool: return a.wave == 1, 20), "the first floor (%d)" % k)
		await all_at("up %d" % k, 3)
		if who == k % 3:
			a.coop.net.tell("over", [a.wave])
			a.game_over()
		check(await until(func() -> bool: return a.over and here.call(2), 20), "all die, and lie in the cemetery again (%d)" % k)
		await all_at("dead %d" % k, 3)
		if who == 0: # pulls twice, so the word goes there and back
			lobby().pulls()
			await wait(1.0)
			lobby().pulls()
			await wait(1.0)
		lobby().pulls()
		var before := a
		check(await until(func() -> bool: return is_instance_valid(current_scene) and current_scene != before and current_scene.is_node_ready() and current_scene.coop and not current_scene.coop.waiting, 25), "and climb again (%d)" % k)
		a = current_scene
		check(a.playing and await until(func() -> bool: return a.coop.mates.size() == 2 and a.coop.mates.values().all(func(m: Node3D) -> bool: return not m.away), 15), "together (%d)" % k)
	check(await until(func() -> bool: return a.wave == 1, 20), "the first floor once more")
	await all_at("the last climb", 3)
	if who == 0:
		a.coop.net.tell("over", [a.wave])
		a.game_over()
	check(await until(func() -> bool: return a.over and here.call(2), 20), "all die once more")
	await all_at("the end", 3)
	lobby().pulls()
	if who == 0: # the host goes while the dead wake up
		check(await until(func() -> bool: return lobby() == null or lobby().wakes >= 0, 10), "all bells ring")
		a.coop.end()
		check(await until(func() -> bool: return lobby() == null, 8), "the host is alone, and all other graves fall in")
		return
	check(await until(func() -> bool: return is_instance_valid(current_scene) and current_scene.is_node_ready() and current_scene.coop == null, 20), "the host is gone")
	await wait(3.0)
	a = current_scene
	check(a.hud.grave == null or a.hud.grave.lobby == null or not a.hud.grave.lobby.is_here(), "and nobody waits for the host's bell")
	if a.over or a.need_mouse and not a.playing: # not on the way up already
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = a.get_viewport().get_visible_rect().size * Vector2(0.5, 0.05)
		root.push_input(click, true)
	check(await until(func() -> bool: return is_instance_valid(current_scene) and current_scene.is_node_ready() and current_scene.playing and current_scene.wave == 1, 25), "one click, and each climbs alone")
	a = current_scene

# A friend who comes while the helicopter is on the way for the others, goes, and comes again.
func latecomer() -> void:
	delay = 0.15
	bad_line = true
	if who == 2:
		await until(func() -> bool: return FileAccess.file_exists(notes + "/0.wakes"), 60)
		for again in 2:
			await enter_menu()
			check(await until(func() -> bool: return lobby() == null or not lobby().is_open(), 6), "no bell to ring for a friend who comes that late (%d)" % again)
			a.playing = true
			check(await until(func() -> bool: return a.hud.grave == null or a.hud.grave.how == "", 6), "one click, and the friend leaves the grave (%d, %s)" % [again, a.arrival.stage if a.arrival else "no helicopter"])
			check(await until(func() -> bool: return a.wave == 1 and a.coop.mates.size() == 2 and not a.player.dragged and absf(a.player.position.y - a.floor_y(1)) < 1.5 and a.player.camera.is_current(), 40), "and stands on the roof with both friends (%d)" % again)
			await wait(1.0)
			FileAccess.open(notes + "/2.came%d" % again, FileAccess.WRITE).close()
			if again == 0:
				goes()
				await wait(1.0)
				a.free()
				a = null
				await process_frame
				Coop.Net.join(code)
		return
	await in_order([0, 1])
	await enter_menu()
	a.Arrival.off = false
	check(await until(func() -> bool: return lobby() != null and lobby().is_open() and lobby().friends().size() == 1, 15), "both lie in the cemetery")
	lobby().stands(true)
	await all_at("both stand", 2)
	lobby().pulls()
	check(await until(func() -> bool: return lobby() == null or lobby().wakes >= 0, 8), "both bells ring")
	FileAccess.open(notes + "/%d.wakes" % who, FileAccess.WRITE).close()
	check(await until(func() -> bool: return a.wave == 1, 45), "the helicopter brings both up")
	check(await until(func() -> bool: return FileAccess.file_exists(notes + "/2.came0"), 40), "the late friend comes")
	check(await until(func() -> bool: return a.coop.mates.size() == 1, 25), "goes")
	check(await until(func() -> bool: return FileAccess.file_exists(notes + "/2.came1") and a.arrival == null, 60), "and comes again, and no second helicopter comes")

# The host leaves the cemetery, and the friends read why.
func deserted() -> void:
	await in_order([0, 1])
	await enter_menu()
	check(await until(func() -> bool: return lobby() != null and lobby().is_open() and lobby().friends().size() == 1, 15), "both lie in the cemetery")
	lobby().stands(true)
	await all_at("both stand")
	await wait(1.5)
	if who == 0:
		a.coop.end()
		check(await until(func() -> bool: return lobby() == null, 8), "the host is alone in the grave again")
		return
	check(await until(func() -> bool: return a.coop == null, 5) and a.hud.joins() == "THE HOST HAS LEFT", "the friend reads why the friend is alone (%s)" % a.hud.joins())
	check(await until(func() -> bool: return lobby() == null and a.hud.grave.how == "menu" and a.get_tree().paused, 8), "and lies in the menu as before")
	a.playing = true
	check(await until(func() -> bool: return a.wave == 1, 15), "one click, and the climb begins alone")

# Two players leave the graves, each on a rope of the helicopter (arrival.gd).
func flown() -> void:
	await in_order([0, 1])
	a = await new_game()
	current_scene = a
	a.timer = 1e9
	await until(func() -> bool: return a.coop.net.is_in(), 20)
	FileAccess.open(notes + "/%d.in" % who, FileAccess.WRITE).close()
	check(await until(func() -> bool: return a.coop.mates.size() >= 1 and not a.coop.waiting, 25), "both are in the room")
	var p = a.player
	if who == 0:
		await wait(1.0)
		a.wants_arrival = true
		check(a.arrives(), "the first player climbs out")
	else:
		check(await until(func() -> bool: return a.arrival != null, 15), "the helicopter comes for the friend as well")
		await wait(1.5)
	check(a.arrival.joins(), "and takes the player along")
	a.timer = 2.0
	var s = a.arrival
	var b = a.coop.mates.values()[0]
	check(await until(func() -> bool: return s.t > s.LIFTS + 3.0, 30), "the rope goes up")
	check(s.order.size() == 2 and s.stage == "hangs", "both hang on the rope (%s, %s)" % [s.order, s.stage])
	var eyes := Afterwards.new() # what is on the screen: by the next step the player has moved on already
	var hands := [] # how far the friend's hand is from the player's hand
	eyes.what = func() -> void:
		var fist: Node3D = b.loose.get(b.LOOSE.find("fist right"))
		if b.visible and fist and fist.visible and p.grabbing:
			hands.append(fist.global_position.distance_to(p.grabbing[0].global_position))
	a.add_child(eyes)
	await until(func() -> bool: return s.t > s.ROOF - 1, 40)
	eyes.queue_free()
	check(hands.size() > 100 and hands.min() > 1.3 and hands.max() < 2.7, "the friend hangs right beside the player all the way (%d frames, from %.2f to %.2f m from hand to hand)" % [hands.size(), hands.min() if hands else 0.0, hands.max() if hands else 0.0])
	check(a.wave == 0, "the first floor waits for everybody")
	if who == 1: # one player lets go long before the other player
		await until(func() -> bool: return s.t > s.ROOF, 10)
		Input.action_press("use")
		await wait(0.1)
		Input.action_release("use")
		check(s.stage == "waits" and s.t < s.OFF, "a player lets go, and the helicopter waits for the friend")
	check(await until(func() -> bool: return s.t > s.LEAVES - 0.4, 40), "to the roof")
	check(p.gun.visible and not p.weapon().has("away") and p.is_on_floor() and b.global_position.distance_to(p.position) < 3 and b.guns[0].visible, "both stand on the roof with a pistol (%s and %s, around %s)" % [p.position, b.global_position, s.spot])
	check(await until(func() -> bool: return a.wave == 1, 20), "then the first floor begins")
	check(await until(func() -> bool: return a.arrival == null, 30), "and the helicopter is gone")
	await off_the_tower(p, b)

# The iron coffin of ONE goes through the parapet and off the tower. TWO sees the gap and the coffin all the way down, and ONE is dead and walks on inside an enemy.
func off_the_tower(p, b) -> void:
	await all_at("before the coffin")
	a.timer = 1e9
	for e in get_nodes_in_group("enemies"):
		if a.coop.mine(e):
			e.hurt(1000000)
	p.god = who == 1
	var hull := func() -> float: # how deep the coffin is, as TWO sees the coffin
		for d: Array in b.drones.values():
			if d[1] == "mech_hull":
				return d[0].global_position.y
		return INF
	if who == 0:
		var suit = p.kit.Mech.new()
		suit.arena = a
		a.game.add_child(suit)
		p.kit.flying.append(suit)
		suit.comes_down(suit.lands_at(p.position))
		await until(func() -> bool: return suit.mood == "open", 15)
		suit.board()
		check(await until(suit.worn, 20), "ONE is in the coffin")
		check(suit.over.to_edge(), "at the edge, with the parapet gone")
		await wait(1.0)
		suit.over.goes(p.edge.nearest()[1], -p.basis.z * 2.4)
		var number: int = suit.get_instance_id()
		check(await until(func() -> bool: return not is_instance_id_valid(number), 25), "the coffin falls into the street")
		check(p.suit == null and p.down and p.health == 0 and not a.over and a.is_roof(p.position), "and ONE has fallen into the street, while the game goes on (%s, %d)" % [p.down, p.health])
		check(p.last.gone and await until(func() -> bool: return a.soul.rides(), 12), "and walks on inside an enemy")
	else:
		check(await until(func() -> bool: return hull.call() < INF, 30), "TWO sees the coffin")
		check(await until(func() -> bool: return a.level.has_meta("wrecks") and a.level.get_meta("wrecks").any(func(w: Array) -> bool: return w[0] == "gap"), 40), "the gap in the parapet is there for TWO as well")
		check(await until(func() -> bool: return hull.call() < a.level.position.y - 30, 20), "the coffin falls past the tower for TWO as well (%.0f m)" % hull.call())
		check(await until(func() -> bool: return b.down, 25), "and TWO sees that ONE is down")
	await all_at("after the coffin")

func wears_one() -> void:
	while not a or not a.coop or not a.coop.leads() or a.wave != 4:
		await wait(0.1)
	a.player.graft.puts_on_at_once("brute")
	a.player.graft.tells()

func join() -> void:
	if who == 0:
		wears_one()
		await enter_alone()
	else:
		await wait(9)
		await enter_room(false)
	check(a.wave == 4 and a.tower_seed == 77, "a player who comes later is on the same floor of the same tower (%d of %d)" % [a.wave, a.tower_seed])
	await same("a player came")
	if who == 1:
		check(await until(func() -> bool: return not a.coop.mates.is_empty() and a.coop.mates.values()[0].arm.has("upper"), 6), "and sees a zombie's arm on the player who was there")
	await all_at("the arm")
	if who == 0:
		a.player.graft.gone()
	check(a.cash >= 400 or who == 0, "with some money to catch up (%d)" % a.cash)
	FileAccess.open(notes + "/%d.spots" % who, FileAccess.WRITE).store_string(str(hash(a.city.street.spots.map(func(s) -> Array: return [s.kind, s.at]))) + " %d" % hash(a.city.list))
	await all_at("the street")
	check(FileAccess.get_file_as_string(notes + "/0.spots") == FileAccess.get_file_as_string(notes + "/1.spots"), "in the same city, with the same cars at the foot of the tower")
	# One Black Forge for both
	var p = a.player
	var machine = a.press_stand()
	var money: int = a.cash
	p.god = true # the press takes a while, in the middle of a crowd: the zombies used to kill both players
	if p.down:
		p.get_up(100)
	a.cash = 5000
	p.guns.assign([a.Guns.make("rifle"), a.Guns.make("pistol")])
	p.loadout.equip(0)
	await all_at("the press")
	if who == 0:
		machine.use()
		await until(func() -> bool: return machine.press.offering, 12)
		await all_at("the gun is in")
		machine.use()
		check(p.guns[0].level == 1, "the gun of ONE comes out better")
	else:
		check(await until(func() -> bool: return machine.press.at >= 0, 5) and machine.press.whose == 0 and machine.press.id == "rifle", "TWO sees the gun of ONE go in")
		check(await until(func() -> bool: return machine.press.offering, 12), "and come out")
		machine.use()
		check(machine.blocked() != "" and p.guns[0].level == 0 and machine.press.offering and a.cash == 5000, "but can't take the gun of ONE (%s)" % machine.blocked())
		await all_at("the gun is in")
		check(await until(func() -> bool: return machine.press.at < 0, 5), "until ONE has")
	a.cash = 10000
	p.loadout.equip(1)
	await all_at("the press is free")
	machine.use() # both at the same time
	await wait(1.5)
	check(machine.press.whose == (-1 if who == 0 else 0) and p.guns[1].has("away") == (who == 0) and a.cash == (5000 if who == 0 else 10000), "if both want the press at once, one player waits, and keeps gun and money (%d, $%d)" % [machine.press.whose, a.cash])
	await wait(4.5)
	if who == 0:
		machine.use()
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	a.cash = money
	await all_at("done with the press")
	p.god = false
	a.rush.elsewhere() # one after another: between two tides nobody comes
	await havoc(3)
	await same("after a fight")
	if who == 1: # the line breaks
		a.coop.net.line.close()
		check(await until(func() -> bool: return a.coop.net.lost >= 0, 5), "the line broke")
		await wait(0.1)
		check(paused, "and nothing moves until the line is back")
		check(await until(func() -> bool: return a.coop.net.lost < 0 and not a.coop.waiting and not paused, 5), "the line comes back without help")
	else:
		await havoc(2)
	await same("the line broke and is back")
	await havoc(2)
	await same("and on")

# A player plays alone up to the fourth floor, with some of a fight already over, and a floor that was chosen.
func enter_alone() -> void:
	a = load("res://game/arena.tscn").instantiate()
	a.need_mouse = false
	a.tower_seed = 77
	a.Gore.at_once = true
	root.add_child(a)
	current_scene = a
	await frames(3)
	await until(func() -> bool: return a.coop.leads(), 10)
	a.Floors.picked[4] = {plan = a.Floors.NAMES.keys()[2], twist = "crowd"}
	a.go_to_floor(4)
	a.score = 1000
	a.timer = 0
	await wait(3)
	await havoc(2.5)
	var crate: Variant = a.map.find_key("c")
	if crate:
		a.smash(crate, Vector3.UP)
	check(await until(func() -> bool: return a.coop.mates.size() == 1, 25), "a friend comes")
