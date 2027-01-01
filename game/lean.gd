extends RefCounted
# The floor leans, and the floor never moves: everything outside of the floor turns, and which way is down. The city, the sky, the moon and
# the rain are painted through `outside` (city.gd), whatever physics moves falls along `down`, and people slide by the code in here.
# So walls, paths, aiming and where friends are stay exactly the same, and the whole lean is two numbers.
#   arena.lean.to(way, degrees)       lean that way: the floor goes there like a ship, slowly and heavily, past the angle and back
#   arena.lean.to(way, degrees, 60)   and at 60 the floor falls
#   arena.lean.kick(way, much)        something hits the floor
#   arena.lean.gone                   where the whole floor has been carried to
#   far, way, pull                    how far the floor leans, in degrees, which way is downhill, and how hard the slope pulls, in m/s²
# The crane leans the floor (crane.gd), and other scripts can too: a boss, or a tower that is coming down.
#
# The player keeps looking level with the floor, and only a little of the lean rolls the player's head, because the horizon does the rest and people get
# seasick. The view movement slider makes the horizon lean less. The slope stays just as steep.

const Arena := preload("res://game/arena.gd")
const Ragdoll := preload("res://game/ragdoll.gd")
const FALLS := 18.0 # how fast people do, in m/s² (player.gd)
# From how many degrees each kind of body starts to slide
const LOOSE := 3.5 # empty shells, heads, pipes; and blood runs
const BODIES := 7.0
const WALKERS := 9.0
const CRATES := 12.0
const CRAWLERS := 14.0
const RUNNERS := 17.0 # by then runners have all fours on the floor
const BRUTES := 22.0 # with both of the brute's fists in the floor
const PAWS := 7.5 # runners go down on all fours
const BOOTS := [9.0, 19.0] # yours slip, more and more
const SWAY := [1.4, 0.95] # how hard the floor is pulled to where the floor should be, and how much is lost on the way
const ROLL := 0.2 # share of the lean that rolls the player's head
const PEERS := 0.36 # and share of the lean that the player looks further down, while the player hangs there with the slope in front
const FAST := 11.0 # metres a second, and you slide no faster
const REACH := 1.0 # to something you can hold on to
const LEAVES := 15.0 # the player can walk off up to here. Any steeper and the player hangs there until the drop is over, or jumps
const HANGS := [13.0, 20.0] # holding on, the player's legs go out from under the player between the two angles
const CLINGS := 0.5 # of the zombies next to a post or a railing when a corner drops hold on to the post or railing
const HITS_YOU := 7 # health the player loses when a zombie comes down on the player
const CATCHES := 0.4 # of the zombies that slide past get hold of the player's leg,
const CLUTCHES := 2 # and that many in one drop, at most
const HAULS := 3.3 # how fast the zombies that held on come up to the player, hand over hand
const CLAWS := 0.4 # of the runners never let go of the floor, and come up the slope while all other zombies go down
const MOVES := ["left", "right", "forward", "back"]
const PULLS := 0.62 # seconds between the zombies' pulls at the player's boot. At the fifth pull the player's hand lets go
const RUNS := 12 # stains that run down the floor at once

const LOW := 0.24 # metres from the middle of the view: that far the player's fist keeps out of the way of what the player looks at
const SLIDES := 0.6 # and slides no further than that
var aside := Vector3.ZERO # how far the player's fist has slid from the handhold
var arena: Node3D
var tip := Vector3.ZERO # the way downhill, as long as the floor's lean in radians
var speed := Vector3.ZERO
var want := Vector3.ZERO
var stiff: float = SWAY[0]
var damp: float = SWAY[1]
var gone := Vector3.ZERO # how far the crane has carried the floor from where the floor belongs
var pivot := Vector3.ZERO # the point the floor turns about
var tip_was := Vector3.ZERO # a step ago, for the frames in between
var gone_was := Vector3.ZERO
var far := 0.0
var way := Vector3.ZERO
var pull := Vector3.ZERO
var down := Vector3.DOWN
var shows := 1.0 # share of the lean that the player sees. No lean at all from the grave
var laid := Transform3D() # what the city was told last
var turns := Transform3D() # how the city has moved in this step, as the player sees the city from the floor
var city_was := Transform3D()
var woken := Vector3.ZERO # how the floor leaned when all loose things were last shaken awake
var slick := 1.0 # how rough the floor is for what physics moves
var streams: Array[Dictionary] = [] # blood on the way down
# You
var grip: Variant = null # what your hand has hold of, or null
var hung := 0.0 # how far your legs have gone out from under you, 0-1
var slid := 0.0 # seconds you've been sliding
var skids := 0.0 # how fast
var lets := 0.0 # seconds until your hand may take hold again
var clutch: Node3D = null # who has you by the boot
var clutched := 0 # how many zombies did, since the floor last stood straight
var stale := {} # keys that were down already when the player took hold: a key doesn't count before the player has let go of the key
var last_grip: Node3D = null # the zombie on the player's boot is dead, and the zombie's hands don't know yet
var last_for := 0.0

func _init(from: Node3D) -> void:
	arena = from

# --- For the script that makes the floor lean ---

func to(which: Vector3, degrees: float, hard: float = SWAY[0], loss := -1.0) -> void:
	want = (which * Vector3(1, 0, 1)).normalized() * deg_to_rad(degrees)
	stiff = hard
	damp = loss if loss >= 0 else SWAY[1] * sqrt(hard / SWAY[0])

func kick(which: Vector3, much: float) -> void:
	speed += which * Vector3(1, 0, 1) * deg_to_rad(much)

# Level, where the floor belongs, at once.
func reset() -> void:
	tip = Vector3.ZERO
	speed = Vector3.ZERO
	want = Vector3.ZERO
	stiff = SWAY[0]
	damp = SWAY[1]
	gone = Vector3.ZERO
	pivot = arena.city.middle + arena.level.position
	tip_was = tip
	gone_was = gone
	city_was = Transform3D()
	turns = Transform3D()
	last_grip = null
	streams.clear()
	if grip != null:
		drop_hold()
	clutch = null
	work_out()
	pour()
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		let_be(e)

static func turned(by: Vector3) -> Basis:
	var angle := by.length()
	return Basis(by.cross(Vector3.UP) / angle, angle) if angle > 1e-5 else Basis.IDENTITY

func work_out() -> void:
	var angle := tip.length()
	far = rad_to_deg(angle)
	way = tip / angle if angle > 1e-5 else Vector3.ZERO
	pull = way * sin(angle) * FALLS
	down = Vector3.DOWN * cos(angle) + way * sin(angle)

# --- Every step ---

func is_level() -> bool:
	return tip == Vector3.ZERO and speed == Vector3.ZERO and want == Vector3.ZERO

func step(delta: float) -> void:
	tip_was = tip
	gone_was = gone
	turns = Transform3D()
	if is_level():
		return
	speed += ((want - tip) * stiff - speed * damp) * delta
	tip += speed * delta
	if want == Vector3.ZERO and tip.length() < 0.002 and speed.length() < 0.004:
		tip = Vector3.ZERO
		speed = Vector3.ZERO
	work_out()
	var b := turned(tip)
	var city := Transform3D(b, pivot - b * (pivot + gone))
	turns = city * city_was.affine_inverse()
	city_was = city
	pour()
	run_down(delta)
	straighten()

# Where a place on the player's floor is in the city, and the other way round, as the player sees the place.
func out_of(at: Vector3) -> Vector3:
	return laid.affine_inverse() * at

func seen(at: Vector3) -> Vector3:
	return laid * at

# For anything that flies: a flier stays where the flier is among the towers while the player's floor turns away below, and catches up alone.
func drift(at: Vector3) -> Vector3:
	return turns * at

# Everything physics moves goes the way the floor leans, on a floor that gets slippery. A body that lies still doesn't notice, so the body is woken now and then.
func pour() -> void:
	var space: RID = arena.get_world_3d().space
	PhysicsServer3D.area_set_param(space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, down)
	PhysicsServer3D.area_set_param(space, PhysicsServer3D.AREA_PARAM_GRAVITY, 9.8 * lerpf(1.0, 1.7, smoothstep(CRATES, CRATES * 2, far))) # when the floor drops, everything goes as fast as people do
	var rough := lerpf(1.0, 0.08, smoothstep(LOOSE, BODIES, far))
	if absf(rough - slick) > 0.03 or rough == 1.0 and slick != 1.0:
		slick = rough
		var ground: StaticBody3D = arena.level.get_node_or_null("solid%d" % Arena.WORLD) if is_instance_valid(arena.level) else null
		if ground:
			PhysicsServer3D.body_set_param(ground.get_rid(), PhysicsServer3D.BODY_PARAM_FRICTION, slick)
	if tip.distance_to(woken) > 0.035: # two degrees, or as much the other way
		woken = tip
		if far <= LOOSE:
			return
		for b: Node in arena.game.get_children():
			if b is RigidBody3D:
				b.sleeping = false
		if far > BODIES - 1.0:
			for e: Node3D in arena.get_tree().get_nodes_in_group("bodies"):
				for b: RigidBody3D in e.parts:
					b.sleeping = false

# --- What you see ---

# In every frame, also when the game stands still: from the player's grave the city stands as the city always has.
func show(delta: float) -> void:
	var mine: bool = arena.player.camera.current and not arena.over
	shows = move_toward(shows, float(mine), delta * 1.6) if arena.over else float(mine)
	var t := Engine.get_physics_interpolation_fraction()
	var leans := turned(tip_was.lerp(tip, t) * shows * arena.hud.movement.value)
	var off := gone_was.lerp(gone, t) * shows
	var now := Transform3D(leans, pivot - leans * (pivot + off))
	if now != laid:
		laid = now
		arena.city.tilt(now)

# --- Zombies that walk ---

# Zombies stand upright, whatever the floor does.
func straighten() -> void:
	var up := turned(tip)
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if e.parts or e.rising > 0 or e.boss or e.kind in ["crow", "leech", "floater", "gargoyle"] or not e.is_physics_processing() or e.clutch and arena.player.edge.how: # that one is on top of you, at the edge (tread.gd)
			continue
		e.body.basis = e.basis.inverse() * up * e.basis * Basis.from_scale(Vector3.ONE * e.size)

func let_be(e: Node3D) -> void:
	if e.slipping:
		e.slipping = {}
		e.collision_mask |= Arena.FENCE
	if e.body and not e.boss and e.kind not in ["crow", "leech", "floater", "gargoyle"]:
		e.body.basis = Basis.from_scale(Vector3.ONE * e.size)

# How far the floor may lean before this zombie can't stay put.
func holds(e: Node3D) -> float:
	if e.slams:
		return BRUTES
	if e.crawling:
		return CRAWLERS
	return RUNNERS if e.fours or e.kind in ["runner", "gargoyle"] else WALKERS + e.shift % 6 * 0.4

# A zombie that still walks is slower up the slope and faster down, and slower on hands and feet, except for kinds that do best on hands and feet.
func climbs(e: Node3D, go: Vector3) -> Vector3:
	if far < 1:
		return go
	if far < WALKERS * 0.6:
		e.fours = false
	return go * (0.75 if e.fours and e.kind != "runner" else 1.0) * (1 + clampf(go.normalized().dot(way) * far * 0.022, -0.3, 0.35))

# Whether the edge doesn't stop any zombie at the moment: only where the floor has really dropped, or the floor would be empty without the player's doing.
func pours_out() -> bool:
	return not arena.crane.falling.is_empty() and far > CRATES if arena.crane else far > BRUTES

# Whether the floor leans because a corner goes down, and not only because of the weight of the dead: that may last until the end of the fight, and a brute that holds on all the while never comes.
func drops() -> bool:
	return not arena.crane or not arena.crane.falling.is_empty() or arena.crane.is_groaning()

# In place of the zombie's own step: whether the zombie slides, or only holds on. Called for every zombie that isn't limp, dying or in a grave.
func carries(e: Node3D, delta: float) -> bool:
	if e.boss or e.rising > 0 or e.kind in ["crow", "leech", "floater"] or e.kind == "gargoyle" and e.mood != "ground":
		return false
	if arena.crane and e.collision_mask & Arena.FENCE and not pours_out():
		arena.crane.keeps_in(e)
	if e.frozen > 0:
		if far > BODIES: # like a curling stone
			e.slide(way)
		return e.sliding != Vector3.ZERO
	if not e.slipping:
		if far < holds(e):
			if e.slams and far > CRATES and drops() and e.is_on_floor() and e.position.distance_to(arena.player.position) > e.reach_out() + 0.4: # both fists in the floor, and the brute stays there. Not if the player is in reach
				dig_in(e, delta)
				return true
			return false
		start(e)
	slip(e, delta)
	return true

func start(e: Node3D) -> void:
	var flat: Vector3 = e.velocity * Vector3(1, 0, 1)
	e.slipping = {v = flat * 0.5, t = 0.0, hp = e.health, falls = randf() < 0.22 and not e.slams and pours_out(), spin = randf_range(-1.4, 1.4), beat = randf() * TAU}
	if arena.crane and (not arena.crane.falling.is_empty() or arena.crane.is_groaning()) and not e.slams and not e.armless(3) and randf() < CLINGS: # some get hold of something too
		var near: Variant = arena.crane.nearest_grip(e.position, REACH + 0.2)
		if near != null and (grip == null or grip.distance_to(near) > 0.6):
			e.slipping.hangs = near
			e.slipping.hp = e.health
	if is_dire() and arena.crane.falling and e.kind == "runner" and not e.crawling and grip != null and not e.slipping.has("hangs") and randf() < CLAWS:
		e.slipping.hauls = true
	if e.casting >= 0:
		e.stop_casting()
	if e.rouse:
		Ragdoll.end_rouse(e)
	e.getting_up = 0
	e.reeling = 0
	e.strike = 9.0
	e.attack = maxf(e.attack, 0.8)
	if e.position.distance_to(arena.player.position) < 16:
		arena.play("sliding_dead", e.position + Vector3.UP, e.throat)

# Standing, with the arms going round, or clawing at the floor on all fours. A zombie that goes over the edge goes limp there and no sooner,
# because thirty bodies in pieces that hang together are more than a frame has time for.
func slip(e: Node3D, delta: float) -> void:
	var s: Dictionary = e.slipping
	s.t += delta
	e.slow -= delta
	if clutch == e:
		hang_on(e, delta)
		return
	if s.has("hangs"):
		clings(e, delta)
		return
	if s.has("hauls"):
		hauls(e, delta)
		return
	e.collision_mask = e.collision_mask & ~Arena.FENCE if pours_out() else e.collision_mask | Arena.FENCE
	if hung > 0.6 and clutch == null and clutched < CLUTCHES and catches(e):
		has_your_leg(e)
		return
	var claws: bool = e.crawling or e.kind in ["runner", "gargoyle"]
	var rough := 0.26 if e.slams else 0.17 if claws else 0.05
	rough += (0.05 + e.shift % 7 * 0.035) * smoothstep(18, 30, far) # zombies claw at everything on the way, some zombies better than others, so the zombies don't all go at once
	s.v += pull * delta
	s.v = s.v.move_toward(Vector3.ZERO, rough * FALLS * delta)
	s.v = s.v.limit_length(15.0)
	var before: Vector3 = s.v
	e.velocity = Vector3(s.v.x, e.velocity.y - FALLS * delta, s.v.z)
	e.move_and_slide()
	e.flow = Vector3.ZERO
	bowl_over(e)
	var off: bool = not arena.is_roof(e.position)
	if e.is_on_wall() and not off:
		var out: Vector3 = e.get_wall_normal() * Vector3(1, 0, 1)
		var hard := -before.dot(out.normalized()) if out.length() > 0.3 else 0.0
		if hard > 0:
			s.v = s.v.slide(out.normalized())
			if arena.crane and pours_out(): # every zombie behind this zombie pushes too
				arena.crane.rammed(e.position, -out, 25.0)
			if hard > 2.5:
				arena.play("shoulder_post", e.position, 0.95 if hard > 5 else 1.11, clampf(hard - 6, -5, 4))
				if arena.crane:
					arena.crane.rammed(e.position, before, 80.0 if not e.slams else 300.0)
				if hard > 6.5 and not e.slams and not pours_out(): # the blow knocks the zombie down, and the zombie comes back up on hands and feet
					e.fours = true
					recover(e)
					return
		var went: Vector3 = e.get_real_velocity() * Vector3(1, 0, 1) # wedged between two walls the zombie only pushes, and has come as far down as the zombie goes
		s.v = s.v.limit_length(went.length() + 0.4)
	if off and e.position.y < e.ground - 0.15 or s.falls and s.t > 0.35 and s.v.length() > 3 and e.is_on_floor():
		if not e.has_meta("goes") and (off or limp_zombies() < 7):
			e.set_meta("goes", true)
			if off and arena.get_tree().get_node_count_in_group("playing_scream") < 2 and randf() < 0.5: # all the way down
				arena.sounds.passing("scream", e, e.position, e.throat * 0.9)
			arena.later.append([e.get_instance_id(), "goes_limp", []])
		s.falls = false
	if s.t > 0.8 and s.v.length() < 0.6 and not e.slams and not e.crawling and not e.fours: # as far down as the zombie goes
		s.brink = s.get("brink", 0.0) + delta
		if s.brink > 1.1 + e.shift % 6 * 0.35:
			if arena.crane and arena.crane.is_open(e.position) and randf() < 0.4:
				over_the_edge(e)
				return
			e.fours = true
			recover(e)
			return
	if far < holds(e) * 0.72 and s.v.length() < 1.0:
		recover(e)
		return
	if e.close or (Engine.get_physics_frames() + e.shift) % 2:
		pose_of(e, delta, claws)
	if s.v.length() > 1.5 and randf() < 0.12 and e.close:
		var grit = arena.burst(e.position + Vector3.UP * 0.04, Color("8a8072"), 3, 0.05)
		grit.direction = Vector3.UP * 0.7 - s.v.normalized()
		grit.fastest = 2.5
		grit.life = 0.4
	e.close = e.position.distance_to(arena.player.position) < e.CLOSE * 1.4

# --- A zombie on the player's leg ---

# While the player hangs there and zombies slide past, a zombie gets hold of the player's boot. Now the player holds both bodies with one hand. Shoot the zombie, or kick the zombie
# off (V), or the zombie pulls the player off the handhold.
func catches(e: Node3D) -> bool:
	var me: CharacterBody3D = arena.player
	if e.slams or e.crawling or e.kind in ["gargoyle"] or e.armless(3) or e.armless(5) or not arena.is_ours(e) or arena.coop and arena.coop.busy:
		return false
	var off: Vector3 = (e.position - me.position) * Vector3(1, 0, 1)
	if e.slipping.has("missed") or arena.crane and arena.crane.falling.get("t", 9.0) < 1.4 or off.length() > 1.5 or off.dot(way) < -0.5: # the player gets to see the corner drop first
		return false
	e.slipping.missed = true # each has one try
	return randf() < CATCHES

func has_your_leg(e: Node3D) -> void:
	clutched += 1
	clutch = e
	e.slipping = {v = Vector3.ZERO, t = 0.0, falls = false, spin = 0.0, beat = 0.0, hp = e.health, missed = true}
	arena.play("ankle_jolt", e.position, e.throat)
	arena.player.rattle(0.9)
	arena.player.body.speed += Vector3(0, -2.4, 0) + arena.player.basis.inverse() * way * 1.8

# Zombies that held on don't just hang there: the zombies come up the slope to the player, bellies down, in jerks. A zombie that is hit is gone.
func hauls(e: Node3D, delta: float) -> void:
	var s: Dictionary = e.slipping
	var me: CharacterBody3D = arena.player
	if e.health < s.hp or far < CRATES or grip == null or arena.crane and arena.crane.slipped(delta) and randf() < 0.45:
		s.erase("hauls")
		s.v = way * 2.0
		if e.health < s.hp:
			arena.play("scream", e.position, e.throat)
			s.v = way * 6.0
		return
	var to: Vector3 = (me.position + way * 1.0 - e.position) * Vector3(1, 0, 1)
	if to.length() < 0.7 and hung > 0.6 and clutch == null and clutched < CLUTCHES and not (arena.crane and arena.crane.falling.get("t", 9.0) < 1.4):
		has_your_leg(e)
		return
	var pulls_up := maxf(sin(e.clock * 5.2), 0) * 2.2 # one hand, and then the other
	var go := to.normalized() * HAULS * pulls_up if to.length() > 0.6 else Vector3.ZERO
	e.velocity = Vector3(go.x, e.velocity.y - FALLS * delta, go.z)
	e.move_and_slide()
	e.rotation.y = lerp_angle(e.rotation.y, atan2(-to.x, -to.z), 0.2)
	e.close = true
	e.clock += delta
	paws(e, delta * 0.7, true)

# The zombie hangs from a post or a railing by both hands, like the player, until the floor comes up again or the player shoots the zombie off.
func clings(e: Node3D, delta: float) -> void:
	var s: Dictionary = e.slipping
	if e.health < s.hp or far < CRATES and s.t > 1.5:
		s.erase("hangs")
		if e.health < s.hp:
			arena.play("scream", e.position, e.throat)
		return
	if s.t > 1.3 + e.shift % 5 * 0.25 and hung > 0.6 and arena.is_ours(e) and e.position.distance_to(arena.player.position) < 20:
		s.erase("hangs")
		s.hauls = true
		arena.play("snarl", e.position, e.throat)
		return
	e.velocity = Vector3.ZERO
	e.position += (s.hangs + way * 0.72 - e.position) * Vector3(1, 0, 1) * minf(delta * 7, 1) # around the post, which would be in the zombie's way
	e.rotation.y = lerp_angle(e.rotation.y, atan2(way.x, way.z), 0.2)
	e.clock += delta
	var pelvis: Node3D = e.pieces[e.HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(sin(e.clock * 1.7) * 0.06, 0.34, 0.34), 0.3)
	e.turn(e.HIPS, -0.75, sin(e.clock * 2.1) * 0.15, 0, 0.3)
	e.turn(0, 0.12, 0, sin(e.clock * 1.7) * 0.12, 0.3)
	e.turn(1, 0.6, sin(e.clock * 3.7) * 0.4, e.tilt * 0.5, 0.3)
	for k in 2:
		var side := k * 2 - 1.0
		e.reach(3 + k * 2, e.body.global_transform.affine_inverse() * (s.hangs + Vector3.DOWN * 0.12 * k), Vector3(side, -0.4, 0.4), 0.6)
		e.turn(2 + k * 2, -0.5 + sin(e.clock * 5 + k * PI) * 0.45, 0, side * 0.12, 0.3)
		e.turn(7 + k * 2, -0.25 + cos(e.clock * 5 + k * PI) * 0.25, 0, 0, 0.3)

# Your other boot, whichever way you look.
func kicks_off() -> bool:
	if clutch == null or not is_instance_valid(clutch) or clutch.health <= 0:
		return false
	arena.play("boot_clear", clutch.position)
	arena.hud.learn.call("leg")
	clutch.bruise(Vector3(randf_range(-0.07, 0.07), 0.02, -0.18))
	if is_instance_valid(clutch) and clutch.health > 0:
		clutch.hurt(25)
	arena.player.body.speed += Vector3(0, 0.8, 0) - arena.player.basis.inverse() * way
	return true

func hang_on(e: Node3D, delta: float) -> void:
	var s: Dictionary = e.slipping
	var me: CharacterBody3D = arena.player
	if hung < 0.4 or e.health < s.hp or e.health <= 0 or e.parts or arena.over: # the zombie on the boot is beaten
		clutch = null
		s.v = way * 4.5
		s.t = 0.0
		if e.health > 0 and e.health < s.hp and not e.parts:
			e.launch(way, 5)
			e.slipping = {}
			arena.play("scream", e.position, e.throat)
		return
	var to: Vector3 = me.position + way * 1.25
	var off: Vector3 = (to - e.position) * Vector3(1, 0, 1)
	e.velocity = Vector3(off.x * 9, e.velocity.y - FALLS * delta, off.z * 9)
	e.move_and_slide()
	e.rotation.y = lerp_angle(e.rotation.y, atan2(way.x, way.z), 0.25) # the zombie's face to the player
	e.clock += delta
	e.close = true
	var hauls := absf(sin(e.clock * 3.1))
	var pelvis: Node3D = e.pieces[e.HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(sin(e.clock * 2.3) * 0.05, 0.17, 0.5), 0.35)
	e.turn(e.HIPS, -1.28, sin(e.clock * 2.6) * 0.12, 0, 0.35)
	e.turn(0, 0.3 + hauls * 0.2, 0, sin(e.clock * 3.1) * 0.12, 0.35)
	e.turn(1, 0.95 + hauls * 0.15, sin(e.clock * 5.3) * 0.2, e.tilt * 0.5, 0.35)
	for k in 2:
		var side := k * 2 - 1.0
		e.reach(3 + k * 2, Vector3(side * 0.1, 0.2 + 0.1 * float(k == int(e.clock * 1.5) % 2) * hauls, -0.72 - 0.06 * hauls), Vector3(side, 0.7, 0.4), 0.6)
		e.turn(2 + k * 2, -0.3 + sin(e.clock * 6 + k * PI) * 0.35, 0, side * 0.15, 0.3)
		e.turn(7 + k * 2, -0.3 + cos(e.clock * 6 + k * PI) * 0.3, 0, 0, 0.3)
	if int(s.t / PULLS) != int((s.t + delta) / PULLS): # hand over hand, and each time your fist slips a little
		arena.play("boot_pull", null, 1.13 - s.t * 0.12)
		arena.play("post_slip", null, 0.81 + s.t * 0.1, -4)
		me.rattle(0.55)
		me.body.speed += Vector3(0, -1.5, 0) + me.basis.inverse() * way * 1.2
		me.neck.speed += Vector3(-0.6, 0, randf_range(-1, 1))
	s.t += delta
	if s.t > PULLS * 5: # you couldn't hold both of you
		arena.play("post_lost")
		drop_hold()
		lets = 0.8
		me.velocity += way * 4

# A zombie that comes down on the player takes the player along a little, and the blow hurts.
func bowl_over(e: Node3D) -> void:
	var s: Dictionary = e.slipping
	var me: CharacterBody3D = arena.player
	var to: Vector3 = (me.position - e.position) * Vector3(1, 0, 1)
	if s.has("met") or to.length() > 0.85 * e.size or absf(me.position.y - e.position.y) > 1.2 or s.v.dot(to) <= 0 or s.v.length() < 3.5:
		return
	s.met = true
	me.hurt(HITS_YOU * (2 if e.slams else 1), e.position)
	me.velocity += s.v * 0.45
	me.body.speed += me.basis.inverse() * s.v.normalized() * 1.6
	me.neck.speed += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-2, 2))
	arena.play("slide_bump", e.position)
	s.v *= 0.6

# The zombie slips at the edge, hangs there by both hands and climbs back up. No zombie goes for good without the player's doing.
func over_the_edge(e: Node3D) -> void:
	var i: int = arena.crane.rail_at(e.position)
	var out: Vector3 = arena.crane.rails[i].out
	recover(e)
	e.reeling = 0.0
	e.fours = true
	e.ground = arena.level.position.y
	e.lands_at = Vector3(e.position.x, e.ground, e.position.z) - out * 0.4
	e.vaults = out
	e.lip = 0.05
	e.rising = e.RISE * 0.8
	e.velocity = Vector3.ZERO
	arena.play("handhold", e.position)

# Down but alive, the zombie holds on to the floor, or the zombie would slide off without the player having anything to do with the fall. Zombies that the player hurls go on.
func claws(e: Node3D, delta: float) -> void:
	var fast: float = e.parts[0].linear_velocity.length()
	if far < LOOSE * 0.5 or fast > 3.5 or e.parts[0].position.y > e.ground + 1.3 or pours_out():
		return
	for b: RigidBody3D in e.parts:
		b.linear_velocity = b.linear_velocity.move_toward(Vector3(0, b.linear_velocity.y, 0), 26 * delta)

func limp_zombies() -> int:
	return arena.get_tree().get_nodes_in_group("enemies").filter(func(e: Node3D) -> bool: return not e.parts.is_empty()).size()

func recover(e: Node3D) -> void:
	e.slipping = {}
	e.collision_mask |= Arena.FENCE
	e.spots.fill(Vector3.INF)
	e.push = Vector3.ZERO
	e.reeling = randf_range(0.2, 0.7)

# --- What the zombies look like on the slope ---

func pose_of(e: Node3D, delta: float, claws: bool) -> void:
	e.clock += delta
	if claws:
		paws(e, delta, true)
		return
	if e.slams:
		fists(e)
		return
	var s: Dictionary = e.slipping
	var fast := clampf(s.v.length() / 5, 0.25, 1.2)
	s.beat += delta * (6 + 5 * fast)
	var downhill: Vector3 = e.basis.inverse() * way
	e.rotation.y += s.spin * delta * fast
	var pelvis: Node3D = e.pieces[e.HIPS].node
	var wobble := sin(s.beat * 1.3)
	pelvis.position = pelvis.position.lerp(Vector3(-downhill.x * 0.14 + wobble * 0.04, 0.57 + 0.03 * sin(s.beat * 0.7), -downhill.z * 0.14), 0.3)
	e.turn(e.HIPS, -downhill.z * 0.15, 0, downhill.x * 0.15, 0.3)
	e.turn(0, -downhill.z * 0.3 - 0.25 + sin(s.beat) * 0.16, wobble * 0.35, downhill.x * 0.3 + cos(s.beat) * 0.2, 0.3)
	e.turn(1, 0.35 + sin(s.beat * 1.1) * 0.25, wobble * -0.3, e.tilt, 0.3)
	for k in 2:
		var side := k * 2 - 1.0
		e.reach(2 + k * 2, Vector3(side * 0.24 + downhill.x * 0.24, 0.05, downhill.z * 0.24 + side * 0.17), Vector3(side * 0.3, 0, -1), 0.4)
		var round: float = s.beat + k * PI # a windmill
		e.turn(3 + k * 2, 1.6 + sin(round) * 1.25, 0, side * (0.95 + cos(round) * 0.5), 0.4)
		e.turn(8 + k * 2, 0.45 + 0.3 * sin(round + 1), 0, 0, 0.3)

# Runners come up on all fours, and claw at the floor when all fours aren't enough.
func paws(e: Node3D, delta: float, slipping := false) -> void:
	var quick := 17.0 if slipping else 0.0
	e.gait = fposmod(e.gait + (quick * delta if slipping else 0.0), TAU)
	var beat: float = e.gait if slipping else e.stride * 1.4
	if e.crawling:
		e.stride += quick * 0.5 * delta
		e.crawl()
		return
	var pelvis: Node3D = e.pieces[e.HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(sin(beat) * 0.05, 0.42 + 0.03 * cos(beat * 2), 0.2), 0.35)
	e.turn(e.HIPS, -1.12, sin(beat) * 0.14, sin(beat) * 0.12, 0.35)
	e.turn(0, -0.02 + e.jolt.x, sin(beat) * 0.2, sin(beat) * 0.14, 0.35)
	e.turn(1, 0.98, -sin(beat) * 0.3, e.tilt * 0.6, 0.35)
	for k in 2:
		var side := k * 2 - 1.0
		var on := beat + k * PI
		var ahead := cos(on) * (0.26 if not slipping else 0.2)
		var lift := maxf(sin(on), 0) * 0.2
		e.reach(3 + k * 2, Vector3(side * 0.27, 0.05 + lift, -0.5 - ahead), Vector3(side, 0.5, 0.6), 0.6)
		e.reach(2 + k * 2, Vector3(side * 0.22, 0.05 + maxf(-sin(on), 0) * 0.16, 0.44 + ahead * 0.9), Vector3(side * 0.7, 0, -1), 0.6)

# 300 kilos with both fists in the concrete.
func fists(e: Node3D) -> void:
	var strains := sin(e.clock * 2.3) * 0.05
	var pelvis: Node3D = e.pieces[e.HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(0, 0.5 + strains * 0.4, 0.12), 0.2)
	e.turn(e.HIPS, -0.75, 0, 0, 0.2)
	e.turn(0, -0.32 + strains, 0, strains, 0.2)
	e.turn(1, 0.85 + strains * 2, sin(e.clock * 1.1) * 0.3, 0, 0.2)
	for k in 2:
		var side := k * 2 - 1.0
		e.reach(3 + k * 2, Vector3(side * 0.4, 0.06, -0.52), Vector3(side, 0.5, 0.5), 0.4)
		e.reach(2 + k * 2, Vector3(side * 0.26, 0.05, 0.3 + side * 0.08), Vector3(side * 0.5, 0, -1), 0.4)

func dig_in(e: Node3D, delta: float) -> void:
	e.clock += delta
	e.slow -= delta
	e.velocity = Vector3(0, e.velocity.y - FALLS * delta, 0)
	e.move_and_slide()
	if not e.has_meta("dug"):
		e.set_meta("dug", true)
		arena.play("fists", e.position)
		arena.player.rattle(clampf(1.1 - e.position.distance_to(arena.player.position) / 14, 0, 0.8))
		for side: float in [-1, 1]:
			var at: Vector3 = e.position + e.basis * Vector3(side * 0.5, 0.05, -0.7) * e.size
			var dust = arena.burst(at, Color("7a7264"), 20, 0.09)
			dust.direction = Vector3.UP
			dust.spread = 65
			dust.fastest = 4.0
			arena.mark(at, Vector3.UP, 1.0, Arena.SOOT, 1.0)
	fists(e)

# --- Blood ---

# A fresh stain on a floor that leans: the blood runs down the floor, thin, slower and slower.
func runs(at: Vector3, size: float, color: Color) -> void:
	if streams.size() >= RUNS or randf() < 0.3:
		return
	streams.append({at = at, size = clampf(size * 0.3, 0.05, 0.16), color = color, long = 0.0, most = clampf(size * randf_range(2.0, 6.0), 0.5, 3.5), slot = arena.stains.splat_count % Arena.Stains.SPLATS, way = way.rotated(Vector3.UP, randf_range(-0.1, 0.1))})
	arena.stains.sticks(at, Vector3.UP, 0.01, color, 1.0)

func run_down(delta: float) -> void:
	for s: Dictionary in streams.duplicate():
		s.long += maxf(far - LOOSE * 0.6, 0) * 0.09 * (1.05 - s.long / s.most) * delta
		var end: Vector3 = s.at + s.way * s.long
		if s.long >= s.most * 0.97 or far < LOOSE * 0.6 or not arena.is_roof(end):
			streams.erase(s)
		var across: Vector3 = s.way.cross(Vector3.UP)
		arena.stains.splats.multimesh.set_instance_transform(s.slot, Transform3D(Basis(across * s.size, Vector3.UP, s.way * maxf(s.long, 0.05)), s.at + s.way * s.long / 2 + Vector3.UP * 0.034))

# --- You ---

# How well your boots hold, 0-1.
func boots() -> float:
	return 1 - smoothstep(BOOTS[0], BOOTS[1], far)

# How fast you go in the end: downhill, unless you hold on to something. flat: how fast you'd go otherwise.
func takes(flat: Vector3, delta: float) -> Vector3:
	var me: CharacterBody3D = arena.player
	lets -= delta
	for key: String in stale.keys():
		if not Input.is_action_pressed(key):
			stale.erase(key)
	if clutch != null and (not is_instance_valid(clutch) or clutch.health <= 0 or clutch.parts or clutch.slipping.is_empty()):
		if is_instance_valid(clutch) and clutch.health <= 0:
			last_grip = clutch
			last_for = 0.65
			arena.hud.learn.call("leg")
		clutch = null
	dead_hands(delta)
	if far < WALKERS:
		clutched = 0
	if far < 2 and grip == null:
		hung = move_toward(hung, 0, delta * 2)
		slid = 0
		return flat
	if me.holds.has("box") or me.holds.has("jaws"): # your arm is in there up to the shoulder. That holds
		return flat
	var slips := pull * (1 - boots()) if me.is_on_floor() else pull
	if grip == null:
		grab()
	elif far < 6 and not is_dire() or lets_go():
		drop_hold()
	hung = move_toward(hung, smoothstep(HANGS[0], HANGS[1], far) if grip != null else 0.0, delta * (3.2 if grip != null else 1.8))
	if grip != null:
		slid = 0
		aside = aside.lerp(out_of_sight(), 1 - exp(-delta * 7))
		var off: Vector3 = (hangs_at() - me.position) * Vector3(1, 0, 1)
		return (off * 7).limit_length(5.0) + flat * 0.15 * (1 - hung)
	var now := (flat + slips * delta).limit_length(FAST)
	skids = now.dot(way)
	slid = slid + delta if skids > 2.5 and boots() < 0.6 else 0.0
	if slid > 0 and slid <= delta:
		arena.play("soles_slide")
		me.body.speed += me.basis.inverse() * way * 1.2 + Vector3.DOWN * 1.4
	if slid > 0.2 and randf() < delta * 14:
		me.scuff(-way, 5)
	return now

# Where the player hangs. Looking up the slope the player is stretched out below the handhold. Looking down the slope the player has an arm round the handhold, so
# the player sees the hand, the slope and every zombie on the slope.
func hangs_at() -> Vector3:
	var me: CharacterBody3D = arena.player
	var looks: Vector3 = (-me.basis.z * Vector3(1, 0, 1)).normalized()
	var s := smoothstep(-0.2, 0.7, looks.dot(way))
	var to: Vector3 = way * 0.14 - looks * lerpf(0.5, 0.68, s) + me.basis.x * 0.44 * s
	var from: Vector3 = (me.position - grip) * Vector3(1, 0, 1)
	if from.length() > 0.05 and from.normalized().dot(to.normalized()) < 0.25: # the handhold is in the player's way, so the player swings around the handhold
		to = from.normalized().rotated(Vector3.UP, 0.9 * (signf(from.cross(to).y) if from.cross(to).y else 1.0)) * maxf(from.length(), 0.58)
	return grip + to

# A chain is about to go, or a corner is down: nobody lets go by accident now.
func is_dire() -> bool:
	return arena.crane != null and (arena.crane.is_groaning() or not arena.crane.falling.is_empty())

# The zombie is dead, but the zombie still has the player's boot for a moment.
func dead_hands(delta: float) -> void:
	if last_grip == null:
		return
	last_for -= delta
	if not is_instance_valid(last_grip) or last_for <= 0 or hung < 0.3:
		if is_instance_valid(last_grip):
			arena.play("slips", last_grip.position)
		last_grip = null
		return
	if not last_grip.parts:
		last_grip.limp()
	var boot: Vector3 = arena.player.position + way * 0.9 + Vector3.UP * 0.2
	for i in [8, 10]:
		var b: Variant = last_grip.pieces[i].get("part") if i < last_grip.pieces.size() else null
		if is_instance_valid(b):
			b.linear_velocity = ((boot - b.position) * 14).limit_length(7)

# The player's hand takes hold alone when the player would slide past something. F takes hold before then (grabs.gd).
func grab() -> void:
	var me: CharacterBody3D = arena.player
	if lets > 0 or far < WALKERS or not me.holds.free_for("rail") or not me.is_on_floor() or far < LEAVES and moving():
		return
	var near: Variant = in_reach()
	if near != null:
		take(near)

func in_reach() -> Variant:
	var me: CharacterBody3D = arena.player
	return arena.crane.nearest_grip(me.position, REACH + skids * 0.03) if arena.crane else me.limbs.at_hand()

# What F would take hold of, once there's a reason to.
func may_grab() -> Variant:
	return in_reach() if grip == null and (far > PAWS or arena.crane and arena.crane.is_groaning()) else null

func take(at: Vector3) -> void:
	var me: CharacterBody3D = arena.player
	if not me.holds.take("rail", self):
		return
	arena.hud.did("rail")
	me.limbs.hold_on(fist)
	for key: String in MOVES:
		if Input.is_action_pressed(key):
			stale[key] = true
	var hard := clampf(skids / 6, 0.3, 1.3)
	grip = at
	aside = Vector3.ZERO
	skids = 0
	me.body.speed += me.basis.inverse() * way * 1.5 * hard + Vector3.DOWN * hard
	me.neck.speed += Vector3(-0.8, 0, 1.4 * signf(way.dot(me.basis.x))) * hard
	me.rattle(0.5 * hard)
	arena.play("post_grip", null, 1.12 - hard * 0.2, 5 * (hard - 0.75))
	if hard > 0.6:
		arena.play("effort")

# The player's handhold is gone, and there's another handhold right beside the old handhold.
func slides_to(at: Vector3) -> void:
	var me: CharacterBody3D = arena.player
	var along: Vector3 = ((at - grip) * Vector3(1, 0, 1)).normalized()
	grip = at
	me.rattle(1.2)
	me.body.speed += me.basis.inverse() * (along * 2.2 + way * 1.4) + Vector3.DOWN * 2.0
	me.neck.speed += Vector3(-1.6, 0, 2.2 * signf(along.dot(me.basis.x) + 0.01))
	arena.play("post_slip", at)
	arena.play("post_grip", null, 0.81)
	arena.play("effort")

func moving() -> bool:
	return MOVES.any(func(key: String) -> bool: return key not in stale and Input.is_action_pressed(key))

# You walk off, while you still can, or jump off when you can't. Keys you were already holding when you took hold don't count.
func lets_go() -> bool:
	return far < LEAVES and moving() and not is_dire() or Input.is_action_just_pressed("jump")

# The drop is over, so any key the player holds down counts again.
func eases() -> void:
	stale.clear()

func drop_hold() -> void:
	arena.player.holds.end("rail")
	let_go()

# Something stronger wants the player (holds.gd), or the drop is over.
func let_go() -> void:
	if grip != null:
		arena.player.limbs.lets_go()
	grip = null
	lets = 0.35

# F, while the player holds on: the player lets go. Not in the middle of the drop, or a player who hammers at F would fall.
func use() -> void:
	if is_dire():
		return
	var pulls: bool = at_winch()
	drop_hold()
	if pulls:
		arena.job.takes_use()

# The player holds on to the winch of the floor's objective (tipper.gd): F is for the lever, and the hand comes back at once.
func at_winch() -> bool:
	return arena.job != null and not arena.job.done and arena.job.prompt() != ""

func says() -> String:
	if at_winch() and not is_dire():
		return arena.job.prompt()
	return "An enemy has you by the leg. Shoot, or kick with V" if clutch != null and arena.hud.learnt("leg") < 4 else ""

# The player's fist round the handhold, with the arm stretched.
func fist() -> Transform3D:
	var from: Vector3 = arena.player.camera.global_transform * Vector3(-0.2, -0.2, 0.05)
	var at: Vector3 = grip + aside
	var to: Vector3 = (at - from).normalized()
	return Transform3D(Basis.looking_at(to, Vector3.UP) * Basis(Vector3.BACK, 0.5), at - to * 0.05)

# How far the player's fist has to slide to be out of the way of what the player looks at: down a post, or to the left along a railing.
func out_of_sight() -> Vector3:
	var eyes: Transform3D = arena.player.camera.global_transform
	var there: Vector3 = eyes.affine_inverse() * grip
	if not arena.crane or there.z > 0:
		return Vector3.ZERO
	var along: Vector3 = arena.crane.slides_along(grip)
	if along.y:
		return along * clampf(there.y + LOW, 0, SLIDES) * smoothstep(-0.42, -0.24, there.x) # to the right of there the arm lies across the view
	var across := along.dot(eyes.basis.x) # 1 for a railing that runs from the left to the right
	return along * -signf(across) * clampf((there.x + LOW) / maxf(absf(across), 0.4), 0, SLIDES) * smoothstep(0.36, 0.2, absf(there.y)) * smoothstep(0.05, 0.35, absf(across))

# On top of how the player's head is held. The crosshair stays in place on the floor: only the roll changes, and how low the player hangs. With the
# slope in front, the player looks down the slope a little, once, as the player's legs go.
func pose(_delta: float) -> void:
	if far < 0.05 and hung <= 0:
		return
	var me: CharacterBody3D = arena.player
	var much: float = arena.hud.movement.value
	var low := smoothstep(0, 1, hung)
	var ahead := maxf(-me.basis.z.dot(way), 0)
	me.head.position += Vector3(0, -lerpf(0.6, 0.34, ahead) * low, 0) + me.basis.inverse() * way * (0.12 * low * (1 - ahead) + 0.05 * float(slid > 0))
	me.head.rotation.x -= PEERS * deg_to_rad(far) * ahead * low * much
	me.head.rotation.z += (ROLL * tip.dot(me.basis.x) + low * sin(me.breath * 0.9) * 0.02) * much
	me.gun.rotate_object_local(Vector3.BACK, 0.45 * tip.dot(me.basis.x)) # the gun is heavy, and hangs in the player's hand
