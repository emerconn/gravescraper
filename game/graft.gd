extends RefCounted
# Somebody else's arm. You shoot it off, kick it up off the floor, push your own arm into it like a sleeve and nail it on with the grip
# of your gun. It's the very one that came off, block for block, with your holes in it, and how strong it is, is how much of it is
# left. V is that arm: a brute's is a haymaker with all of you behind it (keep V down, and you jump and bring it down on everybody
# around you), a runner's tears whoever you look at. There's no clock. Every blow knocks blocks off it, meat first, until you're
# swinging a bone, and that breaks off in somebody's face. Keep F down and you tear it off yourself.
# An ordinary one is only something to beat them with: that's club.gd.
#
# One of these is `graft` in player.gd. Loose arms know what they are (`tag`), F takes hold of one (grabs.gd), and `dress` lays both
# pieces over your left arm after limbs.gd has put that where it belongs. So whatever else wants your left hand (holds.gd) has it, and
# this is only what the arm looks like then: its fist is where yours is. When nothing does, it moves by itself, late, because it's heavy
# (`flow`), and it's longer: your hand ends in its elbow. You never see where it begins, that's behind your eyes.

const Arena := preload("res://game/arena.gd")
const Gore := preload("res://game/gore.gd")
const Bodies := preload("res://game/bodies.gd")
const Tint := preload("res://game/tint.gd")
const Holds := preload("res://game/holds.gd")
const Limbs := preload("res://game/limbs.gd")
const Club := preload("res://game/club.gd")
# Whose are worth nailing on. does: fist or claws. blows: how many a whole one lasts. big: times as big as on them. takes: seconds
# to get it on. hurts: a blow, times toughness. stiff: how fast it goes where you want it, and damp: how little it swings after that.
const WAYS := {
	brute = {does = "fist", blows = 12, big = 0.98, takes = 1.6, hurts = 320, stiff = 70, damp = 9.5},
	boss = {does = "fist", blows = 14, big = 0.8, takes = 1.7, hurts = 420, stiff = 62, damp = 9},
	hurler = {does = "fist", blows = 14, big = 0.72, takes = 1.7, hurts = 420, stiff = 62, damp = 9},
	gargoyle = {does = "fist", blows = 9, big = 1.12, takes = 1.45, hurts = 240, stiff = 84, damp = 11},
	runner = {does = "claws", blows = 20, big = 1.3, takes = 1.15, hurts = 90, stiff = 170, damp = 17},
}
const STONE := 1.7 # times as hard, if you broke it off while it was still stone
const RAGS := 0.3 # with less of it left than this it's no use to anybody
const MOST := 8 # that lie there for that long
const LIES := 45.0 # seconds one that's worth it lies there. Everything else is gone after 10
const HEARS := 14.0 # metres from which it comes to you. From floor 3 on it gives up after a while and goes to the grave with the others (rest.gd)
const CALLS := 13.0 # and until you've nailed one on, an arrow shows you where it is
const FLAT := Vector3(1, 0, 1)
const GLOVE := 0.1 # how far your fist is past your wrist
# Putting it on, as shares of `takes`: your boot kicks it up, it's in the air, your arm goes in, and the nails.
const STEPS := {kick = 0.03, up = 0.08, caught = 0.27, inside = 0.4, nails = [0.52, 0.69, 0.86], hits = 0.05}
const ACROSS := [Vector3(-0.02, -0.33, -0.52), Vector3(0.7, 0.3, -0.62)] # held up in front of you: where your wrist is, and where its forearm points
const REST := {fist = [Vector3(-0.43, -0.52, -0.42), Vector3(0.02, 0.62, -0.78)], claws = [Vector3(-0.36, -0.44, -0.42), Vector3(0.05, 0.6, -0.8)]}
const CARRIED := {fist = [Vector3(-0.44, -0.6, -0.36), Vector3(0.2, 0.1, -0.97)], claws = [Vector3(-0.38, -0.52, -0.42), Vector3(0.22, 0.12, -0.97)]} # nobody about: low, but you know it's there
const ROOT := Vector3(-0.36, -0.44, 0.22) # where it begins, as your eyes see it: behind them
const HANGS := Vector3(-0.3, -0.84, 0.04) # out of your way, while you aim or run
const CRADLE := [Vector3(-0.2, -0.36, -0.4), Vector3(0.7, 0.16, -0.7)] # under your gun, while you reload it
# Each blow: when, where your wrist is, and where its forearm points, as your eyes see it.
const WINDS := [[0.0, Vector3(-0.42, -0.36, -0.28), Vector3(-0.4, 0.3, -0.8)], [0.17, Vector3(-0.52, -0.2, 0.02), Vector3(-0.85, 0.3, 0.42)]]
const HAYMAKER := [[0.0, Vector3(-0.52, -0.3, 0.0), Vector3(-0.5, 0.3, 0.8)], [0.1, Vector3(-0.42, -0.2, -0.5), Vector3(0.66, 0.03, -0.75)], [0.27, Vector3(-0.2, -0.45, -0.45), Vector3(0.95, -0.2, -0.35)], [0.42, Vector3(-0.32, -0.66, -0.34), Vector3(0.6, -0.5, -0.6)]]
# A hook, from behind your shoulder: when, where its elbow is, which way its forearm points from there, and which way its upper arm goes
# back. At MEETS its knuckles are wherever the face is. All of it comes in from the left, so nothing is in front of what you hit.
const HOOK := [[-0.17, Vector3(-0.5, -0.5, -0.3), Vector3(-0.2, 0.5, -0.8), Vector3(-0.1, -0.6, 0.8)], [-0.07, Vector3(-0.8, -0.3, 0.0), Vector3(-0.5, 0.3, 0.8), Vector3(0.6, -0.3, 0.7)], [0.0, Vector3(-0.84, -0.24, 0.0), Vector3(-0.45, 0.25, 0.85), Vector3(0.6, -0.2, 0.7)],
	[0.055, Vector3(-0.9, -0.16, -0.4), Vector3(0.1, 0.06, -1), Vector3(-0.2, -0.3, 0.9)], [0.1, Vector3(-0.44, -0.12, -0.75), Vector3(0.62, 0.15, -0.77), Vector3(-0.8, -0.42, 0.42)], [0.16, Vector3(-0.4, -0.13, -0.78), Vector3(0.67, 0.13, -0.73), Vector3(-0.8, -0.42, 0.42)],
	[0.26, Vector3(-0.2, -0.38, -0.6), Vector3(0.96, -0.15, -0.25), Vector3(-0.85, -0.45, 0.3)], [0.42, Vector3(-0.36, -0.85, -0.36), Vector3(0.6, -0.5, -0.6), Vector3(-0.5, -0.6, 0.6)]]
const OVERHEAD := [Vector3(-0.68, -0.06, -0.72), Vector3(0.3, 0.92, -0.2), Vector3(-0.6, -0.75, 0.3)] # the same for your fist in the air
const DOWN := [Vector3(-0.18, -0.42, -0.62), Vector3(0.12, -0.62, -0.78), Vector3(-0.5, -0.6, 0.62)] # and in the floor
const RAISED := [[0.0, Vector3(-0.52, -0.2, -0.1), Vector3(-0.3, 0.9, 0.2)], [0.16, Vector3(-0.42, 0.02, -0.5), Vector3(0.14, 0.95, -0.3)], [0.5, Vector3(-0.42, 0.08, -0.46), Vector3(0.1, 0.95, -0.12)]]
const POUND := [[0.0, Vector3(-0.1, -0.36, -0.55), Vector3(0.1, -0.62, -0.78)], [0.34, Vector3(-0.12, -0.46, -0.5), Vector3(0.1, -0.7, -0.7)]]
const SLASHES := [[0.0, Vector3(-0.42, -0.12, -0.24), Vector3(-0.7, 0.6, -0.4)], [0.05, Vector3(-0.44, -0.08, -0.26), Vector3(-0.75, 0.6, -0.3)], [0.1, Vector3(-0.16, -0.14, -0.55), Vector3(0.0, 0.14, -1)], [0.15, Vector3(0.06, -0.2, -0.48), Vector3(0.9, -0.12, -0.45)],
	[0.22, Vector3(0.1, -0.12, -0.42), Vector3(0.86, 0.4, -0.35)], [0.28, Vector3(-0.1, -0.2, -0.55), Vector3(0.0, -0.05, -1)], [0.34, Vector3(-0.36, -0.28, -0.4), Vector3(-0.92, -0.25, -0.35)]]
const POSES := {winds = WINDS, haymaker = HAYMAKER, raised = RAISED, pound = POUND, slashes = SLASHES}
const OVER := {haymaker = 0.62, pound = 0.75, slashes = 0.46} # and when you can hit again
const MEETS := 0.1 # seconds until your knuckles are in a face
const STAYS := 0.075 # and how long they stay there before he flies
const HOLDS_BACK := [0.17, 0.27] # seconds: let go of V before the second and it's a haymaker, or you jump
const REACH := {fist = 3.3, claws = 2.7}
const LEAP := 6.4 # metres a second, up
const AROUND := 4.2 # metres the ground shakes, from a jump. From further up it's more
const JUMPS := 1.15 # metres that is
const COSTS := {fist = 0.15, claws = 0.1} # of your breath. Without any it's half as strong, and slow
const PULLS := 0.17 # seconds a nail, to tear it off again
const SQUEEZES := 0.24
const SHREDS := 1.5 # times what a slash does: with less health than that they lose what it meets
const TEACHES := 3 # blows that met somebody, until nobody tells you about V any more
const POUNDS := 2 # and about keeping it down

var me: CharacterBody3D
var arena: Node3D
var arm := {} # what you have: does, kind, i, who, size, upper and lower (pieces for gore.gd), meat (blocks still to go)
var how := "" # taking it, on, or nothing
var t := 0.0 # since that began
var struck := 0 # nails that are in
var was_health := 0
var began: Array[Transform3D] = [] # where both pieces lay
var blow := "" # what your arm is in the middle of, one of POSES
var since := 9.0 # and since when
var since_was := 9.0
var asked := false # V, a little too early
var hand := Arena.Player.Spring.new(150, 17) # where your wrist is, as your eyes see it
var points := Arena.Player.Spring.new(70, 9) # and where its forearm points
var up := 0.0 # 0 hanging at your side, 0.5 carried low, 1 in front of you
var wakes := 0.0 # seconds it stays up
var small := 1.0 # and less of it when both your hands are busy right before your eyes
var bent := 0.0 # 0: longer than yours, with your hand in its elbow. 1: its fist is where yours is
var look: Node3D # both pieces, in the world
var next_twitch := 2.0
var mood := "" # what it does by itself when it's quiet: points, or feels
var mood_for := 0.0
var next_mood := 5.0
var kin: Node3D # whom it means
var dragged := 0.0 # metres, since it last left something on the floor
var wet := 0.0 # how many marks there's still blood for
var scrapes := 0.0
var squeezing := -1.0 # seconds since your fist began to close round a throat
var clock := randf() * 9
var tip := Vector3.ZERO
var braced := 0.0 # how far your gun lies on it, for a reload
var prey: Variant = null # whom you're about to hit
var stuck := 0.0 # seconds your knuckles still are in his face
var met := false
var broke := false # that blow has gone through something already
var tired := false # you had no breath for it
var top := 0.0 # how high up you've been, before you bring it down
var pulling := 0.0 # seconds at this nail

func _init(player: CharacterBody3D) -> void:
	me = player

# --- Loose arms ---

# This has just come off somebody. with: the pieces that hang together there, from the top.
static func tag(b: RigidBody3D, e: Node3D, i: int, with: Array) -> void:
	if not b or i < 2 or with.size() < 2 or not e.is_arm(i) or i in [8, 10, 13, 14] or not with[0].has("what") or not with[1].has("what"):
		return
	if e.tag and b.get_tree().get_nodes_in_group("arms").any(func(o: Node) -> bool: return o.get_meta("arm").who == e.tag and o.get_meta("arm").i == i): # a friend has said so already
		return
	var it := {kind = e.kind, who = e.tag, i = i, size = e.size, does = WAYS.get(e.kind, {}).get("does", "club"), upper = copy(with[0]), lower = copy(with[1])}
	if share(it) < RAGS:
		it.does = "club"
	if it.does == "club" and e.kind not in Club.KINDS:
		return
	lie_there(e.arena, b, it)

static func lie_there(where: Node3D, b: RigidBody3D, it: Dictionary) -> void:
	b.set_meta("arm", it)
	b.set_meta("fore", b.get_child(1).get_child(-1)) # before anything else hangs on it
	b.add_to_group("arms")
	if it.does == "club":
		return
	var all := b.get_tree().get_nodes_in_group("arms").filter(func(o: Node) -> bool: return o.has_meta("worth"))
	if all.size() >= MOST: # the one that has been there longest is as good as any other bit now
		all[0].remove_meta("worth")
		all[0].remove_from_group("arms")
		if not all[0].has_meta("stray"):
			all[0].create_tween().tween_callback(all[0].queue_free).set_delay(4.0)
	b.set_meta("worth", true) # nothing else pushes it out (gib_body in arena.gd)
	var life: Variant = b.get_meta("life") if b.has_meta("life") else null
	if life is Tween:
		life.kill()
		life = b.create_tween() # rest.gd ends that one, if it's to go to the grave when you don't want it
		life.tween_callback(b.queue_free).set_delay(LIES)
		b.set_meta("life", life)
	var lives := Loose.new()
	lives.arena = where
	b.add_child(lives)

# What one that lies there is now: shots have made holes in those that crawl (rest.gd).
static func it_of(b: Node3D) -> Dictionary:
	var it: Dictionary = b.get_meta("arm")
	if b.has_meta("stray") and b.get_meta("stray").bones.size() > 1:
		for k in 2:
			var cells: PackedByteArray = b.get_meta("stray").bones[k].get("cells", PackedByteArray())
			var piece: Dictionary = it[["upper", "lower"][k]]
			if cells.size() == piece.cells.size():
				piece.cells = cells.duplicate()
	return it

static func copy(piece: Dictionary) -> Dictionary:
	var it := {}
	for key: String in ["what", "size", "dims", "solid", "paint", "root", "full", "stuff"]:
		if piece.has(key):
			it[key] = piece[key]
	it.paint = piece.paint.duplicate() # it gets blood on it
	it.cells = piece.get("cells", piece.solid).duplicate()
	it.cuts = piece.get("cuts", []).duplicate()
	return it

# How much of it there is, 0-1. Its fist counts for more than where it was nailed on.
static func share(it: Dictionary) -> float:
	return (it.lower.cells.count(1) * 2.0 / it.lower.full + it.upper.cells.count(1) * 1.0 / it.upper.full) / 3

static func part_of(piece: Dictionary) -> float:
	return float(piece.cells.count(1)) / maxi(piece.full, 1)

static func way_of(it: Dictionary) -> Dictionary:
	return WAYS.get(it.kind, WAYS.brute)

static func is_stone(it: Dictionary) -> bool:
	return it.upper.what[0] == "gargoyle"

# One that lies there hasn't understood yet. It gropes about, and when it hears you it comes: turns its hand to you, takes hold of the
# floor and hauls itself along, with what's left in it pumping out behind.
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
		if b.position.y < Arena.floor_y(arena.wave) - 12: # it fell off the tower
			b.remove_from_group("arms")
			b.queue_free()
			return
		if not b.has_meta("worth") or b.has_meta("stray") and not b.get_meta("stray").is_yours(): # it's off to the grave, or something has hold of it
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
			shape = CollisionShape3D.new() # or it would lie in the floor
			shape.shape = BoxShape3D.new()
			shape.shape.size = lower.size * m.scale * 0.8
			b.add_child(shape)
			shape.transform = m.transform.orthonormalized() * Transform3D(rest.basis.orthonormalized(), rest.origin * m.scale)
		next -= delta
		var slow := b.linear_velocity.length() < 1.2
		if lands and slow:
			lands = false
			arena.play("thud", b.position, randf_range(1.25, 1.5), -5)
			if hops % 2 == 0:
				arena.apart = true # friends see one of their own
				arena.spray(shoulder(b), Vector3.UP * 0.8 - palm(b), 0.4)
				arena.apart = false
		if next <= 0:
			next = randf_range(0.4, 0.75) * (1 + t * 0.03) if randf() > 0.12 else randf_range(1.0, 1.7) # and then it listens
			bend.speed.x += randf_range(9, 17)
			if slow:
				hauls(b)
		bend.step(Vector3(0.1, 0, 0), delta)
		fore.transform = rest * Transform3D(Basis(Vector3.RIGHT, clampf(bend.at.x, -0.3, 1.5)), Vector3.ZERO).translated_local(-hinge).translated(hinge)

	# Which way its hand points, across the floor.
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
		if arena.player.last.lies() and to and (to * FLAT).length() < 2.4: # they're dragging you: on your lap it would be between you and them
			to = -to
		if to == Vector3.ZERO or (to * FLAT).length() < 1.3 and not arena.player.last.lies(): # it has you, or nobody's there
			b.apply_impulse(Vector3(randfn(0, 0.4), randf_range(0.6, 1.3), randfn(0, 0.4)) * b.mass, Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)))
			return
		var way := (to * FLAT).normalized()
		b.angular_velocity = Vector3.UP * clampf(palm(b).signed_angle_to(way, Vector3.UP) * 3.6, -7, 7)
		if arena.is_roof(b.position + way * 0.7): # it doesn't fall off for you
			b.linear_velocity = way * randf_range(1.5, 2.3) + Vector3.UP * randf_range(1.0, 1.5)
			hops += 1
			lands = true

static func fore_of(b: Node3D) -> Node3D:
	return b.get_meta("fore")

# --- For grabs.gd ---

func worn() -> bool:
	return how == "on"

func fist() -> bool:
	return how == "on" and arm.does == "fist"

# Whether something else moves your hand. For holds.gd's tests, like a throat.
var over: bool:
	get: return not own()

func lying(clubs: bool) -> Array:
	return me.get_tree().get_nodes_in_group("arms").filter(func(b: RigidBody3D) -> bool: return b.is_inside_tree() and not b.is_queued_for_deletion() and b.visible and not (b.has_meta("stray") and b.get_meta("stray").mood in ["sinks", "burnt", "floats", "borrowed"]) \
		and absf(b.global_position.y - me.position.y) < 1.5 and (b.get_meta("arm").does == "club") == clubs)

# How far from the middle of your view it lies, in radians.
func beside(b: Node3D) -> float:
	return (-me.camera.global_basis.z).angle_to(b.global_position - me.camera.global_position)

# The one you'd nail on now.
func finds(near: float, ahead: float) -> Node3D:
	return null if how == "taking" or not me.fall.armed() or blow != "" else me.grabs.closest(lying(false), near, ahead)

# One you'd beat them with. Only if you look right at it: they lie about everywhere.
func finds_club(near: float, ahead: float) -> Node3D:
	return null if how != "" or me.holds.has("axe") or not me.fall.armed() else me.grabs.closest(lying(true).filter(func(b: Node3D) -> bool: return beside(b) < 0.36), near, ahead)

func prompt(b: Node3D) -> String:
	var it: Dictionary = b.get_meta("arm")
	return "[F] Nail this one on instead" if how == "on" else "[F] Nail its claws on" if it.does == "claws" else "[F] Nail the stone arm on" if is_stone(it) else "[F] Nail this arm on"

# What you left of it, and how to do better.
func quality(b: Node3D) -> Array[String]:
	var it := it_of(b)
	var hand := part_of(it.lower)
	var what := "claws" if it.does == "claws" else "fist"
	if hand > 0.93:
		return ["clean off at the shoulder" if part_of(it.upper) > 0.3 else "not much of a shoulder, but the %s whole" % ("claws are" if what == "claws" else "fist is")]
	return [("you shot holes in the %s. Aim for the shoulder" if hand > 0.6 else "you've left little of the %s. Aim for the shoulder") % what]

# Until you've done it once, you're shown where one lies.
func points_out() -> Node3D:
	if how != "" or not arena or arena.over or arena.hud.learnt("nailed") > 0:
		return null
	return me.grabs.closest(lying(false), CALLS, -1.0)

func takes_club(b: RigidBody3D) -> void:
	var it := it_of(b)
	var left := share(it)
	var worn := 0 if left > 0.75 else 1 if left > 0.5 else 2
	var club := Club.new(me, "arm%d" % int(it.i == 5), Club.code_for(it.kind, it.upper.what[1], int(it.i == 5)) + worn, b.get_child(1).global_transform.orthonormalized())
	if club.over:
		return
	arena.play("cloth_grab", null, 1.1)
	off_the_floor(b)

# It's yours now, for everybody.
func off_the_floor(b: RigidBody3D) -> void:
	var it: Dictionary = b.get_meta("arm")
	b.remove_from_group("arms")
	b.remove_from_group("gibs")
	b.queue_free()
	if arena.coop:
		arena.coop.net.tell("arm", [it.who, it.i])

func takes(b: RigidBody3D) -> void:
	if not me.holds.free_for("nails"):
		return
	var it := it_of(b)
	var m: Node3D = b.get_child(1)
	var fore := fore_of(b)
	if arm:
		falls_off(me.basis * Vector3(-1.6, 1.5, -0.6) + me.velocity)
	me.holds.take("nails", self)
	if me.axe: # that stays in your belt until you ask for it
		me.axe.wanted = false
	arm = it.duplicate()
	began.clear()
	began.append(m.global_transform)
	began.append(fore.global_transform)
	var at_once: Array = [m.mesh, fore.mesh]
	off_the_floor(b)
	how = "taking"
	t = 0.0
	struck = 0
	blow = ""
	since = 9.0
	asked = false
	was_health = me.health
	bent = 0.0
	up = 1.0
	hand.at = Vector3(-0.3, -0.5, -0.3)
	hand.speed = Vector3.ZERO
	points.at = Vector3(0, 0.1, -1)
	points.speed = Vector3.ZERO
	butcher()
	look = built(arm, at_once)
	arena.game.add_child(look)
	look.hide()
	me.limbs.hold_on(palm, "fist")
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
	for i: int in arm.upper.cells.size(): # it's a mess where it came off, and it has run down from there
		var at: Vector3i = Gore.grid(arm.upper.dims).at[i]
		var runs: float = [0.12, 0.2, 0.32, 0.55, 0.9][clampi(at.y + 5 - arm.upper.dims.y, 0, 4)]
		if not is_stone(arm) and randf() < runs:
			arm.upper.paint[i] = Tint.dim(Tint.wet("5e0c0a"), randf_range(0.7, 1.35))
	arm.each = maxi(ceili(full / float(way.blows - 2)), 1)
	arm.whole = [maxi(arm.lower.full, 1), maxi(arm.upper.full, 1)]
	arm.bone = 0 # blows it has taken with nothing left on it

func meat() -> int:
	return arm.meat[0].size() + arm.meat[1].size()

# How hard it hits, 0-1. It's the fist that counts.
func strength() -> float:
	return lerpf(0.45, 1.0, clampf((0.75 * arm.meat[0].size() / arm.whole[0] + 0.25 * arm.meat[1].size() / arm.whole[1]) * 1.25, 0, 1))

# --- What it looks like ---

# Both pieces of it: "upper" and "lower", which dress puts in their place. at_once: meshes that are there already.
static func built(it: Dictionary, at_once := [null, null]) -> Node3D:
	var root := Node3D.new()
	var all: Array[String] = ["upper", "lower"]
	for k in 2:
		var m := MeshInstance3D.new()
		m.name = all[k]
		m.top_level = true
		m.material_override = Arena.flesh
		m.mesh = at_once[k]
		root.add_child(m)
		it[all[k]].mesh = m
		Gore.dress(m, it[all[k]], it[all[k]].cells)
		var more := Node3D.new() # what isn't one of its blocks
		more.name = "more"
		m.add_child(more)
	if it.does == "claws":
		for k in 4: # they were always there. Now you see them
			var claw := single(claw_boxes(k))
			claw.name = "claw%d" % k
			root.get_node("lower/more").add_child(claw)
	return root

# All of these boxes in one mesh.
static func single(root: Node3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Arena.merge(root).mesh
	root.free()
	return m

static func claw_boxes(k: int) -> Node3D:
	var root := Node3D.new()
	var x := (k - 1.5) * 0.047
	var long := 1.0 - absf(k - 1.4) * 0.14
	for b: Array in [["6a5a48", Vector3(0.034, 0.07, 0.04), Vector3(x, -0.21, -0.03)], ["b9a684", Vector3(0.028, 0.1 * long, 0.034), Vector3(x * 1.15, -0.28, -0.045)], ["d8cba6", Vector3(0.022, 0.1 * long, 0.026), Vector3(x * 1.25, -0.28 - 0.09 * long, -0.072)], ["efe6c8", Vector3(0.014, 0.06 * long, 0.018), Vector3(x * 1.3, -0.28 - 0.155 * long, -0.105)]]:
		var one := Arena.mesh_box(b[1], Arena.matte(Color(b[0])), b[2])
		one.rotation.x = -0.24 * absf(b[2].y + 0.2) * 5
		root.add_child(one)
	return root

static func nail_model() -> Node3D:
	var root := Node3D.new()
	for b: Array in [["4a4d50", Vector3(0.024, 0.024, 0.17), Vector3(0, 0, 0.085)], ["7b8084", Vector3(0.07, 0.07, 0.022), Vector3.ZERO], ["5c6063", Vector3(0.044, 0.044, 0.018), Vector3(0, 0, -0.016)]]:
		root.add_child(Arena.mesh_box(b[1], Arena.matte(Color(b[0])), b[2]))
	return root

# Where a nail goes: on the side you see, round your elbow.
static func nail_at(size: Vector3, k: int) -> Vector3:
	return Vector3([-0.22, 0.24, -0.1][k] * size.x, [-0.3, -0.14, 0.06][k] * size.y, -size.z / 2)

static func nail_in(size: Vector3, k: int, big: float, claws: bool) -> MeshInstance3D:
	var n := single(nail_model())
	n.name = "nail%d" % k
	n.scale = Vector3.ONE / big * (0.8 if claws else 1.25)
	n.position = nail_at(size, k) - Vector3(0, 0, 0.015)
	return n

func add_nail(k: int) -> void:
	var n := nail_in(arm.upper.size, k, arm.size * way_of(arm).big, arm.does == "claws")
	look.get_node("upper/more").add_child(n)
	n.position.z -= 0.115

# Along this line, with its top towards your shoulder and its front up.
static func along(from: Vector3, to: Vector3, right: Vector3, big: float) -> Transform3D:
	var y := (from - to).normalized()
	var x := right - y * right.dot(y)
	x = x.normalized() if x.length() > 0.05 else y.cross(Vector3.UP).normalized()
	return Transform3D(Basis(x, y, x.cross(y)).scaled_local(Vector3.ONE * big), (from + to) / 2)

# The upper one, from there to there. It's meat, so it stretches a little.
func sleeve(from: Vector3, to: Vector3, right: Vector3, big: float) -> Transform3D:
	var t := along(from, to, right, big)
	var fill := clampf(from.distance_to(to) / (arm.upper.size.y * big), 0.8, 1.7)
	return Transform3D(t.basis.scaled_local(Vector3(1, fill, 1)), to + (from - to).normalized() * arm.upper.size.y * big * fill / 2)

# Every frame, once your arms are where they belong (limbs.gd).
func dress() -> void:
	if not look:
		return
	look.visible = how != "" and me.suit == null and me.limbs.arms[1][1].visible
	for name: String in ["upper", "lower"]:
		arm[name].mesh.visible = look.visible
	if not look.visible:
		return
	var eyes: Transform3D = me.camera.global_transform
	var big: float = arm.size * way_of(arm).big
	var fore: Node3D = me.limbs.arms[1][1]
	var elbow: Vector3 = fore.global_transform * Vector3(0, 0, -Limbs.FORE / 2)
	var wrist: Vector3 = fore.global_transform * Vector3(0, 0, Limbs.FORE / 2)
	var goes := (wrist - elbow).normalized()
	var right: Vector3 = eyes.basis.x
	var long: float = arm.upper.size.y * big
	var longer: float = arm.lower.size.y * big
	var way: Vector3 = (eyes.basis * points.at).normalized()
	var joint := wrist + goes * GLOVE
	var a: Transform3D
	var b: Transform3D
	var root: Vector3 = eyes * ROOT # it always goes on to where you can't see it any more
	if me.reach.much > 0: # with your shoulder against the mystery box: from there, and over all of your own arm
		var yours: Vector3 = eyes.affine_inverse() * me.limbs.arms[1][0].global_transform * Vector3(0, 0, -Limbs.UPPER / 2)
		root = root.lerp(eyes * Vector3(yours.x * 0.5 - 0.16, -0.62, maxf(yours.z, -0.4) + 0.62), me.reach.much)
		me.limbs.arms[1][0].hide()
		me.limbs.cape.hide()
	a = sleeve(root, joint, right, big)
	b = along(joint - way * 0.05 * big, joint + way * (longer - 0.05 * big), right, big)
	if bent > 0: # its fist where yours is, and the rest of it behind that
		var u := smoothstep(0, 1, bent)
		var end := wrist + goes * GLOVE * 1.5
		a = a.interpolate_with(sleeve(root, end - goes * longer * small * 0.9, right, big * small), u)
		b = b.interpolate_with(along(end - goes * longer * small, end, right, big * small), u)
	if blow in ["winds", "haymaker", "raised", "pound"]:
		var there := swung(eyes, long, longer, big)
		a = a.interpolate_with(there[0], there[2])
		b = b.interpolate_with(there[1], there[2])
		if there[2] > 0.3:
			for n: Node3D in me.limbs.arms[1] + [me.limbs.palm]:
				n.hide()
	if how == "taking":
		var u := clampf((t / takes_for() - STEPS.up) / (STEPS.caught - STEPS.up), 0, 1)
		look.visible = t / takes_for() >= STEPS.up
		if u < 1: # up off your boot, turning over
			var arc := Vector3.UP * sin(u * PI) * 0.35
			var e := u * u * (3 - 2 * u)
			a = began[0].interpolate_with(a, e).translated(arc)
			b = began[1].interpolate_with(b, e).translated(arc)
		var into := 1 - smoothstep(STEPS.caught, STEPS.inside, t / takes_for()) # your arm isn't in it yet
		a.origin += goes * 0.3 * into
		b.origin += goes * 0.3 * into
	arm.upper.mesh.global_transform = a
	arm.lower.mesh.global_transform = b
	tip = b * Vector3(0, -arm.lower.size.y / 2, 0)

# In the iron coffin nobody draws your arms.
func hides() -> void:
	if look:
		for m: Node3D in [look, arm.upper.mesh, arm.lower.mesh]:
			m.hide()

func takes_for() -> float:
	return way_of(arm).takes

# --- Where your own arm is, while it's this one that moves it ---

# In limbs.gd's terms: your fist, in the world.
func palm() -> Transform3D:
	var eyes: Transform3D = me.camera.global_transform
	var wrist: Vector3 = eyes * hand.at
	var elbow: Vector3 = me.limbs.fold(-1, wrist, (eyes.basis * Vector3(-0.5, -0.55, 0.8)).normalized())[1]
	var goes := (wrist - elbow).normalized()
	return Transform3D(Basis.looking_at(goes, Vector3.UP if absf(goes.y) < 0.95 else eyes.basis.z), wrist + goes * 0.06)

# It's yours to move, and nobody else's.
func own() -> bool:
	return how != "" and (how == "taking" or me.holds.has("graft")) and not (me.fall.hand and me.fall.side() < 0)

static func key(poses: Array, at: float) -> Array:
	var i := 1
	while i < poses.size() - 1 and at > poses[i][0]:
		i += 1
	var u := clampf(inverse_lerp(poses[i - 1][0], poses[i][0], at), 0, 1)
	return [poses[i - 1][1].lerp(poses[i][1], u), poses[i - 1][2].lerp(poses[i][2], u)]

# Every frame, before your arms are drawn: where it wants to be, and how far it has got.
func flow(delta: float) -> void:
	if how == "":
		return
	delta = minf(delta, 0.05)
	var way := way_of(arm)
	bent = move_toward(bent, float(not own()), delta / 0.16)
	small = move_toward(small, 0.56 if me.holds.both_hands() or me.reach.much > 0 else 0.86, delta * 3)
	braced = move_toward(braced, float(cradling()), delta / 0.16)
	var eyes: Transform3D = me.camera.global_transform
	var to: Array = REST[arm.does].duplicate()
	var firm := 1.0
	var long: float = arm.lower.size.y * arm.size * way.big
	if how == "taking":
		to = ACROSS.duplicate() if t / takes_for() > STEPS.caught * 0.7 else [Vector3(-0.2, -0.44, -0.46), Vector3(0.1, -0.2, -0.95)]
		firm = 2.0
	elif blow in POSES:
		to = key(POSES[blow], since + (Engine.get_physics_interpolation_fraction() / 60 if stuck <= 0 else 0.0))
		firm = 16.0 if blow != "winds" else 5.0
	elif pulling > 0: # held against you, and it doesn't want to go
		to = [Vector3(-0.26, -0.33, -0.5) + Vector3(randfn(0, 0.006), randfn(0, 0.006), 0), Vector3(0.5, 0.42, -0.75)]
		firm = 2.0
	elif cradling():
		to = CRADLE.duplicate()
		firm = 1.6
	elif me.last.lies(): # out to your left on the floor, and it comes along behind: anywhere else it would bury your gun
		var turn := Basis(Vector3.UP, eyes.basis.get_euler().y)
		var low: float = me.position.y + 0.14 - eyes.origin.y
		to = [eyes.affine_inverse() * (eyes.origin + turn * Vector3(-0.42, low + 0.1, -0.16)), eyes.basis.inverse() * (turn * Vector3(-0.8, -0.06, -0.42 + sin(clock * 5) * 0.06))]
		firm = 2.0
	elif shields():
		to = [Vector3.ZERO, against_the_light(eyes)]
		to[0] = to[1] * 0.98 + Vector3(-0.16, -0.02, 0) # where its fist goes
		to[1] = (to[0] - Vector3(-0.36, -0.42, -0.3)).normalized()
		to[0] -= to[1] * long
		firm = 0.5
	else:
		var away: bool = me.aim > 0 or me.dash >= 0.4 or Input.is_action_pressed("aim") # even with a gun you can't aim like that
		up = move_toward(up, 0.0 if away else 1.0 if wakes > 0 or mood else 0.5, delta / (0.3 if away or wakes > 0 else 0.7))
		var bob := Vector3(cos(me.bob) * 0.024, absf(sin(me.bob)) * 0.03, sin(me.bob) * 0.03) * minf(me.pace, 1.4)
		var carried: Array = CARRIED[arm.does]
		if mood:
			to = wants(eyes, long)
		to[0] += bob + Vector3(0, sin(me.breath - 0.6) * 0.008 + me.heave * 0.02, 0) + me.arms.at * 1.2 + me.shove.at * 0.5
		to[1] = Basis.from_euler(Vector3(me.wrist.at.x, me.wrist.at.y, 0) * 1.6) * to[1] + Vector3(cos(me.bob) * 0.06, sin(me.bob * 2) * 0.05, 0) * me.pace
		if up < 1:
			var low := hangs(eyes)
			var other: Array = [carried[0] + bob * 1.6, carried[1] + Vector3(cos(me.bob) * 0.09, sin(me.bob * 2) * 0.05, 0) * me.pace]
			to = between(low, other, up * 2) if up < 0.5 else between(other, to, up * 2 - 1)
	points.stiff = way.stiff
	points.damp = way.damp
	hand.step(to[0], delta, firm)
	points.step(to[1].normalized(), delta, firm)

static func between(a: Array, b: Array, u: float) -> Array:
	var e := smoothstep(0, 1, u)
	var from: Vector3 = a[1].normalized()
	var to: Vector3 = b[1].normalized()
	return [a[0].lerp(b[0], e), from.slerp(to, e) if from.dot(to) > -0.99 else to]

# A blow with all of you behind it: where both pieces of it are, in the world, and how much of that counts. It isn't laid over your own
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
			pose = blend(blend(pose, OVERHEAD, smoothstep(0, 0.15, at)), DOWN, smoothstep(-2.5, -LEAP, me.velocity.y)) # it's down when you are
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
	if stuck > 0: # and it goes on pushing
		joint += way * (STAYS - stuck) * 0.8 + Vector3(randfn(0, 0.006), randfn(0, 0.006), 0)
	var a := sleeve(joint + pose[2].normalized() * long * 1.6, joint, Vector3.RIGHT, big)
	var b := along(joint - way * 0.05 * big, joint + way * (longer - 0.05 * big), Vector3.RIGHT, big)
	return [eyes * a, eyes * b, counts]

static func blend(a: Array, b: Array, u: float) -> Array:
	return [a[0].lerp(b[0], u), a[1].normalized().slerp(b[1].normalized(), u), a[2].normalized().slerp(b[2].normalized(), u)]

static func on_the_way(at: float) -> Array:
	var i := 1
	while i < HOOK.size() - 1 and at > HOOK[i][0]:
		i += 1
	var u := clampf(inverse_lerp(HOOK[i - 1][0], HOOK[i][0], at), 0, 1)
	return blend(HOOK[i - 1].slice(1), HOOK[i].slice(1), u if i == 4 else smoothstep(0, 1, u))

# It isn't quite dead, and when it's quiet it does what it likes: it feels along your gun and closes round it, or it points at one of
# its own, behind however many walls. In your eyes' terms.
func wants(eyes: Transform3D, long: float) -> Array:
	if mood == "points" and is_instance_valid(kin):
		var way: Vector3 = (eyes.basis.inverse() * (kin.position + Vector3.UP - eyes.origin)).normalized()
		if way.z > -0.25: # behind you
			way = Vector3(signf(way.x) * 0.95, way.y * 0.5 + 0.1, -0.25 if way.x > 0 else 0.1).normalized()
		way = (way + Vector3(sin(clock * 31), cos(clock * 27), 0) * 0.02).normalized() # it's as stiff as a dog's tail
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

# At your side, with its knuckles on the floor behind you. In your eyes' terms.
func hangs(eyes: Transform3D) -> Array:
	var turn := Basis(Vector3.UP, me.rotation.y)
	var swings := sin(me.bob) * 0.12 * minf(me.pace, 1.3)
	var at: Vector3 = eyes.origin + turn * (HANGS + Vector3(0, 0, -swings))
	var long: float = arm.lower.size.y * arm.size * way_of(arm).big
	var high: float = at.y - GLOVE - me.position.y
	var down := Vector3.DOWN
	if high < long * 1.12: # it's too long for you
		var c := clampf(high / long, 0, 1)
		down = Vector3.DOWN * c + turn * Vector3(-0.5, 0, -0.85).lerp(Vector3(-0.15, 0, 1), minf(me.pace * 1.4, 1)).normalized() * sqrt(1 - c * c)
	return [eyes.affine_inverse() * at, (eyes.basis.inverse() * (down + turn * Vector3(0, 0, -swings))).normalized()]

# --- Sixty times a second ---

func step(delta: float) -> void:
	arena = me.arena
	clock += delta
	if how == "":
		return
	t += delta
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
	if not me.holds.has("graft"): # something else had your hand
		if me.holds.free_for("graft") and me.reloading <= 0 and not me.suit and (not me.fall.spared() or me.last.lies()) and me.stowed < 0.3:
			me.holds.take("graft", self)
			me.limbs.hold_on(palm, "fist")
			hand.at = me.camera.global_transform.affine_inverse() * me.limbs.arms[1][1].global_position
			hand.speed = Vector3.ZERO
		elif squeezing >= 0:
			squeeze(delta)
		if not me.holds.has("graft"):
			blow = ""
			mood = ""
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
	if how == "on" and blow == "": # or that was its last blow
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
		arena.play("twitch", null, randf_range(0.8, 1.1), -5)
	if mood == "" and next_mood <= 0:
		mood = "points" if finds_kin() and randf() < 0.65 else "feels"
		mood_for = 0.0
		arena.play("clench", null, 0.7, -1)
	if mood == "":
		return
	var was := mood_for
	mood_for += delta
	if mood == "feels" and was < 1.75 and mood_for >= 1.75: # it has it, and wants to see what it does
		arena.play("glove", null, 0.7, 2)
		arena.play("clench", null, 0.9, 1)
		me.arms.speed += Vector3(-0.55, 0.25, 0.3)
		points.speed += Vector3(0, -1.5, 0)
	if mood == "points" and (not is_instance_valid(kin) or kin.health <= 0):
		mood_for = maxf(mood_for, 2.7)
	if mood_for >= 2.7: # you shake it down again
		mood = ""
		next_mood = randf_range(9, 17)
		me.body.speed += Vector3(-0.35, -0.3, 0.1)
		me.torso.speed.y += 0.9
		hand.speed += Vector3(-0.8, -2.6, 0.6)
		points.speed += Vector3(-2, -4, 0)
		arena.play("sleeve", null, 0.8, 14)
		arena.drip(tip, 0.25)

# Whom it would like to be with: its own kind first.
func finds_kin() -> bool:
	kin = null
	var near := 45.0
	for e: Node3D in me.get_tree().get_nodes_in_group("enemies"):
		var far: float = e.position.distance_to(me.position) * (0.4 if e.kind == arm.kind else 1.0)
		if far < near and absf(e.position.y - me.position.y) < 4 and not e.giant:
			near = far
			kin = e
	return kin != null

# F, kept down: you pull out the nails, one by one, and it lies there again.
func pulls(delta: float) -> void:
	if not Input.is_action_pressed("use") or me.holds.has("axe") or me.last.lies() or me.grabs.what != "" or me.grabs.pressed < 0.24 or me.grabs.pressed > 3 or me.held_for > 0:
		pulling = 0.0
		return
	pulling += delta
	me.shake = maxf(me.shake, 0.12)
	if pulling < PULLS:
		return
	pulling = 0.01
	var left := look.get_node("upper/more").get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	if left.size() > 0:
		var n: Node3D = left[-1]
		var at := n.global_position
		arena.toss(n, me.camera.global_basis * Vector3(randf_range(-1, 1.5), randf_range(2.5, 4), -1.5) + me.velocity, "brass")
		n.free()
		arena.play("nail_slip", null, 0.9 + 0.12 * (3 - left.size()), 3)
		if not is_stone(arm):
			arena.spray(at, Vector3.UP + ahead() * 0.4, 0.8)
		me.shake = maxf(me.shake, 0.4)
		me.neck.speed += Vector3(0.5, randf_range(-0.4, 0.4), 0.4)
		me.body.speed += Vector3(0.1, 0.4, 0.4)
		hand.speed += Vector3(0, 1.1, 0.7)
	if left.size() <= 1:
		arena.play("belly_hand", null, 1.15, 3)
		arena.play("rip", null, 0.8, 1)
		me.body.speed += Vector3(0.4, 0.3, 1.3)
		me.neck.speed += Vector3(1.2, -0.5, -0.5)
		arena.hud.learn.call("torn")
		falls_off(me.basis * Vector3(-0.7, 2.2, -2.4) + me.velocity)

# Its own knuckles on your side of a wall.
func touches_wall(delta: float) -> void:
	if up < 0.7 or blow or mood:
		return
	var eyes: Transform3D = me.camera.global_transform
	var from: Vector3 = eyes * Vector3(-0.2, -0.25, 0)
	var to: Vector3 = tip - from
	var hit: Dictionary = arena.ray(from, from + to * 1.04, Arena.WORLD)
	if not hit:
		return
	var deep := to.length() * 1.04 - from.distance_to(hit.position)
	var off: Vector3 = eyes.basis.inverse() * hit.normal
	points.at = (points.at + off * deep * 1.5).normalized()
	hand.at += off * deep * 0.4
	scrapes -= delta * me.velocity.length()
	if scrapes <= 0 and me.velocity.length() > 1.5:
		scrapes = 0.35
		stains(hit.position + hit.normal * 0.01, hit.normal, randf_range(0.14, 0.3))
		var grit = arena.burst(hit.position + hit.normal * 0.05, Color("8a8278") if not is_stone(arm) else Color("ffd890"), 5, 0.03)
		grit.direction = hit.normal
		if randf() < 0.5:
			arena.play("grit", null, randf_range(0.7, 0.9), -9)

# A smear, as long as it's wet: a few after each blow and no more, or your own trail would wipe out what you did up here (SPLATS).
func stains(at: Vector3, normal: Vector3, size: float) -> void:
	if wet > 0:
		wet -= 1
		arena.splat(at, normal, size, Color("4e0a08"), randf_range(0.3, 0.7))

# It's longer than you're tall enough for: while you run or aim, its knuckles are on the floor.
func drags(delta: float) -> void:
	if up > 0.25 or arm.does != "fist" or not me.is_on_floor():
		return
	dragged += (me.velocity * FLAT).length() * delta
	if dragged < 0.5:
		return
	dragged = 0.0
	var under: Dictionary = arena.ray(tip + Vector3.UP * 0.4, tip + Vector3.DOWN * 0.4, Arena.SOLID)
	if not under:
		return
	stains(under.position + Vector3.UP * 0.01, Vector3.UP, randf_range(0.16, 0.34))
	arena.play("gravel", null, randf_range(1.0, 1.2), -13) # at your own side. Never "drag" or "scrape" (APPROACH in sfx.gd): those are somebody coming up behind you
	points.speed += Vector3(randfn(0, 0.6), randf_range(0.2, 1.0), 0)
	var dust = arena.burst(under.position + Vector3.UP * 0.05, Color("6f675b"), 5, 0.07)
	dust.direction = Vector3.UP
	dust.fastest = 1.4
	dust.shrinks = true

# --- Putting it on ---

func reached(what: float) -> bool:
	return t >= what * takes_for() and t - me.get_physics_process_delta_time() < what * takes_for()

func put_on() -> void:
	me.cooldown = maxf(me.cooldown, 0.15) # your gun has something else to do
	me.held_for = 0
	me.draw = 0
	if reached(STEPS.kick):
		me.body.speed += Vector3(0.1, -0.5, 0.5)
		me.neck.speed.x -= 0.6
	if reached(STEPS.up):
		arena.play("punt", null, 1.15, -2)
		arena.spray(began[0].origin, Vector3.UP, 0.7)
	if reached(STEPS.caught):
		arena.play("cloth_grab", null, 0.85, 2)
		me.body.speed.y -= 0.6
	if reached((STEPS.caught + STEPS.inside) / 2): # in it goes
		arena.play("belly_hand", null, 0.9, 3)
		arena.play("gulp", null, 0.8, 1)
		me.body.speed += Vector3(-0.3, 0.1, -0.7)
		me.neck.speed += Vector3(-0.5, 0.4, 0.5)
		me.shake = maxf(me.shake, 0.3)
	if reached(STEPS.inside): # and all that was in there comes out at the other end
		arena.spray(tip, me.camera.global_basis * points.at, 1.8)
		arena.play("gut", null, 1.1)
	for k in 3:
		if reached(STEPS.nails[k] - 0.1):
			add_nail(k)
			arena.play("whip", null, 1.3, -6)
		if reached(STEPS.nails[k]):
			drives_in(k)
	if t >= takes_for():
		has_it()

func drives_in(k: int) -> void:
	struck = k + 1
	var n: Node3D = look.get_node("upper/more/nail%d" % k)
	n.position.z += 0.115
	var at: Vector3 = n.global_position
	arena.play("hammer_blow", null, 1.25 + k * 0.08, -1)
	arena.play("spike", null, 0.9 + k * 0.05, 2)
	if k == 2:
		arena.play("crack", null, 0.9)
	arena.spray(at, (Vector3.UP * 0.6 + ahead()).normalized(), 0.9)
	var sparks = arena.burst(at, Color("ffd890"), 6, 0.016)
	sparks.fastest = 4
	me.shake = maxf(me.shake, 0.5)
	me.body.speed += Vector3(0, -0.5, -0.1)
	me.neck.speed += Vector3(-0.8, 0.2, randf_range(-0.3, 0.3))
	hand.speed += Vector3(0.1, -1.0, 0.1)
	points.speed += Vector3(0, 2.0, 0)

func has_it() -> void:
	me.holds.end("nails")
	how = "on"
	t = 0.0
	since = 9.0
	wakes = 3.0
	next_mood = randf_range(4, 8)
	mood = ""
	wet = 6
	me.holds.take("graft", self)
	me.limbs.hold_on(palm, "fist")
	arena.hud.learn.call("nailed")
	arena.play("clench", null, 0.8, 3) # it shows it to you
	points.speed += Vector3(-2.2, 5, 1.5)
	hand.speed += Vector3(-0.6, 1.2, 0)
	me.body.speed.y += 0.5
	if not is_stone(arm):
		arena.bleed(arm.upper.mesh, Vector3(0, arm.upper.size.y / 2, -arm.upper.size.z / 3), Vector3.UP, 2.6)
		arena.bleed(arm.upper.mesh, Vector3(0, -arm.upper.size.y / 3, arm.upper.size.z / 2), Vector3.BACK, 4.0)
	tells()

# --- For holds.gd ---

func still() -> bool:
	if how == "taking":
		return me.health >= was_health and me.dodging <= 0
	return how == "on"

# Something stronger has you. If it isn't on yet, it lies there again.
func let_go() -> void:
	me.limbs.lets_go()
	blow = ""
	asked = false
	stuck = 0.0
	mood = ""
	if how == "taking":
		arena.play("slip", null, 0.8, 2)
		falls_off(me.basis * Vector3(-0.4, 1.2, -1.6))

# When there's somebody to hit, or you've just got it, and never over what F is about to buy.
func says() -> String:
	if how != "on" or me.last.lies() or me.blow < 1 or blow or mood or shields() or pulling > 0 or me.aim > 0 or me.grabs.what not in ["", "throat"]:
		return ""
	if t < 5 or wakes > 0: # until you've really done it, and met somebody with it
		if arena.hud.learnt("met " + arm.does) < TEACHES:
			return {fist = "[V] Punch enemies with the big fist", claws = "[V] Slash enemies with the claws"}[arm.does]
		if arm.does == "fist" and arena.hud.learnt("pounds") < POUNDS:
			return "[V] Keep it down: jump, and slam the floor"
	if arena.hud.learnt("torn") < 1 and t > 12 and wakes <= 0 and up <= 0.5 and me.grabs.what == "":
		return "[F] Keep it down: tear the arm off"
	return ""

func more() -> Array:
	return ["a head or a leg, wherever you look"] if says() == "[V] Slash enemies with the claws" else []

# --- It comes off again ---

# It lies there with whatever is left of it.
func falls_off(speed: Vector3) -> void:
	if not arm:
		return
	if look and arm.upper.mesh.is_inside_tree():
		if how == "taking" and t / takes_for() < STEPS.up: # you never got it off the floor
			arm.upper.mesh.global_transform = began[0]
			arm.lower.mesh.global_transform = began[1]
		if arm.upper.cells.count(1) and arm.lower.cells.count(1):
			var b: RigidBody3D = arena.add_gib(arm.upper, arm.upper.cells, speed, [arm.lower])
			if b and share(arm) >= RAGS * 0.5:
				var it := {kind = arm.kind, who = arm.who, i = arm.i, size = arm.size, does = arm.does, upper = copy(arm.upper), lower = copy(arm.lower)}
				lie_there(arena, b, it)
				tells_lies(arena, it, arm.upper.mesh.global_transform, speed)
	gone()

func gone() -> void:
	if look:
		look.queue_free()
	look = null
	arm = {}
	how = ""
	blow = ""
	squeezing = -1.0
	stuck = 0.0
	pulling = 0.0
	mood = ""
	me.holds.end("nails")
	me.holds.end("graft")
	if me.limbs.place.is_valid() and me.limbs.place.get_object() == self:
		me.limbs.lets_go()
	tells()

# A friend was faster. If you both have it in your hands, it's whoever came first into the game.
func somebody_took(who: int, i: int, from := 0) -> void:
	for b: Node in me.get_tree().get_nodes_in_group("arms"):
		var it: Dictionary = b.get_meta("arm")
		if it.who == who and it.i == i:
			b.remove_from_group("arms")
			b.queue_free()
	if how == "taking" and arm.who == who and arm.i == i and from < arena.coop.net.me:
		me.limbs.lets_go()
		gone()

# What a blow does to it. much: 1 for an ordinary one. dir: which way the pieces fly.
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
		Gore.measure(piece)
		Gore.dress(piece.mesh, piece, piece.cells)
		if gone_from[k] > 2:
			arena.add_gib(piece, off, dir * randf_range(2, 6) + Vector3(randfn(0, 1.5), randf_range(1.5, 4), randfn(0, 1.5)))
	var bits = arena.burst(tip, Color("8d8f88") if is_stone(arm) else Color("7a1410"), 12, 0.06)
	bits.shine = 0
	bits.fastest = 6
	bits.life = 0.8
	bits.direction = dir
	if arm.does == "claws": # its claws stay in them, one by one
		var left: float = float(arm.meat[0].size()) / arm.whole[0]
		for k in 4:
			look.get_node("lower/more/claw%d" % k).visible = left > [0.16, 0.04, 0.34, 0.52][k]
	if meat() <= 0: # that's all the meat there was
		arena.play("knee_break", null, 1.3, 2)
	tells()

func spent() -> bool:
	return meat() <= 0 and arm.bone >= 2

# The last blow. Half of it stays in his face, and the rest falls off you.
func breaks(e: Variant) -> void:
	arena.play("grind_bone", null, 1.2, 4)
	arena.play("split", null, 1.1, 3)
	arena.play("crack", null, 0.7, 4)
	me.shake = maxf(me.shake, 0.9)
	me.body.speed += Vector3(0.4, -0.3, -0.7)
	var white = arena.burst(tip, Color("d8cdb0"), 26, 0.045)
	white.fastest = 7
	white.life = 0.9
	if e is Node3D and is_instance_valid(e) and e.pieces.size() >= 11 and not e.giant:
		var into: Dictionary = e.pieces[1] if not e.pieces[1].has("gone") else e.pieces[0]
		if not into.has("gone"):
			var stays := MeshInstance3D.new()
			stays.mesh = arm.lower.mesh.mesh
			stays.material_override = Arena.flesh
			stays.scale = Vector3.ONE * arm.size * way_of(arm).big / e.size * 0.8
			into.mesh.add_child(stays)
			stays.position = Vector3(0.05, 0.03, -into.size.z / 2 - 0.12)
			stays.rotation = Vector3(-PI / 2 + 0.3, 0.3, 0.5)
	elif arm.lower.cells.count(1):
		arena.add_gib(arm.lower, arm.lower.cells, -me.camera.global_basis.z * 5 + Vector3.UP * 3)
	if arm.upper.cells.count(1): # the sleeve
		arena.add_gib(arm.upper, arm.upper.cells, me.basis * Vector3(-1.4, 1.6, -1.2) + me.velocity)
	for n: Node in look.get_node("upper/more").get_children():
		arena.toss(n, me.basis * Vector3(randf_range(-2, 0), randf_range(1, 3), randf_range(-2, 0)), "brass")
	gone()

# --- V ---

func hit() -> bool:
	if how != "on":
		return true
	if blow and since < OVER.get(blow, 9.0):
		asked = asked or blow in OVER and since > OVER[blow] - 0.25
		return true
	begins()
	return true

func begins() -> void:
	tired = me.winded or me.stamina < 0.06 # like any other blow, only half as strong
	if me.winded and me.stamina < 0.05:
		me.stamina = 0.05
	me.stamina -= COSTS[arm.does]
	if me.reloading > 0 and me.heat < 1: # you can't do both
		me.reloading = 0
	me.rested = 0
	since = 0.0
	stuck = 0.0
	wakes = 4.0
	mood = ""
	if tired:
		arena.play("gasp", null, 0.9)
	match arm.does:
		"fist": # your whole body goes back first
			blow = "winds"
			me.body.speed += Vector3(-0.5, -0.25, 1.0)
			me.torso.speed.y += 2.6
			me.neck.speed += Vector3(0.5, 0.9, 0.7)
			arena.play("heavy_swing", null, 0.9)
		"claws":
			blow = "slashes"
			me.body.speed += Vector3(-0.3, 0, 0.3)
			me.torso.speed.y += 1.2
			arena.play("whip", null, 1.15, 1)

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
				me.body.speed += Vector3(0.6, 0.1, -1.6)
				me.torso.speed.y -= 5.0
				me.neck.speed += Vector3(-0.3, -1.6, -1.2)
				arena.play("whip", null, 0.6, 3)
			elif since >= HOLDS_BACK[1]:
				blow = "raised"
				since = 0.0
				me.body.speed += Vector3(0.2, 0.9, 0.4)
				me.neck.speed += Vector3(1.4, 0, 0.3)
				if me.is_on_floor(): # both feet leave the floor
					me.velocity.y = LEAP * (0.8 if tired else 1.0)
					me.velocity += ahead() * 2.0
					arena.play("steel_leap", null, 1.3, -4)
				arena.play("heavy_swing", null, 0.7, 2)
		"haymaker":
			if prey == null and since < MEETS:
				var all := there(REACH.fist)
				prey = all[0] if all else null
			if crossed(MEETS - 0.035): # whatever is in the way goes first
				broke = smashes(ahead(), me.camera.global_position + ahead() * 1.5 - Vector3.UP * 0.3, 2.4)
			if crossed(MEETS):
				meets()
				met = stuck > 0
				if not met:
					punches()
			elif met and stuck <= 0: # and off he goes
				met = false
				punches()
		"raised": # already falling, you come down as hard as you fall
			top = maxf(top, me.position.y)
			if since > 0.2 and me.is_on_floor():
				blow = "pound"
				since = 0.0
				pounds(clampf(sqrt(maxf(top - me.position.y, 0) / JUMPS), 0.75, 1.9))
			elif since > 4: # there's no floor any more
				blow = ""
		"slashes":
			if crossed(0.1):
				slashes(0)
			if crossed(0.2) and blow:
				me.torso.speed.y += 2.4
				arena.play("whip", null, 1.3, 1)
			if crossed(0.28) and blow:
				slashes(1)
	if blow in OVER and since >= OVER[blow]:
		blow = ""

func ahead() -> Vector3:
	return -me.basis.z

# Everybody your fist gets to, whoever is nearest to you and to where you look first.
func there(reach: float) -> Array:
	var all: Array = me.in_front("enemies", reach).filter(func(e: Node3D) -> bool: return e != me.leech and (e.giant or absf(e.position.y - me.position.y) < 2.2) and gets_to(e))
	var first := func(e: Node3D) -> float:
		var way: Vector3 = ((e.nearest_to(me.position) if e.boss else e.position) - me.position) * FLAT
		return way.length() + way.angle_to(ahead()) * 1.2
	all.sort_custom(func(a: Node3D, b: Node3D) -> bool: return first.call(a) < first.call(b))
	return all

# Never through a wall. Crates and doors break before it gets that far (smashes).
func gets_to(e: Node3D) -> bool:
	var from: Vector3 = me.position + Vector3.UP * minf(1.25, me.EYES)
	var to: Vector3 = e.nearest_to(me.position) if e.boss else e.middle()
	return arena.ray(from, to.lerp(from, 0.05), Arena.WORLD).is_empty()

func worth(e: Node3D) -> float:
	return way_of(arm).hurts * sqrt(e.toughness(maxi(arena.wave, 1))) * strength() * (0.5 if tired else 1.0) * (STONE if is_stone(arm) else 1.0)

# How far up somebody has to fly from here to go over the edge, if there's one.
func over_edge(out: Vector3) -> bool:
	for far: float in [3.0, 6.0, 9.0]:
		var from: Vector3 = me.position + Vector3.UP * 0.7
		var hit: Dictionary = arena.ray(from, from + out * far, Arena.WORLD)
		if hit:
			return arena.is_low_edge(hit.position + out * 0.1)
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

# Your knuckles are in his face, and stay there for a moment: long enough to see it.
func meets() -> void:
	var out := ahead()
	for g: RigidBody3D in me.in_front("gibs", 2.6):
		g.apply_central_impulse((out * 6 + Vector3.UP * 3) * g.mass)
	var all := there(REACH.fist)
	if not all:
		return
	if not is_instance_valid(prey) or prey not in all:
		prey = all[0]
	arena.hud.learn.call("met fist")
	stuck = STAYS
	var at: Vector3 = prey.middle() + Vector3.UP * 0.3
	lands(1.0)
	arena.hud.hit_marker(true)
	arena.play("gut", at, 0.75, 4)
	arena.play("crack", at, 0.75, 3)
	if arena.coop:
		arena.coop.net.tell("heard", ["slam", at, 1.1, 2.0])
	if prey.pieces.size() >= 11 and not prey.giant and prey.rising <= 0:
		prey.jolt += Vector3(-0.7, randf_range(-0.4, 0.4), randf_range(-0.3, 0.3)) # its head goes back first

# All of you behind it.
func punches() -> void:
	var out := ahead()
	me.body.speed += Vector3(0.3, -0.5, -1.2)
	me.neck.speed += Vector3(-0.8, -0.6, -0.8)
	for e: Node3D in me.in_front("bodies", 3.0).slice(0, 3):
		if e.rising <= 0:
			e.limp()
			e.shove(out * 9 + Vector3.UP * 4)
			e.wound(0, Vector3(0.05, 0.05, -0.1), 90)
	var all := there(REACH.fist)
	if is_instance_valid(prey) and prey in all: # the one you saw it meet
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
			arena.crater(wall.position, wall.normal, out, true)
			lands(0.8)
			wear(wall.normal)
			if spent():
				breaks(null)
		else: # it takes you along
			me.velocity += out * 3.0 + me.basis.x * 2.0
			me.neck.speed += Vector3(-0.6, -1.2, -1.6)
			me.body.speed += Vector3(0.8, -0.5, -0.4)
		return
	var far := over_edge(out)
	for k in all.size():
		var e: Node3D = all[k]
		if k == 0:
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

# It lands, and you feel it.
func lands(hard: float) -> void:
	me.shake = maxf(me.shake, 1.25 * hard)
	me.velocity *= 0.35
	hand.speed += Vector3(0, 0.3, 1.6) * hard
	points.speed += Vector3(-1.5, 0.5, 2.0) * hard
	me.arms.speed += Vector3(0.1, -0.5, 0.8) * hard
	me.wrist.speed += Vector3(1.2, 1.0, -1.4) * hard
	arena.play("slam", null, 1.12, 2 * hard)
	arena.play("collision", null, 0.75, 3 * hard)

func knocks_away(e: Node3D, out: Vector3, far: bool) -> void:
	var at: Vector3 = e.middle() + Vector3.UP * 0.3
	arena.spray(at + out * 0.4, (out + Vector3.UP * 0.35).normalized(), 3.0) # behind him, so you see him go
	var hurts := int(worth(e))
	if e.giant:
		e.bash(me.position)
		e.hurt(hurts)
		return
	if e.pieces.size() < 11: # a crow, or what gets out of them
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
	e.hurt(mini(hurts, int(e.max_health * 1.12)) if not e.slams else hurts) # it flies away in one piece, and comes apart where it lands
	e.launch(out, maxf(fast, 20.5)) # nothing less moves a brute
	e.shove(out * fast + Vector3.UP * high)
	e.kick = Vector3.ZERO
	if far: # nothing of it catches on the parapet
		var ids: Array = e.parts.map(func(b: RigidBody3D) -> int: return b.get_instance_id())
		for b: RigidBody3D in e.parts:
			b.collision_mask = 0
		me.get_tree().create_timer(0.45, false).timeout.connect(func() -> void:
			for id: int in ids:
				var b: Variant = instance_from_id(id)
				if b:
					b.collision_mask = Arena.SOLID | Arena.ROOF)
	e.impact = e.max_health
	var id: int = e.get_instance_id()
	me.get_tree().create_timer(0.1, false).timeout.connect(func() -> void: # and whoever stands behind it goes over like a skittle
		var it: Variant = instance_from_id(id)
		if it:
			it.bowls = 0.8)

# One after the other, as it gets to them. All at once would take a frame.
func after(secs: float, e: Node3D, way: Vector3, power: float, hurts: int) -> void:
	var id: int = e.get_instance_id()
	me.get_tree().create_timer(secs, false).timeout.connect(func() -> void:
		var it: Variant = instance_from_id(id)
		if it and it.health > 0:
			arena.hurl(it, way, power, mini(hurts, int(it.max_health * 1.1)) if not it.slams else hurts)) # whole, or there's nothing to see fly

# Down on everybody around you. hard: 1 from a jump, more from further up.
func pounds(hard: float) -> void:
	var out := ahead()
	var at: Vector3 = me.position + out * 1.1
	var around := AROUND * sqrt(hard)
	var all: Array = there(around + 0.6) + arena.near(me.position, around * 0.75).filter(func(e: Node3D) -> bool: return e != me.leech and absf(e.position.y - me.position.y) < 1.6 and gets_to(e))
	arena.crater(at + Vector3.UP * 0.02, Vector3.UP, Vector3.DOWN, true)
	arena.dig(at, 1.1 * hard)
	arena.play("fists", null, 0.95 / sqrt(hard), 3 + 1.5 * hard)
	arena.play("crater", null, 1.05 / sqrt(hard), 1 + hard)
	if arena.coop:
		arena.coop.net.tell("heard", ["fists", at, 0.95, 4.0])
	lands(1.2)
	me.shake = maxf(me.shake, 1.7 * minf(hard, 1.4))
	me.body.speed += Vector3(0, -3.2 * minf(hard, 1.4), -0.6)
	me.neck.speed += Vector3(-2.2, 0, 0.4)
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
		elif seen.size() == 1 and off.length() < 2.4 and e.pieces.size() >= 11 and not e.slams: # under it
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

# Claws go into whatever you look at, one of them at a time: his face, a leg, or an arm and half of the rest. It only comes off if he's
# nearly done for (`SHREDS`), or nobody would need anything else.
func slashes(k: int) -> void:
	var across: Vector3 = me.camera.global_basis * Vector3([1.0, -1.0][k], -0.12, 0)
	var normal: Vector3 = (me.camera.global_basis * Vector3([0.12, -0.12][k], 1, 0)).normalized()
	me.body.speed += Vector3([0.4, -0.4][k], -0.1, -0.6)
	me.torso.speed.y -= [2.4, -2.4][k]
	me.neck.speed += Vector3(-0.3, -[0.6, -0.6][k], -[0.5, -0.5][k])
	var all := there(REACH.claws).slice(0, 1)
	arena.rest.reaped(REACH.claws, across)
	for e: Node3D in me.in_front("bodies", 2.2).slice(0, 1):
		if e.rising <= 0 and e.is_in_group("bodies") and e.pieces.size() < e.own + 6 and not all:
			e.slice(Plane(normal, me.blade_through(e)), across)
	if not all:
		return
	if k == 0:
		arena.hud.learn.call("met claws")
	me.shake = maxf(me.shake, 0.45)
	hand.speed += Vector3(0, 0, 0.8)
	arena.play("slice", null, randf_range(0.95, 1.1), 1)
	arena.play("rip", null, 1.2)
	for e: Node3D in all:
		claws(e, across, normal)
	wear(-across * 0.6 + Vector3.UP * 0.5)
	if spent():
		breaks(all[0])

# Four furrows, and he's still alive. A blade's deep cut would take his head off after all (gash).
func rakes(e: Node3D, plane: Plane, across: Vector3) -> void:
	var from: Vector3 = me.camera.global_position
	var head := false
	for k: float in [-0.25, -0.08, 0.08, 0.25]:
		var hit: Dictionary = e.struck(from, (plane.project(e.pieces[0].mesh.global_position) + across * k * e.size - from).normalized())
		if hit and not (head and hit.piece == 1):
			head = head or hit.piece == 1
			e.wound(hit.piece, hit.on_piece, 20)

func claws(e: Node3D, across: Vector3, normal: Vector3) -> void:
	arena.hud.hit_marker(false)
	var hurts := int(worth(e))
	if e.giant:
		e.bash(me.position)
		e.hurt(hurts)
		return
	if e.pieces.size() < 11:
		e.halve(Vector3.ZERO, normal, across, 9999, 6.0)
		return
	var plane := Plane(normal, me.blade_through(e))
	arena.spray(e.middle() + Vector3.UP * 0.4, (across + Vector3.UP * 0.4).normalized(), 2.0)
	if e.boss or e.slams or e.rising > 0 or e.kind == "gargoyle" and e.crust > 0 or worth(e) * SHREDS < e.health:
		e.hurt(hurts)
		if e.rising <= 0 and e.health > 0:
			rakes(e, plane, across)
			if not e.boss:
				e.stagger(across, 7)
		return
	var eyes: Vector3 = me.camera.global_position
	var way: Vector3 = -me.camera.global_basis.z
	var far: float = ((e.position - eyes) * FLAT).length()
	var high: float = (eyes.y + way.y / maxf(Vector2(way.x, way.z).length(), 0.2) * far - e.position.y) / e.size
	if high > 1.22 and not e.pieces[1].has("gone") and not e.crawling:
		e.sever(1, across * 5 + Vector3.UP * 4)
		e.lose(1)
		arena.bleed(e.pieces[0].mesh, Vector3(0, 0.24, 0), Vector3.UP, 1.5)
		return
	var goes: Array = ([2, 4, 7, 9] if high < 0.72 else [3, 5]).filter(func(i: int) -> bool: return not e.pieces[i].has("gone"))
	if goes:
		var i: int = goes[0] if across.dot(e.basis.x) > 0 else goes[-1]
		e.sever(i, across * 4 + Vector3.UP * 3)
		e.lose(i)
	e.hurt(hurts)
	if e.health <= 0 and e.is_in_group("bodies") and e.rising <= 0 and high >= 0.72:
		e.slice(plane, across)
	elif e.health > 0:
		e.stagger(across, 6)

# --- Round a throat (throat.gd) ---

# V, with one of them in that fist: it closes.
func squeezes(e: Variant) -> bool:
	if not fist() or not is_instance_valid(e) or e.boss:
		return false
	if squeezing < 0:
		squeezing = 0.0
		arena.play("squeeze", null, 1.2, 2)
		arena.play("choke_back", e.mouth(), e.throat * 1.25, 3)
		me.body.speed.z += 0.4
	return true

func squeeze(delta: float) -> void:
	var before := squeezing
	squeezing += delta
	if not me.holds.has("throat") or not is_instance_valid(me.holds.on.throat.it):
		squeezing = -1.0
		return
	var th: RefCounted = me.holds.on.throat
	var e: Node3D = th.it
	e.jolt += Vector3(randfn(0, 0.12), randfn(0, 0.12), randfn(0, 0.12))
	me.shake = maxf(me.shake, 0.25)
	if before < SQUEEZES and squeezing >= SQUEEZES:
		squeezing = -1.0
		var at: Vector3 = e.pieces[1].mesh.global_position
		arena.hud.hit_marker(true)
		arena.play("crack", at, 0.8, 4)
		arena.play("squash", at, 1.0, 4)
		arena.spray(at, Vector3.UP, 3.0)
		arena.spray(at, (me.basis.z + Vector3.UP * 0.6).normalized(), 2.4)
		arena.spray(at, ahead(), 2.4)
		me.shake = maxf(me.shake, 0.8)
		me.neck.speed += Vector3(0.8, 0, 0.3)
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
	return how == "on" and me.holds.has("graft") and blow == ""

func cradling() -> bool:
	return cradles() and me.reloading > 0 and me.weapon().id != "pistol" and me.heat < 1 and me.one.alone()

# Which of the gun's hands you see while that goes on: the one that does all the work, and it's your right one.
func swaps_hands() -> void:
	if braced <= 0 or how != "on" or me.hands.size() > 1:
		return
	var works := braced > 0.5 and cradling()
	var left: Node3D = me.hands[0].get_node_or_null("left")
	var right: Node3D = me.hands[0].get_node_or_null("right")
	if left and right:
		left.visible = works
		right.visible = not works

# From where your gun would be to where it is then: hammering, or lying on your arm.
func gun_at(hip: Transform3D) -> Transform3D:
	if how == "":
		return hip
	if how == "taking":
		return hammers(hip)
	if braced <= 0:
		return hip
	var e := smoothstep(0, 1, braced)
	var there := Transform3D(Basis.from_euler(Vector3(0.32, 0.42, -0.42)) * hip.basis, hip.origin + Vector3(-0.1, 0.2 if me.weapon().id == "minigun" else 0.02, 0.03))
	return hip.interpolate_with(there, e)

func hammers(hip: Transform3D) -> Transform3D:
	if not look or not look.visible:
		return hip
	var u := t / takes_for()
	var eyes: Transform3D = me.camera.global_transform.affine_inverse()
	for k in 3:
		var at: float = STEPS.nails[k]
		var from: float = at - 0.15 if k == 0 else STEPS.nails[k - 1]
		var to: float = at + 0.12
		if u < from or u >= to or k < 2 and u >= at and u >= at + 0.001:
			continue
		var spot: Vector3 = eyes * (arm.upper.mesh.global_transform * nail_at(arm.upper.size, k))
		var turn := Basis.from_euler(Vector3(0.75, 0.35, 0.3))
		var high := Transform3D(turn * Basis(Vector3.RIGHT, 0.6), spot + Vector3(0.1, 0.34, 0.06))
		var low := Transform3D(turn, spot + Vector3(0.03, 0.1, 0.03))
		if u >= at: # the last one: back to where it belongs
			return low.interpolate_with(hip, smoothstep(at + 0.02, to, u))
		var start := hip if k == 0 else low
		var raised := at - STEPS.hits
		return start.interpolate_with(high, smoothstep(from, raised, u)) if u < raised else high.interpolate_with(low, pow(inverse_lerp(raised, at, u), 2))
	return hip

# --- Friends ---

# What it's made of, for whoever sees it on you. Where it is goes with your hands (snap_hands in mate.gd).
func tells() -> void:
	if not arena or not arena.coop:
		return
	arena.coop.net.tell("graft", said())

func said() -> Array:
	return [] if how == "" else said_of(arm, arm.size * way_of(arm).big)

static func said_of(it: Dictionary, big: float) -> Array:
	return [it.upper.what, it.lower.what, big, bits_of(it.upper.cells), bits_of(it.lower.cells)]

# One lies here in one piece, so it lies there too, with the same holes: friends would only have found bits of it.
static func tells_lies(where: Node3D, it: Dictionary, at: Transform3D, speed: Vector3) -> void:
	if where.coop and not where.quiet:
		where.coop.net.tell("lies", said_of(it, it.size) + [it.who, it.i, at.origin, at.basis.orthonormalized().get_euler(), speed.limit_length(20)])

# And that's what they do with it.
static func lies_too(where: Node3D, v: Array) -> void:
	if v.size() != 10 or not where.coop.fits(v.slice(5), [TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_VECTOR3]):
		return
	var it := heard(v.slice(0, 5))
	if not it or v[6] not in [3, 5, 11, 12] or where.get_tree().get_nodes_in_group("arms").any(func(o: Node) -> bool: return o.get_meta("arm").who == v[5] and o.get_meta("arm").i == v[6]):
		return
	var e: Node3D = where.coop.anyone(v[5])
	var whole := []
	where.quiet = true
	if e and e.pieces.size() >= e.own and not e.giant and v[6] < e.pieces.size(): # and it isn't on him any more
		var lower: Dictionary = e.pieces[e.lower_of(v[6])]
		if not lower.has("gone"):
			e.vanish(lower)
		var piece: Dictionary = e.pieces[v[6]]
		it.upper.hinge = piece.hinge
		it.lower.hinge = lower.hinge
		whole = [it.upper, it.lower]
		if not piece.has("gone") and piece.has("cells") and piece.cells.size() == it.upper.cells.size():
			for i: int in piece.cells.size():
				piece.cells[i] = piece.cells[i] & ~it.upper.cells[i] & 1
			Gore.measure(piece)
			e.redraw(v[6])
	it.merge({who = v[5], i = v[6], kind = it.kind.trim_suffix("_raw")}, true)
	it.does = WAYS.get(it.kind, {}).get("does", "club" if it.kind in Club.KINDS else "")
	if it.does:
		var b := lay(where, it, Transform3D(Basis.from_euler(v[8]).scaled_local(Vector3.ONE * it.size), v[7]), v[9])
		lie_there(where, b, it)
		if whole:
			whole.map(Gore.measure)
			where.rest.keep(b, e, v[6], whole)
	where.quiet = false

# Both pieces of it, as something that falls. at: where the upper one is.
static func lay(where: Node3D, it: Dictionary, at: Transform3D, speed: Vector3) -> RigidBody3D:
	var root := Node3D.new()
	where.game.add_child(root)
	root.transform = at
	for name: String in ["upper", "lower"]:
		it[name].mesh = MeshInstance3D.new()
		root.add_child(it[name].mesh)
	it.lower.mesh.position.y = -(it.upper.size.y + it.lower.size.y) / 2
	it.lower.stale = 1 # so that it's drawn from its blocks
	var b: RigidBody3D = where.add_gib(it.upper, it.upper.cells, speed, [it.lower])
	it.lower.erase("stale")
	root.queue_free()
	return b

static func bits_of(cells: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize((cells.size() + 7) / 8)
	for i in cells.size():
		out[i / 8] |= cells[i] << (i % 8)
	return out

# What they said it is, or nothing if that makes no sense.
static func heard(v: Array) -> Dictionary:
	if v.size() != 5 or not v[0] is Array or not v[1] is Array or not v[2] is float or not v[3] is PackedByteArray or not v[4] is PackedByteArray:
		return {}
	var it := {size = clampf(v[2], 0.3, 2.5), kind = str(v[0][0]) if v[0] else "", does = ""}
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
		it[["upper", "lower"][k]] = piece
	return it

# The same one, with less of it left: its pieces are only drawn again. False if it's another.
static func thins(from: Dictionary, to: Dictionary, loose: Array) -> bool:
	if not from or not to or from.upper.what != to.upper.what:
		return false
	for k in 2:
		if loose[k]:
			Gore.dress(loose[k].get_child(0), to[["upper", "lower"][k]], to[["upper", "lower"][k]].cells)
	return true

# One of its two pieces, as they see it.
static func piece_of(it: Dictionary, name: String) -> Node3D:
	var root := Node3D.new()
	if it:
		var m := MeshInstance3D.new()
		m.material_override = Arena.flesh
		m.scale = Vector3.ONE * it.size
		m.mesh = it[name].get("mesh")
		Gore.dress(m, it[name], it[name].cells)
		root.add_child(m)
		if name == "lower" and it.kind == "runner":
			for k in 4:
				m.add_child(single(claw_boxes(k)))
		if name == "upper":
			for k in 3:
				m.add_child(nail_in(it.upper.size, k, it.size, it.kind == "runner"))
	return root

# These blocks of a piece aren't joined to the rest any more. If it's an arm, shot through at the shoulder, all that hangs from them
# falls with them, in one piece.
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

# It leaves something of itself on him, so friends have to be told what it is that fell.
static func comes_off(b: RigidBody3D, e: Node3D, i: int, with: Array, speed: Vector3) -> void:
	tag(b, e, i, with)
	if b and b.has_meta("arm"):
		tells_lies(e.arena, b.get_meta("arm"), with[0].mesh.global_transform, speed)

# One out of nothing, for the console and the tests: it comes down there as if it had just been shot off.
static func out_of_nothing(where: Node3D, kind: String, at: Vector3, speed := Vector3.UP * 2) -> RigidBody3D:
	var it := {kind = kind, who = 0, i = 3, size = {brute = 1.32, hurler = 1.75, boss = 1.7}.get(kind, 1.0), does = WAYS.get(kind, {}).get("does", "club")}
	var what := randi() % Bodies.LOOKS
	for k in 2:
		var piece := copy(Bodies.model(kind, what, ["arm0", "hand0"][k]))
		piece.what = [kind, what, ["arm0", "hand0"][k]]
		it[["upper", "lower"][k]] = piece
	var b := lay(where, it, Transform3D(Basis.from_euler(Vector3(PI / 2, randf() * TAU, 0)).scaled_local(Vector3.ONE * it.size), at), speed)
	lie_there(where, b, it)
	return b

# You have it on already. Only for tests and pictures.
func puts_on_at_once(kind: String) -> void:
	var b := out_of_nothing(arena if arena else me.arena, kind, me.position + Vector3.UP)
	arena = me.arena
	arm = b.get_meta("arm").duplicate()
	b.remove_from_group("arms")
	b.queue_free()
	butcher()
	look = built(arm)
	arena.game.add_child(look)
	for k in 3:
		add_nail(k)
		look.get_node("upper/more/nail%d" % k).position.z += 0.115
	how = "on"
	t = 9.0
	up = 1.0
	wet = 6
