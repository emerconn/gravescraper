extends RefCounted
# How two games behind two routers find each other. A router keeps strangers out, but lets answers in: an address that this game has written to may write back. So both games
# write to each other at the same time, and each router takes the other game's words for an answer. For that each game needs to know where the other game is, as
# the internet sees the other game: a server that anybody may ask (STUN) says so, and the meeting point (meet/worker.js) passes the two addresses on, locked with
# the secret from the code. No word of the fight goes through the meeting point. All of this happens in a second or two, and only when a friend comes in.
# A strict router gives each target another port, so nobody can know the port beforehand. Then the game behind the strict router opens many ports, and the other
# game guesses. Behind two strict routers nothing helps but UPnP or an open port (door.gd).

const Wire := preload("res://game/wire.gd")
const Door := preload("res://game/door.gd")
const AT := "wss://gravescraper-meet.emerconn7.workers.dev" # --meet=ws://... takes another meeting point, and --meet=off none
const STUN := "stun.cloudflare.com" # --stun=1.2.3.4 takes another server, and --stun=1.2.3.4,2001:db8::1 two
const PORTS: Array[int] = [3478, 53] # of that server: a strict router answers differently for each
const ANSWER := 1500 # milliseconds for that server to answer,
const REST := 300 # and for the slower answers, when the first is there
const BEAT := 60 # milliseconds between two knocks
const LATER := 500 # milliseconds until the guessing begins, because the simple ways are faster
const LONG := 8000 # milliseconds until a try has failed
const PICKS_UP := 5000 # milliseconds for the meeting point to answer
const MANY := 64 # ports behind a strict router: a Mac gives an app 256 open files, and the ports count,
const GUESSES := 60 # and how many ports the other game tries with each knock: a hit after a second, nearly always
const PLACES := 10 # addresses of one game at most
const WAYS := 3 # friends at once who get a way opened by the host
const KNOCK: Array[int] = [0x0F, 0xFE] # how a knock begins. ENet takes that for the number of a line that doesn't exist, and does nothing

# The line to the meeting point.
class Post:
	const NOBODY := 4004 # the host isn't there (worker.js)
	static var at := said("meet", AT) if said("meet", AT) != "off" else ""
	var path := ""
	var ws: WebSocketPeer
	var from := 0 # when this game rang
	var next := 0 # when to try again,
	var pause := 1000 # after a break that grows
	var nobody := false
	var failed := false

	static func said(key: String, otherwise: String) -> String:
		for word in OS.get_cmdline_user_args():
			if word.begins_with("--%s=" % key):
				return word.get_slice("=", 1)
		return otherwise

	func _init(where: String) -> void:
		path = where

	func is_open() -> bool:
		return ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN

	# The letters that have come.
	func poll() -> Array[PackedByteArray]:
		var all: Array[PackedByteArray] = []
		if not ws:
			if Time.get_ticks_msec() >= next:
				ws = WebSocketPeer.new()
				ws.heartbeat_interval = 30 # or a router on the way forgets a line where nobody writes. The room keeps sleeping
				ws.connect_to_url(at + path)
				from = Time.get_ticks_msec()
			return all
		ws.poll()
		while ws.get_available_packet_count() > 0:
			all.append(ws.get_packet())
		if is_open():
			pause = 1000
			failed = false
		elif ws.get_ready_state() == WebSocketPeer.STATE_CLOSED or ws.get_ready_state() == WebSocketPeer.STATE_CONNECTING and Time.get_ticks_msec() - from > PICKS_UP:
			nobody = ws.get_close_code() == NOBODY
			failed = true
			next = Time.get_ticks_msec() + pause
			pause = mini(pause * 2, 60000)
			ws = null
		return all

	func send(letter: PackedByteArray) -> void:
		if is_open():
			ws.send(letter)

	func close() -> void:
		if ws:
			ws.close()
			ws.poll()
		ws = null
		next = 1 << 60

# One try to open a way, from one end. Both games knock at all places where the other game may be, and say in each knock whether the other game's knocks arrive.
# When a knock comes back that says yes, the friend's game takes that way, and says so until the host's game says so, too. Then both games know the same way.
class Way:
	const HERE := 0 # what a knock says: "here I am",
	const HEARS := 1 # "I can hear you there",
	const TAKES := 2 # and "this way, then"
	static var stun := Post.said("stun", STUN)
	var seal: Wire.Seal
	var room := false # the room's end, or a friend's
	var word := "" # the friend's name for this try, so that nothing old counts
	var ports: Array[PacketPeerUDP] = []
	var here: Array[Array] = [] # where this game is: [address, port]
	var there: Array[Array] = [] # and the other
	var strict := false # this game's router
	var there_strict := false # and the other game's
	var names := {} # address of the STUN server that is still being looked up: whether for IPv6
	var asks := {} # what this game asked the STUN server: [address, port, answered]
	var seen := {} # port of the STUN server: the port the server saw
	var heard := {} # places the other game has knocked from
	var taken: Array = [] # the way the friend's game has taken: [the port of this game, where to, since when]
	var open: Array = [] # [this game's port, address, port], when both know the way
	var began := Time.get_ticks_msec()
	var first := 0 # when the first answer of the STUN server came
	var asked := 0 # when this game last asked,
	var beat := 0 # and when the next knock is due
	var turn := 0

	func _init(with: Wire.Seal, is_room: bool, name: String) -> void:
		seal = with
		room = is_room
		word = name
		ports.append(PacketPeerUDP.new())
		ports[0].bind(0)
		for address in ([Door.at_home()] + Array(IP.get_local_addresses())):
			if Door.is_private(address) and not address.begins_with("127.") and not address.begins_with("169.254.") and [address, ports[0].get_local_port()] not in here and here.size() < 5:
				here.append([address, ports[0].get_local_port()])
		var six := Array(IP.get_local_addresses()).any(func(a: String) -> bool: return ":" in a and a[0] in "23") # an address that the internet knows
		if stun.get_slice(",", 0).is_valid_ip_address():
			for address in stun.split(","):
				ask_at(address)
		else:
			for kind: int in [IP.TYPE_IPV4] + ([IP.TYPE_IPV6] if six else []):
				names[IP.resolve_hostname_queue_item(stun, kind)] = true

	func ask_at(address: String) -> void:
		for port in PORTS if "." in address else [PORTS[0]]:
			asks[seal.crypto.generate_random_bytes(12)] = [address, port, false]

	# Whether everything is known that can be known.
	func is_ready() -> bool:
		var now := Time.get_ticks_msec()
		return not names and asks and asks.values().all(func(a: Array) -> bool: return a[2]) or first and now - first > REST or now - began > ANSWER

	func goes_to(places: Array[Array], is_there_strict: bool) -> void:
		there = places
		there_strict = is_there_strict
		began = Time.get_ticks_msec()

	func close() -> void:
		for udp in ports:
			udp.close()
		for id: int in names:
			IP.erase_resolve_item(id)
		names.clear()

	# Until `open` says where the other game is.
	func poll() -> void:
		var now := Time.get_ticks_msec()
		for id: int in names.keys():
			if IP.get_resolve_item_status(id) != IP.RESOLVER_STATUS_WAITING:
				if IP.get_resolve_item_status(id) == IP.RESOLVER_STATUS_DONE:
					ask_at(IP.get_resolve_item_address(id))
				IP.erase_resolve_item(id)
				names.erase(id)
		if now - asked > 300 and not is_ready():
			asked = now
			for id: PackedByteArray in asks:
				if not asks[id][2]:
					sends(ports[0], asks[id], PackedByteArray([0, 1, 0, 0, 0x21, 0x12, 0xA4, 0x42]) + id)
		for udp in ports:
			for k in mini(udp.get_available_packet_count(), 50):
				var packet := udp.get_packet()
				takes(udp, packet, [udp.get_packet_ip(), udp.get_packet_port()])
				if open:
					return
		if there and now >= beat:
			beat = now + BEAT
			knocks()

	static func sends(udp: PacketPeerUDP, to: Array, what: PackedByteArray) -> void:
		udp.set_dest_address(to[0], to[1])
		udp.put_packet(what)

	func knock(says: int) -> PackedByteArray:
		return PackedByteArray(KNOCK) + seal.locks(PackedByteArray([int(room), says]) + word.to_ascii_buffer())

	func knocks() -> void:
		if taken:
			sends(taken[0], taken[1], knock(TAKES))
		for to in there:
			sends(ports[0], to, knock(HEARS if to in heard else HERE))
		var far := there.filter(func(p: Array) -> bool: return "." in p[0] and not Door.is_private(p[0]))
		if not far or strict == there_strict or Time.get_ticks_msec() - began < LATER:
			return
		var plain := knock(HERE)
		if strict:
			while ports.size() < MANY:
				ports.append(PacketPeerUDP.new())
				ports[-1].bind(0)
			for i in range(1 + turn, MANY, 4): # each port four times a second
				sends(ports[i], far[0], plain)
			turn = (turn + 1) % 4
		else:
			for i in GUESSES:
				sends(ports[0], [far[0][0], randi_range(1024, 65535)], plain)

	func takes(udp: PacketPeerUDP, packet: PackedByteArray, from: Array) -> void:
		if packet.size() >= 20 and packet[0] == 1 and packet[1] == 1:
			learns(packet)
		elif packet.size() > 2 and packet[0] == KNOCK[0] and packet[1] == KNOCK[1]:
			var says := seal.opens(packet.slice(2))
			if says.size() != 2 + word.length() or says[0] == int(room) or says.slice(2).get_string_from_ascii() != word:
				return
			heard[from] = true
			if says[1] == TAKES:
				open = [udp.get_local_port(), from[0], from[1]]
			elif from not in there and there.size() < 2 * PLACES: # a router gave the other game a port that nobody could know
				there.push_front(from)
			if says[1] == HEARS and not room and (not taken or Time.get_ticks_msec() - taken[2] > 500):
				taken = [udp, from, Time.get_ticks_msec()]
				sends(udp, from, knock(TAKES))
			elif room or says[1] == HERE: # not always, or the two answer each other for ever
				sends(udp, from, knock(TAKES if open else HEARS))

	# What the STUN server says: this game's address as the internet sees the address, mixed with numbers that every question has (RFC 5389).
	func learns(answer: PackedByteArray) -> void:
		var id := answer.slice(8, 20)
		if id not in asks or asks[id][2]:
			return
		var i := 20
		while i + 8 <= answer.size():
			var long := answer[i + 2] << 8 | answer[i + 3]
			if answer[i] == 0 and answer[i + 1] == 0x20 and i + 4 + long <= answer.size() and long in [8, 20]:
				var mix := answer.slice(4, 20)
				var port := (answer[i + 6] ^ mix[0]) << 8 | (answer[i + 7] ^ mix[1])
				var n := range(long - 4).map(func(k: int) -> int: return answer[i + 8 + k] ^ mix[k])
				var address := ".".join(n.map(str)) if long == 8 else ":".join(range(8).map(func(k: int) -> String: return "%x" % (n[2 * k] << 8 | n[2 * k + 1])))
				asks[id][2] = true
				first = first if first else Time.get_ticks_msec()
				if long == 8:
					seen[asks[id][1]] = port
					strict = seen.size() > 1 and seen.values()[0] != seen.values()[1]
				if [address, port] not in here and asks[id][1] == PORTS[0]:
					here.insert(0 if long == 20 else here.size(), [address, port])
				return
			i += 4 + (long + 3 & ~3)

	# What this game writes to the other game, for the meeting point to pass on.
	func letter() -> PackedByteArray:
		var lines := ["%d%s" % [int(room), word], str(int(strict))] + here.slice(0, PLACES).map(func(p: Array) -> String: return "%s %d" % p)
		return seal.locks("\n".join(lines).to_ascii_buffer())

	# A letter from the other game: [the friend's name for the try, whether the router there is strict, the places], or [] if the letter makes no sense.
	static func reads(letter: PackedByteArray, seal: Wire.Seal, from_room: bool) -> Array:
		var lines := seal.opens(letter).get_string_from_ascii().split("\n")
		if lines.size() < 3 or lines.size() > 2 + PLACES or lines[0].length() != 17 or lines[0][0] != str(int(from_room)):
			return []
		var places: Array[Array] = []
		for line in lines.slice(2):
			var port := int(line.get_slice(" ", 1))
			if not line.get_slice(" ", 0).is_valid_ip_address() or port < 1 or port > 65535:
				return []
			places.append([line.get_slice(" ", 0), port])
		return [lines[0].substr(1), lines[1] == "1", places]

# A friend who looks for the host.
class Seeker:
	var seal: Wire.Seal
	var post: Post
	var way: Way
	var wrote := 0
	var answered := false # the host has written back, so only the routers can be in the way

	func _init(with: Wire.Seal) -> void:
		seal = with
		post = Post.new("/guest/" + seal.room)
		begins()

	func begins() -> void:
		close_way()
		way = Way.new(seal, false, seal.crypto.generate_random_bytes(8).hex_encode())
		wrote = 0

	func close_way() -> void:
		if way:
			way.close()

	func close() -> void:
		close_way()
		post.close()

	# The way to the host, once there is one: [this game's port, address, port]. When nobody picks up there, the seeker looks for another way.
	func poll() -> Array:
		var now := Time.get_ticks_msec()
		if way.open:
			if now - way.began > LONG:
				begins()
			return []
		way.poll()
		for letter in post.poll():
			var says := Way.reads(letter, seal, true)
			if says and says[0] == way.word and not way.there:
				answered = true
				way.goes_to(says[2], says[1])
		if way.open:
			way.close()
			return way.open
		if not way.there and way.is_ready() and post.is_open() and now - wrote > 2000:
			wrote = now
			post.send(way.letter())
		if way.there and now - way.began > LONG:
			begins()
		return []

# The host, who waits for friends.
class Desk:
	var seal: Wire.Seal
	var post: Post
	var ways := {} # the friend's name for the try: [the way, the friend's number at the meeting point, whether the host has written back]
	var failed := false # a friend's try,
	var began := 0 # which began then

	func _init(with: Wire.Seal) -> void:
		seal = with
		post = Post.new("/host/" + seal.room)

	func close() -> void:
		for w: Array in ways.values():
			w[0].close()
		post.close()

	# The ways that have just opened.
	func poll() -> Array[Way]:
		for letter in post.poll():
			var says := Way.reads(letter.slice(1), seal, false)
			if says and says[0] in ways:
				ways[says[0]][2] = false # the answer got lost
			elif says and ways.size() < WAYS:
				ways[says[0]] = [Way.new(seal, true, says[0]), letter[0], false]
				ways[says[0]][0].goes_to(says[2], says[1])
		var all: Array[Way] = []
		for word: String in ways.keys():
			var way: Way = ways[word][0]
			way.poll()
			if way.open:
				all.append(way)
			elif not ways[word][2] and way.is_ready():
				ways[word][2] = true
				post.send(PackedByteArray([ways[word][1]]) + way.letter())
			if way.open or Time.get_ticks_msec() - way.began > LONG:
				failed = failed or not way.open
				began = way.began
				way.close()
				ways.erase(word)
		return all
