extends "res://game/job.gd"
# THREE ROOTS, the objective of the gardens: three knots of roots have broken through the floor, thick, wet and pulsing. Every shot and every blade shortens an arm, and after a moment of quiet
# the arms grow back. Fire only takes hold of a knot that is cut short, and a wet knot only hisses. So: cut first, then burn. A drum with a fire and torches stands near each knot, so nobody
# depends on a gun with fire (`brand` in loose.gd: F takes a torch, V throws the torch). All fire counts: petrol, explosions, burning enemies, a burning hedge.
# A burning root screams, lashes about and shrivels. After the third root the fire runs through all the roots that lie along the floor.

const Strand := preload("res://game/strand.gd")
const Blaze := preload("res://game/blaze.gd")
const MANY := 3
const ARMS := 7
const TOUGH := 62.0 # damage that one arm stands on floor 1
const CALM := 2.4 # seconds without a wound until the arms grow,
const GROWS := 4.5 # and until the arms are whole again
const DRY := 0.3 # share of the arms that may be left when fire takes hold
const BURNS := 7.5 # seconds that a root burns
const LASH := 2.9 # metres that a burning root reaches
const DEAD := Color("120d0b")

var at: Array[Vector3] = [] # the middle of each knot, on the floor
var drums: Array[Vector3] = []
var left := [] # for each knot: how much of each arm is there, 0 to 1
var calm: Array[float] = [0.0, 0.0, 0.0]
var burnt: Array[float] = [0.0, 0.0, 0.0] # 0: alive, up to 1: ash
var seen := [] # the arms as this machine has shown the arms
var arms: Array[Strand] = []
var homes := [] # for each knot and arm: [foot, bend, tip]
var skins := [] # for each knot: what the arms, the knot and the roots along the floor are made of, which turns black
var saps := [] # for each knot: what glows
var hearts: Array[MeshInstance3D] = [] # the part that pulses
var lamps: Array[OmniLight3D] = []
var hulls: Array[StaticBody3D] = []
var flames: Array = [null, null, null]
var fires: Array[ShaderMaterial] = [] # everything that has to know the time
var runs_along := [] # for each knot: places along the roots on the floor
var hissed := 0.0
var wet := 0.0 # seconds that the line still says what was wrong
var next_cry: Array[float] = [0.0, 0.0, 0.0]

func builds(plan: Dictionary, taken: Dictionary, b: Arena.Mason.Site) -> void:
	for cell in places(plan, taken, MANY):
		if b.tired(): await b.go
		solid.append(cell)
		at.append(arena.cell_center(cell.x, cell.y))
		left.append(range(ARMS).map(func(_k: int) -> float: return 1.0))
		seen.append(left[-1].duplicate())
		knot(at[-1], cell, plan)
	for i in at.size():
		if b.tired(): await b.go
		var near := plan.keys().filter(func(c: Vector2i) -> bool: return plan[c] == "." and c not in taken and not Floors.kept_clear(c, number) and wall_by(plan, c) == Vector2i.ZERO and range(9).all(func(k: int) -> bool: return plan.get(c + Vector2i(k % 3 - 1, k / 3 - 1), " ") in ".SP"))
		if near.is_empty():
			near = plan.keys().filter(func(c: Vector2i) -> bool: return plan[c] == "." and c not in taken and not Floors.kept_clear(c, number))
		near.sort_custom(func(one: Vector2i, other: Vector2i) -> bool: return absf(arena.cell_center(one.x, one.y).distance_to(at[i]) - 5.0) < absf(arena.cell_center(other.x, other.y).distance_to(at[i]) - 5.0))
		taken[near[0]] = Vector2i.ZERO
		solid.append(near[0])
		drums.append(arena.cell_center(near[0].x, near[0].y))
		drum(drums[-1])

# A skin that changes alone, because every knot burns at a different time.
func skin(color: String) -> Material:
	var m: Material = Arena.Paint.thing("gut", Color(color), 0.0, 0.34, {edge = 0.0, stands = 0.0})
	skins[-1].append([m, Color(color)])
	return m

func knot(here: Vector3, cell: Vector2i, plan: Dictionary) -> void:
	skins.append([])
	var root := Node3D.new()
	root.position = here
	add_child(root)
	var bark := [skin("8a5c52"), skin("6a4440"), skin("a07468")]
	var d := Arena.Dressing.new({}, rng.randi())
	for k in 11: # the floor has broken open, and the slabs lean against the knot
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 11 + rng.randf_range(-0.2, 0.2))
		d.add(Vector3(rng.randf_range(0.4, 0.7), 0.12, rng.randf_range(0.35, 0.6)), way * rng.randf_range(0.84, 1.02) + Vector3.UP * rng.randf_range(0.1, 0.17), d.paint(["6d6e66", "5c5d56", "4d5a4c"][k % 3]), Vector3(rng.randf_range(0.35, 0.8), atan2(way.x, way.z) + PI, 0).rotated(Vector3.UP, 0))
	for k in 16:
		d.add(Vector3.ONE * rng.randf_range(0.06, 0.18), Vector3.FORWARD.rotated(Vector3.UP, k * 2.4) * rng.randf_range(1.05, 1.6) + Vector3.UP * 0.03, d.paint(["6d6e66", "2c1f14"][k % 2]), Vector3(rng.randf(), rng.randf() * 3, 0))
	d.add(Vector3(1.9, 0.05, 1.9), Vector3.UP * 0.02, d.paint("1d140e"), Vector3(0, 0.5, 0))
	for k in 9: # roots as thick as a leg come out of the earth, over each other, and go down again
		var turn := k * 2.399 + rng.randf_range(-0.3, 0.3)
		var out := Vector3.FORWARD.rotated(Vector3.UP, turn)
		var side := out.cross(Vector3.UP)
		var high := rng.randf_range(0.45, 0.95)
		var was := out * 0.85
		for u: float in [0.2, 0.4, 0.6, 0.8, 1.0]:
			var now := out * lerpf(0.85, -0.5, u) + side * sin(u * PI) * 0.35 + Vector3.UP * sin(u * PI) * high
			var wide := rng.randf_range(0.24, 0.36)
			d.boxes.append([Transform3D(Basis(Quaternion(Vector3.UP, (now - was).normalized())), (was + now) / 2), Vector3(wide, was.distance_to(now) + wide * 0.5, wide), bark[k % 3]])
			was = now
	var sap: Material = Arena.glow(Color("d0e860"), 1.6).duplicate() # blisters full of sap, which light up with every beat
	skins[-1].append([sap, Color("d0e860")])
	for k in 13:
		var way := Vector3.FORWARD.rotated(Vector3.UP, k * 2.399)
		var big := rng.randf_range(0.07, 0.15)
		var spot := way * rng.randf_range(0.52, 0.66) + Vector3.UP * rng.randf_range(0.3, 0.85)
		d.add(Vector3.ONE * big * 1.6, spot, bark[1], Vector3(k, k * 2, 0))
		d.add(Vector3.ONE * big, spot + (way + Vector3.UP * 0.4) * big * 0.75, sap, Vector3(k, k * 2, 0))
	var along := [here]
	for k in 8: # and run along the floor, thinner and thinner
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 8 + rng.randf_range(-0.3, 0.3))
		var was := way * 0.8
		for n in 9:
			way = way.rotated(Vector3.UP, rng.randf_range(-0.45, 0.45))
			var now := was + way * 0.5
			if plan.get(Floors.WAYS[0] * 0 + arena.cell_at(here + now), " ") not in ".SP":
				break
			var wide := 0.24 - 0.022 * n
			d.boxes.append([Transform3D(Basis(Quaternion(Vector3.FORWARD, way)), (was + now) / 2 + Vector3.UP * wide * 0.22), Vector3(wide, wide * 0.7, 0.56), bark[(k + n) % 3]])
			along.append(here + now)
			was = now
	runs_along.append(along)
	Arena.batch(root, d.boxes)
	var heart := Node3D.new() # the middle pulses, and glows through the gaps
	var glows: Material = Arena.glow(Color("c8f070"), 1.6).duplicate()
	skins[-1].append([glows, Color("c8f070")])
	saps.append([glows, sap])
	for box: Array in [[Vector3(0.72, 0.62, 0.66), Vector3(0, 0.42, 0), bark[2], 0.3], [Vector3(0.5, 0.5, 0.52), Vector3(0.14, 0.72, 0.08), bark[0], 0.9], [Vector3(0.46, 0.34, 0.5), Vector3(-0.2, 0.74, -0.12), bark[1], 1.9],
			[Vector3(0.16, 0.2, 0.7), Vector3(0.26, 0.5, 0), glows, 0.2], [Vector3(0.7, 0.18, 0.14), Vector3(0, 0.6, 0.28), glows, 0.5], [Vector3(0.14, 0.34, 0.66), Vector3(-0.3, 0.44, 0), glows, -0.4], [Vector3(0.1, 0.12, 0.1), Vector3(0.05, 0.99, 0.1), glows, 0.4]]:
		var m := Arena.mesh_box(box[0], box[2], box[1])
		m.rotation.y = box[3]
		heart.add_child(m)
	var whole := Arena.merge(heart)
	heart.remove_child(whole)
	heart.free()
	whole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(whole)
	hearts.append(whole)
	var strand := Strand.new(ARMS, skin("a87a6c"), 0.32, 0.16)
	root.add_child(strand)
	arms.append(strand)
	var mine := []
	var boxes := []
	for k in ARMS:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / ARMS + rng.randf_range(-0.2, 0.2))
		var high := rng.randf_range(1.7, 2.7)
		mine.append([way * 0.34 + Vector3.UP * 0.45, way * rng.randf_range(0.3, 0.7) + Vector3.UP * high, way * rng.randf_range(1.15, 1.7) + Vector3.UP * (rng.randf_range(0.7, 1.5) if k % 2 else rng.randf_range(1.9, 2.6))])
		boxes.append([Strand.along(mine[-1][0], mine[-1][1], mine[-1][2], 0.5), Vector3(0.66, 1.3, 0.66)])
	homes.append(mine)
	Arena.hard(root, [[Vector3(0, 0.45, 0), Vector3(1.35, 0.9, 1.35)]]).set_meta("job", true)
	hulls.append(soft(root, boxes))
	var lamp := Arena.lamp_of(Color("c8f070"), 4.5, 0.8, Vector3(0, 1.5, 0))
	root.add_child(lamp)
	lamps.append(lamp)
	poses(at.size() - 1, 0.0)

# An oil drum with a fire, and with torches that stand in the fire.
func drum(here: Vector3) -> void:
	var root := Node3D.new()
	root.position = here
	add_child(root)
	var d := Arena.Dressing.new({}, rng.randi())
	for turn: float in [0.0, PI / 4]:
		for ring: Array in [[0.84, 0.43, "6a3c22", 0.58], [0.05, 0.03, "4a2a1a", 0.62], [0.05, 0.3, "4a2a1a", 0.61], [0.05, 0.58, "4a2a1a", 0.61], [0.05, 0.84, "4a2a1a", 0.62]]:
			d.add(Vector3(ring[3], ring[0], ring[3]), Vector3.UP * ring[1], d.paint(ring[2], 0.3), Vector3(0, turn, 0))
	for k in 8: # holes, and the fire behind the holes
		var way := Vector3.FORWARD.rotated(Vector3.UP, k * PI / 4)
		d.add(Vector3(0.07, 0.07, 0.02), way * 0.292 + Vector3.UP * (0.2 if k % 2 else 0.44), d.lit("ff7a18", 2.6), Vector3(0, atan2(way.x, way.z), 0))
	d.add(Vector3(0.5, 0.04, 0.5), Vector3.UP * 0.86, d.lit("ff5a10", 2.0), Vector3(0, 0.4, 0))
	for k in 5: # the torches
		var lean := Vector3(rng.randf_range(0.2, 0.35), k * TAU / 5, 0)
		var up := Basis.from_euler(lean)
		d.add(Vector3(0.05, 0.75, 0.05), Vector3.UP * 0.8 + up * Vector3(0, 0.3, 0), d.paint("5a3c20"), lean)
		d.add(Vector3(0.1, 0.17, 0.1), Vector3.UP * 0.8 + up * Vector3(0, 0.62, 0), d.paint("3a2c20"), lean)
	Arena.batch(root, d.boxes)
	Arena.hard(root, [[Vector3.UP * 0.45, Vector3(0.6, 0.9, 0.6)]])
	root.add_child(fire(10, Vector3(0.42, 0.82, 0.9), -9.0, 99999.0))
	root.add_child(Arena.lamp_of(Color("ff9040"), 6.0, 2.0, Vector3.UP * 1.5))

# Tongues of fire, by the shader of blaze.gd. size: how wide the fire is, how high the flames begin, and how tall the flames are.
func fire(many: int, size: Vector3, from: float, to: float) -> MultiMeshInstance3D:
	var copies := Arena.many_of(Arena.Bits.blocks(Blaze.EACH), many, "custom")
	for k in many:
		copies.set_instance_transform(k, Transform3D(Basis.from_scale(size), Vector3.ZERO))
		copies.set_instance_custom_data(k, Color(from, to, 3000.0 + many * 77 + k * Blaze.EACH, 0))
	var look := Blaze.looking()
	fires.append(look)
	var m := Arena.drawn(copies, look)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3(-2, 0, -2), Vector3(4, 5, 4))
	return m

func begins() -> void:
	arena.play("roots", to_global(at[0]), 0.7)

# --- What the player reads ---

func dead() -> int:
	return burnt.filter(func(much: float) -> bool: return much >= 1).size()

func whole(i: int) -> float:
	return left[i].reduce(func(all: float, one: float) -> float: return all + one, 0.0) / ARMS

func line() -> String:
	return "TOO WET TO BURN. CUT THE ARMS OFF FIRST" if wet > 0 else "BURN THE ROOTS  %d OF %d" % [dead(), MANY]

func share() -> float:
	return (burnt[0] + burnt[1] + burnt[2]) / MANY

func has_torch() -> bool:
	return arena.player.lug.kind == "brand"

func next_place() -> Variant:
	var me: Vector3 = arena.player.position
	var best := -1
	for i in at.size():
		if burnt[i] == 0 and (best < 0 or to_global(at[i]).distance_to(me) < to_global(at[best]).distance_to(me)):
			best = i
	if best < 0:
		return null
	if whole(best) < DRY + 0.15 and not has_torch():
		return [to_global(drums[best]) + Vector3.UP * 1.4, "FIRE", 1.5]
	return [to_global(at[best]) + Vector3.UP * 2.0, "ROOT", 4.0]

func at_drum() -> int:
	for i in drums.size():
		if is_at(to_global(drums[i]), 1.7, 0.5):
			return i
	return -1

func prompt() -> String:
	return "[F] TAKE A BURNING TORCH" if at_drum() >= 0 and not has_torch() else ""

func use() -> void:
	var from := to_global(drums[at_drum()]) + Vector3.UP * 1.25
	arena.play("lamp_match", from, 0.7)
	arena.player.lug.takes(arena.loose.sends(randi_range(1000, 1 << 30), "brand", 0, Transform3D(Basis(), from), Vector3.ZERO, Vector3.ZERO))

# --- What hurts the roots ---

func nearest_knot(there: Vector3, reach: float) -> int:
	for i in at.size():
		if burnt[i] == 0 and ((there - to_global(at[i])) * Vector3(1, 0.4, 1)).length() < reach:
			return i
	return -1

func shot(_what: Node, there: Vector3, damage: float, dir: Vector3) -> void:
	var i := nearest_knot(there, 2.6)
	if i < 0:
		return
	arena.hud.hit_marker(false)
	arena.spray(there, (Vector3.UP * 0.4 - dir).normalized(), clampf(0.3 + damage / 160.0, 0.35, 1.2))
	arena.play("worm_flank", there, randf_range(1.2, 1.5), -4)
	acts(["cut", i, nearest_arm(i, there), minf(damage, 2000.0)])

# The arm that the shot met, or any other arm that is still there.
func nearest_arm(i: int, there: Vector3) -> int:
	var best := -1
	var least := INF
	for k in ARMS:
		var h: Array = homes[i][k]
		var far := Strand.along(h[0], h[1], h[2], left[i][k] * 0.6).distance_to(there - to_global(at[i])) + (9.0 if left[i][k] <= 0.02 else 0.0)
		if far < least:
			least = far
			best = k
	return best

func blasted(there: Vector3, reach: float, damage: int) -> void:
	for i in at.size():
		if burnt[i] == 0 and to_global(at[i]).distance_to(there) < reach + 1.0:
			acts(["cut", i, -1, minf(damage * 0.7, 5000.0)])

func struck(reach: float, cuts: bool) -> void:
	for i in at.size():
		if burnt[i] == 0 and is_at(to_global(at[i]), reach + 0.9, 0.35):
			var me: Node3D = arena.player
			var there: Vector3 = me.camera.global_position - me.camera.global_basis.z * 1.2
			arena.play("wood_bite", there)
			arena.play("squelch", there, 0.8)
			arena.spray(there, (me.basis.x * (1.0 if cuts else 0.3) + Vector3.UP * 0.5).normalized(), 1.5 if cuts else 0.8)
			arena.hud.hit_marker(false)
			for k in 3 if cuts else 1:
				acts(["cut", i, nearest_arm(i, there), 900.0 if cuts else 90.0])

func heated(there: Vector3, reach: float) -> void:
	for i in at.size():
		if burnt[i] == 0 and to_global(at[i]).distance_to(there) < reach + 1.1 and hissed <= 0:
			hissed = 0.25
			if whole(i) > DRY:
				wet = 2.6
			acts(["hot", i])

func does(v: Array) -> void:
	if v.size() < 2 or not v[0] is String or not v[1] is int or v[1] not in range(at.size()) or burnt[v[1]] > 0:
		return
	var mine: Array = left[v[1]]
	if v[0] == "hot":
		if whole(v[1]) <= DRY:
			burnt[v[1]] = 0.001
		else:
			hurts(v[1], -1, 0.1)
	elif v[0] == "cut" and v.size() == 4 and v[2] is int and v[3] is float:
		hurts(v[1], v[2], clampf(v[3], 0, 5000) / (TOUGH * sqrt(Arena.Enemy.toughness(number))))
		if v[2] in range(ARMS) and mine[v[2]] < 0.16: # a stump that short falls
			mine[v[2]] = 0.0

func hurts(i: int, arm: int, much: float) -> void:
	calm[i] = 0.0
	for k in ARMS:
		if arm in [k, -1]:
			left[i][k] = maxf(left[i][k] - much, 0)

# --- Every step ---

func runs(delta: float) -> void:
	hissed -= delta
	wet -= delta
	for i in at.size():
		if leads() and burnt[i] > 0:
			burnt[i] = minf(burnt[i] + delta / BURNS, 1)
		elif leads():
			calm[i] += delta
			if calm[i] > CALM:
				for k in ARMS:
					left[i][k] = minf(left[i][k] + delta / GROWS, 1)
			if Engine.get_physics_frames() % 30 == i: # a hedge or a pallet burns right beside the knot
				for cell: Vector2i in arena.blaze.cells:
					if arena.blaze.spot(cell).distance_to(to_global(at[i])) < 2.6 and whole(i) <= DRY:
						does(["hot", i])
						break
	shows(delta)
	if leads() and dead() == MANY:
		finish()

func shows(delta: float) -> void:
	for look in fires:
		look.set_shader_parameter("now", clock + since)
	if has_torch() and Engine.get_physics_frames() % 4 == 0: # the torch in the player's hand
		arena.only_here(arena.city.kaboom.flame.bind(arena.player.lug.at * Vector3(0, 0.26, 0), 0.05, 2))
	for i in at.size():
		if burnt[i] < 1 and arena.player.position.distance_to(to_global(at[i])) < 32:
			poses(i, delta)
		if burnt[i] > 0:
			burns(i, delta)
		else:
			cuts(i)
			hulls[i].process_mode = Node.PROCESS_MODE_INHERIT
			var beat := pow(maxf(sin(clock * 3.4 + i * 2), 0), 6)
			hearts[i].scale = Vector3.ONE * (1.0 + 0.07 * beat)
			lamps[i].light_energy = 0.6 + 0.9 * beat
			for m: Material in saps[i]:
				m.emission_energy_multiplier = 1.2 + 2.2 * beat

# The arms as the arms are now. Each arm sways alone, and a root on fire lashes.
func poses(i: int, _delta: float) -> void:
	var b := burnt[i]
	var wild := smoothstep(0.0, 0.05, b) * (1.0 - smoothstep(0.5, 0.8, b))
	var shrinks := smoothstep(0.45, 1.0, b)
	for k in ARMS:
		var h: Array = homes[i][k]
		var t := clock * lerpf(1.3, 9.0, wild) + k * 1.9
		var sway := Vector3(sin(t), 0.5 * sin(t * 1.3 + 1), cos(t * 0.8)) * lerpf(0.2, 0.9, wild)
		var tip: Vector3 = h[2] + sway
		tip = tip.lerp(h[0] + (h[2] - h[0]) * Vector3(0.7, 0, 0.7) - Vector3.UP * 0.35, shrinks) # curls up on the floor
		var much: float = left[i][k] if b == 0 else maxf(lerpf(left[i][k], 1.25, smoothstep(0.0, 0.07, b)) - shrinks * 0.55, 0)
		arms[i].pose(k, h[0], (h[1] + sway * 0.4) * Vector3(1, 1.0 - shrinks * 0.75, 1), tip, much, fposmod(clock * 0.5 + k * 0.37, 1.6) if b == 0 else -1.0)

# What has been cut off since the last step falls.
func cuts(i: int) -> void:
	for k in ARMS:
		var was: float = seen[i][k]
		var now: float = left[i][k]
		if now > was:
			if was < 0.05 and now >= 0.05:
				arena.play("squelch", to_global(at[i]) + Vector3.UP, 0.6, -5)
			seen[i][k] = now
		elif was - now > 0.14 or now == 0 and was > 0:
			seen[i][k] = now
			var h: Array = homes[i][k]
			var middle := Strand.along(h[0], h[1], h[2], (was + now) / 2)
			var way := (Strand.along(h[0], h[1], h[2], was) - Strand.along(h[0], h[1], h[2], now)).normalized()
			var size := Vector3(0.2, clampf((was - now) * 2.2, 0.25, 1.3), 0.2) * (1.0 - 0.3 * now)
			var turn := Basis(Quaternion(Vector3.UP, way)) if way.length() > 0.5 and way.y > -0.99 else Basis()
			arena.gib_body(Arena.mesh_box(size, skins[i][-1][0]), Transform3D(turn, to_global(at[i]) + middle), AABB(-size / 2, size), (middle * Vector3(1, 0, 1)).normalized() * randf_range(1, 3) + Vector3.UP * randf_range(1, 3.5), skins[i][-1][0])
			arena.only_here(func() -> void: arena.spray(to_global(at[i]) + Strand.along(h[0], h[1], h[2], now), Vector3.UP, 0.9, "sheet"))
			arena.play("rib_snap" if now == 0 else "wood_bite", to_global(at[i]) + middle, randf_range(0.7, 0.9))

# A root on fire.
func burns(i: int, delta: float) -> void:
	var here := to_global(at[i])
	var b := burnt[i]
	if not flames[i]: # the moment the fire takes hold
		flames[i] = fire(36, Vector3(1.7, 0.9, 3.2), clock + since - 2.0, clock + since + BURNS + 2.0)
		flames[i].position = at[i]
		add_child(flames[i])
		flames[i].set_meta("roar", arena.sounds.play_on("floor_fire", here + Vector3.UP, 0.8, 6))
		arena.play("wood_flare", here, 0.7, 6)
		arena.play("organ_cry", here, 1.25, 4)
		arena.player.rattle(0.7)
		arena.only_here(func() -> void:
			arena.city.kaboom.flame(here + Vector3.UP, 0.7, 40)
			for k in 4:
				arena.spray(here + Vector3.UP, Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 4) + Vector3.UP, 2.0))
		hulls[i].process_mode = Node.PROCESS_MODE_DISABLED
		lamps[i].light_color = Color("ff8030")
		lamps[i].omni_range = 11.0
	var black := smoothstep(0.15, 0.85, b)
	for s: Array in skins[i]:
		s[0].albedo_color = s[1].lerp(DEAD, black)
		if s[0].emission != Color.BLACK:
			s[0].emission_energy_multiplier = 1.6 * (1.0 - black)
	hearts[i].scale = Vector3.ONE * lerpf(1.1 + 0.1 * sin(clock * 20), 0.5, smoothstep(0.5, 1.0, b))
	lamps[i].light_energy = 5.0 * smoothstep(0, 0.05, b) * (1.0 - smoothstep(0.8, 1.0, b)) * (0.9 + 0.1 * sin(clock * 17))
	if b >= 1:
		if flames[i].has_meta("roar"):
			arena.hush(flames[i].get_meta("roar"))
			flames[i].remove_meta("roar")
			arena.play("last_spasm", here, 0.8)
			arena.play("charred_wood", here, 0.7, 4)
			arena.player.rattle(0.5)
			arms[i].hide()
			arena.only_here(func() -> void:
				var ash = arena.burst(here + Vector3.UP * 0.5, Color("2a2420"), 70, 0.14)
				ash.fastest = 4.5
				ash.life = 1.8
				ash.gravity = 1.5)
		return
	next_cry[i] -= delta
	if next_cry[i] <= 0 and b < 0.75:
		next_cry[i] = randf_range(0.5, 1.0)
		arena.play("organ_cry" if randf() < 0.5 else "worm_gulp", here + Vector3.UP, randf_range(1.2, 1.7), 2)
		arena.only_here(arena.city.kaboom.flame.bind(here + Vector3(randf_range(-1, 1), randf_range(0.8, 2.2), randf_range(-1, 1)), 0.4, 14))
	if Engine.get_physics_frames() % 24 == i and b < 0.7: # the arms hit what stands there
		var me: Node3D = arena.player
		if not me.down and me.position.distance_to(here) < LASH:
			me.hurt(9, here)
			me.velocity += ((me.position - here) * Vector3(1, 0, 1)).normalized() * 7
			arena.play("whip", me.position)
		for e: Node3D in arena.near(here, LASH):
			if arena.is_ours(e) and e.health > 0 and e.rising <= 0 and not e.boss:
				arena.player.smith.light(e, 4.0, int(20 * sqrt(Arena.Enemy.toughness(number))))
				arena.hurl(e, ((e.position - here) * Vector3(1, 0, 1)).normalized() + Vector3.UP * 0.5, 10, 30)

# --- The end ---

func ends() -> void:
	burnt.fill(1.0)
	shows(0.0)
	arena.hud.announce("THE ROOTS ARE ASH")
	arena.play("last_spasm", null, 0.6, 3)
	arena.play("uproot", null, 0.7)
	arena.player.rattle(1.0)
	arena.city.bolt.glow(0.6)
	for e: Node3D in get_tree().get_nodes_in_group("enemies") if leads() else []: # enemies who stand on a root when the fire runs by
		if e.health > 0 and e.rising <= 0 and not e.boss and runs_along.any(func(all: Array) -> bool: return all.any(func(p: Vector3) -> bool: return to_global(p).distance_to(e.position) < 1.2)):
			arena.player.smith.light(e, 5.0, int(40 * sqrt(Arena.Enemy.toughness(number))))

# The fire runs out along the roots on the floor, and at the end of each root something bursts.
func after(delta: float) -> void:
	for look in fires:
		look.set_shader_parameter("now", clock + since)
	if since < 3.2 and Engine.get_physics_frames() % 2 == 0:
		for all: Array in runs_along:
			var n := int(fposmod(Engine.get_physics_frames() * 7.3, all.size()))
			var there := to_global(all[n])
			if absf(there.distance_to(to_global(all[0])) - since * 1.7) < 0.9 + delta:
				arena.only_here(arena.city.kaboom.flame.bind(there + Vector3.UP * 0.1, 0.8, 16))
				if randf() < 0.2:
					arena.play("wood_flare", there, randf_range(0.9, 1.3), -4)

func shown() -> bool:
	return since > 3.5

func about() -> Array:
	return [left.duplicate(true), Array(burnt)]

func catch_up(v: Array) -> void:
	if v.size() != 2 or not v[0] is Array or v[0].size() != at.size() or not v[1] is Array or v[1].size() != at.size() or not v[1].all(func(much: Variant) -> bool: return much is float):
		return
	for i in at.size():
		burnt[i] = clampf(v[1][i], 0, 1)
		if v[0][i] is Array and v[0][i].size() == ARMS and v[0][i].all(func(much: Variant) -> bool: return much is float):
			left[i] = v[0][i].map(func(much: float) -> float: return clampf(much, 0, 1))

func is_over() -> void: # black stumps, and the drums are cold
	burnt.fill(1.0)
	for i in at.size():
		arms[i].hide()
		lamps[i].hide()
		hulls[i].process_mode = Node.PROCESS_MODE_DISABLED
		hearts[i].scale = Vector3.ONE * 0.5
		for s: Array in skins[i]:
			s[0].albedo_color = DEAD
			s[0].emission_energy_multiplier = 0.0
		if flames[i]:
			flames[i].hide()

func _exit_tree() -> void:
	for one: Variant in flames:
		if is_instance_valid(one) and one.has_meta("roar") and is_instance_valid(arena) and is_instance_valid(arena.sounds):
			arena.hush(one.get_meta("roar"))
