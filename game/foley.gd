extends RefCounted
# Performances for Sfx. Each take uses the shape of a recording for the surface,
# with the gesture, weight and moving resonances underneath it made here.
const Shapes := preload("res://game/shapes.gd")
const CALLS := {runner = "chase", host = "infested", spitter = "choke", brute = "bellow",
	summoner = "beckon", necromancer = "mourn", floater = "distend", gargoyle = "grate",
	boss = "bellow", hurler = "heave"}

static var calls := CALLS.values()

static func take(source: String, body: Dictionary, detail := 0.75, index := 0) -> Dictionary:
	var shapes: Array = Shapes.ALL[source]
	return {shape = shapes[index % shapes.size()], drive = 1.65, detail = detail, loud = 0.94,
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
			# The ram draws in air for the 0.7 s it stands still. The charge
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
