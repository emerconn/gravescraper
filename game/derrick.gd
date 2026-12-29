extends Node3D
# The derrick over the shaft of an oil rig: a lattice tower 24 metres high. The next floor hangs 6 metres up, so the derrick has to be gone before the next floor comes
# down (the user, 2026-12-29: "the oil rig phases through the next floor"). `blows` tears the derrick apart: the drill shoots out of the shaft, the
# legs go one after another, and the derrick folds, topples over the nearest edge and falls into the street. Code that ends a floor asks `is_down`.
#   valves.gd        what the player does before that, and how high the pressure is (`pressure`)
#   goals.gd         when the derrick blows, on a floor where the job is done
#   floor_cleared    in arena.gd: the derrick falls quickly (`blows(true)`) if the floor ends in any other way
# The fall is worked out once, on another thread, as soon as the player is on the floor (`fold`): points at the corners of each storey, and beams between the points
# that bend, get shorter for good and break. After that the fall is only played, so every friend sees the same fall, and a friend who comes later is in the middle of the fall.
# Seconds (a little longer on the clock, see `pace`): 0 the drill, 0.4 to 1.5 the legs go, 2 the last blast throws the derrick over, 6 the derrick is over the edge, 10 the street.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Gore := preload("res://game/gore.gd")
const Wreck := preload("res://game/wreck.gd")
const Flutter := preload("res://game/flutter.gd")
const TALL := 24.0
const DEEP := 3.0 # the foot is that far below the floor
const PARTS := 6 # storeys
const NARROWS := 0.72 # how much of the derrick's width is gone at the top
const STEP := 1.0 / 30 # seconds from one picture of the fall to the next
const PULL := 14.0 # metres a second²
const CUTS := [0.4, 0.75, 1.15, 1.5] # when the legs go, on the side of the fall first
const KICK := 2.0 # when the last blast throws the derrick over
const DRAGS := 1.5 # seconds later the wreck begins to slide over the edge,
const OUT_BY := 6.4 # and by then everything should be past the edge
const MOST := 12.0
const RINGS := 14 # storeys of the well under the derrick that have steel and a lamp
const HURRY := {from = 1.1, pace = 1.7} # how the derrick falls when nobody has blown up the derrick
const DOWN := -6.5 # metres under the floor: lower than that nothing is in the way of the next floor
const THICK := {leg = 0.46, across = 0.2, ring = 0.26} # any thinner, and nobody sees the derrick fold against the dark city
const RED := "8a4a1c"
const THIN := "7a5428"
const HURTS := 45
const HOT := Color("ff6a2a") # steel that glows
const FIRES := ["ff6a18", "ffb040", "ff8a20"]
const BIG := 1.3 # times as big as `gauge` makes a dial

static var gauge_look: Array = [] # the boxes of a gauge

var arena: Node3D
var rig: Node3D
var number := 0
var c := Vector3.ZERO # the middle of the shaft, on the floor
var wide := Vector2.ONE # half the foot
var points := PackedVector3Array() # the corners of every storey from the second up, four each
var beams := [] # [from, to, how thick, how long, which way the beam bends, the boxes of both halves]
var mast := Node3D.new() # everything that falls
var foot := Node3D.new() # the storey below, which hangs down into the shaft
var stump: Node3D
var gauges: Array[Node3D] = [] # with a needle each, on all four sides
var crown := Node3D.new() # what sits on top
var rags := Node3D.new() # the chains in the wind
var torch: OmniLight3D # and the fire on the derrick while the derrick falls
var glow: OmniLight3D # the flame's light, and later the light of the burning shaft
var pressure := 0.0 # 0 to 1
var shown := 0.0 # what the needles say
var t := -1.0 # seconds since the derrick blew, or -1
var pace := 1.0
var way := Vector3.RIGHT # which way the derrick falls,
var edge := 0.0 # and how far the edge is, along that way
var fall := {} # pictures, breaks, way, over: when everything is past the edge
var asked := false
var stiff := false # past the edge the wreck keeps the same shape
var gone := false # nothing is left but the stump
var clears := false # the floor is over as soon as the derrick is down
var gaps := 0 # how many pieces of the edge are torn out already, of fall.tears
var joined := -1.0 # how far the fall was when this player came: the pieces torn out before that are gone already (wreck.gd)
var clock := 0.0

# --- What the derrick looks like ---

func setup(from: Node3D, floor_number: int, hole: Rect2i) -> void:
	rig = from
	arena = rig.arena
	number = floor_number
	name = "derrick"
	c = Vector3((hole.position.x + hole.size.x / 2.0) * Arena.CELL, 0, (hole.position.y + hole.size.y / 2.0) * Arena.CELL)
	wide = Vector2(hole.size) * Arena.CELL / 2 - Vector2.ONE * 0.4
	mast.name = "mast"
	add_child(mast)
	for part: Node3D in [crown, rags]:
		mast.add_child(part)
	foot.visible = false # until the player is up here, or the foot would hang into the floor below
	add_child(foot)
	for k in range(1, PARTS + 1):
		for i in 4:
			points.append(corner(k, i))
	for k in range(1, PARTS):
		var low := (k - 1) * 4
		for i in 4:
			beam_of(low + i, low + 4 + i, THICK.leg, RED)
			if k > 1: # nothing across where people walk
				beam_of(low + i, low + 4 + (i + 1) % 4, THICK.across, THIN)
			beam_of(low + 4 + i, low + 4 + (i + 1) % 4, THICK.ring, THIN)
	var boxes := []
	for b: Array in beams:
		var halves := halves_of(b, points[b[0]], points[b[1]])
		for k in 2:
			boxes.append([halves[k][0], halves[k][1], rig.paint.paint(b[5], 0.3)])
			b[6].append(boxes[-1])
	Arena.batch(mast, boxes)
	for b: Array in beams:
		b.append(b[6][0][3].get_instance_color(b[6][0][4]))
	boxes = []
	for i in 4:
		boxes.append(rod(corner(0, i), corner(1, i), THICK.leg, rig.paint.paint(RED, 0.3)))
		boxes.append(rod(corner(0, i), corner(1, (i + 1) % 4), THICK.across, rig.paint.paint(THIN, 0.3)))
		boxes.append(rod(corner(1, i), corner(1, (i + 1) % 4), THICK.ring, rig.paint.paint(THIN, 0.3)))
		boxes.append(rod(corner(0, i), corner(0, (i + 1) % 4), THICK.leg, rig.paint.paint("3c4146", 0.4))) # the frame the derrick stands on, which hangs under the floor
		var hung := corner(0, i) + (corner(0, i) - c).sign() * Vector3(0.36, 0, 0.36)
		boxes.append(rod(hung, hung + Vector3.UP * (DEEP - 0.1), 0.2, rig.paint.paint("4a5056", 0.4)))
		boxes.append(rod(corner(0, i), hung, 0.3, rig.paint.paint("3c4146", 0.4)))
	for k in RINGS: # steel around the walls of the well, storey under storey, with a red lamp on every ring: a falling player sees how fast
		var deep := Vector3.DOWN * (DEEP + 3.0 + k * Arena.FLOOR_H)
		var at := range(4).map(func(i: int) -> Vector3: return c + deep + Vector3([-1, 1, 1, -1][i] * (wide.x + 0.2), 0, [-1, -1, 1, 1][i] * (wide.y + 0.2)))
		for i in 4:
			boxes.append(rod(at[i], at[(i + 1) % 4], 0.34, rig.paint.paint("3c4146", 0.4)))
		boxes.append(rod(at[k % 4], at[k % 4].lerp(c + deep, 0.24), 0.2, rig.paint.paint("6a3a22", 0.3)))
		var lit: Vector3 = at[(k + 1) % 4].lerp(at[(k + 2) % 4], 0.5) + Vector3.DOWN * 0.3
		boxes.append([Transform3D(Basis(), lit.lerp(c + deep, 0.06)), Vector3(0.36, 0.3, 0.36), Arena.glow(Color("ff2a14"), 3.0)])
	Arena.batch(foot, boxes)
	for i in 4:
		gauges.append(gauge())
		mast.add_child(gauges[i])
	crown.position = c + Vector3.UP * TALL
	Arena.batch(crown, [[Transform3D(Basis(), Vector3.DOWN * 2), Vector3(2.4, 1.6, 2.4), rig.paint.paint(RED, 0.5)], rod(Vector3.ZERO, Vector3(wide.x * 0.9, 1.5, 0), 0.3, rig.paint.paint("3c4146", 0.3))])
	settle(points)

func hang(look: Dictionary, b: Variant) -> void:
	var chains := Flutter.Hangs.new(hash([arena.tower_seed, number, "derrick"]), look)
	for i in 4:
		chains.lattice(corner(4, i), corner(4, (i + 1) % 4))
	await chains.hang(rags, b)

# The corner i of the derrick, k storeys up.
func corner(k: int, i: int) -> Vector3:
	var a := wide * (1 - NARROWS * k / PARTS)
	return c + Vector3(a.x * [-1, 1, 1, -1][i], -DEEP + (TALL + DEEP) * k / PARTS, a.y * [-1, -1, 1, 1][i])

func beam_of(from: int, to: int, thick: float, color: String) -> void:
	var side := Vector3(hash([from, to, 1]) % 200 - 100, hash([from, to, 2]) % 100 - 50, hash([from, to, 3]) % 200 - 100).normalized()
	beams.append([from, to, thick, points[from].distance_to(points[to]), side, color, []])

static func rod(from: Vector3, to: Vector3, thick: float, ink: Material) -> Array:
	return [Transform3D(turned(to - from), (from + to) / 2), Vector3(thick, thick, from.distance_to(to)), ink]

static func turned(to: Vector3) -> Basis:
	var ahead := to.normalized() if to.length_squared() > 0.0001 else Vector3.UP
	return Basis.looking_at(ahead, Vector3.UP if absf(ahead.y) < 0.99 else Vector3.RIGHT)

# Both halves of a beam, as [where, how big]. A beam whose ends are too near to each other has a knee in the middle.
static func halves_of(b: Array, from: Vector3, to: Vector3) -> Array:
	var knee := (from + to) / 2
	var far := from.distance_to(to)
	if far < b[3] * 0.985:
		var ahead := (to - from) / maxf(far, 0.01)
		var aside: Vector3 = b[4] - ahead * ahead.dot(b[4])
		knee += aside.normalized() * sqrt(b[3] * b[3] - far * far) * 0.45
	return [[Transform3D(turned(knee - from), (from + knee) / 2), Vector3(b[2], b[2], from.distance_to(knee))], [Transform3D(turned(to - knee), (knee + to) / 2), Vector3(b[2], b[2], knee.distance_to(to))]]

# A dial four metres wide, from green to red, and a needle.
func gauge() -> Node3D:
	if not gauge_look:
		for k in 4:
			gauge_look.append([Transform3D(Basis(Vector3.BACK, k * PI / 4), Vector3.ZERO), Vector3(3.2, 1.33, 0.16 + k * 0.004), Arena.matte(Color("15181a"))])
			gauge_look.append([Transform3D(Basis(Vector3.BACK, k * PI / 4), Vector3.BACK * 0.06), Vector3(2.8, 1.16, 0.1 + k * 0.004), Arena.matte(Color("8c8778"))])
		for k in 11:
			var a := deg_to_rad(lerpf(210, -30, k / 10.0))
			gauge_look.append([Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0) * 1.12 + Vector3.BACK * 0.14), Vector3(0.36, 0.2, 0.06), Arena.glow(Color("48c848") if k < 5 else Color("ffb030") if k < 8 else Color("ff2410"), 1.6 if k < 8 else 3.0)])
	var dial := Node3D.new()
	Arena.batch(dial, gauge_look.map(func(b: Array) -> Array: return b.slice(0, 3)))
	var needle := Node3D.new()
	needle.name = "needle"
	needle.position.z = 0.2
	needle.add_child(Arena.mesh_box(Vector3(1.25, 0.11, 0.05), Arena.matte(Color("0c0a0a")), Vector3(0.45, 0, 0)))
	needle.add_child(Arena.mesh_box(Vector3(0.34, 0.34, 0.1), Arena.matte(Color("0c0a0a"))))
	dial.add_child(needle)
	return dial

# Puts everything where the given points say.
func settle(at: PackedVector3Array) -> void:
	for i in 4: # each gauge stands on the ring over the walkways
		var a := at[4 + i]
		var b := at[4 + (i + 1) % 4]
		var up := (at[8 + i] + at[8 + (i + 1) % 4] - a - b).normalized()
		var side := (a - b).normalized()
		var out := side.cross(up).normalized()
		if out.is_finite() and out.length_squared() > 0.5:
			gauges[i].transform = Transform3D(Basis(side, out.cross(side), out) * Basis.from_scale(Vector3.ONE * BIG), (a + b) / 2 + out.cross(side) * 1.75 * BIG + out * 0.35)
	var top := PARTS * 4 - 4
	var middle := (at[top] + at[top + 1] + at[top + 2] + at[top + 3]) / 4
	var x := (at[top + 1] - at[top]).normalized()
	var up := x.cross(at[top] - at[top + 3]).normalized()
	if up.is_finite() and up.length_squared() > 0.5:
		up = -up if fall and up.dot(middle - at[top - 4]) < 0 or not fall and up.y < 0 else up
		crown.transform = Transform3D(Basis(x, up, x.cross(up)), middle)
	for k in rig.beacons.size():
		rig.beacons[k].position = at[12 + k * 2].lerp(at[14 + k * 2 if k == 0 else 12], 0.25)

# --- The pressure ---

func _process(delta: float) -> void:
	if t >= 0 and not gone:
		if rig.drills: # like a rocket, out of the shaft and into the clouds
			rig.drills[0].position.y = 45 * t * t
			rig.drills[0].rotation.y += delta * 30
		show_fall()
	elif pressure > 0 and t < 0:
		shown = lerpf(shown, pressure, 1 - exp(-delta * 1.8))
		var trembles := shown * shown * (0.05 + 0.05 * float(pressure >= 1))
		mast.position = Vector3(randfn(0, trembles), absf(randfn(0, trembles * 0.4)), randfn(0, trembles))
	if t < 0:
		for g in gauges:
			g.get_node("needle").rotation.z = deg_to_rad(lerpf(210, -34, clampf(shown + randfn(0, 0.004 + 0.018 * shown), 0, 1.03)))

# Whether the valves have done something to the derrick (valves.gd).
func push(to: float) -> void:
	if to > pressure and t < 0:
		if pressure == 0: # what trembles all the time throws no shadow, or every lamp would draw all shadows anew in each frame (#58)
			Arena.shadeless(mast)
		pressure = to

# --- The fall ---

# As soon as the player is up here. On another thread, because all of the fall together takes a tenth of a second.
func think() -> void:
	if asked or gone:
		return
	asked = true
	var plan: Dictionary = rig.plan
	var area := Floors.area(arena.tower_seed, number).grow(-1)
	var best := INF
	for w in Floors.WAYS:
		var i := 0 if w.x else 1
		var far := (area.end[i] * Arena.CELL - c[i * 2]) if w[i] > 0 else (c[i * 2] - area.position[i] * Arena.CELL)
		if far - wide[i] < best:
			best = far - wide[i]
			way = Vector3(w.x, 0, w.y)
			edge = c.dot(way) + far + Arena.PARAPET_W
	var tops := {} # how high the wreck lies on each cell: over the walls and railings around, never through a wall or a railing
	for at: Vector2i in plan:
		if area.has_point(at):
			tops[at] = 4.2 if plan[at] == "#" or Vector3i(at.x, 1, at.y) in rig.rig.decks or plan[at] == "/" else 1.4 if plan[at] == "c" else 0.0
	var over := {}
	for at: Vector2i in tops:
		var most := 0.0
		for k in 9:
			most = maxf(most, tops.get(at + Vector2i(k % 3 - 1, k / 3 - 1), 0.0))
		over[at] = most
	var here: WeakRef = weakref(self)
	Gore.later(fold.bind(points.duplicate(), beams.map(func(b: Array) -> Array: return b.slice(0, 5)), c, way, edge, over, hash([arena.tower_seed, number, "fall"])), func(answer: Dictionary) -> void:
		if here.get_ref():
			here.get_ref().fall = answer
			while here.get_ref().gaps < answer.get("tears", []).size() and answer.tears[here.get_ref().gaps][0] * STEP <= here.get_ref().joined:
				here.get_ref().gaps += 1)

# The whole fall, from the first leg until every beam is far below the floor. Only numbers go in and come out, because another thread does the work.
# Returns pictures: where every point is, STEP apart. breaks: for each beam that broke [picture, the beam's own two points from then on]. over: the seconds until nothing is on the tower any more.
static func fold(at: PackedVector3Array, bars: Array, from: Vector3, off: Vector3, rim: float, over: Dictionary, dice: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = dice
	var speed := PackedVector3Array()
	speed.resize(at.size())
	var links := [] # [from, to, how long now, how long at first, stiff, which beam, or -1 for what only keeps the storeys square]
	for i in bars.size():
		links.append([bars[i][0], bars[i][1], bars[i][3], bars[i][3], 1.0, i])
	for k in range(1, PARTS):
		for i in 2:
			links.append([k * 4 + i, k * 4 + i + 2, at[k * 4 + i].distance_to(at[k * 4 + i + 2]), at[k * 4 + i].distance_to(at[k * 4 + i + 2]), 0.6, -1])
	var legs := order(at, off)
	var breaks := {}
	var tears := [] # where the edge goes with the steel: [picture, place]. Not looked for while the derrick falls, or a friend who came in the middle had other holes in the edge
	var pictures: Array[PackedVector3Array] = [at.duplicate()]
	var time := 0.0
	var parted := func(link: Array, kick: Vector3) -> void: # the beam flies on alone, with two new points
		link[4] = 1.0
		for k in 2:
			at.append(at[link[k]])
			speed.append(speed[link[k]] * 0.8 + kick * rng.randf_range(0.6, 1.2) + Vector3(rng.randfn(0, 2), rng.randfn(0, 1), rng.randfn(0, 2)))
			link[k] = at.size() - 1
		if link[5] >= 0:
			breaks[link[5]] = [pictures.size(), link[0], link[1]]
	while time < MOST:
		var before := time
		time += STEP
		for k in 4: # a leg goes
			if before < CUTS[k] and time >= CUTS[k]:
				for link: Array in links:
					if link[0] == legs[k] and link[5] >= 0 and link[1] == legs[k] + 4:
						parted.call(link, ((at[legs[k]] - from) * Vector3(1, 0, 1)).normalized() * 5 + Vector3.UP * 9 + off * 5)
				for i in range(4, PARTS * 4): # and the whole derrick feels the blast
					speed[i] += Vector3(rng.randfn(0, 0.7), rng.randf_range(0, 1.4), rng.randfn(0, 0.7))
		if time > KICK and time < KICK + 0.8: # the lowest storey left folds up on the side of the fall
			for link: Array in links:
				if link[1] == link[0] + 4 and link[0] in [4 + legs[0], 4 + legs[1]]:
					link[2] = move_toward(link[2], link[3] * 0.4, link[3] * STEP)
		var kicked := before < KICK and time >= KICK
		var was := at.duplicate()
		var rear := 0
		for i in range(4, at.size()):
			var v := speed[i]
			if time < CUTS[0] and i < PARTS * 4:
				continue
			var along := at[i].dot(off)
			v.y -= PULL * STEP * (0.7 if along < rim + 3 else 1.0) # big things seem to fall slowly
			if kicked:
				v += off * (0.3 + 0.26 * at[i].y) + Vector3.UP * (3.6 if along < from.dot(off) else 0.0)
			elif time > CUTS[1] and time < KICK:
				v += off * 0.4 * at[i].y * STEP
			if time > KICK + (DRAGS if i < PARTS * 4 else 0.0) and along < rim + 1.2: # what isn't past the edge yet goes there, however far that is
				var need := (rim + 1.6 - along) / maxf(OUT_BY - time - float(i >= PARTS * 4), 0.3)
				v += off * clampf((need - v.dot(off)) * 5, 0, 30) * STEP
			v *= 0.996
			speed[i] = v
			at[i] += v * STEP
		for turn in 4:
			for link: Array in links:
				var a := at[link[0]]
				var b := at[link[1]]
				var to := b - a
				var far := to.length()
				var much: float = far - link[2]
				if absf(much) < 0.004 or far < 0.001:
					continue
				if much < -0.022 * link[3] and link[2] > link[3] * 0.45 and time > KICK: # bends, and stays bent
					link[2] = maxf(link[2] * 0.96, link[3] * 0.45)
				elif much > 0.3 * link[3] and turn == 3 and link[0] < PARTS * 4 and time > KICK:
					if link[5] >= 0:
						parted.call(link, Vector3.UP)
					else:
						link[4] = 0.0
					continue
				var held: bool = link[0] < 4 # the foot stands
				var by: Vector3 = to / far * much * link[4] * (1.0 if held else 0.5) * (0.55 if much < 0 else 1.0)
				if not held:
					at[link[0]] = a + by
				at[link[1]] = b - by
		for link: Array in links: # over the edge the steel bends: a beam that is half out rests on the rim
			var a := at[link[0]]
			var b := at[link[1]]
			var out_a := a.dot(off) - rim
			var out_b := b.dot(off) - rim
			if link[0] >= 4 and out_a * out_b < 0 and time > CUTS[1]:
				var u := out_a / (out_a - out_b)
				var low := lerpf(a.y, b.y, u)
				if low < 0.5 and low > -4.0:
					at[link[0]].y += minf((0.5 - low), 0.3) * (1 - u)
					at[link[1]].y += minf((0.5 - low), 0.3) * u
		var there := true
		for i in range(4, at.size()):
			var p := at[i]
			var along := p.dot(off)
			var cell := Vector2i(floori(p.x / Arena.CELL), floori(p.z / Arena.CELL))
			var lies: float = over.get(cell, -99.0) + 0.2
			var slides := false
			if p.y < lies and p.y > lies - 5 and along < rim:
				at[i].y = minf(lies, p.y + 0.42)
				slides = true
			var v := (at[i] - was[i]) / STEP
			if slides:
				v = Vector3(v.x * 0.94, minf(v.y, 1.5), v.z * 0.94)
			speed[i] = v.limit_length(46)
			there = there and at[i].y < DOWN
			rear += int(along < rim)
			var here := at[i]
			if i >= 4 and time > KICK and tears.size() < 3 and here.y < 5 and absf(here.dot(off) - rim) < 1.4 and tears.all(func(g: Array) -> bool: return g[1].distance_to(here * Vector3(1, 0, 1)) > 5.5):
				tears.append([pictures.size(), here * Vector3(1, 0, 1)])
		if time < CUTS[0]:
			there = false
		pictures.append(at.duplicate())
		if there or time >= MOST - STEP:
			return {pictures = pictures, breaks = breaks, tears = tears, over = time, left = rear}
	return {}

# Which corner's leg goes first, second and so on: the legs on the side of the fall before the others.
static func order(at: PackedVector3Array, off: Vector3) -> Array:
	var legs := range(4)
	legs.sort_custom(func(a: int, b: int) -> bool: return at[a].dot(off) > at[b].dot(off) + 0.01 or absf(at[a].dot(off) - at[b].dot(off)) <= 0.01 and a < b)
	return legs

func is_down() -> bool:
	return gone or t >= 0 and fall.has("over") and t >= fall.over

# The derrick goes. quick: nobody has shut the valves, the floor is over in another way, and the next floor waits.
func blows(quick := false) -> void:
	if t >= 0 or gone:
		return
	if arena.coop and arena.coop.leads() and quick:
		arena.coop.net.tell("rig_falls", [number])
	begins(HURRY.from if quick else 0.0)
	pace = HURRY.pace if quick else 0.86
	arena.only_here(blast.bind(c + Vector3.UP * 0.8, 6.5, ""))
	arena.play("gusher")
	arena.play("backdraft", to_global(c), 0.7, 5)
	arena.city.bolt.glow(0.9)
	shake(1.6)
	throws(to_global(c), maxf(wide.x, wide.y) + 4.5)
	if quick: # the drill has no time to fly
		rig.drills[0].hide()

func begins(at: float) -> void:
	think()
	t = at
	mast.position = Vector3.ZERO
	Arena.shadeless(mast)
	rags.hide()
	torch = OmniLight3D.new()
	torch.light_color = Color("ff8a3a")
	torch.omni_range = 26
	torch.omni_attenuation = 0.8
	add_child(torch)
	arena.hush(rig.get_node_or_null("motor_gas_jet"))
	arena.hush(rig.get_node_or_null("motor_drill_pipe"))
	glow = rig.flare
	rig.flare = null

# For a friend who comes in the middle: how far the fall is, or less than 0 if the derrick stands.
func about() -> float:
	return 99.0 if gone else t

func catch_up(since: float) -> void:
	if since < 0 or gone or t >= 0:
		return
	if since > 9:
		is_over()
	else:
		joined = since
		begins(since)

# The friend who leads has seen the derrick go already.
func has_to_go() -> void:
	if t >= 0 and fall.has("over") and t > fall.over - 1.5:
		t = maxf(t, fall.over)
	elif not is_down():
		is_over()

# Only the stump is left, and has been for long.
func is_over(cold := false) -> void:
	gone = true
	pressure = 0.0
	for n: Node3D in [mast, foot] + rig.drills + rig.beacons:
		n.hide()
	if torch:
		torch.queue_free()
		torch = null
	rig.drills.clear()
	rig.beacons.clear()
	if not glow:
		glow = rig.flare
		rig.flare = null
	glow.visible = not cold
	leaves_stump()

func shake(much: float) -> void:
	arena.player.shake = maxf(arena.player.shake, much)

func blast(at: Vector3, reach: float, sound: String) -> void:
	arena.breaks.show_blast(to_global(at), reach, sound)

# Everybody near is thrown off the feet. The player is hurt, but never dies of the derrick.
func throws(at: Vector3, reach: float, hurts := HURTS) -> void:
	for e in arena.near(at, reach):
		if arena.is_ours(e) and not e.clinging:
			var out: Vector3 = (e.position - at) * Vector3(1, 0, 1)
			if e.boss or e.giant:
				e.stagger(out, 12)
			else:
				arena.hurl(e, out if out.length() > 0.1 else way, 15, 400)
	var me = arena.player
	var from: Vector3 = (me.position - at) * Vector3(1, 0, 1)
	if from.length() < reach and absf(me.position.y - at.y) < 6 and not me.down:
		me.hurt(mini(hurts, me.health - 1), at)
		me.fall.struck(-from.normalized() if from.length() > 0.1 else -way)

func _physics_process(delta: float) -> void:
	if arena.rig != rig or arena.over:
		return
	clock += delta
	if not foot.visible and not gone:
		foot.visible = true
		think()
	if t < 0:
		return
	if gone:
		if not arena.is_dark():
			arena.only_here(embers)
		return
	if not fall.has("over"): # the other thread isn't done yet
		return
	var before := t
	t += delta * pace
	arena.only_here(feels.bind(before))
	if is_down() and clears:
		clears = false
		arena.floor_cleared()

# --- What the fall does up here ---

func passes(at: float, before: float) -> bool:
	return before < at and t >= at

func feels(before: float) -> void:
	fountain()
	if passes(1.7, before) and rig.drills[0].visible:
		rig.drills[0].hide()
		blast(c + Vector3.UP * 75, 9, "")
	var picture := at_time(t)
	for k in 4:
		if passes(CUTS[k], before):
			var leg: Vector3 = picture[order(points, way)[k]]
			blast(leg + Vector3.DOWN, 4.5, "")
			arena.play(["front_tear", "groan_steel", "crown_break", "groan_steel"][k], to_global(leg), [0.8, 0.7, 0.8, 0.55][k], 3)
			throws(to_global(Vector3(leg.x, 0, leg.z)), 4.0, 25)
			shake(1.1)
			scraps(leg, 3)
	if passes(KICK, before):
		blast(c - way * wide.length() * 0.6 + Vector3.UP * 1.5, 7, "")
		arena.play("groan_steel", to_global(c + Vector3.UP * 6), 0.42, 6)
		arena.play("floor_rips", to_global(c + Vector3.UP * 4), 0.6, 5)
		shake(1.5)
		leaves_stump()
		foot.hide()
	burns_along(picture)
	if t > KICK and t < fall.over:
		shake(0.35 + 0.35 * clampf((t - KICK) / 2, 0, 1))
		crushes(picture)
	if t > OUT_BY and t < fall.over and passes(OUT_BY + 0.1, before):
		arena.play("hull_grind", to_global(c + way * wide.length()), 0.5, 6)
	var low: float = arena.City.STREET - global_position.y + 1.5 # and far below, the street
	if t > fall.over and drops(t - fall.over) + middle_of(fall.pictures[-1]).y < low:
		var there := middle_of(fall.pictures[-1]) + spreads(t - fall.over)
		there.y = low
		down_there(to_global(there))
		mast.hide()
		for lamp: Node3D in rig.beacons:
			lamp.hide()
		is_over()

# The steel burns on the way down, so that everybody sees which way the derrick goes.
func burns_along(picture: PackedVector3Array) -> void:
	var since := maxf(t - fall.over, 0)
	torch.position = middle_of(picture) + spreads(since) + Vector3.UP
	torch.light_energy = 9 * smoothstep(0.2, 1.5, t) * (0.8 + 0.2 * sin(clock * 27) * sin(clock * 19))
	if Engine.get_physics_frames() % 2 or t < CUTS[0]:
		return
	for k in 2:
		var b: Array = beams[randi() % beams.size()]
		var at := picture[b[0]].lerp(picture[b[1]], randf())
		if at.y > 5 + 9 * t: # the fire climbs
			continue
		var fire = arena.burst(to_global(mast.transform * at), Color(FIRES[k]), 9, 0.7 + minf(since, 2) * 0.8) # further away, bigger
		fire.burns = true
		fire.shine = 2.8
		fire.direction = Vector3.UP
		fire.spread = 50
		fire.slowest = 0.5
		fire.fastest = 4
		fire.gravity = 4.0
		fire.life = 0.7
		fire.shrinks = true

# Steel on the way over the floor: whatever stands below dies, sparks fly, and the edge goes with the steel.
func crushes(picture: PackedVector3Array) -> void:
	while gaps < fall.tears.size() and t >= fall.tears[gaps][0] * STEP:
		var torn: Vector3 = fall.tears[gaps][1]
		gaps += 1
		torn -= way * (torn.dot(way) - edge + 0.3)
		var rim := to_global(torn)
		rim.y = arena.level.position.y
		Wreck.gap(arena, rim, 5.0)
		blast(torn + Vector3.UP, 3.6, "")
		arena.play("floor_rips", rim, 0.8, 5)
		arena.play("slab_slam", rim, 0.7, 5)
		shake(1.3)
	var sparks := 0
	for i in range(4, picture.size()):
		var p := picture[i]
		var along := p.dot(way)
		if along > edge or p.y > 5.5:
			continue
		if sparks < 2 and randf() < 0.12:
			sparks += 1
			var s = arena.burst(to_global(p), Color("ffd070"), 24, 0.045)
			s.shine = 3.5
			s.direction = -way + Vector3.UP * 0.6
			s.spread = 45
			s.slowest = 4
			s.fastest = 13
			var d = arena.burst(to_global(p), Color("4a423a"), 9, 0.3)
			d.life = 1.2
			d.fastest = 4
	if Engine.get_physics_frames() % 4:
		return
	var here: Vector3 = arena.player.position
	for b: Array in beams:
		var from := to_global(picture[b[0]])
		var to := to_global(picture[b[1]])
		if minf(from.y, to.y) > global_position.y + 5.5 or b[0] < 4:
			continue
		for e in arena.get_tree().get_nodes_in_group("enemies"):
			if e.health > 0 and not e.clinging and absf(e.position.y - global_position.y) < 5 and under(e.position, from, to, 1.3) and arena.is_ours(e):
				if e.boss or e.giant:
					e.stagger(way, 14)
				else:
					arena.later.append([e.get_instance_id(), "blasted", [e.position - way + Vector3.UP * 2, 5000]])
		if not arena.player.down and arena.player.safe <= 0 and absf(here.y - global_position.y) < 5 and under(here, from, to, 1.0):
			arena.player.hurt(mini(HURTS, arena.player.health - 1), here - way * 2)
			arena.player.fall.knocked(way.cross(Vector3.UP) * signf(way.cross(Vector3.UP).dot(here - from) + 0.01))

static func under(who: Vector3, from: Vector3, to: Vector3, near: float) -> bool:
	return Geometry2D.get_closest_point_to_segment(Vector2(who.x, who.z), Vector2(from.x, from.z), Vector2(to.x, to.z)).distance_to(Vector2(who.x, who.z)) < near

# Lumps of steel that lie about for a while.
func scraps(at: Vector3, many: int) -> void:
	for k in many:
		var size := Vector3(randf_range(0.12, 0.3), randf_range(0.12, 0.3), randf_range(0.7, 2.0))
		var ink: Material = rig.paint.paint([RED, THIN, "2a2e32"][k % 3], 0.3)
		arena.gib_body(Arena.mesh_box(size, ink), Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * 3), to_global(at) + Vector3(randfn(0, 0.6), randf() * 2, randfn(0, 0.6))), AABB(-size / 2, size), ((at - c) * Vector3(1, 0, 1)).normalized() * randf_range(-3, 9) + Vector3.UP * randf_range(5, 11), ink)

# A column of blood out of the shaft, as high as a house, and the blood burns.
func fountain() -> void:
	var step := Engine.get_physics_frames()
	var much := 1 - smoothstep(4.0, 8.5, t)
	var head := to_global(c + Vector3.DOWN * 2)
	if step % 2 == 0 and much > 0.02:
		var high := step / 2 % 3
		var jet = arena.burst(head + Vector3.UP * high * 5 * much, Color(["8a0a0a", "5a0606", "b01410"][high]), 24, 0.8)
		jet.direction = Vector3.UP
		jet.spread = 5 + high * 8
		jet.slowest = 16 * much + 3
		jet.fastest = 37 * much + 5
		jet.life = 2.4
		jet.smallest = 0.4
		if t > 0.5:
			var fire = arena.burst(head + Vector3.UP * (2 + high * 7 * much), Color(FIRES[high]), 20, 1.3)
			fire.burns = true
			fire.shine = 2.6
			fire.direction = Vector3.UP
			fire.spread = 9 + high * 7
			fire.slowest = 10 * much
			fire.fastest = 27 * much + 3
			fire.gravity = 3.0
			fire.life = 1.0
			fire.shrinks = true
	if step % 6 == 0 and much > 0.02:
		var smoke = arena.burst(head + Vector3.UP * (6 + 18 * much), Color("1a1412"), 8, 2.6)
		smoke.smoke = true
		smoke.direction = Vector3.UP + Vector3(0.3, 0, 0.1)
		smoke.spread = 24
		smoke.slowest = 5
		smoke.fastest = 13
		smoke.gravity = 1.0
		smoke.life = 2.6
	if step % 5 == 0 and much > 0.1: # and all of that comes down again
		var there := head + Vector3(randfn(0, 9), 13, randfn(0, 9))
		arena.spray(there, Vector3.DOWN, 2.4)
		var drops_of_fire = arena.burst(there, Color("ff7a20"), 7, 0.24)
		drops_of_fire.shine = 3.0
		drops_of_fire.spread = 60
		drops_of_fire.fastest = 5
		drops_of_fire.gravity = -9.0
		drops_of_fire.life = 1.5
	glow.position = c + Vector3.UP * lerpf(2.5, 7, much)
	glow.light_energy = (4 + 9 * much) * (0.8 + 0.2 * sin(clock * 23) * sin(clock * 17))
	glow.omni_range = lerpf(16, 44, much)

# The shaft burns on, low enough to fit under the next floor.
func embers() -> void:
	glow.light_energy = 3.4 * (0.8 + 0.2 * sin(clock * 11) * sin(clock * 7.3))
	if Engine.get_physics_frames() % 5 == 0 and arena.player.position.distance_to(to_global(c)) < 45:
		var k := Engine.get_physics_frames() / 5
		var fire = arena.burst(to_global(corner(1, k % 4).lerp(c, randf_range(0.1, 0.7)) + Vector3.DOWN * 2.6), Color(FIRES[k % 3]), 9, 0.5)
		fire.burns = true
		fire.shine = 2.2
		fire.direction = Vector3.UP
		fire.spread = 16
		fire.slowest = 1.5
		fire.fastest = 4.2
		fire.gravity = 0.5
		fire.life = 0.8
		fire.shrinks = true
		if k % 7 == 0:
			var blood = arena.burst(to_global(c + Vector3.DOWN * 2), Color("7a0808"), 16, 0.3)
			blood.direction = Vector3.UP
			blood.spread = 24
			blood.slowest = 3
			blood.fastest = 8.5
			blood.life = 1.4

# Four burnt legs, bent outwards, none higher than two metres.
func leaves_stump() -> void:
	if stump:
		return
	stump = Node3D.new()
	add_child(stump)
	var boxes := []
	for i in 4:
		var low := corner(0, i)
		var knee := low.lerp(corner(1, i), 0.72)
		var out := ((corner(1, i) - c) * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, [0.5, -0.8, 0.3, -0.4][i])
		var tip: Vector3 = knee + Vector3.UP * [1.3, 0.7, 1.5, 0.4][i] - out * [0.9, 1.5, 0.6, 1.3][i]
		for b: Array in [[low, knee, 0.29], [knee, tip, 0.25], [low.lerp(knee, 0.3), low.lerp(corner(1, (i + 1) % 4), 0.45), 0.12], [knee, knee - out * 1.6 + Vector3.DOWN * 0.9, 0.1]]:
			boxes.append(rod(b[0], b[1], b[2], Arena.matte(Color(["1c1512", "2a1c14", "17120f"][i % 3]))))
	Arena.batch(stump, boxes)

# --- Playing the fall ---

# Where every point is so many seconds after the blast.
func at_time(when: float) -> PackedVector3Array:
	if not fall.has("over"):
		return points
	var pictures: Array = fall.pictures
	var k := clampf(when / STEP, 0, pictures.size() - 1)
	if int(k) >= pictures.size() - 1:
		return pictures[-1]
	var out: PackedVector3Array = pictures[int(k)].duplicate()
	var then: PackedVector3Array = pictures[int(k) + 1]
	for i in out.size():
		out[i] = out[i].lerp(then[i], fposmod(k, 1.0))
	return out

func middle_of(picture: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for i in range(4, PARTS * 4):
		sum += picture[i]
	return sum / (PARTS * 4 - 4)

# Past the edge the wreck only falls, turning slowly: how far down, and how far out.
func drops(since: float) -> float:
	return -minf(16 * since + PULL / 2 * since * since, 40 * since)

func spreads(since: float) -> Vector3:
	return Vector3.UP * drops(since) + way * 2.6 * since

func show_fall() -> void:
	if not fall.has("over"):
		return
	var picture := at_time(t)
	var since := maxf(t - fall.over, 0)
	if since > 0: # all in one piece from here on
		var middle := middle_of(picture)
		mast.transform = Transform3D(Basis(way.cross(Vector3.UP), -since * 0.55), middle + spreads(since)) * Transform3D(Basis(), -middle)
		if stiff:
			return
		stiff = true
	var now := int(t / STEP)
	for i in beams.size():
		var b: Array = beams[i]
		if fall.breaks.has(i) and now >= fall.breaks[i][0]:
			b[0] = fall.breaks[i][1]
			b[1] = fall.breaks[i][2]
		var halves := halves_of(b, picture[b[0]], picture[b[1]])
		var heat := smoothstep(0.3, 1.6, t) * clampf(1.25 - points[mini(b[0], points.size() - 1)].y / 20, 0.25, 1) * 0.6
		for k in 2:
			b[6][k][3].set_instance_transform(b[6][k][4], halves[k][0].scaled_local(halves[k][1]))
			b[6][k][3].set_instance_color(b[6][k][4], b[7].lerp(HOT, heat))
	settle(picture)

# A fire in the street, some cars that will never drive again, and a boom that takes a moment to come up.
func down_there(at: Vector3) -> void:
	var street: Node3D = arena.city.street
	for k in 6:
		var fire = arena.burst(at + Vector3(randfn(0, 5), 2 + k * 2, randfn(0, 5)), Color(FIRES[k % 3]), 24, 5.5)
		fire.burns = true
		fire.shine = 3.0
		fire.direction = Vector3.UP
		fire.spread = 70
		fire.slowest = 5
		fire.fastest = 26
		fire.gravity = 4.0
		fire.life = 2.2
		fire.shrinks = true
	for k in 4:
		var smoke = arena.burst(at + Vector3(randfn(0, 7), 4, randfn(0, 7)), Color("2a2420"), 16, 8.0)
		smoke.smoke = true
		smoke.direction = Vector3.UP
		smoke.spread = 55
		smoke.slowest = 5
		smoke.fastest = 22
		smoke.life = 4.5
	for s: Dictionary in street.spots:
		if not s.hidden and s.at.origin.distance_to(at) < 13:
			street.hits(s, false)
	street.heard("street_column", at, 0.7, 9)
	street.heard("slab_slam", at, 0.45, 12)
	street.heard("car_caves", at, 0.8, 6)
	arena.play("rumble", null, 0.7, 3)
	shake(0.9)
