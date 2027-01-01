extends RefCounted
# The zipline hook (issue 42). The hook has a place just for the hook (`has`) and never takes a pocket on 3 or 4 (the user). When the player falls past
# the tower, the launcher comes up into the player's left fist and sways in the wind. Now and then the launcher comes to rest on the ledge: the claw
# glints and clicks for half a second, and F at that moment shoots the hook. F before that moment costs nothing, and the moment comes again and again for
# as long as the rope reaches the ledge (the user hammered F, was "too early" twice without a chance to see that, and lost the shot).
# The claw bites, the rope stops the fall and yanks the player up along the wall, over the edge and higher, and the player comes down among
# the enemies on one knee and a fist, as after a swing (`goes_over_enemies` in edge.gd). Only the shot uses up the hook. As long as the hook can help, F is
# the hook's and not the glove's (`busy`). Further down, and without a hook, the player comes in through a window of a lower floor as ever.

const Arena := preload("res://game/arena.gd")
const Nails := preload("res://game/nails.gd")
const COMES_UP := 0.12 # seconds the player falls before the launcher comes up
const RISES := 0.3 # and how long the launcher takes
const OPENS := [0.55, 1.0] # seconds from the launcher to the moment, somewhere in between
const AGAIN := [0.25, 0.5] # and to the next moment, or to the first once the hand is free again
const LASTS := 0.55 # how long the moment lasts
const TELLS := 0.2 # the launcher begins to come to rest this much earlier
const ROPE := 62.0 # metres. Further down the ledge is out of reach, and there is still wall enough to brake into a window
const FLIES := 170.0 # metres a second that the claw flies
const BITES := 0.3 # seconds in which the rope stops the fall
const PULLS := 120.0 # and then how fast the rope gets faster, in m/s²
const FASTEST := 58.0
const HIGHER := 1.9 # metres that the player flies higher over the edge than after a swing
const COMET := {higher = 1.6, much = 0.85} # LIKE A COMET of the dead tree: metres higher, and how hard the player lands, as after a dive with the wings
const HELD := Vector3(-0.16, 0.03, -0.52) # where the middle of the launcher is, as the player's eyes see the launcher: in view whether the player looks up or down
const LOW := Vector3(0, -0.5, 0.1) # where the fist comes up from, and how much lower the fist waits
const ASIDE := Vector3(-0.07, -0.06, 0.02)
const MOUTH := Vector3(0, 0.03, -0.24) # where the claw sits in the launcher
const STEEL := ["4a5056", "2c3136", "7d8488"]

var me: CharacterBody3D
var arena: Node3D
var spent := false # the first claw is gone, with the SPARE CLAW of the dead tree
var comes := false # the player comes down like a comet
var has := false # whether the player has a hook. One, never two
# "waits": the launcher is in the fist, and the moment is still to come. "opens": this is the moment.
# "flies": the claw is on the way up. "bites": the rope is tight. "pulls": the player is on the way up
var mood := ""
var t := 0.0
var helped := false # whether the hook still counts in this fall
var spare := 0.0 # metres of rope more, when the fall began further down (overboard.gd)
var left := 0.0 # seconds until the moment
var up := 0.0 # how far up the fist is, 0-1
var loose := 1.0 # how much the launcher sways, 0-1
var speed := Vector3.ZERO
var goal := Vector3.ZERO # where the claw bites
var tip := Vector3.ZERO # and where the claw is
var launcher: Node3D
var claw: Node3D
var rope: MeshInstance3D
var glint: Node3D # a star on the claw, for as long as the moment lasts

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
	front.position = MOUTH
	root.add_child(front)
	return root

static func star() -> Node3D:
	var root := Node3D.new()
	for size: Vector3 in [Vector3(0.22, 0.005, 0.005), Vector3(0.005, 0.22, 0.005), Vector3(0.022, 0.022, 0.008)]:
		root.add_child(Arena.mesh_box(size, Arena.glow(Color("fff2c8"), 3.0)))
	return root

# --- When ---

# The player's hand has come off the stone (edge.gd).
func begins() -> void:
	if mood:
		gone()
	helped = true

# Whether the hook could get the player back up in this fall at all.
func helps() -> bool:
	arena = me.arena
	if not has or me.edge.how != "falls" or arena.over or arena.collapse or me.last.together or me.last.doomed:
		return false
	return me.last.how != "falls" or not me.last.enters and not me.last.through

# Whether the player's left hand is free for the launcher: no enemy clings to the player, and the glove isn't on the wall.
func hand_free() -> bool:
	return me.last.how != "falls" or me.last.grinding <= 0 and not (me.last.partner and me.last.partner.mood == "clings")

# Seconds until the rope is too short, or the fall is over.
func time_left() -> float:
	if me.last.how != "falls": # the short fall, with friends
		return me.edge.falls_long - 0.55 - me.edge.t
	var rope_left: float = (ROPE + spare - (me.edge.top(me.edge.s).y - me.edge.eyes.y)) / maxf(-me.last.speed.y, 1.0)
	return minf(rope_left, me.last.UNSEEN - me.last.t) if me.last.no_window() else rope_left

# Whether F would get the player back up now.
func can() -> bool:
	return mood == "opens"

# Whether the left hand and F belong to the hook, and not to the wall.
func busy() -> bool:
	return mood != ""

func says() -> String:
	match mood:
		"waits": return "Hook: [F] when the claw glints"
		"opens": return "[F] Shoot the hook at the ledge"
	return ""

# --- The right moment ---

# From the first moment of the fall to the right shot, or until the moment has gone by.
func aims(delta: float) -> void:
	if not helped:
		return
	if not helps() or time_left() <= 0:
		misses()
		return
	if not hand_free():
		if mood:
			gone()
		return
	up = move_toward(up, 1, delta / RISES)
	loose = move_toward(loose, float(mood == "waits" and left > TELLS), delta / TELLS)
	match mood:
		"":
			if me.edge.t >= COMES_UP:
				takes_up()
		"waits":
			left -= delta
			if Input.is_action_just_pressed("use"): # not yet, and the launcher only jerks
				me.arms.speed += Vector3(0, -0.3, 0.7)
				arena.play("zip_stop")
			if left <= 0:
				opens()
		"opens":
			if Input.is_action_pressed("use"):
				fires()
			elif t > LASTS:
				arena.play("zip_miss")
				turn_to("waits")
				plans(AGAIN)

# The launcher comes up into the player's left fist, at the beginning of the fall or once the hand is free again.
func takes_up() -> void:
	turn_to("waits")
	up = 0.0
	loose = 1.0
	goal = me.edge.top(me.edge.s) + me.edge.off * 0.05
	launcher = launcher_model()
	claw = claw_model()
	rope = Arena.mesh_box(Vector3(0.032, 0.032, 1), Arena.glow(Color("ffc46a"), 1.5)) # or nobody would see the rope at night
	glint = star()
	for part: Node3D in [launcher, claw, rope, glint]:
		part.top_level = true
		arena.game.add_child(part)
	plans(OPENS if me.edge.t < 0.4 else AGAIN)
	me.limbs.hold_on(fist, "fist")
	fist()
	arena.play("zip_up")

# When the moment comes. Sooner if the fall is soon over.
func plans(soon: Array) -> void:
	left = randf_range(soon[0], soon[1]) * clampf((time_left() - LASTS - 0.05) / soon[1], 0, 1) # a few steps to spare, or the last moment of all never comes

func opens() -> void:
	if time_left() < LASTS:
		misses()
		return
	turn_to("opens")
	me.arms.speed += Vector3(0, 0.5, -0.5)
	arena.play("zip_ready")

# No more hook in this fall. The player keeps the hook.
func misses() -> void:
	helped = false
	if mood:
		gone()

# --- The shot ---

# Sixty times a second while the player falls. True if the rope moves the player now.
func step(delta: float) -> bool:
	t += delta
	if mood in ["", "waits", "opens"]:
		aims(delta)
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
				arena.play("zip_bite", goal)
				arena.play("zip_taut")
				sparks(goal)
				e.crumbs(goal, 30, e.off, 3.0)
			return false
		"bites": # the rope stretches, and the player's arm nearly comes off
			e.eyes += speed * delta * (1 - clampf(t / BITES, 0, 1)) ** 2
			e.struggles = 1.0
			me.rattle(1.3 * (1 - t / BITES))
			me.neck.speed += Vector3(0.7, 0, randf_range(-0.5, 0.5))
			if t >= BITES:
				turn_to("pulls")
				speed = Vector3.ZERO
				arena.play("zip_lift")
		"pulls":
			var to: Vector3 = e.top(e.s) + e.off * 1.0 + Vector3.DOWN * 0.7
			var fast := minf(PULLS * t, FASTEST)
			e.roll = sin(t * 9) * 0.08 * arena.hud.movement.value
			me.rattle(0.25)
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
	var e: RefCounted = me.edge
	has = Nails.has("claw") and not spent
	spent = has
	if has:
		arena.hud.announce("ONE CLAW LEFT")
	helped = false
	turn_to("flies")
	if me.last.how == "falls" and is_instance_valid(me.last.rasping):
		arena.hush(me.last.rasping)
		me.last.rasping = null
	fist()
	tip = launcher.global_transform * MOUTH
	# The player's arm and eyes go up to the ledge.
	e.yaw_left = angle_difference(me.rotation.y, atan2(e.off.x, e.off.z))
	e.pitch_left = 0.95 - me.camera.rotation.x
	e.turned = 0.0
	e.turns_in = 0.28
	me.arms.speed += Vector3(0, -0.8, 2.2)
	me.rattle(0.7)
	arena.play("zip_launch")
	arena.hud.learn.call("hook")

# Over the edge.
func arrives() -> void:
	var e: RefCounted = me.edge
	gone()
	me.limbs.lets_go()
	if me.last.how == "falls":
		me.last.hauled_out()
	me.last.cast_off = false
	e.how = "hangs"
	e.t = 1.0
	e.roll = 0.0
	e.nod = 0.0
	e.grip = maxf(e.grip, 0.6)
	e.seen_grip = e.grip
	comes = Nails.has("comet")
	e.higher = HIGHER + COMET.higher * float(comes)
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

# For flight.gd: the player is down again.
func lands(at: Vector3) -> void:
	if comes:
		comes = false
		me.wings.quakes(at, COMET.much)

# The launcher is out of the player's hand. As long as the player falls, the hand gropes about as without a hook.
func gone() -> void:
	mood = ""
	for part: Variant in [launcher, claw, rope, glint]:
		Arena.rid(part)
	launcher = null
	claw = null
	rope = null
	glint = null
	if me.limbs.place == Callable(self, "fist"):
		if me.edge.how == "falls":
			me.limbs.hold_on(me.edge.glove, "open")
		else:
			me.limbs.lets_go()

func sparks(at: Vector3, many := 46) -> void:
	var all = arena.burst(at, Color("ffd890"), many, 0.05)
	all.fastest = 11
	all.life = 0.6

# --- Every frame ---

# Where the player's left fist is, with the launcher in the fist and the rope up to the claw. Until the moment comes the wind sways the launcher,
# and at the moment the launcher rests on the ledge.
func fist() -> Transform3D:
	var eyes: Transform3D = me.camera.global_transform
	var middle: Vector3 = eyes * (HELD + LOW * (1 - smoothstep(0, 1, up)) + ASIDE * loose + me.arms.at * 0.5)
	var way := (goal - middle).normalized()
	var clock: float = me.edge.t
	way = way.rotated(eyes.basis.x.normalized(), 0.4 * loose * sin(clock * 6.1)).rotated(eyes.basis.z.normalized(), 0.6 * loose * sin(clock * 4.3 + 1))
	var at := middle - way * 0.12
	if is_instance_valid(launcher):
		var side := Vector3.UP if absf(way.y) < 0.97 else -me.basis.z
		var aimed := Basis.looking_at(way, side)
		launcher.global_transform = Transform3D(aimed, at + way * 0.03)
		if mood in ["waits", "opens"]:
			tip = launcher.global_transform * MOUTH
		var mouth: Vector3 = launcher.global_transform * Vector3(0, 0.03, -0.2)
		var far := mouth.distance_to(tip)
		var wide := 1.0 + 0.4 * float(mood == "opens") # the claw spreads
		claw.global_transform = Transform3D(aimed.scaled_local(Vector3(wide, wide, 1)), tip)
		rope.visible = far > 0.3
		if rope.visible:
			rope.global_transform = Transform3D(Basis.looking_at(tip - mouth, side).scaled_local(Vector3(1, 1, far)), (tip + mouth) / 2)
		glint.visible = mood == "opens"
		if glint.visible:
			var big := 0.7 + 0.8 * exp(-t * 7) + 0.12 * sin(t * 38)
			glint.global_transform = Transform3D(eyes.basis.orthonormalized() * Basis(Vector3.BACK, t * 1.6).scaled(Vector3.ONE * big), tip.lerp(eyes.origin, 0.2))
	return me.limbs.clenched(at, way)
