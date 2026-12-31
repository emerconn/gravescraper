extends RefCounted
# A dead gargoyle's wings on the player's back (idea 18 of issue 84, `me.wings`). The wings fall as a pair when a gargoyle without stone dies (`die` in gargoyle.gd), and F puts the wings on (grabs.gd).
# SPACE in the air opens the wings, also in a fall past the tower. Open wings carry the player: the keys steer, SPACE is a heavy beat that lifts the player, C folds the wings, and
# the player lands as after any flight. While the wings are open flight.gd has the player ("leaps"), and only asks here how the player moves.
# The flesh is dead and rots: with time, with each beat, and with each blow the player takes. More and more skin is gone, the wings carry less, and in the end the wings tear off.
# What friends see is one byte: how rotten, open or folded, and how far into a beat (`byte`, LOOSE in mate.gd).

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const LASTS := 90.0 # seconds that the wings lie there
const DONS := 1.15 # seconds to put the wings on
const ROTS := {still = 1.0 / 300, open = 1.0 / 110, beat = 0.03, blow = 0.11} # of the wings' life: a second on the back, a second in the air, a beat, a blow
const SINKS := 2.1 # m/s, with whole wings
const DIVES := 9.0 # more, looking straight down
const FAST := 9.5 # m/s ahead
const BEATS := {up = 5.6, again = 0.5, takes = 0.42} # m/s, and seconds
const HIGH := 7.0 # metres over the floor, and the air carries no higher
const OUT := 17.0 # metres from the tower, and the wind pushes the player back
const DEEP := 22.0 # metres under the edge, and the wings can't bring the player back up from there
const SCALE := 0.92

var me: CharacterBody3D
var arena: Node3D:
	get: return me.arena
var life := 0.0 # 0: no wings
var who := 0 # which pair, for friends
var open := false
var look: Look
var beat := 9.0 # seconds since the last one
var donning := -1.0 # seconds since F
var from := Transform3D.IDENTITY
var spread := 0.0 # 0 folded, 1 open
var t := 0.0 # seconds in the air
var air: Node
var flap := 0.0

# --- What the wings look like ---

# Two wings on a piece of the gargoyle's back. The middle of the back, and -Z is ahead.
class Look extends Node3D:
	var halves: Array[Array] = [] # left and right: [joint, inner half, second joint, outer half, side]
	var torn := -1
	func _init() -> void:
		scale = Vector3.ONE * SCALE
		for side: float in [-1.0, 1.0]:
			var root := Node3D.new()
			root.position = Vector3(side * 0.12, 0.06, 0.06)
			var elbow := Node3D.new()
			elbow.position = Vector3(side * 0.82, 0, 0)
			var parts := [MeshInstance3D.new(), MeshInstance3D.new()]
			root.add_child(parts[0])
			root.add_child(elbow)
			elbow.add_child(parts[1])
			add_child(root)
			halves.append([root, parts[0], elbow, parts[1], side])
		add_child(Arena.Bodies.prop("wing_back", [["3a1a18", Vector3(0.3, 0.3, 0.09), Vector3(0, 0, 0.05)], ["4a2420", Vector3(0.12, 0.36, 0.06), Vector3(0, 0, 0.1)], ["d8cdb0", Vector3(0.05, 0.4, 0.05), Vector3(0, 0, 0.02)],
			["d8cdb0", Vector3(0.05, 0.05, 0.16), Vector3(-0.12, 0.13, -0.05)], ["d8cdb0", Vector3(0.05, 0.05, 0.16), Vector3(0.12, 0.13, -0.05)], ["3a0c0c", Vector3(0.02, 0.26, 0.02), Vector3(0.08, -0.24, 0.05), Vector3(0, 0, 0.2)], ["3a0c0c", Vector3(0.02, 0.18, 0.02), Vector3(-0.06, -0.22, 0.06), Vector3(0, 0, -0.3)]]))
		rots(0)
		poses(0.0, 9.0)
		Arena.show_in_the_dark(self)
	# How much skin is gone, 0 to 3.
	func rots(much: int) -> void:
		if much == torn:
			return
		torn = much
		for h: Array in halves:
			for k: int in [1, 3]:
				h[k].mesh = half(k, h[4], torn)
	# half: 1 from the shoulder to the elbow, 3 from there to the tip, as in gargoyle.gd. A long bone, thinner bones that hold the skin, and dead skin with veins, in tatters below.
	static func half(which: int, side: float, much: int) -> Mesh:
		var long := 0.82 if which == 1 else 1.0
		var all := [["8c7c5c", Vector3(long + 0.05, 0.06, 0.065), Vector3(side * long / 2, 0, 0)], ["4a2420", Vector3(long * 0.9, 0.1, 0.05), Vector3(side * long / 2, -0.015, 0.012)]]
		var many := 13 if which == 1 else 16
		for i in many:
			var u := (i + 0.5) / many
			var deep := lerpf(0.42, 0.98, u) if which == 1 else lerpf(0.98, 0.12, pow(u, 1.25))
			deep += 0.07 * sin(i * 2.1) + 0.05 * float(i % 4 == 0)
			var gone := (i * 5 + which * 3) % 11
			if gone < much * 2.6: # a hole down to the bone, or only the lower half
				deep *= 0.12 if gone % 2 else 0.45
			all.append([["382222", "422826", "301c1c", "4c302a"][(i * 3 + which) % 4], Vector3(long / many + 0.004, deep, 0.016), Vector3(side * long * u, -deep / 2, 0.006 * sin(i * 0.8)), Vector3(0.05 * sin(i * 1.7), 0, 0)])
			if i % 3 == 1 and deep > 0.3:
				all.append(["5e1a1c", Vector3(0.008, deep * 0.7, 0.02), Vector3(side * (long * u + 0.012), -deep * 0.4, 0.004), Vector3(0, 0, side * 0.12 * sin(i))])
		for f: Array in [[0.98, 0.0, 0.94], [0.62, 0.45, 0.8]] if which == 1 else [[0.02, -0.35, 0.95], [0.3, -0.55, 0.72], [0.58, -0.75, 0.5]]:
			var way := Vector3(side * -sin(f[1]), -cos(f[1]), 0)
			all.append(["7a6a4c", Vector3(0.03, f[2], 0.034), Vector3(side * long * f[0], 0, 0) + way * f[2] / 2, Vector3(0, 0, -side * f[1])])
		if which == 3: # a claw at the elbow
			all.append_array([["7a6a4c", Vector3(0.06, 0.16, 0.06), Vector3(0, 0.08, -0.02), Vector3(0.3, 0, 0)], ["2a2018", Vector3(0.035, 0.13, 0.035), Vector3(0, 0.2, -0.07), Vector3(0.7, 0, 0)]])
		return Arena.Bodies.prop_mesh("dead_wing%d%d%d" % [which, int(side), much], all)
	# spread: 0 folded behind the back, 1 open. since: seconds since the last beat. ahead: how far the wings reach forward, so that the player sees the wings.
	func poses(spread: float, since: float, ahead := 0.0) -> void:
		var u := clampf(since / BEATS.takes, 0, 1)
		var up := (1 - u) * sin(u * TAU * 0.75 + 0.6) * -1.15 + 0.16 * sin(since * 2.6) * float(since > BEATS.takes) # down hard, and slowly up again
		var fold := 1 - spread
		for h: Array in halves:
			var side: float = h[4]
			for k: int in [1, 3]: # the skin folds up like a fan
				h[k].scale = Vector3(1, lerpf(0.36, 1, spread), lerpf(1.6, 1, spread))
			h[0].quaternion = Quaternion.from_euler(Vector3(0.1 + 0.15 * fold, side * (0.8 * ahead * spread - 0.95 * fold), side * (0.18 * spread + up * 0.75 * spread + 0.95 * fold)))
			h[2].quaternion = Quaternion.from_euler(Vector3(0, side * (0.45 * ahead * spread - 0.3 * fold), side * (up * 0.55 * spread - 0.12 - 2.6 * fold)))

# --- On the floor ---

class Lying extends RigidBody3D:
	var arena: Node3D
	var look := Look.new()
	var who := 0
	var life := 1.0
	var wave := 0
	var t := 0.0
	func _init() -> void:
		physics_interpolation_mode = Arena.GLIDES
		collision_layer = Arena.DEAD
		collision_mask = Arena.SOLID
		mass = 9
		continuous_cd = true
		angular_damp = 1.0
		add_child(Arena.box_shape(Vector3(1.5, 0.5, 0.22), Vector3(0, -0.1, 0.1)))
		look.poses(0.45, 9.0)
		add_child(look)
		add_to_group("lost_wings")
	func worn() -> float: # for friends (`laid` in coop.gd)
		return life
	func _physics_process(delta: float) -> void:
		t += delta
		if t < 4 and Engine.get_physics_frames() % 40 == 0: # the last twitches
			look.poses(randf_range(0.3, 0.6), randf_range(0, 0.3))
		var low: float = position.y - arena.floor_y(maxi(arena.wave, 1))
		if t > LASTS or low < -30 or arena.wave != wave and absf(low) > 2:
			queue_free()

static func lies(where: Node3D, at: Transform3D, speed: Vector3, whose := 0, how_fresh := 1.0) -> Lying:
	var b := Lying.new()
	b.arena = where
	b.who = whose if whose else randi()
	b.life = how_fresh
	b.wave = where.wave
	b.look.rots(torn_of(how_fresh))
	b.transform = at.orthonormalized()
	b.linear_velocity = speed.limit_length(7)
	b.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2))
	where.game.add_child(b)
	if not whose and where.coop: # a pair that all machines lay down alone has a number already
		where.coop.lays(b)
	return b

static func torn_of(alive: float) -> int:
	return clampi(int((1 - alive) * 4), 0, 3)

static func lying(player: CharacterBody3D) -> Array:
	return player.get_tree().get_nodes_in_group("lost_wings").filter(func(b: Lying) -> bool: return not b.is_queued_for_deletion() and absf(b.global_position.y - player.global_position.y) < 2.5)

func _init(player: CharacterBody3D) -> void:
	me = player

# --- On the back ---

func worn() -> bool:
	return life > 0

# F: the pair comes up from the floor, over the head and onto the back, and the bones go in between the ribs.
func takes(b: Lying) -> void:
	if donning >= 0 or not me.holds.take("strap", self):
		return
	if worn():
		drops()
	from = b.global_transform.orthonormalized()
	life = b.life
	who = b.who
	donning = 0.0
	open = false
	spread = 0.45
	Armory.fists(me)
	look = Look.new()
	look.top_level = true
	look.rots(torn_of(life))
	arena.game.add_child(look)
	look.global_transform = from
	b.queue_free()
	arena.play("sail_lift")
	if arena.coop and b.who: # one for everybody
		arena.coop.net.tell("wings", [b.who])

func still() -> bool:
	return donning >= 0

func let_go() -> void: # interrupted
	if donning >= 0:
		hands_back()
		drops()

func hands_back() -> void:
	donning = -1.0
	Arena.rid_all(me.grabbing)
	me.holds.end("strap")
	me.drawn = 0

func bites() -> void:
	hands_back()
	arena.hud.learn.call("wings")
	arena.play("sail_ribs")
	arena.play("sail_gasp")
	me.health = maxi(me.health - 6, 5)
	me.rattle(0.7)
	me.neck.speed += Vector3(3, randf_range(-1, 1), 1)
	me.body.speed += Vector3(0, -1.4, -0.8)

# The wings come off, and lie there if there is anything left of the wings.
func drops() -> void:
	if not worn():
		return
	folds()
	if is_instance_valid(look):
		if life > 0.12:
			lies(arena, look.global_transform, me.velocity * 0.5 + Vector3.UP, 0, life)
		look.queue_free()
	look = null
	life = 0.0

# A friend had the wings first.
func loses() -> void:
	if donning >= 0:
		hands_back()
	folds()
	if is_instance_valid(look):
		look.queue_free()
	look = null
	life = 0.0
	who = 0

# Rotten through: both wings tear off, in the air too.
func tears_off() -> void:
	folds()
	life = 0.0
	arena.play("sail_joint", me.camera.global_position - me.basis.x * 0.68)
	me.soon(0.14, func() -> void: arena.play("sail_joint", me.camera.global_position + me.basis.x * 0.68, 0.82))
	arena.play_for_all("sail_away", me.position + Vector3.UP)
	if is_instance_valid(look):
		for h: Array in look.halves:
			for k: int in [1, 3]:
				arena.toss(h[k], me.velocity * 0.6 + Vector3(h[4] * 2.5, 1.5, 0), "")
		arena.spray(look.global_position, Vector3.UP, 1.6)
		look.queue_free()
	look = null
	me.rattle(0.8)
	me.neck.speed += Vector3(-2, 0, 2.5)

# A blow the player takes goes through the skin.
func hit() -> void:
	if worn() and donning < 0:
		life -= ROTS.blow
		arena.play("sail_hole", null, randf_range(0.92, 1.16))
		if is_instance_valid(look):
			var bits = arena.burst(look.global_position + Vector3.UP * 0.2, Color("5c1a18"), 14, 0.07)
			bits.shine = 0
			bits.fastest = 5

# --- In the air ---

# Whether SPACE would open the wings now.
func can_open() -> bool:
	if not worn() or donning >= 0 or open or arena.over or me.down or me.suit or me.last.doomed or arena.collapse:
		return false
	if me.edge.how == "falls":
		return me.last.how != "falls" or me.last.fell() < DEEP
	return me.edge.how == "" and me.hurdle.how == "" and not me.is_on_floor() and me.in_air > 0.1 and me.flight.how in ["", "leaps"] and not me.fall.helpless()

func opens() -> void:
	if me.edge.how == "falls":
		if me.last.how == "falls":
			me.last.gets_off()
		me.flight.off_the_edge()
		me.velocity = Vector3.DOWN * 9
	var speed := me.velocity
	if not me.flight.begins("leaps"):
		return
	me.flight.by = -1
	me.velocity = speed
	open = true
	t = 0.0
	beat = 9.0
	arena.hud.learn.call("glided")
	arena.play_for_all("sails_open", me.position + Vector3.UP)
	flap = 0.28
	air = arena.sounds.play_on("sail_air", me.position + Vector3.UP, 1.0, 0, me)
	beats()

# A heavy beat, and the whole body goes along.
func beats() -> void:
	if beat < BEATS.again:
		return
	beat = 0.0
	life -= ROTS.beat
	var floor_now: float = arena.floor_y(maxi(arena.wave, 1))
	if me.position.y < floor_now + ceiling():
		me.velocity.y = maxf(me.velocity.y, -1.0) + BEATS.up * strength()
	me.body.speed += Vector3(0, -2.6, 0)
	me.arms.speed += Vector3(0, 1.8, 0)
	me.neck.speed += Vector3(-1.4, 0, randf_range(-0.6, 0.6))
	me.rattle(0.18)
	arena.play_for_all("sail_beat", me.position + Vector3.UP, randf_range(0.91, 1.06))
	var ground: Dictionary = arena.ray(me.position, me.position + Vector3.DOWN * 5, Arena.SOLID)
	if ground: # the wind of the beat on the floor
		arena.play("beat_dust", ground.position)
		var dust = arena.burst(ground.position + Vector3.UP * 0.1, Color("6a6054"), 26, 0.12)
		dust.shine = 0
		dust.spread = 85
		dust.direction = Vector3.UP * 0.2
		dust.fastest = 6
		dust.damping = 5
		dust.gravity = -1
		dust.life = 0.6
		dust.shrinks = true

# Rotten wings carry less.
func strength() -> float:
	return lerpf(0.62, 1.0, clampf(life * 1.4, 0, 1))

func ceiling() -> float:
	return 3.6 if arena.shell or arena.next or arena.slab else HIGH

func folds() -> void:
	if not open:
		return
	open = false
	arena.hush(air)
	air = null
	arena.play_for_all("sails_shut", me.position + Vector3.UP)

# With every step.
func step(delta: float) -> void:
	if not worn():
		return
	beat += delta
	life -= delta * (ROTS.open if open else ROTS.still)
	if donning >= 0:
		donning += delta
		if donning >= DONS:
			bites()
		return
	if life <= 0:
		tears_off()
		return
	if me.down or arena.over:
		folds()
		return
	if open and (me.flight.how != "leaps" or me.suit): # down again, or something else has the player
		folds()
	if Input.is_action_just_pressed("jump"):
		if open:
			beats()
		elif can_open():
			opens()
	elif open and Input.is_action_just_pressed("dodge"):
		folds()
	if open:
		t += delta
		var holes := torn_of(life)
		if holes > 0 and t >= flap:
			arena.play("torn_flap", null, randf_range(0.84, 1.21), -8 + 3 * holes)
			flap = t + randf_range(0.64, 1.14) / holes
		arena.spray(look.global_position, Vector3.DOWN, 0.4) if life < 0.3 and randf() < delta * 2 and is_instance_valid(look) else null

# For flight.gd, in place of a fall. wants: where the keys push the player.
func moves(speed: Vector3, wants: Vector3, delta: float) -> Vector3:
	me.flight.t = minf(me.flight.t, 1.0) # nobody puts the player back on the floor meanwhile
	var ahead: Vector3 = -me.camera.global_basis.z
	var flat := speed * Vector3(1, 0, 1)
	var fast := FAST + DIVES * 0.5 * maxf(-ahead.y, 0)
	if wants.length() > 0.1:
		flat = flat.move_toward(wants.limit_length(1) * fast, 13 * delta)
	else:
		flat *= exp(-0.4 * delta)
	flat += home() * delta
	var sinks := SINKS / strength() + DIVES * maxf(-ahead.y - 0.25, 0) * maxf(wants.dot(ahead * Vector3(1, 0, 1)), 0)
	var fall := move_toward(speed.y, -sinks, (9.0 if speed.y > -sinks else 26.0) * delta)
	return flat + Vector3.UP * fall

# The wind around the tower, which brings the player back.
func home() -> Vector3:
	if arena.is_roof(me.position):
		return Vector3.ZERO
	var near: Vector3 = me.flight.nearest_floor()
	var to := (near - me.position) * Vector3(1, 0, 1)
	return to.normalized() * clampf(to.length() - OUT, 0, 6) * 6

# For flight.gd, after the player has moved, off the floor: whether the wings give up on the way back.
func sinks_away() -> bool:
	var low: float = me.position.y - arena.floor_y(maxi(arena.wave, 1))
	return low < -DEEP

# --- What the player and friends see ---

# Every frame, once the player's body is where the body belongs.
func show_at(base: Vector3, delta: float) -> void:
	if not is_instance_valid(look):
		return
	look.visible = me.suit == null
	var eyes: Transform3D = me.camera.global_transform.orthonormalized()
	var back := Transform3D(Basis(Vector3.UP, me.limbs.facing), base + Vector3.UP * 1.3) * Transform3D(Basis(), Vector3(0, 0, 0.2))
	if me.edge.how: # out there the body hangs from the eyes
		back.origin = eyes.origin + Vector3.DOWN * 0.3 + back.basis.z * 0.2
	if donning >= 0:
		var u := smoothstep(0, 1, donning / DONS)
		var high := eyes * Vector3(0, 0.7, -0.75)
		var spot := from.origin.lerp(high, u).lerp(high.lerp(back.origin, u), u)
		look.global_transform = Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(back.basis.get_rotation_quaternion(), u)), spot).scaled_local(Vector3.ONE * SCALE)
		look.poses(0.45 - 0.2 * u, donning)
		for i in me.grabbing.size():
			var side: float = 1.0 - i * 2
			me.grabbing[i].position = eyes.affine_inverse() * (look.global_transform * Vector3(side * 0.3, 0.05, 0.0))
			me.grabbing[i].rotation = Vector3(0.6, side * 0.3, side * 0.5)
		return
	spread = move_toward(spread, float(open), delta / 0.22)
	look.rots(torn_of(life))
	look.poses(smoothstep(0, 1, spread), beat, 1.0)
	if spread > 0: # with open wings the body lies on the air, and the wings hang from the shoulders beside the eyes
		var flat := Basis(Vector3.UP, me.rotation.y) * Basis.from_euler(Vector3(clampf(me.camera.rotation.x * 0.4, -0.5, 0.3), 0, clampf(-(me.basis.inverse() * me.velocity).x * 0.05, -0.5, 0.5)))
		back = back.interpolate_with(Transform3D(flat, eyes.origin + flat * Vector3(0, -0.2, 0.12)), smoothstep(0, 1, spread))
	look.global_transform = back.scaled_local(Vector3.ONE * SCALE)

# For mate.gd: how rotten, open or folded, and how far into a beat.
func byte() -> int:
	return torn_of(life) | int(open) << 2 | clampi(int(beat / BEATS.takes * 31), 0, 31) << 3

static func shows(wings: Look, said: int, delta: float) -> void:
	wings.rots(said & 3)
	var opened: float = move_toward(wings.get_meta("spread", 0.0), float(said >> 2 & 1), delta / 0.22)
	wings.set_meta("spread", opened)
	var into := (said >> 3) / 31.0 * BEATS.takes
	wings.poses(smoothstep(0, 1, opened), into if into < BEATS.takes else BEATS.takes + 0.01 * (Time.get_ticks_msec() % 100000) / 10.0)

func says() -> String:
	if not worn() or donning >= 0:
		return ""
	if open:
		return "[SPACE] Beat the wings" if arena.hud.learnt("glided") < 3 and t < 6 else ""
	return "[SPACE] Open the wings in the air" if arena.hud.learnt("glided") < 3 else ""

func more() -> Array[String]:
	return ["C folds the wings"] if open else ["jump, then once more"]
