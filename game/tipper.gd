extends "res://game/job.gd"
# TOO MANY ON BOARD, the objective of the floor that hangs from a crane (crane.gd): enough enemies have to go over the edge. On the deck stands a winch whose cable runs up to the hook. F lets the
# corner down that the player looks at, with everybody on the corner. The winch gives a second to grab hold, and the winch is the nearest thing to hold on to. Afterwards the brake is hot and has to
# cool. Breaking one of the two orange chains counts as well, and so does every enemy that the player throws, kicks or blows off the edge.
# At the end the brake burns through, and the corner on the other side goes down further than ever. Then the crane takes the floor home as always (`home` in crane.gd).

const FEWEST := 10 # enemies on floor 7, and one more every three floors
const MOST := 15
const WARNS := 1.25 # seconds from the lever until the corner goes
const COOLS := 9.0 # seconds from when the corner is up again until the brake is cold
const DEEPER := 9.0 # degrees more for the last drop
const DRUM := Vector3(0, 0.78, -0.12)

var many := FEWEST
var gone := 0
var winch: Node3D
var at := Vector3.ZERO
var front := Vector3.BACK
var drum: Node3D
var lever: Node3D
var cable: MeshInstance3D
var brake: Arena.Paint
var beacon: MeshInstance3D
var lamp: OmniLight3D
var board: Label3D
var wrote := ""
var goes := -1 # the corner that is about to go
var warned := 0.0 # and seconds until then
var hot := 0.0 # 1: the brake glows, 0: the winch is ready
var pulled := 0.0
var last := "" # the last drop: "", "waits", "comes", "through"

func builds(plan: Dictionary, taken: Dictionary, _b: Arena.Mason.Site) -> void:
	many = clampi(FEWEST + (number - 7) / 3, FEWEST, MOST)
	more = 6
	longest = 34.0
	var hangs: Node3D = get_parent().get_node_or_null("crane")
	var middle: Vector3 = hangs.middle if hangs else Vector3.ZERO
	var far := func(cell: Vector2i) -> float: return arena.cell_center(cell.x, cell.y).distance_to(middle)
	var free := plan.keys().filter(func(cell: Vector2i) -> bool:
		return plan[cell] == "." and cell not in taken and not Floors.kept_clear(cell, number) and range(9).all(func(k: int) -> bool: return plan.get(cell + Vector2i(k % 3 - 1, k / 3 - 1), " ") == ".") and range(4).all(func(k: int) -> bool: return not hangs or cell + Vector2i(k % 2, k / 2) not in hangs.corners))
	if free.is_empty():
		free = plan.keys().filter(func(cell: Vector2i) -> bool: return plan[cell] == "." and cell not in taken and not Floors.kept_clear(cell, number))
	var cell: Vector2i = free.reduce(func(a: Vector2i, c: Vector2i) -> Vector2i: return a if far.call(a) <= far.call(c) else c)
	taken[cell] = Vector2i.ZERO
	solid.append(cell)
	at = arena.cell_center(cell.x, cell.y)
	front = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD][rng.randi() % 4]
	puts_winch(middle + Vector3.UP * (Arena.Crane.HOOK - 0.4))
	if hangs: # the frame is the nearest thing to hold on to
		for side: float in [-1, 1]:
			hangs.posts.append(at + front * 0.5 + front.cross(Vector3.UP) * side * 0.72 + Vector3.UP * 1.15)

# A drum full of cable between two plates, a lever as long as a leg, a brake band, a yellow beacon, and a board.
func puts_winch(hook: Vector3) -> void:
	winch = Node3D.new()
	winch.position = at
	winch.rotation.y = atan2(front.x, front.z)
	add_child(winch)
	var d := Arena.Dressing.new({}, rng.randi())
	var yellow := d.paint("c08a1a", 0.3, "worn")
	var black := d.paint("17191b", 0.3, "worn")
	var steel := d.paint("7d8488", 0.8, "steel")
	for side: float in [-1, 1]:
		d.add(Vector3(0.14, 0.12, 1.5), Vector3(side * 0.66, 0.06, 0), black)
		d.add(Vector3(0.08, 0.9, 0.9), Vector3(side * 0.62, 0.57, -0.12), yellow)
		d.add(Vector3(0.09, 0.3, 0.3), Vector3(side * 0.64, 0.78, -0.12), steel)
		d.add(Vector3(0.07, 1.15, 0.07), Vector3(side * 0.72, 0.58, 0.5), yellow) # the rail to hold on to
		for k in 3:
			d.add(Vector3(0.085, 0.1, 0.9), Vector3(side * 0.62, 0.24 + k * 0.3, -0.12), black, Vector3(0.6, 0, 0))
	d.add(Vector3(1.5, 0.07, 0.07), Vector3(0, 1.15, 0.5), yellow)
	d.add(Vector3(1.4, 0.1, 0.12), Vector3(0, 0.17, 0.55), black)
	d.add(Vector3(0.44, 0.5, 0.36), Vector3(0.3, 0.4, 0.42), black) # the motor
	for k in 5:
		d.add(Vector3(0.46, 0.03, 0.38), Vector3(0.3, 0.24 + k * 0.08, 0.42), steel)
	d.add(Vector3(0.06, 0.9, 0.06), Vector3(-0.62, 1.45, -0.5), black) # the board and the beacon
	d.add(Vector3(0.06, 0.9, 0.06), Vector3(0.22, 1.45, -0.5), black)
	d.add(Vector3(1.06, 0.42, 0.06), Vector3(-0.22, 1.74, -0.5), black)
	d.add(Vector3(0.98, 0.34, 0.02), Vector3(-0.22, 1.74, -0.46), d.paint("07080a", 0.3, "worn"))
	d.add(Vector3(0.2, 0.05, 0.2), Vector3(-0.6, 1.98, -0.5), black)
	d.add(Vector3(0.3, 0.18, 0.3), Vector3(-0.3, 0.2, 0.3), black)
	Arena.batch(winch, d.boxes)
	drum = Node3D.new()
	drum.position = DRUM
	winch.add_child(drum)
	var r := Arena.Dressing.new({}, 1)
	for k in 3: # the cable on the drum, twelve sides
		r.add(Vector3(1.04, 0.5, 0.5), Vector3.ZERO, r.paint("4a4e50", 0.6, "steel"), Vector3(k * PI / 6, 0, 0))
		for side: float in [-1, 1]:
			r.add(Vector3(0.05 + k * 0.006, 0.68, 0.68), Vector3(side * 0.53, 0, 0), r.paint("9a6a14", 0.3, "worn"), Vector3(k * PI / 6, 0, 0))
	for k in 9:
		r.add(Vector3(0.05, 0.53, 0.1), Vector3(-0.44 + k * 0.11, 0, 0), r.paint("6a6f72", 0.8, "steel"), Vector3(k * 0.7, 0, 0))
	r.add(Vector3(0.06, 0.1, 0.5), Vector3(0.57, 0, 0), r.paint("c8c4b4"))
	Arena.batch(drum, r.boxes)
	Arena.shadeless(drum)
	brake = Arena.Paint.thing("steel", Color("5a5f62"), 0.6, 0.5).duplicate()
	for k in 3:
		var band := Arena.mesh_box(Vector3(0.1 + k * 0.006, 0.74, 0.74), brake, DRUM + Vector3(-0.47, 0, 0))
		band.rotation.x = k * PI / 6
		winch.add_child(band)
	lever = Node3D.new()
	lever.position = Vector3(-0.3, 0.3, 0.42)
	winch.add_child(lever)
	var l := Arena.Dressing.new({}, 1)
	l.add(Vector3(0.05, 1.05, 0.06), Vector3(0, 0.52, 0), l.paint("8d9297", 0.8, "steel"))
	l.add(Vector3(0.09, 0.24, 0.1), Vector3(0, 1.1, 0), l.paint("b02418", 0.3, "worn"))
	Arena.batch(lever, l.boxes)
	beacon = Arena.mesh_box(Vector3(0.14, 0.18, 0.14), Arena.glow(Color("40ff60"), 3.0), Vector3(-0.6, 2.09, -0.5))
	winch.add_child(beacon)
	lamp = Arena.lamp_of(Color("ffb020"), 8.0, 0.0, Vector3(-0.6, 2.3, -0.3))
	lamp.add_to_group("bare")
	lamp.hide()
	winch.add_child(lamp)
	board = Label3D.new()
	board.font_size = 44
	board.outline_size = 0
	board.pixel_size = 0.0028
	board.line_spacing = 2
	board.double_sided = false
	board.modulate = Color("ffb84a")
	board.position = Vector3(-0.22, 1.74, -0.445)
	winch.add_child(board)
	cable = Arena.mesh_box(Vector3(0.035, 0.035, 1), Arena.matte(Color("2a2d2f")))
	cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cable)
	Arena.stretch_out(cable, winch.transform * (DRUM + Vector3(0.42, 0.25, 0)), hook)
	Arena.hard(winch, [[Vector3(0, 0.55, -0.1), Vector3(1.36, 1.1, 0.9)], [Vector3(-0.22, 1.74, -0.5), Vector3(1.06, 0.42, 0.08)], [Vector3(0, 0.4, 0.45), Vector3(1.1, 0.7, 0.3)]])

# --- What the player does ---

func line() -> String:
	return "TOO MANY ON BOARD  %d OF %d OVER THE EDGE" % [mini(gone, many), many]

func share() -> float:
	return clampf(float(gone) / many, 0, 1)

func is_ready() -> bool:
	return arena.crane != null and arena.crane.is_out() and not arena.crane.falling and not arena.crane.is_groaning() and not arena.crane.is_home() and hot <= 0 and goes < 0

func prompt() -> String:
	var before: bool = (arena.player.global_position - to_global(at)).dot(front) > 0.5 # the lever and the rail for the hand are on that side
	return "[F] LET THIS CORNER DOWN" if is_ready() and before and is_at(to_global(at), 2.1, 0.2) else ""

# The corner that the player looks at goes down, and the player has hold of the winch already.
func use() -> void:
	using = false
	var looks: Vector3 = -arena.player.camera.global_basis.z
	var best := 0
	for k in 4:
		if arena.crane.chains[k].way.dot(looks) > arena.crane.chains[best].way.dot(looks):
			best = k
	acts(["tips", best])

func does(v: Array) -> void:
	if arena.Coop.fits(v, [TYPE_STRING, TYPE_INT]) and v[0] == "tips" and v[1] in range(4) and is_ready():
		tells("show", [v[1]])
		starts(v[1])
	elif v == ["over"]:
		gone += 1

func hears(v: Array) -> void:
	if arena.Coop.fits(v, [TYPE_INT]) and v[0] in range(4) and arena.crane and not arena.crane.falling:
		starts(v[0])

func went_over(_e: Node3D) -> void:
	acts(["over"])

func next_place() -> Variant:
	return [to_global(at) + Vector3.UP * 2.6, "WINCH", 3.0] if is_ready() else null

# --- Every step ---

# The lever is down: a horn, a beacon, and a second to grab hold.
func starts(k: int) -> void:
	goes = k
	warned = WARNS
	arena.crane.warns = true
	arena.hud.announce("HOLD ON", true)
	arena.play("brake_slip", winch.global_position + Vector3.UP, 0.9, 5)
	arena.play("winch_horn", winch.global_position + Vector3.UP * 3, 1.1, 2)
	arena.play("groan_steel", get_parent().position + arena.crane.chains[k].at)
	arena.lean.kick(arena.crane.chains[k].way, 6)
	arena.player.rattle(0.8)
	if is_at(to_global(at), 2.1, -1.0): # both hands were on the winch
		var grip: Variant = arena.crane.nearest_grip(arena.player.position, 1.8)
		if grip != null and arena.player.holds.free_for("rail"):
			arena.lean.take(grip)

func runs(delta: float) -> void:
	moves(delta)
	if leads() and gone >= many:
		finish()

func moves(delta: float) -> void:
	var hangs: Node3D = arena.crane
	if not hangs:
		return
	if goes >= 0:
		warned -= delta
		arena.player.rattle(0.3)
		if warned <= 0:
			hangs.warns = false
			if not hangs.falling and not hangs.is_home():
				hangs.drops(goes, true, DEEPER if last else 0.0)
				hot = 1.0
			goes = -1
	var down: bool = not hangs.falling.is_empty()
	var runs_out: bool = down and hangs.falling.t < 0.9
	var reels: bool = down and hangs.falling.t > hangs.falling.ends
	hot = clampf(hot + (delta * 0.2 if down else -delta / COOLS), 0, 1) if not done else hot
	# The drum races while the corner goes down, and turns back slowly
	var turns := 26.0 if runs_out else -3.2 if reels else 0.0
	if turns:
		drum.rotate_x(turns * delta)
		if Engine.get_physics_frames() % 2 == 0 and runs_out or Engine.get_physics_frames() % 9 == 0:
			sparks()
	pulled = move_toward(pulled, float(goes >= 0 or down and not reels), delta * 5)
	lever.rotation.x = lerpf(-0.35, 0.75, smoothstep(0, 1, pulled))
	brake.emission = Color("ff4a10")
	brake.emission_energy_multiplier = 1.7 * hot * hot
	brake.albedo_color = Color("5a5f62").lerp(Color("ff8a50"), hot)
	if hot > 0.3 and randf() < delta * 7 * hot:
		smokes()
	var busy := goes >= 0 or down
	lamp.visible = busy
	lamp.light_energy = 2.2 + 1.8 * sin(clock * 11)
	beacon.material_override = Arena.glow(Color("ffb020"), 7.0 if sin(clock * 11) > 0 else 2.0) if busy else Arena.glow(Color("ff3a18"), 3.0) if hot > 0 or not hangs.is_out() else Arena.glow(Color("40ff60"), 3.0)
	cable.visible = hangs.mood not in ["lands", "down"]
	writes(busy)

func writes(busy: bool) -> void:
	var text := "LOAD IS FINE" if last == "through" or old else "BRAKE FAILS" if last else "HOLD ON" if busy else "%d TOO MANY%s" % [maxi(many - gone, 0), "\nBRAKE IS HOT" if hot > 0 else ""]
	if text != wrote:
		wrote = text
		board.text = text

func sparks() -> void:
	arena.only_here(func() -> void:
		var bits = arena.burst(winch.global_transform * (DRUM + Vector3(-0.47, -0.36, 0.1)), Color("ffc060"), 14, 0.035)
		bits.direction = front + Vector3.UP * 0.4
		bits.spread = 35
		bits.fastest = 9
		bits.shine = 4
		bits.life = 0.6)

func smokes() -> void:
	arena.only_here(func() -> void:
		var smoke = arena.burst(winch.global_transform * (DRUM + Vector3(-0.47, 0.3, 0)), Color("4a4640"), 3, 0.1)
		smoke.smoke = true
		smoke.direction = Vector3.UP
		smoke.spread = 20
		smoke.fastest = 1.2
		smoke.gravity = 0.5
		smoke.life = 1.6)

# --- The end: the brake burns through ---

func ends() -> void:
	gone = many
	last = "waits"

func after(delta: float) -> void:
	var hangs: Node3D = arena.crane
	moves(delta)
	if not hangs:
		last = "through"
		return
	match last:
		"waits":
			if hangs.is_home() or hangs.is_down():
				last = "through"
			elif not hangs.falling and goes < 0 and since > 1.0:
				last = "comes"
				var k: int = farthest()
				arena.hud.announce("THE BRAKE BURNS THROUGH", true)
				arena.play("core_burst", winch.global_position + Vector3.UP, 1.2)
				arena.bits.flare(winch.global_position + Vector3.UP * 1.2, Color("ff9040"), 8.0, 0.4, 0.3)
				for n in 4:
					sparks()
				starts(k)
				warned = 2.0
		"comes":
			hot = 1.0
			if not hangs.falling and goes < 0:
				last = "through"
				since = 0.0
				longest = 1.0

# The corner with the most enemies. Every machine has to find the same corner, so only the last report counts.
func farthest() -> int:
	var all := [0, 0, 0, 0]
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		for k in 4:
			all[k] += int(e.health > 0 and (e.position - to_global(at)).dot(arena.crane.chains[k].way) > 1.0)
	return all.find(all.max()) if not arena.coop else many % 4

func shown() -> bool:
	return last == "through" and since > 0.5

func about() -> Array:
	return [gone, hot]

func catch_up(v: Array) -> void:
	if arena.Coop.fits(v, [TYPE_INT, TYPE_FLOAT]):
		gone = clampi(v[0], 0, 99)
		hot = clampf(v[1], 0, 1)

func is_over() -> void:
	last = "through"
	gone = many
	board.text = "LOAD IS FINE"
	cable.hide()
	if arena.crane:
		arena.crane.warns = false
