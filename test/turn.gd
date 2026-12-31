extends RefCounted
# A pretended relay for the tests, as RFC 8656 describes a TURN server, as far as the game needs one: sign-in with a proof, an address for each game, permissions, channels, reminders,
# and everything ends by the clock. Like Cloudflare's relay (tried on 2026-12-31): UDP and IPv4 only, no address of a home may be a friend, and a reminder may come with a new sign-in.

const Relay := preload("res://game/relay.gd")
const Door := preload("res://game/door.gd")
const REALM := "test.relay"

var udp := PacketPeerUDP.new()
var ip := "" # of the relay, as games see the address
var people := {} # name: [password, until when]
var games := {} # [address, port] of a game: {out, until, may: {address: until}, channels: {number: [place, until]}}
var nonce := "one"
var speed := 1 # how much faster the clock runs than the RFC says
var homes := false # whether an address of a home may be a friend, for a test on one computer
var counts := {} # what games have asked, and which errors the relay has sent: {3: 2, "error 401": 1}
var passed := [0, 0] # packets to the friends, and from the friends

func _init(address: String, port: int) -> void:
	ip = address
	udp.bind(port)

func now() -> int:
	return Time.get_ticks_msec() * speed

# A sign-in for so many seconds of the relay's clock.
func lets_in(name: String, password: String, secs: int) -> void:
	people[name] = [password, now() + secs * 1000]

func close() -> void:
	for g: Dictionary in games.values():
		g.out.close()
	games.clear()
	udp.close()

func says(to: Array, what: PackedByteArray) -> void:
	udp.set_dest_address(to[0], to[1])
	udp.put_packet(what)

static func head(kind: int, id: PackedByteArray, long: int) -> PackedByteArray:
	return Relay.number(kind, 2) + Relay.number(long, 2) + PackedByteArray(Relay.COOKIE) + id

func answer(to: Array, kind: int, id: PackedByteArray, body: PackedByteArray, name: String) -> void:
	var out := head(kind | 0x100, id, body.size() + 24) + body
	says(to, out + Relay.attribute(Relay.PROOF, Relay.proof(out, Relay.key_of(name, REALM.to_utf8_buffer(), people[name][0]))))

func refuse(to: Array, kind: int, id: PackedByteArray, code: int) -> void:
	counts["error %d" % code] = counts.get("error %d" % code, 0) + 1
	var body := Relay.attribute(Relay.ERROR, PackedByteArray([0, 0, int(code / 100.0), code % 100]) + "no".to_utf8_buffer())
	if code in [401, 438]:
		body += Relay.attribute(Relay.REALM, REALM.to_utf8_buffer()) + Relay.attribute(Relay.NONCE, nonce.to_utf8_buffer())
	says(to, head(kind | 0x110, id, body.size()) + body)

# Whether the writer knows the password (RFC 8489, 9.2.4): 0, or the error.
func checks(packet: PackedByteArray, all: Dictionary) -> int:
	if not all.has(Relay.PROOF):
		return 401
	if not all.has(Relay.NAME) or not all.has(Relay.REALM) or not all.has(Relay.NONCE):
		return 400
	var name: String = all[Relay.NAME].get_string_from_utf8()
	if not people.has(name) or now() > people[name][1] or all[Relay.REALM] != REALM.to_utf8_buffer():
		return 401
	if all[Relay.NONCE] != nonce.to_utf8_buffer():
		return 438
	var at := packet.size() - 24 # nothing comes after the proof
	return 0 if packet.slice(at + 4) == Relay.proof(packet.slice(0, at), Relay.key_of(name, all[Relay.REALM], people[name][0])) else 401

func poll() -> void:
	for from: Array in games.keys():
		var g: Dictionary = games[from]
		if now() > g.until:
			g.out.close()
			games.erase(from)
			continue
		while g.out.get_available_packet_count() > 0: # from a friend to the game
			var packet: PackedByteArray = g.out.get_packet()
			var who := [g.out.get_packet_ip(), g.out.get_packet_port()]
			if g.may.get(who[0], 0) < now():
				continue
			passed[1] += 1
			var channel: Array = g.channels.keys().filter(func(n: int) -> bool: return g.channels[n][0] == who and g.channels[n][1] > now())
			var body := Relay.attribute(Relay.PEER, Relay.place(who)) + Relay.attribute(Relay.PACKET, packet)
			says(from, Relay.number(channel[0], 2) + Relay.number(packet.size(), 2) + packet if channel else head(Relay.DATA, Crypto.new().generate_random_bytes(12), body.size()) + body)
	while udp.get_available_packet_count() > 0:
		var packet := udp.get_packet()
		hears(packet, [udp.get_packet_ip(), udp.get_packet_port()])

# From the game to a friend.
func gives(g: Dictionary, to: Array, packet: PackedByteArray) -> void:
	if to and g.may.get(to[0], 0) > now():
		passed[0] += 1
		g.out.set_dest_address(to[0], to[1])
		g.out.put_packet(packet)

func hears(packet: PackedByteArray, from: Array) -> void:
	var g: Dictionary = games.get(from, {})
	if packet.size() >= 4 and packet[0] >> 6 == 1:
		var c: Array = g.channels.get(Relay.read(packet, 0), []) if g else []
		if c and c[1] > now():
			gives(g, c[0], packet.slice(4, 4 + Relay.read(packet, 2)))
		return
	if packet.size() < 20 or packet.slice(4, 8) != PackedByteArray(Relay.COOKIE) or Relay.read(packet, 2) != packet.size() - 20:
		return
	var kind := Relay.read(packet, 0)
	var id := packet.slice(8, 20)
	var all := Relay.attributes(packet)
	if kind == Relay.SEND:
		if g and all.has(Relay.PEER) and all.has(Relay.PACKET):
			gives(g, Relay.reads_place(all[Relay.PEER]), all[Relay.PACKET])
		return
	counts[kind] = counts.get(kind, 0) + 1
	var peer := Relay.reads_place(all.get(Relay.PEER, PackedByteArray()))
	var channel := Relay.read(all[Relay.CHANNEL], 0) if all.has(Relay.CHANNEL) else 0
	var wrong := checks(packet, all)
	if wrong == 0 and (kind == Relay.ALLOCATE) != g.is_empty(): # an address too many, or none
		wrong = 437
	if wrong == 0 and kind == Relay.ALLOCATE:
		wrong = 400 if not all.has(Relay.TRANSPORT) else 442 if all[Relay.TRANSPORT][0] != 17 else 0
	if wrong == 0 and kind in [Relay.PERMIT, Relay.BIND]:
		wrong = 400 if not peer else 403 if Door.is_private(peer[0]) and not homes else 0
	if wrong == 0 and kind == Relay.BIND and (channel < 0x4000 or channel > 0x4FFF or g.channels.keys().any(func(n: int) -> bool: return g.channels[n][1] > now() and (n == channel) != (g.channels[n][0] == peer))):
		wrong = 400
	if wrong:
		return refuse(from, kind, id, wrong)
	var name: String = all[Relay.NAME].get_string_from_utf8()
	var wants := 600
	if all.has(Relay.LIFETIME):
		wants = mini(Relay.read(all[Relay.LIFETIME], 0) << 16 | Relay.read(all[Relay.LIFETIME], 2), 3600)
	var lasts := Relay.attribute(Relay.LIFETIME, Relay.number(int(wants / float(speed)), 4)) # by the clock of the game
	match kind:
		Relay.ALLOCATE:
			var out := PacketPeerUDP.new()
			out.bind(0)
			games[from] = {out = out, until = now() + wants * 1000, may = {}, channels = {}}
			answer(from, kind, id, Relay.attribute(Relay.RELAYED, Relay.place([ip, out.get_local_port()])) + lasts + Relay.attribute(0x20, Relay.place(from)), name)
		Relay.REFRESH:
			g.until = now() + wants * 1000
			if wants == 0:
				g.out.close()
				games.erase(from)
			answer(from, kind, id, lasts, name)
		Relay.PERMIT:
			g.may[peer[0]] = now() + 300000
			answer(from, kind, id, PackedByteArray(), name)
		Relay.BIND:
			g.channels[channel] = [peer, now() + 600000]
			g.may[peer[0]] = now() + 300000
			answer(from, kind, id, PackedByteArray(), name)
