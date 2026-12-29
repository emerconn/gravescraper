extends RefCounted
# How a helicopter flies (arrival.gd): a list of places becomes a smooth curve, the curve gets the speed that a pilot could fly there, and the body leans because
# of the forces, never because a line says so. Slower in a tight turn, nose down to go faster, nose up to brake, and nothing ever starts or stops at once.
# Everything is worked out before the flight (`fly`), and is the same on every machine.

const STEP := 1 / 60.0
const NEAR := 1.5 # metres from one point of a curve to the next
const FASTEST := 38.0 # m/s
const TURNS := 9.0 # m/s2 that a turn may push to the side: the helicopter leans by 43 degrees
const SPEEDS := 5.5 # and that the speed may change by
const CLIMBS := [18.0, 14.0] # m/s down, and up
const SOFT := 0.65 # seconds: three times this long the pilot takes from one push to the next
const TILTS := 0.7 # and the same for how the body leans
const LOOKS := 1.1 # seconds that the nose looks ahead
const PEDALS := 1.5 # radians a second that the nose turns at most
const AIR := 0.09 # how much the air pushes back, for each m/s: the nose is lower the faster the helicopter flies
const FLOATS := [[Vector3(0.11, 0.05, 0.09), 0.9, 0.0], [Vector3(0.05, 0.06, 0.06), 1.7, 2.1], [Vector3(0.02, 0.02, 0.03), 3.1, 4.0]] # how far the helicopter drifts while standing still, how quickly, and from where

var at := PackedVector3Array() # where the helicopter is, STEP apart
var yaw := PackedFloat32Array() # and where the nose points
var leans := PackedVector3Array() # what the rotor has to push against, in m/s2: the body follows a little slower than the way, because so heavy a body tilts slowly

# A smooth curve through or near all places, the points NEAR apart. wide: metres that a corner is rounded over.
static func curve(places: Array, wide := 14.0) -> PackedVector3Array:
	var line := PackedVector3Array()
	for i in range(1, places.size()):
		var a: Vector3 = places[i - 1]
		var b: Vector3 = places[i]
		var n := maxi(ceili(a.distance_to(b) / NEAR), 1)
		for k in n:
			line.append(a.lerp(b, float(k) / n))
	line.append(places[-1])
	return softened(line, wide / NEAR)

# The mean of the points around each point, three times over. The first and the last point stay.
static func softened(line: PackedVector3Array, wide: float) -> PackedVector3Array:
	var last := line.size() - 1
	for turn in 3:
		var sums := PackedVector3Array([Vector3.ZERO])
		var sum := Vector3.ZERO
		for p in line:
			sum += p
			sums.append(sum)
		var out := line.duplicate()
		for i in line.size():
			var half := mini(int(wide / 2), mini(i, last - i))
			out[i] = (sums[i + half + 1] - sums[i - half]) / (half * 2 + 1)
		line = out
	return line

# When the helicopter is at each point of a curve, in seconds. starts and ends: how fast there, in m/s.
static func times(line: PackedVector3Array, starts := 0.0, ends := 0.0) -> PackedFloat32Array:
	var n := line.size()
	var fast := PackedFloat32Array()
	fast.resize(n)
	fast.fill(FASTEST)
	for i in range(1, n - 1):
		var a := line[i] - line[i - 1]
		var b := line[i + 1] - line[i]
		var long := (a.length() + b.length()) / 2
		if long < 0.001:
			continue
		var bent := a.angle_to(b) / long if a.length() > 0.001 and b.length() > 0.001 else 0.0
		fast[i] = minf(fast[i], sqrt(TURNS / maxf(bent, 0.0001)))
		var rises := (a.y + b.y) / 2 / long
		fast[i] = minf(fast[i], CLIMBS[int(rises > 0)] / maxf(absf(rises), 0.01))
	fast[0] = minf(fast[0], starts)
	fast[n - 1] = minf(fast[n - 1], ends)
	for i in range(1, n):
		fast[i] = minf(fast[i], sqrt(fast[i - 1] ** 2 + 2 * SPEEDS * line[i].distance_to(line[i - 1])))
	for i in range(n - 2, -1, -1):
		fast[i] = minf(fast[i], sqrt(fast[i + 1] ** 2 + 2 * SPEEDS * line[i].distance_to(line[i + 1])))
	var when := PackedFloat32Array([0.0])
	for i in range(1, n):
		when.append(when[-1] + 2 * line[i].distance_to(line[i - 1]) / maxf(fast[i] + fast[i - 1], 0.1))
	return when

# legs: [from when, until when, the curve, how fast at the beginning, and at the end]. Between two legs the helicopter stands still.
# holds: [from when, until when, where the nose has to point].
func fly(legs: Array, holds: Array, long: float) -> void:
	at.clear()
	for leg: Array in legs:
		var line: PackedVector3Array = leg[2]
		var when := times(line, leg[3], leg[4])
		var stretch: float = (leg[1] - leg[0]) / when[-1]
		while at.size() * STEP < leg[0]:
			at.append(line[0])
		var i := 1
		while at.size() * STEP < leg[1]:
			var t: float = (at.size() * STEP - leg[0]) / stretch
			while i < when.size() - 1 and when[i] < t:
				i += 1
			at.append(line[i - 1].lerp(line[i], clampf(inverse_lerp(when[i - 1], when[i], t), 0, 1)))
	var goes_on: Vector3 = at[-1] - at[-2]
	while at.size() * STEP < long + 1:
		at.append(at[-1] + goes_on)
	at = softened(at, SOFT / STEP)
	points(holds)
	leans.clear()
	for i in at.size():
		var t := clampi(i, 6, at.size() - 9) * STEP # before the first and after the last place nothing is known
		leans.append(push(t) + speed(t) * Vector3(1, 0, 1) * AIR)
	leans = softened(leans, TILTS / STEP)

# Where the nose points: to where the helicopter will be soon, or where a hold says. Never faster than a pilot's feet.
func points(holds: Array) -> void:
	yaw.clear()
	var ahead := int(LOOKS / STEP)
	var now := INF
	for i in at.size():
		var off := at[mini(i + ahead, at.size() - 1)] - at[i]
		var want := atan2(-off.x, -off.z) if Vector2(off.x, off.z).length() > 3.5 else now if now != INF else 0.0
		for h: Array in holds:
			if i * STEP > h[0] and i * STEP < h[1]:
				want = h[2]
		if now == INF:
			now = want
		now += clampf(angle_difference(now, want), -PEDALS * STEP, PEDALS * STEP)
		yaw.append(now)
	var line := PackedVector3Array()
	for y in yaw:
		line.append(Vector3(y, 0, 0))
	line = softened(line, SOFT / STEP)
	for i in yaw.size():
		yaw[i] = line[i].x

func place(t: float) -> Vector3:
	var i := clampf(t / STEP, 1, at.size() - 3)
	var k := int(i)
	return at[k].cubic_interpolate(at[k + 1], at[k - 1], at[k + 2], i - k)

func speed(t: float) -> Vector3:
	return (place(t + STEP * 2) - place(t - STEP * 2)) / (STEP * 4)

# What pushes the helicopter, in m/s2.
func push(t: float) -> Vector3:
	return (place(t + STEP * 4) + place(t - STEP * 4) - place(t) * 2) / (STEP * STEP * 16)

# Where the helicopter is and how the helicopter leans. clock: seconds in the air, which never jump, for the drifting. calm: 0-1, how still the pilot holds the helicopter.
func stands(t: float, clock: float, calm: float) -> Transform3D:
	var drift := Vector3.ZERO
	var shoves := Vector3.ZERO
	for f: Array in FLOATS:
		var wave: Vector3 = f[0] * sin(clock * f[1] + f[2]) * calm
		drift += wave
		shoves -= wave * f[1] * f[1]
	var m := clampf(t / STEP, 0, leans.size() - 2)
	var lifts := leans[int(m)].lerp(leans[int(m) + 1], m - int(m)) + shoves
	lifts.y = maxf(lifts.y + 9.8, 6.0) # the rotor never pulls down
	var up := (Vector3.UP * lifts.y + (lifts * Vector3(1, 0, 1)).limit_length(lifts.y * 1.2)).normalized()
	var k := clampf(t / STEP, 0, yaw.size() - 2)
	var nose := Vector3.FORWARD.rotated(Vector3.UP, lerpf(yaw[int(k)], yaw[int(k) + 1], k - int(k)))
	var x := nose.cross(up).normalized()
	return Transform3D(Basis(x, up, x.cross(up)), place(t) + drift)
