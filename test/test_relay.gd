extends SceneTree
# The host's side of the relay (relay.gd) against a pretended relay (turn.gd), all on one computer. The way through two strict routers over that relay is in the suite `routers`.
# docker run --rm -v "$PWD":/game godot-arm --headless --script test/test_relay.gd -- relay

const Relay := preload("res://game/relay.gd")
const Turn := preload("res://test/turn.gd")
const Wire := preload("res://game/wire.gd")
const PORT := 3479

var failed := 0
var server: Turn
var relay: Relay
var friend: PacketPeerUDP
var came := [] # what the host's game has got from the relay
var got: Array[PackedByteArray] = [] # and the friend
var pumps := false

func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	failed += int(not ok)

func until(what: Callable, secs := 4.0) -> bool:
	var end := Time.get_ticks_msec() + secs * 1000
	while not what.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
		if server:
			server.poll()
		if pumps:
			relay.pumps()
		elif relay:
			came.append_array(relay.poll())
		while friend and friend.get_available_packet_count() > 0:
			got.append(friend.get_packet())
	return true

func wait(secs: float) -> void:
	await until(func() -> bool: return false, secs)

func opens(password := "word", secs := 900, host := "127.0.0.1") -> void:
	came.clear()
	got.clear()
	relay = Relay.from(PackedStringArray(["token", str(secs), host, str(PORT), "name", password]))

func writes(what: String, to: Array) -> void:
	friend.set_dest_address(to[0], to[1])
	friend.put_packet(what.to_utf8_buffer())

func has(what: String) -> bool:
	return came.any(func(c: Array) -> bool: return c[0] == what.to_utf8_buffer())

func _initialize() -> void:
	server = Turn.new("127.0.0.1", PORT)
	server.homes = true
	server.lets_in("name", "word", 900)
	friend = PacketPeerUDP.new()
	friend.bind(0, "127.0.0.1")
	var here := ["127.0.0.1", friend.get_local_port()]
	check(Relay.from(PackedStringArray([""])) == null and Relay.from(PackedStringArray(["a", "b", "c", "d", "e", "f"])) == null, "a letter without a sign-in makes no relay")
	check(Relay.reads_place(Relay.place(["203.0.113.7", 40123])) == ["203.0.113.7", 40123] and Relay.attributes(PackedByteArray([1, 2, 3])) == {}, "an address goes into a message and comes out again")

	opens()
	check(await until(func() -> bool: return relay.at.size() == 2), "the relay gives the host's game an address, after asking for the sign-in (%s)" % [server.counts])
	writes("too early", relay.at)
	await wait(0.2)
	check(not has("too early"), "nobody may write there before the host says so")
	relay.permits("127.0.0.1")
	await until(func() -> bool: return relay.asked.is_empty())
	writes("hello", relay.at)
	check(await until(func() -> bool: return has("hello")) and came[-1][1] == here, "then the friend's word arrives, and says where the friend is")
	relay.say(here, "come in".to_utf8_buffer())
	check(await until(func() -> bool: return "come in".to_utf8_buffer() in got), "and the host's answer")
	check(await until(func() -> bool: return relay.bound.size() == 1), "the two get a channel")
	var big := Crypto.new().generate_random_bytes(1392)
	relay.say(here, big)
	friend.set_dest_address(relay.at[0], relay.at[1])
	friend.put_packet(big)
	check(await until(func() -> bool: return big in got and came.any(func(c: Array) -> bool: return c[0] == big)), "the longest packet of ENet goes through whole, both ways")

	server.nonce = "two" # a relay changes that number now and then
	relay.due = 0
	check(await until(func() -> bool: return server.counts.get("error 438", 0) > 0 and server.counts.get(Relay.REFRESH, 0) > 1) and not relay.over, "a new number to mix in doesn't end anything")
	server.lets_in("other", "secret", 900)
	server.people.erase("name")
	relay.renews(PackedStringArray(["token", "900", "127.0.0.1", str(PORT), "other", "secret"]))
	var before: int = server.counts[Relay.REFRESH]
	check(await until(func() -> bool: return server.counts[Relay.REFRESH] > before and relay.asked.is_empty()) and not relay.over, "the next sign-in takes over, while the friend plays")
	writes("still here", relay.at)
	check(await until(func() -> bool: return has("still here")), "and the line goes on")
	relay.close()
	check(await until(func() -> bool: return server.games.is_empty()), "the host gives the address back at the end")

	# A clock that runs a hundred times faster: ten minutes are six seconds, and a permission lasts for three
	Relay.fresh = 2400
	server.speed = 100
	server.lets_in("name", "word", 100000)
	opens()
	relay.permits("127.0.0.1")
	await until(func() -> bool: return relay.at.size() == 2 and relay.asked.is_empty())
	writes("first", relay.at)
	await until(func() -> bool: return has("first") and relay.bound.size() == 1)
	var bindings: int = server.counts[Relay.BIND]
	await wait(14.0)
	writes("much later", relay.at)
	var channel: Array = server.games.values()[0].channels.values()[0] if server.games else [here, 0]
	check(await until(func() -> bool: return has("much later")) and channel[1] > server.now() and server.counts[Relay.BIND] > bindings + 3, "after 23 minutes the address, the permission and the channel are still there (%s)" % [server.counts])
	server.people["name"][1] = server.now() - 1
	check(await until(func() -> bool: return relay.over, 8.0), "when the sign-in is over and no other comes, the relay ends")
	relay.close()
	server.speed = 1
	Relay.fresh = 240000

	server.lets_in("name", "word", 900)
	opens("wrong")
	check(await until(func() -> bool: return relay.over), "a wrong sign-in ends the try at once")
	server.close()
	server = null
	opens()
	check(await until(func() -> bool: return relay.over, 8.0) and relay.at.is_empty(), "a relay that says nothing counts as dead")
	opens("word", 900, "nobody.invalid")
	check(await until(func() -> bool: return relay.over, 8.0), "and so does a relay whose name nobody knows")
	relay.close()

	# ENet over the relay: two locked lines at once, long messages, and one line breaks and comes back
	server = Turn.new("127.0.0.1", PORT)
	server.homes = true
	server.lets_in("name", "word", 900)
	opens()
	relay.permits("127.0.0.1")
	await until(func() -> bool: return relay.at.size() == 2)
	var seal := Wire.Seal.of("abcdefghjk")
	var room := Wire.door(0, 4)
	relay.joins(room.get_local_port())
	pumps = true
	var lines := {}
	var comes := func(socket: ENetConnection, peer: ENetPacketPeer) -> Wire.Line:
		var l := Wire.Line.new(socket, peer, seal)
		l.room = true
		return l
	var heard := []
	var friends: Array[Wire.Line] = [Wire.calls(relay.at[0], relay.at[1], seal), Wire.calls(relay.at[0], relay.at[1], seal)]
	var talks := func() -> void:
		Wire.Line.serves(room, lines, comes)
		for l: Wire.Line in lines.values():
			for m in l.hears():
				heard.append(m)
				l.say(m)
	var echoes := [0, 0]
	var step := func() -> void:
		talks.call()
		for i in 2:
			for m in friends[i].hears():
				echoes[i] += int(m.size() == 50000 and m.count(i + 1) == 50000)
	check(await until(func() -> bool: step.call(); return friends.all(func(l: Wire.Line) -> bool: return l.is_open())), "two lines open over one relay")
	for i in 2:
		var long := PackedByteArray()
		long.resize(50000)
		long.fill(i + 1)
		friends[i].say(long)
	check(await until(func() -> bool: step.call(); return echoes == [1, 1], 10.0), "whole floors go there and back, each to the right friend (%s)" % [echoes])
	friends[0].close()
	friends[0] = Wire.calls(relay.at[0], relay.at[1], seal)
	check(await until(func() -> bool: step.call(); return friends[0].is_open()), "a line that broke opens again over the same relay")
	for l in friends:
		l.close()
	relay.close()
	print("FAILED" if failed else "ALL PASSED")
	quit(1 if failed else 0)
