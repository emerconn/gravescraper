extends RefCounted
# A dead gargoyle's wings on the player's back (idea 18 of issue 84, `me.wings`). The wings fall as a pair when a gargoyle without stone dies (`die` in gargoyle.gd), and F puts the wings on (grabs.gd).
# SPACE in the air opens the wings with one beat that lifts the player, also in a fall past the tower. Then the wings carry the player: the keys steer, looking down gives speed, looking up
# turns the speed into height, and C folds the wings. The dead tree brings the rest (nails.gd, branch WINGS): one and two more beats in each flight, C as a dive that ends in the floor, and V kept
# down as a gust that blows the enemies away. While the wings are open flight.gd has the player ("leaps"), and only asks here how the player moves.
# Off the tower the player flies freely, and nothing brings the player back. Under the edge and far out the air falls, faster and faster. Beside the tower the windows of the floor below
# have light: who flies in is on the floor below, as after any fall (last.gd). When the wings let go out there the player falls, and the street is the end.
# The flesh is dead and rots: with time, with each beat, and with each blow the player takes. More and more skin is gone, the wings carry less, and in the end the wings tear off.
# What friends see is one byte: how rotten, open or folded, and how far into a beat (`byte`, LOOSE in mate.gd).

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const Nails := preload("res://game/nails.gd")
const Facade := preload("res://game/facade.gd")
const Wreck := preload("res://game/wreck.gd")
const FLAT := Vector3(1, 0, 1)
const LASTS := 90.0 # seconds that the wings lie there
const LIES := 60.0 # and a wing that has torn off
const DONS := 1.15 # seconds to put the wings on
const ROTS := {still = 1.0 / 300, open = 1.0 / 110, beat = 0.03, blow = 0.11, slam = 0.05} # of the wings' life: a second on the back, a second in the air, a beat, a blow, a dive into the floor
const SINKS := 2.1 # m/s, with whole wings
const DIVES := 9.0 # more, looking straight down
const FAST := 9.5 # m/s ahead
const BEATS := {up = 5.6, takes = 0.42, again = 0.5, more = 8.4, ahead = 3.0} # m/s for the beat that opens the wings, seconds, and m/s for the beats from the dead tree, up and forwards
const SWOOPS := {least = 4.0, up = 7.5, back = 0.6, most = 5.0} # looking up: m/s the player needs, m/s up at most, how much of the lost height comes back, and metres at most
const HIGH := 10.0 # metres over the floor, and the air carries no higher
const DEEP := {from = 1.5, to = 22.0, pulls = 5.5} # metres under the edge: the air falls along the tower, and takes the player along with so many m/s more
const FAR := {from = 14.0, to = 36.0, pulls = 6.0, wind = 34.0} # and metres out from the tower: there the air falls too, and a storm stands against the player (m/s²)
const NEAR := 0.7 # metres from the wall to the eyes
const HITS := 6.5 # m/s against the wall, and the wings fold up
const STREET := 27.0 # metres over the street, and the wings carry nobody any more
const DIVE := {tucks = 0.2, fast = 27.0, push = 95.0, steep = 0.75, high = 7.0} # seconds, m/s, m/s², how steep at least, and from so many metres the blow is as hard as the blow gets
const SLAM := {reach = [3.8, 7.0], power = [9.0, 13.0], hurts = [50, 170]} # from low down, and from high up
const GUST := {winds = 0.2, reach = 7.5, power = [13.0, 8.0], rests = 7.0} # seconds until the blow, metres, m/s near and far, and seconds in which the wings hang down
const SCALE := 0.92

var me: CharacterBody3D
var arena: Node3D:
	get: return me.arena
var life := 0.0 # 0: no wings
var who := 0 # which pair, for friends
var open := false
var look: Look
var beat := 9.0 # seconds since the last one. Below 0 the wings go up for a gust
var donning := -1.0 # seconds since F
var from := Transform3D.IDENTITY
var spread := 0.0 # 0 folded, 1 open
var t := 0.0 # seconds in the air
var air: Node
var flap := 0.0
var flew := false # since the boots were on a floor
var used := 0 # beats from the dead tree in this flight
var swoops := 0.0 # metres that the speed can still lift the player
var stoop := -1.0 # seconds since the wings were tucked in for a dive
var stooped := 0.0 # how high that was
var flares := 0.0 # seconds for which the folded wings are thrown open
var tired := 0.0 # seconds until the next gust. Until then the wings hang down beside the view
var walls := {} # the walls of the tower with the windows of the floor below, as far as the player has flown around the tower: away from the wall, Facade
var looks := 0 # steps until the player's side of the tower is looked for again
var streaks := 0.0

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
			all.append_array([["7a6a4c", Vector3(0.06, 0.16, 0.06), Vector3(0, 0.08, -0.02), Vector3(0.3, 0, 0)], ["2a2018", Vector3(0.035, 0.13, 0.035), Vector3(0, 0.18, -0.055), Vector3(0.6, 0, 0)]])
		return Arena.Bodies.prop_mesh("dead_wing%d%d%d" % [which, int(side), much], all)
	# spread: 0 folded behind the back, 1 open. since: seconds since the last beat. ahead: how far the wings reach forward, so that the player sees the wings. hangs: tired, with the tips on the floor.
	func poses(spread: float, since: float, ahead := 0.0, hangs := 0.0) -> void:
		var u := clampf(since / BEATS.takes, 0, 1)
		var up := (1 - u) * sin(u * TAU * 0.75 + 0.6) * -1.15 + 0.16 * sin(since * 2.6) * float(since > BEATS.takes) # down hard, and slowly up again
		if since < 0: # up over the head, for a gust
			up = 1.25 * smoothstep(-GUST.winds, -0.06, since)
		var fold := 1 - spread
		for h: Array in halves:
			var side: float = h[4]
			for k: int in [1, 3]: # the skin folds up like a fan
				h[k].scale = Vector3(1, lerpf(0.36, 1, spread), lerpf(1.6, 1, spread))
			h[0].quaternion = Quaternion.from_euler(Vector3(0.1 + 0.15 * fold, side * (0.8 * ahead * spread - 0.95 * fold + 0.26 * hangs), side * (0.18 * spread + up * 0.75 * spread + 0.95 * fold - 0.38 * hangs)))
			h[2].quaternion = Quaternion.from_euler(Vector3(0, side * (0.45 * ahead * spread - 0.3 * fold + 0.11 * hangs), side * (up * 0.55 * spread - 0.12 - 2.6 * fold * (1 - 0.6 * hangs) - 0.32 * hangs)))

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
		else:
			falls_apart()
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

# Rotten through: both wings tear off the back and fall, in the air too, and the player is told.
func tears_off() -> void:
	arena.hud.announce("THE WINGS ARE GONE\nRotten through. The next gargoyle has a new pair", flew)
	folds()
	life = 0.0
	arena.play("sail_joint", me.camera.global_position - me.basis.x * 0.68)
	me.soon(0.14, func() -> void: arena.play("sail_joint", me.camera.global_position + me.basis.x * 0.68, 0.82))
	arena.play_for_all("sail_away", me.position + Vector3.UP)
	if is_instance_valid(look):
		falls_apart()
	me.shake = maxf(me.shake, 0.7)
	me.rattle(1.2)
	me.neck.speed += Vector3(-2.6, 0, 2.5)
	me.body.speed += Vector3(0, -1.6, -1.4)
	me.arms.speed += Vector3(0, -2.2, 1.2)

# The wings come off as two loose wings. Friends build the same from the same place.
func falls_apart() -> void:
	var speed: Vector3 = me.velocity * 0.6 + me.basis.z * 1.6 + Vector3.UP * 1.2
	if arena.coop:
		arena.coop.net.tell("wings_off", [look.global_position, me.rotation.y, speed])
	breaks_off(arena, look, speed)
	arena.spray(look.global_position, Vector3.UP, 0.8)
	look.queue_free()
	look = null

# One of the two, out of the player's back, with a drop of stone dust. The wing falls, tumbles and lies there.
class Torn extends RigidBody3D:
	var arena: Node3D
	var wave := 0
	var t := 0.0
	func _init() -> void:
		physics_interpolation_mode = Arena.GLIDES
		collision_layer = Arena.DEAD
		collision_mask = Arena.SOLID
		mass = 5
		continuous_cd = true
		linear_damp = 0.5 # skin in the wind
		angular_damp = 0.8
		add_to_group("gibs")
		set_meta("worth", true) # no loose limb pushes the wing out
		add_to_group("torn_wings")
	func _physics_process(delta: float) -> void:
		t += delta
		var low: float = position.y - arena.floor_y(maxi(arena.wave, 1))
		if t > LIES or low < -60 or arena.wave != wave and absf(low) > 2:
			queue_free()

static func breaks_off(where: Node3D, from: Look, speed: Vector3) -> void:
	from.rots(3)
	from.poses(0.6, 9.0)
	for h: Array in from.halves:
		var root: Node3D = h[0]
		var side: float = h[4]
		var b := Torn.new()
		b.arena = where
		b.wave = where.wave
		b.transform = root.global_transform.orthonormalized()
		where.game.add_child(b)
		root.reparent(b, false)
		root.transform = Transform3D(Basis.from_scale(Vector3.ONE * SCALE), Vector3.ZERO)
		b.add_child(Arena.box_shape(Vector3(0.75, 0.5, 0.1), Vector3(side * 0.38, -0.25, 0)))
		var tip := Arena.box_shape(Vector3(0.85, 0.5, 0.1))
		tip.transform = root.transform * h[2].transform * Transform3D(Basis(), Vector3(side * 0.45, -0.25, 0))
		b.add_child(tip)
		b.linear_velocity = speed + b.basis.x * side * 1.8
		b.angular_velocity = b.basis * Vector3(randf_range(-2, 2), randf_range(-2, 2), side * randf_range(-5, -2))
		where.sounds.landing(b, "flesh_drop")
		where.only_here(func() -> void: # the root breaks out of the back like stone
			for k in 2:
				var bits = where.burst(b.position, Color(["8d8a80", "5c5850"][k]), [22, 12][k], [0.05, 0.1][k])
				bits.shine = 0
				bits.direction = -b.basis.x * side + Vector3.UP
				bits.spread = 50
				bits.fastest = [4.0, 2.5][k])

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
		return not me.last.enters and (me.last.how == "falls" or me.last.how == "")
	return me.edge.how == "" and me.hurdle.how == "" and not me.is_on_floor() and me.in_air > 0.1 and me.flight.how in ["", "leaps"] and not me.fall.helpless()

func opens() -> void:
	var speed := me.velocity
	if me.edge.how == "falls":
		speed = Vector3.DOWN * 9
		if me.last.how == "falls":
			speed = me.last.speed
			if is_instance_valid(me.last.wall) and not me.last.through: # the player goes on past the same wall
				walls[me.last.off] = me.last.wall
				me.last.wall = null
				Arena.rid(me.last.light)
			me.last.gets_off()
		me.flight.off_the_edge()
		me.velocity = speed
	if not me.flight.begins("leaps"):
		return
	me.flight.by = -1
	open = true
	stoop = -1.0
	t = 0.0
	arena.hud.learn.call("glided")
	arena.play_for_all("sails_open", me.position + Vector3.UP)
	flap = 0.28
	air = arena.sounds.play_on("sail_air", me.position + Vector3.UP, 1.0, 0, me)
	me.velocity = speed
	if speed.y < -9: # the wings catch all of the player's weight at once
		me.velocity.y = maxf(speed.y, -14)
		me.rattle(1.1)
		me.neck.speed += Vector3(2.6, 0, randf_range(-1, 1))
		me.body.speed += Vector3(0, -3.0, 0)
	if not flew: # only the first beat of a flight lifts
		swoops = 0.0
		beats(BEATS.up)
	flew = true

# How many beats the dead tree has left for this flight.
func left() -> int:
	return int(Nails.has("flap")) + int(Nails.has("flap2")) - used

# SPACE with open wings.
func flaps() -> void:
	if beat < BEATS.again:
		return
	if left() <= 0: # the dead muscles only twitch
		arena.play("torn_flap", null, 0.8, -6)
		me.arms.speed += Vector3(0, 0.7, 0)
		return
	used += 1
	arena.hud.learn.call("flapped")
	var ahead: Vector3 = (-me.basis.z) * float(BEATS.ahead)
	me.velocity += ahead
	beats(BEATS.more)
	me.rattle(0.35)
	me.body.speed += Vector3(0, -1.8, 0.8)

# A heavy beat, and the whole body goes along. up: m/s
func beats(up: float) -> void:
	beat = 0.0
	life -= ROTS.beat
	var room := ground() + ceiling() - me.position.y # never into the next floor, or the ceiling
	if room > 0:
		me.velocity.y = maxf(me.velocity.y, minf(maxf(me.velocity.y, -1.0) + up * strength(), sqrt(18 * maxf(room, 0.4))))
	me.body.speed += Vector3(0, -2.6, 0)
	me.arms.speed += Vector3(0, 1.8, 0)
	me.neck.speed += Vector3(-1.4, 0, randf_range(-0.6, 0.6))
	me.rattle(0.18)
	arena.play_for_all("sail_beat", me.position + Vector3.UP, randf_range(0.91, 1.06))
	var under: Dictionary = arena.ray(me.position, me.position + Vector3.DOWN * 5, Arena.SOLID)
	if under: # the wind of the beat on the floor
		arena.play("beat_dust", under.position)
		dust(under.position, 26, 6.0)

func dust(at: Vector3, many: int, fast: float) -> void:
	var d = arena.burst(at + Vector3.UP * 0.1, Color("6a6054"), many, 0.12)
	d.shine = 0
	d.spread = 85
	d.direction = Vector3.UP * 0.2
	d.fastest = fast
	d.damping = 5
	d.gravity = -1
	d.life = 0.6
	d.shrinks = true

# Rotten wings carry less.
func strength() -> float:
	return lerpf(0.62, 1.0, clampf(life * 1.4, 0, 1))

func ground() -> float:
	return arena.floor_y(maxi(arena.wave, 1))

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
	if flew and not me.flight.how and not me.edge.how and not me.suit: # also when the wings are gone by now
		if me.is_on_floor():
			rests()
		elif me.position.y < ground() - 3:
			falls_off()
	if not worn():
		if is_instance_valid(look): # a blow or a beat took the last of the skin
			tears_off()
		return
	if beat < 0 and beat + delta >= 0:
		blows()
	beat += delta
	flares -= delta
	if tired > 0:
		tired -= delta
		if tired <= 0 and not open: # rested: the wings shake and go back behind the player
			arena.play("sails_shut", null, 1.25, -7)
			me.arms.speed += Vector3(0, 0.6, 0)
	life -= delta * (ROTS.open if open else ROTS.still)
	if donning >= 0:
		donning += delta
		if donning >= DONS:
			bites()
		return
	if not worn():
		return
	if me.down or arena.over:
		folds()
		stoop = -1.0
		return
	if me.flight.how != "leaps" or me.suit: # down again, or something else has the player
		folds()
		stoop = -1.0
	if Input.is_action_just_pressed("jump"):
		if open:
			flaps()
		elif can_open():
			opens()
	elif open and Input.is_action_just_pressed("dodge"):
		folds()
		if Nails.has("dive"):
			dives()
	if open:
		t += delta
		var holes := torn_of(life)
		if holes > 0 and t >= flap:
			arena.play("torn_flap", null, randf_range(0.84, 1.21), -8 + 3 * holes)
			flap = t + randf_range(0.64, 1.14) / holes
		arena.spray(look.global_position, Vector3.DOWN, 0.4) if life < 0.3 and randf() < delta * 2 and is_instance_valid(look) else null

# The boots are on a floor again: the next flight has every beat.
func rests() -> void:
	flew = false
	used = 0
	swoops = 0.0
	stoop = -1.0
	Arena.rid_all(walls.values().filter(is_instance_valid))
	walls.clear()

# For flight.gd, in place of a fall. wants: where the keys push the player.
func moves(speed: Vector3, wants: Vector3, delta: float) -> Vector3:
	me.flight.t = minf(me.flight.t, 1.0) # nobody puts the player back on the floor meanwhile
	var ahead: Vector3 = -me.camera.global_basis.z
	if stoop >= 0:
		return stoops(speed, ahead, delta)
	var flat := speed * FLAT
	var low := me.position.y - ground()
	var away := from_tower()
	var far := smoothstep(FAR.from, FAR.to, away.length())
	var climbs := flat.length() * ahead.y * 1.4 if ahead.y > 0.08 and swoops > 0 and flat.length() > SWOOPS.least and low < ceiling() else 0.0
	var fast := (FAST + DIVES * 0.5 * maxf(-ahead.y, 0)) * (0.75 if climbs else 1.0)
	if wants.length() > 0.1:
		flat = flat.move_toward(wants.limit_length(1) * fast, 13 * delta)
	else:
		flat *= exp(-0.4 * delta)
	flat -= away.normalized() * FAR.wind * far * far * delta
	var pulls := float(DEEP.pulls) * smoothstep(DEEP.from, DEEP.to, -low) + FAR.pulls * far
	var sinks := SINKS / strength() + DIVES * maxf(-ahead.y - 0.25, 0) * maxf(wants.dot(ahead * FLAT), 0) + pulls
	var to := minf(minf(climbs, SWOOPS.up), sqrt(18 * swoops)) if climbs else -sinks # never higher than the speed is worth
	var fall := move_toward(speed.y, to, (9.0 if speed.y > to else 26.0) * delta)
	if fall < 0 or climbs and fall < to + 0.1:
		swoops = clampf(swoops - fall * delta * (1.0 if fall > 0 else SWOOPS.back), 0, SWOOPS.most)
	rushes_by(pulls, delta)
	return flat + Vector3.UP * fall

# How far out over the street the player is, and which way: 0 over the roof.
func from_tower() -> Vector3:
	var at := Vector2(me.position.x, me.position.z)
	var best := Vector2.INF
	for r: Rect2 in arena.city.stands_under:
		var to := at - at.clamp(r.position, r.end)
		best = to if to.length() < best.length() else best
	return Vector3(best.x, 0, best.y) if best.is_finite() else Vector3.ZERO

# The player sees the air fall: rain, dust and paper go up past the wings, faster the more the air pulls, and the wings shake.
func rushes_by(pulls: float, delta: float) -> void:
	if is_instance_valid(air):
		air.pitch_scale = 1 + pulls * 0.05
	streaks -= delta * minf(pulls, 6)
	if pulls < 0.6 or streaks > 0:
		return
	streaks = 0.16
	me.neck.speed += Vector3(randfn(0, 0.05), 0, randfn(0, 0.07)) * pulls * arena.hud.movement.value
	me.arms.speed += Vector3(randfn(0, 0.05), randfn(0, 0.06), 0) * pulls
	for k in 2:
		var b = arena.burst(me.camera.global_position + me.velocity * 0.7 + Vector3(randf_range(-4, 4), randf_range(-3, 0), randf_range(-4, 4)), Color("9aa6ac") if k else Color("c8b080"), 3, 0.03)
		b.shine = 0
		b.gravity = 0
		b.slowest = pulls * 0.3
		b.fastest = pulls * 0.6
		b.direction = Vector3.UP
		b.spread = 12
		b.life = 0.9

# --- Under the edge ---

# For flight.gd, after the player has moved with open wings.
func after(delta: float) -> void:
	if arena.is_roof(me.position) and me.position.y > ground() - 0.6:
		return
	looks -= 1
	if looks <= 0:
		looks = 12
		if me.edge.in_shaft(arena.cell_of(me.position)) or me.last.is_well(me.position): # a hole in the middle of the floor, or the shaft of a derrick, and the wings don't fit
			if me.position.y < ground() - (3.0 if not arena.rig else 6.5):
				falls_off()
			return
		sees_wall()
	if me.position.y > ground() - 0.3 or me.is_on_wall() and me.flight.catches(false): # flying into the stone under the edge, the hand takes the edge
		return
	for w: Variant in walls.values():
		if is_instance_valid(w) and touches(w, delta):
			return
	var eyes: float = me.camera.global_position.y
	if eyes < arena.City.STREET + STREET or eyes < ground() - Facade.STOREYS * Arena.FLOOR_H:
		falls_off()

# The windows on the player's side of the tower, before the player turns round to the windows. A wide wall, and there's light right under the floor.
func sees_wall() -> void:
	var r: Dictionary = me.flight.rim(12.0) if not me.last.adrift() else {} # a floor on the hook of the crane has no tower below
	if not r or wall_of(r.e.off):
		return
	var w := Facade.new(arena, r.e.foot, r.e.foot, r.e.off, Vector3.UP.cross(r.e.off), me.last.no_window() or me.last.friends(), me.last.fallen, 0, 9)
	walls[r.e.off] = w
	arena.game.add_child(w)

# For last.gd as well: the fall goes on past the same wall.
func wall_of(off: Vector3) -> Facade:
	var w: Variant = walls.get(off)
	return w if is_instance_valid(w) and not w.is_queued_for_deletion() else null

# The wall of the tower, which only the player's eyes can meet: in through a window, or against the stone. Returns whether the flight is over.
func touches(w: Facade, delta: float) -> bool:
	var eyes: Vector3 = me.camera.global_position
	var s := (eyes - w.origin).dot(w.along)
	var stone := w.stone_at(s)
	if stone == -INF:
		return false
	if eyes.y > w.top + Arena.FLOOR_H / 2 + 0.3: # the windows stand a little out from the tower, and up here is only the tower
		stone -= Facade.DEEP
	var gap := (eyes - w.origin).dot(w.off) - stone
	var into: float = -me.velocity.dot(w.off)
	if gap < -3.5 or gap > 9:
		return false
	if into > 1.0:
		var soon := maxf(gap - NEAR, 0) / into
		var there := Vector2(s + me.velocity.dot(w.along) * soon, eyes.y - 0.45 + me.velocity.y * soon)
		var best := {}
		for window: Dictionary in w.windows:
			var miss := Vector2(window.s, window.y).distance_to(there)
			if miss < 3.0 and (not best or miss < Vector2(best.s, best.y).distance_to(there)):
				best = window
		if best:
			var off := Vector2(best.s, best.y) - there
			if gap < NEAR + into * delta * 2 and absf(off.x) < 1.2 and absf(off.y) < 1.5:
				falls_off(best)
				return true
			if soon > 0.05: # the player means the window, and the wings do the rest
				var helps := off / soon * minf(5 * delta, 1)
				me.velocity += w.along * helps.x + Vector3.UP * helps.y
	if gap < NEAR:
		me.position += w.off * (NEAR - gap) * minf(delta * 14, 1)
		if into > 0:
			me.velocity += w.off * into
		if into > HITS: # against the stone. The wings fold up, and the player slides down the wall
			var at := eyes - w.off * gap
			arena.play_for_all("back_stone", at)
			me.rattle(1.6)
			me.neck.speed += Vector3(2.4, 0, randf_range(-1.5, 1.5))
			me.velocity += w.off * 1.5
			hit()
			falls_off()
			return true
	return false

# The wings carry the player no longer: from here on everything is as in any fall past the tower (last.gd). through: the window the player flies in by.
func falls_off(through := {}) -> void:
	var here: Vector3 = me.camera.global_position
	var fast := me.velocity
	me.flight.level = arena.level # a player without wings comes here, too, from under the floor (arena.gd)
	var r: Dictionary = me.flight.rim(12.0)
	if not r:
		var there: Array = me.edge.nearest()
		r = {stand = there[0], e = there[1], gap = INF} if there else no_edge()
	folds()
	stoop = -1.0
	if me.holds.has("knife"): # a parasite keeps both hands busy, and the edge needs one
		me.holds.drop("knife")
	me.flight.ends()
	me.position.y = r.stand.y # where friends look for the player
	me.edge.comes_down(r.e, here, fast, r.gap < 2.0 and here.y > r.e.foot.y - me.last.CRADLE)
	if through and me.last.how == "falls":
		me.last.goes_in(through)

# Nowhere on this floor is an edge that a hand could hold.
func no_edge() -> Dictionary:
	var out := from_tower()
	var off := Vector3(signf(out.x), 0, 0) if absf(out.x) > absf(out.z) else Vector3(0, 0, signf(out.z) if out.z else 1.0)
	var foot := (me.position - out) * FLAT + Vector3.UP * ground()
	return {stand = foot - off * 0.5, gap = INF, e = {foot = foot, off = off, side = Vector2i(roundi(off.x), roundi(off.z)), no = 0, high = 0.0, deep = 0.0, pane = -1, cell = arena.cell_of(foot - off)}}

# --- What the dead tree brings ---

# C: the wings are tucked in, the player hangs in the air for a moment, and then goes down like a stone.
func dives() -> void:
	stoop = 0.0
	stooped = me.position.y
	arena.hud.learn.call("dived")
	me.body.speed += Vector3(0, 1.6, 0)
	me.arms.speed += Vector3(0, -1.6, 0.8)
	me.neck.speed += Vector3(-0.8, 0, 0)

func stoops(speed: Vector3, ahead: Vector3, delta: float) -> Vector3:
	var before := stoop
	stoop += delta
	if stoop < DIVE.tucks:
		return speed.lerp(Vector3.UP * 1.5 + speed * FLAT * 0.5, 1 - exp(-14 * delta))
	if before < DIVE.tucks:
		arena.play_for_all("updraft", me.position + Vector3.UP, 0.8)
		me.rattle(0.5)
	var way := (ahead * FLAT).limit_length(sqrt(1 - DIVE.steep ** 2)) # where the player looks, and never flatter than that
	way.y = -sqrt(1 - way.length_squared())
	return speed.move_toward(way * DIVE.fast, DIVE.push * delta)

# For flight.gd: the player is down. After a dive the floor breaks, the wings are thrown open, and whatever stands near flies.
func slams(at: Vector3) -> void:
	if stoop < 0:
		return
	stoop = -1.0
	life -= ROTS.slam
	flares = 0.55
	beat = 0.0
	quakes(at, clampf((stooped - at.y) / DIVE.high, 0.15, 1.0))

# The player hits the floor that hard: after a dive, or off the rope of the hook (hook.gd).
func quakes(at: Vector3, much: float) -> void:
	arena = me.arena
	var from_low := func(two: Array) -> float: return lerpf(two[0], two[1], much)
	var reach: float = from_low.call(SLAM.reach)
	me.safe = maxf(me.safe, 1.0)
	me.shake = maxf(me.shake, 0.9 + 0.6 * much)
	me.body.speed += Vector3(0, -3.0, 0)
	me.neck.speed += Vector3(-2.4, 0, randf_range(-1.4, 1.4))
	arena.play_for_all("heel_wave", at, lerpf(1.1, 0.85, much))
	me.flight.ring(at, Vector3.UP, 1.4)
	Wreck.cracks(arena, at + Vector3.UP * 0.012, reach * 0.6, 9, true)
	for k in 5: # around the player, never in the player's face
		Wreck.dust(arena, at + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 5) * 3.0, 0.5 + 0.4 * much)
	for k in 12: # a wall of dust that runs outwards
		var way := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 12)
		var d = arena.burst(at + way * 1.6 + Vector3.UP * 0.1, Color("7a7264"), 7, 0.12)
		d.direction = way + Vector3.UP * 0.2
		d.spread = 12
		d.slowest = 5
		d.fastest = 7 + 9 * much
		d.damping = 9
		d.life = 0.8
		d.shrinks = true
	var c: Vector2i = arena.cell_of(at)
	for x in range(-3, 4):
		for y in range(-3, 4):
			var there: Vector3 = (arena.cell_center(c.x + x, c.y + y) - at) * FLAT
			if arena.map.get(c + Vector2i(x, y)) == "c" and there.length() < reach * 0.75:
				arena.smash(c + Vector2i(x, y), there.normalized())
	if at.y < ground() + 1.75: # on top of a container the gas bottles beside the container stay whole, or the container goes under the player's boots
		arena.loose.blasted(at, reach, 60)
	shoves(at, reach + maxf(at.y - ground(), 0) * 0.5, from_low.call(SLAM.power), from_low.call(SLAM.power) * 0.75, int(from_low.call(SLAM.hurts)))

# V kept down (blows.gd): both wings go up, and one beat blows everybody away.
func gusts() -> bool:
	if not Nails.has("gust") or not worn() or donning >= 0 or tired > 0 or stoop >= 0 or me.edge.how or me.fall.helpless() or me.graft.worn() and not open:
		return false
	tired = GUST.rests
	beat = -GUST.winds
	flares = 1.0
	arena.hud.learn.call("gusted")
	arena.play_for_all("sail_lift", me.position + Vector3.UP, 1.15)
	me.body.speed += Vector3(0, 0.9, 0.9)
	me.arms.speed += Vector3(0, 1.4, 0.6)
	return true

func blows() -> void:
	life -= ROTS.beat
	var at := me.position
	me.rattle(0.8)
	me.body.speed += Vector3(0, -2.8, 1.4)
	me.neck.speed += Vector3(-1.8, 0, randf_range(-0.8, 0.8))
	me.arms.speed += Vector3(0, -1.2, -1.8)
	arena.play_for_all("sail_beat", at + Vector3.UP, 0.78, 4)
	arena.play_for_all("updraft", at + Vector3.UP, 0.9)
	if open: # and in the air the beat holds the player for a moment
		me.velocity.y = maxf(me.velocity.y, -1.0)
	var under: Dictionary = arena.ray(at + Vector3.UP * 0.5, at + Vector3.DOWN * 6, Arena.SOLID)
	if under:
		arena.play("beat_dust", under.position)
		for k in 14:
			var way := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 14)
			var d = arena.burst(under.position + way * 1.5 + Vector3.UP * randf_range(0.1, 0.9), Color("8a8274").darkened(randf() * 0.4), 7, 0.09)
			d.shine = 0
			d.direction = way + Vector3.UP * 0.12
			d.spread = 9
			d.slowest = 9
			d.fastest = 19
			d.damping = 11
			d.gravity = 0.5
			d.life = 0.7
			d.shrinks = true
	var lies: Array = arena.loose.things.values().filter(func(b: Variant) -> bool: return is_instance_valid(b) and not b.is_in_group("gibs"))
	for b: Variant in lies + me.get_tree().get_nodes_in_group("gibs"): # a gas bottle rolls away and stays whole
		if b is RigidBody3D and b.global_position.distance_to(at) < GUST.reach:
			if b.has_meta("thing"):
				arena.loose.wakes(b)
			b.apply_central_impulse((((b.global_position - at) * FLAT).normalized() * 7 + Vector3.UP * 2.5) * b.mass)
	shoves(at, GUST.reach, GUST.power[0], GUST.power[1], 0)

# Every enemy near flies away from there, over the edge too. Who stands behind a wall doesn't.
func shoves(at: Vector3, reach: float, near: float, far: float, hurts: int) -> void:
	for e in arena.near(at, reach):
		if e.rising > 0 or e.parts or e.clutch or e.health <= 0 or me.holds.keeps(e) or e.position.y > at.y - 1.5 and arena.ray(at + Vector3.UP, e.middle(), Arena.WORLD): # from the top of a container the blow goes down on all sides
			continue
		var out: Vector3 = (e.position - at) * FLAT
		var power := lerpf(near, far, clampf(out.length() / reach, 0, 1))
		out = out.normalized() if out.length() > 0.1 else -me.basis.z
		var much := int(hurts * sqrt(e.toughness(maxi(arena.wave, 1))))
		if e.boss or e.giant or e.kind == "brute":
			e.stagger(out, power * 1.2)
			if much:
				e.hurt(much)
		else:
			arena.hurl(e, out, power, much)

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
	var limp := smoothstep(0, 0.6, tired) * float(flares <= 0 and stoop < 0)
	spread = move_toward(spread, 1.0 if open or flares > 0 else 0.85 * limp, delta / (0.22 if beat >= 0 else 0.1))
	look.rots(torn_of(life))
	look.poses(smoothstep(0, 1, spread), beat, 1.0, limp * (1.0 if not open else 0.4) * (1 + 0.06 * sin(tired * 9)))
	if spread > 0: # with open wings the body lies on the air, and the wings hang from the shoulders beside the eyes
		var flat := Basis(Vector3.UP, me.rotation.y) * Basis.from_euler(Vector3(clampf(me.camera.rotation.x * 0.4, -0.5, 0.3), 0, clampf(-(me.basis.inverse() * me.velocity).x * 0.05, -0.5, 0.5)))
		back = back.interpolate_with(Transform3D(flat, eyes.origin + flat * Vector3(0, -0.2, 0.12)), smoothstep(0, 1, spread))
	look.global_transform = back.scaled_local(Vector3.ONE * SCALE)

# For mate.gd: how rotten, open or folded, and how far into a beat.
func byte() -> int:
	return torn_of(life) | int(open or flares > 0) << 2 | clampi(int(beat / BEATS.takes * 31), 0, 31) << 3

static func shows(wings: Look, said: int, delta: float) -> void:
	wings.rots(said & 3)
	var opened: float = move_toward(wings.get_meta("spread", 0.0), float(said >> 2 & 1), delta / 0.22)
	wings.set_meta("spread", opened)
	var into := (said >> 3) / 31.0 * BEATS.takes
	wings.poses(smoothstep(0, 1, opened), into if into < BEATS.takes else BEATS.takes + 0.01 * (Time.get_ticks_msec() % 100000) / 10.0)

func says() -> String:
	if not worn() or donning >= 0:
		return ""
	var knows := func(what: String) -> bool: return arena.hud.learnt(what) >= 3
	if open:
		if me.position.y < ground() - 2.5 and arena.hud.learnt("window") < 3 and walls.values().any(func(w: Variant) -> bool: return is_instance_valid(w) and not w.shut):
			return "Fly in through a lit window"
		if left() > 0 and not knows.call("flapped"):
			return "[SPACE] Beat the wings, and rise"
		return "[C] Dive and slam the floor" if Nails.has("dive") and not knows.call("dived") and arena.is_roof(me.position) else ""
	if Nails.has("gust") and tired <= 0 and me.is_on_floor() and not knows.call("gusted") and arena.near(me.position, 5.0):
		return "Keep V down: blow the enemies away"
	return "[SPACE] Open the wings in the air" if not knows.call("glided") else ""

func more() -> Array[String]:
	return [("C dives" if Nails.has("dive") else "C folds the wings"), "look down for speed, look up to rise"] if open else ["jump, then once more"]
