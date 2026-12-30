extends RefCounted
# What's in the mystery box, and which finds come past the player's hand: when, how deep, and for how long. No two boxes are alike and nothing
# in here goes by the clock, so nobody can count. The script of the player who reaches in calls `step`, which says what happened. No nodes, so a test can put
# thousands of arms in there (test_box.gd).
#
# The same thing always feels the same (hole.gd shows how):
#   rounds  cartridges that rattle and roll away: ammo for all your guns
#   rag     cloth that slides and gives: an item for the player's pockets is wrapped in the cloth, or a bandage
#   steel   knocks, and is heavy: a gun. With a light in the cracks the gun is a wonder weapon, or a gun that has been in the machine
#   hair    pulls: a head
#   wet     closes softly: the parasite that lives in there
#   warm    breathes: a zombie
#   lure    shines like the best finds in here, but doesn't knock and weighs nothing: the creature that lives here has learned to hold up a light
# What's alive only takes the player's hand after holding a breath ("holds"), which the player can see and hear. Get out in time and the box snaps shut
# behind the player, and the creature sleeps less deeply from then on. Three goes are brave. After the fourth the creature comes out (reach.gd).

const Arena := preload("res://game/arena.gd")
const Guns := preload("res://game/guns.gd")
const Kit := preload("res://game/kit.gd")
const BITES_FROM := 4 # the floor where you may have met a parasite
const LIES_FROM := 3 # and from here on not every light in there is a gun
const STAYS := {rounds = [0.75, 1.25], rag = [1.0, 1.9], steel = [1.0, 1.8], hair = [0.9, 1.5], wet = [0.9, 1.5], warm = [1.3, 2.2], lure = [1.5, 2.6]} # seconds
const HOLDS := [0.85, 1.3] # and how long the creature holds a breath
const EARLY := 0.45 # longer, the first few times you ever hear that
const LIES := 0.7 # of false lights for each real light
const DEEP := 0.93 # from here on there's nothing further in, so what slid away comes back without a deeper reach

var arena: Node3D
var lives := "warm" # and what does: wet, or warm
var luck := randf_range(-0.16, 0.16) # some are rich near the top, and some only at the bottom
var pace := randf_range(0.75, 1.35) # and some are busier than others
var thing := {} # what's against the player's hand: what, and for steel which gun and how often the gun has been in the machine
var last := ""
var left := 0.0 # seconds until the find is gone
var wait := randf_range(0.5, 1.4) # and until the next one comes
var chased := {} # what slid away from you
var chase_at := 0.0 # and how deep that is
var slid := 0 # how often
var noise := 0.4 # until something moves in there
var stirs := 0.0 # how awake the creature is
var wakes := 0.0 # and how awake the creature has to be
var breath := 0.0 # seconds left of holding the breath
var holds_on := false # the console wants the player to keep the gun
var heads := 0 # how often the player pulled out only a head
var dice := RandomNumberGenerator.new() # for what the hand finds
var snaps := 0 # and how often the box has snapped shut behind the player's hand
const PATIENCE := 3 # so often, and the next time the creature doesn't stay in there

func _init(from: Node3D) -> void:
	arena = from
	dice.seed = randi() # so two runs with the same seed find the same
	if arena.wave >= BITES_FROM and randf() < 0.55:
		lives = "wet"
	wakes = nerve()

# Fully random: however long the player has been in there, the bite is never more likely to come now than a moment ago.
func nerve() -> float:
	return clampf(-log(maxf(randf(), 0.001)), 0.12, 3.0) * (1.5 if arena.wave < BITES_FROM else 1.0) * pow(0.6, snaps)

# deep: how far the player's arm is in, 0-1. Returns "" or what just happened: "touch", "gone", "rustle", "holds" (the creature holds a breath), or "bites".
func step(delta: float, deep: float, extra := 0.0) -> String:
	if breath > 0:
		breath -= delta
		return "bites" if breath <= 0 else ""
	stirs += delta * rate(deep)
	if stirs >= wakes:
		breath = randf_range(HOLDS[0], HOLDS[1]) + extra
		if thing.get("what", "") != "steel" or randf() < 0.3 and not holds_on: # the find is gone. But a gun mostly still lies there, and the gun makes letting go hard
			thing = {}
		return "holds"
	if thing:
		left -= delta
		if left > 0:
			return ""
		if thing.what in ["rounds", "rag", "steel"] and randf() < [0.6, 0.3, 0.1][mini(slid, 2)]: # the find slides away, and the player goes after the find
			chased = thing
			chase_at = minf(deep + randf_range(0.05, 0.17), DEEP)
			slid += 1
		last = thing.what
		thing = {}
		wait = gap()
		return "gone"
	wait -= delta
	noise -= delta
	if chased and deep >= chase_at and wait < 0.9:
		touch(chased)
		chased = {}
		return "touch"
	if wait <= 0:
		touch(find(deep))
		return "touch"
	if noise <= 0:
		noise = randf_range(0.25, 0.9)
		return "rustle"
	return ""

func touch(prize: Dictionary) -> void:
	thing = prize
	left = randf_range(STAYS[prize.what][0], STAYS[prize.what][1])

# For the console: the named find comes now.
func brings(what: String) -> void:
	if what == "tug":
		what = "wonder"
	if what in ["breath", "whole"]:
		if what == "whole":
			lives = "warm"
		wakes = 0.0
		return
	chased = lie() if what == "lure" else gun(what if what != "machine" else "packed") if what in ["steel", "wonder", "machine"] else {what = "rag", id = pocket()} if what == "rag" else {what = what}
	chase_at = 0.0
	wait = 0.0

func gap() -> float:
	return (randf_range(0.25, 1.3) if randf() < 0.75 else randf_range(1.3, 2.3)) * pace

# How quickly the creature wakes up.
func rate(deep: float) -> float:
	return 0.015 + 0.21 * pow(clampf(deep, 0, 1), 1.6)

# The player got the arm out in time. What the player had there is gone for good, and the creature won't sleep as deeply again.
func missed() -> void:
	breath = 0
	stirs = 0
	snaps += 1
	wakes = nerve()
	thing = {}
	chased = {}
	slid = 0
	wait = gap()

# You're out, and may go in again.
func out() -> void:
	thing = {}
	chased = {}
	slid = 0
	wait = maxf(wait, randf_range(0.3, 0.8))

# How likely each kind of find is that deep.
func weigh(deep: float) -> Dictionary:
	var d := clampf(deep + luck, 0, 1)
	var best := 0.85 * smoothstep(0.4, 0.95, d)
	var packed := 0.6 * smoothstep(0.55, 1.0, d)
	return {
		rounds = lerpf(1.0, 0.14, d),
		rag = lerpf(0.3, 0.5, d),
		steel = 0.12 + 0.75 * smoothstep(0.1, 0.4, d) - 0.45 * smoothstep(0.7, 1.0, d),
		wonder = best,
		packed = packed,
		hair = lerpf(0.12, 0.3, d),
		lure = (best + packed) * LIES if arena.wave >= LIES_FROM and arena.hud.learnt("light") > 0 else 0.0, # never before you've seen a real one
		alive = lerpf(0.12, 0.75, d) * (0.6 + 0.8 * minf(stirs / wakes, 1)), # the more often the player feels the creature, the sooner the creature wakes up
	}

func find(deep: float) -> Dictionary:
	var odds := weigh(deep)
	for k: String in odds: # rarely the same one twice
		if last == ("steel" if k in ["wonder", "packed"] else lives if k == "alive" else k):
			odds[k] *= 0.45
	var got: String = odds.keys()[dice.rand_weighted(PackedFloat32Array(odds.values()))]
	slid = 0
	match got:
		"steel", "wonder", "packed": return gun(got)
		"lure": return lie()
		"alive": return {what = lives}
		"rag": return {what = "rag", id = pocket()}
	return {what = got}

# One that you don't have yet.
func gun(sort: String) -> Dictionary:
	var wonder := sort == "wonder" or sort == "packed" and randf() < 0.35
	var fine := func(id: String) -> bool: return id != "pistol" and not arena.player.loadout.owned(id)
	var pool: Array = Guns.ALL.keys().filter(func(id: String) -> bool: return fine.call(id) and Guns.ALL[id].has("wonder") == wonder)
	if not pool: # the player has all the guns
		pool = Guns.ALL.keys().filter(fine)
	return {what = "steel", id = pool.pick_random(), level = int(sort == "packed")}

# The lure looks just like a real gun's light.
func lie() -> Dictionary:
	var lure_gun := gun("packed" if randf() < 0.4 else "wonder")
	lure_gun.what = "lure"
	return lure_gun

# The enemies are all dead, and so is whatever was in there: what the player's hand finds then. Never the best, or everybody would wait for the end of the fight.
func remains(deep: float) -> Dictionary:
	return thing if thing.get("what", "") in ["steel", "rag", "rounds"] else gun("steel") if deep > 0.35 else {what = "rounds"}

# How good a gun is, to compare two guns.
static func worth(id: String, level: int) -> float:
	return level * 1.5 + (2.0 if Guns.ALL[id].has("wonder") else 0.0 if id != "pistol" else -1.0)

# What's in the rag: "" for a bandage.
func pocket() -> String:
	var open: Array = Kit.UNLOCKS.keys().filter(func(n: int) -> bool: return n < arena.wave and not arena.player.kit.full(Kit.UNLOCKS[n]))
	return Kit.UNLOCKS[open.pick_random()] if open else ""

# The light the find gives, or black.
static func glow(prize: Dictionary) -> Color:
	if prize.get("what", "") not in ["steel", "lure"] or prize.level == 0 and not Guns.ALL[prize.id].has("wonder"):
		return Color.BLACK
	return Color(Guns.LEVEL_COLORS[prize.level]) if prize.level else Color(Guns.ALL[prize.id].glow)
