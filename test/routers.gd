extends SceneTree
# The servers and the players in the small internets of test/routers.sh. Nobody plays the game here, only the line to the friend is tested (net.gd, host.gd, meet.gd).
#   -- <world, host or guest> <folder for the code> <the host's address on the internet, or -> <what should come of the try: in, or why not>
# Two computers anywhere on the internet can try the real meeting point, with the same ten letters on both. The host waits ten minutes:
#   godot --headless --max-fps 60 --script test/routers.gd -- host /tmp - in --key=abcdefghjk      and the same with guest on the other computer

const Net := preload("res://game/net.gd")
const Host := Net.Host
const Meet := Host.Meet
const Wire := Host.Wire

var who := ""
var code := ""
var want := ""
var net: Net
var news := []
var heard := 0 # looks from the other player
var strict := false # the router here, as the game sees the router

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	who = args[0]
	code = args[1] + "/code"
	want = args[3]
	if who == "world":
		return
	var key: String = Meet.Post.said("key", "")
	if key and who == "guest":
		Net.join(Net.writes("192.0.2.1:9", "", key))
	elif who == "host":
		Host.open(key if key else Net.new_code())
		Net.join(Net.writes("127.0.0.1:%d" % Host.us.port, "", Host.us.secret))
		Host.us.desk = Meet.Desk.new(Host.us.seal) if Meet.Post.at else null # without the question to the router, which nobody answers here
		var file := FileAccess.open(code + ".new", FileAccess.WRITE)
		file.store_string(Net.writes("%s:%d" % [Host.Door.at_home(), Host.us.port], "" if args[2] == "-" else "%s:%d" % [args[2], Host.us.port], Host.us.secret))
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
	if not net:
		return false
	net.poll(delta)
	while true:
		var m := net.next()
		if not m:
			break
		heard += int(m[0] >= 0 and m[3].size() == 3000)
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
		check(await until(func() -> bool: return heard > 20, 10), "and the friend's messages arrive")
		await until(func() -> bool: return net.others().is_empty() and FileAccess.file_exists(code + ".done"), 30)
	else:
		if want == "blocked":
			check(await until(func() -> bool: return ["blocked"] in news, 30), "the player reads that the routers kept a friend out")
		await until(func() -> bool: return FileAccess.file_exists(code + ".done"), 40)
	check(net.is_in() and net.lost < 0, "all well")
	Net.leave()
	quit()

func guests() -> void:
	if want == "in":
		var there := await until(func() -> bool: return net.is_in() or net.refused != "", 30)
		if Meet.Post.said("key", ""):
			print("the router here is ", "strict" if strict else "friendly")
		check(there and net.is_in(), "is in the room after %.1f s, %s%s" % [net.sought, "by a way opened from inside" if net.found else "straight to an address in the code", "" if net.is_in() else " " + net.refused])
		check(await until(func() -> bool: return heard > 20, 10), "and the host's messages arrive")
		var me := net.me
		net.line.close()
		check(await until(func() -> bool: return net.lost >= 0, 3) and await until(func() -> bool: return net.is_in(), 6), "is back when the line broke")
		heard = 0
		check(net.me == me and await until(func() -> bool: return heard > 20, 10), "in the same place, and hears the host")
		check(net.is_in(), "all well")
	else:
		await until(func() -> bool: return net.refused != "", 40)
		check(net.refused == want, "all well, and the player reads why nobody lets the player in (%s after %.0f s)" % [net.refused, net.sought])
	Net.leave()
	FileAccess.open(code + ".done", FileAccess.WRITE).close()
	quit()

# --- The servers ---

var asked: Array[PacketPeerUDP] = [] # STUN
var door: TCPServer # the meeting point, as in meet/worker.js, without the limits
var posts: Array[WebSocketPeer] = []

func serves() -> void:
	if not door:
		door = TCPServer.new()
		door.listen(8080)
		for port in Meet.PORTS:
			asked.append(PacketPeerUDP.new())
			asked[-1].bind(port)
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
			var room := posts[i].get_requested_url().right(32)
			if "/guest/" in posts[i].get_requested_url():
				for p in posts:
					if p.get_requested_url().ends_with("/host/" + room) and p.get_ready_state() == WebSocketPeer.STATE_OPEN:
						p.send(PackedByteArray([i]) + letter)
			elif letter[0] < posts.size():
				posts[letter[0]].send(letter.slice(1))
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
