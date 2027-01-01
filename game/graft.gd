extends RefCounted
# A brute's arm. The player shoots the arm off, kicks the arm up off the floor, and shoves a hand into the open end of the arm until the hand sits in that big dead
# hand. The arm is the very arm that came off, block for block, with the player's holes in the arm, and how strong the arm is, is how much of the arm is left. V is that
# arm: a haymaker with all of the player's weight behind the fist, or V kept down, and the player jumps and brings the arm down on all enemies around. There's no clock.
# Every blow knocks blocks off the arm, meat first, until the player is swinging a bone, and the bone breaks off in an enemy's face. Keep F down and the player
# pulls the hand out of the arm again. A brute's arm is the only arm that goes on (the user). All other arms are only clubs to beat enemies
# with: club.gd does the clubs.
#
# The arm the player has on is `graft` in player.gd. Loose arms know what kind of arm the loose arm is (`tag`), F takes hold of a loose arm (grabs.gd), and `dress` lays both
# pieces over the player's left arm after limbs.gd has put the left arm where the left arm belongs. So whatever else wants the left hand (holds.gd) has the left hand, and
# the graft is only what the arm looks like then: the big fist is where the player's fist is. When nothing wants the left hand, the big arm moves alone, late, because the big arm is heavy
# (`flow`), and the big arm is longer: the player's hand ends in the big elbow. The player never sees where the big arm begins, because the start is behind the player's eyes.

const Arena := preload("res://game/arena.gd")
const Gore := preload("res://game/gore.gd")
const Bodies := preload("res://game/bodies.gd")
const Tint := preload("res://game/tint.gd")
const Limbs := preload("res://game/limbs.gd")
const Club := preload("res://game/club.gd")
const Wounds := preload("res://game/wounds.gd")
const Ragdoll := preload("res://game/ragdoll.gd")
const Nails := preload("res://game/nails.gd")
# Whose arms go on. blows: how many blows a whole arm lasts. big: times as big as on the owner. hurts: a blow, times toughness. stiff: how fast the arm
# goes where the player wants the arm, and damp: how little the arm swings after that.
const WAYS := {
	brute = {blows = 12, big = 0.98, hurts = 320, stiff = 70, damp = 9.5},
}
const RAGS := 0.3 # with less of the arm left than this the arm is no use to any player
const MOST := 8 # that lie there for that long
const LIES := 45.0 # seconds an arm worth taking lies there. Every other arm is gone after 10
const HEARS := 14.0 # metres from which the arm comes to the player. From floor 3 on the arm gives up after a while and goes to the grave with the other limbs (rest.gd)
const CALLS := 13.0 # and until the player has put an arm on, an arrow shows where the arm is
const FLAT := Vector3(1, 0, 1)
const GLOVE := 0.1 # how far your fist is past your wrist
# Putting the arm on, in seconds: the player's boot kicks the arm up, the arm hangs before the player's eyes, the hand goes in with a jerk as far as the wrist, and with a
# second shove all the way. The big hand twitches, closes, and is yours.
const STEPS := {kick = 0.03, up = 0.07, caught = 0.27, first = [0.33, 0.41], second = [0.61, 0.69], twitches = 0.77, closes = [0.91, 1.07], done = 1.18}
const DEEP := [-0.14, 0.17, 0.72] # metres the player's fist is in the arm: before the shoves, after the first shove and after the second
const SHOVES := [[Vector3(-0.38, -0.23, -0.38), Vector3(0.6, -0.5, -0.8)], [Vector3(-0.08, -0.19, -0.46), Vector3(0.74, -0.35, -0.6)], [Vector3(-0.14, -0.2, -0.5), Vector3(0.6, 0.12, -0.8)]] # where the player's wrist is meanwhile, and where the forearm points
const ACROSS := Vector3(-1, -0.15, 0.4) # and the player's elbow is out there, so that the player sees the hand go in from the side
const LIES_ACROSS := Vector3(0.72, 0.02, -0.69) # the big arm hangs across the player's view until the hand is all the way in
const OPEN := [0.62, 0.8, 0.74, 0.5] # how far each of the dead fingers hangs open, 1 is straight
const REST := [Vector3(-0.43, -0.52, -0.42), Vector3(0.02, 0.62, -0.78)]
const CARRIED := [Vector3(-0.44, -0.6, -0.36), Vector3(0.2, 0.1, -0.97)] # no enemy about: low, but the player knows the arm is there
const ROOT := Vector3(-0.36, -0.44, 0.22) # where the arm begins, as the player's eyes see the arm: behind the eyes
const HANGS := Vector3(-0.3, -0.84, 0.04) # out of your way, while you aim or run
const CRADLE := [Vector3(-0.2, -0.36, -0.4), Vector3(0.7, 0.16, -0.7)] # under the gun, while the player reloads the gun
# Each blow: when, where the player's wrist is, and where the big forearm points, as the player's eyes see the arm.
const WINDS := [[0.0, Vector3(-0.42, -0.36, -0.28), Vector3(-0.4, 0.3, -0.8)], [0.17, Vector3(-0.52, -0.2, 0.02), Vector3(-0.85, 0.3, 0.42)]]
const HAYMAKER := [[0.0, Vector3(-0.52, -0.3, 0.0), Vector3(-0.5, 0.3, 0.8)], [0.1, Vector3(-0.42, -0.2, -0.5), Vector3(0.66, 0.03, -0.75)], [0.27, Vector3(-0.2, -0.45, -0.45), Vector3(0.95, -0.2, -0.35)], [0.42, Vector3(-0.32, -0.66, -0.34), Vector3(0.6, -0.5, -0.6)]]
# A hook, from behind the player's shoulder: when, where the big elbow is, which way the forearm points from there, and which way the upper arm goes
# back. At MEETS the knuckles are wherever the face is. The whole arm comes in from the left, so nothing is in front of what the player hits.
const HOOK := [[-0.17, Vector3(-0.5, -0.5, -0.3), Vector3(-0.2, 0.5, -0.8), Vector3(-0.1, -0.6, 0.8)], [-0.07, Vector3(-0.8, -0.3, 0.0), Vector3(-0.5, 0.3, 0.8), Vector3(0.6, -0.3, 0.7)], [0.0, Vector3(-0.84, -0.24, 0.0), Vector3(-0.45, 0.25, 0.85), Vector3(0.6, -0.2, 0.7)],
	[0.055, Vector3(-0.9, -0.16, -0.4), Vector3(0.1, 0.06, -1), Vector3(-0.2, -0.3, 0.9)], [0.1, Vector3(-0.44, -0.12, -0.75), Vector3(0.62, 0.15, -0.77), Vector3(-0.8, -0.42, 0.42)], [0.16, Vector3(-0.4, -0.13, -0.78), Vector3(0.67, 0.13, -0.73), Vector3(-0.8, -0.42, 0.42)],
	[0.26, Vector3(-0.2, -0.38, -0.6), Vector3(0.96, -0.15, -0.25), Vector3(-0.85, -0.45, 0.3)], [0.42, Vector3(-0.36, -0.85, -0.36), Vector3(0.6, -0.5, -0.6), Vector3(-0.5, -0.6, 0.6)]]
const OVERHEAD := [Vector3(-0.68, -0.06, -0.72), Vector3(0.3, 0.92, -0.2), Vector3(-0.6, -0.75, 0.3)] # the same for your fist in the air
const DOWN := [Vector3(-0.18, -0.42, -0.62), Vector3(0.12, -0.62, -0.78), Vector3(-0.5, -0.6, 0.62)] # and in the floor
const RAISED := [[0.0, Vector3(-0.52, -0.2, -0.1), Vector3(-0.3, 0.9, 0.2)], [0.16, Vector3(-0.42, 0.02, -0.5), Vector3(0.14, 0.95, -0.3)], [0.5, Vector3(-0.42, 0.08, -0.46), Vector3(0.1, 0.95, -0.12)]]
const POUND := [[0.0, Vector3(-0.1, -0.36, -0.55), Vector3(0.1, -0.62, -0.78)], [0.34, Vector3(-0.12, -0.46, -0.5), Vector3(0.1, -0.7, -0.7)]]
const POSES := {winds = WINDS, haymaker = HAYMAKER, raised = RAISED, pound = POUND}
const OVER := {haymaker = 0.62, pound = 0.75} # and when you can hit again
const MEETS := 0.1 # seconds until your knuckles are in a face
const STAYS := 0.075 # and how long the knuckles stay there before the enemy flies
const HOLDS_BACK := [0.17, 0.27] # seconds: let go of V before the second number and the blow is a haymaker, or the player jumps
const REACH := 3.3
const LEAP := 6.4 # metres a second, up
const AROUND := 4.2 # metres the ground shakes, from a jump. From further up the ground shakes further
const JUMPS := 1.15 # metres that is
const COSTS := 0.15 # of the player's breath. Without any breath the blow is half as strong, and slow
const PULLS := 0.5 # seconds to pull the player's hand out of the arm again
const SQUEEZES := 0.24
const CROSSES := 0.42 # seconds the right arm takes to the left when the left arm is gone
const SLAM := {hard = 1.7, costs = 0.12} # both fists together, times as hard as one fist, and breath on top
const TEACHES := 3 # blows that met an enemy, until the game stops telling the player about V
const POUNDS := 2 # and about keeping V down

var me: CharacterBody3D
var arena: Node3D
var arm := {} # what you have: kind, i, who, size, upper and lower (pieces for gore.gd), meat (blocks still to go)
var how := "" # taking the arm, on, or nothing
var t := 0.0 # since that began
var deep := 0.0 # metres the player's fist is past the big elbow. Below 0 the fist isn't that far in yet
var fingers: Array[MeshInstance3D] = [] # of the big hand, until the big hand is closed
var was_health := 0
var began: Array[Transform3D] = [] # where both pieces lay
var blow := "" # what your arm is in the middle of, one of POSES
var since := 9.0 # and since when
var since_was := 9.0
var asked := false # V, a little too early
var hand := Arena.Player.Spring.new(150, 17) # where the player's wrist is, as the player's eyes see the wrist
var points := Arena.Player.Spring.new(70, 9) # and where the big forearm points
var up := 0.0 # 0 hanging at your side, 0.5 carried low, 1 in front of you
var wakes := 0.0 # seconds the arm stays up
var small := 1.0 # and a smaller arm when both the player's hands are busy right before the eyes
var bent := 0.0 # 0: longer than the player's arm, with the player's hand in the big elbow. 1: the big fist is where the player's fist is
var look: Node3D # both pieces, in the world
var next_twitch := 2.0
var mood := "" # what the arm does alone when the fight is quiet: points, or feels
var mood_for := 0.0
var next_mood := 5.0
var kin: Node3D # the zombie that the arm means
var dragged := 0.0 # metres, since the arm last left blood on the floor
var knocks := 0.0 # when you may hear that again
var wet := 0.0 # how many marks there's still blood for
var scrapes := 0.0
var squeezing := -1.0 # seconds since your fist began to close round a throat
var clock := randf() * 9
var tip := Vector3.ZERO
var braced := 0.0 # how far the player's gun lies on the arm, for a reload
var prey: Variant = null # the enemy the player is about to hit
var stuck := 0.0 # seconds the player's knuckles still are in the enemy's face
var met := false
var broke := false # that blow has gone through something already
var tired := false # the player had no breath for the blow
var top := 0.0 # how high up the player has been, before the arm comes down
var pull_sound: Node
var pulling := 0.0 # seconds that you've been pulling your hand out

# The left arm, or with TWO ARMS of the dead tree the right arm (`me.graft2`), which is the left arm in a mirror: every pose here is written down for the left arm, and `flip` turns the pose over.
var side := -1.0
var nr := 1 # of the player's own arm, in limbs.gd
var flip := Basis()
var hold := "graft" # in holds.gd, with the arm on,
var putting := "stump" # and while the player puts the arm on
var glove: Node3D # the player's right fist, in there
var paired := false # both fists come down together
var crossed_at := 9.0 # seconds since the arm went over from the right to the left
var crosses: Array[Transform3D] = [] # from where, as the player's eyes saw both pieces

func _init(player: CharacterBody3D, on := -1.0) -> void:
	me = player
	if on > 0:
		side = on
		nr = 0
		flip = Basis.from_scale(Vector3(-1, 1, 1))
		hold = "graft_right"
		putting = "stump_right"

# The player's eyes, and for the right arm the eyes in the mirror.
func view() -> Transform3D:
	return me.camera.global_transform * Transform3D(flip, Vector3.ZERO)

# A turn in the mirror: nodding stays, and the rest goes the other way.
func turned(by: Vector3) -> Vector3:
	return by * Vector3(1, -side, -side)

func grips() -> void:
	if side < 0:
		me.limbs.hold_on(palm, "fist")

# --- Loose arms ---

# This arm has just come off an enemy. with: the pieces that hang together there, from the top.
static func tag(b: RigidBody3D, e: Node3D, i: int, with: Array) -> void:
	if not b or i < 2 or with.size() < 2 or not e.is_arm(i) or i in [8, 10, 13, 14] or not with[0].has("what") or not with[1].has("what"):
		return
	if e.tag and b.get_tree().get_nodes_in_group("arms").any(func(o: Node) -> bool: return o.get_meta("arm").who == e.tag and o.get_meta("arm").i == i): # a friend has said so already
		return
	var limb := {kind = e.kind, who = e.tag, i = i, size = e.size, does = does_of(e.kind), upper = copy(with[0]), lower = copy(with[1])}
	if limb.does == "fist" and share(limb) < RAGS or limb.does == "":
		return
	lie_there(e.arena, b, limb)

# What the arm is good for: to put on, to beat enemies with, or nothing.
static func does_of(kind: String) -> String:
	return "fist" if kind in WAYS else "club" if Club.fits(kind) else ""

static func lie_there(where: Node3D, b: RigidBody3D, limb: Dictionary) -> void:
	b.set_meta("arm", limb)
	b.set_meta("fore", b.get_child(1).get_child(-1)) # before anything else hangs on the arm
	b.add_to_group("arms")
	if limb.does == "club":
		return
	var all := b.get_tree().get_nodes_in_group("arms").filter(func(o: Node) -> bool: return o.has_meta("worth"))
	if all.size() >= MOST: # the one that has been there longest is as good as any other bit now
		all[0].remove_meta("worth")
		all[0].remove_from_group("arms")
		if not all[0].has_meta("stray"):
			all[0].create_tween().tween_callback(all[0].queue_free).set_delay(4.0)
	b.set_meta("worth", true) # nothing else pushes the arm out (gib_body in arena.gd)
	var life: Variant = b.get_meta("life") if b.has_meta("life") else null
	if life is Tween:
		life.kill()
		life = b.create_tween() # rest.gd ends that tween, if the arm is to go to the grave when the player doesn't want the arm
		life.tween_callback(b.queue_free).set_delay(LIES)
		b.set_meta("life", life)
	var lives := Loose.new()
	lives.arena = where
	b.add_child(lives)

# What an arm that lies there is now: shots have made holes in crawling arms (rest.gd).
static func look_of(b: Node3D) -> Dictionary:
	var limb: Dictionary = b.get_meta("arm")
	if b.has_meta("stray") and b.get_meta("stray").bones.size() > 1:
		for k in 2:
			var cells: PackedByteArray = b.get_meta("stray").bones[k].get("cells", PackedByteArray())
			var piece: Dictionary = limb[["upper", "lower"][k]]
			if cells.size() == piece.cells.size():
				piece.cells = cells.duplicate()
	return limb

static func copy(piece: Dictionary) -> Dictionary:
	var twin := {}
	for key: String in ["what", "size", "dims", "solid", "paint", "root", "full", "stuff"]:
		if piece.has(key):
			twin[key] = piece[key]
	twin.paint = piece.paint.duplicate() # the paint gets blood on
	twin.cells = piece.get("cells", piece.solid).duplicate()
	twin.cuts = piece.get("cuts", []).duplicate()
	return twin

# How much of the arm there is, 0-1. The fist counts for more than where the player's hand goes in.
static func share(limb: Dictionary) -> float:
	return (limb.lower.cells.count(1) * 2.0 / limb.lower.full + limb.upper.cells.count(1) * 1.0 / limb.upper.full) / 3

static func part_of(piece: Dictionary) -> float:
	return float(piece.cells.count(1)) / maxi(piece.full, 1)

static func way_of(limb: Dictionary) -> Dictionary:
	return WAYS[limb.kind]

# An arm that lies there hasn't understood yet. The arm gropes about, and comes when the arm hears the player: turns the hand to the player, takes hold of the
# floor and hauls along, with the blood still inside pumping out behind.
class Loose extends Node:
	var arena: Node3D
	var next := 0.7
	var bend := Arena.Player.Spring.new(60, 5)
	var t := 0.0
	var fore: Node3D
	var rest := Transform3D()
	var hinge := Vector3.ZERO
	var hops := 0
	var lands := false
	var shape: CollisionShape3D

	func _physics_process(delta: float) -> void:
		var b: RigidBody3D = get_parent()
		t += delta
		if b.position.y < Arena.floor_y(arena.wave) - 12: # the arm fell off the tower
			b.remove_from_group("arms")
			b.queue_free()
			return
		if not b.has_meta("worth") or b.has_meta("stray") and not b.get_meta("stray").is_yours(): # the arm is off to the grave, or a hand or a zombie has hold of the arm
			if shape:
				shape.queue_free()
				shape = null
			fore = null
			return
		if not fore:
			var m := b.get_child(1)
			if m.get_child_count() == 0:
				set_physics_process(false)
				return
			fore = b.get_meta("fore")
			rest = fore.transform
			var lower: Dictionary = b.get_meta("arm").lower
			hinge = Vector3(0, lower.size.y / 2, 0)
			shape = Arena.box_shape(lower.size * m.scale * 0.8) # or the arm would lie in the floor
			b.add_child(shape)
			shape.transform = m.transform.orthonormalized() * Transform3D(rest.basis.orthonormalized(), rest.origin * m.scale)
		next -= delta
		var slow := b.linear_velocity.length() < 1.2
		if lands and slow:
			lands = false
			arena.play("loose_hand", b.position, randf_range(0.93, 1.08))
			if hops % 2 == 0:
				arena.apart = true # friends see an arm on the friend's own screen
				arena.spray(shoulder(b), Vector3.UP * 0.8 - palm(b), 0.4)
				arena.apart = false
		if next <= 0:
			next = randf_range(0.4, 0.75) * (1 + t * 0.03) if randf() > 0.12 else randf_range(1.0, 1.7) # and then the arm listens
			bend.speed.x += randf_range(9, 17)
			if slow:
				hauls(b)
		bend.step(Vector3(0.1, 0, 0), delta)
		fore.transform = rest * Transform3D(Basis(Vector3.RIGHT, clampf(bend.at.x, -0.3, 1.5)), Vector3.ZERO).translated_local(-hinge).translated(hinge)

	# Which way the arm's hand points, across the floor.
	func palm(b: RigidBody3D) -> Vector3:
		return (-b.get_child(1).global_basis.y * FLAT).normalized()

	func shoulder(b: RigidBody3D) -> Vector3:
		return b.get_child(1).global_transform * Vector3(0, hinge.y, 0)

	func hauls(b: RigidBody3D) -> void:
		var to := Vector3.ZERO
		for who: Node3D in [arena.player] + (arena.coop.mates.values() if arena.coop else []):
			var way: Vector3 = who.position - b.position
			if absf(way.y) < 1.6 and way.length() < HEARS and (to == Vector3.ZERO or way.length() < to.length()):
				to = way
		if arena.player.last.lies() and to and (to * FLAT).length() < 2.4: # enemies are dragging the player: on the player's lap the arm would be between the player and the enemies
			to = -to
		if to == Vector3.ZERO or (to * FLAT).length() < 1.3 and not arena.player.last.lies(): # the arm has the player, or no player is there
			b.apply_impulse(Vector3(randfn(0, 0.4), randf_range(0.6, 1.3), randfn(0, 0.4)) * b.mass, Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)))
			return
		var way := (to * FLAT).normalized()
		b.angular_velocity = Vector3.UP * clampf(palm(b).signed_angle_to(way, Vector3.UP) * 3.6, -7, 7)
		if arena.is_roof(b.position + way * 0.7): # the arm doesn't fall off the tower for the player
			b.linear_velocity = way * randf_range(1.5, 2.3) + Vector3.UP * randf_range(1.0, 1.5)
			hops += 1
			lands = true

static func fore_of(b: Node3D) -> Node3D:
	return b.get_meta("fore")

# --- For grabs.gd ---

func worn() -> bool:
	return how == "on"

# Whether something else moves your hand. For holds.gd's tests, like a throat.
var over: bool:
	get: return not own()

func lying(clubs: bool) -> Array:
	return me.get_tree().get_nodes_in_group("arms").filter(func(b: RigidBody3D) -> bool: return b.is_inside_tree() and not b.is_queued_for_deletion() and b.visible and not (b.has_meta("stray") and b.get_meta("stray").mood in ["sinks", "burnt", "floats", "borrowed"]) \
		and absf(b.global_position.y - me.position.y) < 1.5 and (b.get_meta("arm").does == "club") == clubs)

# How far from the middle of the player's view the arm lies, in radians.
func beside(b: Node3D) -> float:
	return (-me.camera.global_basis.z).angle_to(b.global_position - me.camera.global_position)

# The one you'd put on now.
func finds(near: float, ahead: float) -> Node3D:
	return null if "taking" in [how, me.graft2.how] or not me.fall.armed() or blow != "" or me.graft2.blow != "" else me.grabs.closest(lying(false), near, ahead)

# An arm to beat enemies with. Only if the player looks right at the arm: such arms lie about everywhere.
func finds_club(near: float, ahead: float) -> Node3D:
	return null if how != "" or me.holds.has("axe") or me.holds.has("staff") or me.holds.has("doll") or not me.fall.armed() else me.grabs.closest(lying(true).filter(func(b: Node3D) -> bool: return beside(b) < 0.36), near, ahead)

func prompt(_b: Node3D) -> String:
	return "[F] Shove the other hand into this arm" if next() == me.graft2 and me.graft2.how == "" else "[F] Put this one on instead" if how == "on" else "[F] Shove your hand into the brute's"

# What the player left of the arm, and how to do better.
func quality(b: Node3D) -> Array[String]:
	var limb := look_of(b)
	var hand := part_of(limb.lower)
	if hand > 0.93:
		return ["clean off at the shoulder" if part_of(limb.upper) > 0.3 else "not much of a shoulder, but the fist is whole"]
	return ["you shot holes in the fist. Aim for the shoulder" if hand > 0.6 else "you've left little of the fist. Aim for the shoulder"]

# Until the player has put an arm on once, the player is shown where an arm lies.
func points_out() -> Node3D:
	if how != "" or not arena or arena.over or arena.hud.learnt("put on") > 0:
		return null
	return me.grabs.closest(lying(false), CALLS, -1.0)

func takes_club(b: RigidBody3D) -> void:
	var limb := look_of(b)
	var left := share(limb)
	var worn := 0 if left > 0.75 else 1 if left > 0.5 else 2
	var club := Club.new(me, "arm%d" % int(limb.i == 5), Club.code_for(limb.upper.what[0], limb.upper.what[1], int(limb.i == 5)) + worn, b.get_child(1).global_transform.orthonormalized())
	if club.over:
		return
	arena.play("cloth_grab", null, 1.1)
	off_the_floor(b)

# The arm is the player's now, for all players.
func off_the_floor(b: RigidBody3D) -> void:
	var limb: Dictionary = b.get_meta("arm")
	b.remove_from_group("arms")
	b.remove_from_group("gibs")
	b.queue_free()
	if arena.coop:
		arena.coop.net.tell("arm", [limb.who, limb.i])

func takes(b: RigidBody3D) -> void:
	if not me.holds.free_for(putting):
		return
	var limb := look_of(b)
	var m: Node3D = b.get_child(1)
	var fore := fore_of(b)
	if arm:
		falls_off(me.basis * flip * Vector3(-1.6, 1.5, -0.6) + me.velocity)
	me.holds.take(putting, self)
	if me.axe: # the axe stays in the player's belt until the player asks for the axe
		me.axe.wanted = false
	arm = limb.duplicate()
	began.clear()
	began.append(m.global_transform)
	began.append(fore.global_transform)
	var at_once: Array = [m.mesh, fore.mesh]
	off_the_floor(b)
	how = "taking"
	t = 0.0
	blow = ""
	since = 9.0
	asked = false
	was_health = me.health
	bent = 0.0
	up = 1.0
	hand.at = Vector3(-0.4, -0.6, -0.2)
	hand.speed = Vector3.ZERO
	points.at = Vector3(0, 0.1, -1)
	points.speed = Vector3.ZERO
	butcher()
	look = built(arm, at_once, true)
	opens()
	arena.game.add_child(look)
	look.hide()
	grips()
	me.reloading = 0
	me.draw = 0
	me.limbs.booted = 0.0
	tells()

# Which blocks go first: the outside, and what's furthest from you. The bone down the middle stays.
func butcher() -> void:
	var way := way_of(arm)
	var full := 0
	arm.meat = []
	for name: String in ["lower", "upper"]:
		var piece: Dictionary = arm[name]
		var g := Gore.grid(piece.dims)
		var keys := {}
		for i: int in piece.cells.size():
			if g.core[i]:
				continue
			full += piece.solid[i]
			if piece.cells[i]:
				var mid: Vector3 = g.mid[i]
				keys[i] = Vector2(mid.x, mid.z).length() * 1.6 - mid.y * (0.5 if name == "lower" else -0.2) + randf() * 0.7
		var order := keys.keys()
		order.sort_custom(func(a: int, b: int) -> bool: return keys[a] < keys[b])
		arm.meat.append(order) # the last one goes first
	for i: int in arm.upper.cells.size(): # the arm is a mess where the arm came off, and the blood has run down from there
		var at: Vector3i = Gore.grid(arm.upper.dims).at[i]
		var runs: float = [0.12, 0.2, 0.32, 0.55, 0.9][clampi(at.y + 5 - arm.upper.dims.y, 0, 4)]
		if randf() < runs:
			arm.upper.paint[i] = Tint.dim(Tint.wet("5e0c0a"), randf_range(0.7, 1.35))
	arm.each = maxi(ceili(full / float(way.blows - 2)), 1)
	arm.whole = [maxi(arm.lower.full, 1), maxi(arm.upper.full, 1)]
	arm.bone = 0 # blows the arm has taken with no meat left on the bone

func meat() -> int:
	return arm.meat[0].size() + arm.meat[1].size()

# How hard the arm hits, 0-1. The fist counts most.
func strength() -> float:
	return lerpf(0.45, 1.0, clampf((0.75 * arm.meat[0].size() / arm.whole[0] + 0.25 * arm.meat[1].size() / arm.whole[1]) * 1.25, 0, 1))

# --- What the arm looks like ---

# Both pieces of the arm: "upper" and "lower", which dress puts in place. at_once: meshes that are there already.
# open: without the part of the fist that closes, which opens() hangs on the piece.
static func built(limb: Dictionary, at_once := [null, null], open := false) -> Node3D:
	var root := Node3D.new()
	for k in 2:
		var piece: Dictionary = limb[["upper", "lower"][k]]
		var m := MeshInstance3D.new()
		m.top_level = true
		m.material_override = Arena.flesh
		m.mesh = at_once[k]
		root.add_child(m)
		piece.mesh = m
		Gore.dress(m, piece, only(piece, func(c: Vector3i) -> bool: return c.y > 1) if open and k else piece.cells)
	return root

static func only(piece: Dictionary, which: Callable) -> PackedByteArray:
	var cells: PackedByteArray = piece.cells.duplicate()
	var at: Array = Gore.grid(piece.dims).at
	for i in cells.size():
		if not which.call(at[i]):
			cells[i] = 0
	return cells

# The big dead hand hangs open. The fingers are the very blocks the fist is made of, folded out, so when the fingers close the hand is the fist again.
func opens() -> void:
	fingers.clear()
	for x: int in arm.lower.dims.x:
		var f := MeshInstance3D.new()
		f.material_override = Arena.flesh
		arm.lower.mesh.add_child(f)
		Gore.dress(f, arm.lower, only(arm.lower, func(c: Vector3i) -> bool: return c.y < 2 and c.x == x))
		fingers.append(f)

func curl(at: float) -> void:
	var thick: float = arm.lower.size.y / arm.lower.dims.y * 2
	var knuckle := Vector3(0, thick - arm.lower.size.y / 2, -arm.lower.size.z / 2)
	for k in fingers.size():
		var shut: float = smoothstep(STEPS.closes[0] + k * 0.03, STEPS.closes[1] - 0.09 + k * 0.03, at)
		var jerks := 0.0
		for n in 3:
			var since_twitch: float = at - STEPS.twitches - n * 0.05 - (k * 7 + n * 5) % 4 * 0.012
			if since_twitch > 0:
				jerks += sin(minf(since_twitch / 0.09, 1) * PI) * [0.5, -0.34, 0.42][n]
		var turn := clampf(OPEN[k] - jerks, 0, 1) * (1 - shut) * PI / 2
		fingers[k].transform = Transform3D(Basis(Vector3.RIGHT, turn), knuckle + Vector3(0, 0, thick * sin(turn))) * Transform3D(Basis(), -knuckle)

# Along this line, with the top towards the player's shoulder and the front up.
static func along(from: Vector3, to: Vector3, right: Vector3, big: float) -> Transform3D:
	var y := (from - to).normalized()
	var x := right - y * right.dot(y)
	x = x.normalized() if x.length() > 0.05 else y.cross(Vector3.UP).normalized()
	return Transform3D(Basis(x, y, x.cross(y)).scaled_local(Vector3.ONE * big), (from + to) / 2)

# The upper piece, from there to there. The upper piece is meat, so the piece stretches a little.
func sleeve(from: Vector3, to: Vector3, right: Vector3, big: float) -> Transform3D:
	var t := along(from, to, right, big)
	var fill := clampf(from.distance_to(to) / (arm.upper.size.y * big), 0.8, 1.7)
	return Transform3D(t.basis.scaled_local(Vector3(1, fill, 1)), to + (from - to).normalized() * arm.upper.size.y * big * fill / 2)

# Every frame, once the player's arms are where the arms belong (limbs.gd).
func dress() -> void:
	if not look:
		return
	look.visible = how != "" and me.suit == null and me.limbs.arms[nr][1].visible
	for name: String in ["upper", "lower"]:
		arm[name].mesh.visible = look.visible
	if not look.visible:
		return
	var eyes: Transform3D = view()
	var big: float = arm.size * way_of(arm).big
	var fore: Node3D = me.limbs.arms[nr][1]
	var elbow: Vector3 = fore.global_transform * Vector3(0, 0, -Limbs.FORE / 2)
	var wrist: Vector3 = fore.global_transform * Vector3(0, 0, Limbs.FORE / 2)
	var goes := (wrist - elbow).normalized()
	var right: Vector3 = eyes.basis.x
	var long: float = arm.upper.size.y * big
	var longer: float = arm.lower.size.y * big
	var way: Vector3 = (eyes.basis * points.at).normalized()
	var at := now()
	if how == "taking": # until the player's hand is in, the arm hangs there alone
		var there := folds(eyes, eyes * (SHOVES[1][0] as Vector3))
		var yours: float = smoothstep(STEPS.first[0], STEPS.first[1], at)
		wrist = (there[0] as Vector3).lerp(wrist, yours)
		goes = (there[1] as Vector3).slerp(goes, yours)
	var joint := wrist + goes * (GLOVE - deep)
	var home := smoothstep(STEPS.second[0], STEPS.second[1], at) if how == "taking" else 1.0
	if home < 1:
		goes = (eyes.basis * LIES_ACROSS).normalized().slerp(goes, home)
		joint = wrist + goes * (GLOVE - deep)
	var a: Transform3D
	var b: Transform3D
	var root: Vector3 = eyes * ROOT # the arm always goes on to where the player can't see the arm any more
	if me.reach.much > 0 and side < 0: # with your shoulder against the mystery box: from there, and over all of your own arm
		var yours: Vector3 = eyes.affine_inverse() * me.limbs.arms[nr][0].global_transform * Vector3(0, 0, -Limbs.UPPER / 2)
		root = root.lerp(eyes * Vector3(yours.x * 0.5 - 0.16, -0.62, maxf(yours.z, -0.4) + 0.62), me.reach.much)
		me.limbs.arms[nr][0].hide()
		me.limbs.cape.hide()
	a = sleeve(root, joint, right, big)
	b = along(joint - way * 0.05 * big, joint + way * (longer - 0.05 * big), right, big)
	if bent > 0: # the big fist where the player's fist is, and the rest of the arm behind the fist
		var u := smoothstep(0, 1, bent)
		var end := wrist + goes * GLOVE * 1.5
		goes = elbows_out(eyes, root, end, goes, longer * small, long * small)
		a = a.interpolate_with(sleeve(root, end - goes * longer * small * 0.9, right, big * small), u)
		b = b.interpolate_with(along(end - goes * longer * small, end, right, big * small), u)
	if blow in ["winds", "haymaker", "raised", "pound"]:
		var there := swung(eyes, long, longer, big)
		a = a.interpolate_with(there[0], there[2])
		b = b.interpolate_with(there[1], there[2])
		if there[2] > 0.3:
			for n: Node3D in me.limbs.arms[nr] + [me.limbs.palm if side < 0 else glove]:
				n.hide()
	if crossed_at < CROSSES: # from the right of the view to the left, past the eyes
		var u := smoothstep(0, CROSSES, crossed_at)
		var arc := eyes.basis.y * sin(u * PI) * 0.16
		a = (eyes * crosses[0]).interpolate_with(a, u).translated(arc)
		b = (eyes * crosses[1]).interpolate_with(b, u).translated(arc)
	if how == "taking":
		look.visible = at >= STEPS.up
		a = along(joint - goes * long, joint, right, big).interpolate_with(a, home)
		var u := clampf(inverse_lerp(STEPS.up, STEPS.caught, at), 0, 1)
		if u < 1: # up off your boot, turning over
			var arc := Vector3.UP * sin(u * PI) * 0.35
			var e := u * u * (3 - 2 * u)
			a = began[0].interpolate_with(a, e).translated(arc)
			b = began[1].interpolate_with(b, e).translated(arc)
		curl(at)
	arm.upper.mesh.global_transform = a
	arm.lower.mesh.global_transform = b
	tip = b * Vector3(0, -arm.lower.size.y / 2, 0)

# Which way the forearm goes with the fist close to the shoulder, before a wall for example: the elbow bends out to the left and down. Straight on, the forearm went back through the upper arm (the
# user). fore, upper: how long both are.
func elbows_out(eyes: Transform3D, root: Vector3, end: Vector3, goes: Vector3, fore: float, upper: float) -> Vector3:
	var far := maxf(end.distance_to(root), 0.05)
	var tight := smoothstep(0.98, 0.72, far / (fore + upper))
	if tight <= 0:
		return goes
	var back := (root - end).normalized()
	var share := clampf((fore * fore + far * far - upper * upper) / (2 * fore * far), -1, 1)
	var aside: Vector3 = eyes.basis * Vector3(-0.85, -0.4, 0.2)
	aside = (aside - back * aside.dot(back)).normalized()
	return goes.slerp(-(back * share + aside * sqrt(1 - share * share)), tight).normalized()

# In the iron coffin nobody draws your arms.
func hides() -> void:
	if look:
		for m: Node3D in [look, arm.upper.mesh, arm.lower.mesh]:
			m.hide()

# How long that has been going on at this very frame.
func now() -> float:
	return t + Engine.get_physics_interpolation_fraction() / 60

# How far the arm's open end has gone up the player's arm by then.
func depth(at: float) -> float:
	var first := clampf(inverse_lerp(STEPS.first[0], STEPS.first[1], at), 0, 1)
	var second := clampf(inverse_lerp(STEPS.second[0], STEPS.second[1], at), 0, 1)
	var sticks: float = 0.03 * smoothstep(STEPS.first[1], STEPS.second[0], at) # the arm gives a little, before the player shoves again
	return lerpf(lerpf(DEEP[0], DEEP[1], sqrt(first)) - sticks, DEEP[2], sqrt(second)) - arm.upper.size.y * arm.size * way_of(arm).big

# --- Where the player's own arm is, while the big arm moves the player's arm ---

# In limbs.gd's terms: your fist, in the world.
func palm() -> Transform3D:
	var eyes: Transform3D = view()
	var there := folds(eyes, eyes * hand.at)
	var goes: Vector3 = there[1]
	return Transform3D(Basis.looking_at(goes, Vector3.UP if absf(goes.y) < 0.95 else eyes.basis.z), there[0] + goes * 0.06)

# Your wrist there, and which way your forearm points then.
func folds(eyes: Transform3D, wrist: Vector3) -> Array:
	var elbow: Vector3 = me.limbs.fold(side, wrist, (eyes.basis * (ACROSS if how == "taking" else Vector3(-0.5, -0.55, 0.8))).normalized())[1]
	return [wrist, (wrist - elbow).normalized()]

# The arm is the player's to move, and nothing else moves the arm.
func own() -> bool:
	return how != "" and (how == "taking" or me.holds.has(hold)) and not (me.fall.hand and me.fall.side() == side)

static func key(poses: Array, at: float) -> Array:
	var i := 1
	while i < poses.size() - 1 and at > poses[i][0]:
		i += 1
	var u := clampf(inverse_lerp(poses[i - 1][0], poses[i][0], at), 0, 1)
	return [poses[i - 1][1].lerp(poses[i][1], u), poses[i - 1][2].lerp(poses[i][2], u)]

# Every frame, before the player's arms are drawn: where the big arm wants to be, and how far the arm has got.
func flow(delta: float) -> void:
	if how == "":
		braced = move_toward(braced, float(cradling()), delta / 0.16) # across a stump (rot.gd)
		return
	delta = minf(delta, 0.05)
	var way := way_of(arm)
	var stride: float = me.bob + PI * float(side > 0)
	bent = move_toward(bent, float(not own()), delta / 0.16)
	small = move_toward(small, 0.56 if me.holds.both_hands() or me.reach.much > 0 else 0.86, delta * 3)
	braced = move_toward(braced, float(cradling()), delta / 0.16)
	var eyes: Transform3D = view()
	var to: Array = REST.duplicate()
	var firm := 1.0
	var long: float = arm.lower.size.y * arm.size * way.big
	if how == "taking":
		var at := now()
		to = SHOVES[int(at > STEPS.first[0]) + int(at > STEPS.second[0])].duplicate()
		firm = 3.0
		deep = depth(at)
	elif blow in POSES:
		to = key(POSES[blow], since + (Engine.get_physics_interpolation_fraction() / 60 if stuck <= 0 else 0.0))
		firm = 16.0 if blow != "winds" else 5.0
	elif pulling > 0: # held against the player, and the arm doesn't want to go
		to = [Vector3(-0.26, -0.33, -0.5) + Vector3(randfn(0, 0.006), randfn(0, 0.006), 0), Vector3(0.5, 0.42, -0.75)]
		firm = 2.0
	elif cradling():
		to = CRADLE.duplicate()
		firm = 1.6
	elif me.last.lies(): # out to the player's left on the floor, and the arm comes along behind: anywhere else the arm would bury the gun
		var turn := Basis(Vector3.UP, me.camera.global_basis.get_euler().y) * flip
		var low: float = me.position.y + 0.14 - eyes.origin.y
		to = [eyes.affine_inverse() * (eyes.origin + turn * Vector3(-0.42, low + 0.1, -0.16)), eyes.basis.inverse() * (turn * Vector3(-0.8, -0.06, -0.42 + sin(clock * 5) * 0.06))]
		firm = 2.0
	elif shields():
		to = [Vector3.ZERO, against_the_light(eyes)]
		to[0] = to[1] * 0.98 + Vector3(-0.16, -0.02, 0) # where the big fist goes
		to[1] = (to[0] - Vector3(-0.36, -0.42, -0.3)).normalized()
		to[0] -= to[1] * long
		firm = 0.5
	else:
		var away: bool = me.aim > 0 or me.dash >= 0.4 or Input.is_action_pressed("aim") and not both() # even with a gun you can't aim like that
		up = move_toward(up, 0.0 if away else 1.0 if wakes > 0 or mood else 0.5, delta / (0.3 if away or wakes > 0 else 0.7))
		var bob := Vector3(cos(stride) * 0.024, absf(sin(stride)) * 0.03, sin(stride) * 0.03) * minf(me.pace, 1.4)
		if mood:
			to = wants(eyes, long)
		to[0] += bob + Vector3(0, sin(me.breath - 0.6) * 0.008 + me.heave * 0.02, 0) + flip * (me.arms.at * 1.2 + me.shove.at * 0.5)
		to[1] = Basis.from_euler(turned(Vector3(me.wrist.at.x, me.wrist.at.y, 0)) * 1.6) * to[1] + Vector3(cos(stride) * 0.06, sin(stride * 2) * 0.05, 0) * me.pace
		if up < 1:
			var low := hangs(eyes)
			var other: Array = [CARRIED[0] + bob * 1.6, CARRIED[1] + Vector3(cos(stride) * 0.09, sin(stride * 2) * 0.05, 0) * me.pace]
			to = between(low, other, up * 2) if up < 0.5 else between(other, to, up * 2 - 1)
	if how == "on": # the arm slides back until the player's hand is where the hand does most, or the player is pulling the hand out
		deep = -0.17 * pow(pulling / PULLS, 2) if pulling > 0 else move_toward(deep, 0, delta)
	points.stiff = way.stiff
	points.damp = way.damp
	hand.step(to[0], delta, firm)
	points.step(to[1].normalized(), delta, firm)

static func between(a: Array, b: Array, u: float) -> Array:
	var e := smoothstep(0, 1, u)
	var from: Vector3 = a[1].normalized()
	var to: Vector3 = b[1].normalized()
	return [a[0].lerp(b[0], e), from.slerp(to, e) if from.dot(to) > -0.99 else to]

# A blow with all of the player's weight behind the fist: where both pieces of the arm are, in the world, and how much of that counts. The big arm isn't laid over the player's own
# arm then, because that couldn't reach that far round.
func swung(eyes: Transform3D, long: float, longer: float, big: float) -> Array:
	var at := since + (Engine.get_physics_interpolation_fraction() / 60 if stuck <= 0 else 0.0)
	var pose := HOOK[2].slice(1)
	var counts := 1.0
	match blow:
		"winds":
			pose = on_the_way(at - HOLDS_BACK[0])
			counts = smoothstep(0, 0.11, at)
		"haymaker":
			pose = on_the_way(at)
			counts = 1 - smoothstep(0.34, 0.5, at)
		"raised":
			pose = blend(blend(pose, OVERHEAD, smoothstep(0, 0.15, at)), DOWN, smoothstep(-2.5, -LEAP, me.velocity.y)) # the arm is down when the player is
		"pound":
			pose = DOWN
			counts = 1 - smoothstep(0.42, 0.66, at)
	var joint: Vector3 = pose[0]
	var way: Vector3 = pose[1].normalized()
	if blow == "haymaker":
		var face := Vector3(0.02, -0.1, -1.25) # where one would be, or is
		if is_instance_valid(prey) and prey.is_inside_tree():
			face = eyes.affine_inverse() * (prey.pieces[1].mesh.global_position if prey.pieces.size() >= 11 and not prey.giant and not prey.pieces[1].has("gone") else prey.middle())
			face = Vector3(clampf(face.x, -0.25, 0.4), clampf(face.y, -0.4, 0.25), clampf(face.z, -1.5, -0.95))
		joint = joint.lerp(face - way * (longer - 0.06), smoothstep(0.045, MEETS - 0.01, at) * (1 - smoothstep(MEETS + 0.06, MEETS + 0.15, at)))
	if stuck > 0: # and the fist goes on pushing
		joint += way * (STAYS - stuck) * 0.8 + Vector3(randfn(0, 0.006), randfn(0, 0.006), 0)
	var a := sleeve(eyes * (joint + pose[2].normalized() * long * 1.6), eyes * joint, eyes.basis.x, big)
	var b := along(eyes * (joint - way * 0.05 * big), eyes * (joint + way * (longer - 0.05 * big)), eyes.basis.x, big)
	return [a, b, counts]

static func blend(a: Array, b: Array, u: float) -> Array:
	return [a[0].lerp(b[0], u), a[1].normalized().slerp(b[1].normalized(), u), a[2].normalized().slerp(b[2].normalized(), u)]

static func on_the_way(at: float) -> Array:
	var i := 1
	while i < HOOK.size() - 1 and at > HOOK[i][0]:
		i += 1
	var u := clampf(inverse_lerp(HOOK[i - 1][0], HOOK[i][0], at), 0, 1)
	return blend(HOOK[i - 1].slice(1), HOOK[i].slice(1), u if i == 4 else smoothstep(0, 1, u))

# The arm isn't quite dead, and when the fight is quiet the arm does what the arm likes: feels along the player's gun and closes round the gun, or points at one of
# the brutes, behind however many walls. In the terms of the player's eyes.
func wants(eyes: Transform3D, long: float) -> Array:
	if mood == "points" and is_instance_valid(kin):
		var way: Vector3 = (eyes.basis.inverse() * (kin.position + Vector3.UP - eyes.origin)).normalized()
		if way.z > -0.25: # behind you
			way = Vector3(signf(way.x) * 0.95, way.y * 0.5 + 0.1, -0.25 if way.x > 0 else 0.1).normalized()
		way = (way + Vector3(sin(clock * 31), cos(clock * 27), 0) * 0.02).normalized() # the arm is as stiff as a dog's tail
		return [Vector3(-0.3, -0.3, -0.52) + way * 0.05, way]
	var u := smoothstep(0.5, 1.7, mood_for)
	var spot: Vector3 = me.gun.transform * Vector3(-0.04, 0.05 + 0.02 * sin(clock * 9), lerpf(-0.5, -0.12, u))
	var way := (spot - Vector3(-0.6, -0.46, -0.3)).normalized()
	return [spot - way * long * 0.94, way]

# Up against the light of the KABOOM, like a hand of your own (hold_up in fall.gd).
func shields() -> bool:
	var bomb = arena.city.kaboom
	return me.fall.how in ["", "stand"] and bomb.since > me.fall.SHIELDS.from and bomb.due(me.position) > 0

func against_the_light(eyes: Transform3D) -> Vector3:
	var light: Vector3 = eyes.basis.inverse() * (arena.city.kaboom.way + Vector3.UP * 0.25)
	return Vector3(clampf(light.x, -0.6, 0.35) if light.z < 0 else -0.6 * signf(-light.x + 0.01), clampf(light.y, -0.1, 0.4), -1).normalized()

# At the player's side, with the big knuckles on the floor behind the player. In the terms of the player's eyes.
func hangs(eyes: Transform3D) -> Array:
	var turn := Basis(Vector3.UP, me.rotation.y) * flip
	var swings := sin(me.bob + PI * float(side > 0)) * 0.12 * minf(me.pace, 1.3)
	var at: Vector3 = eyes.origin + turn * (HANGS + Vector3(0, 0, -swings))
	var long: float = arm.lower.size.y * arm.size * way_of(arm).big
	var high: float = at.y - GLOVE - me.position.y
	var down := Vector3.DOWN
	if high < long * 1.12: # the arm is too long for the player
		var c := clampf(high / long, 0, 1)
		down = Vector3.DOWN * c + turn * Vector3(-0.5, 0, -0.85).lerp(Vector3(-0.15, 0, 1), minf(me.pace * 1.4, 1)).normalized() * sqrt(1 - c * c)
	return [eyes.affine_inverse() * at, (eyes.basis.inverse() * (down + turn * Vector3(0, 0, -swings))).normalized()]

# --- Sixty times a second ---

func step(delta: float) -> void:
	arena = me.arena
	clock += delta
	crossed_at += delta
	if how == "":
		return
	t += delta
	if side > 0 and how == "on" and me.graft.how == "" and blow == "":
		crosses_over()
		return
	since_was = since
	if stuck > 0:
		stuck -= delta
	else:
		since += delta * (0.72 if tired else 1.0)
	if how == "taking":
		put_on()
		return
	if arena.over:
		return
	if not me.holds.has(hold): # something else had your hand
		if me.holds.free_for(hold) and me.reloading <= 0 and not me.suit and (not me.fall.spared() or me.last.lies()) and (me.stowed < 0.3 or me.graft2.how != "" and not me.hands_full()):
			me.holds.take(hold, self)
			grips()
			hand.at = view().affine_inverse() * me.limbs.arms[nr][1].global_position
			hand.speed = Vector3.ZERO
		elif squeezing >= 0:
			squeeze(delta)
		if not me.holds.has(hold):
			blow = ""
			mood = ""
			if pulling > 0:
				arena.hush(pull_sound)
			pulling = 0.0
			return
	wakes -= delta
	if Engine.get_physics_frames() % 12 == 0 and arena.near(me.position, 9.0).any(func(e: Node3D) -> bool: return e.rising <= 0.6) or me.held_for > 0:
		wakes = maxf(wakes, 1.2)
	if blow:
		goes_on()
	elif asked:
		asked = false
		begins()
	if how == "on" and blow == "": # or that was the arm's last blow
		pulls(delta)
	if how == "on":
		lives(delta)
		touches_wall(delta)
		drags(delta)

func lives(delta: float) -> void:
	if wakes > 0 or since < 2 or me.held_for > 0 or me.aim > 0 or me.reloading > 0 or pulling > 0 or me.dash > 0.4 or shields() or me.last.lies() or me.grabs.what in ["shop", "arm"]:
		mood = ""
		next_mood = maxf(next_mood, 3.5)
		return
	next_mood -= delta
	next_twitch -= delta
	if mood == "" and next_twitch <= 0: # a tendon
		next_twitch = randf_range(1.6, 4.5)
		points.speed += Vector3(randfn(0, 2.2), randf_range(0.5, 2.6), 0)
		arena.play("own_tendon", null, randf_range(0.83, 1.11))
	if mood == "" and next_mood <= 0 and (side > 0 or both() and not finds_kin()):
		next_mood = 6.0
	if mood == "" and next_mood <= 0:
		mood = "points" if finds_kin() and (randf() < 0.65 or both()) else "feels"
		mood_for = 0.0
		arena.play("own_knuckles")
	if mood == "":
		return
	var was := mood_for
	mood_for += delta
	if mood == "feels" and was < 1.75 and mood_for >= 1.75: # the hand has the gun, and wants to see what the gun does
		arena.play("feels_gun")
		me.arms.speed += Vector3(-0.55, 0.25, 0.3)
		points.speed += Vector3(0, -1.5, 0)
	if mood == "points" and (not is_instance_valid(kin) or kin.health <= 0):
		mood_for = maxf(mood_for, 2.7)
	if mood_for >= 2.7: # the player shakes the arm down again
		mood = ""
		next_mood = randf_range(9, 17)
		me.body.speed += flip * Vector3(-0.35, -0.3, 0.1)
		me.torso.speed.y += 0.9 * -side
		hand.speed += Vector3(-0.8, -2.6, 0.6)
		points.speed += Vector3(-2, -4, 0)
		arena.play("shake_arm")
		arena.stains.drip(tip, 0.25)

# The zombie the arm would like to be with: a brute first.
func finds_kin() -> bool:
	kin = null
	var near := 45.0
	for e: Node3D in me.get_tree().get_nodes_in_group("enemies"):
		var far: float = e.position.distance_to(me.position) * (0.4 if e.kind == arm.kind else 1.0)
		if far < near and absf(e.position.y - me.position.y) < 4 and not e.giant:
			near = far
			kin = e
	return kin != null

# F, kept down: the player pulls the hand out of the arm, and the arm lies there again.
func pulls(delta: float) -> void:
	if side < 0 and me.graft2.how != "" or not Input.is_action_pressed("use") or me.holds.has("axe") or me.last.lies() or me.grabs.what != "" or me.grabs.pressed < 0.24 or me.grabs.pressed > 3 or me.held_for > 0:
		if pulling > 0:
			arena.hush(pull_sound)
		pulling = 0.0
		return
	if pulling == 0:
		pull_sound = arena.play("unseal_arm")
	pulling += delta
	me.rattle(0.35 * pulling / PULLS)
	if pulling < PULLS:
		return
	arena.spray(arm.lower.mesh.global_transform * Vector3(0, arm.lower.size.y / 2, 0), Vector3.UP + ahead() * 0.4, 1.6)
	me.rattle(0.5)
	me.body.speed += flip * Vector3(0.4, 0.3, 1.3)
	me.neck.speed += turned(Vector3(1.2, -0.5, -0.5))
	arena.hud.learn.call("torn")
	falls_off(me.basis * flip * Vector3(-0.7, 2.2, -2.4) + me.velocity)

# The big knuckles on the player's side of a wall.
func touches_wall(delta: float) -> void:
	if up < 0.7 or blow or mood:
		return
	var eyes: Transform3D = view()
	var from: Vector3 = eyes * Vector3(-0.2, -0.25, 0)
	var to: Vector3 = tip - from
	var hit: Dictionary = arena.ray(from, from + to * 1.04, Arena.WORLD)
	if not hit:
		return
	var deep := to.length() * 1.04 - from.distance_to(hit.position)
	var off: Vector3 = eyes.basis.inverse() * hit.normal
	var along_wall: Vector3 = points.at - off * minf(points.at.dot(off), 0) + Vector3(0.05, 0.5, 0) # up along the wall, and never back through the upper arm (the user)
	points.at = points.at.normalized().slerp(along_wall.normalized(), clampf(deep * 1.6, 0, 0.9)).normalized()
	hand.at += off * minf(deep, 0.3) * 0.25
	scrapes -= delta * me.velocity.length()
	if scrapes <= 0 and me.velocity.length() > 1.5:
		scrapes = 0.35
		stains(hit.position + hit.normal * 0.01, hit.normal, randf_range(0.14, 0.3))
		var grit = arena.burst(hit.position + hit.normal * 0.05, Color("8a8278"), 5, 0.03)
		grit.direction = hit.normal
		if randf() < 0.5:
			arena.play("graft_wall", null, randf_range(0.89, 1.08))

# A smear, as long as the arm is wet: a few after each blow and no more, or the player's own trail would wipe out the blood of the fights up here (SPLATS).
func stains(at: Vector3, normal: Vector3, size: float) -> void:
	if wet > 0:
		wet -= 1
		arena.splat(at, normal, size, Color("4e0a08"), randf_range(0.3, 0.7))

# The arm is longer than the player is tall enough for: while the player runs or aims, the big knuckles are on the floor.
func drags(delta: float) -> void:
	if up > 0.25 or not me.is_on_floor():
		return
	dragged += (me.velocity * FLAT).length() * delta
	if dragged < 0.5:
		return
	dragged = 0.0
	var under: Dictionary = arena.ray(tip + Vector3.UP * 0.4, tip + Vector3.DOWN * 0.4, Arena.SOLID)
	if not under:
		return
	stains(under.position + Vector3.UP * 0.01, Vector3.UP, randf_range(0.16, 0.34))
	if clock > knocks: # when the arm comes down there, and then only now and then: with a sound each half metre the noise went on and on while the player ran (the user)
		arena.play("graft_floor", null, randf_range(0.93, 1.09))
	knocks = maxf(knocks, clock + 1.5) if clock <= knocks else clock + randf_range(7, 12)
	# At the player's own side. Never "drag" or "scrape" (APPROACH in sfx.gd): both sounds mean an enemy coming up behind the player
	points.speed += Vector3(randfn(0, 0.6), randf_range(0.2, 1.0), 0)
	var dust = arena.burst(under.position + Vector3.UP * 0.05, Color("6f675b"), 5, 0.07)
	dust.direction = Vector3.UP
	dust.fastest = 1.4
	dust.shrinks = true

# --- Putting the arm on ---

func reached(what: float) -> bool:
	return t >= what and t - me.get_physics_process_delta_time() < what

func put_on() -> void:
	me.cooldown = maxf(me.cooldown, 0.15) # you can't shoot meanwhile
	me.held_for = 0
	me.draw = 0
	if reached(STEPS.kick):
		me.body.speed += flip * Vector3(0.1, -0.5, 0.5)
		me.neck.speed.x -= 0.6
	if reached(STEPS.up):
		arena.play("flip_arm")
		arena.spray(began[0].origin, Vector3.UP, 0.7)
	if reached(STEPS.caught):
		arena.play("catch_arm")
	if reached(STEPS.first[0]): # in with the hand, and the hand sticks
		arena.play("socket_drink")
		me.body.speed += flip * Vector3(-0.3, 0.1, -0.7)
		me.neck.speed += turned(Vector3(-0.5, 0.4, 0.5))
	if reached(STEPS.first[1]):
		arena.play("wrist_well")
		me.rattle(0.35)
		points.speed += Vector3(1.0, 2.5, 0)
	if reached(STEPS.second[0]): # with all of the player's weight behind the shove
		arena.play("past_elbow")
		me.body.speed += flip * Vector3(-0.5, 0.2, -1.6)
		me.torso.speed.y -= 1.6 * -side
		me.neck.speed += turned(Vector3(-0.9, 0.7, 0.9))
	if reached(STEPS.second[1]):
		arena.play("socket_pop")
		me.rattle(0.7)
		points.speed += Vector3(-1.5, 4.5, 0)
		arena.spray(tip, ahead() + Vector3.UP * 0.3, 1.6) # and all that was in there comes out at the other end
	if t > STEPS.first[1] and t < STEPS.twitches:
		wells()
	for k in 2:
		if reached(STEPS.twitches + k * 0.08):
			arena.play("own_tendon", null, 1.0 - k * 0.15)
			points.speed += Vector3([1.6, -2.2][k], [1.8, -1.2][k], 0)
	if reached(STEPS.closes[0]):
		arena.play("first_fist") # the arm shows the fist to the player
	if reached(STEPS.closes[1]):
		Gore.dress(arm.lower.mesh, arm.lower, arm.lower.cells)
		me.rattle(0.3)
		points.speed += Vector3(0, 2.0, 1.0)
	if t >= STEPS.done:
		has_arm()

# Blood comes up round the player's wrist. In small drops: the blood is right before the player's eyes.
func wells() -> void:
	var size: Vector3 = arm.upper.size
	var side := randf() * TAU
	var drops = arena.burst(arm.upper.mesh.global_transform * Vector3(cos(side) * size.x * 0.3, size.y / 2, sin(side) * size.z * 0.3), Arena.BLOOD, 4, 0.02)
	drops.direction = me.camera.global_basis * Vector3(cos(side) - 0.8, 0.5, 0.3)
	drops.slowest = 0.3
	drops.fastest = 1.3
	drops.life = 0.6

func has_arm() -> void:
	me.holds.end(putting)
	how = "on"
	t = 0.0
	since = 9.0
	wakes = 3.0
	next_mood = randf_range(4, 8)
	mood = ""
	wet = 6
	Arena.rid_all(fingers)
	me.holds.take(hold, self)
	grips()
	arena.hud.learn.call("put on")
	points.speed += Vector3(-2.2, 5, 1.5)
	hand.speed += Vector3(-0.6, 1.2, 0)
	me.body.speed.y += 0.5
	tells()

# --- For holds.gd ---

func still() -> bool:
	if how == "taking":
		return me.health >= was_health and me.dodging <= 0
	return how == "on"

# A stronger hold has the player. If the arm isn't on yet, the arm lies there again.
func let_go() -> void:
	if side < 0:
		me.limbs.lets_go()
	blow = ""
	asked = false
	stuck = 0.0
	mood = ""
	if how == "taking":
		arena.play("half_on")
		falls_off(me.basis * flip * Vector3(-0.4, 1.2, -1.6))

# When there's an enemy to hit, or the player has just got the arm, and never over what F is about to buy.
func says() -> String:
	if how != "on" or me.last.lies() or me.blow < 1 or blow or mood or shields() or pulling > 0 or me.aim > 0 or me.grabs.what not in ["", "throat"]:
		return ""
	if side > 0: # one after the other, each until the player has done so
		for lesson: Array in [["left fist", 2, "[CLICK] Hit with the left fist"], ["right fist", 2, "[RIGHT] Hit with the right fist"], ["two fists", TEACHES, "[V] Slam the floor with both fists"]]:
			if arena.hud.learnt(lesson[0]) < lesson[1]:
				return lesson[2]
	if t < 5 or wakes > 0: # until the player has really kept F down, and met an enemy with the fist
		if arena.hud.learnt("met fist") < TEACHES:
			return "[V] Punch enemies with the big fist"
		if arena.hud.learnt("pounds") < POUNDS:
			return "[V] Keep V down: jump, and slam the floor"
	if arena.hud.learnt("torn") < 1 and t > 12 and wakes <= 0 and up <= 0.5 and me.grabs.what == "":
		return "[F] Keep F down: pull your hand out"
	return ""

# --- The arm comes off again ---

# The arm lies there with whatever is left of the arm.
func falls_off(speed: Vector3) -> void:
	if not arm:
		return
	if look and arm.upper.mesh.is_inside_tree():
		if how == "taking" and t < STEPS.up: # the player never got the arm off the floor
			arm.upper.mesh.global_transform = began[0]
			arm.lower.mesh.global_transform = began[1]
		if arm.upper.cells.count(1) and arm.lower.cells.count(1):
			var b: RigidBody3D = arena.add_gib(arm.upper, arm.upper.cells, speed, [arm.lower])
			if b and share(arm) >= RAGS * 0.5:
				var limb := {kind = arm.kind, who = arm.who, i = arm.i, size = arm.size, does = "fist", upper = copy(arm.upper), lower = copy(arm.lower)}
				lie_there(arena, b, limb)
				tells_lies(arena, limb, arm.upper.mesh.global_transform, speed)
	gone()

func gone() -> void:
	if look:
		look.queue_free()
	look = null
	fingers.clear()
	deep = 0.0
	arm = {}
	how = ""
	blow = ""
	squeezing = -1.0
	stuck = 0.0
	pulling = 0.0
	mood = ""
	me.holds.end(putting)
	me.holds.end(hold)
	if me.limbs.place.is_valid() and me.limbs.place.get_object() == self:
		me.limbs.lets_go()
	tells()

# A friend was faster. If both players have the arm in hand, the arm goes to the player who came first into the game.
func friend_took(who: int, i: int, from := 0) -> void:
	for b: Node in me.get_tree().get_nodes_in_group("arms"):
		var limb: Dictionary = b.get_meta("arm")
		if limb.who == who and limb.i == i:
			b.remove_from_group("arms")
			b.queue_free()
	if how == "taking" and arm.who == who and arm.i == i and from < arena.coop.net.me:
		me.limbs.lets_go()
		gone()

# What a blow does to the arm. much: 1 for an ordinary blow. dir: which way the pieces fly.
func wear(dir: Vector3, much := 1.0) -> void:
	if how != "on":
		return
	wet = minf(wet + 4, 8)
	if meat() <= 0:
		arm.bone += 1
		return
	var many := maxi(roundi(arm.each * much), 1)
	var all := meat()
	var gone_from: Array = [0, 0]
	gone_from[0] = mini(ceili(many * float(arm.meat[0].size()) / all), arm.meat[0].size())
	gone_from[1] = mini(many - gone_from[0], arm.meat[1].size())
	for k in 2:
		if gone_from[k] <= 0:
			continue
		var piece: Dictionary = arm[["lower", "upper"][k]]
		var off := PackedByteArray()
		off.resize(piece.cells.size())
		for n in gone_from[k]:
			var i: int = arm.meat[k].pop_back()
			piece.cells[i] = 0
			off[i] = 1
		var fell := Gore.loose(piece) # flesh that hangs on nothing any more
		if fell:
			for i: int in arm.meat[k]:
				off[i] = maxi(off[i], fell[i])
			arm.meat[k] = arm.meat[k].filter(func(i: int) -> bool: return not fell[i])
		Gore.dress(piece.mesh, piece, piece.cells)
		if gone_from[k] > 2:
			arena.add_gib(piece, off, dir * randf_range(2, 6) + Vector3(randfn(0, 1.5), randf_range(1.5, 4), randfn(0, 1.5)))
	var bits = arena.burst(tip, Color("7a1410"), 12, 0.06)
	bits.shine = 0
	bits.fastest = 6
	bits.life = 0.8
	bits.direction = dir
	if meat() <= 0: # no meat is left
		arena.play("last_meat")
	tells()

func spent() -> bool:
	return meat() <= 0 and arm.bone >= 2

# The last blow. Half of the bone stays in the enemy's face, and the rest falls off the player.
func breaks(e: Variant) -> void:
	arena.play("bone_splits")
	me.rattle(0.9)
	me.body.speed += flip * Vector3(0.4, -0.3, -0.7)
	var white = arena.burst(tip, Color("d8cdb0"), 26, 0.045)
	white.fastest = 7
	white.life = 0.9
	if e is Node3D and is_instance_valid(e) and e.pieces.size() >= 11 and not e.giant:
		var into: Dictionary = e.pieces[1] if not e.pieces[1].has("gone") else e.pieces[0]
		if not into.has("gone"):
			var stays := Arena.shown(arm.lower.mesh.mesh, Arena.flesh)
			stays.scale = Vector3.ONE * arm.size * way_of(arm).big / e.size * 0.8
			into.mesh.add_child(stays)
			stays.position = Vector3(0.05, 0.03, -into.size.z / 2 - 0.12)
			stays.rotation = Vector3(-PI / 2 + 0.3, 0.3, 0.5)
	elif arm.lower.cells.count(1):
		arena.add_gib(arm.lower, arm.lower.cells, -me.camera.global_basis.z * 5 + Vector3.UP * 3)
	if arm.upper.cells.count(1): # the sleeve
		arena.add_gib(arm.upper, arm.upper.cells, me.basis * flip * Vector3(-1.4, 1.6, -1.2) + me.velocity)
	gone()

# --- V ---

func hit() -> bool:
	if how != "on":
		return true
	if both():
		return me.graft2.slams()
	if blow and since < OVER.get(blow, 9.0):
		asked = asked or blow in OVER and since > OVER[blow] - 0.25
		return true
	begins()
	return true

func begins() -> void:
	tired = me.winded or me.stamina < 0.06 # like any other blow, only half as strong
	if me.winded and me.stamina < 0.05:
		me.stamina = 0.05
	me.stamina -= COSTS
	if me.reloading > 0 and me.heat < 1: # you can't do both
		me.reloading = 0
	me.rested = 0
	since = 0.0
	stuck = 0.0
	wakes = 4.0
	mood = ""
	if tired:
		arena.play("spent_arm")
	paired = false
	blow = "winds" # your whole body goes back first
	me.body.speed += flip * Vector3(-0.5, -0.25, 1.0)
	me.torso.speed.y += 2.6 * -side
	me.neck.speed += turned(Vector3(0.5, 0.9, 0.7))
	arena.play("wind_fist")

func crossed(when: float) -> bool:
	return since >= when and since_was < when

func goes_on() -> void:
	match blow:
		"winds":
			top = me.position.y
			if since >= HOLDS_BACK[0] and not Input.is_action_pressed("melee"):
				blow = "haymaker"
				since = 0.0
				prey = null
				met = false
				me.velocity += ahead() * (7.0 if me.is_on_floor() else 2.0)
				me.body.speed += flip * Vector3(0.6, 0.1, -1.6)
				me.torso.speed.y -= 5.0 * -side
				me.neck.speed += turned(Vector3(-0.3, -1.6, -1.2))
				arena.play("fist_away")
			elif since >= HOLDS_BACK[1]:
				blow = "raised"
				since = 0.0
				me.body.speed += flip * Vector3(0.2, 0.9, 0.4)
				me.neck.speed += turned(Vector3(1.4, 0, 0.3))
				if me.is_on_floor(): # both feet leave the floor
					me.velocity.y = LEAP * (0.8 if tired else 1.0)
					me.velocity += ahead() * 2.0
					arena.play("arm_leap")
				arena.play("arm_high")
		"haymaker":
			if prey == null and since < MEETS:
				var all := there(REACH)
				prey = all[0] if all else null
			if crossed(MEETS - 0.035): # whatever is in the way goes first
				broke = smashes(ahead(), me.camera.global_position + ahead() * 1.5 - Vector3.UP * 0.3, 2.4)
			if crossed(MEETS):
				meets()
				met = stuck > 0
				if not met:
					punches()
			elif met and stuck <= 0: # and off the enemy goes
				met = false
				punches()
		"raised": # already falling, you come down as hard as you fall
			top = maxf(top, me.position.y)
			if since > 0.2 and me.is_on_floor():
				blow = "pound"
				since = 0.0
				if paired and side > 0: # the left fist does the work of both fists
					me.neck.speed.x -= 1.8 # down to where the fists are
					wear(Vector3.UP, 1.5)
					if spent():
						breaks(null)
				else:
					pounds(clampf(sqrt(maxf(top - me.position.y, 0) / JUMPS), 0.75, 1.9) * (SLAM.hard if paired else 1.0))
			elif since > 4: # there's no floor any more
				blow = ""
	if blow in OVER and since >= OVER[blow]:
		blow = ""

func ahead() -> Vector3:
	return -me.basis.z

# Every enemy the player's fist gets to, the enemy nearest to the player and to where the player looks first.
func there(reach: float) -> Array:
	var all: Array = me.blows.in_front("enemies", reach).filter(func(e: Node3D) -> bool: return e != me.leech and (e.giant or absf(e.position.y - me.position.y) < 2.2) and gets_to(e))
	var first := func(e: Node3D) -> float:
		var way: Vector3 = ((e.nearest_to(me.position) if e.boss else e.position) - me.position) * FLAT
		return way.length() + way.angle_to(ahead()) * 1.2
	all.sort_custom(func(a: Node3D, b: Node3D) -> bool: return first.call(a) < first.call(b))
	return all

# Never through a wall. Crates and doors break before the fist gets that far (smashes).
func gets_to(e: Node3D) -> bool:
	var from: Vector3 = me.position + Vector3.UP * minf(1.25, me.EYES)
	var to: Vector3 = e.nearest_to(me.position) if e.boss else e.middle()
	return arena.ray(from, to.lerp(from, 0.05), Arena.WORLD).is_empty()

func worth(e: Node3D) -> float:
	return way_of(arm).hurts * sqrt(e.toughness(maxi(arena.wave, 1))) * strength() * (0.5 if tired else 1.0)

# How far up an enemy has to fly from here to go over the edge, if there's an edge.
func over_edge(out: Vector3) -> bool:
	for far: float in [3.0, 6.0, 9.0]:
		var from: Vector3 = me.position + Vector3.UP * 0.7
		var hit: Dictionary = arena.ray(from, from + out * far, Arena.WORLD)
		if hit:
			return arena.ways.is_low_edge(hit.position + out * 0.1)
	return false

# Crates, doors and windows. True if there was anything.
func smashes(out: Vector3, at: Vector3, reach: float) -> bool:
	var found := false
	for far: Vector2 in [Vector2(0, 0.9), Vector2(0, 1.7), Vector2(0.45, 1.7), Vector2(-0.45, 1.7), Vector2(0, 2.4)]:
		var cell: Vector2i = arena.cell_of(me.position + out * minf(far.y, reach) + me.basis.x * far.x)
		if arena.map.get(cell) == "c" and absf(me.position.y - arena.floor_y(arena.wave)) < 1.5:
			arena.smash(cell, out)
			found = true
	if arena.shell:
		found = found or arena.shell.doors.keys().any(func(c: Vector2i) -> bool: return not arena.shell.doors[c].broken and (arena.shell.doors[c].node.global_position + Vector3.UP * 1.3).distance_to(at) < 1.6)
		arena.shell.shock(at, 1.8)
	return found

# The player's knuckles are in the enemy's face, and stay there for a moment: long enough to see the hit.
func meets() -> void:
	var out := ahead()
	for g: RigidBody3D in me.blows.in_front("gibs", 2.6):
		g.apply_central_impulse((out * 6 + Vector3.UP * 3) * g.mass)
	var all := there(REACH)
	if not all:
		return
	if not is_instance_valid(prey) or prey not in all:
		prey = all[0]
	arena.hud.learn.call("met fist")
	stuck = STAYS
	var at: Vector3 = prey.middle() + Vector3.UP * 0.3
	lands(1.0)
	arena.hud.hit_marker(true)
	arena.play("arm_shock", null, 1.18 - 0.24 * strength())
	arena.play_for_all("bare_bone" if meat() == 0 else "fist_stop", at)
	if prey.pieces.size() >= 11 and not prey.giant and prey.rising <= 0:
		prey.jolt += Vector3(-0.7, randf_range(-0.4, 0.4), randf_range(-0.3, 0.3)) # the enemy's head goes back first

# All of the player's weight behind the fist.
func punches() -> void:
	var out := ahead()
	me.body.speed += flip * Vector3(0.3, -0.5, -1.2)
	me.neck.speed += turned(Vector3(-0.8, -0.6, -0.8))
	for e: Node3D in me.blows.in_front("bodies", 3.0).slice(0, 3):
		if e.rising <= 0:
			e.limp()
			e.shove(out * 9 + Vector3.UP * 4)
			e.wound(0, Vector3(0.05, 0.05, -0.1), 90)
	var all := there(REACH)
	if is_instance_valid(prey) and prey in all: # the enemy the player saw the fist meet
		all.erase(prey)
		all.push_front(prey)
	prey = null
	if not all:
		if broke:
			lands(0.7)
			wear(-out + Vector3.UP * 0.5, 0.6)
			if spent():
				breaks(null)
			return
		var from: Vector3 = me.camera.global_position
		var wall: Dictionary = arena.ray(from, from + out * 1.9 + Vector3.DOWN * 0.2, Arena.WORLD)
		if wall:
			arena.stains.crater(wall.position, wall.normal, out, true)
			lands(0.8)
			wear(wall.normal)
			if spent():
				breaks(null)
		else: # the fist takes the player along
			me.velocity += out * 3.0 + me.basis.x * 2.0 * -side
			me.neck.speed += turned(Vector3(-0.6, -1.2, -1.6))
			me.body.speed += flip * Vector3(0.8, -0.5, -0.4)
		return
	var far := over_edge(out)
	for k in all.size():
		var e: Node3D = all[k]
		if k == 0:
			arena.play_for_all("fist_go", e.middle(), 1.0, -3 if meat() == 0 else 0)
			knocks_away(e, out, far)
		elif k < 7: # and down go the rest
			var aside: Vector3 = ((e.position - me.position) * FLAT).normalized()
			if e.giant or e.boss:
				e.hurt(int(worth(e) * 0.5))
			else:
				after(k * 0.045, e, (out * 1.2 + aside).normalized(), 13 + 5 * strength(), int(worth(e) * 0.4))
	wear(-out + Vector3.UP * 0.5)
	if spent():
		breaks(all[0])

# The blow lands, and the player feels the blow.
func lands(hard: float) -> void:
	me.rattle(1.25 * hard)
	me.velocity *= 0.35
	hand.speed += Vector3(0, 0.3, 1.6) * hard
	points.speed += Vector3(-1.5, 0.5, 2.0) * hard
	me.arms.speed += Vector3(0.1, -0.5, 0.8) * hard
	me.wrist.speed += turned(Vector3(1.2, 1.0, -1.4)) * hard
	if hard < 1.0: # crate or wall
		arena.play("bare_bone" if meat() == 0 else "stone_knock", null, 1.0, 2 * hard)

func knocks_away(e: Node3D, out: Vector3, far: bool) -> void:
	var at: Vector3 = e.middle() + Vector3.UP * 0.3
	arena.spray(at + out * 0.4, (out + Vector3.UP * 0.35).normalized(), 3.0) # behind the enemy, so the player sees the enemy go
	var hurts := int(worth(e))
	if e.giant:
		e.bash(me.position)
		e.hurt(hurts)
		return
	if e.pieces.size() < 11: # a crow, or a parasite that gets out of a host
		e.hurt(9999)
		return
	if e.boss or e.rising > 0:
		if e.rising <= 0:
			e.wound(3 if randf() < 0.4 and not e.pieces[3].has("gone") else 0, Vector3(0.05, 0.1, -0.1), 130)
			e.stagger(out, 18)
		e.hurt(hurts)
		return
	var high := 8.0 if far else 4.5 + clampf(me.camera.rotation.x * 7, -1.5, 5)
	var fast := 13.0 + 11 * strength()
	if randf() < 0.5 and not e.pieces[1].has("gone"):
		e.wound(1, Vector3(-0.1, 0.02, -0.12), 130)
	else:
		e.wound(0, Vector3(randf_range(-0.15, 0.05), 0.08, -0.12), 90)
	e.kick = out * fast + Vector3.UP * high
	e.hurt(mini(hurts, int(e.max_health * 1.12)) if not e.slams else hurts) # the enemy flies away in one piece, and comes apart where the enemy lands
	e.launch(out, maxf(fast, 20.5)) # nothing less moves a brute
	e.shove(out * fast + Vector3.UP * high)
	e.kick = Vector3.ZERO
	if far: # no part of the enemy catches on the parapet
		Ragdoll.slips_through(e, 0.45)
	e.impact = e.max_health
	var id: int = e.get_instance_id()
	me.soon(0.1, func() -> void: # and every enemy that stands behind goes over like a skittle
		var zombie: Variant = instance_from_id(id)
		if zombie:
			zombie.bowls = 0.8)

# One after the other, as the blow gets to each enemy. All at once would take a frame.
func after(secs: float, e: Node3D, way: Vector3, power: float, hurts: int) -> void:
	var id: int = e.get_instance_id()
	me.soon(secs, func() -> void:
		var zombie: Variant = instance_from_id(id)
		if zombie and zombie.health > 0:
			arena.hurl(zombie, way, power, mini(hurts, int(zombie.max_health * 1.1)) if not zombie.slams else hurts)) # whole, or there's nothing to see fly

# Down on everybody around you. hard: 1 from a jump, more from further up.
func pounds(hard: float) -> void:
	var out := ahead()
	var at: Vector3 = me.position + out * 1.1
	var around := AROUND * sqrt(hard)
	var all: Array = there(around + 0.6) + arena.near(me.position, around * 0.75).filter(func(e: Node3D) -> bool: return e != me.leech and absf(e.position.y - me.position.y) < 1.6 and gets_to(e))
	arena.stains.crater(at + Vector3.UP * 0.02, Vector3.UP, Vector3.DOWN, true)
	arena.dig(at, 1.1 * hard)
	arena.play_for_all("fist_floor", at, 1.0 / sqrt(hard), 2 * (hard - 1))
	if meat() == 0:
		arena.play("bare_bone")
	lands(1.2)
	me.rattle(1.7 * minf(hard, 1.4))
	me.body.speed += flip * Vector3(0, -3.2 * minf(hard, 1.4), -0.6)
	me.neck.speed += turned(Vector3(-2.2, 0, 0.4))
	me.arms.speed.y -= 1.6
	smashes(out, at + Vector3.UP * 0.7, 1.7)
	for k in 3:
		if arena.rest.at_grave(): # on what's down there (rest.gd)
			arena.rest.stamp()
	arena.rest.crushed(at, 1.7)
	for g: RigidBody3D in me.get_tree().get_nodes_in_group("gibs"):
		if g.position.distance_to(at) < around:
			g.apply_central_impulse(((g.position - at).normalized() * 3 + Vector3.UP * 5) * g.mass)
	for e: Node3D in arena.near(at, 3.0, "bodies"):
		if e.rising <= 0 and e.parts:
			e.shove((e.position - at).normalized() * 3 + Vector3.UP * 5)
	var seen := []
	for e: Node3D in all:
		if e in seen:
			continue
		seen.append(e)
		var off: Vector3 = (e.position - me.position) * FLAT
		var near := 1 - clampf(off.length() / (around + 0.6), 0, 1)
		if e.giant or e.boss or e.rising > 0:
			e.hurt(int(worth(e) * 0.8 * hard))
			if e.boss and not e.giant:
				e.stagger(off.normalized(), 14)
		elif seen.size() == 1 and off.length() < 2.4 and e.pieces.size() >= 11 and not e.slams: # under the fist
			e.hurt(int(worth(e) * 1.5 * hard))
			if e.health <= 0:
				arena.later.append([e.get_instance_id(), "blow_apart", [0.8]])
		else:
			after(seen.size() * 0.035, e, off.normalized() if off.length() > 0.2 else out, (9 + 9 * near) * minf(hard, 1.3), int(worth(e) * lerpf(0.35, 0.8, near) * hard))
	arena.hud.hit_marker(not seen.is_empty())
	if seen:
		arena.hud.learn.call("pounds")
	wear(Vector3.UP, 1.5)
	if spent():
		breaks(seen[0] if seen else null)

# --- Two arms (TWO ARMS on the dead tree) ---

# Whether the player has a brute's arm on each side, and both arms obey.
func both() -> bool:
	return me.graft.how == "on" and me.graft2.how == "on" and me.holds.has("graft") and me.holds.has("graft_right")

# Which of the player's arms the next brute's arm goes on: the left arm, then the right arm, then the weaker arm.
func next() -> RefCounted:
	var two: RefCounted = me.graft2
	if me.graft.how != "on" or not Nails.has("arms"):
		return me.graft
	return two if two.how == "" or share(two.arm) < share(me.graft.arm) else me.graft

# The mouse, instead of the gun, which is put away: left click is the left fist, right click the right fist, and both buttons together the slam.
func clicks() -> void:
	me.held_for = 0.0
	me.click = 0.0
	if how != "on" or arena.over:
		return
	for of: Array in [["shoot", "aim", me.graft], ["aim", "shoot", self]]:
		if not Input.is_action_just_pressed(of[0]):
			continue
		if Input.is_action_pressed(of[1]) and both() and (me.graft.blow in ["", "winds"] and blow in ["", "winds"]):
			slams()
			return
		if me.holds.has(of[2].hold):
			of[2].strikes()
		elif of[2] == me.graft: # the left hand has an axe, a club or a throat
			me.holds.hit()

func strikes() -> void:
	if blow and since < OVER.get(blow, 9.0):
		asked = asked or blow in OVER and since > OVER[blow] - 0.25
		return
	arena.hud.learn.call("left fist" if side < 0 else "right fist")
	begins()

# Both fists up, both feet off the floor, and down on everybody around.
func slams() -> bool:
	var fists := [me.graft, self]
	if fists.any(func(g: RefCounted) -> bool: return g.blow != "" and g.blow != "winds" and g.since < OVER.get(g.blow, 9.0)):
		return true
	for g: RefCounted in fists:
		g.begins()
		g.paired = true
		g.blow = "raised"
		g.since = 0.0
		g.top = me.position.y
	me.stamina = maxf(me.stamina - SLAM.costs + COSTS, 0.0) # the second fist costs less than a separate blow
	if me.is_on_floor():
		me.velocity.y = LEAP * (0.8 if tired else 1.05)
		me.velocity += ahead() * 2.4
		arena.play("arm_leap")
	arena.play("arm_high")
	arena.hud.learn.call("two fists")
	return true

# The left arm is gone, and the gun needs the right hand: the player pulls the right arm off and shoves the left hand in.
func crosses_over() -> void:
	var left: RefCounted = me.graft
	var eyes: Transform3D = me.camera.global_transform.affine_inverse()
	left.arm = arm
	left.look = look
	left.crosses.assign([eyes * arm.upper.mesh.global_transform, eyes * arm.lower.mesh.global_transform])
	left.crossed_at = 0.0
	left.how = "on"
	left.t = 6.0
	left.since = 9.0
	left.wakes = 2.0
	left.up = 1.0
	left.bent = 0.0
	left.wet = wet
	left.hand.at = hand.at
	left.points.at = points.at
	look = null
	gone()
	left.tells()
	arena.play("socket_pop")
	arena.play("past_elbow", null, 1.1)

# The player's right fist in the brute's arm, before the player's arms are drawn (limbs.gd).
func shows_glove() -> void:
	var there := side > 0 and own()
	if not glove:
		if not there:
			return
		glove = Node3D.new()
		me.limbs.add_child(glove)
		me.limbs.Armory.shape(glove, "fist", 1, Vector2(0.026, 0), "fist")
	glove.visible = there
	if there:
		glove.transform = palm().scaled_local(Vector3.ONE * 0.9)
		glove.position += me.camera.global_basis * me.limbs.short_of(1, me.camera.global_transform.affine_inverse() * (glove.transform * glove.get_child(0).get_meta("wrist")))

# --- Round a throat (throat.gd) ---

# V, with an enemy in that fist: the fist closes.
func squeezes(e: Variant) -> bool:
	if not worn() or not is_instance_valid(e) or e.boss:
		return false
	if squeezing < 0:
		squeezing = 0.0
		arena.play("throat_closes", e.mouth(), e.throat)
		me.body.speed.z += 0.4
	return true

func squeeze(delta: float) -> void:
	var before := squeezing
	squeezing += delta
	if not me.holds.has("throat") or not is_instance_valid(me.holds.on.throat.captive):
		squeezing = -1.0
		return
	var th: RefCounted = me.holds.on.throat
	var e: Node3D = th.captive
	e.jolt += Vector3(randfn(0, 0.12), randfn(0, 0.12), randfn(0, 0.12))
	me.rattle(0.25)
	if before < SQUEEZES and squeezing >= SQUEEZES:
		squeezing = -1.0
		var at: Vector3 = e.pieces[1].mesh.global_position
		arena.hud.hit_marker(true)
		arena.play("throat_bursts", at)
		arena.spray(at, Vector3.UP, 3.0)
		arena.spray(at, (me.basis.z + Vector3.UP * 0.6).normalized(), 2.4)
		arena.spray(at, ahead(), 2.4)
		me.rattle(0.8)
		me.neck.speed += turned(Vector3(0.8, 0, 0.3))
		e.kick = ahead() * 4 + Vector3.UP * 2
		e.pop(1)
		e.lose(1)
		me.holds.drop("throat")
		wear(Vector3.UP + ahead())
		if spent():
			breaks(null)

# --- Your gun meanwhile ---

# A gun that needs two hands is laid across that arm, and your right one does what the left one always did (limbs.gd).
func cradles() -> bool:
	return how == "on" and me.holds.has(hold) and blow == "" or me.rot.props()

func cradling() -> bool:
	return cradles() and me.reloading > 0 and me.weapon().id != "pistol" and me.heat < 1 and me.one.alone()

# Which of the gun's hands the player sees during the reload: the hand that does all the work, and that hand is the player's right hand.
func swaps_hands() -> void:
	if braced <= 0 or how != "on" and me.rot.how != "off" or me.hands.size() > 1:
		return
	var works := braced > 0.5 and cradling()
	var left: Node3D = me.hands[0].get_node_or_null("left")
	var right: Node3D = me.hands[0].get_node_or_null("right")
	if left and right:
		left.visible = works
		right.visible = not works

# From where the gun would be to where the gun is then: down and out of the way while the other hand goes in, or lying on the player's arm.
func gun_at(hip: Transform3D) -> Transform3D:
	if how == "" and braced <= 0:
		return hip
	if how == "taking":
		var down: float = smoothstep(0, 0.16, t) * (1 - smoothstep(STEPS.closes[1], STEPS.done, t))
		return hip.interpolate_with(Transform3D(Basis.from_euler(Vector3(-0.4, -0.3, 0)) * hip.basis, hip.origin + Vector3(0.1, -0.17, 0.08)), down)
	if braced <= 0:
		return hip
	var e := smoothstep(0, 1, braced)
	var there := Transform3D(Basis.from_euler(Vector3(0.32, 0.42, -0.42)) * hip.basis, hip.origin + Vector3(-0.1, 0.2 if me.weapon().id == "minigun" else 0.02, 0.03))
	return hip.interpolate_with(there, e)

# --- Friends ---

# What the arm is made of, for friends who see the arm on the player. Where the arm is goes with the player's hands (snap_hands in mate.gd).
func tells() -> void:
	if not arena or not arena.coop:
		return
	arena.coop.net.tell(hold, said())

func said() -> Array:
	return [] if how == "" else said_of(arm, arm.size * way_of(arm).big)

static func said_of(limb: Dictionary, big: float) -> Array:
	return [limb.upper.what, limb.lower.what, big, bits_of(limb.upper.cells), bits_of(limb.lower.cells)]

# An arm lies here in one piece, so the arm lies at the friends' too, with the same holes: friends would only have found bits of the arm.
static func tells_lies(where: Node3D, limb: Dictionary, at: Transform3D, speed: Vector3) -> void:
	if where.coop and not where.quiet:
		where.coop.net.tell("lies", said_of(limb, limb.size) + [limb.who, limb.i, at.origin, at.basis.orthonormalized().get_euler(), speed.limit_length(20)])

# And the friends' games do this with the message.
static func lies_too(where: Node3D, v: Array) -> void:
	if v.size() != 10 or not where.coop.fits(v.slice(5), [TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_VECTOR3]):
		return
	var limb := heard(v.slice(0, 5))
	if not limb or v[6] not in [3, 5, 11, 12] or where.get_tree().get_nodes_in_group("arms").any(func(o: Node) -> bool: return o.get_meta("arm").who == v[5] and o.get_meta("arm").i == v[6]):
		return
	var e: Node3D = where.coop.anyone(v[5])
	var whole := []
	var was_quiet: bool = where.quiet
	where.quiet = true
	if e and e.pieces.size() >= e.own and not e.giant and v[6] < e.pieces.size(): # and the arm isn't on the enemy any more
		var lower: Dictionary = e.pieces[e.lower_of(v[6])]
		if not lower.has("gone"):
			e.vanish(lower)
		var piece: Dictionary = e.pieces[v[6]]
		limb.upper.hinge = piece.hinge
		limb.lower.hinge = lower.hinge
		whole = [limb.upper, limb.lower]
		if not piece.has("gone") and piece.has("cells") and piece.cells.size() == limb.upper.cells.size():
			for i: int in piece.cells.size():
				piece.cells[i] = piece.cells[i] & ~limb.upper.cells[i] & 1
			Gore.measure(piece)
			Wounds.redraw(e, v[6])
	limb.merge({who = v[5], i = v[6], kind = limb.kind.trim_suffix("_raw")}, true)
	limb.does = does_of(limb.kind)
	if limb.does:
		var b := lay(where, limb, Transform3D(Basis.from_euler(v[8]).scaled_local(Vector3.ONE * limb.size), v[7]), v[9])
		lie_there(where, b, limb)
		if whole:
			whole.map(Gore.measure)
			where.rest.keep(b, e, v[6], whole)
	where.quiet = was_quiet

# Both pieces of the arm, as a falling body. at: where the upper piece is.
static func lay(where: Node3D, limb: Dictionary, at: Transform3D, speed: Vector3) -> RigidBody3D:
	var root := Node3D.new()
	where.game.add_child(root)
	root.transform = at
	for name: String in ["upper", "lower"]:
		limb[name].mesh = MeshInstance3D.new()
		root.add_child(limb[name].mesh)
	limb.lower.mesh.position.y = -(limb.upper.size.y + limb.lower.size.y) / 2
	limb.lower.stale = 1 # so that the lower piece is drawn from the piece's blocks
	var b: RigidBody3D = where.add_gib(limb.upper, limb.upper.cells, speed, [limb.lower])
	limb.lower.erase("stale")
	root.queue_free()
	return b

static func bits_of(cells: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize((cells.size() + 7) / 8)
	for i in cells.size():
		out[i / 8] |= cells[i] << (i % 8)
	return out

# What arm a friend said the arm is, or nothing if the message makes no sense.
static func heard(v: Array) -> Dictionary:
	if v.size() != 5 or not v[0] is Array or not v[1] is Array or not v[2] is float or not v[3] is PackedByteArray or not v[4] is PackedByteArray:
		return {}
	var limb := {size = clampf(v[2], 0.3, 2.5), kind = str(v[0][0]) if v[0] else "", does = ""}
	for k in 2:
		var what: Array = v[k]
		if what.size() != 3 or not what[0] is String or not what[1] is int or not what[2] is String or what[2].rstrip("01") != ["arm", "hand"][k]:
			return {}
		if what[0] not in Bodies.SKINS or what[1] < 0 or what[1] >= Bodies.LOOKS + Bodies.GUISES.size():
			return {}
		var piece := copy(Bodies.model(what[0], what[1], what[2]))
		piece.what = what
		if v[3 + k].size() != (piece.cells.size() + 7) / 8:
			return {}
		for i: int in piece.cells.size():
			piece.cells[i] = piece.solid[i] & (v[3 + k][i / 8] >> (i % 8) & 1)
		limb[["upper", "lower"][k]] = piece
	return limb

# The same arm, with less of the arm left: the pieces are only drawn again. False for another arm.
static func thins(from: Dictionary, to: Dictionary, loose: Array) -> bool:
	if not from or not to or from.upper.what != to.upper.what:
		return false
	for k in 2:
		if loose[k]:
			Gore.dress(loose[k].get_child(0), to[["upper", "lower"][k]], to[["upper", "lower"][k]].cells)
	return true

# One of the arm's two pieces, as friends see the piece.
static func piece_of(limb: Dictionary, name: String) -> Node3D:
	var root := Node3D.new()
	if limb:
		var m := MeshInstance3D.new()
		m.material_override = Arena.flesh
		m.scale = Vector3.ONE * limb.size
		m.mesh = limb[name].get("mesh")
		Gore.dress(m, limb[name], limb[name].cells)
		root.add_child(m)
	return root

# The blocks in `cells` aren't joined to the rest of the piece any more. If the piece is an arm, shot through at the shoulder, all that hangs from the blocks
# falls with the blocks, in one piece.
static func falls(e: Node3D, i: int, cells: PackedByteArray, speed: Vector3) -> void:
	var piece: Dictionary = e.pieces[i]
	var with := []
	if i in [3, 5, 11, 12] and e.is_arm(i):
		var lower: Dictionary = e.pieces[e.lower_of(i)]
		if not lower.has("gone") and Gore.holds({cells = cells, dims = piece.dims, size = piece.size}, piece.mesh.to_local(lower.mesh.global_transform * lower.hinge)):
			with = [lower]
	var b: RigidBody3D = e.arena.add_gib(piece, cells, speed, with)
	if with:
		var fell := piece.duplicate()
		fell.cells = cells
		Gore.measure(fell)
		comes_off(b, e, i, [fell] + with, speed)
		e.arena.rest.keep(b, e, i, [fell] + with)
		e.vanish(with[0])

# The arm leaves some blocks on the enemy, so friends have to be told what kind of arm fell.
static func comes_off(b: RigidBody3D, e: Node3D, i: int, with: Array, speed: Vector3) -> void:
	tag(b, e, i, with)
	if b and b.has_meta("arm"):
		tells_lies(e.arena, b.get_meta("arm"), with[0].mesh.global_transform, speed)

# An arm out of nothing, for the console and the tests: the arm comes down there as if the arm had just been shot off.
static func out_of_nothing(where: Node3D, kind: String, at: Vector3) -> RigidBody3D:
	var limb := {kind = kind, who = 0, i = 3, size = 1.32 if kind == "brute" else 1.0, does = does_of(kind)}
	var what := randi() % Bodies.LOOKS
	for k in 2:
		var piece := copy(Bodies.model(kind, what, ["arm0", "hand0"][k]))
		piece.what = [kind, what, ["arm0", "hand0"][k]]
		limb[["upper", "lower"][k]] = piece
	var b := lay(where, limb, Transform3D(Basis.from_euler(Vector3(PI / 2, randf() * TAU, 0)).scaled_local(Vector3.ONE * limb.size), at), Vector3.UP * 2)
	lie_there(where, b, limb)
	return b

# The player has the arm on already. Only for tests and pictures.
func puts_on_at_once(kind: String) -> void:
	var b := out_of_nothing(arena if arena else me.arena, kind, me.position + Vector3.UP)
	arena = me.arena
	arm = b.get_meta("arm").duplicate()
	b.remove_from_group("arms")
	b.queue_free()
	butcher()
	look = built(arm)
	arena.game.add_child(look)
	how = "on"
	t = 9.0
	up = 1.0
	wet = 6
