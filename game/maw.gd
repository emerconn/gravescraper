extends Node3D
# The parasite's mouth up close, for when the parasite goes for the player's face. The mouth is made of blocks like everything else, as big as the blocks of a
# zombie's face right in front of you: lips that fold round your head and clap shut before your eyes, with a fang on each; rings
# of teeth grinding against each other; a throat that swallows, ring after ring; a tongue; strings of spit. Pull, and the lips
# stretch and come off the player's face one by one. The mouth faces -z. leech.gd says when the mouth bites and moves the whole mouth.
# No two parts of the mouth ever do exactly the same (the user: the mouth looked like a machine, and real is what looks scary and gross). Every
# bite is rolled anew (`roll`): which way the bite runs around the lips, which lip stops halfway, which lip takes a second grip.

const Arena := preload("res://game/arena.gd")
const Tint := preload("res://game/tint.gd")
const BLOCK := 0.03
const LIPS := 9
const WIDE := Vector2(0.34, 0.27) # from the middle to where the lips are hinged
const FAR := {shut = 0.21, open = 0.39, pulled = 0.26} # from the player's eyes, and how much further the player can pull the mouth
const STRETCH := 0.3 # how much longer the parasite's throat gets
const CLAWS := [Vector2(1, 0.23), Vector2(1, 0.05), Vector2(0.9, -0.27)] # where the claws dig in, on both sides
const CLAW := 0.52 # how long the claws are
const STRINGS := [0, 3, 6] # the lips with spit in between and the strings across
const TIP := Vector3(BLOCK * 4.5, 0, 0) # of a lip
const COMES_OFF := [4, 0, 7, 2, 5, 8, 1, 3, 6] # which lip loses hold first
const HOLES := [0.2, 0.16, 0.125, 0.095, 0.068, 0.045] # how wide each ring of the throat is inside
const RIMS := [0.31, 0.3, 0.225, 0.19, 0.16, 0.13] # and outside, so the player never sees past the throat
const BEADS := 13 # blocks in a string of spit
const LEAD := 0.15 # how much of a bite the first lip is ahead of the last. The last lip shuts when the bite hurts

static var shapes := {} # built once, shared by all

var open := 0.0
var far := 0.4 # from your eyes
var lips: Array[MultiMeshInstance3D] = []
var fangs: Array[MultiMeshInstance3D] = []
var rings: Array[MultiMeshInstance3D] = []
var tongue: Array[MultiMeshInstance3D] = []
var claws: Array[MultiMeshInstance3D] = []
var spit := MultiMeshInstance3D.new()
var loose := PackedFloat32Array() # for each lip: 0 on the player's face, 1 off the face
var off := 0 # how many are
var teeth := MultiMeshInstance3D.new() # all teeth, because each tooth moves alone
var bitten := 0.0 # how far the bite was, the step before
var lead := PackedFloat32Array() # for each lip: how much earlier the lip shuts than the last
var stops := PackedFloat32Array() # how far open the lip stays
var deep := PackedFloat32Array() # how much further the lip folds than the others
var grips := 0 # the lip that lets go for a moment and takes hold again
var uneven := PackedFloat32Array() # for each ring: how far the ring is off the beat

func _ready() -> void:
	if shapes.is_empty():
		make_shapes()
	loose.resize(LIPS)
	roll()
	for i in LIPS:
		var lip := part("lip%d" % (i % 3), self)
		lips.append(lip)
		fangs.append(part("fang%d" % [0, 1, 0, 2, 1, 0, 3, 0, 1][i], lip))
		fangs[i].position = TIP
	for k in HOLES.size():
		rings.append(part("ring%d" % k, self))
	part("eyes", rings[0]).material_override = Arena.glow(Color("ffd23a"), 3)
	for k in 7:
		tongue.append(part("tongue" if k < 6 else "barb", self))
	for i in CLAWS.size() * 2:
		claws.append(part("claw", self))
	teeth.multimesh = blocks([])
	teeth.multimesh.instance_count = shapes.teeth.reduce(func(sum: int, tooth: Dictionary) -> int: return sum + tooth.boxes.size(), 0)
	var n := 0
	for tooth: Dictionary in shapes.teeth:
		for b: Array in tooth.boxes:
			teeth.multimesh.set_instance_color(n, b[2])
			n += 1
	teeth.multimesh.custom_aabb = AABB(-Vector3.ONE, Vector3.ONE * 2)
	dress(teeth, self)
	spit.multimesh = blocks([])
	spit.multimesh.instance_count = LIPS * BEADS
	for i in LIPS * BEADS:
		spit.multimesh.set_instance_color(i, Tint.wet("b8968a") if i % 5 else Tint.wet("8a2830"))
	spit.multimesh.custom_aabb = AABB(-Vector3.ONE, Vector3.ONE * 2) # or the box is worked out again each time
	dress(spit, self)
	chew(0.5, 0, 0)

func part(shape: String, on: Node3D) -> MultiMeshInstance3D:
	var m := MultiMeshInstance3D.new()
	m.multimesh = shapes[shape]
	dress(m, on)
	return m

func dress(m: MultiMeshInstance3D, on: Node3D) -> void:
	m.material_override = Arena.flesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(m)

func roll() -> void:
	for all: PackedFloat32Array in [lead, stops, deep]:
		all.resize(LIPS)
	uneven.resize(HOLES.size())
	var first := randi() % LIPS
	var way := -1 if randf() < 0.5 else 1
	var runs := randf() < 0.65 # around the mouth, or from one side to the other
	for i in LIPS:
		var order := fposmod((i - first) * way, LIPS) / (LIPS - 1.0) if runs else 0.5 - 0.5 * cos((i - first) * TAU / LIPS)
		lead[i] = LEAD * (1 - order) + randf() * 0.03
		stops[i] = 0.0
		deep[i] = randf_range(-0.14, 0.12)
	stops[randi() % LIPS] = randf_range(0.3, 0.55)
	grips = randi() % LIPS
	for k in uneven.size():
		uneven[k] = randf_range(-0.45, 0.45)

# bite: 1 just after a bite, falling to 0 at the next. t: seconds, for everything that never stops. pulled: how far the player has got the mouth off.
func chew(bite: float, t: float, pulled: float) -> void:
	# The mouth opens slowly, holds, and snaps shut faster than the player can see.
	open = smoothstep(0.92, 0.42, bite) * (1 - smoothstep(0.1, 0.03, bite))
	open = clampf(open + pulled * 0.35, 0, 1)
	if bite > bitten + 0.3:
		roll()
	bitten = bite
	var mad := 1 + pulled * 2.2 # the more of the mouth the player has pulled off, the wilder
	far = lerpf(FAR.shut, FAR.open, open) + pulled * FAR.pulled
	off = 0
	for j in LIPS:
		var i: int = COMES_OFF[j]
		var free := pulled > 0.22 + j * 0.08
		off += int(free)
		loose[i] = move_toward(loose[i], float(free), get_physics_process_delta_time() * (7 if free else 4))
		var l := loose[i]
		var a := i * TAU / LIPS + 0.17
		var shuts := maxf(1 - smoothstep(0.1, 0.03, bite - lead[i]), stops[i] * (0.8 + 0.2 * sin(t * 43)))
		var wide := smoothstep(0.92 - deep[i] * 0.7, 0.42 - deep[i] * 0.7, bite) * shuts
		if i == grips: # not good enough
			wide += 0.5 * exp(-pow((bite - 0.84) / 0.045, 2))
		wide = clampf(wide + pulled * 0.35, 0, 1)
		var quiver := (sin(t * (11 + i * 1.7) + i * 5) * 0.05 + sin(t * (24 + i * 2.3) + i) * 0.035) * mad
		var fold := lerpf(0.12 + deep[i] * 0.7 + sin(t * (22 + i * 1.3) + i * 2) * 0.1, 1.28 + deep[i] * 1.4 + sin(i * 2.7 + t * 5) * 0.1, wide) + quiver
		fold = lerpf(fold, 2.5 + sin(t * 19 + i) * 0.22, l) # the lip flaps about once the lip is off
		var long := 1 + pulled * FAR.pulled / TIP.x * (1 - l) * wide # what's still on your face stretches
		lips[i].transform = Transform3D(Basis(Vector3.BACK, a + PI) * Basis(Vector3.UP, fold) * Basis.from_scale(Vector3(long, 1 - (long - 1) * 0.16, 1)),
			Vector3(cos(a) * WIDE.x, sin(a) * WIDE.y, 0) * lerpf(0.84, 1, wide))
		var feels := pow(sin(t * (3.1 + i * 0.83) + i * 2.2), 3) * 0.3 * wide # about, for a better place
		fangs[i].transform = Transform3D(Basis(Vector3.UP, lerpf(0.05 + deep[i], -0.62, wide) + feels + l * 0.5 + randfn(0, 0.02 + pulled * 0.04)) * Basis(Vector3.BACK, deep[i] * 1.5 + feels * 0.6) * Basis.from_scale(Vector3(1 / long, 1, 1)), TIP)
	# Two swallows for each bite: a squeeze that runs down the throat.
	var down := fmod((1 - bite) * 2, 1.0) * 9 - 1.5
	var squeezed := []
	var turned := []
	for k in rings.size():
		var squeeze := exp(-pow(k + uneven[k] - down, 2) * 0.9)
		squeezed.append(squeeze)
		turned.append(grinds(k, t))
		var tight := 1 - squeeze * (0.26 if k < 2 else 0.5)
		rings[k].transform = Transform3D(Basis(Vector3.BACK, turned[k]) * Basis.from_scale(Vector3(tight, tight, 1)),
			Vector3(0, 0, 0.03 + k * 0.046 - squeeze * 0.022 + pulled * STRETCH * (k + 1) / rings.size()))
	# Each tooth stands a little crooked, lags behind the ring and shivers when the ring squeezes.
	var n := 0
	for j in shapes.teeth.size():
		var tooth: Dictionary = shapes.teeth[j]
		var k: int = tooth.ring
		var late: float = grinds(k, t - 0.03 - tooth.crook * 0.05) - turned[k]
		var tilt: float = (tooth.crook - 0.5) * 0.7 + sin(t * 47 + j * 9) * 0.22 * squeezed[k] + sin(t * (6 + tooth.crook * 5) + j) * 0.09 * mad
		var stands: Transform3D = rings[k].transform * Transform3D(Basis(Vector3.BACK, late * 0.8)) * Transform3D(tooth.turn, Vector3.ZERO) * Transform3D(Basis(Vector3.UP, tilt), Vector3(-HOLES[k], 0, 0))
		for b: Array in tooth.boxes:
			teeth.multimesh.set_instance_transform(n, stands * Transform3D(Basis.from_scale(b[1]), b[0]))
			n += 1
	# The tongue: out through the open teeth, tasting about, and back before the teeth close.
	var out := open * (0.6 + 0.4 * sin(t * 11)) * (1 - pulled * 0.6)
	var at := Vector3(0, -0.02, 0.2)
	var way := Vector3(sin(t * 6.1) * 0.35, cos(t * 7.3) * 0.3, -1).normalized()
	for k in tongue.size():
		var thin := 1 - k * 0.08
		tongue[k].transform = Transform3D(Basis.looking_at(way, Vector3.UP) * Basis.from_scale(Vector3(thin, thin, 0.5 + out * 0.7)), at)
		at += way * BLOCK * 2 * (0.5 + out * 0.7)
		way = (way + Vector3(sin(t * 9 + k), cos(t * 8 + k * 1.3), 0) * 0.2).normalized()
	# The parasite's claws come round from behind and dig in beside the player's eyes, until the player has pulled the claws off too.
	for i in claws.size():
		var side := 1.0 if i % 2 else -1.0
		var hold: Vector2 = CLAWS[i / 2] * Vector2(side * 0.33, 1)
		var from := Vector3(side * 0.16, hold.y * 0.5, 0.2)
		var free := smoothstep(0.35 + i * 0.07, 0.45 + i * 0.07, pulled)
		var to := Vector3(hold.x, hold.y, 0.16 - far) * (1 + sin(t * 11 + i * 1.7) * 0.05 - bite * bite * 0.1)
		var p := fposmod(t * (0.5 + i * 0.07) + i * 0.37, 1) # the claw slips, scrabbles, and digs in again
		var slip := smoothstep(0, 0.05, p) * (1 - smoothstep(0.11, 0.17, p)) * mad
		to += Vector3(side * (0.05 + 0.02 * sin(t * 61)), signf(hold.y) * 0.05, 0.04) * slip
		to += Vector3(side * (0.2 + 0.06 * sin(t * 23 + i)), hold.y * 0.7 + 0.08 * sin(t * 17 + i * 2), 0.12) * free
		var x := (to - from).normalized()
		var bulge := Vector3(side, hold.y * 3, 0)
		var y := (bulge - x * x.dot(bulge)).normalized()
		claws[i].transform = Transform3D(Basis(x, y, x.cross(y)) * Basis.from_scale(Vector3(from.distance_to(to) / CLAW, 1, 1)), from)
	# From lip to lip while the mouth opens. When a lip comes off, one string holds on to the player's face for a moment longer.
	var used := 0
	for i in LIPS:
		if i not in STRINGS and (loose[i] <= 0 or loose[i] >= 1):
			continue
		var from := lips[i].transform * TIP
		var to := lips[(i + 4) % LIPS].transform * (TIP * 0.7)
		var thick := 1.0
		var sag := 0.07 + 0.03 * sin(t * 3 + i)
		if loose[i] > 0:
			var a := i * TAU / LIPS + 0.17
			to = Vector3(cos(a) * 0.27, sin(a) * 0.21, 0.24 - far)
			thick = 2 * (1 - loose[i])
			sag = 0
		var step := (to - from) / BEADS
		var turn := Basis.looking_at(step, Vector3.UP if absf(step.normalized().y) < 0.95 else Vector3.RIGHT)
		for b in BEADS:
			var u := (b + 0.5) / BEADS
			var fat := (0.0035 + 0.0065 * float((b * 5 + i) % 4 == 0)) * thick
			spit.multimesh.set_instance_transform(used, Transform3D(turn * Basis.from_scale(Vector3(fat, fat, step.length() * 1.02)), from + step * (b + 0.5) + Vector3(0, -sag * 4 * u * (1 - u), 0)))
			used += 1
	spit.multimesh.visible_instance_count = used

# How far a ring of teeth has turned. The rings grind against the next rings, and no ring turns evenly.
static func grinds(k: int, t: float) -> float:
	return (sin(t * (5.2 + k * 0.9) + k * 2) + 0.35 * sin(t * (12.7 + k * 3.1) + k)) * (0.3 if k < 3 else 0.11) * (1 if k % 2 else -1)

# --- Shapes ---

# Boxes that are drawn at once: [middle, size, colour, and which way the box is turned]
static func blocks(all: Array) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = Arena.box_mesh(Vector3.ONE)
	m.instance_count = all.size()
	for i in all.size():
		var turn: Basis = all[i][3] if all[i].size() > 3 else Basis.IDENTITY
		m.set_instance_transform(i, Transform3D(turn * Basis.from_scale(all[i][1]), all[i][0]))
		m.set_instance_color(i, all[i][2])
	return m

static func make_shapes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var paint := func(color: String, dark := 1.0) -> Color: # uneven, like the zombies
		var c := Color(color) * dark * rng.randf_range(0.8, 1.14)
		return Color(c, Tint.guess(c)) # so the parasite's lips are wet
	var cube := Vector3.ONE * BLOCK
	for n in 3: # A lip points to +x from the hinge. -z is the outside, plated like the parasite's back, and +z the raw inside.
		var all := []
		var widths := [3, 5, 7, 7, 7, 5, 5, 3]
		for row in widths.size():
			var u := row - 3
			for v in widths[row]:
				var y: int = v - widths[row] / 2
				var curl := absi(y) / 3 + (1 if u > 3 else 0) # hollow, like a hand
				for deep in 2:
					if rng.randf() < 0.05 and absi(y) == widths[row] / 2:
						continue
					var color: String = ["2a0c16", "2a0c16", "3a1220", "521a28", "6e2432", "6e2432", "8a2838", "9c3040"][row]
					if deep:
						color = ["2a0c16", "2a0c16", "3c0c14", "521019", "661620", "7c1c26", "8e222e", "9c3040"][row]
					if rng.randf() < 0.04:
						color = "a87c6c"
					all.append([Vector3(u, y, deep - 0.5 + curl) * BLOCK, cube, paint.call(color)])
			if u < 3: # a ridge of plates with spines
				all.append([Vector3(u, 0, -1.3) * BLOCK, cube * Vector3(0.9, 1.6, 0.7), paint.call("2a0c16")])
				if (u + n) % 2 == 0:
					all.append([Vector3(u - 0.3, 0, -2.1) * BLOCK, cube * Vector3(0.5, 0.5, 1.2), paint.call("b9a878")])
			if u in [1, 3]: # and small teeth inside
				for side: int in [-1, 1]:
					all.append([Vector3(u + 0.2, side * (2 if u < 3 else 1), 1.2) * BLOCK, cube * Vector3(0.6, 0.6, 1.0), paint.call("a08c5c")])
		shapes["lip%d" % n] = blocks(all)
	for n in 4: # A fang: thinner and paler block by block, hooked in steps.
		var all := []
		var many: int = [6, 5, 3, 6][n]
		for i in many:
			var u := i / 6.0
			var fat := lerpf(1.65, 0.4, u) * (0.75 if n == 3 else 1.0)
			var color: String = ["4a1a14", "7a5a34", "a08c5c", "b9a878", "c4b88e", "ccc09c"][i]
			if i in [1, 2, 4] and rng.randf() < 0.25: # a stain
				color = "6a1410"
			var at := Vector3(i * 0.95, 0, [0, 0, 0.25, 0.6, 1.1, 1.75][i]) * BLOCK
			all.append([at, Vector3(1.05, fat, fat) * BLOCK, paint.call(color)])
		if n == 2: # broken off
			all.append([Vector3(2.7, 0.3, 0.3) * BLOCK, cube * Vector3(0.6, 0.5, 0.6), paint.call("cfc39a")])
			all.append([Vector3(2.6, -0.3, 0.2) * BLOCK, cube * Vector3(0.3, 0.4, 0.5), paint.call("4a1414")])
		for v: int in [-1, 0, 1]: # the gum the fang sits in
			all.append([Vector3(-0.3, v * 0.95, 0.75 - absi(v) * 0.3) * BLOCK, cube * 0.95, paint.call("a02c3a")])
		shapes["fang%d" % n] = blocks(all)
	shapes.teeth = []
	for k in HOLES.size(): # The throat: rings in rings, each further in, smaller and darker.
		var all := []
		var dark: float = [0.75, 0.52, 0.34, 0.21, 0.12, 0.06][k]
		var most := ceili(RIMS[k] / BLOCK)
		for x in range(-most, most + 1):
			for y in range(-most, most + 1):
				var r := Vector2(x, y).length() * BLOCK
				for deep in 2:
					if r > HOLES[k] + (0.008 if deep else 0.0) - deep * BLOCK * 0.6 and r < RIMS[k]:
						var edge := smoothstep(HOLES[k] + BLOCK * 2.2, HOLES[k] + BLOCK, r) # a raw rim, and dark behind the rim
						all.append([Vector3(x, y, deep) * BLOCK, cube, paint.call("a82a36", dark * lerpf(0.3, 1, edge) * (1 - deep * 0.35))])
		if k < 3:
			var many: int = [14, 11, 8][k]
			for i in many:
				if rng.randf() < 0.12:
					continue # lost one
				var turn := Basis(Vector3.BACK, (i + rng.randf_range(-0.2, 0.2)) * TAU / many + PI)
				var tooth := {ring = k, turn = turn, crook = rng.randf(), boxes = []}
				shapes.teeth.append(tooth)
				for j in rng.randi_range(2, 4 if k < 2 else 3):
					var fat := lerpf(1.1, 0.45, j / 3.0)
					var color: String = ["5a3020", "a08c5c", "b9a878", "cfc39a"][j]
					tooth.boxes.append([Vector3((j * 0.75 - 0.2) * BLOCK, 0, (-0.5 - j * 0.45) * BLOCK), Vector3(0.8, fat, fat) * BLOCK, paint.call(color, lerpf(1, dark, 0.6))])
		shapes["ring%d" % k] = blocks(all)
		if k == 5: # nothing to see at the end
			all.append([Vector3(0, 0, BLOCK * 2), Vector3(0.12, 0.12, 0.01), Color("050001")])
			shapes["ring5"] = blocks(all)
	var eyes := [] # the parasite watches the player over the lips
	for side: int in [-1, 1]:
		for i in 4:
			eyes.append([Vector3(side * (0.05 + i * 0.056), 0.27 - i * i * 0.012, -0.025), Vector3.ONE * BLOCK * (1.25 - i * 0.2), Color.WHITE])
	shapes.eyes = blocks(eyes)
	var claw := [] # a leg, arched outwards (+y), ending in a claw
	for i in 20:
		var u := i / 19.0
		var at := Vector3(u * CLAW, roundf(sin(u * PI) * 5) * BLOCK, 0)
		if i > 14:
			var fat := lerpf(1.3, 0.4, (i - 15) / 4.0)
			claw.append([at, Vector3(1.1, fat, fat) * BLOCK, paint.call(["7d6a40", "a08c5c", "b9a878", "b9a878", "5a3a24"][i - 15])])
			continue
		for y in 2:
			for z in 2:
				claw.append([at + Vector3(0, y - 0.5, z - 0.5) * BLOCK * (1.0 if i < 9 else 0.8), cube * (1.05 if i < 9 else 0.82), paint.call("2a0c16" if y else "6e2432")])
		if i % 4 == 2:
			claw.append([at + Vector3(0, 1.5, 0) * BLOCK, cube * Vector3(0.6, 0.8, 0.6), paint.call("a08c5c")])
	shapes.claw = blocks(claw)
	var tongue := []
	for x in 3:
		for z in 2:
			tongue.append([Vector3(x - 1, absi(x - 1) * 0.35, -z - 0.5) * BLOCK, cube, paint.call("c44a52" if x == 1 else "8a2434")])
	shapes.tongue = blocks(tongue)
	var barb := []
	for i in 5: # a claw of five hooks at the tip
		var turn := Basis(Vector3.BACK, i * TAU / 5)
		for j in 3:
			barb.append([turn * Vector3(0.7 + j * 0.3 * (1 - j * 0.4), 0, -j * 0.7) * BLOCK, Vector3.ONE * BLOCK * (0.7 - j * 0.17), paint.call(["7a1622", "b9a878", "e0d6b4"][j]), turn])
	shapes.barb = blocks(barb)

# --- On your eyes ---

# Blood that sticks to the view and runs down the view. The blood hangs on the camera and goes once the blood is dry.
class Stains extends MultiMeshInstance3D:
	const MOST := 18
	const PARTS := 3 # blocks in each
	var drops: Array[Array] = [] # [where, how big, age]
	func _init() -> void:
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = Arena.box_mesh(Vector3.ONE)
		multimesh.instance_count = MOST * PARTS
		multimesh.visible_instance_count = 0
		material_override = Arena.coat
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		multimesh.custom_aabb = AABB(-Vector3.ONE, Vector3.ONE * 2)
		position.z = -0.085 # nearer than anything else gets

	func add(many: int) -> void:
		for i in many:
			var way := Vector2.from_angle(randf() * TAU) * randf_range(0.45, 1.0) # not right in the middle
			drops.append([Vector3(way.x * 0.12, way.y * 0.066, randf() * 0.004), randf_range(0.0025, 0.0075), 0.0])
		while drops.size() > MOST:
			drops.pop_front()

	func _physics_process(delta: float) -> void:
		drops = drops.filter(func(d: Array) -> bool: return d[2] < 2.6)
		if drops.is_empty():
			queue_free()
		multimesh.visible_instance_count = drops.size() * PARTS
		for i in drops.size():
			var d := drops[i]
			d[2] += delta
			var size: float = d[1] * minf(d[2] * 14, 1) * minf((2.6 - d[2]) * 2, 1)
			var runs: float = maxf(d[2] - 0.2, 0) * d[1] * 3 # big drops run faster
			for k in PARTS: # a fat drop, and above the drop what the drop leaves behind, thinner and thinner
				var box: Array = [[0.0, size, size * 0.9], [size * 0.7, size * 0.66, size * 0.6], [size * 0.9 + runs / 2, size * 0.34, runs]][k]
				multimesh.set_instance_transform(i * PARTS + k, Transform3D(Basis.from_scale(Vector3(box[1], box[2], 0.002)), d[0] + Vector3(size * 0.12 * k * (1 if i % 2 else -1), box[0] - runs, k * -0.0003)))
				multimesh.set_instance_color(i * PARTS + k, Color("5a0808") if (i + k) % 3 else Color("3e0505"))
