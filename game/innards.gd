extends Node3D
# What the player sees through a hole in a body: a cage of ribs, two lungs, a heart that pumps, a brain, and guts that fall out of the belly.
# An organ is a grid of blocks like any body part (gore.gd), only with smaller blocks, and hangs in the chest or in the head. No organ is there before a shot or a
# blade has laid the organ open (`is_open`), so an enemy nobody has hurt costs nothing. Shots carve the ribs too, and hit what lies behind (`meet`).
# This node hangs on the mesh of the part. Bosses have no organs.

const Gore := preload("res://game/gore.gd")
const Tint := preload("res://game/tint.gd")
const ROOM := {chest = Vector3(0.6, 0.5, 0.34), head = Vector3(0.4, 0.42, 0.4)} # the body the sizes below are for. A bigger body has bigger organs
const ORGANS := { # in what, how big, how many blocks, where, how far the organ stands out of a cut, and how much of a shot's hole the shot makes in here
	cage = ["chest", Vector3(0.5, 0.42, 0.27), Vector3i(13, 11, 7), Vector3(0, 0, 0.005), 0.005, 0.42],
	lung0 = ["chest", Vector3(0.17, 0.32, 0.18), Vector3i(5, 9, 5), Vector3(-0.13, 0.02, 0.015), 0.025, 0.45],
	lung1 = ["chest", Vector3(0.17, 0.32, 0.18), Vector3i(5, 9, 5), Vector3(0.13, 0.02, 0.015), 0.025, 0.45],
	heart = ["chest", Vector3(0.15, 0.18, 0.14), Vector3i(5, 6, 5), Vector3(-0.015, 0.03, -0.04), 0.05, 0.3],
	brain = ["head", Vector3(0.25, 0.2, 0.26), Vector3i(9, 7, 9), Vector3(0, 0.035, 0), 0.055, 0.45],
	stump = ["", Vector3(0.14, 0.17, 0.14), Vector3i(4, 5, 4), Vector3.ZERO, 0.0, 0.0]} # what is left where a limb or a head came off, and at the end of what came off
const TONES := {spitter = ["6f8a14", 0.55], host = ["a59bb4", 0.5], necromancer = ["56806f", 0.45], summoner = ["a8937c", 0.3], brute = ["2a0608", 0.35], gargoyle = ["3a0c06", 0.3], floater = ["8a8a4a", 0.35]} # which way the insides of a kind go, and how far
const BEATS := 11 # of a heart laid open, from strong to weak
const SINKS := 1.9 # seconds until a torn lung is empty
const LINKS := 23 # blocks of guts: a chain with a loose end, and from LOOP on a loop with both ends in the belly
const LOOP := 13
const LINK := 0.07
const HANGS := 5 # bodies whose guts swing at the same time

static var made := {}
static var swinging := 0

var e: Node3D # whose
var piece := {}
var organs := {}
var big := Vector3.ONE
var out := Vector3.FORWARD # of the wound, from the inside
var beats := 0
var next := 0.12 # seconds until the next beat
var pulse := 0.0
var squirts := 1.0
var dead := false
var sunk := {} # how empty each torn lung is
var guts: MultiMeshInstance3D
var tied := Vector3.ZERO # where the guts hang from
var lip := Vector3.ZERO # and where the guts come out
var laid := false # the guts hang where the guts belong
var hangs_before := false # out of a hole, and so in front of the belly, not where a cut-off half was
var links := PackedVector3Array()
var before := PackedVector3Array() # where the links were a step ago
var under := -INF
var calm := 0.0

# --- What the organs look like ---

static func model(name: String, kind: String) -> Dictionary:
	var key := [name, kind if kind in TONES else ""]
	if key not in made:
		keep(key, Gore.alone(sculpt.bind(key)))
	return made[key]

# While the game loads, on another thread.
static func make_all() -> void:
	for name: String in ORGANS:
		for kind: String in [""] + TONES.keys():
			Gore.later(sculpt.bind([name, kind]), func(m: Dictionary) -> void: keep([name, kind], m))

static func keep(key: Array, m: Dictionary) -> void:
	if key not in made:
		m.mesh = Gore.mesh_of(m.arrays)
		m.erase("arrays")
		made[key] = m

static func sculpt(key: Array) -> Dictionary:
	var name: String = key[0]
	var d: Vector3i = ORGANS[name][2]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var m := {size = ORGANS[name][1], dims = d, solid = PackedByteArray(), paint = PackedColorArray(), root = Vector3.BACK if name == "cage" else Vector3.ZERO, stuff = {cage = 1, brain = 2}.get(name, 0)}
	m.solid.resize(d.x * d.y * d.z)
	m.paint.resize(m.solid.size())
	for i in m.solid.size():
		var c := Vector3i(i % d.x, i / d.x % d.y, i / (d.x * d.y))
		var color: Variant = block(name.rstrip("01"), c, (Vector3(c) + Vector3.ONE / 2) / Vector3(d) * 2 - Vector3.ONE, rng)
		if color == null:
			continue
		if key[1] == "spitter" and name.begins_with("lung") and rng.randf() < 0.16:
			color = Tint.ACID
		m.solid[i] = 1
		m.paint[i] = Tint.dim(toned(color, key[1], 0.4 if name in ["heart", "cage"] else 1.0), rng.randf_range(0.8, 1.12))
	m.full = m.solid.count(1)
	m.arrays = Gore.arrays(Gore.snapshot(m, m.solid))
	return m

static func toned(color: Color, kind: String, much := 1.0) -> Color:
	return color if color.a == Tint.GLOWS or kind not in TONES else Color(color.lerp(Color(TONES[kind][0]), TONES[kind][1] * much), color.a)

# The colour of a block, or null for no block. p: where, -1 to 1 each way. The front is -z.
static func block(name: String, c: Vector3i, p: Vector3, rng: RandomNumberGenerator) -> Variant:
	match name:
		"cage": # a rib in every other row, open in front below, and a spine and a breastbone
			var bone := Tint.bone(["d8c8a2", "cdb98e", "b99c74", "9c5f4a"][mini(rng.randi() % 7, 3) if rng.randf() < 0.4 else 0])
			if c.x == 6 and (c.z == 6 or c.z == 0 and c.y > 3):
				return bone
			if c.y & 1 or not is_rim(c) or c.y < 4 and p.z < -0.7 + 0.3 * (3 - c.y):
				return null
			return bone
		"lung":
			if Vector3(p.x * (1.12 + 0.2 * p.y), p.y, p.z).length() > 1.1:
				return null
			return Tint.wet("230b16" if sin(c.y * 2.1 + c.x) * sin(c.z * 1.9 + 1) > 0.35 else ["48202f", "5a2a38", "3b1828"][rng.randi() % 3])
		"heart":
			if c.y == 5: # where the big veins were
				return Tint.wet("6a3f56") if c.x == 1 and c.z == 2 else Tint.wet("c0303a") if c.x == 3 and c.z in [2, 3] else null
			if Vector2(p.x, p.z).length() > lerpf(0.62, 1.2, (p.y + 1) / 1.6):
				return null
			return Tint.wet("d8a878") if rng.randf() < 0.07 else Tint.wet("4a0a1c") if (c.x + c.y * 2 + c.z) % 5 == 0 else Tint.wet("c01822" if rng.randf() < 0.6 else "960f1a")
		"stump":
			var bone := c.x in [1, 2] and c.z in [1, 2]
			if c.y > 2 and bone and rng.randf() < 0.45 or not bone and (c.y > 1 or c.y == 1 and rng.randf() < 0.55 or c.x in [0, 3] and c.z in [0, 3]):
				return null
			return Tint.bone("d8c8a2") if bone else Tint.wet(["6d0d12", "8a1518", "4a070c"][rng.randi() % 3])
		_:
			if p.length() > 1.12 or c.x == 4 and p.y > 0.4:
				return null
			return Tint.wet("5a0c1a") if c.x == 4 or sin(c.x * 1.7 + sin(c.z * 1.4) * 1.7 + c.y * 0.8) < -0.45 else Tint.wet(["dc7a78", "c85a62", "e89488"][rng.randi() % 3])

# Whether a block of the cage is in the outermost row, seen from above.
static func is_rim(c: Vector3i) -> bool:
	var inside := func(x: int, z: int) -> bool: return Vector2((x + 0.5) / 6.5 - 1, (z + 0.5) / 3.5 - 1).length() <= 1.0
	return inside.call(c.x, c.z) and range(9).any(func(k: int) -> bool: return not inside.call(c.x + k % 3 - 1, c.z + k / 3 - 1))

# --- What can be seen ---

static func part_of(on: Dictionary) -> String:
	return on.what[2] if on.has("what") and on.what[2] in ROOM else ""

# A part of an enemy was carved or cut. The looking takes turns with everything else that can wait, because a blast opens a whole crowd at once.
static func changed(whose: Node3D, on: Dictionary) -> void:
	if whose.boss or whose.giant or not part_of(on) or on.mesh.has_meta("opens"):
		return
	on.mesh.set_meta("opens", true)
	whose.arena.later.append([whose.get_instance_id(), "opens_up", [on]])

static func look(whose: Node3D, on: Dictionary) -> void:
	var holes: Array = on.get("holes", [])
	on.erase("holes")
	if not is_instance_valid(on.mesh):
		return
	on.mesh.remove_meta("opens")
	if on.has("gone") or not on.has("cells"):
		return
	var me: Node3D = on.mesh.get_node_or_null("innards")
	for name: String in ORGANS:
		if ORGANS[name][0] == part_of(on) and not (me and name in me.organs) and is_open(on, name, whose.kind):
			if not me:
				me = make(whose, on)
			me.put(name)
	if me:
		me.torn(holes)

static func make(whose: Node3D, on: Dictionary) -> Node3D:
	var me: Node3D = load("res://game/innards.gd").new()
	me.name = "innards"
	me.e = whose
	me.piece = on
	me.big = on.size / ROOM[part_of(on)]
	on.mesh.add_child(me)
	me.set_physics_process(false)
	return me

static func is_open(on: Dictionary, name: String, kind: String) -> bool:
	if kind == "floater": # nothing but gas between the skin and the organs
		return name != "cage"
	var o: Array = ORGANS[name]
	var wide: Vector3 = on.size / ROOM[o[0]]
	var box := AABB((o[3] - o[1] / 2) * wide, o[1] * wide)
	var cut_open := false
	for plane: Plane in on.cuts:
		var far := plane.distance_to(box.get_center())
		var reach := (box.size / 2).dot(plane.normal.abs())
		if far > reach * 0.8: # the other half has the organ
			return false
		cut_open = cut_open or far > -reach
	if cut_open:
		return true
	var d: Vector3i = on.dims
	var low := Gore.cell_at(on, box.position)
	var high := Gore.cell_at(on, box.end)
	for z in range(low.z, high.z + 1):
		for y in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				var i := x + d.x * (y + d.y * z)
				if on.solid[i] and not on.cells[i]:
					return true
	return false

# Where a shot first meets the part, organs and all, or null. skin: where the shot meets the part without the organs.
static func meet(on: Dictionary, from: Vector3, dir: Vector3, skin: Variant) -> Variant:
	var me: Node3D = on.mesh.get_node_or_null("innards")
	if not me:
		return skin
	var nearest := INF if skin == null else (on.mesh.global_transform * skin as Vector3).distance_to(from)
	for organ: Dictionary in me.organs.values():
		var at: Variant = Gore.meet(organ, from, dir) if organ.mesh.visible else null
		if at != null and (organ.mesh.global_transform * at as Vector3).distance_to(from) < nearest:
			nearest = (organ.mesh.global_transform * at as Vector3).distance_to(from)
			skin = organ.mesh.transform * at
	return skin

# The bone that sticks out where a limb or a head came off. at: where on the mesh, dir: which way out.
static func stump(on: Node3D, at: Vector3, dir: Vector3, whose: Node3D, wide := 1.0) -> void:
	var m := MeshInstance3D.new()
	m.mesh = model("stump", whose.kind).mesh
	m.material_override = on.material_override
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 20
	m.transform = Transform3D((Basis(Quaternion(Vector3.UP, dir)) if dir.y > -0.99 else Basis(Vector3.RIGHT, PI)) * Basis(Vector3.UP, randi() % 4 * PI / 2) * Basis.from_scale(Vector3(wide, 1, wide)), at + dir * 0.05)
	on.add_child(m)
	on.move_child(m, 0) # other scripts count the children from the end

# Where a limb or a head has just come off.
static func stub(whose: Node3D, i: int) -> void:
	var off: Dictionary = whose.pieces[i]
	var on: Dictionary = whose.pieces[off.on]
	if whose.boss or whose.giant or on.has("gone") or off.has("gear"):
		return
	if i == whose.HIPS: # the spine, and guts all the way down
		stump(on.mesh, Vector3(0, -on.size.y / 2, 0), Vector3.DOWN, whose, 2.2)
		var me: Node3D = on.mesh.get_node_or_null("innards")
		if not me:
			me = make(whose, on)
		me.out = Vector3.DOWN
		me.spill(Vector3(0, 0.03 - on.size.y / 2, 0), Vector3.DOWN)
		return
	var at: Vector3 = on.mesh.to_local(off.mesh.global_transform * off.hinge)
	var dir := Vector3.UP if i == 1 else Vector3(signf(at.x), 0, 0) if whose.is_arm(i) and on.root == Vector3.ZERO else Vector3.DOWN
	at = at.clamp(-on.size / 2, on.size / 2) * (Vector3.ONE - dir.abs()) + dir * (on.size / 2).dot(dir.abs())
	if not on.has("cells") or on.cells[Gore.index(on.dims, Gore.cell_at(on, at))]:
		stump(on.mesh, at, dir, whose, off.size.x / 0.2 if i > 1 else 1.1)

# And the end of what came off.
static func ends(m: Node3D, off: Dictionary, whose: Node3D) -> void:
	if not (whose.boss or whose.giant or off.root == Vector3.ZERO):
		stump(m, off.root * off.size / 2, off.root, whose, off.size.x / 0.22 if off.root.y > 0 else 1.0)

# A blade went through a limb: the bone stands out of both ends.
static func cut_through(whose: Node3D, on: Dictionary, off: Node3D) -> void:
	if whose.boss or whose.giant or on.root != Vector3.UP or on.has("gone"):
		return
	var plane: Plane = on.cuts[-1]
	var at := plane.project(Gore.bounds(on).get_center())
	stump(on.mesh, at, plane.normal, whose, on.size.x / 0.24)
	if off:
		stump(off.get_child(1), at, -plane.normal, whose, on.size.x / 0.24)

func put(name: String) -> void:
	var organ: Dictionary = model(name, e.kind).duplicate()
	var m := MeshInstance3D.new()
	m.mesh = organ.mesh
	m.material_override = piece.mesh.material_override
	m.position = ORGANS[name][3] * big
	m.scale = big
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 26
	add_child(m)
	organ.mesh = m
	organs[name] = organ
	if name == "heart" and not e.keeps: # what has lain here for long is empty
		beats = BEATS
		dead = e.health <= 0
		set_physics_process(true)

# holes: what was shot out of the part since the last look: where, and how wide.
func torn(holes: Array) -> void:
	for h: Vector4 in holes:
		out = (Vector3(h.x, h.y, h.z) - (ORGANS.heart if part_of(piece) == "chest" else ORGANS.brain)[3] * big).normalized()
	for name: String in organs:
		var organ: Dictionary = organs[name]
		var m: MeshInstance3D = organ.mesh
		if not m.visible:
			continue
		Gore.split(organ)
		var back := m.transform.affine_inverse()
		var fresh: bool = piece.cuts.size() != organ.cuts.size()
		if fresh:
			organ.cuts = piece.cuts.map(func(p: Plane) -> Plane:
				var q := back * p
				return Plane(q.normal, q.d + ORGANS[name][4]))
			if piece.cuts: # a head that comes back has no cuts (patch_head)
				out = piece.cuts[-1].normal
		var lost := 0
		for h: Vector4 in holes:
			var at := back * Vector3(h.x, h.y, h.z)
			var wide: float = h.w * ORGANS[name][5]
			if AABB(-organ.size / 2, organ.size).grow(wide * 0.8).has_point(at):
				lost += Gore.carve(organ, at, wide)
		if lost:
			breaks(name, organ)
		elif fresh:
			if name.begins_with("lung"):
				empties(name)
		else:
			continue
		Gore.dress(m, organ, organ.cells)
	var belly := Vector3(0, -0.13, -0.05) * big
	if part_of(piece) != "chest" or guts or e.keeps:
		return
	for h: Vector4 in holes:
		if h.y < -0.05 * big.y and h.w > 0.12 and randf() < 0.75:
			var wall := Vector3(0, 0, signf(h.z)) if absf(h.z) * piece.size.x > absf(h.x) * piece.size.z else Vector3(signf(h.x), 0, 0) # out through the side the shot came in
			spill(Vector3(h.x, h.y, h.z) * (Vector3.ONE - wall.abs()) + wall * (piece.size / 2 - Vector3.ONE * 0.02), wall)
			hangs_before = guts != null
			return
	for plane: Plane in piece.cuts:
		if absf(plane.distance_to(belly)) < 0.24 * big.y:
			spill(plane.project(belly) - plane.normal * 0.02, plane.normal)
			return

# A shot took blocks out of an organ.
func breaks(name: String, organ: Dictionary) -> void:
	var arena: Node3D = e.arena
	var off: Vector3 = piece.mesh.global_basis * out
	Gore.measure(organ)
	if name in ["cage", "brain"]: # what broke off flies away in one lump, because each lump is half a millisecond
		var fell := Gore.loose(organ)
		var i := fell.find(1)
		while i >= 0:
			organ.torn[i] = 1
			i = fell.find(1, i + 1)
		if organ.torn.count(1) > 1:
			arena.add_gib(organ, organ.torn, off * randf_range(1.5, 4) + Vector3(randf_range(-2, 2), randf_range(1.5, 4), randf_range(-2, 2)))
	organ.erase("torn")
	if organ.left < 0.3:
		organ.mesh.hide()
	if name == "cage":
		arena.only_here(arena.play.bind("rib_snap", global_position, randf_range(0.88, 1.12)))
	elif name == "heart":
		arena.only_here(arena.spray.bind(organ.mesh.global_position, (off + Vector3.UP * 0.5).normalized(), 2.4))
		arena.only_here(arena.play.bind("heart_spray", organ.mesh.global_position))
	elif name != "brain":
		empties(name)

# --- The heart, the lungs and the guts move ---

func _physics_process(delta: float) -> void:
	if not is_instance_valid(e):
		set_physics_process(false)
		return
	var busy := false
	if "heart" in organs and organs.heart.mesh.visible:
		busy = beat(delta)
	for name: String in sunk:
		if sunk[name] < 1:
			sink(name, delta)
			busy = true
	if guts:
		busy = true
		if calm < 1:
			swing(delta)
		elif links[0].distance_to(piece.mesh.global_transform * tied) > 0.03: # the body moves again
			calm = 0.0
			swinging += 1
	set_physics_process(busy)

# The heart goes on alone, also in a body that lies on the floor. Dying opens the heart once more.
func beat(delta: float) -> bool:
	if e.health <= 0 and not dead:
		dead = true
		beats = BEATS
	next -= delta
	if next <= 0 and (beats > 0 or not dead):
		var strong := float(beats) / BEATS
		next = lerpf(1.05, 0.48, strong)
		pulse = 1.0
		if beats > 0:
			beats -= 1
			pumps(strong)
	pulse = maxf(pulse - delta * 4, 0)
	organs.heart.mesh.scale = big * (Vector3.ONE + Vector3(0.38, 0.22, 0.5) * sin(pulse * PI) * (0.4 + 0.6 * float(beats) / BEATS))
	return beats > 0 or pulse > 0 or not dead

func pumps(strong: float) -> void:
	var arena: Node3D = e.arena
	var way: Vector3 = (piece.mesh.global_basis * out).normalized()
	var from: Vector3 = organs.heart.mesh.global_position + way * 0.08
	squirts = -squirts # up and to the side, this side and that side in turns: straight at the player the blood would hide the heart
	way = (way * 0.75 + Vector3.UP * 0.8 + way.cross(Vector3.UP) * (0.45 * squirts + randfn(0, 0.12))).normalized()
	arena.gush.throw("spurt", from, way * lerpf(2.4, 5.8, strong), lerpf(0.024, 0.046, strong), 0.1, 1.0)
	arena.gush.throw("jet", from, way * lerpf(2.0, 4.8, strong), lerpf(0.02, 0.036, strong), 0.22, 0.9)
	for k in 2:
		arena.stains.drops.append([from, Vector3(way.x, 0, way.z) * randf_range(0.6, 1.0 + 3.0 * strong), 0.4 + strong * 0.6, Engine.get_physics_frames() + 30])
	arena.only_here(arena.play.bind("open_pulse", from, lerpf(1.08, 0.92, strong), lerpf(-13, 0, strong)))

func empties(name: String) -> void:
	if name in sunk or e.keeps:
		return
	sunk[name] = 0.0
	set_physics_process(true)
	e.arena.only_here(e.arena.play.bind("emptied_lung", organs[name].mesh.global_position))

# One long breath out through the hole, red with blood.
func sink(name: String, delta: float) -> void:
	sunk[name] = minf(sunk[name] + delta / SINKS, 1)
	var t: float = sunk[name]
	var m: MeshInstance3D = organs[name].mesh
	m.scale = big * Vector3.ONE.lerp(Vector3(0.66, 0.5, 0.42), smoothstep(0, 1, t))
	m.position = (ORGANS[name][3] + Vector3(0, -0.05, 0.05) * smoothstep(0, 1, t)) * big
	if t < 0.9 and Engine.get_physics_frames() % 2 == 0:
		e.arena.only_here(blows.bind(m.global_position, 1 - t))

func blows(from: Vector3, much: float) -> void:
	var way: Vector3 = piece.mesh.global_basis * out + Vector3.UP * 0.25
	var mist = e.arena.burst(from, Color("8a0c12"), 3, 0.16)
	mist.smoke = true
	mist.rough = true
	mist.direction = way
	mist.spread = 17
	mist.slowest = 0.8 + 1.2 * much
	mist.fastest = 1.5 + 4.5 * much
	mist.damping = 4
	mist.gravity = 0.3
	mist.life = 1.1
	mist.smallest = 0.4
	mist.shrinks = true
	var drops = e.arena.burst(from, e.arena.BLOOD, 3, 0.03)
	drops.direction = way
	drops.spread = 20
	drops.slowest = 1.5
	drops.fastest = 2.5 + 5 * much
	drops.smallest = 0.4

# Guts fall out of the belly there (in the mesh's space), and hang from the belly. over: which way the guts come out, or the guts would fall down inside the body.
func spill(at: Vector3, over: Vector3) -> void:
	if guts or swinging >= HANGS:
		return
	tied = at
	lip = at + over * LINK
	guts = MultiMeshInstance3D.new()
	guts.multimesh = MultiMesh.new()
	guts.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	guts.multimesh.use_colors = true
	guts.multimesh.mesh = link()
	guts.multimesh.instance_count = LINKS
	guts.material_override = piece.mesh.material_override
	guts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	guts.custom_aabb = AABB(Vector3.ONE * -1.4, Vector3.ONE * 2.8)
	guts.visibility_range_end = 26
	guts.top_level = true
	var from: Vector3 = piece.mesh.global_transform * tied
	var way: Vector3 = piece.mesh.global_basis * over
	for i in LINKS:
		guts.multimesh.set_instance_color(i, toned(Tint.wet(["d06a62", "b0444a", "c45a50", "7c1f2a"][randi() % 4]), e.kind))
		links.append(from + Vector3(randfn(0, 0.03), randfn(0, 0.03), randfn(0, 0.03)) + way * 0.01 * i)
		before.append(links[i] - (way * randf_range(0.01, 0.045) + Vector3(randfn(0, 0.008), 0.01, randfn(0, 0.008))))
	add_child(guts) # only now: copies that glide and have nothing set yet make the game wait for the graphics chip (notes/glide.md)
	swinging += 1
	set_physics_process(true)
	e.arena.only_here(e.arena.play.bind("uncoil", from, randf_range(0.91, 1.08)))

static func link() -> Mesh:
	if "link" not in made:
		made.link = BoxMesh.new()
		made.link.size = Vector3.ONE
	return made.link

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and links and calm < 1:
		swinging -= 1

# Guts don't sink back into the belly, or into the hips below.
func stay_out(wall: Dictionary) -> void:
	if wall.has("gone"):
		return
	var to: Transform3D = wall.mesh.global_transform
	var back := to.affine_inverse()
	var half: Vector3 = wall.size / 2 + Vector3.ONE * 0.04
	var way: Vector3 = back.basis * (piece.mesh.global_basis * (lip - tied))
	var axis := way.abs().max_axis_index()
	for i in range(2, LINKS - 1):
		var p := back * links[i]
		if absf(p.x) < half.x and absf(p.y) < half.y and absf(p.z) < half.z and i != LOOP:
			p[axis] = half[axis] * signf(way[axis])
			links[i] = to * p

func swing(delta: float) -> void:
	var from: Vector3 = piece.mesh.global_transform * tied
	var edge: Vector3 = piece.mesh.global_transform * lip
	var side: Vector3 = piece.mesh.global_basis.x.normalized() * 0.06
	if Engine.get_physics_frames() % 10 == 0 or under == -INF:
		var hit: Dictionary = e.arena.ray(from + Vector3.UP * 0.15, from + Vector3.DOWN * 4, e.arena.WORLD)
		under = hit.position.y + 0.035 if hit else -1e9
	var moved := 0.0
	for i in LINKS:
		var at := links[i]
		var goes := (at - before[i]) * (0.6 if at.y <= under + 0.002 else 0.97)
		moved = maxf(moved, goes.length_squared())
		before[i] = at
		at += goes + Vector3.DOWN * 9.8 * delta * delta
		at.y = maxf(at.y, under)
		links[i] = at
	for turn in 3:
		links[0] = from
		links[1] = edge
		links[LOOP] = edge - side
		links[LINKS - 1] = edge + side
		for i in LINKS - 1:
			if i == LOOP - 1:
				continue
			var gap := links[i + 1] - links[i]
			var pull := gap * (0.5 - 0.5 * LINK / maxf(gap.length(), 0.001))
			links[i] += pull
			links[i + 1] -= pull
	if hangs_before:
		for wall: Dictionary in [piece, e.pieces[e.HIPS]]:
			stay_out(wall)
	guts.global_transform = Transform3D(Basis.IDENTITY, from)
	for i in LINKS:
		var k := i if i != LOOP - 1 and i != LINKS - 1 else i - 1
		var along := (links[k + 1] - links[k]).normalized()
		var x := along.cross(Vector3(0.3, 0.2, 0.93)).normalized()
		var thick := 0.06 + 0.02 * (i & 1) + 0.012 * (i % 3)
		guts.multimesh.set_instance_transform(i, Transform3D(Basis(x * thick, along.cross(x) * thick, along * LINK * 0.96), links[i] - from))
	if not laid: # not on the way there from the middle of the world
		laid = true
		guts.reset_physics_interpolation()
		guts.multimesh.reset_instances_physics_interpolation()
	calm = calm + delta if moved < 0.000004 and e.health <= 0 else 0.0
	if calm >= 1:
		swinging -= 1
