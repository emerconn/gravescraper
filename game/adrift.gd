extends Node3D
# What falls along with the player (freefall.gd): slabs of the broken floor, crates, coffins, burning beams, things to catch, and the zombies further off,
# which are only a picture until freefall.gd makes real enemies of the zombies. Nothing here really falls: all things and the player fall equally fast, so the things
# only drift. Each thing's way is worked out from the clock and the dice, so friends see nearly the same, and whatever pushes a thing comes on top.

const Arena := preload("res://game/arena.gd")
const SPREADS := 3.4 # seconds until the slabs have come apart
const LOOT := ["ammo", "money", "ammo", "coffin", "money", "medicine", "ammo", "money"] # what comes past the player, one after another
const FIRST := 4.0 # seconds until the first thing to catch
const NEXT := 1.9
const PASSES := 7.0 # seconds each is in reach
const PAYS := 250
const FAR := 34 # zombies further off
const GRIP := 0.35 # how much of a push is left after a second

class Thing:
	var what := ""
	var node: AnimatableBody3D
	var half := Vector3.ONE
	var start := Vector3.ZERO
	var home := Vector3.ZERO
	var dice := 0.0
	var off := Vector3.ZERO # what pushes have done
	var speed := Vector3.ZERO
	var turn := Basis() # how the thing lies
	var tips := 0.1 # and how far the wind tips the thing
	var spins := 0.0
	var since := 0.0 # when the thing comes past
	var gone := false

var arena: Node3D
var rng := RandomNumberGenerator.new()
var half := Vector2.ZERO # of the shaft
var things: Array[Thing] = []
var loot: Array[Thing] = []
var crowd: Array[Dictionary] = [] # the zombies further off: {pose, i, at, speed, turn, way, wild}
var poses: Array[MultiMeshInstance3D] = []
var look: Material # what the broken floor is made of
var begins := Vector3.ZERO # where the player was when the floor broke, seen from the middle
var t := 0.0

func _init(of: Node3D, at: Vector3, dice: int, walls: Vector2) -> void:
	arena = of
	position = at
	rng.seed = dice
	half = walls

# --- What there is ---

# floor_at: whether there was floor over a place. The slabs lie where the floor was, and then come apart.
func breaks(ground: Material, stone: Material, map: Dictionary, under: Vector3) -> void:
	look = ground
	begins = under
	var floor_at := func(at: Vector3) -> bool: return map.get(arena.cell_of(at), " ") != " "
	var size := 3.7
	for x in range(-3, 4):
		for z in range(-2, 3):
			var at := Vector3(x * size, -0.25, z * size)
			if absf(at.x) > half.x - size * 0.4 or absf(at.z) > half.y - size * 0.4 or not floor_at.call(position + at):
				continue
			var s := slab(Vector3(size * rng.randf_range(0.86, 1.0), 0.5, size * rng.randf_range(0.86, 1.0)))
			s.start = at
			var near := Vector2(at.x - under.x, at.z - under.z).length()
			s.home = Vector3(at.x * rng.randf_range(0.75, 1.05), [rng.randf_range(-8.0, -2.4), rng.randf_range(-8.0, -2.4), rng.randf_range(9.0, 17.0), rng.randf_range(-25.0, -14.0)][rng.randi() % 4], at.z * rng.randf_range(0.75, 1.05)) # never right over the player's head: a slab there is all the player sees. Half of the slabs in reach, or the roof doesn't show between the slabs
			if near < 2.7: # the player stays on this one at first
				s.home = Vector3(at.x, -1.0, at.z)
	var walls := []
	var crates := []
	for c: Vector2i in map: # walls and crates where the player saw the walls and crates a moment ago
		var at: Vector3 = arena.cell_center(c.x, c.y) - position * Vector3(1, 0, 1)
		if map[c] in "#c" and absf(at.x) < half.x - 1.5 and absf(at.z) < half.y - 1.5:
			(walls if map[c] == "#" else crates).append(at)
	for all: Array in [walls, crates]:
		all.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(under) < b.distance_to(under))
	for at: Vector3 in walls.filter(func(w: Vector3) -> bool: return w.distance_to(under) > 3.2).slice(0, 7):
		var s := make("wall", Vector3(0.98, 1.9, 0.98), 0.9)
		Arena.batch(s.node, [[Transform3D(), Vector3(1.96, 3.8, 1.96), stone], [Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.2, 1.9, 0.1)), Vector3(1.3, 0.5, 1.2), stone], [Transform3D(Basis(Vector3.UP, 0.9), Vector3(-0.2, -1.9, 0)), Vector3(1.2, 0.6, 1.4), stone]])
		s.start = at + Vector3.UP * 1.95
		s.home = Vector3(at.x * 1.15, rng.randf_range(-11, 6), at.z * 1.15) + (at - under).normalized() * 2.5
		s.spins = rng.randf_range(-0.4, 0.4)
	for k in 6:
		solid("crate", Vector3(0.62, 0.62, 0.62), scattered(0.8), 0.5, crates[k] + Vector3.UP * 0.62 if k < crates.size() else Vector3.INF)
	for k in 4:
		solid("lid", Vector3(0.42, 0.36, 1.05), scattered(0.8), 0.45)
	for k in 4:
		solid("beam", Vector3(0.16, 0.16, 2.3), scattered(0.9), 0.9)
	for k in LOOT.size():
		var one := Thing.new()
		one.what = LOOT[k]
		one.since = FIRST + k * NEXT + rng.randf_range(-0.4, 0.4)
		one.dice = rng.randf() * TAU
		loot.append(one)

func scattered(much: float) -> Vector3:
	var at := Vector3(rng.randf_range(-much, much) * half.x, rng.randf_range(-7, 4), rng.randf_range(-much, much) * half.y)
	return at if Vector2(at.x, at.z).length() > 3 or at.y < -3 else at + Vector3(4, 0, 3)

func slab(size: Vector3) -> Thing:
	var s := make("slab", size / 2, 0.13)
	var all := []
	var raw := Arena.matte(Color("57524a"))
	var steel := Arena.matte(Color("5a3826"))
	all.append([Transform3D(), size, raw])
	for k in 5: # broken edges
		var side := rng.randf() * TAU
		var at := Vector3(cos(side) * size.x, 0, sin(side) * size.z) * 0.5
		all.append([Transform3D(Basis(Vector3.UP, side + rng.randf_range(-0.5, 0.5)), at + Vector3(0, rng.randf_range(-0.1, 0.04), 0)), Vector3(rng.randf_range(0.5, 1.0), rng.randf_range(0.3, 0.46), rng.randf_range(0.5, 1.3)), raw])
	for k in 4:
		var side := rng.randf() * TAU
		all.append([Transform3D(Basis(Vector3.UP, -side) * Basis(Vector3.BACK, rng.randf_range(-0.6, 0.6)), Vector3(cos(side) * size.x, -0.05, sin(side) * size.z) * 0.56), Vector3(rng.randf_range(0.7, 1.5), 0.045, 0.045), steel])
	for x in 2: # the floor's own paving on top
		for z in 2:
			all.append([Transform3D(Basis(), Vector3((x - 0.5) * size.x, size.y + 0.02, (z - 0.5) * size.z) * 0.5), Vector3(size.x / 2 - 0.05, 0.04, size.z / 2 - 0.05), look])
	Arena.batch(s.node, all)
	return s

func solid(what: String, size: Vector3, at: Vector3, tips: float, from := Vector3.INF) -> void:
	var s := make(what, size, tips)
	s.start = from if from.is_finite() else at * 0.7 + Vector3.UP * 1.2
	s.home = at if not from.is_finite() or Vector2(from.x - begins.x, from.z - begins.z).length() > 2.7 else from + Vector3.DOWN # a crate under the player stays there, too
	s.spins = rng.randf_range(-0.7, 0.7)
	var all := []
	var wood := Arena.matte(Color("6a4526"))
	var dark := Arena.matte(Color("3a2414"))
	match what:
		"crate":
			all.append([Transform3D(), size * 2, wood])
			for k: float in [-1.0, 1.0]:
				for n: float in [-1.0, 1.0]:
					all.append([Transform3D(Basis(), Vector3(k, 0, n) * size), Vector3(0.12, size.y * 2 + 0.05, 0.12), dark])
					all.append([Transform3D(Basis(), Vector3(0, k, n) * size), Vector3(size.x * 2 + 0.05, 0.12, 0.12), dark])
		"lid": # a coffin
			coffin(all, size, wood, dark, null)
		"beam":
			all.append([Transform3D(), size * 2, Arena.matte(Color("1a100a"))])
			for k in 7:
				all.append([Transform3D(Basis(Vector3.UP, k), Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(0.05, 0.3), lerpf(-2, 2, k / 6.0))), Vector3(0.24, rng.randf_range(0.3, 0.9), 0.24), Arena.glow(Color("ff6414"), 3.0)])
	Arena.batch(s.node, all)

# Wide at the shoulders and narrow at the feet.
func coffin(all: Array, size: Vector3, wood: Material, dark: Material, seam: Material) -> void:
	all.append([Transform3D(Basis(), Vector3(0, 0, -size.z * 0.35)), Vector3(size.x * 2, size.y * 2, size.z * 0.9), wood])
	all.append([Transform3D(Basis(), Vector3(0, 0, size.z * 0.4)), Vector3(size.x * 1.5, size.y * 1.96, size.z * 1.2), wood])
	all.append([Transform3D(Basis(), Vector3(0, size.y, 0)), Vector3(size.x * 1.7, 0.08, size.z * 1.98), dark])
	all.append([Transform3D(Basis(), Vector3(0, size.y + 0.05, -size.z * 0.3)), Vector3(size.x * 0.9, 0.05, 0.1), seam if seam else dark])
	all.append([Transform3D(Basis(), Vector3(0, size.y + 0.05, -size.z * 0.15)), Vector3(0.1, 0.05, size.z * 0.9), seam if seam else dark])
	if seam:
		all.append([Transform3D(Basis(), Vector3(0, size.y * 0.8, 0)), Vector3(size.x * 1.9, 0.05, size.z * 1.9), seam])

func make(what: String, size: Vector3, tips: float) -> Thing:
	var s := Thing.new()
	s.what = what
	s.half = size
	s.tips = tips
	s.dice = rng.randf() * TAU
	s.node = AnimatableBody3D.new()
	s.node.sync_to_physics = false
	s.node.collision_layer = Arena.WORLD
	s.node.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size * 2
	s.node.add_child(shape)
	add_child(s.node)
	things.append(s)
	return s

# --- How all of that drifts ---

func at_of(s: Thing) -> Vector3:
	var sways := smoothstep(1.0, 4.0, t)
	return s.start.lerp(s.home, smoothstep(0.0, SPREADS, t)) + Vector3(sin(t * 0.43 + s.dice) * 1.1, sin(t * 0.61 + s.dice * 2) * 0.7, cos(t * 0.37 + s.dice * 3) * 1.1) * sways + s.off

# eyes: the player's. Nothing big stays right before the player, or the player sees nothing else.
func step(delta: float, eyes: Vector3) -> void:
	t += delta
	for s in things:
		if s.gone:
			continue
		s.off += s.speed * delta
		s.speed *= pow(GRIP, delta)
		var at := at_of(s)
		var off := at + position - eyes
		if s.what in ["wall", "slab", "beam"] and off.y > -1.2 - s.half.y and off.length() < 4.6: # but never what the player stands on
			s.speed += (off * Vector3(1, 0.3, 1)).normalized() * 11 * delta
		for i: int in [0, 2]: # the walls throw the thing back
			var room: float = (half.x if i == 0 else half.y) - minf(maxf(s.half.x, s.half.z), 1.6)
			if absf(at[i]) > room:
				s.off[i] -= (absf(at[i]) - room) * signf(at[i])
				s.speed[i] *= -0.4
				at[i] = room * signf(at[i])
		var wild := s.tips * smoothstep(0.0, 1.5, t)
		s.node.transform = Transform3D(Basis(Vector3.UP, s.dice * float(s.spins != 0) + s.spins * t) * Basis.from_euler(Vector3(sin(t * 0.8 + s.dice), 0, cos(t * 0.67 + s.dice * 2)) * wild), at)
	for s in loot:
		drift_by(s, eyes)

# Comes up from below some steps away from the player, stays level with the player for a while, and is torn away upwards.
func drift_by(s: Thing, eyes: Vector3) -> void:
	var age := t - s.since
	if s.gone or age < 0:
		return
	if age > PASSES:
		lose(s)
		return
	if not s.node:
		dress(s)
		var room := Vector3(half.x - 2, 4, half.y - 2)
		s.home = (eyes - position + Vector3(cos(s.dice) * 3.6, -0.7, sin(s.dice) * 3.6)).clamp(-room, room)
	var u := age / PASSES * 2 - 1
	s.node.transform = Transform3D(Basis.from_euler(Vector3(age * 0.9 + s.dice, age * 1.3, 0)), s.home + Vector3(sin(age * 0.8 + s.dice) * 1.2, 12.0 * u * u * u + sin(age * 1.7) * 0.4, cos(age * 0.7 + s.dice) * 1.2)).scaled_local(Vector3.ONE * 1.4)

func lose(s: Thing) -> void:
	s.gone = true
	if s.node:
		s.node.queue_free()
		s.node = null

func dress(s: Thing) -> void:
	s.node = AnimatableBody3D.new() # only to be drawn: nothing meets the thing, the player catches the thing in passing
	s.node.sync_to_physics = false
	s.node.collision_layer = 0
	s.node.collision_mask = 0
	var all := []
	var dark := Arena.matte(Color("1d1a16"))
	match s.what:
		"ammo":
			all.append([Transform3D(), Vector3(0.62, 0.36, 0.36), Arena.matte(Color("4a5a32"))])
			all.append([Transform3D(), Vector3(0.64, 0.1, 0.38), Arena.glow(Color("ffc040"), 2.4)])
			for k in 4:
				all.append([Transform3D(Basis(), Vector3(k * 0.12 - 0.18, 0.22, 0)), Vector3(0.06, 0.14, 0.06), Arena.glow(Color("d8a040"), 0.8)])
		"money":
			for k in 5:
				all.append([Transform3D(Basis(Vector3.UP, k * 0.5), Vector3(sin(k * 2.1) * 0.12, k * 0.09 - 0.2, cos(k * 1.7) * 0.1)), Vector3(0.44, 0.08, 0.22), Arena.glow(Color("6ad070"), 0.9)])
				all.append([Transform3D(Basis(Vector3.UP, k * 0.5), Vector3(sin(k * 2.1) * 0.12, k * 0.09 - 0.2, cos(k * 1.7) * 0.1)), Vector3(0.1, 0.09, 0.23), dark])
		"medicine":
			all.append([Transform3D(), Vector3(0.5, 0.34, 0.24), Arena.glow(Color("e8e4da"), 0.5)])
			for size: Vector3 in [Vector3(0.24, 0.08, 0.26), Vector3(0.08, 0.24, 0.26)]:
				all.append([Transform3D(), size, Arena.glow(Color("ff2018"), 2.2)])
		"coffin": # with an upgrade in the coffin
			coffin(all, Vector3(0.42, 0.34, 1.0), Arena.matte(Color("2c1a30")), Arena.matte(Color("180e1c")), Arena.glow(Color("c060ff"), 3.4))
	Arena.batch(s.node, all)
	add_child(s.node)

# What the player gets hold of there: the thing nearest to the player's hands.
func catches(at: Vector3, reach: float) -> Thing:
	for s in loot:
		if s.node and not s.gone and s.node.position.distance_to(at - position) < reach + (0.6 if s.what == "coffin" else 0.0):
			return s
	return null

# The nearest thing to stand on, seen from the player's boots. below: only what is under the player, so far down.
func nearest(feet: Vector3, reach: float, below := false) -> Thing:
	var best: Thing = null
	var least := reach
	for s in things:
		if s.gone or s.what == "beam":
			continue
		var on := s.node.transform.affine_inverse() * (feet - position)
		var over := on.y - s.half.y
		var aside := Vector2(maxf(absf(on.x) - s.half.x, 0), maxf(absf(on.z) - s.half.z, 0)).length()
		var far := maxf(absf(over), aside) if not below else over if aside < 0.45 and over > -0.4 else INF
		if far < least:
			least = far
			best = s
	return best

func top_of(s: Thing) -> Vector3:
	return position + s.node.transform * Vector3(0, s.half.y, 0)

func push(s: Thing, way: Vector3) -> void:
	s.speed += way / maxf(s.half.x * s.half.z * 0.5, 0.5)

# --- The zombies further off ---

# How a zombie that falls holds arms and legs: [chest, head, thighs, shins, arms, forearms], turned forwards and out to the side.
const FLAILS := [
	[Vector3(-0.25, 0, 0.1), Vector3(0.5, 0.4, 0), [Vector2(1.1, 0.35), Vector2(-0.4, 0.3)], [-1.2, -0.5], [Vector2(2.6, 0.5), Vector2(1.4, 1.0)], [0.6, 0.9]],
	[Vector3(0.3, 0, -0.2), Vector3(0.7, -0.5, 0), [Vector2(-0.5, 0.5), Vector2(0.7, 0.2)], [-0.9, -1.4], [Vector2(1.0, 1.3), Vector2(2.9, 0.3)], [0.3, 0.5]]]

static var made: Array[MultiMesh] = [] # the bodies further off, for the whole run of the app
static var asked := false

# The horde's bodies, each frozen in the middle of a fall. On another thread, floors ahead.
static func prepare() -> void:
	if asked:
		return
	asked = true
	for k in 6:
		Arena.Gore.later(pose.bind(Arena.Horde.KINDS[k % 3], FLAILS[k / 3]), func(all: Array) -> void:
			var mesh := ArrayMesh.new()
			for i in 2:
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all[i])
				mesh.surface_set_material(i, Arena.flesh if i == 0 else Arena.glow(Color("ffe2a0"), 5.0))
			var copies := MultiMesh.new() # already here: making all six when the floor breaks cost a late frame
			copies.transform_format = MultiMesh.TRANSFORM_3D
			copies.mesh = mesh
			copies.instance_count = FAR
			copies.visible_instance_count = 0
			made.append(copies))

static func pose(who: Array, how: Array) -> Array:
	var from: Array = Arena.Horde.bake(who[0], who[1], 2)
	var on := {}
	var hips := Transform3D.IDENTITY
	var chest := hips * Transform3D(Basis.from_euler(how[0]), Vector3(0, 0.1, 0))
	on[6] = hips
	on[0] = chest
	on[1] = chest * Transform3D(Basis.from_euler(how[1]), Vector3(0, 0.5, -0.03))
	for i in 2:
		var side: float = i * 2.0 - 1.0
		var leg: Vector2 = how[2][i]
		var arm: Vector2 = how[4][i]
		on[2 + i * 2] = hips * Transform3D(Basis(Vector3.BACK, side * leg.y) * Basis(Vector3.RIGHT, leg.x), Vector3(side * 0.125, -0.05, 0))
		on[7 + i * 2] = on[2 + i * 2] * Transform3D(Basis(Vector3.RIGHT, float(how[3][i])), Vector3(0, -0.32, 0))
		on[3 + i * 2] = chest * Transform3D(Basis(Vector3.BACK, side * arm.y) * Basis(Vector3.RIGHT, arm.x), Vector3(side * 0.37, 0.42, 0))
		on[8 + i * 2] = on[3 + i * 2] * Transform3D(Basis(Vector3.RIGHT, float(how[5][i])), Vector3(0, -0.31, 0))
	var points: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = from[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = from[Mesh.ARRAY_COLOR]
	var where: PackedVector2Array = from[Mesh.ARRAY_TEX_UV]
	var out := []
	for i in 2: # the body, and then the eyes
		var all := []
		all.resize(Mesh.ARRAY_MAX)
		all[Mesh.ARRAY_VERTEX] = PackedVector3Array()
		all[Mesh.ARRAY_NORMAL] = PackedVector3Array()
		all[Mesh.ARRAY_COLOR] = PackedColorArray()
		all[Mesh.ARRAY_INDEX] = PackedInt32Array()
		out.append(all)
	var first := 0
	while first < points.size(): # four corners at a time, and what belongs to the same part in one go
		var last := first
		while last < points.size() and where[last] == where[first]:
			last += 4
		var turned: Transform3D = on[roundi(where[first].x)]
		var to: Array = out[roundi(where[first].y)]
		var begins: int = to[Mesh.ARRAY_VERTEX].size()
		to[Mesh.ARRAY_VERTEX].append_array(turned * points.slice(first, last))
		to[Mesh.ARRAY_NORMAL].append_array(Transform3D(turned.basis, Vector3.ZERO) * normals.slice(first, last))
		to[Mesh.ARRAY_COLOR].append_array(colors.slice(first, last))
		for q in (last - first) / 4:
			var c := begins + q * 4
			to[Mesh.ARRAY_INDEX].append_array([c, c + 2, c + 1, c, c + 3, c + 2])
		first = last
	return out

# Drawn once while the game loads (warmup.gd): a corner of a body with the same data as the bodies here have.
static func sample() -> Node3D:
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.UP, Vector3.RIGHT])
	all[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	all[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
	all[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	var mesh := ArrayMesh.new()
	for i in 2:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
		mesh.surface_set_material(i, Arena.flesh if i == 0 else Arena.glow(Color("ffe2a0"), 5.0))
	var one := MultiMeshInstance3D.new()
	one.multimesh = MultiMesh.new()
	one.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	one.multimesh.mesh = mesh
	one.multimesh.instance_count = 1
	return one

# many: how many are only a picture.
func fills(many: int) -> void:
	for copies in made:
		var one := MultiMeshInstance3D.new()
		one.multimesh = copies
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		one.layers = Arena.SEEN | 1
		one.custom_aabb = AABB(-Vector3(half.x, 70, half.y), Vector3(half.x * 2, 110, half.y * 2))
		add_child(one)
		poses.append(one)
	for i in many if made else 0:
		var side := rng.randf() * TAU
		var far := rng.randf_range(0.45, 0.93)
		crowd.append({pose = i % made.size(), at = Vector3(cos(side) * half.x * far, rng.randf_range(-22, 12), sin(side) * half.y * far), speed = Vector3.ZERO, spin = Vector3(rng.randf_range(-2, 2), rng.randf_range(-1, 1), rng.randf_range(-1.5, 1.5)), dice = rng.randf() * TAU, size = rng.randf_range(0.94, 1.12)})

func show_crowd(delta: float, eyes: Vector3) -> void:
	var counts := []
	counts.resize(poses.size())
	counts.fill(0)
	for z: Dictionary in crowd:
		z.speed = z.speed.lerp(Vector3(sin(t * 0.5 + z.dice), cos(t * 0.4 + z.dice * 2) * 1.6 - z.at.y * 0.05, cos(t * 0.45 + z.dice * 3)), minf(delta, 1.0))
		var off: Vector3 = z.at - (eyes - position)
		if off.length() < 3.0: # never through the player's head
			z.speed += off.normalized() * 14 * delta
		if off.length() < 1.6:
			z.at += off.normalized() * (1.6 - off.length())
		z.at += z.speed * delta
		var on: MultiMesh = poses[z.pose].multimesh
		on.set_instance_transform(counts[z.pose], Transform3D(Basis.from_euler(z.spin * t * 0.7 + Vector3.ONE * z.dice).scaled(Vector3.ONE * z.size), z.at))
		counts[z.pose] += 1
	for k in poses.size():
		poses[k].multimesh.visible_instance_count = counts[k]

# The zombie further off who is nearest to the player: from now on a real enemy. Seen from the middle.
func takes_one(near: Vector3) -> Vector3:
	var best := -1
	var least := INF
	for i in crowd.size():
		var far: float = crowd[i].at.distance_to(near - position) + absf(crowd[i].at.y - near.y + position.y)
		if far > 7 and far < least:
			least = far
			best = i
	if best < 0:
		return Vector3(half.x * 0.7, -9, 0)
	var at: Vector3 = crowd[best].at
	crowd.remove_at(best)
	return at

# Where the zombies further off are who are in the way of a shot or a blast (freefall.gd). Each of the zombies is gone with that. first: only the zombie nearest to `from`.
func torn(from: Vector3, to: Vector3, reach: float, first := true) -> Array[Vector3]:
	var hit: Array = crowd.filter(func(z: Dictionary) -> bool: return Geometry3D.get_closest_point_to_segment(z.at + position, from, to).distance_to(z.at + position) < reach)
	hit.sort_custom(func(y: Dictionary, z: Dictionary) -> bool: return (y.at + position).distance_squared_to(from) < (z.at + position).distance_squared_to(from))
	var out: Array[Vector3] = []
	for z: Dictionary in hit.slice(0, 1) if first else hit:
		crowd.erase(z)
		out.append(z.at + position)
	return out
