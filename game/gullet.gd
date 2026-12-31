extends RefCounted
# The player inside something round: on the way down a tunnel of the worm ("slides"), or in the throat of the worm ("swallowed", GULLET seconds to shoot or
# to beat a way out). Both have the whole player (`gullet` in holds.gd), and both end by the clock. The player hangs under the floor meanwhile, without a body to bump into.
# With friends the player hangs in the mouth of the tunnel until all friends are in there, and then everybody goes down together (`waits`). If nobody comes, the player climbs out again.

const Arena := preload("res://game/arena.gd")
const Tunnel := preload("res://game/tunnel.gd")
const LIES := 5.0 # metres under the floor that the throat is: over the sea of clouds, and away from every tube (`apart`)
const LASTS := 5.0 # seconds in the throat
const NEEDS := 330.0 # damage that opens the worm from inside on floor 1, and more with the enemies
const WAITS := 14.0 # seconds that the player hangs in the mouth of a tunnel until all friends are there, and how many metres down
const HANGS := 3.6 # deep enough that a friend can jump in over the player
const CLIMBS := 2.3 # seconds up to the next floor
const BLOWS := 5 # or so many blows of V

var worm: Node3D
var arena: Node3D
var me: CharacterBody3D
var how := ""
var t := 0.0
var from := Vector3.ZERO # the middle of the tunnel, or where the worm took the player
var under := Vector3.INF # which hole decides where the hole in the floor below is: with friends the hole of the player who leads
var level: Node3D
var needs := 1.0
var cut := 0.0
var over := false
var waits := false # for friends
var grinding: Node
var throat: Node3D
var rings: Array[MeshInstance3D] = []
var teeth: Array[MeshInstance3D] = [] # the wheels of the mouth, from behind
var light: OmniLight3D
var slit: MeshInstance3D # the way out, which gets wider
var hangs_at := Vector3.ZERO # the throat

func _init(of: Node3D, what: String) -> void:
	worm = of
	arena = of.arena
	me = arena.player
	how = what
	level = arena.level
	from = me.position
	me.edge.ends()
	if not me.holds.take("gullet", self):
		over = true
		return
	me.collision_mask = 0
	me.velocity = Vector3.ZERO
	me.aim = 0.0
	if how == "slides":
		for m: Vector3 in Tunnel.mouths(arena):
			if m.distance_to(me.position * Vector3(1, 0, 1)) < 2.2:
				from = m
		waits = has_friends()
		if waits:
			worm.steps_in(true)
			arena.play("slime_grip")
		else:
			lets_slide()
	elif how == "climbs":
		from = worm.climb
		arena.play("slime_grip", null, 0.74)
	else:
		needs = NEEDS * arena.Enemy.toughness(maxi(arena.wave, 1))
		builds()
		arena.play("whole_gulp")
		grinding = arena.sounds.play_on("throat_teeth")
		me.shake = 2.0

# Whether the player has gone into the column that leads up.
static func goes_up(of: Node3D) -> bool:
	var who: CharacterBody3D = of.arena.player
	return of.arena.next and not who.suit and not who.edge.how and not who.flight.how and not who.down and not who.last.how and ((who.position - of.column.global_position) * Vector3(1, 0, 1)).length() < 1.15 \
		and who.position.y < of.arena.level.position.y + 2.0 and of.arena.is_up()

# Whether the player stands over a tunnel, and not on the rim.
static func falls_in(of: Node3D) -> bool:
	var who: CharacterBody3D = of.arena.player
	if who.edge.how or who.flight.how or who.suit or who.last.how or who.down or of.arena.over or of.arena.collapse or who.position.y > of.arena.level.position.y - 0.35 or who.position.y < of.arena.level.position.y - 6:
		return false
	return Tunnel.mouths(of.arena).any(func(m: Vector3) -> bool: return m.distance_to((who.position - of.arena.level.position) * Vector3(1, 0, 1)) < 2.2)

func has_friends() -> bool:
	return arena.coop != null and arena.coop.net.others()

# Down, and the floor below gets ready meanwhile.
func lets_slide() -> void:
	arena.hud.did("tunnel")
	waits = false
	t = 0.0
	me.edge.chosen = true
	me.last.together = has_friends()
	me.last.fellows = arena.coop.net.here.keys() if has_friends() else []
	me.last.missed.clear()
	me.last.prepare()
	me.last.places(Tunnel.SLIDES)
	shows_below(false)
	arena.play("tunnel_slime")

# The floor below is put there while the player slides, right across the tube. The player saw a black ceiling in the tube, fell through, and saw a whole floor for a moment (the user, 2026-12-31).
func shows_below(shown: bool) -> void:
	var site: Variant = me.last.site
	if is_instance_valid(site) and site.root != arena.level:
		site.root.visible = shown

# --- holds.gd ---

func still() -> bool:
	return not over and is_instance_valid(level) and arena.level == level

func let_go() -> void:
	ends(false)

func hit() -> bool: # V
	if how == "swallowed":
		cuts(me.camera.global_position - me.camera.global_basis.z, needs / BLOWS)
		arena.play("throat_fist")
	return true

func says() -> String:
	return "SWALLOWED" if how == "swallowed" else "DOWN TOGETHER" if waits else ""

func more() -> Array:
	return ["Shoot or beat a way out"] if how == "swallowed" else ["All of you jump into the hole", "Space climbs out"] if waits else []

# --- Every step ---

# Returns false once this is over.
func step(delta: float) -> bool:
	if not over and not still():
		ends(false)
	if over:
		return false
	t += delta
	me.dragged = Vector3.UP * 0.001 # nobody falls through the floor alone
	me.velocity = Vector3.ZERO
	me.safe = 1.0
	if how == "slides":
		slides()
	elif how == "climbs":
		climbs()
	else:
		churns(delta)
	return not over

func slides() -> void:
	var down := Tunnel.FAST * t * minf(0.4 + t, 1.0) + (HANGS if has_friends() else 0.0)
	if waits:
		down = minf(HANGS, 0.6 + t * 4) + 0.05 * sin(t * 3.0)
		if t > WAITS or t > 0.5 and Input.is_action_just_pressed("jump") or not has_friends():
			worm.steps_in(false)
			spat(from, "")
			return
	me.position = from + Tunnel.bend(down) + Vector3.UP * (level.position.y - down)
	if waits:
		return
	me.rattle(0.5)
	me.neck.speed += Vector3(randfn(0, 0.5), 0, sin(t * 9.0) * 0.7)
	me.fall.lids = 1.0 - smoothstep(Tunnel.SLIDES * 0.75, Tunnel.SLIDES, t)
	if Engine.get_physics_frames() % 9 == 0:
		me.grime.splashed(me.camera.global_position, 0.6)
	if t < Tunnel.SLIDES:
		return
	var here := Vector3(from.x, level.position.y, from.z)
	ends(true)
	me.edge.chosen = true
	me.last.drops_in(here, -me.basis.z)
	me.edge.chosen = false
	me.fall.lids = 1.0
	Tunnel.goes_on(arena, under if under.is_finite() else here)

# Hand over hand up the column, jerk after jerk, and out of the hole in the next floor.
func climbs() -> void:
	var up := Arena.FLOOR_H * smoothstep(0, CLIMBS, t) + 0.12 * sin(t * 9.0) * smoothstep(0, 0.3, t)
	me.position = from + Tunnel.bend(Arena.FLOOR_H - up) + Vector3.UP * (level.position.y + up)
	me.neck.speed += Vector3(sin(t * 9.0) * 0.6, 0, cos(t * 4.5) * 0.8)
	if Engine.get_physics_frames() % 21 == 0:
		arena.play("slime_grip")
		me.rattle(0.4)
	if not arena.next or arena.next != worm.climb_of: # the player who leads has sent the next floor away
		spat(from, "")
	elif t >= CLIMBS:
		spat(from, "", arena.upper.get("map", arena.map), Arena.FLOOR_H)

# --- The throat ---

func builds() -> void:
	throat = Node3D.new()
	arena.game.add_child(throat)
	var skin: Arena.Paint = worm.body.skin
	for k in 9:
		var m := Arena.shown(worm.Look.ring(0), skin)
		m.position.z = (k - 4) * 0.52
		rings.append(m)
		throat.add_child(m)
	for k in 5: # the mouth grinds on at one end, and at the other end the throat gets narrower towards the stomach
		var m := Arena.shown(worm.Look.wheel(k) if k < 3 else worm.Look.ring(k - 2), skin)
		m.position.z = -2.05 + k * 0.2 if k < 3 else 1.75 + (k - 3) * 0.3
		m.scale = Vector3.ONE * [1.0, 1.0, 1.0, 0.72, 0.46][k]
		if k < 3:
			teeth.append(m)
		throat.add_child(m)
	for end: int in [-1, 1]: # nobody looks out of the throat
		throat.add_child(Arena.mesh_box(Vector3(3, 3, 0.1), Arena.matte(Color("120304")), Vector3(0, 0, end * 2.2)))
	slit = Arena.mesh_box(Vector3(0.05, 1.0, 0.05), Arena.glow(Color("ffb070"), 3.0), Vector3(0, 0, 0))
	slit.hide()
	throat.add_child(slit)
	light = Arena.lamp_of(Color("ff4a30"), 5.0, 1.6)
	light.add_to_group("bare")
	throat.add_child(light)
	var body := StaticBody3D.new()
	body.collision_layer = Arena.ENEMY
	body.set_meta("worm", worm)
	body.set_meta("throat", true)
	for k in 10: # what shots meet all around
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		var a := k * TAU / 8
		shape.shape.size = Vector3(1.4, 0.4, 5.0) if k < 8 else Vector3(4, 4, 0.3)
		shape.position = Vector3(sin(a) * 1.45, cos(a) * 1.45, 0) if k < 8 else Vector3(0, 0, 2.1 if k == 8 else -2.1)
		shape.rotation.z = -a if k < 8 else 0.0
		body.add_child(shape)
	throat.add_child(body)
	hangs_at = apart() + Vector3.UP * (level.position.y - LIES)
	me.position = hangs_at
	throat.global_basis = Basis(Vector3.UP, me.rotation.y + 0.5)
	place()

# The nearest place that is not beside a tunnel, or a shot in the throat would meet the wall of the tunnel.
func apart() -> Vector3:
	var here := from * Vector3(1, 0, 1)
	for k in 40:
		var spot := here + Vector3.FORWARD.rotated(Vector3.UP, k * 2.4) * k * 0.4
		if arena.map.get(arena.cell_of(spot), " ") != " " and Tunnel.mouths(arena).all(func(m: Vector3) -> bool: return m.distance_to(spot) > 5.6):
			return spot
	return here

func place() -> void:
	throat.global_position = me.position + Vector3.UP * me.EYES

func churns(delta: float) -> void:
	me.position = hangs_at + Vector3.UP * 0.12 * sin(t * 6.0)
	place()
	var tight := 1.0 - 0.25 * smoothstep(0, LASTS, t)
	for k in rings.size(): # squeeze after squeeze, from the mouth to the stomach
		var squeeze := tight * (0.98 - 0.13 * maxf(sin(t * 8.0 - k * 0.8), 0.0))
		rings[k].scale = Vector3(squeeze, squeeze, 1)
		rings[k].rotation.z = 0.4 * sin(t * 2.0 + k)
	for k in 3:
		teeth[k].rotation.z = t * [4.0, -5.5, 7.0][k]
	light.light_energy = 1.3 + 0.7 * sin(t * 8.0) + 3.0 * cut / needs
	me.rattle(0.55)
	me.neck.speed += Vector3(sin(t * 5.0), 0, cos(t * 4.0)) * 0.5
	if fmod(t * 8, TAU) < delta * 8:
		arena.play("inside_pulse", null, 0.84 + t * 0.05, t * 0.7)
	if Engine.get_physics_frames() % 24 == 0:
		if not me.god:
			me.health = maxi(me.health - 3, 1)
		me.grime.splashed(me.camera.global_position, 1.0)
	if cut >= needs:
		bursts_out()
	elif t > LASTS:
		digested()
	cut = maxf(cut - delta * needs * 0.02, 0)

# A shot or a blow opens the worm a little further.
func cuts(at: Vector3, much: float) -> void:
	if how != "swallowed" or over:
		return
	cut += much
	var eye: Vector3 = me.camera.global_position
	arena.spray(at, (eye - at).normalized(), 1.2)
	worm.body.flash = 1.0
	worm.sounds("dead_hit", at, 0.7, 3)
	slit.show()
	slit.global_position = at
	slit.global_transform = slit.global_transform.looking_at(eye, Vector3.UP + Vector3.RIGHT * 0.2)
	slit.scale = Vector3(1 + 9 * cut / needs, 0.4 + 1.1 * cut / needs, 1)

# The worm bursts open there, and the player is out on the floor again, all red.
func bursts_out() -> void:
	arena.play("cut_free")
	worm.hurts(int(worm.full * 0.35))
	me.grime.splashed(me.camera.global_position, 3.0)
	spat(place_to_land(), "OUT OF THE WORM")

# Too late. Alone, that is the end. Friends find the player on the floor, chewed.
func digested() -> void:
	if me.god:
		spat(place_to_land(), "")
		return
	arena.Epitaph.death = arena.Epitaph.EATEN
	var alone: bool = not arena.coop or not arena.coop.net.others()
	if alone:
		ends(true)
		me.position.y = level.position.y - LIES
		me.down = false
		me.health = 0
		arena.play("whole_gulp", null, 0.62)
		arena.game_over()
		return
	spat(place_to_land(), "")
	me.safe = 0.0
	me.health = 1
	me.hurt(99, me.position + Vector3.UP, true)

# Out of the side of the worm if the worm is over the floor, or else out of the hole that the worm went down.
func place_to_land() -> Vector3:
	if worm.mood == "goes" and worm.body.parts[7].origin.y > level.position.y:
		return worm.body.parts[7].origin * Vector3(1, 0, 1)
	return worm.to if worm.to != Vector3.ZERO else from * Vector3(1, 0, 1)

# at: the middle of a hole. The player flies out of the hole and lands on open floor beside the hole.
func spat(at: Vector3, line: String, map: Dictionary = arena.map, up := 0.0) -> void:
	var best := Vector3.INF
	for k in 16:
		var spot := at + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 16) * (3.2 if k % 2 else 4.4)
		var c: Vector2i = arena.cell_of(spot)
		if map.get(c, " ") in ".S" and (up or not arena.grid.is_point_solid(c)) and (best == Vector3.INF or spot.distance_to(from * Vector3(1, 0, 1)) < best.distance_to(from * Vector3(1, 0, 1))):
			best = spot
	if best == Vector3.INF:
		best = arena.by_stairs(0, 1.5)
	ends(true)
	me.position = Vector3(best.x, level.position.y + up + 0.6, best.z)
	me.velocity = (best - at).normalized() * 3.0 + Vector3.UP * 4.0
	me.shown.clear()
	me.shown_was.clear()
	me.shake = 2.0
	me.safe = 2.0
	worm.spares = 2.5
	arena.spray(me.position + Vector3.UP, Vector3.UP, 2.5)
	arena.only_here(func() -> void: arena.burst(at + Vector3.UP * (level.position.y + up + 0.5), Arena.BLOOD, 120, 0.12).fastest = 9.0)
	if line:
		arena.hud.announce(line)

# mine: the player has been put somewhere already, or will be in a moment. If not, the player comes back to where the player was, unless the floor is another one.
func ends(mine: bool) -> void:
	if over:
		return
	over = true
	arena.hush(grinding)
	me.holds.end("gullet")
	me.dragged = Vector3.ZERO
	me.collision_mask = me.MEETS
	me.edge.chosen = false
	me.fall.lids = 1.0
	if how == "slides":
		shows_below(true)
	Arena.rid(throat)
	if not mine and is_instance_valid(level) and arena.level == level and not arena.over and me.position.y < level.position.y:
		spat(place_to_land() if how == "swallowed" else from, "")
