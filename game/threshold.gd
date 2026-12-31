extends RefCounted
# Through a shut door (me.threshold). Walking, the player's left glove lands flat on the door, the door swings because the glove pushes, and the glove stays on the
# wood while the player goes past. Running, or with no hand free, the player turns the left shoulder into the door. shell.gd swings the leaves, and asks `meets`
# in every step whether the player is there by now.

const RISES := 0.17 # seconds before the door in which the player's arm comes up, or the shoulder turns
const TOUCHES := {hand = 0.7, shoulder = 0.6, back = 0.52} # metres from the middle of the player to the middle of the door then
const BODY := 0.475 # where the player would stand against the door
const HIGH := 1.43 # where the glove lands, above the player's boots
const WOOD := 0.1 # from the middle of the leaf to the middle of the glove: the wood, the iron on the wood and half the glove
const TIP := 0.85 # as far from the hinge as the glove goes
const SHOULDER := Vector3(-0.17, -0.25, 0.1) # as the player's eyes see the left shoulder
const FAR := 0.66 # metres from that shoulder to a glove on the wood, at most
const FRONT := Vector3(-0.24, -0.21, -0.22) # and where that shoulder is when the player turns the shoulder into the door
const JUTS := Vector3(-0.7, 0.6, -3.0) # which way the elbow goes then
const FIST := Vector3(0.08, -0.19, -0.3) # and where a free left hand is: a fist before the chest, so the player sees the forearm go into the door
const FOREARM := Vector3(0.78, -0.24, 0.56) # which way that fist points
const STUMBLES := [0.17, 0.44] # seconds after the shoulder hit the door in which the player catches the fall with a foot
const BUSY := ["bow", "minigun", "scythe"] # guns the left hand can't leave

var me: CharacterBody3D
var arena: Node3D
var d := {} # the door before the player, or the door the player has just opened (shell.gd)
var into := Vector3.ZERO # the way through
var how := "" # what goes against the door: hand, shoulder, back, or nothing
var met := false # and whether the door has been hit
var since := 9.0 # seconds since then
var came := 0.0 # and since the arm came up
var asked := 0.0 # and since the door was last ahead of the player
var side := 0 # the leaf the glove is on
var out := 0.8 # and how far from the hinge
var hard := 0.0 # 1 for a running player, less with no hand free
var much := 0.0 # how far the left shoulder is turned into the door, 0-1
var much_was := 0.0
var wants := Vector3.ZERO # where the player's keys go
var last := Transform3D() # where the glove was

func _init(player: CharacterBody3D) -> void:
	me = player

# Whether the player goes on foot. Whatever throws or carries the player opens a door without hands.
func walks() -> bool:
	return me.suit == null and not me.fall.helpless() and me.flight.how == "" and not me.edge.how and me.dragged == Vector3.ZERO and not me.last.lies() and not me.smith.haul

func hand_free() -> bool:
	return me.hands.size() == 1 and me.weapon().id not in BUSY and me.gun.visible and me.reloading <= 0 and me.aim < 0.3 and me.held_for <= 0 and me.blow > me.blows.BLOW_TIME \
		and not me.hands_full() and not me.holds.one_hand() and not me.smith.busy() and not me.fall.hand and (not me.limbs.place.is_valid() or mine())

func mine() -> bool:
	return me.limbs.place == glove or me.limbs.place == fist

func part() -> String:
	if -me.basis.z.dot(into) < 0.35:
		return "back"
	return "shoulder" if me.sprinting or me.dodging > 0 or not hand_free() else "hand"

# In every step, for each shut door. True once the player is at the door: the door opens, or the tower holds the door shut and the player is thrown back.
func meets(shell: Node3D, at: Vector2i, door: Dictionary, delta: float) -> bool:
	arena = me.arena
	var off: Vector3 = me.global_position - door.node.global_position
	var far: float = absf(off.dot(door.along))
	if far > 4 or absf(off.y) > 2.5:
		return false
	var way: Vector3 = door.along * -signf(off.dot(door.along) + 0.0001)
	var aside := (off + way * far) * Vector3(1, 0, 1)
	if not walks():
		var speed := Vector2(me.velocity.x, me.velocity.z).length()
		if far > 1.15 or aside.length() > 1.5 or speed < 0.7:
			return false
		opens(shell, at, door, way, speed)
		return true
	var real := me.velocity.dot(way)
	var fast := maxf(real, wants.dot(way))
	if fast < 0.7 or met and since < 0.3 and is_same(d, door):
		return false
	var secs := (far - TOUCHES.hand) / fast
	aside += (me.velocity - way * real) * Vector3(1, 0, 1) * maxf(secs, 0)
	if secs > RISES or aside.length() > 1.1: # or the player only walks past
		return false
	into = way
	asked = 0.0
	var with := part()
	if with != how or met or not is_same(d, door):
		ends()
		d = door
		how = with
		met = false
		came = 0.0
		side = int((door.node.global_transform.affine_inverse() * (me.camera.global_transform * SHOULDER + aside - (off + way * far) * Vector3(1, 0, 1))).x > 0)
	hard = 1.0 if me.sprinting or me.dodging > 0 else 0.5
	var there: bool = far - fast * delta * 0.5 < (TOUCHES[how] if not me.holds.has("throat") else 1.0) # or the enemy in the player's fist is there first
	if hard == 1 and how == "shoulder" and not me.limbs.place.is_valid() and hand_free():
		me.limbs.hold_on(fist, "fist")
	if how == "hand":
		var leaf: Node3D = d.leaves[side]
		out = clampf((me.camera.global_transform * SHOULDER - leaf.global_position).dot(leaf.global_basis.x), 0.3, TIP)
		if not me.limbs.place.is_valid():
			me.limbs.hold_on(glove, "open")
		there = me.limbs.out >= 1 and me.limbs.too_far(glove()) < -0.03
	if not there and far > BODY - 0.01 + real * delta * 1.2 and came < 0.3: # the door never stops the player
		return false
	met = true
	since = 0.0
	hits(shell, at, maxf(real, 2.0))
	return true

func opens(shell: Node3D, at: Vector2i, door: Dictionary, way: Vector3, fast: float) -> void:
	arena.hud.did("door")
	if door.held > 0:
		shell.shoulder(at, door, -way.dot(door.along))
	else:
		shell.open_door(at, way, fast, true, out if how == "hand" and is_same(d, door) else 0.0)

func hits(shell: Node3D, at: Vector2i, fast: float) -> void:
	var back := me.basis.inverse() * -into
	opens(shell, at, d, into, fast)
	match how:
		"hand":
			arena.play("glove", null, 0.95, 3)
			me.body.speed += back * 0.4
			me.neck.speed += Vector3(-0.15, -0.2, 0.25)
			me.torso.speed.y -= 0.8
			me.arms.speed += Vector3(0.15, -0.25, 0.3)
			me.wrist.speed += Vector3(0.7, -0.4, -0.6)
		"back":
			arena.play("barge", null, 1.1, -7)
			me.body.speed += back * 0.9
			me.neck.speed += Vector3(-back.z, 0, back.x) * 0.5
		"shoulder":
			arena.play("barge", null, lerpf(1.12, 0.9, hard), lerpf(-10, 2, hard))
			me.body.speed += (back * 2.6 + Vector3(0.5, -0.8, 0)) * hard
			me.neck.speed += Vector3(-1.4, 0.7, -2.6) * hard
			me.arms.speed += Vector3(0.5, -0.6, 1.5) * hard * (1 - me.heft * 0.7) # or the barrels of a minigun end up before the player's eyes
			me.wrist.speed += Vector3(2.4, -1.8, -2.6) * hard * (1 - me.heft * 0.7)
			if hard < 1:
				return
			me.rattle(0.55)
			me.velocity -= into * maxf(me.velocity.dot(into), 0) * 0.14
			splinters()

# Dust out of the frame, and splinters where the shoulder hit.
func splinters() -> void:
	var middle: Vector3 = d.node.global_position
	var across := into.cross(Vector3.UP)
	for k in 4:
		var b = arena.burst(middle + [across * 0.9 + Vector3.UP * 2.6, across * -0.9 + Vector3.UP * 2.6, across * 0.9 + Vector3.UP, across * -0.2 + Vector3.UP * 1.3 + into * 0.4][k], Color("8a8272") if k < 3 else Color("6a4a2c"), 9 if k < 3 else 14, 0.05 if k < 3 else 0.035)
		b.direction = into * 0.5 + Vector3.DOWN * 0.6 if k < 3 else into - Vector3.UP * 0.1
		b.spread = 50
		b.slowest = 0.6 if k < 3 else 7.0 # faster than the player, or the player would run into the splinters
		b.fastest = 2.2 if k < 3 else 12.0
		b.life = 0.9

func ends() -> void:
	how = ""
	lets_go()

func lets_go() -> void:
	if mine():
		me.limbs.lets_go()

func step(delta: float, to: Vector3) -> void:
	wants = to
	much_was = much
	since += delta
	came += delta
	asked += delta
	if how:
		if not is_instance_valid(d.node) or d.broken or not met and asked > 0.05 \
			or met and (since > 0.45 or how == "hand" and (since > 0.05 and me.limbs.too_far(glove()) > 0.05 or not hand_free())):
			ends()
		elif how == "hand" and met and d.push > 0: # as fast as the player pushes
			d.speed = signf(d.goal) * maxf(absf(d.speed), me.velocity.dot(into) / out * 0.9)
	if met and since > 0.15 and how == "shoulder":
		lets_go()
	var leads := how == "shoulder" and (not met or since < 0.09)
	much = move_toward(much, (1 - me.aim * 0.5) * float(leads), delta / (RISES if leads else 0.3))
	if leads and not met: # the player's weight goes into the shoulder
		me.body.speed += Vector3(-7, -17, -18) * hard * delta
		me.neck.speed += Vector3(-8, -5, 15) * hard * delta
	for when: float in STUMBLES if how == "shoulder" and hard >= 1 else []:
		if met and since >= when and since - delta < when:
			var foot := 1.0 if when == STUMBLES[0] else -0.6
			me.body.speed += Vector3(0.5 * foot, -1.3 * absf(foot), 0)
			me.neck.speed += Vector3(-0.8 * absf(foot), 0, -1.1 * foot)
			me.arms.speed += Vector3(0.3 * foot, -1.0, 0.2)
			me.wrist.speed += Vector3(-1.6, 0.6 * foot, -1.2 * foot)
			if foot > 0:
				me.velocity *= 0.92
				arena.play("stumble", null, 1.05, -3)

# The glove on the wood, in the world: flat, as far from the hinge as the glove landed, or as near to that place as the player's arm reaches.
func glove() -> Transform3D:
	if not d or not is_instance_valid(d.node):
		return last
	var leaf: Node3D = d.leaves[side]
	var along := leaf.global_basis.x.normalized()
	var off: Vector3 = leaf.global_basis.z.normalized() * -signf(d.node.global_basis.z.dot(into))
	var from: Vector3 = me.camera.global_transform * SHOULDER - leaf.global_position
	var high: float = me.global_position.y + HIGH + clampf(me.camera.rotation.x, -0.5, 0.4) * 0.35 - leaf.global_position.y
	var slack := sqrt(maxf(FAR * FAR - (from.dot(off) - WOOD) ** 2 - (from.y - high) ** 2, 0))
	var there := along * clampf(clampf(out, from.dot(along) - slack, from.dot(along) + slack), 0.1, TIP) + Vector3.UP * high + off * WOOD
	last = me.limbs.facing_point(leaf.global_position + there, -off, (Vector3.UP * 0.8 + ((there - from) * Vector3(1, 0, 1)).normalized() * 0.6).slide(off).normalized())
	return last

func fist() -> Transform3D:
	return me.camera.global_transform * Transform3D(Basis.looking_at(FOREARM, Vector3.UP), FIST)

# --- The shoulder, for limbs.gd and player.gd ---

func lead() -> float:
	return smoothstep(0, 1, lerpf(much_was, much, Engine.get_physics_interpolation_fraction()))

func leads(usual: Vector3) -> Vector3:
	return usual.lerp(FRONT, lead()) if much > 0 or much_was > 0 else usual

# The gun comes in to the chest.
func tucks(hip: Transform3D) -> Transform3D:
	var by: float = smoothstep(0, 1, much) * (1 - me.aim) * (1 - me.heft * 0.8)
	return Transform3D(hip.basis * Basis.from_euler(Vector3(0.5, -0.45, 0.1) * by), hip.origin + Vector3(0.04, -0.03, 0.12) * by) if by > 0 else hip
