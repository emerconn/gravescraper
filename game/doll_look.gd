extends Node3D
# What the summoner's doll looks like (doll.gd): straw, twine and bones on a cord. The same on the summoner's hand, on the floor, in the player's fist and in a friend's fist.
# The node is the knot of the cord in the fist, and -Z is where the doll looks. The body hangs from the knot, and arms and legs from the body, each as a weight
# on a thread: so the doll swings after whatever moves the knot, on every machine alone. `code` (one byte) and `face` (one more) are all that friends are told (mate.gd).

const Arena := preload("res://game/arena.gd")
const Bodies := preload("res://game/bodies.gd")
const CORD := 0.055 # metres from the knot to the neck
const LONG := 0.2 # and on to the weight, at the bottom of the body
const HEAD := 0.27 # of an enemy's head is the doll's
const LIMBS := [ # as LIMBS in doll.gd: [where on the body, how long, which way the straw would like to point]
	[Vector3(-0.052, -0.085, 0), 0.105, Vector3(-0.75, -0.6, 0.1)], [Vector3(0.052, -0.085, 0), 0.105, Vector3(0.75, -0.6, 0.1)],
	[Vector3(-0.026, -0.195, 0), 0.12, Vector3(-0.2, -1, 0)], [Vector3(0.026, -0.195, 0), 0.12, Vector3(0.2, -1, 0)]]
const STRAW := ["b08f4c", "8f7238", "c6a75e", "7c6230"]
const TWINE := "4a0d10"
const BONE := "cfc39c"
const NOBODY := 255 # the face of a doll that wears none
const GIANT := 254 # and of a doll for an enemy whose head is too big for straw: sackcloth, and what is behind looks out

static var faces: Array = Arena.Enemy.KINDS.keys()

var body := Node3D.new()
var straw := MeshInstance3D.new()
var head := Node3D.new()
var limbs: Array[MeshInstance3D] = []
var pins: Array[MeshInstance3D] = []
var blood := MeshInstance3D.new()
var code := -1
var face := -1
var model: MeshInstance3D # the enemy's head
var at := PackedVector3Array() # the five weights, body first
var was := PackedVector3Array()
var steps: Callable # doll.gd, with every step
var flat := false # on the floor
var heavy := 0.0 # and a pull straight down, more than gravity

# What the byte says. left: faces the doll can still wear. gone: a bit for each limb. soaked: 0 to 3.
static func code_of(left: int, gone: int, soaked: int) -> int:
	return clampi(left, 0, 3) | (gone & 15) << 2 | clampi(soaked, 0, 3) << 6

static func face_of(e: Variant) -> int:
	return faces.find(e.kind) * (Bodies.LOOKS + Bodies.GUISES.size()) + e.look if e and e.kind in faces else NOBODY

func _init(number := 3, whose := NOBODY) -> void:
	add_child(body)
	body.add_child(straw)
	body.add_child(head)
	head.position.y = 0.006
	for k in 4:
		var m := Bodies.prop("doll_arm" if k < 2 else "doll_leg", sticks(0.1 if k < 2 else 0.115, 5, 0.011, k))
		add_child(m)
		limbs.append(m)
	blood.mesh = Bodies.prop_mesh("doll_blood", soak())
	body.add_child(blood)
	for k in 3:
		var pin := Bodies.prop("doll_pin", [[BONE, Vector3(0.006, 0.006, 0.1), Vector3.ZERO], [BONE, Vector3(0.02, 0.02, 0.016), Vector3(0, 0, -0.05)]])
		pin.transform = Transform3D(Basis.from_euler(Vector3(0.2 - k * 0.25, k * 0.5 - 0.5, 0)), Vector3(0.02 - k * 0.02, -0.12 - k * 0.022, -0.045))
		body.add_child(pin)
		pins.append(pin)
		pin.hide()
	for m: MeshInstance3D in [straw, blood] + limbs + pins:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wears(number)
	shows_face(whose)

# A bundle of straw that hangs down from the upper end, with a finger bone in the middle and twine at both ends.
static func sticks(long: float, many: int, wide: float, salt: int) -> Array:
	var all := [[BONE, Vector3(0.012, long * 0.86, 0.012), Vector3(0, -long * 0.45, 0)]]
	for k in many:
		var a := k * TAU / many + salt
		var short := 0.8 + 0.3 * absf(sin(k * 2.7 + salt))
		all.append([STRAW[(k + salt) % 4], Vector3(0.008, long * short, 0.008), Vector3(cos(a) * wide, -long * short / 2, sin(a) * wide), Vector3(cos(a + 1) * 0.07, 0, sin(a) * 0.09)])
	for y: float in [0.12, 0.8]:
		all.append([TWINE, Vector3(wide * 2.9, 0.01, wide * 2.9), Vector3(0, -long * y, 0)])
	return all

static func trunk(left: int) -> Array:
	var all := [[BONE, Vector3(0.016, 0.17, 0.016), Vector3(0, -0.11, 0.012)], [BONE, Vector3(0.125, 0.014, 0.014), Vector3(0, -0.08, 0)]]
	var many: int = [5, 9, 14, 20][left]
	for k in many:
		var a := k * 2.4
		var out := 0.014 + 0.022 * float(k % 3) / 2
		var long := 0.15 + 0.035 * sin(k * 1.9)
		all.append([STRAW[k % 4], Vector3(0.011, long, 0.011), Vector3(cos(a) * out, -0.055 - long / 2, sin(a) * out * 0.8), Vector3(sin(k * 1.3) * 0.08, 0, cos(k * 2.1) * 0.08)])
	for k in 5: # tufts, out of the collar
		all.append([STRAW[k % 4], Vector3(0.008, 0.045, 0.008), Vector3(cos(k * 1.3) * 0.022, -0.04, sin(k * 1.3) * 0.02), Vector3(sin(k) * 0.7, 0, cos(k) * 0.7)])
	for k in 3: # ribs
		all.append([BONE, Vector3(0.075 - k * 0.01, 0.009, 0.012), Vector3(0, -0.095 - k * 0.022, -0.036)])
	for y: float in [-0.055, -0.165]:
		all.append([TWINE, Vector3(0.078, 0.013, 0.07), Vector3(0, y, 0)])
	all.append([TWINE, Vector3(0.008, CORD, 0.008), Vector3(0, CORD / 2 + 0.05, 0.012)])
	return all

static func soak() -> Array:
	var all := []
	for k in 9:
		all.append(["6e0606", Vector3(0.03, 0.035 + 0.012 * (k % 3), 0.01), Vector3(sin(k * 2.2) * 0.028, -0.075 - k * 0.012, -0.041 + 0.08 * float(k % 3 == 2))])
	return all

# Sackcloth, two crosses of twine for eyes and a mouth that is sewn shut.
static func sack() -> Array:
	var all := [["6f6048", Vector3(0.09, 0.095, 0.08), Vector3.ZERO], ["5c4f3a", Vector3(0.075, 0.03, 0.07), Vector3(0, 0.055, 0)], [STRAW[0], Vector3(0.012, 0.05, 0.012), Vector3(0.012, 0.09, 0), Vector3(0, 0, 0.3)], [STRAW[2], Vector3(0.012, 0.06, 0.012), Vector3(-0.012, 0.09, 0), Vector3(0, 0, -0.35)]]
	for side: float in [-1, 1]:
		for turn: float in [-0.8, 0.8]:
			all.append(["120a08", Vector3(0.026, 0.007, 0.006), Vector3(side * 0.021, 0.012, -0.041), Vector3(0, 0, turn)])
	all.append(["120a08", Vector3(0.052, 0.005, 0.006), Vector3(0, -0.026, -0.041)])
	for k in 4:
		all.append(["120a08", Vector3(0.005, 0.017, 0.007), Vector3(-0.02 + k * 0.0135, -0.026, -0.041)])
	return all

func wears(number: int) -> void:
	if number == code:
		return
	code = number
	straw.mesh = Bodies.prop_mesh("doll%d" % (code & 3), trunk(code & 3))
	blood.visible = code >> 6 > 0
	blood.scale = Vector3(1, [0.4, 0.45, 0.75, 1.0][code >> 6], 1)
	for k in 4:
		limbs[k].visible = not has_lost(k)

func has_lost(k: int) -> bool:
	return code >> (2 + k) & 1

# The head of that enemy, in small, or sackcloth.
func shows_face(whose: int) -> void:
	if whose == face:
		return
	face = whose
	for old in head.get_children():
		old.free()
	model = null
	var each: int = Bodies.LOOKS + Bodies.GUISES.size()
	if face >= faces.size() * each:
		head.add_child(Bodies.prop("doll_sack", sack()))
		for side: float in [-1, 1] if face == GIANT else []:
			head.add_child(Arena.mesh_box(Vector3(0.02, 0.012, 0.01), Arena.glow(Color("ff3a2a"), 3), Vector3(side * 0.021, 0.012, -0.041)))
	else:
		var kind: String = faces[face / each]
		model = Arena.shown(Bodies.model(kind, face % each, "head").mesh, Arena.flesh)
		model.scale = Vector3.ONE * HEAD
		model.position.y = 0.012
		head.add_child(model)
		for spot: Vector3 in Bodies.model(kind, face % each, "head").get("eyes", []):
			var eye := Arena.mesh_box(Bodies.Faces.EYE * 0.9, Arena.glow(Color("ffd23a"), 0.9), spot)
			model.add_child(eye)
	for m: MeshInstance3D in head.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Arena.show_in_the_dark(self)

func _physics_process(delta: float) -> void:
	if steps.is_valid():
		steps.call(delta)

func _process(delta: float) -> void:
	if not flat:
		hangs(minf(delta, 0.05))

# The knot has moved, and everything else comes after the knot.
func hangs(delta: float) -> void:
	var knot := global_transform.orthonormalized()
	var front := knot.basis.z
	if at.is_empty() or at[0].distance_to(knot.origin) > 1.5: # new, or put somewhere else
		at = [knot.origin + Vector3.DOWN * (CORD + LONG)]
		for limb: Array in LIMBS:
			at.append(knot.origin + Vector3.DOWN * (CORD + 0.3))
		was = at.duplicate()
	for again in 3:
		var dt := delta / 3
		swings(0, knot.origin, CORD + LONG, Vector3.DOWN * heavy, dt)
		body.global_transform = upright(knot.origin, at[0], front)
		for k in 4:
			var limb: Array = LIMBS[k]
			swings(k + 1, body.global_transform * (limb[0] as Vector3), limb[1], body.global_basis * (limb[2] as Vector3).normalized() * 26, dt)
	for k in 4:
		var from: Vector3 = body.global_transform * (LIMBS[k][0] as Vector3)
		var down := (at[k + 1] - from).normalized()
		var side := down.cross(front).normalized()
		limbs[k].global_transform = Transform3D(Basis(side, -down, side.cross(-down)), from)

# A weight on a thread: gravity, a little air, and what the straw wants.
func swings(k: int, from: Vector3, long: float, wants: Vector3, dt: float) -> void:
	var speed := ((at[k] - was[k]) * exp(-dt * 3)).limit_length(0.2)
	was[k] = at[k]
	at[k] = from + (at[k] + speed + (Vector3.DOWN * 9.8 + wants) * dt * dt - from).normalized() * long

# The body's place: the neck a cord below the knot, and the face to where the knot looks.
static func upright(knot: Vector3, weight: Vector3, front: Vector3) -> Transform3D:
	var up := (knot - weight).normalized()
	var right := up.cross(front).normalized()
	return Transform3D(Basis(right, up, right.cross(up)), knot - up * (CORD + 0.05))

# Flat on the floor, and nothing swings.
func lies() -> void:
	flat = true
	body.position = Vector3(0, 0.12, 0)
	for k in 4:
		limbs[k].transform = Transform3D(Basis(Vector3.BACK, [-0.9, 0.9, -0.3, 0.3][k]), body.position + LIMBS[k][0])

func lost() -> int:
	return range(4).filter(has_lost).size()

func stuck(many: int) -> void:
	for k in 3:
		pins[k].visible = k < many

# Where the doll bleeds.
func heart() -> Vector3:
	return body.global_transform * Vector3(0, -0.11, -0.04)
