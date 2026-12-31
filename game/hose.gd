extends Node3D
# The fire hose: a red box with a pane on a wall of every indoor floor. The player breaks the pane, takes the nozzle in both hands (nozzle.gd), and the hose comes out of the box behind the
# player, as long as the hose is and no longer. The water throws whole crowds back and over the edge, puts out fires, washes blood away and leaves puddles, and whatever is wet conducts:
# one shot of the TESLA COIL into a wet crowd runs through everybody.
# Every machine works out hose, water and puddles alone, from where the nozzle is. The machine of the player who holds the nozzle says what the water does to enemies.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Dressing := preload("res://game/dressing.gd")
const Hemp := preload("res://game/hemp.gd")
const FLAT := Vector3(1, 0, 1)
const LONG := 17.0 # metres of hose
const POINTS := 40
const ROUND := 0.034 # half as thick as the hose
const HIGH := 1.3 # metres from the floor to the middle of the box
const BOX := Vector3(0.78, 0.9, 0.24)
const NEAR := 1.7 # metres to the box, or to a nozzle that lies there
const WATER := {fast = 20.0, falls = 9.0, dt = 0.03, steps = 40, wide = 0.75, opens = 0.35} # m/s, m/s², seconds and number of pieces of the arc, metres beside the arc that still count, seconds until all of the pressure is there
const PUSHES := {every = 0.12, stagger = 7.0, throws = 0.5, power = 9.5, heavy = 13.0} # seconds between two pushes, how hard, seconds in the water until an enemy goes down, how hard then, and how hard a brute feels the water
const DRIES := 14.0 # seconds an enemy stays wet
const DAMP := 40.0 # and a puddle
const CELL := 0.5 # metres to a cell of the map of puddles
const WHIPS := 1.7 # seconds that a hose without hands thrashes about
const CURRENT := {reach = 15.0, lasts = 3.6, hurts = 0.85} # metres through a wet crowd, seconds, and share of an enemy's health
const DROPS := 130 # pieces of the jet
const SLACK := 1.9 # metres of hose more than the way is long: down from the box, and up from the floor to the hands
const HIP := 3 # that point before the nozzle runs past the hip of the player who has the nozzle

class Reel:
	var at := Vector3.ZERO # the middle of the box, and which way the box looks
	var out := Vector3.ZERO
	var cell := Vector2i(9999, 9999) # of the wall behind. Without a wall from the beginning, as in the tests, the box never falls
	var box: Node3D
	var pane: Node3D
	var coil: Node3D # what lies in the box until the player takes the nozzle
	var broken := false # the pane
	var fell := false # the wall behind the box is gone, and the box lies on the floor, without water
	var line: Hemp # the hose, once out of the box
	var points := PackedVector3Array() # from the box to the nozzle: now, and a step ago for the way on, and as last shown
	var was := PackedVector3Array()
	var shown := PackedVector3Array()
	var long := 1.2 # metres out of the box
	var tight := 0.0 # how far the hose is stretched beyond LONG
	var who: Variant = null # the player or the friend who has the nozzle
	var nozzle: Node3D # on the floor
	var end := Transform3D() # where the nozzle is
	var open := false # the valve
	var press := 0.0 # how much of the water is there, 0-1
	var whips := 0.0
	var calm := 0.0 # seconds that nothing has moved
	var jet: MultiMeshInstance3D
	var arc := PackedVector3Array()
	var hit := {} # where the water ends
	var splash := 0.0
	var rush: Node # the sound

var arena: Node3D
var reels: Array[Reel] = []
var soaked := {} # enemy: [until when the enemy is wet, seconds in the water, until the next push]
var damp := {} # cell of a puddle: when the last water came
var clock := 0.0
static var tube: ArrayMesh
static var water: Material

func _init() -> void:
	name = "hose"

# --- The box on the wall ---

# The mason hangs the box up, by dice from the tower's seed: on a wall with room before the wall, away from stairs, stands and doors.
func lays(root: Node3D, plan: Dictionary, wall: String, number: int, taken: Dictionary, inside: Node3D) -> void:
	root.set_meta("reels", [])
	if not inside or wall == "bowels": # no fire brigade has been there
		return
	var rng := Arena.seeded(hash([arena.tower_seed, number, "hose"]))
	var best := []
	var most := -1.0
	for at: Vector2i in plan:
		if plan[at] != "#" or inside.saints and at in inside.saints:
			continue
		for way: Vector2i in Floors.WAYS:
			var side := Vector2i(way.y, way.x)
			if not [1, 2, 3].all(func(k: int) -> bool: return plan.get(at + way * k, " ") == ".") or not [-1, 1].all(func(k: int) -> bool: return plan.get(at + side * k, " ") == "#" and plan.get(at + side * k + way, " ") == ".") \
					or at + way in taken or Floors.kept_clear(at + way, number):
				continue
			var worth := rng.randf()
			if worth > most:
				most = worth
				best = [at, way]
	if not best:
		return
	taken[best[0] + best[1]] = -best[1] # nothing else hangs on that wall, as behind a stand (dress in builder.gd)
	var out := Vector3(best[1].x, 0, best[1].y)
	var middle: Vector3 = arena.cell_center(best[0].x, best[0].y) + out * (Arena.CELL / 2 + BOX.z / 2 + 0.04) + Vector3.UP * HIGH
	root.set_meta("reels", [[middle, out, best[0], hang(root, middle, out, wall)]])
	if arena.level == root:
		moves_in()

# [the box, the pane, the coil]
static func hang(root: Node3D, middle: Vector3, out: Vector3, _wall: String) -> Array:
	var d := Dressing.new({}, 3)
	var box := Node3D.new()
	box.transform = Transform3D(Basis.looking_at(-out), middle) # +Z looks out of the wall
	root.add_child(box)
	for side: float in [-1, 1]:
		d.add(Vector3(0.05, BOX.y, BOX.z), Vector3(side * (BOX.x / 2 - 0.025), 0, 0), d.paint("8a3a2c", 0.35, "worn"))
		d.add(Vector3(BOX.x - 0.1, 0.05, BOX.z), Vector3(0, side * (BOX.y / 2 - 0.025), 0), d.paint("8a3a2c", 0.35, "worn"))
	d.add(Vector3(BOX.x - 0.06, BOX.y - 0.06, 0.03), Vector3(0, 0, -BOX.z / 2 + 0.02), d.paint("4a201a", 0.2, "worn"))
	for b: Array in [[0.36, 0.05, 0.0, 0.17], [0.05, 0.13, -0.155, 0.1], [0.05, 0.13, 0.155, 0.1]]: # a white sign over the box: a flame
		d.add(Vector3(b[0], b[1], 0.012), Vector3(b[2], BOX.y / 2 + b[3] + 0.03, -BOX.z / 2 + 0.03), d.paint("d8d4c4"))
	d.add(Vector3(0.26, 0.09, 0.014), Vector3(0, BOX.y / 2 + 0.13, -BOX.z / 2 + 0.03), d.paint("8a3a2c"))
	d.add(Vector3(0.07, 0.07, 0.12), Vector3(0.27, -0.3, -0.03), d.paint("a88642", 0.8)) # the valve
	d.add(Vector3(0.13, 0.03, 0.03), Vector3(0.27, -0.3, 0.05), d.paint("8a3a2c", 0.4))
	Arena.batch(box, d.boxes)
	var coil := Node3D.new()
	box.add_child(coil)
	d.boxes = []
	for ring in 3: # the hose, rolled up
		var wide := 0.27 - ring * 0.075
		for k in 12:
			var a := k * TAU / 12
			d.add(Vector3(wide * 0.56, 0.06, 0.11), Vector3(cos(a) * wide - 0.04, sin(a) * wide + 0.04, 0.0), d.paint(["7c4433", "6a392a"][k % 2]), Vector3(0, 0, a + PI / 2))
	Arena.batch(coil, d.boxes)
	var tip := nozzle_model()
	tip.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0.27, 0.12, 0.02))
	coil.add_child(tip)
	var pane := Node3D.new()
	box.add_child(pane)
	pane.add_child(Arena.mesh_box(Vector3(BOX.x - 0.1, BOX.y - 0.1, 0.012), d.glass("b8d8e0", 0.16), Vector3(0, 0, BOX.z / 2 - 0.02)))
	for k in 3: # letters nobody can read any more, and light on the pane
		pane.add_child(Arena.mesh_box(Vector3(0.42 - 0.1 * k, 0.03, 0.006), Arena.matte(Color("d8d4c4")), Vector3(-0.04, -0.3 - 0.05 * k, BOX.z / 2 - 0.01)))
	var glow := Arena.lamp_of(Color("ff6a50"), 1.7, 0.22, Vector3(0, 0.1, 0.6))
	glow.add_to_group("bare")
	box.add_child(glow)
	return [box, pane, coil]

# Brass, with a red ring: -Z is where the water comes out, and the hand is at zero.
static func nozzle_model() -> Node3D:
	var d := Dressing.new({}, 4)
	var root := Node3D.new()
	for b: Array in [[0.052, 0.052, 0.2, 0, 0, -0.02, "b8924a", 0.9], [0.038, 0.038, 0.18, 0, 0, -0.2, "a88642", 0.9], [0.062, 0.062, 0.035, 0, 0, -0.3, "b8924a", 0.9], [0.076, 0.076, 0.03, 0, 0, 0.09, "8a3a2c", 0.4],
			[0.026, 0.09, 0.026, 0, 0.06, -0.05, "26282c", 0.6], [0.03, 0.026, 0.11, 0, 0.105, -0.02, "26282c", 0.6], [0.068, 0.068, 0.07, 0, 0, 0.15, "8a7238", 0.8]]:
		d.add(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5]), d.paint(b[6], b[7]))
	Arena.batch(root, d.boxes)
	return root

# One piece of the hose for the shader of hemp.gd, which bends the piece: red canvas, with a darker ring now and then.
static func tube_mesh() -> ArrayMesh:
	const SIDES := 8
	const ROWS := 8
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var faces := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	for row in ROWS:
		for k in SIDES:
			var first := points.size()
			var paint := Color(["744030", "643527"][(row + k) % 2]).darkened(0.35 if row == 0 else 0.0)
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var a := (k + c.x) * TAU / SIDES
				var out := Vector3(cos(a), 0, sin(a))
				points.append(out * ROUND + Vector3.UP * (row + c.y) / ROWS)
				faces.append(Vector3(cos((k + 0.5) * TAU / SIDES), 0, sin((k + 0.5) * TAU / SIDES)))
				colors.append(Color(paint, 1))
			order.append_array(PackedInt32Array([first, first + 2, first + 1, first, first + 3, first + 2]))
	all[Mesh.ARRAY_VERTEX] = points
	all[Mesh.ARRAY_NORMAL] = faces
	all[Mesh.ARRAY_COLOR] = colors
	all[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return mesh

static func line_of() -> Hemp:
	var line := Hemp.new(LONG)
	if not tube:
		tube = tube_mesh()
		tube.surface_set_material(0, Arena.shaded(Hemp.LOOK))
	line.multimesh = Arena.many_of(tube, POINTS, "colors")
	for k in POINTS:
		line.multimesh.set_instance_color(k, Color(Color.WHITE * (0.94 + 0.1 * (k % 3) / 2.0), 1))
	line.multimesh.visible_instance_count = 0
	return line

# --- Floors ---

func moves_in() -> void:
	for r: Reel in reels:
		quiet(r)
		Arena.rid(r.line)
		Arena.rid(r.nozzle)
		Arena.rid(r.jet)
	reels.clear()
	soaked.clear()
	damp.clear()
	if arena.player.nozzle.reel:
		arena.player.nozzle.let_go()
	for b: Array in arena.level.get_meta("reels", []):
		if not is_instance_valid(b[3][0]):
			continue
		var r := Reel.new()
		r.at = b[0] + Vector3.UP * arena.level.position.y
		r.out = b[1]
		r.cell = b[2]
		r.box = b[3][0]
		r.pane = b[3][1]
		r.coil = b[3][2]
		reels.append(r)

# The nozzle is out of the box: glass flies, and the hose hangs out of the box.
func breaks(r: Reel) -> void:
	if r.broken:
		return
	r.broken = true
	arena.only_here(func() -> void:
		for big: bool in [false, true]:
			var bits = arena.burst(r.at + r.out * 0.14, Color("cfe6ec"), 14 if big else 40, 0.05 if big else 0.022)
			bits.direction = r.out + Vector3.UP * 0.2
			bits.spread = 60
			bits.fastest = 4.5
			bits.life = 0.9)
	arena.play("reel_glass", r.at)
	Arena.rid(r.pane)
	Arena.rid(r.coil)
	r.line = line_of()
	add_child(r.line)
	r.nozzle = nozzle_model()
	r.nozzle.top_level = true
	add_child(r.nozzle)
	r.long = 1.2
	r.end = Transform3D(Basis.looking_at(r.out), r.at + r.out * 0.5)
	for k in POINTS:
		var at := from_box(r).lerp(back_of(r.end), k / (POINTS - 1.0)) + Vector3.DOWN * 0.3 * sin(PI * k / (POINTS - 1.0))
		r.points.append(at)
	r.was = r.points.duplicate()
	r.shown = r.points.duplicate()

static func from_box(r: Reel) -> Vector3:
	return r.at + r.out * 0.1 + Vector3.DOWN * 0.3

static func back_of(nozzle: Transform3D) -> Vector3:
	return nozzle * Vector3(0, 0, 0.18)

static func mouth_of(nozzle: Transform3D) -> Vector3:
	return nozzle * Vector3(0, 0, -0.33)

# --- Every step ---

func _physics_process(delta: float) -> void:
	if reels.is_empty() or not is_instance_valid(arena.level):
		return
	clock += delta
	for r: Reel in reels:
		if not r.fell and Engine.get_physics_frames() % 20 == 0 and arena.map.get(r.cell, "#") != "#":
			falls(r)
		if not r.broken:
			continue
		holds(r, delta)
		r.calm = 0.0 if r.who != null or r.whips > 0 or r.press > 0 else r.calm + delta
		if r.calm > 4.0:
			continue
		runs(r, delta)
		flows(r, delta)
	for e: Variant in soaked.keys():
		if not is_instance_valid(e) or soaked[e][0] < clock:
			if is_instance_valid(e) and e.skin and not arena.rains_on(maxi(arena.wave, 1)):
				e.skin.set_shader_parameter("wet", 0.0)
			soaked.erase(e)

# Nothing holds the box any more: down the box goes, on every machine, and the water is gone.
func falls(r: Reel) -> void:
	r.fell = true
	r.calm = 0.0
	if not is_instance_valid(r.box):
		return
	var down: float = arena.level.position.y + BOX.z / 2 + 0.02
	var drop := r.box.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.tween_property(r.box, "global_position", Vector3(r.at.x, down, r.at.z) + r.out * 0.35, 0.45)
	drop.tween_property(r.box, "rotation:x", -PI / 2, 0.45)
	drop.chain().tween_callback(func() -> void: arena.play("box_fall", r.at))
	r.at = Vector3(r.at.x, down + 0.35, r.at.z) + r.out * 0.35
	arena.burst(r.at + Vector3.UP * 0.8, Color("9fcde6"), 24, 0.04)

# Where the nozzle is: in the player's hands, in a friend's, or on the floor, where a hose under pressure thrashes about.
func holds(r: Reel, delta: float) -> void:
	var me: CharacterBody3D = arena.player
	if r.who is Node and not is_instance_valid(r.who):
		r.who = null
	if me.nozzle.reel == r:
		r.end = me.nozzle.at
		r.open = me.nozzle.open and not r.fell
		r.nozzle.hide()
	elif r.who != null: # a friend (mate.gd)
		var prop: Variant = r.who.loose.get(r.who.LOOSE.find("nozzle"))
		if is_instance_valid(prop) and prop.visible:
			r.end = prop.global_transform
			r.open = prop.get_meta("code", 0) & 1 == 1 and not r.fell
		else:
			r.open = false
		r.nozzle.hide()
	else:
		r.open = r.whips > 0 and not r.fell
		if r.whips > 0:
			r.whips -= delta
			if sin(clock * 21.0) < 0 and sin((clock - delta) * 21.0) >= 0:
				arena.play("brass_whip", r.end.origin, randf_range(0.83, 1.18))
			var turn := Vector3(sin(clock * 17.0) * 2.2, cos(clock * 13.0) * 2.8, 0) * delta * 5.0
			r.end.basis = (r.end.basis * Basis.from_euler(turn)).orthonormalized()
			r.end.origin += (r.end.basis.z * 3.4 + Vector3.UP * sin(clock * 21.0) * 2.4) * delta
			r.end.origin.y = clampf(r.end.origin.y, arena.level.position.y + 0.12, arena.level.position.y + 1.6)
			r.end.origin = in_the_open(r.end.origin, r.points[-2])
		else: # down onto the floor
			var ground: float = arena.level.position.y + 0.05
			r.end.origin.y = maxf(r.end.origin.y - 5.0 * delta, ground)
			var flat: Vector3 = (-r.end.basis.z * FLAT).normalized() if (-r.end.basis.z * FLAT).length() > 0.05 else Vector3.FORWARD
			r.end.basis = r.end.basis.slerp(Basis.looking_at(flat), 1 - exp(-delta * 9)).orthonormalized()
		r.nozzle.show()
		r.nozzle.global_transform = r.end

# Out of a wall, to the side from which the point came.
func in_the_open(at: Vector3, before: Vector3) -> Vector3:
	var cell: Vector2i = arena.cell_of(at)
	var what: String = arena.map.get(cell, " ")
	var low: float = at.y - arena.level.position.y
	if what == "#" or what == "c" and low < Arena.CRATE_H:
		var middle: Vector3 = arena.cell_center(cell.x, cell.y)
		if what == "c" and before.y - arena.level.position.y > Arena.CRATE_H - 0.12:
			return Vector3(at.x, arena.level.position.y + Arena.CRATE_H + ROUND, at.z)
		var off := at - middle
		var best := at
		var least := INF
		for way: Vector2i in Floors.WAYS: # to the nearest side that is open
			if arena.map.get(cell + way, " ") in ["#", "c"]:
				continue
			var far := Arena.CELL / 2 + ROUND - (off.x * way.x + off.z * way.y)
			if far < least:
				least = far
				best = at + Vector3(way.x, 0, way.y) * far
		return best
	return at

# The hose as a rope of points: heavy, dragged over the floor, round corners, and as long as the player has pulled out of the box.
func runs(r: Reel, delta: float) -> void:
	r.shown = r.points.duplicate()
	var ground: float = arena.level.position.y + ROUND
	var first := from_box(r)
	var last := back_of(r.end)
	var each := r.long / (POINTS - 1)
	var jerks := r.press * 0.009 # metres that the water moves the hose, to and fro. No push: with a push the hose flew up before the player's eyes
	for k in range(1, POINTS - 1):
		var at := r.points[k]
		var drag := 0.9 if at.y > ground + 0.02 else 0.55
		var next := at + (at - r.was[k]) * drag + Vector3.DOWN * 16.0 * delta * delta
		r.was[k] = at
		r.points[k] = next
		if jerks:
			var by := Vector3(sin(clock * 31.0 + k * 1.7), 0, cos(clock * 27.0 + k * 2.1)) * jerks
			r.points[k] += by
			r.was[k] += by
	r.points[0] = first
	r.points[-1] = last
	var hip: Variant = null
	if r.who != null: # past the hip and down, never through the player's eyes
		var feet: Vector3 = r.who.global_position
		var side := (r.end.basis.x * FLAT).normalized()
		hip = feet + side * 0.34 - (-r.end.basis.z * FLAT).normalized() * 0.12 + Vector3.UP * 0.72
	for again in 5:
		if hip != null:
			r.points[-HIP] = hip
		for k in range(POINTS - 1, 0, -1): # from the nozzle back, because the player pulls there
			var gap := r.points[k - 1] - r.points[k]
			var far := gap.length()
			if far > each and k - 1 > 0:
				r.points[k - 1] = r.points[k] + gap / far * each
		for k in range(1, POINTS - 1):
			var gap := r.points[k] - r.points[k - 1]
			var far := gap.length()
			if far > each:
				r.points[k] -= gap * (1 - each / far) * 0.7
	for k in range(1, POINTS - 1):
		var at := in_the_open(r.points[k], r.was[k])
		at.y = clampf(at.y, ground, maxf(maxf(first.y, last.y) - 0.02 * minf(k, POINTS - 1 - k), ground)) # a hose hangs, and never stands up
		r.points[k] = at
	var sum := 0.0
	for k in POINTS - 1:
		sum += r.points[k].distance_to(r.points[k + 1])
	var needs := maxf(((last - first) * FLAT).length() * 1.04 + SLACK, sum + 0.2 if sum > r.long * 1.015 else 0.0)
	if needs > r.long and r.long < LONG: # out of the box with some more
		var before := r.long
		r.long = minf(minf(needs, r.long + 9.0 * delta), LONG)
		if floori(r.long * 2.0) > floori(before * 2.0):
			arena.play("drag_canvas", r.at, randf_range(0.87, 1.18))
	r.tight = maxf(sum / LONG - 1.0, 0.0) if r.long >= LONG else 0.0

func _process(_delta: float) -> void:
	var t := Engine.get_physics_interpolation_fraction()
	for r: Reel in reels:
		if not r.broken or r.calm > 4.1 or r.shown.size() != POINTS:
			continue
		var now := PackedVector3Array()
		now.resize(POINTS)
		for k in POINTS:
			now[k] = r.shown[k].lerp(r.points[k], t)
		if arena.player.nozzle.reel == r and is_instance_valid(arena.player.nozzle.look):
			now[-1] = back_of(arena.player.nozzle.look.global_transform)
		r.line.lies(now)
		draws(r)

# --- The water ---

func quiet(r: Reel) -> void:
	arena.hush(r.rush)
	r.rush = null
	r.press = 0.0
	r.arc.clear()
	if r.jet:
		r.jet.hide()

func flows(r: Reel, delta: float) -> void:
	var before := r.press
	r.press = move_toward(r.press, float(r.open), delta / (WATER.opens if r.open else 0.18))
	if r.press <= 0:
		if before > 0:
			quiet(r)
			arena.play("valve_shut", mouth_of(r.end))
		return
	if before <= 0:
		arena.play("valve_start", r.at)
	var mouth := mouth_of(r.end)
	if before < 0.28 and r.press >= 0.28:
		arena.play("hose_kick", mouth)
	if not is_instance_valid(r.rush):
		r.rush = arena.sounds.play_on("nozzle_roar", mouth)
	if is_instance_valid(r.rush):
		r.rush.global_position = mouth
		r.rush.pitch_scale = 0.72 + 0.28 * r.press
		r.rush.volume_db = Arena.Sfx.LEVELS.nozzle_roar - 26.0 * (1.0 - r.press)
	var mine: bool = arena.player.nozzle.reel == r or r.who == null and arena.blaze.leads()
	aims(r)
	lands(r, delta)
	if mine:
		pushes(r, delta)

# The arc of the water, until something solid is in the way.
func aims(r: Reel) -> void:
	var at := mouth_of(r.end)
	var speed: Vector3 = -r.end.basis.z * WATER.fast * (0.35 + 0.65 * r.press) + Vector3.UP * 0.8
	r.arc.clear()
	r.arc.append(at)
	r.hit = {}
	for k in WATER.steps:
		speed += arena.lean.down * WATER.falls * WATER.dt
		var next: Vector3 = at + speed * WATER.dt
		r.hit = arena.ray(at, next, Arena.AIR | Arena.ROOF)
		if r.hit:
			r.arc.append(r.hit.position)
			r.hit.way = speed.normalized()
			break
		at = next
		r.arc.append(at)
		if at.y < arena.level.position.y - 8:
			break
	if Engine.get_physics_frames() % 6 == 0:
		for k in range(0, r.arc.size() - 1, 3): # panes break under so much water
			var pane: int = arena.heard.get("pane", -1)
			arena.pierce(r.arc[k], r.arc[mini(k + 3, r.arc.size() - 1)])
			if arena.heard.get("pane", -1) != pane:
				arena.play("wet_pane", r.arc[k])

# Where the water ends: puddles, washed stone, wet ashes. On every machine.
func lands(r: Reel, delta: float) -> void:
	r.splash -= delta
	if not r.hit or r.splash > 0:
		return
	r.splash = 0.07
	var at: Vector3 = r.hit.position
	var n: Vector3 = r.hit.normal
	if Time.get_ticks_msec() - arena.heard.get("wet_wall", -500) > 105:
		arena.play("wet_wall", at, randf_range(0.83, 1.21), (r.press - 1.0) * 15)
	arena.only_here(func() -> void:
		var spray = arena.burst(at + n * 0.05, Color("9fcde6"), 24, 0.03)
		spray.shine = 0.6 # drawn out into streaks (bits.gd)
		spray.direction = (n + r.hit.way.bounce(n) * 0.7).normalized()
		spray.spread = 48
		spray.slowest = 1.5
		spray.fastest = 8.5
		spray.life = 0.55
		spray.smallest = 0.4
		if Engine.get_physics_frames() % 3 == 0:
			var fog = arena.burst(at + n * 0.2, Color("b8ccd4"), 2, 0.5)
			fog.smoke = true
			fog.shine = -0.5
			fog.direction = n
			fog.slowest = 0.4
			fog.fastest = 1.8
			fog.life = 0.8)
	var ground: Vector3 = at if n.y > 0.7 else at + n * 0.35
	var under: Dictionary = r.hit if n.y > 0.7 else arena.ray(ground, ground + Vector3.DOWN * 5, Arena.SOLID)
	if under:
		wets(under.position, 1.5)
	arena.clots.blast = Vector4(at.x, at.y, at.z, 1.1) # blood that has dried comes off
	arena.stains.wipe(AABB(at - Vector3.ONE * 0.45, Vector3.ONE * 0.9))
	for cell: Vector2i in arena.blaze.cells.keys():
		if arena.blaze.gap(cell, at) < 1.3:
			arena.blaze.cells[cell].wet += 0.45
			if arena.blaze.cells[cell].wet > arena.blaze.RAIN:
				arena.blaze.ends(cell, true)

# A puddle on the floor, which paint.gd draws, and which conducts.
func wets(at: Vector3, size: float) -> void:
	arena.pools.waters(at + Vector3(randfn(0, 0.25), 0, randfn(0, 0.25)), size * randf_range(0.7, 1.4), 0.6)
	var here := cell_of(at)
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			damp[here + Vector2i(x, y)] = clock

static func cell_of(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.z / CELL))

func is_damp(at: Vector3) -> bool:
	return clock - damp.get(cell_of(at), -INF) < DAMP and absf(at.y - arena.level.position.y) < 1.2

func is_wet(e: Node3D) -> bool:
	return soaked.has(e) and soaked[e][0] > clock or is_damp(e.position)

# What the water does to everybody in the way: first a push, then another, and then the enemy goes down and is swept along.
func pushes(r: Reel, delta: float) -> void:
	if r.arc.size() < 2:
		return
	var from := r.arc[0]
	var way: Vector3 = ((r.arc[-1] - from) * FLAT).normalized()
	var far: float = ((r.arc[-1] - from) * FLAT).length() + 0.6
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if e.rising > 1.2 or e.clinging:
			continue
		var chest: Vector3 = e.parts[0].position if e.parts else e.position + Vector3.UP * 1.05 * e.size if not e.crawling else e.position + Vector3.UP * 0.3
		var along := (chest - from).dot(way)
		if along < 0.2 or along > far or absf((chest - from).dot(way.cross(Vector3.UP))) > WATER.wide + 0.25 * e.size:
			continue
		var k := clampi(roundi(along / far * (r.arc.size() - 1)), 0, r.arc.size() - 1)
		if absf(r.arc[k].y - chest.y) > 0.95 * e.size:
			continue
		strikes(e, way, delta * r.press)
	for group: String in ["bodies", "gibs"]:
		for n: Node3D in arena.get_tree().get_nodes_in_group(group):
			var all: Array = n.parts if group == "bodies" else [n]
			for b: RigidBody3D in all:
				var off := b.global_position - from
				var along := off.dot(way)
				if along < 0.2 or along > far or absf(off.dot(way.cross(Vector3.UP))) > 0.7 or b.freeze:
					continue
				if absf(r.arc[clampi(roundi(along / far * (r.arc.size() - 1)), 0, r.arc.size() - 1)].y - b.global_position.y) < 0.8:
					b.sleeping = false
					b.apply_central_impulse((way * 26.0 + Vector3.UP * 5.0) * minf(b.mass, 6.0) * delta)
					if group == "bodies":
						n.touched = maxf(n.touched, 0.6)

func strikes(e: Node3D, way: Vector3, much: float) -> void:
	var s: Array = soaked.get_or_add(e, [0.0, 0.0, 0.0])
	if s[0] < clock and e.skin and e.kind != "floater":
		e.skin.set_shader_parameter("wet", 1.0)
	s[0] = clock + DRIES
	s[1] += much
	s[2] -= much
	for f: Array in arena.player.smith.fires: # and no enemy burns on under water
		if is_same(f[0], e):
			f[1] = 0.0
	if s[2] > 0:
		return
	s[2] = PUSHES.every
	if Time.get_ticks_msec() - arena.heard.get("wet_hide", -500) > 85:
		arena.play("wet_hide", e.position + Vector3.UP, randf_range(0.87, 1.17))
	var heavy: bool = e.boss or e.giant or e.slams or e.kind == "gargoyle"
	if e.boss or e.giant:
		return
	if heavy:
		e.slow = maxf(e.slow, 0.4)
		if s[1] > 0.6: # even a brute gives way, step by step
			s[1] = 0.0
			e.stagger(way, PUSHES.heavy)
	elif e.parts:
		e.shove(e.parts[0].linear_velocity.lerp(way * PUSHES.power + Vector3.UP * 1.5, 0.4))
		e.resting = 0.0
	elif s[1] > PUSHES.throws:
		s[1] = 0.0
		arena.hurl(e, way, PUSHES.power)
	else:
		e.stagger(way, PUSHES.stagger)

# --- Current in the water ---

# A shot of the TESLA COIL has met a wet enemy or a puddle, and everybody who is wet gets the current (shots.gd).
func conducts(who: Variant, at: Vector3) -> void:
	var wet: bool = is_instance_valid(who) and is_wet(who)
	if not wet and not is_damp(at):
		return
	var from: Vector3 = who.position if wet else at
	arena.shock.strikes_down(from, CURRENT.reach, CURRENT.lasts, CURRENT.hurts, is_wet)
	for k in 26: # over the puddles
		var here := from + Vector3(randfn(0, 3.0), 0.05, randfn(0, 3.0))
		var there := here + Vector3(randfn(0, 1.6), 0, randfn(0, 1.6))
		if is_damp(here) and is_damp(there):
			arena.shock.strand(Vector3(here.x, arena.level.position.y + 0.06, here.z), Vector3(there.x, arena.level.position.y + 0.06, there.z), 7, 0.05, 0.3, 1.0, randf_range(0.2, 0.7))
	arena.play_for_all("wet_arc", from)

# --- What the player sees of the jet ---

static func jet_of() -> MultiMeshInstance3D:
	if not water:
		water = Dressing.new({}, 5).glass("a9d6ee", 0.5).duplicate()
		water.emission_energy_multiplier = 0.32 # or an orange lamp makes breadcrumbs of the water
	var jet := MultiMeshInstance3D.new()
	jet.multimesh = Arena.many_of(Arena.box_mesh(Vector3.ONE), DROPS)
	jet.material_override = water
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.top_level = true
	jet.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4)
	return jet

# Long blocks of water that run along the arc: tight at the mouth, wider and torn further out.
func draws(r: Reel) -> void:
	if r.press <= 0 or r.arc.size() < 3:
		return
	if not r.jet:
		r.jet = jet_of()
		add_child(r.jet)
	r.jet.show()
	var many := r.jet.multimesh.instance_count
	var last := r.arc.size() - 1.0
	var mouth := mouth_of(arena.player.nozzle.look.global_transform) if arena.player.nozzle.reel == r and is_instance_valid(arena.player.nozzle.look) else r.arc[0]
	var shift: Vector3 = mouth - r.arc[0]
	for i in many:
		var u := fposmod(float(i) / many + clock * WATER.fast / (last * WATER.fast * WATER.dt), 1.0)
		var k := u * last
		var a := r.arc[int(k)]
		var b := r.arc[mini(int(k) + 1, r.arc.size() - 1)]
		var at := a.lerp(b, fmod(k, 1.0)) + shift * (1.0 - u)
		var way := (b - a).normalized() if b != a else Vector3.FORWARD
		var dice := Vector3(fposmod(i * 0.618, 1.0), fposmod(i * 0.414, 1.0), fposmod(i * 0.732, 1.0)) - Vector3.ONE * 0.5
		var wide := lerpf(0.035, 0.42, u * u * 0.6 + u * 0.4)
		at += dice * wide * 1.3
		var thick := lerpf(0.05, 0.13, u) * (1.0 + dice.x) * r.press
		var turned := Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT)
		r.jet.multimesh.set_instance_transform(i, Transform3D(turned.scaled_local(Vector3(thick, thick, lerpf(0.7, 0.34, u) + dice.z * 0.3)), at))

# --- F ---

# The box right before the player, or a nozzle that lies there.
func finds(me: CharacterBody3D) -> Node3D:
	for r: Reel in reels:
		if r.who != null or r.whips > 0 or r.fell:
			continue
		if not r.broken:
			var off: Vector3 = (me.position - r.at) * FLAT
			if off.length() < NEAR and off.normalized().dot(r.out) > 0.45 and (-me.basis.z).dot(-r.out) > 0.6 and absf(me.position.y + HIGH - r.at.y) < 0.8:
				return r.box
		elif is_instance_valid(r.nozzle):
			var to: Vector3 = r.end.origin - me.camera.global_position
			if to.length() < NEAR + 0.6 and (-me.camera.global_basis.z).angle_to(to) < 0.5:
				return r.nozzle
	return null

func reel_of(n: Node3D) -> Reel:
	for r: Reel in reels:
		if is_same(r.box, n) or is_same(r.nozzle, n):
			return r
	return null

# --- Friends ---

func tell(v: Array) -> void:
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("hose", v)

func hear(friend: Node3D, v: Array) -> void:
	if v.size() < 2 or not v[1] is int or v[1] not in range(reels.size()):
		return
	var r: Reel = reels[v[1]]
	if v[0] is String and v[0] == "take":
		breaks(r)
		if arena.player.nozzle.reel != r:
			r.who = friend
			r.calm = 0.0
	elif v[0] is String and v[0] == "drop" and arena.Coop.fits(v.slice(2), [TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT]) and is_same(r.who, friend):
		r.who = null
		r.end = Transform3D(Basis.from_euler(v[3]), v[2])
		r.whips = clampf(v[4], 0, WHIPS)
		r.calm = 0.0

# For a friend who comes in the middle: which box is broken, and where the nozzle is.
func list() -> Array:
	return reels.map(func(r: Reel) -> Array: return [r.broken, r.end.origin, r.end.basis.get_euler()])

func again(v: Variant) -> void:
	if not v is Array:
		return
	for k in mini(v.size(), reels.size()):
		if v[k] is Array and arena.Coop.fits(v[k], [TYPE_BOOL, TYPE_VECTOR3, TYPE_VECTOR3]) and v[k][0]:
			arena.untold(breaks.bind(reels[k]))
			reels[k].end = Transform3D(Basis.from_euler(v[k][2]), v[k][1])

# --- For the console ---

# The player stands before the box, on this floor or on the next indoor floor.
func brings() -> String:
	for n in 12:
		if reels:
			break
		if arena.coop or arena.wave < 1:
			return "No fire hose on this floor"
		arena.go_to_floor(arena.wave + 1 if n else maxi(arena.wave, 1) + int(arena.shell == null))
		var site: Node = Arena.Mason.site_of(arena.level)
		if site:
			site.finish()
	if reels.is_empty():
		return "No fire hose here"
	var r := reels[0]
	arena.player.position = Vector3(r.at.x, arena.level.position.y + 0.05, r.at.z) + r.out * 1.2
	arena.player.velocity = Vector3.ZERO
	arena.player.rotation.y = atan2(r.out.x, r.out.z)
	arena.player.camera.rotation.x = -0.15
	return "F breaks the pane and takes the nozzle, a click opens the valve, F lets go"
