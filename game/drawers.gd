extends "res://game/job.gd"
# THE COLD DRAWERS, the objective of the morgue: three steel cabinets with drawers stand along the walls. Again and again a drawer knocks, slides open with cold mist, and a body sits up and
# climbs out. The player slams the drawer shut (F, or a blow or a kick with V), best while the body is still half in the drawer, because the drawer cuts the body apart. Then F kept down turns
# the handle, and a drawer with a turned handle gets a red tag and never opens again. A drawer that is only slammed shut springs open after a moment. When all nine have a tag, the compressors
# die, frost runs over the floor, and the last enemies freeze.
# The body in a drawer is only a doll that each machine moves alone. The machine that leads makes a real enemy when the body has climbed out. Enemies out of drawers never pay anything.

const Getup := preload("res://game/getup.gd")
const Ice := preload("res://game/ice.gd")
const MANY := 3 # cabinets,
const LIVE := 3 # and drawers in each cabinet that open
const SLIDES := 1.6 # metres
const TURNS := 0.9 # seconds with F down for a handle
const TOUGH := 110.0 # damage that a body in a drawer stands on floor 1
const CROWD := 15 # with more enemies than that no drawer opens
enum {SHUT, KNOCKS, OPENS, SITS, CLIMBS, EMPTY, GOES, SLAMS, LOOSE, SEALED}
const LASTS := [0.0, 1.5, 0.9, 1.5, 1.6, 7.0, 0.9, 0.2, 3.6, 0.0] # seconds
const WITH_BODY := [OPENS, SITS, CLIMBS]
const OUT := [OPENS, SITS, CLIMBS, EMPTY, GOES]
const ROWS := [0.42, 1.2, 1.98] # how high the middle of each row is
const STEEL := "8b9599"

var roots: Array[Node3D] = [] # the cabinets: the wall is at z 0, and the room is at z above 0
var nodes: Array[Node3D] = [] # the drawers that open, all cabinets together
var spots: Array[Vector3] = [] # where each drawer is, seen from the cabinet
var of: Array[int] = [] # which cabinet
var mood: Array[int] = []
var was: Array[int] = []
var t: Array[float] = []
var turned: Array[float] = []
var hp: Array[float] = []
var dead: Array[bool] = [] # the body in the drawer is dead, and stays in the drawer
var looks: Array[int] = []
var dolls := [] # the body in each drawer, or null
var handles: Array[MeshInstance3D] = []
var tags: Array[MeshInstance3D] = []
var lights: Array[MeshInstance3D] = []
var lamps: Array[OmniLight3D] = []
var hums := []
var next_in := 3.0 # seconds until the next drawer
var frosts: Array[Node3D] = []
var cold := {} # the enemies that the frost has reached

func builds(plan: Dictionary, taken: Dictionary, b: Arena.Mason.Site) -> void:
	for cell in places(plan, taken, MANY, true):
		if b.tired(): await b.go
		solid.append(cell)
		var wall := wall_by(plan, cell)
		var back := Vector3(wall.x, 0, wall.y) if wall else Vector3.FORWARD
		taken[cell - Vector2i(int(back.x), int(back.z))] = Vector2i.ZERO # where the bodies come down
		cabinet(arena.cell_center(cell.x, cell.y) + back, back)

func cabinet(here: Vector3, back: Vector3) -> void:
	var root := Node3D.new()
	root.position = here
	root.rotation.y = atan2(-back.x, -back.z)
	add_child(root)
	roots.append(root)
	var d := Arena.Dressing.new({wall = "tile"}, rng.randi())
	d.add(Vector3(1.96, 2.5, 0.36), Vector3(0, 1.25, 0.2), d.paint("5f6b6e", 0.5))
	for x: float in [-0.97, 0.0, 0.97]: # the frame
		d.add(Vector3(0.07, 2.44, 0.44), Vector3(x, 1.24, 0.21), d.paint("aab4b8", 0.9))
	for y: float in [0.03, 0.81, 1.59, 2.38]:
		d.add(Vector3(1.98, 0.08, 0.45), Vector3(0, y, 0.21), d.paint("aab4b8", 0.9))
	d.add(Vector3(1.9, 0.62, 0.4), Vector3(0, 2.76, 0.22), d.paint("3c4846", 0.5)) # the compressor
	for x: float in [-0.55, 0.1]:
		d.add(Vector3(0.5, 0.46, 0.03), Vector3(x, 2.76, 0.43), d.paint("16181c", 0.4))
		for k in 5:
			d.add(Vector3(0.48, 0.025, 0.03), Vector3(x, 2.58 + k * 0.09, 0.455), d.paint("6f787c", 0.9), Vector3(0.5, 0, 0))
	d.add(Vector3(0.34, 0.16, 0.03), Vector3(0.68, 2.82, 0.43), d.lit("7affd8", 1.6)) # how cold the cabinet is
	for x: float in [-0.7, -0.4, 0.5]: # pipes up into the ceiling, white with frost
		d.add(Vector3(0.09, 1.0, 0.09), Vector3(x, 3.55, 0.16), d.paint("c8d8dc"))
	for k in 12: # frost hangs from the edges
		var long := rng.randf_range(0.06, 0.22)
		d.add(Vector3(0.035, long, 0.035), Vector3(rng.randf_range(-0.9, 0.9), 2.44 - long / 2, 0.44), d.paint("d8ecf0", 0.4))
	var open := range(4)
	while open.size() > LIVE:
		open.remove_at(rng.randi() % open.size())
	for n in 6:
		var spot := Vector3(-0.485 + 0.97 * (n % 2), ROWS[n / 2], 0.0)
		d.add(Vector3(0.84, 0.66, 0.02), spot + Vector3(0, 0, 0.385), d.paint("050707"))
		if n in open:
			drawer(root, spot)
		else: # shut long ago
			front(d, spot + Vector3(0, 0, 0.44))
			d.add(Vector3(0.34, 0.055, 0.05), spot + Vector3(0, 0.02, 0.52), d.paint("30363a", 0.8), Vector3(0, 0, PI / 2))
			d.add(Vector3(0.13, 0.2, 0.012), spot + Vector3(0.1, -0.16, 0.485), d.lit("d01410", 0.9), Vector3(0, 0, rng.randf_range(-0.15, 0.15)))
	Arena.batch(root, d.boxes)
	Arena.hard(root, [[Vector3(0, 1.55, 0.22), Vector3(1.96, 3.1, 0.46)]])
	var lamp := Arena.lamp_of(Color("a8f4ff"), 6.0, 1.5, Vector3(0, 3.1, 1.3))
	root.add_child(lamp)
	lamps.append(lamp)

func front(d: Arena.Dressing, at: Vector3) -> void:
	d.add(Vector3(0.86, 0.68, 0.07), at, d.paint(STEEL, 0.9))
	d.add(Vector3(0.74, 0.56, 0.02), at + Vector3(0, 0, 0.04), d.paint("9fa9ad", 0.9))
	d.add(Vector3(0.2, 0.1, 0.014), at + Vector3(-0.24, 0.2, 0.052), d.paint("d8d4c4")) # a number

func drawer(root: Node3D, spot: Vector3) -> void:
	var node := Node3D.new()
	node.position = spot
	root.add_child(node)
	var d := Arena.Dressing.new({wall = "tile"}, rng.randi())
	front(d, Vector3(0, 0, 0.44))
	d.add(Vector3(0.78, 0.04, 1.7), Vector3(0, -0.28, -0.44), d.paint("aab4b8", 0.9)) # the tray
	for x: float in [-0.385, 0.385]:
		d.add(Vector3(0.03, 0.14, 1.7), Vector3(x, -0.22, -0.44), d.paint("9aa4a8", 0.9))
		d.add(Vector3(0.05, 0.05, 1.7), Vector3(x * 1.05, -0.33, -0.44), d.paint("30363a", 0.8))
	d.add(Vector3(0.6, 0.012, 0.9), Vector3(0.03, -0.255, -0.5), d.paint("5a0b0b", 0.5), Vector3(0, 0.05, 0))
	Arena.batch(node, d.boxes)
	for m: Node in node.get_children():
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Arena.hard(node, [[Vector3(0, -0.05, -0.38), Vector3(0.84, 0.56, 1.7)]])
	var handle := Arena.mesh_box(Vector3(0.36, 0.06, 0.05), d.paint("30363a", 0.8), Vector3(0, 0.02, 0.53))
	node.add_child(handle)
	handles.append(handle)
	var tag := Arena.mesh_box(Vector3(0.16, 0.24, 0.014), Arena.glow(Color("e01812"), 1.4), Vector3(0.1, -0.17, 0.5))
	tag.rotation.z = rng.randf_range(-0.15, 0.15)
	tag.hide()
	node.add_child(tag)
	tags.append(tag)
	var light := Arena.mesh_box(Vector3(0.05, 0.05, 0.03), Arena.glow(Color("ffa030"), 1.8), Vector3(0.32, 0.22, 0.5))
	light.hide()
	node.add_child(light)
	lights.append(light)
	var body := soft(node, [[Vector3(0, 0.25, -0.35), Vector3(0.66, 0.9, 1.4)]])
	body.set_meta("drawer", nodes.size())
	body.process_mode = Node.PROCESS_MODE_DISABLED
	node.set_meta("body", body)
	nodes.append(node)
	spots.append(spot)
	of.append(roots.size() - 1)
	mood.append(SHUT)
	was.append(SHUT)
	t.append(0.0)
	turned.append(0.0)
	hp.append(1.0)
	dead.append(false)
	dolls.append(null)
	looks.append(rng.randi() % 4)

func begins() -> void:
	for root in roots:
		arena.play("steel_shift", to_global(root.position), 0.7, -4)

# --- What the player reads ---

func sealed() -> int:
	return mood.count(SEALED)

func line() -> String:
	return "SHUT THE COLD DRAWERS  %d OF %d" % [sealed(), mood.size()]

func share() -> float:
	return float(sealed()) / maxi(mood.size(), 1)

# Where the front of a drawer is, in the world.
func front_of(i: int) -> Vector3:
	return nodes[i].global_transform * Vector3(0, 0, 0.5)

func next_place() -> Variant:
	var best := -1
	var least := INF
	for i in mood.size():
		if mood[i] not in [SHUT, SEALED]:
			var far := front_of(i).distance_to(arena.player.position)
			if far < least:
				least = far
				best = i
	return [front_of(best) + Vector3.UP * 0.7, "OPEN DRAWER" if mood[best] != LOOSE else "TURN THE HANDLE", 2.4] if best >= 0 else null

# The drawer before the player that can be slammed, or whose handle can be turned.
func mine_now(reach := 1.75) -> int:
	var best := -1
	var least := INF
	for i in mood.size():
		if mood[i] not in OUT and mood[i] != LOOSE:
			continue
		var there := front_of(i)
		there.y = to_global(Vector3.ZERO).y
		if is_at(there, reach, 0.35) or mood[i] in OUT and is_at(there - roots[of[i]].global_basis.z * 0.8, reach * 0.8, 0.35):
			var off: Vector3 = (front_of(i) - arena.player.camera.global_position).normalized()
			var far := 1.0 - off.dot(-arena.player.camera.global_basis.z) + (0.0 if mood[i] != LOOSE else -0.1)
			if far < least:
				least = far
				best = i
	return best

func prompt() -> String:
	var i := mine_now()
	return "" if i < 0 else "[F] KEEP F DOWN: TURN THE HANDLE" if mood[i] == LOOSE else "[F] SLAM THE DRAWER"

func use() -> void:
	var i := mine_now()
	if i >= 0 and mood[i] in OUT:
		slams(i)

func struck(reach: float, _cuts: bool) -> void:
	var i := mine_now(reach - 0.4)
	if i >= 0 and mood[i] in OUT:
		slams(i)

func slams(i: int) -> void:
	arena.player.body.speed += Vector3(0, -0.3, -1.6)
	arena.player.rattle(0.6)
	arena.hud.hit_marker(mood[i] in WITH_BODY)
	acts(["slam", i])

func shot(what: Node, there: Vector3, damage: float, dir: Vector3) -> void:
	var i: int = what.get_meta("drawer", -1)
	if i >= 0 and mood[i] in WITH_BODY + [EMPTY]:
		arena.hud.hit_marker(false)
		arena.spray(there, (Vector3.UP * 0.4 - dir).normalized(), clampf(0.4 + damage / 130.0, 0.5, 1.5))
		arena.play("dead_hit", there)
		acts(["hit", i, minf(damage, 3000.0)])

func blasted(there: Vector3, reach: float, damage: int) -> void:
	for i in mood.size():
		if mood[i] in WITH_BODY and front_of(i).distance_to(there) < reach + 0.6:
			acts(["hit", i, minf(damage, 3000.0)])

func does(v: Array) -> void:
	if v.size() < 2 or not v[0] is String or not v[1] is int or v[1] not in range(mood.size()):
		return
	var i: int = v[1]
	if v[0] == "slam" and mood[i] in OUT:
		turns(i, SLAMS)
	elif v[0] == "turn" and mood[i] == LOOSE and v.size() == 3 and v[2] is float:
		turned[i] = minf(turned[i] + clampf(v[2], 0, 0.3), 1)
		t[i] = minf(t[i], LASTS[LOOSE] - 0.7) # nobody tears the handle out of the player's hand
		if turned[i] >= 1:
			turns(i, SEALED)
	elif v[0] == "hit" and mood[i] in WITH_BODY and v.size() == 3 and v[2] is float:
		hp[i] -= clampf(v[2], 0, 3000) / (TOUGH * Arena.Enemy.toughness(number))
		if hp[i] <= 0:
			dead[i] = true
			turns(i, EMPTY)

# --- Every step ---

func turns(i: int, now: int) -> void:
	mood[i] = now
	t[i] = 0.0
	if now == KNOCKS:
		hp[i] = 1.0
		dead[i] = false
		turned[i] = 0.0
		looks[i] = (looks[i] + 1) % 4

func runs(delta: float) -> void:
	if holds_on() and Engine.get_physics_frames() % 6 == 0:
		var i := mine_now()
		if mood[i] == LOOSE:
			acts(["turn", i, 6.0 / 60 / TURNS])
	for i in mood.size():
		t[i] += delta
		if leads() and mood[i] not in [SHUT, SEALED] and t[i] > LASTS[mood[i]]:
			match mood[i]:
				CLIMBS:
					comes_out(i)
					turns(i, EMPTY)
				GOES: turns(i, SHUT)
				LOOSE: turns(i, KNOCKS) # nobody has turned the handle
				_: turns(i, mood[i] + 1)
	if leads():
		opens_one(delta)
	shows(delta)
	if leads() and sealed() == mood.size():
		finish()

# Always one or two drawers at a time, and rather where a player is.
func opens_one(delta: float) -> void:
	next_in -= delta
	var busy := mood.filter(func(m: int) -> bool: return m not in [SHUT, SEALED]).size()
	if next_in > 0 or busy >= 2 or arena.alive >= CROWD:
		return
	var still := range(mood.size()).filter(func(i: int) -> bool: return mood[i] == SHUT)
	if still.is_empty():
		return
	next_in = randf_range(3.5, 6.0)
	var who := people()
	if who and randf() < 0.65:
		var me: Vector3 = who.pick_random().global_position
		still.sort_custom(func(a: int, b: int) -> bool: return front_of(a).distance_to(me) < front_of(b).distance_to(me))
		turns(still[randi() % mini(2, still.size())], KNOCKS)
	else:
		turns(still.pick_random(), KNOCKS)

# The body stands on the floor, and is an enemy like any other from now on.
func comes_out(i: int) -> void:
	var root := roots[of[i]]
	var e: Node3D = arena.spawn_enemy("walker", {at = root.global_transform * Vector3(spots[i].x, 0, 2.75), legs = true}, looks[i])
	e.points = 0
	e.unearth()
	e.rotation.y = root.global_rotation.y + PI
	dead[i] = false

func shows(delta: float) -> void:
	for i in mood.size():
		if mood[i] != was[i]:
			begins_to(i, mood[i])
			was[i] = mood[i]
		var to := SLIDES if mood[i] in [OPENS, SITS, CLIMBS, EMPTY] else 0.0
		var node := nodes[i]
		var out := move_toward(node.position.z, to, delta * (13.0 if mood[i] in [SLAMS, LOOSE, SEALED] else 1.9))
		if mood[i] == KNOCKS or mood[i] == LOOSE and t[i] > 1.2: # something in there wants out
			out = 0.045 * maxf(sin(t[i] * 19) * sin(t[i] * 3.1), 0)
			if Engine.get_physics_frames() % 17 == i % 17:
				arena.play("tap_sheet", front_of(i), randf_range(0.5, 0.7), 2)
		if node.position.z != out:
			node.position.z = out
		handles[i].rotation.z = turned[i] * PI / 2
		lights[i].visible = mood[i] not in [SHUT, SEALED] and fmod(clock, 0.5) < 0.3
		if out > 0.3 and Engine.get_physics_frames() % 10 == i % 10:
			mist(i, 3)
		moves(i)

func mist(i: int, many: int) -> void:
	arena.only_here(func() -> void:
		var puff = arena.burst(nodes[i].global_transform * Vector3(randf_range(-0.3, 0.3), -0.2, randf_range(-0.9, 0.3)), Color("cfe6ea"), many, 0.22)
		puff.smoke = true
		puff.direction = roots[of[i]].global_basis.z * 0.5 + Vector3.DOWN
		puff.spread = 60
		puff.slowest = 0.2
		puff.fastest = 0.9
		puff.gravity = -0.25
		puff.life = 1.5)

# What every machine hears and sees when a drawer begins something.
func begins_to(i: int, now: int) -> void:
	var here := front_of(i)
	nodes[i].get_meta("body").process_mode = Node.PROCESS_MODE_INHERIT if now in WITH_BODY + [EMPTY] else Node.PROCESS_MODE_DISABLED
	tags[i].visible = now == SEALED
	match now:
		KNOCKS: arena.play("steel_shift", here, 1.1)
		OPENS:
			arena.play("drag", here, 0.7, 4)
			arena.play("hiss", here, 0.8, 1)
			mist(i, 26)
		SITS: arena.play("groan", here, 0.8)
		CLIMBS: arena.play("rasp", here, 0.8)
		GOES: arena.play("drag", here, 0.9, -3)
		SLAMS:
			arena.play("slam_door", here, 0.8, 5)
			arena.play("lock_falls", here, 1.2, 0)
			if is_instance_valid(dolls[i]):
				crushes(i)
			mist(i, 20)
		SEALED:
			turned[i] = 1.0
			arena.play("valve_stop", here, 1.1, 2)
			arena.play("freeze", here, 0.9)
			arena.player.rattle(0.25)
			arena.burst(here, Color("d8f4ff"), 24, 0.04)
	if now in [SHUT, KNOCKS, SLAMS, LOOSE, SEALED] or now == EMPTY and not dead[i]:
		Arena.rid(dolls[i])
		dolls[i] = null

# The drawer goes shut with the body half in the drawer: what hangs out comes off.
func crushes(i: int) -> void:
	var e: Node3D = dolls[i]
	var out: Vector3 = roots[of[i]].global_basis.z
	var here := front_of(i) - out * (nodes[i].position.z * 0.8)
	arena.play("gore", here, 0.8, 5)
	arena.play("rib_snap", here, 0.8, 5)
	arena.player.rattle(0.5)
	for k: int in [1, 3, 5, 7, 8, 9, 10]: # head, arms and the lower half of every limb
		if k < e.pieces.size() and is_instance_valid(e.pieces[k].get("mesh")) and (k == 1 or randf() < 0.75):
			arena.add_gib(e.pieces[k], null, out * randf_range(1.5, 5.0) + Vector3(randfn(0, 1.2), randf_range(1.5, 4.0), randfn(0, 1.2)))
	arena.only_here(func() -> void:
		for k in 5:
			arena.spray(here + Vector3(0, 0.1 * k - 0.1, 0), (out + Vector3.UP * randf_range(0.0, 0.8)).rotated(Vector3.UP, randf_range(-0.9, 0.9)), 2.6, "sheet")
		for k in 4:
			arena.splat(to_global(Vector3.ZERO) * Vector3.UP + (here + out * (0.5 + k * 0.45) + Vector3(randfn(0, 0.3), 0, randfn(0, 0.3))) * Vector3(1, 0, 1), Vector3.UP, 1.1, Arena.BLOOD))

# --- The body in the drawer ---

func moves(i: int) -> void:
	if mood[i] not in WITH_BODY and not (mood[i] in [EMPTY, GOES] and dead[i]):
		return
	var root := roots[of[i]]
	if not is_instance_valid(dolls[i]):
		var made: Node3D = arena.make_puppet("walker", root, looks[i])
		made.cold = 0.55
		made.turn_blue()
		dolls[i] = made
	var e: Node3D = dolls[i]
	var u: float = clampf(t[i] / LASTS[mood[i]], 0, 1)
	var tray := Vector3(spots[i].x, spots[i].y - 0.27, nodes[i].position.z + 0.02)
	e.rotation = Vector3(0, PI, 0)
	e.position = tray
	match mood[i]:
		OPENS, EMPTY, GOES: poses(e, Getup.SUPINE, Getup.SUPINE, 0.0)
		SITS:
			if u < 0.35:
				poses(e, Getup.SUPINE, Getup.STARES, smoothstep(0, 0.35, u))
			else:
				poses(e, Getup.STARES, Getup.SITS, smoothstep(0.35, 0.8, u))
		CLIMBS:
			var floor_there := Vector3(spots[i].x, 0, 2.75)
			e.position = tray.lerp(floor_there, smoothstep(0.15, 0.85, u))
			e.position.y = lerpf(tray.y, 0.0, pow(smoothstep(0.45, 0.85, u), 1.6)) + 0.12 * sin(PI * smoothstep(0.1, 0.5, u))
			if u < 0.45:
				poses(e, Getup.SITS, Getup.ROCKS, smoothstep(0, 0.45, u))
			elif u < 0.8:
				poses(e, Getup.ROCKS, Getup.SQUATS, smoothstep(0.45, 0.8, u))
			else:
				poses(e, Getup.SQUATS, Getup.STANDS, smoothstep(0.8, 1.0, u))

# A pose between two poses of getup.gd.
func poses(e: Node3D, a: Array, b: Array, u: float) -> void:
	e.pieces[Getup.HIPS].node.position = (a[1] as Vector3).lerp(b[1], u)
	e.bring(Getup.HIPS, Quaternion.from_euler((a[2] as Vector3).lerp(b[2], u)), 1.0)
	e.bring(0, Quaternion.from_euler((a[3] as Vector3).lerp(b[3], u)), 1.0)
	e.bring(1, Quaternion.from_euler((a[4] as Vector3).lerp(b[4], u)), 1.0)
	for k in 2:
		var s := 1.0 - 2.0 * k
		var side := Vector3(s, 1, 1)
		var hand := 3 + int(s > 0) * 2
		var from: Vector3 = a[5 + k] if a[5 + k] != Getup.HANG else Vector3(0.3, 0.5, -0.45)
		var to: Vector3 = b[5 + k] if b[5 + k] != Getup.HANG else Vector3(0.3, 0.5, -0.45)
		e.reach(hand, from.lerp(to, u) * side, Vector3(s, 0.7, 0.5), 1.0)
		e.reach(2 + int(s > 0) * 2, (a[7 + k] as Vector3).lerp(b[7 + k], u) * side, (a[9 + k] as Vector3).lerp(b[9 + k], u) * side, 1.0)

# --- The end: the compressors die, and the cold runs out over the floor ---

func ends() -> void:
	mood.fill(SEALED)
	shows(0.0)
	arena.hud.announce("THE COLD GETS OUT")
	arena.play("groan_steel", null, 0.7, 3)
	arena.play("spent_motor", to_global(roots[0].position), 0.6, 4)
	arena.player.rattle(0.8)
	for root in roots:
		for k in 6:
			var there: Vector3 = root.global_transform * Vector3((k % 3 - 1) * 2.1, 0, 1.3 + (k / 3) * 2.0)
			if arena.map.get(arena.cell_of(there), " ") != "." or not arena.is_roof(there):
				continue
			var ice := Ice.new(arena)
			ice.set_meta("after", 0.15 * k + 0.25 * (k / 3))
			add_child(ice)
			ice.global_position = there + Vector3.UP * (0.004 + 0.001 * k)
			ice.rotation.y = k * 1.3
			frosts.append(ice)

func after(delta: float) -> void:
	shows(delta)
	for i in lamps.size(): # the light goes out with a flicker
		lamps[i].light_energy = 1.5 * (1.0 - smoothstep(0.3, 2.4, since)) * (1.0 if sin(since * 31 + i) > -0.4 else 0.25)
	if since > 5:
		return
	for ice in frosts:
		ice.grow(clampf((since - ice.get_meta("after")) * 1.8, 0.05, 2.8))
	if Engine.get_physics_frames() % 5 == 0:
		for root in roots: # fog pours out of the cabinets and runs along the floor
			arena.only_here(func() -> void:
				var fog = arena.burst(root.global_transform * Vector3(randf_range(-0.9, 0.9), 0.5, 0.7), Color("d8f0f6"), 7, 0.5)
				fog.smoke = true
				fog.direction = root.global_basis.z
				fog.spread = 50
				fog.slowest = 1.5
				fog.fastest = 5.5
				fog.damping = 1.2
				fog.gravity = -0.3
				fog.life = 2.2)
	if leads() and Engine.get_physics_frames() % 6 == 0:
		for e: Node3D in get_tree().get_nodes_in_group("enemies"):
			var far: float = roots.reduce(func(least: float, root: Node3D) -> float: return minf(least, root.global_position.distance_to(e.position)), INF)
			if far < since * 9.0 and e.get_instance_id() not in cold and e.rising <= 0 and e.health > 0:
				cold[e.get_instance_id()] = true
				e.chill(1.0, 0, 120)

func shown() -> bool:
	return since > 3.5

func about() -> Array:
	return [Array(mood), Array(t), Array(turned), Array(dead), Array(looks)]

func catch_up(v: Array) -> void:
	if not arena.Coop.fits(v, [TYPE_ARRAY, TYPE_ARRAY, TYPE_ARRAY, TYPE_ARRAY, TYPE_ARRAY]) or v.any(func(all: Array) -> bool: return all.size() != mood.size()):
		return
	for i in mood.size():
		if arena.Coop.fits([v[0][i], v[1][i], v[2][i], v[3][i], v[4][i]], [TYPE_INT, TYPE_FLOAT, TYPE_FLOAT, TYPE_BOOL, TYPE_INT]):
			mood[i] = clampi(v[0][i], 0, SEALED)
			t[i] = clampf(v[1][i], 0, 20)
			turned[i] = clampf(v[2][i], 0, 1)
			dead[i] = v[3][i]
			looks[i] = clampi(v[4][i], 0, 3)

func is_over() -> void: # every drawer has a tag, and the cabinets are dark
	mood.fill(SEALED)
	was.fill(SEALED)
	for i in mood.size():
		nodes[i].position.z = 0.0
		handles[i].rotation.z = PI / 2
		tags[i].show()
		lights[i].hide()
		Arena.rid(dolls[i])
		dolls[i] = null
	for lamp in lamps:
		lamp.hide()
