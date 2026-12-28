extends RefCounted
# The line to the others you play with: to the room in the game of the player who hosts (host.gd), which passes on what everybody sends. This only
# carries messages; what the messages mean is in coop.gd. `us` is null when the player plays alone, and then nothing here costs anything.
# `us` is static, so the line survives when everybody died and the game starts again.
#
# There's one message from each player, PACE times a second and always to everybody:
# first what happened (`tell`: a name and some values, never lost, in the order of sending), then how everything looks right
# now, where only the newest counts.

const Host := preload("res://game/host.gd")
const PACE := 1 / 20.0
const SILENT := 3.0 # seconds without a word from a player, and that player's computer is asleep or the line is dead
const PATIENCE := 6.0 # seconds you wait for a broken line before you go on alone
const TRY := 3.0 # seconds for the host to answer at one address,
const SEARCH := 20.0 # and at all addresses in turns
const JAM := 16384 # bytes still waiting to go out: what things look like can wait then, what happened can't
const LETTERS := "abcdefghjkmnpqrstuvwxyz23456789" # none that look alike
const SERVER := "wss://emerconn.com/gravescraper/" # gone with the phone's part, like is_code and from_page

static var us: RefCounted

var code := "" # the host's
var ways: Array[String] = [] # the host's addresses: at home, and on the internet
var way := -1 # the address tried last
var secret := new_code() # lets you have your place back when your line breaks
var line: Host.Line
var greeted := false
var inbox: Array[PackedByteArray] = []
var me := -1 # your number, 0 to 3
var here := {} # number: since when. The player who has been here longest runs the waves
var quiet := {} # number: seconds since that player last said anything
var refused := "" # why the player goes on alone: "full", "old", "gone" (the host has left), "broke", or "far" (the host was at no address). The refusal stays
var host_has := "" # the host's version, when "old"
var been := false # in the room before
var sought := 0.0 # seconds until then
var lost := -1.0 # seconds since the line broke, or below 0
var company := false # there was another player then
var news: Array[Array] = [] # what the room says: [in, came, left or lost, who], and to the host more (host.gd)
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

static func is_code(what: String) -> bool:
	return RegEx.create_from_string("^[a-z0-9]{8,16}$").search(what) != null

static func from_page(address_there: String) -> PackedStringArray:
	return ["Origin: %s://%s" % ["https" if address_there.begins_with("wss") else "http", address_there.get_slice("/", 2)]]

# What a friend needs to find the host, in 31 letters: ten for the address at home ("1.2.3.4:5678"), ten for the address on the internet (or ""), ten for the
# secret, and a last letter that only fits when all the others are right.
static func writes(home: String, outside: String, key: String) -> String:
	var all := pack(home) + pack(outside) + key
	return all + last_letter(all)

static func pack(address: String) -> String:
	var n := 0
	for part in address.get_slice(":", 0).split("."):
		n = n << 8 | int(part)
	n = n << 16 | int(address.get_slice(":", 1))
	var all := ""
	for i in 10: # more than the 48 bits of an address
		all = LETTERS[n % LETTERS.length()] + all
		n /= LETTERS.length()
	return all

static func unpack(letters: String) -> String:
	var n := 0
	for l in letters:
		n = n * LETTERS.length() + LETTERS.find(l)
	return "%d.%d.%d.%d:%d" % [n >> 40 & 255, n >> 32 & 255, n >> 24 & 255, n >> 16 & 255, n & 65535]

# Another letter when any one letter is another, or two neighbours have changed places.
static func last_letter(letters: String) -> String:
	var n := 0
	for l in letters:
		n = (n * 3 + LETTERS.find(l) + 1) % LETTERS.length()
	return LETTERS[n]

# The code in a message, or nothing. The friend may copy the whole message around the code too.
static func reads(text: String) -> String:
	var found := RegEx.create_from_string("grave-([%s]{31})\\b" % LETTERS).search(text.to_lower())
	return found.get_string(1) if found and last_letter(found.get_string(1).left(30)) == found.get_string(1)[-1] else ""

# What to send a friend.
func invites() -> String:
	return "grave-" + (writes(Host.us.at_home(), Host.us.outside(), Host.us.secret) if Host.us else code)

# This player hosts, and is the first player in the room.
static func host() -> bool:
	if not Host.open(new_code()):
		return false
	join(writes("127.0.0.1:%d" % Host.us.port, "", Host.us.secret))
	return true

static func join(there: String) -> void:
	us = new()
	us.code = there
	us.ways.append(unpack(there.left(10)))
	if there.substr(10, 10) != pack(""):
		us.ways.append(unpack(there.substr(10, 10)))
	us.dial()

static func leave() -> void:
	if us and us.line:
		us.line.close()
	us = null
	if Host.us:
		Host.us.close()

func dial() -> void:
	dialled = 0
	greeted = false
	if not been:
		way = (way + 1) % ways.size()
	var tcp := StreamPeerTCP.new()
	tcp.connect_to_host(ways[way].get_slice(":", 0), int(ways[way].get_slice(":", 1)))
	line = Host.Line.new(tcp)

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
	if line.waits.size() > JAM:
		if not said:
			return
		looks = PackedByteArray()
	var out := PackedByteArray([255, again & 255, 0, 0, 0, 0])
	out.encode_u32(2, events.size())
	out.append_array(events)
	out.append_array(looks)
	line.say(out)
	said = []

# Collects what has arrived. Call `poll` every frame, also when the game is paused.
func poll(delta: float) -> void:
	paced += delta
	dialled += delta
	if lost >= 0: # also while a new try neither works nor fails
		lost += delta
	elif not been:
		sought += delta
	for id: int in quiet:
		quiet[id] += delta
	if Host.us:
		Host.us.poll()
		news.append_array(Host.us.news)
		Host.us.news.clear()
	if refused:
		return
	inbox.append_array(line.hears())
	if line.is_open() and not greeted:
		greeted = true
		line.tcp.set_no_delay(true)
		line.say(("%s%s\n%d\n%s" % [code.substr(20, 10), secret, me, Host.Version.text()]).to_ascii_buffer())
	if lost > PATIENCE or sought > SEARCH:
		refused = "broke" if been else "far"
	elif not inbox and (line.is_over() or line.is_silent() or not is_in() and dialled > TRY): # or the host's last words are still in the inbox
		hang_on()

# The next message: [the sender's number, how often the sender started again, what happened, how things look]. From -1: look at `news`.
func next() -> Array:
	if not inbox:
		return []
	var packet: PackedByteArray = inbox.pop_front()
	if packet[0] == Host.ALL:
		hear(bytes_to_var(packet.slice(1)))
	elif packet.size() >= 6 and packet[0] in here and packet[0] != me:
		var long: int = packet.decode_u32(2)
		if long <= packet.size() - 6:
			var events: Variant = bytes_to_var(packet.slice(6, 6 + long)) if long else []
			if events == null and Host.us:
				Host.us.throw_out(packet[0])
			quiet[int(packet[0])] = 0.0
			return [int(packet[0]), packet[1], events.slice(0, 300).filter(is_event) if events is Array else [], packet.slice(6 + long)]
	return [-1]

static func is_event(event: Variant) -> bool:
	return event is Array and event.size() == 2 and event[0] is String and event[1] is Array

func hang_on() -> void:
	if been and lost < 0:
		lost = 0.0
		company = here.size() > 1
		here.clear()
		said.clear()
		news.append(["lost", me])
	if dialled > 0.3 + maxf(lost, 0) / 3:
		dial()

# What the room says. Another person's computer may be the host's.
func hear(message: Variant) -> void:
	if not message is Dictionary:
		return
	var places := range(Host.MOST)
	if message.has("full") or message.has("old") or message.has("gone"):
		refused = "full" if message.has("full") else "old" if message.has("old") else "gone"
		host_has = str(message.get("old")).left(40)
		line.close()
	elif message.get("you") in places and message.get("here") is Dictionary:
		me = message.you
		been = true
		lost = -1.0
		here.clear()
		quiet.clear()
		for id: Variant in message.here:
			if id in places and message.here[id] is int:
				here[id] = message.here[id]
				quiet[id] = 0.0
		news.append(["in", me])
	elif message.get("came") in places and message.get("since") is int:
		here[message.came] = message.since
		quiet[message.came] = 0.0
		news.append(["came", message.came])
	elif message.get("left") in places:
		here.erase(message.left)
		quiet.erase(message.left)
		news.append(["left", message.left])
