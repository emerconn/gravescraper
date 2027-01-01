extends "res://game/job.gd"
# KILL THE MUSIC, the objective of the nightclub: tall stacks of speakers stand along the walls, and as long as one stack plays, every enemy moves to the beat and hurries. Each stack plays one part
# of the music, so each stack that dies takes a part away. Shots, blows, blades, explosions and thrown enemies tear one cone after the other. After the last stack the club goes dark and silent,
# the enemies stand there lost, and the mirror balls come down.

const MANY := 6
const BEAT := 60.0 / 126 # seconds
const DRIVERS := [[Vector3(0, 0.66, 0.5), 0.5, 90.0], [Vector3(-0.38, 1.62, 0.44), 0.29, 55.0], [Vector3(0.38, 1.62, 0.44), 0.29, 55.0], [Vector3(0, 2.5, 0.46), 0.34, 60.0]] # [where the cone is, how big, how much the cone takes]
const TOP := 3 # the cone in the uppermost box, which falls forward and hangs on two chains once the stack is dead
const HINGE := Vector3(0, 2.02, 0.4)
const BLOW := 480.0 # what an explosion does to a cone. A blow is a part of that (`shakes` in arena.gd)
const HUES := ["ff2ad0", "2ae8ff", "ffd02a"]
const BASS := [1.0, 1.0, 1.19, 1.0, 0.89, 1.0, 1.33, 1.19] # the tune, a note for each beat
const TUNE := [0, 3, 7, 10, 12, 10, 7, 3, 0, 3, 8, 12, 15, 12, 8, 3] # and the melody in half tones, a note for each quarter of a beat
const DARK := 1.5 # seconds without light after the last beat
const LOST := 4.5 # and seconds that the enemies stand there

static var cone: Mesh
static var torn: Mesh
static var ring: Mesh

var stacks := [] # {at, front, root, top, cones, left: what each cone still takes, glow, lamp, meter, falls: how far the top has fallen, speed}
var owed := {} # [stack, cone]: what this player has done to the cone since the last word to the machine that leads
var step := -1 # of the music, four for each beat
var dark := 0.0

func builds(plan: Dictionary, taken: Dictionary, b: Arena.Mason.Site) -> void:
	makes()
	for cell in places(plan, taken, MANY, true):
		if b.tired(): await b.go
		solid.append(cell)
		var wall := wall_by(plan, cell)
		stack(arena.cell_center(cell.x, cell.y), -Vector3(wall.x, 0, wall.y) if wall else Vector3.BACK)

# A round funnel of paper in a ring of rubber, and the same cone after a shot has gone through.
static func makes() -> void:
	if cone:
		return
	for broken: bool in [false, true]:
		var all := Node3D.new()
		for k in 16:
			var turn := TAU * k / 16
			if broken and k % 5 in [1, 2]:
				continue
			var out := Vector3(cos(turn), sin(turn), 0)
			for ring: Array in [[0.94, 0.0, 0.14, 0.07, "17151b"], [0.74, -0.07, 0.3, 0.02, "3c3845"], [0.46, -0.17, 0.32, 0.02, "332f3b"]]:
				if broken and k % 3 == 0 and ring[0] < 0.6:
					continue
				var piece := Arena.mesh_box(Vector3(ring[2], ring[0] * 0.42, ring[3]), Arena.matte(Color(ring[4])), out * ring[0] + Vector3(0, 0, ring[1]))
				piece.basis = Basis(Vector3.BACK, turn) * Basis(Vector3.UP, 0.0 if ring[0] > 0.9 else 0.45 + (0.5 if broken else 0.0))
				all.add_child(piece)
		if not broken:
			for k in 2:
				all.add_child(Arena.mesh_box(Vector3(0.4, 0.4, 0.08) if k else Vector3(0.28, 0.5, 0.1), Arena.matte(Color("565062")), Vector3(0, 0, -0.17)))
			all.add_child(Arena.mesh_box(Vector3(0.5, 0.28, 0.1), Arena.matte(Color("565062")), Vector3(0, 0, -0.17)))
		var one := Arena.merge(all)
		if broken:
			torn = one.mesh
		else:
			cone = one.mesh
		one.free()
		if is_instance_valid(all):
			all.free()

	var tubes := Node3D.new()
	for side in 8:
		var turn := TAU * (side + 0.5) / 8
		var tube := Arena.mesh_box(Vector3(0.06, 0.84, 0.025), Arena.matte(Color("565062")), Vector3(cos(turn), sin(turn), 0) * 1.08)
		tube.rotation.z = turn
		tubes.add_child(tube)
	ring = Arena.merge(tubes).mesh
	tubes.free()

func stack(here: Vector3, front: Vector3) -> void:
	var i := stacks.size()
	var root := Node3D.new()
	root.position = here - front * 0.42
	root.rotation.y = atan2(front.x, front.z)
	add_child(root)
	var top := Node3D.new()
	top.position = HINGE
	root.add_child(top)
	var low := Arena.Dressing.new({}, rng.randi())
	var high := Arena.Dressing.new({}, rng.randi())
	var case := low.paint("15131a", 0.2, "worn")
	var steel := low.paint("8a8698", 0.9, "gunmetal")
	# The open boxes: a back, four sides, and a grey plate inside behind the cones
	for box: Array in [[low, Vector3(0, 0.66, 0), Vector3(1.5, 1.24, 0.9)], [low, Vector3(0, 1.64, 0), Vector3(1.5, 0.72, 0.8)], [high, Vector3(0, 0.48, -0.4), Vector3(1.5, 0.92, 0.84)]]:
		var d: Arena.Dressing = box[0]
		var at: Vector3 = box[1]
		var size: Vector3 = box[2]
		d.add(Vector3(size.x, size.y, size.z - 0.3), at - Vector3(0, 0, 0.15), case)
		for side: float in [-1, 1]:
			d.add(Vector3(0.07, size.y, 0.3), at + Vector3(side * (size.x / 2 - 0.035), 0, size.z / 2 - 0.15), case)
			d.add(Vector3(size.x, 0.07, 0.3), at + Vector3(0, side * (size.y / 2 - 0.035), size.z / 2 - 0.15), case)
			for up: float in [-1, 1]: # steel corners
				d.add(Vector3(0.1, 0.1, 0.1), at + Vector3(side * (size.x / 2 - 0.05), up * (size.y / 2 - 0.05), size.z / 2 - 0.05), steel)
			d.add(Vector3(0.05, 0.16, 0.34), at + Vector3(side * (size.x / 2 + 0.01), 0.12, -0.1), steel) # the handles
	for side: float in [-1, 1]: # what the boxes stand on, and the clamps between the boxes
		low.add(Vector3(0.2, 0.06, 0.9), Vector3(side * 0.6, 0.03, 0), steel)
		low.add(Vector3(0.1, 0.2, 0.06), Vector3(side * 0.55, 1.27, 0.42), steel)
	low.add(Vector3(0.44, 0.12, 0.03), Vector3(0, 0.12, 0.44), steel)
	for k in 3: # cables up the wall, and one on the floor
		low.add(Vector3(0.05, 4.0, 0.05), Vector3(-0.84 - k * 0.07, 2.0, -0.44), low.paint(["101014", "3a1420", "14283a"][k]))
		low.add(Vector3(0.14 + k * 0.07, 0.05, 0.05), Vector3(-0.78 - k * 0.035, 0.5 + k * 0.45, -0.44), low.paint(["101014", "3a1420", "14283a"][k]))
	var hue: String = HUES[i % HUES.size()]
	var glow: Arena.Paint = Arena.glow(Color(hue), 3.0).duplicate()
	var s := {at = here, front = front, root = root, top = top, cones = [], left = [], glow = glow, falls = 0.0, speed = 0.0, dead = false, gone = [false, false, false, false], rings = [], chains = []}
	var rings: Array = s.rings
	for k in DRIVERS.size():
		var at: Vector3 = DRIVERS[k][0] - (HINGE if k == TOP else Vector3.ZERO)
		var wide: float = DRIVERS[k][1]
		var d := high if k == TOP else low
		d.add(Vector3(wide * 1.5, wide * 1.5, 0.05), at - Vector3(0, 0, 0.27), d.paint("060508"))
		var on := top if k == TOP else root
		var tube := Arena.shown(ring, glow, at + Vector3(0, 0, 0.02)) # of light, around each cone
		tube.scale = Vector3(wide, wide, 1)
		tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		on.add_child(tube)
		rings.append(tube)
		var paper := Arena.shown(cone, null, at)
		paper.scale = Vector3(wide, wide, wide)
		paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		on.add_child(paper)
		s.cones.append(paper)
		s.left.append(DRIVERS[k][2])
	Arena.batch(root, low.boxes)
	Arena.batch(top, high.boxes)
	for side: float in [-1, 1]: # from the wall to the back of the upper box
		var chain := Arena.mesh_box(Vector3(0.035, 0.035, 1), steel)
		chain.hide()
		root.add_child(chain)
		s.chains.append(chain)
	s.meter = Arena.mesh_box(Vector3(0.07, 1.0, 0.02), Arena.glow(Color("50ff70"), 2.5), Vector3.ZERO)
	root.add_child(s.meter)
	s.lamp = Arena.lamp_of(Color(hue), 5.0, 0.0, Vector3(0, 1.6, 1.3))
	s.lamp.add_to_group("bare")
	root.add_child(s.lamp)
	s.hard = Arena.hard(root, [[Vector3(0, 0.66, 0), Vector3(1.5, 1.3, 0.9)], [Vector3(0, 1.64, 0), Vector3(1.5, 0.72, 0.8)], [HINGE + Vector3(0, 0.48, -0.4), Vector3(1.5, 0.92, 0.84)]])
	s.hard.set_meta("stack", i)
	stacks.append(s)

# --- What the player does ---

func met(what: Object, at: Vector3, damage: float) -> void:
	if is_instance_valid(what) and what.has_meta("stack") and what.get_parent() == stacks[what.get_meta("stack")].root:
		tears(what.get_meta("stack"), at, damage)

func shock(at: Vector3, reach: float, share: float) -> void:
	for i in stacks.size():
		var s: Dictionary = stacks[i]
		if s.dead:
			continue
		if share < 0.5:
			var near := Geometry3D.get_closest_point_to_segment(at, s.root.global_position + Vector3.UP * 0.4, s.root.global_position + Vector3.UP * 2.6)
			if (near - at).length() < reach + 0.5:
				tears(i, at, BLOW * share)
			continue
		for k in DRIVERS.size():
			if s.left[k] > 0 and spot(s, k).distance_to(at) < reach:
				owed[[i, k]] = owed.get([i, k], 0.0) + BLOW * (1 - 0.6 * spot(s, k).distance_to(at) / reach)

# A hit goes to the nearest cone that still plays.
func tears(i: int, at: Vector3, damage: float) -> void:
	var s: Dictionary = stacks[i]
	var best := -1
	for k in DRIVERS.size():
		if s.left[k] > 0 and (best < 0 or spot(s, k).distance_to(at) < spot(s, best).distance_to(at)):
			best = k
	if best >= 0:
		owed[[i, best]] = owed.get([i, best], 0.0) + damage
		flies_off(s, at, 7, "2a2632")

static func spot(s: Dictionary, k: int) -> Vector3:
	return s.cones[k].global_position

func does(v: Array) -> void:
	if arena.Coop.fits(v, [TYPE_INT, TYPE_INT, TYPE_FLOAT]) and v[0] in range(stacks.size()) and v[1] in range(DRIVERS.size()) and v[2] > 0 and stacks[v[0]].left[v[1]] > 0:
		stacks[v[0]].left[v[1]] -= minf(v[2], 2000.0)
		looks(stacks[v[0]], v[1], true)
		if stacks.all(func(s: Dictionary) -> bool: return s.dead):
			finish()

# --- What the cones show ---

# loud: the player sees the cone break now.
func looks(s: Dictionary, k: int, loud: bool) -> void:
	var paper: MeshInstance3D = s.cones[k]
	if s.left[k] < DRIVERS[k][2] * 0.55 and paper.mesh == cone:
		paper.mesh = torn
		paper.rotation.z = k * 1.3
		if loud:
			arena.play("hem_rip", spot(s, k), randf_range(0.7, 0.9), 3)
	if s.left[k] <= 0 and not s.gone[k]: # shreds stay in the hole, and the coil behind the shreds glows
		s.gone[k] = true
		if loud:
			pops(s, k)
		paper.position.z = DRIVERS[k][0].z - (HINGE.z if k == TOP else 0.0) - 0.08
		paper.scale.z *= 1.7
		s.rings[k].material_override = arena.slate
		paper.get_parent().add_child(Arena.mesh_box(Vector3(0.1, 0.1, 0.04), Arena.glow(Color("ff5a14"), 1.8), paper.position - Vector3(0, 0, 0.14)))
	if not s.dead and s.left.all(func(much: float) -> bool: return much <= 0):
		s.dead = true
		s.meter.hide()
		s.lamp.hide()
		if loud:
			dies(s)
		else:
			s.falls = 0.72
			tips(s)

func flies_off(s: Dictionary, at: Vector3, many: int, color: String) -> void:
	arena.only_here(func() -> void:
		var bits = arena.burst(at, Color(color), many, 0.06)
		bits.direction = s.front + Vector3.UP * 0.5
		bits.spread = 50
		bits.fastest = 5
		bits.life = 0.9)

# The cone flies out of the box, with sparks behind, and the hole smokes.
func pops(s: Dictionary, k: int) -> void:
	var at := spot(s, k)
	arena.play("cord_snap", at, randf_range(0.8, 1.1), 4)
	arena.play("short_out", at, randf_range(0.9, 1.2), 2)
	arena.player.rattle(clampf(1.3 - at.distance_to(arena.player.position) / 12, 0, 0.7))
	var loose := Arena.shown(torn, null, at)
	loose.basis = s.cones[k].global_basis
	arena.game.add_child(loose)
	arena.toss(loose, s.front * randf_range(3.0, 5.5) + Vector3.UP * randf_range(2.0, 4.0), "hull_bowl")
	loose.queue_free()
	flies_off(s, at, 26, "3c3845")
	sparks(s, at, 40, 9.0)
	smokes(at, 10, 1.6)

func sparks(s: Dictionary, at: Vector3, many: int, fast: float) -> void:
	arena.only_here(func() -> void:
		var bits = arena.burst(at, Color("bfe0ff") if randf() < 0.4 else Color("ffc060"), many, 0.03)
		bits.direction = s.front + Vector3.UP * 0.2
		bits.spread = 55
		bits.fastest = fast
		bits.shine = 4
		bits.life = 0.7)

func smokes(at: Vector3, many: int, life: float) -> void:
	arena.only_here(func() -> void:
		var smoke = arena.burst(at, Color("2c2a30"), many, 0.12)
		smoke.smoke = true
		smoke.direction = Vector3.UP
		smoke.spread = 25
		smoke.slowest = 0.3
		smoke.fastest = 1.1
		smoke.gravity = 0.5
		smoke.life = life)

# The last cone of a stack: all the power goes into the box at once. The blast of air throws the dancers back, and the upper box comes down on two chains.
func dies(s: Dictionary) -> void:
	var at: Vector3 = s.root.global_position + Vector3.UP * 1.6 + s.front * 0.6
	arena.play("core_burst", at, 1.1)
	arena.play("links_part", at, 1.1, 2)
	arena.bits.flare(at, Color(0.6, 0.8, 1.0), 9.0, 0.4, 0.3)
	sparks(s, at, 90, 13.0)
	sparks(s, at + Vector3.UP * 0.8, 50, 8.0)
	smokes(at, 24, 2.6)
	s.speed = 1.2
	arena.player.rattle(clampf(2.0 - at.distance_to(arena.player.position) / 9, 0.1, 1.4))
	if leads():
		for e: Node3D in arena.near(at, 4.5):
			if e.health > 0 and not e.boss:
				arena.hurl(e, ((e.position - at) * Vector3(1, 0, 1)).normalized() + Vector3.UP * 0.35, 11, 50)

# --- The music ---

func playing() -> int:
	return stacks.filter(func(s: Dictionary) -> bool: return not s.dead).size()

func runs(delta: float) -> void:
	if owed and Engine.get_physics_frames() % 4 == 0:
		var all := owed
		owed = {}
		for which: Array in all:
			acts([which[0], which[1], float(all[which])])
			if done:
				return
	if leads() and Engine.get_physics_frames() % 5 == 0: # a body that flies into a stack
		for i in stacks.size():
			if not stacks[i].dead:
				for e: Node3D in arena.near(stacks[i].root.global_position, 1.8):
					if e.parts and is_instance_valid(e.parts[0]) and e.parts[0].linear_velocity.length() > 6 and e.get_meta("crashed", -99) < Engine.get_physics_frames() - 40:
						e.set_meta("crashed", Engine.get_physics_frames())
						tears(i, e.parts[0].global_position, 130)
	plays()
	moves(delta)

# Every stack has one part: the drum, the clap, the bass, the cymbal, the melody, and a second drum between the beats.
func plays() -> void:
	var now := int(clock / BEAT * 4)
	var part := fmod(clock, BEAT) / BEAT
	var thump := exp(-part * 7)
	for i in stacks.size():
		var s: Dictionary = stacks[i]
		if s.dead:
			continue
		for k in DRIVERS.size():
			if s.left[k] > 0:
				var out := thump if k != TOP else exp(-fmod(part * 2, 1.0) * 6) * 0.5
				var z: float = DRIVERS[k][0].z - (HINGE.z if k == TOP else 0.0)
				s.cones[k].position.z = z + (out * 0.16 - 0.03) * DRIVERS[k][1]
		s.glow.emission_energy_multiplier = 1.2 + 5.5 * thump
		s.lamp.light_energy = 0.4 + 2.6 * thump
		var high := 0.25 + 0.75 * thump * (0.8 + 0.2 * sin(clock * 3 + i))
		s.meter.scale.y = high * 1.1
		s.meter.position = Vector3(0.68, 0.14 + high * 0.55, 0.46)
		if i % MANY == 2:
			arena.sounds.engine(s.root, "tape_hum", 0.5 * BASS[now / 4 % BASS.size()], 6 - 16 * thump)
	if now == step:
		return
	step = now
	for i in stacks.size():
		if stacks[i].dead:
			continue
		var at: Vector3 = stacks[i].root.global_position + Vector3.UP * 1.5
		match i:
			0 when now % 4 == 0: arena.play("muscle_beat", at, 0.9, 8)
			1 when now % 8 == 4: arena.play("hop_clap", at, 1.0, 5)
			3 when now % 4 == 2: arena.play("tap_sheet", at, 1.9, 0)
			4: arena.play("hand_bell", at, 0.5 * pow(2, TUNE[now % TUNE.size()] / 12.0), -7)
			5 when now % 8 in [3, 6]: arena.play("valve_beat", at, 1.3, 6)
	if now % 4 == 0:
		dances(now / 4)

# On every beat each enemy jerks with the whole upper body, and hurries: the more stacks still play, the faster.
func dances(beat: int) -> void:
	var much := float(playing()) / MANY
	var near := 9.0
	for s: Dictionary in stacks:
		if not s.dead:
			near = minf(near, s.at.distance_to(to_local(arena.player.position)))
	arena.player.rattle(0.1 * clampf(1.4 - near / 5, 0, 1))
	for e: Arena.Enemy in arena.get_tree().get_nodes_in_group("enemies"):
		if e.health <= 0 or e.parts or e.rising > 0 or e.boss or not arena.is_ours(e):
			continue
		e.trunk.speed += Vector3(-2.6 if (beat + e.tag) % 2 else 2.2, 0, (3.2 if (beat / 2 + e.tag) % 2 else -3.2)) * (0.5 + 0.7 * much)

		if e.harks <= 0:
			e.pacing = 1.15 + 0.4 * much
			e.pacing_left = BEAT * 2

# What falls and smokes goes on after the music, too.
func moves(delta: float) -> void:
	for s: Dictionary in stacks:
		if not s.dead:
			continue
		if s.speed != 0: # the upper box tips forward until both chains are taut, and swings out
			s.speed += (4.5 * cos(s.falls) if s.falls < 0.72 else -70 * (s.falls - 0.72) - 3.5 * s.speed) * delta
			s.falls += s.speed * delta
			if s.falls > 0.72 and s.speed > 1.5:
				arena.play("link_tight", s.root.global_position + Vector3.UP * 2.2, 0.9, 4)
				s.speed *= 0.5
				sparks(s, s.root.global_position + Vector3.UP * 2.4, 20, 5.0)
			tips(s)
			if absf(s.speed) < 0.01 and absf(s.falls - 0.72) < 0.1:
				s.speed = 0.0
		if since < 20 and randf() < delta * 0.9:
			var k := randi() % DRIVERS.size()
			smokes(spot(s, k), 2, 1.8)
			if randf() < 0.5:
				sparks(s, spot(s, k), 10, 4.0)
				arena.play("arc_grit", spot(s, k), randf_range(0.9, 1.3), -6)

func tips(s: Dictionary) -> void:
	s.top.rotation.x = s.falls
	for k in 2:
		var side := (k - 0.5) * 1.2
		s.chains[k].show()
		var from: Vector3 = Vector3(side, 3.5, -0.46)
		var to: Vector3 = s.top.transform * Vector3(side, 0.94, -0.75)
		s.chains[k].position = (from + to) / 2
		s.chains[k].basis = Basis.looking_at(to - from).scaled_local(Vector3(1, 1, from.distance_to(to)))

# --- What the player reads ---

func line() -> String:
	return "SMASH THE SPEAKERS  %d OF %d" % [stacks.size() - playing(), stacks.size()]

func share() -> float:
	var all := 0.0
	var left := 0.0
	for s: Dictionary in stacks:
		for k in DRIVERS.size():
			all += DRIVERS[k][2]
			left += maxf(s.left[k], 0)
	return 1 - left / maxf(all, 1)

func next_place() -> Variant:
	var best: Variant = null
	for s: Dictionary in stacks:
		var here: Vector3 = to_global(s.at) + Vector3.UP * 2.0
		if not s.dead and (best == null or here.distance_to(arena.player.position) < best[0].distance_to(arena.player.position)):
			best = [here, "SPEAKERS", 6.0]
	return best

# --- The end ---

func ends() -> void:
	for s: Dictionary in stacks:
		for k in DRIVERS.size():
			s.left[k] = minf(s.left[k], 0)
			looks(s, k, true)
	hushes()
	arena.hud.announce("THE MUSIC IS DEAD")
	arena.play("power_cut")
	arena.play("spent_motor", null, 0.6)
	arena.player.rattle(1.2)
	goes_dark()
	for e: Arena.Enemy in arena.get_tree().get_nodes_in_group("enemies"):
		if arena.is_ours(e) and not e.boss:
			e.hark(LOST)

func goes_dark() -> void:
	if arena.shell:
		arena.shell.cut_power(true)
	arena.rush.dusk = 1.0
	arena.rush.dim_candles()

# Dark and silent for a moment. Then the lamps stutter back on, and one mirror ball after the other tears off, the nearest first, and throws the squares of light up the walls while falling.
func after(delta: float) -> void:
	moves(delta)
	var was := since - delta
	if since < DARK: # a tide decides otherwise about the small lights, so the dark is put back in every step
		goes_dark()
	elif was < DARK:
		arena.rush.dusk = 0.0
		arena.rush.dim_candles()
		if arena.shell:
			arena.shell.restore(arena.player.position, [arena.player.position])
	var fell := int((since - DARK - 1.0) / 0.6)
	if since > DARK + 1.0 and arena.shell and arena.shell.disco and (was < DARK + 1.0 or int((was - DARK - 1.0) / 0.6) < fell):
		var balls: Array = arena.shell.disco.balls.filter(func(b: Dictionary) -> bool: return not b.falls)
		if balls:
			arena.shell.disco.falls(balls.reduce(func(a: Dictionary, b: Dictionary) -> Dictionary: return a if far(a) < far(b) else b))

func far(ball: Dictionary) -> float:
	return ball.ball.global_position.distance_to(arena.player.position)

func shown() -> bool:
	return since > LOST + 0.5

func hushes() -> void:
	for s: Dictionary in stacks:
		arena.hush(s.root.get_node_or_null("motor_tape_hum"))

func _exit_tree() -> void:
	if is_instance_valid(arena) and arena.is_inside_tree():
		hushes()

func about() -> Array:
	return stacks.map(func(s: Dictionary) -> Array: return s.left.duplicate())

func catch_up(v: Array) -> void:
	if v.size() != stacks.size() or not v.all(func(one: Variant) -> bool: return one is Array and one.size() == DRIVERS.size() and one.all(func(much: Variant) -> bool: return much is float)):
		return
	var news := 0
	for i in stacks.size():
		for k in DRIVERS.size():
			news += int(v[i][k] <= 0 and stacks[i].left[k] > 0)
	for i in stacks.size():
		for k in DRIVERS.size():
			if v[i][k] < stacks[i].left[k]:
				stacks[i].left[k] = v[i][k]
				looks(stacks[i], k, news < 5) # more at once: the player came late

func is_over() -> void:
	for s: Dictionary in stacks:
		for k in DRIVERS.size():
			s.left[k] = 0.0
			looks(s, k, false)
	if arena.job == self:
		hushes()
