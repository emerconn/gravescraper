extends RefCounted
# A line between two games, over UDP, because only UDP gets through two routers that both keep strangers out (meet.gd). ENet, which is part of Godot, sends again
# what got lost, cuts long messages into pieces, and keeps the order. ENet knows no secret, so everything is locked with the secret from the code (Seal): a
# message from a player without the code doesn't open, and nobody between the two games can read or change a word.

const LONGEST := 64 * 1024 # bytes in a message,
const MORE := 56 # and what the lock adds at most
const JAM := 65536 # bytes on the way that the other end hasn't confirmed: what things look like can wait then, what happened can't
const JAMMED := 1 << 20 # so many, and the other end doesn't read any more
const SILENT := 10 # seconds without a sign of life, and the line is dead. Messages that a bad line held up for that long may come all at once
const PULSE := 2 # seconds between two signs of life, when there's nothing else to say
const VOICE := 0xffffffff # stands in a piece of a voice where other messages say how long the list of what happened is (net.gd, host.gd)
const DAY := 86400000 # milliseconds. ENet never decides alone that a line is dead: after a sleep of this computer ENet would be wrong

# The lock. Neither the lock nor the first message of a line may ever change, or two versions can't tell each other any more that the versions are different.
class Seal:
	const TURNS := 50000 # so that trying out all secrets takes for ever
	static var last: Seal
	var secret := ""
	var room := "" # the name of the room at the meeting point, which tells nobody the secret
	var key: PackedByteArray
	var stamp: PackedByteArray # for the first message of a line,
	var line: PackedByteArray # for the stamps of all the other messages,
	var letter: PackedByteArray # for what goes through the meeting point,
	var knock: PackedByteArray # and for knocks (meet.gd), so that nothing recorded in one place is worth anything in another place
	var aes := AESContext.new()
	var hmac := HMACContext.new()
	var crypto := Crypto.new()

	static func of(what: String) -> Seal:
		if not last or last.secret != what:
			last = Seal.new(what)
		return last

	func _init(what: String) -> void:
		secret = what
		var k := what.to_ascii_buffer()
		for i in TURNS:
			k = digest(k, k)
		key = digest(k, "key".to_ascii_buffer())
		stamp = digest(k, "stamp".to_ascii_buffer())
		line = digest(k, "line".to_ascii_buffer())
		letter = digest(k, "letter".to_ascii_buffer())
		knock = digest(k, "knock".to_ascii_buffer())
		room = digest(k, "room".to_ascii_buffer()).slice(0, 16).hex_encode()

	func digest(with: PackedByteArray, what: PackedByteArray) -> PackedByteArray:
		hmac.start(HashingContext.HASH_SHA256, with)
		hmac.update(what)
		return hmac.finish()

	func locks(clear: PackedByteArray, with: PackedByteArray) -> PackedByteArray:
		var rest := PackedByteArray()
		rest.resize(16 - clear.size() % 16)
		rest.fill(rest.size())
		var out := crypto.generate_random_bytes(16)
		aes.start(AESContext.MODE_CBC_ENCRYPT, key, out)
		out.append_array(aes.update(clear + rest))
		aes.finish()
		return digest(with, out).slice(0, 16) + out

	# Empty when the message isn't from a player with the code, or was locked for something else.
	func opens(locked: PackedByteArray, with: PackedByteArray) -> PackedByteArray:
		if locked.size() < 48 or locked.size() % 16 or not crypto.constant_time_compare(digest(with, locked.slice(16)).slice(0, 16), locked.slice(0, 16)):
			return PackedByteArray()
		aes.start(AESContext.MODE_CBC_DECRYPT, key, locked.slice(16, 32))
		var clear := aes.update(locked.slice(32))
		aes.finish()
		return clear.slice(0, maxi(clear.size() - clear[-1], 0))

# One end of a line. Nothing here ever waits. In front of each message stand two numbers: which message this is, with the end the message comes from in the highest
# bit and a voice in the next bit, and the last message that has arrived from the other end. So nobody can send an old message of the line again, and each end knows how much is still on the way.
# The friend's first message begins with random bytes, and out of the bytes both ends make a stamp for this one line (`marks`). So a message of one line opens on no
# other line, and the room lets nobody in with a first message that the room knows already (`greet` in host.gd). Without that, a stranger who had recorded a
# friend's packets came in with the packets and threw the friend out (2026-12-29).
class Line:
	var socket: ENetConnection
	var peer: ENetPacketPeer
	var seal: Seal
	var stamp: PackedByteArray # of this line, and before the first message of all lines
	var mark := "" # the beginning of the first message
	var room := false # the room's end, or a friend's
	var alone := false # nobody else uses the socket, so this line has to look for messages
	var address := ""
	var most := LONGEST
	var came: Array[PackedByteArray] = [] # still locked
	var open := false
	var over := false
	var why := 0 # what the other end said while hanging up
	var wrong := false # something came that doesn't open. Anybody can send that in another player's name, so only a stranger has to go for that
	var sent := 0
	var took := 0
	var spoke := 0 # the same for the pieces of voices, which have a separate lane (`speaks`)
	var listened := 0
	var on_way: Array[Vector2i] = [] # number and bytes of each message the other end hasn't confirmed yet
	var waits := 0 # the bytes of all the messages together
	var heard := Time.get_ticks_msec() # when the other end last said anything,
	var said := heard # and this end
	var looked := heard # when this game last listened

	func _init(at: ENetConnection, to: ENetPacketPeer, with: Seal) -> void:
		socket = at
		peer = to
		seal = with
		stamp = seal.stamp
		if to:
			address = to.get_remote_address()

	func opens() -> void: # never earlier: a word about the pace before ENet is through with the greeting ends the line
		open = true
		peer.set_timeout(DAY, DAY, DAY)
		peer.throttle_configure(5000, 32, 0) # ENet would keep back what things look like when the line gets slower

	func marks(first: PackedByteArray) -> void:
		mark = first.slice(0, 32).hex_encode()
		stamp = seal.digest(seal.line, first.slice(0, 32))

	func is_open() -> bool:
		return open and not over

	func is_over() -> bool:
		return over

	func is_silent() -> bool:
		return Time.get_ticks_msec() - heard > SILENT * 1000

	func close() -> void:
		if socket and peer and peer.is_active():
			peer.peer_disconnect_now()
			socket.flush()
		if alone and socket: # so the port is free for the next try
			socket.destroy()
			socket = null
		over = true

	# sure: sent again until the message arrives. What things look like needn't be, because the next look is on the way already.
	func say(message: PackedByteArray, sure := true) -> void:
		if not is_open():
			return
		if waits > JAMMED:
			return close()
		sent += 1
		var out := PackedByteArray()
		out.resize(8)
		out.encode_u32(0, int(room) << 31 | sent)
		out.encode_u32(4, took)
		out = seal.locks(out + message, stamp)
		if not mark:
			marks(out)
		on_way.append(Vector2i(sent, out.size()))
		waits += out.size()
		peer.send(0, out, ENetPacketPeer.FLAG_RELIABLE if sure else ENetPacketPeer.FLAG_UNRELIABLE_FRAGMENT)
		socket.flush()
		said = Time.get_ticks_msec()

	# A piece of a voice (voices.gd). A late word is worth nothing, so a piece is never sent again, goes only when the line has room, and has a separate lane: on the
	# other lane ENet holds everything back until a lost message has come after all, and the voice would stutter.
	func speaks(message: PackedByteArray) -> void:
		if not is_open() or not mark or waits > JAM:
			return
		spoke += 1
		var out := PackedByteArray()
		out.resize(8)
		out.encode_u32(0, int(room) << 31 | 1 << 30 | spoke)
		out.encode_u32(4, took)
		peer.send(1, seal.locks(out + message, stamp), 0)
		socket.flush()

	# The messages that have arrived. Call `hears` every frame.
	func hears() -> Array[PackedByteArray]:
		if alone and socket:
			serves(socket, {peer: self})
		var all: Array[PackedByteArray] = []
		var now := Time.get_ticks_msec()
		if now - looked > 1000: # this computer slept, or built a floor: the silence was here
			heard += now - looked
		looked = now
		var beats := 0
		for packet in came:
			var clear := seal.opens(packet, stamp) if packet.size() <= most + MORE else PackedByteArray()
			var number := clear.decode_u32(0) if clear.size() >= 9 else 0
			var voice := number >> 30 & 1 == 1
			if clear.size() < 9 or number >> 31 == int(room) or number & 0x3fffffff <= (listened if voice else took):
				wrong = true
				continue
			if not mark:
				marks(packet)
			if voice:
				listened = number & 0x3fffffff
			else:
				took = number & 0x3fffffff
			while on_way and on_way[0].x <= clear.decode_u32(4):
				waits -= on_way.pop_front().y
			heard = now
			if clear.size() > 9:
				all.append(clear.slice(8))
			else: # a sign of life
				beats += 1
				if beats > SILENT: # more than a line can hold up
					close()
					break
		came.clear()
		if now - said > PULSE * 1000:
			say(PackedByteArray([0]))
		return all

	# Collects what has arrived at a port, for the lines there ({peer: line}). Who is new gets a line from `comes` at once, because the first message may be here already.
	static func serves(socket: ENetConnection, lines: Dictionary, comes := Callable()) -> void:
		for k in 2000: # in one frame
			var e := socket.service()
			if e[0] == ENetConnection.EVENT_NONE or e[0] == ENetConnection.EVENT_ERROR:
				break
			if e[0] == ENetConnection.EVENT_CONNECT and comes and e[1] not in lines:
				lines[e[1]] = comes.call(socket, e[1])
			var line: Line = lines.get(e[1])
			var packet: PackedByteArray = e[1].get_packet() if e[0] == ENetConnection.EVENT_RECEIVE else PackedByteArray()
			if not line:
				continue
			elif e[0] == ENetConnection.EVENT_CONNECT:
				line.opens()
			elif e[0] == ENetConnection.EVENT_DISCONNECT:
				line.over = true
				line.why = e[2]
			elif not line.over:
				line.came.append(packet)

# Whether this computer lets the game have that port. ENet would print an error.
static func is_free(port: int) -> bool:
	return PacketPeerUDP.new().bind(port) == OK

# A port where lines come in, or with 0 any port. Null if the port is taken.
static func door(port: int, many: int) -> ENetConnection:
	var socket := ENetConnection.new()
	return socket if is_free(port) and socket.create_host_bound("*", port, many, 2) == OK else null

# A line to a room somewhere else, from any port, or from the one port the routers let through.
static func calls(ip: String, port: int, seal: Seal, from := 0) -> Line:
	var socket := door(from, 1)
	var peer := socket.connect_to_host(ip, port, 2) if socket else null
	var line := Line.new(socket, peer, seal)
	line.alone = true
	line.address = ip
	line.over = peer == null
	return line
