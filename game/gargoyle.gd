extends "res://game/enemy.gd"
# The gargoyle: a statue on top of a wall. While the player looks at the gargoyle, the gargoyle is only stone. When the player looks away the gargoyle changes pose or moves to a
# wall nearer to the player, and the player hears the gargoyle grind. Then the eyes flare, the gargoyle opens both wings, and the gargoyle dives (stoop).
# The stone skin (crust) takes everything first, and light shines out of the cracks. Once the stone bursts off (shed) the gargoyle is raw flesh:
# faster, and the gargoyle can be shot to pieces like any other zombie. If the player dodges the dive, the floor breaks a good part of the stone for the player.
# After a dive the gargoyle fights on foot for a while, as enemy.gd does the fighting, and flies back up to a wall.

const WAKES := 0.95 # seconds between the eyes flaring and the dive, so the player can see and hear the dive coming
const BEHIND := 0.35 # and this much more when you aren't looking
const DIVES := 17.0 # m/s
const REACH := 1.35 # how close the gargoyle has to get
const HEARS := 15.0 # metres
const CRUST := 1.5 # the stone holds this many times the gargoyle's own health
const HARDEST := 4.5 # and the stone hardly gets any harder after floor 15, or no gun could crack the stone on floor 100 (the user found such a gargoyle)
const SHOULDER := 90 # what a gargoyle's shoulder takes, times toughness, before the arm breaks off, still stone (graft.gd)
const EMBER := Color("ff5a1a")
const STONE := Color("84867f")

const MOODS := ["perch", "wake", "dive", "stuck", "ground", "fly"]

static var ledges := {} # where the gargoyle can sit, for one floor
static var ledges_of := []

var mood := "fly" # perch, wake, dive, stuck, ground
var crust := 0
var cracked := {} # which shoulder: how much the shoulder has taken
var crust_full := 0
var since := 0.0 # the gargoyle has been in this mood
var takes := 1.0 # how long that lasts
var from_at := Vector3.ZERO
var to_at := Vector3.ZERO
var way := Vector3.DOWN
var unwatched := 0.0 # seconds since the player last looked at the gargoyle
var watched := false
var patience := 0.0 # seconds the gargoyle has been sitting there
var moves_in := 0.5
var provoked := false
var posture := randi() % 3
var stay := 5.0 # seconds left on foot
var grounded := false # for good
var wings: Array[Array] = [] # left and right: [joint, inner half, second joint, outer half]
var seams: Array[MeshInstance3D] = [] # cracks, more and more cracks as the stone breaks
var beat := 0.0
var watchers := {} # who else looks at the gargoyle, if several play
var seen := false # by the player, when a friend's machine moves the gargoyle

func _ready() -> void:
	size = 1.25
	super()
	rising = 0
	position.y = ground
	stiff = false
	broken = false
	jerky = false
	lame = -1
	carry = 3
	hunch = 0.45
	tilt = randf_range(-0.2, 0.2)
	crust_full = int(KINDS.gargoyle.health * CRUST * minf(toughness(arena.wave), HARDEST)) # flesh dies of what the flesh loses, but stone has only this number
	crust = crust_full
	dress()
	usual_eyes()
	var perch := pick_perch()
	if perch == Vector3.INF:
		be("ground")
		return
	position = perch + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 26 + Vector3.UP * 6
	fly_to(perch)

func be(now: String) -> void:
	if now == "dive":
		arena.sounds.passing("plummet", self, chest())
	mood = now
	since = 0
	set_hull()
	collision_mask = Arena.SOLID | Arena.FENCE if now in ["ground", "stuck"] else 0

func set_hull() -> void:
	if crawling:
		super()
		return
	var low := mood != "ground"
	hull.rotation.x = 0
	hull.shape.radius = 0.45 if not low else 0.5 * size
	hull.shape.height = (1.8 if not low else 1.4) * size
	hull.position.y = hull.shape.height / 2

func _physics_process(delta: float) -> void:
	since += delta
	if (parts or toppling > 0) and mood not in ["ground", "stuck"]: # taken off the wall: from now on the floor holds the gargoyle
		body.rotation.x = 0
		be("ground")
	if health <= 0 or parts or frozen > 0 or pinned > 0 or getting_up > 0 or dying > 0 or toppling > 0 or rising > 0 or mood == "ground":
		if frozen > 0 and mood in ["fly", "dive"]: # ice doesn't fly
			collision_mask = Arena.WORLD
			velocity = Vector3(0, velocity.y - 18 * delta, 0)
			var falling := velocity.y
			move_and_slide()
			if is_on_floor() and falling < -5:
				hurt(1)
				return
		super(delta)
		if is_queued_for_deletion() or health <= 0:
			return
		if parts:
			mood = "ground"
			stay = randf_range(3.5, 5)
		elif mood == "ground" and getting_up <= 0 and frozen <= 0 and pinned <= 0 and toppling <= 0:
			on_foot(delta)
		flutter(delta)
		return
	slow -= delta
	flinch = move_toward(flinch, 0, 0.07)
	jolt = jolt.lerp(Vector3.ZERO, 0.08)
	match mood:
		"perch": sit(delta)
		"wake": stir()
		"dive": stoop(delta)
		"fly": glide(delta)
		"stuck": recover(delta)
	flutter(delta)

func shows() -> Array:
	return [MOODS.find(mood) | posture << 3, clampi(roundi(takes * 50), 1, 255)]

func show_as(a: int, b: int, delta: float) -> void:
	var now: String = MOODS[(a & 7) % MOODS.size()]
	posture = (a >> 3) % 3
	takes = maxf(b / 50.0, 0.1)
	if now != mood:
		be(now)
		if now == "wake":
			glare(Color("ff2a08"), 1.7)
		else:
			usual_eyes()
		if now == "stuck":
			thud()
	since += delta
	to_at = position
	look_at_statue()
	watched = seen
	flutter(delta)

# While a player looks at the gargoyle, the gargoyle may not move, whichever player the gargoyle is after. So all machines have to know.
func look_at_statue() -> void:
	if Engine.get_process_frames() % 4:
		return
	var now := mood == "perch" and is_watched()
	if now != seen:
		seen = now
		arena.coop.net.tell("watch", [tag, seen])

func holds_still(a: int) -> bool:
	return seen and mood == "perch" and MOODS[(a & 7) % MOODS.size()] == "perch"

func calm() -> bool:
	return mood in ["perch", "ground"] and super()

func taken_over() -> void:
	seen = false
	watchers.clear()
	if disturbed():
		return
	match mood:
		"wake": be("perch")
		"stuck": be("ground")
		"ground": be("ground")
		"dive", "fly":
			body.rotation.x = 0
			var perch := pick_perch()
			fly_to(perch if perch != Vector3.INF else open_floor())

# --- On the wall ---

func chest() -> Vector3:
	return position + Vector3.UP * 0.95 * size

func is_watched() -> bool:
	var eye: Camera3D = arena.player.camera
	return eye.is_position_in_frustum(chest()) and eye.global_position.distance_to(chest()) < 45 and arena.ray(eye.global_position, chest(), Arena.WORLD).is_empty()

func can_dive(from := position) -> bool:
	return arena.ray(from + Vector3.UP * size, arena.player.position + Vector3.UP * 1.2, Arena.WORLD).is_empty() \
		and (not arena.rig or arena.ways.gets_through(from + Vector3.UP * size, arena.player.position + Vector3.UP * 1.2, 0.5, Arena.GRATE | Arena.RAILS))

# Whether the gargoyle gets there in the air, as glide() goes, with no walkway in between.
func can_fly(to: Vector3) -> bool:
	if not arena.rig:
		return true
	for k in 6:
		if not arena.ways.gets_through(on_the_way(position, to, k / 6.0) + Vector3.UP * 1.1, on_the_way(position, to, (k + 1) / 6.0) + Vector3.UP * 1.1, 0.5, Arena.GRATE | Arena.RAILS):
			return false
	return true

static func on_the_way(from: Vector3, to: Vector3, u: float) -> Vector3:
	return from.lerp(to, u) + Vector3.UP * sin(u * PI) * minf(from.distance_to(to) * 0.22, 3)

func sit(delta: float) -> void:
	velocity = Vector3.ZERO
	if arena.map.get(arena.cell_of(position)) != "#": # the wall fell
		wake()
		return
	watched = is_watched() or not watchers.is_empty()
	unwatched = 0.0 if watched else unwatched + delta
	if since < 0.5: # still settling
		crouch(0.3)
		return
	patience += delta
	if arena.over or watched and not provoked and patience < 9 and arena.player.position.distance_to(position) > 6.5:
		return
	var dist := Vector2(arena.player.position.x - position.x, arena.player.position.z - position.z).length()
	var clear := can_dive()
	var reaches := HEARS + maxf(patience - 2, 0) * 2 # further and further, or the gargoyle would sit there for good when no wall is near the player
	if clear and patience > 1.2 and dist < reaches and (provoked or dist < 5.5 or unwatched > 1.8 or patience > 9):
		wake()
		return
	moves_in -= delta
	if watched or unwatched < 0.4 or moves_in > 0:
		return
	moves_in = randf_range(1.0, 1.9)
	if not clear or dist > HEARS - 1 or dist < 3.5 or randf() < 0.35:
		var perch := pick_perch()
		if perch != Vector3.INF and perch.distance_to(position) > 1.5:
			fly_to(perch)
			takes = minf(takes, 0.8) # you aren't looking
			return
		if not clear and patience > 7: # nowhere to get at the player from, so the gargoyle comes down
			come_down()
			return
	posture = (posture + 1 + randi() % 2) % 3
	turn_to_you(1.0)
	crouch(1.0)
	arena.play("scrape", chest(), randf_range(0.86, 1.11))
	grit(6)

func turn_to_you(much: float) -> void:
	var to: Vector3 = arena.player.position - position
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), much)

# Three ways to sit there, all three with the face to the player.
func crouch(fast: float) -> void:
	var to: Vector3 = arena.player.camera.global_position - chest()
	var down := clampf(atan2(-to.y, Vector2(to.x, to.z).length()), -0.3, 1.1)
	var pelvis: Node3D = pieces[HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(0, [0.42, 0.4, 0.5][posture], 0.06), fast)
	var bent: float = [-0.55, -0.95, -0.35][posture]
	turn(HIPS, bent, 0, 0, fast)
	turn(0, [-0.35, -0.3, -0.1][posture] + jolt.x, [0.0, 0.25, -0.2][posture], 0, fast)
	turn(1, -bent + [0.3, 0.25, 0.1][posture] - down, [0.0, -0.3, 0.25][posture], [0.0, 0.35, -0.25][posture], fast)
	for k in 2:
		var side := k * 2 - 1.0
		turn(2 + k * 2, 1.75 - bent, 0, side * 0.42, fast)
		turn(7 + k * 2, -2.25, 0, 0, fast)
		if posture == 2 and k == look % 2: # an arm reaches for you
			turn(3 + k * 2, 1.75 - bent - down * 0.6, 0, side * 0.15, fast)
			turn(8 + k * 2, 0.25, 0, 0, fast)
		else: # the other hand, or both, on the edge
			reach(3 + k * 2, Vector3(side * 0.2, 0.04, -0.42), Vector3(side, 0, 0.6), fast)

func wake() -> void:
	be("wake")
	takes = WAKES + (0.0 if is_watched() else BEHIND)
	provoked = false
	glare(Color("ff2a08"), 1.7)
	arena.play("awaken", chest(), WAKES / takes)
	grit(24)

# The gargoyle rises, and the wings come open. Stone breaks where the body bends.
func stir() -> void:
	var t := since / takes
	turn_to_you(0.12)
	var pelvis: Node3D = pieces[HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(0, lerpf(0.45, 0.66, smoothstep(0, 0.7, t)), 0), 0.2)
	var shiver := sin(since * 55) * 0.03
	turn(HIPS, lerpf(-0.5, -0.15, t), 0, shiver, 0.2)
	turn(0, 0.25 * t + shiver, 0, shiver, 0.2)
	turn(1, 0.35 * t, shiver * 2, 0, 0.2)
	for k in 2:
		var side := k * 2 - 1.0
		turn(2 + k * 2, lerpf(1.7, 0.6, t), 0, side * 0.35, 0.2)
		turn(7 + k * 2, lerpf(-2.0, -0.8, t), 0, 0, 0.2)
		turn(3 + k * 2, 0.5 + 1.1 * t, 0, side * (0.4 + 0.9 * t), 0.2)
		turn(8 + k * 2, 0.9, 0, 0, 0.2)
	if randf() < 0.5:
		grit(2)
	if since < takes:
		return
	var me = arena.player
	if arena.over or not can_dive():
		be("perch")
		patience = 5
		return
	to_at = me.position + (me.velocity * Vector3(1, 0, 1) * 0.25).limit_length(1.6)
	way = (to_at + Vector3.UP * 0.1 - position).normalized()
	from_at = position
	be("dive")

# --- In the air ---

# Straight at the player, claws first. The gargoyle can only follow the player at the start.
func stoop(delta: float) -> void:
	var me = arena.player
	var to: Vector3 = me.position + Vector3.UP * 0.1 - position
	if since < 0.3:
		way = way.slerp(to.normalized(), 1 - exp(-2.2 * delta))
	var fast := minf(5 + since * 55, DIVES * (1.0 if crust > 0 else 1.15)) * (0.6 if slow > 0 else 1.0)
	velocity = way * fast
	position += velocity * delta
	rotation.y = atan2(-way.x, -way.z)
	body.rotation.x = lerpf(body.rotation.x, clampf(asin(way.y) - 0.5, -1.5, 0), 0.3)
	turn(HIPS, 0, 0, 0, 0.3)
	turn(0, -0.1, 0, 0, 0.3)
	turn(1, 0.95, 0, 0, 0.3)
	for k in 2:
		var side := k * 2 - 1.0
		turn(3 + k * 2, 2.5, 0, side * 0.35, 0.3)
		turn(8 + k * 2, 0.35, 0, 0, 0.3)
		turn(2 + k * 2, -0.3, 0, side * 0.2, 0.3)
		turn(7 + k * 2, -0.9, 0, 0, 0.3)
	if to.length() < REACH and me.dodged > me.DODGE.safe and not arena.over and me.safe <= 0:
		me.hurt(int(damage * 1.8 * strength()), position)
		me.velocity += Vector3(way.x, 0, way.z).normalized() * 7
		me.neck.speed += Vector3(randf_range(1.5, 3), randf_range(-2, 2), randf_range(-3, 3))
		arena.play("stone_hit", position)
		land(false)
	elif arena.is_roof(position) and position.y <= ground + 0.05 or arena.ray(chest(), chest() + way * 0.9, Arena.SOLID):
		land(true)
	elif since > 1.5: # past the edge
		body.rotation.x = 0
		var perch := pick_perch()
		fly_to(perch if perch != Vector3.INF else open_floor())

# missed: the gargoyle hits the floor with all the weight instead of the player.
func land(missed: bool) -> void:
	if not arena.is_roof(position): # the gargoyle hit a wall from outside
		position = position - way * 1.5
	if arena.rig: # on whichever storey that is
		var under: Dictionary = arena.ray(chest(), chest() + Vector3.DOWN * 9, Arena.SOLID)
		position.y = under.position.y if missed and under else maxf(under.position.y if under else ground, position.y)
	else:
		position.y = maxf(ground, position.y if not missed else ground)
	body.rotation.x = 0
	velocity = Vector3.ZERO
	be("stuck")
	takes = 1.3 if missed else 0.55
	thud()
	if missed and crust > 0:
		chip(crust_full * 2 / 5)

func thud() -> void:
	arena.play("stonefall", position)
	arena.player.rattle(clampf(1.5 - position.distance_to(arena.player.position) / 12, 0, 1.2))
	for i in 9: # a ring of dust
		var dust = arena.burst(position + Vector3.UP * 0.15, Color("5a5249").darkened(randf() * 0.4), 12, 0.22)
		dust.life = 0.8
		dust.direction = Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 9) + Vector3.UP * 0.25
		dust.spread = 14
		dust.slowest = 4
		dust.fastest = 13
		dust.damping = 26
		dust.gravity = 0.5
		dust.smallest = 0.3
		dust.shrinks = true
	for i in 6:
		arena.splat(position + random_direction() * Vector3(0.4, 0, 0.4), Vector3.UP, randf_range(1.2, 2.6), Color("0b0a09"), 0.04) # cracks

# Down on one knee and one fist, until the gargoyle has recovered.
func recover(delta: float) -> void:
	velocity = Vector3(0, velocity.y - 18 * delta, 0)
	move_and_slide()
	var up := smoothstep(0.55, 1, since / takes)
	var pelvis: Node3D = pieces[HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(0, lerpf(0.36, 0.66, up), 0), 0.35)
	turn(HIPS, lerpf(-0.8, -0.2, up), 0.2, 0, 0.35)
	turn(0, lerpf(-0.5, -0.1, up) + jolt.x, sin(since * 20) * 0.05, 0, 0.35)
	turn(1, lerpf(-0.1, 0.4, up), sin(since * 9) * 0.35 * (1 - up), 0, 0.3)
	reach(3, Vector3(-0.35, 0.04, -0.5), Vector3(-1, 0.4, 0.5), 0.4)
	turn(5, 0.3, 0, 1.0, 0.3)
	turn(10, 0.8, 0, 0, 0.3)
	turn(2, 2.0, 0, -0.3, 0.35)
	turn(7, -1.7, 0, 0, 0.35)
	turn(4, 0.6, 0, 0.3, 0.35)
	turn(9, -1.9, 0, 0, 0.35)
	if since >= takes:
		attack = 0.35
		stay = randf_range(4, 6.5) if crust > 0 else randf_range(2.5, 4)
		usual_eyes()
		be("ground")

func fly_to(at: Vector3) -> void:
	from_at = position
	to_at = at
	velocity = Vector3.ZERO
	takes = clampf(position.distance_to(at) / 11, 0.5, 2.8)
	strike = 9.0
	be("fly")
	arena.play("stone_wing", chest())

func glide(delta: float) -> void:
	var u := smoothstep(0, 1, minf(since / takes, 1))
	var next := on_the_way(from_at, to_at, u)
	var going := next - position
	velocity = going / delta
	position = next
	if since > takes * 0.75:
		turn_to_you(0.2)
	elif Vector2(going.x, going.z).length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-going.x, -going.z), 0.2)
	body.rotation.x = lerpf(body.rotation.x, -0.55 * sin(u * PI), 0.2)
	var pelvis: Node3D = pieces[HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(0, 0.69 + sin(beat) * -0.06, 0), 0.3)
	turn(HIPS, 0, 0, 0, 0.2)
	turn(0, -0.2, 0, 0, 0.2)
	turn(1, 0.5, 0, 0, 0.2)
	for k in 2:
		var side := k * 2 - 1.0
		turn(3 + k * 2, 0.5, 0, side * 0.5, 0.2)
		turn(8 + k * 2, 1.0, 0, 0, 0.2)
		turn(2 + k * 2, 0.5 + 0.6 * float(since > takes * 0.7), 0, side * 0.2, 0.2)
		turn(7 + k * 2, -1.0, 0, 0, 0.2)
	if since < takes:
		return
	body.rotation.x = 0
	velocity = Vector3.ZERO
	arena.play("perch", position)
	grit(14)
	patience = 0
	moves_in = 0.8
	if to_at.y < ground + 1:
		stay = 9
		be("ground")
	else:
		be("perch")

# Next to the player, if the gargoyle can't get at the player from any wall.
func come_down() -> void:
	var at: Vector3 = arena.player.position + (position - arena.player.position).normalized() * Vector3(5, 0, 5)
	var hit: Dictionary = arena.ray(Vector3(at.x, ground + 3.5, at.z), Vector3(at.x, ground - 0.5, at.z), Arena.SOLID)
	fly_to(hit.position if hit and hit.position.y < ground + 0.3 and can_fly(hit.position) else open_floor())
	to_at.y = ground

# When there's no wall for the gargoyle: a grave, or as near to the player as the gargoyle gets without going through a walkway.
func open_floor() -> Vector3:
	var best := Vector3.INF
	var here: Vector2i = arena.cell_of(position)
	for x in range(-5, 6) if arena.rig else []:
		for y in range(-5, 6):
			var p: Vector3 = arena.cell_center(here.x + x, here.y + y) + Vector3.UP * ground
			if arena.map.get(here + Vector2i(x, y), " ") == "." and not arena.rig.covers(p) and (best == Vector3.INF or p.distance_to(arena.player.position) < best.distance_to(arena.player.position)) and can_fly(p):
				best = p
	return best if best != Vector3.INF else arena.ways.pick_grave()

# --- On foot ---

func on_foot(delta: float) -> void:
	stay -= delta
	if stay > 0 or grounded or crawling or wings.is_empty() or arena.over or not is_on_floor() or strike < wind_up + STRIKE or is_lost(2) or is_lost(4):
		return
	var perch := pick_perch()
	if perch == Vector3.INF:
		stay = 4
		return
	grit(20)
	patience = 0
	fly_to(perch)

# The top edges of the walls around you: near, with you in sight, where you aren't looking and nobody sits yet.
func pick_perch() -> Vector3:
	var here := [arena.tower_seed, arena.wave]
	if ledges_of != here:
		ledges_of = here
		ledges = {}
		var top: float = arena.floor_y(maxi(arena.wave, 1)) + Arena.WALL_H
		for cell: Vector2i in arena.map:
			if arena.map[cell] != "#":
				continue
			for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if arena.map.get(cell + d, " ") not in "#c ":
					var at: Vector3 = arena.cell_center(cell.x, cell.y) + Vector3(d.x, 0, d.y) * 0.55
					ledges[Vector3(at.x, top, at.z)] = true
	var me = arena.player
	var others := get_tree().get_nodes_in_group("enemies").filter(func(e: Node) -> bool: return e != self and e.kind == kind).map(func(e: Node) -> Vector3: return e.to_at)
	var found := []
	for at: Vector3 in ledges:
		var far := Vector2(at.x - me.position.x, at.z - me.position.z).length()
		if far < 4 or far > 26 or arena.map.get(arena.cell_of(at)) != "#" or others.any(func(o: Vector3) -> bool: return o.distance_to(at) < 2.5):
			continue
		var seen: bool = me.camera.is_position_in_frustum(at + Vector3.UP)
		found.append([absf(far - 8.5) + (5.0 if seen else 0.0) + randf() * 4, at])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if arena.rig and mood != "fly":
		found = found.slice(0, 20).filter(func(one: Array) -> bool: return can_fly(one[1]))
	for one: Array in found.slice(0, 14):
		if can_dive(one[1]):
			return one[1]
	return found[0][1] if found else Vector3.INF

# --- Stone ---

func usual_eyes() -> void:
	if frenzy > 0:
		super()
	else:
		glare(EMBER if crust > 0 else Color("ff2a08"), 1.0 if crust > 0 else 1.4)

func hurt(amount: int, head := false) -> void:
	if crust <= 0 or frozen > 0 or health <= 0:
		super(amount, head)
		return
	provoked = true
	chip(amount)

# Light shines out of the cracks, more and more.
func chip(amount: int) -> void:
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("chip", [tag, amount])
	crust -= amount
	flinch = 0.5
	jolt = (jolt + Vector3(0.08, randf_range(-0.12, 0.12), 0)).limit_length(0.4)
	arena.play("chip", position, randf_range(0.87, 1.11))
	arena.only_here(grit.bind(10))
	var show := ceili((1 - float(maxi(crust, 0)) / crust_full) * seams.size())
	for i in seams.size():
		if i < show and not seams[i].visible:
			seams[i].show()
			arena.play("fissure", position)
	if crust <= 0:
		arena.only_here(shed)

# All the stone bursts off at once.
func shed() -> void:
	if crust > 0 and arena.coop and not arena.quiet:
		arena.coop.net.tell("chip", [tag, crust])
	crust = 0
	provoked = true
	speed *= 1.35
	for s in seams:
		s.hide()
	for i in pieces.size():
		var piece := pieces[i]
		if piece.has("gone"):
			continue
		var fresh: Dictionary = Bodies.model("gargoyle_raw", look, ["chest", "head", "thigh0", "arm0", "thigh1", "arm1", "hips", "shin0", "hand0", "shin1", "hand1"][i])
		piece.paint = fresh.paint
		if piece.has("what"):
			piece.what[0] = "gargoyle_raw"
		piece.mesh.mesh = fresh.mesh
		var at: Vector3 = piece.mesh.global_position
		var chips = arena.burst(at, STONE.darkened(randf() * 0.4), 14, 0.11)
		chips.slowest = 2
		chips.fastest = 8
		chips.life = 1.1
		if i % 2 == 0: # slabs that stay on the floor
			var slab := Arena.mesh_box([Vector3(0.24, 0.16, 0.07), Vector3(0.15, 0.22, 0.08), Vector3(0.19, 0.19, 0.06)][i / 2 % 3], Arena.matte(STONE.darkened(0.15)))
			add_child(slab)
			slab.global_position = at
			arena.toss(slab, random_direction() * 3 + Vector3.UP * 3, "spall")
			slab.queue_free()
	for wing in wings:
		for k: int in [1, 3]:
			wing[k].mesh = shape_of(wing_half(k, wing[4], true))
	for prop: Array in [["horns", 1], ["tail", HIPS]]:
		if not pieces[prop[1]].has("gone") and pieces[prop[1]].mesh.has_node(prop[0]):
			pieces[prop[1]].mesh.get_node(prop[0]).mesh = shape_of(trim(prop[0], true))
	arena.play("shed", position)
	arena.play("raw", chest())
	arena.spray(chest(), Vector3.UP, 1.5)
	usual_eyes()
	if mood == "perch": # the gargoyle doesn't stay up there now
		patience = 9

# What a model looks like, without keeping the model.
static func shape_of(m: MeshInstance3D) -> Mesh:
	var mesh := m.mesh
	m.free()
	return mesh

func grit(many: int) -> void:
	var dust = arena.burst(chest() + random_direction() * 0.4, STONE.darkened(randf() * 0.5), many, 0.055)
	dust.shine = 0
	dust.slowest = 0.4
	dust.fastest = 2.5
	dust.life = 0.9

func wound(i: int, at: Vector3, power: int) -> void:
	if crust <= 0:
		super(i, at, power)
		return
	var chips = arena.burst(pieces[i].mesh.global_transform * at, STONE, 9, 0.06)
	chips.shine = 0
	chips.direction = -away()
	chips.spread = 50
	chips.fastest = 6
	if i in [3, 5] and at.y > 0 and health > 0: # stone, but the stone isn't thick up there
		cracked[i] = cracked.get(i, 0) + power
		if cracked[i] > SHOULDER * minf(toughness(arena.wave), HARDEST) and not pieces[i].has("gone"):
			arena.play("stone_socket", chest())
			arena.burst(pieces[i].mesh.global_position, Color("ffd890"), 24)
			sever(i, away() * 2.5 + Vector3.UP * 2)
			lose(i)

# A blade doesn't go through stone, but the blade takes a good piece out of the stone.
func gash(plane: Plane, dir: Vector3) -> void:
	if crust <= 0:
		super(plane, dir)
		return
	arena.burst(chest(), Color("ffd890"), 30)
	chip(crust_full / 5)

func blasted(at: Vector3, amount: int) -> void:
	if crust > 0:
		hurt(amount * 3 / 2) # nothing cracks stone better
		return
	super(at, amount)

func stagger(dir: Vector3, power: float) -> void:
	if crust > 0 or mood != "ground":
		jolt = (jolt + Vector3(0.15, randf_range(-0.2, 0.2), 0)).limit_length(0.5)
		return
	super(dir, power)

func launch(dir: Vector3, power: float) -> void:
	if crust <= 0 or power >= 20: # stone is heavy
		super(dir, power)

func nail(dir: Vector3, fuse: float, power: int) -> void:
	if crust <= 0 and mood == "ground":
		super(dir, fuse, power)
	elif fuse:
		create_tween().tween_callback(func() -> void: arena.blast(chest(), fuse, power)).set_delay(1.0)

func smash(hurts: int) -> void:
	if crust > 0:
		arena.only_here(shed)
	super(hurts)

func swept(dir: Vector3) -> void:
	if crust > 0 and health > 0:
		arena.only_here(shed)
	super(dir)

func clings_on(amount: int, chance := CLING, waist := false, dir := Vector3.ZERO) -> bool:
	return crust <= 0 and mood == "ground" and super(amount, chance, waist, dir)

func lingers() -> bool:
	return mood == "ground" and super()

func limp(joined := true) -> void:
	super(joined)
	body.transform = Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)

func die() -> void:
	if wings and crust <= 0 and position.y > ground - 2: # a pair that the player can put on (wings.gd)
		arena.Player.Wings.lies(arena, Transform3D(pieces[0].mesh.global_basis, pieces[0].mesh.global_position + Vector3.UP * 0.3), velocity * 0.4 + Vector3.UP * 2.5, tag)
		for wing in wings:
			wing[0].queue_free()
		wings.clear()
	for wing in wings: # of stone: the wings come off and tumble down
		for k: int in [1, 3]:
			arena.toss(wing[k], velocity * 0.4 + random_direction() * 3 + Vector3.UP * 2.5, "spall")
		wing[0].queue_free()
	wings.clear()
	super()

func rise_again() -> void:
	super()
	grounded = true
	mood = "ground"

# --- What the gargoyle looks like ---

# Folded behind the gargoyle, open, or beating.
func flutter(delta: float) -> void:
	if wings.is_empty() or mood == "perch" and watched and since > 0.5:
		return
	beat += delta * (10.0 if mood == "fly" else 5.0)
	var fold := 0.8
	var up := 0.0
	var quick := 0.15
	match mood:
		"perch":
			fold = [1.0, 0.45, 0.8][posture]
			quick = 1.0 if since > 0.5 else 0.2
		"wake":
			fold = 1 - smoothstep(0, 0.9, since / takes)
			up = 0.35 * (1 - fold) + sin(since * 50) * 0.03
		"dive":
			fold = 0.3
			up = 0.45
			quick = 0.3
		"fly":
			fold = 0.12 + 0.12 * maxf(sin(beat + 0.6), 0)
			up = sin(beat) * 0.75
			quick = 0.5
		"stuck":
			fold = lerpf(0.15, 0.7, smoothstep(0.5, 1, since / takes))
			up = -0.35
		"ground":
			fold = 0.62 + sin(beat * 0.4) * 0.06 if strike > wind_up + STRIKE else 0.25
			up = 0.15
	for wing in wings:
		var side: float = wing[4]
		wing[0].quaternion = wing[0].quaternion.slerp(Quaternion.from_euler(Vector3(0.1, -side * (0.35 + 0.95 * fold), side * (0.25 + up + 0.45 * fold))), quick)
		wing[2].quaternion = wing[2].quaternion.slerp(Quaternion.from_euler(Vector3(0, -side * 0.3 * fold, side * (up * 0.6 - 0.15 - 2.2 * fold))), quick)

func dress() -> void:
	var back: Node3D = pieces[0].mesh
	for side: float in [-1.0, 1.0]:
		var root := Node3D.new()
		root.position = Vector3(side * 0.16, 0.16, 0.24)
		var inner := wing_half(1, side, false)
		var elbow := Node3D.new()
		elbow.position = Vector3(side * 0.82, 0, 0)
		var outer := wing_half(3, side, false)
		root.add_child(inner)
		root.add_child(elbow)
		elbow.add_child(outer)
		back.add_child(root)
		wings.append([root, inner, elbow, outer, side])
	for prop: Array in [["horns", 1], ["tail", HIPS]]:
		var m := trim(prop[0], false)
		m.name = prop[0]
		pieces[prop[1]].mesh.add_child(m)
	var lit := Arena.glow(EMBER, 2.2)
	for s: Array in [[0, [Vector3(0.3, 0.025, 0.02), Vector3(0.08, 0.06, -0.24), 0.7], [Vector3(0.22, 0.025, 0.02), Vector3(-0.08, -0.05, -0.24), -0.5]], [1, [Vector3(0.2, 0.022, 0.02), Vector3(0.05, 0.12, -0.235), 1.1]],
			[0, [Vector3(0.36, 0.03, 0.02), Vector3(-0.12, 0.1, -0.24), -0.9], [Vector3(0.24, 0.03, 0.02), Vector3(0.16, -0.12, -0.24), 0.3], [Vector3(0.3, 0.03, 0.02), Vector3(0.05, 0.02, 0.24), 0.9]],
			[3, [Vector3(0.02, 0.22, 0.02), Vector3(-0.115, 0, 0.02), 0.4]], [5, [Vector3(0.02, 0.22, 0.02), Vector3(0.115, 0, 0.02), -0.4]],
			[0, [Vector3(0.42, 0.035, 0.02), Vector3(0.0, -0.02, -0.245), 0.15], [Vector3(0.3, 0.035, 0.02), Vector3(0.2, 0.14, -0.245), -0.8]]]:
		var boxes := []
		for b: Array in s.slice(1):
			boxes.append([lit, b[0], b[1], Vector3(0, 0, b[2])])
		var seam := Bodies.prop("seam%d" % seams.size(), boxes)
		seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seam.hide()
		pieces[s[0]].mesh.add_child(seam)
		seams.append(seam)

# half: 1 from the shoulder to the elbow, 3 from there to the tip. A bone along the top, and skin that hangs in tatters.
static func wing_half(half: int, side: float, raw: bool) -> MeshInstance3D:
	var bone := "6f716b" if not raw else "7c2a22"
	var hide: Array = ["7a7c75", "666861"] if not raw else ["4c1418", "621c1c"]
	var long := 0.82 if half == 1 else 1.0
	var boxes := [[bone, Vector3(long + 0.05, 0.095, 0.1), Vector3(side * long / 2, 0, 0)]]
	var many := 7 if half == 1 else 8
	for i in many:
		var u := (i + 0.5) / many
		var deep := lerpf(0.5, 1.02, u) if half == 1 else lerpf(1.0, 0.16, pow(u, 1.3))
		deep += 0.09 * (i % 2) - 0.05 * float(i % 3 == 1)
		boxes.append([hide[i % 2], Vector3(long / many + 0.004, deep, 0.035), Vector3(side * long * u, -deep / 2, 0.01 * (i % 2))])
	if half == 3:
		boxes.append([bone, Vector3(0.07, 0.24, 0.07), Vector3(0, 0.12, -0.02), Vector3(0.3, 0, 0)]) # a claw at the elbow
		boxes.append([bone, Vector3(0.05, 0.62, 0.055), Vector3(side * 0.28, -0.3, 0.01), Vector3(0, 0, side * 0.35)])
	return Bodies.prop("wing%d%d%s" % [half, int(side), raw], boxes)

static func trim(what: String, raw: bool) -> MeshInstance3D:
	var dark := "5f615b" if not raw else "2c1412"
	var pale := "8b8d86" if not raw else "8a3228"
	var boxes := []
	if what == "horns":
		for side: float in [-1, 1]:
			boxes.append_array([[dark, Vector3(0.09, 0.13, 0.1), Vector3(side * 0.15, 0.22, 0.0), Vector3(0.3, 0, -side * 0.4)], [dark, Vector3(0.07, 0.14, 0.08), Vector3(side * 0.21, 0.32, 0.07), Vector3(0.7, 0, -side * 0.25)],
				[dark, Vector3(0.045, 0.12, 0.05), Vector3(side * 0.22, 0.39, 0.17), Vector3(1.2, 0, 0)], [pale, Vector3(0.05, 0.16, 0.12), Vector3(side * 0.24, 0.04, 0.05), Vector3(0.5, side * 0.5, 0)]])
		boxes.append([pale, Vector3(0.2, 0.09, 0.12), Vector3(0, 0.1, -0.24)]) # a heavy brow
		boxes.append([dark, Vector3(0.13, 0.08, 0.1), Vector3(0, -0.12, -0.27)])
	else:
		for i in 6:
			var u := i / 5.0
			boxes.append([pale if i % 2 else dark, Vector3.ONE * lerpf(0.15, 0.06, u) + Vector3(0, 0, 0.1), Vector3(sin(i * 0.9) * 0.1, -0.04 - sin(u * 2.4) * 0.22, 0.24 + i * 0.15)])
		boxes.append([dark, Vector3(0.2, 0.05, 0.16), Vector3(sin(4.5) * 0.1, -0.18, 1.12)])
	return Bodies.prop(what + str(raw), boxes)
