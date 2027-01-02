extends Node3D
# What makes a floor an oil rig: walkways of steel grating a storey above the floor, other walkways hanging a storey below the floor in the shafts,
# and ramps between the walkways. The player can see and shoot through the grating, but nobody falls through the grating (Arena.GRATE).
# `lay` decides where all walkways go, when the floor's map is made (floors.gd). A node of this kind hangs on each such floor ("rig"),
# and arena.rig is the rig the player is on, or null. The rig also knows the way for everybody that walks, because here two can be on the same
# cell, one above the other.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Derrick := preload("res://game/derrick.gd")
const DERRICKS := ["gantry", "derrick"] # the plans with a derrick over the first shaft
const HIGH := 3.0 # from one level to the next. Everybody but a boss fits under a walkway
const THICK := 0.12
const LONG := 3 # cells a ramp takes
const RAIL := 1.05
const UNDER := 0.9 # metres below the middle of a ramp's cell: an enemy there isn't on the ramp but under the ramp. Only a crawler gets in so far
const KEEPS := 0.55 # metres an enemy who walks up there keeps from a side without a railing
const STEEL := ["4a5056", "3c4146", "565d64"]
const YELLOW := "c8941c"
const OIL := ["1a130c", "0c0906", "4a3419"] # black, with a brown gleam. A rig spits oil, never blood (the user, 2026-12-30)
const PLANS := { # platforms up there, shafts, and how big the shafts are
	gantry = {nodes = 7, shafts = 2, from = 6, to = 8},
	derrick = {nodes = 6, shafts = 1, from = 9, to = 11},
	stacks = {nodes = 9, shafts = 1, from = 6, to = 7},
}

static var laid := {} # the same key as in Floors.made: what goes on that map

var arena: Node3D
var number := 0
var plan := {}
var rig := {}
var nav := AStar3D.new()
var ids := {} # Vector3i(x, level, y): the point at that place
var low: Array[int] = [] # the points under the upper end of a ramp, where big enemies don't fit
var slopes := {} # cell: the points of ramps there, as [point, height]
var crates := {} # cell: the point on top of the crate there, for enemies who have fallen onto the crate
var ways_out := {} # and from under a ramp: places to get out to, the best first. By the high end, or, where that end hangs over a shaft, to the side, where the fence leaves a gap over the floor
var boxes := []
var lower := [] # the same, for what hangs below the floor
var rails := {} # the sides of walkways that have a railing, as [cell, way], while the railings are built
var under: Node3D # everything below the floor. The lower part would hang into the floor the player is on while the new floor waits overhead
var paint: RefCounted
var hangs: RefCounted # chains, ropes and torn tape in the wind (flutter.gd)
var derrick: Derrick # over the first shaft, or null
var drills: Array[Node3D] = []
var beacons: Array[Node3D] = []
var flare: OmniLight3D
var flare_at := Vector3.ZERO
var clock := 0.0
var sounding := false
var strain_in := 3.5
var speed := 1.0 # of the drill
var turned := 0.0

# --- Where the rig goes ---

static func of(tower: int, floor_number: int) -> Dictionary:
	Floors.generate(tower, floor_number)
	return laid.get(Floors.key_of(tower, floor_number), {})

# Shafts in the floor, through which the player looks down the tower. Done first, so that the rest of the map goes around the shafts.
static func shafts(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i, n: int, kind: String) -> Array[Rect2i]:
	var all: Array[Rect2i] = []
	var size: Dictionary = PLANS[kind]
	for tries in 300:
		if all.size() == size.shafts:
			break
		var most: int = size.to if tries < 150 else 6
		var least: int = size.from if tries < 150 else 5
		var hole := Rect2i(Vector2i.ZERO, Vector2i(rng.randi_range(least, most), rng.randi_range(least, most)))
		for i in 2:
			hole.position[i] = rng.randi_range(inside.position[i] + 2, maxi(inside.position[i] + 2, inside.end[i] - hole.size[i] - 2))
		if not inside.grow(-1).encloses(hole) or all.any(func(o: Rect2i) -> bool: return o.grow(3).intersects(hole)):
			continue
		var free := true
		for x in range(hole.position.x - 1, hole.end.x + 1):
			for y in range(hole.position.y - 1, hole.end.y + 1):
				free = free and not Floors.kept_clear(Vector2i(x, y), n)
		if free:
			all.append(hole)
			Floors.fill(map, hole.grow(1), ".")
			Floors.fill(map, hole, " ")
	return all

# Everything else, once the player can get everywhere on the floor. Changes the map where a ramp stands, and under the walkways.
static func lay(rng: RandomNumberGenerator, map: Dictionary, inside: Rect2i, n: int, kind: String, holes: Array[Rect2i]) -> Dictionary:
	var decks := {}
	var ramps := []
	var gates := {} # where a ramp leaves the floor, so there's no railing: [cell, way]
	var used := {} # cells of ramps
	# The derrick has a shaft alone. The drill turned in the middle of a ramp down there, and the player walked through the drill and the legs (the user)
	var own := holes[0] if holes and kind in DERRICKS else Rect2i()
	# Platforms, and a walkway from each to the nearest.
	var nodes: Array[Vector2i] = []
	for tries in 400:
		if nodes.size() >= PLANS[kind].nodes:
			break
		var at := Vector2i(rng.randi_range(inside.position.x + 1, inside.end.x - 2), rng.randi_range(inside.position.y + 1, inside.end.y - 2))
		var free := nodes.all(func(o: Vector2i) -> bool: return (o - at).length() >= 5.5)
		for x in 3:
			for y in 3:
				free = free and not Floors.kept_clear(at + Vector2i(x - 1, y - 1), n) and not own.has_point(at + Vector2i(x - 1, y - 1))
		if free:
			nodes.append(at)
			for x in 3:
				for y in 3:
					decks[Vector3i(at.x + x - 1, 1, at.y + y - 1)] = true
	for i in range(1, nodes.size()):
		var near := nodes.slice(0, i)
		near.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - nodes[i]).length_squared() < (b - nodes[i]).length_squared())
		for to: Vector2i in near.slice(0, 2 if i % 2 else 1): # and some to the next one too, so there are ways round
			for at in walk(nodes[i], to, inside, n, own):
				decks[Vector3i(at.x, 1, at.y)] = true
	for d: Vector3i in decks: # nothing under the walkway that reaches up there
		if map[Vector2i(d.x, d.z)] == "#":
			map[Vector2i(d.x, d.z)] = "c" if rng.randf() < 0.4 else "."
	# Ramps down from the platforms.
	var want := clampi(nodes.size() * 2 / 3, 2, 5)
	for turn in 3:
		for node in Floors.shuffled(nodes.duplicate(), str(rng.randi())):
			if ramps.size() >= want or ramps.any(func(r: Dictionary) -> bool: return (r.top - node).length() < 3):
				continue
			for i in 12:
				var way: Vector2i = Floors.WAYS[rng.randi() % 4]
				var top: Vector2i = node + way + Vector2i(way.y, way.x) * (rng.randi() % 3 - 1)
				var cells := range(1, LONG + 1).map(func(k: int) -> Vector2i: return top + way * k)
				var foot: Vector2i = top + way * (LONG + 1)
				if not cells.all(func(c: Vector2i) -> bool: return inside.has_point(c) and map[c] != " " and not Floors.kept_clear(c, n) and not decks.has(Vector3i(c.x, 1, c.y)) and not used.has(c)) \
					or not inside.has_point(foot) or map[foot] == " " or used.has(foot):
					continue
				for c: Vector2i in cells:
					map[c] = "/"
					used[c] = true
					for side in [Vector2i(way.y, way.x), Vector2i(-way.y, -way.x)]:
						if map.get(c + side, " ") in "#c":
							map[c + side] = "."
				map[foot] = "."
				if map.get(top, " ") in "#c": # the way out from under the high end (ways_out). A crate there shut in a zombie for good
					map[top] = "."
				used[foot] = true
				ramps.append({top = top, way = way, level = 1})
				break
	# What can't be reached comes off again.
	var reached := {}
	for r: Dictionary in ramps:
		var queue: Array[Vector3i] = [Vector3i(r.top.x, 1, r.top.y)]
		while queue:
			var at: Vector3i = queue.pop_back()
			if at in reached or at not in decks:
				continue
			reached[at] = true
			for way in Floors.WAYS:
				queue.append(at + Vector3i(way.x, 0, way.y))
	decks = reached
	# In each shaft one walkway around the edge, and one across where each ramp ends.
	for hole in holes:
		if hole == own:
			continue
		for x in range(hole.position.x, hole.end.x):
			for y in range(hole.position.y, hole.end.y):
				if x in [hole.position.x, hole.end.x - 1] or y in [hole.position.y, hole.end.y - 1]:
					decks[Vector3i(x, -1, y)] = true
		var axis := rng.randi() % 2
		var columns := Floors.shuffled(range(1, hole.size[1 - axis] - 1), str(rng.randi()))
		for k in 2:
			var way := Vector2i.ZERO
			way[axis] = 1 - k * 2
			var top := Vector2i.ZERO
			top[axis] = hole.position[axis] - 1 if k == 0 else hole.end[axis]
			top[1 - axis] = hole.position[1 - axis] + columns[k]
			if map.get(top, " ") in "# /":
				if map.get(top, " ") != "#":
					continue
			map[top] = "."
			for i in range(hole.position[1 - axis], hole.end[1 - axis]):
				var at := top + way * (LONG + 1)
				at[1 - axis] = i
				decks[Vector3i(at.x, -1, at.y)] = true
			ramps.append({top = top, way = way, level = 0})
			gates[[top, way]] = true
	for r: Dictionary in ramps: # nobody walks through a ramp, and only under the ramp's upper end
		if r.level == 0:
			for k: int in [2, 3]:
				var c: Vector2i = r.top + r.way * k
				decks.erase(Vector3i(c.x, -1, c.y))
	return {decks = decks, ramps = ramps, gates = gates, holes = holes, nodes = nodes, kind = kind}

# The cells from here to there, never over the stairs, where the shops come up, or through the derrick.
static func walk(from: Vector2i, to: Vector2i, inside: Rect2i, n: int, derricks: Rect2i) -> Array[Vector2i]:
	var back := {to: to}
	var queue: Array[Vector2i] = [to]
	var i := 0
	while i < queue.size():
		var at := queue[i]
		i += 1
		if at == from:
			var all: Array[Vector2i] = []
			while at != to:
				all.append(at)
				at = back[at]
			return all
		for way in Floors.WAYS:
			if at + way not in back and inside.has_point(at + way) and not Floors.kept_clear(at + way, n) and not derricks.has_point(at + way):
				back[at + way] = at
				queue.append(at + way)
	return []

# --- The way ---

func setup(from: Node3D, floor_number: int, look: Dictionary, b: Arena.Mason.Site) -> void:
	arena = from
	name = "rig"
	number = floor_number
	plan = Floors.generate(arena.tower_seed, floor_number)
	rig = of(arena.tower_seed, floor_number)
	paint = Arena.Dressing.new(look, hash([arena.tower_seed, floor_number, "rig"]))
	hangs = Arena.Flutter.Hangs.new(hash([arena.tower_seed, floor_number, "ropes"]), look)
	for at: Vector2i in plan:
		if plan[at] not in "#c /":
			add_point(Vector3i(at.x, 0, at.y))
	for d: Vector3i in rig.decks:
		add_point(d)
	for at: Vector3i in ids:
		if b.tired(): await b.go
		join(at)
	for r: Dictionary in rig.ramps:
		var last: int = ids[Vector3i(r.top.x, r.level, r.top.y)]
		for k in range(1, LONG + 1):
			var c: Vector2i = r.top + r.way * k
			var high: float = (r.level - (k - 0.5) / LONG) * HIGH
			var id := nav.get_available_point_id()
			nav.add_point(id, arena.cell_center(c.x, c.y) + Vector3.UP * high)
			nav.connect_points(last, id)
			if c not in slopes:
				slopes[c] = []
			slopes[c].append([id, high])
			ways_out[c] = [Vector3i(r.top.x, r.level - 1, r.top.y), Vector3i(c.x + r.way.y, r.level - 1, c.y + r.way.x), Vector3i(c.x - r.way.y, r.level - 1, c.y - r.way.x)]
			last = id
		var foot: Vector2i = r.top + r.way * (LONG + 1)
		nav.connect_points(last, ids[Vector3i(foot.x, r.level - 1, foot.y)])
		var beneath := Vector3i(r.top.x + r.way.x, -1, r.top.y + r.way.y)
		if r.level == 0 and beneath in ids:
			low.append(ids[beneath])
	for at: Vector2i in plan: # nobody's way goes over a crate, but an enemy who has fallen onto a crate gets down where no walkway is in the way of the head
		if plan[at] != "c":
			continue
		var down := Floors.WAYS.map(func(way: Vector2i) -> Vector3i: return Vector3i(at.x + way.x, 0, at.y + way.y)).filter(func(d: Vector3i) -> bool: return d in ids)
		var free := down.filter(func(d: Vector3i) -> bool: return d + Vector3i.UP not in rig.decks)
		crates[at] = nav.get_available_point_id()
		nav.add_point(crates[at], arena.cell_center(at.x, at.y) + Vector3.UP * Arena.CRATE_H)
		for d: Vector3i in free if free else down:
			nav.connect_points(crates[at], ids[d], false)

func add_point(at: Vector3i) -> void:
	ids[at] = nav.get_available_point_id()
	nav.add_point(ids[at], arena.cell_center(at.x, at.z) + Vector3.UP * at.y * HIGH)

func join(at: Vector3i) -> void:
	for x in range(-1, 2):
		for y in range(-1, 2):
			var to := at + Vector3i(x, 0, y)
			if to != at and to in ids and (x == 0 or y == 0 or at + Vector3i(x, 0, 0) in ids and at + Vector3i(0, 0, y) in ids):
				nav.connect_points(ids[at], ids[to])

# Something stands there, on the floor or on a walkway (level 1).
func close(at: Vector2i, level := 0) -> void:
	if Vector3i(at.x, level, at.y) in ids:
		nav.set_point_disabled(ids[Vector3i(at.x, level, at.y)])

# Half of the cell is full (half_full in arena.gd).
func weigh(at: Vector2i, much: float) -> void:
	if Vector3i(at.x, 0, at.y) in ids:
		nav.set_point_weight_scale(ids[Vector3i(at.x, 0, at.y)], much)

# A crate broke.
func open(at: Vector2i) -> void:
	var spot := Vector3i(at.x, 0, at.y)
	if spot not in ids:
		add_point(spot)
		join(spot)
	if at in crates:
		nav.remove_point(crates[at])
		crates.erase(at)

func point_at(p: Vector3) -> int:
	var local := p - global_position
	var at := Arena.cell_at(p)
	var best := -1
	var least := 2.4
	for level: int in [-1, 0, 1]:
		var off := absf(local.y - level * HIGH)
		if off < least and Vector3i(at.x, level, at.y) in ids:
			least = off
			best = ids[Vector3i(at.x, level, at.y)]
	for s: Array in slopes.get(at, []):
		if absf(local.y - s[1]) < least and local.y - s[1] > -UNDER:
			least = absf(local.y - s[1])
			best = s[0]
	if at in crates and absf(local.y - Arena.CRATE_H) < least:
		least = absf(local.y - Arena.CRATE_H)
		best = crates[at]
	for out: Vector3i in ways_out.get(at, []) if best < 0 else []:
		if out in ids and not nav.is_point_disabled(ids[out]):
			return ids[out]
	var below: int = ids.get(Vector3i(at.x, 0, at.y), -1) if best < 0 and absf(local.y - HIGH) < 1 else -1
	if below >= 0 and not nav.is_point_disabled(below): # half over the side of a walkway, on the way down. Else a crawler turned back there, and began again, for ever
		return below
	return best if best >= 0 and not nav.is_point_disabled(best) else nav.get_closest_point(local) # an enemy who cut a corner into a cell with a stand, a valve or a boiler had no way at all, and stood there

func path(from: Vector3, to: Vector3, tall := false) -> Array[Vector2i]:
	var all: Array[Vector2i] = []
	for id in low: # never shut, because sometimes there's no other way
		nav.set_point_weight_scale(id, 60 if tall else 1)
	for at in nav.get_point_path(point_at(from), point_at(to), true):
		all.append(Arena.cell_at(at))
	var here: Vector2i = arena.cell_of(from)
	if all and all[0] != here: # under a ramp, where no way goes. An enemy there has to get out from under the ramp first, and not straight through the ramp
		all.push_front(here)
	return all

# How an enemy who walks up there really goes: a crowd pushes, and a straight line cuts corners, but over a side without a railing only goes an enemy whose way leads down
# there. Else enemies fell off the walkways again and again and had to walk all the way round. A shot, a blow or a charge still sends an enemy over the side, and while
# the tower falls every enemy jumps.
func keeps_on(e: CharacterBody3D, want: Vector3) -> Vector3:
	var high := e.position.y - global_position.y
	var level := roundi(high / HIGH)
	if level == 0 or absf(high - level * HIGH) > 0.5 or arena.collapse:
		return want
	var at := Arena.cell_at(e.position)
	if Vector3i(at.x, level, at.y) not in rig.decks:
		return tips_over(e, want, at, level)
	var x := fposmod(e.position.x, Arena.CELL)
	var z := fposmod(e.position.z, Arena.CELL)
	if minf(minf(x, z), Arena.CELL - maxf(x, z)) >= KEEPS: # in the middle, as nearly always
		return want
	for i in 2:
		for way: int in [-1, 1]:
			var room := KEEPS - ((at[i] + maxi(way, 0)) * Arena.CELL - e.position[i * 2]) * way
			if room <= 0:
				continue
			var beside := at
			beside[i] += way
			if Vector3i(beside.x, level, beside.y) not in rig.decks and not (e.route.size() > 1 and e.route[1] == beside):
				want[i * 2] = way * minf(want[i * 2] * way, -room * 4)
	return want

# Half over the side means all the way over. A crawler is long, and lies on the walkway with the middle over the side already: when the way went on under the walkway, the
# crawler turned back there and began again, for ever.
func tips_over(e: CharacterBody3D, want: Vector3, at: Vector2i, level: int) -> Vector3:
	if at in slopes or Vector3i(at.x, 0, at.y) not in ids:
		return want
	var off: Vector3 = e.position - arena.cell_center(at.x, at.y)
	for way in Floors.WAYS:
		var to := Vector3(way.x, 0, way.y)
		if Vector3i(at.x + way.x, level, at.y + way.y) in rig.decks and off.dot(to) > 0.1:
			want -= to * maxf(want.dot(to) + 1.5, 0)
	return want

# Whether there's the same floor underfoot all the way on a straight line.
func is_even(from: Vector3, to: Vector3) -> bool:
	var level := roundi((from.y - global_position.y) / HIGH)
	if level != roundi((to.y - global_position.y) / HIGH):
		return false
	var steps := ceili(from.distance_to(to) / 0.5) + 1
	for k in steps + 1:
		var p := from.lerp(to, float(k) / steps)
		var at := Arena.cell_at(p)
		if Vector3i(at.x, level, at.y) not in ids and not (level == 0 and plan.get(at, " ") == "c"):
			return false
	return true

# Whether there's a walkway here to stand on, no higher than this.
func holds(p: Vector3) -> bool:
	var at := Arena.cell_at(p)
	for level: int in [-1, 1]:
		if Vector3i(at.x, level, at.y) in rig.decks and p.y - global_position.y > level * HIGH - 0.7:
			return true
	return at in slopes

# --- For everybody that flies ---

# Whether there's a walkway or a ramp over this point, and not only the sky.
func covers(p: Vector3) -> bool:
	var at := Arena.cell_at(p)
	var y := p.y - global_position.y
	return y < HIGH and Vector3i(at.x, 1, at.y) in rig.decks or slopes.get(at, []).any(func(s: Array) -> bool: return s[1] > y)

# Whether that cell is the shaft of the derrick, which the drill goes down through the whole tower. Nothing catches a player there (the user).
func is_well(at: Vector2i) -> bool:
	return rig.kind in DERRICKS and rig.holes and rig.holes[0].has_point(at)

# Whether a walkway or a ramp hangs over that cell or right beside. What is taller than a walkway hangs high (a floodlight, a chimney) can't stand there.
# Oil flies from there, lands as black stains, and gets on the player's eyes when the oil comes from right in front.
static func oils(arena: Node3D, at: Vector3, dir: Vector3, power: float) -> void:
	var close: bool = arena.player.camera.global_position.distance_to(at) < 2.4
	for k in 3:
		var some = arena.burst(at, Color(OIL[k]), int([9, 7, 3][k] * power), 0.13 if not close else 0.025) # or one block before the eyes hides everything
		some.direction = dir
		some.spread = 34
		some.fastest = 4 + 3 * power
		some.life = 1.1
	for k in clampi(roundi(power * 2), 1, 5):
		arena.stains.drops.append([at, (dir + Vector3(randfn(0, 0.3), randfn(0, 0.15), randfn(0, 0.3))).normalized() * 16, power, Engine.get_physics_frames() + 20 + randi() % 30, Color(OIL[1])])
	var seen: Vector3 = arena.player.camera.to_local(at)
	if seen.z < 0 and seen.z > -2.4 and not arena.player.suit:
		arena.hud.eyes.spatter(Vector2(0.5, 0.5) + Vector2(seen.x * 0.4, -seen.y * 0.6) / -seen.z, power, true)

static func is_under(of: Dictionary, at: Vector2i) -> bool:
	return of.get("decks", {}).keys().any(func(d: Vector3i) -> bool: return d.y > 0 and absi(d.x - at.x) < 2 and absi(d.z - at.y) < 2) \
		or of.get("ramps", []).any(func(r: Dictionary) -> bool: return r.level == 1 and range(4).any(func(k: int) -> bool: return maxi(absi(r.top.x + r.way.x * k - at.x), absi(r.top.y + r.way.y * k - at.y)) < 2))

# How something without a physics body moves on: along a walkway or a railing, and never through the steel. room: how near the flyer gets.
func glances(from: Vector3, velocity: Vector3, delta: float, room := 0.0) -> Vector3:
	for k in 3:
		var hit: Dictionary = arena.ray(from, from + velocity * delta + velocity.normalized() * room, Arena.GRATE | Arena.RAILS)
		if not hit:
			return velocity
		velocity = velocity.slide(hit.normal)
	return Vector3.ZERO

# From here into the open sky: below the walkways to the nearest gap between the walkways, and up through the gap. fat: the flyer doesn't fit between
# a crate and the steel.
func way_up(from: Vector3, fat := false) -> Array[Vector3]:
	var start := Arena.cell_at(from)
	var over := global_position.y + HIGH + RAIL + 1.0
	if not covers(from):
		return [Vector3(from.x, over, from.z)]
	var deep := from.y < global_position.y - 0.3 # in a shaft
	var low := global_position.y + (1.8 - HIGH if deep else 1.8)
	var back := {start: start}
	var queue: Array[Vector2i] = [start]
	var i := 0
	while i < queue.size():
		var at := queue[i]
		i += 1
		var here: Vector3 = arena.cell_center(at.x, at.y) + Vector3.UP * low
		if not covers(here):
			for way in Floors.WAYS: # further from the edge the flyer goes up past, with spread wings
				if covers(here + Vector3(way.x, 0, way.y) * Arena.CELL):
					here -= Vector3(way.x, 0, way.y) * 0.45
			var all: Array[Vector3] = [here, Vector3(here.x, over, here.z)]
			at = back[at]
			while at != start:
				all.push_front(arena.cell_center(at.x, at.y) + Vector3.UP * low)
				at = back[at]
			return all
		for way in Floors.WAYS:
			var to: Vector2i = at + way
			var open: bool = rig.holes.any(func(h: Rect2i) -> bool: return h.has_point(to)) if deep else arena.area.has_point(to) and (arena.map.get(to, " ") not in "#/" if not fat else not arena.grid.is_point_solid(to))
			if to not in back and open and not (deep and to in slopes):
				back[to] = at
				queue.append(to)
	return []

# --- What the rig looks like, and what the player bumps into ---

func add(size: Vector3, at: Vector3, color: String, shine := 0.5, turn := Vector3.ZERO) -> void:
	pile(Transform3D(Basis.from_euler(turn), at), size, paint.paint(color, shine))

func pile(at: Transform3D, size: Vector3, ink: Variant) -> void:
	(lower if at.origin.y < 0.01 else boxes).append([at, size, ink])

func build(top: Node3D, b: Arena.Mason.Site) -> void:
	under = Node3D.new()
	under.visible = false
	under.process_mode = PROCESS_MODE_DISABLED # so nobody bumps into the lower part either
	top.add_child(under)
	for level: int in [-1, 1]:
		var root := top if level > 0 else under
		var here := {}
		for d: Vector3i in rig.decks:
			if d.y == level:
				here[Vector2i(d.x, d.z)] = "="
		for r: Rect2i in Arena.pieces(here, "=", 99):
			var size := Vector2(r.size) * Arena.CELL
			arena.box(root, Vector3((r.position.x + r.size.x / 2.0) * Arena.CELL, level * HIGH - THICK / 2, (r.position.y + r.size.y / 2.0) * Arena.CELL), Vector3(size.x, THICK, size.y), null, Arena.GRATE)
		root.add_child(arena.city.Rain.roof(here.keys(), level * HIGH - 0.02))
		rails.clear()
		for at: Vector2i in here:
			if b.tired(): await b.go
			grating(root, at, level, here)
		if b.tired(): await b.go
		rail_off(root, level)
	for r: Dictionary in rig.ramps:
		if b.tired(): await b.go
		ramp(top if r.level > 0 else under, r)
	for node: Vector2i in rig.nodes:
		if Vector3i(node.x, 1, node.y) in rig.decks:
			legs(node)
	for hole: Rect2i in rig.holes.slice(1 if rig.kind in DERRICKS else 0):
		hangers(hole)
	if rig.holes and rig.kind in DERRICKS:
		await add_derrick(rig.holes[0], b)
	if b.tired(): await b.go
	await arena.builder.batch_slowly(top, boxes, b)
	await hangs.hang(top, b)
	await arena.builder.batch_slowly(under, lower, b)
	boxes.clear()
	lower.clear()

# This is the floor you're on now.
func let_down() -> void:
	under.visible = true
	under.process_mode = PROCESS_MODE_INHERIT
	for d in drills:
		d.visible = true

func open_side(at: Vector2i, way: Vector2i, level: int, here: Dictionary) -> bool:
	return at + way in here or rig.ramps.any(func(r: Dictionary) -> bool:
		return r.level == level and r.top == at and r.way == way or r.level - 1 == level and r.top + r.way * (LONG + 1) == at and r.way == -way)

# Whether there's a way over the edge of the floor here, up there: along a walkway, or up a ramp whose upper end is over a shaft.
func goes_over(at: Vector2i, way: Vector2i) -> bool:
	return Vector3i(at.x + way.x, 1, at.y + way.y) in rig.decks and (Vector3i(at.x, 1, at.y) in rig.decks or rig.ramps.any(func(r: Dictionary) -> bool: return r.level == 1 and r.top == at + way and r.way == -way))

func grating(root: Node3D, at: Vector2i, level: int, here: Dictionary) -> void:
	var c: Vector3 = arena.cell_center(at.x, at.y) + Vector3.UP * level * HIGH
	var lengthwise := (at.x + at.y) % 2 == 0
	for k in 8:
		var by := -0.875 + k * 0.25
		add(Vector3(1.98, 0.05, 0.094) if lengthwise else Vector3(0.094, 0.05, 1.98), c + (Vector3(0, -0.03, by) if lengthwise else Vector3(by, -0.03, 0)), STEEL[(k + at.x) % 3])
	for side: float in [-0.94, 0.94]:
		add(Vector3(0.1, 0.16, 2), c + Vector3(side, -0.1, 0), "2a2e32")
	for way in Floors.WAYS:
		if open_side(at, way, level, here):
			continue
		var out := Vector3(way.x, 0, way.y)
		var deep: bool = level < 0 or plan.get(at, " ") == " " or plan.get(at + way, " ") == " " # nothing to land on out there, or a fence in between
		var along := Vector3(absf(out.z), 0, absf(out.x))
		if not deep and hash([at, way]) % 100 < 34: # no railing here: a way to jump down, and for enemies too
			add(along * 1.96 + out.abs() * 0.12 + Vector3.UP * 0.02, c + out * 0.94, YELLOW, 0.0)
			var land := Vector3i(at.x + way.x, 0, at.y + way.y)
			if land in ids:
				nav.connect_points(ids[Vector3i(at.x, level, at.y)], ids[land], false)
			continue
		var tall := RAIL if not deep else HIGH if level > 0 else 2.85 # not above the floor, or you couldn't step onto a ramp
		if level < 0 and rig.ramps.any(func(r: Dictionary) -> bool: return r.level == 0 and r.top + r.way == at and r.way == way): # a ramp comes down right over the railing
			tall = 1.7
		arena.box(root, c + out * 1.0 + Vector3.UP * tall / 2, along * 2.0 + out.abs() * 0.12 + Vector3.UP * tall, null, Arena.FENCE)
		rails[[at, way]] = true
		if level > 0:
			hangs.rail(c + out, out)
		for y: float in [0.5, RAIL]:
			add(along * 2.0 + (Vector3.ONE - along) * 0.05, c + out * 0.96 + Vector3.UP * y, YELLOW if y == RAIL else "4a5056", 0.3)
		add(along * 2.0 + out.abs() * 0.03 + Vector3.UP * 0.14, c + out * 0.96 + Vector3.UP * 0.08, "2a2e32")
		for k: float in [-0.96, 0.0]:
			add(Vector3(0.06, RAIL, 0.06), c + out * 0.96 + along * k + Vector3.UP * RAIL / 2, "4a5056")

# The same railings again, only as high as the railings look, for everybody that flies. In long pieces, because there are hundreds.
func rail_off(root: Node3D, level: int) -> void:
	for side: Array in rails:
		var along := Vector2i(side[1].y, side[1].x).abs()
		if [side[0] - along, side[1]] in rails:
			continue
		var n := 1
		while [side[0] + along * n, side[1]] in rails:
			n += 1
		var out := Vector3(side[1].x, 0, side[1].y)
		var on := Vector3(along.x, 0, along.y)
		arena.box(root, arena.cell_center(side[0].x, side[0].y) + on * (n - 1) * Arena.CELL / 2 + out * 0.96 + Vector3.UP * (level * HIGH + RAIL / 2), on * n * Arena.CELL + out.abs() * 0.08 + Vector3.UP * RAIL, null, Arena.RAILS)

# Steps you see, a smooth slope that you walk on, and a railing on both sides.
func ramp(root: Node3D, r: Dictionary) -> void:
	var way := Vector3(r.way.x, 0, r.way.y)
	var side := way.cross(Vector3.UP)
	var top: Vector3 = arena.cell_center(r.top.x, r.top.y) + way * 1.0 + Vector3.UP * r.level * HIGH
	var long := LONG * Arena.CELL
	var points := PackedVector3Array()
	for s: float in [-1.0, 1.0]:
		for y: float in [0.0, -0.1]:
			points.append_array([top + side * s + Vector3.UP * y, top + way * long + side * s + Vector3.UP * (y - HIGH)])
	var shape := CollisionShape3D.new()
	shape.shape = ConvexPolygonShape3D.new()
	shape.shape.points = points
	root.get_node("solid%d" % Arena.GRATE).add_child(shape)
	for s: float in [-0.96, 0.96]:
		var rail := CollisionShape3D.new()
		rail.shape = ConvexPolygonShape3D.new()
		points.clear()
		for far: float in [0.0, 1.0]:
			for y: float in [0.0, RAIL]:
				for wide: float in [-0.04, 0.04]:
					points.append(top + side * (s + wide) + way * long * far + Vector3.UP * (y - HIGH * far))
		rail.shape.points = points
		root.get_node("solid%d" % Arena.RAILS).add_child(rail)
	var steps := 15
	var turned := absf(way.x) > 0
	for k in steps:
		var at := top + way * (k + 0.5) * long / steps + Vector3.DOWN * (k + 0.5) * HIGH / steps
		add(Vector3(0.3, 0.05, 1.84) if turned else Vector3(1.84, 0.05, 0.3), at, STEEL[k % 3])
		add(Vector3(0.05, 0.07, 1.84) if turned else Vector3(1.84, 0.07, 0.05), at - way * 0.17, YELLOW, 0.1)
	for s: float in [-1.0, 1.0]:
		var middle := top + way * long / 2 + Vector3.DOWN * HIGH / 2 + side * s * 0.96
		var length := sqrt(HIGH * HIGH + long * long)
		var basis_of := Basis(way, (Vector3.UP * long + way * HIGH).normalized(), side).orthonormalized() * Basis.IDENTITY
		basis_of = Basis.looking_at((way * long + Vector3.DOWN * HIGH).normalized(), Vector3.UP)
		for b: Array in [[0.0, Vector3(0.07, 0.26, length), "2a2e32"], [0.55, Vector3(0.05, 0.05, length), "4a5056"], [1.05, Vector3(0.05, 0.05, length), YELLOW]]:
			pile(Transform3D(basis_of, middle + Vector3.UP * b[0]), b[1], paint.paint(b[2], 0.4))
		for k in 5:
			var at := top + way * (k + 0.5) * long / 5 + Vector3.DOWN * (k + 0.5) * HIGH / 5 + side * s * 0.96
			add(Vector3(0.044, 1.05, 0.044), at + Vector3.UP * 0.52, "4a5056") # thinner than the rails, or both flicker
		for k in LONG: # so nobody walks off the side of the ramp
			var at := top + way * (k + 0.5) * Arena.CELL + Vector3.DOWN * (k + 0.5) * HIGH / LONG + side * s * 1.0
			var tall := 2.2 if r.level > 0 else 4.4 if k > 0 else 3.8 # never up through a walkway
			arena.box(root, at + Vector3.UP * (tall / 2 - 0.5), way.abs() * Arena.CELL + side.abs() * 0.1 + Vector3.UP * tall, null, Arena.FENCE)

# What a platform stands on, with a lamp under the platform.
func legs(node: Vector2i) -> void:
	var c: Vector3 = arena.cell_center(node.x, node.y)
	for x: float in [-2.8, 2.8]:
		for z: float in [-2.8, 2.8]:
			var at := Vector2i(node.x + int(signf(x)), node.y + int(signf(z)))
			var deep: bool = plan.get(at, " ") == " "
			add(Vector3(0.2, HIGH, 0.2), c + Vector3(x, HIGH / 2, z), "343a40")
			if deep:
				add(Vector3(0.2, 2, 0.2), c + Vector3(x, -1, z), "343a40")
			else:
				add(Vector3(0.5, 0.06, 0.5), c + Vector3(x, 0.03, z), "2a2e32")
	for z: float in [-2.8, 2.8]:
		for turn: float in [-0.46, 0.46]:
			add(Vector3(6.2, 0.07, 0.07), c + Vector3(0, HIGH * 0.5, z), "4a5056", 0.4, Vector3(0, 0, turn))
	add(Vector3(5.8, 0.22, 0.16), c + Vector3(0, HIGH - 0.25, 0), "343a40")

# Rods the walkway hangs from.
func hangers(hole: Rect2i) -> void:
	for x in range(hole.position.x, hole.end.x, 2):
		for y: int in [hole.position.y, hole.end.y - 1]:
			add(Vector3(0.07, HIGH, 0.07), Vector3((x + 0.5) * Arena.CELL, -HIGH / 2, (y + (0.02 if y == hole.position.y else 0.98)) * Arena.CELL), "565d64")
	for y in range(hole.position.y, hole.end.y, 2):
		for x: int in [hole.position.x, hole.end.x - 1]:
			add(Vector3(0.07, HIGH, 0.07), Vector3((x + (0.02 if x == hole.position.x else 0.98)) * Arena.CELL, -HIGH / 2, (y + 0.5) * Arena.CELL), "565d64")

# A lattice tower over the shaft (derrick.gd), a drill that turns in the shaft and goes down as far as the player can see, and a flame at the top of the tower.
func add_derrick(hole: Rect2i, b: Arena.Mason.Site) -> void:
	for k in 2:
		var lamp := Arena.mesh_box(Vector3(0.34, 0.34, 0.34), Arena.glow(Color("ff2a14"), 4))
		beacons.append(lamp)
		add_child(lamp)
	derrick = Derrick.new()
	add_child(derrick)
	derrick.setup(self, number, hole)
	await derrick.hang(paint.look, b)
	var tall := Derrick.TALL
	var drill := Node3D.new()
	drill.position = derrick.c
	drill.visible = false
	add_child(drill)
	drills.append(drill)
	var iron := []
	for k in 46: # further down than a falling player gets to see (last.gd)
		iron.append([Transform3D(Basis(Vector3.UP, k * 0.5), Vector3.UP * (tall - 4 - k * 2.4)), Vector3(0.46, 2.4, 0.46), paint.paint("6a7078", 0.9)])
		iron.append([Transform3D(Basis(Vector3.UP, k * 0.5), Vector3.UP * (tall - 4 - k * 2.4 - 1.2)), Vector3(0.8, 0.34, 0.8), paint.paint("3c4146", 0.9)])
		iron.append([Transform3D(Basis(Vector3.UP, k * 0.9), Vector3.UP * (tall - 4 - k * 2.4 - 0.4)), Vector3(1.6, 0.14, 0.32), paint.paint("8a9096", 0.9)])
	Arena.batch(drill, iron)
	flare_at = derrick.c + Vector3(derrick.wide.x * 0.9, tall + 1.5, 0)
	flare = Arena.lamp_of(Color("ff7a28"), 40, 5, flare_at + Vector3.UP * 2)
	flare.omni_attenuation = 0.7
	add_child(flare)

func _process(delta: float) -> void:
	clock += delta
	for d in drills if not derrick or derrick.t < 0 else []:
		d.rotation.y += delta * 2.2 * speed
		turned += delta * 0.8 * speed
		d.position.y = -fposmod(turned, 2.4)
	for i in beacons.size():
		beacons[i].visible = fposmod(clock * (1 + 2 * int(speed > 5)) + i * 0.7, 1.4) < 0.7
	if flare:
		flare.light_energy = 5 * (0.8 + 0.2 * sin(clock * 11) * sin(clock * 7.3) + 0.15 * sin(clock * 3.1))

# A high bridge can cross solid floor or another bridge. Check the actual
# height at contact, including the ramps that share a cell with a walkway.
func on_grating(point: Vector3) -> bool:
	var at: Vector2i = arena.cell_of(point)
	var y := point.y - global_position.y
	var level := roundi(y / HIGH)
	if level != 0 and absf(y - level * HIGH) < 0.52 and Vector3i(at.x, level, at.y) in rig.decks:
		return true
	for ramp: Array in slopes.get(at, []):
		if absf(y - ramp[1]) < 0.66 and (at not in plan or plan[at] == " " or absf(y) > 0.1):
			return true
	return false

func ring_deck(at: Variant, pitch: float, volume: float) -> void:
	var p: Vector3 = arena.player.position
	if not on_grating(p if at == null else at):
		return
	var cue := "deck"
	if at != null:
		volume -= 2.5
		if absf(at.y - p.y) > 1.6:
			cue = "bridge_step" if at.y > p.y else "underfoot"
	arena.play(cue, at, pitch, volume)

func rig_noise(delta: float) -> void:
	if flare:
		sounding = true
		arena.sounds.engine(self, "gas_jet", 0.94 + flare.light_energy * 0.018, -arena.danger.hush_db, to_global(flare_at))
		arena.sounds.engine(self, "drill_pipe", 0.43 + 0.41 * speed, -8.0 if speed < 0.3 else 0.0, to_global(drills[0].position))
	strain_in -= delta
	if strain_in <= 0:
		strain_in = randf_range(8, 17)
		var side: Vector3 = arena.player.position + arena.player.basis.x * [-6, 6].pick_random()
		var anchor: Vector3 = nav.get_point_position(nav.get_closest_point(to_local(side)))
		arena.play("stay", to_global(anchor), randf_range(0.68, 1.13), -arena.danger.hush_db)

func _physics_process(delta: float) -> void:
	if not under.visible and arena.player.position.y > global_position.y - 1: # you're up here, and the others aren't yet
		let_down()
	if arena.rig != self:
		if sounding:
			sounding = false
			arena.hush(get_node_or_null("motor_gas_jet"))
			arena.hush(get_node_or_null("motor_drill_pipe"))
		return
	if Engine.get_physics_frames() % 4:
		return
	rig_noise(delta * 4)
	if not flare:
		return
	arena.only_here(burn)

func burn() -> void:
	var at := to_global(flare_at)
	for k in 2:
		var fire = arena.burst(at, Color(["ff6a18", "ffb040"][k]), 5, [0.9, 0.6][k])
		fire.direction = Vector3.UP + Vector3(0.35, 0, 0.1)
		fire.spread = 14
		fire.slowest = 5
		fire.fastest = 11
		fire.gravity = 2.5
		fire.life = 0.7
		fire.shine = 2.4
		fire.shrinks = true
	if Engine.get_physics_frames() % 12 == 0:
		var smoke = arena.burst(at + Vector3.UP * 4, Color("1a1715"), 3, 1.4)
		smoke.direction = Vector3.UP + Vector3(0.5, 0, 0.2)
		smoke.spread = 18
		smoke.slowest = 3
		smoke.fastest = 6
		smoke.gravity = 1.0
		smoke.life = 2.0
