extends VBoxContainer
# Cheats for testing. ` opens the console. Also runs from the command line: Gravescraper -- "--cmd=god;give grav 2;money 50000"

const Guns := preload("res://game/guns.gd")
const Shop := preload("res://game/shop.gd")
const Enemy := preload("res://game/enemy.gd")
const Sfx := preload("res://game/sfx.gd")
const HELP := """god                 can't die (again to turn off)
give <gun> [0-2]    replaces the gun in your hands; number is Pack-a-Punch level
give drone          a gun drone for 3 or 4. Or: give kamikaze, give apache, give mech
pap [0-2]           Pack-a-Punch the gun in your hands
money [amount]      10000 if you don't say
health [amount]     heals you, or adds this much, even past your most. health -90 leaves next to nothing
ammo                endless ammo (again to turn off)
perk <name|all>
box [rag, rounds, steel, wonder, machine, hair, wet, warm, breath or whole]
                    to the mystery box. The next player who reaches in finds that
carry <what>        an enemy comes who wears a bomb, ammo or an axe
drop <what>         puts loot in front of you: nuke (the warhead), ammo or axe
spawn <enemy> [how many]   spawn heap 14: one, made of 14 pieces
arm <whose>         an arm that came off, in front of you: arm brute, arm runner. arm necromancer: the necromancer's staff
floor <number>      go straight to a floor. 7 hangs from a crane
back [number]       a floor you've been on, just as you left that floor, in the dark. The floor below if you don't say
tip [degrees]       the floor leans the way you look, 14 if you don't say. 0 is level again
raise               three friendly zombies, as with the necromancer's staff
kill                kills every zombie
thrown [how many]   so many of the enemies you threw off climb back up
see                 every enemy, through walls, and what the floor still waits for (again to turn off)
clear               finishes this floor, so you can see the coffins
die                 an enemy drags you away by the ankle
fall                your hand comes off the edge
edge [1|-1]         throws you over the nearest edge, on a rig also of the walkways
tide                a crowd of enemies comes now, from one side. Or: feint, runners, crawlers, brute, horde, bell, last, above (enemies over the stairs)
throw               hangs you on a friend's gravity gun, though nobody's there. Once more and you fly where you look
ring [number]       the way down, from that floor. 5 if you don't say
bolt [near|sky|glow] lightning: into a tower, down on your own roof, across the sky, or only behind the clouds
topple              the skyscraper beside the tower falls past the floor, once in a run
burn                sets fire to what the player looks at, or to whatever burns near there
shock [seconds]     what a generator does to every enemy near the generator when the generator starts. With no enemy here, some enemies come for the generator
sky <weather>       clear, rain, storm, mist, snow, ember, or star for a shooting star
sound <name>        plays a sound
address <1.2.3.4>    where friends find you on the internet, when you have opened a port for the game yourself. 1.2.3.4:5678 for another port than the game's
haunt <lamp, door, rise, roof, sky, slap, hold, dark, knock or off>   what a friend with a phone could do to you. haunt invite: the code
Names can be shortened: give grav. Tab fills in the names."""
const DROPS := {nuke = {what = "bomb", name = "A warhead"}, ammo = {what = "ammo", name = "Belts and a crate"}, axe = {what = "axe", name = "An axe"}}
const COMMANDS := ["god", "give", "pap", "money", "health", "ammo", "perk", "box", "carry", "drop", "spawn", "arm", "floor", "back", "tip", "raise", "kill", "thrown", "see", "clear", "tide", "feint", "runners", "crawlers", "brute", "horde", "bell", "last", "above", "die", "fall", "edge", "ring", "throw", "bolt", "topple", "burn", "shock", "sky", "sound", "haunt", "address", "help"]

var arena: Node3D
var out := Label.new()
var entry := LineEdit.new()
var past: Array[String] = []
var hint := Label.new() # what you could be typing
var cycle: Array[String] = [] # whole lines Tab goes through
var turn := 0
var seer: Seer # while `see` is on

# A few steps ahead of you, or to one side if there's no room, and never on top of another drop.
func before_you() -> Vector3:
	var p = arena.player
	var ahead: Vector3 = -p.basis.z
	for k in 16:
		var way := ahead.rotated(Vector3.UP, (k + 1) / 2 * 0.4 * (1 if k % 2 else -1))
		for far: float in [4.0, 3.0, 2.2]: # any nearer and the player would have the find already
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
		"bolt": return ["near", "sky", "glow"]
		"sky": return arena.City.WEATHER.keys() + ["star"]
		"haunt": return ["invite", "off"] + arena.Haunt.DEEDS
		"arm": return arena.Graft.WAYS.keys() + arena.Graft.Club.KINDS + ["gargoyle"]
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
	if cycle.size() == 1 and names(entry.text): # go on to the command's names
		put(entry.text + " ")
		suggest(entry.text)

func submit(line: String) -> void:
	entry.clear()
	suggest("")
	if line.strip_edges():
		past.append(line)
		out.text = "> %s\n%s" % [line, "\n".join(PackedStringArray(Array(line.split(";", false)).map(run)))]

# Does what the line says and returns what to show.
func run(line: String) -> String:
	var words := line.to_lower().split(" ", false)
	if words.is_empty():
		return ""
	var arg := words[1] if words.size() > 1 else ""
	var number := int(words[-1]) if words.size() > 1 and words[-1].is_valid_int() else -1
	match words[0]:
		"help": return HELP
		"god": return do_god()
		"ammo": return do_ammo()
		"money": return do_money(number)
		"health": return do_health(arg)
		"give": return do_give(arg, number)
		"pap": return do_pap(number)
		"perk": return do_perk(arg)
		"box": return do_box(arg)
		"drop": return do_drop(arg)
		"carry": return do_carry(arg)
		"spawn": return do_spawn(arg, number)
		"raise": return do_raise()
		"arm": return do_arm(arg)
		"floor": return do_floor(number)
		"back": return do_back(number)
		"tip": return do_tip(number)
		"burn": return do_burn()
		"topple": return "The skyscraper leans, and falls in some ten seconds" if arena.city.topple.goes() else "The skyscraper has fallen already."
		"bolt": return do_bolt(arg)
		"shock": return do_shock(number)
		"sky": return do_sky(arg)
		"sound": return do_sound(arg)
		"haunt": return do_haunt(arg)
		"address": return do_address(arg)
		"kill": return do_kill()
		"thrown": return do_thrown(number)
		"die": return do_die()
		"fall": return do_fall()
		"edge": return do_edge(arg)
		"throw": return do_throw()
		"ring": return do_ring(number)
		"see": return do_see()
		"clear": return do_clear()
		"tide", "feint", "runners", "crawlers", "brute", "horde", "bell", "last", "above": return arena.rush.cheat(words[0])
	return "No such command. Type help."

func do_god() -> String:
	var p = arena.player
	p.god = not p.god
	return "God mode " + ("on" if p.god else "off")

func do_ammo() -> String:
	var p = arena.player
	p.endless = not p.endless
	p.loadout.fill(p.weapon())
	return "Endless ammo " + ("on" if p.endless else "off")

func do_money(number: int) -> String:
	arena.cash += number if number >= 0 else 10000
	return "You have $%d" % arena.cash

func do_health(arg: String) -> String:
	var p = arena.player
	p.health = maxi(p.health + int(arg), 1) if arg.is_valid_int() else p.max_health
	p.max_health = maxi(p.max_health, p.health)
	return "You have %d health" % p.health

func do_give(arg: String, number: int) -> String:
	var p = arena.player
	var thing := find(arg, Shop.Kit.ALL)
	if thing and not find(arg, Guns.ALL):
		p.kit.add(thing)
		return "%s, on %s" % [Shop.Kit.ALL[thing].name, " and ".join(range(2).filter(func(i: int) -> bool: return p.kit.have[i] != "").map(func(i: int) -> String: return str(i + 3)))]
	var fit := find(arg, Guns.FITS)
	if fit and not find(arg, Guns.ALL):
		if not p.loadout.owned(Guns.FITS[fit].gun):
			p.loadout.take(Guns.FITS[fit].gun)
		p.loadout.fit(fit)
		return "%s, on your %s" % [Guns.FITS[fit].name, p.weapon().stats.name]
	var parts := {} # the parts of the gun in the player's hands, without the gun's name
	for id: String in Guns.Extras.Sets.of(p.weapon().id):
		parts[id.trim_prefix(p.weapon().id + "_")] = Guns.Extras.ALL[id]
	var part := find(arg, parts)
	if part and not find(arg, Guns.ALL):
		p.loadout.add_extra(p.weapon().id + "_" + part)
		return "%s, on your %s" % [parts[part].name, p.weapon().stats.name]
	var id := find(arg, Guns.ALL)
	if not id:
		return "Which gun? " + ", ".join(Guns.ALL.keys())
	p.loadout.take(id, clampi(number, 0, Guns.MAX_LEVEL))
	return "You have the " + p.weapon().stats.name

func do_pap(number: int) -> String:
	var p = arena.player
	p.guns[p.slot] = Guns.make(p.weapon().id, clampi(number, 0, Guns.MAX_LEVEL) if number >= 0 else mini(p.weapon().level + 1, Guns.MAX_LEVEL), p.weapon().get("fit", ""), p.weapon().get("extras", {}))
	p.loadout.equip(p.slot)
	return "You have the " + p.weapon().stats.name

func do_perk(arg: String) -> String:
	var p = arena.player
	var wanted: Array = Shop.PERKS.keys() if arg == "all" else [find(arg, Shop.PERKS)]
	if not wanted[0]:
		return "Which perk? all, " + ", ".join(Shop.PERKS.keys())
	for id: String in wanted:
		if id not in p.perks:
			p.add_perk(id)
	return "Perks: " + ", ".join(p.perks)

func do_box(arg: String) -> String:
	var p = arena.player
	if arena.next:
		return "Not while the stairs are open"
	var mystery_box: Node3D = arena.mystery()
	if not mystery_box:
		mystery_box = arena.yard.stand("box", "", arena.level.to_local(before_you()), p.rotation.y, 0.0)
		mystery_box.position.y = 0
	p.position = mystery_box.to_global(Vector3(0.3, 0.05, 1.35))
	p.rotation.y = mystery_box.global_rotation.y
	p.camera.rotation.x = -0.4
	arena.cash = maxi(arena.cash, Shop.BOX_PRICE)
	p.reach.dare = arg if arg in arena.Player.Reach.DARES else ""
	return "Hold F" if not arg or p.reach.dare else "What? " + ", ".join(arena.Player.Reach.DARES)

func do_drop(arg: String) -> String:
	var p = arena.player
	var id := find(arg, DROPS)
	if not id:
		return "Drop what? " + ", ".join(DROPS.keys())
	var sideways := Transform3D(Basis(Vector3.BACK, PI / 2 * 0.9).rotated(Vector3.UP, p.rotation.y), before_you() + Vector3.UP * 1.1)
	arena.carriers.lays(DROPS[id].what, sideways, Vector3.ZERO)
	return DROPS[id].name + ", in front of you"

func do_carry(arg: String) -> String:
	var id := find(arg, arena.Carrier.WHO)
	if not id:
		return "Who should come? " + ", ".join(arena.Carrier.ALL)
	if arena.next:
		return "Not while the stairs are open"
	arena.carriers.asked = id
	arena.spawn_enemy()
	return {bomb = "An enemy with a warhead on the back", ammo = "An enemy hung with ammo belts", axe = "An enemy with an axe in the skull"}[id] + " is coming"

func do_spawn(arg: String, number: int) -> String:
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

func do_raise() -> String:
	var p = arena.player
	arena.Feud.raises(arena, func() -> Vector3: return p.camera.global_transform * Vector3(-0.3, 0.1, -0.9))
	return "Three on your side"

func do_arm(arg: String) -> String:
	var p = arena.player
	var id := find(arg, Enemy.KINDS) if arg else "brute"
	if id not in names("arm"):
		return "Whose arm? " + ", ".join(names("arm"))
	if id == "necromancer":
		p.grabs.Staff.out_of_nothing(arena, before_you() + Vector3.UP * 0.8)
		return "The necromancer's hand and staff, in front of you. F takes the staff, V raises three friendly zombies"
	arena.Graft.out_of_nothing(arena, id, before_you() + Vector3.UP * 0.6)
	return "An arm, in front of you. F takes the arm"

func do_floor(number: int) -> String:
	if number < 1:
		return "Which floor?"
	if arena.collapse and arena.collapse.how != "run":
		return "That floor has collapsed"
	arena.go_to_floor(number)
	return "Floor %d" % number

func do_back(number: int) -> String:
	var to: int = number if number > 0 else arena.wave - 1
	if arena.coop or to not in arena.memory.notes and to != arena.wave:
		return "Not with friends" if arena.coop else "You haven't been there in this run, or too long ago"
	if arena.collapse and arena.collapse.how != "run":
		return "That floor has collapsed"
	arena.go_back(to)
	return "Floor %d, as you left that floor" % to

func do_tip(number: int) -> String:
	var p = arena.player
	var degrees := number if number >= 0 else 14
	if arena.shell:
		return "Only where you see the sky"
	if arena.crane:
		arena.crane.leans = [-p.basis.z, degrees] if degrees else []
	arena.lean.to(-p.basis.z, degrees)
	return "The floor leans %d degrees" % degrees if degrees else "The floor levels out"

# What the player looks at, or whatever burns near there.
func do_burn() -> String:
	var p = arena.player
	var from: Vector3 = p.camera.global_position
	var hit: Dictionary = arena.ray(from, from + p.aim_way() * 60, arena.SOLID)
	var at: Vector3 = hit.position if hit else p.position
	arena.blaze.heat(at, 1.2)
	if not arena.blaze.cells:
		arena.blaze.heat(at, 7.0)
	return "%d on fire" % arena.blaze.cells.size() if arena.blaze.cells else "Nothing there burns"

func do_bolt(arg: String) -> String:
	match arg:
		"glow": arena.city.bolt.glow()
		"sky": arena.city.bolt.crawl()
		"near":
			var rod: Variant = arena.city.bolt.rod()
			arena.city.bolt.home(rod if rod != null else before_you() + Vector3.UP * 0.1)
		_: arena.city.lightning()
	return "Lightning strikes"

func do_shock(number: int) -> String:
	var p = arena.player
	var at := before_you()
	if arena.near(at, 9).is_empty() and not arena.coop and not arena.next:
		for k in 9: # some of every kind, all round the generator
			var kind: String = ["walker", "runner", "walker", "spitter", "walker", "host", "runner", "walker", "brute"][k]
			var before := get_tree().get_nodes_in_group("enemies")
			arena.spawn_enemy(kind)
			for e: Node3D in get_tree().get_nodes_in_group("enemies"):
				var there: Vector3 = at + p.basis * Vector3([-1.5, 1.4, 0.2, -3.0, 2.9, -0.9, 1.0, -2.2, 3.6][k], 0, [-1.0, -0.8, -1.9, -2.2, -2.4, -3.3, -3.6, -4.3, -4.6][k])
				if e not in before and not e.parts and arena.map.get(arena.cell_of(there), " ") == ".":
					e.unearth()
					e.vaults = Vector3.ZERO
					e.position = Vector3(there.x, p.position.y, there.z)
					e.ground = p.position.y
					e.rotation.y = p.rotation.y + PI
	arena.shock.discharge(at + Vector3.UP * 1.4, float(number) if number > 0 else arena.Shock.LASTS)
	return "Run"

func do_sky(arg: String) -> String:
	if arg == "star":
		arena.city.shooting_star()
		return "Look up"
	var wanted := find(arg, arena.City.WEATHER)
	if not wanted:
		return "Which one? " + ", ".join(arena.City.WEATHER.keys())
	arena.city.turn_to(wanted)
	for key: String in arena.city.want:
		arena.city.now[key] = Color(arena.city.want[key]) if arena.city.want[key] is String else arena.city.want[key]
	return "The weather is " + wanted

func do_sound(arg: String) -> String:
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

# What a friend with a phone could do. Rise is steam on a rig, and roof is sky where there's no ceiling.
func do_haunt(arg: String) -> String:
	if arg == "invite":
		return arena.Haunt.Phone.us.page() if arena.Haunt.invite(arena) else "This computer is in no network"
	if arg == "off":
		arena.Haunt.of(arena).throw_out()
		return "Gone"
	return "Look out" if arena.Haunt.of(arena).try_out(arg) else "Not here. One of: " + ", ".join(names("haunt"))

func do_address(arg: String) -> String:
	var Host = arena.Net.Host
	if not arg.get_slice(":", 0).is_valid_ip_address() or ":" in arg and int(arg.get_slice(":", 1)) not in range(1, 65536):
		return "Which address?"
	Host.by_hand = arg
	if Host.us:
		arena.copy_code()
	return "The code says %s now. There, the router has to lead friends to port %d of this computer%s" % [arg, Host.us.port if Host.us else Host.Door.PORT, ". The new code is copied" if Host.us else ""]

func do_kill() -> String:
	arena.slay_all()
	return "Done"

func do_thrown(number: int) -> String:
	arena.debt.owe(clampi(number, 1, arena.debt.MOST))
	return "%d on the wall. Lean over the edge. The enemies arrive %s" % [arena.debt.climbing.size(), "once only a few are left here" if arena.debt.left == 0 else "in %d floors" % arena.debt.left]

# As if the next blow had killed the player.
func do_die() -> String:
	var p = arena.player
	if p.last.how or p.edge.how or p.down or p.suit:
		return "Not now"
	var by: Array = arena.near(p.position, 12)
	p.done_for(by[0].position if by else p.position - p.basis.z)
	return "The dead have you"

# Past the player's own floors.
func do_fall() -> String:
	var p = arena.player
	if p.edge.how != "hangs" and not p.suit:
		run("edge")
	if p.suit or not p.edge.how:
		return "Not now"
	p.edge.how = "hangs"
	p.edge.lets_go()
	return "Down"

# Over the edge, wherever the edge is.
func do_edge(arg: String) -> String:
	var p = arena.player
	var there: Array = p.edge.nearest(int(arg))
	if not there or p.edge.how:
		return "Not now"
	p.position = there[0]
	p.edge.goes(there[1], "blow")
	return "Hold on"

func do_throw() -> String:
	var p = arena.player
	if p.flight.how == "lifted":
		p.flight.sent(p.camera.global_position, p.aim_way())
		return "Off you go"
	p.flight.kept_out = 0.0
	return "Again, and you fly where you look" if p.flight.lifted(-1, p.position + Vector3.UP * 3.4) else "Not now"

func do_ring(number: int) -> String:
	if arena.coop or arena.collapse:
		return "Not now"
	arena.Toll.from_here(arena, number if number > 0 else 5)
	return "Run"

func do_see() -> String:
	if seer:
		seer.queue_free()
		seer = null
		return "Off"
	seer = Seer.new()
	seer.arena = arena
	get_parent().add_child(seer)
	return seer.waits_for()

func do_clear() -> String:
	if arena.next:
		return "The floor is clear already"
	arena.to_spawn = 0
	arena.wave = maxi(arena.wave, 1)
	arena.slay_all()
	if not arena.next: # there was nobody left to die
		arena.floor_cleared()
	return "Cleared. Go to the stairs"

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

# Every enemy here, drawn over everything: a box round each enemy, or an arrow at the edge of the screen, with where the enemy is and what the enemy is
# doing. For the one that nobody can find (the user).
class Seer extends Control:
	const Letters := preload("res://game/letters.gd")
	const FRAME := 0.42 # of the box's height, how wide a box is
	var arena: Node3D

	func _ready() -> void:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_IGNORE
		process_mode = PROCESS_MODE_ALWAYS

	func _process(_delta: float) -> void:
		queue_redraw()

	func everybody() -> Array:
		var all: Array = []
		for group: String in ["enemies", "hanging", "bowing"]:
			for e: Node in get_tree().get_nodes_in_group(group):
				if e not in all and not e.is_queued_for_deletion():
					all.append(e)
		return all

	# What this floor isn't over without.
	func waits_for() -> String:
		var all := ["%d here, %d to come" % [get_tree().get_node_count_in_group("enemies"), arena.still_to_come()]]
		if arena.alive != get_tree().get_node_count_in_group("enemies"):
			all.append("%d counted" % arena.alive)
		if get_tree().get_node_count_in_group("bowing"):
			all.append("one is still dying")
		if arena.debt.phase:
			all.append("enemies you threw off are climbing back up")
		if arena.next == null and arena.rest.unfinished():
			all.append("torn-off limbs crawl to a grave")
		if arena.goal and not arena.goal.done:
			all.append("a job to do")
		if arena.next:
			all.append("cleared")
		return ", ".join(all)

	func doing(e: Node3D) -> String:
		var up: float = e.position.y - arena.player.position.y
		var all := ["%s %d m" % [str(e.get("kind")).to_upper(), roundi(e.position.distance_to(arena.player.position))]]
		if absf(up) > 1.2:
			all.append("%.1f m %s" % [absf(up), "up" if up > 0 else "down"])
		if e.is_in_group("hanging"):
			all.append("hangs on the wall")
		elif e.get("upset"):
			all.append("on the edge")
		elif e.get("clutch"):
			all.append("busy with you")
		elif e.get("rising") is float and e.rising > 0:
			all.append("climbs over the edge" if e.get("vaults") else "in the ground")
		elif e.get("parts"):
			all.append("knocked over")
		elif e.get("sees"):
			all.append("sees you")
		elif e.get("unseen") is float:
			all.append("lost you %d s ago" % e.unseen)
		return ", ".join(all)

	func _draw() -> void:
		var eye := get_viewport().get_camera_3d()
		if eye != arena.player.camera: # you're in your grave
			return
		var font: Font = Letters.plain
		var big := roundi(size.y / 648.0 * 17)
		var say := func(at: Vector2, what: String, color: Color) -> void:
			at.x = clampf(at.x, 8, maxf(size.x - font.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x - 8, 8))
			at.y = clampf(at.y, big + 4, size.y - 6)
			draw_string_outline(font, at, what, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 6, Color.BLACK)
			draw_string(font, at, what, HORIZONTAL_ALIGNMENT_LEFT, -1, big, color)
		say.call(Vector2(size.x * 0.02, size.y * 0.2), waits_for(), Color("ffe0a0"))
		for e: Node3D in everybody():
			var high: float = (0.6 if e.get("crawling") or e.get("parts") else 1.9) * (e.size if e.get("size") is float else 1.0)
			var feet: Vector3 = e.global_position
			var hidden: bool = not arena.ray(eye.global_position, feet + Vector3.UP * high * 0.7, arena.WORLD).is_empty()
			var color := Color("ff5a3a") if hidden else Color("9aff9a")
			var there := eye.global_transform.affine_inverse() * (feet + Vector3.UP * high / 2)
			var low := eye.unproject_position(feet)
			var top := eye.unproject_position(feet + Vector3.UP * high)
			if there.z < -0.3 and Rect2(Vector2.ZERO, size).grow(-10).has_point((low + top) / 2):
				var tall := maxf(low.distance_to(top), 14.0)
				var box := Rect2((low + top) / 2 - Vector2(tall * FRAME / 2, tall / 2), Vector2(tall * FRAME, tall))
				draw_rect(box, Color(color, 0.14))
				draw_rect(box, color, false, 2.0)
				say.call(box.position + Vector2(0, -6), doing(e), color)
			else: # which way to turn
				var way := Vector2(there.x, -there.y).normalized() if Vector2(there.x, there.y).length() > 0.01 else Vector2.DOWN
				var at := size / 2 + way * size * 0.4
				draw_colored_polygon(PackedVector2Array([at + way * 16, at + way.orthogonal() * 9, at - way.orthogonal() * 9]), color)
				say.call(at - way * 14 - Vector2(60 * float(way.x > 0.3), 0), doing(e), color)
