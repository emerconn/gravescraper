extends "res://game/job.gd"
# THE PLANT, the objective of the greenhouse: a huge plant with four heads stands in the middle of the floor and eats the dead. A dead body near the plant is picked up, swallowed and heals all
# heads, and after a meal the head hangs open. Shots do nearly nothing to a shut head and everything to an open head. A gas bottle, a warhead or a floater in the mouth blows the head up
# from inside (`bad`). Gas bottles stand at two heaters, so every player has something bad to feed. Living enemies and players too near get bitten.
# The machine that leads decides what each head does (`mood`), and every machine moves the heads and the bodies in the jaws alone.

const Strand := preload("res://game/strand.gd")
const HEADS := 4
const TOUGH := 210.0 # damage that an open head stands on floor 1
const SHUT := 0.15 # share of the damage that gets through to a shut head
const MEAL := 0.3 # health that each head gets back from a meal
const FAR := 6.0 # metres from the plant to a body that the plant can reach,
const NEAR := 3.5 # to a living enemy,
const BITES := 3.1 # and to a player
const SWELLS := 2.2 # seconds from the last head to the burst
const BOTTLE := 7000 # number of the first gas bottle (loose.gd)
enum {RESTS, GAPES, REACHES, SNAPS, LIFTS, GULPS, PANTS, DEAD}
const LASTS := [0.0, 3.2, 0.8, 0.75, 1.3, 1.1, 4.5, 0.0] # seconds
const OPEN := [GAPES, REACHES, SNAPS, PANTS]

var at := Vector3.ZERO # the middle of the plant, on the floor
var hp: Array[float] = [1.0, 1.0, 1.0, 1.0]
var mood: Array[int] = [0, 0, 0, 0]
var t: Array[float] = [0.0, 0.0, 0.0, 0.0]
var goal: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO] # what a head reaches for, seen from the plant
var waits: Array[float] = [2.0, 4.0, 6.0, 8.0] # until a resting head does something
var prey := [null, null, null, null]
var bad: Array[bool] = [false, false, false, false]
var by_hand: Array[bool] = [false, false, false, false] # the player has fed the head
var eaten := 0
var gone: Array[bool] = [false, false, false, false] # the heads that this machine has shown dying
var was: Array[int] = [0, 0, 0, 0]
var homes: Array[Vector3] = []
var pos: Array[Vector3] = []
var heads: Array[Node3D] = []
var jaws := [] # for each head: [upper, lower, the light in the throat]
var hulls: Array[StaticBody3D] = []
var stems: Strand
var belly: Node3D
var glows: Material
var lamp: OmniLight3D
var bottles: Array[Vector3] = []
var fat := 0.0 # how full the belly is after a meal
var fed := 0.0 # seconds that the line still speaks of the meal
var burst := false
var inside := false # an explosion in the plant, which must not count twice

func builds(plan: Dictionary, taken: Dictionary, b: Arena.Mason.Site) -> void:
	var middle: Vector2i = Floors.area(arena.tower_seed, number).get_center()
	var free := plan.keys().filter(func(c: Vector2i) -> bool:
		return plan[c] == "." and c not in taken and not Floors.kept_clear(c, number) and range(9).all(func(k: int) -> bool: return plan.get(c + Vector2i(k % 3 - 1, k / 3 - 1), " ") in ".SP"))
	free.sort_custom(func(one: Vector2i, other: Vector2i) -> bool: return (one - middle).length_squared() < (other - middle).length_squared())
	var cell: Vector2i = free[0] if free else places(plan, taken, 1)[0]
	taken[cell] = Vector2i.ZERO
	for way: Vector2i in Floors.WAYS:
		taken[cell + way] = Vector2i.ZERO
	solid.append(cell)
	at = arena.cell_center(cell.x, cell.y)
	if b.tired(): await b.go
	plant()
	if b.tired(): await b.go
	for spot in places(plan, taken, 2, true):
		heater(spot, plan)

func meat(color: String, more := {}) -> Material:
	return Arena.Paint.thing("gut", Color(color), 0.0, 0.36, {edge = 0.0, stands = 0.0}.merged(more))

func plant() -> void:
	var root := Node3D.new()
	root.position = at
	add_child(root)
	var d := Arena.Dressing.new({}, rng.randi())
	var greens := [meat("4f7034"), meat("3c5a2c"), meat("6f8a3c")]
	var mauve := [meat("a8507c"), meat("8a3c68"), meat("c47a98")]
	d.add(Vector3(2.5, 0.1, 2.5), Vector3.UP * 0.04, d.paint("2c1f14"), Vector3(0, 0.4, 0)) # the earth of the planter that the plant has burst
	d.add(Vector3(2.2, 0.16, 2.2), Vector3.UP * 0.06, d.paint("35271a"), Vector3(0, 1.1, 0))
	for k in 9:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 9 + rng.randf_range(-0.2, 0.2))
		d.add(Vector3(rng.randf_range(0.4, 0.8), rng.randf_range(0.25, 0.45), 0.13), way * rng.randf_range(1.25, 1.5) + Vector3.UP * 0.12, d.paint(["7a7c70", "6a6c62"][k % 2]), Vector3(rng.randf_range(-1.2, -0.5), atan2(way.x, way.z), 0))
	for k in 8: # leaves as long as a man, flat on the floor
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 8 + rng.randf_range(-0.2, 0.2))
		var turn := atan2(-way.x, -way.z)
		for n in 5:
			var wide: float = [0.4, 0.72, 0.86, 0.66, 0.3][n]
			d.add(Vector3(wide, 0.05, 0.46), way * (1.0 + n * 0.4) + Vector3.UP * (0.3 - n * 0.055), greens[(k + n) % 3], Vector3(0.12, turn, 0))
			d.add(Vector3(0.08, 0.08, 0.46), way * (1.0 + n * 0.4) + Vector3.UP * (0.32 - n * 0.055), mauve[0], Vector3(0.12, turn, 0))
	for k in 9: # bones of the last meals
		var way := Vector3.FORWARD.rotated(Vector3.UP, k * 2.399)
		d.add(Vector3(0.07, 0.07, rng.randf_range(0.25, 0.45)), way * rng.randf_range(1.3, 2.0) + Vector3.UP * 0.26, d.paint("c2b492"), Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * 3, 0))
	d.skull(Vector3(0.95, 0.3, 1.1), Vector3(0.2, 0.6, 0.3))
	Arena.batch(root, d.boxes)
	glows = Arena.glow(Color("ff9c38"), 1.0).duplicate()
	var sack := Node3D.new() # the belly, which swells with every meal
	for ring: Array in [[1.25, 0.5, 0.3, 0], [1.62, 0.6, 0.72, 1], [1.5, 0.5, 1.15, 2], [1.1, 0.4, 1.5, 0], [0.8, 0.3, 1.74, 1]]:
		for turn: float in [0.0, PI / 4]:
			var m := Arena.mesh_box(Vector3(ring[0], ring[1], ring[0]), mauve[ring[3]] if turn else greens[ring[3]], Vector3.UP * ring[2])
			m.rotation.y = turn
			sack.add_child(m)
	for k in 16: # boils, so that the belly is no tower of boxes
		var way := Vector3.FORWARD.rotated(Vector3.UP, k * 2.399)
		var big := rng.randf_range(0.3, 0.6)
		var m := Arena.mesh_box(Vector3.ONE * big, [mauve[k % 3], greens[k % 3]][int(k % 4 == 0)], way * (0.86 - 0.3 * k / 16.0) + Vector3.UP * (0.35 + 1.3 * k / 16.0))
		m.rotation = Vector3(k, k * 1.7, k * 0.6)
		sack.add_child(m)
	for k in 10: # veins with light in the veins
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 10)
		var m := Arena.mesh_box(Vector3(0.07, rng.randf_range(0.5, 0.95), 0.07), glows, way * 0.95 + Vector3.UP * 0.85)
		m.rotation = Vector3(rng.randf_range(-0.2, 0.2), atan2(way.x, way.z), rng.randf_range(-0.5, 0.5))
		sack.add_child(m)
	belly = Arena.merge(sack)
	sack.remove_child(belly)
	sack.free()
	belly.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(belly)
	Arena.hard(root, [[Vector3.UP * 0.9, Vector3(1.6, 1.8, 1.6)]])
	stems = Strand.new(HEADS, meat("5f8038"), 0.34, 0.62, AABB(Vector3(-8, -1, -8), Vector3(16, 6, 16)))
	root.add_child(stems)
	var shapes := [jaw(true, mauve, greens), jaw(false, mauve, greens)]
	for i in HEADS:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / HEADS + 0.4)
		homes.append(way * rng.randf_range(1.3, 1.6) + Vector3.UP * (2.35 + 0.4 * (i % 2)))
		pos.append(homes[i])
		var head := Node3D.new()
		head.position = homes[i]
		root.add_child(head)
		heads.append(head)
		var mine: Array[MeshInstance3D] = []
		for shape: Mesh in shapes:
			mine.append(Arena.shown(shape, null))
			mine[-1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			head.add_child(mine[-1])
		mine.append(Arena.mesh_box(Vector3(0.44, 0.36, 0.1), glows, Vector3(0, 0, -0.1)))
		head.add_child(mine[-1])
		jaws.append(mine)
		hulls.append(soft(head, [[Vector3(0, 0, -0.45), Vector3(0.95, 0.85, 1.15)]]))
		hulls[i].set_meta("head", i)
	lamp = Arena.lamp_of(Color("ffc8a0"), 7.5, 1.8, Vector3(0, 2.4, 0))
	root.add_child(lamp)

# Half a head: a shell like a leaf that has grown thick, wet flesh inside, and teeth that close past the teeth of the other half. The hinge is at zero, and the mouth opens to -z.
func jaw(up: bool, mauve: Array, greens: Array) -> Mesh:
	var s := 1.0 if up else -1.0
	var root := Node3D.new()
	var bone: Material = Arena.Paint.thing("worn", Color("ded2ae"), 0.0, 0.5, {edge = 0.0, stands = 0.0})
	for box: Array in [[Vector3(0.8, 0.22, 0.56), Vector3(0, 0.2, -0.28), mauve[0]], [Vector3(0.66, 0.18, 0.4), Vector3(0, 0.17, -0.72), mauve[1]], [Vector3(0.42, 0.14, 0.2), Vector3(0, 0.13, -0.98), mauve[2]], [Vector3(0.28, 0.14, 0.86), Vector3(0, 0.31, -0.44), greens[1]],
			[Vector3(0.62, 0.05, 0.84), Vector3(0, 0.07, -0.5), meat("c07a80")], [Vector3(0.9, 0.09, 0.5), Vector3(0, 0.09, -0.3), greens[0]], [Vector3(0.74, 0.08, 0.36), Vector3(0, 0.08, -0.74), greens[2]], [Vector3(0.5, 0.3, 0.3), Vector3(0, 0.14, 0.06), greens[1]]]:
		root.add_child(Arena.mesh_box(box[0], box[2], box[1] * Vector3(1, s, 1)))
	for k in 13: # teeth along the whole rim
		var u := k / 12.0 * 2 - 1
		var long := 0.3 - 0.1 * absf(u) + 0.05 * float(k % 2 == int(up))
		var tooth := Arena.mesh_box(Vector3(0.055, long, 0.055), bone, Vector3(signf(u) * minf(absf(u) * 0.8, 0.4), s * (0.06 - long / 2), -1.04 + maxf(absf(u) - 0.45, 0) * 1.45))
		tooth.rotation = Vector3(s * 0.25, 0, -s * u * 0.25)
		root.add_child(tooth)
	if not up:
		for k in 3: # the tongue
			root.add_child(Arena.mesh_box(Vector3(0.2 - 0.04 * k, 0.07, 0.3), meat("d08a8e"), Vector3(0, -0.02 + 0.03 * k, -0.3 - 0.24 * k)))
	var whole := Arena.merge(root)
	var mesh := whole.mesh
	root.free()
	return mesh

# A gas heater, with two bottles beside the heater.
func heater(cell: Vector2i, plan: Dictionary) -> void:
	var wall := wall_by(plan, cell)
	var back := Vector3(wall.x, 0, wall.y) if wall else Vector3.FORWARD
	var root := Node3D.new()
	root.position = arena.cell_center(cell.x, cell.y) + back * 0.62
	root.rotation.y = atan2(-back.x, -back.z)
	add_child(root)
	var d := Arena.Dressing.new({}, rng.randi())
	d.add(Vector3(1.7, 0.06, 0.56), Vector3.UP * 0.03, d.paint("5a4a34"))
	d.add(Vector3(0.5, 0.62, 0.3), Vector3(0, 0.37, -0.06), d.paint("8a3a22", 0.4))
	d.add(Vector3(0.4, 0.34, 0.02), Vector3(0, 0.42, 0.1), d.lit("ff7020", 2.2))
	for k in 4:
		d.add(Vector3(0.44, 0.02, 0.03), Vector3(0, 0.3 + k * 0.08, 0.125), d.paint("26282c", 0.6))
	d.add(Vector3(0.36, 0.03, 0.03), Vector3(0.38, 0.5, -0.1), d.paint("c8501a"))
	Arena.batch(root, d.boxes)
	Arena.hard(root, [[Vector3(0, 0.35, -0.06), Vector3(0.5, 0.7, 0.3)]])
	root.add_child(Arena.lamp_of(Color("ff8030"), 3.6, 1.0, Vector3(0, 0.6, 0.6)))
	for x: float in [-0.58, 0.58]:
		bottles.append(root.position + Basis(Vector3.UP, root.rotation.y) * Vector3(x, 0.06, 0))

func begins() -> void:
	var half: float = arena.Loose.size_of("propane").y / 2
	for k in bottles.size():
		var b: RigidBody3D = arena.loose.made("propane")
		b.freeze = true
		b.set_meta("number", BOTTLE + k)
		b.position = bottles[k] + Vector3.UP * half
		add_child(b)
		arena.loose.things[BOTTLE + k] = b

# --- What the player reads ---

func alive() -> int:
	return hp.filter(func(much: float) -> bool: return much > 0).size()

func line() -> String:
	return "THE PLANT HAS EATEN, AND HEALS. KEEP THE DEAD AWAY" if fed > 0 else "KILL THE PLANT  %d OF %d HEADS DEAD" % [HEADS - alive(), HEADS]

func share() -> float:
	return 1.0 - (hp[0] + hp[1] + hp[2] + hp[3]) / HEADS

func next_place() -> Variant:
	return [to_global(at) + Vector3.UP * 2.6, "PLANT", 7.0]

# --- What hurts the plant ---

func mouth(i: int) -> Vector3:
	return heads[i].global_transform * Vector3(0, 0, -0.45)

func shot(what: Node, there: Vector3, damage: float, dir: Vector3) -> void:
	var i: int = what.get_meta("head", -1)
	if i < 0 or hp[i] <= 0:
		return
	var soft_now: bool = mood[i] in OPEN
	arena.hud.hit_marker(soft_now)
	if soft_now:
		arena.spray(there, (Vector3.UP * 0.4 - dir).normalized(), clampf(0.4 + damage / 130.0, 0.5, 1.6))
		arena.play("worm_flank", there, randf_range(1.0, 1.3))
	else: # the shell only splinters
		arena.burst(there, Color("6f8a3c"), 8, 0.05)
		arena.play("wood_bite", there, 1.3, -5)
	acts(["hit", i, minf(damage, 3000.0)])

func blasted(there: Vector3, reach: float, damage: int) -> void:
	if inside:
		return
	for i in HEADS:
		if hp[i] > 0 and mouth(i).distance_to(there) < reach + 0.5:
			acts(["hit", i, minf(damage, 3000.0)])
		elif hp[i] > 0 and (to_global(at) + Vector3.UP).distance_to(there) < reach + 0.8:
			acts(["hit", i, minf(damage * 0.4, 3000.0)])

func struck(reach: float, cuts: bool) -> void:
	for i in HEADS:
		var off: Vector3 = mouth(i) - arena.player.camera.global_position
		if hp[i] > 0 and off.length() < reach + 0.4 and off.normalized().dot(-arena.player.camera.global_basis.z) > 0.5:
			arena.hud.hit_marker(mood[i] in OPEN)
			arena.play("squelch", mouth(i), 0.8)
			arena.spray(mouth(i), arena.player.basis.x + Vector3.UP * 0.5, 1.2)
			acts(["hit", i, 420.0 if cuts else 90.0])
			return

func does(v: Array) -> void:
	if v.size() < 2 or not v[0] is String or not v[1] is int or v[1] not in range(HEADS) or hp[v[1]] <= 0:
		return
	if v[0] == "fed":
		turns(v[1], GULPS)
		bad[v[1]] = true
		by_hand[v[1]] = true
	elif v[0] == "hit" and v.size() == 3 and v[2] is float:
		hurts(v[1], clampf(v[2], 0, 3000) * (1.0 if mood[v[1]] in OPEN else SHUT) / (TOUGH * sqrt(Arena.Enemy.toughness(number))))

func hurts(i: int, much: float) -> void:
	hp[i] = maxf(hp[i] - much, 0)
	if hp[i] == 0:
		turns(i, DEAD)

# --- What the heads do ---

func turns(i: int, now: int) -> void:
	mood[i] = now
	t[i] = 0.0
	if now == RESTS:
		waits[i] = randf_range(2.5, 5.5)
		prey[i] = null

func runs(delta: float) -> void:
	fed -= delta
	for i in HEADS:
		t[i] += delta
		if leads() and mood[i] != DEAD:
			decides(i)
		if mood[i] != was[i]:
			begins_to(i, mood[i])
			was[i] = mood[i]
		carries(i)
	swallows_things()
	shows(delta)
	if leads() and alive() == 0:
		finish()

func decides(i: int) -> void:
	if mood[i] == RESTS:
		if t[i] < 0.8 or Engine.get_physics_frames() % 20 != i * 5:
			return
		if finds(i):
			turns(i, REACHES)
			return
		for who: Node3D in people():
			if ((who.global_position - to_global(at)) * Vector3(1, 0, 1)).length() < BITES and mood.count(SNAPS) == 0:
				goal[i] = who.global_position + Vector3.UP * 1.3 - to_global(at)
				turns(i, SNAPS)
				return
		if t[i] > waits[i]:
			turns(i, GAPES)
		return
	if mood[i] == REACHES and is_instance_valid(prey[i]):
		goal[i] = place_of(prey[i]) - to_global(at)
	if t[i] < LASTS[mood[i]]:
		return
	match mood[i]:
		REACHES: turns(i, LIFTS if bites(i) else GAPES)
		LIFTS: turns(i, GULPS)
		GULPS:
			digests(i)
			if hp[i] > 0:
				turns(i, PANTS)
		_: turns(i, RESTS)

static func place_of(e: Node3D) -> Vector3:
	return e.parts[0].global_position if e.parts and is_instance_valid(e.parts[0]) else e.global_position + Vector3.UP

# The next meal: first the dead, then an enemy who walks by too near.
func finds(i: int) -> bool:
	var best: Variant = null
	var least := FAR
	for e: Node3D in get_tree().get_nodes_in_group("bodies") + arena.near(to_global(at), NEAR):
		if e in prey or e.boss or e.giant or e.kind in ["brute", "crow"] or e.kind == "floater" and e.health > 0 or e.brings and e.health > 0 or not arena.is_ours(e) or e.rising > 0 or e.health <= 0 and not e.parts or arena.player.holds.keeps(e):
			continue
		var far := ((place_of(e) - to_global(at)) * Vector3(1, 0, 1)).length() + (1.5 if e.health > 0 else 0.0)
		if far < least and place_of(e).y > to_global(at).y - 0.5:
			least = far
			best = e
	prey[i] = best
	return best != null

func bites(i: int) -> bool:
	var e: Variant = prey[i]
	if not is_instance_valid(e) or e.is_queued_for_deletion() or place_of(e).distance_to(mouth(i)) > 2.2:
		return false
	bad[i] = e.kind == "floater" or e.gear != null and e.gear.what == "bomb" and e.gear.still_worn()
	if e.health > 0:
		e.points = 0 # the plant has made the kill
		e.limp()
		arena.slay(e)
	return true

# The body hangs in the jaws, and then goes down. On every machine: friends take the body that lies where the head has bitten.
func carries(i: int) -> void:
	if mood[i] not in [LIFTS, GULPS]:
		return
	if mood[i] == LIFTS and prey[i] == null and not leads():
		for e: Node3D in get_tree().get_nodes_in_group("bodies"):
			if e.parts and place_of(e).distance_to(to_global(at) + goal[i]) < 1.8:
				prey[i] = e
				break
	var e: Variant = prey[i]
	if not is_instance_valid(e) or e.is_queued_for_deletion() or not e.parts or not is_instance_valid(e.parts[0]):
		return
	if mood[i] == LIFTS:
		var fast: Vector3 = ((mouth(i) - e.parts[0].global_position) * 9.0).limit_length(14)
		for b: Variant in e.parts:
			if is_instance_valid(b):
				b.sleeping = false
				b.linear_velocity = fast
		if Engine.get_physics_frames() % 14 == 0:
			arena.only_here(arena.spray.bind(mouth(i), Vector3(randfn(0, 0.5), -1, randfn(0, 0.5)).normalized(), 1.0))
	elif t[i] > 0.15:
		arena.only_here(func() -> void:
			for k in 3:
				arena.spray(mouth(i), Vector3(randfn(0, 1), 0.4, randfn(0, 1)).normalized(), 2.0))
		e.remove_from_group("bodies")
		Arena.rid(e)
		prey[i] = null

func digests(i: int) -> void:
	if bad[i]:
		bad[i] = false
		for k in HEADS: # what the plant has picked up alone hurts less than what the player has fed the plant, or the plant would die while the player looks on
			if k != i and hp[k] > 0:
				hurts(k, 0.35 if by_hand[i] else 0.1)
		hurts(i, 1.0 if by_hand[i] else 0.4)
		by_hand[i] = false
		inside = true # the heads have paid for this explosion already
		arena.blast(to_global(at) + Vector3.UP * 2.2, 4.0, int(150 * sqrt(Arena.Enemy.toughness(number))))
		inside = false
		return
	eaten += 1
	for k in HEADS:
		if hp[k] > 0:
			hp[k] = minf(hp[k] + MEAL, 1)

# A gas bottle, petrol or a lantern flies into an open mouth, and the mouth shuts.
func swallows_things() -> void:
	for f: Dictionary in arena.loose.flights:
		if not f.mine or not is_instance_valid(f.b) or arena.Loose.about(f.b.get_meta("thing")).get("does") not in ["bursts", "petrol", "oil"]:
			continue
		for i in HEADS:
			if mood[i] in OPEN and hp[i] > 0 and mouth(i).distance_to(f.b.global_position) < 1.1:
				arena.loose.takes(f.b)
				acts(["fed", i])
				return

# Every machine hears and sees what a head begins to do.
func begins_to(i: int, now: int) -> void:
	var here := mouth(i)
	match now:
		GAPES: arena.play("gape_yawn", here, randf_range(0.8, 1.1))
		REACHES: arena.play("worm_gulp", here, 1.3, -3)
		SNAPS: arena.play("organ_cry", here, 1.5, -2)
		LIFTS:
			arena.play("rib_snap", here, 0.8, 4)
			arena.only_here(arena.spray.bind(here, Vector3.UP, 2.2))
		GULPS: arena.play("whole_gulp", here, 1.1, 1)
		PANTS:
			fat = 1.0
			fed = 2.6
			arena.play("full_burp", here, 0.7, 3)
		RESTS:
			if was[i] == SNAPS: # the jaws shut on the player who is still there, and each machine asks only the player at that machine
				var me: Node3D = arena.player
				arena.play("gum_smack", here, 1.0, 2)
				if not me.down and (me.position + Vector3.UP * 1.3).distance_to(to_global(at) + goal[i]) < 1.25:
					me.hurt(22, here)
					me.velocity += ((me.position - to_global(at)) * Vector3(1, 0, 1)).normalized() * 9
					me.rattle(0.8)

# --- How the plant looks ---

func shows(delta: float) -> void:
	fat = move_toward(fat, 0.0, delta * 0.12)
	var beat := 0.5 + 0.5 * sin(clock * 2.2)
	belly.scale = Vector3(1, 1, 1) * (1.0 + 0.025 * beat) + Vector3(0.2, 0.06, 0.2) * smoothstep(0, 1, fat)
	glows.emission_energy_multiplier = 0.7 + 0.8 * beat + fat * 0.7
	lamp.light_energy = 1.7 + 0.6 * beat + 0.8 * fat
	for i in HEADS:
		if hp[i] <= 0 and not gone[i]:
			falls(i)
		moves(i, delta)

func moves(i: int, delta: float) -> void:
	var home := homes[i]
	var out := (home * Vector3(1, 0, 1)).normalized()
	var s := clock * 1.3 + i * 1.8
	var to := home + Vector3(sin(s), 0.4 * sin(s * 1.4), cos(s * 0.8)) * 0.22
	var quick := 3.5
	var looks := out
	var me: Vector3 = (arena.player.global_position + Vector3.UP * 1.4) - to_global(at)
	if (me * Vector3(1, 0, 1)).length() < 14:
		looks = me - pos[i]
	var opens := 0.05 + 0.05 * sin(s * 2)
	match mood[i]:
		GAPES:
			to += looks.normalized() * 0.5 + Vector3.DOWN * 0.35
			opens = smoothstep(0, 0.4, t[i]) * (1.0 - smoothstep(2.9, 3.2, t[i])) + 0.06 * sin(clock * 14)
		REACHES, SNAPS:
			var u: float = t[i] / LASTS[mood[i]]
			looks = goal[i] - pos[i]
			to = home - looks.normalized() * 0.4 if u < 0.4 else goal[i] - looks.normalized() * 0.5 # first back, then forward like a snake
			opens = smoothstep(0, 0.35, u) * (1.0 - smoothstep(0.92, 1.0, u))
			quick = 6.0 if u < 0.4 else 16.0
		LIFTS:
			to = out * 1.1 + Vector3.UP * 3.0
			looks = out + Vector3.UP * 0.3
			opens = 0.4
			quick = 3.0
		GULPS:
			to = out * 0.7 + Vector3.UP * 3.0
			looks = out * 0.5 + Vector3.UP * 0.9
			opens = 0.4 * absf(sin(t[i] * 8)) * (1.0 - t[i] / LASTS[GULPS])
		PANTS:
			to = home * Vector3(1.1, 1, 1.1) + Vector3.DOWN * (0.75 + 0.06 * sin(clock * 7))
			opens = 0.75 + 0.2 * sin(clock * 7)
		DEAD:
			to = out * 1.55 + Vector3.UP * 0.2
			quick = 5.0
	pos[i] = pos[i].lerp(to, 1 - exp(-delta * quick))
	pos[i].y = clampf(pos[i].y, 0.15, 3.2)
	if looks.length() > 0.1 and absf(looks.normalized().y) < 0.98:
		heads[i].basis = heads[i].basis.orthonormalized().slerp(Basis.looking_at(looks), 1 - exp(-delta * 8))
	heads[i].position = pos[i]
	jaws[i][0].rotation.x = opens * 0.75
	jaws[i][1].rotation.x = -opens * 0.6
	jaws[i][2].visible = opens > 0.15
	var foot := out * 0.3 + Vector3.UP * 1.6
	var back := heads[i].basis.z * 0.1 if hp[i] > 0 else Vector3.ZERO
	stems.pose(i, foot, foot + Vector3.UP * (1.5 if hp[i] > 0 else 0.9) + out * 0.35, pos[i] + back, 1.0, 1.0 - t[i] / LASTS[GULPS] if mood[i] == GULPS else -1.0)

# A head bursts, and the stem falls to the floor.
func falls(i: int) -> void:
	gone[i] = true
	var here := mouth(i)
	prey[i] = null
	heads[i].hide()
	hulls[i].process_mode = Node.PROCESS_MODE_DISABLED
	arena.play("flesh_burst", here, 0.7, 5)
	arena.play("organ_cry", here, 0.9, 5)
	arena.player.rattle(0.5)
	for k in 2: # both halves fly off
		var half: MeshInstance3D = jaws[i][k]
		var copy := Arena.shown(half.mesh, null)
		var box := half.mesh.get_aabb()
		var b: RigidBody3D = arena.gib_body(copy, half.global_transform, box, Vector3(randfn(0, 2), 3.5, randfn(0, 2)), Arena.matte(Color("8a4a70")))
		copy.material_override = null
		b.mass = 5
	arena.only_here(func() -> void:
		for k in 5:
			arena.spray(here, Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 5) + Vector3.UP * 0.7, 2.6, "sheet")
		var lumps = arena.burst(here, Color("8aa040"), 40, 0.12)
		lumps.fastest = 7
		lumps.life = 1.3)

# --- The end: the belly swells, glows through every vein, and bursts ---

func ends() -> void:
	hp.fill(0.0)
	mood.fill(DEAD)
	shows(0.0)
	arena.play("belly_whine", to_global(at), 0.6, 6)
	arena.play("last_spasm", to_global(at), 0.7, 4)

func after(delta: float) -> void:
	if burst:
		return
	if since > SWELLS:
		bursts()
		return
	var u := since / SWELLS
	for i in HEADS: # the stems lash about without heads
		var out := (homes[i] * Vector3(1, 0, 1)).normalized()
		pos[i] = pos[i].lerp(out * 1.5 + Vector3(sin(since * 15 + i), 0.9 + absf(sin(since * 11 + i * 2)) * 1.4, cos(since * 13 + i)), 1 - exp(-delta * 10))
		stems.pose(i, out * 0.3 + Vector3.UP * 1.6, out * 0.6 + Vector3.UP * 2.8, pos[i])
	belly.scale = Vector3(1, 1, 1) * (1.0 + 0.5 * u * u) + Vector3(sin(since * 40), 0, cos(since * 37)) * 0.05 * u
	glows.emission_energy_multiplier = 2.0 + 7.0 * u
	lamp.light_energy = 1.5 + 6.0 * u
	arena.player.rattle(0.2 + 0.5 * u)
	if Engine.get_physics_frames() % 12 == 0:
		arena.only_here(arena.spray.bind(to_global(at) + Vector3.UP * randf_range(0.8, 1.8), Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) + Vector3.UP * 0.4, 1.4))

func bursts() -> void:
	burst = true
	var here := to_global(at) + Vector3.UP * 1.3
	remains()
	arena.hud.announce("THE PLANT IS DEAD")
	arena.play("last_burst", here, 0.8, 6)
	arena.play("flesh_burst", here, 0.5, 6)
	arena.player.rattle(1.2)
	arena.only_here(func() -> void:
		for k in 12:
			arena.spray(here, Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 12) + Vector3.UP * randf_range(0.2, 1.2), 3.0, "sheet")
		for big: float in [0.1, 0.22]:
			var slime = arena.burst(here, Color("a8c040"), 90, big)
			slime.fastest = 12
			slime.life = 1.6)
	for k in 22: # everything the plant has ever eaten: bones, and lumps of the belly
		var bone := k % 2 == 0
		var size := Vector3(0.08, 0.08, randf_range(0.25, 0.5)) if bone else Vector3.ONE * randf_range(0.15, 0.4)
		var look: Material = Arena.matte(Color("c2b492")) if bone else meat("8a4a70")
		arena.gib_body(Arena.mesh_box(size, look), Transform3D(Basis.from_euler(Vector3(k, k * 2, 0)), here + Vector3(randfn(0, 0.3), randf() * 0.6, randfn(0, 0.3))), AABB(-size / 2, size), Vector3.FORWARD.rotated(Vector3.UP, k * 2.4) * randf_range(2, 8) + Vector3.UP * randf_range(3, 8), look)
	if leads():
		for e: Node3D in arena.near(here, 7.0):
			if e.health > 0 and not e.boss:
				arena.hurl(e, ((e.position - here) * Vector3(1, 0, 1)).normalized() + Vector3.UP * 0.5, 13, 80)

# An empty skin, and no light.
func remains() -> void:
	burst = true
	belly.scale = Vector3(1.15, 0.3, 1.15)
	glows.emission_energy_multiplier = 0.1
	lamp.hide()
	stems.hide()
	for i in HEADS:
		heads[i].hide()
		hulls[i].process_mode = Node.PROCESS_MODE_DISABLED

func shown() -> bool:
	return since > SWELLS + 2.2

func about() -> Array:
	return [Array(hp), Array(mood), Array(t), Array(goal), eaten]

func catch_up(v: Array) -> void:
	if not arena.Coop.fits(v, [TYPE_ARRAY, TYPE_ARRAY, TYPE_ARRAY, TYPE_ARRAY, TYPE_INT]) or range(4).any(func(k: int) -> bool: return v[k].size() != HEADS):
		return
	for i in HEADS:
		if v[0][i] is float and v[1][i] is int and v[2][i] is float and v[3][i] is Vector3 and v[3][i].is_finite():
			hp[i] = clampf(v[0][i], 0, 1)
			mood[i] = clampi(v[1][i], 0, DEAD) if hp[i] > 0 else DEAD
			t[i] = clampf(v[2][i], 0, 20)
			goal[i] = v[3][i].limit_length(9)
	eaten = maxi(v[4], 0)

func is_over() -> void:
	hp.fill(0.0)
	gone.fill(true)
	remains()
