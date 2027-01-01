extends "res://game/job.gd"
# DROP THE SCAFFOLD, the objective of the building site: a scaffold of poles and planks, four storeys high, stands on the floor. The front stands on striped supports. Each support that the player
# breaks (shots, blows, explosions, a thrown enemy) lets the scaffold lean further over the floor before the supports, and the last support lets the whole scaffold fall there, on everybody below.
# The display counts who stands below, so the last support is worth waiting for.
# The scaffold is two rows of poles that lean together, with planks between the rows. Each storey hangs behind the storey below a little, and everything that reaches the floor lies flat there:
# `rows` says where the rows are, and every pole and plank is drawn between two such points.

const STOREYS := 4
const HIGH := 2.4 # metres to a storey
const BAY := 4.0 # metres from pole to pole, two cells, so that enemies walk through under the planks
const DEEP := 2.0 # and from the front row to the back row
const TOUGH := 420.0 # damage that a support takes,
const HITS := [0.05, 0.34] # and the share of a support that one shot takes, at least and at most
const LEANS := [0.0, 0.045, 0.1, 0.15] # how far over the scaffold is, in radians, with so many supports gone
const FALLS := 2.5 # seconds until the lowest storey is down,
const LAGS := 0.13 # and until the next storey is
const HURTS := 55
const STEEL := ["8d9094", "7a7e84", "9a8a70"]
const WOOD := ["8a6a42", "77592f", "9a7a50"]
const TARP := ["1f6a5a", "2a5a7a"]

var bays := 2
var foot := Vector3.ZERO # of the first pole in front, on the floor
var along := Vector3.RIGHT # the way the front goes,
var falls := Vector3.BACK # and where the front looks, which is where the scaffold falls
var broken: Array[float] = [0.0, 0.0, 0.0] # how much of each support is gone
var props: Array[Dictionary] = [] # of each support: low and up, the halves, lamp, was: how broken the support looks
var parts := [] # [point, point, thick, wide, where the thing lies in the end, box]. A point is (along in bays, 0 in front to 1 at the back, storey)
var mast := Node3D.new()
var body: StaticBody3D
var lamp: OmniLight3D
var lean := 0.0
var shakes := 0.0
var t := -1.0 # seconds since the last support broke
var down := 0 # storeys that lie on the floor
var below := 0 # enemies where the scaffold will fall
var dead := 0 # and who were there
var hit := {} # enemies the scaffold has hit
var groans := 0.0

# --- Where ---

func builds(plan: Dictionary, taken: Dictionary, b: Arena.Mason.Site) -> void:
	var spot_for := []
	for long: int in [2, 1]: # bays
		spot_for = await best_spot(plan, taken, long, b)
		if spot_for:
			break
	if not spot_for: # no floor is that full, but a floor without the objective would have no way up
		spot_for = [places(plan, taken, 1)[0], Vector2i.RIGHT, Vector2i.DOWN, 1]
	bays = spot_for[3]
	broken.resize(bays + 1)
	along = Vector3(spot_for[1].x, 0, spot_for[1].y)
	falls = Vector3(spot_for[2].x, 0, spot_for[2].y)
	foot = arena.cell_center(spot_for[0].x, spot_for[0].y)
	for i in bays * 2 + 1:
		for k in 2:
			var cell: Vector2i = spot_for[0] + spot_for[1] * i - spot_for[2] * k
			taken[cell] = Vector2i.ZERO
			if i % 2 == 0:
				solid.append(cell)
	add_child(mast)
	await frame(plan, b)
	for i in bays + 1:
		prop(i)
	lamp = Arena.lamp_of(Color("ffb030"), 8.0, 2.4, foot + along * BAY * bays / 2 + falls * 1.6 + Vector3.UP * 2.6)
	add_child(lamp)
	settle()

# The first cell, the way along the front, the way the scaffold falls, and how many bays. Nothing stands under the scaffold, and as little as possible where the scaffold falls.
func best_spot(plan: Dictionary, taken: Dictionary, long: int, b: Variant) -> Array:
	var best := []
	var least := 40.0
	var stairs: Rect2i = Arena.stairs_of(number).cells
	var cells := Floors.shuffled(plan.keys().filter(func(c: Vector2i) -> bool: return plan[c] == "." and c not in taken and not Floors.kept_clear(c, number)), str(rng.randi()))
	for from: Vector2i in cells:
		if b.tired(): await b.go
		for side: Vector2i in Floors.WAYS:
			var over := Vector2i(-side.y, side.x)
			var free := true
			for i in long * 2 + 1:
				for k in 2:
					var c := from + side * i - over * k
					free = free and plan.get(c, " ") == "." and c not in taken and not Floors.kept_clear(c, number)
			if not free:
				continue
			var worth := 0.0
			for i in range(-1, long * 2 + 2):
				for k in range(-2, 6):
					var c := from + side * i + over * k
					var what: String = plan.get(c, " ")
					var near := k < 2 or i in [-1, long * 2 + 1]
					worth += {"#": 2.0 if near else 7.0, "c": 0.4, " ": 1.0 if near else 5.0, "H": 4.0, "D": 4.0}.get(what, 0.0) + (3.0 if stairs.has_point(c) else 0.0) + (1.0 if c in taken else 0.0)
			if worth < least:
				least = worth
				best = [from, side, over, long]
	return best

# --- What stands there ---

func frame(plan: Dictionary, b: Arena.Mason.Site) -> void:
	for k in STOREYS:
		for row in 2:
			for i in bays + 1:
				if k or row: # the front stands on the supports
					pole(Vector3(i, row, k), Vector3(i, row, k + 1), 0.13, STEEL[0])
			for i in bays:
				pole(Vector3(i - 0.05, row, k + 1), Vector3(i + 1.05, row, k + 1), 0.1, STEEL[1])
				if k: # a railing
					pole(Vector3(i, row, k + 0.42), Vector3(i + 1, row, k + 0.42), 0.07, STEEL[2])
				if row and (i + k) % 2 == 0 or k and not row and rng.randf() < 0.5: # braces. In front nothing crosses the way of enemies who walk under the planks
					pole(Vector3(i, row, k), Vector3(i + 1, row, k + 1), 0.08, STEEL[2])
		for i in bays + 1:
			pole(Vector3(i, -0.14, k + 1), Vector3(i, 1.14, k + 1), 0.1, STEEL[1])
		for i in bays: # planks, and here and there a plank is missing
			for n in 5:
				if rng.randf() < 0.86:
					var at := 0.1 + n * 0.2
					var slips := rng.randf_range(-0.06, 0.06)
					part(Vector3(i + slips, at, k + 1.04), Vector3(i + 1 + slips, at, k + 1.04), 0.06, 0.36, WOOD[rng.randi() % 3])
			if k and rng.randf() < 0.45: # a tarp that hangs on the back
				part(Vector3(i + 0.5, 1.06, k), Vector3(i + 0.5, 1.06, k + 0.98), 0.03, BAY * 0.96, TARP[rng.randi() % 2])
		if b.tired(): await b.go
	for n in 3 * bays: # buckets, bags and bricks on the planks
		var at := Vector3(rng.randf_range(0.1, bays - 0.1), rng.randf_range(0.2, 0.8), 1.06 + n % STOREYS)
		part(at, at + Vector3(0, 0, [0.15, 0.08, 0.12][n % 3]), [0.34, 0.5, 0.4][n % 3], [0.34, 0.7, 0.6][n % 3], ["3a5a8a", "b8ae98", "8a3f2a"][n % 3])
	for p: Array in parts: # how the thing lies in the end: a little aside, and as high as what is there
		var at: Vector3 = foot + along * BAY * p[0].x + falls * (HIGH * p[0].z - DEEP * p[0].y)
		p[4] += Vector3.UP * (Arena.WALL_H if plan.get(Arena.cell_at(at), " ") == "#" else Arena.PARAPET_H if plan.get(Arena.cell_at(at), " ") == " " else 0.0)
		p[5] = [Transform3D(), Vector3.ONE * 0.1, p[5]]
	Arena.batch(mast, parts.map(func(p: Array) -> Array: return p[5]))
	var hard := []
	for i in bays + 1:
		hard.append([foot + along * BAY * i - falls * DEEP + Vector3.UP * STOREYS * HIGH / 2, Vector3(0.16, STOREYS * HIGH, 0.16)])
		hard.append([foot + along * BAY * i + Vector3.UP * (STOREYS + 1) * HIGH / 2, Vector3(0.16, (STOREYS - 1) * HIGH, 0.16)])
	for k in STOREYS:
		hard.append([foot + along * BAY * bays / 2 - falls * DEEP / 2 + Vector3.UP * (k + 1.03) * HIGH, (along * BAY * bays + falls * DEEP).abs() + Vector3.UP * 0.1])
	body = Arena.hard(mast, hard)

func pole(from: Vector3, to: Vector3, thick: float, color: String) -> void:
	part(from, to, thick, thick, color)

func part(from: Vector3, to: Vector3, thick: float, wide: float, color: String) -> void:
	var d := Arena.Dressing.new({}, 0)
	parts.append([from, to, thick, wide, Vector3(rng.randfn(0, 0.35), rng.randf_range(0.04, 0.42), rng.randfn(0, 0.35)), d.paint(color, 0.5 if color in STEEL else 0.0)])

# A support: a striped steel pole as thick as an arm, with a lamp, in two halves, because a support bends before the support breaks.
func prop(i: int) -> void:
	var root := Node3D.new()
	root.position = foot + along * BAY * i
	root.rotation.y = atan2(falls.x, falls.z)
	add_child(root)
	var halves := []
	for k in 2:
		var d := Arena.Dressing.new({}, 0)
		for n in 5:
			d.add(Vector3(0.24, HIGH / 10, 0.24), Vector3(0, (n + 0.5) * HIGH / 10 - k * HIGH / 2, 0), Arena.matte(Color("f0b81c" if (n + k) % 2 else "141416")))
		d.add(Vector3(0.56, 0.08, 0.56), Vector3(0, 0.04 if k == 0 else -0.04, 0), d.paint("5a5e64", 0.5))
		if k == 0:
			d.add(Vector3(0.34, 0.1, 0.34), Vector3(0, HIGH / 2 - 0.05, 0), d.paint("c4140c", 0.4))
		var half := Node3D.new()
		half.position.y = k * HIGH
		Arena.batch(half, d.boxes)
		root.add_child(half)
		halves.append(half)
	var light := Arena.mesh_box(Vector3(0.3, 0.3, 0.16), Arena.glow(Color("ff5a10"), 3.4), Vector3(0, -0.45, 0.2))
	halves[1].add_child(light)
	var hard := Arena.hard(root, [[Vector3(0, HIGH / 2, 0), Vector3(0.3, HIGH, 0.3)]])
	hard.set_meta("support", i)
	props.append({root = root, low = halves[0], up = halves[1], light = light, was = 0.0})

# --- How the scaffold leans and falls ---

# How far over storey k is, in radians.
func over(k: int) -> float:
	var on := clampf((t - LAGS * k) / FALLS, 0, 1)
	return lerpf(lean, PI / 2, pow(on, 2.7))

# Where each storey of the back row and of the front row is: [out towards the fall, up], from the foot of the front row.
func rows() -> Array:
	var at := Vector2(-DEEP, 0)
	var back := PackedVector2Array([at])
	for k in STOREYS:
		at += Vector2(sin(over(k)), cos(over(k))) * HIGH
		back.append(at)
	var front := PackedVector2Array()
	for k in STOREYS + 1:
		var off := Vector2(cos(over(mini(k, STOREYS - 1)) * 0.6), -sin(over(mini(k, STOREYS - 1)))) * DEEP
		front.append((back[k] + off).max(Vector2(-99, 0)))
	return [front, back]

func settle() -> void:
	var at := rows()
	for p: Array in parts:
		var ends := []
		for n in 2:
			var q: Vector3 = p[n]
			var k := mini(int(q.z), STOREYS - 1)
			var here := (at[0][k] as Vector2).lerp(at[0][k + 1], q.z - k).lerp((at[1][k] as Vector2).lerp(at[1][k + 1], q.z - k), q.y)
			var lies := smoothstep(HIGH * 0.7, 0.0, here.y) * float(t > 0)
			var bump := absf(sin((t - FALLS - LAGS * k) * 11)) * 0.3 * exp(-maxf(t - FALLS - LAGS * k, 0) * 7) if t > FALLS + LAGS * k else 0.0
			var off: Vector3 = p[4]
			ends.append(foot + along * (BAY * q.x + off.x * lies * (1 if n else 0.5)) + falls * (here.x + off.z * lies) + Vector3.UP * (maxf(here.y, off.y * lies) + bump))
		var way: Vector3 = ends[1] - ends[0]
		var long := way.length()
		if long < 0.01:
			continue
		way /= long
		var x := along if absf(way.dot(along)) < 0.9 else falls # a plank lies flat, and a tarp hangs along the front
		x = (x - way * x.dot(way)).normalized()
		var box: Array = p[5]
		box[3].set_instance_transform(box[4], Transform3D(Basis(x * p[3], way.cross(x) * p[2], way * long), (ends[0] + ends[1]) / 2))

func gone() -> int:
	return broken.filter(func(much: float) -> bool: return much >= 1).size()

# --- Playing ---

func line() -> String:
	if gone() < bays:
		return "BREAK THE STRIPED SUPPORTS  %d OF %d" % [gone(), bays + 1]
	return "ONE SUPPORT LEFT  %s BELOW" % ("NO ENEMY" if below == 0 else "1 ENEMY" if below == 1 else "%d ENEMIES" % below)

func share() -> float:
	return broken.reduce(func(sum: float, much: float) -> float: return sum + much, 0.0) / (bays + 1)

func next_place() -> Variant:
	var best: Variant = null
	for i in bays + 1:
		var here: Vector3 = props[i].root.global_position + Vector3.UP * 2.9
		if broken[i] < 1 and (best == null or here.distance_to(arena.player.position) < best[0].distance_to(arena.player.position)):
			best = [here, "SUPPORT", 5.0]
	return best

func met(what: Object, _at: Vector3, damage: float) -> void:
	if is_instance_valid(what) and what.has_meta("support") and is_ancestor_of(what):
		acts([what.get_meta("support"), clampf(damage / TOUGH, HITS[0], HITS[1])])

func shock(at: Vector3, reach: float, share_of := 1.0) -> void:
	for i in bays + 1:
		var low: Vector3 = props[i].root.global_position
		if Geometry3D.get_closest_point_to_segment(at, low, low + Vector3.UP * HIGH).distance_to(at) < reach:
			acts([i, clampf(share_of * (1.0 if share_of > 0.5 else 0.8), 0, 1)])

func does(v: Array) -> void:
	if arena.Coop.fits(v, [TYPE_INT, TYPE_FLOAT]) and v[0] in range(bays + 1):
		broken[v[0]] = minf(broken[v[0]] + clampf(v[1], 0, 1), 1)

func runs(delta: float) -> void:
	for p: Dictionary in props: # the lamps blink one after the other, and everything stands dark between two lamps
		p.light.visible = fmod(clock + props.find(p) * 0.25, 0.8) < 0.5
	if Engine.get_physics_frames() % 10 == 0:
		below = under().size()
		if leads(): # an enemy who flies against a support
			for i in bays + 1:
				for e: Node3D in arena.near(props[i].root.global_position, 1.5):
					if e.thrown and e.parts and is_instance_valid(e.parts[0]) and e.parts[0].linear_velocity.length() > 5:
						does([i, 0.5])
	show_props()
	sways(delta)
	if leads() and gone() > bays:
		finish()

# Every enemy where the scaffold will fall.
func under() -> Array:
	return arena.get_tree().get_nodes_in_group("enemies").filter(func(e: Node3D) -> bool: return e.health > 0 and is_under(e.global_position))

func is_under(at: Vector3, more := 0.5) -> bool:
	var off := at - to_global(foot)
	return absf(off.y) < 3 and off.dot(along) > -more and off.dot(along) < bays * BAY + more and off.dot(falls) > -DEEP - more and off.dot(falls) < STOREYS * HIGH - DEEP + more

func show_props() -> void:
	for i in props.size():
		var p := props[i]
		if p.was == broken[i]:
			continue
		var here: Vector3 = p.root.global_position + Vector3.UP * HIGH / 2
		var sparks = arena.burst(here + falls * 0.2, Color("ffd070"), 30, 0.045)
		sparks.shine = 3.5
		sparks.direction = falls + Vector3.UP * 0.5
		sparks.spread = 60
		sparks.fastest = 9
		arena.play("hull_hit", here, 1.25 - 0.4 * broken[i])
		shakes = maxf(shakes, 0.35)
		p.was = broken[i]
		for k in 2: # the support bends out under the weight
			p[["low", "up"][k]].rotation.x = broken[i] * 0.3 * (1 if k == 0 else -1)
		if broken[i] >= 1:
			snaps(i)

func snaps(i: int) -> void:
	var p := props[i]
	var here: Vector3 = p.root.global_position
	arena.only_here(func() -> void:
		for k in 2:
			var bar := Arena.mesh_box(Vector3(0.24, HIGH / 2, 0.24), Arena.matte(Color(["e8b414", "1a1a1c"][k])))
			arena.gib_body(bar, Transform3D(Basis(), here + Vector3.UP * (0.7 + k * 1.1)), AABB(Vector3(-0.12, -HIGH / 4, -0.12), Vector3(0.24, HIGH / 2, 0.24)), falls * randf_range(5, 9) + along * randfn(0, 2) + Vector3.UP * 3, bar.material_override)
		dust(here + Vector3.UP * HIGH, 24, 0.22)
		for k in STOREYS: # dust and grit out of every joint
			dust(here + Vector3.UP * HIGH * (k + 1) - falls * randf(), 12, 0.16)
		drops_things(3))
	p.root.queue_free()
	p.root = Node3D.new() # where the support was
	p.root.position = foot + along * BAY * i
	add_child(p.root)
	p.low = Node3D.new()
	p.up = Node3D.new()
	p.light = Node3D.new()
	for part_of: Node3D in [p.low, p.up, p.light]:
		p.root.add_child(part_of)
	arena.play("leg_shear", here + Vector3.UP, 1.1)
	arena.play("groan_steel", here + Vector3.UP * 5, 1.15 - 0.15 * gone())
	shakes = 1.6
	arena.player.rattle(clampf(1.4 - here.distance_to(arena.player.position) / 14, 0.25, 1.0))
	if gone() <= bays:
		arena.hud.announce("THE SCAFFOLD LEANS" if gone() < bays else "ONE SUPPORT LEFT\nWAIT FOR THE CROWD")

func dust(at: Vector3, many: int, size: float) -> void:
	var d = arena.burst(at, Color("b0a590").darkened(randf() * 0.4), many, size)
	d.direction = Vector3.DOWN
	d.spread = 35
	d.slowest = 0.5
	d.fastest = 4
	d.life = 1.5
	d.smallest = 0.3

# Buckets, bricks and bags fall off the planks, where the scaffold will fall: the player's warning.
func drops_things(many: int) -> void:
	for k in many:
		var size: Vector3 = [Vector3(0.3, 0.32, 0.3), Vector3(0.22, 0.1, 0.11), Vector3(1.4, 0.05, 0.26)][k % 3]
		var what := Arena.mesh_box(size, Arena.matte(Color(["3a5a8a", "8a3f2a", "8a6a42"][k % 3])))
		arena.game.add_child(what)
		what.global_position = to_global(foot + along * randf() * bays * BAY + falls * 0.6 + Vector3.UP * HIGH * randf_range(1.2, 3.8))
		arena.toss(what, falls * randf_range(0.5, 2.5) + Vector3.UP, "mag_drop" if k % 3 else "hull_hit")
		what.queue_free()

# The scaffold moves towards where so many supports let the scaffold go, and trembles for a moment after every hit.
func sways(delta: float) -> void:
	var to: float = LEANS[clampi(gone() + 3 - bays - 1 if gone() else 0, 0, 3)]
	if absf(to - lean) > 0.0005:
		lean = lerpf(lean, to, 1 - exp(-delta * 2.2))
		settle()
	if shakes > 0:
		shakes = maxf(shakes - delta, 0)
		mast.position = Vector3(randfn(0, 1), 0, randfn(0, 1)) * 0.02 * minf(shakes, 1)
	if gone():
		groans -= delta
		if groans <= 0:
			groans = randf_range(2.5, 5) / gone()
			shakes = maxf(shakes, 0.5)
			arena.play("yield_iron", to_global(foot) + Vector3.UP * 5, randf_range(0.8, 1.1), -5)
			arena.only_here(dust.bind(to_global(foot + along * randf() * bays * BAY + Vector3.UP * HIGH * randi_range(1, 3)), 9, 0.14))

func ends() -> void:
	broken.fill(1.0)
	show_props()
	t = 0.0
	dead = 0
	arena.hud.announce("GET OUT FROM UNDER THE SCAFFOLD", true)
	arena.play("groan_steel", to_global(foot) + Vector3.UP * 4, 0.7, 5)
	arena.player.rattle(0.9)
	lamp.hide()
	if is_instance_valid(body):
		body.queue_free()

func after(delta: float) -> void:
	if t < 0 or t > FALLS + LAGS * STOREYS + 1.5:
		return
	var before := t
	t += delta
	settle()
	if t < FALLS and int(t * 5) != int(before * 5):
		arena.only_here(func() -> void:
			dust(to_global(foot + along * randf() * bays * BAY + falls * rows()[0][3].x + Vector3.UP * rows()[0][3].y), 16, 0.2)
			drops_things(1))
		arena.player.rattle(0.15 + 0.5 * t / FALLS)
	for k in STOREYS: # one storey after the other slams on the floor
		var when := FALLS + LAGS * k - 0.1
		if before < when and t >= when:
			down = k + 1
			slams(k)
	if before < FALLS + 1 and t >= FALLS + 1:
		arena.hud.announce("%d UNDER THE STEEL" % dead if dead > 1 else "THE SCAFFOLD IS DOWN")

# Storey k hits the floor, and everybody who stands there dies.
func slams(k: int) -> void:
	var out := HIGH * (k + 0.5) - DEEP * 0.5
	var middle := to_global(foot + along * BAY * bays / 2 + falls * out)
	arena.only_here(func() -> void:
		for n in bays * 3:
			var at := to_global(foot + along * BAY * (n + 0.5) / 3 + falls * (out + randfn(0, 0.5)) + Vector3.UP * 0.2)
			var d = arena.burst(at, Color("a89c86").darkened(randf() * 0.35), 22, 0.34)
			d.direction = falls * 0.8 + along * randfn(0, 0.8) + Vector3.UP * 0.5
			d.spread = 50
			d.slowest = 2
			d.fastest = 8 + k
			d.damping = 6
			d.life = 1.7
			d.gravity = 0.5
			d.smallest = 0.3
			var s = arena.burst(at, Color("ffd070"), 16, 0.045)
			s.shine = 3.5
			s.direction = Vector3.UP + falls * 0.5
			s.spread = 60
			s.fastest = 9
			var chips = arena.burst(at, Color("6a5232"), 12, 0.1)
			chips.direction = Vector3.UP
			chips.spread = 50
			chips.fastest = 7
			chips.life = 1.1
		for n in 2:
			var size := Vector3(randf_range(1.2, 2.2), 0.06, 0.3)
			var plank := Arena.mesh_box(size, Arena.matte(Color(WOOD[n])))
			arena.gib_body(plank, Transform3D(Basis.from_euler(Vector3(randf(), randf() * 6, randf())), middle + along * randfn(0, BAY * 0.5) + Vector3.UP * 0.6), AABB(-size / 2, size), falls * randf_range(1, 6) + Vector3.UP * randf_range(4, 8), plank.material_override))
	arena.play(["leg_shear", "bent_girder", "wreck", "slab_crush"][k], middle, 0.9 - 0.06 * k, 3)
	arena.player.rattle(clampf(2.0 - middle.distance_to(arena.player.position) / 12, 0.4, 1.7))
	arena.mist.sweep(middle, 5.0)
	for i in range(-1, bays * 2 + 2): # crates break under the steel
		for aside: float in [-0.9, 0.9]:
			var at: Vector2i = arena.cell_of(middle + along * (i - bays) * Arena.CELL + falls * aside)
			if arena.map.get(at) == "c" and leads():
				arena.smash(at, falls)
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		var off := (e.global_position - to_global(foot)).dot(falls) - out
		if e in hit or e.health <= 0 or not is_under(e.global_position) or absf(off) > HIGH * 0.5 + 0.35 and not (k == 0 and off < 0):
			continue
		hit[e] = true
		dead += 1
		if arena.is_ours(e):
			arena.later.append([get_instance_id(), "crushed", [e]])
	var me: Node3D = arena.player
	var off := (me.global_position - to_global(foot)).dot(falls) - out
	if not me.down and is_under(me.global_position, 0.2) and absf(off) < HIGH * 0.5 + 0.1 and me not in hit:
		hit[me] = true
		me.hurt(mini(HURTS, me.health - 1), me.position - falls * 2)
		me.fall.knocked(falls)

# Blood in all directions, and not much left.
func crushed(e: Variant) -> void:
	if not is_instance_valid(e) or e.is_queued_for_deletion() or e.health <= 0:
		return
	if e.boss or e.giant:
		e.hurt(900)
		e.stagger(falls, 12)
		return
	arena.spray(e.position + Vector3.UP * 0.5, Vector3(randfn(0, 1), 0.7, randfn(0, 1)).normalized(), 2.6)
	arena.play("flatten", e.position, randf_range(0.85, 1.1))
	arena.mark(e.position + Vector3.UP * 0.02, Vector3.UP, 1.9)
	e.kick = Vector3.DOWN * 2 + falls
	e.hurt(e.health + 1)
	if e.pieces and not e.burst:
		arena.later.append([e.get_instance_id(), "blow_apart", [0.8]])

func shown() -> bool:
	return t > FALLS + LAGS * STOREYS + 1.4

func about() -> Array:
	return [Array(broken)]

func catch_up(v: Array) -> void:
	if v.size() == 1 and v[0] is Array and v[0].size() == bays + 1 and v[0].all(func(much: Variant) -> bool: return much is float):
		for i in bays + 1:
			broken[i] = clampf(v[0][i], 0, 1)

func is_over() -> void: # everything lies there
	t = FALLS + LAGS * STOREYS + 2
	settle()
	lamp.hide()
	for p in props:
		p.root.hide()
		for hard: StaticBody3D in p.root.find_children("*", "StaticBody3D", true, false):
			hard.queue_free()
	if is_instance_valid(body):
		body.queue_free()
