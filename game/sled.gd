extends RefCounted
# A dead enemy as a sled: a player who runs, jumps and comes down on a body rides on. The body slides by the slope of the floor, the friction of the stone and the blood that
# lies there, and the arms and the legs trail behind. The player stands on the chest, shoots, leans to steer, brakes with a boot, bowls enemies over, and jumps off or meets the wall.
# The player's own body stays on the floor, and only the boots are drawn on the chest. So everything that asks where the player is goes on as ever.

const Arena := preload("res://game/arena.gd")
const Pools := preload("res://game/pools.gd")
const Ragdoll := preload("res://game/ragdoll.gd")
const FLAT := Vector3(1, 0, 1)
const CATCHES := [0.35, 1.05] # metres from a place so far ahead of the boots to the chest: there the boots land on the body,
const STRAYS := 1.5 # and how far beside the body a jump may come down and still be bent to the body
const NEEDS := 3.4 # metres a second that a jump has to bring
const KICK := 1.08 # what the jump adds to the run
const RUBS := {stone = 3.4, blood = 0.25, boot = 9.0} # metres a second lost in each second: on dry stone, in a pool, and with a boot on the floor
const SLICK := 2.2 # metres a second gained in a pool, in each second,
const FAST := [11.0, 17.0] # and how fast the sled gets in blood, and how fast down a slope
const LEANS := 13.0 # how hard the player's weight pushes the sled aside, in m/s²
const SLOW := 1.5 # metres a second. Any slower and the player steps off
const CRASH := 4.6 # metres a second into a wall that end the ride. Anything less, and the body scrapes along
const CRATE := 6.0 # and into a crate, which breaks
const OVER := 6.8 # and into a parapet, a window or a railing at the edge of the tower: then the sled goes over the top. Any slower is a wall like all walls
const LOST := 1.5 # metres: a body that far behind a friend who rides is put under the friend's boots at once
const THICK := 0.16 # metres from the floor to the middle of a chest that lies there
const WARNS := 1.1 # seconds before a wall or an edge when the tag says so
const SEES := 1.7 # metres ahead where the floor is asked for blood. Any nearer, and the sled would feel the sled's own trail
const LEGS := [2, 4, 7, 9] # thighs and shins, as in enemy.gd
const TEACHES := 3 # times the tag tells the player about a body to jump onto

var me: CharacterBody3D
var arena: Node3D
var body: Node3D # the dead enemy under the boots, or null
var go := Vector3.ZERO # how fast the sled is, across the floor
var left := Vector3.ZERO # and how fast the player was after the last step. Anything else is a push
var landed := false # in the last step. The knees take a share of the player's speed then, and the sled keeps that share
var way := Vector3.FORWARD
var t := 0.0
var ran := 0.0 # how fast the player ran when the boots left the floor
var last: Node3D # the body the player has just jumped off
var wet := 0.0 # how much blood lies ahead, 0-1
var tips := 0.0 # how far the sled lies in a bend, -1 to 1
var ahead := INF # seconds until a wall or an edge
var at_edge := false # and whether that is an edge
var over: bool: # the ride
	get: return body == null
var up := Vector3.UP # of the floor under the sled
var belly := 1.0 # 1 when the body lies face up
var met: Array[int] = []

func _init(player: CharacterBody3D) -> void:
	me = player

# Whether anybody could ride on that. Loose halves have no legs to trail, and a stone gargoyle doesn't slide.
func can(e: Variant) -> bool:
	return is_instance_valid(e) and e != last and not e.giant and not e.boss and e.kind not in ["crow", "leech", "gargoyle", "floater"] and not e.parts.is_empty() and e.held <= 0 and not e.goals and not e.stake \
		and not e.clutch and not e.goes_down and e.rising <= 0 and is_instance_valid(e.parts[0]) and e.pieces[0].has("part") and not e.parts[0].freeze

# The body nearest to where the player comes down. Enemies who lie on the floor alive count, too.
func finds(at: Vector3, far: float) -> Node3D:
	var best: Node3D
	for group: String in ["bodies", "enemies"]:
		for e: Node3D in arena.get_tree().get_nodes_in_group(group):
			if not can(e) or e.slams and e.health > 0:
				continue
			var off: Vector3 = e.parts[0].position - at
			if absf(off.y) < 0.45 and (off * FLAT).length() < far and e.parts[0].linear_velocity.length() < 5:
				far = (off * FLAT).length()
				best = e
	return best

# --- Up onto the body ---

# In the air: the jump is bent a little to a body that lies nearly where the player comes down. Returns how fast the player goes.
func aims(speed: Vector3) -> Vector3:
	arena = me.arena
	if me.is_on_floor():
		ran = (speed * FLAT).length() if me.sprinting and me.holds.can_you(me.holds.JUMP) else 0.0
		last = null
		return speed
	var flat := speed * FLAT
	if ran < NEEDS or speed.y > 2.0 or flat.length() < NEEDS or not me.holds.free_for("sled"):
		return speed
	var fall := maxf((speed.y + sqrt(maxf(speed.y * speed.y + 2 * me.GRAVITY * maxf(me.position.y - arena.level.position.y, 0), 0))) / me.GRAVITY, 0.05)
	var e := finds(Vector3(me.position.x, me.position.y - me.GRAVITY * fall * fall / 2 + speed.y * fall, me.position.z) + flat * fall, STRAYS)
	if not e:
		return speed
	var off: Vector3 = (e.parts[0].position - me.position) * FLAT - flat * fall
	return speed + (off.slide(flat.normalized()) / fall * 0.22).limit_length(1.2)

# Right after the player has moved.
func after(delta: float) -> void:
	if body:
		carries(delta)
		return
	if ran < NEEDS or me.in_air < 0.12 or me.velocity.y > 0.5 or not me.holds.free_for("sled") or (me.velocity * FLAT).length() < 2:
		return
	var e := finds(me.position + (me.velocity * FLAT).normalized() * CATCHES[0], CATCHES[1])
	if e:
		mounts(e)

func mounts(e: Node3D) -> void:
	var fast := me.velocity * FLAT
	if fast.length() < 0.1:
		fast = -me.basis.z * 0.1
	if e.health > 0: # two boots and all the weight of the player
		e.hurt(200 + int(fast.length() * 25))
		if e.health > 0 or not can(e):
			return
	if not me.holds.take("sled", self):
		return
	arena = me.arena
	body = e
	t = 0.0
	go = fast.normalized() * maxf(fast.length(), ran * 0.95) * KICK
	left = me.velocity
	landed = true
	way = go.normalized()
	ahead = INF
	at_edge = false
	met.clear()
	rests(e)
	e.hurled = 0
	e.impact = 0
	var torso: RigidBody3D = e.parts[0]
	torso.collision_mask = 0
	torso.gravity_scale = 0
	belly = 1.0 if torso.basis.z.y < 0 else -1.0
	for b: RigidBody3D in e.parts:
		b.sleeping = false
		b.linear_velocity = go * 0.8
	me.floor_snap_length = 0.4
	me.edge.yours()
	me.edge.flung_for = 0.0
	me.rattle(0.5)
	me.body.speed.y -= 1.6
	arena.spray(torso.position, Vector3.UP + way * 0.4, 1.6)
	arena.play_for_all("sled_ribs", torso.position)
	arena.hud.learn.call("sled")
	if arena.coop:
		arena.coop.net.tell("sled", [e.tag])

# No cramp any more (muscles.gd), and no throw: arms and legs trail behind.
static func rests(e: Node3D) -> void:
	Ragdoll.stirs(e)
	e.wracked = true
	if e.sinews:
		e.sinews.ends()
	e.toss_time = 0

func still() -> bool:
	return body != null and can(body) and body.health <= 0 and me.edge.how == "" and arena.level != null

# The sled goes on without the player.
func let_go() -> void:
	if not body:
		return
	me.holds.end("sled")
	me.floor_snap_length = 0.1
	last = body
	if arena.coop:
		arena.coop.net.tell("sled", [0])
	if is_instance_valid(body) and body.parts and is_instance_valid(body.parts[0]):
		var torso: RigidBody3D = body.parts[0]
		torso.gravity_scale = 1
		torso.collision_mask = Arena.SOLID | Arena.ROOF | Arena.BODY
		torso.angular_velocity *= 0.3
	body = null
	me.edge.yours()

# --- The ride ---

# How fast the player goes in this step, instead of walking. was: and how fast before anybody walked.
func moves(was: Vector3, delta: float) -> Vector3:
	if not still():
		let_go()
		return was
	t += delta
	var push := (was - left) * FLAT
	if push.length() > 0.4 and not landed: # a gun held in one hand, a blast, a blow
		go += push
	var grounded := me.is_on_floor()
	if Input.is_action_just_pressed("jump") and t > 0.12 and (grounded or me.in_air < 0.15):
		return jumps()
	up = me.get_floor_normal() if grounded else up.lerp(Vector3.UP, 0.05).normalized()
	var fast := go.length()
	way = go / fast if fast > 0.3 else way
	if grounded:
		slides(delta, fast)
	go = go.limit_length(FAST[1])
	fast = go.length()
	if fast < SLOW and t > 0.4:
		steps_off()
		return me.velocity
	if Engine.get_physics_frames() % 5 == 0:
		looks_ahead()
	bowls()
	if goes_over(delta):
		return me.velocity
	return go + Vector3.UP * (-(up.x * go.x + up.z * go.z) / up.y - 0.6 if grounded else was.y - me.GRAVITY * delta)

# Slope, friction, blood, the boot on the floor, and the weight of the player to one side.
func slides(delta: float, fast: float) -> void:
	var wants: Vector3 = me.edge.wish()
	var wash: float = maxf(maxf(arena.city.now.rain, arena.city.now.snow) * (1 - arena.dry) * 0.6, float(me.smith.on_ice(me.position)))
	wet = lerpf(wet, maxf(blood_at(me.position + way * SEES), wash), 1 - exp(-delta * 9))
	go += Vector3(up.x, 0, up.z) * up.y * me.GRAVITY * delta
	if arena.lean.far > 2:
		go += arena.lean.pull * delta
	var rub := lerpf(RUBS.stone, RUBS.blood, wet)
	var brakes := maxf(-wants.dot(way), 0)
	go = go.move_toward(Vector3.ZERO, (rub + RUBS.boot * brakes) * delta)
	if wet > 0.3 and brakes < 0.2 and fast < FAST[0] and fast > 0.3:
		go += way * SLICK * wet * delta
	var side := way.cross(Vector3.UP)
	var aside := wants.dot(side)
	tips = lerpf(tips, aside * clampf(fast / 6, 0, 1), 1 - exp(-delta * 8))
	if fast > 0.5:
		go = go.rotated(Vector3.UP, -aside * LEANS / maxf(fast, 4.0) * delta)
	if brakes > 0.5 and Engine.get_physics_frames() % 4 == 0:
		me.scuff(way, 5)

# On a sled every shot pushes: backwards with the gun is faster forwards. kick: how hard the gun jumps (shots.gd).
func recoils(kick: float) -> void:
	if body:
		go -= me.aim_way() * FLAT * kick * 0.75

func blood_at(at: Vector3) -> float:
	var here: Array = arena.pools.wet.get(Pools.cell_of(at), [0.0, -INF])
	return here[0] if arena.pools.clock - here[1] < Pools.STAYS_WET and absf(at.y - arena.level.position.y) < 0.5 else 0.0

# The body follows the boots, head first and chest under the player, and the joints pull the rest along.
func carries(delta: float) -> void:
	if not still():
		return
	var real := me.get_real_velocity() * FLAT
	left = me.velocity
	landed = me.is_on_floor() and me.in_air > 0.1
	if me.is_on_wall():
		meets_wall(me.get_wall_normal())
		if not body:
			return
	# One step ahead, because the physics engine shows where the body was before this step.
	var under: Vector3 = me.position + real * delta + way * 0.1 + up * THICK * body.size
	under.y += me.velocity.y * delta if not me.is_on_floor() else -(up.x * real.x + up.z * real.z) / up.y * delta
	drives(body, under, Basis(Vector3.UP, tips * 0.35 * belly), way, up, belly, delta, smoothstep(0, 0.35, t))
	arena.sounds.sled(me, go.length(), wet, me.is_on_floor(), delta)
	var fast := go.length()
	me.rattle(clampf(fast * 0.02, 0, 0.26) * (1 - wet * 0.7) * float(me.is_on_floor()))

# The chest goes there and lies flat on the slope, head first. lies: 1 face up, -1 face down. share: how firmly.
static func drives(e: Node3D, under: Vector3, bend: Basis, along: Vector3, slope: Vector3, lies: float, delta: float, share: float) -> void:
	var torso: RigidBody3D = e.parts[0]
	var spine := (along - slope * along.dot(slope)).normalized()
	var face := slope * lies
	var want := Basis(spine.cross(-face), spine, -face) * bend
	var turn := want.get_rotation_quaternion() * torso.basis.get_rotation_quaternion().inverse()
	if turn.w < 0:
		turn = -turn
	torso.angular_velocity = turn.get_axis() * turn.get_angle() / delta * 0.4 * share if turn.get_angle() > 0.001 else Vector3.ZERO
	torso.linear_velocity = ((under - torso.position) / delta).limit_length(26) * lerpf(0.3, 1.0, share)
	torso.sleeping = false
	for i: int in LEGS: # the floor holds the legs back. In one ride of four a leg pointed ahead for half a second
		var leg: Variant = e.pieces[i].get("part") if i < e.pieces.size() else null
		if is_instance_valid(leg) and (leg.position - torso.position).dot(along) > -0.2:
			leg.apply_central_force(-along * leg.mass * 45)
	e.touched = maxf(e.touched, 1.0) # friends see the body go (pack_bodies in coop.gd)
	e.left = maxf(e.left, 4.0)
	e.speed_before = torso.linear_velocity

# A friend rides, and here the body stays under the friend's boots. The body alone would come after the friend, slower with every message that is late.
func follows(friend: Node3D, tag: int, delta: float) -> void:
	arena = me.arena
	var e: Variant = arena.coop.anyone(tag)
	var went: Vector3 = (friend.global_position - friend.rode_at) * FLAT
	friend.rode_at = friend.global_position
	if not e or not can(e) or e.health > 0 or e == body:
		return
	var spine: Vector3 = e.parts[0].basis.y * FLAT
	var along := went.normalized() if went.length() > 0.01 else spine.normalized() if spine.length() > 0.1 else Vector3.FORWARD
	var under: Vector3 = friend.global_position + went + along * 0.1 + Vector3.UP * THICK * e.size
	rests(e)
	if e.parts[0].position.distance_to(under) > LOST: # here something lies in the way, or the computer stood still: the friend slid on without the body, up to 6 m ahead
		var off: Vector3 = under - e.parts[0].position
		for b: RigidBody3D in e.parts:
			b.position += off
			b.reset_physics_interpolation()
	drives(e, under, Basis(), along, Vector3.UP, 1.0 if e.parts[0].basis.z.y < 0 else -1.0, delta, 1.0)

	arena.sounds.sled(friend, went.length() / maxf(delta, 0.001), blood_at(friend.global_position + along * SEES) if arena.level else 0.0, friend.aloft == 0 and friend.visible, delta)

# --- What is in the way ---

# How long until a wall or an edge, along the way the sled goes.
func looks_ahead() -> void:
	var fast := go.length()
	ahead = INF
	at_edge = false
	if fast < 3:
		return
	var from := me.position + Vector3.UP * 0.5
	var far := fast * WARNS + 0.5
	var hit: Dictionary = arena.ray(from, from + way * far + Vector3.UP * minf(-(up.x * way.x + up.z * way.z) / up.y * far, 0), Arena.WORLD | Arena.FENCE)
	if hit and absf(hit.normal.y) < 0.5 and -hit.normal.dot(way) * fast > CRASH:
		ahead = from.distance_to(hit.position) / fast
		at_edge = -hit.normal.dot(way) * fast > OVER and not me.edge.find(hit.position - way * 0.45 + Vector3.DOWN * 0.48, way, 0.6).is_empty()

func meets_wall(n: Vector3) -> void:
	var out := (n * FLAT).normalized()
	var into := -go.dot(out)
	if into <= 0.2 or out == Vector3.ZERO:
		return
	var cell: Vector2i = arena.cell_of(me.position - out * 0.9)
	if into > CRATE and arena.map.get(cell) == "c": # boards give way to so much weight
		arena.smash(cell, way)
		go *= 0.8
		me.rattle(1.0)
		me.body.speed += Vector3(0, -1.0, -1.8)
		me.neck.speed.x -= 2.0
		return
	if into > CRASH:
		crash(out, into)
		return
	go = go.slide(out) * 0.985
	if Engine.get_physics_frames() % 5 == 0:
		arena.spray(me.position - out * 0.35 + Vector3.UP * 0.25, (out + way).normalized(), 0.5)

# The body goes into the wall, and the player goes on into the wall over the body.
func crash(out: Vector3, into: float) -> void:
	var e := body
	var at := me.position - out * 0.45 + Vector3.UP * 0.35
	let_go()
	for b: RigidBody3D in e.parts:
		b.linear_velocity = out * randf_range(0.5, 2.5) + e.random_direction() * 1.5 + Vector3.UP
	arena.stains.crater(at, out, way, true)
	arena.holes.shot(at - out * 0.05, 0.4, way)
	arena.play_for_all("sled_wall", at, 1.0, clampf(into - 8, -4, 3))
	me.velocity = out * 2.4 + Vector3.UP * 1.5
	me.edge.yours()
	me.bump(out)
	me.rattle(clampf(into * 0.16, 0.8, 1.7))
	if into > 7.5:
		me.fall.lands(0.7, out * 2.0)
	go = Vector3.ZERO

# Everybody who stands in the way goes down like a pin.
func bowls() -> void:
	var fast := go.length()
	if fast < 3:
		return
	for e: Node3D in arena.near(me.position + way * 0.6, 1.25):
		if e == body or e.get_instance_id() in met or e.rising > 0.5 or e.thrown or e.clutch or e.kind == "crow" or (e.position - me.position).dot(way) < -0.2:
			continue
		met.append(e.get_instance_id())
		if e.boss or e.giant or e.slams or e.kind == "gargoyle" or e.frozen > 0: # as good as a wall
			crash(((me.position - e.position) * FLAT).normalized(), maxf(fast, CRASH))
			if e.health > 0 and not e.giant:
				e.stagger(way, 12)
				e.hurt(int(fast * 14))
			return
		var side := way.cross(Vector3.UP) * signf((e.position - me.position).dot(way.cross(Vector3.UP)) + 0.001)
		arena.play_for_all("sled_shins", e.position)
		arena.spray(e.position + Vector3.UP * 0.6, (way + Vector3.UP).normalized(), 1.2)
		arena.later.push_front([e.get_instance_id(), "launch", [way + side * 0.45, clampf(fast * 1.1, 6, 13)]])
		e.hurt(int(30 + fast * 9))
		go *= 0.94
		me.rattle(0.7)
		me.body.speed += Vector3(randf_range(-0.6, 0.6), 0.5, 0.8)
		me.neck.speed.z += randf_range(-1.2, 1.2)

# At the edge of the tower a fast sled goes over parapet, railing or window, and the player catches the edge with a hand.
func goes_over(delta: float) -> bool:
	if go.length() < OVER:
		return false
	var e: Dictionary = me.edge.find(me.position, way, 0.6 + go.length() * delta)
	if not e or go.dot(e.off) < OVER:
		return false
	var b := body
	let_go()
	b.launch(way, maxf(go.length(), 8.0))
	Ragdoll.slips_through(b, 0.25)
	for p: RigidBody3D in b.parts: # the stone throws the body up and over
		p.position.y += minf(e.high, 1.2) * 0.8
	b.touched = 3.0
	me.velocity = go
	me.edge.goes(e, "slide")
	return true

# --- Off again ---

func jumps() -> Vector3:
	var speed := go
	var b := body
	let_go()
	ran = maxf(speed.length(), NEEDS)
	for p: RigidBody3D in b.parts:
		p.linear_velocity = speed + way * 1.5
	me.edge.jumped = true
	me.body.speed.y -= 0.9
	me.arms.speed.y -= 1.1
	me.wrist.speed.x -= 1.6
	arena.play("sled_leap")
	return speed + Vector3.UP * me.JUMP

func steps_off() -> void:
	var speed := go
	let_go()
	me.velocity = speed + Vector3.UP * 0.5
	me.edge.yours()
	arena.play("sled_brake")

# --- What the player sees ---

func says() -> String:
	if ahead < WARNS and t > 0.1:
		return "[SPACE] Jump off, " + ("or go over the edge" if at_edge else "the wall is coming")
	return "[SPACE] Jump off   [A] [D] Lean   [S] Brake" if arena.hud.learnt("sled") <= TEACHES else ""

# Before the jump: a body lies there, and the player runs at the body.
func offers() -> String:
	arena = me.arena
	if body or not me.sprinting or not me.is_on_floor() or arena.hud.learnt("sled") >= TEACHES or not me.holds.free_for("sled"):
		return ""
	var e := finds(me.position + (me.velocity * FLAT).normalized() * 5.0, 1.8)
	return "[SPACE] Jump onto the body, and ride" if e else ""

# Low, the weight over the knees, tilted into the bend.
func pose() -> void:
	if not body:
		return
	var much: float = arena.hud.movement.value
	var low := smoothstep(0, 0.25, t)
	me.head.position.y -= 0.24 * low
	me.head.rotation.z -= tips * 0.1 * (me.basis.z.dot(-way)) * much
	me.gun.position += Vector3(0.02, -0.015, 0.02) * low

# The left boot is on the chest, and the right boot behind, where the belly is.
func boots(feet: Array[Dictionary]) -> void:
	var side := way.cross(Vector3.UP)
	var high: float = (THICK * 2 - 0.01) * body.size
	for i in 2:
		var f := feet[i]
		var to: Vector3 = me.position + way * (0.27 if i == 1 else -0.2) + side * (0.05 - 0.1 * i) + Vector3.UP * (high - (up.x * way.x + up.z * way.z) / up.y * (0.27 if i == 1 else -0.2))
		f.was = f.at
		f.at = to if t > 0.15 else f.at.lerp(to, 0.5)
		f.from = f.at - me.position
		f.down = false
		f.t = 1.0
		f.tip = 0.0
		f.yaw = atan2(-way.x, -way.z) - 0.75 # across the body, as on a board

# For the console: the player stands at the end of the longest straight way of the floor, a dead enemy lies ahead, behind the enemy blood, and then one more body.
func brings() -> String:
	arena = me.arena
	if me.holds.now() or arena.wave < 1 or arena.next:
		return "Not now"
	var best := []
	for c: Vector2i in arena.map:
		for to: Vector2i in Arena.Floors.WAYS:
			var side := Vector2i(to.y, to.x)
			var k := 0
			while k < 16 and [-1, 0, 1].all(func(n: int) -> bool: return arena.map.get(c + to * k + side * n, " ") == "."):
				k += 1
			if not best or k > best[2]:
				best = [c, to, k]
	if not best or best[2] < 6:
		return "No room here"
	var ahead_ := Vector3(best[1].x, 0, best[1].y)
	me.position = arena.cell_center(best[0].x, best[0].y) + Vector3.UP * (arena.level.position.y + 0.05)
	me.velocity = Vector3.ZERO
	me.rotation.y = atan2(-ahead_.x, -ahead_.z)
	me.camera.rotation.x = -0.15
	for far: float in [7.0, 19.0]:
		if far + 4 > best[2] * Arena.CELL:
			break
		var at := me.position + ahead_ * far
		var e: Node3D = arena.brings_brute(at, me.rotation.y, "walker")
		if not e:
			break
		e.limp()
		e.hurt(e.health)
		for k in 7:
			arena.splat(at + ahead_ * (1.2 + k * 1.1) + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)), Vector3.UP, randf_range(1.6, 2.6))
	return "Run with SHIFT, and jump onto the body with SPACE"
