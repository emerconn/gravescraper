extends RefCounted
# Every sound is made here. Most are rebuilt from the measured shapes of real recordings (shapes.gd, written by
# test/match_sounds.mjs). The ones nothing real sounds like are made from layers mixed together:
#   n: noise     [start, seconds, volume, low-pass Hz from, to, high-pass Hz, attack seconds, decay per second]
#   t: tone      [start, seconds, volume, Hz from, to, attack, decay]          a sine that slides, for thumps
#   m: metal     [start, seconds, volume, Hz, decay]                           a ring of clashing tones
#   v: voice     [start, seconds, volume, Hz from, to, breath 0-1, mouth from, to]   a throat; mouth 0 is closed, 1 is open
# "drive" is how hard it distorts, "rate" the quality (dull sounds need less), "loud" the final peak.

const Shapes := preload("res://game/shapes.gd")
const Guns := preload("res://game/guns.gd")
const DRIVE := {gun_pistol = 1.6, gun_sawed_off = 1.8, gun_smg = 1.5, gun_revolver = 1.8, gun_rifle = 1.6, gun_minigun = 1.5, boom = 4.0,
	impact = 2.5, head = 2.5, dig = 2.5, chest = 3.0, rip = 2.5, crack = 2.5, thud = 2.5,
	hit = 3.0, headshot = 3.0, gore = 2.5, slice = 3.0, chunk = 2.0, groan = 2.6, snarl = 3.2, kill = 3.2, scream = 3.0, roar = 2.5} # recorded bangs are nearly all peak; this brings up the rest
const PUNCH := {gun_pistol = {size = 0.4, snap = 1.0, tail = 0.8}, gun_sawed_off = {size = 1.0, snap = 0.7, tail = 1.8}, gun_smg = {size = 0.25, snap = 0.9, tail = 0.5},
	gun_revolver = {size = 0.9, snap = 1.1, tail = 1.7}, gun_rifle = {size = 0.62, snap = 1.2, tail = 0.9}, gun_minigun = {size = 0.5, snap = 0.8, tail = 0.4}}
const LATCH := {mag_out = 0.35, mag_in = 0.75, rack = 0.8, clack = 1.0, shell_in = 0.4, lock = 0.9} # how heavy the metal under each is
# Flesh on its own sounds like mush. What makes a hit hurt is the smack and thump under it, and bones breaking.
const SMACK := {hit = {size = 0.35, bones = 0}, headshot = {size = 0.4, bones = 3}, gore = {size = 0.15, bones = 1}, slice = {size = 0.8, bones = 4, blade = true},
	head = {size = 0.8, bones = 6}, chest = {size = 1.0, bones = 5}, rip = {size = 0.5, bones = 4}}
const LEVELS := {
	coins = -0.5, nuke = 6.5, mag_out = 0.0, mag_in = -0.5, rack = 3.0, clack = 2.5, shell_in = 1.5, lock = -1.5, click = -0.5, spin = -1.0, rain = -16.0, thunder = -2.5,
	gun_revolver = 4.0, gun_sawed_off = 3.5, gun_pistol = 4.5, step = -5.5, shuffle = -10.0, casing = -6.0, impact = 7.0, thud = 9.0, groan = -1.5, hit = 1.0,
	headshot = 1.5, snarl = -8.0, scream = -1.5, slice = 2.5, kill = 2.5, gore = 6.5, chunk = -3.0, plop = -14.5, rip = 6.5, head = 7.5, chest = 6.0, crack = -3.0,
	roar = 0.0, boom = 12.0, blast = 3.0, dig = 4.0, hurt = -6.5, gun_minigun = -2.5, gun_smg = 2.5, gun_rifle = 2.5, gun_nail_gun = 2.5, gun_freeze = -9.0,
	buy = -4.5, deny = -6.5, wind = -9.0, heart = 0.5, far = -3.0, wonder = -9.5, heal = -0.5, power = -2.5, swing = -8.0, orb = 3.0, die = -7.0, reload_minigun = -13.5,
	gun_scythe = -1.0, gun_gravity = 4.5, gun_tesla = -0.5, shatter = 3.5, freeze = 2.5, wave = 0.5, rumble = -2.5} # dB
const EASE := 0.25 # the last share of every layer slides to silence; stopping short clicks
const VOICES := 18 # sounds at once; beyond that the small ones make way
const SMALL := ["shuffle", "casing", "plop", "chunk", "thud", "crack", "impact", "groan", "gore"]
const MOST := {groan = 4, scream = 2, snarl = 3, kill = 3, shuffle = 4, casing = 4, plop = 3, thud = 3, chunk = 2, impact = 3, crack = 2, gore = 3, rip = 2, slice = 3,
	head = 2, chest = 2, hit = 3, headshot = 2, boom = 2, blast = 2, dig = 3} # at once; one more and the oldest makes way. Guns get two.

static var all := {} # name: its variants. Fills up in the background, because making them takes a while.
static var started := false
static var last := {} # name: the variant played most recently

# What each sound is made of. A list has variants, so repeats don't sound the same.
static func recipes() -> Dictionary:
	var r := {
		heal = {rate = 32000, drive = 1.6, loud = 0.8, # a sharp breath in, then warmth that melts away
			n = [[0, 0.32, 0.8, 1200, 5200, 700, 0.2, 3]],
			t = [[0.16, 1.9, 0.7, 330, 392, 0.03, 3.2], [0.24, 1.9, 0.6, 494, 587, 0.03, 3.2], [0.32, 1.9, 0.5, 659, 784, 0.03, 3]],
			m = [[0.32, 1.7, 0.12, 1568, 4]]},
		power = {rate = 32000, drive = 2.2, loud = 0.95, # rushes in, then hits
			n = [[0, 0.34, 0.9, 500, 7000, 300, 0.3, 1], [0.34, 0.5, 0.9, 6000, 400, 150, 0.001, 9]],
			t = [[0.34, 0.5, 0.8, 210, 62, 0.001, 9]],
			v = [[0.34, 1.5, 0.7, 220, 220, 0.2, 0.7, 1.0], [0.34, 1.5, 0.6, 330, 330, 0.2, 0.6, 1.0]],
			m = [[0.34, 1.5, 0.5, 659, 2.6], [0.34, 1.3, 0.35, 988, 3.2]]},
		casing = many(8, casing),
		coins = many(3, till),
		click = many(3, latch.bind(0.15)),
		spin = many(3, ratchet),
		buy = {rate = 32000, drive = 1.5, loud = 0.8, n = [[0, 0.03, 0.8, 6000, 1500, 300, 0.001, 100], [0.13, 0.05, 1.0, 4200, 800, 120, 0.001, 65]], m = [[0, 0.12, 0.3, 1500, 32], [0.13, 0.35, 0.45, 920, 13]], t = [[0.13, 0.14, 0.8, 130, 62, 0.001, 24]]},
		deny = {rate = 22050, drive = 1.5, loud = 0.7, n = [[0, 0.03, 0.8, 3500, 900, 200, 0.001, 90], [0.1, 0.035, 0.9, 2600, 700, 150, 0.001, 85]], m = [[0.1, 0.08, 0.2, 700, 45]]},
		wonder = {rate = 32000, drive = 1.8, loud = 0.85, v = [[0, 1.9, 0.6, 220, 220, 0.25, 0.5, 0.9], [0.02, 1.9, 0.6, 262, 261, 0.25, 0.5, 0.8], [0.05, 1.9, 0.6, 330, 329, 0.25, 0.6, 0.8]], t = [[0, 1.9, 0.3, 110, 110, 0.05, 1.8]], m = [[0, 1.8, 0.45, 784, 2.4], [0.18, 1.6, 0.3, 1175, 2.8]]},
		wave = {rate = 16000, drive = 2.0, loud = 0.95, t = [[0, 1.6, 1.0, 88, 34, 0.003, 3.2], [0.42, 1.8, 0.9, 80, 31, 0.003, 2.8]], n = [[0, 0.5, 0.5, 1200, 140, 40, 0.003, 9], [0.42, 1.6, 0.4, 900, 100, 40, 0.003, 3]], v = [[0.42, 2.0, 0.35, 41, 39, 0.3, 0.1, 0.5]], echo = [[0.26, 0.25]]},
		rumble = {rate = 11025, drive = 2.0, loud = 0.85, n = [[0, 2.0, 1.0, 260, 120, 25, 0.25, 1.1], [0.2, 1.6, 0.35, 1400, 500, 200, 0.3, 1.8]], t = [[0, 1.9, 0.6, 38, 52, 0.3, 1]]},
		freeze = {rate = 32000, drive = 1.3, loud = 0.7, n = [[0, 0.7, 0.5, 3000, 9000, 2200, 0.15, 5], [0.12, 0.02, 0.8, 12000, 7000, 2500, 0.0005, 200], [0.21, 0.02, 0.9, 12000, 6000, 2000, 0.0005, 180], [0.33, 0.03, 1.0, 11000, 5000, 1800, 0.0005, 140]], m = [[0.2, 0.4, 0.2, 3300, 12]]},
	}
	for id: String in Guns.ALL:
		if Guns.ALL[id].has("sound"):
			r["gun_" + id] = Guns.ALL[id].sound
	for n: String in Shapes.ALL:
		var takes := 2 if Shapes.ALL[n].size() < 5 and Shapes.ALL[n][0].length() < 3000 else 1
		r[n] = []
		for take in takes:
			for shape: String in Shapes.ALL[n]:
				r[n].append({shape = shape, drive = DRIVE.get(n, 1.6), loud = 0.95})
				if n in PUNCH: # a recorded gun alone sounds thin
					r[n][-1].body = gunshot(PUNCH[n])
				elif n in ["boom", "blast"]:
					r[n][-1].body = bang(1.0 if n == "boom" else 0.3)
				elif n == "nuke":
					r[n][-1].body = cataclysm()
				elif n in LATCH:
					r[n][-1].body = latch(LATCH[n])
				elif n == "impact":
					r[n][-1].body = chip()
				elif n == "step":
					r[n][-1].body = boot()
				elif n in SMACK:
					r[n][-1].body = smack(SMACK[n])
	return r

static func many(count: int, make_one: Callable) -> Array:
	return range(count).map(func(_i: int) -> Dictionary: return make_one.call())

# size: how big the gun is, 0-1. snap: how sharp. tail: seconds the echo rolls on for.
# Shaped like recordings of real ones: nearly everything is between 180 and 1400 Hz and over in 30 ms, and then a dark echo
# comes back off the buildings. Bright noise that goes on is what a toy sounds like. Under that, the thump you feel.
static func gunshot(s: Dictionary) -> Dictionary:
	var big: float = s.size
	var tail: float = s.tail
	return {gun = true, rate = 32000, drive = 3.4 + big * 1.6, loud = 0.97, punch = [0.016 + big * 0.012, 0.26 + big * 0.1, 46 - big * 18],
		n = [
			[0, 0.003, s.snap, 14000, 6000, 1500, 0.00005, 0], # the crack
			[0, 0.03 + big * 0.025, 1.5, vary(3400 - big * 900), 500, 150, 0.0001, 62 - big * 22], # the blast
			[0.004, 0.11 + big * 0.12, 0.8, vary(900 - big * 200), 160, 80, 0.001, 30 - big * 12], # air being shoved
			[0.07, tail, 0.2 + big * 0.14, vary(1500), 320, 220, 0.045, 5.0 / tail], # the echo coming back
			[0.2, tail, 0.1 + big * 0.1, vary(750), 190, 120, 0.1, 3.8 / tail]], # and rolling away
		t = [
			[0, 0.009, 2.6, vary(1500 - big * 350), 260, 0.00002, 190], # one solid spike: noise alone has no front edge
			[0, 0.032, 2.0, vary(520 - big * 130), 130, 0.00005, 85 - big * 20], # the fist
			[0, 0.12 + big * 0.1, 1.5, vary(215 - big * 50), 62, 0.0002, 30 - big * 11]], # the weight behind it
		echo = [[vary(0.095), 0.1], [vary(0.17), 0.08], [vary(0.27), 0.03 + big * 0.06], [vary(0.41), big * 0.07]]}

# A hard sole on concrete: heel, then toe, and over at once. Anything that lingers sounds wet.
static func boot() -> Dictionary:
	var toe := randf_range(0.045, 0.075)
	return {rate = 32000, drive = 1.8, loud = 0.9,
		n = [[0, 0.012, 0.9, vary(6500), 2500, 500, 0.0004, 260], [0, 0.05, 0.6, vary(1400), 500, 120, 0.001, 75],
			[toe, 0.01, 0.45, vary(5000), 2000, 500, 0.0004, 280], [toe, 0.035, 0.3, vary(1100), 400, 120, 0.001, 95]],
		t = [[0, 0.08, 1.0, vary(150), 62, 0.001, 48]]}

# Brass on concrete: dry clicks with hardly any ring (more and it's a wind chime), bouncing faster and faster.
static func casing() -> Dictionary:
	var r := {rate = 44100, drive = 1.6, loud = 0.7, n = [], m = []}
	var at := 0.0
	var gap := randf_range(0.08, 0.14)
	var hard := 1.0
	var ping := randf_range(4800, 6800)
	for i in randi_range(3, 6):
		r.n.append([at, 0.012, hard, vary(12000), 5000, 2200, 0.0002, 420]) # click
		r.n.append([at, 0.018, hard * 0.45, vary(2400), 900, 500, 0.0004, 230]) # the floor under it
		r.m.append([at, 0.035, hard * 0.3, ping * randf_range(0.93, 1.07), 150])
		at += gap * randf_range(0.85, 1.15)
		gap *= 0.62
		hard *= randf_range(0.45, 0.7)
	return r

# The whole floor going up at once: a crack, a wall of sound, and then the city handing it back, further away each time.
static func cataclysm() -> Dictionary:
	var r := {rate = 22050, drive = 4.5, loud = 0.95,
		n = [[0, 0.05, 1.0, 8000, 2500, 400, 0.0006, 50], [0, 1.5, 1.5, 2200, 160, 50, 0.004, 3.2], [0.1, 4.6, 0.55, 600, 90, 35, 0.25, 0.75], [0.25, 2.6, 0.2, 4500, 900, 700, 0.12, 1.8]],
		t = [[0, 1.5, 1.6, 95, 26, 0.001, 2.6], [0, 0.4, 0.8, 260, 60, 0.001, 9]], echo = []}
	var at := 0.38
	var loud := 0.5
	for i in 7:
		r.echo.append([at, loud])
		at += randf_range(0.34, 0.62) + i * 0.05
		loud *= 0.66
	return r

# An explosion: slower and lower than a gun, so it's heard under one, then debris coming down.
static func bang(big: float) -> Dictionary:
	return {rate = 32000, drive = 4.0, loud = 0.95,
		n = [
			[0, 0.03, 0.7, 7000, 2500, 500, 0.0006, 80], # the crack
			[0, 0.3 + big * 0.5, 1.3, vary(2400), 240, 70, 0.003, 10 - big * 5], # the roar
			[0.03, 0.45 + big * 1.1, 0.6, vary(850), 150, 60, 0.03, 5.5 - big * 3], # rolling
			[0.06, 0.4 + big * 0.7, 0.22, 5000, 1400, 900, 0.03, 7 - big * 3]], # debris
		t = [[0, 0.35 + big * 0.4, 1.2, vary(115), 33, 0.001, 9 - big * 4], [0, 0.22, 0.55, vary(280), 85, 0.001, 15]],
		echo = [[vary(0.17), 0.2], [vary(0.36), 0.12]] if big > 0.5 else []}

# Metal closing on metal: a snap, the clunk behind it, and the spring. Dry, and a second tick just after.
static func latch(heavy: float) -> Dictionary:
	var second := randf_range(0.014, 0.03)
	return {rate = 44100, drive = 2.2 + heavy, loud = 0.95,
		n = [[0, 0.005, 1.0, 15000, 7000, 2500, 0.0001, 500], [0, 0.03 + heavy * 0.03, 0.9, vary(5200 - heavy * 1800), 1300, 500, 0.0003, 120 - heavy * 45],
			[second, 0.005, 0.6, 13000, 6000, 2200, 0.0001, 500], [second, 0.03, 0.45, vary(3600), 1100, 500, 0.0003, 130]],
		t = [[0, 0.05 + heavy * 0.03, 0.35 + heavy * 0.5, vary(420 - heavy * 170), 120, 0.0003, 70 - heavy * 25]],
		m = [[0, 0.09, 0.2, vary(1900 - heavy * 500), 55], [second, 0.06, 0.12, vary(3100), 80]]}

# An old cash register: the drawer, the bell, and a spill of coins.
static func till() -> Dictionary:
	var r := {rate = 32000, drive = 2.4, loud = 0.95,
		n = [[0, 0.006, 1.0, 12000, 6000, 1500, 0.0001, 400], [0, 0.07, 0.9, 3200, 700, 200, 0.0005, 55], [0.13, 0.006, 0.8, 13000, 7000, 2500, 0.0001, 400]],
		t = [[0, 0.09, 0.8, 210, 90, 0.0005, 35]],
		m = [[0.13, 1.3, 0.9, vary(2090), 3.6], [0.13, 1.1, 0.5, vary(3130), 4.6]]}
	var at := 0.24
	for i in 11:
		var hz := randf_range(3600, 6200)
		r.n.append([at, 0.004, randf_range(0.25, 0.6), 14000, 7000, 3000, 0.0001, 600])
		r.m.append([at, 0.14, randf_range(0.15, 0.4), hz, 26])
		at += randf_range(0.02, 0.085)
	return r

# A drum spinning: ticks that slow down.
static func ratchet() -> Dictionary:
	var r := {rate = 44100, drive = 1.8, loud = 0.8, n = [], m = []}
	var at := 0.0
	var gap := 0.017
	for i in 16:
		r.n.append([at, 0.008, randf_range(0.6, 1.0), vary(9000), 3500, 1600, 0.0001, 380])
		r.m.append([at, 0.02, 0.16, vary(2600), 160])
		at += gap
		gap *= 1.08
	return r

# A bullet into stone: one hard crack, a knock and a few dry crumbs. Over at once, because rubble that goes on sounds wet.
static func chip() -> Dictionary:
	var r := {rate = 44100, drive = 2.4, loud = 0.9,
		n = [[0, 0.006, 1.2, 15000, 7000, 2500, 0.0001, 500], [0, 0.022, 0.7, vary(4200), 1500, 700, 0.0003, 190]],
		t = [[0, 0.03, 0.6, vary(520), 240, 0.0002, 130]], m = [[0, 0.03, 0.12, vary(2600), 140]]}
	var at := 0.03
	for i in randi_range(2, 4):
		r.n.append([at, 0.005, randf_range(0.08, 0.2), vary(9000), 5000, 2500, 0.0001, 600])
		at += randf_range(0.02, 0.06)
	return r

# size: how heavy, 0-1. bones: how many cracks.
static func smack(s: Dictionary) -> Dictionary:
	var big: float = s.size
	var r := {rate = 32000, drive = 3.5 + big * 1.5, loud = 0.95,
		n = [
			[0, 0.012, 1.0, vary(12000), 4500, 1800, 0.0002, 280], # the slap
			[0, 0.08 + big * 0.08, 1.2, vary(3400 - big * 900), 450, 160, 0.0006, 50 - big * 22], # the smack
			[0.01, 0.12 + big * 0.12, 0.3, vary(1300), 280, 100, 0.004, 34 - big * 14]], # meat
		t = [[0, 0.14 + big * 0.16, 1.1, vary(200 - big * 50), 54, 0.0006, 26 - big * 12]]} # the thump
	var at := 0.004
	for i: int in s.bones:
		r.n.append([at, 0.014, randf_range(0.5, 1.1), vary(9500), 3200, 1300, 0.0002, 250])
		r.t.append([at, 0.03, randf_range(0.25, 0.5), vary(950), 420, 0.0003, 120])
		at += randf_range(0.008, 0.05)
	if s.has("blade"):
		r.n.append([0, 0.16, 0.5, 6000, 14000, 4500, 0.05, 16])
		r.m = [[0.01, 0.35, 0.1, vary(2900), 14]]
	return r

static func vary(x: float) -> float:
	return x * randf_range(0.86, 1.16)

# Makes everything on other threads. The first ones are what you hear first.
static func start() -> void:
	if started:
		return
	started = true
	setup_buses()
	WorkerThreadPool.add_task(func() -> void:
		make_bank()
		make_all.call_deferred())

static func make_all() -> void:
	var list := recipes()
	var first := ["gun_pistol", "step", "gore", "groan", "hit", "headshot", "head", "impact", "casing", "rip", "wave", "kill"]
	for n: String in first + list.keys().filter(func(n: String) -> bool: return n not in first):
		for one: Dictionary in (list[n] if list[n] is Array else [list[n]]):
			WorkerThreadPool.add_task(func() -> void: add.call_deferred(n, rebuild(one, n in ["wind", "rain"]) if one.has("shape") else make(one)))

static func pick(n: String) -> AudioStreamWAV:
	var fresh: Array = all[n].filter(func(w: AudioStreamWAV) -> bool: return w != last.get(n))
	last[n] = fresh.pick_random() if fresh else all[n][0]
	return last[n]

static func add(n: String, sound: AudioStreamWAV) -> void:
	all.get_or_add(n, []).append(sound)

# World gets some echo and can be muffled; the limiter keeps big fights from distorting.
static func setup_buses() -> void:
	AudioServer.add_bus()
	AudioServer.set_bus_name(1, "World")
	AudioServer.set_bus_volume_db(1, -9) # headroom: whatever goes over the limit pushes everything else down with it
	var room := AudioEffectReverb.new()
	room.room_size = 0.55
	room.damping = 0.65
	room.wet = 0.13
	room.predelay_msec = 45
	AudioServer.add_bus_effect(1, room)
	var ears := AudioEffectLowPassFilter.new()
	ears.cutoff_hz = 20000
	AudioServer.add_bus_effect(1, ears)
	var limit := AudioEffectHardLimiter.new()
	limit.ceiling_db = -0.5
	limit.release = 0.04 # let go quickly, or one bang muffles what follows
	AudioServer.add_bus_effect(0, limit)

# 0 is clear, 1 is nearly passed out.
static func muffle(amount: float) -> void:
	AudioServer.get_bus_effect(1, 1).cutoff_hz = 20000 * pow(0.045, amount)

static func make(r: Dictionary) -> AudioStreamWAV:
	return finish(layers(r), r.rate, r.loud)

static func layers(r: Dictionary) -> PackedFloat32Array:
	var rate: int = r.rate
	var length := 0.0
	for kind: String in ["n", "t", "m", "v"]:
		for l: Array in r.get(kind, []):
			length = maxf(length, l[0] + l[1])
	var dry := int(length * rate) + 1
	var out := PackedFloat32Array()
	var echoes: Array = r.get("echo", [])
	out.resize(dry + (int(echoes[-1][0] * rate) if echoes else 0) + 1)
	for l: Array in r.get("n", []): noise(out, rate, l)
	for l: Array in r.get("t", []): tone(out, rate, l)
	for l: Array in r.get("m", []): metal(out, rate, l)
	for l: Array in r.get("v", []): voice(out, rate, l)
	var most := 0.001
	for x in out:
		most = maxf(most, absf(x))
	var drive: float = r.drive / most
	for i in dry:
		out[i] = tanh(out[i] * drive)
	if r.has("punch"): # [seconds at full force, how much is left after, how fast it drops]
		var hold: float = r.punch[0]
		var rest: float = r.punch[1]
		var fall: float = r.punch[2]
		for i in dry:
			var t := float(i) / rate - hold
			if t > 0:
				out[i] *= rest + (1 - rest) * exp(-t * fall)
	if echoes:
		var clean := out.slice(0, dry)
		var cut := 2600.0
		for e: Array in echoes:
			var a := 1 - exp(-TAU * cut / rate)
			var from := int(e[0] * rate)
			var low := 0.0
			var vol: float = e[1]
			for i in dry:
				low += a * (clean[i] - low)
				out[from + i] += low * vol
			cut *= 0.55
	if r.has("dull"): # heard from far away
		var a := 1 - exp(-TAU * float(r.dull) / rate)
		var low := 0.0
		var lower := 0.0
		for i in out.size():
			low += a * (out[i] - low)
			lower += a * (low - lower)
			out[i] = lower
	return out

static func finish(out: PackedFloat32Array, rate: int, loud: float) -> AudioStreamWAV:
	var peak := 0.001
	for x in out:
		peak = maxf(peak, absf(x))
	var data := PackedByteArray()
	data.resize(out.size() * 2)
	var gain := loud * 32000 / peak
	var fade := mini(out.size() / 8, rate / 50)
	for i in out.size():
		data.encode_s16(i * 2, int(out[i] * gain * minf(1, float(out.size() - 1 - i) / fade)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

static func noise(out: PackedFloat32Array, rate: int, l: Array) -> void:
	var from := int(l[0] * rate)
	var count := int(l[1] * rate)
	var ease := count * EASE
	var vol: float = l[2]
	var attack: float = maxf(l[6] * rate, 1)
	var fall := exp(-float(l[7]) / rate) # float, or whole numbers divide to 0 and it never fades
	var env := vol
	var b := 1 - exp(-TAU * float(l[5]) / rate)
	var sweep := pow(float(l[4]) / l[3], 1.0 / count)
	var cut: float = l[3]
	var a := 0.0
	var one := 0.0
	var two := 0.0
	var under := 0.0
	for i in count:
		if i & 31 == 0:
			a = 1 - exp(-TAU * minf(cut, rate * 0.45) / rate)
			cut *= pow(sweep, 32)
			# Filtering makes it quieter; make up for that.
			vol = 2.2 / sqrt(maxf(a, 0.01))
		one += a * (randf() * 2 - 1 - one)
		two += a * (one - two)
		under += b * (two - under)
		env *= fall
		out[from + i] += (two - under) * env * vol * minf(1, i / attack) * minf(1, (count - i) / ease)

static func tone(out: PackedFloat32Array, rate: int, l: Array) -> void:
	var from := int(l[0] * rate)
	var count := int(l[1] * rate)
	var ease := count * EASE
	var env: float = l[2]
	var attack: float = maxf(l[5] * rate, 1)
	var fall := exp(-float(l[6]) / rate)
	var phase := 0.0
	var low: float = l[4]
	var over: float = l[3] - low
	var drop := exp(-7.0 / count) # most of the slide happens early
	for i in count:
		phase += TAU * (low + over) / rate
		over *= drop
		env *= fall
		out[from + i] += sin(phase) * env * minf(1, i / attack) * minf(1, (count - i) / ease)

static func metal(out: PackedFloat32Array, rate: int, l: Array) -> void:
	var from := int(l[0] * rate)
	var count := int(l[1] * rate)
	var ease := count * EASE
	for part: Array in [[1.0, 0.4, 1.0], [1.51, 0.3, 1.3], [2.33, 0.25, 1.7], [3.07, 0.15, 2.2]]:
		var step: float = TAU * l[3] * part[0] / rate
		if step > PI * 0.9:
			continue
		var env: float = l[2] * part[1]
		var fall := exp(-l[4] * part[2] / rate)
		var phase := randf() * TAU
		for i in count:
			phase += step
			env *= fall
			out[from + i] += sin(phase) * env * minf(1, (count - i) / ease)

# A buzzing throat through three resonances of a mouth. Shaky pitch and a rattle keep it from sounding like a synth.
static func voice(out: PackedFloat32Array, rate: int, l: Array) -> void:
	var from := int(l[0] * rate)
	var count := int(l[1] * rate)
	var vol: float = l[2]
	var breath: float = l[5]
	var phase := 0.0
	var wobble := 0.0
	var rattle := 0.0
	var rattle_rate := randf_range(17, 31) / rate
	var hz := 0.0
	var a1 := 0.0; var a2 := 0.0; var a3 := 0.0
	var r1 := 0.0; var r2 := 0.0; var r3 := 0.0
	var x1 := 0.0; var y1 := 0.0
	var x2 := 0.0; var y2 := 0.0
	var x3 := 0.0; var y3 := 0.0
	var air := 0.0
	for i in count:
		var t := float(i) / count
		if i & 63 == 0:
			wobble = wobble * 0.93 + randf_range(-0.03, 0.03)
			hz = lerpf(l[3], l[4], t) * (1 + wobble + 0.05 * sin(t * 9)) / rate
			var open: float = lerpf(l[6], l[7], sin(t * PI * 0.8))
			a1 = 2 * cos(TAU * lerpf(290, 720, open) / rate); r1 = exp(-PI * 90 / rate)
			a2 = 2 * cos(TAU * lerpf(780, 1180, open) / rate); r2 = exp(-PI * 130 / rate)
			a3 = 2 * cos(TAU * lerpf(2150, 2550, open) / rate); r3 = exp(-PI * 220 / rate)
		phase = fmod(phase + hz, 1)
		rattle = fmod(rattle + rattle_rate, 1)
		air = randf() * 2 - 1
		var buzz := phase * phase * 3 - 1 # sharper at one end, like vocal folds closing
		var source := lerpf(buzz, air, breath) * (0.55 + 0.45 * absf(rattle * 2 - 1))
		var o1 := source * 0.09 + a1 * r1 * x1 - r1 * r1 * y1
		y1 = x1; x1 = o1
		var o2 := source * 0.08 + a2 * r2 * x2 - r2 * r2 * y2
		y2 = x2; x2 = o2
		var o3 := source * 0.08 + a3 * r3 * x3 - r3 * r3 * y3
		y3 = x3; x3 = o3
		out[from + i] += (o1 + o2 * 0.7 + o3 * 0.3) * vol * minf(1, t * 7) * minf(1, (1 - t) * 3)

# --- Rebuilding real sounds. The same steps as in test/match_sounds.mjs ---

const RATE := 32000
const BANDS := 20
const LOW := 200.0
const HIGH := 13000.0
const ROW := BANDS + 3 # characters for each moment

static var bank: Array[PackedFloat32Array] = [] # endless noise for each pitch range

static func band_hz(b: int) -> float:
	return LOW * pow(HIGH / LOW, float(b) / (BANDS - 1))

static func make_bank() -> void:
	for b in BANDS:
		var x := PackedFloat32Array()
		x.resize(RATE + b * 977)
		for i in x.size():
			x[i] = randf() * 2 - 1
		bank.append(even(bandpass(x, band_hz(b), RATE)))

# Twice, for steeper sides.
static func bandpass(x: PackedFloat32Array, hz: float, rate: int) -> PackedFloat32Array:
	var w := TAU * hz / rate
	var a := sin(w) / 2 / 3.2
	var a1 := -2 * cos(w) / (1 + a)
	var a2 := (1 - a) / (1 + a)
	var b0 := a / (1 + a)
	var y := x.duplicate()
	for twice in 2:
		var x1 := 0.0; var x2 := 0.0; var y1 := 0.0; var y2 := 0.0
		for i in y.size():
			var now := y[i]
			var v := b0 * (now - x2) - a1 * y1 - a2 * y2
			x2 = x1; x1 = now
			y2 = y1; y1 = v
			y[i] = v
	return y

static func even(x: PackedFloat32Array) -> PackedFloat32Array:
	var sum := 1e-9
	for v in x:
		sum += v * v
	var gain := 1 / sqrt(sum / x.size())
	for i in x.size():
		x[i] *= gain
	return x

static func level(shape: String, at: int) -> float:
	var c := shape.unicode_at(at) - 48
	return pow(10, (c - 40) * 0.075) if c > 0 else 0.0

static func rebuild(r: Dictionary, loops := false) -> AudioStreamWAV:
	var shape: String = r.shape
	var moments := shape.length() / ROW
	var voiced := false
	for k in moments:
		voiced = voiced or shape.unicode_at(k * ROW + ROW - 1) > 48
	var rate := RATE / 2 if voiced else RATE
	# When each moment is, in samples. Never quite the same speed twice.
	var stretch := 1.0 if loops else randf_range(0.94, 1.07)
	var when := PackedInt32Array()
	var t := 0.0
	for k in moments:
		when.append(int(t * stretch * rate))
		t += 0.001 if t < 0.008 else 0.003 if t < 0.04 else 0.005 if voiced else 0.007 if t < 0.2 else 0.012 if t < 1 else 0.03 if t < 4 else 0.1
	var out := PackedFloat32Array()
	out.resize(when[-1])
	# The bass, and the buzz of a voice, which share their pitch.
	var buzz := PackedFloat32Array()
	if voiced:
		buzz.resize(out.size())
	var phase := 0.0
	var tune := randf_range(0.93, 1.08)
	for k in moments - 1:
		var from := k * ROW + BANDS
		var hz := tune / rate
		var hz_step := 0.0
		if voiced:
			hz_step = (30 * pow(2, (shape.unicode_at(from + ROW + 1) - 48) / 8.0) * hz - 30 * pow(2, (shape.unicode_at(from + 1) - 48) / 8.0) * hz) / (when[k + 1] - when[k])
			hz *= 30 * pow(2, (shape.unicode_at(from + 1) - 48) / 8.0)
		else: # following the measured pitch of a bang makes it go "boing"; bangs only slide down
			hz *= 48 + 80 * exp(-float(when[k]) / rate * 22)
		var strength := 0.0 if r.has("body") else 1.41 if voiced else 0.9
		var bass := level(shape, from) * strength
		var bass_step := (level(shape, from + ROW) * strength - bass) / (when[k + 1] - when[k])
		var voice := sqrt(level(shape, from + 2))
		for i in range(when[k], when[k + 1]):
			phase += hz
			hz += hz_step
			bass += bass_step
			out[i] = sin(phase * TAU) * bass
			if voiced:
				var turn := phase - floorf(phase)
				buzz[i] = lerpf((randf() * 2 - 1) * 1.7, 2.6 * (1 - turn / 0.06) if turn < 0.12 else -0.02, voice)
	var tilt := randf_range(-0.12, 0.12) # brighter or duller
	for b in BANDS:
		if band_hz(b) > rate * 0.45:
			break
		var x := even(bandpass(buzz, band_hz(b), rate)) if voiced else bank[b]
		var size := x.size()
		var j := 0 if voiced else randi() % size
		var gain := 1 + tilt * (b - BANDS / 2.0) / (BANDS / 2.0)
		for k in moments - 1:
			var g := level(shape, k * ROW + b) * gain
			var end := level(shape, (k + 1) * ROW + b) * gain
			var count := when[k + 1] - when[k]
			if g == 0 and end == 0:
				j = (j + count) % size
				continue
			var step := (end - g) / count
			for i in range(when[k], when[k + 1]):
				out[i] += x[j] * g
				g += step
				j += 1
				if j == size:
					j = 0
	if loops: # fade the end into the start
		var over := rate * 2
		var count := out.size() - over
		for i in over:
			var u := float(i) / over
			out[i] = out[i] * sqrt(u) + out[count + i] * sqrt(1 - u)
		out.resize(count)
	var most := 0.001
	for v in out:
		most = maxf(most, absf(v))
	var drive: float = r.drive / most
	for i in out.size():
		out[i] = tanh(out[i] * drive)
	if r.has("body"):
		var body := layers(r.body.merged({rate = rate}, true)) # both at one speed, or the body plays too slow or too fast
		for i in mini(out.size(), body.size()):
			body[i] += out[i] * (0.18 if r.body.has("gun") else 0.4)
		out = body
	var wav := finish(out, rate, r.loud)
	if loops:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = out.size()
	return wav
