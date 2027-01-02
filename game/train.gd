extends Node3D
# The night train (issue 84, number 17). An elevated railway runs right through the floor (plan `railway` in floors.gd), and again and again a train goes through at full speed and takes along
# everything on the tracks. arena.train is the railway of the floor the player is on, or null.
# `t` is the clock of a pass: 0 when the nose reaches the floor, less before that, and INF while no train comes. All that everybody sees is worked out from `t`, so a friend has to know only
# which way the train goes, and when. The player who leads says when a train comes.
#   -14   the light shows half a kilometre away
#   -10   the crossing lamps turn red, and the bell rings
#   -7.5  the rails sing, dust jumps on the rails, and the gates go up
#   -4.5  the lamps of the floor shake
#   -2.6  everybody on the tracks stops and stares into the headlight
#   -2.2  the wind before the train
#   0     the nose. Three seconds later the tail
# No enemy knows what a train is, and no floor waits for the train.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Look := preload("res://game/train_look.gd")
const Beam := preload("res://game/beam.gd")
const Copter := preload("res://game/copter.gd")
const FAST := 36.0 # metres a second
const COMES := 14.0
const SIGNALS := 10.0
const SINGS := 7.5
const SHAKES := 4.5
const STARES := 2.6 # without that a walker crossed the tracks in two seconds, and five trains took nobody (2026-12-31)
const BLOWS := 2.2
const LEAVES := 8.0 # seconds until the train is out of sight again
const FIRST := 13.0 # seconds from the start of the floor until the first light shows
const RESTS := [3.0, 15.0] # and from one train to the next
const HURTS := 60 # what the player loses, of 100
const FLAT := Vector3(1, 0, 1)

var arena: Node3D
var number := 0
var from := 0.0 # where the tracks come onto the floor, and leave the floor
var to := 0.0
var t := INF
var late := 0.0 # seconds: how far the train of the player who leads is ahead of the train here
var way := 1 # to +x or to -x
var rests := FIRST
var passes := 0
var took := 0 # enemies, in this pass
var taken := 0 # and on this floor
var met := {} # who has been hit in this pass
var hit_me := 0.0 # seconds until the train can hit the player again
var up := 0.0 # how far the gates are up, 0-1
var train: Node3D
var says: Label3D
var glare: MeshInstance3D # what the player sees of the headlight from far away
var gore: Array[MeshInstance3D] = []
var gates: Array[Node3D] = []
var bars: Array[StaticBody3D] = []
var hull := StaticBody3D.new() # what bodies and shots meet while the train is on the floor
var hull_box := BoxShape3D.new()
var reds: Array[MeshInstance3D] = [] # the lamps at the crossing, in pairs
var greens: Array[MeshInstance3D] = []
var alarms: Array[OmniLight3D] = []
var shaking := false

func leads() -> bool:
	return not arena.coop or arena.coop.leads()

# The sides of cells where the tracks leave the floor, so that no parapet stands there: as `gates` of a rig.
static func gaps(plan: Dictionary) -> Dictionary:
	var all := {}
	for c: Vector2i in plan:
		if plan[c] == "T":
			for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT]:
				if plan.get(c + side, " ") == " ":
					all[[c, side]] = true
	return all

# --- Building ---

func setup(on: Node3D, floor_number: int, plan: Dictionary, look: Dictionary, b: Arena.Mason.Site) -> void:
	arena = on
	number = floor_number
	name = "train"
	var row := INF
	from = INF
	to = -INF
	for c: Vector2i in plan:
		if plan[c] == "T":
			row = minf(row, c.y)
			from = minf(from, c.x * Arena.CELL)
			to = maxf(to, (c.x + 1) * Arena.CELL)
	position.z = (row + 1) * Arena.CELL
	var all := Look.railway(from, to)
	for x: Array in [[from, -1.0], [to, 1.0]]:
		all.append_array(Look.arch(x[0], x[1]))
		var px: float = x[0] + x[1] * 0.3
		Arena.box(self, Vector3(px, Arena.FLOOR_H / 2, 0), Vector3(0.6, Arena.FLOOR_H, 4.0), null, Arena.FENCE)
		var gate := Node3D.new()
		gate.position.x = px
		add_child(gate)
		Arena.batch(gate, Look.gate())
		gates.append(gate)
		var hangs := Vector3(px - x[1] * 0.5, 4.72, 0)
		var shine := Arena.mesh_box(Vector3(0.3, 0.24, 0.9), Arena.glow(Color(look.lamp), 2.6) if not arena.unlit else arena.slate, hangs + position)
		get_parent().add_child(shine)
		arena.builder.add_light(get_parent(), hangs + position - Vector3(x[1], 0.5, 0), look, shine)
		bars.append(Arena.hard(gate, [[Vector3(0, 0.6, 0), Vector3(0.3, 1.2, 4.0)]]))
	for side: float in [-1, 1]:
		var stands := Vector3(lerpf(from, to, 0.5 + 0.17 * side), 0, side * 1.87)
		all.append_array(Look.crossing(stands, side))
		for k: float in [-1, 1]:
			reds.append(Arena.mesh_box(Vector3(0.24, 0.24, 0.06), dark(), stands + Vector3(k * 0.42, 2.12, side * 0.13)))
		greens.append(Arena.mesh_box(Vector3(0.14, 0.14, 0.05), Arena.glow(Color("30ff70"), 5), stands + Vector3(0, 1.84, side * 0.08)))
		var alarm := Arena.lamp_of(Color("ff2414"), 8.0, 0.0, stands + Vector3(0, 2.1, side * 0.6))
		alarm.add_to_group("bare")
		alarm.hide()
		alarms.append(alarm)
	for thing: Node3D in reds + greens + alarms:
		add_child(thing)
	if b.tired(): await b.go
	await arena.builder.batch_slowly(self, all, b)
	var far := MultiMeshInstance3D.new()
	far.multimesh = Arena.City.boxes(Look.viaduct(from, to, Arena.floor_y(number), 0.0), BoxMesh.new())
	far.material_override = arena.city.towers.material_override
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.custom_aabb = AABB(Vector3.ONE * -3000, Vector3.ONE * 6000)
	far.position.y = -Arena.floor_y(number)
	add_child(far)
	if b.tired(): await b.go
	await builds_train(b)
	hull.collision_layer = 0
	hull.add_child(CollisionShape3D.new())
	hull.get_child(0).shape = hull_box
	add_child(hull)

func builds_train(b: Arena.Mason.Site) -> void:
	train = Node3D.new()
	train.name = "cars"
	train.physics_interpolation_mode = Arena.GLIDES
	train.hide()
	add_child(train)
	await arena.builder.batch_slowly(train, Look.train(hash([arena.tower_seed, number, "train"])), b)
	for g: Array in Look.gore(arena.blood):
		var one := Arena.mesh_box(g[1], g[2])
		one.transform = g[0]
		one.hide()
		gore.append(one)
		train.add_child(one)
	Arena.shadeless(train)
	for m: GeometryInstance3D in train.find_children("*", "GeometryInstance3D", true, false): # or the windows would lie in every puddle long after the train has gone (reflections.gd)
		m.layers = arena.SEEN
	says = Label3D.new()
	says.font_size = 40
	says.outline_size = 0
	says.pixel_size = 0.0052
	says.double_sided = false
	says.modulate = Color("ffb84a")
	says.text = Look.SAYS[0]
	says.transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-0.17, 3.02, 0))
	train.add_child(says)
	var head := SpotLight3D.new()
	head.spot_range = 60
	head.spot_angle = 24
	head.spot_attenuation = 0.6
	head.light_energy = 9
	head.light_color = Color("fff0cc")
	head.transform = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(0.1, 1.5, 0))
	head.add_to_group("bare") # a lamp this fast would draw all shadows of the floor anew in every frame
	train.add_child(head)
	glare = Arena.shown(QuadMesh.new(), Copter.glares(), Vector3(0.2, 1.45, 0))
	train.add_child(glare)
	var ray := Beam.new(46.0, 0.2, 9.0, Color("ffe8bc"), 0.8)
	ray.transform = head.transform
	train.add_child(ray)
	for i in [0, 2, 5, 7]: # what falls out of the windows onto the floor
		var lamp := Arena.lamp_of(Color("ffc880"), 9.0, 3.2, Vector3(-(i + 0.5) * (Look.CAR + Look.GAP), 2.5, 0))
		lamp.add_to_group("bare")
		train.add_child(lamp)

static func dark() -> Material:
	return Arena.glow(Color("3a0a08"), 0.4)

# --- The clock ---

func is_here() -> bool:
	return arena.level == get_parent() and not arena.collapse and arena.freefall.how == ""

func gone() -> float: # when the tail leaves the floor
	return (to - from + Look.LONG) / FAST

func _physics_process(delta: float) -> void:
	hit_me -= delta
	if not is_here():
		if t < INF:
			ends()
		return
	if t == INF:
		if leads() and arena.wave == number:
			rests -= delta
			if rests <= 0:
				comes(1 if randf() < 0.5 else -1)
		return
	var was := t
	t += maxf(delta + late, 0) # a train that is too early waits
	late = minf(late + delta, 0)
	if arena.coop and leads() and t < gone() and floori(t) != floori(was): # a friend's computer that stood still for a moment is behind, and the train went through the friend half a second late
		arena.coop.net.tell("train", [number, way, t])
	signals(was, delta)
	moves()
	if t > -STARES and t < 0:
		dazzles()
	if t > 0 and t < gone():
		takes_along(was)
		meets_player()
	if t > gone() + LEAVES:
		ends()

# A train is on the way. at: how far along the clock the train is on the leader's machine.
func comes(to_way: int, at := -COMES) -> void:
	way = to_way
	t = at
	late = 0.0
	passes += 1
	took = 0
	met.clear()
	says.text = Look.SAYS[passes % Look.SAYS.size()]
	train.rotation.y = 0.0 if way > 0 else PI
	moves()
	train.reset_physics_interpolation()
	train.show()
	if arena.coop and leads() and not arena.quiet:
		arena.coop.net.tell("train", [number, way, t])

func ends() -> void:
	quiet_rails()
	train.hide()
	hull.collision_layer = 0
	blinks(false)
	raises(0.0)
	shakes(0.0)
	t = INF
	rests = randf_range(RESTS[0], RESTS[1])

func nose() -> float:
	return (from if way > 0 else to) + way * FAST * t

func moves() -> void:
	train.position.x = nose()
	var tail := nose() - way * Look.LONG
	var lamp: Vector3 = train.position + position + get_parent().position + Vector3(0, 1.45, 0)
	var eyes: Vector3 = arena.player.position + Vector3.UP * 1.6
	var at_you := pow(maxf((eyes - lamp).normalized().x * way, 0), 8)
	glare.scale = Vector3.ONE * clampf(lamp.distance_to(eyes), 4, 500) * 0.14 * at_you
	glare.material_override.albedo_color = Color("fff0d0") * 1.3 * at_you
	glare.visible = at_you > 0.02
	var low := clampf(minf(nose(), tail), from - 1, to + 1)
	var high := clampf(maxf(nose(), tail), from - 1, to + 1)
	hull.collision_layer = Arena.WORLD if high - low > 0.5 else 0
	if high - low > 0.5:
		hull_box.size = Vector3(high - low, Look.TALL - 0.5, Look.HALF * 2)
		hull.position = Vector3((low + high) / 2, 0.5 + hull_box.size.y / 2, 0)

# --- What warns the player ---

func signals(was: float, delta: float) -> void:
	var now := func(when: float) -> bool: return was < when and t >= when
	var on := t > -SIGNALS and t < gone() + 0.5
	blinks(on)
	if on and int(t * 2.2 + 50) != int(was * 2.2 + 50):
		var crossing := int(t * 2.2 + 50) % 2
		arena.play("red_bell", global_position + alarms[crossing].position, 0.89 if crossing else 1.06, -5 if t > 0 else 0)
	if t > -9 and t < gone() + 6:
		arena.sounds.engine(train, "heavy_train", 0.97, minf(0, minf(t + 7, gone() + 4 - t) * 10))
	var near := clampf(1 + t / SINGS, 0, 1) if t < 0 else clampf(1 - (t - gone()) / 2.0, 0, 1) # how close the train is, 0-1
	if t > -SINGS and near > 0:
		if t < 0:
			var rail := clampf(arena.player.position.x, from, to)
			arena.sounds.engine(self, "track_sings", 0.61 + near * near * 0.83, -18 + 14 * near - 23 * smoothstep(-0.27, 0, t), global_position + Vector3(rail, 0.2, 0))
		if randf() < delta * (12 + 50 * near):
			trembles(near)
		arena.player.rattle((0.12 + 0.75 * near * near) / (1 + absf(arena.player.position.z - global_position.z) / 9))
	raises(clampf(up + delta * (1.0 if t > -SINGS + 1 and t < gone() + 0.8 else -0.8), 0, 1))
	if now.call(-SINGS + 1) or now.call(gone() + 0.8):
		for gate in gates:
			arena.play("rail_gate", gate.global_position, 0.92 if t < 0 else 0.75)
	for when: float in [-3.8, -1.6]:
		if now.call(when):
			arena.play("yard_horn", global_position + Vector3(nose(), 3, 0), 0.94 if when < -2 else 1.06, 2 if when < -2 else 3)
	if now.call(0.0):
		arena.hush(get_node_or_null("motor_track_sings"))
		arena.play("car_whispers", global_position + Vector3((from + to) * 0.5, 2, 0))
	shakes(clampf((t + SHAKES) / SHAKES, 0, 1) if t < gone() else clampf(1 - (t - gone()), 0, 1))
	if t > -BLOWS and t < gone() + 0.8 and int(t * 4) != int(was * 4): # the train pushes the air ahead, and pulls the air along
		var at := global_position + Vector3(clampf(nose() + way * 5, from, to), 1.2, 0)
		arena.flutter.blast(at, 5 + 5 * near)
		arena.mist.sweep(at, 6.0)
	if t > 0 and t < gone():
		var wheels := int(t * FAST / 4.6)
		if wheels != int(was * FAST / 4.6):
			arena.play("axle_pair", global_position + Vector3(clampf(arena.player.position.x + way * randf_range(-1.7, 1.7), from, to), 0.3, 0), randf_range(0.93, 1.09))
		if randf() < delta * 22:
			sparks()

func blinks(on: bool) -> void:
	var lit := int(t * 2.2 + 50) % 2 if on else -1
	for i in reds.size():
		reds[i].material_override = Arena.glow(Color("ff2010"), 9) if i % 2 == lit else dark()
	for lamp in greens:
		lamp.material_override = Arena.glow(Color("30ff70"), 5) if not on else dark()
	for lamp in alarms:
		lamp.visible = on
		lamp.light_energy = 3.4 * (0.35 + 0.65 * absf(sin(t * 2.2 * PI)))

func raises(much: float) -> void:
	if much == up:
		return
	up = much
	for i in gates.size():
		gates[i].position.y = 3.65 * smoothstep(0, 1, up)
		bars[i].collision_layer = Arena.WORLD if up < 0.1 else 0

# Every lamp of the floor flickers, the lamps near the tracks the most.
func shakes(much: float) -> void:
	if much <= 0 and not shaking:
		return
	shaking = much > 0
	for l: Dictionary in arena.rush.lamps:
		if l.out or l.turns < INF:
			continue
		var near := 1.0 / (1 + absf(l.at.z - global_position.z) / 14)
		arena.rush.light(l, 1.0 - much * near * (0.55 + 0.45 * sin(t * 47 + l.at.x * 3)) * float(sin(t * 13 + l.at.z) > -0.3) if shaking else 1.0)

# Dust and small stones hop on the rails.
func trembles(near: float) -> void:
	var at := global_position + Vector3(randf_range(from, to), 0.24, (-1 if randf() < 0.5 else 1) * (Look.RAIL + randf_range(-0.2, 0.2)))
	var dust = arena.burst(at, Color("6e675a").darkened(randf() * 0.4), 2 + int(5 * near), 0.03 + 0.03 * near)
	dust.direction = Vector3.UP
	dust.spread = 25
	dust.slowest = 0.5
	dust.fastest = 1.0 + 2.2 * near
	dust.life = 0.45

func sparks() -> void:
	var side := -1.0 if randf() < 0.5 else 1.0
	var bits = arena.burst(global_position + Vector3(randf_range(from, to), 0.26, side * (Look.RAIL + 0.1)), Color("bfe0ff") if randf() < 0.4 else Color("ffc060"), 16, 0.035)
	bits.direction = Vector3(way, 0.8, side * 0.9)
	bits.spread = 35
	bits.fastest = 11
	bits.shine = 4
	bits.life = 0.5

# --- What stands on the tracks ---

# How far behind the nose that place is, or less than 0 for a place that the train doesn't touch.
func behind(at: Vector3, wide := 0.45) -> float:
	var y: float = at.y - global_position.y
	if absf(at.z - global_position.z) > Look.HALF + wide or y < -1.0 or y > Look.TALL:
		return -1.0
	var back := (nose() - at.x) * way + 0.4
	return back if back <= Look.LONG else -1.0

func takes_along(was: float) -> void:
	var reach := (t - was) * FAST + 2.6 # so much of the train is the front
	for e: Variant in arena.get_tree().get_nodes_in_group("enemies") + arena.get_tree().get_nodes_in_group("bodies"):
		if not is_instance_valid(e) or e.get_instance_id() in met or e.rising > 0 or e.clinging:
			continue
		var back := behind(e.position)
		if back < 0:
			continue
		met[e.get_instance_id()] = true
		if e.health <= 0:
			if e.parts:
				e.launch(Vector3(way, 0, randf_range(-0.5, 0.5)), randf_range(16, 28))
			continue
		hits(e, back < reach)
	for g: Variant in arena.get_tree().get_nodes_in_group("gibs"):
		if is_instance_valid(g) and g.get_instance_id() not in met and behind(g.global_position, 0.1) >= 0:
			met[g.get_instance_id()] = true
			arena.knock_about(g, g.global_position, Vector3(way, 0.3, randf_range(-0.4, 0.4)).normalized(), 9)

# Like a deer before a car: who is on the tracks when the light comes stands still, lifts the head and looks into the light.
func dazzles() -> void:
	for e: Arena.Enemy in arena.get_tree().get_nodes_in_group("enemies"):
		if e.harks <= 0 and e.health > 0 and not e.parts and arena.is_ours(e) and e.rising <= 0 and absf(e.position.z - global_position.z) < Look.HALF + 0.3 and absf(e.position.y - global_position.y) < 2 and e.position.x > from and e.position.x < to:
			e.hark(0.5 - t)
			e.hears = train.global_position + Vector3(0, 1.45, 0)

# front: the nose has met the enemy. Otherwise the enemy walked into the side of the train.
func hits(e: Arena.Enemy, front: bool) -> void:
	var side := signf(e.position.z - global_position.z)
	var at: Vector3 = e.middle()
	arena.only_here(arena.spray.bind(at, Vector3(way, 0.5, side * 0.6).normalized(), 3.0 if front else 1.4))
	arena.play("cowcatcher" if front else "car_scrape", at, randf_range(0.85, 1.1))
	if front:
		took += 1
		taken += 1
		if taken <= gore.size():
			gore[taken - 1].show()
		arena.player.rattle(0.9)
	if not arena.is_ours(e):
		return
	if e.boss or e.giant:
		e.hurt(e.max_health / 3)
	elif front: # half of the enemies burst, and half fly
		arena.hurl(e, Vector3(way, 0, side * randf_range(0.05, 0.75)), randf_range(26, 38), e.health + (e.max_health * 8 if randf() < 0.45 or e.kind == "brute" else 0))
	else:
		arena.hurl(e, Vector3(way, 0, side * 1.1), 17, 70)

# The train throws the player aside, the way the player was going. A player who is in stronger hands is only pushed off the tracks.
func meets_player() -> void:
	var me = arena.player
	if arena.over or me.edge.how or me.last.how or behind(me.position, 0.35) < 0:
		return
	var off: float = me.position.z - global_position.z
	var side := signf(off) if absf(off) > 0.5 else signf(me.velocity.z) if absf(me.velocity.z) > 0.5 else 1.0 if randf() < 0.5 else -1.0
	if hit_me <= 0:
		hit_me = 1.0
		arena.play("train_blow")
		arena.play_for_all("train_coat", me.position + Vector3.UP)
		me.rattle(3.0)
		if me.suit:
			me.suit.hit(HURTS + 30, me.position - Vector3(way, 0, 0))
			me.suit.rocked(Vector3(-way * 0.5, 0, -side))
		else:
			arena.spray(me.position + Vector3.UP, Vector3(way, 0.4, side).normalized(), 2.0)
			me.hurt(HURTS, me.position - Vector3(way, 0, side * 0.4) * 2 + Vector3.UP)
			if not arena.over and me.flight.begins("leaps"):
				me.flight.by = -1
				me.velocity = Vector3(way * 8.5, 6.4, side * 8.0)
				me.neck.speed += Vector3(1.2, side * 2.0, -side * 3.0)
	me.move_and_collide(Vector3(0, 0, side * 0.3))

# --- Friends, and the console ---

func calls() -> String:
	if t < INF:
		return "The train is on the way already"
	if not leads():
		return "Only the player who leads can call the train"
	comes(1 if randf() < 0.5 else -1)
	return "Look along the tracks, and count the seconds"

# A crowd on the far side, who listen to the rails for a while before the crowd comes across.
func crowd(many: int) -> void:
	var all: Rect2i = Floors.beyond(number, arena.area.grow(-1))
	var free: Array = arena.map.keys().filter(func(c: Vector2i) -> bool: return all.has_point(c) and arena.map[c] == ".")
	free.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return absf(arena.cell_center(a.x, a.y).z - position.z) < absf(arena.cell_center(b.x, b.y).z - position.z))
	var near: Array = free.slice(0, many * 3)
	near.shuffle()
	for k in mini(many, near.size()):
		arena.spawn_enemy("walker")
		var e: Arena.Enemy = arena.get_tree().get_nodes_in_group("enemies")[-1]
		e.vaults = Vector3.ZERO
		e.rising = 0
		e.ground = Arena.floor_y(number)
		e.position = arena.cell_center(near[k].x, near[k].y) + Vector3(randf_range(-0.5, 0.5), e.ground, randf_range(-0.5, 0.5))
		e.hark(randf_range(4.5, 7.0))
		e.hears = to_global(Vector3(from - 200, 2, 0))

func hear(v: Array) -> void:
	if Arena.Coop.fits(v, [TYPE_INT, TYPE_INT, TYPE_FLOAT]) and v[0] == number and absi(v[1]) == 1 and v[2] >= -COMES and v[2] < gone() + LEAVES:
		if t < INF and way == v[1] and absf(v[2] - t) < 5: # the same train
			late = v[2] - t if v[2] - t > 0.1 or v[2] - t < -0.1 and t < -STARES else 0.0 # never back once everybody sees the train
			return
		if t < INF:
			ends()
		comes(v[1], v[2])

func state() -> Array:
	return [number, way, t if t < INF else -99.0, taken]

func hear_state(v: Variant) -> void:
	if not v is Array or not Arena.Coop.fits(v, [TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_INT]) or v[0] != number:
		return
	taken = clampi(v[3], 0, 999)
	for i in gore.size():
		gore[i].visible = i < taken
	hear(v.slice(0, 3))

func _exit_tree() -> void:
	if is_instance_valid(train) and is_instance_valid(arena) and arena.is_inside_tree():
		quiet_rails()

func quiet_rails() -> void:
	arena.hush(train.get_node_or_null("motor_heavy_train"))
	arena.hush(get_node_or_null("motor_track_sings"))
