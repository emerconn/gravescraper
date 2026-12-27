extends RefCounted
# The zipline hook (issue 42): an item for the player's pockets. Falling past the tower, the player shoots the hook up at the ledge with 3 or 4.
# The claw bites, the rope stops the fall and yanks the player up along the wall, over the edge and higher, and the player comes down among
# the enemies on one knee and a fist, as after a swing (`goes_over_enemies` in edge.gd). One shot, and the hook is used up. The user: falling
# and coming in through a window of a lower floor stays exactly as without a hook.

const Arena := preload("res://game/arena.gd")
const WAITS := 0.45 # seconds the player falls before the hook works
const ROPE := 85.0 # metres. Further down the ledge is out of reach
const FLIES := 170.0 # metres a second that the claw flies
const BITES := 0.3 # seconds in which the rope stops the fall
const PULLS := 120.0 # and then how fast the rope gets faster, in m/s²
const FASTEST := 58.0
const HIGHER := 1.9 # metres that the player flies higher over the edge than after a swing
const HELD := Vector3(-0.17, 0.02, -0.44) # where the player's left fist holds the launcher, as the player's eyes see the fist
const STEEL := ["4a5056", "2c3136", "7d8488"]

var me: CharacterBody3D
var arena: Node3D
var mood := "" # "flies": the claw is on the way up. "bites": the rope is tight. "pulls": the player is on the way up
var t := 0.0
var speed := Vector3.ZERO
var goal := Vector3.ZERO # where the claw bites
var tip := Vector3.ZERO # and where the claw is
var launcher: Node3D
var claw: Node3D
var rope: MeshInstance3D

func _init(player: CharacterBody3D) -> void:
	me = player

# --- What the hook looks like ---

static func claw_model() -> Node3D:
	var root := Node3D.new()
	var all := [[Transform3D(Basis(), Vector3(0, 0, 0.02)), Vector3(0.036, 0.036, 0.13), Arena.matte(Color(STEEL[2]))]]
	for k in 3:
		var out := Basis(Vector3.BACK, k * TAU / 3)
		all.append([Transform3D(out * Basis(Vector3.RIGHT, -0.5), out * Vector3(0, 0.045, -0.055)), Vector3(0.02, 0.022, 0.09), Arena.matte(Color(STEEL[0]))])
		all.append([Transform3D(out * Basis(Vector3.RIGHT, 0.75), out * Vector3(0, 0.062, -0.012)), Vector3(0.018, 0.018, 0.075), Arena.matte(Color(STEEL[2]))])
	Arena.batch(root, all)
	return root

# A drum with the rope on the drum, a short barrel, and the claw in the barrel.
static func launcher_model() -> Node3D:
	var root := Node3D.new()
	var steel := Arena.matte(Color(STEEL[0]))
	var dark := Arena.matte(Color(STEEL[1]))
	var yellow := Arena.matte(Color("c8941c"))
	var all := [
		[Transform3D(Basis(), Vector3(0, 0.03, -0.1)), Vector3(0.062, 0.062, 0.2), dark],
		[Transform3D(Basis(), Vector3(0, 0.03, -0.19)), Vector3(0.076, 0.076, 0.03), steel],
		[Transform3D(Basis(), Vector3(0, 0.05, 0.05)), Vector3(0.05, 0.13, 0.13), steel],
		[Transform3D(Basis(Vector3.RIGHT, 0.785), Vector3(0, 0.05, 0.05)), Vector3(0.046, 0.13, 0.13), steel],
		[Transform3D(Basis(), Vector3(0, 0.05, 0.05)), Vector3(0.105, 0.036, 0.036), yellow],
		[Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, -0.055, 0.015)), Vector3(0.036, 0.13, 0.045), dark],
		[Transform3D(Basis(), Vector3(0, 0.068, -0.1)), Vector3(0.02, 0.016, 0.12), yellow]]
	for side: float in [-1.0, 1.0]:
		all.append([Transform3D(Basis(), Vector3(side * 0.03, 0.05, 0.05)), Vector3(0.012, 0.1, 0.1), Arena.matte(Color("b59a62"))]) # the rope on the drum
	Arena.batch(root, all)
	return root

static func model() -> Node3D:
	var root := launcher_model()
	var front := claw_model()
	front.position = Vector3(0, 0.03, -0.24)
	root.add_child(front)
	return root

# --- When ---

func pocket() -> int:
	return me.kit.have.find("hook")

# Whether the hook would get the player back up now.
func can() -> bool:
	if mood or pocket() < 0 or me.edge.how != "falls" or me.edge.chosen or me.edge.t < WAITS:
		return false
	arena = me.arena
	if arena.over or arena.collapse or arena.crane or me.last.together or me.last.doomed or me.edge.top(me.edge.s).y - me.edge.eyes.y > ROPE:
		return false
	if me.last.how == "falls": # an enemy who clings to the player has the player's left arm
		return not me.last.enters and not me.last.through and not (me.last.partner and me.last.partner.mood == "clings")
	return me.edge.t < me.edge.TIMES.falls - 0.55 # the short fall, with friends

func says() -> String:
	return "[%d] Shoot the hook at the ledge" % (pocket() + 3) if can() else ""

# Sixty times a second while the player falls. True if the rope moves the player now.
func step(delta: float) -> bool:
	t += delta
	if mood == "":
		if pocket() >= 0 and Input.is_action_just_pressed("kit%d" % (pocket() + 1)) and can():
			fires()
		return false
	me.safe = maxf(me.safe, 0.5)
	if arena.over:
		gone()
		return false
	var e: RefCounted = me.edge
	match mood:
		"flies":
			if me.last.how == "falls" and me.last.enters: # through a window after all
				gone()
				return false
			tip = tip.move_toward(goal, FLIES * delta)
			if tip == goal:
				turn_to("bites")
				speed = me.last.speed if me.last.how == "falls" else Vector3.DOWN * 16
				arena.play("snag", goal, 0.8, 6)
				arena.play("chain_out", null, 0.8)
				sparks(goal)
				e.crumbs(goal, 30, e.off, 3.0)
			return false
		"bites": # the rope stretches, and the player's arm nearly comes off
			e.eyes += speed * delta * (1 - clampf(t / BITES, 0, 1)) ** 2
			e.struggles = 1.0
			me.shake = maxf(me.shake, 1.3 * (1 - t / BITES))
			me.neck.speed += Vector3(0.7, 0, randf_range(-0.5, 0.5))
			if t >= BITES:
				turn_to("pulls")
				speed = Vector3.ZERO
				arena.play("vault_clear", null, 0.8, 3)
		"pulls":
			var to: Vector3 = e.top(e.s) + e.off * 1.0 + Vector3.DOWN * 0.7
			var fast := minf(PULLS * t, FASTEST)
			e.roll = sin(t * 9) * 0.08 * arena.hud.movement.value
			me.shake = maxf(me.shake, 0.25)
			for l in e.legs:
				l.speed += (Vector3.DOWN * 20 + e.off * 6) * delta
			if e.eyes.distance_to(to) <= fast * delta:
				e.eyes = to
				arrives()
				return true
			e.eyes = e.eyes.move_toward(to, fast * delta)
	return true

func turn_to(what: String) -> void:
	mood = what
	t = 0.0

func fires() -> void:
	arena = me.arena
	var e: RefCounted = me.edge
	me.kit.have[pocket()] = ""
	turn_to("flies")
	goal = e.top(e.s) + e.off * 0.05
	launcher = launcher_model()
	claw = claw_model()
	rope = Arena.mesh_box(Vector3(0.032, 0.032, 1), Arena.glow(Color("ffc46a"), 1.5)) # or nobody would see the rope at night
	for part: Node3D in [launcher, claw, rope]:
		part.top_level = true
		arena.game.add_child(part)
	if me.last.how == "falls" and is_instance_valid(me.last.rasping):
		arena.hush(me.last.rasping)
		me.last.rasping = null
	me.limbs.hold_on(fist, "fist")
	fist()
	tip = launcher.global_transform * Vector3(0, 0.03, -0.24)
	# The player's arm and eyes go up to the ledge.
	e.yaw_left = angle_difference(me.rotation.y, atan2(e.off.x, e.off.z))
	e.pitch_left = 0.95 - me.camera.rotation.x
	e.turned = 0.0
	e.turns_in = 0.28
	me.arms.speed += Vector3(0, -0.8, 2.2)
	me.shake = maxf(me.shake, 0.7)
	arena.play("unspool", null, 1.2, 4)
	arena.play("release_seal", null, 1.4)
	arena.hud.learn.call("hook")

# Over the edge.
func arrives() -> void:
	var e: RefCounted = me.edge
	gone()
	if me.last.how == "falls":
		me.last.hauled_out()
	e.how = "hangs"
	e.t = 1.0
	e.roll = 0.0
	e.nod = 0.0
	e.grip = maxf(e.grip, 0.6)
	e.seen_grip = e.grip
	e.higher = HIGHER
	for aside: float in [0.0, 0.8, -0.8, 1.6, -1.6]: # a lamp or a gravestone may stand right there
		if e.holds_at(e.s + aside) or aside == 0.0:
			var was: float = e.s
			e.s += aside
			if e.room() != Vector3.INF:
				break
			e.s = was
	e.hop = Vector2(e.s, e.s)
	e.goes_over_enemies()
	if e.how == "up": # the hook turned the player's eyes up to the ledge, so now the eyes go down to the enemies below
		e.yaw_left = 0.0
		e.pitch_left = -0.72 - me.camera.rotation.x
		e.turned = 0.0
		e.turns_in = 0.3
	if e.how == "hangs": # no room to land there, but the player has the ledge again
		me.limbs.hold_on(e.glove, "open")
		e.jerks(0.7)

# The rope and the claw stay behind, and the launcher falls.
func gone() -> void:
	mood = ""
	for part: Node3D in [launcher, claw, rope]:
		if is_instance_valid(part):
			part.queue_free()
	launcher = null
	claw = null
	rope = null
	if me.limbs.place == Callable(self, "fist"):
		me.limbs.lets_go()

func sparks(at: Vector3) -> void:
	var all = arena.burst(at, Color("ffd890"), 46, 0.05)
	all.fastest = 11
	all.life = 0.6

# --- Every frame ---

# Where the player's left fist is, with the launcher in the fist and the rope up to the claw.
func fist() -> Transform3D:
	var eyes: Transform3D = me.camera.global_transform
	var at: Vector3 = eyes * (HELD + me.arms.at * 0.5)
	var up := (goal - at).normalized()
	if is_instance_valid(launcher):
		var side := Vector3.UP if absf(up.y) < 0.97 else -me.basis.z
		launcher.global_transform = Transform3D(Basis.looking_at(up, side), at + up * 0.03)
		var mouth: Vector3 = launcher.global_transform * Vector3(0, 0.03, -0.2)
		var far := mouth.distance_to(tip)
		claw.global_transform = Transform3D(Basis.looking_at(up, side), tip)
		rope.visible = far > 0.3
		if rope.visible:
			rope.global_transform = Transform3D(Basis.looking_at(tip - mouth, side).scaled_local(Vector3(1, 1, far)), (tip + mouth) / 2)
	return me.limbs.clenched(at, up)
