extends RefCounted
# What the claw of the iron coffin (mech.gd) does to the enemy in the claw. The claw brings the enemy up right before the glass, face to face with the
# player, and there the enemy kicks, screams and beats on the pane. Then the hooks close, one notch after the other: the hooks bite into the chest
# from both sides, the arms go stiff, the eyes come out of the head, blood runs down the glass, and with the last notch the enemy bursts. Let
# go before the last notch and the enemy is thrown. A brute is too heavy to lift, so the claw takes the brute by an arm and tears the arm off, or by the head.

const Arena := preload("res://game/arena.gd")
const NOTCHES := [0.62, 0.98, 1.3] # seconds at which the hooks close a bit more
const BURSTS := 1.62
const TINY := 0.7 # and for a crow or a parasite, which has hardly any body
const OPEN := [0.95, 0.68, 0.42, 0.18] # how far the hooks are open before and after each notch
const BITES := [0.33, 0.28, 0.21] # metres from the middle of the chest to where the hooks bite
const FLAT := [Vector3.ONE, Vector3(0.95, 1.02, 1.03), Vector3(0.87, 1.05, 1.08), Vector3(0.78, 1.08, 1.12)] # what that does to the chest
const BULGE := [1.0, 1.12, 1.28, 1.5] # and to the eyes
const CHEST := Vector3(0.03, -0.17, -1.04) # where the chest hangs, as the player sees the chest
const FROM_BELOW := Vector3(0.42, 0.86, -0.24) # and which way the claw reaches up to the chest
const WEAK := 0.4 # share of a brute's health below which the brute's head gives

var m: Node3D # the coffin
var foe: Node3D
var t := 0.0
var notch := 0
var by := -1 # the piece of a brute that the claw has, or -1 for an enemy that hangs in the claw
var beats := [0.0, 0.0] # when each hand last hit the glass
var grip := Transform3D() # of the arm, as the player sees the arm

func _init(coffin: Node3D) -> void:
	m = coffin

func takes(e: Node3D) -> void:
	foe = e
	t = 0.0
	notch = 0
	by = -1
	if e.kind == "brute":
		var arms := [8, 10].filter(func(i: int) -> bool: return not e.armless(i - 5) and not e.pieces[i].has("gone"))
		by = 1 if e.health < e.max_health * WEAK or not arms else arms.pick_random()
		e.seized = by
		e.going = Vector3.ZERO
	elif e.parts:
		e.parts[0].collision_mask &= ~Arena.BODY
		e.parts[0].collision_layer &= ~Arena.BODY
	grip = arm()

func is_there() -> bool:
	return is_instance_valid(foe) and foe.health > 0 and (foe.seized == by if by >= 0 else foe.held > 0)

# How open the hooks should be.
func open() -> float:
	return OPEN[notch] if foe else 0.4

# Where the whole arm is meanwhile, as the player sees the arm.
func arm() -> Transform3D:
	var at := CHEST + Vector3(0, 0, 0.55 * m.close)
	var way := FROM_BELOW.normalized()
	if by == 1 and is_instance_valid(foe): # the claw goes to the head, not the head to the claw
		at = m.me.camera.global_transform.affine_inverse() * foe.pieces[1].mesh.global_position
		at += Vector3(0.09, 0.02, 0.1)
		at = Vector3(clampf(at.x, -0.5, 0.5), clampf(at.y, -0.5, 0.5), clampf(at.z, -1.9, -0.8))
		way = Vector3(0.55, 0.62, -0.56).normalized()
	var x := (Vector3.BACK - way * way.z).normalized()
	return Transform3D(Basis(x, (-way).cross(x), -way), at - way * 0.94)

func step(delta: float) -> void:
	t += delta
	grip = arm() if by < 0 or by > 1 else grip.interpolate_with(arm(), 1 - exp(-delta * 14))
	var u := clampf(t / BURSTS, 0, 1)
	m.ram_push.at += Vector3(randfn(0, 0.003), randfn(0, 0.003), 0) * u
	m.me.shake = maxf(m.me.shake, 0.22 * u)
	if by >= 0:
		wrestles()
	elif foe.parts and foe.pieces.size() > 10:
		hangs(delta)
	else:
		foe.held = 1.0
		foe.held_at = m.claw()
		if not foe.parts:
			foe.position = foe.position.lerp(m.claw() - Vector3.UP * 0.2, 0.5)
	if notch < 3 and t > NOTCHES[notch] and (foe.parts or by >= 0):
		closes()
	if notch > 0 and randf() < delta * 5 * notch: # the blood runs out between the hooks
		arena().stains.drip(m.claw(), 0.3)
		arena().burst(m.claw(), Arena.BLOOD, 5, 0.05)

func arena() -> Node3D:
	return m.arena

func is_done() -> bool:
	return t >= (BURSTS if foe.parts or by >= 0 else TINY)

# --- In the claw ---

func hangs(delta: float) -> void:
	var cam: Transform3D = m.me.camera.global_transform
	var torso: RigidBody3D = foe.parts[0]
	var alive := 1.0 if notch < 2 else 0.35 if notch == 2 else 0.12
	foe.held = 1.0
	foe.held_at = m.claw()
	torso.linear_velocity = m.me.velocity + ((m.claw() + cam.basis * Vector3(-0.02, 0.05, -0.12) - torso.position) * 22).limit_length(28) # behind the first of the hooks
	# Face to face, also when the player looks down at the enemy.
	var writhes := Vector3(sin(t * 10.3) * 0.1, sin(t * 7.1) * 0.2, sin(t * 8.7) * 0.13) * alive + Vector3(sin(t * 61), sin(t * 53), 0) * 0.02 * float(notch > 1)
	var want := cam.basis.orthonormalized() * Basis(Vector3.UP, PI) * Basis.from_euler(writhes)
	var off: Quaternion = (want * torso.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	foe.spin = (off.get_axis() * wrapf(off.get_angle(), -PI, PI) * 18).limit_length(20)
	torso.angular_velocity = foe.spin
	for k in 2:
		hand(k, cam, delta)
		var shin: Dictionary = foe.pieces[7 + k * 2]
		if shin.has("part") and notch < 3:
			shin.part.linear_velocity = shin.part.linear_velocity.lerp(m.me.velocity + cam.basis * Vector3(0, 0.4, 3.4 * sin(t * 13 + k * PI)) * alive, 0.2)
	var head: Dictionary = foe.pieces[1]
	if head.has("part"): # the enemy looks at the player, and in the end only up
		var back := Basis(Vector3.RIGHT, [0.0, 0.25, 0.1, 0.65][notch] + 0.2 * sin(t * 12) * alive) * Basis(Vector3.UP, 0.35 * sin(t * 9) * alive)
		var turned: Quaternion = (want * back * head.part.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
		head.part.angular_velocity = head.part.angular_velocity.lerp((turned.get_axis() * wrapf(turned.get_angle(), -PI, PI) * 14).limit_length(16), 0.5)

# First the enemy's hands beat on the pane, then the hands stand off stiffly, and then nothing moves the hands any more.
func hand(k: int, cam: Transform3D, _delta: float) -> void:
	var piece: Dictionary = foe.pieces[8 + k * 2]
	if not piece.has("part") or notch > 2:
		return
	var b: RigidBody3D = piece.part
	var side := 1.0 - k * 2 # the enemy's left hand is on the player's right
	var beat := sin(t * 8.5 + k * 2.4)
	var to := Vector3(side * (0.2 + 0.06 * sin(t * 3 + k)), 0.02 + 0.09 * sin(t * 4.3 + k * 2), lerpf(-0.82, -0.5, smoothstep(-0.2, 0.8, beat)))
	if notch == 2:
		to = Vector3(side * 0.78, 0.12 + 0.02 * sin(t * 57 + k), -0.98)
	b.linear_velocity = b.linear_velocity.lerp(m.me.velocity + ((cam * to - b.position) * 16).limit_length(13), 0.45)
	if notch < 2 and beat > 0.75 and t - beats[k] > 0.35 and t > 0.25:
		beats[k] = t
		var at := cam.affine_inverse() * b.position
		m.smear(Vector2(clampf(at.x / -at.z * 0.468, -0.4, 0.4), clampf(at.y / -at.z * 0.468, -0.2, 0.22)))
		arena().play("pane_hand", cam * Vector3(at.x, at.y, -0.5), randf_range(0.9, 1.1))
		m.cab.speed.z += 0.25

# --- One more notch ---

func closes() -> void:
	notch += 1
	var n := notch - 1
	var at: Vector3 = m.claw()
	var i := 0 if by < 0 else by
	var piece: Dictionary = foe.pieces[i]
	var across: Vector3 = m.look.fist.global_basis.y.normalized()
	if not piece.has("gone"):
		for side: float in [-1, 1]:
			foe.wound(i, piece.mesh.to_local(piece.mesh.global_position + across * side * BITES[n] * (1.0 if i == 0 else 0.75)), 4)
		if is_instance_valid(foe) and foe.health > 0 and by < 0:
			piece.mesh.scale = FLAT[notch]
	for eye: MeshInstance3D in foe.eyes:
		eye.scale = Vector3.ONE * BULGE[notch]
	arena().play("claw_bite", null, 1.09 - n * 0.09)
	arena().play_for_all("cage_gives", at, 1.12 - n * 0.18)
	if by < 0:
		arena().play(["vise_cry", "vise_choke", "vise_wet"][n], foe.mouth(), foe.throat)
	else:
		arena().play(["vise_fury", "vise_pain", "vise_panic"][n], foe.mouth(), foe.throat * 1.52)
	m.me.shake = maxf(m.me.shake, 0.5 + 0.12 * n)
	m.cab.speed += Vector3(randfn(0, 0.3), -0.3, 0.7 + 0.2 * n)
	m.cab_turn.speed += Vector3(0.6, 0, randf_range(-1, 1))
	m.lag.speed.x -= 0.8
	m.me.neck.speed.x += 0.4
	for side: float in [-1, 1]: # out at both sides, and not at the pane, or the player wouldn't see what the claw does
		arena().spray(at + across * side * 0.2, (across * side - Vector3.UP * 0.2).normalized(), 0.45 + 0.15 * n)
	m.splash(4 + 4 * n)
	m.runs_down(1 + n)

# --- A brute ---

# The brute stands there with an arm, or the head, in the claw, and pulls.
func wrestles() -> void:
	foe.seized_at = m.claw()
	foe.pull_to = m.me.position - m.me.basis.z * (1.95 if by > 1 else 1.74) + m.me.basis.x * 0.12
	if t > 0.3 and randf() < 0.06:
		m.cab.speed += Vector3(randfn(0, 0.8), randfn(0, 0.5), randfn(0, 0.6))
		m.lag.speed += Vector3(randfn(0, 1), randfn(0, 1), 0)
		m.me.shake = maxf(m.me.shake, 0.4)

# --- The end of the squeeze ---

# The claw is empty again. An enemy that is still alive gets the old shape back.
func lets_go() -> void:
	if is_instance_valid(foe) and foe.health > 0:
		if by < 0 and foe.pieces:
			foe.pieces[0].mesh.scale = Vector3.ONE
			if foe.parts:
				foe.parts[0].collision_mask |= Arena.BODY
				foe.parts[0].collision_layer |= Arena.BODY
		for eye: MeshInstance3D in foe.eyes:
			eye.scale = Vector3.ONE
		if by >= 0:
			foe.seized = -1
	foe = null
	notch = 0
	by = -1
