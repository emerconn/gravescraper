extends Node
# Plays the real app like a player with a mouse and a keyboard, for test/friends.mjs, which builds a copy of the game with this script inside. One app hosts and
# the other apps join, all with a click on the button in the grave: the crash of 0.2.0 was in what came right after that click, and only in a release app.
#   Gravescraper -- --friends=host [--guests=3] [--hunters=2] [--fewer=file] [--reach=1.2.3.4]     presses PLAY WITH FRIENDS and prints the code, walks, and sees the
#                                                        enemies of so many guests die. `reach`: an address the guests come in by. With --far=1 no address in
#                                                        the code is right, so the guests can only come through the meeting point
#   Gravescraper -- --friends=guest --code=grave-...     presses JOIN WITH A COPIED CODE, sees the host move, and shoots an enemy until the enemy is dead.
#                                                        With --looks=1 the guest doesn't shoot: one picture a second is too little for aiming
# Each line of the script begins with FRIENDS, and FINE means that all went well.

const Net := preload("res://game/net.gd")
const PREY := "runner" # no runner comes in the first seconds of floor 1, so a runner is the enemy that the guest has made

var who := ""
var way := "" # the host walks in a square, from when the guests may come until the last guest has gone,
var next := 0 # and turns then

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	who = option("friends")
	if who:
		play()

func _process(_delta: float) -> void:
	if way and Time.get_ticks_msec() > next:
		next = Time.get_ticks_msec() + 900
		Input.action_release(way)
		way = {forward = "right", right = "back", back = "left", left = "forward"}[way]
		Input.action_press(way)

func option(key: String) -> String:
	for said in OS.get_cmdline_user_args():
		if said.begins_with("--%s=" % key):
			return said.get_slice("=", 1)
	return ""

func say(what: String) -> void:
	print("FRIENDS %.1f %s: %s" % [Time.get_ticks_msec() / 1000.0, who, what])

func play() -> void:
	var wrong: String = await hosts() if who == "host" else await joins()
	if not wrong:
		wrong = reports()
	say(wrong if wrong else "FINE")
	if who == "host" and not wrong: # the host goes last
		await sees(func(a) -> bool: return a.coop.mates.is_empty(), 90)
	say("GOES")
	if wrong:
		get_tree().quit(1)
	else:
		game().quit()

# The report for the maker of the game (report.gd), on every system: the report gets written, and has neither the code nor a name inside.
func reports() -> String:
	if not ResourceLoader.exists("res://game/report.gd"): # an older game
		return ""
	var report: GDScript = load("res://game/report.gd")
	report.folder = OS.get_user_data_dir().path_join("friends %d" % OS.get_process_id()) # four games on one computer may save in the same second
	DirAccess.make_dir_absolute(report.folder)
	report.logs = "user://logs"
	var file: String = report.make(game())
	var zip := ZIPReader.new()
	if not file or zip.open(file) != OK:
		return "no report could be saved"
	var size := FileAccess.get_size(file)
	var many := zip.get_files().size()
	var addresses := Array(IP.get_local_addresses()).filter(func(a: String) -> bool: return a not in ["127.0.0.1", "0:0:0:0:0:0:0:1", "::1"]) + [Net.Host.Door.outside.get_slice(":", 0)]
	for one in zip.get_files():
		var text := zip.read_file(one).get_string_from_utf8()
		for secret: String in [game().coop.net.invites(), game().coop.net.code] + report.names():
			if secret and RegEx.create_from_string("(?i)(?<![a-z0-9])\\Q%s\\E(?![a-z0-9])" % secret).search(text) and not (one.begins_with("diary/") and secret in report.names()): # GitHub's user is called runner, like an enemy
				return "a secret stands in %s of the report" % one
		for address: String in addresses:
			if address and address in text:
				return "an address stands in %s of the report" % one
	zip.close()
	DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(report.folder)
	say("saved a report with %d files, %d bytes" % [many, size])
	return ""

# The game of now: joining builds another one.
func game() -> Node3D:
	return get_tree().current_scene as Node3D

# Whether something comes true in time.
func sees(what: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + secs * 1000
	while Time.get_ticks_msec() < end:
		if is_instance_valid(game()) and game().is_node_ready() and game().loaded and what.call(game()):
			return true
		await get_tree().process_frame
	return false

func hosts() -> String:
	if not await sees(func(_a) -> bool: return true, 240):
		return "the game never got ready"
	if option("reach"):
		game().hud.console.run("address " + option("reach"))
	if not await press("PLAY WITH FRIENDS"):
		return "no button to host with"
	if not await sees(func(a) -> bool: return a.coop and a.coop.net.is_in() and not Net.Host.us.asks, 30):
		return "hosting never began"
	if option("far"): # no address in the code leads here, so the guests have to come through the meeting point
		if not await sees(func(_a) -> bool: return Net.Host.us.desk and Net.Host.us.desk.post.is_open(), 20):
			return "the meeting point doesn't answer"
		say("CODE grave-" + Net.writes("192.0.2.1:9", "", Net.Host.us.secret))
	else:
		say("CODE " + game().coop.net.invites())
	if not await gathers(guests):
		return "no climb began out of the lobby"
	enters()
	way = "forward"
	var hunters := func() -> int: return mini(int(option("hunters")), guests()) if option("hunters") else guests()
	var came := {many = 0, here = []} # a guest who comes late may get the number of a guest who has gone
	var prey := {} # the enemies that the guests have made, and whether each is dead
	var well := await sees(func(a) -> bool:
		for id in a.coop.mates:
			if id not in came.here:
				came.many += 1
				say("guest number %d came, as player %d" % [came.many, id + 1])
		came.here = a.coop.mates.keys()
		for e in a.coop.roll.values():
			if e.kind == PREY and e.tag not in prey:
				prey[e.tag] = false
				say("sees the enemy %d" % e.tag)
		for tag: Variant in prey:
			if not prey[tag] and not a.coop.roll.has(tag):
				prey[tag] = true
				say("sees the enemy %d die" % tag)
		return came.many >= guests() and prey.values().count(true) >= hunters.call(), 400)
	return "" if well else "%d of %d guests came, and %d of %d enemies of the guests died" % [came.many, guests(), prey.values().count(true), prey.size()]

# How many guests the host waits for. When a guest has given up, test/friends.mjs writes a smaller number into the file `fewer`, and the others play on.
func guests() -> int:
	if option("fewer") and FileAccess.file_exists(option("fewer")):
		return int(FileAccess.get_file_as_string(option("fewer")))
	return maxi(int(option("guests")), 1)

func joins() -> String:
	if not await sees(func(_a) -> bool: return true, 240):
		return "the game never got ready"
	for turn in 2: # a host without a graphics chip stands still for seconds while others come in, and a player whose knocks nobody answers presses JOIN once more
		var alone := game().get_instance_id()
		say("presses JOIN" if turn == 0 else "presses JOIN once more")
		if not await press("JOIN WITH A COPIED CODE", option("code")):
			return "no button to join with"
		var tries := {line = null, how = ""} # the line to the host, and how far the search came: after a refusal the game forgets both
		var there := await sees(func(a) -> bool:
			if a.get_instance_id() == alone:
				return false
			if a.coop:
				tries.line = a.coop.net
				tries.how = search(a.coop.net.get("seeker"), tries.how)
				return a.coop.net.is_in() and not a.coop.waiting and a.coop.mates.size() > 0
			return tries.line != null, 240) # the player goes on alone
		if there and game().coop:
			break
		var why := "not in the room: %s%s" % [tries.line.refused if tries.line and tries.line.refused else "no answer", tries.how]
		if turn == 1:
			return why
		say(why)
	say("is in the room" + (", over a relay" if game().coop.net.has_relay() else ", through the routers" if game().coop.net.found else ""))
	if Net.Host.Meet.Way.only and not game().coop.net.has_relay():
		return "didn't come in over the relay"
	if not await gathers(func() -> int: return 1):
		return "no climb began out of the lobby"
	enters()
	var found := {host = null} # on a slow computer the host is silent for seconds now and then, and meanwhile another player leads
	await sees(func(a) -> bool:
		found.host = a.coop.mates.get(a.coop.net.runs_room()) if a.coop else null
		return found.host != null, 60)
	var host: Node3D = found.host
	if not host:
		return "the host isn't there"
	var from := host.position
	if not await sees(func(_a) -> bool: return is_instance_valid(host) and host.position.distance_to(from) > 1.0, 60):
		return "the host never moved"
	say("saw the host move")
	if not option("looks"):
		var wrong := await hunts()
		if wrong:
			return wrong
	var end := Time.get_ticks_msec() + 5000
	await sees(func(_a) -> bool: return Time.get_ticks_msec() > end, 10)
	return "" if game().coop and game().coop.net.is_in() and game().coop.mates.size() > 0 else "the line broke"

# How far a friend's search has come, without any address: strangers can read what GitHub prints.
func search(seeker: Variant, before: String) -> String:
	if not seeker:
		return before
	return " (the meeting point %s, the host %s, %d places to knock at, knocks from %d places, routers here and there strict: %s, %s)" % [
		"is there" if seeker.post.is_open() else "failed" if seeker.post.failed else "is being rung", "wrote back" if seeker.answered else "never wrote back",
		seeker.way.there.size(), seeker.way.heard.size(), seeker.way.strict, seeker.way.there_strict]

# Makes an enemy, and shoots until the enemy is dead.
func hunts() -> String:
	if not await sees(func(a) -> bool: return a.wave > 0, 60): # as in a real game: the fight has begun
		return "no enemies came"
	game().hud.console.run("give smg 2") # hits also when a computer without a graphics chip only draws three pictures a second
	game().hud.console.run("spawn " + PREY)
	var prey: Node3D = null
	for e in game().coop.roll.values():
		prey = e if e.kind == PREY else prey
	if not prey:
		return "no enemy to shoot at"
	await sees(func(_a) -> bool: return false, 2) # some enemies died after half a second, and a host whose computer stood still just then never saw the enemy
	var shot := await sees(func(a) -> bool:
		if not is_instance_valid(prey) or prey.health <= 0:
			return true
		aims(a.player, prey.position + Vector3.UP * (0.3 if prey.crawling else 1.1))
		Input.action_press("shoot")
		return false, 90)
	Input.action_release("shoot")
	if not shot:
		return "the enemy never died"
	say("shot the enemy")
	return ""

# Everybody lies in the cemetery (lobby.gd), and a click beside all buttons rings the bell. When all bells ring, everybody climbs.
func gathers(friends: Callable) -> bool:
	if not game().hud.grave or "lobby" not in game().hud.grave: # an older game
		return true
	var lobby := func(a) -> Node3D: return a.hud.grave.lobby if a.hud.grave else null
	if not await sees(func(a) -> bool: return lobby.call(a) != null and lobby.call(a).is_open() and lobby.call(a).friends().size() >= friends.call() or climbs(a), 390):
		return false
	say("lies in the cemetery with %d friends" % lobby.call(game()).friends().size() if lobby.call(game()) else "comes when the climb has begun")
	var next_click := [0]
	return await sees(func(a) -> bool:
		var there: Node3D = lobby.call(a)
		var waits: bool = there != null and there.is_open()
		if not a.playing and Time.get_ticks_msec() > next_click[0] and (not waits or not there.is_ready and there.due < 0):
			next_click[0] = Time.get_ticks_msec() + 4000
			var size: Vector2 = a.get_viewport().get_visible_rect().size
			click(size * Vector2(0.5, 0.06))
		return a.playing, 390)

func climbs(a: Node3D) -> bool:
	return a.wave > 0 or a.coop.mates.values().any(func(m: Node3D) -> bool: return not m.away)

# Out of the grave, without the mouse: on one computer only one of the apps can have the mouse.
func enters() -> void:
	game().need_mouse = false
	game().hud.console.run("god")
	game().hud.console.run("ammo")

func aims(p: Node3D, at: Vector3) -> void:
	var to: Vector3 = at - p.camera.global_position
	p.rotation.y = atan2(-to.x, -to.z) - p.drift.y
	p.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length()) - p.drift.x

# A click on a button in the grave. The code comes out of the clipboard, or without a screen, where there's no clipboard, from here.
func press(text: String, code := "") -> bool:
	var g = game().hud.grave
	if not await sees(func(_a) -> bool: return g.is_written() and g.landed and g.spots.any(func(s: Dictionary) -> bool: return s.has("use") and s.name.text == text), 30):
		return false
	var spot: Dictionary = g.spots.filter(func(s: Dictionary) -> bool: return s.has("use") and s.name.text == text)[0]
	if code and DisplayServer.get_name() == "headless":
		spot.use = func() -> void:
			Net.join(Net.reads(code))
			game().start_over()
	elif code:
		DisplayServer.clipboard_set(code)
	if not await sees(func(_a) -> bool: # the player's head follows the mouse, so the button moves a little
		var e := InputEventMouseMotion.new()
		e.position = g.eye.unproject_position(spot.name.global_position)
		e.global_position = e.position
		get_tree().root.push_input(e, true)
		return is_same(g.over, spot), 20):
		return false
	click(g.eye.unproject_position(spot.name.global_position))
	return true

func click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		get_tree().root.push_input(e, true)
