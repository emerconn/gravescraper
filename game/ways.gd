extends RefCounted
# Ways: over the edge and off the roof for whatever is thrown, through the air for whatever flies, on foot in so many metres, out of the way of a KABOOM, and
# which grave or parapet an enemy comes by. The way on foot from one place to another is arena.path.

const Arena := preload("res://game/arena.gd")
const Player := preload("res://game/player.gd")
const Floors := preload("res://game/floors.gd")
const City := preload("res://game/city.gd")

var arena: Arena

func _init(from: Arena) -> void:
	arena = from

# For every body that walks, once in each step. Now and then the engine stops a body dead where the floor meets the end of a railing, and puts the body back: the next step begins at the very same
# place, and the same thing happens again, for ever. One walker of 600 stood still for good there, and the player in one pass of 1500. After such a dead stop the next step may slide along the wall. Not along
# anything that slants, or the body would climb.
static func unsticks(body: CharacterBody3D) -> void:
	body.floor_block_on_wall = body.velocity.x != 0 or body.velocity.z != 0 or not body.is_on_wall() or absf(body.get_wall_normal().y) > 0.1

# Which way to fall for a body or item lying over the edge of the floor. Zero if the body or item lies on the floor.
func off_edge(p: Vector3) -> Vector3:
	var at := arena.cell_of(p)
	if arena.map[at] != " " or arena.rig and arena.rig.holds(p):
		return Vector3.ZERO
	var out := Vector3.ZERO # away from the floor beside the body
	for way: Vector2i in Floors.WAYS:
		if arena.map.get(at + way, " ") != " ":
			out -= Vector3(way.x, 0, way.y)
	return out if out else (arena.cell_center(at.x, at.y) - p) * Vector3(1, 0, 1)

# The upper part of a parapet: a player who aims there means over the parapet.
func is_low_edge(p: Vector3) -> bool:
	return not arena.is_roof(p) and p.y > Arena.floor_y(arena.wave) + Arena.PARAPET_H / 2 and p.y < Arena.floor_y(arena.wave) + Arena.PARAPET_H + 0.1

# The points a body or item thrown along this line flies through to get off the roof: over the edge, down past the edge, and on.
func way_out(from: Vector3, dir: Vector3) -> Array:
	var ground := minf(Arena.floor_y(arena.wave), from.y - Player.EYES) # you can stand on a walkway below the floor
	var edge := from
	for i in 160:
		var p := from + dir * i * 0.5
		if p.y < ground:
			break
		if arena.is_roof(p):
			edge = p
	edge.y = maxf(edge.y, Arena.floor_y(arena.wave) + Arena.PARAPET_H + 0.9)
	var goals := [edge]
	var down := (from.y - ground + 1) / maxf(-dir.y, 0.001)
	if down < 60:
		goals.append(from + dir * down)
	goals.append(goals[-1] + dir * 20)
	return goals

# Whether a body fits through between the points. The body may touch whatever is at the last point.
func fits(points: Array) -> bool:
	var ball := PhysicsShapeQueryParameters3D.new()
	ball.shape = SphereShape3D.new()
	ball.shape.radius = 0.4
	ball.collision_mask = Arena.WORLD
	for i in points.size() - 1:
		var way: Vector3 = points[i + 1] - points[i]
		ball.transform.origin = points[i]
		ball.motion = way
		var gap := (1 - arena.get_world_3d().direct_space_state.cast_motion(ball)[0]) * way.length()
		if gap > (0.8 if i == points.size() - 2 else 0.05) or arena.ray(points[i], points[i + 1], Arena.WORLD): # the ball doesn't feel what the ball starts in
			return false
	return true

# How a floating item gets to the goal points: straight, or by way of the player's line of sight, because what's between the item and the goals
# isn't between the player and the goals, or over the top of everything.
func way_past(at: Vector3, goals: Array, solid: bool, eye: Vector3) -> Array:
	at.y = maxf(at.y, Arena.floor_y(arena.wave) + 0.45)
	var first: Vector3 = goals[0] + Vector3.UP * 0.15
	var by := Geometry3D.get_closest_point_to_segment(at, eye, goals[0])
	if fits([at, first]):
		return goals.duplicate()
	if fits([at, by, first]):
		return [by] + goals
	var over := over_top(at, goals)
	if not solid:
		return over
	return [over[0]] + goals if fits([at, over[0], first]) else goals.duplicate()

# Straight up, and then above everything on the roof.
func over_top(at: Vector3, goals: Array) -> Array:
	var top := Arena.floor_y(arena.wave) + Arena.WALL_H + 0.7
	return ([at] + goals).map(func(p: Vector3) -> Vector3: return Vector3(p.x, maxf(p.y, top), p.z) if arena.is_roof(p) else p)

# Whether something this big gets from here to there through the air without touching anything.
func gets_through(from: Vector3, to: Vector3, room: float, mask := Arena.AIR) -> bool:
	var ball := PhysicsShapeQueryParameters3D.new()
	ball.shape = SphereShape3D.new()
	ball.shape.radius = room
	ball.collision_mask = mask
	ball.transform.origin = from
	ball.motion = to - from
	var space := arena.get_world_3d().direct_space_state
	return space.intersect_shape(ball, 1).is_empty() and space.cast_motion(ball)[0] >= 1 # the ball doesn't feel what the ball starts in

# Everywhere you can walk to from here in so many metres: [how far, where], nearest first.
func within(from: Vector3, most: float) -> Array:
	var start := arena.cell_of(from)
	var far := {start: 0.0}
	var found := [[0.0, from]]
	var queue: Array[Vector2i] = [start]
	while queue:
		var at: Vector2i = queue.pop_front()
		for way in Floors.WAYS + [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var to: Vector2i = at + way
			var d: float = far[at] + way.length() * Arena.CELL
			if d > most or far.get(to, INF) <= d or arena.map.get(to, " ") in "#c " or arena.map.get(at + Vector2i(way.x, 0), " ") in "#c " or arena.map.get(at + Vector2i(0, way.y), " ") in "#c ":
				continue
			far[to] = d
			queue.append(to)
	for at: Vector2i in far:
		if at != start:
			found.append([far[at], arena.cell_center(at.x, at.y) + Vector3.UP * from.y])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return found

# What's between a player standing here and the wave. A wall covers the whole player ("whole"), a crate or the parapet only the legs.
# Cover is the same as standing in the shadow of the blast, so the player can see where the player is safe.
func shelter(at: Vector3, way: Vector3, low_too := true) -> Dictionary:
	var to := (way + Vector3.UP * City.Kaboom.LIGHT) * 14
	for aside: float in [0.0, -0.3, 0.3]: # the edge of a wall will do
		var from := at + Vector3.UP * 1.3 + way.cross(Vector3.UP) * aside
		var hit := arena.ray(from, from + to, Arena.WORLD)
		if hit:
			return {whole = true, position = hit.position}
	var low := arena.ray(at + Vector3.UP * 0.5, at + Vector3.UP * 0.5 + to, Arena.WORLD) if low_too else {}
	return {whole = false, position = low.position} if low else {}

func pick_grave(near_to := arena.player.position) -> Vector3:
	var far := arena.spawns.filter(func(s: Vector3) -> bool: return s.distance_to(arena.player.position) > 8 and s.distance_to(near_to) > 8)
	if not far:
		far = arena.spawns.duplicate()
	far.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(near_to) < b.distance_to(near_to))
	return far.slice(0, 6).pick_random() + Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.2, 0.2))

# The given graves, first the grave with the shortest way on foot. Through walls the nearest grave may be the furthest.
func by_way(graves: Array, to: Vector3) -> Array:
	var far := {}
	for g: Vector3 in graves:
		var way := arena.path(g, to)
		far[g] = way.size() if way else 9999
	graves.sort_custom(func(a: Vector3, b: Vector3) -> bool: return far[a] < far[b])
	return graves

# Where an enemy that has lost the player comes out: not far for the enemy to walk.
func way_back() -> Vector3:
	var all: Array = arena.spawns.filter(func(s: Vector3) -> bool: return s.distance_to(arena.player.position) > 8)
	if not all:
		return pick_grave()
	return by_way(all, arena.player.position).slice(0, 3).pick_random() + Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.2, 0.2))

# Whether something stands in that cell that isn't on the map: a stand, a coffin, a boiler. Nobody climbs over the edge into such a thing.
func is_taken(at: Vector2i) -> bool:
	return at in arena.dear or arena.grid.is_in_boundsv(at) and arena.grid.is_point_solid(at)

# A place at the edge of the roof where an enemy can climb over: [where the enemy comes down, which way is out], or null.
# side: the side a player leans out over, who'll get to see the enemy there.
func way_over(near_to: Vector3, side := Vector3.ZERO) -> Variant:
	var found := []
	for w: Dictionary in arena.rift.ways_up() if arena.rift else []:
		var far := Vector2(w.at.x - near_to.x, w.at.z - near_to.z).length()
		if far > 6 and far < 22 and not side:
			found.append([w.at, w.out])
	for at: Vector2i in arena.map:
		if arena.map[at] != "." or Floors.kept_clear(at, arena.wave) or is_taken(at):
			continue
		var here := arena.cell_center(at.x, at.y) + Vector3.UP * Arena.floor_y(arena.wave)
		var far := Vector2(here.x - near_to.x, here.z - near_to.z).length()
		if far < (6 if not side else 2) or far > (22 if not side else 9):
			continue
		for way in Floors.WAYS:
			if side and side.dot(Vector3(way.x, 0, way.y)) < 0.9:
				continue
			if arena.map.get(at + way, " ") == " " and not (arena.rift and arena.rift.strip.has_point(at + way)) and not (arena.rig and Vector3i(at.x + way.x, -1, at.y + way.y) in arena.rig.rig.decks):
				found.append([here + Vector3(way.x, 0, way.y) * 0.35, Vector3(way.x, 0, way.y)])
	return found.pick_random() if found else null

# An enemy is going to climb over that edge. Where no parapet stands (the crack, a tunnel of the worm, or a piece that a boss has torn out) the hands hold on to the floor, and the
# enemy hangs nearer: hands on a parapet that isn't there held on to the air (the user).
func gets_over(e: Arena.Enemy, at: Vector3, out: Vector3) -> void:
	e.position = at + Vector3.DOWN * Arena.Enemy.DEPTH
	e.ground = at.y
	e.lands_at = at
	e.vaults = out
	if arena.rift and arena.rift.is_lip(at, out):
		e.hugs = 1.03 # on the steel mesh
	elif arena.shell or at.y < Arena.floor_y(arena.wave) - 1:
		if not Arena.Worm.Tunnel.is_rim(arena, at, out):
			return
	elif arena.ray(at + out * 0.95 + Vector3.UP * 2.6, at + out * 0.95 + Vector3.DOWN * 0.3, Arena.WORLD):
		return
	e.lip = 0.05
	e.juts = 1.0

# Whether the outside of the tower goes on below that edge, so an enemy can climb up from far below.
func goes_down(at: Vector3, out: Vector3) -> bool:
	return arena.debt.has_wall(arena.wave) and not arena.shell and at.y > Arena.floor_y(arena.wave) - 1 and not Arena.Worm.Tunnel.is_rim(arena, at, out)
