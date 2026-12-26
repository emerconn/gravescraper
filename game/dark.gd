extends RefCounted
# What's in the mystery box, and what of it comes past your hand: when, how deep, and for how long. No two boxes are alike and nothing
# in here goes by the clock, so nobody can count. Whoever reaches in calls `step`, which says what happened. No nodes, so a test can put
# thousands of arms in there (test_box.gd).
#
# The same thing always feels the same (hole.gd shows how):
#   rounds  cartridges that rattle and roll away: ammo for all your guns
#   rag     cloth that slides and gives: something for your pockets is wrapped in it, or a bandage
#   steel   it knocks, and it's heavy: a gun. With a light in the cracks it's a wonder weapon, or one that's been in the machine
#   hair    it pulls: a head
#   wet     it closes softly: the parasite that lives in there
#   warm    it breathes: somebody
#   lure    it shines like the best things in here, but it doesn't knock and it weighs nothing: what lives here has learned to hold up a light
# What's alive only takes your hand after it has held its breath ("holds"), which you can see and hear. Get out in time and it snaps shut
# behind you, and sleeps less deeply from then on. Three goes are brave. After the fourth it comes out (reach.gd).

const Arena := preload("res://game/arena.gd")
const Guns := preload("res://game/guns.gd")
const Kit := preload("res://game/kit.gd")
const BITES_FROM := 4 # the floor where you may have met a parasite
const LIES_FROM := 3 # and from here on not every light in there is a gun
const STAYS := {rounds = [0.75, 1.25], rag = [1.0, 1.9], steel = [1.0, 1.8], hair = [0.9, 1.5], wet = [0.9, 1.5], warm = [1.3, 2.2], lure = [1.5, 2.6]} # seconds
const HOLDS := [0.85, 1.3] # and how long it holds its breath
const EARLY := 0.45 # longer, the first few times you ever hear that
const LIES := 0.7 # of them for each real one
const DEEP := 0.93 # from here on there's nothing further in, so what slid away comes back by itself

var arena: Node3D
var lives := "warm" # and what does: wet, or warm
var luck := randf_range(-0.16, 0.16) # some are rich near the top, and some only at the bottom
var pace := randf_range(0.75, 1.35) # and some are busier than others
var thing := {} # what's against your hand: what, and for steel which gun and how often it's been in the machine
var last := ""
var left := 0.0 # seconds until it's gone
var wait := randf_range(0.5, 1.4) # and until the next one comes
var chased := {} # what slid away from you
var chase_at := 0.0 # and how deep that is
var slid := 0 # how often
var noise := 0.4 # until something moves in there
var stirs := 0.0 # how awake it is
var wakes := 0.0 # and how awake it has to be
var breath := 0.0 # seconds left of holding it
var holds_on := false # the console wants you to still have it
var heads := 0 # how often you pulled out only somebody's head
var snaps := 0 # and how often it has snapped shut behind it
const PATIENCE := 3 # so often, and the next time it doesn't stay in there

func _init(from: Node3D) -> void:
	arena = from
	if arena.wave >= BITES_FROM and randf() < 0.55:
		lives = "wet"
	wakes = nerve()

# As random as it gets: however long you've been in there, it's never more likely to come now than it was a moment ago.
func nerve() -> float:
	return clampf(-log(maxf(randf(), 0.001)), 0.12, 3.0) * (1.5 if arena.wave < BITES_FROM else 1.0) * pow(0.6, snaps)

# deep: how far your arm is in, 0-1. Returns "" or what just happened: "touch", "gone", "rustle", "holds" its breath, or "bites".
func step(delta: float, deep: float, extra := 0.0) -> String:
	if breath > 0:
		breath -= delta
		return "bites" if breath <= 0 else ""
	stirs += delta * rate(deep)
	if stirs >= wakes:
		breath = randf_range(HOLDS[0], HOLDS[1]) + extra
		if thing.get("what", "") != "steel" or randf() < 0.3 and not holds_on: # that's gone. But a gun mostly still lies there, and that's the worst of it
			thing = {}
		return "holds"
	if thing:
		left -= delta
		if left > 0:
			return ""
		if thing.what in ["rounds", "rag", "steel"] and randf() < [0.6, 0.3, 0.1][mini(slid, 2)]: # it slides away, and you go after it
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

func touch(it: Dictionary) -> void:
	thing = it
	left = randf_range(STAYS[it.what][0], STAYS[it.what][1])

# For the console: that's what comes now.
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

# How quickly it wakes up.
func rate(deep: float) -> float:
	return 0.015 + 0.21 * pow(clampf(deep, 0, 1), 1.6)

# You got your arm out in time. What you had there is gone for good, and it won't sleep as deeply again.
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

# How likely each of them is that deep.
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
		alive = lerpf(0.12, 0.75, d) * (0.6 + 0.8 * minf(stirs / wakes, 1)), # the more often you feel it, the sooner it wakes up
	}

func find(deep: float) -> Dictionary:
	var odds := weigh(deep)
	for k: String in odds: # rarely the same one twice
		if last == ("steel" if k in ["wonder", "packed"] else lives if k == "alive" else k):
			odds[k] *= 0.45
	var roll: float = randf() * odds.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	var got := "rounds"
	for k: String in odds:
		roll -= odds[k]
		if roll <= 0:
			got = k
			break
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
	var fine := func(id: String) -> bool: return id != "pistol" and not arena.player.owned(id)
	var pool: Array = Guns.ALL.keys().filter(func(id: String) -> bool: return fine.call(id) and Guns.ALL[id].has("wonder") == wonder)
	if not pool: # you have them all
		pool = Guns.ALL.keys().filter(fine)
	return {what = "steel", id = pool.pick_random(), level = int(sort == "packed")}

# It looks just like one of them.
func lie() -> Dictionary:
	var it := gun("packed" if randf() < 0.4 else "wonder")
	it.what = "lure"
	return it

# They're all dead, and so is whatever was in there: what your hand finds then. Never the best, or everybody would wait for that.
func remains(deep: float) -> Dictionary:
	return thing if thing.get("what", "") in ["steel", "rag", "rounds"] else gun("steel") if deep > 0.35 else {what = "rounds"}

# How good a gun is, to compare two of them.
static func worth(id: String, level: int) -> float:
	return level * 1.5 + (2.0 if Guns.ALL[id].has("wonder") else 0.0 if id != "pistol" else -1.0)

# What's in the rag: "" for a bandage.
func pocket() -> String:
	var open: Array = Kit.UNLOCKS.keys().filter(func(n: int) -> bool: return n < arena.wave)
	return Kit.UNLOCKS[open.pick_random()] if open and not arena.player.kit.full() else ""

# The light it gives, or black.
static func glow(it: Dictionary) -> Color:
	if it.get("what", "") not in ["steel", "lure"] or it.level == 0 and not Guns.ALL[it.id].has("wonder"):
		return Color.BLACK
	return Color(Guns.LEVEL_COLORS[it.level]) if it.level else Color(Guns.ALL[it.id].glow)
