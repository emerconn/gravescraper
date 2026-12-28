extends RefCounted
# The room where people who play together meet, in the game of the player who hosts. The room knows nothing about the game: the room says which players are
# here, and passes on what the players send. The host's own game comes in the same way as the friends' games (net.gd), so for the rest of the code nobody is
# special, and the host, who is always there first, runs the waves. `us` is null until the player hosts, and static, so the room stays when everybody died
# and the game starts again.
#
# The port may be open to the whole internet, where strangers knock on every port all day. So the secret from the code comes first, and until then the room
# reads next to nothing, answers nothing and keeps nothing. Never a WebSocketPeer here: a stranger's broken request ends the whole game there (Godot 4.8).
#
# A message is four bytes that say how long the message is, and then the message. The room writes the player the message is from into the first byte and passes the
# message on to everybody else, always, so the host's game sees everything a bad friend sends. ALL as the sender is the room, which says something about the
# players: a Dictionary with you, came, left, old, full or gone.

const Door := preload("res://game/door.gd")
const Version := preload("res://game/version.gd")
const ALL := 255
const MOST := 4 # players
const LONGEST := 64 * 1024 # bytes in a message,
const FIRST := 100 # in the first message of a line, which has the secret,
const JAMMED := 1 << 20 # and waiting to go out to a player who doesn't read
const RATE := 40 # messages a second from one player
const SILENT := 10 # seconds without a sign of life, and the line is dead. Messages that a bad line held up for that long may come all at once
const PULSE := 2 # seconds between two signs of life, when there's nothing else to say
const KNOCKS := 8 # strangers at once: more, and the stranger who has waited longest goes
const KNOCK := 5 # seconds a stranger has to say the secret, and a refused friend to read why
const GOODBYE := 300 # milliseconds for the friends to hear that the host leaves

static var us: RefCounted
static var by_hand := "" # the address on the internet, when the player has opened a port without the game's help: "1.2.3.4" or "1.2.3.4:5678"

var door := TCPServer.new()
var port := 0
var secret := ""
var lines: Array[Guest] = []
var asks := false # the router, and the router hasn't answered yet
var asked := false # the question has gone out
var news: Array[Array] = [] # for the player who hosts: ["code"] (the code can be copied now), ["old", the version of a friend who can't come in]
var came := 0 # players so far
var told := -INF # when the player last heard about a friend with another version
var out := PackedStringArray() # addresses of players who sent nonsense, and stay out,
var known := {} # and the players who may come back all the same, because a home has one address for everybody there

# One end of a line between two games, for the room and for net.gd. Nothing here ever waits.
class Line:
	var tcp: StreamPeerTCP
	var most := LONGEST
	var got := PackedByteArray() # the beginning of a message, until the rest is there
	var waits := PackedByteArray() # to go out
	var heard := Time.get_ticks_msec() # when the other end last said anything,
	var said := heard # and this end
	var looked := heard # when this game last listened

	func _init(from: StreamPeerTCP) -> void:
		tcp = from

	func is_open() -> bool:
		return tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED

	func is_over() -> bool:
		return not is_open() and tcp.get_status() != StreamPeerTCP.STATUS_CONNECTING

	func is_silent() -> bool:
		return Time.get_ticks_msec() - heard > SILENT * 1000

	func close() -> void:
		tcp.disconnect_from_host()

	func say(message: PackedByteArray) -> void:
		if waits.size() > JAMMED:
			return close()
		var long := PackedByteArray([0, 0, 0, 0])
		long.encode_u32(0, message.size())
		waits.append_array(long)
		waits.append_array(message)
		said = Time.get_ticks_msec()
		sends()

	func sends() -> void:
		if waits and is_open():
			waits = waits.slice(tcp.put_partial_data(waits.slice(0, LONGEST))[1])

	# The messages that are whole by now. Call `hears` every frame.
	func hears() -> Array[PackedByteArray]:
		var all: Array[PackedByteArray] = []
		var now := Time.get_ticks_msec()
		if now - looked > 1000: # this computer slept, or built a floor: the silence was here
			heard += now - looked
		looked = now
		tcp.poll()
		var many := mini(tcp.get_available_bytes(), most + 4) if is_open() else 0
		if many > 0:
			got.append_array(tcp.get_partial_data(many)[1])
			heard = now
			var at := 0
			var beats := 0
			while got.size() >= at + 4:
				var long := got.decode_u32(at) # below 0 is far too long
				if long < 1 or long > most:
					close()
					break
				if got.size() < at + 4 + long:
					break
				if long > 1:
					all.append(got.slice(at + 4, at + 4 + long))
				else: # a sign of life
					beats += 1
					if beats > SILENT: # more than a line can hold up
						close()
						break
				at += 4 + long
			got = got.slice(at)
		if now - said > PULSE * 1000:
			say(PackedByteArray([0]))
		sends()
		return all

# The room's end of a line.
class Guest extends Line:
	var id := -1 # 0 to 3, or below 0 for a stranger
	var me := "" # made up once by each game, so a player whose line broke gets the same number back
	var since := 0 # the player with the lowest number has been here longest
	var refused := false
	var budget := float(RATE * SILENT) # messages the player may still send now
	var counted := heard # when the room last worked that out
	var knocked := heard

static func open(key: String, from := Door.PORT) -> bool:
	us = new()
	us.secret = key
	for k in Door.TRIES: # another game on this computer may host too
		if us.door.listen(from + k) == OK:
			us.port = from + k
			return true
	us = null
	return false

# The friends' games hang up as soon as the host's last words are there. The room waits for that, because a line that ends while something on the line is still unread
# takes the last words along.
func close() -> void:
	door.stop()
	for g in lines:
		if g.id < 0:
			g.close()
		else:
			tell(g, {gone = true})
	var until := Time.get_ticks_msec() + GOODBYE
	while Time.get_ticks_msec() < until and lines.any(func(g: Guest) -> bool: return g.is_open()):
		OS.delay_msec(5)
		for g in lines:
			g.hears()
	us = null
	Door.shut()

# Where friends find this game: at home, and on the internet ("" if nowhere).
func at_home() -> String:
	var address := Door.at_home()
	return "%s:%d" % [address if address else "127.0.0.1", port]

func outside() -> String:
	if by_hand:
		return by_hand if ":" in by_hand else "%s:%d" % [by_hand, port]
	return "%s:%d" % [Door.outside, Door.port] if Door.outside else ""

# The router first, if friends from elsewhere can't get in yet: then `news` has the code.
func ask() -> void:
	asks = true

# --- Every frame, also when the game stands still ---

func poll() -> void:
	if asks and not Door.is_busy(): # with closing the last door, too
		if asked or outside():
			asks = false
			asked = false
			news.append(["code"])
		else:
			asked = true
			Door.open(port)
	for k in KNOCKS:
		var tcp := door.take_connection() if door.is_connection_available() else null
		if tcp:
			tcp.set_no_delay(true)
			var g := Guest.new(tcp)
			g.most = FIRST
			g.said = 1 << 60 # a stranger hears nothing, no sign of life either
			lines.append(g)
	var strangers := lines.filter(func(g: Guest) -> bool: return g.id < 0)
	for g: Guest in strangers.slice(0, maxi(strangers.size() - KNOCKS, 0)):
		g.close()
	for g: Guest in lines.duplicate():
		for message in g.hears():
			if not g.is_open(): # the message before was one too many
				break
			elif g.id >= 0:
				pass_on(g, message)
			elif not g.refused:
				greet(g, message)
		if g.is_silent() or g.id < 0 and Time.get_ticks_msec() - g.knocked > KNOCK * 1000:
			g.close()
		if g.is_over():
			lines.erase(g)
			if g.id >= 0:
				tell_all({left = g.id})

func players() -> Array[Guest]:
	return lines.filter(func(g: Guest) -> bool: return g.id >= 0 and g.is_open())

# The first message: the secret, and only if the secret is right the rest: `me`, the number the player had, and the version, with a line for each. This message
# has to stay the same in all versions, or nobody reads any more that the versions are different.
func greet(g: Guest, first: PackedByteArray) -> void:
	if not Crypto.new().constant_time_compare(secret.to_ascii_buffer(), first.slice(0, secret.length())):
		return g.close()
	var says := first.slice(secret.length()).get_string_from_ascii().split("\n")
	if says.size() != 3:
		return g.close()
	if g.tcp.get_connected_host() in out and says[0] not in known:
		return g.close()
	var ghost: Guest = null # the room hasn't noticed yet that the player's line broke
	var taken := {}
	for p in players():
		if p.me == says[0]:
			ghost = p
		else:
			taken[p.id] = p.since
	if says[2] != Version.text():
		if Time.get_ticks_msec() - told > 10000:
			told = Time.get_ticks_msec()
			news.append(["old", says[2]])
		return refuse(g, {old = Version.text()})
	if taken.size() >= MOST:
		return refuse(g, {full = true})
	if ghost:
		ghost.id = -1
		ghost.close()
	var free := range(MOST).filter(func(n: int) -> bool: return not taken.has(n))
	var id: int = int(says[1]) if int(says[1]) in free else free[0]
	came += 1
	tell_all({came = id, since = came})
	g.id = id
	g.me = says[0]
	known[g.me] = true
	g.since = came
	g.most = LONGEST
	taken[g.id] = g.since
	tell(g, {you = g.id, here = taken})

func refuse(g: Guest, why: Dictionary) -> void:
	g.refused = true
	tell(g, why) # and the friend's game hangs up

func pass_on(from: Guest, message: PackedByteArray) -> void:
	var now := Time.get_ticks_msec()
	from.budget = minf(from.budget + (now - from.counted) / 1000.0 * RATE, RATE * SILENT) - 1
	from.counted = now
	if from.budget < 0:
		return from.close()
	message[0] = from.id
	for p in players():
		if p != from:
			p.say(message)

func tell(g: Guest, what: Dictionary) -> void:
	g.say(PackedByteArray([ALL]) + var_to_bytes(what))

func tell_all(what: Dictionary) -> void:
	for p in players():
		tell(p, what)

# A player whose messages make no sense plays with another program than this game. Reading such a message prints an error, so there's no second time. Never this
# computer's own address, where the host's game comes from as well.
func throw_out(id: int) -> void:
	for p in players():
		if p.id == id:
			known.erase(p.me)
			if p.tcp.get_connected_host() != "127.0.0.1":
				out.append(p.tcp.get_connected_host())
			p.close()
