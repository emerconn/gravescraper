extends Node3D
# The player rides the KABOOM down to the street (idea 46 of issue #84). F beside a warhead at the edge, or F just after a boot has sent the warhead over, and
# the player sits on top: one fist on the chain, a hat in the other hand. The ride is the end of the run, and the floor is won.
#
# how: mounts (up onto the parapet), tips (the warhead hangs over the edge, and SPACE is the last way back), leaps (after a warhead that falls already),
#      dives (between the skyscrapers, where the player looks), back (off again, onto the roof), white (the street), over.
#
# As in every fall the player's own place waits at the edge (`me.position`), so paths, light and enemies work as ever, and only the eyes fall (`eyes`). The
# warhead is the warhead from the floor (warhead.gd), in the mood `ridden`. Friends see rider and hat without more code (mate.gd), from `base`.

const Arena := preload("res://game/arena.gd")
const Adrift := preload("res://game/adrift.gd")
const Giants := preload("res://game/giants.gd")
const Mate := preload("res://game/mate.gd")
const FLAT := Vector3(1, 0, 1)
const NEAR := {hand = 2.3, edge = 2.6, leap = 5.5, deep = 7.0} # metres: from the player to the warhead, from the warhead to the edge, and as far as the player jumps after a falling warhead
const MOUNTS := 0.7 # seconds until the player sits on the warhead on the parapet
const TIPS := 1.2 # and until the warhead has tipped too far
const LEAPS := 0.55
const BACK := 0.4
const SEAT := Vector3(0, 0.3, 0.42) # as the warhead sees the place, with the nose at -Z
const TALL := 0.6 # metres from there to the eyes
const REIN := Vector3(-0.02, 0.47, -0.1) # where the fist holds the chain
const DIVES := {flat = -0.4, steep = -1.25, over = 0.2, turns = 1.25, slow = 25.0, fast = 43.0, spur = 9.0, gains = 11.0} # radians down, how much higher the nose points than the player looks, radians a second, and metres a second
const AHEAD := [0.0, 0.35, -0.35, 0.75, -0.75, 1.2, -1.2, 1.7, -1.7] # radians to the side, in which the wind looks for a way
const STEERS := 1.0 # seconds after the last turn of the mouse until the wind takes the warhead round the corners again
const SPURS := 1.4 # seconds that a slap with the hat drives the warhead on
const ROOM := 1.0 # metres the warhead keeps from a wall
const HEAD_ON := 0.6 # and how straight into the wall the warhead has to fly to go off there: a cosine
const FAR := 330.0 # metres around the tower in which there are walls to hit
const TOO_LONG := 26.0 # seconds, and the warhead goes straight down
const LIGHT := {white = 0.5, black = 1.3} # seconds after the street: how long everything is white, and when the player's eyes open in the grave
const JUMPERS := {first = 6, again = 0.8, pull = 13.0, most = 39.0} # enemies who jump after the rider, and seconds from one enemy out of a window to the next
const TAKEN := 0.42 # share of the way down at which the photograph is taken
const POSES := 0.32 # seconds until the hat is up high
const PHOTO := 1 << 18 # the render layer of the rider on the photograph, which the player's own eyes leave out
const OWN := 1 << 15 # and the layer of what the player sees of the player, which the photograph leaves out

var me: CharacterBody3D
var arena: Node3D
var bomb: RigidBody3D
var how := ""
var t := 0.0
var since := 0.0 # seconds since F
var edge := {} # what edge.gd says about the edge
var off := Vector3.FORWARD
var from := Transform3D() # how the warhead lay,
var eyes_from := Vector3.ZERO # and where the player's eyes were
var at := Vector3.ZERO # the warhead's middle
var at_was := Vector3.ZERO
var turn := Quaternion.IDENTITY # which way the warhead flies, with the nose at -Z
var turn_was := Quaternion.IDENTITY
var eyes := Vector3.ZERO
var eyes_was := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var turns := 0.0 # radians a second
var fast := 0.0
var high := 1.0 # metres from the roof to the street
var spur := 0.0
var sway := Arena.Player.Spring.new(90, 9) # of the rider, against the warhead
var towers: Array = [] # every wall the warhead could hit: [size, middle, how the wall is turned]
var close: Array = [] # and the walls near the warhead
var next_word := 0.0 # seconds until friends hear again how the warhead lies in the air
var steered := 0.0 # seconds in which the wind gives way, because the player steers
var feeler := 0 # which of `AHEAD` the wind looks at in this step
var freest := 0.0 # how good the best way was so far, and how far to the side
var way_out := 0.0
var avoids := 0.0 # how hard the wind takes the warhead round a corner
var scraped := 0.0 # seconds until the next scrape counts
var hat: MeshInstance3D
var tack: Node3D # the chain round the warhead, for the player's fist
var waves := 0.0 # where in the swing the hat is
var glow: OmniLight3D # the light of the street
var wind: Node
var gusts := 0.0
var jumpers: Array[Dictionary] = [] # {on, at, speed, spin, wait, place: where beside the rider the enemy falls}
var next_jump := 0.0
var taken := false # the photograph
var posing := 0.0 # seconds with the hat up high for the photograph
var white: MeshInstance3D
var left := 0 # what the enemies were worth who were still there, or still to come, when the warhead met the street

# --- Getting on ---

# The warhead that F would take the player up on: at the edge, or just gone over the edge. Null if there is none, or a KABOOM is under way.
static func finds(me: CharacterBody3D) -> Variant:
	var arena: Node3D = me.arena
	var bombs := arena.get_tree().get_nodes_in_group("warheads")
	if not bombs or not may(me):
		return null
	var best: Variant = null
	var least := INF
	for w: RigidBody3D in bombs:
		var to: Vector3 = w.position - me.position
		var far := to.length()
		if w.split or w.is_queued_for_deletion() or far >= least or arena.carriers.busy(w) or (to * FLAT).normalized().dot(-me.basis.z) < 0.35:
			continue
		if falls(arena, w) and far < NEAR.leap or w.mood == "lies" and w.held <= 0 and far < NEAR.hand and absf(to.y) < 1.4 and edge_by(me, w):
			best = w
			least = far
	return best

static func may(me: CharacterBody3D) -> bool:
	var arena: Node3D = me.arena
	return me.fall.armed() and not me.down and not me.edge.how and not arena.over and not arena.collapse and not arena.crane and arena.lean.far < 6 and not arena.freefall.how and me.holds.free_for("rodeo")

# A warhead that a boot has sent over the edge, and that is still near enough to jump after.
static func falls(arena: Node3D, w: RigidBody3D) -> bool:
	return w.mood in ["lies", "thrown", "down"] and w.t >= 0 and w.position.y > arena.level.position.y - NEAR.deep and arena.map.get(Arena.cell_at(w.position), " ") == " " and not arena.rig

# The edge beside the warhead, on the side to which the player looks, or nothing. Not down a hole in the middle of the floor.
static func edge_by(me: CharacterBody3D, w: RigidBody3D) -> Dictionary:
	var ground := Vector3(w.position.x, me.position.y, w.position.z)
	var e: Dictionary = me.edge.find(ground, -me.basis.z, NEAR.edge)
	if not e:
		e = me.edge.find(ground, (w.position - me.position) * FLAT, NEAR.edge)
	return e if e and not me.last.is_hole(e.foot + e.off * 0.6, e.off) and not me.last.is_well(e.foot + e.off * 0.6) else {}

# For the console: a warhead beside the nearest edge, with the player right behind the warhead. False where the player can't ride.
static func brings(me: CharacterBody3D) -> bool:
	var there: Array = me.edge.nearest() if may(me) and me.arena.wave > 0 and not me.arena.next else []
	if not there:
		return false
	var e: Dictionary = there[1]
	me.position = e.foot - e.off * 2.4 + Vector3.UP * 0.05
	me.velocity = Vector3.ZERO
	me.rotation.y = atan2(-e.off.x, -e.off.z)
	me.camera.rotation.x = -0.35
	var lies := Transform3D(Basis(Vector3.UP, atan2(e.off.x, e.off.z)) * Basis(Vector3.BACK, PI / 2), e.foot - e.off * 1.0 + Vector3.UP * 0.4)
	me.arena.carriers.lays("bomb", lies, Vector3.ZERO)
	return true

# F. Returns false if something stronger has the player.
static func begins(me: CharacterBody3D, w: RigidBody3D) -> bool:
	var leaps := falls(me.arena, w)
	var e := edge_by(me, w) if not leaps else {off = ((w.position - me.position) * FLAT).normalized()}
	if not e or not me.holds.free_for("rodeo"):
		return false
	var r: Node3D = new()
	r.me = me
	r.arena = me.arena
	r.bomb = w
	r.edge = e
	r.off = e.off
	r.how = "leaps" if leaps else "mounts"
	me.arena.game.add_child(r)
	return true

func _ready() -> void:
	top_level = true
	me.holds.take("rodeo", self)
	from = bomb.global_transform.orthonormalized()
	at = from.origin
	at_was = at
	eyes_from = me.camera.global_position
	eyes = eyes_from
	eyes_was = eyes
	yaw = atan2(-off.x, -off.z)
	pitch = 0.1 if how == "mounts" else -0.5
	fast = bomb.linear_velocity.length() if how == "leaps" else 0.0
	turn = way_of()
	turn_was = turn
	high = maxf(at.y - Arena.City.STREET, 20.0)
	bomb.ridden_by(me_number())
	me.camera.cull_mask &= ~PHOTO
	me.velocity = Vector3.ZERO
	me.dodging = 0
	me.sprinting = false
	if how == "mounts":
		me.position = Vector3(edge.foot.x, me.position.y, edge.foot.z) - off * 0.46
		if edge.pane >= 0:
			arena.shell.break_pane(edge.pane, off)
	Arena.Player.Armory.fists(me)
	hat = headgear()
	hat.hide()
	add_child(hat)
	tack = reins()
	add_child(tack)
	arena.play("shell_boot")
	arena.play("shell_lift", at)
	me.body.speed += Vector3(0, -1.2, -1.0)
	me.rattle(0.5)
	arena.hud.learn.call("rodeo")
	tells()

func me_number() -> int:
	return arena.coop.net.me if arena.coop else 0

# Friends hear who sits on the warhead, or that nobody does any more.
func tells() -> void:
	arena.carriers.tell(["ridden", bomb.id, me_number() if how != "back" else -1, bomb.global_transform])

func way_of() -> Quaternion:
	return (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, clampf(turns * 0.5, -0.7, 0.7))).get_rotation_quaternion()

func nose() -> Vector3:
	return turn * Vector3.FORWARD

# In the warhead's model the nose is up (`piece` in warhead.gd), and here the nose is ahead.
static func laid(q: Quaternion, there: Vector3) -> Transform3D:
	return Transform3D(Basis(q) * Basis(Vector3.RIGHT, -PI / 2), there)

# --- For holds.gd ---

func still() -> bool:
	return how == "white" or how != "over" and is_instance_valid(bomb) and not bomb.is_queued_for_deletion()

func says() -> String:
	if how in ["mounts", "tips"]:
		return "[SPACE] Back onto the roof"
	return "[V] Slap the warhead: faster" if how == "dives" and t > 0.8 and t < 2.7 and arena.hud.learnt("slapped") < 2 else ""

func more() -> Array:
	return ["the ride wins the floor, and ends your run" if not me.edge.friends() else "the ride wins the floor for everybody"] if how in ["mounts", "tips"] else ["the warhead flies where you look"]

func use() -> void: pass

# V, or a click: the hat comes down on the warhead, and the motor coughs.
func slaps() -> void:
	if how != "dives" or spur > SPURS - 0.4:
		return
	spur = SPURS
	arena.hud.learn.call("slapped")
	arena.play("shell_knock", at, 1.15, 3)
	arena.play("motor_split", at, 1.3, -4)
	arena.play("struggle_up", null, 1.25, 3)
	me.rattle(0.9)
	sway.speed += Vector3(0, 1.4, 2.2)

# Something stronger has the player, the run is over, or the ride is.
func let_go() -> void:
	if how == "over":
		return
	var was := how
	how = "over"
	me.holds.end("rodeo")
	arena.hush(wind)
	Arena.rid_all(me.grabbing)
	me.limbs.lets_go()
	me.velocity = Vector3.ZERO
	me.fall.lids = 1.0
	Arena.rid(white)
	if was in ["mounts", "tips", "back"] and is_instance_valid(bomb) and not bomb.is_queued_for_deletion():
		bomb.lies_again(edge.foot - off * 1.3 + Vector3.UP * 0.45, -off * 1.5)
	elif was in ["leaps", "dives"] and is_instance_valid(bomb) and not bomb.is_queued_for_deletion(): # the warhead flies on without a rider
		bomb.mood = "lies"
		bomb.over_the_edge()
	queue_free()

# --- Sixty times a second, instead of moving the player (player.gd) ---

func carries(delta: float) -> void:
	t += delta
	since += delta
	me.velocity = Vector3.ZERO
	me.velocity_was = Vector3.ZERO
	me.edge.left_at = Vector3.ZERO
	me.safe = maxf(me.safe, 1.0)
	me.in_air = 0.0
	at_was = at
	turn_was = turn
	eyes_was = eyes
	sway.step(Vector3.ZERO, delta)
	match how:
		"mounts", "tips": climbs(delta)
		"leaps", "dives": dives(delta)
		"back": steps_off()
		"white": blinds()
	if how == "over":
		return
	next_word -= delta
	if next_word <= 0 and how != "white":
		next_word = 0.1
		arena.carriers.tell(["goes", bomb.id, laid(turn, at), nose() * fast])
	if Input.is_action_just_pressed("melee") or Input.is_action_just_pressed("shoot"):
		slaps()

# Where the eyes of the rider belong. The rider's back stays half upright, however steeply the warhead falls.
func seat(there: Vector3, q: Quaternion) -> Vector3:
	var up := (q * Vector3.UP).lerp(Vector3.UP, 0.45).normalized()
	return there + q * SEAT + up * TALL + q * sway.at * arena.hud.movement.value

# Up onto the parapet, one leg over, and then the nose sinks. Down there is the street.
func climbs(delta: float) -> void:
	if Input.is_action_just_pressed("jump"):
		how = "back"
		t = 0.0
		eyes_from = eyes
		arena.play("neck_jump")
		tells()
		return
	var rim: Vector3 = edge.foot + off * (edge.deep * 0.5 + 0.1) + Vector3.UP * (edge.high + 0.36)
	if how == "mounts":
		var u := clampf(t / MOUNTS, 0, 1)
		at = from.origin.bezier_interpolate(from.origin + Vector3.UP * 0.9, rim - off * 0.5 + Vector3.UP * 0.5, rim, smoothstep(0, 1, u))
		eyes = eyes_from.lerp(seat(at, turn), smoothstep(0.15, 1, u)) + Vector3.UP * sin(u * PI) * 0.18
		if u >= 1:
			how = "tips"
			t = 0.0
			arena.play_for_all("shell_falls", at, 0.8)
			arena.play("strain", at, 1.2)
			me.rattle(0.8)
			me.edge.crumbs(edge.foot + off * edge.deep + Vector3.UP * edge.high, 26, off, 2.0)
		return
	var u := clampf(t / TIPS, 0, 1)
	var rocks := sin(t * 9) * 0.05 * (1 - u) # the warhead can't decide yet
	pitch = 0.1 + rocks - 0.95 * u * u * u
	looks_down(pitch - 0.12, delta * 7)
	turn = way_of()
	at = rim + off * (0.25 * u + 0.75 * u * u * u) + Vector3.DOWN * 0.3 * u * u * u
	eyes = eyes.lerp(seat(at, turn), 1 - exp(-delta * 14))
	if Engine.get_physics_frames() % 6 == 0:
		me.edge.crumbs(edge.foot + off * edge.deep + Vector3.UP * edge.high, 5, off, 1.6)
	if u >= 1:
		goes()

# Nothing holds the warhead any more.
func goes() -> void:
	how = "dives"
	t = 0.0
	fast = maxf(fast, 4.0)
	arena.carriers.gone(bomb)
	arena.sounds.passing("shell_whistle", bomb, at)
	arena.play("drop_breath")
	arena.play("struggle_up", null, 1.15, 4)
	wind = arena.sounds.play_on("fall_wind")
	me.rattle(1.2)
	sway.speed += Vector3(0, 2.2, 1.6)
	glow = Arena.lamp_of(Color("ffa050"), 15.0, 0.0)
	glow.light_specular = 0.2
	add_child(glow)
	learns_walls()
	jump_after()

# Back onto the roof, and the warhead rolls in after the player.
func steps_off() -> void:
	var u := clampf(t / BACK, 0, 1)
	eyes = eyes_from.lerp(me.position + Vector3.UP * me.EYES, smoothstep(0, 1, u)) + Vector3.UP * sin(u * PI) * 0.15
	if u >= 1:
		let_go()

# --- The fall ---

func dives(delta: float) -> void:
	spur -= delta
	scraped -= delta
	steered = STEERS if me.turned.length() > 0.004 else maxf(steered - delta, 0) # radians the mouse has turned the view since the last step
	var looks: float = clampf(me.camera.rotation.x + DIVES.over, DIVES.steep, DIVES.flat)
	if since > TOO_LONG or (at - arena.city.middle).slide(Vector3.UP).length() > FAR - 30:
		looks = DIVES.steep
	var wits := smoothstep(0.2, 1.2, t) if how == "dives" else 0.0 # at first only the weight says where the warhead goes
	var wants := clampf(clampf(angle_difference(yaw, me.rotation.y) * 2.4, -1, 1) * wits + round_corners(), -1, 1) * float(DIVES.turns)
	turns = move_toward(turns, wants, delta * 4.5)
	yaw += turns * delta
	me.rotate_y(clampf(round_corners(), -1, 1) * DIVES.turns * delta) # the view comes along round the corner, or a rider who keeps still would pull the warhead back into the wall
	pitch = lerpf(pitch, lerpf(-0.75, looks, wits), 1 - exp(-delta * 1.9))
	var steep := inverse_lerp(DIVES.flat, DIVES.steep, pitch)
	fast = move_toward(fast, lerpf(DIVES.slow, DIVES.fast, clampf(steep, 0, 1)) + (DIVES.spur if spur > 0 else 0.0), DIVES.gains * delta)
	if wits < 1: # the eyes go where the nose goes, down to the street, until the rider has wits again
		looks_down(pitch - DIVES.over, delta * 5 * (1 - wits))
	turn = way_of()
	if Engine.get_physics_frames() % 15 == 0:
		picks_walls()
	feels_ahead()
	var out := wall_at(at + nose() * 0.6)
	if out:
		meets(out)
		if how != "dives":
			return
	at += nose() * fast * delta + Vector3.DOWN * 2.0 * exp(-since) * delta
	var there := seat(at, turn)
	if how == "leaps":
		var u := clampf(t / LEAPS, 0, 1)
		eyes = eyes_from.lerp(there, smoothstep(0, 1, u)) + Vector3.UP * sin(u * PI) * 0.5
		if u >= 1:
			arena.play("shell_knock", at, 0.9, 3)
			goes()
		return
	eyes = there
	flies(delta)
	if (high - (at.y - Arena.City.STREET)) / high > TAKEN:
		posing += delta
		if posing > POSES and not taken:
			taken = true
			photographs.call_deferred()
	if at.y < Arena.City.STREET + 1.4:
		strikes()

func looks_down(to: float, much: float) -> void:
	me.camera.rotation.x = lerpf(me.camera.rotation.x, to, clampf(much, 0, 1) * minf(arena.hud.movement.value, 1))
	me.rotation.y = lerp_angle(me.rotation.y, yaw, clampf(much, 0, 1))

# Wind, the light from the street, dust that shoots past, and what the ride does to the rider's back.
func flies(delta: float) -> void:
	var u := clampf(fast / DIVES.fast, 0, 1.2)
	var deep := 1 - (at.y - Arena.City.STREET) / high
	if is_instance_valid(wind):
		wind.pitch_scale = 0.62 + 0.62 * u
		wind.volume_db = Arena.Sfx.LEVELS.fall_wind - 9 * (1 - u) - 6 * (1 - smoothstep(0, 1.5, t))
	me.rattle(0.12 + 0.3 * u * u + 0.5 * float(spur > 0))
	sway.speed += Vector3(randfn(0, 0.5) - turns * 0.12, randfn(0, 0.6), randfn(0, 0.3)) * u
	me.neck.speed += Vector3(randfn(0, 0.25), randfn(0, 0.15), randfn(0, 0.2) + turns * 0.06) * u
	glow.position = at + nose() * 2.0 + Vector3.DOWN * 2.5
	glow.light_energy = 1.6 + 2.0 * smoothstep(0.3, 1.0, deep) # bright enough to see who falls beside the rider
	if spur > 0 and Engine.get_physics_frames() % 2:
		bomb.exhaust(at_was - nose() * 0.7)
	gusts -= delta
	if gusts <= 0:
		gusts = 0.045
		for k in 3: # what hangs in the air comes up out of the dark, and is gone
			var dust = arena.burst(eyes + nose() * randf_range(9, 26) + turn * Vector3(randfn(0, 4), randfn(1.0, 3.0), 0), [Color("9aa6ac"), Color("ffb060"), Color("c8b080")][k], 4, 0.045)
			dust.shine = [0.0, 2.5, 0.0][k] # embers of the burning city among the dust
			dust.gravity = 0
			dust.slowest = 0
			dust.fastest = 0.5
			dust.life = 1.0
	if deep > 0.85 and int(t * 11) != int((t - delta) * 11): # the street screams
		arena.play("cab_warning", at, 1.0 + deep * 0.5, -6)

# Every wall around the tower, once.
func learns_walls() -> void:
	var middle: Vector3 = arena.city.middle
	for b: Array in arena.city.list:
		if absf(b[1].x - middle.x) < FAR and absf(b[1].z - middle.z) < FAR and b[0].x > 2.0 and b[0].z > 2.0:
			towers.append([b[0], b[1], b[2]])
	for r: Rect2 in arena.city.street.walls: # and the player's own tower
		var tall: float = arena.level.position.y - 1.0 - Arena.City.STREET
		towers.append([Vector3(r.size.x, tall, r.size.y), Vector3(r.get_center().x, Arena.City.STREET + tall / 2, r.get_center().y), 0.0])
	picks_walls()

# The few walls near the warhead, four times a second. Only the close walls are asked in each step: picking the walls anew for every question took 90 ms.
func picks_walls() -> void:
	close = towers.filter(func(b: Array) -> bool: return ((b[1] - at) * FLAT).length() < 60 + (b[0].x + b[0].z) * 0.5)

# Which way is out of the wall there, or zero for no wall.
func wall_at(there: Vector3) -> Vector3:
	for b: Array in close:
		var from_middle: Vector3 = (there - b[1]).rotated(Vector3.UP, -b[2])
		var inside: Vector3 = b[0] / 2 + Vector3.ONE * ROOM - from_middle.abs()
		if inside.x > 0 and inside.y > 0 and inside.z > 0:
			if inside.y < minf(inside.x, inside.z) and from_middle.y > 0:
				return Vector3.UP
			return (Vector3(signf(from_middle.x), 0, 0) if inside.x < inside.z else Vector3(0, 0, signf(from_middle.z))).rotated(Vector3.UP, b[2])
	return Vector3.ZERO

# The wind between the skyscrapers takes the warhead round the corners: how far the warhead turns away from a wall ahead, -1 to 1. A rider who does nothing
# gets down to the street. While the player steers the wind gives way, so a rider who wants the wall gets the wall.
func round_corners() -> float:
	return avoids * (1 - 0.9 * smoothstep(0, STEERS * 0.6, steered))

# One direction each step, and after the last direction the wind knows where to go.
func feels_ahead() -> void:
	var turn_by: float = AHEAD[feeler]
	var way := nose().rotated(Vector3.UP, turn_by)
	var free := 0.0
	while free < 60 and wall_at(at + way * free) == Vector3.ZERO:
		free += 4.0
	var worth := free - absf(turn_by) * 7.0 - absf(angle_difference(yaw + turn_by, me.rotation.y)) * 4.0
	if feeler == 0 or worth > freest:
		freest = worth
		way_out = turn_by
	feeler = (feeler + 1) % AHEAD.size()
	if feeler == 0:
		avoids = clampf(way_out * 2.0, -1.6, 1.6)

# Along a skyscraper, with sparks and glass, or straight into the skyscraper, and that is as good as the street.
func meets(out: Vector3) -> void:
	var into := -nose().dot(out)
	if out == Vector3.UP or into > HEAD_ON:
		strikes()
		return
	at += out * 0.35
	if into > 0:
		var along := (nose().slide(out) + out * 0.22).normalized()
		yaw = lerp_angle(yaw, atan2(-along.x, -along.z), 0.5)
		turns = 0.0
	if scraped > 0:
		return
	scraped = 0.16
	fast *= 0.94
	var spot := at - out * 0.9
	for k in 2:
		var bits = arena.burst(spot, [Color("ffc060"), Color("cfe6ea")][k], [30, 24][k], [0.05, 0.09][k])
		bits.shine = [3.0, 0.4][k]
		bits.direction = out + Vector3.UP * 0.6 - nose() * 0.5
		bits.spread = 50
		bits.fastest = 13
		bits.life = 0.9
	arena.play("iron_wall", spot, randf_range(1.0, 1.25), -4)
	arena.play("pane", spot, randf_range(0.84, 1.13), -2)
	me.rattle(1.3)
	sway.speed += turn.inverse() * out * 3.0
	me.neck.speed += Vector3(1.2, randfn(0, 1.5), randfn(0, 2.5))

# --- Enemies who jump after the rider ---

# The crowd at the edge doesn't let go, not even now.
func jump_after() -> void:
	for k in JUMPERS.first:
		var aside := Vector3.UP.cross(off) * randf_range(-3.5, 3.5)
		jumps(at_was + aside + off * randf_range(0.2, 1.5) + Vector3.UP * randf_range(0.6, 1.4), off * randf_range(5.0, 9.0) + Vector3.UP * 1.0, 0.1 + k * 0.22)

func jumps(there: Vector3, speed: Vector3, wait := 0.0) -> void:
	if not Adrift.made:
		return
	var on := MultiMeshInstance3D.new() # as in the free fall, where the same bodies fall
	on.multimesh = Arena.many_of((Adrift.made.pick_random() as MultiMesh).mesh, 1)
	on.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	on.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.layers = Arena.SEEN | 1
	on.hide()
	add_child(on)
	jumpers.append({on = on, at = there, speed = speed, wait = wait, dice = randf() * TAU, place = Vector3(randf_range(1.4, 3.4) * [-1, 1].pick_random(), randf_range(-1.2, 1.4), randf_range(-8, -3.5)), spin = Vector3(randfn(0, 2.4), randfn(0, 1), randfn(0, 1.6)), screams = randf() < 0.6})

# One more enemy, through a window that the warhead comes by.
func breaks_out() -> void:
	next_jump = JUMPERS.again * randf_range(0.7, 1.4)
	var ahead := at + nose() * fast * 1.3
	for b: Array in close:
		var from_middle: Vector3 = (ahead - b[1]).rotated(Vector3.UP, -b[2])
		var half: Vector3 = b[0] / 2
		if absf(from_middle.y) > half.y - 2 or maxf(absf(from_middle.x) - half.x, absf(from_middle.z) - half.z) > 20 or absf(from_middle.x) < half.x and absf(from_middle.z) < half.z:
			continue
		var pane: Vector3 = b[1] + from_middle.clamp(-half, half).rotated(Vector3.UP, b[2])
		var to := (ahead - pane).normalized()
		var glass = arena.burst(pane, Color("cfe6ea"), 40, 0.13)
		glass.shine = 0.5
		glass.direction = to
		glass.spread = 40
		glass.fastest = 11
		glass.life = 1.6
		arena.play("pane", pane, randf_range(0.84, 1.13), 2)
		jumps(pane, to * 11 + Vector3.UP * 3)
		return

# With every frame, or the falling bodies would tremble before the eyes, which fall as fast.
func fall_beside(delta: float) -> void:
	for j: Dictionary in jumpers.duplicate():
		j.wait -= delta
		if j.wait > 0:
			continue
		if not j.on.visible:
			j.on.show()
			j.since = since
			if j.screams:
				arena.play("long_drop", j.at, randf_range(0.85, 1.2), 0, j.on)
		j.speed.y = maxf(j.speed.y - JUMPERS.pull * delta, -JUMPERS.most)
		j.place = (j.place as Vector3).move_toward(Vector3(0, 0, -0.9), delta * 0.9) # arms out for the rider, nearer and nearer
		var goes: Vector3 = nose() * fast + (at + turn * j.place - j.at) * 1.6
		j.speed = j.speed.lerp(goes.limit_length(fast + 9), 1 - exp(-delta * 1.5 * smoothstep(0.4, 1.6, since - j.since)))
		var near: Vector3 = j.at - eyes
		if near.length() < 1.9: # never through the rider's head
			j.at += near.normalized() * (1.9 - near.length())
		j.at += j.speed * delta
		j.on.global_transform = Transform3D(Basis.from_euler(j.spin * since + Vector3.ONE * j.dice), j.at)
		if j.at.distance_to(at + nose() * 0.7) < 1.25 and how == "dives":
			rams(j)
		elif j.at.y < Arena.City.STREET + 0.5:
			arena.burst(j.at, Color("6a0808"), 26, 0.14).fastest = 9
			j.on.queue_free()
			jumpers.erase(j)

func rams(j: Dictionary) -> void:
	for k in 3:
		arena.spray(j.at + Vector3(randfn(0, 0.3), randfn(0, 0.3), randfn(0, 0.3)), nose() * 0.4 + Vector3.UP, 1.6)
	arena.play("spine_wall", j.at, randf_range(0.8, 1.0), 4)
	me.rattle(1.2)
	sway.speed += Vector3(randfn(0, 1.5), 1.6, 1.8)
	j.on.queue_free()
	jumpers.erase(j)

# --- The street ---

func strikes() -> void:
	how = "white"
	t = 0.0
	at_was = at
	eyes_was = eyes
	arena.hush(wind)
	arena.hud.learn.call("rode home")
	white = Arena.mesh_box(Vector3(3, 3, 0.01), Arena.glow(Color.WHITE, 3.0), Vector3(0, 0, -0.2))
	white.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	me.camera.add_child(white)
	for n: Node3D in [bomb, tack, hat]:
		n.hide()
	for h in me.grabbing:
		h.hide()
	var way: Vector3 = ((at - arena.city.middle) * FLAT).normalized()
	arena.play("asphalt")
	Arena.Sfx.stunned(arena.get_tree(), 0.295, 0.18)
	me.shake = 3.0
	left = arena.still_to_come() * arena.Enemy.KINDS.walker.points
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		left += e.points
	arena.carriers.tell(["rode", bomb.id, at, way])
	lands(arena, at, way)
	bomb.queue_free()

# The warhead has met the street or a skyscraper, with a player on top: the KABOOM, and the floor is won. For every machine.
static func lands(in_arena: Node3D, there: Vector3, way: Vector3) -> void:
	var middle: Vector3 = in_arena.cell_center(in_arena.area.get_center().x, in_arena.area.get_center().y)
	var rim := in_arena.floor_y(maxi(in_arena.wave, 1)) as float
	in_arena.carriers.Warhead.plume(in_arena, [middle + way * in_arena.area.size.x * 0.9 + Vector3.UP * rim], way, 1.3)
	in_arena.only_here(in_arena.breaks.show_blast.bind(there, 9.0, "airburst"))
	if not in_arena.carriers.busy():
		in_arena.carriers.flash(way)
	if not in_arena.coop or in_arena.coop.leads():
		in_arena.game.add_child(Won.new(in_arena))

# White, then black, and then the player's grave with the photograph, or with friends the stairs.
func blinds() -> void:
	me.fall.lids = 1.0 if t < LIGHT.white else 0.0
	if t < LIGHT.black or arena.over:
		return
	var lives: bool = me.god
	if lives or me.edge.friends():
		let_go()
		me.edge.wakes(me.health if lives else 0)
		return
	arena.earn(left, true) # the floor is won: everybody who was left counts,
	me.last.settled[arena.wave] = 0 # and the dead tree pays nails for the floor (nails.gd)
	me.health = 0
	me.last.buried = true # from here the eyes open in the grave (grave.gd)
	arena.game_over()

# The leader's machine waits for the wave, and what the wave leaves of the crowd falls over. A floor with a job is done, too.
class Won extends Node:
	var arena: Node3D
	var wave := 0
	var t := 0.0

	func _init(of: Node3D) -> void:
		arena = of
		wave = of.wave

	func _physics_process(delta: float) -> void:
		t += delta
		if arena.over or arena.next or arena.wave != wave or t > 90:
			queue_free()
			return
		arena.to_spawn = 0
		var clock: float = arena.City.Kaboom.ARRIVES + arena.City.Kaboom.CROSSES + 2.5
		if t > clock and int(t) != int(t - delta):
			arena.slay_all()
			if not arena.is_awed() and not arena.next:
				arena.floor_cleared()

# --- What the player sees ---

# After the player's head and gun have moved (player.gd).
func pose() -> void:
	me.head.position = me.basis.inverse() * (eyes - me.position)
	var much: float = arena.hud.movement.value
	me.head.rotation.z += (clampf(turns * 0.35, -0.5, 0.5) + sin(since * 3.1) * 0.02) * much
	me.camera.fov += 13 * clampf(fast / DIVES.fast, 0, 1.2) * much if how == "dives" else 0.0

# Every frame (holds.gd): eyes, warhead, chain, hat and hands on the way from one step to the next, all together.
func show_at(_base: Vector3, delta: float) -> void:
	if how == "over" or not is_instance_valid(bomb):
		return
	var part := Engine.get_physics_interpolation_fraction()
	me.head.position = me.basis.inverse() * (eyes_was.lerp(eyes, part) - me.position)
	if how in ["white"]:
		return
	var q := turn_was.slerp(turn, part)
	var there := at_was.lerp(at, part)
	var on := laid(q, there)
	if how == "mounts":
		on = from.interpolate_with(on, smoothstep(0, 0.8, t / MOUNTS))
		on.origin = there
	bomb.global_transform = on
	bomb.shine(bomb.beacon, float(fposmod(since, 0.36) < 0.16))
	tack.global_transform = Transform3D(Basis(q), there)
	tack.visible = how != "mounts" or t > MOUNTS * 0.6
	hands(delta, q, there)
	next_jump -= delta
	if how == "dives":
		if next_jump <= 0 and t > 1.0:
			breaks_out()
		fall_beside(delta)

# The left fist on the chain. The right glove goes up to the player's head, comes back with the hat, and swings the hat round.
func hands(delta: float, q: Quaternion, there: Vector3) -> void:
	if me.grabbing.size() < 2:
		return
	var eye: Transform3D = me.camera.global_transform.orthonormalized()
	var right: Node3D = me.grabbing[0]
	var other: Node3D = me.grabbing[1]
	var sits := how in ["tips", "dives"]
	var rein := there + q * (REIN + Vector3(sin(since * 23), sin(since * 31), 0) * 0.006 * float(how == "dives"))
	var hold: Transform3D = me.limbs.clenched(rein, (q * Vector3(0.15, -0.5, -1)).normalized())
	other.global_transform = other.global_transform.interpolate_with(hold, 1 - exp(-delta * (30.0 if sits else 9.0)))
	var u := clampf((t - 0.15) / 0.5, 0, 1) if how == "dives" else 0.0
	waves += delta * (6.2 + 4.5 * float(spur > 0)) * smoothstep(0.8, 1.2, t) * float(how == "dives")
	var low := Vector3(0.24, -0.34, -0.4) # on the warhead, before the ride
	var up := Vector3(0.12, 0.5, -0.08) # at the hat
	var swings := Vector3(0.36 + 0.13 * cos(waves), 0.2 + 0.15 * sin(waves), -0.44 + 0.1 * sin(waves + 0.6))
	var spot := low.lerp(up, smoothstep(0, 1, u)).lerp(swings, smoothstep(0.65, 1.25, t) * float(how == "dives"))
	if spur > SPURS - 0.35: # down on the warhead
		spot = spot.lerp(Vector3(0.3, -0.42, -0.5), sin((SPURS - spur) / 0.35 * PI))
	var tall := smoothstep(0, POSES * 0.8, posing) * (1 - smoothstep(POSES + 0.15, POSES + 0.7, posing))
	spot = spot.lerp(Vector3(0.44, 0.42, -0.12), tall)
	right.transform = Transform3D(Basis.from_euler(Vector3(0.75 + 0.35 * sin(waves + 1), -0.25 + 0.3 * cos(waves), -0.35 - 0.45 * cos(waves))), spot)
	hat.visible = how == "dives" and u >= 1
	hat.global_transform = eye * right.transform * Transform3D(Basis.from_euler(Vector3(-0.35, 0.2, 0.1)), Vector3(0, 0.02, -0.17))

# The player's hips, for limbs.gd, and the boots on the warhead's ribs.
func hips(_base: Vector3) -> Vector3:
	return seat(bomb.global_position, turn) - (turn * Vector3.UP).lerp(Vector3.UP, 0.45).normalized() * TALL + turn * Vector3(0, 0.08, 0.06) if is_instance_valid(bomb) else eyes + Vector3.DOWN * 0.6

func boots(feet: Array[Dictionary]) -> void:
	for i in 2:
		var side := 1.0 - i * 2
		var f: Dictionary = feet[i]
		f.was = f.at if f.at.distance_to(at) < 4 else at
		f.at = at + turn * Vector3(side * 0.36, -0.36 + 0.03 * sin(since * 9 + i * 2), 0.0)
		f.was = f.at - (at - at_was)
		f.down = false
		f.t = 1.0
		f.yaw = yaw - side * 0.35
		f.tip = 0.3

# Where friends see the rider (mate.gd): everything a friend's body copies is within a metre of here, and the warhead is right here.
func base() -> Vector3:
	return bomb.global_position if is_instance_valid(bomb) else me.position

# --- Hat and chain ---

# A gravedigger's hat: a wide brim that turns up at the sides, a dented crown, and a band.
static func headgear() -> MeshInstance3D:
	return Arena.shown(Giants.sculpt("hat", Vector3(0.36, 0.17, 0.4), Vector3i(22, 10, 24), felt, {stuff = 3}).mesh, Arena.coat)

static func felt(p: Vector3, c: Vector3i, rng: RandomNumberGenerator) -> Variant:
	var r := Vector2(p.x, p.z).length()
	var brim := roundi(1.0 + 3.4 * pow(absf(p.x), 3) - 0.8 * absf(p.z)) # how high the brim is there
	var cloth := Color("9a7444").lerp(Color("6e4f2c"), rng.randf() * 0.7)
	if r < 1.0 and r > 0.5 and c.y == maxi(brim, 0) and not (p.x > 0.5 and p.z > 0.55): # one corner is torn off
		return cloth.darkened(0.25 * smoothstep(0.8, 1.0, r))
	var wall := 0.56 - 0.05 * p.y
	var top := 9 - int(absf(p.x) < 0.16) * 2 - int(p.z > 0.2)
	if r < wall and c.y >= 1 and c.y <= top and (r > wall - 0.13 or c.y >= top - 1):
		return Color("8a1a12") if c.y in [2, 3] else cloth.lightened(0.05)
	return null

# The convict's chain, once round the warhead, with a loop that stands up for the rider's fist.
static func reins() -> Node3D:
	var root := Node3D.new()
	var steel := Arena.matte(Color("6e675c"))
	var rust := Arena.matte(Color("5a3422"))
	var all := []
	for k in 22:
		var a := TAU * k / 22 + PI / 2
		all.append([Transform3D(Basis(Vector3.BACK, a + PI / 2), Vector3(cos(a) * 0.335, sin(a) * 0.335, REIN.z)), Vector3(0.085, 0.022 + 0.022 * (k % 2), 0.05 - 0.022 * (k % 2)), rust if k % 5 == 0 else steel])
	for side: float in [-1.0, 1.0]: # up to the fist from both sides
		var foot := Vector3(side * 0.2, 0.28, REIN.z)
		var way := Vector3(REIN.x + side * 0.05, REIN.y, REIN.z) - foot
		for k in 5:
			all.append([Transform3D(Basis(Vector3.BACK, atan2(way.y, way.x)), foot + way * (k + 0.5) / 5), Vector3(0.055, 0.018 + 0.018 * (k % 2), 0.036 - 0.018 * (k % 2)), rust if k == 1 else steel])
	Arena.batch(root, all)
	return root

# --- The photograph ---

# A second camera, for one picture. The warm-up draws everything once with such a camera, and paints the body that is on the picture (warmup.gd), or the photograph would stop
# the game for two or three frames.
static func camera(in_arena: Node3D, size: Vector2i) -> SubViewport:
	var film := SubViewport.new()
	film.size = size
	film.positional_shadow_atlas_size = 0
	film.msaa_3d = in_arena.get_viewport().msaa_3d
	film.render_target_update_mode = SubViewport.UPDATE_ONCE
	var eye := Camera3D.new()
	eye.cull_mask = 0xFFFFF & ~OWN
	eye.fov = 50
	eye.far = in_arena.player.camera.far
	film.add_child(eye)
	return film

# Seen from outside, ahead of the warhead, with a flash as from a camera: the rider with the hat up, the city, and the street far below. The rider is a friend's body
# (mate.gd) that copies the player's own body for one frame, and the picture goes on the wall of the player's grave (album.gd).
func photographs() -> void:
	if how != "dives":
		return
	var film := camera(arena, Vector2i(arena.album.WIDE, arena.album.HIGH))
	arena.album.add_child(film)
	var eye: Camera3D = film.get_child(0)
	var rider := Mate.new(me_number() % Mate.LOOKS.size())
	rider.arena = arena
	arena.game.add_child(rider)
	rider.take(Mate.snap(me, arena.wave, false, false), 0.0, arena.wave, Mate.snap_hands(me))
	rider.run(0.0)
	rider.sign.hide()
	for n: GeometryInstance3D in rider.find_children("*", "GeometryInstance3D", true, false):
		n.layers = PHOTO
	var own := {}
	for n: Node in me.find_children("*", "GeometryInstance3D", true, false) + [hat]:
		own[n] = n.layers
		n.layers = OWN
	var ahead := (nose() * FLAT).normalized()
	var best := at + ahead * 2.8 + Vector3.UP * 2.0
	for spot: Vector3 in [Vector3(-1.6, 1.5, 2.7), Vector3(1.6, 1.5, 2.7), Vector3(0.6, 2.2, 3.0), Vector3(2.8, 1.2, 1.4)]:
		var there := at + ahead.cross(Vector3.UP) * spot.x + Vector3.UP * spot.y + ahead * spot.z
		if not wall_at(there):
			best = there
			break
	eye.look_at_from_position(best, at + Vector3.UP * 0.62 - ahead * 0.25)
	var flash := Arena.lamp_of(Color("fff2dc"), 9.0, 5.0, best + Vector3.UP * 0.3)
	flash.add_to_group("bare")
	arena.game.add_child(flash)
	arena.album.adds("ride", 900.0, "RODE THE BOMB HOME", film.get_texture())
	arena.play("shell_knock", best, 2.0, -6)
	var wait := arena.create_tween()
	wait.tween_interval(0.05)
	wait.tween_callback(func() -> void:
		for n: Variant in own:
			if is_instance_valid(n):
				n.layers = own[n]
		Arena.rid(rider)
		Arena.rid(flash))
