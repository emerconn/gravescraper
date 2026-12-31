extends RefCounted
# The room where people who play together meet, in the game of the player who hosts. The room knows nothing about the game: the room says which players are
# here, and passes on what the players send. The host's own game comes in the same way as the friends' games (net.gd), so for the rest of the code nobody is
# special, and the host, who is always there first, runs the waves. `us` is null until the player hosts, and static, so the room stays when everybody died
# and the game starts again.
#
# Friends come in by a gate: the port of the room, which may be open to the whole internet, or a way of one friend's own through both routers (meet.gd). Strangers
# knock on every port all day. So a message only counts when the message is locked with the secret from the code (wire.gd), and until the first such message the
# room reads next to nothing, answers nothing and keeps nothing.
#
# The room writes the player a message is from into the first byte and passes the message on to everybody else, always, so the host's game sees everything a bad
# friend sends. ALL as the sender is the room, which says something about the players: a Dictionary with you, came, left, old or full.

const Door := preload("res://game/door.gd")
const Wire := preload("res://game/wire.gd")
const Meet := preload("res://game/meet.gd")
const Version := preload("res://game/version.gd")
const ALL := 255
const MOST := 4 # players
const FIRST := 100 # bytes in the first message of a line
const RATE := 40 + 30 # messages a second from one player: what happens, and a voice
const WORD := 400 # bytes in a piece of a voice, at most
const KNOCKS := 8 # strangers at once: more, and the stranger who has waited longest goes
const KNOCK := 5 # seconds a stranger has to say the first message, and a refused friend to read why
const QUIET := 3000 # milliseconds without a word from a player, who says something every two seconds at least
const GOODBYE := 300 # milliseconds for the friends to hear that the host leaves,
const LEAVES := 1 # which the room says while hanging up
const SHUTS := 20000 # milliseconds without a friend, and the way of that friend is over

static var us: RefCounted
static var by_hand := "" # the address on the internet, when the player has opened a port without the game's help: "1.2.3.4" or "1.2.3.4:5678"

var gates: Array[Gate] = []
var port := 0 # of the first gate
var secret := ""
var seal: Wire.Seal
var desk: Meet.Desk # at the meeting point, once the player asks friends in
var lines := {} # what ENet calls the other end: the Guest
var asks := false # the router, and the router hasn't answered yet
var asked := false # the question has gone out
var news: Array[Array] = [] # for the player who hosts: ["code"] (the code can be copied now), ["old", the version of a friend who can't come in], ["blocked"] (the routers let no friend through), ["relay"] (a friend plays over a relay)
var came := 0 # players so far
var joined := -INF # when a friend last came in
var told := -INF # when the player last heard about a friend who can't come in
var out := PackedStringArray() # addresses of players who sent nonsense, and stay out,
var marks := {} # how the first messages began that the room has read: each counts only once (wire.gd)
var known := {} # and the players who may come back all the same, because a home has one address for everybody there

# Where lines come in.
class Gate:
	var socket: ENetConnection
	var way: Meet.Way # null for the port of the room
	var used := Time.get_ticks_msec() # when there was last a line
	var beat := 0 # when the next word to the friend is due, whose game may still be knocking

	func is_relay() -> bool:
		return way != null and way.by_relay

	func pumps() -> void:
		if is_relay():
			way.relay.pumps()

	func shuts() -> void:
		socket.destroy()
		if is_relay():
			way.relay.close()

# The room's end of a line.
class Guest extends Wire.Line:
	var id := -1 # 0 to 3, or below 0 for a stranger
	var me := "" # made up once by each game, so a player whose line broke gets the same number back
	var since := 0 # the player with the lowest number has been here longest
	var refused := false
	var budget := float(RATE * Wire.SILENT) # messages the player may still send now
	var counted := heard # when the room last worked that out
	var knocked := heard

static func open(key: String, from := Door.PORT) -> bool:
	us = new()
	us.secret = key
	us.seal = Wire.Seal.of(key)
	for k in Door.TRIES: # another game on this computer may host too
		if us.opens(from + k, 64):
			us.port = from + k
			return true
	us = null
	return false

func opens(at: int, many: int, way: Meet.Way = null) -> bool:
	var gate := Gate.new()
	gate.socket = Wire.door(at, many)
	gate.way = way
	if gate.socket:
		gates.append(gate)
		if gate.is_relay():
			way.relay.joins(gate.socket.get_local_port())
	elif way and way.by_relay:
		way.relay.close()
	return gate.socket != null

# The friends' games confirm that the host has left, and the room waits for that a moment.
func close() -> void:
	if desk:
		desk.close()
	for g: Guest in lines.values():
		if g.id < 0 or not g.is_open():
			g.close()
		else:
			g.peer.peer_disconnect(LEAVES)
	var until := Time.get_ticks_msec() + GOODBYE
	while Time.get_ticks_msec() < until and lines.values().any(func(g: Guest) -> bool: return g.is_open()):
		OS.delay_msec(5)
		for gate in gates:
			gate.pumps()
			Wire.Line.serves(gate.socket, lines)
	for gate in gates:
		gate.pumps()
		gate.shuts()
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

# Whether friends from elsewhere can come in: by the door in the router, or by a way that both games open from inside.
func lets_in() -> bool:
	return outside() != "" or desk != null and desk.post.is_open()

# The router and the meeting point first, if friends from elsewhere can't get in yet: then `news` has the code.
func ask() -> void:
	asks = true
	if not desk and Meet.Post.at:
		desk = Meet.Desk.new(seal)

# --- Every frame, also when the game stands still ---

func poll() -> void:
	if asks and not Door.is_busy() and (not asked or lets_in() or not desk or desk.post.failed): # with closing the last door, too
		if asked or outside():
			asks = false
			asked = false
			news.append(["code"])
		else:
			asked = true
			Door.open(port)
	if desk:
		for way in desk.poll():
			opens(way.open[0], MOST, way)
		if desk.failed: # the friend may have come in by another way
			desk.failed = false
			if joined < desk.began and Time.get_ticks_msec() - told > 60000:
				told = Time.get_ticks_msec()
				news.append(["blocked"])
	for gate: Gate in gates.duplicate():
		gate.pumps()
		Wire.Line.serves(gate.socket, lines, comes)
		if gate.way:
			keeps(gate)
	var strangers := lines.values().filter(func(g: Guest) -> bool: return g.id < 0)
	for g: Guest in strangers.slice(0, maxi(strangers.size() - KNOCKS, 0)):
		g.close()
	for g: Guest in lines.values():
		for message in g.hears():
			if g.is_over(): # the message before was one too many
				break
			elif g.id >= 0:
				pass_on(g, message)
			elif not g.refused:
				greet(g, message)
		if g.id >= 0 and g.is_silent() and desk: # maybe this home has another address now, and then the friend can only ask for the way at the meeting point
			desk.post.renews()
		if g.is_silent() or g.id < 0 and (g.wrong or Time.get_ticks_msec() - g.knocked > KNOCK * 1000):
			g.close()
		if g.is_over():
			lines.erase(g.peer)
			if g.id >= 0:
				tell_all({left = g.id})
	for gate in gates: # what the room has just said goes out at once, and not with the next picture
		gate.pumps()

# Whether a friend plays over a relay right now.
func has_relay() -> bool:
	return lines.values().any(func(g: Guest) -> bool: return g.id >= 0 and gates.any(func(gate: Gate) -> bool: return gate.socket == g.socket and gate.is_relay()))

func comes(socket: ENetConnection, peer: ENetPacketPeer) -> Guest:
	var g := Guest.new(socket, peer, seal)
	g.room = true
	g.most = FIRST
	g.said = 1 << 60 # a stranger hears nothing, no sign of life either
	for gate in gates:
		if gate.socket == socket and gate.is_relay(): # for ENet the friend sits at this computer
			g.address = gate.way.open[1]
	return g

# A friend's own way: the friend's game knocks until the friend's game hears that this game takes the way, too. And nobody needs a way for long that nobody uses.
func keeps(gate: Gate) -> void:
	var now := Time.get_ticks_msec()
	if lines.values().any(func(g: Guest) -> bool: return g.socket == gate.socket):
		gate.used = now
	elif now - gate.used > SHUTS or gate.is_relay() and gate.way.relay.over:
		gate.shuts()
		gates.erase(gate)
	elif now > gate.beat:
		gate.beat = now + Meet.BEAT
		var knock: PackedByteArray = gate.way.knock(Meet.Way.TAKES)
		if gate.is_relay():
			gate.way.relay.say([gate.way.open[1], gate.way.open[2]], knock)
		else:
			gate.socket.socket_send(gate.way.open[1], gate.way.open[2], knock)

func players() -> Array[Guest]:
	var all: Array[Guest] = []
	all.assign(lines.values().filter(func(g: Guest) -> bool: return g.id >= 0 and g.is_open()))
	return all

# The first message: `me`, the number the player had, and the version, with a line for each. This message and the lock have to stay the same in all versions, or
# nobody reads any more that the versions are different.
func greet(g: Guest, first: PackedByteArray) -> void:
	var says := first.get_string_from_ascii().split("\n")
	if says.size() != 3 or g.mark in marks or g.address in out and says[0] not in known:
		return g.close()
	marks[g.mark] = true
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
		if players().any(func(p: Guest) -> bool: return Time.get_ticks_msec() - p.heard > QUIET): # maybe this friend's own game, which crashed. Without an answer the friend rings again until the place is free
			return g.close()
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
	g.most = Wire.LONGEST
	joined = Time.get_ticks_msec()
	taken[g.id] = g.since
	tell(g, {you = g.id, here = taken})
	if gates.any(func(gate: Gate) -> bool: return gate.socket == g.socket and gate.is_relay()):
		news.append(["relay"])

func refuse(g: Guest, why: Dictionary) -> void:
	g.refused = true
	tell(g, why) # and the friend's game hangs up

func pass_on(from: Guest, message: PackedByteArray) -> void:
	var now := Time.get_ticks_msec()
	from.budget = minf(from.budget + (now - from.counted) / 1000.0 * RATE, RATE * Wire.SILENT) - 1
	from.counted = now
	if from.budget < 0:
		return from.close()
	if message.size() > 7 and message.decode_u32(2) == Wire.VOICE: # a voice goes only to the players who want to hear the speaker (voices.gd): the seventh byte has a bit for each
		message[0] = from.id
		for p in players():
			if p != from and message[6] >> p.id & 1 and message.size() < WORD:
				p.speaks(message)
		return
	var sure := message.size() < 6 or message.decode_u32(2) > 0 # something happened (net.gd), and not only how things look
	message[0] = from.id
	for p in players():
		if p != from and (sure or p.waits < Wire.JAM):
			p.say(message, sure)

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
			if p.address != "127.0.0.1":
				out.append(p.address)
			p.close()
