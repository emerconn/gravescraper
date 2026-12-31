extends "res://game/enemy.gd"
# The body of THE COLLECTOR (collector.gd says when the Collector comes, and what a touch takes): very tall and thin, a black coat that drags over the floor, a hat, a lantern in the left hand,
# a ledger on the belt, and nothing between collar and hat. The Collector is an enemy only so that every gun, boot and blast can meet the Collector. The Collector is in the group "collectors", never in "enemies",
# so nobody counts the Collector, nothing aims at the Collector without the player, and no floor waits.
#   rises    up the old stairs, step by step
#   walks    towards the nearest player, always as fast, with a footstep every STEP seconds
#   reaches  the long arm comes up, the Collector bends forward, and the hand closes
#   leans    the hand has met nobody and there is an edge ahead: bent far over the stone, where one push is enough
#   tips     over the edge
#   falls    down the outside of the tower
#   lifted, flies   the gravity gun
#   sinks    into a bottomless grave
#   stays    the player has gone up, and the stairs close

const Tint := preload("res://game/tint.gd")
const FLAT := Vector3(1, 0, 1)
const PACE := 1.1 # metres a second
const STEP := 0.8 # seconds from one footstep to the next
const REACH := {from = 2.3, to = 1.75, winds = 1.05, over = 1.6, rests = 4.0} # from: metres to the player at which the arm comes up. to: how far the hand reaches from the chest's middle
const LEANS := 2.8 # seconds over the stone
const HARD := 14.0 # so much pushing within a second or two sends the Collector over an edge, about three kicks. V is 7.5
const UNDER := 2.9 # metres that the steps under the floor go down
const HIP := 1.02
const SHOULDER := Vector3(0.27, 0.92, 0.0) # from the hips, and the same on the other side
const UPPER := 0.56
const FORE := 0.7
const CHAIN := 0.3 # from the hand to the lantern

static var nothing: StandardMaterial3D # between collar and hat: black, however bright the lamp

var collector: Node3D # collector.gd
var mode := "walks"
var t := 0.0 # seconds in that mode
var trunk_node := Node3D.new() # from the hips up
var skull := Node3D.new()
var arm_parts := [] # left and right: [upper arm, forearm with hand]
var boots: Array[Node3D] = []
var ledger := Node3D.new()
var lantern := Node3D.new()
var lamp: OmniLight3D
var dark: OmniLight3D # takes light away all around: every lamp near the Collector seems to go down
var swings := Vector3.ZERO # where the lantern hangs, and where the lantern hung a step ago
var swung := Vector3.ZERO
var coat: Coat
var beat := 0.0 # seconds since the last footstep
var foot := 0
var bends_by := 0.0 # how far the upper body is bent forward
var bend_to := 0.0
var grip := Vector3.ZERO # where the right hand is, as the hips see the hand
var shoved := Vector3.ZERO # metres a second, from pushes
var pressed := 0.0 # how hard the Collector was pushed lately
var rests_for := 0.0 # seconds until the arm comes up again
var aim_at := Vector3.ZERO # what the hand goes for
var landed := false # the hand has closed in this reach
var rim := {} # the edge that the Collector is at (brink.gd)
var from_here := Vector3.ZERO # where the mode began
var up_way := Vector3.FORWARD # out of the hole
var way_points := []
var tumbles := Vector3.ZERO
var told_at := Vector3.INF # what the friend who leads says: where, and which way the Collector looks
var told_yaw := 0.0
var wedged := 0.0 # seconds without getting on
var was_there := Vector3.ZERO

func _ready() -> void:
	add_to_group("collectors")
	kind = "collector"
	health = 1000000
	max_health = health
	told = health
	points = 0
	damage = 0
	rising = 0
	ground = position.y
	collision_layer = Arena.ENEMY
	collision_mask = Arena.SOLID | Arena.FENCE
	hull.shape = CapsuleShape3D.new()
	hull.shape.radius = 0.32
	hull.shape.height = 2.6
	hull.position.y = 1.3
	add_child(hull)
	add_child(body)
	skin = Arena.flesh.duplicate()
	builds()
	pieces = [{mesh = trunk_node}, {mesh = trunk_node}] # what a rope can be tied to
	Arena.show_in_the_dark(self)
	glides()

# --- What the Collector looks like ---

func builds() -> void:
	const CLOTH := ["0b0a0c", "0f0e11", "141216", "1b181d"]
	const BRASS := "8a7434"
	trunk_node.position.y = HIP
	body.add_child(trunk_node)
	body.add_child(Bodies.prop("collector_legs", [[CLOTH[0], Vector3(0.26, 0.9, 0.2), Vector3(0, 0.55, 0)]]))
	var chest := [
		[CLOTH[0], Vector3(0.3, 0.36, 0.2), Vector3(0, 0.08, 0)], [CLOTH[1], Vector3(0.34, 0.36, 0.22), Vector3(0, 0.4, 0)], [CLOTH[1], Vector3(0.44, 0.38, 0.25), Vector3(0, 0.74, 0)],
		[CLOTH[2], Vector3(0.62, 0.1, 0.3), Vector3(0, 0.95, 0.01)], [CLOTH[2], Vector3(0.5, 0.09, 0.3), Vector3(0, 1.01, 0.01)], [CLOTH[2], Vector3(0.36, 0.08, 0.27), Vector3(0, 1.07, 0.02)], # the shoulders slope
		[CLOTH[1], Vector3(0.13, 0.12, 0.3), Vector3(-0.35, 0.92, 0.01), Vector3(0, 0, 0.35)], [CLOTH[1], Vector3(0.13, 0.12, 0.3), Vector3(0.35, 0.92, 0.01), Vector3(0, 0, -0.35)],
		[CLOTH[3], Vector3(0.05, 0.27, 0.24), Vector3(-0.15, 1.17, 0.02), Vector3(0, 0, 0.16)], [CLOTH[3], Vector3(0.05, 0.27, 0.24), Vector3(0.15, 1.17, 0.02), Vector3(0, 0, -0.16)],
		[CLOTH[3], Vector3(0.3, 0.3, 0.05), Vector3(0, 1.18, 0.14), Vector3(0.12, 0, 0)], # a collar that stands up
		[CLOTH[3], Vector3(0.09, 0.2, 0.04), Vector3(-0.1, 1.09, -0.13), Vector3(0.1, 0, -0.35)], [CLOTH[3], Vector3(0.09, 0.2, 0.04), Vector3(0.1, 1.09, -0.13), Vector3(0.1, 0, 0.35)]]
	for k in 4:
		chest.append([BRASS, Vector3(0.03, 0.03, 0.02), Vector3(0.05, 0.24 + k * 0.18, -0.128)])
	trunk_node.add_child(Bodies.prop("collector_trunk", chest))
	skull.position = Vector3(0, 1.2, 0)
	trunk_node.add_child(skull)
	if not nothing:
		nothing = StandardMaterial3D.new()
		nothing.albedo_color = Color.BLACK
		nothing.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		nothing.disable_fog = true # like the moon, so nothing new is drawn (warmup.gd)
	skull.add_child(Arena.mesh_box(Vector3(0.21, 0.27, 0.22), nothing, Vector3(0, 0.11, 0)))
	skull.add_child(Bodies.prop("collector_hat", [
		[CLOTH[2], Vector3(0.52, 0.025, 0.5), Vector3(0, 0.26, 0)], [CLOTH[2], Vector3(0.6, 0.022, 0.34), Vector3(0, 0.255, 0)], [CLOTH[2], Vector3(0.36, 0.022, 0.58), Vector3(0, 0.25, 0), Vector3(0.05, 0, 0)], # the brim
		[CLOTH[2], Vector3(0.29, 0.1, 0.29), Vector3(0, 0.31, 0)], ["3a1414", Vector3(0.3, 0.05, 0.3), Vector3(0, 0.3, 0)],
		[CLOTH[2], Vector3(0.27, 0.16, 0.27), Vector3(0.005, 0.43, 0.005), Vector3(0.02, 0.1, 0.03)], [CLOTH[3], Vector3(0.28, 0.12, 0.28), Vector3(0.02, 0.56, 0.01), Vector3(0.05, 0.05, -0.06)],
		["c9bd9a", Vector3(0.09, 0.12, 0.008), Vector3(0.09, 0.36, -0.152), Vector3(0, 0, -0.14)]])) # a paper in the hatband
	for k in 2:
		var upper := Bodies.prop("collector_sleeve", [[CLOTH[1], Vector3(0.14, UPPER, 0.15), Vector3(0, -UPPER / 2, 0)], [CLOTH[2], Vector3(0.17, 0.16, 0.18), Vector3(0, -0.05, 0)]])
		var fore := Node3D.new()
		fore.add_child(Bodies.prop("collector_cuff", [[CLOTH[1], Vector3(0.125, 0.4, 0.135), Vector3(0, -0.18, 0)], [CLOTH[3], Vector3(0.17, 0.09, 0.18), Vector3(0, -0.39, 0)], # a wide cuff, and a wrist far too long for the sleeve
			["8c8574", Vector3(0.05, 0.16, 0.045), Vector3(0, -0.5, 0)]]))
		fore.add_child(Bodies.prop("collector_hand%d" % k, hand_of(k == 1)))
		trunk_node.add_child(upper)
		trunk_node.add_child(fore)
		arm_parts.append([upper, fore])
	ledger.position = Vector3(0.27, 0.02, 0.05)
	trunk_node.add_child(ledger)
	ledger.add_child(Bodies.prop("collector_ledger", [[BRASS, Vector3(0.02, 0.18, 0.02), Vector3(0, -0.06, 0)], ["3a1d14", Vector3(0.09, 0.4, 0.3), Vector3(0, -0.34, 0)], ["b8ab86", Vector3(0.066, 0.37, 0.29), Vector3(0, -0.34, -0.012)],
		[BRASS, Vector3(0.1, 0.05, 0.05), Vector3(0, -0.17, -0.13)], [BRASS, Vector3(0.1, 0.05, 0.05), Vector3(0, -0.52, -0.13)], ["6b1a14", Vector3(0.02, 0.14, 0.03), Vector3(0, -0.6, 0.02)]]))
	for k in 2:
		var boot := Bodies.prop("collector_boot", [["1a171a", Vector3(0.1, 0.09, 0.3), Vector3(0, 0.05, -0.04)], ["241f22", Vector3(0.09, 0.05, 0.1), Vector3(0, 0.035, -0.22)]])
		body.add_child(boot)
		boots.append(boot)
	add_lantern()
	coat = Coat.new()
	coat.setup(self)

func add_lantern() -> void:
	const IRON := "5a4c30"
	lantern.top_level = true
	add_child(lantern)
	var frame := [["4a4030", Vector3(0.014, CHAIN, 0.014), Vector3(0, CHAIN / 2, 0)], [IRON, Vector3(0.17, 0.035, 0.17), Vector3(0, -0.02, 0)], [IRON, Vector3(0.09, 0.05, 0.09), Vector3(0, 0.02, 0)], [IRON, Vector3(0.18, 0.035, 0.18), Vector3(0, -0.27, 0)]]
	for k in 4:
		frame.append([IRON, Vector3(0.018, 0.24, 0.018), Vector3(0.07 * (1 - k % 2 * 2), -0.14, 0.07 * (1 - k / 2 * 2))])
	lantern.add_child(Bodies.prop("collector_lantern", frame))
	lantern.add_child(Arena.mesh_box(Vector3(0.05, 0.13, 0.05), Arena.glow(Color("d6f0c8"), 5.0), Vector3(0, -0.16, 0)))
	lamp = Arena.lamp_of(Color("cfe6b8"), 5.5, 1.5, Vector3(0, -0.16, 0))
	lamp.add_to_group("bare") # the lantern swings, and shadows would be drawn anew in every step
	lantern.add_child(lamp)
	dark = Arena.lamp_of(Color("fff4e4"), 7.5, 0.0, Vector3(0, 1.4, 0))
	dark.light_negative = true
	dark.light_specular = 0.0
	dark.add_to_group("bare")
	add_child(dark)
	arena.bounce.lights.erase(dark) # the light that bounces only adds up

# A long hand of bone and grey skin.
static func hand_of(open: bool) -> Array:
	var all := [["8c8574", Vector3(0.085, 0.11, 0.035), Vector3(0, -0.62, 0)]]
	for i in 4:
		var x := (i - 1.5) * 0.024
		var spread := (i - 1.5) * (0.12 if open else 0.02)
		var long: float = [0.1, 0.12, 0.125, 0.105][i]
		all.append(["9a927e", Vector3(0.017, long, 0.017), Vector3(x + sin(spread) * long / 2, -0.67 - long / 2, -0.012), Vector3(0.25, 0, spread)])
		all.append(["b0a68c", Vector3(0.013, long, 0.013), Vector3(x + sin(spread) * long * 1.5, -0.665 - long * 1.42, -0.055), Vector3(0.7 if open else 1.5, 0, spread)])
	all.append(["9a927e", Vector3(0.018, 0.11, 0.018), Vector3(0.062, -0.63, -0.02), Vector3(0.3, 0, 0.6)])
	return all

# --- Every step ---

func turns_to(what: String) -> void:
	mode = what
	t = 0.0
	from_here = position
	landed = false

func _physics_process(delta: float) -> void:
	t += delta
	clock += delta
	rests_for -= delta
	pressed = move_toward(pressed, 0, delta * 7)
	shoved = shoved.lerp(Vector3.ZERO, 1 - exp(-4 * delta))
	bend_to = 0.0
	if mode in ["walks", "reaches", "leans", "lifted", "flies"] and not collector.leads():
		goes_along(delta)
	call(mode, delta)
	poses(delta)
	coat.step(delta)

# A friend's machine leads the way, and this machine only goes there.
func goes_along(delta: float) -> void:
	if told_at == Vector3.INF:
		return
	var off := told_at - position
	position += off * (1.0 if off.length() > 4 else minf(delta * 5, 1))
	rotation.y = lerp_angle(rotation.y, told_yaw, minf(delta * 6, 1))

# The same footstep, over and over, and a little frost where the foot stood.
func treads(delta: float) -> void:
	beat += delta
	if beat < STEP:
		return
	beat -= STEP
	foot = 1 - foot
	collector.footstep(position + basis.x * (foot * 2 - 1) * 0.13, basis)

func rises(delta: float) -> void:
	var u := clampf(t / (STEP * 9), 0, 1)
	position = from_here + up_way * lerpf(-1.1, 1.75, u) + Vector3.UP * -UNDER * (1 - smoothstep(0, 1, (floorf(u * 9) + smoothstep(0.3, 1.0, fposmod(u * 9, 1.0))) / 9)) # one stair, and then the next
	rotation.y = atan2(-up_way.x, -up_way.z)
	treads(delta)
	if u >= 1:
		position.y = ground
		collector.is_up()
		turns_to("walks")

func walks(delta: float) -> void:
	treads(delta)
	if not collector.leads():
		return
	if not arena.is_roof(position) and is_on_floor() == false and position.y < ground - 0.4:
		turns_to("falls")
		return
	var to: Vector3 = collector.goal() - position
	think -= delta
	if think <= 0:
		think = 0.35
		route = arena.path(position, position + to)
	var flat := to * FLAT
	var far := flat.length()
	var way := flat
	if route.size() > 2:
		way = (arena.cell_center(route[1].x, route[1].y) - position) * FLAT
		if way.length() < 0.5:
			route.remove_at(0)
	if far < 1.0:
		way = Vector3.ZERO
	goes(way.normalized() * PACE, delta)
	faces_way(way if way else flat, delta, 2.2)
	parts_crowd(delta)
	opens_doors(way)
	if far < REACH.from and absf(to.y) < 2.4 and rests_for <= 0 and collector.may_reach() and arena.ray(position + Vector3.UP * 1.9, position + to + Vector3.UP * 1.3, Arena.WORLD).is_empty():
		reaches_for(position + flat)
		collector.tells(["reaches", aim_at])

# Never faster, and never still: whatever is in the way for too long doesn't stop the Collector.
func goes(want: Vector3, delta: float) -> void:
	var speed_now := want + shoved
	velocity = Vector3(speed_now.x, velocity.y - 18 * delta, speed_now.z)
	move_and_slide()
	if want and (position - was_there).length() < PACE * 0.3 * delta:
		wedged += delta
	else:
		wedged = maxf(wedged - delta * 2, 0)
	was_there = position
	if wedged > 1.2:
		var there := position + want * delta
		if arena.is_roof(there):
			position = there

func faces_way(way: Vector3, delta: float, fast: float) -> void:
	if way.length() > 0.05:
		rotation.y = rotate_toward(rotation.y, atan2(-way.x, -way.z), fast * delta)

# Enemies step aside, and stand still until the Collector has gone past.
func parts_crowd(delta: float) -> void:
	for e: Node3D in arena.near(position, 2.0):
		if e.parts or e.rising > 0 or e.health <= 0 or e.boss or e.giant or not arena.is_ours(e):
			continue
		var off: Vector3 = (e.position - position) * FLAT
		var side := basis.x * (1.0 if off.dot(basis.x) >= 0 else -1.0)
		e.velocity += (side * 1.4 + off.normalized() * 0.6) * (1 - off.length() / 2.2) * 26 * delta

func opens_doors(way: Vector3) -> void:
	if not arena.shell:
		return
	for k in 2:
		var cell := Arena.cell_at(position + way.normalized() * (0.7 + k * 0.8))
		if arena.shell.doors.has(cell):
			arena.shell.open_door(cell, way.normalized(), 1.0)

func reaches_for(at: Vector3) -> void:
	aim_at = at
	turns_to("reaches")
	arena.play("grasp", position + Vector3.UP * 1.8, 0.62)

func reaches(delta: float) -> void:
	treads(delta)
	var way := (aim_at - position) * FLAT
	faces_way(way, delta, 5.0)
	bend_to = 0.5 * smoothstep(0.2, 1.0, t / REACH.winds) * (1 - smoothstep(REACH.winds + 0.15, REACH.over, t))
	if collector.leads(): # one long step, up to where the hand gets there
		goes(way.normalized() * PACE * 1.5 if way.length() > 1.5 and t < REACH.winds else Vector3.ZERO, delta) # with room for the arm
	if t >= REACH.winds and not landed:
		landed = true
		if collector.meets(self):
			rests_for = REACH.rests
	if t < REACH.over:
		return
	rests_for = maxf(rests_for, 1.2)
	turns_to("walks")
	if collector.leads():
		rim = Brink.ahead(self, -basis.z, 2.8)
		if rim:
			leans_out(rim)
			collector.tells(["leans", rim.rim, rim.out])

func edge_ahead(way: Vector3, far: float) -> Dictionary:
	return Brink.edge(self, way, far)

# The hand went past the player and over the edge, and the rest of the Collector follows as far as the hips.
func leans_out(edge: Dictionary) -> void:
	rim = edge
	turns_to("leans")
	arena.play("rim_creak", edge.rim, 0.7)

func leans(delta: float) -> void:
	bend_to = 1.25 * smoothstep(0, 0.5, t) * (1 - smoothstep(LEANS - 0.7, LEANS, t))
	var at: Vector3 = rim.rim - rim.out * 0.72
	var way := (at - position) * FLAT
	faces_way(rim.out, delta, 6.0)
	if collector.leads():
		goes(way * 4, delta)
	if t > LEANS:
		rests_for = 1.0
		turns_to("walks")

func tips(delta: float) -> void:
	var u := smoothstep(0, 0.75, t)
	var over: Vector3 = Vector3(rim.rim.x, maxf(rim.rim.y, ground), rim.rim.z) + rim.out * 0.25
	position = from_here.lerp(over + Vector3.DOWN * 0.9, u) + Vector3.UP * sin(u * PI) * 0.35
	body.rotation.x = -1.9 * u * u
	faces_way(rim.out, delta, 7.0)
	if t > 0.75:
		velocity = rim.out * 2.6 + Vector3.DOWN * 1.5
		tumbles = Vector3(-1.7, 0, randf_range(-0.4, 0.4))
		turns_to("falls")

func falls(delta: float) -> void:
	if t <= delta * 1.5:
		collision_mask = 0
		collector.goes_over()
	velocity = velocity.lerp(Vector3.ZERO, delta * 0.25) + Vector3.DOWN * 14 * delta # so much cloth
	position += velocity * delta
	body.rotation += tumbles * delta
	if t > 6:
		queue_free()

func stays(_delta: float) -> void:
	bend_to = -0.25 # looks up after the player

# A bottomless grave takes the Collector like anybody else.
func falls_in(hole: Vector3) -> void:
	if mode in ["sinks", "falls", "rises"]:
		return
	way_points = [hole]
	collision_mask = 0
	turns_to("sinks")
	collector.goes_over()

func sinks(delta: float) -> void:
	position = from_here.lerp(way_points[0], smoothstep(0, 0.45, t)) + Vector3.UP * (0.8 * sin(PI * minf(t / 0.6, 1)) - 3.4 * smoothstep(0.4, 1.0, t))
	body.rotation.x += 1.5 * delta
	if t > 1.0:
		queue_free()

# --- Pushes: the only thing that the Collector feels ---

# way: where to. power: as for any enemy (V is 7.5, a shotgun 15 and more).
func shoves(way: Vector3, power: float) -> void:
	if not collector.leads(): # the friend's machine moves the Collector
		collector.tells(["push", way, power])
		return
	if mode == "leans":
		over_the_edge(rim)
		return
	if mode not in ["walks", "reaches"]:
		return
	way = (way * FLAT).normalized()
	shoved = (shoved + way * power * 0.16).limit_length(6)
	pressed += power
	var edge := edge_ahead(way, 1.25)
	if edge and pressed > HARD:
		over_the_edge(edge)

func over_the_edge(edge: Dictionary) -> void:
	rim = edge
	if edge.get("pane", -1) >= 0:
		arena.shell.break_pane(edge.pane, edge.out)
	collision_mask = 0
	turns_to("tips")
	arena.play("rim_stagger", edge.rim, 0.7)
	collector.tells(["tips", edge.rim, edge.out])

# A shot, a blow or a blast: dust out of the cloth, and no wound.
func hurt(amount: int, _head := false) -> void:
	var from := away()
	coat.kicks(from, clampf(amount / 60.0, 0.4, 2.5))
	arena.only_here(arena.burst.bind(position + Vector3.UP * randf_range(0.9, 1.9) - from * 0.3, Color("4a453e"), clampi(amount / 12, 3, 14), 0.05))
	if Engine.get_physics_frames() - recent_frame > 6:
		recent_frame = Engine.get_physics_frames()
		arena.play("coat_fists", position + Vector3.UP * 1.4, 0.7, -4)
	collector.shrugs()
	if mode == "leans":
		shoves(from, 20)

func blasted(at: Vector3, amount: int) -> void:
	hurt(amount)
	shoves(position - at, clampf(amount * 0.11, 6, 30))

func stagger(way: Vector3, power: float) -> void:
	shoves(way, power)

func launch(dir: Vector3, power: float) -> void:
	shoves(dir, power)

# A rope that drags (rope.gd) takes the feet away: at an edge that is enough.
func limp(_joined := true) -> void:
	shoves(basis.z if mode != "leans" else rim.out, 3)

func swept(way: Vector3) -> void:
	shoves(way, 12)

# --- The gravity gun ---

func grab(at: Vector3) -> void:
	if mode in ["rises", "tips", "falls", "sinks", "stays"]:
		return
	held_at = at
	held = HELD_TIME
	collector.tells(["grab", at])
	if not collector.leads():
		return
	velocity = Vector3.ZERO
	turns_to("lifted")

func lifted(delta: float) -> void:
	held -= delta
	body.rotation = Vector3(sin(t * 1.7) * 0.3, body.rotation.y + delta * 0.7, sin(t * 1.3) * 0.35)
	if not collector.leads():
		return
	velocity = velocity.lerp(((held_at - Vector3.UP * 1.4 - position) * 4).limit_length(9), 1 - exp(-5 * delta))
	collision_mask = Arena.SOLID
	move_and_slide()
	if held <= 0:
		way_points = []
		turns_to("flies")

func throw_to(points: Array, _power: int, _solid := true, _eye: Variant = null) -> void:
	held = 0.0
	if not collector.leads():
		collector.tells(["thrown", PackedVector3Array(points)])
		return
	way_points = points.duplicate()
	turns_to("flies")

func flies(delta: float) -> void:
	if not collector.leads():
		body.rotation += Vector3(-2.2, 0.0, 0.8) * delta
		return
	collision_mask = Arena.SOLID if way_points.size() < 2 else 0
	if way_points and t < 2.0:
		var to: Vector3 = way_points[0] - position - Vector3.UP * 1.2
		velocity = to.normalized() * 15
		if to.length() < 15 * delta * 1.5:
			way_points.pop_front()
			tumbles = Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
	else:
		velocity.y -= 16 * delta
	body.rotation += Vector3(-2.2, 0.0, 0.8) * delta
	if collision_mask:
		move_and_slide()
	else:
		position += velocity * delta
	if not arena.is_roof(position) and position.y < ground + 1.2:
		tumbles = Vector3(-2, 0, 0.5)
		turns_to("falls")
	elif arena.is_roof(position) and (is_on_floor() or position.y < ground) and velocity.y <= 0.1: # and the Collector stands there as if nothing had happened
		position.y = maxf(position.y, ground)
		velocity = Vector3.ZERO
		collision_mask = Arena.SOLID | Arena.FENCE
		body.rotation = Vector3.ZERO
		way_points.clear()
		arena.play("backfall", position, 0.6)
		arena.dig(position, 0.4)
		rests_for = 2.0
		turns_to("walks")

# --- Nothing else means anything to the Collector ---

func clings_on(_amount: int, _chance := CLING, _waist := false, _way := Vector3.ZERO) -> bool: return false
func struck(_from: Vector3, _dir: Vector3) -> Dictionary: return {}
func is_head(_at: Vector3) -> bool: return false
func chill(_amount: float, hit: int, _power: int) -> void: hurt(hit)
func nail(dir: Vector3, _fuse: float, _power: int) -> void: shoves(dir, 2)
func wound(_i: int, _at: Vector3, _power: int) -> void: pass
func maul(_hit: Dictionary, _s: Dictionary, _dir: Vector3, _force: float) -> void: pass
func slice(_plane: Plane, _way: Vector3) -> void: pass
func gash(_plane: Plane, _way: Vector3) -> void: pass
func blow_apart(_chance: float) -> void: pass
func sever(_i: int, _speed_now: Vector3) -> void: pass
func lose(_i: int) -> void: pass
func pop(_i: int) -> void: pass
func shove(_speed_now: Vector3) -> void: pass
func smash(_hurts: int) -> void: pass
func slide(_way: Vector3) -> void: pass
func unearth() -> void: pass
func hark(_secs: float) -> void: pass
func lose_track(_secs: float) -> void: pass
func gapes(_at: Vector3, _secs: float) -> void: pass
func excite(_much: float) -> void: pass
func usual_eyes() -> void: pass
func tint() -> void: pass
func blacken() -> void: pass
func mouth() -> Vector3: return position + Vector3.UP * 2.2
func disturbed() -> bool: return false

# --- How the Collector moves ---

func poses(delta: float) -> void:
	bends_by = lerpf(bends_by, bend_to, 1 - exp(-6 * delta))
	var on := beat / STEP # one footstep to the next
	var side := foot * 2 - 1.0
	var steps_ := mode in ["walks", "rises"] or mode == "reaches" and t < REACH.winds
	var up := sin(on * PI) * 0.03 if steps_ else 0.0
	trunk_node.position = Vector3(-side * 0.02 * sin(on * PI), HIP + up, 0)
	trunk_node.rotation = Vector3(-bends_by, side * 0.05 * cos(on * PI), side * 0.025 * sin(on * PI))
	for k in 2: # the toes come out under the hem
		var ahead := smoothstep(0.35, 0.95, on) if k != foot else 1 - on
		boots[k].position = Vector3((k * 2 - 1) * 0.12, sin(PI * smoothstep(0.35, 0.95, on)) * 0.07 if k != foot else 0.0, 0.16 - 0.5 * ahead if steps_ else 0.0)
	# The head stays on the player, whatever the rest does.
	var eyes_at: Vector3 = trunk_node.global_transform.affine_inverse() * collector.eyes() - skull.position
	var yaw := clampf(atan2(-eyes_at.x, -eyes_at.z), -1.4, 1.4)
	var pitch := clampf(atan2(eyes_at.y, Vector2(eyes_at.x, eyes_at.z).length()), -0.9, 0.8)
	skull.quaternion = skull.quaternion.slerp(Quaternion.from_euler(Vector3(pitch, yaw, 0.08 * sin(clock * 0.7))), 1 - exp(-3 * delta))
	# The right arm hangs, and comes up for the player.
	var hangs := Vector3(0.36, -0.22, -0.05 - side * 0.06 * cos(on * PI))
	var to := hangs
	if mode == "reaches":
		var out := smoothstep(0.0, 0.75, t / REACH.winds) * (1 - smoothstep(REACH.winds + 0.12, REACH.over, t))
		var short := (position - aim_at) * FLAT
		var there: Vector3 = trunk_node.global_transform.affine_inverse() * (aim_at + Vector3.UP * 1.78 + short.normalized() * (0.75 if t < REACH.winds * 0.85 else 0.35)) # the player sees the hand open right before the eyes, and close
		to = hangs.lerp(SHOULDER + (there - SHOULDER).limit_length(UPPER + FORE), out)
	elif mode == "leans":
		to = Vector3(0.2, 1.0, -1.3)
	elif mode in ["lifted", "flies", "falls", "tips", "sinks"]:
		to = Vector3(0.9 + sin(clock * 7) * 0.2, 1.2, -0.3 + cos(clock * 6) * 0.2)
	grip = grip.lerp(to, 1 - exp(-9 * delta)) if grip else to
	bends(1, grip, Vector3(0.7, -0.6, 0.5))
	var carries := Vector3(-0.34, 0.42, -0.46) if mode != "leans" else Vector3(-0.5, 0.5, 0.1)
	bends(0, carries, Vector3(-0.8, -0.5, 0.4))
	ledger.rotation = Vector3(sin(on * TAU) * 0.08 - trunk_node.rotation.x * 0.7, 0, -0.06 + sin(on * PI) * 0.05)
	swings_lantern(trunk_node.global_transform * (carries + Vector3(0, -0.06, -0.03)), delta)
	dark.light_energy = move_toward(dark.light_energy, 1.1 if mode not in ["falls", "sinks"] else 0.0, delta * 0.6)
	lamp.light_energy = 1.5 + sin(clock * 13) * 0.12 + sin(clock * 5.3) * 0.15

# Elbow and shoulder, so that the hand is there. Everything as the hips see the place.
func bends(k: int, to: Vector3, out: Vector3) -> void:
	var from := SHOULDER * Vector3(k * 2 - 1, 1, 1)
	var way := to - from
	var far := clampf(way.length(), 0.25, UPPER + FORE - 0.01)
	way = way.normalized()
	var aside := (out - way * out.dot(way)).normalized()
	var c := clampf((UPPER * UPPER + far * far - FORE * FORE) / (2 * UPPER * far), -1, 1)
	var elbow := from + (way * c + aside * sqrt(1 - c * c)) * UPPER
	arm_parts[k][0].transform = along(from, elbow)
	arm_parts[k][1].transform = along(elbow, from + way * far)

# Something that hangs down from a, turned so that the thing points to b.
static func along(a: Vector3, b: Vector3) -> Transform3D:
	var y := (a - b).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.95 else Vector3.UP).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), a)

func swings_lantern(hand: Vector3, delta: float) -> void:
	if swings == Vector3.ZERO or swings.distance_to(hand) > 2:
		swings = hand + Vector3.DOWN * CHAIN
		swung = swings
	var goes_on := (swings - swung) * 0.985
	swung = swings
	swings += goes_on + Vector3.DOWN * 12 * delta * delta
	swings = hand + (swings - hand).normalized() * CHAIN
	lantern.global_transform = Transform3D(along(hand, swings).basis, swings)

# --- The coat: cloth with weight ---

# Strips from the shoulders down to the floor, each a chain of points, as in drapes.gd. The points lie in the world, so the hem drags behind, the coat swings on when the Collector turns, and in a fall the coat
# streams upwards without another line. A body in the middle keeps the strips apart.
class Coat:
	const STRIPS := 15
	const POINTS := 8
	const LONG := 0.262 # metres from one point to the next, and up to so much more behind, where the coat drags
	const TRAIN := 0.075
	const STIFF := 0.22 # share of the way back to a straight line
	const FAR := 30.0 # metres: further off nobody sees the cloth move
	const COLORS := ["100e12", "131115", "0d0c0e"]
	const ROUND := [Vector2(0.29, 0.2), Vector2(0.27, 0.2), Vector2(0.23, 0.18), Vector2(0.21, 0.175), Vector2(0.21, 0.18), Vector2(0.23, 0.21), Vector2(0.27, 0.26), Vector2(0.32, 0.31), Vector2(0.36, 0.36)] # how wide the body is at each point, from the shoulders down: nothing hangs further in
	var who: Node3D
	var at := PackedVector3Array()
	var was := PackedVector3Array()
	var shown := PackedVector3Array()
	var nails := PackedVector3Array()
	var nails_shown := PackedVector3Array()
	var ways := PackedVector2Array() # which way each strip lies, seen from above
	var longs := PackedFloat32Array()
	var copies: MultiMesh
	var one: MultiMeshInstance3D
	func setup(of: Node3D) -> void:
		who = of
		for i in STRIPS:
			var a := (i + 0.5) * TAU / STRIPS + PI / 2 # the seam lies in front
			ways.append(Vector2(cos(a), -sin(a)))
			longs.append(LONG + TRAIN * maxf(-sin(a), 0.0))
		nails.resize(STRIPS)
		at.resize(STRIPS * POINTS)
		copies = Arena.many_of(Arena.box_mesh(Vector3.ONE), STRIPS * POINTS, "colors")
		one = MultiMeshInstance3D.new()
		one.multimesh = copies
		one.material_override = Arena.flesh
		one.top_level = true
		one.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		one.custom_aabb = AABB(Vector3.ONE * -4, Vector3.ONE * 8)
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # the body inside throws the shadow
		who.add_child(one)
		stains(0.0)
		hangs()
	# dust: how grey the way down the tower has made the coat, and the hem is always grey.
	func stains(dust: float) -> void:
		for i in STRIPS:
			for n in POINTS:
				var low := smoothstep(0.55, 1.0, (n + 1.0) / POINTS)
				copies.set_instance_color(i * POINTS + n, Tint.of_thing(Color(COLORS[(i * 7 + n * 3) % 3]).lerp(Color("4a443c"), clampf(low * 0.35 + dust * (0.35 + 0.25 * sin(i * 2.7 + n * 1.9)), 0, 0.8))))
	func pin() -> void:
		var to: Transform3D = who.trunk_node.global_transform
		for i in STRIPS:
			nails[i] = to * Vector3(ways[i].x * 0.28, 0.96, ways[i].y * 0.18 + 0.01)
	# At once, as the coat would hang.
	func hangs() -> void:
		pin()
		for i in STRIPS:
			for n in POINTS:
				var wide: Vector2 = ROUND[n + 1]
				at[i * POINTS + n] = who.global_transform * Vector3(ways[i].x * wide.x, maxf(1.98 - LONG * (n + 1), 0.04), ways[i].y * wide.y)
		was = at.duplicate()
		shown = at.duplicate()
		nails_shown = nails.duplicate()
	func step(delta: float) -> void:
		shown = at.duplicate()
		nails_shown = nails.duplicate()
		pin()
		if nails[0].distance_squared_to(nails_shown[0]) > 1.0 or who.position.distance_squared_to(who.arena.player.position) > FAR * FAR:
			hangs()
			return
		var up: Vector3 = who.trunk_node.global_basis.y
		var free: bool = who.mode in ["falls", "sinks", "flies", "lifted"]
		var ground: float = who.ground
		var middle: Vector3 = who.trunk_node.global_position
		var feet: Vector3 = who.global_position
		var side: Vector3 = who.global_basis.x
		var ahead: Vector3 = who.global_basis.z
		var fall := Vector3.DOWN * 13.0 * delta * delta
		var keeps := 0.955 if not free else 0.93
		var rests := not free and feet.y > ground - 0.3
		var stone: Dictionary = who.rim if who.mode == "leans" else {}
		var here_ := at # Godot is faster with names in the function
		var was_ := was
		for i in STRIPS:
			var above := nails[i]
			var goes := (Vector3.DOWN if not free else -up) # the way the cloth came so far: thick cloth doesn't fold sharply
			var long := longs[i]
			for n in POINTS:
				var k := i * POINTS + n
				var before := here_[k]
				var here := before + (before - was_[k]) * keeps + fall
				here = here.lerp(above + goes * long, STIFF)
				var off := here - above # no piece of cloth gets longer
				here = above + off * (long / maxf(off.length(), 0.001))
				var center: Vector3 # never into the body, and never into the floor
				var along := (here - middle).dot(up)
				if along > 0 or free: # beside chest and hips, however far the Collector bends
					center = middle + up * minf(along, 0.95)
				else:
					center = feet.lerp(middle, clampf((here.y - feet.y) * 0.98, 0.0, 1.0))
				var wide: Vector2 = ROUND[n + 1]
				off = here - center
				var x := off.dot(side) / wide.x
				var z := off.dot(ahead) / wide.y
				var out := x * x + z * z
				if out < 1:
					var push := 1.0 / sqrt(maxf(out, 0.01)) - 1
					here += side * x * wide.x * push + ahead * z * wide.y * push
				was_[k] = before
				if stone and here.y < stone.rim.y: # over the parapet, and not through the parapet
					here -= stone.out * maxf((here - stone.rim).dot(stone.out) + 0.36, 0)
				if rests and here.y < ground + 0.025:
					here.y = ground + 0.025 + 0.012 * (i % 3)
					was_[k] = here.lerp(before, 0.35) # drags
				here_[k] = here
				goes = (here - above).normalized()
				above = here
	# from: the way a shot or a blow goes. The cloth there jumps.
	func kicks(from: Vector3, hard: float) -> void:
		var middle: Vector3 = who.trunk_node.global_position
		for k in at.size():
			if (at[k] - middle).dot(from) < 0.1:
				was[k] -= from * 0.05 * hard * randf_range(0.2, 1.0)
	# Before each picture: every piece of cloth from one point to the next.
	func draws(u: float) -> void:
		one.global_transform = Transform3D(Basis(), who.global_position)
		var home := who.global_position
		for i in STRIPS:
			var above := nails_shown[i].lerp(nails[i], u) - home
			for n in POINTS:
				var k := i * POINTS + n
				var here := shown[k].lerp(at[k], u) - home
				var y := above - here
				var far := y.length()
				y /= maxf(far, 0.001)
				var out := who.global_basis * Vector3(ways[i].x, 0, ways[i].y) # every piece looks the way the strip looks, or the hem is a heap of boards
				var z := (out - y * out.dot(y)).normalized()
				var wide := lerpf(0.13, 0.21, float(n) / (POINTS - 1))
				copies.set_instance_transform(k, Transform3D(Basis(y.cross(z) * wide, y * (far + 0.03), z * (0.034 + 0.004 * ((i + n) % 3))), (above + here) / 2))
				above = here

func _process(_delta: float) -> void:
	if position.distance_squared_to(arena.player.position) < 60 * 60:
		coat.draws(Engine.get_physics_interpolation_fraction())
