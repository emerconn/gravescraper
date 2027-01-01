extends RefCounted
# Playing together, up to four in one tower. arena.coop is null when you play alone, and then nothing here runs.
#
# Every living zombie belongs to the player the zombie hunts (`whose`), and only that player's machine lets the zombie think, walk and strike, with the
# same code as when the player is alone. For all other players the zombie is a puppet: the zombie's own step is off, and the puppet shows the pose that comes
# over the line (`looks`), a tenth of a second late. What the player does to a zombie happens on the player's machine at once, no matter who the zombie belongs
# to: `step` compares each zombie with what the friends know about the zombie and tells the friends what the zombie has lost. So no gun has to know about
# any of this. If what the player did needs the zombie's own step (the zombie was thrown, frozen, or lost a leg), the zombie is the player's from then on.
#
# What keeps all machines in agreement, in whatever order messages come:
# - A list of who's alive (`roll`), never a count. Dead is final (`dead`), and a raised zombie comes back as a new zombie.
# - The player who took a zombie over most often (`turns`) has the zombie, and with as many turns the player with the higher number.
# - Every owner names all of the owner's zombies in every message, and a zombie that nobody has named for UNHEARD seconds goes to the leader.
# - Health only ever changes by what is added or taken away, never by a message that says how much health is left.
# The player who has been in the room longest leads: the waves, what falls out of zombies, and when all players go up. The rest, like
# money, coffins, guns and shops, is everybody's own.

const Net := preload("res://game/net.gd")
const Mate := preload("res://game/mate.gd")
const Arena := preload("res://game/arena.gd")
const Enemy := preload("res://game/enemy.gd")
const Floors := preload("res://game/floors.gd")
const Orb := preload("res://game/orb.gd")
const Kit := preload("res://game/kit.gd")
const Stake := preload("res://game/stake.gd")
const Ragdoll := preload("res://game/ragdoll.gd")
const Deaths := preload("res://game/deaths.gd")
const MORE := 0.6 # as many zombies again for each player after the first
const UNHEARD := 1.5
const BYTES := 90 # of a zombie in a message
const MOST := 400 # zombies anybody can make you believe in,
const AT_ONCE := 100 # living zombies,
const SPAT := 40 # and lumps of acid in the air
const BARE := 100 # on top of the look of a zombie that has lost what the zombie brought
const SPOKEN := ["missile", "four_arms", "haul", "scrape", "perch", "stone_wing", "caw", "peck", "inflate", "bubble", "tread", "defiance", "groan", "scream", "snarl", "roar", "stomp", "knuckle", "pound", "pressure", "kneel", "ram", "shoulder", "crow_warn", "awaken", "strain", "hoist", "grasp", "friend_voice"] # what a zombie does unprompted, which every player should hear
const NEARER := 3.0 # metres, before a zombie turns to another player
const GRUDGE := 3.0 # seconds the zombie stays on the player after the player hurt the zombie
const ROOM := 0.8 # metres between the middles of two players
const PALS := 12 # friendly zombies on one floor, of all players together
const KNOCKS := 5.0 # metres a second that knock a friend over: more than walking
const HELP := 3.0 # seconds next to a friend who's down, and the friend is up again
const BY := 2.0 # metres that is
const WAITS := 45.0 # seconds after the first one is upstairs, before the others are fetched
const IN_MENU := 15.0 # and if the only players missing are in the menu
const SHOWS := 240 # bursts of blood, sparks and the like for each message, at most
const ALONE := {full = "THE ROOM IS FULL\nYou're on your own", gone = "THE HOST HAS LEFT\nYou're on your own now", broke = "THE LINE TO THE HOST BROKE\nYou're on your own now",
	far = "NO WAY TO THE HOST\nThe host has stopped playing, or a router or firewall is in the way. Is your own network on?",
	blocked = "THE ROUTERS LET NOBODY THROUGH\nThe host is there, but both routers are strict, and no relay is free. Let another friend host, or turn on UPnP in the host's router"} # why the player goes on alone (net.gd)
const COME_BACK := 30.0 # seconds a player in the menu has to come and help, when all other players are down
# What a puppet has to know besides the pose.
const LIMP := 1
const FROZEN := 2
const CRAWLS := 4
const FRENZY := 16
const RAGE := 32
const RISING := 64
const STAKED := 128
const TEETERS := 256 # on an edge
const STOOPS := 1024 # on both hands, in a hole in a wall (burrow.gd)
const SHOCKED := 512 # in the current of a generator (shock.gd)
const KABOOM := 64 # and how the zombie died: in the wave
const TORCH := 128 # or in flames, running about
const FELL := 256 # or past the edge, which on the floor that hangs from a crane is everybody's doing

var arena: Node3D
var net: Net
var mates := {} # number: Mate
var wears := {} # and whose arm each friend has on (graft.gd),
var wears2 := {} # and on the right
var roll := {} # every living zombie, by tag
var pals := {} # friendly zombies (feud.gd), by tag. No floor waits for a friendly zombie, so a friendly zombie is never in `roll`
var dead := {}
var risable := {} # bodies a necromancer could still raise
var waiting := false # for the game the others are playing
var kept: Array[Array] = [] # what happened in the meantime
var busy := false # you're in the menu, so nobody hunts you
var up := false # you're at the top of the stairs
var clock := 0.0
var think := 0.0
var fallen := [] # who died in this step: [tag, zombie, and what to say if the zombie is gone already: over the edge or burst, which way]
var all_down := 0.0 # seconds since everybody is
var time_left := 0.0 # and until the game is over then
var all_up := 0.0 # seconds since the first one is upstairs
var goes_in := 0.0 # and until the others are fetched
var lost_line := false
var helped := 0.0 # how close you are to being up again, 0-1
var helping := 0.0 # and a friend the player helps
var waited := 0.0 # seconds you've been waiting
var ahead := false # the player began without the friends, because all friends were asleep. When a friend wakes up, that friend's game counts
var asking := {} # who else is
var asked := false # and wants to know from this player what's going on
var ran_into := {} # and which friend the player ran into, and when
var streaks := [] # of your shots, since the last message
var finished := false # everybody starts again
var seen := 0 # how many of the friends' bursts the player has seen, for the tests
var shown: Array = [] # what flies about here, and the marks left behind, since the last message (arena.burst, spray, mark)
var cuts: Array[Array] = [] # who was cut in half in this step
var wounds := PackedByteArray() # holes the player has made in zombies since the last message
var graves := {} # number: how a friend looks in the lobby (lobby.gd), while the friend is there
var due: Array[Array] = [] # what friends did that is to be seen in a moment: [when, whose, what, values]. A mate is shown a little late, and so is what the mate did

func _init(from: Node3D, line: Net) -> void:
	arena = from
	net = line
	waiting = net.others().size() > 0 and net.again == 0 or not net.is_in()
	if net.is_in() and not waiting: # everybody started again together
		meet_all()

# --- Who's here ---

# --- Friendly zombies (feud.gd) ---

# A zombie has changed sides: the zombie is nobody's enemy any more and doesn't count, and the friends' machines hear so.
func befriends(e: Enemy) -> void:
	roll.erase(e.tag)
	arena.alive = roll.size()
	pals[e.tag] = e
	if arena.quiet:
		return
	e.whose = net.me
	net.tell("pal", [e.tag])

# A friendly zombie falls apart.
func unfriends(e: Enemy) -> void:
	if pals.erase(e.tag) and mine(e) and not arena.quiet:
		dead[e.tag] = true
		net.tell("pal_falls", [e.tag])

# A friend's friendly zombie, for a player who comes later, or after the friend's line broke.
func adds_pal(v: Array) -> void:
	if not is_whole(v) or pals.has(v[0]) or pals.size() >= PALS or v[4] == net.me:
		return
	raise(v)
	if roll.has(v[0]):
		hears_pal(v[4], v[0])

func hears_pal(from: int, tag: int) -> void:
	var e: Enemy = roll.get(tag)
	if not e or e.whose != from or from == net.me or pals.size() >= PALS:
		return
	if e.is_physics_processing():
		give_up(e, from)
	e.whose = from
	arena.untold(arena.Feud.befriend.bind(e))

# What is left of the friendly zombies of a player who is gone falls apart.
func pals_of(id: int) -> Array:
	return pals.values().filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.whose == id)

func drop_pal(e: Enemy) -> void:
	pals.erase(e.tag)
	if not e.feud:
		return
	arena.untold(func() -> void:
		e.set_physics_process(true)
		e.glides()
		e.feud.falls())

# Whether an enemy turns on this friendly zombie. The machine that moves the friendly zombie moves the enemy from then on, or the two would fight in different places.
# Not right after a friend has taken the enemy over, and not if another player's friendly zombie is nearer.
func turns_on(o: Enemy, e: Enemy) -> bool:
	if mine(o):
		return true
	if o.disturbed() or in_a_fist(o) or clock - o.get_meta("given", -9.0) < 1.5 or not o.track or arena.get_tree().get_nodes_in_group("allies").any(func(a: Enemy) -> bool: return a.whose != net.me and a.position.distance_to(o.position) < e.position.distance_to(o.position)):
		return false
	take(o)
	return true

# A friend has that enemy by the throat.
func in_a_fist(o: Enemy) -> bool:
	if mine(o) or not mates.has(o.whose):
		return false
	var m: Mate = mates[o.whose]
	return m.visible and m.loose.has(2) and m.loose[2].visible and m.global_position.distance_to(o.position) < 1.5

func leads() -> bool:
	return net.runs_room() == net.me and not waiting

func mine(e: Enemy) -> bool:
	return e.whose == net.me

# Everybody who can fight, you too: number and place.
func standing() -> Dictionary:
	var all := {}
	if (not arena.player.down or arena.player.last.lies()) and not busy: # or the hauler that is dragging the player away would go for another player
		all[net.me] = arena.player.position
	for id: int in mates:
		if mates[id].stands() and mates[id].visible and not net.silent(id):
			all[id] = mates[id].global_position
	return all

# Friends have a body too: the player can't walk through friends, and a player who sprints or dashes into a friend knocks the friend over (the user). Each
# player keeps out of the others, because every machine only moves the player at that machine.
func elbow(speed: Vector3) -> Vector3:
	var p = arena.player
	if p.down:
		return speed
	for id: int in mates:
		var m: Mate = mates[id]
		if not m.visible or not m.stands() or m.hanging or net.silent(id) or absf(m.global_position.y - p.position.y) > 1.4 or m.parts[-1].global_position.y - m.global_position.y < 0.95: # or lies on the floor
			continue
		var off: Vector3 = (p.position - m.global_position) * Vector3(1, 0, 1)
		var far := off.length()
		if far > ROOM:
			continue
		var out: Vector3 = off / far if far > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, net.me * 2.0)
		var into := -speed.dot(out)
		if into > KNOCKS and (p.sprinting or p.dodging > 0) and clock - ran_into.get(id, -9.0) > 1.0:
			ran_into[id] = clock
			net.tell("knock", [id, -out])
			p.bump(out)
			speed *= Vector3(0.3, 1, 0.3)
			into *= 0.3
		speed += out * (maxf(into, 0) + (ROOM - far) * 6)
	return speed

# Nobody else is playing right now, so you may stop the game.
func alone() -> bool:
	for id: int in net.others():
		if not net.silent(id) and not (mates.has(id) and mates[id].away):
			return false
	return true

func name_of(id: int) -> String:
	return Mate.LOOKS[id & 3].name

# Whose arm is in the mystery box there, or "". The function asks every time, so nobody has to say when the reaching is over.
# first: only friends who go before the player, when two players reach in at once.
func arm_in(box: Vector3, first := false) -> String:
	for id: int in mates:
		if (not first or id < net.me) and mates[id].reaches and mates[id].stands() and not net.silent(id) and mates[id].global_position.distance_to(box) < 3:
			return name_of(id)
	return ""

func more(many: int) -> int:
	return roundi(many * (1 + MORE * maxi(net.here.size() - 1, 0)))

# --- Every frame, also when the game stands still ---

func run(delta: float, in_menu: bool) -> void:
	if finished:
		return
	clock += delta
	busy = in_menu
	net.poll(delta)
	while true:
		var m := net.next()
		for n in net.news:
			note(n)
		net.news.clear()
		if not m:
			break
		if m[0] >= 0:
			take_in(m)
		if finished:
			return # the rest is for the next one
	if net.refused:
		if net.refused == "gone":
			arena.play("host_gone")
		arena.hud.tells(ALONE[net.refused] if net.refused != "old" else "THE HOST HAS %s, YOU HAVE %s\nEverybody needs the same version" % [net.host_has, Net.Host.Version.text()])
		end()
		return
	for id: int in mates:
		mates[id].run(delta)
		if net.silent(id):
			mates[id].hide()
	if arena.arrival:
		arena.arrival.places(mates)
	for e: Variant in roll.values() + pals.values():
		if is_instance_valid(e) and not mine(e) and not e.parts and mates.has(e.whose):
			show_puppet(e, mates[e.whose].clock, delta)
	for id: int in mates:
		mates[id].goes_along()
	while due and due[0][0] <= clock:
		var d: Array = due.pop_front()
		if mates.has(d[1]):
			reveal(d[1], d[2], d[3])
	if waiting:
		wait(delta)
	elif net.is_due():
		net.pace = 0.2 if busy and not roll.values().any(mine) and not in_lobby() else Net.PACE
		if streaks:
			net.tell("shot", streaks)
			streaks = []
		if wounds:
			net.tell("wounds", [wounds])
			wounds = PackedByteArray()
		var moved := pack_bodies()
		if moved:
			net.tell("bodies", [arena.wave, moved])
		if shown:
			net.tell("bits", [arena.wave, pack_bits()])
			shown.clear()
		if asked: # once in a message, however often a friend asks: a state is some 8 kB
			asked = false
			net.tell("state", [state(), false])
		net.speak(looks())

# For the leader to say what's going on. If all friends are asleep, the player begins without the friends.
func wait(delta: float) -> void:
	if not net.is_in():
		return
	var before := waited
	waited += delta
	if int(waited / 2) != int(before / 2):
		ask()
	if waited > 7 and net.runs_room() == net.me and net.others().all(func(id: int) -> bool: return net.silent(id) or asking.has(id)):
		waiting = false
		ahead = true
		meet_all()

func ask() -> void:
	net.tell("hello", [arena.wave, arena.over])
	net.speak(PackedByteArray())

# Nothing may move while you don't know what's true.
func frozen() -> bool:
	return net.lost >= 0 and net.company or waiting and arena.wave > 0

# The game goes on for you alone, wherever everybody was: a friend's wrist in your hand, your wrist in a friend's, or all of you on the way down.
func end() -> void:
	var p = arena.player
	if p.edge.helping:
		p.edge.helping.let_go()
	p.edge.wrist(p.edge.by, 2)
	p.edge.by = -1
	p.flight.dropped()
	if p.last.sunk > 0: # nobody can haul the player up any more, so the player hangs at the edge again
		p.last.sunk = 0.0
		p.last.sinks_at = 0.0
		p.last.pullers.clear()
	var missed: bool = p.last.together and p.last.missed.has(net.me) # the last window, and only the leader's word was still to come
	p.last.together = false
	for id: int in mates.keys():
		forget(id)
	for e: Enemy in roll.values():
		if not mine(e):
			go_live(e)
		e.whose = -1
	for e: Variant in pals.values():
		if is_instance_valid(e) and not mine(e):
			drop_pal(e)
	arena.coop = null
	if p.down and not arena.over:
		p.get_up(p.max_health / 2)
	if missed:
		p.last.hits()
	Net.leave()

func note(n: Array) -> void:
	match n[0]:
		"code":
			arena.copy_code()
		"old":
			arena.hud.announce("A FRIEND HAS %s, YOU HAVE %s\nEverybody needs the same version" % [n[1].left(40), Net.Host.Version.text()])
		"blocked":
			arena.hud.announce("THE ROUTERS KEPT A FRIEND OUT\nTurn on UPnP in your router, or let the friend host")
		"relay":
			arena.hud.announce("PLAYING OVER A RELAY\nBoth routers are strict, so the game goes a longer way")
		"lost":
			lost_line = true
			arena.play("lost_line")
		"came":
			arena.play("comes_in")
			arena.hud.calls()
		"in":
			if lost_line:
				arena.play("back_in")
				lost_line = false
			for id: int in mates.keys():
				drop_mate(id)
				arena.voices.gone(id) # the numbers may be others now
			for e: Enemy in arena.get_tree().get_nodes_in_group("allies"): # the player's own friendly zombies, from before there were friends, or under the player's old number
				e.whose = net.me
				pals[e.tag] = e
			waiting = not net.others().is_empty()
			ahead = false
			waited = 0
			kept.clear()
			if waiting:
				ask()
			else:
				meet_all()
		"left":
			arena.play("leaves_room")
			asking.erase(n[1])
			arena.hud.announce("%s IS GONE" % name_of(n[1]))
			forget(n[1])
			ahead = ahead and net.others().any(net.is_older) # a friend who slept too long comes back as the newest, and then the player's own game counts
			if waiting and net.others().is_empty(): # the game was the friend's, and nobody has told the player about that game
				waiting = false
				meet_all()
			elif leads():
				for e: Enemy in roll.values():
					if e.whose == n[1]:
						take(e)

# A friend is gone for good, and so is the friend's gun in the press.
func forget(id: int) -> void:
	drop_mate(id)
	arena.voices.gone(id)
	var machine = arena.press_stand()
	if machine and machine.press.whose == id:
		machine.press.give_back()
	for e: Enemy in roll.values():
		if e.kind == "gargoyle":
			e.watchers.erase(id)

func drop_mate(id: int) -> void:
	for e: Enemy in pals_of(id):
		drop_pal(e)
	if mates.has(id):
		mates[id].queue_free()
		mates.erase(id)
		wears.erase(id)
		wears2.erase(id)
	graves.erase(id)

# There's nobody else here, so every zombie is yours.
func meet_all() -> void:
	for e: Enemy in arena.get_tree().get_nodes_in_group("enemies"):
		if not e.is_physics_processing():
			go_live(e)
		enlist(e, net.me)

func enlist(e: Enemy, whose: int) -> void:
	roll[e.tag] = e
	e.whose = whose
	e.told = e.health
	e.told_gone = gone_of(e)
	arena.alive = roll.size()

# --- Every step ---

func step(delta: float) -> void:
	for f: Array in fallen:
		var e: Enemy = f[1] if is_instance_valid(f[1]) else null
		var fell: int = FELL * int(f[2] & 8 != 0)
		if e:
			e.told_gone = gone_of(e)
			net.tell("died", [f[0], gone_of(e), int(e.burst) | int(e.shattered) << 1 | int(e.kind == "floater" and e.leaking) << 4 | int(e.kind == "leech" and e.in_hand) << 5 | KABOOM * int(arena.city.kaboom.sweeping()) | TORCH * int(e.torch) | fell, e.kick])
		else:
			net.tell("died", [f[0], 0, f[2] | KABOOM * int(arena.city.kaboom.sweeping()) | fell, f[3]])
	fallen.clear()
	for c: Array in cuts: # after that, because only the dead can be cut
		net.tell("sliced", c)
	cuts.clear()
	for tag: int in pals.keys():
		if not is_instance_valid(pals[tag]):
			pals.erase(tag)
			net.tell("pal_falls", [tag]) # only the machine that moved the friendly zombie is believed
		elif mine(pals[tag]):
			report(pals[tag]) # what the friendly zombie has lost
	for tag: int in roll.keys():
		if not is_instance_valid(roll[tag]): # one that isn't there would keep the next floor away forever
			roll.erase(tag)
			continue
		var e: Enemy = roll[tag]
		e.sore -= delta
		report(e)
		if mine(e):
			continue
		e.unheard += delta
		if e.disturbed():
			take(e)
		elif e.unheard > UNHEARD and leads():
			take(e)
	arena.alive = roll.size()
	for m: Mate in mates.values():
		if m.sled:
			arena.player.sled.follows(m, m.sled, delta)
	for e: Enemy in arena.get_tree().get_nodes_in_group("bodies"):
		if e.touched > 0:
			e.touched -= delta
			if e.torn: # another part of a zombie who is dead already
				var gone := gone_of(e)
				if gone & ~e.told_gone:
					net.tell("ripped", [e.tag, gone])
				e.told_gone = gone
		e.torn = false
	think -= delta
	if think <= 0:
		think = 0.5
		hand_over()
		deny()
	help(delta)
	watch_over(delta)

# What has happened to the zombie here since the friends heard of the zombie.
func report(e: Enemy) -> void:
	if e.health != e.told:
		net.tell("hurt", [e.tag, e.health - e.told])
		e.told = e.health
		e.sore = GRUDGE
	if e.torn: # sometimes a moment after the shot
		e.torn = false
		var gone := gone_of(e)
		if gone & ~e.told_gone:
			net.tell("lost", [e.tag, gone, e.crawling and not e.stooped])
			e.told_gone = gone

# A zombie turns to a player who is clearly nearer, unless this player has just hurt the zombie, and leaves alone who can't fight.
func hand_over() -> void:
	var there := standing()
	if not there or there.size() == 1 and there.has(net.me):
		return
	for e: Enemy in roll.values():
		if not mine(e) or not e.calm():
			continue
		var best := -1
		var near: float = e.position.distance_to(arena.player.position) - NEARER - arena.noise.lure(net.me, e.position) if there.has(net.me) else INF
		if there.has(net.me) and (e.sore > 0 or e.came_back): # zombies that climbed back up came for one player
			continue
		for id: int in there:
			var far: float = e.position.distance_to(there[id]) - arena.noise.lure(id, e.position) # a loud player counts as nearer (noise.gd)
			if id != net.me and far < near:
				best = id
				near = far
		if best >= 0:
			e.turns += 1
			net.tell("yours", [e.tag, e.turns, best])
			give_up(e, best)

# A player who's down gets up again when a friend stands by for a while.
func help(delta: float) -> void:
	var by := false
	var other := false
	for id: int in mates:
		var m: Mate = mates[id]
		if net.silent(id) or m.away or arena.soul.gone.has(id) or m.global_position.distance_to(arena.player.position) > BY:
			continue
		by = by or not m.down
		other = other or m.down and not m.hauled # the hauler has to let go of the friend first
	var before := maxf(helped, helping)
	if by and (arena.player.last.lead() or arena.player.last.gone): # first the friends have to get the hauler off the player, and who fell off the tower has no body here
		by = false
	helped = move_toward(helped, 1.0 if by else 0.0, delta / HELP) if arena.player.down else 0.0
	helping = move_toward(helping, 1.0, delta / HELP) if other and not arena.player.down else 0.0
	var now := maxf(helped, helping)
	if now > before:
		arena.sounds.hauling_up(before, now)
	if helping >= 1:
		arena.hud.did("helped")
	if helped >= 1:
		helped = 0
		arena.player.get_up(40)

# When the game is over, and when all players can go on. All machines count along, and the leader says so.
func watch_over(delta: float) -> void:
	var anyone := false
	var fighting := false
	var in_menu := false
	var first := false
	var missing := false
	var shopping := false
	for id: int in net.here:
		var m: Mate = mates.get(id)
		if id != net.me and (not m or net.silent(id)):
			continue
		var is_away: bool = m.away if m else busy
		var is_down: bool = m.down if m else arena.player.down
		var is_up: bool = m.up if m else up
		anyone = anyone or is_down
		fighting = fighting or not is_down and not is_away
		in_menu = in_menu or not is_down and is_away
		first = first or is_up
		missing = missing or not is_up
		shopping = shopping or not is_up and not is_away
	all_down = all_down + delta if anyone and not fighting else 0.0
	time_left = (COME_BACK if in_menu else 1.0) - all_down
	if arena.player.last.together: # you're all on your way down, and one window is enough for everybody
		all_down = 0.0
		if leads() and not arena.over and arena.player.last.all_missed():
			net.tell("over", [arena.wave])
			arena.game_over()
	elif time_left <= 0 and not arena.over and leads() and not arena.player.last.takes_all():
		net.tell("over", [arena.wave])
		arena.game_over()
	all_up = all_up + delta if first and arena.next else 0.0
	goes_in = (WAITS if shopping else IN_MENU) - all_up
	if arena.next and first and (not missing or goes_in <= 0) and leads():
		net.tell("enter", [arena.wave + 1])
		enter(arena.wave + 1)

# What the display says about playing together: a line, a smaller line, and how far something has got (or -1). Empty if there's nothing to say.
func words() -> Array:
	if net.lost >= 0 and net.company:
		return ["THE LINE BROKE", "trying again", net.lost / Net.PATIENCE]
	if not net.been and not Net.Host.us:
		return ["LOOKING FOR THE HOST", "at home and on the internet", net.sought / Net.SEARCH]
	if waiting and net.others():
		return ["JOINING", "waiting for the others to tell you what's going on", -1]
	if arena.player.down and arena.player.last.lead():
		return ["THE DEAD HAVE YOU", "shoot the enemy off your leg, kick (V), hold on (F)", -1]
	if arena.soul.words():
		return arena.soul.words()
	if arena.player.down:
		return ["YOU'RE DOWN", "a friend next to you gets you up, and so does clearing the floor" if all_down <= 0 else "your friend is in the menu, and has %d seconds" % ceili(maxf(time_left, 0)), helped]
	if helping > 0:
		return ["HELPING", "stay close", helping]
	for id: int in mates:
		if mates[id].hauled and mates[id].visible and mates[id].global_position.distance_to(arena.player.position) < 9:
			return ["%s IS BEING DRAGGED AWAY" % name_of(id), "shoot the enemy off your friend's leg", -1]
	if arena.next and up:
		var late := net.others().filter(func(id: int) -> bool: return mates.has(id) and not mates[id].up and not net.silent(id)).map(name_of)
		if late:
			return ["WAITING FOR " + " AND ".join(late), "the next floor begins when everybody is up here, or in %d seconds" % ceili(maxf(goes_in, 0)), -1]
	elif arena.next and all_up > 0 and goes_in < 20 and not arena.shop:
		return ["YOUR FRIENDS ARE UPSTAIRS", "the next floor begins in %d seconds, for you too" % ceili(maxf(goes_in, 0)), goes_in / 20]
	return []

# --- Whose zombie ---

# From now on the zombie hunts the player.
func take(e: Enemy) -> void:
	e.turns += 1
	e.whose = net.me
	go_live(e)

func go_live(e: Enemy) -> void:
	e.unheard = 0
	e.track.clear()
	e.set_physics_process(true)
	e.glides()
	e.velocity = Vector3.ZERO
	e.spots.fill(Vector3.INF)
	e.think = 0
	e.unseen = 0
	e.strike = 9
	e.attack = maxf(e.attack, 0.4)
	if e.casting >= 0:
		e.stop_casting()
	e.taken_over()
	if has_body(e):
		Stake.show_on(e, false)
	Enemy.Brink.notice(e)
	if e.disturbed():
		return
	if e.flags & RISING:
		e.rising = clampf((e.ground - e.position.y) / (Enemy.DEPTH * e.size), 0, 1) * Enemy.RISE
	if e.flags & LIMP:
		e.limp()
		e.thrown = true

# A friend has the zombie now. Whatever the zombie was doing here ends.
func give_up(e: Enemy, to: int) -> void:
	var buried := e.rising > 0
	e.whose = to
	e.unheard = 0
	e.track.clear()
	e.flags = RISING if buried else 0 # the player's machine may have to go on with the zombie
	e.set_physics_process(false)
	e.glides()
	if e.clutch: # a friend pulled the zombie out of the player's hand
		e.clutch.let_go(false)
	if e.standing:
		e.standing.kill()
	if e.kind == "leech":
		if e.on or e.in_hand: # a friend got the parasite off the player
			e.let_go()
		e.flying = false
		e.leaping = false
		e.dazed = 0
		e.shown = -1
	if e.upset:
		e.upset.lets_go()
	if e.volts:
		e.volts.given_up()
	if e.burrow:
		e.burrow.ends()
	if e.feud and not e.feud.friend: # with a friendly zombie of this machine
		e.feud = null
	e.set_meta("given", clock)
	if e.parts:
		Ragdoll.gather(e)
	if has_body(e):
		for piece in e.pieces: # the zombie may have been getting up
			piece.node.position = piece.at
	Ragdoll.end_flight(e)
	e.hull.disabled = false
	e.held = 0
	e.thrown = false
	e.impact = 0
	e.ram = 0
	e.getting_up = 0
	if e.rouse:
		e.rouse.lets_go()
		e.rouse = null
	e.toppling = 0
	e.reeling = 0
	e.pinned = 0
	if e.stake:
		e.stake.let_go()
	e.kept = 0
	e.slipping = {}
	e.rising = 0.5 if buried else 0.0
	if e.frozen > 0:
		e.frozen = 0
		e.tint()
	if e.casting >= 0:
		e.stop_casting()

# What a friend's message says about a zombie. The player who took the zombie over last is right.
func claim(e: Enemy, by: int, turns: int) -> bool:
	if turns < e.turns or turns == e.turns and by < e.whose:
		return false
	if turns > e.turns or by != e.whose:
		e.turns = turns
		if by == net.me:
			e.whose = by
			go_live(e)
		else:
			give_up(e, by)
	return true

# --- How everything looks ---

func looks() -> PackedByteArray:
	var out := PackedByteArray([0, 0, 0, 0])
	out.encode_u32(0, int(clock * 1000))
	out.append_array(Mate.snap(arena.player, arena.wave, busy, up))
	var hands := Mate.snap_hands(arena.player)
	out.resize(out.size() + 2)
	out.encode_u16(out.size() - 2, hands.size())
	out.append_array(hands)
	out.append_array(Mate.snap_drones(arena.player, arena.wave))
	var waits := arena.hud.grave.lobby.block() as PackedByteArray if in_lobby() else PackedByteArray()
	out.append(waits.size())
	out.append_array(waits)
	var at := out.size()
	var own := roll.values().filter(mine) + pals_of(net.me)
	out.resize(at + own.size() * BYTES)
	for e: Enemy in own:
		pack(out, at, e)
		at += BYTES
	return out

func pack(out: PackedByteArray, at: int, e: Enemy) -> void:
	out.encode_u32(at, e.tag)
	out.encode_u16(at + 4, e.turns)
	out.encode_u16(at + 6, LIMP * int(not e.parts.is_empty()) | FROZEN * int(e.frozen > 0) | CRAWLS * int(e.crawling and not e.stooped) | STOOPS * int(not e.stooped.is_empty()) | FRENZY * int(e.frenzy > 0) | RAGE * int(e.rage > 0) | RISING * int(e.rising > 0) | STAKED * int(e.stake != null) | TEETERS * int(e.upset is Enemy.Brink) | SHOCKED * int(e.volts != null and e.volts.is_in()))
	Mate.put_place(out, at + 8, e.position - Vector3.UP * Arena.floor_y(arena.wave))
	out.encode_s16(at + 14, roundi(wrapf(e.rotation.y, -PI, PI) / PI * 32767))
	var more := e.shows()
	out[at + 88] = more[0]
	out[at + 89] = more[1]
	if e.kind == "leech":
		e.pack_links(out, at + 16)
	elif e.giant:
		e.tell_pose(out, at + 16)
	if not has_body(e):
		return
	var limp := not e.parts.is_empty()
	var pelvis: Dictionary = e.pieces[Enemy.HIPS]
	var hips: Transform3D = e.body.transform * pelvis.node.transform
	if limp:
		var from: Dictionary = pelvis if pelvis.has("part") else e.pieces[0] # cut in half: the body hangs from the chest then
		hips = e.global_transform.affine_inverse() * from.node.global_transform
		if from != pelvis:
			hips = hips.translated_local(-from.at)
	Mate.put_small(out, at + 16, hips.origin)
	for i in 11:
		var piece: Dictionary = e.pieces[i]
		var way: Basis = hips.basis if i == Enemy.HIPS else piece.node.basis
		if limp and i != Enemy.HIPS:
			way = Basis() if piece.has("gone") else (e.global_basis * hips.basis if i == 0 or piece.on == Enemy.HIPS else e.pieces[piece.on].node.global_basis).inverse() * piece.node.global_basis
		Mate.put_turn(out, at + 22 + i * 6, way.get_rotation_quaternion())

# How long the part about the player is: how the player looks, the player's gun and hands, and what the player has in the air. -1 if a piece is missing.
func after_mate(b: PackedByteArray) -> int:
	var at := 4 + Mate.BYTES
	if b.size() < at + 3:
		return -1
	at += 2 + b.decode_u16(at)
	if b.size() <= at:
		return -1
	at += 1 + b[at] * Mate.DRONE
	if b.size() <= at or b[at] not in [0, arena.hud.Grave.Lobby.BLOCK]:
		return -1
	at += 1 + b[at]
	return at if at <= b.size() else -1

func take_looks(from: int, b: PackedByteArray) -> void:
	var zombies_at := after_mate(b) # where the zombies begin
	if zombies_at < 0 or (b.size() - zombies_at) % BYTES:
		return
	var hands := 6 + Mate.BYTES
	var drones := hands + b.decode_u16(hands - 2)
	var at := b.decode_u32(0) / 1000.0
	if not mates.has(from):
		mates[from] = Mate.new(from)
		mates[from].arena = arena
		arena.game.add_child(mates[from])
		mates[from].arm = wears.get(from, {}) # news of the arm may have come before the first sight of the friend
		mates[from].arm2 = wears2.get(from, {})
		arena.player.graft2.tells()
		arena.player.graft.tells() # and the friend may not have heard of the player's arm
	asking.erase(from)
	var m: Mate = mates[from]
	if not m.take(b.slice(4, 4 + Mate.BYTES), at, arena.wave, b.slice(hands, drones)):
		return
	var waits := drones + 1 + b[drones] * Mate.DRONE
	m.take_drones(b.slice(drones, waits), at)
	if b[waits]:
		graves[from] = b.slice(waits + 1, zombies_at)
	else:
		graves.erase(from)
	for i in range(zombies_at, b.size(), BYTES):
		var pal: Variant = pals.get(b.decode_u32(i))
		var e: Enemy = pal if is_instance_valid(pal) else roll.get(b.decode_u32(i))
		if not e or (e.whose != from if e == pal else not claim(e, from, b.decode_u16(i + 4))):
			continue
		e.unheard = 0
		if e.parts: # the zombie has just been thrown here
			continue
		wear(e, b.decode_u16(i + 6))
		var turns: Array = e.links_of(b, i + 16) if e.kind == "leech" else e.pose_of(b, i + 16) if e.giant else range(11 if has_body(e) else 0).map(func(k: int) -> Quaternion: return Mate.turn_of(b, i + 22 + k * 6))
		var where := Mate.place(b, i + 8) + Vector3.UP * Arena.floor_y(m.wave)
		if not e.track: # the zombie was another player's, so the track starts from where the zombie is
			e.track.append([at - 0.1, e.position, e.rotation.y, e.body.transform * e.pieces[Enemy.HIPS].node.position if has_body(e) else Vector3.ZERO,
				e.pieces.slice(0, 11).map(func(p: Dictionary) -> Quaternion: return p.node.quaternion) if has_body(e) else e.pose_now() if e.giant else turns, b[i + 88], b[i + 89]])
		e.track.append([at, where, b.decode_s16(i + 14) / 32767.0 * PI, Mate.small(b, i + 16), turns, b[i + 88], b[i + 89]])

# What the player can see on the zombie, or the player's guns ask about.
func wear(e: Enemy, flags: int) -> void:
	if flags == e.flags:
		return
	var new := flags ^ e.flags
	e.flags = flags
	if new & FROZEN:
		if flags & FROZEN:
			e.frozen = Enemy.FREEZE_TIME
			e.skin.emission = Color("2f9ae0")
			e.skin.emission_energy_multiplier = 0.5
			arena.play("freeze", e.position)
		else:
			e.frozen = 0
			e.tint()
	if new & CRAWLS and flags & CRAWLS and not e.crawling and has_body(e):
		e.crawling = true
		e.set_hull()
	if new & STOOPS and has_body(e):
		e.stoops(flags & STOOPS != 0)
	if new & FRENZY:
		e.excite(1.0 if flags & FRENZY else 0.0)
	if new & STAKED and has_body(e):
		Stake.show_on(e, flags & STAKED)
	if new & RAGE:
		e.rage = 0.01 if flags & RAGE else 0.0
		e.usual_eyes()
	e.rising = 0.5 if flags & RISING else 0.0

# Crows and parasites aren't made of pieces.
static func has_body(e: Enemy) -> bool:
	return e.pieces.size() >= 11 and not e.giant

func show_puppet(e: Enemy, at: float, delta: float) -> void:
	var now := Mate.between(e.track, at)
	if not now:
		return
	var a: Array = now[0]
	var b: Array = now[1]
	var t: float = now[2]
	if e.disturbed(): # the zombie will be the player's in the next step
		return
	if e.holds_still(b[5]):
		e.show_as(b[5], b[6], delta)
		return
	var last_spot := e.position
	e.position = Mate.catch_up(last_spot, now, delta)
	e.rotation.y = lerp_angle(a[2], b[2], t)
	if not has_body(e):
		if e.giant:
			e.show_pose(a[4], b[4], t)
		elif e.kind == "leech" and b[5] > 0: # out of the parasite's host
			e.show_links(a[4], b[4], t)
		e.show_as(b[5], b[6], delta)
		return
	# Interpolate the zombies' footsteps locally, without sending more messages.
	if e.kind in Enemy.PEOPLE and e.position.distance_squared_to(arena.player.position) < 100:
		var moved := Vector2(e.position.x - last_spot.x, e.position.z - last_spot.z).length()
		if moved < 0.32 and absf(e.position.y - last_spot.y) < 0.08 and e.rising <= 0 and not e.frozen:
			e.puppet_stride += moved
			if e.puppet_stride >= e.two_steps() * 0.5:
				e.puppet_stride = 0
				arena.play("crawl" if e.crawling else "scramble" if e.kind == "runner" else "shuffle", e.position, e.throat, -2)
	e.body.transform = Transform3D(Basis.from_scale(Vector3.ONE * e.size), Vector3.ZERO)
	e.pieces[Enemy.HIPS].node.position = a[3].lerp(b[3], t) / e.size
	e.flinch = move_toward(e.flinch, 0, delta * 4)
	for i in 11:
		if not e.pieces[i].has("gone") or i == Enemy.HIPS:
			e.pieces[i].node.quaternion = a[4][i].slerp(b[4][i], t)
	if e.flinch > 0: # what the player did to the zombie shows at once
		e.pieces[0].node.rotate_object_local(Vector3.RIGHT, 0.4 * e.flinch)
	e.show_as(b[5], b[6], delta)

# --- What happens ---

func take_in(m: Array) -> void: # [from, how often the friend started again, what happened, how things look]
	for message: Array in m[2]:
		if message[0] in ["hello", "state", "again", "graft", "graft_right", "ears"]:
			hear(m[0], message[0], message[1])
		elif m[1] != net.again & 255:
			continue
		elif waiting:
			kept.append([m[0], message])
		else:
			hear(m[0], message[0], message[1])
		if finished:
			return
	if not waiting and m[1] == net.again & 255 and m[3]:
		take_looks(m[0], m[3])

# Whether the values are what the values should be, with nothing that isn't a number or is off the map. The values come from other people's computers.
static func fits(v: Array, kinds: Array) -> bool:
	if v.size() != kinds.size():
		return false
	for i in v.size():
		if typeof(v[i]) != kinds[i] or kinds[i] == TYPE_FLOAT and not absf(v[i]) < 1e4 or kinds[i] == TYPE_VECTOR3 and not v[i].length() < 1e4:
			return false
	return true

# What came in, by the name of the message. The function behind a name checks the values first (`fits`), because the values come from other people's computers.
func hear(from: int, what: String, v: Array) -> void:
	match what:
		"hello": hear_hello(from, v)
		"state":
			if v.size() == 2 and v[0] is Dictionary and v[1] is bool and is_state(v[0]):
				hear_state(from, v[0], v[1])
		"born": hear_born(v)
		"hurt": hear_hurt(v)
		"lost": hear_lost(v)
		"charred": hear_charred(v)
		"chilled": hear_chilled(v)
		"ripped": hear_ripped(v)
		"died": hear_died(v)
		"yours": hear_yours(v)
		"wave": hear_wave(v)
		"arrive": hear_arrive(v)
		"rope", "leg", "bone":
			if arena.arrival:
				arena.arrival.hear(from, what, v)
		"lobby":
			if in_lobby():
				arena.hud.grave.lobby.hear(from, v)
		"clear": hear_clear(v)
		"enter": hear_enter(v)
		"want_way": hear_want_way(v)
		"way": hear_way(v)
		"want_more": hear_want_more(v)
		"press": hear_press(from, v)
		"owed", "wall", "loose", "hush", "now", "waits", "returns": arena.debt.hear(from, what, v) # zombies that were thrown off, and climb back up
		"toll": hear_toll(v)
		"lit": hear_lit(v)
		"smothered": hear_smothered(v)
		"dark": hear_dark(v)
		"collar": hear_collar(from, v)
		"breath": hear_breath(v)
		"horde": hear_horde(v)
		"horde_falls": hear_horde_falls(v)
		"hands": hear_hands(v)
		"tide": hear_tide(v)
		"dumb": hear_dumb(v)
		"last": hear_last(v)
		"want_bell": hear_want_bell(v)
		"bell": hear_bell(v)
		"above": hear_above(v)
		"unpress": hear_unpress(from, v)
		"bet": arena.bets.hear(v)
		"show":
			if arena.studio and arena.studio.live:
				arena.studio.live.hear(v)
		"carry": arena.carriers.hear(from, v) # what a carrier brought, and where the load is now
		"pull": hear_pull(v)
		"catches": hear_catches(v)
		"goal": hear_goal(v)
		"job":
			if arena.job:
				arena.job.hear(v)
		"pipe": hear_pipe(v)
		"marked": hear_marked(v)
		"rig_falls": # on a floor that is over without the job (derrick.gd)
			if fits(v, [TYPE_INT]) and v[0] == arena.wave and arena.rig and arena.rig.derrick:
				arena.rig.derrick.blows(true)
		"noose": arena.ropes.hear(from, v)
		"pit": hear_pit(v)
		"gap": hear_gap(v)
		"shell": hear_later(from, what, v) if mates.has(from) and ("push" in v or "open" in v) else hear_shell(v) # a door opens as the friend's hand gets there
		"plunge": hear_plunge(v)
		"smash": hear_smash(v)
		"ramming": hear_ramming(v)
		"hole": hear_hole(v)
		"blocks": hear_blocks(v)
		"wrecked": hear_wrecked(v)
		"heat": hear_heat(v)
		"blaze": hear_blaze(v)
		"fell", "torn": hear_fell(what, v)
		"worm": arena.worm.hear(from, v)
		"collector": arena.collector.hear(from, v)
		"soul": arena.soul.hear(from, v)
		"bowels":
			if arena.bowels:
				arena.bowels.hear(v)
		"rift":
			if arena.rift:
				arena.rift.hear(v)
		"lean", "chain", "chain_goes", "rail", "loosens", "crane_home": hear_crane(what, v)
		"lock", "lock_goes": # of the slab over the player (slab.gd)
			if v and v[0] is int and arena.slab and arena.slab.number == v[0]:
				arena.slab.hear(what, v)
		"train":
			if arena.train:
				arena.train.hear(v)
		"cage": # the lift beside the broken stairs. "lift" is what the gravity gun does with a friend
			if arena.lift:
				arena.lift.hear(v)
		"hangs": hear_hangs(from, v)
		"wrist": hear_wrist(from, v)
		"all_fall": hear_all_fall(v)
		"stairs": hear_stairs(v)
		"missed": arena.player.last.missed[from] = true
		"window": hear_window(v)
		"cradle": hear_cradle(from, v)
		"lift": hear_lift(from, what, v)
		"throw": hear_throw(from, what, v)
		"shook": hear_shook(from, what, v)
		"breaks": hear_breaks(from, what, v)
		"knock": hear_knock(from, v)
		"halved": hear_halved(v)
		"shot", "noise", "bits", "falls", "rubble", "wounds", "bodies", "sliced", "loosed", "chained", "snapped", "sled", "thing", "hose": hear_later(from, what, v)
		"ice": hear_ice(v)
		"rest": arena.rest.hear(from, v) # what crawls to the grave (rest.gd)
		"sky": hear_sky(v)
		"boom": hear_boom(v)
		"kaboom": hear_kaboom(v)
		"topple": hear_topple(v)
		"giant_hand", "giant_hurt":
			if is_instance_valid(arena.city.colossus.hand):
				arena.city.colossus.hand.call("hear" if what == "giant_hand" else "hear_hurt", v)
		"giant": arena.city.colossus.hear_state(v[0] if v else null)
		"freefall": hear_freefall(v)
		"landed": hear_landed(v)
		"detonates": hear_drone_bang(v)
		"spit": hear_spit(v)
		"graft": hear_graft(from, v)
		"graft_right": hear_graft(from, v, true)
		"arm": hear_arm(from, v)
		"lifts": hear_lifts(from, v)
		"pal": # and one of the three is up
			if fits(v, [TYPE_INT]):
				hears_pal(from, v[0])
		"pal_here": hear_pal_here(from, v)
		"pal_falls": hear_pal_falls(from, v)
		"pal_hit":
			if fits(v, [TYPE_INT, TYPE_INT]) and is_instance_valid(pals.get(v[0])) and mine(pals[v[0]]):
				pals[v[0]].feud.shot(clampi(v[1], 0, 100000))
		"staff": takes_away(from, "staffs", v)
		"doll": takes_away(from, "dolls", v)
		"wings": takes_away(from, "lost_wings", v)
		"wings_off": hear_wings_off(v)
		"laid": hear_laid(v)
		"lies": arena.Graft.lies_too(arena, v) # and this arm has just come off a zombie, or off the friend
		"heard": hear_heard(v)
		"slam": hear_slam(v)
		"deed": hear_deed(v)
		"chip": hear_chip(v)
		"watch": hear_watch(from, v)
		"raise": hear_raise(v)
		"raised":
			if v.size() == 2 and v[0] is int and v[1] is Array:
				hear_raised(v[0], v[1])
		"ruined": hear_ruined(v)
		"haunt": arena.Haunt.of(arena).hear(from, v) # a friend with a phone plays the tower, in the game of a player here
		"stroke": hear_stroke(v)
		"fate": hear_fate(from, v)
		"over": hear_over(v)
		"want_again": hear_want_again()
		"again": hear_again(v)
		"ears": arena.voices.hear_ears(from, v)
		"loud": arena.noise.hear(from, v)

# A new friend, who needs to know everything.
func hear_hello(from: int, v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_BOOL]):
		if not asking.has(from):
			arena.hud.announce("%s IS HERE" % name_of(from))
		asking[from] = true
		if leads() and not arena.player.last.together: # nobody can join in the middle of a fall. The friend asks again
			asked = true

func hear_born(v: Array) -> void:
	if v.size() == 2 and v[0] is Array and v[1] is int:
		if v[1] >= 0:
			arena.to_spawn = mini(v[1], MOST)
		raise(v[0])

func hear_hurt(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_INT]) and roll.has(v[0]):
		feel(roll[v[0]], v[1])

func hear_lost(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_INT, TYPE_BOOL]) and (roll.has(v[0]) or is_instance_valid(pals.get(v[0]))):
		lose(roll[v[0]] if roll.has(v[0]) else pals[v[0]], v[1], v[2])

func hear_charred(v: Array) -> void:
	var e := anyone(v[0]) if fits(v, [TYPE_INT]) else null
	if e and has_body(e):
		arena.untold(e.blacken)

func hear_chilled(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_FLOAT]) and roll.has(v[0]) and roll[v[0]].skin and roll[v[0]].frozen <= 0:
		roll[v[0]].cold = maxf(roll[v[0]].cold, clampf(v[1], 0, 0.99))
		roll[v[0]].turn_blue()

func hear_ripped(v: Array) -> void:
	var e := body_of(v[0]) if fits(v, [TYPE_INT, TYPE_INT]) else null
	if e and has_body(e):
		arena.untold(func() -> void:
			unload(e, v[1])
			for i in range(1, mini(e.pieces.size(), e.own)):
				if v[1] >> i & 1 and not e.pieces[i].has("gone"):
					e.sever(i, e.random_direction() * 3 + Vector3.UP * 3))

func hear_died(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_VECTOR3]):
		bury(v[0], v[1], v[2], v[3])

func hear_yours(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_INT, TYPE_INT]) and roll.has(v[0]):
		claim(roll[v[0]], v[2], v[1])

# Whether this player is where friends gather before the climb and after the climb (lobby.gd), and the friends should see the player there.
func in_lobby() -> bool:
	var grave: Variant = arena.hud.grave if arena.hud else null
	return grave != null and grave.lobby != null and grave.lobby.is_here()

# A friend has left the menu, and the helicopter is on the way for everybody (arrival.gd).
func hear_arrive(v: Array) -> void:
	if fits(v, [TYPE_FLOAT]) and v[0] >= -arena.Arrival.LETTERS and v[0] < arena.Arrival.GONE and arena.wave == 0 and not arena.arrival and not arena.over:
		arena.untold(arena.arrives.bind(v[0]))

func hear_wave(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_INT]):
		if v[0] == 1 and arena.wave == 0:
			arena.start_wave()
		if v[0] == arena.wave:
			arena.to_spawn = clampi(v[1], 0, MOST)

func hear_clear(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_BOOL, TYPE_ARRAY]) and v[0] == arena.wave and not arena.next:
		Floors.hears(v[2])
		arena.rush.won = v[1]
		arena.to_spawn = 0
		for e: Enemy in roll.values(): # nobody should be left
			bury(e.tag, 0, 8, Vector3.ZERO)
		if arena.crane:
			arena.crane.down_now()
		if arena.rig and arena.rig.derrick:
			arena.rig.derrick.has_to_go()
		arena.floor_cleared()

func hear_enter(v: Array) -> void:
	if fits(v, [TYPE_INT]):
		enter(v[0])

func hear_want_way(v: Array) -> void:
	if v.size() == 1 and v[0] is Dictionary and is_offered(v[0]) and leads():
		arena.choose_way(v[0])

func hear_way(v: Array) -> void:
	if v.size() == 2 and v[0] is int and v[1] is Dictionary and v[0] == arena.wave and is_offered(v[1]):
		arena.choose_way(v[1], true)

func hear_want_more(v: Array) -> void:
	if fits(v, [TYPE_INT]) and leads():
		arena.wake(clampi(v[0], 0, 12))

# The friend's gun goes into the Black Forge, and nobody else's until that gun is out again.
func hear_press(from: int, v: Array) -> void:
	var machine = arena.press_stand()
	if fits(v, [TYPE_INT, TYPE_STRING, TYPE_INT]) and v[0] == arena.wave and machine and mates.has(from) and Arena.Guns.ALL.has(v[1]) and v[2] in range(Arena.Guns.MAX_LEVEL):
		if machine.press.at >= 0 and machine.press.whose < 0: # both at once: the lower number was first
			if net.me < from:
				return
			arena.player.loadout.keep_gun()
			arena.cash += machine.PAP_PRICES[machine.press.level]
			arena.hud.announce("%s WAS FASTER" % name_of(from))
		machine.press.take(v[1], v[2], mates[from].guns[0].global_transform, from)

func hear_toll(v: Array) -> void:
	if fits(v, [TYPE_VECTOR3, TYPE_FLOAT]):
		arena.player.smith.hush(v[0], clampf(v[1], 0, 5))

func hear_lit(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_FLOAT]) and roll.has(v[0]):
		arena.player.smith.light(roll[v[0]], clampf(v[1], 0, 9), 0)

func hear_smothered(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_FLOAT]) and roll.has(v[0]) and mine(roll[v[0]]):
		roll[v[0]].lose_track(clampf(v[1], 0, 6))

# What moves in the mystery box, while a friend's arm is in there.
func hear_dark(v: Array) -> void:
	var box = arena.mystery()
	if fits(v, [TYPE_INT, TYPE_STRING, TYPE_COLOR]) and v[0] == arena.wave and box and v[1] in Arena.Shop.Hole.SAYS:
		box.hole.shows(v[1], v[2])

func hear_collar(from: int, v: Array) -> void:
	if fits(v, [TYPE_INT]) and v[0] == net.me and mates.has(from) and mates[from].global_position.distance_to(arena.player.position) < 4:
		arena.player.reach.pulled()

# The floor gets dark on one side.
func hear_breath(v: Array) -> void:
	if v.size() == 7 and fits(v.slice(0, 6), [TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT, TYPE_STRING]) and v[0] == arena.wave and are_places(v[6]):
		arena.rush.mood = "breath"
		arena.rush.inhale(v[1], v[2], v[3], clampf(v[4], 0.5, 14), v[5], v[6])

# Thousands climb up that side.
func hear_horde(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_VECTOR2I, TYPE_VECTOR2I]) and v[0] == arena.wave and v[2] in arena.Floors.WAYS:
		arena.horde.begins(arena.horde.wall_at(v[1], v[2]))

# The horde falls, with so many enemies.
func hear_horde_falls(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_INT]) and v[0] == arena.wave:
		arena.horde.falls(clampi(v[1], 0, 200))

# The hands come up in other places than the friends thought.
func hear_hands(v: Array) -> void:
	if v.size() == 2 and v[0] is int and v[0] == arena.wave and are_places(v[1]) and arena.rush.breathing > 0:
		arena.rush.reach_up(v[1])

func hear_tide(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_STRING]) and v[0] == arena.wave:
		arena.rush.turns_to(v[1])

func hear_dumb(v: Array) -> void:
	if fits(v, [TYPE_INT]) and v[0] == arena.wave and arena.rush.bell and not arena.next:
		arena.rush.bell.fall_silent()

func hear_last(v: Array) -> void:
	if fits(v, [TYPE_INT]) and roll.has(v[0]):
		arena.rush.turn_last(roll[v[0]])

func hear_want_bell(v: Array) -> void:
	if fits(v, [TYPE_INT]) and v[0] == arena.wave and leads():
		arena.rush.ring()

func hear_bell(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_FLOAT]) and v[0] == arena.wave:
		arena.rush.rings(clampf(v[1], 1, 999))

func hear_above(v: Array) -> void:
	if v.size() == 3 and v[0] is int and v[1] is Array and v[2] is int and v[0] == arena.wave and arena.next:
		arena.rush.above.hear(v[1], v[2])

func hear_unpress(from: int, v: Array) -> void:
	var machine = arena.press_stand()
	if fits(v, [TYPE_INT]) and v[0] == arena.wave and machine and machine.press.whose == from:
		machine.press.give_back()

# A friend at a generator or a valve.
func hear_pull(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_INT]) and arena.goal and arena.goal.number == v[0] and arena.goal.kind in ["power", "blowout"] and v[1] in range(3) and leads():
		arena.goal.pull(v[1])

# The old generator, on a floor the player has been on before.
func hear_catches(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_INT]) and arena.relic and arena.relic.number == v[0] and arena.relic.old:
		arena.relic.catches(v[1])

# How far the job on this floor is.
func hear_goal(v: Array) -> void:
	if v.size() == 3 and v[0] is int and v[1] is Array and v[2] is int and arena.goal and arena.goal.number == v[0]:
		arena.goal.hear(v[1], v[2])

# A friend has hit a gas pipe on the bridge.
func hear_pipe(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_INT, TYPE_FLOAT]) and arena.goal and arena.goal.number == v[0] and arena.goal.bridge and arena.goal.bridge.is_open():
		arena.untold(arena.goal.bridge.strain.bind(v[1], clampf(v[2], 0, 1), arena.goal.bridge.look.pipe_at(clampi(v[1], 0, 2))))

func hear_marked(v: Array) -> void:
	if fits(v, [TYPE_INT]) and arena.goal and arena.goal.kind == "marked" and arena.goal.marks.size() < 3:
		arena.goal.wear(v[0])
		if roll.has(v[0]): # if the zombie hunts the player, the player's machine has to know
			roll[v[0]].max_health = int(roll[v[0]].max_health * arena.goal.TOUGH)
			roll[v[0]].speed *= 1.25
			roll[v[0]].excite(0.5)

# A friend's pit opened.
func hear_pit(v: Array) -> void:
	if fits(v, [TYPE_VECTOR3, TYPE_FLOAT, TYPE_BOOL]):
		var hole := Kit.Pit.new()
		hole.arena = arena
		hole.deep = v[2]
		hole.lasts = Kit.Pit.HOLDS * (Kit.Pit.LONGER.time if v[2] else 1.0)
		hole.from_friend = true
		hole.position = v[0] # first, because the pit opens at once
		hole.rotation.y = v[1]
		arena.game.add_child(hole)

# A friend's iron coffin has gone through the parapet there.
func hear_gap(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_VECTOR3, TYPE_FLOAT]) and v[0] == arena.wave and v[2] > 0.5 and v[2] < 6:
		arena.only_here(arena.Holes.Wreck.gap.bind(arena, v[1], v[2]))

func hear_shell(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_STRING, TYPE_VECTOR2I, TYPE_VECTOR3]): # not one that you've left
		arena.untold(func() -> void:
			if arena.shell and arena.shell.number == v[0]:
				arena.shell.hear(v[1], v[2], v[3].limit_length(1))
			elif v[0] > arena.wave:
				arena.on_floor(v[0], "shell", "hear", [v[1], v[2], v[3].limit_length(1)]))

# Over the edge, and the place where the zombie comes down.
func hear_plunge(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_INT, TYPE_VECTOR3, TYPE_FLOAT, TYPE_BOOL]) and anyone(v[0]) and has_body(anyone(v[0])) and v[3] >= -2 and v[3] < arena.city.street.spots.size():
		arena.city.street.drops(anyone(v[0]), v[1], v[2].limit_length(60), {i = v[3], at = v[4], secs = clampf(v[5], 0.1, 20)}, v[6])

func hear_smash(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_VECTOR2I, TYPE_VECTOR3]): # `on_floor` leaves out what broke on a floor that you've left
		arena.untold(arena.on_floor.bind(v[0], "", "smash", [v[1], v[2]]))

# A friend's brute went through the parapet (ride.gd).
func hear_ramming(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_VECTOR3]) and v[0] == arena.wave:
		arena.untold(arena.player.grabs.Ride.tears_out.bind(arena, v[1]))

# A friend's shot met a wall.
func hear_hole(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_VECTOR3, TYPE_FLOAT, TYPE_VECTOR3, TYPE_INT]):
		if v[4] > 0:
			arena.on_floor(v[0], "holes", "picks", [v[1], mini(v[4], 60), v[3].limit_length(1)])
		else:
			arena.on_floor(v[0], "holes", "hits", [v[1], clampf(v[2], 0, 1.4), v[3].limit_length(1)])

# Which blocks of some cells are gone for a friend, now that nobody shoots there any more.
func hear_blocks(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_PACKED_BYTE_ARRAY]) and v[1].size() in range(1, 9000):
		arena.on_floor(v[0], "holes", "joins", [Arena.Memory.unpack(v[1])])

# Everything that is broken for a friend whose line broke.
func hear_wrecked(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_ARRAY]):
		arena.untold(arena.on_floor.bind(v[0], "holes", "adds_broken", [v[1]]))

# A friend's fire touches something.
func hear_heat(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_VECTOR3, TYPE_FLOAT]) and v[0] == arena.wave and leads():
		arena.blaze.heat(v[1], clampf(v[2], 0, 8))

# Something caught fire.
func hear_blaze(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_VECTOR2I, TYPE_VECTOR3, TYPE_INT]) and v[0] == arena.wave and not arena.holes.waits(arena.blaze.starts.bind(v[1], v[2], v[3])):
		arena.blaze.starts(v[1], v[2], v[3])

# A cell of a wall came down, or of the floor.
func hear_fell(what: String, v: Array) -> void:
	arena.untold(func() -> void:
		if what == "fell" and fits(v, [TYPE_INT, TYPE_VECTOR2I, TYPE_VECTOR3]):
			arena.on_floor(v[0], "holes", "falls_too", [v[1], v[2].limit_length(1)])
		elif what == "torn" and fits(v, [TYPE_INT, TYPE_VECTOR3]):
			arena.on_floor(v[0], "holes", "pit", [v[1]]))

func hear_crane(what: String, v: Array) -> void:
	if v and v[0] is int and arena.crane and arena.crane.number == v[0]:
		arena.crane.hear(what, v)

# The friend went over the edge.
func hear_hangs(from: int, v: Array) -> void:
	if fits(v, [TYPE_INT]) and v[0] == arena.wave and mates.has(from) and not arena.next:
		arena.hud.announce("%s WENT OVER\nF at the edge takes your friend's hand" % name_of(from))

# A friend's hand at the edge (wrist.gd).
func hear_wrist(from: int, v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_INT]) and v[0] == net.me and mates.has(from):
		if v[1] in [3, 4]:
			if arena.player.edge.helping and arena.player.edge.helping.id == from:
				arena.player.edge.helping.hears(v[1])
		else:
			arena.player.last.wrist(from, v[1])

# Nobody was left standing, so everybody falls.
func hear_all_fall(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_INT, TYPE_PACKED_BYTE_ARRAY, TYPE_ARRAY, TYPE_ARRAY]) and v[0] == arena.wave and v[0] > 1 and v[2].size() < 30000 and net.me in v[3]:
		arena.player.last.plunge(v[2], clampi(v[1], 0, 1), v[3], v[4])

# Out of the dark, after a fall.
func hear_stairs(v: Array) -> void:
	if fits(v, [TYPE_INT]) and v[0] == arena.wave and arena.is_dark():
		arena.player.last.opens_up()

# A friend got in, and the player too.
func hear_window(v: Array) -> void:
	if fits(v, [TYPE_INT]) and v[0] == arena.wave and arena.player.last.together:
		arena.player.last.pulled_in()

# The friend has fallen, and hangs under the edge there.
func hear_cradle(from: int, v: Array) -> void:
	if fits(v, [TYPE_VECTOR3, TYPE_VECTOR3]):
		arena.player.last.hang_cradle(v[0], v[1])
		arena.hud.announce("%s FELL\nHaul your friend up at the edge" % name_of(from))

# A friend's gravity gun has another player, or lets go of the player (flight.gd).
func hear_lift(from: int, what: String, v: Array) -> void:
	if fits(v, [TYPE_INT]) and mates.has(from) and (v[0] < 0 or v[0] == net.me or mates.has(v[0])):
		arena.player.flight.hear(from, what, v)

func hear_throw(from: int, what: String, v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_VECTOR3, TYPE_BOOL, TYPE_VECTOR3]) and mates.has(from):
		arena.player.flight.hear(from, what, v)

func hear_shook(from: int, what: String, v: Array) -> void:
	if fits(v, [TYPE_INT]):
		arena.player.flight.hear(from, what, v)

# The friend came down there, and the floor didn't like the landing.
func hear_breaks(from: int, what: String, v: Array) -> void:
	if fits(v, [TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT, TYPE_INT]) and v[1].length() > 0.5:
		arena.player.flight.hear(from, what, v)

# The friend ran into a player, maybe this player.
func hear_knock(from: int, v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_VECTOR3]) and v[0] == net.me and mates.has(from) and mates[from].global_position.distance_to(arena.player.position) < 4:
		arena.player.fall.knocked(v[1])

# A blade has cut a parasite in half.
func hear_halved(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3]) and roll.has(v[0]) and roll[v[0]].kind == "leech" and v[1].length() > 0.5:
		var e: Enemy = roll[v[0]]
		dead[e.tag] = true
		roll.erase(e.tag)
		arena.alive = roll.size()
		if not mine(e):
			e.whose = net.me
			go_live(e)
		if e.on or e.in_hand:
			e.let_go()
		arena.untold(e.halve.bind(Vector3.ZERO, v[1].normalized(), v[2], 0, 6.0))

# What goes with how the friend looks is shown when the friend's body gets there.
func hear_later(from: int, what: String, v: Array) -> void:
	if mates.has(from):
		due.append([clock + Mate.BEHIND, from, what, v])

func hear_ice(v: Array) -> void:
	if fits(v, [TYPE_VECTOR3, TYPE_FLOAT]):
		arena.untold(arena.player.smith.glaze.bind(v[0], clampf(v[1], 0, 30), true))

func hear_sky(v: Array) -> void:
	if fits(v, [TYPE_VECTOR3, TYPE_BOOL]): # whether the lightning hits what's there, or a player's weather vane called the lightning
		if v[1]:
			arena.city.bolt.home(v[0])
		else:
			arena.city.lightning(v[0])

func hear_boom(v: Array) -> void:
	if fits(v, [TYPE_VECTOR3, TYPE_FLOAT, TYPE_STRING]) and v[2] in ["", "meat", "masonry", "airburst", "rocket", "detonate", "core_burst", "plate_rain"]:
		arena.untold(arena.explode.bind(v[0], clampf(v[1], 0.5, 12), v[2]))

func hear_kaboom(v: Array) -> void:
	if fits(v, [TYPE_VECTOR3]) and (v[0] * Vector3(1, 0, 1)).length() > 0.5:
		arena.kaboom((v[0] * Vector3(1, 0, 1)).normalized())

# The skyscraper falls: on which floor, and how long ago.
func hear_topple(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_FLOAT]) and v[0] in range(1, 1000):
		arena.city.topple.begin(v[0], clampf(v[1], 0, 99))

# The floor breaks away under everybody.
func hear_freefall(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_INT, TYPE_VECTOR3]) and v[0] == arena.wave and arena.freefall.how == "":
		arena.freefall.begin(v[1], v[2])

func hear_landed(v: Array) -> void:
	if fits(v, [TYPE_INT]) and v[0] == arena.wave and arena.freefall.how == "" and arena.freefall.broke == v[0]:
		arena.freefall.settles()

# A friend's kamikaze drone went off (dart.gd).
func hear_drone_bang(v: Array) -> void:
	if fits(v, [TYPE_VECTOR3, TYPE_FLOAT]):
		Kit.Dart.blaze(arena, v[0], clampf(v[1], 1.0, Kit.Dart.WIDER))

func hear_spit(v: Array) -> void:
	if fits(v, [TYPE_VECTOR3, TYPE_VECTOR3, TYPE_BOOL, TYPE_BOOL]) and arena.get_tree().get_node_count_in_group("acid") < SPAT:
		var orb := Orb.new()
		orb.arena = arena
		orb.position = v[0]
		orb.velocity = v[1]
		orb.flesh = v[2]
		orb.at_enemies = v[3]
		orb.ours = false
		arena.game.add_child(orb)
		arena.play("lob" if orb.flesh else "shield_spit" if orb.at_enemies else "spit", orb.position)

# Whose arm the friend has on now.
func hear_graft(from: int, v: Array, right := false) -> void:
	(wears2 if right else wears)[from] = arena.Graft.heard(v)
	if mates.has(from):
		mates[from].set("arm2" if right else "arm", (wears2 if right else wears)[from])

# The friend has taken an arm that lay here as well.
func hear_arm(from: int, v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_INT]):
		arena.player.graft.friend_took(v[0], v[1], from)
		arena.player.graft2.friend_took(v[0], v[1], from)

# A friend raises three friendly zombies with the staff: which bodies get up, and where the others dig out of the ground.
func hear_lifts(from: int, v: Array) -> void:
	if v.size() == 2 and v[0] is Array and v[1] is Array and v[0].size() + v[1].size() <= arena.Feud.MANY and mates.has(from) \
			and v[0].all(func(s: Variant) -> bool: return s is Array and fits(s, [TYPE_INT, TYPE_VECTOR3, TYPE_FLOAT])) and v[1].all(func(at: Variant) -> bool: return at is Vector3 and at.length() < 1e4):
		arena.Feud.raises(arena, mates[from].staff_light, v)
		arena.play("staff_call", mates[from].staff_light())

func hear_pal_here(from: int, v: Array) -> void:
	if v.size() == 1 and v[0] is Array and is_whole(v[0]) and v[0][4] == from:
		adds_pal(v[0])

func hear_pal_falls(from: int, v: Array) -> void:
	if fits(v, [TYPE_INT]) and is_instance_valid(pals.get(v[0])) and pals[v[0]].whose == from:
		dead[v[0]] = true
		drop_pal(pals[v[0]])

# --- What lies on the floor for one player: a staff, a doll, a pair of wings ---

# Each thing has a number (`who`), the same on every machine: the number of the dead enemy, whose thing every machine lays down alone, or one that the machine of the player made up.
const LAID := ["staffs", "dolls", "lost_wings"]

# What a player lays down has to be told.
func lays(b: RigidBody3D) -> void:
	if not arena.quiet:
		net.tell("laid", said_of(b))

func said_of(b: RigidBody3D) -> Array:
	return [LAID.filter(b.is_in_group)[0], b.who, b.position, b.rotation, b.worn(), b.t, b.linear_velocity]

func laid() -> Array:
	var all := []
	for group: String in LAID:
		all.append_array(arena.get_tree().get_nodes_in_group(group).filter(func(b: RigidBody3D) -> bool: return not b.is_queued_for_deletion() and b.collision_mask != 0).map(said_of))
	return all

func hear_laid(v: Array) -> void:
	if not fits(v, [TYPE_STRING, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT, TYPE_FLOAT, TYPE_VECTOR3]) or v[0] not in LAID or v[1] == 0 or v[2].length() > 1e4 or v[6].length() > 40 or v[5] < 0 or v[5] > 200:
		return
	if arena.get_tree().get_nodes_in_group(v[0]).any(func(b: RigidBody3D) -> bool: return b.who == v[1] and not b.is_queued_for_deletion()):
		return
	var grabs: RefCounted = arena.player.grabs
	var at := Transform3D(Basis.from_euler(v[3]), v[2])
	var b: RigidBody3D
	match v[0]:
		"staffs": b = grabs.Staff.lies(arena, clampi(int(v[4]), 0, 255), at, v[6], v[1])
		"dolls": b = grabs.Doll.lies(arena, clampi(int(v[4]), 0, 3), v[2], v[6], v[1])
		"lost_wings": b = grabs.Wings.lies(arena, at, v[6], v[1], clampf(v[4], 0.05, 1))
	b.transform = at
	b.t = v[5]
	if v[6].length() < 0.1:
		b.angular_velocity = Vector3.ZERO

# All that lies there, from a friend who has been here longer. What is not in the list has been taken.
func hear_all_laid(all: Variant) -> void:
	if not all is Array:
		return
	for group: String in LAID:
		for b: RigidBody3D in arena.get_tree().get_nodes_in_group(group):
			if not all.any(func(v: Variant) -> bool: return v is Array and v.size() > 1 and v[1] is int and v[1] == b.who):
				b.queue_free()
	for v: Variant in all.slice(0, 40):
		if v is Array:
			hear_laid(v)

# A friend has taken the thing. When both players took the same thing in the same moment, the player who came into the game first keeps the thing.
func takes_away(from: int, group: String, v: Array) -> void:
	if not fits(v, [TYPE_INT]) or v[0] == 0:
		return
	for b: RigidBody3D in arena.get_tree().get_nodes_in_group(group):
		if b.who == v[0]:
			b.queue_free()
	var p: CharacterBody3D = arena.player
	var held: Variant = {"staffs": p.holds.on.get("staff"), "dolls": p.holds.on.get("doll"), "lost_wings": p.wings}[group]
	if net.is_older(from) and is_instance_valid(held) and held.who == v[0]:
		held.loses()

# The wings of a friend are rotten through, and fall off the friend's back.
func hear_wings_off(v: Array) -> void:
	if not fits(v, [TYPE_VECTOR3, TYPE_FLOAT, TYPE_VECTOR3]) or not v[0].is_finite() or not v[2].is_finite() or not is_finite(v[1]):
		return
	var look: Node3D = arena.Player.Wings.Look.new()
	arena.game.add_child(look)
	look.global_transform = Transform3D(Basis(Vector3.UP, v[1]).scaled(look.scale), v[0])
	arena.Player.Wings.breaks_off(arena, look, v[2].limit_length(30))
	look.queue_free()

func hear_heard(v: Array) -> void:
	var tagged := fits(v, [TYPE_STRING, TYPE_VECTOR3, TYPE_FLOAT, TYPE_FLOAT, TYPE_INT])
	if tagged or fits(v, [TYPE_STRING, TYPE_VECTOR3, TYPE_FLOAT, TYPE_FLOAT]):
		var speaker = anyone(v[4]) if tagged and arena.sounds.spoken(v[0]) else null
		arena.untold(arena.play.bind(v[0], v[1], clampf(v[2], 0.2, 4), clampf(v[3], -30, 10), speaker if is_instance_valid(speaker) else null))

func hear_slam(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_INT]) and roll.has(v[0]) and not mine(roll[v[0]]):
		var e: Enemy = roll[v[0]]
		e.blow = v[1]
		e.slam(Vector2(e.position.x - arena.player.position.x, e.position.z - arena.player.position.z).length())

# What a boss does to all of you.
func hear_deed(v: Array) -> void:
	if not fits(v, [TYPE_INT, TYPE_STRING, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT]) or not roll.has(v[0]):
		return
	if not mine(roll[v[0]]):
		roll[v[0]].happen(v[1], v[2], v[3], v[4])
	elif v[1] == "worn": # a friend has hurt one of the Climber's hands, or the antenna, and only this machine counts
		roll[v[0]].deed(v[1], v[2], v[3], v[4])

func hear_chip(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_INT]) and roll.has(v[0]) and roll[v[0]].kind == "gargoyle" and roll[v[0]].crust > 0:
		arena.untold(func() -> void:
			roll[v[0]].provoked = true
			roll[v[0]].chip(maxi(v[1], 0)))

func hear_watch(from: int, v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_BOOL]) and roll.has(v[0]) and roll[v[0]].kind == "gargoyle":
		if v[1]:
			roll[v[0]].watchers[from] = true
		else:
			roll[v[0]].watchers.erase(from)

# A necromancer begins with this body.
func hear_raise(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_FLOAT]) and roll.has(v[0]) and roll[v[0]].kind == "necromancer":
		var e := body_of(v[1])
		if e and e.can_rise():
			roll[v[0]].working_on.append(e)
			roll[v[0]].revivals[e] = roll[v[0]].Revival.new(e, v[2], v[3])

func hear_ruined(v: Array) -> void:
	if fits(v, [TYPE_INT]) and body_of(v[0]):
		body_of(v[0]).raised = true # nobody gets up twice

# A stroke of a dead boss's bell.
func hear_stroke(v: Array) -> void:
	if fits(v, [TYPE_INT]) and arena.toll and is_instance_valid(arena.toll):
		arena.toll.stroke(mini(v[0], 2))

func hear_fate(from: int, v: Array) -> void:
	if fits(v, [TYPE_BOOL]) and arena.collapse:
		arena.collapse.fates[from] = v[0]
		arena.hud.announce("%s\n%s" % [name_of(from), "is out" if v[0] else "is buried"])

func hear_over(v: Array) -> void:
	if fits(v, [TYPE_INT]) and v[0] == arena.wave and not arena.over:
		arena.game_over()

func hear_want_again() -> void:
	if arena.over and leads():
		start_again()

func hear_again(v: Array) -> void:
	if fits(v, [TYPE_INT, TYPE_INT]) and (waiting or v[1] > net.again):
		begin_again(v[0], v[1])

# What a friend does, at the moment the player sees the friend do so.
func reveal(from: int, what: String, v: Array) -> void:
	var was_quiet: bool = arena.quiet
	arena.quiet = true
	match what:
		"shell": hear_shell(v)
		"thing": arena.loose.hear(v)
		"hose": arena.hose.hear(mates[from], v)
		"sled":
			if fits(v, [TYPE_INT]):
				mates[from].sled = v[0]
				mates[from].rode_at = mates[from].global_position
		"shot": # what arena.tracer needs, for each streak
			for s: Variant in v.slice(0, 40):
				if s is Array and fits(s, [TYPE_VECTOR3, TYPE_VECTOR3, TYPE_COLOR, TYPE_FLOAT, TYPE_FLOAT, TYPE_FLOAT]):
					arena.tracer(s[0], s[1], s[2], clampf(s[3], 0.001, 0.5), clampf(s[4], 0.01, 0.5), null, s[5])
					mates[from].shoots(s[0], s[1])
		"noise":
			if fits(v, [TYPE_STRING, TYPE_FLOAT, TYPE_FLOAT]):
				mates[from].flash()
				arena.sounds.outside_shot(v[0], mates[from].global_position + Vector3.UP * 1.3, clampf(v[1], 0.2, 4), clampf(v[2], -30, 6), from)
		"falls":
			if fits(v, [TYPE_STRING, TYPE_INT, TYPE_VECTOR3]):
				mates[from].lets_fall(v[0], v[1], v[2].limit_length(20))
		"wounds":
			if fits(v, [TYPE_PACKED_BYTE_ARRAY]):
				for i in range(0, mini(v[0].size() - WOUND + 1, WOUND * 60), WOUND):
					var e := anyone(v[0].decode_u32(i))
					if e:
						e.show_wound(v[0][i + 4], Vector3(v[0].decode_s8(i + 5), v[0].decode_s8(i + 6), v[0].decode_s8(i + 7)) / 127 * 0.7, v[0][i + 8] * 2, mates[from].global_position + Vector3.UP * 1.4)
		"bodies":
			if fits(v, [TYPE_INT, TYPE_PACKED_BYTE_ARRAY]) and v[0] == arena.wave:
				move_bodies(v[1])
		"sliced":
			if v.size() == 4 and v[1] is Plane and fits([v[0], v[2], v[3]], [TYPE_INT, TYPE_VECTOR3, TYPE_BOOL]) and v[1].is_finite() and v[1].normal.length() > 0.5:
				var e := body_of(v[0])
				if e and has_body(e) and e.pieces.size() < e.own + 6 and not e.pieces[0].has("gone"):
					e.slice(e.pieces[0].mesh.global_transform * v[1].normalized(), v[2].limit_length(3))
		"loosed":
			if fits(v, [TYPE_VECTOR3, TYPE_VECTOR3]) and v[1].length() > 1:
				mates[from].looses(v[0], v[1].limit_length(120))
		"chained":
			if fits(v, [TYPE_VECTOR3, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT]) and v[1].length() > 0.5 and v[2].length() > 0.5:
				mates[from].looses_chain(v[0], v[1].normalized(), v[2].normalized(), clampf(v[3], 0, 1))
		"snapped":
			if fits(v, [TYPE_INT]) and is_instance_valid(mates[from].chain) and mates[from].chain.broken < 0:
				mates[from].chain.snap(v[0])
		"rubble":
			if fits(v, [TYPE_VECTOR3, TYPE_VECTOR3]):
				Mate.Smith.rubble(arena, v[0], v[1])
		"bits":
			if fits(v, [TYPE_INT, TYPE_PACKED_BYTE_ARRAY]) and absi(v[0] - arena.wave) < 2:
				show_bits(v[1], Vector3.UP * Arena.floor_y(v[0]))
	arena.quiet = was_quiet

# --- What the player does to zombies ---

const WOUND := 9 # bytes for each
const BODY := 13

# Alive or dead.
func anyone(tag: int) -> Enemy:
	return roll[tag] if roll.has(tag) else pals[tag] if is_instance_valid(pals.get(tag)) else body_of(tag)

func wounded(e: Enemy, i: int, at: Vector3, power: int) -> void:
	if wounds.size() >= WOUND * 60 or net.here.size() < 2:
		return
	var k := wounds.size()
	wounds.resize(k + WOUND)
	wounds.encode_u32(k, e.tag)
	wounds[k + 4] = i
	for n in 3:
		wounds.encode_s8(k + 5 + n, clampi(roundi(at[n] / 0.7 * 127), -127, 127))
	wounds[k + 8] = clampi(power / 2, 0, 255)

# The plane as the zombie's own chest sees the plane: the zombie may lie elsewhere for the friends.
func sliced(e: Enemy, plane: Plane, way: Vector3) -> void:
	cuts.append([e.tag, e.pieces[0].mesh.global_transform.affine_inverse() * plane, way, true])

# Where the dead zombies go that the player has shot, thrown or cut in the last moments. For friends the bodies fall without help, and are
# pulled along.
func pack_bodies() -> PackedByteArray:
	var out := PackedByteArray()
	if net.here.size() < 2:
		return out
	for e: Enemy in arena.get_tree().get_nodes_in_group("bodies"):
		if e.touched <= 0 or not e.parts:
			continue
		var i := out.size()
		out.resize(i + BODY)
		out.encode_u32(i, e.tag)
		Mate.put_place(out, i + 4, e.parts[0].position - Vector3.UP * Arena.floor_y(arena.wave))
		for n in 3:
			out.encode_s8(i + 10 + n, clampi(roundi(e.parts[0].linear_velocity[n] / 40 * 127), -127, 127))
	return out

func move_bodies(b: PackedByteArray) -> void:
	for i in range(0, b.size() - BODY + 1, BODY):
		var e := body_of(b.decode_u32(i))
		if not e or e.touched > 0 or not has_body(e) or e.rising > 0 or e.stake:
			continue
		if not e.parts:
			e.limp()
		if not e.parts:
			continue
		var speed := Vector3(b.decode_s8(i + 10), b.decode_s8(i + 11), b.decode_s8(i + 12)) / 127 * 40
		var off: Vector3 = Mate.place(b, i + 4) + Vector3.UP * Arena.floor_y(arena.wave) - e.parts[0].position
		if off.length() > 4: # a body that far away can only be put there
			for p in e.parts:
				p.position += off
				p.reset_physics_interpolation()
		for p in e.parts:
			if not p.freeze:
				p.sleeping = false
				p.linear_velocity = p.linear_velocity.lerp(speed + off.limit_length(4) * 5, 0.5)

# --- What flies about ---

# A burst (bits.gd), or [where, which way, how much, how the blood flies, which way the blade went] for blood, or [where, which way the mark faces,
# how big, colour, how thin] for a mark.
# The burst is packed when the message goes out, because a burst is told how to fly after the burst is made.
func show(effect: Variant) -> void:
	if shown.size() < SHOWS and net.here.size() > 1:
		shown.append(effect)

const BURST := 24 # bytes for each, with the first byte saying which kind of burst
const SPRAY := 15
const MARK := 16

# Between 0 and most in one byte, finer for what's small.
static func fine(much: float, most: float) -> int:
	return clampi(roundi(sqrt(maxf(much, 0) / most) * 255), 0, 255)

static func rough(b: int, most: float) -> float:
	return pow(b / 255.0, 2) * most

static func put_way(to: PackedByteArray, i: int, way: Vector3) -> void:
	way = way.normalized() * 127
	for k in 3:
		to.encode_s8(i + k, roundi(way[k]))

static func way_of(from: PackedByteArray, i: int) -> Vector3:
	return Vector3(from.decode_s8(i), from.decode_s8(i + 1), from.decode_s8(i + 2)) / 127

func pack_bits() -> PackedByteArray:
	var out := PackedByteArray()
	var ground := Vector3.UP * Arena.floor_y(arena.wave)
	for effect: Variant in shown:
		var i := out.size()
		if effect is Array:
			var blood: bool = effect[3] is String
			out.resize(i + (SPRAY if blood else MARK))
			out[i] = 1 if blood else 2
			Mate.put_place(out, i + 1, effect[0] - ground)
			put_way(out, i + 7, effect[1])
			out[i + 10] = fine(effect[2], 8)
			if blood:
				out[i + 11] = Arena.Gush.KINDS.find(effect[3])
				put_way(out, i + 12, effect[4])
			else:
				out.encode_u32(i + 11, effect[3].to_rgba32())
				out[i + 15] = fine(effect[4], 1)
			continue
		var b: Arena.Bits.Burst = effect
		out.resize(i + BURST)
		Mate.put_place(out, i + 1, b.at - ground)
		out[i + 7] = b.color.r8
		out[i + 8] = b.color.g8
		out[i + 9] = b.color.b8
		out[i + 10] = clampi(b.amount, 0, 120)
		out[i + 11] = fine(b.size, 2.5)
		out[i + 12] = fine(b.shine, 6)
		put_way(out, i + 13, b.direction)
		out[i + 16] = clampi(roundi(b.spread), 0, 180)
		out[i + 17] = fine(b.slowest, 60)
		out[i + 18] = fine(b.fastest, 60)
		out[i + 19] = fine(b.damping, 60)
		out.encode_s8(i + 20, clampi(roundi(b.gravity * 9), -127, 127))
		out[i + 21] = fine(b.life, 6)
		out[i + 22] = fine(b.smallest, 1)
		out[i + 23] = int(b.shrinks) | int(b.smoke) << 1 | int(b.burns) << 2 | int(b.rough) << 3
	return out

func show_bits(from: PackedByteArray, ground: Vector3) -> void:
	var i := 0
	var many := 0
	while i < from.size() and many < SHOWS:
		many += 1
		var long: int = [BURST, SPRAY, MARK][clampi(from[i], 0, 2)]
		if i + long > from.size():
			return
		var at := Mate.place(from, i + 1) + ground
		if long == SPRAY:
			arena.spray(at, way_of(from, i + 7), rough(from[i + 10], 8), Arena.Gush.KINDS[mini(from[i + 11], 2)], way_of(from, i + 12))
		elif long == MARK:
			var face := way_of(from, i + 7)
			if face.length() > 0.5:
				arena.splat(at, face.normalized(), rough(from[i + 10], 8), Color.hex(from.decode_u32(i + 11)), rough(from[i + 15], 1))
		else:
			var b: Arena.Bits.Burst = arena.burst(at, Color8(from[i + 7], from[i + 8], from[i + 9]), mini(from[i + 10], 120), rough(from[i + 11], 2.5))
			b.shine = rough(from[i + 12], 6)
			b.direction = way_of(from, i + 13)
			if b.direction.length() < 0.5:
				b.direction = Vector3.UP
			b.spread = from[i + 16]
			b.slowest = rough(from[i + 17], 60)
			b.fastest = rough(from[i + 18], 60)
			b.damping = rough(from[i + 19], 60)
			b.gravity = from.decode_s8(i + 20) / 9.0
			b.life = rough(from[i + 21], 6)
			b.smallest = rough(from[i + 22], 1)
			b.shrinks = from[i + 23] & 1
			b.smoke = from[i + 23] & 2
			b.burns = from[i + 23] & 4
			b.rough = from[i + 23] & 8
		seen += 1
		i += long

# Everything friends have to know about a zombie to make the same zombie on the friends' machines.
func about(e: Enemy) -> Array:
	return [e.tag, e.kind, e.look if e.gear or e.look < Enemy.Bodies.LOOKS else e.look + BARE, e.turns, e.whose, e.health, e.max_health, e.position, e.rotation.y, gone_of(e), e.crawling and not e.stooped, e.raised, e.ground, e.speed, e.crust if e.kind == "gargoyle" else e.host.tag if e.kind == "leech" and is_instance_valid(e.host) else 0, e.points > 0]

func is_whole(v: Array) -> bool:
	return fits(v, [TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_FLOAT, TYPE_INT, TYPE_BOOL, TYPE_BOOL, TYPE_FLOAT, TYPE_FLOAT, TYPE_INT, TYPE_BOOL]) \
		and (Enemy.KINDS.has(v[1]) or Enemy.GIANTS.has(v[1]) or v[1] in ["crow", "leech"]) and v[4] in range(4)

func raise(v: Array) -> void:
	if not is_whole(v) or roll.has(v[0]) or dead.has(v[0]) or roll.size() > AT_ONCE:
		return
	var e: Enemy = arena.make_enemy(v[1])
	e.tag = v[0]
	var wears: int = v[2] % BARE - Enemy.Bodies.LOOKS # a zombie that brings something (carrier.gd)
	if wears in range(Arena.Carrier.ALL.size()) and Arena.Carrier.WHO[Arena.Carrier.ALL[wears]].kind == v[1]:
		e.look = wears + Enemy.Bodies.LOOKS
		e.brings = v[2] < BARE
		arena.carriers.came = arena.carriers.came or Arena.Carrier.ALL[wears] == arena.carriers.brings(arena.wave) # in case this player has to go on with the wave, or a second carrier would come
	else:
		e.look = clampi(v[2], 0, Enemy.Bodies.LOOKS - 1)
	e.position = Vector3(v[7].x, v[12], v[7].z)
	arena.game.add_child(e)
	e.position = v[7]
	e.rotation.y = v[8]
	e.max_health = maxi(v[6], 1)
	e.health = clampi(v[5], 1, e.max_health)
	e.raised = v[11]
	if e.raised and e.kind == "floater":
		e.empty = true
	e.speed = clampf(v[13], 0, 12)
	if not v[15]: # an enemy that the mystery box woke pays no friend either
		e.points = 0
	for i in range(1, mini(e.pieces.size(), e.own)):
		if v[9] >> i & 1:
			e.vanish(e.pieces[i])
	if e.kind == "gargoyle" and v[14] < e.crust:
		arena.untold(func() -> void:
			e.chip(e.crust - maxi(v[14], 0))
			e.speed = clampf(v[13], 0, 12)) # the speed with the stone off already
	if e.kind == "leech":
		e.host = body_of(v[14])
	elif v[10]:
		e.crawling = true
		e.set_hull()
	if e.boss:
		arena.boss = e
		arena.boss_due = false
	enlist(e, v[4])
	e.turns = v[3]
	if e.position.y > e.ground - 0.05:
		e.rising = 0
	arena.rush.came(e)
	if roll.values().filter(func(o: Enemy) -> bool: return o.kind == e.kind).size() == 1: # the first of the flock
		arena.rare.erase(e.kind) # used up here as well, or the whole kind would come again when this player leads
	if not mine(e):
		give_up(e, v[4])

static func gone_of(e: Enemy) -> int:
	var all := 0
	for i in mini(e.pieces.size(), e.own):
		all |= int(e.pieces[i].has("gone")) << i
	return all

# A new zombie has come out of a grave here. The leader says which player the zombie hunts.
func born(e: Enemy, player_id: int, left: int) -> void:
	enlist(e, net.me)
	if player_id != net.me:
		e.turns = 1
	e.whose = player_id
	net.tell("born", [about(e), left])
	if player_id != net.me:
		give_up(e, player_id)

# A player already stands on the floor above, so that floor can't be changed for another floor.
func anyone_up() -> bool:
	return up or mates.values().any(func(m: Mate) -> bool: return m.up)

func streak(all: Array) -> void:
	if streaks.size() < 40:
		streaks.append(all)

# Which player the next zombie hunts: the player with the fewest zombies.
func next_prey() -> int:
	var there := standing()
	if not there:
		return net.me
	var many := {}
	for id: int in there:
		many[id] = randf()
	for e: Enemy in roll.values():
		if many.has(e.whose):
			many[e.whose] += 1
	var best: int = many.keys()[0]
	for id: int in many:
		if many[id] < many[best]:
			best = id
	return best

func eyes_of(id: int) -> Vector3:
	return mates[id].parts[-1].global_position if mates.has(id) else arena.player.camera.global_position

func place_of(id: int) -> Vector3:
	return mates[id].global_position if mates.has(id) else arena.player.position

func body_of(tag: int) -> Enemy:
	for e: Enemy in arena.get_tree().get_nodes_in_group("bodies"):
		if e.tag == tag:
			return e
	return null

# A necromancer has raised the body here. The dead stay dead, so the raised body is a new zombie.
func back(e: Enemy) -> void:
	if arena.quiet:
		return
	var old := e.tag
	e.tag = randi()
	e.turns = 0
	enlist(e, net.me)
	net.tell("raised", [old, about(e)])

func hear_raised(old: int, v: Array) -> void:
	var e := body_of(old)
	if not e or not e.can_rise() or not is_whole(v) or roll.has(v[0]) or dead.has(v[0]): # gone, or in too many pieces here
		if e:
			e.queue_free()
		raise(v)
		return
	for r: Node in arena.get_tree().get_nodes_in_group("raisings"):
		r.lets_rise(e)
	for n: Enemy in roll.values():
		if n.kind == "necromancer" and e in n.revivals:
			n.revivals[e].clean()
			n.revivals.erase(e)
			n.working_on.erase(e)
	arena.untold(e.rise_again)
	for i in range(1, 11):
		if v[9] >> i & 1:
			e.vanish(e.pieces[i])
		elif e.pieces[i].has("gone"):
			e.pieces[i].erase("gone")
			e.pieces[i].left = 1.0
			e.pieces[i].mesh.show()
	e.tag = v[0]
	e.crawling = v[10]
	e.set_hull()
	e.max_health = maxi(v[6], 1)
	e.health = clampi(v[5], 1, e.max_health)
	enlist(e, v[4])
	e.turns = v[3]
	if not mine(e):
		give_up(e, v[4])

# A body you've torn up stays down for everybody.
func deny() -> void:
	if not arena.get_tree().get_node_count_in_group("necromancers"):
		return
	for e: Enemy in arena.get_tree().get_nodes_in_group("bodies"):
		if e.can_rise():
			risable[e.tag] = true
		elif risable.erase(e.tag):
			net.tell("ruined", [e.tag])

# Another player has hurt the zombie, or the zombie got some health back.
func feel(e: Enemy, much: int) -> void:
	report(e) # the player's own doing first, or the damage would be taken for told
	e.health += much
	e.told = e.health
	if much < 0:
		arena.burst(e.middle(), Color("6a0808"), 6, 0.055)
		e.flinch = 1.0
		if e.volts and -much > e.max_health / 10:
			e.volts.hit()
		if mine(e):
			e.sore = 0
			if e.casting >= 0:
				e.spoil()
			if e.upset and e.health > 0:
				e.upset.hit()
	if e.health > 0:
		return
	if not mine(e): # the zombie's owner decides, and will say so
		e.health = 1
		e.told = 1
		return
	arena.untold(e.die)

func lose(e: Enemy, gone: int, crawls: bool) -> void:
	report(e)
	arena.untold(func() -> void:
		unload(e, gone)
		for i in range(1, mini(e.pieces.size(), e.own)):
			if gone >> i & 1 and not e.pieces[i].has("gone"):
				e.sever(i, e.random_direction() * 2 + Vector3.UP * 3)
				if mine(e) and i > 1 and e.health > 0:
					e.lose(i))
	if crawls and not e.crawling and has_body(e):
		e.crawling = true
		e.set_hull()
	e.told_gone = gone_of(e)
	e.told = e.health

# What the carrier carried is elsewhere now, and the player who took the load off says where (carrier.gd).
func unload(e: Enemy, gone: int) -> void:
	if e.gear and e.gear.mine.any(func(i: int) -> bool: return gone >> i & 1 == 1):
		e.gear.takes_off()

# The zombie died on a friend's screen, so the zombie dies here.
func bury(tag: int, gone: int, how: int, kick: Vector3) -> void:
	if dead.has(tag):
		return
	dead[tag] = true
	var e: Enemy = roll.get(tag)
	if not e:
		return
	roll.erase(tag)
	arena.alive = roll.size()
	if how & KABOOM: # the KABOOM pays all players, no matter whose wave was first
		arena.pay(e, e.points)
	elif how & FELL and arena.crane and arena.crane.falling: # and so does a corner that drops: one of you was the bait and the other shot the chain
		arena.crane.goes_down()
		arena.pay(e, e.points)
	elif arena.slab and arena.slab.is_on(): # and so does the next floor that crushes a crowd (slab.gd)
		arena.pay(e, e.points)
	var was_quiet: bool = arena.quiet
	arena.quiet = true
	e.follows = true
	if not mine(e):
		e.whose = net.me
		go_live(e)
	if how & 8:
		e.die()
		e.queue_free()
	else:
		unload(e, gone)
		for i in range(1, mini(e.pieces.size(), e.own)):
			if gone >> i & 1 and not e.pieces[i].has("gone") and not e.pieces[e.pieces[i].on].has("gone"):
				e.sever(i, kick + e.random_direction() * 2 + Vector3.UP * 3)
		e.shattered = how & 2
		e.torch = how & TORCH and Deaths.can_torch(e)
		e.kick = kick
		if e.kind == "floater":
			e.in_head = how & 16
		if how & 32: # a knife killed the zombie, in a player's hand
			e.health = 0
			e.remove_from_group("enemies")
			e.drop_dead(Vector3.UP)
		else:
			e.die()
		if how & 1 and not e.burst:
			e.blow_apart(1)
	arena.quiet = was_quiet

# Called for every zombie that dies here, whatever killed the zombie.
func gone(e: Enemy) -> void:
	if not dead.has(e.tag):
		dead[e.tag] = true
		if e.rising <= 0: # a friend's machine moved the zombie, but the body falls without help
			e.set_physics_process(true)
			e.glides()
		fallen.append([e.tag, e, 8 if e.position.y < e.ground - Enemy.FALL else 1, e.kick])
	roll.erase(e.tag)
	arena.alive = roll.size()

# --- Going on together ---

func enter(n: int) -> void:
	if n != arena.wave + 1 or not arena.next:
		return
	if not up and not arena.reached_next(): # everybody comes along. You may just be in the air
		var s: Dictionary = Arena.stairs_of(arena.wave)
		arena.player.position = arena.cell_center(s.cells.position.x + net.me % 2, s.cells.position.y - 1 if s.up < 0 else s.cells.end.y) + Vector3.UP * (Arena.floor_y(n) + 0.05)
		arena.player.velocity = Vector3.ZERO
	up = false
	all_up = 0
	arena.enter_next()
	dead.clear() # no zombie from down there is alive any more, and a friend who comes later has to be told everything
	risable.clear()

func start_again() -> void:
	var grave: Variant = arena.hud.grave
	goes_to(grave.lobby.sign_post.next if grave and grave.lobby and grave.lobby.sign_post.next > 0 else randi_range(1, 999999))

# Everybody goes to that tower, at the same time.
func goes_to(tower: int) -> void:
	net.tell("again", [tower, net.again + 1])
	net.speak(PackedByteArray())
	begin_again(tower, net.again + 1)

func begin_again(tower: int, again: int) -> void:
	net.tower = tower
	net.again = again
	net.said.clear()
	if in_lobby(): # and the friends stand in the graves as before
		arena.hud.grave.lobby.keeps()
	finished = true
	arena.start_over.call_deferred() # not in the middle of a frame

# What's on one of the two gravestones.
func is_offered(way: Dictionary) -> bool:
	return not way or way == Floors.other_way(arena.tower_seed, arena.wave + 1)

static func is_way(way: Dictionary) -> bool:
	return not way or way.size() == 2 and Floors.NAMES.has(way.get("plan")) and (Floors.TWISTS.has(way.get("twist")) or way.get("twist") == "")

# --- Coming in while others are playing ---

func state() -> Dictionary:
	var drops: Array = arena.carriers.list()
	var machine = arena.press_stand()
	return {grown = Floors.opened(), press = [machine.press.whose if machine.press.whose >= 0 else net.me, machine.press.id, machine.press.level, machine.press.at] if machine and machine.press.at >= 0 else [],
		note = arena.memory.notes.get(arena.wave, PackedByteArray()) if arena.is_dark() else PackedByteArray(), settled = arena.player.last.settled.keys(), arrive = arena.arrival.t if arena.arrival else arena.Arrival.NOWHERE, again = net.again, tower = arena.tower_seed, wave = arena.wave, picked = Floors.picked.duplicate(true), to_spawn = arena.to_spawn, cleared = arena.next != null, over = arena.over or arena.collapse != null, # a friend who comes while the tower comes down waits for the next tower
		worm = arena.worm.state(), bowels = arena.bowels.state() if arena.bowels else [], rift = arena.rift.about() if arena.rift else [], giant = arena.city.colossus.state(), collector = arena.collector.state(), souls = arena.soul.state(), loose = arena.loose.list(), laid = laid(), hose = arena.hose.list(), rush = arena.rush.state(), ropes = arena.ropes.state(), show = arena.studio.live.state() if arena.studio and arena.studio.live else [], above = arena.rush.above.state(),
		wrecked = arena.holes.all_broken(), up_there = arena.up_there("holes", "all_broken") if arena.next and arena.is_up() else [], smashed = arena.city.bolt.smashed.duplicate(), train = arena.train.state() if arena.train else [], lift = arena.lift.state() if arena.lift else [], pals = pals.values().filter(is_instance_valid).map(about), burnt = arena.blaze.about(), job = [true] if arena.job and arena.job.done else arena.job.about() if arena.job else [], marks = arena.goal.marks.keys() if arena.goal else [], goal = arena.goal.about() if arena.goal else [], boss_due = arena.boss_due, rare = arena.rare.duplicate(), brought = arena.carriers.came, night = arena.debt.about(), fell = [arena.city.topple.fell_at, arena.city.topple.t], broke = arena.freefall.about(), street = arena.city.street.broken(), crane = arena.crane.about() if arena.crane else [], slab = arena.slab.about() if arena.slab and arena.slab.mood in arena.Slab.MOODS else [], drops = drops, owed = arena.debt.state(), rest = arena.rest.state(), enemy_list = roll.values().map(about), dead = dead.keys(), fates = arena.collapse.all_fates() if arena.collapse else {}, score = arena.score}

# How a zombie comes in, where, and which way is out (rush.gd).
static func are_places(v: Variant) -> bool:
	return v is Array and v.size() <= 14 and v.all(func(s: Variant) -> bool: return s is Array and fits(s, [TYPE_STRING, TYPE_VECTOR3, TYPE_VECTOR3]))

static func is_state(s: Dictionary) -> bool:
	return s.get("again") is int and s.get("tower") is int and s.get("wave") is int and s.get("picked") is Dictionary and s.get("to_spawn") is int and s.get("cleared") is bool and s.get("over") is bool \
		and s.get("wrecked") is Array and s.get("drops") is Array and s.get("enemy_list") is Array and s.get("dead") is Array and s.get("score") is int and s.wave in range(0, 1000) and s.enemy_list.size() < 100 \
		and s.picked.keys().all(func(n: Variant) -> bool: return n is int and s.picked[n] is Dictionary and is_way(s.picked[n]))

func hear_state(from: int, s: Dictionary, forced: bool) -> void:
	if not forced and s.wave < arena.wave and not arena.over: # the player was further already, so the friends come to the player
		if waiting or ahead:
			waiting = false
			ahead = false
			kept.clear()
			net.tell("state", [state(), true])
		return
	# On the same floor both players have a game of the same tower, and only one of the two games can go on: the game of the player who has been here longest. That happens when a computer stalls for some
	# seconds while a friend comes in, or when all lines break at once. The friend kept a game without the zombies from before, and two friends made a third player take first one game and then the other.
	if not waiting and s.wave <= arena.wave and not arena.over and not ((forced or ahead) and net.is_older(from)):
		return
	ahead = false
	if s.over:
		if arena.collapse: # the player's line broke on the way down, and the player is still on the way: nobody has to wait for the player
			waiting = false
			arena.collapse.catch_up(s.get("fates"))
		return # the friends will start again soon, and say so
	var new: bool = arena.wave == 0 or arena.over
	var elsewhere: bool = forced or s.tower != arena.tower_seed or maxi(s.wave, 1) != maxi(arena.wave, 1) or (arena.next != null) != s.cleared or Floors.picked != s.picked
	net.again = s.again
	net.tower = s.tower
	arena.over = false
	for e: Enemy in arena.get_tree().get_nodes_in_group("enemies"):
		e.remove_from_group("enemies")
		e.queue_free()
	roll.clear()
	dead.clear()
	for tag: Variant in s.dead:
		dead[tag] = true
	if s.get("grown") is Array:
		Floors.hears(s.grown)
	if elsewhere:
		arena.tower_seed = s.tower
		Floors.picked = s.picked
		if s.get("note") is PackedByteArray and s.note.size() in range(1, 30000): # the friends fell to a floor the friends had been on
			arena.goes_dark(s.wave, s.note)
		else:
			arena.go_to_floor(maxi(s.wave, 1), false)
	elif new and s.wave > 0: # the first floor is there already, but nothing on that floor has begun
		arena.wave = s.wave
		arena.given()
	if s.get("settled") is Array:
		for n: Variant in s.settled.slice(0, 200):
			if n is int and not arena.player.last.settled.has(n) and not (s.cleared and n == s.wave): # you haven't been paid for this one yet, or had your coffins
				arena.player.last.settled[n] = 0
	arena.city.move_to_friends()
	arena.Goals.Bridge.was_here(arena, s.wave)
	arena.wave = s.wave
	hear_arrive([s.get("arrive")])
	arena.to_spawn = clampi(s.to_spawn, 0, MOST)
	if s.get("boss_due") is bool and s.get("brought") is bool: # in case this player has to go on with the wave
		arena.boss_due = s.boss_due
		arena.carriers.came = s.brought
	arena.debt.recall(s.get("owed"))
	arena.debt.joins(s.get("night"))
	if not new and not elsewhere: # the line broke. What went out last never got to the friends, and a wall that fell in that moment stood for the friends for good
		net.tell("wrecked", [arena.wave, arena.holes.lately_broken()])
		if arena.next and arena.is_up():
			net.tell("wrecked", [arena.wave + 1, arena.up_there("holes", "lately_broken")])
	arena.holes.breaks_again(s.wrecked)
	if s.get("burnt") is Array:
		arena.blaze.was = s.burnt
	if s.get("fell") is Array and fits(s.fell, [TYPE_INT, TYPE_FLOAT]) and s.fell[1] >= 0 and s.fell[0] in range(1, 1000):
		arena.city.topple.begin(s.fell[0], clampf(s.fell[1], 0.1, 99))
	arena.city.colossus.hear_state(s.get("giant"))
	if s.get("broke") is Array and fits(s.broke, [TYPE_BOOL, TYPE_STRING, TYPE_INT, TYPE_FLOAT, TYPE_VECTOR3, TYPE_INT, TYPE_VECTOR3]):
		arena.freefall.joins(s.broke)
	if s.get("street") is Array:
		arena.city.street.again(s.street)
	if s.get("rest") is Dictionary: # first, or the game wouldn't know what a zombie from the heap is made of
		arena.rest.catch_up(s.rest)
	for v: Variant in s.enemy_list:
		if v is Array:
			raise(v)
	for e: Variant in pals.values():
		if is_instance_valid(e) and not mine(e):
			e.queue_free()
			pals.erase(e.tag)
	arena.soul.hear_state(s.get("souls"))
	for v: Variant in s.pals.slice(0, PALS) if s.get("pals") is Array else []:
		if v is Array:
			adds_pal(v)
	for e: Enemy in pals_of(net.me): # the friends dropped the friendly zombies of this player when the line broke
		net.tell("pal_here", [about(e)])
	for d: Variant in s.drops.slice(0, 20): # after the boss, because something may stick in the boss
		arena.carriers.again(d)
	if s.get("rare") is Array:
		arena.rare.assign(s.rare.slice(0, 20).filter(func(kind: Variant) -> bool: return kind is String and Arena.RARE.has(kind)))
	if arena.job and s.get("job") is Array:
		if s.job == [true]:
			arena.job.finish(true)
		else:
			arena.job.catch_up(s.job)
	if arena.goal and s.get("goal") is Array:
		arena.goal.catch_up(s.goal)
	if arena.goal and s.get("marks") is Array:
		for tag: Variant in s.marks.slice(0, 3):
			if tag is int:
				arena.goal.wear(tag)
	var gun: Variant = s.get("press") # a friend's gun, in the Black Forge
	var machine = arena.press_stand()
	if machine and machine.press.at < 0 and gun is Array and fits(gun, [TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_FLOAT]) and gun[0] != net.me and gun[0] in range(4) and Arena.Guns.ALL.has(gun[1]) and gun[2] in range(Arena.Guns.MAX_LEVEL):
		machine.press.take(gun[1], gun[2], machine.global_transform, gun[0])
		machine.press.at = clampf(gun[3], 0, machine.press.TIME - 0.1)
	arena.alive = roll.size()
	if new: # something to catch up with
		arena.cash += s.score * 2 / 5
		var aside: Vector3 = arena.player.basis.x * 1.9 * net.me # not on top of each other
		if not arena.ray(arena.player.position + Vector3.UP, arena.player.position + Vector3.UP + aside * 1.3, Arena.WORLD):
			arena.player.position += aside
	if arena.player.health <= 0:
		arena.player.get_up(arena.player.max_health)
	waiting = false
	if arena.crane and s.get("crane") is Array:
		arena.crane.catch_up(s.crane)
	if arena.studio and arena.studio.live:
		arena.studio.live.joins(s.get("show"))
	for rope: Variant in s.ropes.slice(0, 8) if s.get("ropes") is Array else []:
		arena.ropes.hear(from, ["rope", rope])
	if s.get("slab") is Array:
		arena.Slab.joins(arena, s.slab)
	if s.get("rush") is Dictionary:
		arena.rush.won = s.rush.get("won") is bool and s.rush.won # one more coffin, for you as well
	if s.cleared and not arena.next:
		arena.untold(func() -> void:
			if arena.crane:
				arena.crane.down_now()
			if arena.rig and arena.rig.derrick:
				arena.rig.derrick.has_to_go()
			arena.floor_cleared())
	if arena.next and s.get("up_there"):
		arena.on_floor(arena.wave + 1, "holes", "breaks_again", [s.up_there])
	if arena.next and s.get("above") is Array:
		arena.rush.above.joins(s.above)
	if arena.train:
		arena.train.hear_state(s.get("train"))
	arena.Lift.joins(arena, s.get("lift"))
	if s.get("smashed") is Array:
		arena.city.bolt.smashed_before(s.smashed)
	if s.get("rush") is Dictionary:
		arena.rush.hear_state(s.rush)
		arena.worm.hear_state(s.get("worm"))
		arena.collector.hear_state(s.get("collector"))
		arena.loose.again(s.get("loose"))
		arena.hose.again(s.get("hose"))
	hear_all_laid(s.get("laid"))
	if arena.bowels:
		arena.bowels.hear_state(s.get("bowels"))
	if arena.rift:
		arena.rift.joins(s.get("rift"))
	var then := kept.filter(func(k: Array) -> bool: return k[0] != from) # what the friend said before the state is in the state
	kept = []
	for k: Array in then:
		hear(k[0], k[1][0], k[1][1])
