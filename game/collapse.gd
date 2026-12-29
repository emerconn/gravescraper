extends Node3D
# The way down. A player has rung a boss's bell (toll.gd), and the tower comes down from the top with the player inside: the player runs back down
# through your whole run and out at the front (wayout.gd). arena.collapse is this, from the second stroke until you lie in your grave.
#
# Going down: `plan_of` works out the ways from each floor to the floor below: the stairs, always, a slab that has broken loose and
# leans down like a slide, and a hole to jump through, which hurts. `plan_of` also knows how far every cell is from the nearest way down.
# Two floors below the player are built by the mason while the player runs, with the holes already in the floors (`how.holes`), and `arrive` puts the player on a floor.
# What comes after the player is one number, `front`: how many floors have gone, with the share of the floor that is going now. A floor goes
# from the far end towards the ways out, so whatever falls is always behind the player. The collapse speeds up when the player is far ahead, never written.
# Where the collapse has gone over the player, the player is in the dust, and has DROWNS seconds to get out of the dust.
# What falls and all of the dust is ruins.gd, and what goes wrong in front of you havoc.gd.
# With friends every player runs through a separate copy of the tower, by the same clock.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Rig := preload("res://game/rig.gd")
const Enemy := preload("res://game/enemy.gd")
const Memory := preload("res://game/memory.gd")
const Wayout := preload("res://game/wayout.gd")
const Ruins := preload("res://game/ruins.gd")
const Havoc := preload("res://game/havoc.gd")
const HEAD_START := 6.0 # seconds
const EACH := [6.3, 8.4] # seconds a floor takes to go: at the bottom, and high up
const HIGH_UP := 9.0 # floors from there to there
const USUAL := 9.0 # cells the player has to run on a floor. A longer way gets more time, up to LONGER times as much
const LONGER := 1.7
const BEHIND := 0.42 # floors the collapse likes to be behind the player: the far end of the player's floor goes when the player is halfway through
const DROWNS := 2.3 # seconds you stay alive in the dust
const SLOWEST := [0.68, 0.88] # the collapse never goes slower than this share, however far behind the player is: from floor 5, and from floor 15 on
const LEANS := 7.0 # degrees in the end
const SLIDES := 12.5 # metres a second down a slab
const DROP_HURTS := 3 # health a fall through a hole costs. What the fall really costs is time
const WAKE := 4 # of the player's dead on each floor get up, if the dead still can
const LAMPS := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, shadows_disabled;
uniform float clock = 0.0;
varying float on;
void vertex() { on = pow(1.0 - fract(clock * 1.7 - INSTANCE_CUSTOM.x), 5.0); }
void fragment() { ALBEDO = COLOR.rgb * (0.75 + 3.6 * on); ALBEDO = to_light(ALBEDO); }
"""

static var lamp_shader: Shader

var arena: Node3D
var top := 1 # the floor the bell was rung on
var t := 0.0
var front := 0.0 # floors that have gone
var ahead := 0.0 # cells from where the player came down to the nearest way on
var how := "run" # run, slide (wayout.gd), out, buried
var plans := {} # floor: what `plan_of` says
var sites := {} # floor: the mason's
var maps := {} # floor: the floor's map. The tower keeps only the last few
var asked := {}
var over: Node3D # the floor over you
var heard := -1 # how much of the floor you're on has been told to go
var lids := [] # what the player sees of the floor overhead: [when the lid goes, what], the first at the end
var order := [] # the floor's cells, with the first to go in front: [when, 0-1, cell]
var drowned := 0.0
var hits := 0.0 # until something hits you in there again
var fell := 0.0 # how high up you were when your feet left the floor
var slope := {} # the slab you're on
var fast := 0.0
var threats := 1.2 # seconds until something comes down near you
var loose: Array[Dictionary] = [] # the pieces that are about to come down: {at, t}
var ruins: Ruins
var havoc: Havoc
var lamp_look: ShaderMaterial
var wayout: Wayout
var roar: Node
var way_down := Vector3(0.4, 0, -0.9).normalized() # which way the tower leans
var veil := ColorRect.new()
var veiled := CanvasLayer.new()
var posted := {} # floor: who's waiting there
var fleeing := {} # who only wants to get out
var alone := true
var fates := {} # friend: whether the friend got out
var crew := [] # and which players were there when the bell was rung. A player who comes later waits for the next tower
var bell: Node3D # toll.gd
var counts := true # for a stone in the menu's cemetery. Not from the console
var ready_to := 99 # the lowest floor that is built

func _init(from: Node3D, floor_number: int) -> void:
	arena = from
	top = floor_number
	name = "collapse"
	process_mode = PROCESS_MODE_PAUSABLE
	process_priority = 50 # after the city, whose air the collapse fills with dust

func _ready() -> void:
	ruins = Ruins.new(arena)
	add_child(ruins)
	havoc = Havoc.new(self)
	lamp_look = lamps_look()
	veiled.layer = 0
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0, 0, 0, 0)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veiled.add_child(veil)
	add_child(veiled)

static func lamps_look() -> ShaderMaterial:
	if not lamp_shader:
		lamp_shader = Shader.new()
		lamp_shader.code = LAMPS
	var m := ShaderMaterial.new()
	m.shader = lamp_shader
	return m

# Of the floor below the player only sees what's under the holes, and drawing the rest of that floor as well took a third of a frame.
func peep(root: Node3D, n: int) -> void:
	var holes: Array = plans[n + 1].ways.map(func(w: Dictionary) -> Vector2: return Vector2(w.cells.get_center()) * Arena.CELL)
	var unseen: Array = root.get_meta("unseen", [])
	for on: Node in [root, root.get_node_or_null("shell"), root.get_node_or_null("rig")]:
		for m in on.get_children() if on else []:
			if not m is GeometryInstance3D or not m.visible:
				continue
			var box: AABB = m.transform * m.get_aabb()
			var area := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
			if holes.all(func(h: Vector2) -> bool: return h.distance_to(h.clamp(area.position, area.end)) > 7.0):
				m.hide()
				unseen.append(m)
	root.set_meta("unseen", unseen)

# What the game has to have drawn once before the collapse needs the pictures (warmup.gd).
static func samples() -> Array:
	var lamps := MultiMeshInstance3D.new()
	lamps.multimesh = Ruins.many(1)
	lamps.multimesh.visible_instance_count = 1
	lamps.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.1), Vector3.ZERO))
	lamps.material_override = lamps_look()
	var dawn := Arena.mesh_box(Vector3.ONE * 0.1, Wayout.dawn_look())
	dawn.material_override.render_priority = 0
	return Ruins.samples() + [lamps, dawn]

# Every player has heard the bell. From here on nothing holds. from: the bell, if a player really rang the bell.
func start(from: Node3D = null) -> void:
	bell = from
	arena.player.last.stops() # the enemy that was dragging the player runs as well
	arena.add_child(self)
	arena.collapse = self
	alone = arena.coop == null
	if arena.coop:
		crew = arena.coop.net.others()
	arena.mason.due = INF
	arena.mason.other = {}
	arena.mason.forget()
	arena.yard.market.clear()
	arena.vigil = null
	if arena.goal: # the goal of this floor doesn't matter any more
		arena.goal.process_mode = PROCESS_MODE_DISABLED
		arena.goal = null
	arena.hud.goal("")
	arena.to_spawn = 0
	for w: Dictionary in arena.rush.above.there.duplicate(): # the enemies that waited over the stairs go with that floor
		if is_instance_valid(w.zombie):
			arena.rush.above.gone(w.zombie)
			w.zombie.queue_free()
	arena.rush.elsewhere() # and no tide comes any more
	arena.waking = 0
	arena.boss_due = false
	arena.carriers.clear()
	arena.carriers.came = true
	for system: Node in [arena.debt, arena.rest]: # nobody climbs up any more, and nothing crawls together
		system.process_mode = PROCESS_MODE_DISABLED
		system.hide()
	for s in get_tree().get_nodes_in_group("shops"):
		s.remove_from_group("shops")
	arena.shop = null
	if arena.player.suit: # the player doesn't run in the coffin, nor fall in the coffin any longer
		arena.player.suit.over.stops()
	if arena.player.suit:
		arena.player.suit.leave()
	over = arena.next # the crown of the tower is the first to come
	arena.next = null
	arena.hud.announce("RUN\nWhere light comes up, jump in", true)
	arena.play("crown_break", arena.player.position + Vector3.UP * 12 + way_down * 7)
	arena.player.shake = maxf(arena.player.shake, 1.4)
	ruins.new_floor(arena.level.position.y, [])
	fell = arena.player.position.y
	if arena.player.position.y > arena.level.position.y + 4: # the player was up there already, when a friend rang the bell: that floor gives way first
		arena.player.position = arena.by_stairs(0, 3.0) + Vector3.UP * (arena.level.position.y + 4.6)
		arena.player.velocity = Vector3.DOWN * 5
		fell = arena.player.position.y + 2
	if over:
		await_plan()
	ask(top)
	ask(top - 1)
	ask(top - 2)

func await_plan() -> void:
	while top not in plans:
		await get_tree().process_frame
	if is_instance_valid(over):
		strip(over, top)

# --- Which ways lead down ---

# What this floor needs to know, once the maps of this floor and of the floor below are drawn. Same everywhere for the same tower.
func ask(n: int) -> void:
	if n < 1 or n in asked:
		return
	asked[n] = true
	for k: int in [n, n - 1]:
		if k < 1 or k in maps:
			continue
		while not Floors.is_drawn(arena.tower_seed, k):
			await get_tree().process_frame
		maps[k] = Floors.generate(arena.tower_seed, k)
	while n < top and n + 1 not in plans:
		await get_tree().process_frame
	await think_out(n)
	if n == top:
		if n > 1:
			while n - 1 not in sites or not sites[n - 1].solid or not sites[n - 1].has_meta("ways"):
				await get_tree().process_frame
		open_up(n)
		return
	var holes := []
	for w: Dictionary in plans[n].ways:
		if w.kind in ["slab", "drop"]:
			holes.append(w.cells)
	var site = arena.mason.ask(n, {remembered = true, dark = true, open = true, holes = holes, lid = plans[n + 1].ways.filter(func(w: Dictionary) -> bool: return w.kind != "stairs").map(func(w: Dictionary) -> Rect2i: return w.cells), soon = 4.0})
	sites[n] = site
	ready_to = n
	while not site.solid:
		await get_tree().process_frame
	await furnish(n)
	if n < arena.wave - 1: # no player can see the floor yet
		site.root.hide()
	elif n == arena.wave - 1:
		peep(site.root, n)
	site.set_meta("ways", true)

func breathe(since: int) -> bool:
	return Time.get_ticks_usec() - since > 900 and not arena.Gore.at_once

func think_out(n: int) -> void:
	var since := Time.get_ticks_usec()
	var here: Dictionary = maps[n]
	var arrivals: Array[Vector2i] = []
	if n == top:
		arrivals.append(arena.cell_of(arena.player.position)) # so nothing breaks off under your own feet
	else:
		for w: Dictionary in plans[n + 1].ways:
			arrivals.append(w.lands)
	var ways: Array[Dictionary] = []
	var solid := {} # what came down from above lies there, and the stairs stand there
	var beside := {} # and nothing may break off right beside what stands there
	for c: Vector2i in Arena.cells_of(Arena.stairs_of(n).cells):
		solid[c] = true
	for w: Dictionary in plans[n + 1].ways if n < top else []:
		if w.kind == "slab":
			for c: Vector2i in Arena.cells_of(w.cells):
				solid[c] = true
	if n == top: # the coffins, the machines, the bell: whatever stands there and isn't on the map
		for c: Vector2i in here:
			if here[c] in ".SPH" and stands_there(c):
				solid[c] = true
				for x in 3:
					for y in 3:
						beside[c + Vector2i(x - 1, y - 1)] = true
			if breathe(since):
				await get_tree().process_frame
				since = Time.get_ticks_usec()
		arrivals[0] = nearest_free(here, solid, arrivals[0])
	var blocked := {}
	if n > 1:
		var below: Dictionary = maps[n - 1]
		var s: Dictionary = Arena.stairs_of(n - 1)
		var cells: Rect2i = s.cells
		ways.append({kind = "stairs", cells = cells, enter = Vector2i(cells.position.x, cells.end.y if s.up > 0 else cells.position.y - 1), lands = Vector2i(cells.position.x, cells.position.y - 1 if s.up > 0 else cells.end.y), way = Vector2i(0, -s.up)})
		for c: Vector2i in Arena.cells_of(cells):
			blocked[c] = true
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%d/%d/ways down" % [arena.tower_seed, n])
		var far := spread(here, arrivals, solid)
		var decks: Array = [Rig.of(arena.tower_seed, n).get("decks", {}), Rig.of(arena.tower_seed, n - 1).get("decks", {})]
		var keep := [cells.grow(1), Arena.stairs_of(n).cells.grow(1), Arena.stairs_of(n - 2).cells.grow(1) if n > 2 else Rect2i()]
		if breathe(since):
			await get_tree().process_frame
			since = Time.get_ticks_usec()
		# On the floor below, whatever comes down there may not cut off the way on from the foot of the stairs.
		var under := {} # where the player can get there from the foot of the stairs, once everything has come down
		var lies := {}
		for c: Vector2i in Arena.cells_of(Arena.stairs_of(n - 1).cells):
			lies[c] = true
		var on: Vector2i = Wayout.opening(arena, below).enter
		if n > 2:
			var next: Dictionary = Arena.stairs_of(n - 2)
			on = Vector2i(next.cells.position.x, next.cells.end.y if next.up > 0 else next.cells.position.y - 1)
		var foot: Array[Vector2i] = [ways[0].lands]
		under = spread(below, foot, lies)
		if n == top and is_instance_valid(bell): # the bell goes first, straight down
			var r: Rect2i = bell.falls_through()
			if r.has_area():
				var w := {kind = "drop", bell = true, cells = r, way = Vector2i.ZERO, lands = r.position}
				for c: Vector2i in Arena.cells_of(r): # some of the hole may be over a crate
					if c in under:
						w.lands = c
				for c: Vector2i in Arena.cells_of(r):
					solid.erase(c)
				var about := around(r).filter(func(c: Vector2i) -> bool: return c in far)
				if about and w.lands in under:
					about.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return far[a] < far[b])
					w.enter = about[0]
					ways.append(w)
					for c: Vector2i in Arena.cells_of(r):
						blocked[c] = true
		var fits := func(r: Rect2i) -> bool:
			for k: Rect2i in keep:
				if k.intersects(r):
					return false
			for c: Vector2i in Arena.cells_of(r):
				if here.get(c, " ") != "." or below.get(c, " ") != "." or c in blocked or c in solid or c in beside or decks[0].has(Vector3i(c.x, 1, c.y)) or decks[1].has(Vector3i(c.x, 1, c.y)):
					return false
			return true
		for kind: String in ["slab", "drop", "drop"]:
			var found := []
			var sizes: Array = [Vector2i(2, 4), Vector2i(4, 2)] if kind == "slab" else [Vector2i(2, 2), Vector2i(2, 1), Vector2i(1, 2)]
			for c: Vector2i in far:
				if here[c] != "." or far[c] < 5 or far[c] > 15:
					continue
				if breathe(since):
					await get_tree().process_frame
					since = Time.get_ticks_usec()
				for size: Vector2i in sizes:
					var r := Rect2i(c, size)
					if not fits.call(r):
						continue
					if kind == "drop":
						if ways.all(func(w: Dictionary) -> bool: return (w.cells.get_center() - r.get_center()).length() > 4):
							var beside_deck := Arena.cells_of(r.grow(1)).any(func(o: Vector2i) -> bool: return decks[1].has(Vector3i(o.x, 1, o.y))) # the player would slide onto the walkway, and stand behind the railing
							found.append([absf(far[c] - 8) + (0 if size == Vector2i(2, 2) else 5) + (12 if beside_deck else 0) + rng.randf() * 2, {kind = kind, cells = r, way = Vector2i.ZERO, lands = r.position}])
						break
					for side: int in [-1, 1]: # in at one end, out at the other
						var way := Vector2i(0, side) if size.y > size.x else Vector2i(side, 0)
						var first := r.position if side > 0 else r.end - Vector2i.ONE
						var enter := first - way
						var lands := first + way * 4
						if here.get(enter, " ") in ".SPH" and below.get(lands, " ") in ".SPH" and far.has(enter) and not decks[1].has(Vector3i(lands.x, 1, lands.y)):
							found.append([absf(far[enter] - 7) + rng.randf() * 2, {kind = kind, cells = r, way = way, enter = enter, lands = lands}])
			found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
			for f: Array in found.slice(0, 4): # nothing may be cut off by the new way
				var w: Dictionary = f[1]
				var trial := blocked.duplicate()
				for c: Vector2i in Arena.cells_of(w.cells):
					trial[c] = true
				var in_the_way := trial.duplicate()
				in_the_way.merge(solid)
				var reach := spread(here, [arrivals[0]] as Array[Vector2i], in_the_way)
				if kind == "drop":
					for c: Vector2i in around(w.cells):
						if c in reach and (not w.has("enter") or far.get(c, 99) < far.get(w.enter, 99)):
							w.enter = c
				if kind == "slab":
					var after := lies.duplicate()
					for c: Vector2i in Arena.cells_of(w.cells):
						after[c] = true
					var there := spread(below, foot, after)
					if on not in there or w.lands not in there:
						continue
					if w.has("enter") and w.enter in reach:
						lies = after
						under = there
				elif w.lands not in under:
					continue
				if w.has("enter") and w.enter in reach and ways.all(func(o: Dictionary) -> bool: return o.enter in reach) and arrivals.all(func(a: Vector2i) -> bool: return a in reach or a not in far):
					ways.append(w)
					blocked = trial
					break
	else:
		ways.append(Wayout.opening(arena, here))
	var from: Array[Vector2i] = []
	for w in ways:
		from.append(w.enter)
	var whose := {}
	var holes := blocked.duplicate()
	holes.merge(solid)
	var dist := spread(here, from, holes, whose)
	var most := 1
	for c: Vector2i in dist:
		most = maxi(most, dist[c])
	var p := {ways = ways, dist = dist, far = most, whose = whose, blocked = blocked, arrivals = arrivals, order = []}
	for c: Vector2i in here:
		if breathe(since):
			await get_tree().process_frame
			since = Time.get_ticks_usec()
		if here[c] != " " and c not in blocked:
			p.order.append([goes_when(p, c) * 0.97, c])
	p.order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0]) # the first at the end
	plans[n] = p

# Whether something solid stands in that cell of the floor you're on.
func stands_there(c: Vector2i) -> bool:
	var about := PhysicsShapeQueryParameters3D.new()
	about.shape = BoxShape3D.new()
	about.shape.size = Vector3(0.95, 1.0, 0.95)
	about.transform.origin = arena.cell_center(c.x, c.y) + Vector3.UP * (arena.level.position.y + 0.9)
	about.collision_mask = Arena.WORLD
	return not arena.get_world_3d().direct_space_state.intersect_shape(about, 1).is_empty()

static func nearest_free(map: Dictionary, solid: Dictionary, from: Vector2i) -> Vector2i:
	var best := from
	var least := INF
	for c: Vector2i in map:
		var far := Vector2(c - from).length()
		if far < least and map[c] in ".DSPH" and c not in solid:
			least = far
			best = c
	return best

static func around(r: Rect2i) -> Array:
	var all := []
	for x in range(r.position.x, r.end.x):
		all.append_array([Vector2i(x, r.position.y - 1), Vector2i(x, r.end.y)])
	for y in range(r.position.y, r.end.y):
		all.append_array([Vector2i(r.position.x - 1, y), Vector2i(r.end.x, y)])
	return all

# How many steps away the nearest of the `from` cells is from everywhere the player can walk. whose: and which `from` cell is the nearest.
static func spread(map: Dictionary, from: Array[Vector2i], blocked: Dictionary, whose := {}) -> Dictionary:
	var steps := {}
	var queue: Array[Vector2i] = []
	for i in from.size():
		if from[i] not in steps:
			steps[from[i]] = 0
			whose[from[i]] = i
			queue.append(from[i])
	var k := 0
	while k < queue.size():
		var c := queue[k]
		k += 1
		for way in Floors.WAYS:
			var to := c + way
			if to not in steps and map.get(to, " ") in ".DSPH" and to not in blocked:
				steps[to] = steps[c] + 1
				whose[to] = whose[c]
				queue.append(to)
	return steps

# When a cell goes: 0 first, 1 last. Walls and crates go with the cells beside the walls and crates.
func goes_at(n: int, c: Vector2i) -> float:
	return goes_when(plans[n], c)

static func goes_when(p: Dictionary, c: Vector2i) -> float:
	if c in p.blocked:
		return 1.0
	var d: int = p.dist.get(c, -1)
	if d < 0:
		for way in Floors.WAYS:
			d = maxi(d, p.dist.get(c + way, -1))
	return 0.0 if d < 0 else 1.0 - float(d) / p.far

# --- What's down there ---

# Whatever leads down onto this floor, the lamps to the next way, and who's waiting there.
func furnish(n: int) -> void:
	var root: Node3D = sites[n].root
	for w: Dictionary in plans[n + 1].ways:
		await get_tree().process_frame
		if not is_instance_valid(root):
			return
		match w.kind:
			"stairs": hang_stairs(root, n)
			"slab": lay_slab(root, w, arena.builder.ground_of(n + 1))
			"drop": heap(root, w)
	if n == 1 and not wayout:
		wayout = Wayout.new(self, plans[1].ways[0])
		add_child(wayout)
	await get_tree().process_frame
	if is_instance_valid(root):
		light(root, n)
	for k in 5:
		await get_tree().process_frame
		await get_tree().process_frame
		if is_instance_valid(root):
			post(n, k)

func add_solid(root: Node3D, points: PackedVector3Array) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = ConvexPolygonShape3D.new()
	shape.shape.points = points
	var body := StaticBody3D.new()
	body.collision_layer = Arena.WORLD
	body.add_child(shape)
	root.add_child(body)

# The steps the player came up by have come loose again. Under the steps there's a smooth ramp, as always.
func hang_stairs(root: Node3D, n: int) -> void:
	var up: int = Arena.stairs_of(n).up
	var area := Arena.stairwell(n)
	var foot := area.position.y if up > 0 else area.end.y
	var head := area.end.y if up > 0 else area.position.y
	var run := area.size.y / Arena.STEPS
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([arena.tower_seed, n, "steps"])
	var all := []
	for i in Arena.STEPS:
		if i in [3, 11, 12]:
			continue
		var high := (i + 0.5) * Arena.FLOOR_H / Arena.STEPS
		var tilt := Basis.from_euler(Vector3(rng.randfn(0, 0.05), rng.randfn(0, 0.05), rng.randfn(0, 0.09)))
		var at := Vector3(area.get_center().x, high - Arena.STEP_H / 2, foot + up * (i + 0.5) * run)
		all.append([Transform3D(tilt, at), Vector3(area.size.x, Arena.STEP_H, run), arena.stone])
		all.append([Transform3D(tilt, at + Vector3.UP * Arena.STEP_H / 2), Vector3(area.size.x + 0.006, 0.05, 0.06), arena.amber])
	Arena.batch(root, all)
	var points := PackedVector3Array()
	for x: float in [area.position.x, area.end.x]:
		for y: float in [0, -Arena.STEP_H]:
			points.append_array([Vector3(x, y, foot), Vector3(x, Arena.FLOOR_H + y, head)])
	add_solid(root, points)

# A piece of the floor above that broke off at one end.
func lay_slab(root: Node3D, w: Dictionary, look: Material) -> void:
	var r := Rect2(w.cells.position * Arena.CELL, w.cells.size * Arena.CELL)
	var way := Vector3(w.way.x, 0, w.way.y)
	var side := way.cross(Vector3.UP)
	var middle := Vector3(r.get_center().x, 0, r.get_center().y)
	var long: float = Arena.CELL * 4 - 0.1
	var a := middle - way * long / 2 + Vector3.UP * (Arena.FLOOR_H - 0.03) # in your floor, and
	var b := middle + way * long / 2 # on this one
	var down := (b - a).normalized()
	var turn := Basis(side, down.cross(side).normalized() * -1, down) # the y of the basis is up
	if turn.y.y < 0:
		turn = Basis(-side, -turn.y, down)
	var half: float = Arena.CELL - 0.06
	var points := PackedVector3Array()
	for at: Vector3 in [a, b]:
		for k: float in [-half, half]:
			points.append_array([at + side * k, at + side * k - turn.y * 0.45])
	add_solid(root, points)
	var stone: Color = Color(Floors.theme(arena.tower_seed, sites_number(root) + 1).stone)
	var all := []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.cells, "slab"])
	var pieces := 4
	for k in pieces: # broken across, but the slab's iron still holds the slab together
		var from := a.lerp(b, float(k) / pieces)
		var to := a.lerp(b, float(k + 1) / pieces)
		var size := Vector3(half * 2, 0.42, from.distance_to(to) - 0.07)
		root.add_child(Arena.mesh_box(size, look))
		var m: MeshInstance3D = root.get_child(-1)
		m.transform = Transform3D(turn * Basis(Vector3.BACK, rng.randf_range(-0.012, 0.012)), (from + to) / 2 - turn.y * 0.215)
		for j in 3:
			all.append([Transform3D(turn, to - turn.y * 0.2 + side * rng.randf_range(-half, half)), Vector3(0.035, 0.035, 0.5), Arena.matte(Color("6a3f28"))])
	for k in 16: # what broke off the slab's edges
		var u := rng.randf()
		var lump := Vector3(rng.randf_range(0.2, 0.5), rng.randf_range(0.15, 0.4), rng.randf_range(0.2, 0.5))
		all.append([Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * 2), a.lerp(b, u) + side * half * (1.0 if k % 2 else -1.0) - turn.y * 0.1), lump, Arena.matte((stone * rng.randf_range(0.55, 1.0)).clamp())])
	Arena.batch(root, all)
	w.a = a
	w.b = b
	w.down = down
	w.side = side
	w.y = root.position.y

func sites_number(root: Node3D) -> int:
	return Arena.Mason.site_of(root).number if Arena.Mason.site_of(root) else arena.wave

# Where you come down: what broke out of the floor above lies there.
func heap(root: Node3D, w: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.cells, "heap"])
	var middle := Vector3((w.cells.position.x + w.cells.size.x / 2.0) * Arena.CELL, 0, (w.cells.position.y + w.cells.size.y / 2.0) * Arena.CELL)
	var stone: Color = Color(Floors.theme(arena.tower_seed, sites_number(root) + 1).stone)
	var all := []
	for k in 22:
		var a := rng.randf() * TAU
		var far := rng.randf_range(0.2, 2.1)
		var size := Vector3(rng.randf_range(0.4, 1.3), rng.randf_range(0.12, 0.3), rng.randf_range(0.4, 1.1))
		all.append([Transform3D(Basis.from_euler(Vector3(rng.randfn(0, 0.16), a, rng.randfn(0, 0.16))), middle + Vector3(cos(a) * far, 0.05 + rng.randf() * 0.12, sin(a) * far)), size, Arena.matte((stone * rng.randf_range(0.5, 1.0)).clamp())])
	Arena.batch(root, all)
	if w.has("bell"): # the bell broke in two down there, and there the halves lie
		for k in 2:
			var half := Arena.Bodies.prop("bell%d" % k, Arena.Bodies.Giants.bell(k))
			half.transform = Transform3D(Basis(Vector3.UP, 0.7 + k * 2.6) * Basis(Vector3.RIGHT, 1.35), middle + Vector3(1.5 - k * 3.0, 0.35, 0.8 - k * 1.7)).scaled_local(Vector3.ONE * arena.Toll.BIG)
			root.add_child(half)

# Little lamps in the floor that run towards the way down, and a light that comes up out of the way down.
func light(root: Node3D, n: int) -> void:
	var p: Dictionary = plans[n]
	var spots := {} # cell: the way on from there
	for from: Vector2i in p.arrivals:
		var c := from
		if c not in p.dist: # you come down in the middle of something
			for near: Vector2i in around(Rect2i(from, Vector2i.ONE)):
				if near in p.dist:
					c = near
		while c in p.dist and c not in spots:
			var best := c
			for way in Floors.WAYS:
				if p.dist.get(c + way, 999) < p.dist[best]:
					best = c + way
			spots[c] = best - c if best != c else towards(p.ways[p.whose[c]], c)
			if best == c:
				break
			c = best
	var chain := MultiMeshInstance3D.new()
	chain.multimesh = Ruins.many(spots.size() * 2)
	chain.multimesh.visible_instance_count = -1
	chain.material_override = lamp_look
	chain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var i := 0
	for c: Vector2i in spots:
		var way := Vector3(spots[c].x, 0, spots[c].y)
		var middle: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * 0.035
		for side: float in [-1.0, 1.0]: # an arrowhead
			chain.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(way.x, way.z) + side * 0.75).scaled_local(Vector3(0.2, 0.05, 0.85)), middle + way.cross(Vector3.UP) * side * 0.27))
			chain.multimesh.set_instance_color(i, Color("ffb23c"))
			chain.multimesh.set_instance_custom_data(i, Color(-p.dist.get(c, 0) * 0.13, 0, 0))
			i += 1
	root.add_child(chain)
	if n != top: # on the top floor the lights come one by one (open_up)
		for w: Dictionary in p.ways:
			glows(root, w, n)
	var along := spots.keys()
	var lamps := []
	var stands := []
	for k in range(1, along.size(), 4): # emergency lamps, knocked over
		if stands.size() >= 14:
			break
		var way := Vector3(spots[along[k]].x, 0, spots[along[k]].y)
		var foot: Vector3 = arena.cell_center(along[k].x, along[k].y) + way.cross(Vector3.UP) * 0.82
		stands.append([Transform3D(Basis(Vector3.UP, k * 1.3) * Basis(Vector3.RIGHT, 0.2), foot + Vector3.UP * 0.12), Vector3(0.3, 0.24, 0.3), arena.slate])
		stands.append([Transform3D(Basis(Vector3.UP, k * 1.3) * Basis(Vector3.RIGHT, 0.2), foot + Vector3.UP * 0.3), Vector3(0.22, 0.16, 0.22), Arena.glow(Color("ff6a30"), 3.0)])
		var red := OmniLight3D.new()
		red.position = foot + Vector3.UP * 0.9
		red.light_color = Color("ff7a3c")
		red.light_energy = 3.4
		red.light_specular = 0.2
		red.omni_range = 8.5
		red.visible = root == arena.level
		lamps.append(red)
		root.add_child(red)
	root.set_meta("guides", lamps)
	Arena.batch(root, stands)

# Where the way leads down: a torn edge, and light that comes up out of the hole.
func glows(root: Node3D, w: Dictionary, n: int) -> void:
	var middle := Vector3((w.cells.position.x + w.cells.size.x / 2.0) * Arena.CELL, 0, (w.cells.position.y + w.cells.size.y / 2.0) * Arena.CELL)
	var glow := OmniLight3D.new()
	glow.position = middle + Vector3.DOWN * 1.1
	glow.light_color = Color("ffc070")
	glow.light_energy = 7.0
	glow.light_specular = 0.2
	glow.omni_range = 8.0
	root.add_child(glow)
	root.set_meta("glows", root.get_meta("glows", []) + [glow])
	if root == arena.level:
		ruins.lamps.append(glow)
	if w.kind == "out": # the night out there
		glow.position = w.at + Vector3(0, 2.0, 1.0)
		glow.light_color = Color("bcd6ff")
		return
	ruins.shaft(root, middle, Vector2(w.cells.size) * Arena.CELL - Vector2.ONE * 0.3, 5.6, 4.0 if w.kind != "stairs" else 2.4, 1.0 if w.kind != "stairs" else 0.7)
	if w.kind != "stairs":
		tatter(root, w.cells, Color(Floors.theme(arena.tower_seed, n).stone))

# The edge of a hole is never straight: what's left of the slab sticks out over the hole, and so does the iron that held the slab together.
func tatter(root: Node3D, cells: Rect2i, stone: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([cells, "torn"])
	var r := Rect2(cells.position * Arena.CELL, cells.size * Arena.CELL)
	var all := []
	for side in 4:
		var long := r.size.x if side < 2 else r.size.y
		var u := 0.0
		while u < long:
			var wide := rng.randf_range(0.25, 0.7)
			var out := maxf(rng.randfn(0.2, 0.22), 0.05) # how far the lump sticks out
			var at := Vector3(r.position.x + u + wide / 2, 0, r.position.y + out / 2 if side == 0 else r.end.y - out / 2) if side < 2 else Vector3(r.position.x + out / 2 if side == 2 else r.end.x - out / 2, 0, r.position.y + u + wide / 2)
			var size := Vector3(wide, rng.randf_range(0.2, 0.46), out + 0.14) if side < 2 else Vector3(out + 0.14, rng.randf_range(0.2, 0.46), wide)
			var inward := (Vector3(r.get_center().x, 0, r.get_center().y) - at) * (Vector3(0, 0, 1) if side < 2 else Vector3(1, 0, 0))
			all.append([Transform3D(Basis.from_euler(Vector3(rng.randfn(0, 0.09), rng.randfn(0, 0.1), rng.randfn(0, 0.09))), at + Vector3.DOWN * (size.y / 2 - rng.randf_range(-0.05, 0.03))), size, Arena.matte((stone * rng.randf_range(0.6, 1.15)).clamp())])
			if rng.randf() < 0.55: # iron, bent down
				var iron := rng.randf_range(0.5, 1.2)
				var way := inward.normalized()
				var tilt := Basis(way.cross(Vector3.UP).normalized(), -rng.randf_range(0.1, 1.0)) * Basis(Vector3.UP, atan2(way.x, way.z) + rng.randfn(0, 0.3))
				all.append([Transform3D(tilt, at + Vector3.DOWN * 0.24 + tilt.z * (out + iron) / 2), Vector3(0.045, 0.045, iron), Arena.matte(Color("6a3f28"))])
			u += wide
	for k in 7: # lumps of the slab on the floor around
		var a := rng.randf() * TAU
		var off := Vector3(cos(a) * (r.size.x / 2 + rng.randf_range(0.1, 0.8)), 0.06, sin(a) * (r.size.y / 2 + rng.randf_range(0.1, 0.8)))
		all.append([Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * 3), Vector3(r.get_center().x, 0, r.get_center().y) + off), Vector3(rng.randf_range(0.12, 0.35), rng.randf_range(0.1, 0.24), rng.randf_range(0.12, 0.3)), Arena.matte((stone * rng.randf_range(0.5, 1.0)).clamp())])
	Arena.batch(root, all)

func towards(w: Dictionary, c: Vector2i) -> Vector2i:
	if w.way != Vector2i.ZERO:
		return w.way
	for way in Floors.WAYS:
		if w.cells.has_point(c + way):
			return way
	return Vector2i.UP

# The cells you'd come through from here if you went where the lamps go.
func route(most := 12) -> Array[Vector2i]:
	var all: Array[Vector2i] = []
	if arena.wave not in plans:
		return all
	var p: Dictionary = plans[arena.wave]
	var c: Vector2i = arena.cell_of(arena.player.position)
	if c not in p.dist:
		return all
	while all.size() < most:
		all.append(c)
		var best := c
		for way in Floors.WAYS:
			if p.dist.get(c + way, 999) < p.dist[best]:
				best = c + way
		if best == c:
			break
		c = best
	return all

# Enemies who wait for the player there, and enemies who only want to get out. k: the enemy's number.
func post(n: int, k: int) -> void:
	var p: Dictionary = plans[n]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([arena.tower_seed, n, k, "post"])
	var flees := k >= 3
	var spots: Array = p.dist.keys().filter(func(c: Vector2i) -> bool:
		var near: int = p.arrivals.map(func(a: Vector2i) -> int: return absi(a.x - c.x) + absi(a.y - c.y)).min()
		return maps[n][c] == "." and (near in range(3, 7) if flees else near > 4 and p.dist[c] in range(1, 8)))
	if not spots:
		return
	var c: Vector2i = spots[rng.randi() % spots.size()]
	var e: Enemy = arena.make_enemy("runner" if flees else ["walker", "walker", "runner", "spitter"][rng.randi() % (3 if n < 4 else 4)])
	e.position = arena.cell_center(c.x, c.y) + Vector3.UP * (Arena.floor_y(n) + 0.05)
	e.process_mode = PROCESS_MODE_DISABLED
	arena.game.add_child(e)
	e.rising = 0.0
	e.ground = Arena.floor_y(n)
	e.remove_from_group("enemies")
	e.hide()
	if flees:
		fleeing[e] = true
		e.speed = randf_range(6.0, 7.4)
	posted[n] = posted.get(n, []) + [e]

# --- The floor the bell was rung on ---

# The floor breaks open under every player's feet.
func open_up(n: int) -> void:
	var root: Node3D = arena.level
	var all: Array = plans[n].ways.duplicate()
	if all.any(func(w: Dictionary) -> bool: return w.has("bell")):
		all.push_front(all.pop_at(all.find_custom(func(w: Dictionary) -> bool: return w.has("bell"))))
		await bell.breaks_loose()
	elif is_instance_valid(bell):
		bell.stays()
	for w: Dictionary in all:
		if not is_instance_valid(root) or arena.level != root:
			return
		if w.kind in ["slab", "drop", "stairs"]:
			tear(root, Rect2(w.cells.position * Arena.CELL, w.cells.size * Arena.CELL))
			var middle := Vector3(w.cells.position.x + w.cells.size.x / 2.0, 0, w.cells.position.y + w.cells.size.y / 2.0) * Arena.CELL + root.position
			for x in w.cells.size.x:
				for y in w.cells.size.y:
					var c: Vector2i = w.cells.position + Vector2i(x, y)
					arena.map[c] = " "
					arena.grid.set_point_solid(c)
					arena.clings.floor_goes(c)
			arena.play("floor_rips", middle, randf_range(0.82, 1.08))
			glows(root, w, n)
			for k in 5:
				ruins.cloud(middle + Vector3(randfn(0, 1.0), randf_range(-1.6, -0.6), randfn(0, 1.0)), Vector3(randfn(0, 1.0), 0, randfn(0, 1.0)), randf_range(1.0, 1.9), ruins.clock + randf() * 0.4)
			ruins.ring(middle, 26, 4.5)
			arena.player.shake = maxf(arena.player.shake, 1.2)
			await get_tree().create_timer(0.5, false).timeout
			if not is_instance_valid(root) or arena.level != root:
				return
	light(root, n)

# Takes a piece out of the floor, whatever the floor is made of there.
func tear(root: Node3D, out: Rect2) -> void:
	for body in root.find_children("*", "StaticBody3D", true, false):
		if not body.collision_layer & Arena.WORLD:
			continue
		for shape in body.get_children():
			if not shape is CollisionShape3D or shape.disabled or not shape.shape is BoxShape3D or absf(shape.shape.size.y - Arena.SLAB_H) > 0.01 or absf(shape.position.y + Arena.SLAB_H / 2) > 0.02:
				continue
			var size: Vector3 = shape.shape.size
			var whole := Rect2(shape.position.x - size.x / 2, shape.position.z - size.z / 2, size.x, size.z)
			if not whole.intersects(out.grow(-0.02)):
				continue
			var look: Material = arena.builder.ground_of(maxi(arena.wave, 1))
			shape.disabled = true
			for m in body.get_parent().get_children():
				if m is MeshInstance3D and m.position.is_equal_approx(shape.position) and m.mesh is BoxMesh and m.mesh.size.is_equal_approx(size):
					look = m.material_override
					m.hide()
			var cut := whole.intersection(out)
			for r: Rect2 in [Rect2(whole.position, Vector2(cut.position.x - whole.position.x, whole.size.y)), Rect2(cut.end.x, whole.position.y, whole.end.x - cut.end.x, whole.size.y),
					Rect2(cut.position.x, whole.position.y, cut.size.x, cut.position.y - whole.position.y), Rect2(cut.position.x, cut.end.y, cut.size.x, whole.end.y - cut.end.y)]:
				if r.size.x > 0.01 and r.size.y > 0.01:
					arena.builder.slab(patches(root), r, look)
	for m in root.get_children(): # the steps that rose to close the hole
		if m is MeshInstance3D and m.is_in_group("over_hole") and out.has_point(Vector2(m.position.x, m.position.z)):
			m.hide()
			m.remove_from_group("over_hole")
	arena.stains.wipe(AABB(Vector3(out.position.x, root.position.y - 1, out.position.y), Vector3(out.size.x, 2, out.size.y)))

func patches(root: Node3D) -> Node3D:
	var on: Node3D = root.get_node_or_null("torn")
	if not on:
		on = Node3D.new()
		on.name = "torn"
		root.add_child(on)
	return on

# --- Every step ---

func _physics_process(delta: float) -> void:
	if how == "run" and arena.over: # something else was the end of you
		how = "buried"
		if arena.coop:
			arena.coop.net.tell("fate", [false])
		gone()
	if how != "run":
		return
	t += delta
	var me = arena.player
	arena.alive = 0
	arena.to_spawn = 0
	me.stamina = minf(me.stamina + delta * 0.13, 1) # you've never run like this
	if arena.wave in plans:
		come_on(delta)
	if arena.level and me.position.y < arena.level.position.y - 2.6 and arena.wave > 1:
		arrive()
	land()
	slide(delta)
	falls_past(delta)
	drown(delta)
	threaten(delta)
	havoc.step(delta)
	herd()
	if arena.wave == 1 and wayout and wayout.is_at(me.position):
		how = "slide"
		wayout.go()

# How far the collapse is, and what goes in this step.
func come_on(delta: float) -> void:
	if t < HEAD_START:
		return
	var me = arena.player
	var n: int = arena.wave
	var mine := top - n + 0.9 * clampf(goes_at(n, arena.cell_of(me.position)), 0, 1)
	var each: float = lerpf(EACH[0], EACH[1], clampf((top - front - 1) / HIGH_UP, 0, 1)) * clampf(ahead / USUAL, 1, LONGER)
	var pace := clampf(1 + (mine - front - BEHIND) * 4, lerpf(SLOWEST[0], SLOWEST[1], clampf((top - 5) / 10.0, 0, 1)), 5) if alone else 0.85
	front += delta / each * pace
	if front >= top - n + 1: # the floor has all gone, and the player with the floor
		front = top - n + 1.0
	if n != heard: # a new floor to eat
		heard = n
		order = plans[n].order.duplicate()
		if arena.shell:
			arena.shell.roof.collision_layer = 0
	var share := front - (top - n)
	var gone := 0
	while order and order[-1][0] < share and gone < 9: # not all in one step
		come_down(order.pop_back()[1], n)
		gone += 1
	while lids and lids[-1][0] < share: # the floor over the player comes down along with this floor
		var m: Variant = lids.pop_back()[1]
		if is_instance_valid(m):
			m.hide()
	if mine - front < 0.45 and Engine.get_physics_frames() % 2 == 0 and me.velocity.length() > 2: # the grit that the collapse throws ahead overtakes the player, along the floor
		var goes: Vector3 = me.velocity.normalized() * Vector3(1, 0, 1)
		ruins.grit(me.position - goes * randf_range(1, 4) + goes.cross(Vector3.UP) * randf_range(0.7, 3.2) * (1 if randf() < 0.5 else -1) + Vector3.UP * randf_range(0, 0.7), goes * randf_range(9, 17), randf_range(0.08, 0.3))
	if share > -0.6 and share < 0 and Engine.get_physics_frames() % 7 == 0: # the collapse is still busy overhead, and what falls there comes through the holes
		for w: Dictionary in plans.get(n + 1, {ways = []}).ways:
			var at := Vector3((w.cells.position.x + randf() * w.cells.size.x) * Arena.CELL, Arena.floor_y(n) + 0.15, (w.cells.position.y + randf() * w.cells.size.y) * Arena.CELL)
			ruins.shard(Transform3D(Basis(Vector3.UP, randf() * TAU), at), Vector3(randf_range(0.2, 0.6), 0.25, randf_range(0.2, 0.5)), Color(Floors.theme(arena.tower_seed, n + 1).stone) * randf_range(0.5, 1), 5.8)
			ruins.ring(at, 3, 1.6, 0.15)

# One cell of the floor the player is on: what's over the cell lands there.
func come_down(c: Vector2i, n: int) -> void:
	var middle: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * Arena.floor_y(n)
	var stone := Color(Floors.theme(arena.tower_seed, n).stone)
	var on: float = Arena.WALL_H if maps[n][c] == "#" else Arena.CRATE_H if maps[n][c] == "c" else 0.0
	for k in 4:
		var size := Vector3(randf_range(1.2, 1.9), randf_range(0.3, 0.5), randf_range(1.2, 1.9)) if k == 0 else Vector3(randf_range(0.3, 0.9), randf_range(0.2, 0.5), randf_range(0.3, 0.8))
		ruins.shard(Transform3D(Basis.from_euler(Vector3(randfn(0, 0.3), randf() * TAU, randfn(0, 0.3))), middle + Vector3(randf_range(-0.7, 0.7), on + 0.2 + k * 0.25, randf_range(-0.7, 0.7))), size, stone * randf_range(0.5, 1.15), 5.6 + randf() * 2, ruins.clock + randf() * 0.25)
	var way := out_of(n, c)
	for k in 2: # a wall of dust, up to the ceiling, that rolls on towards the player
		ruins.cloud(middle + Vector3(randf_range(-0.8, 0.8), 0.7 + k * 2.1 + randf() * 0.7, randf_range(-0.8, 0.8)), way * randf_range(2.0, 5.0) + Vector3(randfn(0, 0.8), 0, randfn(0, 0.8)), randf_range(2.5, 3.8), ruins.clock + 0.1 + randf() * 0.35)
	for k in 5: # and frayed at the front of the dust
		ruins.grit(middle + Vector3(randf_range(-1, 1), randf_range(0.2, 2.8), randf_range(-1, 1)), way * randf_range(4, 14) + Vector3(randfn(0, 1.5), 0, randfn(0, 1.5)), randf_range(0.12, 0.45), ruins.clock + 0.1 + randf() * 0.3)
	open_ceiling(c)
	if arena.shell and randf() < 0.12:
		for p: Dictionary in arena.shell.panes:
			if not p.broken and Vector2(p.at.x - middle.x, p.at.z - middle.z).length() < 4:
				arena.shell.break_pane(p.i, p.out, false)
				break
	if randf() < 0.2:
		arena.play("floor_folds", middle, randf_range(0.74, 1.2))
	for e: Enemy in arena.near(middle, 1.5): # enemies who weren't fast enough
		crush(e)

# The panel there is gone, if there was one.
func open_ceiling(c: Vector2i) -> void:
	if arena.shell and c in arena.shell.covered:
		for b: Array in arena.shell.take_off(c):
			b[1] = Vector3.ZERO
			if b.size() > 3:
				b[3].set_instance_transform(b[4], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))

func out_of(n: int, c: Vector2i) -> Vector3:
	var p: Dictionary = plans[n]
	for way in Floors.WAYS:
		if p.dist.get(c + way, 999) < p.dist.get(c, 998):
			return Vector3(way.x, 0, way.y)
	return Vector3.ZERO

func crush(e: Enemy) -> void:
	if e.boss or e == arena.player.leech:
		return
	arena.spray(e.position + Vector3.UP, Vector3.UP, 1.6)
	arena.splat(e.position + Vector3.UP * 0.02, Vector3.UP, 1.9)
	arena.play("slab_crush", e.position, randf_range(0.8, 1.1))
	gone_for_good(e)

# Whatever had hold of the enemy, or the enemy had hold of, has to know first: the display looks at the enemies who stand over the player before the next step.
func gone_for_good(e: Node3D) -> void:
	fleeing.erase(e)
	if e is Enemy:
		if e.clutch:
			e.clutch.let_go(false)
		var edge = arena.player.edge
		for all: Array in [edge.above, edge.below]:
			for w: RefCounted in all.duplicate():
				if w.e == e:
					all.erase(w)
		if edge.taken and edge.taken.e == e:
			edge.taken = null
		if arena.coop:
			arena.coop.roll.erase(e.tag)
	e.queue_free()

# You're through the floor.
func arrive() -> void:
	var n: int = arena.wave - 1
	if n not in sites or not is_instance_valid(sites[n]):
		return
	var site = sites[n]
	arena.level.set_meta("noted", true) # nobody will ever see that one again
	if is_instance_valid(over):
		arena.mason.clear_away(over)
	if arena.rig: # what hangs below the rig would be in the player's face
		arena.rig.under.hide()
		arena.rig.under.process_mode = PROCESS_MODE_DISABLED
	over = arena.come_to(site)
	arena.city.raise_to(Arena.floor_y(maxi(ready_to, 1)), Arena.ground_plan(arena.tower_seed, maxi(ready_to, 1), 99))
	arena.city.turn_to(Floors.weather(arena.tower_seed, n)) # the player should see how the tower leans
	sites.erase(n)
	ahead = plans[n].dist.get(arena.cell_of(arena.player.position), USUAL)
	for c: Vector2i in plans[n].blocked:
		arena.map[c] = " "
		if arena.grid.is_in_boundsv(c):
			arena.grid.set_point_solid(c)
	for e: Variant in posted.get(n, []):
		if is_instance_valid(e):
			e.show()
			e.process_mode = PROCESS_MODE_INHERIT
			e.add_to_group("enemies")
			e.screamed = false
	site.root.show()
	for lamp in site.root.get_meta("guides", []):
		lamp.show()
	for m: Variant in site.root.get_meta("unseen", []):
		if is_instance_valid(m):
			m.show()
	if n - 1 in sites: # and now you can see down there
		sites[n - 1].root.show()
		peep(sites[n - 1].root, n - 1)
	strip(over, n)
	for group: String in ["enemies", "bodies", "gibs", "drops"]: # anything still two floors up is under the whole collapse
		for e in get_tree().get_nodes_in_group(group):
			if e != arena.player.leech and (e.position.y > Arena.floor_y(n + 2) - 1.5 or e.position.y > Arena.floor_y(n + 1) - 1.5 and Vector2(e.position.x - arena.player.position.x, e.position.z - arena.player.position.z).length() > 7): # or of what's coming down on the one you left
				gone_for_good(e)
	loose.clear()
	threats = 1.0
	posted.erase(n)
	ask(n - 2)
	arena.play("above_gives", arena.player.position + Vector3.UP * 6, randf_range(0.83, 1.1))
	ruins.new_floor(Arena.floor_y(n), site.root.get_meta("guides", []) + site.root.get_meta("glows", []))
	ruins.ring(arena.player.position * Vector3(1, 0, 1) + Vector3.UP * Arena.floor_y(n), 24, 4.0) # what comes through with you, along the floor: you want to see where to go
	havoc.new_floor()
	if arena.wave == 1 and wayout:
		wayout.open_up()

# Of the floor overhead, the player only sees the underside from now on, and the underside goes piece by piece as the player's floor does.
func strip(above: Node3D, n: int) -> void:
	lids.clear()
	var rest := []
	for m in above.get_children() + (above.get_node("torn").get_children() if above.has_node("torn") else []):
		if m is MeshInstance3D and m.mesh is BoxMesh and absf(m.mesh.size.y - Arena.SLAB_H) < 0.01:
			if m.visible:
				lids.append([goes_at(n, Vector2i(floori(m.position.x / Arena.CELL), floori(m.position.z / Arena.CELL))), m])
		elif m is Node3D and not m is StaticBody3D and m.name != "torn":
			rest.append(m)
	lids.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	await get_tree().create_timer(0.7, false).timeout
	for i in rest.size():
		if i % 6 == 0:
			await get_tree().process_frame
		if is_instance_valid(rest[i]):
			rest[i].hide()
	arena.stains.clean_up(-INF, Arena.floor_y(n + 1) - 0.1)

# The player's feet find something. A long way down the landing hurts.
func land() -> void:
	var me = arena.player
	if not me.is_on_floor():
		fell = maxf(fell, me.position.y)
		return
	var far: float = fell - me.position.y
	fell = me.position.y
	if far < 3.5 or slope or me.suit or me.flight.how != "" or me.fall.how == "lands":
		return
	me.fall.lands(clampf((far - 4) / 6, 0, 1), me.velocity) # on one knee and a fist, and the landing costs the player time
	me.shake = maxf(me.shake, 1.1)
	arena.play("body_fall", me.position, clampf(1.18 - far * 0.04, 0.7, 1.0))
	if not me.god:
		me.health = maxi(me.health - DROP_HURTS, mini(me.health, 1))
	ruins.ring(me.position, 26, 3.5)

# Down a slab on the seat of your trousers.
func slide(delta: float) -> void:
	var me = arena.player
	var was := slope
	slope = {}
	if me.suit or me.edge.how:
		return
	for n: int in [arena.wave + 1, arena.wave]:
		for w: Dictionary in plans.get(n, {ways = []}).ways:
			if not w.has("down"):
				continue
			var a: Vector3 = w.a + Vector3.UP * w.y
			var off: Vector3 = me.position - a
			var along := Vector2(off.x, off.z).dot(Vector2(w.way.x, w.way.y))
			if along < 0.35 or along > 7.6 or absf(off.dot(w.side)) > 1.95:
				continue
			var high: float = off.y + along * Arena.FLOOR_H / 7.9
			if high > -0.6 and high < (0.55 if not was else 0.9):
				slope = w
	if not slope:
		if was:
			me.holds.end("slope")
			me.velocity = Vector3(was.way.x, 0, was.way.y) * minf(fast, 9.0)
			me.body.speed.y -= 2.5
			me.arms.speed.y -= 1.5
			me.shake = maxf(me.shake, 0.6)
			arena.play("boot_brake")
			fell = me.position.y
		return
	if not was:
		fast = clampf(me.velocity.dot(slope.down), 4.5, SLIDES)
		arena.play("trouser_skid", null, 0.77)
	if not me.holds.has("slope") and not me.holds.take("slope", self):
		return
	fast = minf(fast + 13 * delta, SLIDES)
	var steer: float = Input.get_axis("left", "right")
	var aside: Vector3 = me.basis.x * steer * 2.6
	me.dragged = slope.down * fast + slope.side * aside.dot(slope.side) + Vector3.DOWN * 0.8
	me.body.speed.y -= 150 * delta # you sit
	me.neck.speed += Vector3(randfn(0, 6), 0, randfn(0, 6)) * delta * 4
	fell = me.position.y
	if Engine.get_physics_frames() % 2 == 0:
		var grit = arena.burst(me.position + slope.down * 0.6 + Vector3.UP * 0.1, Color("9a8f80"), 7, 0.06)
		grit.direction = Vector3.UP + slope.down
		grit.slowest = 1
		grit.fastest = 5
		grit.life = 0.5
	if Engine.get_physics_frames() % 16 == 0:
		arena.play("trouser_skid", null, 0.58 + fast * 0.058)

func let_go() -> void:
	slope = {}

func still() -> bool:
	return not slope.is_empty() or how == "slide"

# The collapse has gone over the player: for a moment the player can still get out.
func drown(delta: float) -> void:
	var me = arena.player
	var n: int = arena.wave
	if n not in plans:
		return
	var share := front - (top - n)
	var c: Vector2i = arena.cell_of(me.position)
	var inside: bool = share > 0 and me.position.y < Arena.floor_y(n) + 5 and goes_at(n, c) * 0.97 + 0.015 < share or share >= 1
	if not inside:
		drowned = maxf(drowned - delta * 1.5, 0)
		return
	if drowned <= 0:
		hits = 0.25
		arena.play("smothers")
	drowned += delta
	hits -= delta
	if hits <= 0:
		hits = randf_range(0.5, 0.75)
		me.shake = maxf(me.shake, 1.3)
		me.velocity *= 0.4
		me.neck.speed += Vector3(-2.5, 0, randf_range(-3, 3))
		me.body.speed.y -= 3
		arena.play("dust_cough", null, randf_range(0.82, 1.15))
		arena.play("floor_folds", me.position + Vector3.UP * 2, 0.63)
		if not me.god:
			me.health = maxi(me.health - 6, mini(me.health, 1)) # the dust is meant to make the player slow, not dead
			arena.hud.hurt_flash(randf() * TAU)
	if drowned > DROWNS and not (me.god and share < 1):
		bury()

# What a blow does to the player on the way down: the blow costs time more than health, and what kills the player is being too late. With nothing left the player goes
# over, and going over is worse.
func takes(damage: int, from: Vector3) -> int:
	var me = arena.player
	if how != "run":
		return 0
	me.velocity *= 0.55
	if me.safe < 0.8: # and nobody else gets at you right after
		me.set_deferred("safe", 0.8)
	damage = ceili(damage * 0.4)
	if damage >= me.health:
		damage = me.health - 1
		if me.is_on_floor() and not slope and me.fall.how == "":
			floors_you(me.position - from)
			damage = me.health - 20 # the player catches a breath down there, or the next touch would floor the player again
	return damage

# On your back, but not for long: there's no time for that.
func floors_you(way: Vector3) -> void:
	var fall = arena.player.fall
	fall.knocked(way)
	if fall.how != "":
		fall.pace = maxf(fall.pace, 1.5)

# Over the edge, and the player's hand let go. The tower is in pieces: the tower takes the player in again one floor further down, through what was a wall.
func falls_past(_delta: float) -> void:
	var me = arena.player
	var edge = me.edge
	if edge.how != "falls" or edge.t < 0.45:
		return
	var n: int = arena.wave - 1
	var foot: Vector3 = edge.foot
	edge.ends()
	if n not in plans or n not in sites or not is_instance_valid(sites[n]) or not sites[n].solid:
		bury()
		return
	var best := Vector2i.ZERO
	var least := INF
	for c: Vector2i in plans[n].dist:
		var far: float = ((arena.cell_center(c.x, c.y) - foot) * Vector3(1, 0, 1)).length()
		if maps[n][c] == "." and far < least and c not in plans[n].blocked:
			least = far
			best = c
	if least > 9.0: # there's nothing under you up to the street
		bury()
		return
	me.position = arena.cell_center(best.x, best.y) + Vector3.UP * (Arena.floor_y(n) + 1.2)
	me.velocity = Vector3.DOWN * 9
	fell = me.position.y + 5 # as hard as any jump, and on your back
	arena.play("through_stone", me.position)
	arrive()
	floors_you(me.position - foot)
	if not me.god:
		me.health = maxi(me.health - 12, mini(me.health, 1))

# Dust trickles down ahead of the player, and then the piece that held the dust.
func threaten(delta: float) -> void:
	var me = arena.player
	threats -= delta
	if threats <= 0 and t > 2 and me.is_on_floor() and arena.wave in plans:
		threats = randf_range(0.7, 1.5)
		var ahead: Vector3 = me.velocity * Vector3(1, 0, 1)
		ahead = ahead.normalized() if ahead.length() > 2 else -me.basis.z
		var at: Vector3 = me.position + ahead * randf_range(5.5, 10) + ahead.cross(Vector3.UP) * randf_range(-2.4, 2.4)
		var c: Vector2i = arena.cell_of(at)
		if arena.map.get(c, " ") in ".SPH" and arena.is_roof(at):
			loose.append({at = Vector3(at.x, Arena.floor_y(arena.wave), at.z), t = 0.85})
			arena.play("slab_warn", at + Vector3.UP * 3)
	for l in loose.duplicate():
		var was: float = l.t
		l.t -= delta
		if l.t > 0.2:
			var grit = arena.burst(l.at + Vector3(randfn(0, 0.5), 3.9, randfn(0, 0.5)), Color("b3a792"), 4, 0.09)
			grit.direction = Vector3.DOWN
			grit.spread = 14
			grit.slowest = 1
			grit.fastest = 4
			grit.gravity = -9
			grit.life = 0.8
		elif was > 0.2: # the piece lets go, and is down in 0.7 s
			var stone := Color(Floors.theme(arena.tower_seed, arena.wave).stone)
			ruins.shard(Transform3D(Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, randf_range(-0.12, 0.12)), l.at + Vector3.UP * 0.22), Vector3(1.9, 0.45, 1.7), stone, 4.3)
			for k in 3:
				ruins.shard(Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * 3), l.at + Vector3(randfn(0, 0.9), 0.15, randfn(0, 0.9))), Vector3(randf_range(0.3, 0.6), 0.3, randf_range(0.3, 0.6)), stone * 0.8, 4.6, ruins.clock + 0.05 * k)
			open_ceiling(arena.cell_of(l.at))
		if l.t <= -0.45:
			loose.erase(l)
			arena.play("slab_slam", l.at, randf_range(0.81, 1.04))
			ruins.ring(l.at, 30, 4.0)
			ruins.cloud(l.at + Vector3.DOWN * 0.3, Vector3.ZERO, 1.7)
			var far: float = (me.position - l.at).length()
			me.shake = maxf(me.shake, clampf(1.1 - far / 14, 0, 0.9))
			if far < 1.35:
				me.hurt(14, l.at + Vector3.UP * 2)
				me.velocity *= 0.2
			for e: Enemy in arena.near(l.at, 1.4):
				crush(e)

# Your dead get up as you come near, and everybody who's about to be buried runs.
func herd() -> void:
	if Engine.get_physics_frames() % 9 == 0 and front > 0: # and whatever lies about slides down the floor
		for g: RigidBody3D in get_tree().get_nodes_in_group("gibs"):
			g.apply_central_impulse(way_down * g.mass * 0.16 * front / top * LEANS)
	if Engine.get_physics_frames() % 12:
		return
	var site = Arena.Mason.site_of(arena.level)
	if not site or not site.come_back:
		return
	var up: int = arena.level.get_meta("woken", 0)
	for e: Variant in site.dead:
		if up < WAKE and is_instance_valid(e) and e.is_in_group("bodies") and e.can_rise() and e.position.distance_to(arena.player.position) < 13:
			site.dead.erase(e)
			arena.play("groan", e.position + Vector3.UP * 0.4, e.throat * 0.86)
			e.rise_again()
			arena.level.set_meta("woken", up + 1)
			return

# Where an enemy goes who has seen the collapse coming, or null for an enemy who still wants the player (errand in enemy.gd).
func errand(e: Enemy) -> Variant:
	var n := roundi((e.position.y - 0.4) / Arena.FLOOR_H) + 1
	if n not in plans or how != "run":
		return null
	var c: Vector2i = arena.cell_of(e.position)
	var p: Dictionary = plans[n]
	e.ground = minf(e.ground, Arena.floor_y(n)) # down there is where the enemy means to go
	if e not in fleeing and (n != arena.wave or goes_at(n, c) > front - (top - n) + 0.12):
		return null
	if c not in p.dist:
		return Vector3.ZERO if e not in fleeing else null
	var best := c
	for way in Floors.WAYS:
		if p.dist.get(c + way, 999) < p.dist[best]:
			best = c + way
	var to: Vector3 = arena.cell_center(best.x, best.y)
	if best == c:
		var w: Dictionary = p.ways[p.whose[c]]
		to = Vector3((w.cells.position.x + w.cells.size.x / 2.0) * Arena.CELL, 0, (w.cells.position.y + w.cells.size.y / 2.0) * Arena.CELL)
	var way := (to - e.position) * Vector3(1, 0, 1)
	return way.normalized() * (1.0 if e in fleeing else 1.6)

# --- The end of the collapse ---

# Whether everybody has either got out or been buried, and you've seen what became of you.
func settled() -> bool:
	return arena.over_time > (6.0 if how == "out" else 2.5) and still_in_there() < 0 and (not arena.hud.grave or arena.hud.grave.is_written())

# A friend who's still running, or -1. Only friends who were there when the bell was rung, and a friend who has left doesn't count.
func still_in_there() -> int:
	if arena.coop:
		for id: int in crew:
			if id not in fates and id in arena.coop.net.others() and not arena.coop.net.silent(id):
				return id
	return -1

func all_fates() -> Dictionary:
	var all := fates.duplicate()
	if how in ["out", "buried"]:
		all[arena.coop.net.me] = how == "out"
	return all

# The player's line was gone for a while: what became of the friends, and the friends may not have heard about the player.
func catch_up(all: Variant) -> void:
	if all is Dictionary:
		for id: Variant in all:
			if id is int and all[id] is bool and id != arena.coop.net.me:
				fates[id] = all[id]
	if how in ["out", "buried"]:
		arena.coop.net.tell("fate", [how == "out"])

# For the display's arrow.
func next_place() -> Array:
	var n: int = arena.wave
	if how != "run" or n not in plans:
		return []
	var p: Dictionary = plans[n]
	var c: Vector2i = arena.cell_of(arena.player.position)
	if c not in p.whose or n == top and t < 0.6:
		return []
	var w: Dictionary = p.ways[p.whose[c]]
	if w.kind == "out":
		return [w.at + Vector3.UP * 1.4, "OUT", 2.0]
	return [Vector3((w.cells.position.x + w.cells.size.x / 2.0) * Arena.CELL, Arena.floor_y(n) + 0.7, (w.cells.position.y + w.cells.size.y / 2.0) * Arena.CELL), {stairs = "STAIRS", slab = "SLIDE", drop = "JUMP"}[w.kind], 3.0]

func bury() -> void:
	how = "buried"
	veil.color = Color(0.02, 0.018, 0.015, 1)
	arena.play("tomb_weight")
	arena.Sfx.stunned(get_tree(), 0.24, 1.1)
	if arena.coop:
		arena.coop.net.tell("fate", [false])
	var me = arena.player
	if me.leech:
		me.leech.slip()
	arena.game_over()
	gone()
	create_tween().tween_property(veil, "color:a", 0.0, 2.2).set_delay(1.4)

func quiet() -> void:
	if is_instance_valid(roar):
		arena.hush(roar)
	roar = null

# There's no tower any more.
func gone() -> void:
	quiet()
	havoc.clear()
	arena.player.fall.how = ""
	arena.city.shaft.hide()
	for n: int in sites:
		if is_instance_valid(sites[n]):
			sites[n].root.hide()
	if is_instance_valid(over):
		over.hide()
	arena.level.hide()
	ruins.hide()
	for group: String in ["enemies", "bodies", "gibs", "drops"]:
		for e in get_tree().get_nodes_in_group(group):
			e.hide()

func _process(delta: float) -> void:
	lamp_look.set_shader_parameter("clock", ruins.clock)
	havoc.show_step(delta)
	var n: int = arena.wave
	if how != "run":
		if wayout:
			wayout.show_step(delta)
		return
	arena.gloom = minf(arena.gloom, 0.3)
	if arena.city.is_below():
		return
	# The nearer the collapse is, the less the player sees, the more shakes.
	var mine: float = top - n + 0.9 * (goes_at(n, arena.cell_of(arena.player.position)) if n in plans else 0.0)
	var near := clampf(1.15 - (mine - front) / 1.1, 0, 1) if t > HEAD_START * 0.6 else 0.15
	var deep := smoothstep(0, 0.35, drowned)
	var env: Environment = arena.air
	env.volumetric_fog_density = lerpf(env.volumetric_fog_density + 0.012 + 0.03 * near * near, 0.5, deep)
	env.volumetric_fog_emission = env.volumetric_fog_emission.lerp(Color("4a4238"), 0.35 + 0.35 * near).lerp(Color("2a241e"), deep)
	env.ambient_light_energy += 0.42
	env.ambient_light_color = env.ambient_light_color.lerp(Color("d8b894"), 0.6)
	arena.player.shake = maxf(arena.player.shake, 0.12 + 0.42 * near * near + deep * 0.8)
	var lean := LEANS * clampf(front / maxf(top, 1), 0, 1) if t > HEAD_START else 0.0
	arena.lean.to(way_down, lean)
	if not is_instance_valid(roar) or not roar.is_inside_tree():
		roar = arena.sounds.play_on("tower_grind", null, 0.71, -14)
	if roar is AudioStreamPlayer:
		roar.pitch_scale = lerpf(0.68, 1.26, near) - deep * 0.66
		roar.volume_db = lerpf(-12, 3, near) - deep * 8

func _exit_tree() -> void:
	if is_instance_valid(roar):
		arena.hush(roar)
	for site: Variant in sites.values():
		if is_instance_valid(site) and is_instance_valid(arena.mason) and arena.mason.is_inside_tree():
			arena.mason.clear_away(site.root)
	if is_instance_valid(over) and is_instance_valid(arena.mason) and arena.mason.is_inside_tree():
		arena.mason.clear_away(over)
	for all: Array in posted.values():
		for e: Variant in all:
			if is_instance_valid(e):
				e.queue_free()
