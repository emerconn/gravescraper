extends RefCounted
# Who has hold of you: the only place that knows. A parasite, a rope, a giant's fist, the iron coffin, a can, a throat in your left hand.
# Ask here whether you can still do something (`can_you`), whether something may have you (`free_for`), and what your hands are doing.
#
# Something new is a line in ALL, and two calls:
#   if me.holds.take("edge", self):   # false if you're in stronger hands. Whoever is weaker and in the way has let go of you
#   me.holds.end("edge")              # when it's over. Nothing else has to be put right
# `self` needs a let_go(), which is called when something stronger wants you, or you die. It may also have use() (what F does
# meanwhile), hit() (what V does), says() and more() (what the paper tag says), pace() and still() (false as soon as it can't have you any more). If it's freed, it's over too.
# Where your left hand is meanwhile, you say with me.limbs.hold_on. If only that one is busy you go on shooting with the other (onehand.gd).

# What of you it takes. Two that need the same thing can't both have you.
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

# rank: the stronger one wins, and has you at once. Those with the same rank wait for each other. pace: how fast you still walk.
# away: your gun is put away for it.
const ALL := {
	suit = {rank = 9, needs = ALL_OF_YOU, leaves = LOOK, away = true}, # the iron coffin (mech.gd)
	floored = {rank = 8, needs = ALL_OF_YOU, leaves = LOOK}, # on your back, after a KABOOM or with no health left (fall.gd). You can shoot once you've found your gun
	staggered = {rank = 8, needs = ALL_OF_YOU, leaves = LOOK}, # brought to your knees by one
	face = {rank = 7, needs = LEFT | RIGHT | FACE, leaves = MOVE | JUMP | LOOK, pace = 0.55, away = true}, # a parasite (leech.gd)
	knife = {rank = 7, needs = LEFT | RIGHT | FACE, leaves = MOVE | JUMP | LOOK, pace = 0.55, away = true}, # and killing it (stab.gd)
	knocked = {rank = 6, needs = ALL_OF_YOU, leaves = LOOK}, # over, by a friend
	sewn = {rank = 6, needs = LEGS | FACE, leaves = DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # the arms of the rest of them (heap.gd). V beats it off, and a dodge tears you loose. Parasites wait as long as it has you (leech.gd)
	ankle = {rank = 6.8, needs = LEGS, leaves = LOOK | SHOOT}, # one of them drags you by it (last.gd)
	claw = {rank = 6.8, needs = LEFT, leaves = LOOK | SHOOT}, # and you hold on to something
	edge = {rank = 6.5, needs = LEGS | LEFT, leaves = LOOK | SHOOT | HURT, pace = 0.0}, # you hang from it by one hand (edge.gd). A parasite gets at your face all the same
	lifted = {rank = 6.6, needs = LEGS, leaves = LOOK | SHOOT | HURT}, # off your feet: a friend's gravity gun has you, or you're flying (flight.gd). It gets you out of nearly everything
	landed = {rank = 2.5, needs = LEGS, leaves = LOOK | SHOOT | HURT}, # and down again, on one knee (fall.gd)
	fist = {rank = 5, needs = LEGS | FACE, leaves = DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # the climber's
	rope = {rank = 4, needs = LEGS, leaves = DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # the hurler's hook. A dodge gets you off it
	leg = {rank = 4, needs = LEGS, leaves = DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # the stone hand of whoever is the tower (haunt.gd). A dodge tears you loose
	box = {rank = 3, needs = LEGS | LEFT, leaves = DODGE | LOOK | SHOOT | HURT}, # your arm is in the mystery box (reach.gd)
	jaws = {rank = 3, needs = LEGS | LEFT, leaves = LOOK | SHOOT | HURT}, # and something in there has it
	haul = {rank = 2, needs = LEFT, leaves = MOVE | DODGE | JUMP | LOOK | SHOOT | HURT}, # what you've dragged out of there (reach.gd)
	sleeve = {rank = 3, needs = LEGS | LEFT, leaves = DODGE | LOOK | SHOOT | HURT}, # somebody you pushed over the edge, and he hangs on it (brink.gd)
	slope = {rank = 4, needs = LEGS, leaves = LOOK | SHOOT | USE | HURT}, # you slide down a slab, or the front of the tower (collapse.gd)
	wrist = {rank = 3, needs = LEGS | LEFT, leaves = LOOK | SHOOT | HURT, pace = 0.0}, # of a friend who hangs there (wrist.gd)
	pocket = {rank = 2, needs = LEFT | RIGHT, leaves = MOVE | JUMP | LOOK | HURT, pace = 0.55, away = true}, # something on 3 or 4 (kit.gd)
	soda = {rank = 2, needs = LEFT | RIGHT, leaves = MOVE | JUMP | LOOK | HURT, pace = 0.55, away = true},
	cord = {rank = 2, needs = LEFT | RIGHT, leaves = MOVE | JUMP | LOOK | HURT, pace = 0.55, away = true}, # of a generator
	rail = {rank = 3, needs = LEFT, leaves = MOVE | LOOK | SHOOT | HURT}, # you hold on to something, because the floor leans (lean.gd)
	axe = {rank = 0, needs = LEFT, leaves = MOVE | DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # out of somebody's skull (axe.gd). It goes in your belt for anything else
	graft = {rank = -1, needs = LEFT, leaves = MOVE | DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # and then you have it. Whatever else wants your hand gets it, with that arm on
	stump = {rank = 2, needs = LEFT, leaves = DODGE | LOOK | HURT, pace = 0.3}, # you're shoving your hand into a brute's arm (graft.gd)
	throat = {rank = 1, needs = LEFT, leaves = MOVE | DODGE | LOOK | SHOOT | HURT}, # you have one of them by it (throat.gd)
	club = {rank = 1, needs = LEFT, leaves = MOVE | DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # and then only their arm (club.gd)
	staff = {rank = 1, needs = LEFT, leaves = MOVE | DODGE | JUMP | LOOK | SHOOT | USE | HURT}, # the necromancer's, hand and all (staff.gd)
	collar = {rank = 1, needs = LEFT, leaves = MOVE | DODGE | JUMP | LOOK | SHOOT | HURT}, # or a friend, by it, to pull their arm out of the box
}
const STRONG := 3 # the rank from which on something has you, and not you something
# These don't need the same of you, and still can't be both: off your feet you can't pull a cord down there, or hold on to a post.
const APART := {lifted = ["cord", "rail"]}

const ON_YOUR_BACK := ["ankle", "claw", "pocket", "graft"] # what can have you while they drag you

var me: CharacterBody3D
var on := {} # those that said so with `take`: what, and who it is. The others are asked where they live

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

# Everything that has you, the strongest first.
func now() -> Array:
	return ALL.keys().filter(has)

# Whether everything that has you leaves you that: MOVE, DODGE, LOOK, SHOOT, USE, HURT.
func can_you(what: int) -> bool:
	for held: String in ALL:
		if not leaves(held) & what and has(held):
			return false
	return true

func leaves(what: String) -> int:
	return ALL[what].leaves | (SHOOT if what in ["floored", "staggered", "knocked"] and me.fall.armed() else 0)

# How fast you still walk.
func pace() -> float:
	var least := 1.0
	for held: String in ALL:
		if ALL[held].has("pace") and has(held):
			least = minf(least, ALL[held].pace)
		elif on.has(held) and has(held) and on[held].has_method("pace"): # it changes
			least = minf(least, on[held].pace())
	return least

# Whether it takes both your hands, so your gun is put away.
func both_hands() -> bool:
	return ALL.keys().any(func(held: String) -> bool: return ALL[held].has("away") and has(held))

# Your left hand has something else to do and the right one still has the gun.
func one_hand() -> bool:
	return ALL.keys().any(func(held: String) -> bool: return ALL[held].needs & (LEFT | RIGHT) == LEFT and has(held))

func clash(a: String, b: String) -> bool:
	return a != b and (ALL[a].needs & ALL[b].needs != 0 or a in APART.get(b, []) or b in APART.get(a, [])) and not ("edge" in [a, b] and "face" in [a, b]) and not (me.last.lies() and "floored" in [a, b] and (a in ON_YOUR_BACK or b in ON_YOUR_BACK))

# Whether it could have you now. If not, it has to wait, or miss.
func free_for(what: String) -> bool:
	return not has(what) and not ALL.keys().any(func(held: String) -> bool: return clash(held, what) and ALL[held].rank >= ALL[what].rank and has(held))

# It has you, and whoever is weaker lets go. who: for those that don't have a place of their own in `has`.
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

# Whether anything has your legs and may drag you.
func pulled() -> bool:
	return on.keys().any(func(held: String) -> bool: return ALL[held].needs & LEGS and has(held))

# It lets go of you, whatever it is.
func drop(what: String) -> void:
	match what:
		"face": me.leech.slip()
		"knife": me.stab.lose()
		"pocket", "soda", "cord": me.kit.cancel()
		"knocked", "landed": me.fall.how = ""
		_:
			if on.has(what):
				var who: Variant = on[what]
				end(what)
				if is_instance_valid(who):
					who.let_go()

# Before you move. What's gone has no hold of you, and what began without asking is put in its place.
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
			if held != "face": # that one stays where it is
				drop(held)
	elif there.size() > 1:
		for i in there.size():
			for k in range(i + 1, there.size()):
				if clash(there[i], there[k]) and has(there[i]) and has(there[k]):
					drop(there[k])

# Whether this is somebody who has hold of you, or you of them: your guns and your friends leave them alone.
func keeps(e: Node3D) -> bool:
	return e == me.leech or e == me.reach.bug or has("throat") and on.throat.it == e

# F, while something has you: true if it knew what to do with it.
func use() -> bool:
	for held: String in on:
		if has(held) and on[held].has_method("use"):
			on[held].use()
			return true
	return not can_you(USE)

# V, which hits what has you. False if it's your gun that has to do it.
func hit() -> bool:
	for held: String in on:
		if has(held) and on[held].has_method("hit"):
			return on[held].hit()
	return false

# Every frame, before your arms are drawn: whatever hangs on you goes where you are at that moment.
func show_at(base: Vector3, delta: float) -> void:
	for held: String in on:
		if has(held) and on[held].has_method("show_at"):
			on[held].show_at(base, delta)

# What the paper tag says about it, and the lines under that (signs.gd). strong: about what has you, or about what you have in your hand.
func said(strong: bool) -> Array:
	for held: String in ALL: # the strongest first
		if (ALL[held].rank >= STRONG) == strong and on.has(held) and has(held) and on[held].has_method("says"):
			var what: String = on[held].says()
			if what:
				return [what, on[held].more() if on[held].has_method("more") else []]
	return []
