extends RefCounted
# What the player sees of a ride (ride.gd): the brute's ear in the left fist, which stretches and tears strand by strand, the boots on the brute's ribs, and the same ear on the
# display. Strands are the whole grip: there is no bar.

const Arena := preload("res://game/arena.gd")
const EAR := Vector3(-0.155, 0.045, 0.03) # on the head, as the middle of the head sees the ear
const STRANDS := 7
const PULLS := 0.13 # metres the fist pulls the ear out
const FLAP := Vector3(0.034, 0.15, 0.1) # an ear, big enough to be an ear from the player's place, with the fist well out from the head

var ride: RefCounted
var me: CharacterBody3D
var beast: CharacterBody3D
var ear: MeshInstance3D # the flap between the head and the fist
var other: MeshInstance3D # the ear that nobody pulls at
var strands: Array[MeshInstance3D] = [] # what still holds the ear to the head
var left := STRANDS
var pull := Arena.Player.Spring.new(120, 9) # where the fist is, away from where the ear belongs, as the brute sees that place
var snapped := 9.0 # seconds since a strand went

func _init(from: RefCounted) -> void:
	ride = from
	me = ride.me
	beast = ride.beast
	var skin: Color = Arena.Enemy.Bodies.Tint.of_thing(Color(Arena.Enemy.Bodies.SKINS.brute))
	ear = Arena.mesh_box(FLAP, Arena.matte(skin.lerp(Color("b8564e"), 0.45)))
	other = Arena.mesh_box(FLAP * beast.size, Arena.matte(skin.lerp(Color("b8564e"), 0.3)))
	me.arena.game.add_child(ear)
	me.arena.game.add_child(other)
	for k in STRANDS:
		var s := Arena.mesh_box(Vector3(0.011, 1.0, 0.011), Arena.matte(Color("8a1014") if k % 2 else Color("c23a34")))
		strands.append(s)
		me.arena.game.add_child(s)

func goes() -> void:
	if ride.grip <= 0 and is_instance_valid(ear): # the ear came off, and flies with the player
		me.arena.toss(ear, ride.going * 0.6 + Vector3.UP * 5 + me.basis.x * randf_range(-2, 2), "plop")
	for m: Node3D in [ear, other] + strands:
		Arena.rid(m)
	ride = null # or ride and saddle keep each other for ever

func head() -> Vector3:
	return beast.pieces[1].mesh.global_position if is_instance_valid(beast) and beast.pieces.size() > 1 else me.camera.global_position

# Where the ear grows.
func root() -> Transform3D:
	var skull: Transform3D = beast.pieces[1].mesh.global_transform.orthonormalized()
	return Transform3D(skull.basis, skull * (EAR * beast.size))

# The left glove round the ear. A pulls the ear out and back, D pushes the head over.
func fist() -> Transform3D:
	if not is_instance_valid(beast):
		return me.limbs.held
	var at := grips()
	var into: Vector3 = (at - me.camera.global_position).normalized().lerp(-beast.global_basis.z, 0.4).normalized()
	return me.limbs.clenched(at, into)

func grips() -> Vector3:
	return root().origin + beast.global_basis * (Vector3(lerpf(-0.13, -0.08, beast.wild), 0.03, 0.05) + pull.at)

func show_at(delta: float) -> void:
	snapped += delta
	var worn: float = 1 - clampf(ride.grip, 0, 1)
	var low: float = beast.wild # at full speed the player hauls the ear up, where the player sees the fist
	pull.step(Vector3(ride.steer * 0.09 - PULLS * 0.45 * worn, 0.02 * worn + 0.13 * low, 0.05 - ride.steer * 0.05 + PULLS * 0.5 * worn), minf(delta, 0.05))
	var from := root()
	var hand := grips()
	var torn := smoothstep(0.35, 1.0, worn) * 0.075 # the ear comes away from the head
	var out := (hand - from.origin).normalized()
	var start := from.origin + out * torn
	var long := maxf(start.distance_to(hand), 0.03)
	var up: Vector3 = from.basis.y
	ear.global_transform = Transform3D(basis_along(out, up), start + out * long * 0.5)
	ear.scale = Vector3(1, 1, long / FLAP.z * 1.1)
	other.global_transform = from * Transform3D(Basis(Vector3.UP, 0.75 + 0.25 * sin(ride.since * 5) * low), Vector3(-2 * EAR.x + 0.03, 0.02, 0.03) * beast.size)
	for k in STRANDS:
		var s := strands[k]
		s.visible = k < left and torn > 0.004
		if s.visible:
			var spread: Vector3 = up * (k - STRANDS / 2.0 + 0.5) * 0.013 + from.basis.x * (0.006 if k % 2 else -0.006)
			var a := from.origin - out * 0.02 + spread * 1.2
			var b := start + spread
			s.global_transform = Transform3D(basis_along(b - a, up) * Basis(Vector3.RIGHT, PI / 2), (a + b) / 2)
			s.scale = Vector3(1, maxf(a.distance_to(b), 0.01), 1)

static func basis_along(way: Vector3, up: Vector3) -> Basis:
	way = way.normalized() if way.length() > 0.001 else Vector3.FORWARD
	return Basis.looking_at(way, up if absf(way.dot(up)) < 0.97 else Vector3.RIGHT)

# How much is left. Each strand that goes is a jerk, a sound and blood.
func tears(grip: float) -> void:
	var most := ceili(clampf(grip, 0, 1) * STRANDS)
	if most < left:
		snapped = 0.0
		pull.speed += Vector3(-1.2, 0.5, 1.0)
		var tears_out: Tween = me.arena.game.create_tween()
		for strand in range(left, most, -1):
			tears_out.tween_callback(me.arena.play.bind("ear_strand", null, 0.72 + 0.13 * (STRANDS - strand))).set_delay(0.055 if strand < left else 0.0)
		me.arena.spray(root().origin, (me.camera.global_position - root().origin).normalized() * 0.3 + Vector3.UP * 0.5, 0.45)
	left = most

func boots(feet: Array[Dictionary]) -> void:
	var chest: Transform3D = beast.pieces[0].node.global_transform if is_instance_valid(beast) and beast.parts.is_empty() else Transform3D(me.basis, me.position + Vector3.DOWN * 0.3)
	for i in 2:
		var side := 1.0 - i * 2
		var f: Dictionary = feet[i]
		f.was = f.at if f.at.distance_to(me.position) < 3 else chest * Vector3(side * 0.52, 0.16, 0.16)
		f.at = chest * Vector3(side * 0.52, 0.16 + 0.05 * sin(ride.since * 7 + i * 2), 0.16)
		f.down = false
		f.t = 1.0
		f.yaw = me.rotation.y - side * 0.5
		f.tip = 0.25

# The same ear on the display: a flap of flesh that hangs by the strands.
func paint(hud: CanvasLayer) -> void:
	if ride.how not in ["climbs", "rides"]:
		return
	var ink: CanvasItem = hud.ink
	var shakes := exp(-snapped * 7) * 9.0
	var at := Vector2(ink.size.x / 2 + randf_range(-shakes, shakes), ink.size.y - 74 + randf_range(-shakes, shakes))
	var low: bool = left < 3
	var flesh := Color("7a2a2c") if not low else Color("b01c18").lerp(Color("7a2a2c"), 0.5 + 0.5 * sin(hud.time * 14))
	hud.signs.takes("ear", Rect2(at.x - 92, at.y - 46, 190, 92))
	ink.draw_set_transform(at, 0.0, Vector2(1.3, 1.3))
	at = Vector2.ZERO
	ink.draw_colored_polygon(PackedVector2Array([at + Vector2(-70, -30), at + Vector2(-34, -26), at + Vector2(-26, -4), at + Vector2(-32, 26), at + Vector2(-68, 30)]), Color("3a1416"))
	var gap := 26.0 + 16.0 * (1 - clampf(ride.grip, 0, 1))
	for k in STRANDS:
		var y := lerpf(-22, 22, k / (STRANDS - 1.0))
		var from := at + Vector2(-30, y * 0.9)
		if k < left:
			ink.draw_line(from, at + Vector2(-30 + gap, y * 0.8), Color("e0584c") if k % 2 else Color("b8322c"), 3.5)
		else:
			ink.draw_line(from, from + Vector2(9, 5 + hash(k) % 5), Color("5a1414"), 3)
	var x := at.x - 30 + gap
	ink.draw_colored_polygon(PackedVector2Array([Vector2(x, at.y - 24), Vector2(x + 20, at.y - 34), Vector2(x + 42, at.y - 24), Vector2(x + 48, at.y - 2), Vector2(x + 34, at.y + 16), Vector2(x + 16, at.y + 32), Vector2(x, at.y + 22)]), flesh)
	ink.draw_polyline(PackedVector2Array([Vector2(x + 8, at.y - 16), Vector2(x + 26, at.y - 22), Vector2(x + 34, at.y - 6), Vector2(x + 20, at.y + 8), Vector2(x + 12, at.y + 2)]), Color("3a1012"), 4)
	ink.draw_set_transform(Vector2.ZERO)
