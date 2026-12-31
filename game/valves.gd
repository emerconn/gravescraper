extends Node3D
# The job on every floor with a derrick: BLOW THE RIG (goals.gd). The rig drills into the tower, and the tower bleeds. The player shuts three safety valves, one up on
# the walkways, one beside the shaft and one far from there, and with every valve the rig gets angrier: the drill turns faster, the derrick trembles, the
# needles on the derrick climb, and pipes burst and throw jets of hot oil. After the third valve there are some seconds to get away (`FLEES`), and then the derrick blows
# (derrick.gd).
# This node hangs on the goal. goals.gd keeps count of `shares`: how far each valve is shut, and the last share is the time until the derrick blows.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const MANY := 3
const NOTCHES := 12 # turns of a valve until the valve is shut,
const NOTCH := 0.25 # and seconds for each
const FLEES := 9.0
const WHEEL := Vector3(0, 1.22, 0.46) # where the wheel is, seen from the foot of the standpipe, and how big the wheel is
const RIM := 0.42
const TURNS := 1.5
const JETS := 3 # pipes that burst with each valve
const HISS := 0.9 # seconds a pipe hisses,
const SPOUTS := 1.5 # and throws oil,
const REST := [1.6, 3.6] # and rests
const REACH := 1.25
const BURNS := 9 # what hot oil does to the player

static var wheel_look: Mesh

var arena: Node3D
var goal: Node3D
var fronts: Array[Vector3] = [] # where the player stands at each valve
var wheels: Array[Node3D] = []
var jets: Array[Dictionary] = [] # at, valve, t, way, stub: the pipe
var siren := 0.0
var groans := 0.0
var struck := 0.0

# b: who builds the floor bit by bit (mason.gd), and says when to rest. All of this in one go took 5 ms.
func setup(from: Node3D, plan: Dictionary, taken: Dictionary, rng: RandomNumberGenerator, b: Arena.Mason.Site) -> void:
	goal = from
	arena = goal.arena
	goal.add_child(self)
	var rig: Node3D = goal.get_parent().get_node("rig")
	var hole: Rect2i = rig.rig.holes[0]
	for spot: Array in await places(rig, plan, taken, hole, rng, b):
		if b.tired(): await b.go
		var at: Vector3 = arena.cell_center(spot[0].x, spot[0].z) + Vector3.UP * spot[0].y * rig.HIGH
		goal.spots.append(at)
		fronts.append(Vector3(spot[1].x, 0, spot[1].y))
		if spot[0].y == 0:
			taken[Vector2i(spot[0].x, spot[0].z)] = Vector2i.ZERO # nothing else goes there
		standpipe(at, fronts[-1])
	var stubs := []
	for i in goal.spots.size():
		if b.tired(): await b.go
		burst_pipes(i, plan, taken, rng, stubs)
	Arena.batch(goal, stubs)

# --- Where ---

# Three places as [cell with the level, the way out to the player]. A valve never cuts a way off: an enemy who walked through the cell can walk around the valve.
static func places(rig: Node3D, plan: Dictionary, taken: Dictionary, hole: Rect2i, rng: RandomNumberGenerator, b: Arena.Mason.Site) -> Array:
	var found := []
	var ramps := {} # cells with the end of a ramp
	for r: Dictionary in rig.rig.ramps:
		for k: int in [0, 1, rig.LONG, rig.LONG + 1]:
			ramps[r.top + r.way * k] = true
	var medkit: Array = rig.rig.nodes.filter(func(n: Vector2i) -> bool: return Vector3i(n.x, 1, n.y) in rig.rig.decks)
	var up := []
	for d: Vector3i in rig.rig.decks:
		var at := Vector2i(d.x, d.z)
		if d.y == 1 and at not in ramps and at not in medkit and not Floors.kept_clear(at, rig.number):
			up.append(d)
	var down := []
	for at: Vector2i in plan:
		if plan[at] == "." and at not in taken and at not in ramps and not Floors.kept_clear(at, rig.number):
			down.append(Vector3i(at.x, 0, at.y))
	var beside: Array = down.filter(func(d: Vector3i) -> bool: return hole.grow(2).has_point(Vector2i(d.x, d.z)))
	var stairs := Vector2(Arena.stairs_of(rig.number).cells.get_center())
	for turn in 3:
		var list: Array = [up, beside, down][turn]
		var best := []
		var most := -INF
		var many := 0
		for d: Vector3i in Floors.shuffled(list, str(rng.randi())):
			many += 1
			if many % 24 == 0 and b.tired(): await b.go
			var worth := 0.0
			if turn == 2: # as far from the other two as the floor allows
				for other: Array in found:
					worth += minf(Vector2(other[0].x - d.x, other[0].z - d.z).length(), 16)
				worth += minf(Vector2(Vector2(d.x, d.z) - stairs).length(), 9) * 0.5
			elif turn == 1:
				worth = Vector2(found[0][0].x - d.x, found[0][0].z - d.z).length() if found else 0.0
			else:
				worth = minf(Vector2(Vector2(d.x, d.z) - stairs).length(), 14)
			if d.y == 0 and d + Vector3i.UP in rig.rig.decks: # the player sees the arrow of a valve better under the open sky
				worth -= 5
			if worth <= most:
				continue
			var front := open_side(rig, d, best_view(d, hole), taken)
			if front == Vector2i.ZERO:
				continue
			most = worth
			best = [d, front]
		if best:
			found.append(best)
	return found

# Which side the wheel should face if that side is free: away from the shaft, so that the player has the derrick before the player's eyes.
static func best_view(d: Vector3i, hole: Rect2i) -> Vector2i:
	var off := Vector2(d.x, d.z) + Vector2(0.5, 0.5) - Vector2(hole.get_center())
	return Vector2i(int(signf(off.x)), 0) if absf(off.x) > absf(off.y) else Vector2i(0, int(signf(off.y)))

# A side from which the player reaches the wheel, or nothing if a valve here would be in the way: all free cells around have to stay in one piece.
static func open_side(rig: Node3D, d: Vector3i, wish: Vector2i, taken: Dictionary) -> Vector2i:
	var ring: Array[Vector3i] = []
	for off: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0)]:
		ring.append(d + Vector3i(off.x, 0, off.y))
	var free := ring.map(func(at: Vector3i) -> bool: return at in rig.ids)
	var parts := 0
	for k in 8: # where a free stretch begins. A free corner alone leads nowhere anyway
		parts += int(free[k] and not free[k - 1] and (k % 2 == 1 or free[(k + 1) % 8]))
	if parts > 1 or free.count(true) < 3:
		return Vector2i.ZERO
	for way: Vector2i in [wish] + Floors.WAYS:
		if d + Vector3i(way.x, 0, way.y) in rig.ids and (d.y or Vector2i(d.x, d.z) + way not in taken):
			return way
	return Vector2i.ZERO

# --- What stands there ---

# A pipe as thick as a leg comes up out of the floor, with a red wheel that wants to be turned.
func standpipe(at: Vector3, front: Vector3) -> void:
	var pipe := Node3D.new()
	pipe.position = at
	pipe.rotation.y = atan2(front.x, front.z)
	goal.add_child(pipe)
	var paint := Arena.Dressing.new({}, 0)
	var blocks := [[Vector3(0.78, 0.1, 0.78), Vector3(0, 0.05, 0), "2a2e32"], [Vector3(0.36, 1.0, 0.36), Vector3(0, 0.55, 0), "5a2a20"], [Vector3(0.52, 0.12, 0.52), Vector3(0, 0.82, 0), "3c4146"], [Vector3(0.5, 0.56, 0.46), Vector3(0, 1.22, 0), "6e1a14"],
			[Vector3(0.52, 0.12, 0.52), Vector3(0, 1.56, 0), "3c4146"], [Vector3(0.3, 0.34, 0.3), Vector3(0, 1.76, 0), "5a2a20"], [Vector3(0.12, 0.12, 0.3), Vector3(0, WHEEL.y, 0.32), "8a9096"]]
	for b: Array in blocks:
		paint.add(b[0], b[1], paint.paint(b[2], 0.5))
	for k in 8: # bolts
		paint.add(Vector3(0.07, 0.07, 0.07), Vector3(cos(k * PI / 4) * 0.31, 0.12, sin(k * PI / 4) * 0.31), paint.paint("8a9096", 0.7))
	Arena.batch(pipe, paint.boxes)
	var whole := MeshInstance3D.new()
	whole.mesh = wheel_mesh()
	whole.name = "wheel"
	whole.position = WHEEL
	whole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pipe.add_child(whole)
	wheels.append(whole)
	var dial := Arena.mesh_box(Vector3(0.2, 0.2, 0.2), Arena.glow(Color("ff2a14"), 3.0), Vector3(0, 2.03, 0))
	dial.name = "dial"
	pipe.add_child(dial)
	# Solid is exactly what is drawn, or blood sticks to nothing (the user). Between the spokes blood and shots fly through the wheel, which only stops people.
	Arena.hard(pipe, blocks.map(func(b: Array) -> Array: return [b[1], b[0]]))
	Arena.box(pipe, Vector3(0, WHEEL.y, 0.42), Vector3(0.6, 0.6, 0.1), null, Arena.FENCE)
	goal.rigs.append(pipe)
	goal.light(at + Vector3.UP * 2.3 + front * 0.5, Color("ff3a20"), 6.5)

# A rim, two spokes and a hub, as one thing to draw.
static func wheel_mesh() -> Mesh:
	if wheel_look:
		return wheel_look
	var wheel := Node3D.new()
	var red := Arena.matte(Color("c4140c"))
	for k in 10:
		var a := k * TAU / 10
		var part := Arena.mesh_box(Vector3(0.29, 0.085, 0.085), red, Vector3(cos(a), sin(a), 0) * RIM)
		part.rotation.z = a + PI / 2
		wheel.add_child(part)
	for k in 2:
		var spoke := Arena.mesh_box(Vector3(RIM * 2, 0.07, 0.05 + k * 0.006), red)
		spoke.rotation.z = k * PI / 2 + 0.3
		wheel.add_child(spoke)
	wheel.add_child(Arena.mesh_box(Vector3(0.16, 0.16, 0.12), Arena.matte(Color("3c4146"))))
	wheel_look = Arena.merge(wheel).mesh
	wheel.free()
	return wheel_look

# Pipes that will burst: a stub with a lid on the floor, where oil shoots up later.
func burst_pipes(i: int, plan: Dictionary, taken: Dictionary, rng: RandomNumberGenerator, stubs: Array) -> void:
	var here: Vector3 = goal.spots[i]
	var far := {} # each free cell: how far from the valve, more or less
	for at: Vector2i in plan:
		far[at] = arena.cell_center(at.x, at.y).distance_to(here * Vector3(1, 0, 1)) + rng.randf() * 6
	var free := plan.keys().filter(func(at: Vector2i) -> bool:
		return plan[at] == "." and at not in taken and far[at] > 4.0 and not Floors.kept_clear(at, goal.number) \
			and range(9).all(func(k: int) -> bool: return plan.get(at + Vector2i(k % 3 - 1, k / 3 - 1), " ") != " ")) # or the jet would throw the player off the tower
	free.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return far[a] < far[b])
	var paint := Arena.Dressing.new({}, 0)
	for k in JETS:
		if free.is_empty():
			return
		var at: Vector2i = free[0]
		free = free.filter(func(o: Vector2i) -> bool: return (o - at).length() > 2.5)
		taken[at] = Vector2i.ZERO
		var foot: Vector3 = arena.cell_center(at.x, at.y)
		for b: Array in [[Vector3(0.6, 0.05, 0.6), Vector3(0, 0.025, 0), "2a2e32"], [Vector3(0.26, 0.2, 0.26), Vector3(0, 0.13, 0), "5a2a20"], [Vector3(0.36, 0.05, 0.36), Vector3(0, 0.24, 0), "8c2018"]]:
			stubs.append([Transform3D(Basis(), foot + b[1]), b[0], paint.paint(b[2], 0.5)])
		jets.append({at = foot, valve = i, t = -rng.randf_range(0.2, 1.4) - k * 0.7, way = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU), rests = REST[0]})

# --- Playing ---

func turned(i: int) -> bool:
	return goal.shares[i] >= 1

func shut() -> int:
	return range(MANY).filter(turned).size()

func step(delta: float) -> void:
	var rig: Node3D = arena.rig
	var many := shut()
	var flees: float = goal.shares[MANY]
	for i in wheels.size():
		var to: float = goal.shares[i] * TURNS * TAU
		var before := wheels[i].rotation.z
		wheels[i].rotation.z = lerpf(before, -to, 1 - exp(-delta * 9))
		goal.lights[i].light_energy = 0.0 if turned(i) else 2.0 + 2.6 * float(fmod(goal.clock + i * 0.3, 0.9) < 0.5)
		if goal.shares[i] > goal.heard[i] + 0.05: # a player turned the wheel, here or on a friend's machine
			var here: Vector3 = goal.to_global(goal.spots[i]) + Vector3.UP * WHEEL.y
			goal.heard[i] = goal.shares[i]
			arena.play("wheel_cry", here, 0.63 + many * 0.21 + goal.shares[i] * 0.27, many * 2 - 2)
			arena.only_here(leaks.bind(here, 0.4))
	var angry := many * 0.27 + 0.19 * minf(flees * 3, 1)
	if rig.derrick:
		rig.derrick.push(angry)
	rig.speed = 1.0 + many * 2.2 + 3.0 * flees
	if many:
		arena.player.rattle(0.05 * many + 0.45 * flees)
		groans -= delta
		if groans <= 0:
			groans = randf_range(5, 9) / many
			arena.play("pipe_anger", goal.to_global(rig.derrick.c + Vector3.UP * 8) if rig.derrick else null, 0.7 + angry * 0.53, -6 + 10 * angry)
	if flees > 0:
		siren -= delta
		if siren <= 0:
			siren = lerpf(1.3, 0.75, flees)
			arena.play("rig_warn", goal.to_global(rig.derrick.c + Vector3.UP * 7) if rig.derrick else null, 0.82 + flees * 0.26)
			arena.city.bolt.glow(0.25)
	spouts(delta)

# Oil and steam out of every joint.
func leaks(at: Vector3, much: float) -> void:
	var out = arena.burst(at, Color(arena.Rig.OIL[randi() % 3]), int(24 * much), 0.09)
	out.spread = 100
	out.fastest = 5
	var steam = arena.burst(at, Color("b4b6b2"), int(20 * much), 0.12 + 0.12 * minf(much, 1.5))
	steam.smoke = true
	steam.direction = Vector3.UP
	steam.spread = 70
	steam.fastest = 3
	steam.gravity = 1.0
	steam.life = 1.2

# The wheel sits, the needle jumps, and somewhere pipes burst. long_since: the valve was shut when the player came.
func shuts(i: int, long_since := false) -> void:
	goal.heard[i] = 1.0
	goal.rigs[i].get_node("dial").material_override = Arena.glow(Color("60ff70"), 1.4)
	if long_since:
		return
	var here: Vector3 = goal.to_global(goal.spots[i]) + Vector3.UP * 1.9
	arena.play("valve_stop", here, 0.77 + shut() * 0.1)
	arena.play("oil_spit", here, 0.8, 3)
	arena.only_here(leaks.bind(here, 2.5))
	arena.player.rattle(0.9)
	if shut() < MANY:
		arena.hud.announce("%d OF 3 SHUT" % shut())
	else:
		arena.hud.announce("GET AWAY FROM THE RIG", true)
		arena.play("pipe_anger", goal.to_global(arena.rig.derrick.c), 0.65, 6)
	arena.rush.surge(goal.many_come(), 0.6 if shut() == MANY else 1.6)

# Every pipe that has burst hisses, throws oil and rests, over and over.
func spouts(delta: float) -> void:
	struck -= delta
	for j in jets:
		if not turned(j.valve):
			continue
		var before: float = j.t
		j.t += delta
		var at: Vector3 = goal.to_global(j.at) + Vector3.UP * 0.25
		if before < 0 and j.t >= 0:
			arena.play("pipe_warn", at)
		if j.t > 0 and j.t < HISS and Engine.get_physics_frames() % 6 == 0:
			arena.only_here(leaks.bind(at, 0.25))
		if before < HISS and j.t >= HISS:
			arena.play("oil_spit", at, randf_range(0.68, 0.89))
		if j.t > HISS and j.t < HISS + SPOUTS:
			if Engine.get_physics_frames() % 2 == 0:
				arena.only_here(jet.bind(at, j.way))
			strikes(at, j.way)
		if j.t > HISS + SPOUTS + j.rests:
			j.t = 0.0
			j.rests = randf_range(REST[0], REST[1])

func jet(at: Vector3, way: Vector3) -> void:
	var out = arena.burst(at, Color(arena.Rig.OIL[Engine.get_physics_frames() / 2 % 3]), 15, 0.34)
	out.direction = Vector3.UP + way * 0.16
	out.spread = 7
	out.slowest = 7
	out.fastest = 15
	out.life = 1.3
	out.smallest = 0.4
	if Engine.get_physics_frames() % 14 == 0:
		arena.Rig.oils(arena, at + Vector3.UP * 4, way * 0.6 + Vector3.DOWN, 1.4)
		leaks(at, 0.3)

# An enemy or a player who stands in the oil flies off the feet.
func strikes(at: Vector3, way: Vector3) -> void:
	for e in arena.get_tree().get_nodes_in_group("enemies"):
		var to: Vector3 = (e.position - at) * Vector3(1, 0, 1)
		if to.length() < REACH and absf(e.position.y - at.y) < 1.5 and e.health > 0 and e.rising <= 0 and not e.clinging and arena.is_ours(e):
			if e.boss or e.giant:
				e.stagger(way, 9)
			else:
				arena.hurl(e, to.normalized() * 0.6 + way, 12, 60)
	var me = arena.player
	var off: Vector3 = (me.position - at) * Vector3(1, 0, 1)
	if struck <= 0 and off.length() < REACH - 0.2 and absf(me.position.y - at.y) < 1.5 and not me.down:
		struck = 1.5
		me.hurt(BURNS, at)
		me.fall.knocked(off.normalized() * 0.6 + way)
		arena.only_here(arena.Rig.oils.bind(arena, me.camera.global_position - me.camera.global_basis.z * 0.7, me.camera.global_basis.z, 1.6))
