extends Node3D
# A dead boss's bell. The bell hangs in a frame of girders near the stairs once the boss is dead, and stays there while the player shops: the bell is the
# bet. Go on up, or hit the bell (V, or a shot). The first stroke only wakes everything: dust, a groan through the whole building, and the
# dead turn all heads to the player. The second stroke brings the tower down (collapse.gd). The player has to mean both: a player who just keeps firing
# rings the bell once. Then the bell breaks loose and goes first, straight down through the floor, which is the player's first way out.

const Arena := preload("res://game/arena.gd")
const Bodies := preload("res://game/bodies.gd")
const HIGH := 3.5
const BIG := 3.1 # times as big as on the ram's head
const RISES := 1.7 # seconds to come up out of the floor
const AGAIN := 0.7 # seconds of quiet before a hit is another stroke

var arena: Node3D
var strokes := 0
var quiet_for := 9.0
var swings := Node3D.new()
var angle := 0.0
var speed := 0.0
var way := 1.0
var up := 0.0
var body := StaticBody3D.new()
var glow: OmniLight3D
var falls := -1.0 # metres a second, once the bell has broken loose
var starers := {} # who looks at you, and for how long

static func hang(from: Node3D) -> void:
	var bell: Node3D = load("res://game/toll.gd").new()
	bell.arena = from
	bell.position = place(from)
	bell.rotation.y = PI if Arena.stairs_of(from.wave).up < 0 else 0.0
	from.level.add_child(bell)
	from.toll = bell
	for side: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
		from.in_the_way(bell.position + side)

# As near the stairs as there's room for the bell, and if there is, where nothing is in the bell's way on the floor below either.
static func place(from: Node3D) -> Vector3:
	var best: Vector3 = from.by_stairs(3.9, 8.9)
	var least := INF
	var usual := best
	var below: Dictionary = from.Floors.generate(from.tower_seed, from.wave - 1) if from.wave > 1 else {}
	var others: Array = from.yard.market.map(func(m: Array) -> Vector3: return m[2]) + from.yard.coffins.filter(func(c: Variant) -> bool: return is_instance_valid(c)).map(func(c: Node3D) -> Vector3: return c.position)
	var middle: Vector2i = from.cell_of(usual)
	for x in range(-7, 8):
		for y in range(-7, 8):
			var r := Rect2i(middle + Vector2i(x, y), Vector2i(2, 2))
			var at := Vector3(r.position.x + 1, 0, r.position.y + 1) * Arena.CELL
			var far := at.distance_to(usual) + (0.0 if goes_down(from, r, below) else 12.0)
			if far >= least or others.any(func(o: Vector3) -> bool: return absf(o.x - at.x) < 3.4 and absf(o.z - at.z) < 2.9):
				continue
			if Arena.cells_of(r.grow(1)).all(func(c: Vector2i) -> bool: return from.map.get(c, " ") not in "#cD") and Arena.cells_of(r).all(func(c: Vector2i) -> bool: return from.map.get(c, " ") == "." and not from.Floors.lane(from.wave).has_point(c)):
				best = at
				least = far
	return best

# Whether the bell could fall through there: nothing stands below, and no stairs.
static func goes_down(from: Node3D, r: Rect2i, below: Dictionary) -> bool:
	var n: int = from.wave
	for k: int in [n, n - 1, n - 2]:
		if k > 0 and Arena.stairs_of(k).cells.grow(1).intersects(r):
			return false
	var cells := Arena.cells_of(r)
	return cells.all(func(c: Vector2i) -> bool: return below.get(c, " ") in ".cS") and cells.any(func(c: Vector2i) -> bool: return below.get(c, " ") == ".")

# Where the bell goes through the floor, or nothing.
func falls_through() -> Rect2i:
	var r := Rect2i(Vector2i(roundi(position.x / Arena.CELL) - 1, roundi(position.z / Arena.CELL) - 1), Vector2i(2, 2))
	return r if arena.wave > 1 and goes_down(arena, r, arena.Floors.generate(arena.tower_seed, arena.wave - 1)) else Rect2i()

# For the console: straight to that floor, and down again.
static func from_here(from: Node3D, n: int) -> void:
	from.go_to_floor(n)
	var run = from.Collapse.new(from, n)
	run.counts = false # or you'd have a cemetery full of stones that nobody earned
	run.start()

func _ready() -> void:
	var d: RefCounted = arena.Dressing.new({}, 9)
	for side: float in [-1.0, 1.0]:
		d.add(Vector3(0.34, HIGH, 0.34), Vector3(side * 1.75, HIGH / 2, 0), d.paint("3a2f28", 0.4))
		d.add(Vector3(0.5, 0.16, 1.5), Vector3(side * 1.75, 0.08, 0), d.paint("2c2420", 0.4))
		for k: float in [-1.0, 1.0]:
			d.add(Vector3(0.16, 1.7, 0.16), Vector3(side * 1.75, 0.72, k * 0.42), d.paint("41352c", 0.4), Vector3(-k * 0.5, 0, 0))
	d.add(Vector3(4.3, 0.36, 0.42), Vector3(0, HIGH, 0), d.paint("3a2f28", 0.4))
	for k in 7:
		d.add(Vector3(0.3, 0.42, 0.5), Vector3(-1.5 + k * 0.5, HIGH + 0.02, 0), d.paint(["503c30", "2c2420"][k % 2], 0.4))
	Arena.batch(self, d.boxes)
	swings.position.y = HIGH - 0.2
	add_child(swings)
	var bell := Bodies.prop("bell", Arena.Bodies.Giants.bell())
	bell.scale = Vector3.ONE * BIG
	bell.position.y = -0.56 * BIG
	swings.add_child(bell)
	swings.add_child(Arena.mesh_box(Vector3(0.09, 1.7, 0.09), Arena.matte(Color("2c2a26")), Vector3(0, -1.55, 0)))
	swings.add_child(Arena.mesh_box(Vector3(0.36, 0.4, 0.36), Arena.matte(Color("37332c")), Vector3(0, -2.45, 0)))
	body.collision_layer = Arena.WORLD
	var parts := [[Vector3(0.4, HIGH, 0.4), Vector3(-1.75, HIGH / 2, 0), 0.0], [Vector3(0.4, HIGH, 0.4), Vector3(1.75, HIGH / 2, 0), 0.0]]
	for ring: Array in Arena.Bodies.Giants.RINGS: # round as the bell is, or blood would hang beside the bell
		for k in 2:
			parts.append([Vector3(ring[1] * 1.72, ring[2], ring[1] * 1.72) * BIG, Vector3(0, HIGH - 0.2 + (ring[0] - 0.56) * BIG, 0), k * PI / 4])
	for part: Array in parts:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = part[0]
		shape.position = part[1]
		shape.rotation.y = part[2]
		body.add_child(shape)
	add_child(body)
	for k in 2: # made now, and not when the bell is falling (collapse.gd)
		Bodies.prop("bell%d" % k, Bodies.Giants.bell(k)).free()
	glow = OmniLight3D.new()
	glow.position = Vector3(0, 0.5, 2.6)
	glow.light_color = Color("ff9a50")
	glow.light_energy = 3.0
	glow.light_specular = 0.2
	glow.omni_range = 7.5
	add_child(glow)
	position.y = -HIGH - 0.6
	arena.play("hoist_bell", to_global(Vector3(0, HIGH, 0)))

func in_reach(me: Node3D, far := 3.0) -> bool:
	var to := global_position + Vector3.UP * 0.9 - me.global_position
	return up >= 1 and absf(to.y) < 2.5 and Vector2(to.x, to.z).length() < far and Vector2(to.x, to.z).normalized().dot(Vector2(-me.global_basis.z.x, -me.global_basis.z.z)) > 0.75 and not arena.collapse

func prompt() -> String:
	return "[V] Ring the bell: the tower comes down. Run." if strokes == 0 else "[V] Once more, and the tower comes down"

# The player has fired any gun: did the shot go towards the bell? With the scythe the shot is a blow.
func shot_at(me: Node3D, way: Vector3, fast := 0.0) -> void:
	var from: Vector3 = me.camera.global_position
	var hit: Dictionary = arena.ray(from, from + way * 60, Arena.WORLD)
	if hit and hit.collider == body:
		get_tree().create_timer(from.distance_to(hit.position) / fast if fast else 0.02, false).timeout.connect(struck.bind(way))

# A blow or a shot. from: which way the blow or shot went.
func struck(from: Vector3) -> void:
	var before := quiet_for
	quiet_for = 0.0
	if up < 1 or arena.collapse or before < AGAIN:
		return
	way = signf((global_basis.inverse() * from).z)
	way = way if way else 1.0
	stroke(strokes + 1)
	if arena.coop:
		arena.coop.net.tell("stroke", [strokes])

func stroke(n: int) -> void:
	if arena.collapse or n <= strokes:
		return
	strokes = n
	quiet_for = 0.0
	speed -= way * (1.0 if n == 1 else 1.7) # away from you first
	var here := global_position + Vector3.UP * 1.8
	arena.only_here(func() -> void:
		arena.play("wake_bronze" if n == 1 else "death_knell", here)
		if n == 1:
			arena.play("answer_dead"))
	arena.player.shake = maxf(arena.player.shake, 0.8 if n == 1 else 1.5)
	for k in 9 * n: # the dust comes out of every joint
		var at: Vector3 = arena.player.position + Vector3(randfn(0, 5), 3.9 if arena.shell else 5.4, randfn(0, 5))
		var dust = arena.burst(at, Color("a89a84").darkened(randf() * 0.4), 14, 0.14)
		dust.direction = Vector3.DOWN
		dust.spread = 20
		dust.slowest = 0.5
		dust.fastest = 5
		dust.life = 1.6
	for e in get_tree().get_nodes_in_group("bodies"): # everybody looks at you
		if e.parts and e.can_rise() and not e.pieces[1].has("gone"):
			starers[e] = 2.4 + randf()
			e.glare(Color("ff3a1a"), 1.4)
	if n > 1:
		var me = arena.player
		var away: Vector3 = (me.position - global_position) * Vector3(1, 0, 1)
		if away.length() < 7 and me.is_on_floor() and not me.suit: # the stroke throws the player back from the bell
			me.velocity = away.normalized() * 8 + Vector3.UP * 1.5
			me.neck.speed += Vector3(1.6, 0, 1.2)
			me.body.speed += Vector3(0, -2, 1.5)
		arena.Collapse.new(arena, arena.wave).start(self)

# The frame can't hold the bell any longer. Comes back when the bell is through the floor.
func breaks_loose() -> void:
	arena.play("yield_iron", global_position + Vector3.UP * HIGH)
	var end := create_tween()
	end.tween_property(self, "rotation:z", 0.07, 0.5).set_trans(Tween.TRANS_BOUNCE)
	await get_tree().create_timer(0.55, false).timeout
	falls = 1.0
	body.queue_free()
	await get_tree().create_timer(0.2, false).timeout
	arena.play("sink_bronze", global_position)

# There's no room for the bell to go. The frame stands, and the bell swings.
func stays() -> void:
	arena.play("yield_iron", global_position + Vector3.UP * HIGH, 0.76)


func _physics_process(delta: float) -> void:
	quiet_for += delta
	if falls > 0:
		falls += 15 * delta
		position.y -= falls * delta
		rotation.z += 0.35 * delta
		glow.light_energy = 0.0
		if position.y < -Arena.FLOOR_H - 0.4:
			arena.play("sink_bronze", global_position, 0.76)
			arena.play("stonefall", global_position, 0.7, 6)
			arena.player.shake = maxf(arena.player.shake, 1.2)
			if arena.collapse:
				arena.collapse.ruins.cloud(global_position + Vector3.UP * 1.5, Vector3.ZERO, 2.6)
			queue_free()
		return
	if up < 1:
		up = minf(up + delta / RISES, 1)
		position.y = lerpf(-HIGH - 0.6, 0, smoothstep(0, 1, up))
		if up >= 1:
			arena.play("lock_frame", global_position)
			arena.play("toll_reply", global_position + Vector3.UP * 2, 1.08, -8)
			speed += 0.4
	speed += (-angle * 7.5 - speed * 0.22) * delta
	var was := angle
	angle += speed * delta
	swings.rotation.x = angle
	if absf(angle) > 0.16 and signf(was - angle) != signf(angle) and absf(speed) < 0.05 and strokes: # the bell goes on alone, softer and softer
		arena.play("toll_reply", global_position + Vector3.UP * 2, 0.76 if strokes > 1 else 1.0, -9 + absf(angle) * 12)
	for e: Variant in starers.keys():
		starers[e] -= delta
		if not is_instance_valid(e) or not e.parts or starers[e] <= 0:
			starers.erase(e)
			if is_instance_valid(e) and e.health <= 0:
				e.glare(Color("15100c"), 1.0)
			continue
		var skull: RigidBody3D = e.pieces[1].get("part")
		if skull and not skull.freeze:
			skull.sleeping = false
			var to: Vector3 = (arena.player.camera.global_position - skull.global_position).normalized()
			skull.angular_velocity = skull.angular_velocity.lerp((-skull.global_basis.z).cross(to).limit_length(1) * 6, 1 - exp(-delta * 9))
