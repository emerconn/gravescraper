extends "res://game/job.gd"
# NO PAPER LEAVES THIS FLOOR, the objective of the offices: four boxes of files stand on shelves in far rooms. The player carries one box after the other under the left arm (lug.gd, kind `files`
# in loose.gd) to the big shredder and feeds the box in with F kept down. The machine is loud: every enemy around comes, and each box brings more enemies. Meanwhile phones ring, near the next box:
# some enemies run there until the phone gives up, or the player picks up or shoots the phone. An enemy who sees the player forgets every noise. An enemy whose body the player throws into the rollers is torn up like the paper.
# The last box is too much: the machine runs wild, takes the first enemy who comes near by the arms, and blows up.

const MANY := 4
const PHONES := 4
const TAKES := 3.2 # seconds with F down until a box is empty
const MOUTH := Vector3(0, 1.34, 0.1) # where the rollers are, as the machine sees the place
const HEARD := 30.0 # metres that the machine is heard,
const NEAR := 16.0 # and a phone. Only every other enemy cares about a phone
const WARY := 11.0 # metres: an enemy who sees the player that near cares about nothing else
const RINGS := 9.0 # seconds until a phone that nobody picks up gives up
const QUIET := [14.0, 24.0] # seconds from one call to the next
const WILD := 6.0 # seconds that the machine waits for an enemy at the end
const PULLS := 2.0 # and seconds that the rollers need for the enemy
const WORDS := ["\"Is anyone still there?\"", "\"Did you burn my file?\"", "\"You are late for work.\"", "\"I can hear you breathe.\"", "\"Stay at your desk.\""]
const PAPER := "e8e4d4"

var shelves := [] # {at, front, box: the box on the shelf, out: a player has taken the box}
var phones := [] # {at, front, root, horn, lamp, gone, calls: where the enemies go}
var machine: Node3D
var at := Vector3.ZERO
var front := Vector3.BACK
var rollers: Array[Node3D] = []
var hot: Arena.Paint # what the rollers glow with
var panel: Arena.Paint
var heap: Node3D # of strips, beside the machine
var eaten := 0
var fed := 0.0 # how much of the box in the machine is gone, 0-1
var seen := 0 # boxes, so the hand knows when the box is empty
var runs_on := 0.0 # seconds that the machine still turns
var spin := 0.0
var rings := -1 # which phone
var quiet := 7.0
var rung := 0.0 # seconds that the phone has rung
var missed := 0.0 # seconds that a box has been lost
var victim: Variant = null # who has an arm in the rollers
var caught := -1.0 # seconds since then
var blown := false

func builds(plan: Dictionary, taken: Dictionary, b: Arena.Mason.Site) -> void:
	var cells := places(plan, taken, 1 + MANY + PHONES, true)
	var far := func(cell: Vector2i) -> float: return cells.reduce(func(sum: float, other: Vector2i) -> float: return sum + Vector2(other - cell).length(), 0.0)
	cells.sort_custom(func(a: Vector2i, c: Vector2i) -> bool: return far.call(a) < far.call(c))
	for i in cells.size():
		if b.tired(): await b.go
		solid.append(cells[i])
		var wall := wall_by(plan, cells[i])
		var out := -Vector3(wall.x, 0, wall.y) if wall else Vector3.BACK
		var here: Vector3 = arena.cell_center(cells[i].x, cells[i].y)
		if i == 0:
			at = here - out * 0.3
			front = out
			puts_machine()
		elif i >= cells.size() - MANY: # the boxes are the furthest from the machine
			puts_shelf(here - out * 0.68, out)
		else:
			puts_phone(here - out * 0.5, out)

func stands(here: Vector3, out: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = here
	root.rotation.y = atan2(out.x, out.z)
	add_child(root)
	return root

# A green steel box as high as a chest, with a funnel on top, two rollers full of teeth in the funnel, and a chute for the strips.
func puts_machine() -> void:
	machine = stands(at, front)
	var d := Arena.Dressing.new({}, rng.randi())
	var steel := d.paint("3f5a50", 0.35, "worn")
	var bare := d.paint("7d8488", 0.9, "gunmetal")
	var black := d.paint("14161a", 0.2, "worn")
	for side: float in [-1, 1]:
		d.add(Vector3(0.16, 0.14, 1.0), Vector3(side * 0.6, 0.07, 0), black) # feet
		d.add(Vector3(0.1, 0.34, 0.96), Vector3(side * 0.74, 1.36, 0.1), steel, Vector3(0, 0, -side * 0.38)) # the funnel
		d.add(Vector3(0.08, 0.26, 0.5), Vector3(side * 0.56, 1.26, 0.1), bare) # what the rollers turn in
		d.add(Vector3(0.06, 0.5, 0.06), Vector3(side * 0.79, 0.7, 0.52), bare)
	d.add(Vector3(1.5, 1.05, 0.98), Vector3(0, 0.66, 0), steel)
	d.add(Vector3(1.56, 0.09, 1.04), Vector3(0, 0.2, 0), black)
	d.add(Vector3(1.24, 0.02, 0.6), Vector3(0, 1.2, 0.1), d.paint("050607"))
	d.add(Vector3(1.5, 0.34, 0.1), Vector3(0, 1.37, -0.36), steel, Vector3(0.38, 0, 0))
	d.add(Vector3(1.5, 0.22, 0.08), Vector3(0, 1.3, 0.53), steel, Vector3(-0.5, 0, 0))
	for k in 9: # black and yellow
		d.add(Vector3(0.1, 0.12, 0.02), Vector3(-0.66 + k * 0.165, 1.1, 0.5), d.paint("d8a81c" if k % 2 else "16161a"), Vector3(0, 0, 0.5))
	d.add(Vector3(0.5, 0.36, 0.03), Vector3(-0.38, 0.78, 0.5), bare)
	d.add(Vector3(0.36, 0.2, 0.02), Vector3(-0.38, 0.8, 0.52), d.paint("c8c4b4"))
	d.add(Vector3(0.28, 0.03, 0.02), Vector3(-0.38, 0.84, 0.533), d.paint("b01c18"))
	d.add(Vector3(0.28, 0.03, 0.02), Vector3(-0.38, 0.77, 0.533), d.paint("16161a"))
	d.add(Vector3(0.44, 0.3, 0.06), Vector3(0.4, 0.5, 0.5), black) # where the strips come out
	d.add(Vector3(0.5, 0.05, 0.3), Vector3(0.4, 0.34, 0.62), bare, Vector3(0.4, 0, 0))
	d.add(Vector3(0.12, 2.6, 0.12), Vector3(-0.62, 2.7, -0.42), bare) # the cable comes out of the ceiling
	d.add(Vector3(0.3, 0.44, 0.16), Vector3(-0.62, 1.66, -0.42), black)
	Arena.batch(machine, d.boxes)
	panel = Arena.glow(Color("40ff60"), 3.0).duplicate()
	for k in 2:
		machine.add_child(Arena.mesh_box(Vector3(0.1, 0.1, 0.04), panel, Vector3(0.22 + k * 0.3, 0.84, 0.5)))
	machine.add_child(Arena.mesh_box(Vector3(0.14, 0.14, 0.06), panel, Vector3(-0.62, 1.74, -0.32)))
	hot = Arena.Paint.thing("gunmetal", Color("9aa0a4"), 0.7, 0.4).duplicate()
	for side: float in [-1, 1]:
		var roller := Node3D.new()
		roller.position = MOUTH + Vector3(0, -0.06, side * 0.14)
		machine.add_child(roller)
		var all := Node3D.new()
		all.add_child(Arena.mesh_box(Vector3(1.06, 0.16, 0.16), hot))
		var turned := Arena.mesh_box(Vector3(1.052, 0.16, 0.16), hot)
		turned.rotation.x = PI / 4
		all.add_child(turned)
		for k in 15: # teeth in a spiral
			var tooth := Arena.mesh_box(Vector3(0.035, 0.1, 0.05), hot, Vector3(-0.49 + k * 0.07, 0, 0) + Vector3(0, cos(k * 1.1), sin(k * 1.1)) * 0.12)
			tooth.rotation.x = k * 1.1
			all.add_child(tooth)
			var other := Arena.mesh_box(Vector3(0.035, 0.1, 0.05), hot, Vector3(-0.49 + k * 0.07, 0, 0) - Vector3(0, cos(k * 1.1), sin(k * 1.1)) * 0.12)
			other.rotation.x = k * 1.1
			all.add_child(other)
		Arena.shadeless(all)
		roller.add_child(all)
		rollers.append(roller)
	heap = Node3D.new()
	heap.position = Vector3(0.42, 0, 0.86)
	machine.add_child(heap)
	var strips := Arena.Dressing.new({}, rng.randi())
	for k in 70:
		var out := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf())
		strips.add(Vector3(0.02, 0.012, rng.randf_range(0.14, 0.34)), Vector3(out.x * 0.5, 0.02 + 0.42 * (1 - out.length()) * rng.randf(), out.y * 0.34), strips.paint([PAPER, "d8d2bc", "f4f0e4"][k % 3]), Vector3(rng.randf_range(-0.7, 0.7), rng.randf() * TAU, 0))
	Arena.batch(heap, strips.boxes)
	heap.hide()
	Arena.hard(machine, [[Vector3(0, 0.66, 0), Vector3(1.5, 1.32, 1.0)], [Vector3(0, 1.42, -0.42), Vector3(1.5, 0.3, 0.1)]])

func puts_shelf(here: Vector3, out: Vector3) -> void:
	var root := stands(here, out)
	var d := Arena.Dressing.new({}, rng.randi())
	var steel := d.paint("59626a", 0.6)
	for x: float in [-0.84, 0.84]:
		for z: float in [-0.2, 0.2]:
			d.add(Vector3(0.05, 2.3, 0.05), Vector3(x, 1.15, z), steel)
	for y: float in [0.14, 0.95, 1.72, 2.28]:
		d.add(Vector3(1.74, 0.04, 0.48), Vector3(0, y, 0), steel)
	for row: Array in [[0.16, [-0.56, -0.1, 0.44]], [1.74, [-0.52, 0.02, 0.5]], [0.97, [-0.6, 0.62]]]: # old files that nobody wants
		for x: float in row[1]:
			var size := Vector3(rng.randf_range(0.3, 0.42), rng.randf_range(0.2, 0.36), 0.34)
			d.add(size, Vector3(x, row[0] + size.y / 2, rng.randf_range(-0.03, 0.03)), d.paint(["6a5334", "54483a", "74603e"][rng.randi() % 3]), Vector3(0, rng.randf_range(-0.12, 0.12), 0))
			d.add(Vector3(0.14, 0.08, 0.01), Vector3(x, row[0] + 0.12, 0.19), d.paint("c8c4b4"))
	d.add(Vector3(0.5, 0.02, 0.1), Vector3(0, 0.975, 0.2), d.paint("b01c18")) # red tape where the box stands
	Arena.batch(root, d.boxes)
	Arena.hard(root, [[Vector3(0, 1.15, 0), Vector3(1.74, 2.3, 0.5)]])
	var box: Node3D = arena.Loose.look("files")
	box.position = Vector3(0, 0.97 + 0.17, 0.04)
	root.add_child(box)
	shelves.append({at = here, front = out, box = box, out = false})

func puts_phone(here: Vector3, out: Vector3) -> void:
	var root := stands(here, out)
	var d := Arena.Dressing.new({}, rng.randi())
	d.add(Vector3(1.4, 0.06, 0.72), Vector3(0, 0.76, 0), d.paint("7a6248"))
	d.add(Vector3(0.42, 0.72, 0.62), Vector3(-0.46, 0.37, 0), d.paint("3b414b", 0.3))
	for k in 3:
		d.add(Vector3(0.2, 0.03, 0.03), Vector3(-0.46, 0.2 + k * 0.22, 0.325), d.paint("a4a8ae", 0.8))
	for z: float in [-0.3, 0.3]:
		d.add(Vector3(0.05, 0.74, 0.05), Vector3(0.64, 0.37, z), d.paint("3b414b", 0.3))
	for k in 4:
		d.add(Vector3(0.21, 0.01, 0.3), Vector3(-0.42 + rng.randf() * 0.2, 0.795 + k * 0.006, rng.randf_range(-0.1, 0.1)), d.paint("c8c4b4"), Vector3(0, rng.randf_range(-0.6, 0.6), 0))
	Arena.batch(root, d.boxes)
	var set_ := Node3D.new() # the phone: a black body, a dial, and a horn that lies across
	set_.position = Vector3(0.3, 0.79, 0.06)
	set_.rotation.y = rng.randf_range(-0.3, 0.3)
	root.add_child(set_)
	var p := Arena.Dressing.new({}, 1)
	p.edge = 0.01
	var shell := p.paint("16171b", 0.5, "gunmetal")
	p.add(Vector3(0.28, 0.07, 0.24), Vector3(0, 0.035, 0), shell)
	p.add(Vector3(0.22, 0.06, 0.16), Vector3(0, 0.09, -0.02), shell)
	p.add(Vector3(0.12, 0.012, 0.12), Vector3(0, 0.085, 0.07), p.paint("c8c4b4"), Vector3(0.5, 0, 0))
	p.add(Vector3(0.05, 0.016, 0.05), Vector3(0, 0.088, 0.072), p.paint("b01c18"), Vector3(0.5, 0, 0))
	for side: float in [-1, 1]:
		p.add(Vector3(0.04, 0.05, 0.05), Vector3(side * 0.075, 0.135, -0.03), shell)
	Arena.batch(set_, p.boxes)
	var horn := Node3D.new()
	horn.position = Vector3(0, 0.17, -0.03)
	set_.add_child(horn)
	var h := Arena.Dressing.new({}, 1)
	h.edge = 0.01
	h.add(Vector3(0.28, 0.04, 0.045), Vector3.ZERO, shell)
	for side: float in [-1, 1]:
		h.add(Vector3(0.07, 0.06, 0.07), Vector3(side * 0.12, -0.02, 0), shell)
	Arena.batch(horn, h.boxes)
	Arena.shadeless(horn)
	var lamp := Arena.lamp_of(Color("ff3020"), 4.5, 0.0, Vector3(0.3, 1.25, 0.2))
	lamp.add_to_group("bare")
	lamp.hide()
	root.add_child(lamp)
	var eye := Arena.mesh_box(Vector3(0.03, 0.03, 0.02), Arena.glow(Color("3a0a08"), 0.4), Vector3(0.09, 0.05, 0.125))
	set_.add_child(eye)
	var calls := Node3D.new() # free floor before the desk, or nobody would find a way
	calls.position = Vector3(0, 0, 1.5)
	root.add_child(calls)
	Arena.hard(root, [[Vector3(0, 0.4, 0), Vector3(1.4, 0.8, 0.72)]])
	Arena.hard(set_, [[Vector3(0, 0.09, 0), Vector3(0.28, 0.18, 0.24)]]).set_meta("phone", phones.size())
	phones.append({at = here, front = out, root = root, body = set_, horn = horn, lamp = lamp, eye = eye, calls = calls, gone = false, taken = false})

# --- What the player does ---

func line() -> String:
	return "SHRED THE FILES  %d OF %d" % [eaten, MANY]

func share() -> float:
	return (eaten + fed) / MANY

func mouth() -> Vector3:
	return machine.global_transform * MOUTH

func carries() -> bool:
	return arena.player.lug.holds() and arena.player.lug.kind == "files"

# At the machine with a box under the arm: F feeds the machine, and doesn't put the box down.
func wants(thing: String) -> bool:
	return not done and thing == "files" and is_at(to_global(at), 2.0, 0.45)

func shelf_here() -> int:
	return range(shelves.size()).find_custom(func(i: int) -> bool: return not shelves[i].out and is_at(to_global(shelves[i].at), 1.9, 0.5))

func phone_here() -> bool:
	return rings >= 0 and is_at(to_global(phones[rings].at), 2.0, 0.45)

func prompt() -> String:
	if carries():
		return "[F] FEED THE SHREDDER" if wants("files") else ""
	if phone_here():
		return "[F] PICK UP THE PHONE"
	return "[F] TAKE THE FILES" if shelf_here() >= 0 and arena.player.holds.free_for("lug") else ""

func use() -> void:
	if carries():
		arena.play("lug_grip", null, 0.8)
		return
	using = false
	if phone_here():
		acts(["answers", rings])
		arena.hud.announce(WORDS[randi() % WORDS.size()])
		arena.play("friend_voice", phones[rings].body.global_position, 0.62, 2)
		return
	var i := shelf_here()
	if i < 0:
		return
	var box: Node3D = shelves[i].box
	acts(["takes", i])
	var number := randi_range(1000, 1 << 30)
	arena.player.lug.takes(arena.loose.throws(number, "files", 0, box.global_transform, Vector3.ZERO, Vector3.ZERO, true))
	dust(box.global_position)

func met(what: Object, _at: Vector3, _damage: float) -> void:
	if is_instance_valid(what) and what.has_meta("phone") and phones.any(func(p: Dictionary) -> bool: return what.get_parent() == p.body):
		acts(["breaks", what.get_meta("phone")])

func shock(where: Vector3, reach: float, _share: float) -> void:
	for i in phones.size():
		if not phones[i].gone and phones[i].body.global_position.distance_to(where) < reach:
			acts(["breaks", i])

func does(v: Array) -> void:
	if arena.Coop.fits(v, [TYPE_STRING, TYPE_FLOAT]) and v[0] == "feeds" and eaten < MANY:
		fed += clampf(v[1], 0, 0.2)
		runs_on = 0.5
		if fed >= 1:
			fed = 0.0
			eaten += 1
		return
	if not arena.Coop.fits(v, [TYPE_STRING, TYPE_INT]) or v[1] < 0:
		return
	match v[0]:
		"takes" when v[1] < shelves.size(): shelves[v[1]].out = true
		"answers" when v[1] == rings: hangs_up(true)
		"breaks" when v[1] < phones.size(): phone_breaks(v[1])

# --- Every step ---

func runs(delta: float) -> void:
	for s: Dictionary in shelves:
		s.box.visible = not s.out
	if carries() and holds_on() and Engine.get_physics_frames() % 6 == 0:
		acts(["feeds", 6.0 / 60 / TAKES])
	if eaten > seen: # the box is empty
		seen = eaten
		if using and carries():
			arena.player.lug.empties()
		using = false
		heap.show()
		heap.scale = Vector3.ONE * (0.55 + 0.17 * eaten)
		arena.play("drum_slips", mouth(), 1.1, 2)
		arena.play("paper_done", mouth())
		arena.player.rattle(0.5)
	turns(delta)
	for i in phones.size():
		shows(i)
	if Engine.get_physics_frames() % 30 == 0: # on every machine, because every machine moves other enemies
		if rings >= 0:
			lures(phones[rings].calls.global_position, NEAR, 1.5, Vector3.ZERO, WARY, 2)
		elif runs_on > 0: # everybody hears the shredder
			lures(mouth() + front * 1.4, HEARD, 1.3, Vector3.ZERO, WARY)
	if leads():
		calls(delta)
		finds_lost()
		tears_up()
		if eaten >= MANY:
			finish()

# The rollers, the noise, and the strips.
func turns(delta: float) -> void:
	runs_on -= delta
	spin = move_toward(spin, 1.0 if runs_on > 0 else 0.0, delta * (3.0 if runs_on > 0 else 0.9))
	if spin <= 0:
		arena.hush(machine.get_node_or_null("motor_gears"))
		return
	for k in 2:
		rollers[k].rotate_x((1 - 2 * k) * delta * spin * (14 if not done else 30))
	arena.sounds.engine(machine, "gears", 0.55 + 0.5 * spin + 0.06 * sin(clock * 23), linear_to_db(maxf(spin, 0.05)) + 4, mouth())
	if runs_on > 0 and Engine.get_physics_frames() % 7 == 0:
		arena.play("mill_steel", mouth(), randf_range(0.7, 0.95), -2)
		flies(mouth() + Vector3.UP * 0.1, Vector3.UP * 1.6 + front * 0.4, 7, 3.2)
		flies(machine.global_transform * Vector3(0.4, 0.45, 0.6), front * 1.5, 12, 2.6)
		arena.player.rattle(clampf(0.35 - mouth().distance_to(arena.player.position) / 14, 0, 0.3))

# Strips of paper in the air.
func flies(from: Vector3, way: Vector3, many: int, fast: float, life := 1.5) -> void:
	arena.only_here(func() -> void:
		var bits = arena.burst(from, Color([PAPER, "d8d2bc", "f4f0e4"].pick_random()), many * 2, 0.026)
		bits.direction = way
		bits.spread = 38
		bits.fastest = fast
		bits.gravity = -2.6
		bits.damping = 1.2
		bits.life = life)

func dust(from: Vector3) -> void:
	arena.only_here(func() -> void:
		var bits = arena.burst(from, Color("8a8476"), 14, 0.03)
		bits.fastest = 1.4
		bits.gravity = -0.6
		bits.life = 1.2)

# A body that the player throws into the funnel.
func tears_up() -> void:
	if Engine.get_physics_frames() % 3:
		return
	for e: Variant in arena.near(mouth() + Vector3.DOWN * 0.5, 1.3):
		if e.health > 0 and e.parts and arena.is_ours(e) and not e.boss and not e.giant and is_instance_valid(e.parts[0]) and e.parts[0].global_position.y > mouth().y - 0.1 and e.parts[0].global_position.distance_to(mouth()) < 0.95:
			runs_on = 1.5
			arena.play("saw_flesh", mouth(), 0.8, 5)
			arena.play("gristle_pull", mouth(), 0.9, 4)
			arena.spray(mouth() + Vector3.UP * 0.2, Vector3.UP, 3.0, "sheet")
			e.hurt(99999)
			if is_instance_valid(e) and e.pieces:
				e.blow_apart(0.9)
			return

# --- The phones. The machine of the player who leads says which phone rings ---

func calls(delta: float) -> void:
	if rings >= 0:
		rung += delta
		if rung > RINGS:
			hangs_up()
		return
	rung = 0.0
	quiet -= delta
	if quiet > 0:
		return
	quiet = randf_range(QUIET[0], QUIET[1])
	var next: Variant = next_place()
	var all := range(phones.size()).filter(func(i: int) -> bool: return not phones[i].gone and people().all(func(m: Node3D) -> bool: return m.position.distance_to(to_global(phones[i].at)) > 5))
	if all and next: # where the next box waits, or beside the way to the machine
		rings = all.reduce(func(a: int, b: int) -> int: return a if to_global(phones[a].at).distance_to(next[0]) < to_global(phones[b].at).distance_to(next[0]) else b)

func hangs_up(picked := false) -> void:
	if rings >= 0:
		phones[rings].taken = phones[rings].taken or picked
	rings = -1
	quiet = randf_range(QUIET[0], QUIET[1])

func phone_breaks(i: int) -> void:
	var p: Dictionary = phones[i]
	if p.gone:
		return
	p.gone = true
	if rings == i:
		hangs_up()
	var here: Vector3 = p.body.global_position + Vector3.UP * 0.1
	p.body.hide()
	p.body.process_mode = PROCESS_MODE_DISABLED
	for shape: CollisionShape3D in p.body.find_children("*", "CollisionShape3D", true, false):
		shape.set_deferred("disabled", true)
	if clock < 1: # broken long ago
		return
	arena.play("split_china", here, 1.1, 3)
	arena.play("ding", here, 0.8)
	arena.only_here(func() -> void:
		for k in 4:
			var size := Vector3(randf_range(0.05, 0.2), 0.05, randf_range(0.05, 0.12))
			arena.gib_body(Arena.mesh_box(size, Arena.matte(Color("16171b"))), Transform3D(Basis(), here), AABB(-size / 2, size), p.front * randf_range(0.5, 3) + Vector3(randfn(0, 1), randf_range(1.5, 3.5), randfn(0, 1)), Arena.matte(Color("16171b")))
		var bits = arena.burst(here, Color("2a2c32"), 24, 0.035)
		bits.fastest = 6)

# The horn jumps on the fork, the lamp blinks, and the bell rings twice, with a pause after.
func shows(i: int) -> void:
	var p: Dictionary = phones[i]
	if p.gone:
		return
	var on := rings == i
	var part := fmod(clock, 2.4)
	var loud := on and (part < 0.5 or part > 0.75 and part < 1.25)
	if p.lamp.visible != loud:
		p.lamp.visible = loud
		p.lamp.light_energy = 2.2
		p.eye.material_override = Arena.glow(Color("ff3020"), 6.0) if loud else Arena.glow(Color("3a0a08"), 0.4)
	if loud:
		p.taken = false
		p.horn.transform = Transform3D(Basis(Vector3.BACK, sin(clock * 71) * 0.06), Vector3(0, 0.17 + 0.014 * absf(sin(clock * 47)), -0.03))
		if Engine.get_physics_frames() % 4 == 0:
			arena.play("ding", p.body.global_position, 1.55 if Engine.get_physics_frames() % 8 else 1.38, 1)
	else: # a player who has picked up lays the horn beside the phone
		p.horn.transform = Transform3D(Basis(Vector3.UP, 1.2), Vector3(0.28, 0.035, 0.06)) if p.taken else Transform3D(Basis(), Vector3(0, 0.17, -0.03))

# --- Nothing may ever get lost ---

# A box that fell off the tower, or went down a hole: some seconds later the same box stands on the shelf again.
func finds_lost() -> void:
	if Engine.get_physics_frames() % 30:
		return
	var out := shelves.filter(func(s: Dictionary) -> bool: return s.out)
	var which: int = arena.Loose.THINGS.keys().find("files")
	var there: int = int(carries()) + arena.loose.things.values().filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.get_meta("thing", "") == "files" and b.global_position.y > global_position.y - 1.5).size()
	if arena.coop:
		for m: Node3D in arena.coop.mates.values():
			var held: Variant = m.loose.get(m.LOOSE.find("thing"))
			there += int(is_instance_valid(held) and held.get_meta("code", -1) == which)
	missed = missed + 0.5 if there + eaten < out.size() else 0.0
	if missed > 3 and out:
		missed = 0.0
		out.back().out = false

func next_place() -> Variant:
	if carries():
		return [to_global(at) + Vector3.UP * 2.1, "SHREDDER", 2.5]
	var best: Variant = null
	var me: Vector3 = arena.player.position
	for s: Dictionary in shelves:
		var here: Vector3 = to_global(s.at) + Vector3.UP * 1.9
		if not s.out and (best == null or here.distance_to(me) < best[0].distance_to(me)):
			best = [here, "FILES", 2.5]
	if best == null:
		for b: Variant in arena.loose.things.values():
			if is_instance_valid(b) and b.get_meta("thing", "") == "files":
				best = [b.global_position + Vector3.UP * 0.9, "FILES", 2.0]
	return best

# --- The end: the machine has had enough ---

func ends() -> void:
	eaten = MANY
	rings = -1
	for i in phones.size():
		shows(i)
	if carries():
		arena.player.lug.empties()
	heap.show()
	heap.scale = Vector3.ONE * 1.25
	arena.hud.announce("TOO MUCH PAPER. GET BACK")
	arena.play("purge", mouth(), 0.7, 5)
	arena.player.rattle(0.8)

func after(delta: float) -> void:
	if blown:
		smokes(delta)
		return
	runs_on = 1.0
	turns(delta)
	glows(minf(since / 3, 1))
	machine.position = at + Vector3(randfn(0, 0.006), 0, randfn(0, 0.006)) * minf(since, 2)
	if Engine.get_physics_frames() % 4 == 0:
		flies(mouth(), Vector3.UP * 2 + front * 0.5, 16, 7.5, 2.4)
	if int(since * 1.5) != int((since - delta) * 1.5):
		arena.play("red_bell", mouth(), 1.2)
		lures(mouth() + front * 1.4, HEARD, 1.3, Vector3.ZERO, WARY)
	if victim != null:
		pulls(delta)
	elif leads():
		for e: Variant in arena.near(mouth() + Vector3.DOWN * 1.2, 2.3) if since > 1.6 else []:
			if victim == null and arena.is_ours(e) and e.health > 0 and e.rising <= 0 and not e.boss and not e.giant and e.kind != "crow":
				victim = e
				caught = 0.0
				e.launch(front * -1, 2)
				arena.play("gristle_pull", mouth(), 0.9, 4)
				arena.play("vise_cry", mouth(), 1.0, 4)
		if since > WILD and victim == null:
			blows()

# The rollers have both arms, and the rest of the enemy follows, head first.
func pulls(delta: float) -> void:
	caught += delta
	if caught > PULLS or not is_instance_valid(victim) or victim.is_queued_for_deletion() or victim.parts.is_empty():
		if is_instance_valid(victim) and not victim.is_queued_for_deletion():
			arena.spray(mouth() + Vector3.UP * 0.2, Vector3.UP, 3.0, "sheet")
			victim.hurt(99999)
			if is_instance_valid(victim) and victim.pieces:
				victim.blow_apart(1.0)
		victim = null
		blows()
		return
	var hands: Vector3 = mouth() + Vector3.UP * lerpf(0.5, -0.1, caught / PULLS)
	for k in victim.parts.size():
		var b: RigidBody3D = victim.parts[k]
		if is_instance_valid(b):
			b.linear_velocity = b.linear_velocity.lerp((hands - b.global_position) * (7.0 if k in [0, 1, 2, 3] else 2.5) + Vector3(randfn(0, 1.5), randf_range(-0.5, 1.5), randfn(0, 1.5)), 0.35)
	if Engine.get_physics_frames() % 9 == 0:
		arena.spray(mouth() + Vector3(randfn(0, 0.25), 0.15, 0), (Vector3.UP - front * randf_range(0.0, 0.8) + Vector3(randfn(0, 0.4), 0, 0)).normalized(), randf_range(0.5, 1.2) + caught * 0.5)
		arena.play("saw_flesh", mouth(), randf_range(0.7, 1.0), 3)
	arena.player.rattle(0.25)

func glows(much: float) -> void:
	hot.emission = Color("ff4a10")
	hot.emission_energy_multiplier = 3.5 * much
	hot.albedo_color = Color("9aa0a4").lerp(Color("ff8a50"), much)
	panel.albedo_color = Color("ff3018")
	panel.emission = Color("ff3018")
	panel.emission_energy_multiplier = 3.0 + 3 * sin(since * 20)

func blows() -> void:
	blown = true
	since = 0.0
	if leads():
		tells("show", [])
		arena.blast(mouth(), 5.0, 260, true)
		arena.blaze.heat(mouth() + Vector3.DOWN, 3.5)
	var up := mouth() + Vector3.UP * 0.3
	for k in 5: # a cloud of strips that comes down slowly, and some strips burn
		flies(up, Vector3.UP * 3 + Vector3(randfn(0, 1), 0, randfn(0, 1)), 48, 11, 3.6)
	arena.only_here(func() -> void:
		var bits = arena.burst(up, Color("ff9a40"), 60, 0.05)
		bits.direction = Vector3.UP
		bits.spread = 70
		bits.fastest = 8
		bits.gravity = -2
		bits.burns = true
		bits.shine = 4
		bits.life = 2.2)
	ruin()
	arena.play("core_burst", up)
	arena.play("spent_motor", up, 0.8, 8)

func hears(_v: Array) -> void: # the machine of the player who leads says when
	if done and not blown:
		blows()

func ruin() -> void:
	arena.hush(machine.get_node_or_null("motor_gears"))
	machine.position = at
	panel.emission_energy_multiplier = 0.0
	panel.emission = Color.BLACK
	panel.albedo_color = Color("18181a")
	hot.emission_energy_multiplier = 0.25
	hot.albedo_color = Color("3a3430")
	rollers[0].rotation = Vector3(0.3, 0.12, 0.3) # one bearing has gone
	rollers[0].position += Vector3(0.05, 0.16, 0.04)
	heap.show()
	heap.scale = Vector3.ONE * 1.25

func smokes(delta: float) -> void:
	if since < 25 and randf() < delta * 5:
		arena.only_here(func() -> void:
			var smoke = arena.burst(mouth(), Color("26241f"), 3, 0.14)
			smoke.smoke = true
			smoke.direction = Vector3.UP
			smoke.spread = 20
			smoke.fastest = 1.3
			smoke.gravity = 0.5
			smoke.life = 2.4)

func shown() -> bool:
	return blown and since > 2.0

# --- Friends ---

func about() -> Array:
	return [eaten, fed, rings, shelves.map(func(s: Dictionary) -> bool: return s.out), phones.map(func(p: Dictionary) -> bool: return p.gone), runs_on > 0]

func catch_up(v: Array) -> void:
	if not arena.Coop.fits(v, [TYPE_INT, TYPE_FLOAT, TYPE_INT, TYPE_ARRAY, TYPE_ARRAY, TYPE_BOOL]) or v[3].size() != shelves.size() or v[4].size() != phones.size() or not (v[3] + v[4]).all(func(one: Variant) -> bool: return one is bool):
		return
	eaten = clampi(v[0], 0, MANY)
	fed = clampf(v[1], 0, 1)
	if rings >= 0 and v[2] != rings:
		phones[rings].taken = true
	rings = v[2] if v[2] in range(-1, phones.size()) else -1
	runs_on = 0.5 if v[5] else runs_on
	for i in shelves.size():
		shelves[i].out = v[3][i]
	for i in phones.size():
		if v[4][i]:
			phone_breaks(i)

func is_over() -> void:
	blown = true
	eaten = MANY
	for s: Dictionary in shelves:
		s.box.hide()
	ruin()

func _exit_tree() -> void:
	if is_instance_valid(machine) and is_instance_valid(arena) and arena.is_inside_tree():
		arena.hush(machine.get_node_or_null("motor_gears"))
