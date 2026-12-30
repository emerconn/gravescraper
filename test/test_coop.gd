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
	f.store_string(var_to_str({wave = a.wave, tower = a.tower_seed, tags = tags, health = tags.map(func(t: int) -> int: return c.roll[t].health), whose = tags.map(func(t: int) -> int: return c.roll[t].whose),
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
		note("%s %d" % [at, k])
	for i in many:
		if i == who or i == but:
			continue
		var best := []
		for k in 3:
			var mine: Dictionary = await noted(who, "%s %d" % [at, k])
			var from_friend: Dictionary = await noted(i, "%s %d" % [at, k])
			var off := mine.keys().filter(func(key: String) -> bool: return key not in ["mates", "places", "flies"] and mine[key] != from_friend.get(key))
			if not off and range(mine.places.size()).any(func(n: int) -> bool: return not mine.flies[n] and not from_friend.flies[n] and mine.places[n].y > a.floor_y(mine.wave) - 0.3 and mine.places[n].distance_to(from_friend.places[n]) > {"crow": 4.0, "boss": 2.4, "hurler": 2.4, "climber": 3.0, "wheel": 6.0}.get(mine.kinds[n], 1.2)): # zombies walk on, and one of the players sees a zombie move a little later
				off = ["places"]
			if k == 0 or off.size() < best[0].size():
				best = [off, mine, from_friend]
		check(best[0].is_empty(), "%s: sees the same as %s, %d zombies%s" % [at, ["ONE", "TWO", "THREE", "FOUR"][i], best[1].tags.size(), "".join(best[0].map(func(key: String) -> String: return "\n     %s: %s and %s" % [key, best[1][key], best[2].get(key)]))])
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
	for tag: int in a.coop.roll.keys():
		var e = a.coop.roll[tag]
		a.coop.dead[tag] = true
		a.coop.roll.erase(tag)
		e.remove_from_group("enemies")
		e.free()
	a.alive = 0

class Ears extends Logger: # what the engine complains about
	var heard: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, what: String, why: String, _editor: bool, _kind: int, _traces: Array[ScriptBacktrace]) -> void:
		heard.append(why if why else what)

# A line straight to the room, and what a stranger says there: locked with a secret, or just bytes.
func knock(message: PackedByteArray, secret := "") -> Wire.Line:
	var line := Wire.calls("127.0.0.1", port + 10000, Wire.Seal.of(secret if secret else "nobody"))
	await until(func() -> bool:
		line.hears()
		return line.is_open(), 3)
	if secret:
		line.say(message)
	elif message:
		line.peer.send(0, message, ENetPacketPeer.FLAG_RELIABLE)
		line.socket.flush() # or the message waits here until the line is asked for news
	return line

# One more player, who is nothing but a line.
func extra(there := code) -> Coop.Net:
	var net := Coop.Net.new()
	net.code = there
	net.ways.append(Coop.Net.unpack(there.left(10)))
	net.dial()
	return net

# Until all the lines of the extra players say so.
func lines_until(nets: Array, what: Callable, most: float) -> bool:
	var at := [Time.get_ticks_msec()]
	return await until(func() -> bool:
		for net: Coop.Net in nets:
			net.poll((Time.get_ticks_msec() - at[0]) / 1000.0)
			while net.next():
				pass
		at[0] = Time.get_ticks_msec()
		return what.call(), most)

# Strangers at the host's port, one player too many, another version, a player who sends nonsense, and a host who leaves.
func hosts() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	a.player.god = true
	a.coop.think = INF
	var number: String = Host.Version.text()
	await all_at("in")
	var longest := [0.0]
	var watch := func() -> void:
		longest[0] = maxf(longest[0], a.coop.net.quiet.get(1 - a.coop.net.me, 99.0) if a.coop else 99.0)
	process_frame.connect(watch)
	if who == 0:
		var ears := Ears.new()
		OS.add_logger(ears)
		var room: Host = Host.us
		var hello := ("aaaaaaaaaa\n-1\n" + number).to_ascii_buffer()
		var strangers := { # what a stranger says, and the secret, or "" for bytes that aren't locked
			"with a wrong secret": [hello, "aaaaaaaaaa"],
			"with the beginning of the secret": [hello, room.secret.left(9)],
			"with a web browser": ["GET / HTTP/1.1\r\nHost: 127.0.0.1\r\nUser-Agent: Mozilla/5.0\r\n\r\n".to_ascii_buffer(), ""],
			"with garbage": [Crypto.new().generate_random_bytes(1000), ""],
			"with one byte": [PackedByteArray([0]), ""],
			"with a first message that makes no sense": ["aaaaaaaaaa".to_ascii_buffer(), room.secret],
			"with a first message that is too long": [hello + Crypto.new().generate_random_bytes(200), room.secret],
		}
		for what: String in strangers:
			var line: Wire.Line = await knock(strangers[what][0], strangers[what][1])
			var answers: Array[PackedByteArray] = []
			check(await until(func() -> bool:
				answers.append_array(line.hears())
				return line.is_over(), 1) and not answers and not line.wrong, "a stranger %s is sent away without a word" % what)
		var mirror: Wire.Line = await knock(hello, room.secret) # a stranger in between, who sends the friend's words once more
		mirror.sent -= 1
		mirror.say(hello)
		check(await until(func() -> bool: return room.players().any(func(g: Host.Guest) -> bool: return g.me == "aaaaaaaaaa" and g.wrong), 2), "a message that comes a second time doesn't count")
		mirror.close()
		check(await until(func() -> bool: return room.players().size() == 2, 3), "the friend hangs up")
		var first := PackedByteArray([1, 0, 0, 0, 0, 0, 0, 0]) + ("dddddddddd\n-1\n" + number).to_ascii_buffer()
		first = room.seal.locks(first, room.seal.stamp) # as the stranger has recorded the message on the way
		var real: Wire.Line = await knock(first)
		var is_in := func() -> bool: return room.players().any(func(g: Host.Guest) -> bool: return g.me == "dddddddddd")
		check(await until(func() -> bool:
			real.hears()
			return is_in.call(), 2), "a friend comes in")
		var thief: Wire.Line = await knock(first)
		check(await until(func() -> bool:
			real.hears()
			thief.hears()
			return thief.is_over(), 2) and is_in.call() and real.is_open(), "a stranger who sends a friend's first message once more, on another line, stays outside, and the friend stays in")
		real.close()
		var raw := PacketPeerUDP.new() # and what comes in without ENet
		raw.connect_to_host("127.0.0.1", port + 10000)
		for long: int in [1, 2, 4, 8, 48, 500, 1400]:
			raw.put_packet(Crypto.new().generate_random_bytes(long))
			raw.put_packet(PackedByteArray(Host.Meet.KNOCK) + Crypto.new().generate_random_bytes(long))
		await wait(0.3)
		check(raw.get_available_packet_count() == 0, "nobody answers a packet that no game sends")
		var lazy: Wire.Line = await knock(PackedByteArray())
		var alive: Wire.Line = await knock(PackedByteArray())
		lazy.said = 1 << 60 # or a sign of life with the wrong lock gives the stranger away
		alive.said = 1 << 60
		var from := Time.get_ticks_msec()
		check(await until(func() -> bool:
			alive.hears()
			lazy.hears()
			return alive.is_over() and lazy.is_over(), 8), "a stranger who says nothing doesn't stay for ever (%.1f s)" % ((Time.get_ticks_msec() - from) / 1000.0))
		var crowd: Array[Wire.Line] = []
		for k in 100:
			crowd.append(Wire.calls("127.0.0.1", port + 10000, room.seal))
		var most := [0]
		var ends := Time.get_ticks_msec() + 3000
		await until(func() -> bool:
			most[0] = maxi(most[0], room.lines.size())
			for line in crowd:
				line.hears()
			return Time.get_ticks_msec() > ends, 9)
		check(most[0] <= Host.MOST + 2 * Host.KNOCKS, "a hundred lines at once are a few at a time (%d)" % most[0])
		var friend: Wire.Line = await knock(("cccccccccc\n-1\n" + number).to_ascii_buffer(), room.secret)
		check(await until(func() -> bool: return room.players().size() == 3, 3), "a friend gets in between all the strangers")
		var big := PackedByteArray()
		big.resize(Wire.LONGEST)
		var g: Host.Guest = room.players()[-1]
		from = Time.get_ticks_usec()
		var sent := 0
		while g.is_open() and sent < 400:
			g.say(big)
			sent += 1
		check(not g.is_open(), "a friend who never reads is out after %d MB, and the host has waited %.0f ms" % [sent / 16, (Time.get_ticks_usec() - from) / 1000.0])
		check(await until(func() -> bool: return room.lines.size() == 2 and a.coop.net.others().size() == 1, 8), "and in the end only the two players are left (%d lines)" % room.lines.size())
		friend.close()
		for line in crowd:
			line.close()
		OS.remove_logger(ears)
		check(ears.heard.is_empty(), "and the engine never complains %s" % [ears.heard.slice(0, 4)])
	await all_at("strangers")
	check(longest[0] < 2 and a.coop.net.lost < 0, "the two players hear each other all the time (%.2f s without a word)" % longest[0])
	process_frame.disconnect(watch)
	# One too many, and a player whose line breaks
	if who == 1:
		var others: Array = [extra(), extra()]
		check(await lines_until(others, func() -> bool: return others.all(func(n: Coop.Net) -> bool: return n.here.size() == 4), 5), "two more players come in")
		var fifth := extra()
		check(await lines_until(others + [fifth], func() -> bool: return fifth.refused != "", 5) and fifth.refused == "full", "a fifth player is told that the room is full")
		var one: Coop.Net = others[0]
		var place := one.me
		one.line.close()
		check(await lines_until(others, func() -> bool: return one.lost >= 0, 5) and await lines_until(others, func() -> bool: return one.lost < 0 and one.is_in(), 5) and one.me == place, "a player whose line broke is back in the same place (%d)" % one.me)
		var old := one.line # and now the room doesn't know yet that the line broke
		one.been = false
		one.here.clear()
		one.dial()
		check(await lines_until(others, func() -> bool: return one.is_in() and one.here.size() == 4, 5) and one.me == place and others[1].here.size() == 4, "also when the room hasn't noticed yet")
		old.close()
		for k in Host.RATE * Wire.SILENT + 20: # far too many messages at once
			others[1].line.say(PackedByteArray([255, 0, 0, 0, 0, 0]))
		check(await lines_until(others, func() -> bool: return others[1].lost >= 0, 5), "a player who floods the room is out")
		for k in 50:
			one.line.say(PackedByteArray([0]))
		check(await lines_until(others, func() -> bool: return one.lost >= 0, 5) and await lines_until(others, func() -> bool: return one.lost < 0 and one.is_in(), 5), "also with nothing but signs of life")
		var host := one.runs_room()
		for k in 300: # each asks for everything that goes on, which is a big message
			one.said.append(["hello", [0, false]])
		one.speak(PackedByteArray())
		await lines_until(others, func() -> bool: return false, 2)
		check(one.runs_room() == host and one.here.get(host) == 1, "and a player who asks 300 times at once doesn't break the host's own line")
		var dead: Coop.Net = others[1] # that friend's game has crashed, and the friend starts the game again and joins at once, while the room still keeps the old place
		check(await lines_until(others, func() -> bool: return others.all(func(n: Coop.Net) -> bool: return n.is_in() and n.here.size() == 4), 5), "the room is full again")
		await lines_until([one], func() -> bool: return false, 1.3)
		var back := extra()
		check(await lines_until([one, back], func() -> bool: return back.is_in() or back.refused != "", 7) and back.is_in(), "a friend whose game crashed in a full room comes in again, and never reads that the room is full %s" % back.refused)
		for n: Coop.Net in [one, back, dead]:
			n.line.close()
	await all_at("too many")
	check(await until(func() -> bool: return a.coop.net.here.size() == 2, 5), "and then there are two again")
	if who == 0: # as if this computer had slept
		for line: Wire.Line in Host.us.lines.values().filter(func(g: Host.Guest) -> bool: return g.me == a.coop.net.secret) + [a.coop.net.line]:
			line.heard -= 12000
			line.looked -= 12000
	await wait(1)
	check(a.coop.net.lost < 0 and a.coop.net.here.values().min() == 1 and a.coop.leads() == (who == 0), "after a sleep of 12 seconds the host still leads")
	# Another version
	if who == 1:
		ProjectSettings.set_setting("application/config/version", "9.9.9")
		a.coop.net.line.close()
		check(await until(func() -> bool: return a.coop == null, 5) and a.hud.told == "THE HOST HAS %s, YOU HAVE %s" % [number, Host.Version.text()], "a player with another version is sent away, and reads both numbers (%s)" % a.hud.told)
		ProjectSettings.set_setting("application/config/version", number.get_slice("+", 0))
	else:
		var text := "A FRIEND HAS 9.9.9, YOU HAVE %s\nEverybody needs the same version" % number
		check(await until(func() -> bool: return a.hud.banner == text or text in a.hud.waiting, 8), "and the host reads both numbers too")
	await all_at("another version")
	if who == 1:
		a.free()
		Coop.Net.join(code)
		a = await new_game(false)
		current_scene = a
	check(await until(func() -> bool: return a.coop.net.is_in() and a.coop.mates.size() == 1 and not a.coop.waiting, 25), "with the same version the player comes in")
	await all_at("the same version")
	# Nonsense
	Engine.print_error_messages = false # the engine says that the nonsense is nonsense, and the log of a good run shows no errors
	if who == 1:
		var bad := extra()
		check(await lines_until([bad], func() -> bool: return bad.is_in(), 5), "one more player comes in")
		await all_at("one more")
		await all_at("listed")
		bad.line.say(PackedByteArray([a.coop.net.me, 0, 4, 0, 0, 0, 250, 0, 0, 0]))
		check(await lines_until([bad], func() -> bool: return bad.lost >= 0, 5), "a player who sends nonsense is out, also with nonsense for one player only")
		check(not await lines_until([bad], func() -> bool: return bad.is_in(), 1), "and stays out")
		a.coop.net.line.close()
		check(await until(func() -> bool: return a.coop.net.lost >= 0, 3) and await until(func() -> bool: return a.coop.net.lost < 0 and a.coop.net.is_in(), 5), "but another player from the same home may come back")
	else:
		await all_at("one more")
		Host.us.out.append("127.0.0.1") # which the room never does alone, because the host's game comes from there too
		await all_at("listed")
	await all_at("nonsense")
	Engine.print_error_messages = true
	check(await until(func() -> bool: return a.coop.net.lost < 0 and a.coop.mates.size() == 1 and a.coop.net.here.values().min() == 1, 5), "and the two are together as before, with the host in the lead")
	# The host leaves, whose gun is in the press, who looks at a gargoyle and has the other player in the air, when both fall
	if who == 0:
		a.go_to_floor(4)
	check(await until(func() -> bool: return a.wave == 4 and a.press_stand() != null, 5), "there's a press")
	a.timer = INF
	await all_at("at the press")
	await wait(0.5)
	var press = a.press_stand().press
	if who == 1:
		put("gargoyle", a.player.position + Vector3(4, 0, 0), 0).watchers[a.coop.net.here.keys().filter(func(id: int) -> bool: return id != a.coop.net.me)[0]] = true
		press.whose = a.coop.net.others()[0]
		press.at = 1.0
		a.player.flight.how = "lifted"
		a.player.flight.by = press.whose
		a.player.last.together = true
		a.player.last.missed[a.coop.net.me] = true
		a.player.last.sunk = 4.0
	await all_at("the gun is in")
	if who == 0:
		var from := Time.get_ticks_msec()
		a.coop.end()
		check(Host.us == null and Coop.Net.us == null and Time.get_ticks_msec() - from < 600, "the host leaves (%d ms)" % (Time.get_ticks_msec() - from))
	else:
		check(await until(func() -> bool: return a.coop == null, 3) and a.hud.told == "THE HOST HAS LEFT", "the other player hears that the host has left, and goes on alone (%s)" % a.hud.told)
		check(press.whose < 0 and press.at < 0 and get_nodes_in_group("enemies").all(func(e) -> bool: return e.kind != "gargoyle" or e.watchers.is_empty()), "the host's gun is gone from the press, and nobody but this player looks at the gargoyle")
		check(a.player.last.sunk == 0, "nobody waits in the cradle for a friend who can't come")
		check(a.player.flight.says() == "" and a.over, "no friend has the player in the air any more, and a player who missed the last window needn't wait for the others")
		var nobody := extra()
		check(await lines_until([nobody], func() -> bool: return nobody.refused != "", Coop.Net.SEARCH + 4) and nobody.refused == "far" and nobody.lost < 0, "and a player who comes now finds no host after %.0f s" % nobody.sought)
	await all_at("the end")

class Afterwards extends Node: # after everything else in a frame
	var what: Callable

	func _init() -> void:
		process_priority = 1000

	func _process(_delta: float) -> void:
		what.call()

# --- The cemetery where friends gather (lobby.gd) ---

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
		for i in 12:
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

# The iron coffin of ONE goes through the parapet and off the tower. TWO sees the gap and the coffin all the way down, and ONE is down until TWO helps.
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
		check(p.suit == null and p.down and p.health == 0 and not a.over and a.is_roof(p.position), "and ONE is down by the stairs, and not dead (%s, %d)" % [p.down, p.health])
	else:
		check(await until(func() -> bool: return hull.call() < INF, 30), "TWO sees the coffin")
		check(await until(func() -> bool: return a.level.has_meta("wrecks") and a.level.get_meta("wrecks").any(func(w: Array) -> bool: return w[0] == "gap"), 40), "the gap in the parapet is there for TWO as well")
		check(await until(func() -> bool: return hull.call() < a.level.position.y - 30, 20), "the coffin falls past the tower for TWO as well (%.0f m)" % hull.call())
		check(await until(func() -> bool: return b.down, 25), "and TWO sees that ONE is down")
	await all_at("after the coffin")

func climb() -> void:
	await in_order([0, 1])
	await enter_room(false)
	var p = a.player
	bad_line = true
	var jumps := []
	watch_zombies(jumps)
	for i in 60 * 100:
		await physics_frame
		p.health = maxi(p.health, 30) # the test isn't about health
		if a.over or a.wave > 2:
			break
		play(a, i)
		if i % 60 == 0 and a.rush.bell and not a.rush.bell.rung and not a.next and a.wave > 0 and a.rush.mood != "": # so the test doesn't take long
			a.rush.bell.struck(a.rush.bell.middle(), Vector3.RIGHT)
	let_go()
	bad_line = false
	check(a.wave == 3, "the players clear and climb two floors together (floor %d, %d alive, %d to come, score %d)" % [a.wave, a.alive, a.to_spawn, a.score])
	check(jumps.size() < 3, "nobody jumps about, also when the line stops for a moment (%d) %s" % [jumps.size(), jumps.slice(0, 8)])
	check(absf(p.position.y - 2 * a.FLOOR_H) < 0.3, "everybody is upstairs (%.1f m)" % p.position.y)
	await same("the third floor")

# Notes who's suddenly somewhere else on the screen: friends, and zombies that hunt friends. A friend or zombie that is behind goes eight times the missing way in a
# second, and up to 14 metres may be missing (`catch_up` in mate.gd). Everybody has moved for as long as the frame before this frame took, and frames are uneven on a busy machine.
const HURRIES := 14.0 * 8
func watch_zombies(jumps: Array) -> void:
	var was := {}
	var took := 0.0
	while is_instance_valid(a) and a.coop and not a.over and a.wave < 3:
		var most := 0.4 + HURRIES * took
		var moved := took
		took = a.get_process_delta_time()
		var places := {}
		for e in a.coop.roll.values():
			if not a.coop.mine(e) and e.health > 0 and e.rising <= 0 and not e.parts:
				places[e.tag] = e.position
		for id: int in a.coop.mates:
			if a.coop.mates[id].visible:
				places[-1 - id] = a.coop.mates[id].position
		for n: int in places:
			if was.has(n) and places[n].distance_to(was[n]) > most:
				jumps.append("%s %.1f m in %d ms" % ["a friend" if n < 0 else a.coop.roll[n].kind, places[n].distance_to(was[n]), moved * 1000])
		was = places
		await process_frame

# Inside a building: what one breaks is broken for the other, and what one throws the other sees.
func walls() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	a.player.god = true
	if who == 0:
		a.go_to_floor(2)
	check(await until(func() -> bool: return a.wave == 2 and a.shell != null, 10), "both are inside")
	a.timer = INF
	await wait(1)
	await all_at("inside")
	var s = a.shell
	var panel: Vector2i = s.covered.keys().filter(func(c: Vector2i) -> bool: return s.plan[c] == ".")[7]
	var door: Vector2i = s.doors.keys()[-1]
	a.player.position = a.stairs_foot() - Vector3.UP * 1.5 + Vector3(0, 0, who)
	if who == 0:
		s.drop(panel, Vector3.DOWN)
		s.break_pane(3, s.panes[3].out)
		s.break_door(door, s.doors[door].along)
		s.open_door(s.doors.keys()[0], -s.doors.values()[0].along, 4.0)
	check(await until(func() -> bool: return panel not in s.covered and s.panes[3].broken and s.doors[door].broken, 5), "a panel, a window and a door are broken for both")
	check(await until(func() -> bool: return s.doors.values()[0].angle < -1.5, 5), "and a door that one opened is open for both, the same way")
	check(s.broken() == [[3], [panel], [door], [], [s.doors.keys()[0]], []], "and nothing else %s" % [s.broken()])
	if who == 0:
		var hole = a.player.kit.Pit.new()
		hole.arena = a
		hole.velocity = Vector3(0, 1, 0)
		a.game.add_child(hole)
		hole.position = a.player.position + Vector3.UP * 1.5
	check(await until(func() -> bool: return get_nodes_in_group("drones").any(func(d) -> bool: return "eaten" in d and d.t > 0), 6), "both see the grave without a bottom")
	await wait(7)
	check(get_nodes_in_group("drones").is_empty(), "and the grave shuts")
	# The next floor's walls belong to that floor.
	if who == 0:
		a.go_to_floor(4)
	check(await until(func() -> bool: return a.wave == 4 and a.goal != null, 10), "both are on a floor with a goal")
	a.timer = INF
	await wait(1)
	check(a.shell.lamps.all(func(l) -> bool: return l.light.light_energy == 0), "in the dark, for both players")
	await all_at("in the dark, both") # or one player has a light on before the other player has looked
	# Two zombies for each player, at the engine that the player starts, and the current from the engine holds the zombies up for both.
	var engine: Vector3 = a.goal.to_global(a.goal.spots[who])
	var beside: Array = a.Floors.WAYS.map(func(w) -> Vector3: return Vector3(w.x, 0, w.y) * 1.9).filter(func(w: Vector3) -> bool: return a.map.get(a.cell_of(engine + w), " ") == "." and a.ray(engine + Vector3.UP * 1.4, engine + w * 1.2 + Vector3.UP * 1.2, a.WORLD).is_empty())
	var stood := {}
	for k in 2:
		var e := put("walker", engine + beside[k % beside.size()] + Vector3(k * 0.4, 0.02, 0), k)
		stood[e.tag] = [e, e.position]
	check(await until(func() -> bool: return a.coop.roll.size() >= 4, 5), "both know all four")
	for e in a.coop.roll.values(): # on each machine, or a walker that hunts the other player is around a corner by then
		e.speed = 0.1
	await all_at("some at each engine")
	for i in a.goal.PULLS: # one pull for each player, and the third together
		a.goal.pull(who)
		await wait(0.1)
	check(await until(func() -> bool: return a.goal.shares[0] >= 1 and a.goal.shares[1] >= 1, 4), "each player starts an engine, and both see both engines start")
	check(await until(func() -> bool: return stood.values().all(func(s: Array) -> bool: return is_instance_valid(s[0]) and s[0].volts != null and not s[0].volts.over), 3), "every zombie that stands near is in the current, whichever player the zombie hunts")
	for one: Array in stood.values():
		one[1] = one[0].position
	await wait(1.2)
	check(stood.values().all(func(s: Array) -> bool: return is_instance_valid(s[0]) and s[0].position.distance_to(s[1]) < 0.5), "and can't move for both %s" % [stood.values().map(func(s: Array) -> float: return snappedf(s[0].position.distance_to(s[1]), 0.01) if is_instance_valid(s[0]) else -1.0)])
	check(stood.values().all(func(s: Array) -> bool: return s[0].volts == null or s[0].volts.mine == a.coop.mine(s[0])), "each player's current only holds up the zombies that hunt that player")
	for one: Array in stood.values(): # a friend's as well
		one[0].hurt(9999)
	check(await until(func() -> bool: return stood.values().all(func(s: Array) -> bool: return not is_instance_valid(s[0]) or s[0].health <= 0), 3), "and a zombie killed in the current is dead for both")
	for i in a.goal.PULLS / 2:
		a.goal.pull(2)
		await wait(0.1)
	check(await until(func() -> bool: return a.goal == null or a.goal.done, 8), "and when the goal is done, the goal is done for both")
	await wait(2)
	check(a.shell.lamps.filter(func(l) -> bool: return l.light.light_energy > 0).size() > a.shell.lamps.size() / 2, "and there's light")
	check(await until(func() -> bool: return a.coop.roll.values().all(func(e) -> bool: return e.volts == null) and a.shock.held.is_empty() and not a.shock.visible, 12), "and the current lets go of the zombies")
	await wait(2)

	await breaks_upstairs()
	await rig_blows()

# Each player shuts a valve, and the derrick falls for both.
func rig_blows() -> void:
	if who == 0:
		a.go_to_floor(11)
	check(await until(func() -> bool: return a.wave == 11 and a.goal != null and a.goal.valves != null, 10), "both are on a rig with a derrick")
	a.timer = INF
	a.to_spawn = 0
	await wait(1)
	await all_at("on the rig")
	a.player.position = a.stairs_foot() - Vector3.UP * 1.5 + Vector3(0, 0, who)
	for k in a.goal.Valves.NOTCHES:
		a.goal.pull(who)
		await wait(0.1)
	check(await until(func() -> bool: return a.goal.shares[0] >= 1 and a.goal.shares[1] >= 1, 5), "each player shuts a valve, and both see both valves shut")
	for k in a.goal.Valves.NOTCHES if who == 1 else 0:
		a.goal.pull(2)
		await wait(0.1)
	check(await until(func() -> bool: return a.goal.valves.shut() == 3 and a.rig.derrick.pressure > 0.8, 6), "the third valve is shut, and the pressure climbs for both")
	check(await until(func() -> bool: return a.goal.done and a.rig.derrick.t >= 0, 14), "the derrick blows for both")
	check(await until(func() -> bool: return a.rig.derrick.is_down(), 14), "and falls off the tower for both")
	for k in 60:
		if a.next:
			break
		if who == 0:
			a.slay_all()
		await wait(0.5)
	check(a.next != null and a.level.get_meta("wrecks", []).size() > 0, "and then the next floor comes for both, with a gap in the parapet for both (%d)" % a.level.get_meta("wrecks", []).size())
	await all_at("the rig is gone")

# The tower next door falls for both, both see the same bridge, each player bursts a pipe, and the bridge falls for both.
func bridges() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	a.player.god = true
	var n: int = a.Goals.Bridge.floor_of(a.tower_seed)
	if who == 0:
		a.go_to_floor(n)
	check(await until(func() -> bool: return a.wave == n and a.goal != null and a.goal.bridge != null, 10), "both are on the floor with the bridge")
	var b = a.goal.bridge
	a.timer = INF
	await wait(1)
	a.player.position = b.middle() - b.out * 7 + b.across * who + Vector3.UP * 0.05
	await all_at("before the fall")
	if who == 0:
		b.begins()
	check(await until(func() -> bool: return b.t > 0, 3), "the first crack, for both")
	FileAccess.open(notes + "/%d.t" % who, FileAccess.WRITE).store_string("%f" % (Time.get_unix_time_from_system() - b.t))
	check(await until(func() -> bool: return b.is_open(), 14), "and the tower lies against the floor for both")
	var from_friend := float(FileAccess.get_file_as_string(notes + "/%d.t" % (1 - who)))
	check(absf(from_friend - float(FileAccess.get_file_as_string(notes + "/%d.t" % who))) < 0.7, "at the same moment")
	if who == 0:
		a.timer = 0.5
	check(await until(func() -> bool: return a.coop.roll.size() >= 5, 14), "enemies come over the bridge for both (%d)" % a.coop.roll.size())
	a.timer = INF
	await wait(1.5)
	var tags: Array = a.coop.roll.keys()
	tags.sort()
	check(await agree("on the bridge", tags), "and both know the same enemies")
	b.strain(who, 0.7, b.look.pipe_at(who))
	b.strain(who, 0.7, b.look.pipe_at(who))
	check(await until(func() -> bool: return b.pipes() == 2 and not b.look.pipes[1 - who].flame.visible, 5), "each player bursts a pipe, and both see both")
	check(b.flees < 0, "two pipes are not enough")
	if who == 1:
		b.strain(2, 0.6, b.look.pipe_at(2))
		b.strain(2, 0.6, b.look.pipe_at(2))
	check(await until(func() -> bool: return b.flees >= 0, 5), "the third pipe, and the bridge gives for both")
	check(await until(func() -> bool: return b.torn >= 0 and a.goal.done, 12), "and tears off for both")
	for k in 80:
		if a.next:
			break
		if who == 0:
			a.slay_all()
		await wait(0.5)
	check(a.next != null and b.torn > 4, "and then the next floor comes for both")
	await all_at("the bridge is gone")

# The next floor breaks from the stairs, for both, and stays broken when both arrive.
func breaks_upstairs() -> void:
	if who == 0:
		a.go_to_floor(3)
	check(await until(func() -> bool: return a.wave == 3, 10), "both are on floor 3")
	a.timer = INF
	a.to_spawn = 0
	await wait(1)
	if who == 0:
		a.slay_all()
		await wait(0.3)
		a.floor_cleared()
	check(await until(func() -> bool: return a.next and a.is_up() and a.next.has_meta("dressed"), 15), "the next floor hangs over both")
	await all_at("under the next floor")
	var up: Dictionary = a.upper
	break_upstairs(who)
	check(await until(func() -> bool: return up.shell.broken()[0].size() >= 2 and up.shell.broken()[2].size() >= 2 and up.holes.gone.size() >= 2, 6), "what each player breaks up there breaks for both %s" % [up.shell.broken()])
	await wait(0.6)
	var y: float = a.next.global_position.y
	await compares("upstairs", broken_upstairs())
	await all_at("broken upstairs")
	a.player.position = a.by_stairs(who * 0.8, 1.7) + Vector3.UP * (y + 0.1)
	check(await until(func() -> bool: return a.wave == 4, 20), "both arrive")
	a.timer = INF
	await wait(0.6)
	check(a.holes == up.holes and a.holes.gone.size() >= 2, "and the holes are still there")
	await compares("arrived", broken_on(a.holes, a.map, a.shell))
	await all_at("arrived upstairs")

# Both have written down the same.
func compares(at: String, mine: Array) -> void:
	FileAccess.open(notes + "/%d.saw %s" % [who, at], FileAccess.WRITE).store_string(str(mine))
	await all_at("saw " + at)
	var other := FileAccess.get_file_as_string(notes + "/%d.saw %s" % [1 - who, at])
	check(other == str(mine), "%s: both see the same%s" % [at, "" if other == str(mine) else "\n     %s\n     %s" % [str(mine).left(400), other.left(400)]])

# A friend with a phone is the tower, in the game of ONE: what the tower does happens to both players.
func haunted() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	a.player.god = true
	if who == 0:
		a.go_to_floor(2)
	check(await until(func() -> bool: return a.wave == 2 and a.shell != null, 10), "both are inside")
	a.timer = INF
	await wait(1)
	await all_at("inside")
	for e in get_nodes_in_group("enemies"):
		if who == 0:
			a.slay(e)
	await wait(1)
	if who == 1: # with TWO's own code on the stone, that nobody has scanned
		a.Haunt.invite(a)
	await all_at("invited")
	if who == 0:
		a.to_spawn = 6
		a.Haunt.of(a).comes(1)
	check(await until(func() -> bool: return a.haunt != null and a.haunt.here and a.haunt.called() == a.Haunt.NAMES[1], 12), "both know who the tower is")
	var h = a.haunt
	var s = a.shell
	check(a.Haunt.Phone.us == null, "and nobody else can be the tower now")
	h.look_about()
	a.player.position = a.stairs_foot() - Vector3.UP * 1.5 + Vector3(0, 0, who)
	var door: Vector2i = s.doors.keys()[0]
	if who == 0:
		s.open_door(door, s.doors[door].along, 4.0)
	await wait(1)
	check(not s.doors[door].shut, "a door is open for both")
	if who == 0:
		h.blood = 5.0
		h.ask("door", s.doors[door].node.global_position, Vector3.ZERO, door)
		h.ask("lamp", h.lamps[2].at, Vector3.ZERO, Vector2i(2, 0))
	check(await until(func() -> bool: return h.touches.size() == 2 and h.touches.all(func(t) -> bool: return t.hand and t.hand.visible), 12), "a hand comes for a door and one for a lamp, for both")
	check(await until(func() -> bool: return s.doors[door].shut and h.lamps[2].dark, 12), "the door is shut and the lamp is out, for both")
	await all_at("dark")
	if who == 1: # TWO shoots the tower's hand, and the hand lets go for both
		for t in h.touches:
			if t.what == "lamp":
				h.struck(t.hand, t.hand.middle())
	check(await until(func() -> bool: return not h.lamps[2].dark and h.lamps[2].light.light_energy > 1, 12), "one player shoots the tower's hand, and there's light for both")
	if who == 0:
		check(h.blind > 0 or await until(func() -> bool: return h.blind > 0, 2), "and the tower is blind")
	await all_at("shot")
	# A zombie climbs out, once
	h.blind = 0.0
	var free: Array = a.map.keys().filter(func(k: Vector2i) -> bool: return range(3).all(func(i: int) -> bool: return a.map.get(k + Vector2i(i, 0), " ") == "." and k + Vector2i(i, 0) in s.covered))
	var at: Vector3 = a.cell_center(free[9].x, free[9].y) + Vector3.UP * a.floor_y(2)
	if who == 0:
		h.blood = 5.0
		h.ask("rise", at, at + Vector3(4, 0, 0))
	check(await until(func() -> bool: return a.coop.roll.size() == 1, 12), "one climbs out, for both")
	await wait(3)
	var e = a.coop.roll.values()[0]
	check(a.coop.roll.size() == 1 and e.position.distance_to(at + Vector3(4, 0, 0)) < 6, "not two, and there")
	await all_at("out")
	# A zombie on strings, whichever player the zombie hunts
	var to: Vector3 = e.position + (at - e.position).normalized() * 3
	var was: float = e.position.distance_to(at)
	for i in 14:
		if who == 0:
			h.blood = 5.0
			h.pull(e, at)
		await wait(0.25)
	check(h.touches.any(func(t) -> bool: return t.what == "hold" and t.get("lines") != null), "both see the zombie on strings")
	check(e.position.distance_to(at) < maxf(was - 1.0, 1.5), "and the zombie goes where the tower pulls the zombie (%.1f m from there, was %.1f)" % [e.position.distance_to(at), was])
	# The ceiling and the sky
	var over: Vector3 = a.cell_center(free[30].x, free[30].y) + Vector3.UP * a.floor_y(2)
	if who == 0:
		h.blood = 5.0
		h.ask("roof", over)
	check(await until(func() -> bool: return a.cell_of(over) not in s.covered, 12), "a piece of the ceiling comes down for both")
	if who == 0:
		h.blood = 5.0
		h.ask("sky", over)
	check(await until(func() -> bool: return h.touches.any(func(t) -> bool: return t.what == "sky" and t.step == 1), 12), "and lightning strikes through the hole, for both")
	await all_at("struck")
	# A player feeds the tower with blood
	if who == 0:
		h.blood = 0.0
	await all_at("hungry")
	if who == 1:
		a.player.god = false
		a.player.health = 100
		a.player.safe = -1
		a.player.hurt(40, a.player.position + Vector3.LEFT)
	if who == 0:
		check(await until(func() -> bool: return h.blood > 2.0, 1.5), "the tower feeds on both players (%.1f)" % h.blood)
	else:
		await wait(1.5)
	await all_at("fed")
	if who == 0:
		h.leaves()
	check(await until(func() -> bool: return not h.here, 12), "the tower is gone for both")
	await wait(1)
	check(h.get_children().filter(func(n) -> bool: return n.name != "prints").is_empty() and s.lamps.all(func(l) -> bool: return not l.get("gripped", false)), "and everything is the same as before")
	await wait(1)
	# Both players have a friend with a phone, at the same moment
	await all_at("two towers")
	a.Haunt.Phone.us = a.Haunt.Phone.new()
	a.Haunt.Phone.us.held = true
	h.comes(who + 3)
	var first: int = a.coop.net.here.keys().min() if a.coop.net.here is Dictionary else a.coop.net.here.min()
	first = mini(first, a.coop.net.me)
	check(await until(func() -> bool: return h.here and (h.leads() if first == a.coop.net.me else h.whose == first), 12), "two at once: the player who was here first keeps the phone")
	await wait(2)
	check((a.Haunt.Phone.us != null) == (first == a.coop.net.me) and h.name_now == (who if first == a.coop.net.me else 1 - who) + 3, "and the other phone is sent away")
	await all_at("one tower")
	a.Haunt.Phone.us = null
# Zombies thrown off the edge (debt.gd): both players know who's on the way back up and what's missing, both see one zombie let go, and when the zombies arrive
# each zombie hunts the player who threw that zombie.
func owed() -> void:
	await in_order([0, 1])
	await enter_room()
	a.timer = INF
	a.player.god = true
	var n := 6
	while a.Floors.shell(a.tower_seed, n) != "open" or a.Goals.of(a.tower_seed, n) or n % 5 == 0 or a.Floors.plan_of(a.tower_seed, n) == "crane":
		n += 1
	if who == 0:
		a.go_to_floor(n)
	check(await until(func() -> bool: return a.wave == n, 10), "both are on a floor in the open")
	a.timer = INF
	await wait(0.5)
	a.to_spawn = 1 # or the floor would be done when the first zombie falls
	var d = a.debt
	var edge := an_edge(a)
	a.player.position = edge[0] - edge[1] * 4 + edge[1].cross(Vector3.UP) * (who * 2.0 - 1)
	await wait(0.5)
	await all_at("there")
	# Four zombies go over: three that ONE threw, one that TWO threw. One more zombie doesn't survive the fall.
	for k in 4:
		if who == (1 if k == 3 else 0):
			var e := put("walker", edge[0] - edge[1] * (6 + k), who)
			var ours: int = who
			await until(func() -> bool: return a.coop.roll.values().filter(func(o) -> bool: return o.whose == ours).size() > 0, 3)
			e = a.coop.roll.values().filter(func(o) -> bool: return o.whose == ours)[0]
			if k < 2:
				e.sever([8, 10][k], Vector3.UP)
				e.lose([8, 10][k])
			await wait(0.4)
			e.position = edge[0] + edge[1] * 4 + Vector3.DOWN * 5.5
			e.rising = 0
			e.set_meta("lives", true)
		check(await until(func() -> bool: return d.climbing.size() + d.lying.size() == k + 1, 6), "both know that a zombie went over (%d)" % (k + 1))
		await all_at("over %d" % k)
	for r in d.lying.duplicate(): # whether one lives is chance, but the same chance for both
		r.lives = true
		d.lying.erase(r)
		d.note(r)
	var list: Array = d.climbing.map(func(r: Dictionary) -> Array: return [r.tag, r.gone, r.by, r.stuck, r.lives])
	list.sort()
	check(await agree("who", list), "both have the same list %s" % [list])
	check(list.map(func(l: Array) -> int: return l[2]).count(0) == 3 and list.any(func(l: Array) -> bool: return l[1] == 1 << 8), "with who threw each zombie, and what's missing")
	await until(func() -> bool: return get_nodes_in_group("bodies").all(func(e) -> bool: return e.position.y > a.floor_y(n) - 3), 20) # or the falling bodies would take some climbing zombies along
	await all_at("all down")
	# ONE looks down, and shoots a climbing zombie.
	if who == 0:
		a.player.position = edge[0]
		look_along(a.player, edge[1], 1.3)
		check(await until(func() -> bool: return a.player.ledge.over == 1, 10), "leans out")
		await wait(0.5)
		var one: Dictionary = d.climbing.filter(func(r: Dictionary) -> bool: return r.by == 1)[0]
		one.from_friend = true # and no other zombie falls along
		d.let_go(one, edge[1] * 2)
	check(await until(func() -> bool: return d.climbing.size() < 4, 20), "a climbing zombie lets go, for both")
	check(await until(func() -> bool: return d.homes.has(0) and absf(d.homes[0].at.distance_to(edge[0])) < 9, 3), "and both know where on the wall the zombies are")
	await until(func() -> bool: return d.climbing.all(func(r: Dictionary) -> bool: return r.state != "falls"), 12)
	await all_at("shot")
	list = d.climbing.map(func(r: Dictionary) -> int: return r.tag)
	list.sort()
	check(await agree("left", list) and list, "both have the same zombies left (%d)" % list.size())
	a.player.position = edge[0] - edge[1] * 5
	a.player.camera.rotation.x = 0
	var sorted: Array = d.climbing.duplicate()
	sorted.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.tag < y.tag)
	for r: Dictionary in sorted: # so there's one zombie for each player
		r.by = 0 if r != sorted[0] else 1
		r.wave = n - 2
	d.first = n - 2
	d.forecast()
	await all_at("due")
	var many_left: int = d.climbing.size()
	a.to_spawn = 0
	check(await until(func() -> bool: return d.phase == "hush" and d.still > 0.5, 12), "the floor goes quiet for both")
	check(await until(func() -> bool: return a.coop.roll.values().filter(func(e) -> bool: return e.came_back).size() == many_left, 16), "and the zombies come over the edge for both")
	var back: Array = a.coop.roll.values().filter(func(e) -> bool: return e.came_back)
	check(back.filter(func(e) -> bool: return e.whose == 1).size() == 1 and back.map(func(e) -> int: return a.coop.gone_of(e)).count(1 << 8) == 1, "one zombie after TWO, the rest after ONE")
	await wait(5)
	await same("the zombies are back")
	check(d.climbing.is_empty() and a.to_spawn == 0 and d.phase == "", "and nobody is left on the wall")
	# TWO leans out when the next zombies come, so the zombies come up right there, for ONE as well.
	for e in a.coop.roll.values():
		e.speed = 0.0
	if who == 1:
		a.player.position = edge[0]
		look_along(a.player, edge[1], 1.3)
		check(await until(func() -> bool: return a.player.ledge.over == 1, 10), "leans out, too")
	await all_at("out there")
	for k in 3:
		d.note({tag = 900 + k, kind = "walker", look = k, gone = 0, holes = {}, by = 1, wave = n - 2, lives = true, burnt = false, stuck = "", held = false}, true)
	check(await until(func() -> bool: return d.phase == "over", 25), "the floor goes quiet again")
	if who == 1:
		check(await until(func() -> bool: return a.player.ledge.over < 0.3, 4), "and a face throws you back in")
	check(await until(func() -> bool: return a.coop.roll.values().filter(func(e) -> bool: return e.came_back).size() == many_left + 3, 10), "the zombies are all there")
	var stood: Vector3 = edge[0]
	var beside: Array = a.coop.roll.values().filter(func(e) -> bool: return e.came_back and Vector2(e.position.x - stood.x, e.position.z - stood.z).length() < 6)
	check(beside.size() >= 2, "right beside TWO, as many as there's room for (%d)" % beside.size())
	await wait(4)
	await same("all the zombies")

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

# The floor that hangs from a crane leans the same way for everybody, and drops for everybody.
func hoisted() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	a.player.god = true
	if who == 0:
		a.go_to_floor(7)
	check(await until(func() -> bool: return a.wave == 7 and a.crane != null, 10), "both are on the floor with the crane")
	a.timer = INF
	a.to_spawn = 0
	var c = a.crane
	var mid: Vector3 = c.middle + a.level.position
	check(await until(func() -> bool: return "corner_tally" in a.Sfx.all, 30), "the shared payout sound is ready")
	await all_at("the crane")
	c.mood = "goes"
	c.t = 9.4
	check(await until(func() -> bool: return c.mood == "hangs", 5), "and the floor is out there")
	var mine: Dictionary = c.chains.filter(func(x: Dictionary) -> bool: return x.yours)[0]
	var k: int = c.chains.find(mine)
	a.player.position = mid + mine.way.cross(Vector3.UP) * (who * 4 - 2)
	if who == 0:
		for n in 10:
			var e := put(["walker", "runner"][n % 2], mid + mine.way * (6 + n / 5 * 2) + mine.way.cross(Vector3.UP) * (n % 5 * 2 - 4), n % 2, 0.0)
	await wait(4)
	await all_at("the floor leans")
	var cash: int = a.cash
	leans("the floor leans")
	if who == 0:
		var other := friend_leaning(await noted(1, "lean the floor leans"))
		check(a.lean.far > 3 and a.lean.tip.distance_to(other) < 0.03, "the floor leans the same way for both (%.1f degrees, and %.1f apart)" % [a.lean.far, rad_to_deg(a.lean.tip.distance_to(other))])
	if who == 1: # the player who doesn't lead shoots the chain
		for shot in 8:
			if mine.state == "holds":
				c.strain(k, 0.25, a.level.position + mine.at)
				await wait(0.15)
	check(await until(func() -> bool: return mine.state == "gone", 5), "TWO shoots a chain, and the chain goes for both")
	await wait(1.5)
	leans("the floor drops")
	if who == 0:
		var other := friend_leaning(await noted(1, "lean the floor drops"))
		check(a.lean.far > 18 and a.lean.tip.distance_to(other) < 0.12, "the corner drops for both at once (%.0f degrees, and %.1f apart)" % [a.lean.far, rad_to_deg(a.lean.tip.distance_to(other))])
	check(await until(func() -> bool: return c.gone_down >= 4 and c.falling.get("t", 9.0) >= c.falling.get("ends", 0.0) + 2.2, 12), "%d go down, and both of you see that" % c.gone_down)
	check("corner_tally" in a.heard and a.heard.get("shackle_burst", INF) < a.heard.corner_tally, "both players hear the corner break before the payout")
	var paid: int = a.cash - cash + a.player.edge.owed # a zombie may be hanging out there
	FileAccess.open(notes + "/%d.fell" % who, FileAccess.WRITE).store_string("%d %d" % [c.gone_down, paid])
	await all_at("the zombies fell")
	var fell := range(2).map(func(i: int) -> String: return FileAccess.get_file_as_string(notes + "/%d.fell" % i))
	check(fell[0].get_slice(" ", 0) == fell[1].get_slice(" ", 0) and paid >= c.gone_down * 65, "and both are paid for all the zombies, whichever player shot the chain and whichever player the zombies hunted (%s)" % [fell])
	check(await until(func() -> bool: return c.falling.is_empty(), 15), "and the winch brings the floor up again")
	check(a.coop.roll.size() < 7, "the zombies that stood there are gone (%d of 10 left)" % a.coop.roll.size())
	await same("after the drop")
	check(c.rails.any(func(r: Dictionary) -> bool: return r.gone), "through a railing, broken for both")
	if who == 0:
		a.timer = 0
		a.slay_all()
	check(await until(func() -> bool: return c.mood in ["comes", "lands", "down"], 8), "when all the zombies are dead the crane brings the floor back for both")
	check(await until(func() -> bool: return a.next != null and c.mood == "down", 26), "and the next floor comes for both")
	check(a.mast.winch != null and a.mast.winch.is_clear(), "with the chains out of the way for both")
	await wait(2)

# The next floor comes down on both players (slab.gd): ONE stands in the light, and TWO, who shot the locks, doesn't.
func crushed() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	var n: int = a.Floors.slab_floor(a.tower_seed)
	if who == 0:
		a.go_to_floor(n)
	check(await until(func() -> bool: return a.wave == n and a.slab != null and not a.slab.tasks, 20), "both are under the slab")
	a.timer = INF
	a.to_spawn = 5
	var s = a.slab
	s.cheat(0)
	var light := Vector3(s.well.get_center().x, a.floor_y(n) + 0.05, s.well.get_center().y)
	await all_at("the slab hangs")
	if who == 1: # the player who doesn't lead shoots
		for k in 2:
			for shot in 4:
				a.wears_down(s.chains[k].body, s.chains[k].body.global_position, 200)
				await wait(0.15)
	check(await until(func() -> bool: return s.gone == [0, 1], 6), "TWO shoots two locks, and the locks are gone for both (%s)" % [s.gone])
	var free: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "." and not s.in_light(a.cell_center(c.x, c.y), 2.0) and s.in_light(a.cell_center(c.x, c.y), 9.0))
	if who == 0:
		for k in 6:
			put(["walker", "runner"][k % 2], a.cell_center(free[k * 5].x, free[k * 5].y) + Vector3.UP * a.floor_y(n), k % 2)
		put("walker", light + Vector3(0, 0, 3), 0)
		for e in get_nodes_in_group("enemies"): # or the enemies walk into the light
			e.speed = 0.0
	a.player.position = light if who == 0 else a.cell_center(free[-1].x, free[-1].y) + Vector3.UP * (a.floor_y(n) + 0.05)
	a.player.velocity = Vector3.ZERO
	await wait(1.0)
	for e in get_nodes_in_group("enemies"):
		e.speed = 0.0
	await all_at("the enemies stand there")
	a.player.god = false
	a.player.health = a.player.max_health
	var cash: int = a.cash
	if who == 1:
		for shot in 4:
			a.wears_down(s.chains[2].body, s.chains[2].body.global_position, 200)
			await wait(0.1)
	check(await until(func() -> bool: return s.mood == "falls", 4), "the third lock goes for both")
	check(await until(func() -> bool: return s.is_down(), 6), "and the slab comes down for both")
	a.player.god = true
	await wait(1.2)
	check(a.player.down == (who == 1) and not a.over, "ONE stands in the hole, and TWO is down")
	check(who == 0 or absf(a.player.position.y - a.floor_y(n + 1)) < 0.6 and not s.in_light(a.player.position), "TWO lies on top, beside the hole")
	check(await until(func() -> bool: return a.coop.roll.size() == 1, 5), "six enemies are crushed for both, and one enemy lives (%d)" % a.coop.roll.size())
	check(a.cash - cash >= 6 * 20, "and both are paid ($%d)" % (a.cash - cash))
	await same("after the blow")
	if who == 0:
		a.timer = 0.0
		a.slay_all()
	check(await until(func() -> bool: return a.next != null and not a.yard.coffins.is_empty() and not a.player.down, 8), "the floor is cleared for both, with coffins in the hole, and TWO is up again")
	await all_at("the way is open")
	a.player.position = Vector3(light.x + who * 1.5 - 0.7, a.floor_y(n + 1) + 0.1, light.z - 8.0)
	check(await until(func() -> bool: return a.wave == n + 1 and a.slab == null, 12), "and the next floor begins for both")
	await wait(2.5)
	check(get_nodes_in_group("under_floor").is_empty(), "the hole is closed")

# A friend comes while a lock is gone, and when the slab lies there.
func crushed2() -> void:
	await friends_join([
		["a lock is gone", under_slab(), func() -> void:
			a.slab.cheat(1)
			await wait(0.5)],
		["the slab lies there", under_slab(), func() -> void:
			a.slab.cheat(0)
			var e = put("walker", Vector3(a.slab.well.get_center().x, a.floor_y(a.wave), a.slab.well.get_center().y + 2), 0, 0.0)
			a.slab.cheat(3)
			await until(func() -> bool: return a.slab.is_down(), 8)
			await wait(2)]])

# A friend comes while the slab is still on the way, and in the middle of the fall.
func crushed3() -> void:
	await friends_join([
		["the slab arrives", under_slab(), func() -> void:
			while a.slab.tasks:
				await physics_frame
			var waits := func() -> void:
				while a.slab and a.coop.mates.is_empty():
					a.slab.t = 2.0
					await physics_frame
			waits.call()],
		["the slab falls", under_slab(), func() -> void:
			a.slab.cheat(0)
			for i in 3:
				put("walker", Vector3(a.slab.well.get_center().x + 6, a.floor_y(a.wave), a.slab.well.get_center().y - 2 + i * 2), 0, 0.0)
			a.player.position = a.slab.safe_place()
			a.slab.cheat(3)
			var waits := func() -> void:
				while a.slab and a.coop.mates.is_empty():
					a.slab.t = minf(a.slab.t, 0.6)
					await physics_frame
			waits.call()]])

# Nobody gets into the light: all players go down together, and the slab stays behind. The next time ONE leaves in the middle of the fall, and TWO finishes the floor alone.
func crushed4() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	var n := under_slab()
	if who == 0:
		a.go_to_floor(n)
	check(await until(func() -> bool: return a.wave == n and a.slab != null and not a.slab.tasks, 20), "both are under the slab")
	a.timer = INF
	a.slab.cheat(0)
	var light: Vector3 = a.slab.safe_place()
	var free: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "." and not a.slab.in_light(a.cell_center(c.x, c.y), 2.0) and a.slab.in_light(a.cell_center(c.x, c.y), 9.0))
	if who == 0:
		for k in 4:
			put("walker", a.cell_center(free[k * 5].x, free[k * 5].y) + Vector3.UP * a.floor_y(n), k % 2, 0.0)
	await wait(1.0)
	await all_at("the slab hangs")
	a.player.god = true
	a.player.position = light + Vector3(who - 0.5, 0, 0)
	if who == 0:
		a.slab.cheat(3)
	check(await until(func() -> bool: return a.slab.is_falling(), 4), "the slab falls for both")
	if who == 0: # the player who leads is gone
		await wait(1.0)
		a.free()
		a = null
		Coop.Net.leave()
		return
	check(await until(func() -> bool: return a.coop == null, 30), "ONE has left")
	check(await until(func() -> bool: return a.slab and a.slab.is_down(), 6) and not a.over, "TWO stands in the hole, alone")
	a.timer = 0.0
	check(await until(func() -> bool: return a.next != null, 25), "the floor is cleared for the player who is left (%d alive, %d there, doomed %d, unsure %d)" % [a.alive, get_node_count_in_group("enemies"), a.slab.doomed.size(), a.slab.unsure.size()])
	await wait(1.0)
	a.player.position = Vector3(light.x, a.floor_y(n + 1) + 0.1, light.z - 8.0)
	check(await until(func() -> bool: return a.wave == n + 1 and a.slab == null, 12), "and the next floor begins")
	check(a.alive == get_node_count_in_group("enemies"), "with the right number of enemies (%d and %d)" % [a.alive, get_node_count_in_group("enemies")])

# Nobody gets into the light: all players go down, and all fall together or lose together. No slab stays behind.
func crushed5() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	var n := under_slab()
	if who == 0:
		a.go_to_floor(n)
	check(await until(func() -> bool: return a.wave == n and a.slab != null and not a.slab.tasks, 20), "both are under the slab")
	a.timer = INF
	a.slab.cheat(0)
	await all_at("the slab hangs")
	var far: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "." and not a.slab.in_light(a.cell_center(c.x, c.y), 5.0))
	a.player.position = a.cell_center(far[who * 9].x, far[who * 9].y) + Vector3.UP * (a.floor_y(n) + 0.05)
	a.player.god = false
	a.player.health = 100
	if who == 0:
		put("walker", light_there() + Vector3(0, -1.2, 2), 0, 0.0)
		a.slab.cheat(3)
	check(await until(func() -> bool: return a.player.down or a.over, 9), "the slab crushes both")
	check(await until(func() -> bool: return a.over or a.wave < n and a.player.last.how == "", 60), "and the climb is over, or goes on one floor further down (floor %d, over %s, last %s)" % [a.wave, a.over, a.player.last.how])
	check(Engine.time_scale == 1.0 and AudioServer.playback_speed_scale == 1.0 and (a.over or a.slab == null), "and no slab is left")

func light_there() -> Vector3:
	return a.slab.safe_place()

func leans(at: String) -> void:
	var f := FileAccess.open(notes + "/%d.lean %s" % [who, at], FileAccess.WRITE)
	f.store_string(var_to_str({tip = a.lean.tip}))
	f.close()

func friend_leaning(of: Dictionary) -> Vector3:
	return of.get("tip", Vector3.INF)

func let_go() -> void:
	for key: String in ["shoot", "forward"]:
		Input.action_release(key)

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

# A fight leaves hardly any zombies, and then there's nothing to compare: waits for more zombies, and hurts the zombies.
func more_come() -> void:
	check(await until(func() -> bool: return a.coop.roll.size() >= 6, 16), "more zombies come for everybody (%d)" % a.coop.roll.size())
	await havoc(0.4)

func fight() -> void:
	await in_order([1, 2, 0]) # TWO is here first, and leads
	await enter_room()
	a.to_spawn = 120 if a.coop.leads() else a.to_spawn
	if a.coop.leads():
		a.coop.net.tell("wave", [a.wave, 120])
	check(a.coop.leads() == (who == 1), "the player who was here first leads")
	a.rush.elsewhere() # one after another: between two tides nobody comes
	var alive := func() -> void:
		while a and a.coop and not a.next:
			if a.coop.leads() and a.timer < 1:
				a.timer = minf(a.timer, 0.25)
			await wait(0.1)
	alive.call()
	await wait(4)
	for k in 3:
		await havoc(4)
		await more_come()
		await same("fight %d" % (k + 1))
	if who == 1: # the player who leads (and is number 0) just goes away, in the middle of the fight
		a.free()
		a = null
		Coop.Net.leave()
		FileAccess.open(notes + "/1.gone", FileAccess.WRITE).close()
		await wait(12)
		return
	await until(func() -> bool: return FileAccess.file_exists(notes + "/1.gone"), 20)
	await wait(1)
	check(a.coop.net.here.size() == many - 1 and a.coop.leads() == (who == 2), "the next one leads")
	check(a.coop.roll.values().all(func(e) -> bool: return e.whose != 0), "nobody hunts a player who's gone")
	await havoc(3)
	await more_come()
	await same("without the player who left", 1)
	for i in 400: # and the floor can still be finished
		if a.next:
			break
		a.to_spawn = 0
		for e in get_nodes_in_group("enemies"):
			if randf() < 0.3:
				e.hurt(500)
		await wait(0.05)
	check(a.next != null, "and the floor still ends")
	await same("cleared", 1)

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

# Each player runs into a zombie that hunts the other player (bulk.gd), and the zombie is down for both.
func runs_into_one() -> void:
	var p = a.player
	var open := func(c: Vector2i) -> bool: return range(5).all(func(k: int) -> bool: return a.map.get(c - Vector2i(0, k), " ") == "." and not a.Floors.near_stairs(c - Vector2i(0, k)))
	var from: Array = a.map.keys().filter(open)
	from.sort_custom(func(b: Vector2i, c: Vector2i) -> bool: return b.x < c.x)
	var c: Vector2i = from[0] if who == 0 else from[-1]
	await all_at("one in each way")
	var one := put("walker", a.cell_center(c.x, c.y - 2) + Vector3.UP * a.floor_y(a.wave), 1 - who, 0.0)
	await wait(0.2)
	p.god = false # or the player would never be out of breath
	p.velocity = Vector3.ZERO
	p.position = one.position + Vector3(0, 0.05, 2.6)
	p.rotation.y = 0
	p.stamina = 1.0
	Input.action_press("forward")
	Input.action_press("sprint")
	var down := await until(func() -> bool: return not one.parts.is_empty(), 3)
	Input.action_release("forward")
	Input.action_release("sprint")
	p.god = true
	check(down and p.stamina < 0.95, "run into a zombie that hunts your friend, and the zombie goes down (%.2f breath left)" % p.stamina)
	await all_at("both are down")
	await wait(3)
	await same("and get up again")
	one.hurt(9999)
	await until(func() -> bool: return a.coop.roll.is_empty(), 6)
	await all_at("and gone")

# The enemies that are more than a pose.
func kinds() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	p.position = Vector3(10 + who * 14, 0, 16)
	await until(func() -> bool: return "tread" in a.Sfx.all, 30) # on a busy machine that takes longer than all of this
	await all_at("begin")
	if who == 0:
		for k in 6:
			put("walker", Vector3(8 + k * 3, 0, 8), k % 2)
		put("brute", Vector3(12, 0, 6), 1)
		put("boss", Vector3(20, 0, 6), 0).charge = 9e9 # the ram doesn't run off
	await wait(2)
	check(a.coop.roll.size() == 8, "everybody has the enemies (%d)" % a.coop.roll.size())
	await same("big enemies")
	check(await until(func() -> bool: return "tread" in a.heard, 3), "both players hear the ram put a foot down")
	await all_at("heard the ram")
	var made: Array = a.Sfx.all.tread
	if of_kind("boss").any(a.coop.mine): # the player that the ram is after has only just come, and that player's machine is still making the sounds
		a.Sfx.all.erase("tread")
	else:
		a.heard.erase("tread")
		check(await until(func() -> bool: return "tread" in a.heard, 3), "also while the player that the ram is after has no sounds yet")
	await all_at("heard the ram without sounds")
	a.Sfx.all.tread = made
	for e in of_kind("boss"):
		e.max_health = 100000
		e.health = 100000
		e.told = 100000
	await all_at("one big boss")
	for i in 60: # both at once, never in step with the messages
		for e in of_kind("boss"):
			e.hurt(25)
		await wait(randf_range(0.02, 0.07))
	await all_at("both shot the ram")
	await wait(0.8)
	for e in of_kind("boss"):
		check(e.health == 100000 - 60 * 25 * 2, "every shot of both counts (%d of %d)" % [100000 - e.health, 60 * 25 * 2])
	await all_at("counted")
	# Nailed to a wall by a bolt
	var nailed := func() -> bool: return a.coop.roll.values().any(func(e) -> bool: return e.pieces[0].mesh.has_node("stake") and e.position.y > 0.2)
	if who == 0:
		var e = put("walker", Vector3(14, 0, 24), 0)
		var wall := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(4, 4, 0.4)
		wall.add_child(shape)
		wall.position = Vector3(14, 2, 27)
		a.level.add_child(wall)
		var bolt = p.shots.Arrow.new()
		bolt.arena = a
		bolt.bolt = true
		bolt.gun = {id = "crossbow"}
		bolt.stats = a.Guns.make("crossbow").stats
		bolt.position = e.position + Vector3.UP
		a.game.add_child(bolt)
		await frames(3)
		bolt.Stake.new(bolt, e, bolt.Stake.behind(a, {collider = e}, Vector3.BACK), Vector3.BACK)
		await until(func() -> bool: return not is_instance_valid(e) or not e.stake, 12)
		check(is_instance_valid(e) and e.health > 0, "the zombie gets off the wall again")
		wall.free()
		await all_at("off the wall")
		e.hurt(99999)
	else:
		check(await until(nailed, 8), "TWO sees the zombie hang there on the bolt")
		check(await until(func() -> bool: return not nailed.call(), 9), "and get off")
		await all_at("off the wall")
	await all_at("and dead")
	if who == 0:
		put("summoner", Vector3(14, 0, 24), 1)
	check(await until(func() -> bool: return a.coop.roll.values().any(func(e) -> bool: return e.kind == "summoner" and e.casting > 1), 30), "the summoner's ritual shows") # the ram is in the same room, and a blow of the ram stops the ritual
	await wait(1)
	check(a.coop.roll.values().filter(func(e) -> bool: return e.frenzy > 0).size() >= 7, "and drives all the zombies mad (%d)" % a.coop.roll.values().filter(func(e) -> bool: return e.frenzy > 0).size())
	await all_at("mad")
	for e in a.coop.roll.values():
		if e.kind == "summoner" and who == 1:
			e.hurt(1)
	await until(func() -> bool: return not a.coop.roll.values().any(func(e) -> bool: return e.casting >= 0), 4)
	check(a.coop.roll.values().all(func(e) -> bool: return e.frenzy == 0), "until the summoner is hit")
	await all_at("calm")
	if who == 0:
		for e in a.coop.roll.values():
			if e.boss: # all three phases of the boss at once
				e.chief.sure = true
			e.hurt(99999 if e.kind != "walker" else e.health) # in one piece, for the necromancer
	check(await until(func() -> bool: return a.coop.roll.is_empty(), 6), "the enemies die for everybody (%d left)" % a.coop.roll.size())
	await wait(2.5)
	var up: Array = get_nodes_in_group("bodies").filter(func(e) -> bool: return e.parts.is_empty() or not e.is_physics_processing())
	check(up.is_empty(), "and fall down, whichever player the enemies were after (%d still stand)" % up.size())
	var necro = put("necromancer", Vector3(16, 0, 12), 1) if who == 0 else null
	var most := [0] # a function keeps a separate copy of a number
	await until(func() -> bool:
		most[0] = maxi(most[0], a.coop.roll.values().map(func(e) -> int: return e.revivals.size() if e.kind == "necromancer" else 0).max() if a.coop.roll else 0)
		return a.coop.roll.size() > 1, 16)
	var fate: Array = ["freed"] if who == 0 and not is_instance_valid(necro) else [necro.health, necro.position, necro.whose, necro.casting] if who == 0 else [] # the necromancer was gone twice in 30 runs, and nobody knows why
	check(most[0] > 0, "bodies come together for everybody (%d at once) %s" % [most[0], fate])
	check(a.coop.roll.size() > 1, "and get up (%d)" % (a.coop.roll.size() - 1))
	await wait(1.5)
	for e in a.coop.roll.values():
		if e.whose != who and e.kind == "walker": # a leg off, and nothing else
			e.sever(2, Vector3.UP)
			e.lose(2)
	await same("the raised")
	for e in a.coop.roll.values():
		if e.whose == who:
			e.hurt(99999)
	await until(func() -> bool: return a.coop.roll.is_empty(), 6)
	await runs_into_one()
	await wait(0.6)
	check(await until(func() -> bool: return a.coop.roll.is_empty(), 6), "and can be killed again (%d left)" % a.coop.roll.size())
	await all_at("killed")
	if who == 0:
		put("floater", Vector3(12, 0, 14), 1)
		put("floater", Vector3(22, 0, 14), 0)
	check(await until(func() -> bool: return a.coop.roll.values().filter(func(e) -> bool: return e.air > 0.9 and e.position.y > 1).size() == 2, 5), "the bloated fill up and float")
	check(a.coop.roll.values().all(func(e) -> bool: return e.pieces[0].mesh.scale.x > 0.9), "and the bloated look full")
	await same("bloated")
	for e in a.coop.roll.values():
		if e.whose != who: # each bursts the other's
			e.hurt(9999)
	check(await until(func() -> bool: return a.coop.roll.is_empty() and get_nodes_in_group("enemies").is_empty(), 5), "burst for everybody")
	await wait(1)
	await havoc(0.5)
	await same("the end")

# The bosses: the player that the boss isn't after sees the boss change, feels what the boss does, and hurts the boss as much.
func chiefs() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	await all_at("begin")
	for kind: String in a.Boss.KINDS:
		p.position = Vector3(14 + who * 6, 0, 20)
		p.velocity = Vector3.ZERO
		if who == 0:
			var made = put(kind, Vector3(17, 0, 8), 1)
			made.charge = 9e9
		check(await until(func() -> bool: return of_kind(kind).size() == 1, 5), "a %s comes" % kind)
		var b = of_kind(kind)[0]
		b.charge = 9e9
		b.attack = 9e9
		calm_down(b)
		b.speed = 0.0
		await wait(1.0)
		check(b.whose == 1 or b.calm(), "the boss is after TWO")
		await all_at(kind)
		if who == 0: # and ONE hurts the boss
			b.hurt(b.max_health * 2)
		check(await until(func() -> bool: return b.chief.phase == 1, 3), "everybody sees the boss change (%d of %d)" % [b.health, b.max_health])
		await wait(3.2 if kind != "climber" else 9.0) # that one falls, and has to climb up again
		await all_at(kind + " changed")
		b.charge = 9e9
		calm_down(b)
		if kind == "climber":
			await antennas(b)
		p.fall.how = ""
		p.god = false
		p.safe = -1.0
		p.health = 100
		p.position = Vector3(16 + who * 2, 0, 14)
		await wait(0.3)
		if who == 1:
			b.does("ring", Vector3(17, 0, 10), Vector3.ZERO, 14.0)
		await until(func() -> bool: return p.health < 100, 4)
		check(p.health < 100, "and feels what the boss does to the floor (%d)" % p.health)
		p.god = true
		await all_at(kind + " did that")
		b.chief.lately = 0.0
		if who == 0:
			b.hurt(b.max_health * 2)
		check(await until(func() -> bool: return b.chief.phase == 2, 3), "and again")
		await wait(3.2 if kind != "climber" else 9.0)
		b.charge = 9e9
		calm_down(b)
		await same(kind + " again")
		b.chief.sure = true
		if who == 0:
			b.hurt(b.max_health * 2)
		check(await until(func() -> bool: return of_kind(kind).is_empty(), 4), "the boss dies for both")
		for e in a.coop.roll.values(): # enemies that the boss dug up, or let fall
			e.hurt(99999)
		check(await until(func() -> bool: return a.coop.roll.is_empty(), 4), "and so do the enemies that came with the boss")
		await until(func() -> bool: return not get_node_count_in_group("bowing"), 12)
		await all_at(kind + " is dead")
		for e in get_nodes_in_group("bodies"):
			e.queue_free()
		await wait(0.5)

# ONE shoots at the antenna of TWO's Climber, and both see the marks of the lightning.
func antennas(b) -> void:
	await until(func() -> bool: return b.act == "hangs" or not b.lives_here(), 8)
	check(b.antenna.works(), "the Climber has an antenna on both sides")
	await all_at("antenna")
	if who == 0:
		b.chief.lately = 0.0
		b.wound(b.ANTENNA, Vector3.UP * 0.4, 20)
		b.hurt(int(b.max_health * 0.07))
	check(await until(func() -> bool: return b.antenna.stage == 1, 4), "ONE bends the antenna, and both see that (%d)" % b.antenna.stage)
	await all_at("bent")
	a.player.fall.how = ""
	if not b.lives_here(): # the edge on the other side of the tower
		b.perch = b.perches.reduce(func(far: Array, one: Array) -> Array: return one if one[0].distance_to(b.trunk_at) > far[0].distance_to(b.trunk_at) else far)
	if who == 1:
		b.begin("storm")
	check(await until(func() -> bool: return is_instance_valid(b.antenna.marks) and b.antenna.marks.at.size() >= 5, 4), "both see the marks on the floor")
	check(await until(func() -> bool: return not b.antenna.loaded and not is_instance_valid(b.antenna.marks), 4) and b.antenna.heat > 0.3, "and the lightning")
	check(b.perch[0].distance_to(b.nearest_perch(b.trunk_at)[0]) < 0.1, "both know which edge the Climber hangs from")
	await wait(1.5)
	calm_down(b)
	await all_at("lightning")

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

# Crows, gargoyles and the boss that throws zombies.
func wings() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	a.to_spawn = 5
	var p = a.player
	p.god = true
	await all_at("begin")
	for id: String in ["drone", "kamikaze", "apache"]: # everybody sees what a friend has in the air
		var kit = p.kit
		kit.arena = a
		if who == 0:
			kit.prop = kit.model(id)
			p.camera.add_child(kit.prop)
			kit.how = id
			kit.let_go({drone = kit.Quad, kamikaze = kit.Dart, apache = kit.Gunship}[id].new(), Vector3.UP * 3)
			kit.how = ""
			await until(func() -> bool: return kit.flying[-1].look.is_visible_in_tree(), 8)
		else:
			check(await until(func() -> bool: return a.coop.mates[0].drones.size() == 1 and a.coop.mates[0].drones.values()[0][0].visible, 10), "the %s of ONE is there" % id)
		await wait(0.5)
		if who and id == "drone": # the same as the player who flies the drone sees the drone, not with all four arms on one side
			var quad: Node3D = a.coop.mates[0].drones.values()[0][0]
			var rotors := range(4).map(func(k: int) -> Vector3: return quad.global_basis.inverse() * (quad.get_node("arm%d/rotor" % k).global_position - quad.global_position))
			check(rotors.reduce(func(sum: Vector3, r: Vector3) -> Vector3: return sum + r).length() < 0.3 and absf(quad.scale.x - kit.Quad.GROWS) < 0.01, "with a rotor at each corner, and as big as the real drone %s" % [rotors])
			a.coop.mates[0].shoots(quad.global_position, quad.global_position + Vector3(3, -4, 0))
			await wait(0.3)
			check((-quad.get_node("gun").global_basis.z.normalized()).angle_to(Vector3(3, -4, 0)) < 0.1, "and the drone's gun points where the drone shoots")
		await all_at(id)
		if who == 0:
			kit.flying[-1].queue_free()
		check(who == 0 or await until(func() -> bool: return a.coop.mates[0].drones.is_empty(), 5), "and the copy goes when the drone goes")
		await all_at(id + " gone")
	if who == 0:
		for k in 4:
			put("crow", Vector3(8 + k * 3, 0, 8), k % 2)
	await wait(5)
	check(of_kind("crow").size() == 4 and of_kind("crow").all(func(c) -> bool: return not c.placed.is_empty()) and of_kind("crow").filter(func(c) -> bool: return c.position.y > 2).size() > 0, "crows circle over both %s" % [of_kind("crow").map(func(c) -> Array: return [c.mood, c.position.round(), c.placed.size()])])
	await same("crows")
	for c in of_kind("crow"):
		if c.whose != who:
			c.hurt(50)
	check(await until(func() -> bool: return of_kind("crow").is_empty() and not get_node_count_in_group("crows"), 4), "each shoots the other's")
	await all_at("no crows")
	if who == 0:
		put("gargoyle", Vector3(12, 0, 8), 1)
	check(await until(func() -> bool: return of_kind("gargoyle").size() == 1, 5), "a gargoyle comes")
	var g = of_kind("gargoyle")[0]
	check(await until(func() -> bool: return g.mood == "perch" and g.since > 0.6, 14), "and sits on a wall (%s)" % g.mood)
	await all_at("the gargoyle sits")
	# The player that the gargoyle is after looks away, the other player stares at the gargoyle.
	var most := [0.0]
	var from: Vector3 = g.position
	for i in 60 * 5:
		await physics_frame
		if who == 0:
			p.position = Vector3(g.position.x, 9, g.position.z) + Vector3(6, 0, 6)
			p.velocity = Vector3.ZERO
			aim(p, g.chest())
			if i > 60:
				most[0] = maxf(most[0], g.position.distance_to(from))
			else:
				from = g.position
		else:
			aim(p, p.camera.global_position * 2 - g.chest())
	check(who == 1 or most[0] < 0.05 and g.mood == "perch", "the gargoyle doesn't move while anybody looks (%.2f m, %s)" % [most[0], g.mood])
	await all_at("stared")
	p.rotation.y += PI
	check(await until(func() -> bool: return g.mood in ["wake", "dive", "stuck", "ground"], 14), "and goes on when nobody does (%s)" % g.mood)
	await wait(1.5)
	if g and is_instance_valid(g):
		g.hurt(g.crust_full * 2 / 3 if g.crust > 0 else 1)
	await wait(1)
	check(not is_instance_valid(g) or g.crust <= 0, "both crack the gargoyle's stone")
	await same("the gargoyle")
	for e in a.coop.roll.values():
		if e.whose == who:
			e.hurt(99999)
	await until(func() -> bool: return a.coop.roll.is_empty(), 5)
	await all_at("the thrower")
	if who == 0:
		put("hurler", Vector3(12, 0, 24), 1)
		for k in 4:
			put("walker", Vector3(14 + k * 2, 0, 24), k % 2)
	await wait(1)
	for h in of_kind("hurler"):
		h.charge = 0.0
	await wait(7)
	check(of_kind("hurler").size() == 1, "the hurler is there")
	if who == 0:
		for h in of_kind("hurler"):
			h.sever(11, Vector3.UP)
	check(await until(func() -> bool: return of_kind("hurler").all(func(h) -> bool: return h.pieces[11].has("gone") and h.pieces[13].has("gone")), 5), "an arm of the hurler's second pair comes off for everybody")
	await same("thrown about")
	if who == 1: # the hurler is gone with the player that the hurler was after
		a.coop.net.line.close()
		await wait(0.2)
	await wait(6)
	await same("and another player has the hurler")

# Parasites: out of a host, on a friend's face, off the face again.
func faces() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.position = Vector3(12 + who * 6, 0, 16)
	aim(p, Vector3(15, 1.6, 8) if who else Vector3(18, 1.6, 16))
	await all_at("begin")
	for k in 4: # shot off, thrown off, knifed, and down with the parasite on the player's face
		if who == 0:
			put("host", Vector3(17, 0, 10), 1)
		await until(func() -> bool: return of_kind("host").size() == 1, 5)
		await wait(0.5)
		await all_at("a host %d" % k)
		p.health = 100
		if who == 1:
			var h = of_kind("host")[0]
			h.hurt(h.health)
		check(await until(func() -> bool: return of_kind("leech").size() == 1 and of_kind("host").is_empty(), 5), "the parasite leaves the host for everybody")
		if not of_kind("leech"):
			return
		var l = of_kind("leech")[0]
		check(await until(func() -> bool: return not is_instance_valid(l) or l.on or l.shown == l.WORN, 12), "and gets TWO in the face")
		await all_at("on the face of TWO %d" % k)
		await wait(0.4)
		if not is_instance_valid(l):
			check(false, "the parasite is gone")
			return
		if who == 0:
			var head: Vector3 = a.coop.mates[1].parts[-1].global_position
			check(l.links[0].global_position.distance_to(head) < 0.8 and l.maw != null and l.visible, "ONE sees the parasite there, with an open mouth (%.2f m off)" % l.links[0].global_position.distance_to(head))
		await all_at("seen %d" % k)
		match k:
			0:
				if who == 0:
					l.hurt(500)
				check(await until(func() -> bool: return of_kind("leech").is_empty() and p.leech == null, 4), "a friend can shoot the parasite off")
			1:
				if who == 0:
					l.launch(Vector3.FORWARD, 12)
				check(await until(func() -> bool: return of_kind("leech").size() == 1 and l.whose == 0 and p.leech == null, 4), "or knock the parasite off, and then the parasite is after that friend")
				await wait(0.5)
				if who == 0 and is_instance_valid(l):
					l.hurt(500)
				await until(func() -> bool: return of_kind("leech").is_empty(), 4)
			2:
				if who == 1:
					p.grip = 2.0
				check(await until(func() -> bool: return not is_instance_valid(l) or l.in_hand or l.shown == l.HELD, 3), "the parasite is in TWO's hand")
				await wait(0.3)
				if who == 0 and is_instance_valid(l):
					check(l.links[0].global_position.distance_to(a.coop.mates[1].global_position + Vector3.UP * 1.3) < 1.0, "ONE sees the parasite there (%s)" % (l.links[0].global_position - a.coop.mates[1].global_position))
				if who == 1:
					for i in 60 * 4:
						await physics_frame
						if p.stab.ready():
							Input.action_press("use")
							await frames(3)
							Input.action_release("use")
							break
				check(await until(func() -> bool: return of_kind("leech").is_empty(), 7), "and the knife kills the parasite for everybody")
				await wait(2)
			3:
				if who == 1:
					p.safe = 0
					p.hurt(500, p.position + Vector3.FORWARD)
					check(not p.down, "no other enemy can hurt a player with a parasite on the face")
					p.hurt(500, p.position + Vector3.FORWARD, true)
					check(p.down and p.leech == null, "going down shakes the parasite off")
				await wait(1)
				check(of_kind("leech").size() == 1, "and the parasite is still alive")
				await wait(3)
				check(p.leech == null or who == 0, "the parasite leaves a player alone who is down")
				p.god = true
				for e in a.coop.roll.values():
					e.hurt(500)
		await wait(1)
		p.bare = 99
	await same("without parasites")

# ONE shoots at a warhead.
func bang() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.position = Vector3(10 + who * 14, 0, 16)
	p.god = true # the boss would get the players first
	await all_at("begin")
	if who == 0:
		for k in 10:
			put("walker", Vector3(6 + k * 2.4, 0, 8 + k % 3 * 6), k % 2)
		put("boss", Vector3(18, 0, 4), 1)
		a.carriers.lays("bomb", Transform3D(Basis(Vector3.BACK, 1.5), Vector3(20, 0.5, 24)), Vector3.ZERO)
	await wait(1.5)
	check(get_nodes_in_group("warheads").size() == 1, "both see the warhead")
	await all_at("there")
	if who == 0:
		p.position = Vector3(20, 0, 20)
		get_first_node_in_group("warheads").shot()
	check(await until(func() -> bool: return a.city.kaboom.since < 1, 5), "a player hits the warhead, and the warhead goes off for both")
	check(await until(func() -> bool: return get_nodes_in_group("warheads").is_empty(), 1), "there's only one for all")
	await all_at("light")
	var k = a.city.kaboom
	FileAccess.open(notes + "/%d.way" % who, FileAccess.WRITE).store_string(var_to_str(k.way))
	await wait(1)
	check(k.way.distance_to(str_to_var(FileAccess.get_file_as_string(notes + "/%d.way" % (1 - who)))) < 0.01, "from the same side")
	check(await until(func() -> bool: return k.over_you, 8), "the blast gets to both players")
	check(p.fall.how != "" and p.health > 0, "and throws the players about (%s)" % p.fall.how)
	await wait(3)
	check(a.coop.roll.size() == 1 and a.score >= 400, "nobody but the boss is left, and the KABOOM pays both (%d left, score %d)" % [a.coop.roll.size(), a.score])
	await same("after the KABOOM")

# Whatever one player does, the other player sees.
func shows() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	p.position = Vector3(10 + who * 14, 0, 16)
	p.rotation.y = 0
	await all_at("begin")
	await wait(0.4)
	var hold := func(fit: String) -> void:
		if who == 0:
			p.guns.assign([a.Guns.make(a.Guns.FITS[fit].gun, 0, fit)])
			p.loadout.equip(0)
			p.drawn = 9.0
			p.cooldown = 0
			p.camera.rotation.x = 0
		await wait(0.5)
	var two_sees := func(what: String) -> bool: # TWO sees something of this kind in the air
		return a.coop.mates.values().any(func(m) -> bool: return m.drones.values().any(func(d: Array) -> bool: return d[1] == what and d[0].visible))
	var press := func(key: String, secs: float) -> void:
		Input.action_press(key)
		await wait(secs)
		Input.action_release(key)

	# Standard parts on the gun of ONE, and the flashlight's light
	if who == 0:
		p.guns.assign([a.Guns.make("rifle", 0, "urn", {rail = "rifle_torch", muzzle = "rifle_long", mag = "rifle_mag", stock = "rifle_cheek"})])
		p.loadout.equip(0)
		await wait(1.5)
	else:
		var seen := func() -> bool: # TWO sees the parts on the gun of ONE
			var m: Node3D = a.coop.mates.values()[0]
			var gun: Node3D = m.guns[0].get_child(-1)
			return m.held.begins_with("rifle") and gun.has_node("rifle_long") and gun.has_node("rifle_cheek") and gun.get_node("mag").has_node("rifle_mag") and gun.has_node("urn") and not gun.has_node("rifle_foregrip") and gun.find_children("*", "SpotLight3D", true, false).size() == 1
		check(await until(seen, 5), "TWO sees every part on the gun of ONE, and the flashlight shines")
	await all_at("parts")
	if who == 0:
		p.guns.assign([a.Guns.make("pistol")])
		p.loadout.equip(0)
	# The iron coffin: all parts of the coffin, wherever the parts are, and nobody standing in the coffin.
	var suit = null
	if who == 0:
		suit = p.kit.Mech.new()
		suit.arena = a
		a.game.add_child(suit)
		p.kit.flying.append(suit)
		suit.comes_down(Vector3(11, 0, 12))
		check(await until(func() -> bool: return suit.mood == "open" and suit.lid > 1.5, 15), "the iron coffin lands and opens")
	else:
		check(await until(two_sees.bind("mech_hull"), 5) and await until(two_sees.bind("mech_jaw_low"), 2), "TWO sees the iron coffin come down")
	await all_at("mech lands")
	if who == 0:
		suit.board()
		check(await until(suit.worn, 20), "ONE is in the iron coffin")
		await press.call("forward", 1.0)
		await wait(0.5)
	await all_at("mech walks")
	if who == 0:
		pass
	else:
		var m = a.coop.mates.values()[0]
		check(await until(func() -> bool: return not m.body.visible and two_sees.call("mech_eye"), 5), "ONE is inside the iron coffin, and the coffin's eyes light up")
		await wait(0.5)
		var hull: Array = m.drones.values().filter(func(d: Array) -> bool: return d[1] == "mech_hull")
		var kinds := {}
		for d: Array in m.drones.values():
			kinds[d[1]] = kinds.get(d[1], 0) + 1
		check(hull.size() == 1 and kinds.size() == 13 and kinds.mech_foot == 2 and (hull[0][0].global_position - m.global_position).length() < 1.3, "and the iron coffin walks with ONE (%s)" % [kinds])
		check(absf(m.sign.global_position.y - m.global_position.y - 2.7) < 0.35, "with the name of ONE over the iron coffin (%.2f m up)" % (m.sign.global_position.y - m.global_position.y))
	await all_at("mech seen")
	if who == 0:
		suit.go_critical()
		var number: int = suit.get_instance_id() # a function that keeps a freed coffin is an error in the log
		check(await until(func() -> bool: return not is_instance_id_valid(number), 15), "the iron coffin goes up")
		p.position = Vector3(10, 0, 16)
		p.velocity = Vector3.ZERO
		p.rotation.y = 0
	else:
		var m = a.coop.mates.values()[0]
		check(await until(func() -> bool: return m.body.visible and not two_sees.call("mech_hull"), 17), "and the iron coffin is gone, and ONE is out")
	await all_at("mech gone")

	await hold.call("ice")
	if who == 0:
		p.camera.rotation.x = -0.4
		await press.call("shoot", 0.5)
		put("walker", Vector3(20, 0, 5), 1)
	else:
		check(await until(func() -> bool: return p.smith.glazed.size() > 0, 5), "the other player's ice is on the floor (%d)" % p.smith.glazed.size())
		check(p.smith.on_ice(p.smith.glazed[0][0].global_position) and not p.smith.on_ice(p.smith.glazed[0][0].global_position, true), "and slippery, but not yours")
	await all_at("ice")

	await hold.call("censer")
	var before: int = a.coop.seen
	if who == 0:
		p.shots.shoot(p.weapon())
		await wait(1.5)
	else:
		check(await until(func() -> bool: return a.coop.seen > before + 8, 5), "the smoke of ONE hangs there for both (%d bursts)" % (a.coop.seen - before))
	await all_at("smoke")

	await hold.call("tether")
	if who == 0:
		await wait(0.3)
		await press.call("aim", 0.1)
		check(p.smith.sickle != null, "ONE throws the scythe")
	else:
		check(await until(two_sees.bind("sickle"), 5), "and TWO sees the scythe fly")
		await wait(0.15)
		var m = a.coop.mates.values()[0]
		var links = m.drones.values()[0][0].get_node("links").multimesh
		check(links.visible_instance_count > 3 and not m.guns[0].get_child(-1).get_node("body").visible, "on the chain, and not in the hands of ONE any more (%d links)" % links.visible_instance_count)
		check(await until(func() -> bool: return not two_sees.call("sickle"), 5), "until the scythe is back")
	await all_at("scythe")

	await hold.call("stone")
	if who == 0:
		for e in get_nodes_in_group("enemies"): # the gun takes a zombie or a body in front of ONE first, and a stone only when nobody is there
			e.hurt(9999)
		await wait(0.5)
		for e in get_nodes_in_group("bodies"):
			e.queue_free()
		await wait(0.1)
		p.shots.shoot(p.weapon())
		check(await until(func() -> bool: return p.smith.stone != null, 2), "ONE tears out a gravestone")
		await all_at("the stone floats")
		p.shots.shoot(p.weapon())
	else:
		var floats: bool = await until(two_sees.bind("stone"), 12)
		check(floats, "TWO sees the stone float")
		await wait(0.6)
		var floating: Array = a.coop.mates.values()[0].drones.values().filter(func(d: Array) -> bool: return d[1] == "stone")
		var id: int = floating[0][0].get_instance_id() if floating else 0
		var floated: Vector3 = floating[0][0].global_position if floating else Vector3.ZERO
		await all_at("the stone floats")
		var far := [0.0]
		await until(func() -> bool:
			if is_instance_id_valid(id):
				far[0] = maxf(far[0], instance_from_id(id).global_position.distance_to(floated))
			return not is_instance_id_valid(id), 6)
		check(far[0] > 3, "and fly (%.1f m)" % far[0])
	await all_at("stone")

	await hold.call("urn")
	if who == 0:
		p.weapon().ash = 8
		p.smith.use(p.weapon())
	else:
		check(await until(two_sees.bind("urn"), 5), "TWO sees an urn fly")
	await all_at("urn")
	await hold.call("winch")
	if who == 0:
		p.rotation.y = PI / 2
		await press.call("shoot", 0.6)
	else:
		check(await until(two_sees.bind("rope"), 5), "and the rope of the winch")
	await all_at("rope")
	# The gun and the hands of ONE
	await hold.call("bell")
	var lay: Array = get_nodes_in_group("gibs").map(func(g: Node) -> int: return g.get_instance_id()) # some gibs rot away meanwhile, so counting doesn't help
	if who == 0:
		p.weapon().ammo = 0
		await wait(1.6)
	else:
		var m = a.coop.mates.values()[0]
		var moved := {}
		await until(func() -> bool:
			for rest: Array in m.rests[0]:
				if rest[3]:
					moved[String(rest[0].name)] = true
			return moved.has("mag") and moved.has("left") and moved.has("slide") and moved.has("bell"), 4)
		check(moved.has("mag") and moved.has("left") and moved.has("slide") and moved.has("bell"), "TWO sees ONE reload, and the bell swing %s" % [moved.keys()])
		check(await until(func() -> bool: return get_nodes_in_group("gibs").any(func(g: Node3D) -> bool: return g.get_instance_id() not in lay and g.position.distance_to(m.position) < 3), 2), "and the old magazine fall")
	await all_at("reload")
	if who == 0:
		p.kit.drink(a.Player.Kit.Soda.sold()[0])
		await wait(3.1)
	else:
		var m = a.coop.mates.values()[0]
		check(await until(func() -> bool: return m.loose.keys().any(func(k: int) -> bool: return k >= m.LOOSE.size() and m.loose[k].visible), 5), "TWO sees the can that ONE drinks from")
		await wait(0.4)
		check(m.loose.has(2) and m.loose.has(3) and not m.guns[0].visible, "in both hands, with the gun put away")
		check(await until(func() -> bool: return not m.loose.values().any(func(n) -> bool: return n.visible), 5), "until the can is empty")
		var flat: Mesh = a.Player.Kit.Soda.look(a.Player.Kit.Soda.sold()[0], 3)
		check(get_nodes_in_group("gibs").any(func(b) -> bool: return b is RigidBody3D and b.get_child_count() > 1 and b.get_child(1).mesh == flat), "and the crushed can flies out of the friend's hand")
	await all_at("soda")

	# What one player does to zombies, alive and dead, on the other player's screen
	await hold.call("slug")
	var e: Node3D
	if who == 0: # zombies left from before
		for old in a.coop.roll.values():
			old.hurt(1000000)
	check(await until(func() -> bool: return a.coop.roll.is_empty(), 5), "nobody is left")
	await all_at("nobody")
	if who == 0:
		p.position = Vector3(10, 0, 16)
		p.rotation.y = 0
		e = put("walker", Vector3(10, 0, 9), 1)
		e.max_health = 5000
		e.health = 5000
		e.told = 5000
	check(await until(func() -> bool: return a.coop.roll.size() == 1, 5), "there's one to shoot at")
	e = a.coop.roll.values()[0] if a.coop.roll else null
	await wait(0.5)
	var blocks := func() -> int: return e.pieces.reduce(func(sum: int, q: Dictionary) -> int: return sum + (q.cells.count(1) if q.has("cells") else q.solid.count(1)), 0)
	var whole: int = blocks.call()
	await all_at("whole")
	if who == 0:
		p.weapon().stats.damage = 20
		p.weapon().stats.erase("knock")
		for k in 3:
			aim(p, e.pieces[0].mesh.global_position + Vector3(0, 0.1 * (k - 1), 0))
			p.weapon().ammo = 2
			p.cooldown = 0
			p.shots.shoot(p.weapon())
			await wait(0.2)
	check(await until(func() -> bool: return is_instance_valid(e) and blocks.call() < whole - 12, 4), "%s sees the holes (%d of %d blocks are left)" % [["ONE", "TWO"][who], blocks.call() if is_instance_valid(e) else 0, whole])
	await all_at("holes")
	if who == 0:
		p.guns.assign([a.Guns.make("scythe")])
		p.loadout.equip(0)
		e = a.coop.roll.values()[0]
		p.position = e.position + Vector3(0, 0, 1.7)
		p.rotation.y = 0
		e.max_health = 10 # or a zombie that loses only the legs would have 2000 again
		e.health = 10
		e.told = 10
		for k in 8:
			if not is_instance_valid(e):
				break
			p.position = Vector3(e.position.x, p.position.y, e.position.z + 1.5) # the zombie moves on, or lies somewhere else by now
			if e.health > 0 or e.pieces.size() <= 11:
				aim(p, e.pieces[0].mesh.global_position) # or the blade goes over the zombie
				p.blows.reap(p.weapon().stats, 0)
				a.coop.net.speak(a.coop.looks()) # that goes out at once, and the next message much later
				a.coop.net.paced = -0.3
			await wait(0.35)
	check(await until(func() -> bool: return is_instance_valid(e) and e.health <= 0 and e.pieces.size() > 11, 5), "and the zombie cut in half (%d pieces)" % (e.pieces.size() if is_instance_valid(e) else 0))
	await all_at("cut")
	await wait(1.5)
	if who == 0 and is_instance_valid(e):
		for d in get_nodes_in_group("bodies"):
			d.grab(d.position + Vector3(3, 2.5, 3))
		await wait(1.5)
		FileAccess.open(notes + "/lies", FileAccess.WRITE).store_string(var_to_str(e.parts[0].position if is_instance_valid(e) and e.parts else Vector3.INF))
	await all_at("carried")
	if is_instance_valid(e) and e.parts:
		var there: Vector3 = str_to_var(FileAccess.get_file_as_string(notes + "/lies"))
		check(await until(func() -> bool: return is_instance_valid(e) and e.parts and e.parts[0].position.distance_to(there) < 1.5, 1), "and the body carried about (%.1f m from where the body should be)" % (e.parts[0].position.distance_to(there) if is_instance_valid(e) and e.parts else INF)) # the body swings about there
	await wait(2)
	await hold.call("feathers")
	if who == 0:
		p.position = Vector3(10, 0, 16)
		p.rotation.y = PI / 2
		p.camera.rotation.x = -0.3
		p.draw = 1.0
		p.shots.shoot(p.weapon())
	else:
		check(await until(func() -> bool: return get_nodes_in_group("arrows").any(func(x) -> bool: return x.from_friend and x.ribbon), 4), "TWO sees the arrow fly with a ribbon, and stick in the floor")
	await all_at("arrow")
	if who == 0:
		p.guns.assign([a.Guns.make("bow", 2)])
		p.loadout.equip(0)
		await wait(0.5)
		p.draw = 1.0
		p.shots.shoot(p.weapon())
		check(get_nodes_in_group("chains").size() == 1, "ONE shoots the chain")
	else:
		check(await until(func() -> bool: return get_nodes_in_group("chains").any(func(x) -> bool: return x.from_friend), 4), "TWO sees the chain")
		check(await until(func() -> bool: return get_nodes_in_group("chains").is_empty(), 20), "and the chain goes")
	await all_at("chain")
	if who == 0: # HANGMAN'S ROPE between two enemies who hunt TWO
		p.guns.assign([a.Guns.make("hangman")])
		p.loadout.equip(0)
		p.position = Vector3(10, 0, 20)
		var pair: Array = [put("walker", Vector3(8, 0, 12), 1), put("walker", Vector3(13, 0, 12), 1)]
		for walker in pair:
			walker.health = 5000
			walker.max_health = 5000
		await all_at("two enemies")
		await wait(0.4)
		a.ropes.strings([pair[0], 0], [pair[1], 0], 0.0)
		var near := func() -> bool: return pair.all(is_instance_valid) and pair[0].position.distance_to(pair[1].position) < 1.6
		check(await until(near, 4), "ONE ties two enemies together, and the enemies fly at each other")
		check(pair.all(func(x) -> bool: return a.coop.mine(x)), "the enemies on the rope belong to ONE")
	else:
		await all_at("two enemies")
		check(await until(func() -> bool: return a.ropes.all.any(func(r) -> bool: return r.from_friend and r.ends.all(func(x) -> bool: return x.kind == "enemy")), 5), "TWO sees a rope with an enemy at each end")
		var tied := func() -> bool: return a.ropes.all.any(func(r) -> bool: return r.enemy(0) != null and r.enemy(1) != null and r.enemy(0).position.distance_to(r.enemy(1).position) < 2.2)
		check(await until(tied, 6), "and the same two enemies fly together for TWO")
		check(a.ropes.lines.visible, "and the rope is drawn")
	await all_at("tied")
	if who == 0:
		for r in a.ropes.all:
			r.snaps()
	else:
		check(await until(func() -> bool: return a.ropes.all.is_empty(), 8), "the rope of ONE tears, and is gone for TWO")
	await all_at("torn")
	# A crate on the rope of ONE goes where the rope pulls, for TWO too
	var stood := Vector2i(6, 6)
	a.map[stood] = "c"
	var crate_at: Vector3 = a.cell_center(stood.x, stood.y)
	await all_at("a crate")
	if who == 0:
		var puller = put("brute", crate_at + Vector3(8, 0, 0), 0, 0.0)
		await wait(0.4)
		var line = a.ropes.strings([puller, 0], {collider = a.level, normal = Vector3.RIGHT, position = crate_at + Vector3(1, 0.7, 0)}, 0.0)
		line.ends[1].crate = stood
		line.winds = true
	var far_off := func() -> bool: return get_nodes_in_group("ballast").any(func(x) -> bool: return x.global_position.distance_to(crate_at) > 2.0)
	check(await until(far_off, 8) and a.map[stood] == ".", "%s sees the crate on the rope leave the crate's place" % ["ONE", "TWO"][who])
	await wait(2.0) # until the crate lies still
	var box: Array = get_nodes_in_group("ballast")
	var lies: float = box[0].global_position.x if box else 0.0
	check(await agree("box", [box.size(), roundi(lies / 3)]), "and the crate lies in the same place for both, or is broken for both (%d, %.1f)" % [box.size(), lies])
	await all_at("crate")
	# ONE hangs at the edge, and the rope of TWO brings ONE up
	var edge_there: Array = p.edge.nearest()
	if who == 0:
		p.position = edge_there[0]
		await wait(0.3)
		p.edge.goes(edge_there[1], "blow")
		check(await until(func() -> bool: return p.edge.hangs(), 5), "ONE hangs at the edge")
		check(await until(func() -> bool: return p.edge.how == "" and p.flight.how == "" and p.is_on_floor(), 14), "and comes up without a key, on the rope of TWO")
	else:
		p.guns.assign([a.Guns.make("hangman")])
		p.loadout.equip(0)
		var friend = a.coop.mates.values()[0]
		check(await until(func() -> bool: return friend.hanging, 8), "TWO knows that ONE hangs there")
		p.position = friend.global_position + Vector3(0.6, 0.05, -2.2)
		for k in 12: # the friend's hand is right behind the parapet
			if not friend.hanging:
				break
			var to: Vector3 = friend.body.arms[1][1].global_position + Vector3.UP * 0.5 - p.camera.global_position
			p.rotation.y = atan2(-to.x, -to.z) - p.drift.y
			p.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length()) - p.drift.x
			await wait(0.2)
			await press.call("shoot", 0.06)
			await wait(0.4)
			a.ropes.drops()
			p.weapon().ammo = 2
		check(await until(func() -> bool: return not friend.hanging, 6), "and ONE is up again")
	await all_at("saved")
	await wait(1)
	check(a.coop.mates.size() == 1 and not a.over, "and both go on")

# A zombie in the fist of ONE: TWO sees the zombie there, can shoot the zombie there, and can take the zombie away.
# ONE lifts the necromancer's staff (feud.gd). Both players see three friendly zombies get up, kill the same enemies, lose the same limbs and fall apart.
func raised() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	if "drop_due" in a:
		a.drop_due = false
	p.position = Vector3(18 + who * 2, 0, 18)
	p.rotation.y = 0
	var Staff := preload("res://game/staff.gd")
	var allies := func() -> Array: return get_nodes_in_group("allies")
	await all_at("begin")
	for e in a.coop.roll.values():
		e.hurt(9999)
	if who == 0:
		for k in 2: # two of the three get up from here, and one digs a way out
			var e = put("walker", Vector3(16 + k * 4, 0, 13), 0)
			e.health = 1
			e.hurt(5) # a harder blow tears the body apart, and then nobody can raise the body
	check(await until(func() -> bool: return a.coop.roll.is_empty() and get_nodes_in_group("bodies").filter(func(b) -> bool: return b.can_rise()).size() >= 2, 15), "two bodies lie there")
	await wait(2.0)
	await all_at("bodies")
	if who == 0:
		Staff.takes(p, Staff.out_of_nothing(a, p.position - p.basis.z * 1.4 + Vector3.UP * 0.6))
		await wait(0.6)
		check(p.holds.has("staff") and p.holds.on.staff.idle() == "", "the staff works with friends in the game")
		p.holds.on.staff.hit()
	else:
		check(await until(func() -> bool: return not get_nodes_in_group("raisings").is_empty(), 6), "TWO sees ONE raise")
		var r = get_nodes_in_group("raisings")[0]
		await frames(5)
		check(r.bodies.size() + r.diggers.size() == 3 and r.tip.distance_to(a.coop.mates[0].global_position) < 3.5, "threads go from the staff of ONE to three places (%d bodies)" % r.bodies.size())
	check(await until(func() -> bool: return allies.call().size() == 3 and allies.call().all(func(e) -> bool: return e.rising <= 0 or not a.coop.mine(e)), 12), "three friendly zombies are up (%d)" % allies.call().size())
	check(await until(func() -> bool: return get_nodes_in_group("raisings").is_empty(), 4), "and the raising is over")
	check(allies.call().all(func(e) -> bool: return e.whose == 0 and e.is_physics_processing() == (who == 0) and e.feud.friend and is_instance_valid(e.feud.lamp) and not e.is_in_group("enemies") and e.collision_layer == a.ENEMY), "the friendly zombies of ONE, with green lamps on both machines, and nobody's enemies")
	await wait(2.0)
	await all_at("up")
	var seen := func() -> Dictionary:
		var out := {}
		for e in allies.call():
			out[e.tag] = [e.position, a.coop.gone_of(e), e.whose]
		return out
	var compare := func(at: String) -> void:
		var least := ["nothing"]
		for k in 3:
			FileAccess.open(notes + "/%d.pals %s %d" % [who, at, k], FileAccess.WRITE).store_string(var_to_str(seen.call()))
			var from_friend: Dictionary = await noted(1 - who, "pals %s %d" % [at, k])
			var mine: Dictionary = await noted(who, "pals %s %d" % [at, k])
			var off := mine.keys().filter(func(t: int) -> bool: return not from_friend.has(t) or from_friend[t][1] != mine[t][1] or from_friend[t][2] != mine[t][2] or from_friend[t][0].distance_to(mine[t][0]) > 1.6)
			if off.size() + absi(mine.size() - from_friend.size()) < least.size():
				least = off
			await wait(0.3)
		check(least.is_empty(), "%s: both players see the same friendly zombies %s" % [at, least])
	await compare.call("up")
	check(a.alive == 0 and a.coop.roll.is_empty(), "no friendly zombie counts (%d)" % a.alive)
	# Enemies who hunt TWO walk past the friendly zombies of ONE
	await all_at("before the fight")
	if who == 0:
		for k in 4:
			var e = put("walker", Vector3(15 + k * 2, 0, 11), 1)
			e.max_health = 140
			e.health = 140
	await until(func() -> bool: return a.coop.roll.size() == 4, 5)
	await all_at("the fight")
	var fought := false
	var from := Time.get_ticks_msec()
	while not a.coop.roll.is_empty() and Time.get_ticks_msec() - from < 60000:
		fought = fought or a.coop.roll.values().any(func(e) -> bool: return e.feud != null and not e.feud.friend)
		await physics_frame
	check(a.coop.roll.is_empty(), "the friendly zombies kill enemies who hunted TWO (%d are left)" % a.coop.roll.size())
	check(fought or who == 1, "and the enemies turned on the friendly zombies, on the machine of ONE")
	await compare.call("after the fight")
	# Lost limbs, and the end of one friendly zombie
	if who == 0 and allies.call():
		allies.call()[0].sever(5, Vector3.UP * 2)
		await wait(0.5)
	await compare.call("a lost arm")
	var life_was: float = allies.call()[0].feud.life if who == 0 and allies.call() else 0.0
	await all_at("before the shot")
	if who == 1 and allies.call():
		a.coop.pals.values()[0].hurt(20)
		await wait(0.5)
	await all_at("after the shot")
	if who == 0 and allies.call():
		check(allies.call().any(func(e) -> bool: return e.feud.life < e.feud.LIFE - 5) and life_was > 0, "a friend's shot hurts a friendly zombie of ONE, on the machine of ONE (%s)" % [allies.call().map(func(e): return roundi(e.feud.life))])
	var many_then: int = allies.call().size()
	await all_at("before one falls")
	if who == 0 and many_then:
		allies.call()[0].feud.takes(99999.0, 0, Vector3.FORWARD)
	check(many_then > 0 and await until(func() -> bool: return allies.call().size() == many_then - 1, 5), "one friendly zombie falls apart for both players (%d are left)" % allies.call().size())
	await compare.call("one has fallen")
	# The floor ends, although friendly zombies are there
	if who == 0:
		a.to_spawn = 0
		a.slay_all()
	check(await until(func() -> bool: return a.alive == 0, 8), "no enemy is left")
	if who == 0:
		a.Feud.raises(a, func() -> Vector3: return p.position + Vector3.UP * 2)
	check(await until(func() -> bool: return allies.call().size() == many_then + 2, 12), "three more come (%d)" % allies.call().size())
	check(a.alive == 0, "and still nobody counts the friendly zombies (%d)" % a.alive)
	await all_at("the end")
	if who == 0:
		goes()
		await wait(4)
	else:
		check(await until(func() -> bool: return allies.call().is_empty() and a.coop.pals.is_empty(), 15), "ONE has left, and the friendly zombies of ONE fall apart")

func grip() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	if "drop_due" in a: # a KABOOM right where a zombie died would have everybody lying on the floor later
		a.drop_due = false
	p.position = Vector3(18, 0, 16 + who * 5)
	p.rotation.y = 0
	var tap := func(key: String) -> void:
		Input.action_press(key)
		await frames(2)
		Input.action_release(key)
	var mate := func(): return a.coop.mates.values()[0]
	var held := func() -> bool: return p.holds.has("throat")
	await all_at("begin")
	for k in 3: # zombies that had come before the other player was there
		for e in a.coop.roll.values():
			e.hurt(99999)
		await wait(0.5)
	await all_at("empty")
	for round in 3:
		var e = null
		if who == 0: # a zombie belongs to the player that the zombie is after, but a player may still grab a friend's zombie
			e = put("walker", p.position + Vector3(0, 0, -1.4), round % 2, 0.0)
			e.health = 100000
			e.max_health = 100000
		check(await until(func() -> bool: return a.coop.roll.size() == 1, 5), "there's one zombie")
		await all_at("there %d" % round)
		if who == 0:
			await wait(0.3)
			e.position = p.position + Vector3(0, 0, -1.4)
			await tap.call("use")
			check(await until(func() -> bool: return held.call() and p.limbs.out >= 1, 3) and a.coop.mine(e), "ONE has the zombie by the throat, whichever player the zombie was after")
			await wait(0.8)
			await all_at("held %d" % round)
		else:
			await all_at("held %d" % round)
			await wait(0.4)
			if not a.coop.roll:
				check(false, "TWO has lost the zombie, %d mates, floor %d" % [a.coop.mates.size(), a.wave])
				return
			e = a.coop.roll.values()[0]
			var fist: Node3D = mate.call().loose.get(2)
			var off: float = fist.global_position.distance_to(e.pieces[1].node.global_position) if fist and fist.visible else 9.0
			check(off < 0.28 and not mate.call().guns[0].get_child(-1).get_node("left").visible, "TWO sees the zombie in the fist of ONE (%.2f m from the neck), and only one hand on the gun" % off)
		await all_at("seen %d" % round)
		match round:
			0: # shot there
				if who == 1:
					e.hurt(999999, true)
				else:
					check(await until(func() -> bool: return not held.call(), 4), "TWO shoots the zombie, and the zombie is out of the hand of ONE")
			1: # taken away
				if who == 1:
					p.position = Vector3(e.position.x, 0, e.position.z - 1.2)
					p.rotation.y = PI
					await wait(0.3)
					await tap.call("use")
					check(await until(func() -> bool: return held.call() and a.coop.mine(e), 3), "TWO takes the zombie")
				else:
					check(await until(func() -> bool: return not held.call(), 5) and p.one.much < 1.01, "and ONE has the zombie no longer")
				await all_at("taken")
				await wait(1.0)
				check(held.call() == (who == 1) and a.coop.roll.size() == 1, "only one player holds the zombie (%s, %s)" % [p.holds.now(), a.coop.roll.values().map(func(z) -> String: return "%s of %d" % [z.kind, z.whose])])
				await all_at("only one holds the zombie")
				if who == 1:
					e.hurt(999999)
				p.position = Vector3(18, 0, 16 + who * 5)
				p.rotation.y = 0
			2: # kicked off
				if who == 0:
					await tap.call("melee")
					await wait(0.5)
					check(not held.call(), "ONE kicks the zombie off")
				else:
					var from: Vector3 = e.position
					check(await until(func() -> bool: return e.position.distance_to(from) > 2.5, 5), "and TWO sees the zombie fly")
				await all_at("kicked")
				if who == 0:
					e.hurt(999999)
		await until(func() -> bool: return a.coop.roll.is_empty(), 6)
		check(a.coop.roll.is_empty(), "the zombie is dead for both")
		await all_at("over %d" % round)
	# What's left in a hand
	var Club: GDScript = load("res://game/club.gd")
	var club: RefCounted
	for part: String in ["arm1", "head"]:
		if who == 0:
			club = Club.new(p, part, (4 * 4 + 2) * 8 + 4 + 1, p.camera.global_transform)
			await wait(0.8)
		await all_at("a club " + part)
		var m: Node3D = mate.call()
		var which: int = m.LOOSE.find(part.rstrip("1"))
		if who == 1:
			check(await until(func() -> bool: return m.loose.has(which) and m.loose[which].visible and m.loose[which].get_meta("code") == 149, 3), "TWO sees the %s in the hand of ONE" % part)
			var fist: Node3D = m.loose.get(2)
			check(fist and fist.visible and fist.global_position.distance_to(m.loose[which].global_position) < 0.4, "and the hand is on the limb")
		await all_at("seen " + part)
		if who == 0:
			club.code += 1
			club.dress(club.upper, part.rstrip("1"), club.code)
		else:
			check(await until(func() -> bool: return m.loose[which].get_meta("code") == 150, 3), "and that there's less of the limb now")
		await all_at("less " + part)
		if who == 0:
			p.holds.drop("club")
		else:
			check(await until(func() -> bool: return not m.loose[which].visible, 3), "and the limb is gone when ONE drops the limb")
		await all_at("gone " + part)
	# A brute's arm, that ONE shoots off and nails on
	var lying := func() -> Array: return get_nodes_in_group("arms").filter(func(b: Node) -> bool: return b.get_meta("arm").kind == "brute" and not b.is_queued_for_deletion())
	if who == 0:
		var big = put("brute", p.position + Vector3(0, 0, -7.0), 0, 0.0)
	check(await until(func() -> bool: return a.coop.roll.size() == 1, 5), "there's a brute")
	await all_at("a brute")
	if who == 0:
		await wait(0.3)
		var big = a.coop.roll.values()[0]
		big.sever(3, Vector3.UP * 2)
		big.lose(3)
	check(await until(func() -> bool: return lying.call().size() == 1, 5), "the brute's arm lies there for both")
	await all_at("the arm lies there")
	if who == 0:
		lying.call()[0].position = p.position + Vector3(0, 0.4, -1.2)
		await wait(0.2)
		var before := [lying.call().size(), p.holds.now(), p.fall.how, p.health]
		p.graft.takes(lying.call()[0])
		var began: String = p.graft.how
		check(await until(func() -> bool: return p.graft.how == "on", 6), "ONE nails the arm on (%s: %s, and %s, %s, %d)" % [before, began, p.holds.now(), p.fall.how, p.health])
		p.graft.wakes = 60
	else:
		check(await until(func() -> bool: return lying.call().is_empty() and mate.call().arm.has("upper"), 9), "and TWO can't have the arm any more")
	await all_at("the arm is on")
	await wait(0.6)
	if who == 1:
		var fist: Node3D = mate.call().loose.get(mate.call().LOOSE.find("graft lower"))
		check(fist != null and fist.visible and fist.get_child(0).mesh and fist.global_position.distance_to(mate.call().global_position + Vector3.UP) < 1.8, "TWO sees the arm on ONE")
	await all_at("seen on")
	if who == 0:
		for k in 3:
			p.graft.wear(Vector3.UP)
		await all_at("worn")
		await wait(0.5)
		p.graft.gone()
		a.coop.roll.values()[0].hurt(999999)
	else:
		var had: int = mate.call().arm.lower.cells.count(1) if mate.call().arm else 0
		await all_at("worn")
		check(await until(func() -> bool: return mate.call().arm.is_empty() or mate.call().arm.lower.cells.count(1) < had, 4), "with less of the arm after some blows")
		check(await until(func() -> bool: return mate.call().arm.is_empty(), 5), "and then the arm is gone")
	await all_at("no arm")
	# Shot at the shoulder: whatever is left up there, what falls is one arm, and the same one for both
	var same := 0
	var seen := []
	for round in 5:
		await until(func() -> bool: return a.coop.roll.is_empty(), 6)
		for b in get_nodes_in_group("arms"):
			b.remove_from_group("arms")
			b.queue_free()
		await all_at("nobody %d" % round)
		if who == 0:
			var e = put("runner", p.position + Vector3(0, 0, -7.0), 0, 0.0)
			e.health = 5000
			e.max_health = 5000
		await until(func() -> bool: return a.coop.roll.size() == 1, 5)
		var tag: int = a.coop.roll.keys()[0] if a.coop.roll else 0
		await all_at("a runner %d" % round)
		await wait(0.3)
		if who == 0:
			var e = a.coop.roll.values()[0]
			for k in 12:
				if e.pieces[8].has("gone"):
					break
				e.wound(3, Vector3(randf_range(-0.08, 0.08), e.pieces[3].size.y * randf_range(0.1, 0.4), randf_range(-0.08, 0.08)), 30)
				await wait(0.1)
		await wait(1.0)
		var all := get_nodes_in_group("arms").filter(func(b: Node) -> bool: return b.get_meta("arm").who == tag and b.get_meta("arm").i == 3)
		var fist: int = all[0].get_meta("arm").lower.cells.count(1) if all else -1
		if who == 0:
			for e in a.coop.roll.values():
				e.hurt(999999)
		same += int(all.size() == 1 and fist > 0)
		seen.append([all.size(), fist])
		await all_at("counted %d" % round)
	check(same >= 4, "an arm shot off at the shoulder lies there whole for both (%d of 5) %s" % [same, seen])
	# One that comes off you lies there for the other one too
	if who == 0:
		p.graft.puts_on_at_once("brute")
		await all_at("on again")
		await wait(0.4)
		p.graft.falls_off(Vector3.UP * 2)
	else:
		await all_at("on again")
	check(await until(func() -> bool: return lying.call().size() == 1, 5), "one that ONE tears off lies there for both")
	await all_at("torn off")

func wears_one() -> void:
	while not a or not a.coop or not a.coop.leads() or a.wave != 4:
		await wait(0.1)
	a.player.graft.puts_on_at_once("brute")
	a.player.graft.tells()

# F, F, F, F, as anybody does who sees a friend hang there.
var hammers := false
func hammer(tap: Callable) -> void:
	while hammers:
		await tap.call("use")
		await wait(0.12)

# ONE hangs from the edge, and TWO sees that, takes ONE by the wrist, pulls ONE up, or lets go.
func hangs() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	p.position = Vector3(18, 0, 20 + who)
	var mate := func(): return a.coop.mates.values()[0]
	var tap := func(key: String) -> void:
		Input.action_press(key)
		await frames(3)
		Input.action_release(key)
	var there: Array = p.edge.nearest()
	await wait(0.5)
	await all_at("begin")
	# Down with friends, a zombie still drags the player: first a friend has to get the zombie off the player.
	if who == 1:
		p.position = Vector3(26, 0, 20)
	await wait(0.5)
	if who == 0:
		a.spawn_enemy("walker")
		var e = a.coop.roll.values()[0]
		e.rising = 0.0
		e.position = p.position + Vector3(0, 0.05, -1.4)
		await wait(0.4)
		p.god = false
		p.health = 5
		p.safe = -1
		p.hurt(50, e.position)
		check(p.down and p.last.how == "drags", "ONE lies on the floor")
		check(await until(func() -> bool: return p.last.lead() != null, 6), "and a zombie has ONE by the ankle")
		var at: Vector3 = p.position
		check(await until(func() -> bool: return p.last.lead() == null, 20) and p.position.distance_to(at) > 0.3, "a zombie drags ONE, until TWO has shot the zombie (%.1f m)" % p.position.distance_to(at))
		check(await until(func() -> bool: return not p.down, 15) and p.last.how == "" and p.health == 40, "TWO gets ONE up")
		p.fall.how = ""
		p.god = true
	else:
		check(await until(func() -> bool: return mate.call().down, 12), "TWO sees ONE go down")
		var from: Vector3 = mate.call().global_position
		check(await until(func() -> bool: return mate.call().global_position.distance_to(from) > 0.8, 12), "and being dragged off")
		p.position = mate.call().global_position + Vector3(0, 0.05, 1.2)
		await wait(0.5)
		check(a.coop.helping == 0 and a.coop.words() and "DRAGGED" in a.coop.words()[0], "standing beside ONE doesn't help as long as the zombie has ONE, and TWO is told so (%.1f, %s)" % [a.coop.helping, a.coop.words()])
		for e in a.coop.roll.values():
			e.hurt(9999)
		await until(func() -> bool:
			p.position = mate.call().global_position + Vector3(0, 0.05, 1.2)
			return not mate.call().down, 15)
	await all_at("dragged")
	for round in 3:
		if who == 0:
			p.position = there[0]
			await wait(0.3)
			p.edge.grip = 1.0
			p.edge.goes(there[1], "blow")
			await wait(1.4)
			check(p.edge.hangs(), "ONE hangs there")
		else:
			p.position = there[0] - there[1].off * 1.0 + there[1].off.cross(Vector3.UP) * 0.2
			p.rotation.y = atan2(-there[1].off.x, -there[1].off.z)
			check(await until(func() -> bool: return mate.call().hanging, 5), "TWO knows")
			await wait(1.2)
			var m = mate.call()
			var head: Vector3 = m.parts[-1].global_position
			var out: float = (head - there[1].foot).dot(there[1].off)
			check(out > 0.4 and head.y < there[1].foot.y + there[1].high + 0.3 and m.parts[3].global_position.y < head.y - 0.7, "TWO sees ONE hanging outside the wall (%.2f m out)" % out)
			check("wrist" in p.grabs.tag(), "and what F does: %s" % p.grabs.tag())
		await all_at("hangs %d" % round)
		match round:
			0: # up you come
				if who == 1:
					await tap.call("use")
					check(await until(func() -> bool: return p.edge.helping != null, 2), "TWO takes the wrist of ONE")
					hammers = true
					hammer(tap)
					var off := 9.0
					for k in 90:
						await physics_frame
						off = minf(off, p.limbs.palm.global_position.distance_to(p.edge.helping.from_friend()) if p.edge.helping else 9.0)
						if off < 0.2:
							break
					check(off < 0.25 and p.holds.one_hand() and p.holds.can_you(p.holds.SHOOT), "and really has the wrist, with the other hand free (%.2f m)" % off)
					check(await until(func() -> bool: return p.edge.helping == null or p.edge.helping.gone >= 0, 5) and p.edge.helping == null and not mate.call().hanging, "until ONE is up, however much TWO hammers F")
					hammers = false
					check("wrist_lock" in a.heard and "friend_heave" in a.heard, "the grip closes and TWO strains to lift ONE")
				else:
					check(await until(func() -> bool: return p.edge.by >= 0, 5), "ONE feels the hand")
					check(await until(func() -> bool: return p.edge.how == "", 4) and p.is_on_floor(), "and is on the roof again")
			1: # or down you go
				if who == 1:
					await tap.call("use")
					await wait(0.3)
					Input.action_press("use")
					await wait(0.6)
					check(p.edge.helping != null and p.edge.helping.gone < 0 and p.limbs.grips, "TWO still has ONE while F is only down for a moment")
					check(await until(func() -> bool: return p.edge.helping == null or p.edge.helping.gone >= 0, 1.2) and p.edge.helping != null and not p.limbs.grips, "keep F down, and TWO opens that hand")
					Input.action_release("use")
					check("grip_opens" in a.heard and "wrist_gone" in a.heard and a.heard.grip_opens < a.heard.wrist_gone, "TWO hears the warning before releasing ONE")
					var high: float = mate.call().parts[-1].global_position.y
					await wait(1.0)
					check(mate.call().parts[-1].global_position.y < high - 2 and p.camera.rotation.x < -0.5, "and looks after ONE, on the way down (%.1f m, %.2f, %s)" % [high - mate.call().parts[-1].global_position.y, p.camera.rotation.x, p.edge.helping])
					check(await until(func() -> bool: return p.edge.helping == null, 2), "and gets up again")
					check(await until(func() -> bool: return mate.call().parts[-1].global_position.y < there[1].foot.y - 3, 5) and get_nodes_in_group("cradles").size() == 1, "and sees ONE hanging from what's left of a cradle, far below")
					await wait(0.8)
					var m2 = mate.call()
					var said := "%s, %s, %s from you, before you %.1f" % [p.grabs.tag(), m2.hanging, (m2.global_position - p.global_position).snappedf(0.1), (m2.global_position - p.global_position).dot(-p.basis.z)]
					hammers = true
					hammer(tap)
					check(await until(func() -> bool: return p.edge.helping != null, 2) and p.limbs.palm.global_position.y > there[1].foot.y - 1, "TWO has the rope (%s, hand %.1f)" % [said, p.limbs.palm.global_position.y - there[1].foot.y])
					check(await until(func() -> bool: return p.edge.helping == null or p.edge.helping.gone >= 0, 12) and p.edge.helping == null and not mate.call().hanging, "and hauls until ONE is up, hammering F all the while")
					hammers = false
				else:
					check(await until(func() -> bool: return p.last.sunk > 4, 5) and p.edge.hangs(), "ONE falls onto a cradle, and hangs from the cradle's rope")
					check(await until(func() -> bool: return p.last.pullers.size() == 1, 6), "a friend has the other end")
					check(await until(func() -> bool: return p.edge.how == "", 12) and a.is_roof(p.position) and p.last.sunk == 0, "and ONE is up")
					p.edge.grip = 1.0
					p.edge.goes(there[1], "blow") # and once more, with nobody there
					await wait(1.4)
					p.god = false
					p.health = 100
					p.edge.grip = 0.0
					check(await until(func() -> bool: return p.last.sunk > 4, 5), "down there again")
					p.edge.grip = 0.0
					check(await until(func() -> bool: return p.down, 6) and p.last.how == "" and not a.over and p.edge.how == "", "nobody comes, and you're down until the next floor, but nobody drags you")
					p.get_up(100)
					p.fall.how = ""
					p.god = true
			2: # torn away
				if who == 1:
					await tap.call("use")
					await wait(0.5)
					p.fall.how = ""
					p.holds.take("rope", RefCounted.new())
					p.holds.on.clear()
					check(p.edge.helping == null, "something tears TWO away")
				else:
					check(await until(func() -> bool: return p.edge.by >= 0, 5), "ONE is held")
					await until(func() -> bool: return p.edge.by < 0, 5)
					check(p.edge.hangs() and p.edge.grip > 0.2, "and has the stone in time")
					await wait(0.3)
					p.edge.ends()
					p.position = there[0] - there[1].off * 2
		await all_at("over %d" % round)
	# F while ONE is still on the way over: TWO's hand is there when ONE lands
	if who == 1:
		await until(func() -> bool: return not mate.call().hanging, 5)
	await all_at("again")
	if who == 0:
		p.position = there[0]
		p.edge.steady = 0.0
		p.edge.grip = 1.0
		await wait(0.6)
		p.edge.goes(there[1], "push")
		check(await until(func() -> bool: return p.edge.by >= 0, 4), "a friend has ONE as soon as ONE hangs there")
		check(await until(func() -> bool: return p.edge.how == "", 4) and p.is_on_floor(), "and pulls ONE up")
	else:
		p.position = there[0] - there[1].off * 1.0
		check(await until(func() -> bool: return mate.call().hanging, 6), "TWO sees ONE go over")
		var next := [0] # by the clock: a busy machine makes two physics steps for each picture, and may skip every step with a round number
		await until(func() -> bool: # again and again, as a player would, because ONE may still be out of reach
			if p.edge.helping == null and Time.get_ticks_msec() >= next[0]:
				next[0] = Time.get_ticks_msec() + 170
				p.position = there[0] - there[1].off * 1.0
				p.rotation.y = atan2(-there[1].off.x, -there[1].off.z) # what happened before leaves TWO turned any way, and F only takes what's in front
				tap.call("use")
			return p.edge.helping != null, 2)
		check(p.edge.helping != null and await until(func() -> bool: return p.edge.helping == null or p.edge.helping.sure, 2) and p.edge.helping != null, "and ONE knows about that hand (%s, ONE hangs: %s, %.1f m away, %s)" % ["a hand" if p.edge.helping else "no hand", mate.call().hanging, mate.call().global_position.distance_to(p.position), [p.holds.on.keys(), p.fall.how, p.edge.how, p.is_on_floor(), a.hud.signs.kind]])
		check(await until(func() -> bool: return p.edge.helping == null, 6), "until ONE is up again")
	await all_at("caught")
	# Nobody hunts you while you're in the menu
	if who == 0:
		p.god = false
		p.health = 100
		p.position = there[0]
		await wait(0.3)
		p.edge.goes(there[1], "blow")
		await wait(1.0)
		var e = put("walker", p.edge.inside(0.3) - there[1].off * 0.8, 0)
		await until(func() -> bool: return p.edge.above.any(func(w) -> bool: return w.mood == "looms"), 8)
		var grip: float = p.edge.grip
		var health: int = p.health
		a.hud.console.show()
		await wait(3)
		check(p.edge.hangs() and p.edge.grip > grip - 0.01 and p.health >= health and p.edge.above.is_empty(), "in the menu you hang there and nothing happens to you (%.2f, %.2f, %d, %d, %d)" % [grip, p.edge.grip, health, p.health, p.edge.above.size()])
		a.hud.console.hide()
		p.god = true
		p.edge.ends()
		e.hurt(9999)
	await all_at("menu")
	# Nobody left standing: everybody falls, and one window is enough for all of you.
	if who == 0:
		a.go_to_floor(2)
	check(await until(func() -> bool: return a.wave == 2, 8), "on the second floor")
	a.timer = INF
	await wait(1.0)
	await all_at("second")
	for e in a.coop.roll.values():
		e.hurt(9999)
	p.god = false
	a.to_spawn = 5
	p.last.lies_there()
	check(await until(func() -> bool: return p.last.together, 10) and p.last.how == "swept" and p.last.lies(), "nobody is left standing, and the zombies have both players")
	check(await until(func() -> bool: return p.last.how == "falls", 6) and not a.over and not p.down, "and fall")
	await wait(0.8)
	var other = mate.call()
	var apart: Vector3 = other.parts[-1].global_position - p.edge.eyes
	check(other.aloft == 2 and absf(apart.dot(p.last.along)) > 1.2 and apart.length() < 5, "side by side: near enough to see each other, and not inside each other %s" % [apart.snappedf(0.1)])
	if who == 0: # the other one only watches
		await wait(0.5)
		p.rotation.y = atan2(p.last.off.x, p.last.off.z)
		p.edge.turned = 1.0
		Input.action_press("forward")
		Input.action_press("use")
	check(await until(func() -> bool: return a.wave == 1 or a.over, 12) and not a.over, "one player gets in, and the other player too")
	Input.action_release("forward")
	Input.action_release("use")
	await wait(1.0)
	check(a.is_dark() and a.next == null and p.edge.how == "" and p.health > 0 and not p.last.together and a.is_roof(p.position), "one floor down, in the dark, both of you (%s, %d health)" % [p.edge.how, p.health])
	check(a.coop.mates.values()[0].global_position.distance_to(p.position) < 14, "together")
	await all_at("below")
	p.god = true
	await until(func() -> bool: return p.fall.how == "" and a.next and absf(a.next.position.y - 6) < 0.1 and a.steps.size() > 0 and a.steps[-1].visible, 26)
	check(a.next != null, "the stairs come down for both")
	var up: Rect2 = a.stairwell(1)
	p.position = Vector3(up.get_center().x + who - 0.5, 6.05, up.end.y + 1.4 if a.stairs_of(1).up > 0 else up.position.y - 1.4)
	check(await until(func() -> bool: return a.wave == 2, 12) and a.level.position.y > 5, "and up again")
	a.timer = INF
	a.to_spawn = 5
	await wait(1.5)
	check(a.coop.roll.values().all(func(e) -> bool: return e.position.y > 3), "with nobody from down there")
	for e in a.coop.roll.values():
		e.hurt(9999)
	await all_at("up again")
	there = p.edge.nearest()
	# A player who's gone leaves nobody hanging by the hand
	if who == 0:
		p.position = there[0]
		await wait(0.3)
		p.edge.goes(there[1], "blow")
		check(await until(func() -> bool: return p.edge.by >= 0, 8), "once more")
		a.coop.mates.values()[0].hide()
		a.coop.end()
		check(await until(func() -> bool: return p.edge.by < 0, 3) and p.edge.how != "falls", "and if the line breaks you have the stone")
	else:
		await until(func() -> bool: return mate.call().hanging, 5)
		await wait(1.6)
		p.position = there[0] - there[1].off * 1.0
		await wait(0.2)
		await tap.call("use")
		check(p.edge.helping != null, "TWO has ONE again: %s, %s, %.1f m" % [p.holds.now(), p.grabs.tag(), mate.call().global_position.distance_to(p.position)])
		await wait(1.0)
	await all_at("end")

# ONE has an arm in the mystery box: TWO sees that, sees what moves in there, can't use the box, and pulls ONE out by the collar.
func reach() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	# At the gunsmith's, the wall of each player is about that player's gun, and about what that player has paid for
	var smith: Node3D = a.yard.stand("bench", "", Vector3(18, 0, 12), 0.0, 0.0)
	p.guns.assign([a.Guns.make("rifle", 0, ["bayonet", ""][who])])
	p.loadout.equip(0)
	check(await until(func() -> bool: return smith.racks.size() == 10 and a.coop.mates.values()[0].held.contains("rifle"), 8), "both have a rifle, and a wall full of parts")
	await all_at("at the wall")
	await wait(0.4)
	var spike: Dictionary = smith.racks.filter(func(r: Dictionary) -> bool: return r.id == "bayonet")[0]
	check([spike.gun.visible, spike.price.visible, spike.tick.visible] == [[false, false, true], [true, true, false]][who], "what ONE has bought is gone from the wall of ONE, and still hangs on the wall of TWO, with a price")
	await all_at("seen the wall")
	smith.free()
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)
	var box: Node3D = a.yard.stand("box", "", Vector3(18, 0, 12), 0.0, 0.0)
	p.position = Vector3(18.1, 0, 13.5 + who * 6)
	p.rotation.y = 0
	var mate := func(): return a.coop.mates.values()[0]
	await wait(1.4)
	await until(func() -> bool: return box.position.y > -0.01, 5) # the box comes up out of the floor
	await all_at("begin")
	a.cash = 2000
	for round in 2:
		if who == 0:
			for k in 4: # until the game notices the key
				Input.action_press("use")
				if await until(func() -> bool: return p.reach.how == "in", 1):
					break
				Input.action_release("use")
				await wait(0.3)
			a.timer = INF
			p.reach.dark.wait = 1e6
			p.reach.dark.wakes = 1e6
			await wait(0.6)
			p.reach.deep = 0.5
			await wait(0.6)
		await all_at("in %d" % round)
		if who == 1:
			var fist: Node3D = mate.call().loose.get(2)
			check(await until(func() -> bool: return mate.call().reaches, 3) and fist and fist.visible and box.to_local(fist.global_position).z < 0.4 and absf(box.to_local(fist.global_position).x - 0.21) < 0.25, "TWO sees the arm of ONE in the box")
			check(not box.prompt().begins_with("[F]"), "and can't put another one in there (%s)" % box.prompt())
		await all_at("seen %d" % round)
		if round == 0:
			if who == 0:
				p.reach.dark.chased = {what = "steel", id = "tesla", level = 0}
				p.reach.dark.chase_at = 0.0
				p.reach.dark.wait = 0.0
				await frames(3)
				p.reach.dark.left = 1e6
			check(await until(func() -> bool: return box.hole.what == "steel" and box.hole.glow != Color.BLACK, 3), "both see the light in the cracks")
			await all_at("light")
			var hands: int = Coop.Mate.out_of_the_box({what = "steel", id = "tesla", level = 0})
			if who == 1:
				p.position = Vector3(18.4, 0, 14.1)
				p.rotation.y = 0
				await wait(0.4)
				check(p.grabs.what == "collar", "TWO could take ONE by the collar (%s)" % p.grabs.what)
				Input.action_press("use")
				await frames(2)
				Input.action_release("use")
				check(await until(func() -> bool: return mate.call().loose.has(hands) and mate.call().loose[hands].visible, 4), "and out comes the arm, with what ONE had in there")
				check(await until(func() -> bool: return mate.call().held.begins_with("tesla"), 5) and p.guns.all(func(g) -> bool: return g.id != "tesla"), "and the gun belongs to ONE")
				check(await until(func() -> bool: return p.holds.now().is_empty() and p.reach.collar == null, 2), "and TWO has both hands again")
				p.position = Vector3(18.1, 0, 19.5)
			else:
				check(await until(func() -> bool: return p.weapon().id == "tesla", 6), "ONE has the gun")
				Input.action_release("use")
				p.position = Vector3(18.1, 0, 13.5)
			await all_at("out")
			await wait(0.5)
			continue
		if who == 0: # the thing in the box holds a breath
			p.reach.dark.chased = {what = "steel", id = "tesla", level = 0}
			p.reach.dark.chase_at = 0.0
			p.reach.dark.wait = 0.0
			p.reach.dark.holds_on = true
			await frames(3)
			p.reach.dark.wakes = 0.0
			await frames(3)
			p.reach.dark.breath = 1e6
		check(await until(func() -> bool: return box.hole.hushed, 3), "both see the thing in the box hold a breath")
		await all_at("hushed")
		if who == 0: # and then ONE is gone, just like that
			a.coop.end()
			await wait(0.5)
			check(p.reach.how == "in" and a.coop == null, "ONE goes on alone")
			Input.action_release("use")
		else:
			check(await until(func() -> bool: return a.coop == null, 12), "ONE is gone, and as ONE was the host, TWO goes on alone")
			check(box.prompt().begins_with("[F]"), "and the box doesn't think there's still an arm inside (%s)" % box.prompt())
			check(await until(func() -> bool: return not box.hole.hushed and box.hole.what == "", 3), "and doesn't go on as if there were")
	await all_at("end")
# Up on the edge, pushed by a friend, and all the way down: both of you see the same car blink.
func over() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	p.position = Vector3(16 + who * 4, 0, 14)
	var st = a.city.street
	check(await until(func() -> bool: return a.coop.roll.is_empty(), 8), "nobody's there yet")
	var rims := []
	for at: Vector2i in a.map:
		if a.map[at] == "." and a.map.get(at + Vector2i.UP, " ") == " " and not a.Floors.kept_clear(at, 1):
			rims.append(a.cell_center(at.x, at.y) + Vector3(0, 0, -0.3))
	check(rims.size() > 5, "there's an edge")
	a.coop.think = INF # nobody hands a zombie over, or the wrong machine pushes the zombie
	await all_at("begin")
	for k in 5: # whose zombie, and who sends the zombie over: 0 the same player, 1 a friend's push, 2 a friend's shot, 3 nobody, 4 the zombie is on the arm of ONE and TWO shoots the zombie off the arm
		var whose := k % 2
		if who == 0:
			var e = put("walker", rims[k + 1], whose, 0.0)
		await until(func() -> bool: return a.coop.roll.size() == 1, 5)
		var e = a.coop.roll.values()[0]
		e.speed = 0
		e.attack = 99
		e.max_health = 100
		e.health = 100
		e.told = 100
		await all_at("put %d" % k)
		await wait(0.3)
		var gone: int = st.fell
		var zombie_tag: int = e.tag
		if who == whose:
			e.rotation.y = PI if k != 1 else 0.0 # backwards, or belly down
			e.stagger(Vector3.FORWARD, 6)
			check(e.upset != null, "the zombie is up on the edge")
			e.upset.saves = false
			e.upset.time = 2.5 if k == 3 else 5.0 # nobody helps the third zombie over: long enough for both players to see that zombie first
		await wait(0.9)
		await until(func() -> bool: return is_instance_valid(e) and e.position.y > (0.8 if k != 1 else 0.5), 1)
		check(is_instance_valid(e) and e.position.y > (0.8 if k != 1 else 0.5), "both see the zombie up there (zombie %d of player %d, %s)" % [k, whose + 1, "%.1f m, %s, %s" % [e.position.y, e.upset.mood if e.upset else "not on the edge", "%d health" % e.health] if is_instance_valid(e) else "gone, %d fell" % (st.fell - gone)])
		await all_at("up %d" % k)
		var cash: int = a.cash
		if k == 0 and who == 0 or k == 1 and who == 0:
			var had: float = e.position.y
			e.stagger(Vector3.FORWARD, 8)
			await physics_frame
			check(e.upset != null and absf(e.position.y - had) < 0.3, "the zombie goes from where the zombie hangs (%.1f and %.1f m)" % [had, e.position.y])
		elif k == 2 and who == 1:
			e.hurt(10)
			await physics_frame
			check(e.upset != null and e.upset.mood == "tips", "a friend's shot is enough (%s)" % (e.upset.mood if e.upset else "not up there"))
		elif k == 4 and who == 0:
			p.position = rims[k + 1] + Vector3(0, 0, 0.9)
			e.upset.grabs(p)
			await wait(0.8)
			check(p.holds.has("sleeve"), "the zombie has hold of ONE")
			await all_at("arm")
			check(await until(func() -> bool: return not p.holds.has("sleeve"), 4) and p.dragged == Vector3.ZERO and not p.limbs.place.is_valid(), "and lets go when TWO shoots the zombie")
		elif k == 4:
			await all_at("arm")
			await wait(0.4)
			check(e.position.y < 0.2, "TWO sees the zombie hang from the arm of ONE (%.1f m)" % e.position.y)
			e.hurt(10)
		check(await until(func() -> bool: return a.coop.roll.is_empty(), 8), "and the zombie is gone for both")
		await wait(0.3)
		var ledge: bool = a.debt.climbing.any(func(r) -> bool: return r.tag == zombie_tag and r.held) # the zombie caught a ledge on the way
		check(st.fell == gone + int(not ledge), "both see the zombie fall, once (%d%s)" % [st.fell - gone, ", the zombie holds on to a ledge" if ledge else ""])
		if k == 1:
			check((a.cash > cash) == (who == 0), "the player who pushed the zombie is paid for the zombie (%d)" % (a.cash - cash))
		await until(func() -> bool: return st.falling.is_empty(), 12)
		await wait(0.3)
		await all_at("down %d" % k)
	FileAccess.open(notes + "/%d.street" % who, FileAccess.WRITE).store_string(var_to_str(st.broken()))
	await all_at("street")
	var one: Array = str_to_var(FileAccess.get_file_as_string(notes + "/0.street"))
	var two: Array = str_to_var(FileAccess.get_file_as_string(notes + "/1.street"))
	check(one == two and one.size() > 0, "and the same cars blink for both (%s and %s)" % [one, two])
	# A blow that goes on without the player, on the other player's screen
	if who == 0:
		var e = put("runner", Vector3(16, 0, 15.6), 0)
		e.max_health = 1000
		e.health = 1000
		p.position = Vector3(16, 0, 14)
		p.velocity = Vector3.ZERO
		e.rotation.y = 0
		e.sees = true
		await wait(0.1)
		e.attack = 0
		await until(func() -> bool: return e.strike < e.wind_up and e.wind_up + 0.06 - e.strike < 0.15, 4)
		p.dodge(Vector2.RIGHT)
		check(e.upset != null, "ONE slips past a runner")
	else:
		var flew := func() -> bool: return not a.coop.roll.is_empty() and a.coop.roll.values()[0].position.z < 11
		check(await until(flew, 12), "and TWO sees the runner fly by")
	await wait(3)
	await same("after that")

# Carriers, the zombies who wear what the player wants: there's one of each for all players.
func brings() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	a.carriers.came = true
	var p = a.player
	p.god = true
	p.position = Vector3(16 + who * 4, 0, 19)
	p.rotation.y = 0
	var mate := func(): return a.coop.mates.values()[0]
	var one := func(): return a.coop.roll.values()[0] if a.coop.roll else null
	var bring := func(what: String) -> void:
		if who == 0:
			a.carriers.asked = what
			a.spawn_enemy()
		check(await until(func() -> bool: return one.call() != null and one.call().gear != null, 6) and one.call().gear.what == what, "both see who has the %s" % what)
		var e = one.call()
		if a.coop.mine(e): # the machine that moves the carrier puts the carrier there
			e.vaults = Vector3.ZERO
			e.rising = 0
			e.speed = 0
			e.ground = 0.0
			e.position = Vector3(18, 0, 9)
			e.attack = INF
		check(await until(func() -> bool: return e.position.distance_to(Vector3(18, 0, 9)) < 1.5, 5), "and where the carrier is")
	var tell_place := func(at: String, where: Vector3) -> float: # the distance between the places where the two players see a warhead or a prize
		FileAccess.open(notes + "/%d.%s" % [who, at], FileAccess.WRITE).store_string(var_to_str(where))
		await all_at(at)
		await wait(0.1)
		return where.distance_to(str_to_var(FileAccess.get_file_as_string(notes + "/%d.%s" % [1 - who, at])))
	await all_at("begin")
	# The warhead: TWO kills the carrier, kicks the warhead, and shoots the warhead
	await bring.call("bomb")
	await all_at("bomb")
	if who == 1:
		one.call().hurt(99999, true)
	check(await until(func() -> bool: return get_nodes_in_group("warheads").size() == 1, 5), "the warhead falls off for both")
	var w = get_first_node_in_group("warheads")
	await wait(1)
	await until(func() -> bool: return w.linear_velocity.length() < 0.1, 6)
	await wait(1.5)
	var off: float = await tell_place.call("lies", w.position)
	check(off < 0.5 and a.coop.roll.is_empty(), "and lies in the same place (%.2f m apart)" % off)
	var was: Vector3 = w.position
	if who == 1:
		p.rotation.y = PI # away from the edge
		a.carriers.kick_bomb(w, false)
		p.rotation.y = 0
	await wait(1)
	await until(func() -> bool: return w.linear_velocity.length() < 0.1, 6)
	await wait(1.5)
	off = await tell_place.call("kicked", w.position)
	check(w.position.distance_to(was) > 0.8 and off < 0.5, "TWO rolls the warhead, and ONE sees where the warhead goes (%.1f m, %.2f apart)" % [w.position.distance_to(was), off])
	if who == 1:
		w.shot()
	check(await until(func() -> bool: return a.city.kaboom.since < 1, 5), "TWO hits the warhead, and the warhead takes off for both")
	await wait(0.6)
	check(a.city.kaboom.count == 1 and get_nodes_in_group("warheads").is_empty(), "one KABOOM for all")
	off = await tell_place.call("way", a.city.kaboom.way)
	check(off < 0.01, "from the same side")
	await wait(14)
	p.fall.how = ""
	a.city.kaboom.since = 99
	p.position = Vector3(16 + who * 4, 0, 19)
	await all_at("calm")
	# The dead carrier wears no warhead any more, on nobody's screen, or the warhead would go off a second time
	var bare := func(e) -> bool: return not is_instance_valid(e) or e.gear == null and e.pieces.all(func(piece) -> bool: return piece.has("gone") or not piece.has("gear"))
	await bring.call("bomb")
	var carrier = one.call()
	await all_at("cracks")
	if who == 1:
		carrier.gear.split = true
		carrier.gear.act = 0.6
		carrier.gear.cracks(true)
	check(await until(func() -> bool: return a.coop.roll.is_empty(), 5), "the carrier cracks the warhead, and is dead for both")
	await wait(1)
	check(bare.call(carrier) and get_nodes_in_group("warheads").is_empty() and a.city.kaboom.count == 1, "nothing of the warhead is left on the carrier, and there was no KABOOM (%s, %d, %d)" % [is_instance_valid(carrier) and [carrier.gear, carrier.pieces.slice(11).map(func(piece) -> bool: return piece.has("gone")), carrier.pieces.size()], get_node_count_in_group("warheads"), a.city.kaboom.count])
	if is_instance_valid(carrier) and carrier.pieces.size() > 11:
		carrier.wound(11, Vector3.ZERO, 30)
	await wait(1)
	check(a.city.kaboom.count == 1 and get_nodes_in_group("warheads").is_empty(), "shooting at the dead one doesn't change that")
	await all_at("cracked")
	await bring.call("bomb")
	carrier = one.call()
	await all_at("on the carrier's back")
	if who == 1:
		carrier.wound(11, Vector3.ZERO, 30)
	check(await until(func() -> bool: return a.city.kaboom.count == 2, 5), "TWO hits the warhead on the carrier's back, and there's one KABOOM for both")
	check(bare.call(carrier) and get_nodes_in_group("warheads").is_empty() and a.carriers.loose.is_empty(), "and no second bomb is left on the carrier")
	await wait(14)
	check(a.city.kaboom.count == 2, "nor does one go off later")
	p.fall.how = ""
	a.city.kaboom.since = 99
	p.position = Vector3(16 + who * 4, 0, 19)
	for e in get_nodes_in_group("bodies"):
		e.free()
	await all_at("calm again")
	# The belts: ONE hits the belts
	await bring.call("ammo")
	await all_at("ammo")
	if who == 0:
		one.call().wound(11, Vector3(0, 0, -0.2), 30)
	check(await until(func() -> bool: return a.carriers.cooking.size() == 1, 4), "the carrier's belts go off for both")
	check(await until(func() -> bool: return get_nodes_in_group("piles").size() == 1 and a.coop.roll.is_empty(), 6) and get_first_node_in_group("piles").share == 0.5, "and half of the ammo is left for each")
	await wait(1)
	for g in p.guns:
		g.ammo = 0
		g.reserve = 0
	p.position = get_first_node_in_group("piles").things[0].position * Vector3(1, 0, 1)
	check(await until(func() -> bool: return p.weapon().ammo > 0, 3), "each player takes one half")
	p.position = Vector3(16 + who * 4, 0, 19)
	await all_at("full")
	# The axe: TWO pulls the axe out
	await bring.call("axe")
	await all_at("axe")
	if who == 1:
		p.position = one.call().position * Vector3(1, 0, 1) + Vector3(0, 0, 1.7)
		p.rotation.y = 0
		await wait(0.2)
		Input.action_press("use")
		await frames(2)
		Input.action_release("use")
		check(await until(func() -> bool: return p.axe and p.axe.loose, 3), "TWO pulls the axe out")
	carrier = one.call()
	check(await until(func() -> bool: return a.coop.roll.is_empty(), 5), "and the carrier is dead for both")
	await wait(0.6)
	check(bare.call(carrier), "without an axe in the head")
	if who == 0:
		var friend_axe: Node3D = mate.call().loose.get(mate.call().LOOSE.find("axe"))
		check(friend_axe and friend_axe.visible and friend_axe.global_position.distance_to(mate.call().global_position) < 2.2 and get_node_count_in_group("axes") == 0, "ONE sees the axe in TWO's hand")
	await all_at("seen")
	if who == 1:
		p.axe.drops()
	check(await until(func() -> bool: return get_nodes_in_group("axes").size() == 1, 4), "TWO loses the axe, and the axe lies there for both")
	await wait(1.5)
	await all_at("both")
	a.carriers.wants(get_first_node_in_group("axes")) # at the same moment
	await until(func() -> bool: return get_nodes_in_group("axes").is_empty(), 3)
	await wait(0.5)
	var has: float = await tell_place.call("has", Vector3.UP * float(p.axe != null))
	check(has > 0.5 and get_nodes_in_group("axes").is_empty(), "both want the axe, and one player has the axe")
	if p.axe:
		p.axe.bites = 13
		p.axe.drops()
	await until(func() -> bool: return get_nodes_in_group("axes").size() == 1, 3)
	await all_at("gone")
	for loose_axe in get_nodes_in_group("axes"):
		a.carriers.gone(loose_axe)
		loose_axe.queue_free()
	# Both pull at the same one
	await bring.call("axe")
	p.position = one.call().position * Vector3(1, 0, 1) + Vector3(0.7 - who * 1.4, 0, 1.5)
	p.rotation.y = 0
	await wait(0.4)
	await all_at("both pull")
	p.rotation.y = atan2(p.position.x - one.call().position.x, p.position.z - one.call().position.z)
	p.grabs.take_axe(one.call())
	check(p.axe != null, "both have hold of the axe")
	await until(func() -> bool: return a.coop.roll.is_empty(), 5)
	await wait(1.2)
	has = await tell_place.call("pulled", Vector3.UP * float(p.axe != null))
	check(has > 0.5 and get_nodes_in_group("axes").is_empty(), "and only one player has an axe")
	if p.axe:
		p.axe.drops()
	await until(func() -> bool: return get_nodes_in_group("axes").size() == 1, 3)
	await all_at("put down")
	# What sticks in a boss
	if who == 0:
		a.wave = 5
		a.boss = put("boss", Vector3(18, 0, 6), 0)
		a.carriers.arm(a.boss)
	check(await until(func() -> bool: return is_instance_valid(a.carriers.prize) and a.carriers.prize.on != null, 5), "both see what sticks in the boss")
	await wait(0.5)
	var ids: float = await tell_place.call("which", Vector3.UP * a.Guns.ALL.keys().find(a.carriers.prize.weapon))
	check(ids < 0.1, "the same thing (%s)" % a.carriers.prize.weapon)
	if who == 0:
		a.boss.health = a.boss.max_health / 4
	check(await until(func() -> bool: return a.carriers.prize.lying, 8), "the prize is torn out")
	off = await tell_place.call("torn", a.carriers.prize.global_position)
	check(off < 0.1, "and falls in the same place (%.2f)" % off)
	var id: String = a.carriers.prize.weapon
	a.carriers.wants(a.carriers.prize)
	await until(func() -> bool: return not is_instance_valid(a.carriers.prize), 3)
	has = await tell_place.call("yours", Vector3.UP * float(not p.loadout.owned(id).is_empty()))
	check(has > 0.5 and not is_instance_valid(a.carriers.prize), "both want the prize, and only one player gets the prize")
	await all_at("end")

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
	# One Pack-a-Punch for both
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

# ONE has fallen, and is one floor down in the dark when TWO comes.
func fallen() -> void:
	if who == 0:
		a = load("res://game/arena.tscn").instantiate()
		a.need_mouse = false
		a.tower_seed = 77
		a.Gore.at_once = true
		root.add_child(a)
		current_scene = a
		await frames(3)
		await until(func() -> bool: return a.coop.leads(), 10)
		a.go_to_floor(3)
		a.timer = INF
		for i in 4:
			var e = put("walker", a.by_stairs(i * 1.2, 6), 0)
			await wait(0.2)
			e.hurt(9999)
		await wait(2.5)
		a.go_to_floor(4)
		a.timer = INF
		var p = a.player
		var there: Array = p.edge.nearest()
		p.position = there[0]
		p.god = false
		p.health = 90
		p.edge.goes(there[1], "blow")
		await until(func() -> bool: return p.edge.how == "hangs", 4)
		p.edge.lets_go()
		Input.action_press("forward")
		Input.action_press("use")
		check(await until(func() -> bool: return a.wave == 3 or a.over, 9) and not a.over and a.is_dark(), "ONE falls, alone, and is one floor down")
		FileAccess.open(notes + "/0.down", FileAccess.WRITE).close()
		Input.action_release("forward")
		Input.action_release("use")
		p.god = true
		check(await until(func() -> bool: return a.coop.mates.size() == 1, 25), "a friend comes")
	else:
		await until(func() -> bool: return FileAccess.file_exists(notes + "/0.down"), 40) # never by the clock: on a busy machine ONE was still on the fourth floor after 14 seconds
		await enter_room(false)
		a.player.god = true
	await all_at("in the dark")
	check(a.wave == 3 and a.is_dark() and a.level.position.y == 12, "both are down there, and the floor is dark for both (%d, %s)" % [a.wave, a.is_dark()])
	check(get_nodes_in_group("shops").all(func(s) -> bool: return s.waits or not a.level.is_ancestor_of(s)) and a.yard.coffins.is_empty(), "with nothing for sale and nothing to win for the player who came")
	check(a.Mason.site_of(a.level).note.size() > 0 and a.player.last.fallen <= 1, "the floor is the floor ONE had left")
	check(await until(func() -> bool: return a.next != null, 24), "the stairs come down for both")
	await wait(2.5)
	check(absf(a.next.position.y - 18) < 0.1, "from where the stairs belong")
	await all_at("the stairs")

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

func down() -> void:
	await in_order([0, 1])
	await enter_room()
	var p = a.player
	var c = a.coop
	await empty_floor()
	p.position = Vector3(12 + who * 8, 0, 14)
	await wait(0.5)
	a.to_spawn = 0 # with no zombie left who could drag the player off (the part "hangs" tests that)
	a.alive = 0
	if who == 0:
		p.add_perk("feet")
		p.add_perk("deep")
		p.hurt(500, p.position + Vector3.FORWARD)
		check(p.down and not a.over and p.perks == ["deep"], "without health you're down, and the game isn't over, but your sodas are gone %s" % [p.perks])
		await wait(4)
		check(p.fall.armed() and p.camera.global_position.y < 0.6, "you lie on your back, with your gun up (%.2f m)" % p.camera.global_position.y)
		p.hurt(50, p.position)
		await wait(1)
		check(p.down and c.helped == 0, "nobody helps you from far away")
	else:
		check(await until(func() -> bool: return c.mates.has(0) and c.mates[0].down, 5), "you see that your friend is down")
		await wait(4)
		check(c.mates[0].parts[-1].global_position.y < 0.7, "lying on the floor (%.2f m)" % c.mates[0].parts[-1].global_position.y)
	await all_at("lying")
	if who == 1:
		p.position = c.mates[0].global_position + Vector3(1.2, 0, 0)
	check(await until(func() -> bool: return c.helped > 0.5 if who == 0 else c.helping > 0.5, 5), "a friend helps")
	check(await until(func() -> bool: return not p.down if who == 0 else not c.mates[0].down, 5), "and the player gets up")
	check(p.health > 0, "with some health (%d)" % p.health)
	await wait(4)
	check(absf(p.camera.global_position.y - 1.6) < 0.15, "and stand (%.2f m)" % p.camera.global_position.y)
	await all_at("up again")
	# A player can't walk through a friend, and sprinting into a friend knocks the friend over
	p.god = false
	p.health = 100
	p.safe = 0
	for sprints in [false, true]:
		p.position = Vector3(12, 0, 14) if who == 0 else Vector3(12, 0, 20)
		p.velocity = Vector3.ZERO
		p.rotation.y = 0 # TWO looks at ONE
		p.camera.rotation = Vector3.ZERO
		p.stamina = 1.0
		await wait(0.7)
		await all_at("ready, %s" % sprints)
		if who == 1:
			Input.action_press("forward")
			if sprints:
				Input.action_press("sprint")
		var nearest := INF
		var fell := false
		var fired: int = p.weapon().ammo
		var low := INF
		for i in 60 * 3:
			await physics_frame
			if who == 1:
				nearest = minf(nearest, p.position.distance_to(c.mates[0].global_position))
				low = minf(low, c.mates[0].parts[-1].global_position.y)
				if c.ran_into:
					Input.action_release("forward")
					Input.action_release("sprint")
			else:
				fell = fell or p.fall.how == "knocked"
				if p.fall.how == "knocked" and p.fall.t < 1.8:
					Input.action_press("shoot")
				else:
					Input.action_release("shoot")
		Input.action_release("forward")
		Input.action_release("sprint")
		Input.action_release("shoot")
		if who == 1 and sprints:
			check(low < 0.7, "TWO sees ONE on the floor (%.2f m)" % low)
		elif who == 1:
			check(nearest > 0.5 and nearest < 1.2 and low > 1.2, "TWO walks into ONE and gets no further (%.2f m)" % nearest)
			check(p.near.wearing.size() > 0, "and TWO's gun stays whole before ONE (%d)" % p.near.wearing.size()) # near.gd
		else:
			check(fell == sprints, "ONE is knocked over" if sprints else "that doesn't knock ONE over")
			check(p.weapon().ammo == fired and p.health == 100 and not p.down, "can't shoot meanwhile, and isn't hurt")
		await wait(1.0)
		check(p.fall.how == "" and absf(p.camera.global_position.y - 1.6) < 0.15, "and both stand (%.2f m)" % p.camera.global_position.y)
		await all_at("bumped, %s" % sprints)
	# With the other one in the menu, who gets some time to come back
	if who == 1:
		a.need_mouse = true
		a.playing = false
		await wait(0.3)
		check(c.busy and not paused, "the game goes on while you're in the menu")
	await wait(0.4)
	await all_at("in the menu")
	if who == 0:
		p.safe = 0
		p.hurt(500, p.position + Vector3.FORWARD)
		await wait(2)
		check(p.down and not a.over and "in the menu" in c.words()[1], "the game isn't over while your friend is in the menu: %s" % [c.words()])
	await all_at("waiting for the friend")
	if who == 1:
		a.need_mouse = false
		await wait(0.3)
		p.position = c.mates[0].global_position + Vector3(1.2, 0, 0)
	check(await until(func() -> bool: return not p.down if who == 0 else not c.mates[0].down, 6), "the friend comes back and helps")
	await wait(4)
	await all_at("both up")
	# All players down
	var tower: int = a.tower_seed
	p.safe = 0
	p.hurt(500, p.position + Vector3.FORWARD)
	check(await until(func() -> bool: return a.over, 6), "the game is over when everybody is down")
	await all_at("over")
	if who == 1:
		a.over_time = 2
		c.net.tell("want_again")
	var old := a.get_instance_id()
	check(await until(func() -> bool: return current_scene and current_scene.get_instance_id() != old, 8), "the players start again")
	a = current_scene
	a.need_mouse = false
	check(await until(func() -> bool: return a.wave == 1 and a.coop.mates.size() == 1 and not a.over, 10), "together, on the first floor")
	check(a.tower_seed != tower and a.player.health == 100, "of another tower (%d)" % a.tower_seed)
	await wait(4)
	await havoc(3)
	a.player.god = true
	check(await until(func() -> bool: return a.coop.roll.size() >= 5 and a.coop.roll.values().all(func(e) -> bool: return e.rising <= 0), 20), "the first tide has come for both (%d)" % a.coop.roll.size())
	await same("the next game")

# What the players shoot off crawls to the same grave for everybody, and what climbs out of the grave is the same for both players.
func leftovers() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	a.rush.mood = "calm" # the mood stays calm without a clock, and nothing climbs out in the middle of a tide
	a.wave = 3
	var p = a.player
	p.god = true
	p.position = Vector3(10 + who * 14, 0, 26)
	p.rotation.y = 0
	a.spawns.assign([Vector3(18, 0, 11)])
	var r = a.rest
	await wait(0.5)
	await all_at("begin")
	# Each player shoots something off a zombie that hunts that player
	if who == 0:
		for k in 6:
			put("walker", Vector3(12 + k * 2, 0, 16), k % 2)
	await wait(1.2)
	check(a.coop.roll.size() == 6, "everybody has the walkers (%d)" % a.coop.roll.size())
	await all_at("there")
	a.wave = 3
	await wait(0.3)
	for e in a.coop.roll.values():
		if a.coop.mine(e):
			e.sever(3, Vector3.UP * 2)
			e.sever(5, Vector3.UP * 2)
	check(await until(func() -> bool: return r.strays.filter(func(s) -> bool: return s.mood == "crawls").size() >= 8, 30), "the arms shot off by both players crawl for both players (%d, %s on floor %d, open %s, %d left)" % [r.crawling(), r.strays.map(func(s) -> String: return s.mood), a.wave, r.is_open(), a.alive])
	await all_at("crawling")
	check(r.hole.is_finite() and r.hole.distance_to(Vector3(18, 0, 11)) < 0.1, "to the same grave")
	await wait(1.0)
	var spots := {}
	for s in r.strays:
		if is_instance_valid(s.b) and s.mood == "crawls":
			spots[s.id] = s.at()
	var f := FileAccess.open(notes + "/%d.spots" % who, FileAccess.WRITE)
	f.store_string(var_to_str(spots))
	f.close()
	var from_friend: Dictionary = await noted(1 - who, "spots")
	var both: Array = spots.keys().filter(func(id: int) -> bool: return from_friend.has(id))
	var off: Array = both.map(func(id: int) -> float: return spots[id].distance_to(from_friend[id]))
	off.sort()
	check(both.size() >= 6 and off[off.size() * 3 / 4] < 2.2, "the same arms, at about the same places (%d of %d, most arms %.1f m apart or less)" % [both.size(), spots.size(), off[off.size() * 3 / 4]])
	await all_at("seen")
	# What one kicks away or shoots to bits, both lose
	if who == 1:
		var some: Array = r.strays.filter(func(s) -> bool: return s.mood == "crawls")
		some[0].kick(Vector3(0, 4, 9))
		some[1].burst(Vector3.UP)
		print("TWO kicked %d and burst %d" % [some[0].id, some[1].id])
		var g := FileAccess.open(notes + "/burst", FileAccess.WRITE)
		g.store_string(str(some[1].id))
		g.close()
	else:
		await until(func() -> bool: return FileAccess.file_exists(notes + "/burst"), 9)
		await wait(0.1)
		var id := int(FileAccess.get_file_as_string(notes + "/burst"))
		check(await until(func() -> bool: return r.find(id) == null, 9), "what TWO burst is gone for ONE too")
	check(await until(func() -> bool: return r.inside.size() >= 8, 30), "the arms get into the grave for both (%d)" % r.inside.size())
	await all_at("in there")
	if who == 1:
		p.position = r.hole + Vector3(0, 0.02, 1.2)
		await wait(0.3)
		var had: int = r.inside.size()
		p.blows.blow_lands()
		check(r.inside.size() == had - 1, "TWO stamps on an arm")
		f = FileAccess.open(notes + "/stamped", FileAccess.WRITE)
		f.store_string(var_to_str({n = r.inside.size()}))
		f.close()
		p.position = Vector3(24, 0, 26)
	else:
		await until(func() -> bool: return FileAccess.file_exists(notes + "/stamped"), 9)
		await wait(0.4)
		check(r.inside.size() <= 11, "and there's one arm less for ONE (%d)" % r.inside.size())
	await all_at("stamped")
	# The heap comes
	if who == 0:
		a.hud.known.heap = 1 # the first one ever would wait until nobody else is left
		r.inside.append_array(a.Rest.scraps(8, 4))
		r.killed = 99
	check(await until(func() -> bool: return of_kind("heap").size() == 1, 25), "the heap climbs out for both")
	var e = of_kind("heap")[0]
	check(await until(func() -> bool: return e.act == "hunts", 15), "all of the heap (%s)" % e.act)
	await wait(1)
	await all_at("out")
	f = FileAccess.open(notes + "/%d.made" % who, FileAccess.WRITE)
	f.store_string(var_to_str({made = e.pieces.map(func(q: Dictionary) -> Array: return q.what), links = e.links.size(), limbs = e.limbs.size(), health = e.max_health}))
	f.close()
	var other: Dictionary = await noted(1 - who, "made")
	check(other.made == e.pieces.map(func(q: Dictionary) -> Array: return q.what) and other.links == e.links.size() and other.limbs == e.limbs.size() and other.health == e.max_health, "made of the same (%d links, %d limbs, %d)" % [e.links.size(), e.limbs.size(), e.max_health])
	await wait(1.5)
	await same("the heap is after one player")
	await until(func() -> bool: return e.links[-1].at.y > -0.2 and e.links[-1].at.y < 2.5, 3) # the end of the heap may still be in the ground
	check(e.links[0].at.distance_to(e.position) < 3.2 and e.links[-1].at.y > -0.2 and e.links[-1].at.y < 2.5, "and the heap hangs together (%s, the front %.1f m off, the end %.1f m high, %s, %d links)" % ["mine" if a.coop.mine(e) else "of the friend", e.links[0].at.distance_to(e.position), e.links[-1].at.y, e.act, e.links.size()])
	await all_at("whole")
	# Both cut the heap
	if who == 1:
		e.touched_part = e.links[2].i # or the heap's arms may take the damage
		e.hurt(ceili(e.links[2].strength) + 1)
	check(await until(func() -> bool: return e.links.size() == 2, 9), "cut by one player, the heap is short for both (%d links)" % e.links.size())
	await all_at("cut")
	if who == 0 and e.limbs: # and at once the other takes off a limb
		var limb = e.limbs[0]
		e.wound(limb.i, Vector3.ZERO, 40)
		e.hurt(ceili(limb.strength))
	await wait(0.5)
	await same("cut in two, and a limb off")
	if who == 1:
		e.hurt(99999)
	check(await until(func() -> bool: return of_kind("heap").is_empty(), 9), "and the heap dies for both")
	check(await until(func() -> bool: return get_nodes_in_group("bowing").is_empty(), 9) and p.dragged == Vector3.ZERO, "until nothing is left of the heap")

# TWO comes when most of the heap is in the grave already, and has to go on alone with the heap. And halves are only there once.
func heirs() -> void:
	if who == 0:
		a = load("res://game/arena.tscn").instantiate()
		a.need_mouse = false
		a.tower_seed = 77
		a.Gore.at_once = true
		root.add_child(a)
		current_scene = a
		await frames(3)
		await until(func() -> bool: return a.coop.leads(), 10)
		a.go_to_floor(3)
		a.timer = INF
		await wait(0.5)
		a.rest.inside = a.Rest.scraps(13, 5)
		a.rest.open_up(a.ways.pick_grave())
		check(await until(func() -> bool: return a.coop.mates.size() == 1, 25), "a friend comes")
	else:
		await wait(7)
		await enter_room(false)
	var r = a.rest
	var p = a.player
	p.god = true
	a.timer = INF
	a.to_spawn = 5
	await all_at("both here")
	await wait(0.5)
	check(r.inside.size() == 13 and r.inside.all(func(grave_part: Dictionary) -> bool: return grave_part.bones and grave_part.bones[0].has("cells")) and r.hole.is_finite(), "both know what's in the grave (%d)" % r.inside.size())
	var f := FileAccess.open(notes + "/%d.hole" % who, FileAccess.WRITE)
	f.store_string(var_to_str({at = r.hole, parts = r.inside.map(func(grave_part: Dictionary) -> Array: return [grave_part.id, grave_part.bones.map(func(b: Dictionary) -> String: return b.what[2])])}))
	f.close()
	var other: Dictionary = await noted(1 - who, "hole")
	check(other.at.distance_to(r.hole) < 0.1 and other.parts == r.inside.map(func(grave_part: Dictionary) -> Array: return [grave_part.id, grave_part.bones.map(func(b: Dictionary) -> String: return b.what[2])]), "and the grave is the same, with the same parts inside")
	await all_at("the grave")
	# Four bodies shot down to a chest and an arm
	if who == 0:
		for k in 4:
			var e = put("walker", p.position + Vector3(k * 1.2 - 2, 0, -3), 0)
			await wait(0.1)
			for i: int in [2, 3, 4]:
				e.sever(i, Vector3.UP * 2)
			e.hurt(e.health)
	await wait(1)
	check(await until(func() -> bool: return get_nodes_in_group("bodies").is_empty(), 4), "no body lies there any more, for either (%d)" % get_nodes_in_group("bodies").size())
	await wait(1.5)
	var halves := {} # by number, because a half that sinks into the grave is out here and in the grave for a moment
	for x in r.strays:
		if x.id & 63 == 0: # a chest, whether the arm is still on the chest or not
			halves[x.id] = [x.gait, x.mood]
	for grave_part: Dictionary in r.inside:
		if grave_part.id > 0 and grave_part.id & 63 == 0:
			halves[grave_part.id] = "in the grave"
	check(halves.size() == 4, "and there are four halves, not more (%s, all that crawls: %s)" % [halves, r.strays.map(func(x) -> Array: return [x.gait, x.mood, x.id & 63, x.id >> 6])])
	await all_at("halves")
	# ONE goes
	if who == 0:
		a.free()
		a = null
		goes()
		await until(func() -> bool: return FileAccess.file_exists(notes + "/done"), 60)
		return
	check(await until(func() -> bool: return a.coop.leads(), 20), "TWO leads now")
	r.met = true
	r.killed = 99
	check(await until(func() -> bool: return of_kind("heap").size() == 1, 30), "and the heap climbs out for TWO")
	var e = of_kind("heap")[0]
	check(e.links.size() > 3 and e.health > 500 and e.links.all(func(l) -> bool: return e.pieces[l.i].mesh.mesh != null), "of all that was in there (%d links, %d limbs, %d health)" % [e.links.size(), e.limbs.size(), e.health])
	check(await until(func() -> bool: return e.act == "hunts", 9), "the heap is after TWO")
	e.hurt(99999)
	check(await until(func() -> bool: return of_kind("heap").is_empty(), 9), "and can be killed")
	FileAccess.open(notes + "/done", FileAccess.WRITE).close()
# A tide is the same for everybody, and so is the last one.
func tides() -> void:
	await in_order([0, 1])
	await enter_room(false)
	var p = a.player
	var c = a.coop
	var R = a.rush
	a.timer = INF
	p.god = true
	if who == 0:
		a.tower_seed = no_derrick(a, 3)
		a.go_to_floor(3)
	check(await until(func() -> bool: return a.wave == 3, 10), "both are on a rig")
	a.timer = INF
	R = a.rush
	await wait(1)
	p.position = a.stairs_foot() - Vector3.UP * 1.5 + Vector3(0, 0, who * 1.5)
	await all_at("there")
	for k in 2: # one zombie for each player
		if who == 0:
			var e = put("walker", p.position + Vector3(4, 0, 2 - k * 3), k, 0.0)
	await wait(0.5)
	if who == 0:
		a.rare.clear()
		a.to_spawn = 12
		R.mood = "lull"
		R.breathe_in(8)
		a.timer = 0.0
	check(await until(func() -> bool: return R.dark, 8), "the floor breathes in for both")
	await wait(1.6)
	check(R.dusk > 0.4 and R.hush > 0.9 and R.lamps.any(func(l): return l.out), "the floor gets dark (%.2f) and still" % R.dusk)
	check(get_nodes_in_group("enemies").filter(func(e): return e.lives_here() and e.rising <= 0).all(func(e): return e.harks > 0), "every zombie that hunts this player listens")
	check(await until(func() -> bool: return R.mood == "tide", 8), "and then the zombies come")
	await wait(4)
	FileAccess.open(notes + "/%d.lamps" % who, FileAccess.WRITE).store_string(var_to_str([R.lamps.map(func(l): return l.out), R.side.snappedf(0.01), c.roll.size()]))
	await all_at("in the dark")
	var other: Array = str_to_var(FileAccess.get_file_as_string(notes + "/%d.lamps" % (1 - who)))
	check(other[0] == R.lamps.map(func(l): return l.out) and other[0].has(true) and other[1] == R.side.snappedf(0.01) and other[2] >= 8, "the same lamps are out, and the zombies come from the same side %s" % [other])
	check(c.roll.values().any(func(e): return c.mine(e)) and c.roll.values().any(func(e): return not c.mine(e)), "zombies for both players")
	if who == 1: # what a player is told who comes now
		var was: Array = R.lamps.map(func(l): return l.out)
		var s: Dictionary = bytes_to_var(var_to_bytes(R.state()))
		R.relight()
		R.settle()
		R.mood = ""
		R.hear_state(s)
		check(R.dark and R.mood == "tide" and R.lamps.map(func(l): return l.out) == was and c.roll.values().any(func(e): return e.storms), "a player who comes in the middle of the tide stands in the same dark")
	if who == 0:
		a.to_spawn = 0
		c.net.tell("wave", [3, 0])
		await wait(0.5)
	# All zombies but one, and the last zombie has all the rage
	await all_at("nearly")
	a.rest.risen = true # what lies about doesn't hold up the end
	if who == 0:
		for e in c.roll.values().slice(1):
			a.slay(e)
	check(await until(func() -> bool: return is_instance_valid(R.last_one) and R.last_one.final, 25), "both see who's last")
	check(await until(func() -> bool: return not R.dark, 5) and is_instance_valid(R.ember), "with a light on the last zombie")
	await wait(2.0)
	if is_instance_valid(R.last_one) and c.mine(R.last_one):
		check(R.last_one.speed > 3 and R.last_one.frenzy > 0, "the machine of the player that the last zombie hunts moves the last zombie (%.1f)" % R.last_one.speed)
	await all_at("last")
	if who == 1 and is_instance_valid(R.last_one):
		a.slay(R.last_one)
	check(await until(func() -> bool: return a.next != null, 8), "the floor is over for both")
	await all_at("over")
	await wait(0.5)

# The nearest place on this floor with nothing around that place, the same for both.
func open_place(near: Vector3) -> Vector3:
	var free: Array = a.map.keys().filter(func(at: Vector2i) -> bool:
		for x in range(-2, 3):
			for y in range(-2, 3):
				if a.map.get(at + Vector2i(x, y), " ") != ".":
					return false
		return true).map(func(at: Vector2i) -> Vector3: return a.cell_center(at.x, at.y))
	free.sort_custom(func(x: Vector3, y: Vector3) -> bool: return x.distance_to(near) < y.distance_to(near))
	return free[0] if free else near

# One enemy is left that neither player finds, and TWO's machine moves that enemy. The player who leads fetches the enemy, for both (astray.gd).
func unfound() -> void:
	await in_order([0, 1])
	await enter_room(false)
	var p = a.player
	var c = a.coop
	a.timer = INF
	p.god = true
	if who == 0:
		a.go_to_floor(2)
	check(await until(func() -> bool: return a.wave == 2, 10), "both are on floor 2")
	a.timer = INF
	await wait(1)
	a.rest.risen = true
	a.rare.clear()
	a.to_spawn = 0
	p.position = a.stairs_foot() - Vector3.UP * 1.5 + Vector3(0, 0, who * 1.5)
	await all_at("there")
	var S = a.astray
	var ground: float = a.floor_y(2)
	var under: Vector3 = Vector3(18, ground - 2.6, 18)
	if who == 0:
		a.rush.mood = "end"
		put("walker", under, 1, 0.0)
	check(await until(func() -> bool: return c.roll.size() == 1 and c.roll.values()[0].whose == 1, 5), "one enemy is left, and that enemy hunts TWO")
	var e = c.roll.values()[0]
	var stays := func() -> void: # the machine that moves the enemy moves the enemy back there
		while is_instance_valid(e) and not e.has_meta("free"):
			if c.mine(e) and (who == 1 or e.has_meta("stays")):
				e.position = under
				e.velocity = Vector3.ZERO
			await physics_frame
	stays.call()
	await wait(1)
	if who == 0:
		S.met()
		S.alone = S.LONG - 1
		a.timer = 0.0
	check(await until(func() -> bool: return is_instance_valid(e) and e.whose == 0, 5), "ONE takes the enemy over")
	check(await until(func() -> bool: return is_instance_valid(e) and e.position.y > ground - 0.3 and e.position.distance_to(under) > 3, 9), "and the enemy comes out of a grave for both")
	await all_at("up")
	# A friend sees the enemy, and ONE doesn't
	if who == 1:
		p.position = open_place(Vector3(18, 0, 18)) + Vector3.UP * (ground + 0.05)
	await wait(0.5)
	if who == 0:
		p.position += Vector3.UP * 60
		p.set_physics_process(false)
		var here: Vector3 = c.place_of(1)
		var clear: Array = range(8).map(func(k: int) -> Vector3: return here + Vector3.RIGHT.rotated(Vector3.UP, k * PI / 4) * 3).filter(func(at: Vector3) -> bool: return a.ray(c.eyes_of(1), at + Vector3.UP, a.WORLD).is_empty())
		check(clear.size() > 0, "there's room beside TWO")
		c.think = INF
		e.set_physics_process(false)
		e.rising = 0.0
		e.position = clear[0]
		await wait(0.3)
		S.met()
		S.alone = S.LONG - 1
		await wait(2.5)
		check(S.sent.is_empty() and S.alone < 1, "a friend sees the enemy, so nobody fetches the enemy")
		p.set_physics_process(true)
		p.position = a.stairs_foot() - Vector3.UP * 1.5
		p.velocity = Vector3.ZERO
		e.set_physics_process(true)
		e.set_meta("stays", true)
		await wait(0.3)
		S.sent[e.get_instance_id()] = 0.0
		S.alone = S.LONG - 1
	check(await until(func() -> bool: return c.roll.is_empty() and a.next != null, 12), "what can't come is gone for both, and the floor ends")
	await all_at("over")

# The bell, rung by the player who didn't make the room, and the zombies over the stairs.
# The floor breaks away under both players (freefall.gd): both fall together, see the same enemies, and land together.
func plunge() -> void:
	await in_order([0, 1])
	await enter_room(false)
	var p = a.player
	var f = a.freefall
	a.timer = INF
	p.god = true
	if who == 0:
		a.go_to_floor(13)
	check(await until(func() -> bool: return a.wave == 13 and not a.next, 10), "both are on floor 13")
	a.timer = INF
	await empty_floor()
	p.position = a.cell_center(9, 8) + Vector3(who * 3 - 1.5, a.floor_y(13) + 0.05, 0)
	p.velocity = Vector3.ZERO
	await wait(0.5)
	if who == 0:
		for n in 10:
			put(["walker", "runner"][n % 2], a.cell_center(9, 8) + Vector3(n % 5 * 1.6 - 3.2, a.floor_y(13), -4.0 - n / 5 * 1.6), n % 2)
		a.to_spawn = 8
	check(await until(func() -> bool: return a.alive == 10, 8), "ten enemies are there (%d)" % a.alive)
	await all_at("the crowd")
	if who == 0:
		check(f.goes(), "the floor cracks")
	check(await until(func() -> bool: return f.how == "falls", 12), "the floor breaks for both")
	await wait(2.5)
	var m: Node3D = a.coop.mates.values()[0]
	check(m.visible and m.aloft == 2 and m.position.distance_to(p.position) < 14 and m.position.y > a.floor_y(13) + 6, "the friend falls beside the player (%.1f m, %s and %s, %d)" % [m.position.distance_to(p.position), (p.position - f.middle).snappedf(0.1), (m.position - f.middle).snappedf(0.1), m.aloft])
	var up: Array = a.coop.roll.values().filter(func(e: Node3D) -> bool: return e.position.y > a.floor_y(13) + 5)
	check(up.size() >= 9, "and the enemies fall for both (%d of %d)" % [up.size(), a.coop.roll.size()])
	check(await until(func() -> bool: return f.clinging().size() > 0, 12), "an enemy gets hold of each player")
	check(await until(func() -> bool: return f.how == "", 24), "both land")
	await all_at("landed")
	await wait(3.0)
	check(a.wave == 13 and p.is_on_floor() and a.is_roof(p.position) and absf(m.position.y - a.floor_y(13)) < 2.5, "and both stand on what is left of the floor")
	check(a.to_spawn == 0 and str(a.map.keys().size()) == str(a.Floors.generate(a.tower_seed, 13).size()), "the same floor for both")
	await same("after the fall")
	a.timer = 0.0
	for k in 15:
		for tag: int in a.coop.roll.keys():
			var e = a.coop.roll[tag]
			if is_instance_valid(e) and a.coop.mine(e):
				e.hurt(99999)
		if await until(func() -> bool: return a.next != null, 2):
			break
	check(a.next != null, "with every enemy dead the next floor comes down for both (%d, %d, %s, %s, %.1f)" % [a.alive, a.to_spawn, a.freefall.how, a.rest.unfinished(), a.awe])

# TWO sits in the iron coffin when the floor breaks, and ONE leaves in the middle of the fall.
func plunge2() -> void:
	await in_order([0, 1])
	await enter_room(false)
	var p = a.player
	var f = a.freefall
	a.timer = INF
	p.god = true
	if who == 0:
		a.go_to_floor(13)
	check(await until(func() -> bool: return a.wave == 13 and not a.next, 10), "both are on floor 13")
	a.timer = INF
	await empty_floor()
	p.position = a.cell_center(9, 8) + Vector3(who * 6 - 3, a.floor_y(13) + 0.05, 0)
	p.velocity = Vector3.ZERO
	if who == 1:
		var coffin = p.Kit.Mech.new()
		coffin.arena = a
		a.game.add_child(coffin)
		p.kit.flying.append(coffin)
		coffin.comes_down(coffin.lands_at(p.position + Vector3(0, 0, -3)))
		check(await until(func() -> bool: return coffin.mood == "open", 9), "an iron coffin stands there")
		coffin.board()
		check(await until(func() -> bool: return p.suit != null and p.suit.worn(), 9), "TWO sits in the iron coffin (%s)" % coffin.mood)
	await all_at("in the coffin")
	if who == 0:
		for n in 8:
			put(["walker", "runner"][n % 2], a.cell_center(9, 8) + Vector3(n % 4 * 1.6 - 3.2, a.floor_y(13), -4.0 - n / 4 * 1.6), n % 2)
		a.to_spawn = 9
		check(f.goes(), "the floor cracks")
	check(await until(func() -> bool: return f.how == "falls", 12), "the floor breaks for both")
	await wait(1.5)
	check(p.suit == null and p.holds.has("airborne") and p.position.y > a.floor_y(13) + 6, "and both fall, without the coffin (%s, %.1f m)" % [p.holds.now(), p.position.y - a.floor_y(13)])
	await all_at("in the air")
	if who == 0:
		a.free()
		a = null
		goes()
		await until(func() -> bool: return FileAccess.file_exists(notes + "/done"), 60)
		return
	check(await until(func() -> bool: return a.coop == null or a.coop.leads(), 20), "TWO is alone now")
	check(await until(func() -> bool: return f.how == "", 26), "and lands")
	await wait(3.0)
	var there := get_nodes_in_group("enemies").filter(func(e: Node) -> bool: return e.health > 0 and not e.is_queued_for_deletion())
	check(a.to_spawn == 0 and a.alive == there.size() and p.is_on_floor() and a.is_roof(p.position), "every enemy counts (%d of %d, %d to come)" % [there.size(), a.alive, a.to_spawn])
	var coffins := get_nodes_in_group("drones").filter(func(d: Node) -> bool: return d.has_method("board"))
	check(coffins.size() == 1 and coffins[0].mood == "open" and a.map.get(a.cell_of(coffins[0].position)) == "." and absf(coffins[0].position.y - a.floor_y(13)) < 0.5, "the iron coffin stands in the crater (%s)" % [coffins.map(func(d: Node) -> String: return "%s %s" % [d.mood, d.position])])
	a.timer = 0.0
	for k in 20:
		for e in get_nodes_in_group("enemies"):
			if e.health > 0:
				e.hurt(99999)
		if await until(func() -> bool: return a.next != null, 1):
			break
	check(a.next != null, "and the next floor comes down (%d, %d, %s, %s)" % [a.alive, a.to_spawn, a.rush.mood, a.rest.unfinished()])
	FileAccess.open(notes + "/done", FileAccess.WRITE).close()

func called() -> void:
	await in_order([0, 1])
	await enter_room(false)
	var p = a.player
	var c = a.coop
	var R = a.rush
	a.timer = INF
	p.god = true
	if who == 0:
		a.tower_seed = no_derrick(a, 3)
		a.go_to_floor(3)
	check(await until(func() -> bool: return a.wave == 3 and not a.next and a.rush.bell != null and not a.rush.bell.rung, 10), "both are on a floor with a bell")
	a.timer = INF
	await wait(1.2)
	if who == 0:
		a.rare.clear()
		a.to_spawn = 12 # with fewer than half the bell would be dumb
		c.net.tell("wave", [3, 12])
		a.timer = 0.0
		R.mood = "calm"
		R.left_in = 0
		R.t = -30.0 # no tide comes without the bell
	await all_at("quiet")
	await wait(0.4)
	if who == 1:
		R.bell.struck(R.bell.middle(), Vector3.RIGHT)
	check(await until(func() -> bool: return R.bell.rung and R.bell.left > 5, 3), "TWO rings the bell, and the bell swings for both (%.1f s)" % R.bell.left)
	check(a.to_spawn > 12, "and both know that there are more now (%d)" % a.to_spawn)
	check(await until(func() -> bool: return a.to_spawn == 0 and c.roll.size() >= 10, 14), "and all the zombies come (%d)" % c.roll.size())
	await wait(1)
	await all_at("called")
	for i in 60:
		if a.next:
			break
		if who == 0:
			for e in c.roll.values():
				if e.rising <= 0:
					a.slay(e)
		await wait(0.1)
	check(await until(func() -> bool: return a.next != null, 5), "the zombies are dead in time")
	await wait(0.5)
	check(R.won and a.yard.picks == 2, "and each may take one more coffin (%d)" % a.yard.picks)
	# And over the stairs. The seed says that zombies walk there; here the test makes sure
	if not R.above.stay:
		R.above.begin(3, 4.5, true)
	p.position = a.by_stairs(0, 3.4 + who) + Vector3.UP * (a.floor_y(3) + 0.05)
	check(await until(func() -> bool: return R.above.waiting() >= 2, 26), "both see the zombies over the stairs (%d)" % R.above.waiting())
	await wait(3)
	check(a.alive == R.above.waiting() and c.roll.values().all(func(e): return e.pieces[1].node.global_position.y < a.floor_y(4) + 1.0 and e.pieces[1].node.global_position.y > a.floor_y(4) - 1.9), "bent over the edge %s" % [c.roll.values().map(func(e): return snappedf(e.pieces[1].node.global_position.y - a.floor_y(4), 0.01))])
	await all_at("under the zombies")
	var many: int = c.roll.size()
	if who == 1:
		a.slay(R.above.there[0].zombie)
	check(await until(func() -> bool: return c.roll.size() == many - 1 and a.next != null, 4), "one shot down is gone for both")
	await all_at("one less")
	a.timer = INF
	p.position = a.cell_center(a.STAIRS[0].cells.position.x + who, a.STAIRS[0].cells.position.y - 1) + Vector3.UP * (a.floor_y(4) + 0.05)
	p.velocity = Vector3.ZERO
	check(await until(func() -> bool: return a.wave == 4, 9), "the players go up together")
	await wait(1)
	check(c.roll.values().all(func(e): return not e.lurks) and c.roll.size() >= many - 1, "and the zombies from over the stairs are the first of the next floor (%d)" % c.roll.size())
	await wait(1)


# The gravity gun of ONE picks TWO up, and throws TWO: through a zombie, over the edge, and catches TWO out of the air (flight.gd).
func lifts() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	p.max_health = 100
	var mate := func(): return a.coop.mates.values()[0]
	# What the other player's process says about that player, through a file
	var says := func(what: String, v: Vector3) -> void:
		var f := FileAccess.open(notes + "/%s.tmp" % what, FileAccess.WRITE)
		f.store_string(var_to_str(v))
		f.close()
		DirAccess.rename_absolute(notes + "/%s.tmp" % what, notes + "/" + what)
	var asked := func(what: String) -> Vector3:
		await until(func() -> bool: return FileAccess.file_exists(notes + "/" + what), 10)
		return str_to_var(FileAccess.get_file_as_string(notes + "/" + what)) if FileAccess.file_exists(notes + "/" + what) else Vector3.INF
	var at := Vector3(18, 0, 14)
	var fire := func() -> void:
		p.click = 0.2
		await frames(3)
	var look := func(to: Vector3) -> void:
		var off: Vector3 = to - p.camera.global_position
		p.rotation.y = atan2(-off.x, -off.z)
		p.camera.rotation.x = atan2(off.y, Vector2(off.x, off.z).length())
		await frames(25)
	var there: Array = p.edge.nearest()
	if who == 0:
		p.guns.assign([a.Guns.make("gravity")])
		p.loadout.equip(0)
		p.position = at
	else:
		p.guns.assign([a.Guns.make("smg")])
		p.loadout.equip(0)
		p.position = at + Vector3(0, 0, 6)
	p.rotation.y = PI if who == 0 else 0.0
	await wait(1.0)
	await all_at("lifts")
	for round in 6:
		p.fall.how = ""
		p.flight.kept_out = 0.0
		if p.flight.how:
			p.flight.ends()
		if p.edge.how:
			p.edge.ends()
		p.position = (at if who == 0 else at + Vector3(0, 0, 6)) + Vector3.UP * 0.02
		p.velocity = Vector3.ZERO
		if who == 0:
			p.weapon().ammo = 4
			p.cooldown = 0
		await wait(0.7)
		await all_at("ready %d" % round)
		if round == 4: # a zombie in between is what the player means, and nobody hangs there for ever
			if who == 0:
				var took := []
				for far: float in [6.5, 9.0]:
					p.position = at + Vector3(0, 0.02, 6 - far)
					for high: float in [1.55, 1.15, 0.75]:
						var e: Node3D = put("walker", p.position + Vector3(0.05, 0, 3.4), 0, 0.0)
						e.attack = 999.0
						await look.call(e.position + Vector3.UP * high)
						p.weapon().ammo = 4
						p.cooldown = 0
						await fire.call()
						took.append(p.flight.holding < 0 and e in p.caught)
						p.caught = []
						e.hurt(9999)
						await wait(0.2)
				check(took.all(func(ok: bool) -> bool: return ok), "the gun takes the zombie you point at, not the friend behind the zombie %s" % [took])
				p.position = at + Vector3.UP * 0.02
				await all_at("nobody between")
				await look.call(mate.call().parts[11].global_position)
				p.weapon().ammo = 4
				p.cooldown = 0
				await fire.call()
				check(p.flight.holding >= 0, "with nobody there the gun takes the friend")
				var from := Time.get_ticks_msec()
				check(await until(func() -> bool: return p.flight.holding < 0, 12), "and the rope wears out without help")
				check(Time.get_ticks_msec() - from > 5000, "after a while (%d ms)" % (Time.get_ticks_msec() - from))
			else:
				await all_at("nobody between")
				check(await until(func() -> bool: return p.flight.how == "lifted", 8), "now TWO is lifted")
				p.god = false
				await wait(1.0)
				p.safe = -1.0
				p.hurt(10, p.position + Vector3.RIGHT)
				check(p.health == 90 and p.flight.how == "lifted", "up there the zombies can still hurt TWO")
				p.god = true
				p.health = 100
				check(await until(func() -> bool: return p.flight.how != "lifted", 12), "and TWO drops when the rope breaks")
			await all_at("broke")
			check(await until(func() -> bool: return not get_node_count_in_group("playing_lift_field"), 2), "the hum stops on both sides after the break")
			continue
		if round == 5: # already on the way down
			if who == 1:
				p.position = there[0]
				p.edge.goes(there[1], "blow")
				await wait(1.2)
				p.edge.lets_go()
				check(await until(func() -> bool: return p.flight.how == "lifted", 2), "a gravity gun has TWO out of the air (%.1f m down)" % (there[0].y - p.edge.eyes.y))
				await wait(1.2)
				check(p.edge.how == "" and p.position.y > 0.5, "and back up here")
				p.flight.shakes_loose()
			else:
				p.position = there[0] + there[1].off.cross(Vector3.UP) * 1.4
				var m = mate.call()
				await until(func() -> bool: return m.hanging, 5)
				for k in 400: # with an eye on TWO, until TWO falls
					var off: Vector3 = m.parts[11].global_position - p.camera.global_position
					p.rotation.y = atan2(-off.x, -off.z)
					p.camera.rotation.x = atan2(off.y, Vector2(off.x, off.z).length())
					if m.aloft == 2:
						p.click = 0.2
					await physics_frame
					if p.flight.holding >= 0:
						break
				check(p.flight.holding >= 0, "ONE catches TWO")
				await wait(0.4)
				p.rotation.y = atan2(there[1].off.x, there[1].off.z) # and brings TWO in
				p.camera.rotation.x = 0.1
			await all_at("caught")
			break
		if who == 0:
			await look.call(mate.call().parts[11].global_position)
			check("throw" in p.grabs.tag().to_lower(), "looking at a friend with the gravity gun, the tag says so: %s" % p.grabs.tag())
			await fire.call()
			check(p.flight.holding >= 0 and p.weapon().ammo == 3, "ONE has TWO in the gravity gun, for one charge")
			check(await until(func() -> bool: return mate.call().aloft == 1, 3), "and TWO is off the floor")
			await wait(0.9)
			check(mate.call().global_position.y > 0.7 and p.flight.holding >= 0, "%.1f m up" % mate.call().global_position.y)
			check(p.flight.beams.size() == 1 and p.flight.beams.values()[0][0].is_visible_in_tree(), "on a rope of light")
		else:
			check(await until(func() -> bool: return p.flight.how == "lifted", 5), "TWO is lifted")
			check(p.grabs.tag().contains("has you"), "and told who has TWO: %s" % p.grabs.tag())
			await wait(0.9)
			check(p.flight.beams.size() == 1 and p.holds.can_you(p.holds.SHOOT), "on the same rope, and can shoot")
		check(get_node_count_in_group("playing_lift_field") == 1, "a single hum follows the lifted player on each side")
		await all_at("up %d" % round)
		match round:
			0: # turned, and thrown
				if who == 0:
					p.rotation.y += 0.7
					await wait(1.0)
					var m = mate.call()
					var off: Vector3 = m.global_position - p.position
					check(absf(angle_difference(atan2(-off.x, -off.z), p.rotation.y)) < 0.35, "TWO goes where ONE turns")
					var to: Vector3 = p.position + Vector3(0, 0, 13)
					await look.call(Vector3(to.x, 0, to.z))
					await wait(0.8)
					await fire.call()
					check(p.flight.holding < 0, "and off TWO goes")
					check(await until(func() -> bool: return m.aloft == 2, 2), "through the air")
					await until(func() -> bool: return m.aloft == 0, 5)
					await wait(0.5)
					var lies: Vector3 = await asked.call("lands")
					check(m.global_position.distance_to(lies) < 0.4 and lies.distance_to(to) < 4.0, "and both see TWO come down in the same place, where ONE aimed (%.1f m off)" % lies.distance_to(to))
				else:
					check(await until(func() -> bool: return p.flight.how == "flies", 8), "TWO flies")
					await until(func() -> bool: return p.flight.how == "", 5)
					check(p.fall.how == "lands" and p.health == 100, "and lands on a knee")
					await wait(0.5)
					says.call("lands", p.position)
			1: # TWO doesn't want to
				if who == 1:
					Input.action_press("left")
					check(await until(func() -> bool: return p.flight.how != "lifted", 3), "TWO kicks free")
					Input.action_release("left")
				else:
					check(await until(func() -> bool: return p.flight.holding < 0, 4), "and the gun of ONE is empty")
					await wait(0.3)
					check(p.flight.beams.is_empty() or p.flight.ropes.is_empty(), "with no rope left")
			2: # missed
				if who == 0:
					p.position = there[0] - there[1].off * 5.5
					p.rotation.y = atan2(-there[1].off.x, -there[1].off.z)
					p.camera.rotation.x = 0.02
					await wait(1.4)
					await fire.call()
					check(await until(func() -> bool: return mate.call().hanging, 4), "over the edge, and ONE sees TWO hang there")
				else:
					check(await until(func() -> bool: return p.edge.how == "hangs", 8), "TWO gets a hand on the stone")
					await wait(0.4)
			3: # and you can put your gun away
				if who == 0:
					p.guns.append(a.Guns.make("pistol"))
					p.loadout.equip(1)
					await wait(0.3)
					check(p.flight.holding < 0, "TWO drops when ONE takes another gun")
					p.guns.pop_back()
					p.loadout.equip(0)
				else:
					check(await until(func() -> bool: return p.flight.how == "", 4) and p.is_on_floor(), "TWO comes down where TWO hung")
		await all_at("over %d" % round)

# ONE rings a dead boss's bell, and the bell counts for everybody. ONE runs, and TWO stays there, and TWO's line breaks meanwhile.
func bells() -> void:
	await in_order([0, 1])
	await enter_room()
	a.timer = INF
	a.player.god = true
	await dead_boss()
	check(await until(func() -> bool: return is_instance_valid(a.toll) and a.toll.up >= 1, 12), "the bell hangs there for both")
	await all_at("hung")
	if who == 1:
		a.toll.struck(Vector3.FORWARD)
	check(await until(func() -> bool: return a.toll.strokes == 1, 5), "both hear the first stroke")
	await all_at("one")
	await wait(1.2)
	if who == 0:
		a.toll.struck(Vector3.FORWARD)
	check(await until(func() -> bool: return a.collapse != null, 5), "and the second blow ends the tower for both")
	var c = a.collapse
	if who == 0:
		var said: Dictionary = await run_down(a, a.player)
		check(c.how == "out", "ONE gets out (%s, floor %d, %.0f s)" % [c.how, a.wave, said.steps / 60.0])
		check(await until(func() -> bool: return c.fates.get(1) == false, 60), "and hears that TWO is buried")
		check(await until(func() -> bool: return c.settled(), 10), "then the players can climb again")
	else:
		a.player.god = false
		await wait(2)
		a.coop.net.line.close()
		check(await until(func() -> bool: return a.coop.frozen(), 5), "TWO's line breaks, and the game stands still")
		check(await until(func() -> bool: return a.coop.net.is_in() and not a.coop.frozen(), 25), "the line is back, and the tower goes on coming down")
		check(await until(func() -> bool: return c.how == "buried", 90), "TWO stayed, and is buried")
		check(await until(func() -> bool: return c.fates.get(0) == true, 90), "and hears that ONE got out")
	await all_at("over")

func dead_boss() -> void:
	if who == 0:
		a.go_to_floor(5)
	check(await until(func() -> bool: return a.wave == 5, 10), "on floor 5")
	a.timer = INF
	a.to_spawn = 0
	a.boss_due = false
	await wait(1.0)
	if who == 0:
		for e in a.coop.roll.values():
			e.free()
		a.coop.roll.clear()
		a.floor_cleared()

# TWO opens the link while ONE is on the way down: nobody waits for TWO, who comes along to the next tower.
func late() -> void:
	if who == 0:
		a = load("res://game/arena.tscn").instantiate()
		a.need_mouse = false
		a.tower_seed = 77
		a.Gore.at_once = true
		root.add_child(a)
		current_scene = a
		await frames(3)
		await until(func() -> bool: return a.coop.leads(), 10)
		a.player.god = true
		await dead_boss()
		check(await until(func() -> bool: return is_instance_valid(a.toll) and a.toll.up >= 1, 12), "the bell hangs there")
		a.toll.struck(Vector3.FORWARD)
		await wait(1.0)
		a.toll.struck(Vector3.FORWARD)
		check(a.collapse != null, "ONE rings the bell")
		FileAccess.open(notes + "/rung", FileAccess.WRITE).close()
		var c = a.collapse
		await run_down(a, a.player)
		check(c.how == "out", "and gets out (%s)" % c.how)
		check(await until(func() -> bool: return a.coop.net.others().size() == 1, 30), "TWO has come meanwhile")
		check(await until(func() -> bool: return c.settled(), 10), "ONE needn't wait for a player who never ran")
		a.coop.start_again()
		await wait(1)
	else:
		await until(func() -> bool: return FileAccess.file_exists(notes + "/rung"), 100)
		await wait(1)
		a = await new_game(false)
		current_scene = a
		check(await until(func() -> bool: return a.coop.net.is_in(), 20) and a.coop.waiting, "TWO waits for the next tower")
	check(await until(func() -> bool: return is_instance_valid(current_scene) and current_scene.coop and not current_scene.coop.waiting and not current_scene.over and not current_scene.collapse, 90), "and both players are in the next tower")
	a = current_scene
	await all_at("the next one")

# TWO comes in the middle of each event, and has all of the event, as far as the event is: [what the event is called, on which floor, how ONE gets there].
func amid() -> void:
	await friends_join([
		["the first tide", 1, func() -> void:
			await until(func() -> bool: return a.rush.mood == "calm", 5)
			a.timer = 0.0
			a.rush.cheat("tide")
			await until(func() -> bool: return a.rush.mood == "tide", 8)],
		["the first breath", 1, func() -> void:
			a.timer = 0.0
			a.rush.cheat("tide")
			await until(func() -> bool: return a.rush.dark, 8)
			a.timer = INF],
		["the bell", plain(6), func() -> void:
			a.timer = 0.0
			a.rush.cheat("bell")
			await wait(1.0)],
		["a won bell", plain(6), func() -> void:
			a.timer = 0.0
			a.to_spawn = 2
			a.rush.cheat("bell")
			for i in 300:
				if a.next:
					break
				a.slay_all()
				await wait(0.1)],
		["over the stairs", plain(6), func() -> void:
			a.floor_cleared()
			if not a.rush.above.stay:
				a.rush.above.begin(3, 4.5, true)
			await until(func() -> bool: return a.rush.above.waiting() > 0, 15)],
		["the last one", plain(6), func() -> void:
			a.to_spawn = 0
			put("walker", a.player.position + Vector3(0, 0, 4), 0)
			await wait(0.3)
			a.rush.cheat("last")],
		["zombies thrown off the edge", plain(6), func() -> void:
			a.debt.owe(8)
			a.debt.forecast()
			a.to_spawn = 0
			put("walker", a.player.position + Vector3(0, 0, 4), 0, 0.0)
			a.timer = 0.0
			a.debt.left = 0
			check(await until(func() -> bool: return a.debt.phase == "hush", 6), "the zombies are on the way")],
		["lamps that lightning has hit", 3, func() -> void:
			var hung: Array = a.level.get_children().filter(func(l: Node) -> bool: return l is OmniLight3D and l.has_meta("shine"))
			for l: OmniLight3D in hung.slice(0, 2):
				a.city.bolt.smash(l)
			await wait(0.3)
			check(hung.size() > 1 and a.city.bolt.smashed.size() == 2, "lightning has hit 2 of %d lamps" % hung.size())],
		["friendly zombies", plain(6), func() -> void:
			var me = a.player
			a.Feud.raises(a, func() -> Vector3: return me.position + Vector3.UP * 2)
			check(await until(func() -> bool: return a.coop.pals.size() == 3 and a.coop.pals.values().all(func(e) -> bool: return e.rising <= 0), 12), "three friendly zombies are up")
			a.coop.pals.values()[0].sever(3, Vector3.UP)
			await wait(0.4)],
	])

func amid2() -> void:
	await friends_join([
		["one generator runs", 4, func() -> void:
			a.goal.shares[1] = 1.0
			a.goal.runs(1)
			await wait(1)],
		["the current is back", 4, func() -> void:
			for k in 24:
				put("walker", a.player.position + Vector3(k % 6 - 3, 0, 4 + k / 6), 0)
			for i in 3:
				a.goal.shares[i] = 1.0
				a.goal.runs(i)
			a.goal.finish()
			await wait(0.7)
			a.goal.next_kill = INF], # the friend needs more than four seconds to come, and then one enemy died after another while both games were compared
		["the drill", with_goal("drill"), func() -> void:
			a.goal.shares[0] = 0.5
			await wait(0.5)],
		["the marked", with_goal("marked"), func() -> void:
			for k in 2:
				var e = put("walker", a.player.position + Vector3(k, 0, 4), 0)
				a.goal.mark(e)
			await wait(0.3)
			a.slay(a.coop.roll.values()[0])
			await wait(0.3)],
		["valves on a rig", with_goal("blowout"), func() -> void:
			for i in 2:
				for k in a.goal.Valves.NOTCHES:
					a.goal.pull(i)
			await wait(0.5)],
		["a derrick that falls", with_goal("blowout", "vent"), func() -> void: # with crates that don't burn, or the fire goes on while both games are compared
			a.goal.shares.fill(1.0)
			await wait(1.5)
			a.goal.next_kill = INF],
		["the crane goes", 7, func() -> void:
			await until(func() -> bool: return a.crane.mood == "goes" and a.crane.t > 2, 9)],
		["a corner is down", 7, func() -> void:
			await until(func() -> bool: return a.crane.mood == "goes", 9)
			a.crane.t = 9.7
			await until(func() -> bool: return a.crane.mood == "hangs", 3)
			var k: int = range(4).filter(func(i: int) -> bool: return a.crane.chains[i].yours)[0]
			a.crane.strain(k, 1.0, a.level.position + a.crane.chains[k].at)
			await until(func() -> bool: return not a.crane.falling.is_empty(), 4)],
		["the crane comes home", 7, func() -> void:
			await until(func() -> bool: return a.crane.mood == "goes", 9)
			a.crane.t = 9.7
			await until(func() -> bool: return a.crane.mood == "hangs", 3)
			a.crane.home()],
		["a blackout", 2, func() -> void: await wait(0.3)],
		["holes in the walls", 2, func() -> void:
			await until(func() -> bool: return a.level.has_meta("dressed"), 9)
			var walls: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "#" and a.holes.may_fall(c))
			var at: Vector3 = a.cell_center(walls[0].x, walls[0].y) + Vector3.UP * (a.level.global_position.y + 1.2)
			a.holes.shot(at + Vector3.RIGHT, 0.6, Vector3.LEFT)
			a.holes.falls(walls[-1], Vector3.LEFT)
			await wait(0.4)
			check(a.holes.gone.size() > 0 and a.map[walls[-1]] == ".", "a wall has holes, and another wall is down")],
		["a fire", 2, func() -> void:
			await until(func() -> bool: return a.level.has_meta("dressed"), 9)
			var pews: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "c" and a.blaze.what(c) != "")
			check(pews.size() > 1 and a.blaze.catches(pews[0], a.blaze.spot(pews[0]) + Vector3.UP, 99), "a pew burns (%d pews)" % pews.size())
			await wait(3.0)
			a.blaze.catches(pews[-1], a.blaze.spot(pews[-1]) + Vector3.UP, 99)
			await wait(0.4)],
		["the horde", 16, func() -> void:
			a.horde.prepare()
			await until(func() -> bool: return a.horde.is_ready() and a.level.has_meta("dressed"), 20)
			a.goal = null
			a.rush.tides = 2
			a.rush.tide = 1
			a.timer = 0.0
			var said: String = a.rush.cheat("horde")
			check(a.horde.is_there(), "the horde comes (%s)" % said)
			await wait(1.0)
			a.timer = INF], # and the tide waits
		["the grave for the limbs", plain(6), func() -> void:
			var e = put("walker", a.player.position + Vector3(0, 0, 4), 0)
			await wait(0.2)
			for i in [3, 5, 7]:
				e.sever(i, Vector3.UP * 2)
			a.slay(e)
			await wait(1)
			a.rest.find_hole(a.player.position)
			check(a.rest.hole.is_finite(), "a grave opens for the limbs")
			await wait(1)],
		["holes in the next floor", 3, func() -> void:
			a.to_spawn = 0
			a.slay_all()
			await wait(0.3)
			a.floor_cleared()
			await until(func() -> bool: return a.next and a.is_up() and a.next.has_meta("dressed"), 12)
			break_upstairs(0)
			await wait(0.4)
			check(broken_upstairs()[0].size() > 0, "the next floor has holes")]
	])

# What came in the night to 2026-12-29, for a friend who comes in the middle of the event.
func amid3() -> void:
	await friends_join([
		["the helicopter", 0, func() -> void:
			a.timer = 2.0
			a.wants_arrival = true
			check(a.arrives() and a.arrival.joins(), "ONE climbs out")
			await until(func() -> bool: return a.arrival.t > a.Arrival.LIFTS + 4, 20)],
		["doorways and windows down", 4, func() -> void:
			await until(func() -> bool: return a.level.has_meta("dressed"), 9)
			var frames: Array = a.holes.frames().keys()
			frames.sort()
			for cell: Vector2i in [frames[0], frames[-1]]:
				a.holes.falls(cell, Vector3.LEFT)
			var walls: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "#" and a.holes.may_fall(c))
			for k in 5:
				for i in 12:
					a.holes.bullet(a.cell_center(walls[k * 4].x, walls[k * 4].y) + Vector3(0.9, a.level.global_position.y + 1.4 + i * 0.05, 0), 2.0, Vector3.LEFT)
			await wait(0.8)
			check(a.holes.fallen.size() >= 2, "doorways and windows are down (%d)" % a.holes.fallen.size())],
		["the floor breaks", 12, func() -> void:
			await until(func() -> bool: return a.level.has_meta("dressed"), 9)
			for k in 6:
				put("walker", a.player.position + Vector3(k % 3 - 1, 0, 3 + k / 3), 0)
			check(a.freefall.goes(), "the floor cracks")
			check(await until(func() -> bool: return a.freefall.how == "falls", 12), "and ONE falls")],
		["ONE on a brute", plain(6), func() -> void:
			var me = a.player
			var b = put("brute", me.position - me.basis.z * 1.5, 0)
			b.health = 5000
			b.max_health = 5000
			b.rotation.y = me.rotation.y
			me.grabs.Ride.new(me, b)
			await wait(0.9)
			check(me.holds.has("ride"), "ONE sits on the brute")
			me.set_physics_process(false)], # and the brute stands still while both games are compared
		["the Climber's lightning", 10, func() -> void:
			a.boss_due = false
			a.spawn_enemy("climber")
			var b = a.boss
			await until(func() -> bool: return b.act == "hangs", 12)
			b.draws_lightning()
			await until(func() -> bool: return b.antenna.rounds >= 1 and not b.antenna.loaded, 12)
			b.antenna.wears(0.5 * b.antenna.LASTS)
			calm_down(b)
			await wait(0.5)
			check(b.antenna.rounds >= 1 and b.antenna.stage >= 1, "lightning has struck, and the antenna is bent (%d, %d)" % [b.antenna.rounds, b.antenna.stage])],
		["the fallen skyscraper", with_goal("bridge"), func() -> void:
			var b = a.goal.bridge
			b.begins()
			b.t = b.SLAMS - 0.1
			await wait(1)
			b.strain(0, 1.0, b.look.pipe_at(0))
			await wait(0.5)
			a.goal.shares[b.HOLD] = 0.5
			b.process_mode = Node.PROCESS_MODE_DISABLED # or the clock runs on while both games are compared
			check(b.is_open(), "the tower lies there")],
		["half of the shops bought", plain(6), func() -> void:
			a.to_spawn = 0
			a.slay_all()
			await wait(0.3)
			a.floor_cleared()
			await until(func() -> bool: return a.next and a.is_up() and a.next.has_meta("dressed") and a.yard.coffins.size() > 0, 15)
			a.cash = 90000
			a.player.loadout.take("rifle")
			var part: String = a.Guns.Extras.Sets.of("rifle")[0]
			a.player.loadout.add_extra(part)
			await wait(0.5)],
	])

# And the worm.
func amid4() -> void:
	await friends_join([
		["the tunnels of the worm", with_room(6), func() -> void:
			await until(func() -> bool: return a.level.has_meta("dressed"), 9)
			a.worm.calls()
			await until(func() -> bool: return a.worm.mood == "goes", 15)
			await until(func() -> bool: return a.worm.mood == "", 25)
			if a.player.edge.how:
				a.player.edge.ends()
			check(a.Worm.Tunnel.mouths(a).size() > 0, "the worm has left holes")],
		["the worm on the way", with_room(6), func() -> void:
			await until(func() -> bool: return a.level.has_meta("dressed"), 9)
			for tries in 4: # until the worm has found a way
				if a.worm.mood == "":
					a.worm.calls()
					await until(func() -> bool: return a.worm.mood == "signs" or not a.worm.asked, 9)
			check(await until(func() -> bool: return a.worm.mood == "goes", 9), "the worm comes")],
	])

# The first floor from there on that a worm could have.
func with_room(n: int) -> int:
	while not load("res://game/worm.gd").may_have(1, n):
		n += 1
	return n

# An ordinary floor, from this one on.
func plain(n: int) -> int:
	while a_goal(n) or n % 5 == 0 or load("res://game/floors.gd").plan_of(1, n) == "crane" or load("res://game/floors.gd").slabbed(1, n):
		n += 1
	return n

func with_goal(what: String, crate := "") -> int:
	var n := 6
	while a_goal(n) != what or crate and load("res://game/floors.gd").theme(1, n).crate != crate:
		n += 1
	return n

func under_slab() -> int:
	return load("res://game/floors.gd").slab_floor(1)

func a_goal(n: int) -> String:
	return load("res://game/goals.gd").of(1, n)

func friends_join(scenes: Array) -> void:
	for s: Array in scenes:
		var name: String = s[0]
		if who == 0:
			if not a:
				a = await new_game(false)
				current_scene = a
				if s[1] == 0: # the first floor hasn't begun yet
					a.timer = INF
				await until(func() -> bool: return a.coop.leads(), 20)
				a.player.god = true
			check(await until(func() -> bool: return a.coop.mates.is_empty(), 30), "%s: ONE is alone" % name)
			if name == "a blackout":
				a.Floors.picked[2] = {plan = "yard" if a.Floors.NAMES.has("yard") else a.Floors.NAMES.keys()[1], twist = "blackout"}
			if name not in ["the first tide", "the helicopter"]:
				a.go_to_floor(s[1])
			a.rare.clear()
			await until(func() -> bool: return a.wave == s[1], 9)
			if s[1] > 0:
				a.timer = INF
			await wait(0.6)
			await s[2].call()
			if a.next:
				FileAccess.open(notes + "/stairs " + name, FileAccess.WRITE).close()
			FileAccess.open(notes + "/ready " + name, FileAccess.WRITE).close()
		else:
			check(await until(func() -> bool: return FileAccess.file_exists(notes + "/ready " + name), 60), "%s: time to join" % name)
			Coop.Net.join(code)
			a = await new_game(false)
			current_scene = a
		check(await until(func() -> bool: return a.coop.net.is_in() and a.coop.mates.size() == 1 and a.wave > 0 and not a.coop.waiting, 25), "%s: a player joins" % name)
		a.player.god = true
		a.coop.think = INF
		if who == 0:
			a.timer = maxf(a.timer, 9.0)
		await wait(0.9)
		if a.next or FileAccess.file_exists(notes + "/stairs " + name): # still on the way down for the friend, or not even begun
			check(await until(func() -> bool: return a.next and a.is_up() and a.next.has_meta("dressed") and a.up_due.is_empty() and a.upper.holes.was.is_empty(), 12), "the next floor is there")
		if name == "the first breath": # the clock of the first breath has been stopped, so the lamps of ONE are all out by now, and the lamps of TWO still go out one after another
			await until(func() -> bool: return a.rush.lamps.all(func(l: Dictionary) -> bool: return l.turns == INF), 6)
		if name == "the floor breaks": # the friend came in the middle of the fall, and waits on the floor below
			check(await until(func() -> bool: return a.freefall.how == "" and a.level.visible, 26), "everybody is on the same floor")
			await wait(1.5)
		if name == "ONE on a brute" and who == 1:
			var b = of_kind("brute")[0]
			var off: Vector3 = a.coop.mates.values()[0].parts[-1].global_position - b.position
			check(b.ridden == 0 and off.y > 1.3 and Vector2(off.x, off.z).length() < 1.6, "a player who comes then sees the friend on the brute's back (%s)" % off)
		if name == "the worm on the way": # the friend sees the rest of the pass, and the same walls and the same floor are gone in the end
			check(who == 0 or a.worm.way != null, "TWO sees the worm on the way ('%s', %.1f of %.1f m)" % [a.worm.mood, a.worm.s, a.worm.ends])
			check(await until(func() -> bool: return a.worm.mood == "", 26), "until the worm is gone")
			await wait(1.5)
		check(await until(func() -> bool: return a.level.has_meta("dressed") or s[1] == 0, 12), "%s: the floor is dressed" % name)
		if name == "a won bell": # the friend's bell begins to swing later
			await until(func() -> bool: return a.rush.bell.left <= 0, 12)
		await all_at("in " + name)
		await wait(0.2)
		var sees := {}
		for k in 3: # something may just be on the way
			sees = whole_game()
			FileAccess.open(notes + "/%d.%s %d" % [who, name, k], FileAccess.WRITE).store_string(var_to_str(sees))
			await wait(0.4)
		await all_at("seen " + name)
		if who == 0:
			var least: Array = []
			for k in 3:
				var mine: Dictionary = str_to_var(FileAccess.get_file_as_string(notes + "/0.%s %d" % [name, k]))
				var from_friend: Dictionary = str_to_var(FileAccess.get_file_as_string(notes + "/1.%s %d" % [name, k]))
				var off := mine.keys().filter(func(key: String) -> bool: return not is_same_there(key, mine[key], from_friend[key])).map(func(key: String) -> String: return "\n     %s: %s and %s" % [key, str(mine[key]).left(300), str(from_friend[key]).left(300)])
				if k == 0 or off.size() < least.size():
					least = off
			check(least.is_empty(), "%s: a player who comes then has all of the event%s" % [name, "".join(least)])
			print("     ", str(sees).left(700))
			a.player.set_physics_process(true)
		if name == "the first breath": # which has never been wrong but on this floor
			if who == 1:
				a.rush.bell.struck(a.rush.bell.middle(), Vector3.RIGHT)
			check(await until(func() -> bool: return a.rush.bell.rung and a.rush.bell.left > 0, 4), "%s: a player who has just come can ring the bell, for both" % name)
			check(await until(func() -> bool: return "fire_bell" in a.heard or "ship_bell" in a.heard or "gallows_bell" in a.heard, 3), "both players hear the bell after joining")
		if name == "one generator runs":
			check(await until(func() -> bool: return get_node_count_in_group("playing_idle_motor") == 1, 20), "one generator hum on each machine")
		if name == "the current is back":
			check(await until(func() -> bool: return get_node_count_in_group("playing_idle_motor") == 3, 4), "all three generators hum on each machine")
		if name == "a won bell":
			check(a.yard.picks == 2 and a.yard.coffins.size() == 3, "%s: one more coffin for each (%d)" % [name, a.yard.picks])
		await all_at("done " + name)
		if who == 1:
			a.free()
			a = null
			Coop.Net.leave()
			await wait(0.3)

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

# Steps over the player's head go on while both games are written down, and the clock of a friend who has just come begins once the friend's floor is built: up to three seconds behind.
func is_same_there(key: String, mine: Variant, from_friend: Variant) -> bool:
	if key == "steps":
		return mine.size() == from_friend.size() and range(mine.size()).all(func(k: int) -> bool: return absi(mine[k] - from_friend[k]) <= 6)
	return str(mine) == str(from_friend)

func whole_game() -> Dictionary:
	var R = a.rush
	var c = a.coop
	var tags: Array = c.roll.keys()
	tags.sort()
	var broken: Array = a.holes.gone.keys().filter(func(c: Vector2i) -> bool: return a.holes.kind(c) != "") # of a wall that is down only one player knows which blocks went first
	broken.sort()
	var burnt: Array = a.blaze.black.keys()
	burnt.sort()
	var pals: Array = c.pals.keys()
	pals.sort()
	return {
		up_there = broken_upstairs() if a.next and a.is_up() else [], pals = pals.map(func(t: int) -> Array: return [t, c.pals[t].kind, c.pals[t].whose, c.gone_of(c.pals[t]), c.pals[t].is_in_group("enemies"), c.pals[t].is_in_group("allies"), c.pals[t].feud.friend]), hung = a.level.get_children().filter(func(l: Node) -> bool: return l is OmniLight3D and l.has_meta("shine")).size(),
		horde = [a.horde.place.cell, a.horde.place.out, a.horde.gone >= 0] if a.horde.is_there() else [],
		burnt = burnt.map(func(c: Vector2i) -> Array: return [c, c in a.blaze.cells]),
		holes = broken.filter(func(c: Vector2i) -> bool: return c not in burnt).map(func(c: Vector2i) -> Array: return [c, a.map[c], hash(a.holes.gone[c])]), walls = a.map.values().count("#"),
		rags = a.clings.hung().reduce(func(sum: int, m: Node) -> int: return m.get_meta("on").values().reduce(func(n: int, all: Array) -> int: return n + all.size(), sum), 0), # what still hangs on the walls
		wave = a.wave, alive = a.alive, to_spawn = a.to_spawn, who = tags.map(func(t: int) -> String: return c.roll[t].kind), last = is_instance_valid(R.last_one) and R.last_one.final, storms = tags.map(func(t: int) -> bool: return c.roll[t].storms),
		bell = [R.bell.rung, R.bell.dumb, R.bell.left > 0, R.bell.is_visible_in_tree()] if R.bell else [], won = R.won, lamps = R.lamps.map(func(l: Dictionary) -> bool: return l.out), mood = R.mood, dark = R.dark, tides = [R.tides, R.tide],
		over = [R.above.waiting(), R.above.many], steps = R.above.stepped.duplicate(), night = [a.debt.phase, a.debt.coming.size(), a.debt.climbing.size()],
		derrick = [a.rig.derrick.is_down(), a.level.get_meta("wrecks", []).size()] if a.rig and a.rig.derrick else [],
		worm = [a.Worm.Tunnel.mouths(a), a.level.get_meta("wrecks", []).filter(func(w: Array) -> bool: return w[0] == "arch").size(), a.worm.left],
		goal = [a.goal.kind, a.goal.done, a.goal.gone, a.goal.shares.map(func(x: float) -> float: return snappedf(x, 0.25)), a.goal.marks.size(), a.goal.bites if not a.coop.leads() or a.goal.kind != "drill" else a.goal.bites] if a.goal else [],
		cut = a.shell.lamps.map(func(l: Dictionary) -> bool: return l.get("cut", false)) if a.shell else [],
		slab = [a.slab.mood, a.slab.gone, a.slab.chains.map(func(x: Dictionary) -> bool: return x.left > 0)] if a.slab else [],
		crane = [a.crane.mood, snappedf(a.crane.out, 0.34), a.crane.chains.map(func(x: Dictionary) -> String: return x.state), a.crane.falling.get("k", -1), a.crane.homeward] if a.crane else [],
		wrecked = broken_on(a.holes, a.map, a.shell).slice(1), antennas = tags.filter(func(t: int) -> bool: return c.roll[t].kind == "climber").map(func(t: int) -> Array: return [c.roll[t].antenna.stage, c.roll[t].antenna.rounds]),
		twist = a.twist(), brought = a.carriers.came, boss = a.boss_due, grave = a.rest.hole.snappedf(0.1) if a.rest.hole.is_finite() else null, strays = a.rest.strays.filter(func(s) -> bool: return s.mood in ["crawls", "squeezes"]).size(), next = a.next != null, picks = a.yard.picks if a.next else 0,
	}

# --- The worm (worm.gd) ---

# Both see the same worm eat the same walls. TWO is swallowed and beats a way out, both hurt the worm, and the worm bursts for both.
func eaten() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.player.god = true
	var n := with_room(6)
	await all_go_to(n - 1) # so that both know the floor below
	await wait(0.5)
	await all_go_to(n)
	a.timer = INF
	await wait(1.0)
	await empty_floor()
	await comes_for_both("first")
	check(await until(func() -> bool: return a.worm.mood == "", 25), "the worm has gone")
	check(a.Worm.Tunnel.mouths(a).size() > 0, "and left %d holes" % a.Worm.Tunnel.mouths(a).size())
	if a.player.edge.how:
		a.player.edge.ends()
	await same_world("after the worm")
	await comes_for_both("second")
	if who == 1:
		await until(func() -> bool: return a.worm.mood == "goes", 9)
		for i in 400:
			if a.worm.gullet or a.worm.mood != "goes":
				break
			var at: Vector3 = a.worm.way.at(a.worm.s + 1.2).origin
			if at.y > a.level.position.y:
				a.player.edge.ends()
				a.player.position = Vector3(at.x, a.level.position.y + 0.05, at.z)
				a.player.velocity = Vector3.ZERO
			await frames(1)
		check(a.worm.gullet != null, "TWO is swallowed")
		for k in 7:
			a.player.holds.hit()
			await wait(0.2)
		check(await until(func() -> bool: return a.worm.gullet == null and a.player.is_on_floor() and a.player.position.y > a.level.position.y - 0.1, 5), "and beats a way out")
	check(await until(func() -> bool: return a.worm.mood == "", 25), "the worm has gone again")
	await all_at("the worm has gone again")
	check(await until(func() -> bool: return a.worm.health < a.worm.full * 0.7, 3), "both know how badly the worm is hurt (%d of %d)" % [a.worm.health, a.worm.full])
	await comes_for_both("third")
	await until(func() -> bool: return a.worm.mood == "goes" and a.worm.is_out(), 15)
	if who == 0: # as if an iron coffin held the worm
		a.coop.net.tell("worm", ["held", a.wave, a.worm.s, true])
		a.worm.held = a.worm.GRIP
	check(await until(func() -> bool: return a.worm.held > 0, 3), "the worm stands still for both")
	if who == 1:
		a.worm.hurts(a.worm.full)
	check(await until(func() -> bool: return a.worm.mood == "dying", 6), "the worm dies for both")
	check(await until(func() -> bool: return a.carriers.loose.values().any(func(l: Variant) -> bool: return is_instance_valid(l) and l.get("swallowed") == true), 6), "and what was in the worm lies there for both")
	check(await until(func() -> bool: return a.worm.mood == "" and a.worm.body == null, 25), "until the worm is gone")
	await all_at("the end of the worm")
	# Down a tunnel: the first player hangs there and waits for the friend.
	var hole: Vector3 = a.Worm.Tunnel.mouths(a)[0]
	if a.player.edge.how:
		a.player.edge.ends()
	if who == 1:
		check(await until(func() -> bool: return a.worm.inside.get(a.coop.net.here.keys().filter(func(id: int) -> bool: return id != a.coop.net.me)[0], false), 9), "TWO knows that ONE hangs in the tunnel")
		await wait(1.5) # until ONE hangs deep enough
		check(a.wave == n, "and ONE waits")
	a.player.position = hole + Vector3(0.3 * who, 0.2, 0) + Vector3.UP * a.level.position.y
	a.player.velocity = Vector3.ZERO
	check(await until(func() -> bool: return a.wave == n - 1, 12), "both slide down to the floor below ")
	check(await until(func() -> bool: return a.player.is_on_floor() and not a.player.holds.has("gullet"), 5), "and stand there")
	await all_at("down the tunnel")
	await wait(1.0)
	a.free()

func comes_for_both(which: String) -> void:
	await all_at(which + " worm")
	if who == 0:
		a.worm.calls()
	check(await until(func() -> bool: return a.worm.mood == "signs", 12), "the %s worm comes for both" % which)
	FileAccess.open(notes + "/%d.way %s" % [who, which], FileAccess.WRITE).store_string(str([a.worm.from, a.worm.to, a.worm.over, a.worm.meal]))
	await all_at("the way of the %s worm" % which)
	check(FileAccess.get_file_as_string(notes + "/0.way " + which) == FileAccess.get_file_as_string(notes + "/1.way " + which), "the same way, and the same walls to eat")

# HANGMAN'S ROPE among three (ropes.gd): ONE and TWO each tie two enemies together, and THREE comes later and sees both ropes. Then both enemies of ONE are gone in the
# same step, and TWO leaves with a rope still tied.
func roped() -> void:
	var pair := []
	if who == 2:
		await until(func() -> bool: return FileAccess.file_exists(notes + "/0.tied") and FileAccess.file_exists(notes + "/1.tied"), 60)
		await enter_room()
	else:
		await in_order([0, 1])
		await enter_room()
		a.player.god = true
		a.timer = INF
		await all_at("both", 2)
		a.player.position = Vector3(8 + who * 12, 0, 24)
		for k in 2:
			var one := put("walker", Vector3(6 + who * 12 + k * 4, 0, 14), who)
			one.max_health = 9000
			one.health = 9000
			pair.append(one)
		await wait(0.5)
		var rope = a.ropes.strings([pair[0], 0], [pair[1], 0], 2.3)
		check(rope.tied >= 0 and not rope.going, "a rope between two enemies")
		FileAccess.open(notes + "/%d.tied" % who, FileAccess.WRITE).close()
	a.player.god = true
	a.timer = INF
	var others := func(from: int) -> Array: return a.ropes.all.filter(func(r) -> bool: return r.from_friend and not r.going and is_instance_valid(r.by) and r.by == a.coop.mates.get(from))
	var sees := func(from: int) -> bool: return who == from or others.call(from).any(func(r) -> bool: return r.enemy(0) != null and r.enemy(1) != null)
	check(await until(func() -> bool: return a.coop.mates.size() == 2, 25), "three play")
	check(await until(sees.bind(0), 12), "the rope of ONE is there")
	check(await until(sees.bind(1), 12), "and the rope of TWO")
	await all_at("two ropes")
	if who == 0:
		for one in pair:
			one.free()
		check(await until(func() -> bool: return a.ropes.all.all(func(r) -> bool: return r.from_friend), 9), "both enemies are gone at once, and the rope falls")
	else:
		check(await until(func() -> bool: return others.call(0).is_empty(), 9), "both enemies of ONE are gone at once, and the rope with the enemies")
	await all_at("one rope")
	if who == 1:
		goes()
		await wait(0.5)
		a.free()
		a = null
		return
	check(await until(func() -> bool: return a.coop.mates.size() == 1, 25), "TWO leaves")
	check(await until(func() -> bool: return a.ropes.all.is_empty() and not a.ropes.lines.visible, 9), "and the rope of TWO doesn't hang there for ever (%d)" % a.ropes.all.size())
	await all_at("no rope", 1)

# --- Everybody does everything new at the same time (the night to 2026-12-29) ---

# Three players (or four, with many=4 in coop.sh) over a line that is slow, stops and loses packets: all of the players break walls, doorways and windows here and upstairs, change the parts on the
# guns, burn things and meet lightning, one player leaves in the middle and comes back, and in the end everybody has the same world.
func storm() -> void:
	delay = 0.15
	loses = 0.03
	bad_line = true
	await in_order(range(many))
	await enter_room(false)
	a.player.god = true
	var jumps := []
	watch_all(jumps)
	await all_go_to(4)
	await wild(9)
	await same_world("a floor full of holes")
	if who == 2: # the line of THREE breaks for a while, and the game goes on alone meanwhile
		goes()
		a.free() # at once, or the old game rings again
		a = null
		await wait(1.0)
		Coop.Net.join(code)
		await enter_room(false)
		a.player.god = true
	else:
		await wait(0.5)
		await wild(4)
	if not a.coop:
		return
	check(await until(func() -> bool: return a.coop.mates.size() == many - 1 and not a.coop.waiting, 25), "all are there again")
	await same_world("after THREE came back")
	if who == 0: # the leader
		a.to_spawn = 0
		a.slay_all()
		await wait(0.3)
		a.floor_cleared()
	check(await until(func() -> bool: return a.next and a.is_up() and a.next.has_meta("dressed"), 20), "the next floor hangs over everybody")
	await wild(5, true)
	await same_world("holes in the next floor")
	a.player.position = a.by_stairs((who - 1) * 0.6, 1.7) + Vector3.UP * (a.next.global_position.y + 0.1)
	check(await until(func() -> bool: return a.wave == 5, 25), "everybody arrives")
	a.timer = INF
	await wait(1.0)
	await same_world("upstairs")
	print("     jumps: %d, the longest %.1f m, %s" % [jumps.size(), jumps.map(func(j: Array) -> float: return j[1]).max() if jumps else 0.0, jumps.slice(0, 6)])
	bad_line = false
	await all_at("the end")

func all_go_to(n: int) -> void:
	if who == 0:
		a.go_to_floor(n)
	check(await until(func() -> bool: return a.wave == n and a.level.has_meta("dressed"), 20), "everybody is on floor %d" % n)
	if not a.goal: # on a floor with a job the leader's game alone decides how many come (goals.gd), and tells nobody
		a.to_spawn = 30
	await all_at("floor %d" % n)

# So many seconds of breaking and changing, a deed ten times a second. up: on the next floor, from the stairs.
func wild(secs: float, up := false) -> void:
	var p = a.player
	var end := Time.get_ticks_msec() + secs * 1000
	while Time.get_ticks_msec() < end:
		await wait(0.1)
		var map: Dictionary = a.upper.map if up else a.map
		var shell = a.upper.shell if up else a.shell
		var ground: float = a.next.global_position.y if up else a.level.global_position.y
		var walls: Array = map.keys().filter(func(c: Vector2i) -> bool: return map[c] in ["#", "c", "D"])
		walls.sort()
		var cell: Vector2i = walls[randi() % mini(walls.size(), 14)] # everybody at the same few walls
		var at: Vector3 = a.cell_center(cell.x, cell.y) + Vector3(randf_range(-1, 1), ground + randf_range(0.2, 3.8), randf_range(-1, 1))
		var way := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		match randi() % 10:
			0: a.explode(at, randf_range(2, 4))
			1: a.holes.shot(at, randf_range(0.3, 1.2), way)
			2, 3, 4, 5:
				for k in 5:
					a.holes.bullet(at + Vector3(randfn(0, 0.2), randfn(0, 0.2), randfn(0, 0.2)), randf_range(0.5, 2.5), way)
			6: a.pierce(at - way * 4, at + way * 4)
			7:
				var id: String = p.weapon().id
				var parts: Array = a.Guns.Extras.Sets.of(id)
				if parts and randf() < 0.7:
					p.loadout.add_extra(parts.pick_random())
				else:
					p.loadout.take(["rifle", "smg", "sawed_off", "minigun"].pick_random(), randi() % 3)
			8:
				if shell and shell.doors:
					var door: Vector2i = shell.doors.keys().pick_random()
					if up:
						a.up_there("shell", "break_door", [door, way])
					else:
						shell.break_door(door, way)
			9:
				if not up:
					a.blaze.heat(at, 2.0)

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
	await until(func() -> bool: return a.up_due.is_empty() and a.holes.was.is_empty(), 5)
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
				if absi(much) > 128: # an eighth of the cell
					far[cell] = [mine_blocks.get(cell, 0), other_blocks.get(cell, 0)]
			if far:
				off.append("%s, blocks: %s" % [floor_, far])
			print("     %s: %d cells with holes %s, blocks apart in %d cells" % [at, mine_blocks.size(), floor_, mine_blocks.merged(other_blocks).keys().filter(func(cell: Vector2i) -> bool: return mine_blocks.get(cell, 0) != other_blocks.get(cell, 0)).size()])
		check(off.is_empty(), "%s: the same world as %s%s" % [at, ["ONE", "TWO", "THREE", "FOUR"][i], "".join(off.map(func(line: String) -> String: return "\n     " + line))])
	await all_at("compared " + at)

# Notes how far friends and the zombies of friends jump in one frame, all the time.
func watch_all(jumps: Array) -> void:
	var was := {}
	var level := ""
	var took := 0.0
	while a == null or is_instance_valid(a):
		await process_frame
		if not is_instance_valid(a) or not a.coop or a.coop.waiting:
			was.clear()
			continue
		var most := 0.4 + HURRIES * took
		var moved := took
		took = a.get_process_delta_time()
		var places := {}
		for e: Variant in a.coop.roll.values():
			if is_instance_valid(e) and not a.coop.mine(e) and e.health > 0 and e.rising <= 0 and not e.parts:
				places[e.tag] = e.position
		for id: int in a.coop.mates:
			if a.coop.mates[id].visible:
				places[-1 - id] = a.coop.mates[id].position
		if level == str(a.level.get_instance_id()):
			for n: int in places:
				if was.has(n) and places[n].distance_to(was[n]) > most:
					jumps.append(["a friend" if n < 0 else a.coop.roll[n].kind, snappedf(places[n].distance_to(was[n]), 0.1), roundi(moved * 1000)])
		level = str(a.level.get_instance_id())
		was = places

# ONE rides a brute that hunts TWO (ride.gd), and TWO sees the rider on the brute's back, enemies who fly, and the hole in the parapet.
func rides() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	var p = a.player
	p.god = true
	var Ride = p.grabs.Ride
	var at := Vector3(18, 0, 22)
	p.position = at if who == 0 else at + Vector3(9, 0, -8)
	p.rotation.y = 0.0
	await wait(1.0)
	await all_at("ready to ride")
	if who == 0:
		var b: Node3D = put("brute", at + Vector3(0, 0, -1.6), 1, 0.0)
		b.health = 5000
		b.max_health = 5000
		b.attack = 999.0
		for k in 4:
			put("walker", at + Vector3((k % 2) * 0.8 - 0.4, 0, -8.0 - k), 0, 0.0)
	check(await until(func() -> bool: return a.coop.roll.size() == 5, 6), "everybody knows the enemies")
	var brute: Node3D = of_kind("brute")[0]
	await all_at("the brute is there")
	if who == 0:
		Ride.new(p, brute)
		check(p.holds.has("ride") and a.coop.mine(brute), "sits on the brute, and the brute belongs to the rider")
	else:
		var mate = a.coop.mates.values()[0]
		var up := func() -> bool: # head over the brute's shoulders, and right behind the neck
			var off: Vector3 = mate.parts[-1].global_position - brute.position
			return off.y > 1.3 and (off * Vector3(1, 0, 1)).length() < 1.6
		check(await until(up, 6), "sees the friend on the brute's back")
		check(not Ride.can(brute), "and can't climb up as well")
		check(await until(func() -> bool: return brute.velocity.length() > 0 or brute.position.distance_to(at) > 5, 6), "sees the brute run")
		var far := 0.0
		for i in 40:
			await create_timer(0.0).timeout # after `run` in mate.gd has put the friend there, as the screen shows both
			if brute.ridden >= 0:
				far = maxf(far, ((mate.parts[-1].global_position - brute.position) * Vector3(1, 0, 1)).length())
		check(far < 1.3, "with the friend always on the back (%.2f m at most)" % far)
	check(await until(func() -> bool: return a.coop.roll.values().filter(func(e: Node3D) -> bool: return e.kind == "walker").size() <= 2, 10), "enemies die under the feet")
	await all_at("run over")
	if who == 0 and p.holds.has("ride"):
		p.holds.on.ride.jumps()
		check(not p.holds.has("ride") and brute.clutch == null, "jumps off")
	await wait(3.0)
	await same("the brute without the rider")
	# The parapet
	var there: Array = p.edge.nearest()
	if who == 0:
		Ride.tears_out(a, there[1].foot + there[1].off * 0.2)
	check(await until(func() -> bool: return a.Enemy.Boss.Wreck.list(a).size() == 1, 6), "the piece of parapet is gone for everybody")
	await all_at("the end")
