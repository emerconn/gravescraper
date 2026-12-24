extends RefCounted
# Every sound is made here, from layers mixed together:
#   n: noise     [start, seconds, volume, low-pass Hz from, to, high-pass Hz, attack seconds, decay per second]
#   t: tone      [start, seconds, volume, Hz from, to, attack, decay]          a sine that slides, for thumps
#   m: metal     [start, seconds, volume, Hz, decay]                           a ring of clashing tones
#   v: voice     [start, seconds, volume, Hz from, to, breath 0-1, mouth from, to]   a throat; mouth 0 is closed, 1 is open
# "echo" adds [delay, volume] copies, each duller than the last: gunfire coming back off the buildings.
# "drive" is how hard it distorts, "rate" the quality (dull sounds need less), "loud" the final peak.

const Guns := preload("res://game/guns.gd")
const LEVELS := {step = -12.0, shuffle = -20.0, casing = -16.0, impact = -11.0, thud = -7.0, groan = -6.0, hit = -7.0, headshot = -5.0,
	snarl = -8.0, kill = -4.0, gore = -7.0, chunk = -7.0, plop = -15.0, rip = -6.0, head = -3.0, chest = -3.0, crack = -9.0, roar = -4.0, boom = -2.0, hurt = -6.0, gun_minigun = -6.0, gun_smg = -4.0, gun_rifle = -3.0, gun_nail_gun = -4.0, gun_freeze = -9.0, buy = -3.0, deny = -6.0, reload = -5.0, wind = -13.0, heart = -7.0, far = -12.0, wonder = -3.0, heal = -3.0, power = -2.0, swing = -7.0, orb = -5.0} # dB
const MOST := {groan = 4, shuffle = 4, impact = 3, casing = 4, thud = 4, gore = 6, chunk = 3, plop = 4, rip = 3, head = 4, chest = 3, hit = 3, snarl = 3, kill = 3, crack = 3} # at once

static var all := {} # name: its variants. Fills up in the background, because making them takes a while.
static var started := false
static var last := {} # name: the variant played most recently

# What each sound is made of. A list has variants, so repeats don't sound the same.
static func recipes() -> Dictionary:
	var r := {
		hit = many(3, func() -> Dictionary: return {rate = 22050, drive = 2.0, loud = 0.8, n = [[0, 0.03, 0.8, 5000, 900, 200, 0.001, 90], [0.008, 0.14, 0.9, vary(1300), 260, 60, 0.004, 30]], t = [[0, 0.1, 0.8, vary(170), 60, 0.001, 35]]}),
		headshot = many(3, func() -> Dictionary: return {rate = 32000, drive = 2.5, loud = 0.9, n = [[0, 0.02, 1.0, 12000, 5000, 1800, 0.0005, 180], [0.012, 0.03, 0.8, 7000, 2500, 900, 0.001, 110], [0.03, 0.22, 0.9, vary(1500), 300, 80, 0.006, 20]], t = [[0, 0.12, 0.8, vary(210), 55, 0.001, 28]]}),
		gore = many(10, squelch.bind(0.0)),
		chunk = many(6, squelch.bind(0.45)),
		plop = many(6, squelch.bind(0.0)),
		rip = many(6, rip),
		head = many(6, head),
		chest = many(5, chest),
		crack = many(2, func() -> Dictionary: return {rate = 32000, drive = 2.5, loud = 0.85, n = [[0, 0.012, 1.0, 13000, 6000, 1500, 0.0004, 260], [vary(0.03), 0.014, 0.9, 10000, 4000, 1200, 0.0004, 220], [vary(0.055), 0.02, 0.7, 8000, 2500, 800, 0.0005, 160], [0.05, 0.16, 0.5, 1200, 300, 80, 0.01, 22]], t = [[0, 0.07, 0.6, 260, 90, 0.001, 50]]}),
		kill = many(3, func() -> Dictionary: return {rate = 16000, drive = 1.8, loud = 0.75, v = [[0, vary(0.65), 1.0, vary(125), 52, 0.45, 0.8, 0.1]], n = [[0.1, 0.5, 0.25, 900, 250, 80, 0.05, 7]]}),
		groan = many(6, func() -> Dictionary: return {rate = 16000, drive = 1.7, loud = 0.8, v = [[0, vary(1.5), 1.0, vary(78), vary(62), randf_range(0.2, 0.5), randf_range(0.0, 0.4), randf_range(0.3, 0.9)]]}),
		snarl = many(3, func() -> Dictionary: return {rate = 16000, drive = 3.0, loud = 0.9, v = [[0, vary(0.5), 1.0, vary(105), vary(165), 0.5, 0.4, 1.0]]}),
		roar = {rate = 16000, drive = 3.5, loud = 0.95, v = [[0, 2.2, 1.0, 58, 34, 0.45, 0.3, 0.9], [0.04, 2.1, 0.7, 87, 49, 0.6, 0.6, 0.4]], n = [[0, 2.2, 0.25, 500, 120, 30, 0.2, 1.5]], echo = [[0.23, 0.3], [0.47, 0.16]]},
		orb = {rate = 22050, drive = 2.0, loud = 0.7, v = [[0, 0.3, 0.8, 150, 70, 0.8, 0.9, 0.2]], n = [[0.05, 0.25, 0.9, 2600, 500, 300, 0.02, 16]]},
		hurt = many(3, func() -> Dictionary: return {rate = 16000, drive = 2.0, loud = 0.9, v = [[0.02, 0.3, 0.7, vary(165), 105, 0.35, 0.7, 0.4]], n = [[0, 0.12, 0.7, 1500, 300, 50, 0.002, 28]], t = [[0, 0.2, 1.0, 110, 42, 0.002, 16]]}),
		die = {rate = 16000, drive = 1.8, loud = 0.95, v = [[0.05, 1.3, 0.6, 150, 60, 0.6, 0.8, 0.1]], t = [[0, 2.4, 1.0, 70, 26, 0.004, 1.6], [0.5, 0.4, 0.7, 60, 36, 0.004, 9]], n = [[0, 1.8, 0.35, 700, 90, 30, 0.01, 2]]},
		heal = {rate = 32000, drive = 1.6, loud = 0.8, # a sharp breath in, then warmth
			n = [[0, 0.32, 0.8, 1200, 5200, 700, 0.2, 3]],
			t = [[0.16, 1.0, 0.7, 330, 392, 0.03, 4], [0.24, 1.0, 0.6, 494, 587, 0.03, 4], [0.32, 1.1, 0.5, 659, 784, 0.03, 3.5]],
			m = [[0.32, 0.9, 0.12, 1568, 5]]},
		power = {rate = 32000, drive = 2.2, loud = 0.95, # rushes in, then hits
			n = [[0, 0.34, 0.9, 500, 7000, 300, 0.3, 1], [0.34, 0.5, 0.9, 6000, 400, 150, 0.001, 9]],
			t = [[0.34, 0.5, 0.8, 210, 62, 0.001, 9]],
			v = [[0.34, 1.5, 0.7, 220, 220, 0.2, 0.7, 1.0], [0.34, 1.5, 0.6, 330, 330, 0.2, 0.6, 1.0]],
			m = [[0.34, 1.5, 0.5, 659, 2.6], [0.34, 1.3, 0.35, 988, 3.2]]},
		step = many(5, func() -> Dictionary: return {rate = 22050, drive = 1.2, loud = 0.8, n = [[0, 0.05, 0.9, vary(1700), 350, 90, 0.002, 60], [vary(0.05), 0.08, 0.5, vary(3800), 1500, 700, 0.012, 45]], t = [[0, 0.07, 0.7, vary(105), 58, 0.002, 45]]}),
		shuffle = many(4, func() -> Dictionary: return {rate = 16000, drive = 1.2, loud = 0.8, n = [[0, vary(0.28), 0.8, vary(2300), 900, 350, 0.09, 9], [vary(0.2), 0.08, 0.8, 900, 250, 60, 0.003, 40]]}),
		thud = many(3, func() -> Dictionary: return {rate = 16000, drive = 1.8, loud = 0.9, n = [[0, 0.16, 0.9, vary(900), 160, 40, 0.003, 24], [vary(0.09), 0.1, 0.4, 1500, 300, 100, 0.004, 35]], t = [[0, 0.22, 1.0, vary(95), 36, 0.002, 17]]}),
		casing = many(8, casing),
		impact = many(4, func() -> Dictionary: return {rate = 32000, drive = 1.8, loud = 0.8, n = [[0, 0.025, 1.0, 11000, 3500, 700, 0.0005, 130], [0.01, 0.22, 0.5, vary(3200), 700, 300, 0.006, 20]], t = [[0, 0.05, 0.5, vary(300), 110, 0.001, 60]]}),
		reload = {rate = 32000, drive = 1.6, loud = 0.8, n = [[0, 0.02, 0.8, 7000, 2500, 500, 0.001, 150], [0.05, 0.16, 0.2, 4200, 2200, 900, 0.04, 14], [0.42, 0.05, 1.0, 3800, 700, 150, 0.001, 75], [0.66, 0.1, 0.45, 5200, 3000, 1000, 0.03, 20], [0.76, 0.04, 1.0, 8000, 2000, 300, 0.0006, 95]], m = [[0, 0.07, 0.25, 2100, 60], [0.42, 0.09, 0.3, 1300, 45], [0.76, 0.12, 0.4, 1750, 38]], t = [[0.42, 0.07, 0.7, 170, 80, 0.001, 45], [0.76, 0.06, 0.6, 210, 100, 0.001, 50]]},
		buy = {rate = 32000, drive = 1.5, loud = 0.8, n = [[0, 0.03, 0.8, 6000, 1500, 300, 0.001, 100], [0.13, 0.05, 1.0, 4200, 800, 120, 0.001, 65]], m = [[0, 0.12, 0.3, 1500, 32], [0.13, 0.35, 0.45, 920, 13]], t = [[0.13, 0.14, 0.8, 130, 62, 0.001, 24]]},
		deny = {rate = 22050, drive = 1.5, loud = 0.7, n = [[0, 0.03, 0.8, 3500, 900, 200, 0.001, 90], [0.1, 0.035, 0.9, 2600, 700, 150, 0.001, 85]], m = [[0.1, 0.08, 0.2, 700, 45]]},
		wonder = {rate = 32000, drive = 1.8, loud = 0.85, v = [[0, 1.9, 0.6, 220, 220, 0.25, 0.5, 0.9], [0.02, 1.9, 0.6, 262, 261, 0.25, 0.5, 0.8], [0.05, 1.9, 0.6, 330, 329, 0.25, 0.6, 0.8]], t = [[0, 1.9, 0.3, 110, 110, 0.05, 1.8]], m = [[0, 1.8, 0.45, 784, 2.4], [0.18, 1.6, 0.3, 1175, 2.8]]},
		wave = {rate = 16000, drive = 2.0, loud = 0.95, t = [[0, 1.6, 1.0, 88, 34, 0.003, 3.2], [0.42, 1.8, 0.9, 80, 31, 0.003, 2.8]], n = [[0, 0.5, 0.5, 1200, 140, 40, 0.003, 9], [0.42, 1.6, 0.4, 900, 100, 40, 0.003, 3]], v = [[0.42, 2.0, 0.35, 41, 39, 0.3, 0.1, 0.5]], echo = [[0.26, 0.25]]},
		rumble = {rate = 11025, drive = 2.0, loud = 0.85, n = [[0, 2.0, 1.0, 260, 120, 25, 0.25, 1.1], [0.2, 1.6, 0.35, 1400, 500, 200, 0.3, 1.8]], t = [[0, 1.9, 0.6, 38, 52, 0.3, 1]]},
		boom = many(2, func() -> Dictionary: return {rate = 22050, drive = 3.5, loud = 1.0, n = [[0, 0.03, 1.0, 9000, 3000, 300, 0.0005, 90], [0, 1.5, 1.0, vary(2600), 110, 30, 0.004, 4.5]], t = [[0, 0.8, 1.0, vary(105), 26, 0.002, 5.5]], echo = [[0.17, 0.28], [0.36, 0.17], [0.61, 0.09]]}),
		freeze = {rate = 32000, drive = 1.3, loud = 0.7, n = [[0, 0.7, 0.5, 3000, 9000, 2200, 0.15, 5], [0.12, 0.02, 0.8, 12000, 7000, 2500, 0.0005, 200], [0.21, 0.02, 0.9, 12000, 6000, 2000, 0.0005, 180], [0.33, 0.03, 1.0, 11000, 5000, 1800, 0.0005, 140]], m = [[0.2, 0.4, 0.2, 3300, 12]]},
		shatter = {rate = 32000, drive = 1.6, loud = 0.85, n = [[0, 0.05, 1.0, 13000, 5000, 1500, 0.0005, 70], [0.03, 0.5, 0.35, 9000, 4000, 2500, 0.01, 9]], m = [[0, 0.3, 0.5, 2900, 14], [0.05, 0.3, 0.45, 3700, 16], [0.11, 0.25, 0.35, 4900, 18], [0.19, 0.25, 0.25, 4100, 20], [0.28, 0.2, 0.2, 5300, 24]]},
		swing = many(2, func() -> Dictionary: return {rate = 22050, drive = 1.2, loud = 0.7, n = [[0, 0.3, 1.0, vary(700), 2600, 250, 0.11, 13]]}),
		heart = {rate = 11025, drive = 4.0, loud = 0.95, t = [[0, 0.16, 1.0, 95, 48, 0.008, 20], [0.24, 0.2, 0.75, 82, 42, 0.008, 18]], n = [[0, 0.07, 0.7, 700, 200, 120, 0.004, 40], [0.24, 0.07, 0.5, 600, 180, 120, 0.004, 40]]},
		far = [ # somewhere out in the city
			{rate = 11025, drive = 1.2, loud = 0.6, v = [[0, 2.6, 1.0, 190, 120, 0.4, 0.3, 0.6]], dull = 700, echo = [[0.35, 0.5], [0.8, 0.3], [1.3, 0.16]]},
			{rate = 11025, drive = 1.6, loud = 0.7, n = [[0, 4.0, 1.0, 240, 70, 25, 0.5, 0.9], [0.7, 2.5, 0.7, 420, 80, 25, 0.1, 1.5]]},
			{rate = 11025, drive = 1.4, loud = 0.6, v = [[0, 1.6, 1.0, 95, 70, 0.4, 0.2, 0.7], [0.9, 1.7, 0.7, 120, 74, 0.5, 0.5, 0.3]], dull = 600, echo = [[0.4, 0.5], [0.9, 0.3]]},
			{rate = 11025, drive = 1.2, loud = 0.6, m = [[0, 2.8, 1.0, 130, 1.3], [0.05, 2.4, 0.5, 212, 1.6]], dull = 900, echo = [[0.5, 0.4], [1.1, 0.2]]},
		],
	}
	for id: String in Guns.ALL:
		var s: Dictionary = Guns.ALL[id].sound
		r["gun_" + id] = many(3, gunshot.bind(s)) if s.has("size") else s
	return r

static func many(count: int, make_one: Callable) -> Array:
	return range(count).map(func(_i: int) -> Dictionary: return make_one.call())

# Flesh being hit: a slap, then random squelches and bubbles. big: 0 for a bullet, 1 for something bursting.
static func squelch(big: float) -> Dictionary:
	var long := lerpf(0.2, 0.5, big)
	var n := [[0, 0.03, 1.0, vary(6500), 1500, 350, 0.0008, 95], [0.005, long, 0.55 + big * 0.3, vary(1500), 350, 160, 0.01, lerpf(17, 8, big)]]
	var t := [[0, 0.1 + big * 0.12, 0.6 + big * 0.3, vary(200), 62, 0.001, 30 - big * 12]]
	for i in randi_range(3, 5) + int(big * 5): # wet bits
		var top := randf_range(900, 3400)
		n.append([randf_range(0.015, long), randf_range(0.03, 0.09), randf_range(0.4, 1.0), top, top * randf_range(0.3, 1.6), 400, randf_range(0.004, 0.02), randf_range(28, 60)])
	for i in randi_range(2, 4) + int(big * 4): # bubbles, which rise in pitch
		var hz := randf_range(260, 800)
		t.append([randf_range(0.02, long), randf_range(0.02, 0.05), randf_range(0.2, 0.45), hz, hz * randf_range(1.5, 2.6), 0.004, 45])
	for i in int(big * 7): # drops landing
		n.append([randf_range(0.35, 0.85), 0.02, randf_range(0.12, 0.3), randf_range(2500, 6000), 1500, 700, 0.001, 150])
	return {rate = 32000, drive = 2.2 + big, loud = 0.9, n = n, t = t}

# Bones breaking: this many sharp snaps within a time.
static func snaps(count: int, within: float) -> Array:
	return range(count).map(func(i: int) -> Array: return [0.0 if i == 0 else randf_range(0.01, within), randf_range(0.012, 0.03), randf_range(0.7, 1.3), vary(11000), 3500, randf_range(900, 1700), 0.0004, randf_range(140, 230)])

# The skull cracks, it pops, and the bits come down.
static func head() -> Dictionary:
	var r := squelch(0.75)
	r.n += snaps(3, 0.05)
	r.t.append([0.012, 0.09, 1.3, vary(430), 95, 0.001, 34]) # hollow
	r.drive = 3.4
	r.loud = 1.0
	return r

# Flesh tears faster and faster until the bone gives.
static func rip() -> Dictionary:
	var r := squelch(0.4)
	var gives := randf_range(0.12, 0.2)
	for l: Array in r.n + r.t:
		l[0] += gives
	var at := 0.0
	var gap := 0.024
	while at < gives:
		r.n.append([at, 0.018, 0.4 + at * 3, vary(3600), 1400, 600, 0.002, 130])
		at += gap * randf_range(0.6, 1.3)
		gap *= 0.9
	for l: Array in snaps(2, 0.03):
		l[0] += gives
		r.n.append(l)
	r.drive = 3.0
	return r

# A deep burst, ribs going, and a lot of wet.
static func chest() -> Dictionary:
	var r := squelch(1.0)
	r.n += snaps(6, 0.16)
	r.n.append([0, 0.4, 1.4, vary(2800), 250, 90, 0.002, 11])
	r.t.append([0, 0.35, 1.3, vary(150), 45, 0.001, 11])
	r.drive = 4.0
	r.loud = 1.0
	return r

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

static func vary(x: float) -> float:
	return x * randf_range(0.86, 1.16)

# size: how big the bang is, 0-1. snap: how sharp. tail: seconds it rolls on for.
static func gunshot(s: Dictionary) -> Dictionary:
	var big: float = s.size
	var tail: float = s.tail
	return {rate = 32000, drive = 3 + big * 2.5, loud = 0.75 + big * 0.25,
		n = [
			[0, 0.02, s.snap, 14000, 6000, 1400, 0.0003, 230], # the crack
			[0, 0.14 + big * 0.24, 1.3, vary(8500 - big * 2500), 600, 130, 0.0008, 30 - big * 18], # the blast
			[0.015, tail, 0.16 + big * 0.14, vary(1500), 170, 50, 0.02, 4.2 / tail], # rolling away
			[0.05, 0.03, 0.14, 7000, 3000, 1500, 0.001, 110]], # the action
		t = [[0, 0.16 + big * 0.25, 0.75, vary(190 - big * 70), 45, 0.0008, 26 - big * 15]], # the punch in the chest
		m = [[0.045, 0.08, 0.05, vary(2300), 55]],
		echo = [[vary(0.13), 0.1 + big * 0.14], [vary(0.27), 0.05 + big * 0.1], [vary(0.46), big * 0.08]] if tail > 0.4 else []}

# Makes everything on other threads. The first ones are what you hear first.
static func start() -> void:
	if started:
		return
	started = true
	setup_buses()
	var list := recipes()
	var first := ["gun_pistol", "step", "hit", "headshot", "groan", "wave", "impact", "casing", "reload", "gore", "head", "rip", "chest", "crack", "kill"]
	var names := first + list.keys().filter(func(n: String) -> bool: return n not in first)
	for n: String in names:
		for one: Dictionary in (list[n] if list[n] is Array else [list[n]]):
			WorkerThreadPool.add_task(func() -> void: add.call_deferred(n, make(one)))
	WorkerThreadPool.add_task(func() -> void: add.call_deferred("wind", wind()))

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
	AudioServer.set_bus_volume_db(1, -5) # headroom, so a gory fight isn't squashed flat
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
	limit.ceiling_db = -1
	AudioServer.add_bus_effect(0, limit)

# 0 is clear, 1 is nearly passed out.
static func muffle(amount: float) -> void:
	AudioServer.get_bus_effect(1, 1).cutoff_hz = 20000 * pow(0.045, amount)

static func make(r: Dictionary) -> AudioStreamWAV:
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
	return finish(out, rate, r.loud)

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
	var vol: float = l[2]
	var attack: float = maxf(l[6] * rate, 1)
	var fall := exp(-l[7] / rate)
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
		out[from + i] += (two - under) * env * vol * minf(1, i / attack)

static func tone(out: PackedFloat32Array, rate: int, l: Array) -> void:
	var from := int(l[0] * rate)
	var count := int(l[1] * rate)
	var env: float = l[2]
	var attack: float = maxf(l[5] * rate, 1)
	var fall := exp(-l[6] / rate)
	var phase := 0.0
	var low: float = l[4]
	var over: float = l[3] - low
	var drop := exp(-7.0 / count) # most of the slide happens early
	for i in count:
		phase += TAU * (low + over) / rate
		over *= drop
		env *= fall
		out[from + i] += sin(phase) * env * minf(1, i / attack)

static func metal(out: PackedFloat32Array, rate: int, l: Array) -> void:
	var from := int(l[0] * rate)
	var count := int(l[1] * rate)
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
			out[from + i] += sin(phase) * env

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

# Gusts over the rooftop with a low hum of dread, looping without a seam.
static func wind() -> AudioStreamWAV:
	const HZ := 11025
	var count := 14 * HZ
	var over := 2 * HZ
	var raw := PackedFloat32Array()
	raw.resize(count + over)
	var one := 0.0
	var two := 0.0
	var a := 0.0
	var gust := 0.0
	var hum := 0.0
	for i in raw.size():
		if i & 63 == 0:
			var t := float(i) / HZ
			gust = 0.5 + 0.28 * sin(t * 0.7) + 0.2 * sin(t * 1.63 + 1) + 0.1 * sin(t * 3.1 + 2)
			a = 1 - exp(-TAU * (170 + 420 * gust) / HZ)
			hum = 0.8 + 0.2 * sin(t * 0.9)
		one += a * (randf() * 2 - 1 - one)
		two += a * (one - two)
		raw[i] = two * (0.5 + gust) + (sin(i * TAU * 41.0 / HZ) + 0.7 * sin(i * TAU * 43.4 / HZ) + 0.4 * sin(i * TAU * 61.7 / HZ)) * 0.05 * hum
	for i in over:
		var t := float(i) / over
		raw[i] = raw[i] * sqrt(t) + raw[count + i] * sqrt(1 - t)
	raw.resize(count)
	var wav := finish(raw, HZ, 0.8)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count
	return wav
