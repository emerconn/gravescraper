extends RefCounted
# How two games behind two routers find each other. A router keeps strangers out, but lets answers in: an address that this game has written to may write back. So both games
# write to each other at the same time, and each router takes the other game's words for an answer. For that each game needs to know where the other game is, as
# the internet sees the other game: a server that anybody may ask (STUN) says so, and the meeting point (meet/worker.js) passes the two addresses on, locked with
# the secret from the code. No word of the fight goes through the meeting point. All of this happens in a second or two, and only when a friend comes in.
# A strict router gives each target another port, so nobody can know the port beforehand. Then the game behind the strict router opens many ports, and the other
# game guesses. Behind two strict routers only UPnP, an open port (door.gd) or a relay helps (relay.gd): when a try has failed, the host asks the meeting point for one.

const Wire := preload("res://game/wire.gd")
const Door := preload("res://game/door.gd")
const Relay := preload("res://game/relay.gd")
const AT := "wss://gravescraper.emerconn.com" # --meet=ws://... takes another meeting point, and --meet=off none
const STUN := "stun.cloudflare.com" # --stun=1.2.3.4 takes another server, and --stun=1.2.3.4,2001:db8::1 two
const PORTS: Array[int] = [3478, 53] # of that server: a strict router answers differently for each
const ANSWER := 1500 # milliseconds for that server to answer,
const REST := 300 # and for the slower answers, when the first is there
const BEAT := 60 # milliseconds between two knocks
const LATER := 500 # milliseconds until the guessing begins, because the simple ways are faster
const LONG := 10000 # milliseconds until a try has failed
const HASTE := 3000 # milliseconds without a way, and the host asks for a relay when both routers are strict, because then nothing else will come,
const LATE := 7000 # and otherwise
const SILENCE := 1200 # milliseconds without any knock, and one of the two routers is strict without anybody knowing: first the friend's,
const SWAPS := 4500 # and from then on the host's
const PICKS_UP := 5000 # milliseconds for the meeting point to answer
const MANY := 64 # ports behind a strict router: a Mac gives an app 256 open files, and the ports count,
const GUESSES := 60 # and how many ports the other game tries with each knock: a hit after a second, nearly always
const BEHIND := 5 # beats at most that a slow computer makes up for with more guesses
const PLACES := 10 # addresses of one game at most
const WAYS := 3 # friends at once who get a way opened by the host,
const TRIES := 12 # and tries in a minute. Guessing is a thousand packets a second, and a changed game with the code could name any address
const GOODBYE := 1000 # milliseconds for the meeting point to say goodbye, which takes a twentieth of that
const SLEPT := 5000 # milliseconds without a look, and the line to the meeting point is dead
const KNOCK: Array[int] = [0x0F, 0xFE] # how a knock begins. ENet takes that for the number of a line that doesn't exist, and does nothing

# The line to the meeting point.
class Post:
	static var at := said("meet", AT) if said("meet", AT) != "off" else ""
	static var leaving: Array[Array] = [] # lines that wait for the meeting point's goodbye: [line, since when]
	var path := ""
	var ws: WebSocketPeer
	var greeted := false
	var name := -1 # the lookup of the meeting point's name
	var from := 0 # when this game rang
	var next := 0 # when to try again,
	var pause := 1000 # after a break that grows, until a line has held for a minute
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
				looks_up()
			return all
		ws.poll()
		while ws.get_available_packet_count() > 0:
			all.append(ws.get_packet())
			if all[-1].size() == 1: # no host is there
				close()
				fails()
				return []
		if is_open():
			greets()
			pause = 1000 if Time.get_ticks_msec() - from > 60000 else pause
			failed = false
		elif ws.get_ready_state() == WebSocketPeer.STATE_CLOSED or ws.get_ready_state() == WebSocketPeer.STATE_CONNECTING and Time.get_ticks_msec() - from > PICKS_UP:
			ws = null
			fails()
		return all

	# The name first, and only then the line. A lookup that still waits when the game ends crashes the engine, and a WebSocketPeer that goes leaves the lookup
	# waiting (Godot 4.8, 2026-12-29): without a name server the game crashed when the player quit.
	func looks_up() -> void:
		if name < 0:
			name = IP.resolve_hostname_queue_item(at.get_slice("//", 1).get_slice(":", 0))
			from = Time.get_ticks_msec()
		var how := IP.get_resolve_item_status(name)
		if how == IP.RESOLVER_STATUS_DONE:
			forgets()
			ws = WebSocketPeer.new()
			greeted = false
			ws.heartbeat_interval = 30 # or a router on the way forgets a line where nobody writes. The room keeps sleeping
			ws.connect_to_url(at + path)
			from = Time.get_ticks_msec()
		elif how != IP.RESOLVER_STATUS_WAITING or Time.get_ticks_msec() - from > PICKS_UP:
			forgets()
			fails()

	func forgets() -> void:
		if name >= 0:
			IP.erase_resolve_item(name)
		name = -1

	func fails() -> void:
		failed = true
		next = Time.get_ticks_msec() + pause
		pause = mini(pause * 2, 60000)

	func send(letter: PackedByteArray) -> void:
		if is_open():
			ws.send(letter)

	# A letter that the meeting point throws away. Cloudflare counts a line on which the game never wrote as broken, however the line ends.
	func greets() -> void:
		if not greeted:
			ws.send(PackedByteArray([0, 0]))
		greeted = true

	func close() -> void:
		if ws:
			if is_open():
				greets()
			ws.close()
			ws.poll()
			leaving.append([ws, Time.get_ticks_msec()])
		ws = null
		forgets()
		next = 1 << 60

	# Whether the meeting point has said goodbye on every line that this game has closed. A game that hangs up without waiting is one more error in Cloudflare's charts.
	static func is_gone() -> bool:
		for one in leaving:
			one[0].poll()
		leaving.assign(leaving.filter(func(one: Array) -> bool: return one[0].get_ready_state() != WebSocketPeer.STATE_CLOSED and Time.get_ticks_msec() - one[1] < GOODBYE))
		return leaving.is_empty()

	# After a sleep, or when the home has another address, the line is dead, and this game would only notice after a minute.
	func renews() -> void:
		close()
		next = 0

# One try to open a way, from one end. Both games knock at all places where the other game may be, and say in each knock whether the other game's knocks arrive.
# When a knock comes back that says yes, the friend's game takes that way, and says so until the host's game says so, too. Then both games know the same way.
class Way:
	const HERE := 0 # what a knock says: "here I am",
	const HEARS := 1 # "I can hear you there",
	const TAKES := 2 # and "this way, then"
	static var stun := Post.said("stun", STUN)
	static var only := Post.said("relay", "") == "only" # --relay=only: no other way counts, so that the relay can be tried behind any router
	var seal: Wire.Seal
	var room := false # the room's end, or a friend's
	var word := "" # the friend's name for this try, so that nothing old counts
	var ports: Array[PacketPeerUDP] = []
	var here: Array[Array] = [] # where this game is: [address, port]
	var there: Array[Array] = [] # and the other
	var strict := false # this game's router
	var there_strict := false # and the other game's
	var relay: Relay # the host's, when nothing else has helped
	var relay_at: Array = [] # and where the friend finds that relay: [address, port]
	var by_relay := false # the way that is open leads over the relay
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

	# The host's address at a relay, for the friend.
	func goes_by(place: Array) -> void:
		relay_at = place
		there.append(place)
		began = Time.get_ticks_msec()

	func close() -> void:
		if relay and not by_relay:
			relay.close()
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
		for one: Array in relay.poll() if relay else []:
			takes(relay, one[0], one[1])
			if open:
				return
		if there and now >= beat:
			var beats := clampi((now - beat) / BEAT + 1, 1, BEHIND)
			beat = now + BEAT
			knocks(beats)

	# udp: a port of this game, or the relay.
	static func sends(udp: RefCounted, to: Array, what: PackedByteArray) -> void:
		if udp is Relay:
			return udp.say(to, what)
		udp.set_dest_address(to[0], to[1])
		udp.put_packet(what)

	func knock(says: int) -> PackedByteArray:
		return PackedByteArray(KNOCK) + seal.locks(PackedByteArray([int(room), says]) + word.to_ascii_buffer(), seal.knock)

	func knocks(beats: int) -> void:
		if taken:
			sends(taken[0], taken[1], knock(TAKES))
		for to in there:
			if not only or to == relay_at:
				sends(ports[0], to, knock(HEARS if to in heard else HERE))
		var far := there.filter(func(p: Array) -> bool: return "." in p[0] and not Door.is_private(p[0]) and p != relay_at and not only)
		var since := Time.get_ticks_msec() - began
		var opens_many := strict
		if strict == there_strict:
			if strict or heard or since < SILENCE:
				return
			opens_many = room == (since > SWAPS) # Some routers look friendly and give this one line another port: because the host's first knock was there before the friend's, or for every address
		if not far or since < LATER:
			return
		var plain := knock(HERE)
		if opens_many:
			while ports.size() < MANY:
				ports.append(PacketPeerUDP.new())
				ports[-1].bind(0)
			for i in range(1 + turn, MANY, 4): # each port four times a second
				sends(ports[i], far[0], plain)
			turn = (turn + 1) % 4
		else:
			for i in GUESSES * beats:
				sends(ports[0], [far[0][0], randi_range(1024, 65535)], plain)

	func takes(udp: RefCounted, packet: PackedByteArray, from: Array) -> void:
		if packet.size() >= 20 and packet[0] == 1 and packet[1] == 1:
			learns(packet)
		elif packet.size() > 2 and packet[0] == KNOCK[0] and packet[1] == KNOCK[1]:
			var says := seal.opens(packet.slice(2), seal.knock)
			if says.size() != 2 + word.length() or says[0] == int(room) or says.slice(2).get_string_from_ascii() != word or only and udp != relay and from != relay_at:
				return
			heard[from] = true
			if says[1] == TAKES:
				by_relay = udp == relay or from == relay_at
				open = [0 if udp == relay else udp.get_local_port(), from[0], from[1]]
			elif udp != relay and from not in there and there.size() < 2 * PLACES: # a router gave the other game a port that nobody could know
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

	# What this game writes to the other game, for the meeting point to pass on. over: only the address at the relay.
	func letter(over := false) -> PackedByteArray:
		var lines := ["%d%s" % [int(room), word], "2" if over else str(int(strict))] + ([relay.at] if over else here.slice(0, PLACES)).map(func(p: Array) -> String: return "%s %d" % p)
		return seal.locks("\n".join(lines).to_ascii_buffer(), seal.letter)

	# A letter from the other game: [the friend's name for the try, whether the router there is strict, the places, whether the place is at a relay], or [] if the letter makes no sense.
	static func reads(letter: PackedByteArray, seal: Wire.Seal, from_room: bool) -> Array:
		var lines := seal.opens(letter, seal.letter).get_string_from_ascii().split("\n")
		if lines.size() < 3 or lines.size() > 2 + PLACES or lines[0].length() != 17 or lines[0][0] != str(int(from_room)):
			return []
		var places: Array[Array] = []
		for line in lines.slice(2):
			var port := int(line.get_slice(" ", 1))
			if not is_place(line.get_slice(" ", 0)) or port < 1 or port > 65535:
				return []
			places.append([line.get_slice(" ", 0), port])
		return [lines[0].substr(1), lines[1] == "1", places, lines[1] == "2"]

	# Whether that can be another player's computer. A changed game could else make the host knock at this computer, or at everybody at home at once.
	static func is_place(address: String) -> bool:
		if not address.is_valid_ip_address():
			return false
		return address[0] in "23" if ":" in address else int(address.get_slice(".", 0)) in range(1, 224) and not address.begins_with("127.") and not address.ends_with(".255")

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
			if not says or says[0] != way.word:
				continue
			answered = true
			if says[3] and not way.relay_at:
				way.goes_by(says[2][0])
			elif not says[3] and not way.there:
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
	var ways := {} # the friend's name for the try: [the way, the friend's number at the meeting point, whether the host has written back, whether the host has asked for a relay, whether the friend knows the relay]
	var relays: Array[Relay] = [] # with a friend at the other end, or on the way there
	var failed := false # a friend's try,
	var began := 0 # which began then
	var tries: Array[int] = [] # when the tries of the last minute began
	var looked := Time.get_ticks_msec() # when this game last looked for letters

	func _init(with: Wire.Seal) -> void:
		seal = with
		post = Post.new("/host/" + seal.room)

	func close() -> void:
		for w: Array in ways.values():
			w[0].close()
		post.close() # the relays that friends play over end with the room (host.gd)

	# What the meeting point writes to this game begins with the number 0: which friend, or 0 for a relay that this game has already, and then the sign-in for the relay, or nothing when there is none.
	func signs(letter: PackedByteArray) -> void:
		var says := letter.slice(2).get_string_from_utf8().split("\n")
		for r in relays:
			if r.token == says[0]:
				return r.renews(says)
		for w: Array in ways.values():
			if letter[1] and w[1] == letter[1] and w[3] and not w[0].relay:
				w[0].relay = Relay.from(says)
				if w[0].relay:
					w[0].began = Time.get_ticks_msec()
					relays.append(w[0].relay)
					for p: Array in w[0].there:
						if "." in p[0] and not Door.is_private(p[0]):
							w[0].relay.permits(p[0])

	# The ways that have just opened.
	func poll() -> Array[Way]:
		var now := Time.get_ticks_msec()
		if now - looked > SLEPT:
			post.renews()
		looked = now
		relays.assign(relays.filter(func(r: Relay) -> bool: return not r.over))
		for r in relays:
			if now > r.asks_again:
				r.asks_again = now + 20000
				post.send(PackedByteArray([0, 0]) + r.token.to_ascii_buffer())
		for letter in post.poll():
			if letter.size() > 1 and letter[0] == 0:
				signs(letter)
				continue
			var says := Way.reads(letter.slice(1), seal, false)
			if says and says[0] in ways:
				ways[says[0]][2] = false # the answer got lost
			elif says and ways.size() < WAYS and (tries.size() < TRIES or now - tries[-TRIES] > 60000):
				tries.append(now)
				ways[says[0]] = [Way.new(seal, true, says[0]), letter[0], false, false, false]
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
			elif ways[word][2] and not ways[word][3] and now - way.began > (HASTE if way.strict and way.there_strict or Way.only else LATE):
				ways[word][3] = true
				post.send(PackedByteArray([0, ways[word][1], 1]))
			elif way.relay and way.relay.at and not ways[word][4]:
				ways[word][4] = true
				way.began = now
				post.send(PackedByteArray([ways[word][1]]) + way.letter(true))
			if way.open or Time.get_ticks_msec() - way.began > LONG:
				failed = failed or not way.open
				began = way.began
				way.close()
				ways.erase(word)
		return all
