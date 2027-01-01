extends VBoxContainer
# Cheats for testing. ` opens the console. Also runs from the command line: Gravescraper -- "--cmd=god;give grav 2;money 50000"

const Guns := preload("res://game/guns.gd")
const Shop := preload("res://game/shop.gd")
const Enemy := preload("res://game/enemy.gd")
const Sfx := preload("res://game/sfx.gd")
const HELP := """god                 can't die (again to turn off)
give <gun> [0-2]    takes the place of your first pistol, or else of the gun in your hands; number is Black Forge level
give drone          a gun drone for 3 or 4. Or: give kamikaze, give apache, give mech
pap [0-2]           Black Forge the gun in your hands
money [amount]      10000 if you don't say
school                 the gravedigger teaches the first moves, on floor 1
health [amount]     heals you, or adds this much, even past your most. health -90 leaves next to nothing
ammo                endless ammo (again to turn off)
bones [enemy]       five bones of that kind for the bone gun, or one of each kind by chance. The gun comes along
starve [seconds]    the hungry gun has eaten nobody for so long, 17 seconds if you don't say. give hungry: the gun
perk <name|all>
tree                to the dead tree in your cemetery
tree <all, bare, real, a number, or a name>   all: everything hangs there, tree 50: 50 coffin nails, tree digger: only that, bare: nothing. Nothing is saved then. real: your own tree again
box [rag, rounds, steel, wonder, machine, hair, wet, warm, breath or whole]
                    to the mystery box. The next player who reaches in finds that
carry <what>        an enemy comes who wears a bomb, ammo or an axe
drop <what>         puts loot in front of you: nuke (the warhead), ammo or axe
spawn <enemy> [how many]   spawn heap 14: one, made of 14 pieces. crawler: a walker without legs
arm <whose>         an arm that came off, in front of you: arm brute, arm runner. arm necromancer: the necromancer's staff. arm both: a brute's arm on each side
floor <number>      go straight to a floor. 7 hangs from a crane
rig                 the next floor of this tower with an oil derrick, and with the job to blow up the rig. go valve: to the nearest valve. rig blow: the derrick blows up now
go <place> [number] puts you in front of the nearest door, tracks, window, wall, stairs, coffin, gunsmith, target, press, soda, box, generator, job, valve, ramp, walkway, grave, edge, post, crate, church window,
                    cloth in a doorway or narrow passage, or in the middle of the floor. go door 2: the second nearest. go 9 14 90: a place on the map, and which way you look
arrive              how a run begins: a helicopter fetches you from the grave. From the menu the helicopter comes when you climb out
back [number]       a floor you've been on, just as you left that floor, in the dark. The floor below if you don't say
tip [degrees]       the floor leans the way you look, 14 if you don't say. 0 is level again
wings [on, rotten]  a dead gargoyle's wings in front of you, or on your back at once. rotten: on your back, and nearly gone
doll                the summoner's doll in front of you, and some enemies to give the doll a face
hand [bad|off|back] a bite makes your left hand go bad. off: the hand is sawn off, and crawls. back: medicine
raise               three friendly zombies, as with the necromancer's staff
kill                kills every zombie
bet [name, won or lost]   a bet with the dead, on this floor from now on. Won or lost: how the bet you have ends
show [roar, boo, or a present]   the TV studio. There: the audience roars, boos, or throws a gun, hands, an arm, an axe, ammo or a bone
calm                nobody comes on this floor unless you send for enemies (again to turn off)
thrown [how many]   so many of the enemies you threw off climb back up
see                 every enemy, through walls, and what the floor still waits for (again to turn off)
boxes [metres]      the bodies that bullets and boots meet, as lines around you, 12 metres if you don't say (again to turn off). Green: walls and floors, blue: walls nobody sees, red: enemies, yellow: the rest
clear               finishes this floor, so you can see the coffins
die [brute]         an enemy drags you away by the ankle, or a brute does
fall                your hand comes off the edge
edge [1|-1]         throws you over the nearest edge, on a rig also of the walkways
tide                a crowd of enemies comes now, from one side. Or: feint, runners, crawlers, brute, horde, bell, last, above (enemies over the stairs)
throw               hangs you on a friend's gravity gun, though nobody's there. Once more and you fly where you look
ring [number]       the way down, from that floor. 5 if you don't say
bolt [near|sky|glow] lightning: into a tower, down on your own roof, across the sky, or only behind the clouds
bolt climber        the Climber, down to half of the health, and drawing lightning. Again: the next lightning at once
lift                the floor with the broken stairs, cleared, right before the lift. Again: up
train               the floor of this tower with the night train, and the train is on the way. Again: the next train at once
slab [1 to 3]       the next floor hangs on chains over this floor, or over a floor further up. With a number: that many locks break, and the third drops the floor
collector           the Collector comes now, as when you stay too long on a floor
soul                you die, and play on inside an enemy, as a dead friend does
topple              the skyscraper beside the tower falls past the floor, once in a run
colossus [1 to 4]   a visit of the giant on the horizon: behind the city, in the city, beside the tower, or the hand
bridge              the floor of this tower where the tower next door falls against the player's floor, right before the fall. Once more: the bridge gives
freefall            the floor breaks away, and the fight goes on in the air, once in a run
crack               the floor of this tower that splits in two, and the crack begins at once. Once more: the halves come together
bowels [heart|die]  the floor of this tower that is made of flesh. heart: in front of the wall with the heart behind. die: the heart dies now
burn                sets fire to what the player looks at, or to whatever burns near there
shock [seconds]     what a generator does to every enemy near the generator when the generator starts. With no enemy here, some enemies come for the generator
rope [edge|wall|crowd|hang]   HANGMAN'S ROPE, already tied: enemies in a chain at the edge, to a wall, a tripwire, or a gallows
sky <weather>       clear, rain, storm, mist, snow, ember, or star for a shooting star
ride                the iron coffin comes down, and the player climbs in. ride empty: only the coffin
hose                puts you in front of the fire hose, on this floor or the next indoor floor. F takes, a click opens the valve
things [what]       something of every kind lies around the player, to throw: things sink, things brain. F takes, V throws
sled                a dead enemy lies ahead, with blood behind. Run with SHIFT, jump onto the body, and ride
tiny                THE TAILOR comes, or if THE TAILOR is there: the curse, and the player is as small as a rat for a while
saddle              a brute kneels in front of the player, the back to the player. F climbs up
rodeo               the warhead lies at the nearest edge, right before the player. F rides the warhead down to the street
sound <name>        plays a sound
dots                hard or soft dots, where the screen has about twice the lines of the view: UPSCALING in the menu (again for the other kind)
vsync [on|fast|off] VSYNC in the menu: the next kind if you don't say. A Mac has no fast
fps [on]            how many frames a second (again to turn off)
pause               down into your grave, as Esc does
lobby [1 to 3]      the cemetery where friends gather, with so many pretended friends. Only in the menu
report              saves a file with what happened lately, for the maker of the game. In your grave there is a button for that
crash               the game crashes on purpose, to see what the next start and the report say
try [words]         starts the thing to try with the given words in the title. Without words: the list of all things to try
wait <seconds>      between two commands on one line: floor 2;wait 3;go door
address <1.2.3.4>    where friends find you on the internet, when you have opened a port for the game yourself. 1.2.3.4:5678 for another port than the game's
haunt <lamp, door, rise, roof, sky, slap, hold, dark, knock or off>   what a friend with a phone could do to you. haunt invite: the code
Names can be shortened: give grav. Tab fills in the names, also after a slip of the finger: flor, rifel."""
const DROPS := {nuke = {what = "bomb", name = "A warhead"}, ammo = {what = "ammo", name = "Belts and a crate"}, axe = {what = "axe", name = "An axe"}}
const HARMLESS := ["help", "tree", "lobby", "arrive", "sound", "fps", "dots", "vsync", "pause", "report", "crash", "try", "wait", "address", "haunt", "see", "boxes"] # a climb with one of the other commands brings no coffin nails (nails.gd)
const COMMANDS := ["god", "lift", "soul", "train", "collector", "give", "pap", "money", "health", "ammo", "perk", "tree", "box", "carry", "drop", "spawn", "arm", "floor", "rig", "go", "arrive", "back", "tip", "bridge", "raise", "kill", "calm", "bet", "show", "thrown", "dots", "vsync", "see", "boxes", "clear", "tide", "feint", "runners", "crawlers", "brute", "horde", "bell", "last", "above", "die", "fall", "edge", "ring", "throw", "bolt", "slab", "topple", "freefall", "worm", "burn", "shock", "rope", "sky", "ride", "saddle", "sled", "sound", "fps", "pause", "lobby", "report", "crash", "try", "wait", "haunt", "address", "help", "school", "doll", "things", "rodeo", "colossus", "hand", "hose", "bowels", "starve", "wings", "tiny", "bones", "crack"]
const VSYNC := ["off", "on", "fast"] # as `rhythm` in settings.gd counts
const PLACES := {coffin = "coffin", gunsmith = "bench", press = "pap", soda = "soda", box = "box", gun = "gun", ammo = "ammo", medicine = "heal", shovel = "redeal", pocket = "kit", bet = "bet"} # stands (shop.gd)
const SPOTS := ["door", "tracks", "window", "wall", "stairs", "target", "generator", "job", "valve", "ramp", "railing", "walkway", "grave", "edge", "post", "narrow", "middle", "ball", "grate", "crate", "church", "cloth", "medkit", "stage"] # and everything else that `go` finds

var arena: Node3D
var out := Label.new()
var entry := LineEdit.new()
var past: Array[String] = []
var hint := Label.new() # what you could be typing
var fuzzy := FuzzySearch.new() # finds names in spite of one wrong letter
var cycle: Array[String] = [] # whole lines Tab goes through
var turn := 0
var seer: Seer # while `see` is on
var solids: Solids # and while `boxes` is on
var todo: Array[String] = [] # commands that wait for a turn (does),
var waits := 0.0 # and seconds until the next turn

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
	fuzzy.max_misses = 1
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
		"bet": return arena.Bets.ALL.keys() + ["won", "lost"]
		"show": return ["roar", "boo"] + arena.Studio.Live.Tossed.KINDS.keys()
		"perk": return ["all"] + Shop.PERKS.keys()
		"tree": return ["all", "bare", "real"] + arena.Nails.ALL.keys()
		"box": return arena.Player.Reach.DARES
		"carry": return arena.Carrier.ALL
		"drop": return DROPS.keys()
		"spawn": return Enemy.KINDS.keys() + Enemy.FLIERS.keys() + Enemy.GIANTS.keys() + ["crawler"]
		"sound": return Sfx.all.keys()
		"go": return SPOTS + PLACES.keys()
		"die": return ["brute"]
		"bolt": return ["near", "sky", "glow", "climber"]
		"sky": return arena.City.WEATHER.keys() + ["star"]
		"haunt": return ["invite", "off"] + arena.Haunt.DEEDS
		"vsync": return VSYNC
		"arm": return arena.Graft.WAYS.keys() + arena.Graft.Club.KINDS + ["gargoyle", "both"]
	return []

# Shows what the last word could be: first the names that begin like that, then the names with that somewhere inside, and if there are none, what the player may have meant.
func suggest(line: String) -> void:
	var words := line.to_lower().split(" ")
	var typed := words[-1]
	var pool: Array = COMMANDS if words.size() == 1 else names(words[0]) if words.size() == 2 else []
	var found := pool.filter(func(n: String) -> bool: return n.begins_with(typed))
	found += pool.filter(func(n: String) -> bool: return typed in n and n not in found)
	if not found and typed.length() > 2:
		for near in fuzzy.search_all(typed, PackedStringArray(pool)):
			if near.score > 0:
				found.append(near.target)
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
		if "wait" in line:
			does(line)
			return
		out.text = "> %s\n%s" % [line, "\n".join(PackedStringArray(Array(line.split(";", false)).map(run)))]

# One command after the other, as soon as the game is there, with `wait 2` for two seconds between two commands.
func does(line: String) -> void:
	todo.assign(line.split(";", false))
	waits = 0.0

func _process(delta: float) -> void:
	if not todo or not arena.loaded or get_tree().paused and not visible:
		return
	waits -= delta
	while todo and waits <= 0:
		var line: String = todo.pop_front().strip_edges()
		if line.begins_with("wait"):
			waits = float(line.get_slice(" ", 1))
		else:
			answers(line, run(line))

# What the console said to a command that had to wait, for the suite `trials`.
signal answered(line: String, said: String)
func answers(line: String, said: String) -> void:
	out.text = "> %s\n%s" % [line, said]
	answered.emit(line, said)

# Does what the line says and returns what to show.
func run(line: String) -> String:
	var words := line.to_lower().split(" ", false)
	if words.is_empty():
		return ""
	var arg := words[1] if words.size() > 1 else ""
	var number := int(words[-1]) if words.size() > 1 and words[-1].is_valid_int() else -1
	if words[0] not in HARMLESS:
		arena.Nails.helped = true # such a climb brings no coffin nails
	match words[0]:
		"help": return HELP
		"god": return do_god()
		"ammo": return do_ammo()
		"starve": return do_starve(number)
		"bones": return do_bones(arg)
		"money": return do_money(number)
		"health": return do_health(arg)
		"give": return do_give(arg, number)
		"pap": return do_pap(number)
		"perk": return do_perk(arg)
		"tree": return do_tree(arg, number)
		"box": return do_box(arg)
		"drop": return do_drop(arg)
		"carry": return do_carry(arg)
		"spawn": return do_spawn(arg, number)
		"doll": return do_doll()
		"wings": return do_wings(arg)
		"hand": return do_hand(arg)
		"raise": return do_raise()
		"arm": return do_arm(arg)
		"floor": return do_floor(number)
		"rig": return do_rig(arg)
		"go": return do_go(words.slice(1))
		"arrive": return do_arrive()
		"back": return do_back(number)
		"tip": return do_tip(number)
		"burn": return do_burn()
		"worm": return arena.worm.calls() if words.size() < 2 else do_floor(arena.worm.next_one())
		"collector": return arena.collector.calls()
		"school": return do_school()
		"soul": return arena.soul.calls()
		"bowels": return do_bowels(arg)
		"crack": return do_crack()
		"slab": return do_slab(number)
		"train": return do_train()
		"lift": return do_lift()
		"topple": return "The skyscraper leans, and falls in some ten seconds" if arena.city.topple.goes() else "The skyscraper has fallen already."
		"colossus": return "Floor %d. Look out of the tower" % arena.wave if arena.city.colossus.calls(number - 1) else "Not now"
		"bridge": return do_bridge()
		"freefall": return do_freefall()
		"bolt": return do_bolt(arg)
		"shock": return do_shock(number)
		"rope": return do_rope(arg)
		"sky": return do_sky(arg)
		"ride": return do_ride(arg)
		"tiny": return do_tiny()
		"saddle": return "A brute with the back to you. F climbs up" if arena.player.grabs.Ride.brings(arena.player) else "Not now"
		"sled": return arena.player.sled.brings()
		"hose": return arena.hose.brings()
		"things": return arena.loose.brings(arg)
		"rodeo": return "The warhead lies at the edge. F rides the warhead down" if arena.player.grabs.Rodeo.brings(arena.player) else "Not now"
		"sound": return do_sound(arg)
		"haunt": return do_haunt(arg)
		"address": return do_address(arg)
		"kill": return do_kill()
		"calm": return do_calm()
		"bet": return do_bet(arg)
		"show": return do_show(arg)
		"fps": return do_fps(arg)
		"dots": return do_dots()
		"vsync": return do_vsync(arg)
		"pause": return do_pause()
		"lobby": return do_lobby(number)
		"report": return do_report()
		"crash": OS.crash("The player asked for a crash in the console")
		"try": return do_try(" ".join(words.slice(1)))
		"thrown": return do_thrown(number)
		"die": return do_die(arg)
		"fall": return do_fall()
		"edge": return do_edge(arg)
		"throw": return do_throw()
		"ring": return do_ring(number)
		"see": return do_see()
		"boxes": return do_boxes(number)
		"clear": return do_clear()
		"tide", "feint", "runners", "crawlers", "brute", "horde", "bell", "last", "above": return arena.rush.cheat(words[0])
	return "No such command. Type help."

# Where no floor can break away, the player gets to the floor that the tower keeps for that.
func do_freefall() -> String:
	if not arena.freefall.how and (arena.wave < 1 or arena.next or arena.slab or arena.rig or arena.crane):
		do_floor(arena.freefall.due())
	return "The floor breaks in some five seconds" if arena.freefall.goes() else "Not now. The player has to stand on the floor."

# The floor with the lift is cleared already, and the lift comes down. With the lift there: everybody up.
func do_lift() -> String:
	if arena.lift and arena.lift.mood == "waits":
		arena.player.position = arena.lift.at(arena.lift.middle) + Vector3.UP * 0.05
		arena.lift.pulls()
		return "Up"
	if arena.lift and arena.lift.rides():
		return "The lift is on the way"
	do_floor(arena.Floors.LIFT)
	arena.to_spawn = 0
	arena.timer = 0.0
	arena.lift.asked = true
	return "The lift comes down beside the broken stairs. Walk onto the deck and pull the lever"

# The floor with the tracks is one of the two ways up, so the player goes there as if the player had chosen that way.
func do_train() -> String:
	if not arena.train:
		var n: int = arena.Floors.first_train(arena.tower_seed)
		arena.Floors.picked[n] = arena.Floors.other_way(arena.tower_seed, n)
		do_floor(n)
		if arena.train:
			arena.train.crowd(12)
	if not arena.train:
		return "Only the player who leads can go there"
	return arena.train.calls()

# Breaks so many locks of the slab over the player, or goes to a floor under a slab first.
func do_slab(number: int) -> String:
	if not arena.slab:
		do_floor(arena.Floors.slab_floor(arena.tower_seed))
	return arena.slab.cheat(number) if arena.slab else "No floor hangs here"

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
		if thing == "hook":
			return "%s: %s" % [Shop.Kit.ALL.hook.name, Shop.Kit.ALL.hook.news]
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
	for i in p.guns.size(): # with two guns the plain pistol goes first, so that two `give` in a row give two guns
		if p.guns.size() == p.loadout.SLOTS and p.guns[i].id == "pistol" and p.guns[i].level == 0 and id != "pistol" and not p.guns[i].has("away"):
			p.slot = i
	p.loadout.take(id, clampi(number, 0, Guns.MAX_LEVEL))
	return "You have the " + p.weapon().stats.name

func do_pap(number: int) -> String:
	var p = arena.player
	p.loadout.forge(p.slot, clampi(number, 0, Guns.MAX_LEVEL) if number >= 0 else mini(p.weapon().level + 1, Guns.MAX_LEVEL))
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

# Shows the tree, with whatever the player wants to try. From then on nothing of the tree is saved, until the app starts again or the player says `real`.
func do_tree(arg: String, number: int) -> String:
	var nails = arena.Nails
	var id := find(arg, nails.ALL) if arg not in ["", "all", "bare", "real"] and number < 0 else ""
	if arg == "real":
		nails.tries = false
		nails.begins(arena)
	elif arg:
		nails.tries = true
		nails.real = false
		if arg == "bare":
			nails.starts_over()
		elif number >= 0:
			nails.nails = number
		elif arg == "all" or id:
			for one: String in nails.ALL if arg == "all" else [id]:
				if one not in nails.open:
					nails.open.append(one)
			if id in nails.KITS:
				nails.kit = id
				nails.packs(arena)
		else:
			return "Which? all, bare, real, a number of nails, " + ", ".join(nails.ALL.keys())
		arena.Floors.grown.assign(nails.open)
	if not arg and arena.wave > 0 and not arena.over:
		return "The tree is only there before a climb and after a climb. %d nails" % nails.nails
	if not arg and DisplayServer.get_name() != "headless" and not arena.over:
		hide()
		arena.hud.lie_down()
		arena.playing = false
		arena.hud.grave.open("menu")
		arena.hud.grave.yew.opens()
	return "%d nails, %d of %d on the tree" % [nails.nails, nails.open.size(), nails.ALL.size()]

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
	var id := find(arg, Enemy.KINDS.merged(Enemy.FLIERS).merged(Enemy.GIANTS).merged({crawler = {}}))
	if not id:
		return "Which zombie? " + ", ".join(names("spawn"))
	if arena.next:
		return "Not while the stairs are open"
	var count := clampi(number, 1, 50)
	if id == "heap": # one, made of so many
		arena.rest.out_of_nothing(count if number > 0 else randi_range(11, 17))
		return "What you shot off"
	for i in count:
		var before := get_tree().get_nodes_in_group("enemies")
		arena.spawn_enemy(id if id != "crawler" else "walker")
		for e: Enemy in get_tree().get_nodes_in_group("enemies") if id == "crawler" else []:
			if e not in before:
				Enemy.Wounds.start_legless(e)
	return "%d %s" % [count, id]

func do_tiny() -> String:
	if not is_instance_valid(arena.boss) or arena.boss.kind != "tailor" or arena.boss.health <= 0:
		if arena.next:
			return "Not while the stairs are open"
		arena.spawn_enemy("tailor")
		return "THE TAILOR comes up. Type tiny again for the curse"
	if arena.boss.rising > 0:
		return "THE TAILOR isn't up yet"
	arena.player.tiny.begins(arena.boss, arena.boss.CURSE.lasts)
	return "As small as a rat"

func do_raise() -> String:
	var p = arena.player
	arena.Feud.raises(arena, func() -> Vector3: return p.camera.global_transform * Vector3(-0.3, 0.1, -0.9))
	return "Three on your side"

func do_arm(arg: String) -> String:
	var p = arena.player
	var id := find(arg, Enemy.KINDS) if arg else "brute"
	if arg == "both":
		for g: RefCounted in [p.graft, p.graft2]:
			g.gone()
			g.puts_on_at_once("brute")
		return "A brute's arm on each side. Left click, right click, and V for the slam"
	if id not in names("arm"):
		return "Whose arm? " + ", ".join(names("arm"))
	if id == "necromancer":
		p.grabs.Staff.out_of_nothing(arena, before_you() + Vector3.UP * 0.8)
		return "The necromancer's hand and staff, in front of you. F takes the staff, V raises three friendly zombies"
	arena.Graft.out_of_nothing(arena, id, before_you() + Vector3.UP * 0.6)
	return "An arm, in front of you. F takes the arm"

func do_wings(arg: String) -> String:
	var p = arena.player
	var b: Node3D = p.Wings.lies(arena, Transform3D(p.basis, before_you() + Vector3.UP * 0.8), Vector3.UP)
	if arg in ["on", "rotten"]:
		b.life = 0.07 if arg == "rotten" else b.life
		p.wings.takes(b)
		return "Wings on your back. Jump, and SPACE once more in the air"
	return "Wings, in front of you. F puts the wings on. Jump, and SPACE once more in the air"

func do_doll() -> String:
	arena.player.grabs.Doll.lies(arena, 3, before_you() + Vector3.UP * 0.8, Vector3.UP)
	return "A doll, in front of you. F takes the doll. Shoot an enemy, then V, or keep V down and shake the mouse"

func do_hand(arg: String) -> String:
	var rot = arena.player.rot
	match arg:
		"off":
			if rot.how != "off":
				if rot.how == "":
					rot.goes_bad()
				rot.falls_off(before_you() + Vector3.UP * 0.6, Vector3.UP)
			return "The hand is off, and crawls. Medicine sews a hand on"
		"back":
			rot.heals()
			return "Your own hand again"
	rot.goes_bad()
	rot.t = rot.CLIMBS[2]
	rot.quiet = 3.0
	return "The hand goes bad. V slaps the hand down, F kept down saws the hand off"

func do_floor(number: int) -> String:
	if number < 1:
		return "Which floor?"
	if arena.collapse and arena.collapse.how != "run":
		return "That floor has collapsed"
	arena.go_to_floor(number)
	faces_room()
	return "Floor %d" % number

# With the nose at a wall the player turns to where the most floor is.
func faces_room() -> void:
	var p = arena.player
	var best := 0.0
	var turn := 0.0
	for k in 16:
		var by := (k + 1) / 2 * TAU / 16 * (1 if k % 2 else -1)
		var far := 0.0
		while far < 14 and arena.map.get(arena.cell_of(p.position - p.basis.z.rotated(Vector3.UP, by) * far), " ") == ".":
			far += 0.5
		if k == 0 and far > 8:
			return
		if far > best:
			best = far
			turn = by
	p.rotation.y += turn

func do_crack() -> String:
	if not arena.rift:
		var n := 1
		while not arena.Floors.splits(arena.tower_seed, n):
			n += 1
		do_floor(n)
	if arena.rift.mood == "whole":
		arena.rift.goes()
		return "Floor %d breaks in two" % arena.wave
	arena.rift.comes_together()
	return "The halves swing together"

func do_bowels(what: String) -> String:
	if not arena.bowels:
		var n := 1
		while not arena.Floors.lives(arena.tower_seed, n):
			n += 1
		do_floor(n)
	var heart: Vector2i = arena.bowels.heart
	if what == "die":
		arena.bowels.tells("dies", heart, 0)
	elif what == "heart":
		for way: Vector2i in arena.Floors.WAYS:
			var at := heart + way * 2
			if arena.map.get(at) in [".", "S"] and arena.path(arena.cell_center(at.x, at.y), arena.stairs_foot()):
				arena.player.position = arena.cell_center(at.x, at.y) + Vector3(way.x, 0, way.y) * 0.6 + Vector3.UP * (arena.level.position.y + 0.05)
				arena.player.rotation.y = atan2(way.x, way.y)
				break
	return "Floor %d is alive" % arena.wave

func do_bridge() -> String:
	var n: int = arena.Goals.Bridge.floor_of(arena.tower_seed)
	if not n:
		return "This tower has no floor for that"
	if arena.wave != n:
		arena.go_to_floor(n)
	var bridge: Node3D = arena.goal.bridge if arena.goal else null
	if not bridge or arena.next:
		return "The bridge is down already"
	if bridge.t < 0:
		bridge.begins()
		for far: float in [11, 9, 7, 5]: # in front of the tower, and looking up
			var at: Vector3 = bridge.middle() - bridge.out * far
			if arena.map.get(arena.cell_of(at), " ") == "." and not arena.grid.is_point_solid(arena.cell_of(at)):
				arena.player.position = at + Vector3.UP * 0.05
				arena.player.rotation.y = atan2(-bridge.out.x, -bridge.out.z)
				arena.player.camera.rotation.x = 0.25
				break
		return "Floor %d. The tower next door falls in %d seconds" % [n, int(bridge.SLAMS)]
	bridge.gives()
	return "Get off the bridge"

func do_rig(arg: String) -> String:
	if arg:
		if not arena.rig or not arena.rig.derrick or arena.rig.derrick.t >= 0 or arena.rig.derrick.gone or not arena.goal:
			return "There is no derrick here"
		arena.goal.finish()
		return "Get away from the rig"
	for n in range(maxi(arena.wave, 1) + 1, maxi(arena.wave, 1) + 60):
		if arena.Floors.plan_of(arena.tower_seed, n) in arena.Rig.DERRICKS:
			return do_floor(n)
	return "This tower has no rig up there"

# In front of something on this floor, with the eyes on the thing.
# The gravedigger who teaches the first moves (digger.gd).
func do_school() -> String:
	do_floor(1)
	if arena.coop or arena.digger:
		return "Not now"
	arena.level.add_child(arena.Digger.new(arena))
	return "The gravedigger comes"

func do_go(words: Array) -> String:
	var up: Vector3 = Vector3.UP * arena.floor_y(maxi(arena.wave, 1)) # before the first wave the player is on floor 0
	if words.size() >= 2 and words[0].is_valid_int() and words[1].is_valid_int():
		var there: Vector3 = arena.cell_center(int(words[0]), int(words[1]))
		if arena.map.get(Vector2i(int(words[0]), int(words[1])), " ") in " #":
			return "There is no floor there"
		var way: float = deg_to_rad(float(words[2])) if words.size() > 2 else arena.player.rotation.y
		stands(there + up, there + up + Vector3.BACK.rotated(Vector3.UP, way) * -3 + Vector3.UP * 1.6)
		return "You stand there"
	var known := names("go").filter(func(place: String) -> bool: return words and place.begins_with(words[0]))
	var what: String = "" if not known else words[0] if words[0] in known else known[0] # `gun` is also the beginning of gunsmith
	if not what:
		return "Where to? " + ", ".join(names("go"))
	var all: Array = places(PLACES.get(what, what)) # [the place, the way out of the place towards the player, how far off the player stands]
	var here: Vector3 = arena.player.position
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0].distance_to(here) < b[0].distance_to(here))
	var wanted := maxi(int(words[1]), 1) if words.size() > 1 else 1
	if all.size() < wanted:
		return "There is no %s here" % what if not all else "There are only %d here" % all.size()
	var one: Array = all[wanted - 1]
	var at: Vector3 = one[0]
	for k in 8: # nearer, when something is in the way
		at = one[0] + one[1] * maxf(one[2] - k * 0.3, 0.0)
		var free: Vector3 = one[0] + one[1] * minf(one[2], 0.7) + Vector3.UP
		if arena.map.get(arena.cell_of(at), " ") in ".SPH" and not arena.ray(free, at + Vector3.UP, arena.WORLD):
			break
	stands(at, one[0] + Vector3.UP * (1.5 if one.size() < 4 else one[3]) if one[2] > 0 else at + one[1] * 3 + Vector3.UP * 1.6)
	return "In front of the %s" % what

func stands(at: Vector3, looks_at: Vector3) -> void:
	var p = arena.player
	p.position = at + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	var way: Vector3 = looks_at - at
	if Vector2(way.x, way.z).length() > 0.05:
		p.rotation.y = atan2(-way.x, -way.z)
	p.camera.rotation.x = clampf(atan2(way.y - 1.6, maxf(Vector2(way.x, way.z).length(), 1.0)), -0.6, 0.6) if way else 0.0

func places(what: String) -> Array:
	var up: Vector3 = Vector3.UP * arena.floor_y(maxi(arena.wave, 1)) # before the first wave the player is on floor 0
	var ground := func(p: Vector3) -> Vector3: return p * Vector3(1, 0, 1) + up
	var all := []
	var centre: Vector3 = ground.call(arena.cell_center(arena.area.get_center().x, arena.area.get_center().y))
	var inside := func(at: Vector3, way: Vector3) -> Vector3: return way if way.dot(centre - at) > 0 else -way
	match what:
		"job": # the next place of the floor's objective, from a free side
			var next: Variant = arena.job.next_place() if arena.job and not arena.job.done else null
			if next:
				var here: Vector3 = ground.call(next[0])
				for k in 8:
					var way := Vector3.BACK.rotated(Vector3.UP, k * PI / 4)
					if arena.map.get(arena.cell_of(here + way * 3.5), " ") == "." and not arena.ray(here + way * 1.3 + Vector3.UP * 1.3, here + way * 3.5 + Vector3.UP * 1.3, arena.WORLD):
						all.append([here, way, 3.5])
				var worth := {} # of each way: first where F does something, then the side of the middle
				for one: Array in all:
					stands(here + one[1] * 1.6, here + Vector3.UP * 1.5)
					worth[one[1]] = one[1].dot((centre - here).normalized()) + (9.0 if arena.job.prompt() else 0.0)
				all.sort_custom(func(a: Array, b: Array) -> bool: return worth[a[1]] > worth[b[1]])
				all = all.slice(0, 1)
			for c: Vector2i in arena.job.solid.slice(0, 3) if arena.job and all.is_empty() else []: # the first three are what the objective is about, and the rest is only useful
				var ways: Array = arena.Floors.WAYS.filter(func(way: Vector2i) -> bool: return arena.map.get(c + way, " ") == "." and c + way not in arena.job.solid)
				ways.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return arena.map.get(c - a, " ") == "#" and arena.map.get(c - b, " ") != "#") # with the back to the wall
				if ways:
					all.append([arena.cell_center(c.x, c.y) + up, Vector3(ways[0].x, 0, ways[0].y), 4.5])
		"door":
			for m: Dictionary in arena.bowels.mouths.values() if arena.bowels else []:
				all.append([m.at + up, inside.call(m.at + up, m.along), 4.0])
			for at: Vector2i in arena.shell.doors if arena.shell else {}:
				var d: Dictionary = arena.shell.doors[at]
				if not d.broken:
					var there: Vector3 = arena.cell_center(at.x, at.y) + up
					all.append([there, d.along * signf((arena.player.position - there).dot(d.along) + 0.01), 3.2])
		"window":
			for pane: Dictionary in arena.shell.panes if arena.shell else []:
				if not pane.broken:
					all.append([ground.call(pane.at), -pane.out, 3.4, 2.0])
		"stairs": all.append([arena.by_stairs(0, 0) + up, (arena.by_stairs(0, 1) - arena.by_stairs(0, 0)), 9.0])
		"stage":
			if arena.studio:
				all.append([ground.call(arena.studio.to_global(arena.studio.spot(0, 9.0))), -arena.studio.way, 5.0])
		"target":
			for t: Node in arena.level.get_children():
				if t.name.begins_with("target"):
					all.append([t.global_position, t.global_basis.z, 3.4])
		"job": # where the arrow of the floor's objective points (job.gd)
			var goal: Variant = arena.job.next_place() if arena.job and not arena.job.done else null
			for way: Vector2i in arena.Floors.WAYS if goal else []:
				if range(1, 3).all(func(k: int) -> bool: return arena.map.get(arena.cell_of(goal[0]) + way * k, " ") == "."):
					all.append([ground.call(goal[0]), Vector3(way.x, 0, way.y), 3.4, 1.3])
		"generator":
			for spot: Vector3 in arena.goal.spots if arena.goal else []:
				all.append([ground.call(spot), inside.call(spot, Vector3.RIGHT), 1.7, 1.2])
		"valve":
			for i in arena.goal.valves.fronts.size() if arena.goal and arena.goal.valves else 0:
				if not arena.goal.valves.turned(i):
					all.append([arena.goal.to_global(arena.goal.spots[i]), arena.goal.valves.fronts[i], 1.35, 1.2])
		"ramp", "railing", "walkway":
			for r: Dictionary in arena.rig.rig.ramps if arena.rig else []:
				if r.level == 1:
					var way := Vector3(r.way.x, 0, r.way.y)
					var top: Vector3 = arena.cell_center(r.top.x, r.top.y) + up + Vector3.UP * arena.Rig.HIGH
					var foot: Vector3 = top + way * (arena.Rig.LONG + 0.5) * arena.CELL + Vector3.DOWN * arena.Rig.HIGH
					for side: Vector3 in [way.cross(Vector3.UP), Vector3.UP.cross(way)] if what == "railing" else []: # beside the low end, where the player gets over (hurdle.gd)
						if arena.map.get(arena.cell_of(foot - way * 2.0 + side * 2.0), " ") == ".":
							all.append([foot - way * 0.7 + side * 0.96, side, 0.7, 1.2])
					if what != "railing":
						all.append([foot, way, 3.0] if what == "ramp" else [top, way, 0.0])
		"medkit":
			for p: Node3D in get_tree().get_nodes_in_group("pickups"):
				if arena.level.is_ancestor_of(p):
					all.append([ground.call(p.global_position), inside.call(p.global_position, Vector3.RIGHT if arena.map.get(arena.cell_of(p.global_position) + Vector2i(signi(int(centre.x - p.global_position.x)), 0), " ") == "." else Vector3.BACK), 3.0, 0.8])
		"grave":
			for s: Vector3 in arena.spawns:
				all.append([s, inside.call(s, Vector3.RIGHT if arena.map.get(arena.cell_of(s) + Vector2i(signi(int(centre.x - s.x)), 0), " ") == "." else Vector3.BACK), 3.6, 0.2])
		"middle": # where the player sees furthest
			var most := 0
			for at: Vector2i in arena.map:
				if arena.map[at] != "." or at.distance_to(arena.area.get_center()) > 5:
					continue
				for way: Vector2i in arena.Floors.WAYS:
					var far := 0
					while arena.map.get(at + way * (far + 1), " ") == ".":
						far += 1
					if far > most:
						most = far
						all = [[arena.cell_center(at.x, at.y) + up, Vector3(way.x, 0, way.y), 0.0]]
		"tracks": # of the night train: four metres beside the tracks, with the crossing signs, the arch and the far side in view
			for side: float in [-1, 1] if arena.train else []:
				var line: Node3D = arena.train
				var near := signf(arena.ROWS * arena.CELL / 2.0 - line.global_position.z)
				all.append([line.global_position + Vector3(lerpf(line.from, line.to, 0.5 - side * 0.04), 0, 0), Vector3(side * 5.5, 0, near * 4.4).normalized(), 7.0])
		"ball": # of a nightclub: a few steps off, on the side with the most room
			for b: Dictionary in arena.shell.disco.balls if arena.shell and arena.shell.disco else []:
				var steps := func(way: Vector2i) -> int: return range(1, 7).filter(func(k: int) -> bool: return range(1, k + 1).all(func(i: int) -> bool: return arena.map.get(b.cell + way * i, " ") == ".")).size()
				var ways: Array = arena.Floors.WAYS.duplicate()
				ways.sort_custom(func(m: Vector2i, n: Vector2i) -> bool: return steps.call(m) > steps.call(n))
				if not b.falls:
					all.append([ground.call(b.at), Vector3(ways[0].x, 0, ways[0].y), minf(steps.call(ways[0]) * 2.0, 5.0), 3.2])
		"grate": # that blasts out fire (vents.gd)
			var vents: Node3D = arena.level.get_node_or_null("vents")
			for at: Vector3 in vents.grates if vents else []:
				all.append([vents.to_global(at), inside.call(vents.to_global(at), Vector3.RIGHT), 4.2])
		"crate", "church": # church: a window right through a wall
			for at: Vector2i in arena.map.keys().filter(func(c: Vector2i) -> bool: return arena.map[c] == "c") if what == "crate" else arena.shell.saints.keys() if arena.shell else []:
				for way: Vector2i in arena.Floors.WAYS:
					if range(1, 3).all(func(k: int) -> bool: return arena.map.get(at + way * k, " ") == ".") and (what == "crate" or absf(arena.shell.saints[at].out.dot(Vector3(way.x, 0, way.y))) > 0.5):
						all.append([arena.cell_center(at.x, at.y) + up + Vector3(way.x, 0, way.y) * arena.CELL / 2, Vector3(way.x, 0, way.y), 1.2 if what == "crate" else 3.4, 0.8 if what == "crate" else 1.9])
		"cloth": # on the dark side
			for at: Vector2i in arena.shell.veils if arena.shell else {}:
				var lit: Vector2i = arena.shell.veils[at].get("lit", Vector2i.ZERO)
				if lit and not arena.shell.veils[at].torn:
					all.append([arena.cell_center(at.x, at.y) + up - Vector3(lit.x, 0, lit.y) * 0.6, -Vector3(lit.x, 0, lit.y), 3.4])
		"post": # to hold on to, on the floor that hangs from a crane
			for at: Vector3 in arena.crane.posts if arena.crane else []:
				all.append([ground.call(arena.level.position + at), Vector3.BACK, 0.7, 1.1])
		"edge":
			var edge: Array = arena.player.edge.nearest()
			if edge:
				all.append([edge[0], edge[1].off, 0.0])
		"wall", "narrow":
			for at: Vector2i in arena.map:
				if arena.map[at] != ".":
					continue
				var shut := func(way: Vector2i) -> bool: return arena.map.get(at + way, " ") in " #c/"
				var there: Vector3 = arena.cell_center(at.x, at.y) + up
				for way: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
					var side := Vector2i(way.y, way.x)
					if what == "narrow" and shut.call(side) and shut.call(-side) and not shut.call(way) and not shut.call(-way):
						all.append([there, Vector3(way.x, 0, way.y), 0.0])
					elif what == "wall":
						for k: int in [-1, 1]:
							if arena.map.get(at + way * k, " ") == "#" and arena.map.get(at - way * k, " ") == ".":
								all.append([there + Vector3(way.x, 0, way.y) * k * arena.CELL / 2, Vector3(way.x, 0, way.y) * -k, 3.4])
		_:
			for s: Node3D in get_tree().get_nodes_in_group("shops"):
				if s.kind == what and s.get_parent() == arena.level: # the next floor hangs up there already and has stands too: the player once landed beside the tower
					all.append([ground.call(s.global_position), s.global_basis.z, 2.0])
	return all
func do_arrive() -> String:
	if arena.coop or arena.collapse or arena.arrival:
		return "Not now" if not arena.coop else "Not with friends"
	arena.wants_arrival = true
	if arena.need_mouse and arena.wave == 0 and not arena.playing:
		return "The helicopter comes when you climb out"
	if arena.wave > 0:
		arena.go_to_floor(1, false)
		arena.wave = 0
		arena.to_spawn = 0
		arena.timer = 2.0
		arena.player.guns.assign([Guns.make("pistol")])
		arena.player.loadout.equip(0)
	arena.arrives()
	arena.arrival.joins()
	return "The helicopter comes"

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
		"climber":
			var all := get_tree().get_nodes_in_group("enemies").filter(func(e: Node3D) -> bool: return e.kind == "climber")
			if not all:
				arena.boss_due = false # or the floor's own boss would come, too
				arena.spawn_enemy("climber")
				all = [arena.boss]
			all[0].draws_lightning()
		_: arena.city.lightning()
	return "Lightning strikes"

func do_rope(arg: String) -> String:
	if arena.next or arena.over or arena.collapse:
		return "Not now"
	return arena.ropes.shows(arg)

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

# arg "empty": the coffin only stands there, and the player climbs in with F.
func do_ride(arg: String) -> String:
	var p = arena.player
	if p.suit or p.last.how or p.edge.how:
		return "Not now"
	var coffin: Node3D = p.Kit.Mech.new()
	coffin.arena = arena
	arena.game.add_child(coffin)
	coffin.comes_down(coffin.lands_at(before_you()))
	p.kit.flying.append(coffin)
	if arg != "empty":
		climbs_in(coffin)
	return "The coffin is on the way down"

func climbs_in(coffin: Variant) -> void:
	while is_instance_valid(coffin) and (coffin.mood == "comes" or coffin.mood == "open" and not arena.player.holds.can_you(arena.player.Holds.USE)): # not with a drink in the hands
		await get_tree().physics_frame
	if is_instance_valid(coffin) and coffin.mood == "open" and not arena.player.suit and not arena.over:
		coffin.board()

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
	return "The code says %s now. There, the router has to lead friends to UDP port %d of this computer%s" % [arg, Host.us.port if Host.us else Host.Door.PORT, ". The new code is copied" if Host.us else ""]

func do_bones(arg: String) -> String:
	var p = arena.player
	var bones: Script = Guns.Extras.Sets.Bones
	var kind: String = find(arg, bones.LOOKS) if arg else ""
	if arg and not kind:
		return "Whose bones? " + ", ".join(bones.KINDS)
	if p.weapon().id != "bone":
		p.loadout.take("bone")
	for place: String in bones.PLACES:
		p.loadout.add_extra("bone_%s_%s" % [place, kind if kind else bones.KINDS.pick_random()])
	return "A gun of bones: " + ", ".join(p.weapon().extras.values().map(func(part: String) -> String: return Guns.Extras.ALL[part].name.to_lower()))

func do_starve(seconds: int) -> String:
	for g: Dictionary in arena.player.guns:
		if g.id == "glutton":
			g.fed = 0.0
			g.since = float(seconds if seconds >= 0 else 17)
			return "The hungry gun starves"
	return "No hungry gun here. Type give hungry"

func do_kill() -> String:
	arena.slay_all()
	return "Done"

# Until the next floor, or until the player types the command again.
func do_bet(arg: String) -> String:
	var id: String = find(arg, arena.Bets.ALL.merged({won = "", lost = ""})) if arg else arena.Bets.offer(arena, arena.wave)
	if not id:
		return "Which bet? " + ", ".join(names("bet"))
	if id in ["won", "lost"]:
		if not arena.bets.on or arena.bets.on.stage in ["won", "lost"]:
			return "There is no bet to end"
		arena.bets.ends(id)
		return "The bet is " + id
	arena.cash = maxi(arena.cash, arena.Bets.stake(arena))
	arena.bets.begins(id, arena.wave)
	return "%s: %s" % [arena.Bets.ALL[id].name, arena.Bets.words(id, arena.bets.on.need)]

func do_show(arg: String) -> String:
	if not arena.studio or not arena.studio.live:
		var n: int = range(arena.Floors.LIVE, 40).filter(func(k: int) -> bool: return arena.Floors.on_air(arena.tower_seed, k))[0]
		return do_floor(n) + ": LIVE ON AIR"
	var live: Node = arena.studio.live
	var found := names("show").filter(func(k: String) -> bool: return arg and k.begins_with(arg))
	var id: String = found[0] if found else ""
	match id:
		"": return "The audience can " + ", ".join(names("show"))
		"roar":
			live.gains("many", 40.0, 5, 0, true)
			live.cheering = 4.0
		"boo":
			live.mood = 0.05
			live.dull = 99.0
		_: live.throws(id, live.near_by(), "sawed_off" if id == "gun" else "")
	return "The audience: " + id

func do_calm() -> String:
	var calm: bool = arena.timer < 1e6
	arena.timer = 1e9 if calm else 1.0
	if calm:
		arena.slay_all()
	return "Nobody comes" if calm else "The enemies come again"

func do_fps(arg: String) -> String:
	arena.hud.fps.visible = arg == "on" or not arena.hud.fps.visible # the player may have the counter on already
	arena.hud.show_fps.set_pressed_no_signal(arena.hud.fps.visible)
	return "The frames are at the top" if arena.hud.fps.visible else "Off"

func do_vsync(arg: String) -> String:
	var settings = arena.hud.settings
	if not arg:
		settings.turn("rhythm")
	elif arg not in VSYNC:
		return "Which one? " + ", ".join(VSYNC)
	elif VSYNC.find(arg) not in settings.choices("rhythm"):
		return "There is no fast on this computer: on or off"
	else:
		settings.change("rhythm", VSYNC.find(arg))
	return "VSYNC is %s%s" % [VSYNC[settings.now.rhythm], ", at most %d frames a second" % settings.limits() if settings.limits() else ""]

func do_dots() -> String:
	var settings = arena.hud.settings
	settings.change("crisp", not settings.now.crisp)
	var high: int = arena.get_window().size.y
	if not settings.now.crisp:
		return "Soft dots, %d lines on %d" % [mini(roundi(arena.lines.lines), high), high]
	return "Hard dots, %d lines on %d, two by two" % [high / 2, high] if arena.lines.is_hard() else "No hard dots here: half of this window is %d lines, and SHARPNESS is %d" % [high / 2, settings.now.lines]

func do_report() -> String:
	var file: String = arena.hud.Grave.Report.make(arena)
	return "Saved as " + file if file else "No folder takes the report"

func do_pause() -> String:
	arena.playing = false
	visible = false
	return "Your grave"

func do_lobby(many: int) -> String:
	arena.hud.lie_down()
	var grave: Node3D = arena.hud.grave
	if arena.coop or arena.wave > 0 or not grave:
		return "Only in the menu, and not with real friends"
	hide()
	arena.playing = false
	grave.open("menu")
	grave.new_lobby()
	grave.lobby.pretend(many if many > 0 else 2)
	return "Your friends are here"

func do_try(words: String) -> String:
	hide() # or the console lies over the page, and takes the keys
	return arena.hud.trials.tries(words) if arena.hud.trials else "Not in the game that the stores have"

func do_thrown(number: int) -> String:
	arena.debt.owe(clampi(number, 1, arena.debt.MOST))
	return "%d on the wall. Lean over the edge. The enemies arrive %s" % [arena.debt.climbing.size(), "once only a few are left here" if arena.debt.left == 0 else "in %d floors" % arena.debt.left]

# As if the next blow had killed the player.
func do_die(arg: String) -> String:
	var p = arena.player
	if p.last.how or p.edge.how or p.down or p.suit or arg == "brute" and not p.last.BruteHaul.brings(p):
		return "Not now"
	var by: Array = arena.near(p.position, 12)
	p.done_for(by[0].position if by else p.position - p.basis.z)
	return "The dead have you"

# Past the player's own floors.
func do_fall() -> String:
	var p = arena.player
	if p.suit:
		if not p.suit.over.to_edge():
			return "Not now"
		p.suit.over.goes(p.edge.nearest()[1], -p.basis.z * 2.4)
		return "Down goes the coffin"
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
	if p.suit:
		return "The parapet is gone. Walk on" if p.suit.over.to_edge() else "Not now"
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

func do_boxes(far: int) -> String:
	if solids and far < 0:
		solids.queue_free()
		solids = null
		return "Off"
	if not solids:
		solids = Solids.new()
		arena.add_child(solids)
	solids.ball.radius = far if far > 0 else 12
	return "Every body within %d metres" % solids.ball.radius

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
		var strip: Rect2 = arena.hud.signs.there.get("trial", Rect2()) # what the player tries (hud.gd)
		say.call(Vector2(size.x * 0.02, maxf(size.y * 0.2, strip.end.y + big + 6)), waits_for(), Color("ffe0a0"))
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

# The bodies that bullets, boots and rays really meet, as lines. The engine's own switch for that (`debug_collisions_hint`) does nothing in a release app, and the user plays one.
class Solids extends Node3D:
	const Arena := preload("res://game/arena.gd")
	const MOST := 1000
	const COLORS := {Arena.ENEMY: "ff4a3a", Arena.FENCE | Arena.RAILS: "4aa8ff", Arena.SOLID | Arena.ROOF: "5aff6a"} # and yellow for the rest
	var ball := SphereShape3D.new()
	var ask := PhysicsShapeQueryParameters3D.new()
	var inks := {}

	func _ready() -> void:
		process_mode = PROCESS_MODE_ALWAYS
		ask.shape = ball
		ask.collision_mask &= ~Arena.PLAYER # or the lines are right before the eyes

	func ink(layer: int) -> StandardMaterial3D:
		var color: String = COLORS.get(COLORS.keys().filter(func(of: int) -> bool: return of & layer).pop_front(), "ffd84a")
		if color not in inks:
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.disable_fog = true
			m.use_z_clip_scale = true # a little nearer than the wall that the lines lie on
			m.z_clip_scale = 0.99
			m.albedo_color = Color(color)
			inks[color] = m
		return inks[color]

	func _process(_delta: float) -> void:
		var eyes := get_viewport().get_camera_3d()
		if not eyes:
			return
		ask.transform.origin = eyes.global_position
		var all := get_world_3d().direct_space_state.intersect_shape(ask, MOST).filter(func(hit: Dictionary) -> bool: return hit.collider is CollisionObject3D) # a body can go in between
		while get_child_count() < all.size():
			var fresh := MeshInstance3D.new()
			fresh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fresh.layers = Arena.SEEN # not in the pictures for the puddles (reflections.gd)
			add_child(fresh)
		for i in get_child_count():
			var lines: MeshInstance3D = get_child(i)
			lines.visible = i < all.size()
			if lines.visible:
				var body: CollisionObject3D = all[i].collider
				var solid: CollisionShape3D = body.shape_owner_get_owner(body.shape_find_owner(all[i].shape))
				lines.mesh = solid.shape.get_debug_mesh()
				lines.global_transform = solid.global_transform
				lines.set_surface_override_material(0, ink(body.collision_layer))
