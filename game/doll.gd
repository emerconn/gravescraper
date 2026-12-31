extends RefCounted
# The summoner's doll in the player's left hand: straw and bones on a cord. The doll hangs from the summoner's hand (rites.gd), falls when the summoner dies, and F takes the doll (grabs.gd).
# The next enemy the player shoots gives the doll a face, and from then on what the player does to the doll happens to that enemy, wherever the enemy is:
#   V             tears off an arm, a leg, and last the head, with the player's teeth. At an edge V lets the doll fall, and the enemy comes flying, over the edge and down
#   V kept down   the mouse moves the doll and not the view, and the enemy copies the movement, into walls, floor and crowd (`drives`). A click drives a pin in (`stabs`)
# The doll loses what the enemy loses, bleeds when the enemy bleeds, and is sackcloth again when the enemy is dead. Three faces (FACES), and the straw is worn out: only faces
# to which the player has done something count. A boss is stronger than straw (`strains`): whatever the player does hurts the boss a little and costs the doll a limb.

const Arena := preload("res://game/arena.gd")
const Look := preload("res://game/doll_look.gd")
const Ragdoll := preload("res://game/ragdoll.gd")
const FACES := 3
const LIMBS := [3, 5, 2, 4] # which pieces of the enemy the doll's limbs are: arms, then legs
const LASTS := 60.0 # seconds that the doll lies there
const COMES := 0.3 # until the doll is where the player holds the doll
const KEPT := 0.15 # seconds V is down until the player shakes the doll
# As the player's eyes see the fist.
const REST := Vector3(-0.36, 0.0, -0.64)
const SHAKEN := Vector3(-0.24, 0.15, -0.58)
const TEARS := [[0.0, REST], [0.15, Vector3(-0.06, 0.02, -0.34)], [0.2, Vector3(-0.05, 0.0, -0.33)], [0.27, Vector3(-0.42, 0.1, -0.5)], [0.6, REST]] # up to the teeth, and away with a jerk
const BITES := 0.21 # when the limb comes off
const LETS := [[0.0, REST], [0.3, Vector3(-0.16, 0.0, -0.78)], [0.6, Vector3(-0.16, 0.02, -0.78)]] # out over the edge
const ROOM := 0.27 # how far the mouse moves the fist
const COPIES := 15.0 # times as far flies the enemy
const FAST := 25.0 # m/s
const HEAVY := {brute = 0.6, gargoyle = 0.8, floater = 0.7} # and how fast the heavy kinds fly
const SMACK := {least = 9.0, again = 0.22, share = 0.42} # against a wall: from how fast on, and which share of the enemy's health a hard one costs
const STAB := {again = 0.4, share = 0.3}
const MIGHTY := 0.035 # of a boss's health

var me: CharacterBody3D
var arena: Node3D
var look: Look
var who := 0 # which summoner the doll came from, for friends
var left := FACES
var victim: Variant # the enemy whose face the doll wears,
var worn := false # and whether there is such an enemy
var done := false # the player has done something to that enemy
var had := 0 # the enemy's health one step ago
var last := Vector3.ZERO # and where the enemy was
var used := 0 # limbs that a boss has cost the doll, a bit for each
var from: Transform3D
var t := 0.0
var torn := -1.0 # seconds since V, for a limb
var bitten := false
var letting := -1.0 # and over the edge
var out := Vector3.ZERO
var shaking := false
var at := Vector2.ZERO # where the mouse has moved the fist
var base := Vector3.ZERO # where the enemy is with the fist in the middle
var asked := Vector3.ZERO # how fast the enemy ought to fly
var shaken := 0.0 # 1 with the doll up in the middle
var smacked := 0.0
var stabbed := 9.0
var pulled := 0.0 # how much the player has shaken a boss
var dripped := 0.0
var refused := 0.0
var over := false

# --- On the floor ---

class Lying extends RigidBody3D:
	var arena: Node3D
	var look: Look
	var who := 0
	var left := FACES
	var wave := 0
	var t := 0.0
	func _init() -> void:
		physics_interpolation_mode = Arena.GLIDES
		collision_layer = Arena.DEAD
		collision_mask = Arena.SOLID
		mass = 0.6
		linear_damp = 0.2
		angular_damp = 1.5
		continuous_cd = true
		add_child(Arena.box_shape(Vector3(0.14, 0.3, 0.1), Vector3.ZERO))
		add_to_group("dolls")
	func worn() -> float: # for friends (`laid` in coop.gd)
		return left
	func _physics_process(delta: float) -> void:
		t += delta
		var low: float = position.y - arena.floor_y(maxi(arena.wave, 1))
		if t > LASTS or low < -30 or arena.wave != wave and absf(low) > 2:
			queue_free()

static func lies(where: Node3D, faces: int, place: Vector3, speed: Vector3, whose := 0) -> Lying:
	var b := Lying.new()
	b.arena = where
	b.left = faces
	b.who = whose if whose else randi()
	b.wave = where.wave
	b.look = Look.new(Look.code_of(faces, 0, 0))
	b.look.lies()
	b.add_child(b.look)
	b.transform = Transform3D(Basis.from_euler(Vector3(randf_range(-0.4, 0.4), randf() * TAU, 0.3)), place)
	b.linear_velocity = speed.limit_length(6)
	b.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-3, 3), randf_range(-4, 4))
	if faces <= 0: # over the edge, past the parapet, and for nobody to take
		b.collision_mask = 0
	where.game.add_child(b)
	if not whose and where.coop: # a doll that all machines lay down alone has a number already
		where.coop.lays(b)
	return b

# --- For grabs.gd and signs.gd ---

static func lying(player: CharacterBody3D) -> Array:
	return player.get_tree().get_nodes_in_group("dolls").filter(func(b: Lying) -> bool: return b.left > 0 and not b.is_queued_for_deletion() and absf(b.global_position.y - player.global_position.y) < 2.5)

static func finds(player: CharacterBody3D, near: float, ahead: float) -> Node3D:
	return null if not player.fall.armed() or player.holds.has("doll") or player.holds.has("stump") else player.grabs.closest(lying(player), near, ahead)

static func takes(player: CharacterBody3D, b: Lying) -> void:
	var doll := new(player, b.left, b.global_transform, b.who)
	if doll.over:
		return
	b.queue_free()
	if player.arena.coop and b.who: # one for everybody
		player.arena.coop.net.tell("doll", [b.who])

# --- In the player's hand ---

func _init(player: CharacterBody3D, faces: int, place: Transform3D, whose := 0) -> void:
	me = player
	arena = me.arena
	if not me.holds.take("doll", self):
		over = true
		return
	left = faces
	who = whose
	from = place.orthonormalized()
	look = Look.new(Look.code_of(left, 0, 0))
	look.top_level = true
	look.process_physics_priority = 5 # after the enemies, or the enemy's own step would slow the enemy down again
	look.steps = step
	arena.game.add_child(look)
	look.global_transform = from
	me.limbs.hold_on(fist, "fist")
	arena.play("straw_grip")
	arena.hud.learn.call("doll")

# [which of LOOSE in mate.gd, the byte, where], for friends.
func seen() -> Array:
	return [["doll", look.code, look], ["doll face", look.face, look]]

func still() -> bool:
	return is_instance_valid(look)

func pace() -> float:
	return 0.45 if shaking or letting >= 0 else 1.0

func alive() -> bool:
	return worn and is_instance_valid(victim) and not victim.is_queued_for_deletion() and victim.health > 0

# Bosses, and whatever else is too big for straw.
static func mighty(e: Node3D) -> bool:
	return e.boss or e.giant

# --- The face ---

# The player has shot that enemy. A doll that has been used on an enemy stays with that enemy until the enemy is dead.
func meets(e: Variant) -> void:
	if over or shaking or torn >= 0 or letting >= 0 or alive() and (done or victim == e):
		return
	if not alive() and e is Arena.Enemy and e.health <= 0: # a gun that kills with one shot left the doll without a face (the user)
		last = e.position
		e = next_to(last)
	if fits(e):
		takes_face(e)

func takes_face(e: Arena.Enemy) -> void:
	victim = e
	last = e.position
	worn = true
	had = e.health
	used = 0
	look.shows_face(Look.face_of(e) if not mighty(e) or Look.face_of(e) != Look.NOBODY else Look.GIANT)
	arena.hud.learn.call("doll_face")
	arena.play("straw_skin")
	arena.tracer(look.heart(), e.middle(), Color("8a1418"), 0.012, 0.25)
	straws(8)

# The living enemy nearest to there, or null. A boss only when nobody else is left.
func next_to(at: Vector3) -> Variant:
	var best: Variant = null
	var least := INF
	for e: Node in arena.get_tree().get_nodes_in_group("enemies"):
		if fits(e) and e.rising <= 0:
			var far: float = e.position.distance_to(at) + 999.0 * float(mighty(e))
			if far < least:
				least = far
				best = e
	return best

static func fits(e: Variant) -> bool:
	return e is Arena.Enemy and e.health > 0 and e.pieces.size() > 6 and not (e.feud and e.feud.friend) and not e.clutch and not e.goes_down

# With every step: what the enemy has lost, and how much the enemy bleeds.
func watches(delta: float) -> void:
	dripped -= delta
	if not alive():
		if worn:
			dies()
		return
	var e: Arena.Enemy = victim
	last = e.position
	var gone := used
	for k in 4:
		gone |= int(e.pieces[LIMBS[k]].has("gone") and not mighty(e)) << k
	var share := float(e.health) / maxi(e.max_health, 1)
	look.wears(Look.code_of(left, gone, 0 if share > 0.9 else 1 if share > 0.6 else 2 if share > 0.3 else 3))
	if look.model and not mighty(e) and e.pieces[1].has("mesh") and look.model.mesh != e.pieces[1].mesh.mesh: # with every hole
		look.model.mesh = e.pieces[1].mesh.mesh
	if e.health < had and dripped <= 0:
		dripped = 0.12
		arena.burst(look.heart(), Arena.BLOOD, 7, 0.022).fastest = 1.6
		arena.stains.drip(look.heart(), 0.2)
	had = e.health

# The enemy is dead, or gone. If the player had a hand in that, the straw is thinner now. If not, the doll takes the face of the next enemy: an exploding bullet kills the first and the
# neighbour too.
func dies() -> void:
	worn = false
	victim = null
	shaking = false
	used = 0
	var other: Variant = null if done else next_to(last)
	if other:
		takes_face(other)
		return
	left -= int(done)
	done = false
	straws(20)
	if left <= 0:
		bursts()
		return
	look.stuck(0)
	look.shows_face(Look.NOBODY)
	look.wears(Look.code_of(left, 0, 0))
	arena.play("straw_death")

func straws(many: int) -> void:
	var bits = arena.burst(look.heart(), Color(Look.STRAW[randi() % 4]), many, 0.012)
	bits.shine = 0
	bits.fastest = 1.5
	bits.gravity = -5

# --- V ---

func hit() -> bool:
	if t < COMES * 0.5 or torn >= 0 or letting >= 0 or shaking:
		return true
	out = brink()
	if out:
		letting = 0.0
	elif alive():
		torn = 0.0
		bitten = false
		arena.play("straw_jerk")
	else:
		refused = 2.5
		arena.play("straw_husk")
	return true

# Which way is out, with the player at an edge and nothing between the player and the drop.
func brink() -> Vector3:
	var way: Vector3 = (-me.basis.z * Vector3(1, 0, 1)).normalized()
	for far: float in [1.2, 1.8]:
		if arena.ways.off_edge(me.position + way * far) and arena.ray(me.position + Vector3.UP * 1.5, me.position + way * (far + 0.4) + Vector3.UP * 1.5, Arena.WORLD).is_empty():
			return way
	return Vector3.ZERO

# What comes off next: the doll's limb, 4 for the head.
func next_limb() -> int:
	for k in 4:
		if not look.has_lost(k):
			return k
	return 4

func says() -> String:
	if me.grabs.what not in ["", "throat", "club"]: # what's before the player comes first
		return ""
	if shaking:
		return "Shake the mouse" if arena.hud.learnt("doll_shaken") < 4 else ""
	if not alive():
		return "Shoot an enemy, and the doll takes the face" if refused > 0 or arena.hud.learnt("doll_face") < 4 else ""
	if brink():
		return "[V] Let the doll fall, and the enemy"
	return "[V] Tear off %s" % ["an arm", "an arm", "a leg", "a leg", "the head"][next_limb()] if arena.hud.learnt("doll_torn") < 5 else ""

func more() -> Array[String]:
	if shaking:
		return ["click drives a pin in"]
	return ["keep V down to shake the enemy"] if alive() and arena.hud.learnt("doll_shaken") < 4 else []

# V kept down without a face puts the doll down. With a face `step` has begun to shake the doll long before.
func put_down() -> bool:
	if alive() or torn >= 0 or letting >= 0:
		return false
	me.holds.drop("doll")
	return true

func let_go() -> void:
	falls()

func falls(speed := Vector3.UP) -> void:
	if shaking:
		lets_fly()
	if ends():
		if left - int(done) > 0:
			lies(arena, left - int(done), look.body.global_position, me.velocity - me.basis.z * 1.5 + speed)
		else:
			straws(30)
		arena.play("straw_lands", look.body.global_position)
		look.queue_free()

# A friend had the doll first.
func loses() -> void:
	if shaking:
		lets_fly()
	if ends():
		look.queue_free()

func ends() -> bool:
	if over:
		return false
	over = true
	me.near.takes_off()
	me.limbs.lets_go()
	me.holds.end("doll")
	return is_instance_valid(look)

# The straw is worn out: straw, bones and twine fall apart in the fist.
func bursts() -> void:
	if not ends():
		return
	straws(40)
	var bones = arena.burst(look.heart(), Color(Look.BONE), 14, 0.018)
	bones.shine = 0
	bones.fastest = 2.2
	for m: MeshInstance3D in look.limbs:
		if m.visible:
			arena.toss(m, me.velocity + Vector3(randfn(0, 0.6), 0.8, randfn(0, 0.6)), "")
	arena.play("straw_spill", look.heart())
	look.queue_free()

# --- What happens to the enemy ---

func step(delta: float) -> void:
	if over:
		return
	smacked -= delta
	stabbed += delta
	watches(delta)
	if over:
		return
	if torn >= 0:
		torn += delta
		if torn >= BITES and not bitten:
			bitten = true
			bites_off()
		if torn >= TEARS[-1][0]:
			torn = -1.0
	elif letting >= 0:
		letting += delta
		if letting >= LETS[-1][0]:
			lets_fall()
	elif shaking:
		me.cooldown = maxf(me.cooldown, 0.1) # the trigger is for the pins
		me.click = 0
		if not Input.is_action_pressed("melee") or not me.holds.can_you(me.Holds.SHOOT):
			lets_fly()
		else:
			if Input.is_action_just_pressed("shoot"):
				stabs()
			if alive():
				drives(delta)
	elif me.blows.v_down > KEPT and alive():
		me.blows.v_down = -1.0
		me.blows.v_waits = false
		begins()

# Out of the ground, off the wall and out of the stone, so that something can be done to the enemy.
func frees(e: Arena.Enemy) -> void:
	done = true
	e.touched = maxf(e.touched, 1.5)
	if e.get("crust") and e.crust > 0:
		arena.only_here(e.shed)
	e.unearth()

func bites_off() -> void:
	me.body.speed += Vector3(0.2, 0.1, 0.9)
	me.neck.speed += Vector3(0.6, -1.6, 0.8)
	me.rattle(0.3)
	arena.play("straw_teeth")
	straws(16)
	if not alive():
		return
	var e: Arena.Enemy = victim
	arena.hud.learn.call("doll_torn")
	var k := next_limb()
	if mighty(e):
		strains(e)
		return
	spits(k)
	frees(e)
	var way := (e.random_direction() + Vector3.UP * 1.5).normalized() * 5
	var i: int = LIMBS[k] if k < 4 else 1
	arena.spray(e.pieces[i].mesh.global_position, way.normalized(), 2.2)
	arena.play_for_all("pin_meat", e.pieces[i].mesh.global_position, 0.73)
	e.sever(i, way)
	e.lose(i)
	if e.health > 0:
		e.hurt(maxi(e.max_health / 8, 1))
	if e.health > 0:
		e.stagger(Vector3(way.x, 0, way.z), 9)
	arena.hud.hit_marker(k == 4)

# The doll's limb flies out of the player's teeth.
func spits(k: int) -> void:
	if k < 4 and look.limbs[k].visible:
		me.near.takes_off()
		arena.toss(look.limbs[k], me.velocity + me.camera.global_basis * Vector3(randf_range(0.4, 1.2), 0.9, -2.2), "")

# A boss is stronger than straw. True if the doll held out.
func strains(e: Arena.Enemy, times := 1) -> bool:
	done = true
	for n in times:
		var k := next_limb()
		if k == 4:
			left = 1 # the doll falls apart, however much straw there was
			dies()
			return false
		spits(k)
		used |= 1 << k
	look.wears(Look.code_of(left, used, look.code >> 6))
	e.hurt(maxi(int(e.max_health * MIGHTY * times), 1))
	if e.health > 0 and e.pieces[0].has("mesh"):
		e.stagger(e.random_direction(), 9)
		e.slow = 1.5
		arena.spray(e.pieces[0].mesh.global_position, (e.random_direction() + Vector3.UP).normalized(), 2.4)
	me.arms.speed += Vector3(randf_range(-1, 1), -1.2, 1.5)
	me.rattle(0.5)
	arena.hud.hit_marker(false)
	return true

# V kept down: the enemy goes limp, and hangs in the air like the doll from the player's fist.
func begins() -> void:
	shaking = true
	at = Vector2.ZERO
	asked = Vector3.ZERO
	pulled = 0.0
	var e: Arena.Enemy = victim
	if mighty(e):
		return
	frees(e)
	e.grab(e.position + Vector3.UP * 1.5)
	base = (e.parts[0].position if e.parts else e.position) + Vector3.UP * 0.9
	e.met = [e]

# The mouse, on the way to the view. What the doll takes, the view doesn't get.
func shakes(turn: Vector2) -> Vector2:
	if not shaking:
		return turn
	var stays := 0.35 if alive() and mighty(victim) else 1.0 # there's too much on the other end
	at = (at + Vector2(turn.x, -turn.y) * 0.55 * stays).limit_length(ROOM * stays)
	if turn.length() > 0.024 and Time.get_ticks_msec() - arena.heard.get("doll_rattle", -500) > 138:
		arena.play("doll_rattle", null, clampf(0.88 + turn.length() * 3.0, 0.92, 1.35) * randf_range(0.79, 1.16))
	pulled += turn.length()
	return Vector2.ZERO

# The enemy flies to where the fist says.
func drives(delta: float) -> void:
	var e: Arena.Enemy = victim
	if mighty(e):
		if pulled > 1.0 and smacked <= 0:
			pulled = 0.0
			smacked = 0.9
			arena.hud.learn.call("doll_shaken")
			strains(e)
		return
	if e.parts.is_empty():
		e.grab(e.position + Vector3.UP * 1.5)
		if e.parts.is_empty():
			return
	var torso: RigidBody3D = e.parts[0]
	var fast: float = FAST * HEAVY.get(e.kind, 1.0)
	if asked.length() > SMACK.least and smacked <= 0:
		var way := asked.normalized()
		var hit: Dictionary = arena.ray(torso.position, torso.position + way * (0.5 + asked.length() * delta * 1.5), Arena.SOLID | Arena.ROOF)
		if hit:
			smacks(e, way, asked.length() / fast, hit)
			return
		e.ram = maxi(int(50 * sqrt(e.toughness(arena.wave))), 1)
		Ragdoll.run_over(e, torso.position + Vector3.DOWN * 0.9, 1.5, way)
	var to := aloft()
	var wants := ((to - torso.position) * 9).limit_length(fast)
	if wants.dot(asked) < 0:
		if asked.length() > 3 and Time.get_ticks_msec() - arena.heard.get("straw_cry", -600) > 365:
			arena.play("straw_cry", null, e.throat)
		e.met = [e]
	asked = asked.lerp(wants, 1 - exp(-delta * 16))
	e.held = 0.5
	e.touched = maxf(e.touched, 1.0)
	e.orbit = Vector3.ZERO
	e.held_at = to
	torso.linear_velocity = asked
	at = at.lerp(Vector2.ZERO, 1 - exp(-delta * 1.2))
	if Engine.get_physics_frames() % 6 == 0:
		arena.tracer(look.heart(), torso.position, Color("8a1418"), 0.012, 0.1)

# Where the fist says that the enemy is.
func aloft() -> Vector3:
	return base + (me.camera.global_basis.x * at.x + Vector3.UP * at.y) * COPIES

func smacks(e: Arena.Enemy, way: Vector3, hard: float, hit: Dictionary) -> void:
	smacked = SMACK.again
	arena.hud.learn.call("doll_shaken")
	Ragdoll.slam_into(e, way)
	arena.play("straw_knock", null, 1.0, -3 + 4 * hard)
	arena.holes.shot(hit.position - hit.normal * 0.05, 0.42 * e.size * hard, way)
	base += e.parts[0].position - aloft() + hit.normal * 0.5 # the next pull the other way begins right here
	asked = hit.normal * 3
	straws(6)
	me.rattle(0.25 + 0.3 * hard)
	me.arms.speed += Vector3(at.x, at.y, 0) * -5
	arena.hud.hit_marker(false)
	e.hurt(maxi(int(e.max_health * SMACK.share * clampf(hard, 0.4, 1) * HEAVY.get(e.kind, 1.0) ** 2), 1))
	if e.health <= 0:
		arena.later.append([e.get_instance_id(), "blow_apart", [0.65]])

# V is up again: the enemy flies on alone, and whatever is in the way feels the enemy.
func lets_fly() -> void:
	shaking = false
	if not alive() or mighty(victim) or victim.parts.is_empty():
		return
	var e: Arena.Enemy = victim
	e.held = 0
	e.thrown = true
	e.met = [e]
	var hard := asked.length() / FAST
	e.ram = 0
	if hard > 0.35:
		e.impact = maxi(int(e.max_health * 0.6 * hard), 1)
		e.ram = maxi(int(60 * sqrt(e.toughness(arena.wave))), 1)
		e.shove(asked)
		e.speed_before = asked

# The barrel drives a bone pin into the straw.
func stabs() -> void:
	if stabbed < STAB.again:
		return
	stabbed = 0.0
	me.arms.speed += Vector3(-2.4, 1.0, -0.9)
	me.wrist.speed += Vector3(0.5, 2.6, 0)
	arena.play("straw_pin")
	straws(5)
	look.stuck(look.pins.filter(func(pin: Node3D) -> bool: return pin.visible).size() + 1)
	if not alive():
		return
	var e: Arena.Enemy = victim
	if mighty(e):
		strains(e)
		return
	done = true
	e.wound(0, Vector3(randf_range(-0.09, 0.09), randf_range(-0.1, 0.12), -0.15), 90)
	arena.gushes = "jet"
	arena.spray(e.pieces[0].mesh.global_position, (-e.pieces[0].mesh.global_basis.z + Vector3.UP * 0.4).normalized(), 2.4)
	arena.gushes = ""
	arena.play_for_all("pin_meat", e.position)
	arena.hud.hit_marker(false)
	for b: RigidBody3D in e.parts.slice(1): # and doubles up
		b.apply_central_impulse(e.random_direction() * 4 * b.mass)
	e.hurt(maxi(int(e.max_health * STAB.share * HEAVY.get(e.kind, 1.0) ** 2), 1))

# Over the edge with the doll, and the enemy comes after the doll: past the player, out, and down.
func lets_fall() -> void:
	letting = -1.0
	if not alive():
		falls(out * 2.5)
		return
	var e: Arena.Enemy = victim
	if mighty(e):
		strains(e, 4 - look.lost())
	else:
		frees(e)
		var rim := me.position + out * 1.7 + Vector3.UP * 2.3
		e.throw_to([rim, rim + out * 3, rim + out * 5 + Vector3.DOWN * 14], maxi(e.max_health, 1), false, me.camera.global_position)
		e.shove(Vector3.UP * 3)
		var cry = arena.play_for_all("straw_fall", e.position + Vector3.UP, e.throat)
		if cry:
			var drop = cry.create_tween()
			drop.tween_property(cry, "global_position", rim, clampf(e.position.distance_to(rim) / 28, 0.17, 0.62))
			drop.tween_property(cry, "global_position", rim + out * 6 + Vector3.DOWN * 42, 1.13)
	if ends(): # the doll is gone for good, whatever straw was left
		lies(arena, 0, look.body.global_position, out * 2.0)
		look.queue_free()

# --- Where the doll is ---

# As the player's eyes see the fist.
func pose() -> Vector3:
	var spot := REST
	var line: Array = TEARS if torn >= 0 else LETS if letting >= 0 else []
	var now := maxf(torn, letting)
	for i in range(1, line.size()):
		if now >= line[i - 1][0]:
			spot = line[i - 1][1].lerp(line[i][1], smoothstep(line[i - 1][0], line[i][0], now))
	spot = spot.lerp(SHAKEN + Vector3(at.x, at.y, 0), smoothstep(0, 1, shaken))
	spot += me.arms.at + me.shove.at * 0.4 + Vector3(-me.wrist.at.y, me.wrist.at.x, 0) * 0.35 # along with the player's steps, as the gun
	spot += me.PUMPS * me.pumps() * 0.6 * smoothstep(0, 1, me.dash)
	return me.fall.wards(spot)

func fist() -> Transform3D:
	var eyes: Transform3D = me.camera.global_transform
	return me.limbs.clenched(eyes * pose(), -eyes.basis.z)

# Every frame.
func show_at(_base: Vector3, delta: float) -> void:
	if not still() or arena.get_tree().paused:
		return
	delta = minf(delta, 0.05)
	t += delta
	refused -= delta
	shaken = move_toward(shaken, float(shaking), delta / 0.14)
	var eyes: Transform3D = me.camera.global_transform.orthonormalized()
	var knot := eyes * pose() + Vector3.DOWN * 0.05
	var away := ((knot - eyes.origin) * Vector3(1, 0.3, 1)).normalized()
	var to := Transform3D(Basis.looking_at(-away) * Basis(Vector3.UP, 0.25), knot) # the doll looks at the player, a little past
	look.heavy = 90.0 if t < COMES * 2 else 0.0 # or the doll flies up and over the fist
	look.global_transform = from.interpolate_with(to, smoothstep(0, COMES, t))
