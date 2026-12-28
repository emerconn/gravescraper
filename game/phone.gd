extends RefCounted
# The line to the friend who is the tower: a friend with a phone who scanned the code on the player's headstone. The player's game is the server: the game hands
# the phone the page (tower.html) over plain http, and the page opens a WebSocket to the same port. So nothing runs on the internet, and the phone has to be in the
# player's Wi-Fi. What comes in and what the messages do to the player is in haunt.gd; phone.gd carries the messages. `us` is null until the player invites a tower,
# and static, so the line stays when the player has died and begins again.
#
# Every device at home may knock. A caller without the code gets the page, which says nothing about the game, and nothing else. One phone at a time is the `hand`.
# To throw the tower out the player hangs up, and the next code is another code. The game never waits for a caller.
#
# phone.gd reads the web requests and the WebSocket's frames without WebSocketPeer: there a request with two words in the first line crashes Godot 4.8, and every
# other broken request prints an error, so any device at home could shut the game. And this way page and line need only one port.

const Net := preload("res://game/net.gd")
const Door := preload("res://game/door.gd")
const PAGE := "res://game/tower.html" # Godot doesn't know the page as a part of the game, so export_presets.cfg names the page too
const PACE := 0.25 # seconds between two pictures of the floor
const GONE := 25.0 # a phone sends a message every 10 seconds. Without a word for this long nobody is holding the phone,
const ASLEEP := 30.0 # and after this long another phone may have the place
const CALLERS := 8 # at once, besides the hand
const PATIENCE := 10.0 # seconds a caller has to ask, and to take the next piece of the answer
const ASKS := 8192 # bytes in a request,
const LONGEST := 16 # and in a message from the phone
const RATE := 10.0 # messages a second from the phone,
const BURST := 40.0 # and how many at once
const SEAL := "258EAFA5-E914-47DA-95CA-C5AB0DC85B11" # the same for every WebSocket: shows that the server has understood the request
# The kinds of frames in a WebSocket.
const TEXT := 1
const BYTES := 2
const CLOSE := 8
const PING := 9
const PONG := 10

static var us: RefCounted

var code := Net.new_code()
var server: TCPServer # null in the tests, which use the two lists instead
var html := PackedByteArray()
var callers: Array[Caller] = []
var hand: Caller # the phone that is the tower
var inbox: Array = [] # from the phone, as bytes
var outbox: Array = []
var held := false # a phone is there
var quiet := 0.0 # seconds since the phone said anything
var paced := 0.0
var may := BURST # how many messages the phone may send right now
var name := -1 # which of haunt.gd's names the tower has
var known := false # the tower has been announced
var takes := 0 # how often a player was hurt since the phone is the tower
var eaten := 0 # and how often the tower killed all players

# A browser that wants the page, the phone's line, or a stranger.
class Caller:
	var stream: StreamPeerTCP
	var heard := PackedByteArray() # and not read yet
	var out := PackedByteArray() # still to be sent
	var age := 0.0
	var me := "" # a word the page makes up once, so that a phone whose line broke gets the same place back
	var answered := false # only the end is still to come

	func _init(from: StreamPeerTCP) -> void:
		stream = from
		stream.set_no_delay(true)

	# Hears and sends as much as goes right now. False once the line is dead, or the caller has the whole answer.
	func is_there() -> bool:
		stream.poll()
		if stream.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			return false
		var many := mini(stream.get_available_bytes(), ASKS - heard.size())
		if many > 0:
			heard.append_array(stream.get_partial_data(many)[1])
		if out:
			var sent: int = stream.put_partial_data(out)[1]
			out = out.slice(sent)
			if sent:
				age = 0
		return not answered or not out.is_empty() or heard.is_empty() and age < 2 # a browser hangs up first, or says goodbye

	func frame(kind: int, what: PackedByteArray) -> void:
		var long := what.size()
		out.append_array(PackedByteArray([0x80 | kind, long] if long < 126 else [0x80 | kind, 126, long >> 8, long & 255]))
		out.append_array(what)

	func bye(number: int, why := "") -> void:
		frame(CLOSE, PackedByteArray([number >> 8, number & 255]) + why.to_ascii_buffer())
		answered = true
		heard.clear()
		age = 0

# False when this computer is in no network, so that no phone could get here.
static func open() -> bool:
	if not Door.at_home():
		return false
	if us:
		return true
	var line := new()
	line.html = FileAccess.get_file_as_bytes(PAGE)
	line.server = TCPServer.new()
	if line.server.listen(0, "0.0.0.0") != OK: # any free port
		return false
	us = line
	return true

# What the code on the stone says. The computer may be in another network than a moment ago.
func page() -> String:
	return "http://%s:%d/#%s" % [Door.at_home(), server.get_local_port(), code]

# taken: because another phone is the tower of this game.
static func hang_up(taken := false) -> void:
	if us:
		us.say(PackedByteArray([OUT, int(taken)]))
		if us.hand:
			us.hand.bye(1000)
			us.hand.is_there() # the last moment to send anything
	us = null

func say(what: Variant) -> void:
	if not server:
		outbox.append(what)
	elif hand and hand.out.size() < 1 << 16: # in a bad Wi-Fi some pictures are left out
		hand.frame(TEXT if what is String else BYTES, what.to_utf8_buffer() if what is String else what)

# Lets callers in, and collects what has arrived. Call `poll` every frame, also when the game is paused.
func poll(delta: float) -> void:
	paced += delta
	quiet += delta
	may = minf(may + delta * RATE, BURST)
	if server:
		if hand and not hand.is_there():
			hand = null
			held = false
		listens() # before the callers: a page that is loaded again says goodbye and knocks in the same moment
		for i in CALLERS:
			var stream := server.take_connection() if server.is_connection_available() else null
			if not stream:
				break
			callers.append(Caller.new(stream))
		callers = callers.slice(-CALLERS) # with too many callers, the callers who came first have to go
		for c: Caller in callers.duplicate():
			c.age += delta
			if not c.is_there() or c.age > PATIENCE:
				callers.erase(c)
			elif c.heard and not c.answered:
				answer(c)
	if quiet > GONE:
		held = false

# What the caller gets: the page, a place as the hand, or the reason why not.
func answer(c: Caller) -> void:
	var asked := c.heard.get_string_from_ascii()
	if not asked.begins_with("GET /".left(asked.length())) or c.heard.size() >= ASKS:
		callers.erase(c)
		return
	if not asked.contains("\r\n\r\n"):
		return
	c.heard.clear()
	var path := asked.get_slice("\r\n", 0).get_slice(" ", 1)
	var key := ""
	for row in asked.split("\r\n"):
		if row.to_lower().begins_with("sec-websocket-key:"):
			key = row.get_slice(":", 1).strip_edges()
	if not key:
		var body := html if path.get_slice("?", 0) == "/" else PackedByteArray()
		c.out = ("HTTP/1.1 %s\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: %d\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n" % ["200 OK" if body else "404 Not Found", body.size()]).to_ascii_buffer() + body
		c.answered = true
		return
	c.out = ("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: %s\r\n\r\n" % Marshalls.raw_to_base64((key + SEAL).sha1_buffer())).to_ascii_buffer()
	c.me = path.get_slice("?me=", 1).left(40)
	if path != "/%s?me=%s" % [code, c.me] or c.me.length() < 8:
		c.bye(4000, "nobody") # after a yes, because a page can't see why a WebSocket was refused
	elif hand and hand.me != c.me and quiet < ASLEEP:
		c.bye(4000, "taken")
	else:
		if hand:
			lets_go(4000, "replaced")
		callers.erase(c)
		hand = c
		held = true
		quiet = 0
		may = BURST
		say('{"you": "hand"}')

# Reads the frames from the phone. A browser never cuts messages as short as the page's in two.
func listens() -> void:
	while hand and hand.heard.size() > 1:
		var b := hand.heard
		var kind := b[0] ^ 0x80 # the highest bit says that the message is whole,
		var long := b[1] ^ 0x80 # and here that the message is masked, as every browser's messages are
		if kind not in [BYTES, CLOSE, PING, PONG] or long > (LONGEST if kind == BYTES else 125) or may < 1:
			lets_go(1008, "not a message, or too many")
		elif b.size() < 6 + long:
			return
		elif kind == CLOSE:
			lets_go(1000)
		else:
			may -= 1
			hand.heard = b.slice(6 + long)
			var said := b.slice(6, 6 + long)
			for i in long:
				said[i] ^= b[2 + i % 4]
			if kind == PING:
				hand.frame(PONG, said)
			elif kind == BYTES and inbox.size() < 60:
				inbox.append(said)

func lets_go(number: int, why := "") -> void:
	hand.bye(number, why)
	callers.append(hand)
	hand = null
	held = false

# The next thing a finger did: [what, numbers ...], or nothing.
func next() -> Array:
	while inbox:
		var b: PackedByteArray = inbox.pop_front()
		quiet = 0.0
		held = hand != null or not server
		if b.size() < 1 or b.size() > LONGEST:
			continue
		var all := [b[0]]
		for i in range(1, b.size() - 1, 2):
			all.append(b.decode_s16(i))
		return all
	return []

func is_due() -> bool:
	if not held or paced < PACE:
		return false
	paced = 0
	return true

# What the first byte of a message says the message is, from the game,
const PICTURE := 1
const OUT := 2 # thrown out
# and from the phone.
const HELLO := 1 # the phone wants the whole floor. And the name the phone has: -1 for any
const TAP := 2 # where, in centimetres
const PRESS := 3 # and held the finger there
const LINE := 4 # from, to
const HOLD := 5 # a zombie: which, and where the zombie should go
const DROP := 6 # let go of the zombie
const THERE := 7 # still there
const LAUGH := 8
const FIST := 9 # the tower closes the hand, with all of the tower's blood in the hand
