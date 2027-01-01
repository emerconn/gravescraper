extends SceneTree
# The servers and the players in the small internets of test/routers.sh. Nobody plays the game here, only the line to the friend is tested (net.gd, host.gd, meet.gd).
#   -- <world, host or guest> <folder for the code> <the host's address on the internet, or -> <what should come of the try: in, or why not>
# Two computers anywhere on the internet can try the real meeting point, with the same ten letters on both. The host waits ten minutes:
#   godot --headless --max-fps 60 --script test/routers.gd -- host /tmp - in --key=abcdefghjk      and the same with guest on the other computer

const Net := preload("res://game/net.gd")
const Host := Net.Host
const Meet := Host.Meet
const Wire := Host.Wire
const Turn := preload("res://test/turn.gd")
const FLOORS := 8 # big messages

var who := ""
var code := ""
var want := ""
var net: Net
var news := []
var heard := 0 # looks from the other player,
var big := [] # and big messages
var strict := false # the router here, as the game sees the router
var relay := Meet.Post.said("relay-is", "off") # what kind of relay the meeting point has: on, off, dead or wrong

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	who = args[0]
	code = args[1] + "/code"
	want = args[3]
	if who in ["world", "router"]:
		return
	var key: String = Meet.Post.said("key", "")
	if key and who == "guest":
		Net.join(Net.writes("192.0.2.1:9", "", key))
	elif who == "host":
		Host.open(key if key else Net.new_code())
		Net.join(Net.writes("127.0.0.1:%d" % Host.us.port, "", Host.us.secret))
		if args[2] == "upnp":
			net = Net.us
			check(await until(func() -> bool: return FileAccess.file_exists(args[1] + "/router.up"), 20), "the router is on") # on a busy machine the game asked before the router was there
			Host.us.ask()
			check(await until(func() -> bool: return ["code"] in news, 12) and Host.us.outside() == OUTSIDE + ":27415", "the router opens the next door, because another computer has the first door: %s %s" % [Host.us.outside(), Host.Door.why])
		else:
			Host.us.desk = Meet.Desk.new(Host.us.seal) if Meet.Post.at else null # without the question to the router, which nobody answers here
		var file := FileAccess.open(code + ".new", FileAccess.WRITE)
		file.store_string(Net.writes("%s:%d" % [Host.Door.at_home(), Host.us.port], Host.us.outside() if Host.us.outside() else "" if args[2] == "-" else "%s:%d" % [args[2], Host.us.port], Host.us.secret))
		file.close()
		DirAccess.rename_absolute(code + ".new", code)
	else:
		while not FileAccess.file_exists(code):
			await process_frame
		await wait(1.0) # the host has a line to the meeting point by now
		Net.join(FileAccess.get_file_as_string(code))
	net = Net.us
	await call(who + "s")

func wait(secs: float) -> void:
	await until(func() -> bool: return false, secs)

func until(what: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + secs * 1000
	while not what.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
	return true

func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", who, ": ", what)

func _process(delta: float) -> bool:
	if who == "world":
		serves()
	elif who == "router":
		routes()
	if not net:
		return false
	net.poll(delta)
	while true:
		var m := net.next()
		if not m:
			break
		heard += int(m[0] >= 0 and m[3].size() == 3000)
		if m[0] >= 0:
			big.append_array(m[2])
	strict = net.seeker.way.strict if net.seeker else strict
	news.append_array(net.news)
	net.news.clear()
	if net.is_in() and net.is_due():
		var looks := PackedByteArray()
		looks.resize(3000) # more than a packet
		net.speak(looks)
	return false

# --- The players ---

func hosts() -> void:
	if want == "in":
		check(await until(func() -> bool: return net.others().size() == 1, 600 if Meet.Post.said("key", "") else 25), "a friend comes in")
		if relay == "on" or Meet.Way.only:
			check(Host.us.has_relay() and ["relay"] in news, "over the relay, and the player who hosts reads that")
		check(await until(func() -> bool: return heard > 20, 10), "and the friend's messages arrive")
		if Meet.Post.said("then", "") == "floors":
			check(await until(func() -> bool: return big.size() == FLOORS, 25) and range(FLOORS).all(func(k: int) -> bool: return big[k][1][0].size() == 50000 and big[k][1][0].count(k) == 50000), "and whole floors, complete and in order")
		await until(func() -> bool: return net.others().is_empty() and FileAccess.file_exists(code + ".done"), 50)
	else:
		if want == "blocked":
			check(await until(func() -> bool: return ["blocked"] in news, 30), "the player reads that the routers kept a friend out")
		await until(func() -> bool: return FileAccess.file_exists(code + ".done"), 40)
	check(net.is_in() and net.lost < 0, "all well")
	Net.leave()
	if FileAccess.file_exists(code + ".opened"):
		await until(Host.Door.shut, 5)
		check(FileAccess.file_exists(code + ".shut"), "and the router's door is shut again")
	quit()

func guests() -> void:
	if want == "in":
		var there := await until(func() -> bool: return net.is_in() or net.refused != "", 30)
		if Meet.Post.said("key", ""):
			print("the router here is ", "strict" if strict else "friendly")
		check(there and net.is_in(), "is in the room after %.1f s, %s%s" % [net.sought, "over a relay" if net.has_relay() else "by a way opened from inside" if net.found else "straight to an address in the code", "" if net.is_in() else " " + net.refused])
		if net.is_in() and (relay == "on" or Meet.Way.only):
			check(net.has_relay() and ["relay"] in news, "and the friend reads that the way leads over a relay")
		check(await until(func() -> bool: return heard > 20, 10), "and the host's messages arrive")
		var me := net.me
		net.line.close()
		check(await until(func() -> bool: return net.lost >= 0, 3) and await until(func() -> bool: return net.is_in(), 6), "is back when the line broke")
		heard = 0
		check(net.me == me and await until(func() -> bool: return heard > 20, 10), "in the same place, and hears the host")
		if Meet.Post.said("then", ""):
			await call(Meet.Post.said("then", ""))
		check(net.is_in(), "all well")
	else:
		await until(func() -> bool: return net.refused != "", 40)
		check(net.refused == want, "all well, and the player reads why nobody lets the player in (%s after %.0f s)" % [net.refused, net.sought])
	Net.leave()
	FileAccess.open(code + ".done", FileAccess.WRITE).close()
	quit()

# --- What happens in the middle of the game (`changes` and `slow` in routers.sh) ---

func wifi() -> void:
	FileAccess.open(code + ".now", FileAccess.WRITE).close()
	await changed(".after2", "2 seconds without Wi-Fi")
	await changed(".after20", "20 seconds without Wi-Fi")

func stops() -> void:
	FileAccess.open(code + ".now", FileAccess.WRITE).close()
	await changed(".after", "the relay stopped for 3 seconds and forgot everybody")
	check(net.has_relay(), "again over the relay")

func moves() -> void:
	FileAccess.open(code + ".now", FileAccess.WRITE).close()
	await changed(".after", "the host's home got another address")

func sleeps() -> void:
	FileAccess.open(code + ".now", FileAccess.WRITE).close()
	await changed(".after", "the host's computer slept for 8 seconds")

func changed(step: String, what: String) -> void:
	var broke := [false]
	var ends := func() -> bool:
		broke[0] = broke[0] or net.lost >= 0
		return net.refused != ""
	await until(func() -> bool: return ends.call() or FileAccess.file_exists(code + step), 40)
	heard = 0
	var from := Time.get_ticks_msec()
	await until(func() -> bool: return ends.call() or heard > 20, 25)
	check(net.refused == "" and heard > 20, "hears the host again %.1f s after %s, and the line %s %s" % [(Time.get_ticks_msec() - from) / 1000.0, what, "broke" if broke[0] else "held", net.refused])

func floors() -> void:
	for k in FLOORS:
		var plan := PackedByteArray()
		plan.resize(50000)
		plan.fill(k)
		net.tell("floor", [plan])
		await until(func() -> bool: return net.said.is_empty(), 5)
	var from := Time.get_ticks_msec()
	check(await until(func() -> bool: return net.lost >= 0 or not net.line.on_way.any(func(m: Vector2i) -> bool: return m.y > 10000), 20) and net.lost < 0, "%d whole floors go out over a line with 300 ms and 6%% loss (%.1f s, and the line %s)" % [FLOORS, (Time.get_ticks_msec() - from) / 1000.0, "held" if net.lost < 0 else "broke"])

# --- The servers ---

var asked: Array[PacketPeerUDP] = [] # STUN
var door: TCPServer # the meeting point, as in meet/worker.js, without the limits
var posts: Array[WebSocketPeer] = []
var turn: Turn # the relay
var turns := 0 # sign-ins so far
var stopped := 0

func serves() -> void:
	if not door:
		door = TCPServer.new()
		door.listen(8080)
		for port in Meet.PORTS:
			asked.append(PacketPeerUDP.new())
			asked[-1].bind(port)
		turn = Turn.new("203.0.113.1", 3479)
	if turn:
		turn.poll()
		if FileAccess.file_exists(code + ".now") and not stopped and Meet.Post.said("then", "") == "stops":
			stopped = Time.get_ticks_msec()
			turn.close()
			turn = null
	elif Time.get_ticks_msec() - stopped > 3000:
		turn = Turn.new("203.0.113.1", 3479)
		FileAccess.open(code + ".after", FileAccess.WRITE).close()
	for udp in asked:
		while udp.get_available_packet_count() > 0:
			var q := udp.get_packet()
			if q.size() == 20 and q[1] == 1:
				Meet.Way.sends(udp, [udp.get_packet_ip(), udp.get_packet_port()], answer(q, udp.get_packet_ip(), udp.get_packet_port()))
	while door.is_connection_available():
		posts.append(WebSocketPeer.new())
		posts[-1].accept_stream(door.take_connection())
	for i in posts.size():
		posts[i].poll()
		while posts[i].get_available_packet_count() > 0:
			var letter := posts[i].get_packet()
			if letter.size() == 2: # hello
				continue
			var room := posts[i].get_requested_url().right(32)
			if "/guest/" in posts[i].get_requested_url():
				for p in posts:
					if p.get_requested_url().ends_with("/host/" + room) and p.get_ready_state() == WebSocketPeer.STATE_OPEN:
						p.send(PackedByteArray([i + 1]) + letter) # 0 is the meeting point
			elif letter[0] == 0 and letter.size() > 2: # the host asks for a relay, or for the next sign-in (relays in meet/worker.js)
				turns += 1
				if turn:
					turn.lets_in("friend%d" % turns, "word", 900)
				var says := ["t%d" % letter[1] if letter[1] else letter.slice(2).get_string_from_ascii(), "900", "203.0.113.99" if relay == "dead" else "203.0.113.1", "3479", "friend%d" % turns, "nonsense" if relay == "wrong" else "word"]
				posts[i].send(PackedByteArray([0, letter[1]]) + ("" if relay == "off" else "\n".join(says)).to_utf8_buffer())
			elif letter[0] in range(1, posts.size() + 1) and posts[letter[0] - 1].get_ready_state() == WebSocketPeer.STATE_OPEN:
				posts[letter[0] - 1].send(letter.slice(1))
	if Time.get_ticks_msec() > 58000 or FileAccess.file_exists(code + ".done"):
		quit()

func answer(q: PackedByteArray, ip: String, port: int) -> PackedByteArray:
	var mix := q.slice(4)
	var numbers := PackedByteArray()
	if ":" in ip:
		var parts := ip.split(":")
		for part in parts:
			if part == "" and parts.size() < 9: # "2001:db8::1"
				for k in 9 - parts.size():
					numbers.append_array([0, 0])
			else:
				numbers.append_array([part.hex_to_int() >> 8, part.hex_to_int() & 255])
	else:
		for part in ip.split("."):
			numbers.append(int(part))
	for k in numbers.size():
		numbers[k] ^= mix[k]
	return PackedByteArray([1, 1, 0, 8 + numbers.size()]) + mix + PackedByteArray([0, 0x20, 0, 4 + numbers.size(), 0, 2 if ":" in ip else 1, (port >> 8) ^ mix[0], (port & 255) ^ mix[1]]) + numbers

# --- A router that opens doors when asked (UPnP), and answers as routers for homes do ---

const OUTSIDE := "5.5.5.10" # the engine takes no router whose address is reserved, for examples or for homes

var search: PacketPeerUDP
var web: TCPServer
var calls := {} # line: what the line has said so far

func routes() -> void:
	if not search:
		search = PacketPeerUDP.new()
		search.bind(1900)
		search.join_multicast_group("239.255.255.250", "lan")
		web = TCPServer.new()
		web.listen(5000)
		FileAccess.open(OS.get_cmdline_user_args()[1] + "/router.up", FileAccess.WRITE).close()
	while search.get_available_packet_count() > 0:
		var q: String = search.get_packet().get_string_from_ascii()
		if q.begins_with("M-SEARCH") and "InternetGatewayDevice:1" in q:
			Meet.Way.sends(search, [search.get_packet_ip(), search.get_packet_port()], ("HTTP/1.1 200 OK\r\nCACHE-CONTROL: max-age=120\r\nST: urn:schemas-upnp-org:device:InternetGatewayDevice:1\r\nUSN: uuid:0::urn:schemas-upnp-org:device:InternetGatewayDevice:1\r\nEXT:\r\nSERVER: Linux UPnP/1.0\r\nLOCATION: http://10.1.0.1:5000/rootDesc.xml\r\n\r\n").to_ascii_buffer())
	while web.is_connection_available():
		calls[web.take_connection()] = ""
	for c: StreamPeerTCP in calls.keys():
		c.poll()
		if c.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			calls.erase(c)
			continue
		if c.get_available_bytes():
			calls[c] += c.get_string(c.get_available_bytes())
		var q: String = calls[c]
		if not "\r\n\r\n" in q or "Content-Length: " in q and q.get_slice("\r\n\r\n", 1).length() < int(q.get_slice("Content-Length: ", 1).get_slice("\r\n", 0)):
			continue
		var says: Array[String] = opens_door(q)
		c.put_data(("HTTP/1.1 %s\r\nContent-Type: text/xml; charset=\"utf-8\"\r\nConnection: close\r\nContent-Length: %d\r\nServer: Linux UPnP/1.0\r\n\r\n%s" % [says[0], says[1].length(), says[1]]).to_ascii_buffer())
		c.disconnect_from_host()
		calls.erase(c)
		print("asked for ", q.get_slice("\r\n", 0), " ", q.get_slice("#", 1).get_slice("\"", 0) if "#" in q else "", " ", says[0])
	if Time.get_ticks_msec() > 58000 or FileAccess.file_exists(code + ".shut"):
		quit()

static func part(q: String, name: String) -> String:
	return q.get_slice("<%s>" % name, 1).get_slice("</", 0) if "<%s>" % name in q else ""

# The answer to a question over the web, and the door that the question opens or shuts.
func opens_door(q: String) -> Array[String]:
	const WAN := "urn:schemas-upnp-org:service:WANIPConnection:1"
	if q.begins_with("GET"):
		var inner := "<device><deviceType>urn:schemas-upnp-org:device:%s:1</deviceType>%s</device>"
		var service := "<serviceList><service><serviceType>%s</serviceType><serviceId>urn:upnp-org:serviceId:%s</serviceId><controlURL>/ctl/%s</controlURL><eventSubURL>/evt/%s</eventSubURL><SCPDURL>/%s.xml</SCPDURL></service></serviceList>"
		var wan := inner % ["WANConnectionDevice", service % [WAN, "WANIPConn1", "IPConn", "IPConn", "WANIPCn"]]
		var card := inner % ["WANDevice", service % ["urn:schemas-upnp-org:service:WANCommonInterfaceConfig:1", "WANCommonIFC1", "CmnIfCfg", "CmnIfCfg", "WANCfg"] + "<deviceList>%s</deviceList>" % wan]
		return ["200 OK", "<?xml version=\"1.0\"?>\n<root xmlns=\"urn:schemas-upnp-org:device-1-0\"><specVersion><major>1</major><minor>0</minor></specVersion>%s</root>" % inner % ["InternetGatewayDevice", "<friendlyName>Router</friendlyName><deviceList>%s</deviceList>" % card]]
	var asks := q.get_slice("#", 1).get_slice("\"", 0)
	var port := part(q, "NewExternalPort")
	var answer := ""
	if asks == "GetStatusInfo":
		answer = "<NewConnectionStatus>Connected</NewConnectionStatus><NewLastConnectionError>ERROR_NONE</NewLastConnectionError><NewUptime>5000</NewUptime>"
	elif asks == "GetExternalIPAddress":
		answer = "<NewExternalIPAddress>%s</NewExternalIPAddress>" % OUTSIDE
	elif asks == "AddPortMapping" and (port == "27414" or part(q, "NewProtocol") != "UDP" or part(q, "NewInternalClient") != "10.1.0.2" or part(q, "NewInternalPort") != "27414"): # another computer at home has that door
		return ["500 Internal Server Error", "<?xml version=\"1.0\"?>\n<s:Envelope xmlns:s=\"http://schemas.xmlsoap.org/soap/envelope/\" s:encodingStyle=\"http://schemas.xmlsoap.org/soap/encoding/\"><s:Body><s:Fault><faultcode>s:Client</faultcode><faultstring>UPnPError</faultstring><detail><UPnPError xmlns=\"urn:schemas-upnp-org:control-1-0\"><errorCode>718</errorCode><errorDescription>ConflictInMappingEntry</errorDescription></UPnPError></detail></s:Fault></s:Body></s:Envelope>"]
	elif asks in ["AddPortMapping", "DeletePortMapping"]:
		var what := "-A" if asks == "AddPortMapping" else "-D"
		OS.execute("iptables", ["-t", "nat", what, "PREROUTING", "-i", "wan", "-p", "udp", "--dport", port, "-j", "DNAT", "--to", "10.1.0.2:27414"])
		OS.execute("iptables", [what, "FORWARD", "-i", "wan", "-p", "udp", "-d", "10.1.0.2", "--dport", "27414", "-j", "ACCEPT"])
		FileAccess.open(code + (".opened" if what == "-A" else ".shut"), FileAccess.WRITE).close()
	return ["200 OK", "<?xml version=\"1.0\"?>\n<s:Envelope xmlns:s=\"http://schemas.xmlsoap.org/soap/envelope/\" s:encodingStyle=\"http://schemas.xmlsoap.org/soap/encoding/\"><s:Body><u:%sResponse xmlns:u=\"%s\">%s</u:%sResponse></s:Body></s:Envelope>" % [asks, WAN, answer, asks]]
