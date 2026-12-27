extends RefCounted
# Your left hand round the wrist of a friend who hangs from the edge (edge.gd). You lie over the stone with your head out over the street,
# and look right into the friend's face. Player and friend both still have a hand to shoot with, and a moment later the friend comes up, three times as fast as
# alone. However much the player hammers F meanwhile, the player holds on. Only if the player lets go of the key and then keeps F down for a whole second does
# the player's hand open, a little at a time, which the friend feels, and the player sees the friend fall. The friend will ask about that for years. The friend who hangs
# says where the hand is, and yours goes there.

const Arena := preload("res://game/arena.gd")
const FAR := 1.9 # metres from the player to where the friend went over
const OPENS := 1.0 # seconds the player has to keep F down until the player's hand opens: nobody does that in a panic, but everybody hammers F
const WARNS := 0.3 # and from when on the friend feels the hand open
const FLAT := Vector3(1, 0, 1)
const ANSWERS := 0.9 # seconds until the friend's machine has said that the friend knows. If not, the player has nothing in hand
const OUT := 0.2 # metres the player's eyes are further out than the friend's wrist
const UP := 0.62 # and higher
const FALLS := 1.5 # seconds the player looks after the friend when the player has let go

var me: CharacterBody3D
var arena: Node3D
var who: Node3D # a Mate
var id := 0
var t := 0.0
var sure := false # the friend knows that the player has the wrist
var done := false
var gone := -1.0 # seconds since the player let go of the friend
var meant := false # F has been up since the player took hold of the friend, so a player who keeps F down now means to let go,
var opens := 0.0 # and so many seconds you have
var out := Vector3.ZERO # which way the street is
var over := Vector3.ZERO # how far the player's head is from where the head would be if the player stood there
var looks := 0.6 # seconds the player's eyes still go to the friend's face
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
	out = ((from_friend() - who.global_position) * FLAT).normalized()
	var e: Dictionary = me.edge.find(who.global_position + Vector3.UP * 0.02, out, 1.2)
	if e:
		out = e.off
	hand = Transform3D(me.camera.global_basis, me.camera.global_transform * Vector3(-0.25, -0.3, -0.35))
	me.limbs.hold_on(where, "fist")
	me.body.speed += Vector3(0, -0.8, -1.2)
	arena.play("wrist_lock")
	arena.coop.net.tell("wrist", [id, 1])

func from_friend() -> Vector3:
	if low(): # far under the player: the player has the rope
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

# For holds.gd: something tore the player away from the friend, or the friend is up.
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

# F, kept down. The friend slides through the player's fist, and then the fist is open, and the player looks after the friend.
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
		arena.play("grip_opens")
		arena.coop.net.tell("wrist", [id, 5])
	if opens > WARNS:
		me.arms.speed += Vector3(randf_range(-0.4, 0.4), randf_range(-0.5, 0.2), 0) * opens
	if opens < OPENS:
		return
	arena.play("wrist_gone")
	arena.coop.net.tell("wrist", [id, 0])
	me.limbs.grips = false
	gone = 0.0
	looks = FALLS

func says() -> String:
	return "[F] Keep F down to let go of %s" % arena.coop.name_of(id) if gone < 0 else ""

# From the friend: 4 the friend knows, 3 the friend is on the way up, and that takes all of the player's strength.
func hears(what: int) -> void:
	sure = true
	if what == 3:
		me.body.speed += Vector3(0, 0.6, 2.6)
		me.neck.speed += Vector3(1.4, 0, 0.6)
		me.torso.speed.y += 1.5
		me.shake = maxf(me.shake, 0.4)
		arena.play("friend_heave")

# Sixty times a second, before the player moves: a step to the edge, and out over the edge.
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
	var there := from_friend() + out * OUT + Vector3.UP * UP + me.basis.x * 0.16
	over = over.lerp((there - me.position - Vector3.UP * me.EYES).limit_length(2.0), 1 - exp(-delta * 9))
	var shoulder: Vector3 = me.camera.global_transform * Vector3(-0.2, -0.2, 0.05)
	var fore := (from_friend() - shoulder).normalized()
	var slid := Vector3.DOWN * 0.2 if low() else who.body.arms[1][1].global_basis.z.normalized() as Vector3 * 0.13 # towards the end of what the player has of the friend
	hand = hand.interpolate_with(Transform3D(Basis.looking_at(fore, me.basis.x), from_friend() + slid * smoothstep(WARNS, OPENS, opens)), 1 - exp(-delta * 18))

func pose() -> void:
	me.head.position += me.basis.inverse() * over

# Every frame: the player's eyes go to the friend's face, and when the player has let go the eyes stay on the friend.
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
