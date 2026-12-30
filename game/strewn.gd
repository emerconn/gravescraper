extends Node3D
# Around the player's grave (grave.gd): every zombie the player threw off the tower in this run and who isn't on the way back up, where the zombie came down
# and in the state the player left the zombie: over the fence and the stones, in the dead tree, on the roof of the hearse, with an arm in the player's
# grave. When you're dead, one or two more still come down while you look up. High on the tower you see the eyes of the rest,
# climbing. debt.gd says who the zombies are. Nothing here costs anything during the fight: the bodies are built when the player is down here, one each frame.

const Arena := preload("res://game/arena.gd")
const DEEP := 1.5 # where the ground is, the same as in grave.gd
const RING := 4.0 # metres from you to the iron fence that goes around the foot of your grave,
const TALL := 2.0 # how high the fence is,
const GAP := [34.0, 58.0] # and the part of the fence, in degrees to the player's right, where a hearse has come through
const NOSE := Vector3(-0.6, 0.13, 0.79) # which way the hearse looks. The front wheels are on a tomb
const HEARSE := Vector3(5.1, DEEP + 0.86, -5.3)
const TREE := Vector3(1.0, DEEP, 1.3) # how far the tree stands from where `build` draws the tree
# Where the bodies lie, in the order the places are filled: [where, which way the body is turned, how]. A number is a place on the fence, in degrees.
# The first two still come down when you've died: at your feet, and on the hearse.
const PLACES := [
	[Vector3(1.1, DEEP + 0.17, -2.02), 0.0, "rim"], ["bonnet", 0.15, "over"], [-27.0, 0.12, "over"], [22.0, PI - 0.2, "over"], [Vector3(-3.05, DEEP + 3.95, -4.3), 1.2, "over"], [-46.0, 0.2, "over"],
	["top", -0.9, "roof"], [-36.5, PI + 0.2, "over"], [Vector3(-4.7, DEEP + 5.05, -4.1), 0.4, "hung"], [Vector3(-2.3, DEEP + 5.55, -5.3), -0.5, "over"], [29.5, 0.1, "over"], [-19.0, PI - 0.2, "over"],
	[-57.0, 0.0, "over"], [Vector3(-5.7, DEEP + 3.1, -4.6), 2.6, "over"], ["back", 0.9, "roof"], [Vector3(-3.9, DEEP + 7.0, -5.1), 0.9, "hung"], [68.0, 0.2, "over"], [Vector3(-4.6, DEEP + 6.3, -5.7), 2.0, "over"],
	[-68.0, PI, "over"], [Vector3(-1.7, DEEP + 7.1, -5.6), 1.6, "over"], [7.0, 0.0, "over"], [-8.0, PI, "over"], [Vector3(-6.6, DEEP + 5.6, -5.4), 0.2, "hung"], [79.0, PI, "over"]]
const LAMPS := [[Vector3(-1.42, DEEP + 2.75, -2.9), 6.5], [Vector3(1.95, DEEP + 2.9, -2.75), 6.5]] # where the lamps hang, and how far the lamps reach
const ASIDE := {2: 1, 3: 1, 4: 2, 0: 4, 1: 4} # the zombies who lean over the player (LEANERS) make room: which leaner, once so many bodies lie there
const LATE := [1.1, 4.4] # seconds after the player has hit the bottom that the last two bodies come down
const DOWN := 1.25 # seconds you see one coming
const HIGH := 46.0 # metres a body starts from

var arena: Node3D
var grave: Node3D
var there := {} # which place: [who (debt.gd), the zombie]
var due := [] # bodies still up there: [place, record, seconds until the body is down, the body, where the body starts]
var eyes := MultiMeshInstance3D.new()
var lights: Array[MeshInstance3D] = [] # the hearse's
var lamps: Array[OmniLight3D] = []
var blinks := 0.0 # seconds the lights go on for
var clock := 0.0
var car := Node3D.new() # the hearse,
var roof: Node3D # and the hearse's roof
var dented := 0.0

func _init(on: Node3D) -> void:
	grave = on
	arena = on.arena

func _ready() -> void:
	build()
	var pair := MultiMesh.new()
	pair.transform_format = MultiMesh.TRANSFORM_3D
	pair.mesh = Arena.box_mesh(Vector3.ONE)
	pair.instance_count = arena.debt.MOST * 2
	pair.visible_instance_count = 0
	eyes.multimesh = pair
	eyes.material_override = Arena.glow(arena.debt.GLARE, 3.0)
	eyes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eyes.custom_aabb = AABB(Vector3(-60, 0, -120), Vector3(120, 900, 130))
	add_child(eyes)

# --- The place ---

func build() -> void:
	var d: RefCounted = arena.Dressing.new({}, 11)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	# An iron fence around the foot of the grave.
	for i in 47:
		var way := -92.0 + i * 4.0
		if way > GAP[0] and way < GAP[1]:
			continue
		var at := on_fence(way) * Vector3(1, 0, 1) + Vector3.UP * DEEP
		var turn := -deg_to_rad(way)
		var bent := 0.5 * exp(-minf(absf(way - GAP[0]), absf(way - GAP[1])) / 4.0) # around the hole in the fence
		var lean := Vector3(bent + rng.randfn(0, 0.02), turn, rng.randfn(0, 0.03))
		d.add(Vector3(0.05, TALL, 0.05), at + Vector3.UP * TALL / 2, d.paint("15171a"), lean)
		d.add(Vector3(0.1, 0.17, 0.06), at + Basis.from_euler(lean) * Vector3.UP * (TALL + 0.05), d.paint("24272b"), lean)
		for y: float in [0.3, TALL - 0.24]:
			d.add(Vector3(0.3, 0.06, 0.05), at + Basis.from_euler(lean) * Vector3.UP * y, d.paint("191b1e"), lean)
		if i % 7 == 3:
			d.add(Vector3(0.14, TALL + 0.35, 0.14), at + Vector3.UP * (TALL / 2 + 0.17), d.paint("101113"), Vector3(0, turn, 0))
	# A tree with room for the bodies.
	var tree := [[Vector3(-5.2, 0, -6.4), Vector3(-5.05, 2.6, -6.3), 0.52], [Vector3(-5.05, 2.6, -6.3), Vector3(-4.7, 4.6, -6.3), 0.4], [Vector3(-4.7, 4.6, -6.3), Vector3(-4.9, 7.1, -6.5), 0.28], [Vector3(-4.9, 7.1, -6.5), Vector3(-4.2, 9.2, -6.9), 0.15],
		[Vector3(-5.05, 2.6, -6.3), Vector3(-4.05, 3.85, -5.6), 0.27], [Vector3(-4.05, 3.85, -5.6), Vector3(-2.9, 4.5, -5.2), 0.17], [Vector3(-2.9, 4.5, -5.2), Vector3(-1.9, 5.6, -5.3), 0.09],
		[Vector3(-5.05, 2.6, -6.3), Vector3(-6.7, 3.0, -5.9), 0.25], [Vector3(-6.7, 3.0, -5.9), Vector3(-8.1, 4.2, -5.6), 0.14], [Vector3(-4.7, 4.6, -6.3), Vector3(-5.7, 5.15, -5.4), 0.2], [Vector3(-5.7, 5.15, -5.4), Vector3(-6.8, 6.2, -5.0), 0.12],
		[Vector3(-4.7, 4.6, -6.3), Vector3(-3.3, 5.45, -6.6), 0.2], [Vector3(-3.3, 5.45, -6.6), Vector3(-2.6, 7.0, -6.9), 0.13], [Vector3(-2.6, 7.0, -6.9), Vector3(-1.6, 7.9, -7.2), 0.07], [Vector3(-4.9, 7.1, -6.5), Vector3(-5.7, 6.2, -7.1), 0.12],
		[Vector3(-6.7, 3.0, -5.9), Vector3(-7.6, 5.75, -6.7), 0.13], [Vector3(-7.6, 5.75, -6.7), Vector3(-8.6, 7.2, -6.9), 0.08], [Vector3(-4.2, 9.2, -6.9), Vector3(-3.2, 10.2, -7.0), 0.07], [Vector3(-4.9, 7.1, -6.5), Vector3(-6.0, 8.8, -6.2), 0.1], [Vector3(-6.8, 6.2, -5.0), Vector3(-7.1, 7.6, -4.7), 0.06]]
	for b: Array in tree:
		var way: Vector3 = b[1] - b[0]
		d.add(Vector3(b[2], way.length() * 1.05, b[2]), (b[0] + b[1]) / 2 + TREE, d.paint(["14100c", "1a140f"][rng.randi() % 2]), Basis(Quaternion(Vector3.UP, way.normalized())).get_euler())
		if b[2] < 0.15:
			for k in 3:
				var twig: Vector3 = (way.normalized() + Vector3(rng.randfn(0, 0.6), rng.randfn(0.2, 0.4), rng.randfn(0, 0.6))).normalized()
				d.add(Vector3(0.03, 0.8, 0.03), b[1] + twig * 0.4 + TREE, d.paint("14100c"), Basis(Quaternion(Vector3.UP, twig)).get_euler())
	# The tomb that the hearse stands on.
	d.add(Vector3(1.9, 0.75, 1.3), Vector3(4.05, DEEP + 0.3, -3.95), d.paint("434a47"), Vector3(0, 0.65, 0.05))
	d.add(Vector3(2.1, 0.16, 1.5), Vector3(4.05, DEEP + 0.74, -3.95), d.paint("565e5a"), Vector3(0, 0.65, 0.05))
	# The lamps of the cemetery, or the bodies would only be shapes.
	for at: Array in LAMPS:
		var foot: Vector3 = at[0] * Vector3(1, 0, 1) + Vector3.UP * DEEP
		d.add(Vector3(0.09, at[0].y - DEEP, 0.09), foot + Vector3.UP * (at[0].y - DEEP) / 2, d.paint("121416"), Vector3(0, 0, 0.03))
		d.add(Vector3(0.36, 0.07, 0.36), at[0] + Vector3.UP * 0.24, d.paint("121416"))
		add_child(Arena.mesh_box(Vector3(0.22, 0.32, 0.22), Arena.glow(Color("ffb45a"), 2.4), at[0]))
		var lamp := OmniLight3D.new()
		lamp.position = at[0] + Vector3(0, 0.1, 0.5)
		lamp.light_color = Color("ffa858")
		lamp.omni_range = at[1]
		lamp.light_energy = 4.5
		add_child(lamp)
		lamps.append(lamp)
	Arena.batch(self, d.boxes)
	hearse()

# The hearse came for the player, and has been parked here for a while.
func hearse() -> void:
	var on := car
	on.transform = Transform3D(Basis.looking_at(NOSE, Vector3.UP), HEARSE)
	add_child(on)
	var d: RefCounted = arena.Dressing.new({}, 12)
	var black: Material = d.paint("1d2026", 0.6)
	var glass: Material = d.paint("2c4048", 0.8)
	var silver: Material = d.paint("8d9296", 0.9)
	for b: Array in [[Vector3(1.9, 0.62, 5.7), Vector3(0, 0.66, 0), black], [Vector3(1.94, 0.09, 5.76), Vector3(0, 0.62, 0), silver], [Vector3(1.7, 0.24, 1.5), Vector3(0, 1.04, -2.0), black], [Vector3(1.72, 0.66, 3.7), Vector3(0, 1.36, 0.85), glass],
			[Vector3(1.6, 0.6, 0.08), Vector3(0, 1.32, -1.06), glass, Vector3(0.45, 0, 0)], [Vector3(1.5, 0.3, 0.1), Vector3(0, 0.72, -2.88), silver], [Vector3(1.94, 0.14, 0.14), Vector3(0, 0.44, -2.9), silver], [Vector3(1.94, 0.14, 0.14), Vector3(0, 0.44, 2.9), silver]]:
		d.add(b[1 - 1], b[1], b[2], b[3] if b.size() > 3 else Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.92, 0.35, 2.6]:
			d.add(Vector3(0.09, 0.68, 0.12), Vector3(side * 0.85, 1.36, z), black)
		for z: float in [-1.75, 1.95]:
			d.add(Vector3(0.24, 0.72, 0.72), Vector3(side * 0.88, 0.36, z), d.paint("0a0a0a"))
			d.add(Vector3(0.26, 0.3, 0.3), Vector3(side * 0.88, 0.36, z), silver)
		for k in 5: # curtains
			d.add(Vector3(0.03, 0.56, 0.2), Vector3(side * 0.868, 1.38, 0.62 + k * 0.42), d.paint(["8e8a80", "7a766c"][k % 2]))
	Arena.batch(on, d.boxes)
	roof = Node3D.new()
	roof.position = Vector3(0, 1.72, 0.85)
	on.add_child(roof)
	var top: RefCounted = arena.Dressing.new({}, 13)
	top.add(Vector3(1.78, 0.12, 3.86), Vector3.ZERO, black)
	top.add(Vector3(1.5, 0.08, 3.4), Vector3(0, 0.09, 0), black)
	for side: float in [-1.0, 1.0]:
		top.add(Vector3(0.05, 0.05, 3.0), Vector3(side * 0.68, 0.18, 0), silver)
	Arena.batch(roof, top.boxes)
	for side: float in [-1.0, 1.0]:
		for z: float in [-2.92, 2.92]:
			var lamp := Arena.mesh_box(Vector3(0.3, 0.17, 0.07), Arena.glow(Color("fff0c0") if z < 0 else Color("ff2a10"), 3.0), Vector3(side * 0.68, 0.78, z))
			lamp.hide()
			on.add_child(lamp)
			lights.append(lamp)

# --- Who lies there ---

static func on_fence(degrees: float) -> Vector3:
	var a := deg_to_rad(degrees)
	return Vector3(sin(a) * RING, DEEP + TALL - 0.1, 0.4 - cos(a) * RING)

# Where that place is, and how the place is turned.
func spot(p: int) -> Transform3D:
	var place: Array = PLACES[p]
	var turn := Basis(Vector3.UP, place[1])
	if place[0] is float:
		return Transform3D(Basis(Vector3.UP, -deg_to_rad(place[0])) * turn, on_fence(place[0]))
	if place[0] is String:
		return car.transform * Transform3D(turn, {bonnet = Vector3(0.12, 1.0, -2.78), top = Vector3(-0.1, 1.98, 0.1), back = Vector3(0.2, 1.98, 1.9)}[place[0]])
	return Transform3D(turn, place[0])

# You're down here. how: pause or death.
func open(how: String) -> void:
	show()
	for k: int in ASIDE:
		grave.leaners[k].zombie.visible = how == "menu" or arena.debt.lying.size() < ASIDE[k]
	if how == "menu":
		eyes.multimesh.visible_instance_count = 0
		for p: int in there.keys():
			away(p)
		return
	var all: Array = arena.debt.lying.slice(-PLACES.size())
	all.reverse() # the last bodies nearest to the player
	for p: int in there.keys():
		if not all.any(func(r: Dictionary) -> bool: return r.tag == there[p][0].tag):
			away(p)
	for o in due:
		if o[3]:
			o[3].queue_free()
	due = []
	var free := range(PLACES.size()).filter(func(p: int) -> bool: return not there.has(p))
	for r: Dictionary in all:
		if free and not there.values().any(func(t: Array) -> bool: return t[0].tag == r.tag):
			due.append([free.pop_front(), r, 0.0, null, Vector3.ZERO])
	if how != "death":
		return
	for p in LATE.size(): # the last two aren't down yet
		if there.has(p):
			there[p][1].hide()
			due.append([p, there[p][0], 0.0, there[p][1], Vector3.ZERO])
			there.erase(p)
	for o: Array in due:
		if o[0] < LATE.size():
			var at := spot(o[0]).origin
			o[2] = grave.FALLS[1] + LATE[o[0]] + DOWN
			o[4] = Vector3(at.x * 0.6 + [1.5, 5.0][o[0]], HIGH, at.z - 24)

func away(p: int) -> void:
	there[p][1].queue_free()
	there.erase(p)

func shut() -> void:
	hide()

func run(delta: float) -> void:
	clock += delta
	blinks -= delta
	for k in lights.size():
		lights[k].visible = blinks > 0 and fmod(clock + 0.13 * k, 0.56) < 0.3
	roof.scale.y = lerpf(roof.scale.y, 1.0, 1 - exp(-delta * 9))
	roof.position.y = lerpf(roof.position.y, 1.72 - 0.16 * dented, 1 - exp(-delta * 14))
	for k in lamps.size():
		lamps[k].visible = arena.loaded # until then warmup.gd draws everything with other lights
		lamps[k].light_energy = 4.5 * (1 + 0.08 * sin(clock * 11 + k * 4) + 0.06 * sin(clock * 5.3)) * (0.25 if k == 0 and sin(clock * 0.8) + sin(clock * 9.1) > 1.75 else 1.0)
	climb()
	var built := false
	for o: Array in due.duplicate():
		if o[2] > 0:
			o[2] -= delta
			if not o[3]:
				if not built:
					o[3] = body(o[1])
					o[3].hide()
					built = true
				continue
			if o[2] < DOWN:
				come_down(o)
		elif not built:
			built = true
			var e: Node3D = o[3] if o[3] else body(o[1])
			due.erase(o)
			put(e, o)

func body(r: Dictionary) -> Node3D:
	var e: Node3D = arena.debt.build(r, self)
	e.process_mode = PROCESS_MODE_DISABLED
	e.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF # the body comes down in every frame (notes/glide.md)
	return e

func come_down(o: Array) -> void:
	var e: Node3D = o[3]
	e.show()
	var to := spot(o[0]).origin
	var u := 1 - maxf(o[2], 0) / DOWN
	var at: Vector3 = o[4].lerp(to, u)
	at.y = lerpf(o[4].y, to.y, pow(u, 1.6))
	e.transform = Transform3D(Basis.from_euler(Vector3(clock * 6.3, PLACES[o[0]][1], clock * 3.1)), at)
	for k in 2:
		e.turn(3 + k * 2, 1.9 + sin(clock * 17 + k * 2) * 1.0, 0, (k * 2 - 1) * 1.1, 0.4)
		e.turn(2 + k * 2, sin(clock * 14 + k * 3) * 0.9, 0, (k * 2 - 1) * 0.4, 0.4)
	if o[2] <= 0: # the body has landed
		due.erase(o)
		put(e, o)
		var near: bool = o[0] == 0
		grave.shock = maxf(grave.shock, 1.4 if near else 0.8)
		grave.crumble(46 if near else 16, 1.5 if near else 0.8)
		grave.noise("grave_lip" if near else "hearse_roof")
		if not near:
			grave.noise("horn_dies")
		if o[0] == 1:
			blinks = 7.0
			dented = 1.0
			roof.scale.y = 0.4

func put(e: Node3D, o: Array) -> void:
	e.show()
	var place: Array = PLACES[o[0]]
	there[o[0]] = [o[1], e]
	e.transform = spot(o[0]) * Transform3D(Basis(Vector3.UP, (hash(o[1].tag) % 40 - 20) / 100.0), Vector3.ZERO)
	for eye: Node3D in e.eyes:
		eye.hide()
	for again in 6: # `lies_` bends every joint only part of the way each time
		call("lies_" + place[2], e, hash(o[1].tag))
	keeps_off(e)
	bleed(e, place)

# No dead body hides a word in the menu, ever (the user: a head hung before PLAY). A body with a part before the writing is moved away from the grave until every letter is free.
func keeps_off(e: Node3D) -> void:
	for again in 24:
		var hides := false
		for piece: Dictionary in e.pieces:
			if piece.has("gone") or not piece.mesh.mesh:
				continue
			var box: AABB = piece.mesh.get_aabb()
			hides = hides or grave.hides_words(grave.global_transform.affine_inverse() * piece.mesh.global_transform * Transform3D(Basis(), box.get_center()), box.size, 0.24) # the eyes move with the mouse
		if not hides:
			return
		e.position += (e.position * Vector3(1, 0, 1)).normalized() * 0.12
	e.hide()

# Folded over something narrow, belly down: a fence, a branch, a stone.
func lies_over(e: Node3D, odd: int) -> void:
	var s := odd % 7 / 7.0 - 0.5
	e.pieces[e.HIPS].node.position = Vector3(0, 0.12, 0.1)
	e.turn(e.HIPS, -1.5, 0, s * 0.3, 1)
	e.turn(0, -0.95, s * 0.5, s * 0.3, 1)
	e.turn(1, -0.35, s, s * 0.8, 1)
	for k in 2:
		var side := k * 2 - 1.0
		e.reach(3 + k * 2, Vector3(side * (0.28 + 0.1 * s), -1.05 + 0.1 * side * s, -0.5 - 0.1 * side * s), Vector3(side, 0, -0.6), 1)
		e.reach(2 + k * 2, Vector3(side * (0.13 + 0.08 * absf(s)), -0.52 + 0.12 * side * s, 0.34), Vector3(side * 0.3, 0, -1), 1)

# By one foot, head down.
func lies_hung(e: Node3D, odd: int) -> void:
	var s := odd % 9 / 9.0 - 0.5
	e.pieces[e.HIPS].node.position = Vector3(0, -0.68, 0)
	e.turn(e.HIPS, PI - 0.1, s, s * 0.3, 1)
	e.turn(0, 0.25 + s * 0.3, s * 0.4, 0, 1)
	e.turn(1, 0.5, s * 1.4, s, 1)
	e.reach(2, Vector3(0.05, 0.0, 0.0), Vector3(0, 0, -1), 1)
	e.reach(4, Vector3(-0.42, -0.5, 0.35 + s * 0.2), Vector3(-1, 0.3, 0), 1)
	for k in 2:
		var side := k * 2 - 1.0
		e.reach(3 + k * 2, Vector3(side * (0.3 + 0.12 * s), -1.95 + 0.1 * s * side, 0.1 * side), Vector3(side, 0, 0.4), 1)

# A body lying face up on something flat, with an arm and the head over the side.
func lies_roof(e: Node3D, odd: int) -> void:
	var s := odd % 11 / 11.0 - 0.5
	e.pieces[e.HIPS].node.position = Vector3(0, 0.02, 0.05)
	e.turn(e.HIPS, 1.5, 0, s * 0.3, 1)
	e.turn(0, 0.12, s * 0.3, s * 0.3, 1)
	e.turn(1, 0.55, s, s * 1.5, 1)
	e.reach(3, Vector3(-0.8, -0.25, 0.75), Vector3(-0.4, 1, 0), 1)
	e.reach(5, Vector3(0.75, 0.0, 0.5 + s * 0.4), Vector3(1, 0.5, 0), 1)
	e.reach(2, Vector3(-0.3, -0.02, -0.65), Vector3(-0.4, 1, 0), 1)
	e.reach(4, Vector3(0.45, -0.1, -0.4 + s * 0.2), Vector3(0.8, 0.8, 0), 1)

# A body on the edge of the player's grave, face down, with the head and an arm hanging in. The body looks at the player.
func lies_rim(e: Node3D, odd: int) -> void:
	var s := odd % 11 / 11.0 - 0.5
	e.rotation.y = PI + 0.32
	e.pieces[e.HIPS].node.position = Vector3(0, 0.05, 0.42)
	e.turn(e.HIPS, -1.5, 0, s * 0.2, 1)
	e.turn(0, -0.25, s * 0.2, -0.15, 1)
	var head: Node3D = e.pieces[1].node
	var to_you: Vector3 = head.get_parent().global_transform.affine_inverse() * grave.eye.global_position - head.position
	head.quaternion = (Basis.looking_at(to_you, Vector3.UP) * Basis.from_euler(Vector3(0, 0, 0.9 + s))).get_rotation_quaternion()
	e.reach(3, Vector3(-0.3, -0.62, -0.42), Vector3(-1, 0.3, 0), 1)
	e.reach(5, Vector3(0.62, -0.04, -0.3), Vector3(1, 0.6, 0.4), 1)
	e.reach(2, Vector3(-0.2, -0.02, 1.2), Vector3(-0.6, 0.6, 0), 1)
	e.reach(4, Vector3(0.45, 0.0, 1.0), Vector3(1, 0.6, 0), 1)

# What runs down from there.
func bleed(e: Node3D, place: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(place)
	for k in 3:
		var long := rng.randf_range(0.25, 0.8)
		var at := Vector3(rng.randf_range(-0.25, 0.25), -long / 2 - 0.05, rng.randf_range(-0.06, 0.06))
		var run := Arena.mesh_box(Vector3(0.05, long, 0.03), Arena.matte(Color("4c0606")), at)
		run.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.add_child(run)

# --- And who climbs ---

# On the side of the tower that you see from down here: pairs of eyes, a little higher every time you look.
func climb() -> void:
	var on: Array = arena.debt.climbing.filter(func(r: Dictionary) -> bool: return r.state == "climbs")
	eyes.multimesh.visible_instance_count = on.size() * 2
	if not on:
		return
	var n: int = maxi(arena.wave, 1)
	var plan: Dictionary = arena.Floors.generate(arena.tower_seed, n)
	var top: float = Arena.floor_y(n)
	for i in on.size():
		var r: Dictionary = on[i]
		var column: int = [6, 9, 12, 7, 11, 8, 10][i % 7]
		var front := 0 # the wall nearest to you, there
		while plan.get(Vector2i(column, front - 1), " ") != " " and front > -40:
			front -= 1
		while plan.get(Vector2i(column, front), " ") == " " and front < 20:
			front += 1
		var down: float = 6.0 + arena.debt.DEEP[mini(arena.debt.left, 5)] * 1.2 + i * 3.1 - fmod(clock * 0.5, 1.6) + 1.6
		var at: Vector3 = to_local(Vector3((column + 0.5 + (hash(r.tag) % 10 - 5) * 0.08) * Arena.CELL, top - down, front * Arena.CELL - 0.55))
		var sway := sin(clock * 2.1 + i) * 0.25
		for k in 2:
			eyes.multimesh.set_instance_transform(i * 2 + k, Transform3D(Basis.from_scale(Vector3(0.42, 0.26, 0.2)), at + Vector3((k * 2 - 1) * 0.42 + sway, sway * 0.3, 0)))
