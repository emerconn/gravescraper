extends RefCounted
# Who has hold of you: the only place that knows. A parasite, a rope, a giant's fist, the iron coffin, a can, a throat in your left hand.
# Ask here whether you can still do something (`can_you`), whether something may have you (`free_for`), and what your hands are doing.
#
# Something new is a line in ALL, and two calls:
#   if me.holds.take("edge", self):   # false if the player is in stronger hands. Any weaker hold in the way has let go of the player
#   me.holds.end("edge")              # when the hold is over. Nothing else has to be put right
# `self` needs a let_go(), which is called when something stronger wants the player, or the player dies. `self` may also have use() (what F does
# meanwhile), hit() (what V does), says() and more() (what the paper tag says), pace() and still() (false as soon as `self` can't have the player any more). If `self` is freed, the hold is over too.
# Where your left hand is meanwhile, you say with me.limbs.hold_on. If only that one is busy you go on shooting with the other (onehand.gd).

# What of the player the hold takes. Two holds that need the same body part can't both have the player.
const LEGS := 1
const LEFT := 2 # your hands
const RIGHT := 4
const FACE := 8
const ALL_OF_YOU := 15
# What you can still do.
const MOVE := 1
const DODGE := 2
const LOOK := 4
const SHOOT := 8
const USE := 16 # F, on something new
const JUMP := 32
const HURT := 64 # and others can still hurt you

# rank: the stronger hold wins, and has the player at once. Holds with the same rank wait for the current hold to end. pace: how fast the player still walks.
# away: the player's gun is put away for the hold.
const ALL := {
	suit = {rank = 9, needs = ALL_OF_YOU, leaves = LOOK, away = true}, # the iron coffin (mech.gd)
	rodeo = {rank = 8.7, needs = ALL_OF_YOU, leaves = LOOK, away = true}, # the player rides the warhead down to the street (rodeo.gd)
	gullet = {rank = 8.5, needs = ALL_OF_YOU, leaves = LOOK | SHOOT}, # in a tunnel of the worm, or in the throat of the worm (gullet.gd)
	floored = {rank = 8, needs = ALL_OF_YOU, leaves = LOOK}, # on your back, after a KABOOM or with no health left (fall.gd). You can shoot once you've found your gun
	staggered = {rank = 8, needs = ALL_OF_YOU, leaves = LOOK}, # brought to your knees by one
	face = {rank = 7, needs = LEFT | RIGHT | FACE, leaves = MOVE | JUMP | LOOK, pace = 0.55, away = true}, # a parasite (leech.gd)
	knife = {rank = 7, needs = LEFT | RIGHT | FACE, leaves = MOVE | JUMP | LOOK, pace = 0.55, away = true}, # and killing the parasite (stab.gd)
	knocked = {rank = 6, needs = ALL_OF_YOU, leaves = LOOK}, # over, by a friend
	sewn = {rank = 6, needs = LEGS | FACE, leaves = DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # the arms of the heap (heap.gd). V beats the heap off, and a dodge tears the player loose. Parasites wait as long as the heap has the player (leech.gd)
	ankle = {rank = 6.8, needs = LEGS, leaves = LOOK | SHOOT}, # a zombie drags the player by the ankle (last.gd)
	claw = {rank = 6.8, needs = LEFT, leaves = LOOK | SHOOT}, # and you hold on to something
	edge = {rank = 6.5, needs = LEGS | LEFT, leaves = LOOK | SHOOT | HURT, pace = 0.0}, # the player hangs from the edge by one hand (edge.gd). A parasite gets at the player's face all the same
	lifted = {rank = 6.6, needs = LEGS, leaves = LOOK | SHOOT | HURT}, # off the ground: a friend's gravity gun has the player, or the player is flying (flight.gd). Being lifted gets the player out of nearly everything
	airborne = {rank = 6.6, needs = LEGS, leaves = LOOK | SHOOT | HURT}, # the player falls with the floor and everybody on the floor (freefall.gd). As strong as `lifted`, so neither a friend nor the player's own gravity gun throws the player up there
	landed = {rank = 2.5, needs = LEGS, leaves = LOOK | SHOOT | HURT}, # and down again, on one knee (fall.gd)
	fist = {rank = 5, needs = LEGS | FACE, leaves = DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # the climber's
	rope = {rank = 4, needs = LEGS, leaves = DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # the hurler's hook. A dodge gets the player off the hook
	leg = {rank = 4, needs = LEGS, leaves = DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # the stone hand of the friend who plays the tower (haunt.gd). A dodge tears the player loose
	box = {rank = 3, needs = LEGS | LEFT, leaves = DODGE | LOOK | SHOOT | HURT}, # your arm is in the mystery box (reach.gd)
	jaws = {rank = 3, needs = LEGS | LEFT, leaves = LOOK | SHOOT | HURT}, # and something in the box has the arm
	haul = {rank = 2, needs = LEFT, leaves = MOVE | DODGE | JUMP | LOOK | SHOOT | HURT}, # what you've dragged out of there (reach.gd)
	ride = {rank = 3.6, needs = LEGS | LEFT, leaves = LOOK | SHOOT | HURT, pace = 0.0}, # the player sits on a brute, with an ear in the left hand (ride.gd)
	vault = {rank = 3.4, needs = LEGS | LEFT, leaves = LOOK | SHOOT | HURT, pace = 0.0}, # over a railing with the left hand on the railing (hurdle.gd)
	leap = {rank = 3.4, needs = LEGS, leaves = LOOK | SHOOT | HURT, pace = 0.0}, # over the gap to the other half of the floor (rift.gd)
	hurdle = {rank = 3.4, needs = LEGS, leaves = LOOK | SHOOT | HURT, pace = 0.0}, # and the same while the left hand is busy
	lug = {rank = 1, needs = LEFT, leaves = MOVE | DODGE | JUMP | LOOK | SHOOT | HURT}, # a brick, a skull, a bell: something to throw (lug.gd)
	load = {rank = 1, needs = LEFT | RIGHT, leaves = MOVE | JUMP | LOOK | HURT, away = true}, # and what takes both hands: a chair, a sink
	hose = {rank = 1, needs = LEFT | RIGHT, leaves = MOVE | JUMP | LOOK | HURT, pace = 0.82, away = true}, # the nozzle of a fire hose (nozzle.gd)
	sled = {rank = 3, needs = LEGS, leaves = LOOK | SHOOT | USE | HURT, pace = 0.0}, # the player slides over the floor on a dead enemy (sled.gd)
	sleeve = {rank = 3, needs = LEGS | LEFT, leaves = DODGE | LOOK | SHOOT | HURT}, # a zombie the player pushed over the edge, and the zombie hangs on the player's sleeve (brink.gd)
	slope = {rank = 4, needs = LEGS, leaves = LOOK | SHOOT | USE | HURT}, # you slide down a slab, or the front of the tower (collapse.gd)
	small = {rank = 1, needs = 0, leaves = MOVE | DODGE | JUMP | LOOK | SHOOT | HURT}, # as small as a rat, the player can't use anything made for people (tiny.gd)
	wrist = {rank = 3, needs = LEGS | LEFT, leaves = LOOK | SHOOT | HURT, pace = 0.0}, # of a friend who hangs there (wrist.gd)
	pocket = {rank = 2, needs = LEFT | RIGHT, leaves = MOVE | JUMP | LOOK | HURT, pace = 0.55, away = true}, # something on 3 or 4 (kit.gd)
	bench = {rank = 2, needs = LEGS | LEFT | RIGHT, leaves = LOOK | HURT, pace = 0.0, away = true}, # the player's gun lies on the workbench (bench.gd)
	soda = {rank = 2, needs = LEFT | RIGHT, leaves = MOVE | JUMP | LOOK | HURT, pace = 0.55, away = true},
	cord = {rank = 2, needs = LEFT | RIGHT, leaves = MOVE | JUMP | LOOK | HURT, pace = 0.55, away = true}, # of a generator
	rail = {rank = 3, needs = LEFT, leaves = MOVE | LOOK | SHOOT | HURT}, # you hold on to something, because the floor leans (lean.gd)
	axe = {rank = 0, needs = LEFT, leaves = MOVE | DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # out of a zombie's skull (axe.gd). The axe goes in the player's belt for anything else
	graft_right = {rank = -1, needs = RIGHT, leaves = MOVE | DODGE | JUMP | LOOK | USE | HURT}, # a second brute's arm, on the right (graft.gd). No hand is left for the gun, so the gun is put away
	stump_right = {rank = 2, needs = RIGHT, leaves = DODGE | LOOK | HURT, pace = 0.3}, # and the player shoves the right hand into that arm
	graft = {rank = -1, needs = LEFT, leaves = MOVE | DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # and then the player has the arm. Whatever else wants the player's hand gets the hand, with that arm on
	stump = {rank = 2, needs = LEFT, leaves = DODGE | LOOK | HURT, pace = 0.3}, # you're shoving your hand into a brute's arm (graft.gd)
	throat = {rank = 1, needs = LEFT, leaves = MOVE | DODGE | LOOK | SHOOT | HURT}, # the player has a zombie by the throat (throat.gd)
	club = {rank = 1, needs = LEFT, leaves = MOVE | DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # and then only the zombie's arm (club.gd)
	staff = {rank = 1, needs = LEFT, leaves = MOVE | DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # the necromancer's, hand and all (staff.gd)
	bad = {rank = 1, needs = LEFT, leaves = MOVE | JUMP | LOOK | SHOOT | HURT}, # the player's own hand does what the hand likes, for a second or two (rot.gd)
	sawing = {rank = 2, needs = LEFT | RIGHT, leaves = MOVE | LOOK | HURT, pace = 0.25, away = true}, # and the player saws the hand off
	strap = {rank = 2, needs = LEFT | RIGHT, leaves = MOVE | LOOK | HURT, pace = 0.35, away = true}, # a gargoyle's wings go onto the player's back (wings.gd)
	handless = {rank = 1, needs = LEFT, leaves = MOVE | DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # and from then on the player has one hand
	doll = {rank = 1, needs = LEFT, leaves = MOVE | DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # a summoner's, with an enemy's face (doll.gd)
	collar = {rank = 1, needs = LEFT, leaves = MOVE | DODGE | JUMP | LOOK | SHOOT | HURT}, # or a friend, by the collar, to pull the friend's arm out of the box
}
const STRONG := 3 # the rank from which on something has you, and not you something
# The holds here don't need the same of the player, and still can't be both: off the ground the player can't pull a cord down there, or hold on to a post.
const APART := {lifted = ["cord", "rail"]}

# The holds that `has` asks for in another file. The other holds are in `on`.
const ELSEWHERE := ["suit", "floored", "staggered", "knocked", "landed", "face", "knife", "soda", "cord", "pocket"]
const ON_YOUR_BACK := ["ankle", "claw", "pocket", "graft", "graft_right"] # what can have the player while a zombie drags the player

var me: CharacterBody3D
var on := {} # holds that said so with `take`: what, and who has the player. The other holds are asked where the holds live

func _init(player: CharacterBody3D) -> void:
	me = player

# Whether this has you right now.
func has(what: String) -> bool:
	match what:
		"suit": return me.suit != null
		"floored": return me.fall.how == "down" and me.fall.helpless()
		"staggered": return me.fall.how == "stagger" and not me.fall.pushed and me.fall.helpless()
		"knocked": return (me.fall.how == "knocked" or me.fall.how == "stagger" and me.fall.pushed) and me.fall.helpless()
		"landed": return me.fall.how == "lands" and me.fall.helpless()
		"face": return me.leech != null and me.stab.how == ""
		"knife": return me.stab.how != ""
		"soda", "cord": return me.kit.how == what
		"pocket": return me.kit.how not in ["", "soda", "cord"]
	return on.has(what) and is_instance_valid(on[what])

# Everything that has you, the strongest first. Many ask in every step, and nearly always nothing has you.
func now() -> Array:
	var all := on.keys().filter(func(held: String) -> bool: return held in ALL and has(held))
	if me.suit != null or me.leech != null or me.fall.how or me.stab.how or me.kit.how:
		all.append_array(ELSEWHERE.filter(has))
	return all if all.size() < 2 else ALL.keys().filter(func(held: String) -> bool: return held in all)

# Whether everything that has you leaves you that: MOVE, DODGE, LOOK, SHOOT, USE, HURT.
func can_you(what: int) -> bool:
	return now().all(func(held: String) -> bool: return leaves(held) & what != 0)

func leaves(what: String) -> int:
	return ALL[what].leaves | (SHOOT if what in ["floored", "staggered", "knocked"] and me.fall.armed() else 0)

# How fast you still walk.
func pace() -> float:
	var least := 1.0
	for held: String in now():
		if ALL[held].has("pace"):
			least = minf(least, ALL[held].pace)
		elif on.has(held) and on[held].has_method("pace"): # the pace changes
			least = minf(least, on[held].pace())
	return least

# Whether the hold takes both the player's hands, so the player's gun is put away.
func both_hands() -> bool:
	return now().any(func(held: String) -> bool: return ALL[held].has("away"))

# Your left hand has something else to do and the right one still has the gun.
func one_hand() -> bool:
	return now().any(func(held: String) -> bool: return ALL[held].needs & (LEFT | RIGHT) == LEFT)

func clash(a: String, b: String) -> bool:
	return a != b and (ALL[a].needs & ALL[b].needs != 0 or a in APART.get(b, []) or b in APART.get(a, [])) and not ("edge" in [a, b] and "face" in [a, b]) and not (me.last.lies() and "floored" in [a, b] and (a in ON_YOUR_BACK or b in ON_YOUR_BACK))

# Whether the hold could have the player now. If not, the holder has to wait, or miss.
func free_for(what: String) -> bool:
	return not has(what) and not now().any(func(held: String) -> bool: return clash(held, what) and ALL[held].rank >= ALL[what].rank)

# The hold has the player, and every weaker hold lets go. who: for holds that don't have a separate place in `has`.
func take(what: String, who: Object = null) -> bool:
	if not free_for(what):
		return false
	for held: String in ALL:
		if clash(held, what) and has(held):
			drop(held)
	if who:
		on[what] = who
	return true

func end(what: String) -> void:
	on.erase(what)
	if not pulled():
		me.dragged = Vector3.ZERO

# What carries the player instead of the player's own legs, or null.
func mount() -> Object:
	return on.ride if has("ride") else on.rodeo if has("rodeo") else null

# Whether anything has your legs and may drag you.
func pulled() -> bool:
	return on.keys().any(func(held: String) -> bool: return ALL[held].needs & LEGS and has(held))

# The hold lets go of the player, whatever the hold is.
func drop(what: String) -> void:
	match what:
		"face": me.leech.slip()
		"knife": me.stab.lose()
		"pocket", "soda", "cord": me.kit.cancel()
		"knocked", "landed", "floored", "staggered": me.fall.how = ""
		_:
			if on.has(what):
				var who: Variant = on[what]
				end(what)
				if is_instance_valid(who):
					who.let_go()

# Before the player moves. What's gone has no hold of the player, and where a hold that began without asking clashes with another hold, the weaker hold is dropped.
func step() -> void:
	for held: String in on.keys():
		var who: Variant = on[held]
		if not is_instance_valid(who):
			end(held)
		elif who.has_method("still") and not who.still():
			drop(held)
	var there := now()
	if me.arena.over:
		for held: String in there:
			if held != "face": # the parasite stays in place
				drop(held)
	elif there.size() > 1:
		for i in there.size():
			for k in range(i + 1, there.size()):
				if clash(there[i], there[k]) and has(there[i]) and has(there[k]):
					drop(there[k])

# Whether this is an enemy that has hold of the player, or that the player has hold of: the player's guns and friends leave that enemy alone.
func keeps(e: Node3D) -> bool:
	return e == me.leech or e == me.reach.bug or has("throat") and on.throat.captive == e

# F, while something has the player: true if the holder knew what to do with F.
func use() -> bool:
	for held: String in on:
		if has(held) and on[held].has_method("use"):
			on[held].use()
			return true
	return not can_you(USE)

# V, which hits what has the player. False if the player's gun has to do the hitting.
func hit() -> bool:
	for held: String in on:
		if has(held) and on[held].has_method("hit") and not held.ends_with("_right"): # the right fist has a mouse button (clicks in graft.gd)
			return on[held].hit()
	return false

# Every frame, before your arms are drawn: whatever hangs on you goes where you are at that moment.
func show_at(base: Vector3, delta: float) -> void:
	for held: String in on:
		if has(held) and on[held].has_method("show_at"):
			on[held].show_at(base, delta)

# What the paper tag says about the hold, and the lines under that (signs.gd). strong: about what has the player, or about what the player has in hand.
func said(strong: bool) -> Array:
	for held: String in now(): # the strongest first
		if (ALL[held].rank >= STRONG) == strong and on.has(held) and on[held].has_method("says"):
			var what: String = on[held].says()
			if what:
				return [what, on[held].more() if on[held].has_method("more") else []]
	return []
