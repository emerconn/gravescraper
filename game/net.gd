extends RefCounted
# The line to the others you play with: a room on Cloudflare (web/worker.js) that passes on what everybody sends. This only
# carries messages; what the messages mean is in coop.gd. `us` is null when the player plays alone, and then nothing here costs anything.
# `us` is static, so the line survives when everybody died and the game starts again.
#
# There's one message from each player, PACE times a second and always to everybody, because Cloudflare counts messages:
# first what happened (`tell`: a name and some values, never lost, in the order of sending), then how everything looks right
# now, where only the newest counts.

const PROTOCOL := "32" # raise the number when a message changes, and players with an older version are told to reload
const PACE := 1 / 20.0
const SILENT := 3.0 # seconds without a word from a player, and that player's tab is asleep or the line is dead
const PATIENCE := 6.0 # seconds you wait for a broken line before you go on alone
const JAM := 16384 # bytes still waiting to go out: what things look like can wait then, what happened can't
const LETTERS := "abcdefghjkmnpqrstuvwxyz23456789" # none that look alike
# Browsers stop drawing a page nobody sees, and the game with the page, so all the player's zombies would freeze for everybody as soon as the player
# leaves the tab to send the link to a friend. A worker's clock goes on.
const AWAKE := """
(() => {
	if (window.stays_awake) return;
	window.stays_awake = true;
	const raf = requestAnimationFrame.bind(window);
	let jobs = [], asked = false;
	const run = t => { const now = jobs; jobs = []; for (const job of now) job(t); };
	window.requestAnimationFrame = job => {
		jobs.push(job);
		if (!asked) { asked = true; raf(t => { asked = false; run(t); }); }
		return 1;
	};
	const clock = new Worker(URL.createObjectURL(new Blob(['setInterval(() => postMessage(0), 33)'])));
	clock.onmessage = () => { if (document.hidden) run(performance.now()); };
})()
"""

static var us: RefCounted

var code := ""
var address := ""
var secret := new_code() # lets you have your place back when your line breaks
var socket: WebSocketPeer # null in the tests, which use the two lists instead
var inbox: Array = []
var outbox: Array = []
var me := -1 # your number, 0 to 3
var here := {} # number: since when. The player who has been here longest runs the waves
var quiet := {} # number: seconds since that player last said anything
var refused := "" # "full" or "old", and then the refusal stays
var lost := -1.0 # seconds since the line broke, or below 0
var company := false # there was another player then
var news: Array[Array] = [] # what the room says: [in, came, left or lost, who]
var said: Array = [] # what happened, for the next message
var paced := 0.0
var pace := PACE # slower while there's nothing to see of you
var dialled := 0.0 # seconds since we last tried
var tower := 0 # which one you're all in,
var again := 0 # and how often the players started again: what's still on the way from the last game is ignored

# --- Meeting ---

static func new_code() -> String:
	var all := ""
	for b in Crypto.new().generate_random_bytes(10): # nobody finds you by guessing
		all += LETTERS[b % LETTERS.length()]
	return all

# The code comes out of a link, and goes into an address.
static func is_code(what: String) -> bool:
	return RegEx.create_from_string("^[a-z0-9]{8,16}$").search(what) != null

# On the web the room is at the address the game came from.
static func join(room: String, at := "") -> void:
	us = new()
	us.code = room
	us.address = at + room if at else str(JavaScriptBridge.eval("new URL('room/%s', location.href.replace(/^http/, 'ws')).href" % room, true))
	if OS.has_feature("web"):
		JavaScriptBridge.eval(AWAKE, true)
	us.dial()

static func leave() -> void:
	if us and us.socket:
		us.socket.close()
	us = null

# What to send a friend. The link also goes into the player's own address bar: copying can fail without a word.
func link(seed_of_tower: int) -> String:
	var asks := "?room=%s&seed=%d" % [code, seed_of_tower]
	if not OS.has_feature("web"):
		return asks
	JavaScriptBridge.eval("history.replaceState(null, '', location.pathname + '%s')" % asks, true)
	return str(JavaScriptBridge.eval("location.origin + location.pathname", true)) + asks

func dial() -> void:
	dialled = 0
	socket = WebSocketPeer.new()
	socket.inbound_buffer_size = (1 << 20) - 1 # the socket drops the newest message when the buffer is full
	socket.outbound_buffer_size = (1 << 20) - 1
	if not OS.has_feature("web"):
		socket.handshake_headers = PackedStringArray(["Origin: http://" + address.get_slice("/", 2)])
	socket.connect_to_url("%s?me=%s&id=%d&build=%s" % [address, secret, me, PROTOCOL])

func is_in() -> bool:
	return me in here

func others() -> Array:
	return here.keys().filter(func(id: int) -> bool: return id != me)

func silent(id: int) -> bool:
	return id != me and quiet.get(id, 0.0) > SILENT

# The player who has been here longest, and is awake, decides about the waves.
func runs_room() -> int:
	var best := me
	for id: int in here:
		if not silent(id) and here[id] < here.get(best, INF):
			best = id
	return best

# --- Talking ---

func tell(what: String, values := []) -> void:
	if here.size() > 1:
		said.append([what, values])

# Alone you only say now and then that you're still there, or the room thinks your line is dead.
func is_due() -> bool:
	return is_in() and paced >= (pace if here.size() > 1 else 5.0)

func speak(looks: PackedByteArray) -> void:
	paced = fmod(paced, pace)
	var events := var_to_bytes(said) if said else PackedByteArray()
	if socket and socket.get_current_outbound_buffered_amount() > JAM:
		if not said:
			return
		looks = PackedByteArray()
	var out := PackedByteArray([255, again & 255, 0, 0, 0, 0])
	out.encode_u32(2, events.size())
	out.append_array(events)
	out.append_array(looks)
	if not socket:
		outbox.append(out)
	elif socket.send(out) != OK:
		return # and once more next time
	said = []

# Collects what has arrived. Call `poll` every frame, also when the game is paused.
func poll(delta: float) -> void:
	paced += delta
	dialled += delta
	if lost >= 0: # also while a new try neither works nor fails
		lost += delta
	for id: int in quiet:
		quiet[id] += delta
	if socket:
		socket.poll()
		var state := socket.get_ready_state()
		if state == WebSocketPeer.STATE_CLOSED or state == WebSocketPeer.STATE_CONNECTING and dialled > 5:
			hang_on()
		else:
			while socket.get_available_packet_count():
				var bytes := socket.get_packet()
				inbox.append(bytes.get_string_from_utf8() if socket.was_string_packet() else bytes)

# The next message: [the sender's number, how often the sender started again, what happened, how things look]. From -1: look at `news`.
func next() -> Array:
	if not inbox:
		return []
	var packet: Variant = inbox.pop_front()
	if packet is String:
		hear(JSON.parse_string(packet))
	elif packet.size() >= 6 and packet[0] in here and packet[0] != me:
		var long: int = packet.decode_u32(2)
		if long <= packet.size() - 6:
			var events: Variant = bytes_to_var(packet.slice(6, 6 + long)) if long else []
			quiet[int(packet[0])] = 0.0
			return [int(packet[0]), packet[1], events.slice(0, 300).filter(is_event) if events is Array else [], packet.slice(6 + long)]
	return [-1]

static func is_event(event: Variant) -> bool:
	return event is Array and event.size() == 2 and event[0] is String and event[1] is Array

func hang_on() -> void:
	if socket.get_close_reason() in ["full", "old"]:
		refused = socket.get_close_reason()
	if refused:
		return
	if lost < 0:
		lost = 0.0
		company = here.size() > 1
		here.clear()
		said.clear()
		news.append(["lost", me])
	if dialled > 0.3 + lost / 3:
		dial()

# What the room says.
func hear(message: Variant) -> void:
	if not message is Dictionary:
		return
	if message.has("full") or message.has("old"):
		refused = "full" if message.has("full") else "old"
	elif message.has("you"):
		me = int(message.you)
		lost = -1.0
		here.clear()
		quiet.clear()
		for p: Dictionary in message.here:
			here[int(p.id)] = int(p.since)
			quiet[int(p.id)] = 0.0
		news.append(["in", me])
	elif message.has("came"):
		here[int(message.came.id)] = int(message.came.since)
		quiet[int(message.came.id)] = 0.0
		news.append(["came", int(message.came.id)])
	elif message.has("left"):
		here.erase(int(message.left))
		quiet.erase(int(message.left))
		news.append(["left", int(message.left)])
