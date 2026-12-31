extends RefCounted
# An enemy comes through a hole in a wall (issue 39): on both hands, head first. At the other end the enemy claws at a player who stands there,
# then tumbles out and gets up like any enemy that lies on the floor.
# Inside the wall the enemy follows a line and nothing can hold the enemy up, so no floor ever waits for an enemy in a wall.

const Arena := preload("res://game/arena.gd")
const WHO := Arena.Enemy.COMMON
const NEAR := 7.0 # metres to a hole that an enemy thinks of
const SAVES := 3 # cells of walking that the way through has to save
const PATIENCE := 6.0 # seconds to get to the hole
const LONGEST := 14.0 # and in the hole
const FAST := 2.1 # m/s on both hands, and runners faster
const STARTS := -1.55 # metres from the middle of the wall, along the way through
const LOOKS := 0.65 # here the head and both arms are out
const ENDS := 1.2
const CLAWS := 3 # blows before the enemy comes out all the same
const REACH := 1.5

var arena: Node3D
var me: CharacterBody3D
var cell: Vector2i
var middle: Vector3 # of the hole, on the floor of the hole
var way: Vector3
var low: float # how far the hole is above the floor
var far := STARTS
var inside := false
var time := 0.0
var blows := 0

# The best way through a wall near this enemy, or null.
static func find(e: CharacterBody3D, target: Vector3) -> RefCounted:
	var a: Node3D = e.arena
	if e.kind not in WHO or e.crawling or e.health <= 0 or e.called != Vector3.INF or e.kept > 0 or a.rig or a.crane or a.lean.far > 0 or a.collapse or a.over or not a.is_ours(e):
		return null
	for at: Vector2i in a.holes.tunnels:
		var hole: Array = a.holes.tunnels[at]
		var taken: Variant = a.holes.taken.get(at)
		if e.get_meta("tired_of", Vector2i.MAX) == at or taken and is_instance_valid(taken.me) and taken.me.burrow == taken:
			continue
		var along: Vector2i = [Vector2i.RIGHT, Vector2i.DOWN][hole[0]]
		var center: Vector3 = a.cell_center(at.x, at.y) + Vector3(along.y, 0, along.x) * ((hole[1] + 1) * 0.5 - 1) + Vector3.UP * (a.level.global_position.y + hole[2] * 0.5)
		for side: int in [1, -1]:
			var out := along * side
			if [at + out, at - out].any(func(c: Vector2i) -> bool: return a.map.get(c, " ") not in ".S" or a.grid.is_point_solid(c)):
				continue
			var begins := center - Vector3(out.x, 0, out.y) * -STARTS
			var walk: float = ((begins - e.position) * Vector3(1, 0, 1)).length()
			if walk > NEAR or absf(e.position.y - a.level.global_position.y) > 0.5:
				continue
			var after: int = a.path(a.cell_center(at.x + out.x, at.y + out.y), target).size()
			if not after or e.route.size() - after - 2 - walk / Arena.CELL < SAVES:
				continue
			if a.ray(e.position + Vector3.UP * 0.9, Vector3(begins.x, e.position.y + 0.9, begins.z), Arena.WORLD):
				continue
			var found := new()
			found.arena = a
			found.me = e
			found.cell = at
			found.middle = center
			found.low = hole[2] * 0.5
			found.way = Vector3(out.x, 0, out.y)
			a.holes.taken[at] = found
			return found
	return null

# On the way to the hole: where to go, or null once the enemy has something better to do.
func leads(delta: float) -> Variant:
	time += delta
	var to: Vector3 = (middle + way * STARTS - me.position) * Vector3(1, 0, 1)
	if time > PATIENCE or cell not in arena.holes.tunnels or me.sees and me.position.distance_to(arena.player.position) < 2.6:
		me.set_meta("tired_of", cell)
		ends()
		return null
	if to.length() > 0.3:
		return to.normalized()
	inside = true
	time = 0.0
	arena.play("hole_knuckles", me.position, me.throat)
	me.stoops(true)
	return Vector3.ZERO

# In the hole. True as long as the hole has the enemy.
func step(delta: float) -> bool:
	if not inside:
		return false
	var at := middle + way * far
	if (me.position - at).length() > low + 1.2: # something has taken the enemy out of the wall
		ends()
		return false
	time += delta
	var player: Node3D = arena.player
	var gap: Vector3 = player.position - middle - way
	var there: bool = not arena.over and me.fights() and absf(player.position.y + low - middle.y) < 1.2 and Vector2(gap.x, gap.z).length() < REACH and gap.dot(way) > -0.4
	var waits: bool = there and far >= LOOKS and blows < CLAWS and time < LONGEST
	var moved := 0.0
	if not waits:
		moved = FAST * (1.35 if me.kind == "runner" else 1.0) * delta * (0.35 + 0.65 * absf(sin(me.stride))) * smoothstep(0.0, 0.35, time) # down on both hands first
		far += moved
	at = middle + way * far
	at.y = middle.y - low * (1 - smoothstep(STARTS + 0.1, -0.9, far))
	me.velocity = Vector3.ZERO
	me.position = at
	me.rotation.y = lerp_angle(me.rotation.y, atan2(-way.x, -way.z), 0.2)
	me.gaze = 0.0
	me.unseen = 0.0
	me.attack -= delta
	me.shamble(maxf(moved, 0.25 * delta))
	if waits and me.attack <= 0 and me.strike >= me.wind_up + me.STRIKE:
		me.attack = 1.15
		me.strike = 0.0
		me.blow = randi() % 3
		blows += 1
		arena.play("hole_rake", me.position + way * 0.5)
		arena.play(Arena.Sfx.Foley.STRIKE.get(me.kind, "snarl"), me.position + way + Vector3.UP * 0.4, me.throat)
	if me.strike < me.wind_up + me.STRIKE:
		var landing: bool = me.strike < me.wind_up + 0.06
		me.strike += delta
		if landing and me.strike >= me.wind_up + 0.06 and there:
			me.slam(REACH)
	if far >= ENDS or time > LONGEST + 3:
		ends()
		arena.play("hole_spill", me.position)
		me.goes_limp()
		me.shove(way * randf_range(1.8, 2.6) + Vector3.UP * 0.5)
	return true

func ends() -> void:
	if me.burrow == self:
		me.burrow = null
	if arena.holes.taken.get(cell) == self:
		arena.holes.taken.erase(cell)
	if inside:
		me.stoops(false)
	inside = false
