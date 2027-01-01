extends RefCounted
# A zombie's arm in the player's left hand, held by the stump, or a head held by what's left of the neck: all that remains of the zombie the player had by the
# throat (throat.gd). An arm is a flail: the forearm hangs from the elbow and flies after the player's fist, and a head goes on snapping.
# V swings the limb across the nearest face. Each slap leaves some flesh there, until the limb is a bare bone, and the bone breaks. There's no
# clock. A tap of F takes the next zombie by the throat with that hand, F kept down drops the limb (grabs.gd), R drops the limb and reloads.
#
# The limb is a hold like any other (holds.gd), so code that wants to put a limb in the player's hand calls Club.new(me, "arm0", code_of(e, 0), from).
# How the limb looks is one number, `code`, and friends are told nothing else (mate.gd). Friends see the same blocks missing.

const Arena := preload("res://game/arena.gd")
const Gore := preload("res://game/gore.gd")
const Bodies := preload("res://game/bodies.gd")
const KINDS := Arena.Enemy.PEOPLE + ["floater"]
const GARGOYLE := 31 # comes after all the KINDS
const WORN := 3 # after so many slaps the limb is a bone, and one more slap breaks the bone
const UPPER := 0.31 # metres, from the shoulder to the elbow
const LOWER := 0.38 # and on to the end of the hand
const GRIP := 0.1 # how far from the stump your fist is
# A slap, as the player's eyes see the slap: [when, where the player's fist is, which way the arm points from there]. Up behind the player's shoulder, across, and back.
const SLAP := [[0.0, Vector3(-0.44, -0.29, -0.56), Vector3(-0.4, 0.75, -0.5)], [0.09, Vector3(-0.56, -0.08, -0.32), Vector3(-0.5, 0.86, 0.35)], [0.17, Vector3(-0.1, -0.1, -0.62), Vector3(0.1, 0.4, -1)],
	[0.25, Vector3(0.14, -0.26, -0.5), Vector3(0.95, 0.05, -0.55)], [0.34, Vector3(0.02, -0.4, -0.45), Vector3(0.6, 0.35, -0.5)], [0.52, Vector3(-0.44, -0.29, -0.56), Vector3(-0.4, 0.75, -0.5)]]
const HITS := {lands = 0.165, again = 0.4, reach = 2.7, wide = 0.6, many = 2, hurts = 45, breaks = 90}
const COMES := 0.22 # seconds until the limb is where the player holds the limb

static var made := {} # each look of the limb, built once

var me: CharacterBody3D
var arena: Node3D
var part := "" # "arm0", "arm1" or "head"
var code := 0 # which zombie the limb came from, and how much is left of the limb
var upper: Node3D # or the head
var fore: Node3D
var from: Transform3D # where the limb was when the player took the limb
var t := 0.0
var slapped := 9.0 # seconds since the last one
var clock := randf() * 9
var tip := Vector3.INF # where the limb's hand is, which has a separate weight
var tip_was := Vector3.INF
var over := false

# Whose arm that is, as one number. side: 1 for a right arm.
static func code_of(e: Node3D, side: int) -> int:
	return code_for(e.kind, e.look, side)

# A gargoyle's arm is still stone, or raw flesh. That arm has the number of what's left, and the part of the code for left or right says stone or flesh.
static func code_for(kind: String, look: int, side: int) -> int:
	if kind.begins_with("gargoyle"):
		return (GARGOYLE * 2 + int(kind != "gargoyle")) * (WORN + 1)
	var who: int = maxi(KINDS.find(kind), 0) * Bodies.LOOKS + look
	if look >= Bodies.LOOKS: # carriers come after all the others. The code has to fit in one byte
		who = KINDS.size() * Bodies.LOOKS + look - Bodies.LOOKS
	return (who * 2 + side) * (WORN + 1)

# Whose arm you can beat enemies with. A brute's goes on yours, and a boss's is too big for you.
static func fits(kind: String) -> bool:
	return kind in KINDS or kind == "gargoyle"

static func worn_of(number: int) -> int:
	return number % (WORN + 1)

# at: where that arm is now.
func _init(player: CharacterBody3D, which: String, looks: int, at: Transform3D) -> void:
	me = player
	arena = me.arena
	if not me.holds.take("club", self):
		over = true
		return
	part = which
	code = looks
	from = at
	upper = dress(Node3D.new(), "head" if is_head() else "arm", code)
	upper.top_level = true
	arena.game.add_child(upper)
	upper.global_transform = at
	if not is_head():
		fore = dress(Node3D.new(), "hand", code)
		fore.top_level = true
		arena.game.add_child(fore)
		fore.global_transform = at.translated_local(Vector3(0, -0.3, 0))
	me.limbs.hold_on(fist, "fist")

func is_head() -> bool:
	return part == "head"

# What the limb looks like now, as a child of `on`. Friends use this function too.
static func dress(on: Node3D, name: String, number: int) -> Node3D:
	for old in on.get_children():
		old.free()
	var worn := worn_of(number)
	var side := number / (WORN + 1) % 2
	var who := number / (WORN + 1) / 2
	var guise := who - KINDS.size() * Bodies.LOOKS
	var kind: String = KINDS[who / Bodies.LOOKS] if guise < 0 else Bodies.GUISES[guise % Bodies.GUISES.size()]
	if who == GARGOYLE:
		kind = ["gargoyle", "gargoyle_raw"][side]
		side = 0
	var key := [name, number]
	if key not in made:
		var model: Dictionary = Bodies.model(kind, who % Bodies.LOOKS if guise < 0 else 0, name + (str(side) if name != "head" else ""))
		var cells: PackedByteArray = model.solid.duplicate()
		var g := Gore.grid(model.dims)
		for i in cells.size() if worn else 0:
			var c: Vector3i = g.at[i]
			var rough := hash([name, i]) % 100
			if name == "head": # the head is smashed in from above
				cells[i] = int(cells[i] and c.y < model.dims.y - (worn * 1.4 + rough * 0.012) * model.dims.y / 7.0)
			elif not g.core[i] and rough < [0, 40, 75, 100][worn]: # the flesh goes, the bone stays
				cells[i] = 0
			elif g.core[i]:
				cells[i] = 1
		var left := model.duplicate()
		left.cells = cells
		if worn: # flesh that hangs on nothing any more
			Gore.loose(left)
		made[key] = Gore.mesh_of(Gore.arrays(Gore.snapshot(model, left.cells)))
	var m := Arena.shown(made[key], Arena.flesh)
	on.add_child(m)
	if name == "head":
		for at: Vector3 in Bodies.model(kind, who % Bodies.LOOKS if guise < 0 else 0, "head").eyes.slice(0, 2 if worn < 2 else 1):
			var eye := Arena.mesh_box(Bodies.Faces.EYE, Arena.glow(Color("ffd23a"), 3), at)
			eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			on.add_child(eye)
	return on

# [which of LOOSE in mate.gd, the limb's code, where], for the player's friends.
func seen() -> Array:
	return [["head", code, upper]] if is_head() else [["arm", code, upper], ["forearm", code, fore]]

# --- For holds.gd ---

func still() -> bool:
	return is_instance_valid(upper)

func says() -> String:
	if me.grabs.what not in ["", "throat", "club"]: # what's before you comes first
		return ""
	if arena.hud.learnt("slap") < 3:
		return "[V] Slap enemies"
	return "[V] Keep V down to let go" if arena.hud.learnt("dropped club") < 1 and me.grabs.what == "" and arena.near(me.position, 9.0).is_empty() else ""

# The limb falls, with what's left of the limb.
func let_go() -> void:
	if not over:
		if code - worn_of(code) == GARGOYLE * 2 * (WORN + 1):
			arena.play("club_stone", null, 0.81, -6)
		else:
			arena.play("loose_club", null, 0.87 if is_head() else 1.06)
	falls(me.velocity + -me.basis.z * 1.5 + Vector3.UP)

func falls(speed: Vector3) -> void:
	if over:
		return
	over = true
	me.limbs.lets_go()
	me.holds.end("club")
	if not is_instance_valid(upper):
		return
	me.near.takes_off()
	var m := MeshInstance3D.new()
	var whole: MeshInstance3D = upper.get_child(0)
	m.mesh = whole.mesh
	for n in upper.get_children().slice(1):
		m.add_child(n.duplicate())
	if fore:
		var f := Arena.shown(fore.get_child(0).mesh, arena.gib_look())
		f.transform = upper.global_transform.affine_inverse() * fore.global_transform
		m.add_child(f)
		fore.queue_free()
	arena.gib_body(m, upper.global_transform, whole.get_aabb(), speed)
	upper.queue_free()

# --- V ---

func hit() -> bool:
	if slapped < HITS.again or t < COMES * 0.5:
		return true
	slapped = 0.0
	me.body.speed += Vector3(0.25, 0.1, 0.5)
	me.torso.speed.y += 1.6
	arena.play("teeth_air" if is_head() else "flail", null, 0.91 + worn_of(code) * 0.08)
	me.soon(HITS.lands, func() -> void:
		if not over and still():
			lands())
	return true

# The enemy nearest to where the player looks, and one enemy beside the first.
func lands() -> void:
	me.body.speed += Vector3(0, -0.1, -1.5)
	me.torso.speed.y -= 3.0
	var eyes: Vector3 = me.camera.global_position
	var out: Vector3 = -me.camera.global_basis.z
	var right: Vector3 = me.camera.global_basis.x
	var met: Array = me.blows.in_front("enemies", HITS.reach).filter(func(e: Node3D) -> bool: return e.rising <= 0 and out.angle_to(face_of(e) - eyes) < HITS.wide)
	met.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.distance_squared_to(me.position) < b.position.distance_squared_to(me.position))
	if not met:
		return
	arena.hud.learn.call("slap")
	var broken := worn_of(code) >= WORN
	var sounds_like_stone := code - worn_of(code) == GARGOYLE * 2 * (WORN + 1)
	for e: Node3D in met.slice(0, HITS.many):
		var at := face_of(e)
		var way := ((out + right * 0.9) * Vector3(1, 0, 1)).normalized()
		if e.pieces.size() > 1 and not e.boss:
			e.wound(1, Vector3(-0.12, 0, -0.14), 30 if broken or is_head() else 12)
		e.hurt(int((HITS.breaks if broken else HITS.hurts) * sqrt(e.toughness(arena.wave))), true)
		if e.health > 0:
			e.stagger(way, 11)
		arena.spray(at, way + Vector3.UP * 0.5, 1.5)
		if broken:
			arena.play_for_all("club_bone", at)
		elif sounds_like_stone:
			arena.play_for_all("club_stone", at)
		else:
			arena.play_for_all("jaw_club" if is_head() else "arm_flop", at, 0.93 + worn_of(code) * 0.09)
	arena.hud.hit_marker(true)
	me.rattle(0.45)
	tip_was = tip + right * 0.12 # the limb's hand bounces off
	if broken:
		snaps()
		return
	code += 1
	dress(upper, "head" if is_head() else "arm", code)
	if fore:
		dress(fore, "hand", code)
	if not sounds_like_stone:
		arena.play("club_peel", upper.global_position, 0.87 + 0.12 * worn_of(code), 2 - 2 * worn_of(code))
	var bits = arena.burst((fore if fore else upper).global_position, Color("8a1410"), 14, 0.05)
	bits.direction = right + out * 0.5
	bits.fastest = 6

# That was the bone.
func snaps() -> void:
	var at: Vector3 = (fore if fore else upper).global_position
	arena.play_for_all("club_split", at)
	var bits = arena.burst(at, Color("d8cdb0"), 22, 0.035)
	bits.shine = 0
	bits.direction = -me.camera.global_basis.z + Vector3.UP * 0.4
	bits.fastest = 7
	falls(me.velocity - me.basis.z * 5 + me.basis.x * 4 + Vector3.UP * 2)

func face_of(e: Node3D) -> Vector3:
	return e.pieces[1].mesh.global_position if e.pieces.size() > 1 and not e.pieces[1].has("gone") else e.middle()

# --- Where the limb is ---

# Where the player's fist is and which way the arm points from there, as the player's eyes see the fist.
func pose() -> Array:
	var i := 1
	while i < SLAP.size() - 1 and slapped > SLAP[i][0]:
		i += 1
	var u := clampf(inverse_lerp(SLAP[i - 1][0], SLAP[i][0], slapped), 0, 1)
	u = u * u if i == 2 else smoothstep(0, 1, u)
	var at: Vector3 = SLAP[i - 1][1].lerp(SLAP[i][1], u)
	if is_head(): # the head is as wide as all that
		at += Vector3(-0.05, -0.08, -0.08) * (1 - smoothstep(0, 0.15, slapped) * smoothstep(0.5, 0.34, slapped))
	at += me.arms.at + me.shove.at * 0.4 + Vector3(-me.wrist.at.y, me.wrist.at.x, 0) * 0.35 # the limb goes along with the player's steps, as the player's gun does
	at += me.PUMPS * me.pumps() * 0.6 * smoothstep(0, 1, me.dash)
	return [me.fall.wards(at), SLAP[i - 1][2].lerp(SLAP[i][2], u).normalized()]

func fist() -> Transform3D:
	var eyes: Transform3D = me.camera.global_transform
	var at: Vector3 = eyes * (pose()[0] as Vector3)
	return me.limbs.clenched(at, -eyes.basis.z)

# Every frame.
func show_at(_base: Vector3, delta: float) -> void:
	if not still() or arena.get_tree().paused:
		return
	delta = minf(delta, 0.05)
	t += delta
	slapped += delta
	clock += delta
	var eyes: Transform3D = me.camera.global_transform.orthonormalized()
	var p := pose()
	var hand: Vector3 = eyes * (p[0] as Vector3)
	var way: Vector3 = eyes.basis * (p[1] as Vector3)
	var e := smoothstep(0, COMES, t)
	if is_head(): # upright on your fist, half turned to you, and never done biting
		var bites := maxf(sin(clock * 8.3), 0) * maxf(sin(clock * 1.9), 0)
		var turned := Basis(Vector3.UP, lerpf(-2.45, 0.1, smoothstep(0.02, 0.14, slapped) * smoothstep(0.55, 0.34, slapped)))
		var to := Transform3D(eyes.basis * turned * Basis.from_euler(Vector3(0.1 - bites * 0.35, sin(clock * 2.7) * 0.15, sin(clock * 3.3) * 0.1)), hand + way.lerp(eyes.basis.y, 0.6).normalized() * 0.2)
		upper.global_transform = from.interpolate_with(to, e)
	else:
		var elbow := hand + way * (UPPER - GRIP)
		var x := way.cross(eyes.basis.z).normalized()
		var to := Transform3D(Basis(x, -way, x.cross(-way)), hand + way * (UPPER / 2 - GRIP))
		upper.global_transform = from.interpolate_with(to, e)
		elbow = upper.global_transform * Vector3(0, -UPPER / 2, 0)
		swing_hand(elbow, eyes, way, delta)
		var down := (tip - elbow).normalized()
		var side := down.cross(eyes.basis.z).normalized()
		fore.global_transform = Transform3D(Basis(side, -down, side.cross(-down)), elbow + down * LOWER / 2)
	if randf() < delta * 9 and worn_of(code) < WORN:
		arena.stains.drip(upper.global_position, randf_range(0.1, 0.25))

# The forearm is a weight on a joint: the forearm wants to stay in place, falls, and is still stiff enough to feel about for a victim.
func swing_hand(elbow: Vector3, eyes: Transform3D, way: Vector3, delta: float) -> void:
	if tip == Vector3.INF:
		tip = fore.global_position + (fore.global_position - elbow)
		tip_was = tip
	var gropes := Vector3(sin(clock * 4.1) * 0.22, sin(clock * 5.3 + 1) * 0.16, 0) * float(worn_of(code) < 2)
	var wants := elbow + (way * 0.35 + eyes.basis * (Vector3(-0.5, 0.42, -0.55) + gropes)).normalized() * LOWER
	for again in 2:
		var dt := delta / 2
		var speed := ((tip - tip_was) * exp(-dt * 5)).limit_length(0.25)
		tip_was = tip
		tip += speed + ((wants - tip) * 85 + Vector3.DOWN * 7) * dt * dt
		tip = elbow + (tip - elbow).normalized() * LOWER
