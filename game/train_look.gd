extends RefCounted
# What the night train (train.gd) and the railway look like: lists of boxes, [where, size, material]. The train's nose is at 0, and the train lies along -x behind the nose.

const Arena := preload("res://game/arena.gd")
const City := preload("res://game/city.gd")
const Paint := preload("res://game/paint.gd")
const CARS := 8
const CAR := 13.0 # metres
const GAP := 0.8
const LONG := CARS * (CAR + GAP)
const HALF := 1.45 # half as wide as the train
const TALL := 3.55
const RAIL := 0.8 # each rail is so far from the middle of the tracks
const WINDOWS := 7 # on each side of a car
const BAY := 1.62 # from one window to the next
const NEAR := 34.0 # so many metres of the viaduct on each side of the tower are built of real boxes, because the player sees that part from near
const END := 540.0 # and there the viaduct is lost in the haze
const SAYS := ["NOT IN SERVICE", "LAST STOP", "DEPOT", "NO RETURN"]

static var steel: Paint = Paint.thing("steel", Color("4b5054"), 0.35, 0.6)
static var rust: Paint = Paint.thing("steel", Color("5a3a28"), 0.3, 0.7)
static var shiny: Paint = Paint.thing("steel", Color("a9b0b4"), 0.6, 0.35) # the top of a rail that trains run on
static var black: Paint = Paint.thing("steel", Color("17191b"), 0.2, 0.8)
static var green: Paint = Paint.thing("steel", Color("24443a"), 0.25, 0.6)
static var cream: Paint = Paint.thing("steel", Color("b3a57f"), 0.2, 0.7)

static func at(where: Vector3, size: Vector3, mat: Material, turn := Basis()) -> Array:
	return [Transform3D(turn, where), size, mat]

# --- The train ---

static func train(seed: int) -> Array:
	var rng := Arena.seeded(seed)
	var all := []
	for i in CARS:
		var from := -i * (CAR + GAP) - CAR / 2 - 0.35
		all.append_array(car(Vector3(from, 0, 0), rng, i))
	all.append_array(nose())
	for side: float in [-1, 1]: # the red lamps at the end
		all.append(at(Vector3(-LONG - 0.3, 1.5, side * 1.05), Vector3(0.1, 0.24, 0.24), Arena.glow(Color("ff1a10"), 7)))
	return all

static func car(c: Vector3, rng: RandomNumberGenerator, i: int) -> Array:
	var all := [at(c + Vector3(0, 0.72, 0), Vector3(CAR - 0.4, 0.3, 2.3), black), at(c + Vector3(0, 0.95, 0), Vector3(CAR, 0.14, 2.86), rust),
		at(c + Vector3(0, 3.24, 0), Vector3(CAR + 0.1, 0.14, 2.96), steel), at(c + Vector3(0, 3.42, 0), Vector3(CAR - 1.4, 0.24, 1.5), black),
		at(c + Vector3(-CAR / 2 - GAP / 2, 2.05, 0), Vector3(GAP, 2.0, 1.5), black)]
	for bogie: float in [-1, 1]:
		var b := c + Vector3(bogie * 4.3, 0, 0)
		all.append(at(b + Vector3(0, 0.55, 0), Vector3(2.7, 0.24, 2.2), rust))
		for wheel: float in [-1, 1]:
			for side: float in [-1, 1]:
				var w := b + Vector3(wheel * 0.9, 0.56, side * RAIL)
				all.append(at(w, Vector3(0.82, 0.5, 0.13), steel))
				all.append(at(w, Vector3(0.5, 0.82, 0.12), steel))
	var dead := i in [3, 6] # the lamps of two cars are broken, and only the eyes shine
	for side: float in [-1, 1]:
		var z := side * (HALF - 0.05)
		all.append(at(c + Vector3(0, 1.42, z), Vector3(CAR, 0.86, 0.1), green))
		all.append(at(c + Vector3(0, 1.8, z + side * 0.02), Vector3(CAR, 0.07, 0.1), cream))
		all.append(at(c + Vector3(0, 1.16, z + side * 0.02), Vector3(CAR, 0.04, 0.1), cream))
		all.append(at(c + Vector3(0, 3.02, z), Vector3(CAR, 0.34, 0.1), green))
		for k in WINDOWS + 1:
			var wide := 0.34 if k % WINDOWS else (CAR - WINDOWS * BAY) / 2 + 0.17
			var x := (k - WINDOWS / 2.0) * BAY + (0.0 if k % WINDOWS else signf(k - 1.0) * (wide / 2 - 0.17))
			all.append(at(c + Vector3(x, 2.35, z), Vector3(wide, 1.02, 0.1), green))
		if not dead: # what shines behind the passengers
			all.append(at(c + Vector3(0, 2.35, side * 0.42), Vector3(CAR - 0.6, 1.05, 0.04), Arena.glow(Color("ffcf86") if i != 5 else Color("ff6a4a"), 0.85)))
		for k in WINDOWS:
			if rng.randf() < 0.62:
				all.append_array(passenger(c + Vector3((k - WINDOWS / 2.0 + 0.5) * BAY + rng.randf_range(-0.3, 0.3), 0, 0), side, rng, dead))
	for end: float in [-1, 1] if i else [-1]: # in front sits the driver
		all.append(at(c + Vector3(end * (CAR / 2 - 0.06), 2.05, 0), Vector3(0.1, 2.1, 2.78), green))
	return all

# A passenger who died long ago and still rides along: a dark shape in the light of the window, with eyes. Some passengers lay a hand on the glass.
static func passenger(c: Vector3, side: float, rng: RandomNumberGenerator, dead: bool) -> Array:
	var cloth: Material = Arena.matte([Color("20242c"), Color("2c2320"), Color("1c2a26"), Color("33302a")][rng.randi() % 4])
	var skin: Material = Arena.matte([Color("5b6650"), Color("6b6a58"), Color("4c5a56")][rng.randi() % 3])
	var tall := rng.randf_range(-0.1, 0.12)
	var tilt := Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12)) * Basis(Vector3.BACK, rng.randf_range(-0.22, 0.22))
	var head := c + Vector3(rng.randf_range(-0.06, 0.06), 2.44 + tall, side * 1.08)
	var all := [at(c + Vector3(0, 1.86 + tall, side * 1.05), Vector3(0.54, 0.76, 0.3), cloth, tilt), at(head, Vector3(0.27, 0.32, 0.28), skin, tilt)]
	for eye: float in [-1, 1]:
		all.append(at(head + tilt * Vector3(eye * 0.07, 0.03, side * 0.145), Vector3(0.055, 0.045, 0.02), Arena.glow(Color("ffd23a"), 6 if dead else 4)))
	if rng.randf() < 0.45: # a hand on the glass
		var arm := signf(rng.randf() - 0.5)
		all.append(at(c + Vector3(arm * 0.3, 2.14 + tall, side * 1.2), Vector3(0.13, 0.5, 0.13), cloth, Basis(Vector3.BACK, arm * -0.3)))
		all.append(at(c + Vector3(arm * 0.38, 2.45 + tall, side * 1.32), Vector3(0.15, 0.17, 0.05), skin))
	return all

# The front of the train: a flat, blind face with one eye, and a plough.
static func nose() -> Array:
	var all := [at(Vector3(-0.3, 1.45, 0), Vector3(0.14, 1.0, 2.9), green), at(Vector3(-0.3, 3.05, 0), Vector3(0.14, 0.5, 2.9), green), at(Vector3(-0.27, 1.92, 0), Vector3(0.14, 0.08, 2.92), cream),
		at(Vector3(-0.2, 1.42, 0), Vector3(0.16, 0.62, 0.62), black), at(Vector3(-0.1, 1.42, 0), Vector3(0.06, 0.44, 0.44), Arena.glow(Color("fff0c8"), 14)),
		at(Vector3(-0.21, 3.02, 0), Vector3(0.05, 0.36, 1.7), black)]
	for side: float in [-1, 1]:
		all.append(at(Vector3(-0.3, 2.4, side * 1.3), Vector3(0.14, 0.9, 0.3), green))
		all.append(at(Vector3(-0.19, 1.2, side * 1.1), Vector3(0.06, 0.16, 0.16), Arena.glow(Color("ff3020"), 6)))
		for k in 3: # the plough: boards of steel that meet in front and lead aside
			all.append(at(Vector3(0.44 - 0.41 - k * 0.05, 0.3 + k * 0.24, side * 0.74), Vector3(0.09, 0.25, 1.76), rust if k % 2 else steel, Basis(Vector3.UP, side * -0.5)))
		all.append(at(Vector3(-0.4, 0.55, side * 0.6), Vector3(0.9, 0.5, 0.2), black))
	all.append(at(Vector3(-0.3, 2.4, 0), Vector3(0.12, 0.9, 0.1), green))
	# The driver, who has been dead for longer than the passengers.
	var bone: Material = Arena.matte(Color("b9b092"))
	var coat: Material = Arena.matte(Color("1a2130"))
	all.append_array([at(Vector3(-0.75, 1.95, 0.7), Vector3(0.3, 0.6, 0.55), coat), at(Vector3(-0.72, 2.42, 0.7), Vector3(0.28, 0.3, 0.26), bone), at(Vector3(-0.72, 2.6, 0.7), Vector3(0.34, 0.1, 0.32), coat),
		at(Vector3(-0.56, 2.56, 0.7), Vector3(0.12, 0.03, 0.3), black), at(Vector3(-1.2, 2.35, 0), Vector3(0.04, 0.95, 2.6), Arena.glow(Color("d0884a"), 0.8))])
	for eye: float in [-1, 1]:
		all.append(at(Vector3(-0.575, 2.44, 0.7 + eye * 0.07), Vector3(0.02, 0.06, 0.06), Arena.glow(Color("ff5a20"), 6)))
	return all

# What sticks to the front after the train has been through a crowd: one after another, the more the train took.
static func gore(blood: Material) -> Array:
	var rng := Arena.seeded(17)
	var all := []
	for i in 9:
		all.append(at(Vector3(-0.21 + 0.004 * i, rng.randf_range(0.95, 2.0), rng.randf_range(-1.2, 1.2)), Vector3(0.03, rng.randf_range(0.2, 0.7), rng.randf_range(0.15, 0.6)), blood))
	all.append(at(Vector3(0.12, 0.92, -0.95), Vector3(0.5, 0.14, 0.14), Arena.matte(Color("5b6650")), Basis(Vector3.BACK, 0.7))) # an arm on the plough
	return all

# --- The railway ---

# The tracks on the floor and the first metres of the viaduct on both sides, around the middle of the tracks. from, to: where the floor begins and ends.
static func railway(from: float, to: float) -> Array:
	var all := []
	var long := to - from + NEAR * 2
	var middle := (from + to) / 2
	var bed: Material = Arena.matte(Color("26241f"))
	var plank: Material = Arena.matte(Color("3a2a1c"))
	var yellow: Material = Arena.matte(Color("b8922a"))
	all.append(at(Vector3(middle, 0.012, 0), Vector3(to - from, 0.036, 2.9), bed)) # soot and gravel between the rails
	for side: float in [-1, 1]:
		all.append(at(Vector3(middle, 0.16, side * RAIL), Vector3(long, 0.1, 0.05), rust))
		all.append(at(Vector3(middle, 0.225, side * RAIL), Vector3(long, 0.035, 0.09), shiny))
	var x := from - NEAR + 0.4
	while x < to + NEAR:
		all.append(at(Vector3(x, 0.07, 0), Vector3(0.24, 0.1, 2.5), plank))
		x += 0.72
	x = from + 0.6
	while x < to - 0.5: # the line nobody should stand behind
		for side: float in [-1, 1]:
			all.append(at(Vector3(x, 0.006, side * 1.86), Vector3(0.8, 0.02, 0.16), yellow))
		x += 1.3
	for out: Array in [[from - NEAR, from - 0.62], [to + 0.62, to + NEAR]]: # girders, and what holds the girders together
		var mid: float = (out[0] + out[1]) / 2
		for side: float in [-1, 1]:
			all.append(at(Vector3(mid, -0.55, side * 1.5), Vector3(out[1] - out[0], 1.0, 0.16), rust))
			all.append(at(Vector3(mid, -0.03, side * 1.5), Vector3(out[1] - out[0], 0.1, 0.44), steel))
			all.append(at(Vector3(mid, -1.06, side * 1.5), Vector3(out[1] - out[0], 0.1, 0.44), steel))
		var k: float = out[0] + 0.5
		while k < out[1]:
			all.append(at(Vector3(k, -0.6, 0), Vector3(0.14, 0.5, 2.9), steel))
			for side: float in [-1, 1]:
				all.append(at(Vector3(k, -0.55, side * 1.62), Vector3(0.1, 0.96, 0.12), rust))
			k += 2.4
	return all

# The rest of the viaduct, out to the haze: boxes for the city's own shader, [size, middle, turn, look], as `boxes` in city.gd takes. high: how high the floor lies.
static func viaduct(from: float, to: float, high: float, z: float) -> Array:
	var all := []
	var look := func(seed: float) -> Color: return Color(0.77 + seed * 0.01, 0.1, -1.0, 9999)
	for out: Array in [[from - END, from - NEAR], [to + NEAR, to + END]]:
		var mid: float = (out[0] + out[1]) / 2
		all.append([Vector3(out[1] - out[0], 1.3, 3.4), Vector3(mid, high - 0.7, z), 0.0, look.call(0)])
	var street := City.STREET
	for way: float in [-1, 1]:
		var x := (from if way < 0 else to) + way * 13.0
		while absf(x - (from + to) / 2) < END:
			for side: float in [-1, 1]: # legs that stand apart further down
				all.append([Vector3(1.0, high - street - 1.2, 1.0), Vector3(x, (high + street - 1.2) / 2, z + side * 2.1), 0.0, look.call(1)])
			var y := high - 9.0
			while y > street + 8:
				all.append([Vector3(0.6, 0.7, 4.4), Vector3(x, y, z), 0.0, look.call(2)])
				y -= 17.0
			all.append([Vector3(1.4, 1.2, 5.6), Vector3(x, high - 1.8, z), 0.0, look.call(3)])
			x += way * 27.0
	return all

# The arch at each end of the floor. The gate slides up between the posts.
static func arch(x: float, out: float) -> Array:
	var all := []
	var px := x + out * 0.3
	for side: float in [-1, 1]:
		all.append(at(Vector3(px, 2.5, side * 2.17), Vector3(0.34, 5.0, 0.32), steel))
		all.append(at(Vector3(px, 0.2, side * 2.17), Vector3(0.56, 0.4, 0.5), rust))
		all.append(at(Vector3(px, 4.62, side * 1.75), Vector3(0.2, 0.2, 0.9), steel, Basis(Vector3.RIGHT, side * -0.75)))
	all.append(at(Vector3(px, 5.02, 0), Vector3(0.4, 0.34, 4.9), steel))
	return all

static func gate() -> Array:
	var all := []
	for y: float in [0.1, 0.62, 1.12]:
		all.append(at(Vector3(0, y, 0), Vector3(0.12, 0.13, 4.0), steel))
	for k in 13:
		all.append(at(Vector3(0, 0.62, (k - 6) * 0.32), Vector3(0.06, 1.0, 0.06), black))
	for k in 4: # stripes, so that everybody sees when the gate is gone
		all.append(at(Vector3(0, 0.9, (k - 1.5) * 1.0), Vector3(0.16, 0.24, 0.5), Arena.matte(Color("b8922a"))))
	return all

# A crossing sign beside the tracks: a cross, and below the cross two lamps and a bell. Everything but the lamps, which train.gd lights.
static func crossing(where: Vector3, facing: float) -> Array:
	var white: Material = Arena.matte(Color("c9c6b8"))
	var red: Material = Arena.matte(Color("7a1a14"))
	var all := [at(where + Vector3(0, 1.5, 0), Vector3(0.12, 3.0, 0.12), steel), at(where + Vector3(0, 0.1, 0), Vector3(0.3, 0.2, 0.3), rust), at(where + Vector3(0, 3.06, 0), Vector3(0.24, 0.2, 0.24), rust),
		at(where + Vector3(0, 2.12, 0), Vector3(1.0, 0.1, 0.08), steel)]
	for turn: float in [-1, 1]:
		var lies := Basis(Vector3.BACK, turn * PI / 4)
		all.append(at(where + Vector3(0, 2.66, facing * (0.09 + 0.015 * turn)), Vector3(1.2, 0.16, 0.025), white, lies))
		for end: float in [-1, 1]:
			all.append(at(where + Vector3(0, 2.66, facing * (0.095 + 0.015 * turn)) + lies * Vector3(end * 0.5, 0, 0), Vector3(0.2, 0.165, 0.03), red, lies))
		all.append(at(where + Vector3(turn * 0.42, 2.12, facing * 0.03), Vector3(0.36, 0.36, 0.16), black))
		all.append(at(where + Vector3(turn * 0.42, 2.33, facing * 0.16), Vector3(0.36, 0.04, 0.2), black))
	return all
