extends "res://test/test_fps.gd"
# A friend with a phone is the tower (haunt.gd): what a finger does to the player, what the player can do about the finger, and that nothing gets stuck.
# "code" checks the code on the headstone, "deeds" the rest.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_tower.gd -- tower

const Haunt := preload("res://game/haunt.gd")
const Phone := preload("res://game/phone.gd")
const Qr := preload("res://game/qr.gd")

var a: Node3D
var p
var h

func _initialize() -> void:
	code()
	a = await new_game(true)
	a.timer = INF
	clear(a)
	p = a.player
	await the_line()
	await a_real_phone()
	await in_the_open()
	await inside()
	await on_strings()
	await on_a_rig()
	await on_the_crane()
	await in_the_middle()
	await power_cut()
	await while_you_shop()
	await back_in_the_dark()
	Phone.us = null
	a.free()
	await finish()

# What the tower has put into the world, besides the tower's footprints.
func left() -> Array:
	return h.get_children().filter(func(n: Node) -> bool: return n.name != "prints")

func secs(n: float) -> void:
	await frames(roundi(n * 60))

func until(what: Callable, most: float) -> bool:
	for i in int(most * 60):
		if what.call():
			return true
		await physics_frame
	return false

# --- The code on the stone ---

# Reads a code the way a phone does once the phone has found the squares: which mask, the bytes in the zigzag, whether the correcting bytes
# agree, and what the bytes say. Written from the standard and not from qr.gd, so a mistake there shows.
func read(dark: Array[PackedByteArray]) -> String:
	var size := dark.size()
	var v := (size - 17) / 4
	var sign := 0
	var there := [[0, 8], [1, 8], [2, 8], [3, 8], [4, 8], [5, 8], [7, 8], [8, 8], [8, 7], [8, 5], [8, 4], [8, 3], [8, 2], [8, 1], [8, 0]] # x, y from the highest bit down
	var again := range(7).map(func(i: int) -> Array: return [8, size - 1 - i]) + range(8).map(func(i: int) -> Array: return [size - 8 + i, 8])
	var second := 0
	for i in 15:
		sign = sign << 1 | dark[there[i][1]][there[i][0]]
		second = second << 1 | dark[again[i][1]][again[i][0]]
	if sign != second:
		return "the two signs differ"
	sign ^= 0b101010000010010
	var rest := sign
	for i in range(14, 9, -1):
		if rest >> i & 1:
			rest ^= 0b10100110111 << (i - 10)
	if rest:
		return "a broken sign"
	if sign >> 13 != 0:
		return "another level"
	var mask := sign >> 10 & 7
	var free := func(x: int, y: int) -> bool:
		if x < 9 and y < 9 or x >= size - 8 and y < 9 or x < 9 and y >= size - 8 or x == 6 or y == 6:
			return false
		return v == 1 or absi(x - (size - 7)) > 2 or absi(y - (size - 7)) > 2
	var flips: Array[Callable] = [func(i: int, j: int) -> bool: return (i + j) % 2 == 0, func(i: int, _j: int) -> bool: return i % 2 == 0, func(_i: int, j: int) -> bool: return j % 3 == 0, func(i: int, j: int) -> bool: return (i + j) % 3 == 0,
		func(i: int, j: int) -> bool: return (i / 2 + j / 3) % 2 == 0, func(i: int, j: int) -> bool: return (i * j) % 2 + (i * j) % 3 == 0, func(i: int, j: int) -> bool: return ((i * j) % 2 + (i * j) % 3) % 2 == 0, func(i: int, j: int) -> bool: return ((i + j) % 2 + (i * j) % 3) % 2 == 0]
	var bits := []
	var up := true
	for right in range(size - 1, 0, -2):
		if right <= 6:
			right -= 1
		for k in size:
			var y := size - 1 - k if up else k
			for x: int in [right, right - 1]:
				if free.call(x, y):
					bits.append(dark[y][x] ^ int(flips[mask].call(y, x)))
		up = not up
	var bytes := []
	for i in bits.size() / 8:
		bytes.append(bits.slice(i * 8, i * 8 + 8).reduce(func(all: int, b: int) -> int: return all << 1 | b, 0))
	var blocks: Array = {1: [1, 16, 10], 2: [1, 28, 16], 3: [1, 44, 26], 4: [2, 32, 18], 5: [2, 43, 24], 6: [4, 27, 16]}[v]
	if bytes.size() != blocks[0] * (blocks[1] + blocks[2]):
		return "%d bytes" % bytes.size()
	var said := []
	for b: int in blocks[0]:
		var block := []
		for i: int in blocks[1] + blocks[2]:
			block.append(bytes[i * blocks[0] + b])
		for power: int in blocks[2]: # the block divides without a rest: worked out by hand, without tables
			var x := 1
			for i in power:
				x = double(x)
			var sum := 0
			for c: int in block:
				sum = product(sum, x) ^ c
			if sum:
				return "block %d is broken" % b
		said += block.slice(0, blocks[1])
	if said[0] >> 4 != 4:
		return "not bytes"
	var long: int = (said[0] & 15) << 4 | said[1] >> 4
	var out := PackedByteArray()
	for i in long:
		out.append((said[i + 1] & 15) << 4 | said[i + 2] >> 4)
	return out.get_string_from_utf8()

func double(x: int) -> int:
	return x << 1 ^ (0x11d if x & 128 else 0)

func product(x: int, y: int) -> int:
	var all := 0
	while y:
		if y & 1:
			all ^= x
		x = double(x)
		y >>= 1
	return all

func code() -> void:
	var wrong := []
	for text: String in ["A", "https://a.b", "http://192.168.178.123:65535/#abcdefghjk", "http://10.0.0.7:49152/#zz23456789", "x".repeat(26), "x".repeat(42), "x".repeat(43), "y".repeat(84), "z".repeat(106)]:
		var made := Qr.make(text)
		var says := read(made) if made else "nothing"
		if says != text:
			wrong.append([text.length(), says])
	check(wrong.is_empty(), "the code says what the code should, whatever the text is %s" % [wrong])
	check(Qr.make("http://192.168.178.123:65535/#abcdefghjk").size() == 29 and Qr.make("w".repeat(107)).is_empty(), "and the code is no bigger than the code has to be")
	var one := Phone.new()
	var two := Phone.new()
	check(one.code.length() == 10 and one.code != two.code, "every code is another code (%s)" % one.code)

# --- What comes over the line ---

func says(what: int, numbers := []) -> void:
	var b := PackedByteArray([what])
	b.resize(1 + numbers.size() * 2)
	for i in numbers.size():
		b.encode_s16(1 + i * 2, clampi(roundi(numbers[i]), -32768, 32767))
	Phone.us.inbox.append(b)

func at(where: Vector3) -> Array:
	return [where.x * 100, where.z * 100]

# What the page makes of a picture.
func seen(b: PackedByteArray) -> Dictionary:
	var picture := {state = b[1], blood = b[2] / 40.0, hearts = [], enemies = [], news = []}
	var i := 6
	for n in b[i]:
		picture.hearts.append([b[i + 1 + n * 7] & 15, b.decode_s16(i + 2 + n * 7) / 100.0, b.decode_s16(i + 4 + n * 7) / 100.0])
	i += 1 + b[i] * 7
	for n in b[i]:
		picture.enemies.append([b[i + 1 + n * 7], b[i + 2 + n * 7], b.decode_s16(i + 3 + n * 7) / 100.0, b.decode_s16(i + 5 + n * 7) / 100.0])
	i += 1 + b[i] * 7
	picture.dark = b.decode_u32(i)
	i += 8
	picture.doors = b.slice(i + 1, i + 1 + b[i])
	i += 1 + b[i]
	for n in b[i]:
		picture.news.append([b[i + 1 + n * 6], b.decode_s16(i + 2 + n * 6) / 100.0, b.decode_s16(i + 4 + n * 6) / 100.0, b[i + 6 + n * 6]])
	picture.whole = i + 1 + b[i] * 6 == b.size()
	return picture

func pictures() -> Array:
	return Phone.us.outbox.filter(func(m) -> bool: return m is PackedByteArray and m[0] == Phone.PICTURE).map(seen)

func the_line() -> void:
	check(a.haunt == null, "nothing of the tower is there until the player invites a friend")
	a.wave = 1
	Phone.us = Phone.new()
	h = Haunt.of(a)
	await frames(30)
	check(not h.here and Phone.us.outbox.is_empty(), "and nothing is sent while nobody is there")
	says(Phone.HELLO, [2])
	await frames(5)
	check(h.here and h.called() == Haunt.NAMES[2] and Haunt.NAMES[2] in a.hud.banner, "a friend comes, and the player is told which friend: %s" % a.hud.banner.replace("\n", ", "))
	var one = dummy(a, p.position + Vector3(3, 0, -6))
	Phone.us.outbox.clear()
	await secs(4)
	var sent: Array = Phone.us.outbox
	check(sent.size() <= 17 and sent.size() >= 12, "%d messages in four seconds" % sent.size())
	check(pictures().all(func(s: Dictionary) -> bool: return s.whole), "all pictures whole")
	var last: Dictionary = pictures()[-1]
	check(Vector2(last.hearts[0][1] - p.position.x, last.hearts[0][2] - p.position.z).length() < 0.02 and Vector2(last.enemies[0][2] - one.position.x, last.enemies[0][3] - one.position.z).length() < 0.1, "with the player and the enemies in the right places")
	for i in 60:
		dummy(a, p.position + Vector3(i % 10 - 5, 0, -i / 10 - 3))
	Phone.us.outbox.clear()
	await secs(0.6)
	var most: int = Phone.us.outbox.map(func(m) -> int: return m.size() if m is PackedByteArray else 0).max()
	check(most < 420, "never more than a few hundred bytes, however many enemies are there (%d)" % most)
	clear(a)
	h.told_floor = -1
	await secs(0.4)
	var plan: Variant = null
	for m: Variant in Phone.us.outbox:
		if m is String:
			plan = JSON.parse_string(m)
	check(plan is Dictionary and plan.rows.size() == a.area.size.y and plan.rows[0].length() == a.area.size.x and plan.lamps.size() == h.lamps.size() and h.lamps.size() > 3 and plan.floor == 1, "the phone gets the whole floor once, %d bytes" % JSON.stringify(plan).length())
	# The friend looked at a message for a moment
	h.blood = 0.4
	Phone.us.held = false
	a.hud.banner = ""
	await secs(4)
	check(h.here and a.hud.banner == "", "a phone that is gone for a moment is still the tower")
	says(Phone.HELLO, [2])
	await frames(5)
	check(h.here and h.blood < 2.0, "and doesn't come back with a full hand (%.1f)" % h.blood)
	Phone.us.held = false
	await secs(Haunt.GRACE + 0.5)
	check(not h.here, "after a while the tower has let go")
	h.blood = 0.0
	says(Phone.HELLO, [2])
	await frames(5)
	check(h.here and h.blood < 0.2, "and only the first time does the tower begin with any blood (%.1f)" % h.blood)
	# Anything at all may come in
	var before: int = a.alive
	for i in 400:
		var junk := PackedByteArray()
		for k in randi() % 20:
			junk.append(randi() % 256)
		Phone.us.inbox.append(junk)
	for what in range(0, 11):
		for numbers: Array in [[], [1], [32767, 32767], [-32768, -32768, 32767, 32767], [0, 0, 0, 0, 0, 0], [255, 0, 0], [NAN if false else 0, 9]]:
			says(what, numbers)
	h.blood = 0.0
	await secs(1)
	check(h.here and a.alive == before and Phone.us.inbox.is_empty() and h.touches.filter(func(t) -> bool: return t.what != "knock").is_empty(), "nonsense does nothing")
	# What the tower pays with
	h.touches.clear()
	h.blood = 0.0
	Phone.us.outbox.clear()
	says(Phone.LINE, at(p.position + Vector3(0, 0, -8)) + at(p.position + Vector3(0, 0, -3)))
	await frames(20)
	check(h.touches.is_empty() and pictures().any(func(s: Dictionary) -> bool: return s.news.any(func(n: Array) -> bool: return n[0] == Haunt.NO and n[3] == 2)), "with an empty hand the tower can't do anything, and is told so")
	h.blood = 0.0
	await secs(3)
	var slow: float = h.blood
	p.health = 70
	p.safe = -1
	p.hurt(30, p.position + Vector3.LEFT)
	h.blood = 0.0
	h.health_was = 70
	await secs(3)
	check(slow > 0.6 and slow < 1.0 and h.blood > slow + 1, "the blood fills alone, and faster when the player is hurt (%.1f, %.1f)" % [slow, h.blood])
	p.health = 100
	# Fright
	fresh()
	h.blood = 0.0
	stand_at(a, p, a.cell_center(8, 9))
	var behind: Vector3 = p.position + p.basis.z * 6
	says(Phone.TAP, at(behind))
	await frames(12)
	check(h.touches.size() == 1 and h.touches[0].what == "knock" and h.touches[0].much == 1.0 and h.blood < 0.2, "a noise behind you is free")
	p.rotation.y += PI
	await frames(3)
	check(h.blood > 0.9 and h.jokes == 1, "turn round to the noise, and the tower's hand fills (%.1f)" % h.blood)
	h.blood = 0.0
	await secs(3)
	for i in 5:
		says(Phone.TAP, at(p.position - p.basis.z * 6))
		await secs(1.2)
	check(h.noises.size() == Haunt.LISTENS and h.blood < 3.0, "after %d noises you don't listen any more, and only stand there" % h.noises.size())
	await secs(4)

# --- Out in the open ---

# --- A real phone: the page and the line from the running game ---

# What the game answers, until the game hangs up. Meanwhile the tower's phone says that the phone is still there.
func ask(what: PackedByteArray, tower: WebSocketPeer = null) -> PackedByteArray:
	var line := StreamPeerTCP.new()
	line.connect_to_host("127.0.0.1", Phone.us.server.get_local_port())
	var answer := PackedByteArray()
	var sent := false
	for i in 900:
		await physics_frame
		if tower:
			tower.poll()
			if i % 300 == 0:
				tower.send(PackedByteArray([Phone.THERE]))
		line.poll()
		if line.get_status() == StreamPeerTCP.STATUS_CONNECTED:
			if not sent:
				line.put_data(what)
				sent = true
			if line.get_available_bytes() > 0:
				answer.append_array(line.get_partial_data(line.get_available_bytes())[1])
		elif sent:
			break
	return answer

func dial(code_there: String, me: String) -> WebSocketPeer:
	var line := WebSocketPeer.new()
	line.connect_to_url("ws://127.0.0.1:%d/%s?me=%s" % [Phone.us.server.get_local_port(), code_there, me])
	await hears(line)
	return line

# Everything the game says in half a second.
func hears(line: WebSocketPeer) -> Array:
	var all := []
	for i in 30:
		await physics_frame
		line.poll()
		while line.get_available_packet_count():
			var bytes := line.get_packet()
			all.append(bytes.get_string_from_utf8() if line.was_string_packet() else bytes)
	return all

func is_open(line: WebSocketPeer) -> bool:
	return line.get_ready_state() == WebSocketPeer.STATE_OPEN

func a_real_phone() -> void:
	h.throw_out()
	check(Haunt.invite(a) and RegEx.create_from_string("^http://[0-9.]{7,15}:[0-9]+/#[a-z0-9]{10}$").search(Phone.us.page()) != null, "the stone says where the game is at home: %s" % Phone.us.page())
	var code_now: String = Phone.us.code
	var whole := FileAccess.get_file_as_bytes(Phone.PAGE)
	var got: PackedByteArray = await ask("GET / HTTP/1.1\r\nHost: x\r\n\r\n".to_ascii_buffer())
	var text := got.get_string_from_utf8()
	check(whole.size() > 50000 and text.begins_with("HTTP/1.1 200") and got.slice(-whole.size()) == whole, "the game hands out the whole page, %d bytes" % whole.size())
	for list: String in ["KINDS", "PUPPETS", "DEEDS"]:
		var there = str_to_var(RegEx.create_from_string("const %s = (\\[.*?\\]);" % list).search(whole.get_string_from_utf8()).get_string(1).replace("'", '"'))
		var here := Array(Haunt[list]).duplicate() # or the list is read only
		if list == "PUPPETS": # the only list without numbers
			there.sort()
			here.sort()
		check(there == here, "%s is the same list in the game and on the page" % list)
	var strangers: Array = (a.Enemy.KINDS.keys() + a.Enemy.GIANTS.keys() + a.MAKES.keys()).filter(func(kind: String) -> bool: return Haunt.AS.get(kind, kind) not in Haunt.KINDS)
	check(not strangers and Haunt.KINDS.size() <= 16, "the phone knows every enemy, or an enemy is drawn as a walker (%s)" % [strangers])
	check(FileAccess.get_file_as_string("res://export_presets.cfg").count('include_filter="game/tower.html"') == 3, "and the page goes into all three apps")
	check(code_now not in text and "https:" not in text and "http:" not in text.get_slice("<html", 1), "and the page says neither the code nor any address on the internet")
	check((await ask("GET /?from=a-friend HTTP/1.1\r\nHost: x\r\n\r\n".to_ascii_buffer())).slice(-whole.size()) == whole, "also when a messenger has put something behind the address")
	check((await ask("GET /favicon.ico HTTP/1.1\r\nHost: x\r\n\r\n".to_ascii_buffer())).get_string_from_utf8().begins_with("HTTP/1.1 404"), "and there's nothing else to have")
	var wrong := await dial("abcdefghjk", "wrongphone")
	check(not is_open(wrong) and wrong.get_close_reason() == "nobody" and not h.here, "a phone with a wrong code finds nobody")
	var one := await dial(code_now, "firstphone")
	one.send(PackedByteArray([Phone.HELLO, 3, 0]))
	var said := await hears(one)
	check(is_open(one) and h.here and h.called() == Haunt.NAMES[3] and said.any(func(m: Variant) -> bool: return m is String and JSON.parse_string(m).has("rows")) and said.any(func(m: Variant) -> bool: return m is PackedByteArray and m[0] == Phone.PICTURE and seen(m).whole), "a phone with the right code is the tower, and gets the floor and pictures")
	var two := await dial(code_now, "secondphone")
	await hears(one)
	check(not is_open(two) and two.get_close_reason() == "taken" and is_open(one) and h.here, "a second phone is told that the place is taken")
	a.hud.banner = ""
	var again := await dial(code_now, "firstphone")
	await hears(one)
	check(is_open(again) and not is_open(one) and Phone.us.held and h.here and a.hud.banner == "", "a phone whose line broke gets the same place back")
	Phone.us.quiet = Phone.ASLEEP + 1
	two = await dial(code_now, "secondphone")
	await hears(again)
	check(is_open(two) and not is_open(again) and Phone.us.held, "and when a phone sleeps, another phone may have the place")
	# Whatever a stranger at home sends. The first one crashes Godot's WebSocketPeer
	var junk := PackedByteArray()
	for i in 9000:
		junk.append(randi() % 256)
	for what: PackedByteArray in ["GET /\r\nA:b\r\nB:c\r\nC:d\r\n\r\n".to_ascii_buffer(), "GET\r\n\r\n".to_ascii_buffer(), "GET / HTTP/1.1".to_ascii_buffer(), "POST / HTTP/1.1\r\n\r\n".to_ascii_buffer(), PackedByteArray([0, 0, 0]), junk, ("GET /" + "x".repeat(9000)).to_ascii_buffer(),
			("GET /%s HTTP/1.1\r\nSec-WebSocket-Key\r\nSec-WebSocket-Key:\r\n\r\n" % code_now).to_ascii_buffer(), "GET /?me=?me=?me= HTTP/1.1\r\nSec-WebSocket-Key: : :\r\n\r\n".to_ascii_buffer()]:
		var answer := (await ask(what, two)).get_string_from_ascii()
		if code_now in answer or "101" in answer and "nobody" not in answer:
			check(false, "a stranger gets %s for %s" % [answer.left(60), what.slice(0, 40)])
	var crowd: Array[StreamPeerTCP] = []
	for i in 40:
		crowd.append(StreamPeerTCP.new())
		crowd[-1].connect_to_host("127.0.0.1", Phone.us.server.get_local_port())
	await hears(two)
	check(Phone.us.callers.size() <= Phone.CALLERS and is_open(two) and h.here and Phone.us.held, "strangers who knock and send nonsense change nothing for the tower")
	check((await ask("GET / HTTP/1.1\r\n\r\n".to_ascii_buffer())).size() > whole.size(), "and the next phone still gets the page")
	crowd.clear()
	for what in [PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17]), "text"]:
		two.send(what) if what is PackedByteArray else two.send_text(what)
		await hears(two)
		check(not is_open(two) and Phone.us.hand == null, "a phone that sends anything else than what a finger does is out")
		two = await dial(code_now, "secondphone")
	for i in 60:
		two.send(PackedByteArray([Phone.THERE]))
	await hears(two)
	check(not is_open(two), "and a phone that sends too much")
	var told := [] # byte by byte, because Godot's WebSocketPeer forgets the last message when the line ends
	(func() -> void: told.append(await ask(("GET /%s?me=secondphone HTTP/1.1\r\nSec-WebSocket-Key: x\r\n\r\n" % code_now).to_ascii_buffer()))).call()
	await frames(30)
	check(Phone.us.held and h.here and told.is_empty(), "but may try again")
	var twin := StreamPeerTCP.new()
	twin.connect_to_host("127.0.0.1", Phone.us.server.get_local_port())
	await frames(5)
	twin.poll()
	Phone.us.hand.heard.append_array(PackedByteArray([0x88, 0x82, 0, 0, 0, 0, 3, 232])) # the old page's goodbye, in the same moment as the new page
	twin.put_data(("GET /%s?me=loadedagain HTTP/1.1\r\nSec-WebSocket-Key: x\r\n\r\n" % code_now).to_ascii_buffer())
	await frames(5)
	check(Phone.us.hand and Phone.us.hand.me == "loadedagain" and h.here, "a friend who loads the page again is the tower again at once")
	(func() -> void: told.append(await ask(("GET /%s?me=loadedagain HTTP/1.1\r\nSec-WebSocket-Key: x\r\n\r\n" % code_now).to_ascii_buffer()))).call()
	await frames(30)
	h.throw_out()
	await frames(30)
	check(told and told[-1].slice(-8) == PackedByteArray([0x82, 2, Phone.OUT, 0, 0x88, 2, 3, 232]) and not h.here, "the player throws the phone out, and the phone is told so")
	Haunt.invite(a)
	two = await dial(code_now, "secondphone")
	check(Phone.us.code != code_now and two.get_close_reason() == "nobody" and not h.here, "and the old code is worth nothing")
	h.throw_out()
	Phone.us = Phone.new() # the lists again
	says(Phone.HELLO, [2])
	await frames(5)

func fresh(health := 100) -> void:
	h.blood = Haunt.FULL
	h.blind = 0.0
	for t in h.touches:
		h.end(t)
	h.touches.clear()
	h.noises.clear()
	h.scare = {}
	p.dragged = Vector3.ZERO
	p.max_health = 100
	p.health = health
	p.safe = -1.0
	a.city.dim = 1.0
	p.velocity = Vector3.ZERO
	p.fall.how = ""
	p.fall.steady = 0.0
	p.dodging = 0.0
	h.health_was = health

func in_the_open() -> void:
	clear(a)
	fresh()
	var l: Dictionary = h.lamps[0]
	var was: float = l.energy
	says(Phone.TAP, at(l.at))
	await secs(0.5)
	check(h.touches.size() == 1 and h.touches[0].hand.visible and not l.dark, "a hand comes for the lamp first")
	await secs(0.7)
	check(l.dark and l.light.light_energy == 0 and h.lamps[1].light.light_energy > 0, "and then the lamp is dark, but only that lamp")
	await secs(Haunt.LASTS.lamp + 0.5)
	check(not l.dark and l.light.light_energy > was * 0.7 and l.on.material_override == a.glow(Color(a.Floors.theme(1, 1).lamp), 2.6), "until the hand lets go")
	await secs(2)
	check(h.touches.is_empty() and left().is_empty(), "and nothing is left of the hand")
	# Shoot the hand
	fresh()
	says(Phone.TAP, at(l.at))
	await secs(1.3)
	stand_at(a, p, Vector3(l.at.x, 0, l.at.z) - l.out * 5)
	await frames(5)
	aim(p, h.touches[0].hand.to_global(Vector3(0, 0.95, 0))) # what the player sees of the hand over the lamp
	await frames(2)
	aim(p, h.touches[0].hand.to_global(Vector3(0, 0.95, 0)))
	Phone.us.outbox.clear()
	p.cooldown = 0
	p.shots.shoot(p.weapon())
	await frames(3)
	check(h.blind > 0 and not l.dark and l.light.light_energy > 0, "shoot the tower's hand, and there's light again")
	var blood: float = h.blood
	says(Phone.TAP, at(l.at))
	await secs(0.8)
	check(h.touches.is_empty() and pictures().any(func(s: Dictionary) -> bool: return s.news.any(func(n: Array) -> bool: return n[0] == Haunt.SPOILED) and s.state & 16), "and the friend with the phone sees nothing for a while, and can't do anything")
	check(blood < Haunt.FULL - 1.5, "and has bled")
	# Lightning puts a lamp out, and the lamp comes back
	fresh()
	h.settled = 0.0 # while the tower is still looking for lamps
	var known: int = h.lamps.size()
	var shines := OmniLight3D.new()
	h.add_child(shines)
	h.strike({at = Vector3(l.at.x, 0, l.at.z), light = shines, step = 0, id = 0}, l.at, false)
	await secs(3)
	check(l.dark and h.lamps.size() == known, "lightning puts a lamp out")
	await secs(10)
	check(not l.dark and l.light.light_energy > 0, "for a while")
	shines.free()
	# A zombie climbs out
	var mid: Vector3 = a.cell_center(8, 9)
	stand_at(a, p, mid + Vector3(0, 0, 6))
	clear(a)
	fresh()
	a.to_spawn = 5
	a.alive = 3
	says(Phone.LINE, at(mid + Vector3(0, 0, -5)) + at(mid))
	await secs(0.4)
	check(h.touches.size() == 1 and h.touches[0].earth.clods.any(func(c: Dictionary) -> bool: return c.up >= 0) and h.touches[0].hand == null, "the floor heaves where the finger went")
	check(await until(func() -> bool: return h.touches[0].hand != null and h.touches[0].hand.out > 0.9, 2), "a hand breaks out at the end of the heaving floor")
	check(await until(func() -> bool: return get_node_count_in_group("enemies") == 1, 2) and a.to_spawn == 4 and a.alive == 4, "and one of the zombies that were coming climbs out there, not one more")
	check(get_nodes_in_group("enemies")[0].position.distance_to(mid) < 2.3 and p.health == 100, "exactly there")
	# On your own two feet
	for aside: bool in [false, true]:
		stand_at(a, p, mid)
		fresh(9)
		says(Phone.LINE, at(mid + Vector3(0, 0, -6)) + at(mid))
		await secs(0.5)
		if aside:
			p.position.x += 1.4
		await secs(1.2)
		if aside:
			check(p.health == 9, "one step aside is enough")
		else:
			check(p.health == 1 and not a.over, "the hand gets the player by the leg, but never takes the last health (%d)" % p.health)
	for how: String in ["waits", "tears loose", "shoots", "hits the hand"]:
		clear(a)
		stand_at(a, p, mid)
		fresh()
		a.to_spawn = 5
		says(Phone.LINE, at(mid + Vector3(0, 0, -6)) + at(mid))
		await until(func() -> bool: return h.touches.size() == 1 and h.touches[0].has("grip"), 3)
		var t: Dictionary = h.touches[0] if h.touches else {}
		Input.action_press("forward")
		await secs(0.3)
		check(t.has("grip") and p.dragged != Vector3.ZERO and flat_to(p.position, mid) < 0.4 and p.head.position.y < 1.4, "the hand holds the player, and pulls the player down (%.2f)" % p.head.position.y)
		check(h.prompt() != "" or a.hud.learnt("tower rise") > 4, "you're told what to do")
		match how:
			"tears loose":
				p.stamina = 1.0
				Input.action_press("dodge")
				await frames(2)
				Input.action_release("dodge")
			"shoots":
				aim(p, t.hand.middle())
				p.cooldown = 0
				p.shots.shoot(p.weapon())
			"hits the hand":
				p.blows.melee()
			"waits":
				await secs(0.8)
		await secs(0.2)
		check(not t.has("grip") and p.dragged == Vector3.ZERO, "%s, and you're free" % how)
		await secs(0.4)
		Input.action_release("forward")
		check(flat_to(p.position, mid) > 0.5, "and can walk")
		await secs(1.5)
	# Shot in time, nobody comes
	clear(a)
	fresh()
	stand_at(a, p, mid + Vector3(0, 0, 5))
	says(Phone.LINE, at(mid + Vector3(0, 0, -4)) + at(mid))
	await until(func() -> bool: return h.touches.size() == 1 and h.touches[0].hand != null and h.touches[0].hand.out > 0.9, 2)
	aim(p, h.touches[0].hand.middle())
	p.cooldown = 0
	p.shots.shoot(p.weapon())
	await secs(3)
	check(get_node_count_in_group("enemies") == 0 and a.to_spawn > 0, "shoot the hand in time, and nobody climbs out")
	# Never without end
	clear(a)
	a.to_spawn = 0
	a.alive = 1
	var came := 0
	for i in 8:
		fresh()
		says(Phone.LINE, at(mid + Vector3(i % 3, 0, -4)) + at(mid + Vector3(i % 3, 0, 0)))
		await secs(3.2)
		came += get_node_count_in_group("enemies")
		clear(a)
	check(came == Haunt.EXTRA, "with no zombie left to come the tower finds %d more, and then no more" % came)
	# As many zombies as there can be: the zombie furthest away comes up here
	clear(a)
	stand_at(a, p, mid)
	fresh()
	a.to_spawn = 9
	var far = dummy(a, mid + p.basis.z * 14)
	far.speed = 1
	a.alive = a.CROWD
	says(Phone.LINE, at(mid - p.basis.z * 8) + at(mid - p.basis.z * 4))
	await until(func() -> bool: return far.position.distance_to(mid - p.basis.z * 4) < 3, 4)
	check(a.alive == a.CROWD and a.to_spawn == 9 and get_node_count_in_group("enemies") == 1 and flat_to(far.position, mid - p.basis.z * 4) < 1 and far.rising > 0, "with a full floor nobody new comes: one you can't see goes under, and comes up there")
	# A giant's hand, from the edge
	for how: String in ["under the hand", "aside", "shot"]:
		clear(a)
		fresh()
		var c: Vector2i = a.map.keys().filter(func(k: Vector2i) -> bool: return a.map.get(k + Vector2i.LEFT, " ") == " " and range(6).all(func(i: int) -> bool: return a.map.get(k + Vector2i(i, 0), " ") == "." and a.map.get(k + Vector2i(i, 1), " ") == "."))[0]
		var edge: Vector3 = a.cell_center(c.x, c.y)
		stand_at(a, p, edge + Vector3(4, 0, 0))
		p.rotation.y = PI / 2
		var one = dummy(a, edge + Vector3(3, 0, 0.6))
		one.health = 80
		var pays: int = a.cash
		says(Phone.LINE, at(edge + Vector3(-1.5, 0, 0)) + at(edge + Vector3(5.5, 0, 0)))
		await secs(1.0)
		check(h.touches.size() == 1 and h.touches[0].what == "slap" and h.touches[0].hand.visible and p.health == 100, "pulled in from the edge, a hand comes over the edge")
		if how == "aside":
			p.position.z -= 2.6
		if how == "shot":
			one.free()
			for i in 3:
				aim(p, h.touches[0].hand.middle())
				await frames(1)
				aim(p, h.touches[0].hand.middle())
				p.cooldown = 0
				p.shots.shoot(p.weapon())
				await frames(4)
			check(h.touches[0].spoiled and h.blind > 0, "three shots, and the hand lets go")
		await secs(1.1)
		if how == "under the hand":
			check(p.health < 90 and (p.fall.how == "knocked" and absf(p.position.z - edge.z) > 1.0 or p.edge.how != ""), "the hand comes down on the player, and throws the player out from under the hand, or over the edge (%d)" % p.health)
			check(not is_instance_valid(one) or one.health <= 0 or one.crawling, "a zombie was under the hand as well")
			check(a.cash == pays, "which pays you nothing")
		else:
			check(p.health == 100, "%s, and nothing happens to you" % how)
		await secs(4.5)
		check(h.touches.is_empty(), "and then the hand is gone")
	# Night
	clear(a)
	fresh()
	stand_at(a, p, mid)
	var one = dummy(a, mid + p.basis.z * 12)
	says(Phone.FIST)
	await secs(1.0)
	check(h.blood < 0.5 and h.lamps.any(func(o: Dictionary) -> bool: return o.dark) and a.city.dim < 1, "all of the tower's blood, and lamp after lamp goes out")
	await secs(1.8)
	check(a.city.dim < 0.05 and h.lamps.all(func(o: Dictionary) -> bool: return o.dark), "and then there's nothing")
	await secs(2.0)
	check(a.city.dim == 1 and h.lamps.all(func(o: Dictionary) -> bool: return not o.dark and o.light.light_energy > 0) and h.touches.is_empty(), "until the night is over")
	var near: float = one.position.distance_to(mid)
	check(near < 9 and near >= Haunt.NEARER - 0.1, "and one zombie stands much nearer (%.1f m)" % near)
	fresh()
	says(Phone.FIST)
	await secs(Haunt.WARNS.dark + 0.4)
	p.cooldown = 0
	p.shots.shoot(p.weapon())
	await secs(0.7)
	check(a.city.dim == 1 and h.touches.is_empty(), "a shot ends the night")
	# Lightning, into what's tallest
	clear(a)
	a.to_spawn = 5
	stand_at(a, p, mid)
	fresh()
	says(Phone.PRESS, at(mid + Vector3(1, 0, 1)))
	await frames(5)
	check(h.touches.size() == 1 and h.touches[0].what == "sky" and h.tallest(mid)[2] == p, "alone out there you're the tallest")
	await secs(Haunt.WARNS.sky - 0.4)
	check(p.health == 100, "you have two seconds")
	await secs(0.6)
	check(p.health < 80 and p.fall.how == "knocked", "and then the lightning finds the player (%d)" % p.health)
	await secs(3)
	fresh()
	stand_at(a, p, mid)
	var big = dummy(a, mid + Vector3(3, 0, 0), "brute")
	says(Phone.PRESS, at(mid + Vector3(1, 0, 1)))
	await secs(Haunt.WARNS.sky + 0.5)
	var cash: int = a.cash
	check(p.health == 100 and big.health > 0 and big.frenzy > 0.9 and p.smith.fires.any(func(f: Array) -> bool: return is_same(f[0], big)), "the lightning takes the brute beside the player instead, which burns and is wild")
	await secs(9)
	check(big.health > 0 and big.frenzy == 0 and a.cash == cash, "for a while, and that pays you nothing")
	clear(a)

# --- Inside ---

# Whether the door throws a player back who walks at the door.
func walks_at(d: Dictionary) -> bool:
	var back := false
	Input.action_press("forward")
	for i in 30:
		await physics_frame
		back = back or p.velocity.dot(d.along) > 1
	Input.action_release("forward")
	return back

func inside() -> void:
	a.go_to_floor(2)
	a.timer = INF
	a.to_spawn = 9
	await frames(3)
	clear(a)
	fresh()
	check(h.lamps.size() == a.shell.lamps.size() and h.lamps.size() > 5, "the tower knows the lamps of the next floor")
	var s = a.shell
	var c: Vector2i = s.doors.keys().filter(func(k: Vector2i) -> bool: return a.map.get(k + Vector2i(roundi(s.doors[k].along.x), roundi(s.doors[k].along.z)) * 2, " ") in ".S" and a.map.get(k - Vector2i(roundi(s.doors[k].along.x), roundi(s.doors[k].along.z)) * 2, " ") in ".S")[0]
	var d: Dictionary = s.doors[c]
	var here: Vector3 = d.node.global_position
	# In your face
	stand_at(a, p, here + d.along * 0.2)
	s.open_door(c, d.along, 3.0)
	await secs(0.6)
	var one = dummy(a, here - d.along * 0.6)
	one.health = 200
	fresh()
	says(Phone.TAP, at(here))
	await secs(0.6)
	check(not d.shut and p.health == 100 and h.touches.size() == 1, "the door shivers, and a hand comes down over the door")
	await secs(0.6)
	check(d.shut and absf(d.angle) < 0.35 and p.health < 100 and p.health > 80, "the door slams in the player's face (%d)" % p.health)
	check(h.hands_of(h.touches[0]).size() == 2 and h.hands_of(h.touches[0]).all(func(o: Node3D) -> bool: return o.out > 0.9 and o.middle().distance_to(p.camera.global_position) > 0.6), "with a hand on each side of the door, and none around the player's head")
	check(absf((p.position - here).dot(d.along)) > 0.5 and (one.pieces[3].has("gone") or one.pieces[5].has("gone")), "the player is thrown out of the doorway, and a zombie loses an arm")
	one.remove_from_group("enemies")
	one.queue_free()
	stand_at(a, p, here + d.along * 1.0)
	p.rotation.y = atan2(d.along.x, d.along.z)
	check(d.shut and await walks_at(d), "the player can't push the door open: the door shoves the player back")
	check("RUN" in h.prompt(), "and the player is told to run at the door")
	stand_at(a, p, here + d.along * 5) # out of the way
	await secs(Haunt.LASTS.door)
	stand_at(a, p, here + d.along * 1.0)
	p.rotation.y = atan2(d.along.x, d.along.z)
	check(not await walks_at(d) and not d.shut, "but only for a few seconds")
	# Run at the door
	d.goal = 0.0
	d.angle = 0.0
	d.speed = 0.0
	d.shut = true
	stand_at(a, p, here + d.along * 0.8)
	await secs(0.3)
	fresh()
	says(Phone.TAP, at(here))
	await secs(1.3)
	check(d.shut and d.held > 0 and p.health == 100, "a door that is shut the hand only holds, and nobody is hurt")
	for i in 2:
		stand_at(a, p, here + d.along * 1.1)
		p.sprinting = true
		s.shoulder(c, d, 1.1)
		p.velocity = -d.along * 7
		p.sprinting = true
		s.shoulder(c, d, 1.1)
		await secs(0.6)
	check(d.broken, "run into the door twice, and the door is in pieces")
	await secs(1.5)
	check(h.touches.is_empty(), "and the hand is gone")
	# The ceiling
	var free: Vector2i = s.covered.keys().filter(func(k: Vector2i) -> bool: return a.map.get(k, " ") == "." and a.Floors.WAYS.all(func(w: Vector2i) -> bool: return a.map.get(k + w, " ") == "." and k + w in s.covered))[0]
	for aside: bool in [true, false]:
		if aside == false:
			free += Vector2i(1, 0)
		var under: Vector3 = a.cell_center(free.x, free.y) + Vector3.UP * a.level.position.y
		stand_at(a, p, under)
		fresh()
		says(Phone.PRESS, at(under))
		await secs(1.2)
		check(free in s.covered and h.touches.size() == 1 and p.health == 100, "dust trickles for a while")
		if aside:
			p.position += Vector3(0, 0, 1.7)
		await secs(1.1)
		check(free not in s.covered and (p.health == 100) == aside, "and then the ceiling comes down%s" % (", beside you" if aside else ", on your head (%d)" % p.health))
		await secs(3)
	# A lamp that is shot down with the lamp's ceiling while a hand holds the lamp
	var hung: Array = h.lamps.filter(func(l: Dictionary) -> bool: return h.lit(l))
	fresh()
	says(Phone.TAP, at(hung[0].at))
	await secs(1.3)
	check(hung[0].dark, "a lamp in a ceiling")
	s.drop(hung[0].of.cell, Vector3.DOWN)
	await secs(1)
	check(h.touches.is_empty() and not hung[0].on.visible, "comes down with the ceiling, hand and all")
	# Laughing
	h.jokes = 0
	h.laughed = -9.0
	says(Phone.LAUGH)
	await frames(5)
	check(h.laughed < 0, "the tower may only laugh when the tower has bitten the player")
	h.bites(p.position, 9)
	says(Phone.LAUGH)
	says(Phone.LAUGH)
	await frames(5)
	check(h.clock - h.laughed < 0.2 and h.stirs > 0, "the tower laughs at the player, and every lamp laughs along")
	await secs(1.5)
	# Knocking
	h.blood = 0.0
	var bare: Vector2i = a.map.keys().filter(func(k: Vector2i) -> bool: return a.map[k] == "#" and h.lamps.all(func(l: Dictionary) -> bool: return h.flat(l.at, a.cell_center(k.x, k.y)) > 3) and s.doors.keys().all(func(o: Vector2i) -> bool: return Vector2(o - k).length() > 2))[0]
	says(Phone.TAP, at(a.cell_center(bare.x, bare.y)))
	await frames(3)
	check(h.touches.size() == 1 and h.touches[0].what == "knock", "a knock costs nothing")
	await secs(3.5)

func flat_to(from: Vector3, to: Vector3) -> float:
	return Vector2(from.x - to.x, from.z - to.z).length()

# The generators are out, and that has nothing to do with the friend who is the tower.
func power_cut() -> void:
	if a.over:
		a.over = false
	Phone.us = Phone.new()
	says(Phone.HELLO, [1])
	a.go_to_floor(4)
	a.timer = INF
	await frames(3)
	clear(a)
	a.to_spawn = 9
	await secs(1)
	var out: Callable = func() -> int: return a.shell.lamps.filter(func(l: Dictionary) -> bool: return l.light.light_energy == 0).size()
	var many: int = a.shell.lamps.size()
	check(a.goal != null and out.call() == many and h.here, "floor 4 is dark")
	fresh()
	check(not h.ask("lamp", h.lamps[0].at, Vector3.ZERO, Vector2i.ZERO), "there's no lamp to put out")
	h.leaves()
	await secs(1)
	check(out.call() == many and a.shell.lamps.all(func(l: Dictionary) -> bool: return l.cut), "the phone is gone, and the floor is as dark as before")

# The tower gets the floor over the player's head, sets a trap there, and the player hears the tower walk.
func while_you_shop() -> void:
	Phone.us = Phone.new()
	says(Phone.HELLO, [1])
	a.go_to_floor(1)
	a.timer = INF
	await frames(3)
	clear(a)
	a.wave = 1
	a.alive = 0
	a.to_spawn = 0
	Phone.us.outbox.clear()
	a.memory.notes.clear() # or the memory says that a KABOOM took the roof of the floor
	a.mason.forget()
	a.floor_cleared()
	await secs(2)
	var plan: Variant = null
	for m: Variant in Phone.us.outbox:
		if m is String:
			plan = JSON.parse_string(m)
	check(plan is Dictionary and plan.floor == 2 and plan.inside and plan.doors.size() == a.next.get_node("shell").doors.size() and plan.lamps.size() > 4, "while the player shops the tower gets the floor that hangs over the player")
	check(pictures().all(func(s: Dictionary) -> bool: return s.whole) and pictures()[-1].doors.size() == plan.doors.size(), "in whole pictures")
	h.blood = 5.0
	var health: int = p.health
	h.noises.clear()
	says(Phone.TAP, [plan.stairs[0] * 200 + 1500, plan.stairs[1] * 200 + 100])
	await secs(1)
	check(h.noises.size() == 1 and h.scare != {}, "the tower walks about up there, and the player hears the steps")
	# A trap in the ceiling
	var s = a.next.get_node("shell")
	var free: Vector2i = s.covered.keys().filter(func(k: Vector2i) -> bool: return a.Floors.generate(1, 2).get(k, " ") == "." and not a.stairs_of(1).cells.grow(2).has_point(k))[0]
	var there: Vector3 = a.cell_center(free.x, free.y)
	says(Phone.PRESS, at(there))
	await secs(0.5)
	check(h.trap.get("what") == "roof" and h.touches.is_empty() and p.health == health and pictures()[-1].state & 128, "the tower sets a trap up there, and nothing happens yet")
	a.enter_next()
	a.timer = INF
	await secs(1)
	check(a.wave == 2 and not h.trap.is_empty() and h.touches.is_empty(), "the trap is still there when the player comes up")
	fresh()
	h.blood = 0.0
	stand_at(a, p, there + Vector3.UP * a.level.position.y)
	a.to_spawn = 5
	await frames(3)
	check(h.trap.is_empty() and h.touches.size() == 1 and h.touches[0].what == "roof", "go there, and the trap goes off, for nothing")
	await secs(3)
	check(free not in s.covered, "with the full warning, and then the ceiling comes down")

# A floor the player has come back to: the lamps are out, only the zombies that lay there get up, and the tower has nothing else to play with.
func back_in_the_dark() -> void:
	clear(a)
	fresh()
	for k in 3:
		var e = dummy(a, p.position + Vector3(2 + k, 0, -3))
		e.health = 1
		e.hurt(100)
	await secs(4)
	a.go_to_floor(3)
	a.timer = INF
	await secs(1)
	clear(a)
	a.go_back(2)
	check(await until(func() -> bool: return a.wave == 2 and a.is_dark() and a.vigil != null, 8), "you're back on floor 2")
	await secs(1)
	p.god = true
	fresh()
	var there: int = a.still_to_come() + get_node_count_in_group("enemies")
	check(h.lamps.filter(h.lit).is_empty() and not h.ask("dark", p.position), "there's nothing left to put out")
	for deed: String in ["rise", "roof", "door", "knock"]:
		fresh()
		h.try_out(deed)
		await secs(2.5)
	check(a.still_to_come() + get_node_count_in_group("enemies") <= there, "and nobody climbs out who wasn't there (%d, %d)" % [a.still_to_come() + get_node_count_in_group("enemies"), there])
	p.god = false

# --- A zombie on strings ---

func on_strings() -> void:
	clear(a)
	fresh()
	var free := func(c: Vector2i) -> bool: return a.map.get(c, " ") == "."
	var roomy: Array = a.map.keys().filter(func(c: Vector2i) -> bool: # with a fixed cell the zombie once began in a wall, and came out on the wrong side
		return free.call(c + Vector2i(0, 4)) and range(20).all(func(i: int) -> bool: return free.call(c + Vector2i(i % 5 - 1, i / 5 - 2))))
	check(not roomy.is_empty(), "there's room for a zombie on strings")
	var from: Vector3 = a.cell_center(roomy[0].x, roomy[0].y) + Vector3.UP * a.level.position.y
	stand_at(a, p, from + Vector3(0, 0, 8))
	for kind: String in ["walker", "brute"]:
		clear(a)
		fresh()
		var e = dummy(a, from, kind)
		e.speed = 2.0
		await secs(0.4)
		h.picture()
		var id: int = h.handles[e.get_instance_id()]
		var to: Vector3 = from + Vector3(4, 0, -2) # away from you
		var far: float = e.position.distance_to(to)
		for i in 14:
			says(Phone.HOLD, [id] + at(to))
			await secs(0.25)
		check(e.position.distance_to(to) < far - 2.0, "a %s goes where the finger goes (%.1f m from there, was %.1f)" % [kind, e.position.distance_to(to), far])
		if kind == "walker":
			check(h.touches.size() == 1 and h.touches[0].get("lines") != null and h.blood > 1.5, "on strings, and the strings are paid for once")
		says(Phone.DROP)
		await secs(0.3)
		check(e.frenzy > 0.9 and e.lost <= 0 and h.touches[0].get("lines") == null, "let go, the zombie is wild")
		await secs(Haunt.WILD + 0.5)
		check(e.frenzy == 0 and h.touches.is_empty(), "for a while")
	clear(a)
	fresh()
	var e = dummy(a, from)
	h.picture()
	says(Phone.HOLD, [h.handles[e.get_instance_id()]] + at(from + Vector3(3, 0, 0)))
	await secs(1)
	e.hurt(40)
	await frames(3)
	check(h.touches.is_empty() and e.frenzy == 0, "hurt the zombie, and the strings are cut")
	fresh()
	says(Phone.HOLD, [h.handles[e.get_instance_id()]] + at(from + Vector3(3, 0, 0)))
	await secs(1)
	e.hurt(1000000)
	await secs(0.5)
	check(h.touches.is_empty(), "dead, the zombie hangs on nothing")
	says(Phone.HOLD, [77, 0, 0])
	await frames(3)
	check(h.touches.is_empty(), "and one that isn't there can't be held")

func on_a_rig() -> void:
	a.go_to_floor(3)
	a.timer = INF
	a.to_spawn = 5
	await frames(3)
	clear(a)
	fresh()
	var row: Array = a.map.keys().filter(func(k: Vector2i) -> bool: return range(5).all(func(i: int) -> bool: return a.map.get(k + Vector2i(i, 0), " ") == "." and Vector3i(k.x + i, 1, k.y) not in a.rig.rig.decks))
	var from: Vector3 = a.cell_center(row[0].x, row[0].y) + Vector3.UP * a.level.position.y
	stand_at(a, p, from + Vector3(4, 0, 0))
	says(Phone.LINE, at(from) + at(from + Vector3(8, 0, 0)))
	await secs(1.1)
	check(h.touches.size() == 1 and h.touches[0].what == "steam" and p.health == 100, "on a rig the steam hisses first")
	await secs(1.2)
	check(p.health < 100, "and then there's a wall of steam (%d)" % p.health)
	var was: int = p.health
	p.position.z += 1.5
	await secs(1)
	check(p.health == was, "step out of the steam")
	await secs(4)
	check(h.touches.is_empty() and get_node_count_in_group("enemies") == 0, "and the steam is over")

# --- In the middle of everything else ---

# Far out over the street nothing of the tower's can be anywhere near the player, so the crane takes hold of the player.
func on_the_crane() -> void:
	a.go_to_floor(7)
	a.timer = INF
	await secs(0.5)
	clear(a)
	a.to_spawn = 5
	a.crane.mood = "goes"
	a.crane.t = 9.7
	await until(func() -> bool: return a.crane.mood == "hangs", 3)
	var mid: Vector3 = a.crane.middle + a.level.position
	var c: Vector2i = a.map.keys().filter(func(k: Vector2i) -> bool: return range(9).all(func(i: int) -> bool: return a.map.get(k + Vector2i(i % 3 - 1, i / 3 - 1), " ") == "."))[0]
	mid = a.cell_center(c.x, c.y) + a.level.position
	check(str_to_var(h.floor_plan()).get("crane") == true, "the phone is told what kind of floor that is")
	for how: String in ["C", "waits", "aside", "shot", "dies"]:
		clear(a)
		fresh()
		p.fall.how = ""
		p.down = false
		stand_at(a, p, mid)
		p.rotation.y = 0
		says(Phone.LINE, at(mid + Vector3(0, 0, -2.0)) + at(mid))
		await secs(1.1)
		check(h.touches.size() == 1 and h.touches[0].what == "claw" and h.touches[0].hand.visible and h.touches[0].hand.limb.is_empty() and h.touches[0].hand.position.y > mid.y + 5 and p.health == 100, "%s: a claw hangs over you, and nothing comes out of the floor or over the edge" % how)
		if how == "aside":
			p.position = mid + Vector3(0, 0.05, 2.2)
		if how == "shot":
			aim(p, h.touches[0].hand.middle())
			h.struck(h.touches[0].hand, h.touches[0].hand.middle())
		await secs(1.3)
		if how in ["aside", "shot"]:
			check(p.health == 100 and not p.holds.has("leg"), "%s, and the claw gets nobody" % how)
		else:
			check(p.holds.has("leg") and p.position.y > mid.y + 0.8 and p.health in range(80, 95) and ("[C]" in h.prompt() or a.hud.learnt("tower claw") > 4), "%s: the claw has the player by the collar, off the ground (%.1f m, %d)" % [how, p.position.y - mid.y, p.health])
			if how == "C":
				Input.action_press("dodge")
				await frames(2)
				Input.action_release("dodge")
				check(not p.holds.has("leg"), "C tears you loose")
			elif how == "dies":
				p.god = false
				p.safe = -1
				p.last.lies_there()
				await frames(3)
				check(not p.holds.has("leg"), "and the claw lets go of the dead")
			await secs(2.0)
			check(not p.holds.has("leg") and p.dragged == Vector3.ZERO and (p.is_on_floor() or how == "dies"), "%s: and you're down again" % how)
		await secs(2.5)
		check(h.touches.is_empty() and left().is_empty(), "%s: and then the claw is gone" % how)
	p.last.stops()
	fresh()
	a.over = false
	stand_at(a, p, mid)
	var one = dummy(a, mid + Vector3(0, 0, -3))
	says(Phone.HOLD, [h.handle_of(one)] + at(mid + Vector3(2, 0, -3)))
	await secs(0.8)
	check(h.touches.any(func(t: Dictionary) -> bool: return t.what == "hold" and t.hand and t.hand.limb.is_empty()), "the strings hang from the crane, and not from an arm out of the street")
	says(Phone.DROP)
	clear(a)
	await secs(9)
	check(h.touches.is_empty(), "nothing is left of the tower's work")

func in_the_middle() -> void:
	# Everything at once, and then something happens
	for what: String in ["floor", "leaves", "over", "cleared", "kaboom"]:
		if a.over:
			a.over = false
		a.go_to_floor(2)
		a.timer = INF
		a.to_spawn = 5
		await frames(3)
		clear(a)
		fresh()
		var energies: Array = a.shell.lamps.map(func(l: Dictionary) -> float: return l.light.light_energy if l.mood == "on" else 0.0)
		var e = dummy(a, p.position + p.basis.z * -3)
		h.picture()
		for deed: String in ["lamp", "door", "rise", "roof"]:
			h.blood = Haunt.FULL
			h.try_out(deed)
		h.blood = Haunt.FULL
		h.pull(e, e.position + Vector3(2, 0, 0))
		await secs(0.8)
		var many: int = h.touches.size()
		match what:
			"floor":
				a.go_to_floor(3)
				a.timer = INF
				a.to_spawn = 2
			"leaves":
				Phone.us.held = false
				Phone.us.quiet = 99
				h.lapse = 99.0
			"over":
				p.god = false
				p.health = 1
				p.safe = -1
				p.hurt(50, p.position + Vector3.LEFT)
				p.last.stops()
				a.game_over()
			"kaboom":
				a.kaboom()
			"cleared":
				a.to_spawn = 0
				a.alive = 0
				clear(a)
				a.alive = 0
				a.floor_cleared()
		await secs(1.0)
		if what == "leaves":
			check(many >= 4 and h.touches.is_empty() and not h.here and left().is_empty(), "%s in the middle of %d things: nothing is left" % [what, many])
			await frames(20)
			var now: Array = a.shell.lamps.map(func(l: Dictionary) -> float: return l.light.light_energy if l.mood == "on" else 0.0)
			check(range(now.size()).all(func(i: int) -> bool: return absf(now[i] - energies[i]) < 0.3) and a.shell.lamps.all(func(l: Dictionary) -> bool: return not l.get("cut", false)), "all lamps burn as before")
			says(Phone.HELLO, [-1])
			await frames(5)
			check(h.here, "and another friend can be the tower")
		else:
			await secs(5)
			check(many >= 4, "%s in the middle of %d things" % [what, many])
		if what == "over":
			check(a.over and Phone.us.eaten == 1, "the tower knows that the tower killed the player")
			p.health = 100
		if what == "cleared":
			check(a.next != null and get_node_count_in_group("enemies") == 0, "nobody climbs out of a floor that is done")
			check(not h.ask("lamp", p.position, p.position, Vector2i.ZERO), "and on the stairs you have your peace")
	# In the iron coffin
	a.go_to_floor(2)
	a.timer = INF
	await frames(3)
	clear(a)
	fresh()
	h.throw_out()
	check(Phone.us == null and not h.here, "the player throws the tower out")
	await frames(3)
	Phone.us = null
