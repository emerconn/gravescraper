extends "res://test/test_fps.gd"
# Several people play together: each in a process of their own, in real time, with a room between them that works like the one
# on Cloudflare (web/worker.js) but is slow. The first one also is the room. Each writes down what they see, and the first one compares.
# test/coop.sh starts them: ./test.sh, or SUITES=fight ./test.sh for one part

const LATE := 0.07 # seconds a message needs to the room and on
const Coop := preload("res://game/coop.gd")

var port := 0
var who := 0
var many := 0
var part := ""
var notes := "" # the folder where they tell each other how far they are
var server: TCPServer
var lines: Array = [] # [socket, number, since, what's on its way to them: [when, text or bytes]]
var now := 0.0
var since := 0
var a: Node3D

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	port = int(args[0])
	who = int(args[1])
	many = int(args[2])
	part = args[3]
	notes = args[4]
	if who == 0:
		server = TCPServer.new()
		server.listen(port)
		check_pure()
	seed(hash([part, who]))
	Coop.Net.join("testroom", "ws://127.0.0.1:%d/" % port)
	await call(part)
	if a:
		a.free()
	Coop.Net.leave()
	await finish()

func check(ok: bool, what: String) -> void:
	super.check(ok, "%s: %s" % [["ONE", "TWO", "THREE", "FOUR"][who], what])

# --- The room ---

func _process(delta: float) -> bool:
	if server:
		now += delta
		while server.is_connection_available():
			var ws := WebSocketPeer.new()
			ws.inbound_buffer_size = 1 << 20
			ws.outbound_buffer_size = 1 << 20
			ws.accept_stream(server.take_connection())
			lines.append([ws, -1, 0, []])
		for l: Array in lines.duplicate():
			var ws: WebSocketPeer = l[0]
			ws.poll()
			if ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
				lines.erase(l)
				if l[1] >= 0:
					say({left = l[1]}, l)
				continue
			if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
				continue
			if l[1] < 0:
				l[1] = range(4).filter(func(n: int) -> bool: return lines.all(func(o: Array) -> bool: return o[1] != n))[0]
				since += 1
				l[2] = since
				say({came = {id = l[1], since = since}}, l)
				l[3].append([now + LATE, JSON.stringify({you = l[1], here = lines.filter(func(o: Array) -> bool: return o[1] >= 0).map(func(o: Array) -> Dictionary: return {id = o[1], since = o[2]})})])
			while ws.get_available_packet_count():
				var b := ws.get_packet()
				b[0] = l[1]
				say(b, l)
			while l[3] and l[3][0][0] <= now:
				var out: Variant = l[3].pop_front()[1]
				if out is String:
					ws.send_text(out)
				else:
					ws.send(out)
	return false

func say(what: Variant, but: Array) -> void:
	for l: Array in lines:
		if l != but and l[1] >= 0:
			l[3].append([now + LATE, JSON.stringify(what) if what is Dictionary else what])

# --- What needs nobody else ---

func check_pure() -> void:
	var worst := 0.0
	var b := PackedByteArray()
	b.resize(6)
	for i in 5000:
		var q := Quaternion(randfn(0, 1), randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()
		Coop.Mate.put_turn(b, 0, q)
		worst = maxf(worst, q.angle_to(Coop.Mate.turn_of(b, 0)))
	check(worst < 0.002, "a turn comes out as it went in (%.4f off at most)" % worst)
	check(Coop.Net.is_code(Coop.Net.new_code()) and not Coop.Net.is_code("abc'); alert(1") and not Coop.Net.is_code("ABCDEFGHI"), "only a proper code gets you into a room")
	check(not Coop.is_state({}) and not Coop.is_way({plan = "yard"}) and Coop.is_way({}), "nonsense is thrown away")

# --- The game ---

# What this one sees, for the first one to compare.
func note(at: String) -> void:
	var c = a.coop
	var f := FileAccess.open(notes + "/%d.%s" % [who, at], FileAccess.WRITE)
	var tags: Array = c.roll.keys()
	tags.sort()
	f.store_string(var_to_str({wave = a.wave, tower = a.tower_seed, tags = tags, health = tags.map(func(t: int) -> int: return c.roll[t].health), whose = tags.map(func(t: int) -> int: return c.roll[t].whose),
		picked = a.Floors.picked, next = a.next != null, mates = c.mates.size(), left = a.to_spawn, over = a.over}))
	f.close()

func noted(by: int, at: String) -> Dictionary:
	var path := notes + "/%d.%s" % [by, at]
	for i in 60 * 20:
		if FileAccess.file_exists(path):
			await wait(0.1)
			return str_to_var(FileAccess.get_file_as_string(path))
		await process_frame
	return {}

func wait(secs: float) -> void:
	await create_timer(secs).timeout

func until(what: Callable, most: float) -> bool:
	var from := Time.get_ticks_msec()
	while not what.call():
		if Time.get_ticks_msec() - from > most * 1000:
			return false
		await physics_frame
	return true

# Everybody has got this far.
func all_at(at: String, but := -1) -> void:
	FileAccess.open(notes + "/%d.at.%s" % [who, at], FileAccess.WRITE).close()
	check(await until(func() -> bool: return range(many).all(func(i: int) -> bool: return i == but or FileAccess.file_exists(notes + "/%d.at.%s" % [i, at])), 40), "all get to \"%s\"" % at)

# Do all of them see the same? Nobody does anything for a moment, so nothing is on its way.
func same(at: String, but := -1) -> void:
	await all_at(at, but)
	if who == but:
		return
	a.coop.think = INF # nobody hands a zombie over now
	a.timer = maxf(a.timer, 0) + 2
	await wait(0.4)
	for k in 3: # somebody may just be falling off the roof
		await wait(0.5)
		note("%s %d" % [at, k])
	for i in many:
		if i == who or i == but:
			continue
		var best := []
		for k in 3:
			var mine: Dictionary = await noted(who, "%s %d" % [at, k])
			var theirs: Dictionary = await noted(i, "%s %d" % [at, k])
			var off := mine.keys().filter(func(key: String) -> bool: return key != "mates" and mine[key] != theirs.get(key))
			if k == 0 or off.size() < best[0].size():
				best = [off, mine, theirs]
		check(best[0].is_empty(), "%s: sees the same as %s, %d zombies%s" % [at, ["ONE", "TWO", "THREE", "FOUR"][i], best[1].tags.size(), "".join(best[0].map(func(key: String) -> String: return "\n     %s: %s and %s" % [key, best[1][key], best[2].get(key)]))])
	await wait(0.3)
	a.coop.think = 0.5

func enter_room(bare := true) -> void:
	a = await new_game(bare)
	current_scene = a
	check(await until(func() -> bool: return a.coop.mates.size() >= 1 and a.wave > 0 and not a.coop.waiting, 25), "is in the room, sees others, and the game has begun")

func climb() -> void:
	await wait(who * 0.7)
	await enter_room(false)
	var p = a.player
	var jumps := 0
	var places := {}
	for i in 60 * 100:
		await physics_frame
		p.health = maxi(p.health, 30) # it's not about that
		if a.over or a.wave > 2:
			break
		play(a, i)
		for tag: int in a.coop.roll:
			var e = a.coop.roll[tag]
			jumps += int(places.has(tag) and e.position.distance_to(places[tag]) > 1.0 and e.health > 0 and e.rising <= 0)
			places[tag] = e.position
	let_go()
	check(a.wave == 3, "they clear and climb two floors together (floor %d, %d alive, %d to come, score %d)" % [a.wave, a.alive, a.to_spawn, a.score])
	check(jumps < 6, "zombies don't jump about (%d)" % jumps)
	check(absf(p.position.y - 2 * a.FLOOR_H) < 0.3, "everybody is upstairs (%.1f m)" % p.position.y)
	await same("the third floor")

func let_go() -> void:
	for key: String in ["shoot", "forward"]:
		Input.action_release(key)

# Everything at once, by everybody: shots, blasts, throws, ice, blades, lost legs.
func havoc(secs: float) -> void:
	var p = a.player
	var until_then := Time.get_ticks_msec() + secs * 1000
	while Time.get_ticks_msec() < until_then:
		await wait(randf_range(0.02, 0.12))
		p.health = 100
		var all: Array = get_nodes_in_group("enemies")
		if not all:
			continue
		var e = all.pick_random()
		match randi() % 9:
			0, 1, 2: e.hurt(randi_range(5, 30))
			3: e.launch((e.position - p.position).normalized(), 9)
			4: e.chill(0.6, 3, 60)
			5: a.blast(e.position + Vector3.UP, 2.5, 25)
			6:
				if e.rising <= 0 and not e.parts and e.pieces.size() > 9:
					var leg: int = [7, 9, 8, 10].pick_random()
					e.sever(leg, Vector3.UP * 3)
					e.lose(leg)
			7: e.stagger(Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), 6)
			8: p.position = Vector3(randf_range(6, 30), p.position.y, randf_range(6, 26))

func fight() -> void:
	if who == 0:
		await wait(2.5) # so that TWO was here first, and leads
	else:
		await wait(who * 0.5)
	await enter_room()
	a.to_spawn = 40 if a.coop.leads() else a.to_spawn
	if a.coop.leads():
		a.coop.net.tell("wave", [a.wave, 40])
	check(a.coop.leads() == (who == 1), "whoever was here first leads")
	var alive := func() -> void:
		while a and a.coop and not a.next:
			if a.coop.leads() and a.timer < 1:
				a.timer = minf(a.timer, 0.25)
			await wait(0.1)
	alive.call()
	await wait(4)
	for k in 3:
		await havoc(4)
		await same("fight %d" % (k + 1))
	if who == 1: # who leads (and is number 0) just goes away, in the middle of it
		a.free()
		a = null
		Coop.Net.leave()
		FileAccess.open(notes + "/1.gone", FileAccess.WRITE).close()
		await wait(12)
		return
	await until(func() -> bool: return FileAccess.file_exists(notes + "/1.gone"), 20)
	await wait(1)
	check(a.coop.net.here.size() == many - 1 and a.coop.leads() == (who == 2), "the next one leads")
	check(a.coop.roll.values().all(func(e) -> bool: return e.whose != 0), "nobody hunts someone who's gone")
	await havoc(3)
	await same("without them", 1)
	for i in 400: # and it can still be finished
		if a.next:
			break
		a.to_spawn = 0
		for e in get_nodes_in_group("enemies"):
			if randf() < 0.3:
				e.hurt(500)
		await wait(0.05)
	check(a.next != null, "and the floor still ends")
	await same("cleared", 1)

func join() -> void:
	if who == 0:
		await enter_alone()
	else:
		await wait(9)
		await enter_room(false)
	check(a.wave == 4 and a.tower_seed == 77, "whoever comes later is on the same floor of the same tower (%d of %d)" % [a.wave, a.tower_seed])
	await same("someone came")
	check(a.cash >= 400 or who == 0, "with some money to catch up (%d)" % a.cash)
	await havoc(3)
	await same("after a fight")
	if who == 1: # the line breaks
		a.coop.net.socket.close()
		await until(func() -> bool: return a.coop.net.lost >= 0, 5)
		check(true, "the line broke")
		await wait(0.1)
		check(paused, "and nothing moves until it's back")
		check(await until(func() -> bool: return a.coop.net.lost < 0 and not a.coop.waiting and not paused, 5), "it comes back by itself")
	else:
		await havoc(2)
	await same("the line broke and is back")
	await havoc(2)
	await same("and on")

# Plays on their own up to the fourth floor, with some of a fight behind them, and a floor that was chosen.
func enter_alone() -> void:
	a = load("res://game/arena.tscn").instantiate()
	a.need_mouse = false
	a.tower_seed = 77
	a.Gore.at_once = true
	root.add_child(a)
	current_scene = a
	await frames(3)
	await until(func() -> bool: return a.coop.leads(), 10)
	a.Floors.picked[4] = {plan = a.Floors.NAMES.keys()[2], twist = "crowd"}
	a.go_to_floor(4)
	a.score = 1000
	a.timer = 0
	await wait(3)
	await havoc(2.5)
	var crate: Variant = a.map.find_key("c")
	if crate:
		a.smash(crate, Vector3.UP)
	check(await until(func() -> bool: return a.coop.mates.size() == 1, 25), "somebody comes")

func down() -> void:
	await wait(who * 0.7)
	await enter_room()
	var p = a.player
	var c = a.coop
	a.timer = INF
	p.position = Vector3(12 + who * 8, 0, 14)
	await wait(0.5)
	if who == 0:
		p.hurt(500, p.position + Vector3.FORWARD)
		check(p.down and not a.over, "without health you're down, and it isn't over")
		await wait(4)
		check(p.fall.armed() and p.camera.global_position.y < 0.6, "you lie on your back, with your gun up (%.2f m)" % p.camera.global_position.y)
		p.hurt(50, p.position)
		await wait(1)
		check(p.down and c.helped == 0, "nobody helps you from far away")
	else:
		check(await until(func() -> bool: return c.mates.has(0) and c.mates[0].down, 5), "you see that they're down")
		await wait(4)
		check(c.mates[0].parts[-1].global_position.y < 0.7, "lying on the floor (%.2f m)" % c.mates[0].parts[-1].global_position.y)
	await all_at("lying")
	if who == 1:
		p.position = c.mates[0].global_position + Vector3(1.2, 0, 0)
	check(await until(func() -> bool: return c.helped > 0.5 if who == 0 else c.helping > 0.5, 5), "somebody helps")
	check(await until(func() -> bool: return not p.down if who == 0 else not c.mates[0].down, 5), "and they get up")
	check(p.health > 0, "with some health (%d)" % p.health)
	await wait(4)
	check(absf(p.camera.global_position.y - 1.6) < 0.15, "and stand (%.2f m)" % p.camera.global_position.y)
	await all_at("up again")
	# All of them
	var tower: int = a.tower_seed
	p.safe = 0
	p.hurt(500, p.position + Vector3.FORWARD)
	check(await until(func() -> bool: return a.over, 6), "it's over when everybody is down")
	await all_at("over")
	if who == 1:
		a.over_time = 2
		c.net.tell("want_again")
	var old := a.get_instance_id()
	check(await until(func() -> bool: return current_scene and current_scene.get_instance_id() != old, 8), "they start again")
	a = current_scene
	a.need_mouse = false
	check(await until(func() -> bool: return a.wave == 1 and a.coop.mates.size() == 1 and not a.over, 10), "together, on the first floor")
	check(a.tower_seed != tower and a.player.health == 100, "of another tower (%d)" % a.tower_seed)
	await wait(4)
	await havoc(3)
	await same("the next game")
