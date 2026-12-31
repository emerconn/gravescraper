extends RefCounted
# The very last way between two games: a server that both games can reach passes the packets on (TURN, RFC 8656). Two strict routers leave no other way, because nobody can know the port
# that a strict router makes up. Only the host's game talks to the relay. The relay gives the host's game an address of the relay's own, and the friend's game writes to
# that address as if the host were there. So the friend's side needs nothing new, and only the small direction, from the friend to the host, counts as traffic.
# The sign-in comes from the meeting point (meet/worker.js), lasts for some minutes, and is renewed while the friend plays. The relay reads nothing: each packet is locked (wire.gd).
# ENet knows nothing of all that: a socket on this computer stands in for the friend (`joins`, `pumps`).

const ALLOCATE := 0x003
const REFRESH := 0x004
const PERMIT := 0x008
const BIND := 0x009
const SEND := 0x016
const DATA := 0x017
const COOKIE: Array[int] = [0x21, 0x12, 0xA4, 0x42] # in every message to such a server
const NAME := 0x0006 # what stands in a message,
const PROOF := 0x0008
const ERROR := 0x0009
const CHANNEL := 0x000C
const LIFETIME := 0x000D
const PEER := 0x0012
const PACKET := 0x0013
const REALM := 0x0014
const NONCE := 0x0015
const RELAYED := 0x0016
const TRANSPORT := 0x0019
const FIRST := 0x4000 # the number of the first channel
const AGAIN := 500 # milliseconds until a question goes out again,
const GIVES_UP := 5000 # and until the relay counts as dead, when no address has come yet
const PLACES := 6 # that one friend may write from: after a break a strict router gives the friend's game another port
const MOST := 200 # packets in one look

static var fresh := 240000 # milliseconds between two reminders that the friend may write here. The relay forgets a permission after five minutes

var token := "" # what the meeting point calls this relay
var until := 0 # when the sign-in ends,
var asks_again := 0 # and when this game asks for the next sign-in
var at: Array = [] # where the friend finds the host: [address, port], once the relay has said so
var over := false
var udp := PacketPeerUDP.new()
var crypto := Crypto.new()
var where: Array = [] # the relay: [name or address, port]
var name := ""
var password := ""
var realm := PackedByteArray()
var nonce := PackedByteArray()
var looks_up := -1 # the name of the relay
var asked := {} # number of the question: [what, what the question says, since when, when the question last went out]
var homes: Array[String] = [] # addresses that may write
var friends := {} # [address, port]: the number of the channel
var bound := {} # channels that the relay has confirmed
var places := {} # channel: [address, port]
var doubles := {} # [address, port]: the socket on this computer that stands in for the friend
var door := 0 # and the port of ENet on this computer that the packets go to
var due := 0 # when the relay wants to hear that this game is still here
var reminds := 0

# says: what the meeting point has written: the token, seconds, the relay's name and port, and the sign-in. Null if the letter makes no sense.
static func from(says: PackedStringArray) -> RefCounted:
	if says.size() != 6 or not says[1].is_valid_int() or not says[3].is_valid_int():
		return null
	var one := new()
	one.token = says[0]
	one.where = [says[2], int(says[3])]
	one.signs(says)
	one.udp.bind(0)
	if not says[2].is_valid_ip_address():
		one.looks_up = IP.resolve_hostname_queue_item(says[2], IP.TYPE_IPV4)
	one.ask(ALLOCATE, attribute(TRANSPORT, PackedByteArray([17, 0, 0, 0]))) # UDP
	return one

func signs(says: PackedStringArray) -> void:
	name = says[4]
	password = says[5]
	until = Time.get_ticks_msec() + int(says[1]) * 1000
	asks_again = Time.get_ticks_msec() + int(says[1]) * 850

# The next sign-in. Cloudflare takes a new sign-in for an address that is there already; a relay that doesn't ends here, and the friend comes in anew.
func renews(says: PackedStringArray) -> void:
	if says.size() == 6 and says[1].is_valid_int():
		signs(says)
		due = 0

func close() -> void:
	if looks_up >= 0:
		IP.erase_resolve_item(looks_up)
	looks_up = -1
	if at and not over:
		sends(message(REFRESH, crypto.generate_random_bytes(12), attribute(LIFETIME, number(0, 4)))) # the relay needn't keep the address
	for d: PacketPeerUDP in doubles.values():
		d.close()
	doubles.clear()
	udp.close()
	over = true

# --- Numbers and pieces of a message. The highest byte comes first, unlike everywhere else in Godot ---

static func number(n: int, bytes: int) -> PackedByteArray:
	var out := PackedByteArray()
	for i in range(bytes - 1, -1, -1):
		out.append(n >> i * 8 & 255)
	return out

static func read(from_here: PackedByteArray, i: int) -> int:
	return from_here[i] << 8 | from_here[i + 1]

static func attribute(what: int, value: PackedByteArray) -> PackedByteArray:
	var out := number(what, 2) + number(value.size(), 2) + value
	while out.size() % 4:
		out.append(0)
	return out

# [address, port] as in a message, mixed with the numbers that every message has.
static func place(to: Array) -> PackedByteArray:
	var out := PackedByteArray([0, 1, to[1] >> 8 ^ COOKIE[0], to[1] & 255 ^ COOKIE[1]])
	for i in 4:
		out.append(int(to[0].get_slice(".", i)) ^ COOKIE[i])
	return out

static func reads_place(value: PackedByteArray) -> Array:
	if value.size() != 8 or value[1] != 1:
		return []
	return [".".join(range(4).map(func(i: int) -> String: return str(value[4 + i] ^ COOKIE[i]))), (value[2] ^ COOKIE[0]) << 8 | value[3] ^ COOKIE[1]]

# Everything that stands in a message: {what: value}, or {} if the message is broken.
static func attributes(packet: PackedByteArray) -> Dictionary:
	var all := {}
	var i := 20
	while i + 4 <= packet.size():
		var long := read(packet, i + 2)
		if i + 4 + long > packet.size():
			return {}
		if not all.has(read(packet, i)):
			all[read(packet, i)] = packet.slice(i + 4, i + 4 + long)
		i += 4 + (long + 3 & ~3)
	return all

static func digest(how: HashingContext.HashType, what: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(how)
	h.update(what)
	return h.finish()

# The proof that the writer of the message knows the password. before: the message up to the proof, with the length that the message has with the proof.
static func proof(before: PackedByteArray, key: PackedByteArray) -> PackedByteArray:
	var h := HMACContext.new()
	h.start(HashingContext.HASH_SHA1, key)
	h.update(before)
	return h.finish()

static func key_of(user: String, in_realm: PackedByteArray, word: String) -> PackedByteArray:
	return digest(HashingContext.HASH_MD5, (user + ":").to_utf8_buffer() + in_realm + (":" + word).to_utf8_buffer())

func message(what: int, id: PackedByteArray, says: PackedByteArray) -> PackedByteArray:
	if not nonce or what == SEND:
		return number(what, 2) + number(says.size(), 2) + PackedByteArray(COOKIE) + id + says
	says = says + attribute(NAME, name.to_utf8_buffer()) + attribute(REALM, realm) + attribute(NONCE, nonce)
	var out := number(what, 2) + number(says.size() + 24, 2) + PackedByteArray(COOKIE) + id + says
	return out + attribute(PROOF, proof(out, key_of(name, realm, password)))

# --- Talking with the relay ---

func sends(what: PackedByteArray) -> void:
	if looks_up < 0 and where:
		udp.set_dest_address(where[0], where[1])
		udp.put_packet(what)

func ask(what: int, says: PackedByteArray) -> void:
	asked[crypto.generate_random_bytes(12)] = [what, says, Time.get_ticks_msec(), 0]

# The friend at home there may write to the host's address at the relay. A relay takes no address of a home.
func permits(address: String) -> void:
	if address not in homes and homes.size() < PLACES:
		homes.append(address)
		if at:
			ask(PERMIT, attribute(PEER, place([address, 0])))

func binds(to: Array) -> void:
	if to not in friends and friends.size() < PLACES:
		friends[to] = FIRST + friends.size()
		places[friends[to]] = to
		ask(BIND, attribute(CHANNEL, number(friends[to], 2) + PackedByteArray([0, 0])) + attribute(PEER, place(to)))

# To the friend. A channel saves 32 bytes in each packet.
func say(to: Array, what: PackedByteArray) -> void:
	if not at or over:
		return
	binds(to)
	if bound.has(friends.get(to, 0)):
		sends(number(friends[to], 2) + number(what.size(), 2) + what)
	else:
		sends(message(SEND, crypto.generate_random_bytes(12), attribute(PEER, place(to)) + attribute(PACKET, what)))

# What friends have written: [packet, [address, port]]. Call `poll` every frame, or `pumps` when ENet has the way.
func poll() -> Array[Array]:
	var all: Array[Array] = []
	var now := Time.get_ticks_msec()
	if over:
		return all
	if looks_up >= 0 and IP.get_resolve_item_status(looks_up) != IP.RESOLVER_STATUS_WAITING:
		where[0] = IP.get_resolve_item_address(looks_up) if IP.get_resolve_item_status(looks_up) == IP.RESOLVER_STATUS_DONE else ""
		IP.erase_resolve_item(looks_up)
		looks_up = -1
		if where[0] == "":
			over = true
			return all
	for k in mini(udp.get_available_packet_count(), MOST):
		var packet := udp.get_packet()
		if packet.size() >= 4 and packet[0] >> 6 == 1: # a channel
			var long := read(packet, 2)
			if places.has(read(packet, 0)) and 4 + long <= packet.size():
				all.append([packet.slice(4, 4 + long), places[read(packet, 0)]])
		elif packet.size() >= 20 and packet.slice(4, 8) == PackedByteArray(COOKIE):
			var says := attributes(packet)
			if read(packet, 0) == DATA:
				var who := reads_place(says.get(PEER, PackedByteArray()))
				if who and says.has(PACKET):
					binds(who)
					all.append([says[PACKET], who])
			else:
				hears(read(packet, 0), packet.slice(8, 20), says)
	if at and now >= due:
		due = now + 30000 # until the relay says how long
		ask(REFRESH, PackedByteArray())
	if at and now >= reminds:
		reminds = now + fresh
		for address in homes:
			ask(PERMIT, attribute(PEER, place([address, 0])))
		for to: Array in friends:
			ask(BIND, attribute(CHANNEL, number(friends[to], 2) + PackedByteArray([0, 0])) + attribute(PEER, place(to)))
	for id: PackedByteArray in asked.keys():
		var q: Array = asked[id]
		if now - q[2] > GIVES_UP * (1 if q[0] == ALLOCATE else 6):
			asked.erase(id)
			over = over or q[0] in [ALLOCATE, REFRESH]
		elif now - q[3] >= AGAIN:
			q[3] = now
			sends(message(q[0], id, q[1]))
	return all

# The answer to a question.
func hears(what: int, id: PackedByteArray, says: Dictionary) -> void:
	if not asked.has(id):
		return
	var q: Array = asked[id]
	if what == q[0] | 0x100:
		asked.erase(id)
		if q[0] == ALLOCATE:
			at = reads_place(says.get(RELAYED, PackedByteArray()))
			over = at.is_empty()
			reminds = 0
		elif q[0] == BIND:
			bound[read(q[1], 4)] = true
		if q[0] in [ALLOCATE, REFRESH] and says.get(LIFETIME, PackedByteArray()).size() == 4:
			due = Time.get_ticks_msec() + (read(says[LIFETIME], 0) << 16 | read(says[LIFETIME], 2)) * 500
	elif what == q[0] | 0x110 and says.get(ERROR, PackedByteArray()).size() >= 4:
		var code: int = says[ERROR][2] * 100 + says[ERROR][3]
		asked.erase(id)
		if says.has(NONCE) and (code == 401 and not nonce or code == 438): # the relay asks for the sign-in, or has another number to mix in
			nonce = says[NONCE]
			realm = says.get(REALM, realm)
			ask(q[0], q[1])
		elif q[0] in [ALLOCATE, REFRESH]: # a wrong sign-in, a sign-in that is over, or the relay has forgotten this game
			over = true

# --- Between the relay and ENet ---

# From now on everything goes to ENet, which listens at that port of this computer.
func joins(port: int) -> void:
	door = port

# Every frame, before ENet looks for packets and after the last word of this game.
func pumps() -> void:
	for one in poll():
		if one[1] not in doubles:
			if doubles.size() >= PLACES:
				continue
			doubles[one[1]] = PacketPeerUDP.new()
			doubles[one[1]].bind(0, "127.0.0.1")
			doubles[one[1]].set_dest_address("127.0.0.1", door)
		doubles[one[1]].put_packet(one[0])
	for to: Array in doubles:
		for k in mini(doubles[to].get_available_packet_count(), MOST):
			say(to, doubles[to].get_packet())
