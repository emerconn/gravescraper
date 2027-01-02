extends "res://test/test_coop.gd"
# Whatever one player does, breaks or blows up, the friends see. test/coop.sh starts the players: SUITES=climb scripts/test.sh

# Notes who's suddenly somewhere else on the screen: friends, and zombies that hunt friends. A friend or zombie that is behind goes eight times the missing way in a
# second, and up to 14 metres may be missing (`catch_up` in mate.gd). Everybody has moved for as long as the frame before this frame took, and frames are uneven on a busy machine.
const HURRIES := 14.0 * 8
const Bets := preload("res://game/bets.gd")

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
		for k in Host.RATE * Wire.SILENT * 2: # far too many messages at once. Only some too many, and a host who reads slowly has allowed some more by then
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

func climb() -> void:
	await in_order([0, 1])
	await enter_room(false)
	var p = a.player
	a.Floors.grown.assign(["march", "glass"] if who == 0 else ["gas"]) # each player's own tree (nails.gd), and the first player leads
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
	check(a.Floors.grown == ["march", "glass"], "the choice of floors comes from the tree of the player who leads %s" % [a.Floors.grown])
	await same("the third floor")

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
	check(s.broken() == [[3], [panel], [door], [], [s.doors.keys()[0]], [], []], "and nothing else %s" % [s.broken()])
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
	var n: int = range(6, 60).filter(func(k: int) -> bool: return a.Goals.of(a.tower_seed, k) == "blowout")[0]
	if who == 0:
		a.go_to_floor(n)
	check(await until(func() -> bool: return a.wave == n and a.goal != null and a.goal.valves != null, 10), "both are on a rig with a derrick")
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

func let_go() -> void:
	for key: String in ["shoot", "forward"]:
		Input.action_release(key)

# A fight leaves hardly any zombies, and then there's nothing to compare: waits for more zombies, and hurts the zombies.
func more_come() -> void:
	check(await until(func() -> bool: return a.coop.roll.size() >= 6, 16), "more zombies come for everybody (%d, %s)" % [a.coop.roll.size(), game_now()])
	await havoc(0.4)

func fight() -> void:
	await in_order([1, 2, 0]) # TWO is here first, and leads, unless the line of TWO breaks on a busy machine
	await enter_room()
	var heals := func() -> void: # all the time, also while a player waits for the others: on a busy machine the zombies killed all three meanwhile, the run was over, and no more zombies came
		while is_instance_valid(a) and a.player:
			a.player.health = 100
			await wait(0.1)
	heals.call()
	await wait(1) # for the state of the game
	await all_at("in")
	var first: bool = a.coop.leads()
	var oldest: int = a.coop.net.here.keys().reduce(func(x: int, y: int) -> int: return x if a.coop.net.here[x] < a.coop.net.here[y] else y)
	check(first == (oldest == a.coop.net.me), "the player who has been here longest leads (%s, me %d)" % [a.coop.net.here, a.coop.net.me])
	a.to_spawn = 120 if first else a.to_spawn
	if first:
		FileAccess.open(notes + "/first", FileAccess.WRITE).store_string(str(who))
		a.coop.net.tell("wave", [a.wave, 120])
	check(await until(func() -> bool: return FileAccess.file_exists(notes + "/first") and FileAccess.get_file_as_string(notes + "/first") != "", 10), "one of the players leads")
	var leader := int(FileAccess.get_file_as_string(notes + "/first")) # which process
	check(first == (who == leader), "and only one")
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
	var goes := maxi(leader, 1) # the player who leads just goes away, in the middle of the fight. Never ONE, whose game hosts: without the host everybody goes on alone
	if who == goes:
		FileAccess.open(notes + "/number", FileAccess.WRITE).store_string(str(a.coop.net.me))
		a.free()
		a = null
		Coop.Net.leave()
		FileAccess.open(notes + "/gone", FileAccess.WRITE).close()
		await wait(12)
		return
	await until(func() -> bool: return FileAccess.file_exists(notes + "/gone"), 20)
	await wait(1)
	var number := int(FileAccess.get_file_as_string(notes + "/number"))
	check(a.coop.net.here.size() == many - 1 and a.coop.leads() == a.coop.net.others().all(func(id: int) -> bool: return a.coop.net.here[id] > a.coop.net.here[a.coop.net.me]), "the next one leads (%s, me %d)" % [a.coop.net.here, a.coop.net.me])
	check(a.coop.roll.values().all(func(e) -> bool: return e.whose != number), "nobody hunts a player who's gone")
	await havoc(3)
	await more_come()
	await same("without the player who left", goes)
	for i in 400: # and the floor can still be finished
		if a.next:
			break
		a.to_spawn = 0
		for e in get_nodes_in_group("enemies"):
			if randf() < 0.3:
				e.hurt(500)
		await wait(0.05)
	check(a.next != null, "and the floor still ends")
	await same("cleared", goes)

# A computer that stalls for ten seconds while a friend comes in: the friend begins alone, and takes the game of the friend who wakes up. Before, the zombies from before were missing for good (issue 87, point 25).
func stalls() -> void:
	if who == 0: # only hosts, and passes on what the others say
		await until(func() -> bool: return FileAccess.file_exists(notes + "/1.done") and FileAccess.file_exists(notes + "/2.done"), 90)
		return
	await in_order([1, 2])
	a = await new_game(true)
	current_scene = a
	check(await until(func() -> bool: return a.coop and a.coop.net.is_in(), 25), "is in the room")
	if who == 1:
		check(await until(func() -> bool: return not a.coop.waiting and a.wave > 0, 25), "the first one plays")
		a.timer = INF
		for k in 5:
			put("walker", Vector3(8 + k * 3, 0, 8), 0, 0.0)
		FileAccess.open(notes + "/1.in", FileAccess.WRITE).close()
		await until(func() -> bool: return FileAccess.file_exists(notes + "/2.asks"), 40)
		OS.delay_msec(11000)
	else:
		FileAccess.open(notes + "/2.asks", FileAccess.WRITE).close()
		check(await until(func() -> bool: return a.coop.ahead, 5), "the friend doesn't wait for ever for a computer that is asleep")
	a.timer = INF
	var agree := false # after the stall the line of the sleeping computer may break as well, so both ask again and again
	for k in 60:
		await wait(0.5)
		var tags: Array = a.coop.roll.keys()
		tags.sort()
		FileAccess.open(notes + "/%d.tags" % who, FileAccess.WRITE).store_string(var_to_str(tags))
		await wait(0.2)
		if k > 5 and not agree and FileAccess.file_exists(notes + "/%d.tags" % (3 - who)):
			agree = tags.size() >= 5 and not a.coop.waiting and not a.coop.ahead and a.coop.mates.size() == 1 and str_to_var(FileAccess.get_file_as_string(notes + "/%d.tags" % (3 - who))) == tags
		if agree and FileAccess.file_exists(notes + "/%d.done" % (3 - who)):
			break
		if agree:
			FileAccess.open(notes + "/%d.done" % who, FileAccess.WRITE).close()
	check(agree, "and in the end both are in one game with the same zombies (%d, waiting %s, ahead %s, here %s)" % [a.coop.roll.size(), a.coop.waiting, a.coop.ahead, a.coop.net.here])
	FileAccess.open(notes + "/%d.done" % who, FileAccess.WRITE).close()
	await wait(1)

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
	# The hungry gun: the belly full or empty, the jaw, and the meat that flies into the mouth
	var belly := func() -> float:
		var gun: Node3D = a.coop.mates.values()[0].guns[0].get_child(-1)
		return gun.get_node("belly").scale.x if gun.has_node("belly") else 0.0
	if who == 0:
		p.guns.assign([a.Guns.make("glutton")])
		p.loadout.equip(0)
		p.weapon().fed = 1.0
		await wait(1.0)
	else:
		check(await until(func() -> bool: return belly.call() > 1.15, 6), "TWO sees the full belly of the hungry gun of ONE (%.2f)" % belly.call())
	await all_at("full")
	if who == 0:
		p.weapon().fed = 0.0
		p.weapon().since = 15.0
		await wait(1.0)
	else:
		check(await until(func() -> bool: return belly.call() < 0.95 and belly.call() > 0, 6), "and the empty belly (%.2f)" % belly.call())
	await all_at("empty")
	if who == 0:
		for k in 5:
			p.glutton.serves(p.position + Vector3(0, 1.5, -6), 0.1 * k, 0.1)
		await wait(1.2)
	else:
		check(await until(func() -> bool: return two_sees.call("meat"), 5), "and the meat on the way into the mouth")
	await all_at("meat")
	# The bone gun: the bones of five enemies, and then the barrel of a sixth
	var grown := func(parts: Array) -> bool:
		var gun: Node3D = a.coop.mates.values()[0].guns[0].get_child(-1)
		return parts.all(func(part: String) -> bool: return gun.has_node(part) or gun.find_child(part, true, false) != null)
	var five := {barrel = "bone_barrel_gargoyle", mag = "bone_mag_brute", trigger = "bone_trigger_spitter", sight = "bone_sight_summoner", stock = "bone_stock_runner"}
	if who == 0:
		p.guns.assign([a.Guns.make("bone", 0, "", five)])
		p.loadout.equip(0)
		await wait(1.0)
	else:
		check(await until(func() -> bool: return grown.call(five.values()), 6), "TWO sees the five bones on the bone gun of ONE")
	await all_at("bones")
	if who == 0:
		p.loadout.add_extra("bone_barrel_floater")
		await wait(1.0)
	else:
		check(await until(func() -> bool: return grown.call(["bone_barrel_floater", "bone_mag_brute"]) and not grown.call(["bone_barrel_gargoyle"]), 6), "and another barrel as soon as ONE has the barrel")
	await all_at("barrel")
	if who == 0:
		p.guns.assign([a.Guns.make("pistol")])
		p.loadout.equip(0)
	# A bet: the stone of ONE breaks out of the floor for TWO as well, and costs TWO nothing
	var stones := func() -> int: return a.game.get_children().filter(func(n: Node) -> bool: return n is Bets.Scene and n.how == "won").size()
	if who == 0:
		a.cash = 1000
		a.bets.begins("clean", a.wave)
		a.bets.ends("won")
		check(stones.call() == 1 and a.cash == 1000, "ONE has won a bet, and the stone breaks out of the floor")
	else:
		var had: int = a.cash
		check(await until(func() -> bool: return stones.call() == 1, 5) and a.bets.on.is_empty() and a.cash == had, "TWO sees the stone of ONE, and has no bet and no money of ONE")
	await all_at("bet")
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
		check(get_nodes_in_group("gibs").any(func(b) -> bool: return b is RigidBody3D and b.get_child_count() > 1 and b.get_child(1) is MeshInstance3D and b.get_child(1).mesh == flat), "and the crushed can flies out of the friend's hand")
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
	if who == 1: # TWO brings down a wall, and nobody hears of that, because then the line of TWO breaks
		var walls: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "#" and a.holes.may_fall(c) and c not in a.holes.gone)
		walls.sort()
		var cell: Vector2i = walls[-1]
		a.coop.net.paced = -INF
		for k in 6:
			a.explode(a.cell_center(cell.x, cell.y) + Vector3((k % 2) * 1.6 - 0.8, a.level.global_position.y + 0.6 + k % 3, 0.9), 3.0)
			await wait(0.3)
		check(a.map[cell] == "." and not a.coop.net.said.is_empty(), "a wall falls while the line of TWO is bad")
		a.coop.net.hang_on()
		a.coop.net.paced = 0.0
		check(await until(func() -> bool: return a.coop.mates.size() == many - 1 and not a.coop.waiting and a.coop.net.lost < 0, 25), "and TWO comes back")
	await all_at("TWO is back")
	check(await until(func() -> bool: return a.coop.mates.size() == many - 1 and not a.coop.waiting, 25), "everybody sees everybody")
	await same_world("what TWO broke before the line broke")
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

# THE BOWELS (bowels.gd): both see the same mouths shut and open, the same wounds close, and the heart die once, whichever player shoots.
func mouths() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	a.player.god = true
	var n := range(1, 40).filter(func(k: int) -> bool: return load("res://game/floors.gd").lives(1, k))[0] as int
	if who == 0:
		a.go_to_floor(n)
	check(await until(func() -> bool: return a.wave == n and a.bowels != null and a.level.has_meta("dressed"), 15), "both are on the floor of flesh")
	a.timer = INF
	a.player.position = a.stairs_foot() - Vector3.UP * 1.5 + Vector3(0, 0, who)
	await all_at("flesh")
	var b = a.bowels
	var cell: Vector2i = b.mouths.keys()[-1]
	var m: Dictionary = b.mouths[cell]
	if who == 0:
		b.tells("snaps", cell, 0)
	check(await until(func() -> bool: return m.state == "shuts" and not m.shape.disabled, 3), "ONE makes a mouth snap, and the mouth is shut for both")
	await all_at("shut")
	if who == 1:
		b.struck(b.to_global(m.at) + Vector3.UP, 40, Vector3.LEFT, cell)
	check(await until(func() -> bool: return m.state == "gapes" and m.shape.disabled, 4), "TWO shoots, and the mouth gapes for both")
	await all_at("gapes")
	var wall: Vector2i = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "#" and maxi(absi(c.x - b.heart.x), absi(c.y - b.heart.y)) > 2 and a.map.get(c + Vector2i.RIGHT) == ".")[0]
	for i in 4:
		a.holes.bullet(a.level.position + a.cell_center(wall.x, wall.y) + Vector3(0.95, 1.1 + 0.6 * who + 0.1 * i, 0), 5.0, Vector3.LEFT)
		await wait(0.1)
	await wait(3)
	var lost: int = a.holes.gone[wall].count(1)
	check(lost > 12, "both wound one wall (%d blocks)" % lost)
	check(await until(func() -> bool: return a.holes.gone[wall].count(1) == 0, 30), "and the wound closes for both (%d left)" % a.holes.gone[wall].count(1))
	await all_at("closed")
	a.timer = INF
	b.stabbed(b.to_global(b.middle), 100 + who * 50, Vector3.LEFT)
	check(await until(func() -> bool: return b.health == b.most - 250, 4), "both hurt the heart (%d of %d)" % [b.health, b.most])
	a.timer = INF
	await all_at("hurt")
	if who == 1: # the friend who doesn't lead
		b.stabbed(b.to_global(b.middle), b.most, Vector3.LEFT)
	check(await until(func() -> bool: return b.dead >= 0, 4), "TWO kills the heart, and the heart is dead for both")
	check(await until(func() -> bool: return b.told and b.mouths.values().all(func(o: Dictionary) -> bool: return o.state == "slack"), 6), "every mouth hangs open for both")
	await all_at("dead")

# THE CRACK (rift.gd): one player on each half. Both see the same gap at the same moment, enemies come across for both, and the halves come together for both.
func apart() -> void:
	await in_order([0, 1])
	await enter_room(false)
	a.timer = INF
	a.player.god = true
	var n := range(1, 40).filter(func(k: int) -> bool: return load("res://game/floors.gd").splits(1, k))[0] as int
	if who == 0:
		a.go_to_floor(n)
	check(await until(func() -> bool: return a.wave == n and a.rift != null and a.level.has_meta("dressed"), 15), "both are on the floor that splits")
	a.timer = INF
	var r = a.rift
	var stand := func() -> void:
		a.player.position = a.level.position + Vector3(r.x0 - 4 if who == 0 else r.x1 + 4, 0.05, lerpf(r.from_z, r.to_z, 0.5))
	stand.call()
	await all_at("whole")
	if who == 0:
		r.goes()
	check(await until(func() -> bool: return r.mood == "sways", 14), "the floor splits for both (%s)" % r.mood)
	stand.call()
	await wait(6)
	await all_at("sways") # both look at the clock in the same moment, or a slow machine counts as a wrong clock
	var clock: float = r.t
	FileAccess.open(notes + "/gap %d" % who, FileAccess.WRITE).store_string(str(clock))
	await all_at("clock")
	await wait(0.3)
	var other := float(FileAccess.get_file_as_string(notes + "/gap %d" % (1 - who)))
	check(absf(other - clock) < 1.5, "both see the halves sway by the same clock (%.2f s apart)" % absf(other - clock))
	check(not r.cells.any(func(c: Vector2i) -> bool: return a.map[c] != " "), "and the strip is gone for both")
	a.player.position = a.level.position + Vector3(r.x1 + 4, 0.05, lerpf(r.from_z, r.to_z, 0.4 + 0.2 * who)) # both on one half now, and the enemy on the other
	await wait(0.5)
	if who == 0:
		put("walker", a.level.position + Vector3(r.x0 - 3, 0, lerpf(r.from_z, r.to_z, 0.5)), 1)
	check(await until(func() -> bool: return a.coop.roll.size() >= 1, 5), "both know the enemy")
	var tag: int = a.coop.roll.keys()[0]
	check(await until(func() -> bool: return not a.coop.roll.has(tag) or not is_instance_valid(a.coop.roll[tag]) or a.coop.roll[tag].position.x - a.level.position.x > r.x1 or a.coop.roll[tag].position.y < a.level.position.y - 2, 40), "an enemy jumps over to the players, or falls")
	await all_at("across")
	a.slay_all()
	a.timer = INF
	await wait(1)
	if who == 0:
		r.lets_go()
	check(await until(func() -> bool: return r.mood == "jammed", 12), "the halves come together for both (%s)" % r.mood)
	check(await until(func() -> bool: return r.cells.all(func(c: Vector2i) -> bool: return a.map[c] == "."), 3), "and both can walk across")
	await all_at("jammed")
