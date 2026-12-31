extends Node3D
# A player who waits in the lobby (lobby.gd): the body that stands up in the player's grave, looks over the edge, throws, digs and pulls the cord. All that
# goes over the line are a few numbers (yaw, pitch, up, act ...), and every machine moves the body from the numbers. So the body looks the same for everybody,
# never jumps, and pretended friends need nothing but the numbers. Everything here is seen from the middle of the grave's bottom, with the feet at -z, like in grave.gd.
# Of the body at this machine only the arms are there, and the arms hang behind the eyes, whichever way the player looks.

const Arena := preload("res://game/arena.gd")
const Limbs := preload("res://game/limbs.gd")
const Mate := preload("res://game/mate.gd")
const Armory := preload("res://game/armory.gd")
const LIES := Vector3(0, 0.42, 0.55) # the eyes in the grave, as in grave.gd,
const UP := 0.58 # and how far up the eyes look
const STANDS := Vector3(0, 2.3, 0.12) # and over the edge
const CORD := Vector3(-0.5, 2.02, -0.46) # the wooden handle at the end of the cord
const OWN_CORD := Vector3(-0.44, 2.06, -0.56) # and of the player at this machine, where the player sees the hand pull
const PULLED := 0.34 # metres down
enum {IDLE, THROWS, PULLS, SHOVELS, DIGS, HANGS}
const LASTS: Array[float] = [1.0, 0.5, 0.9, 1.0, 0.3, 1.0] # seconds
const LETS_GO := 0.2 # seconds into a throw
const FLINGS := 0.62 # and into a load of earth
const BITES := 0.32 # when the spade goes into the ground
# Where the hands are, seen from the eyes: [seconds, right hand, how the right hand is turned, left hand, how the left hand is turned]
const MOVES := {
	IDLE: [[0.0, Vector3(0.34, -0.26, -0.62), Vector3(0.5, 0.2, 0), Vector3(-0.32, -0.44, -0.48), Vector3(0.4, -0.3, 0)]],
	PULLS: [[0.0, Vector3(0.34, -0.26, -0.62), Vector3(0.5, 0.2, 0), Vector3(-0.32, -0.44, -0.48), Vector3(0.4, -0.3, 0)]], # the left hand goes to the cord instead (pose)
	THROWS: [[0.0, Vector3(0.34, -0.26, -0.62), Vector3(0.5, 0.2, 0), Vector3(-0.32, -0.44, -0.48), Vector3(0.4, -0.3, 0)], [0.12, Vector3(0.36, 0.1, -0.12), Vector3(1.5, 0.3, 0.2), Vector3(-0.2, -0.2, -0.5), Vector3(0.7, -0.4, 0)],
		[0.2, Vector3(0.3, 0.1, -0.56), Vector3(0.1, 0.2, 0), Vector3(-0.26, -0.3, -0.36), Vector3(0.4, -0.3, 0)], [0.3, Vector3(-0.06, -0.3, -0.5), Vector3(-0.7, 0.5, 0), Vector3(-0.28, -0.4, -0.34), Vector3(0.4, -0.3, 0)],
		[0.5, Vector3(0.34, -0.26, -0.62), Vector3(0.5, 0.2, 0), Vector3(-0.32, -0.44, -0.48), Vector3(0.4, -0.3, 0)]],
	SHOVELS: [[0.0, Vector3(0.34, -0.26, -0.62), Vector3(0.5, 0.2, 0), Vector3(-0.32, -0.44, -0.48), Vector3(0.4, -0.3, 0)], [0.2, Vector3(0.3, 0.02, -0.26), Vector3(-0.7, 0, 0), Vector3(0.14, -0.06, -0.6), Vector3(-0.7, 0, 0)], # over the edge of the grave,
		[0.32, Vector3(0.3, -0.12, -0.3), Vector3(-1.1, 0, 0), Vector3(0.14, -0.28, -0.66), Vector3(-1.1, 0, 0)], [0.5, Vector3(0.3, -0.3, -0.24), Vector3(0.1, 0, 0), Vector3(0.14, -0.23, -0.6), Vector3(0.1, 0, 0)], # into the earth, up with the load,
		[0.64, Vector3(0.24, -0.32, -0.3), Vector3(0.7, 0, 0), Vector3(0.08, 0.02, -0.6), Vector3(0.7, 0, 0)], [0.78, Vector3(0.24, -0.3, -0.3), Vector3(0.7, 0, 0), Vector3(0.08, 0.04, -0.58), Vector3(0.7, 0, 0)], [1.0, Vector3(0.34, -0.26, -0.62), Vector3(0.5, 0.2, 0), Vector3(-0.32, -0.44, -0.48), Vector3(0.4, -0.3, 0)]],
	DIGS: [[0.0, Vector3(0.2, -0.1, -0.42), Vector3(0.9, 0, 0), Vector3(-0.2, -0.3, -0.42), Vector3(-0.4, 0, 0)], [0.15, Vector3(0.24, -0.34, -0.4), Vector3(-0.6, 0, 0), Vector3(-0.2, 0.1, -0.44), Vector3(1.2, 0, 0)],
		[0.3, Vector3(0.2, -0.1, -0.42), Vector3(0.9, 0, 0), Vector3(-0.2, -0.3, -0.42), Vector3(-0.4, 0, 0)]],
	HANGS: [[0.0, Vector3(0.04, 0.3, -0.34), Vector3.ZERO, Vector3(-0.03, 0.13, -0.34), Vector3.ZERO]]}

var who := 0 # which of the players (LOOKS in mate.gd)
var mine := false # the body of the player at this machine
var yaw := 0.0 # what goes over the line:
var pitch := UP
var up := 0.0 # 0 the player lies down there, 1 stands and looks over the edge
var act := IDLE
var holds := 0 # what the right hand has ready to throw (pelt.gd)
var hat := true
var buried := 0.0 # how full of earth the grave is (plot.gd)
var t := 0.0 # seconds into the act
var clock := 0.0
var limbs: Limbs
var mate: Mate # the painted body of a friend, which never runs
var cap: MeshInstance3D
var hands: Array[Node3D] = [Node3D.new(), Node3D.new()] # right and left
var spade: Node3D
var held: Array[Node3D] = [] # what the right hand can hold
var knocked := Vector3.ZERO # how far the head is thrown back, and how fast
var knocking := Vector3.ZERO
var hangs_from := Vector3.INF # the hand on the rope, seen from here, once the player is on the way up

func _init(number: int, own: bool) -> void:
	who = number
	mine = own

func _ready() -> void:
	if mine:
		limbs = Limbs.new(null)
		add_child(limbs)
		for n: Node3D in [limbs.hips] + limbs.legs[0] + limbs.legs[1] + limbs.shade.values():
			n.hide()
	else:
		mate = Mate.new(who)
		add_child(mate)
		mate.show()
		mate.sign.hide()
		limbs = mate.body
		limbs.shade.head.mesh = mate.painted("head", 0, 6)
		cap = Arena.shown(mate.painted("head", 7, 8), Arena.cloth)
		limbs.shade.head.add_child(cap)
	limbs.top_level = false
	limbs.transform = Transform3D.IDENTITY
	limbs.show()
	for i in 2:
		add_child(hands[i])
		Armory.shape(hands[i], "fist", 1 - i * 2, Vector2(0.018, 0))
	spade = model_spade()
	add_child(spade)
	Arena.show_in_the_dark(self)

static func model_spade() -> Node3D:
	var on := Node3D.new()
	var wood := Arena.matte(Color("6e4a2a"))
	var iron := Arena.matte(Color("5a5f63"))
	for b: Array in [[Vector3(0.035, 0.035, 0.95), Vector3(0, 0, -0.35), wood], [Vector3(0.15, 0.035, 0.035), Vector3(0, 0, 0.13), wood], [Vector3(0.21, 0.02, 0.27), Vector3(0, -0.01, -0.92), iron], [Vector3(0.05, 0.05, 0.12), Vector3(0, 0, -0.78), iron],
			[Vector3(0.2, 0.12, 0.2), Vector3(0, 0.05, -0.92), Arena.matte(Color("3a2a1c"))]]:
		on.add_child(Arena.mesh_box(b[0], b[2], b[1]))
	on.hide()
	return on

# --- Where everything is ---

# The eyes, seen from the bottom of the grave.
func eyes() -> Transform3D:
	var s := smoothstep(0, 1, up)
	var at := LIES.lerp(STANDS, s) + Vector3(0, sin(clock * 1.3) * 0.008, sin(s * PI) * 0.12)
	if hangs_from != Vector3.INF:
		at = hangs_from + Vector3(0, -0.36, 0.3).rotated(Vector3.UP, yaw)
	return Transform3D(Basis.from_euler(Vector3(lerpf(UP, pitch, s) + knocked.x, lerp_angle(0, yaw, s) + knocked.y, knocked.z)), at)

func begins(what: int) -> void:
	act = what
	t = 0.0

# Something has hit the head from there.
func is_hit(way: Vector3, hard: float) -> void:
	var from := Basis(Vector3.UP, -yaw) * way
	knocking += Vector3(-from.z, 0, -from.x) * Vector3(6, 0, 6) * hard + Vector3(0, randf_range(-3, 3) * hard, 0)

func step(delta: float) -> void:
	clock += delta
	t += delta
	if act not in [IDLE, HANGS] and t > LASTS[act]:
		begins(IDLE)
	knocking += (-knocked * 130 - knocking * 11) * delta
	knocked += knocking * delta
	pose()

func pose() -> void:
	var see := eyes()
	var turn := Basis(Vector3.UP, see.basis.get_euler().y)
	var frame := see if mine else Transform3D(turn * Basis(Vector3.RIGHT, see.basis.get_euler().x * 0.4), see.origin)
	var way := along(MOVES[act], fmod(t, LASTS[act]))
	var bob := Vector3(0, sin(clock * 1.7) * 0.012, 0)
	for i in 2:
		var hole := Vector3.INF # where the arm comes out of the earth
		var at := Transform3D(frame.basis * Basis.from_euler(way[2 + i * 2]), frame * (way[1 + i * 2] + (bob if act == IDLE else Vector3.ZERO)))
		if act == PULLS and i == 1: # to the cord, two strokes, and back
			var there := smoothstep(0, 0.16, t) * (1 - smoothstep(0.72, 0.9, t))
			at = at.interpolate_with(Transform3D(turn, cord()), there)
		if act == HANGS:
			at = Transform3D(turn, hangs_from + Vector3.DOWN * 0.17 * i)
		elif not mine and i == 0 and act != PULLS and buried > 0.75: # one hand sticks out of the earth and waves for help
			var lean := turn * Basis(Vector3.BACK, sin(clock * 9) * 0.45)
			hole = see.origin + turn * Vector3(0.36, -0.12, -0.1)
			at = at.interpolate_with(Transform3D(lean * Basis(Vector3.RIGHT, PI / 2), hole + lean.y * 0.5), smoothstep(0.75, 0.9, buried)) # the fist points up
		hands[i].transform = at
		show_arm(i, frame, at, hole)
	spade.visible = act == SHOVELS and t > 0.08 and t < 0.9
	if spade.visible: # between the two hands
		var from := hands[0].position
		var ahead := (hands[1].position - from).normalized()
		var x := ahead.cross(frame.basis.y).normalized()
		spade.transform = Transform3D(Basis(x, x.cross(ahead), -ahead), from)
		spade.get_child(-1).visible = t > BITES and t < FLINGS
	for k in held.size():
		held[k].visible = k == holds and act in [IDLE, PULLS] and buried < 0.8 or k == holds and act == THROWS and t < LETS_GO
		if held[k].visible:
			held[k].transform = hands[0].transform * Transform3D(Basis.from_scale(Vector3.ONE * (0.6 if mine else 1.0)), Vector3(0, 0.05, -0.02)) # right before the eyes a bone would hide the friend
	if mine:
		return
	var neck := see.origin + turn * Vector3(0, -0.2, 0.12)
	var hips := see.origin + turn * Vector3(0, -0.8, 0.2 if act != HANGS else 0.12)
	var spine := neck - hips
	var trunk := Basis(turn.x, spine.normalized(), turn.x.cross(spine.normalized()))
	var parts := limbs.shade
	parts.head.transform = Transform3D(see.basis, see * Vector3(0, -0.02, 0.07))
	parts.shoulders.transform = Transform3D(trunk, neck - trunk.y * 0.15)
	parts.chest.transform = Transform3D(trunk.scaled_local(Vector3(1, spine.length() / Limbs.SHADE.chest.y, 1)), hips + spine * 0.5)
	limbs.hips.transform = Transform3D(turn, hips)
	cap.visible = hat
	for i in 2: # the legs hang straight down, and swing under the rope
		var side := 0.1 - i * 0.2
		var swings := sin(clock * 1.9 + i * 2.1) * (0.22 if act == HANGS else 0.02)
		var hip := hips + turn * Vector3(side, -0.08, 0)
		for k in 3:
			var leg := turn * Basis(Vector3.RIGHT, swings * (1 - k * 0.8) - 0.1 * k)
			limbs.legs[i][k].transform = Transform3D(leg if k < 2 else turn, hip + leg * Vector3(0, [-0.2, -0.62, -0.9][k], [0.0, 0.04, -0.04][k]))

# Both hands at that moment of a move: [seconds, right hand, how the right hand is turned, left hand, how the left hand is turned].
static func along(move: Array, when: float) -> Array:
	for i in range(1, move.size()):
		if when <= move[i][0]:
			var a: Array = move[i - 1]
			var b: Array = move[i]
			var u := smoothstep(0, 1, (when - a[0]) / (b[0] - a[0]))
			return [when, a[1].lerp(b[1], u), a[2].lerp(b[2], u), a[3].lerp(b[3], u), a[4].lerp(b[4], u)]
	return move[-1]

# Of the cap that flies off (pelt.gd).
func cap_mesh() -> Mesh:
	if cap:
		return cap.mesh
	var painter := Mate.new(who)
	var mesh := painter.painted("head", 7, 8)
	painter.free()
	return mesh

# Where the end of the cord is.
func cord() -> Vector3:
	return (CORD if not mine else OWN_CORD) + Vector3.DOWN * pull() * (1.0 if not mine else 0.6)

# How far the player pulls the cord down right now, in metres.
func pull() -> float:
	return PULLED * maxf(sin(clampf((t - 0.16) / 0.27, 0, 2) * PI), 0) if act == PULLS and t < 0.7 else 0.0

# frame: the eyes for the player's own arms, or the shoulders would be seen, and the turned body for a friend. hole: a straight arm through that place, and nobody sees the shoulder.
func show_arm(i: int, frame: Transform3D, hand: Transform3D, hole := Vector3.INF) -> void:
	var side := 1.0 - i * 2
	var glove: Node3D = hands[i].get_child(0)
	var wrist := hand * (glove.get_meta("wrist") as Vector3)
	var from := frame * (Vector3(side * 0.19, -0.2, 0.14) if mine else Vector3(side * 0.2, -0.33, 0.12))
	if hole != Vector3.INF:
		from = wrist + (hole - wrist).normalized() * Limbs.ARM
	var to := wrist - from
	var taut := maxf(to.length() / Limbs.ARM, 1)
	var far := clampf(to.length(), 0.06, Limbs.ARM)
	to = to.normalized()
	var bend := (hand.basis * (glove.get_meta("way") as Vector3)) * 0.3 + frame.basis * Vector3(side * 0.5, -0.5, 0.15)
	bend = (bend - to * bend.dot(to)).normalized()
	var c := clampf((Limbs.UPPER * Limbs.UPPER + far * far - Limbs.FORE * Limbs.FORE) / (2 * Limbs.UPPER * far), -1, 1)
	var elbow := from + (to * c + bend * sqrt(1 - c * c)) * Limbs.UPPER * taut if hole == Vector3.INF else wrist - to * Limbs.FORE
	for bone: Array in [[limbs.arms[i][0], from, elbow, Limbs.UPPER], [limbs.arms[i][1], elbow, wrist, Limbs.FORE]]:
		var way: Vector3 = (bone[2] - bone[1]).normalized()
		var x := frame.basis.y.cross(way)
		x = x.normalized() if x.length() > 0.05 else frame.basis.x
		bone[0].transform = Transform3D(Basis(x, way.cross(x), way).scaled_local(Vector3(1, 1, taut)), bone[1] + way * bone[3] * taut / 2)
