extends RefCounted
# The line to the others you play with: to the room in the game of the player who hosts (host.gd), which passes on what everybody sends. This only
# carries messages; what the messages mean is in coop.gd. `us` is null when the player plays alone, and then nothing here costs anything.
# `us` is static, so the line survives when everybody died and the game starts again.
#
# There's one message from each player, PACE times a second and always to everybody:
# first what happened (`tell`: a name and some values, never lost, in the order of sending), then how everything looks right
# now, where only the newest counts.

const Host := preload("res://game/host.gd")
const Wire := Host.Wire
const Meet := Host.Meet
const PACE := 1 / 20.0
const SILENT := 3.0 # seconds without a word from a player, and that player's computer is asleep or the line is dead
const PATIENCE := 15.0 # seconds the player waits for a broken line before the player goes on alone: a strict router needs some of the seconds, and the host's Wi-Fi may come back
const TRY := 3.0 # seconds for the host to answer,
const SOON := 0.7 # then the meeting point helps as well,
const SEARCH := 20.0 # and seconds for all that together
const WORDS := 100 # pieces of voices that wait at most
const LETTERS := "abcdefghjkmnpqrstuvwxyz23456789" # none that look alike

static var us: RefCounted
static var begun := false # a game has started since the app was opened

var code := "" # the host's
var ways: Array[String] = [] # the host's addresses: at home, and on the internet
var tries: Array[Wire.Line] = [] # lines to all the addresses at once, until one of the lines is the host's
var seeker: Meet.Seeker # looks for a way that both games open from inside,
var found: Array = [] # and the way that opened last: [this computer's port, address, port],
var by_relay := false # over a relay, because both routers are strict (relay.gd)
var secret := new_code() # lets you have your place back when your line breaks
var line: Wire.Line
var greeted := -1.0 # when this game said who the player is, on the clock of `dialled`
var inbox: Array[PackedByteArray] = []
var words: Array[Array] = [] # pieces of the friends' voices: [who, the piece] (voices.gd)
var me := -1 # your number, 0 to 3
var here := {} # number: since when. The player who has been here longest runs the waves
var quiet := {} # number: seconds since that player last said anything
var refused := "" # why the player goes on alone: "full", "old", "gone" (the host has left), "broke", "far" (the host was at no address), or "blocked" (the host is there, but no way opened). The refusal stays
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
	if us:
		us.hangs_up()
	us = null
	if Host.us:
		Host.us.close()

# Rings at all addresses at once, because nobody knows which address leads to the host from here.
func dial() -> void:
	dialled = 0
	greeted = -1
	for l in tries:
		l.close()
	tries.clear()
	var seal := Wire.Seal.of(code.substr(20, 10))
	if found and Wire.is_free(found[0]): # the way is still open when only the line broke
		tries.append(Wire.calls(found[1], found[2], seal, found[0]))
	for way in ways:
		tries.append(Wire.calls(way.get_slice(":", 0), int(way.get_slice(":", 1)), seal))
	line = tries[0]

func hangs_up() -> void:
	line.close()
	keeps_only(line)

func keeps_only(one: Wire.Line) -> void:
	for l in tries:
		if l != one:
			l.close()
	tries.clear()
	if seeker:
		seeker.close()
	seeker = null

# Until the host has let this player in. Who picks up first is probably the host, but the address at home may be another computer's here.
func looks_for_host() -> void:
	for l in tries:
		if l != line:
			l.hears()
	if greeted >= 0 and (line.is_over() or dialled - greeted > TRY):
		line.close()
		tries.erase(line)
		greeted = -1
	if greeted < 0:
		var up := tries.filter(func(l: Wire.Line) -> bool: return l.is_open())
		if up:
			line = up[0]
			line.say(("%s\n%d\n%s" % [secret, me, Host.Version.text()]).to_ascii_buffer())
			greeted = dialled
		elif dialled > (1.0 if been else TRY):
			dial()
	if (lost if been else sought) > SOON and Meet.Post.at and not ways[0].begins_with("127."):
		if not seeker:
			seeker = Meet.Seeker.new(line.seal)
		var way := seeker.poll()
		if way:
			found = way
			by_relay = seeker.way.by_relay
			tries.append(Wire.calls(way[1], way[2], line.seal, way[0]))

func is_in() -> bool:
	return me in here

# Whether the player, or a friend of the player who hosts, plays over a relay right now.
func has_relay() -> bool:
	return by_relay and found and line.address == found[1] or Host.us != null and Host.us.has_relay()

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

# Whether that player has been here longer than the player at this machine.
func is_older(id: int) -> bool:
	return here.get(id, INF) < here.get(me, INF)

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
	if line.waits > Wire.JAM:
		if not said:
			return
		looks = PackedByteArray()
	var out := PackedByteArray([255, again & 255, 0, 0, 0, 0])
	out.encode_u32(2, events.size())
	out.append_array(events)
	out.append_array(looks)
	line.say(out, not said.is_empty())
	said = []

# A piece of the player's voice. to: a bit for each player who wants to hear the player. The host's game passes the piece on to nobody else.
func speaks(piece: PackedByteArray, to: int) -> void:
	if is_in() and to:
		line.speaks(PackedByteArray([255, again & 255, 255, 255, 255, 255, to]) + piece)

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
	for message in line.hears():
		if message[0] == Host.ALL or message.size() <= 7 or message.decode_u32(2) != Wire.VOICE:
			inbox.append(message)
		elif message[0] in here and message[0] != me and words.size() < WORDS:
			quiet[int(message[0])] = 0.0
			words.append([int(message[0]), message.slice(7)])
	if lost > PATIENCE or sought > SEARCH:
		refused = "broke" if been else "blocked" if seeker and seeker.answered else "far"
		hangs_up()
	elif inbox: # maybe the host's last words
		return
	elif line.is_over() and line.why == Host.LEAVES:
		refused = "gone"
		hangs_up()
	elif not is_in():
		looks_for_host()
	elif line.is_over() or line.is_silent():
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

# The line broke, so this game looks for the host again.
func hang_on() -> void:
	lost = 0.0
	company = here.size() > 1
	here.clear()
	said.clear()
	words.clear()
	news.append(["lost", me])
	line.close()
	dial()

# What the room says. Another person's computer may be the host's.
func hear(message: Variant) -> void:
	if not message is Dictionary:
		return
	var places := range(Host.MOST)
	if message.has("full") or message.has("old"):
		refused = "full" if message.has("full") else "old"
		host_has = str(message.get("old")).left(40)
		hangs_up()
	elif message.get("you") in places and message.get("here") is Dictionary:
		me = message.you
		been = true
		lost = -1.0
		keeps_only(line)
		here.clear()
		quiet.clear()
		for id: Variant in message.here:
			if id in places and message.here[id] is int:
				here[id] = message.here[id]
				quiet[id] = 0.0
		news.append(["in", me])
		if has_relay():
			news.append(["relay"])
	elif message.get("came") in places and message.get("since") is int:
		here[message.came] = message.since
		quiet[message.came] = 0.0
		news.append(["came", message.came])
	elif message.get("left") in places:
		here.erase(message.left)
		quiet.erase(message.left)
		news.append(["left", message.left])
