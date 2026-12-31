extends Node3D
# What friends do to each other while friends wait in the lobby (lobby.gd): bones, skulls and clods fly from grave to grave, a spade throws earth onto a friend
# who takes too long, and crows sit on the crosses and want to be hit. All of this is harmless.
#
# Every machine shows every flight. The machine of the player who throws says who was hit, so a throw that looks like a hit is a hit. How much earth lies in a
# grave only the machine of the player in that grave says. Places go over the line as the player who throws sees the places from the player's own grave.

const Arena := preload("res://game/arena.gd")
const Dressing := preload("res://game/dressing.gd")
const Sitter := preload("res://game/sitter.gd")
const Plot := preload("res://game/plot.gd")
const Crow := preload("res://game/crow.gd")
enum {BONE, SKULL, CLOD, CAP}
const DEEP := Plot.DEEP
const G := 11.0
const FAST := 13.0 # metres a second, across the ground
const LOAD := 9 # clods on the spade
const FILLS := 0.026 # how much of a grave one clod fills. A clod out of the hand is bigger
const THROWN := 0.05
const HEAD := 0.3 # metres, how near counts
const CHEST := 0.36
const LIES := 60 # things on the ground, at most
const MARKS := 0.22 # seconds
const MUD := 120 # and blocks of earth on the player's eyes
const HATLESS := 5.0 # seconds until a player has found the cap again
const AWAY := 9.0 # seconds until a crow is back
const PERCHES := [Vector3(0.45, 2.22, 0.0), Vector3(2.6, 1.6, -4.4), Vector3(-1.6, 1.45, -4.2), Vector3(-5.4, 1.7, -2.4)] # where crows sit, the same place for everybody (`common` in lobby.gd), and up from the ground. The first is the sign in the middle, the others are crosses

static var models := {} # kind: [copies, what the copies are made of], for all things of that kind

var lobby: Node3D
var arena: Node3D
var flights: Array[Dictionary] = [] # {node, kind, at, speed, spin, by, t, load}
var lying: Array[Node3D] = []
var crows: Array[Dictionary] = []
var mud: Array[Dictionary] = [] # earth on the player's eyes
var hatless := 0.0
var tally := 0 # crows this player has hit,
var heads := 0 # and heads of friends
var marks := 0.0 # seconds the player still sees that the throw has hit

func _init(of: Node3D) -> void:
	lobby = of
	arena = of.arena

# A bone, a skull or a clod of earth.
static func thing(kind: int) -> Node3D:
	if kind not in models:
		var d := Dressing.new({}, 50 + kind)
		d.stuff = "worn"
		d.edge = 0.01
		match kind:
			BONE:
				d.add(Vector3(0.055, 0.34, 0.055), Vector3.ZERO, d.paint("d8cba4"))
				for k in 4:
					d.add(Vector3(0.075, 0.075, 0.07), Vector3(0.035 * (1 if k & 1 else -1), 0.18 * (1 if k & 2 else -1), 0), d.paint("e2d6b2"))
			SKULL:
				d.skull(Vector3(0, -0.13, 0), Vector3.ZERO)
			CLOD:
				for k in 7:
					d.add(Vector3.ONE * d.some(0.07, 0.13), Vector3(d.some(-0.07, 0.07), d.some(-0.06, 0.06), d.some(-0.07, 0.07)), d.paint(["4a3322", "3a2a1c", "553b26"][k % 3]), Vector3(d.some(0, 2), d.some(0, 2), 0))
		var root := Node3D.new()
		Arena.batch(root, d.boxes)
		models[kind] = root.get_children().map(func(m: MultiMeshInstance3D) -> Array: return [m.multimesh, m.material_override])
		root.free()
	var on := Node3D.new()
	for m: Array in models[kind]:
		on.add_child(Arena.drawn(m[0], m[1]))
	return on

func _ready() -> void:
	lobby.body.holds = randi() % 3
	Crow.make_models()
	var d := Dressing.new({}, 57)
	d.stuff = "worn"
	for i in PERCHES.size():
		var on := bird()
		var at: Vector3 = lobby.common(PERCHES[i])
		on.position = at
		add_child(on)
		crows.append({node = on, home = at, gone = -1.0, speed = Vector3.ZERO, dead = false, phase = randf() * 9})
		if i: # on a cross
			var foot := Vector3(at.x, DEEP, at.z)
			d.add(Vector3(0.2, PERCHES[i].y + 0.1, 0.18), foot + Vector3.UP * PERCHES[i].y / 2, d.paint("4f5652"))
			d.add(Vector3(0.8, 0.2, 0.18), foot + Vector3.UP * PERCHES[i].y * 0.72, d.paint("5a615c"))
	Arena.batch(self, d.boxes)

# What the right hand of a player can hold ready.
static func arm(body: Sitter) -> void:
	body.held.assign(range(3).map(thing))
	for h: Node3D in body.held:
		body.add_child(h)
		h.hide()

# A crow that sits: the parts as in crow.gd, with folded wings.
static func bird() -> Node3D:
	var on := Node3D.new()
	var put := func(part: String, at: Transform3D) -> void:
		var m := MeshInstance3D.new()
		m.name = part
		m.mesh = Crow.models[part].mesh
		m.transform = at
		if not m.mesh.surface_get_material(0):
			m.material_override = Arena.coat
		on.add_child(m)
	var here := Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0.24, 0))
	put.call("body", here)
	put.call("legs", here * Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, -0.09, 0.02)))
	put.call("head1", Transform3D(Basis(), here * Crow.NECK))
	put.call("eyes", Transform3D(Basis(), here * Crow.NECK))
	for n in 2:
		var side := n * 2.0 - 1
		var arm := here * Transform3D(Basis(Vector3.BACK, 0.1 * side) * Basis(Vector3.UP, -0.93 * side), Crow.WING * Vector3(side, 1, 1))
		put.call("arm%d" % n, arm)
		put.call("tip%d" % n, arm * Transform3D(Basis(Vector3.BACK, -0.17 * side) * Basis(Vector3.UP, -1.37 * side), Vector3(Crow.ARM_LONG * side, 0, 0)))
	on.scale = Vector3.ONE * 0.95
	return on

# --- Throwing ---

# What lies under the middle of the view: a friend's head or chest, a crow, or a place on the ground.
func aims_at() -> Vector3:
	var see: Transform3D = lobby.body.eyes()
	var way := -see.basis.z
	var best := 15.0
	if way.y < -0.03:
		best = minf(best, (DEEP - see.origin.y) / way.y)
	var to := see.origin + way * best
	for spot: Array in targets(lobby.me):
		var along := (spot[0] - see.origin as Vector3).dot(way)
		if along > 0.5 and along < best + 1 and (see.origin + way * along).distance_to(spot[0]) < spot[1] + 0.02 * along:
			best = along
			to = spot[0]
	return to

# What a flight can hit: [where, how near counts, what, whose or which].
func targets(by: int) -> Array:
	var all := []
	for id: int in lobby.plots:
		var p: Plot = lobby.plots[id]
		if id == by or p.leaves >= 0:
			continue
		if p.body.up > 0.5 or p.body.hangs_from != Vector3.INF:
			var head := p.where() * p.body.eyes()
			all.append([head * Vector3(0, -0.02, 0.07), HEAD, "head", id])
			if p.earth < 0.75:
				all.append([head * Vector3(0, -0.45, 0.15), CHEST, "bonk_ribs", id])
		all.append([p.transform * (p.bell.position + Vector3.DOWN * 0.2), 0.24, "bell", id])
	for i in crows.size():
		if crows[i].gone < 0:
			all.append([crows[i].node.position + Vector3.UP * 0.25, 0.34, "crow", i])
	return all

# As fast as needed to come down exactly there.
static func speed_to(from: Vector3, to: Vector3) -> Vector3:
	var secs := maxf(from.distance_to(to) / FAST, 0.18)
	return (to - from) / secs + Vector3.UP * G * secs / 2

# The player's hand opens. by: whose hand.
func throws(by: int) -> void:
	var p: Plot = lobby.plots[by]
	var from: Vector3 = p.where() * p.body.hands[0].position
	var to := aims_at() if by == lobby.me else target_of(by)
	var speed := speed_to(from, to)
	flies(by, p.body.holds, from + speed * (0.05 if by == lobby.me else 0.0), speed) # right before the eyes a skull would be all the player sees
	var home: Transform3D = p.transform.affine_inverse()
	lobby.tells("toss", [p.body.holds, home * from, home.basis * speed])
	if by == lobby.me:
		p.body.holds = (p.body.holds + 1 + randi() % 2) % 3

# A spade full of earth.
func flings(by: int) -> void:
	var p: Plot = lobby.plots[by]
	var from: Vector3 = p.where() * (p.body.eyes() * Vector3(0.1, -0.1, -0.8))
	var speed := speed_to(from, aims_at() if by == lobby.me else target_of(by))
	var dice := randi() % 1000
	scatters(by, from, speed, dice)
	var home: Transform3D = p.transform.affine_inverse()
	lobby.tells("load", [home * from, home.basis * speed, dice])

func scatters(by: int, from: Vector3, speed: Vector3, dice: int) -> void:
	var rng := Arena.seeded(dice)
	for i in LOAD:
		flies(by, CLOD, from + Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.1, 0.1), rng.randf_range(-0.15, 0.15)), speed * rng.randf_range(0.92, 1.08) + Vector3(rng.randfn(0, 0.5), rng.randfn(0, 0.4), rng.randfn(0, 0.5)), true)
	lobby.noise("spade_flings", lobby.to_global(from), 1.1, -3.0)

func target_of(by: int) -> Vector3:
	var others: Array = lobby.plots.keys().filter(func(id: int) -> bool: return id != by and lobby.plots[id].body.up > 0.5)
	if not others:
		return Vector3(0, DEEP, -lobby.ROUND)
	var on: Plot = lobby.plots[lobby.people[by].looks_at if by in lobby.pretends else others.pick_random()]
	return on.where() * (on.body.eyes().origin + Vector3(randfn(0, 0.22), randfn(-0.1, 0.22), randfn(0, 0.22)))

func flies(by: int, kind: int, from: Vector3, speed: Vector3, load := false) -> void:
	var on: Node3D
	if kind == CAP:
		on = Arena.shown(lobby.plots[by].body.cap_mesh(), Arena.cloth)
	else:
		on = thing(kind)
	on.position = from
	on.scale = Vector3.ONE * (randf_range(0.7, 1.2) if load else Plot.BIG if kind == CAP and by != lobby.me else 1.0)
	add_child(on)
	flights.append({node = on, kind = kind, at = from, speed = speed, spin = Vector3(randfn(0, 7), randfn(0, 5), randfn(0, 7)), by = by, t = 0.0, load = load})
	if kind != CAP and not load:
		lobby.noise(["bone_sails", "skull_sails", "clod_sails"][kind], lobby.to_global(from), randf_range(0.9, 1.15), -4.0)

# --- Every frame ---

func step(delta: float) -> void:
	marks -= delta
	for f in flights.duplicate():
		f.t += delta
		var before: Vector3 = f.at
		f.speed.y -= G * delta
		f.at += f.speed * delta
		f.node.transform = Transform3D(Basis.from_euler(f.spin * delta) * f.node.basis, f.at)
		if meets(f, before) or lands(f) or f.t > 4:
			flights.erase(f)
	for c in crows:
		moves(c, delta)
	for m in mud.duplicate(): # earth slides down the player's face, block by block
		m.t += delta
		m.node.position.y -= delta * (0.01 + m.t * 0.03) * m.heavy
		m.node.scale.y = 1 + m.t * m.heavy * 1.4 # and leaves a trace
		if m.t > m.lasts:
			m.node.queue_free()
			mud.erase(m)
	if hatless > 0:
		hatless -= delta
		if hatless <= 0:
			lobby.body.hat = true
			lobby.noise("cap_back", lobby.body.global_position)

# Whether the thing in the air hits something on this machine. What follows from a hit only the machine of the player who has thrown the thing says.
func meets(f: Dictionary, before: Vector3) -> bool:
	if f.t < 0.07 or f.kind == CAP:
		return false
	for spot: Array in targets(f.by):
		var near := Geometry3D.get_closest_point_to_segment(spot[0], before, f.at)
		if near.distance_to(spot[0]) > spot[1]:
			continue
		var decides: bool = f.by == lobby.me or f.by in lobby.pretends
		var way: Vector3 = f.speed.normalized()
		if spot[2] == "bell":
			lobby.plots[spot[3]].rings(0.7)
			if spot[3] != lobby.me: # a bell doesn't stop anything that flies
				bounces(f, near)
			return spot[3] != lobby.me
		bursts(f.kind, near)
		if decides and spot[2] == "crow":
			lobby.tells("crow", [spot[3]])
			crow_falls(spot[3], way)
			tally += int(f.by == lobby.me)
			marks = MARKS if f.by == lobby.me else marks
		elif decides:
			if f.by == lobby.me and not f.load:
				marks = MARKS
				heads += int(spot[2] == "head")
			var on: Transform3D = lobby.plots[spot[3]].transform.affine_inverse()
			if not f.load or randf() < 0.4: # one clod of a whole load is enough to shake a head
				lobby.tells("struck", [spot[3], on.basis * way, f.kind, spot[2] == "head", f.load])
				struck(spot[3], on.basis * way, f.kind, spot[2] == "head", f.load)
		if f.kind == CLOD:
			f.node.queue_free()
			fills(spot[3], f.load)
		else:
			bounces(f, near)
		return true
	return false

# The thing falls down beside the player who was hit, and lies there.
func bounces(f: Dictionary, at: Vector3) -> void:
	f.at = at
	f.speed = Vector3(-f.speed.x, 0, -f.speed.z) * randf_range(0.1, 0.25) + Vector3(randfn(0, 0.6), randf_range(1.0, 2.4), randfn(0, 0.6))
	flights.append({node = f.node, kind = CAP, at = f.at, speed = f.speed, spin = f.spin * 1.6, by = f.by, t = 0.0, load = false}) # hits nobody any more

# On the ground the thing stays for a while. In a grave earth stays for good.
func lands(f: Dictionary) -> bool:
	var whose := grave_at(f.at)
	var floor_here: float = DEEP + 0.03 if whose < 0 else 0.1 + lobby.plots[whose].heaped * (DEEP + Plot.FULL)
	if f.at.y > floor_here:
		return false
	lobby.noise(["bone_turf", "skull_turf", "clod_pats", "cap_back"][f.kind], lobby.to_global(f.at), randf_range(0.9, 1.2), -6.0 if not f.load else -13.0)
	if f.kind == CLOD:
		bursts(CLOD, f.at)
		f.node.queue_free()
		if whose >= 0:
			fills(whose, f.load)
		return true
	f.node.position.y = floor_here + 0.03
	lying.append(f.node)
	if lying.size() > LIES:
		lying.pop_front().queue_free()
	return true

func grave_at(at: Vector3) -> int:
	for id: int in lobby.plots:
		var p: Plot = lobby.plots[id]
		var there := p.transform.affine_inverse() * at
		if Geometry2D.is_point_in_polygon(Vector2(there.x, there.z), Plot.edge(p.mine)):
			return id
	return -1

func fills(whose: int, load: bool) -> void:
	if whose == lobby.me or whose in lobby.pretends:
		lobby.fills(whose, FILLS if load else THROWN)

func bursts(kind: int, at: Vector3) -> void:
	arena.untold(func() -> void:
		var colors: Array = [["e2d6b2", "b9ab84"], ["e2d6b2", "9a8c6a"], ["553b26", "3a2a1c"]][mini(kind, 2)]
		for k in 2:
			var bits = arena.burst(lobby.to_global(at), Color(colors[k]), 7 if kind != CLOD else 9, 0.05 if k else 0.035)
			bits.spread = 85
			bits.slowest = 1.0
			bits.fastest = 4.0)
	if kind in [BONE, SKULL]:
		lobby.noise("bone_chips" if kind == BONE else "skull_chips", lobby.to_global(at))

# --- What a hit does ---

# way: seen from the grave of the player who was hit. load: a clod off the spade, too small to throw a head back.
func struck(id: int, way: Vector3, kind: int, head: bool, load: bool) -> void:
	if not lobby.plots.has(id):
		return
	var p: Plot = lobby.plots[id]
	p.body.is_hit(way, (1.0 if head else 0.45) * (0.35 if load else 1.0))
	var there: Vector3 = p.where() * p.body.eyes().origin
	lobby.noise("clod_pats" if load else "bonk_ribs" if not head else "bonk_brow", lobby.to_global(there), randf_range(0.85, 1.05), 2.0 if not load else -6.0)
	if head and kind in [BONE, SKULL] and p.body.hat:
		loses_hat(p, way)
	if id == lobby.me:
		lobby.grave.shock = maxf(lobby.grave.shock, 0.5 if not load else 0.2)
		if kind == CLOD and head:
			for i in 1 if load else 3:
				smears(10 if load else 26)

# The cap flies off, and the player finds the cap again after a while.
func loses_hat(p: Plot, way: Vector3) -> void:
	p.body.hat = false
	var from: Vector3 = p.where() * (p.body.eyes() * Vector3(0, 0.12, 0.05))
	flies(p.who, CAP, from, p.transform.basis * (way * 2.5) + Vector3(randfn(0, 0.7), 4.2, randfn(0, 0.7)))
	lobby.noise("cap_flips", lobby.to_global(from), 1.2, 3.0)
	if p.who == lobby.me:
		hatless = HATLESS
	elif p.who in lobby.pretends:
		lobby.people[p.who].hatless = HATLESS

# Wet earth hits the player's eyes: many small blocks around one place, which run down the player's face.
func smears(many: int) -> void:
	var middle := Vector2(randf_range(-0.09, 0.09), randf_range(-0.02, 0.045))
	for i in many:
		if mud.size() > MUD:
			return
		var off := Vector2(randfn(0, 1), randfn(0, 1)) * 0.013
		var size := lerpf(0.011, 0.003, minf(off.length() / 0.025, 1)) * randf_range(0.7, 1.3)
		var m := Arena.mesh_box(Vector3(size * randf_range(0.8, 1.5), size, 0.003), Arena.glow(Color(["1d150e", "2a1e14", "35261a", "120d09"].pick_random()), 0.0), Vector3(middle.x + off.x, middle.y + off.y, -0.12 - randf() * 0.004))
		lobby.grave.eye.add_child(m)
		mud.append({node = m, t = 0.0, lasts = randf_range(1.2, 2.8), heavy = randf_range(0.3, 1.8), tall = size})

# --- Crows ---

func crow_falls(i: int, way: Vector3) -> void:
	if i < 0 or i >= crows.size() or crows[i].gone >= 0:
		return
	var c := crows[i]
	c.gone = 0.0
	c.dead = true
	c.speed = way * 3.5 + Vector3.UP * 3.0
	lobby.noise("crow_tumbles", c.node.global_position, randf_range(0.9, 1.1), 3.0)
	arena.untold(func() -> void:
		for k in 2:
			var feathers = arena.burst(c.node.global_position + Vector3.UP * 0.25, Color(["101014", "26262e"][k]), 22, [0.07, 0.045][k])
			feathers.spread = 180
			feathers.slowest = 0.6
			feathers.fastest = 3.6
			feathers.gravity = 0.25
			feathers.damping = 2.0
			feathers.life = 1.8)
	for k in crows.size(): # the others have seen enough
		if k != i and crows[k].gone < 0 and randf() < 0.5:
			scares(k)

func scares(k: int) -> void:
	crows[k].gone = 0.0
	crows[k].dead = false
	crows[k].speed = Vector3(randfn(0, 2.5), 4.0, randfn(0, 2.5) - 2)
	lobby.noise("crow_flees", crows[k].node.global_position, randf_range(0.9, 1.1))

func moves(c: Dictionary, delta: float) -> void:
	c.phase += delta
	var on: Node3D = c.node
	if c.gone < 0: # looks at the player, first with one eye and then with the other
		var to: Vector3 = lobby.body.eyes().origin - on.position
		on.rotation = Vector3(maxf(sin(c.phase * 2.3), 0.7) * 0.4 - 0.28, atan2(-to.x, -to.z) + 0.8 * signf(sin(c.phase * 0.9)), 0)
		on.position = c.home + Vector3.UP * maxf(sin(c.phase * 1.7) - 0.93, 0)
		return
	c.gone += delta
	if c.gone > AWAY:
		c.gone = -1.0
		on.show()
		return
	on.visible = c.gone < 2.5
	if c.dead:
		c.speed.y -= G * delta
		on.rotation += Vector3(9, 5, 7) * delta * float(on.position.y > DEEP + 0.1)
		on.position += c.speed * delta * float(on.position.y > DEEP)
	else: # up and away, with beating wings
		c.speed += Vector3(c.speed.x, 5, c.speed.z) * delta
		on.position += c.speed * delta
		for n in 2:
			on.get_node("arm%d" % n).rotation.z = sin(c.phase * 24) * 0.8 * (n * 2 - 1)
			on.get_node("tip%d" % n).rotation.z = sin(c.phase * 24 - 0.8) * 1.0 * (n * 2 - 1)
