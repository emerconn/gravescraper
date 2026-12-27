extends RefCounted
# The line to the friend who is the tower: a friend with a phone who scanned the code on the player's headstone (web/tower.html). The line goes through
# a separate room on Cloudflare (web/tower.js) with only the player and the tower inside, so the line works the same whether the player plays alone or
# with friends. What comes in and what the messages do to the player is in haunt.gd; phone.gd carries the messages. `us` is null until the player invites a tower, and
# static, so the line stays when the player has died and begins again.
#
# The code comes out of a secret that only this page knows, so a phone with the code can be the tower and never the game. To throw
# the tower out the player hangs up, and the next code is another code. The phone is told nothing about the player but what the floor looks like.
#
# Cloudflare counts messages, so while nobody is there the game says next to nothing, and otherwise PACE pictures a second.

const Net := preload("res://game/net.gd")
const PACE := 0.25 # seconds between two pictures of the floor
const PING := 30.0 # and between two signs of life while no phone is there. The room answers pings while asleep
const GONE := 25.0 # a phone sends a message every 10 seconds. Without a word for this long nobody is holding the phone
const LONG := 10 # letters of a code

static var us: RefCounted

var secret := Net.new_code() + Net.new_code()
var code := code_of(secret)
var address := ""
var page := "" # what the code on the stone says
var socket: WebSocketPeer # null in the tests, which use the two lists instead
var inbox: Array = [] # from the phone, as bytes
var outbox: Array = []
var up := false # there's a room
var held := false # and a phone in the room
var quiet := 0.0 # seconds since the phone said anything
var paced := 0.0
var pinged := 0.0
var dialled := 0.0
var tries := 0 # since the line last worked
var name := -1 # which of haunt.gd's names the tower has
var known := false # the tower has been announced
var takes := 0 # how often a player was hurt since the phone is the tower
var eaten := 0 # and how often the tower killed all players

static func open(at := "") -> void:
	us = new()
	if at:
		us.address = at + us.code
		us.page = at
	elif not OS.has_feature("web"): # there's nobody to ask
		us.page = "#" + us.code
		return
	else:
		us.address = str(JavaScriptBridge.eval("new URL('tower/%s', location.href.replace(/^http/, 'ws')).href" % us.code, true))
		us.page = str(JavaScriptBridge.eval("new URL('tower', location.href).href.replace(/[?#].*/, '')", true))
	us.page += "#" + us.code
	us.dial()

# taken: because another phone is the tower of this game.
static func hang_up(taken := false) -> void:
	if us:
		us.say(PackedByteArray([OUT, int(taken)]))
		if us.socket:
			us.socket.close()
	us = null

# web/tower.js does the same to see that the caller is really the game.
static func code_of(what: String) -> String:
	var hashed := what.sha256_buffer()
	var all := ""
	for i in LONG:
		all += Net.LETTERS[hashed[i] % Net.LETTERS.length()]
	return all

func dial() -> void:
	dialled = 0
	socket = WebSocketPeer.new()
	socket.inbound_buffer_size = 1 << 14
	socket.outbound_buffer_size = 1 << 17
	if not OS.has_feature("web"):
		socket.handshake_headers = PackedStringArray(["Origin: http://" + address.get_slice("/", 2)])
	socket.connect_to_url("%s?as=game&me=%s" % [address, secret])

func say(what: Variant) -> void:
	if not socket:
		outbox.append(what)
	elif socket.get_ready_state() == WebSocketPeer.STATE_OPEN and socket.get_current_outbound_buffered_amount() < 1 << 16:
		if what is String:
			socket.send_text(what)
		else:
			socket.send(what)

# Collects what has arrived. Call `poll` every frame, also when the game is paused. Returns true when a phone has just come or gone.
func poll(delta: float) -> bool:
	paced += delta
	dialled += delta
	quiet += delta
	var was := held
	if socket:
		socket.poll()
		var state := socket.get_ready_state()
		if state == WebSocketPeer.STATE_CLOSED or state == WebSocketPeer.STATE_CONNECTING and dialled > 8:
			up = false
			if dialled > 3 and quiet > 6: # the phone gets a moment, or the tower would be announced again each time the line breaks
				held = false
			if dialled > minf(3 * pow(2, tries), 40): # not too often: everybody at home shares what one address may do
				tries += 1
				dial()
		else:
			while socket.get_available_packet_count():
				var bytes := socket.get_packet()
				if socket.was_string_packet():
					hear(bytes.get_string_from_utf8())
				elif inbox.size() < 60:
					inbox.append(bytes)
	if up and not held:
		pinged += delta
		if pinged > PING:
			pinged = 0
			say("ping")
	if held and quiet > GONE:
		held = false
	return held != was

# What the room says.
func hear(what: String) -> void:
	if what == "pong":
		return
	var message: Variant = JSON.parse_string(what)
	if not message is Dictionary:
		return
	if message.has("you"):
		up = true
		tries = 0
	if message.get("hand") is bool:
		held = message.hand
		quiet = 0

# The next thing a finger did: [what, numbers ...], or nothing.
func next() -> Array:
	while inbox:
		var b: PackedByteArray = inbox.pop_front()
		quiet = 0.0
		held = held or up or not socket # only a phone sends such messages
		if b.size() < 1 or b.size() > 16:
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
