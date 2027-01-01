extends RefCounted
# Performances for Sfx. Each take uses the shape of a recording for the surface,
# with the gesture, weight and moving resonances underneath the shape made here.
const Shapes := preload("res://game/shapes.gd")
const CALLS := {runner = "chase", host = "infested", spitter = "choke", brute = "bellow",
	summoner = "beckon", necromancer = "mourn", floater = "distend", gargoyle = "grate",
	boss = "bellow", hurler = "heave"}

const STRIKE := {runner = "pounce", spitter = "spasm", host = "twins", summoner = "hex", necromancer = "curse_bite",
	brute = "heavy_swing", boss = "shoulder_charge", hurler = "whip_rage", floater = "belch", gargoyle = "grit"}
static var calls := CALLS.values() + STRIKE.values() + ["crawls", "wrath", "brood_turn", "choke_back", "belly_hand", "retch", "dig_out"]

static func take(source: String, body: Dictionary, detail := 0.75, index := 0) -> Dictionary:
	var shapes: Array = Shapes.ALL[source]
	return {share = true, shape = shapes[index % shapes.size()], drive = 1.65, detail = detail, loud = 0.94,
		voicing = 0.43, body = body.merged({drive = 1.85, broken = true})}

# The walker sometimes tries to draw breath through a collapsed throat, sometimes
# almost speaks. The runner screams on sight, then barks twice on the way in.
static func throat(name: String, r: Dictionary, i: int) -> void:
	r.voicing = 0.49
	r.detail = 1.65
	var pitch := randf_range(0.88, 1.15)
	match name:
		"groan":
			match i % 3:
				0:
					r.body = {drive = 1.55, v = [[0, 0.66, 0.65, 54, pitch * 137, 0.62, 0.09, 0.65],
						[0.48, 0.37, 0.37, 144, 52, 0.81, 0.57, 0.02]],
						n = [[0, 0.6, 0.57, 810, 4670, 380, 0.46, 0.65]]}
				1:
					r.body = {drive = 1.77, v = [[0.08, 0.39, 0.64, pitch * 104, 71, 0.39, 0.06, 0.64],
						[0.52, 0.68, 0.53, 84, pitch * 46, 0.72, 0.66, 0.04]],
						m = [[0.52, 0.55, 0.13, 343, 6]]}
				_:
					r.body = {drive = 1.6, v = [[0.06, 0.85, 0.58, pitch * 95, 53, 0.55, 0.47, 0.08],
						[0.17, 0.63, 0.26, 137, pitch * 161, 0.58, 0.01, 0.51]],
						n = [[0.71, 0.27, 0.39, 2900, 740, 650, 0.036, 9]]}
		"snarl", "lunge":
			var warning := name == "lunge"
			var bite := 0.12 if warning else 0.053
			r.body = {drive = 2.2,
				n = [[0, bite, 0.76, 6800, 1200, 740, 0.004, 24],
					[bite, 0.27, 0.68, 4600, 890, 490, 0.005, 9]],
				v = [[0, bite + 0.16, 0.48, 69, 171, 0.7, 0.03, 0.64],
					[bite, 0.43, 0.93, pitch * 163, 46, 0.42, 0.91, 0.14]],
				m = [[bite, 0.093, 0.29, 1330, 42]]}
		"scream":
			r.body = {drive = 2.1, v = [[0, 0.38, 0.81, 74, pitch * 224, 0.47, 0.11, 0.99],
				[0.22, 0.51, 0.57, 119, 53, 0.43, 0.87, 0.09],
				[0.36, 0.31, 0.4, 284, 192, 0.67, 0.74, 0.21]],
				n = [[0.048, 0.46, 0.7, 1400, 4900, 530, 0.14, 3.7]]}
		"rasp":
			r.body = {drive = 1.48, v = [[0.02, 0.57, 0.78, 61, 103, 0.87, 0.09, 0.46]],
				n = [[0, 0.46, 0.85, 1350, 5400, 640, 0.33, 1.3], [0.46, 0.084, 0.37, 3590, 730, 460, 0.004, 32]]}
		"roar":
			# The ram draws in air for the 0.7 s the ram stands still. The charge
			# tears the second voice loose like a girder coming out of concrete.
			r.body = {drive = 2.25, v = [[0, 0.66, 0.71, 47, 111, 0.49, 0.1, 0.73],
				[0.59, 1.22, 1.0, 115, 38, 0.43, 1.0, 0.28], [0.68, 0.82, 0.64, 73, 131, 0.46, 0.6, 0.23]],
				t = [[0.65, 0.71, 1.3, 117, 34, 0.006, 6]],
				n = [[0.01, 0.62, 0.94, 420, 3900, 180, 0.54, 0.6], [0.65, 0.82, 0.93, 2410, 350, 120, 0.001, 5]],
				m = [[0.65, 0.74, 0.43, 219, 4]]}

	r.body.broken = true
	if name == "scream":
		r.detail = 2.1
		r.body.n.append([0.15, 0.51, 0.43, 2800, 7000, 1700, 0.15, 2.8])

static func voices(r: Dictionary) -> void:
	r.chase = take("snarl", {v = [[0, 0.21, 0.8, 172, 82, 0.57, 0.73, 0.04],
		[0.29, 0.32, 0.85, 119, 191, 0.69, 0.07, 0.75]]})
	r.infested = take("squirm", {v = [[0, 0.67, 0.8, 106, 49, 0.54, 0.09, 0.38],
		[0.25, 0.31, 0.46, 343, 272, 0.34, 0.61, 0.3]]})
	r.choke = take("gurgle", {v = [[0, 0.39, 0.6, 71, 144, 0.52, 0.17, 0.57],
		[0.44, 0.18, 0.74, 145, 65, 0.72, 0.74, 0.21]]}, 1.32)
	r.bellow = take("rasp", {v = [[0, 0.97, 1.0, 97, 47, 0.39, 0.09, 0.8],
		[0.15, 0.67, 0.62, 65, 99, 0.52, 0.46, 0.1]], m = [[0.12, 0.69, 0.41, 167, 4]]})
	r.beckon = take("chant", {v = [[0, 0.61, 0.65, 86, 159, 0.41, 0.06, 0.43]],
		m = [[0.27, 0.51, 0.21, 835, 7]]})
	r.mourn = take("invoke", {v = [[0, 0.85, 0.74, 118, 58, 0.52, 0.4, 0.02],
		[0.21, 0.57, 0.55, 164, 88, 0.64, 0.1, 0.34]]})
	r.distend = take("gurgle", {v = [[0, 0.66, 0.9, 69, 162, 0.81, 0.37, 0.03]],
		t = [[0.05, 0.53, 0.15, 88, 142, 0.29, 1.6]]})
	r.grate = take("splinter", {n = [[0, 0.51, 1.14, 5790, 630, 340, 0.09, 5]],
		v = [[0.11, 0.48, 0.59, 141, 58, 0.71, 0.21, 0.83]]})
	r.defiance = take("lunge", {v = [[0, 0.85, 0.96, 52, 113, 0.34, 0.04, 0.97],
		[0.41, 0.82, 0.85, 116, 46, 0.57, 0.9, 0.1]],
		m = [[0.36, 0.6, 0.33, 247, 6]], t = [[0.34, 0.43, 0.9, 129, 39, 0.01, 8]]})
	r.heave = take("effort", {v = [[0, 0.53, 0.94, 53, 129, 0.47, 0.08, 0.51],
		[0.48, 0.36, 0.88, 108, 45, 0.57, 0.87, 0.05]],
		n = [[0.45, 0.31, 0.61, 2700, 740, 460, 0.026, 11]]})

# Noise and resonances for objects that have no recording.
# A blow gets a short, hard edge and a deeper knock. A scrape rises to a crest.
static func blow(at: float, length: float, gain: float, edge: float, weight: float) -> Dictionary:
	return {n = [[at, length, gain, edge, edge * 0.21, edge * 0.085, 0.0004, 4.3 / length]],
		t = [[at + 0.001, length, gain * 0.88, weight * 3.3, weight, 0.0006, 3.6 / length]]}

static func sweep(at: float, length: float, gain: float, start: float, end: float, peak := 0.32) -> Dictionary:
	return {n = [[at, length, gain, start, end, minf(start, end) * 0.47, peak * length, 1.3 / length]]}

static func ring(at: float, length: float, gain: float, hz: float) -> Dictionary:
	return {m = [[at, length, gain, hz, 4.3 / length]]}

# Teeth of a ratchet, sparks, or a shower of small objects. Spread 0 keeps
# time like a motor. Spread 1 leaves room for clumps and gaps.
static func ticks(at: float, length: float, gain: float, hz: float, count: int, spread := 0.55) -> Dictionary:
	var d := {n = [], m = []}
	var gap := length / count
	for i in count:
		var t := at + gap * (i + randf() * spread)
		var f := hz * randf_range(0.83, 1.17)
		var amp := gain * randf_range(0.57, 1.0)
		d.n.append([t, 0.022, amp, f * 3, f, f * 0.55, 0.00015, 185])
		d.m.append([t, 0.042, amp * 0.7, f, 97])
	return d

static func mix(parts: Array) -> Dictionary:
	var body := {}
	for part: Dictionary in parts:
		for key: String in part:
			if not body.has(key):
				body[key] = []
			body[key].append_array(part[key])
	return body

# The sheet cracks in a few milliseconds. Each chip keeps the same two pitches
# across successively shorter bounces. A fall cuts to black before the chips land.
static func broken_window(boots := false) -> Dictionary:
	var d := blow(0, 0.057, 1.3, 12500, 265)
	if boots:
		d = mix([d, blow(0, 0.16, 1.6, 3170, 72)])
	var land := [0.17, 0.31, 0.43, 0.54, 0.73, 1.03]
	for i in (34 if boots else 94):
		var flying := i < 34
		var u := randf()
		var at := 0.004 + u * u * 0.195 if flying else float(land[i % land.size()]) + u * 0.115
		var hz := randf_range(1470, 5950)
		var upper := hz * randf_range(1.42, 2.08)
		var weight := randf_range(0.19, 0.54) * (1.0 if flying else 1.02 - at * 0.61)
		var life := randf_range(0.03, 0.115)
		var hop := randf_range(0.033, 0.135)
		for hit in (1 if flying else 3):
			d.n.append([at, 0.013, weight * 2.15, 13400, 5900, 2450, 0.0001, 325])
			d.t.append([at, life, weight, hz, hz, 0.0001, 4.2 / life])
			d.t.append([at, life * 0.65, weight * 0.71, upper, upper, 0.0001, 6.5 / life])
			at += hop
			hop *= 0.54
			weight *= 0.51
	return take("shatter", d, 0.66, 1)

# A falling resonance in the suppressor turns the measured burst into a short
# rush of gas. Open on the muzzle pop, close before the bolt comes forward.
static func baffles(gas: PackedFloat32Array, rate: int) -> void:
	var pitch := randf_range(0.96, 1.04)
	var damping := exp(-585.0 / rate)
	var high := 3580.0 - 490.0
	var drop := exp(-154.0 / rate)
	var back := 0.0
	var last := 0.0
	var peak := 0.001
	for i in gas.size():
		var angle := TAU * pitch * (490.0 + high) / rate
		var pressure := gas[i] * sin(angle) + 2.0 * damping * cos(angle) * last - damping * damping * back
		back = last
		last = pressure
		high *= drop
		var seconds := float(i) / rate
		gas[i] = pressure * smoothstep(0.0, 0.0013, seconds) * (1.0 - smoothstep(0.011, 0.029, seconds))
		peak = maxf(peak, absf(gas[i]))
	for i in gas.size():
		gas[i] /= peak

# The bolt hits the rear stop as the pressure runs out, then shuts nine ms later.
static func pillow(shape: String) -> Dictionary:
	var bolt := randf_range(0.028, 0.032)
	var can := randf_range(0.95, 1.05)
	return {shape = shape, fine = true, drive = 1.1, loud = 0.94, baffles = true, detail = 0.73,
		body = {drive = 2.47,
			t = [[0.0001, 0.025, 0.92, 582 * can, 172, 0.00016, 174],
				[0.001, 0.04, 1.08, 234 * can, 88, 0.0007, 105],
				[0.0015, 0.048, 0.98, 2740 * can, 420, 0.002, 76],
				[0.0035, 0.044, 0.77, 1930 * can, 300, 0.0021, 83],
				[bolt, 0.017, 0.75, 816, 258, 0.0001, 305]],
			n = [[0, 0.009, 0.67, 7450, 1260, 930, 0.00006, 595],
				[0.001, 0.025, 0.68, 4440, 830, 985, 0.00042, 282],
				[0.004, 0.027, 0.89, 1770, 480, 642, 0.0014, 131],
				[bolt, 0.006, 1.16, 8510, 2500, 1210, 0.00007, 724],
				[bolt + 0.009, 0.006, 0.69, 5140, 1480, 879, 0.0002, 624]],
			m = [[bolt, 0.015, 1.02, 1551, 298], [bolt + 0.009, 0.011, 0.83, 872, 364]]}}

static func guns(r: Dictionary) -> void:
	r.gun_bow = take("swing", mix([sweep(0, 0.24, 1.2, 7600, 820, 0.08), blow(0, 0.07, 0.93, 4100, 135),
		{t = [[0.006, 0.23, 0.54, 375, 148, 0.001, 19], [0.009, 0.19, 0.39, 650, 298, 0.001, 24]]}]))
	r.gun_crossbow = take("rack", mix([blow(0, 0.13, 1.3, 2100, 77), ticks(0.008, 0.044, 1.0, 1930, 3),
		sweep(0.017, 0.21, 1.05, 6100, 850, 0.09), ring(0.025, 0.24, 0.55, 524)]))
	r.gun_snow = take("gun_freeze", mix([sweep(0, 0.28, 1.3, 5100, 710, 0.14),
		blow(0, 0.13, 0.74, 1300, 98), ticks(0.02, 0.17, 0.38, 3580, 11, 1.0)]))
	r.gun_switch = take("gun_pistol", mix([blow(0, 0.054, 1.3, 2730, 96), blow(0.03, 0.026, 0.54, 6800, 310),
		ring(0.034, 0.047, 0.38, 1330)]), 1.42)
	r.gun_slug = take("gun_sawed_off", mix([blow(0, 0.16, 1.65, 1620, 52), blow(0, 0.017, 1.0, 9800, 248),
		sweep(0.04, 0.34, 0.45, 1710, 340), ring(0.013, 0.12, 0.27, 730)]), 1.35)
	r.gun_slug.body.echo = [[0.14, 0.27], [0.35, 0.14]]
	r.gun_choke = take("gun_sawed_off", mix([blow(0, 0.078, 1.5, 3580, 92),
		blow(0.009, 0.14, 0.89, 940, 67), sweep(0.054, 0.2, 0.53, 2180, 630)]), 1.15)
	r.gun_tesla = take("crack", mix([blow(0, 0.14, 1.3, 7300, 89), ticks(0.006, 0.15, 1.1, 3080, 8, 1.0),
		{t = [[0.004, 0.34, 0.55, 491, 119, 0.005, 11], [0.008, 0.31, 0.37, 850, 178, 0.002, 13]]},
		sweep(0.02, 0.3, 0.77, 8400, 710, 0.13)]), 0.54)
	r.gun_gravity = take("hoist", mix([sweep(0, 0.6, 1.32, 330, 2800, 0.63), blow(0.42, 0.29, 1.3, 1430, 54),
		{t = [[0, 0.47, 0.76, 45, 128, 0.25, 0.9], [0.07, 0.36, 0.39, 320, 133, 0.22, 1.5]]}]), 0.35)
	# The four gestures cross the sight at CUT_TIME. Leave the wet part to contact.
	r.gun_scythe = take("swing", mix([sweep(0, 0.21, 1.24, 310, 4110, 0.48), sweep(0.08, 0.26, 1.46, 6200, 320, 0.12),
		{t = [[0.03, 0.22, 1.05, 237, 54, 0.066, 8]]}, ring(0.11, 0.56, 0.64, 835), ring(0.12, 0.27, 0.33, 1790)]), 0.47)
	r.gun_reverse = take("swing", mix([ticks(0, 0.045, 0.35, 1230, 3), sweep(0, 0.167, 1.32, 1350, 8110, 0.49),
		sweep(0.073, 0.28, 1.73, 3210, 190, 0.14), ring(0.087, 0.37, 0.63, 1210), ring(0.094, 0.18, 0.48, 812)]), 0.48)
	r.gun_cleave = take("hurl", mix([sweep(0, 0.26, 1.6, 4570, 170, 0.42),
		{t = [[0, 0.28, 1.5, 264, 46, 0.098, 5]]}, ring(0.104, 0.39, 0.63, 430), sweep(0.09, 0.21, 1.21, 7470, 780, 0.09)]), 0.44)
	r.gun_reap = take("swing", mix([sweep(0, 0.26, 1.66, 230, 6500, 0.41), sweep(0.064, 0.23, 1.3, 8570, 630, 0.16),
		{t = [[0.018, 0.16, 0.73, 75, 291, 0.067, 5]]}, ring(0.115, 0.53, 0.46, 1709), ring(0.132, 0.42, 0.43, 1734)]), 0.41)
	# Something comes through the steel and into the player's lungs when the scythe heals the player.
	r.harvest = take("pant", mix([sweep(0, 0.46, 1.21, 840, 5300, 0.78), {v = [[0, 0.39, 0.56, 79, 209, 0.77, 0.1, 0.64],
		[0.09, 0.31, 0.39, 145, 56, 0.63, 0.7, 0.08]]}, blow(0.343, 0.186, 1.2, 1120, 55), ring(0.357, 0.44, 0.48, 844)]), 0.34)
	r.repulse = take("boom", mix([sweep(0, 0.43, 1.61, 4600, 330, 0.07), blow(0, 0.26, 1.25, 1160, 41),
		ring(0.021, 0.39, 0.37, 205)]), 0.61)
	# Last Rites. The material kicks back a split second after the pressure wave.
	for material: String in ["meat", "masonry", "airburst"]:
		r[material] = []
		for i in 3:
			var tail := randf_range(0.15, 0.29)
			var parts := [blow(0, 0.145, 1.55, 1360, 51), sweep(0.03, tail, 0.37, 1330, 310, 0.12)]
			if material == "meat":
				parts.append(blow(0.031, 0.079, 0.92, 5100, 187))
				parts.append(ticks(0.05, tail, 0.24, 810, 6, 1.0))
			elif material == "masonry":
				parts.append(ticks(0.008, 0.07, 1.05, 2830, 4))
				parts.append(ticks(0.09, tail, 0.28, 1710, 5, 1.0))
			else:
				parts.append(sweep(0.005, 0.25, 0.91, 4300, 930, 0.06))
			var shot := take({"meat": "chest", "masonry": "spall", "airburst": "blast"}[material], mix(parts), 0.52, i)
			shot.delay = 0.036
			r[material].append(shot)

static func movement(r: Dictionary) -> void:
	# The front foot tries to lift. The foot catches, slides and peels free.
	# Keep the much wetter warning for a walker you can't see.
	r.shuffle = [
		take("shuffle", mix([blow(0, 0.09, 0.92, 1430, 90), sweep(0.028, 0.23, 1.22, 960, 4790, 0.53),
			ticks(0.121, 0.079, 0.32, 971, 5)]), 0.81),
		take("shuffle", mix([sweep(0, 0.169, 1.34, 3380, 690, 0.17), blow(0.116, 0.077, 1.21, 2330, 87),
			sweep(0.145, 0.089, 0.63, 510, 3760, 0.58)]), 0.91, 1),
		take("shuffle", mix([blow(0, 0.14, 0.94, 910, 121), ticks(0.024, 0.09, 0.49, 690, 7),
			sweep(0.085, 0.16, 1.1, 4180, 970, 0.43), blow(0.196, 0.07, 0.49, 2610, 104)]), 0.73, 2)]
	# One piece tearing loose. A wet stretch, a snap, and a short spray
	# that outlasts the gun. Keep the spray separate from the first impact.
	r.chunk = []
	for i in 3:
		var at := randf_range(0.042, 0.079)
		var part := take("chunk", mix([sweep(0, at + 0.037, 0.91, 830, 5670, 0.72), ticks(0.012, at, 0.42, 770, 4),
			blow(at, 0.137, 1.06, 2510, 88), ticks(at + 0.021, 0.155, 0.51, 1210, 7, 1),
			sweep(at, 0.181, 0.71, 3930, 590, 0.18)]), 0.51, i)
		part.delay = 0.048
		r.chunk.append(part)
	r.scuff = take("step", sweep(0, 0.162, 0.96, 3400, 540, 0.25), 0.19)
	r.gear = take("casing", mix([ticks(0.024, 0.091, 0.38, 1240, 3), sweep(0, 0.17, 1.3, 3200, 810)]), 0.23)
	r.push_off = take("shuffle", mix([blow(0, 0.065, 1.0, 840, 95), sweep(0.012, 0.27, 1.3, 680, 4800, 0.36)]))
	r.brake = take("run", mix([blow(0, 0.195, 1.1, 1450, 51), ticks(0.047, 0.122, 0.37, 1870, 5),
		sweep(0.016, 0.26, 0.73, 3900, 660, 0.18)]))
	r.land = take("kneel", mix([blow(0, 0.22, 1.3, 1150, 54), blow(0.073, 0.13, 0.87, 2380, 93), ticks(0.05, 0.2, 0.43, 1350, 5)]))
	r.drag = take("shuffle", mix([sweep(0, 0.29, 1.25, 2710, 390, 0.17), ticks(0.03, 0.14, 0.27, 870, 4)]), 0.46)
	r.scramble = take("step", mix([blow(0, 0.073, 1.0, 2300, 110), sweep(0.026, 0.085, 0.69, 4500, 1050)]))
	r.crawl = take("palm", mix([blow(0, 0.078, 1.1, 3060, 120), sweep(0.038, 0.24, 0.95, 1960, 370)]))
	r.stumble = take("effort", mix([sweep(0, 0.26, 1.2, 4500, 730, 0.11), blow(0.145, 0.115, 1.4, 1380, 71)]), 0.91)
	r.jostle = take("shoulder", mix([blow(0.023, 0.1, 1.35, 910, 82), sweep(0, 0.19, 0.93, 3700, 520)]))
	r.tread = take("stomp", mix([blow(0, 0.27, 1.65, 890, 44), blow(0.062, 0.132, 1.1, 2460, 82),
		ticks(0.07, 0.16, 0.44, 1260, 4), ring(0.022, 0.24, 0.69, 283)]))
	r.fists = take("pound", mix([blow(0, 0.22, 1.28, 2310, 63), blow(0.035, 0.33, 1.46, 1190, 40), ticks(0.086, 0.21, 0.57, 936, 8)]))
	r.rail = take("palm", mix([blow(0, 0.098, 1.3, 2380, 116), ring(0.01, 0.32, 0.6, 495)]))
	r.glove = take("palm", mix([blow(0, 0.091, 1.0, 1440, 131), sweep(0.014, 0.14, 0.64, 2460, 610)]))
	r.slide_hand = take("shuffle", sweep(0, 0.39, 1.33, 2800, 730, 0.24), 0.16)
	r.rebuff = take("knuckle", mix([blow(0, 0.11, 1.24, 2380, 88), ticks(0.059, 0.071, 0.68, 1540, 3),
		{v = [[0.046, 0.33, 0.55, 176, 63, 0.59, 0.84, 0.12]]}]))
	r.struggle = take("effort", mix([sweep(0, 0.33, 0.63, 760, 3500),
		{v = [[0.11, 0.43, 0.44, 118, 73, 0.76, 0.15, 0.47]]}, ticks(0.32, 0.11, 0.54, 1960, 3)]))
	r.ally_step = take("step", mix([blow(0, 0.095, 1.14, 1250, 87), ring(0.039, 0.073, 0.41, 1330)]))

# A short strike on machined steel. The frame, slide and small spring
# stop ringing at different rates. Keep the noise tail short.
static func steel(at: float, gain: float, hz: float) -> Dictionary:
	return {n = [[at, 0.007, gain * 1.13, 14500, 6800, 2300, 0.00006, 535],
			[at + 0.001, 0.031, gain * 1.14, 4980, 2910, 690, 0.0001, 206]],
		t = [[at, 0.031, gain * 0.94, hz * 0.57, hz * 0.25, 0.00012, 116]],
		m = [[at, 0.051, gain * 1.14, hz, 91], [at + 0.0007, 0.08, gain * 0.82, hz * 2.31, 73],
			[at + 0.0016, 0.106, gain * 0.38, hz * 3.76, 69]]}

static func hardware(parts: Array) -> Dictionary:
	return mix(parts).merged({rate = 44100, loud = 0.94, drive = 2.09})

static func latch(kind: String) -> Dictionary:
	var pitch := randf_range(0.93, 1.07)
	var gap := randf_range(0.88, 1.12)
	match kind:
		"mag_out": return pistol(0)
		"mag_in": return pistol(1)
		"rack": return pistol(3)
		"shell_in":
			return hardware([steel(0, 0.7, 2362 * pitch), sweep(0, 0.033, 0.54, 6751, 3259),
				steel(0.029 * gap, 1.17, 1143), steel(0.046 * gap, 0.64, 1851)])
		"lock":
			return hardware([steel(0, 1, 1673 * pitch), steel(0.011 * gap, 0.56, 977)])
	return hardware([steel(0, 1.34, 755 * pitch), steel(0.012 * gap, 0.95, 1433),
		steel(0.043 * gap, 0.47, 2044)])

# The four contacts have different spectra and force. Keep the tiny gaps between strikes.
static func pistol(index: int) -> Dictionary:
	var at: float = [0.004, 0.069, 0.072, 0.008][index]
	var edge: float = [4650, 1940, 2430, 1930][index]
	var weight: float = [0.24, 0.39, 0.33, 0.53][index]
	return {shape = Shapes.ALL.handgun[index], fine = true, drive = 1.74, loud = 0.94,
		body = {under = weight, drive = 1.54,
			n = [[at, 0.036, 0.98, edge, edge * 0.78, 231, 0.00012, 109],
				[at + 0.006, 0.041, 0.5, edge * 0.43, 510, 110, 0.0007, 89]],
			m = [[at, 0.028, 0.61, edge * 0.46, 175], [at + 0.004, 0.051, 0.45, 1261, 133]]}}

static func handling(r: Dictionary) -> void:
	# A thrown magazine passes the ear before the fresh one slams home.
	r.fling_mag = hardware([steel(0, 0.98, 1202), steel(0.019, 0.85, 1840), sweep(0.024, 0.116, 0.38, 3920, 1090)])
	r.seat_pair = latch("mag_in")
	r.mag_drop = take("mag_out", mix([blow(0, 0.036, 1.3, 2250, 268), steel(0.018, 0.64, 1327),
		steel(0.076, 0.39, 867), steel(0.116, 0.23, 1344)]), 0.83, 2)
	r.mag_strike = hardware([steel(0, 1.33, 1263), steel(0.007, 0.97, 1792), ring(0, 0.124, 0.59, 2301)])
	r.mag_slap = hardware([blow(0, 0.057, 1.17, 2360, 136), steel(0.008, 1.14, 987), steel(0.019, 0.94, 1431)])
	r.flip = hardware([steel(0, 1.09, 923), sweep(0, 0.13, 0.63, 5300, 1741), steel(0.096, 0.91, 1433)])
	r.hinge = hardware([steel(0, 1.14, 933), sweep(0.003, 0.066, 0.61, 2924, 4650), steel(0.061, 1.21, 854)])
	r.shell = take("casing", mix([blow(0, 0.052, 1.22, 2870, 315), ring(0.005, 0.11, 0.49, 2280),
		blow(0.093, 0.054, 0.63, 3410, 358), blow(0.147, 0.042, 0.38, 3150, 380)]), 0.33)
	r.brass = take("casing", mix([ring(0, 0.18, 0.93, 2620), ticks(0.071, 0.118, 0.58, 3210, 3)]), 1.14)
	r.feed = hardware([ticks(0, 0.145, 0.98, 1581, 6, 0.1), steel(0.136, 1.23, 913), steel(0.151, 0.94, 1981)])
	r.cell = take("lock", mix([blow(0, 0.09, 1.07, 2620, 92), ticks(0.052, 0.133, 0.71, 2940, 6),
		{t = [[0.011, 0.33, 0.33, 94, 319, 0.09, 5]]}]))
	r.purge = take("steam", mix([blow(0, 0.075, 1.12, 4810, 149), sweep(0.008, 0.32, 1.47, 7400, 1550, 0.09)]))
	r.whip = take("swing", mix([sweep(0, 0.166, 1.36, 510, 7200, 0.61), ticks(0, 0.049, 0.38, 1450, 2)]))
	r.butt = take("swing", mix([sweep(0, 0.214, 1.22, 870, 2800, 0.42), blow(0.044, 0.071, 0.56, 1430, 101)]))
	r.pistol_whip = take("crack", mix([blow(0, 0.093, 1.6, 5410, 116), ring(0.007, 0.124, 0.77, 1030), ticks(0.03, 0.069, 0.7, 940, 4)]))
	r.buttstroke = take("shoulder", mix([blow(0, 0.176, 1.44, 1390, 67), blow(0.016, 0.086, 1.12, 5810, 154), ring(0.014, 0.154, 0.68, 371)]))
	r.punt = take("gore", mix([blow(0, 0.167, 1.26, 980, 54), sweep(0, 0.18, 1.0, 4700, 740, 0.09)]))
	r.dead_hit = take("chunk", mix([blow(0, 0.09, 1.23, 2630, 98), ticks(0.026, 0.1, 0.71, 725, 5)]))
	r.dead_hit.delay = 0.061
	r.spike = take("impact", mix([blow(0, 0.15, 1.3, 2280, 95), ring(0.026, 0.23, 0.77, 1270), ticks(0.091, 0.11, 0.31, 1810, 4)]))
	r.plough = take("shoulder", mix([blow(0, 0.13, 1.14, 1270, 66), blow(0.026, 0.074, 0.89, 4160, 113)]))
	r.crater = take("chest", mix([blow(0, 0.28, 1.6, 1230, 49), blow(0.013, 0.098, 1.22, 6300, 135),
		sweep(0.028, 0.29, 0.97, 2610, 430, 0.1), ticks(0.09, 0.33, 0.54, 1370, 11, 1.0)]))
	r.down = take("hurt", mix([blow(0.16, 0.26, 1.23, 1080, 48), ticks(0.17, 0.21, 0.45, 1620, 6),
		{v = [[0, 0.61, 0.67, 178, 59, 0.65, 0.83, 0.04]]}]))
	r.help_up = take("effort", mix([sweep(0, 0.39, 1.04, 620, 3120, 0.72), blow(0.33, 0.122, 0.93, 2190, 116), ticks(0.365, 0.094, 0.36, 1380, 3)]))
	r.eject = hardware([steel(0, 1.2, 1117), steel(0.018, 0.91, 1610), ring(0.039, 0.123, 0.57, 1840)])
	r.cylinder = hardware([ticks(0, 0.235, 1.1, 2250, 10, 0.08), steel(0.239, 1.06, 882), steel(0.25, 0.85, 2163)])
	r.drum = hardware([ticks(0, 0.138, 0.82, 1593, 4, 0.2), steel(0.114, 1.25, 698), steel(0.131, 0.85, 913)])
	r.valve = take("hiss", mix([ticks(0, 0.152, 0.61, 1340, 5, 0.11), sweep(0, 0.177, 0.99, 1710, 5480, 0.55)]))

static func strings(r: Dictionary) -> void:
	r.draw = take("strain", mix([sweep(0, 0.69, 0.93, 430, 2610, 0.57), ticks(0.19, 0.39, 0.36, 750, 7),
		{t = [[0.18, 0.45, 0.23, 87, 217, 0.21, 1.9]]}]), 0.39)
	r.nock = take("click", mix([blow(0, 0.04, 0.82, 5730, 317), ring(0.018, 0.096, 0.57, 613)]))
	r.quiver = take("shuffle", mix([sweep(0, 0.22, 1.0, 1190, 5900), ticks(0.013, 0.11, 0.54, 1070, 4)]), 0.37)
	r.span = take("rack", mix([sweep(0, 0.4, 1.26, 860, 2730, 0.52), ticks(0, 0.38, 0.72, 1480, 9, 0.18)]))
	r.bolt = take("lock", mix([blow(0, 0.074, 0.84, 2160, 107), ring(0.008, 0.15, 0.38, 742), ticks(0.034, 0.044, 0.57, 2510, 2)]))
	r.shaft = take("impact", mix([blow(0, 0.077, 1.33, 4400, 154), ring(0.006, 0.18, 0.4, 811),
		{t = [[0.007, 0.23, 0.59, 369, 183, 0.001, 17]]}]), 0.56)
	r.pierce = take("gore", mix([blow(0, 0.092, 1.0, 2990, 85), sweep(0.015, 0.175, 0.72, 3600, 550)]))
	r.pin = take("wall_crash", mix([blow(0, 0.09, 1.24, 5100, 144), blow(0.039, 0.251, 1.67, 1780, 54),
		ring(0.043, 0.39, 0.51, 340), ticks(0.1, 0.27, 0.56, 1140, 6)]))
	r.kicking = take("snarl", mix([blow(0.018, 0.096, 0.98, 1310, 93), blow(0.157, 0.121, 1.2, 1590, 126),
		{v = [[0.024, 0.57, 0.71, 113, 181, 0.47, 0.11, 0.74]]}]))
	r.split_wood = take("splinter", mix([sweep(0, 0.08, 0.77, 2460, 7200), blow(0.046, 0.092, 1.1, 6690, 127),
		ticks(0.053, 0.078, 0.73, 830, 4)]))
	r.pull_free = take("rip", mix([sweep(0, 0.27, 1.3, 460, 3470, 0.64), blow(0.21, 0.114, 0.89, 1920, 78)]))
	r.unspool = take("gears", mix([sweep(0, 0.51, 0.39, 970, 6860), ticks(0.082, 0.46, 1.36, 1980, 21),
		ring(0.24, 0.22, 0.69, 964), ticks(0.34, 0.25, 0.88, 940, 8), ring(0.47, 0.28, 0.61, 643)]), 0.36)
	r.snag = take("clack", mix([ring(0, 0.27, 0.78, 840), ticks(0.024, 0.095, 0.84, 1820, 5)]))
	r.ricochet = take("impact", mix([sweep(0, 0.131, 1.14, 7200, 1210, 0.08), ring(0.009, 0.126, 0.71, 2410)]))
	r.wire_cut = take("slice", mix([sweep(0, 0.085, 1.0, 6200, 720, 0.09), blow(0.009, 0.076, 1.42, 3920, 115), ring(0, 0.125, 0.53, 1750)]))
	r.chain_snap = take("crack", mix([blow(0, 0.089, 1.3, 6700, 157), ring(0.01, 0.31, 0.77, 940), ticks(0.16, 0.54, 0.72, 1790, 14, 1.0)]))
	r.taut = [take("strain", mix([ticks(0, 0.12, 0.77, 690, 7), sweep(0.074, 0.164, 0.6, 810, 1800)]), 0.23),
		take("shuffle", mix([ticks(0, 0.095, 0.63, 790, 4), ring(0.018, 0.16, 0.42, 337)]), 0.46),
		take("splinter", mix([sweep(0, 0.28, 0.62, 680, 1930), ticks(0.13, 0.09, 0.64, 741, 6)]), 0.27)]
	r.snatch = take("shuffle", mix([sweep(0, 0.094, 1.27, 6310, 1270), ring(0.081, 0.124, 0.47, 947)]))

static func wings(r: Dictionary) -> void:
	# Short double contact on the downstroke. A bird lying upside down
	# slaps the roof with the quills instead of driving air past your ears.
	r.feathers = take("swing", mix([sweep(0, 0.135, 1, 610, 3900, 0.34), sweep(0.041, 0.096, 0.72, 3810, 735, 0.29),
		ticks(0.01, 0.05, 0.16, 1360, 4)]), 0.43)
	r.peck = take("snap", mix([sweep(0, 0.34, 0.9, 1500, 6440, 0.3), blow(0.034, 0.065, 1.2, 6250, 260),
		blow(0.14, 0.093, 1, 3440, 180), ticks(0.119, 0.14, 0.68, 1570, 7)]), 1.15)
	r.dive = take("swing", mix([sweep(0, 0.48, 1.32, 270, 8900, 0.83), sweep(0.16, 0.32, 0.88, 2210, 5400, 0.68),
		{t = [[0.026, 0.41, 0.37, 96, 325, 0.33, 1]]}]), 0.28)
	r.flutter = take("scuttle", mix([sweep(0, 0.156, 0.83, 3650, 620, 0.18), blow(0.045, 0.084, 1, 1860, 148),
		ticks(0.069, 0.08, 0.42, 2120, 5)]), 0.41)
	r.belly_slap = take("gore", mix([blow(0, 0.16, 1.35, 1180, 57), ticks(0.019, 0.099, 0.69, 770, 5),
		sweep(0.023, 0.31, 1.43, 6390, 1510, 0.084), {t = [[0.014, 0.24, 0.61, 382, 73, 0.018, 9]]}]), 1.12)
	r.crop = take("thud", mix([blow(0, 0.17, 1.2, 1060, 86), blow(0.018, 0.054, 0.95, 5740, 251),
		sweep(0.06, 0.176, 0.78, 3090, 630)]), 0.61)
	r.squawk = take("crow_warn", mix([{v = [[0, 0.143, 0.85, 536, 260, 0.26, 0.92, 0.28]]},
		blow(0.096, 0.092, 1, 4390, 160), sweep(0.108, 0.27, 0.81, 5330, 940, 0.23), ticks(0.139, 0.116, 0.61, 1050, 6)]), 0.8)
	r.pluck = take("rip", mix([blow(0, 0.102, 1.12, 2950, 95), sweep(0.021, 0.25, 1.01, 5400, 720, 0.28),
		ticks(0.06, 0.17, 0.51, 1850, 6)]))
	r.caw = []
	for cry: Array in [[411, 266, 0.46], [349, 317, 0.39], [502, 295, 0.55]]:
		r.caw.append(take("crow_warn", mix([{v = [[0.018, cry[2] * 0.75, 0.83, cry[0], cry[1], 0.43, 0.91, 0.68]]},
			sweep(0, cry[2], 0.8, 5290, 1160, 0.24)]), 2.24))
		r.caw[-1].body.broken = false
		r.caw[-1].voicing = 0.95
	# A statue moves by a fraction of an inch. Keep the scrape short enough
	# to stop when the player turns towards the statue. The dive comes out of the same stone.
	r.scrape = take("strain", mix([sweep(0, 0.221, 1, 3100, 420, 0.36), ticks(0.042, 0.15, 0.72, 822, 7),
		blow(0.17, 0.083, 0.82, 930, 113)]), 0.5)
	r.plummet = take("hurl", mix([sweep(0, 0.61, 1.11, 833, 6960, 0.8), ring(0.13, 0.48, 0.26, 472),
		{v = [[0.04, 0.58, 0.81, 63, 334, 0.85, 0.01, 0.86]]}, {t = [[0, 0.61, 0.93, 54, 159, 0.53, 1]]}]), 0.39)
	r.stonefall = take("slam", mix([blow(0, 0.41, 1.4, 1560, 46), blow(0.016, 0.106, 1.35, 7540, 134),
		ring(0.025, 0.72, 0.38, 198), ticks(0.047, 0.52, 0.75, 790, 17, 0.95), sweep(0.04, 0.64, 0.72, 2390, 630, 0.13)]), 0.95)
	r.stone_hit = take("shoulder", mix([blow(0, 0.172, 1.2, 1250, 63), blow(0.012, 0.122, 1.22, 4150, 97),
		ticks(0.02, 0.12, 0.58, 830, 6)]))
	r.chip = take("spall", mix([blow(0, 0.073, 1.25, 5800, 226), ticks(0.021, 0.112, 0.8, 1640, 4)]))
	r.fissure = take("crack", mix([blow(0, 0.089, 1.2, 7000, 182), blow(0.057, 0.118, 1, 2940, 104),
		ticks(0.016, 0.15, 0.64, 1260, 7)]))
	r.shed = take("wreck", mix([blow(0, 0.157, 1.26, 5750, 93), blow(0.045, 0.33, 1.11, 1600, 67),
		ticks(0.04, 0.68, 0.71, 1230, 19, 1), sweep(0.078, 0.47, 0.93, 5870, 810, 0.23)]), 0.79)
	r.raw = take("scream", mix([{v = [[0.049, 0.79, 1.02, 109, 355, 0.33, 0.17, 0.95]]},
		{v = [[0.168, 0.68, 0.67, 145, 58, 0.4, 0.85, 0.19]]}, sweep(0.27, 0.6, 0.61, 2730, 6710, 0.4)]), 0.68)
	r.stone_wing = take("swing", mix([blow(0, 0.14, 1, 674, 51), sweep(0.012, 0.37, 1.38, 370, 4700, 0.42),
		sweep(0.141, 0.23, 0.8, 3800, 620, 0.18), ticks(0.12, 0.19, 0.42, 893, 5)]), 0.36)
	r.perch = take("spall", mix([blow(0, 0.17, 1, 1620, 92), blow(0.068, 0.091, 0.82, 3200, 135),
		sweep(0.082, 0.27, 0.94, 3610, 650, 0.14), ticks(0.04, 0.16, 0.49, 760, 6)]))
	# The warning accelerates with the blisters. Every hit opens a new leak.
	r.inflate = take("gurgle", mix([{v = [[0, 1.67, 0.72, 46, 140, 0.82, 0.31, 0.01]]},
		sweep(0.08, 1.53, 0.71, 510, 3700, 0.76), ticks(0.14, 1.33, 0.38, 430, 14, 1),
		{t = [[0.18, 1.42, 0.49, 51, 187, 0.85, 0.86]]}]), 0.85)
	r.bubble = take("gurgle", mix([{v = [[0, 0.48, 0.74, 61, 81, 0.77, 0.11, 0.48]]}, blow(0.096, 0.12, 0.51, 1670, 98),
		blow(0.25, 0.083, 0.43, 1390, 78)]), 1.43)
	r.leak = take("steam", mix([sweep(0, 0.96, 1.12, 7600, 1400, 0.047), sweep(0.14, 0.24, 0.81, 3400, 5700, 0.11),
		ticks(0.05, 0.51, 0.52, 910, 12, 1), {t = [[0.067, 0.66, 0.17, 727, 229, 0.08, 4]]}]), 0.8)
	r.deflate = take("hiss", mix([sweep(0, 1.54, 1, 6720, 540, 0.1), {t = [[0.007, 1.36, 0.44, 619, 69, 0.03, 1.6]]},
		{v = [[0.09, 1.4, 0.48, 214, 52, 0.8, 0.07, 0.39]]}, ticks(0.01, 0.7, 0.53, 1280, 13)]), 0.7)
	r.bladder = take("chest", mix([blow(0, 0.3, 1.58, 1510, 41), blow(0.008, 0.103, 1.3, 6700, 124),
		sweep(0.048, 0.62, 1.09, 5900, 460, 0.094), ticks(0.072, 0.69, 0.74, 731, 19, 1),
		{v = [[0.039, 0.34, 0.76, 186, 46, 0.71, 0.82, 0.18]]}]), 1.1)
	r.downpour = take("acid", mix([blow(0, 0.215, 1.25, 2400, 78), sweep(0, 1.08, 1.22, 1730, 7630, 0.21),
		ticks(0.019, 0.8, 0.78, 1380, 26, 1), ticks(0.102, 0.86, 0.46, 496, 17, 0.88)]), 1.14)

# Air gets through wet lips in short sputters. Smaller bubbles rise in pitch
# as the gap closes. Leave a film of noisy breath under the individual pops.
static func slurp(at: float, length: float, gain: float, hz: float) -> Dictionary:
	var d := sweep(at, length, gain * 0.25, 1360, 7120, 0.68)
	d.t = []
	var t := 0.0
	while t < length:
		var u := t / length
		var f := hz * (0.72 + u * u * 1.65) * randf_range(0.77, 1.35)
		var amp := randf_range(0.34, 1.0) * gain * (0.34 + u)
		var life := randf_range(0.013, 0.039)
		d.t.append([at + t, life, amp, f, f * randf_range(1.19, 1.89), 0.0006, 4.6 / life])
		d.n.append([at + t, life, amp * 0.51, f * 6, f, f * 0.57, 0.0003, 5.3 / life])
		t += randf_range(0.003, 0.019) * (1.15 - u * 0.58)
	return d

static func face_seal() -> Dictionary:
	return take("squelch", mix([blow(0, 0.124, 1.12, 2470, 69), blow(0.012, 0.045, 0.71, 8240, 154),
		slurp(0.008, 0.154, 1.54, 434), {t = [[0.121, 0.102, 1.24, 563, 91, 0.002, 37]]},
		sweep(0.027, 0.165, 0.97, 5520, 417, 0.28)]), 0.61, 1)

# The point splits the skin, the blade sinks in, then the cut sucks shut.
# Time the draw to clear the next stroke, as little as 180 ms away.
static func puncture(i: int) -> Dictionary:
	var jaw := i == 5
	var depth: float = [103, 74, 128, 89, 63, 58][i]
	var stop: float = [0.016, 0.031, 0.012, 0.021, 0.029, 0.048][i]
	var d := mix([sweep(0, 0.041, 1.02, 10470, 1520, 0.14), blow(stop, 0.111, 1.92, 2010, depth),
		slurp(stop, 0.053, 1.24, 312), {t = [[stop + 0.006, 0.103, 1.02, 481, depth * 1.42, 0.001, 42]]}])
	if jaw:
		d = mix([d, enamel(0, 1.43), enamel(0.034, 1.27), slurp(0.082, 0.176, 1.45, 235),
			{v = [[0.087, 0.201, 0.21, 168, 57, 0.72, 0.91, 0.05]]}])
	else:
		var pull: float = [0.08, 0.073, 0.082, 0.105, 0.117][i]
		d = mix([d, slurp(pull, 0.065, 1.31, 396 + 0.8 * depth), ticks(pull, 0.036, 0.42, 1200, 4, 1),
			sweep(pull - 0.013, 0.084, 0.78, 1050, 7680, 0.65),
			{t = [[pull + 0.009, 0.047, 0.53, 219, depth * 5.4, 0.001, 62]]}])
	d.drive = 2.05
	d.under = 1.38 if jaw else 1.24
	return {shape = Shapes.ALL.knife[i], fine = true, drive = 1.84, loud = 0.97, body = d}

# A tooth catches the blade. A gritty scrape ends in a sharp snap.
static func enamel(at: float, gain: float) -> Dictionary:
	var hz := randf_range(1420, 2110)
	return mix([steel(at, gain * 0.77, hz), ticks(at + 0.011, 0.047, gain, hz, 5, 1.0),
		{t = [[at, 0.081, gain * 0.54, hz * 2.21, hz * 1.23, 0.007, 39],
			[at + 0.018, 0.057, gain * 0.47, hz, hz * 1.91, 0.005, 47]]}])

static func maw(r: Dictionary) -> void:
	# A scream comes up off the floor with the parasite. Contact shuts the mouth.
	r.unfold = take("shriek", mix([blow(0, 0.052, 0.94, 5230, 115), sweep(0, 0.264, 1.22, 690, 8120, 0.72),
		{v = [[0.004, 0.221, 1.45, 344, 946, 0.097, 0.1, 0.99], [0.017, 0.196, 0.67, 144, 493, 0.19, 0.7, 0.3]]},
		ticks(0, 0.091, 0.62, 1560, 8)]), 0.63)
	# Continuous draw under the bites. The throat tightens and relaxes in leech.gd.
	var pulls := []
	var at := 0.0
	while at < 3.6:
		var span := randf_range(0.13, 0.39)
		pulls.append(slurp(at, span, randf_range(0.54, 0.93), randf_range(262, 492)))
		pulls.append({v = [[at, span + 0.13, 0.145, 121, 60, 0.86, 0.62, 0.12]]})
		at += span * randf_range(0.8, 1.05)
	r.suction = mix(pulls).merged({rate = 22050, drive = 2.1, loud = 0.9, sustain = true})
	r.fang = take("snap", mix([ticks(0, 0.032, 0.71, 2090, 2), slurp(0.006, 0.043, 0.58, 741)]), 0.6)
	r.gnaw = []
	r.gulp = []
	for i in 3:
		r.gnaw.append(take("slice", mix([blow(0, 0.076, 1.18, 5830, 127), ticks(0.009, 0.086, 0.72, 983, 7),
			slurp(0.012, 0.135 + 0.011 * i, 1.16, 317 + 86 * i), sweep(0.026, 0.15, 0.73, 7500, 720)]), 1.09, i))
		r.gulp.append(take("gurgle", mix([slurp(0, 0.148 + 0.016 * i, 1.17, 268 + 89 * i),
			{v = [[0.075, 0.241, 0.29, 182, 51, 0.64, 0.83, 0.03]],
			t = [[0.148, 0.112, 1.08, 534, 121, 0.003, 35], [0.19, 0.13, 0.71, 365 + 80 * i, 73, 0.004, 32]]}]), 0.48))
	r.lip = take("rip", mix([sweep(0, 0.121, 1.09, 784, 6120, 0.59), blow(0.067, 0.061, 0.87, 3270, 139),
		ticks(0.049, 0.067, 0.65, 814, 5)]), 0.71)
	r.clench = take("squirm", mix([ticks(0.022, 0.118, 0.75, 1350, 6), sweep(0, 0.193, 0.78, 1520, 6700, 0.49),
		{v = [[0.03, 0.16, 0.76, 442, 218, 0.68, 0.7, 0.26]]}]), 0.75)
	r.slip = take("squirm", mix([sweep(0, 0.25, 1.26, 5240, 790, 0.13), ticks(0.018, 0.17, 0.53, 1130, 4),
		{v = [[0.014, 0.18, 0.55, 347, 78, 0.72, 0.36, 0.03]]}]), 1.07)
	r.unsheathe = take("rack", mix([sweep(0, 0.184, 1, 850, 6440, 0.66), ring(0.079, 0.32, 0.52, 1730),
		blow(0, 0.044, 0.86, 4930, 212)]), 0.62)
	r.rear = take("shriek", mix([{v = [[0, 0.136, 0.85, 162, 507, 0.84, 0.13, 0.89]]},
		sweep(0, 0.17, 0.91, 1290, 7570, 0.75), blow(0.155, 0.046, 0.83, 5980, 267)]), 0.51)
	r.skewer = puncture(5)
	r.twist = []
	for i in 3:
		r.twist.append(take("rip", mix([enamel(0.003, 1.13), blow(0.048, 0.101, 1.14, 4300, 160),
			slurp(0.036, 0.106, 1.24, 198 + 75 * i), ticks(0.019, 0.112, 0.74, 1190, 5, 1.0)]), 0.84, i))
	r.whine = take("shriek", {v = [[0, 0.131, 0.86, 539, 168, 0.26, 0.83, 0.1]]}, 0.48)
	r.whine.delay = 0.034
	r.extract = take("squelch", mix([slurp(0, 0.145, 1.33, 315), sweep(0, 0.152, 1.06, 796, 4830, 0.73),
		blow(0.14, 0.08, 0.86, 3950, 132), enamel(0.16, 0.67), slurp(0.192, 0.114, 0.72, 396)]), 0.4, 1)
	r.fold = take("squirm", mix([{v = [[0, 0.29, 0.94, 147, 49, 0.93, 0.39, 0.02]]},
		sweep(0, 0.31, 0.76, 3610, 650, 0.11), ticks(0.126, 0.28, 0.29, 513, 4)]), 0.49)
	r.toss = take("effort", mix([sweep(0, 0.27, 0.91, 350, 2590, 0.52), ticks(0, 0.146, 0.26, 1310, 4)]), 0.73)
	r.flop = take("chunk", mix([blow(0, 0.181, 1.33, 1860, 68), sweep(0.011, 0.225, 0.84, 3940, 690, 0.13),
		ticks(0.072, 0.32, 0.62, 1170, 8)]), 0.83)
	r.split = take("slice", mix([blow(0, 0.11, 1.2, 5210, 121), {v = [[0, 0.11, 0.86, 551, 248, 0.6, 0.7, 0.09]]},
		sweep(0.008, 0.214, 1.1, 6900, 1080, 0.18), ticks(0.033, 0.15, 0.69, 845, 6)]), 0.94)
	for i in 5:
		r["stab%d" % i] = puncture(i)

static func giants(r: Dictionary) -> void:
	# A heavy iron bell with a split rim. The two sides ring at slightly
	# different frequencies. When the bell breaks the two sides part company altogether.
	r.ding = take("clack", mix([blow(0, 0.058, 0.95, 7860, 264), ring(0, 0.476, 0.77, 847), ring(0.01, 0.41, 0.56, 397),
		{t = [[0.001, 0.42, 0.42, 254, 254, 0.001, 9]]}]), 0.78)
	var iron := {t = []}
	for mode: Array in [[117, 0.62], [238, 0.85], [241, 0.79], [286, 0.59], [403, 0.37], [479, 0.42], [635, 0.31]]:
		var hz: float = mode[0]
		iron.t.append([0.016, 2.57, mode[1], hz, hz, 0.012, 0.65 + hz / 590])
	r.bell = take("hammer", mix([blow(0, 0.26, 1.31, 3940, 49), ring(0, 0.86, 0.92, 843), iron]), 0.42)
	r.broken_bell = take("wreck", mix([blow(0, 0.21, 1.12, 4110, 72), ring(0, 0.65, 0.87, 240),
		ring(0.091, 1.38, 0.94, 383), {t = [[0.04, 1.29, 0.67, 242, 223, 0.063, 2.1],
			[0.27, 1.08, 0.61, 241, 250, 0.018, 2.2]]}, ticks(0.18, 0.68, 0.74, 1420, 9, 1)]), 0.64)
	r.toll = take("roar", mix([{v = [[0, 1.34, 0.87, 58, 103, 0.33, 0.17, 0.91]]},
		{v = [[0.166, 1.41, 0.84, 134, 37, 0.43, 0.97, 0.05]]}, ring(0.021, 0.93, 0.61, 396),
		{t = [[0.11, 1.29, 0.63, 121, 116, 0.021, 2.6]]}, sweep(0.12, 0.94, 0.91, 3410, 760, 0.337)]), 0.78)
	r.snort = take("rasp", mix([{v = [[0, 0.4, 0.63, 51, 86, 0.82, 0.08, 0.27]]}, sweep(0, 0.36, 1.25, 710, 5410, 0.22),
		sweep(0.32, 0.23, 0.97, 4390, 1260, 0.16)]), 1.23)
	r.furrow = take("grind", mix([blow(0, 0.171, 0.98, 1580, 72), sweep(0.036, 0.65, 1.14, 710, 4860, 0.56),
		ticks(0.063, 0.53, 0.69, 860, 13)]), 1.15)
	r.headstone = take("wreck", mix([blow(0, 0.4, 1.43, 1780, 42), blow(0.016, 0.13, 1.27, 5460, 114),
		sweep(0.009, 0.6, 0.67, 3160, 480, 0.14), ticks(0.071, 0.5, 0.59, 1330, 13)]), 0.86)
	r.arc = take("swing", mix([sweep(0, 0.48, 1.42, 310, 5140, 0.7), {t = [[0.008, 0.43, 1.08, 49, 170, 0.32, 1.2]]},
		ring(0.219, 0.31, 0.43, 295)]), 0.28)
	r.uproot = take("splinter", mix([ticks(0, 0.23, 0.86, 780, 9), blow(0.066, 0.167, 1.04, 3560, 62),
		sweep(0.018, 0.387, 1.25, 890, 3710, 0.32)]), 1.1)
	r.quarry = take("hurl", mix([blow(0, 0.21, 0.93, 1330, 49), sweep(0, 0.46, 1.14, 3280, 380, 0.13),
		ticks(0, 0.134, 0.63, 860, 6)]), 0.48)
	r.fault = take("slam", mix([blow(0, 0.38, 1.6, 1320, 31), blow(0.082, 0.29, 1.18, 1980, 63),
		ticks(0.042, 0.53, 0.76, 771, 16, 1), sweep(0.015, 0.93, 0.88, 2640, 440, 0.092)]), 0.87)
	r.shove = take("ram", mix([blow(0, 0.186, 1.32, 2790, 56), sweep(0.017, 0.3, 0.72, 5340, 724, 0.08),
		{v = [[0.03, 0.27, 0.46, 132, 52, 0.73, 0.61, 0.11]]}]), 1.03)
	r.entomb = take("topple", mix([blow(0, 0.37, 1.5, 1670, 42), ticks(0.04, 0.76, 0.71, 592, 19),
		sweep(0.029, 0.68, 0.87, 5810, 510, 0.14), {v = [[0.017, 0.85, 0.71, 152, 32, 0.66, 0.94, 0.12]]}]), 0.87)
	r.open_chest = take("chest", mix([blow(0, 0.167, 1, 3140, 87), blow(0.173, 0.238, 1.33, 4250, 53),
		ticks(0.074, 0.42, 0.71, 525, 11), sweep(0.018, 0.66, 1.11, 750, 5120, 0.3)]), 0.95)
	r.heart_hit = take("gore", mix([blow(0, 0.107, 1.24, 3670, 107), sweep(0.018, 0.165, 0.94, 2710, 450, 0.13),
		ticks(0.015, 0.081, 0.62, 864, 4)]), 1.05)
	r.haul = take("hoist", mix([{v = [[0, 0.74, 0.89, 44, 115, 0.53, 0.23, 0.87]]},
		{v = [[0.18, 0.47, 0.46, 173, 234, 0.66, 0.03, 0.77]]}, blow(0.038, 0.173, 0.86, 1950, 98),
		ticks(0.07, 0.37, 0.62, 841, 7)]), 1.19)
	r.fury = take("lunge", mix([{v = [[0, 0.51, 0.78, 66, 149, 0.35, 0.08, 0.94]]},
		{v = [[0.29, 0.86, 1.02, 167, 42, 0.32, 0.87, 0.23]]}, {v = [[0.55, 0.74, 0.77, 93, 221, 0.53, 0.34, 0.98]]},
		blow(0.29, 0.31, 1.07, 1640, 49), sweep(0.12, 0.93, 0.87, 550, 4100, 0.32)]), 0.67)
	r.hook_cast = take("hurl", mix([sweep(0, 0.32, 1.21, 5280, 750, 0.16), ring(0.012, 0.34, 0.62, 1900),
		ticks(0.01, 0.43, 0.92, 1460, 17)]), 0.41)
	r.whirl = take("swing", mix([sweep(0, 0.32, 1.08, 470, 7050, 0.65), ticks(0.106, 0.213, 0.55, 1920, 9),
		ring(0.097, 0.315, 0.57, 1370)]), 0.34)
	r.hook_in = take("clamp", mix([blow(0, 0.14, 1.2, 4710, 79), ring(0.02, 0.24, 0.71, 1280),
		ticks(0.072, 0.26, 0.64, 1750, 7)]), 1.13)
	r.hook_out = take("tear_free", mix([sweep(0, 0.34, 1.26, 490, 4680, 0.62), blow(0.18, 0.126, 1.07, 3600, 79),
		ticks(0.12, 0.24, 0.74, 1420, 11)]), 0.72)
	r.four_arms = take("grasp", mix([blow(0, 0.1, 1.12, 1660, 84), blow(0.062, 0.107, 1.13, 3410, 99),
		blow(0.116, 0.111, 1.02, 2240, 86), blow(0.208, 0.154, 1.18, 1750, 56), ticks(0.01, 0.27, 0.56, 951, 9)]), 0.87)
	r.gut = take("tear_free", mix([sweep(0, 0.29, 1, 810, 6370, 0.51), blow(0.11, 0.17, 1.17, 2940, 79),
		ticks(0.13, 0.21, 0.74, 782, 8)]), 0.88)
	r.missile = []
	for cry: Array in [[204, 487, 0.36], [325, 133, 0.41], [92, 414, 0.53], [405, 91, 0.48]]:
		r.missile.append(take("scream", mix([sweep(0, 0.43, 1.51, 471, 6140, 0.58), blow(0, 0.149, 0.72, 1920, 72),
			{v = [[0.026, cry[2], 1.12, cry[0], cry[1], 0.52, 0.16, 0.88]]}]), 1.06))

static func abyss(r: Dictionary) -> void:
	# The Climber is heard through the walls before the head clears the roof.
	r.below = take("pound", mix([blow(0, 0.52, 1.83, 920, 38), blow(0.133, 0.43, 1.07, 1630, 52),
		ring(0.04, 1.07, 0.53, 195), ticks(0.16, 0.43, 0.44, 687, 8), sweep(0.15, 0.78, 0.66, 1410, 330, 0.14)]), 0.73)
	r.handhold = take("knuckle", mix([blow(0, 0.19, 1.42, 2960, 79), blow(0.077, 0.38, 1.25, 1540, 41),
		ticks(0.019, 0.25, 0.81, 840, 8), sweep(0.124, 0.23, 0.84, 3610, 810, 0.22)]), 0.9)
	r.abyss = take("roar", mix([{v = [[0.018, 1.57, 0.95, 93, 42, 0.34, 0.09, 0.98]]},
		{v = [[0.31, 1.35, 0.87, 113, 173, 0.52, 0.96, 0.32]]}, {v = [[0.024, 1.18, 0.73, 64, 43, 0.29, 0.26, 0.71]]},
		sweep(0.09, 1.51, 1.34, 320, 3680, 0.49), {t = [[0.27, 1.21, 0.91, 122, 34, 0.19, 2]]}]), 0.79)
	r.shade = take("hoist", mix([sweep(0, 0.74, 1.14, 460, 5360, 0.75), {t = [[0, 0.71, 0.65, 67, 148, 0.47, 1]]},
		ring(0.19, 0.53, 0.41, 287)]), 0.59)
	r.squash = take("slam", mix([blow(0, 0.37, 1.51, 1470, 41), blow(0.007, 0.123, 1.42, 6300, 136),
		blow(0.071, 0.209, 0.92, 3790, 87), ticks(0.064, 0.63, 0.67, 879, 16)]), 0.91)
	r.sweep_hand = take("grind", mix([sweep(0, 0.55, 1.12, 970, 3660, 0.46), ticks(0.019, 0.43, 0.59, 770, 14),
		ring(0.041, 0.43, 0.31, 167)]), 1.13)
	r.finger = take("crack", mix([blow(0, 0.092, 1.28, 6310, 116), blow(0.04, 0.137, 1.01, 3500, 87),
		sweep(0.02, 0.23, 1.27, 3640, 690, 0.24), ticks(0.074, 0.22, 0.61, 904, 5)]), 0.72)
	r.slips = take("scream", mix([{v = [[0, 0.67, 0.94, 157, 266, 0.54, 0.16, 0.96]]},
		{v = [[0.111, 0.69, 0.73, 167, 61, 0.47, 0.81, 0.01]]}, sweep(0.089, 0.31, 0.8, 5140, 750, 0.13)]), 0.87)
	r.falls = take("scream", mix([{v = [[0, 1.6, 0.95, 183, 39, 0.33, 0.88, 0.02]]},
		{v = [[0.036, 1.19, 0.64, 291, 54, 0.5, 0.76, 0.12]]}, sweep(0.16, 1.86, 0.85, 5410, 370, 0.18)]), 0.59)
	r.street = take("thunder", mix([blow(0, 0.8, 1.73, 975, 32), blow(0.18, 0.6, 1.19, 1240, 58),
		sweep(0.02, 1.8, 1.3, 2120, 350, 0.09), ring(0.12, 1.52, 0.54, 216), ticks(0.23, 0.83, 0.49, 617, 19, 1)]), 0.46)
	r.jaw = take("clamp", mix([blow(0, 0.197, 1.03, 2180, 74), blow(0.084, 0.16, 1.19, 5280, 114),
		ticks(0.013, 0.179, 0.78, 830, 9)]), 0.78)
	r.inhale = take("invoke", mix([{v = [[0, 0.87, 0.82, 48, 221, 0.79, 0.09, 0.79]]},
		{v = [[0.21, 0.66, 0.67, 85, 277, 0.56, 0.16, 0.74]]}, sweep(0, 0.84, 1.25, 317, 6930, 0.83)]), 0.7)
	r.gale = take("swing", mix([sweep(0, 0.62, 1.37, 4510, 480, 0.12), sweep(0.123, 0.55, 0.87, 3410, 341, 0.17),
		{t = [[0, 0.31, 0.87, 172, 54, 0.04, 7]]}, ticks(0.014, 0.33, 0.53, 930, 11)]), 0.43)
	r.passage = take("strain", mix([sweep(0, 0.61, 1.32, 410, 5800, 0.73), ring(0.062, 0.49, 0.56, 675),
		{t = [[0.067, 0.55, 0.53, 135, 429, 0.36, 2]]}]), 0.39)
	r.wheel_cut = take("slice", mix([sweep(0, 0.241, 1.3, 6770, 540, 0.17), ring(0.009, 0.241, 0.54, 980),
		blow(0.008, 0.122, 0.94, 3570, 91)]), 0.65)
	r.scorch = take("flame", mix([sweep(0, 0.31, 1.08, 1100, 6850, 0.24), ticks(0.044, 0.29, 0.58, 2150, 13),
		blow(0, 0.119, 0.76, 1420, 61)]), 0.6)
	r.mill = take("grind", mix([blow(0, 0.24, 1.24, 1730, 60), ticks(0, 0.29, 0.79, 951, 12),
		sweep(0, 0.32, 1.08, 1700, 5350, 0.34)]), 1.03)
	r.ribs = take("knuckle", mix([blow(0, 0.088, 1.14, 3610, 138), blow(0.047, 0.094, 0.98, 2740, 94),
		ticks(0.01, 0.113, 0.68, 730, 4)]), 0.87)
	r.coil = take("scuttle", mix([ticks(0, 0.33, 0.68, 741, 14), sweep(0.011, 0.33, 0.93, 831, 4250, 0.58),
		{v = [[0.03, 0.25, 0.37, 122, 69, 0.83, 0.17, 0.53]]}]), 0.67)
	r.eye = take("chest", mix([blow(0, 0.38, 1.54, 1630, 44), blow(0.023, 0.19, 1.24, 5260, 94),
		sweep(0.01, 0.91, 1.07, 4410, 530, 0.16), ticks(0.09, 0.68, 0.72, 761, 21)]), 1.13)
	r.pluck_wing = take("rip", mix([blow(0, 0.12, 1.12, 4370, 147), sweep(0.014, 0.38, 1.06, 5910, 641, 0.19),
		ticks(0.021, 0.33, 0.72, 907, 8), {v = [[0, 0.4, 0.76, 421, 166, 0.53, 0.77, 0.21]]}]), 1.04)
	# In the Choir, the smaller mouths open a fraction after the first.
	# The throats converge for the attack and drift apart as the attack dies.
	for name: String in ["choir", "wail", "silenced"]:
		var mouths := []
		var alarm := name == "wail"
		var last := name == "silenced"
		for i in 5:
			var start := 73.0 + i * (47 if alarm or last else 11)
			var end := 224.0 - i * 4 if alarm else 41.0 + i * 3 if last else 139.0 + i * 8
			mouths.append([i * (0.031 if alarm else 0.073), 0.96 + i * 0.092, 0.71, start, end,
				0.31 + i * 0.061, 0.86 if last else 0.12, 0.06 if last else 0.91])
		r[name] = take("scream" if alarm else "reborn" if last else "chant", mix([{v = mouths}, ring(0.16, 1.16, 0.46, 327),
			sweep(0, 1.29, 1.14, 5610 if last else 490, 790 if last else 5120, 0.12 if last else 0.53)]), 0.61)
		r[name].body.broken = alarm or last
		if last:
			r[name].body.v.append([0.71, 1.2, 0.47, 217, 59, 0.64, 0.85, 0.08])
	# One straining beam answers the other, a fraction late.
	r.abyss.body.m = [[0.085, 1.68, 0.52, 157, 1.37], [0.24, 1.42, 0.29, 162, 1.62]]

static func flight(r: Dictionary) -> void:
	# One second is a whole number of rotor revolutions. Each drive has a
	# separate motor frequency and blade passage rate.
	r.rotor = {machine = [18, 57, 344, 0.77]}
	r.prop = {machine = [81, 143, 295, 0.38]}
	r.quad = {machine = [137, 249, 511, 0.16]}
	# A low shudder runs under the scream until impact.
	r.siren = {airframe = true}
	var rush := [{n = [[0, 2.31, 1.6, 395, 623, 52, 0.08, 0.01], [0, 2.31, 0.58, 1317, 2761, 256, 0.03, 0.01]],
		v = [[0, 2.31, 1.68, 113, 152, 0.44, 0.88, 0.19],
			[0, 2.31, 1.2, 228, 319, 0.35, 0.44, 0.91]]}]
	for i in 35:
		var at := i * 0.062 + randf_range(0, 0.017)
		rush.append(blow(at, 0.147, randf_range(0.7, 1.45), randf_range(512, 1450), randf_range(62, 117)))
	r.dive_air = mix(rush).merged({rate = 16000, loud = 0.92, drive = 2.64, broken = true, sustain = true})
	r.deploy = take("clack", mix([blow(0, 0.074, 1.17, 3270, 179), blow(0.088, 0.087, 1.04, 2510, 135),
		ticks(0, 0.177, 0.71, 1560, 7)]), 0.92)
	r.spool = take("gears", mix([sweep(0, 0.3, 1.13, 410, 5200, 0.81), {t = [[0, 0.3, 0.73, 76, 317, 0.17, 1.2]]},
		{t = [[0.026, 0.26, 0.28, 121, 569, 0.11, 1]]}]), 0.68)
	r.cast = take("swing", mix([sweep(0, 0.267, 1.13, 610, 5100, 0.66), ticks(0.012, 0.116, 0.53, 1440, 4)]), 0.6)
	r.burst_fire = take("gun_smg", mix([blow(0, 0.078, 1.22, 4700, 124), ring(0.014, 0.075, 0.54, 1670),
		ticks(0.039, 0.04, 0.74, 1730, 3)]), 0.54)
	r.shorted = take("clack", mix([blow(0, 0.093, 1.07, 5110, 148), ticks(0.04, 0.33, 0.91, 1980, 13, 1),
		{t = [[0.008, 0.43, 0.67, 497, 38, 0.018, 6]]}, sweep(0.057, 0.29, 0.7, 6300, 420, 0.13)]), 0.52)
	r.circuit = take("impact", mix([blow(0, 0.16, 1, 3140, 114), ring(0.021, 0.34, 0.62, 768),
		ticks(0.044, 0.36, 0.78, 1680, 9)]), 0.87)
	r.battery = take("click", mix([{t = [[0, 0.069, 0.51, 1870, 1660, 0.002, 24]]},
		{t = [[0.078, 0.057, 0.45, 1160, 907, 0.001, 29]]}]), 0.42)
	r.arm = take("click", mix([blow(0, 0.063, 0.96, 4260, 256), ring(0.017, 0.18, 0.32, 1710),
		ticks(0.028, 0.063, 0.58, 1960, 3)]), 0.83)
	r.ignition = take("ignite", mix([sweep(0, 0.47, 1.1, 531, 4940, 0.64), blow(0.03, 0.148, 1.22, 1990, 61),
		{t = [[0.08, 0.34, 0.59, 75, 228, 0.16, 1.8]]}]), 0.54)
	r.lock_on = take("gears", mix([ticks(0, 0.17, 0.82, 1170, 7), {t = [[0, 0.21, 0.53, 710, 1230, 0.064, 2]]},
		{t = [[0.164, 0.163, 0.44, 1460, 620, 0.003, 11]]}]), 0.49)
	r.detonate = take("blast", mix([blow(0, 0.36, 1.75, 5130, 57), blow(0.021, 0.6, 1.64, 1760, 33),
		blow(0.167, 0.43, 1.08, 3210, 63), sweep(0.027, 1.31, 1.38, 6940, 365, 0.032),
		ticks(0.151, 0.87, 0.71, 1070, 24, 1)]), 0.91)
	r.shrapnel = take("debris", mix([ticks(0, 0.84, 0.91, 1830, 21, 1), ring(0.06, 0.39, 0.55, 710),
		sweep(0.1, 0.75, 0.77, 3700, 441, 0.21)]), 1.14)
	r.fuse_pull = take("rip", mix([sweep(0, 0.16, 1, 1410, 5780, 0.67), blow(0.107, 0.084, 0.93, 7140, 184)]), 0.71)
	r.flare_light = take("flare", mix([blow(0, 0.146, 1.17, 5240, 107), ticks(0.011, 0.49, 0.58, 2310, 18),
		sweep(0, 0.71, 1.07, 3310, 8100, 0.13)]), 0.61)
	r.flare_can = take("clack", mix([blow(0, 0.081, 1, 3860, 175), ring(0.006, 0.17, 0.63, 1320),
		sweep(0.021, 0.65, 0.74, 7720, 2610, 0.12)]), 0.78)
	r.cannon = take("gun_minigun", mix([blow(0, 0.12, 1.17, 3140, 64), blow(0.053, 0.125, 1.24, 2510, 71),
		sweep(0.02, 0.18, 0.85, 3560, 370, 0.12)]), 0.69)
	r.barrage = take("impact", mix([blow(0, 0.087, 1.11, 3290, 99), ticks(0.016, 0.145, 0.62, 1130, 6)]), 0.9)
	r.launch = take("hurl", mix([blow(0, 0.168, 1.12, 3510, 87), sweep(0.008, 0.44, 1.21, 990, 6720, 0.21),
		{t = [[0, 0.42, 0.55, 95, 215, 0.18, 2]]}]), 0.61)
	# A jet in flight lasts only until the rocket goes away.
	r.exhaust = take("steam", mix([sweep(0, 0.94, 1.18, 1320, 7960, 0.28), sweep(0.061, 0.87, 0.72, 4710, 1450, 0.63),
		{t = [[0.029, 0.89, 0.35, 337, 831, 0.29, 0.49], [0.064, 0.827, 0.19, 740, 1739, 0.27, 0.53]]}]), 0.36)
	r.concussion = take("blast", mix([blow(0, 0.33, 1.3, 910, 43), blow(0.086, 0.35, 0.58, 3070, 74),
		ring(0.013, 0.94, 0.61, 159), ring(0.044, 1.11, 0.52, 163), sweep(0.09, 0.74, 0.77, 610, 130, 0.13)]), 0.43)
	r.concussion.delay = 0.105
	r.concussion.body.echo = [[0.23, 0.28], [0.54, 0.14]]
	r.rocket = take("boom", mix([blow(0, 0.21, 1.54, 5810, 65), blow(0.034, 0.41, 1.32, 1410, 44),
		sweep(0.047, 0.61, 0.89, 3780, 450, 0.087), ticks(0.069, 0.52, 0.64, 1120, 14)]), 0.99)
	r.tailspin = take("wreck", mix([ring(0, 0.6, 0.63, 345), ticks(0.01, 0.44, 0.78, 1310, 14),
		{t = [[0, 1.3, 0.8, 693, 81, 0.013, 1.86]]}, sweep(0.039, 1.14, 1.01, 5900, 540, 0.26)]), 0.62)
	r.detonate.body.echo = [[0.28, 0.32], [0.61, 0.25], [0.96, 0.14]]
	r.shrapnel.delay = 0.26

# A ragged scream as air tears through the frame. A single stream of
# turbulent air sets off several resonances which drift apart under load.
static func airframe(rate: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(2.34 * rate))
	var phase := 0.0
	var slip := 0.0
	var air := 0.0
	for i in out.size():
		if i & 63 == 0:
			slip = slip * 0.93 + randf_range(-0.023, 0.023)
		phase += 311.0 * (1 + slip) / rate
		var pulse := fmod(phase, 1.0)
		air += 0.35 * (randf_range(-1, 1) - air)
		out[i] = (air + 0.24 * (pulse * pulse * 3 - 1)) * (0.69 + 0.31 * sin(phase * 0.37 + 2.4 * sin(phase * 0.15)))
	var wind := out.duplicate()
	for band: Array in [[421, 74, 0.72], [633, 43, 1.0], [804, 33, 0.94], [1328, 83, 0.81], [1891, 197, 0.48]]:
		var hz: float = band[0]
		var r := exp(-PI * float(band[1]) / rate)
		var strength := float(band[2]) * sin(TAU * hz / rate) * sqrt(1 - r * r)
		var a := 0.0
		var x := 0.0
		var y := 0.0
		var gust := 0.0
		for i in out.size():
			if i & 31 == 0:
				gust = gust * 0.97 + randf_range(-0.013, 0.013)
				a = 2 * r * cos(TAU * hz * (1 + gust) / rate)
			var p := wind[i] * strength + a * x - r * r * y
			y = x
			x = p
			out[i] += p
	for i in out.size():
		out[i] = tanh(1.9 * out[i])
	return out

# Blade slap with a different load on each blade. Integer cycles meet
# cleanly at the seam. The fan hiss is crossfaded across the join.
static func machine(spec: Array, rate: int) -> PackedFloat32Array:
	var blades: int = spec[0]
	var engine: int = spec[1]
	var high: int = spec[2]
	var weight: float = spec[3]
	var out := PackedFloat32Array()
	out.resize(rate)
	var air := 0.0
	var rough := 0.0
	for i in rate + (rate >> 3):
		var t := float(i) / rate
		var angle := TAU * t
		var blade := fmod(t * blades, 1.0)
		var pressure := exp(-blade * 6) * sin(TAU * blade * 3) * (0.7 + 0.3 * cos(5 * angle))
		if spec.size() > 4: # The transport has a second blade beat behind the first.
			var back := fmod(t * float(spec[4]) + 0.31, 1.0)
			pressure += 0.83 * exp(-back * 7) * sin(TAU * back * 5)
		air += 0.23 * (randf_range(-1, 1) - air)
		rough += 0.047 * (air - rough)
		var rasp := 0.27 * sin(engine * angle + 0.86 * sin(angle * 7))
		rasp += 0.18 * sin(high * angle + 0.45 * sin(angle * 17)) + 0.11 * sin(angle * (high + 9))
		var mix_in := rasp * (1.04 - weight) + (air - rough) * (0.56 + 0.33 * sin(blades * angle))
		mix_in += weight * 2.9 * pressure + rough * weight * 2
		var u := i if i < rate else i - rate
		out[u] = lerpf(out[u], tanh(mix_in), 1.0 if i < rate else 1.0 - float(u * 8) / rate)
	return out

static func tower(r: Dictionary) -> void:
	# Air in concrete shafts and the cables that hold the lifts.
	r.cable = take("strain", mix([ring(0, 1.09, 0.74, 238), ring(0.114, 1.21, 0.64, 241),
		sweep(0.047, 0.79, 0.94, 431, 3360, 0.62), blow(0.552, 0.19, 1.05, 1280, 73), ticks(0.618, 0.58, 0.47, 930, 5)]), 0.51)
	r.knocking = take("hammer", mix([blow(0, 0.16, 1, 1960, 109), blow(0.317, 0.18, 0.83, 1340, 94),
		blow(0.466, 0.146, 0.71, 1460, 108), ring(0, 0.93, 0.39, 437)]), 0.23)
	r.lonely = take("groan", mix([{v = [[0.16, 1.54, 0.74, 156, 214, 0.59, 0.17, 0.79]]},
		{v = [[0.41, 0.97, 0.32, 108, 69, 0.42, 0.61, 0.02]]}, sweep(0.26, 1.59, 0.74, 2430, 470, 0.4)]), 0.86)
	r.iron_wind = take("wind", mix([sweep(0, 2.86, 1.07, 270, 2180, 0.58),
		{t = [[0.29, 2.36, 0.21, 287, 386, 1.12, 0.81]]}, ring(1.03, 1.78, 0.23, 413)]), 0.69)
	r.rainpipe = take("rain", mix([ticks(0.018, 0.62, 0.82, 1450, 7, 1), blow(0.31, 0.15, 0.77, 1360, 196),
		ring(0.379, 0.86, 0.27, 1830), ticks(0.84, 0.22, 0.51, 1750, 4)]), 0.42)
	r.answer = take("hammer", mix([blow(0, 0.254, 1.28, 1270, 61), ring(0, 1.63, 0.79, 156), ring(0.02, 1.3, 0.31, 481),
		blow(0.463, 0.143, 0.63, 2150, 94), ring(0.47, 0.73, 0.36, 312)]), 0.31)
	r.settle = take("strain", mix([sweep(0, 1.37, 1.14, 420, 2330, 0.49), ticks(0.12, 1.05, 0.51, 631, 11),
		blow(0.835, 0.42, 1.29, 1370, 43), ring(0.87, 1.42, 0.43, 176)]), 0.92)
	r.soil = take("dig", mix([sweep(0, 0.28, 1.17, 960, 4130, 0.32), ticks(0.14, 0.45, 0.56, 1090, 12, 1),
		blow(0.046, 0.14, 0.81, 820, 89)]), 0.84)
	r.lid = take("backfall", mix([blow(0, 0.27, 1.47, 1540, 52), ring(0.009, 0.57, 0.73, 174),
		ticks(0.084, 0.42, 0.72, 932, 11)]), 0.91)
	r.ascend = take("wind", mix([sweep(0, 1.84, 1.26, 710, 5700, 0.69), {t = [[0.096, 1.58, 0.54, 83, 219, 0.89, 0.61]]},
		ring(0.231, 1.31, 0.21, 213)]), 0.53)
	r.plunge = take("wind", mix([sweep(0, 1.03, 1.39, 628, 7100, 0.85), sweep(0.36, 0.68, 0.85, 850, 4100, 0.83),
		{t = [[0.018, 1.01, 0.84, 206, 62, 0.76, 0.42]]}]), 0.56)
	r.buried = take("dig", mix([blow(0, 0.19, 1.37, 3150, 78), blow(0.046, 0.37, 1.25, 1560, 45),
		ticks(0.013, 0.54, 0.78, 912, 17), sweep(0.028, 0.62, 1.13, 3720, 530, 0.11)]), 1.1)
	r.chisel = take("spall", mix([blow(0, 0.074, 0.99, 4300, 147), ring(0.003, 0.215, 0.51, 1321),
		ticks(0.048, 0.12, 0.53, 1440, 4)]), 0.74)
	r.etch = take("click", mix([ticks(0, 0.084, 0.72, 1410, 4), sweep(0, 0.124, 0.87, 1360, 5470, 0.24)]), 0.53)
	r.carve = take("lock", mix([blow(0, 0.072, 1.14, 2390, 135), ring(0.011, 0.133, 0.46, 925),
		ticks(0.032, 0.08, 0.65, 1650, 3)]), 0.7)
	r.overhead = take("rasp", mix([{v = [[0.036, 1.11, 0.81, 107, 48, 0.6, 0.61, 0.01]]},
		{v = [[0.57, 0.44, 0.44, 161, 193, 0.69, 0.13, 0.31]]}, sweep(0.009, 0.84, 0.93, 571, 3210, 0.64)]), 0.78)
	r.lonely.body.echo = [[0.29, 0.36], [0.7, 0.21]]
	r.knocking.body.echo = [[0.18, 0.19], [0.57, 0.13]]
	r.answer.body.echo = [[0.31, 0.22], [0.93, 0.2]]
	# Open mouth, two catches, then a breath forced through the nose.
	r.gasp = [
		take("pant", mix([sweep(0, 0.56, 1.2, 910, 4180, 0.61),
			{v = [[0.11, 0.46, 0.54, 139, 198, 0.97, 0.18, 0.67]]}]), 0.82),
		take("effort", mix([sweep(0, 0.19, 0.88, 942, 3910, 0.68), sweep(0.23, 0.37, 1.17, 1310, 4300, 0.43),
			{v = [[0.055, 0.15, 0.36, 145, 171, 0.92, 0.18, 0.58]]}]), 0.36),
		take("pant", mix([sweep(0, 0.69, 0.93, 3320, 820, 0.24),
			{v = [[0, 0.43, 0.54, 121, 85, 0.98, 0.17, 0.04]]}]), 0.91, 1)]
	for take_of_breath: Dictionary in r.gasp:
		take_of_breath.onset = 0.068
		take_of_breath.body.broken = false

static func inside(r: Dictionary) -> void:
	r.ripcord = take("swing", mix([blow(0, 0.054, 0.58, 3200, 195), ticks(0.007, 0.117, 0.46, 1250, 11, 0.1),
		sweep(0, 0.193, 1.75, 460, 4100, 0.62), sweep(0.22, 0.18, 0.48, 4360, 920, 0.18), blow(0.401, 0.052, 0.62, 2240, 173)]), 0.48)
	r.sputter = take("collision", mix([blow(0, 0.104, 1, 2830, 54), blow(0.069, 0.15, 1.32, 1320, 64),
		blow(0.178, 0.18, 0.78, 2600, 48), ticks(0, 0.26, 0.42, 515, 8), ring(0.075, 0.31, 0.29, 321)]), 0.26)
	r.diesel = take("ignite", mix([blow(0, 0.21, 1.3, 3860, 64), blow(0.088, 0.17, 1, 1290, 49),
		blow(0.165, 0.14, 0.82, 960, 61), {t = [[0.046, 0.83, 0.71, 45, 112, 0.21, 3]]},
		ticks(0.22, 0.5, 0.62, 640, 24, 0.15), sweep(0.17, 0.81, 0.64, 506, 2700)]), 0.58)
	r.breaker = take("clack", mix([blow(0, 0.07, 0.95, 4980, 138), sweep(0.043, 0.13, 0.82, 6800, 3560, 0.1),
		ring(0.055, 0.22, 0.3, 3310)]))
	r.bore = take("gears", mix([sweep(0, 0.42, 0.88, 630, 2870, 0.66), ticks(0, 0.406, 0.73, 920, 21, 0.2),
		{t = [[0, 0.42, 0.54, 131, 182, 0.04, 1]]}, blow(0.28, 0.19, 1.2, 1170, 68), ring(0.272, 0.14, 0.41, 625)]), 0.58)
	r.livewire = take("flare", mix([blow(0, 0.12, 0.91, 7600, 104), ticks(0.024, 0.26, 0.6, 2100, 13),
		{t = [[0, 0.22, 0.5, 192, 61, 0.002, 18]]}]), 0.46)
	r.current = take("thunder", mix([blow(0, 0.27, 1, 7630, 46), ticks(0.03, 0.48, 0.62, 1880, 24),
		{t = [[0.01, 1.2, 0.9, 64, 120, 0.14, 2]]}, sweep(0.04, 1, 0.68, 5320, 260, 0.06), ring(0, 0.75, 0.4, 363)]), 0.66)
	r.gusher = take("chest", mix([blow(0, 0.34, 1.1, 3350, 41), sweep(0.04, 1.6, 1.2, 350, 3750, 0.33),
		ticks(0.16, 1.5, 0.67, 880, 38), {v = [[0.065, 1.7, 0.67, 48, 98, 0.87, 0.21, 0.93]]}]), 0.73)
	r.unmarked = take("sever_rite", mix([blow(0, 0.17, 0.83, 4600, 74), ring(0, 0.52, 0.47, 975),
		{t = [[0, 0.4, 0.48, 720, 69, 0.05, 12]]}]))
	r.reckoning = take("invoke", mix([blow(0, 0.24, 1.2, 3700, 42), ring(0, 1.28, 0.58, 212), ring(0.03, 1.5, 0.41, 421),
		{v = [[0, 1.06, 0.78, 151, 53, 0.42, 0.97, 0.1]]}]), 0.6)
	r.pane = [broken_window(), broken_window(), broken_window()]
	r.bulb = take("casing", mix([blow(0, 0.084, 1.2, 5450, 424), ticks(0.029, 0.21, 0.6, 2800, 12),
		{t = [[0.008, 0.08, 0.45, 1900, 310, 0.007, 44]]}]), 0.43)
	r.ceiling = take("splinter", mix([blow(0, 0.21, 1, 3210, 73), sweep(0.04, 0.43, 0.84, 3300, 470),
		ticks(0.08, 0.32, 0.52, 760, 19)]))
	r.plaster = take("debris", mix([blow(0, 0.11, 1, 3400, 118), ticks(0.02, 0.34, 0.59, 1290, 13)]))
	# The shoulder frees the latch. The two leaves hit the stops a few milliseconds apart.
	for latch_part: Dictionary in r.door_latch:
		latch_part.body = {drive = 2.2, under = 0.46,
			n = [[0, 0.089, 1.08, 2710, 513, 174, 0.0003, 39], [0.023, 0.115, 0.51, 630, 273, 83, 0.004, 32]],
			t = [[0, 0.132, 0.86, 222, 77, 0.002, 25]]}
	for stop: Dictionary in r.door_stop:
		var second := randf_range(0.024, 0.042)
		stop.body = {drive = 2.14, under = 0.66,
			n = [[0, 0.07, 0.85, 4270, 1100, 150, 0.00034, 66],
				[second, 0.23, 1.0, 1250, 339, 105, 0.0006, 18]],
			t = [[0, 0.21, 0.95, 181, 74, 0.001, 19], [second, 0.32, 0.97, 142, 69, 0.002, 16]],
			m = [[0.003, 0.25, 0.81, 239, 18], [second, 0.19, 0.62, 376, 22], [0.083, 0.12, 0.27, 1307, 39]]}
	r.door_hinge = take("door_latch", mix([blow(0, 0.069, 1.14, 3390, 161),
		sweep(0.025, 0.185, 0.52, 1800, 475), ring(0.017, 0.091, 0.36, 823)]), 1.24)
	r.batter = take("pound", mix([blow(0, 0.18, 1, 1940, 74), ring(0, 0.3, 0.64, 185), ticks(0.037, 0.14, 0.52, 930, 5)]), 0.62)
	r.giving = take("splinter", mix([blow(0, 0.17, 1.03, 2570, 85), blow(0.054, 0.14, 0.9, 4220, 132),
		ticks(0.04, 0.27, 0.56, 1150, 12)]), 0.79)
	r.doorburst = take("wreck", mix([blow(0, 0.28, 1.5, 4510, 54), ticks(0.014, 0.51, 0.81, 733, 22),
		blow(0.31, 0.23, 0.68, 2630, 86), ring(0, 0.43, 0.45, 292)]))
	r.intruder = take("scream", mix([{v = [[0, 0.63, 0.8, 212, 69, 0.46, 0.94, 0.08]]},
		{v = [[0.06, 0.39, 0.6, 74, 122, 0.58, 0.07, 0.84]]}]), 1.33)
	r.twitch = take("rasp", mix([sweep(0, 0.27, 0.6, 950, 4630), {v = [[0.07, 0.41, 0.88, 68, 172, 0.65, 0.05, 0.5]]},
		ticks(0.048, 0.12, 0.45, 727, 4)]))
	r.brace = take("palm", mix([blow(0, 0.067, 1.1, 3300, 128), ticks(0, 0.059, 0.73, 1190, 4)]))
	r.slump = take("kneel", mix([blow(0, 0.135, 1.3, 1700, 67), sweep(0.05, 0.26, 0.45, 2740, 610)]))
	r.heave_up = take("effort", mix([{v = [[0, 0.48, 0.75, 131, 52, 0.62, 0.67, 0.1]]},
		sweep(0.013, 0.37, 0.7, 4300, 860, 0.16)]), 1.04)
	r.idle_motor = {machine = [24, 73, 189, 0.63]}
	r.plaster.delay = 0.28

static func smith(r: Dictionary) -> void:
	r.coffin_bell = take("strain", mix([blow(0, 0.081, 0.67, 4770, 105), ring(0, 2.56, 0.9, 186),
		ring(0.002, 2.57, 0.66, 189), ring(0.013, 2.37, 0.72, 551), ring(0.007, 1.9, 0.57, 447), {t = [[0.008, 2.57, 0.38, 93, 89, 0.012, 0.74]]},
		{v = [[0.17, 1.67, 0.26, 86, 62, 0.59, 0.18, 0.06]]}]), 0.14)
	r.chime = take("casing", mix([ring(0, 0.27, 0.52, 1380), ring(0.013, 0.3, 0.57, 1394)]), 0.36)
	r.damned = take("roar", mix([blow(0, 0.21, 1.6, 5200, 48), {v = [[0.035, 0.57, 0.87, 54, 172, 0.37, 0.16, 0.96]]},
		{v = [[0.183, 0.61, 0.83, 112, 43, 0.39, 0.88, 0.16]]}, sweep(0.07, 0.58, 0.69, 5100, 648, 0.12)]), 0.8)
	r.vane = take("gears", mix([{t = [[0.01, 0.16, 0.55, 1660, 949, 0.023, 17]]}, ticks(0.01, 0.19, 0.33, 1420, 5)]), 0.31)
	r.lightning = take("thunder", mix([blow(0, 0.075, 1.6, 9970, 91), blow(0.026, 0.21, 1.8, 3470, 52),
		sweep(0.068, 0.53, 1.1, 6610, 534, 0.08), blow(0.24, 0.49, 0.91, 1140, 51),
		sweep(0.28, 1.74, 0.81, 1340, 164, 0.08), {t = [[0.06, 1.11, 0.52, 71, 32, 0.06, 3]]}]), 1.25)
	r.jar_step = take("flare", mix([{t = [[0, 0.52, 0.6, 127, 169, 0.044, 2]]}, ring(0.01, 0.46, 0.5, 488),
		sweep(0, 0.46, 0.37, 346, 2860, 0.82)]), 0.21)
	r.jar_full = take("flare", mix([{t = [[0, 0.67, 0.7, 132, 188, 0.12, 2]]}, ring(0, 0.84, 0.57, 997),
		ring(0.011, 0.82, 0.55, 1005)]), 0.32)
	r.discharge = take("blast", mix([blow(0, 0.18, 1.4, 5540, 55), {t = [[0, 0.39, 0.71, 724, 53, 0.006, 14]]},
		ticks(0.053, 0.31, 0.76, 1730, 17)]), 0.62)
	r.mains = take("flare", mix([{t = [[0, 0.24, 0.63, 121, 119, 0.004, 6]]}, ticks(0.013, 0.14, 0.7, 2140, 9),
		blow(0.091, 0.1, 0.86, 6120, 108)]), 0.32)
	r.catch_fire = take("ignite", mix([blow(0, 0.14, 1.03, 2510, 79), sweep(0, 0.36, 1.01, 710, 4580, 0.29)]), 0.88)
	r.charred = take("burning", mix([{v = [[0, 0.55, 0.73, 190, 72, 0.64, 0.88, 0.13]]},
		sweep(0.12, 0.41, 0.64, 4700, 1300, 0.38)]))
	r.dragon_breath = take("flame", mix([{v = [[0.012, 0.56, 0.66, 92, 36, 0.9, 0.79, 0.3]]},
		sweep(0, 0.51, 1.5, 560, 5250, 0.22), {t = [[0.01, 0.38, 0.87, 145, 53, 0.04, 8]]},
		ticks(0.19, 0.38, 0.42, 1160, 15)]))
	r.ashes = take("hiss", mix([sweep(0, 0.32, 1, 770, 6730, 0.85), ring(0.246, 0.14, 0.37, 1709)]), 0.63)
	r.urn_full = take("casing", mix([blow(0, 0.086, 0.73, 3600, 195), ring(0, 0.51, 0.71, 680),
		ring(0.07, 0.62, 0.57, 1085)]), 0.37)
	r.clay_launch = take("lob", mix([blow(0, 0.14, 1.44, 2670, 54), ring(0, 0.36, 0.62, 348),
		sweep(0.027, 0.35, 0.88, 4820, 970)]))
	r.pottery = take("shatter", mix([blow(0, 0.14, 0.92, 4200, 115), ticks(0, 0.31, 0.68, 870, 21),
		ring(0, 0.28, 0.67, 670)]), 0.4)
	r.impale = take("rip", mix([blow(0, 0.139, 1.14, 5300, 72), ring(0, 0.19, 0.53, 935),
		{v = [[0.06, 0.28, 0.76, 108, 171, 0.86, 0.25, 0.8]]}, sweep(0.28, 0.24, 0.98, 630, 5590, 0.41),
		ticks(0.39, 0.18, 0.64, 1320, 10)]), 0.82)
	r.boards = take("splinter", mix([blow(0, 0.13, 1.21, 2470, 91), ring(0, 0.22, 0.81, 222),
		ticks(0, 0.16, 0.44, 780, 7)]))
	r.wick = take("ignite", mix([blow(0, 0.076, 0.84, 5270, 161), sweep(0.016, 0.23, 0.76, 1100, 7250)]), 0.66)
	r.fizzing = take("hiss", mix([sweep(0, 0.156, 0.9, 6100, 2870, 0.26), ticks(0, 0.064, 0.48, 3470, 5)]), 0.54)
	r.payout = take("swing", mix([sweep(0, 0.29, 0.75, 730, 6600, 0.48), ticks(0, 0.21, 0.36, 1570, 17, 0.19)]), 0.68)
	r.cable_snap = take("lock", mix([blow(0, 0.127, 0.97, 3120, 83), {t = [[0, 0.26, 0.49, 920, 250, 0.003, 21]]},
		ring(0.012, 0.36, 0.53, 521)]), 0.5)
	r.hauling = take("click", mix([blow(0, 0.063, 1, 2660, 162), ring(0.014, 0.093, 0.6, 927),
		ticks(0, 0.041, 0.68, 1380, 3)]))
	r.rope_slam = take("shoulder", mix([blow(0, 0.19, 1.2, 2800, 72), ticks(0, 0.11, 0.57, 915, 6)]))
	r.wrench = take("rip", mix([sweep(0, 0.21, 0.97, 780, 6500, 0.48), ticks(0.04, 0.18, 0.64, 1360, 7)]))
	r.saw_up = take("gears", mix([{t = [[0, 0.68, 0.45, 75, 567, 0.48, 1]]},
		{t = [[0, 0.593, 0.57, 153, 1139, 0.43, 1]]}, ticks(0.28, 0.29, 0.38, 1430, 17), sweep(0, 0.59, 0.64, 972, 4170)]), 0.6)
	r.shred = take("grind", mix([ticks(0, 0.077, 0.87, 1130, 7, 0.17), blow(0, 0.131, 0.93, 4600, 103),
		{t = [[0, 0.127, 0.6, 510, 171, 0.01, 18]]}]))
	r.grind_bone = take("crack", mix([blow(0, 0.082, 0.82, 2680, 128), ticks(0.012, 0.17, 0.68, 800, 10),
		ring(0, 0.154, 0.4, 479)]), 0.91)
	r.roots = take("dig", mix([sweep(0, 0.51, 0.85, 550, 3690, 0.19), blow(0.04, 0.21, 0.94, 2750, 69),
		ticks(0.073, 0.53, 0.57, 710, 18), ring(0.095, 0.64, 0.47, 213)]), 1.1)
	r.burden = take("strain", mix([sweep(0, 0.88, 0.51, 470, 1970, 0.45), ring(0.044, 0.93, 0.44, 172),
		{t = [[0.08, 0.8, 0.44, 136, 69, 0.26, 3]]}]))
	r.fling_stone = take("hurl", mix([blow(0, 0.18, 1.23, 2480, 53), sweep(0, 0.51, 1.17, 5800, 640),
		{t = [[0.013, 0.41, 0.56, 431, 72, 0.03, 7]]}]), 0.63)
	r.monument_hit = take("collision", mix([blow(0, 0.14, 1.31, 2500, 54), ticks(0.03, 0.19, 0.62, 910, 9)]))
	r.granite = take("wall_crash", mix([blow(0, 0.19, 1.32, 4470, 68), blow(0.064, 0.31, 0.9, 1920, 53),
		ticks(0.071, 0.48, 0.66, 920, 24)]))
	r.chain_out = take("rack", mix([sweep(0, 0.33, 0.8, 1170, 5380, 0.19), ticks(0, 0.39, 0.8, 1320, 21, 0.32),
		ring(0.017, 0.36, 0.44, 746)]), 0.47)
	r.catch_chain = take("palm", mix([blow(0, 0.061, 1.18, 2340, 142), ticks(0.018, 0.15, 0.69, 1330, 8),
		ring(0.038, 0.27, 0.56, 1030)]))
	r.blade_turn = take("swing", mix([sweep(0, 0.147, 0.94, 6130, 550, 0.36),
		{t = [[0.019, 0.128, 0.48, 786, 329, 0.04, 21]]}, ring(0.042, 0.128, 0.31, 1290)]))
	r.blade_hit = take("impact", mix([blow(0, 0.118, 1, 4120, 113), ring(0.008, 0.39, 0.68, 1360),
		ticks(0.034, 0.15, 0.49, 1690, 6)]))
	r.censer = take("steam", mix([ticks(0, 0.162, 0.75, 1480, 9), ring(0.03, 0.36, 0.58, 821),
		sweep(0.05, 0.38, 0.89, 1170, 5100, 0.27)]))
	r.brass_links = take("casing", mix([ticks(0, 0.094, 0.76, 1530, 5), ring(0.013, 0.21, 0.67, 998)]), 0.57)
	r.smoked = take("effort", mix([{v = [[0, 0.18, 0.87, 142, 55, 0.81, 0.84, 0.13]]},
		{v = [[0.213, 0.19, 0.81, 119, 67, 0.89, 0.8, 0.07]]}]))
	r.glaze = take("shatter", mix([sweep(0, 0.48, 0.87, 740, 6500, 0.65), {t = [[0.076, 0.37, 0.51, 973, 278, 0.05, 8]]},
		ticks(0.15, 0.4, 0.62, 2300, 16)]), 0.37)
	r.skid = take("step", mix([sweep(0, 0.19, 1, 1130, 6210, 0.47), {t = [[0.034, 0.14, 0.49, 1790, 570, 0.03, 12]]}]), 0.52)
	r.ice_fall = take("backfall", mix([blow(0, 0.142, 0.9, 1850, 64), blow(0.063, 0.17, 0.68, 3360, 122),
		ticks(0.033, 0.17, 0.53, 1600, 9)]))
	r.lightning.body.echo = [[0.167, 0.48], [0.394, 0.3], [0.754, 0.18]]
	r.damned.delay = 0.027

static func market(r: Dictionary) -> void:
	# Double points. A pair of hard edges, then the wobble of a coin on
	# stone. The two showers are thrown at different speeds by the pickup.
	r.coins = []
	for hz: int in [1741, 2293, 1937]:
		r.coins.append(take("coins", mix([ticks(0, 0.103, 0.65, 2460, 5), ring(0.003, 0.293, 1.18, hz),
			ring(0.046, 0.258, 0.81, hz * 1.42), ring(0.11, 0.262, 0.71, hz * 0.84),
			ring(0.144, 0.196, 0.44, hz * 0.86), ticks(0.183, 0.103, 0.47, 3120, 6)]), 0.81))
	# The teeth are the actual gear texture. A loaded shaft hums through
	# the casing at a fixed ratio to the teeth as the press speeds up.
	r.gears[0].shaft = true
	r.coffin_open = take("strain", mix([blow(0, 0.094, 0.87, 2300, 118), {t = [[0.012, 0.43, 0.53, 372, 175, 0.1, 7]]},
		ticks(0.02, 0.33, 0.42, 515, 8), sweep(0.12, 0.44, 0.65, 610, 2890, 0.34)]), 0.78)
	r.coffin_shut = take("thud", mix([blow(0, 0.15, 1.06, 2110, 61), ticks(0.017, 0.13, 0.56, 890, 5),
		ring(0.01, 0.3, 0.48, 184)]))
	r.blessing = take("wonder", mix([sweep(0, 0.32, 0.91, 480, 5500, 0.71), blow(0.23, 0.21, 0.98, 4130, 54),
		ring(0.22, 0.85, 0.67, 544), ring(0.231, 0.91, 0.47, 817), {v = [[0.22, 0.67, 0.39, 81, 95, 0.67, 0.26, 0.14]]}]), 0.51)
	r.redeal = take("coins", mix([ticks(0, 0.19, 0.68, 1310, 10), blow(0.17, 0.19, 1.2, 2400, 86),
		ring(0.183, 0.46, 0.6, 671)]), 0.67)
	r.bandolier = take("mag_in", mix([ticks(0, 0.2, 0.67, 1670, 14), blow(0.13, 0.088, 0.97, 2600, 158),
		blow(0.196, 0.12, 1.25, 3620, 84)]), 0.84)
	r.buy_gun = take("buy", mix([ticks(0, 0.124, 0.68, 1770, 6), blow(0.102, 0.087, 0.86, 3600, 185),
		blow(0.176, 0.12, 1.1, 2600, 91)]), 0.94)
	r.case_latch = take("lock", mix([blow(0, 0.073, 0.84, 4210, 184), sweep(0.04, 0.22, 0.66, 1720, 650),
		ticks(0.14, 0.091, 0.65, 1370, 4), blow(0.18, 0.114, 1, 2640, 84)]))
	r.install = hardware([steel(0, 0.94, 1521), steel(0.019, 1.27, 821), blow(0.019, 0.066, 1.17, 2130, 128),
		steel(0.033, 0.44, 1897)])
	r.unpack = take("mag_out", mix([sweep(0, 0.21, 0.91, 770, 3470, 0.18), ticks(0.056, 0.09, 0.36, 1480, 5)]), 0.47)
	r.lot = take("click", mix([blow(0, 0.042, 0.76, 4180, 279), ring(0, 0.077, 0.62, 1660),
		ring(0.021, 0.08, 0.59, 711), ticks(0.021, 0.053, 0.56, 2240, 3)]), 0.46)
	r.prize = take("buy", mix([blow(0, 0.13, 1, 3180, 94), ring(0, 0.42, 0.73, 1022), ticks(0.016, 0.124, 0.59, 2010, 5)]), 0.66)
	r.jackpot = take("wonder", mix([blow(0, 0.18, 1.07, 3480, 71), ticks(0.021, 0.64, 0.69, 2110, 24),
		ring(0, 0.99, 0.81, 580), ring(0.043, 0.86, 0.62, 1165), ring(0.11, 0.73, 0.51, 1740)]), 0.45)
	r.claim = take("clack", mix([blow(0, 0.086, 0.8, 2740, 186), sweep(0.04, 0.19, 0.67, 720, 3900),
		blow(0.116, 0.11, 1, 3600, 137)]), 0.69)
	# The glove damps the can. The foot scrapes over the ribs and catches the lip.
	r.can_tray = hardware([blow(0, 0.071, 0.95, 2860, 185), ring(0.002, 0.083, 0.73, 684),
		steel(0.012, 0.5, 1887), sweep(0.04, 0.185, 0.61, 670, 4280, 0.54),
		ticks(0.046, 0.152, 0.32, 1540, 13, 0.29), steel(0.201, 0.86, 1362),
		blow(0.207, 0.063, 0.63, 2610, 233), ring(0.212, 0.15, 0.67, 864), ring(0.213, 0.103, 0.46, 2591)])
	r.can_tab = take("click", mix([blow(0, 0.033, 0.89, 4840, 405), blow(0.041, 0.052, 1.31, 7900, 295),
		ring(0.04, 0.23, 0.66, 2740), sweep(0.048, 0.54, 1.15, 7900, 3400, 0.048), ticks(0.08, 0.43, 0.27, 2750, 19)]), 0.64)
	r.drink = take("plop", mix([{t = [[0, 0.062, 0.45, 201, 390, 0.021, 32]]},
		blow(0.047, 0.042, 0.54, 2830, 166), sweep(0.041, 0.104, 0.41, 1870, 3550, 0.48),
		{t = [[0.058, 0.109, 0.83, 184, 82, 0.019, 19]]}, ticks(0.083, 0.05, 0.19, 2200, 3)]), 0.43)
	r.last_drop = take("gurgle", mix([sweep(0, 0.123, 0.57, 3130, 510, 0.41),
		{t = [[0.02, 0.096, 0.69, 293, 86, 0.017, 28]]}, blow(0.075, 0.077, 0.62, 1470, 98),
		{t = [[0.123, 0.054, 0.38, 277, 426, 0.008, 58]]}]), 0.19)
	r.rush_soda = take("power", mix([sweep(0, 0.38, 0.74, 590, 4540, 0.4), {t = [[0.02, 0.42, 0.61, 163, 58, 0.017, 7]]},
		ring(0.037, 0.51, 0.55, 761)]), 0.41)
	r.crumple = take("crack", mix([ticks(0, 0.133, 0.91, 2230, 14), blow(0, 0.067, 1, 5160, 372),
		blow(0.066, 0.076, 0.88, 4580, 190), ring(0.042, 0.21, 0.48, 1750)]), 0.44)
	r.toss_can = take("swing", mix([sweep(0, 0.292, 1.32, 421, 2457, 0.57), sweep(0.073, 0.281, 1.05, 3201, 491, 0.39), ticks(0.092, 0.128, 1.12, 2879, 7),
		steel(0.132, 0.57, 2137), ring(0.163, 0.14, 0.24, 1237)]), 0.33)
	r.can_drop = take("casing", mix([blow(0, 0.072, 0.84, 4270, 231), ring(0, 0.21, 0.84, 1713),
		blow(0.082, 0.067, 0.6, 3710, 305), ring(0.127, 0.19, 0.51, 1320)]), 0.69)
	r.forge_open = take("steam", mix([blow(0, 0.18, 1, 2600, 86), sweep(0.063, 0.57, 0.76, 780, 5600, 0.34),
		ticks(0.14, 0.23, 0.42, 950, 8)]), 0.72)
	r.vise = take("lock", mix([ticks(0, 0.113, 0.69, 1040, 8), blow(0.097, 0.18, 1.26, 2560, 67),
		ring(0.106, 0.29, 0.63, 427)]))
	r.die_stamp = take("hammer", mix([blow(0, 0.22, 1.36, 4240, 52), ring(0, 0.43, 0.64, 386),
		ring(0.013, 0.39, 0.48, 749), ticks(0.053, 0.2, 0.52, 1470, 8)]))
	r.quench = take("steam", mix([sweep(0, 0.65, 1.23, 6830, 1170, 0.1), ticks(0.08, 0.43, 0.43, 2760, 17),
		ring(0.04, 0.56, 0.34, 2193)]), 0.72)
	r.return_gun = take("rack", mix([blow(0, 0.076, 0.94, 3700, 161), blow(0.117, 0.128, 1, 1960, 94),
		ring(0.12, 0.38, 0.71, 826)]))
	r.full_load = take("mag_in", mix([ticks(0, 0.33, 0.77, 1820, 22), blow(0.17, 0.071, 0.88, 3000, 164),
		blow(0.294, 0.17, 1.1, 3700, 81), ring(0.31, 0.28, 0.61, 910)]), 0.65)
	r.recovered = take("swing", mix([sweep(0, 0.58, 1.2, 4500, 620, 0.54), blow(0.47, 0.19, 1.07, 2270, 78)]), 0.82)

static func summon(r: Dictionary) -> void:
	r.judgement = take("hammer", mix([blow(0, 0.059, 0.7, 3610, 171), ring(0, 0.58, 0.76, 914),
		ring(0.002, 0.48, 0.57, 902), ring(0.01, 0.66, 0.58, 449)]), 0.23)
	r.sentence = take("chant", mix([{v = [[0, 0.9, 0.82, 62, 195, 0.52, 0.14, 0.79]]},
		{v = [[0.16, 0.74, 0.6, 214, 61, 0.41, 0.49, 0.12]]}, sweep(0.023, 0.88, 0.91, 610, 5390, 0.83)]), 0.51)
	r.pillar_down = take("thunder", mix([blow(0, 0.24, 1.39, 4600, 48), blow(0.037, 0.32, 1, 2100, 68),
		sweep(0.02, 0.74, 1.21, 7150, 461, 0.05), ring(0, 0.77, 0.41, 446), ticks(0.126, 0.66, 0.61, 1300, 21)]), 0.63)
	r.extinct = take("embers", mix([sweep(0, 0.53, 0.85, 5100, 370, 0.2), ticks(0, 0.48, 0.59, 1890, 18),
		{t = [[0.024, 0.38, 0.61, 475, 62, 0.009, 10]]}]))
	r.small_casket = take("lock", mix([blow(0, 0.102, 0.9, 1760, 107), {t = [[0.01, 0.52, 0.5, 133, 89, 0.1, 3]]},
		ring(0.018, 0.5, 0.61, 272), ticks(0.08, 0.24, 0.42, 792, 8)]))
	r.casket_skip = take("thud", mix([blow(0, 0.086, 1.1, 2310, 114), ring(0.01, 0.113, 0.33, 436)]), 0.64)
	r.plant_pit = take("slam", mix([blow(0, 0.23, 1.24, 2210, 46), blow(0.071, 0.17, 0.91, 2710, 93),
		ring(0, 0.37, 0.47, 218), ticks(0.091, 0.19, 0.65, 1330, 8)]), 0.74)
	r.let_out = take("pound", mix([blow(0, 0.11, 1.3, 1420, 81), ring(0, 0.17, 0.71, 148),
		{v = [[0.012, 0.16, 0.64, 72, 119, 0.48, 0.27, 0.89]]}]), 0.62)
	r.uncork = take("splinter", mix([blow(0, 0.13, 1.07, 3900, 74), sweep(0, 0.72, 0.81, 770, 5290, 0.15),
		{v = [[0.07, 0.89, 0.84, 133, 46, 0.43, 0.71, 0.11]]}, ring(0.045, 0.34, 0.59, 547)]), 0.61)
	r.pulled_under = take("scream", mix([{v = [[0.021, 0.74, 0.88, 251, 57, 0.41, 0.91, 0.12]]},
		sweep(0.15, 0.6, 0.69, 3350, 640, 0.31)]), 0.72)
	r.swallow_pit = take("chunk", mix([blow(0, 0.103, 1.28, 3330, 96),
		{v = [[0.03, 0.31, 0.66, 128, 39, 0.67, 0.77, 0.19]]}, ticks(0.043, 0.26, 0.51, 870, 11)]))
	r.snap_shut = take("slam", mix([blow(0, 0.21, 1.31, 4320, 62), ring(0.006, 0.32, 0.64, 184),
		ticks(0.018, 0.12, 0.71, 970, 6), {t = [[0.116, 0.38, 0.51, 84, 163, 0.26, 2]]}]))
	r.pit_burst = take("wreck", mix([blow(0, 0.31, 1.4, 3400, 51), sweep(0.022, 0.41, 0.97, 4240, 610, 0.07),
		ticks(0.003, 0.64, 0.76, 1120, 26), {v = [[0.074, 0.66, 0.68, 53, 139, 0.55, 0.28, 0.96]]},
		blow(0.22, 0.33, 0.86, 1700, 63)]))
	r.vortex = {rate = 16000, drive = 1.75, loud = 0.86, sustain = true, broken = true,
		n = [[0, 2.1, 0.87, 1910, 421, 107, 0.33, 0.2], [0.23, 1.76, 0.54, 420, 4100, 187, 1.0, 0.1]],
		v = [[0, 2.1, 0.46, 78, 41, 0.56, 0.33, 0.09], [0.18, 1.87, 0.26, 173, 98, 0.75, 0.12, 0.62]]}
	r.inferno = {rate = 16000, drive = 2.3, loud = 0.92, sustain = true,
		n = [[0, 1.83, 0.82, 4800, 1210, 175, 0.29, 0.18], [0, 1.83, 1.13, 640, 230, 67, 0.4, 0.13]],
		t = [[0.1, 1.6, 0.18, 83, 52, 0.5, 0.4]], m = [[0.4, 1.1, 0.19, 431, 1.7]]}
	r.pit_burst.body.echo = [[0.156, 0.32], [0.368, 0.14]]

# Four complete turns at 34 radians a second. Six rollers strike the feed cam
# per turn. The gears sing under load and the air pulses between the barrels.
static func barrels(rate: int) -> PackedFloat32Array:
	var count := roundi(rate * 4 * TAU / 34.0)
	var out := PackedFloat32Array()
	out.resize(count)
	var air := 0.0
	var low := 0.0
	for i in count:
		var shaft := 4 * TAU * i / count
		var cam := shaft * 6
		var phase := fmod(cam, TAU)
		var pressure := 1 + 0.14 * cos(shaft) + 0.09 * sin(3 * shaft)
		var hiss := randf_range(-1.0, 1.0)
		air += 0.47 * (hiss - air)
		low += 0.15 * (air - low)
		var roller := exp(-phase * 1.8) * (1.87 * hiss + 0.83 * sin(phase * 74))
		var link := fmod(phase + 4.2, TAU)
		roller += exp(-link * 2.3) * (1.57 * air + 0.68 * sin(link * 41))
		var knock := exp(-phase * 0.68) * sin(phase * 6.0)
		var teeth := 0.27 * sin(42 * cam + 0.69 * sin(shaft) + 0.94 * sin(2 * cam))
		teeth += 0.12 * sin(83 * cam + 0.86 * sin(3 * shaft)) + 0.15 * sin(23 * cam)
		var drive := 0.33 * sin(5 * cam + 0.46 * sin(shaft)) + 0.16 * sin(11 * cam)
		out[i] = tanh(pressure * (roller + knock + teeth + drive) + (air - low) * (0.82 + 0.55 * sin(cam)))
	return out

# Steel knuckles meet flesh first. The heavier the body, the longer the ram
# bears down before the stop hits and the plates kick back against the cab.
static func iron_knuckles(weight: float) -> Array:
	var blows := []
	for i in 3:
		var stop := 0.047 + 0.032 * weight + 0.004 * i
		var pitch := 1.0 - 0.035 * i
		var hit := take("hammer", mix([
			steel(0, 1.34, 1186 * pitch), blow(0.002, 0.068, 1.6, 5110, 164), ring(0.002, 0.276, 1.69, 369 * pitch),
			blow(0.006, 0.16, 1.79, 1220, 78), ticks(0.009, 0.06, 0.91, 1840, 6), sweep(0.015, 0.132, 0.77, 2480, 362, 0.12),
			ticks(0.018, 0.092, 0.66, 1051, 5), blow(0.026, 0.124, 0.86, 3905, 84),
			{t = [[0.005, 0.296 + 0.18 * weight, 1.59 + 0.39 * weight, 161, 57 - 14 * weight, 0.001, 12 - 4 * weight],
				[0.009, 0.184 + 0.154 * weight, 1.12, 366, 119, 0.002, 18 - 6 * weight]]},
			blow(stop, 0.18 + 0.2 * weight, 1.08 + 0.58 * weight, 780, 71 - 22 * weight), steel(stop, 1.31 + 0.97 * weight, 562 * pitch),
			ring(stop + 0.004, 0.19, 1.52 * weight, 346 * pitch), blow(stop + 0.022, 0.15, 1.39 * weight, 3480, 105),
			ring(stop, 0.26 + 0.23 * weight, 1.46, 204 - 22 * weight), sweep(stop + 0.017, 0.155 + 0.098 * weight, 0.61, 5482, 960, 0.08),
			ring(stop + 0.019, 0.21 + 0.16 * weight, 0.49 + 0.46 * weight, 432 * pitch),
			blow(stop + 0.087, 0.16 + 0.16 * weight, 0.32 + 0.54 * weight, 1340, 76),
			steel(stop + 0.088, 0.79 + 0.26 * weight, 784 * pitch), steel(stop + 0.122, 0.66 + 0.11 * weight, 1154 * pitch),
			ticks(stop + 0.127, 0.073 + 0.12 * weight, 0.29 + 0.25 * weight, 680, 5)]), 0.56, i)
		hit.body.drive = 2.68 + 2.65 * weight
		blows.append(hit)
	return blows

static func armor(r: Dictionary) -> void:
	r.flywheel = {machine = [12, 66, 203, 0.66]}
	r.barrel_catch = take("lock", mix([blow(0, 0.061, 1.24, 6820, 114),
		blow(0.014, 0.058, 0.92, 2940, 79), ring(0.016, 0.044, 0.45, 1063)]), 1.07)
	r.barrel_drive = {barrels = true}
	r.barrel_brake = take("clack", mix([sweep(0, 0.067, 1.19, 4230, 1330, 0.18),
		blow(0.028, 0.098, 1.18, 4270, 101), ring(0.036, 0.096, 0.53, 781)]), 1.03)
	r.drop_suit = take("wind", mix([sweep(0, 0.95, 1.2, 530, 6810, 0.88), {t = [[0, 0.946, 0.57, 211, 629, 0.8, 0.65]]},
		{t = [[0.056, 0.889, 0.72, 114, 46, 0.81, 0.44]]}]), 0.59)
	r.iron_land = take("slam", mix([blow(0, 0.231, 1.55, 4390, 48), blow(0.036, 0.31, 1.2, 1620, 55),
		ring(0.005, 0.67, 0.63, 163), ring(0.029, 0.47, 0.5, 443), ticks(0.041, 0.47, 0.53, 1230, 24),
		sweep(0.066, 0.79, 0.89, 3070, 414, 0.11)]), 0.84)
	r.flatten = take("chest", mix([blow(0, 0.18, 1.22, 3160, 57), ticks(0.027, 0.27, 0.83, 960, 17),
		ring(0.014, 0.24, 0.57, 261)]))
	r.hydraulic = take("steam", mix([blow(0, 0.12, 0.94, 3110, 94), sweep(0.024, 0.56, 0.96, 6710, 1740, 0.13),
		{t = [[0.053, 0.461, 0.45, 437, 113, 0.19, 4]]}]), 0.79)
	r.open_piston = take("rack", mix([blow(0, 0.087, 0.98, 2340, 123), ticks(0, 0.22, 0.64, 780, 10, 0.1),
		blow(0.24, 0.12, 0.83, 2700, 79)]))
	r.foothold = take("step", mix([blow(0, 0.106, 0.98, 2930, 96), ring(0.003, 0.28, 0.56, 442),
		ring(0.026, 0.21, 0.44, 822)]), 0.79)
	r.hatch_shut = take("slam", mix([blow(0, 0.19, 1.17, 3800, 64), blow(0.037, 0.18, 0.96, 1680, 53),
		ring(0.001, 0.41, 0.72, 193), sweep(0.06, 0.21, 0.67, 5900, 740)]))
	r.confined = take("pant", mix([{v = [[0, 0.48, 0.63, 112, 81, 0.97, 0.18, 0.32]]},
		sweep(0, 0.49, 0.86, 1180, 4100, 0.35)]), 0.54)
	r.bolt_lock = take("lock", mix([blow(0, 0.066, 1.24, 3670, 103), ticks(0.009, 0.078, 0.66, 1320, 5),
		ring(0.034, 0.15, 0.64, 581), blow(0.065, 0.087, 0.94, 2540, 91)]), 0.83)
	r.crank = take("gears", mix([blow(0, 0.114, 1.12, 1830, 83), {t = [[0, 0.62, 0.61, 41, 143, 0.24, 2]]},
		ticks(0.06, 0.49, 0.76, 641, 24, 0.1)]), 0.88)
	r.shutters = take("steam", mix([sweep(0, 0.29, 0.84, 840, 4910, 0.53), ticks(0, 0.231, 0.49, 788, 11),
		blow(0.243, 0.12, 1.15, 3720, 122)]), 0.44)
	r.online = take("power", mix([blow(0, 0.17, 0.96, 1650, 72), ring(0, 0.45, 0.49, 254),
		{t = [[0.014, 0.51, 0.44, 73, 151, 0.08, 4]]}, sweep(0, 0.42, 0.47, 5160, 617, 0.32)]), 0.54)
	r.release_seal = take("rack", mix([blow(0, 0.07, 1.16, 4390, 155), sweep(0.021, 0.4, 0.96, 6810, 1140, 0.11),
		ring(0.003, 0.25, 0.54, 287)]))
	r.jets = take("ignite", mix([blow(0, 0.23, 1.21, 3740, 57), sweep(0.013, 0.49, 1.18, 680, 5200, 0.43)]))
	r.jet_roar = take("flame", mix([sweep(0, 0.47, 1.2, 4830, 710, 0.13), {t = [[0.006, 0.48, 0.86, 151, 48, 0.024, 7]]}]), 0.58)
	r.booster = take("ignite", mix([blow(0, 0.097, 1.18, 5140, 132), ticks(0.009, 0.265, 0.45, 830, 10),
		sweep(0.003, 0.35, 1.03, 4810, 810, 0.08)]), 0.65)
	r.thrust = take("hurl", mix([{t = [[0, 0.32, 0.67, 218, 65, 0.039, 5]]}, sweep(0, 0.41, 0.9, 850, 3470, 0.52)]))
	r.bulldoze = take("collision", mix([blow(0, 0.155, 1.21, 2240, 74), ticks(0, 0.19, 0.61, 830, 8)]))
	r.iron_wall = take("wall_crash", mix([blow(0, 0.198, 1.32, 4660, 59), ticks(0.026, 0.33, 0.77, 1130, 13),
		ring(0, 0.33, 0.68, 319)]), 0.86)
	r.gravel = take("debris", mix([ticks(0, 0.52, 0.61, 820, 19), blow(0.27, 0.13, 0.73, 2820, 141)]))
	r.foot_piston = take("stomp", mix([blow(0, 0.179, 1.26, 1760, 52), ring(0.003, 0.33, 0.91, 206),
		sweep(0.072, 0.29, 0.91, 7320, 1390, 0.28), blow(0.127, 0.094, 0.77, 3490, 144), ticks(0.112, 0.086, 0.52, 1100, 6)]), 0.39)
	r.heavy_round = take("impact", mix([blow(0, 0.113, 1.07, 4510, 82), ticks(0.017, 0.15, 0.57, 1790, 7)]))
	r.gatling = take("gun_minigun", mix([blow(0, 0.066, 1.13, 4720, 89), blow(0.021, 0.093, 0.95, 1850, 63),
		ticks(0.023, 0.043, 0.58, 1460, 4), ring(0.011, 0.084, 0.41, 421), sweep(0.014, 0.198, 0.59, 2380, 481, 0.06)]), 1.28)
	r.vent_gun = take("steam", mix([blow(0, 0.09, 1.11, 3160, 109), sweep(0.016, 0.94, 1.21, 7120, 971, 0.07),
		{t = [[0.04, 0.71, 0.52, 718, 59, 0.01, 5]]}, ticks(0.053, 0.46, 0.64, 1210, 17)]), 0.81)
	r.cock_fist = take("rack", mix([blow(0, 0.06, 0.84, 3760, 127), ticks(0.006, 0.127, 0.58, 729, 8),
		ring(0.017, 0.22, 0.57, 399)]))
	r.piston = take("swing", mix([blow(0, 0.103, 0.9, 2330, 85), sweep(0.004, 0.166, 1.03, 941, 6010, 0.49)]), 0.63)
	r.hammer_blow = iron_knuckles(0.0)
	r.hammer_drive = iron_knuckles(0.5)
	r.hammer_crush = iron_knuckles(1.0)
	r.claw_lock = take("grasp", mix([blow(0, 0.088, 1.04, 3100, 117), ring(0.005, 0.18, 0.57, 722),
		ticks(0, 0.07, 0.63, 1440, 5)]))
	r.squeeze = take("strain", mix([{t = [[0, 0.31, 0.47, 215, 399, 0.12, 5]]}, ticks(0.016, 0.27, 0.78, 810, 14),
		sweep(0.021, 0.28, 0.58, 4830, 1210, 0.26)]), 0.54)
	r.sling = take("hurl", mix([blow(0, 0.124, 0.89, 3030, 94), sweep(0, 0.28, 1.03, 4340, 687, 0.29),
		ring(0.031, 0.21, 0.56, 416)]), 0.81)
	r.hull_hit = take("impact", mix([blow(0, 0.156, 1.12, 1760, 72), ring(0, 0.23, 0.78, 193),
		ring(0.013, 0.24, 0.42, 379)]))
	r.rocked = take("wall_crash", mix([blow(0, 0.27, 1.21, 2270, 49), ticks(0.023, 0.47, 0.63, 979, 17),
		ring(0, 0.46, 0.69, 174)]))
	r.alarm = take("click", mix([{t = [[0, 0.131, 0.62, 496, 452, 0.006, 13]]},
		{t = [[0.007, 0.122, 0.33, 928, 905, 0.009, 11]]}, blow(0, 0.044, 0.54, 2440, 192)]), 0.23)
	r.meltdown = take("flame", mix([sweep(0, 1.22, 0.83, 780, 4970, 0.67), ticks(0, 1.13, 0.54, 478, 29),
		{t = [[0.02, 1.19, 0.53, 96, 219, 0.16, 2]]}, ring(0.07, 0.67, 0.47, 234)]), 0.6)
	r.ejector = take("blast", mix([blow(0, 0.138, 1.29, 6180, 82), blow(0.044, 0.21, 0.81, 2110, 72),
		ticks(0.006, 0.169, 0.61, 1290, 9)]))
	r.escape_air = take("wind", mix([sweep(0, 0.712, 0.91, 5400, 810, 0.25), {t = [[0, 0.43, 0.47, 517, 72, 0.064, 6]]}]))
	r.core_burst = take("boom", mix([blow(0, 0.26, 1.4, 4860, 46), blow(0.044, 0.43, 1.2, 1230, 38),
		sweep(0.04, 1.12, 1.17, 3110, 467, 0.086), {t = [[0, 0.68, 1, 151, 34, 0.003, 7]]}]), 0.78)
	r.plate_rain = take("wreck", mix([ring(0, 0.62, 0.7, 268), ticks(0.017, 0.92, 0.78, 1180, 34),
		blow(0.17, 0.17, 1, 2380, 74), blow(0.37, 0.12, 0.7, 4130, 184), ring(0.374, 0.42, 0.61, 665)]))
	r.plate_rain.delay = 0.127
	r.core_burst.body.echo = [[0.153, 0.49], [0.348, 0.23]]

static func shockwave(r: Dictionary) -> void:
	r.flinch = take("pant", mix([sweep(0, 0.26, 0.84, 710, 4870, 0.41),
		{v = [[0.023, 0.223, 0.58, 78, 166, 0.92, 0.07, 0.41]]}]), 0.4)
	r.sleeve = take("swing", mix([sweep(0, 0.54, 0.8, 616, 3100, 0.37), ticks(0.074, 0.18, 0.21, 810, 4)]), 0.45)
	r.forewarning = take("strain", mix([{t = [[0, 2.33, 0.56, 41, 68, 1.83, 0.39]]},
		sweep(0, 2.24, 0.74, 170, 813, 0.79), ticks(0.613, 0.41, 0.31, 1120, 3), ticks(1.244, 0.19, 0.42, 570, 3),
		ticks(1.677, 0.52, 0.33, 910, 8), ring(1.42, 0.69, 0.42, 287)]), 0.1)
	r.vacancy = take("pant", mix([sweep(0, 0.438, 1.39, 680, 6160, 0.81), sweep(0.043, 0.34, 0.78, 6100, 1810, 0.74),
		{t = [[0, 0.45, 0.26, 69, 36, 0.32, 0.94]]}]), 0.21)
	r.backdraft = take("wind", mix([sweep(0, 1.74, 1.04, 710, 4610, 0.39), ticks(0.36, 1.09, 0.3, 1630, 23),
		{t = [[0.17, 1.37, 0.6, 108, 44, 0.32, 2]]}]), 0.39)
	r.ragged = take("pant", mix([sweep(0, 0.49, 0.92, 4510, 849, 0.32),
		{v = [[0.04, 0.38, 0.73, 96, 62, 0.82, 0.29, 0.04]]}]), 0.73)
	r.struggle_up = take("effort", mix([{v = [[0, 0.67, 0.81, 78, 118, 0.49, 0.19, 0.08]]},
		sweep(0.083, 0.56, 0.62, 3710, 1940, 0.81)]), 0.89)
	r.collapse = take("backfall", mix([blow(0, 0.14, 1.16, 1430, 72),
		{v = [[0.011, 0.31, 0.84, 153, 55, 0.49, 0.38, 0.06]]}, sweep(0.035, 0.24, 0.74, 5200, 1180, 0.23)]), 0.77)
	r.find_gun = take("rack", mix([sweep(0, 0.19, 0.85, 720, 3950, 0.34), blow(0.096, 0.082, 0.84, 3450, 152),
		ring(0.081, 0.176, 0.45, 876)]), 0.59)
	r.push_up = take("palm", mix([sweep(0, 0.34, 0.81, 2750, 830, 0.24),
		{v = [[0.078, 0.45, 0.63, 113, 58, 0.78, 0.08, 0.24]]}]), 0.55)
	r.cough = take("rasp", mix([{v = [[0, 0.246, 1.12, 197, 57, 0.57, 0.69, 0.03]]},
		sweep(0, 0.194, 0.91, 7000, 1310, 0.13), blow(0.024, 0.078, 0.46, 2460, 116), ticks(0.022, 0.116, 0.28, 1360, 7)]), 0.39)
	r.cough_blood = take("gurgle", mix([{v = [[0, 0.26, 0.94, 135, 64, 0.71, 0.64, 0.18]]},
		sweep(0, 0.19, 1, 4850, 570, 0.11), ticks(0.048, 0.2, 0.52, 1170, 13),
		{v = [[0.2, 0.33, 0.62, 91, 51, 0.9, 0.33, 0.06]]}]), 0.43)
	r.blood_drop = take("plop", mix([blow(0, 0.035, 0.91, 4390, 343), ticks(0.011, 0.053, 0.48, 1480, 3)]), 0.61)
	r.stand_up = take("effort", mix([{v = [[0, 0.72, 0.62, 82, 136, 0.78, 0.31, 0.55]]},
		sweep(0, 0.73, 0.83, 1020, 4980, 0.53), sweep(0.73, 0.41, 0.52, 4390, 780, 0.13)]), 0.44)
	r.boot_catch = take("step", mix([blow(0, 0.125, 1.23, 2350, 67), sweep(0.067, 0.25, 0.89, 3340, 1360, 0.18),
		ticks(0.094, 0.129, 0.57, 970, 6)]))
	r.aftershock = take("strain", mix([blow(0, 0.34, 1.03, 1040, 48), ring(0, 0.79, 0.61, 137),
		sweep(0.011, 1.17, 0.84, 410, 1170, 0.49), {t = [[0.035, 0.94, 0.67, 185, 64, 0.19, 2]]},
		ticks(0.18, 0.72, 0.54, 763, 17)]), 0.7)
	r.slab = take("topple", mix([blow(0, 0.27, 1.25, 2350, 51), blow(0.089, 0.19, 0.78, 1870, 76),
		ticks(0.023, 0.49, 0.59, 930, 17)]))
	r.duct = take("wreck", mix([blow(0, 0.21, 1.12, 1980, 56), ring(0, 0.58, 0.66, 142), ring(0.087, 0.34, 0.63, 291),
		blow(0.17, 0.15, 0.69, 2650, 96)]), 0.51)
	r.rebar = take("debris", mix([blow(0, 0.21, 1.29, 3660, 64), ticks(0, 0.33, 0.69, 650, 12), ring(0, 0.51, 0.7, 471),
		ring(0.16, 0.32, 0.55, 849)]))

static func attacks(r: Dictionary) -> void:
	r.refrain = take("chant", mix([{v = [[0, 0.59, 0.81, 169, 63, 0.76, 0.58, 0.05]]},
		{v = [[0.23, 0.53, 0.62, 88, 157, 0.47, 0.13, 0.59]]}, ring(0.18, 0.47, 0.38, 553)]), 0.38)
	r.wake_dead = take("invoke", mix([{v = [[0, 0.67, 0.81, 43, 117, 0.52, 0.04, 0.71]]},
		{v = [[0.12, 0.76, 0.68, 64, 159, 0.46, 0.12, 0.49]]}, sweep(0.053, 0.36, 0.58, 4570, 1100, 0.24)]), 0.47)
	r.steel_leap = take("hoist", mix([blow(0, 0.18, 1.21, 2190, 72), sweep(0.04, 0.53, 0.94, 770, 4180, 0.3),
		{v = [[0.04, 0.59, 0.77, 68, 134, 0.54, 0.12, 0.91]]}, ring(0.061, 0.42, 0.48, 202)]), 0.53)
	r.street_quake = take("wreck", mix([blow(0, 0.37, 1.43, 1240, 44), ring(0.03, 0.71, 0.6, 142),
		ticks(0.09, 0.67, 0.58, 690, 19), sweep(0.06, 1.17, 0.99, 1270, 280)]), 0.74)
	r.from_below = take("pound", mix([blow(0, 0.15, 1.1, 1720, 67), blow(0.046, 0.27, 0.89, 610, 48),
		ticks(0.046, 0.34, 0.55, 646, 7)]), 0.82)
	r.disappear = take("scream", mix([{v = [[0.004, 0.51, 0.9, 238, 54, 0.56, 0.96, 0.12]]},
		blow(0.14, 0.29, 1.07, 3560, 58), ticks(0.16, 0.39, 0.73, 1260, 24)]), 0.97)
	r.claw_stone = take("slam", mix([blow(0, 0.17, 1.21, 3100, 74), ticks(0.054, 0.29, 0.64, 690, 9),
		sweep(0, 0.28, 0.78, 4750, 1080, 0.17)]))
	r.bull_snort = take("rasp", mix([{v = [[0, 0.38, 0.86, 53, 97, 0.81, 0.31, 0.13]]},
		sweep(0.01, 0.39, 1.1, 3690, 710, 0.09), {v = [[0.41, 0.27, 0.7, 127, 67, 0.72, 0.4, 0.07]]}]), 0.9)
	r.whip_rage = take("effort", mix([{v = [[0, 0.39, 0.73, 67, 112, 0.52, 0.21, 0.81]]},
		{v = [[0.07, 0.42, 0.62, 154, 76, 0.57, 0.87, 0.22]]}, sweep(0.024, 0.36, 0.63, 3300, 710, 0.28)]), 0.65)
	r.rip_down = take("collision", mix([blow(0, 0.19, 1.01, 3750, 62), sweep(0.03, 0.21, 0.77, 3110, 620),
		ticks(0.035, 0.22, 0.67, 860, 11)]), 0.8)
	r.butcher_end = take("chest", mix([blow(0, 0.25, 1.28, 3210, 54), ticks(0.036, 0.52, 0.79, 880, 21),
		{v = [[0.018, 0.81, 0.73, 136, 42, 0.49, 0.73, 0.07]]}, {v = [[0.152, 0.94, 0.58, 71, 37, 0.78, 0.41, 0.05]]},
		ring(0.16, 0.83, 0.43, 216)]), 0.83)
	r.brood_turn = take("squirm", mix([{v = [[0, 0.27, 0.67, 243, 89, 0.52, 0.01, 0.31]]},
		ticks(0.02, 0.24, 0.62, 862, 7), blow(0.137, 0.097, 0.63, 1810, 103)]), 0.77)
	r.knee_break = take("crack", mix([blow(0, 0.121, 1.18, 2110, 82), ticks(0.03, 0.126, 0.64, 910, 6),
		sweep(0.077, 0.29, 0.68, 4430, 930, 0.11)]), 1.12)
	r.crawls = take("rasp", mix([{v = [[0, 0.34, 0.91, 62, 117, 0.73, 0.11, 0.49]]},
		sweep(0.05, 0.36, 0.63, 1780, 5400, 0.25)]), 0.76)
	r.ice_slide = take("shatter", mix([sweep(0, 0.64, 0.9, 3700, 930, 0.18),
		{t = [[0.03, 0.39, 0.42, 1210, 448, 0.04, 8]]}, ticks(0.054, 0.42, 0.43, 2310, 15)]), 0.37)
	r.brittle = take("shatter", mix([blow(0, 0.12, 1.23, 5910, 94), ring(0.018, 0.24, 0.46, 1740),
		ticks(0.021, 0.26, 0.69, 2290, 11)]), 0.86)
	r.retch = take("gurgle", mix([{v = [[0, 0.65, 0.82, 74, 158, 0.54, 0.02, 0.33]]},
		{v = [[0.42, 0.39, 0.62, 202, 91, 0.72, 0.26, 0.05]]}, ticks(0.176, 0.48, 0.45, 870, 14)]), 1.21)
	r.belly_hand = take("rasp", mix([sweep(0, 0.32, 0.79, 420, 3990, 0.73),
		{v = [[0.02, 0.33, 0.72, 94, 167, 0.67, 0.16, 0.64]]}]), 0.85)
	r.choke_back = take("gurgle", mix([{v = [[0, 0.27, 0.91, 111, 43, 0.63, 0.53, 0.03]]}, blow(0, 0.08, 1, 3250, 111),
		ticks(0.012, 0.26, 0.71, 1170, 10)]), 0.84)
	r.dig_out = take("rip", mix([{v = [[0, 0.31, 0.77, 157, 73, 0.44, 0.87, 0.16]]}, ticks(0.024, 0.26, 0.81, 1180, 13)]), 0.93)
	r.acid_meat = take("acid", mix([blow(0, 0.117, 1.08, 3200, 69), sweep(0.028, 0.58, 0.76, 5830, 2300, 0.18),
		ticks(0.038, 0.22, 0.7, 1310, 11)]), 0.76)
	r.wrath = take("shriek", mix([{v = [[0, 0.56, 0.91, 143, 72, 0.47, 0.11, 0.84]]},
		{v = [[0.046, 0.41, 0.7, 77, 136, 0.54, 0.49, 0.16]]}]), 0.76)
	r.procession = take("chant", mix([{v = [[0, 0.34, 0.77, 92, 126, 0.61, 0.07, 0.57]]},
		{v = [[0.31, 0.63, 0.71, 106, 59, 0.45, 0.59, 0.1]]}, {v = [[0.41, 0.54, 0.51, 163, 91, 0.65, 0.65, 0.08]]},
		ring(0.06, 0.84, 0.27, 417)]), 0.87)
	r.dirge = take("invoke", mix([{v = [[0, 0.71, 0.73, 131, 66, 0.44, 0.86, 0.14]]},
		{v = [[0.13, 0.64, 0.62, 74, 44, 0.64, 0.45, 0.1]]}, sweep(0.72, 0.31, 0.74, 790, 4700, 0.81)]), 0.64)
	r.unearth = take("invoke", mix([blow(0, 0.24, 0.87, 1140, 56),
		{v = [[0.031, 0.62, 0.73, 47, 153, 0.42, 0.02, 0.98]]}, ring(0.057, 0.69, 0.47, 516)]))
	r.restart_lung = take("reborn", mix([blow(0, 0.13, 1.05, 1820, 67),
		{v = [[0.012, 0.52, 0.79, 53, 148, 0.61, 0.05, 0.76]]}, sweep(0.017, 0.41, 0.92, 730, 5170, 0.77),
		{v = [[0.43, 0.48, 0.74, 116, 51, 0.72, 0.86, 0.06]]}]))
	r.pounce = take("snarl", mix([{v = [[0, 0.141, 0.84, 184, 71, 0.57, 0.73, 0.05]]},
		{v = [[0.127, 0.29, 0.83, 214, 104, 0.61, 0.91, 0.23]]}]), 0.81)
	r.spasm = take("gurgle", mix([{v = [[0, 0.28, 0.91, 161, 62, 0.58, 0.61, 0.14]]},
		sweep(0, 0.26, 0.65, 4210, 870, 0.15)]))
	r.twins = take("snarl", mix([{v = [[0, 0.43, 0.85, 109, 61, 0.55, 0.71, 0.25]]},
		{v = [[0.078, 0.27, 0.71, 312, 141, 0.46, 0.26, 0.81]]}]), 0.64)
	r.hex = take("chant", mix([{v = [[0, 0.33, 0.83, 109, 184, 0.48, 0.14, 0.64]]}, sweep(0.09, 0.24, 0.51, 4400, 840)]))
	r.curse_bite = take("invoke", mix([{v = [[0, 0.41, 0.83, 125, 49, 0.41, 0.64, 0.16]]}, ring(0.07, 0.34, 0.31, 419)]))
	r.heavy_swing = take("effort", mix([{v = [[0, 0.49, 0.81, 91, 47, 0.51, 0.67, 0.03]]},
		sweep(0.02, 0.34, 0.76, 1890, 3760, 0.65)]), 0.91)
	r.shoulder_charge = take("roar", mix([{v = [[0, 0.53, 0.87, 57, 118, 0.47, 0.13, 0.89]]},
		{v = [[0.024, 0.47, 0.65, 91, 47, 0.56, 0.86, 0.41]]}, ring(0.057, 0.43, 0.32, 231)]), 0.75)
	r.belch = take("gurgle", mix([{v = [[0, 0.43, 0.77, 142, 41, 0.54, 0.13, 0.82]]},
		{t = [[0.013, 0.36, 0.36, 174, 62, 0.02, 7]]}]), 0.92)
	r.grit = take("splinter", mix([sweep(0, 0.37, 0.85, 3970, 531, 0.28),
		{v = [[0, 0.43, 0.84, 121, 65, 0.71, 0.19, 0.82]]}]), 0.5)

static func awakening(r: Dictionary) -> void:
	r.buried_fist = take("pound", mix([blow(0, 0.24, 1.3, 990, 47), ring(0.014, 0.69, 0.7, 124),
		blow(0.074, 0.16, 0.82, 2370, 78), ticks(0.032, 0.29, 0.63, 680, 11)]), 0.74)
	r.stone_lid = take("wreck", mix([blow(0, 0.31, 1.18, 2670, 53), ticks(0.012, 0.71, 0.72, 920, 23),
		ring(0.032, 0.46, 0.53, 241), sweep(0.076, 0.78, 0.87, 3010, 516, 0.15)]), 0.96)
	r.emerge = take("slam", mix([blow(0, 0.25, 1.21, 2900, 61), ticks(0.018, 0.38, 0.69, 730, 11),
		ring(0, 0.56, 0.52, 186)]), 0.79)
	r.unchained = take("roar", mix([{v = [[0, 0.67, 0.82, 57, 138, 0.42, 0.12, 0.96]]},
		{v = [[0.28, 0.69, 0.6, 123, 52, 0.54, 0.71, 0.16]]}, ring(0.047, 0.89, 0.51, 274)]), 0.92)
	r.heart_stops = take("kill", mix([blow(0, 0.16, 1.41, 1480, 51), blow(0.13, 0.25, 1.11, 940, 45),
		ticks(0.056, 0.39, 0.67, 1290, 16), {v = [[0.14, 0.65, 0.54, 91, 47, 0.67, 0.51, 0.06]]}]), 0.43)
	r.last_roar = take("scream", mix([{v = [[0, 1.1, 0.8, 119, 38, 0.43, 0.94, 0.03]]},
		{v = [[0.052, 0.94, 0.64, 167, 53, 0.63, 0.81, 0.11]]}, sweep(0.28, 0.78, 0.63, 4100, 530)]), 0.43)
	r.limbs_rain = take("plop", mix([sweep(0, 0.21, 0.73, 930, 4210, 0.24), blow(0.04, 0.091, 0.9, 2970, 97),
		ticks(0.04, 0.15, 0.63, 1400, 8)]), 0.72)
	r.choir_sheds = take("rip", mix([{v = [[0, 0.64, 0.76, 277, 83, 0.41, 0.62, 0.11]]},
		{v = [[0.083, 0.41, 0.72, 108, 205, 0.67, 0.19, 0.84]]}, ticks(0.02, 0.32, 0.61, 1220, 14)]), 0.97)
	r.windup_teeth = take("grind", mix([sweep(0, 0.34, 0.92, 1380, 5720, 0.63), ticks(0.003, 0.31, 0.86, 1770, 17, 0.24),
		{v = [[0.042, 0.27, 0.61, 148, 294, 0.47, 0.13, 0.62]]}]), 0.72)
	r.birth_pain = take("squirm", mix([{v = [[0, 0.22, 0.75, 171, 85, 0.68, 0.37, 0.07]]},
		ticks(0.031, 0.2, 0.78, 1100, 12)]), 0.92)

static func company(r: Dictionary) -> void:
	r.lost_line = take("strain", mix([{t = [[0, 0.66, 0.63, 184, 42, 0.026, 4]]},
		sweep(0.018, 0.53, 0.87, 3070, 430, 0.08), ticks(0.29, 0.19, 0.61, 1270, 7)]), 0.3)
	r.back_in = take("lock", mix([blow(0, 0.077, 0.98, 3310, 125), {t = [[0, 0.43, 0.57, 72, 164, 0.12, 4]]},
		ring(0, 0.52, 0.51, 549)]), 0.63)
	r.comes_in = take("clack", mix([blow(0, 0.11, 0.75, 2400, 124), sweep(0.027, 0.39, 0.62, 800, 2610, 0.32),
		blow(0.24, 0.26, 0.94, 1320, 68), ring(0.22, 0.51, 0.41, 246)]), 0.53)
	r.leaves_room = take("thud", mix([sweep(0, 0.17, 0.64, 1880, 520), blow(0.096, 0.24, 1.15, 1680, 54),
		ticks(0.124, 0.17, 0.5, 690, 5), ring(0.11, 0.44, 0.53, 201)]), 0.62)
	r.all_down = take("die", mix([blow(0, 0.29, 1.3, 1420, 52), ring(0, 1.42, 0.63, 177), ring(0.02, 1.64, 0.41, 181),
		{v = [[0.07, 1.36, 0.53, 98, 45, 0.51, 0.47, 0.07]]}, sweep(0.39, 1.16, 0.48, 2100, 520)]), 0.87)
	r.mate_down = take("hurt", mix([{v = [[0, 0.44, 0.87, 164, 95, 0.49, 0.29, 0.97]]},
		{v = [[0.23, 0.38, 0.76, 116, 55, 0.66, 0.86, 0.09]]}, blow(0.37, 0.23, 1.04, 2030, 73),
		ticks(0.38, 0.23, 0.48, 1150, 7)]), 0.71)
	r.mate_up = take("effort", mix([{v = [[0, 0.51, 0.81, 74, 126, 0.77, 0.12, 0.47]]},
		ticks(0.044, 0.26, 0.49, 1000, 7), blow(0.17, 0.1, 0.9, 2560, 97)]))
	r.cloth_grab = take("shoulder", mix([sweep(0, 0.25, 1.02, 930, 4930, 0.74), blow(0.161, 0.085, 0.94, 2560, 141),
		ticks(0.139, 0.081, 0.47, 1870, 4)]), 0.41)
	r.pull_strap = take("mag_out", mix([ticks(0, 0.24, 0.68, 1530, 7), sweep(0, 0.34, 0.71, 830, 4640, 0.27),
		blow(0.243, 0.11, 0.94, 2300, 119)]), 0.6)
	r.lift_mate = take("effort", mix([sweep(0, 0.41, 0.78, 3630, 790),
		{v = [[0.026, 0.43, 0.73, 86, 114, 0.63, 0.18, 0.47]]}, blow(0.37, 0.124, 0.82, 3170, 94)]), 0.79)
	r.gear_slam = take("collision", mix([blow(0, 0.171, 1.37, 2650, 56), ticks(0.021, 0.16, 0.74, 1680, 8),
		ring(0.056, 0.24, 0.52, 517), {v = [[0.041, 0.28, 0.69, 146, 59, 0.6, 0.7, 0.05]]}]))
	r.floored = take("backfall", mix([blow(0, 0.19, 1.21, 3420, 53), sweep(0.056, 0.33, 0.84, 5100, 760, 0.17),
		ticks(0.067, 0.23, 0.52, 1770, 7)]), 0.64)
	r.spring_up = take("effort", mix([{v = [[0, 0.27, 0.74, 78, 131, 0.69, 0.09, 0.44]]},
		blow(0.137, 0.11, 0.83, 2120, 143)]), 0.82)
	r.barge = take("shoulder", mix([blow(0, 0.323, 1.35, 1221, 83), blow(0.039, 0.251, 1.42, 931, 52), ring(0.019, 0.251, 0.93, 113),
		sweep(0.061, 0.249, 1.03, 1511, 139, 0.16), ticks(0.112, 0.106, 0.77, 877, 6)]), 0.51)
	r.out_cold = take("kneel", mix([blow(0, 0.147, 1.21, 2110, 68), blow(0.057, 0.24, 1.07, 970, 43),
		ticks(0.053, 0.27, 0.56, 1110, 8)]))
	r.on_back = take("pant", mix([sweep(0, 0.33, 0.71, 680, 4120, 0.76),
		{v = [[0.041, 0.27, 0.58, 86, 113, 0.87, 0.14, 0.39]]}, {v = [[0.42, 0.49, 0.69, 95, 64, 0.86, 0.47, 0.09]]},
		sweep(0.4, 0.52, 0.71, 3880, 760, 0.21)]), 0.62)
	r.wounded = take("rip", mix([blow(0, 0.127, 1.3, 4010, 88), ticks(0.021, 0.14, 0.73, 1150, 10)]), 0.91)
	r.gut_punch = take("shoulder", mix([blow(0, 0.14, 1.32, 3690, 65), blow(0.026, 0.147, 0.96, 1830, 77),
		ticks(0.017, 0.13, 0.59, 1070, 6)]), 0.73)
	r.pain = take("hurt", mix([{v = [[0.016, 0.24, 0.77, 149, 73, 0.62, 0.67, 0.05]]},
		sweep(0.029, 0.21, 0.61, 5200, 870, 0.06)]), 0.79)
	r.winded_hit = take("hurt", mix([{v = [[0.024, 0.35, 0.92, 184, 61, 0.57, 0.74, 0.05]]},
		sweep(0.046, 0.37, 0.72, 3570, 570, 0.09), {v = [[0.391, 0.28, 0.44, 73, 113, 0.83, 0.13, 0.47]]}]), 0.62)
	r.comes_in.body.echo = [[0.184, 0.34], [0.46, 0.16]]
	r.leaves_room.body.echo = [[0.163, 0.48], [0.39, 0.19]]

static func offshore(r: Dictionary) -> void:
	# The boot is the same. The mesh bows under the boot, then the clips chatter.
	r.deck = []
	for hz: int in [581, 737, 495]:
		r.deck.append(take("clack", mix([blow(0, 0.079, 1.16, 2440, 115), ring(0.008, 0.24, 0.83, hz),
			ring(0.014, 0.211, 0.53, hz * 2.7), ticks(0.033, 0.094, 0.62, 1830, 4)]), 0.45))
	# From underneath you hear the frame buckle. From above, the loose clips.
	r.bridge_step = take("pound", mix([blow(0, 0.19, 1.25, 1250, 67), ring(0.002, 0.39, 1.13, 281),
		ring(0.052, 0.35, 0.74, 479), ticks(0.073, 0.11, 0.47, 730, 4)]), 0.51)
	r.underfoot = take("casing", mix([ticks(0, 0.123, 1.26, 2080, 5), blow(0.004, 0.115, 0.98, 5200, 133),
		ring(0.041, 0.28, 0.88, 1370), ring(0.067, 0.296, 0.71, 1839)]), 0.41)
	r.stay = take("strain", mix([sweep(0, 1.56, 0.86, 300, 1970, 0.73), ticks(0.43, 0.83, 0.39, 825, 14),
		{t = [[0, 1.14, 0.29, 162, 185, 0.73, 0.41], [0.47, 0.85, 0.17, 512, 390, 0.51, 0.71]]},
		blow(1.26, 0.25, 1.05, 1320, 74), ring(1.28, 0.77, 0.62, 347)]), 0.48)
	r.drill_pipe = {machine = [8, 61, 316, 0.73]}
	r.gas_jet = {rate = 16000, sustain = true, drive = 1.51, loud = 0.84,
		n = [[0, 2.63, 1.13, 1290, 690, 154, 0.32, 0.12], [0, 2.63, 0.54, 5060, 3900, 2070, 0.56, 0.23],
			[0.27, 1.08, 0.48, 540, 2330, 174, 0.57, 0.4]]}

static func contact(r: Dictionary) -> void:
	r.hook_link = take("gears", mix([blow(0, 0.048, 0.89, 1430, 111), ring(0.006, 0.112, 1.18, 1760),
		ring(0.024, 0.112, 0.84, 878), sweep(0.027, 0.08, 0.8, 2230, 710, 0.25)]), 0.53)
	r.mill_arm = take("hurl", mix([sweep(0, 0.201, 1.16, 410, 6950, 0.63), ticks(0.04, 0.14, 0.57, 1130, 7, 0.43),
		sweep(0.102, 0.23, 1.31, 7590, 410, 0.15), {t = [[0.038, 0.28, 0.96, 301, 65, 0.06, 9]]}]), 0.79)
	r.hook_blow = take("collision", mix([blow(0, 0.115, 1.34, 3130, 76), blow(0.025, 0.09, 1.11, 1360, 103),
		ring(0.01, 0.24, 0.71, 540), ticks(0.05, 0.142, 0.54, 935, 4)]), 0.61)
	r.hand_slam = take("palm", mix([blow(0, 0.21, 1.87, 1840, 48), blow(0.017, 0.096, 1.31, 3490, 93),
		sweep(0.012, 0.42, 1.16, 6170, 270, 0.086), ticks(0.05, 0.12, 0.55, 610, 5)]), 1.08)
	r.unravel = take("rip", mix([sweep(0, 0.174, 1.3, 780, 6100, 0.79), blow(0.088, 0.15, 1.31, 2160, 72),
		ticks(0.127, 0.21, 0.77, 712, 14, 1), {v = [[0.084, 0.603, 0.49, 142, 49, 0.51, 0.84, 0.08]]},
		{v = [[0.122, 0.49, 0.42, 209, 96, 0.57, 0.82, 0.05]]}]), 0.72)
	r.lock_ribs = take("crack", mix([ticks(0, 0.13, 0.92, 1030, 8, 0.15), blow(0.023, 0.116, 1.14, 2320, 73),
		blow(0.104, 0.169, 1.56, 1970, 41), {v = [[0.072, 0.37, 0.47, 138, 48, 0.77, 0.69, 0.12]]}]), 0.67)
	r.wing_rake = take("slice", mix([sweep(0, 0.13, 0.94, 530, 6310, 0.33), blow(0.023, 0.124, 1.3, 5180, 84),
		blow(0.059, 0.121, 0.89, 2930, 111), ticks(0.08, 0.106, 0.73, 1430, 5)]), 0.64)
	r.tread_crush = take("grind", mix([blow(0, 0.134, 1.2, 1750, 73), blow(0.037, 0.142, 1.26, 1240, 56),
		blow(0.079, 0.155, 0.93, 3310, 113), ticks(0.054, 0.19, 0.62, 810, 8, 1)]), 0.67)
	r.rim_blow = take("shoulder", mix([sweep(0, 0.14, 1.2, 5100, 880, 0.15), blow(0.006, 0.15, 1.25, 2670, 71),
		ticks(0.05, 0.14, 0.83, 1730, 6), {v = [[0.027, 0.23, 0.55, 151, 48, 0.68, 0.84, 0.12]]}]), 0.72)

static func vigil(r: Dictionary) -> void:
	r.eyes_open = take("rasp", mix([blow(0, 0.048, 0.54, 4520, 141), sweep(0.014, 0.38, 1.22, 570, 4910, 0.62),
		{v = [[0.045, 0.36, 0.64, 59, 153, 0.76, 0.07, 0.64]]}, blow(0.45, 0.079, 0.49, 3270, 101),
		sweep(0.48, 0.26, 0.62, 2880, 600, 0.06)]), 0.74)
	r.rest_easy = take("kill", mix([blow(0, 0.113, 0.87, 3870, 68), {t = [[0.02, 0.52, 0.8, 191, 67, 0.015, 5]]},
		ring(0.008, 0.39, 0.61, 1262), ring(0.094, 0.71, 0.43, 642)]), 0.49)
	r.floor_claw = take("scuttle", mix([ticks(0, 0.235, 0.62, 2640, 7, 0.92),
		sweep(0.018, 0.29, 1.06, 1220, 4280, 0.63), sweep(0.225, 0.118, 0.56, 3120, 580, 0.09),
		ring(0.196, 0.11, 0.18, 1771)]), 0.35)
	r.dead_air = take("groan", mix([ticks(0, 0.188, 0.72, 973, 5, 0.94),
		{v = [[0.021, 0.36, 1.02, 61, 160, 0.51, 0.22, 0.67]]}, {v = [[0.34, 0.61, 0.95, 158, 51, 0.61, 0.71, 0.07]]},
		sweep(0.29, 0.47, 0.78, 2980, 520, 0.09)]), 0.89)
	r.blood_trail = take("squelch", mix([sweep(0, 0.27, 1.38, 3470, 410, 0.22), ticks(0.012, 0.21, 0.6, 1227, 9, 0.99),
		blow(0.19, 0.247, 1.42, 1260, 56), sweep(0.23, 0.26, 0.76, 920, 4380, 0.15), blow(0.393, 0.085, 0.58, 3460, 121)]), 0.74)
	r.lid_taps = take("knuckle", mix([blow(0, 0.143, 0.98, 1340, 92), ring(0.01, 0.233, 0.6, 263),
		blow(0.158, 0.171, 1, 1260, 101), ring(0.162, 0.3, 0.52, 261), blow(0.63, 0.24, 0.68, 930, 87),
		ring(0.64, 0.25, 0.37, 235)]), 0.39)
	r.lid_blow = take("pound", mix([blow(0, 0.233, 1.56, 1440, 47), ring(0, 0.26, 0.55, 239),
		{t = [[0.004, 0.352, 0.75, 94, 57, 0.001, 12]]}, blow(0.04, 0.125, 0.58, 2130, 129),
		ticks(0.073, 0.143, 0.46, 700, 4, 0.79)]), 0.53)
	r.nail_slip = take("strain", mix([sweep(0, 0.143, 0.8, 914, 4670, 0.61),
		{t = [[0.008, 0.129, 0.62, 765, 1460, 0.073, 17]]}, ring(0.078, 0.21, 0.39, 1820), blow(0.11, 0.087, 1, 3220, 197)]), 0.64)
	r.nailstorm = take("splinter", mix([blow(0, 0.28, 1.54, 5180, 52), {t = [[0.016, 0.52, 1.24, 157, 41, 0.012, 7]]},
		ticks(0.012, 0.29, 1.05, 1240, 10, 0.86), blow(0.122, 0.36, 0.89, 1930, 81),
		ticks(0.213, 0.79, 0.56, 3610, 13, 0.94), ring(0.238, 0.36, 0.53, 1760), blow(0.51, 0.23, 0.51, 1700, 74)]), 0.92)
	r.unboxed = take("scream", mix([{v = [[0, 0.34, 0.85, 77, 234, 0.67, 0.16, 0.84]]},
		{v = [[0.141, 0.67, 1.25, 193, 65, 0.52, 0.72, 0.12]]}, {v = [[0.255, 0.58, 0.55, 329, 178, 0.54, 0.85, 0.08]]},
		sweep(0.056, 0.61, 0.99, 638, 3980, 0.31), sweep(0.627, 0.3, 0.41, 2400, 790, 0.09)]), 0.97)
	r.unboxed.delay = 0.138 # hear the lid go first
	r.lid_blow.body.echo = [[0.08, 0.26], [0.138, 0.16]]
	r.lid_taps.body.echo = [[0.124, 0.17]]
	r.nailstorm.body.echo = [[0.155, 0.33], [0.46, 0.14]]

static func black_room(r: Dictionary) -> void:
	r.starter_tick = take("click", mix([blow(0, 0.055, 0.75, 6130, 190), ticks(0.03, 0.17, 0.76, 2700, 5, 0.94),
		{t = [[0.017, 0.203, 0.42, 133, 92, 0.007, 11]]}, ring(0.12, 0.16, 0.26, 1324)]), 0.39)
	r.tube_out = take("lock", mix([blow(0, 0.063, 0.8, 3010, 140), ring(0, 0.128, 0.68, 790),
		{t = [[0.03, 0.06, 0.41, 313, 168, 0.005, 36]]}]), 0.43)
	r.flashover = take("shatter", mix([blow(0, 0.12, 1.16, 6910, 85), {t = [[0.003, 0.239, 1, 318, 65, 0.003, 17]]},
		ticks(0.026, 0.488, 0.85, 4450, 12, 0.87), ring(0, 0.348, 0.48, 2591)]), 0.91)
	r.arc_fall = take("hiss", mix([{t = [[0, 0.5, 0.43, 194, 91, 0.001, 4]]}, sweep(0, 0.58, 1.11, 5100, 920, 0.22),
		ticks(0.01, 0.53, 0.78, 3930, 14, 0.94)]), 0.71)
	r.filament = take("casing", mix([blow(0, 0.102, 0.97, 5360, 172), ring(0.012, 0.23, 0.75, 1704),
		blow(0.1, 0.08, 0.47, 4200, 191), ticks(0.146, 0.67, 0.68, 3900, 17, 1), sweep(0.002, 0.19, 0.92, 6320, 2410, 0.12),
		sweep(0.45, 0.11, 0.49, 3270, 1120, 0.04), sweep(0.651, 0.15, 0.37, 5980, 780, 0.09)]), 0.72)
	r.cold_drip = take("plop", mix([{t = [[0, 0.093, 0.8, 562, 1481, 0.004, 40]]}, ring(0, 0.159, 0.37, 1422),
		sweep(0, 0.073, 0.44, 3750, 1040, 0.2), {t = [[0.144, 0.1, 0.28, 880, 1563, 0.001, 33]]}]), 0.41)
	r.cloth_shift = take("shuffle", mix([sweep(0, 0.36, 0.94, 590, 3450, 0.64),
		sweep(0.245, 0.146, 0.61, 2790, 380, 0.41), ticks(0.27, 0.12, 0.38, 520, 3, 0.91)]), 0.59)
	r.let_go = take("pant", mix([{v = [[0.001, 0.59, 0.32, 141, 49, 0.95, 0.22, 0.01]]},
		sweep(0, 1.54, 0.91, 2280, 440, 0.19), sweep(0.59, 0.83, 0.36, 1870, 740, 0.12)]), 0.6)
	r.settling = take("strain", mix([{t = [[0, 1.68, 0.99, 76, 36, 0.23, 2.4]]}, blow(0.246, 0.67, 1.31, 780, 51),
		ring(0.256, 0.87, 0.29, 248), ticks(0.27, 1.45, 0.72, 1460, 8, 0.98), blow(0.86, 0.37, 0.57, 913, 91)]), 0.72)
	r.falling_dead = take("backfall", mix([sweep(0, 0.48, 1.24, 351, 2840, 0.87), ticks(0.18, 0.29, 0.46, 940, 4, 0.97),
		{v = [[0.08, 0.39, 0.33, 63, 144, 0.75, 0.07, 0.53]]}]), 0.55)
	r.tube = {machine = [60, 120, 601, 0.27]}
	r.bluebottle = {machine = [41, 218, 442, 0.15]}

static func last_diesel(r: Dictionary) -> void:
	r.rust_start = take("gears", mix([blow(0, 0.121, 1.14, 2780, 61), blow(0.106, 0.19, 1.24, 1090, 55),
		blow(0.246, 0.22, 1, 1520, 63), {t = [[0, 0.29, 0.78, 64, 124, 0.07, 4]]}, ticks(0.017, 0.25, 0.76, 1100, 8, 0.81),
		sweep(0.28, 0.192, 0.86, 2210, 610, 0.04)]), 0.55)
	r.afterfire = take("ignite", mix([blow(0, 0.18, 1.34, 2470, 71), blow(0.144, 0.36, 1.38, 3500, 46),
		blow(0.263, 0.22, 0.94, 1094, 51), {t = [[0.057, 0.53, 1.1, 51, 106, 0.19, 3.1]]},
		ticks(0.147, 0.62, 0.74, 1300, 12, 0.78), ring(0.146, 0.33, 0.52, 1037)]), 0.78)
	r.starved = take("collision", mix([blow(0, 0.127, 1.34, 860, 56), blow(0.112, 0.18, 1.14, 2370, 71),
		blow(0.319, 0.19, 0.95, 810, 51), sweep(0.31, 0.18, 0.81, 3300, 546, 0.13),
		{t = [[0, 0.458, 0.68, 104, 41, 0.054, 3]]}]), 0.49)
	r.fuel_cut = take("slam", mix([blow(0, 0.179, 1.2, 1890, 61), {t = [[0, 0.43, 1.07, 84, 32, 0.001, 8]]},
		blow(0.121, 0.2, 0.71, 740, 51), blow(0.34, 0.16, 0.52, 2190, 106), ticks(0.34, 0.27, 0.59, 1220, 6, 0.98),
		sweep(0.19, 0.47, 0.54, 2480, 361, 0.16)]), 0.52)
	r.spent_motor = {machine = [15, 63, 178, 0.84]}

static func stone_hand(r: Dictionary) -> void:
	r.ledge_grip = take("wreck", mix([blow(0, 0.253, 1.73, 1570, 61), {t = [[0.003, 0.72, 1.2, 131, 35, 0.012, 5]]},
		blow(0.133, 0.481, 1.31, 2240, 51), sweep(0.12, 0.74, 0.85, 411, 2160, 0.33), ticks(0.31, 0.54, 0.83, 1253, 14, 1)]), 0.92)
	r.spalling = take("grind", mix([sweep(0, 0.84, 0.98, 1840, 440, 0.38), ticks(0.072, 0.71, 0.94, 2480, 21, 0.95),
		ring(0.19, 0.74, 0.45, 171), blow(0.44, 0.43, 0.94, 742, 64)]), 0.74)
	r.tower_swing = take("hurl", mix([sweep(0, 0.46, 1.19, 283, 2630, 0.59), {t = [[0, 0.48, 0.81, 48, 143, 0.25, 6]]},
		sweep(0.487, 0.184, 1.07, 670, 4390, 0.83)]), 0.68)
	r.flat_palm = take("slam", mix([blow(0, 0.193, 1.85, 5460, 84), {t = [[0.001, 0.95, 1.91, 182, 34, 0.003, 5]]},
		blow(0.034, 0.67, 1.73, 2380, 46), blow(0.114, 0.64, 1.4, 974, 53), sweep(0.044, 0.8, 1.37, 4610, 257, 0.1),
		ticks(0.064, 0.49, 0.6, 1760, 13, 0.93)]), 0.83)
	r.slab_return = take("wall_crash", mix([blow(0.132, 0.8, 1.61, 1840, 59), sweep(0.17, 1.26, 1.16, 1350, 360, 0.24),
		ticks(0.2, 1.13, 0.91, 1800, 24, 0.96), ring(0.15, 0.89, 0.45, 181)]), 0.91)
	r.finger_grooves = take("grind", mix([blow(0, 0.36, 1, 1220, 67), sweep(0.018, 0.86, 1.18, 440, 3980, 0.53),
		{t = [[0.04, 0.64, 0.48, 101, 242, 0.19, 3]]}, ticks(0.084, 0.71, 0.84, 1280, 24, 0.96),
		blow(0.475, 0.56, 1.22, 1670, 57), sweep(0.51, 0.56, 0.94, 3990, 556, 0.04)]), 0.73)
	r.hand_chips = take("spall", mix([blow(0, 0.18, 1.32, 3520, 97), ticks(0.016, 0.34, 0.83, 2700, 12, 0.94),
		ring(0, 0.34, 0.6, 418)]), 0.93)
	r.stone_scream = take("scream", mix([blow(0, 0.36, 1.18, 1870, 54),
		{v = [[0.012, 0.39, 0.99, 76, 234, 0.58, 0.16, 0.71]]}, {v = [[0.189, 0.43, 0.76, 147, 58, 0.52, 0.87, 0.11]]},
		ring(0.025, 0.464, 0.57, 399), sweep(0.032, 0.56, 0.76, 2330, 506, 0.13)]), 0.61)
	r.fault_split = take("crack", mix([blow(0, 0.267, 1.24, 3850, 74), ticks(0.01, 0.27, 0.89, 2210, 7, 0.87),
		{t = [[0.021, 0.37, 0.88, 154, 66, 0.005, 9]]}]), 0.72)
	r.fault_run = take("dig", mix([blow(0, 0.14, 0.97, 2410, 91), ticks(0.025, 0.196, 0.89, 1410, 6, 0.98),
		sweep(0.012, 0.186, 0.92, 3200, 740, 0.24)]), 0.62)
	r.heaves = take("dig", mix([{t = [[0, 0.44, 1.17, 56, 99, 0.129, 7]]}, blow(0.07, 0.36, 1.26, 1550, 57),
		ticks(0.127, 0.39, 0.92, 997, 12, 0.92)]), 0.71)
	r.grab_ankle = take("grasp", mix([blow(0, 0.227, 1.37, 3600, 79), blow(0.066, 0.32, 1.45, 970, 45),
		ticks(0.015, 0.273, 0.76, 2030, 9, 0.96)]), 0.84)
	r.ankle_vise = take("squelch", mix([blow(0, 0.186, 1.04, 1970, 67), ticks(0.024, 0.15, 0.84, 2440, 5, 0.91),
		sweep(0.056, 0.264, 0.88, 2471, 498, 0.43), {v = [[0.063, 0.25, 0.55, 140, 64, 0.71, 0.6, 0.15]]}]), 0.86)
	r.ankle_crack = take("snap", mix([blow(0, 0.095, 1.28, 4900, 106), ring(0.021, 0.19, 0.46, 743),
		blow(0.079, 0.24, 0.88, 1120, 59)]), 0.8)
	r.wriggle_free = take("effort", mix([{v = [[0, 0.36, 0.87, 122, 56, 0.67, 0.87, 0.11]]},
		sweep(0.047, 0.28, 0.86, 950, 2870, 0.44), ticks(0.128, 0.21, 0.72, 1420, 5, 0.95), blow(0.21, 0.19, 1, 1360, 85)]), 0.79)
	r.flat_palm.body.echo = [[0.154, 0.37], [0.376, 0.24], [0.58, 0.14]]

static func traps(r: Dictionary) -> void:
	r.stone_coil = take("grind", mix([ticks(0, 0.47, 0.87, 812, 13, 0.97), sweep(0.013, 0.52, 1.1, 3190, 638, 0.36),
		ring(0.034, 0.48, 0.49, 511)]), 0.75)
	r.wire_bend = take("gears", mix([{t = [[0, 0.91, 0.61, 115, 304, 0.48, 2]]}, ring(0.11, 0.48, 0.48, 1843),
		ticks(0.036, 0.84, 0.74, 3590, 14, 0.95)]), 0.55)
	r.glass_fist = take("shatter", mix([blow(0, 0.11, 1.1, 5120, 123), blow(0.031, 0.271, 1.2, 1470, 54),
		ticks(0.05, 0.38, 0.85, 3120, 12, 0.98)]), 0.89)
	r.bulb_back = take("click", mix([blow(0, 0.089, 0.82, 3450, 134), {t = [[0.01, 0.273, 0.61, 173, 119, 0.009, 13]]},
		ticks(0.02, 0.15, 0.62, 2470, 7, 0.93)]), 0.79)
	r.door_fingers = take("strain", mix([ticks(0, 0.34, 0.93, 924, 7, 0.91), ring(0.03, 0.53, 0.7, 321),
		{t = [[0.119, 0.58, 0.67, 144, 411, 0.17, 3.8]]}, {v = [[0.04, 0.61, 0.52, 66, 137, 0.72, 0.16, 0.74]]},
		sweep(0.158, 0.66, 0.85, 610, 3980, 0.66)]), 0.75)
	r.sealed_in = take("lock", mix([blow(0, 0.21, 1.52, 2820, 74), ring(0, 0.39, 0.6, 216),
		blow(0.068, 0.16, 0.94, 1640, 57), ticks(0.075, 0.33, 0.72, 1410, 9, 0.93)]), 0.79)
	r.slam_door = take("collision", mix([blow(0, 0.155, 1.56, 4600, 82), {t = [[0, 0.47, 1.35, 179, 42, 0.003, 11]]},
		blow(0.059, 0.37, 1.16, 1490, 56), ring(0.021, 0.486, 0.6, 284), ticks(0.031, 0.39, 0.57, 1700, 8, 0.89)]), 0.81)
	r.push_back = take("strain", mix([blow(0, 0.17, 1.13, 1420, 74), ring(0.035, 0.25, 0.43, 241),
		{v = [[0.04, 0.35, 0.86, 71, 131, 0.69, 0.67, 0.14]]}, sweep(0.016, 0.31, 0.86, 2370, 620, 0.22)]), 0.68)
	r.ram_door = take("shoulder", mix([blow(0, 0.23, 1.53, 2160, 52), ring(0.024, 0.29, 0.58, 219),
		ticks(0.03, 0.24, 0.88, 1380, 7, 0.79), {v = [[0.06, 0.37, 0.64, 153, 52, 0.61, 0.82, 0.11]]}]), 0.85)
	r.stone_nails = take("grind", mix([sweep(0, 0.54, 1.18, 714, 3780, 0.58), ticks(0.02, 0.46, 0.92, 1590, 13, 0.98),
		{t = [[0.088, 0.42, 0.39, 271, 611, 0.28, 6]]}, blow(0.43, 0.348, 1.29, 1190, 57)]), 0.61)
	r.gravel_rain = take("debris", mix([blow(0, 0.12, 0.72, 1470, 92), ticks(0.018, 0.24, 0.89, 2690, 8, 0.91),
		sweep(0.013, 0.197, 0.71, 2860, 510, 0.13)]), 0.81)
	r.hair_rise = take("beam", mix([sweep(0, 1.34, 1, 701, 4890, 0.76), {t = [[0, 1.36, 0.47, 105, 677, 0.94, 1.4]]},
		ring(0.08, 1.12, 0.47, 782)]), 0.63)
	r.streamer = take("ignite", mix([blow(0, 0.043, 0.73, 6740, 193), sweep(0.01, 0.147, 0.9, 6310, 830, 0.13),
		ticks(0, 0.131, 0.71, 4100, 5, 0.93)]), 0.47)
	r.ground_strike = take("thunder", mix([blow(0, 0.134, 1.71, 6870, 73),
		{t = [[0.003, 0.573, 1.53, 204, 37, 0.001, 8]]}, blow(0.042, 0.37, 1.34, 4310, 53),
		sweep(0.088, 1.27, 1.1, 3110, 261, 0.1), blow(0.24, 0.66, 1.03, 1470, 64), ticks(0.005, 0.21, 0.97, 3940, 7, 0.93)]), 0.74)
	r.steam_line = take("hiss", mix([sweep(0, 1.11, 1.03, 920, 5860, 0.81), ticks(0.02, 0.64, 0.71, 2310, 7, 0.91),
		ring(0.216, 0.87, 0.53, 459)]), 0.94)
	r.blowoff = take("steam", mix([blow(0, 0.29, 1.31, 3910, 66), sweep(0.02, 0.491, 0.87, 970, 5680, 0.16),
		ring(0, 0.49, 0.6, 411), ticks(0.033, 0.167, 0.73, 1260, 6, 0.99)]), 0.64)
	r.scaled_pipe = take("steam", mix([sweep(0, 1.68, 0.85, 3900, 1730, 0.19), sweep(0.8, 1.69, 0.88, 2510, 4420, 0.32),
		sweep(1.67, 1.71, 0.89, 5170, 2940, 0.33), {t = [[0.01, 2.4, 0.19, 423, 318, 0.68, 0.91]]}]), 0.7)
	r.drain_light = take("pant", mix([sweep(0, 1.303, 0.97, 3810, 194, 0.44),
		{v = [[0.03, 1.25, 0.52, 131, 41, 0.67, 0.48, 0.09]]}, {t = [[0, 1.3, 0.62, 173, 35, 0.54, 1.4]]}]), 0.68)
	r.black_glass = take("snap", mix([blow(0, 0.096, 1.03, 4210, 137), ticks(0.012, 0.154, 0.82, 2850, 5, 0.92),
		ring(0.008, 0.14, 0.4, 1412)]), 0.87)
	r.total_dark = take("lock", mix([blow(0, 0.125, 1.37, 3420, 53), {t = [[0, 0.148, 1.33, 136, 43, 0.003, 28]]}]), 0.56)
	r.surge_back = take("ignite", mix([blow(0, 0.158, 1.37, 5370, 78), blow(0.047, 0.283, 1.16, 1180, 56),
		ticks(0.013, 0.35, 0.71, 3700, 11, 0.97), ring(0.051, 0.391, 0.37, 726)]), 0.87)
	r.closer = take("lunge", mix([{v = [[0, 0.36, 0.98, 152, 53, 0.72, 0.78, 0.12]]},
		{v = [[0.05, 0.29, 0.78, 74, 155, 0.58, 0.53, 0.1]]}, sweep(0.008, 0.27, 0.94, 3520, 790, 0.12),
		ticks(0.014, 0.146, 0.69, 1930, 5, 0.79)]), 0.74)
	r.ground_strike.body.echo = [[0.128, 0.47], [0.352, 0.31], [0.7, 0.19]]
	r.slam_door.body.echo = [[0.093, 0.26]]

static func box(r: Dictionary) -> void:
	r.box_wake = take("dig", mix([ticks(0, 0.236, 0.68, 916, 7, 0.97), sweep(0.007, 0.416, 0.81, 480, 2670, 0.59),
		{v = [[0.05, 0.46, 0.74, 59, 129, 0.71, 0.28, 0.67]]}, blow(0.28, 0.29, 0.94, 1340, 67)]), 0.67)
	r.sifting = take("shuffle", mix([sweep(0, 0.28, 0.75, 740, 2960, 0.34), ticks(0.028, 0.32, 0.67, 972, 8, 0.98),
		blow(0.18, 0.157, 0.73, 870, 79)]), 0.61)
	r.box_holds = take("rasp", mix([sweep(0, 0.309, 1.17, 480, 5740, 0.81),
		{v = [[0, 0.287, 0.81, 73, 216, 0.72, 0.02, 0.64]]}, blow(0.277, 0.073, 0.71, 2170, 135)]), 0.48)
	r.rag_fold = take("shuffle", mix([sweep(0, 0.37, 1.06, 841, 4520, 0.38), sweep(0.19, 0.273, 0.71, 3210, 674, 0.31)]), 0.58)
	r.loose_rounds = take("casing", mix([blow(0, 0.048, 0.71, 2710, 170), ticks(0.006, 0.21, 0.97, 2830, 6, 0.87),
		ring(0.026, 0.21, 0.51, 3100), ring(0.114, 0.17, 0.48, 1820)]), 0.62)
	r.steel_find = take("mag_in", mix([blow(0, 0.174, 1.57, 3120, 63), ring(0.001, 0.426, 0.89, 459),
		ring(0.008, 0.62, 0.54, 1187), blow(0.05, 0.153, 0.87, 1780, 127)]), 0.78)
	r.steel_shift = take("rack", mix([blow(0, 0.18, 1.09, 1310, 64), ticks(0.044, 0.157, 0.63, 1740, 5, 0.79),
		ring(0.028, 0.24, 0.47, 418)]), 0.62)
	r.steel_glow = take("ignite", mix([sweep(0, 0.238, 0.76, 6710, 1570, 0.28), ticks(0.01, 0.27, 0.67, 4120, 9, 0.95),
		{t = [[0, 0.36, 0.47, 189, 299, 0.09, 6]]}]), 0.48)
	r.hair_tight = take("strain", mix([sweep(0.01, 0.32, 0.83, 814, 3340, 0.77),
		{t = [[0.025, 0.266, 0.43, 671, 1380, 0.17, 11]]}, ticks(0.081, 0.213, 0.53, 2120, 6, 0.84)]), 0.44)
	r.wet_palm = take("squelch", mix([sweep(0, 0.327, 0.91, 2770, 478, 0.32), ticks(0.026, 0.29, 0.63, 940, 11, 0.91),
		{v = [[0.036, 0.32, 0.55, 76, 127, 0.84, 0.16, 0.34]]}]), 0.92)
	r.hand_breath = take("pant", mix([sweep(0, 0.78, 0.99, 2760, 607, 0.21),
		{v = [[0.023, 0.64, 0.36, 114, 64, 0.97, 0.22, 0.03]]}, sweep(0.69, 0.29, 0.41, 880, 2950, 0.58)]), 0.41)
	r.false_light = take("wind", mix([{t = [[0, 1.9, 0.38, 217, 209, 0.95, 1.61]]},
		{t = [[0.11, 1.82, 0.34, 433, 417, 0.88, 1.48]]}, {v = [[0.14, 1.65, 0.21, 111, 98, 0.93, 0.08, 0.14]]},
		sweep(0, 1.86, 0.29, 660, 1490, 0.59)]), 0.09)
	r.shut_empty = take("snap", mix([blow(0, 0.091, 1.31, 5320, 97), blow(0.046, 0.257, 1.3, 1320, 56),
		ticks(0.056, 0.15, 0.81, 2490, 8, 0.97), sweep(0.137, 0.412, 0.66, 1820, 406, 0.18)]), 0.81)
	r.box_nip = take("clamp", mix([blow(0, 0.073, 1.21, 5190, 137), ticks(0.009, 0.135, 0.86, 1910, 6, 0.91),
		blow(0.061, 0.133, 1.11, 2580, 81), sweep(0.044, 0.195, 0.67, 3810, 460, 0.09)]), 0.91)
	r.box_maul = take("clamp", mix([blow(0, 0.154, 1.39, 5360, 93), blow(0.043, 0.303, 1.31, 1580, 56),
		{v = [[0.04, 0.47, 0.87, 158, 53, 0.61, 0.75, 0.23]]}, ticks(0.033, 0.246, 0.94, 1730, 9, 0.87),
		blow(0.26, 0.243, 1, 1170, 71)]), 0.95)
	r.chew_bone = take("skull", mix([ticks(0, 0.14, 0.91, 2340, 7, 0.94), blow(0.045, 0.152, 1.12, 2530, 84),
		blow(0.165, 0.286, 0.98, 740, 57), sweep(0.04, 0.41, 0.74, 1420, 631, 0.29)]), 0.88)
	r.tooth_steel = take("grind", mix([blow(0, 0.153, 1.13, 2410, 91), sweep(0.02, 0.36, 0.9, 690, 4320, 0.6),
		ring(0.011, 0.32, 0.63, 872), ring(0.139, 0.23, 0.48, 1782), ticks(0.04, 0.29, 0.81, 821, 9, 0.92)]), 0.76)
	r.gun_gulp = take("gurgle", mix([ticks(0, 0.199, 0.88, 1380, 7, 0.89), blow(0.031, 0.26, 1.14, 970, 61),
		{v = [[0.033, 0.262, 0.78, 117, 49, 0.51, 0.61, 0.04]]}, {t = [[0.22, 0.159, 0.59, 213, 388, 0.01, 14]]},
		{v = [[0.42, 0.49, 0.87, 67, 135, 0.71, 0.68, 0.09]]}, {v = [[0.72, 0.26, 0.77, 137, 48, 0.58, 0.73, 0.2]]}]), 0.78)
	r.box_pain = take("shriek", mix([blow(0, 0.19, 1.27, 2090, 74),
		{v = [[0.01, 0.294, 1.04, 92, 268, 0.53, 0.36, 0.79]]}, {v = [[0.215, 0.41, 0.74, 217, 56, 0.71, 0.65, 0.04]]},
		sweep(0.03, 0.39, 0.77, 4610, 530, 0.21)]), 0.8)
	r.box_burst = take("splinter", mix([blow(0, 0.166, 1.57, 5230, 78), blow(0.041, 0.47, 1.53, 1630, 44),
		{t = [[0.007, 0.58, 1.26, 158, 37, 0.01, 7]]}, ticks(0.027, 0.52, 1.05, 1610, 17, 0.97),
		blow(0.168, 0.33, 0.84, 3100, 101), ticks(0.31, 0.61, 0.67, 2620, 13, 0.87)]), 0.96)

static func haul(r: Dictionary) -> void:
	r.reach_in = take("shuffle", mix([sweep(0, 0.35, 0.86, 4100, 670, 0.29), ticks(0.04, 0.16, 0.29, 780, 5, 0.89),
		blow(0.22, 0.123, 0.61, 1220, 97)]), 0.65)
	r.rim_creak = take("strain", mix([ring(0.008, 0.19, 0.48, 451), sweep(0.01, 0.266, 0.86, 690, 3210, 0.47),
		ticks(0.061, 0.19, 0.82, 1260, 6, 0.86)]), 0.56)
	r.haul_out = take("dig", mix([blow(0, 0.218, 1.11, 930, 61), sweep(0.018, 0.329, 0.94, 470, 3280, 0.58),
		ticks(0.07, 0.356, 0.86, 1410, 10, 0.93)]), 0.69)
	r.haul_wet = take("tear_free", mix([sweep(0, 0.22, 1.17, 940, 4510, 0.49), ticks(0.01, 0.281, 0.87, 1310, 10, 0.97),
		blow(0.106, 0.192, 1, 1080, 74)]), 0.73)
	r.hot_links = take("casing", mix([ticks(0, 0.53, 0.86, 2530, 16, 0.91), blow(0, 0.184, 1.14, 2310, 106),
		sweep(0.025, 0.69, 0.98, 1440, 5480, 0.43), sweep(0.37, 0.512, 0.66, 4100, 970, 0.14)]), 0.76)
	r.head_in_hand = take("snarl", mix([{v = [[0.014, 0.34, 0.88, 164, 62, 0.62, 0.71, 0.09]]},
		ticks(0, 0.185, 0.75, 1930, 7, 0.91), sweep(0.126, 0.31, 0.59, 2610, 551, 0.21)]), 0.78)
	r.slick_escape = take("squirm", mix([sweep(0, 0.28, 0.98, 1380, 4710, 0.46),
		{v = [[0.01, 0.39, 0.82, 90, 237, 0.65, 0.24, 0.73]]}, ticks(0.069, 0.43, 0.56, 1660, 13, 0.89)]), 0.82)
	r.gun_spin = take("swing", mix([sweep(0, 0.24, 1.1, 371, 3590, 0.52), sweep(0.165, 0.227, 0.81, 467, 2180, 0.56),
		ring(0.012, 0.261, 0.48, 781), ticks(0.074, 0.25, 0.52, 1860, 7, 0.89)]), 0.66)
	r.gun_lands = take("lock", mix([steel(0, 1.32, 1197), blow(0.002, 0.052, 0.64, 2650, 241),
		steel(0.027, 0.66, 943), steel(0.083, 0.43, 1464)]), 0.18)
	# The corner of the receiver bites first, then the stock and loose action.
	r.stock_smack = take("collision", mix([steel(0, 1.14, 926), blow(0, 0.141, 1.62, 4810, 74),
		ring(0.003, 0.215, 0.74, 432), steel(0.013, 0.94, 1201), blow(0.046, 0.093, 1.16, 3161, 158),
		steel(0.063, 0.7, 1664), ticks(0.085, 0.111, 0.52, 1418, 4)]), 0.34)
	r.mag_bounce = take("mag_in", mix([steel(0, 1.27, 1183), blow(0.001, 0.048, 1.46, 5260, 186),
		steel(0.022, 0.89, 1817), steel(0.113, 0.69, 1094), steel(0.158, 0.43, 1381)]), 0.54)
	r.brass_skip = take("casing", mix([steel(0, 0.85, 2441), ring(0.001, 0.23, 1.2, 3489),
		ring(0.083, 0.16, 0.67, 2931), ticks(0.133, 0.117, 0.46, 3491, 4)]), 0.61)
	r.shell_skip = take("casing", mix([blow(0, 0.073, 1.33, 3920, 292), steel(0.004, 0.62, 1891),
		blow(0.064, 0.069, 0.81, 2781, 267), blow(0.147, 0.046, 0.52, 2910, 326)]), 0.28)
	r.links_crash = take("lock", mix([blow(0, 0.181, 1.47, 4320, 102), steel(0.006, 0.94, 981),
		ticks(0.011, 0.116, 1.09, 2691, 9), blow(0.055, 0.146, 0.96, 2043, 159),
		ticks(0.129, 0.287, 0.8, 1884, 12, 0.98), ring(0.013, 0.204, 0.61, 1532)]), 0.44)
	r.flesh_drop = take("grasp", mix([blow(0, 0.114, 1.41, 2100, 96), sweep(0.009, 0.106, 0.81, 1851, 358, 0.09),
		blow(0.043, 0.081, 0.51, 1570, 145)]), 0.59)
	r.flesh_burst = []
	for i in 3:
		# A heavy slap squeezes out a sheet, then scattered drops.
		var slap := mix([blow(0, 0.194, 1.61, 2170, 63 + 9 * i), blow(0.009, 0.073, 1.17, 4930, 159),
			sweep(0.014, 0.248, 1.17, 4730, 381, 0.093), blow(0.061, 0.092, 0.67, 1710, 113)])
		for j in 9:
			var t := randf_range(0.047, 0.297)
			var hz := randf_range(276, 887)
			slap = mix([slap, {t = [[t, 0.029, 0.49, hz, hz * 2.1, 0.001, 111]]},
				sweep(t, 0.051, 0.63, 3240, 469, 0.05)])
		r.flesh_burst.append(take(["gore", "grasp", "squelch"][i], slap, 0.56, i))
	r.gun_blunt = take("knuckle", mix([blow(0, 0.19, 1.36, 3530, 64), blow(0.038, 0.26, 0.99, 1380, 48),
		ring(0.001, 0.32, 0.54, 731), ticks(0.029, 0.16, 0.72, 1960, 7, 0.91)]), 0.83)
	r.arm_yank = take("effort", mix([{v = [[0, 0.204, 0.79, 73, 132, 0.69, 0.33, 0.74]]},
		sweep(0, 0.21, 0.85, 840, 3230, 0.43), blow(0.132, 0.12, 0.87, 1220, 118)]), 0.78)
	r.gum_tear = take("rip", mix([blow(0, 0.126, 1.27, 4810, 96), sweep(0.02, 0.34, 0.94, 3210, 507, 0.33),
		ticks(0.056, 0.23, 0.81, 1780, 10, 0.94), blow(0.139, 0.251, 0.84, 1030, 62)]), 0.81)
	r.box_escape = take("scream", mix([{v = [[0, 0.47, 1.46, 108, 318, 0.39, 0.11, 0.93]]},
		{v = [[0.146, 0.657, 0.88, 178, 48, 0.58, 0.83, 0.14]]}, sweep(0.04, 0.42, 0.89, 1550, 4680, 0.33),
		sweep(0.409, 0.33, 0.57, 2700, 490, 0.18)]), 0.51)
	r.climb_sleeve = take("grasp", mix([sweep(0, 0.21, 0.86, 3100, 940, 0.45), blow(0.116, 0.121, 0.88, 2830, 91),
		ticks(0.128, 0.11, 0.77, 1940, 5, 0.92)]), 0.65)
	r.windpipe = take("hurt", mix([{v = [[0, 0.49, 0.91, 137, 53, 0.74, 0.72, 0.02]]},
		sweep(0, 0.29, 0.99, 4120, 871, 0.18), ticks(0.13, 0.14, 0.71, 1410, 4, 0.91)]), 0.77)
	r.club_free = take("tear_free", mix([ticks(0, 0.18, 0.89, 1630, 7, 0.97), blow(0.029, 0.131, 1.12, 2690, 83),
		sweep(0.054, 0.29, 0.87, 3180, 580, 0.29), blow(0.193, 0.17, 0.84, 1210, 68)]), 0.71)
	r.collar_pull = take("effort", mix([sweep(0, 0.33, 1, 3090, 670, 0.31), ticks(0.024, 0.17, 0.82, 1110, 6, 0.87),
		{v = [[0.034, 0.25, 0.61, 107, 61, 0.74, 0.71, 0.08]]}]), 0.67)
	r.box_escape.delay = 0.19

static func throat_grip(r: Dictionary) -> void:
	r.snatch_cloth = take("shuffle", mix([sweep(0, 0.16, 1.18, 690, 3790, 0.69), blow(0.11, 0.1, 0.91, 1820, 91),
		ticks(0.073, 0.14, 0.63, 1130, 5, 0.89)]), 0.51)
	r.neck_slap = take("palm", mix([blow(0, 0.095, 1.3, 5330, 87), blow(0.028, 0.23, 1.21, 1180, 58),
		sweep(0.008, 0.171, 0.83, 3370, 613, 0.13)]), 0.82)
	r.neck_lock = take("hurt", mix([{v = [[0, 0.23, 0.91, 171, 44, 0.69, 0.65, 0.03]]},
		ticks(0.044, 0.218, 0.79, 1430, 7, 0.91), sweep(0.013, 0.26, 0.83, 3610, 392, 0.18)]), 0.63)
	r.hold_air = take("gurgle", mix([{v = [[0, 0.47, 0.81, 64, 128, 0.72, 0.08, 0.53]]},
		{v = [[0.246, 0.32, 0.69, 121, 51, 0.66, 0.73, 0.07]]}, ticks(0.08, 0.344, 0.58, 1340, 9, 0.84),
		sweep(0.06, 0.45, 0.57, 2310, 561, 0.34)]), 0.77)
	r.nose_teeth = take("clamp", mix([blow(0, 0.083, 1.16, 5620, 93), ticks(0.018, 0.112, 0.88, 3190, 5, 0.81),
		ring(0, 0.121, 0.41, 1813), sweep(0.065, 0.153, 0.78, 3370, 714, 0.19)]), 0.72)
	r.behind_fist = take("lunge", mix([{v = [[0, 0.31, 1, 66, 223, 0.61, 0.09, 0.93]]},
		sweep(0, 0.36, 0.89, 710, 4310, 0.64), blow(0.23, 0.133, 0.81, 1570, 89)]), 0.74)
	r.shield_hit = take("thud", mix([blow(0, 0.222, 1.41, 1240, 59), blow(0.041, 0.163, 0.74, 3180, 72),
		ticks(0.027, 0.156, 0.69, 876, 5, 0.91)]), 0.68)
	r.shield_through = take("squelch", mix([blow(0, 0.088, 1.11, 3850, 134), sweep(0.008, 0.191, 0.87, 2130, 599, 0.13),
		ticks(0.014, 0.21, 0.73, 1830, 8, 0.94)]), 0.93)
	r.host_ribs = take("crack", mix([blow(0, 0.201, 1.18, 2380, 79), ticks(0.012, 0.38, 0.89, 1570, 8, 0.96),
		blow(0.152, 0.22, 0.93, 3290, 117), sweep(0.086, 0.411, 0.61, 890, 3140, 0.59)]), 0.76)
	r.hatch_tick = take("hatch", mix([blow(0, 0.14, 1.27, 1410, 84), {v = [[0, 0.24, 0.84, 73, 178, 0.63, 0.23, 0.66]]},
		ticks(0.046, 0.176, 0.71, 2340, 7, 0.91)]), 0.64)
	r.ride_back = take("scuttle", mix([blow(0, 0.153, 1.21, 3890, 89), sweep(0.027, 0.266, 0.89, 2640, 660, 0.09),
		ticks(0.014, 0.186, 0.76, 1360, 8, 0.94)]), 0.89)
	r.ride_up = take("snap", mix([ticks(0, 0.19, 0.88, 1350, 7, 0.91), blow(0.087, 0.126, 1.07, 2720, 113),
		sweep(0.019, 0.19, 0.72, 4610, 940, 0.32)]), 0.74)
	r.rider_cry = take("shriek", mix([{v = [[0, 0.39, 0.87, 101, 301, 0.58, 0.18, 0.72]]},
		sweep(0, 0.31, 0.79, 1700, 5100, 0.64)]), 0.63)
	r.shield_spit = take("spit", mix([blow(0, 0.163, 1.14, 2230, 69), sweep(0.02, 0.197, 0.89, 4180, 361, 0.11),
		ticks(0.014, 0.29, 0.78, 1480, 9, 0.93)]), 0.83)
	r.acid_squeeze = take("gurgle", mix([{v = [[0, 0.58, 0.86, 51, 132, 0.73, 0.09, 0.46]]},
		sweep(0.032, 0.66, 0.89, 670, 2190, 0.66), ticks(0.126, 0.51, 0.63, 1270, 13, 0.94)]), 0.87)
	r.hand_slips = take("rasp", mix([sweep(0, 0.201, 0.78, 3720, 740, 0.23), ticks(0.026, 0.157, 0.76, 1370, 5, 0.92),
		blow(0.099, 0.14, 0.67, 810, 74)]), 0.39)
	r.shield_slump = take("kneel", mix([blow(0, 0.248, 1.27, 1380, 54), ticks(0.013, 0.26, 0.61, 811, 6, 0.91),
		blow(0.156, 0.223, 0.98, 930, 67)]), 0.73)
	r.door_fist = take("splinter", mix([blow(0, 0.197, 1.49, 2070, 77), blow(0.043, 0.13, 0.74, 4800, 94),
		ticks(0.014, 0.244, 0.74, 1560, 12, 0.81)]), 0.83)
	r.yanked_away = take("rip", mix([blow(0, 0.153, 1.21, 1760, 59), ticks(0.018, 0.326, 0.93, 1630, 12, 0.91),
		{v = [[0.04, 0.42, 0.87, 111, 53, 0.53, 0.66, 0.11]]}, sweep(0.057, 0.24, 0.87, 2490, 398, 0.19)]), 0.89)
	r.shield_heave = take("effort", mix([{v = [[0, 0.39, 0.82, 72, 152, 0.69, 0.12, 0.74]]},
		sweep(0.016, 0.333, 0.94, 3810, 712, 0.32), blow(0.14, 0.23, 1.02, 1360, 62)]), 0.81)
	r.shield_boot = take("knee", mix([blow(0, 0.081, 1.24, 3490, 93), blow(0.021, 0.28, 1.44, 1280, 61),
		{t = [[0, 0.364, 0.86, 123, 37, 0.007, 12]]}]), 0.93)
	r.chin_shot = take("skull", mix([blow(0, 0.141, 1.56, 2860, 72), {t = [[0, 0.37, 1.33, 164, 39, 0.003, 11]]},
		blow(0.042, 0.27, 1.24, 1260, 53), ticks(0.02, 0.31, 0.86, 2220, 14, 0.92),
		sweep(0.058, 0.3, 0.93, 3480, 673, 0.18)]), 0.93)
	r.rack_teeth = take("grind", mix([ticks(0, 0.128, 0.92, 2970, 6, 0.87), sweep(0.003, 0.124, 0.92, 5700, 1340, 0.27),
		blow(0.11, 0.098, 1.13, 3680, 110), ring(0.12, 0.219, 0.47, 1563)]), 0.63)
	r.belt_drop = latch("mag_out")
	r.belt_seat = latch("mag_in")
	r.belt_rack = latch("rack")
	r.no_hand = take("lock", mix([blow(0, 0.072, 1.11, 2900, 133), blow(0.126, 0.086, 0.87, 1870, 107),
		ticks(0.111, 0.114, 0.53, 1090, 3, 0.9)]), 0.69)
	r.wrist_kick = take("strain", mix([ticks(0.02, 0.125, 0.76, 1420, 5, 0.93), blow(0.059, 0.136, 0.89, 1860, 84),
		{v = [[0.034, 0.213, 0.68, 117, 54, 0.72, 0.65, 0.05]]}]), 0.61)
	r.rake_deck = take("spall", mix([blow(0, 0.099, 0.92, 3110, 99), ticks(0.017, 0.18, 0.88, 2610, 8, 0.91),
		sweep(0.01, 0.126, 0.86, 3950, 610, 0.14)]), 0.74)
	r.shaft_thrust = take("swing", mix([sweep(0, 0.164, 1, 680, 5380, 0.69), ring(0.026, 0.162, 0.57, 657)]), 0.79)
	r.shaft_stick = take("snap", mix([blow(0, 0.11, 1.23, 3700, 85), sweep(0.009, 0.176, 0.98, 2560, 691, 0.17),
		ticks(0.005, 0.187, 0.79, 1290, 7, 0.89), ring(0.014, 0.242, 0.47, 479)]), 0.79)
	r.gun_hook = take("swing", mix([sweep(0, 0.34, 1.19, 480, 4720, 0.62),
		{t = [[0.004, 0.351, 0.89, 86, 152, 0.194, 5]]}, ring(0.025, 0.45, 0.48, 521),
		sweep(0.152, 0.38, 0.81, 4910, 337, 0.18)]), 0.8)

static func rush(r: Dictionary) -> void:
	r.tide_in = take("rasp", mix([sweep(0, 1.39, 1.18, 3440, 316, 0.51), sweep(0.403, 0.826, 0.69, 530, 3410, 0.67),
		{v = [[0, 1.17, 0.51, 46, 92, 0.79, 0.06, 0.26]]}, {v = [[0.14, 0.97, 0.39, 78, 116, 0.9, 0.04, 0.42]]},
		{t = [[0, 1.31, 0.63, 91, 37, 0.67, 1.7]]}]), 0.57)
	r.many_elbows = take("grind", mix([sweep(0, 0.385, 0.83, 3210, 618, 0.19), blow(0.16, 0.21, 1, 1320, 69),
		ticks(0.09, 0.539, 0.76, 1800, 14, 0.92), sweep(0.39, 0.531, 0.92, 1720, 310, 0.29),
		blow(0.62, 0.291, 0.89, 1060, 53)]), 0.78)
	r.many_boots = take("run", mix([blow(0, 0.201, 1.05, 2300, 77), blow(0.136, 0.24, 0.83, 1200, 67),
		blow(0.279, 0.18, 1.09, 1600, 58), blow(0.491, 0.246, 1.18, 1810, 71), blow(0.594, 0.291, 0.94, 1290, 61),
		ticks(0.03, 0.78, 0.59, 1350, 16, 0.98)]), 0.56)
	r.false_sigh = take("pant", mix([{v = [[0, 0.74, 0.53, 123, 52, 0.77, 0.48, 0.06]]},
		sweep(0.024, 1.01, 0.97, 2830, 390, 0.12), sweep(0.77, 0.21, 0.36, 1140, 3680, 0.44)]), 0.62)
	r.wrong_side = take("knuckle", mix([blow(0, 0.173, 1.19, 1370, 79), ticks(0.098, 0.21, 0.74, 1760, 4, 0.98),
		blow(0.337, 0.21, 0.97, 1210, 68), ring(0.34, 0.32, 0.44, 289)]), 0.47)
	r.power_cut = take("lock", mix([blow(0, 0.105, 1.19, 3790, 84), blow(0.023, 0.323, 1.46, 1160, 44),
		{t = [[0.02, 0.32, 1.14, 189, 37, 0.005, 11]]}, ticks(0.012, 0.18, 0.61, 3600, 5, 0.96)]), 0.76)
	r.light_eaten = take("shatter", mix([blow(0, 0.074, 0.98, 4870, 153),
		{t = [[0.007, 0.1, 0.56, 682, 110, 0.012, 34]]}, ticks(0.012, 0.138, 0.73, 3710, 4, 0.83)]), 0.59)
	r.light_finds = take("click", mix([blow(0, 0.083, 0.96, 3460, 144), {t = [[0, 0.2, 0.54, 214, 120, 0.014, 21]]},
		ticks(0.019, 0.182, 0.69, 2300, 5, 0.99)]), 0.72)
	r.rush_front = take("wall_crash", mix([blow(0, 0.168, 1.37, 3490, 72), blow(0.042, 0.63, 1.67, 1240, 49),
		{t = [[0.004, 0.69, 1.29, 148, 36, 0.003, 7]]}, sweep(0.04, 0.847, 0.84, 2260, 463, 0.23),
		ticks(0.068, 0.61, 0.78, 1360, 14, 0.94)]), 0.74)
	r.many_throats = take("scream", mix([{v = [[0, 0.69, 0.86, 74, 181, 0.61, 0.06, 0.88]]},
		{v = [[0.085, 0.96, 0.97, 178, 58, 0.42, 0.83, 0.21]]}, {v = [[0.21, 0.85, 0.81, 138, 279, 0.62, 0.23, 0.87]]},
		{v = [[0.354, 0.96, 0.62, 87, 48, 0.53, 0.76, 0.12]]}, sweep(0.091, 0.864, 0.97, 1280, 4150, 0.26)]), 0.89)
	r.rush_brute = take("roar", mix([{v = [[0, 0.81, 0.92, 96, 44, 0.41, 0.94, 0.28]]},
		{v = [[0.087, 0.68, 0.73, 61, 131, 0.58, 0.35, 0.86]]}, ring(0.044, 0.76, 0.48, 219),
		blow(0.13, 0.48, 1.39, 1080, 46)]), 0.71)
	r.rush_heel = take("stomp", mix([blow(0, 0.46, 1.46, 1290, 48), blow(0.106, 0.21, 0.91, 1840, 94),
		ring(0.052, 0.46, 0.51, 172), ticks(0.057, 0.26, 0.66, 972, 6, 0.96)]), 0.82)
	r.rush_out = take("effort", mix([sweep(0, 0.98, 1.12, 2740, 479, 0.16),
		{v = [[0, 0.56, 0.43, 123, 53, 0.7, 0.47, 0.04]]}, sweep(0.736, 0.32, 0.57, 698, 2310, 0.46)]), 0.54)
	r.rush_palm = take("palm", mix([blow(0, 0.11, 1.18, 3310, 96), blow(0.041, 0.24, 0.89, 1200, 68),
		ticks(0.011, 0.141, 0.61, 1940, 4, 0.91)]), 0.71)
	r.glass_hands = take("palm", mix([blow(0, 0.17, 1.34, 2400, 73), ring(0.012, 0.331, 0.73, 518),
		ring(0.033, 0.19, 0.32, 1880), ticks(0.051, 0.193, 0.58, 2430, 5, 0.91)]), 0.69)
	r.rush_hinge = take("strain", mix([{t = [[0, 0.32, 0.54, 199, 487, 0.17, 6]]}, ring(0.076, 0.25, 0.57, 311),
		ticks(0.036, 0.26, 0.81, 940, 7, 0.98), blow(0.141, 0.193, 0.87, 910, 76)]), 0.59)
	r.rush_grave = take("dig", mix([sweep(0, 0.33, 0.86, 2190, 417, 0.27), blow(0.067, 0.247, 1.04, 1310, 64),
		ticks(0.044, 0.29, 0.77, 1190, 9, 0.81)]), 0.72)
	r.rush_entry = take("lunge", mix([{v = [[0, 0.394, 0.89, 73, 197, 0.57, 0.29, 0.89]]},
		blow(0.059, 0.238, 1.19, 1820, 71), sweep(0.041, 0.39, 0.78, 3110, 687, 0.16)]), 0.79)
	r.swallows_all = take("gurgle", mix([{v = [[0, 1.18, 0.87, 163, 53, 0.56, 0.71, 0.15]]},
		{v = [[0.062, 1.07, 0.54, 67, 157, 0.61, 0.07, 0.83]]}, sweep(0.017, 1.11, 1.17, 680, 4810, 0.81),
		{t = [[0.038, 1.12, 0.76, 51, 112, 0.72, 1.6]]}, ticks(0.693, 0.392, 0.71, 1240, 11, 0.96)]), 0.48)
	r.last_cry = take("scream", mix([{v = [[0, 0.32, 1.03, 98, 282, 0.55, 0.48, 0.93]]},
		{v = [[0.049, 0.743, 0.97, 177, 58, 0.47, 0.92, 0.19]]}, {v = [[0.18, 0.48, 0.55, 331, 193, 0.63, 0.66, 0.23]]},
		sweep(0.043, 0.531, 0.79, 4910, 820, 0.14)]), 1.1)
	r.last_burst = take("chest", mix([blow(0, 0.163, 1.43, 3980, 81), blow(0.054, 0.38, 1.49, 1380, 43),
		sweep(0.043, 0.57, 0.98, 2810, 342, 0.16), ticks(0.027, 0.518, 0.94, 1820, 17, 0.97),
		{t = [[0.028, 0.62, 1.19, 127, 32, 0.006, 7]]}]), 0.88)
	r.many_throats.body.echo = [[0.156, 0.37], [0.373, 0.19]]
	r.last_cry.body.echo = [[0.133, 0.29]]

static func bells(r: Dictionary) -> void:
	r.gallows_bell = take("hammer", mix([blow(0, 0.121, 0.89, 3310, 97), ring(0, 2.1, 0.88, 203),
		ring(0.003, 1.78, 0.78, 417), ring(0.007, 1.35, 0.69, 521), ring(0.003, 1.19, 0.45, 811),
		ring(0.01, 0.78, 0.29, 1383)]), 0.26)
	r.fire_bell = take("lock", mix([blow(0, 0.076, 0.94, 4870, 151), ring(0, 0.97, 0.74, 486),
		ring(0.007, 0.88, 0.64, 1013), ring(0.004, 0.74, 0.49, 1267), ring(0.002, 0.56, 0.32, 1874),
		ring(0.01, 0.34, 0.23, 2670)]), 0.36)
	r.ship_bell = take("clack", mix([blow(0, 0.106, 0.96, 3770, 115), ring(0, 1.65, 0.91, 329),
		ring(0.003, 1.49, 0.64, 667), ring(0.015, 1.16, 0.48, 798), ring(0.003, 0.83, 0.36, 1339),
		ring(0.008, 0.72, 0.31, 2096)]), 0.28)
	r.bell_hammer = take("hammer", mix([blow(0, 0.167, 1.28, 3610, 91), ring(0, 0.49, 0.65, 398),
		ticks(0.021, 0.207, 0.59, 1910, 5, 0.91)]), 0.67)
	r.drop_clapper = take("lock", mix([ticks(0, 0.239, 0.91, 1240, 7, 0.99), ring(0, 0.33, 0.63, 614),
		blow(0.414, 0.238, 1.27, 2720, 93), ring(0.423, 0.51, 0.59, 968), blow(0.612, 0.104, 0.66, 2830, 146)]), 0.7)
	r.stop_bell = take("clack", mix([blow(0, 0.177, 1.26, 1240, 62), ticks(0.018, 0.184, 0.73, 1470, 5, 0.93),
		ring(0.006, 0.139, 0.58, 418)]), 0.71)
	r.spent_bell = take("strain", mix([sweep(0, 0.51, 0.76, 2070, 361, 0.22), ring(0.02, 0.792, 0.43, 213),
		{t = [[0.06, 0.75, 0.48, 169, 68, 0.11, 4]]}]), 0.43)
	r.bell_scuff = take("grind", mix([blow(0, 0.127, 0.97, 1890, 112), ring(0, 0.39, 0.48, 521),
		sweep(0.034, 0.221, 0.86, 3200, 693, 0.21)]), 0.6)

static func deathbell(r: Dictionary) -> void:
	r.hoist_bell = take("gears", mix([blow(0, 0.19, 1.2, 2280, 98), ticks(0, 0.42, 0.8, 930, 4, 0.24),
		ticks(0.38, 0.97, 0.79, 1430, 19, 0.24), ticks(1.39, 0.28, 0.74, 781, 3, 0.11),
		sweep(0.06, 1.57, 0.89, 1160, 310, 0.18), {t = [[0.03, 1.57, 0.52, 67, 157, 0.21, 6]]}, ring(0.14, 1.33, 0.42, 342)]), 0.44)
	r.lock_frame = take("lock", mix([blow(0, 0.254, 1.27, 2260, 59), blow(0.1, 0.23, 0.68, 3380, 106),
		ring(0.01, 0.71, 0.69, 337), ring(0.1, 0.63, 0.56, 687), ticks(0.17, 0.31, 0.57, 1100, 5, 0.89)]), 0.7)
	r.wake_bronze = take("hammer", mix([blow(0, 0.16, 1.22, 4720, 75), ring(0.002, 3.55, 0.8, 127),
		ring(0.003, 3.4, 0.65, 255), ring(0.004, 3.3, 0.58, 258), ring(0.004, 2.67, 0.65, 313),
		ring(0.009, 2.45, 0.57, 512), ring(0.009, 2.67, 0.81, 686), ring(0.014, 0.71, 0.41, 1357)]), 0.28)
	r.toll_reply = take("strain", mix([ring(0, 2.1, 0.55, 127), ring(0.023, 1.85, 0.81, 256),
		ring(0.04, 1.61, 0.56, 312), ring(0.083, 1.44, 0.59, 499), ring(0.036, 1.08, 0.27, 1319)]), 0.29)
	r.death_knell = take("slam", mix([blow(0, 0.22, 1.25, 3860, 69), ring(0, 3.63, 0.94, 93), ring(0, 3.76, 0.8, 190),
		ring(0.003, 3.53, 0.62, 194), ring(0.005, 3.1, 0.84, 237), ring(0.005, 2.9, 0.63, 397),
		ring(0.009, 3.3, 0.87, 524), ring(0.01, 2.9, 0.88, 973), {t = [[0, 1.8, 0.92, 115, 39, 0.15, 3]]}]), 0.41)
	r.answer_dead = take("strain", mix([{v = [[0.39, 1.77, 0.76, 99, 48, 0.58, 0.91, 0.12]]},
		{v = [[0.55, 1.54, 0.52, 188, 87, 0.63, 0.82, 0.12]]}, sweep(0.04, 1.86, 0.65, 1210, 215, 0.1),
		{t = [[0.06, 1.52, 0.64, 83, 38, 0.25, 4]]}]), 0.55)
	r.yield_iron = take("grind", mix([blow(0, 0.17, 0.99, 3220, 63), ring(0, 0.53, 0.49, 179),
		sweep(0.043, 0.56, 0.95, 3310, 689, 0.21), ring(0.123, 0.48, 0.64, 617), ticks(0.32, 0.29, 0.88, 1280, 7, 0.7)]), 0.52)
	r.sink_bronze = take("wreck", mix([blow(0, 0.39, 1.47, 3120, 69), blow(0.07, 0.35, 0.89, 3120, 133),
		ticks(0.09, 0.94, 0.86, 981, 19, 0.95), ring(0.01, 1.73, 0.83, 112), ring(0.018, 1.28, 0.92, 239),
		ring(0.023, 1.08, 0.65, 363), ring(0.04, 0.87, 0.47, 837), sweep(0.16, 1.35, 0.75, 2100, 317, 0.2)]), 0.59)

static func dragged(r: Dictionary) -> void:
	# The first tug starts on the very frame the zombie closes a hand. Leave the
	# first tenth of the tug clear for the leather tightening round the ankle.
	r.last_blow = take("backfall", mix([blow(0, 0.24, 1.4, 2900, 61), blow(0.056, 0.35, 0.93, 890, 48),
		{v = [[0.025, 0.34, 1.2, 201, 58, 0.6, 0.7, 0.04]]}, sweep(0.08, 0.52, 0.81, 2600, 290, 0.13)]), 0.68)
	r.looks_down = take("pant", mix([sweep(0, 0.61, 0.95, 410, 2960, 0.66),
		{v = [[0.073, 0.53, 0.77, 71, 106, 0.81, 0.09, 0.48]]}, blow(0.397, 0.062, 0.85, 3370, 271),
		ticks(0.424, 0.055, 0.66, 1260, 3), sweep(0.64, 0.41, 0.63, 1800, 490)]), 0.82, 1)
	r.ankle_lock = take("grasp", mix([blow(0, 0.14, 1.06, 3340, 86), sweep(0.012, 0.19, 1.05, 690, 4210, 0.52),
		{v = [[0.028, 0.117, 0.62, 191, 323, 0.53, 0.02, 0.33]]}, blow(0.12, 0.14, 1.3, 5260, 108),
		ticks(0.126, 0.061, 0.82, 1700, 4), blow(0.149, 0.17, 0.84, 1160, 59)]), 0.81)
	r.body_drag = []
	# Coat grinding over grit, hip snagging and letting go, or a wet slide.
	for i in 3:
		var t: float = [0.41, 0.28, 0.51][i]
		var skid := mix([sweep(0, t + 0.13, 1.2, 570, 2650, 0.4), sweep(0.11, t, 0.94, 3620, 348, 0.27),
			blow(t, 0.2, 0.92, 940, 57), ticks(0.08, t, 0.48, 847, 12 + i * 3, 0.98),
			sweep(t, 0.21, 0.71, 1670, 460, 0.08)])
		if i == 0:
			skid = mix([skid, ticks(0.15, 0.3, 0.43, 2400, 17, 0.96)])
		elif i == 1:
			skid = mix([skid, blow(0.12, 0.15, 0.91, 2330, 89), sweep(t + 0.05, 0.26, 1.18, 690, 3960, 0.38)])
		else:
			skid = mix([skid, {v = [[0.14, 0.31, 0.62, 96, 49, 0.82, 0.51, 0.08]]}, ticks(0.29, 0.19, 0.78, 470, 9)])
		var sound := take(["shuffle", "backfall", "rip"][i], skid, 0.56, i)
		sound.delay = 0.105
		r.body_drag.append(sound)
	r.over_bones = take("squelch", mix([blow(0, 0.24, 1, 1040, 62), ticks(0.04, 0.139, 0.77, 621, 6),
		sweep(0.08, 0.32, 0.81, 3310, 492)]), 0.94, 1)
	r.boot_torn = take("tear_free", mix([sweep(0, 0.2, 1.12, 1310, 4880, 0.61), ticks(0.047, 0.123, 1, 2470, 6, 0.91),
		blow(0.174, 0.13, 1.17, 5540, 142), sweep(0.183, 0.19, 0.98, 3600, 512, 0.06),
		ring(0.19, 0.21, 0.35, 1280)]), 0.69)
	r.empty_boot = take("step", mix([blow(0, 0.125, 0.97, 2310, 141), blow(0.081, 0.12, 0.82, 1220, 91),
		ticks(0.102, 0.13, 0.32, 1800, 3)]), 0.64)
	r.boot_teeth = take("skull", mix([blow(0, 0.25, 1.4, 3130, 68), blow(0.043, 0.095, 1.14, 6210, 147),
		ticks(0.071, 0.14, 0.94, 1940, 8), ticks(0.232, 0.29, 0.48, 2730, 5, 0.98)]), 0.83)
	r.dig_glove = take("palm", mix([blow(0, 0.18, 1.03, 2380, 113), sweep(0.04, 0.27, 0.96, 4510, 710),
		ticks(0.09, 0.17, 0.59, 1130, 7)]))
	r.glove_grit = take("spall", mix([sweep(0, 0.29, 1.14, 560, 3710, 0.46),
		ticks(0.043, 0.203, 0.73, 1390, 12, 1), blow(0.192, 0.09, 0.62, 1810, 179)]), 0.46)
	r.glove_off = take("snap", mix([blow(0, 0.145, 1, 4540, 91), sweep(0.01, 0.24, 0.98, 4450, 490, 0.12),
		ticks(0.055, 0.22, 0.74, 1840, 9)]))
	r.air_back = take("pant", mix([sweep(0, 0.51, 1.03, 720, 3900, 0.27),
		{v = [[0, 0.25, 1, 69, 174, 0.53, 0.05, 0.82]]}, sweep(0.52, 0.42, 0.6, 2440, 470)]), 0.95, 2)
	r.over_shoulder = take("hoist", mix([blow(0, 0.26, 1, 1170, 66), sweep(0, 0.57, 1.15, 360, 3640, 0.68),
		{v = [[0.043, 0.46, 1.07, 62, 161, 0.79, 0.16, 0.89]], t = [[0.15, 0.47, 0.81, 209, 39, 0.16, 3]]},
		sweep(0.375, 0.26, 0.94, 2210, 210, 0.21)]), 0.66)
	r.over_rail = take("hammer", mix([blow(0, 0.18, 1, 1810, 78), ring(0.009, 0.52, 0.87, 419),
		sweep(0.026, 0.38, 0.96, 2940, 590)]), 0.42)
	r.deck_spill = take("slam", mix([blow(0, 0.33, 1.26, 1890, 49), ring(0, 0.68, 0.79, 175),
		blow(0.093, 0.17, 0.84, 3120, 96), ring(0.1, 0.47, 0.66, 442), ticks(0.13, 0.32, 0.58, 740, 6)]))

static func falling(r: Dictionary) -> void:
	r.fall_wind = {rate = 16000, loud = 0.94, drive = 1.49, sustain = true,
		n = [[0, 3.4, 1.21, 510, 340, 84, 0.17, 0.035], [0, 3.4, 0.51, 1150, 2750, 481, 0.3, 0.03],
			[0.34, 1.05, 0.65, 3220, 690, 382, 0.38, 0.8], [1.61, 0.92, 0.51, 740, 3480, 309, 0.47, 0.6]],
		t = [[0, 3.4, 0.22, 199, 237, 0.65, 0.3], [0.55, 2.15, 0.11, 471, 388, 0.7, 0.22]]}
	r.wall_glove = mix([sweep(0, 1.56, 1.21, 3170, 1290, 0.1), sweep(0.19, 1.24, 0.83, 1280, 4900),
		ticks(0, 1.49, 0.64, 968, 71, 1), ticks(0.013, 1.49, 0.48, 3060, 46, 1),
		ring(0.11, 0.27, 0.47, 1760), ring(0.82, 0.14, 0.54, 1382)]).merged({rate = 22050, loud = 0.91, drive = 1.6, sustain = true})
	r.air_lost = take("hurt", mix([sweep(0.04, 0.52, 1.15, 1440, 255, 0.16),
		{v = [[0, 0.39, 0.94, 184, 67, 0.73, 0.83, 0.09]]}]), 0.7)
	r.sill_past = take("swing", mix([sweep(0, 0.25, 1, 2470, 286, 0.42),
		{t = [[0, 0.23, 0.62, 412, 97, 0.091, 4]]}]), 0.4)
	# A different half-heard room behind each lit window.
	r.room_past = [
		take("scream", mix([sweep(0, 0.23, 1.2, 1720, 291), {v = [[0, 0.18, 0.92, 435, 214, 0.59, 0.73, 0.12]]}]), 0.57),
		take("casing", mix([sweep(0, 0.24, 1.2, 2250, 384), ring(0.027, 0.14, 0.6, 1230), ticks(0.062, 0.133, 0.61, 2510, 6)]), 0.34),
		take("hiss", mix([sweep(0, 0.22, 1, 2520, 295), {v = [[0.024, 0.126, 0.93, 124, 93, 0.39, 0.73, 0.18]]},
			{t = [[0, 0.156, 0.29, 921, 607, 0.04, 3]]}]), 0.35)]
	r.window_lunge = take("effort", sweep(0, 0.185, 1, 451, 2790, 0.55), 0.71)
	r.boots_through = broken_window(true)
	r.skull_floor = take("backfall", mix([blow(0, 0.16, 1.47, 1840, 48), blow(0.026, 0.1, 0.94, 740, 87),
		{t = [[0.005, 0.149, 1.12, 138, 34, 0.003, 17]]}]), 0.61)
	r.spine_wall = take("crack", mix([blow(0, 0.26, 1.3, 3110, 64), ticks(0.023, 0.12, 1, 1320, 6),
		sweep(0.08, 0.41, 0.88, 3760, 315), blow(0.122, 0.21, 0.71, 1370, 91)]))
	r.falling_cry = take("scream", mix([{v = [[0.021, 0.81, 1, 106, 329, 0.52, 0.03, 0.94]]},
		sweep(0, 0.71, 0.79, 2350, 512)]), 0.75, 1)
	r.face_in_wind = take("snarl", mix([blow(0, 0.14, 1.16, 2200, 76), ticks(0.05, 0.13, 0.61, 1320, 6),
		{v = [[0.041, 0.58, 1, 166, 52, 0.58, 0.88, 0.11]]}]))
	r.stairs_below = take("gears", mix([sweep(0, 1.81, 1, 1220, 190, 0.41), ring(0.1, 1.84, 0.52, 197),
		ring(0.17, 1.63, 0.41, 403), blow(1.32, 0.69, 0.85, 770, 48)]), 0.39)
	r.cradle_drop = take("wreck", mix([blow(0, 0.26, 1.21, 3680, 63), ring(0.033, 0.85, 0.82, 281),
		ticks(0.06, 0.46, 0.91, 1260, 8), blow(0.229, 0.38, 1.08, 1760, 72), ring(0.23, 0.65, 0.52, 781)]))
	r.cradle_lift = take("hoist", mix([sweep(0, 0.42, 0.97, 791, 3340, 0.45), ticks(0.03, 0.26, 0.85, 1020, 5),
		blow(0.28, 0.17, 0.92, 1740, 93)]))
	r.taken_together = take("run", mix([blow(0, 0.22, 1, 1570, 69), blow(0.14, 0.19, 0.89, 1940, 103),
		{v = [[0.04, 0.7, 0.93, 98, 241, 0.49, 0.08, 0.9], [0.15, 0.69, 0.73, 286, 96, 0.62, 0.9, 0.2]]}]))
	r.grave_mouth = take("dig", mix([sweep(0, 0.79, 1, 274, 2130, 0.46), ticks(0.071, 0.61, 0.72, 512, 17),
		{v = [[0.16, 0.93, 0.67, 67, 42, 0.8, 0.13, 0.63]]}]))
	r.earth_back = take("kneel", mix([blow(0, 0.35, 1.26, 1190, 54), sweep(0.06, 0.54, 1, 1710, 351),
		{v = [[0.04, 0.23, 0.71, 122, 61, 0.68, 0.81, 0.09]]}]))
	r.eyes_full = take("dig", mix([ticks(0, 0.31, 0.62, 573, 19, 1), sweep(0, 0.44, 1.07, 2760, 245),
		blow(0.083, 0.2, 0.96, 1320, 83)]))
	r.grave_seal = take("slam", mix([blow(0, 0.4, 1, 1130, 48), blow(0.121, 0.21, 0.79, 780, 81), ring(0, 0.48, 0.45, 159)]))
	r.earth_gives = take("splinter", mix([ticks(0, 0.22, 0.92, 856, 8), blow(0.09, 0.19, 1.15, 2910, 62),
		sweep(0.11, 0.51, 1.05, 2400, 225)]))

static func pursuit(r: Dictionary) -> void:
	# Girders at uneven spacings fold into a continuous growl. At a distance
	# the knocks are slow and separate. The same loop races as the collapse catches the player.
	var parts := [{n = [[0, 4.5, 1.24, 284, 427, 42, 0.23, 0.026], [0, 4.5, 0.61, 728, 480, 152, 0.16, 0.03]]}]
	for i in 21:
		var at := 0.2 * i + randf_range(0, 0.14)
		var h := randf_range(62, 118)
		parts.append(blow(at, randf_range(0.16, 0.46), randf_range(0.52, 1.23), h * 6.5, h))
		if i % 3 == 1:
			parts.append(ring(at, 0.58, 0.54, h * 2.8))
	for at: float in [0.13, 1.93, 3.14]:
		parts.append(sweep(at, 1.1, 0.76, 375, 1090, 0.57))
		parts.append({v = [[at, 1.19, 0.52, 105, 46, 0.75, 0.45, 0.06]]})
	r.tower_grind = mix(parts).merged({rate = 12000, drive = 1.91, loud = 0.92, sustain = true, dull = 1450})
	r.crown_break = take("wreck", mix([blow(0, 0.43, 1.14, 2570, 55), ring(0.043, 1.83, 0.77, 174),
		ring(0.127, 1.49, 0.64, 381), ticks(0.143, 0.81, 0.63, 840, 13, 1), blow(0.59, 0.59, 1.32, 1640, 47),
		sweep(0.46, 1.67, 1.2, 1890, 240, 0.18)]), 0.69)
	r.floor_rips = take("wall_crash", mix([sweep(0, 0.43, 0.94, 572, 2120, 0.53), ticks(0.02, 0.3, 0.89, 675, 8),
		blow(0.21, 0.61, 1.3, 2760, 58), ring(0.24, 0.72, 0.62, 215), sweep(0.26, 0.87, 1, 1650, 229)]), 0.68)
	r.floor_folds = []
	for i in 3:
		var t := 0.085 + 0.061 * i
		r.floor_folds.append(take(["debris", "wreck", "spall"][i], mix([blow(0, 0.23, 1, 1170 + 580 * i, 61 + i * 21),
			blow(t, 0.27, 0.81, 833, 47), ticks(t, 0.34, 0.51, 617 + i * 281, 9, 1), sweep(t, 0.45, 0.69, 1820, 361)]), 0.68, i))
	r.above_gives = take("strain", mix([ring(0, 1.17, 0.64, 283), sweep(0, 1.37, 1.07, 1290, 241),
		{v = [[0, 0.92, 0.73, 131, 47, 0.61, 0.78, 0.12]]}, blow(0.57, 0.51, 1.02, 1300, 58)]), 0.54)
	r.smothers = take("kneel", mix([blow(0, 0.41, 1.18, 761, 52), sweep(0, 0.6, 1, 3110, 165, 0.09),
		{v = [[0.031, 0.41, 0.83, 137, 51, 0.67, 0.78, 0.03]]}]))
	r.dust_cough = take("pant", mix([{v = [[0.01, 0.18, 0.96, 125, 66, 0.6, 0.9, 0.12], [0.22, 0.13, 0.79, 101, 54, 0.7, 0.76, 0.1]]},
		sweep(0.013, 0.32, 1.07, 2840, 590, 0.12)]), 0.61)
	r.tomb_weight = take("slam", mix([blow(0, 0.39, 1.37, 1880, 56), blow(0.081, 0.33, 1.05, 950, 42),
		ticks(0.05, 0.18, 0.72, 572, 9), ring(0.04, 0.49, 0.47, 191)]))

static func wreckage(r: Dictionary) -> void:
	r.slab_warn = take("spall", mix([ticks(0, 0.29, 0.58, 1950, 4, 1), ticks(0.28, 0.32, 0.75, 1390, 12, 1),
		sweep(0.26, 0.39, 0.8, 850, 3410, 0.57), blow(0.6, 0.13, 1.12, 3980, 129),
		sweep(0.66, 0.56, 0.9, 640, 1920, 0.68)]), 0.46)
	r.slab_slam = take("wall_crash", mix([blow(0, 0.44, 1.42, 2720, 57), blow(0.044, 0.4, 1.21, 1070, 43),
		ticks(0.077, 0.54, 0.7, 1240, 15, 1), sweep(0.08, 0.62, 0.89, 1950, 292)]), 0.74)
	r.body_fall = take("knee", mix([blow(0, 0.24, 1.23, 1420, 56), blow(0.047, 0.13, 0.87, 3800, 108),
		ticks(0.072, 0.25, 0.56, 1200, 5)]), 0.83)
	r.trouser_skid = take("shuffle", mix([sweep(0, 0.48, 1.18, 3210, 511, 0.13),
		ticks(0.04, 0.36, 0.55, 920, 17, 1), blow(0.074, 0.13, 0.67, 1790, 94)]), 0.77, 1)
	r.boot_brake = take("step", mix([sweep(0, 0.24, 1.08, 2120, 410, 0.18), blow(0.061, 0.14, 0.93, 2710, 93),
		blow(0.15, 0.21, 1.07, 1380, 67)]), 0.71)
	r.through_stone = take("wreck", mix([blow(0, 0.31, 1.38, 3700, 69), ticks(0.024, 0.18, 0.74, 1440, 11),
		sweep(0.038, 0.35, 0.81, 3300, 615)]), 0.8)
	r.slab_crush = take("squelch", mix([blow(0, 0.25, 1.42, 1730, 49), ticks(0.003, 0.12, 0.99, 945, 7),
		sweep(0.023, 0.27, 0.98, 2910, 415)]), 0.88, 1)
	r.crate_loose = take("splinter", mix([blow(0, 0.19, 0.93, 1130, 73), ticks(0.092, 0.32, 0.61, 1080, 7, 1),
		sweep(0.059, 0.49, 0.92, 445, 2130, 0.63), blow(0.45, 0.12, 1, 3410, 119)]), 0.59)
	r.crate_burst = take("splinter", mix([blow(0, 0.32, 1.33, 2310, 53), blow(0.067, 0.17, 1.07, 4980, 119),
		ticks(0.04, 0.42, 0.85, 1250, 13, 1), sweep(0.09, 0.54, 0.85, 3140, 350)]), 0.9)
	r.crate_blow = take("shoulder", mix([blow(0, 0.23, 1.31, 1740, 59),
		{v = [[0.028, 0.281, 1.17, 158, 45, 0.61, 0.76, 0.06]]}, sweep(0.034, 0.45, 1, 2460, 369)]), 0.73)
	r.wall_peel = take("strain", mix([ticks(0, 0.25, 0.89, 1130, 9), sweep(0.02, 0.67, 1.13, 2410, 368, 0.3),
		{v = [[0.13, 0.59, 0.91, 129, 44, 0.83, 0.75, 0.21]]}, ticks(0.52, 0.21, 0.91, 1610, 8)]), 0.62)
	r.wall_flat = take("slam", mix([blow(0, 0.29, 1.4, 3690, 61), blow(0.019, 0.43, 1.25, 2400, 49),
		sweep(0.029, 0.84, 1, 2510, 260, 0.15), ticks(0.09, 0.49, 0.61, 860, 11, 1)]), 0.8)
	r.pipe_rack = take("hammer", mix([blow(0, 0.21, 1, 3960, 73), ring(0, 0.56, 0.87, 317),
		ring(0.12, 0.55, 0.92, 357), ring(0.24, 0.45, 0.85, 563), ticks(0.13, 0.39, 0.8, 1710, 6)]), 0.64)
	r.pipe_stop = take("collision", mix([blow(0, 0.21, 1.3, 3280, 85), ring(0, 0.68, 0.94, 277),
		ring(0.022, 0.53, 0.76, 724), blow(0.114, 0.13, 0.61, 2330, 147)]), 0.44)
	r.crate_slide = mix([sweep(0, 1.79, 1.12, 1950, 490, 0.12), ticks(0, 1.77, 0.59, 730, 57, 1),
		sweep(0.36, 1.39, 1.14, 418, 2680), blow(0.17, 0.23, 0.82, 980, 71), blow(0.86, 0.27, 0.92, 930, 56)]).merged(
		{rate = 16000, loud = 0.9, drive = 1.9, sustain = true})
	var rolls := [sweep(0, 1.8, 0.87, 1630, 397, 0.15)]
	for i in 9:
		var t := 0.2 * i
		rolls.append(blow(t, 0.15, 0.93, 2170, 96))
		rolls.append(ring(t, 0.2, 0.72, 372))
		rolls.append(ring(t + 0.048, 0.13, 0.43, 912))
	r.pipe_roll = mix(rolls).merged({rate = 16000, loud = 0.92, drive = 1.69, sustain = true})

static func escape(r: Dictionary) -> void:
	r.front_tear = take("wall_crash", mix([blow(0, 0.38, 1.4, 3800, 58), ring(0.012, 1.06, 0.83, 216),
		ticks(0.067, 0.89, 0.74, 920, 18, 1), sweep(0.029, 1.41, 1.03, 2300, 230, 0.26),
		blow(0.387, 0.59, 1.32, 1030, 47)]), 0.75)
	r.last_chase = take("scream", mix([{v = [[0, 0.65, 0.99, 167, 73, 0.61, 0.9, 0.13]]},
		{v = [[0.15, 0.81, 0.67, 258, 94, 0.31, 0.78, 0.13]]}, sweep(0, 1.08, 1.04, 1920, 370)]), 0.62)
	r.last_hand = take("grasp", mix([blow(0, 0.14, 1.11, 3710, 104), sweep(0.016, 0.26, 1, 3380, 408),
		ticks(0.04, 0.13, 0.77, 1220, 5), blow(0.094, 0.2, 0.96, 981, 63)]), 0.83)
	r.window_skim = take("shatter", mix([sweep(0, 0.22, 1.03, 3860, 772, 0.26),
		ticks(0.01, 0.16, 0.64, 2800, 10, 1), blow(0.011, 0.13, 0.85, 2430, 123)]), 0.6)
	r.last_air = take("swing", mix([sweep(0, 0.23, 1.04, 2780, 413, 0.07), sweep(0.06, 1.34, 0.37, 441, 1270, 0.47),
		sweep(0.92, 0.47, 0.28, 750, 1710, 0.72)]), 0.41)
	r.home_earth = take("kneel", mix([blow(0, 0.33, 1.24, 1000, 53), ticks(0.008, 0.26, 0.71, 635, 13, 1),
		sweep(0, 0.31, 0.81, 1960, 315, 0.11)]), 0.78)
	r.over_grave = take("wreck", mix([blow(0, 0.41, 1.24, 1930, 61), sweep(0, 1.47, 1.26, 293, 2590, 0.51),
		ticks(0.05, 0.89, 0.77, 930, 23, 1), ring(0.19, 1.03, 0.62, 234), blow(0.55, 0.52, 1.36, 1480, 49)]), 0.81)
	r.tower_lid = take("slam", mix([blow(0, 0.42, 1.43, 2530, 49), blow(0.091, 0.33, 1.12, 890, 42),
		ring(0.03, 0.67, 0.73, 148), sweep(0.029, 0.58, 0.98, 1980, 179, 0.09)]), 0.63)
	r.dawn_dust = take("debris", mix([ticks(0, 0.63, 0.53, 1600, 6, 1), sweep(0, 0.94, 0.54, 1600, 530),
		{t = [[0.54, 0.12, 0.24, 2150, 2380, 0.028, 18]]}, {t = [[0.725, 0.17, 0.19, 2490, 1870, 0.026, 15]]}]), 0.27)
	r.grave_letter = take("hammer", mix([blow(0, 0.078, 1.01, 3370, 148), ring(0.005, 0.33, 0.58, 1060),
		ticks(0.054, 0.18, 0.52, 2140, 6), sweep(0.035, 0.29, 0.85, 4100, 760)]), 0.49)

static func bloodfall(r: Dictionary) -> void:
	r.blood_floor = []
	# Broad sheet, ropy splash and a ragged edge breaking up into beads.
	for i in 3:
		var t: float = [0.041, 0.083, 0.023][i]
		var patter := mix([blow(0, 0.098, 0.94, 2830 + i * 670, 87 + 19 * i),
			sweep(0.012, 0.16, 1.15, 4310, 451, 0.15), blow(t, 0.081, 0.74, 1410, 133),
			ticks(0.023, 0.102, 0.46, 810, 7 + i, 1)])
		for j in 4 + 3 * i:
			var at := randf_range(0.075, 0.29)
			var pitch := randf_range(378, 1250)
			patter = mix([patter, {t = [[at, 0.026, 0.33, pitch, pitch * 2.2, 0.001, 116]]},
				sweep(at, 0.042, 0.38, 2830, 571, 0.05)])
		r.blood_floor.append(take(["grasp", "squelch", "gore"][i], patter, 0.76, i))

static func current_voice(r: Dictionary) -> void:
	# The current catches the zombie's jaw on different parts of a vowel.
	r.strangled = []
	for i in 3:
		var chops := {v = [], n = []}
		var t := 0.0
		for j: int in 4 + i:
			var h: float = randf_range(125, 183) + (j * 37 if i == 0 else -12 * j if i == 1 else randf_range(-44, 52))
			var duration := randf_range(0.031, 0.085)
			chops.v.append([t, duration, 1.18, h, h * 0.75, 0.62, 0.25, 0.03])
			chops.n.append([t, duration, 0.55, 2110, 491, 310, 0.004, 22])
			t += duration + randf_range(0.008, 0.041)
		r.strangled.append(take(["hurt", "snarl", "groan"][i], chops, 0.36, i))

static func empties(r: Dictionary) -> void:
	# Rim, hollow wall, then the mouth. The small shells lose the ring first.
	for shell: Array in [["cannon_brass", 647.0, 0.42, 91.0], ["belt_brass", 1142.0, 0.26, 155.0], ["drone_brass", 2340.0, 0.16, 271.0]]:
		var hz: float = shell[1]
		var tail: float = shell[2]
		var weight: float = shell[3]
		var choices := []
		for i in 3:
			var tilt := randf_range(0.94, 1.07)
			var lip := randf_range(0.012, 0.031)
			choices.append(take("casing", mix([blow(0, 0.11, 1.14, 4870, weight),
				ring(0, tail, 0.82, hz * tilt), ring(0.002, tail * 0.63, 0.57, hz * tilt * 1.84),
				blow(lip, 0.054, 0.72, 6670, weight * 1.48), ring(lip, tail * 0.68, 0.71, hz * 1.28),
				ticks(lip + 0.021, tail * 0.5, 0.27, hz * 1.72, 4, 1)]), 0.41 + i * 0.12, i))
		r[shell[0]] = choices

static func storm(r: Dictionary) -> void:
	r.roof_bolt = take("thunder", mix([blow(0, 0.091, 1.65, 10800, 127), blow(0.014, 0.39, 1.52, 4810, 55),
		blow(0.049, 0.33, 1.31, 1730, 44), ticks(0.015, 0.19, 0.94, 2300, 14, 1),
		sweep(0.116, 0.044, 1.27, 10400, 1960, 0.01), ticks(0.128, 0.078, 0.92, 3150, 7, 1),
		sweep(0.205, 0.083, 1.13, 9170, 750, 0.02), ticks(0.247, 0.164, 0.74, 1780, 8, 1),
		sweep(0.054, 0.96, 1.21, 3140, 252, 0.09)]), 0.45)
	r.lamp_shards = take("shatter", mix([ticks(0.026, 0.59, 0.83, 2430, 14, 1),
		ticks(0.09, 0.86, 0.61, 3480, 18, 1), ring(0.16, 0.31, 0.61, 1450), blow(0.24, 0.13, 0.64, 4910, 172)]), 0.76)
	r.rod_spit = take("ignite", mix([blow(0, 0.032, 1.13, 8310, 341), ticks(0.006, 0.061, 0.81, 2340, 5, 1),
		sweep(0.018, 0.117, 0.81, 7600, 1140, 0.16)]), 0.31)
	r.lamp_sag = take("flare", mix([{t = [[0, 0.49, 0.81, 361, 72, 0.021, 4]]},
		{t = [[0, 0.41, 0.59, 691, 112, 0.008, 6]]}, sweep(0.01, 0.44, 1, 2410, 240, 0.17)]), 0.33)
	r.lamp_return = take("click", mix([ticks(0, 0.19, 0.68, 1460, 8, 1), {t = [[0, 0.27, 0.64, 80, 239, 0.036, 7]]},
		blow(0.247, 0.064, 0.91, 4710, 182), ring(0.25, 0.09, 0.48, 1190)]), 0.28)
	r.sky_tear = take("snap", mix([sweep(0, 0.42, 1.15, 1870, 6900, 0.59), ticks(0.002, 0.411, 0.97, 1760, 29, 1),
		blow(0.087, 0.14, 0.83, 6400, 108), blow(0.306, 0.124, 1.13, 4110, 87)]), 0.38)
	r.tower_trip = take("gears", mix([{t = [[0, 1.58, 0.7, 362, 56, 0.24, 1.7]]},
		sweep(0, 1.53, 1, 1050, 247, 0.26), ring(0.046, 1.67, 0.51, 311)]), 0.21)
	r.lamp_shards.delay = 0.51
	# Only the near tower has a leading edge. Behind a cloud even the
	# first swell comes in slowly, without the attack of a recording.
	r.city_crack = []
	r.city_roll = []
	for i in 3:
		var echo := randf_range(0.18, 0.41)
		r.city_crack.append(take("thunder", mix([blow(0, 0.128, 1.18, 7770, 93),
			blow(0.034, 0.43, 1.3, 2820, 58), ticks(0.038, 0.26, 0.89, 1630, 19, 1),
			blow(echo, 0.6, 0.93, 1770, 54), sweep(0.11, 1.9, 1.09, 2100, 184, 0.14),
			sweep(echo + 0.46, 1.51, 0.73, 802, 171)]), 0.74, i))
		r.city_roll.append(mix([sweep(0, 1.77, 1.11, 1080, 238, 0.18),
			sweep(echo, 2.17, 1.16, 683, 165), sweep(echo + 0.79, 1.62, 0.88, 372, 181),
			{t = [[0, 2.37, 0.46, 97, 38, 0.34, 1.3]]}]).merged({rate = 12000, loud = 0.92, drive = 1.81}))
	r.fork_reply = take("thunder", mix([blow(0, 0.3, 1.04, 3470, 55), sweep(0, 1.36, 1, 1840, 268)]), 0.53, 2)
	r.cloud_roll = mix([sweep(0, 2.6, 1, 238, 520, 0.37), sweep(0.78, 2.39, 1.09, 437, 153, 0.45),
		sweep(0.28, 2.04, 0.73, 641, 203, 0.21)]).merged({rate = 11025, loud = 0.87, drive = 1.58})

static func on_the_rim(r: Dictionary) -> void:
	r.drop_breath = take("pant", mix([sweep(0, 0.26, 1.1, 650, 4140, 0.54),
		{v = [[0.026, 0.22, 1.1, 85, 234, 0.38, 0.03, 0.67]]}]), 0.53, 1)
	r.feet_out = take("swing", mix([sweep(0, 0.39, 1.4, 2840, 210, 0.19),
		{t = [[0.021, 0.4, 0.8, 236, 39, 0.028, 8]]}]), 0.39)
	r.heel_check = take("step", mix([blow(0, 0.12, 1, 1940, 113), sweep(0.027, 0.3, 1.1, 2990, 467),
		ticks(0.055, 0.39, 0.72, 1540, 6)]), 0.6)
	r.hip_stone = take("shoulder", mix([blow(0, 0.32, 1.3, 1450, 61), blow(0.043, 0.15, 0.86, 3190, 129),
		ticks(0.09, 0.43, 0.69, 2094, 9)]), 0.53)
	r.rim_slap = take("palm", mix([blow(0, 0.132, 1.52, 6450, 141), blow(0.013, 0.234, 1.17, 1350, 66),
		ticks(0.031, 0.17, 0.86, 3160, 6)]), 0.69, 1)
	r.arm_catch = take("snap", mix([blow(0, 0.29, 1.21, 1410, 53), blow(0.023, 0.17, 0.88, 4300, 126),
		ring(0.053, 0.23, 0.44, 737), ticks(0.037, 0.2, 0.45, 1734, 4)]), 0.66)
	r.air_punched = take("hurt", mix([{v = [[0, 0.18, 0.97, 164, 69, 0.67, 0.91, 0.16]]},
		sweep(0.044, 0.53, 1.08, 3320, 530, 0.11)]), 0.63, 1)
	r.hand_creep = take("shuffle", mix([sweep(0, 0.19, 1, 3710, 683, 0.16), ticks(0.003, 0.26, 0.94, 2230, 13),
		ticks(0.13, 0.31, 0.54, 981, 4)]), 0.37)
	r.hand_skids = take("grind", mix([blow(0, 0.154, 1, 2630, 78), sweep(0, 0.24, 1.22, 1110, 4550, 0.63),
		ticks(0, 0.24, 0.94, 2340, 23, 0.95), blow(0.178, 0.19, 0.93, 1740, 97), ticks(0.211, 0.41, 0.83, 930, 7)]), 0.36)
	r.arm_tight = take("effort", mix([{v = [[0.03, 0.41, 0.76, 81, 148, 0.61, 0.12, 0.72]]},
		sweep(0, 0.56, 0.8, 2460, 530)]), 0.78)
	r.arm_shaking = take("pant", mix([{v = [[0, 0.23, 0.81, 111, 221, 0.76, 0.12, 0.82]]},
		{v = [[0.29, 0.22, 0.87, 195, 82, 0.73, 0.87, 0.11]]}, sweep(0.14, 0.6, 0.98, 1670, 3930)]), 0.69, 2)
	r.rim_block = take("impact", mix([blow(0, 0.11, 1, 1320, 122), sweep(0.026, 0.25, 1, 3480, 590)]), 0.67)
	r.reach_wide = take("grasp", mix([sweep(0, 0.23, 1.1, 863, 4380, 0.22), ticks(0.045, 0.16, 0.78, 2210, 6)]), 0.56)
	r.next_hold = take("knuckle", mix([blow(0, 0.126, 1.29, 4320, 124), blow(0.026, 0.17, 0.81, 1460, 98),
		ticks(0.05, 0.18, 0.63, 2290, 8)]), 0.6)
	r.elbow_up = take("hoist", mix([{v = [[0.01, 0.43, 0.94, 81, 165, 0.68, 0.18, 0.72]]},
		sweep(0, 0.39, 1.14, 3805, 767), ticks(0.09, 0.27, 0.6, 1211, 9)]), 0.7)
	r.knee_over = take("kneel", mix([blow(0, 0.19, 1.3, 2160, 77), sweep(0.044, 0.34, 0.88, 3180, 480),
		ticks(0.041, 0.27, 0.76, 2170, 11)]), 0.62)
	r.safe_boots = take("step", mix([blow(0, 0.23, 1.1, 1900, 63), blow(0.139, 0.21, 0.94, 2250, 86),
		sweep(0.19, 0.46, 0.59, 2810, 720)]), 0.7, 2)
	r.wake_stone = take("thud", mix([blow(0, 0.32, 1.2, 1500, 63), sweep(0.06, 0.45, 0.72, 1540, 437),
		{v = [[0.17, 0.47, 0.78, 83, 169, 0.64, 0.13, 0.65]]}]), 0.66)
	r.wrist_lock = take("grasp", mix([blow(0, 0.17, 1, 2900, 115), sweep(0.02, 0.32, 1.15, 930, 3400, 0.17),
		blow(0.13, 0.24, 0.83, 1750, 85)]), 0.82, 1)
	r.grip_opens = take("squirm", mix([sweep(0, 0.21, 1, 3610, 930), ticks(0, 0.23, 0.7, 1480, 6)]), 0.35)
	r.wrist_gone = take("shuffle", mix([sweep(0, 0.29, 1, 3120, 400, 0.07), ticks(0, 0.14, 0.74, 2760, 5),
		{t = [[0, 0.29, 0.43, 356, 72, 0.02, 9]]}]), 0.42)
	r.friend_heave = take("effort", mix([sweep(0, 0.52, 1.0, 456, 2534, 0.47),
		{v = [[0, 0.64, 1.22, 79, 164, 0.82, 0.05, 0.86]]}, blow(0.36, 0.243, 0.95, 1590, 91)]), 0.65, 2)
	# Contact ends when the shoulder takes the load, 240 ms after the slap.
	r.rim_grind = mix([sweep(0.039, 0.18, 0.97, 3150, 630, 0.24), ticks(0.027, 0.078, 0.83, 1300, 10, 1),
		ticks(0.141, 0.068, 1.06, 720, 7, 1), {t = [[0.08, 0.14, 0.67, 475, 124, 0.066, 8]]}]).merged({rate = 22050, loud = 0.93, drive = 1.7})
	r.ledge_wind = {rate = 16000, loud = 0.9, drive = 1.36, sustain = true,
		n = [[0, 4.7, 0.91, 560, 940, 197, 0.43, 0.04], [0.21, 3.76, 0.36, 1790, 410, 365, 0.83, 0.51],
			[1.35, 3.1, 0.46, 485, 2490, 234, 1.62, 0.43]], t = [[0.64, 2.8, 0.105, 610, 546, 0.98, 0.59]]}

static func above_your_hand(r: Dictionary) -> void:
	r.rim_knuckles = take("knuckle", mix([blow(0, 0.135, 1, 3410, 140), blow(0.118, 0.23, 0.86, 1530, 97),
		ticks(0.146, 0.25, 0.72, 2250, 8)]), 0.62)
	r.sole_up = take("step", mix([blow(0, 0.19, 1, 2090, 86), sweep(0.058, 0.22, 1.24, 4300, 845),
		ring(0.12, 0.26, 0.38, 914)]), 0.57)
	r.raised_boot = take("lock", mix([blow(0, 0.103, 1, 4340, 124), ring(0.015, 0.23, 0.6, 1130),
		blow(0.115, 0.16, 0.85, 2600, 98), ring(0.122, 0.25, 0.6, 1510),
		sweep(0.16, 0.41, 1.21, 650, 3210, 0.61), {v = [[0.21, 0.38, 1.27, 132, 314, 0.75, 0.26, 0.91]]}]), 0.44)
	r.boot_arc = take("swing", mix([sweep(0, 0.102, 1.2, 5110, 840, 0.47),
		{t = [[0, 0.103, 0.58, 470, 93, 0.04, 10]]}]), 0.3)
	r.crush_glove = take("crack", mix([blow(0, 0.23, 1.21, 2360, 79), blow(0.043, 0.125, 1.05, 5520, 147),
		ticks(0.05, 0.17, 1, 1630, 13), sweep(0.15, 0.32, 1.1, 785, 3530),
		{v = [[0.08, 0.28, 1.1, 201, 67, 0.66, 0.94, 0.14]]}]), 0.71)
	r.sole_stone = take("spall", mix([blow(0, 0.25, 1.3, 4900, 105), ring(0.01, 0.25, 0.66, 726),
		ticks(0.049, 0.55, 0.85, 2470, 9)]), 0.5)
	r.rim_stagger = take("teeter", mix([blow(0, 0.124, 1.1, 2970, 84), sweep(0.04, 0.43, 0.83, 3134, 510),
		{v = [[0.07, 0.48, 0.91, 93, 238, 0.66, 0.08, 0.78]]}]), 0.61)
	r.snatch_ankle = take("grasp", mix([blow(0, 0.131, 1.25, 3880, 93), sweep(0.02, 0.21, 1.2, 630, 3760, 0.62),
		ring(0.047, 0.19, 0.61, 956), blow(0.126, 0.11, 1, 1910, 83)]), 0.57)
	r.rim_tailbone = take("backfall", mix([blow(0, 0.35, 1.3, 1390, 47), blow(0.029, 0.17, 1.16, 3750, 125),
		ticks(0.054, 0.41, 0.76, 1640, 13), sweep(0.135, 0.28, 1.14, 4040, 680)]), 0.68)
	r.past_ear = take("scream", mix([{v = [[0.018, 0.28, 1.19, 114, 363, 0.53, 0.24, 0.89],
		[0.24, 0.67, 1.47, 365, 83, 0.68, 0.97, 0.12]], t = [[0.17, 0.65, 0.65, 638, 169, 0.132, 4]]},
		sweep(0.18, 0.61, 0.96, 4600, 382, 0.28)]), 0.51, 2)
	r.acid_swells = take("gurgle", mix([{v = [[0.01, 0.77, 0.92, 68, 204, 0.76, 0.16, 0.81]]},
		ticks(0.07, 0.25, 0.62, 820, 11), ticks(0.45, 0.39, 1.02, 1040, 23), sweep(0.24, 0.67, 0.98, 660, 4110, 0.71)]), 0.67)
	r.rim_acid = take("spit", mix([sweep(0, 0.83, 1.1, 710, 4750, 0.32), ticks(0, 0.76, 1.18, 835, 49, 1),
		sweep(0.11, 1.03, 0.93, 6830, 2880, 0.22), ticks(0.39, 0.62, 0.71, 2790, 26)]), 0.72)
	r.brute_reach = take("roar", mix([{v = [[0, 0.62, 1.2, 114, 51, 0.59, 0.81, 0.11]]},
		sweep(0.03, 0.46, 1.04, 820, 3110)]), 0.56)
	r.brute_grip = take("pound", mix([blow(0, 0.35, 1.21, 2530, 62), blow(0.083, 0.38, 1.17, 1590, 47),
		ticks(0.09, 0.53, 0.87, 1470, 14), ring(0.027, 0.54, 0.63, 328)]), 0.6)
	r.fist_high = take("rasp", mix([{v = [[0, 0.78, 1.16, 49, 143, 0.88, 0.04, 0.88]]},
		{v = [[0.16, 0.62, 0.84, 105, 61, 0.72, 0.13, 0.64]]}, sweep(0, 0.86, 1.16, 341, 2860, 0.58),
		ticks(0.015, 0.23, 0.72, 834, 13)]), 0.54)
	r.fist_arc = take("swing", mix([sweep(0, 0.141, 1.25, 2140, 238, 0.48), {t = [[0, 0.14, 1, 284, 43, 0.05, 9]]}]), 0.44)
	r.rim_quake = take("wall_crash", mix([blow(0, 0.56, 1.41, 1340, 43), blow(0.02, 0.27, 1.13, 4460, 110),
		ring(0.03, 0.65, 0.97, 258), ticks(0.05, 0.93, 0.95, 1570, 29), sweep(0.067, 0.82, 1.01, 2720, 281)]), 0.65)
	r.brute_over = take("roar", mix([{v = [[0, 0.51, 1.2, 68, 172, 0.61, 0.14, 0.92]]},
		{v = [[0.19, 1.27, 1.3, 123, 32, 0.88, 0.82, 0.1]]}, sweep(0.08, 0.73, 1, 2610, 380, 0.32),
		ring(0.27, 0.64, 0.52, 246)]), 0.68, 2)
	r.leg_latch = take("clamp", mix([blow(0, 0.22, 1.14, 2830, 73), sweep(0.03, 0.37, 0.91, 3510, 515),
		{v = [[0.05, 0.39, 0.97, 159, 62, 0.72, 0.88, 0.04]]}]), 0.48)
	r.leg_climb = take("snarl", mix([blow(0, 0.15, 1.1, 1970, 127), sweep(0.08, 0.38, 1, 478, 3570),
		{v = [[0.11, 0.46, 1.14, 64, 193, 0.84, 0.11, 0.72]]}]), 0.67)
	r.leg_bite = take("rip", mix([blow(0, 0.126, 1.12, 4560, 104), ticks(0.017, 0.18, 0.89, 1280, 13),
		sweep(0.142, 0.32, 1.02, 835, 3270), {v = [[0.03, 0.37, 0.81, 126, 48, 0.53, 0.61, 0.09]]}]), 0.72)
	r.boot_face = take("head", mix([blow(0, 0.24, 1.13, 3140, 73), blow(0.032, 0.133, 1.21, 5050, 177),
		ticks(0.04, 0.28, 0.78, 1390, 17)]), 0.76)
	r.steel_shin = take("crack", mix([blow(0, 0.2, 1.18, 3170, 92), ring(0.016, 0.28, 0.58, 1870),
		blow(0.04, 0.14, 1.06, 1610, 124)]), 0.51)
	r.leech_cast = take("shriek", mix([sweep(0, 0.33, 1.1, 5210, 645),
		{v = [[0, 0.75, 1.1, 467, 68, 0.61, 0.78, 0.04]]}, ticks(0.03, 0.21, 0.89, 1400, 8)]), 0.64)
	r.vault_push = take("pant", mix([blow(0, 0.16, 1.12, 3410, 85), blow(0.067, 0.18, 0.92, 2230, 104),
		sweep(0.047, 0.58, 1.14, 617, 4290, 0.53), {v = [[0.026, 0.46, 0.74, 73, 183, 0.38, 0.08, 0.76]]}]), 0.5, 1)
	r.vault_air = take("swing", mix([sweep(0, 0.46, 1.24, 320, 3460, 0.49),
		sweep(0.26, 0.45, 1.03, 4760, 281, 0.25), {t = [[0.02, 0.51, 0.73, 173, 53, 0.18, 4]]}]), 0.36)
	r.vault_boots = take("chest", mix([blow(0, 0.32, 1.32, 1950, 58), blow(0.039, 0.15, 1.15, 3740, 119),
		{v = [[0.063, 0.31, 0.92, 163, 52, 0.65, 0.72, 0.09]]}]), 0.73)
	r.vault_land = take("collision", mix([blow(0, 0.37, 1.27, 2730, 55), blow(0.062, 0.41, 1.16, 1820, 91),
		sweep(0.025, 0.64, 0.95, 3540, 337), ticks(0.08, 0.67, 0.86, 1470, 23),
		{v = [[0.018, 0.39, 0.99, 157, 68, 0.69, 0.83, 0.05]]}]), 0.64)
	r.stock_arc = take("swing", mix([sweep(0, 0.17, 1, 1100, 4680), ring(0.033, 0.16, 0.48, 1740),
		ticks(0.045, 0.08, 0.54, 2110, 4)]), 0.45)
	r.vault_clear = take("effort", mix([{v = [[0, 0.26, 1.06, 183, 85, 0.73, 0.75, 0.12]]},
		sweep(0, 0.38, 1.1, 2910, 481)]), 0.4)

static func at_the_brink(r: Dictionary) -> void:
	r.up_on_wall = take("teeter", mix([sweep(0, 0.21, 1, 4150, 613), blow(0.021, 0.21, 1.1, 2030, 93),
		{v = [[0.03, 0.31, 1.03, 158, 76, 0.71, 0.91, 0.27]]}]), 0.62)
	r.rim_heels = take("step", mix([blow(0, 0.18, 1.3, 2830, 107), blow(0.069, 0.21, 1.1, 1590, 74),
		sweep(0.104, 0.36, 1.05, 3350, 768), ticks(0.12, 0.55, 0.79, 1960, 8)]), 0.71)
	r.belly_rim = take("thud", mix([blow(0, 0.28, 1.3, 1040, 57), sweep(0, 0.43, 0.97, 1920, 435),
		{v = [[0.02, 0.24, 0.93, 184, 67, 0.73, 0.9, 0.24]]}]), 0.64)
	r.rim_pebbles = take("debris", mix([sweep(0, 0.17, 0.93, 3270, 875), ticks(0, 0.17, 0.88, 1380, 9),
		ticks(0.14, 0.49, 0.58, 2780, 7, 1)]), 0.37)
	r.last_heel = take("step", mix([blow(0, 0.15, 1.1, 2150, 98), sweep(0.037, 0.31, 1.2, 3770, 460),
		ticks(0.07, 0.41, 0.84, 1380, 14)]), 0.48)
	r.horror_back = take("hurt", mix([{v = [[0, 0.19, 1, 96, 244, 0.68, 0.19, 0.82]]},
		{v = [[0.19, 0.33, 1.1, 219, 115, 0.64, 0.77, 0.09]]}, sweep(0.09, 0.31, 0.81, 3350, 570)]), 0.59)
	r.seam_catch = take("grasp", mix([blow(0, 0.27, 1.22, 2360, 64), sweep(0.01, 0.27, 1.18, 1120, 4090, 0.68),
		ticks(0.03, 0.28, 1.09, 2040, 22, 0.92), blow(0.183, 0.21, 1, 3760, 92)]), 0.72)
	r.mouth_at_wrist = [
		take("rasp", mix([{v = [[0, 0.52, 1.23, 112, 68, 0.73, 0.91, 0.09]]},
			{v = [[0.28, 0.28, 0.86, 68, 164, 0.7, 0.13, 0.75]]}, sweep(0.063, 0.63, 1.25, 3940, 567)]), 0.64),
		take("pant", mix([sweep(0, 0.48, 1.27, 512, 3880, 0.61), ticks(0.245, 0.17, 0.53, 1620, 9),
			{v = [[0.075, 0.43, 1.12, 65, 181, 0.68, 0.22, 0.83]]}]), 0.48, 1),
		take("snarl", mix([{v = [[0, 0.19, 1, 125, 86, 0.73, 0.72, 0.17], [0.23, 0.46, 1.12, 77, 146, 0.81, 0.04, 0.81]]},
			sweep(0.19, 0.55, 1.04, 2920, 692)]), 0.55, 2)]
	r.seam_strain = take("grind", mix([blow(0, 0.19, 1.06, 1580, 79), ticks(0.04, 0.29, 0.93, 1310, 21, 1),
		sweep(0.028, 0.42, 1.13, 518, 3960, 0.47), {v = [[0.17, 0.38, 1, 88, 153, 0.58, 0.19, 0.66]]},
		ticks(0.25, 0.54, 0.72, 1960, 9)]), 0.37)
	r.seam_fails = take("rip", mix([blow(0, 0.27, 1.17, 1510, 57), sweep(0, 0.23, 1.2, 790, 4340, 0.7),
		ticks(0.03, 0.31, 1.3, 1730, 31, 0.9), blow(0.273, 0.19, 1.05, 2600, 115),
		{v = [[0.27, 0.41, 1.18, 122, 236, 0.68, 0.13, 0.81]]}]), 0.49)
	r.sleeve_free = take("tear_free", mix([ticks(0, 0.178, 0.91, 2490, 18), sweep(0, 0.24, 1.1, 925, 5630, 0.54),
		blow(0.103, 0.19, 1.14, 4820, 109), sweep(0.168, 0.43, 0.76, 3440, 618)]), 0.64)
	r.rim_leap = take("snarl", mix([blow(0, 0.15, 1.14, 3140, 103),
		{v = [[0.01, 0.32, 1.25, 91, 236, 0.76, 0.06, 0.89]]}, sweep(0.062, 0.33, 0.98, 513, 3100, 0.53)]), 0.61)
	r.shoulders_down = take("chest", mix([blow(0, 0.21, 1.14, 2930, 85), blow(0.046, 0.32, 1.23, 1530, 61),
		{v = [[0.07, 0.27, 0.93, 154, 68, 0.76, 0.88, 0.06]]}, sweep(0.16, 0.52, 1.22, 2890, 627)]), 0.66)
	r.long_drop = take("scream", mix([{v = [[0, 0.41, 1.03, 226, 389, 0.51, 0.4, 0.9]]},
		{v = [[0.19, 1.19, 1.18, 343, 168, 0.66, 0.94, 0.3]]}, {v = [[1.21, 1.65, 0.72, 191, 101, 0.61, 0.54, 0.14]]},
		{t = [[1.08, 3.71, 0.48, 498, 134, 0.41, 0.8]]}, sweep(0.09, 2.8, 0.74, 3450, 544, 0.2)]), 0.57, 2)
	r.street_glass = take("shatter", mix([blow(0, 0.26, 1.12, 2760, 82), ticks(0.028, 0.47, 0.97, 2430, 23),
		ring(0.08, 0.67, 0.67, 1120), ticks(0.23, 0.74, 0.62, 3910, 12)]), 0.56)
	r.street_body = take("backfall", mix([blow(0, 0.41, 1.28, 1240, 52), blow(0.08, 0.29, 1.07, 2840, 117),
		ring(0.13, 0.41, 0.47, 296), sweep(0.168, 0.58, 0.73, 2110, 312)]), 0.47)
	r.car_caves = take("wreck", mix([blow(0, 0.41, 1.24, 1670, 63), ring(0.03, 0.61, 0.87, 242),
		blow(0.083, 0.32, 0.99, 3300, 134), ring(0.096, 0.4, 0.67, 616), ticks(0.112, 0.57, 0.81, 2750, 22)]), 0.59)
	r.pole_folds = take("hammer", mix([blow(0, 0.34, 1.17, 2930, 86), ring(0.01, 0.94, 0.97, 524),
		ring(0.014, 0.71, 0.61, 826), ticks(0.17, 0.48, 0.66, 2810, 12)]), 0.54)
	r.stall_roof = take("splinter", mix([blow(0, 0.23, 1.12, 2370, 94), blow(0.146, 0.34, 1.15, 1730, 64),
		ticks(0.04, 0.52, 0.86, 1430, 21), ring(0.214, 0.64, 0.71, 935), ticks(0.27, 0.49, 0.64, 2350, 13)]), 0.78)
	r.ledge_gust = mix([sweep(0, 0.86, 1.1, 340, 2240, 0.45), ticks(0.16, 0.62, 0.65, 1210, 7, 1),
		sweep(0.19, 0.7, 0.82, 1370, 290)]).merged({rate = 16000, drive = 1.4, loud = 0.86})
	r.car_horn = {alarm_sweeps = 2}
	r.car_yelp = {alarm_sweeps = 5}

# One blink of an aftermarket car alarm. The piezo driver clips hard, then
# two buildings send a thinner copy of the sweep back across the street.
static func car_alarm(sweeps: int, rate: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(0.89 * rate))
	var phase := 0.0
	var air := 0.0
	var far := 0.0
	for i in int(0.68 * rate):
		var t := float(i) / rate
		var u := fposmod(t * sweeps / 0.68, 1.0)
		var lift := minf(u / 0.42, (1 - u) / 0.58)
		var hz := 815.0 + 920.0 * smoothstep(0, 1, lift)
		phase += TAU * hz / rate
		var horn := tanh(4.0 * sin(phase) + 1.6 * sin(phase * 2.0 + 0.4))
		var gate := smoothstep(0, 0.013, t) * (1 - smoothstep(0.65, 0.68, t))
		air += 0.57 * (horn * gate - air)
		far += 0.49 * (air - far)
		out[i] += air * (0.82 + 0.18 * lift)
		out[i + int(rate * 0.089)] += far * 0.36
		out[i + int(rate * 0.198)] += far * 0.22
	return out

static func sideways(r: Dictionary) -> void:
	r.ear_claws = take("swing", mix([sweep(0.021, 0.125, 1.16, 1230, 7040, 0.47),
		sweep(0.068, 0.156, 1.3, 5560, 474, 0.17), ticks(0.037, 0.07, 0.8, 3020, 4),
		{t = [[0.034, 0.15, 0.8, 511, 86, 0.041, 7]]}]), 0.29)
	r.coat_over = take("swing", mix([sweep(0, 0.39, 1.18, 531, 4270, 0.44),
		sweep(0.167, 0.35, 1.21, 2940, 380, 0.22), ticks(0.117, 0.16, 0.62, 1203, 9),
		{t = [[0.04, 0.33, 0.68, 278, 57, 0.09, 5]]}]), 0.38)
	r.diving_cry = take("snarl", mix([{v = [[0, 0.19, 1.14, 128, 339, 0.54, 0.25, 0.81]]},
		{v = [[0.156, 0.46, 1.2, 278, 84, 0.78, 0.89, 0.06]]}, sweep(0.08, 0.41, 0.81, 2150, 361)]), 0.52, 1)
	r.fast_feet = take("shuffle", mix([blow(0.072, 0.13, 0.91, 1630, 112), blow(0.211, 0.19, 1, 1940, 89),
		blow(0.327, 0.18, 1.08, 2450, 81), blow(0.426, 0.15, 0.81, 1850, 105), sweep(0.37, 0.26, 0.84, 2610, 589)]), 0.47)
	r.cheek_slide = take("shoulder", mix([blow(0, 0.21, 1.06, 2540, 87), blow(0.056, 0.22, 1.14, 1170, 58),
		sweep(0.101, 0.53, 1.23, 3890, 435, 0.14), ticks(0.142, 0.43, 0.76, 1320, 21)]), 0.57)
	r.skull_wall = take("skull", mix([blow(0, 0.174, 1.28, 5670, 124), blow(0.037, 0.32, 1.26, 1740, 63),
		ring(0.015, 0.38, 0.64, 579), ticks(0.051, 0.45, 0.93, 1640, 19), sweep(0.124, 0.47, 0.84, 3220, 410)]), 0.75)
	r.wrong_chest = take("chest", mix([blow(0, 0.26, 1.25, 2160, 75), ticks(0.037, 0.19, 1.1, 1170, 16),
		sweep(0.047, 0.29, 1.15, 3900, 670), {v = [[0.06, 0.36, 1, 183, 69, 0.79, 0.94, 0.12]]}]), 0.68)
	r.brute_through = take("ram", mix([blow(0, 0.43, 1.37, 1320, 49), blow(0.053, 0.24, 1.16, 3380, 97),
		ticks(0.087, 0.45, 0.86, 1560, 25), {v = [[0.04, 0.52, 1.08, 189, 47, 0.82, 0.9, 0.14]]},
		sweep(0.17, 0.46, 0.92, 3460, 621)]), 0.66, 1)
	r.side_brush = take("shoulder", mix([sweep(0, 0.28, 1.24, 4600, 635, 0.18), blow(0.015, 0.23, 1.16, 1720, 86),
		ticks(0.04, 0.21, 0.61, 1630, 7)]), 0.53)
	r.crowd_gasp = take("rasp", mix([{v = [[0, 0.24, 0.98, 86, 219, 0.62, 0.17, 0.89]]},
		sweep(0, 0.34, 1.12, 577, 3750, 0.33)]), 0.43)
	r.face_trap = take("clamp", mix([blow(0, 0.18, 1.14, 2980, 96), sweep(0.047, 0.34, 1.1, 4310, 427),
		{v = [[0.031, 0.46, 1.3, 277, 84, 0.6, 0.87, 0.04]]}, ticks(0.057, 0.24, 0.84, 1350, 14)]), 0.69)
	r.blind_bite = take("squelch", mix([blow(0, 0.12, 1, 2440, 114), ticks(0.009, 0.15, 0.83, 1540, 11),
		{v = [[0.047, 0.29, 1.12, 146, 238, 0.77, 0.12, 0.53]]}, sweep(0.127, 0.24, 1, 820, 2610)]), 0.69)
	r.acid_face = take("burning", mix([blow(0, 0.134, 1.03, 2990, 113), sweep(0.02, 0.83, 1.17, 2340, 6170, 0.23),
		ticks(0.04, 0.77, 0.94, 2950, 41), {v = [[0.097, 0.53, 1.04, 126, 297, 0.74, 0.16, 0.92]]},
		{v = [[0.52, 0.37, 0.88, 286, 97, 0.72, 0.76, 0.18]]}]), 0.47)
	r.make_room = take("effort", mix([blow(0, 0.18, 1.21, 1330, 81), sweep(0.046, 0.36, 1.12, 1010, 4230),
		{v = [[0.073, 0.38, 1.03, 96, 177, 0.52, 0.08, 0.66]]}]), 0.54)
	r.elbow_past = take("step", mix([blow(0, 0.192, 1.14, 1940, 79), blow(0.071, 0.136, 0.83, 2820, 124),
		sweep(0.113, 0.34, 1.11, 3550, 412, 0.16)]), 0.59)
	r.meat_wall = take("thud", mix([blow(0, 0.35, 1.32, 1050, 44), blow(0.021, 0.21, 1.18, 3150, 124),
		ring(0.02, 0.27, 0.51, 312)]), 0.65)
	r.air_out = take("hurt", mix([{v = [[0, 0.18, 1.07, 168, 67, 0.78, 0.84, 0.27]]},
		sweep(0.07, 0.41, 1, 3520, 514)]), 0.49)
	r.chest_check = take("shoulder", mix([blow(0, 0.21, 1.27, 2060, 84), sweep(0.03, 0.25, 1.2, 4150, 690),
		{v = [[0.044, 0.31, 1.1, 143, 63, 0.66, 0.81, 0.14]]}]), 0.62, 1)
	r.run_flat = take("collision", mix([blow(0, 0.25, 1.16, 1940, 67), blow(0.041, 0.17, 1.14, 3300, 118),
		{v = [[0.027, 0.31, 1.12, 186, 58, 0.65, 0.94, 0.12]]}, sweep(0.12, 0.47, 1.05, 3220, 536)]), 0.54)

static func missed_face(r: Dictionary) -> void:
	r.acid_past = take("hiss", mix([sweep(0, 0.175, 1.17, 6720, 1350, 0.43), ticks(0.034, 0.145, 0.79, 2610, 12),
		sweep(0.13, 0.174, 0.85, 3320, 620)]), 0.36)
	r.leech_past = take("spiral", mix([sweep(0, 0.24, 1.17, 1120, 4570, 0.29),
		{v = [[0.026, 0.29, 1.1, 456, 121, 0.71, 0.86, 0.13]]}, ticks(0.084, 0.21, 0.86, 1270, 14)]), 0.48)

static func grafting(r: Dictionary) -> void:
	r.loose_hand = take("palm", mix([blow(0, 0.145, 1.07, 2840, 122), blow(0.071, 0.21, 0.97, 1540, 81),
		sweep(0.089, 0.38, 1.19, 3120, 764), ticks(0.122, 0.23, 0.73, 1180, 14)]), 0.71)
	r.flip_arm = take("step", mix([blow(0, 0.22, 1.14, 1740, 87), sweep(0.04, 0.29, 1.21, 638, 3990, 0.62),
		ticks(0.073, 0.23, 0.82, 1740, 9)]), 0.43)
	r.catch_arm = take("squelch", mix([blow(0, 0.181, 1.24, 3130, 92), blow(0.04, 0.17, 0.97, 1490, 78),
		ticks(0.012, 0.19, 0.88, 1230, 17)]), 0.68, 1)
	r.half_on = take("squelch", mix([sweep(0, 0.31, 1.15, 3940, 519), ticks(0, 0.22, 0.89, 1230, 11),
		blow(0.193, 0.21, 1, 1460, 83)]), 0.67, 2)
	r.own_tendon = take("squirm", mix([sweep(0, 0.135, 1, 724, 3150), blow(0.053, 0.135, 0.89, 2300, 105),
		ticks(0.061, 0.09, 0.81, 1360, 6)]), 0.4)
	r.own_knuckles = take("crack", mix([blow(0, 0.112, 1.14, 3350, 123), blow(0.121, 0.12, 1.09, 1960, 97),
		blow(0.191, 0.21, 1.21, 1370, 75), sweep(0.098, 0.34, 0.79, 2510, 586)]), 0.48)
	r.feels_gun = take("lock", mix([sweep(0, 0.38, 1.08, 769, 2630), ring(0.017, 0.26, 0.76, 1680),
		ticks(0.037, 0.26, 0.78, 2150, 6), blow(0.193, 0.15, 1.12, 2940, 123), ring(0.23, 0.35, 0.63, 837)]), 0.47)
	r.shake_arm = take("shuffle", mix([sweep(0, 0.21, 1.17, 3230, 724), sweep(0.152, 0.27, 1.08, 742, 3950),
		blow(0.228, 0.23, 1.13, 1980, 96), ticks(0.21, 0.25, 0.67, 1760, 7)]), 0.5)
	r.graft_wall = take("grind", mix([sweep(0, 0.23, 1.14, 2950, 562), ticks(0.021, 0.22, 1, 1820, 16, 1)]), 0.44)
	r.graft_floor = take("knuckle", mix([blow(0, 0.14, 1.19, 2520, 82), blow(0.035, 0.18, 0.82, 1730, 124),
		ticks(0.02, 0.24, 0.75, 1560, 12)]), 0.52)
	r.stone_socket = take("spall", mix([blow(0, 0.25, 1.23, 4370, 109), ticks(0.021, 0.28, 0.96, 1630, 17),
		blow(0.392, 0.36, 1.26, 1820, 57), ticks(0.4, 0.46, 0.86, 1120, 14)]), 0.71)

static func borrowed_fist(r: Dictionary) -> void:
	r.last_meat = take("tear_free", mix([blow(0, 0.22, 1.2, 3190, 126), sweep(0.055, 0.41, 1.1, 3710, 489),
		ticks(0.021, 0.39, 0.97, 1300, 22), ring(0.193, 0.31, 0.66, 934)]), 0.67)
	r.bone_splits = take("crack", mix([blow(0, 0.17, 1.23, 4610, 141), blow(0.053, 0.271, 1.26, 1840, 78),
		ticks(0.062, 0.39, 1.09, 1730, 26), ticks(0.29, 0.46, 0.76, 940, 7), ring(0.083, 0.36, 0.66, 764)]), 0.75)
	r.spent_arm = take("pant", mix([{v = [[0, 0.37, 1.07, 164, 68, 0.49, 0.86, 0.11]]},
		sweep(0.07, 0.48, 1.16, 3710, 563)]), 0.66)
	r.wind_fist = take("effort", mix([{v = [[0, 0.138, 1.08, 73, 139, 0.81, 0.12, 0.68]]},
		sweep(0, 0.128, 0.86, 731, 2155), ticks(0, 0.084, 0.45, 929, 4)]), 0.49)
	r.fist_away = mix([sweep(0, 0.117, 1.25, 493, 2210, 0.64), sweep(0.054, 0.056, 0.81, 2137, 521, 0.15),
		{t = [[0.008, 0.11, 0.49, 239, 72, 0.063, 17]]}]).merged({rate = 22050, loud = 0.91, drive = 1.7})
	# A dry jolt up the player’s arm. The upper two bands carry the weight on small speakers.
	r.arm_shock = {rate = 22050, loud = 0.94, drive = 3.45,
		t = [[0, 0.308, 1.52, 156, 43, 0.0003, 12], [0.003, 0.195, 0.86, 318, 97, 0.0007, 19],
			[0.009, 0.143, 0.58, 457, 181, 0.001, 27]],
		n = [[0, 0.13, 1.26, 1335, 277, 93, 0.0002, 35], [0.017, 0.191, 1.05, 792, 291, 83, 0.0007, 19]]}
	r.fist_stop = take("chest", mix([blow(0, 0.043, 1.7, 6731, 198), blow(0.004, 0.209, 1.81, 2010, 61),
		blow(0.021, 0.112, 1.17, 4261, 123), ticks(0.017, 0.049, 1.06, 1771, 5),
		sweep(0.021, 0.167, 0.74, 3996, 485, 0.08)]), 0.62)
	r.fist_stop.body.drive = 2.64
	r.fist_go = take("squelch", mix([blow(0, 0.173, 1.32, 3973, 110), blow(0.034, 0.176, 0.91, 1395, 48),
		ticks(0.009, 0.117, 1.02, 1314, 7, 1), sweep(0, 0.222, 0.86, 3452, 531, 0.15),
		{v = [[0.018, 0.207, 0.58, 161, 63, 0.86, 0.91, 0.12]]}]), 0.61)
	r.stone_knock = take("spall", mix([blow(0, 0.28, 1.24, 3240, 63), ring(0.013, 0.29, 0.81, 493),
		ticks(0.027, 0.54, 0.97, 1620, 21)]), 0.52)
	r.bare_bone = take("knuckle", mix([blow(0, 0.137, 1.3, 4690, 144), blow(0.049, 0.21, 1.15, 1780, 95),
		ring(0.02, 0.27, 0.67, 1240), ticks(0.058, 0.18, 0.67, 2160, 7)]), 0.5)
	r.arm_leap = take("step", mix([blow(0, 0.15, 1.1, 2350, 92), blow(0.059, 0.16, 1.1, 1980, 87),
		sweep(0, 0.351, 1.1, 560, 2990)]), 0.52)
	r.arm_high = take("strain", mix([sweep(0, 0.46, 1.12, 1620, 350, 0.31),
		{v = [[0, 0.34, 1.11, 76, 179, 0.61, 0.13, 0.72]]}]), 0.41)
	r.fist_floor = take("wall_crash", mix([blow(0, 0.41, 1.32, 2920, 53), blow(0.051, 0.59, 1.12, 1440, 41),
		ring(0.032, 0.6, 0.79, 334), ticks(0.069, 0.79, 0.97, 1640, 33), sweep(0.09, 0.92, 1.1, 3070, 369)]), 0.6)
	r.throat_closes = take("gurgle", mix([{v = [[0, 0.23, 1.16, 94, 291, 0.58, 0.04, 0.92]]},
		sweep(0.016, 0.21, 1.13, 576, 3870, 0.52), ticks(0.021, 0.19, 0.91, 981, 13)]), 0.58)
	r.throat_bursts = take("headshot", mix([blow(0, 0.174, 1.17, 3670, 116), blow(0.021, 0.24, 1.15, 1320, 59),
		ticks(0.019, 0.32, 0.91, 1820, 24), sweep(0.083, 0.42, 1.04, 3150, 522)]), 0.69)

static func generator(r: Dictionary) -> void:
	r.cord_fault = take("pressure", mix([blow(0, 0.33, 1.8, 8760, 78), sweep(0.007, 0.16, 1.3, 9920, 431, 0.04),
		blow(0.042, 0.65, 1.14, 2270, 56), ring(0.081, 0.7, 0.52, 589), blow(0.15, 0.8, 0.61, 992, 104),
		sweep(0.21, 1.05, 0.39, 1803, 212, 0.06)]), 0.4)
	r.cord_burn = take("hiss", mix([sweep(0, 0.69, 1.1, 8350, 1252, 0.06),
		{t = [[0, 0.13, 0.74, 755, 61, 0.002, 31]]}, ticks(0.012, 0.66, 0.62, 4580, 14, 0.72),
		sweep(0.18, 0.82, 0.34, 3780, 681)]), 0.36)
	r.cord_hand = take("snap", mix([blow(0, 0.083, 1.1, 9270, 325), sweep(0.012, 0.06, 1.2, 8440, 981),
		{t = [[0.019, 0.83, 0.23, 2522, 2381, 0.007, 3.9]]}, {t = [[0.026, 0.61, 0.11, 2411, 2376, 0.006, 4.8]]}]), 0.39)
	r.arc_pod = take("hatch", mix([{v = [[0, 0.25, 0.91, 396, 73, 0.58, 0.4, 0.05]]},
		ticks(0.003, 0.2, 0.61, 2767, 7), sweep(0.08, 0.24, 0.72, 3723, 211)]), 0.47)
	r.arc_eye = take("plop", mix([blow(0, 0.048, 0.77, 3080, 394), {t = [[0, 0.044, 1.4, 228, 1022, 0.001, 38]]},
		sweep(0.019, 0.27, 0.61, 8543, 3293, 0.1)]), 0.72)
	r.arc_wound = take("hit", mix([blow(0, 0.135, 1.4, 9213, 218), sweep(0.014, 0.13, 1.21, 7535, 1450, 0.04),
		ticks(0.032, 0.19, 0.85, 5710, 6)]), 0.51)
	r.body_fuse = take("chunk", mix([sweep(0, 0.092, 1.38, 488, 7154, 0.73), blow(0.046, 0.29, 1.91, 6161, 76),
		{t = [[0.047, 0.3, 1.1, 521, 59, 0.001, 21]]}, ticks(0.061, 0.32, 0.87, 4511, 9),
		sweep(0.055, 0.48, 0.78, 1430, 262, 0.11)]), 0.62)
	r.statue_strain = take("grind", mix([blow(0, 0.16, 0.86, 2881, 172), sweep(0, 0.47, 1.1, 374, 2451, 0.59),
		{t = [[0.031, 0.32, 0.51, 356, 611, 0.042, 6]]}, ticks(0.1, 0.35, 1.6, 3123, 6)]), 0.35)
	r.arc_grit = take("spall", mix([ticks(0, 0.19, 1.22, 2321, 4), blow(0.025, 0.08, 1.15, 3770, 211),
		sweep(0.01, 0.16, 0.44, 3207, 761)]), 0.61)
	r.locked_knee = take("stomp", mix([blow(0, 0.48, 1.45, 1337, 58), blow(0.025, 0.19, 1.2, 4862, 174),
		ticks(0.047, 0.38, 0.94, 1694, 9), sweep(0.09, 0.28, 0.84, 7932, 763, 0.1), ring(0.066, 0.39, 0.55, 371)]), 0.61)
	r.arc_shove = take("knuckle", mix([blow(0, 0.14, 1.35, 1883, 127), ring(0, 0.082, 0.62, 497),
		sweep(0.036, 0.15, 1.24, 8092, 1796, 0.06), ticks(0.055, 0.11, 0.55, 4670, 4)]), 0.72)
	r.stiff_knees = take("knee", mix([blow(0, 0.21, 1, 1222, 124), blow(0.058, 0.24, 1.26, 1775, 105),
		ring(0.06, 0.1, 0.52, 413)]), 0.55)
	r.board_fall = take("topple", mix([sweep(0, 0.17, 0.46, 427, 1396, 0.74), blow(0.109, 0.26, 1.43, 2139, 75),
		blow(0.123, 0.2, 1.2, 4172, 148), ring(0.124, 0.18, 0.65, 333), blow(0.188, 0.15, 0.47, 1290, 142)]), 0.48)
	# A transformer under load. Every second crest spits at a torn winding.
	var buzz := {t = [[0, 1.8, 0.71, 120, 120, 0.012, 0], [0, 1.8, 0.42, 240, 240, 0.01, 0],
		[0, 1.8, 0.29, 360, 360, 0.02, 0], [0, 1.8, 0.23, 599, 599, 0.017, 0]], n = []}
	for i in 107:
		var at := i / 60.0
		buzz.n.append([at, randf_range(0.004, 0.015), randf_range(0.19, 0.82), 3950, 712, 625, 0.0002, 126])
	r.cord_hum = buzz.merged({rate = 16000, loud = 0.87, drive = 2.27, sustain = true})
	r.arc_jump = []
	r.locked_jaw = []
	for i in 3:
		var snap := mix([blow(0, 0.021 + 0.023 * i, 1.2, 8111, 430 - 130 * i),
			ticks(0.006, 0.019 + 0.031 * i, 1.32, 4450 - 820 * i, 1 + i * 3),
			sweep(0.005, 0.032 + 0.018 * i, 0.64, 9130, 1020, 0.03)])
		r.arc_jump.append(snap.merged({rate = 22050, drive = 2.6, loud = 0.96}))
		var jaw := mix([{v = [[0, 0.19, 1.37, 74 + 13 * i, 128, 0.72, 0.44, 0.09],
			[0.20, 0.106, 1.02, 127, 69, 0.61, 0.27, 0.02]]}, sweep(0.04, 0.23, 0.67, 1120, 405),
			blow(0.27, 0.075, 0.72, 2190, 121)])
		r.locked_jaw.append(take("groan", jaw, 0.26, i))

static func windshield(r: Dictionary) -> void:
	r.pane_hand = take("palm", mix([blow(0, 0.191, 1.32, 3967, 131), blow(0.009, 0.082, 0.63, 3648, 332),
		ring(0.004, 0.24, 0.72, 542), {t = [[0.095, 0.26, 0.3, 1694, 801, 0.031, 9]]},
		sweep(0.084, 0.34, 0.71, 3115, 1044, 0.18)]), 0.64)
	r.pane_bite = take("squelch", mix([blow(0, 0.196, 0.84, 2623, 189), ring(0.014, 0.15, 0.49, 483),
		sweep(0.033, 0.72, 1.02, 8775, 2804, 0.15), ticks(0.043, 0.55, 0.63, 2643, 13),
		sweep(0.17, 0.94, 0.52, 6246, 341)]), 0.71)
	r.pane_bug = take("squirm", mix([blow(0, 0.161, 1.23, 2220, 149), ring(0, 0.18, 0.77, 504),
		ticks(0.012, 0.32, 0.91, 1010, 6), sweep(0.08, 0.51, 0.75, 2512, 416)]), 0.66)
	r.pane_lump = take("thud", mix([blow(0, 0.154, 1.22, 871, 158), ring(0.001, 0.16, 0.71, 491),
		blow(0.032, 0.094, 0.5, 1921, 115)]), 0.53)
	r.pane_split = take("shatter", mix([blow(0, 0.12, 1.12, 6702, 308), ring(0.016, 0.34, 0.81, 1131),
		ring(0.11, 0.21, 0.59, 2247), ticks(0.018, 0.16, 1.31, 4251, 9),
		ticks(0.174, 0.18, 1.33, 2141, 5), blow(0.22, 0.07, 0.62, 7981, 398), ring(0.26, 0.17, 0.56, 2963)]), 0.6)
	r.pane_breath = take("pant", mix([sweep(0, 0.48, 0.85, 1881, 551, 0.22),
		{v = [[0.041, 0.3, 0.31, 201, 102, 0.42, 0.52, 0.14]]}, sweep(0.59, 0.53, 0.87, 521, 2242, 0.5),
		ring(0.15, 0.19, 0.09, 628)]), 0.63)
	var drops := []
	for i in 74:
		var at := randf_range(0, 2.12)
		var hz := randf_range(232, 716)
		drops.append(blow(at, randf_range(0.019, 0.062), randf_range(0.26, 1.0), hz * 4.0, hz))
		drops.append(ring(at, 0.056, 0.59, 498))
	r.pane_rain = mix(drops).merged({rate = 12000, drive = 1.86, loud = 0.83, dull = 1674, sustain = true})

static func iron_claw(r: Dictionary) -> void:
	r.claw_bite = take("lock", mix([blow(0, 0.099, 1.35, 6440, 243), ring(0, 0.16, 0.82, 1764),
		blow(0.026, 0.132, 1.13, 1974, 129), sweep(0.02, 0.148, 0.81, 3196, 726, 0.17)]), 0.62)
	r.cage_gives = take("crack", mix([blow(0.046, 0.16, 1.18, 2841, 102), blow(0.061, 0.111, 1.2, 5571, 257),
		ticks(0.079, 0.094, 1.47, 1798, 6), sweep(0.091, 0.131, 1.18, 2391, 472, 0.09)]), 0.22)
	r.vise_gasp = take("effort", mix([{v = [[0, 0.29, 1.35, 106, 211, 0.28, 0.57, 0.13]]},
		sweep(0.013, 0.23, 1.1, 1053, 3103, 0.52)]), 0.29)
	r.vise_cry = take("scream", mix([{v = [[0.057, 0.251, 1.36, 275, 492, 0.57, 0.32, 0.1]]},
		{v = [[0.065, 0.201, 0.67, 183, 326, 0.46, 0.22, 0.01]]}, sweep(0.083, 0.191, 0.58, 2700, 811)]), 0.27)
	r.vise_choke = take("snarl", mix([{v = [[0.055, 0.156, 1.28, 294, 83, 0.78, 0.47, 0.01]]},
		{v = [[0.178, 0.071, 1.04, 114, 69, 0.83, 0.71, 0.07]]}, sweep(0.061, 0.142, 0.76, 2051, 648)]), 0.27)
	r.vise_wet = take("gurgle", mix([{v = [[0, 0.198, 0.96, 104, 56, 0.73, 0.72, 0.09]]},
		{t = [[0.042, 0.056, 0.94, 191, 653, 0.002, 43]]}, {t = [[0.117, 0.071, 0.81, 140, 479, 0.002, 36]]},
		ticks(0.015, 0.199, 0.65, 793, 7)]), 0.68)
	r.vise_burst = take("gore", mix([blow(0, 0.164, 1.56, 2970, 79), sweep(0.011, 0.167, 1.22, 4270, 316, 0.03),
		ticks(0.019, 0.126, 1.31, 954, 9), blow(0.074, 0.13, 0.91, 2331, 148)]), 0.74)
	r.vise_spray = take("spit", mix([sweep(0.067, 0.366, 1.16, 3077, 507, 0.1), ring(0.061, 0.182, 0.97, 502),
		ticks(0.065, 0.269, 0.91, 1336, 11), blow(0.09, 0.152, 1, 1935, 115)]), 0.61)
	r.vise_fury = take("roar", mix([{v = [[0, 0.29, 1.46, 81, 161, 0.36, 0.25, 0.14]]},
		{v = [[0.041, 0.218, 0.94, 91, 74, 0.68, 0.21, 0.06]]}, sweep(0.006, 0.23, 0.76, 2128, 612)]), 0.31)
	r.vise_pain = take("hurt", mix([{v = [[0, 0.231, 1.38, 176, 87, 0.31, 0.32, 0.03]]},
		sweep(0.03, 0.227, 0.71, 2110, 746), {v = [[0.158, 0.095, 0.92, 92, 229, 0.47, 0.24, 0.01]]}]), 0.32)
	r.vise_panic = take("shriek", mix([{v = [[0.032, 0.278, 1.28, 138, 304, 0.57, 0.39, 0.04]]},
		{v = [[0.069, 0.194, 0.76, 82, 148, 0.63, 0.21, 0.05]]}, sweep(0.011, 0.244, 0.74, 1720, 2252)]), 0.18)
	r.vise_tear = take("rip", mix([sweep(0, 0.191, 1.16, 851, 4892, 0.39), blow(0.092, 0.21, 1.29, 3830, 94),
		ticks(0.016, 0.141, 1.04, 1582, 7)]), 0.73)

static func brute_glove(r: Dictionary) -> void:
	r.wrist_well = take("gurgle", mix([sweep(0, 0.31, 0.74, 931, 392, 0.15),
		{t = [[0.003, 0.045, 0.83, 190, 677, 0.001, 42]]}, {t = [[0.043, 0.048, 1.16, 232, 523, 0.003, 27]]},
		{t = [[0.118, 0.071, 1.01, 148, 395, 0.004, 24]]}, ticks(0.05, 0.29, 0.83, 1137, 9)]), 0.41)
	r.past_elbow = take("effort", mix([{v = [[0, 0.21, 1.31, 146, 83, 0.57, 0.47, 0.02]]},
		sweep(0, 0.125, 0.92, 661, 2519, 0.61), blow(0.082, 0.162, 1.03, 1744, 74),
		{n = [[0.084, 0.21, 0.62, 2290, 613, 290, 0.015, 12]]}]), 0.46)
	r.socket_drink = take("squelch", mix([sweep(0, 0.087, 1.36, 4135, 581, 0.38),
		{t = [[0.012, 0.062, 1.31, 176, 511, 0.007, 16]]}, blow(0.072, 0.106, 1.71, 1893, 105)]), 0.45, 1)
	r.socket_pop = take("plop", mix([blow(0, 0.148, 1.18, 2024, 76), sweep(0.018, 0.26, 1.13, 3852, 759),
		ticks(0.012, 0.14, 0.75, 1282, 9)]), 0.74)
	r.first_fist = take("knuckle", mix([blow(0, 0.09, 0.67, 2037, 176), blow(0.041, 0.112, 0.82, 3313, 221),
		blow(0.078, 0.079, 0.96, 2181, 131), blow(0.12, 0.12, 1.1, 2763, 103), blow(0.158, 0.31, 1.32, 1673, 62),
		sweep(0.006, 0.19, 0.71, 2270, 391, 0.67)]), 0.52)
	# The seal lets go at half a second. A short pull dies before the pop.
	r.unseal_arm = take("squelch", mix([sweep(0, 0.49, 1.39, 598, 3490, 0.78), ticks(0.018, 0.44, 0.74, 1423, 24),
		{v = [[0.086, 0.37, 0.72, 76, 184, 0.79, 0.33, 0.07]]}, blow(0.471, 0.171, 1.22, 3148, 87),
		{t = [[0.472, 0.082, 1.39, 211, 817, 0.002, 29]]}, sweep(0.495, 0.24, 1.08, 3320, 441, 0.15)]), 0.59, 2)

static func steel_on_flesh(r: Dictionary) -> void:
	r.hull_stop = take("collision", mix([blow(0, 0.53, 1.71, 4790, 49), ring(0.005, 0.8, 1.08, 335),
		ring(0.01, 0.39, 0.93, 781), blow(0.044, 0.34, 0.92, 1247, 92), sweep(0.011, 0.53, 0.68, 2560, 389)]), 0.46)
	r.cab_shake = take("rack", mix([blow(0.032, 0.24, 1.2, 1453, 118), ring(0.053, 0.33, 0.87, 672),
		ticks(0.042, 0.24, 1.54, 1435, 12), blow(0.174, 0.138, 0.75, 3316, 281), ticks(0.251, 0.37, 0.72, 946, 7),
		ring(0.416, 0.31, 0.42, 494)]), 0.27)
	r.hull_body = take("chest", mix([blow(0, 0.29, 1.39, 1408, 78),
		{v = [[0.008, 0.17, 1.14, 176, 67, 0.73, 0.47, 0.06]]}, ticks(0.029, 0.27, 0.79, 1221, 9),
		sweep(0.042, 0.29, 0.88, 3290, 659)]), 0.71)
	r.hull_glance = take("shoulder", mix([blow(0, 0.189, 1.12, 1821, 119), sweep(0, 0.23, 0.88, 3120, 676, 0.15),
		ring(0.021, 0.22, 0.49, 432)]), 0.48)
	r.hull_bowl = take("gore", mix([blow(0.038, 0.264, 1.31, 1901, 68), sweep(0.052, 0.231, 1.23, 4125, 542, 0.09),
		ticks(0.063, 0.194, 0.64, 942, 8), ring(0.09, 0.195, 0.63, 506)]), 0.54)
	r.brute_cut = take("roar", mix([{v = [[0, 0.19, 1.5, 72, 161, 0.51, 0.14, 0.03]]},
		{v = [[0.027, 0.184, 1.12, 144, 81, 0.39, 0.35, 0.11]]}, sweep(0.011, 0.17, 0.62, 677, 2621, 0.62)]), 0.1)
	r.brute_empty = take("effort", mix([sweep(0, 0.37, 0.85, 477, 1338, 0.46),
		{v = [[0.01, 0.19, 1.23, 105, 54, 0.67, 0.71, 0.03]]}, sweep(0.2, 0.38, 0.91, 2430, 483, 0.19),
		{v = [[0.245, 0.29, 0.67, 71, 115, 0.47, 0.88, 0.09]]}]), 0.59)
	r.steel_bump = take("wreck", mix([blow(0, 0.175, 1.41, 4190, 68), ring(0, 0.478, 0.62, 239),
		blow(0.057, 0.217, 1.14, 2010, 48), ring(0.051, 0.311, 0.59, 587), ticks(0.127, 0.29, 0.61, 1070, 8)]), 0.63)
	r.hull_slide = take("grind", mix([sweep(0, 0.43, 1.37, 522, 2536, 0.19), ticks(0.028, 0.36, 0.81, 1127, 14),
		ring(0, 0.43, 0.57, 381), ring(0.128, 0.31, 0.51, 973), sweep(0.093, 0.33, 0.78, 4104, 579)]), 0.51)
	var drag := [sweep(0.0, 1.43, 1.03, 821, 2200, 0.19), sweep(0.44, 1.04, 0.81, 3218, 614),
		ticks(0, 1.4, 0.91, 1263, 47), {v = [[0, 0.61, 1.1, 89, 131, 0.68, 0.78, 0.18],
			[0.55, 0.81, 0.86, 114, 56, 0.62, 0.64, 0.09]]}]
	for i in 8:
		drag.append(ring(i * 0.15, 0.27, 0.78, randf_range(382, 471)))
	r.hull_grind = mix(drag).merged({rate = 16000, drive = 1.9, loud = 0.92, sustain = true})

static func on_back(r: Dictionary) -> void:
	r.brute_flat = take("backfall", mix([blow(0, 0.42, 1.46, 1775, 67), blow(0.038, 0.31, 1.11, 3680, 147),
		{v = [[0.024, 0.38, 1.18, 171, 49, 0.66, 0.41, 0.04]]}, sweep(0.079, 0.43, 0.81, 3114, 428)]), 0.61)

static func on_steel(r: Dictionary) -> void:
	r.grate_claws = take("casing", mix([blow(0, 0.034, 1.21, 7411, 610), blow(0.022, 0.031, 0.89, 6261, 857),
		ring(0.001, 0.154, 1.26, 2491), ring(0.021, 0.091, 0.93, 1397), ticks(0.028, 0.076, 0.89, 3694, 4),
		sweep(0.046, 0.081, 0.55, 6351, 1630)]), 0.17)
	r.wings_fold = take("swing", mix([sweep(0, 0.124, 1.23, 7187, 961, 0.04), blow(0, 0.12, 0.95, 3968, 232),
		ticks(0.003, 0.071, 0.97, 2684, 6), sweep(0.076, 0.161, 0.96, 881, 6117, 0.41),
		blow(0.174, 0.127, 0.86, 4151, 352), ring(0.018, 0.28, 0.62, 1037)]), 0.32)
	r.crow_peers = take("crow_warn", mix([{v = [[0, 0.118, 1.19, 530, 343, 0.19, 0.83, 0.16]]},
		{v = [[0.152, 0.186, 1.09, 441, 293, 0.23, 0.91, 0.09]]}, sweep(0.022, 0.196, 0.45, 4822, 1763),
		{t = [[0.151, 0.143, 0.54, 1703, 987, 0.012, 5]]}]), 0.18)

static func raise_friends(r: Dictionary) -> void:
	r.staff_floor = take("knuckle", mix([blow(0, 0.112, 1.24, 3410, 199), ring(0.008, 0.15, 0.83, 467),
		blow(0.054, 0.162, 1.04, 2651, 111), ticks(0.084, 0.276, 0.84, 1194, 5), blow(0.191, 0.099, 0.6, 2410, 258),
		{v = [[0, 0.57, 0.67, 405, 73, 0.48, 0.89, 0.19]]}]), 0.53)
	r.staff_take = take("grasp", mix([sweep(0, 0.171, 1.21, 3535, 661, 0.12), blow(0.057, 0.172, 1.16, 1822, 129),
		ticks(0.064, 0.132, 0.68, 1143, 8), {v = [[0.069, 0.37, 0.72, 92, 246, 0.46, 0.29, 0.93]]},
		ring(0.135, 0.46, 0.54, 681)]), 0.69)
	r.staff_drop = take("swing", mix([sweep(0, 0.21, 1.12, 2670, 481), ticks(0, 0.094, 1.2, 1043, 4),
		{v = [[0, 0.246, 0.62, 233, 116, 0.42, 0.61, 0.29]]}]), 0.47)
	r.staff_dull = take("knuckle", mix([blow(0, 0.16, 1.41, 1121, 107), ring(0.002, 0.104, 0.72, 476)]), 0.47)
	r.staff_burst = take("splinter", mix([blow(0, 0.19, 1.38, 4872, 202), ticks(0.014, 0.23, 1.36, 1362, 13),
		sweep(0.009, 0.2, 1.11, 4621, 1032, 0.06), blow(0.116, 0.18, 1.13, 2477, 117),
		ticks(0.174, 0.32, 0.78, 2122, 7)]), 0.71)
	r.staff_dark = take("rasp", mix([{v = [[0, 0.356, 0.71, 381, 54, 0.46, 0.85, 0.04]]},
		sweep(0, 0.21, 0.71, 5282, 531, 0.14), {t = [[0, 0.29, 1.23, 1182, 94, 0.01, 9]]}]), 0.21)
	r.friend_blows = take("chest", mix([blow(0, 0.146, 1.04, 2910, 92), sweep(0.01, 0.214, 0.79, 3193, 621),
		ring(0.038, 0.28, 0.53, 674), ticks(0.026, 0.108, 0.76, 1480, 6)]), 0.69)
	r.friend_hurt = take("stitch", mix([blow(0, 0.161, 1.13, 1813, 152), ring(0.015, 0.21, 0.78, 461),
		sweep(0, 0.233, 0.71, 2582, 311), {v = [[0.004, 0.252, 0.74, 194, 116, 0.56, 0.41, 0.12]]}]), 0.62)
	r.friend_unravel = take("snap", mix([{t = [[0, 0.17, 1.01, 1472, 544, 0.002, 27]]},
		{t = [[0.058, 0.17, 0.93, 1235, 391, 0.002, 19]]}, {t = [[0.151, 0.173, 1.12, 918, 263, 0.003, 23]]},
		ticks(0, 0.241, 1.15, 2822, 8), sweep(0, 0.32, 1.22, 3411, 465), blow(0.25, 0.28, 1.35, 1212, 72),
		blow(0.319, 0.21, 1.23, 2650, 116)]), 0.48)
	r.staff_light = {rate = 12000, drive = 1.68, loud = 0.86, sustain = true,
		t = [[0, 2.1, 0.81, 227, 227, 0.026, 0], [0, 2.1, 0.4, 459, 458, 0.04, 0]],
		v = [[0, 2.1, 0.55, 142, 164, 0.65, 0.22, 0.78]], n = [[0, 2.1, 0.19, 1337, 731, 245, 0.12, 0.14]]}
	# One breath swelling into three. The voices keep the same two rings
	# as the staff when the fight begins.
	var call := [sweep(0, 0.38, 1.43, 3180, 306, 0.07), blow(0.31, 0.47, 1.22, 2160, 64),
		ring(0.29, 2.4, 1.31, 459), sweep(0.15, 2.58, 0.95, 338, 3361, 0.78)]
	r.friend_voice = []
	for i in 3:
		call.append({v = [[0.12 + i * 0.33, 2.72 - i * 0.33, 0.85, 83 + 21 * i, 211 + 72 * i, 0.47, 0.15, 0.98]]})
		call.append(ring(0.56 + i * 0.71, 1.1, 0.93, 686 + i * 5))
		var voice := mix([ring(0, 0.27, 0.96, 459), ring(0.055, 0.26, 0.94, 686),
			{v = [[0, 0.28, 0.91, 112 + i * 19, 214, 0.61, 0.19, 0.86],
				[0.051, 0.27, 0.76, 217, 321 + i * 21, 0.64, 0.37, 0.91]]}, sweep(0, 0.3, 0.68, 4159, 469, 0.56)])
		r.friend_voice.append(voice.merged({rate = 16000, loud = 0.89, drive = 1.79, broken = true}))
	r.staff_call = mix(call).merged({rate = 16000, drive = 2.13, loud = 0.94})

static func lifting_floor(r: Dictionary) -> void:
	r.groan_steel = take("strain", mix([blow(0, 0.256, 1.12, 2873, 111), ring(0.007, 1.06, 0.65, 278),
		ring(0.03, 0.92, 0.65, 284), sweep(0, 1.01, 1.12, 553, 3140, 0.83),
		{v = [[0.04, 1.04, 1.23, 96, 327, 0.38, 0.31, 0.95]]}, ticks(0.441, 0.5, 0.98, 1670, 17),
		ring(0.776, 0.33, 0.84, 1032)]), 0.7)
	r.winch_horn = take("pressure", mix([{t = [[0, 0.54, 1.31, 224, 304, 0.054, 0.6]]},
		{t = [[0.006, 0.523, 0.81, 470, 455, 0.049, 0.51]]}, {t = [[0.02, 0.504, 0.58, 756, 911, 0.04, 0.88]]},
		sweep(0, 0.64, 0.64, 3714, 724, 0.16), {t = [[0.68, 0.48, 1.21, 213, 303, 0.046, 0.65]]},
		{t = [[0.694, 0.44, 0.87, 468, 453, 0.044, 0.78]]}, {t = [[0.69, 0.429, 0.52, 754, 909, 0.052, 0.69]]},
		sweep(0.68, 0.55, 0.55, 3785, 616, 0.18)]), 0.12)
	r.drum_slips = take("gears", mix([sweep(0, 0.38, 1.15, 4496, 638, 0.11), ticks(0, 0.19, 1.59, 1846, 8),
		ring(0.002, 0.46, 0.98, 706), blow(0.112, 0.36, 1.29, 2634, 74), blow(0.182, 0.69, 1.44, 1528, 47),
		ring(0.2, 0.78, 0.86, 255), ticks(0.21, 0.47, 0.87, 1156, 11)]), 0.58)
	r.brake_seats = take("lock", mix([blow(0, 0.291, 1.2, 3171, 106), blow(0.077, 0.42, 1.37, 1628, 56),
		ring(0.01, 0.65, 0.82, 441), ticks(0.042, 0.51, 0.68, 1078, 13), sweep(0.078, 0.53, 0.74, 1037, 273)]), 0.63)
	r.link_tight = take("grind", mix([sweep(0, 0.36, 1.24, 734, 4370, 0.63),
		{t = [[0.042, 0.36, 0.46, 687, 1161, 0.12, 3]]}, ticks(0.11, 0.22, 0.93, 2374, 6),
		ring(0.209, 0.33, 0.81, 1262)]), 0.54)
	var drum := [{t = [[0, 2.4, 0.64, 108, 108, 0.02, 0], [0, 2.4, 0.38, 330, 327, 0.03, 0]],
		n = [[0, 2.4, 0.89, 574, 776, 93, 0.05, 0.07]]}]
	for i in 20:
		var at := i * 0.11
		drum.append(blow(at, 0.13, 0.79 + 0.35 * sin(i * 1.31), 1835, 99))
		drum.append(ring(at + 0.013, 0.23, 0.72, randf_range(537, 629)))
		drum.append(ticks(at, 0.077, 0.6, 1356, 3))
	r.winch = mix(drum).merged({rate = 16000, drive = 1.73, loud = 0.94, sustain = true})

static func upstairs(r: Dictionary) -> void:
	r.slab_heel = take("step", mix([blow(0, 0.29, 1.35, 934, 52), ring(0.017, 0.29, 0.67, 139),
		blow(0.091, 0.19, 0.81, 1402, 83), sweep(0.105, 0.178, 0.5, 1711, 409, 0.18)]), 0.29)
	r.slab_dust = take("debris", mix([sweep(0, 0.203, 0.47, 2219, 651, 0.17), ticks(0.038, 0.35, 0.57, 1250, 9, 1),
		ticks(0.32, 0.226, 0.27, 2217, 4, 1)]), 0.13)
	r.lip_grab = take("palm", mix([blow(0, 0.136, 1.36, 3095, 127), blow(0.029, 0.224, 1.47, 1374, 62),
		ticks(0.042, 0.081, 0.74, 1491, 5), sweep(0.109, 0.26, 0.51, 2602, 532)]), 0.62)
	r.over_lip = take("rasp", mix([sweep(0, 0.552, 0.87, 696, 3147, 0.75),
		{v = [[0.31, 0.82, 1.07, 67, 137, 0.8, 0.22, 0.65]]}, {v = [[1.089, 0.47, 0.93, 138, 56, 0.86, 0.86, 0.16]]},
		ticks(0.69, 0.64, 0.24, 1146, 13, 1)]), 0.6)
	r.mouth_water = take("gurgle", mix([{v = [[0, 0.714, 0.89, 124, 64, 0.83, 0.75, 0.17]]},
		sweep(0.45, 0.52, 0.74, 1269, 1891, 0.71), ticks(0.14, 0.39, 0.3, 837, 13)]), 0.49)
	r.pull_back = take("shuffle", mix([sweep(0, 0.404, 1.07, 3092, 641, 0.17),
		{v = [[0.08, 0.535, 0.88, 172, 51, 0.63, 0.87, 0.09]]}]), 0.46)
	r.reach_rip = take("rip", mix([blow(0, 0.194, 1.19, 3353, 86), ticks(0.017, 0.148, 0.93, 1974, 9),
		sweep(0.019, 0.28, 1.12, 4369, 613), {v = [[0.044, 0.36, 0.9, 137, 208, 0.79, 0.53, 0.43]]}]), 0.72)
	r.arm_on_steps = take("chunk", mix([blow(0, 0.318, 1.33, 2291, 62), blow(0.092, 0.18, 0.97, 1542, 111),
		sweep(0.138, 0.33, 0.49, 2324, 641), blow(0.241, 0.166, 0.76, 1298, 83)]), 0.77)
	r.upstairs_cry = take("snarl", mix([{v = [[0, 0.31, 0.97, 73, 244, 0.8, 0.11, 0.77]]},
		{v = [[0.272, 0.661, 1, 213, 68, 0.74, 0.86, 0.14]]}, sweep(0.076, 0.77, 0.77, 3814, 1301, 0.25)]), 0.59)
	r.arm_on_steps.delay = 0.42 # the elbow strikes a step after the tear

static func executioner(r: Dictionary) -> void:
	r.haft_grip = take("grasp", mix([sweep(0, 0.164, 0.97, 2398, 546), blow(0.039, 0.143, 1.23, 1807, 121),
		ring(0.045, 0.189, 0.59, 397)]), 0.54)
	r.axe_stuck = take("kneel", mix([blow(0, 0.147, 0.83, 2744, 92), sweep(0, 0.202, 0.84, 423, 2735, 0.7),
		ticks(0.044, 0.11, 0.56, 932, 4)]), 0.45)
	r.skull_lever = take("crack", mix([blow(0, 0.205, 1.1, 2931, 98), ticks(0.027, 0.18, 0.86, 1597, 8),
		{v = [[0.031, 0.22, 0.81, 94, 154, 0.73, 0.18, 0.59]]}, sweep(0, 0.19, 0.9, 633, 3460, 0.7)]), 0.59)
	r.skull_splits = take("tear_free", mix([blow(0, 0.249, 1.32, 2653, 58),
		sweep(0.015, 0.38, 1.01, 4140, 721, 0.12), ticks(0, 0.17, 0.74, 1289, 7), ring(0.042, 0.5, 0.81, 872),
		ring(0.049, 0.283, 0.43, 1714)]), 0.69)
	r.skull_slip = take("squelch", mix([sweep(0, 0.23, 1.1, 2829, 416, 0.27), blow(0.058, 0.26, 1.03, 1621, 69),
		ticks(0.11, 0.19, 0.72, 864, 6)]), 0.66)
	r.belt_axe = take("shuffle", mix([sweep(0, 0.203, 1.06, 3362, 631, 0.24), blow(0.129, 0.2, 1.36, 1213, 75),
		ring(0.14, 0.178, 0.72, 882), ticks(0.151, 0.088, 0.82, 2013, 3)]), 0.25)
	r.belt_free = take("click", mix([blow(0, 0.086, 1.1, 3430, 206), ticks(0.019, 0.098, 0.59, 2290, 3)]), 0.4)
	r.haft_catch = take("clack", mix([sweep(0, 0.23, 1.12, 592, 3122, 0.57), ring(0.02, 0.359, 0.96, 872),
		blow(0.163, 0.162, 1.2, 2366, 96), ring(0.162, 0.17, 0.62, 384)]), 0.28)
	r.axe_arc = take("swing", mix([sweep(0, 0.216, 1.2, 567, 3503, 0.71),
		sweep(0.132, 0.216, 0.97, 1874, 229, 0.13), {t = [[0.054, 0.271, 0.42, 328, 71, 0.09, 6]]},
		ring(0.094, 0.19, 0.26, 885)]), 0.36)
	r.axe_bite = take("pound", mix([blow(0, 0.27, 1.44, 2343, 63), blow(0.029, 0.19, 0.86, 3323, 124),
		ticks(0.028, 0.079, 0.76, 1071, 4)]), 0.42)
	r.axe_through = take("slice", mix([sweep(0, 0.268, 1.2, 3381, 671, 0.16), blow(0.024, 0.146, 0.92, 2619, 114),
		ticks(0.074, 0.208, 0.68, 936, 8)]), 0.61)
	r.blade_shard = take("snap", mix([blow(0, 0.124, 0.93, 4294, 184), ring(0, 0.483, 1.41, 889),
		ring(0, 0.23, 0.53, 2194), ticks(0.087, 0.16, 0.58, 2421, 3)]), 0.32)
	r.axe_timber = take("splinter", mix([blow(0, 0.287, 1.3, 2854, 68), ticks(0.024, 0.25, 0.9, 1261, 11, 1),
		blow(0.114, 0.257, 0.78, 1229, 93), ring(0.032, 0.272, 0.4, 875)]), 0.7)
	r.axe_stone = take("spall", mix([blow(0, 0.31, 1.22, 3876, 78), ring(0.003, 0.584, 1.17, 873),
		ring(0.006, 0.438, 0.85, 2260), ticks(0.071, 0.214, 0.58, 2398, 6)]), 0.65)
	r.axe_breaks = take("splinter", mix([blow(0, 0.25, 1.46, 2905, 84), ring(0, 0.183, 0.77, 861),
		blow(0.117, 0.311, 1.14, 3320, 64), ticks(0.132, 0.284, 1.08, 1849, 9), sweep(0.12, 0.34, 1.03, 2825, 591)]), 0.81)
	r.haft_floor = take("clack", mix([blow(0, 0.126, 1.24, 2132, 144), ring(0, 0.14, 0.77, 378),
		blow(0.124, 0.13, 0.83, 1870, 128), blow(0.19, 0.11, 0.56, 1833, 134)]), 0.36)
	r.axe_planted = take("hammer", mix([blow(0, 0.238, 1.28, 2133, 68), ring(0.014, 0.61, 0.92, 867),
		ticks(0.023, 0.19, 0.62, 1586, 5), ring(0.068, 0.39, 0.47, 347)]), 0.55)
	r.axe_unstick = take("grind", mix([sweep(0, 0.26, 1.06, 573, 3261, 0.69), ring(0.15, 0.501, 1.14, 864),
		ring(0.15, 0.251, 0.68, 1792), blow(0.143, 0.157, 1.04, 1862, 123)]), 0.4)
	r.blade_shard.delay = 0.103
	r.axe_breaks.delay = 0.137

static func against_stone(r: Dictionary) -> void:
	r.body_wall = take("backfall", mix([blow(0, 0.167, 1.51, 2920, 95), blow(0.009, 0.453, 1.93, 1180, 49),
		blow(0.034, 0.156, 1.29, 3794, 132), ticks(0.037, 0.104, 0.92, 1396, 8),
		{t = [[0.013, 0.415, 1.19, 178, 44, 0.001, 11], [0.036, 0.311, 0.81, 359, 123, 0.004, 15]]},
		blow(0.091, 0.347, 1.19, 1465, 64), ring(0.037, 0.57, 0.76, 168),
		sweep(0.061, 0.412, 0.71, 3342, 498, 0.22), ticks(0.137, 0.552, 0.45, 2179, 12, 1),
		blow(0.372, 0.187, 0.47, 2133, 139), ticks(0.418, 0.46, 0.35, 1345, 8)]), 0.57)
	r.body_wall.body.drive = 2.54
	r.body_wall.body.echo = [[0.078, 0.27], [0.149, 0.12]]

static func boss_gun(r: Dictionary) -> void:
	r.prize_tear = take("tear_free", mix([blow(0, 0.326, 1.26, 3146, 78),
		sweep(0.013, 0.435, 1.18, 529, 3608, 0.59), {v = [[0.046, 0.484, 0.68, 59, 172, 0.72, 0.19, 0.83]]},
		ticks(0.089, 0.173, 0.98, 1417, 9), ring(0.195, 0.54, 0.76, 736)]), 0.66)
	r.prize_spin = take("swing", mix([sweep(0, 0.245, 0.72, 3789, 662, 0.23),
		sweep(0.274, 0.264, 0.87, 3890, 695, 0.27), sweep(0.552, 0.283, 1.07, 3739, 576, 0.31),
		sweep(0.856, 0.362, 1.28, 3661, 403, 0.36), {t = [[0.04, 1.128, 0.34, 877, 364, 0.54, 0.51]]}]), 0.13)
	r.prize_roof = take("hammer", mix([blow(0, 0.452, 1.67, 2590, 51), blow(0.049, 0.275, 1.47, 3340, 82),
		ring(0.013, 1.09, 1.11, 735), ring(0.048, 0.81, 0.64, 1101), ticks(0.083, 0.39, 0.67, 2355, 13),
		ticks(0.314, 0.78, 0.36, 1185, 11)]), 0.51)
	r.prize_draw = take("rack", mix([sweep(0, 0.255, 1.2, 593, 3358, 0.74), blow(0.135, 0.158, 1.12, 2880, 131),
		ring(0.151, 0.71, 0.87, 735), ring(0.277, 0.66, 0.68, 1469), ticks(0.181, 0.16, 0.69, 2320, 7)]), 0.64)
	r.old_gun_back = take("lock", mix([sweep(0, 0.174, 1.11, 1232, 3407, 0.6), blow(0.092, 0.174, 1.27, 3018, 154),
		ticks(0.159, 0.116, 0.75, 1690, 4)]), 0.51)
	r.trade_in = take("mag_in", mix([blow(0, 0.195, 1.34, 2110, 103), ring(0.007, 0.192, 0.64, 478),
		ticks(0.06, 0.173, 0.71, 1673, 5)]), 0.6)
	r.swallowed_load = take("squelch", mix([blow(0, 0.313, 1.42, 2424, 61),
		sweep(0.044, 0.523, 1.06, 3945, 615, 0.19), ticks(0.099, 0.71, 0.96, 1811, 21, 1),
		blow(0.226, 0.316, 1.02, 1724, 98), ring(0.273, 0.54, 0.62, 663)]), 0.59)
	r.trade_in.delay = 0.314
	r.prize_pulse = {rate = 12000, drive = 1.62, loud = 0.86, sustain = true,
		t = [[0, 2.25, 0.89, 120, 91, 0.036, 0], [0, 2.25, 0.37, 347, 368, 0.09, 0],
			[0, 2.25, 0.21, 736, 735, 0.15, 0]],
		n = [[0, 2.25, 0.74, 554, 1480, 246, 0.32, 0.18]]}

static func cage_lamps(r: Dictionary) -> void:
	r.cage_dark = take("lock", mix([blow(0, 0.142, 1.21, 4773, 154), ticks(0.019, 0.149, 0.98, 3124, 6, 1),
		{t = [[0.006, 0.197, 0.68, 984, 118, 0.004, 19]]}, sweep(0.031, 0.183, 0.78, 3458, 496, 0.21)]), 0.51)
	r.cage_spark = take("click", mix([blow(0, 0.084, 1.24, 3703, 174), ticks(0.011, 0.088, 1.02, 2612, 4),
		blow(0.107, 0.12, 1.18, 3091, 141), {t = [[0.113, 0.328, 0.51, 243, 357, 0.011, 9]]},
		ring(0.113, 0.29, 0.47, 1428), sweep(0.119, 0.22, 0.89, 981, 3766, 0.24)]), 0.51)

static func convict(r: Dictionary) -> void:
	r.convict_chain = take("grind", mix([sweep(0, 0.19, 0.81, 794, 4330), ring(0.003, 0.087, 0.56, 1170),
		ticks(0.007, 0.15, 0.81, 2140, 6, 0.96), ring(0.032, 0.13, 0.48, 1690), blow(0.087, 0.064, 0.83, 4200, 244),
		ring(0.105, 0.18, 0.61, 978), ring(0.147, 0.086, 0.43, 2610)]), 0.71)
	r.bomb_catch = take("lock", mix([blow(0, 0.058, 1, 5200, 351), ring(0, 0.097, 0.73, 1286),
		blow(0.047, 0.04, 0.94, 3400, 224), ring(0.048, 0.07, 0.68, 1940)]), 0.86)
	r.fuse_burn = []
	for i in 4:
		r.fuse_burn.append(take("ignite", mix([sweep(0, 0.153, 0.74, 8400, 5270, 0.31),
			ticks(0, 0.124, 0.59, 4200, 13, 1), ticks(randf_range(0.017, 0.091), 0.036, 1.2, 2840, 3, 0.92),
			{n = [[0, 0.19, 0.78, 8700, 6120, 2820, 0.011, 11]]}]), 0.13))
	r.convict_roar = take("scream", mix([{v = [[0, 0.76, 0.88, 132, 344, 0.62, 0.66, 0.18]]},
		{v = [[0.014, 0.83, 1.21, 85, 117, 0.38, 0.63, 0.16]]}, ring(0.08, 0.17, 0.51, 1134),
		ticks(0.15, 0.32, 0.56, 1700, 6, 0.91)]), 0.77)
	r.bomb_lift = take("rack", mix([sweep(0, 0.26, 1.4, 385, 3120, 0.63), ring(0.012, 0.2, 0.59, 869),
		ticks(0.038, 0.23, 0.91, 1840, 7, 0.93), blow(0.197, 0.095, 1.14, 3980, 192)]), 0.71, 1)
	r.bomb_knee = take("hammer", mix([blow(0, 0.194, 1.33, 2400, 67), blow(0.008, 0.23, 0.96, 931, 114),
		ticks(0.023, 0.16, 0.66, 1490, 6, 0.88), ring(0.012, 0.26, 0.66, 483)]), 0.71)
	r.bomb_shell = take("wall_crash", mix([blow(0, 0.127, 1.06, 5810, 105), ring(0, 0.29, 0.95, 768),
		ring(0.002, 0.18, 0.84, 1823), ticks(0.009, 0.17, 0.69, 2930, 8, 0.88), sweep(0.02, 0.24, 0.64, 5654, 1410)]), 0.78)

# A corner hits first, then the broad face of the block. Keep a gap before the next stone.
static func tread_stone(r: Dictionary) -> void:
	r.stone_step = []
	for i in 6:
		var seat := randf_range(0.009, 0.018)
		var hz := randf_range(812, 934)
		r.stone_step.append(take("impact", mix([ring(0, 0.031, 1.1, hz * 1.8),
			ring(0.001, 0.048, 1.39, hz), ring(0.003, 0.05, 0.94, hz * 0.51),
			blow(seat, 0.043, 0.89, 1780, 140), ring(seat, 0.047, 1.16, hz * 0.68)]), 0.63, i % 2))
	r.seal = take("spall", mix([blow(0, 0.085, 1.39, 5200, 161), ring(0.003, 0.13, 0.92, 745),
		blow(0.019, 0.33, 1.51, 1670, 58), ring(0.024, 0.35, 0.94, 272),
		ticks(0.04, 0.19, 0.44, 1720, 7, 0.95)]), 0.53)
	r.paving = take("spall", mix([blow(0, 0.08, 1.35, 963, 107), ticks(0, 0.124, 0.66, 1560, 7, 0.98),
		ring(0.044, 0.12, 0.69, 570), sweep(0.014, 0.136, 0.59, 2710, 650)]), 0.54)

# The adhesive pulls fibres free faster and faster until the strip snaps off.
static func tear_strip(at: float, length: float, gain: float, count: int) -> Dictionary:
	var strip := sweep(at, length, gain * 0.29, 1470, 3960, 0.65)
	for i in count:
		var u := (i + randf() * 0.29) / count
		var start := at + length * u * (1.68 - u * 0.68)
		var edge := randf_range(3100, 6400)
		var force := gain * randf_range(0.45, 0.98)
		strip.n.append([start, 0.014, force, edge, edge * 0.61, 542, 0.00019, 374])
		strip.n.append([start, 0.023, force * 1.31, 1820, 830, 215, 0.00042, 216])
		strip.get_or_add("m", []).append([start, 0.027, force * 1.28, randf_range(457, 769) * (1 + u), 207])
	return strip

static func dress_wound(r: Dictionary) -> void:
	for packet: Dictionary in r.bandage:
		var pull := randf_range(0.37, 0.48)
		var rip := pull + randf_range(0.31, 0.39)
		packet.detail = 0.86
		packet.body = mix([tear_strip(0.039, 0.113, 0.48, 8), tear_strip(pull, rip - pull, 1.09, 21),
			blow(rip, 0.044, 0.83, 4610, 284), sweep(rip + 0.066, 0.139, 0.6, 3760, 980),
			blow(rip + 0.233, 0.093, 0.77, 2180, 121), sweep(rip + 0.217, 0.199, 0.71, 4170, 790, 0.2),
			blow(rip + 0.47, 0.092, 0.7, 1740, 102), sweep(rip + 0.456, 0.255, 0.62, 3010, 620, 0.15)])
		packet.body.drive = 1.46

static func grave_earth(r: Dictionary) -> void:
	r.hole_wakes = take("dig", mix([blow(0, 0.384, 1.32, 1651, 48), ticks(0.032, 0.45, 0.74, 1154, 13, 1),
		sweep(0.05, 0.58, 0.85, 773, 3526, 0.22)]), 0.61)
	r.hole_swallows = take("plop", mix([sweep(0, 0.273, 1.12, 3802, 528, 0.4), blow(0.094, 0.217, 1.24, 1792, 83),
		ticks(0.178, 0.157, 0.63, 912, 6)]), 0.57)
	r.burrow_in = take("dig", mix([blow(0, 0.31, 1.47, 2461, 71), sweep(0.021, 0.396, 1.4, 3934, 272, 0.21),
		ticks(0.061, 0.26, 0.87, 1076, 11), blow(0.151, 0.341, 1.1, 1078, 44)]), 0.62)
	r.came_along = take("pound", mix([blow(0, 0.28, 1.41, 1273, 59), blow(0.23, 0.179, 1.07, 1681, 79),
		blow(0.366, 0.294, 1.27, 1153, 62), ticks(0.396, 0.52, 0.74, 1248, 11, 1)]), 0.45)
	r.grave_buckles = take("dig", mix([sweep(0, 0.94, 1.18, 342, 3064, 0.85), blow(0.05, 0.276, 0.91, 1393, 65),
		blow(0.329, 0.34, 1.14, 1740, 54), blow(0.559, 0.352, 1.37, 2163, 63), ticks(0.411, 0.51, 0.67, 1149, 13)]), 0.57)
	r.grave_splits = take("wreck", mix([blow(0, 0.512, 1.62, 2672, 57), ticks(0, 0.38, 1.03, 1384, 17, 1),
		sweep(0.022, 0.46, 1.19, 3402, 469), blow(0.062, 0.36, 1.36, 1184, 47), ticks(0.219, 0.627, 0.59, 2172, 11)]), 0.58)
	r.heap_wakes = take("scream", mix([{v = [[0, 0.84, 1.16, 58, 178, 0.73, 0.17, 0.9]]},
		{v = [[0.108, 1.03, 0.96, 178, 53, 0.86, 0.81, 0.21]]}, {v = [[0.193, 0.86, 0.89, 79, 282, 0.73, 0.11, 0.85]]},
		sweep(0.16, 1.14, 1.07, 972, 3965, 0.62)]), 0.38)
	r.neck_stumps = take("gurgle", mix([sweep(0, 0.565, 1.2, 682, 2849, 0.63),
		sweep(0.309, 0.64, 1.27, 2824, 328, 0.17), ticks(0.22, 0.81, 0.71, 739, 27, 1),
		blow(0.22, 0.487, 0.73, 941, 47)]), 0.54)
	r.under_tiles = {rate = 16000, drive = 2.17, loud = 0.93, sustain = true,
		n = [[0, 2.68, 0.72, 1270, 527, 160, 0.17, 0.33], [0.82, 1.85, 0.69, 670, 2070, 180, 0.41, 0.17],
			[0, 2.69, 1.24, 347, 228, 53, 0.12, 0.38]],
		v = [[0.1, 2.32, 0.81, 56, 128, 0.8, 0.23, 0.78]], m = []}
	for i in 51:
		var when := randf_range(0, 2.61)
		r.under_tiles.n.append([when, 0.074, randf_range(0.56, 1.36), 2770, 841, 154, 0.001, 52])
		r.under_tiles.m.append([when, 0.075, 0.76, randf_range(327, 1160), 64])
	for i in 9:
		var hit := randf_range(0, 2.41)
		r.under_tiles.n.append([hit, 0.19, 1.56, 1350, 292, 97, 0.005, 27])
	r.breathing_grave = {rate = 16000, drive = 1.38, loud = 0.87, sustain = true,
		v = [[0, 2.11, 0.88, 54, 88, 0.91, 0.23, 0.61], [1.44, 2.62, 0.59, 79, 41, 0.68, 0.65, 0.34]],
		n = [[0.21, 1.92, 0.7, 233, 948, 126, 0.71, 0.41], [1.52, 2.48, 0.66, 898, 304, 72, 0.4, 0.97]]}

static func let_go(r: Dictionary) -> void:
	r.palm_free = take("palm", mix([sweep(0, 0.141, 1.13, 874, 4210, 0.72), ticks(0.04, 0.103, 0.64, 1612, 7, 1),
		blow(0.106, 0.066, 0.84, 3700, 172), sweep(0.122, 0.179, 0.58, 3760, 711, 0.17)]), 0.68)
	r.shaft_draft = take("wind", mix([sweep(0, 0.61, 1.04, 287, 2451, 0.63),
		sweep(0.17, 0.37, 0.75, 1970, 292, 0.32), {t = [[0.05, 0.59, 0.43, 116, 42, 0.28, 2.1]]}]), 0.75)
	r.ceiling_in = take("wreck", mix([blow(0, 0.21, 1.21, 4900, 147), ring(0.013, 0.25, 0.63, 639),
		ticks(0.019, 0.34, 0.77, 2840, 16, 1), blow(0.053, 0.115, 0.57, 3700, 181),
		ticks(0.224, 0.44, 0.53, 1324, 13, 1)]), 0.72)
	r.grate_drop = take("hammer", mix([blow(0, 0.18, 1.19, 2704, 92), ring(0, 0.37, 0.85, 589),
		ring(0.005, 0.28, 0.63, 1720), ring(0.047, 0.72, 1.18, 317), blow(0.032, 0.099, 0.85, 4800, 211),
		ticks(0.081, 0.31, 0.81, 1782, 7, 1)]), 0.63)

static func chain_cuts(r: Dictionary) -> void:
	r.blade_casing = take("hammer", mix([blow(0, 0.128, 1.37, 6440, 153), ring(0.003, 0.317, 1.18, 1631),
		ring(0.001, 0.206, 0.83, 2707), sweep(0.004, 0.106, 0.89, 1340, 7120, 0.14), ring(0.018, 0.32, 0.92, 541),
		ring(0.041, 0.39, 1.63, 2158), ring(0.033, 0.346, 1.75, 1098),
		ticks(0.057, 0.151, 0.67, 2560, 8, 1)]), 0.63, 1)
	r.blade_chain = take("rack", mix([blow(0, 0.105, 1.35, 7210, 157), ring(0, 0.25, 1.08, 871),
		ring(0.007, 0.234, 0.87, 2429), ticks(0.011, 0.12, 0.92, 1713, 9, 1),
		ring(0.032, 0.24, 1.59, 1490), ring(0.088, 0.218, 1.41, 2410),
		sweep(0.003, 0.114, 1.16, 5620, 1410, 0.08)]), 0.53, 1)
	r.links_taut = take("clack", mix([ticks(0, 0.089, 0.92, 1440, 7, 0.8), sweep(0, 0.088, 0.73, 1440, 7100, 0.73),
		blow(0.06, 0.124, 1.12, 2370, 103), ring(0.063, 0.174, 1.22, 721), ring(0.068, 0.227, 0.99, 1411),
		ring(0.096, 0.154, 0.86, 2611), ring(0.123, 0.23, 1.16, 1230)]), 0.47)
	r.links_taut.delay = 0.042

static func saw_teeth(r: Dictionary) -> void:
	r.cut_through = take("shatter", mix([blow(0, 0.15, 1.48, 6120, 158), ring(0, 0.21, 0.93, 964),
		ticks(0.01, 0.21, 0.71, 2702, 12, 1), sweep(0.015, 0.31, 1.15, 5860, 734, 0.12), ring(0.03, 0.321, 0.86, 1914)]), 0.61)
	r.mill_steel = []
	for tooth in 4:
		var hz := randf_range(701, 877)
		r.mill_steel.append(take("grind", mix([sweep(0, 0.171, 1.14, 1370, 4410, 0.42),
			ring(0.008, 0.168, 0.88, hz), ring(0.046, 0.148, 0.93, hz * 1.83),
			ticks(0, 0.14, 0.68, 2840, 16, 0.89),
			{t = [[0, 0.164, 0.62, 294, 363, 0.012, 11]]}]), 0.54))

static func bench(r: Dictionary) -> void:
	r.gun_down = take("thud", mix([blow(0, 0.089, 1.15, 1870, 102), steel(0.003, 0.68, 873),
		blow(0.047, 0.082, 0.81, 2610, 143), steel(0.057, 0.44, 1470), steel(0.096, 0.28, 980)]), 0.57)
	r.peg_free = hardware([steel(0, 0.58, 1860), sweep(0.004, 0.07, 0.49, 1280, 4930), steel(0.052, 0.91, 1540),
		steel(0.069, 0.27, 2671), ring(0.054, 0.127, 0.21, 2455)])
	r.part_loose = hardware([steel(0, 1.03, 1371), steel(0.033, 0.79, 932), sweep(0.038, 0.066, 0.39, 5220, 980)])
	r.thread_turn = hardware([steel(0, 0.68, 1027), ticks(0.009, 0.098, 0.28, 1070, 7, 0.38),
		sweep(0.002, 0.105, 0.31, 1240, 2680, 0.55), steel(0.103, 0.83, 1582), steel(0.113, 0.43, 1640)])
	r.rail_tap = hardware([blow(0, 0.036, 1.08, 4210, 197), steel(0, 1.01, 940), steel(0.013, 0.47, 1382)])
	r.peg_back = hardware([steel(0, 0.86, 1406), steel(0.022, 0.61, 1971), steel(0.062, 0.29, 1360),
		ring(0, 0.21, 0.4, 1182)])
	r.gun_up = take("shuffle", mix([sweep(0, 0.082, 0.61, 780, 3040), steel(0.063, 0.6, 1012),
		steel(0.072, 0.85, 832), blow(0.14, 0.063, 0.88, 1430, 162), steel(0.148, 0.53, 1398)]), 0.33)

static func brace_for_wave(r: Dictionary) -> void:
	r.chest_palm = take("palm", mix([blow(0, 0.084, 1.28, 3530, 136), blow(0.009, 0.144, 1.31, 1410, 65),
		sweep(0.025, 0.153, 0.73, 2040, 690), ticks(0.025, 0.117, 0.38, 1280, 5)]), 0.62)
	r.glove_skid = take("shuffle", mix([sweep(0, 0.319, 1.15, 2760, 510, 0.21),
		ticks(0.018, 0.219, 0.34, 731, 18, 1), sweep(0.114, 0.167, 0.78, 580, 2140, 0.23),
		blow(0.226, 0.084, 0.49, 1160, 125)]), 0.31)

static func hanging_claw(r: Dictionary) -> void:
	r.claw_feed = hardware([steel(0, 1.24, 652), steel(0.053, 1.0, 819), steel(0.086, 0.86, 1126),
		steel(0.148, 1.05, 549), steel(0.175, 0.86, 941), steel(0.249, 0.93, 643), steel(0.264, 0.61, 1234),
		ticks(0.33, 0.344, 0.71, 1130, 12, 0.27), sweep(0.066, 0.591, 0.57, 731, 3425, 0.65),
		blow(0.679, 0.151, 1.31, 3940, 98), ring(0.68, 0.402, 0.84, 648), ring(0.69, 0.339, 0.71, 1776)])
	r.claw_yawn = hardware([steel(0, 0.77, 616), sweep(0, 0.354, 1.15, 1260, 3490, 0.6),
		{t = [[0.021, 0.298, 0.46, 320, 734, 0.145, 3], [0.053, 0.26, 0.44, 579, 1394, 0.112, 3]]},
		ticks(0.132, 0.12, 0.53, 1293, 7), steel(0.298, 1.11, 736), steel(0.311, 1.19, 1184)])
	r.claw_plunge = take("swing", mix([sweep(0, 0.345, 1.22, 940, 6340, 0.78),
		ticks(0.001, 0.321, 0.52, 1321, 15, 0.05), {t = [[0, 0.338, 0.75, 470, 74, 0.212, 3]]},
		sweep(0.155, 0.19, 1.08, 2240, 217, 0.78)]), 0.43)
	r.claw_crash = take("slam", mix([blow(0, 0.177, 1.39, 6350, 95), blow(0.009, 0.381, 1.58, 1820, 49),
		ring(0, 0.62, 0.67, 257), ring(0.012, 0.37, 0.53, 728), ticks(0.073, 0.32, 0.43, 1890, 14),
		blow(0.117, 0.096, 0.78, 3430, 173)]), 0.63)
	r.claw_shut = take("lock", mix([sweep(0, 0.115, 0.91, 1070, 6530, 0.62), blow(0.087, 0.119, 1.28, 4130, 128),
		blow(0.108, 0.139, 0.98, 2180, 76), ring(0.099, 0.195, 0.78, 981), ticks(0.094, 0.053, 0.64, 2163, 4)]), 0.63)
	r.collar_hook = take("rip", mix([ticks(0.036, 0.198, 0.62, 702, 17), blow(0.08, 0.131, 1.16, 1280, 83),
		{v = [[0.177, 0.325, 0.61, 138, 75, 0.7, 0.15, 0.95]]}, sweep(0.118, 0.412, 1.05, 514, 2710, 0.33)]), 0.36)
	r.claw_load = take("hoist", mix([blow(0, 0.109, 1.03, 4160, 117), ticks(0.005, 0.48, 0.61, 538, 12, 0.23),
		sweep(0.039, 0.5, 0.77, 4210, 930), {t = [[0.041, 0.539, 0.82, 196, 354, 0.18, 2]]},
		{t = [[0.098, 0.47, 0.41, 323, 589, 0.29, 4]]}, blow(0.497, 0.24, 1.18, 3730, 73),
		ring(0.514, 0.377, 0.49, 460)]), 0.36)
	r.collar_torn = take("tear_free", mix([sweep(0, 0.149, 1.13, 1320, 5970, 0.63), ticks(0, 0.165, 0.69, 1570, 21),
		blow(0.138, 0.139, 1.31, 3520, 77), steel(0.139, 0.91, 1550), ring(0.163, 0.259, 0.59, 465)]), 0.47)
	r.claw_reel = hardware([steel(0, 0.73, 832), steel(0.044, 0.84, 751), steel(0.078, 1.05, 529),
		ticks(0.111, 0.512, 0.48, 1120, 11, 0.17), ring(0.104, 0.512, 0.81, 412),
		sweep(0.042, 0.89, 0.76, 3560, 480, 0.29), {t = [[0, 0.89, 0.76, 215, 69, 0.052, 4]]}])
	r.claw_spall = hardware([blow(0, 0.102, 1.31, 6810, 124), steel(0, 1.3, 1460), steel(0.011, 1.2, 2341),
		ring(0, 0.84, 0.98, 564), ring(0.001, 0.506, 0.74, 819), ring(0.005, 0.34, 0.68, 2738),
		ticks(0.13, 0.49, 0.56, 1274, 9), sweep(0.096, 0.47, 0.67, 4300, 475)])

static func face_to_face(r: Dictionary) -> void:
	r.coat_fists = take("rip", mix([sweep(0, 0.184, 0.82, 4800, 710), blow(0.03, 0.109, 1.24, 1650, 104),
		ticks(0.046, 0.138, 0.56, 1120, 13), blow(0.113, 0.144, 1.17, 2280, 75)]), 0.42)
	r.knee_whirl = take("swing", mix([sweep(0, 0.128, 0.92, 810, 3990, 0.74), ticks(0, 0.061, 0.4, 700, 6),
		blow(0.028, 0.069, 0.76, 2370, 124)]), 0.47)
	r.jaw_heel = take("head", mix([blow(0, 0.155, 1.46, 4760, 99), blow(0.006, 0.222, 1.32, 970, 52),
		blow(0.049, 0.09, 0.84, 6750, 126), ticks(0.033, 0.176, 0.69, 2900, 12), sweep(0.037, 0.181, 0.71, 5400, 390)]), 0.86)
	r.spin_away = {rate = 22050, loud = 0.91, drive = 1.34, broken = true,
		v = [[0.095, 0.62, 1.25, 339, 82, 0.55, 0.33, 0.71], [0.145, 0.47, 0.56, 293, 97, 0.75, 0.05, 0.41],
			[0.49, 0.49, 0.26, 113, 57, 0.74, 0.37, 0.25]],
		n = [[0.105, 0.628, 0.35, 4290, 1210, 550, 0.039, 5]]}

static func broken_corner(r: Dictionary) -> void:
	r.shackle_burst = take("hammer", mix([blow(0, 0.142, 1.24, 7130, 159), ring(0.002, 0.853, 0.87, 392),
		blow(0.047, 0.217, 1.4, 5190, 76), ring(0.051, 0.64, 0.71, 794), ticks(0.08, 0.471, 0.76, 1423, 11),
		sweep(0.098, 0.529, 1.06, 6230, 412, 0.19)]), 0.68)
	r.corner_gives = take("wreck", mix([blow(0, 0.313, 1.31, 1170, 61),
		{t = [[0.041, 0.715, 0.87, 127, 31, 0.07, 4]]}, blow(0.162, 0.347, 1.34, 2310, 47),
		sweep(0.182, 1.132, 0.92, 2640, 493, 0.17), ring(0.067, 0.88, 0.36, 154), ticks(0.164, 0.409, 0.51, 537, 12)]), 0.54)
	r.corner_tally = take("coins", mix([blow(0, 0.082, 1.07, 3510, 188), ticks(0.011, 0.164, 0.64, 1730, 9),
		ring(0.028, 0.27, 0.67, 1049), blow(0.166, 0.125, 1.08, 2140, 111), ring(0.173, 0.335, 0.71, 1552),
		ring(0.186, 0.25, 0.32, 2998)]), 0.65)

static func on_the_slope(r: Dictionary) -> void:
	r.post_grip = take("palm", mix([blow(0, 0.115, 1.24, 4850, 136), blow(0.017, 0.164, 1.05, 1410, 76),
		ring(0.017, 0.32, 0.61, 409), ring(0.026, 0.192, 0.48, 1131), sweep(0.029, 0.195, 0.55, 2660, 590)]), 0.67)
	r.post_slip = take("shuffle", mix([sweep(0, 0.242, 0.94, 4480, 860, 0.23), ring(0.008, 0.165, 0.45, 485),
		ticks(0.029, 0.157, 0.65, 1331, 9), blow(0.139, 0.093, 1.01, 1280, 89)]), 0.51)
	r.post_lost = take("rip", mix([sweep(0, 0.264, 1.03, 880, 6150, 0.65), ticks(0.02, 0.144, 0.61, 895, 11),
		blow(0.158, 0.124, 1.05, 2350, 89), {v = [[0.158, 0.43, 0.86, 183, 89, 0.8, 0.58, 0.13]]}]), 0.34)
	r.soles_slide = take("step", mix([blow(0, 0.117, 0.86, 1790, 143), sweep(0.016, 0.389, 1.11, 1110, 4260, 0.27),
		ticks(0.058, 0.214, 0.55, 838, 15), sweep(0.147, 0.369, 0.78, 3810, 610, 0.11),
		blow(0.281, 0.069, 0.64, 2140, 129)]), 0.54)
	r.sliding_dead = take("shuffle", mix([sweep(0, 0.682, 1.1, 5190, 820, 0.21), blow(0.068, 0.144, 0.9, 1830, 96),
		ticks(0.043, 0.354, 0.49, 1781, 13), {v = [[0.138, 0.69, 0.84, 82, 174, 0.62, 0.78, 0.07]]}]), 0.57)
	r.shoulder_post = take("impact", mix([blow(0, 0.19, 1.27, 2110, 79), ring(0.008, 0.39, 0.73, 347),
		ring(0.018, 0.245, 0.43, 879), blow(0.052, 0.173, 0.93, 3490, 106), ticks(0.119, 0.157, 0.41, 1440, 6)]), 0.73)
	r.ankle_jolt = take("grasp", mix([blow(0, 0.147, 1.31, 3420, 76), ticks(0.018, 0.081, 0.65, 1340, 10),
		blow(0.066, 0.089, 0.74, 2190, 133), sweep(0.057, 0.253, 0.86, 3680, 530),
		{v = [[0.036, 0.46, 0.96, 82, 139, 0.63, 0.53, 0.35]]}]), 0.46)
	r.boot_pull = take("strain", mix([ticks(0, 0.134, 0.74, 862, 9), sweep(0, 0.215, 0.91, 5190, 680),
		blow(0.109, 0.164, 1.26, 1560, 87), {v = [[0.057, 0.341, 0.85, 135, 63, 0.53, 0.13, 0.63]]}]), 0.53)
	r.boot_clear = take("crack", mix([blow(0, 0.106, 1.46, 3920, 86), blow(0.009, 0.183, 1.18, 1320, 53),
		ticks(0.027, 0.097, 0.69, 1860, 7), sweep(0.043, 0.195, 0.76, 5100, 1390)]), 0.79)
	r.slide_bump = take("collision", mix([blow(0, 0.17, 1.34, 2210, 87), blow(0.069, 0.155, 1.17, 1380, 57),
		sweep(0.023, 0.33, 0.81, 3150, 630), {v = [[0.011, 0.25, 0.71, 130, 87, 0.61, 0.57, 0.06]]}]), 0.61)

static func painted_lid(r: Dictionary) -> void:
	r.lid_body = take("splinter", mix([blow(0, 0.088, 1.18, 3170, 121), ring(0.005, 0.148, 0.83, 281),
		ring(0.009, 0.11, 0.6, 514), blow(0.063, 0.19, 1.24, 1560, 78), ticks(0.064, 0.14, 0.46, 1240, 5, 1)]), 0.58, 1)
	r.lid_skull = take("crack", mix([blow(0, 0.053, 1.33, 7150, 227), ring(0.005, 0.31, 1.1, 957),
		ring(0.016, 0.2, 0.7, 1432), ticks(0.014, 0.073, 0.6, 2270, 5, 0.86), blow(0.041, 0.119, 0.8, 2350, 110),
		ring(0.069, 0.34, 0.64, 1970)]), 0.47, 1)

static func gravity_rope(r: Dictionary) -> void:
	r.air_hook = take("hoist", mix([blow(0.008, 0.15, 1.14, 2460, 66), sweep(0, 0.31, 1.18, 3400, 390, 0.09),
		{t = [[0.04, 0.414, 0.68, 258, 57, 0.006, 6]]}, {v = [[0.029, 0.47, 0.76, 178, 278, 0.49, 0.51, 0.22]]},
		ticks(0.019, 0.146, 0.72, 2010, 7, 1)]), 0.61)
	r.air_kick = take("effort", mix([sweep(0, 0.22, 1.28, 547, 3160), blow(0.084, 0.145, 1, 2560, 122),
		{v = [[0.07, 0.27, 0.83, 130, 81, 0.7, 0.39, 0.14]]}, ticks(0.134, 0.129, 0.45, 1180, 4)]), 0.44, 1)
	r.cord_snap = take("snap", mix([blow(0, 0.068, 1.35, 5732, 184), ring(0.008, 0.18, 0.8, 1611),
		{t = [[0.007, 0.24, 0.58, 765, 57, 0.006, 8]]}, sweep(0.025, 0.48, 1.1, 3320, 290, 0.09),
		ticks(0.03, 0.396, 0.7, 2510, 16, 1)]), 0.73)
	r.cord_slack = take("hiss", mix([sweep(0, 0.388, 1.04, 1910, 182, 0.1), ring(0, 0.225, 0.69, 416),
		ticks(0.02, 0.195, 0.41, 1580, 7, 1), blow(0, 0.133, 0.8, 768, 89)]), 0.52)
	r.air_bolt = take("hurl", mix([blow(0, 0.218, 1.28, 3930, 59), sweep(0, 0.362, 1.4, 419, 5240, 0.31),
		sweep(0.084, 0.459, 1.3, 3490, 270, 0.15), {t = [[0.013, 0.217, 0.72, 197, 46, 0.042, 6]]}]), 0.6)
	r.flung_cry = take("scream", mix([{v = [[0.006, 0.32, 0.69, 111, 263, 0.68, 0.39, 0.83]]},
		{v = [[0.105, 0.568, 1.17, 255, 147, 0.93, 0.44, 0.23]]}, sweep(0.18, 0.48, 0.57, 3200, 348)]), 0.63, 1)
	r.lift_field = {rate = 16000, loud = 0.85, drive = 1.94, sustain = true,
		t = [[0, 2.21, 0.58, 78, 84, 0.12, 0.16], [0, 2.21, 0.36, 158, 166, 0.25, 0.16],
			[0, 2.21, 0.47, 242, 238, 0.18, 0.25], [0.08, 2.1, 0.139, 482, 499, 0.31, 0.12]],
		n = [[0, 2.21, 0.6, 561, 376, 122, 0.1, 0.17], [0, 2.21, 0.24, 1710, 3480, 385, 0.14, 0.21]]}

static func fired_player(r: Dictionary) -> void:
	r.sole_blast = take("pressure", mix([blow(0, 0.25, 1.5, 1850, 53), ring(0.024, 0.17, 0.68, 261),
		blow(0.048, 0.156, 1.04, 3820, 98), ticks(0.05, 0.16, 0.68, 1302, 8, 1)]), 0.56)
	r.updraft = take("wind", mix([sweep(0.04, 0.53, 1.2, 3760, 261, 0.22), sweep(0.06, 0.59, 1.07, 426, 2730, 0.41),
		{v = [[0.06, 0.36, 0.45, 216, 94, 0.32, 0.64, 0.14]]}]), 0.38)
	r.slab_knee = take("topple", mix([blow(0, 0.252, 1.55, 2210, 50), blow(0.011, 0.125, 1.08, 5330, 133),
		ring(0.018, 0.38, 0.67, 247), ticks(0.073, 0.48, 0.94, 1524, 19, 1), sweep(0.021, 0.44, 0.89, 3910, 218, 0.09)]), 0.6)
	r.gear_fall = take("clack", mix([blow(0.051, 0.178, 1.07, 2660, 103), ticks(0.066, 0.22, 0.91, 2320, 8, 1),
		ring(0.102, 0.19, 0.68, 897), blow(0.162, 0.094, 0.59, 3830, 143)]), 0.58, 1)
	r.brace_fist = take("palm", mix([blow(0, 0.137, 1.38, 2970, 93), ring(0.008, 0.098, 0.4, 461),
		sweep(0.01, 0.28, 0.84, 4180, 531, 0.12)]), 0.76)
	r.knees_up = take("effort", mix([sweep(0, 0.54, 0.97, 451, 3040, 0.21),
		{v = [[0.037, 0.46, 0.96, 86, 157, 0.68, 0.47, 0.31]]}, ticks(0.16, 0.19, 0.58, 1740, 6)]), 0.65)
	r.back_sack = take("backfall", mix([blow(0, 0.21, 1.45, 2110, 48), blow(0.014, 0.17, 1.27, 1610, 75),
		blow(0.035, 0.122, 1.08, 2810, 116), sweep(0.002, 0.19, 0.86, 3710, 393, 0.17),
		ticks(0.018, 0.28, 0.62, 1500, 8, 1)]), 0.79)
	r.crown_stop = take("spall", mix([blow(0, 0.21, 1.22, 3480, 84), ring(0.015, 0.28, 0.56, 699),
		ring(0.007, 0.31, 0.69, 253), ticks(0.03, 0.33, 0.9, 2030, 8, 1)]), 0.58)
	r.back_stone = take("wall_crash", mix([blow(0, 0.29, 1.53, 4210, 51), blow(0.029, 0.21, 1.12, 1770, 77),
		ticks(0.03, 0.419, 0.74, 1870, 20, 1), sweep(0.037, 0.4, 0.93, 2540, 232, 0.07)]), 0.71)
	r.heel_row = take("thud", mix([blow(0, 0.123, 1.37, 2020, 64), blow(0.016, 0.083, 0.68, 3120, 191)]), 0.6)
	r.heel_burst = take("chunk", mix([blow(0, 0.103, 1.44, 5740, 82), ticks(0.004, 0.05, 0.97, 2760, 5, 1),
		blow(0.034, 0.171, 1.33, 1520, 115), sweep(0.032, 0.215, 1.03, 3210, 510, 0.16),
		{v = [[0.043, 0.14, 0.76, 117, 67, 0.84, 0.53, 0.21]]}]), 0.88)
	r.blade_flight = take("swing", mix([sweep(0, 0.56, 0.93, 6440, 920, 0.25), ring(0.008, 0.51, 0.88, 2350),
		ring(0.079, 0.47, 0.73, 1784), {t = [[0, 0.47, 0.88, 2630, 941, 0.145, 2.9]]}]), 0.28)
	r.blade_tick = take("chunk", mix([blow(0, 0.063, 1.25, 5130, 129), ticks(0, 0.049, 0.87, 2430, 4),
		sweep(0.014, 0.079, 0.98, 3760, 807, 0.15)]), 0.45)
	r.rib_stop = take("shoulder", mix([blow(0, 0.31, 1.5, 1890, 47), blow(0.011, 0.124, 1.2, 4610, 97),
		{v = [[0.029, 0.69, 1.31, 127, 44, 0.93, 0.44, 0.12]]}, sweep(0.044, 0.44, 1.1, 2720, 316, 0.13)]), 0.71)
	r.heavy_knee = take("kneel", mix([blow(0, 0.24, 1.47, 2660, 45), blow(0.016, 0.14, 1.1, 4310, 94),
		ring(0.029, 0.28, 0.51, 192), ticks(0.05, 0.29, 0.87, 1120, 9, 1)]), 0.78)

static func returning_hands(r: Dictionary) -> void:
	r.wall_load = take("knuckle", mix([blow(0, 0.143, 1.3, 3720, 128), blow(0.086, 0.264, 1.32, 1230, 56),
		sweep(0.027, 0.37, 1.06, 4720, 871, 0.11), ticks(0.14, 0.19, 0.59, 2110, 7, 1)]), 0.72)
	r.still_alive = take("groan", mix([{v = [[0.167, 0.52, 0.97, 152, 71, 0.68, 0.56, 0.21]]},
		{v = [[0.521, 0.548, 0.83, 82, 168, 0.71, 0.28, 0.76]]}, sweep(0.21, 0.49, 0.51, 441, 2231)]), 0.7)
	r.wall_fingers = take("grind", mix([ticks(0, 0.131, 0.9, 2180, 4, 0.94),
		sweep(0.056, 0.32, 1.07, 3860, 1350, 0.08), blow(0.183, 0.192, 1.1, 1620, 105)]), 0.48)
	r.sill_dust = take("spall", mix([ticks(0.012, 0.121, 0.89, 1760, 5), sweep(0.044, 0.348, 1.25, 4220, 973, 0.21),
		blow(0.213, 0.27, 1.05, 2210, 97), ticks(0.28, 0.39, 0.41, 3350, 15, 1)]), 0.81)
	r.wall_chain = take("collision", mix([blow(0, 0.159, 1.46, 2610, 69), blow(0.047, 0.126, 0.91, 4130, 108),
		{v = [[0, 0.24, 0.85, 127, 68, 0.51, 0.8, 0.13]]}, sweep(0.021, 0.3, 0.7, 1760, 482)]), 0.65)
	r.street_end = take("backfall", mix([blow(0, 0.193, 1.2, 1630, 59), blow(0.036, 0.087, 1, 2710, 110),
		ring(0.105, 0.21, 0.51, 337)]), 0.65)
	r.wall_cry = take("scream", mix([{v = [[0, 0.18, 0.91, 128, 291, 0.64, 0.41, 0.93]]},
		{v = [[0.082, 1.31, 1.03, 269, 82, 0.91, 0.55, 0.18]]}, sweep(0.14, 1.19, 0.87, 3940, 641, 0.24)]), 0.65)
	r.look_over = take("shoulder", mix([sweep(0, 0.216, 1.14, 2730, 489, 0.18), blow(0.061, 0.163, 1.21, 2170, 86),
		ticks(0.066, 0.144, 0.57, 1770, 5, 1), sweep(0.12, 1.05, 1.15, 540, 2140, 0.3)]), 0.53)
	r.glass_elbow = take("ram", mix([blow(0, 0.17, 1.4, 1870, 66), ring(0.006, 0.11, 0.71, 644),
		blow(0.018, 0.068, 1.2, 5120, 179)]), 0.56)
	r.hands_over = take("pound", mix([blow(0, 0.195, 1.51, 4520, 76), blow(0.031, 0.226, 1.28, 3670, 91),
		blow(0.072, 0.331, 1.2, 1560, 45), ticks(0.011, 0.169, 1.09, 1300, 17, 1),
		sweep(0.021, 0.59, 1.23, 3310, 361, 0.09)]), 0.89)
	r.face_over = take("shriek", mix([{v = [[0, 0.17, 1.23, 95, 263, 0.7, 0.71, 0.23]]},
		{v = [[0.098, 0.52, 1.3, 251, 102, 0.96, 0.33, 0.76]]}, blow(0.057, 0.235, 1.47, 2970, 57)]), 0.74)
	r.crow_stone = take("shuffle", mix([sweep(0, 0.17, 0.96, 4300, 920), ticks(0, 0.071, 0.72, 3200, 4),
		blow(0.059, 0.135, 1.02, 1940, 184), ticks(0.114, 0.086, 0.84, 2150, 3)]), 0.42)
	r.grave_lip = take("chunk", mix([blow(0, 0.315, 1.36, 2930, 56), blow(0.041, 0.154, 1.29, 4260, 93),
		ticks(0.037, 0.29, 0.81, 1180, 12, 1), sweep(0.04, 0.57, 1.25, 2360, 284, 0.11),
		{v = [[0.04, 0.39, 0.68, 86, 49, 0.73, 0.81, 0.05]]}]), 0.74)
	r.hearse_roof = take("wreck", mix([blow(0, 0.311, 1.53, 2640, 49), ring(0, 0.53, 0.84, 286),
		ring(0.017, 0.39, 0.68, 739), blow(0.083, 0.22, 1.11, 4120, 85), ticks(0.123, 0.61, 0.86, 3870, 21, 1)]), 0.75)
	r.horn_dies = take("gears", mix([{t = [[0.153, 0.746, 0.7, 389, 277, 0.017, 3]]},
		{t = [[0.153, 0.717, 0.58, 488, 322, 0.024, 3.9]]}, {t = [[0.154, 0.633, 0.32, 778, 557, 0.021, 4]]},
		sweep(0.158, 0.68, 0.45, 1710, 432)]), 0.18)

static func loose_limbs(r: Dictionary) -> void:
	r.flail = take("swing", mix([sweep(0, 0.148, 1.12, 434, 3710, 0.61), sweep(0.078, 0.123, 1.27, 4110, 416, 0.21),
		blow(0.102, 0.104, 0.81, 1930, 88), {v = [[0.072, 0.12, 0.47, 85, 151, 0.52, 0.71, 0.22]]}]), 0.49)
	r.teeth_air = take("swing", mix([sweep(0, 0.195, 1.2, 513, 3220, 0.59), ticks(0.012, 0.082, 0.61, 2600, 3),
		blow(0.068, 0.112, 0.83, 3320, 79), ticks(0.106, 0.066, 0.78, 1470, 3)]), 0.44, 1)
	r.arm_flop = take("shoulder", mix([blow(0, 0.126, 1.15, 3350, 71), blow(0.046, 0.155, 1.42, 5300, 114),
		sweep(0.048, 0.135, 1.16, 3930, 471, 0.17), {v = [[0.053, 0.134, 0.76, 103, 52, 0.93, 0.38, 0.12]]}]), 0.54)
	r.jaw_club = take("skull", mix([blow(0, 0.16, 1.26, 2720, 76), ticks(0.011, 0.067, 0.77, 2240, 4, 1),
		blow(0.047, 0.089, 1.35, 6830, 193), ring(0.05, 0.096, 0.57, 1046), sweep(0.057, 0.153, 1.12, 3710, 710, 0.14)]), 0.61)
	r.club_peel = take("rip", mix([sweep(0.079, 0.19, 1.12, 1146, 4306, 0.26), ticks(0.074, 0.14, 0.63, 1140, 9, 1),
		{v = [[0.094, 0.164, 0.81, 165, 68, 0.71, 0.41, 0.09]]}]), 0.63)
	r.club_stone = take("spall", mix([blow(0, 0.152, 1.36, 4750, 98), ring(0.009, 0.132, 0.79, 387),
		ticks(0.019, 0.22, 0.93, 1880, 11, 1)]), 0.72)
	r.club_bone = take("crack", mix([blow(0, 0.084, 1.5, 4790, 193), ring(0, 0.081, 0.92, 748),
		ring(0.005, 0.058, 0.61, 1490)]), 0.43)
	r.club_split = take("snap", mix([blow(0.056, 0.095, 1.5, 7230, 257), ring(0.061, 0.089, 0.89, 1271),
		blow(0.086, 0.074, 1.25, 3890, 161), ticks(0.109, 0.24, 0.88, 2610, 9, 1)]), 0.39)
	r.loose_club = take("chunk", mix([sweep(0, 0.194, 0.97, 1920, 496, 0.14), blow(0.205, 0.146, 1.32, 1360, 72),
		blow(0.264, 0.127, 1.12, 2730, 103)]), 0.43)
	r.tip_cry = take("scream", mix([blow(0.016, 0.117, 0.91, 2130, 108),
		{v = [[0, 0.21, 0.9, 123, 306, 0.65, 0.34, 0.78]]}, {v = [[0.172, 1.39, 1.12, 267, 78, 0.92, 0.32, 0.24]]},
		sweep(0.184, 1.04, 0.68, 2850, 319)]), 0.66, 1)

static func tower_friend(r: Dictionary) -> void:
	r.code_opens = take("grind", mix([blow(0, 0.16, 1.2, 1860, 65), ticks(0.04, 0.4, 0.72, 1290, 24, 1),
		sweep(0.016, 0.47, 1.13, 411, 1960), ring(0.02, 0.31, 0.51, 314)]), 0.64)
	r.code_stop = take("knuckle", mix([blow(0, 0.26, 1.27, 1890, 69), blow(0.047, 0.16, 0.81, 3630, 100),
		ticks(0.041, 0.27, 0.57, 1710, 8, 1)]), 0.61)
	r.code_chip = mix([ring(0, 0.065, 0.97, 2180), ring(0.002, 0.048, 0.71, 3700), ticks(0, 0.027, 0.74, 3420, 3),
		sweep(0.006, 0.05, 0.58, 5350, 1270, 0.11)]).merged({rate = 22050, loud = 0.79, drive = 1.38})
	r.earth_rattle = take("dig", mix([blow(0, 0.21, 1.33, 1570, 78), ticks(0.071, 0.54, 0.7, 1460, 24, 1),
		sweep(0.043, 0.42, 1.05, 3270, 610, 0.37), blow(0.351, 0.11, 0.81, 2300, 133)]), 0.67)
	r.tower_wakes = take("pressure", mix([blow(0, 0.37, 1.49, 2440, 49), blow(0.106, 0.41, 1.15, 1420, 61),
		ticks(0.098, 0.47, 0.58, 1830, 19, 1)]), 0.61)
	r.tower_chest = take("strain", mix([{v = [[0.086, 0.95, 1.12, 49, 95, 0.82, 0.27, 0.29]]},
		{v = [[0.191, 1.43, 0.8, 116, 47, 0.71, 0.61, 0.18]]}, ring(0.17, 1.25, 0.41, 297),
		sweep(0.12, 1.24, 0.94, 391, 2080)]), 0.64)
	r.tower_leaves = take("wind", mix([{v = [[0, 0.77, 1.05, 93, 42, 0.68, 0.35, 0.18]]},
		sweep(0.04, 1.35, 0.97, 3310, 140, 0.22), blow(0.434, 0.33, 1.13, 980, 53),
		ticks(0.59, 0.41, 0.46, 1700, 8, 1)]), 0.52)
	r.tower_laugh = take("strain", {v = [[0, 0.099, 0.84, 167, 129, 0.94, 0.86, 1.08],
		[0.021, 0.144, 1.22, 147, 99, 0.48, 1.06, 0.9], [0.037, 0.172, 0.74, 76, 56, 0.52, 0.84, 0.91]],
		n = [[0, 0.082, 1.07, 2710, 890, 489, 0.012, 18]], m = [[0.034, 0.31, 0.33, 482, 14]], broken = false}, 0.32)
	r.tower_laugh.body.echo = [[0.066, 0.29], [0.327, 0.19]]
	r.tower_air = take("wind", mix([sweep(0, 2.14, 1.07, 264, 1630, 0.68), sweep(1.97, 2.35, 1.2, 1460, 254, 0.21),
		{v = [[2.07, 1.68, 0.49, 76, 44, 0.63, 0.28, 0.17]]}, ring(2.17, 1.09, 0.23, 187)]), 0.36)
	r.strings_in = take("stitch", mix([sweep(0, 0.28, 1.04, 430, 5310, 0.52), ticks(0, 0.17, 0.67, 1690, 4, 1),
		ring(0.131, 0.48, 0.86, 817), {t = [[0.083, 0.33, 0.68, 289, 682, 0.12, 6]]}]), 0.76)
	r.strings_out = take("sever_rite", mix([ticks(0, 0.095, 0.96, 2760, 5), blow(0.013, 0.116, 1.13, 5890, 137),
		ring(0.036, 0.25, 0.59, 1320), sweep(0.067, 0.34, 0.94, 3480, 516)]), 0.5)
	r.false_heel = take("step", mix([blow(0, 0.184, 1.29, 1480, 72), sweep(0.072, 0.28, 1.06, 3090, 426),
		ticks(0.014, 0.148, 0.58, 1630, 6, 1)]), 0.66)
	r.false_toe = take("shuffle", mix([sweep(0, 0.22, 1.04, 812, 3160, 0.46), blow(0.092, 0.184, 1.26, 2710, 103),
		blow(0.151, 0.146, 0.92, 1350, 67)]), 0.56)
	r.hollow_knock = take("hammer", mix([blow(0, 0.168, 1.23, 2650, 122), ring(0.009, 0.3, 0.86, 461),
		blow(0.038, 0.18, 1.18, 1090, 84)]), 0.59)
	r.ceiling_walk = take("stomp", mix([blow(0, 0.19, 1.21, 1740, 63), ring(0.006, 0.24, 0.64, 264),
		blow(0.094, 0.12, 0.82, 2520, 111), ticks(0.112, 0.224, 0.61, 2190, 7, 1)]), 0.61)
	r.trap_set = take("slam", mix([blow(0, 0.35, 1.4, 1620, 55), ring(0.034, 0.21, 0.76, 379),
		ticks(0.081, 0.42, 0.89, 2020, 15, 1), blow(0.128, 0.145, 0.74, 3940, 136)]), 0.68)

static func stray_parts(r: Dictionary) -> void:
	r.nerve_jolt = take("snap", mix([blow(0, 0.07, 1.07, 2580, 159), ticks(0.045, 0.115, 0.7, 1760, 5),
		{v = [[0.038, 0.227, 0.67, 154, 213, 0.68, 0.4, 0.1]]}]), 0.52)
	r.limb_pull = take("rip", mix([sweep(0, 0.253, 1.23, 2760, 414, 0.12), blow(0.049, 0.116, 1, 2080, 102),
		ticks(0.117, 0.11, 0.54, 2210, 4)]), 0.47)
	r.fingernails = take("knuckle", mix([ticks(0, 0.074, 1, 2350, 4, 1), blow(0.033, 0.074, 1.06, 3120, 129),
		sweep(0.048, 0.151, 0.91, 4340, 638, 0.13)]), 0.46)
	r.stub_flip = take("plop", mix([blow(0, 0.11, 1.1, 1930, 144), blow(0.06, 0.06, 0.82, 2610, 198),
		{v = [[0, 0.117, 0.62, 151, 86, 0.66, 0.17, 0.8]]}]), 0.43)
	r.shin_slip = take("shuffle", mix([sweep(0, 0.124, 1.07, 481, 3870, 0.36), ticks(0, 0.093, 0.56, 1600, 4)]), 0.53)
	r.shin_flop = take("knee", mix([blow(0, 0.126, 1.32, 3120, 73), sweep(0.012, 0.132, 0.8, 2340, 762, 0.13)]), 0.63)
	r.floor_teeth = take("skull", mix([blow(0, 0.074, 1.09, 4120, 187), ticks(0.009, 0.073, 0.72, 2270, 5, 1),
		ring(0.04, 0.111, 0.61, 763), sweep(0.073, 0.24, 0.79, 2760, 374)]), 0.56)
	r.rib_drag = take("grind", mix([blow(0, 0.142, 1.12, 2100, 78), sweep(0.032, 0.298, 0.99, 2530, 289, 0.11),
		{v = [[0.02, 0.21, 0.6, 115, 51, 0.7, 0.55, 0.14]]}]), 0.53)
	r.limb_door = take("hammer", mix([ticks(0, 0.127, 0.9, 1880, 6), blow(0.04, 0.18, 1.02, 2330, 142),
		ring(0.053, 0.11, 0.52, 452)]), 0.6)
	r.dives_in = take("squirm", mix([sweep(0, 0.32, 1.08, 3650, 245, 0.13), blow(0.035, 0.146, 1.06, 2130, 83),
		ticks(0.067, 0.19, 0.64, 1730, 8, 1)]), 0.48)
	r.heel_lift = take("step", mix([sweep(0, 0.167, 1.12, 862, 4760, 0.55), ticks(0.017, 0.071, 0.62, 1800, 4)]), 0.47)
	r.heel_pulp = take("chunk", mix([blow(0, 0.18, 1.38, 2230, 64), ticks(0.021, 0.102, 0.86, 1890, 9, 1),
		{v = [[0.012, 0.214, 0.91, 132, 58, 0.89, 0.7, 0.2]]}, sweep(0.03, 0.193, 1.1, 3350, 504, 0.1)]), 0.73)
	r.heel_flick = take("thud", mix([blow(0, 0.118, 1.41, 3160, 93), sweep(0.01, 0.19, 1.19, 3980, 412, 0.26)]), 0.57)
	r.buried_crush = take("crack", mix([blow(0.035, 0.218, 1.3, 1660, 55), ring(0.043, 0.139, 0.6, 233),
		ticks(0.045, 0.137, 0.77, 1230, 11, 1), {v = [[0.069, 0.28, 0.71, 117, 49, 0.78, 0.28, 0.11]]}]), 0.54)
	r.soil_caves = take("topple", mix([blow(0.093, 0.31, 1.21, 2720, 57), ticks(0.113, 0.69, 0.77, 1150, 32, 1),
		sweep(0.17, 0.71, 1.18, 3280, 253, 0.1), blow(0.34, 0.319, 1.1, 1700, 47)]), 0.71)
	r.gift_arm = take("dig", mix([sweep(0, 0.63, 1.07, 322, 2610, 0.53), blow(0.251, 0.223, 0.97, 2960, 98),
		ticks(0.295, 0.44, 0.73, 1720, 16, 1)]), 0.71)
	r.gift_taken = take("palm", mix([blow(0, 0.146, 1.05, 2960, 116), sweep(0.028, 0.27, 1.17, 3160, 483),
		ticks(0.053, 0.113, 0.58, 2110, 5)]), 0.46)

static func heap_feet(r: Dictionary) -> void:
	r.sole_roll = take("step", mix([sweep(0, 0.103, 1.15, 1540, 290, 0.08),
		blow(0.009, 0.097, 0.92, 1060, 65), blow(0.046, 0.058, 0.54, 1780, 91)]), 0.4)
	r.palm_roll = take("palm", mix([sweep(0, 0.079, 1.2, 2420, 530, 0.1),
		blow(0.006, 0.074, 0.79, 1740, 89), ticks(0.019, 0.041, 0.3, 1630, 3)]), 0.37)
	r.heap_chorus = take("groan", mix([{v = [[0, 1.04, 1, 95, 63, 0.82, 0.34, 0.12]]},
		{v = [[0.18, 0.61, 0.7, 121, 158, 0.71, 0.29, 0.29]]}, {v = [[0.42, 0.83, 0.82, 169, 92, 0.74, 0.13, 0.73]]},
		sweep(0.54, 0.59, 0.55, 2430, 504)]), 0.45)
	r.heap_groan = take("groan", mix([{v = [[0, 0.74, 1.24, 113, 61, 0.76, 0.47, 0.38]]},
		sweep(0.49, 0.51, 0.73, 2200, 770)]), 0.63, 1)
	r.heap_air = take("hiss", mix([sweep(0, 0.65, 1.24, 412, 2550, 0.58), sweep(0.44, 0.38, 1, 2440, 510),
		ticks(0.44, 0.21, 0.52, 625, 7)]), 0.21)
	r.heap_warn = take("snarl", mix([{v = [[0, 0.74, 1.1, 62, 193, 0.66, 0.36, 0.93]]},
		{v = [[0.24, 0.5, 0.84, 109, 301, 0.77, 0.21, 0.79]]}, sweep(0, 0.72, 0.76, 683, 2420, 0.74)]), 0.44)
	r.heap_coil = take("strain", mix([sweep(0, 0.73, 1.32, 279, 2610, 0.8), ticks(0.09, 0.5, 0.7, 982, 9),
		ticks(0.51, 0.21, 0.66, 1734, 9)]), 0.37)
	r.heap_rush = take("run", mix([blow(0, 0.232, 1.2, 2800, 57), sweep(0, 0.42, 1.2, 543, 4106, 0.14),
		blow(0.057, 0.18, 0.95, 1540, 86), blow(0.14, 0.16, 0.9, 2630, 116)]), 0.33)
	r.heap_winded = take("pant", mix([{v = [[0, 0.21, 0.94, 113, 63, 0.85, 0.07, 0.4]]},
		sweep(0, 0.27, 1.17, 2230, 313, 0.11), {v = [[0.145, 0.294, 0.79, 82, 131, 0.68, 0.1, 0.37]]},
		sweep(0.13, 0.32, 0.96, 537, 2710, 0.68)]), 0.54)
	r.heap_leaks = take("gurgle", mix([sweep(0, 0.157, 1.1, 3290, 538, 0.09),
		sweep(0.11, 0.27, 1.2, 691, 1733, 0.56), ticks(0.13, 0.16, 0.43, 993, 8)]), 0.52)
	r.heap_wall = take("wall_crash", mix([blow(0, 0.48, 1.31, 2240, 42), blow(0.024, 0.32, 1, 991, 94),
		sweep(0.018, 0.59, 0.76, 1753, 234)]), 0.73)
	r.heap_pile = take("backfall", mix([blow(0.08, 0.24, 1.1, 1280, 72), blow(0.173, 0.221, 0.97, 2140, 95),
		blow(0.281, 0.213, 1.1, 1530, 57), blow(0.439, 0.19, 0.83, 2650, 119), ticks(0.36, 0.28, 0.49, 885, 6)]), 0.39)
	r.heap_trample = take("ram", mix([blow(0, 0.37, 1.24, 2610, 52), blow(0.067, 0.249, 1, 1820, 95),
		blow(0.155, 0.17, 0.8, 3512, 135), {v = [[0.03, 0.26, 0.85, 140, 57, 0.68, 0.19, 0.34]]}]), 0.67)

static func heap_bones(r: Dictionary) -> void:
	r.draw_breath = take("pant", mix([sweep(0, 0.62, 1.26, 494, 3860, 0.82),
		{v = [[0, 0.54, 0.75, 54, 130, 0.88, 0.12, 0.85]]}, {v = [[0.172, 0.46, 0.88, 121, 211, 0.81, 0.54, 0.92]]}]), 0.39)
	r.heap_swipe = take("swing", mix([sweep(0, 0.183, 1.4, 3110, 564, 0.63),
		{v = [[0, 0.159, 0.87, 163, 74, 0.55, 0.21, 0.89]]}]), 0.55)
	r.teeth_clash = take("skull", mix([blow(0, 0.15, 1.2, 3650, 86), ticks(0.006, 0.107, 0.88, 2530, 6),
		blow(0.064, 0.138, 1.12, 2110, 133), blow(0.116, 0.092, 0.69, 2165, 126)]), 0.6)
	r.heap_rakes = take("slice", mix([sweep(0, 0.23, 1.11, 4700, 879, 0.12), blow(0.045, 0.169, 0.93, 2030, 81),
		ticks(0.06, 0.131, 0.62, 1700, 5)]), 0.71)
	r.stone_teeth = take("spall", mix([blow(0.04, 0.184, 1.23, 3020, 102),
		sweep(0.052, 0.291, 0.91, 2490, 742, 0.15), ticks(0.114, 0.21, 0.66, 2580, 7)]), 0.69)
	r.sewn_grip = take("grasp", mix([sweep(0, 0.281, 1.2, 5100, 443, 0.36), blow(0.031, 0.159, 1.11, 2430, 85),
		blow(0.106, 0.172, 1.2, 1520, 71), ticks(0.152, 0.16, 0.69, 2330, 6)]), 0.57)
	r.ear_bite = take("clamp", mix([{v = [[0, 0.38, 1.03, 123, 51, 0.73, 0.8, 0.2]]},
		blow(0.059, 0.147, 1.15, 3010, 109), ticks(0.06, 0.12, 0.92, 2320, 8), sweep(0.077, 0.333, 0.9, 2719, 717)]), 0.63)
	r.skull_butt = take("impact", mix([blow(0, 0.19, 1.21, 3610, 89), blow(0.014, 0.271, 1.08, 1250, 48),
		ticks(0.045, 0.128, 0.65, 1740, 6), {v = [[0.039, 0.255, 0.86, 176, 54, 0.58, 0.9, 0.18]]}]), 0.75)
	r.sewn_loose = take("tear_free", mix([ticks(0, 0.152, 1.09, 2290, 7), sweep(0.021, 0.263, 1.13, 672, 4054, 0.5),
		blow(0.16, 0.199, 1, 2290, 93)]), 0.67)
	r.heap_spring = take("strain", mix([ticks(0, 0.78, 0.66, 1150, 14), sweep(0, 0.77, 1.13, 316, 2744, 0.73),
		ring(0.307, 0.255, 0.23, 631), ring(0.49, 0.293, 0.29, 954)]), 0.56)
	r.heap_flung = take("hurl", mix([blow(0, 0.233, 1.19, 2580, 57), ticks(0, 0.123, 0.75, 2590, 5),
		sweep(0.018, 0.505, 1.03, 2610, 521)]), 0.57)
	r.heap_slam = take("slam", mix([blow(0, 0.35, 1.19, 2160, 59), blow(0.058, 0.313, 1.07, 1320, 75),
		blow(0.157, 0.238, 0.93, 2150, 109), ticks(0.131, 0.258, 0.62, 1710, 7)]), 0.78)
	r.heap_listens = take("snap", mix([blow(0, 0.153, 1.17, 2930, 78), sweep(0.053, 0.317, 1.24, 3730, 479, 0.08),
		{t = [[0.032, 0.72, 0.75, 216, 41, 0.009, 3.3]]}, ticks(0.048, 0.153, 0.57, 1240, 7)]), 0.48)
	r.thread_break = take("stitch", mix([ticks(0, 0.154, 1, 2250, 8), sweep(0, 0.213, 1.16, 4270, 571),
		blow(0.09, 0.125, 0.93, 2530, 106)]), 0.48)
	r.heap_folds = take("topple", mix([blow(0.066, 0.335, 1.19, 1630, 62), blow(0.203, 0.242, 0.92, 1480, 97),
		blow(0.379, 0.285, 0.83, 2330, 79)]), 0.62)
	r.sewn_arm = take("rip", mix([blow(0, 0.192, 1.19, 2420, 93), sweep(0.018, 0.173, 1.02, 1090, 3560, 0.42),
		ticks(0.036, 0.116, 0.91, 2110, 6)]), 0.65)
	r.sewn_head = take("head", mix([blow(0, 0.194, 1.16, 2450, 64), {v = [[0, 0.18, 1, 204, 77, 0.56, 0.91, 0.17]]},
		ticks(0.057, 0.114, 0.73, 2120, 5)]), 0.73)
	r.last_throat = take("gurgle", mix([sweep(0.086, 0.619, 1.06, 3210, 484, 0.14),
		{v = [[0.049, 0.44, 1, 161, 45, 0.7, 0.89, 0.06]]}]), 0.54)
	r.heap_fury = take("snarl", mix([{v = [[0, 0.54, 1.27, 87, 251, 0.62, 0.19, 0.91]]},
		{v = [[0.112, 0.59, 1.04, 168, 75, 0.51, 0.38, 0.84]]}, sweep(0.23, 0.49, 0.85, 640, 3410)]), 0.67)
	r.heap_unwinds = take("die", mix([{v = [[0, 0.719, 1.15, 193, 63, 0.72, 0.88, 0.04]]},
		{v = [[0.077, 1.08, 0.91, 86, 162, 0.6, 0.3, 0.72]]}, {v = [[0.51, 0.762, 0.89, 153, 46, 0.76, 0.79, 0.05]]}]), 0.63)
	r.back_unzips = take("snap", mix([ticks(0, 0.124, 0.94, 2950, 6), sweep(0.016, 0.16, 0.9, 4090, 460),
		blow(0.096, 0.21, 1.13, 1610, 85)]), 0.53)
	r.last_chest = take("chest", mix([blow(0, 0.463, 1.42, 2610, 46), blow(0.068, 0.39, 1, 891, 72),
		ticks(0.097, 0.216, 0.58, 2010, 8), sweep(0.122, 0.795, 0.59, 2510, 396, 0.18)]), 0.72)

static func shell_weight(r: Dictionary) -> void:
	r.shackle_drops = take("hammer", mix([blow(0, 0.128, 1.18, 3620, 117), ring(0, 0.414, 0.61, 680),
		ticks(0.035, 0.18, 0.85, 2640, 7), blow(0.052, 0.145, 0.87, 2610, 86)]), 0.48)
	r.bomb_returns = take("lock", mix([sweep(0, 0.222, 1.03, 315, 1970, 0.7), ticks(0.024, 0.162, 0.74, 2010, 7),
		blow(0.206, 0.196, 1.2, 2450, 78), ring(0.211, 0.401, 0.81, 491)]), 0.52)
	r.casing_hiss = {rate = 16000, drive = 1.1, loud = 0.76, n = [
		[0, 0.57, 1.0, 5700, 4600, 2600, 0.113, 2.8],
		[0.04, 0.43, 0.62, 2800, 3870, 1270, 0.17, 2.9]]}
	r.fuse_flare = take("ignite", mix([sweep(0, 0.52, 1.13, 640, 3910, 0.26), ticks(0.028, 0.48, 0.69, 2850, 17),
		blow(0, 0.146, 0.8, 1620, 106)]), 0.75)
	r.convict_panic = take("scream", mix([{v = [[0, 0.57, 1, 118, 274, 0.59, 0.29, 0.94]]},
		{v = [[0.474, 0.83, 1.07, 253, 84, 0.66, 0.84, 0.4]]}, sweep(0.24, 0.72, 0.69, 1830, 461)]), 0.61)
	r.shell_roll = take("grind", mix([blow(0, 0.112, 0.94, 1280, 98), sweep(0.017, 0.27, 1.14, 2210, 511, 0.24),
		ring(0, 0.308, 0.39, 538), blow(0.167, 0.119, 0.87, 1680, 127), ticks(0.096, 0.202, 0.65, 1440, 6)]), 0.41)
	r.shell_falls = take("slam", mix([blow(0, 0.33, 1.23, 2700, 48), ring(0.003, 0.577, 0.77, 398),
		ring(0.004, 0.341, 0.53, 1060), blow(0.088, 0.185, 0.91, 2190, 77), ticks(0.131, 0.231, 0.53, 1690, 5)]), 0.62)
	r.shell_knock = take("hammer", mix([blow(0, 0.173, 1.21, 2280, 84), ring(0.01, 0.306, 0.69, 525),
		ring(0.005, 0.146, 0.43, 1681), blow(0.057, 0.118, 0.74, 1720, 96)]), 0.51)
	r.shell_boot = take("knee", mix([sweep(0, 0.123, 1.1, 3400, 508, 0.19), blow(0, 0.21, 1.31, 1980, 57),
		blow(0.028, 0.167, 0.91, 1400, 88)]), 0.61)
	r.shell_push = take("palm", mix([blow(0, 0.163, 1.05, 2440, 93), sweep(0.021, 0.31, 1.12, 440, 2680, 0.49),
		ticks(0.119, 0.134, 0.48, 1390, 4)]), 0.69)
	r.shell_lift = take("hoist", mix([blow(0, 0.142, 1.15, 2380, 78), ring(0.032, 0.38, 0.59, 537),
		sweep(0.043, 0.36, 1.12, 479, 3220)]), 0.63)
	r.dirty_blast = take("blast", mix([blow(0, 0.477, 1.38, 3580, 46), blow(0.043, 0.32, 1.25, 1190, 72),
		sweep(0.038, 0.823, 1.1, 3720, 174, 0.14), blow(0.157, 0.49, 0.86, 2440, 64)]), 0.68)
	r.shell_scraps = take("debris", mix([ticks(0.044, 0.246, 1.17, 2390, 11), ring(0.144, 0.357, 0.54, 573),
		ticks(0.251, 0.593, 0.79, 1480, 12), blow(0.511, 0.32, 0.79, 1980, 85)]), 0.63)

static func warhead_flight(r: Dictionary) -> void:
	r.motor_split = take("pressure", mix([blow(0, 0.241, 1.13, 3380, 54), ring(0.006, 0.318, 0.72, 693),
		ticks(0.016, 0.162, 0.78, 2250, 7), sweep(0.024, 0.351, 0.98, 581, 3482, 0.29)]), 0.53)
	r.street_column = take("thunder", mix([blow(0, 0.23, 1.48, 2040, 55), blow(0.017, 0.59, 1.2, 1130, 42),
		blow(0.061, 0.38, 0.95, 2400, 79), sweep(0.018, 1.23, 1.11, 343, 2690, 0.53),
		sweep(0.553, 1.36, 0.95, 2200, 191, 0.28)]), 0.54)
	r.floor_column = take("wall_crash", mix([blow(0, 0.8, 1.32, 437, 34), blow(0.13, 0.72, 0.95, 790, 55),
		sweep(0.016, 1.43, 1.28, 131, 951, 0.47), sweep(0.691, 1.21, 0.91, 920, 162, 0.15)]), 0.34)
	r.floor_kick = take("wreck", mix([blow(0, 0.371, 1.1, 2240, 38), blow(0.016, 0.71, 1.13, 449, 70),
		ticks(0.055, 0.6, 0.68, 1260, 8), sweep(0.15, 0.927, 0.82, 940, 187)]), 0.36)
	r.plume_bass = take("blast", mix([blow(0.124, 0.84, 1.17, 490, 31),
		{t = [[0.047, 1.46, 0.95, 81, 34, 0.14, 1.84]]}, sweep(0.075, 1.9, 0.94, 590, 102, 0.19)]), 0.18)
	# Slightly longer than the flight. The flash removes the motor with the shell.
	r.warhead_motor = {rate = 22050, drive = 2.35, loud = 0.98,
		n = [[0, 0.84, 1.24, 1690, 5130, 270, 0.085, 0.7], [0.013, 0.811, 1.1, 488, 192, 65, 0.12, 0.5],
			[0.115, 0.69, 0.85, 6530, 1910, 1530, 0.23, 0.42]],
		t = [[0, 0.847, 0.63, 241, 68, 0.14, 1.3], [0.059, 0.742, 0.29, 1310, 357, 0.25, 1.1]]}
	r.shell_whistle = {rate = 16000, drive = 1.38, loud = 0.9,
		n = [[0, 1.825, 1.22, 3620, 413, 387, 0.21, 1.08], [0.049, 1.47, 0.81, 6130, 1240, 2010, 0.37, 1.87]],
		t = [[0.062, 1.673, 0.55, 1430, 284, 0.19, 0.89], [0.071, 1.58, 0.24, 1473, 252, 0.39, 1.16]]}

static func soldier_belts(r: Dictionary) -> void:
	r.brass_sway = take("casing", mix([ticks(0, 0.097, 0.9, 1790, 6), ticks(0.107, 0.136, 0.93, 2900, 8),
		ring(0.021, 0.264, 0.47, 1312), blow(0.066, 0.115, 0.76, 1120, 139)]), 0.37)
	r.helmet_out = take("hammer", mix([ring(0, 0.461, 1.1, 971), ring(0.005, 0.307, 0.6, 2130),
		blow(0, 0.13, 1.1, 3720, 156), sweep(0.012, 0.246, 0.71, 4280, 799)]), 0.48)
	r.helmet_stone = take("lock", mix([blow(0, 0.21, 1.25, 2390, 95), ring(0.004, 0.49, 0.98, 583),
		blow(0.139, 0.17, 0.81, 2830, 114), ring(0.154, 0.28, 0.69, 977), ticks(0.284, 0.373, 0.5, 1770, 7)]), 0.42)
	r.brass_pile = take("casing", mix([blow(0, 0.115, 0.82, 2640, 121), ticks(0.004, 0.126, 1.04, 2340, 7),
		ring(0.069, 0.28, 0.68, 1520), ticks(0.154, 0.19, 0.69, 3300, 6)]), 0.61)
	r.belt_scorch = take("ignite", mix([sweep(0, 0.396, 1.17, 480, 5440, 0.18), ticks(0.014, 0.312, 0.86, 3060, 13),
		blow(0, 0.162, 0.82, 1770, 99)]), 0.64)
	# A short report for each flash, a rifle crack downrange and a longer tear for near misses.
	r.round_pops = []
	r.case_bursts = []
	r.belt_crack = []
	r.belt_pass = []
	r.belt_strike = []
	for i in 3:
		r.round_pops.append(take("gun_smg", mix([blow(0, 0.058, 1.42, 6300, 83 + 18 * i),
			sweep(0.002, 0.087, 1.15, 2630, 490, 0.031)]), 1.65, i))
		r.case_bursts.append(take("gun_revolver", mix([blow(0, 0.123, 1.51, 8100, 69 + 8 * i),
			sweep(0.002, 0.145, 1.65, 3500, 270, 0.027), blow(0.009, 0.15, 0.95, 1240, 58)]), 1.85, i))
		var crack := take("gun_rifle", mix([blow(0, 0.041, 1.1, 14200, 172 + 27 * i),
			sweep(0.003, 0.103, 1.25, 6500, 610, 0.015), blow(0.009, 0.101, 0.84, 3170, 96)]), 1.85, i)
		crack.delay = 0.004 + i * 0.005
		r.belt_crack.append(crack)
		r.belt_pass.append(take("gun_rifle", mix([blow(0, 0.019, 1.31, 14700, 324),
			sweep(0.001, 0.148, 1.19, 13700, 740, 0.031),
			{t = [[0.003, 0.111, 0.98, 4350 + i * 675, 550, 0.007, 23],
				[0.004, 0.077, 0.36, 5920 + i * 830, 750, 0.009, 36]]}]), 1.21, i))
		var strike := take("impact", mix([blow(0, 0.067, 1.05, 9600, 192),
			blow(0.007, 0.07, 0.93, 3110, 156), ticks(0.003, 0.095, 0.79, 2680 + i * 530, 6)]), 1.38, i)
		strike.delay = 0.015 + i * 0.006
		r.belt_strike.append(strike)
	r.belt_haul = take("hoist", mix([sweep(0, 0.43, 1.2, 781, 4090, 0.66), ticks(0.044, 0.28, 0.87, 1730, 12),
		blow(0.331, 0.21, 1.1, 2080, 81)]), 0.53)
	r.short_belt = take("mag_in", mix([ticks(0, 0.13, 0.77, 2430, 6), blow(0.142, 0.177, 1.16, 3690, 126),
		ring(0.152, 0.303, 0.57, 1760)]), 0.67)
	r.brass_feeds = take("casing", mix([ticks(0, 0.103, 0.97, 2713, 5), blow(0.024, 0.093, 1.17, 1690, 122),
		ticks(0.066, 0.083, 0.56, 3680, 4)]), 0.46)

static func body_shower(r: Dictionary) -> void:
	r.rain_body = take("backfall", mix([blow(0, 0.339, 1.21, 1810, 51), blow(0.038, 0.185, 0.92, 2150, 123),
		ticks(0.066, 0.117, 0.53, 1240, 4), sweep(0.138, 0.265, 0.61, 2600, 517, 0.16)]), 0.49)

static func torn_body(r: Dictionary) -> void:
	r.half_drop = take("backfall", mix([blow(0, 0.279, 1.19, 1380, 52), sweep(0.013, 0.176, 0.97, 3190, 570, 0.15),
		blow(0.061, 0.174, 0.78, 2150, 92), ticks(0.096, 0.151, 0.55, 1830, 5)]), 0.53)
	r.half_chest = take("shoulder", mix([blow(0, 0.257, 1.26, 2130, 83), blow(0.029, 0.183, 1.05, 1650, 56),
		sweep(0.052, 0.293, 0.94, 3190, 517, 0.14), ticks(0.071, 0.165, 0.62, 2490, 6)]), 0.61)

static func organs(r: Dictionary) -> void:
	# A single round can reach ribs, both lungs and the heart.
	r.rib_snap = []
	r.heart_spray = []
	r.open_pulse = []
	for i in 3:
		var gap := 0.009 + 0.006 * i
		r.rib_snap.append(take("join_bone", mix([ticks(0, 0.012, 1.35, 1710 + 180 * i, 3),
			blow(gap, 0.032, 0.56, 5160, 368), ticks(gap, 0.021, 1.04, 1120, 3, 1.0)]), 0.63, i))
		r.heart_spray.append(take("squelch", mix([slurp(0, 0.041 + gap, 1.27, 236 + i * 41),
			sweep(gap, 0.08, 0.87, 6730, 1130, 0.08)]), 0.58, i))
		r.open_pulse.append(take("gurgle", mix([{t = [[0, 0.136, 1.37, 133, 58, 0.013, 25],
			[0.109 + gap, 0.096, 0.74, 166, 81, 0.007, 31]]}, sweep(0, 0.123, 0.74, 527, 225, 0.16),
			slurp(0.024, 0.066, 0.64, 216 + i * 31), sweep(0.115, 0.09, 0.47, 850, 215)]), 0.22, i))
	r.emptied_lung = take("gurgle", mix([sweep(0, 1.9, 0.43, 4560, 580, 0.046),
		sweep(0.042, 0.53, 0.88, 2220, 670), slurp(0.16, 0.19, 0.83, 184),
		sweep(0.54, 0.59, 0.55, 2640, 420), slurp(0.63, 0.13, 0.46, 174),
		sweep(1.04, 0.71, 0.32, 1440, 320), slurp(1.19, 0.21, 0.26, 155)]), 0.31)
	r.uncoil = take("squirm", mix([sweep(0, 0.31, 1.16, 863, 5360, 0.69), slurp(0, 0.22, 0.87, 314),
		blow(0.21, 0.14, 1.23, 1710, 86), slurp(0.198, 0.122, 1.05, 234),
		blow(0.355, 0.17, 0.86, 3070, 74), slurp(0.378, 0.16, 0.77, 316)]), 0.71)

static func spreading_fire(r: Dictionary) -> void:
	# Random pockets of hot gas, then much shorter sparks. Overlap the ends in Sfx.make.
	var fire := {n = [[0, 10.7, 0.59, 310, 240, 44, 0.02, 0], [0, 10.7, 0.21, 3150, 3790, 810, 0.04, 0]]}
	for i in 39:
		var span := randf_range(0.24, 1.34)
		fire.n.append([randf_range(0, 10.6 - span), span, randf_range(0.28, 0.8),
			randf_range(430, 1480), 155, 77, span * 0.28, 2.3 / span])
	for i in 210:
		var span := randf_range(0.006, 0.048)
		fire.n.append([randf_range(0, 10.62), span, randf_range(0.39, 1.94),
			randf_range(3100, 8100), 780, randf_range(450, 1490), 0.00012, 5.8 / span])
	r.floor_fire = fire.merged({rate = 16000, loud = 0.91, drive = 1.81, sustain = true})
	r.wood_flare = take("flame", mix([sweep(0, 0.52, 1.17, 4310, 470, 0.14),
		blow(0.026, 0.22, 0.76, 730, 86), ticks(0.11, 0.41, 0.4, 2650, 7, 1)]), 0.45)
	r.wet_ash = take("steam", mix([sweep(0, 1.63, 1.25, 7740, 810, 0.094),
		sweep(0.31, 1.12, 0.61, 1210, 6710), ticks(0.018, 0.35, 0.42, 2850, 11, 1)]), 0.47)
	r.charred_wood = take("splinter", mix([ticks(0, 0.18, 0.83, 1230, 7, 1), sweep(0, 0.31, 0.92, 2340, 210),
		blow(0.14, 0.32, 1.3, 1310, 71), ticks(0.23, 0.39, 0.57, 2480, 12, 1)]), 0.74)
	r.torch_sparks = take("embers", mix([ticks(0, 0.056, 0.86, 1840, 4),
		sweep(0.02, 0.35, 1, 5760, 690), ticks(0.17, 0.26, 0.54, 2440, 6, 1)]), 0.46)
	# Clothes make little separate pops inside the roar.
	r.crackle = []
	for i in 5:
		var start := randf_range(0.012, 0.21)
		r.crackle.append(mix([ticks(start, 0.084, 0.65, randf_range(1320, 3310), 2 + i, 1),
			sweep(start, 0.15, 0.92, 5200, 740, 0.07)]).merged({rate = 16000, loud = 0.77, drive = 1.3}))

static func four_tons(r: Dictionary) -> void:
	r.ankle_steel = take("strain", mix([blow(0, 0.25, 1.15, 1930, 75), ring(0.021, 0.8, 0.73, 169), steel(0.089, 0.51, 381),
		{t = [[0.03, 0.65, 0.55, 394, 163, 0.08, 2.8], [0.11, 0.4, 0.43, 538, 254, 0.06, 3.6]]}]), 0.54)
	r.pin_shear = take("grind", mix([steel(0, 0.7, 1138), sweep(0, 0.23, 1.35, 518, 3952), ring(0.02, 0.34, 0.51, 759),
		blow(0.088, 0.24, 1.28, 2650, 79)]), 0.38)
	r.slit_wind = {rate = 16000, loud = 0.93, drive = 1.75, sustain = true,
		n = [[0, 2.6, 1.4, 395, 259, 94, 0.07, 0.04], [0, 2.6, 0.68, 1570, 2720, 282, 0.14, 0.27],
			[0.3, 1.26, 0.45, 3460, 1670, 503, 0.31, 0.77], [1.5, 0.94, 0.63, 726, 3708, 402, 0.29, 0.8]],
		t = [[0, 2.6, 0.24, 542, 615, 0.31, 0.16], [0.05, 2.45, 0.21, 563, 591, 0.25, 0.23]]}
	r.cab_warning = mix([steel(0, 0.63, 2393), blow(0, 0.097, 0.74, 1220, 116),
		{t = [[0, 0.103, 0.74, 912, 673, 0.006, 13], [0.004, 0.105, 0.34, 1380, 940, 0.003, 17]]}]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.door_boot = take("slam", mix([blow(0, 0.28, 1.6, 3540, 72), ring(0.005, 0.38, 1.16, 227), steel(0.03, 0.81, 861),
		steel(0.067, 0.86, 636), ticks(0.082, 0.113, 0.65, 1385, 6)]), 0.28)
	r.door_bolts = take("hatch", mix([steel(0, 1.43, 744), blow(0, 0.27, 1.25, 4510, 63), steel(0.018, 0.94, 1257),
		sweep(0, 0.58, 0.95, 5750, 396, 0.075), ring(0.03, 0.55, 0.91, 422)]), 0.34)
	r.asphalt = take("collision", mix([steel(0, 1.5, 335), blow(0.004, 0.18, 1.9, 2700, 92), ring(0.004, 0.41, 1.25, 413),
		steel(0.058, 1.2, 601), blow(0.082, 0.41, 2.6, 5350, 45), ring(0.083, 0.4, 1.22, 136)]), 0.41)
	r.empty_hull = take("wall_crash", mix([blow(0, 0.81, 2.4, 3120, 53), ring(0.02, 1.23, 1.3, 232), blow(0.073, 0.82, 1.4, 1422, 49),
		ticks(0.12, 0.68, 0.82, 2673, 15), sweep(0.14, 1.1, 1.1, 592, 173, 0.08)]), 0.53)
	r.bent_hull = take("strain", mix([ring(0, 1.28, 1.2, 264), ring(0.018, 0.57, 0.46, 702), ticks(0, 0.37, 0.77, 791, 5),
		{t = [[0, 0.9, 0.61, 223, 151, 0.18, 2.3]]}]), 0.32)
	r.cab_grit = mix([ticks(0, 0.38, 0.86, 4867, 13), ticks(0.062, 0.45, 0.53, 2356, 7), sweep(0, 0.44, 0.28, 3820, 1340)]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.loose_bolt = mix([steel(0, 1.1, 1473), steel(0.114, 0.67, 1369), steel(0.171, 0.41, 1298),
		steel(0.207, 0.21, 1241), ring(0, 0.44, 0.56, 607)]).merged({rate = 22050, drive = 1.8, loud = 0.93})

static func zipline(r: Dictionary) -> void:
	r.zip_ready = mix([steel(0, 1.8, 2241), blow(0, 0.071, 0.76, 5700, 271), ring(0.001, 0.157, 0.65, 3245)]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.zip_miss = take("clack", mix([blow(0, 0.105, 1.44, 1430, 114), blow(0.044, 0.086, 0.95, 691, 78)]), 0.31)
	r.zip_stop = mix([blow(0, 0.059, 1, 1550, 179), ticks(0, 0.037, 0.47, 1900, 2)]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.zip_up = take("handgun", mix([sweep(0, 0.18, 1.3, 547, 2325), blow(0.097, 0.18, 1.04, 1862, 138), steel(0.114, 0.64, 805)]), 0.47)
	r.zip_launch = take("hiss", mix([blow(0, 0.15, 1.69, 4780, 116), steel(0, 1.04, 861), sweep(0.002, 0.23, 1.21, 7100, 1140, 0.1),
		ticks(0.008, 0.17, 0.83, 2210, 19, 1)]), 0.19)
	r.zip_bite = take("hammer", mix([steel(0, 1.47, 697), ring(0, 0.35, 0.97, 1280), ticks(0.025, 0.14, 0.96, 3998, 11)]), 0.5)
	r.zip_taut = mix([blow(0, 0.29, 1.55, 1420, 61), sweep(0, 0.21, 0.79, 830, 4620),
		{t = [[0, 0.25, 0.9, 688, 197, 0.003, 12], [0, 0.29, 0.55, 1016, 322, 0.004, 13]]}]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.zip_lift = take("gears", mix([blow(0, 0.15, 0.92, 1830, 87), ticks(0, 0.39, 0.7, 1723, 24, 1),
		sweep(0.004, 0.56, 1.26, 439, 3921, 0.6), {t = [[0, 0.53, 0.47, 193, 811, 0.1, 1.37]]}]), 0.32)

static func storm_mast(r: Dictionary) -> void:
	r.mast_load = take("power", mix([blow(0, 0.39, 1.45, 3570, 57), ticks(0.01, 0.21, 1, 3750, 13), sweep(0, 0.53, 1.3, 3220, 295)]), 0.25)
	r.mast_coil = mix([{t = [[0, 1.4, 0.93, 161, 166, 0.033, 0.2], [0, 1.4, 0.58, 322, 317, 0.03, 0.16],
		[0, 1.4, 0.42, 512, 486, 0.31, 0.4]]}, ticks(0, 1.4, 0.86, 3220, 54, 1), sweep(0, 1.4, 0.79, 540, 1270)]).merged({rate = 22050, drive = 2.9, loud = 0.93, sustain = true})
	r.mast_spit = mix([ticks(0, 0.085, 1.1, 6713, 8), sweep(0, 0.089, 1.16, 8230, 762, 0.09)]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.ground_charge = mix([blow(0, 0.21, 1.1, 5630, 89), ticks(0.008, 0.32, 1.25, 6200, 19), sweep(0, 0.82, 1.44, 770, 4570, 0.74),
		{t = [[0, 0.88, 0.41, 564, 2103, 0.09, 0.91], [0.04, 0.86, 0.33, 535, 2145, 0.08, 0.82]]}]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.mast_strike = take("thunder", mix([blow(0, 0.53, 1.88, 8700, 57), blow(0.052, 0.76, 1.49, 1910, 39),
		ticks(0.008, 0.19, 1.35, 6380, 19), sweep(0.04, 1.15, 1.27, 810, 139, 0.07)]), 0.53)
	r.floor_arc = mix([blow(0, 0.37, 1.25, 3860, 93), ticks(0, 0.16, 1.3, 7100, 23), sweep(0, 0.37, 1.52, 8800, 847, 0.13)]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.nerve_arc = take("hit", mix([blow(0, 0.35, 1.18, 2931, 81), ticks(0.03, 0.34, 1.16, 5270, 26),
		{t = [[0, 0.47, 0.83, 474, 112, 0.002, 6], [0.01, 0.46, 0.65, 483, 99, 0.004, 6]]}]), 0.34)
	r.short_out = mix([sweep(0, 0.36, 1, 4809, 117), ticks(0, 0.26, 1, 4932, 11), {t = [[0, 0.36, 0.86, 710, 78, 0.004, 6]]}]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.mast_ping = mix([steel(0, 1.3, 1629), ring(0, 0.38, 0.79, 818), ticks(0, 0.115, 0.81, 5903, 5)]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.mast_kink = take("grind", mix([steel(0, 1.12, 692), sweep(0.01, 0.32, 1.31, 2851, 349), ring(0, 0.48, 0.94, 411)]), 0.39)
	r.mast_lost = take("tear_free", mix([blow(0, 0.36, 1.71, 2800, 59), steel(0.021, 1.2, 421), ticks(0.014, 0.31, 1.04, 1730, 13),
		ring(0.058, 0.81, 0.97, 644), sweep(0, 0.51, 1.07, 3210, 216)]), 0.55)

static func climbing_arm(r: Dictionary) -> void:
	r.arm_wind = take("swing", mix([sweep(0, 0.32, 1.61, 325, 3720, 0.79), sweep(0.039, 0.27, 1.17, 174, 651, 0.66), ticks(0.14, 0.16, 0.64, 1130, 8)]), 0.42)
	r.palm_stone = take("palm", mix([blow(0, 0.42, 1.66, 5730, 64), blow(0.035, 0.33, 1.38, 1140, 49), ticks(0.019, 0.28, 1.06, 2907, 13), sweep(0.03, 0.34, 0.88, 1940, 316)]), 0.58)
	r.finger_drag = take("debris", mix([sweep(0, 0.47, 1.1, 1990, 374), ticks(0, 0.43, 1.15, 1441, 18, 1), ticks(0.086, 0.36, 0.96, 2840, 15), blow(0, 0.23, 0.74, 1280, 74)]), 0.42)
	r.wall_tug = take("spall", mix([blow(0, 0.18, 1.32, 1870, 97), ticks(0, 0.17, 1.16, 2699, 9), sweep(0, 0.21, 1.51, 242, 1018, 0.67)]), 0.42)

static func burrowing(r: Dictionary) -> void:
	r.worm_bore = mix([{n = [[0, 2.4, 1.71, 162, 291, 89, 0.08, 0.1], [0, 2.4, 1.12, 537, 226, 159, 0.12, 0.21]],
		t = [[0, 2.4, 0.76, 58, 65, 0.21, 0.07], [0.1, 2.25, 0.42, 111, 135, 0.5, 0.29]]}, ticks(0.1, 2.17, 0.47, 417, 36, 1)]).merged({rate = 22050, drive = 2.2, loud = 0.93, sustain = true})
	r.worm_maw = mix([{v = [[0, 2.1, 1.3, 71, 47, 0.62, 0.05, 0.39], [0.24, 1.37, 0.92, 98, 158, 0.61, 0.37, 0.54]]},
		ticks(0, 2.1, 1.47, 1063, 80, 1), ticks(0.16, 1.45, 1.42, 2210, 63), sweep(0, 2.1, 1.41, 370, 1830, 0.47)]).merged({rate = 22050, drive = 2.8, loud = 0.93, broken = true, sustain = true})
	r.tooth_crack = take("spall", mix([blow(0, 0.21, 1.13, 3320, 95), ticks(0.023, 0.26, 1.35, 1260, 12), sweep(0.012, 0.21, 0.81, 311, 2450)]), 0.42)
	r.worm_entry = take("wall_crash", mix([blow(0, 0.51, 1.81, 4220, 54), sweep(0, 0.73, 1.17, 754, 3910), ticks(0, 0.41, 1.3, 1540, 16),
		{v = [[0.06, 0.92, 0.97, 63, 141, 0.62, 0.37, 0.78]]}]), 0.42)
	r.worm_dive = take("gurgle", mix([sweep(0, 0.73, 1.19, 3410, 189), blow(0.07, 0.53, 1.56, 1540, 45), ticks(0, 0.66, 1.04, 949, 31),
		{v = [[0.04, 0.7, 1, 150, 43, 0.7, 0.38, 0.3]]}]), 0.42)
	r.worm_gulp = take("chunk", mix([blow(0, 0.13, 1.28, 4430, 103), ticks(0, 0.25, 1.01, 982, 13), sweep(0.008, 0.3, 1.17, 3528, 205),
		{t = [[0.04, 0.23, 0.87, 368, 49, 0.02, 8]]}]), 0.42)
	r.worm_flank = take("squelch", mix([blow(0, 0.32, 1.42, 2950, 65), ticks(0, 0.17, 1.14, 810, 10), sweep(0.01, 0.23, 0.87, 718, 2761)]), 0.42)
	r.worm_plate = mix([steel(0, 0.44, 572), blow(0, 0.123, 1.17, 4900, 147), ticks(0.02, 0.12, 0.71, 2695, 6)]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.worm_rears = take("roar", mix([{v = [[0, 1.05, 1.16, 89, 263, 0.73, 0.13, 0.57], [0.11, 1, 0.91, 116, 57, 0.53, 0.31, 0.27]]},
		sweep(0, 1.08, 1.03, 281, 1537, 0.72), ticks(0, 0.88, 0.77, 1225, 28)]), 0.42)
	r.worm_split = take("rip", mix([blow(0, 0.52, 1.8, 5221, 59), ticks(0.01, 0.46, 1.42, 925, 34), sweep(0, 0.92, 1.11, 4270, 283, 0.11),
		blow(0.075, 0.54, 1.69, 1460, 43), ticks(0.18, 0.85, 1.04, 2280, 31, 1), {v = [[0.07, 0.73, 1.03, 187, 41, 0.7, 0.12, 0.6]]}]), 0.42)
	r.whole_gulp = take("gurgle", mix([blow(0, 0.34, 1.7, 3530, 73), sweep(0, 0.57, 1.3, 4200, 203), ticks(0, 0.42, 1.17, 826, 19),
		{t = [[0.08, 0.34, 1, 385, 63, 0.031, 5]]}, blow(0.2, 0.53, 1.67, 810, 41)]), 0.58)
	r.inside_pulse = mix([blow(0, 0.32, 1.21, 720, 46), blow(0.152, 0.247, 0.88, 514, 58), sweep(0, 0.62, 0.72, 343, 816), ticks(0.15, 0.52, 0.42, 783, 24)]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.throat_teeth = mix([ticks(0, 1.57, 0.84, 581, 48), ticks(0.22, 1.35, 0.58, 1112, 22), sweep(0, 1.58, 1.54, 543, 233)]).merged({rate = 22050, drive = 1.9, loud = 0.93, sustain = true})
	r.throat_fist = take("gore", mix([blow(0, 0.21, 1.4, 2481, 76), ticks(0.008, 0.17, 1.03, 812, 10), sweep(0.017, 0.14, 0.92, 636, 3211)]), 0.42)
	r.cut_free = take("tear_free", mix([blow(0, 0.41, 1.51, 3317, 49), ticks(0, 0.37, 1.12, 913, 23), sweep(0, 0.54, 1.45, 620, 6120), blow(0.102, 0.26, 1.4, 5430, 89)]), 0.42)
	r.tunnel_slime = take("squelch", mix([sweep(0, 1.13, 1.31, 380, 3843, 0.7), ticks(0.01, 1.1, 1.03, 897, 43), ticks(0.08, 0.94, 0.71, 2190, 23)]), 0.42)
	r.slime_grip = take("squirm", mix([blow(0, 0.18, 1.09, 1923, 120), ticks(0.015, 0.23, 1, 1152, 8), sweep(0.009, 0.16, 1.23, 2630, 329)]), 0.42)

static func office_fall(r: Dictionary) -> void:
	r.office_slam = take("thunder", mix([blow(0, 0.39, 2.1, 7610, 76), sweep(0.012, 1.41, 1.84, 850, 137, 0.05), ticks(0.021, 0.73, 0.91, 3650, 39),
		{t = [[0.003, 1.29, 2.12, 117, 29, 0.031, 2.57]]}, blow(0.09, 1.1, 1.86, 730, 38), sweep(0.27, 1.58, 1.31, 175, 611)]), 0.62)
	r.under_footings = mix([blow(0, 0.86, 1.51, 462, 53), blow(0.13, 1.1, 1.44, 821, 48), sweep(0.2, 1.92, 1.15, 379, 151),
		{t = [[0.12, 1.7, 1.22, 98, 36, 0.13, 2]]}]).merged({rate = 22050, drive = 2.6, loud = 0.93})
	r.tower_fault = take("spall", mix([blow(0, 0.54, 1.49, 4130, 62), ticks(0, 0.53, 1.39, 1520, 23), blow(0.097, 0.61, 1.17, 1257, 53),
		sweep(0.05, 0.87, 0.93, 3387, 375)]), 0.44)
	r.frame_bend = take("strain", mix([ring(0, 1.14, 1.03, 237), ticks(0, 0.56, 0.73, 757, 12), sweep(0, 1.13, 1.13, 1374, 216),
		{t = [[0, 1.24, 0.83, 454, 119, 0.27, 1.7]]}, {t = [[0.14, 1.16, 0.73, 207, 86, 0.18, 1.8]]}]), 0.44)
	r.facade_glass = take("shatter", mix([steel(0, 0.52, 2920), ticks(0, 0.33, 1.08, 4331, 22), ticks(0.06, 0.52, 0.83, 1787, 19),
		sweep(0.04, 0.46, 0.83, 5870, 1610)]), 0.44)
	r.office_rush = mix([sweep(0, 1.18, 1.45, 239, 3241, 0.93), sweep(0.03, 1.15, 1.29, 97, 380, 0.84), ticks(0.35, 0.78, 0.56, 1730, 19),
		{t = [[0, 1.13, 0.44, 254, 81, 0.79, 0.1]]}]).merged({rate = 22050, drive = 2.4, loud = 0.93})
	r.office_mass = mix([{v = [[0, 3.4, 1.04, 77, 134, 0.66, 0.34, 0.23]]}, {v = [[0.12, 2.62, 0.97, 193, 68, 0.73, 0.49, 0.24]]}, {v = [[0.6, 2.4, 0.73, 124, 245, 0.61, 0.38, 0.16]]},
		{v = [[1.04, 2.27, 0.81, 61, 83, 0.67, 0.32, 0.41]]}, sweep(0, 3.38, 1.16, 380, 1540), ticks(0.06, 3.25, 0.8, 489, 76)]).merged({rate = 22050, drive = 2.35, loud = 0.93, sustain = true, broken = true})
	r.office_wave = take("scream", mix([{v = [[0, 1.61, 0.87, 54, 189, 0.65, 0.32, 0.34]]}, {v = [[0.17, 1.47, 1.14, 109, 295, 0.73, 0.37, 0.36]]}, {v = [[0.42, 1.12, 1.01, 236, 78, 0.55, 0.17, 0.23]]},
		sweep(0.13, 1.62, 1.35, 474, 1960), blow(0.24, 0.54, 1.5, 881, 55)]), 0.44)
	r.office_stamp = take("run", mix([blow(0, 0.17, 1, 1280, 89), blow(0.08, 0.26, 1.24, 835, 66), ticks(0.01, 0.55, 1.01, 782, 23),
		blow(0.21, 0.26, 1.15, 1789, 95), blow(0.39, 0.34, 1.23, 1204, 74)]), 0.44)
	r.office_hit = take("gore", mix([blow(0, 0.185, 1.22, 3120, 84), ticks(0.021, 0.18, 1.16, 918, 9), {v = [[0.02, 0.32, 0.66, 198, 83, 0.59, 0.09, 0.72]]}]), 0.44)
	r.pipe_tap = mix([steel(0, 1.23, 788), ring(0.007, 0.48, 0.84, 1953), blow(0.004, 0.13, 0.82, 3604, 187)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.pipe_jet = mix([{n = [[0, 1.77, 1.17, 4780, 3320, 1130, 0.08, 0.21]]}, {n = [[0, 1.77, 0.99, 1752, 2563, 688, 0.16, 0.31]]}, {t = [[0.1, 1.6, 0.18, 1271, 1304, 0.13, 0.23]]},
		ticks(0.01, 1.73, 0.61, 1832, 47)]).merged({rate = 22050, drive = 1.85, loud = 0.93, sustain = true, broken = true})
	r.pipe_flash = take("ignite", mix([blow(0, 0.44, 1.18, 4810, 67), steel(0.013, 1.21, 547), sweep(0.01, 0.71, 1.51, 5100, 318, 0.18),
		ticks(0.036, 0.41, 0.91, 2371, 18)]), 0.44)
	r.office_fire = mix([{n = [[0, 2.1, 1.31, 468, 713, 267, 0.13, 0.12]]}, ticks(0.07, 1.88, 0.84, 1681, 42, 1), ticks(0.21, 1.62, 0.57, 3890, 19, 1),
		sweep(0.03, 1.95, 0.89, 1490, 271)]).merged({rate = 22050, drive = 2.1, loud = 0.93, sustain = true, broken = true})
	r.office_lock = take("grind", mix([blow(0, 0.45, 1.32, 2140, 65), ticks(0, 0.47, 1.15, 1250, 12), ring(0.018, 0.62, 0.87, 334),
		{t = [[0.05, 0.61, 0.79, 322, 93, 0.04, 3.2]]}]), 0.44)
	r.office_drop = take("splinter", mix([blow(0, 0.62, 1.63, 4970, 61), ticks(0.02, 0.87, 1.34, 1981, 29), ring(0.03, 1.33, 0.84, 483),
		sweep(0, 1.67, 1.47, 3921, 109, 0.13), blow(0.173, 0.76, 1.44, 1360, 47)]), 0.44)
	r.tower_below = take("thunder", mix([blow(0, 0.94, 1.88, 1370, 48), sweep(0.01, 1.74, 1.5, 390, 161, 0.19), blow(0.12, 0.94, 1.36, 952, 67),
		ticks(0.26, 0.99, 0.74, 1380, 28), {t = [[0, 1.61, 1.3, 104, 31, 0.04, 2.7]]}]), 0.44)

static func pressure(r: Dictionary) -> void:
	r.shaft_air = {rate = 8000, loud = 0.87, drive = 1.79, sustain = true,
		n = [[0, 5.4, 0.89, 106, 142, 60, 0.12, 0.08], [0, 5.4, 0.41, 348, 178, 91, 0.33, 0.06], [0.31, 4.85, 0.51, 441, 383, 48, 0.83, 0.22]],
		t = [[0, 5.4, 0.14, 157, 151, 0.55, 0.07]]}
	r.deep_steel = {rate = 8000, loud = 0.87, drive = 1.79, sustain = true,
		n = [[0, 5.4, 1.27, 287, 369, 59, 0.09, 0.14], [0, 5.4, 0.77, 411, 238, 71, 0.23, 0.05], [0.19, 4.69, 0.41, 720, 443, 142, 1.11, 0.11]],
		t = [[0, 5.4, 0.11, 297, 282, 0.41, 0.13]]}
	r.loaded_concrete = {rate = 8000, loud = 0.87, drive = 1.79, sustain = true,
		n = [[0, 5.4, 0.76, 610, 355, 167, 0.18, 0.08], [0, 5.4, 0.89, 162, 259, 78, 0.12, 0.04], [0.33, 4.88, 0.52, 1040, 714, 216, 1.35, 0.05]],
		t = [[0, 5.4, 0.089, 406, 427, 0.61, 0.08]]}

static func flying_rock(r: Dictionary) -> void:
	r.stone_air = mix([{n = [[0, 1.58, 1.11, 192, 292, 113, 0.04, 0.17]]}, {n = [[0, 1.61, 0.58, 932, 1950, 510, 0.04, 0.21]]}, ticks(0.05, 1.41, 0.54, 3720, 32),
		sweep(0.01, 1.57, 1.29, 470, 122, 0.21), sweep(0, 0.92, 0.82, 2890, 670, 0.31), sweep(0.64, 0.95, 0.9, 2560, 701, 0.42)]).merged({rate = 22050, drive = 2.2, loud = 0.93})

static func skyline(r: Dictionary) -> void:
	r.sky_fault = take("splinter", mix([blow(0, 0.2, 1.86, 5465, 142), blow(0.046, 0.76, 2.1, 328, 48), sweep(0.11, 1.21, 1.06, 985, 117, 0.16),
		ring(0.046, 0.53, 0.86, 193), ticks(0.09, 0.94, 0.61, 3962, 17)]), 0.67)
	r.jet_burst = [
		take("debris", mix([blow(0, 0.15, 1.35, 1100, 88), sweep(0, 0.76, 1.31, 5400, 395, 0.11), ticks(0.07, 0.72, 0.54, 2618, 13),
		ring(0.013, 0.5, 0.46, 588)]), 0.51),
		take("teeter", mix([blow(0, 0.076, 1.63, 3161, 139), sweep(0.034, 0.58, 1.2, 1925, 319, 0.32), ticks(0.025, 0.36, 0.41, 3920, 18),
		ring(0.01, 0.59, 0.42, 421)]), 0.59),
		take("splinter", mix([sweep(0, 0.65, 1.14, 2670, 260, 0.1), blow(0.053, 0.31, 1.42, 615, 74), ticks(0.03, 0.74, 0.43, 2512, 9),
		sweep(0.13, 0.57, 0.78, 419, 1912, 0.3)]), 0.58),
	]
	r.spire_break = take("wreck", mix([blow(0, 0.31, 2.13, 6100, 144), blow(0.03, 1.12, 2.8, 690, 51), blow(0.164, 0.83, 2, 321, 64),
		ticks(0.04, 1.05, 0.93, 3972, 39), sweep(0.07, 1.68, 1.58, 1532, 143, 0.27)]), 0.71)
	r.core_bend = mix([{n = [[0, 5.83, 1.7, 282, 122, 81, 0.72, 0.12]]}, {n = [[0.05, 5.8, 0.91, 1092, 260, 141, 1.82, 0.102]]}, {v = [[0.15, 5.7, 0.87, 104, 48, 0.75, 0.65, 0.13]]},
		sweep(2.2, 3.4, 1.02, 814, 97, 0.63), ticks(1.73, 4, 0.38, 1789, 29), sweep(1.54, 1.92, 0.62, 1437, 162, 0.21),
		ring(3.03, 1.86, 0.56, 256)]).merged({rate = 22050, drive = 1.74, loud = 0.93})
	r.bent_girder = take("gears", mix([sweep(0, 1.82, 1.4, 1104, 89, 0.36), ring(0.03, 1.42, 0.93, 248), ring(0.24, 1.39, 0.56, 419),
		ticks(0.03, 1.38, 0.65, 2330, 28)]), 0.62)
	r.wall_air = mix([sweep(0, 2.48, 1.9, 334, 1006, 0.44), sweep(0.3, 2.1, 1.36, 6340, 451, 0.45), sweep(0.12, 2.37, 1.7, 402, 73, 0.49),
		sweep(0.68, 1.16, 0.88, 1653, 177, 0.34), {n = [[0, 2.38, 1.5, 201, 77, 68, 0.91, 0.38]]}, ticks(0.48, 1.61, 0.58, 3340, 52)]).merged({rate = 22050, drive = 1.89, loud = 0.93})
	r.facade_rips = take("shatter", mix([blow(0, 0.32, 1.51, 2842, 116), ticks(0.04, 1.09, 0.71, 5212, 47), sweep(0.01, 1.59, 1.11, 3290, 381, 0.36),
		blow(0.24, 0.38, 0.68, 1580, 213)]), 0.51)
	r.block_crush = take("wreck", mix([blow(0, 0.75, 1.76, 440, 65), blow(0.037, 0.86, 2.09, 246, 39), sweep(0, 1.33, 1.3, 1347, 126, 0.18),
		ticks(0.16, 1, 0.43, 1890, 14)]), 0.46)
	r.street_wave = mix([blow(0, 1.49, 2.54, 440, 48), {n = [[0.023, 3.25, 2, 161, 61, 65, 0.066, 0.72]]}, blow(0.11, 0.87, 1.12, 1076, 85),
		sweep(0.19, 2.28, 1.18, 793, 146, 0.28), {t = [[0.043, 2.4, 1.55, 87, 34, 0.05, 1.35]]}]).merged({rate = 22050, drive = 1.95, loud = 0.93})
	r.dust_front = take("wind", mix([sweep(0, 1.38, 1.21, 235, 3217, 0.45), sweep(0.39, 1.51, 1.27, 2730, 171, 0.21), ticks(0.148, 0.97, 0.4, 1620, 23),
		{n = [[0.43, 1.84, 1.1, 418, 74, 117, 0.04, 1.4]]}]), 0.58)

static func suspended_floor(r: Dictionary) -> void:
	r.plate_lower = mix([sweep(0, 3.3, 1.4, 170, 631, 0.59), {n = [[0, 4.5, 1, 260, 93, 84, 0.24, 0.33]]}, sweep(2.54, 2.44, 1.2, 387, 69, 0.36),
		{m = [[0.15, 2.43, 0.38, 232, 0.84]]}, ticks(0.33, 4.43, 0.46, 1153, 19, 0.41)]).merged({rate = 22050, drive = 1.5, loud = 0.93})
	r.plate_seat = take("gears", mix([blow(0, 0.51, 1.79, 844, 61), blow(0.065, 0.19, 1.16, 3684, 155), ring(0.07, 0.83, 1.1, 227),
		steel(0.113, 0.57, 1114), ticks(0.08, 0.42, 0.5, 585, 8)]), 0.49)
	r.weight_creak = take("teeter", mix([{n = [[0, 1.61, 1.04, 397, 89, 122, 0.31, 0.68]]}, {v = [[0, 1.57, 0.87, 124, 55, 0.74, 0.14, 0.54]]}, sweep(0.22, 1.1, 0.8, 600, 87, 0.47),
		ring(0.38, 0.73, 0.43, 253)]), 0.62)
	r.pin_bite = mix([blow(0, 0.101, 2, 7900, 243), blow(0.017, 0.14, 0.85, 1939, 122), steel(0, 1.21, 1352),
		ring(0.008, 0.59, 0.73, 471)]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.pin_tears = mix([blow(0, 0.13, 1.19, 4952, 174), sweep(0.016, 0.47, 1.09, 917, 3374, 0.72), ring(0.03, 0.63, 1.04, 699),
		ticks(0.036, 0.34, 0.76, 2364, 8)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.lock_falls = take("gears", mix([blow(0, 0.29, 2.18, 3217, 99), steel(0.009, 1.45, 447), ring(0.032, 0.74, 0.92, 218),
		blow(0.131, 0.22, 0.93, 5670, 158), steel(0.145, 0.95, 633), ticks(0.17, 0.38, 0.44, 1366, 7)]), 0.53)
	r.lock_splits = take("splinter", mix([blow(0, 0.14, 1.58, 9230, 181), blow(0.03, 0.38, 2.2, 1173, 82), steel(0.017, 1.76, 426),
		ring(0.068, 0.79, 0.84, 882), ticks(0.042, 0.41, 0.79, 2951, 16)]), 0.67)
	r.corner_sag = mix([sweep(0, 0.36, 1.32, 1198, 118, 0.61), blow(0.17, 0.56, 2.12, 403, 57), ring(0.204, 1.12, 1.16, 143),
		ticks(0.217, 0.68, 0.79, 1027, 14)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.plate_scream = mix([sweep(0, 4.41, 1.36, 182, 1521, 0.86), sweep(0.04, 4.24, 1.04, 386, 2113, 0.78), sweep(0.116, 4, 0.6, 1467, 3118, 0.86),
		{n = [[0, 4.4, 0.95, 168, 431, 173, 0.18, 0.14]]}, ticks(0, 2.45, 0.71, 789, 44), {m = [[0.27, 3.72, 0.44, 316, 0.59]]}]).merged({rate = 22050, drive = 1.74, loud = 0.93})
	r.chain_pays = take("gears", mix([blow(0, 0.29, 1.9, 3108, 91), steel(0.03, 1, 445), blow(0.12, 0.34, 1.06, 647, 126),
		steel(0.139, 0.78, 957), ticks(0.13, 0.41, 0.87, 2478, 15)]), 0.59)
	r.last_pin = mix([blow(0, 0.11, 1.79, 10342, 203), blow(0.032, 0.64, 2.32, 1225, 76), ring(0.024, 0.97, 1.24, 491),
		steel(0.036, 1.2, 1143), sweep(0, 0.81, 1.52, 2930, 321, 0.26), ticks(0.057, 0.72, 0.94, 3291, 19)]).merged({rate = 22050, drive = 2.22, loud = 0.93})
	r.plate_air = mix([sweep(0, 1.5, 1.72, 310, 1068, 0.94), sweep(0.057, 1.51, 1.26, 6992, 350, 0.74), {n = [[0, 1.75, 1.4, 96, 158, 79, 1.29, 0.08]]}]).merged({rate = 22050, drive = 1.73, loud = 0.93})
	r.plate_blow = mix([blow(0, 0.09, 2.5, 12108, 216), blow(0, 0.68, 2.98, 1258, 92), blow(0.042, 1.51, 3.54, 406, 38),
		sweep(0.01, 0.76, 2.3, 2839, 141, 0.073), ticks(0.015, 0.65, 1.16, 1938, 43), {n = [[0.065, 1.83, 1.79, 256, 83, 156, 0.011, 1.74]]},
		{t = [[0.069, 1.65, 1.65, 119, 40, 0.05, 2.48]]}]).merged({rate = 22050, drive = 1.87, loud = 0.93})
	r.crowd_pulp = take("gore", mix([blow(0, 0.2, 1.92, 4362, 103), ticks(0, 0.36, 1.12, 1301, 32), blow(0.05, 0.27, 1.31, 1273, 67),
		sweep(0.08, 0.52, 1.23, 3265, 271, 0.22), ticks(0.08, 0.29, 0.73, 5123, 23)]), 0.59)
	r.pit_dust = take("debris", mix([sweep(0.049, 1.52, 1.49, 864, 172, 0.1), {n = [[0.32, 2.73, 0.59, 4760, 1547, 823, 0.34, 0.71]]}, ticks(0.23, 1.89, 0.38, 1363, 31, 1),
		ticks(0.53, 2.52, 0.2, 4137, 19, 1)]), 0.59)
	r.hole_ring = mix([{t = [[0.12, 3.47, 0.47, 3098, 3051, 0.2, 1.06]]}, {t = [[0.125, 2.83, 0.121, 3074, 3046, 0.26, 1.22]]}, {n = [[0.02, 2.13, 1.3, 227, 97, 101, 0.027, 1.44]]},
		{n = [[0.08, 1.37, 0.58, 678, 156, 136, 0.055, 1.67]]}]).merged({rate = 22050, drive = 1.25, loud = 0.93})
	r.pit_step = mix([blow(0, 0.17, 1.53, 1271, 83), sweep(0.015, 0.28, 0.87, 832, 173, 0.21), ticks(0.016, 0.21, 0.53, 2903, 9),
		ring(0.04, 0.34, 0.64, 219)]).merged({rate = 22050, drive = 1.61, loud = 0.93})

static func brute_ride(r: Dictionary) -> void:
	r.ear_hold = take("squelch", mix([sweep(0, 0.25, 1.24, 1373, 427, 0.54), blow(0.048, 0.19, 1.16, 2442, 116), ticks(0.04, 0.17, 0.48, 941, 9)]), 0.37)
	r.seat_heave = take("effort", mix([{v = [[0.01, 0.43, 1.3, 38, 109, 0.51, 0.06, 1.1]]}, blow(0.17, 0.27, 1.18, 763, 77), sweep(0.021, 0.34, 1.07, 879, 3121, 0.43)]), 0.57)
	r.neck_roar = take("snarl", mix([{v = [[0, 0.39, 1.3, 52, 110, 0.38, 0.04, 0.73]]}, {v = [[0.27, 0.58, 1.46, 89, 38, 0.59, 0.11, 1.61]]}, sweep(0, 0.79, 0.87, 2386, 476, 0.29)]), 0.49)
	r.spur_crack = take("crack", mix([blow(0, 0.1, 1.89, 7419, 197), blow(0.018, 0.36, 2.13, 1057, 75), steel(0.006, 0.61, 721),
		ticks(0.014, 0.13, 0.89, 2065, 11)]), 0.64)
	r.ear_strand = take("squelch", mix([sweep(0, 0.124, 1.36, 221, 3084, 0.74), blow(0.068, 0.074, 1.05, 4952, 219), ticks(0.053, 0.067, 0.48, 1937, 8),
		{t = [[0.065, 0.112, 1.16, 877, 302, 0.002, 34]]}]), 0.39)
	r.ear_loose = take("squelch", mix([sweep(0, 0.24, 1.45, 377, 2943, 0.73), blow(0.109, 0.16, 1.24, 4807, 169), ticks(0.12, 0.21, 1.01, 1833, 15),
		sweep(0.16, 0.3, 1.12, 782, 123, 0.27)]), 0.68)
	r.fist_run = mix([blow(0, 0.061, 1.34, 4764, 158), blow(0.008, 0.213, 2.11, 502, 61), blow(0.053, 0.129, 0.89, 1338, 93),
		ticks(0.019, 0.097, 0.41, 2330, 5), {n = [[0.026, 0.16, 0.56, 1316, 238, 440, 0.011, 15]]}]).merged({rate = 22050, drive = 1.95, loud = 0.93})
	r.boot_ribs = take("thud", mix([blow(0, 0.15, 1.42, 773, 80), sweep(0, 0.29, 1.2, 1674, 458, 0.38), ticks(0.03, 0.17, 0.42, 1352, 6)]), 0.44)
	r.ruck = take("hurt", mix([{v = [[0, 0.64, 1.48, 58, 38, 0.46, 0.023, 2.1]]}, sweep(0.016, 0.47, 1.03, 1781, 497, 0.38), blow(0.063, 0.26, 1.57, 891, 88)]), 0.53)
	r.over_reach = mix([sweep(0, 0.52, 1.47, 427, 3010, 0.81), ticks(0.06, 0.264, 0.57, 1422, 11), {v = [[0, 0.7, 1, 43, 89, 0.66, 0.051, 0.76]]},
		sweep(0.38, 0.61, 1.06, 1690, 244, 0.27), ticks(0.65, 0.26, 0.58, 719, 6)]).merged({rate = 22050, drive = 1.75, loud = 0.93})
	r.palm_close = mix([sweep(0, 0.132, 1.28, 184, 3963, 0.71), blow(0.074, 0.25, 1.76, 4239, 115), blow(0.085, 0.36, 1.73, 523, 68),
		ticks(0.089, 0.106, 0.65, 1730, 9), sweep(0.095, 0.32, 0.84, 743, 249, 0.36)]).merged({rate = 22050, drive = 2.21, loud = 0.93})
	r.own_skull = take("crack", mix([blow(0, 0.093, 1.63, 7014, 198), blow(0.021, 0.36, 1.81, 471, 61), ring(0.005, 0.25, 0.82, 237),
		ticks(0.035, 0.13, 0.73, 2117, 7)]), 0.71)
	r.arm_flops = take("gore", mix([blow(0, 0.14, 1.17, 2516, 89), sweep(0.04, 0.31, 1.13, 3712, 347, 0.31), {v = [[0.022, 0.47, 1, 124, 66, 0.59, 0.05, 2.72]]}]), 0.45)
	r.ear_duck = take("swing", mix([sweep(0, 0.26, 1.21, 273, 2862, 0.65), sweep(0.081, 0.26, 1.2, 1720, 256, 0.39)]), 0.41)
	r.neck_jump = mix([sweep(0, 0.32, 1, 1382, 416, 0.36), blow(0.04, 0.14, 1.45, 1230, 74), sweep(0.13, 0.43, 1.29, 4230, 191, 0.22),
		ticks(0.053, 0.18, 0.48, 2157, 8)]).merged({rate = 22050, drive = 1.7, loud = 0.93})
	r.rim_bellow = mix([{v = [[0, 0.43, 1.23, 36, 91, 0.73, 0.12, 0.19]]}, sweep(0.089, 0.38, 0.68, 631, 2010, 0.71), {v = [[0.319, 0.81, 1.33, 196, 69, 0.47, 0.01, 1.23]]},
		{v = [[0.49, 0.74, 1.21, 114, 32, 0.41, 0.12, 1.97]]}, sweep(0.365, 0.86, 0.8, 2941, 170, 0.122)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.rim_scream = take("scream", mix([{v = [[0, 0.83, 1.41, 89, 32, 0.59, 0.11, 2]]}, sweep(0.04, 0.94, 1.19, 1347, 147, 0.49), ticks(0, 0.32, 0.61, 2143, 12)]), 0.55)
	r.chest_rail = take("wreck", mix([blow(0, 0.19, 1.54, 6712, 127), blow(0.037, 0.65, 2.36, 452, 52), ticks(0.05, 0.48, 0.79, 3290, 17),
		ring(0.042, 0.44, 0.87, 211)]), 0.62)
	r.meat_plough = take("hit", mix([blow(0, 0.1, 1.67, 3771, 189), blow(0.026, 0.25, 1.95, 664, 76), ticks(0.065, 0.19, 0.67, 1137, 8),
		sweep(0.068, 0.34, 1.23, 2510, 250, 0.26)]), 0.6)
	r.brute_skid = take("thud", mix([blow(0, 0.51, 1.91, 942, 57), sweep(0.02, 0.76, 1.39, 2284, 267, 0.32), ticks(0.031, 0.59, 0.62, 1741, 16),
		sweep(0.32, 0.41, 0.92, 734, 165, 0.1)]), 0.48)

static func lift_out(r: Dictionary) -> void:
	r.transport = {machine = [13, 72, 268, 0.93, 12]}
	r.blade_wash = take("wind", mix([sweep(0, 1.29, 1.41, 171, 1714, 0.62), {n = [[0.14, 1.48, 1.57, 271, 114, 64, 0.45, 0.82]]}, sweep(0.37, 0.93, 1.19, 4914, 374, 0.38),
		ticks(0.28, 0.8, 0.34, 491, 10, 0.27)]), 0.63)
	r.yard_pass = mix([{n = [[0, 1.6, 1.34, 223, 71, 75, 0.47, 0.92]]}, sweep(0.019, 1.6, 1.27, 573, 2495, 0.64), sweep(0.62, 0.66, 1.12, 4351, 521, 0.27),
		ticks(0.24, 0.82, 0.52, 823, 14, 0.18), blow(0.59, 0.68, 1.47, 417, 58)]).merged({rate = 22050, drive = 1.97, loud = 0.93})
	r.line_uncoils = mix([sweep(0, 0.66, 1.29, 482, 3401, 0.71), sweep(0.132, 0.54, 0.99, 3875, 241, 0.79), ticks(0, 0.59, 0.74, 1037, 26, 0.39),
		steel(0, 0.86, 1247), ring(0.15, 0.41, 0.73, 516)]).merged({rate = 22050, drive = 1.73, loud = 0.93})
	r.line_heaps = take("thud", mix([blow(0, 0.15, 1.53, 2541, 114), blow(0.044, 0.36, 1.47, 678, 67), blow(0.136, 0.14, 0.74, 3210, 162),
		ticks(0.03, 0.27, 0.51, 1230, 8)]), 0.57)
	r.line_grip = mix([sweep(0, 0.12, 1.16, 398, 3251, 0.68), blow(0.042, 0.1, 1.44, 2807, 121), ticks(0.046, 0.084, 0.49, 1977, 10),
		sweep(0.11, 0.11, 0.72, 1869, 415, 0.24)]).merged({rate = 22050, drive = 1.94, loud = 0.93})
	r.rope_taut = take("splinter", mix([blow(0, 0.096, 2.31, 7870, 144), blow(0.02, 0.41, 1.92, 542, 65), ticks(0.04, 0.26, 0.61, 2178, 21),
		{t = [[0.015, 0.28, 0.69, 115, 274, 0.003, 11]]}, ring(0.05, 0.39, 0.71, 354)]), 0.48)
	r.earth_out = take("dig", mix([blow(0.01, 0.3, 1.58, 1031, 69), sweep(0.053, 0.74, 1.31, 4947, 205, 0.41), ticks(0.037, 0.68, 0.76, 1491, 26),
		ticks(0.31, 0.67, 0.32, 3190, 12)]), 0.65)
	r.grave_miss = take("snarl", mix([{v = [[0.02, 0.63, 1.49, 66, 157, 0.62, 0.11, 1.34]]}, sweep(0, 0.43, 1.34, 513, 2920, 0.74), blow(0.24, 0.21, 0.91, 1801, 110),
		ticks(0.18, 0.18, 0.51, 1478, 9)]), 0.63)
	r.line_wind = mix([{n = [[0, 2.83, 1.5, 149, 362, 77, 0.09, 0.17]]}, {n = [[0, 2.82, 0.51, 942, 1310, 249, 0.09, 0.13]]}, sweep(0, 1.38, 0.64, 1147, 389, 0.28),
		sweep(1.28, 1.5, 0.6, 792, 149, 0.21), ticks(0.03, 2.72, 0.13, 1571, 43)]).merged({rate = 22050, drive = 1.86, loud = 0.93, sustain = true, broken = true})
	r.brick_air = take("wind", mix([sweep(0, 0.72, 1.28, 284, 2149, 0.46), sweep(0.11, 0.48, 1.3, 3419, 208, 0.41), blow(0.28, 0.29, 0.64, 681, 74),
		ticks(0.21, 0.24, 0.47, 2601, 12)]), 0.48)
	r.line_free = mix([sweep(0, 0.19, 1.11, 1453, 4183, 0.6), ticks(0.02, 0.148, 0.7, 2638, 14), blow(0.092, 0.09, 0.93, 2771, 156),
		sweep(0.19, 0.26, 1.26, 2940, 213, 0.42)]).merged({rate = 22050, drive = 1.57, loud = 0.93})
	r.pistol_arc = take("swing", mix([sweep(0, 0.57, 1.33, 347, 3892, 0.71), sweep(0.183, 0.35, 0.89, 2864, 749, 0.46), steel(0.03, 0.74, 1571),
		ticks(0.217, 0.17, 0.49, 2438, 4)]), 0.39)
	r.pistol_palm = take("handgun", mix([blow(0, 0.086, 1.61, 5072, 158), blow(0.011, 0.16, 1.37, 720, 98), steel(0.003, 0.9, 892),
		steel(0.019, 0.63, 2638), ticks(0.037, 0.095, 0.4, 2510, 5)]), 0.41)
	r.pistol_turn = mix([sweep(0, 0.22, 1.03, 2050, 741, 0.35), steel(0.054, 0.61, 1943), blow(0.204, 0.064, 0.88, 3057, 243),
		steel(0.211, 0.58, 992), ticks(0.21, 0.06, 0.37, 4337, 3)]).merged({rate = 22050, drive = 1.56, loud = 0.93})
	r.first_slide = take("rack", mix([sweep(0, 0.084, 1.54, 1271, 7930, 0.62), ticks(0.007, 0.073, 0.73, 3927, 11), blow(0.071, 0.052, 1.42, 7397, 227),
		steel(0.078, 0.83, 1678), blow(0.123, 0.082, 1.95, 5693, 152), steel(0.131, 0.84, 739)]), 0.58)
	r.soldier_cuff = mix([sweep(0, 0.146, 1.27, 726, 4920, 0.56), blow(0.079, 0.075, 1.05, 2351, 227), sweep(0.435, 0.195, 0.96, 3921, 263, 0.32),
		steel(0.449, 0.38, 1158)]).merged({rate = 22050, drive = 1.63, loud = 0.93})
	r.sign_twine = mix([{n = [[0, 0.094, 1.23, 6733, 2324, 1897, 0.016, 38]]}, ticks(0.009, 0.061, 0.56, 2131, 7), ring(0.024, 0.104, 0.28, 534)]).merged({rate = 22050, drive = 1.37, loud = 0.93})
	r.sign_iron = mix([{n = [[0, 0.14, 1.02, 2391, 870, 561, 0.007, 17]]}, steel(0.019, 1.14, 747), sweep(0.002, 0.13, 0.61, 724, 171, 0.23),
		ticks(0.025, 0.24, 0.61, 1757, 11), ring(0.044, 0.33, 0.66, 318)]).merged({rate = 22050, drive = 1.62, loud = 0.93})

static func cemetery(r: Dictionary) -> void:
	r.cord_bell = mix([blow(0, 0.028, 0.92, 9670, 1220), ring(0, 0.8, 0.89, 1260), ring(0.002, 0.56, 0.48, 3065),
		{t = [[0, 0.91, 0.56, 1252, 1252, 0.002, 5]]}, ring(0.003, 0.24, 0.22, 4671)]).merged({rate = 22050, drive = 1.12, loud = 0.93})
	r.stone_rises = mix([sweep(0, 1.01, 1.22, 130, 662, 0.53), blow(0.02, 0.53, 1.4, 2180, 53), blow(0.34, 0.48, 0.84, 1910, 67),
		sweep(0.21, 0.73, 0.8, 761, 2770, 0.4), ticks(0.03, 0.92, 0.86, 363, 32)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.stone_seats = take("slam", mix([blow(0, 0.37, 1.73, 3135, 63), blow(0.027, 0.14, 0.94, 852, 152), ticks(0.052, 0.32, 0.58, 965, 8)]), 0.26)
	r.sod_heaves = take("dig", mix([blow(0, 0.51, 1.42, 1620, 66), sweep(0.06, 0.65, 0.83, 343, 1724), ticks(0.06, 0.55, 0.54, 524, 21)]), 0.38)
	r.soil_scatters = take("debris", mix([ticks(0, 0.58, 0.89, 721, 23), sweep(0.03, 0.46, 0.9, 2065, 430), blow(0.37, 0.24, 0.63, 1390, 78)]), 0.34)
	r.plot_sinks = take("topple", mix([sweep(0, 0.88, 1.11, 1913, 212, 0.55), ticks(0.15, 0.89, 0.63, 435, 27), blow(0.79, 0.51, 1.5, 1570, 47),
		blow(0.96, 0.34, 0.85, 1172, 83)]), 0.36)
	r.grave_stir = mix([sweep(0, 0.39, 1, 370, 2010), ticks(0.02, 0.27, 0.28, 612, 9)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.spade_bites = mix([blow(0, 0.15, 1.31, 4340, 154), ring(0, 0.3, 0.53, 870), ticks(0.02, 0.18, 0.78, 548, 11),
		sweep(0.04, 0.2, 0.77, 2940, 417)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.spade_flings = mix([sweep(0, 0.37, 1.3, 533, 3513), ticks(0.09, 0.32, 0.52, 623, 17), ring(0.024, 0.22, 0.27, 1453)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.soil_overhead = mix([blow(0, 0.31, 1.25, 1260, 57), ticks(0.013, 0.38, 0.6, 361, 19), sweep(0.052, 0.5, 1, 1322, 109),
		{v = [[0.07, 0.4, 0.86, 105, 43, 0.45, 0.02, 0.2]]}]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.earth_claw = take("dig", mix([blow(0, 0.12, 0.97, 2761, 135), sweep(0.021, 0.18, 1.17, 460, 1890), ticks(0.014, 0.204, 0.93, 677, 16),
		blow(0.128, 0.082, 0.63, 1842, 112)]), 0.25)
	r.surface_gasp = take("pant", mix([sweep(0, 0.56, 1, 690, 3611, 0.23), {v = [[0.03, 0.52, 0.8, 78, 207, 0.8, 0.038, 0.52]]}, ticks(0.07, 0.34, 0.47, 631, 14)]), 0.32)
	r.bone_sails = mix([sweep(0, 0.29, 1.4, 451, 3250), blow(0.031, 0.047, 0.61, 2700, 365), ring(0.023, 0.15, 0.46, 728)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.skull_sails = mix([sweep(0, 0.36, 1.42, 1420, 284), ticks(0.012, 0.18, 0.5, 871, 5), ring(0.04, 0.2, 0.45, 338)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.clod_sails = mix([sweep(0, 0.27, 1.36, 387, 2304), ticks(0.024, 0.23, 0.5, 536, 9)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.bone_turf = mix([blow(0, 0.12, 1.3, 2950, 158), blow(0.088, 0.086, 0.88, 1680, 215), ticks(0, 0.15, 0.48, 734, 5)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.skull_turf = mix([blow(0, 0.22, 1.23, 2180, 87), ring(0.005, 0.19, 0.38, 311), blow(0.14, 0.1, 0.68, 1140, 131)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.clod_pats = mix([blow(0, 0.13, 1.31, 1520, 95), ticks(0, 0.11, 0.68, 735, 7)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.cap_flips = mix([sweep(0, 0.2, 1, 630, 5240), blow(0.015, 0.055, 0.82, 2830, 182), sweep(0.113, 0.17, 0.76, 3570, 790)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.cap_back = mix([sweep(0, 0.19, 0.85, 3250, 631), blow(0.12, 0.14, 1.3, 2621, 124), sweep(0.19, 0.1, 0.82, 1790, 3270)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.bonk_brow = mix([blow(0, 0.16, 1.25, 3710, 123), ring(0.003, 0.11, 0.44, 467), {v = [[0.026, 0.21, 1, 158, 73, 0.38, 0.01, 0.18]]}]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.bonk_ribs = mix([blow(0, 0.25, 1.51, 1430, 68), sweep(0, 0.15, 0.82, 2140, 410), {v = [[0.019, 0.31, 0.87, 108, 54, 0.65, 0.015, 0.2]]}]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.crow_tumbles = take("crow_warn", mix([{v = [[0, 0.31, 1.25, 647, 218, 0.46, 0.018, 0.18]]}, {v = [[0.19, 0.19, 0.91, 455, 138, 0.47, 0.02, 0.17]]}, blow(0.04, 0.23, 0.71, 2600, 115)]), 0.29)
	r.crow_flees = mix([{v = [[0, 0.42, 1.19, 357, 788, 0.53, 0.02, 0.21]]}, sweep(0.09, 0.19, 0.92, 3120, 420), sweep(0.26, 0.22, 0.84, 2831, 415),
		sweep(0.46, 0.27, 0.83, 2140, 420)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.sign_sways = mix([blow(0, 0.17, 1, 3980, 253), ring(0, 0.17, 0.6, 521), blow(0.108, 0.15, 1, 2460, 159),
		blow(0.23, 0.12, 0.54, 1490, 247), blow(0.37, 0.18, 0.35, 2830, 165)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.sign_digit = mix([blow(0, 0.072, 1.4, 7640, 482), ring(0, 0.094, 0.59, 1431), sweep(0.016, 0.11, 1.2, 4643, 1076)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.grave_choir = take("awaken", mix([blow(0, 1.2, 1.43, 2150, 47), sweep(0, 1.25, 1.14, 117, 1352), ticks(0.08, 0.93, 0.62, 575, 27),
		{v = [[0.22, 1.1, 1.35, 52, 103, 0.5, 0.16, 0.57]]}]), 0.36)
	r.waker_growl = take("groan", mix([{v = [[0, 0.73, 1.44, 55, 133, 0.49, 0.03, 0.23]]}, {v = [[0.45, 0.62, 0.87, 123, 61, 0.61, 0.014, 0.42]]}]), 0.31)
	r.waker_bark = take("snarl", mix([{v = [[0, 0.38, 1.5, 148, 62, 0.51, 0.012, 0.19]]}, {v = [[0.27, 0.51, 0.89, 77, 103, 0.57, 0.01, 0.2]]}]), 0.27)
	r.waker_howl = take("scream", mix([{v = [[0, 0.83, 1.35, 96, 257, 0.58, 0.072, 0.34]]}, sweep(0.03, 0.6, 0.89, 520, 1814)]), 0.27)
	r.rope_latch = take("clamp", mix([blow(0, 0.29, 1.47, 4400, 79), blow(0.06, 0.18, 0.9, 2920, 122), sweep(0.098, 0.31, 0.94, 2388, 419)]), 0.32)
	r.rope_scrape = take("collision", mix([blow(0, 0.37, 1.43, 2460, 74), ticks(0.03, 0.44, 0.65, 685, 17), sweep(0.04, 0.53, 1.1, 3765, 410),
		{v = [[0.085, 0.52, 1.38, 175, 51, 0.51, 0.01, 0.29]]}]), 0.28)
	r.bone_chips = mix([blow(0, 0.095, 1.31, 6900, 354), ring(0, 0.14, 0.63, 827), blow(0.029, 0.09, 0.76, 4530, 284),
		ticks(0.034, 0.19, 0.6, 1327, 7)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.skull_chips = take("skull", mix([blow(0, 0.21, 1.32, 4150, 117), ring(0.001, 0.16, 0.88, 381), ticks(0.038, 0.23, 0.65, 1047, 11)]), 0.27)

# Many irregular contacts and cries baked into two layers. No timer per body.
static func swarm_hands() -> Dictionary:
	var hits := [{n = [[0, 6.6, 0.39, 1160, 2040, 510, 0.12, 0.07]]}]
	for i in 168:
		var at := randf_range(0, 6.36)
		var gain := randf_range(0.39, 1.46)
		hits.append(blow(at, randf_range(0.07, 0.22), gain, randf_range(1070, 6020), randf_range(60, 163)))
		if gain > 1.08:
			hits.append(ticks(at, 0.18, 0.55, randf_range(493, 1701), 5))
	return mix(hits).merged({rate = 11025, sustain = true, loud = 0.93, drive = 2.24})

static func swarm_mouths() -> Dictionary:
	var cries := []
	for i in 38:
		var length := randf_range(0.32, 1.58)
		var start := randf_range(53, 162)
		cries.append([randf_range(0, 6.59 - length), length, randf_range(0.62, 1.51), start, start * randf_range(0.54, 1.94), randf_range(0.22, 0.47), 0.27, 0.83])
	return {rate = 11025, sustain = true, broken = true, loud = 0.93, drive = 2.08,
		v = cries, n = [[0, 6.6, 0.43, 590, 1260, 310, 0.21, 0.09]]}

static func on_the_wall(r: Dictionary) -> void:
	r.wall_swarm = {rate = 11025, sustain = true, loud = 0.91, drive = 1.94,
		n = [[0, 6.6, 1.16, 223, 149, 84, 0.06, 0.07], [0, 6.6, 1.53, 118, 192, 47, 0.31, 0.11], [0, 6.6, 0.44, 470, 654, 173, 0.23, 0.07]]}
	r.wall_claws = swarm_hands()
	r.wall_howls = swarm_mouths()
	r.swarm_comes = mix([blow(0, 1.12, 1.57, 2040, 52), sweep(0.08, 1.76, 1.13, 136, 743, 0.5), ticks(0.32, 1.29, 0.42, 326, 25),
		{v = [[0.15, 1.82, 0.71, 51, 76, 0.57, 0.22, 0.69]]}]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.swarm_hit = take("gore", mix([blow(0, 0.26, 1.58, 4670, 89), ticks(0.009, 0.23, 0.76, 1072, 12), blow(0.079, 0.19, 0.9, 2110, 129),
		{v = [[0.038, 0.5, 0.98, 189, 65, 0.48, 0.02, 0.27]]}]), 0.28)
	r.swarm_break = mix([blow(0, 0.67, 1.82, 3850, 53), ticks(0.04, 0.94, 0.88, 966, 31), blow(0.16, 0.54, 1.6, 2790, 71),
		sweep(0.15, 1.46, 1.31, 1551, 183), {v = [[0.08, 1.68, 1.34, 127, 53, 0.48, 0.13, 0.48]]}, {v = [[0.29, 1.62, 1.28, 235, 81, 0.42, 0.058, 0.52]]},
		{v = [[0.02, 1.23, 1.31, 82, 182, 0.38, 0.02, 0.43]]}]).merged({rate = 22050, drive = 2.3, loud = 0.93})

static func broken_blocks(r: Dictionary) -> void:
	r.brick_bite = mix([blow(0, 0.094, 1.32, 6800, 201), blow(0.033, 0.136, 0.93, 2360, 133), ticks(0.043, 0.197, 0.72, 1725, 8),
		ticks(0.234, 0.4, 0.45, 1227, 8), ticks(0.56, 0.32, 0.31, 1920, 5)]).merged({rate = 22050, drive = 2.1, loud = 0.93})
	r.wood_bite = mix([blow(0, 0.11, 1.38, 4530, 255), ring(0, 0.097, 0.5, 491), blow(0.037, 0.12, 0.73, 2640, 306),
		ticks(0.041, 0.16, 0.48, 770, 7), ticks(0.21, 0.27, 0.42, 574, 5)]).merged({rate = 22050, drive = 1.87, loud = 0.93})
	r.blocks_drop = take("debris", mix([blow(0.089, 0.33, 1.25, 2390, 81), blow(0.18, 0.23, 1, 2790, 109), ticks(0.063, 0.39, 0.73, 1336, 13),
		ticks(0.45, 0.68, 0.46, 916, 15), blow(0.39, 0.16, 0.67, 1210, 162)]), 0.28)
	r.wall_sinks = take("wreck", mix([blow(0, 0.67, 1.68, 1830, 56), sweep(0.06, 0.84, 0.92, 289, 1383), blow(0.243, 0.57, 1.71, 4962, 71),
		ticks(0.12, 0.64, 0.89, 936, 27), blow(0.47, 0.38, 0.88, 986, 103), ticks(0.7, 0.7, 0.56, 1450, 16, 1.0),
		ticks(1.29, 0.68, 0.31, 846, 7, 1.0)]), 0.39)
	r.crate_snaps = take("splinter", mix([blow(0, 0.23, 1.25, 4550, 120), ring(0.02, 0.18, 0.36, 284), ticks(0.027, 0.32, 0.72, 916, 15),
		blow(0.07, 0.24, 1.26, 7330, 215), blow(0.22, 0.16, 0.88, 3160, 276), ticks(0.26, 0.52, 0.69, 657, 11),
		blow(0.43, 0.24, 0.68, 2710, 143), blow(0.69, 0.162, 0.47, 2830, 168)]), 0.51)
	r.floor_void = mix([blow(0, 0.44, 1.7, 5920, 71), blow(0.071, 0.91, 1.98, 924, 48), sweep(0.114, 1.9, 1.56, 1860, 132, 0.18),
		{t = [[0.06, 1.45, 0.36, 231, 47, 0.04, 2.4]]}, ticks(0.053, 0.64, 0.81, 998, 29), ticks(0.32, 0.84, 0.5, 1516, 21),
		blow(0.22, 0.59, 1.17, 1290, 57)]).merged({rate = 22050, drive = 2.2, loud = 0.93})
	r.hole_knuckles = mix([blow(0, 0.17, 1.25, 1680, 112), blow(0.056, 0.13, 0.81, 3780, 169), sweep(0.035, 0.33, 1.02, 581, 1671),
		ticks(0.12, 0.28, 0.59, 1325, 11), sweep(0.26, 0.24, 0.72, 1812, 470)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.hole_pull = mix([blow(0, 0.12, 0.78, 3020, 135), ticks(0.01, 0.23, 0.62, 1625, 11), sweep(0, 0.27, 0.86, 2154, 603),
		ring(0.05, 0.124, 0.19, 1235), sweep(0.11, 0.31, 1, 361, 1059), sweep(0.32, 0.17, 0.49, 862, 321)]).merged({rate = 22050, drive = 1.9, loud = 0.93})
	r.hole_rake = mix([sweep(0, 0.248, 1.1, 491, 3360, 0.54), ticks(0.05, 0.18, 0.59, 1230, 7), blow(0.19, 0.13, 1.2, 3490, 168),
		ring(0.2, 0.085, 0.32, 1030)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.hole_spill = take("backfall", mix([sweep(0, 0.38, 0.77, 2270, 358), ticks(0, 0.36, 0.64, 1287, 10), blow(0.22, 0.34, 1.2, 1470, 77),
		blow(0.31, 0.19, 0.79, 3014, 118)]), 0.31)

static func fixtures(r: Dictionary) -> void:
	r.saint_glass = take("shatter", mix([blow(0, 0.17, 1.45, 7870, 141), blow(0.046, 0.35, 1.42, 3450, 85), ticks(0.017, 0.46, 1.46, 4280, 44),
		ring(0.032, 0.72, 0.59, 1722), ring(0.086, 0.46, 0.68, 3015), ticks(0.28, 0.57, 0.87, 2336, 24),
		ticks(0.6, 0.77, 0.81, 5271, 17), ring(0.52, 0.71, 0.39, 1176), ticks(0.96, 0.62, 0.43, 3122, 10)]), 0.59)
	r.lamp_yanked = mix([blow(0, 0.16, 1.32, 3880, 180), steel(0.015, 0.65, 1261), ticks(0.066, 0.16, 0.6, 1813, 7),
		sweep(0.023, 0.33, 0.78, 3472, 1143)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.lamp_bursts = take("shatter", mix([blow(0, 0.24, 1.42, 6110, 121), steel(0.018, 0.83, 857), ticks(0.012, 0.38, 1.3, 4396, 24),
		ticks(0.242, 0.4, 0.74, 2171, 11), sweep(0.105, 0.039, 1.04, 5320, 1348), sweep(0.222, 0.049, 0.91, 6025, 1234),
		sweep(0.336, 0.039, 0.79, 4870, 1140)]), 0.35)
	r.links_part = mix([blow(0, 0.12, 1.3, 4420, 174), steel(0, 0.89, 1460), ring(0.036, 0.24, 0.43, 2721),
		ticks(0.022, 0.37, 0.95, 2350, 15), steel(0.132, 0.61, 1213)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.links_heap = mix([blow(0, 0.28, 1.28, 3310, 119), steel(0.005, 0.92, 1198), steel(0.038, 0.78, 1682),
		steel(0.078, 0.66, 1123), ticks(0.004, 0.32, 1.26, 2320, 24), blow(0.136, 0.17, 1, 3750, 178),
		ticks(0.18, 0.37, 0.66, 1534, 15), steel(0.352, 0.38, 731)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.fabric_sails = mix([sweep(0, 0.27, 0.94, 1361, 3489), sweep(0.128, 0.33, 0.88, 493, 2120), ticks(0.039, 0.17, 0.46, 1146, 9),
		sweep(0.27, 0.49, 0.82, 1710, 470)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.fabric_lands = mix([sweep(0, 0.14, 1.04, 651, 2331), blow(0.048, 0.16, 0.49, 1407, 87), sweep(0.062, 0.32, 0.87, 1911, 325),
		sweep(0.126, 0.17, 0.57, 648, 1803)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.linen_brush = mix([sweep(0, 0.24, 1.19, 343, 2205, 0.43), sweep(0.051, 0.26, 0.93, 3413, 718), sweep(0.17, 0.24, 0.91, 531, 2002),
		sweep(0.256, 0.23, 0.66, 1842, 311), ticks(0.1, 0.21, 0.19, 1212, 8)]).merged({rate = 22050, drive = 1.7, loud = 0.93})
	r.vinyl_brush = mix([sweep(0, 0.22, 0.94, 670, 3700), blow(0.021, 0.092, 1.26, 6120, 199), blow(0.115, 0.109, 0.97, 5242, 153),
		ticks(0.065, 0.28, 0.62, 1460, 12), sweep(0.15, 0.28, 0.81, 3170, 535), blow(0.289, 0.13, 0.68, 3285, 203)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.hinge_strips = mix([blow(0, 0.26, 1.5, 6320, 133), ticks(0, 0.28, 0.74, 917, 14), steel(0.023, 0.88, 784),
		sweep(0.017, 0.34, 1.16, 818, 3497), ring(0.046, 0.26, 0.54, 1322), blow(0.203, 0.26, 1.19, 2830, 119)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.hinge_twists = mix([sweep(0, 0.49, 1.03, 343, 1360), {t = [[0.02, 0.46, 0.28, 271, 486, 0.04, 4.2]]}, {t = [[0.05, 0.29, 0.18, 1010, 663, 0.042, 5]]},
		ticks(0, 0.357, 0.54, 486, 15), sweep(0.28, 0.21, 1, 1630, 451)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.hinge_snaps = take("splinter", mix([blow(0, 0.16, 1.31, 3860, 145), blow(0.046, 0.25, 1.29, 6230, 106), steel(0.033, 0.84, 1110),
		ticks(0.054, 0.44, 0.86, 832, 19), blow(0.283, 0.18, 0.78, 2020, 166)]), 0.37)
	r.frame_bang = mix([blow(0, 0.33, 1.76, 3920, 72), blow(0.033, 0.19, 1, 2810, 115), ring(0.021, 0.23, 0.62, 271),
		steel(0.057, 0.51, 1419), blow(0.129, 0.14, 0.61, 2321, 151)]).merged({rate = 22050, drive = 1.85, loud = 0.93})

static func thick_drops() -> Dictionary:
	var drops := [{n = [[0, 0.46, 0.43, 1350, 2860, 612, 0.046, 5.7]]}]
	for i in 19:
		var at := randf_range(0.0, 0.38)
		var hz := randf_range(317, 1450)
		var gain := randf_range(0.2, 0.94)
		drops.append({n = [[at, 0.084, gain, hz * 3.9, hz * 0.63, hz * 0.32, 0.003, 66.0]],
			t = [[at + 0.002, 0.042, gain * 0.48, hz * 0.58, hz * 1.94, 0.002, 117.0]]})
	return mix(drops).merged({rate = 16000, drive = 1.66, loud = 0.89})

static func red_weather(r: Dictionary) -> void:
	r.blood_spout = take("gurgle", mix([blow(0, 0.32, 1.63, 2850, 62), sweep(0, 0.72, 1.37, 171, 1670, 0.24), sweep(0.13, 0.71, 1.1, 830, 3180, 0.46),
		ticks(0.015, 0.64, 0.74, 742, 24), blow(0.26, 0.21, 1.24, 2530, 103), blow(0.47, 0.27, 0.94, 2110, 81)]), 0.41)
	r.blood_downpour = [thick_drops(), thick_drops(), thick_drops(), thick_drops()]
	r.blood_skin = mix([sweep(0, 0.12, 0.91, 3921, 523, 0.092), {t = [[0.005, 0.084, 0.46, 284, 1230, 0.004, 44]]}, {n = [[0.018, 0.069, 0.7, 5570, 1510, 633, 0.002, 56]]},
		sweep(0.053, 0.126, 0.62, 2440, 356, 0.09), {t = [[0.083, 0.058, 0.37, 530, 1624, 0.004, 61]]}, ticks(0.014, 0.104, 0.28, 1216, 7)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.artery_wave = mix([blow(0, 0.231, 1.25, 434, 55), sweep(0.017, 0.33, 0.77, 128, 451, 0.24), sweep(0.075, 0.69, 0.67, 473, 118, 0.21),
		{t = [[0.012, 0.43, 0.42, 179, 76, 0.025, 7]]}, {t = [[0.12, 0.52, 0.36, 104, 58, 0.051, 6]]}]).merged({rate = 22050, drive = 1.5, loud = 0.93})

static func power_and_wind(r: Dictionary) -> void:
	r.clot_patter = mix([sweep(0.041, 0.127, 0.71, 2641, 411, 0.13), {t = [[0.057, 0.055, 0.54, 322, 1027, 0.002, 68]]}, {n = [[0.073, 0.066, 1.12, 3890, 543, 302, 0.002, 55]]},
		{t = [[0.106, 0.07, 0.61, 578, 1388, 0.003, 56]]}, {n = [[0.109, 0.13, 0.73, 3143, 1067, 580, 0.003, 40]]}, ticks(0.116, 0.19, 0.55, 1610, 9),
		sweep(0.264, 0.103, 0.61, 2283, 879, 0.078), {t = [[0.265, 0.039, 0.49, 472, 1418, 0.002, 88]]}, sweep(0.422, 0.097, 0.33, 2871, 761, 0.08)]).merged({rate = 22050, drive = 1.42, loud = 0.93})
	r.clot_drips = mix([{n = [[0.21, 0.072, 0.91, 3980, 530, 397, 0.003, 55]]}, {t = [[0.211, 0.071, 0.79, 251, 1240, 0.002, 52]]}, {n = [[0.227, 0.057, 0.47, 3190, 1230, 340, 0.003, 54]]},
		{t = [[0.25, 0.056, 0.46, 682, 1538, 0.002, 53]]}, sweep(0.62, 0.068, 0.51, 2460, 687, 0.064), {t = [[0.62, 0.063, 0.54, 438, 1667, 0.002, 59]]},
		sweep(1.07, 0.077, 0.31, 3342, 641, 0.061), {t = [[1.071, 0.053, 0.39, 548, 1790, 0.001, 73]]}]).merged({rate = 22050, drive = 1.37, loud = 0.93})
	r.loose_links = mix([steel(0, 0.6, 1354), ring(0.013, 0.294, 0.35, 2133), ticks(0.046, 0.17, 0.56, 2150, 5),
		steel(0.146, 0.47, 1641), steel(0.28, 0.28, 1896), sweep(0.094, 0.29, 0.25, 1460, 361)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.wind_rag = mix([sweep(0, 0.33, 1.08, 371, 1253, 0.43), sweep(0.25, 0.18, 0.81, 1660, 467), blow(0.289, 0.104, 0.46, 2371, 126),
		sweep(0.357, 0.204, 0.71, 539, 2170, 0.52), sweep(0.469, 0.26, 0.93, 1962, 357)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.wind_tape = mix([sweep(0, 0.11, 1, 1210, 4237, 0.47), blow(0.057, 0.083, 0.7, 5720, 235), sweep(0.144, 0.215, 0.92, 3010, 553),
		ticks(0.176, 0.095, 0.5, 1761, 5), sweep(0.327, 0.158, 0.81, 1139, 3118), blow(0.436, 0.081, 0.71, 4101, 310)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.air_draw = mix([sweep(0, 1.11, 1.36, 144, 1658, 0.66), sweep(0.09, 1.19, 1, 278, 4210, 0.72), sweep(0.51, 0.61, 1.08, 182, 764, 0.53),
		{t = [[0.38, 0.82, 0.31, 84, 154, 0.41, 1.8]]}, blow(0.996, 0.39, 1.12, 793, 55)]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.lamp_stutter = mix([steel(0, 0.86, 2443), {n = [[0, 0.046, 1.07, 7600, 1340, 980, 0.0004, 78]]}, {t = [[0.01, 0.069, 0.51, 146, 352, 0.002, 47]]},
		{n = [[0.081, 0.036, 0.72, 4630, 1850, 731, 0.001, 91]]}, {t = [[0.082, 0.052, 0.41, 361, 168, 0.001, 51]]}]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.window_hum = mix([{n = [[0, 4.21, 1, 183, 327, 83, 0.12, 0.08]]}, {n = [[0, 4.21, 0.57, 635, 425, 139, 0.31, 0.1]]}, {n = [[0, 4.21, 0.41, 1171, 1290, 414, 0.21, 0.2]]},
		{t = [[0, 4.21, 0.15, 118, 122, 0.09, 0.08]]}, {t = [[0, 4.21, 0.084, 241, 239, 0.3, 0.11]]}]).merged({rate = 22050, drive = 1.4, loud = 0.93, sustain = true, broken = true})
	r.night_lungs = mix([{v = [[0, 0.98, 0.72, 58, 97, 0.77, 0.21, 0.42]]}, sweep(0, 0.91, 1.32, 343, 1481, 0.57), sweep(0.28, 0.57, 0.62, 571, 2670, 0.59),
		{v = [[0.89, 1.22, 0.96, 97, 51, 0.68, 0.52, 0.15]]}, sweep(0.872, 1.24, 1.52, 1584, 217, 0.21), sweep(1.11, 0.79, 0.92, 806, 323)]).merged({rate = 22050, drive = 1.92, loud = 0.93})

static func water_drops(r: Dictionary) -> void:
	r.water_stone = mix([{n = [[0, 0.068, 1, 5590, 1320, 851, 0.001, 74]]}, {t = [[0.001, 0.041, 0.45, 830, 1990, 0.001, 125]]}, sweep(0.014, 0.049, 0.51, 4831, 1703, 0.09),
		{n = [[0.075, 0.051, 0.65, 5132, 1736, 629, 0.002, 86]]}, sweep(0.131, 0.057, 0.42, 6542, 1876, 0.1)]).merged({rate = 22050, drive = 1.32, loud = 0.93})
	r.water_grate = mix([{n = [[0, 0.041, 1.16, 7454, 3220, 1097, 0.001, 98]]}, ring(0.001, 0.139, 0.61, 1821), ring(0.001, 0.101, 0.37, 3742),
		{n = [[0.084, 0.04, 0.59, 6216, 2602, 1532, 0.002, 123]]}, ring(0.086, 0.071, 0.38, 2247)]).merged({rate = 22050, drive = 1.21, loud = 0.93})
	r.water_board = mix([blow(0, 0.072, 1.01, 4344, 326), {n = [[0.004, 0.039, 0.61, 6521, 1528, 1064, 0.002, 105]]}, ring(0.001, 0.062, 0.43, 733),
		blow(0.043, 0.071, 0.6, 3126, 408), ticks(0.082, 0.082, 0.31, 1356, 4)]).merged({rate = 22050, drive = 1.23, loud = 0.93})
	r.water_receiver = mix([{n = [[0, 0.037, 1.13, 8310, 4240, 1885, 0.001, 115]]}, ring(0, 0.073, 0.63, 3158), {t = [[0.003, 0.032, 0.46, 2013, 3678, 0.002, 138]]},
		{n = [[0.022, 0.026, 0.54, 7143, 3611, 1737, 0.001, 132]]}]).merged({rate = 22050, drive = 1.29, loud = 0.93})
	r.runoff = mix([{n = [[0, 0.061, 0.87, 4776, 1830, 652, 0.001, 74]]}, {t = [[0.002, 0.069, 0.74, 498, 1623, 0.001, 64]]}, sweep(0.011, 0.061, 0.75, 4653, 1171, 0.14),
		{t = [[0.027, 0.048, 0.42, 810, 2661, 0.002, 94]]}, {n = [[0.127, 0.034, 0.46, 3879, 1785, 679, 0.001, 111]]}, {t = [[0.13, 0.05, 0.31, 727, 2219, 0.001, 81]]}]).merged({rate = 22050, drive = 1.32, loud = 0.93})
	r.rain_returns = mix([sweep(0, 0.53, 1.35, 6900, 980, 0.14), ticks(0, 0.29, 1, 3931, 41), ticks(0.19, 0.217, 0.61, 1752, 19),
		sweep(0.31, 0.23, 0.73, 2429, 792, 0.21)]).merged({rate = 22050, drive = 1.48, loud = 0.93})

static func swings_back(r: Dictionary) -> void:
	r.linen_return = mix([sweep(0, 0.124, 0.89, 446, 1721, 0.66), blow(0.058, 0.124, 0.91, 1583, 132), sweep(0.053, 0.171, 1.08, 2317, 467, 0.19),
		ticks(0.089, 0.091, 0.38, 1247, 5), sweep(0.146, 0.186, 0.71, 1337, 278, 0.22)]).merged({rate = 22050, drive = 1.47, loud = 0.93})
	r.vinyl_return = mix([sweep(0, 0.094, 1.06, 627, 3741, 0.68), blow(0.041, 0.113, 1.03, 3770, 241), ticks(0.069, 0.107, 0.93, 2490, 5),
		sweep(0.094, 0.126, 0.84, 3811, 611, 0.27), ring(0.082, 0.092, 0.38, 709)]).merged({rate = 22050, drive = 1.44, loud = 0.93})
	r.strip_kick = mix([blow(0, 0.074, 0.96, 4161, 347), sweep(0.012, 0.124, 1.19, 931, 5277, 0.62), ticks(0.052, 0.079, 0.81, 3411, 5),
		sweep(0.071, 0.159, 1.09, 3381, 471, 0.25), blow(0.097, 0.103, 0.93, 2232, 194)]).merged({rate = 22050, drive = 1.58, loud = 0.93})
	r.hemp_turn = take("strain", mix([sweep(0, 0.449, 1.11, 267, 721, 0.63), ticks(0.037, 0.253, 0.78, 1271, 13), sweep(0.079, 0.229, 0.99, 614, 1920, 0.72),
		{t = [[0.116, 0.296, 0.38, 193, 325, 0.09, 4]]}, sweep(0.251, 0.319, 1.13, 1327, 417, 0.13), blow(0.312, 0.197, 0.81, 1469, 122),
		ticks(0.332, 0.181, 0.71, 713, 6)]), 0.34)

static func failing_floor(r: Dictionary) -> void:
	r.split_run = mix([blow(0, 0.42, 1.22, 4750, 98), sweep(0.01, 0.52, 0.91, 2187, 418, 0.12), sweep(0.15, 1.43, 0.72, 448, 121, 0.49),
		ticks(0.02, 1.2, 0.7, 1610, 32), sweep(0.53, 2.75, 0.74, 259, 83, 0.72), ticks(0.72, 1.7, 0.81, 2390, 47),
		ticks(1.42, 1.8, 0.86, 649, 67), sweep(1.54, 1.75, 0.82, 151, 461, 0.79), ring(2.28, 0.91, 0.32, 97),
		ticks(2.29, 0.9, 0.9, 2287, 42)]).merged({rate = 22050, drive = 1.97, loud = 0.93})
	r.split_chip = take("spall", mix([blow(0, 0.163, 1.16, 3292, 213), ticks(0.028, 0.15, 0.92, 1801, 9), ring(0.016, 0.18, 0.47, 324),
		sweep(0.041, 0.27, 0.83, 1609, 353, 0.085)]), 0.34)
	r.gap_air = mix([sweep(0, 0.74, 1.56, 107, 817, 0.82), sweep(0.086, 0.612, 0.69, 231, 2110, 0.84), {t = [[0, 0.72, 0.43, 62, 105, 0.51, 0.6]]},
		sweep(0.12, 0.591, 0.87, 441, 172, 0.63)]).merged({rate = 22050, drive = 1.74, loud = 0.93})
	r.floor_burst = take("wreck", mix([blow(0, 0.47, 1.38, 5217, 101), blow(0.07, 1.18, 1.37, 992, 52), sweep(0.017, 1.44, 1.45, 2680, 192, 0.085),
		ticks(0.081, 1.32, 0.96, 1300, 52), ticks(0.27, 1.26, 0.82, 2720, 41), blow(0.43, 0.76, 0.93, 2158, 83),
		ring(0.073, 0.62, 0.44, 137)]), 0.5)
	r.shaft_roar = mix([{n = [[0, 3.28, 0.93, 114, 318, 111, 0.44, 0.11]]}, {n = [[0, 3.28, 0.69, 494, 550, 160, 0.38, 0.16]]}, {n = [[0, 3.28, 0.63, 1770, 1181, 579, 0.55, 0.18]]},
		{n = [[0, 3.28, 0.35, 4351, 2810, 985, 0.24, 0.12]]}, {t = [[0, 3.28, 0.19, 87, 65, 0.15, 0.27]]}]).merged({rate = 22050, drive = 1.55, loud = 0.93, sustain = true, broken = true})
	r.shaft_pass = mix([sweep(0, 0.19, 1.22, 1356, 338, 0.58), sweep(0.015, 0.139, 1.06, 4230, 731, 0.57), blow(0.091, 0.1, 0.81, 3471, 179),
		ticks(0.12, 0.085, 0.23, 2080, 7)]).merged({rate = 22050, drive = 1.72, loud = 0.93})
	r.roof_rise = mix([sweep(0, 3.98, 1.12, 104, 401, 0.94), {t = [[0.26, 3.79, 0.31, 58, 86, 2.78, 0.04]]}, sweep(1.15, 2.945, 0.8, 141, 1214, 0.86),
		sweep(2.45, 1.61, 0.92, 1034, 144, 0.82), ticks(3.57, 0.48, 0.44, 1489, 14)]).merged({rate = 22050, drive = 1.72, loud = 0.93})
	r.roof_burst = take("wall_crash", mix([blow(0, 0.64, 1.53, 6122, 94), blow(0.039, 1.26, 1.63, 992, 47), ring(0.071, 0.91, 0.88, 125),
		steel(0.027, 1.22, 1293), sweep(0.026, 0.736, 1.18, 3720, 195, 0.08), blow(0.195, 0.52, 1.37, 2178, 77),
		ticks(0.042, 0.71, 0.81, 2645, 52), ticks(0.29, 0.79, 0.94, 1213, 31), sweep(0.249, 0.94, 0.95, 432, 162)]), 0.47)
	r.roof_settle = mix([blow(0.34, 0.53, 0.78, 1693, 123), ticks(0.36, 0.79, 0.63, 2350, 36), blow(0.636, 0.39, 1.02, 3114, 162),
		blow(0.84, 0.53, 0.95, 897, 118), ticks(0.83, 1.58, 0.74, 1731, 23), sweep(0.67, 1.86, 0.69, 1391, 413, 0.22),
		blow(1.36, 0.28, 0.61, 1332, 175), ticks(1.79, 0.97, 0.53, 2297, 8), blow(2.18, 0.17, 0.31, 2673, 201),
		blow(2.81, 0.127, 0.24, 2352, 257)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.slab_jolt = mix([blow(0, 0.31, 1.3, 4610, 89), blow(0.034, 0.36, 1.57, 580, 47), ring(0.03, 0.33, 0.94, 111),
		sweep(0.009, 0.43, 1.28, 1077, 122, 0.09), ticks(0.086, 0.21, 0.78, 1570, 14), steel(0.057, 0.42, 562)]).merged({rate = 22050, drive = 2.7, loud = 0.93})

static func hangman(r: Dictionary) -> void:
	r.gun_hangman = take("gun_pistol", mix([blow(0, 0.304, 1.65, 3430, 97), blow(0.016, 0.42, 1.39, 662, 59), sweep(0.022, 0.46, 1.2, 1481, 163, 0.09),
		ring(0.021, 0.19, 0.54, 191), steel(0.053, 0.51, 869), ticks(0.114, 0.106, 0.61, 1992, 5),
		blow(0.163, 0.112, 0.61, 2788, 212)]), 0.26)
	r.line_out = mix([sweep(0, 0.096, 0.87, 914, 3956, 0.6), sweep(0.04, 0.308, 1.18, 3722, 680, 0.3), {t = [[0.012, 0.271, 0.27, 2062, 881, 0.037, 9]]},
		ticks(0.054, 0.18, 0.54, 2770, 13), ring(0.093, 0.17, 0.38, 904)]).merged({rate = 22050, drive = 1.52, loud = 0.93})
	r.barb_in = take("knuckle", mix([blow(0, 0.17, 1.32, 5412, 162), ring(0.002, 0.23, 0.72, 1321), steel(0.024, 0.81, 1012),
		sweep(0.018, 0.23, 0.63, 2621, 754, 0.13), ticks(0.034, 0.11, 0.51, 3103, 5)]), 0.35)
	r.hemp_bites = mix([blow(0, 0.153, 1.11, 2481, 107), sweep(0.024, 0.137, 1.21, 781, 2382, 0.43), ticks(0.018, 0.106, 0.63, 1476, 9),
		{t = [[0.056, 0.244, 0.59, 108, 192, 0.03, 7]]}, {t = [[0.076, 0.216, 0.27, 281, 471, 0.04, 8]]}, sweep(0.108, 0.19, 0.79, 914, 426, 0.09)]).merged({rate = 22050, drive = 1.71, loud = 0.93})
	r.hemp_holds = take("strain", mix([sweep(0, 0.251, 0.94, 271, 918, 0.65), ticks(0.084, 0.151, 0.49, 649, 11), sweep(0.188, 0.215, 0.91, 1386, 427, 0.18),
		{t = [[0.166, 0.397, 0.38, 219, 117, 0.06, 8]]}, ring(0.148, 0.45, 0.48, 124), sweep(0.346, 0.204, 0.76, 387, 176)]), 0.28)
	r.hemp_parts = mix([ticks(0, 0.069, 0.93, 2189, 7), blow(0.027, 0.084, 1.21, 3460, 253), sweep(0.04, 0.097, 1.03, 3501, 588, 0.09),
		{t = [[0.051, 0.153, 0.39, 733, 261, 0.013, 19]]}]).merged({rate = 22050, drive = 1.67, loud = 0.93})
	r.hemp_torn = take("tear_free", mix([ticks(0, 0.11, 0.85, 1789, 11), blow(0.046, 0.324, 1.51, 3330, 113), sweep(0.037, 0.187, 1.36, 3711, 430, 0.15),
		sweep(0.108, 0.31, 1.31, 789, 1783, 0.22), {t = [[0.069, 0.224, 0.39, 519, 176, 0.014, 14]]}]), 0.32)
	r.knot_turn = mix([sweep(0, 0.105, 1.15, 388, 1769, 0.43), blow(0.039, 0.058, 1.14, 4793, 286), ticks(0.068, 0.057, 0.9, 1696, 3),
		ring(0.041, 0.097, 0.47, 719), sweep(0.071, 0.074, 0.78, 2350, 715, 0.14)]).merged({rate = 22050, drive = 1.49, loud = 0.93})
	r.rope_palm = take("palm", mix([sweep(0, 0.143, 0.91, 590, 1881, 0.42), blow(0.056, 0.142, 1.13, 1661, 146), sweep(0.104, 0.213, 0.94, 1530, 396),
		ticks(0.111, 0.141, 0.53, 1534, 12)]), 0.34)
	r.knot_closes = mix([sweep(0, 0.119, 1.37, 771, 2587, 0.62), ticks(0.015, 0.151, 0.73, 782, 13), blow(0.081, 0.25, 1.28, 2738, 121),
		sweep(0.1, 0.24, 0.97, 1386, 441, 0.18), ring(0.104, 0.27, 0.48, 189)]).merged({rate = 22050, drive = 1.74, loud = 0.93})
	r.noose_gasp = take("hurt", mix([{v = [[0, 0.35, 1.09, 107, 186, 0.73, 0.43, 0.37]]}, sweep(0.03, 0.38, 1.18, 2456, 563, 0.2), {t = [[0.221, 0.05, 0.39, 600, 328, 0.002, 74]]},
		sweep(0.257, 0.177, 1, 623, 1794, 0.51)]), 0.36)
	r.two_bodies = take("gore", mix([blow(0, 0.312, 1.61, 1942, 79), ring(0.012, 0.36, 0.78, 149), ticks(0.014, 0.073, 0.94, 2618, 5),
		blow(0.088, 0.41, 1.55, 4636, 110), sweep(0.082, 0.27, 1.25, 2261, 371, 0.12), ticks(0.102, 0.21, 0.92, 1652, 18),
		{t = [[0.146, 0.069, 0.67, 248, 801, 0.003, 38]]}, sweep(0.19, 0.46, 0.84, 1890, 397, 0.25)]), 0.32)
	r.fuse_spits = mix([{n = [[0, 0.308, 1.11, 5293, 3610, 1055, 0.05, 7]]}, sweep(0, 0.297, 0.81, 3124, 4691, 0.31), ticks(0.016, 0.117, 0.82, 3731, 7),
		ring(0.034, 0.071, 0.3, 1054)]).merged({rate = 22050, drive = 1.67, loud = 0.93})
	r.charred_fibre = mix([sweep(0, 0.16, 0.99, 887, 2862, 0.47), ticks(0.094, 0.18, 0.72, 2390, 14), blow(0.122, 0.193, 1.26, 2941, 121),
		sweep(0.162, 0.42, 1.14, 3801, 426, 0.09), ticks(0.178, 0.32, 0.9, 1311, 27)]).merged({rate = 22050, drive = 1.85, loud = 0.93})

static func oil_rig(r: Dictionary) -> void:
	r.wheel_cry = mix([sweep(0, 0.152, 0.82, 252, 763, 0.43), ticks(0.021, 0.131, 0.93, 735, 6), blow(0.023, 0.14, 1.16, 1331, 154),
		sweep(0.016, 0.153, 0.68, 849, 2483, 0.66), {t = [[0.06, 0.109, 0.16, 1252, 1691, 0.061, 14]]},
		ring(0.03, 0.141, 0.33, 417), {t = [[0.064, 0.15, 0.33, 572, 348, 0.029, 12]]}]).merged({rate = 22050, drive = 1.71, loud = 0.93})
	r.valve_stop = mix([blow(0, 0.204, 1.48, 3856, 164), ring(0.01, 0.36, 0.62, 288), blow(0.092, 0.273, 1.33, 913, 77),
		steel(0.092, 0.87, 735), steel(0.136, 0.56, 1462), sweep(0.126, 0.32, 0.79, 1672, 537, 0.09)]).merged({rate = 22050, drive = 2.16, loud = 0.93})
	r.oil_spit = mix([sweep(0, 0.34, 0.84, 3422, 637, 0.19), ticks(0.031, 0.24, 0.87, 918, 11), blow(0.074, 0.32, 1.15, 1653, 206),
		{t = [[0.112, 0.09, 0.57, 223, 668, 0.009, 28]]}, sweep(0.128, 0.457, 0.98, 772, 131, 0.25), ticks(0.205, 0.47, 0.74, 831, 23),
		{t = [[0.29, 0.106, 0.44, 142, 571, 0.009, 29]]}, blow(0.345, 0.318, 0.74, 1215, 161), ticks(0.61, 0.47, 0.51, 1263, 12),
		sweep(0.431, 0.678, 0.82, 1654, 431, 0.21), {t = [[0.635, 0.111, 0.49, 183, 712, 0.008, 33]]}]).merged({rate = 22050, drive = 1.69, loud = 0.93})
	r.pipe_warn = mix([sweep(0, 0.873, 1.27, 1757, 6912, 0.78), sweep(0.04, 0.79, 0.91, 486, 2471, 0.81), {t = [[0.05, 0.811, 0.32, 731, 1082, 0.56, 0.61]]},
		ticks(0.27, 0.491, 0.36, 2789, 18), steel(0.01, 0.43, 1077)]).merged({rate = 22050, drive = 1.63, loud = 0.93})
	r.pipe_anger = take("strain", mix([sweep(0, 1.69, 1.02, 125, 781, 0.74), sweep(0.36, 1.33, 0.71, 429, 115, 0.25), ticks(0.931, 0.51, 0.81, 473, 19),
		{t = [[0.21, 1.32, 0.47, 92, 161, 0.43, 1.4]]}, {t = [[0.57, 1.02, 0.31, 659, 384, 0.203, 2.1]]}, steel(0.92, 0.52, 547)]), 0.26)
	r.rig_warn = mix([{t = [[0, 0.623, 1, 289, 423, 0.078, 1.91]]}, {t = [[0.021, 0.58, 0.55, 571, 837, 0.09, 2.58]]}, {t = [[0.033, 0.51, 0.27, 902, 1234, 0.117, 3]]},
		sweep(0, 0.642, 0.94, 1271, 668, 0.14), sweep(0.36, 0.291, 0.79, 2109, 438, 0.17), {t = [[0.39, 0.25, 0.61, 419, 198, 0.015, 6]]}]).merged({rate = 22050, drive = 1.48, loud = 0.93})
	r.well_burst = take("blast", mix([blow(0, 0.63, 1.58, 4413, 79), blow(0.096, 1.72, 1.56, 722, 43), sweep(0.056, 1.84, 1.34, 3674, 193, 0.09),
		ring(0.073, 1.26, 0.8, 127), blow(0.3, 0.81, 1.31, 1985, 85), ticks(0.091, 1.671, 1.04, 991, 67),
		sweep(0.467, 1.79, 0.87, 310, 1880, 0.25)]), 0.4)
	r.drill_loose = mix([blow(0, 0.446, 1.42, 3821, 93), steel(0.007, 1, 587), steel(0.085, 0.74, 1264),
		sweep(0.019, 1.17, 1.49, 284, 3191, 0.43), sweep(0.12, 1.845, 1.26, 1786, 196, 0.37), {t = [[0.043, 1.36, 0.49, 729, 151, 0.049, 1.14]]},
		{t = [[0.051, 1.26, 0.34, 413, 93, 0.11, 1.41]]}, ticks(0.102, 0.457, 0.74, 2315, 16), ring(0.188, 1.62, 0.41, 983)]).merged({rate = 22050, drive = 1.94, loud = 0.93})
	r.leg_shear = take("wreck", mix([blow(0, 0.394, 1.34, 3849, 111), ticks(0.014, 0.22, 1.14, 1509, 12), steel(0.081, 1.04, 745),
		ring(0.117, 0.417, 0.64, 276), sweep(0.074, 0.38, 1.28, 1610, 273, 0.27), ticks(0.241, 0.27, 0.63, 2310, 8)]), 0.35)
	r.beam_fold = mix([blow(0, 0.74, 1.29, 1301, 82), sweep(0.061, 1.932, 1.18, 134, 1054, 0.37), ticks(0.11, 0.79, 0.89, 1241, 28),
		{t = [[0.16, 1.574, 0.61, 476, 163, 0.14, 1.47]]}, sweep(0.47, 1.35, 1.1, 1412, 162, 0.37), blow(0.833, 0.964, 1.37, 1941, 67),
		steel(0.84, 0.93, 978), ring(0.871, 0.9, 0.85, 141), ticks(1.013, 1.01, 0.66, 869, 27)]).merged({rate = 22050, drive = 2.08, loud = 0.93})
	r.mast_down = mix([{n = [[0, 2.42, 1.55, 126, 179, 79, 0.31, 0.14]]}, {n = [[0, 2.42, 1.19, 301, 617, 196, 0.3, 0.24]]}, {t = [[0, 2.42, 0.35, 127, 104, 0.21, 0.22]]},
		{n = [[0, 2.42, 0.69, 2313, 1441, 530, 0.12, 0.31]]}]).merged({rate = 22050, drive = 2.07, loud = 0.93, sustain = true, broken = true})
	r.rig_road = take("collision", mix([blow(0, 0.61, 1.44, 2311, 94), blow(0.106, 1.65, 1.56, 879, 48), ring(0.081, 0.79, 0.91, 138),
		steel(0.038, 0.88, 680), steel(0.212, 0.81, 1130), ticks(0.187, 1.63, 1, 1153, 44),
		sweep(0.26, 2.12, 1.09, 1469, 155, 0.13), blow(0.498, 1.05, 1, 1382, 77), ring(0.921, 1.06, 0.36, 313)]), 0.41)

static func recover_chains(r: Dictionary) -> void:
	r.release_pin = mix([steel(0, 1.22, 1716), blow(0.006, 0.216, 1.37, 4789, 141), ring(0.018, 0.311, 0.65, 292),
		steel(0.058, 1.01, 712), ticks(0.054, 0.17, 0.92, 1891, 7), sweep(0.106, 0.32, 0.92, 1697, 461, 0.13),
		ring(0.108, 0.59, 0.46, 639)]).merged({rate = 22050, drive = 2.14, loud = 0.93})
	r.link_cascade = mix([blow(0, 0.156, 0.86, 2017, 142), steel(0.003, 0.84, 782), ticks(0.037, 0.31, 0.93, 1460, 13),
		steel(0.116, 0.71, 1763), steel(0.189, 0.56, 890), ring(0.247, 0.317, 0.48, 579),
		steel(0.36, 0.36, 2111), ticks(0.322, 0.357, 0.52, 2162, 9)]).merged({rate = 22050, drive = 1.82, loud = 0.93})
	r.link_pile = mix([blow(0, 0.17, 1.35, 3137, 124), steel(0, 0.96, 886), ticks(0.015, 0.14, 0.71, 1590, 6),
		steel(0.069, 0.73, 1631), blow(0.096, 0.133, 0.71, 1449, 173), ring(0.107, 0.218, 0.41, 454),
		steel(0.174, 0.49, 1102)]).merged({rate = 22050, drive = 1.72, loud = 0.93})
	r.loose_ping = mix([blow(0, 0.084, 0.81, 7990, 284), steel(0, 1.16, 3087), ring(0.002, 0.44, 0.67, 2021),
		{t = [[0.011, 0.213, 0.43, 3255, 1171, 0.005, 15]]}, steel(0.036, 0.76, 852), ticks(0.041, 0.12, 0.54, 1634, 4)]).merged({rate = 22050, drive = 1.53, loud = 0.93})
	r.link_drag = take("grind", mix([sweep(0, 0.382, 1.28, 472, 1633, 0.57), ticks(0.006, 0.32, 0.98, 1196, 16), steel(0.027, 0.79, 756),
		sweep(0.091, 0.31, 1.03, 2012, 579, 0.24), steel(0.157, 0.77, 1763), blow(0.236, 0.18, 0.94, 1490, 148),
		ticks(0.267, 0.21, 0.78, 2745, 7)]), 0.27)
	r.yard_drum = mix([{n = [[0, 2.68, 1.29, 322, 372, 89, 0.31, 0.12]]}, {n = [[0, 2.68, 0.77, 1346, 1272, 440, 0.16, 0.1]]}, {t = [[0, 2.68, 0.48, 92, 97, 0.27, 0.14]]},
		{t = [[0, 2.68, 0.24, 471, 481, 0.16, 0.11]]}, {t = [[0, 2.68, 0.17, 964, 958, 0.15, 0.19]]}, ticks(0, 2.68, 0.43, 672, 32)]).merged({rate = 22050, drive = 1.53, loud = 0.93, sustain = true, broken = true})
	r.swing_start = mix([blow(0, 0.44, 1.13, 2115, 78), sweep(0, 0.97, 1.24, 214, 1084, 0.68), {t = [[0.061, 1.04, 0.72, 94, 163, 0.31, 1.32]]},
		{t = [[0.091, 0.93, 0.34, 311, 479, 0.26, 1.29]]}, steel(0.04, 0.81, 646), ticks(0.41, 0.5, 0.75, 731, 13),
		blow(0.649, 0.42, 1.07, 1523, 105), sweep(0.72, 0.69, 0.77, 1461, 316, 0.13)]).merged({rate = 22050, drive = 1.78, loud = 0.93})
	r.hook_brake = mix([sweep(0, 0.28, 1.29, 651, 2365, 0.48), {t = [[0.041, 0.24, 0.61, 1738, 482, 0.038, 10]]}, blow(0.124, 0.496, 1.63, 1948, 89),
		steel(0.124, 0.97, 534), steel(0.186, 0.78, 1463), ring(0.149, 0.53, 0.72, 161),
		ticks(0.186, 0.49, 0.91, 1273, 13), blow(0.362, 0.273, 0.93, 2853, 132), sweep(0.353, 0.79, 0.73, 1341, 173, 0.14)]).merged({rate = 22050, drive = 1.88, loud = 0.93})
	r.link_strike = mix([blow(0, 0.136, 1.2, 4219, 142), steel(0.004, 1.14, 1191), steel(0.031, 0.67, 524),
		ring(0, 0.23, 0.57, 255), ticks(0.041, 0.184, 0.93, 1483, 9), blow(0.084, 0.143, 0.91, 2078, 132),
		steel(0.126, 0.51, 821)]).merged({rate = 22050, drive = 1.82, loud = 0.93})

static func mirror_balls(r: Dictionary) -> void:
	r.mirror_dark = mix([blow(0, 0.11, 1, 3140, 283), ring(0.002, 0.13, 0.42, 1609), blow(0.038, 0.076, 0.74, 4570, 350),
		sweep(0.041, 0.22, 0.83, 4691, 549, 0.09), {t = [[0.024, 0.279, 0.36, 433, 130, 0.004, 13]]}]).merged({rate = 22050, drive = 1.21, loud = 0.93})
	r.mirror_lit = mix([blow(0, 0.09, 0.93, 4902, 328), ring(0, 0.107, 0.42, 1827), {n = [[0.028, 0.068, 0.8, 6281, 1239, 921, 0.006, 48]]},
		blow(0.084, 0.071, 0.86, 5110, 294), {t = [[0.089, 0.182, 0.35, 138, 474, 0.03, 12]]}, sweep(0.112, 0.24, 0.79, 698, 5227, 0.18),
		steel(0.146, 0.22, 2813)]).merged({rate = 22050, drive = 1.45, loud = 0.93})
	r.mirror_chip = mix([blow(0, 0.071, 0.98, 7612, 731), ring(0, 0.145, 0.48, 3598), ring(0.009, 0.169, 0.38, 2301),
		ticks(0.017, 0.115, 1.1, 4437, 7), steel(0.061, 0.49, 2487), ticks(0.112, 0.21, 0.69, 3494, 6),
		ticks(0.59, 0.27, 0.58, 3912, 8)]).merged({rate = 22050, drive = 1.48, loud = 0.93})
	r.mirror_rod = mix([blow(0, 0.17, 1.17, 3184, 213), ring(0.004, 0.36, 0.8, 1257), sweep(0.036, 0.184, 1.08, 737, 3060, 0.62),
		{t = [[0.032, 0.216, 0.41, 2567, 663, 0.024, 14]]}, steel(0.081, 0.84, 2171), steel(0.169, 0.62, 783),
		sweep(0.146, 0.381, 0.92, 2567, 418, 0.37)]).merged({rate = 22050, drive = 1.95, loud = 0.93})
	r.mirror_burst = take("shatter", mix([blow(0, 0.356, 1.53, 4932, 122), ring(0.014, 0.38, 0.63, 316), steel(0.056, 0.64, 1612),
		ticks(0.007, 0.23, 1.21, 3682, 45), ticks(0.133, 0.53, 1.07, 2413, 38), blow(0.174, 0.215, 0.79, 2131, 209),
		steel(0.237, 0.62, 3179), ticks(0.359, 0.717, 0.81, 4482, 24), ticks(0.742, 0.809, 0.56, 2623, 14),
		ring(0.721, 0.31, 0.24, 1694)]), 0.39)
	r.mirror_drive = mix([{n = [[0, 2.77, 1.12, 641, 777, 218, 0.27, 0.13]]}, ticks(0, 2.77, 0.67, 1205, 31), {t = [[0, 2.77, 0.17, 719, 735, 0.26, 0.21]]},
		{t = [[0, 2.77, 0.22, 219, 234, 0.21, 0.14]]}]).merged({rate = 22050, drive = 1.57, loud = 0.93, sustain = true, broken = true})

static func gun_rag(r: Dictionary) -> void:
	r.oil_wipe = mix([sweep(0, 0.417, 1.18, 472, 1371, 0.51), sweep(0.024, 0.39, 0.95, 1410, 316, 0.38), ticks(0.03, 0.337, 0.31, 1267, 19),
		{t = [[0.067, 0.081, 0.23, 338, 802, 0.011, 22]]}, sweep(0.111, 0.291, 0.51, 2336, 710, 0.34), {t = [[0.276, 0.052, 0.18, 571, 928, 0.008, 39]]},
		blow(0.348, 0.095, 0.36, 1517, 287)]).merged({rate = 22050, drive = 1.45, loud = 0.93})
	r.steel_wipe = mix([sweep(0, 0.418, 1.25, 863, 3184, 0.41), sweep(0.014, 0.39, 0.87, 3304, 1191, 0.71), ticks(0.031, 0.31, 0.31, 2457, 23),
		{n = [[0.021, 0.41, 0.63, 3711, 2473, 1167, 0.134, 2.6]]}, sweep(0.317, 0.133, 0.71, 1140, 2187, 0.35)]).merged({rate = 22050, drive = 1.48, loud = 0.93})
	r.steel_clean = mix([sweep(0, 0.21, 0.71, 2337, 3918, 0.61), blow(0.081, 0.123, 0.78, 4753, 371), ring(0.084, 0.184, 0.31, 2751),
		ring(0.091, 0.134, 0.24, 4517), steel(0.121, 0.23, 1761)]).merged({rate = 22050, drive = 1.12, loud = 0.93})
	r.hull_breach = take("wall_crash", mix([blow(0, 0.47, 1.4, 4771, 87), blow(0.061, 1.05, 1.56, 792, 46), steel(0.016, 0.88, 819),
		ring(0.041, 0.426, 0.83, 146), ticks(0.064, 0.26, 1.12, 2091, 31), sweep(0.093, 0.527, 1.31, 2337, 191, 0.22),
		blow(0.173, 0.5, 1.17, 1713, 92), steel(0.206, 0.67, 1631), ticks(0.263, 0.784, 0.78, 1462, 34),
		sweep(0.304, 0.969, 0.81, 309, 116)]), 0.43)
	r.fist_earth = take("dig", mix([sweep(0, 0.186, 1.08, 2271, 868, 0.33), ticks(0.013, 0.281, 0.81, 1134, 24), blow(0.067, 0.156, 0.72, 1893, 197),
		sweep(0.102, 0.312, 1.26, 1312, 237, 0.55), ticks(0.197, 0.317, 0.89, 601, 17), blow(0.283, 0.216, 0.91, 637, 89),
		ticks(0.427, 0.251, 0.51, 1371, 11)]), 0.38)
	r.fist_recedes = mix([sweep(0, 0.174, 1.23, 1593, 422, 0.31), ticks(0.021, 0.142, 0.91, 1814, 11), sweep(0.121, 0.293, 0.97, 1983, 581, 0.42),
		blow(0.185, 0.127, 0.72, 3164, 162), sweep(0.216, 0.224, 0.8, 1461, 291, 0.3), ticks(0.272, 0.211, 0.51, 2671, 7)]).merged({rate = 22050, drive = 1.58, loud = 0.93})

static func brute_drag(r: Dictionary) -> void:
	r.haul_roar = take("roar", mix([{v = [[0, 0.45, 1.22, 61, 133, 0.59, 0.7, 0.82]]}, sweep(0, 0.51, 1.15, 218, 1763, 0.43), {v = [[0.34, 0.73, 1.19, 148, 43, 0.73, 0.74, 0.13]]},
		sweep(0.4, 0.78, 1.23, 1469, 137, 0.18), ring(0.32, 0.36, 0.4, 104)]), 0.44)
	r.haul_inhale = take("effort", mix([{v = [[0, 0.46, 0.79, 67, 134, 0.81, 0.38, 0.48]]}, sweep(0, 0.38, 1.3, 287, 1628, 0.72), {v = [[0.31, 0.39, 0.98, 117, 64, 0.68, 0.51, 0.13]]},
		sweep(0.316, 0.27, 0.92, 1269, 331, 0.11)]), 0.36)
	r.ankle_crush = take("grasp", mix([blow(0, 0.18, 1.17, 3461, 117), blow(0.062, 0.362, 1.33, 749, 58), ring(0.081, 0.19, 0.71, 181),
		sweep(0.069, 0.292, 1.18, 1287, 358, 0.13), ticks(0.137, 0.156, 0.79, 774, 7), steel(0.137, 0.51, 1941),
		sweep(0.213, 0.251, 0.82, 891, 201)]), 0.4)
	r.haul_skid = mix([sweep(0, 0.284, 1.19, 611, 2101, 0.61), ticks(0.02, 0.23, 0.94, 1704, 18), sweep(0.149, 0.274, 1.34, 2912, 491, 0.23),
		blow(0.192, 0.176, 1.04, 2319, 175), ticks(0.25, 0.176, 0.72, 2303, 6)]).merged({rate = 22050, drive = 1.56, loud = 0.93})
	r.haul_corner = take("collision", mix([blow(0, 0.37, 1.37, 2830, 89), ring(0.016, 0.29, 0.89, 144), ticks(0.051, 0.162, 0.83, 2418, 8),
		blow(0.117, 0.231, 1.07, 781, 77), sweep(0.116, 0.362, 0.93, 1390, 216)]), 0.36)
	r.haul_lift = take("hoist", mix([blow(0, 0.162, 1.23, 1723, 107), sweep(0.008, 0.634, 1.34, 173, 1167, 0.61), ticks(0.056, 0.164, 0.77, 1816, 7),
		{t = [[0.187, 0.361, 0.38, 88, 165, 0.12, 4]]}, sweep(0.33, 0.363, 0.85, 2101, 369, 0.25)]), 0.42)
	r.haul_whirl = mix([sweep(0, 0.354, 1.42, 177, 1123, 0.54), sweep(0.041, 0.27, 0.84, 479, 2911, 0.57), sweep(0.15, 0.234, 1.17, 1118, 106, 0.14),
		{t = [[0.094, 0.29, 0.31, 151, 59, 0.048, 7]]}, ticks(0.217, 0.133, 0.43, 2711, 7)]).merged({rate = 22050, drive = 1.53, loud = 0.93})
	r.haul_release = take("hurl", mix([sweep(0, 0.432, 1.43, 257, 2734, 0.34), blow(0.099, 0.297, 1.23, 2511, 84), {v = [[0.012, 0.617, 1.35, 127, 31, 0.56, 0.93, 0.19]]},
		sweep(0.14, 0.58, 1.12, 1001, 98, 0.09)]), 0.4)
	r.haul_buried = take("dig", mix([blow(0, 0.448, 1.48, 1796, 67), blow(0.071, 0.571, 1.52, 674, 45), ticks(0.074, 0.333, 1.01, 1317, 27),
		sweep(0.12, 0.9, 1.16, 907, 103, 0.15), ticks(0.307, 0.684, 0.74, 651, 32), ring(0.074, 0.31, 0.51, 154)]), 0.48)
	r.nose_fold = take("crack", mix([blow(0, 0.091, 1.17, 4278, 245), ticks(0.004, 0.055, 1.18, 1871, 5), sweep(0.028, 0.13, 0.86, 2143, 524, 0.09),
		blow(0.048, 0.117, 0.97, 1920, 273), {t = [[0.063, 0.059, 0.47, 282, 919, 0.006, 39]]}, ticks(0.09, 0.087, 0.51, 2744, 6)]), 0.39)
	r.well_fall = mix([sweep(0, 1.572, 1.43, 811, 94, 0.16), {t = [[0.016, 1.377, 0.36, 249, 92, 0.08, 1.6]]}, sweep(0.267, 2.4, 1.16, 199, 1617, 0.53),
		steel(0.367, 0.79, 659), sweep(0.772, 2.219, 0.88, 1786, 241, 0.21), ring(0.943, 0.724, 0.43, 159),
		ticks(1.242, 1.537, 0.32, 1687, 18)]).merged({rate = 22050, drive = 1.63, loud = 0.93})
	r.well_strike = mix([blow(0, 0.382, 1.26, 3223, 88), steel(0.007, 1.15, 618), blow(0.037, 0.454, 1.25, 1293, 77),
		ring(0.021, 0.427, 0.84, 162), ticks(0.061, 0.17, 0.67, 2039, 11), steel(0.123, 0.67, 1462),
		sweep(0.086, 0.516, 0.86, 913, 139, 0.1)]).merged({rate = 22050, drive = 2.22, loud = 0.93})

static func on_contact(r: Dictionary) -> void:
	r.wood_glove = take("palm", mix([blow(0, 0.117, 1.25, 2137, 221), ring(0.016, 0.157, 0.48, 486), ticks(0.024, 0.067, 0.61, 891, 5),
		sweep(0.033, 0.19, 1.07, 1783, 461, 0.16), sweep(0.08, 0.21, 0.58, 3492, 1283, 0.27)]), 0.31)
	r.back_wood = take("shoulder", mix([sweep(0, 0.29, 1.08, 516, 1752, 0.32), blow(0.046, 0.183, 1.22, 1613, 113), ring(0.054, 0.182, 0.55, 237),
		sweep(0.071, 0.227, 0.93, 1012, 224, 0.13), ticks(0.114, 0.11, 0.42, 821, 5)]), 0.38)
	r.rail_palm = take("palm", mix([blow(0, 0.134, 1.16, 3628, 172), steel(0.014, 0.78, 1239), ring(0.017, 0.214, 0.63, 488),
		sweep(0.061, 0.165, 0.89, 1352, 567, 0.42), ticks(0.147, 0.113, 0.42, 2481, 4)]), 0.32)
	r.crate_palm = mix([blow(0, 0.156, 1.34, 2383, 142), blow(0.028, 0.184, 0.88, 1334, 240), ring(0.021, 0.162, 0.61, 361),
		ticks(0.03, 0.076, 0.84, 1355, 5), sweep(0.023, 0.243, 0.94, 2561, 466, 0.23), ring(0.065, 0.108, 0.41, 536)]).merged({rate = 22050, drive = 1.73, loud = 0.93})
	r.sill_palm = take("palm", mix([blow(0.003, 0.118, 1.07, 3772, 214), ticks(0.022, 0.108, 0.73, 2760, 9), sweep(0.047, 0.176, 1.18, 2917, 637, 0.29),
		ticks(0.107, 0.13, 0.45, 1147, 6), blow(0.091, 0.123, 0.64, 813, 114)]), 0.38)
	r.tin_fold = mix([blow(0, 0.073, 1.1, 4920, 427), ring(0.012, 0.124, 0.64, 2171), {t = [[0.008, 0.051, 0.49, 2376, 697, 0.003, 41]]},
		ticks(0.009, 0.076, 0.89, 3779, 11), blow(0.057, 0.084, 0.88, 3950, 573), steel(0.077, 0.54, 2165),
		ticks(0.061, 0.093, 0.78, 1634, 9)]).merged({rate = 22050, drive = 1.58, loud = 0.93})
	r.tin_flat = mix([blow(0, 0.091, 1.04, 4937, 223), ticks(0.013, 0.097, 1.08, 2261, 16), {t = [[0.037, 0.082, 0.62, 1469, 423, 0.006, 34]]},
		blow(0.081, 0.157, 1.13, 2721, 162), ticks(0.109, 0.078, 0.73, 3617, 8), ring(0.128, 0.134, 0.42, 1441)]).merged({rate = 22050, drive = 1.91, loud = 0.93})
	r.rush_knuckles = mix([blow(0, 0.136, 1.33, 3168, 162), ring(0.021, 0.173, 0.47, 351), ticks(0.048, 0.095, 0.79, 2139, 8),
		sweep(0.068, 0.19, 1.08, 1557, 462, 0.23), blow(0.122, 0.156, 0.91, 1453, 99), ticks(0.169, 0.161, 0.62, 1287, 8)]).merged({rate = 22050, drive = 1.7, loud = 0.93})
	r.ally_shot = take("hurt", mix([{v = [[0, 0.189, 1.14, 131, 216, 0.46, 0.38, 0.79]]}, blow(0.003, 0.127, 1.03, 2731, 162), sweep(0.012, 0.234, 0.98, 1234, 427, 0.29),
		{v = [[0.133, 0.413, 1.22, 197, 71, 0.61, 0.48, 0.12]]}, ring(0.071, 0.27, 0.48, 437), ticks(0.118, 0.117, 0.57, 2317, 7)]), 0.35)

static func paper(r: Dictionary) -> void:
	r.print_pin = mix([sweep(0, 0.094, 1.06, 1297, 3547, 0.68), blow(0.043, 0.096, 1.31, 3536, 227), sweep(0.046, 0.127, 1.07, 5411, 813, 0.09),
		ticks(0.053, 0.08, 0.61, 1837, 5), blow(0.087, 0.087, 0.93, 2319, 463), steel(0.088, 0.57, 2439),
		ring(0.089, 0.107, 0.37, 998), sweep(0.134, 0.134, 0.51, 2301, 719, 0.19)]).merged({rate = 22050, drive = 1.46, loud = 0.93})
	r.instant_camera = mix([blow(0, 0.071, 1.03, 4582, 594), ticks(0.016, 0.042, 0.9, 1721, 4), ring(0.031, 0.111, 0.41, 1381),
		blow(0.081, 0.081, 1.26, 3801, 279), steel(0.091, 0.59, 2257), {n = [[0.16, 0.673, 0.91, 1729, 1387, 516, 0.029, 1.32]]},
		{t = [[0.154, 0.681, 0.41, 198, 443, 0.047, 0.67]]}, {t = [[0.162, 0.671, 0.23, 583, 891, 0.046, 0.59]]}, ticks(0.176, 0.601, 0.43, 871, 23),
		sweep(0.638, 0.224, 0.88, 2571, 641, 0.43), blow(0.826, 0.11, 0.86, 3137, 462)]).merged({rate = 22050, drive = 1.41, loud = 0.93})
	r.turn_page = mix([sweep(0, 0.219, 1.21, 721, 2681, 0.61), sweep(0.086, 0.248, 1.04, 3931, 722, 0.31), sweep(0.174, 0.164, 0.76, 1471, 4768, 0.37),
		blow(0.258, 0.149, 0.85, 2438, 229), ticks(0.24, 0.093, 0.53, 2187, 7), sweep(0.301, 0.117, 0.71, 1730, 511, 0.21)]).merged({rate = 22050, drive = 1.38, loud = 0.93})
	r.line_flick = mix([sweep(0, 0.061, 1.19, 1140, 4321, 0.61), blow(0.024, 0.064, 1.04, 2531, 414), ticks(0.028, 0.039, 0.41, 2677, 4)]).merged({rate = 22050, drive = 1.25, loud = 0.93})
	r.ink_key = mix([blow(0, 0.079, 0.92, 2247, 316), steel(0.002, 0.51, 1141), blow(0.059, 0.089, 1.18, 4889, 554),
		ring(0.069, 0.097, 0.47, 2297), ticks(0.081, 0.056, 0.53, 1635, 4), blow(0.108, 0.072, 0.63, 1689, 211)]).merged({rate = 22050, drive = 1.39, loud = 0.93})
	r.money_dust = mix([sweep(0, 0.118, 1.04, 2411, 679, 0.17), ticks(0, 0.103, 0.83, 1593, 9), blow(0.017, 0.068, 0.72, 3340, 287),
		ticks(0.074, 0.159, 0.72, 2140, 13), sweep(0.061, 0.134, 0.64, 3183, 1331, 0.29), ticks(0.177, 0.123, 0.49, 1164, 6)]).merged({rate = 22050, drive = 1.36, loud = 0.93})

static func left_alone(r: Dictionary) -> void:
	r.host_gone = mix([steel(0, 0.76, 1867), blow(0.016, 0.082, 0.89, 3881, 457), steel(0.174, 0.71, 854),
		{t = [[0.174, 0.361, 0.31, 879, 263, 0.024, 8]]}, sweep(0.214, 0.42, 0.87, 1482, 378, 0.15)]).merged({rate = 22050, drive = 1.44, loud = 0.93})
	r.coat_release = mix([sweep(0, 0.078, 1.03, 661, 2612, 0.58), ticks(0.016, 0.084, 0.9, 1819, 9), blow(0.061, 0.143, 1.17, 1734, 147),
		sweep(0.081, 0.176, 1.21, 762, 3172, 0.38), steel(0.094, 0.42, 1647), sweep(0.119, 0.311, 0.91, 2356, 293, 0.13),
		ticks(0.151, 0.091, 0.53, 947, 6)]).merged({rate = 22050, drive = 1.73, loud = 0.93})

static func fading_kicks(r: Dictionary) -> void:
	r.rope_kick = mix([sweep(0, 0.107, 1.09, 1532, 321, 0.51), {t = [[0.011, 0.119, 0.53, 375, 163, 0.05, 5]]}, ticks(0.037, 0.12, 0.73, 811, 7)]).merged({rate = 22050, drive = 1.59, loud = 0.93})

static func after_death(r: Dictionary) -> void:
	r.cramp_drag = mix([sweep(0, 0.292, 1.13, 373, 1829, 0.67), sweep(0.135, 0.369, 1.23, 1891, 292, 0.11), ticks(0.022, 0.31, 0.78, 1641, 13),
		blow(0.118, 0.108, 0.62, 1292, 147), ticks(0.29, 0.207, 0.76, 756, 7)]).merged({rate = 22050, drive = 1.58, loud = 0.93})
	r.last_knock = mix([blow(0, 0.119, 1.12, 1129, 142), sweep(0.002, 0.16, 1.09, 483, 93, 0.12), ticks(0.016, 0.073, 0.53, 1303, 3),
		sweep(0.052, 0.127, 0.68, 2110, 371, 0.18)]).merged({rate = 22050, drive = 1.81, loud = 0.93})

static func fights_hand(r: Dictionary) -> void:
	r.throat_push = take("hurt", mix([{v = [[0, 0.273, 1.14, 83, 157, 0.64, 0.37, 0.34]]}, sweep(0, 0.163, 0.91, 637, 1332, 0.37), {v = [[0.158, 0.347, 1.09, 149, 62, 0.79, 0.53, 0.23]]},
		sweep(0.183, 0.284, 1.04, 2311, 571, 0.18), blow(0.21, 0.142, 0.81, 1241, 162), sweep(0.302, 0.24, 0.81, 1204, 238, 0.15)]), 0.27)
	r.held_heel = mix([blow(0, 0.108, 0.94, 1395, 182), sweep(0.008, 0.149, 0.82, 591, 2413, 0.62), ticks(0.017, 0.133, 0.61, 771, 9),
		sweep(0.088, 0.218, 1.08, 1316, 192, 0.26), ticks(0.124, 0.126, 0.59, 1626, 9)]).merged({rate = 22050, drive = 1.69, loud = 0.93})

static func wager(r: Dictionary) -> void:
	r.bet_hand = mix([blow(0, 0.151, 1.21, 2183, 121), ticks(0.021, 0.29, 1.12, 1264, 29), sweep(0.023, 0.254, 1.1, 901, 153, 0.17),
		{t = [[0.121, 0.14, 0.38, 145, 433, 0.07, 9]]}, ticks(0.136, 0.13, 0.77, 1977, 7)]).merged({rate = 22050, drive = 1.74, loud = 0.93})
	r.cold_grip = mix([blow(0, 0.181, 1.23, 1171, 137), sweep(0.04, 0.18, 1.06, 1248, 267, 0.16), {t = [[0.07, 0.108, 0.41, 144, 72, 0.04, 7]]},
		ticks(0.11, 0.092, 0.67, 617, 7)]).merged({rate = 22050, drive = 2.19, loud = 0.93})
	r.stake_down = mix([sweep(0, 0.13, 1.1, 716, 5342, 0.66), ticks(0.041, 0.211, 0.91, 3819, 21), steel(0.073, 0.36, 2552),
		steel(0.098, 0.26, 2114), ticks(0.131, 0.226, 0.8, 2352, 9), sweep(0.154, 0.35, 1.03, 2138, 107, 0.23),
		blow(0.217, 0.374, 1.24, 1266, 69), ticks(0.245, 0.52, 0.91, 1078, 25)]).merged({rate = 22050, drive = 1.69, loud = 0.93})
	r.bet_risk = mix([ticks(0, 0.106, 1.09, 2313, 6), blow(0.011, 0.079, 0.86, 2149, 335), sweep(0.042, 0.176, 1.05, 1071, 2703, 0.79),
		ticks(0.119, 0.133, 0.97, 3724, 9)]).merged({rate = 22050, drive = 1.59, loud = 0.93})
	r.lost_hand = mix([blow(0, 0.232, 1.42, 3231, 84), blow(0.034, 0.283, 0.84, 1239, 53), sweep(0.002, 0.272, 0.94, 153, 2479, 0.73),
		ticks(0.024, 0.347, 1.25, 1357, 23), ticks(0.087, 0.277, 0.88, 2431, 11)]).merged({rate = 22050, drive = 1.92, loud = 0.93})
	r.mock_coins = mix([ticks(0, 0.177, 0.93, 4221, 6), steel(0.024, 0.37, 2712), steel(0.071, 0.312, 1195),
		ticks(0.219, 0.179, 1.02, 2876, 8), steel(0.229, 0.47, 2413), steel(0.312, 0.34, 1726),
		sweep(0.337, 0.21, 0.71, 3127, 719, 0.09), ticks(0.45, 0.139, 0.81, 3157, 7), steel(0.456, 0.33, 2048),
		steel(0.51, 0.27, 2947)]).merged({rate = 22050, drive = 1.58, loud = 0.93})
	r.bet_lost = mix([sweep(0, 0.25, 1.12, 871, 149, 0.58), blow(0.079, 0.423, 1.67, 1671, 61), blow(0.097, 0.276, 1.02, 3416, 131),
		steel(0.131, 0.42, 551), ticks(0.103, 0.51, 1.1, 921, 27), ring(0.12, 0.41, 0.97, 132),
		sweep(0.171, 0.563, 0.91, 535, 69, 0.15)]).merged({rate = 22050, drive = 2.01, loud = 0.93})
	r.stone_up = mix([blow(0, 0.273, 1.17, 1832, 131), sweep(0.014, 0.33, 1.27, 216, 731, 0.63), ticks(0.036, 0.416, 0.97, 815, 26),
		ticks(0.182, 0.294, 0.78, 1793, 8), ring(0.086, 0.31, 0.65, 143)]).merged({rate = 22050, drive = 1.91, loud = 0.93})
	r.wager_split = mix([sweep(0, 0.512, 1.15, 184, 1792, 0.8), ticks(0, 0.244, 0.76, 862, 16), ticks(0.138, 0.255, 0.8, 1544, 18),
		ticks(0.253, 0.243, 0.91, 2149, 19), blow(0.358, 0.105, 0.86, 2703, 209), ticks(0.371, 0.248, 1.09, 2615, 21),
		{t = [[0.248, 0.242, 0.26, 351, 926, 0.17, 4]]}]).merged({rate = 22050, drive = 2.1, loud = 0.93})
	r.bet_won = mix([blow(0, 0.383, 1.52, 5311, 119), blow(0.029, 0.523, 1.39, 1513, 61), steel(0.034, 0.714, 917),
		ring(0.017, 0.48, 0.63, 167), sweep(0, 0.54, 1.2, 2249, 251, 0.12), ticks(0.027, 0.67, 1.26, 1921, 39),
		ticks(0.094, 0.51, 0.82, 3516, 19)]).merged({rate = 22050, drive = 2.22, loud = 0.93})
	r.bet_slabs = mix([blow(0, 0.304, 1.33, 1871, 91), ticks(0.033, 0.277, 0.89, 1751, 13), ring(0.005, 0.236, 0.57, 184),
		blow(0.113, 0.394, 1.58, 1594, 61), ring(0.146, 0.29, 0.72, 132), blow(0.13, 0.169, 0.86, 2131, 123),
		ticks(0.193, 0.52, 1.1, 1237, 27)]).merged({rate = 22050, drive = 1.98, loud = 0.93})
	r.wad_catch = mix([blow(0, 0.116, 1.24, 2821, 128), sweep(0, 0.146, 1.27, 2971, 379, 0.12), sweep(0.049, 0.151, 0.73, 1501, 3848, 0.72),
		ticks(0.009, 0.165, 0.89, 3362, 16), blow(0.056, 0.124, 1.03, 1271, 103), ticks(0.102, 0.16, 0.71, 1375, 7)]).merged({rate = 22050, drive = 1.83, loud = 0.93})

static func the_train(r: Dictionary) -> void:
	r.red_bell = mix([steel(0, 0.8, 1580), blow(0.002, 0.067, 0.67, 2823, 270), ring(0, 0.435, 0.96, 809),
		ring(0.002, 0.41, 0.63, 1266), ring(0.004, 0.317, 0.46, 2246), steel(0.034, 0.33, 1714),
		ring(0.041, 0.38, 0.58, 831)]).merged({rate = 22050, drive = 1.5, loud = 0.93})
	r.track_sings = mix([{t = [[0, 1.5, 0.56, 702, 706, 0.05, 0.02]]}, {t = [[0, 1.5, 0.37, 719, 711, 0.07, 0.02]]}, {t = [[0, 1.5, 0.31, 1181, 1176, 0.05, 0.02]]},
		{n = [[0, 1.5, 1, 2300, 2300, 540, 0.05, 0.04]]}, ticks(0.07, 1.32, 0.14, 1340, 14)]).merged({rate = 22050, drive = 1.4, loud = 0.93, sustain = true, broken = true})
	r.rail_gate = mix([blow(0, 0.15, 1.1, 2111, 89), ticks(0.04, 0.81, 0.59, 891, 24, 0.22), sweep(0.01, 0.96, 1.06, 177, 1924, 0.72),
		{t = [[0.08, 0.8, 0.38, 103, 321, 0.08, 0.63]]}, blow(0.91, 0.27, 1.4, 2626, 93), steel(0.923, 0.85, 913),
		ring(0.935, 0.34, 0.64, 255)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.yard_horn = mix([{t = [[0, 0.54, 0.85, 305, 244, 0.039, 0.62]]}, {t = [[0.065, 0.45, 0.67, 462, 353, 0.142, 1.3]]}, {t = [[0.44, 0.87, 0.71, 248, 196, 0.11, 0.76]]},
		{t = [[0.46, 0.97, 0.58, 487, 408, 0.13, 0.97]]}, sweep(0, 1.47, 1.17, 2734, 272, 0.29), {v = [[0, 1.19, 0.61, 166, 125, 0.47, 0.23, 0.57]]}]).merged({rate = 22050, drive = 1.73, loud = 0.93})
	r.heavy_train = mix([{n = [[0, 1.85, 1.34, 137, 198, 26, 0.05, 0.04]]}, {n = [[0.006, 1.85, 0.73, 593, 589, 85, 0.12, 0.07]]}, {n = [[0, 1.84, 0.39, 3115, 1623, 814, 0.16, 0.07]]},
		{t = [[0, 1.85, 0.52, 62, 61, 0.06, 0.02]]}, ticks(0, 1.81, 0.48, 761, 71), ticks(0.046, 1.8, 0.42, 344, 14, 0.12)]).merged({rate = 22050, drive = 1.97, loud = 0.93, sustain = true, broken = true})
	r.car_whispers = mix([{v = [[0, 2.78, 0.93, 141, 79, 0.77, 0.8, 0.19]]}, {v = [[0.01, 2.31, 1, 105, 169, 0.63, 0.48, 0.31]]}, {v = [[0.45, 2.7, 0.83, 192, 119, 0.52, 0.73, 0.26]]},
		sweep(0, 3.15, 1.13, 461, 1958, 0.39), {v = [[0.7, 2.2, 0.7, 117, 172, 0.7, 0.28, 0.12]]}, sweep(0.64, 2.29, 0.91, 2731, 425, 0.72)]).merged({rate = 22050, drive = 1.45, loud = 0.93})
	r.axle_pair = mix([blow(0, 0.074, 1, 2873, 97), steel(0.001, 0.93, 1643), ring(0.002, 0.108, 0.6, 373),
		blow(0.051, 0.098, 1.14, 3438, 121), steel(0.053, 0.86, 941), ring(0.058, 0.153, 0.79, 259)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.cowcatcher = take("gore", mix([blow(0, 0.15, 1.33, 1924, 71), sweep(0.007, 0.13, 1.17, 2056, 242, 0.15), blow(0.019, 0.133, 0.97, 974, 143),
		ticks(0.011, 0.14, 0.84, 714, 10)]), 0.63)
	r.car_scrape = mix([blow(0, 0.158, 1.25, 1863, 127), ticks(0.024, 0.309, 0.73, 682, 13), sweep(0.025, 0.31, 1.18, 2243, 246, 0.18),
		ring(0.088, 0.168, 0.53, 446)]).merged({rate = 22050, drive = 1.92, loud = 0.93})
	r.train_blow = take("collision", mix([blow(0, 0.351, 1.68, 4512, 54), blow(0.026, 0.374, 1.4, 1571, 87), ticks(0.04, 0.45, 1, 818, 23),
		sweep(0.02, 0.653, 0.89, 2607, 143, 0.17), {t = [[0.077, 2.69, 0.155, 3572, 3381, 0.11, 1.21]]}, sweep(0.092, 1.8, 0.37, 2233, 303, 0.07)]), 0.41)
	r.train_coat = mix([blow(0, 0.25, 1.28, 1440, 98), sweep(0, 0.297, 1.2, 718, 2744, 0.53), sweep(0.13, 0.43, 0.96, 1935, 216, 0.21),
		ticks(0.015, 0.259, 1.08, 1156, 23)]).merged({rate = 22050, drive = 1.83, loud = 0.93})

static func breakaway(r: Dictionary) -> void:
	r.bedrock = mix([blow(0, 0.38, 1.83, 2687, 59), blow(0.009, 0.26, 1.61, 5061, 117), ticks(0.002, 0.144, 1, 1629, 7),
		sweep(0.018, 0.379, 1.02, 605, 82, 0.08), ring(0.024, 0.41, 0.65, 105)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.ice_line = mix([{n = [[0, 0.073, 1.41, 8150, 1650, 712, 0.0001, 64]]}, ring(0, 0.11, 0.63, 1729), ticks(0.003, 0.081, 1, 3017, 4, 0.95),
		sweep(0.008, 0.13, 0.69, 3998, 501, 0.14), blow(0.013, 0.063, 0.61, 2035, 127)]).merged({rate = 22050, drive = 1.93, loud = 0.93})
	r.get_clear = mix([sweep(0, 3.55, 0.95, 166, 2993, 0.88), sweep(0.05, 3.51, 0.89, 79, 395, 0.81), {t = [[0, 3.5, 0.81, 65, 208, 2.55, 0.21]]},
		{t = [[0.39, 3.17, 0.44, 160, 613, 2.5, 0.08]]}, ticks(1.85, 1.66, 0.4, 981, 27), ticks(3, 0.56, 0.55, 649, 12)]).merged({rate = 22050, drive = 1.59, loud = 0.93})
	r.tower_rip = mix([blow(0, 0.46, 1.52, 2649, 52), ring(0.011, 0.71, 0.86, 176), sweep(0, 2.28, 1.8, 4725, 79, 0.13),
		sweep(0.12, 2.05, 1.53, 1543, 60, 0.17), {t = [[0.03, 1.91, 0.81, 1396, 74, 0.09, 1.38]]}, {t = [[0.05, 1.53, 0.74, 542, 48, 0.14, 1.42]]},
		ticks(0, 1.46, 0.75, 994, 36)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.break_row = mix([blow(0, 0.15, 1.22, 2401, 119), ticks(0.01, 0.29, 0.93, 2572, 9), sweep(0.02, 0.39, 0.61, 1243, 112, 0.23),
		blow(1.41, 0.63, 0.84, 537, 63), ticks(1.47, 0.51, 0.5, 447, 6)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.walk_apart = mix([sweep(0, 2.91, 0.92, 560, 97, 0.36), {t = [[0, 2.72, 0.71, 304, 51, 0.61, 1.6]]}, {t = [[0.097, 2.2, 0.45, 539, 176, 0.64, 2]]},
		ticks(0.15, 1.77, 0.48, 626, 13)]).merged({rate = 22050, drive = 1.59, loud = 0.93})
	r.close_in = mix([sweep(0, 2.15, 0.91, 113, 857, 0.64), {t = [[0, 1.93, 0.48, 94, 237, 0.48, 0.91]]}, ticks(0.19, 1.24, 0.58, 539, 16),
		ring(0.46, 1.18, 0.52, 148), ring(0.54, 1.12, 0.44, 296)]).merged({rate = 22050, drive = 1.66, loud = 0.93})
	r.edge_grind = mix([sweep(0, 0.61, 1.3, 3012, 279, 0.19), ticks(0.008, 0.51, 1, 1981, 23), blow(0.04, 0.35, 1.12, 1376, 92),
		ticks(0.19, 0.77, 0.58, 2495, 12)]).merged({rate = 22050, drive = 1.95, loud = 0.93})
	r.chasm_air = mix([{n = [[0, 2.1, 1.06, 577, 687, 111, 0.12, 0.17]]}, {t = [[0.03, 2, 0.32, 274, 263, 0.13, 0.27]]}, {t = [[0.09, 2, 0.18, 399, 414, 0.18, 0.15]]},
		sweep(0.1, 1.9, 0.7, 146, 861, 0.6)]).merged({rate = 22050, drive = 1.46, loud = 0.93, sustain = true, broken = true})
	r.rift_push = mix([blow(0, 0.222, 1.21, 1184, 93), sweep(0.021, 0.297, 1.3, 1264, 298, 0.23), {v = [[0.01, 0.36, 0.86, 133, 94, 0.74, 0.36, 0.23]]},
		ticks(0.037, 0.34, 0.64, 2197, 11)]).merged({rate = 22050, drive = 1.9, loud = 0.93})
	r.rift_heel = mix([blow(0, 0.204, 1.1, 3564, 98), blow(0.07, 0.28, 1.34, 1591, 72), ticks(0.011, 0.31, 0.87, 1994, 12),
		ticks(0.18, 0.47, 0.69, 2581, 8), sweep(0.088, 0.29, 0.77, 1671, 513, 0.26)]).merged({rate = 22050, drive = 2.1, loud = 0.93})
	r.other_side = mix([{v = [[0, 0.47, 1.42, 193, 89, 0.47, 0.45, 0.52]]}, blow(0.016, 0.2, 0.84, 970, 107), sweep(0.036, 0.31, 0.79, 1392, 346, 0.3)]).merged({rate = 22050, drive = 1.95, loud = 0.93})
	r.missed_side = mix([{v = [[0, 1.73, 1.34, 305, 61, 0.27, 0.68, 0.54]]}, {v = [[0.03, 1.38, 0.72, 373, 74, 0.33, 0.45, 0.37]]}, sweep(0.05, 1.61, 0.8, 2027, 226, 0.3)]).merged({rate = 22050, drive = 1.66, loud = 0.93})
	r.pipe_nails = mix([ring(0, 0.35, 0.91, 529), ring(0.034, 0.42, 0.74, 233), ticks(0.001, 0.163, 0.97, 3012, 5),
		sweep(0.08, 0.43, 1.06, 1853, 241, 0.42)]).merged({rate = 22050, drive = 1.73, loud = 0.93})
	r.last_swing = mix([sweep(0, 3.58, 1.2, 61, 374, 0.75), {t = [[0.02, 3.49, 0.94, 43, 88, 1.1, 0.23]]}, {t = [[0.11, 3.24, 0.49, 84, 237, 1.5, 0.48]]},
		ticks(0.56, 2.91, 0.52, 529, 25), sweep(1.63, 1.95, 1.03, 213, 1358, 0.69)]).merged({rate = 22050, drive = 1.6, loud = 0.93})
	r.wedged = mix([blow(0, 0.55, 1.56, 2344, 47), blow(0.028, 0.51, 1.32, 1603, 97), ring(0.01, 0.69, 0.83, 148),
		sweep(0.011, 0.8, 1.04, 2174, 112, 0.11), ticks(0.16, 1.1, 0.73, 2231, 23), ticks(0.84, 1.44, 0.37, 2629, 19),
		sweep(0.28, 2.2, 0.57, 3248, 536, 0.26)]).merged({rate = 22050, drive = 2.1, loud = 0.93})

static func needlework(r: Dictionary) -> void:
	r.pin_tip = mix([blow(0, 0.11, 1, 4143, 197), steel(0.001, 1, 2404), ticks(0.006, 0.15, 0.81, 2406, 6),
		ring(0.01, 0.56, 0.63, 1634)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.hem_rip = mix([blow(0, 0.22, 1, 1713, 94), sweep(0, 1.3, 1.12, 333, 4146, 0.57), sweep(0.3, 1.13, 0.94, 1832, 172, 0.3),
		ticks(0.13, 1.24, 1, 1125, 67, 0.9), ticks(0.65, 0.76, 0.83, 482, 16)]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.pin_hum = mix([{v = [[0, 0.62, 1.16, 96, 135, 0.08, 0.14, 0.21]]}, {v = [[0.43, 0.61, 1.02, 141, 89, 0.14, 0.17, 0.17]]}, sweep(0.04, 0.89, 0.34, 3154, 1325, 0.43),
		ticks(0.05, 0.17, 0.26, 3197, 4), steel(0.66, 0.19, 2466)]).merged({rate = 22050, drive = 1.66, loud = 0.93})
	r.spool_turn = mix([ring(0, 0.17, 0.63, 526), ticks(0.012, 0.23, 0.74, 1153, 6, 0.2), ticks(0.24, 0.52, 0.78, 1434, 31, 0.17),
		sweep(0, 0.83, 0.94, 375, 3812, 0.41), {t = [[0, 0.75, 0.44, 162, 653, 0.14, 0.49]]}]).merged({rate = 22050, drive = 1.87, loud = 0.93})
	r.lockstitch = mix([steel(0, 0.96, 1713), blow(0.001, 0.042, 1.2, 3187, 184), sweep(0.003, 0.043, 0.64, 3722, 781, 0.42),
		steel(0.025, 0.84, 946), ring(0.024, 0.045, 0.67, 479)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.stitch_taut = mix([sweep(0, 0.097, 1.2, 728, 7102, 0.61), blow(0.075, 0.11, 1.06, 4821, 172), ring(0.078, 0.31, 0.7, 709),
		{t = [[0.078, 0.275, 0.47, 672, 420, 0.001, 15]]}]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.shrink = mix([sweep(0, 0.57, 1.33, 5960, 184, 0.28), {t = [[0.01, 0.53, 0.64, 919, 55, 0.04, 1.3]]}, ticks(0.02, 0.37, 0.7, 1574, 12),
		blow(0.44, 0.17, 0.92, 713, 57)]).merged({rate = 22050, drive = 1.68, loud = 0.93})
	r.regrow = mix([sweep(0, 0.56, 1.2, 134, 4290, 0.64), {t = [[0, 0.52, 0.54, 71, 873, 0.06, 1.15]]}, ticks(0.07, 0.4, 0.69, 834, 10),
		blow(0.32, 0.15, 0.74, 1877, 107), blow(0.46, 0.22, 0.88, 2742, 95)]).merged({rate = 22050, drive = 1.73, loud = 0.93})
	r.dust_stride = mix([blow(0, 0.34, 1.41, 1219, 59), blow(0.052, 0.26, 0.92, 748, 94), sweep(0.02, 0.67, 0.89, 2263, 391, 0.28),
		ticks(0.053, 0.62, 0.69, 1420, 15)]).merged({rate = 22050, drive = 1.96, loud = 0.93})
	r.needle_flight = mix([sweep(0, 0.46, 1.11, 573, 3893, 0.58), {t = [[0.012, 0.44, 0.53, 839, 2618, 0.19, 2]]}, steel(0.07, 0.47, 1286)]).merged({rate = 22050, drive = 1.78, loud = 0.93})
	r.needle_stone = mix([blow(0, 0.25, 1.2, 2761, 89), steel(0.001, 0.93, 1832), ring(0.001, 1.08, 0.69, 1103),
		ring(0.012, 0.95, 0.53, 1816), ticks(0.017, 0.34, 0.51, 2437, 10)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.tape_out = mix([steel(0, 0.79, 1252), ticks(0.012, 0.65, 1, 2134, 42, 0.22), sweep(0, 0.74, 0.97, 391, 3267, 0.44),
		ring(0.065, 0.42, 0.37, 859)]).merged({rate = 22050, drive = 1.78, loud = 0.93})
	r.tape_whip = mix([sweep(0, 0.38, 1.2, 674, 6460, 0.73), steel(0.28, 1, 1876), blow(0.285, 0.11, 1.21, 5161, 117),
		sweep(0.3, 0.27, 0.73, 2481, 237, 0.28)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.sole_flex = mix([sweep(0, 0.83, 0.93, 391, 1956, 0.42), {t = [[0.05, 0.49, 0.48, 114, 361, 0.14, 1.7]]}, ticks(0.07, 0.51, 0.93, 729, 34, 0.86),
		sweep(0.42, 0.39, 0.96, 1733, 134, 0.56)]).merged({rate = 22050, drive = 1.73, loud = 0.93})
	r.sole_clap = mix([blow(0, 0.45, 1.62, 3334, 56), blow(0.015, 0.28, 1.08, 5376, 103), blow(0.066, 0.37, 0.85, 926, 76),
		sweep(0.012, 0.59, 1.16, 2741, 134, 0.17), ticks(0.117, 0.54, 0.52, 1274, 13)]).merged({rate = 22050, drive = 2.12, loud = 0.93})
	r.glass_bell = mix([ring(0, 1.24, 1, 477), ring(0.003, 0.85, 0.65, 1375), ring(0.002, 0.77, 0.31, 2241),
		sweep(0.01, 0.49, 0.7, 1746, 469, 0.31)]).merged({rate = 22050, drive = 1.6, loud = 0.93})
	r.glass_seal = mix([blow(0, 0.24, 0.96, 1588, 94), ring(0.002, 0.73, 1.1, 648), ring(0.003, 0.62, 0.58, 1439),
		sweep(0.018, 0.41, 0.95, 1187, 194, 0.34)]).merged({rate = 22050, drive = 1.84, loud = 0.93})
	r.glass_flaw = mix([blow(0, 0.073, 0.92, 6191, 292), ticks(0.002, 0.1, 1, 3338, 6), ring(0, 0.28, 0.7, 2251),
		ring(0.03, 0.16, 0.61, 4809)]).merged({rate = 22050, drive = 1.96, loud = 0.93})
	r.bell_burst = mix([blow(0, 0.213, 1.19, 4438, 123), ring(0, 0.39, 1, 687), ticks(0.003, 0.45, 1.1, 3213, 27),
		ticks(0.064, 0.83, 0.91, 4911, 23), sweep(0, 0.52, 0.83, 7373, 983, 0.19), ticks(0.32, 0.64, 0.76, 1876, 14)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.red_cord = mix([blow(0, 0.12, 1.01, 4354, 103), ring(0.006, 0.85, 1.05, 135), ring(0.008, 0.63, 0.76, 291),
		{t = [[0.007, 0.73, 0.75, 247, 68, 0.007, 5]]}, sweep(0.013, 0.33, 1.02, 3153, 272, 0.12)]).merged({rate = 22050, drive = 1.99, loud = 0.93})
	r.floor_cannon = take("gun_revolver", mix([blow(0, 0.44, 1.42, 3879, 47), blow(0.018, 0.39, 1.1, 1274, 88), sweep(0.016, 0.83, 1.24, 3127, 126, 0.16),
		ticks(0.083, 0.46, 0.69, 916, 15), blow(0.21, 0.4, 0.51, 1124, 64)]), 0.58)
	r.table_roof = mix([blow(0, 0.18, 1.34, 2713, 135), ticks(0.003, 0.24, 1.02, 1282, 11), sweep(0.022, 0.39, 0.9, 1723, 264, 0.25),
		blow(0.18, 0.22, 0.72, 1826, 92), ticks(0.22, 0.49, 0.76, 1992, 10)]).merged({rate = 22050, drive = 2, loud = 0.93})

static func the_collector(r: Dictionary) -> void:
	r.lower_knock = mix([blow(0, 0.19, 1.3, 1841, 86), ring(0.004, 0.29, 0.54, 264), blow(0.076, 0.47, 0.51, 791, 64),
		sweep(0.08, 0.86, 0.69, 497, 112, 0.16), ring(0.123, 0.57, 0.32, 131)]).merged({rate = 22050, drive = 1.9, loud = 0.93})
	r.old_stair = mix([sweep(0, 1.94, 1.3, 333, 1059, 0.62), ticks(0, 1.78, 0.79, 834, 40, 0.91), sweep(0.72, 1.83, 0.88, 621, 2457, 0.48),
		blow(1.93, 0.27, 1, 927, 99)]).merged({rate = 22050, drive = 1.68, loud = 0.93})
	r.book_heel = mix([steel(0, 0.8, 1783), blow(0, 0.13, 1.11, 2719, 138), ring(0, 0.33, 0.76, 515),
		ticks(0.084, 0.16, 0.61, 1655, 3), sweep(0.22, 0.43, 1.11, 3926, 351, 0.53)]).merged({rate = 22050, drive = 1.87, loud = 0.93})
	r.shut_stair = mix([blow(0, 0.31, 1.44, 1973, 69), blow(0.052, 0.36, 0.96, 1247, 111), sweep(0.073, 1.2, 1.13, 631, 64, 0.14),
		blow(0.22, 0.6, 0.54, 549, 47), ticks(0.07, 0.52, 0.54, 1284, 13)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.sleeve_pull = mix([sweep(0, 0.48, 1.02, 1176, 4331, 0.51), blow(0.093, 0.11, 0.58, 2376, 167), ticks(0.14, 0.36, 0.89, 1752, 5),
		{v = [[0.21, 0.77, 0.83, 83, 139, 0.89, 0.44, 0.13]]}, sweep(0.27, 0.66, 0.98, 349, 2189, 0.63)]).merged({rate = 22050, drive = 1.72, loud = 0.93})
	r.entered_debt = mix([sweep(0, 0.63, 1.21, 343, 3946, 0.52), {v = [[0, 0.49, 0.63, 86, 166, 0.83, 0.39, 0.12]]}, ticks(0.49, 0.37, 0.79, 2862, 19),
		sweep(0.51, 0.37, 0.71, 4577, 1309, 0.44), blow(1.01, 0.21, 1.28, 2971, 101), ticks(1.03, 0.1, 0.63, 2324, 6)]).merged({rate = 22050, drive = 1.86, loud = 0.93})
	r.felt_hit = mix([blow(0, 0.11, 1.24, 1357, 102), sweep(0, 0.17, 1.1, 2149, 266, 0.16), ticks(0.008, 0.08, 0.49, 941, 5)]).merged({rate = 22050, drive = 1.97, loud = 0.93})
	r.coat_rim = mix([sweep(0, 0.79, 1.2, 2413, 492, 0.29), steel(0.21, 0.64, 1843), steel(0.27, 0.6, 1254),
		ring(0.38, 0.46, 0.44, 678), ticks(0.52, 0.57, 0.51, 1748, 4)]).merged({rate = 22050, drive = 1.69, loud = 0.93})
	r.coat_slips = mix([sweep(0, 0.38, 1.2, 493, 3024, 0.58), sweep(0.27, 0.41, 1.1, 2194, 312, 0.29), steel(0.34, 0.37, 1422)]).merged({rate = 22050, drive = 1.9, loud = 0.93})
	r.coat_falls = mix([sweep(0, 0.5, 1.1, 2337, 417, 0.21), sweep(0.29, 0.57, 0.91, 1412, 266, 0.38), sweep(0.68, 0.49, 0.82, 2547, 377, 0.21),
		sweep(0.97, 0.82, 0.74, 1764, 194, 0.37), sweep(1.46, 0.7, 0.67, 1367, 225, 0.26), sweep(0, 2.32, 0.9, 414, 1751, 0.51)]).merged({rate = 22050, drive = 1.77, loud = 0.93})
	r.lamp_tick = mix([steel(0, 0.63, 2448), ring(0.002, 0.092, 0.45, 1364), blow(0.003, 0.076, 0.34, 1847, 372)]).merged({rate = 22050, drive = 1.48, loud = 0.93})

static func chambers(r: Dictionary) -> void:
	r.muscle_beat = mix([{t = [[0, 0.31, 1.2, 149, 47, 0.017, 14]]}, blow(0.02, 0.19, 0.83, 1332, 72), sweep(0, 0.231, 0.96, 474, 172, 0.36),
		ticks(0.052, 0.091, 0.6, 729, 5)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.valve_beat = take("gore", mix([blow(0, 0.19, 1.04, 1642, 93), sweep(0.006, 0.19, 1.12, 1051, 237, 0.2), ticks(0.007, 0.09, 0.67, 1067, 6)]), 0.29)
	r.wall_lung = mix([sweep(0, 2.37, 1.03, 137, 971, 0.54), {n = [[0.14, 2.31, 0.71, 1016, 1993, 252, 0.94, 1.5]]}, sweep(2.52, 2.91, 1.2, 1074, 118, 0.31),
		{n = [[2.52, 2.9, 0.88, 241, 81, 29, 0.56, 1.2]]}]).merged({rate = 22050, drive = 1.32, loud = 0.93, sustain = true, broken = true})
	r.lip_flutter = mix([ticks(0, 0.41, 0.98, 859, 14, 0.3), sweep(0, 0.422, 0.93, 391, 2173, 0.74), {v = [[0.01, 0.39, 0.94, 74, 184, 0.62, 0.51, 0.31]]}]).merged({rate = 22050, drive = 1.75, loud = 0.93})
	r.gum_smack = take("gore", mix([blow(0, 0.11, 1.3, 3163, 117), steel(0.002, 0.74, 1621), blow(0.017, 0.124, 1.21, 1829, 169),
		ticks(0.02, 0.142, 1.01, 1581, 13), sweep(0.023, 0.16, 0.74, 1828, 319, 0.13)]), 0.46)
	r.gape_hurt = take("gore", mix([{v = [[0, 0.56, 1.28, 263, 107, 0.4, 0.78, 0.54]]}, sweep(0.02, 0.36, 1.04, 618, 2431, 0.26), ticks(0.03, 0.13, 0.83, 983, 10)]), 0.31)
	r.gape_yawn = mix([{v = [[0, 0.94, 1.04, 67, 119, 0.55, 0.53, 0.26]]}, sweep(0, 0.79, 1.14, 1236, 162, 0.52), ticks(0.05, 0.32, 0.64, 828, 7)]).merged({rate = 22050, drive = 1.65, loud = 0.93})
	r.gut_chews = take("gore", mix([blow(0, 0.19, 1.14, 3174, 99), ticks(0.01, 0.24, 1, 1273, 17), {v = [[0.21, 0.43, 0.96, 123, 62, 0.37, 0.44, 0.45]]},
		sweep(0.28, 0.23, 0.71, 914, 134, 0.26), blow(0.376, 0.14, 0.77, 887, 72)]), 0.57)
	r.wall_pulp = take("gore", mix([blow(0, 0.118, 1.16, 2149, 109), sweep(0.001, 0.17, 1.1, 1643, 179, 0.15), ticks(0.014, 0.09, 0.89, 947, 8)]), 0.51)
	r.knit_wall = mix([sweep(0, 0.15, 1.25, 430, 1976, 0.72), ticks(0.038, 0.117, 0.78, 1065, 8), blow(0.134, 0.053, 0.86, 1373, 167)]).merged({rate = 22050, drive = 1.69, loud = 0.93})
	r.muscle_step = mix([blow(0, 0.146, 0.91, 841, 98), ticks(0.016, 0.114, 0.63, 957, 10), sweep(0.018, 0.198, 0.94, 1342, 207, 0.25),
		sweep(0.13, 0.12, 0.51, 604, 1524, 0.67)]).merged({rate = 22050, drive = 1.74, loud = 0.93})
	r.blood_jet = take("gore", mix([sweep(0, 0.42, 1.2, 3143, 319, 0.22), ticks(0.019, 0.32, 0.98, 1391, 20)]), 0.37)
	r.organ_cry = mix([{v = [[0, 1.86, 1.27, 78, 123, 0.31, 0.51, 0.52]]}, {v = [[0.067, 1.61, 1.03, 157, 53, 0.46, 0.69, 0.24]]}, sweep(0, 2.09, 1.1, 1774, 159, 0.31),
		ticks(0.04, 0.38, 0.78, 974, 16)]).merged({rate = 22050, drive = 1.79, loud = 0.93})
	r.last_spasm = mix([blow(0, 0.35, 1.51, 1172, 54), blow(0.215, 0.33, 1.06, 863, 67), blow(0.51, 0.44, 1.38, 1541, 48),
		ticks(0.44, 1.87, 0.93, 814, 52), sweep(0.52, 2.06, 1.3, 218, 2729, 0.74), {v = [[0.42, 2.03, 1.24, 57, 157, 0.41, 0.42, 0.63]]},
		blow(2.31, 0.284, 1.21, 1638, 68)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.empty_lung = mix([sweep(0, 4.21, 1.21, 3139, 134, 0.12), sweep(0.057, 3.89, 1.1, 548, 71, 0.28), {v = [[0.03, 2.78, 1.18, 147, 51, 0.79, 0.39, 0.22]]},
		ticks(0.002, 0.37, 0.96, 1423, 19), ticks(1.29, 0.74, 0.47, 1018, 7)]).merged({rate = 22050, drive = 1.67, loud = 0.93})

static func yew_tree(r: Dictionary) -> void:
	r.damp_boot = mix([blow(0, 0.16, 1.18, 612, 87), ticks(0.015, 0.14, 0.79, 938, 10), sweep(0.027, 0.28, 1.03, 1871, 274, 0.31)]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.root_lift = mix([ticks(0, 1.12, 1, 637, 34), sweep(0, 1.22, 1.13, 261, 1731, 0.64), blow(0.11, 0.31, 0.97, 1334, 71),
		ticks(0.52, 0.71, 0.67, 2543, 14)]).merged({rate = 22050, drive = 1.74, loud = 0.93})
	r.root_set = mix([blow(0, 0.31, 1.21, 1487, 79), blow(0.07, 0.22, 0.88, 632, 128), ticks(0.024, 0.41, 0.79, 1573, 10),
		sweep(0.068, 0.41, 0.58, 997, 142)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.nail_tin = mix([steel(0, 1, 2162), ring(0.002, 0.17, 0.79, 683), ring(0.003, 0.21, 0.64, 1268),
		ticks(0.04, 0.122, 0.79, 2648, 4, 0.94)]).merged({rate = 22050, drive = 1.85, loud = 0.93})
	r.bough_cost = mix([ticks(0, 0.36, 0.83, 941, 15, 0.9), sweep(0, 0.37, 0.92, 1576, 391, 0.44), {t = [[0.01, 0.26, 0.31, 312, 175, 0.05, 5]]}]).merged({rate = 22050, drive = 1.62, loud = 0.93})
	r.nail_drive = mix([steel(0, 1, 2845), ring(0, 0.231, 0.88, 1556), blow(0.004, 0.09, 1.21, 1191, 146),
		ring(0.007, 0.17, 0.56, 346)]).merged({rate = 22050, drive = 1.92, loud = 0.93})
	r.nail_home = mix([steel(0, 0.85, 2166), blow(0, 0.153, 1.42, 2511, 107), ring(0.001, 0.071, 0.84, 1164),
		blow(0.034, 0.127, 0.71, 871, 193)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.wick_yew = mix([sweep(0.114, 0.51, 1.03, 481, 4736, 0.36), ticks(0.244, 0.59, 0.61, 3418, 17), {v = [[0.51, 0.43, 0.54, 442, 284, 0.53, 0.86, 0.73]]}]).merged({rate = 22050, drive = 1.71, loud = 0.93})
	r.taut_yew = mix([ticks(0.02, 0.53, 0.87, 572, 18), ring(0.091, 0.48, 0.71, 146), sweep(0.022, 0.54, 0.94, 444, 1692, 0.64),
		blow(0.39, 0.13, 0.94, 2891, 169), ring(0.401, 0.27, 0.63, 443)]).merged({rate = 22050, drive = 1.74, loud = 0.93})
	r.axe_yew = mix([blow(0, 0.241, 1.41, 2473, 71), ring(0.014, 0.35, 0.68, 254), ticks(0.031, 0.26, 0.96, 1476, 9),
		sweep(0.04, 0.62, 0.91, 3764, 632, 0.36)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.bare_yew = mix([sweep(0.12, 1.12, 1.21, 4519, 218, 0.62), ticks(0.174, 0.71, 1, 2138, 27), ticks(0.37, 1.25, 1, 844, 34),
		blow(0.66, 0.31, 0.97, 1751, 74), blow(0.93, 0.21, 0.73, 863, 142)]).merged({rate = 22050, drive = 1.78, loud = 0.93})
	r.heel_wave = mix([blow(0, 0.32, 1.5, 2824, 55), blow(0.032, 0.26, 1.2, 1281, 93), sweep(0.018, 0.73, 1.12, 1124, 53, 0.19),
		ticks(0.08, 0.69, 0.68, 2243, 19)]).merged({rate = 22050, drive = 2.1, loud = 0.93})
	r.held_air = mix([sweep(0, 0.62, 1.18, 479, 2741, 0.63), {v = [[0, 0.59, 0.68, 86, 146, 0.87, 0.23, 0.17]]}, blow(0.55, 0.097, 0.48, 871, 124)]).merged({rate = 22050, drive = 1.6, loud = 0.93})
	r.still_blast = mix([blow(0, 0.43, 1.7, 3171, 49), blow(0.018, 0.34, 1.21, 1304, 87), sweep(0.006, 0.84, 1.16, 2371, 81, 0.13),
		blow(0.189, 0.39, 0.52, 1941, 79), ticks(0.03, 0.29, 0.65, 1377, 11)]).merged({rate = 22050, drive = 2.2, loud = 0.93})
	r.rounds_in = mix([ticks(0, 0.28, 0.88, 1712, 13, 0.32), steel(0.011, 0.83, 2598), sweep(0, 0.33, 0.71, 571, 4231, 0.65),
		steel(0.302, 1, 1513), blow(0.304, 0.13, 1.21, 2544, 173)]).merged({rate = 22050, drive = 1.98, loud = 0.93})
	r.boot_ball = take("gore", mix([blow(0, 0.136, 1.32, 2113, 116), ring(0.004, 0.25, 0.73, 341), {t = [[0.002, 0.161, 0.61, 374, 108, 0.005, 16]]},
		ticks(0.011, 0.117, 0.69, 1273, 9)]), 0.5)
	r.gas_swells = mix([{n = [[0, 0.94, 1.23, 2403, 7113, 911, 0.3, 0.63]]}, sweep(0.029, 0.91, 1.12, 451, 5671, 0.73), {t = [[0.18, 0.79, 0.41, 116, 651, 0.52, 0.27]]},
		ticks(0.57, 0.36, 0.62, 816, 8)]).merged({rate = 22050, drive = 1.69, loud = 0.93})
	r.gas_skin = take("gore", mix([blow(0, 0.19, 1.47, 2746, 72), sweep(0.012, 0.48, 1.15, 4278, 196, 0.18), ticks(0.012, 0.61, 0.97, 1537, 21),
		ticks(0.16, 0.53, 0.81, 671, 11)]), 0.59)

static func speech_cues(r: Dictionary) -> void:
	r.last_word = mix([sweep(0, 0.206, 1.2, 3341, 612, 0.16), {v = [[0, 0.13, 0.71, 128, 71, 0.85, 0.37, 0.17]]}, steel(0.124, 0.51, 2591),
		blow(0.134, 0.04, 0.73, 3667, 138)]).merged({rate = 22050, drive = 1.53, loud = 0.93})
	r.heard_words = mix([{v = [[0, 0.19, 1.01, 94, 72, 0.38, 0.44, 0.54]]}, {v = [[0.152, 0.32, 1.1, 81, 183, 0.28, 0.57, 0.41]]}, sweep(0.074, 0.37, 0.71, 881, 2142, 0.54),
		ticks(0.066, 0.163, 0.36, 1397, 6)]).merged({rate = 22050, drive = 1.79, loud = 0.93})

static func downhill_sled(r: Dictionary) -> void:
	r.sled_ribs = mix([blow(0, 0.16, 1.28, 1551, 82), blow(0.04, 0.21, 1.21, 2341, 96), ticks(0.042, 0.113, 1.18, 1237, 7),
		sweep(0.064, 0.55, 1.04, 2188, 198, 0.22), {v = [[0.114, 0.49, 0.74, 128, 51, 0.83, 0.34, 0.41]]}]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.sled_cloth = mix([{n = [[0, 1.4, 1.15, 1743, 1306, 156, 0.06, 0.05]]}, ticks(0.014, 1.34, 0.6, 544, 56, 0.98), steel(0.21, 0.42, 1476),
		steel(0.31, 0.39, 1247), sweep(0.03, 0.81, 0.68, 279, 1141, 0.37), ticks(0.63, 0.32, 0.55, 1761, 5)]).merged({rate = 22050, drive = 1.62, loud = 0.93, sustain = true, broken = true})
	r.sled_spray = mix([{n = [[0, 1.4, 1.11, 4276, 3825, 983, 0.06, 0.04]]}, ticks(0.023, 1.29, 0.64, 1912, 38, 0.96), sweep(0.07, 1.21, 0.87, 1984, 664, 0.52),
		ticks(0.03, 1.19, 0.48, 484, 24)]).merged({rate = 22050, drive = 1.57, loud = 0.93, sustain = true, broken = true})
	r.sled_shins = take("gore", mix([blow(0, 0.109, 1.3, 2624, 139), ticks(0.008, 0.09, 0.82, 1037, 6), blow(0.099, 0.18, 1.19, 1837, 81),
		sweep(0.12, 0.132, 0.74, 1744, 273, 0.22)]), 0.31)
	r.sled_wall = mix([blow(0, 0.18, 1.34, 3581, 116), ticks(0.01, 0.091, 0.99, 1376, 8), blow(0.116, 0.25, 1.38, 1856, 68),
		sweep(0.122, 0.32, 1.1, 1324, 161, 0.17), ticks(0.14, 0.43, 0.58, 1687, 14)]).merged({rate = 22050, drive = 2.1, loud = 0.93})
	r.sled_leap = mix([blow(0, 0.128, 1.1, 1361, 126), ticks(0.023, 0.107, 0.76, 1374, 8), sweep(0.01, 0.24, 1.14, 483, 2578, 0.44)]).merged({rate = 22050, drive = 1.9, loud = 0.93})
	r.sled_brake = mix([sweep(0, 0.27, 1.17, 3618, 357, 0.35), ticks(0.007, 0.24, 0.76, 694, 18), blow(0.21, 0.14, 1.11, 2179, 103),
		blow(0.335, 0.126, 0.89, 1734, 96)]).merged({rate = 22050, drive = 1.8, loud = 0.93})

static func spade_lesson(r: Dictionary) -> void:
	r.teacher_word = [
		mix([{v = [[0, 0.24, 0.93, 101, 117, 0.18, 0.23, 0.25]]}, {v = [[0.196, 0.32, 1.16, 139, 92, 0.25, 0.44, 0.21]]}, sweep(0.012, 0.51, 0.35, 2091, 635, 0.36),
		ticks(0.035, 0.106, 0.19, 1513, 5)]).merged({rate = 22050, drive = 1.57, loud = 0.93}),
		mix([{v = [[0, 0.33, 1.12, 111, 79, 0.32, 0.29, 0.37]]}, sweep(0.02, 0.35, 0.47, 1638, 521, 0.32), {v = [[0.35, 0.23, 1, 94, 144, 0.22, 0.56, 0.26]]},
		ticks(0.06, 0.136, 0.24, 2418, 7)]).merged({rate = 22050, drive = 1.68, loud = 0.93}),
		mix([{v = [[0, 0.22, 1, 117, 94, 0.26, 0.49, 0.38]]}, {v = [[0.182, 0.22, 1.08, 147, 102, 0.26, 0.23, 0.37]]}, {v = [[0.42, 0.21, 0.86, 105, 83, 0.33, 0.43, 0.22]]},
		sweep(0.001, 0.62, 0.42, 1746, 266, 0.31)]).merged({rate = 22050, drive = 1.65, loud = 0.93})]
	r.teacher_nod = mix([{v = [[0, 0.25, 1.21, 144, 87, 0.21, 0.46, 0.27]]}, blow(0.16, 0.103, 0.85, 2192, 214), steel(0.164, 0.41, 1531),
		blow(0.284, 0.09, 0.71, 1813, 167), ring(0.289, 0.17, 0.46, 641)]).merged({rate = 22050, drive = 1.64, loud = 0.93})
	r.buried_laugh = mix([{v = [[0, 0.286, 1.12, 177, 109, 0.24, 0.61, 0.28]]}, {v = [[0.25, 0.31, 1, 148, 103, 0.37, 0.48, 0.41]]}, {v = [[0.501, 0.32, 0.92, 152, 87, 0.29, 0.63, 0.33]]},
		{v = [[0.8, 0.27, 0.85, 139, 81, 0.48, 0.49, 0.33]]}, {v = [[1.07, 0.53, 0.77, 106, 59, 0.49, 0.32, 0.48]]}, ticks(0.74, 0.69, 0.26, 716, 16),
		sweep(1.1, 0.71, 0.48, 1841, 148)]).merged({rate = 22050, drive = 1.68, loud = 0.93})
	r.spade_earth = mix([blow(0, 0.22, 1.11, 1823, 97), steel(0.016, 0.49, 1617), ticks(0.04, 1.49, 0.91, 837, 31, 0.99),
		sweep(0.063, 1.53, 1.06, 317, 2117, 0.48), sweep(0.79, 1.6, 0.91, 1658, 186, 0.34), ticks(1.09, 1.22, 0.67, 1249, 16)]).merged({rate = 22050, drive = 1.77, loud = 0.93})
	r.lamp_match = mix([ticks(0, 0.141, 1, 3182, 9), sweep(0.005, 0.17, 1, 1963, 5996, 0.56), blow(0.116, 0.17, 0.79, 1731, 152),
		sweep(0.14, 0.7, 0.89, 3454, 478, 0.31), ring(0.134, 0.52, 0.53, 1956), ticks(0.32, 0.47, 0.52, 2758, 9)]).merged({rate = 22050, drive = 1.78, loud = 0.93})
	r.teacher_hat = mix([sweep(0, 0.18, 1.11, 2531, 277, 0.14), blow(0.006, 0.084, 0.79, 1513, 187), blow(0.088, 0.063, 0.51, 1223, 239),
		ticks(0.061, 0.158, 0.49, 1315, 4)]).merged({rate = 22050, drive = 1.49, loud = 0.93})
	r.paper_done = mix([blow(0, 0.114, 1.28, 4109, 151), blow(0.016, 0.137, 1.11, 1817, 95), ring(0.004, 0.136, 0.63, 473),
		sweep(0.032, 0.145, 0.89, 4274, 681, 0.24), ticks(0.13, 0.09, 0.48, 2451, 5)]).merged({rate = 22050, drive = 2, loud = 0.93})

static func doll_sounds(r: Dictionary) -> void:
	r.straw_grip = mix([sweep(0, 0.33, 0.93, 4381, 794, 0.28), ticks(0.008, 0.28, 0.91, 2183, 19), steel(0.038, 0.51, 1312),
		blow(0.07, 0.089, 0.69, 735, 184)]).merged({rate = 22050, drive = 1.82, loud = 0.93})
	r.straw_skin = take("gore", mix([sweep(0, 0.42, 1.11, 637, 2947, 0.66), ticks(0.03, 0.38, 0.77, 1244, 21), blow(0.32, 0.083, 0.81, 1822, 121),
		{v = [[0.366, 0.41, 0.77, 148, 212, 0.63, 0.51, 0.32]]}]), 0.49)
	r.straw_death = mix([{v = [[0, 0.53, 1.13, 162, 68, 0.7, 0.35, 0.3]]}, ticks(0.118, 0.58, 0.82, 2124, 13), sweep(0.1, 0.6, 0.94, 3071, 362)]).merged({rate = 22050, drive = 1.7, loud = 0.93})
	r.straw_jerk = mix([sweep(0, 0.167, 1.12, 537, 2943, 0.46), ticks(0.031, 0.18, 0.88, 2457, 14)]).merged({rate = 22050, drive = 1.71, loud = 0.93})
	r.straw_husk = mix([sweep(0, 0.253, 1, 4824, 982, 0.23), ticks(0.006, 0.24, 0.77, 2775, 15)]).merged({rate = 22050, drive = 1.68, loud = 0.93})
	r.straw_lands = mix([sweep(0, 0.359, 0.51, 704, 2474, 0.76), blow(0.31, 0.064, 0.85, 1934, 237), ticks(0.32, 0.24, 0.88, 2413, 9),
		ring(0.41, 0.12, 0.38, 933)]).merged({rate = 22050, drive = 1.7, loud = 0.93})
	r.straw_spill = mix([blow(0, 0.086, 0.97, 3761, 214), ticks(0.015, 0.57, 1, 3573, 28), sweep(0.016, 0.55, 1.07, 4817, 296),
		ticks(0.33, 0.63, 0.86, 1127, 14)]).merged({rate = 22050, drive = 1.81, loud = 0.93})
	r.straw_teeth = mix([sweep(0, 0.146, 1.13, 713, 3619, 0.63), ticks(0.002, 0.211, 1, 1771, 19), blow(0.086, 0.13, 1.14, 3217, 143),
		ring(0.089, 0.125, 0.49, 673)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.straw_pin = mix([ticks(0, 0.098, 0.92, 2621, 13), sweep(0.005, 0.101, 1, 4264, 862, 0.24), blow(0.073, 0.09, 1.26, 2453, 179),
		steel(0.074, 0.47, 1738)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.pin_meat = take("gore", mix([blow(0, 0.167, 1.2, 2482, 93), ticks(0.02, 0.152, 0.93, 1171, 11), sweep(0.024, 0.22, 0.96, 1837, 271, 0.2)]), 0.66)
	r.doll_rattle = mix([ticks(0, 0.146, 0.91, 2114, 12), sweep(0.01, 0.129, 0.9, 3791, 844, 0.26), ring(0.03, 0.1, 0.74, 921),
		blow(0.049, 0.08, 0.68, 1227, 209)]).merged({rate = 22050, drive = 1.71, loud = 0.93})
	r.straw_knock = mix([blow(0, 0.098, 1.11, 1286, 107), ticks(0.012, 0.124, 0.71, 1903, 8)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.straw_fall = mix([{v = [[0, 1.68, 1.21, 267, 63, 0.44, 0.6, 0.43]]}, {v = [[0.198, 1.16, 0.8, 378, 112, 0.28, 0.73, 0.41]]}, sweep(0.08, 1.12, 0.96, 409, 2176, 0.42)]).merged({rate = 22050, drive = 1.72, loud = 0.93})

static func trapped_voice(r: Dictionary) -> void:
	r.straw_cry = mix([{v = [[0, 0.31, 1.1, 181, 78, 0.52, 0.27, 0.43]]}, sweep(0, 0.26, 0.82, 918, 177, 0.28), ticks(0.03, 0.15, 0.73, 847, 7)]).merged({rate = 22050, drive = 1.67, loud = 0.93})

static func show_sounds(r: Dictionary) -> void:
	r.dead_palm = [
		mix([blow(0, 0.073, 1.1, 4284, 266), sweep(0.002, 0.089, 0.93, 3761, 779, 0.08), ticks(0.005, 0.072, 0.89, 1933, 6),
		blow(0.021, 0.093, 0.71, 2311, 156)]).merged({rate = 22050, drive = 1.77, loud = 0.93}),
		take("gore", mix([blow(0, 0.094, 1.3, 2361, 184), ticks(0.011, 0.114, 0.78, 1249, 8), sweep(0.014, 0.132, 0.93, 2974, 286, 0.16)]), 0.39),
		mix([{n = [[0, 0.079, 1.36, 8149, 1104, 689, 0.0001, 71]]}, blow(0.006, 0.082, 1.04, 3712, 239), ticks(0.01, 0.099, 0.67, 2194, 7),
		ring(0.012, 0.098, 0.38, 742)]).merged({rate = 22050, drive = 1.93, loud = 0.93})]
	r.dead_boo = mix([{v = [[0, 1.03, 1.24, 118, 71, 0.33, 0.17, 0.27]]}, {v = [[0.11, 0.79, 0.79, 149, 82, 0.38, 0.21, 0.39]]}, sweep(0, 0.89, 0.84, 1567, 207, 0.29)]).merged({rate = 22050, drive = 1.61, loud = 0.93})
	r.show_rise = mix([ticks(0, 0.48, 0.99, 613, 19), ticks(0.12, 0.67, 0.76, 1487, 14), {v = [[0.21, 1.83, 0.83, 96, 173, 0.67, 0.71, 0.51]]},
		{v = [[0.19, 1.97, 0.83, 132, 287, 0.61, 0.58, 0.34]]}, sweep(0.08, 2.39, 1.24, 497, 3172, 0.32), sweep(0.21, 1.72, 0.94, 3659, 343, 0.33)]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.show_push = mix([blow(0, 0.192, 1.2, 2135, 98), ticks(0, 0.22, 0.95, 1034, 12), sweep(0.016, 0.53, 1.13, 491, 2561, 0.38)]).merged({rate = 22050, drive = 1.89, loud = 0.93})
	r.seat_wound = take("gore", mix([blow(0, 0.131, 1.2, 2718, 94), ticks(0.017, 0.18, 1, 1297, 14)]), 0.56)
	r.row_shock = mix([{v = [[0.94, 0.49, 1, 182, 78, 0.57, 0.71, 0.45]]}, {v = [[1.02, 0.64, 0.86, 136, 93, 0.59, 0.55, 0.29]]}, sweep(0.935, 0.54, 1.1, 4189, 361, 0.16)]).merged({rate = 22050, drive = 1.7, loud = 0.93})
	r.row_feast = take("gore", mix([ticks(0, 0.39, 0.84, 1876, 18), sweep(0.007, 0.53, 0.93, 783, 3574, 0.45), blow(0.13, 0.128, 0.97, 1378, 193),
		ticks(0.16, 0.91, 1.06, 769, 34), {v = [[0.28, 0.71, 0.94, 187, 67, 0.37, 0.51, 0.48]]}]), 0.44)
	r.show_clock = mix([steel(0, 0.85, 1737), ring(0, 0.19, 0.96, 823), blow(0.043, 0.093, 0.87, 891, 157)]).merged({rate = 22050, drive = 1.66, loud = 0.93})
	r.show_light = mix([steel(0, 1, 2174), blow(0.004, 0.26, 1, 1573, 78), sweep(0, 1.04, 1.06, 214, 2398, 0.41),
		{t = [[0.021, 0.87, 0.66, 228, 149, 0.095, 0.63]]}, {t = [[0.026, 0.84, 0.51, 346, 221, 0.14, 0.91]]}, {t = [[0.063, 0.78, 0.39, 505, 287, 0.08, 1.14]]},
		ticks(0.43, 0.48, 0.53, 1827, 16)]).merged({rate = 22050, drive = 1.7, loud = 0.93})
	r.row_toss = mix([sweep(0, 1.35, 1.17, 684, 3782, 0.72), ticks(0.02, 1.26, 0.51, 1437, 14), sweep(0.22, 1.08, 1.1, 193, 1019, 0.61)]).merged({rate = 22050, drive = 1.68, loud = 0.93})
	r.show_skid = mix([blow(0, 0.183, 1.19, 2144, 104), steel(0.008, 0.91, 1438), ring(0.013, 0.31, 0.64, 272),
		sweep(0.062, 0.55, 0.94, 3749, 382, 0.18), ticks(0.064, 0.43, 0.74, 1239, 16)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.show_drop = mix([blow(0, 0.15, 1.21, 1814, 117), blow(0.08, 0.093, 0.78, 1273, 153), ticks(0.05, 0.26, 0.64, 1714, 10)]).merged({rate = 22050, drive = 1.96, loud = 0.93})
	r.hop_clap = mix([blow(0, 0.068, 1.1, 3961, 207), ticks(0.003, 0.072, 0.71, 1583, 6), blow(0.109, 0.073, 1, 4931, 284)]).merged({rate = 22050, drive = 1.74, loud = 0.93})
	r.cold_five = mix([blow(0, 0.127, 1.36, 4743, 214), ticks(0.004, 0.075, 0.93, 1821, 6), steel(0.052, 0.63, 2996),
		ring(0.06, 0.24, 0.59, 1948), ticks(0.07, 0.19, 0.67, 2317, 8)]).merged({rate = 22050, drive = 1.98, loud = 0.93})
	r.tape_hum = mix([{t = [[0, 2, 0.61, 119, 121, 0.11, 0.02]]}, {n = [[0, 2, 1.09, 1439, 1237, 256, 0.11, 0.09]]}, {t = [[0.025, 1.95, 0.21, 966, 958, 0.09, 0.07]]},
		ticks(0.017, 1.86, 0.23, 1531, 11, 0.16)]).merged({rate = 22050, drive = 1.37, loud = 0.93, sustain = true, broken = true})
	r.camera_arm = mix([ring(0, 0.34, 0.56, 431), ticks(0, 0.37, 0.86, 691, 15), sweep(0, 0.39, 1.02, 482, 2113, 0.41)]).merged({rate = 22050, drive = 1.47, loud = 0.93})

static func loose_sounds(r: Dictionary) -> void:
	r.lug_grip = mix([sweep(0, 0.155, 1, 4792, 352, 0.47), ticks(0.053, 0.119, 0.44, 844, 11)]).merged({rate = 22050, drive = 1.59, loud = 0.93})
	r.lug_cast = mix([sweep(0, 0.278, 1, 231, 3193, 0.62), blow(0.164, 0.129, 0.59, 1294, 101), sweep(0.168, 0.185, 0.74, 2018, 164, 0.21)]).merged({rate = 22050, drive = 1.76, loud = 0.93})
	r.lug_strain = mix([{v = [[0, 0.322, 1, 146, 71, 0.39, 0.81, 0.55]]}, {n = [[0.064, 0.36, 0.53, 879, 312, 190, 0.08, 9]]}]).merged({rate = 22050, drive = 1.67, loud = 0.93})
	r.lug_catch = mix([blow(0, 0.128, 1.23, 2932, 116), ticks(0.012, 0.116, 0.8, 873, 8), blow(0.045, 0.12, 0.55, 849, 172)]).merged({rate = 22050, drive = 1.92, loud = 0.93})
	r.hand_bell = mix([steel(0, 0.83, 1482), ring(0, 0.71, 0.84, 1084), ring(0, 0.48, 0.57, 2849),
		steel(0.082, 0.42, 1499), ring(0.124, 0.46, 0.41, 1089)]).merged({rate = 22050, drive = 1.38, loud = 0.93})
	r.pail_head = mix([blow(0, 0.172, 1.31, 1742, 161), ring(0, 0.41, 0.96, 376), ring(0.018, 0.3, 0.49, 955),
		{v = [[0.13, 0.651, 1.26, 92, 134, 0.14, 0.58, 0.48]]}, ring(0.198, 0.41, 0.35, 368)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.foam_burst = mix([blow(0, 0.135, 1.5, 3419, 141), sweep(0.035, 0.86, 1.07, 6894, 1862, 0.14), ticks(0.14, 0.682, 0.6, 1469, 35)]).merged({rate = 22050, drive = 1.72, loud = 0.93})
	r.gas_whistle = mix([sweep(0, 0.9, 1.08, 1289, 6951, 0.89), {t = [[0, 0.899, 0.4, 497, 2530, 0.73, 5]]}, sweep(0.017, 0.81, 0.77, 802, 4471, 0.44)]).merged({rate = 22050, drive = 1.4, loud = 0.93})
	r.hold_bone = mix([sweep(0, 0.134, 0.78, 1274, 294, 0.38), blow(0.06, 0.089, 1, 1274, 294), ticks(0.01, 0.134, 0.64, 1274, 6)]).merged({rate = 22050, drive = 1.58, loud = 0.93})
	r.tap_bone = mix([blow(0, 0.138, 1.22, 1274, 294), ticks(0.01, 0.134, 0.64, 1274, 6), blow(0.054, 0.121, 0.65, 882, 294)]).merged({rate = 22050, drive = 1.84, loud = 0.93})
	r.split_bone = mix([blow(0, 0.156, 1.28, 1274, 294), ticks(0.01, 0.134, 0.64, 1274, 6), ticks(0.051, 0.28, 1, 1664, 24),
		blow(0.092, 0.166, 1, 2934, 231)]).merged({rate = 22050, drive = 2.11, loud = 0.93})
	r.hold_china = mix([sweep(0, 0.134, 0.78, 3580, 585, 0.38), blow(0.06, 0.089, 1, 3580, 585), ring(0.002, 0.314, 0.66, 3580),
		ring(0.012, 0.268, 0.54, 585)]).merged({rate = 22050, drive = 1.58, loud = 0.93})
	r.tap_china = mix([blow(0, 0.138, 1.22, 3580, 585), ring(0.002, 0.314, 0.66, 3580), ring(0.012, 0.268, 0.54, 585),
		blow(0.054, 0.121, 0.65, 1755, 585)]).merged({rate = 22050, drive = 1.84, loud = 0.93})
	r.split_china = mix([blow(0, 0.156, 1.28, 3580, 585), ring(0.002, 0.314, 0.66, 3580), ring(0.012, 0.268, 0.54, 585),
		ring(0.014, 0.33, 0.84, 2379), ticks(0.04, 0.47, 1.31, 3384, 28), ticks(0.17, 0.41, 0.72, 1323, 15)]).merged({rate = 22050, drive = 2.11, loud = 0.93})
	r.hold_sheet = mix([sweep(0, 0.134, 0.78, 2022, 209, 0.38), blow(0.06, 0.089, 1, 2022, 209), ring(0.002, 0.314, 0.66, 2022),
		ring(0.012, 0.268, 0.54, 209)]).merged({rate = 22050, drive = 1.58, loud = 0.93})
	r.tap_sheet = mix([blow(0, 0.138, 1.22, 2022, 209), ring(0.002, 0.314, 0.66, 2022), ring(0.012, 0.268, 0.54, 209),
		blow(0.054, 0.121, 0.65, 627, 209)]).merged({rate = 22050, drive = 1.84, loud = 0.93})
	r.split_sheet = mix([blow(0, 0.156, 1.28, 2022, 209), ring(0.002, 0.314, 0.66, 2022), ring(0.012, 0.268, 0.54, 209),
		steel(0, 0.71, 1066), sweep(0.016, 0.36, 1.11, 4395, 593, 0.31), steel(0.184, 0.49, 857)]).merged({rate = 22050, drive = 2.11, loud = 0.93})
	r.hold_bottle = mix([sweep(0, 0.134, 0.78, 4918, 1457, 0.38), blow(0.06, 0.089, 1, 4918, 1457), ring(0.002, 0.314, 0.66, 4918),
		ring(0.012, 0.268, 0.54, 1457)]).merged({rate = 22050, drive = 1.58, loud = 0.93})
	r.tap_bottle = mix([blow(0, 0.138, 1.22, 4918, 1457), ring(0.002, 0.314, 0.66, 4918), ring(0.012, 0.268, 0.54, 1457),
		blow(0.054, 0.121, 0.65, 4371, 1457)]).merged({rate = 22050, drive = 1.84, loud = 0.93})
	r.split_bottle = mix([blow(0, 0.156, 1.28, 4918, 1457), ring(0.002, 0.314, 0.66, 4918), ring(0.012, 0.268, 0.54, 1457),
		ticks(0.01, 0.34, 1.51, 6789, 39), ring(0.061, 0.451, 0.44, 4719), ticks(0.188, 0.51, 0.94, 3615, 19)]).merged({rate = 22050, drive = 2.11, loud = 0.93})
	r.hold_block = mix([sweep(0, 0.134, 0.78, 945, 146, 0.38), blow(0.06, 0.089, 1, 945, 146), ticks(0.01, 0.134, 0.64, 945, 6)]).merged({rate = 22050, drive = 1.58, loud = 0.93})
	r.tap_block = mix([blow(0, 0.138, 1.22, 945, 146), ticks(0.01, 0.134, 0.64, 945, 6), blow(0.054, 0.121, 0.65, 438, 146)]).merged({rate = 22050, drive = 1.84, loud = 0.93})
	r.split_block = mix([blow(0, 0.156, 1.28, 945, 146), ticks(0.01, 0.134, 0.64, 945, 6), blow(0.014, 0.214, 1.45, 1933, 83),
		ticks(0.036, 0.54, 1, 1832, 37), ticks(0.146, 0.447, 0.7, 776, 18)]).merged({rate = 22050, drive = 2.11, loud = 0.93})
	r.hold_timber = mix([sweep(0, 0.134, 0.78, 1270, 198, 0.38), blow(0.06, 0.089, 1, 1270, 198), ticks(0.01, 0.134, 0.64, 1270, 6)]).merged({rate = 22050, drive = 1.58, loud = 0.93})
	r.tap_timber = mix([blow(0, 0.138, 1.22, 1270, 198), ticks(0.01, 0.134, 0.64, 1270, 6), blow(0.054, 0.121, 0.65, 594, 198)]).merged({rate = 22050, drive = 1.84, loud = 0.93})
	r.split_timber = mix([blow(0, 0.156, 1.28, 1270, 198), ticks(0.01, 0.134, 0.64, 1270, 6), ticks(0.001, 0.175, 1.23, 1732, 19),
		blow(0.066, 0.195, 1.2, 2694, 216), blow(0.177, 0.278, 1, 836, 103)]).merged({rate = 22050, drive = 2.11, loud = 0.93})
	r.hold_rubber = mix([sweep(0, 0.134, 0.78, 482, 141, 0.38), blow(0.06, 0.089, 1, 482, 141), ticks(0.01, 0.134, 0.64, 482, 6)]).merged({rate = 22050, drive = 1.58, loud = 0.93})
	r.tap_rubber = mix([blow(0, 0.138, 1.22, 482, 141), ticks(0.01, 0.134, 0.64, 482, 6), blow(0.054, 0.121, 0.65, 423, 141)]).merged({rate = 22050, drive = 1.84, loud = 0.93})
	r.split_rubber = mix([blow(0, 0.156, 1.28, 482, 141), ticks(0.01, 0.134, 0.64, 482, 6), sweep(0.015, 0.252, 0.92, 968, 194, 0.32)]).merged({rate = 22050, drive = 2.11, loud = 0.93})
	r.hold_scalp = mix([sweep(0, 0.134, 0.78, 952, 118, 0.38), blow(0.06, 0.089, 1, 952, 118), ticks(0.023, 0.124, 1, 886, 13)]).merged({rate = 22050, drive = 1.58, loud = 0.93})
	r.tap_scalp = mix([blow(0, 0.138, 1.22, 952, 118), ticks(0.023, 0.124, 1, 886, 13), blow(0.054, 0.121, 0.65, 354, 118)]).merged({rate = 22050, drive = 1.84, loud = 0.93})
	r.split_scalp = mix([blow(0, 0.156, 1.28, 952, 118), ticks(0.023, 0.124, 1, 886, 13), ticks(0.01, 0.336, 1.5, 971, 29),
		sweep(0, 0.42, 1.07, 2516, 158, 0.21)]).merged({rate = 22050, drive = 2.11, loud = 0.93})

static func soul_sounds(r: Dictionary) -> void:
	r.soul_swap = mix([sweep(0, 0.37, 1, 4231, 247, 0.28), {t = [[0.087, 0.463, 0.69, 231, 48, 0.081, 6]]}, sweep(0.36, 0.604, 1.24, 149, 2461, 0.59),
		{v = [[0.471, 0.49, 0.69, 69, 128, 0.79, 0.76, 0.53]]}]).merged({rate = 22050, drive = 1.84, loud = 0.93})
	r.skull_air = mix([sweep(0.1, 1.39, 0.71, 211, 1168, 0.46), ticks(0.499, 0.64, 0.39, 539, 14), {v = [[1.91, 1.29, 0.64, 77, 54, 0.82, 0.58, 0.43]]},
		sweep(1.82, 1.77, 0.97, 1005, 218, 0.31), ticks(2.128, 0.63, 0.25, 374, 13)]).merged({rate = 22050, drive = 1.43, loud = 0.93, sustain = true, broken = true})
	r.skull_quiet = mix([blow(0, 0.081, 0.86, 942, 127), {t = [[0, 0.132, 0.71, 163, 41, 0.001, 29]]}]).merged({rate = 22050, drive = 1.68, loud = 0.93})
	r.dead_grasp = take("gore", mix([sweep(0, 0.198, 0.86, 3012, 419, 0.36), ticks(0.029, 0.186, 1, 976, 14), blow(0.054, 0.133, 0.81, 1629, 133),
		{v = [[0.137, 0.678, 0.99, 139, 73, 0.43, 0.74, 0.64]]}]), 0.38)
	r.buried_bell = mix([blow(0, 0.205, 0.68, 714, 119), ring(0.02, 1.74, 0.91, 309), ring(0.024, 1.16, 0.58, 484),
		ring(0.015, 1.97, 0.92, 153), ring(0.03, 0.78, 0.39, 791)]).merged({rate = 22050, drive = 1.42, loud = 0.93})
	r.bone_grip = mix([sweep(0, 0.252, 0.84, 614, 2687, 0.56), ticks(0.021, 0.199, 0.74, 1261, 13), blow(0.147, 0.131, 0.92, 1431, 218),
		steel(0.162, 0.77, 3441), steel(0.238, 0.56, 2031)]).merged({rate = 22050, drive = 1.89, loud = 0.93})
	r.first_air = mix([ticks(0, 0.711, 0.79, 692, 48), sweep(0, 0.769, 0.89, 221, 963, 0.53), blow(0.692, 0.219, 1, 2594, 113),
		ticks(0.72, 0.38, 0.67, 1914, 22), sweep(0.91, 0.738, 1.27, 722, 4784, 0.51), {v = [[0.91, 0.608, 0.66, 109, 171, 0.79, 1.14, 0.35]]}]).merged({rate = 22050, drive = 1.91, loud = 0.93})

static func rodeo_sounds(r: Dictionary) -> void:
	r.chain_boot = mix([blow(0, 0.178, 1, 1132, 106), sweep(0.047, 0.285, 0.81, 2156, 663, 0.38), steel(0.237, 0.65, 1731),
		steel(0.273, 0.43, 2469)]).merged({rate = 22050, drive = 1.74, loud = 0.93})
	r.ledge_steel = mix([blow(0, 0.24, 1, 2393, 71), sweep(0.018, 0.63, 0.93, 182, 2491, 0.63), ticks(0.037, 0.55, 0.69, 861, 39),
		ring(0.118, 0.46, 0.57, 192), steel(0.461, 0.51, 614)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.saddle_hit = mix([blow(0, 0.263, 1.24, 2203, 82), ring(0.008, 0.49, 0.88, 139), ticks(0.042, 0.21, 0.71, 1986, 13),
		steel(0.119, 0.93, 1212)]).merged({rate = 22050, drive = 2.14, loud = 0.93})
	r.balance_steel = mix([sweep(0, 0.41, 0.65, 138, 1213, 0.64), {t = [[0.04, 0.36, 0.61, 296, 569, 0.12, 5]]}, {t = [[0.339, 0.462, 0.64, 549, 147, 0.151, 4]]},
		ticks(0.391, 0.552, 0.84, 1656, 12)]).merged({rate = 22050, drive = 1.5, loud = 0.93})
	r.fin_catch = mix([sweep(0, 0.55, 1, 447, 3717, 0.46), ring(0.08, 0.533, 0.38, 2112)]).merged({rate = 22050, drive = 1.53, loud = 0.93})
	r.seat_drop = mix([{t = [[0, 0.68, 1, 336, 44, 0.012, 4]]}, sweep(0, 0.41, 0.81, 1826, 139, 0.28)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.ride_cry = mix([{v = [[0.21, 0.773, 1, 123, 318, 0.41, 1.12, 0.44]]}, {v = [[0.773, 0.683, 1, 328, 152, 0.33, 1.21, 0.36]]}, sweep(0.84, 0.631, 0.53, 1116, 2618, 0.4)]).merged({rate = 22050, drive = 1.7, loud = 0.93})
	r.coat_fins = mix([sweep(0, 2.22, 1, 363, 1961, 0.44), sweep(0.53, 1.93, 0.81, 1863, 236, 0.43), ring(0, 2.34, 0.24, 1269),
		ring(0.5, 1.99, 0.19, 1277), ticks(0.09, 2.35, 0.51, 486, 72)]).merged({rate = 22050, drive = 1.46, loud = 0.93, sustain = true, broken = true})
	r.hat_slap = mix([sweep(0, 0.092, 0.94, 791, 4162, 0.64), blow(0.064, 0.118, 1.31, 2467, 149), ring(0.072, 0.268, 0.87, 394)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.fin_cough = mix([blow(0.081, 0.12, 1, 1546, 87), blow(0.164, 0.209, 1.19, 2934, 69), sweep(0.194, 0.421, 0.97, 287, 3629, 0.25)]).merged({rate = 22050, drive = 2.05, loud = 0.93})
	r.spur_cry = mix([{v = [[0.168, 0.303, 1, 154, 345, 0.42, 1.26, 0.46]]}, {v = [[0.399, 0.338, 0.94, 341, 201, 0.29, 0.85, 0.58]]}]).merged({rate = 22050, drive = 1.46, loud = 0.93})
	r.steel_front = mix([blow(0, 0.258, 1.17, 1219, 92), sweep(0.01, 0.533, 1, 204, 3758, 0.38), ticks(0.061, 0.418, 0.77, 2281, 22),
		{t = [[0.079, 0.375, 0.38, 827, 338, 0.041, 5]]}]).merged({rate = 22050, drive = 2.12, loud = 0.93})
	r.glass_row = mix([blow(0, 0.142, 1.1, 6715, 432), ticks(0.01, 0.345, 1.16, 6352, 27), blow(0.119, 0.092, 0.92, 5241, 523),
		ticks(0.154, 0.54, 0.91, 3472, 36), ring(0.207, 0.28, 0.43, 4661)]).merged({rate = 22050, drive = 1.87, loud = 0.93})
	r.rider_scream = mix([{v = [[0, 0.47, 1, 153, 299, 0.3, 1.11, 0.68]]}, {v = [[0.396, 0.941, 1.14, 311, 117, 0.39, 1.09, 0.72]]}, sweep(0.059, 0.93, 0.65, 767, 2594, 0.31)]).merged({rate = 22050, drive = 1.91, loud = 0.93})
	r.fin_pulp = take("gore", mix([blow(0, 0.236, 1.49, 1371, 78), ring(0, 0.314, 0.65, 217), ticks(0.032, 0.33, 1, 831, 25),
		sweep(0.023, 0.44, 0.83, 2674, 193, 0.39)]), 0.68)
	r.street_howl = mix([{t = [[0, 1.99, 0.85, 344, 1198, 0.35, 1]]}, ring(0, 1.1, 0.94, 429), ring(0.041, 1.17, 0.71, 539),
		sweep(0, 1.69, 1, 548, 3612, 0.86), {t = [[0.28, 1.22, 0.65, 749, 1662, 0.19, 2]]}]).merged({rate = 22050, drive = 1.57, loud = 0.93})
	r.bulb_pop = mix([steel(0, 0.49, 4828), blow(0.015, 0.079, 1.14, 7231, 466), ticks(0.026, 0.158, 0.83, 5866, 9)]).merged({rate = 22050, drive = 1.94, loud = 0.93})
	r.warhead_stop = mix([blow(0, 0.184, 1.6, 5182, 87), blow(0.013, 0.165, 1.5, 1327, 59), ticks(0.008, 0.109, 1.13, 2752, 17)]).merged({rate = 22050, drive = 2.6, loud = 0.93})

static func giant_sounds(r: Dictionary) -> void:
	r.distant_foot = mix([blow(0, 0.58, 0.8, 387, 55), sweep(0.09, 1.72, 0.93, 279, 68, 0.17), ring(0.23, 1.59, 0.29, 139)]).merged({rate = 22050, drive = 1.78, loud = 0.93})
	r.city_foot = mix([blow(0, 0.55, 1.25, 919, 56), sweep(0.033, 1.71, 1, 534, 81, 0.29), ticks(0.293, 1.05, 0.36, 2419, 26),
		ring(0.432, 0.78, 0.19, 467), ring(0.61, 0.65, 0.14, 583)]).merged({rate = 22050, drive = 1.88, loud = 0.93})
	r.tower_foot = mix([blow(0, 0.41, 1.42, 1684, 61), blow(0.092, 0.66, 1.16, 417, 98), sweep(0.082, 1.56, 0.89, 718, 75, 0.19),
		ticks(0.173, 1.12, 0.62, 2768, 32), ring(0.44, 0.9, 0.25, 424), ring(0.519, 0.9, 0.18, 542)]).merged({rate = 22050, drive = 2.15, loud = 0.93})
	r.pane_shiver = mix([ring(0, 0.648, 0.61, 1173), ring(0.042, 0.471, 0.49, 1189), ticks(0, 0.476, 0.62, 3946, 11),
		ticks(0.188, 0.62, 0.59, 1861, 14)]).merged({rate = 22050, drive = 1.35, loud = 0.93})
	r.tower_knees = mix([blow(0, 0.57, 1.14, 572, 71), blow(0.31, 0.76, 0.84, 347, 58), ticks(0.124, 1.34, 0.89, 784, 44),
		sweep(0.08, 1.88, 1, 469, 97, 0.32)]).merged({rate = 22050, drive = 1.86, loud = 0.93})
	r.tower_exhale = mix([ticks(0, 0.649, 0.72, 691, 21), blow(0.112, 0.34, 0.83, 821, 91), sweep(0.374, 3.57, 1.29, 173, 1687, 0.33),
		{v = [[0.551, 2.87, 0.8, 71, 39, 0.86, 0.52, 0.54]]}]).merged({rate = 22050, drive = 1.59, loud = 0.93})
	r.horizon_howl = mix([{v = [[0, 2.63, 1.12, 92, 46, 0.32, 0.55, 0.74]]}, {t = [[0.08, 2.56, 0.89, 167, 83, 0.43, 2]]}, {t = [[0.39, 2.11, 0.54, 262, 136, 0.21, 3]]},
		sweep(0.023, 2.84, 0.77, 253, 946, 0.32)]).merged({rate = 22050, drive = 1.78, loud = 0.93})
	r.skyline_wind = mix([sweep(0, 6.63, 1.24, 112, 1841, 0.93), sweep(1.26, 5.49, 0.94, 164, 526, 0.85), ticks(2.41, 4.18, 0.54, 816, 99)]).merged({rate = 22050, drive = 1.41, loud = 0.93})
	r.skyline_hit = mix([blow(0, 0.48, 1.51, 2563, 67), blow(0.069, 0.83, 1.16, 443, 49), ticks(0.13, 2.66, 1.08, 1715, 108),
		sweep(0.011, 3.56, 1.37, 1673, 98, 0.11), blow(0.46, 1.2, 0.87, 541, 97)]).merged({rate = 22050, drive = 2.38, loud = 0.93})
	r.giant_rim = mix([blow(0, 0.379, 1.5, 2671, 91), ticks(0.025, 0.73, 0.96, 1374, 33), sweep(0.031, 0.836, 1.11, 164, 2167, 0.28)]).merged({rate = 22050, drive = 2.18, loud = 0.93})
	r.giant_drag = mix([sweep(0, 0.378, 1, 183, 2487, 0.39), ticks(0.033, 0.31, 0.67, 825, 19), ring(0.04, 0.25, 0.37, 266)]).merged({rate = 22050, drive = 1.82, loud = 0.93})
	r.stone_finger = mix([blow(0, 0.156, 1.31, 1789, 103), blow(0.029, 0.16, 0.92, 718, 147), ticks(0.023, 0.174, 0.49, 1283, 8)]).merged({rate = 22050, drive = 2.05, loud = 0.93})
	r.palm_warn = mix([blow(0, 0.176, 1, 1596, 141), ticks(0.052, 0.418, 0.92, 1329, 21), {t = [[0.081, 0.712, 0.64, 179, 528, 0.316, 3]]},
		sweep(0.068, 0.912, 1.1, 451, 3479, 0.7)]).merged({rate = 22050, drive = 1.79, loud = 0.93})
	r.palm_inhale = mix([sweep(0, 1.08, 1.16, 181, 2279, 0.73), {v = [[0.112, 0.91, 0.81, 63, 99, 0.82, 0.61, 0.54]]}]).merged({rate = 22050, drive = 1.51, loud = 0.93})
	r.stone_clap = mix([blow(0, 0.253, 1.52, 2734, 79), blow(0.024, 0.287, 1.12, 784, 113), ticks(0.042, 0.294, 0.81, 1943, 23)]).merged({rate = 22050, drive = 2.36, loud = 0.93})
	r.fist_mash = take("gore", mix([blow(0, 0.245, 1.45, 1321, 87), ticks(0.042, 0.427, 1.13, 983, 39), sweep(0.05, 0.533, 0.87, 2571, 194, 0.31)]), 0.69)
	r.fist_bone = mix([ticks(0, 0.27, 1.02, 1436, 14), blow(0.054, 0.19, 1.24, 2381, 139), blow(0.16, 0.26, 0.88, 919, 88)]).merged({rate = 22050, drive = 2.05, loud = 0.93})
	r.fist_hide = mix([sweep(0, 0.46, 1.16, 353, 1869, 0.72), ticks(0.175, 0.296, 0.96, 1198, 15), blow(0.329, 0.173, 1, 1371, 177)]).merged({rate = 22050, drive = 1.91, loud = 0.93})
	r.finger_rip = take("gore", mix([sweep(0, 0.512, 1, 746, 3124, 0.61), ticks(0.03, 0.36, 0.98, 1751, 28), blow(0.297, 0.349, 1.41, 1956, 97)]), 0.48)

static func wrist_sounds(r: Dictionary) -> void:
	r.vein_pull = take("gore", mix([sweep(0, 0.64, 0.82, 162, 2149, 0.74), ticks(0.05, 0.438, 0.89, 839, 24), {t = [[0.086, 0.461, 0.34, 327, 1128, 0.235, 4]]},
		ticks(0.42, 0.26, 0.72, 1937, 8)]), 0.28)
	r.glove_spasm = mix([sweep(0, 0.171, 0.88, 492, 2994, 0.69), blow(0.041, 0.096, 1.04, 1649, 186), blow(0.134, 0.098, 1.27, 3194, 284),
		ticks(0.146, 0.119, 0.76, 1751, 7)]).merged({rate = 22050, drive = 1.8, loud = 0.93})
	r.slip_grip = mix([ticks(0, 0.151, 0.61, 895, 8), sweep(0, 0.267, 1.22, 3103, 417, 0.31), steel(0.074, 0.34, 1862)]).merged({rate = 22050, drive = 1.68, loud = 0.93})
	r.throat_lock = mix([blow(0, 0.147, 0.96, 1119, 167), sweep(0.033, 0.253, 1, 2198, 367, 0.44), {v = [[0.056, 0.417, 1.21, 161, 58, 0.65, 0.71, 0.73]]},
		ticks(0.114, 0.282, 0.49, 927, 11)]).merged({rate = 22050, drive = 1.78, loud = 0.93})
	r.glove_smack = mix([blow(0, 0.112, 1.24, 1658, 142), sweep(0.004, 0.084, 0.86, 3367, 571, 0.21), ring(0.018, 0.091, 0.38, 1291)]).merged({rate = 22050, drive = 2.11, loud = 0.93})
	r.saw_draw = mix([sweep(0, 0.258, 0.91, 973, 4396, 0.65), steel(0.146, 0.71, 2824), ticks(0.039, 0.24, 0.64, 1963, 10)]).merged({rate = 22050, drive = 1.75, loud = 0.93})
	r.saw_cloth = mix([sweep(0, 0.302, 0.94, 747, 3946, 0.46), ticks(0.036, 0.232, 0.78, 2137, 28), blow(0.227, 0.083, 0.59, 1631, 187)]).merged({rate = 22050, drive = 1.57, loud = 0.93})
	r.saw_flesh = take("gore", mix([sweep(0, 0.297, 0.98, 1636, 361, 0.39), ticks(0.016, 0.22, 1.09, 988, 24), ticks(0.123, 0.166, 0.77, 2146, 12)]), 0.48)
	r.saw_bone = mix([sweep(0, 0.29, 1.08, 611, 3132, 0.59), ticks(0.018, 0.279, 1.19, 1446, 32), blow(0.058, 0.112, 0.81, 1996, 272),
		ring(0.046, 0.181, 0.33, 1948)]).merged({rate = 22050, drive = 1.97, loud = 0.93})
	r.last_sinew = take("gore", mix([sweep(0, 0.161, 0.92, 749, 3182, 0.72), blow(0.106, 0.193, 1.24, 2616, 143), ticks(0.111, 0.23, 0.99, 1371, 14)]), 0.51)
	r.sawn_gasp = mix([sweep(0.106, 0.536, 1.08, 1437, 6329, 0.38), {v = [[0.137, 0.379, 0.52, 104, 191, 0.89, 0.98, 0.51]]}]).merged({rate = 22050, drive = 1.4, loud = 0.93})
	r.wrist_drop = take("gore", mix([blow(0, 0.144, 1.13, 2187, 178), ticks(0.044, 0.149, 0.89, 1193, 9)]), 0.43)
	r.wrist_roll = mix([sweep(0, 0.173, 0.98, 788, 2639, 0.59), blow(0.121, 0.107, 0.99, 1637, 164), ticks(0.139, 0.16, 0.82, 944, 9)]).merged({rate = 22050, drive = 1.72, loud = 0.93})
	r.wrist_earth = mix([sweep(0, 0.43, 0.99, 221, 1843, 0.33), ticks(0.057, 0.413, 0.87, 1371, 22), blow(0.029, 0.221, 1, 896, 138)]).merged({rate = 22050, drive = 1.93, loud = 0.93})
	r.glove_skip = mix([blow(0, 0.094, 1, 1819, 211), sweep(0.026, 0.128, 0.72, 2364, 548, 0.29), ticks(0.061, 0.094, 0.32, 917, 6)]).merged({rate = 22050, drive = 1.65, loud = 0.93})
	r.ankle_jerk = mix([sweep(0, 0.148, 1, 348, 2846, 0.74), blow(0.08, 0.159, 1.19, 1573, 159), ticks(0.102, 0.134, 0.71, 1351, 8)]).merged({rate = 22050, drive = 1.81, loud = 0.93})
	r.wet_pocket = take("gore", mix([ticks(0, 0.353, 1.03, 1429, 22), sweep(0.05, 0.372, 0.87, 2217, 324, 0.51), steel(0.246, 0.41, 1967)]), 0.38)
	r.rounds_home = mix([steel(0, 0.84, 3271), steel(0.043, 0.71, 2941), steel(0.09, 0.61, 2265),
		blow(0.126, 0.129, 1.04, 1492, 164), ticks(0.093, 0.172, 0.59, 2718, 11)]).merged({rate = 22050, drive = 1.89, loud = 0.93})
	r.glove_drum = mix([blow(0, 0.074, 1, 1739, 235), blow(0.068, 0.069, 0.85, 1329, 181), blow(0.13, 0.076, 0.68, 2146, 296)]).merged({rate = 22050, drive = 1.68, loud = 0.93})

static func hose_sounds(r: Dictionary) -> void:
	r.reel_glass = mix([blow(0, 0.106, 1.24, 3921, 269), ticks(0.012, 0.396, 1.21, 5472, 25), steel(0.106, 0.91, 1719),
		ring(0.112, 0.467, 0.83, 914), steel(0.264, 0.88, 1749), ring(0.266, 0.49, 0.84, 928)]).merged({rate = 22050, drive = 1.87, loud = 0.93})
	r.box_fall = mix([blow(0, 0.241, 1.21, 2313, 108), steel(0.041, 0.91, 1062), ticks(0.087, 0.257, 0.79, 1418, 13)]).merged({rate = 22050, drive = 2.03, loud = 0.93})
	r.drag_canvas = mix([sweep(0, 0.235, 1.05, 2678, 494, 0.41), ticks(0.041, 0.167, 0.76, 1463, 16), ring(0.037, 0.19, 0.29, 637)]).merged({rate = 22050, drive = 1.76, loud = 0.93})
	r.reel_grip = mix([sweep(0, 0.264, 0.89, 3291, 337, 0.66), blow(0.112, 0.161, 1, 1776, 169), steel(0.162, 0.53, 1354)]).merged({rate = 22050, drive = 1.82, loud = 0.93})
	r.valve_start = mix([steel(0, 0.75, 1337), blow(0, 0.166, 1.25, 1697, 139), sweep(0.035, 0.175, 1, 294, 1273, 0.57)]).merged({rate = 22050, drive = 1.87, loud = 0.93})
	r.hose_kick = mix([blow(0, 0.189, 1.3, 1361, 86), blow(0.049, 0.127, 1.04, 812, 129), sweep(0.012, 0.34, 1.14, 536, 3629, 0.46)]).merged({rate = 22050, drive = 2.04, loud = 0.93})
	r.nozzle_roar = mix([sweep(0, 1.97, 1, 214, 1064, 0.38), sweep(0.31, 1.88, 1, 1836, 277, 0.46), ticks(0.11, 2.06, 0.61, 533, 81)]).merged({rate = 22050, drive = 1.81, loud = 0.93, sustain = true, broken = true})
	r.wet_wall = mix([sweep(0, 0.246, 0.93, 4031, 661, 0.29), ticks(0.012, 0.231, 0.97, 2149, 28), blow(0, 0.131, 0.64, 1948, 209)]).merged({rate = 22050, drive = 1.61, loud = 0.93})
	r.wet_hide = take("gore", mix([sweep(0, 0.196, 1.07, 2679, 482, 0.34), ticks(0.014, 0.173, 0.96, 1161, 17), blow(0, 0.126, 1.14, 1531, 114)]), 0.39)
	r.wet_pane = mix([sweep(0, 0.269, 1.12, 5841, 716, 0.32), ticks(0.028, 0.312, 1.18, 4384, 31), ring(0.018, 0.236, 0.51, 2941)]).merged({rate = 22050, drive = 1.83, loud = 0.93})
	r.valve_shut = mix([blow(0, 0.128, 1.2, 1914, 167), steel(0.007, 0.77, 1648), sweep(0, 0.154, 0.83, 2918, 547, 0.11),
		ticks(0.075, 0.412, 0.59, 2172, 12), {t = [[0.267, 0.082, 0.52, 649, 1582, 0.003, 7]]}, {t = [[0.467, 0.073, 0.47, 819, 1882, 0.003, 8]]}]).merged({rate = 22050, drive = 1.66, loud = 0.93})
	r.brass_whip = mix([steel(0, 0.86, 1467), blow(0, 0.152, 1.24, 2453, 129), steel(0.059, 0.64, 982),
		sweep(0.019, 0.179, 0.69, 2311, 581, 0.54)]).merged({rate = 22050, drive = 1.87, loud = 0.93})
	r.canvas_end = mix([sweep(0, 0.318, 1.09, 332, 2377, 0.64), ticks(0.01, 0.259, 0.75, 1247, 19), blow(0.162, 0.163, 1.21, 1417, 132),
		{v = [[0.111, 0.329, 0.94, 136, 74, 0.49, 0.78, 0.56]]}]).merged({rate = 22050, drive = 1.86, loud = 0.93})
	r.wet_arc = mix([blow(0, 0.129, 1.26, 5849, 143), ticks(0.008, 0.337, 1.08, 4391, 37), sweep(0.044, 0.419, 1.03, 5793, 261, 0.22),
		blow(0.157, 0.126, 0.74, 3267, 147), ticks(0.234, 0.317, 0.63, 1442, 17)]).merged({rate = 22050, drive = 2.18, loud = 0.93})

static func glutton_sounds(r: Dictionary) -> void:
	r.gun_hoarse = mix([blow(0, 0.107, 1.31, 3187, 237), {v = [[0.003, 0.253, 1.28, 257, 96, 0.61, 1.14, 0.7]]}, ticks(0.018, 0.138, 0.67, 1149, 16),
		sweep(0.056, 0.247, 0.94, 2861, 367, 0.31)]).merged({rate = 22050, drive = 2.06, loud = 0.93})
	r.gun_glutton = mix([blow(0, 0.139, 1.52, 3597, 136), {v = [[0.004, 0.39, 1.32, 223, 68, 0.46, 0.88, 0.64]]}, ticks(0.023, 0.224, 0.75, 1273, 18),
		sweep(0.029, 0.358, 1.08, 2937, 196, 0.21), blow(0.036, 0.231, 0.8, 752, 91)]).merged({rate = 22050, drive = 2.22, loud = 0.93})
	r.gun_ravenous = mix([blow(0, 0.141, 1.85, 4191, 114), blow(0.012, 0.32, 1.46, 879, 66), {v = [[0.003, 0.527, 1.67, 188, 48, 0.36, 0.73, 0.64]]},
		sweep(0.024, 0.434, 1.12, 2446, 143, 0.28), ticks(0.008, 0.217, 0.78, 947, 21), {t = [[0, 0.278, 0.94, 163, 47, 0.001, 8]]}]).merged({rate = 22050, drive = 2.38, loud = 0.93})
	r.belly_grumble = mix([{v = [[0, 0.69, 1, 84, 56, 0.36, 0.62, 0.79]]}, ticks(0.065, 0.656, 0.62, 465, 18), sweep(0.293, 0.51, 0.8, 174, 782, 0.59)]).merged({rate = 22050, drive = 1.9, loud = 0.93})
	r.belly_growl = mix([{v = [[0, 0.781, 1.24, 78, 139, 0.27, 0.79, 0.84]]}, ticks(0.046, 0.679, 0.63, 957, 31), sweep(0.13, 0.675, 0.74, 446, 1928, 0.68)]).merged({rate = 22050, drive = 1.93, loud = 0.93})
	r.belly_whine = mix([{v = [[0, 0.341, 1, 121, 286, 0.3, 0.87, 0.53]]}, {v = [[0.284, 0.538, 0.88, 296, 179, 0.52, 1.1, 0.43]]}, sweep(0.136, 0.772, 0.59, 749, 1673, 0.71)]).merged({rate = 22050, drive = 1.63, loud = 0.93})
	r.iron_teeth = mix([steel(0, 0.87, 2119), blow(0.018, 0.113, 1.22, 1932, 156), steel(0.079, 0.74, 3147),
		{v = [[0.108, 0.496, 0.96, 171, 82, 0.41, 0.74, 0.75]]}]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.bite_snarl = mix([{v = [[0, 0.331, 1.19, 108, 241, 0.38, 0.86, 0.74]]}, sweep(0, 0.282, 0.86, 391, 2891, 0.79), ticks(0.113, 0.19, 0.67, 1436, 13)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.hand_chew = take("gore", mix([blow(0, 0.151, 1.32, 2784, 143), ticks(0.042, 0.239, 0.93, 1461, 19), {v = [[0.041, 0.412, 1, 161, 62, 0.47, 0.81, 0.69]]},
		sweep(0.18, 0.163, 0.89, 371, 2776, 0.48), sweep(0.307, 0.184, 0.77, 2593, 381, 0.42)]), 0.49)
	r.brass_chew = mix([blow(0, 0.133, 1, 942, 151), steel(0.051, 0.64, 1422), ticks(0.074, 0.253, 0.6, 948, 12),
		{v = [[0.182, 0.397, 0.87, 116, 67, 0.43, 0.57, 0.62]]}, steel(0.498, 0.63, 2944), steel(0.583, 0.48, 3446)]).merged({rate = 22050, drive = 1.89, loud = 0.93})
	r.full_burp = mix([{v = [[0, 0.371, 1, 61, 99, 0.21, 0.62, 0.91]]}, {v = [[0.275, 0.546, 1.12, 109, 49, 0.46, 0.69, 0.78]]}, ticks(0.015, 0.607, 0.64, 652, 24)]).merged({rate = 22050, drive = 2.13, loud = 0.93})
	r.meat_gulp = take("gore", mix([blow(0, 0.105, 0.9, 1637, 134), {t = [[0.051, 0.17, 0.77, 378, 91, 0.016, 7]]}, ticks(0.023, 0.181, 0.73, 714, 10),
		{v = [[0.071, 0.232, 0.88, 119, 62, 0.28, 0.69, 0.61]]}]), 0.36)
	r.snout_snap = mix([blow(0, 0.091, 1.34, 3412, 217), blow(0.021, 0.128, 1, 1473, 131), ticks(0.009, 0.094, 0.65, 2133, 8)]).merged({rate = 22050, drive = 1.94, loud = 0.93})
	r.pocket_meat = take("gore", mix([sweep(0, 0.24, 1.06, 2846, 451, 0.56), ticks(0.096, 0.192, 0.79, 1314, 13)]), 0.21)
	r.pocket_bite = take("gore", mix([blow(0.013, 0.124, 1.1, 1973, 159), ticks(0.024, 0.181, 1.07, 1137, 14), blow(0.074, 0.09, 0.91, 2812, 254)]), 0.53)
	r.floor_tear = take("gore", mix([ticks(0, 0.269, 1.13, 1128, 21), {v = [[0.014, 0.324, 1.06, 109, 67, 0.39, 0.8, 0.68]]}, sweep(0.016, 0.278, 1.15, 617, 2849, 0.61)]), 0.59)
	r.stomach_spray = take("gore", mix([{v = [[0, 0.73, 1.37, 178, 49, 0.32, 0.63, 0.94]]}, blow(0, 0.179, 1.4, 2334, 99), ticks(0.064, 0.68, 1.13, 1321, 61),
		sweep(0.061, 0.866, 1.18, 479, 2716, 0.34), blow(0.29, 0.229, 1.21, 1173, 102)]), 0.61)

static func sail_sounds(r: Dictionary) -> void:
	r.sail_lift = take("gore", mix([sweep(0, 0.412, 1.07, 514, 2349, 0.61), ticks(0.014, 0.367, 0.83, 938, 21), blow(0.282, 0.159, 1.13, 1401, 184),
		blow(0.354, 0.168, 0.87, 1794, 231)]), 0.32)
	r.sail_ribs = mix([blow(0, 0.141, 1.34, 1571, 122), ticks(0.006, 0.119, 0.86, 1043, 9), blow(0.124, 0.169, 1.31, 2192, 164),
		ticks(0.132, 0.151, 1, 1391, 11)]).merged({rate = 22050, drive = 2.17, loud = 0.93})
	r.sail_gasp = mix([{v = [[0.13, 0.399, 1, 117, 212, 0.72, 0.99, 0.5]]}, sweep(0.111, 0.451, 0.94, 803, 4143, 0.56), sweep(0.422, 0.431, 0.84, 1973, 357, 0.27)]).merged({rate = 22050, drive = 1.86, loud = 0.93})
	r.sails_open = mix([blow(0, 0.142, 1, 1627, 144), blow(0.062, 0.166, 1.23, 2419, 185), ticks(0.1, 0.231, 0.78, 1462, 15),
		sweep(0.077, 0.429, 1, 372, 2971, 0.51), blow(0.176, 0.178, 1.07, 1827, 119)]).merged({rate = 22050, drive = 1.93, loud = 0.93})
	r.sail_beat = mix([sweep(0, 0.483, 1.27, 151, 1047, 0.44), {t = [[0.042, 0.346, 0.84, 182, 47, 0.082, 4]]}, blow(0.132, 0.263, 1.17, 871, 77),
		ticks(0.277, 0.162, 0.57, 843, 11), sweep(0.279, 0.161, 0.65, 1581, 389, 0.23)]).merged({rate = 22050, drive = 1.93, loud = 0.93})
	r.beat_dust = mix([sweep(0.149, 0.399, 1, 739, 4193, 0.26), ticks(0.202, 0.311, 0.6, 2316, 13)]).merged({rate = 22050, drive = 1.46, loud = 0.93})
	r.sail_air = mix([sweep(0, 2.01, 1.07, 357, 1739, 0.51), sweep(0.44, 2.11, 0.9, 1297, 212, 0.61), ticks(0.181, 2.24, 0.41, 592, 49)]).merged({rate = 22050, drive = 1.46, loud = 0.93, sustain = true, broken = true})
	r.torn_flap = mix([sweep(0, 0.139, 1.02, 2428, 562, 0.27), blow(0.019, 0.083, 1, 1094, 225), blow(0.082, 0.072, 0.72, 1491, 183)]).merged({rate = 22050, drive = 1.77, loud = 0.93})
	r.sail_hole = mix([ticks(0, 0.119, 1.23, 2482, 16), sweep(0.003, 0.129, 0.91, 826, 4493, 0.44), blow(0.081, 0.071, 0.73, 2371, 226)]).merged({rate = 22050, drive = 1.97, loud = 0.93})
	r.sails_shut = mix([sweep(0, 0.21, 1.24, 3291, 398, 0.61), ticks(0.058, 0.194, 0.73, 1148, 11), blow(0.129, 0.146, 1.29, 1849, 129),
		blow(0.167, 0.14, 0.81, 736, 194)]).merged({rate = 22050, drive = 2.06, loud = 0.93})
	r.sail_joint = take("gore", mix([ticks(0, 0.147, 1.19, 963, 13), blow(0.071, 0.177, 1.41, 1973, 153), sweep(0.016, 0.192, 0.93, 963, 2918, 0.56)]), 0.5)
	r.sail_away = mix([sweep(0.121, 0.781, 1, 2617, 267, 0.21), ticks(0.209, 0.53, 0.81, 738, 18), blow(0.204, 0.187, 0.83, 1623, 156)]).merged({rate = 22050, drive = 1.86, loud = 0.93})

static func hoist_sounds(r: Dictionary) -> void:
	r.hoist_horn = mix([ring(0, 1.18, 0.91, 247), ring(0.021, 0.941, 0.85, 331), {t = [[0, 0.967, 1, 159, 174, 0.069, 3]]},
		sweep(0.006, 0.727, 0.53, 289, 1404, 0.23)]).merged({rate = 22050, drive = 1.64, loud = 0.93})
	r.hoist_plate = mix([blow(0, 0.237, 1.38, 2863, 102), ring(0.004, 0.43, 0.91, 187), steel(0.031, 0.87, 738),
		ticks(0.082, 0.574, 0.84, 1887, 24), blow(0.147, 0.234, 0.73, 1381, 163)]).merged({rate = 22050, drive = 2.25, loud = 0.93})
	r.hoist_start = mix([blow(0, 0.238, 1.31, 1382, 109), ticks(0.042, 0.18, 0.87, 1231, 12), blow(0.34, 0.277, 1.26, 1492, 101),
		{t = [[0.359, 0.87, 0.78, 75, 227, 0.126, 4]]}, steel(0.529, 0.78, 872), ticks(0.556, 0.41, 0.93, 1712, 21)]).merged({rate = 22050, drive = 2.09, loud = 0.93})
	r.hoist_motor = mix([ring(0, 1.82, 0.91, 142), ring(0.119, 1.91, 0.54, 433), sweep(0, 2.04, 1, 291, 1043, 0.52),
		ring(0.52, 1.64, 0.89, 146), ticks(0.003, 2.16, 0.69, 611, 94)]).merged({rate = 22050, drive = 1.61, loud = 0.93, sustain = true, broken = true})
	r.hoist_load = mix([ticks(0, 1.81, 0.97, 723, 78), sweep(0.032, 2.08, 1.08, 214, 674, 0.67), ring(0, 1.72, 0.73, 99),
		ring(0.431, 1.53, 0.63, 203), ticks(0.27, 1.82, 0.5, 1496, 39)]).merged({rate = 22050, drive = 2.08, loud = 0.93, sustain = true, broken = true})
	r.rack_rung = mix([steel(0, 0.74, 1821), blow(0.003, 0.092, 1.12, 1742, 174), steel(0.053, 0.49, 1128)]).merged({rate = 22050, drive = 1.89, loud = 0.93})
	r.brake_slip = mix([blow(0, 0.138, 1.07, 1389, 103), {t = [[0.015, 0.583, 0.71, 947, 216, 0.081, 4]]}, sweep(0.033, 0.872, 1, 213, 3711, 0.38),
		ticks(0.144, 0.557, 0.74, 2741, 22)]).merged({rate = 22050, drive = 1.91, loud = 0.93})
	r.storey_air = mix([sweep(0, 1.081, 1.12, 171, 3694, 0.91), {t = [[0.024, 1.076, 0.57, 1768, 321, 0.54, 1]]}, sweep(0.33, 0.753, 0.85, 109, 863, 0.81)]).merged({rate = 22050, drive = 1.55, loud = 0.93})
	r.storey_hit = mix([blow(0, 0.424, 1.68, 2431, 76), blow(0.044, 0.49, 1.39, 782, 54), ticks(0.058, 0.928, 0.97, 1417, 59),
		sweep(0, 1.261, 1.08, 1436, 192, 0.14), blow(0.163, 0.348, 0.88, 419, 97)]).merged({rate = 22050, drive = 2.39, loud = 0.93})
	r.hoist_window = mix([blow(0, 0.124, 1.22, 3628, 241), ticks(0.016, 0.291, 1.18, 5642, 26), ring(0.011, 0.317, 0.58, 3942),
		ticks(0.121, 0.433, 0.74, 3129, 16)]).merged({rate = 22050, drive = 2.06, loud = 0.93})
	r.deck_cry = mix([{v = [[0, 0.414, 0.74, 132, 284, 0.39, 1.14, 0.69]]}, {v = [[0.303, 0.544, 1.28, 284, 96, 0.37, 0.92, 0.61]]}, sweep(0.124, 0.617, 1.04, 311, 2892, 0.72)]).merged({rate = 22050, drive = 1.9, loud = 0.93})
	r.deck_body = mix([blow(0, 0.208, 1.23, 1246, 107), blow(0.032, 0.184, 1.09, 2371, 211), ticks(0.041, 0.27, 0.69, 1326, 13),
		ring(0.036, 0.224, 0.46, 169)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.iron_pass = mix([sweep(0, 0.724, 1.21, 2423, 179, 0.32), {t = [[0, 0.616, 0.87, 634, 113, 0.055, 4]]}, blow(0.106, 0.298, 1.24, 1137, 71),
		steel(0.168, 0.7, 1279), ticks(0.191, 0.43, 0.71, 1657, 23)]).merged({rate = 22050, drive = 1.91, loud = 0.93})
	r.coat_hook = mix([ticks(0, 0.432, 1.09, 1941, 24), sweep(0.124, 0.321, 0.94, 836, 3762, 0.7), blow(0.336, 0.164, 1.43, 2462, 146),
		steel(0.346, 0.91, 1397), ticks(0.377, 0.211, 0.77, 1296, 15)]).merged({rate = 22050, drive = 1.96, loud = 0.93})
	r.hoist_stop = mix([blow(0, 0.21, 1.44, 2857, 91), blow(0.063, 0.293, 1.1, 973, 114), ticks(0.061, 0.274, 0.91, 1449, 16)]).merged({rate = 22050, drive = 2.19, loud = 0.93})
	r.buffer_spring = mix([steel(0.077, 0.76, 1176), ring(0.101, 0.461, 0.66, 427), {t = [[0.114, 0.452, 0.78, 417, 167, 0.021, 5]]},
		blow(0.246, 0.144, 0.86, 1248, 132)]).merged({rate = 22050, drive = 1.64, loud = 0.93})
	r.cable_part = mix([sweep(0, 0.244, 0.86, 812, 4551, 0.66), ticks(0.024, 0.286, 0.82, 3181, 18), blow(0.151, 0.184, 1.42, 2637, 158),
		steel(0.184, 0.97, 1041)]).merged({rate = 22050, drive = 2.11, loud = 0.93})
	r.cage_scrape = mix([sweep(0.171, 2.37, 1.13, 2784, 144, 0.21), {t = [[0.181, 1.86, 0.54, 699, 128, 0.114, 3]]}, ticks(0.194, 1.66, 0.94, 1247, 67)]).merged({rate = 22050, drive = 1.84, loud = 0.93})
	r.cage_street = mix([blow(0, 0.486, 1.29, 746, 71), blow(0.124, 0.561, 1.12, 423, 59), ticks(0.136, 0.896, 0.71, 958, 37),
		sweep(0.119, 1.32, 0.81, 1172, 124, 0.32)]).merged({rate = 22050, drive = 2.07, loud = 0.93})

static func teeth_sounds(r: Dictionary) -> void:
	r.gun_bone = mix([blow(0, 0.111, 1.51, 3128, 179), blow(0.012, 0.17, 1.09, 1443, 134), ticks(0, 0.087, 0.83, 1389, 9),
		{t = [[0.016, 0.217, 0.46, 2679, 879, 0.011, 6]]}, sweep(0.021, 0.207, 0.7, 3416, 574, 0.29)]).merged({rate = 22050, drive = 2.16, loud = 0.93})
	r.gun_shin = mix([blow(0, 0.082, 1.39, 4291, 274), ticks(0.004, 0.096, 0.92, 2381, 8), {t = [[0.013, 0.152, 0.59, 3814, 1342, 0.009, 7]]},
		sweep(0.029, 0.149, 0.86, 3714, 914, 0.21)]).merged({rate = 22050, drive = 2.11, loud = 0.93})
	r.gun_spit = take("gore", mix([blow(0, 0.108, 1.37, 2841, 179), ticks(0.007, 0.169, 1, 1346, 17), sweep(0.026, 0.261, 1.07, 3981, 347, 0.24),
		{t = [[0.024, 0.192, 0.45, 2117, 743, 0.008, 7]]}]), 0.43)
	r.gun_teeth = mix([blow(0, 0.127, 1.42, 3411, 166), ticks(0.002, 0.177, 1.11, 2237, 19), blow(0.042, 0.091, 0.92, 2671, 218),
		{t = [[0.021, 0.164, 0.38, 2718, 877, 0.007, 6]]}, {t = [[0.045, 0.187, 0.34, 3391, 1261, 0.011, 6]]}, {t = [[0.058, 0.176, 0.31, 1741, 669, 0.006, 7]]}]).merged({rate = 22050, drive = 2.13, loud = 0.93})
	r.gun_humerus = mix([blow(0, 0.132, 1.48, 2614, 154), blow(0.018, 0.294, 1.44, 861, 71), ticks(0.008, 0.144, 0.97, 1449, 13),
		{t = [[0.021, 0.298, 0.48, 1786, 576, 0.019, 5]]}, sweep(0.027, 0.34, 0.81, 1661, 168, 0.23)]).merged({rate = 22050, drive = 2.52, loud = 0.93})
	r.gun_flint = mix([blow(0, 0.119, 1.43, 3998, 172), blow(0.021, 0.148, 1.24, 2469, 218), ticks(0.018, 0.18, 0.88, 3178, 14),
		ring(0.017, 0.139, 0.55, 1442), {t = [[0.036, 0.17, 0.46, 2691, 794, 0.008, 6]]}]).merged({rate = 22050, drive = 2.26, loud = 0.93})
	r.gun_bladder = mix([blow(0, 0.161, 1.29, 1436, 107), {t = [[0.008, 0.145, 0.87, 553, 92, 0.005, 7]]}, ticks(0.021, 0.19, 0.78, 719, 13),
		sweep(0.004, 0.251, 1.19, 2081, 297, 0.21), {t = [[0.021, 0.216, 0.33, 2118, 572, 0.018, 6]]}]).merged({rate = 22050, drive = 2.07, loud = 0.93})
	r.gun_staff = mix([blow(0, 0.124, 1.4, 3184, 141), ticks(0.016, 0.131, 0.74, 1742, 9), ring(0.017, 0.58, 0.69, 397),
		ring(0.024, 0.59, 0.57, 406), {t = [[0.021, 0.319, 0.46, 2913, 837, 0.018, 6]]}]).merged({rate = 22050, drive = 1.98, loud = 0.93})
	r.gristle_pull = take("gore", mix([sweep(0, 0.327, 0.93, 419, 2131, 0.68), ticks(0.071, 0.242, 0.74, 913, 18), blow(0.168, 0.122, 1.27, 2481, 196),
		ticks(0.174, 0.207, 1, 1283, 15)]), 0.46)
	r.socket_grind = mix([sweep(0, 0.207, 1, 437, 1846, 0.38), ticks(0.011, 0.197, 0.98, 918, 22)]).merged({rate = 22050, drive = 1.87, loud = 0.93})
	r.socket_seat = mix([blow(0.057, 0.089, 1.34, 2647, 237), blow(0.097, 0.128, 1, 1246, 158), ticks(0.094, 0.219, 0.74, 1728, 11)]).merged({rate = 22050, drive = 2, loud = 0.93})
	r.ribs_open = mix([blow(0, 0.117, 1.18, 1741, 153), sweep(0.011, 0.271, 0.97, 439, 1891, 0.56), ticks(0.018, 0.243, 0.94, 1178, 19),
		blow(0.179, 0.11, 1, 2091, 237)]).merged({rate = 22050, drive = 1.69, loud = 0.93})
	r.teeth_pour = mix([ticks(0, 0.327, 1.17, 2141, 31), ticks(0.066, 0.322, 0.81, 1196, 23), sweep(0.031, 0.257, 0.65, 2134, 713, 0.51)]).merged({rate = 22050, drive = 1.71, loud = 0.93})
	r.teeth_seat = mix([blow(0, 0.133, 1.13, 1573, 212), ticks(0.018, 0.17, 1.06, 1248, 13), blow(0.075, 0.119, 0.83, 1962, 234)]).merged({rate = 22050, drive = 1.87, loud = 0.93})
	r.ribs_shut = mix([sweep(0, 0.115, 0.82, 1873, 432, 0.53), blow(0.056, 0.132, 1.34, 2361, 174), blow(0.087, 0.159, 1.09, 1141, 129),
		ticks(0.059, 0.116, 0.81, 2398, 9)]).merged({rate = 22050, drive = 2.11, loud = 0.93})
	r.tooth_grows = mix([ticks(0, 0.127, 0.81, 3412, 8), blow(0.036, 0.059, 0.76, 3289, 529), ring(0.051, 0.116, 0.46, 2481)]).merged({rate = 22050, drive = 1.51, loud = 0.93})
	r.acid_flesh = mix([sweep(0, 0.221, 0.86, 3561, 6491, 0.25), ticks(0.002, 0.217, 0.97, 2681, 23), ticks(0.009, 0.184, 0.66, 946, 9)]).merged({rate = 22050, drive = 1.46, loud = 0.93})
	r.knuckle_cup = mix([sweep(0, 0.37, 0.91, 571, 2217, 0.49), ticks(0.012, 0.19, 1, 1397, 14), ticks(0.212, 0.164, 1.07, 1793, 11),
		blow(0.288, 0.138, 0.83, 1181, 139)]).merged({rate = 22050, drive = 1.73, loud = 0.93})
	r.dice_stone = mix([blow(0, 0.081, 1.22, 2791, 252), ticks(0.016, 0.34, 1, 2111, 22), ticks(0.176, 0.322, 0.81, 1467, 9)]).merged({rate = 22050, drive = 1.87, loud = 0.93})
	r.joints_roll = mix([ticks(0, 0.129, 0.89, 1284, 13), blow(0.101, 0.093, 1.01, 1742, 147), blow(0.191, 0.092, 1.02, 2175, 211),
		blow(0.275, 0.081, 1.02, 1498, 174), blow(0.344, 0.123, 1.11, 2587, 237), blow(0.472, 0.147, 1.24, 1412, 127)]).merged({rate = 22050, drive = 1.95, loud = 0.93})

static func flag_sounds(r: Dictionary) -> void:
	r.banner_slap = mix([sweep(0, 0.344, 1, 315, 1791, 0.47), blow(0.089, 0.148, 0.91, 1514, 147), blow(0.179, 0.137, 0.54, 871, 177),
		ticks(0.11, 0.21, 0.37, 1497, 9)]).merged({rate = 22050, drive = 1.59, loud = 0.93})
	r.tape_rustle = mix([sweep(0, 0.201, 1, 1043, 4167, 0.57), ticks(0.041, 0.19, 0.61, 2173, 17), sweep(0.157, 0.243, 0.78, 2479, 644, 0.37)]).merged({rate = 22050, drive = 1.4, loud = 0.93})

static func ropes_sounds(r: Dictionary) -> void:
	r.cord_whips = mix([sweep(0, 0.19, 1, 291, 4571, 0.81), blow(0.142, 0.069, 0.91, 4341, 321), sweep(0.164, 0.191, 0.67, 2871, 219, 0.26)]).merged({rate = 22050, drive = 2.03, loud = 0.93})
	r.cord_grass = mix([blow(0, 0.128, 1.06, 1197, 159), blow(0.062, 0.113, 0.76, 1654, 214), sweep(0.012, 0.34, 0.86, 3128, 477, 0.25),
		ticks(0.037, 0.317, 0.68, 1421, 15)]).merged({rate = 22050, drive = 1.69, loud = 0.93})

static func claw_sounds(r: Dictionary) -> void:
	r.palm_dirt = mix([blow(0, 0.138, 1.26, 2179, 137), blow(0.023, 0.098, 0.76, 1238, 196), ticks(0.01, 0.213, 0.79, 1657, 14),
		sweep(0.052, 0.236, 0.66, 2241, 471, 0.31)]).merged({rate = 22050, drive = 1.92, loud = 0.93})
	r.slip_dirt = mix([sweep(0, 0.256, 1.03, 3248, 493, 0.56), ticks(0.031, 0.271, 0.92, 1497, 22), blow(0.18, 0.121, 0.64, 986, 167),
		ticks(0.171, 0.241, 0.52, 774, 11)]).merged({rate = 22050, drive = 1.78, loud = 0.93})
