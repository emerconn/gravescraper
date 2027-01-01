extends "res://test/test_fps.gd"
# Everything at once, until something breaks. A bot does whatever comes into the bot's head while the console sets off all there is, and
# after each minute the bot has to be able to finish the floor, walk, look, shoot and climb on, with nothing left over from anything.
#   -- chaos         two games of a minute, for scripts/test.sh
#   -- chaos 7 5     seed 7, five minutes. After changing code that a lot of other code touches, run a few dozen such games, on GitHub
#   -- pairs 7 1 bench dies   a single pair, with seed 7
#   -- pairs 0 4     everything in holds.gd in the middle of everything else, the first of four parts. That takes hours
#   -- seams         what this test has found so far, each fault alone. Every fault ended a run for good, or broke the code
# Without a debugger Godot says nothing when code calls a function of what's already freed, Godot just crashes ("handle_crash", exit
# 134, with the lines Godot was in). 

const SEEDS := [2, 17] # a run that begins in the cemetery, and one that begins under the helicopter
const SEAMS := ["left_alive", "nobody_left", "raised_falling", "chant_cut_short", "ritual", "one_knee", "cut_soldier", "soldier_below", "summoner_below", "not_coming_down", "taps_at_the_bench", "last_lamp_falls", "starts_anew"]
const HELD := ["forward", "back", "left", "right", "sprint", "shoot", "aim", "lean_left", "lean_right"]
const TAPS := ["dodge", "melee", "jump", "reload", "use", "slot1", "slot2", "kit1", "kit2", "gadget"]
const Trials := preload("res://game/trials.gd")
const Settings := preload("res://game/settings.gd")
const FINE := ["axe", "graft", "graft_right", "club", "staff", "doll", "haul", "throat", "handless"] # what may still have your hand afterwards

var a: Node3D
var p
var r := RandomNumberGenerator.new() # the bot's. The game has the global one, which starts from the same number
var past: Array[String] = [] # what happened lately
var wrongs := {} # what: how often
var clock := 0 # steps
var minute := 0
var who := 0 # the seed
var keys := {} # which are down, and until when
var next_order := 0
var intent := ""
var until := 0
var slowest := 0.0
var last_usec := 0
var deaths := 0
var climbed := 0
var cleared := 0
var volts := {} # who's in the current of a generator, and since when

func _initialize() -> void:
	var args := Array(OS.get_cmdline_user_args())
	Trials.file = "user://trials_of_chaos.cfg"
	Settings.path = "user://settings_of_chaos.cfg" # other suites read the player's settings at the same time
	process_frame.connect(streaks)
	match args[0]:
		"chaos":
			for which: int in SEEDS if args.size() < 3 else [int(args[1])]:
				await chaos(which, 1 if args.size() < 3 else int(args[2]))
		"pairs": await pairs(int(args[1]), int(args[2]), args.slice(3))
		"seams":
			for what: String in SEAMS:
				await call(what)
				await steps(3)
		_: await call(args[0]) # one function of SEAMS
	await finish()

func wrong(what: String, more := "") -> void:
	wrongs[what] = wrongs.get(what, 0) + 1
	print("WRONG %s | %s | seed %d, minute %d, step %d, floor %d %s | %s" % [what, more, who, minute, clock, a.wave if is_instance_valid(a) else -1, state() if is_instance_valid(a) else "", " > ".join(past.slice(-14))])

func note(what: String) -> void:
	past.append("%d:%s" % [clock, what])
	print("@%d %s" % [clock, what])
	if past.size() > 40:
		past.pop_front()

func dying() -> bool:
	return p.last.how != "" or p.down

func state() -> String:
	var kinds := {}
	for e in get_nodes_in_group("enemies"):
		kinds[e.kind] = kinds.get(e.kind, 0) + 1
	return "[%s alive %d %s, to come %d, next %s, over %s, holds %s, fall %s, edge %s, flight %s, reach %s, leech %s, stab %s, suit %s, graft %s, kit %s, hp %d, at %s, mood %s, crane %s, goal %s, lean %.1f, bowing %d]" % [("dying: %s, fell %d times" % [p.last.how, p.last.fallen] if dying() or p.last.fallen else "") + (" dark" if a.is_dark() else ""), a.alive, kinds, a.to_spawn, a.next != null, a.over, p.holds.now(), p.fall.how, p.edge.how, p.flight.how, p.reach.how, p.leech != null, p.stab.how, p.suit != null, p.graft.how, p.kit.how, p.health, (p.position - a.level.position).snapped(Vector3.ONE * 0.1), a.rush.mood, a.crane.mood if a.crane else "", [a.goal.kind, a.goal.done] if a.goal else "", a.lean.far, get_node_count_in_group("bowing")]

func step() -> void:
	await physics_frame
	clock += 1
	var now := Time.get_ticks_usec()
	var ms := (now - last_usec) / 1000.0
	last_usec = now
	if ms > 1500 and clock > 100:
		print("SLOW %d ms at step %d | %s" % [ms, clock, " > ".join(past.slice(-3))])
	slowest = maxf(slowest, ms)
	census()
	if is_instance_valid(a):
		let_go_of()
		if clock % 60 == 0:
			adds_up()

# What has to be true at any time. For one call the next floor takes the place of this floor (`up_there` in arena.gd), and afterwards everything has to be back.
var odd_before := []
func adds_up() -> void:
	var odd := []
	for what: String in ["cash", "alive", "to_spawn"]:
		if a.get(what) < 0:
			odd.append("%s is below nothing" % what)
	if a.quiet or a.apart:
		odd.append("the game keeps quiet about what happens")
	if is_instance_valid(a.level) and not a.collapse:
		if a.holes.root != a.level:
			odd.append("the holes belong to another floor")
		if a.shell != a.level.get_node_or_null("shell"):
			odd.append("the ceiling belongs to another floor")
		if a.upper and a.upper.get("level") == a.level:
			odd.append("this floor is taken for the next floor")
	for what: String in odd:
		if what in odd_before: # for longer than a moment
			wrong(what)
	odd_before = odd

# No enemy may stand in the current for good, or that floor never ends.
func let_go_of() -> void:
	var now := {}
	for e in get_nodes_in_group("enemies"):
		if e.volts != null:
			var id: int = e.get_instance_id()
			now[id] = volts.get(id, clock)
			if clock - now[id] == 60 * 14:
				wrong("the current never lets go of an enemy", "%s %d, %s" % [e.kind, e.tag, [e.volts.t, e.volts.long, e.volts.mine, e.volts.over, e.volts.ends]])
	volts = now
	if clock % 60 == 0 and a.shock.visible and a.shock.arcs <= 0 and a.shock.fields.is_empty() and not a.shock.held.values().any(func(h) -> bool: return is_instance_valid(h.who)):
		wrong("the current goes on with no enemy to hold", str(a.shock.held.size()))

# Every enemy that is alive has to be somewhere: as soon as an enemy is gone and still counts, which enemy and what happened to the enemy.
var seen := {} # number: what the enemy was doing a step ago
var off := 0 # how many more count than there are
var off_for := 0
var pretends := false # in `pairs` most of the enemies that count aren't there, so that no floor ends
var gone: Array[String] = [] # the last enemies that went

func census() -> void:
	if not is_instance_valid(a) or not is_instance_valid(p) or a.over or a.collapse or p.last.how: # there no enemy counts, or the enemies are counted later
		seen.clear()
		off_for = 0
		off = 0
		return
	var now := {}
	for e in get_nodes_in_group("enemies"):
		now[e.get_instance_id()] = e
	for id: int in seen:
		if id not in now:
			var e = instance_from_id(id)
			gone.append("%d: %s%s" % [clock, seen[id], "" if not e else ", still there, hp %d queued %s doomed %s parts %d goes_down %s at %s" % [e.health, e.is_queued_for_deletion(), e.get("doomed"), e.parts.size(), e.get("goes_down"), (e.position - a.level.position).snapped(Vector3.ONE * 0.1)]])
			if gone.size() > 12:
				gone.pop_front()
	seen.clear()
	for id: int in now:
		var e = now[id]
		seen[id] = "%s %d hp %d at %s rising %.1f parts %d frozen %.1f held %.1f clutch %s upset %s dying %.1f stake %s lurks %s crawls %s" % [e.kind, e.tag, e.health, (e.position - a.level.position).snapped(Vector3.ONE * 0.1), e.rising, e.parts.size(), e.frozen, e.held, e.clutch != null, e.upset.get_script().resource_path.get_file() + ":" + str(e.upset.get("mood")) if e.upset else "", e.dying, e.stake != null, e.get("lurks"), e.crawling]
	var much: int = a.alive - now.size()
	off_for = off_for + 1 if much != off else 0
	if off_for > 90:
		if pretends and absi(much - off) > 9: # the fifty of `bare_game` have come or gone
			pass
		elif much > off and much > 0:
			wrong("an enemy counts and isn't there", "%d of %d | %s" % [now.size(), a.alive, "  ##  ".join(gone)])
		elif much < off and much < 0:
			wrong("an enemy is there and doesn't count", "%d of %d | %s | %s" % [now.size(), a.alive, "  ##  ".join(gone), seen.values().slice(-5)])
		off = much
		off_for = 0

# After a jump to another place no enemy is shown on the way there (notes/glide.md).
func streaks() -> void:
	if not is_instance_valid(a) or not a.is_inside_tree():
		return
	for e: Node3D in get_nodes_in_group("enemies") + a.debt.climbing.filter(func(c: Dictionary) -> bool: return is_instance_valid(c.body) and c.state != "falls").map(func(c: Dictionary) -> Node3D: return c.body):
		var off: float = e.get_global_transform_interpolated().origin.distance_to(e.global_position)
		if off > 1.2 and e.is_visible_in_tree():
			wrong("an enemy is shown far from where the enemy is", "%s, %.1f m, rising %.1f, parts %d, steps %s" % [e.kind, off, e.rising, e.parts.size(), e.is_physics_processing()])

func steps(n: int) -> void:
	for i in n:
		await step()

func separate_game() -> void:
	Trials.now = -1
	load("res://game/rot.gd").chance = 1.0
	a = load("res://game/arena.tscn").instantiate()
	a.need_mouse = false
	a.tower_seed = r.randi_range(1, 99999)
	a.Gore.at_once = r.randf() < 0.3
	root.add_child(a)
	current_scene = a # so the game can start over alone
	a.playing = true # or your mouse doesn't turn you
	await steps(4)
	p = a.player

func dress_up() -> void:
	p.guns.assign([a.Guns.make(a.Guns.ALL.keys()[r.randi() % a.Guns.ALL.size()], r.randi() % 3), a.Guns.make(a.Guns.ALL.keys()[r.randi() % a.Guns.ALL.size()], r.randi() % 3)])
	p.loadout.equip(0)
	for k in r.randi_range(0, 8):
		order("perk " + a.Shop.PERKS.keys()[r.randi() % a.Shop.PERKS.size()])
	p.god = r.randf() < 0.6
	p.endless = r.randf() < 0.5
	a.cash = 50000

func chaos(which: int, minutes: int) -> void:
	who = which
	wrongs = {}
	r.seed = which
	seed(which)
	await separate_game()
	await begins()
	dress_up()
	var first: int = [1, 2, 3, 4, 5, 6, 7, 7, 8, 9, 10, 12, 13, 15, 17, 20, 25, 30, 42][r.randi() % 19]
	order("floor %d" % first)
	for m in minutes:
		minute = m
		await mayhem(60 * 60)
		if is_instance_valid(a):
			await settles()
		print("MINUTE %d of seed %d: floor %d, slowest %d ms, nodes %d, objects %d, orphans %d, deaths %d, climbed %d, cleared %d, wrong %s, memory %d MB" % [m, who, a.wave, slowest, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), deaths, climbed, cleared, wrongs, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576])
		slowest = 0
	let_all_go()
	a.free()
	await steps(2)
	check(wrongs.is_empty(), "seed %d: after all that you can still walk, look, shoot, finish the floor and climb on %s" % [which, wrongs if wrongs else ""])

# --- What the bot does ---

func let_all_go() -> void:
	for k: String in HELD + TAPS:
		if Input.is_action_pressed(k):
			Input.action_release(k)
	keys.clear()

func press(k: String, n: int) -> void:
	Input.action_press(k)
	keys[k] = clock + n

func order(line: String) -> void:
	note(line)
	var said: String = a.hud.console.run(line)
	if "\n" in said:
		said = said.get_slice("\n", 0)
	print("   ", said.left(90))

func pick(of: Array) -> Variant:
	return of[r.randi() % of.size()]

func anybody(far := 100.0) -> Node3D:
	var best: Node3D
	for e in get_nodes_in_group("enemies"):
		var d: float = e.position.distance_to(p.position)
		if d < far:
			far = d
			best = e
	return best

func mayhem(n: int) -> void:
	next_order = clock + 30
	for i in n:
		await step()
		for k: String in keys.keys():
			if clock >= keys[k]:
				Input.action_release(k)
				keys.erase(k)
		if a.over:
			await dies()
			continue
		if clock >= next_order:
			next_order = clock + r.randi_range(20, 280)
			something()
		if clock >= until:
			until = clock + r.randi_range(15, 120)
			intent = pick(["fight", "fight", "fight", "fight", "wander", "wander", "edge", "box", "shop", "grab", "grab", "shove", "still", "spin", "stairs", "holes"])
		acts(i)

func turn_to(at: Vector3) -> void:
	if at.distance_to(p.camera.global_position) > 0.3:
		aim(p, at)

func acts(i: int) -> void:
	var k := r.randf()
	match intent:
		"fight":
			var e := anybody()
			if e:
				turn_to(e.middle() if e.giant else e.position + Vector3.UP * (0.4 if e.crawling else 1.3))
			if k < 0.12:
				press("shoot", r.randi_range(2, 40))
			elif k < 0.14:
				press(pick(["dodge", "melee", "reload", "slot1", "slot2", "gadget", "kit1", "kit2", "use"]), r.randi_range(1, 20))
			elif k < 0.17:
				press(pick(["left", "right", "back", "aim", "forward"]), r.randi_range(10, 50))
		"wander":
			if k < 0.03:
				p.rotation.y += r.randf_range(-2, 2)
			if k < 0.1:
				press(pick(["forward", "forward", "sprint", "left", "right", "jump", "dodge"]), r.randi_range(5, 60))
		"edge":
			var there: Array = p.edge.nearest() if not p.edge.how and not p.suit else []
			if there:
				turn_to(there[0] + there[1].off * 2 + Vector3.UP * r.randf_range(-1.5, 1.5))
			if k < 0.2:
				press(pick(["forward", "forward", "sprint", "jump", "melee", "use", "shoot", "left", "right"]), r.randi_range(5, 40))
		"box", "shop":
			var s: Node3D
			for near_shop: Node3D in get_nodes_in_group("shops"):
				if near_shop.is_inside_tree() and (intent != "box" or near_shop.kind == "box") and absf(near_shop.global_position.y - p.position.y) < 1 and (not s or near_shop.global_position.distance_to(p.position) < s.global_position.distance_to(p.position)):
					s = near_shop
			if s and p.holds.now().is_empty():
				if s.global_position.distance_to(p.position) > 6 and k < 0.02 and p.is_on_floor():
					p.position = s.to_global(Vector3(0.3, 0.05, s.FRONTS[s.kind][1] + 0.95))
				turn_to(s.global_position + Vector3.UP * 0.8)
			if k < 0.05:
				press("use", r.randi_range(2, 200))
			elif k < 0.08:
				press(pick(["forward", "back", "shoot", "melee", "dodge"]), r.randi_range(2, 20))
		"grab":
			var e := anybody()
			if e:
				turn_to(e.position + Vector3.UP * 1.2)
				if e.position.distance_to(p.position) > 1.6 and k < 0.3:
					press("forward", 6)
			if k < 0.06:
				press("use", r.randi_range(2, 30))
			elif k < 0.07:
				press(pick(["melee", "aim", "shoot", "jump", "dodge"]), r.randi_range(2, 20))
		"shove":
			var e := anybody()
			if e:
				turn_to(e.position + Vector3.UP * 1.2)
			if k < 0.08:
				press(pick(["melee", "melee", "forward", "dodge"]), r.randi_range(2, 20))
		"holes": # shoots at one place of a wall until the wall gives way
			if i % 40 == 0:
				p.rotation.y += r.randf_range(-0.5, 0.5)
				p.camera.rotation.x = r.randf_range(-0.2, 0.9)
			press("shoot", 3)
		"bench": # looks along the board of the gunsmith and takes what the crosshair meets
			if a.shop and a.shop.kind == "bench":
				turn_to(a.shop.global_position + Vector3(r.randf_range(-0.8, 0.8), r.randf_range(0.9, 2.1), 0).rotated(Vector3.UP, a.shop.global_rotation.y))
			if k < 0.08:
				press("use", 2)
			elif k < 0.085:
				press(pick(["jump", "slot1", "slot2", "melee", "dodge"]), 2)
		"spin":
			p.rotation.y += r.randf_range(-0.2, 0.3)
			p.camera.rotation.x = clampf(p.camera.rotation.x + r.randf_range(-0.2, 0.2), -1.5, 1.5)
			if k < 0.05:
				press(pick(HELD + TAPS), r.randi_range(2, 30))
		"stairs":
			if a.next and not p.edge.how and not p.suit and p.holds.now().is_empty():
				play(a, i)
				if i % 7 == 0:
					keys["forward"] = clock + 8

# --- What's set off ---

func something() -> void:
	if r.randf() < 0.3:
		something_new()
		return
	var k := r.randf()
	if k < 0.12: order(pick(["tide", "feint", "runners", "crawlers", "brute", "bell", "last", "above"]))
	elif k < 0.2: order(pick(["carry bomb", "carry ammo", "carry axe", "drop nuke", "drop nuke", "drop ammo", "drop axe"]))
	elif k < 0.24: order(pick(["thrown 6", "thrown 14"]))
	elif k < 0.3: order(pick(["edge 1", "edge -1", "edge"]))
	elif k < 0.35: order("throw")
	elif k < 0.4: order("arm " + pick(["brute", "runner", "gargoyle", "walker", "hurler", "boss"]))
	elif k < 0.55: order("spawn %s %d" % [pick(["walker", "runner", "spitter", "host", "brute", "summoner", "necromancer", "floater", "gargoyle", "crow", "heap"]), r.randi_range(1, 5)])
	elif k < 0.57:
		if get_nodes_in_group("enemies").filter(func(e) -> bool: return e.boss).size() < 2:
			order("spawn %s 1" % pick(["boss", "hurler", "climber", "wheel"]))
	elif k < 0.61: order(pick(["tip 14", "tip 25", "tip 35", "tip 0", "tip 5"]))
	elif k < 0.68: order("haunt " + pick(a.Haunt.DEEDS + ["off"]))
	elif k < 0.71: order(pick(["back", "back", "back %d" % maxi(a.wave - 2, 1)]))
	elif k < 0.717: order("shock" if r.randf() < 0.7 else "shock %d" % r.randi_range(1, 8))
	elif k < 0.725: order(pick(["burn", "burn", "horde"]))
	elif k < 0.735: order("floor %d" % (pick([1, 2, 3, 4, 5, 6, 7, 7, 8, 10, 11, 14, 15, 19, 33]) if r.randf() < 0.6 else a.wave + 1))
	elif k < 0.755: order(pick(["clear", "clear", "kill"]))
	elif k < 0.76: order("ring %d" % r.randi_range(1, 12))
	elif k < 0.785: order(pick(["die", "die", "die brute", "fall"]))
	elif k < 0.81: order("box " + pick(a.Player.Reach.DARES + [""]))
	elif k < 0.87: order("give " + pick(a.Guns.ALL.keys() + a.Guns.FITS.keys() + a.Shop.Kit.ALL.keys() + a.Shop.Kit.ALL.keys()))
	elif k < 0.89: order("perk " + pick(a.Shop.PERKS.keys()))
	elif k < 0.95:
		var what: String = pick(["hurt", "blast", "knocked", "parasite", "pause", "drone", "give up", "heal", "console", "kaboom"])
		note(what)
		match what:
			"hurt": p.hurt(r.randi_range(1, 40), p.position + Vector3.RIGHT.rotated(Vector3.UP, r.randf() * TAU))
			"blast": a.explode(p.position + Vector3(r.randf_range(-3, 3), 0.5, r.randf_range(-3, 3)), 4)
			"knocked": p.fall.knocked(Vector3.RIGHT.rotated(Vector3.UP, r.randf() * TAU))
			"parasite":
				var l = a.make_enemy("leech")
				l.position = p.position + p.basis.z * -1.5
				a.game.add_child(l)
				a.alive += 1
				l.rising = 0
				if l.can_latch():
					l.latch()
			"pause": pauses()
			"drone": p.kit.add(pick(a.Shop.Kit.ALL.keys()))
			"give up": let_all_go()
			"heal": p.health = p.max_health
			"console":
				a.hud.console.toggle()
				create_timer(0.3).timeout.connect(func() -> void:
					if is_instance_valid(a) and a.hud.console.visible:
						a.hud.console.toggle())
			"kaboom": a.kaboom()
	elif k < 0.97: order(pick(["health 100", "money", "pap", "ammo", "god"]))
	else: order(pick(["edge", "drop nuke", "throw", "above"]))

# --- What came to the game in the night to 2026-12-29 ---

func something_new() -> void:
	match pick(["breaks", "breaks", "breaks", "breaks", "breaks", "breaks", "lightning", "lightning", "weather", "weather", "setting", "setting", "setting", "part", "part", "part", "board", "arrive", "page", "report", "odds"]):
		"breaks":
			for n in r.randi_range(1, 4):
				breaks()
		"lightning": order(pick(["bolt climber", "bolt climber", "bolt near", "bolt sky", "bolt", "bolt glow"]))
		"weather": order("sky " + pick(a.City.WEATHER.keys() + ["star"]))
		"setting": sets()
		"part": parts()
		"board": # the gunsmith only stands there once the floor is cleared
			if a.next:
				order("go gunsmith")
				intent = "bench"
				until = clock + 400
		"arrive":
			if r.randf() < 0.35 and p.holds.now().is_empty():
				order("arrive")
				if a.arrival:
					press(pick(["jump", "use", "back"]), r.randi_range(20, 60))
		"page": opens_page()
		"report":
			if r.randf() < 0.3:
				order("report")
		"odds": order(pick(["see", "boxes", "fps", "raise", "calm", "topple", "slab 1", "slab 3", "worm", "worm", "bridge", "ride", "saddle", "freefall", "go grave", "go door", "go window", "go wall", "go edge", "go stairs", "go target", "go walkway", "go narrow"]))

# A shot, a fist, a bullet storm or an explosion meets a wall, a crate, a doorway or a window, on this floor or on the next one.
func breaks() -> void:
	var up: bool = a.next != null and a.is_up() and r.randf() < 0.5
	var map: Dictionary = a.upper.map if up else a.map
	var shell: Node3D = a.upper.shell if up else a.shell
	var ground: float = a.floor_y(maxi(a.wave, 1) + int(up))
	var all: Array = map.keys().filter(func(c: Vector2i) -> bool: return map[c] in ["#", "c", "D"]).map(func(c: Vector2i) -> Vector3: return a.cell_center(c.x, c.y))
	for pane: Dictionary in shell.panes if shell else []:
		all.append(pane.at)
	if not all:
		return
	var at := Vector3.INF
	for k in 4: # one near the player rather than any
		var one: Vector3 = pick(all)
		if (one - p.position).length() < (at - p.position).length():
			at = one
	at = at * Vector3(1, 0, 1) + Vector3(r.randf_range(-1, 1), ground + r.randf_range(0.1, 4.2), r.randf_range(-1, 1))
	var way := Vector3(r.randf_range(-1, 1), r.randf_range(-0.2, 0.2), r.randf_range(-1, 1)).normalized()
	var how: String = pick(["boom", "shot", "bullets", "bullets", "pierce", "burns"])
	note("%s at %s%s" % [how, (at - a.level.position).snapped(Vector3.ONE * 0.1), " upstairs" if up else ""])
	match how:
		"boom": a.explode(at, r.randf_range(1.5, 6))
		"shot": a.holes.shot(at, r.randf_range(0.3, 1.4), way)
		"bullets":
			for k in 40:
				a.holes.bullet(at + Vector3(r.randf_range(-0.5, 0.5), r.randf_range(-0.8, 0.8), r.randf_range(-0.5, 0.5)), r.randf_range(0.2, 3), way)
		"pierce":
			a.pierce(at - way * 3, at + way * 3)
			a.burst_through(at, at + Vector3.UP * 4)
		"burns": a.blaze.heat(at, r.randf_range(0.5, 6))

# The player changes a setting in the middle of everything.
func sets() -> void:
	var may: Array = Settings.ALL.keys().filter(func(s: String) -> bool: return s not in ["limit", "rhythm", "full", "screen", "size"]) # a limit makes the test slow
	var what: String = pick(may)
	if r.randf() < 0.2:
		var name: String = pick(Settings.PACKAGES.keys())
		note("all graphics " + name)
		a.hud.settings.take_package(name)
		return
	var of: Variant = Settings.ALL[what][2]
	var to: Variant = r.randf_range(of.x, of.y) if of is Vector3 else pick(of)
	note("%s %s" % [what, to])
	a.hud.settings.change(what, to)

# Attachments on the gun in the player's hands, and off again.
func parts() -> void:
	var id: String = p.weapon().id
	var some: Array = a.Guns.Extras.Sets.of(id).map(func(part: String) -> String: return part.trim_prefix(id + "_"))
	some += a.Guns.FITS.keys().filter(func(fit: String) -> bool: return a.Guns.FITS[fit].gun == id)
	if some and r.randf() < 0.75:
		order("give " + pick(some))
	elif not p.weapon().has("away"):
		note("all parts off")
		p.loadout.rebuild(p.slot, "", {})
		p.loadout.equip(p.slot)

# Into the grave, to another page of the menu, a setting there, and out again.
func opens_page() -> void:
	note("a page of the menu")
	a.need_mouse = true
	a.playing = false
	create_timer(0.25).timeout.connect(func() -> void:
		if is_instance_valid(a) and a.hud.grave and not a.playing:
			a.hud.grave.pages.opens(pick(a.hud.grave.pages.names))
			sets())
	create_timer(r.randf_range(0.3, 1.6)).timeout.connect(func() -> void:
		if is_instance_valid(a):
			a.playing = true
			a.need_mouse = false)

# A run begins as the player's runs do: friends gather in the cemetery, the helicopter comes, or the player tries something new.
func begins() -> void:
	var how := r.randf()
	if how < 0.15:
		await gathers()
	elif how < 0.3:
		order("arrive")
		await steps(r.randi_range(2, 60 * 34))
	elif how < 0.4:
		await tries()
	else:
		return
	for i in 60 * 40: # the first floor begins at some time
		if a.wave > 0 or a.over:
			break
		if i == 60 * 5 and a.arrival:
			press("jump", 60)
		await step()
		for k: String in keys.keys():
			if clock >= keys[k]:
				Input.action_release(k)
				keys.erase(k)
	if a.wave == 0 and not a.over:
		wrong("the run never begins", "arrival %s, playing %s, timer %.1f" % [[a.arrival.stage, a.arrival.t] if a.arrival else null, a.playing, a.timer])

func gathers() -> void:
	order("lobby %d" % r.randi_range(1, 3))
	var lobby = a.hud.grave.lobby
	for i in 60 * r.randi_range(1, 25):
		await step()
		if not is_instance_valid(lobby) or a.wave > 0 or a.arrival:
			return
		if i % 25 == 0:
			var what: String = pick(["stands", "stands", "throws", "shovels", "digs", "pulls", "holds", "sets", "looks", "page"])
			note(what)
			match what:
				"stands": lobby.stands(r.randf() < 0.8)
				"throws", "shovels":
					if lobby.body.up > 0.7 and lobby.body.act == lobby.Sitter.IDLE and not lobby.is_buried():
						lobby.does(lobby.Sitter.THROWS if what == "throws" else lobby.Sitter.SHOVELS)
				"digs":
					if lobby.is_buried():
						lobby.digs()
				"pulls": lobby.pulls()
				"holds": lobby.holding = r.randf() < 0.5
				"sets": sets()
				"looks": lobby.body.yaw = r.randf_range(-PI, PI)
				"page": a.hud.grave.pages.opens(pick(a.hud.grave.pages.names))
	for i in 60 * 40: # the player rings, and holds the cord until the climb begins
		if not is_instance_valid(lobby) or a.wave > 0 or a.arrival or lobby.wakes >= 0:
			return
		if i % 60 == 0 and not lobby.is_ready:
			lobby.pulls()
		lobby.holding = true
		await step()
	wrong("the lobby never ends", "ready %s, together %.1f, held %.1f, friends %s" % [lobby.is_ready, lobby.together, lobby.held, lobby.sleepers()])

# One of the things to try, in a whole new game, as the click on the list starts the thing.
func tries() -> void:
	var may: Array = range(Trials.ALL.size()).filter(func(i: int) -> bool: return Trials.ALL[i][3] not in ["", "friend"] and "lobby" not in Trials.ALL[i][3])
	var i: int = pick(may)
	note("try " + Trials.ALL[i][2])
	for k in 600: # T opens the list only once the game is loaded
		if a.loaded:
			break
		await step()
	a.hud.trials.starts(i)
	await starts_over()
	for k in 60 * 40:
		if a.loaded and not a.hud.console.todo:
			return
		await step()
	wrong("the thing to try never begins", Trials.ALL[i][2])

# The game builds the next game alone, as after a death.
func starts_over() -> void:
	var was = a
	for i in 60:
		await physics_frame
		if current_scene and current_scene != was:
			break
	a = current_scene
	a.need_mouse = false
	a.playing = true
	p = a.player
	await steps(4)

# Into your grave for a moment, and out again.
func pauses() -> void:
	a.need_mouse = true
	a.playing = false
	create_timer(r.randf_range(0.1, 1.2)).timeout.connect(func() -> void:
		if is_instance_valid(a):
			a.playing = true
			a.need_mouse = false)

# You lie in your grave for a while, and start again.
func dies() -> void:
	deaths += 1
	note("DIED")
	let_all_go()
	await steps(r.randi_range(5, 300))
	if not a.over:
		wrong("dead and then not")
	if r.randf() < 0.4: # one click, and the game builds another tower alone
		a.start_over()
		await starts_over()
		left_behind("after starting over")
		if Trials.now >= 0:
			return
	a.free()
	await steps(2)
	left_behind("after dying")
	await separate_game()
	await begins()
	dress_up()
	if r.randf() < 0.8 or a.wave == 0 and not a.arrival:
		order("floor %d" % r.randi_range(1, 16))
	next_order = clock + 60

func left_behind(when: String) -> void:
	var all := Node.get_orphan_node_ids().map(func(id): return instance_from_id(id)).filter(func(n): return n and n != root and not n.get_parent() and n not in load("res://game/guns.gd").built.values() and (not is_instance_valid(a) or not n.has_node("site") and not n.has_node("gauge"))).map(func(n): return "%s %s %s" % [n.get_class(), n.name, n.get_script().resource_path.get_file() if n.get_script() else "with %d %s %s %s" % [n.get_child_count(), n.get_children().slice(0, 4).map(func(c) -> String: return c.name.rstrip("0123456789").left(14)), n.get_meta_list(), n.position if n is Node3D else ""]])
	if all:
		var kinds := {}
		for n: String in all:
			kinds[n.rstrip("0123456789")] = kinds.get(n.rstrip("0123456789"), 0) + 1
		wrong("left behind in memory", "%s: %s" % [when, kinds])

# --- After the chaos: is everything as everything should be? ---

func tap_key(k: String, n := 3) -> void:
	Input.action_press(k)
	await steps(n)
	Input.action_release(k)
	await step()

func settles() -> void:
	note("SETTLES")
	let_all_go()
	a.need_mouse = false
	a.playing = true
	p.god = true
	p.health = p.max_health
	if a.hud.console.visible:
		a.hud.console.toggle()
	if a.lean.want:
		order("tip 0")
	await steps(60)
	if not await lives_again():
		return
	if a.over:
		await dies()
		return
	if a.collapse:
		await comes_down()
		return
	# The floor can be finished
	if not await finishes():
		return
	if a.over:
		await dies()
		return
	if not await free_again():
		return
	await steps(120)
	for i in 60 * 40: # until everything the KABOOM did is over
		if a.city.kaboom.since > 40 or a.over:
			break
		await step()
	if not await free_again(): # the game had the player again
		return
	await back_to_normal()
	await climbs()

# Zombies drag the player, or the player falls: the player fights, and the fight ends one way or the other.
func lives_again() -> bool:
	var from := clock
	while dying() and not a.over:
		await step()
		if (clock - from) % 25 == 0:
			var k: String = pick(["melee", "use", "shoot", "forward", "jump"])
			press(k, 14)
			create_timer(0.3).timeout.connect(func() -> void: Input.action_release(k))
		if clock - from > 60 * 90:
			wrong("dying never ends", "%s, down %s" % [p.last.how, p.down])
			let_all_go()
			p.last.stops()
			order("floor %d" % (a.wave + 1))
			return false
	let_all_go()
	p.god = true
	p.health = p.max_health
	return true

# The tower is coming down: the player runs, or is buried. Then the player can start again.
func comes_down() -> void:
	p.god = false
	var from := clock
	var i := 0
	on_stairs = false
	while not a.over and clock - from < 60 * 200:
		await step()
		i += 1
		if a.collapse and a.collapse.how == "run" and p.holds.now().is_empty() and r.randf() < 0.7:
			p.rotation.y += r.randf_range(-0.05, 0.05)
			press("forward", 10)
			press("sprint", 10)
	if not a.over:
		wrong("the way down never ends", "%s front %.1f top %d" % [a.collapse.how if a.collapse else "", a.collapse.front if a.collapse else 0.0, a.collapse.top if a.collapse else 0])
		a.game_over()
	let_all_go()
	for k in 60 * 25:
		if not a.collapse or a.collapse.settled():
			break
		await step()
	if a.collapse and not a.collapse.settled():
		wrong("you can't start again after the way down", "how %s over_time %.1f" % [a.collapse.how, a.over_time])
	await dies()

# Every enemy there is killed, one after another, as the player would.
func finishes() -> bool:
	if a.timer > 1e6: # the console's `calm`
		a.timer = 1.0
	a.to_spawn = 0
	a.boss_due = false
	if a.goal and not a.goal.done:
		for i in a.goal.shares.size():
			a.goal.shares[i] = 1.0
		a.goal.finish()
	var from := clock
	while not a.next or a.is_dark() and a.alive > 0:
		if a.job and not a.job.done and a.job.clock > 0.5: # the objective of the floor, with the whole show at the end
			a.job.finish()
		await step()
		if a.over:
			return true
		if dying():
			if not await lives_again():
				return false
		if (clock - from) % 40 == 0:
			var e := anybody()
			if e:
				a.slay(e)
		if (clock - from) % 90 == 45 and not p.holds.now().is_empty():
			tap_free()
		if clock - from > 60 * 100:
			wrong("the floor can't be finished", "%s unfinished rest %s, vigil %s, timer %.1f, later %d" % [a.is_cleared(), a.rest.unfinished(), a.vigil.busy() if a.vigil else null, a.timer, a.later.size()])
			for e in get_nodes_in_group("enemies"):
				print("   LEFT %s hp %d at %s rising %.1f parts %s frozen %.1f queued %s dying %s" % [e.kind, e.health, e.position, e.rising, e.parts.size(), e.frozen, e.is_queued_for_deletion(), e.get("doomed")])
			order("clear")
			await steps(300)
			if not a.next or a.is_dark() and a.alive > 0:
				wrong("not even with clear")
				order("floor %d" % (a.wave + 1))
				return false
			return true
	cleared += 1
	return true

func tap_free() -> void:
	var hangs: bool = p.edge.how == "hangs" # and there may be no room to get up right there
	var k: String = pick(["jump", "dodge", "melee", "use", "back"] if not hangs else ["jump", "jump", "melee", "use", "left", "right"])
	press(k, 6)
	create_timer(0.2 if not hangs else 0.3).timeout.connect(func() -> void: Input.action_release(k))

# Whatever has hold of you lets go, if you do what anybody would.
func free_again() -> bool:
	var from := clock
	if p.flight.how == "lifted": # the friend who lifts the player lets go
		order("throw")
	if not await lives_again():
		return false
	while p.holds.now().any(func(h: String) -> bool: return h not in ["axe", "graft", "graft_right", "handless"]) or p.fall.how or p.edge.how or p.flight.how:
		await step()
		if a.over:
			return true
		if (clock - from) % 20 == 0:
			if p.suit or p.leech or p.stab.how or p.reach.how in ["bitten", "tug"]:
				for k in 5:
					await tap_key("use", 2)
					await steps(4)
			elif p.holds.has("staff") or p.holds.has("doll"): # with no enemy left only R, or V kept down, puts the staff away. With a pistol only V, because R reloads the pistol
				var turn := (clock - from) / 20 % 2
				await tap_key(["reload", "melee"][turn], [3, 50][turn])
			elif p.holds.has("club"): # and V kept down drops the arm
				await tap_key("melee", 50)
			else:
				tap_free()
		if clock - from >= 60 * 40: # a tap takes some steps, so the clock may jump over any one step
			wrong("the grip won't let go of the player: %s" % [p.holds.now() + [p.fall.how, p.edge.how, p.flight.how]])
			let_all_go()
			order("floor %d" % (a.wave + 1))
			return false
	let_all_go()
	return true

func look(dx: float) -> void:
	var e := InputEventMouseMotion.new()
	e.screen_relative = Vector2(dx, 0)
	e.relative = e.screen_relative
	root.push_input(e)

# What the player's body is in or right beside: which body, with which script, which shape, and where.
func inside_what() -> Array:
	var asks := PhysicsShapeQueryParameters3D.new()
	var body: CollisionShape3D = p.get_child(0)
	asks.shape = body.shape
	asks.transform = body.global_transform
	asks.collision_mask = p.collision_mask
	asks.exclude = [p.get_rid()]
	return a.get_world_3d().direct_space_state.intersect_shape(asks, 8).map(func(hit: Dictionary) -> String:
		var c: CollisionObject3D = hit.collider
		var shape: Node3D = c.shape_owner_get_owner(c.shape_find_owner(hit.shape))
		var owner_of: Script = c.get_script() if c.get_script() else c.get_parent().get_script()
		return "%s %s %s size %s at %s" % [c.name, owner_of.resource_path.get_file() if owner_of else c.get_parent().name, c.get("kind"), shape.shape.get("size"), (shape.global_position - a.level.position).snapped(Vector3.ONE * 0.01)])

func back_to_normal(also := false) -> void:
	if a.over or not a.next and not also:
		return
	p.loadout.fill(p.weapon())
	p.stamina = 1.0
	var F: int = a.wave
	# Your eyes
	p.camera.rotation.x = 0
	p.health = p.max_health
	await steps(90)
	var eye: Vector3 = p.camera.global_position - p.position
	if absf(eye.y - 1.6) > 0.25 or Vector2(eye.x, eye.z).length() > 0.35:
		wrong("your eyes are out of place", "%s head %s camera %s swayed %s ledge %.2f" % [eye, p.head.position, p.camera.position, p.swayed, p.ledge.over])
	if p.camera.global_basis.y.y < 0.97:
		wrong("your head is tilted", "%s head %s camera %s" % [p.camera.global_basis.get_euler(), p.head.rotation, p.camera.rotation])
	if not p.camera.current:
		wrong("you don't see through your own eyes", str(root.get_camera_3d()))
	if absf(p.camera.fov - p.fov) > 6:
		wrong("your view is stretched", "%.1f" % p.camera.fov)
	var yaw: float = p.rotation.y
	look(200)
	await steps(2)
	if absf(p.rotation.y - yaw) < 0.1:
		wrong("you can't look around", "can_you %s playing %s" % [p.holds.can_you(p.Holds.LOOK), a.playing])
	# Your body
	if p.collision_mask != p.MEETS or p.collision_layer != a.PLAYER:
		wrong("you go through things", "%d %d" % [p.collision_mask, p.collision_layer])
	var shape: CollisionShape3D = p.get_child(0)
	if absf(shape.shape.radius - 0.4) > 0.01 or absf(shape.position.y - 0.9) > 0.01:
		wrong("you have another shape", "%s %s" % [shape.shape.radius, shape.position])
	if p.dragged != Vector3.ZERO:
		wrong("something still drags you", str(p.dragged))
	var slid: Vector3 = p.position
	await steps(40)
	if p.position.distance_to(slid) > 0.15 and a.lean.far < 1:
		wrong("you slide while standing still", "%.2f, %s" % [p.position.distance_to(slid), p.velocity])
	# Walk where there's room for the whole body: rays look over a ledge beside the player and find 6 free metres
	var most := 0.0
	var best := 0.0
	for k in 16:
		var stops := KinematicCollision3D.new()
		var hit: bool = p.test_move(p.global_transform.translated(Vector3.UP * 0.05), Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 16) * 6, stops)
		var d := stops.get_travel().length() if hit else 6.0
		if d > most:
			most = d
			best = k * TAU / 16
	if most < 0.2:
		wrong("you're stuck", str(inside_what()))
	p.rotation.y = best
	var at: Vector3 = p.position
	Input.action_press("forward")
	await steps(45)
	Input.action_release("forward")
	if p.position.distance_to(at) < minf(1.2, most - 0.6):
		wrong("you can't walk", "%.2f of %.2f m, pace %.2f can %s vel %s floor %s, inside %s" % [p.position.distance_to(at), most, p.holds.pace(), p.holds.can_you(p.Holds.MOVE), p.velocity, p.is_on_floor(), inside_what()])
	# Your gun
	p.rotation.y = best
	p.camera.rotation.x = 0.5 # into the air
	await steps(60)
	var id: String = p.weapon().id
	if not p.gun.visible or p.stowed > 0.05 or p.hands.is_empty() or not p.hands[0].visible:
		wrong("your gun is gone", "%s visible %s stowed %.2f hands %s" % [id, p.gun.visible, p.stowed, p.hands.map(func(h) -> bool: return h.visible)])
	if p.gun.position.length() > 1.6 or not p.gun.position.is_finite():
		wrong("your gun is out of place", "%s %s" % [id, p.gun.position])
	if id not in ["scythe", "gravity"] and not (id == "bow" and p.one.alone()): # then you stab with an arrow
		p.loadout.fill(p.weapon())
		a.ropes.drops() # with one end in an enemy a long press pulls the enemy (ropes.gd)
		var fired := false
		for tries in 12:
			var had: int = p.weapon().ammo
			Input.action_press("shoot")
			for k in 40:
				await step()
				if p.weapon().ammo < had:
					fired = true
			Input.action_release("shoot")
			for k in 25:
				await step()
				if p.weapon().ammo < had:
					fired = true
			if fired or p.endless and p.held_for > 0:
				break
		if not fired and not p.endless:
			wrong("you can't shoot", "%s ammo %d/%d reload %.2f cooldown %.2f heat %.2f can %s armed %s one %.2f" % [id, p.weapon().ammo, p.weapon().reserve, p.reloading, p.cooldown, p.heat, p.holds.can_you(p.Holds.SHOOT), p.fall.armed(), p.one.much])
	# Your left hand
	if p.limbs.place.is_valid() and not (p.holds.has("axe") or p.holds.has("graft") or p.holds.has("rail") or p.holds.has("edge")):
		wrong("your left hand is still somewhere else", "%s on %s" % [p.limbs.place, p.limbs.on])
	# The world
	var space: RID = root.world_3d.space
	var g: Vector3 = PhysicsServer3D.area_get_param(space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR)
	if not a.crane and a.lean.want == Vector3.ZERO and a.lean.far < 0.3 and (g.distance_to(Vector3.DOWN) > 0.02 or absf(PhysicsServer3D.area_get_param(space, PhysicsServer3D.AREA_PARAM_GRAVITY) - 9.8) > 0.1):
		wrong("things don't fall straight down", "%s lean %s" % [g, a.lean.far])
	if not a.crane and a.lean.want == Vector3.ZERO and a.lean.far < 0.3 and a.city.outside.basis.y.y < 0.9999:
		wrong("the city stands crooked", str(a.city.outside))
	if Engine.time_scale != 1.0:
		wrong("time runs at another speed", str(Engine.time_scale))
	if AudioServer.playback_speed_scale != 1.0:
		wrong("sound runs at another speed", str(AudioServer.playback_speed_scale))
	if a.lights_out:
		wrong("the tower still has your lights")
	if a.city.dim < 0.95:
		wrong("the city is still dark", "dim %.2f" % a.city.dim)
	if a.rush.hush > 0.05 or a.debt.still > 0.05:
		wrong("the game is still quiet", "rush %.2f debt %.2f mood %s" % [a.rush.hush, a.debt.still, a.rush.mood])
	# A pounding heart can outlast the ringing. Check the actual World filter as well.
	var cutoff: float = AudioServer.get_bus_effect(1, 1).cutoff_hz
	if p.health == p.max_health and (a.faint > maxf(0.15, p.fall.stunned + 0.01) or cutoff < 20000 * pow(0.045, 0.15 * 0.75)):
		wrong("hearing still muffled at full health", "%.0f Hz, faint %.2f, daze %.2f, stun %.2f" % [cutoff, a.faint, p.fall.daze, p.fall.stunned])
	if not a.is_dark():
		var lamps: Array = a.level.find_children("*", "OmniLight3D", true, false)
		var out: Array = lamps.filter(func(l: OmniLight3D) -> bool: return a.rush.is_out(l))
		if lamps.size() > 2 and out.size() > lamps.size() * 0.5:
			wrong("the lamps are still out", "%d of %d" % [out.size(), lamps.size()])
	# Sounds that go on
	var loops := {}
	for s in get_nodes_in_group("playing"):
		if s.stream is AudioStreamWAV and s.stream.loop_mode != AudioStreamWAV.LOOP_DISABLED and not (s.has_meta("ends") and s.get_meta("ends").is_valid()):
			var groups: Array = s.get_groups().filter(func(q) -> bool: return str(q).begins_with("playing_"))
			loops[str(groups)] = loops.get(str(groups), 0) + 1
	if loops:
		print("LOOPS ", loops, " drones ", p.kit.flying.size())
	# You can still be hurt
	p.god = false
	p.safe = -1
	await steps(30)
	p.safe = -1 # an enemy may have hit the player just now
	p.health = p.max_health
	var hp: int = p.health
	p.hurt(10, p.position + Vector3.RIGHT)
	await step()
	if p.health >= hp and p.safe <= 0: # a blade may have caught the blow, but then the player is safe for a moment, as after any blow
		wrong("nothing can hurt you any more", "safe %.1f holds %s dodge %.2f" % [p.safe, p.holds.now(), p.dodging])
	p.god = true
	if a.get_children().size() + a.game.get_child_count() > 900:
		print("   MANY nodes in the game: ", a.game.get_child_count())
	left_behind("after a minute")

# The floor with the broken stairs: only the lift goes up (lift.gd), and the bot looked for stairs until the time was over.
func rides_up(n: int) -> void:
	var from := clock
	while a.wave == n:
		await step()
		if a.over:
			return
		if dying():
			await lives_again()
			return
		if a.lift and a.lift.mood == "waits" and (clock - from) % 30 == 0:
			order("lift")
		elif (clock - from) % 240 == 0: # a crowd makes the lift slow
			a.slay_all()
		if clock - from > 60 * 200:
			wrong("the lift doesn't bring you up", "mood %s, %.1f m" % [a.lift.mood if a.lift else "none", a.lift.high if a.lift else 0.0])
			order("floor %d" % (n + 1))
			return
	let_all_go()
	climbed += 1
	note("RODE UP to %d" % a.wave)

# Whether the player stands free and has a way to the stairs, and only the bot doesn't get there.
func wanders(n: int) -> bool:
	var way: Array = a.path(p.position, stairs_foot(a, n))
	var free := range(16).filter(func(k: int) -> bool: return not p.test_move(p.global_transform.translated(Vector3.UP * 0.05), Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 16) * 1.5))
	return way.size() > 0 and way[-1] == a.cell_of(stairs_foot(a, n)) and free.size() >= 8

func climbs() -> void:
	if a.over or not a.next:
		return
	var from := clock
	var n: int = a.wave
	if a.lift:
		await rides_up(n)
		return
	on_stairs = false
	var i := 0
	var aside_until := 0
	var slow_for := 0
	while a.wave == n:
		await step()
		i += 1
		if a.over:
			return
		if a.rig and p.position.y < a.level.position.y - 1 and p.is_on_floor() and p.holds.now().all(func(h: String) -> bool: return h in FINE): # the bot doesn't know what a ramp is. The `rig` suite does
			p.position = stairs_foot(a, n) + Vector3.UP * (a.level.position.y + 0.1)
		if clock - from == 60 * 60 and wanders(n): # between two ways of the same length the bot turns round and round
			note("PUT AT THE STAIRS")
			p.position = stairs_foot(a, n) + Vector3.UP * (a.level.position.y + 0.1)
		if clock - from > 60 * 100:
			var against := range(p.get_slide_collision_count()).map(func(k: int) -> String:
				var c: Node = p.get_slide_collision(k).get_collider()
				var shape: Object = p.get_slide_collision(k).get_collider_shape()
				return "%s in %s %s shape at %s" % [c.name, c.get_parent().name if c.get_parent() else "", c.get_script().resource_path.get_file() if c.get_script() else c.get_parent().get_script().resource_path.get_file() if c.get_parent() and c.get_parent().get_script() else "", (shape.global_position - a.level.position).snapped(Vector3.ONE * 0.1) if shape is Node3D else ""])
			let_all_go()
			wrong("you can't get up to the next floor: against %s" % [against], "route %s on_stairs %s vel %s foot %s reached %s next at %.1f solid %s" % [a.path(p.position, stairs_foot(a, n)).slice(0, 4), on_stairs, p.velocity, stairs_foot(a, n), a.reached_next(), a.next.position.y - a.level.position.y if a.next else -1.0, a.Mason.site_of(a.next).solid if a.next and a.Mason.site_of(a.next) else null])
			order("floor %d" % (n + 1))
			return
		if dying():
			await lives_again()
			return
		if p.suit:
			await tap_key("use")
			continue
		if p.edge.how or not p.holds.now().filter(func(h: String) -> bool: return h not in FINE).is_empty():
			if i % 30 == 0:
				tap_free()
			continue
		if i < aside_until: # round whatever stands there
			continue
		play(a, i)
		slow_for = slow_for + 1 if p.velocity.length() < 0.6 else 0
		if slow_for > 25:
			slow_for = 0
			on_stairs = false
			aside_until = i + r.randi_range(15, 70)
			Input.action_release("forward")
			Input.action_release("back")
			press(pick(["left", "right"]), aside_until - i)
			keys.clear()
			var which: String = "left" if Input.is_action_pressed("left") else "right"
			if r.randf() < 0.4:
				Input.action_press("back")
			create_timer((aside_until - i) / 60.0).timeout.connect(func() -> void:
				Input.action_release(which)
				Input.action_release("back"))
	let_all_go()
	climbed += 1
	note("CLIMBED to %d" % a.wave)

# --- Everything that can have hold of you, in the middle of everything else ---

class Holder extends RefCounted:
	func let_go() -> void: pass

const FROM := Vector3(18, 0, 20)
var box: Node3D
var suit: Node3D
var smith: Node3D

# Every one of holds.gd, each in a new game, and then everything that can come between: another one, or one of EVENTS.
const EVENTS := ["dies", "falls dead", "floor", "back", "cleared", "climbs on", "kaboom", "pause", "slain", "tips", "crane", "throw", "edge", "quits", "rung", "game over", "lightning", "doorway", "nothing"]

func pairs(part: int, parts: int, only := []) -> void:
	who = part
	pretends = true
	seed(part)
	r.seed = part
	var all := []
	var firsts: Array = ["suit", "floored", "staggered", "knocked", "face", "knife", "fist", "rope", "leg", "sleeve", "rail", "sewn", "pocket", "soda", "cord", "throat", "club", "staff", "doll", "box", "jaws", "haul", "tug", "axe", "edge", "over", "falls", "stump", "graft", "two arms", "lifted", "flies", "leaps", "landed", "slope", "apache", "lean", "aim", "reload", "dodge", "brink", "dragged", "past the floors", "bench", "coffin", "door"]
	for x: String in firsts:
		for y: String in firsts + EVENTS:
			if x != y and (not only or [x, y] == [only[0].replace("_", " "), only[1].replace("_", " ")]):
				all.append([x, y])
	var ran := 0
	for i in all.size():
		if not only and i % parts != part:
			continue
		var x: String = all[i][0]
		var y: String = all[i][1]
		past.clear()
		minute = i
		note("FIRST %s THEN %s" % [x, y])
		await bare_game()
		await into(x)
		var had: Array = p.holds.now()
		await steps([1, 8, 25, 50][(part if only else i / parts) % 4])
		if y in EVENTS:
			await happens(y)
		else:
			await into(y)
		print("   ", x, " ", had, " then ", y, " ", p.holds.now() if is_instance_valid(a) else [])
		if is_instance_valid(a):
			await steps(60)
			for k: String in ["dodge", "melee", "use", "shoot"]:
				if not a.over:
					await tap_key(k, 6)
					await steps(20)
			await steps(200 if y != "kaboom" else 60 * 15)
			if not a.collapse:
				await lives_again()
			p.god = true
			if a.collapse and not a.over:
				p.god = false
				if not await until_so(func() -> bool: return a.over, 150):
					wrong("the way down never ends", "%s then %s: %s, front %.1f" % [x, y, a.collapse.how, a.collapse.front])
			if not a.over:
				var bosses: Array = get_nodes_in_group("enemies").filter(func(e) -> bool: return e.boss or e.giant)
				for e in get_nodes_in_group("enemies"):
					if is_instance_valid(e):
						a.slay(e)
				await steps(420 if bosses else 60)
				a.lean.to(Vector3.ZERO, 0)
				if await free_again():
					await steps(120)
					if not a.over:
						await back_to_normal(true)
			let_all_go()
			a.free()
			await steps(2)
			left_behind("%s then %s" % [x, y])
		var g: Vector3 = PhysicsServer3D.area_get_param(root.world_3d.space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR)
		if g != Vector3.DOWN:
			wrong("the next game falls sideways", str(g))
		ran += 1
		print("MINUTE %d of %d %s" % [i, all.size(), wrongs])
	check(wrongs.is_empty(), "nothing went wrong in %d minutes %s" % [ran, wrongs])

func bare_game() -> void:
	a = load("res://game/arena.tscn").instantiate()
	a.need_mouse = false
	a.tower_seed = 1
	a.Gore.at_once = false
	strip(a)
	root.add_child(a)
	await steps(4)
	a.playing = true
	p = a.player
	a.timer = INF
	a.wave = 1
	clear(a)
	a.alive = 50
	box = null
	suit = null
	smith = null
	you_there()
	a.cash = 5000
	p.guns.assign([a.Guns.make(["pistol", "smg", "sawed_off", "rifle", "bow", "minigun", "revolver", "crossbow", "hangman"][r.randi() % 9], r.randi() % 3), a.Guns.make("pistol")])
	p.loadout.equip(0)
	off = a.alive - get_node_count_in_group("enemies")
	await steps(50)

func you_there() -> void:
	p.position = FROM + Vector3.UP * a.level.position.y
	p.velocity = Vector3.ZERO
	p.rotation.y = PI
	p.max_health = 1000
	p.health = 1000
	p.safe = -1

func ahead(far: float) -> Vector3:
	return p.position - p.basis.z * far

func until_so(what: Callable, secs: float) -> bool:
	for i in int(secs * 60):
		if what.call():
			return true
		await step()
	return what.call()

func bug() -> Node3D:
	var l = a.Leech.new()
	l.arena = a
	l.position = ahead(2)
	a.game.add_child(l)
	a.alive += 1
	l.rising = 0
	p.bare = 99.0
	return l

# As the event begins in the game, as far as the player would let the event.
func into(what: String) -> void:
	note(what)
	if not is_instance_valid(a) or a.over:
		return
	match what:
		"suit":
			if not suit:
				p.kit.have[0] = "mech"
				if p.holds.now():
					p.kit.begin(0) if p.holds.free_for("pocket") and not p.hands_full() and not p.fall.helpless() else null
				else:
					await tap_key("kit1")
				await until_so(func() -> bool: return p.kit.flying.any(func(d) -> bool: return is_instance_valid(d) and d.has_method("board") and d.mood == "open"), 9)
				for d in p.kit.flying:
					if is_instance_valid(d) and d.has_method("board"):
						suit = d
			if suit and suit.mood == "open" and p.holds.can_you(p.Holds.USE):
				suit.board()
				await steps(20)
		"floored": p.fall.struck(p.basis.z)
		"staggered": p.fall.hit("stagger", p.basis.z) if not p.suit else p.suit.rocked(p.basis.z)
		"knocked": p.fall.knocked(p.basis.z)
		"face", "knife":
			var l = bug()
			if l.can_latch():
				l.latch()
				await steps(20)
				if what == "knife" and p.leech:
					p.grip = 2.0
					await steps(5)
		"fist":
			var b = a.make_enemy("climber")
			b.position = p.position
			a.game.add_child(b)
			a.alive += 1
			var near := 99.0
			for place in b.perches:
				b.perch = place
				if b.spot(4.0, 0, 0).distance_to(p.position) < near:
					near = b.spot(4.0, 0, 0).distance_to(p.position)
			b.hide_below()
			b.hold_body(0.0)
			for k in 2:
				b.hold_on(k)
				b.hands[k].at = b.hands[k].to
			b.trunk_at = b.trunk_to
			b.head_at = b.head_to
			b.begin("hangs")
			b.rest = INF
			b.here_for = -INF
			b.chief.age = 1.0
			if p.holds.now().is_empty():
				p.position = b.spot(6.0, 0, 0.02)
			await steps(10)
			b.begin("grab")
			await until_so(func() -> bool: return not is_instance_valid(b) or b.has_you or b.act != "grab", 4)
		"rope":
			var h = a.make_enemy("hurler")
			h.position = ahead(9)
			a.game.add_child(h)
			a.alive += 1
			h.rising = 0
			h.idle = INF
			h.chief.age = 1.0
			h.rotation.y = atan2(p.position.x - h.position.x, p.position.z - h.position.z) + PI
			await steps(3)
			h.begin("hook")
			await until_so(func() -> bool: return not is_instance_valid(h) or is_instance_valid(h.hook) and h.hook.mood == "has", 4)
		"leg":
			for tries in 3:
				if not p.holds.has("leg"):
					a.Haunt.of(a).try_out("rise")
					for t: Dictionary in a.haunt.touches:
						if t.what == "rise":
							t.to = p.position
					await until_so(func() -> bool: return p.holds.has("leg"), 2.5)
		"sleeve", "brink":
			var there: Array = p.edge.nearest()
			if there and p.holds.now().is_empty():
				p.position = there[0] - there[1].off * 0.2
				turn_to(there[0] + there[1].off * 3 + Vector3.UP)
			var e = dummy(a, ahead(1.0))
			e.health = 80
			await steps(3)
			await tap_key("melee")
			await steps(26)
			if what == "sleeve" and is_instance_valid(e) and e.upset is Brink:
				e.upset.mood = "sways"
				e.upset.grabs(p)
		"rail", "lean":
			a.lean.to(p.basis.z, 26 if what == "lean" else 12)
			await steps(90)
			if what == "rail":
				a.lean.take(p.position + Vector3(0.4, 1, 0))
		"sewn":
			a.rest.met = true
			a.rest.level = a.level
			var e = a.rest.out_of_nothing(14, 4)
			await until_so(func() -> bool: return not is_instance_valid(e) or e.act != "rises", 5)
			if is_instance_valid(e) and p.holds.free_for("sewn"):
				e.position = ahead(1.6)
				await steps(2)
				e.takes_hold()
		"pocket", "apache":
			p.kit.have[0] = "drone" if what == "pocket" else "apache"
			await tap_key("kit1")
			if what == "apache":
				await steps(200)
		"soda":
			if p.holds.can_you(p.Holds.USE):
				p.kit.drink("skull")
		"cord":
			if not a.goal and p.holds.now().is_empty():
				order("floor 4")
				await steps(5)
				a.timer = INF
				a.to_spawn = 0
				a.alive = 50
			if a.goal and p.holds.can_you(p.Holds.USE):
				p.position = a.goal.rigs[0].to_global(a.goal.CORD + Vector3(0, 0, 0.9)) * Vector3(1, 0, 1) + Vector3.UP * (a.level.position.y + 0.02)
				p.kit.pull_cord(a.goal, 0)
		"throat":
			dummy(a, ahead(1.3))
			await steps(2)
			await tap_key("use")
			await steps(20)
		"club":
			if p.holds.can_you(p.Holds.USE):
				load("res://game/club.gd").new(p, "arm0", 0, p.global_transform)
		"doll":
			if p.holds.can_you(p.Holds.USE):
				load("res://game/doll.gd").new(p, 3, p.global_transform)
		"staff":
			if p.holds.can_you(p.Holds.USE):
				load("res://game/staff.gd").new(p, 0, p.global_transform)
		"box", "jaws", "haul", "tug":
			if not is_instance_valid(box) or box.get_parent() != a.level:
				box = a.yard.stand("box", "", a.level.to_local(ahead(1.6)), p.rotation.y, 0.0)
				await steps(70)
			if p.holds.can_you(p.Holds.USE) and a.shop == box:
				Input.action_press("use")
				await steps(60)
				if p.reach.dark:
					match what:
						"jaws": p.reach.bitten("wet")
						"haul":
							p.reach.got = {what = "arm"}
							p.reach.leave()
						"tug":
							p.reach.dark.chased = {what = "steel", id = "tesla", level = 0}
							p.reach.dark.chase_at = 0.0
							p.reach.dark.wait = 0.0
							await steps(2)
							p.reach.dark.breath = 0.2
				Input.action_release("use")
				await steps(10)
		"bench": # the gun lies on the gunsmith's bench, and a part is on the way
			if not is_instance_valid(smith) or smith.get_parent() != a.level:
				smith = a.yard.stand("bench", "", a.level.to_local(ahead(1.55)), p.rotation.y, 0.0)
				await steps(70)
			if p.holds.can_you(p.Holds.USE) and a.shop == smith:
				await tap_key("use")
				await steps(45)
				for k in 12:
					if not p.holds.has("bench") or p.holds.on.bench.job:
						break
					turn_to(smith.to_global(Vector3(r.randf_range(-0.8, 0.8), r.randf_range(1.4, 2.3), 0)))
					await steps(3)
					await tap_key("use")
		"axe":
			var laid_axe = a.carriers.lays("axe", Transform3D(Basis(), p.position + Vector3(0, 1, -1)), Vector3.ZERO)
			if p.holds.can_you(p.Holds.USE):
				laid_axe.taken(true)
		"coffin", "door": # the iron coffin falls off the tower, and with the hook the player kicks the door open
			await into("suit")
			await until_so(func() -> bool: return not is_instance_valid(a) or a.over or not p.suit or p.suit.worn(), 4)
			if p.suit and p.suit.worn() and p.suit.over.to_edge():
				p.hook.has = what == "door"
				p.suit.over.goes(p.edge.nearest()[1], -p.basis.z * 2.4)
				await steps(50)
				if what == "door":
					await tap_key("use", 3)
		"edge", "over", "falls":
			var there: Array = p.edge.nearest()
			if there and not p.suit:
				p.position = there[0]
				p.edge.goes(there[1], "blow")
				await steps(12 if what == "over" else 60)
				if what == "falls" and p.edge.how:
					p.edge.grip = 0.0
					await steps(20)
		"two arms":
			for g: RefCounted in [p.graft, p.graft2]:
				g.puts_on_at_once("brute")
		"stump", "graft":
			if what == "graft" and not p.holds.has("stump"):
				p.graft.puts_on_at_once("brute")
			elif p.holds.can_you(p.Holds.USE):
				p.graft.takes(a.Graft.out_of_nothing(a, "brute", ahead(1.4) + Vector3.UP * 0.4))
				await steps(30)
		"lifted", "flies":
			p.flight.kept_out = 0.0
			if p.flight.lifted(-1, p.position + Vector3.UP * 3):
				await steps(40)
				if what == "flies":
					p.flight.sent(p.camera.global_position, p.aim_way())
		"leaps":
			p.guns.assign([a.Guns.make("gravity")])
			p.loadout.equip(0)
			await steps(45)
			p.camera.rotation.x = -1.2
			await steps(8)
			await tap_key("shoot", 4)
			await steps(10)
		"dragged":
			order("die")
			await steps(150)
		"past the floors":
			order("fall")
			await steps(60)
		"landed":
			p.fall.lands(1.0, Vector3.ZERO)
			await steps(6)
		"slope":
			if p.holds.take("slope", Holder.new()):
				p.dragged = Vector3(0, -3, 2)
				var slope_holder = p.holds.on.slope
				create_timer(0.6).timeout.connect(func() -> void:
					if is_instance_valid(p) and p.holds.on.get("slope") == slope_holder:
						p.holds.end("slope"))
		"aim": press("aim", 100)
		"reload":
			p.weapon().ammo = 1
			await tap_key("reload")
		"dodge": await tap_key("dodge")

func happens(what: String) -> void:
	note(what)
	match what:
		"game over": a.game_over()
		"dies":
			p.god = false
			p.safe = -1
			p.health = 1
			for tries in 60:
				p.safe = -1
				p.dodging = 0
				p.hurt(5000, p.position + Vector3.RIGHT, true)
				await steps(10)
				if a.over or dying():
					break
			await steps(400)
		"falls dead":
			var there: Array = p.edge.nearest()
			a.game_over()
			if there:
				p.position = there[0]
			await steps(240)
		"floor":
			order("floor %d" % pick([2, 5, 7, 10, 8]))
			a.timer = INF
			a.to_spawn = 0
			a.alive += 50
		"back":
			order("floor 2")
			await steps(20)
			order("back")
			await steps(200)
		"cleared":
			a.alive = get_node_count_in_group("enemies")
			a.to_spawn = 0
			for e in get_nodes_in_group("enemies"):
				a.slay(e)
			a.floor_cleared()
			await steps(100)
		"climbs on":
			a.alive = get_node_count_in_group("enemies")
			a.to_spawn = 0
			for e in get_nodes_in_group("enemies"):
				a.slay(e)
			a.floor_cleared()
			await steps(150)
			if a.next:
				a.enter_next()
				p.position = a.by_stairs(0, 6.5) + Vector3.UP * (a.floor_y(a.wave) + 0.05)
				a.timer = INF
				a.to_spawn = 0
				a.alive += 50
		"kaboom": a.kaboom()
		"pause":
			pauses()
			await steps(80)
		"slain": a.slay_all()
		"tips":
			order("tip 34")
			await steps(200)
		"crane":
			order("floor 7")
			a.timer = INF
			a.to_spawn = 0
			a.alive += 50
			a.crane.mood = "goes"
			a.crane.t = 9.6
			await steps(60)
			a.crane.gives(0)
			await steps(200)
		"lightning": # out of the Climber's antenna, into the floor under the player
			order("bolt climber")
			await steps(420)
		"doorway": # and the walls around the player
			order("floor 4")
			a.timer = INF
			a.to_spawn = 0
			a.alive += 50
			order("go door")
			for k in 4:
				a.explode(p.position + Vector3(r.randf_range(-2, 2), 1.5, r.randf_range(-2, 2)), 4)
				await steps(12)
		"throw": order("throw")
		"edge": order("edge")
		"rung":
			order("ring %d" % pick([2, 3, 5]))
			await steps(200)
		"quits":
			a.free()
			await steps(3)
			left_behind("quitting")

# --- What this test found, each fault alone ---

# A fresh floor, with nobody there but the player.
func on_floor(n: int) -> void:
	await bare_game()
	a.tower_seed = no_derrick(a, n)
	order("floor %d" % n)
	a.timer = INF
	a.to_spawn = 0
	a.boss_due = false
	a.alive = 0
	await steps(10)
	for e in get_nodes_in_group("enemies"):
		e.free()
	p.god = true

# An enemy leaves the world without having died, whatever took the enemy: the enemy is taken off the count, and the floor ends.
func left_alive() -> void:
	await on_floor(3)
	var some := [dummy(a, ahead(3)), dummy(a, ahead(4)), dummy(a, ahead(5), "necromancer")]
	some[0].queue_free()
	await steps(2)
	check(a.alive == 2, "an enemy that is gone without having died doesn't count any more (%d of 2)" % a.alive)
	some[1].goes_down = true # with nothing left to fall with
	await steps(2)
	check(a.alive == 1, "nor does an enemy that falls past the edge alive (%d of 1)" % a.alive)
	a.slay(some[2])
	await steps(2)
	check(a.alive == 0, "and the dead are only counted once (%d)" % a.alive)
	if a.job:
		a.job.finish(true)
	a.timer = 0.0
	check(await until_so(func() -> bool: return a.next != null, 3), "so the floor is cleared")
	a.free()

# Whatever goes wrong with the counting some day, a floor on which no enemy can be found ends alone.
func nobody_left() -> void:
	await on_floor(3)
	a.rest.risen = true # nothing climbs out of a grave here
	if a.job:
		a.job.finish(true)
	var e = dummy(a, ahead(6))
	a.alive += 2
	a.timer = 0.0
	await steps(int(a.NOBODY * 60) + 30)
	check(a.alive == 1 and a.next == null, "two who are nowhere aren't waited for, but one who's there is (%d)" % a.alive)
	var big = dummy(a, ahead(8)) # dead, and never done with dying
	big.remove_from_group("enemies")
	big.add_to_group("bowing")
	big.set_physics_process(false)
	a.slay(e)
	await steps(int(a.NOBODY * 60) + 60)
	check(a.next == null, "a big enemy takes a long time to die")
	check(await until_so(func() -> bool: return a.next != null, a.BOWS + 8), "but with no enemy left at all the floor is over")
	a.free()

# The player hangs from the edge, a zombie goes over the edge dead, and a necromancer up there wants to raise the zombie on the way down.
func raised_falling() -> void:
	await bare_game()
	p.god = true
	var there: Array = p.edge.nearest()
	p.position = there[0]
	p.edge.goes(there[1], "blow")
	await steps(80)
	var out: Vector3 = there[1].off
	var n = dummy(a, there[0] - out * 7, "necromancer")
	n.health = 100
	n.attack = 99.0
	var e = dummy(a, there[0] - out * 0.2 + out.cross(Vector3.UP) * 3)
	e.health = 1
	e.hurt(50)
	if e.parts.is_empty():
		e.limp()
	a.alive = get_node_count_in_group("enemies")
	e.shove(out * 4 + Vector3.UP * 5)
	var fell := false
	var rose := false
	for i in 600:
		await step()
		if not is_instance_valid(e):
			break
		if e.goes_down:
			fell = true
			n.attack = 0.0
		rose = rose or e.is_in_group("enemies")
	check(fell and not rose and not is_instance_valid(e), "no zombie is raised on the way down to the street")
	a.slay(n)
	a.to_spawn = 0
	a.timer = 0.0
	p.edge.pull_up()
	check(await until_so(func() -> bool: return a.next != null, 12), "and the floor can be finished (%d count, %d are there)" % [a.alive, get_node_count_in_group("enemies")])
	a.free()

# A necromancer with everything to do, in the middle of the chant.
func chanting() -> Node3D:
	await on_floor(8)
	a.alive = 50
	var n = dummy(a, ahead(9), "necromancer")
	n.health = 100
	for k in 14:
		var e = dummy(a, ahead(7) + p.basis.x * (k - 7) * 0.8)
		e.health = 1
		e.hurt(50)
	await until_so(func() -> bool:
		n.attack = minf(n.attack, 0.3)
		return n.casting > 0.5 and not n.revivals.is_empty(), 12)
	return n

# The necromancer is gone in the middle of the chant, or the necromancer's floor is. The zombies up in the air come down again.
func chant_cut_short() -> void:
	var n = await chanting()
	var up: Array = n.revivals.keys()
	check(up.size() > 0 and up.all(func(e: Node3D) -> bool: return e.parts[0].freeze), "the necromancer has %d zombies in the air" % up.size())
	n.queue_free()
	await steps(3)
	check(up.all(func(e: Variant) -> bool: return not is_instance_valid(e) or e.parts.all(func(b: RigidBody3D) -> bool: return not b.freeze)), "without the necromancer the zombies fall")
	a.free()

# The player dies while the necromancer is chanting, and clicks to start again.
func ritual() -> void:
	var n = await chanting()
	p.god = false
	a.game_over()
	await steps(70)
	check(n.casting > 0 and n.revivals.size() > 0, "the player is dead, and the necromancer is still chanting")
	current_scene = a
	a.start_over()
	var veil = a.veil
	await steps(5)
	a = current_scene
	p = a.player
	check(not a.over and a.wave < 2, "and you can start again")
	check(is_instance_valid(veil) and veil.is_inside_tree() and veil.get_child(0).modulate.a == 1, "while the next game is built the last picture stays over the game")
	await steps(90)
	check(a.loaded and not is_instance_valid(veil), "and then the picture is gone")
	a.free()

# You land on one knee, and are taken over the edge at that moment, or off your feet.
func one_knee() -> void:
	for what: String in ["edge", "lifted"]:
		await bare_game()
		p.fall.lands(1.0, Vector3.ZERO)
		await steps(8)
		check(p.fall.planted != null, "on one knee and a fist")
		await into(what)
		await steps(90)
		check(p.fall.planted == null and p.fall.hand == null, "%s: your hand is off the floor" % what)
		if what == "lifted":
			order("throw")
			await steps(60)
		for i in 900:
			await step()
			if p.edge.how == "hangs":
				p.edge.pull_up()
			if i > 120 and p.holds.now().is_empty() and p.fall.how == "" and p.is_on_floor():
				break
		await steps(60)
		check(p.camera.global_position.y - p.position.y > 1.5 and p.fall.hand == null, "and later you stand up straight, with both hands (%.2f m)" % [p.camera.global_position.y - p.position.y])
		a.free()

# One who brought something is cut in two.
func cut_one() -> Node3D:
	order("carry ammo")
	var e = get_nodes_in_group("enemies").filter(func(x: Node3D) -> bool: return x.gear != null)[-1]
	e.rising = 0
	e.vaults = Vector3.ZERO
	e.position = ahead(2.5)
	await steps(3)
	e.health = 10
	e.halve(Vector3.UP * 1.05, Vector3.UP, Vector3.RIGHT, 500, 3.0)
	await until_so(func() -> bool: return e.parts.size() > 0, 2)
	return e

# And lies there in two halves when you come back.
func cut_soldier() -> void:
	await on_floor(2)
	a.alive = 50
	var was = await cut_one()
	for more in 5:
		if was.pieces.size() == was.own: # the zombie was dead before the blade went all the way through the body
			was = await cut_one()
	var e: Node3D = a.memory.lay_body(a.memory.pack_body(was, Vector3.ZERO), Vector3.UP * 30)
	check(e.pieces.size() > e.own and e.pieces.all(func(x: Dictionary) -> bool: return x.get("on", -1) < e.pieces.size()), "in %d pieces, and every piece hangs on a piece that is there" % e.pieces.size())
	a.memory.wake_one(e)
	check(e.is_in_group("bodies"), "and the cut zombie comes loose like any other body")
	order("floor 3")
	await steps(30)
	order("back 2")
	await steps(300)
	check(a.wave == 2 and not is_instance_valid(was), "back on the zombie's floor")
	a.free()

# The same as in a real run: the player climbs on, goes over the edge before the stairs have closed behind the player, and comes in through a window one floor down.
func soldier_below() -> void:
	await on_floor(2)
	a.alive = 50
	await cut_one()
	order("clear")
	await steps(200)
	await climbs()
	a.timer = INF
	a.to_spawn = 0
	a.alive = 50
	await steps(20)
	order("fall")
	for k in 700:
		await step()
		if p.last.how == "falls" and p.last.enters.is_empty():
			Input.action_press("forward")
			Input.action_press("use")
			if k % 20 < 10:
				Input.action_press("melee")
			else:
				Input.action_release("melee")
		else:
			for key: String in ["forward", "use", "melee"]:
				Input.action_release(key)
		if a.wave == 2 or a.over:
			break
	for key: String in ["forward", "use", "melee"]:
		Input.action_release(key)
	await steps(200)
	check(a.wave == 2 and a.is_dark() or a.over, "down with the cut zombie again, or past the window (floor %d)" % a.wave)
	a.free()

# A summoner in the middle of a summoning on a floor that is taken away bit by bit.
func summoner_below() -> void:
	await on_floor(7)
	var s = dummy(a, ahead(6), "summoner")
	for k in 3:
		dummy(a, ahead(4) + p.basis.x * (k - 1))
	await until_so(func() -> bool:
		s.attack = minf(s.attack, 0.1)
		return s.casting > 0.3, 8)
	check(s.casting > 0.3, "the summoner is summoning")
	p.last.sweep_away(a)
	for i in 600:
		if is_instance_valid(s):
			await step()
	check(not is_instance_valid(s) and a.alive == 0, "and then the summoner is gone (%d count)" % a.alive)
	a.free()

# Only the console can cause the next faults: another floor while the tower comes down, and falling with the iron coffin on.
func not_coming_down() -> void:
	await bare_game()
	order("ring 6")
	await steps(200)
	order("floor 4")
	check(a.collapse == null and a.goal != null, "the tower stands again")
	await steps(60)
	p.god = true
	check(await finishes() and a.next != null, "and that floor can be finished")
	await into("suit")
	order("fall")
	await steps(60)
	check(p.suit == null or p.edge.how == "", "nobody falls out of the iron coffin")
	a.free()

# F at the gunsmith's bench again and again: both hands are taken there, too, and the player once pulled a parasite off the face that wasn't there.
func taps_at_the_bench() -> void:
	await bare_game()
	await into("bench")
	check(p.holds.has("bench"), "the player's gun lies on the bench")
	a.heard.clear()
	for i in 20:
		await tap_key("use", 1)
	check(p.stab.how == "" and p.grip == 0 and "squirm" not in a.heard, "and however fast the player taps F, no parasite and no knife comes (%.2f)" % p.grip)
	a.free()

# A floor in the dark, out in the open: the wall with the last lamp comes down, and no light is left in the air.
func last_lamp_falls() -> void:
	await on_floor(2)
	order("floor 3")
	await steps(30)
	order("back 2")
	await until_so(func() -> bool: return a.is_dark() and a.level.has_meta("dressed") and get_node_count_in_group("last_lamps") > 0, 10)
	await steps(20)
	var lamp: Node3D = get_first_node_in_group("last_lamps")
	check(lamp != null and lamp.hangs.call(), "one lamp still hangs in the dark")
	if lamp:
		var near: Vector2i = a.cell_of(lamp.global_position)
		for x in range(-1, 2):
			for z in range(-1, 2):
				var cell := near + Vector2i(x, z)
				if a.holes.kind(cell):
					a.holes.falls(cell, Vector3.LEFT)
				elif a.shell and cell in a.shell.covered:
					a.shell.drop(cell, Vector3.DOWN)
		await steps(10)
		check(lamp.dead or not is_instance_valid(lamp), "the lamp goes out as soon as the wall or the ceiling is gone")
	a.free()

class Ears extends Logger: # what the engine complains about
	var heard: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, what: String, why: String, _editor: bool, _kind: int, _traces: Array[ScriptBacktrace]) -> void:
		heard.append(why if why else what)

# The player presses T and NEXT in the middle of a blow, and the next game begins. What was still to come of the blow goes with the old game, or the app ends.
func starts_anew() -> void:
	for what: String in ["club", "throat", "arrow"]:
		await bare_game()
		if what == "arrow":
			p.guns.assign([a.Guns.make("bow")])
			p.loadout.equip(0)
			await steps(40)
		await into("throat" if what == "arrow" else what)
		check(p.holds.has("throat") or p.holds.has("club"), "%s: something is in the left hand" % what)
		await steps(30)
		var ears := Ears.new()
		OS.add_logger(ears)
		await tap_key("shoot" if what == "arrow" else "melee", 1)
		a.free()
		await steps(90)
		OS.remove_logger(ears)
		check(ears.heard.is_empty(), "%s: nothing happens after the game is gone %s" % [what, ears.heard.slice(0, 3)])
