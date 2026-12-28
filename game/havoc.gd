extends RefCounted
# What goes wrong in front of you on the way down (collapse.gd): the tower leans, so whatever stands on a floor comes loose and slides
# across the floor, through anybody in the way, into a wall or out through the parapet. The face of a wall comes off and slams down over
# the way. On a rig the drill pipes roll at your shins, and you jump. In a building the windows burst beside you as you run.
# Each danger is aimed at where the player is about to be (`route`), shows before coming (`WARNS`), and has an answer: stop, jump,
# go round, or be faster. No danger is ever in the way for good: what has fallen can be walked over, and what slid is gone.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Wreck := preload("res://game/wreck.gd")
const FLAT := Vector3(1, 0, 1)
const WARNS := {slides = 0.6, falls = 0.8, rolls = 0.7} # seconds
const EVERY := [1.5, 2.6] # seconds between two
const FAR := 17.0 # metres off, at most
const PULLS := 8.0 # m/s² down there
const TOP := 13.0 # and no faster than this
const TALL := 3.9 # of a wall

var run: Node3D
var arena: Node3D
var all: Array[Dictionary] = [] # the dangers on the way
var next := 0.8
var panes := 0.0
var last := ""

func _init(of: Node3D) -> void:
	run = of
	arena = of.arena

func new_floor() -> void:
	clear()
	next = 0.35
	panes = 0.8

func clear() -> void:
	for hazard in all:
		hazard.node.queue_free()
	all.clear()

func step(delta: float) -> void:
	for hazard: Dictionary in all.duplicate():
		hazard.t += delta
		call(hazard.what, hazard, delta)
		if hazard.has("over"):
			hazard.node.queue_free()
			all.erase(hazard)
	next -= delta
	if next <= 0 and run.t > 2.0 and all.filter(func(hazard: Dictionary) -> bool: return hazard.what != "rests").size() < 3:
		next = randf_range(EVERY[0], EVERY[1]) if begin() else 0.4
	panes -= delta
	if panes <= 0 and arena.shell:
		panes = randf_range(0.1, 0.4)
		burst_pane()

# Where the dangers are between two steps. t: how far into the step, in steps
func show_step(delta: float) -> void:
	for hazard in all:
		if hazard.has("way"):
			hazard.node.position += hazard.way * hazard.fast * delta + Vector3.DOWN * hazard.get("sinks", 0.0) * delta
			if hazard.has("spin"):
				hazard.node.basis = Basis(hazard.axis, hazard.fast * delta / 0.2) * hazard.node.basis

func begin() -> bool:
	var kinds := ["wall", "slide"]
	if arena.rig:
		kinds.append("pipes")
	kinds.shuffle()
	if last in kinds: # another one, if there is one
		kinds.erase(last)
		kinds.append(last)
	for kind: String in kinds:
		if call("begin_" + kind):
			last = kind
			return true
	return false

# The way you'll go in a moment, k cells from here, or null.
func ahead(k: int, way: Array[Vector2i]) -> Variant:
	return arena.cell_center(way[k].x, way[k].y) + Vector3.UP * arena.level.position.y if k >= 0 and way.size() > k else null

func stone() -> Color:
	return Color(Floors.theme(arena.tower_seed, arena.wave).stone)

# --- Whatever stands there slides ---

func begin_slide() -> bool:
	var crates: Dictionary = arena.level.get_meta("crates", {})
	var way: Vector3 = run.way_down
	var route: Array[Vector2i] = run.route(9)
	var goal: Variant = ahead(mini(4, route.size() - 1), route)
	if goal == null:
		return false
	var best := {}
	var least := 3.2
	for c: Vector2i in crates:
		if arena.map.get(c) != "c" or not crates[c] or crates[c][0].size() < 5 or arena.map.get(c + Vector2i(roundi(way.x), roundi(way.z)), " ") in "c#":
			continue
		var at: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * arena.level.position.y
		var to: Vector3 = goal - at
		var along := to.dot(way)
		if along < 1.5 or along > 13 or at.distance_to(arena.player.position) > FAR or at.distance_to(arena.player.position) < 2.6 or not sees(at):
			continue
		var off := (to - way * along).length() + absf(along - 5) * 0.15
		if off < least and clear_to(at, way, along - 1):
			least = off
			best = {c = c, at = at}
	if not best:
		return false
	var boxes := []
	for b: Array in crates[best.c]:
		if b[1] == Vector3.ZERO:
			continue
		boxes.append([Transform3D(Basis(), -best.at + arena.level.position) * b[0], b[1], b[2]])
		b[3].set_instance_transform(b[4], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		b[1] = Vector3.ZERO
	if not boxes:
		return false
	crates[best.c] = []
	open_cell(best.c)
	var node := Node3D.new()
	Arena.batch(node, boxes)
	node.position = best.at
	arena.game.add_child(node)
	all.append({what = "slides", node = node, boxes = boxes, t = 0.0, way = way, fast = 0.0, at = best.at, hit = false, wide = 1.05})
	arena.play("crate_loose", best.at)
	return true

# Nothing may come at you from behind.
func sees(at: Vector3) -> bool:
	var me = arena.player
	return ((at - me.position) * FLAT).normalized().dot(-me.basis.z) > 0.25

# Whether nothing stands on that line.
func clear_to(at: Vector3, way: Vector3, far: float) -> bool:
	var own: Vector2i = arena.cell_of(at)
	var s := 1.0
	while s < far:
		for side: float in [-0.7, 0.7]:
			var c: Vector2i = arena.cell_of(at + way * s + way.cross(Vector3.UP) * side)
			if c != own and arena.map.get(c, " ") in " #cD/":
				return false
		s += 0.8
	return true

# The cell a crate stood on is free, and the crate's shape is gone.
func open_cell(c: Vector2i) -> void:
	arena.holes.clears(c)
	arena.map[c] = "."
	arena.grid.set_point_solid(c, false)
	if arena.rig:
		arena.rig.open(c)
	var middle: Vector3 = arena.cell_center(c.x, c.y)
	for shape: CollisionShape3D in arena.level.get_node("solid%d" % Arena.WORLD).get_children():
		if shape.position.is_equal_approx(middle + Vector3.UP * Arena.CRATE_H / 2):
			shape.disabled = true
	arena.breaks.let_fall(AABB(middle + Vector3.UP * arena.level.position.y - Vector3(1, 0, 1), Vector3(2, Arena.CRATE_H, 2)), run.way_down)

func slides(hazard: Dictionary, delta: float) -> void:
	var node: Node3D = hazard.node
	if hazard.t < WARNS.slides: # the crate shakes loose
		node.position = hazard.at + Vector3(randfn(0, 0.02), randf() * 0.03, randfn(0, 0.02))
		if Engine.get_physics_frames() % 5 == 0:
			run.ruins.grit(hazard.at + Vector3(randfn(0, 0.8), 0.1, randfn(0, 0.8)), hazard.way * randf() * 2, 0.12)
		return
	if hazard.fast == 0:
		arena.player.shake = maxf(arena.player.shake, 0.4)
	hazard.fast = minf(hazard.fast + PULLS * delta, TOP)
	if hazard.has("sinks"): # out in the air
		hazard.sinks += 18 * delta
		node.rotate(hazard.way.cross(Vector3.UP).normalized(), -1.4 * delta)
		if node.position.y < arena.level.position.y - 30:
			hazard.over = true
		return
	arena.sounds.engine(node, "crate_slide", 0.58 + 0.7 * hazard.fast / TOP)
	node.rotate_y(sin(hazard.t * 9 + hazard.at.x) * 0.25 * delta)
	for k in 2: # the crate ploughs through the floor
		run.ruins.grit(node.position + hazard.way.cross(Vector3.UP) * randf_range(-1, 1) + Vector3.UP * 0.08, -hazard.way * randf_range(0, 3) + hazard.way.cross(Vector3.UP) * randfn(0, 2), randf_range(0.08, 0.24))
	if Engine.get_physics_frames() % 4 == 0 and hazard.fast > 3:
		var sparks = arena.burst(node.position + hazard.way * 0.9 + Vector3.UP * 0.06, Color("ffb050"), 8, 0.04)
		sparks.direction = Vector3.UP - hazard.way
		sparks.slowest = 2
		sparks.fastest = 8
		sparks.life = 0.4
	meets(hazard, 26)
	var front: Vector3 = node.position + hazard.way * 1.05
	var c: Vector2i = arena.cell_of(front)
	var there: String = arena.map.get(c, " ")
	if there in "#cD": # and into what's there
		arena.quiet = true
		if there == "c":
			arena.smash(c, hazard.way)
		arena.quiet = false
		breaks(hazard)
	elif there == " ":
		var holes: Dictionary = run.plans[arena.wave].blocked if arena.wave in run.plans else {}
		if arena.map.get(arena.cell_of(front + hazard.way * 2.5), " ") == " " or c in holes: # through the parapet, or down a hole
			hazard.sinks = 0.5
			arena.hush(node.get_node_or_null("motor_crate_slide"))
			if c not in holes:
				through_wall(front - hazard.way * 0.6, hazard.way)
	elif hazard.t > 6:
		breaks(hazard)

# The crate hits the parapet at the edge, and takes the parapet along.
func through_wall(at: Vector3, way: Vector3) -> void:
	var side := Vector3(signf(way.x), 0, 0) if absf(way.x) > absf(way.z) and arena.map.get(arena.cell_of(at + Vector3(signf(way.x) * 1.4, 0, 0)), " ") == " " else Vector3(0, 0, signf(way.z))
	arena.quiet = true
	Wreck.gap(arena, at + side * 0.4, 2.8)
	arena.quiet = false
	arena.play("through_stone", at, 0.86)
	run.ruins.ring(at, 30, 4.0)
	run.ruins.cloud(at + Vector3.UP * 0.3, way * 2, 2.0)
	arena.player.shake = maxf(arena.player.shake, clampf(1.2 - arena.player.position.distance_to(at) / 16, 0, 1))

func breaks(hazard: Dictionary) -> void:
	var node: Node3D = hazard.node
	var ground: float = arena.level.position.y
	var at: Vector3 = node.position
	for b: Array in hazard.boxes:
		b[0] = Transform3D(node.basis, at - Vector3.UP * ground) * b[0]
	arena.breaks.crumble(hazard.boxes, at - Vector3.UP * ground, -hazard.way * 0.4, ground)
	arena.play("crate_burst", at)
	run.ruins.ring(at, 36, 4.5)
	arena.player.shake = maxf(arena.player.shake, clampf(1.1 - arena.player.position.distance_to(at) / 14, 0, 0.9))
	hazard.over = true

# Anybody in the way of the danger.
func meets(hazard: Dictionary, hurts: int) -> void:
	if hazard.fast < 1.5:
		return
	var me = arena.player
	var node: Node3D = hazard.node
	var off: Vector3 = me.position - node.position
	var side: Vector3 = hazard.way.cross(Vector3.UP).normalized()
	if not hazard.hit and absf(off.dot(side)) < hazard.wide + 0.3 and absf(off.dot(hazard.way)) < hazard.get("deep", hazard.wide) + 0.35 and off.y < hazard.get("high", 1.0) and off.y > -1 and not me.edge.how:
		hazard.hit = true
		throws(me, hazard.way, hurts, node.position)
	if Engine.get_physics_frames() % 3 == 0:
		for e in arena.near(node.position + hazard.way * 0.7, hazard.wide + 0.5):
			if e.boss or e == me.leech or e.position.y > node.position.y + 1.2 or absf((e.position - node.position).dot(side)) > hazard.wide + 0.3:
				continue
			if hazard.wide > 1.2 or hazard.fast < 4: # the enemy's feet slip away
				if e.rising <= 0 and not e.parts:
					e.stagger(hazard.way, 4)
			else:
				run.crush(e)

func throws(me: Node3D, way: Vector3, hurts: int, at: Vector3) -> void:
	arena.play("crate_blow", me.position)
	me.shake = maxf(me.shake, 1.5)
	me.hurt(hurts, at)
	run.floors_you(way)
	me.velocity += way * 5

# --- The face of a wall comes down over the way ---

func begin_wall() -> bool:
	var route: Array[Vector2i] = run.route(8)
	var map: Dictionary = arena.map
	for k: int in [4, 5, 3, 6]:
		if route.size() <= k:
			continue
		var ways: Array = Floors.WAYS.duplicate()
		ways.shuffle()
		for way: Vector2i in ways: # towards the wall
			var side := Vector2i(way.y, way.x)
			for d: int in [1, 2]:
				var foot: Vector2i = route[k] + way * d
				if not range(-1, 2).all(func(j: int) -> bool: return map.get(foot + side * j, " ") == "#"):
					if map.get(foot, " ") in "#c ":
						break
					continue
				if range(1, 3).all(func(i: int) -> bool: return range(-1, 2).all(func(j: int) -> bool: return map.get(foot - way * i + side * j, " ") in ".S")) and not all.any(func(o: Dictionary) -> bool: return o.what == "falls"):
					peel(foot, -way)
					return true
				break
	return false

func peel(foot: Vector2i, way: Vector2i) -> void:
	var out := Vector3(way.x, 0, way.y)
	var side := Vector3.UP.cross(out)
	var node := Node3D.new()
	node.position = arena.cell_center(foot.x, foot.y) + out * 1.06 + Vector3.UP * arena.level.position.y
	var boxes := []
	var color := stone()
	for y in 6:
		for x in 9:
			var at := side * ((x - 4) * 0.66 + (0.16 if y % 2 else -0.16)) + Vector3.UP * (0.34 + y * 0.64) + out * 0.14
			boxes.append([Transform3D(Basis(side, Vector3.UP, out) * Basis.from_euler(Vector3(randfn(0, 0.02), randfn(0, 0.02), randfn(0, 0.03))), at), Vector3(0.64, 0.61, randf_range(0.24, 0.36)), Arena.matte((color * randf_range(0.62, 1.05)).clamp())])
	Arena.batch(node, boxes)
	arena.game.add_child(node)
	all.append({what = "falls", node = node, boxes = boxes, t = 0.0, out = out, side = side, angle = 0.0, speed = 0.0, hit = false, color = color})
	var top := node.position + Vector3.UP * 3
	arena.play("wall_peel", top)

func falls(hazard: Dictionary, delta: float) -> void:
	var node: Node3D = hazard.node
	if hazard.t < WARNS.falls: # the slab comes away from the wall
		hazard.angle = 0.09 * smoothstep(0, WARNS.falls, hazard.t) + randf() * 0.006
		if Engine.get_physics_frames() % 2 == 0:
			run.ruins.grit(node.position + hazard.side * randf_range(-2.8, 2.8) + Vector3.UP * randf_range(1, 3.8) + hazard.out * 0.4, hazard.out * randf() * 1.5, randf_range(0.08, 0.25))
	else:
		hazard.speed = maxf(hazard.speed, 0.35) + 7.2 * sin(hazard.angle) * delta
		hazard.angle += hazard.speed * delta
	node.basis = Basis(Vector3.UP.cross(hazard.out).normalized(), minf(hazard.angle, PI / 2))
	if hazard.angle < PI / 2 - 0.02:
		return
	var middle: Vector3 = node.position + hazard.out * 1.95
	for b: Array in hazard.boxes: # the slab lies there in pieces
		var at: Transform3D = Transform3D(node.basis, node.position) * b[0]
		at.origin.y = arena.level.position.y + randf_range(0.06, 0.16)
		run.ruins.shard(Transform3D(at.basis.rotated(Vector3.UP, randfn(0, 0.12)) * Basis.from_euler(Vector3(randfn(0, 0.09), randfn(0, 0.09), 0)), at.origin + Vector3(randfn(0, 0.1), 0, randfn(0, 0.1))), b[1], b[2].albedo_color, 0.0)
	for k in 34:
		run.ruins.grit(middle + hazard.side * randf_range(-3, 3) + hazard.out * randf_range(-1.6, 2) + Vector3.UP * 0.1, hazard.out * randf_range(-1, 6) + hazard.side * randfn(0, 3), randf_range(0.1, 0.35))
	for k in 5:
		run.ruins.cloud(middle + hazard.side * (k - 2) * 1.3 + hazard.out * 1.6, hazard.out * randf_range(1, 3), randf_range(0.9, 1.6))
	arena.play("wall_flat", middle)
	var me = arena.player
	me.shake = maxf(me.shake, clampf(1.7 - me.position.distance_to(middle) / 9, 0, 1.5))
	var off: Vector3 = me.position - node.position
	if absf(off.dot(hazard.side)) < 3.2 and off.dot(hazard.out) > 0 and off.dot(hazard.out) < 4.2 and off.y < 2 and off.y > -1 and not me.edge.how:
		throws(me, hazard.out, 30, node.position)
	for e in arena.near(middle, 3.4):
		off = e.position - node.position
		if absf(off.dot(hazard.side)) < 3.1 and off.dot(hazard.out) > 0 and off.dot(hazard.out) < 4.1:
			run.crush(e)
	hazard.over = true

# --- A rig's drill pipes ---

func begin_pipes() -> bool:
	var way: Vector3 = run.way_down
	var route: Array[Vector2i] = run.route(9)
	var goal: Variant = ahead(mini(4, route.size() - 1), route)
	if goal == null:
		return false
	var side := way.cross(Vector3.UP).normalized()
	var from: Vector3 = goal - way * 6.5
	for u: float in [0.0, 2.0, 4.0, 6.0, 8.0]:
		for v: float in [-1.6, 0.0, 1.6]:
			if arena.map.get(arena.cell_of(from + way * u + side * v), " ") not in ".SPH":
				return false
	if from.distance_to(arena.player.position) < 3 or not sees(from):
		return false
	for k in 3:
		var node := Node3D.new()
		node.basis = Basis(side, Vector3.UP, side.cross(Vector3.UP))
		var rust := Arena.matte(Color(["6b4a35", "50463e", "7a5a3c"][k]))
		var boxes := []
		for turn: float in [0.0, PI / 4]:
			boxes.append([Transform3D(Basis(Vector3.RIGHT, turn), Vector3.ZERO), Vector3(4.6, 0.3, 0.3), rust])
		for end: float in [-2.2, 2.2]:
			boxes.append([Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3(end, 0, 0)), Vector3(0.3, 0.44, 0.44), Arena.matte(Color("38322c"))])
		Arena.batch(node, boxes)
		node.position = from - way * k * 1.7 + Vector3.UP * 0.22 + side * randf_range(-0.3, 0.3)
		arena.game.add_child(node)
		all.append({what = "rolls", node = node, t = -0.12 * k, way = way, axis = Vector3.UP.cross(way).normalized(), fast = 0.0, spin = true, at = node.position, hit = false, wide = 2.3, deep = 0.1, high = 0.36})
	arena.play("pipe_rack", from)
	return true

func rolls(hazard: Dictionary, delta: float) -> void:
	if hazard.t < WARNS.rolls:
		return
	hazard.fast = minf(hazard.fast + PULLS * 0.8 * delta, 9)
	if hazard.has("sinks"):
		hazard.sinks += 18 * delta
		if hazard.node.position.y < arena.level.position.y - 30:
			hazard.over = true
		return
	arena.sounds.engine(hazard.node, "pipe_roll", 0.57 + hazard.fast * 0.076)
	meets(hazard, 10)
	var c: Vector2i = arena.cell_of(hazard.node.position + hazard.way * 0.3)
	var there: String = arena.map.get(c, " ")
	if there == " ":
		hazard.sinks = 0.5
		arena.hush(hazard.node.get_node_or_null("motor_pipe_roll"))
	elif there in "#cD/" or hazard.t > 7:
		arena.hush(hazard.node.get_node_or_null("motor_pipe_roll"))
		arena.play("pipe_stop", hazard.node.position, randf_range(0.87, 1.13))
		run.ruins.ring(hazard.node.position, 10, 2.0)
		hazard.what = "rests"

# The slab lies there. The player steps over the slab.
func rests(hazard: Dictionary, _delta: float) -> void:
	hazard.fast = 0.0

# --- The windows ---

func burst_pane() -> void:
	var route: Array[Vector2i] = run.route(6)
	var goal: Variant = ahead(mini(3, route.size() - 1), route)
	if goal == null:
		return
	var best := {}
	var least := 13.0
	for p: Dictionary in arena.shell.panes:
		if not p.broken:
			var far: float = arena.shell.to_global(p.at).distance_to(goal)
			if far < least:
				least = far
				best = p
	if best:
		arena.shell.break_pane(best.i, -best.out, false)
