extends VBoxContainer
# Cheats for testing. ` opens it. Also runs from the page address: ?cmd=god;give grav 2;money 50000

const Guns := preload("res://game/guns.gd")
const Shop := preload("res://game/shop.gd")
const Enemy := preload("res://game/enemy.gd")
const Sfx := preload("res://game/sfx.gd")
const HELP := """god                 can't die (again to turn off)
give <gun> [0-2]    replaces the gun in your hands; number is Pack-a-Punch level
give drone          a gun drone for 3 or 4. Or: give kamikaze, give apache, give mech
pap [0-2]           Pack-a-Punch the gun in your hands
money [amount]      10000 if you don't say
health [amount]     heals you, or adds this much, even past your most
ammo                endless ammo (again to turn off)
perk <name|all>
box [rag, rounds, steel, wonder, machine, hair, wet, warm, breath or whole]
                    to the mystery box, and that's what moves in there next
carry <what>        somebody comes who has it on him: bomb, ammo or axe
drop <what>         puts it in front of you: nuke (the warhead), ammo or axe
spawn <zombie> [how many]   spawn heap 14: one, made of 14 pieces
arm <whose>         one that came off, in front of you: arm brute, arm runner
floor <number>      go straight to a floor. 7 hangs from a crane
back [number]       a floor you've been on, as you left it, in the dark. The one below if you don't say
tip [degrees]       the floor leans the way you look, 14 if you don't say. 0 is level again
kill                kills every zombie
thrown [how many]   so many of those you threw off are on their way back up
clear               finishes this floor, so you can see the coffins
die                 they get you: dragged by the ankle
fall                your hand comes off the edge
edge [1|-1]         throws you over the nearest edge, on a rig also of the walkways
tide                they come now, from one side. Or: feint, runners, crawlers, brute, bell, last, above (who waits over the stairs)
throw               hangs you on a friend's gravity gun, though nobody's there. Once more and you fly where you look
ring [number]       the way down, from that floor. 5 if you don't say
bolt [near|glow]    lightning: into a tower, down on your own roof, or only behind the clouds
sky <weather>       clear, rain, storm, mist, snow or ember
sound <name>        plays a sound
quality [0-3]       how much is drawn, 3 is everything. auto if you don't say
haunt <lamp, door, rise, roof, sky, slap, hold, dark, knock or off>   what somebody with a phone could do to you. haunt invite: the code
Names can be shortened: give grav. Tab fills them in."""
const DROPS := {nuke = {what = "bomb", name = "A warhead"}, ammo = {what = "ammo", name = "Belts and a crate"}, axe = {what = "axe", name = "An axe"}}
const COMMANDS := ["god", "give", "pap", "money", "health", "ammo", "perk", "box", "carry", "drop", "spawn", "arm", "floor", "back", "tip", "kill", "thrown", "clear", "tide", "feint", "runners", "crawlers", "brute", "bell", "last", "above", "die", "fall", "edge", "ring", "throw", "bolt", "sky", "sound", "haunt", "quality", "help"]

var arena: Node3D
var out := Label.new()
var entry := LineEdit.new()
var past: Array[String] = []
var hint := Label.new() # what you could be typing
var cycle: Array[String] = [] # whole lines Tab goes through
var turn := 0

# A few steps ahead of you, or to one side if there's no room, and never on top of another drop.
func before_you() -> Vector3:
	var p = arena.player
	var ahead: Vector3 = -p.basis.z
	for k in 16:
		var way := ahead.rotated(Vector3.UP, (k + 1) / 2 * 0.4 * (1 if k % 2 else -1))
		for far: float in [4.0, 3.0, 2.2]: # any nearer and you'd have it already
			var at: Vector3 = p.position + way * far
			var from: Vector3 = p.position + Vector3.UP * 0.6
			if arena.map.get(arena.cell_of(at), " ") not in "# c" and not arena.ray(from, from + way * (far + 0.4), arena.WORLD) \
					and arena.carriers.loose.values().all(func(d: Node3D) -> bool: return d.position.distance_to(at + Vector3.UP) > 2.2):
				return at
	return p.position

func _ready() -> void:
	visible = false
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.8)
	back.set_content_margin_all(12)
	out.add_theme_stylebox_override("normal", back)
	out.add_theme_font_size_override("font_size", 18)
	out.text = "Type help for commands. ` closes this."
	entry.add_theme_font_size_override("font_size", 22)
	entry.keep_editing_on_text_submit = true
	entry.text_submitted.connect(submit)
	entry.text_changed.connect(suggest)
	hint.add_theme_stylebox_override("normal", back)
	hint.add_theme_font_size_override("font_size", 18)
	hint.modulate = Color("ffd84a")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(out)
	add_child(entry)
	add_child(hint)

func toggle() -> void:
	visible = not visible
	if visible:
		entry.clear()
		suggest("")
		entry.grab_focus()
		entry.edit()
	else:
		entry.release_focus()

func _input(event: InputEvent) -> void:
	if not visible or event is not InputEventKey or not event.pressed:
		return
	if event.keycode == KEY_UP and past:
		put(past[-1])
		suggest(entry.text)
	elif event.keycode == KEY_TAB:
		complete()
	else:
		return
	get_viewport().set_input_as_handled()

func put(line: String) -> void:
	entry.text = line
	entry.caret_column = line.length()

# The names a command takes.
func names(command: String) -> Array:
	match command:
		"give": return Guns.ALL.keys() + Shop.Kit.ALL.keys() + Guns.FITS.keys()
		"perk": return ["all"] + Shop.PERKS.keys()
		"box": return arena.Player.Reach.DARES
		"carry": return arena.Carrier.ALL
		"drop": return DROPS.keys()
		"spawn": return Enemy.KINDS.keys() + Enemy.FLIERS.keys() + Enemy.GIANTS.keys()
		"sound": return Sfx.all.keys()
		"bolt": return ["near", "glow"]
		"sky": return arena.City.WEATHER.keys()
		"haunt": return ["invite", "off"] + arena.Haunt.DEEDS
		"arm": return arena.Graft.WAYS.keys() + ["walker"]
	return []

# Shows what the last word could be, best matches first.
func suggest(line: String) -> void:
	var words := line.to_lower().split(" ")
	var typed := words[-1]
	var pool: Array = COMMANDS if words.size() == 1 else names(words[0]) if words.size() == 2 else []
	var found := pool.filter(func(n: String) -> bool: return n.begins_with(typed))
	found += pool.filter(func(n: String) -> bool: return typed in n and n not in found)
	hint.text = "   ".join(found)
	hint.visible = not found.is_empty()
	cycle.clear()
	turn = 0
	for n: String in found:
		cycle.append(line.left(line.length() - typed.length()) + n)

func complete() -> void:
	if cycle.is_empty():
		return
	put(cycle[turn % cycle.size()])
	turn += 1
	if cycle.size() == 1 and names(entry.text): # go on to its names
		put(entry.text + " ")
		suggest(entry.text)

func submit(line: String) -> void:
	entry.clear()
	suggest("")
	if line.strip_edges():
		past.append(line)
		out.text = "> %s\n%s" % [line, run(line)]

# Does what it says and returns what to show.
func run(line: String) -> String:
	var words := line.to_lower().split(" ", false)
	if words.is_empty():
		return ""
	var p = arena.player
	var arg := words[1] if words.size() > 1 else ""
	var number := int(words[-1]) if words.size() > 1 and words[-1].is_valid_int() else -1
	match words[0]:
		"help":
			return HELP
		"echo": # the web test looks for this
			print(arg)
			return arg
		"quality":
			arena.quality.force(number if number >= 0 else -1)
			return "%s, that's %d now" % [arena.quality.says(), arena.Quality.level]
		"god":
			p.god = not p.god
			return "God mode " + ("on" if p.god else "off")
		"ammo":
			p.endless = not p.endless
			p.fill(p.weapon())
			return "Endless ammo " + ("on" if p.endless else "off")
		"money":
			arena.cash += number if number >= 0 else 10000
			return "You have $%d" % arena.cash
		"health":
			p.health = p.health + number if number > 0 else p.max_health
			p.max_health = maxi(p.max_health, p.health)
			return "You have %d health" % p.health
		"give":
			var thing := find(arg, Shop.Kit.ALL)
			if thing and not find(arg, Guns.ALL):
				p.kit.add(thing)
				return "%s, on %s" % [Shop.Kit.ALL[thing].name, " and ".join(range(2).filter(func(i: int) -> bool: return p.kit.have[i] != "").map(func(i: int) -> String: return str(i + 3)))]
			var fit := find(arg, Guns.FITS)
			if fit and not find(arg, Guns.ALL):
				if not p.owned(Guns.FITS[fit].gun):
					p.take(Guns.FITS[fit].gun)
				p.fit(fit)
				return "%s, on your %s" % [Guns.FITS[fit].name, p.weapon().stats.name]
			var id := find(arg, Guns.ALL)
			if not id:
				return "Which gun? " + ", ".join(Guns.ALL.keys())
			p.take(id, clampi(number, 0, Guns.MAX_LEVEL))
			return "You have the " + p.weapon().stats.name
		"pap":
			p.guns[p.slot] = Guns.make(p.weapon().id, clampi(number, 0, Guns.MAX_LEVEL) if number >= 0 else mini(p.weapon().level + 1, Guns.MAX_LEVEL), p.weapon().get("fit", ""))
			p.equip(p.slot)
			return "You have the " + p.weapon().stats.name
		"perk":
			var wanted: Array = Shop.PERKS.keys() if arg == "all" else [find(arg, Shop.PERKS)]
			if not wanted[0]:
				return "Which perk? all, " + ", ".join(Shop.PERKS.keys())
			for id: String in wanted:
				if id not in p.perks:
					p.add_perk(id)
			return "Perks: " + ", ".join(p.perks)
		"box":
			if arena.next:
				return "Not while the stairs are open"
			var it: Node3D = arena.mystery()
			if not it:
				it = arena.stand("box", "", arena.level.to_local(before_you()), p.rotation.y, 0.0)
				it.position.y = 0
			p.position = it.to_global(Vector3(0.3, 0.05, 1.35))
			p.rotation.y = it.global_rotation.y
			p.camera.rotation.x = -0.4
			arena.cash = maxi(arena.cash, Shop.BOX_PRICE)
			p.reach.dare = arg if arg in arena.Player.Reach.DARES else ""
			return "Hold F" if not arg or p.reach.dare else "What? " + ", ".join(arena.Player.Reach.DARES)
		"drop":
			var id := find(arg, DROPS)
			if not id:
				return "Drop what? " + ", ".join(DROPS.keys())
			var on_its_side := Transform3D(Basis(Vector3.BACK, PI / 2 * 0.9).rotated(Vector3.UP, p.rotation.y), before_you() + Vector3.UP * 1.1)
			arena.carriers.lays(DROPS[id].what, on_its_side, Vector3.ZERO)
			return DROPS[id].name + ", in front of you"
		"carry":
			var id := find(arg, arena.Carrier.WHO)
			if not id:
				return "Who should come? " + ", ".join(arena.Carrier.ALL)
			if arena.next:
				return "Not while the stairs are open"
			arena.carriers.asked = id
			arena.spawn_enemy()
			return {bomb = "He has a warhead on his back", ammo = "He's hung with belts", axe = "There's an axe in his skull"}[id] + ", and he's coming"
		"spawn":
			var id := find(arg, Enemy.KINDS.merged(Enemy.FLIERS).merged(Enemy.GIANTS))
			if not id:
				return "Which zombie? " + ", ".join(names("spawn"))
			if arena.next:
				return "Not while the stairs are open"
			var count := clampi(number, 1, 50)
			if id == "heap": # one, made of so many
				arena.rest.out_of_nothing(count if number > 0 else randi_range(11, 17))
				return "What you shot off"
			for i in count:
				arena.spawn_enemy(id)
			return "%d %s" % [count, id]
		"arm":
			var id := find(arg, Enemy.KINDS) if arg else "brute"
			if id not in names("arm"):
				return "Whose arm? " + ", ".join(names("arm"))
			arena.Graft.out_of_nothing(arena, id, before_you() + Vector3.UP * 0.6)
			return "An arm, in front of you. F takes it"
		"floor":
			if number < 1:
				return "Which floor?"
			if arena.collapse and arena.collapse.how != "run":
				return "There's nothing left of them"
			arena.go_to_floor(number)
			return "Floor %d" % number
		"back":
			var to: int = number if number > 0 else arena.wave - 1
			if arena.coop or to not in arena.memory.notes and to != arena.wave:
				return "Not with friends" if arena.coop else "You haven't been there in this run, or too long ago"
			if arena.collapse and arena.collapse.how != "run":
				return "There's nothing left of them"
			arena.go_back(to)
			return "Floor %d, as you left it" % to
		"tip":
			var degrees := number if number >= 0 else 14
			if arena.shell:
				return "Only where you see the sky"
			if arena.crane:
				arena.crane.leans = [-p.basis.z, degrees] if degrees else []
			arena.lean.to(-p.basis.z, degrees)
			return "It leans %d degrees" % degrees if degrees else "It levels out"
		"bolt":
			match arg:
				"glow": arena.city.bolt.glow()
				"near":
					var rod: Variant = arena.city.bolt.rod()
					arena.city.bolt.home(rod if rod != null else before_you() + Vector3.UP * 0.1)
				_: arena.city.lightning()
			return "It strikes"
		"sky":
			var wanted := find(arg, arena.City.WEATHER)
			if not wanted:
				return "Which one? " + ", ".join(arena.City.WEATHER.keys())
			arena.city.turn_to(wanted)
			for key: String in arena.city.want:
				arena.city.now[key] = Color(arena.city.want[key]) if arena.city.want[key] is String else arena.city.want[key]
			return "It's " + wanted
		"sound":
			if arg not in Sfx.all:
				return "Which sound? " + ", ".join(Sfx.all.keys())
			var out := AudioStreamPlayer.new()
			var sample := Sfx.pick(arg)
			if sample.loop_mode != AudioStreamWAV.LOOP_DISABLED:
				sample = sample.duplicate()
				sample.loop_mode = AudioStreamWAV.LOOP_DISABLED
			out.stream = sample
			out.volume_db = Sfx.LEVELS.get(arg, 0.0)
			out.bus = Sfx.bus(arg)
			add_child(out)
			out.process_mode = PROCESS_MODE_ALWAYS
			out.finished.connect(out.queue_free)
			out.play()
			return arg
		"haunt": # rise is steam on a rig, and roof is sky where there's no ceiling
			if arg == "invite":
				arena.Haunt.invite(arena)
				return arena.Haunt.Phone.us.page
			if arg == "off":
				arena.Haunt.of(arena).throw_out()
				return "Gone"
			return "Look out" if arena.Haunt.of(arena).try_out(arg) else "Not here. One of: " + ", ".join(names("haunt"))
		"kill":
			arena.slay_all()
			return "Done"
		"thrown":
			arena.debt.owe(clampi(number, 1, arena.debt.MOST))
			return "%d on the wall. Lean over the edge. They arrive %s" % [arena.debt.climbing.size(), "once only a few are left here" if arena.debt.left == 0 else "in %d floors" % arena.debt.left]
		"die": # as if the next blow had killed you
			if p.last.how or p.edge.how or p.down or p.suit:
				return "Not now"
			var by: Array = arena.near(p.position, 12)
			p.done_for(by[0].position if by else p.position - p.basis.z)
			return "They've got you"
		"fall": # past your own floors
			if p.edge.how != "hangs" and not p.suit:
				run("edge")
			if p.suit or not p.edge.how:
				return "Not now"
			p.edge.how = "hangs"
			p.edge.lets_go()
			return "Down"
		"edge": # over it, wherever that is
			var there: Array = p.edge.nearest(int(arg))
			if not there or p.edge.how:
				return "Not now"
			p.position = there[0]
			p.edge.goes(there[1], "blow")
			return "Hold on"
		"throw":
			if p.flight.how == "lifted":
				p.flight.sent(p.camera.global_position, p.aim_way())
				return "Off you go"
			p.flight.kept_out = 0.0
			return "Again, and you fly where you look" if p.flight.lifted(-1, p.position + Vector3.UP * 3.4) else "Not now"
		"ring":
			if arena.coop or arena.collapse:
				return "Not now"
			arena.Toll.from_here(arena, number if number > 0 else 5)
			return "Run"
		"clear":
			if arena.next:
				return "It's clear already"
			arena.to_spawn = 0
			arena.wave = maxi(arena.wave, 1)
			arena.slay_all()
			if not arena.next: # there was nobody left to die
				arena.floor_cleared()
			return "Cleared. Go to the stairs"
		"tide", "feint", "runners", "crawlers", "brute", "bell", "last", "above":
			return arena.rush.cheat(words[0])
	return "No such command. Type help."

# The first name that starts with, or else contains, what was typed.
func find(typed: String, names: Dictionary) -> String:
	if typed:
		for id: String in names:
			if id.begins_with(typed):
				return id
		for id: String in names:
			if typed in id or typed in str(names[id].get("name", "")).to_lower():
				return id
	return ""
