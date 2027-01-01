extends "res://game/job.gd"
# BURY THE DEAD, the objective of the graveyard: four open graves, real holes through the floor. An enemy who is thrown, kicked or blasted near a grave falls in, a stumbling enemy trips over the rim,
# and F rolls a dead body in. The enemy claws at the rim while the earth slides in, the mound closes, and the name on the headstone burns. When all graves are full the ground takes everybody
# who stands near a grave.

const MANY := 4
const WIDE := 0.62 # half of the hole, across and along, in metres
const LONG := 0.95
const DEEP := 1.3 # less than the player jumps, because the player can fall in as well
const CLOSES := 3.0 # seconds from the fall until the mound is shut
const DRAWS := 1.75 # metres from the middle of a grave in which a limp body falls towards the grave
const TRIPS := 1.55 # and in which an enemy who stumbles goes in
const ROLLS := 2.5 # and from which the player rolls a dead body in
const NAMES := ["RUTH", "AMOS", "EDITH", "SILAS", "MABEL", "ENOCH", "AGNES", "JONAS", "HESTER", "OTIS", "CLARA", "EZRA"]
const EMBER := "ff8a30"
const LANTERN := 1.5 # how bright the lantern beside an open grave is, and below the name of a full grave
const BURNS := 3.2

var at: Array[Vector3] = [] # the middle of each grave, on the floor
var turned: Array[float] = []
var full: Array[float] = [] # 0 open, up to 1 shut
var inside: Array[int] = [] # the tag of who lies in there, or 0
var roots: Array[Node3D] = []
var heaps: Array[Node3D] = [] # the earth beside the hole
var fills: Array[Node3D] = [] # the earth in the hole
var mounds: Array[Node3D] = [] # and over the hole, once the grave is shut
var names: Array[Label3D] = []
var lamps: Array[OmniLight3D] = []
var clods := [] # for each grave: what slides from the heap into the hole, as [mesh, from, to, when]
var sinking := [] # who goes down alive: [the enemy, seconds, how long, where]

func builds(plan: Dictionary, taken: Dictionary, b: Arena.Mason.Site) -> void:
	for cell in places(plan, taken, MANY):
		if b.tired(): await b.go
		solid.append(cell)
		at.append(arena.cell_center(cell.x, cell.y))
		turned.append(PI / 2 * (rng.randi() % 4))
		full.append(0.0)
		inside.append(0)
		grave(at[-1], turned[-1])

func grave(here: Vector3, turn: float) -> void:
	var half := Vector2(LONG, WIDE) if absf(sin(turn)) > 0.5 else Vector2(WIDE, LONG)
	opens(Rect2(Vector2(here.x, here.z) - half, half * 2))
	var root := Node3D.new()
	root.position = here
	root.rotation.y = turn
	add_child(root)
	roots.append(root)
	var d := Arena.Dressing.new({}, rng.randi())
	var walls := [[Vector3(-WIDE - 0.08, -DEEP / 2 - 0.02, 0), Vector3(0.16, DEEP, LONG * 2 + 0.32)], [Vector3(WIDE + 0.08, -DEEP / 2 - 0.02, 0), Vector3(0.16, DEEP, LONG * 2 + 0.32)],
		[Vector3(0, -DEEP / 2 - 0.02, -LONG - 0.08), Vector3(WIDE * 2, DEEP, 0.16)], [Vector3(0, -DEEP / 2 - 0.02, LONG + 0.08), Vector3(WIDE * 2, DEEP, 0.16)],
		[Vector3(0, -DEEP - 0.08, 0), Vector3(WIDE * 2 + 0.32, 0.16, LONG * 2 + 0.32)]]
	for w: Array in walls:
		d.boxes.append([Transform3D(Basis(), w[0]), w[1], arena.mud])
	for k in 26: # layers, stones and roots in the walls of the hole
		var side := k % 2 * 2 - 1.0
		var low := rng.randf_range(-DEEP + 0.05, -0.12)
		var along := rng.randf_range(-0.95, 0.95)
		var size := Vector3(0.05, rng.randf_range(0.05, 0.14), rng.randf_range(0.1, 0.34))
		if k % 4 < 2:
			d.add(size, Vector3(side * WIDE, low, along * LONG * 0.85), [arena.dirt, arena.mud, arena.stone][k % 3])
		else:
			d.add(Vector3(size.z, size.y, size.x), Vector3(along * WIDE * 0.8, low, side * LONG), [arena.dirt, arena.planks, arena.dirt][k % 3])
	for k in 20: # the rim: trodden earth all around, lower at the side without the heap
		var way := TAU * k / 20
		var out := Vector3(signf(cos(way)) * minf(absf(cos(way)) * 1.5, 1) * (WIDE + 0.13), 0, signf(sin(way)) * minf(absf(sin(way)) * 1.5, 1) * (LONG + 0.13))
		d.add(Vector3(rng.randf_range(0.18, 0.36), rng.randf_range(0.05, 0.13), rng.randf_range(0.2, 0.4)).snappedf(0.02), out + Vector3(rng.randf_range(-0.04, 0.04), 0.03, 0), [arena.dirt, arena.mud][k % 2],
			Vector3(rng.randf_range(-0.15, 0.15), rng.randf() * TAU, rng.randf_range(-0.15, 0.15)))
	var spade := Vector3(-WIDE - 0.34, 0, 0.62)
	d.add(Vector3(0.05, 1.05, 0.05), spade + Vector3(0.02, 0.72, 0), arena.planks, Vector3(0.12, 0, 0.14))
	d.add(Vector3(0.24, 0.05, 0.05), spade + Vector3(-0.06, 1.25, 0.06), arena.planks, Vector3(0.12, 0, 0.14))
	d.add(Vector3(0.24, 0.34, 0.03), spade + Vector3(0.1, 0.1, -0.06), arena.slate, Vector3(0.12, 0, 0.14))
	var lantern := Vector3(-WIDE - 0.3, 0, -0.55) # the gravedigger's, so that an open grave shows from afar
	for box: Array in [[Vector3(0.2, 0.05, 0.2), 0.03], [Vector3(0.14, 0.2, 0.14), 0.15], [Vector3(0.2, 0.05, 0.2), 0.27], [Vector3(0.08, 0.07, 0.08), 0.33]]:
		d.add(box[0], lantern + Vector3.UP * box[1], d.paint("26221c", 0.6) if box[1] != 0.15 else d.lit(EMBER, 3.0))
	var stone := Vector3(0, 0, -LONG - 0.42)
	for box: Array in [[Vector3(1.16, 0.16, 0.42), 0.08], [Vector3(0.96, 1.0, 0.2), 0.62], [Vector3(0.76, 0.16, 0.2), 1.18], [Vector3(0.44, 0.1, 0.2), 1.3]]:
		d.add(box[0], stone + Vector3.UP * box[1], [arena.stone, arena.builder.pale][int(box[1] > 0.1)])
	Arena.batch(root, d.boxes)
	Arena.hard(root, walls + [[stone + Vector3.UP * 0.65, Vector3(1.0, 1.3, 0.24)]])
	var name_on := Label3D.new()
	name_on.text = NAMES[(rng.randi() % 3) * MANY + roots.size() - 1]
	name_on.font = Arena.Hud.Letters.heavy
	name_on.font_size = 96
	name_on.pixel_size = 0.2 / (96 * 0.714)
	name_on.outline_size = 0
	name_on.modulate = Color("1c1d1a")
	name_on.position = stone + Vector3(0, 0.86, 0.108)
	root.add_child(name_on)
	names.append(name_on)
	heaps.append(heap(root, Vector3(WIDE + 0.72, 0, 0.05), Vector3(0.52, 0.85, LONG * 1.05), 60))
	fills.append(heap(root, Vector3.ZERO, Vector3(WIDE * 0.86, 0.1, LONG * 0.86), 22))
	fills[-1].add_child(Arena.mesh_box(Vector3(WIDE * 2, DEEP, LONG * 2), arena.dirt, Vector3.DOWN * (DEEP / 2 - 0.02)))
	mounds.append(heap(root, Vector3.ZERO, Vector3(WIDE * 1.25, 0.8, LONG * 1.12), 70))
	fills[-1].hide()
	mounds[-1].hide()
	var mine := []
	for k in 16:
		var size := Vector3.ONE * rng.randf_range(0.1, 0.24)
		var clod := Arena.mesh_box(size.snappedf(0.04), [arena.dirt, arena.mud][k % 2])
		clod.hide()
		root.add_child(clod)
		mine.append([clod, Vector3(WIDE + rng.randf_range(0.2, 0.7), rng.randf_range(0.2, 0.5), rng.randf_range(-0.8, 0.8)), Vector3(rng.randf_range(-0.4, 0.45), 0, rng.randf_range(-0.75, 0.75)), rng.randf_range(0.02, 0.75)])
	clods.append(mine)
	var lamp := Arena.lamp_of(Color(EMBER), 5.0, LANTERN, lantern + Vector3(0, 0.75, 0))
	root.add_child(lamp)
	lamps.append(lamp)

# The floor gets a real hole: the slab there is laid again in four pieces around the hole.
func opens(hole: Rect2) -> void:
	var root := get_parent()
	for shape: CollisionShape3D in root.get_node("solid%d" % Arena.WORLD).get_children():
		var size: Vector3 = shape.shape.size
		var all := Rect2(shape.position.x - size.x / 2, shape.position.z - size.z / 2, size.x, size.z)
		if shape.position.y > 0 or not is_equal_approx(size.y, Arena.SLAB_H) or not all.encloses(hole):
			continue
		for m in root.get_children():
			if m is MeshInstance3D and m.position.is_equal_approx(shape.position) and m.mesh == Arena.box_mesh(size):
				for r: Rect2 in [Rect2(all.position, Vector2(all.size.x, hole.position.y - all.position.y)), Rect2(Vector2(all.position.x, hole.end.y), Vector2(all.size.x, all.end.y - hole.end.y)),
						Rect2(all.position.x, hole.position.y, hole.position.x - all.position.x, hole.size.y), Rect2(hole.end.x, hole.position.y, all.end.x - hole.end.x, hole.size.y)]:
					if r.size.x > 0.01 and r.size.y > 0.01:
						arena.builder.slab(root, r, m.material_override)
				m.free()
				break
		shape.free()
		return

# Loose earth, highest in the middle. half: how far the heap reaches from the middle, and how high.
func heap(on: Node3D, middle: Vector3, half: Vector3, many: int) -> Node3D:
	var root := Node3D.new()
	root.position = middle
	on.add_child(root)
	var d := Arena.Dressing.new({}, rng.randi())
	for k in many:
		var way := k * 2.4
		var far := sqrt((k + 0.5) / many)
		var high := half.y * (1 - far * far * 0.85)
		var size := Vector3(rng.randf_range(0.24, 0.42), high + 0.06, rng.randf_range(0.24, 0.42))
		d.add(size, Vector3(cos(way) * far * half.x, high / 2 - 0.02, sin(way) * far * half.z), [arena.dirt, arena.mud, arena.dirt][k % 3], Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, rng.randf_range(-0.12, 0.12)))
	Arena.batch(root, d.boxes)
	return root

# --- What the player has to do ---

func line() -> String:
	return "BURY THE DEAD  %d OF %d GRAVES FULL" % [buried(), at.size()]

func share() -> float:
	return full.reduce(func(sum: float, much: float) -> float: return sum + much, 0.0) / maxi(at.size(), 1)

func buried() -> int:
	return full.filter(func(much: float) -> bool: return much >= 1).size()

func next_place() -> Variant:
	var best: Variant = null
	for i in at.size():
		var here := to_global(at[i]) + Vector3.UP * 1.7
		if full[i] <= 0 and (best == null or here.distance_to(arena.player.position) < best[0].distance_to(arena.player.position)):
			best = [here, "OPEN GRAVE", 3.5]
	return best

# A dead body beside an open grave, right before the player: [the grave, the body], or nothing.
func at_hand() -> Array:
	for i in at.size():
		if full[i] <= 0 and to_global(at[i]).distance_to(arena.player.position) < ROLLS + 2:
			for e: Node3D in arena.near(to_global(at[i]), ROLLS, "bodies"):
				if e.parts and not e.boss and is_at(e.parts[0].global_position, 2.2, 0.5):
					return [i, e]
	return []

func prompt() -> String:
	return "[F] ROLL THE BODY INTO THE GRAVE" if at_hand() else ""

func use() -> void:
	var found := at_hand()
	if found:
		arena.play("shield_boot", found[1].position, 0.8, -2)
		arena.player.body.speed += Vector3(0, -0.5, -1.2)
		acts([found[0], found[1].tag])

func does(v: Array) -> void:
	if arena.Coop.fits(v, [TYPE_INT, TYPE_INT]) and v[0] in range(at.size()) and full[v[0]] <= 0:
		var e: Variant = by_tag(v[1])
		if e and e.parts and e.position.distance_to(to_global(at[v[0]])) < ROLLS + 1:
			rolls(e, to_global(at[v[0]]), 5.0)

func by_tag(tag: int) -> Variant:
	for group: String in ["enemies", "bodies"]:
		for e: Node3D in get_tree().get_nodes_in_group(group):
			if e.tag == tag:
				return e
	return null

# --- Into the grave ---

func runs(delta: float) -> void:
	if leads():
		for i in at.size():
			if full[i] <= 0:
				draws(i)
	shuts(delta)
	if leads() and buried() == at.size() and clock > 1:
		finish()

func in_hole(i: int, where: Vector3, more := 0.0) -> bool:
	var off := roots[i].to_local(where)
	return absf(off.x) < WIDE + more and absf(off.z) < LONG + more

# An enemy near the grave who is off the feet or about to fall goes in.
func draws(i: int) -> void:
	var here := to_global(at[i])
	if in_hole(i, arena.player.position) and arena.player.position.y < here.y - 0.2: # nobody is buried on top of the player
		return
	for e: Node3D in arena.near(here, 3.0) + arena.near(here, 3.0, "bodies"):
		if e.boss or e.giant or e.rising > 0 or e.clutch or e.clinging or e.held > 0 or e.frozen > 0:
			continue
		if e.parts:
			var chest: RigidBody3D = e.parts[0]
			var off := (here - chest.global_position) * Vector3(1, 0, 1)
			if in_hole(i, chest.global_position) and chest.global_position.y < here.y + 0.1:
				falls_in(i, e)
				return
			var flies := chest.linear_velocity.length()
			if off.length() < DRAWS and chest.global_position.y < here.y + 2.2 and flies > 1.0:
				rolls(e, here, clampf(flies, 3.0, 6.0))
		elif e.health > 0 and in_hole(i, e.position) and e.position.y < here.y - 0.3:
			falls_in(i, e)
			return
		elif e.health > 0 and (e.reeling > 0 or e.upset) and ((here - e.position) * Vector3(1, 0, 1)).length() < TRIPS:
			arena.play_for_all("rim_stagger", e.position)
			e.limp()
			e.thrown = true
			rolls(e, here, 4.0)

# Over the floor and down. The speed the body had is gone, or the body would fly over the hole.
func rolls(e: Node3D, here: Vector3, fast: float) -> void:
	e.toss_time = 0.0
	e.goals = []
	e.ram = 0
	e.resting = 0.0
	e.touched = 2.0
	for b: RigidBody3D in e.parts:
		var off := (here - b.global_position) * Vector3(1, 0, 1)
		b.sleeping = false
		b.linear_velocity = b.linear_velocity.lerp(off.limit_length(1) * fast + Vector3.UP * (1.6 if off.length() > 0.8 and b.global_position.y < here.y + 0.45 else minf(b.linear_velocity.y, -1.5)), 0.3)

func falls_in(i: int, e: Node3D) -> void:
	inside[i] = e.tag
	full[i] = 0.001
	sinks(i, e)

# The enemy comes to the feet at the bottom of the grave and wants out again, and the earth is faster. A dead body only lies there.
func sinks(i: int, e: Node3D) -> void:
	var here := to_global(at[i])
	arena.play("grave_mouth", here, 0.9, 2)
	arena.play("backfall", here, 0.9)
	arena.dig(here, 1.6)
	if here.distance_to(arena.player.position) < 9:
		arena.player.rattle(0.35)
	if e.health > 0:
		goes_down(e, here, CLOSES * 0.9)

func goes_down(e: Node3D, here: Vector3, secs: float) -> void:
	if e.parts:
		e.Ragdoll.gather(e)
		for i in e.own:
			e.pieces[i].node.transform = e.pieces[i].get("rest", e.pieces[i].node.transform)
		e.set_hull()
		e.hull.disabled = false
	e.thrown = false
	e.velocity = Vector3.ZERO
	e.haste = 0.0
	e.ground = here.y
	e.rising = e.RISE * 0.5
	e.position = Vector3(here.x, here.y - e.DEPTH * e.size * 0.6, here.z)
	e.reset_physics_interpolation()
	arena.play("scream", here + Vector3.UP, e.throat * 0.9, 2, e)
	sinking.append([e, 0.0, secs])

func shuts(delta: float) -> void:
	for s: Array in sinking.duplicate():
		if not is_instance_valid(s[0]) or s[0].health <= 0:
			sinking.erase(s)
			continue
		s[1] += delta
		var u: float = s[1] / s[2]
		s[0].rising = s[0].RISE * (1 - clampf(0.5 - 0.42 * u * u + 0.07 * sin(s[1] * 7), 0.05, 0.6)) # up a little with each pull, and further down after each
		if u >= 1:
			sinking.erase(s)
			if leads() or arena.is_ours(s[0]):
				s[0].doomed = true
				s[0].spared = 0
				s[0].hurt(maxi(s[0].health, 1))
	for i in at.size():
		if full[i] <= 0 or full[i] >= 1:
			continue
		var was := full[i]
		full[i] = minf(full[i] + delta / CLOSES, 1)
		shows(i)
		var here := to_global(at[i])
		if floori(was * 7) != floori(full[i] * 7):
			arena.play("spade_earth", here, randf_range(0.75, 0.95), 1)
			arena.only_here(func() -> void:
				var dust = arena.burst(here + Vector3.UP * 0.1, Color("4a3826"), 16, 0.08)
				dust.direction = Vector3.UP
				dust.fastest = 2.4)
		if full[i] >= 1:
			closed(i)

# How a grave looks when that much of the grave is shut.
func shows(i: int) -> void:
	var much := full[i]
	var slides := smoothstep(0.1, 0.8, much)
	heaps[i].scale = Vector3(1 - 0.25 * slides, 1 - 0.86 * slides, 1)
	fills[i].visible = much > 0.1 and much < 1
	fills[i].position.y = lerpf(-DEEP, -0.04, slides)
	mounds[i].visible = much > 0.72
	mounds[i].scale.y = maxf(smoothstep(0.7, 1.0, much), 0.02)
	for c: Array in clods[i]:
		var t: float = (much - c[3]) / 0.16
		c[0].visible = t > 0 and t < 1
		if c[0].visible:
			c[0].position = c[1].lerp(c[2] + Vector3.UP * (fills[i].position.y), t) + Vector3.UP * 0.5 * sin(t * PI) * (1 - t)
			c[0].rotation = Vector3(t * 5, c[3] * 9, t * 3)
	var burns := smoothstep(0.9, 1.0, much)
	names[i].modulate = Color("1c1d1a").lerp(Color(3.2, 1.5, 0.4), burns)
	lamps[i].light_energy = lerpf(LANTERN, BURNS, burns)

func closed(i: int) -> void:
	var here := to_global(at[i])
	if leads():
		var e: Variant = by_tag(inside[i])
		if e and e.health <= 0 and in_hole(i, e.position, 0.6):
			arena.mason.clear_body(e)
	arena.play("headstone", here, 0.9, 2)
	arena.play("buried_bell", here, 0.9 + 0.08 * buried(), 2)
	arena.play("grave_seal", here)
	arena.dig(here, 2.0)
	if here.distance_to(arena.player.position) < 14:
		arena.player.rattle(0.45)
	arena.only_here(func() -> void:
		var sparks = arena.burst(roots[i].to_global(Vector3(0, 0.9, -LONG - 0.25)), Color("ffb060"), 34, 0.04)
		sparks.fastest = 4
		sparks.life = 0.9)

# --- The end ---

func ends() -> void:
	arena.hud.announce("THE DEAD ARE BURIED")
	arena.play("reckoning", null, 0.9)
	arena.play("rim_quake", null, 0.9)
	arena.player.rattle(1.0)
	arena.city.bolt.glow(0.7)
	for i in at.size():
		full[i] = 1.0
		shows(i)
		var here := to_global(at[i])
		arena.only_here(func() -> void:
			for big in [true, false]:
				var ring = arena.burst(here + Vector3.UP * 0.3, Color("4a3826") if big else Color("ffb060"), 50, 0.14 if big else 0.05)
				ring.direction = Vector3.UP
				ring.spread = 60
				ring.fastest = 9
				ring.life = 1.1)
		if leads():
			for e: Node3D in arena.near(here, 7.0): # the ground opens under everybody around
				if e.health > 0 and not e.boss and not e.giant and e.rising <= 0 and not e.clutch and not e.clinging and not sinking.any(func(s: Array) -> bool: return s[0] == e):
					arena.dig(Vector3(e.position.x, here.y, e.position.z), 1.8)
					goes_down(e, Vector3(e.position.x, here.y, e.position.z), randf_range(1.6, 2.6))

func after(delta: float) -> void:
	shuts(delta)

func about() -> Array:
	return [Array(full), Array(inside)]

func catch_up(v: Array) -> void:
	if v.size() != 2 or not v[0] is Array or not v[1] is Array or v[0].size() != at.size() or v[1].size() != at.size() or not v[0].all(func(much: Variant) -> bool: return much is float) \
			or not v[1].all(func(tag: Variant) -> bool: return tag is int):
		return
	for i in at.size():
		if v[0][i] > 0 and full[i] <= 0 and v[0][i] < 0.5: # the grave has just begun to shut on the other machine
			inside[i] = v[1][i]
			full[i] = 0.001
			var e: Variant = by_tag(v[1][i])
			if e:
				sinks(i, e)
		elif v[0][i] >= 1 and full[i] < 1 and full[i] <= 0:
			full[i] = 1.0
			shows(i)

func is_over() -> void:
	for i in at.size():
		full[i] = 1.0
		shows(i)
		lamps[i].hide()
		names[i].modulate = Color("8a5a30")
