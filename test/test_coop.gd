extends "res://test/test_fps.gd"
# Several players in one game: a process for each player, in real time. The first process hosts (game/host.gd), and every game, also the first, reaches the
# room through a slow line. Each process writes down what the player there sees, and the first process compares.
# test/coop.sh starts the processes: scripts/test.sh, or SUITES=fight scripts/test.sh for one part

const LATE := 0.07 # seconds a message needs from the room to a game,
var delay := LATE # and in this suite
const Coop := preload("res://game/coop.gd")
const Host := preload("res://game/host.gd")
const Wire := Host.Wire

var port := 0
var who := 0
var many := 0
var part := ""
var notes := "" # the folder where the processes tell each other how far along the test is
var code := "" # the host's, with the address of the slow line
var slow: UDPServer
var lines: Array = [] # the slow lines: [the end at the game, the end at the room, what's on the way to the game: [when, bytes], until when nothing comes, when the game last said anything]
var now := 0.0
var bad_line := false # what comes from the room stops for a moment now and then, and then all the messages come at once. And some packets get lost,
var loses := 0.02 # which share of all packets
var a: Node3D

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	port = int(args[0])
	who = int(args[1])
	many = int(args[2])
	part = args[3]
	notes = args[4]
	Host.Meet.Post.at = "" # no suite asks the internet for anything
	if who == 0:
		check(Host.open(Coop.Net.new_code(), port + 10000), "the first process hosts")
		slow = UDPServer.new()
		slow.listen(port)
		var home := Host.Door.at_home() # so each process can also have a separate container (notes/together.md)
		FileAccess.open(notes + "/code", FileAccess.WRITE).store_string("grave-" + Coop.Net.writes("%s:%d" % [home if home else "127.0.0.1", port], "", Host.us.secret))
		check_pure()
	seed(hash([part, who]))
	while code == "":
		await process_frame
		code = Coop.Net.reads(FileAccess.get_file_as_string(notes + "/code")) if FileAccess.file_exists(notes + "/code") else ""
	Coop.Net.join(code)
	await call(part)
	if a:
		a.free()
	FileAccess.open(notes + "/%d.over" % who, FileAccess.WRITE).close()
	if who == 0: # the host goes last
		await until(func() -> bool: return range(many).all(func(i: int) -> bool: return FileAccess.file_exists(notes + "/%d.over" % i)), 20)
	Coop.Net.leave()
	await finish()

func check(ok: bool, what: String) -> void:
	super.check(ok, "%s: %s" % [["ONE", "TWO", "THREE", "FOUR"][who], what])

# --- The slow line ---

func _process(delta: float) -> bool:
	if Host.us: # also when there's no game here
		Host.us.poll()
	if not slow:
		return false
	now += delta
	slow.poll()
	while slow.is_connection_available():
		var to_room := PacketPeerUDP.new()
		to_room.connect_to_host("127.0.0.1", port + 10000)
		lines.append([slow.take_connection(), to_room, [], 0.0, now])
	for l: Array in lines.duplicate():
		var game: PacketPeerUDP = l[0]
		var room: PacketPeerUDP = l[1]
		while room.get_available_packet_count() > 0:
			l[2].append([now + delay, room.get_packet()])
		if bad_line and now > l[3] + 1:
			l[3] = now + randf_range(0.1, 0.4)
		while l[2] and l[2][0][0] <= now and now >= l[3]:
			var packet: PackedByteArray = l[2].pop_front()[1]
			if not bad_line or randf() > loses:
				game.put_packet(packet)
		while game.get_available_packet_count() > 0:
			l[4] = now
			var packet := game.get_packet()
			if not bad_line or randf() > loses:
				room.put_packet(packet)
		if now - l[4] > 15: # a game says something twice a second
			game.close()
			room.close()
			lines.erase(l)
	return false

# The player goes, and the room stays, or everybody would be alone.
func goes() -> void:
	Coop.Net.us.line.close()
	Coop.Net.us = null

# --- What needs nobody else ---

func check_pure() -> void:
	var worst := 0.0
	var b := PackedByteArray()
	b.resize(6)
	for i in 5000:
		var q := Quaternion(randfn(0, 1), randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()
		Coop.Mate.put_turn(b, 0, q)
		worst = maxf(worst, q.angle_to(Coop.Mate.turn_of(b, 0)))
	check(worst < 0.002, "a turn comes out the same as the turn that went in (%.4f off at most)" % worst)
	check(Coop.fits([1, 2.0, Vector3.ONE], [TYPE_INT, TYPE_FLOAT, TYPE_VECTOR3]) and not Coop.fits([1, NAN, Vector3.ONE], [TYPE_INT, TYPE_FLOAT, TYPE_VECTOR3]) and not Coop.fits([1, 2.0, Vector3(0, INF, 0)], [TYPE_INT, TYPE_FLOAT, TYPE_VECTOR3]) and not Coop.fits([1], []), "what isn't a number doesn't get in")
	var key := Coop.Net.new_code()
	var letters := Coop.Net.writes("192.168.100.23:27414", "203.0.113.255:65535", key)
	var said := "Come and play!\nGRAVE-%s, the code" % letters.to_upper()
	Coop.Net.join(Coop.Net.reads(said))
	check(letters.length() == 31 and Coop.Net.us.ways == ["192.168.100.23:27414", "203.0.113.255:65535"] and Coop.Net.us.code.substr(20, 10) == key, "what goes into a code comes out again, also out of a whole message (%s, %s)" % [letters, Coop.Net.us.ways])
	Coop.Net.join(Coop.Net.writes("10.0.0.2:27415", "", key))
	check(Coop.Net.us.ways == ["10.0.0.2:27415"], "a code for one home has one address")
	var wrong := 0
	for k in letters.length():
		for l in Coop.Net.LETTERS:
			wrong += int(l != letters[k] and Coop.Net.reads("grave-" + letters.left(k) + l + letters.substr(k + 1)) != "")
		wrong += int(k < 30 and letters[k] != letters[k + 1] and Coop.Net.reads("grave-" + letters.left(k) + letters[k + 1] + letters[k] + letters.substr(k + 2)) != "")
		wrong += int(Coop.Net.reads("grave-" + letters.left(k)) != "")
	check(wrong == 0 and Coop.Net.reads("grave-abcdefghjk") == "" and Coop.Net.reads("grave-" + letters + "a") == "", "a code with one wrong letter, with two letters swapped or with a piece missing is refused (%d weren't)" % wrong)
	Coop.Net.us = null
	var seal := Wire.Seal.of(key)
	var letter := func(place: String) -> Array: return Host.Meet.Way.reads(seal.locks(("0abcdefghabcdefgh\n0\n" + place).to_ascii_buffer(), seal.letter), seal, false)
	var good := ["192.168.1.20 5000", "203.0.113.7 65535", "2001:db8:0:0:0:0:0:1 1024"]
	var bad := ["127.0.0.1 27414", "192.168.1.255 5000", "239.255.255.250 1900", "255.255.255.255 9", "0.0.0.0 5000", "ff02:0:0:0:0:0:0:1 5000", "0:0:0:0:0:0:0:1 5000", "192.168.1.20 0", "192.168.1.20 70000", "example.com 80", ""]
	check(good.all(func(p: String) -> bool: return letter.call(p) != []) and bad.all(func(p: String) -> bool: return letter.call(p) == []), "a friend's letter can only name another computer, never this computer or everybody at once %s" % [good.filter(func(p: String) -> bool: return letter.call(p) == []) + bad.filter(func(p: String) -> bool: return letter.call(p) != [])])
	check(Host.Meet.Way.reads(seal.locks("0abcdefghabcdefgh\n0\n192.168.1.20 5000".to_ascii_buffer(), seal.stamp), seal, false) == [], "and a message of a line is no letter")
	var at := Vector3.ZERO # a runner whose line stops for a third of a second
	var track: Array = range(40).map(func(i: int) -> Array: return [i * 0.05, Vector3(i * 0.5, 0, 0)])
	var known: Array = []
	var most := 0.0
	for i in 100:
		var clock := i / 60.0
		if clock < 0.7 or clock > 1.03:
			while track and track[0][0] < clock + 0.1:
				known.append(track.pop_front())
		var to := Coop.Mate.catch_up(at, Coop.Mate.between(known, clock), 1 / 60.0)
		most = maxf(most, to.distance_to(at))
		at = to
	check(most < 0.5 and absf(at.x - 16.5) < 0.2, "a runner that is behind hurries, and isn't suddenly there (%.2f m in one frame, and %.1f of 16.5 m in the end)" % [most, at.x])
	at = Vector3.ZERO # and one whose messages of a whole second got lost, as over Wi-Fi: the runner has run 9 metres on
	most = 0.0
	known = []
	for i in 150:
		var clock := i / 60.0
		if fmod(clock, 0.05) < 1 / 60.0 and (clock < 0.7 or clock > 1.8):
			known.append([clock + 0.1, Vector3((clock + 0.1) * 8, 0, 0)])
		if known:
			var to := Coop.Mate.catch_up(at, Coop.Mate.between(known, clock), 1 / 60.0)
			most = maxf(most, to.distance_to(at))
			at = to
	check(most < 1.5 and absf(at.x - 149 / 60.0 * 8) < 0.4, "nor when the messages of a second are lost (%.2f m in one frame, and %.1f of %.1f m in the end)" % [most, at.x, 149 / 60.0 * 8])
	check(Coop.Mate.catch_up(Vector3.ZERO, [[0.0, Vector3.ZERO], [0.05, Vector3(9, 0, 0)], 0.1], 1 / 60.0).x == 9, "but a friend who is put somewhere else is there at once")
	check(not Coop.is_state({}) and not Coop.is_way({plan = "yard"}) and Coop.is_way({}), "nonsense is thrown away")

# --- The game ---

# What this one sees, for the first one to compare.
func note(at: String) -> void:
	var c = a.coop
	var f := FileAccess.open(notes + "/%d.%s" % [who, at], FileAccess.WRITE)
	var tags: Array = c.roll.keys()
	tags.sort()
	f.store_string(var_to_str({wave = a.wave, tower = a.tower_seed, tags = tags, health = tags.map(func(t: int) -> int: return c.roll[t].health), whose = tags.map(func(t: int) -> int: return c.roll[t].whose), turns = tags.map(func(t: int) -> int: return c.roll[t].turns), there = c.standing().keys(),
		kinds = tags.map(func(t: int) -> String: return c.roll[t].kind), gone = tags.map(func(t: int) -> int: return c.gone_of(c.roll[t])), flies = tags.map(func(t: int) -> bool: return not c.roll[t].parts.is_empty() or c.roll[t].flags & c.LIMP != 0), places = tags.map(func(t: int) -> Vector3: return chest_of(c.roll[t])),
		picked = a.Floors.picked, next = a.next != null, mates = c.mates.size(), left = -1 if a.goal else a.to_spawn, over = a.over}))
	f.close()

func noted(by: int, at: String) -> Dictionary:
	var path := notes + "/%d.%s" % [by, at]
	for i in 60 * 20:
		if FileAccess.file_exists(path):
			await wait(0.1)
			var said: Variant = str_to_var(FileAccess.get_file_as_string(path))
			if said is Dictionary: # or the other process is still writing the file
				return said
		await process_frame
	return {}

# Why no zombie comes, in one line.
func game_now() -> String:
	var p = a.player
	return "leads %s, %d to come, %d here, timer %.1f, mood \"%s\", thrown off \"%s\", next %s, over %s, alone %s, player at %s, health %d, down %s, last \"%s\", fall \"%s\", edge \"%s\"" % [a.coop.leads(), a.to_spawn, a.alive, a.timer, a.rush.mood, a.debt.phase, a.next != null, a.over, a.coop.waiting or a.coop.ahead, p.position.snappedf(0.1), p.health, p.down, p.last.how, p.fall.how, p.edge.how]

func wait(secs: float) -> void:
	await create_timer(secs).timeout

func until(what: Callable, most: float) -> bool:
	var from := Time.get_ticks_msec()
	while not what.call():
		if Time.get_ticks_msec() - from > most * 3000: # three times as long as needed: other agents test at the same time
			return false
		await physics_frame
	return true

# Everybody has got this far.
func all_at(at: String, but := -1) -> void:
	FileAccess.open(notes + "/%d.at.%s" % [who, at], FileAccess.WRITE).close()
	check(await until(func() -> bool: return range(many).all(func(i: int) -> bool: return i == but or FileAccess.file_exists(notes + "/%d.at.%s" % [i, at])), 40), "all get to \"%s\"" % at)

# Do all players see the same? Nobody does anything for a moment, so no message is on the way.
func same(at: String, but := -1) -> void:
	await all_at(at, but)
	if who == but:
		return
	a.coop.think = INF # nobody hands a zombie over now
	var timer: float = a.timer
	a.timer = INF # and no new enemy comes. Two seconds more on the timer didn't keep a tide away, which sets the timer to 0 when the tide begins
	var own: Array = a.coop.roll.values().filter(a.coop.mine) # and each player's machine stops the zombies that hunt that player, or on a slow line everybody sees the zombies somewhere else
	for e in own:
		e.set_physics_process(false)
	await wait(0.4)
	for k in 3: # a zombie may just be falling off the roof
		await wait(0.5)
		await all_at("%s %d" % [at, k], but) # a machine that stood still for some seconds has lost the zombies to the friend meanwhile, so both look at the same moment
		note("%s %d" % [at, k])
	for i in many:
		if i == who or i == but:
			continue
		var best := []
		for k in 3:
			var mine: Dictionary = await noted(who, "%s %d" % [at, k])
			var from_friend: Dictionary = await noted(i, "%s %d" % [at, k])
			var off := mine.keys().filter(func(key: String) -> bool: return key not in ["mates", "places", "flies", "turns", "there"] and mine[key] != from_friend.get(key))
			if not off and range(mine.places.size()).any(func(n: int) -> bool: return not mine.flies[n] and not from_friend.flies[n] and mine.places[n].y > a.floor_y(mine.wave) - 0.3 and mine.places[n].distance_to(from_friend.places[n]) > {"crow": 4.0, "boss": 2.4, "hurler": 2.4, "climber": 3.0, "wheel": 6.0}.get(mine.kinds[n], 1.2)): # zombies walk on, and one of the players sees a zombie move a little later
				off = ["places"]
			if k == 0 or off.size() < best[0].size():
				best = [off, mine, from_friend]
		check(best[0].is_empty(), "%s: sees the same as %s, %d zombies%s" % [at, ["ONE", "TWO", "THREE", "FOUR"][i], best[1].tags.size(), "".join(best[0].map(func(key: String) -> String: return "\n     %s: %s and %s" % [key, best[1][key], best[2].get(key)] + ("" if key != "whose" else ", handed on %s and %s times, standing %s and %s" % [best[1].turns, best[2].get("turns"), best[1].there, best[2].get("there")])))])
	await wait(0.3)
	a.coop.think = 0.5
	if a.timer == INF: # or another floor has begun
		a.timer = timer
	for e: Variant in own:
		if is_instance_valid(e) and e.health > 0 and a.coop.mine(e):
			e.set_physics_process(true)

# Each comes in when the one before is there.
func in_order(order: Array) -> void:
	var at := order.find(who)
	if at > 0:
		check(await until(func() -> bool: return FileAccess.file_exists(notes + "/%d.in" % order[at - 1]), 40), "the one before is there")

func enter_room(bare := true) -> void:
	a = await new_game(bare)
	current_scene = a
	var why := [""] # the player goes on alone, when the room lets nobody in
	var alone := func() -> bool:
		if not a.coop:
			why[0] = a.hud.joins()
		elif a.coop.net.refused:
			why[0] = a.coop.net.refused
		return a.coop == null
	await until(func() -> bool: return alone.call() or a.coop.net.is_in(), 20)
	FileAccess.open(notes + "/%d.in" % who, FileAccess.WRITE).close()
	check(await until(func() -> bool: return alone.call() or a.coop.mates.size() >= 1 and a.wave > 0 and not a.coop.waiting, 25) and a.coop != null, "is in the room, sees others, and the game has begun %s" % why[0])

# No enemy is there and no enemy comes, for everybody. First all clocks stand: a zombie that comes on the machine of ONE after TWO has looked is still on
# the way to TWO, and TWO took that dying zombie for the zombie of the test (suite `over`, in three runs of eight on GitHub).
func empty_floor() -> void:
	a.timer = INF
	a.to_spawn = 5 # or the floor would be over
	await all_at("the clocks stand")
	await wait(0.5)
	a.to_spawn = 5 # again: until both clocks stood, one more enemy may have come, with the real number for the friend
	for tag: int in a.coop.roll.keys():
		var e = a.coop.roll[tag]
		a.coop.dead[tag] = true
		a.coop.roll.erase(tag)
		e.remove_from_group("enemies")
		e.free()
	a.alive = 0

# Whether the other one wrote down the same.
func agree(at: String, what: Variant) -> bool:
	var f := FileAccess.open(notes + "/%d.says.%s" % [who, at], FileAccess.WRITE)
	f.store_string(var_to_str(what))
	f.close()
	var path := notes + "/%d.says.%s" % [1 - who, at]
	if not await until(func() -> bool: return FileAccess.file_exists(path), 15):
		return false
	await wait(0.1)
	var from_friend: Variant = str_to_var(FileAccess.get_file_as_string(path))
	if from_friend != what:
		print("the other player's: ", from_friend)
	return from_friend == what

# Everything at once, by everybody: shots, blasts, throws, ice, blades, lost legs.
func havoc(secs: float) -> void:
	var p = a.player
	var until_then := Time.get_ticks_msec() + secs * 1000
	while Time.get_ticks_msec() < until_then:
		await wait(randf_range(0.02, 0.12))
		p.health = 100
		var all: Array = get_nodes_in_group("enemies")
		if not all:
			continue
		var e = all.pick_random()
		match randi() % 9:
			0, 1, 2: e.hurt(randi_range(5, 30))
			3: e.launch((e.position - p.position).normalized(), 9)
			4: e.chill(0.6, 3, 60)
			5: a.blast(e.position + Vector3.UP, 2.5, 25)
			6:
				if e.rising <= 0 and not e.parts and e.pieces.size() > 9:
					var leg: int = [7, 9, 8, 10].pick_random()
					e.sever(leg, Vector3.UP * 3)
					e.lose(leg)
			7: e.stagger(Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), 6)
			8: p.position = Vector3(randf_range(6, 30), p.position.y, randf_range(6, 26))

func chest_of(e) -> Vector3:
	return e.pieces[0].node.global_position if e.pieces.size() > 10 else e.position

func put(kind: String, at: Vector3, player_id: int, speed := -1.0) -> Node3D:
	var e = a.make_enemy(kind)
	e.position = at
	a.game.add_child(e)
	e.rising = 0.0
	e.position = at
	if speed >= 0.0: # before the friend hears of the enemy, or the enemy walks on the friend's machine
		e.speed = speed
	a.coop.born(e, player_id, a.to_spawn)
	return e

# A boss that does nothing but what the test says.
func calm_down(b) -> void:
	for key: String in ["charge", "idle", "rest"]:
		if key in b:
			b.set(key, 9e9)
	if "here_for" in b:
		b.here_for = -9e9

func of_kind(kind: String) -> Array:
	return a.coop.roll.values().filter(func(e) -> bool: return e.kind == kind)

# In a player's own room, with nobody there: everything has to be the same as without a room.
func alone() -> void:
	a = await new_game(true)
	current_scene = a
	await until(func() -> bool: return a.coop.leads() and a.wave > 0, 20)
	var c = a.coop
	var p = a.player
	a.timer = INF
	a.to_spawn = 0
	p.god = true
	for e in c.roll.values():
		e.free()
	c.roll.clear()
	await frames(2)
	a.wave = 6
	a.rest.risen = true # nothing crawls, or that would have to be over too
	var last = put("walker", Vector3(4, 0, 24), 0) # so the floor isn't done
	var h = put("host", Vector3(14, 0, 8), 0)
	h.hurt(h.health)
	await wait(1.3)
	check(a.alive == 2 and of_kind("leech").size() == 1, "what comes out of a host counts (%d alive)" % a.alive)
	for e in of_kind("leech"):
		e.hurt(999)
	var body = put("walker", Vector3(14, 0, 12), 0)
	body.hurt(body.health)
	await wait(1.8)
	put("necromancer", Vector3(16, 0, 14), 0)
	check(await until(func() -> bool: return c.roll.size() > 2, 14), "a zombie is raised, and counts (%d alive)" % a.alive)
	await wait(0.5)
	last.hurt(9999)
	for e in of_kind("necromancer"):
		e.hurt(9999)
	await wait(0.4)
	check(a.alive > 0 and not a.next and c.roll.values().all(func(e) -> bool: return e.raised), "so the floor isn't over with only raised zombies left (%d)" % a.alive)
	for e in c.roll.values():
		e.hurt(9999)
	check(await until(func() -> bool: return a.next != null, 5), "and when nobody is left the floor is over (%d alive)" % a.alive)
	c.net.line.close()
	await until(func() -> bool: return c.net.lost >= 0, 5)
	check(not paused and not c.words(), "a broken line doesn't matter to you")
	check(await until(func() -> bool: return c.net.lost < 0, 5), "and the line comes back without help")
	p.god = false
	p.safe = 0
	p.hurt(500, Vector3.ZERO)
	check(a.over and not p.down, "without friends you just die")

# One wall with holes, one wall down, a window, a door, a panel and a crate of the next floor, and with another number others.
func break_upstairs(k: int) -> void:
	var up: Dictionary = a.upper
	var y: float = a.next.global_position.y
	var walls: Array = up.map.keys().filter(func(c: Vector2i) -> bool: return up.map[c] == "#" and a.up_there("holes", "may_fall", [c]))
	a.holes.shot(a.cell_center(walls[k].x, walls[k].y) + Vector3(1, y + 1.2, 0), 0.6, Vector3.LEFT)
	a.up_there("holes", "falls", [walls[-1 - k], Vector3.LEFT])
	var crates: Array = up.map.keys().filter(func(c: Vector2i) -> bool: return up.map[c] == "c")
	if crates.size() > k:
		a.up_there("", "smash", [crates[k], Vector3.LEFT])
	if up.shell:
		up.shell.break_pane(3 + k, up.shell.panes[3 + k].out)
		var door: Vector2i = up.shell.doors.keys()[k]
		up.shell.break_door(door, up.shell.doors[door].along)
		a.up_there("shell", "drop", [up.shell.covered.keys().filter(func(c: Vector2i) -> bool: return up.map[c] == ".")[7 + k * 9], Vector3.UP])

func broken_upstairs() -> Array:
	return broken_on(a.upper.holes, a.upper.map, a.upper.shell)

# [cells with holes and which blocks are gone, crates and walls that are left, frames that are left, glass and doors]
func broken_on(holes, map: Dictionary, shell) -> Array:
	var cells: Array = holes.gone.keys()
	cells.sort()
	return [cells.map(func(c: Vector2i) -> Array: return [c, hash(holes.gone[c])]), map.values().count("c"), map.values().count("#"), map.values().count("D"), holes.fallen.size(), shell.broken() if shell else []]

# --- Everybody does everything new at the same time (the night to 2026-12-29) ---

func all_go_to(n: int) -> void:
	if who == 0:
		a.go_to_floor(n)
	check(await until(func() -> bool: return a.wave == n and a.level.has_meta("dressed"), 20), "everybody is on floor %d" % n)
	if not a.goal: # on a floor with a job the leader's game alone decides how many come (goals.gd), and tells nobody
		a.to_spawn = 30
	await all_at("floor %d" % n)

# What everybody has to agree about once no player does anything any more. Two shots at the same place at the same moment may take other blocks here than there,
# and then a lump may hang from nothing and fall on one machine only (44 blocks once). So blocks are only counted, and what is down has to be the same.
func world() -> Dictionary:
	var c = a.coop
	var hung := func(holes, map: Dictionary, shell) -> Dictionary:
		var fallen: Array = holes.fallen.keys()
		fallen.sort()
		var blocks := {}
		for cell: Vector2i in holes.gone:
			if map.get(cell, "") in ["#", "c", "D"]: # nobody sees which blocks were gone before the whole cell fell
				blocks[cell] = holes.gone[cell].count(1)
		return {walls = map.values().count("#"), crates = map.values().count("c"), doorways = map.values().count("D"), fallen = fallen, broken = shell.broken() if shell else [], blocks = blocks}
	var guns := {} # as the player holds the gun, and as each friend sees the gun
	var g: Dictionary = a.player.weapon()
	guns[c.net.me] = [g.id, g.level, c.Mate.parts_as(g.id, g.get("extras", {}))]
	for id: int in c.mates:
		var held: PackedStringArray = c.mates[id].held.split(" ")
		guns[id] = [held[0], int(held[1]), int(held[3])] if held.size() > 3 else []
	return {here = hung.call(a.holes, a.map, a.shell), up = hung.call(a.upper.holes, a.upper.map, a.upper.shell) if a.next and a.is_up() else {}, guns = guns, wave = a.wave, next = a.next != null, alive = a.alive,
		weather = a.city.want.hash(), burnt = a.blaze.black.size()}

func same_world(at: String) -> void:
	a.timer = INF
	await all_at("quiet, " + at)
	await wait(2.5) # what burns goes on burning, and the last messages come
	await same(at)
	for k in 3: # what comes from a friend can bring down more, and then the friends hear of that as well
		await until(func() -> bool: return a.up_due.is_empty() and a.holes.was.is_empty() and a.holes.compares.is_empty() and (not a.upper or a.upper.holes.compares.is_empty()), 8)
		await all_at("even %d, %s" % [k, at])
		await wait(0.4)
	var mine := world()
	FileAccess.open(notes + "/%d.world %s" % [who, at], FileAccess.WRITE).store_string(var_to_str(mine))
	await all_at("saw " + at)
	await wait(0.2)
	for i in many:
		if i == who:
			continue
		var other: Dictionary = str_to_var(FileAccess.get_file_as_string(notes + "/%d.world %s" % [i, at]))
		var off := []
		for key: String in mine:
			if key not in ["here", "up"] and str(mine[key]) != str(other[key]) and not (key == "guns" and range(many).all(func(k: int) -> bool: return mine.guns.get(k) == other.guns.get(k))):
				off.append("%s: %s and %s" % [key, str(mine[key]).left(300), str(other[key]).left(300)])
		for floor_: String in ["here", "up"]:
			for key: String in mine[floor_]:
				if key != "blocks" and str(mine[floor_][key]) != str(other[floor_].get(key)):
					off.append("%s, %s: %s and %s" % [floor_, key, str(mine[floor_][key]).left(300), str(other[floor_].get(key)).left(300)])
			var mine_blocks: Dictionary = mine[floor_].get("blocks", {})
			var other_blocks: Dictionary = other[floor_].get("blocks", {})
			var far := {}
			for cell: Vector2i in mine_blocks.merged(other_blocks):
				var much: int = mine_blocks.get(cell, 0) - other_blocks.get(cell, 0)
				if much:
					far[cell] = [mine_blocks.get(cell, 0), other_blocks.get(cell, 0)]
			if far:
				off.append("%s, blocks: %s" % [floor_, far])
			print("     %s: %d cells with holes %s, blocks apart in %d cells" % [at, mine_blocks.size(), floor_, mine_blocks.merged(other_blocks).keys().filter(func(cell: Vector2i) -> bool: return mine_blocks.get(cell, 0) != other_blocks.get(cell, 0)).size()])
		check(off.is_empty(), "%s: the same world as %s%s" % [at, ["ONE", "TWO", "THREE", "FOUR"][i], "".join(off.map(func(line: String) -> String: return "\n     " + line))])
	await all_at("compared " + at)
