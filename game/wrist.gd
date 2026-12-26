extends RefCounted
# Your left hand round the wrist of a friend who hangs from the edge (edge.gd). You lie over the stone with your head out over the street,
# and look right into their face. Both of you still have a hand to shoot with, and a moment later they come up, three times as fast as
# alone. However much you hammer F meanwhile, you hold on. Only if you let go of the key and then keep it down for a whole second does
# your hand open, a little at a time, which they feel, and you see them fall. They'll ask you about that for years. The one who hangs
# says where the hand is, and yours goes there.

const Arena := preload("res://game/arena.gd")
const FAR := 1.9 # metres from you to where they went over
const OPENS := 1.0 # seconds you have to keep F down until your hand opens: nobody does that in a panic, but everybody hammers it
const WARNS := 0.3 # and from when on they feel it
const FLAT := Vector3(1, 0, 1)
const ANSWERS := 0.9 # seconds until they've said that they know. If not, you have nothing in your hand
const OUT := 0.2 # metres your eyes are further out than their wrist
const UP := 0.62 # and higher
const FALLS := 1.5 # seconds you look after them when you've let go

var me: CharacterBody3D
var arena: Node3D
var who: Node3D # a Mate
var id := 0
var t := 0.0
var sure := false # they know that you have them
var done := false
var gone := -1.0 # seconds since you let go of them
var meant := false # F has been up since you took hold of them, so when you keep it down now you mean it,
var opens := 0.0 # and so many seconds you have
var out := Vector3.ZERO # which way the street is
var over := Vector3.ZERO # how far your head is from where it would be if you stood there
var looks := 0.6 # seconds your eyes still go to their face
var hand := Transform3D()

func _init(player: CharacterBody3D, friend: Node3D, number: int) -> void:
	me = player
	arena = me.arena
	who = friend
	id = number
	if not me.holds.take("wrist", self):
		done = true
		return
	me.edge.helping = self
	out = ((theirs() - who.global_position) * FLAT).normalized()
	var e: Dictionary = me.edge.find(who.global_position + Vector3.UP * 0.02, out, 1.2)
	if e:
		out = e.off
	hand = Transform3D(me.camera.global_basis, me.camera.global_transform * Vector3(-0.25, -0.3, -0.35))
	me.limbs.hold_on(where, "fist")
	me.body.speed += Vector3(0, -0.8, -1.2)
	arena.play("cloth_grab", null, 0.85, 3)
	arena.coop.net.tell("wrist", [id, 1])

func theirs() -> Vector3:
	if low(): # far under you: it's the rope you have
		var down: Vector3 = (who.body.arms[1][1].global_position - who.global_position) * FLAT
		return who.global_position + down.normalized() * 0.75 + Vector3.UP * (1.15 + 0.1 * sin(t * 5))
	return who.body.arms[1][1].global_transform.orthonormalized() * Vector3(0, 0, me.limbs.FORE * 0.3)

func low() -> bool:
	return who.body.arms[1][1].global_position.y < me.position.y - 1.2

func still() -> bool:
	if done or not is_instance_valid(who):
		return false
	if gone >= 0:
		return gone < FALLS
	return who.visible and not who.down and (who.hanging or t < 0.5) and (who.global_position - me.position).length() < FAR + 1.2 and (sure or t < ANSWERS)

# For holds.gd: something tore you away from them, or they're up.
func let_go() -> void:
	ends(2)

func ends(what: int) -> void:
	if done:
		return
	done = true
	me.limbs.lets_go()
	me.holds.end("wrist")
	me.edge.helping = null
	me.edge.levels = 0.7
	if gone < 0 and is_instance_valid(who) and who.hanging:
		arena.coop.net.tell("wrist", [id, what])

# F, kept down. They slide through your fist, and then it's open, and you look after them.
func loosens(delta: float) -> void:
	if not Input.is_action_pressed("use"):
		meant = true
		opens = 0.0
		return
	if not meant:
		return
	var before := opens
	opens += delta
	if before < WARNS and opens >= WARNS:
		arena.play("cloth_grab", null, 0.7)
		arena.coop.net.tell("wrist", [id, 5])
	if opens > WARNS:
		me.arms.speed += Vector3(randf_range(-0.4, 0.4), randf_range(-0.5, 0.2), 0) * opens
	if opens < OPENS:
		return
	arena.play("slip", null, 0.8)
	arena.coop.net.tell("wrist", [id, 0])
	me.limbs.grips = false
	gone = 0.0
	looks = FALLS

func says() -> String:
	return "[F] Keep it down to let go of %s" % arena.coop.name_of(id) if gone < 0 else ""

# From them: 4 they know, 3 they're on their way up, and that takes all of you.
func hears(what: int) -> void:
	sure = true
	if what == 3:
		me.body.speed += Vector3(0, 0.6, 2.6)
		me.neck.speed += Vector3(1.4, 0, 0.6)
		me.torso.speed.y += 1.5
		me.shake = maxf(me.shake, 0.4)
		arena.play("lift_mate", null, 1.0, 3)
		arena.play("effort", null, 0.9, 3)

# Sixty times a second, before you move: a step to the edge, and out over it.
func step(delta: float) -> void:
	t += delta
	if gone >= 0:
		gone += delta
		me.limbs.grips = false # open
		hand.origin += Vector3.DOWN * 0.05 * delta
		return
	loosens(delta)
	if gone >= 0:
		return
	var to: Vector3 = (who.global_position - me.position) * FLAT
	if to.length() > 0.2:
		me.move_and_collide(to.normalized() * minf(to.length() - 0.2, 2.6 * delta))
	var there := theirs() + out * OUT + Vector3.UP * UP + me.basis.x * 0.16
	over = over.lerp((there - me.position - Vector3.UP * me.EYES).limit_length(2.0), 1 - exp(-delta * 9))
	var shoulder: Vector3 = me.camera.global_transform * Vector3(-0.2, -0.2, 0.05)
	var fore := (theirs() - shoulder).normalized()
	var slid := Vector3.DOWN * 0.2 if low() else who.body.arms[1][1].global_basis.z.normalized() as Vector3 * 0.13 # towards the end of what you have of them
	hand = hand.interpolate_with(Transform3D(Basis.looking_at(fore, me.basis.x), theirs() + slid * smoothstep(WARNS, OPENS, opens)), 1 - exp(-delta * 18))

func pose() -> void:
	me.head.position += me.basis.inverse() * over

# Every frame: your eyes go to their face, and when you've let go they stay on it.
func show(delta: float) -> void:
	looks -= delta
	if looks <= 0 or not is_instance_valid(who) or gone > 1.3:
		return
	var to: Vector3 = who.parts[-1].global_position - me.camera.global_position
	var much := 1 - exp(-delta * 9)
	var flat := to * FLAT
	if flat.length() > 0.15:
		me.rotate_y(angle_difference(me.rotation.y, atan2(-to.x, -to.z)) * much)
	me.camera.rotation.x = clampf(lerpf(me.camera.rotation.x, atan2(to.y, flat.length()) - 0.04, much), -1.5, 1.5)

func where() -> Transform3D:
	return hand

# On your belly over the stone, with your legs out behind you.
func hips() -> Vector3:
	return me.camera.global_position - out * 0.62 + Vector3.DOWN * 0.42

func lies(feet: Array[Dictionary]) -> void:
	for i in 2:
		var f := feet[i]
		f.was = f.at
		f.at = hips() - out * 0.72 + out.cross(Vector3.UP) * (0.13 if i else -0.13) + Vector3.DOWN * 0.28
		f.down = false
		f.t = 1.0
		f.from = f.at - me.position
		f.tip = lerpf(f.tip, -1.1, 0.2)
		f.yaw = me.limbs.facing
